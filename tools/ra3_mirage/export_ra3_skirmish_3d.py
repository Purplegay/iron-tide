"""Export a full, native 3D Command & Conquer: Red Alert 3 / Uprising multiplayer map
pack for Iron Tide's real-time 3D RTS skirmish backdrop renderer:
  - map_meta.json              (exact SAGE <-> Iron Tide coordinate mapping, lighting, water, catalog)
  - heightmap.json             (visual 3D heights + full raw heights for dramatic 3D normals)
  - terrain_albedo_atlas.png   (6x6 = 36 lossless 256px original RA3 terrain TGA textures)
  - terrain_normal_atlas.png   (6x6 = 36 lossless 256px original RA3 _nrm.tga normal maps)
  - terrain_splat.png          (full map primary/secondary texture slot + smooth blend weights)
  - water_depth.png            (exact seabed depth & shoreline mask for 3D tropical ocean shader)
  - roads.json + textures/     (original 3D spline roads with DDS textures)
  - props/*.json + textures/ + placements.json (all ~985 native 3D W3D static meshes & 512px DDS)

Usage:
    python tools/ra3_mirage/export_ra3_skirmish_3d.py
"""
from __future__ import annotations

import argparse
import io
import json
import math
import re
import struct
import sys
import time
from collections import Counter
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
IRON_TIDE = ROOT / "iron_tide"
TOOLS = ROOT / "tools/ra3_mirage"
sys.path.insert(0, str(TOOLS))
import extract_uprising as eu
import import_uprising_map as ium

DEFAULT_GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data")
DEFAULT_OUT_ROOT = IRON_TIDE / "assets/ra3/skirmish_3d"

# Exclude dynamic RTS combat units, playable structures, and neutral buildings spawned separately in 2D
EXCLUDE_EXACT = {
    "OilDerrick", "YU_TikiHut01", "ObservationPostTechStructure",
}
EXCLUDE_PREFIXES = (
    "*", "Allied", "Soviet", "Japan", "Amb_", "AmbStream", "Audio", "FX",
    "Beacon", "Crate", "CivilianVehicle", "Neutral", "Tech",
)
# Decorative templates to keep (plus OreNode underwater reefs!)
ALLOW_ORE_UNDERWATER = True


def parse_standing_water_height(chunks: dict) -> float:
    if "StandingWaterAreas" in chunks:
        _, swa = chunks["StandingWaterAreas"]
        p = 0
        cnt = struct.unpack_from("<I", swa, p)[0]; p += 4
        if cnt > 0:
            p += 4
            nl = struct.unpack_from("<H", swa, p)[0]; p += 2 + nl
            ll = struct.unpack_from("<H", swa, p)[0]; p += 2 + ll
            p += 5
            bl = struct.unpack_from("<H", swa, p)[0]; p += 2 + bl
            sl = struct.unpack_from("<H", swa, p)[0]; p += 2 + sl
            npts = struct.unpack_from("<I", swa, p)[0]; p += 4 + npts * 8
            wh = struct.unpack_from("<I", swa, p)[0]
            return float(wh)
    if "GlobalWaterSettings" in chunks:
        _, gws = chunks["GlobalWaterSettings"]
        _, wh = struct.unpack_from("<If", gws, 0)
        return float(wh)
    return 200.0


