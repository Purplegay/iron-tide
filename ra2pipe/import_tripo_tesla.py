r"""
Tripo Multi-View PBR GLB -> Iron Tide RA3 3D Stage Importer for TESLA (Soviet Tesla Coil).
- Parses C:\Users\admin\Downloads\3mf\磁暴线圈.glb directly (19,040 tris + 2K basecolor / rm / normal).
- Uses UV spatial triangle gating (Y < 0.415) so ONLY the 4 Soviet armored buttress fins become
  luminance-preserved neutral RGB + Alpha team_mask for live 8-color faction support, keeping
  copper coil windings, chrome induction rings, conduits & top discharge sphere 100% pure!
- Splits cleanly at the upper mast collar (Y = 0.790) into:
    1. body.bin        (octagonal plinth + 4 armored fins + conduits + 3 chrome induction rings + copper core + mast)
    2. orb_sphere.bin  (mirror-chrome discharge sphere, animated with charge_spin shimmer on collar!)
- Exports both intact `tesla/` and iconic 20°-leaning scorched battle-damaged `tesla_damaged/` packs
  with exact `muzzle_local` & `tesla_arc_spec` (3 chrome ring rims + chrome discharge sphere) for
  real-time 3D multi-tier lightning arcs, corona whips, spark bursts & ElectricBolt targeting.
"""
import io, json, math, struct
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(r'c:\Users\admin\IronTide')
GLB_PATH = Path(r'C:\Users\admin\Downloads\3mf\磁暴线圈.glb')
OUT_INTACT = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'tesla'
OUT_DMG    = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'tesla_damaged'
SCRATCH    = Path(r'C:\Users\admin\.gemini\antigravity\brain\6572345d-80c6-4e92-91b9-43c5b3d6f4df\scratch')

# Uniform scale keeps chrome sphere 100% geometrically spherical & matches classic 1x1 RA2 Tesla Coil proportions:
# Base footprint: 0.4867 * 78.0 = 37.96 (base_span [36, 36]), total height = 78.0
SCALE = 78.0

# Exact measured structural coordinates in raw GLB (Y in [0, 1])
Y_WAIST_RAW   = 0.410   # Narrow neck between base reactor + fins and 3 chrome induction rings (damaged bend pivot)
Y_ORB_CUT_RAW = 0.792   # Crisp collar ring directly beneath top chrome discharge sphere
ORB_Y_RAW     = 0.896   # Exact center of top chrome discharge sphere
ORB_R_RAW     = 0.104   # Exact radius of top chrome discharge sphere

# Measured 3 stacked chrome induction rings (y_raw, outer_radius_raw)
RINGS_RAW = [
    (0.470, 0.136),   # Bottom widest chrome torus ring
    (0.568, 0.114),   # Middle chrome torus ring
    (0.660, 0.091),   # Top chrome torus ring
]

# Damaged tower bend (above Y_WAIST_RAW): dramatic 20° lean along SE-NE oblique axis
DMG_TILT_DEG   = 20.0
DMG_TILT_AZ_DEG = -32.0  # lean toward (+X, -Z) like iconic RA2 damaged Tesla Coil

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

    images = []
    for img in gltf.get('images', []):
        bv = gltf['bufferViews'][img['bufferView']]
        bo = bv.get('byteOffset', 0)
        raw = blob[bo:bo + bv['byteLength']]
        images.append(Image.open(io.BytesIO(raw)))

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


def build_uv_lower_fin_gate(tris, size: int) -> Image.Image:
    """Rasterize UV triangles belonging strictly to the lower armored buttress fins (Y < 0.415),
    with generous UV gutter dilation while explicitly excluding upper coil/copper UV islands."""
    fin_mask = Image.new('L', (size, size), 0)
    upper_mask = Image.new('L', (size, size), 0)
    dr_fin = ImageDraw.Draw(fin_mask)
    dr_up = ImageDraw.Draw(upper_mask)
    for tri in tris:
        cy = (tri[0][0][1] + tri[1][0][1] + tri[2][0][1]) / 3.0
        cr = (
            math.hypot(tri[0][0][0], tri[0][0][2])
            + math.hypot(tri[1][0][0], tri[1][0][2])
            + math.hypot(tri[2][0][0], tri[2][0][2])
        ) / 3.0
        pts = [(tri[k][2][0] * size, tri[k][2][1] * size) for k in range(3)]
        if cy < 0.415 and cr > 0.085:
            dr_fin.polygon(pts, fill=255)
        elif cy >= 0.415:
            dr_up.polygon(pts, fill=255)
    # Dilate fin UV islands across Tripo's UV padding gutters, then subtract dilated upper coil mask
    fin_mask = fin_mask.filter(ImageFilter.MaxFilter(25))
    upper_mask = upper_mask.filter(ImageFilter.MaxFilter(7))
    fpx = fin_mask.load()
    upx = upper_mask.load()
    for y in range(size):
        for x in range(size):
            if upx[x, y] > 128:
                fpx[x, y] = 0
    return fin_mask


