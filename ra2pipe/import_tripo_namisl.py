"""
Tripo Multi-View PBR GLB -> Iron Tide RA3 3D Stage Unified Importer for NAMISL (Soviet Nuclear Missile Silo).
Combines BOTH pure Tripo PBR GLBs into ONE seamless 4-part animated structure (1 atlas texture, 1 ShaderMaterial):
  - Source A (Closed Silo): 苏联风格大门3d模型.glb -> Octagonal launch pad + twin armored Soviet hammer-and-sickle blast doors
  - Source B (Open Silo):   火箭3d模型.glb       -> High-detail Soviet nuclear missile with yellow/black radiation emblem
Parts exported into `iron_tide/assets/ra3/ra2_buildings/namisl/` (and `namisl_damaged/`):
  1. body.bin         (Octagonal concrete pad, blast walls, perimeter railings + recessed steel launch shaft & blast deflectors)
  2. silo_door_l.bin  (Left armored blast door half with thick steel bevel lip & dark industrial interior wall/trusses)
  3. silo_door_r.bin  (Right armored blast door half with thick steel bevel lip & dark industrial interior wall/trusses)
  4. silo_missile.bin (Independent nuclear missile with 4 bottom thruster nozzles; rises on open, vanishes on launch!)
"""
import io, json, math, struct
from pathlib import Path
from PIL import Image

ROOT = Path(r'c:\Users\admin\IronTide')
CLOSED_GLB = Path(r'C:\Users\admin\Downloads\3mf\苏联风格大门3d模型.glb')
OPEN_GLB   = Path(r'C:\Users\admin\Downloads\3mf\火箭3d模型.glb')
OUT_INTACT = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'namisl'
OUT_DMG    = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'namisl_damaged'
SCRATCH    = Path(r'C:\Users\admin\.gemini\antigravity\brain\35510969-f264-46c3-891d-8fc96a7c7135\scratch')

# NAMISL footprint is 3x3 -> base_span [84, 84].
# Raw GLB pad spans X,Z in [-0.475, +0.475] (width ~0.95).
SCALE_XZ   = 90.0          # 0.95 * 90 = 85.5 model units (snug 3x3 octagonal pad!)
DOOR_Y_MUL = 0.72          # Closed armored bunker height ~68 model units (authentic RA2 silo silhouette)
SCALE_Y    = 96.0          # Full vertical scale so rocket tip reaches ~96 model units when raised!

Y_PAD_CUT  = 0.112         # Clean horizontal cut separating concrete launch pad from twin armored doors
ROCKET_CX  = 0.0053        # Measured rocket centerline X in open GLB
ROCKET_CZ  = -0.0016       # Measured rocket centerline Z in open GLB
ROCKET_Y0  = 0.088         # Trim noisy floor junction triangles cleanly at base of tail fins

HALF_TEX   = 1024          # Final atlas: 2048x1024 (Left half U=[0,0.5) = Closed Silo, Right half U=[0.5,1.0) = Rocket)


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
        images.append(Image.open(io.BytesIO(blob[bo:bo + bv['byteLength']])))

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


