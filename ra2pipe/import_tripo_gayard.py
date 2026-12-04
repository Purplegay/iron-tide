"""
Tripo Multi-View PBR GLB -> Iron Tide RA3 3D Stage Importer for GAYARD (Allied Naval Shipyard).
- Parses 机械起重机3d模型.glb directly (verts, normals, UVs, embedded basecolor / rm / normal textures).
- Converts Allied blue dome rings & crane housing stripes into luminance-preserved neutral RGB + Alpha team_mask
  for live 8-color faction support while keeping silver caissons and industrial yellow crane/claw untouched.
- Splits cleanly into 4 real mechanical parts:
    1. body.bin         (4 offshore caisson pylons + central mechanical deck + ribbed crane tower column)
    2. crane_boom.bin   (rotating upper armored crane housing + yellow lattice jib boom + tip sheave pulley)
    3. crane_cable.bin  (nested stretching taut steel winch cable pinned to boom tip pulley!)
    4. crane_claw.bin   (nested Tripo-sculpted 3-prong yellow grabber claw + top steel hook block)
- Exports both intact `gayard/` and battle-damaged `gayard_damaged/` packs.
"""
import io, json, math, struct
from pathlib import Path
from PIL import Image

ROOT = Path(r'c:\Users\admin\IronTide')
GLB_PATH = Path(r'C:\Users\admin\Downloads\3mf\机械起重机3d模型.glb')
OUT_INTACT = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'gayard'
OUT_DMG    = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'gayard_damaged'
SCRATCH    = Path(r'C:\Users\admin\.gemini\antigravity\brain\4c40fec3-1c0b-4702-9e18-fd3b2db76e67\scratch')

# Measured concentric alignment & cut constants from _profiles.png
PIVOT_X = -0.094
PIVOT_Z =  0.000
Y_WATER_SUBMERGE = 0.055   # lower concrete footing sits solidly in the water

SCALE_XZ = 146.0           # 0.764 * 146 = 111.5 model units (exact 4x4 footprint!)
SCALE_Y  = 112.0           # above-water height ~106 model units (iconic RA2 proportions!)

Y_CRANE_CUT = 0.616        # clean cut right at crane slewing bearing ring
TIP_X_RAW   = 0.406        # jib boom tip pulley X in raw GLB coords
TIP_Y_RAW   = 0.786        # jib boom tip pulley Y in raw GLB coords
CLAW_TOP_Y  = 0.518        # where braided steel cable meets claw hook block

TEX_SIZE = 1024


def load_glb(path: Path):
    data = path.read_bytes()
    off = 12
    chunks = {}
    while off < len(data):
        clen, ctype = struct.unpack_from('<II', data, off)
        off += 8
        chunks[ctype] = data[off:off + clen]
        off += clen
    gltf = json.loads(chunks[0x4E4F534A].decode('utf-8'))
    blob = chunks[0x004E4942]

    def read_acc(idx):
        acc = gltf['accessors'][idx]
        bv = gltf['bufferViews'][acc['bufferView']]
        bo = bv.get('byteOffset', 0) + acc.get('byteOffset', 0)
        count = acc['count']
        fmt_map = {5120: 'b', 5121: 'B', 5122: 'h', 5123: 'H', 5125: 'I', 5126: 'f'}
        cnt_map = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
        c = cnt_map[acc['type']]
        ch = fmt_map[acc['componentType']]
        stride = bv.get('byteStride', struct.calcsize(ch) * c)
        out = []
        for k in range(count):
            v = struct.unpack_from('<' + ch * c, blob, bo + k * stride)
            out.append(v[0] if c == 1 else v)
        return out

    # Extract embedded images
    images = []
    for img in gltf.get('images', []):
        bv = gltf['bufferViews'][img['bufferView']]
        bo = bv.get('byteOffset', 0)
        raw = blob[bo:bo + bv['byteLength']]
        images.append(Image.open(io.BytesIO(raw)))

    # Extract triangles (NOTE: GLTF UV v=0 is already top-left, same as Godot — do NOT flip V!)
    pr = gltf['meshes'][0]['primitives'][0]
    pos = read_acc(pr['attributes']['POSITION'])
    nrm = read_acc(pr['attributes']['NORMAL'])
    uv  = read_acc(pr['attributes']['TEXCOORD_0'])
    idx = read_acc(pr['indices']) if 'indices' in pr else list(range(len(pos)))

    tris = []
    for i in range(0, len(idx), 3):
        a, b, c = idx[i], idx[i + 1], idx[i + 2]
        tris.append((
            (pos[a], nrm[a], uv[a]),
            (pos[b], nrm[b], uv[b]),
            (pos[c], nrm[c], uv[c]),
        ))
    return tris, images


