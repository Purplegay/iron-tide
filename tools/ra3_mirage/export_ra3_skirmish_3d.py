"""Export a full, native 3D Command & Conquer: Red Alert 3 / Uprising multiplayer map
pack for Iron Tide's real-time 3D RTS skirmish backdrop renderer:
  - map_meta.json              (exact SAGE <-> Iron Tide coordinate mapping, lighting, water, catalog)
  - heightmap.json             (visual 3D heights + full raw heights for dramatic 3D normals)
  - terrain_albedo_atlas.png   (6x6 = 36 lossless 256px original RA3 terrain TGA textures)
  - terrain_normal_atlas.png   (6x6 = 36 lossless 256px original RA3 _nrm.tga normal maps)
  - terrain_splat.png          (full map primary/secondary texture slot + smooth blend weights)
  - water_depth.png            (exact seabed depth & shoreline mask for 3D tropical ocean shader)
  - roads.json + textures/     (original 3D spline roads with DDS textures)
  - props/*.json + textures/ + placements.json (all ~985 native 3D W3D static meshes & native-resolution DDS)

Usage:
    python tools/ra3_mirage/export_ra3_skirmish_3d.py
"""
from __future__ import annotations

import argparse
import io
import json
import math
import os
import re
import shutil
import struct
import sys
import time
from collections import Counter
from pathlib import Path
from PIL import Image


def _atomic_save_img(im: Image.Image, dest: Path, **save_kw) -> None:
    if dest.exists():
        return
    tmp = dest.with_name(f".{dest.name}.{os.getpid()}.tmp")
    try:
        im.save(tmp, **save_kw)
        try:
            os.replace(tmp, dest)
        except OSError:
            if not dest.exists():
                raise
            tmp.unlink(missing_ok=True)
    finally:
        tmp.unlink(missing_ok=True)


def _atomic_write_text(dest: Path, text: str) -> None:
    if dest.exists():
        return
    tmp = dest.with_name(f".{dest.name}.{os.getpid()}.tmp")
    try:
        tmp.write_text(text, encoding="utf-8")
        try:
            os.replace(tmp, dest)
        except OSError:
            if not dest.exists():
                raise
            tmp.unlink(missing_ok=True)
    finally:
        tmp.unlink(missing_ok=True)

ROOT = Path(__file__).resolve().parents[2]
IRON_TIDE = ROOT / "iron_tide"
TOOLS = ROOT / "tools/ra3_mirage"
sys.path.insert(0, str(TOOLS))
import extract_uprising as eu
import import_uprising_map as ium
import uprising_civilian_sites
from uprising_map_effects import export_color_grade

DEFAULT_GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data")
DEFAULT_OUT_ROOT = IRON_TIDE / "assets/ra3/skirmish_3d"

# Exclude dynamic RTS combat units, playable structures, and neutral buildings spawned separately in 2D
EXCLUDE_EXACT = {
    "OilDerrick", "YU_TikiHut01", "ObservationPostTechStructure",
    "HospitalTechStructure", "GarageTechStructure", "ShipYardTechStructure",
    "VeterancyTechStructure", "AirportTechStructure",
}
EXCLUDE_PREFIXES = (
    "*", "Allied", "Soviet", "Japan", "Amb_", "AmbStream", "Audio", "FX",
    "Beacon", "Crate", "CivilianVehicle", "Neutral", "Tech",
)
# Decorative templates to keep (plus OreNode underwater reefs!)
ALLOW_ORE_UNDERWATER = True


def blend_phase(tile_id: int, x: int, y: int) -> int:
    # The low two bits select one of four subcells inside each of 4x4 macrotiles.
    tex_x = 2 * ((tile_id >> 2) % 4) + (tile_id & 1)
    tex_y = 2 * ((tile_id >> 4) % 4) + ((tile_id >> 1) & 1)
    return ((tex_x - x) % 8) + 8 * ((tex_y - y) % 8)


def parse_standing_water_areas(chunks: dict) -> list[tuple[float, list[tuple[float, float]]]]:
    areas: list[tuple[float, list[tuple[float, float]]]] = []
    if "StandingWaterAreas" in chunks:
        _, swa = chunks["StandingWaterAreas"]
        p = 0
        cnt = struct.unpack_from("<I", swa, p)[0]; p += 4
        for _ in range(cnt):
            p += 4
            nl = struct.unpack_from("<H", swa, p)[0]; p += 2 + nl
            ll = struct.unpack_from("<H", swa, p)[0]; p += 2 + ll
            p += 5
            bl = struct.unpack_from("<H", swa, p)[0]; p += 2 + bl
            sl = struct.unpack_from("<H", swa, p)[0]; p += 2 + sl
            npts = struct.unpack_from("<I", swa, p)[0]; p += 4
            pts = [struct.unpack_from("<ff", swa, p + i * 8) for i in range(npts)]
            p += npts * 8
            wh = float(struct.unpack_from("<I", swa, p)[0]); p += 4
            shl = struct.unpack_from("<H", swa, p)[0]; p += 2 + shl
            tl = struct.unpack_from("<H", swa, p)[0]; p += 2 + tl
            areas.append((wh, pts))
    return areas


def point_in_poly(x: float, y: float, poly: list[tuple[float, float]]) -> bool:
    inside = False
    n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % n]
        if ((y1 > y) != (y2 > y)) and (x < (x2 - x1) * (y - y1) / (y2 - y1 + 1e-12) + x1):
            inside = not inside
    return inside


def parse_standing_water_height(chunks: dict) -> float:
    areas = parse_standing_water_areas(chunks)
    if areas:
        return areas[0][0]
    if "GlobalWaterSettings" in chunks:
        _, gws = chunks["GlobalWaterSettings"]
        _, wh = struct.unpack_from("<If", gws, 0)
        return float(wh)
    return 200.0