def _extract_red_team_mask(base_im: Image.Image):
    """Convert Soviet crimson emblems/stripes/noseband into luminance-preserved neutral RGB + Alpha team_mask.
    Strictly preserves yellow/black radiation hazard sign, olive rocket hull, dark gunmetal steel, and concrete!"""
    w, h = base_im.size
    bpx = base_im.load()
    alb_team = Image.new('RGBA', (w, h))
    apx = alb_team.load()
    mask_vis = Image.new('L', (w, h))
    mpx = mask_vis.load()
    blue_prev = Image.new('RGB', (w, h))
    ppx = blue_prev.load()

    team_cnt = 0
    for y in range(h):
        for x in range(w):
            r, g, b = bpx[x, y]
            maxc = max(r, g, b)
            minc = min(r, g, b)
            sat = (maxc - minc) / max(1.0, float(maxc))
            rg_diff = r - g
            rb_diff = r - b
            # Guard against yellow/amber radiation emblem (where g is high relative to r) and muddy rust/brown
            is_yellow_orange = (g > 65 and g > r * 0.56 and b < g * 0.65)
            if (not is_yellow_orange) and r > 58 and rg_diff > 24 and rb_diff > 24 and sat > 0.28 and g < r * 0.60:
                t1 = min(1.0, max(0.0, (rg_diff - 24.0) / 24.0))
                t2 = min(1.0, max(0.0, (sat - 0.28) / 0.18))
                t = min(1.0, t1 * 0.58 + t2 * 0.42)
                if rg_diff > 44 and rb_diff > 44 and sat > 0.44:
                    t = 1.0
                # Preserve original paint luminance cleanly for house_color multiplication
                carrier = min(255, int(r * 0.80 + g * 0.14 + b * 0.06))
                nr = int(r * (1.0 - t) + carrier * t)
                ng = int(g * (1.0 - t) + carrier * t)
                nb = int(b * (1.0 - t) + carrier * t)
                a = int(round(t * 255.0))
                apx[x, y] = (nr, ng, nb, a)
                mpx[x, y] = a
                if t > 0.5:
                    team_cnt += 1
                lum_c = carrier / 255.0
                # Preview in Allied Blue to confirm zero yellow-emblem bleed!
                tr = min(255, int((0.08 + lum_c * 1.05) * 0.20 * 255))
                tg = min(255, int((0.08 + lum_c * 1.05) * 0.54 * 255))
                tb = min(255, int((0.08 + lum_c * 1.05) * 0.96 * 255))
                ppx[x, y] = (
                    int(r * (1 - t) + tr * t),
                    int(g * (1 - t) + tg * t),
                    int(b * (1 - t) + tb * t),
                )
            else:
                apx[x, y] = (r, g, b, 0)
                mpx[x, y] = 0
                ppx[x, y] = (r, g, b)
    return alb_team, mask_vis, blue_prev, team_cnt


