"""Bake a retail Command & Conquer: Red Alert 3 / Uprising multiplayer map into an
Iron Tide native RTS skirmish map pack:
  - data/maps/<id>.json            (elevation, 21-type ramps, cliffs, water, starts, resources, structures)
  - data/maps/ore/<id>.json        (ore growth, variants, regenerative drills)
  - assets/maps/yr/<id>_terrain.png (high-res 3D-lit multi-layer terrain + coral ocean + roads + 3D props)
  - assets/maps/yr/<id>_preview.png (isometric lobby preview aligned to spawn pins)
  - assets/maps/ra3/RA3_*.png/.json (2x SSAA isometric neutral building sprites + detail sheets)

Usage:
    python tools/ra3_mirage/bake_ra3_skirmish_map.py
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import math
import os
import re
import struct
import sys
import time
from collections import Counter, deque
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
IRON_TIDE = ROOT / "iron_tide"
TOOLS = ROOT / "tools/ra3_mirage"
sys.path.insert(0, str(TOOLS))
import extract_uprising as eu
import import_uprising_map as ium
import uprising_civilian_sites

DEFAULT_GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data")

# Exact copy of NativeMaps.RAMP_CORNERS [NE, SE, SW, NW]
RAMP_CORNERS = [
    (0, 0, 0, 0), (0, 1, 1, 0), (0, 0, 1, 1), (1, 0, 0, 1), (1, 1, 0, 0),
    (0, 0, 1, 0), (0, 0, 0, 1), (1, 0, 0, 0), (0, 1, 0, 0), (0, 1, 1, 1),
    (1, 0, 1, 1), (1, 1, 0, 1), (1, 1, 1, 0),
    (0, 1, 2, 1), (1, 0, 1, 2), (2, 1, 0, 1), (1, 2, 1, 0),
]
RAMP_LOOKUP = {tuple(c): i for i, c in enumerate(RAMP_CORNERS)}

# Static 3D decorative templates to bake onto terrain canvas (in visual Z-layer order)
UNDERWATER_PROPS = (
    "YU_SUNKENSHIP03", "YU_Coral01", "YU_CORAL02", "YU_CORAL04",
)
CLIFF_ROCK_PROPS = (
    "YU_CLIFFWALL01", "YU_CLIFFWALL02", "YU_CLIFFWALL03", "YU_CLIFFWALL04",
    "YU_CLIFFWALL05", "YU_CLIFFWALL06", "YU_CLIFFWALL07", "YU_CLIFFWALL08",
    "YU_SEACLIFFWALL01", "YU_SEACLIFFWALL02", "YU_SEACLIFFWALL03",
    "YU_SEACLIFFWALL04", "YU_SEACLIFFWALL05", "YU_SEACLIFFWALL06",
    "YU_LARGEROCKS01", "YU_LARGEROCKS02", "YU_SMALLROCKS01", "YU_SMALLROCKS02",
)
SURFACE_PROPS = (
    "YU_BAMBOOFENCE02", "YU_TIKIIDOL01", "YU_BeachUmbrella02", "SA_UMBRELLA07",
    "SA_VOLLEYNET", "SA_BBOARD", "SA_TOWEL06", "SA_TOWEL08", "CS_Chair02",
    "GC_Auto02", "MY_BEACH06",
    "YU_Bush01", "YU_Bush02", "YU_Bush03", "IL_BUSH01", "IL_BUSH02", "IL_BUSH03",
    "CC_Bush01", "HV_Tree01", "HV_Tree02", "HV_Tree03", "CS_Palm01", "CS_Palm03",
)


def parse_standing_water_areas(chunks: dict) -> list[tuple[float, list[tuple[float, float]]]]:
    areas: list[tuple[float, list[tuple[float, float]]]] = []
    if "StandingWaterAreas" in chunks:
        _, swa = chunks["StandingWaterAreas"]
        p = 0
        cnt = struct.unpack_from("<I", swa, p)[0]; p += 4
        for _ in range(cnt):
            p += 4  # id
            nl = struct.unpack_from("<H", swa, p)[0]; p += 2 + nl
            ll = struct.unpack_from("<H", swa, p)[0]; p += 2 + ll
            p += 4 + 1  # uv_spd + additive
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


def parse_map_objects(chunks: dict, strings: dict) -> list[dict]:
    _, odata = chunks["ObjectsList"]
    pos = 0
    objs = []
    while pos + 10 <= len(odata):
        cid, ver, sz = struct.unpack_from("<IHI", odata, pos)
        pos += 10
        sub = odata[pos:pos + sz]
        pos += sz
        if strings.get(cid) != "Object":
            continue
        ox, oy, oz, ang, flags = struct.unpack_from("<ffffI", sub, 0)
        nlen = struct.unpack_from("<H", sub, 20)[0]
        tname = sub[22:22 + nlen].decode("latin1", errors="ignore")
        tail = sub[22 + nlen:]
        wp = ""
        m = re.search(rb"Player_\d+_Start", tail)
        if m:
            wp = m.group(0).decode("latin1")
        objs.append({
            "name": tname, "x": ox, "y": oy, "z": oz,
            "angle": ang, "flags": flags, "wp": wp,
        })
    return objs


def extract_w3d_parts(pool: ium.StreamPool, template_name: str):
    """Extract raw 3D triangles + PIL textures in SAGE coordinates (X=east, Y=north, Z=up)."""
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
            # Prefer non-damaged/non-rubble/non-garrison container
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

    meshes_to_parse = []
    poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]
    if container:
        for rname in pool.ref_names(container):
            if rname.startswith("W3DHierarchy:"):
                hrow = pool.rows_by_name.get(rname.lower())
                if hrow:
                    poses = ium.parse_hierarchy(pool, hrow)
                    break
        if not poses:
            poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]
        cdata = pool.get_bin(container)
        if len(cdata) >= 16:
            count, ptr = struct.unpack_from("<II", cdata, 8)
            refs = container["references"]
            for i in range(count):
                bone, _, _, ref_idx = struct.unpack_from("<4I", cdata, ptr + 16 * i)
                if 1 <= ref_idx <= len(refs):
                    tr = pool.rows_by_id.get(tuple(refs[ref_idx - 1]))
                    if tr and tr["name"].startswith("W3DMesh:"):
                        nl = tr["name"].lower()
                        if any(skip in nl for skip in ("obbox", "shadow", "collision", "garrison", "_fill", "alertlight", "muzzle", "fx", "decal", "housecolor")):
                            continue
                        meshes_to_parse.append((tr, bone if 0 <= bone < len(poses) else 0))
    else:
        for mrow in direct_meshes:
            meshes_to_parse.append((mrow, 0))

    parts = []
    tex_cache: dict[str, Image.Image | None] = {}
    for m_row, bone_idx in meshes_to_parse:
        b = pool.get_bin(m_row)
        if len(b) < 88:
            continue
        n, stride, start, ds, dp, nb, bp = ium.uint(b, ium.uint(b, 4), 7)
        if n == 0 or stride == 0:
            continue
        decl = b[dp:dp + ds].rstrip(b"\0").decode("latin1")
        fields = {k: (int(o, 16), f) for k, o, f in (s.split(":") for s in decl.split())}
        if "p0" not in fields or "t0" not in fields:
            continue

        attrs = {}
        for k, (offset, fmt) in fields.items():
            if k not in ("p0", "n0", "t0", "i0", "w0"):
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
            continue
        tris = []
        for i in range(tri_count):
            sz, off = ium.uint(b, tri_ptr + i * 24, 2)
            if sz != 3:
                continue
            tri = ium.uint(b, off, 3)
            if max(tri) < n:
                tris.append(tri)
        if not tris:
            continue

        # Texture lookup
        sl, sp, tl, tp, cc, cp = ium.uint(b, 60, 6)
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
            continue
        if diff_asset not in tex_cache:
            trow = pool.rows_by_name.get(diff_asset.lower())
            tex_cache[diff_asset] = ium.decode_dds_to_image(pool.get_bin(trow)) if trow else None
        im = tex_cache[diff_asset]
        if im is None:
            continue

        # Transform vertices to rest pose in SAGE space (X, Y, Z)
        verts = []
        norms = []
        uvs = attrs["t0"]
        p0s = attrs["p0"]
        n0s = attrs.get("n0")
        i0s = attrs.get("i0")
        w0s = attrs.get("w0")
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
            verts.append(v)
            norms.append(nv)

        parts.append({
            "verts": verts, "norms": norms, "uvs": uvs,
            "tris": tris, "tex": im, "alpha_test": alpha_test,
        })
    return parts


def render_w3d_sprite(
    parts: list[dict],
    yaw: float,
    px_per_sage: float,
    iso_y_scale: float = 1.0,
    z_lift_scale: float = 0.55,
    sun_dir: tuple[float, float, float] = (-0.52, 0.42, 0.74),
    max_dim: int = 240,
    ambient: tuple[float, float, float] = (0.48, 0.52, 0.56),
    sun_col: tuple[float, float, float] = (0.88, 0.84, 0.74),
    specular_strength: float = 0.18,
    make_shadow: bool = True,
) -> tuple[Image.Image, Image.Image | None, tuple[int, int]] | None:
    """Software rasterizer for W3D parts with Z-buffer, directional lighting, specular & cast shadow.
    Projection from SAGE world (x=east, y=north, z=up) to image (sx=right, sy=down):
      sx =  rx * px_per_sage
      sy = (-ry * iso_y_scale - rz * z_lift_scale) * px_per_sage
      depth = rz * 1.2 - ry * 0.5
    Returns (rgba_sprite, shadow_mask_or_None, (origin_x, origin_y)).
    """
    if not parts:
        return None
    cy = math.cos(yaw)
    sy = math.sin(yaw)

    # First pass: compute projected bounding box
    all_proj = []
    min_x, max_x = 1e9, -1e9
    min_y, max_y = 1e9, -1e9
    for part in parts:
        proj_v = []
        rot_n = []
        for (vx, vy, vz), (nx, ny, nz) in zip(part["verts"], part["norms"]):
            rx = vx * cy - vy * sy
            ry = vx * sy + vy * cy
            rz = vz
            sx = rx * px_per_sage
            py = (-ry * iso_y_scale - rz * z_lift_scale) * px_per_sage
            depth = rz * 1.4 - ry * 0.55
            if sx < min_x: min_x = sx
            if sx > max_x: max_x = sx
            if py < min_y: min_y = py
            if py > max_y: max_y = py
            proj_v.append((sx, py, depth))
            rnx = nx * cy - ny * sy
            rny = nx * sy + ny * cy
            nl = math.sqrt(rnx * rnx + rny * rny + nz * nz) + 1e-8
            rot_n.append((rnx / nl, rny / nl, nz / nl))
        all_proj.append((part, proj_v, rot_n))

    pad = 4
    w = int(math.ceil(max_x - min_x)) + pad * 2
    h = int(math.ceil(max_y - min_y)) + pad * 2
    if w <= 1 or h <= 1:
        return None
    scale_down = 1.0
    if max(w, h) > max_dim:
        scale_down = max_dim / float(max(w, h))
        w = max(2, int(round(w * scale_down)))
        h = max(2, int(round(h * scale_down)))

    ox = int(round((-min_x + pad) * scale_down))
    oy = int(round((-min_y + pad) * scale_down))

    zbuf = [-1e9] * (w * h)
    rgba = bytearray(w * h * 4)

    sdx, sdy, sdz = sun_dir
    # Halfway vector for subtle specular (view from south-up: (0, -0.5, 0.866))
    hx, hy, hz = sdx, sdy - 0.5, sdz + 0.866
    hl = math.sqrt(hx * hx + hy * hy + hz * hz) + 1e-8
    hx, hy, hz = hx / hl, hy / hl, hz / hl

    for part, proj_v, rot_n in all_proj:
        tex = part["tex"]
        tw, th = tex.size
        tpx = tex.tobytes()
        uvs = part["uvs"]
        for i0, i1, i2 in part["tris"]:
            x0, y0, z0 = proj_v[i0]
            x1, y1, z1 = proj_v[i1]
            x2, y2, z2 = proj_v[i2]
            x0 = (x0 - min_x + pad) * scale_down
            y0 = (y0 - min_y + pad) * scale_down
            x1 = (x1 - min_x + pad) * scale_down
            y1 = (y1 - min_y + pad) * scale_down
            x2 = (x2 - min_x + pad) * scale_down
            y2 = (y2 - min_y + pad) * scale_down

            area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
            if abs(area) < 0.05:
                continue
            inv_area = 1.0 / area

            bx0 = max(0, int(math.floor(min(x0, x1, x2))))
            bx1 = min(w - 1, int(math.ceil(max(x0, x1, x2))))
            by0 = max(0, int(math.floor(min(y0, y1, y2))))
            by1 = min(h - 1, int(math.ceil(max(y0, y1, y2))))
            if bx0 > bx1 or by0 > by1:
                continue

            u0, v0 = uvs[i0]
            u1, v1 = uvs[i1]
            u2, v2 = uvs[i2]

            # Per-triangle average normal lighting (fast & crisp)
            n0, n1, n2 = rot_n[i0], rot_n[i1], rot_n[i2]
            nx = (n0[0] + n1[0] + n2[0]) / 3.0
            ny = (n0[1] + n1[1] + n2[1]) / 3.0
            nz = (n0[2] + n1[2] + n2[2]) / 3.0
            nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
            nx, ny, nz = nx / nl, ny / nl, nz / nl
            # Half-lambert wrap lighting for bright vibrant RA3 look
            ndotl = max(0.0, nx * sdx + ny * sdy + nz * sdz)
            wrap = max(0.0, (nx * sdx + ny * sdy + nz * sdz) * 0.55 + 0.45)
            spec = (max(0.0, nx * hx + ny * hy + nz * hz) ** 14) * specular_strength
            lr = ambient[0] + sun_col[0] * (0.45 * wrap + 0.55 * ndotl) + spec
            lg = ambient[1] + sun_col[1] * (0.45 * wrap + 0.55 * ndotl) + spec
            lb = ambient[2] + sun_col[2] * (0.45 * wrap + 0.55 * ndotl) + spec * 0.95

            for py in range(by0, by1 + 1):
                pyc = py + 0.5
                row_off = py * w
                for px in range(bx0, bx1 + 1):
                    pxc = px + 0.5
                    w0 = ((x1 - pxc) * (y2 - pyc) - (x2 - pxc) * (y1 - pyc)) * inv_area
                    if w0 < -1e-4:
                        continue
                    w1 = ((x2 - pxc) * (y0 - pyc) - (x0 - pxc) * (y2 - pyc)) * inv_area
                    if w1 < -1e-4:
                        continue
                    w2 = 1.0 - w0 - w1
                    if w2 < -1e-4:
                        continue
                    zz = w0 * z0 + w1 * z1 + w2 * z2
                    idx = row_off + px
                    if zz <= zbuf[idx]:
                        continue
                    uu = (w0 * u0 + w1 * u1 + w2 * u2) % 1.0
                    vv = (w0 * v0 + w1 * v1 + w2 * v2) % 1.0
                    tx = int(uu * tw) % tw
                    ty = int(vv * th) % th
                    toff = (ty * tw + tx) * 4
                    ta = tpx[toff + 3]
                    if ta < 96:
                        continue
                    zbuf[idx] = zz
                    poff = idx * 4
                    r = int(min(255, tpx[toff] * lr))
                    g = int(min(255, tpx[toff + 1] * lg))
                    bl = int(min(255, tpx[toff + 2] * lb))
                    rgba[poff] = r
                    rgba[poff + 1] = g
                    rgba[poff + 2] = bl
                    rgba[poff + 3] = 255 if ta >= 180 else ta

    sprite = Image.frombytes("RGBA", (w, h), bytes(rgba))
    shadow = None
    if make_shadow:
        alpha = sprite.getchannel("A")
        # Project subtle shadow offset southeast (+x, +y)
        sh_w = w + 14
        sh_h = h + 14
        sh = Image.new("L", (sh_w, sh_h), 0)
        sh.paste(alpha, (10, 7))
        sh = sh.filter(ImageFilter.GaussianBlur(1.5))
        shadow = sh
    return sprite, shadow, (ox, oy)


def bake_neutral_building_sheet(
    pool: ium.StreamPool,
    template_name: str,
    out_id: str,
    out_dir: Path,
    yaw: float = -0.7854,
    px_per_sage: float = 1.85,
    cell_size: tuple[int, int] = (160, 144),
    origin_y_ratio: float = 0.68,
):
    """Bake a 2x SSAA neutral building sprite sheet (normal + damaged + shadow frames)
    plus a 2x _detail.png crisp specular page compatible with RA2Art.
    """
    parts = extract_w3d_parts(pool, template_name)
    if not parts:
        raise RuntimeError(f"Failed to extract W3D parts for neutral building {template_name}")
    # Render at 2x resolution for SSAA & detail sheet
    res2x = render_w3d_sprite(
        parts, yaw=yaw, px_per_sage=px_per_sage * 2.0,
        iso_y_scale=0.5, z_lift_scale=0.92,
        max_dim=min(cell_size[0] * 2 - 12, cell_size[1] * 2 - 12),
        specular_strength=0.28, make_shadow=False,
    )
    if not res2x:
        raise RuntimeError(f"Failed to render sprite for {template_name}")
    spr2x, _, (ox2, oy2) = res2x

    cw2, ch2 = cell_size[0] * 2, cell_size[1] * 2
    cx2 = cw2 // 2
    cy2 = int(round(ch2 * origin_y_ratio))

    def place_centered(src: Image.Image) -> Image.Image:
        canvas = Image.new("RGBA", (cw2, ch2), (0, 0, 0, 0))
        px = cx2 - ox2
        py = cy2 - oy2
        # Clamp inside canvas while keeping footprint centered
        px = max(2, min(cw2 - src.width - 2, px))
        py = max(2, min(ch2 - src.height - 2, py))
        canvas.alpha_composite(src, (px, py))
        return canvas

    normal2x = place_centered(spr2x)
    # Create battle-damaged frame (charred tint + dark scorch patches)
    dmg2x = normal2x.copy()
    rgb_d = ImageEnhance.Brightness(dmg2x.convert("RGB")).enhance(0.68)
    rgb_d = ImageEnhance.Color(rgb_d).enhance(0.65)
    dmg2x = Image.merge("RGBA", (*rgb_d.split(), dmg2x.getchannel("A")))

    # Create cast shadow frame (skewed southeast silhouette, kept safely inside frame bounds)
    def make_shadow_frame(src: Image.Image) -> Image.Image:
        a = src.getchannel("A")
        sh = Image.new("RGBA", (cw2, ch2), (0, 0, 0, 0))
        a_skew = a.transform((cw2, ch2), Image.Transform.AFFINE, (1.06, -0.32, -cw2 * 0.04, 0.0, 1.38, -cy2 * 0.36), resample=Image.Resampling.BILINEAR)
        a_skew = a_skew.point(lambda v: int(v * 0.44))
        sh.paste((12, 18, 26, 255), (0, 0), a_skew)
        return sh

    sh_norm2x = make_shadow_frame(normal2x)
    sh_dmg2x = make_shadow_frame(dmg2x)

    # Assemble 4-frame horizontal sheet: [normal, damaged, shadow_normal, shadow_damaged]
    sheet2x = Image.new("RGBA", (cw2 * 4, ch2), (0, 0, 0, 0))
    for i, fr in enumerate([normal2x, dmg2x, sh_norm2x, sh_dmg2x]):
        sheet2x.paste(fr, (i * cw2, 0))

    cw, ch = cell_size
    sheet1x = sheet2x.resize((cw * 4, ch), Image.Resampling.LANCZOS)

    out_dir.mkdir(parents=True, exist_ok=True)
    sheet1x.save(out_dir / f"{out_id}.png", format="PNG", optimize=True)
    sheet2x.save(out_dir / f"{out_id}_detail.png", format="PNG", optimize=True)

    meta = {
        "id": out_id,
        "source": f"RA3 Uprising > map_mp_2_rao1 > {template_name}",
        "cell": [cw, ch],
        "cols": 4,
        "count": 4,
        "rects": [{"i": i, "x": i * cw, "y": 0, "w": cw, "h": ch} for i in range(4)],
        "dmg": 1,
        "shadow_start": 2,
    }
    (out_dir / f"{out_id}.json").write_text(json.dumps(meta, separators=(",", ":")), encoding="utf-8")
    print(f"  Baked neutral RA3 building {out_id} ({template_name}): 1x={sheet1x.size}, 2x={sheet2x.size}", flush=True)


def slope_edge_passable(elev: dict, ramp: dict, a: tuple[int, int], b: tuple[int, int]) -> bool:
    if a == b:
        return True
    za = elev.get(a, 255)
    zb = elev.get(b, 255)
    if za == 255 or zb == 255:
        return False
    ra = ramp.get(a, 0)
    rb = ramp.get(b, 0)
    if za == zb and ra == 0 and rb == 0:
        return True
    ca = RAMP_CORNERS[ra]
    cb = RAMP_CORNERS[rb]
    du = b[0] - a[0]
    dv = b[1] - a[1]
    if du == 0 and dv == 1:
        return (za + ca[1] == zb + cb[0]) and (za + ca[2] == zb + cb[3])
    if du == 0 and dv == -1:
        return (za + ca[0] == zb + cb[1]) and (za + ca[3] == zb + cb[2])
    if du == 1 and dv == 0:
        return (za + ca[0] == zb + cb[3]) and (za + ca[1] == zb + cb[2])
    if du == -1 and dv == 0:
        return (za + ca[3] == zb + cb[0]) and (za + ca[2] == zb + cb[1])
    if du == 1 and dv == 1:
        return za + ca[1] == zb + cb[3]
    if du == 1 and dv == -1:
        return za + ca[0] == zb + cb[2]
    if du == -1 and dv == 1:
        return za + ca[2] == zb + cb[0]
    if du == -1 and dv == -1:
        return za + ca[3] == zb + cb[1]
    return abs(za - zb) <= 1


def main():
    t0 = time.time()
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--game", type=Path, default=DEFAULT_GAME)
    ap.add_argument("--big", default="MapsMultiplayer.big")
    ap.add_argument("--map", default="map_mp_2_rao1")
    ap.add_argument("--out-id", default="ra3_infinity_isle")
    ap.add_argument("--title", default="Infinity Isle")
    ap.add_argument("--sage-per-cell", type=float, default=50.0)
    ap.add_argument("--px-per-cell", type=int, default=24)
    ap.add_argument("--canvas-px-per-tile", type=int, default=4)
    args = ap.parse_args()

    print(f"=== Baking RA3 Skirmish Map: {args.map} -> {args.out_id} ===", flush=True)
    big_path = args.game / args.big
    mbig = eu.Big(big_path)
    map_key = ium.resolve_map_key(mbig, args.map)
    map_dir_prefix = map_key.rsplit("\\", 1)[0] + "\\"
    raw_map = mbig.read(map_key)
    map_sha = hashlib.sha256(raw_map).hexdigest()
    strings, chunks = ium.parse_ckmp(raw_map)

    # 1. HeightMapData (Q8.8 tiles -> * 10 / 256.0 = SAGE world units)
    _, hmd = chunks["HeightMapData"]
    w, h, border = struct.unpack_from("<III", hmd, 0)
    num_borders = struct.unpack_from("<I", hmd, 12)[0]
    bx1, bx2, by1, by2 = struct.unpack_from("<IIII", hmd, 16)
    play_w_tiles = by1 if bx1 == 0 and bx2 == 0 else (w - 2 * border)
    play_h_tiles = by2 if bx1 == 0 and bx2 == 0 else (h - 2 * border)
    # Verify playable dimensions match w - 2*border
    play_w_tiles = w - 2 * border
    play_h_tiles = h - 2 * border
    W_sage = play_w_tiles * 10.0
    H_sage = play_h_tiles * 10.0
    cx_sage = W_sage * 0.5
    cy_sage = H_sage * 0.5

    u16s = struct.unpack_from(f"<{w * h}H", hmd, 16 + num_borders * 16 + 4)
    water_areas = parse_standing_water_areas(chunks)
    water_z = parse_standing_water_height(chunks)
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

    print(f"  HeightMap: {w}x{h} border={border}, playable={play_w_tiles}x{play_h_tiles} ({W_sage:.0f}x{H_sage:.0f} SAGE), water_z={water_z:.1f} (areas={len(water_polys)})", flush=True)

    def h_grid(gx: int, gy: int) -> float:
        gx = max(0, min(w - 1, gx))
        gy = max(0, min(h - 1, gy))
        return u16s[gy * w + gx] * 10.0 / 256.0

    def h_world(wx: float, wy: float) -> float:
        fx = wx / 10.0 + border
        fy = wy / 10.0 + border
        ix = int(math.floor(fx))
        iy = int(math.floor(fy))
        tx = fx - ix
        ty = fy - iy
        h00 = h_grid(ix, iy)
        h10 = h_grid(ix + 1, iy)
        h01 = h_grid(ix, iy + 1)
        h11 = h_grid(ix + 1, iy + 1)
        return (h00 * (1.0 - tx) + h10 * tx) * (1.0 - ty) + (h01 * (1.0 - tx) + h11 * tx) * ty

    def slope_world(wx: float, wy: float, span: float = 20.0) -> float:
        dzx = (h_world(wx + span, wy) - h_world(wx - span, wy)) / (2.0 * span)
        dzy = (h_world(wx, wy + span) - h_world(wx, wy - span)) / (2.0 * span)
        return math.hypot(dzx, dzy)

    # 2. Coordinate mapping (SAGE <-> Iron Tide (u, v))
    spc = args.sage_per_cell
    inv_sqrt2 = 1.0 / math.sqrt(2.0)
    span_uv = (W_sage + H_sage) * inv_sqrt2 / spc
    side = int(math.ceil(span_uv)) + 4
    if side % 2 == 1:
        side += 1
    u_c = side * 0.5
    v_c = side * 0.5
    print(f"  Iron Tide grid: side={side}, CELL=55 ({side * 55}x{side * 55} world), terrain PNG={side * args.px_per_cell}x{side * args.px_per_cell}", flush=True)

    def sage_to_uv(wx: float, wy: float) -> tuple[float, float]:
        dx = (wx - cx_sage) / spc
        dy = (wy - cy_sage) / spc
        return (u_c + (dx + dy) * inv_sqrt2, v_c + (dx - dy) * inv_sqrt2)

    def uv_to_sage(u: float, v: float) -> tuple[float, float]:
        du = u - u_c
        dv = v - v_c
        return (cx_sage + (du + dv) * (spc * inv_sqrt2), cy_sage + (du - dv) * (spc * inv_sqrt2))

    # 3. Parse ObjectsList & StreamPool
    objs = parse_map_objects(chunks, strings)
    pool = ium.StreamPool(args.game, mbig, map_dir_prefix)

    # Extract road segments
    road_segments = []
    road_tex_images: dict[str, Image.Image] = {}
    idx = 0
    while idx < len(objs):
        o = objs[idx]
        tn = o["name"]
        if ("road:" + tn.lower()) in pool.rows_by_name and (o["flags"] & 2) and idx + 1 < len(objs):
            nxt = objs[idx + 1]
            if nxt["name"] == tn and (nxt["flags"] & 4):
                road_segments.append((tn, (o["x"], o["y"]), (nxt["x"], nxt["y"])))
                if tn not in road_tex_images:
                    rrow = pool.rows_by_name["road:" + tn.lower()]
                    tex_ref = next((rn for rn in pool.ref_names(rrow) if rn.startswith("Texture:") and "_nrm" not in rn.lower()), "")
                    if tex_ref:
                        trow = pool.rows_by_name.get(tex_ref.lower())
                        if trow:
                            im = ium.decode_dds_to_image(pool.get_bin(trow))
                            if im:
                                road_tex_images[tn] = im
                idx += 2
                continue
        idx += 1
    print(f"  Roads: {len(road_segments)} segments across {len(road_tex_images)} textures", flush=True)

    # Identify key gameplay objects
    starts_sage = []
    ore_nodes_land = []
    ore_nodes_sea = []
    oil_derricks = []
    tiki_huts = []
    obs_posts = []
    cliff_prop_pts = []
    for o in objs:
        tn = o["name"]
        if o["wp"].startswith("Player_"):
            m = re.search(r"Player_(\d+)_Start", o["wp"])
            slot = int(m.group(1)) - 1 if m else len(starts_sage)
            starts_sage.append((slot, o["x"], o["y"]))
        elif tn == "OreNode":
            z = h_world(o["x"], o["y"])
            wz_here = water_height_at_sage(o["x"], o["y"])
            if wz_here is None or z >= wz_here + 2.0:
                ore_nodes_land.append((o["x"], o["y"], z, math.degrees(o["angle"])))
            else:
                ore_nodes_sea.append((o["x"], o["y"], z, math.degrees(o["angle"])))
        elif tn == "OilDerrick":
            oil_derricks.append((o["x"], o["y"]))
        elif tn == "YU_TikiHut01":
            tiki_huts.append((o["x"], o["y"]))
        elif tn == "ObservationPostTechStructure":
            obs_posts.append((o["x"], o["y"]))
        if tn.upper().startswith(("YU_CLIFFWALL", "YU_SEACLIFFWALL")):
            cliff_prop_pts.append((o["x"], o["y"]))
    starts_sage.sort(key=lambda t: t[0])
    print(f"  Gameplay sites: starts={len(starts_sage)}, land_ore={len(ore_nodes_land)}, sea_ore={len(ore_nodes_sea)}, oil={len(oil_derricks)}, tiki={len(tiki_huts)}, obs={len(obs_posts)}", flush=True)

    # 4. Build topological grid: cells, elevation, 21-type ramps, cliffs, roads
    # Classify every playable cell (u, v) whose center lies inside [0, W_sage] x [0, H_sage]
    active_cells: set[tuple[int, int]] = set()
    cell_z_raw: dict[tuple[int, int], float] = {}
    cell_slope: dict[tuple[int, int], float] = {}
    for v in range(side):
        for u in range(side):
            wx, wy = uv_to_sage(u + 0.5, v + 0.5)
            if 0.0 <= wx <= W_sage and 0.0 <= wy <= H_sage:
                active_cells.add((u, v))
                cell_z_raw[(u, v)] = h_world(wx, wy)
                cell_slope[(u, v)] = slope_world(wx, wy, 22.0)

    # Helper: distance to road segment
    def near_road(wx: float, wy: float, thresh: float = 34.0) -> bool:
        t2 = thresh * thresh
        for _, (ax, ay), (bx, by) in road_segments:
            dx, dy = bx - ax, by - ay
            l2 = dx * dx + dy * dy
            if l2 < 1e-4:
                d2 = (wx - ax) ** 2 + (wy - ay) ** 2
            else:
                t = max(0.0, min(1.0, ((wx - ax) * dx + (wy - ay) * dy) / l2))
                px, py = ax + t * dx, ay + t * dy
                d2 = (wx - px) ** 2 + (wy - py) ** 2
            if d2 <= t2:
                return True
        return False

    def near_cliff_prop(wx: float, wy: float, thresh: float = 52.0) -> bool:
        t2 = thresh * thresh
        for cx, cy in cliff_prop_pts:
            if (wx - cx) ** 2 + (wy - cy) ** 2 <= t2:
                return True
        return False

    # Build vertex elevation grid Zv[iv][iu] in {2, 3, 4, 5, 6}
    # Land/water base = 2 (height <= 214), Central highland = 6 (height >= 274)
    LOW_EL = 2
    HIGH_EL = 6
    Zv = [[LOW_EL] * (side + 1) for _ in range(side + 1)]
    for iv in range(side + 1):
        for iu in range(side + 1):
            wx, wy = uv_to_sage(float(iu), float(iv))
            z = h_world(wx, wy)
            if z <= 214.0:
                Zv[iv][iu] = LOW_EL
            elif z >= 274.0:
                Zv[iv][iu] = HIGH_EL
            else:
                frac = (z - 210.0) / 70.0
                Zv[iv][iu] = max(LOW_EL, min(HIGH_EL, int(round(LOW_EL + frac * (HIGH_EL - LOW_EL)))))

    # Classify steep cliff cells vs gentle ramp cells
    is_cliff_cell: dict[tuple[int, int], bool] = {}
    is_ramp_zone: dict[tuple[int, int], bool] = {}
    for (u, v) in active_cells:
        wx, wy = uv_to_sage(u + 0.5, v + 0.5)
        z = cell_z_raw[(u, v)]
        sl = cell_slope[(u, v)]
        # Transition height band between land (210) and highland (280)
        if 213.5 < z < 274.5:
            # Gentle ramp if slope < 0.58 and not sitting on a cliff rock prop
            if sl < 0.58 and not near_cliff_prop(wx, wy, 48.0):
                is_ramp_zone[(u, v)] = True
                is_cliff_cell[(u, v)] = False
            else:
                is_cliff_cell[(u, v)] = True
        elif z >= 200.0 and sl >= 0.72 and near_cliff_prop(wx, wy, 56.0):
            is_cliff_cell[(u, v)] = True
        else:
            is_cliff_cell[(u, v)] = False

    # Relax vertex heights on ramp-zone cells so adjacent vertices on any ramp cell differ by <= 1
    ramp_verts: set[tuple[int, int]] = set()
    for (u, v), ok in is_ramp_zone.items():
        if ok:
            ramp_verts.update([(u, v), (u + 1, v), (u + 1, v + 1), (u, v + 1)])

    for _ in range(16):
        changed = False
        for (u, v), ok in is_ramp_zone.items():
            if not ok:
                continue
            # Ensure 4-connected edges of this ramp cell differ by at most 1
            edges = [((u, v), (u + 1, v)), ((u + 1, v), (u + 1, v + 1)),
                     ((u + 1, v + 1), (u, v + 1)), ((u, v + 1), (u, v))]
            for (x0, y0), (x1, y1) in edges:
                a, b = Zv[y0][x0], Zv[y1][x1]
                if abs(a - b) > 1:
                    mid = (a + b) // 2
                    if a > b:
                        Zv[y0][x0] = mid + 1
                        Zv[y1][x1] = mid
                    else:
                        Zv[y0][x0] = mid
                        Zv[y1][x1] = mid + 1
                    changed = True
        if not changed:
            break

    # Assign final cell land_kind, elevation, ramp
    cell_kind: dict[tuple[int, int], int] = {}
    cell_elev: dict[tuple[int, int], int] = {}
    cell_ramp: dict[tuple[int, int], int] = {}
    for (u, v) in sorted(active_cells):
        wx, wy = uv_to_sage(u + 0.5, v + 0.5)
        z = cell_z_raw[(u, v)]
        # Four corners in RAMP_CORNERS order: [NE, SE, SW, NW]
        c_ne = Zv[v][u + 1]
        c_se = Zv[v + 1][u + 1]
        c_sw = Zv[v + 1][u]
        c_nw = Zv[v][u]
        z_min = min(c_ne, c_se, c_sw, c_nw)
        rel = (c_ne - z_min, c_se - z_min, c_sw - z_min, c_nw - z_min)

        wz_here = water_height_at_sage(wx, wy)
        if wz_here is not None and z < wz_here - 5.5:
            # Deep ocean water (navigable by ships & amphibians)
            cell_kind[(u, v)] = 9
            cell_elev[(u, v)] = LOW_EL
            cell_ramp[(u, v)] = 0
        elif wz_here is not None and z < wz_here + 1.5:
            # Shallow beach/shore (water=2 in NativeMaps; sea cliffs become impassable)
            if is_cliff_cell[(u, v)] or near_cliff_prop(wx, wy, 48.0):
                cell_kind[(u, v)] = 15
                cell_elev[(u, v)] = LOW_EL
                cell_ramp[(u, v)] = 0
            else:
                cell_kind[(u, v)] = 10
                cell_elev[(u, v)] = LOW_EL
                cell_ramp[(u, v)] = 0
        else:
            # Land / ramp / cliff
            if is_cliff_cell[(u, v)] or rel not in RAMP_LOOKUP:
                cell_kind[(u, v)] = 15
                cell_elev[(u, v)] = HIGH_EL if z >= 245.0 else LOW_EL
                cell_ramp[(u, v)] = 0
            else:
                rmp = RAMP_LOOKUP[rel]
                cell_elev[(u, v)] = z_min
                cell_ramp[(u, v)] = rmp
                if near_road(wx, wy, 36.0):
                    cell_kind[(u, v)] = 12  # dirt road
                else:
                    cell_kind[(u, v)] = 13  # clear flat/ramp ground

    # Enforce strict cliff barrier between elevation 2 and elevation 6 where ramp==0
    # (already blocked by slope_edge_passable, and marking high-slope border cells as 15 keeps visuals/minimap clean)
    def land_passable(c: tuple[int, int]) -> bool:
        return cell_kind.get(c, 15) in (11, 12, 13, 14)

    def water_passable(c: tuple[int, int]) -> bool:
        return cell_kind.get(c, 15) in (9, 10)

    def bfs_land(start: tuple[int, int]) -> set[tuple[int, int]]:
        if not land_passable(start):
            return set()
        vis = {start}
        q = deque([start])
        while q:
            cu, cv = q.popleft()
            for du, dv in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                nb = (cu + du, cv + dv)
                if nb in vis or not land_passable(nb):
                    continue
                if du != 0 and dv != 0:
                    if not (land_passable((cu + du, cv)) and land_passable((cu, cv + dv))):
                        continue
                if slope_edge_passable(cell_elev, cell_ramp, (cu, cv), nb):
                    vis.add(nb)
                    q.append(nb)
        return vis

    def bfs_water(start: tuple[int, int]) -> set[tuple[int, int]]:
        if not water_passable(start):
            return set()
        vis = {start}
        q = deque([start])
        while q:
            cu, cv = q.popleft()
            for du, dv in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nb = (cu + du, cv + dv)
                if nb not in vis and water_passable(nb):
                    vis.add(nb)
                    q.append(nb)
        return vis

    # Verify starts, oil, obs, and ramp connectivity!
    starts_json = []
    start_cells = []
    for slot, sx, sy in starts_sage:
        su, sv = sage_to_uv(sx, sy)
        starts_json.append([slot, round(su, 2), round(sv, 2)])
        start_cells.append((int(su), int(sv)))

    # Clear 5x5 flat land around each start
    for scu, scv in start_cells:
        start_level = cell_elev[(scu, scv)]
        for dv in range(-3, 4):
            for du in range(-3, 4):
                c = (scu + du, scv + dv)
                if c in active_cells:
                    cell_kind[c] = 13
                    cell_elev[c] = start_level
                    cell_ramp[c] = 0

    # For pure-sea maps with 0 land ore (e.g. Trench Warfare), adapt the 2 nearest sea ore nodes per start
    # into walkable shallow shoal pads linked to the start pad so land harvesters can mine normally.
    sea_ore_adapted = False
    if not ore_nodes_land and ore_nodes_sea and starts_sage:
        sea_ore_adapted = True
        picked_idx: set[int] = set()
        for _, sx, sy in starts_sage:
            su_i, sv_i = (int(round(v)) for v in sage_to_uv(sx, sy))
            ranked = sorted(range(len(ore_nodes_sea)), key=lambda i: math.hypot(ore_nodes_sea[i][0] - sx, ore_nodes_sea[i][1] - sy))
            for idx_o in ranked[:2]:
                picked_idx.add(idx_o)
                ox, oy, _, _ = ore_nodes_sea[idx_o]
                ou_i, ov_i = (int(round(v)) for v in sage_to_uv(ox, oy))
                # Clear 3x3 shoal pad + narrow 2-cell causeway to start
                for dv in range(-2, 3):
                    for du in range(-2, 3):
                        c = (ou_i + du, ov_i + dv)
                        if c in active_cells:
                            cell_kind[c] = 13
                            cell_elev[c] = LOW_EL
                            cell_ramp[c] = 0
                steps = max(1, int(math.hypot(ou_i - su_i, ov_i - sv_i) * 2))
                for s in range(steps + 1):
                    t = s / float(steps)
                    lu = int(round(su_i + (ou_i - su_i) * t))
                    lv = int(round(sv_i + (ov_i - sv_i) * t))
                    for dv in range(-1, 2):
                        for du in range(-1, 2):
                            c = (lu + du, lv + dv)
                            if c in active_cells:
                                cell_kind[c] = 13
                                cell_elev[c] = LOW_EL
                                cell_ramp[c] = 0
        ore_nodes_land = [ore_nodes_sea[i] for i in sorted(picked_idx)]
        ore_nodes_sea = [ore_nodes_sea[i] for i in range(len(ore_nodes_sea)) if i not in picked_idx]

    reach_p1 = bfs_land(start_cells[0])
    farthest_cell = max(start_cells, key=lambda c: (c[0] - start_cells[0][0]) ** 2 + (c[1] - start_cells[0][1]) ** 2)
    p2_reachable = farthest_cell in reach_p1 if len(start_cells) > 1 else True
    obs_cells = [tuple(int(x) for x in sage_to_uv(*p)) for p in obs_posts]
    obs_reachable = all(pt in reach_p1 for pt in obs_cells)
    oil_cells = [tuple(int(x) for x in sage_to_uv(*p)) for p in oil_derricks]
    oils_reachable = [oc in reach_p1 for oc in oil_cells]
    # Audit each real body of water. Inland and canal maps need not have an ocean ring.
    wet = {cell for cell in active_cells if water_passable(cell)}
    bodies = []
    while wet:
        water = bfs_water(next(iter(wet)))
        bodies.append(len(water))
        wet.difference_update(water)
    sea_ring_ok = None
    if args.map == "map_mp_2_rao1":
        samples = [tuple(map(int, sage_to_uv(x, y))) for x, y in
                   [(250, 1900), (2650, 3550), (5050, 1900), (2650, 250)]]
        sea_ring_ok = set(samples).issubset(bfs_water(samples[0]))
    print(f"  Connected water areas: {sorted(bodies, reverse=True)[:10]}", flush=True)
    ramp_count = sum(1 for r in cell_ramp.values() if r > 0)
    cliff_count = sum(1 for k in cell_kind.values() if k == 15)
    print(
        f"  Topology audit: cells={len(active_cells)}, ramps={ramp_count}, cliffs={cliff_count} | "
        f"P1->P2={p2_reachable}, P1->Obs={obs_reachable}, P1->Oils={oils_reachable}, SeaRing={sea_ring_ok}",
        flush=True,
    )
    if args.map == "map_mp_2_rao1" and not (p2_reachable and obs_reachable and all(oils_reachable) and sea_ring_ok is not False):
        raise RuntimeError(
            f"Connectivity check FAILED! P1->P2={p2_reachable}, Obs={obs_reachable}, "
            f"Oils={oils_reachable}, SeaRing={sea_ring_ok}"
        )

    # 5. Populate resources (6 land OreNodes -> drills + rich ore/gem patches)
    resources = []
    variants = []
    drills = []
    used_ore = set()
    # Keep starts & structures clear of ore
    keep_clear = set()
    for scu, scv in start_cells:
        for dv in range(-4, 5):
            for du in range(-4, 5):
                keep_clear.add((scu + du, scv + dv))
    for ox, oy in oil_derricks + tiki_huts + obs_posts:
        cu, cv = (int(x) for x in sage_to_uv(ox, oy))
        for dv in range(-2, 3):
            for du in range(-2, 3):
                keep_clear.add((cu + du, cv + dv))

    ra3_ore_sites = {}
    for idx_ore, (ox, oy, oz, oyaw) in enumerate(ore_nodes_land):
        ou, ov = sage_to_uv(ox, oy)
        cu, cv = int(round(ou)), int(round(ov))
        # Ensure drill cell is flat land
        if not land_passable((cu, cv)):
            continue
        is_highland = oz > 250.0
        drills.append([cu, cv, "TIBTRE02", 0.0035])
        ra3_ore_sites[f"{cu},{cv}"] = [round(ou * 55.0, 3), round(ov * 55.0, 3), round(oyaw, 3)]
        # Overlap compact high-yield gold/gem resource cells tightly around the 3D OreNode center
        # (compatible with both RA2 harvester gathering and RA3 OreNode center-pad placement!)
        for dv in range(-1, 2):
            for du in range(-1, 2):
                c = (cu + du, cv + dv)
                if c in used_ore or c in keep_clear:
                    continue
                if not land_passable(c) or cell_ramp.get(c, 0) != 0:
                    continue
                if cell_elev.get(c) != cell_elev.get((cu, cv)):
                    continue
                dist = math.hypot(du, dv)
                if dist > 1.45:
                    continue
                used_ore.add(c)
                if is_highland and dist <= 1.05:
                    kind = "gems"
                    stage = 11
                else:
                    kind = "ore"
                    stage = 11
                resources.append([c[0], c[1], kind, stage])
                variants.append(((c[0] * 7 + c[1] * 13) % 12) + 1)
    print(f"  Resources: {len(drills)} drills, {len(resources)} ore/gem tiles", flush=True)

    # 6. Neutral structures (2 OilDerricks, 4 Tiki Huts, 1 Central Observation Post)
    structures = []
    for ox, oy in oil_derricks:
        ou, ov = sage_to_uv(ox, oy)
        structures.append(["CAOILD", round(ou, 2), round(ov, 2), 256])
    for tx, ty in tiki_huts:
        tu, tv = sage_to_uv(tx, ty)
        structures.append(["RA3_TIKIHUT", round(tu, 2), round(tv, 2), 256])
    for ox, oy in obs_posts:
        ou, ov = sage_to_uv(ox, oy)
        structures.append(["RA3_OBSPOST", round(ou, 2), round(ov, 2), 256])

    technology = {
        "HospitalTechStructure": "RA3_HOSPITAL",
        "GarageTechStructure": "RA3_GARAGE",
        "ShipYardTechStructure": "RA3_SHIPYARD",
        "VeterancyTechStructure": "RA3_VETERANCY",
        "AirportTechStructure": "RA3_AIRPORT",
    }
    for obj in objs:
        if obj["name"] in technology:
            u, v = sage_to_uv(obj["x"], obj["y"])
            structures.append([technology[obj["name"]], round(u, 2), round(v, 2), 256])

    site_types = {
        "CAOILD": {
            "strength": "1000", "armor": "steel", "sight": "6",
            "foundation": "2x2", "canbeoccupied": "no", "maxnumberoccupants": "0",
        },
        "RA3_TIKIHUT": {
            "strength": "700", "armor": "wood", "sight": "7",
            "foundation": "2x2", "canbeoccupied": "yes", "maxnumberoccupants": "6",
        },
        "RA3_OBSPOST": {
            "strength": "1200", "armor": "concrete", "sight": "16",
            "foundation": "2x2", "canbeoccupied": "no", "maxnumberoccupants": "0",
            "capturable": "yes",
        },
    }

    civil = uprising_civilian_sites.sites(o["name"] for o in objs)
    for obj in objs:
        if obj["name"] not in civil:
            continue
        token, _, capacity, hp = civil[obj["name"]]
        u, v = sage_to_uv(obj["x"], obj["y"])
        structures.append([token, round(u, 3), round(v, 3), 256, round(obj["angle"], 5)])
        site_types[token] = dict(strength=str(hp), armor="concrete", sight="6", foundation="2x2",
                                 canbeoccupied="yes", maxnumberoccupants=str(capacity))
    for token in technology.values():
        if any(site[0] == token for site in structures):
            site_types[token] = dict(strength="3000", armor="concrete", sight="2", foundation="2x2",
                                     canbeoccupied="no", maxnumberoccupants="0", capturable="yes")

    # Save data/maps/<id>.json and data/maps/ore/<id>.json
    cells_list = [
        [u, v, cell_kind[(u, v)], cell_elev[(u, v)], 0, 0, cell_ramp[(u, v)]]
        for (u, v) in sorted(active_cells)
    ]
    map_doc = {
        "title": args.title,
        "archive": f"{args.big}:{args.map}.map",
        "sha256": map_sha,
        "archive_sha256": map_sha,
        "source_game": "RA3",
        "theater": "TEMPERATE",
        "id": args.out_id,
        "side": side,
        "cell_size": 55,
        "cells": cells_list,
        "resources": resources,
        "starts": starts_json,
        "structures": structures,
        "site_types": site_types,
        "bridges": [],
        "local_size": [0, 0, side, side],
        "adaptation": f"RA3 Uprising {args.title}: retail height grid, terrain, props and starts; Iron Tide path grid and resource economy.",
        "water_components": sorted(bodies, reverse=True),
        "land_connected": bool(p2_reachable),
        "sea_ore_adapted": bool(sea_ore_adapted),
    }
    ore_doc = {
        "variants": variants,
        "drills": drills,
        "ra3_ore_sites": ra3_ore_sites,
        "grows": True,
        "spreads": True,
        "growth_frames": 1800,
        "spread_frames": 2000,
        "growth_chance": 0.08,
        "spread_chance": 0.06,
        "near_scan": 6,
        "far_scan": 48,
    }
    (IRON_TIDE / f"data/maps/{args.out_id}.json").write_text(
        json.dumps(map_doc, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
    )
    (IRON_TIDE / f"data/maps/ore/{args.out_id}.json").write_text(
        json.dumps(ore_doc, ensure_ascii=False, separators=(",", ":")), encoding="utf-8"
    )
    print(f"  Wrote JSON map & ore specs ({time.time() - t0:.1f}s)", flush=True)

    # The fallback sheets are shared. Do not overwrite them for unrelated maps.
    if args.map == "map_mp_2_rao1":
        # 7. Bake neutral RA3 3D buildings (2x SSAA + _detail.png)
        ra3_bld_dir = IRON_TIDE / "assets/maps/ra3"
        bake_neutral_building_sheet(pool, "YU_TikiHut01", "RA3_TIKIHUT", ra3_bld_dir, yaw=-0.7854, px_per_sage=1.60, cell_size=(176, 136), origin_y_ratio=0.70)
        bake_neutral_building_sheet(pool, "ObservationPostTechStructure", "RA3_OBSPOST", ra3_bld_dir, yaw=-0.7854, px_per_sage=1.45, cell_size=(176, 164), origin_y_ratio=0.72)

    # 8. High-Resolution 3D-Lit Terrain Bake in SAGE Space (play_w_tiles * P x play_h_tiles * P)
    P = args.canvas_px_per_tile  # 4 px per SAGE tile -> 2120 x 1520
    CW = play_w_tiles * P
    CH = play_h_tiles * P
    print(f"  Composing 40-layer RA3 terrain canvas ({CW}x{CH})...", flush=True)

    _, btd = chunks["BlendTileData"]
    num_tiles_total = struct.unpack_from("<I", btd, 0)[0]
    tiles_arr = struct.unpack_from(f"<{num_tiles_total}H", btd, 4)
    bitset_bytes = ((w + 7) // 8) * h
    p_tex = 4 + num_tiles_total * 9 + bitset_bytes * 8
    num_bmp, num_blend, num_cliff, num_tex = struct.unpack_from("<4I", btd, p_tex)
    p_tex += 16
    tex_classes = []
    for i in range(num_tex):
        ft, nt, wc, unk = struct.unpack_from("<4I", btd, p_tex)
        p_tex += 16
        nlen = struct.unpack_from("<H", btd, p_tex)[0]
        p_tex += 2
        tname = btd[p_tex:p_tex + nlen].decode("latin1")
        p_tex += nlen
        tex_classes.append((i, ft, nt, tname))

    # Build fast tile_base -> class_idx table
    max_tile_id = max((ft + nt for _, ft, nt, _ in tex_classes), default=1) + 4
    base_to_cls = [0] * max_tile_id
    for ci, ft, nt, _ in tex_classes:
        for k in range(ft, min(max_tile_id, ft + nt)):
            base_to_cls[k] = ci

    # Playable class grid (y=0 at top = North = highest gy)
    cls_grid = bytearray(play_w_tiles * play_h_tiles)
    cls_counts = Counter()
    for py in range(play_h_tiles):
        gy = border + (play_h_tiles - 1 - py)
        row_off = gy * w + border
        out_off = py * play_w_tiles
        for px in range(play_w_tiles):
            base = tiles_arr[row_off + px] >> 2
            ci = base_to_cls[base] if base < max_tile_id else 0
            cls_grid[out_off + px] = ci
            cls_counts[ci] += 1

    tbig = eu.Big(args.game / "Terrain.big")
    tbig_lower = {k.lower(): k for k in tbig.entries}

    # Sun direction for tropical bright lighting (from NW-top to SE)
    sun_dir = (-0.52, 0.42, 0.74)
    sl_len = math.sqrt(sum(c * c for c in sun_dir))
    sun_dir = tuple(c / sl_len for c in sun_dir)

    def make_tiled_layer(tname: str) -> Image.Image:
        tga_key = ium.resolve_terrain_tga(tname, tbig_lower)
        tile_sz = 128  # 128 px = 32 SAGE tiles (320 SAGE units) per repeat -> crisp macro+micro detail
        if not tga_key:
            return Image.new("RGB", (CW, CH), (120, 145, 95))
        im_d = Image.open(io.BytesIO(tbig.read(tga_key))).convert("RGB").resize((tile_sz, tile_sz), Image.Resampling.LANCZOS)
        # Bake subtle normal-map micro-relief directly into the tiled texture!
        nrm_key = tbig_lower.get(tga_key.lower().replace(".tga", "_nrm.tga"))
        if nrm_key:
            im_n = Image.open(io.BytesIO(tbig.read(nrm_key))).convert("RGB").resize((tile_sz, tile_sz), Image.Resampling.LANCZOS)
            db = im_d.tobytes()
            nb = im_n.tobytes()
            out_b = bytearray(len(db))
            sdx, sdy, sdz = sun_dir
            for i in range(0, len(db), 3):
                nx = (nb[i] / 127.5) - 1.0
                ny = (nb[i + 1] / 127.5) - 1.0
                nz = (nb[i + 2] / 127.5) - 1.0
                # Micro bump modulation around 1.0 (0.82 .. 1.18)
                bump = 0.86 + 0.30 * max(0.0, nx * sdx + ny * sdy + nz * sdz)
                out_b[i] = min(255, int(db[i] * bump))
                out_b[i + 1] = min(255, int(db[i + 1] * bump))
                out_b[i + 2] = min(255, int(db[i + 2] * bump))
            im_d = Image.frombytes("RGB", (tile_sz, tile_sz), bytes(out_b))

        tiled = Image.new("RGB", (CW, CH))
        for ty in range(0, CH, tile_sz):
            for tx in range(0, CW, tile_sz):
                tiled.paste(im_d, (tx, ty))
        return tiled

    # Composite layers from most-common base up to fine accents with smooth blurred masks
    ordered_cls = [ci for ci, _ in cls_counts.most_common()]
    base_ci = ordered_cls[0]
    canvas_rgb = make_tiled_layer(tex_classes[base_ci][3])
    for ci in ordered_cls[1:]:
        if cls_counts[ci] < 4:
            continue
        mask_small = Image.frombytes(
            "L", (play_w_tiles, play_h_tiles),
            bytes(255 if b == ci else 0 for b in cls_grid),
        )
        # Upsample & gently feather edges so terrain transitions look organically blended
        mask_big = mask_small.resize((CW, CH), Image.Resampling.BILINEAR).filter(ImageFilter.GaussianBlur(2.2))
        layer_img = make_tiled_layer(tex_classes[ci][3])
        canvas_rgb = Image.composite(layer_img, canvas_rgb, mask_big)

    print(f"  40-layer albedo+normal terrain composed ({time.time() - t0:.1f}s)", flush=True)

    # 9. Compute 3D Height Lighting + Cliff AO + Tropical Coral Ocean Depth Overlay at 530x380 then upsample
    light_b = bytearray(play_w_tiles * play_h_tiles * 3)
    water_rgba = bytearray(play_w_tiles * play_h_tiles * 4)
    sdx, sdy, sdz = sun_dir
    for py in range(play_h_tiles):
        gy = border + (play_h_tiles - 1 - py)
        for px in range(play_w_tiles):
            gx = border + px
            zc = h_grid(gx, gy)
            zx1 = h_grid(gx + 1, gy)
            zx0 = h_grid(gx - 1, gy)
            zy1 = h_grid(gx, gy + 1)
            zy0 = h_grid(gx, gy - 1)
            # 3D surface normal (dx=20, dy=20)
            dzdx = (zx1 - zx0) / 20.0
            dzdy = (zy1 - zy0) / 20.0
            nx, ny, nz = -dzdx, -dzdy, 1.0
            nl = math.sqrt(nx * nx + ny * ny + nz * nz)
            nx /= nl; ny /= nl; nz /= nl

            ndotl = nx * sdx + ny * sdy + nz * sdz
            # Cavity/cliff ambient occlusion: compare center height to 3-tile neighborhood avg
            z_avg = 0.25 * (h_grid(gx + 3, gy) + h_grid(gx - 3, gy) + h_grid(gx, gy + 3) + h_grid(gx, gy - 3))
            ao = max(0.72, min(1.08, 1.0 - (z_avg - zc) * 0.0085))
            # Subtle cliff rock darkening for high relief readability
            slope_mag = math.hypot(dzdx, dzdy)
            # Tropical daylight balance (slightly warm sunlit highlight, cool sky fill)
            lit_r = (0.52 + 0.62 * max(0.0, ndotl)) * ao
            lit_g = (0.54 + 0.59 * max(0.0, ndotl)) * ao
            lit_b = (0.56 + 0.52 * max(0.0, ndotl)) * ao
            # Gentle highland lift so the central plateau pops clearly
            if zc > 250.0:
                lit_r *= 1.05; lit_g *= 1.04; lit_b *= 1.02
            elif slope_mag > 0.75:
                lit_r *= 0.90; lit_g *= 0.88; lit_b *= 0.87

            off3 = (py * play_w_tiles + px) * 3
            light_b[off3] = min(255, max(0, int(lit_r * 215)))
            light_b[off3 + 1] = min(255, max(0, int(lit_g * 215)))
            light_b[off3 + 2] = min(255, max(0, int(lit_b * 215)))

            # Ocean depth shading (depth = water_z - zc), respecting exact StandingWaterAreas polygon
            off4 = (py * play_w_tiles + px) * 4
            wz_here = water_height_at_sage(px * 10.0, (play_h_tiles - 1 - py) * 10.0)
            depth = (wz_here - zc) if wz_here is not None else -999.0
            if depth > -2.5:
                if depth <= 0.5:
                    # Wet sand & gentle white surf foam right along shoreline
                    foam = max(0.0, 1.0 - abs(depth + 0.4) / 2.2)
                    # Add gentle sinusoidal wave texture along shore
                    wave = 0.75 + 0.25 * math.sin(px * 0.42 + py * 0.31)
                    fa = int(min(255, foam * wave * 170))
                    water_rgba[off4] = 228
                    water_rgba[off4 + 1] = 246
                    water_rgba[off4 + 2] = 248
                    water_rgba[off4 + 3] = fa
                else:
                    # Tropical turquoise shoals -> rich sapphire RA3 deep ocean
                    t_shallow = min(1.0, depth / 28.0)
                    t_deep = min(1.0, max(0.0, (depth - 22.0) / 115.0))
                    # Subtle caustic / ocean ripple shimmer
                    rip = (
                        math.sin(px * 0.28 + py * 0.19) * 0.5 +
                        math.sin(px * 0.13 - py * 0.33 + 1.4) * 0.5
                    )
                    # Shallow color (bright turquoise-aqua): (28, 178, 186)
                    # Mid color (rich teal-blue): (14, 114, 158)
                    # Deep color (RA3 royal navy-azure): (10, 56, 108)
                    r = 28 * (1 - t_shallow) + 14 * t_shallow
                    g = 178 * (1 - t_shallow) + 114 * t_shallow
                    b_c = 186 * (1 - t_shallow) + 158 * t_shallow
                    r = r * (1 - t_deep) + 10 * t_deep + rip * 4.0
                    g = g * (1 - t_deep) + 56 * t_deep + rip * 6.5
                    b_c = b_c * (1 - t_deep) + 108 * t_deep + rip * 8.5
                    # Shallow shore foam band at depth 0.5..5.5
                    shore_foam = max(0.0, 1.0 - (depth - 0.5) / 5.2)
                    if shore_foam > 0.0:
                        wf = shore_foam * (0.55 + 0.45 * math.sin(px * 0.55 - py * 0.45))
                        r = r * (1 - wf * 0.65) + 235 * (wf * 0.65)
                        g = g * (1 - wf * 0.65) + 248 * (wf * 0.65)
                        b_c = b_c * (1 - wf * 0.65) + 252 * (wf * 0.65)
                    # Opacity: translucent near shore so coral/sand/wrecks glow through, rich opaque in deep sea
                    alpha = int(min(242, 72 + 125 * t_shallow + 45 * t_deep))
                    water_rgba[off4] = max(0, min(255, int(r)))
                    water_rgba[off4 + 1] = max(0, min(255, int(g)))
                    water_rgba[off4 + 2] = max(0, min(255, int(b_c)))
                    water_rgba[off4 + 3] = alpha

    light_img = Image.frombytes("RGB", (play_w_tiles, play_h_tiles), bytes(light_b)).resize((CW, CH), Image.Resampling.BICUBIC)
    canvas_rgb = ImageChops.multiply(canvas_rgb, light_img)
    # Boost vibrancy slightly toward RA3 tropical palette
    canvas_rgb = ImageEnhance.Brightness(canvas_rgb).enhance(1.18)
    canvas_rgb = ImageEnhance.Color(canvas_rgb).enhance(1.16)
    canvas_rgb = ImageEnhance.Contrast(canvas_rgb).enhance(1.06)
    canvas = canvas_rgb.convert("RGBA")

    # 10. Bake underwater 3D props BEFORE ocean overlay so coral & sunken ships show realistically underwater!
    print("  Baking 3D static props (underwater reefs/wrecks, cliffs, palms, beach props)...", flush=True)
    px_per_sage = P / 10.0  # 0.4 px per SAGE unit

    def sage_to_canvas(wx: float, wy: float) -> tuple[float, float]:
        return (wx * px_per_sage, (H_sage - wy) * px_per_sage)

    # Cache extracted W3D parts & quantized-yaw rendered sprites
    parts_cache: dict[str, list[dict] | None] = {}
    sprite_cache: dict[tuple[str, int], tuple[Image.Image, Image.Image | None, tuple[int, int]] | None] = {}

    def get_prop_sprite(tn: str, yaw: float, make_shadow: bool = True, max_dim: int = 128):
        # Quantize yaw into 16 bins (22.5 deg) for huge speedup while preserving silhouette variety
        qbin = int(round((yaw % math.tau) / (math.tau / 16.0))) % 16
        key = (tn, qbin)
        if key in sprite_cache:
            return sprite_cache[key]
        if tn not in parts_cache:
            parts_cache[tn] = extract_w3d_parts(pool, tn)
        pts = parts_cache[tn]
        if not pts:
            sprite_cache[key] = None
            return None
        qyaw = qbin * (math.tau / 16.0)
        res = render_w3d_sprite(
            pts, yaw=qyaw, px_per_sage=px_per_sage,
            iso_y_scale=1.0, z_lift_scale=0.50,
            sun_dir=sun_dir, max_dim=max_dim, make_shadow=make_shadow,
        )
        sprite_cache[key] = res
        return res

    def paste_props(template_set: tuple[str, ...], with_shadow: bool, max_dim: int = 120, alpha_mul: float = 1.0):
        tset = {t.lower() for t in template_set}
        subset = [o for o in objs if o["name"].lower() in tset and 0 <= o["x"] <= W_sage and 0 <= o["y"] <= H_sage]
        # Painter's order: north (high wy) to south (low wy)
        subset.sort(key=lambda o: -o["y"])
        count = 0
        for o in subset:
            res = get_prop_sprite(o["name"], o["angle"], make_shadow=with_shadow, max_dim=max_dim)
            if not res:
                continue
            spr, sh, (ox, oy) = res
            cx, cy = sage_to_canvas(o["x"], o["y"])
            ix, iy = int(round(cx)) - ox, int(round(cy)) - oy
            if with_shadow and sh is not None:
                sh_rgba = Image.new("RGBA", sh.size, (10, 18, 22, 0))
                sh_rgba.putalpha(sh.point(lambda v: int(v * 0.34)))
                canvas.alpha_composite(sh_rgba, (ix, iy))
            if alpha_mul < 0.99:
                sp = spr.copy()
                sp.putalpha(sp.getchannel("A").point(lambda v: int(v * alpha_mul)))
                canvas.alpha_composite(sp, (ix, iy))
            else:
                canvas.alpha_composite(spr, (ix, iy))
            count += 1
        return count

    n_under = paste_props(UNDERWATER_PROPS, with_shadow=False, max_dim=110, alpha_mul=0.90)

    # Also bake subtle golden ore-reef markers at the 4 sea OreNode positions underwater
    draw_sea = ImageDraw.Draw(canvas, "RGBA")
    for ox, oy, oz, _ in ore_nodes_sea:
        cx, cy = sage_to_canvas(ox, oy)
        r = 16
        draw_sea.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(195, 165, 65, 130), outline=(250, 220, 110, 180), width=2)
        draw_sea.ellipse((cx - 8, cy - 8, cx + 8, cy + 8), fill=(245, 215, 95, 190))

    # Composite ocean water surface on top of seabed & underwater wrecks/coral!
    water_img = Image.frombytes("RGBA", (play_w_tiles, play_h_tiles), bytes(water_rgba)).resize((CW, CH), Image.Resampling.BICUBIC)
    canvas.alpha_composite(water_img)

    # 11. Bake original RA3 dirt roads (YucatanDirtRoad01) onto land with clean feathered alpha
    for tn, (ax, ay), (bx, by) in road_segments:
        rim = road_tex_images.get(tn)
        if rim is None:
            continue
        p0x, p0y = sage_to_canvas(ax, ay)
        p1x, p1y = sage_to_canvas(bx, by)
        dx, dy = p1x - p0x, p1y - p0y
        seg_len = math.hypot(dx, dy)
        if seg_len < 1.0:
            continue
        rw = max(8, int(round(34.0 * px_per_sage)))
        rl = max(2, int(round(seg_len + rw * 0.45)))
        # Crop clean central road strip (avoid DDS edge seam/mip bleed)
        rw_src, rh_src = rim.size
        rim_crop = rim.crop((int(rw_src * 0.08), 0, int(rw_src * 0.92), rh_src))
        strip = rim_crop.resize((rw, rl), Image.Resampling.BILINEAR).convert("RGBA")
        sa = strip.getchannel("A")
        sa_px = sa.load()
        for sy_i in range(rl):
            edge_l = min(1.0, min(sy_i, rl - 1 - sy_i) / max(1.0, rw * 0.45))
            edge_l = edge_l * edge_l * (3.0 - 2.0 * edge_l)
            for sx_i in range(rw):
                edge_w = min(1.0, min(sx_i, rw - 1 - sx_i) / max(1.0, rw * 0.32))
                edge_w = edge_w * edge_w * (3.0 - 2.0 * edge_w)
                sa_px[sx_i, sy_i] = int(sa_px[sx_i, sy_i] * edge_l * edge_w * 0.88)
        strip.putalpha(sa)
        angle_deg = -math.degrees(math.atan2(dx, dy))
        rot = strip.rotate(angle_deg, resample=Image.Resampling.BICUBIC, expand=True)
        mx = int(round((p0x + p1x) * 0.5 - rot.width * 0.5))
        my = int(round((p0y + p1y) * 0.5 - rot.height * 0.5))
        canvas.alpha_composite(rot, (mx, my))

    # 12. Bake above-water 3D cliffs, rocks, palms, tropical trees & beach props
    n_cliffs = paste_props(CLIFF_ROCK_PROPS, with_shadow=True, max_dim=140)
    n_surf = paste_props(SURFACE_PROPS, with_shadow=True, max_dim=115)
    print(f"  Baked 3D static props: underwater={n_under}, cliffs/rocks={n_cliffs}, palms/beach={n_surf} ({time.time() - t0:.1f}s)", flush=True)

    # Sample exact deep-ocean corner color so outside-border ocean blends seamlessly with 0 seam
    canvas_final = canvas.convert("RGB")
    edge_samples = [
        canvas_final.getpixel((4, 4)),
        canvas_final.getpixel((CW - 5, 4)),
        canvas_final.getpixel((4, CH - 5)),
        canvas_final.getpixel((CW - 5, CH - 5)),
    ]
    ocean_bg = tuple(sum(c[i] for c in edge_samples) // 4 for i in range(3))

    # Smoothly feather the outer 28px border of the ocean canvas into ocean_bg for zero hard seam
    fade_mask = Image.new("L", (CW, CH), 255)
    fm_draw = ImageDraw.Draw(fade_mask)
    fade_px = 36
    for i in range(fade_px):
        val = int(255 * (i / float(fade_px)))
        fm_draw.rectangle((i, i, CW - 1 - i, CH - 1 - i), outline=val)
    bg_solid = Image.new("RGB", (CW, CH), ocean_bg)
    canvas_seamless = Image.composite(canvas_final, bg_solid, fade_mask)

    # 13. Exact 45-degree affine transform from SAGE canvas -> Iron Tide (u, v) terrain PNG
    eff_ppc = args.px_per_cell
    if side * eff_ppc > 3216:
        eff_ppc = max(14, 3216 // side)
    T_SIZE = side * eff_ppc
    ppc = float(eff_ppc)
    K = (spc * inv_sqrt2) * px_per_sage / ppc
    a = K
    b = K
    c = cx_sage * px_per_sage - K * (u_c * ppc + v_c * ppc)
    d = -K
    e = K
    f = (H_sage - cy_sage) * px_per_sage + K * (u_c * ppc - v_c * ppc)

    terrain_img = canvas_seamless.transform(
        (T_SIZE, T_SIZE),
        Image.Transform.AFFINE,
        (a, b, c, d, e, f),
        resample=Image.Resampling.BICUBIC,
        fillcolor=ocean_bg,
    )
    terrain_path = IRON_TIDE / f"assets/maps/yr/{args.out_id}_terrain.png"
    terrain_img.save(terrain_path, format="PNG", optimize=True)
    print(f"  Saved terrain PNG: {terrain_path} ({terrain_img.size})", flush=True)

    # 14. Generate isometric lobby preview PNG aligned 1:1 with map_preview.gd spawn bounds
    # map_preview.gd bounds: pos = (u + v, v - u) across all active cells
    u_plus_v = [u + v for (u, v) in active_cells]
    v_minus_u = [v - u for (u, v) in active_cells]
    b_min_x, b_max_x = min(u_plus_v), max(u_plus_v)
    b_min_y, b_max_y = min(v_minus_u), max(v_minus_u)
    # Convert those exact bounds back to SAGE canvas pixel coordinates!
    # u + v = 2*u_c + 2*(wx - cx_sage)/(spc*sqrt(2)) -> wx = cx_sage + (u+v - 2*u_c)*(spc*inv_sqrt2)
    # v - u = -2*(wy - cy_sage)/(spc*sqrt(2))        -> wy = cy_sage - (v-u)*(spc*inv_sqrt2)
    wx0 = cx_sage + (b_min_x - 2.0 * u_c) * (spc * inv_sqrt2)
    wx1 = cx_sage + (b_max_x - 2.0 * u_c) * (spc * inv_sqrt2)
    wy_top = cy_sage - b_min_y * (spc * inv_sqrt2)
    wy_bot = cy_sage - b_max_y * (spc * inv_sqrt2)
    px0 = max(0, int(round(wx0 * px_per_sage)))
    px1 = min(CW, int(round(wx1 * px_per_sage)))
    py0 = max(0, int(round((H_sage - wy_top) * px_per_sage)))
    py1 = min(CH, int(round((H_sage - wy_bot) * px_per_sage)))
    cropped = canvas_final.crop((px0, py0, px1, py1))
    # Isometric 2:1 preview dimensions
    prev_w = 320
    prev_h = max(64, int(round(prev_w * (cropped.height / max(1.0, cropped.width)) * 0.55)))
    preview_img = cropped.resize((prev_w, prev_h), Image.Resampling.LANCZOS)
    preview_path = IRON_TIDE / f"assets/maps/yr/{args.out_id}_preview.png"
    preview_img.save(preview_path, format="PNG", optimize=True)
    print(f"  Saved preview PNG: {preview_path} ({preview_img.size})", flush=True)

    print(f"=== Done in {time.time() - t0:.1f}s! ===", flush=True)


if __name__ == "__main__":
    main()
