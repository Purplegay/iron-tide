"""
Tripo Multi-View PBR OBJ -> Iron Tide RA3 3D Stage Importer for GTGCAN (French Grand Cannon).
- Converts blue painted armor in Tripo basecolor into clean luminance-preserved neutral RGB + alpha team_mask
  so all 8 live faction house colors work dynamically in ra2_building_3d.gdshader.
- Packs 1024x1024 albedo_team.png (RGBA), normal.png (RGB), orm.png (RGB: R=AO, G=Roughness, B=Metallic).
- Performs exact triangle-plane slicing into 3 real mechanical parts:
    1. body.bin            (stationary concrete cross base + lower turret bearing ring)
    2. turret_gcannon.bin  (360-deg tracking heavy artillery carriage & breech)
    3. barrel_gcannon.bin  (nested linear-recoiling cannon barrel + internal recoil sleeve)
- Exports both intact `gtgcan` and battle-damaged `gtgcan_damaged` packs.
"""
import json, math, struct
from pathlib import Path
from PIL import Image

ROOT = Path(r'c:\Users\admin\IronTide')
OUT_INTACT = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'gtgcan'
OUT_DMG    = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings' / 'gtgcan_damaged'
SRC_DIR    = Path(r'C:\Users\admin\.gemini\antigravity\brain\4c40fec3-1c0b-4702-9e18-fd3b2db76e67\scratch\tripo_gtgcan')
SCRATCH    = Path(r'C:\Users\admin\.gemini\antigravity\brain\4c40fec3-1c0b-4702-9e18-fd3b2db76e67\scratch')

# Geometry alignment & cut constants (measured from _side_profile.png)
PIVOT_X = -0.123
PIVOT_Z = 0.000
SCALE_XZ = 92.0
SCALE_Y  = 92.0 * 1.08

Y_RING_RAW   = 0.124   # horizontal cut between stationary base & rotating turret
X_BARREL_RAW = 0.056   # vertical cut between turret mantlet & recoiling barrel (for Y > 0.14)
BARREL_Y_RAW = 0.278   # barrel centerline Y in raw OBJ coords

TEX_SIZE = 1024