def build_combined_atlas(imgs_closed, imgs_open, out_dir: Path):
    """Build single 2048x1024 PBR atlas: Left [0..1024) = Closed Door/Pad, Right [1024..2048) = Rocket."""
    base_c = imgs_closed[0].convert('RGB').resize((HALF_TEX, HALF_TEX), Image.Resampling.LANCZOS)
    rm_c   = imgs_closed[1].convert('RGB').resize((HALF_TEX, HALF_TEX), Image.Resampling.LANCZOS)
    nrm_c  = imgs_closed[2].convert('RGB').resize((HALF_TEX, HALF_TEX), Image.Resampling.LANCZOS)

    base_o = imgs_open[0].convert('RGB').resize((HALF_TEX, HALF_TEX), Image.Resampling.LANCZOS)
    rm_o   = imgs_open[1].convert('RGB').resize((HALF_TEX, HALF_TEX), Image.Resampling.LANCZOS)
    nrm_o  = imgs_open[2].convert('RGB').resize((HALF_TEX, HALF_TEX), Image.Resampling.LANCZOS)

    # Locate clean swatch UVs inside Closed half for synthesized structural geometry (steel interior, dark shaft, red trim)
    cpx = base_c.load()
    steel_uv = (0.25, 0.50)
    shaft_uv = (0.25, 0.50)
    red_uv   = (0.25, 0.50)
    best_steel = best_shaft = best_red = 9999
    for y in range(48, HALF_TEX - 48, 4):
        for x in range(48, HALF_TEX - 48, 4):
            r, g, b = cpx[x, y]
            # Medium dark gunmetal steel (~RGB 52,55,60)
            if 44 <= r <= 68 and 46 <= g <= 70 and 48 <= b <= 74 and abs(r - b) < 10:
                sc = abs(r - 54) + abs(g - 56) + abs(b - 60)
                if sc < best_steel:
                    best_steel = sc
                    steel_uv = ((x / float(HALF_TEX)) * 0.5, y / float(HALF_TEX))
            # Very dark pit / recessed steel (~RGB 22,23,26)
            if 16 <= r <= 32 and 16 <= g <= 32 and 18 <= b <= 36 and abs(r - b) < 8:
                sc = abs(r - 22) + abs(g - 23) + abs(b - 26)
                if sc < best_shaft:
                    best_shaft = sc
                    shaft_uv = ((x / float(HALF_TEX)) * 0.5, y / float(HALF_TEX))
            # Clean saturated Soviet red trim (will become team color!)
            if r > 125 and g < 45 and b < 45:
                sc = abs(r - 152) + g + b
                if sc < best_red:
                    best_red = sc
                    red_uv = ((x / float(HALF_TEX)) * 0.5, y / float(HALF_TEX))

    alb_c, mask_c, prev_c, cnt_c = _extract_red_team_mask(base_c)
    alb_o, mask_o, prev_o, cnt_o = _extract_red_team_mask(base_o)

    W, H = HALF_TEX * 2, HALF_TEX
    alb_atlas = Image.new('RGBA', (W, H))
    alb_atlas.paste(alb_c, (0, 0))
    alb_atlas.paste(alb_o, (HALF_TEX, 0))

    nrm_atlas = Image.new('RGB', (W, H))
    nrm_atlas.paste(nrm_c, (0, 0))
    nrm_atlas.paste(nrm_o, (HALF_TEX, 0))

    orm_atlas = Image.new('RGB', (W, H))
    orm_atlas.paste(rm_c, (0, 0))
    orm_atlas.paste(rm_o, (HALF_TEX, 0))

    out_dir.mkdir(parents=True, exist_ok=True)
    alb_atlas.save(out_dir / 'albedo_team.png', optimize=True)
    nrm_atlas.save(out_dir / 'normal.png', optimize=True)
    orm_atlas.save(out_dir / 'orm.png', optimize=True)

    # Save visual audit preview for team mask accuracy
    SCRATCH.mkdir(parents=True, exist_ok=True)
    dbg = Image.new('RGB', (512 * 3, 512))
    base_comb = Image.new('RGB', (W, H))
    base_comb.paste(base_c, (0, 0)); base_comb.paste(base_o, (HALF_TEX, 0))
    mask_comb = Image.new('L', (W, H))
    mask_comb.paste(mask_c, (0, 0)); mask_comb.paste(mask_o, (HALF_TEX, 0))
    prev_comb = Image.new('RGB', (W, H))
    prev_comb.paste(prev_c, (0, 0)); prev_comb.paste(prev_o, (HALF_TEX, 0))
    dbg.paste(base_comb.resize((512, 512), Image.Resampling.LANCZOS), (0, 0))
    dbg.paste(mask_comb.convert('RGB').resize((512, 512), Image.Resampling.LANCZOS), (512, 0))
    dbg.paste(prev_comb.resize((512, 512), Image.Resampling.LANCZOS), (1024, 0))
    dbg.save(SCRATCH / 'namisl_team_mask_preview.png')

    tot = HALF_TEX * HALF_TEX
    print(f'Combined 2048x1024 atlas saved to {out_dir} (door_team={cnt_c/tot*100:.1f}%, rocket_team={cnt_o/tot*100:.1f}%)')
    print(f'  Swatches: steel={steel_uv}, shaft={shaft_uv}, red={red_uv}')
    return steel_uv, shaft_uv, red_uv


def remap_u(tris, u_offset: float, u_scale: float = 0.5):
    out = []
    for t in tris:
        out.append(tuple((v[0], v[1], (v[2][0] * u_scale + u_offset, v[2][1])) for v in t))
    return out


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


def split_plane(tris, axis: int, val: float):
    lo, hi = [], []
    for tri in tris:
        d = [v[0][axis] - val for v in tri]
        neg = [i for i in range(3) if d[i] <= 0.0]
        pos = [i for i in range(3) if d[i] > 0.0]
        if not pos:
            lo.append(tri)
        elif not neg:
            hi.append(tri)
        elif len(neg) == 1:
            i0 = neg[0]; i1 = (i0 + 1) % 3; i2 = (i0 + 2) % 3
            v01 = lerp_vert(tri[i0], tri[i1], -d[i0] / max(1e-9, d[i1] - d[i0]))
            v02 = lerp_vert(tri[i0], tri[i2], -d[i0] / max(1e-9, d[i2] - d[i0]))
            lo.append((tri[i0], v01, v02))
            hi.extend([(v01, tri[i1], tri[i2]), (v01, tri[i2], v02)])
        else:
            i0 = pos[0]; i1 = (i0 + 1) % 3; i2 = (i0 + 2) % 3
            v01 = lerp_vert(tri[i0], tri[i1], d[i0] / max(1e-9, d[i0] - d[i1]))
            v02 = lerp_vert(tri[i0], tri[i2], d[i0] / max(1e-9, d[i0] - d[i2]))
            lo.extend([(v01, tri[i1], tri[i2]), (v01, tri[i2], v02)])
            hi.append((tri[i0], v01, v02))
    return lo, hi