def build_pbr_textures(tris, images, out_dir: Path):
    base_im = images[0].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    rm_im   = images[1].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    norm_im = images[2].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)

    fin_gate = build_uv_lower_fin_gate(tris, TEX_SIZE)
    gpx = fin_gate.load()
    bpx = base_im.load()

    # Locate a clean neutral dark-steel UV for sealing the internal collar cut seam
    dark_uv = (0.50, 0.50)
    best_score = 999
    for y in range(64, TEX_SIZE - 64, 4):
        for x in range(64, TEX_SIZE - 64, 4):
            if gpx[x, y] > 0:
                continue
            r, g, b = bpx[x, y]
            if 44 <= r <= 78 and 44 <= g <= 78 and 46 <= b <= 82 and abs(r - g) < 8 and abs(r - b) < 10:
                sc = abs(r - 60) + abs(g - 60) + abs(b - 64)
                if sc < best_score:
                    best_score = sc
                    dark_uv = (x / float(TEX_SIZE), y / float(TEX_SIZE))

    alb_team = Image.new('RGBA', (TEX_SIZE, TEX_SIZE))
    apx = alb_team.load()
    mask_vis = Image.new('L', (TEX_SIZE, TEX_SIZE))
    mpx = mask_vis.load()
    blue_prev = Image.new('RGB', (TEX_SIZE, TEX_SIZE))
    bprev_px = blue_prev.load()

    team_cnt = 0
    for y in range(TEX_SIZE):
        for x in range(TEX_SIZE):
            r, g, b = bpx[x, y]
            if gpx[x, y] > 128:
                maxc = max(r, g, b)
                minc = min(r, g, b)
                sat = (maxc - minc) / max(1.0, float(maxc))
                rg_diff = r - g
                rb_diff = r - b
                if r > 24 and rg_diff > 10 and rb_diff > 9 and sat > 0.15:
                    t1 = min(1.0, max(0.0, (rg_diff - 10.0) / 14.0))
                    t2 = min(1.0, max(0.0, (sat - 0.15) / 0.14))
                    t = min(1.0, t1 * 0.60 + t2 * 0.40)
                    if rg_diff > 22 and sat > 0.26:
                        t = 1.0
                    # Lift deep crimson red slightly into balanced neutral carrier luminance so
                    # Red, Blue, Green, Yellow, Orange & Purple all render vibrant and saturated!
                    carrier = min(255, int(r * 1.18 + g * 0.12 + b * 0.04))
                    nr = int(r * (1.0 - t) + carrier * t)
                    ng = int(g * (1.0 - t) + carrier * t)
                    nb = int(b * (1.0 - t) + carrier * t)
                    a = int(round(t * 255.0))
                    apx[x, y] = (nr, ng, nb, a)
                    mpx[x, y] = a
                    if t > 0.5:
                        team_cnt += 1
                    # Preview in Allied Blue to visually confirm zero red leakage or copper bleed
                    lum_c = carrier / 255.0
                    mul = 0.05 + (lum_c ** 1.12) * 1.04
                    tr = min(255, int(mul * 0.24 * 255))
                    tg = min(255, int(mul * 0.56 * 255))
                    tb = min(255, int(mul * 1.00 * 255))
                    bprev_px[x, y] = (
                        int(r * (1.0 - t) + tr * t),
                        int(g * (1.0 - t) + tg * t),
                        int(b * (1.0 - t) + tb * t),
                    )
                    continue
            apx[x, y] = (r, g, b, 0)
            mpx[x, y] = 0
            bprev_px[x, y] = (r, g, b)

    out_dir.mkdir(parents=True, exist_ok=True)
    alb_team.save(out_dir / 'albedo_team.png', optimize=True)
    norm_im.save(out_dir / 'normal.png', optimize=True)
    rm_im.save(out_dir / 'orm.png', optimize=True)

    SCRATCH.mkdir(parents=True, exist_ok=True)
    dbg = Image.new('RGB', (512 * 3, 512))
    dbg.paste(base_im.resize((512, 512), Image.Resampling.LANCZOS), (0, 0))
    dbg.paste(mask_vis.convert('RGB').resize((512, 512), Image.Resampling.LANCZOS), (512, 0))
    dbg.paste(blue_prev.resize((512, 512), Image.Resampling.LANCZOS), (1024, 0))
    dbg.save(SCRATCH / 'tesla_team_mask_preview.png')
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


def make_vertical_cylinder(cx, cz, y0, y1, radius, segs=18, uv=(0.5, 0.5), cap_top=True, cap_bot=True):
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


