"""
Tripo Multi-View PBR GLB -> Iron Tide RA3 3D Stage Importer for:
  1. NAHAND (Soviet Barracks, 苏联士兵雕像3d模型.glb):
     - Rotated -90 deg Y so Conscript statue & front bunker doorway face SE (+Z).
     - Crimson red pedestal trim -> Alpha team_mask (preserving bronze/gold hammer-and-sickle!).
     - Slices double front bunker doors (door_l / door_r, door_slide) + recessed dark armored bunker vestibule.
  2. NAWEAP (Soviet War Factory, 苏联车厂.glb):
     - Rotated -90 deg Y so slanted hammer-and-sickle exit gate faces SE (+Z) and onion dome sits at rear (-Z).
     - Crimson red armor buttresses & gate emblem -> Alpha team_mask.
     - Completes the open/flat factory roof with armored steel cross-girders, twin gantry rails, roof exhaust hatches,
       and an animated sliding overhead factory gantry crane (roof_crane)!
     - Slices twin slanted front blast doors (gate_l / gate_r, door_slide) + deep recessed dark tank assembly hangar.
Exports intact & damaged packs for both buildings.
"""
import io, json, math, struct
from pathlib import Path
from PIL import Image

ROOT = Path(r'c:\Users\admin\IronTide')
OUT_ROOT = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings'
SCRATCH = Path(r'C:\Users\admin\.gemini\antigravity\brain\4c40fec3-1c0b-4702-9e18-fd3b2db76e67\scratch')

NAHAND_GLB = Path(r'C:\Users\admin\Downloads\3mf\苏联士兵雕像3d模型.glb')
NAWEAP_GLB = Path(r'C:\Users\admin\Downloads\3mf\苏联车厂.glb')

TEX_SIZE = 1024


def load_glb(path: Path):
    data = path.read_bytes()
    off = 12
    chunks = {}
    while off < len(data):
        cl, ct = struct.unpack_from('<II', data, off)
        off += 8
        chunks[ct] = data[off:off + cl]
        off += cl
    gltf = json.loads(chunks[0x4E4F534A].decode('utf-8'))
    blob = chunks[0x004E4942]

    def read_acc(idx):
        acc = gltf['accessors'][idx]
        bv = gltf['bufferViews'][acc['bufferView']]
        bo = bv.get('byteOffset', 0) + acc.get('byteOffset', 0)
        fmt_map = {5120: 'b', 5121: 'B', 5122: 'h', 5123: 'H', 5125: 'I', 5126: 'f'}
        cnt_map = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}
        c = cnt_map[acc['type']]
        ch = fmt_map[acc['componentType']]
        stride = bv.get('byteStride', struct.calcsize(ch) * c)
        out = []
        for k in range(acc['count']):
            v = struct.unpack_from('<' + ch * c, blob, bo + k * stride)
            out.append(v[0] if c == 1 else v)
        return out

    images = []
    for img in gltf.get('images', []):
        bv = gltf['bufferViews'][img['bufferView']]
        bo = bv.get('byteOffset', 0)
        images.append(Image.open(io.BytesIO(blob[bo:bo + bv['byteLength']])))

    pr = gltf['meshes'][0]['primitives'][0]
    pos = read_acc(pr['attributes']['POSITION'])
    nrm = read_acc(pr['attributes']['NORMAL'])
    uv  = read_acc(pr['attributes']['TEXCOORD_0'])
    idx = read_acc(pr['indices']) if 'indices' in pr else list(range(len(pos)))

    tris = []
    for i in range(0, len(idx), 3):
        a, b, c = idx[i], idx[i + 1], idx[i + 2]
        tris.append(((pos[a], nrm[a], uv[a]), (pos[b], nrm[b], uv[b]), (pos[c], nrm[c], uv[c])))
    return tris, images