def export_sea_ore(pool, shared_root: Path):
    """Bake Uprising OreNode OVER_WATER at rest, including its water-only platform."""
    import gzip
    import tempfile
    import struct
    target = shared_root / "props" / "sea_ore.json.bin"
    with tempfile.TemporaryDirectory() as stage:
        parts = []
        for model in ("NBORENODE1W_SKN", "NBORENODE1_GAGW_SKN", "NEUTRAL_ORENODE_PLATFORM"):
            extract_prop_hd(pool, model, 0.1, Path(stage), Path(stage), {})
            doc = json.loads((Path(stage) / (model.lower() + ".json")).read_text())
            parts.extend(doc["parts"])
        textures = {p.stem.lower(): p.name for p in (shared_root / "textures").iterdir()
                    if p.suffix in (".png", ".webp")}
        for part in parts:
            for key in ("diffuse", "normal", "spec"):
                if part.get(key):
                    part[key] = textures[Path(part[key]).stem.lower()]
        raw = json.dumps({"template": "OreNode", "parts": parts}, separators=(",", ":")).encode()
        target.write_bytes(b"ITGZ" + struct.pack("<I", len(raw)) + gzip.compress(raw, mtime=0))


def extract_prop_hd(pool: ium.StreamPool, template_name: str, scale: float, props_dir: Path, tex_dir: Path, exported_tex: dict[str, str]):
    """Extract W3D static 3D prop with native-resolution diffuse + normal textures."""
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
    _atomic_write_text(props_dir / f"{pid}.json", json.dumps(out_obj, separators=(",", ":")))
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

    def export_tex(asset_name: str) -> str:
        if asset_name in exported_tex:
            return exported_tex[asset_name]
        fname = ium.safe_id(asset_name.split(":", 1)[1]) + ".png"
        if (tex_dir / fname).exists():
            exported_tex[asset_name] = fname
            return fname
        trow = pool.rows_by_name.get(asset_name.lower())
        if not trow:
            return ""
        im = ium.decode_dds_to_image(pool.get_bin(trow))
        if im is None:
            return ""
        _atomic_save_img(im, tex_dir / fname, format="PNG", optimize=True)
        exported_tex[asset_name] = fname
        return fname

    diff_file = export_tex(diff_asset)
    if not diff_file:
        return None
    nrm_asset = mat_tex.get("NormalMap") or mat_tex.get("BumpTexture") or ""
    nrm_file = export_tex(nrm_asset) if nrm_asset else ""
    spm_asset = mat_tex.get("SpecMap") or mat_tex.get("SpecularMap") or ""
    if not spm_asset:
        for k, v in mat_tex.items():
            if "spec" in k.lower() or "_spm" in v.lower():
                spm_asset = v
                break
    spm_file = export_tex(spm_asset) if spm_asset else ""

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
        "spec": spm_file,
        "alpha_test": alpha_test or is_foliage,
        "double_sided": is_foliage,
        "vertices": verts_out,
        "normals": norms_out,
        "uvs": uvs_out,
        "indices": indices,
    }


class _PoolReaderAdapter:
    """Adapts import_uprising_map.StreamPool (Static + Global + WBData + Map) to import_chronicles_animated.StreamReader API."""
    def __init__(self, pool: ium.StreamPool):
        self.pool = pool
        self.rows = {r["name"]: r for r in pool.rows_by_id.values()}

    def raw(self, row, part="bin"):
        if part == "bin":
            return self.pool.get_bin(row)
        if part == "imp":
            return self.pool.get_imp(row)
        return b""

    def refs(self, row):
        return self.pool.ref_names(row)

    def find_ci(self, prefix: str, stem: str):
        return self.pool.rows_by_name.get(f"{prefix}:{stem}".lower())


def export_ore_mechanism(reader, sdir: Path):
    """Only the land OreNode GAG contains the turntable and crane."""
    import import_chronicles_animated as ica
    import tempfile
    with tempfile.TemporaryDirectory() as stage:
        skin = ica.extract_container_skinned(reader, "NBORENODE1_GAG_SKN", Path(stage),
                                             {"1f82d8c3": "BONE_TABLE"}, allow_texture0=True)
        if not skin or not skin["meshes"] or not any(b["name"] == "BONE_TABLE" for b in skin["bones"]):
            raise ValueError("Missing OreNode turntable")
        clips = {}
        for key, name in (("drop", "NBORENODE1_GAG_DROP"), ("fill", "NBORENODE1_GAG_FILL"),
                          ("return", "NBORENODE1_GAG_RETURN"), ("gold_drop", "ORE_GOLD_N1DROP")):
            clips[key] = ica.decode_animation(reader, reader.find_ci("W3DAnimation", name))
        for texture in Path(stage).glob("*.png"):
            target = sdir / texture.name
            if not target.exists():
                target.write_bytes(texture.read_bytes())
        (sdir / "mechanism.json").write_text(json.dumps({"skin": skin, "clips": clips},
                                                         separators=(",", ":")), encoding="utf-8")