def build_pbr_textures(images, out_dir: Path):
    base_im = images[0].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    rm_im   = images[1].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    norm_im = images[2].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)

    # Stamp a clean 16x16 dark-gunmetal braided-steel patch at bottom-left UV (0..16, 0..16)
    # Wait: check whether UV corner is used by yellow crane! Better: find darkest neutral pixel in base_im!
    bpx = base_im.load()
    dark_uv = (0.50, 0.50)
    best_lum = 999
    for y in range(64, TEX_SIZE - 64, 4):
        for x in range(64, TEX_SIZE - 64, 4):
            r, g, b = bpx[x, y]
            # Look for clean dark neutral gunmetal (not pitch-black shadow, around RGB 45..65)
            if 38 <= r <= 68 and 40 <= g <= 70 and 42 <= b <= 74 and abs(r - b) < 10:
                score = abs(r - 52) + abs(g - 54) + abs(b - 58)
                if score < best_lum:
                    best_lum = score
                    dark_uv = (x / float(TEX_SIZE), y / float(TEX_SIZE))

    alb_team = Image.new('RGBA', (TEX_SIZE, TEX_SIZE))
    apx = alb_team.load()
    mask_vis = Image.new('L', (TEX_SIZE, TEX_SIZE))
    mpx = mask_vis.load()
    red_prev = Image.new('RGB', (TEX_SIZE, TEX_SIZE))
    rpx = red_prev.load()

    team_cnt = 0
    for y in range(TEX_SIZE):
        for x in range(TEX_SIZE):
            r, g, b = bpx[x, y]
            maxc = max(r, g, b)
            minc = min(r, g, b)
            sat = (maxc - minc) / max(1.0, float(maxc))
            br_diff = b - r
            bg_diff = b - g
            if b > 46 and br_diff > 24 and bg_diff > 10 and sat > 0.24:
                t1 = min(1.0, max(0.0, (br_diff - 24.0) / 22.0))
                t2 = min(1.0, max(0.0, (sat - 0.24) / 0.18))
                t = min(1.0, t1 * 0.60 + t2 * 0.40)
                if br_diff > 40 and sat > 0.38:
                    t = 1.0
                carrier = min(255, int(b * 0.78 + g * 0.20 + r * 0.02))
                nr = int(r * (1.0 - t) + carrier * t)
                ng = int(g * (1.0 - t) + carrier * t)
                nb = int(b * (1.0 - t) + carrier * t)
                a = int(round(t * 255.0))
                apx[x, y] = (nr, ng, nb, a)
                mpx[x, y] = a
                if t > 0.5:
                    team_cnt += 1
                lum_c = carrier / 255.0
                tr = min(255, int((0.10 + lum_c * 1.12) * 0.88 * 255))
                tg = min(255, int((0.10 + lum_c * 1.12) * 0.16 * 255))
                tb = min(255, int((0.10 + lum_c * 1.12) * 0.14 * 255))
                rpx[x, y] = (
                    int(r * (1 - t) + tr * t),
                    int(g * (1 - t) + tg * t),
                    int(b * (1 - t) + tb * t),
                )
            else:
                apx[x, y] = (r, g, b, 0)
                mpx[x, y] = 0
                rpx[x, y] = (r, g, b)

    # GLTF metallicRoughness already has R=AO(~255), G=Roughness, B=Metallic!
    out_dir.mkdir(parents=True, exist_ok=True)
    alb_team.save(out_dir / 'albedo_team.png', optimize=True)
    norm_im.save(out_dir / 'normal.png', optimize=True)
    rm_im.save(out_dir / 'orm.png', optimize=True)

    dbg = Image.new('RGB', (512 * 3, 512))
    dbg.paste(base_im.resize((512, 512), Image.Resampling.LANCZOS), (0, 0))
    dbg.paste(mask_vis.convert('RGB').resize((512, 512), Image.Resampling.LANCZOS), (512, 0))
    dbg.paste(red_prev.resize((512, 512), Image.Resampling.LANCZOS), (1024, 0))
    dbg.save(SCRATCH / 'gayard_team_mask_preview.png')
    print(f'Textures saved to {out_dir} (team_mask={team_cnt/(TEX_SIZE*TEX_SIZE)*100:.1f}%, dark_uv={dark_uv})')
    return dark_uv