def build_soviet_pbr_textures(tag: str, images, out_intact: Path, out_dmg: Path, protect_gold=False):
    """Extract crimson RED armor -> Alpha team_mask; keep steel/concrete/bronze-gold crisp!"""
    base_im = images[0].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    rm_im   = images[1].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    norm_im = images[2].convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)

    bpx = base_im.load()
    # Find clean dark steel UV, mid steel UV, and pure team-red UV for procedural roof/vestibule parts
    dark_uv = (0.5, 0.5)
    steel_uv = (0.5, 0.5)
    team_uv = (0.5, 0.5)
    best_d, best_s, best_t = 9999, 9999, -1
    for y in range(48, TEX_SIZE - 48, 4):
        for x in range(48, TEX_SIZE - 48, 4):
            r, g, b = bpx[x, y]
            if 18 <= r <= 42 and 18 <= g <= 44 and 20 <= b <= 48 and abs(r - b) < 8:
                sc = abs(r - 28) + abs(g - 30) + abs(b - 33)
                if sc < best_d:
                    best_d = sc
                    dark_uv = (x / float(TEX_SIZE), y / float(TEX_SIZE))
            if 68 <= r <= 118 and 70 <= g <= 120 and 74 <= b <= 126 and abs(r - b) < 10:
                sc = abs(r - 92) + abs(g - 95) + abs(b - 100)
                if sc < best_s:
                    best_s = sc
                    steel_uv = (x / float(TEX_SIZE), y / float(TEX_SIZE))
            if r > 130 and r - g > 70 and r - b > 70 and abs(g - b) < 22:
                sc = (r - g) + (r - b)
                if sc > best_t:
                    best_t = sc
                    team_uv = (x / float(TEX_SIZE), y / float(TEX_SIZE))

    alb_team = Image.new('RGBA', (TEX_SIZE, TEX_SIZE))
    apx = alb_team.load()
    mask_vis = Image.new('L', (TEX_SIZE, TEX_SIZE))
    mpx = mask_vis.load()
    blue_prev = Image.new('RGB', (TEX_SIZE, TEX_SIZE))
    ppx = blue_prev.load()

    team_cnt = 0
    for y in range(TEX_SIZE):
        for x in range(TEX_SIZE):
            r, g, b = bpx[x, y]
            maxc = max(r, g, b)
            minc = min(r, g, b)
            sat = (maxc - minc) / max(1.0, float(maxc))
            rg = r - g
            rb = r - b
            gb = g - b
            # Protect warm bronze/gold hammer & sickle emblem (where G is significantly above B!)
            is_gold = protect_gold and (gb > 18 and g > 48 and (g - b) > rg * 0.42)
            if (not is_gold) and r > 48 and rg > 20 and rb > 24 and sat > 0.28 and gb < 24:
                t1 = min(1.0, max(0.0, (rg - 20.0) / 24.0))
                t2 = min(1.0, max(0.0, (sat - 0.28) / 0.22))
                t = min(1.0, t1 * 0.60 + t2 * 0.40)
                if rg > 38 and sat > 0.44:
                    t = 1.0
                # Luminance-preserving neutral carrier weighted on Red channel
                carrier = min(255, int(r * 0.80 + g * 0.14 + b * 0.06))
                nr = int(r * (1.0 - t) + carrier * t)
                ng = int(g * (1.0 - t) + carrier * t)
                nb = int(b * (1.0 - t) + carrier * t)
                a = int(round(t * 255.0))
                apx[x, y] = (nr, ng, nb, a)
                mpx[x, y] = a
                if t > 0.5:
                    team_cnt += 1
                # Preview recolor in Allied Blue (0.20, 0.54, 1.0)
                lc = carrier / 255.0
                br = min(255, int((0.08 + lc * 1.08) * 0.20 * 255))
                bg = min(255, int((0.08 + lc * 1.08) * 0.54 * 255))
                bb = min(255, int((0.08 + lc * 1.08) * 1.00 * 255))
                ppx[x, y] = (int(r*(1-t)+br*t), int(g*(1-t)+bg*t), int(b*(1-t)+bb*t))
            else:
                apx[x, y] = (r, g, b, 0)
                mpx[x, y] = 0
                ppx[x, y] = (r, g, b)

    out_intact.mkdir(parents=True, exist_ok=True)
    out_dmg.mkdir(parents=True, exist_ok=True)
    for d in (out_intact, out_dmg):
        alb_team.save(d / 'albedo_team.png', optimize=True)
        norm_im.save(d / 'normal.png', optimize=True)
        rm_im.save(d / 'orm.png', optimize=True)

    dbg = Image.new('RGB', (512 * 3, 512))
    dbg.paste(base_im.resize((512, 512), Image.Resampling.LANCZOS), (0, 0))
    dbg.paste(mask_vis.convert('RGB').resize((512, 512), Image.Resampling.LANCZOS), (512, 0))
    dbg.paste(blue_prev.resize((512, 512), Image.Resampling.LANCZOS), (1024, 0))
    dbg.save(SCRATCH / f'{tag}_team_mask_preview.png')
    print(f'[{tag.upper()}] textures saved (team_mask={team_cnt/(TEX_SIZE*TEX_SIZE)*100:.1f}%, dark={dark_uv}, steel={steel_uv}, team={team_uv})')
    return dark_uv, steel_uv, team_uv