def make_box(x0, x1, y0, y1, z0, z1, uv):
    """Axis-aligned solid box in model units with crisp outward normals."""
    faces = [
        # +X
        (((x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)), (1.0, 0.0, 0.0)),
        # -X
        (((x0, y0, z1), (x0, y1, z1), (x0, y1, z0), (x0, y0, z0)), (-1.0, 0.0, 0.0)),
        # +Y
        (((x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)), (0.0, 1.0, 0.0)),
        # -Y
        (((x0, y0, z1), (x0, y0, z0), (x1, y0, z0), (x1, y0, z1)), (0.0, -1.0, 0.0)),
        # +Z
        (((x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)), (0.0, 0.0, 1.0)),
        # -Z
        (((x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)), (0.0, 0.0, -1.0)),
    ]
    out = []
    for (p0, p1, p2, p3), n in faces:
        v0, v1, v2, v3 = (p0, n, uv), (p1, n, uv), (p2, n, uv), (p3, n, uv)
        out.append((v0, v1, v2))
        out.append((v0, v2, v3))
    return out


def make_cylinder(cx, cz, y0, y1, r_bot, r_top, segs, uv, cap_top=True, cap_bot=True):
    out = []
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        p00 = (cx + r_bot * c0, y0, cz + r_bot * s0)
        p01 = (cx + r_bot * c1, y0, cz + r_bot * s1)
        p10 = (cx + r_top * c0, y1, cz + r_top * s0)
        p11 = (cx + r_top * c1, y1, cz + r_top * s1)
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


def make_annulus_ring(cx, cz, y0, y1, r_in, r_out, segs, uv):
    """Hollow circular launch shaft rim flange (solid ring with open center pit)."""
    out = []
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        # Outer wall
        o00 = (cx + r_out * c0, y0, cz + r_out * s0)
        o01 = (cx + r_out * c1, y0, cz + r_out * s1)
        o10 = (cx + r_out * c0, y1, cz + r_out * s0)
        o11 = (cx + r_out * c1, y1, cz + r_out * s1)
        # Inner wall
        i00 = (cx + r_in * c0, y0, cz + r_in * s0)
        i01 = (cx + r_in * c1, y0, cz + r_in * s1)
        i10 = (cx + r_in * c0, y1, cz + r_in * s0)
        i11 = (cx + r_in * c1, y1, cz + r_in * s1)
        no0, no1 = (c0, 0.0, s0), (c1, 0.0, s1)
        ni0, ni1 = (-c0, 0.0, -s0), (-c1, 0.0, -s1)
        up = (0.0, 1.0, 0.0)
        # Outer
        out.append(((o00, no0, uv), (o01, no1, uv), (o11, no1, uv)))
        out.append(((o00, no0, uv), (o11, no1, uv), (o10, no0, uv)))
        # Inner
        out.append(((i01, ni1, uv), (i00, ni0, uv), (i10, ni0, uv)))
        out.append(((i01, ni1, uv), (i10, ni0, uv), (i11, ni1, uv)))
        # Top lip
        out.append(((i10, up, uv), (o10, up, uv), (o11, up, uv)))
        out.append(((i10, up, uv), (o11, up, uv), (i11, up, uv)))
    return out