def lerp_vert(v0, v1, t):
    p0, n0, u0 = v0
    p1, n1, u1 = v1
    p = (p0[0] + (p1[0] - p0[0]) * t, p0[1] + (p1[1] - p0[1]) * t, p0[2] + (p1[2] - p0[2]) * t)
    nx = n0[0] + (n1[0] - n0[0]) * t
    ny = n0[1] + (n1[1] - n0[1]) * t
    nz = n0[2] + (n1[2] - n0[2]) * t
    nl = math.hypot(nx, ny, nz) or 1.0
    n = (nx / nl, ny / nl, nz / nl)
    u = (u0[0] + (u1[0] - u0[0]) * t, u0[1] + (u1[1] - u0[1]) * t)
    return (p, n, u)


def split_tri_y(tri, y_cut: float):
    d = [v[0][1] - y_cut for v in tri]
    below = [i for i in range(3) if d[i] <= 0.0]
    above = [i for i in range(3) if d[i] > 0.0]
    if len(above) == 0:
        return [tri], []
    if len(below) == 0:
        return [], [tri]
    if len(below) == 1:
        i0 = below[0]
        i1 = (i0 + 1) % 3
        i2 = (i0 + 2) % 3
        t01 = -d[i0] / max(1e-9, d[i1] - d[i0])
        t02 = -d[i0] / max(1e-9, d[i2] - d[i0])
        v01 = lerp_vert(tri[i0], tri[i1], t01)
        v02 = lerp_vert(tri[i0], tri[i2], t02)
        return [(tri[i0], v01, v02)], [(v01, tri[i1], tri[i2]), (v01, tri[i2], v02)]
    else:
        i0 = above[0]
        i1 = (i0 + 1) % 3
        i2 = (i0 + 2) % 3
        t01 = d[i0] / max(1e-9, d[i0] - d[i1])
        t02 = d[i0] / max(1e-9, d[i0] - d[i2])
        v01 = lerp_vert(tri[i0], tri[i1], t01)
        v02 = lerp_vert(tri[i0], tri[i2], t02)
        return [(v01, tri[i1], tri[i2]), (v01, tri[i2], v02)], [(tri[i0], v01, v02)]