def build_pbr_textures(out_dir: Path):
    base_p  = next(SRC_DIR.glob('*_basecolor.*'))
    norm_p  = next(SRC_DIR.glob('*_normal.*'))
    rough_p = next(SRC_DIR.glob('*_roughness.*'))
    metal_p = next(SRC_DIR.glob('*_metallic.*'))

    base_im  = Image.open(base_p).convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    norm_im  = Image.open(norm_p).convert('RGB').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    rough_im = Image.open(rough_p).convert('L').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)
    metal_im = Image.open(metal_p).convert('L').resize((TEX_SIZE, TEX_SIZE), Image.Resampling.LANCZOS)

    # Extract clean blue team-color mask -> Alpha, desaturate blue armor -> luminance-preserved neutral RGB
    bpx = base_im.load()
    alb_team = Image.new('RGBA', (TEX_SIZE, TEX_SIZE))
    apx = alb_team.load()
    mask_vis = Image.new('L', (TEX_SIZE, TEX_SIZE))
    mpx = mask_vis.load()
    red_preview = Image.new('RGB', (TEX_SIZE, TEX_SIZE))
    rpx = red_preview.load()

    team_px_count = 0
    for y in range(TEX_SIZE):
        for x in range(TEX_SIZE):
            r, g, b = bpx[x, y]
            # Blue dominance metrics (steel is cool gray where b-r is small ~5..15; blue paint has b > r+20 and b > g+12)
            maxc = max(r, g, b)
            minc = min(r, g, b)
            sat = (maxc - minc) / max(1.0, float(maxc))
            # Hue check: strongly blue-biased
            br_diff = b - r
            bg_diff = b - g
            if b > 42 and br_diff > 22 and bg_diff > 8 and sat > 0.22:
                # Smooth ramp so edges anti-alias cleanly with zero blue fringe and zero cool-steel spill!
                t1 = min(1.0, max(0.0, (br_diff - 22.0) / 22.0))
                t2 = min(1.0, max(0.0, (sat - 0.22) / 0.18))
                t = min(1.0, t1 * 0.60 + t2 * 0.40)
                if br_diff > 38 and sat > 0.36:
                    t = 1.0
                # Luminance-preserving neutral carrier (using blue channel strength so red/yellow/green stay vivid!)
                carrier = min(255, int(b * 0.78 + g * 0.20 + r * 0.02))
                nr = int(r * (1.0 - t) + carrier * t)
                ng = int(g * (1.0 - t) + carrier * t)
                nb = int(b * (1.0 - t) + carrier * t)
                a = int(round(t * 255.0))
                apx[x, y] = (nr, ng, nb, a)
                mpx[x, y] = a
                if t > 0.5:
                    team_px_count += 1
                # Preview with Soviet Crimson (0.88, 0.16, 0.14)
                lum_c = carrier / 255.0
                tr = min(255, int((0.12 + lum_c * 1.15) * 0.88 * 255))
                tg = min(255, int((0.12 + lum_c * 1.15) * 0.16 * 255))
                tb = min(255, int((0.12 + lum_c * 1.15) * 0.14 * 255))
                rpx[x, y] = (
                    int(r * (1 - t) + tr * t),
                    int(g * (1 - t) + tg * t),
                    int(b * (1 - t) + tb * t),
                )
            else:
                apx[x, y] = (r, g, b, 0)
                mpx[x, y] = 0
                rpx[x, y] = (r, g, b)

    # Pack ORM: R=255 (AO), G=Roughness, B=Metallic
    orm = Image.merge('RGB', (Image.new('L', (TEX_SIZE, TEX_SIZE), 255), rough_im, metal_im))

    out_dir.mkdir(parents=True, exist_ok=True)
    alb_team.save(out_dir / 'albedo_team.png', optimize=True)
    norm_im.save(out_dir / 'normal.png', optimize=True)
    orm.save(out_dir / 'orm.png', optimize=True)

    # Save small debug preview in scratch
    dbg = Image.new('RGB', (512 * 3, 512))
    dbg.paste(base_im.resize((512, 512), Image.Resampling.LANCZOS), (0, 0))
    dbg.paste(mask_vis.convert('RGB').resize((512, 512), Image.Resampling.LANCZOS), (512, 0))
    dbg.paste(red_preview.resize((512, 512), Image.Resampling.LANCZOS), (1024, 0))
    dbg.save(SCRATCH / 'gtgcan_team_mask_preview.png')
    print(f'Textures saved to {out_dir} (team_mask coverage={team_px_count/(TEX_SIZE*TEX_SIZE)*100:.1f}%)')


def load_obj_triangles(obj_path: Path):
    """Load OBJ into list of triangles, each a 3-tuple of (pos, nrm, uv)."""
    vs = []
    vts = []
    vns = []
    tris = []

    with obj_path.open('r', encoding='utf-8', errors='ignore') as f:
        for line in f:
            if line.startswith('v '):
                p = line.split()
                vs.append((float(p[1]), float(p[2]), float(p[3])))
            elif line.startswith('vt '):
                p = line.split()
                # Flip V for Godot texture convention (v=0 top)
                vts.append((float(p[1]), 1.0 - float(p[2])))
            elif line.startswith('vn '):
                p = line.split()
                vns.append((float(p[1]), float(p[2]), float(p[3])))
            elif line.startswith('f '):
                parts = line.split()[1:]
                poly = []
                for tok in parts:
                    sp = tok.split('/')
                    vi = int(sp[0]) - 1
                    vti = int(sp[1]) - 1 if len(sp) > 1 and sp[1] else -1
                    vni = int(sp[2]) - 1 if len(sp) > 2 and sp[2] else -1
                    pos = vs[vi]
                    uv = vts[vti] if vti >= 0 else (0.5, 0.5)
                    nrm = vns[vni] if vni >= 0 else None
                    poly.append((pos, nrm, uv))
                for i in range(1, len(poly) - 1):
                    a, b, c = poly[0], poly[i], poly[i + 1]
                    if a[1] is None or b[1] is None or c[1] is None:
                        ux, uy, uz = b[0][0] - a[0][0], b[0][1] - a[0][1], b[0][2] - a[0][2]
                        vx, vy, vz = c[0][0] - a[0][0], c[0][1] - a[0][1], c[0][2] - a[0][2]
                        nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
                        nl = math.hypot(nx, ny, nz) or 1.0
                        fn = (nx / nl, ny / nl, nz / nl)
                        a = (a[0], fn if a[1] is None else a[1], a[2])
                        b = (b[0], fn if b[1] is None else b[1], b[2])
                        c = (c[0], fn if c[1] is None else c[1], c[2])
                    tris.append((a, b, c))
    return tris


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