def export_map_structures_3d(pool: ium.StreamPool, struct_root: Path, templates: set[str]):
    """Export authentic animated 3D RA3 map neutral structures & OreNode (skin + idle anims + PBR textures)."""
    import import_chronicles_animated as ica
    struct_root.mkdir(parents=True, exist_ok=True)
    reader = _PoolReaderAdapter(pool)

    def clean_filter(mesh_id: str) -> bool:
        up = mesh_id.upper()
        return any(k in up for k in ("_FILL", "FXLENZ", "OBBOX", "SHADOW", "COLLISION", "GARRISON_WALL", "ALERTLIGHT", "HOUSECOLOR"))

    specs = [
        ("yu_tikihut01", "YU_TIKIHUT01", {}, []),
        ("nu_obspost", "NUOBSERVATIONPOSTTECHSTRUCTURE", {"idle": "NUOBSERVATIONPOSTTECHSTRUCTURE"}, []),
        ("nb_oilderrick", "NBOILDERRICK", {"idle": "NBOILDERRICK"}, [
            {"slot": "platform", "container": "NEUTRAL_PLATFORM", "anim": ""},
        ]),
        ("nb_orenode", "NBORENODE1_SKN", {}, [
            {"slot": "platform", "container": "NEUTRAL_ORENODE_PLATFORM", "anim": ""},
            {"slot": "ore_gold", "container": "ORE_GOLD_SKN", "anim": "ORE_GOLD_N1IDLA"},
        ]),
    ]

    for template, spec in {
        "HospitalTechStructure": ("nu_hospital", "NUHOSPITALTECHSTRUCTURE", {}, []),
        "GarageTechStructure": ("nu_garage", "AUTOPARTSSTORETECHSTRUCTURE", {}, []),
        "ShipYardTechStructure": ("nu_shipyard", "SHIPHANGARTECHSTRUCTURE", {"idle": "SHIPHANGARTECHSTRUCTURE_STILL"}, []),
        "VeterancyTechStructure": ("nu_veterancy", "VETERANCYGRANTERTECHSTRUCTURE", {}, []),
        "AirportTechStructure": ("nu_airport", "NUAIRPORTTECHSTRUCTURE", {}, []),
    }.items():
        if template in templates:
            specs.append(spec)
    for token, model, _, _ in uprising_civilian_sites.sites(templates).values():
        specs.append((token.lower(), model, {}, []))
    for sid, cname, anim_map, extra_specs in specs:
        sdir = struct_root / sid
        if (sdir / "skin.json").exists() and (sid != "nb_orenode" or (sdir / "mechanism.json").exists()):
            continue
        stage_dir = struct_root / f".{sid}.{os.getpid()}.tmp"
        if stage_dir.exists():
            shutil.rmtree(stage_dir, ignore_errors=True)
        stage_dir.mkdir(parents=True, exist_ok=True)
        try:
            skin = ica.extract_container_skinned(reader, cname, stage_dir, {}, mesh_filter=clean_filter, allow_texture0=True)
            if not skin or not skin["meshes"]:
                print(f"  [WARN] Failed to extract 3D structure {sid} ({cname})", flush=True)
                continue
            (stage_dir / "skin.json").write_text(json.dumps(skin, separators=(",", ":")), encoding="utf-8")

            anims_out = {}
            for ak, aname in anim_map.items():
                arow = reader.find_ci("W3DAnimation", aname)
                if arow:
                    anims_out[ak] = ica.decode_animation(reader, arow)
            (stage_dir / "animations.json").write_text(json.dumps(anims_out, separators=(",", ":")), encoding="utf-8")

            if sid == "nb_orenode":
                export_ore_mechanism(reader, stage_dir)
            extras_out = []
            for ex in extra_specs:
                eskin = ica.extract_container_skinned(reader, ex["container"], stage_dir, {}, mesh_filter=clean_filter, allow_texture0=True)
                if not eskin or not eskin["meshes"]:
                    continue
                eanim = None
                if ex.get("anim"):
                    earow = reader.find_ci("W3DAnimation", ex["anim"])
                    if earow:
                        eanim = ica.decode_animation(reader, earow)
                extras_out.append({"slot": ex["slot"], "skin": eskin, "anim": eanim})
            (stage_dir / "extras.json").write_text(json.dumps(extras_out, separators=(",", ":")), encoding="utf-8")
            try:
                if not sdir.exists():
                    stage_dir.rename(sdir)
            except OSError:
                pass
            print(f"  3D Structure '{sid}': {len(skin['meshes'])} meshes, {len(anims_out)} anims, {len(extras_out)} extras", flush=True)
        finally:
            if stage_dir.exists():
                shutil.rmtree(stage_dir, ignore_errors=True)