def tilt_point_around_waist(p, pivot_y, tilt_deg, az_deg):
    """Tilt a 3D point above pivot_y toward horizontal azimuth az_deg by tilt_deg."""
    x, y, z = p
    az = math.radians(az_deg)
    ca, sa = math.cos(az), math.sin(az)
    # Project into azimuth frame (u along lean dir, v perpendicular)
    u = x * ca + z * sa
    v = -x * sa + z * ca
    dy = y - pivot_y
    rad = math.radians(tilt_deg)
    ct, st = math.cos(rad), math.sin(rad)
    # Tilt +Y toward +u
    nu = u * ct + dy * st
    ndy = -u * st + dy * ct
    nx = nu * ca - v * sa
    nz = nu * sa + v * ca
    return (nx, pivot_y + ndy, nz)


def tilt_vec(n, tilt_deg, az_deg):
    p = tilt_point_around_waist(n, 0.0, tilt_deg, az_deg)
    l = math.hypot(p[0], p[1], p[2]) or 1.0
    return (p[0] / l, p[1] / l, p[2] / l)


def transform_tris(tris, scale=SCALE, damaged_bend=False):
    waist_y = Y_WAIST_RAW * scale
    out = []
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            mx, my, mz = x * scale, y * scale, z * scale
            nn = (nx, ny, nz)
            if damaged_bend and my > waist_y:
                # Smooth blend over first 3 units above waist so no crack opens at the neck!
                k = min(1.0, (my - waist_y) / 3.5)
                deg = DMG_TILT_DEG * k
                mx, my, mz = tilt_point_around_waist((mx, my, mz), waist_y, deg, DMG_TILT_AZ_DEG)
                nn = tilt_vec(nn, deg, DMG_TILT_AZ_DEG)
            ntri.append(((mx, my, mz), nn, (u, v)))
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

    dark_uv = build_pbr_textures(all_tris, images, OUT_INTACT)
    OUT_DMG.mkdir(parents=True, exist_ok=True)
    for tname in ('albedo_team.png', 'normal.png', 'orm.png'):
        (OUT_DMG / tname).write_bytes((OUT_INTACT / tname).read_bytes())

    # Remove stale legacy arc_ring_*.bin if present from procedural version
    for folder in (OUT_INTACT, OUT_DMG):
        for stale in ('arc_ring_a.bin', 'arc_ring_b.bin'):
            p = folder / stale
            if p.exists():
                p.unlink()

    # Cleanly split chrome discharge sphere at Y_ORB_CUT_RAW so it animates smoothly while remaining sealed
    body_raw = []
    orb_raw = []
    for tri in all_tris:
        b, a = split_tri_y(tri, Y_ORB_CUT_RAW)
        body_raw.extend(b)
        orb_raw.extend(a)

    # Seal collar seam with recessed dark-steel cap
    body_raw.extend(make_vertical_cylinder(0.0, 0.0, Y_ORB_CUT_RAW - 0.008, Y_ORB_CUT_RAW, 0.032, segs=20, uv=dark_uv))
    orb_raw.extend(make_vertical_cylinder(0.0, 0.0, Y_ORB_CUT_RAW, Y_ORB_CUT_RAW + 0.008, 0.032, segs=20, uv=dark_uv))

    print(f'Split tris: body={len(body_raw)}, orb_sphere={len(orb_raw)}')

    # Intact meshes
    body_m = transform_tris(body_raw, SCALE, damaged_bend=False)
    orb_m  = transform_tris(orb_raw, SCALE, damaged_bend=False)
    b_bounds = write_bin(OUT_INTACT / 'body.bin', body_m)
    o_bounds = write_bin(OUT_INTACT / 'orb_sphere.bin', orb_m)

    orb_center = [0.0, round(ORB_Y_RAW * SCALE, 3), 0.0]
    orb_radius = round(ORB_R_RAW * SCALE, 3)
    rings_intact = [
        {'pos': [0.0, round(yr * SCALE, 3), 0.0], 'radius': round(rr * SCALE, 3)}
        for (yr, rr) in RINGS_RAW
    ]

    manifest = {
        'id': 'TESLA',
        'faction': 'soviet',
        'footprint': [1, 1],
        'base_span': [36, 36],
        'yaw_offset_deg': 0,
        'build_base_y': 1.5,
        'build_max_y': round(o_bounds['max'][1], 3),
        'build_glow': [0.42, 0.82, 1.0],
        'armor_tex': 'heavy_industrial_armor_tex.png',
        'panel_map': 'htnk_surface.res',
        'pbr_albedo_tex': 'albedo_team.png',
        'pbr_normal_tex': 'normal.png',
        'pbr_orm_tex': 'orm.png',
        'muzzle_local': orb_center,
        'muzzle_part': '',
        'tesla_arcs': True,
        'tesla_arc_spec': {
            'orb': orb_center,
            'orb_radius': orb_radius,
            'rings': rings_intact,
            'axis': [0.0, 1.0, 0.0],
        },
        'total_faces': len(body_m) + len(orb_m),
        'parts': [
            {
                'name': 'body',
                'file': 'body.bin',
                'faces': len(body_m),
                'bounds': b_bounds,
                'anim': None,
            },
            {
                'name': 'orb_sphere',
                'file': 'orb_sphere.bin',
                'faces': len(orb_m),
                'bounds': o_bounds,
                'anim': {
                    'type': 'charge_spin',
                    'pivot': orb_center,
                    'idle_speed': 0.35,
                    'charge_speed': 5.8,
                },
            },
        ],
        'neons': [
            {
                'pos': orb_center,
                'col': [0.26, 0.74, 1.0],
                'rad': 11.2,
                'idle_energy': 0.16,
                'powerDriven': True,
                'chargeDriven': True,
            },
            {
                'pos': rings_intact[1]['pos'],
                'col': [0.18, 0.62, 1.0],
                'rad': 8.2,
                'idle_energy': 0.08,
                'powerDriven': True,
                'chargeDriven': True,
            },
        ],
        'fire_sites': [
            {'pos': [-8.5, 11.0, 8.5], 'scale': 0.72},
            {'pos': [2.5, 42.0, -1.5], 'scale': 0.68},
        ],
        'decals': [],
    }
    (OUT_INTACT / 'building.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')

    # Battle-damaged variant: 20° leaning coil column + scorched metallic/paint tint!
    waist_y = Y_WAIST_RAW * SCALE
    body_dmg = transform_tris(body_raw, SCALE, damaged_bend=True)
    orb_dmg  = transform_tris(orb_raw, SCALE, damaged_bend=True)
    db_bounds = write_bin(OUT_DMG / 'body.bin', body_dmg, color_rgba=(0.74, 0.71, 0.68, 0.0))
    do_bounds = write_bin(OUT_DMG / 'orb_sphere.bin', orb_dmg, color_rgba=(0.78, 0.76, 0.74, 0.0))

    dmg_orb_p = tilt_point_around_waist(tuple(orb_center), waist_y, DMG_TILT_DEG, DMG_TILT_AZ_DEG)
    dmg_orb = [round(v, 3) for v in dmg_orb_p]
    dmg_axis = [round(v, 4) for v in tilt_vec((0.0, 1.0, 0.0), DMG_TILT_DEG, DMG_TILT_AZ_DEG)]
    dmg_rings = []
    for (yr, rr) in RINGS_RAW:
        rp = tilt_point_around_waist((0.0, yr * SCALE, 0.0), waist_y, DMG_TILT_DEG, DMG_TILT_AZ_DEG)
        dmg_rings.append({'pos': [round(v, 3) for v in rp], 'radius': round(rr * SCALE, 3)})
    dmg_fire_mid = tilt_point_around_waist((2.5, 42.0, -1.5), waist_y, DMG_TILT_DEG, DMG_TILT_AZ_DEG)

    dmg_manifest = json.loads(json.dumps(manifest))
    dmg_manifest['id'] = 'TESLA_DAMAGED'
    dmg_manifest['build_max_y'] = round(do_bounds['max'][1], 3)
    dmg_manifest['muzzle_local'] = dmg_orb
    dmg_manifest['tesla_arc_spec'] = {
        'orb': dmg_orb,
        'orb_radius': orb_radius,
        'rings': dmg_rings,
        'axis': dmg_axis,
    }
    dmg_manifest['parts'][0]['bounds'] = db_bounds
    dmg_manifest['parts'][1]['bounds'] = do_bounds
    dmg_manifest['parts'][1]['anim']['pivot'] = dmg_orb
    dmg_manifest['parts'][1]['anim']['idle_speed'] = 0.15
    dmg_manifest['parts'][1]['anim']['charge_speed'] = 4.2
    dmg_manifest['neons'][0]['pos'] = dmg_orb
    dmg_manifest['neons'][0]['rad'] = 9.5
    dmg_manifest['neons'][1]['pos'] = dmg_rings[1]['pos']
    dmg_manifest['neons'][1]['rad'] = 7.0
    dmg_manifest['fire_sites'][1]['pos'] = [round(v, 3) for v in dmg_fire_mid]
    (OUT_DMG / 'building.json').write_text(json.dumps(dmg_manifest, indent=2), encoding='utf-8')

    print(f'Intact orb={orb_center}, rings={rings_intact}')
    print(f'Damaged orb={dmg_orb}, axis={dmg_axis}')
    print('Exported intact & damaged TESLA packs successfully!')


if __name__ == '__main__':
    main()