def make_vertical_cylinder(cx, cz, y0, y1, radius, segs=16, uv=(0.5, 0.5), cap_top=True, cap_bot=True):
    out = []
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        p00 = (cx + radius * c0, y0, cz + radius * s0)
        p01 = (cx + radius * c1, y0, cz + radius * s1)
        p10 = (cx + radius * c0, y1, cz + radius * s0)
        p11 = (cx + radius * c1, y1, cz + radius * s1)
        n0 = (c0, 0.0, s0)
        n1 = (c1, 0.0, s1)
        out.append(((p00, n0, uv), (p01, n1, uv), (p11, n1, uv)))
        out.append(((p00, n0, uv), (p11, n1, uv), (p10, n0, uv)))
        if cap_top:
            ct = ((cx, y1, cz), (0.0, 1.0, 0.0), uv)
            out.append((ct, (p11, (0.0, 1.0, 0.0), uv), (p10, (0.0, 1.0, 0.0), uv)))
        if cap_bot:
            cb = ((cx, y0, cz), (0.0, -1.0, 0.0), uv)
            out.append((cb, (p00, (0.0, -1.0, 0.0), uv), (p01, (0.0, -1.0, 0.0), uv)))
    return out


def make_sheave_wheel(cx, cy, cz, radius, thickness, segs=18, uv=(0.5, 0.5)):
    """Horizontal-axis pulley wheel at jib boom tip (axis along Z)."""
    out = []
    z0, z1 = cz - thickness * 0.5, cz + thickness * 0.5
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        p00 = (cx + radius * c0, cy + radius * s0, z0)
        p01 = (cx + radius * c1, cy + radius * s1, z0)
        p10 = (cx + radius * c0, cy + radius * s0, z1)
        p11 = (cx + radius * c1, cy + radius * s1, z1)
        n0 = (c0, s0, 0.0)
        n1 = (c1, s1, 0.0)
        out.append(((p00, n0, uv), (p10, n0, uv), (p11, n1, uv)))
        out.append(((p00, n0, uv), (p11, n1, uv), (p01, n1, uv)))
        c_front = ((cx, cy, z1), (0.0, 0.0, 1.0), uv)
        c_back  = ((cx, cy, z0), (0.0, 0.0, -1.0), uv)
        out.append((c_front, (p10, (0.0, 0.0, 1.0), uv), (p11, (0.0, 0.0, 1.0), uv)))
        out.append((c_back,  (p01, (0.0, 0.0, -1.0), uv), (p00, (0.0, 0.0, -1.0), uv)))
    return out


def transform_tris(tris, dx=0.0, dz=0.0, tilt_z_deg=0.0, tilt_pivot=(0.0, 62.0, 0.0)):
    out = []
    rad = math.radians(tilt_z_deg)
    ct, st = math.cos(rad), math.sin(rad)
    tx, ty, tz = tilt_pivot
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            mx = (x + dx - PIVOT_X) * SCALE_XZ
            my = (y - Y_WATER_SUBMERGE) * SCALE_Y
            mz = (z + dz - PIVOT_Z) * SCALE_XZ
            nnx, nny, nnz = nx / SCALE_XZ, ny / SCALE_Y, nz / SCALE_XZ
            nl = math.hypot(nnx, nny, nnz) or 1.0
            nnx, nny, nnz = nnx / nl, nny / nl, nnz / nl
            if abs(tilt_z_deg) > 1e-4:
                ox, oy = mx - tx, my - ty
                mx = tx + ox * ct - oy * st
                my = ty + ox * st + oy * ct
                rnx = nnx * ct - nny * st
                rny = nnx * st + nny * ct
                nnx, nny = rnx, rny
            ntri.append(((mx, my, mz), (nnx, nny, nnz), (u, v)))
        out.append(tuple(ntri))
    return out


def write_bin(path: Path, tris, color_rgba=(1.0, 1.0, 1.0, 0.0), uv2=(0.0, 1.0)):
    vert_count = len(tris) * 3
    buf = bytearray(4 + vert_count * 14 * 4)
    struct.pack_into('<I', buf, 0, vert_count)
    off = 4
    bmin = [1e9, 1e9, 1e9]
    bmax = [-1e9, -1e9, -1e9]
    cr, cg, cb, ca = color_rgba
    u2x, u2y = uv2
    for tri in tris:
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            if x < bmin[0]: bmin[0] = x
            if y < bmin[1]: bmin[1] = y
            if z < bmin[2]: bmin[2] = z
            if x > bmax[0]: bmax[0] = x
            if y > bmax[1]: bmax[1] = y
            if z > bmax[2]: bmax[2] = z
            struct.pack_into(
                '<14f', buf, off,
                x, y, z,
                nx, ny, nz,
                cr, cg, cb, ca,
                u, v,
                u2x, u2y,
            )
            off += 56
    path.write_bytes(buf)
    return {
        'min': [round(v, 3) for v in bmin],
        'max': [round(v, 3) for v in bmax],
    }