def main():
    t0 = time.time()
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--game", type=Path, default=DEFAULT_GAME)
    ap.add_argument("--big", default="MapsMultiplayer.big")
    ap.add_argument("--map", default="map_mp_2_rao1")
    ap.add_argument("--out-id", default="ra3_infinity_isle")
    ap.add_argument("--sage-per-cell", type=float, default=50.0)
    ap.add_argument("--scale", type=float, default=0.1, help="3D units per SAGE unit (0.1 => 1 RA3 tile = 1.0 unit)")
    ap.add_argument("--grid-step", type=int, default=1, help="Heightmap mesh vertex stride in RA3 tiles (1 => full native 590x440 precision)")
    ap.add_argument("--shared-root", type=Path, default=None, help="Shared asset root for deduplicated props/textures/structures/ea_fx/ea_decals")
    args = ap.parse_args()

    mbig = eu.Big(args.game / args.big)
    map_key = ium.resolve_map_key(mbig, args.map)
    args.map = Path(map_key.replace(chr(92), '/')).stem
    out_dir = DEFAULT_OUT_ROOT / args.out_id
    out_dir.mkdir(parents=True, exist_ok=True)
    shared_root = args.shared_root
    if shared_root is not None:
        props_dir = shared_root / "props"
        tex_dir = shared_root / "textures"
        ea_fx_shared_dir = shared_root / "ea_fx"
        ea_decals_dir = shared_root / "ea_decals"
        struct_root = shared_root / "structures"
        for d in (props_dir, tex_dir, ea_fx_shared_dir, ea_decals_dir, struct_root):
            d.mkdir(parents=True, exist_ok=True)
    else:
        props_dir = out_dir / "props"
        tex_dir = out_dir / "textures"
        ea_fx_shared_dir = out_dir / "ea_fx"
        ea_decals_dir = out_dir / "ea_decals"
        struct_root = out_dir / "structures"
        for d in (props_dir, tex_dir):
            if d.exists():
                for old in d.iterdir():
                    if old.is_file():
                        old.unlink()
        props_dir.mkdir(parents=True, exist_ok=True)
        tex_dir.mkdir(parents=True, exist_ok=True)

    print(f"=== Exporting Full Real-3D RA3 Skirmish Map: {args.map} -> {out_dir} ===", flush=True)
    map_dir_prefix = map_key.rsplit("\\", 1)[0] + "\\"
    strings, chunks = ium.parse_ckmp(mbig.read(map_key))

    # 1. HeightMapData (exact Q8.8: u16 * 10 / 256.0)
    _, hmd = chunks["HeightMapData"]
    w, h, border = struct.unpack_from("<III", hmd, 0)
    num_borders = struct.unpack_from("<I", hmd, 12)[0]
    u16s = struct.unpack_from(f"<{w * h}H", hmd, 16 + num_borders * 16 + 4)
    water_areas = parse_standing_water_areas(chunks)
    water_z = parse_standing_water_height(chunks)
    land_base_z = 210.0  # Main island flat datum

    # Fast bounding-box + polygon check for StandingWaterAreas (handles partial/multi-point water polygons)
    water_polys = []
    for wh_a, pts_a in water_areas:
        if len(pts_a) >= 3:
            xs = [p[0] for p in pts_a]
            ys = [p[1] for p in pts_a]
            water_polys.append((wh_a, min(xs), max(xs), min(ys), max(ys), pts_a))

    def water_height_at_sage(wx: float, wy: float) -> float | None:
        if not water_polys:
            return None
        for wh_a, x0, x1, y0, y1, pts_a in water_polys:
            if x0 <= wx <= x1 and y0 <= wy <= y1 and point_in_poly(wx, wy, pts_a):
                return wh_a
        return None

    play_w = w - 2 * border
    play_h = h - 2 * border
    cx_sage = play_w * 5.0
    cy_sage = play_h * 5.0

    def h_grid(gx: int, gy: int) -> float:
        gx = max(0, min(w - 1, gx))
        gy = max(0, min(h - 1, gy))
        z = u16s[gy * w + gx] * 10.0 / 256.0
        # Preserve the full height range, including inland ridges.
        return z

    def h_world(wx: float, wy: float) -> float:
        fx = wx / 10.0 + border
        fy = wy / 10.0 + border
        ix, iy = int(math.floor(fx)), int(math.floor(fy))
        tx, ty = fx - ix, fy - iy
        return (h_grid(ix, iy) * (1 - tx) + h_grid(ix + 1, iy) * tx) * (1 - ty) + \
               (h_grid(ix, iy + 1) * (1 - tx) + h_grid(ix + 1, iy + 1) * tx) * ty

    # 100% AUTHENTIC UNCOMPRESSED 1:1 RA3 UPRISING HEIGHTS!
    # - Seabed (45.0)       -> -16.50 3D units
    # - Water level (200.0) ->  -1.00 3D units (authentic coastal beach slope!)
    # - Main islands (210.0)->   0.00 3D units
    # - Highland (280.0)    ->  +7.00 3D units (full dramatic RA3 cliff height, zero flattening!)
    water_y_3d = round((water_z - land_base_z) * args.scale, 3)

    def vis_y_3d(z_sage: float) -> float:
        return (z_sage - land_base_z) * args.scale

    # Export full map (including border ocean!) at native grid_step=1 resolution (590x440)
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
    # Encode full 16-bit lossless heightmap PNG (R=hi byte, G=lo byte) for instant ~5ms loading in Godot
    h_min_enc = math.floor(vis_y_3d(min(u16s) * 10.0 / 256.0))
    h_max_enc = max(h_min_enc + 1, math.ceil(vis_y_3d(max(u16s) * 10.0 / 256.0)))
    h_img = Image.new("RGB", (vw, vh), (0, 0, 0))
    h_px = h_img.load()
    h_grid_2d = [[0.0] * vw for _ in range(vh)]
    for rz in range(vh):
        gy = gys[vh - 1 - rz]  # rz=0 is North (+wy -> lowest Godot Z)
        row_arr = h_grid_2d[rz]
        for rx in range(vw):
            gx = gxs[rx]
            zs = h_grid(gx, gy)
            y3 = vis_y_3d(zs)
            row_arr[rx] = y3
            q16 = max(0, min(65535, int(round((y3 - h_min_enc) / (h_max_enc - h_min_enc) * 65535.0))))
            h_px[rx, rz] = ((q16 >> 8) & 255, q16 & 255, 0)
            if step >= 2:
                heights_vis.append(round(y3, 3))
    h_img.save(out_dir / "terrain_height.png", format="PNG", optimize=True)

    # Ray-march 100% authentic 1:1 3D heightmap to bake dramatic directional cliff shadows + crevice AO + steepness!
    # Sun comes from NW-W (-140, +165, -70) in Godot 3D space (unit ray toward sun: dx=-0.616, dy=+0.726, dz=-0.308)
    s_dx, s_dy, s_dz = -0.616, 0.726, -0.308
    sao_img = Image.new("RGB", (vw, vh), (255, 255, 255))
    sao_px = sao_img.load()
    for rz in range(vh):
        for rx in range(vw):
            h0 = h_grid_2d[rz][rx]
            # 1. Soft directional cliff shadow via heightfield ray-marching toward NW-W sun
            lit = 1.0
            if h0 > water_y_3d - 1.5:
                max_occ = 0.0
                for st in range(1, 28):
                    dist = float(st) * 0.95
                    sx = rx + s_dx * dist / max(1.0, float(step))
                    sz = rz + s_dz * dist / max(1.0, float(step))
                    ix = int(sx)
                    iz = int(sz)
                    if ix < 0 or ix >= vw - 1 or iz < 0 or iz >= vh - 1:
                        break
                    fx = sx - ix
                    fz = sz - iz
                    sh = (h_grid_2d[iz][ix] * (1.0 - fx) + h_grid_2d[iz][ix + 1] * fx) * (1.0 - fz) + \
                         (h_grid_2d[iz + 1][ix] * (1.0 - fx) + h_grid_2d[iz + 1][ix + 1] * fx) * fz
                    ray_h = h0 + s_dy * dist
                    pen = sh - ray_h
                    if pen > 0.0:
                        # Soft penumbra proportional to ray distance
                        occ = min(1.0, pen / (0.35 + dist * 0.06))
                        if occ > max_occ:
                            max_occ = occ
                            if max_occ >= 0.99:
                                break
                lit = 1.0 - max_occ * 0.62

            # 2. Local horizon AO (darkens cliff bases & gullies, brightens plateau rims)
            acc_diff = 0.0
            for ox, oz in ((-2, 0), (2, 0), (0, -2), (0, 2), (-4, -4), (4, -4), (-4, 4), (4, 4)):
                nx = max(0, min(vw - 1, rx + ox))
                nz = max(0, min(vh - 1, rz + oz))
                d = h_grid_2d[nz][nx] - h0
                if d > 0.0:
                    acc_diff += min(d, 4.0)
            ao = max(0.38, 1.0 - (acc_diff / 24.0) * 0.58)

            # 3. Cliff steepness (highlights vertical rock walls so cliffs pop dramatically in 3D)
            hl = h_grid_2d[rz][max(0, rx - 1)]
            hr = h_grid_2d[rz][min(vw - 1, rx + 1)]
            hu = h_grid_2d[max(0, rz - 1)][rx]
            hd = h_grid_2d[min(vh - 1, rz + 1)][rx]
            grad = math.hypot((hr - hl) * 0.5, (hd - hu) * 0.5) / max(1.0, float(step))
            steep = min(1.0, max(0.0, (grad - 0.35) / 1.15))

            sao_px[rx, rz] = (int(round(lit * 255)), int(round(ao * 255)), int(round(steep * 255)))
    sao_img.save(out_dir / "terrain_shadow_ao.png", format="PNG", optimize=True)

    span_x_3d = (w - 1) * 10.0 * args.scale
    span_z_3d = (h - 1) * 10.0 * args.scale
    print(f"  3D Terrain Mesh: {vw}x{vh} verts (1:1 uncompressed heights, water_y={water_y_3d}, highland=+7.0) + raymarched cliff shadows", flush=True)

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

    atlas_cols = 7
    atlas_rows = max(6, math.ceil(len(tex_classes) / atlas_cols))
    stride = min(6, 256 // (atlas_rows * atlas_cols))
    if not stride:
        raise ValueError("Terrain layer index exceeds byte encoding")
    max_slots = atlas_cols * atlas_rows
    top_cls = [ci for ci, _ in cls_counts.most_common(max_slots)]
    top_cls.extend(ci for ci in range(len(tex_classes)) if ci not in cls_counts)
    cls_to_slot = {ci: s for s, ci in enumerate(top_cls)}

    tbig = eu.Big(args.game / "Terrain.big")
    tbig_lower = {k.lower(): k for k in tbig.entries}
    # Preserve authentic EA RGBA channels!
    # Per Uprising/Shaders/Terrain.fx: RGB = true sRGB albedo, Alpha = per-pixel specularIntensity
    # (grass=5/255 matte, dirt=0/255 matte, wet/glossy pebbles=higher -> eliminates plastic sheen!)
    tile_px = 256
    atlas_diff = Image.new("RGBA", (tile_px * atlas_cols, tile_px * atlas_rows), (78, 83, 41, 4))
    atlas_nrm = Image.new("RGB", (tile_px * atlas_cols, tile_px * atlas_rows), (128, 128, 255))
    atlas_slots = []
    for slot, ci in enumerate(top_cls):
        tn = tex_classes[ci][3]
        ax = (slot % atlas_cols) * tile_px
        ay = (slot // atlas_cols) * tile_px
        tga_key = ium.resolve_terrain_tga(tn, tbig_lower)
        atlas_slots.append({"slot": slot, "name": tn, "tga": tga_key or ""})
        if tga_key:
            im_raw = Image.open(io.BytesIO(tbig.read(tga_key)))
            if im_raw.mode == "RGBA":
                im_d = im_raw
            else:
                # Non-alpha terrain TGAs default to matte specular=0 (no plastic sheen!)
                im_rgb = im_raw.convert("RGB")
                im_d = Image.merge("RGBA", (*im_rgb.split(), Image.new("L", im_rgb.size, 0)))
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

    # Decode real EA BlendTileData v27 18-byte directional blend descriptions (1:1 SAGE engine vertex alpha!)
    # Byte layout verified directly from map_mp_2_rao1.map:
    #   0..3: uint32 secondary_tile (>> 2 = base tile)
    #   4: horizontal, 5: vertical, 6: rightDiagonal, 7: leftDiagonal
    #   8: flags (bit 0 = inverted), 9: longDiagonal
    blends_arr = struct.unpack_from(f"<{num_tiles_total}H", btd, 4 + num_tiles_total * 2)
    extra_blends_arr = struct.unpack_from(f"<{num_tiles_total}H", btd, 4 + num_tiles_total * 4)
    p_blend = p_tex + 8  # skip 8-byte header before 18-byte blend records
    blend_sec_cls = [0] * (num_blend + 1)
    blend_ids = [0] * (num_blend + 1)
    blend_dir_code = [0] * (num_blend + 1)
    for bi in range(1, num_blend):
        off = p_blend + (bi - 1) * 18
        if off + 10 > len(btd):
            break
        sec_tile = struct.unpack_from("<I", btd, off)[0]
        horiz, vert, rdiag, ldiag, flags_b, long_d = struct.unpack_from("<6B", btd, off + 4)
        blend_ids[bi] = sec_tile
        sb = sec_tile >> 2
        blend_sec_cls[bi] = base_to_cls[sb] if sb < max_tid else 0
        inv = (flags_b & 1) != 0
        ld = (long_d != 0)
        # Encode exact EA directional blend mode into 1..12 (0 = none):
        #   1/2: horiz / horiz+inv, 3/4: vert / vert+inv
        #   5/6: rdiag short / +inv, 7/8: rdiag long / +inv
        #   9/10: ldiag short / +inv, 11/12: ldiag long / +inv
        code = 0
        if horiz:
            code = 2 if inv else 1
        elif vert:
            code = 4 if inv else 3
        elif rdiag:
            code = (8 if inv else 7) if ld else (6 if inv else 5)
        elif ldiag:
            code = (12 if inv else 11) if ld else (10 if inv else 9)
        blend_dir_code[bi] = code

    # Splat control map (w x h):
    #   R = primary slot (s0*6+3)
    #   G = EA hand-painted 2nd slot (s1*6+3)
    #   B = EA exact directional blend_code (code*16+8, 0..12)
    # Extra splat map (w x h):
    #   R = EA hand-painted 3rd slot (s2*6+3)
    #   G = EA exact directional blend_code2 (code*16+8, 0..12)
    splat_im = Image.new("RGBA", (w, h))
    splat_px = splat_im.load()
    splat_extra_im = Image.new("RGB", (w, h), (0, 0, 0))
    splat_extra_px = splat_extra_im.load()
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
                c1 = blend_dir_code[b_idx] if s1 != s0 else 0
            else:
                s1, c1 = s0, 0
            # Encode slot index with stride=6 (42 * 6 = 252 <= 255) & exact directional blend code with stride=16
            phase1 = blend_phase(blend_ids[b_idx], rx, gy) if c1 else 0
            splat_px[rx, rz] = (s0 * stride + stride // 2, s1 * stride + stride // 2, c1 * 16 + 8 if c1 > 0 else 0, 255 - phase1)
            eb_idx = extra_blends_arr[gy * w + rx]
            if 0 < eb_idx < len(blend_sec_cls):
                s2 = cls_to_slot.get(blend_sec_cls[eb_idx], s0)
                c2 = blend_dir_code[eb_idx] if (s2 != s0 and s2 != s1) else 0
                if c2 > 0:
                    splat_extra_px[rx, rz] = (s2 * stride + stride // 2, c2 * 16 + 8, blend_phase(blend_ids[eb_idx], rx, gy))

            # Water depth map: R = normalized depth (0..1 -> 0..115 SAGE units matching LUTDepthTint curve)
            zs = h_grid(rx, gy)
            wx_cell = (rx - border) * 10.0
            wy_cell = (gy - border) * 10.0
            wz_here = water_height_at_sage(wx_cell, wy_cell)
            if wz_here is None:
                d_byte = 0
                s_byte = 0
                land_b = 255
            else:
                depth = max(0.0, wz_here - zs)
                d_byte = min(255, int(round(min(1.0, depth / 115.0) * 255.0)))
                shore = max(0.0, min(1.0, 1.0 - abs(zs - wz_here) / 16.0))
                s_byte = min(255, int(round(shore * 255.0)))
                land_b = 255 if zs >= wz_here + 0.5 else (128 if zs >= wz_here - 2.0 else 0)
            depth_px[rx, rz] = (d_byte, s_byte, land_b, 255)

    splat_im.save(out_dir / "terrain_splat.png", format="PNG")
    splat_extra_im.save(out_dir / "terrain_splat_extra.png", format="PNG")
    depth_im.save(out_dir / "water_depth.png", format="PNG")
    print(f"  Exported {atlas_cols}x{atlas_rows} ({len(top_cls)}/{num_tex} {tile_px}px slots) albedo/normal atlas + 3-layer EA hand-painted splat + water depth ({time.time() - t0:.1f}s)", flush=True)

    # 3. Parse ObjectsList -> Roads & All Native 3D Static Props
    pool = ium.StreamPool(args.game, mbig, map_dir_prefix)
    if shared_root and not (shared_root / "props/sea_ore.json.bin").exists():
        export_sea_ore(pool, shared_root)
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
    road_nrm_exported: dict[str, str] = {}
    road_width_sage: dict[str, float] = {}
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
                    rbin = pool.get_bin(rrow)
                    # Authentic EA Road binary definition: float[3] = RoadWidth in SAGE units (65.0 for YucatanDirtRoad01!)
                    rw_sage = 65.0
                    if len(rbin) >= 16:
                        cand_w = struct.unpack_from("<f", rbin, 12)[0]
                        if 15.0 <= cand_w <= 160.0:
                            rw_sage = float(cand_w)
                    road_width_sage[tn] = rw_sage
                    rrefs = pool.ref_names(rrow)
                    tex_ref = next((rn for rn in rrefs if rn.startswith("Texture:") and "_nrm" not in rn.lower()), "")
                    nrm_ref = next((rn for rn in rrefs if rn.startswith("Texture:") and "_nrm" in rn.lower()), "")
                    png_file = ""
                    nrm_file = ""
                    if tex_ref:
                        png_file = "road_" + ium.safe_id(tn) + ".png"
                        if not (shared_root is not None and (tex_dir / png_file).exists()):
                            trow = pool.rows_by_name.get(tex_ref.lower())
                            if trow:
                                im = ium.decode_dds_to_image(pool.get_bin(trow))
                                if im:
                                    _atomic_save_img(im, tex_dir / png_file, format="PNG", optimize=True)
                                else:
                                    png_file = ""
                            else:
                                png_file = ""
                    if nrm_ref:
                        nrm_file = "road_" + ium.safe_id(tn) + "_nrm.png"
                        if not (shared_root is not None and (tex_dir / nrm_file).exists()):
                            nrow = pool.rows_by_name.get(nrm_ref.lower())
                            if nrow:
                                imn = ium.decode_dds_to_image(pool.get_bin(nrow))
                                if imn:
                                    _atomic_save_img(imn.convert("RGB"), tex_dir / nrm_file, format="PNG", optimize=True)
                                    if "A" in imn.getbands():
                                        _atomic_save_img(imn.getchannel("A"), tex_dir / nrm_file.replace("_nrm.png", "_spec.png"), format="PNG", optimize=True)
                                else:
                                    nrm_file = ""
                            else:
                                nrm_file = ""
                    road_tex_exported[tn] = png_file
                    road_nrm_exported[tn] = nrm_file
                if road_tex_exported[tn]:
                    road_segments.append({
                        "template": tn,
                        "texture": road_tex_exported[tn],
                        "normal": road_nrm_exported.get(tn, ""),
                        "width": round(road_width_sage.get(tn, 65.0) * args.scale, 3),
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
    garrisonable = uprising_civilian_sites.sites(obj[5] for obj in raw_objs)
    for ox, oy, oz, ang, fl, tn in raw_objs:
        if tn in garrisonable:
            continue
        if (fl & 6) != 0:
            continue
        if ("road:" + tn.lower()) in pool.rows_by_name:
            continue
        if not tn or tn in EXCLUDE_EXACT or any(tn.startswith(p) for p in EXCLUDE_PREFIXES):
            continue
        gz_sage = h_world(ox, oy)
        if tn == "OreNode":
            # Retain sea coordinates. The stage selects the OVER_WATER model and waterline.
            wz_here = water_height_at_sage(ox, oy)
            is_underwater_ore = (wz_here is not None and gz_sage < wz_here - 2.0)
            if not ALLOW_ORE_UNDERWATER or not is_underwater_ore:
                continue
        if tn not in prop_catalog and tn not in skipped:
            pid_cand = ium.safe_id(tn)
            cached_prop_file = props_dir / f"{pid_cand}.json"
            if shared_root is not None and cached_prop_file.exists():
                cached_obj = json.loads(cached_prop_file.read_text(encoding="utf-8"))
                prop_catalog[tn] = {
                    "prop_id": pid_cand,
                    "template": tn,
                    "aabb_min": cached_obj["aabb_min"],
                    "aabb_max": cached_obj["aabb_max"],
                    "part_count": len(cached_obj.get("parts", [])),
                }
            else:
                info = extract_prop_hd(pool, tn, args.scale, props_dir, tex_dir, exported_tex)
                if info:
                    prop_catalog[tn] = info
                else:
                    skipped.add(tn)
        if tn in prop_catalog:
            gx_3d = (ox - cx_sage) * args.scale
            gz_3d = -(oy - cy_sage) * args.scale
            eff_z_sage = gz_sage + oz
            # Authentic RA3 CliffWall lip alignment:
            # CliffWall meshes have origin at their top rock rim (y in [-7.0, +0.3]). When a cliff piece sits
            # slightly down the heightfield slope (oz=0, h_at=255..275 next to 280 plateau), snap its top rim
            # flush with the plateau edge so its 3D rocky lip seamlessly caps the terrain mesh without yellow seams!
            if "CLIFFWALL" in tn.upper() and "SEACLIFF" not in tn.upper():
                fx_i = int(round(ox / 10.0 + border))
                fy_i = int(round(oy / 10.0 + border))
                hmax_near = max(h_grid(fx_i + ddx, fy_i + ddy) for ddy in range(-2, 3) for ddx in range(-2, 3))
                if hmax_near > eff_z_sage and (hmax_near - eff_z_sage) <= 35.0:
                    eff_z_sage = hmax_near + 0.5
            elif "SEACLIFFWALL" in tn.upper():
                fx_i = int(round(ox / 10.0 + border))
                fy_i = int(round(oy / 10.0 + border))
                hmax_near = max(h_grid(fx_i + ddx, fy_i + ddy) for ddy in range(-2, 3) for ddx in range(-2, 3))
                if hmax_near > eff_z_sage and (hmax_near - eff_z_sage) <= 25.0:
                    eff_z_sage = hmax_near + 0.5
            gy_3d = vis_y_3d(eff_z_sage)
            placements.append({
                "prop_id": prop_catalog[tn]["prop_id"],
                "template": tn,
                "pos": [round(gx_3d, 3), round(gy_3d, 3), round(gz_3d, 3)],
                "yaw": round(ang, 4),
            })

    print(f"  3D Static Props: {len(placements)} instances across {len(prop_catalog)} unique 3D models (skipped {len(skipped)})", flush=True)

    # 3b. Extract authentic EA RA3 Uprising core water/macro/cloud FX textures into ea_fx/
    ea_fx_dir = ea_fx_shared_dir
    ea_fx_dir.mkdir(parents=True, exist_ok=True)
    lut_key = tbig_lower.get(r"art\terrain\lutdepthtint.tga")
    if lut_key and not (shared_root is not None and (ea_fx_dir / "lut_depth_tint.png").exists()):
        _atomic_save_img(Image.open(io.BytesIO(tbig.read(lut_key))).convert("RGB"), ea_fx_dir / "lut_depth_tint.png", format="PNG", optimize=True)
    ea_stream_textures = [
        ("texture:octave3_nrm", "octave3_nrm.png", "RGBA"),
        ("texture:oceanfoam", "ocean_foam.png", "RGB"),
        ("texture:fxdepthlut", "fx_depth_lut.png", "RGBA"),
        ("texture:fxcaustics", "fx_caustics.png", "RGBA"),
        ("texture:tscloudmed", "ts_cloud_med.png", "RGB"),
        ("texture:tsnoiseurb", "ts_noise_urb.png", "RGB"),
    ]
    fx_ok = 1 if (lut_key or (ea_fx_dir / "lut_depth_tint.png").exists()) else 0
    for ref_key, out_name, mode in ea_stream_textures:
        if shared_root is not None and (ea_fx_dir / out_name).exists():
            fx_ok += 1
            continue
        trow = pool.rows_by_name.get(ref_key)
        if trow:
            im = ium.decode_dds_to_image(pool.get_bin(trow))
            if im is not None:
                _atomic_save_img(im.convert(mode), ea_fx_dir / out_name, format="PNG", optimize=True)
                fx_ok += 1
    # Decode authentic EA HDR A16B16G16R16F cubemap FXOceanCubeMap into 6-face RGBM strip (max range 2.0)
    cube_path = ea_fx_dir / "fx_ocean_cubemap_strip.png"
    if shared_root is not None and cube_path.exists():
        fx_ok += 1
    else:
        crow = pool.rows_by_name.get("texture:fxoceancubemap")
        if crow:
            craw = pool.get_bin(crow)
            doff = craw.find(b"DDS ")
            if doff >= 0:
                cd = craw[doff:]
                _, _, ch, cw, _, _, _ = struct.unpack_from("<7I", cd, 4)
                fcu = struct.unpack_from("<I", cd, 84)[0]
                if fcu == 113 and cw > 0 and ch > 0 and len(cd) >= 128 + cw * ch * 8 * 6:
                    strip = Image.new("RGBA", (cw * 6, ch))
                    spx = strip.load()
                    face_bytes = cw * ch * 8
                    for fi in range(6):
                        vals = struct.unpack_from(f"<{cw * ch * 4}e", cd, 128 + fi * face_bytes)
                        idx = 0
                        x0 = fi * cw
                        for yy in range(ch):
                            for xx in range(cw):
                                r = max(0.0, float(vals[idx])) * 0.5
                                g = max(0.0, float(vals[idx + 1])) * 0.5
                                b = max(0.0, float(vals[idx + 2])) * 0.5
                                idx += 4
                                m = min(1.0, max(r, g, b, 1e-6))
                                m = max(1, min(255, int(math.ceil(m * 255.0)))) / 255.0
                                spx[x0 + xx, yy] = (
                                    max(0, min(255, int(round((r / m) * 255.0)))),
                                    max(0, min(255, int(round((g / m) * 255.0)))),
                                    max(0, min(255, int(round((b / m) * 255.0)))),
                                    max(1, min(255, int(round(m * 255.0)))),
                                )
                    _atomic_save_img(strip, cube_path, format="PNG", optimize=True)
                    fx_ok += 1
    print(f"  EA Uprising FX textures exported: {fx_ok}/8 into {ea_fx_dir.name}/", flush=True)

    # 3b2. Extract authentic EA RA3 Uprising ground decals (scorch craters + normal, build grid decals, hotspot ring)
    ea_decals_dir.mkdir(parents=True, exist_ok=True)
    ea_decal_textures = [
        ("texture:exscorch01", "ex_scorch01.png", "RGBA"),
        ("texture:exscorch01_nrm", "ex_scorch01_nrm.png", "RGB"),
        ("texture:sovietheavyturretscorch", "soviet_heavy_scorch.png", "RGBA"),
        ("texture:decalbuildvalidsegment", "decal_build_valid.png", "RGBA"),
        ("texture:decalbuildinvalidsegment", "decal_build_invalid.png", "RGBA"),
        ("texture:decalbuildpreviewvalidsegment", "decal_build_preview_valid.png", "RGBA"),
        ("texture:decalbuildpreviewinvalidsegment", "decal_build_preview_invalid.png", "RGBA"),
        ("texture:decalhotspot_main_circle", "decal_hotspot_circle.png", "RGBA"),
    ]
    decal_ok = 0
    for ref_key, out_name, mode in ea_decal_textures:
        if shared_root is not None and (ea_decals_dir / out_name).exists():
            decal_ok += 1
            continue
        trow = pool.rows_by_name.get(ref_key)
        if trow:
            im = ium.decode_dds_to_image(pool.get_bin(trow))
            if im is not None:
                _atomic_save_img(im.convert(mode), ea_decals_dir / out_name, format="PNG", optimize=True)
                decal_ok += 1
    print(f"  EA Uprising Ground Decals exported: {decal_ok}/{len(ea_decal_textures)} into {ea_decals_dir.name}/", flush=True)

    # 3c. Export authentic animated 3D RA3 neutral map structures & OreNode (skin.json + animations.json + PBR textures)
    export_map_structures_3d(pool, struct_root, {obj[5] for obj in raw_objs})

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
        "water_y_3d": water_y_3d,
        "height_grid_w": vw,
        "height_grid_h": vh,
        "height_enc_min": h_min_enc,
        "height_enc_max": h_max_enc,
        "atlas_grid": atlas_cols,
        "atlas_cols": atlas_cols,
        "atlas_rows": atlas_rows,
        "slot_stride": stride,
        "has_extra_splat": True,
        "directional_splat": True,
        "texture_period_cells": 8,
        "atlas_slots": atlas_slots,
        "lighting": lighting,
        **export_color_grade(pool, chunks, out_dir),
        "skipped_templates": sorted(skipped),
        "prop_catalog": list(prop_catalog.values()),
        "prop_instance_count": len(placements),
        "road_segment_count": len(road_segments),
    }
    (out_dir / "map_meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    (out_dir / "heightmap.json").write_text(
        json.dumps({"vw": vw, "vh": vh, "height_png": "terrain_height.png", "min_y": h_min_enc, "max_y": h_max_enc}, separators=(",", ":")),
        encoding="utf-8",
    )
    (out_dir / "placements.json").write_text(json.dumps(placements, separators=(",", ":")), encoding="utf-8")
    (out_dir / "roads.json").write_text(json.dumps(road_segments, separators=(",", ":")), encoding="utf-8")

    total_mb = sum(f.stat().st_size for f in out_dir.rglob("*") if f.is_file()) / (1024.0 * 1024.0)
    print(f"=== Done in {time.time() - t0:.1f}s! Total 3D map pack: {total_mb:.2f} MB ===", flush=True)


if __name__ == "__main__":
    main()