def split_triangle_by_axis(tri, axis_idx: int, cut_val: float):
    """Exact triangle-plane split into (below_tris, above_tris)."""
    d = [v[0][axis_idx] - cut_val for v in tri]
    below = [i for i in range(3) if d[i] <= 0.0]
    above = [i for i in range(3) if d[i] > 0.0]
    if len(above) == 0:
        return [tri], []
    if len(below) == 0:
        return [], [tri]

    # Preserve original winding order when clipping!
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


def make_cylinder_tris(x0, x1, cy, cz, radius, segs=24, uv_dark=(0.02, 0.02)):
    """Solid dark-gunmetal cylindrical recoil piston sleeve along X axis."""
    out = []
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0 = math.cos(a0), math.sin(a0)
        c1, s1 = math.cos(a1), math.sin(a1)
        p00 = (x0, cy + radius * s0, cz + radius * c0)
        p01 = (x0, cy + radius * s1, cz + radius * c1)
        p10 = (x1, cy + radius * s0, cz + radius * c0)
        p11 = (x1, cy + radius * s1, cz + radius * c1)
        n0 = (0.0, s0, c0)
        n1 = (0.0, s1, c1)
        out.append(((p00, n0, uv_dark), (p10, n0, uv_dark), (p11, n1, uv_dark)))
        out.append(((p00, n0, uv_dark), (p11, n1, uv_dark), (p01, n1, uv_dark)))
    return out


def make_disc_cap_tris(cx, y, cz, radius, normal_y=1.0, segs=28, uv_dark=(0.02, 0.02)):
    """Flat circular steel cap disc on horizontal cut ring."""
    out = []
    ctr = ((cx, y, cz), (0.0, normal_y, 0.0), uv_dark)
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        p0 = ((cx + radius * math.cos(a0), y, cz + radius * math.sin(a0)), (0.0, normal_y, 0.0), uv_dark)
        p1 = ((cx + radius * math.cos(a1), y, cz + radius * math.sin(a1)), (0.0, normal_y, 0.0), uv_dark)
        if normal_y > 0:
            out.append((ctr, p1, p0))
        else:
            out.append((ctr, p0, p1))
    return out


def transform_tris(tris, sx=SCALE_XZ, sy=SCALE_Y, px=PIVOT_X, pz=PIVOT_Z, tilt_barrel_deg=0.0, pivot_tilt=(0.0, 27.6, 0.0)):
    """Scale & pivot-center raw OBJ triangles into Iron Tide model units."""
    out = []
    rad = math.radians(tilt_barrel_deg)
    ct, st = math.cos(rad), math.sin(rad)
    tx, ty, tz = pivot_tilt
    for tri in tris:
        ntri = []
        for (x, y, z), (nx, ny, nz), (u, v) in tri:
            mx = (x - px) * sx
            my = y * sy
            mz = (z - pz) * sx
            # Normal inverse-transpose for non-uniform Y scale
            nnx, nny, nnz = nx / sx, ny / sy, nz / sx
            nl = math.hypot(nnx, nny, nnz) or 1.0
            nnx, nny, nnz = nnx / nl, nny / nl, nnz / nl
            if abs(tilt_barrel_deg) > 1e-4:
                dx, dy = mx - tx, my - ty
                mx = tx + dx * ct - dy * st
                my = ty + dx * st + dy * ct
                rnx = nnx * ct - nny * st
                rny = nnx * st + nny * ct
                nnx, nny = rnx, rny
            ntri.append(((mx, my, mz), (nnx, nny, nnz), (u, v)))
        out.append(tuple(ntri))
    return out