def build_door_interior(side_sign: float, steel_uv, shaft_uv, red_uv):
    """Build thick armored interior bulkhead, red Soviet steel I-beams, gantry balconies & bevel lip
    inside each split blast door so opening reveals solid industrial launch bay architecture (zero hollow paper!)."""
    # Door occupies model X in [-22.5, +22.5], Y in [10.8, 69.0], Z in [0, +22.5] (right) or [-22.5, 0] (left)
    out = []
    s = side_sign  # +1 for right door (+Z), -1 for left door (-Z)

    def z_rng(a, b):
        return (a, b) if s > 0 else (-b, -a)

    # 1. Thick armored split-seam jamb frames along front (+X) & rear (-X) cut edges so door walls look 2.8 units thick!
    z0, z1 = z_rng(0.2, 4.2)
    out.extend(make_box(19.6, 22.8, 10.6, 61.5, z0, z1, steel_uv))   # front cut-edge armored post
    out.extend(make_box(-23.2, -19.6, 10.6, 61.5, z0, z1, steel_uv)) # rear cut-edge armored post

    # 2. Inner dark-steel baffle liner hugging the outer door wall (solidifies the hollow shell interior)
    zi0, zi1 = z_rng(14.0, 17.5)
    out.extend(make_box(-20.0, 20.0, 11.0, 61.0, zi0, zi1, shaft_uv))

    # 3. Three vertical Soviet crimson structural ribs + two horizontal gantry catwalk decks inside the blast door!
    zr0, zr1 = z_rng(10.5, 14.2)
    for rx in (-14.5, 0.0, 14.5):
        out.extend(make_box(rx - 1.5, rx + 1.5, 11.2, 60.5, zr0, zr1, red_uv))
    # Horizontal catwalk decks & maintenance rails
    zg0, zg1 = z_rng(8.2, 14.2)
    for gy in (25.5, 43.0, 58.0):
        out.extend(make_box(-19.2, 19.2, gy - 1.0, gy + 1.0, zg0, zg1, steel_uv))
    # Armored base skate shoe riding along the octagonal pad rails
    zb0, zb1 = z_rng(1.2, 21.8)
    out.extend(make_box(-22.8, 22.8, 9.8, 11.8, zb0, zb1, steel_uv))
    return out


def build_launch_shaft(steel_uv, shaft_uv, red_uv):
    """Build recessed circular armored missile silo shaft & blast deflector grates in the center of the pad
    so when the doors open—especially AFTER firing when the missile is GONE—the empty launch pit looks awesome!"""
    out = []
    # Solid dark armored deck plate covering the split footprint seam (Y=9.8..10.6)
    out.extend(make_box(-24.0, 24.0, 9.2, 10.6, -24.0, 24.0, shaft_uv))
    # Outer circular steel launch collar flange (R_in=15.5, R_out=19.2, Y=10.4..12.6)
    out.extend(make_annulus_ring(0.0, 0.0, 10.4, 12.6, 15.2, 19.2, 28, steel_uv))
    # Inner red warning bevel ring inside the shaft rim (R_in=14.0, R_out=15.4, Y=10.6..12.1)
    out.extend(make_annulus_ring(0.0, 0.0, 10.6, 12.1, 13.8, 15.4, 28, red_uv))
    # Deep dark blast pit floor (Y=10.7) + 4 radial blast deflector ribs
    out.extend(make_cylinder(0.0, 0.0, 10.2, 10.9, 14.2, 14.2, 24, shaft_uv, cap_top=True, cap_bot=False))
    for ang_deg in (0, 45, 90, 135):
        rad = math.radians(ang_deg)
        c, s = math.cos(rad), math.sin(rad)
        # Blast grate bar across pit
        # Use short box rotated in XZ via simple quad strip
        half_l, half_w, y_top = 13.6, 0.75, 11.45
        pts = [
            (-half_l * c - half_w * s, -half_l * s + half_w * c),
            ( half_l * c - half_w * s,  half_l * s + half_w * c),
            ( half_l * c + half_w * s,  half_l * s - half_w * c),
            (-half_l * c + half_w * s, -half_l * s - half_w * c),
        ]
        up = (0.0, 1.0, 0.0)
        v = [((px, y_top, pz), up, steel_uv) for px, pz in pts]
        out.append((v[0], v[1], v[2]))
        out.append((v[0], v[2], v[3]))
    # Twin lateral guide rail tracks on the pad where the blast doors slide outward along +/-Z!
    for rx in (-18.0, 18.0):
        out.extend(make_box(rx - 1.4, rx + 1.4, 9.6, 10.9, -41.5, 41.5, steel_uv))
    return out