def main():
    print('Loading GLB:', GLB_PATH.name)
    all_tris, images = load_glb(GLB_PATH)
    print('Total raw triangles:', len(all_tris))

    dark_uv = build_pbr_textures(images, OUT_INTACT)
    OUT_DMG.mkdir(parents=True, exist_ok=True)
    for tname in ('albedo_team.png', 'normal.png', 'orm.png'):
        (OUT_DMG / tname).write_bytes((OUT_INTACT / tname).read_bytes())

    # Separate floating grabber claw first, then slice remaining structure at Y_CRANE_CUT
    body_raw = []
    boom_raw = []
    claw_raw = []

    for tri in all_tris:
        cx = (tri[0][0][0] + tri[1][0][0] + tri[2][0][0]) / 3.0
        cy = (tri[0][0][1] + tri[1][0][1] + tri[2][0][1]) / 3.0
        cz = (tri[0][0][2] + tri[1][0][2] + tri[2][0][2]) / 3.0
        # Floating grabber claw & broken stub sitting out at X > 0.30, Y in (0.24, 0.72), |Z| < 0.14
        if cx > 0.30 and 0.24 < cy < 0.715 and abs(cz) < 0.14:
            # Keep clean claw body (drop tiny stray floating cable specks above Y=0.555)
            if cy <= 0.555:
                claw_raw.append(tri)
            continue
        b, a = split_tri_y(tri, Y_CRANE_CUT)
        body_raw.extend(b)
        boom_raw.extend(a)

    # Solidify slewing ring cut seam on body & crane_boom
    body_raw.extend(make_vertical_cylinder(PIVOT_X, PIVOT_Z, Y_CRANE_CUT - 0.012, Y_CRANE_CUT, 0.088, segs=24, uv=dark_uv))
    boom_raw.extend(make_vertical_cylinder(PIVOT_X, PIVOT_Z, Y_CRANE_CUT, Y_CRANE_CUT + 0.015, 0.085, segs=24, uv=dark_uv))

    # Add crisp grooved dark-steel pulley sheave wheel & housing at the jib boom tip!
    boom_raw.extend(make_sheave_wheel(TIP_X_RAW, TIP_Y_RAW, 0.0, 0.022, 0.016, segs=18, uv=dark_uv))
    boom_raw.extend(make_vertical_cylinder(TIP_X_RAW, 0.0, TIP_Y_RAW - 0.026, TIP_Y_RAW + 0.004, 0.011, segs=14, uv=dark_uv))

    # Recenter claw horizontally onto exact cable drop axis X=TIP_X_RAW, Z=0.0
    claw_dx = TIP_X_RAW - 0.4125
    # Add solid dark-steel winch shackle/hook block at top of claw (Y=0.510..0.545)
    claw_raw_aligned = [
        (
            ((v[0][0] + claw_dx, v[0][1], v[0][2]), v[1], v[2])
            for v in tri
        )
        for tri in claw_raw
    ]
    claw_raw_aligned = [tuple(t) for t in claw_raw_aligned]
    claw_raw_aligned.extend(make_vertical_cylinder(TIP_X_RAW, 0.0, 0.500, 0.538, 0.015, segs=16, uv=dark_uv))

    # Build taut braided dark-steel winch cable from pulley center (TIP_Y_RAW) down to claw hook block (CLAW_TOP_Y)!
    cable_raw = make_vertical_cylinder(TIP_X_RAW, 0.0, CLAW_TOP_Y, TIP_Y_RAW, 0.0046, segs=12, uv=dark_uv)
    # Add compact steel winch shackle collar right above the claw
    cable_raw.extend(make_vertical_cylinder(TIP_X_RAW, 0.0, CLAW_TOP_Y + 0.006, CLAW_TOP_Y + 0.020, 0.009, segs=12, uv=dark_uv))

    print(f'Split tris: body={len(body_raw)}, boom={len(boom_raw)}, cable={len(cable_raw)}, claw={len(claw_raw_aligned)}')

    # Transform intact meshes to Iron Tide model space
    body_m  = transform_tris(body_raw)
    boom_m  = transform_tris(boom_raw)
    cable_m = transform_tris(cable_raw)
    claw_m  = transform_tris(claw_raw_aligned)

    b_bounds  = write_bin(OUT_INTACT / 'body.bin', body_m)
    bo_bounds = write_bin(OUT_INTACT / 'crane_boom.bin', boom_m)
    ca_bounds = write_bin(OUT_INTACT / 'crane_cable.bin', cable_m)
    cl_bounds = write_bin(OUT_INTACT / 'crane_claw.bin', claw_m)

    crane_piv_y = round((Y_CRANE_CUT - Y_WATER_SUBMERGE) * SCALE_Y, 3)
    tip_x = round((TIP_X_RAW - PIVOT_X) * SCALE_XZ, 3)
    tip_y = round((TIP_Y_RAW - Y_WATER_SUBMERGE) * SCALE_Y, 3)
    claw_piv_y = round((CLAW_TOP_Y - Y_WATER_SUBMERGE) * SCALE_Y, 3)
    cable_base_len = round(tip_y - claw_piv_y, 3)

    print(f'Bounds body={b_bounds}')
    print(f'Bounds boom={bo_bounds}')
    print(f'Crane pivot=(0, {crane_piv_y}, 0), Tip=({tip_x}, {tip_y}, 0), CableLen={cable_base_len}')

    manifest = {
        'id': 'GAYARD',
        'faction': 'allied',
        'footprint': [4, 4],
        'base_span': [116, 116],
        'yaw_offset_deg': -90,
        'build_base_y': 0.0,
        'build_max_y': round(bo_bounds['max'][1], 3),
        'build_glow': [0.35, 0.84, 1.0],
        'armor_tex': 'tactical_composite_armor_tex.png',
        'panel_map': 'mtnk_surface.res',
        'pbr_albedo_tex': 'albedo_team.png',
        'pbr_normal_tex': 'normal.png',
        'pbr_orm_tex': 'orm.png',
        'muzzle_local': None,
        'muzzle_part': '',
        'tesla_arcs': False,
        'total_faces': len(body_m) + len(boom_m) + len(cable_m) + len(claw_m),
        'parts': [
            {
                'name': 'body',
                'file': 'body.bin',
                'faces': len(body_m),
                'bounds': b_bounds,
                'anim': None,
            },
            {
                'name': 'crane_boom',
                'file': 'crane_boom.bin',
                'faces': len(boom_m),
                'bounds': bo_bounds,
                'anim': {
                    'type': 'crane_prod',
                    'pivot': [0.0, crane_piv_y, 0.0],
                    'speed': 0.52,
                    'amp': 0.30,
                    'prod_amp': 0.78,
                    'prod_dip': 0.0,
                },
            },
            {
                'name': 'crane_cable',
                'file': 'crane_cable.bin',
                'parent': 'crane_boom',
                'faces': len(cable_m),
                'bounds': ca_bounds,
                'anim': {
                    'type': 'crane_cable_stretch',
                    'pivot': [tip_x, tip_y, 0.0],
                    'base_len': cable_base_len,
                    'speed': 0.95,
                    'idle_drop': 4.8,
                    'prod_drop': 20.0,
                    'swing_speed': 0.52,
                    'swing_amp': 0.055,
                },
            },
            {
                'name': 'crane_claw',
                'file': 'crane_claw.bin',
                'parent': 'crane_boom',
                'faces': len(claw_m),
                'bounds': cl_bounds,
                'anim': {
                    'type': 'crane_hoist',
                    'pivot': [tip_x, tip_y, 0.0],
                    'speed': 0.95,
                    'idle_drop': 4.8,
                    'prod_drop': 20.0,
                    'swing_speed': 0.52,
                    'swing_amp': 0.055,
                },
            },
        ],
        'neons': [
            {
                'pos': [-12.0, round(bo_bounds['max'][1] - 4.0, 2), 0.0],
                'col': [0.38, 0.88, 1.0],
                'rad': 7.2,
                'powerDriven': True,
                'attachPart': 'crane_boom',
            }
        ],
        'fire_sites': [
            {'pos': [34, 42, 34], 'scale': 1.15},
            {'pos': [-28, 38, -28], 'scale': 1.05},
            {'pos': [0, 66, 0], 'scale': 0.95},
        ],
        'decals': [],
    }
    (OUT_INTACT / 'building.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')

    # Battle-damaged variant: scorched tint + drooping crane jib (-6 deg) + dangling cable/claw
    boom_dmg  = transform_tris(boom_raw, tilt_z_deg=-6.0, tilt_pivot=(0.0, crane_piv_y, 0.0))
    db_b  = write_bin(OUT_DMG / 'body.bin', body_m, color_rgba=(0.76, 0.74, 0.72, 0.0))
    dbo_b = write_bin(OUT_DMG / 'crane_boom.bin', boom_dmg, color_rgba=(0.74, 0.72, 0.70, 0.0))
    dca_b = write_bin(OUT_DMG / 'crane_cable.bin', cable_m, color_rgba=(0.72, 0.70, 0.68, 0.0))
    dcl_b = write_bin(OUT_DMG / 'crane_claw.bin', claw_m, color_rgba=(0.74, 0.72, 0.70, 0.0))

    # Recompute tilted boom tip for damaged cable/claw attachment!
    rad = math.radians(-6.0)
    ox, oy = tip_x, tip_y - crane_piv_y
    dtip_x = round(ox * math.cos(rad) - oy * math.sin(rad), 3)
    dtip_y = round(crane_piv_y + ox * math.sin(rad) + oy * math.cos(rad), 3)

    dmg_manifest = json.loads(json.dumps(manifest))
    dmg_manifest['id'] = 'GAYARD_DAMAGED'
    dmg_manifest['parts'][0]['bounds'] = db_b
    dmg_manifest['parts'][1]['bounds'] = dbo_b
    dmg_manifest['parts'][2]['bounds'] = dca_b
    dmg_manifest['parts'][3]['bounds'] = dcl_b
    # Shift damaged cable & claw down to tilted boom tip cleanly
    dmg_manifest['parts'][2]['anim']['pivot'] = [tip_x, tip_y, 0.0]
    dmg_manifest['parts'][3]['anim']['pivot'] = [tip_x, tip_y, 0.0]
    dmg_manifest['parts'][2]['anim']['offset_static'] = [round(dtip_x - tip_x, 3), round(dtip_y - tip_y, 3), 0.0]
    dmg_manifest['parts'][3]['anim']['offset_static'] = [round(dtip_x - tip_x, 3), round(dtip_y - tip_y, 3), 0.0]
    dmg_manifest['parts'][1]['anim']['speed'] = 0.20
    dmg_manifest['parts'][1]['anim']['amp'] = 0.10
    (OUT_DMG / 'building.json').write_text(json.dumps(dmg_manifest, indent=2), encoding='utf-8')
    print('Exported intact & damaged GAYARD packs successfully!')


if __name__ == '__main__':
    main()