def write_bin(path: Path, tris, color_rgba=(1.0, 1.0, 1.0, 0.0), uv2=(0.0, 1.0)):
    """Write 14-float-per-vertex Iron Tide .bin mesh preserving exact UV1!"""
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
    obj_p = next(SRC_DIR.glob('*.obj'))
    print('Loading OBJ:', obj_p.name)
    all_tris = load_obj_triangles(obj_p)
    print('Total raw triangles:', len(all_tris))

    # Build PBR textures into intact dir (damaged shares same relative textures via '../gtgcan/' or copies)
    build_pbr_textures(OUT_INTACT)
    OUT_DMG.mkdir(parents=True, exist_ok=True)
    for tname in ('albedo_team.png', 'normal.png', 'orm.png'):
        (OUT_DMG / tname).write_bytes((OUT_INTACT / tname).read_bytes())

    # 1. Exact horizontal slice at Y_RING_RAW -> base (body) vs upper (turret + barrel)
    body_raw = []
    upper_raw = []
    for tri in all_tris:
        b, a = split_triangle_by_axis(tri, 1, Y_RING_RAW)
        body_raw.extend(b)
        upper_raw.extend(a)

    # Add hidden dark-steel turntable bearing caps so seam is 100% solid
    # Find a dark neutral steel UV pixel in basecolor (near 0.02, 0.02 which is dark gray background padding in UV atlas!)
    dark_uv = (0.02, 0.02)
    body_raw.extend(make_disc_cap_tris(PIVOT_X, Y_RING_RAW - 0.001, PIVOT_Z, 0.165, normal_y=1.0, uv_dark=dark_uv))
    upper_raw.extend(make_disc_cap_tris(PIVOT_X, Y_RING_RAW + 0.001, PIVOT_Z, 0.155, normal_y=-1.0, uv_dark=dark_uv))

    # 2. Exact vertical slice of upper at X_BARREL_RAW -> turret_gcannon vs barrel_gcannon
    turret_raw = []
    barrel_raw = []
    for tri in upper_raw:
        # Only slice above Y=0.145 so nothing near the turret ring could accidentally cross
        ymin_t = min(v[0][1] for v in tri)
        if ymin_t < 0.145:
            turret_raw.append(tri)
        else:
            b, a = split_triangle_by_axis(tri, 0, X_BARREL_RAW)
            turret_raw.extend(b)
            barrel_raw.extend(a)

    # Add internal dark-steel cylindrical recoil sleeve extending backward into the mantlet (-0.08..+0.062)
    # so even at maximum 13-unit recoil kickback there is ZERO floating gap!
    barrel_raw.extend(make_cylinder_tris(-0.085, X_BARREL_RAW + 0.008, BARREL_Y_RAW, PIVOT_Z, 0.036, segs=24, uv_dark=dark_uv))
    # Cap front of turret mantlet opening with a dark recessed breech collar
    turret_raw.extend(make_cylinder_tris(X_BARREL_RAW - 0.06, X_BARREL_RAW - 0.002, BARREL_Y_RAW, PIVOT_Z, 0.044, segs=24, uv_dark=dark_uv))

    print(f'Split triangles: body={len(body_raw)}, turret={len(turret_raw)}, barrel={len(barrel_raw)}')

    # Transform intact meshes
    body_m   = transform_tris(body_raw)
    turret_m = transform_tris(turret_raw)
    barrel_m = transform_tris(barrel_raw)

    b_bounds = write_bin(OUT_INTACT / 'body.bin', body_m)
    t_bounds = write_bin(OUT_INTACT / 'turret_gcannon.bin', turret_m)
    r_bounds = write_bin(OUT_INTACT / 'barrel_gcannon.bin', barrel_m)

    pivot_y = round(Y_RING_RAW * SCALE_Y, 3)
    barrel_piv_x = round((X_BARREL_RAW - PIVOT_X) * SCALE_XZ, 3)
    barrel_piv_y = round(BARREL_Y_RAW * SCALE_Y, 3)
    muzzle_x = round(r_bounds['max'][0] + 0.6, 3)
    muzzle_y = round(barrel_piv_y, 3)

    print(f'Bounds body={b_bounds}, turret={t_bounds}, barrel={r_bounds}')
    print(f'Turret pivot=(0, {pivot_y}, 0), Barrel pivot=({barrel_piv_x}, {barrel_piv_y}, 0), Muzzle=({muzzle_x}, {muzzle_y}, 0)')

    manifest = {
        'id': 'GTGCAN',
        'faction': 'allied',
        'footprint': [2, 2],
        'base_span': [60, 60],
        'yaw_offset_deg': 0,
        'build_base_y': 1.5,
        'build_max_y': round(t_bounds['max'][1], 3),
        'build_glow': [0.35, 0.84, 1.0],
        'armor_tex': 'tactical_composite_armor_tex.png',
        'panel_map': 'mtnk_surface.res',
        'pbr_albedo_tex': 'albedo_team.png',
        'pbr_normal_tex': 'normal.png',
        'pbr_orm_tex': 'orm.png',
        'muzzle_local': [muzzle_x, muzzle_y, 0.0],
        'muzzle_part': 'barrel_gcannon',
        'tesla_arcs': False,
        'total_faces': len(body_m) + len(turret_m) + len(barrel_m),
        'parts': [
            {
                'name': 'body',
                'file': 'body.bin',
                'faces': len(body_m),
                'bounds': b_bounds,
                'anim': None,
            },
            {
                'name': 'turret_gcannon',
                'file': 'turret_gcannon.bin',
                'faces': len(turret_m),
                'bounds': t_bounds,
                'anim': {
                    'type': 'turret_track',
                    'pivot': [0.0, pivot_y, 0.0],
                    'recoil_dist': 0.8,
                    'recoil_pitch': 0.0,
                },
            },
            {
                'name': 'barrel_gcannon',
                'file': 'barrel_gcannon.bin',
                'parent': 'turret_gcannon',
                'faces': len(barrel_m),
                'bounds': r_bounds,
                'anim': {
                    'type': 'barrel_recoil',
                    'pivot': [barrel_piv_x, barrel_piv_y, 0.0],
                    'recoil_dist': 12.5,
                    'recoil_pitch': 0.0,
                },
            },
        ],
        'neons': [
            {
                'pos': [muzzle_x, muzzle_y, 0.0],
                'col': [1.0, 0.72, 0.22],
                'rad': 16.5,
                'powerDriven': False,
                'muzzleDriven': True,
                'attachPart': 'barrel_gcannon',
            }
        ],
        'fire_sites': [
            {'pos': [-10, 18, 10], 'scale': 1.05},
            {'pos': [12, 12, -10], 'scale': 0.85},
        ],
        'decals': [],
    }
    (OUT_INTACT / 'building.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')

    # Damaged variant: slight battle-drooped barrel (-5 deg) + darker scorched vertex tint (shader adds live soot/fire too!)
    barrel_dmg_m = transform_tris(barrel_raw, tilt_barrel_deg=-4.5, pivot_tilt=(barrel_piv_x, barrel_piv_y, 0.0))
    db_bounds = write_bin(OUT_DMG / 'body.bin', body_m, color_rgba=(0.76, 0.74, 0.72, 0.0))
    dt_bounds = write_bin(OUT_DMG / 'turret_gcannon.bin', turret_m, color_rgba=(0.74, 0.72, 0.70, 0.0))
    dr_bounds = write_bin(OUT_DMG / 'barrel_gcannon.bin', barrel_dmg_m, color_rgba=(0.72, 0.70, 0.68, 0.0))

    dmg_manifest = json.loads(json.dumps(manifest))
    dmg_manifest['id'] = 'GTGCAN_DAMAGED'
    dmg_manifest['parts'][0]['bounds'] = db_bounds
    dmg_manifest['parts'][1]['bounds'] = dt_bounds
    dmg_manifest['parts'][2]['bounds'] = dr_bounds
    dmg_manifest['muzzle_local'] = [round(dr_bounds['max'][0] + 0.5, 3), round(barrel_piv_y - 3.0, 3), 0.0]
    dmg_manifest['neons'][0]['pos'] = dmg_manifest['muzzle_local']
    (OUT_DMG / 'building.json').write_text(json.dumps(dmg_manifest, indent=2), encoding='utf-8')

    print('Exported intact & damaged GTGCAN packs successfully!')


if __name__ == '__main__':
    main()