def rotate_scale_to_se(tris, sx_width, sy_height, sz_length, shift_x=0.0, shift_z=0.0):
    """Rotate -90 deg around Y (raw +X front -> model +Z SE front; raw Z -> model -X)."""
    out = []
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            mx = -(z - shift_z) * sx_width
            my = y * sy_height
            mz = (x - shift_x) * sz_length
            nnx = -nz / sx_width
            nny = ny / sy_height
            nnz = nx / sz_length
            nl = math.hypot(nnx, nny, nnz) or 1.0
            ntri.append(((mx, my, mz), (nnx / nl, nny / nl, nnz / nl), (u, v)))
        out.append(tuple(ntri))
    return out


def make_box(x0, y0, z0, x1, y1, z1, uv=(0.5, 0.5), skip_faces=()):
    """Axis-aligned solid box with outward normals."""
    faces = [
        ('px', ((x1,y0,z1),(x1,y0,z0),(x1,y1,z0),(x1,y1,z1)), ( 1, 0, 0)),
        ('nx', ((x0,y0,z0),(x0,y0,z1),(x0,y1,z1),(x0,y1,z0)), (-1, 0, 0)),
        ('py', ((x0,y1,z1),(x1,y1,z1),(x1,y1,z0),(x0,y1,z0)), ( 0, 1, 0)),
        ('ny', ((x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)), ( 0,-1, 0)),
        ('pz', ((x0,y0,z1),(x1,y0,z1),(x1,y1,z1),(x0,y1,z1)), ( 0, 0, 1)),
        ('nz', ((x1,y0,z0),(x0,y0,z0),(x0,y1,z0),(x1,y1,z0)), ( 0, 0,-1)),
    ]
    out = []
    for name, (a, b, c, d), n in faces:
        if name in skip_faces:
            continue
        out.append(((a, n, uv), (b, n, uv), (c, n, uv)))
        out.append(((a, n, uv), (c, n, uv), (d, n, uv)))
    return out


def make_interior_box(x0, y0, z0, x1, y1, z1, uv=(0.5, 0.5), open_pz=True):
    """Inward-facing dark recessed hangar/vestibule cavity."""
    faces = [
        ('px', ((x1,y0,z0),(x1,y0,z1),(x1,y1,z1),(x1,y1,z0)), (-1, 0, 0)),
        ('nx', ((x0,y0,z1),(x0,y0,z0),(x0,y1,z0),(x0,y1,z1)), ( 1, 0, 0)),
        ('py', ((x0,y1,z0),(x1,y1,z0),(x1,y1,z1),(x0,y1,z1)), ( 0,-1, 0)),
        ('ny', ((x0,y0,z1),(x1,y0,z1),(x1,y0,z0),(x0,y0,z0)), ( 0, 1, 0)),
        ('nz', ((x0,y0,z0),(x1,y0,z0),(x1,y1,z0),(x0,y1,z0)), ( 0, 0, 1)),
    ]
    if not open_pz:
        faces.append(('pz', ((x1,y0,z1),(x0,y0,z1),(x0,y1,z1),(x1,y1,z1)), (0, 0, -1)))
    out = []
    for _, (a, b, c, d), n in faces:
        out.append(((a, n, uv), (b, n, uv), (c, n, uv)))
        out.append(((a, n, uv), (c, n, uv), (d, n, uv)))
    return out


def lerp_vert(v0, v1, t):
    p0, n0, u0 = v0
    p1, n1, u1 = v1
    p = (p0[0]+(p1[0]-p0[0])*t, p0[1]+(p1[1]-p0[1])*t, p0[2]+(p1[2]-p0[2])*t)
    nx, ny, nz = n0[0]+(n1[0]-n0[0])*t, n0[1]+(n1[1]-n0[1])*t, n0[2]+(n1[2]-n0[2])*t
    nl = math.hypot(nx, ny, nz) or 1.0
    return (p, (nx/nl, ny/nl, nz/nl), (u0[0]+(u1[0]-u0[0])*t, u0[1]+(u1[1]-u0[1])*t))