def build_rocket_nozzles(steel_uv, shaft_uv):
    """Add crisp quad steel booster nozzles & base ring at bottom of extracted nuclear missile."""
    out = []
    # Main tail thrust ring at Y=10.5..13.5
    out.extend(make_cylinder(0.0, 0.0, 10.4, 13.8, 7.6, 8.8, 20, steel_uv, cap_top=True, cap_bot=True))
    # 4 bell thruster nozzles around circumference
    for ang_deg in (45, 135, 225, 315):
        rad = math.radians(ang_deg)
        nx, nz = math.cos(rad) * 4.4, math.sin(rad) * 4.4
        out.extend(make_cylinder(nx, nz, 8.2, 11.2, 2.6, 1.7, 14, shaft_uv, cap_top=False, cap_bot=True))
    return out


def transform_closed(tris, is_door=False, tilt_z_deg=0.0, tilt_piv=(0.0, 10.8, 0.0)):
    out = []
    rad = math.radians(tilt_z_deg)
    ct, st = math.cos(rad), math.sin(rad)
    tx, ty, tz = tilt_piv
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            mx = x * SCALE_XZ
            if is_door:
                my = (Y_PAD_CUT + (y - Y_PAD_CUT) * DOOR_Y_MUL) * SCALE_Y
                ny_scale = SCALE_Y * DOOR_Y_MUL
            else:
                my = y * SCALE_Y
                ny_scale = SCALE_Y
            mz = z * SCALE_XZ
            nnx, nny, nnz = nx / SCALE_XZ, ny / ny_scale, nz / SCALE_XZ
            nl = math.hypot(nnx, nny, nnz) or 1.0
            nnx, nny, nnz = nnx / nl, nny / nl, nnz / nl
            if abs(tilt_z_deg) > 1e-4:
                ox, oy = mx - tx, my - ty
                mx = tx + ox * ct - oy * st
                my = ty + ox * st + oy * ct
                nnx, nny = nnx * ct - nny * st, nnx * st + nny * ct
            ntri.append(((mx, my, mz), (nnx, nny, nnz), (u, v)))
        out.append(tuple(ntri))
    return out