def extract_prop_hd(pool: ium.StreamPool, template_name: str, scale: float, props_dir: Path, tex_dir: Path, exported_tex: dict[str, str]):
    """Extract W3D static 3D prop with 512px diffuse + normal textures."""
    go_row = pool.rows_by_name.get("gameobject:" + template_name.lower())
    container = None
    direct_meshes = []
    if go_row:
        visited = set()
        q = list(go_row.get("references", []))
        cand_containers = []
        cand_meshes = []
        while q:
            ref = tuple(q.pop(0))
            if ref in visited:
                continue
            visited.add(ref)
            tr = pool.rows_by_id.get(ref)
            if not tr:
                continue
            nm = tr["name"]
            if nm.startswith("W3DContainer:"):
                cand_containers.append(tr)
            elif nm.startswith("W3DMesh:"):
                cand_meshes.append(tr)
            elif not nm.startswith(("Texture:", "W3DAnimation:", "W3DHierarchy:", "Audio", "Weapon", "FX", "W3DCollisionBox:")):
                q.extend(tr.get("references", []))
        if cand_containers:
            def rank_c(r):
                nl = r["name"].lower()
                bad = any(k in nl for k in ("_d1", "_d2", "_d3", "rubble", "collapse", "damaged", "build", "snow"))
                exact = template_name.lower() in nl
                return (1 if bad else 0, 0 if exact else 1, len(nl))
            cand_containers.sort(key=rank_c)
            container = cand_containers[0]
        elif cand_meshes:
            direct_meshes = cand_meshes
    else:
        container = pool.rows_by_name.get("w3dcontainer:" + template_name.lower())
        if not container:
            dm = pool.rows_by_name.get("w3dmesh:" + template_name.lower())
            if dm:
                direct_meshes = [dm]

    parts = []
    if container:
        poses = []
        for rname in pool.ref_names(container):
            if rname.startswith("W3DHierarchy:"):
                hrow = pool.rows_by_name.get(rname.lower())
                if hrow:
                    poses = ium.parse_hierarchy(pool, hrow)
                    break
        if not poses:
            poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]
        cdata = pool.get_bin(container)
        if len(cdata) < 16:
            return None
        count, ptr = struct.unpack_from("<II", cdata, 8)
        refs = container["references"]
        for i in range(count):
            bone, _, _, ref_idx = struct.unpack_from("<4I", cdata, ptr + 16 * i)
            if 1 <= ref_idx <= len(refs):
                tr = pool.rows_by_id.get(tuple(refs[ref_idx - 1]))
                if tr and tr["name"].startswith("W3DMesh:"):
                    nl = tr["name"].lower()
                    if any(skip in nl for skip in ("obbox", "shadow", "collision", "garrison", "_fill", "alertlight", "fxlenz", "housecolor")):
                        continue
                    part = parse_w3d_mesh_hd(pool, tr, poses, bone if 0 <= bone < len(poses) else 0, scale, tex_dir, exported_tex)
                    if part:
                        parts.append(part)
    elif direct_meshes:
        for mrow in direct_meshes:
            part = parse_w3d_mesh_hd(pool, mrow, [], 0, scale, tex_dir, exported_tex)
            if part:
                parts.append(part)

    if not parts:
        return None

    min_v = [1e9, 1e9, 1e9]
    max_v = [-1e9, -1e9, -1e9]
    for p in parts:
        vs = p["vertices"]
        for i in range(0, len(vs), 3):
            for ax in range(3):
                if vs[i + ax] < min_v[ax]: min_v[ax] = vs[i + ax]
                if vs[i + ax] > max_v[ax]: max_v[ax] = vs[i + ax]

    pid = ium.safe_id(template_name)
    out_obj = {
        "template": template_name,
        "aabb_min": [round(x, 3) for x in min_v],
        "aabb_max": [round(x, 3) for x in max_v],
        "parts": parts,
    }
    (props_dir / f"{pid}.json").write_text(json.dumps(out_obj, separators=(",", ":")), encoding="utf-8")
    return {
        "prop_id": pid,
        "template": template_name,
        "aabb_min": out_obj["aabb_min"],
        "aabb_max": out_obj["aabb_max"],
        "part_count": len(parts),
    }