def split_tri_axis(tri, axis_idx: int, cut_val: float):
    d = [v[0][axis_idx] - cut_val for v in tri]
    below = [i for i in range(3) if d[i] <= 0.0]
    above = [i for i in range(3) if d[i] > 0.0]
    if len(above) == 0: return [tri], []
    if len(below) == 0: return [], [tri]
    if len(below) == 1:
        i0 = below[0]; i1 = (i0+1)%3; i2 = (i0+2)%3
        v01 = lerp_vert(tri[i0], tri[i1], -d[i0]/max(1e-9, d[i1]-d[i0]))
        v02 = lerp_vert(tri[i0], tri[i2], -d[i0]/max(1e-9, d[i2]-d[i0]))
        return [(tri[i0], v01, v02)], [(v01, tri[i1], tri[i2]), (v01, tri[i2], v02)]
    else:
        i0 = above[0]; i1 = (i0+1)%3; i2 = (i0+2)%3
        v01 = lerp_vert(tri[i0], tri[i1], d[i0]/max(1e-9, d[i0]-d[i1]))
        v02 = lerp_vert(tri[i0], tri[i2], d[i0]/max(1e-9, d[i0]-d[i2]))
        return [(v01, tri[i1], tri[i2]), (v01, tri[i2], v02)], [(tri[i0], v01, v02)]


def tilt_tris_above_y(tris, y_min, deg, axis='z', piv=(0, 48, 0)):
    rad = math.radians(deg)
    ct, st = math.cos(rad), math.sin(rad)
    px, py, pz = piv
    out = []
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), uv in tri:
            if y >= y_min:
                if axis == 'z':
                    dx, dy = x - px, y - py
                    x, y = px + dx*ct - dy*st, py + dx*st + dy*ct
                    nx, ny = nx*ct - ny*st, nx*st + ny*ct
                elif axis == 'y':
                    dx, dz = x - px, z - pz
                    x, z = px + dx*ct - dz*st, pz + dx*st + dz*ct
                    nx, nz = nx*ct - nz*st, nx*st + nz*ct
            ntri.append(((x, y, z), (nx, ny, nz), uv))
        out.append(tuple(ntri))
    return out


def write_bin(path: Path, tris, color_rgba=(1.0, 1.0, 1.0, 0.0), uv2=(0.0, 1.0)):
    vc = len(tris) * 3
    buf = bytearray(4 + vc * 14 * 4)
    struct.pack_into('<I', buf, 0, vc)
    off = 4
    bmin = [1e9, 1e9, 1e9]; bmax = [-1e9, -1e9, -1e9]
    cr, cg, cb, ca = color_rgba; u2x, u2y = uv2
    for tri in tris:
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            if x < bmin[0]: bmin[0] = x
            if y < bmin[1]: bmin[1] = y
            if z < bmin[2]: bmin[2] = z
            if x > bmax[0]: bmax[0] = x
            if y > bmax[1]: bmax[1] = y
            if z > bmax[2]: bmax[2] = z
            struct.pack_into('<14f', buf, off, x, y, z, nx, ny, nz, cr, cg, cb, ca, u, v, u2x, u2y)
            off += 56
    path.write_bytes(buf)
    return {'min': [round(v, 3) for v in bmin], 'max': [round(v, 3) for v in bmax]}