def transform_rocket(tris):
    """Recenter extracted rocket cleanly on launch shaft axis (0, 0) and scale to imposing RA2 proportion."""
    out = []
    r_xz = SCALE_XZ * 1.06
    r_y  = SCALE_Y * 1.06
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            mx = (x - ROCKET_CX) * r_xz
            # Sit rocket tail cleanly on shaft collar at Y=11.0, nose rises to ~106 model units!
            my = 11.0 + (y - ROCKET_Y0) * r_y
            mz = (z - ROCKET_CZ) * r_xz
            nnx, nny, nnz = nx / r_xz, ny / r_y, nz / r_xz
            nl = math.hypot(nnx, nny, nnz) or 1.0
            ntri.append(((mx, my, mz), (nnx / nl, nny / nl, nnz / nl), (u, v)))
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
    print('Loading closed silo GLB:', CLOSED_GLB.name)
    tris_c, imgs_c = load_glb(CLOSED_GLB)
    print('Loading open rocket GLB:', OPEN_GLB.name)
    tris_o, imgs_o = load_glb(OPEN_GLB)
    print(f'Raw tris: closed={len(tris_c)}, open={len(tris_o)}')

    steel_uv, shaft_uv, red_uv = build_combined_atlas(imgs_c, imgs_o, OUT_INTACT)
    OUT_DMG.mkdir(parents=True, exist_ok=True)
    for tname in ('albedo_team.png', 'normal.png', 'orm.png'):
        (OUT_DMG / tname).write_bytes((OUT_INTACT / tname).read_bytes())

    # Remap UVs into left half [0, 0.5) for closed silo, right half [0.5, 1.0) for rocket
    tris_c = remap_u(tris_c, 0.0, 0.5)
    tris_o = remap_u(tris_o, 0.5, 0.5)

    # 1. Split Closed Silo into octagonal concrete pad (body) + Left/Right armored blast doors
    pad_raw, upper_raw = split_plane(tris_c, 1, Y_PAD_CUT)
    doors_clean = []
    for t in upper_raw:
        cx = (t[0][0][0] + t[1][0][0] + t[2][0][0]) / 3.0
        cy = (t[0][0][1] + t[1][0][1] + t[2][0][1]) / 3.0
        cz = (t[0][0][2] + t[1][0][2] + t[2][0][2]) / 3.0
        # Keep low perimeter blast walls / sandbags anchored on the concrete pad!
        if cy < 0.24 and (cx > 0.27 or abs(cz) > 0.34):
            pad_raw.append(t)
        elif cx > 0.28 and cy > 0.24:
            # Drop single stray floating Tripo artifact speck outside front wall
            continue
        else:
            doors_clean.append(t)

    door_l_raw, door_r_raw = split_plane(doors_clean, 2, 0.0)

    # 2. Extract clean nuclear missile from Open Silo GLB (above Y=ROCKET_Y0, centered on rocket axis)
    _, open_above = split_plane(tris_o, 1, ROCKET_Y0)
    rocket_raw = []
    for t in open_above:
        cx = (t[0][0][0] + t[1][0][0] + t[2][0][0]) / 3.0
        cy = (t[0][0][1] + t[1][0][1] + t[2][0][1]) / 3.0
        cz = (t[0][0][2] + t[1][0][2] + t[2][0][2]) / 3.0
        dx, dz = cx - ROCKET_CX, cz - ROCKET_CZ
        r = math.hypot(dx, dz)
        if cy > 0.67:
            rocket_raw.append(t)
        elif cy > 0.35:
            if r < 0.114 and dx > -0.104:
                rocket_raw.append(t)
        else:
            # Cross-shaped rocket tail fins aligned on X & Z axes
            if r < 0.164 and dx > -0.140 and (abs(dx) < 0.072 or abs(dz) < 0.072 or r < 0.112):
                rocket_raw.append(t)

    # 3. Transform to Iron Tide model space + append crisp structural interiors & launch shaft
    body_m   = transform_closed(pad_raw, is_door=False) + build_launch_shaft(steel_uv, shaft_uv, red_uv)
    door_l_m = transform_closed(door_l_raw, is_door=True) + build_door_interior(-1.0, steel_uv, shaft_uv, red_uv)
    door_r_m = transform_closed(door_r_raw, is_door=True) + build_door_interior(+1.0, steel_uv, shaft_uv, red_uv)
    rocket_m = transform_rocket(rocket_raw) + build_rocket_nozzles(steel_uv, shaft_uv)

    print(f'Final part tris: body={len(body_m)}, door_l={len(door_l_m)}, door_r={len(door_r_m)}, missile={len(rocket_m)}')

    b_bounds  = write_bin(OUT_INTACT / 'body.bin', body_m)
    dl_bounds = write_bin(OUT_INTACT / 'silo_door_l.bin', door_l_m)
    dr_bounds = write_bin(OUT_INTACT / 'silo_door_r.bin', door_r_m)
    ms_bounds = write_bin(OUT_INTACT / 'silo_missile.bin', rocket_m)

    print(f'Bounds: body={b_bounds}, door_l={dl_bounds}, door_r={dr_bounds}, missile={ms_bounds}')

    # Door kinematics:
    # Closed (open=0.0): exact seamless Soviet hammer-and-sickle armored bunker!
    # Open   (open=1.0): slide smoothly outward on pad rails (+/-17.8 on Z, -3.5 on X) + flare open (+/-18 deg around rear corner)
    # -> Stays solidly ON the octagonal pad while framing the central nuclear missile cleanly with zero clipping!
    piv_y = round(Y_PAD_CUT * SCALE_Y, 3)
    manifest = {
        'id': 'NAMISL',
        'faction': 'soviet',
        'footprint': [3, 3],
        'base_span': [84, 84],
        'yaw_offset_deg': -90,
        'build_base_y': 0.0,
        'build_max_y': round(dr_bounds['max'][1], 3),
        'build_glow': [1.0, 0.36, 0.14],
        'armor_tex': 'heavy_industrial_armor_tex.png',
        'panel_map': 'htnk_surface.res',
        'pbr_albedo_tex': 'albedo_team.png',
        'pbr_normal_tex': 'normal.png',
        'pbr_orm_tex': 'orm.png',
        'muzzle_local': [0.0, round(ms_bounds['max'][1], 2), 0.0],
        'muzzle_part': '',
        'tesla_arcs': False,
        'silo_base_clip_y': round(piv_y - 0.8, 3),
        'total_faces': len(body_m) + len(door_l_m) + len(door_r_m) + len(rocket_m),
        'parts': [
            {
                'name': 'body',
                'file': 'body.bin',
                'faces': len(body_m),
                'bounds': b_bounds,
                'anim': None,
            },
            {
                'name': 'silo_door_l',
                'file': 'silo_door_l.bin',
                'faces': len(door_l_m),
                'bounds': dl_bounds,
                'anim': {
                    'type': 'silo_door',
                    'pivot': [-22.0, piv_y, -22.0],
                    'slide': [-3.2, 0.0, -17.6],
                    'yaw_deg': 18.0,
                },
            },
            {
                'name': 'silo_door_r',
                'file': 'silo_door_r.bin',
                'faces': len(door_r_m),
                'bounds': dr_bounds,
                'anim': {
                    'type': 'silo_door',
                    'pivot': [-22.0, piv_y, 22.0],
                    'slide': [-3.2, 0.0, 17.6],
                    'yaw_deg': -18.0,
                },
            },
            {
                'name': 'silo_missile',
                'file': 'silo_missile.bin',
                'faces': len(rocket_m),
                'bounds': ms_bounds,
                'anim': {
                    'type': 'silo_missile',
                    'pivot': [0.0, piv_y, 0.0],
                    'retract_y': -96.0,
                    'ready_y': 0.0,
                },
            },
        ],
        'neons': [
            {
                'pos': [0.0, round(piv_y + 3.5, 2), 0.0],
                'col': [1.0, 0.28, 0.10],
                'rad': 11.0,
                'powerDriven': True,
                'chargeDriven': True,
            },
        ],
        'fire_sites': [
            {'pos': [22, 22, 18], 'scale': 1.15},
            {'pos': [-18, 44, -18], 'scale': 1.05},
            {'pos': [12, 62, 8], 'scale': 1.00},
        ],
        'decals': [],
    }
    (OUT_INTACT / 'building.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')

    # Battle-damaged variant: scorched tint + slightly buckled right door (-2.5 deg) + fire/smoke sites!
    door_r_dmg = transform_closed(door_r_raw, is_door=True, tilt_z_deg=-2.2, tilt_piv=(0.0, piv_y, 22.0)) + build_door_interior(+1.0, steel_uv, shaft_uv, red_uv)
    db_b  = write_bin(OUT_DMG / 'body.bin', body_m, color_rgba=(0.74, 0.72, 0.70, 0.0))
    ddl_b = write_bin(OUT_DMG / 'silo_door_l.bin', door_l_m, color_rgba=(0.72, 0.70, 0.68, 0.0))
    ddr_b = write_bin(OUT_DMG / 'silo_door_r.bin', door_r_dmg, color_rgba=(0.70, 0.68, 0.66, 0.0))
    dms_b = write_bin(OUT_DMG / 'silo_missile.bin', rocket_m, color_rgba=(0.82, 0.80, 0.78, 0.0))

    dmg_manifest = json.loads(json.dumps(manifest))
    dmg_manifest['id'] = 'NAMISL_DAMAGED'
    dmg_manifest['parts'][0]['bounds'] = db_b
    dmg_manifest['parts'][1]['bounds'] = ddl_b
    dmg_manifest['parts'][2]['bounds'] = ddr_b
    dmg_manifest['parts'][3]['bounds'] = dms_b
    (OUT_DMG / 'building.json').write_text(json.dumps(dmg_manifest, indent=2), encoding='utf-8')
    print('Exported intact & damaged unified NAMISL packs successfully!')


if __name__ == '__main__':
    main()