def parse_w3d_mesh_hd(pool: ium.StreamPool, m_row: dict, poses: list, bone_idx: int, scale: float, tex_dir: Path, exported_tex: dict[str, str]):
    b = pool.get_bin(m_row)
    if len(b) < 88:
        return None
    n, stride, start, ds, dp, nb, bp = ium.uint(b, ium.uint(b, 4), 7)
    if n == 0 or stride == 0:
        return None
    decl = b[dp:dp + ds].rstrip(b"\0").decode("latin1")
    fields = {k: (int(o, 16), f) for k, o, f in (s.split(":") for s in decl.split())}
    if "p0" not in fields or "t0" not in fields:
        return None

    attrs = {}
    for k, (offset, fmt) in fields.items():
        if k not in ("p0", "n0", "t0", "i0"):
            continue
        vals = []
        for i in range(n):
            p = start + i * stride + offset
            if fmt.endswith("f32"):
                vals.append(ium.floats(b, p, int(fmt[:-3])))
            else:
                vals.append(list(b[p:p + 4]))
        attrs[k] = vals

    palette = list(struct.unpack_from("<" + "H" * nb, b, bp)) if nb else []
    tri_count, tri_ptr = ium.uint(b, 52, 2)
    if tri_count == 0:
        return None
    indices = []
    for i in range(tri_count):
        sz, off = ium.uint(b, tri_ptr + i * 24, 2)
        if sz != 3:
            continue
        tri = ium.uint(b, off, 3)
        if max(tri) < n:
            indices.extend([tri[0], tri[2], tri[1]])
    if not indices:
        return None

    sl, sp, tl, tp, cc, cp = ium.uint(b, 60, 6)
    shader_name = b[sp:sp + sl].rstrip(b"\0").decode("latin1", errors="ignore")
    rr = pool.ref_names(m_row)
    imp = pool.get_imp(m_row)
    slots = set(ium.uint(imp, 0, len(imp) // 4)) if imp else set()
    ptrs = ium.uint(b, cp, cc) if cc > 1 else ([ium.uint(b, cp)] if cc == 1 else [])
    mat_tex = {}
    alpha_test = False
    for p in ptrs:
        typ, nl, np = ium.uint(b, p, 3)
        key = b[np:np + nl].rstrip(b"\0").decode("latin1", errors="ignore")
        if typ == 0xA59096A6:
            idx = ium.uint(b, p + 12)
            if p + 12 in slots and 1 <= idx <= len(rr):
                tname = rr[idx - 1]
                if tname.startswith("Texture:"):
                    mat_tex[key] = tname
        elif typ == 0xA3F84C3D and "alpha" in key.lower():
            alpha_test = bool(b[p + 12])

    diff_asset = mat_tex.get("DiffuseTexture") or mat_tex.get("BaseTexture")
    if not diff_asset:
        for k, v in mat_tex.items():
            if not any(s in k.lower() for s in ("normal", "nrm", "spec", "spm", "env", "bump", "glow")):
                diff_asset = v
                break
    if not diff_asset or "fxlenzflare" in diff_asset.lower():
        return None

    def export_tex(asset_name: str, max_dim: int = 512) -> str:
        if asset_name in exported_tex:
            return exported_tex[asset_name]
        trow = pool.rows_by_name.get(asset_name.lower())
        if not trow:
            return ""
        im = ium.decode_dds_to_image(pool.get_bin(trow))
        if im is None:
            return ""
        if max(im.width, im.height) > max_dim:
            im.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
        fname = ium.safe_id(asset_name.split(":", 1)[1]) + ".png"
        im.save(tex_dir / fname, format="PNG", optimize=True)
        exported_tex[asset_name] = fname
        return fname

    diff_file = export_tex(diff_asset, 512)
    if not diff_file:
        return None
    nrm_asset = mat_tex.get("NormalMap") or mat_tex.get("BumpTexture") or ""
    nrm_file = export_tex(nrm_asset, 512) if nrm_asset else ""

    verts_out = []
    norms_out = []
    uvs_out = []
    p0s = attrs["p0"]
    n0s = attrs.get("n0")
    t0s = attrs["t0"]
    i0s = attrs.get("i0")
    for idx in range(n):
        v = p0s[idx]
        nv = n0s[idx] if n0s else [0.0, 0.0, 1.0]
        if i0s and palette:
            bi = palette[i0s[idx][0]] if i0s[idx][0] < len(palette) else bone_idx
            if 0 <= bi < len(poses):
                bt, bq = poses[bi]
                rv = ium.rotate(bq, v)
                v = [bt[0] + rv[0], bt[1] + rv[1], bt[2] + rv[2]]
                nv = ium.rotate(bq, nv)
        elif 0 <= bone_idx < len(poses):
            bt, bq = poses[bone_idx]
            rv = ium.rotate(bq, v)
            v = [bt[0] + rv[0], bt[1] + rv[1], bt[2] + rv[2]]
            nv = ium.rotate(bq, nv)
        gv = ium.cv([v[0] * scale, v[1] * scale, v[2] * scale])
        gn = ium.cv(nv)
        gl = math.sqrt(gn[0] * gn[0] + gn[1] * gn[1] + gn[2] * gn[2]) + 1e-8
        verts_out.extend([round(gv[0], 4), round(gv[1], 4), round(gv[2], 4)])
        norms_out.extend([round(gn[0] / gl, 4), round(gn[1] / gl, 4), round(gn[2] / gl, 4)])
        uvs_out.extend([round(t0s[idx][0], 4), round(t0s[idx][1], 4)])

    is_foliage = any(k in (shader_name + " " + diff_file).lower() for k in ("tree", "palm", "bush", "leaf", "foliage", "grass", "plant", "coral", "fence", "net"))
    return {
        "diffuse": diff_file,
        "normal": nrm_file,
        "alpha_test": alpha_test or is_foliage,
        "double_sided": is_foliage,
        "vertices": verts_out,
        "normals": norms_out,
        "uvs": uvs_out,
        "indices": indices,
    }


def main():
    t0 = time.time()
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--game", type=Path, default=DEFAULT_GAME)
    ap.add_argument("--big", default="MapsMultiplayer.big")
    ap.add_argument("--map", default="map_mp_2_rao1")
    ap.add_argument("--out-id", default="ra3_infinity_isle")
    ap.add_argument("--sage-per-cell", type=float, default=50.0)
    ap.add_argument("--scale", type=float, default=0.1, help="3D units per SAGE unit (0.1 => 1 RA3 tile = 1.0 unit)")
    ap.add_argument("--grid-step", type=int, default=2, help="Heightmap mesh vertex stride in RA3 tiles (2 => ~65k verts)")
    args = ap.parse_args()

    out_dir = DEFAULT_OUT_ROOT / args.out_id
    props_dir = out_dir / "props"
    tex_dir = out_dir / "textures"
    for d in (props_dir, tex_dir):
        if d.exists():
            for old in d.iterdir():
                if old.is_file():
                    old.unlink()
    props_dir.mkdir(parents=True, exist_ok=True)
    tex_dir.mkdir(parents=True, exist_ok=True)

    print(f"=== Exporting Full Real-3D RA3 Skirmish Map: {args.map} -> {out_dir} ===", flush=True)
    mbig = eu.Big(args.game / args.big)
    map_key = next((k for k in mbig.entries if args.map.lower() in k.lower() and k.lower().endswith(".map")), None)
    if not map_key:
        raise FileNotFoundError(f"Map {args.map} not found in {args.big}")
    map_dir_prefix = map_key.rsplit("\\", 1)[0] + "\\"
    strings, chunks = ium.parse_ckmp(mbig.read(map_key))

    # 1. HeightMapData (exact Q8.8: u16 * 10 / 256.0)
    _, hmd = chunks["HeightMapData"]
    w, h, border = struct.unpack_from("<III", hmd, 0)
    num_borders = struct.unpack_from("<I", hmd, 12)[0]
    u16s = struct.unpack_from(f"<{w * h}H", hmd, 16 + num_borders * 16 + 4)
    water_z = parse_standing_water_height(chunks)
    land_base_z = 210.0  # Main island flat datum

    play_w = w - 2 * border
    play_h = h - 2 * border
    cx_sage = play_w * 5.0
    cy_sage = play_h * 5.0

    def h_grid(gx: int, gy: int) -> float:
        gx = max(0, min(w - 1, gx))
        gy = max(0, min(h - 1, gy))
        return u16s[gy * w + gx] * 10.0 / 256.0

    def h_world(wx: float, wy: float) -> float:
        fx = wx / 10.0 + border
        fy = wy / 10.0 + border
        ix, iy = int(math.floor(fx)), int(math.floor(fy))
        tx, ty = fx - ix, fy - iy
        return (h_grid(ix, iy) * (1 - tx) + h_grid(ix + 1, iy) * tx) * (1 - ty) + \
               (h_grid(ix, iy + 1) * (1 - tx) + h_grid(ix + 1, iy + 1) * tx) * ty

    # Visual height function:
    # - Underwater (< 200): full deep real 3D seabed down to -15.5 units for dramatic depth parallax!
    # - Land plateau (210): Y = 0.0 (exact 2D logical plane alignment!)
    # - Central highland (280): smooth 3D relief up to +1.85 units (crisp 3D cliff + slopes while keeping 2D footprints tight!)
    def vis_y_3d(z_sage: float) -> float:
        if z_sage < water_z:
            # Below water: deep real 3D ocean floor (-0.35 down to -16.0)
            return -0.35 - (water_z - z_sage) * args.scale
        elif z_sage <= land_base_z:
            # Beach slope from water (-0.35) up to land (0.0)
            t = (z_sage - water_z) / max(0.1, land_base_z - water_z)
            return -0.35 * (1.0 - t)
        else:
            # Highland relief: crisp 3D elevation without misaligning 2D unit footprints
            return (z_sage - land_base_z) * 0.026

    # Export full map (including border ocean!) at grid_step stride
    step = args.grid_step
    gxs = list(range(0, w, step))
    if gxs[-1] != w - 1:
        gxs.append(w - 1)
    gys = list(range(0, h, step))
    if gys[-1] != h - 1:
        gys.append(h - 1)
    vw = len(gxs)
    vh = len(gys)

    heights_vis = []
    heights_raw = []
    for rz in range(vh):
        gy = gys[vh - 1 - rz]  # rz=0 is North (+wy -> lowest Godot Z)
        for rx in range(vw):
            gx = gxs[rx]
            zs = h_grid(gx, gy)
            heights_vis.append(round(vis_y_3d(zs), 3))
            heights_raw.append(round((zs - land_base_z) * args.scale, 3))

    span_x_3d = (w - 1) * 10.0 * args.scale
    span_z_3d = (h - 1) * 10.0 * args.scale
    print(f"  3D Terrain Mesh: {vw}x{vh} verts ({span_x_3d:.1f} x {span_z_3d:.1f} 3D units, water_y=-0.35)", flush=True)

    # 2. BlendTileData -> 6x6 Lossless 256px Albedo + Normal Atlas (1536x1536, 99.9%+ coverage!)
    _, btd = chunks["BlendTileData"]
    num_tiles_total = struct.unpack_from("<I", btd, 0)[0]
    tiles_arr = struct.unpack_from(f"<{num_tiles_total}H", btd, 4)
    bitset_bytes = ((w + 7) // 8) * h
    p_tex = 4 + num_tiles_total * 9 + bitset_bytes * 8
    num_bmp, num_blend, num_cliff, num_tex = struct.unpack_from("<4I", btd, p_tex)
    p_tex += 16
    tex_classes = []
    for i in range(num_tex):
        ft, nt, wc, unk = struct.unpack_from("<4I", btd, p_tex); p_tex += 16
        nlen = struct.unpack_from("<H", btd, p_tex)[0]; p_tex += 2
        tname = btd[p_tex:p_tex + nlen].decode("latin1"); p_tex += nlen
        tex_classes.append((i, ft, nt, tname))

    max_tid = max((ft + nt for _, ft, nt, _ in tex_classes), default=1) + 4
    base_to_cls = [0] * max_tid
    for ci, ft, nt, _ in tex_classes:
        for k in range(ft, min(max_tid, ft + nt)):
            base_to_cls[k] = ci

    cls_counts = Counter()
    full_cls = bytearray(w * h)
    for rz in range(h):
        gy = h - 1 - rz
        for rx in range(w):
            base = tiles_arr[gy * w + rx] >> 2
            ci = base_to_cls[base] if base < max_tid else 0
            full_cls[rz * w + rx] = ci
            cls_counts[ci] += 1

    atlas_grid = 6
    max_slots = atlas_grid * atlas_grid
    top_cls = [ci for ci, _ in cls_counts.most_common(max_slots)]
    cls_to_slot = {ci: s for s, ci in enumerate(top_cls)}

    tbig = eu.Big(args.game / "Terrain.big")
    tbig_lower = {k.lower(): k for k in tbig.entries}
    tile_px = 256
    atlas_diff = Image.new("RGB", (tile_px * atlas_grid, tile_px * atlas_grid), (118, 134, 86))
    atlas_nrm = Image.new("RGB", (tile_px * atlas_grid, tile_px * atlas_grid), (128, 128, 255))
    atlas_slots = []
    for slot, ci in enumerate(top_cls):
        tn = tex_classes[ci][3]
        ax = (slot % atlas_grid) * tile_px
        ay = (slot // atlas_grid) * tile_px
        tga_key = ium.resolve_terrain_tga(tn, tbig_lower)
        atlas_slots.append({"slot": slot, "name": tn, "tga": tga_key or ""})
        if tga_key:
            im_d = Image.open(io.BytesIO(tbig.read(tga_key))).convert("RGB")
            if im_d.size != (tile_px, tile_px):
                im_d = im_d.resize((tile_px, tile_px), Image.Resampling.LANCZOS)
            atlas_diff.paste(im_d, (ax, ay))
            nrm_key = tbig_lower.get(tga_key.lower().replace(".tga", "_nrm.tga"))
            if nrm_key:
                im_n = Image.open(io.BytesIO(tbig.read(nrm_key))).convert("RGB")
                if im_n.size != (tile_px, tile_px):
                    im_n = im_n.resize((tile_px, tile_px), Image.Resampling.LANCZOS)
                atlas_nrm.paste(im_n, (ax, ay))

    atlas_diff.save(out_dir / "terrain_albedo_atlas.png", format="PNG", optimize=True)
    atlas_nrm.save(out_dir / "terrain_normal_atlas.png", format="PNG", optimize=True)

    # Decode real EA BlendTileData v27 18-byte hand-painted blend descriptions!
    blends_arr = struct.unpack_from(f"<{num_tiles_total}H", btd, 4 + num_tiles_total * 2)
    p_blend = p_tex + 8  # skip 8-byte header before 18-byte blend records
    blend_sec_cls = [0] * (num_blend + 1)
    for bi in range(1, num_blend):
        off = p_blend + (bi - 1) * 18
        if off + 4 > len(btd):
            break
        sec_tile = struct.unpack_from("<I", btd, off)[0]
        sb = sec_tile >> 2
        blend_sec_cls[bi] = base_to_cls[sb] if sb < max_tid else 0

    # Splat control map (w x h): R = primary slot, G = real EA hand-painted secondary slot, B = blend weight
    splat_im = Image.new("RGBA", (w, h))
    splat_px = splat_im.load()
    depth_im = Image.new("RGBA", (w, h))
    depth_px = depth_im.load()
    slot_arr = [cls_to_slot.get(c, 0) for c in full_cls]
    for rz in range(h):
        gy = h - 1 - rz
        row_off = rz * w
        for rx in range(w):
            s0 = slot_arr[row_off + rx]
            b_idx = blends_arr[gy * w + rx]
            if 0 < b_idx < len(blend_sec_cls):
                s1 = cls_to_slot.get(blend_sec_cls[b_idx], s0)
                wb = 138 if s1 != s0 else 0
            else:
                neigh = Counter()
                for dz, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nz, nx = rz + dz, rx + dx
                    if 0 <= nz < h and 0 <= nx < w:
                        ns = slot_arr[nz * w + nx]
                        if ns != s0:
                            neigh[ns] += 1
                if neigh:
                    s1, cnt = neigh.most_common(1)[0]
                    wb = min(130, cnt * 38)
                else:
                    s1, wb = s0, 0
            splat_px[rx, rz] = (s0 * 7 + 3, s1 * 7 + 3, wb, 255)

            # Water depth map: R = normalized depth (0..1 -> 0..115 SAGE units matching LUTDepthTint curve)
            zs = h_grid(rx, gy)
            depth = max(0.0, water_z - zs)
            d_byte = min(255, int(round(min(1.0, depth / 115.0) * 255.0)))
            shore = max(0.0, min(1.0, 1.0 - abs(zs - water_z) / 16.0))
            s_byte = min(255, int(round(shore * 255.0)))
            land_b = 255 if zs >= water_z + 0.5 else (128 if zs >= water_z - 2.0 else 0)
            depth_px[rx, rz] = (d_byte, s_byte, land_b, 255)

    splat_im.save(out_dir / "terrain_splat.png", format="PNG")
    depth_im.save(out_dir / "water_depth.png", format="PNG")
    print(f"  Exported 6x6 ({len(top_cls)} lossless slots) albedo/normal atlas + EA hand-painted splat + water depth ({time.time() - t0:.1f}s)", flush=True)

    # 3. Parse ObjectsList -> Roads & All Native 3D Static Props
    pool = ium.StreamPool(args.game, mbig, map_dir_prefix)
    _, obj_data = chunks["ObjectsList"]
    pos = 0
    raw_objs = []
    while pos + 10 <= len(obj_data):
        cid, ver_sub, sz = struct.unpack_from("<IHI", obj_data, pos); pos += 10
        sub = obj_data[pos:pos + sz]; pos += sz
        if strings.get(cid) == "Object":
            ox, oy, oz, angle, flags = struct.unpack_from("<ffffI", sub, 0)
            nlen = struct.unpack_from("<H", sub, 20)[0]
            tname = sub[22:22 + nlen].decode("latin1", errors="replace")
            raw_objs.append((ox, oy, oz, angle, flags, tname))

    road_segments = []
    road_tex_exported: dict[str, str] = {}
    exported_tex: dict[str, str] = {}
    i = 0
    while i < len(raw_objs):
        ox, oy, oz, ang, fl, tn = raw_objs[i]
        is_road = ("road:" + tn.lower()) in pool.rows_by_name
        if is_road and (fl & 2) and i + 1 < len(raw_objs):
            nx, ny, nz, nang, nfl, ntn = raw_objs[i + 1]
            if ntn == tn and (nfl & 4):
                if tn not in road_tex_exported:
                    rrow = pool.rows_by_name["road:" + tn.lower()]
                    tex_ref = next((rn for rn in pool.ref_names(rrow) if rn.startswith("Texture:") and "_nrm" not in rn.lower()), "")
                    png_file = ""
                    if tex_ref:
                        trow = pool.rows_by_name.get(tex_ref.lower())
                        if trow:
                            im = ium.decode_dds_to_image(pool.get_bin(trow))
                            if im:
                                if max(im.width, im.height) > 512:
                                    im.thumbnail((512, 512), Image.Resampling.LANCZOS)
                                png_file = "road_" + ium.safe_id(tn) + ".png"
                                im.save(tex_dir / png_file, format="PNG", optimize=True)
                    road_tex_exported[tn] = png_file
                if road_tex_exported[tn]:
                    road_segments.append({
                        "template": tn,
                        "texture": road_tex_exported[tn],
                        "width": round(38.0 * args.scale, 3),
                        "a": [round((ox - cx_sage) * args.scale, 3), round(-(oy - cy_sage) * args.scale, 3)],
                        "b": [round((nx - cx_sage) * args.scale, 3), round(-(ny - cy_sage) * args.scale, 3)],
                    })
                i += 2
                continue
        i += 1
    print(f"  Roads: {len(road_segments)} 3D segments", flush=True)

    # Extract all static 3D props (including underwater coral, sunken ships, cliffs, palms, grass, beach props & underwater OreNode!)
    placements = []
    prop_catalog: dict[str, dict] = {}
    skipped = set()
    for ox, oy, oz, ang, fl, tn in raw_objs:
        if (fl & 6) != 0:
            continue
        if ("road:" + tn.lower()) in pool.rows_by_name:
            continue
        if not tn or tn in EXCLUDE_EXACT or any(tn.startswith(p) for p in EXCLUDE_PREFIXES):
            continue
        gz_sage = h_world(ox, oy)
        if tn == "OreNode":
            # Keep 3D OreNode meshes only for underwater sea ore reefs (land ore has 2D drills/gems)
            if not ALLOW_ORE_UNDERWATER or gz_sage >= water_z - 2.0:
                continue
        # Skip tiny grass tufts that add huge instance counts without RTS clarity
        if tn.upper().startswith("CC_GRASS"):
            continue
        if tn not in prop_catalog and tn not in skipped:
            info = extract_prop_hd(pool, tn, args.scale, props_dir, tex_dir, exported_tex)
            if info:
                prop_catalog[tn] = info
            else:
                skipped.add(tn)
        if tn in prop_catalog:
            gx_3d = (ox - cx_sage) * args.scale
            gz_3d = -(oy - cy_sage) * args.scale
            gy_3d = vis_y_3d(gz_sage) + oz * args.scale
            # Slightly embed cliff walls into slope so no bottom gap ever shows
            if "CLIFFWALL" in tn.upper():
                gy_3d -= 0.45
            placements.append({
                "prop_id": prop_catalog[tn]["prop_id"],
                "template": tn,
                "pos": [round(gx_3d, 3), round(gy_3d, 3), round(gz_3d, 3)],
                "yaw": round(ang, 4),
            })

    print(f"  3D Static Props: {len(placements)} instances across {len(prop_catalog)} unique 3D models (skipped {len(skipped)})", flush=True)

    # 3b. Extract authentic EA RA3 Uprising core water/macro/cloud FX textures into ea_fx/
    ea_fx_dir = out_dir / "ea_fx"
    ea_fx_dir.mkdir(parents=True, exist_ok=True)
    lut_key = tbig_lower.get(r"art\terrain\lutdepthtint.tga")
    if lut_key:
        Image.open(io.BytesIO(tbig.read(lut_key))).convert("RGB").save(ea_fx_dir / "lut_depth_tint.png", format="PNG", optimize=True)
    ea_stream_textures = [
        ("texture:octave3_nrm", "octave3_nrm.png", "RGB"),
        ("texture:oceanfoam", "ocean_foam.png", "RGB"),
        ("texture:tscloudmed", "ts_cloud_med.png", "RGB"),
        ("texture:tsnoiseurb", "ts_noise_urb.png", "RGB"),
    ]
    fx_ok = 1 if lut_key else 0
    for ref_key, out_name, mode in ea_stream_textures:
        trow = pool.rows_by_name.get(ref_key)
        if trow:
            im = ium.decode_dds_to_image(pool.get_bin(trow))
            if im is not None:
                im.convert(mode).save(ea_fx_dir / out_name, format="PNG", optimize=True)
                fx_ok += 1
    print(f"  EA Uprising FX textures exported: {fx_ok}/5 into ea_fx/", flush=True)

    # 4. Write metadata & data files
    lighting = {}
    if "GlobalLighting" in chunks and len(chunks["GlobalLighting"][1]) >= 40:
        gl_f = struct.unpack_from("<9f", chunks["GlobalLighting"][1], 4)
        lighting = {
            "ambient": [round(x, 3) for x in gl_f[0:3]],
            "sun_color": [round(x, 3) for x in gl_f[3:6]],
            "sun_dir_sage": [round(x, 3) for x in gl_f[6:9]],
        }

    # Exact Iron Tide mapping parameters
    inv_sqrt2 = 1.0 / math.sqrt(2.0)
    span_uv = (play_w * 10.0 + play_h * 10.0) * inv_sqrt2 / args.sage_per_cell
    side = int(math.ceil(span_uv)) + 4
    if side % 2 == 1:
        side += 1

    meta = {
        "map_id": args.out_id,
        "source_map": args.map,
        "source_big": args.big,
        "scale_3d_per_sage": args.scale,
        "sage_per_cell": args.sage_per_cell,
        "cell_px": 55.0,
        "world_px_per_3d_unit": round(55.0 / (args.sage_per_cell * args.scale), 6),  # 11.0
        "side": side,
        "full_tiles_x": w,
        "full_tiles_z": h,
        "border_tiles": border,
        "play_tiles_x": play_w,
        "play_tiles_z": play_h,
        "span_x_3d": round(span_x_3d, 3),
        "span_z_3d": round(span_z_3d, 3),
        "water_y_3d": -0.35,
        "atlas_grid": atlas_grid,
        "atlas_slots": atlas_slots,
        "lighting": lighting,
        "prop_catalog": list(prop_catalog.values()),
        "prop_instance_count": len(placements),
        "road_segment_count": len(road_segments),
    }
    (out_dir / "map_meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    (out_dir / "heightmap.json").write_text(
        json.dumps({"vw": vw, "vh": vh, "heights_vis": heights_vis, "heights_raw": heights_raw}, separators=(",", ":")),
        encoding="utf-8",
    )
    (out_dir / "placements.json").write_text(json.dumps(placements, separators=(",", ":")), encoding="utf-8")
    (out_dir / "roads.json").write_text(json.dumps(road_segments, separators=(",", ":")), encoding="utf-8")

    total_mb = sum(f.stat().st_size for f in out_dir.rglob("*") if f.is_file()) / (1024.0 * 1024.0)
    print(f"=== Done in {time.time() - t0:.1f}s! Total 3D map pack: {total_mb:.2f} MB ===", flush=True)


if __name__ == "__main__":
    main()