def export_nahand():
    out_i = OUT_ROOT / 'nahand'
    out_d = OUT_ROOT / 'nahand_damaged'
    raw_tris, imgs = load_glb(NAHAND_GLB)
    dark_uv, steel_uv, team_uv = build_soviet_pbr_textures('nahand', imgs, out_i, out_d, protect_gold=True)

    # Rotate -90 deg Y so soldier & front door face +Z (SE)
    tris = rotate_scale_to_se(raw_tris, sx_width=104.0, sy_height=96.0, sz_length=104.0)

    # Extract front bunker doorway panel on +Z face (X in [-6.8, +6.8], Y in [3.2, 20.8], Z > 21.6)
    # Split door cleanly down X=0 into door_l & door_r (sliding apart cleanly when Conscripts exit!)
    body_tris = []
    door_l = []
    door_r = []
    for tri in tris:
        cx = (tri[0][0][0] + tri[1][0][0] + tri[2][0][0]) / 3.0
        cy = (tri[0][0][1] + tri[1][0][1] + tri[2][0][1]) / 3.0
        cz = (tri[0][0][2] + tri[1][0][2] + tri[2][0][2]) / 3.0
        if cz > 21.8 and 3.4 <= cy <= 20.6 and abs(cx) <= 6.8:
            b, a = split_tri_axis(tri, 0, 0.0)
            door_l.extend(b)
            door_r.extend(a)
        else:
            body_tris.append(tri)

    # Add solid back-plates to sliding doors + recessed dark armored bunker vestibule inside pedestal!
    door_l.extend(make_box(-6.9, 3.4, 21.0, -0.1, 20.4, 22.8, uv=steel_uv))
    door_r.extend(make_box( 0.1, 3.4, 21.0,  6.9, 20.4, 22.8, uv=steel_uv))
    # Dark interior tunnel behind doorway (visible when doors slide open!)
    body_tris.extend(make_interior_box(-7.0, 3.2, 10.0, 7.0, 20.6, 22.5, uv=dark_uv, open_pz=True))
    # Subtle armored lintel frame around doorway opening
    body_tris.extend(make_box(-7.8, 20.4, 21.2, 7.8, 22.0, 24.8, uv=steel_uv))
    body_tris.extend(make_box(-8.0, 3.2, 21.2, -6.7, 20.8, 24.8, uv=steel_uv))
    body_tris.extend(make_box( 6.7, 3.2, 21.2,  8.0, 20.8, 24.8, uv=steel_uv))

    print(f'[NAHAND] split tris: body={len(body_tris)}, door_l={len(door_l)}, door_r={len(door_r)}')

    b_b = write_bin(out_i / 'body.bin', body_tris)
    dl_b = write_bin(out_i / 'door_l.bin', door_l)
    dr_b = write_bin(out_i / 'door_r.bin', door_r)

    manifest = {
        'id': 'NAHAND',
        'faction': 'soviet',
        'footprint': [2, 2],
        'base_span': [58, 58],
        'yaw_offset_deg': 0,
        'build_base_y': 2.0,
        'build_max_y': round(b_b['max'][1], 3),
        'build_glow': [1.0, 0.56, 0.22],
        'armor_tex': 'heavy_industrial_armor_tex.png',
        'panel_map': 'htnk_surface.res',
        'pbr_albedo_tex': 'albedo_team.png',
        'pbr_normal_tex': 'normal.png',
        'pbr_orm_tex': 'orm.png',
        'muzzle_local': None,
        'muzzle_part': '',
        'tesla_arcs': False,
        'total_faces': len(body_tris) + len(door_l) + len(door_r),
        'parts': [
            {'name': 'body', 'file': 'body.bin', 'faces': len(body_tris), 'bounds': b_b, 'anim': None},
            {
                'name': 'door_l', 'file': 'door_l.bin', 'faces': len(door_l), 'bounds': dl_b,
                'anim': {'type': 'door_slide', 'slide': [-5.8, 0.0, -2.2]},
            },
            {
                'name': 'door_r', 'file': 'door_r.bin', 'faces': len(door_r), 'bounds': dr_b,
                'anim': {'type': 'door_slide', 'slide': [ 5.8, 0.0, -2.2]},
            },
        ],
        'neons': [
            {'pos': [0.0, 14.5, 17.5], 'col': [1.0, 0.58, 0.20], 'rad': 7.5, 'powerDriven': True},
        ],
        'fire_sites': [
            {'pos': [13, 36, 13], 'scale': 0.95},
            {'pos': [-14, 14, 16], 'scale': 0.85},
        ],
        'decals': [],
    }
    (out_i / 'building.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')

    # Damaged NAHAND: scorched tint + Conscript statue tilted slightly (-5.5 deg above Y=46)
    dmg_body = tilt_tris_above_y(body_tris, 46.5, -5.5, axis='z', piv=(0.0, 47.0, 0.0))
    db_b = write_bin(out_d / 'body.bin', dmg_body, color_rgba=(0.74, 0.72, 0.70, 0.0))
    ddl_b = write_bin(out_d / 'door_l.bin', door_l, color_rgba=(0.74, 0.72, 0.70, 0.0))
    ddr_b = write_bin(out_d / 'door_r.bin', door_r, color_rgba=(0.74, 0.72, 0.70, 0.0))
    dm = json.loads(json.dumps(manifest))
    dm['id'] = 'NAHAND_DAMAGED'
    dm['parts'][0]['bounds'] = db_b
    dm['parts'][1]['bounds'] = ddl_b
    dm['parts'][2]['bounds'] = ddr_b
    (out_d / 'building.json').write_text(json.dumps(dm, indent=2), encoding='utf-8')
    print('[NAHAND] exported intact & damaged!')


def export_naweap():
    out_i = OUT_ROOT / 'naweap'
    out_d = OUT_ROOT / 'naweap_damaged'
    raw_tris, imgs = load_glb(NAWEAP_GLB)
    dark_uv, steel_uv, team_uv = build_soviet_pbr_textures('naweap', imgs, out_i, out_d, protect_gold=False)

    # Rotate -90 deg Y so slanted hammer-and-sickle gate faces +Z (SE) and onion dome sits at -Z
    tris = rotate_scale_to_se(raw_tris, sx_width=142.0, sy_height=124.0, sz_length=148.0)

    # 1. Slice slanted front blast gate (X in [-21.5, +21.5], Y in [6.8, 34.5], Z > 37.5) into twin sliding doors,
    #    AND carve out the flat solid roof plug (|X| < 21.0, Z in [-28.0, +32.0], Y in [30.0, 39.5]) so the War Factory
    #    has a REAL deep aircraft hangar shaft underneath hinged flip-open roof blast doors (for Kirov / Siege Chopper)!
    body_tris = []
    gate_l = []
    gate_r = []
    for tri in tris:
        cx = (tri[0][0][0] + tri[1][0][0] + tri[2][0][0]) / 3.0
        cy = (tri[0][0][1] + tri[1][0][1] + tri[2][0][1]) / 3.0
        cz = (tri[0][0][2] + tri[1][0][2] + tri[2][0][2]) / 3.0
        # Front slanted blast doors occupy Z > 37.2, Y in [7.2, 34.2], |X| < 21.2
        if cz > 37.2 and 7.2 <= cy <= 34.2 and abs(cx) <= 21.2:
            b, a = split_tri_axis(tri, 0, 0.0)
            gate_l.extend(b)
            gate_r.extend(a)
            continue
        # Carve out flat top roof plug inside central bay so opening the hinged roof hatches reveals the real hangar!
        if abs(cx) < 20.6 and -27.5 <= cz <= 31.5 and 30.0 <= cy <= 39.5:
            continue
        body_tris.append(tri)

    # Add solid dark steel inner backing plates to the front sliding doors
    gate_l.extend(make_box(-21.2, 7.6, 37.0, -0.3, 33.4, 39.2, uv=dark_uv))
    gate_r.extend(make_box(  0.3, 7.6, 37.0, 21.2, 33.4, 39.2, uv=dark_uv))

    # Deep recessed dark armored hangar bay interior (open at BOTH +Z front gate AND +Y roof aircraft launch bay!)
    body_tris.extend(make_interior_box(-21.4, 6.4, -28.0, 21.4, 38.0, 41.0, uv=dark_uv, open_pz=True))
    # Replace ceiling of make_interior_box: remove +Y ceiling triangles inside the aircraft launch shaft!
    body_tris = [
        t for t in body_tris
        if not (
            abs((t[0][0][0]+t[1][0][0]+t[2][0][0])/3.0) < 20.5
            and -27.5 <= (t[0][0][2]+t[1][0][2]+t[2][0][2])/3.0 <= 32.0
            and abs((t[0][0][1]+t[1][0][1]+t[2][0][1])/3.0 - 38.0) < 0.3
            and t[0][1][1] < -0.5
        )
    ]
    # Armored hangar floor pad & inner steel wall vertical ribs (visible when roof bay opens for Kirov/Chopper!)
    body_tris.extend(make_box(-21.5, 5.2, -28.0, 21.5, 6.6, 48.0, uv=dark_uv))
    for rz in (-20.0, -8.0, 4.0, 16.0, 28.0):
        body_tris.extend(make_box(-21.4, 6.6, rz - 1.2, -19.2, 37.2, rz + 1.2, uv=steel_uv))
        body_tris.extend(make_box( 19.2, 6.6, rz - 1.2,  21.4, 37.2, rz + 1.2, uv=steel_uv))
    # Rear interior hangar bulkhead & red team warning stripes inside launch pit
    body_tris.extend(make_box(-20.8, 6.6, -28.2, 20.8, 37.6, -26.5, uv=steel_uv))
    body_tris.extend(make_box(-18.0, 6.7, -22.0, 18.0, 7.2, -19.0, uv=team_uv))
    body_tris.extend(make_box(-18.0, 6.7,  24.0, 18.0, 7.2,  27.0, uv=team_uv))

    # 2. COMPLETE THE FACTORY ROOF WITH HINGED CLAMSHELL AIRCRAFT LAUNCH DOORS (roof_door_l & roof_door_r)
    #    Hinged along X = -21.5 and X = +21.5 at Y = 38.2; swing open outward +/-105 deg when building aircraft!
    # Twin longitudinal steel gantry/hinge rails bolted atop inner side walls
    body_tris.extend(make_box(-25.5, 37.6, -30.0, -21.2, 41.2, 34.0, uv=steel_uv))
    body_tris.extend(make_box( 21.2, 37.6, -30.0,  25.5, 41.2, 34.0, uv=steel_uv))
    body_tris.extend(make_box(-24.4, 41.2, -30.0, -22.2, 42.4, 34.0, uv=dark_uv))
    body_tris.extend(make_box( 22.2, 41.2, -30.0,  24.4, 42.4, 34.0, uv=dark_uv))

    def build_roof_hatch(is_left: bool):
        tris_h = []
        x0, x1 = (-21.2, -0.35) if is_left else (0.35, 21.2)
        hx = -21.2 if is_left else 21.2
        # Main heavy armored steel hatch slab
        tris_h.extend(make_box(x0, 36.8, -28.0, x1, 38.6, 32.0, uv=steel_uv))
        # Structural cross-girders welded across BOTH top and underside of the hatch (detailed even when flipped open!)
        for gz in (-22.0, -10.0, 2.0, 14.0, 26.0):
            tris_h.extend(make_box(x0 + 0.3, 38.5, gz - 1.8, x1 - 0.3, 39.9, gz + 1.8, uv=dark_uv))
            tris_h.extend(make_box(x0 + 0.6, 36.1, gz - 1.4, x1 - 0.6, 36.9, gz + 1.4, uv=dark_uv))
        # Longitudinal inner steel spine on underside of hatch
        mx = (x0 + x1) * 0.5
        tris_h.extend(make_box(mx - 1.4, 36.1, -27.0, mx + 1.4, 36.9, 31.0, uv=dark_uv))
        # Armored recessed ventilation/skylight louvre panels between girders
        for hz in (-16.0, -4.0, 8.0, 20.0):
            vx0, vx1 = (x0 + 3.2, x1 - 2.6) if is_left else (x0 + 2.6, x1 - 3.2)
            tris_h.extend(make_box(vx0, 38.5, hz - 3.6, vx1, 39.5, hz + 3.6, uv=dark_uv))
            tris_h.extend(make_box(vx0 + 1.0, 39.4, hz - 2.6, vx1 - 1.0, 40.1, hz + 2.6, uv=steel_uv))
        # Dynamic faction-colored heavy hinge brackets & central seam strip
        for gz in (-22.0, -4.0, 14.0, 26.0):
            bx0, bx1 = (hx, hx + 3.4) if is_left else (hx - 3.4, hx)
            tris_h.extend(make_box(bx0, 38.2, gz - 2.2, bx1, 41.0, gz + 2.2, uv=team_uv))
        sx0, sx1 = (-2.6, -0.35) if is_left else (0.35, 2.6)
        tris_h.extend(make_box(sx0, 38.5, -27.5, sx1, 39.6, 31.5, uv=team_uv))
        return tris_h

    roof_door_l = build_roof_hatch(True)
    roof_door_r = build_roof_hatch(False)

    # Rear-parked Overhead Gantry Crane Bridge (parks behind the launch bay at Z=-29 when idle/air, rolls forward for tanks!)
    roof_crane = []
    cz0 = -28.0
    roof_crane.extend(make_box(-26.5, 42.4, cz0 - 4.2, 26.5, 46.0, cz0 - 1.0, uv=steel_uv))
    roof_crane.extend(make_box(-26.5, 42.4, cz0 + 1.0, 26.5, 46.0, cz0 + 4.2, uv=steel_uv))
    roof_crane.extend(make_box(-27.2, 41.6, cz0 - 6.0, -21.5, 47.4, cz0 + 6.0, uv=team_uv))
    roof_crane.extend(make_box( 21.5, 41.6, cz0 - 6.0,  27.2, 47.4, cz0 + 6.0, uv=team_uv))
    roof_crane.extend(make_box(-8.0, 44.0, cz0 - 4.6, 8.0, 49.8, cz0 + 4.6, uv=dark_uv))
    roof_crane.extend(make_box(-6.4, 48.0, cz0 - 3.2, 6.4, 51.6, cz0 + 3.2, uv=team_uv))

    print(f'[NAWEAP] split tris: body={len(body_tris)}, gate_l={len(gate_l)}, gate_r={len(gate_r)}, roof_l={len(roof_door_l)}, roof_r={len(roof_door_r)}, crane={len(roof_crane)}')

    b_b  = write_bin(out_i / 'body.bin', body_tris)
    gl_b = write_bin(out_i / 'gate_l.bin', gate_l)
    gr_b = write_bin(out_i / 'gate_r.bin', gate_r)
    rl_b = write_bin(out_i / 'roof_door_l.bin', roof_door_l)
    rr_b = write_bin(out_i / 'roof_door_r.bin', roof_door_r)
    rc_b = write_bin(out_i / 'roof_crane.bin', roof_crane)

    manifest = {
        'id': 'NAWEAP',
        'faction': 'soviet',
        'footprint': [3, 5],
        'base_span': [90, 148],
        'yaw_offset_deg': 0,
        'build_base_y': 2.5,
        'build_max_y': round(b_b['max'][1], 3),
        'build_glow': [1.0, 0.54, 0.22],
        'armor_tex': 'heavy_industrial_armor_tex.png',
        'panel_map': 'htnk_surface.res',
        'pbr_albedo_tex': 'albedo_team.png',
        'pbr_normal_tex': 'normal.png',
        'pbr_orm_tex': 'orm.png',
        'muzzle_local': None,
        'muzzle_part': '',
        'tesla_arcs': False,
        'total_faces': len(body_tris) + len(gate_l) + len(gate_r) + len(roof_door_l) + len(roof_door_r) + len(roof_crane),
        'parts': [
            {'name': 'body', 'file': 'body.bin', 'faces': len(body_tris), 'bounds': b_b, 'anim': None},
            {
                'name': 'gate_l', 'file': 'gate_l.bin', 'faces': len(gate_l), 'bounds': gl_b,
                'anim': {'type': 'door_slide', 'slide': [-15.2, 0.0, -5.0]},
            },
            {
                'name': 'gate_r', 'file': 'gate_r.bin', 'faces': len(gate_r), 'bounds': gr_b,
                'anim': {'type': 'door_slide', 'slide': [ 15.2, 0.0, -5.0]},
            },
            {
                'name': 'roof_door_l', 'file': 'roof_door_l.bin', 'faces': len(roof_door_l), 'bounds': rl_b,
                'anim': {'type': 'roof_door_hinge', 'pivot': [-21.2, 38.4, 2.0], 'angle': 1.78},
            },
            {
                'name': 'roof_door_r', 'file': 'roof_door_r.bin', 'faces': len(roof_door_r), 'bounds': rr_b,
                'anim': {'type': 'roof_door_hinge', 'pivot': [ 21.2, 38.4, 2.0], 'angle': -1.78},
            },
            {
                'name': 'roof_crane', 'file': 'roof_crane.bin', 'faces': len(roof_crane), 'bounds': rc_b,
                'anim': {'type': 'door_slide', 'slide': [0.0, 0.0, 44.0]},
            },
        ],
        'neons': [
            {'pos': [0.0, 20.0, 12.0], 'col': [1.0, 0.56, 0.18], 'rad': 16.0, 'powerDriven': True},
            {'pos': [0.0, round(b_b['max'][1] - 4.0, 2), -46.0], 'col': [1.0, 0.24, 0.16], 'rad': 7.5, 'powerDriven': True},
        ],
        'fire_sites': [
            {'pos': [0, 42, 8], 'scale': 1.25},
            {'pos': [0, 56, -46], 'scale': 1.05},
            {'pos': [-26, 22, -2], 'scale': 0.95},
        ],
        'decals': [],
    }
    (out_i / 'building.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')

    # Damaged NAWEAP: scorched tint + twisted roof crane (-7 deg Y)
    dmg_crane = tilt_tris_above_y(roof_crane, 38.0, -7.0, axis='y', piv=(0.0, 45.0, -28.0))
    db_b  = write_bin(out_d / 'body.bin', body_tris, color_rgba=(0.74, 0.72, 0.70, 0.0))
    dgl_b = write_bin(out_d / 'gate_l.bin', gate_l, color_rgba=(0.74, 0.72, 0.70, 0.0))
    dgr_b = write_bin(out_d / 'gate_r.bin', gate_r, color_rgba=(0.74, 0.72, 0.70, 0.0))
    drl_b = write_bin(out_d / 'roof_door_l.bin', roof_door_l, color_rgba=(0.74, 0.72, 0.70, 0.0))
    drr_b = write_bin(out_d / 'roof_door_r.bin', roof_door_r, color_rgba=(0.74, 0.72, 0.70, 0.0))
    drc_b = write_bin(out_d / 'roof_crane.bin', dmg_crane, color_rgba=(0.72, 0.70, 0.68, 0.0))
    dm = json.loads(json.dumps(manifest))
    dm['id'] = 'NAWEAP_DAMAGED'
    dm['parts'][0]['bounds'] = db_b
    dm['parts'][1]['bounds'] = dgl_b
    dm['parts'][2]['bounds'] = dgr_b
    dm['parts'][3]['bounds'] = drl_b
    dm['parts'][4]['bounds'] = drr_b
    dm['parts'][5]['bounds'] = drc_b
    (out_d / 'building.json').write_text(json.dumps(dm, indent=2), encoding='utf-8')
    print('[NAWEAP] exported intact & damaged!')


if __name__ == '__main__':
    export_nahand()
    export_naweap()
