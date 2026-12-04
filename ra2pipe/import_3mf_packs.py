"""
High-precision 3MF -> Iron Tide RA3 3D Stage PBR Building Importer & Auto-Painter.
Extracts pure Red Alert 2 building meshes from MakerWorld 3MF packs, decimates dense
print meshes smoothly to 8k-16k tris, computes edge-wear & cavity AO, applies per-building
semantic multi-material PBR coloring (including live dynamic house team color flag=0.33,
reflective glass/orbs flag=1.0, emissive cores flag=0.66), generates matched battle-damaged
variants, and writes native Iron Tide .bin + building.json assets.
"""
import json, math, os, struct, time, zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(r'c:\Users\admin\IronTide')
OUT_ROOT = ROOT / 'iron_tide' / 'assets' / 'ra3' / 'ra2_buildings'
MF_DIR = Path(r'C:\Users\admin\Downloads\3mf')

# Calibrated realistic weathered military PBR palette (grounded mid-tones so 3MF sculpted relief pops!)
MATS = {
    'concrete':       ([108, 106,  98], [148, 144, 134], 0.06, 0.88, 0.00, 0.48),
    'concrete_dark':  ([ 74,  73,  69], [110, 108, 102], 0.08, 0.90, 0.00, 0.50),
    'concrete_light': ([126, 124, 116], [164, 160, 150], 0.06, 0.84, 0.00, 0.44),
    'asphalt':        ([ 46,  49,  54], [ 76,  80,  86], 0.06, 0.90, 0.00, 0.40),
    'brick':          ([132,  68,  48], [172, 104,  78], 0.06, 0.86, 0.00, 0.48),
    'brick_dark':     ([ 92,  46,  34], [132,  76,  58], 0.06, 0.88, 0.00, 0.48),
    'allied_white':   ([132, 142, 156], [186, 196, 210], 0.54, 0.38, 0.00, 0.34),
    'allied_steel':   ([ 90, 100, 114], [150, 162, 178], 0.74, 0.34, 0.00, 0.34),
    'allied_trim':    ([ 58,  68,  82], [114, 128, 146], 0.78, 0.36, 0.00, 0.32),
    'soviet_iron':    ([ 84,  82,  78], [138, 134, 126], 0.68, 0.42, 0.00, 0.34),
    'soviet_dark':    ([ 44,  46,  50], [ 86,  90,  96], 0.62, 0.46, 0.00, 0.30),
    'copper':         ([176, 104,  48], [214, 144,  82], 0.86, 0.26, 0.00, 0.16),
    'hazard_yellow':  ([214, 158,  26], [242, 202,  86], 0.24, 0.44, 0.00, 0.24),
    'dome_gold':      ([206, 168,  68], [244, 218, 128], 0.88, 0.22, 0.00, 0.14),
    'team':           ([148, 148, 148], [206, 206, 206], 0.46, 0.42, 0.33, 0.32),
    'team_bright':    ([178, 178, 178], [228, 228, 228], 0.40, 0.38, 0.33, 0.30),
    'team_dark':      ([104, 104, 104], [156, 156, 156], 0.52, 0.46, 0.33, 0.34),
    'tesla_orb':      ([142, 174, 218], [234, 244, 255], 0.96, 0.12, 1.00, 0.00),
    'glass_blue':     ([ 66, 134, 198], [152, 212, 250], 0.24, 0.14, 1.00, 0.00),
    'lamp_cyan':      ([ 74, 228, 255], [182, 248, 255], 0.00, 0.20, 0.66, 0.00),
    'lamp_green':     ([ 70, 244,  92], [176, 255, 168], 0.00, 0.20, 0.66, 0.00),
    'lamp_amber':     ([252, 188,  52], [255, 232, 132], 0.00, 0.20, 0.66, 0.00),
    'lamp_red':       ([252,  74,  44], [255, 156, 118], 0.00, 0.20, 0.66, 0.00),
    'charred':        ([ 26,  23,  21], [ 58,  52,  48], 0.26, 0.88, 0.00, 0.45),
    'ember_glow':     ([255,  92,  20], [255, 178,  56], 0.00, 0.20, 0.66, 0.00),
}

# Tuple: (3mf_file, oid, bid, faction, yaw_deg, scale_mul, z_stretch, target_tris)
# Verified against live GPU screenshots (oid=22 is Allied ConYard GACNST, oid=34 is Weather Control GAWEAT!)
IMPORT_PLAN = [
    # --- ALLIED (15 buildings from 盟军建筑树支撑.3mf) ---
    ('盟军建筑树支撑.3mf', '22', 'GACNST',   'allied',  -90.0, 1.06, 1.18, 15000),
    ('盟军建筑树支撑.3mf', '24', 'GAPOWR',   'allied',    0.0, 1.04, 1.00, 14000),
    ('盟军建筑树支撑.3mf', '18', 'GAPILE',   'allied',   90.0, 1.04, 1.00, 12000),
    ('盟军建筑树支撑.3mf', '10', 'GAREFN',   'allied',    0.0, 1.06, 1.08, 15000),
    ('盟军建筑树支撑.3mf',  '6', 'GAWEAP',   'allied',  -90.0, 1.04, 1.04, 16000),
    ('盟军建筑树支撑.3mf', '26', 'GAAIRC',   'allied',  -90.0, 1.18, 1.05, 13000),
    ('盟军建筑树支撑.3mf',  '2', 'GADEPT',   'allied',  -90.0, 1.04, 1.15, 11000),
    ('盟军建筑树支撑.3mf', '20', 'GATECH',   'allied',   90.0, 1.02, 0.88, 13000),
    ('盟军建筑树支撑.3mf',  '8', 'GAGAP',    'allied',    0.0, 1.04, 0.92, 11000),
    ('盟军建筑树支撑.3mf', '32', 'GASPYSAT', 'allied',  -90.0, 1.06, 1.05, 13000),
    ('盟军建筑树支撑.3mf', '14', 'GAOREP',   'allied',    0.0, 1.04, 1.06, 13000),
    ('盟军建筑树支撑.3mf', '16', 'GACSPH',   'allied',  180.0, 1.05, 1.24, 15000),
    ('盟军建筑树支撑.3mf', '34', 'GAWEAT',   'allied',    0.0, 1.04, 1.06, 14000),
    ('盟军建筑树支撑.3mf', '30', 'ATESLA',   'allied',    0.0, 1.02, 0.96, 11000),
    ('盟军建筑树支撑.3mf', '12', 'GAPILL',   'allied',    0.0, 1.04, 1.05,  8000),

    # --- SOVIET (9 buildings from 苏军建筑缩小全部普通支撑.3mf) ---
    ('苏军建筑缩小全部普通支撑.3mf', '10', 'NACNST', 'soviet',  180.0, 1.05, 1.16, 15000),
    ('苏军建筑缩小全部普通支撑.3mf', '22', 'NAPOWR', 'soviet',   90.0, 1.04, 1.12, 14000),
    ('苏军建筑缩小全部普通支撑.3mf',  '2', 'NAREFN', 'soviet',  -90.0, 1.05, 1.05, 15000),
    ('苏军建筑缩小全部普通支撑.3mf',  '6', 'NARADR', 'soviet',  -90.0, 1.05, 1.04, 13000),
    ('苏军建筑缩小全部普通支撑.3mf',  '8', 'NADEPT', 'soviet',  -90.0, 1.05, 1.00, 13000),
    ('苏军建筑缩小全部普通支撑.3mf',  '4', 'NATECH', 'soviet',    0.0, 1.05, 1.08, 16000),
    ('苏军建筑缩小全部普通支撑.3mf', '18', 'NANRCT', 'soviet',   90.0, 1.06, 1.38, 15000),
    ('苏军建筑缩小全部普通支撑.3mf', '12', 'NAIRON', 'soviet',    0.0, 1.05, 1.12, 14000),
    ('苏军建筑缩小全部普通支撑.3mf', '24', 'NAPSIS', 'soviet',    0.0, 1.04, 0.90, 11000),
]


def load_3mf_object(zf, oid):
    """Extract all vertices & triangles for a top-level object id from a 3MF zip."""
    mroot = ET.fromstring(zf.read('3D/3dmodel.model'))
    comps = []
    for elem in mroot.iter():
        if elem.tag.endswith('object') and elem.attrib.get('id') == str(oid):
            for c in elem.iter():
                if c.tag.endswith('component'):
                    cpath = next((v for k, v in c.attrib.items() if k.endswith('path')), None)
                    comps.append((cpath, c.attrib.get('objectid'), c.attrib.get('transform', '')))
            break
    verts = []
    tris = []
    for cpath, subid, tr_str in comps:
        if not cpath:
            continue
        p = cpath.lstrip('/')
        subroot = ET.fromstring(zf.read(p))
        tr = [float(x) for x in tr_str.split()] if tr_str else None
        for obj in subroot.iter():
            if obj.tag.endswith('object') and obj.attrib.get('id') == str(subid):
                base_idx = len(verts)
                for e in obj.iter():
                    if e.tag.endswith('vertex'):
                        x = float(e.attrib['x'])
                        y = float(e.attrib['y'])
                        z = float(e.attrib['z'])
                        if tr and len(tr) == 12:
                            nx = tr[0]*x + tr[3]*y + tr[6]*z + tr[9]
                            ny = tr[1]*x + tr[4]*y + tr[7]*z + tr[10]
                            nz = tr[2]*x + tr[5]*y + tr[8]*z + tr[11]
                            x, y, z = nx, ny, nz
                        verts.append((x, y, z))
                    elif e.tag.endswith('triangle'):
                        tris.append((
                            base_idx + int(e.attrib['v1']),
                            base_idx + int(e.attrib['v2']),
                            base_idx + int(e.attrib['v3']),
                        ))
                break
    return verts, tris


def decimate_vertex_cluster(verts, tris, target_tris):
    """Fast adaptive spatial voxel vertex clustering preserving silhouette & crisp edges."""
    if len(tris) <= target_tris:
        return verts, tris

    xs = [v[0] for v in verts]
    ys = [v[1] for v in verts]
    zs = [v[2] for v in verts]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    span = max(max_x - min_x, max_y - min_y, max_z - min_z, 1e-4)

    # Estimate grid resolution from triangle reduction ratio
    ratio = math.sqrt(target_tris / float(len(tris)))
    # Try up to 3 iterations to hit within [0.75, 1.35] * target_tris
    grid = max(32.0, min(220.0, 145.0 * ratio))
    best_v, best_t = verts, tris

    for _ in range(3):
        inv = grid / span
        cell_sum = {}
        v_to_cell = [0] * len(verts)
        cell_id = {}
        new_verts = []
        for idx, (x, y, z) in enumerate(verts):
            key = (int((x - min_x) * inv), int((y - min_y) * inv), int((z - min_z) * inv))
            cid = cell_id.get(key)
            if cid is None:
                cid = len(new_verts)
                cell_id[key] = cid
                cell_sum[cid] = [x, y, z, 1]
                new_verts.append(None)
            else:
                s = cell_sum[cid]
                s[0] += x; s[1] += y; s[2] += z; s[3] += 1
            v_to_cell[idx] = cid
        for cid, s in cell_sum.items():
            n = float(s[3])
            new_verts[cid] = (s[0] / n, s[1] / n, s[2] / n)

        new_tris = []
        seen = set()
        for a, b, c in tris:
            na, nb, nc = v_to_cell[a], v_to_cell[b], v_to_cell[c]
            if na == nb or nb == nc or nc == na:
                continue
            # Deduplicate identical triangles
            tri_key = (na, nb, nc) if na < nb and na < nc else ((nb, nc, na) if nb < nc else (nc, na, nb))
            if tri_key in seen:
                continue
            seen.add(tri_key)
            new_tris.append((na, nb, nc))

        best_v, best_t = new_verts, new_tris
        if target_tris * 0.72 <= len(new_tris) <= target_tris * 1.35:
            break
        if len(new_tris) > 0:
            grid *= math.sqrt(target_tris / float(len(new_tris)))
            grid = max(24.0, min(260.0, grid))

    return best_v, best_t


def choose_material(bid, faction, nx, ny, nz, r, fnx, fny, fnz, wear, damaged):
    """Per-building semantic PBR coloring rules (nx, ny in [-1,1], nz in [0,1], r in [0,1.4])."""
    # Battle-damaged scorch patches (2 organic blast zones + glowing hot slag inside craters)
    if damaged:
        d1 = math.hypot(nx - 0.18, ny + 0.22) + abs(nz - 0.42) * 0.85
        d2 = math.hypot(nx + 0.30, ny - 0.16) + abs(nz - 0.25) * 0.90
        if d1 < 0.22 or d2 < 0.19:
            return 'ember_glow' if (d1 < 0.08 or d2 < 0.07) else 'charred'
        if d1 < 0.38 or d2 < 0.34:
            return 'charred'

    is_allied = (faction == 'allied')

    # --- Building-specific iconic multi-material schemes ---
    if bid == 'NANRCT':
        # 3 hollow brick cooling towers + glowing radioactive GREEN central core + iron pipes!
        if nz < 0.14 and fnz > 0.55:
            return 'concrete_dark' if r > 0.78 else 'concrete'
        if r < 0.30 and nz > 0.20:
            if nz < 0.56 and fnz > 0.30:
                return 'lamp_green'
            return 'soviet_iron' if nz > 0.55 else 'team_bright'
        # Inside cooling tower throats (inward-facing near top)
        if nz > 0.62 and fnz < 0.25 and ((nx * fnx + ny * fny) < -0.15):
            return 'charred'
        if nz > 0.86 and fnz > 0.45:
            return 'concrete_light'
        if 0.34 < nz < 0.44 and r > 0.32:
            return 'team'
        return 'brick' if abs(fnz) < 0.72 else 'soviet_iron'

    if bid == 'NATECH':
        # Grand Kremlin red-brick palace + white stone cornices + gleaming GOLD onion dome!
        if nz < 0.08:
            return 'concrete'
        if r < 0.24 and nz > 0.88:
            return 'lamp_red'
        if r < 0.30 and nz > 0.58:
            return 'dome_gold'
        if r < 0.40 and 0.42 < nz <= 0.58:
            return 'team_bright' if fnz > 0.35 else 'concrete_light'
        if 0.30 < nz < 0.38 and fnz > 0.45:
            return 'team_bright'
        if 0.18 < nz < 0.24 and fnz > 0.4:
            return 'concrete_light'
        return 'brick' if abs(fnz) < 0.65 else 'concrete_light'

    if bid == 'GAWEAT':
        # Allied Weather Control Device: chrome lightning orbs + stacked blue/white insulator rings!
        if nz < 0.10:
            return 'concrete_light' if r > 0.65 else 'team_bright'
        # Central huge top sphere & 4 corner satellite spheres
        if (r < 0.36 and nz > 0.58) or (r > 0.52 and 0.22 < nz < 0.54):
            return 'lamp_cyan' if (nz > 0.90 and r < 0.15) else 'tesla_orb'
        if 0.10 <= nz <= 0.22:
            return 'team_bright' if fnz > 0.35 else 'allied_steel'
        if 0.32 < nz < 0.48 and r < 0.38:
            return 'team_bright' if (int(nz * 18) % 2 == 0) else 'copper'
        return 'allied_white'

    if bid == 'GACSPH':
        # Allied Chronosphere: ribbed silver-white dome + glowing cyan/blue arc + rear accelerator!
        if nz < 0.11:
            return 'concrete_light' if fnz > 0.55 else 'concrete_dark'
        # Dome region (typically one half of the 4x3 pad)
        if nz > 0.72 and fnz > 0.40:
            return 'lamp_cyan'
        if 0.48 < nz <= 0.72 and abs(fnz) > 0.25:
            return 'team_bright' if wear > 0.34 else 'allied_white'
        if 0.22 < nz < 0.42 and abs(fnz) < 0.45:
            return 'team'
        return 'allied_white' if fnz > 0.2 else 'allied_steel'

    if bid == 'NAIRON':
        # Soviet Iron Curtain: dark obsidian iron sphere + crimson energy underside + red perimeter pipes!
        if nz < 0.12:
            return 'concrete_dark' if r > 0.78 else 'concrete'
        if r < 0.46 and nz > 0.36:
            if 0.36 < nz < 0.48 and fnz < 0.15:
                return 'lamp_red'
            return 'soviet_dark' if wear < 0.42 else 'soviet_iron'
        if r > 0.52 and nz < 0.38:
            return 'team_bright' if fnz > 0.25 else 'soviet_iron'
        return 'team' if nz < 0.36 else 'soviet_iron'

    if bid == 'ATESLA':
        # Allied Prism Tower: crystal prism crown + glowing cyan focus + white/blue column!
        if nz < 0.14:
            return 'concrete_light' if fnz > 0.6 else 'team_bright'
        if nz > 0.70:
            return 'lamp_cyan' if (r < 0.26 or fnz > 0.62) else 'tesla_orb'
        if 0.54 < nz <= 0.70:
            return 'team_bright'
        return 'allied_white' if r > 0.16 else 'allied_steel'

    if bid == 'NAPOWR':
        # Soviet Tesla Reactor: twin dark/brick generator boxes flanking central gleaming metal Tesla orb!
        if nz < 0.10:
            return 'concrete_dark' if r > 0.75 else 'concrete'
        if r < 0.38 and nz > 0.22:
            return 'lamp_cyan' if (nz > 0.76 and r < 0.16) else 'tesla_orb'
        if nz > 0.68 and fnz > 0.45:
            return 'team_bright'
        if 0.45 < nz < 0.60 and abs(fnz) < 0.4:
            return 'team'
        return 'brick' if abs(fnz) < 0.55 else 'soviet_iron'

    if bid == 'GAPOWR':
        # Allied Power Plant: 3 turbine cylinders + blue trim + glowing blue vents!
        if nz < 0.10:
            return 'concrete_light'
        if nz > 0.80 and fnz > 0.55:
            return 'allied_steel'
        if 0.56 < nz < 0.74:
            return 'team_bright'
        if 0.22 < nz < 0.34 and abs(fnz) < 0.4:
            return 'glass_blue'
        return 'allied_white' if fnz > -0.1 else 'allied_steel'

    if bid == 'GATECH':
        # Allied Battle Lab: white futuristic curves + blue reflective glass curtain walls + blue spire!
        if nz < 0.08:
            return 'concrete_light'
        if nz > 0.72:
            return 'lamp_cyan' if nz > 0.92 else 'allied_steel'
        if (0.24 < nz < 0.42 or 0.50 < nz < 0.64) and abs(fnz) < 0.45:
            return 'glass_blue'
        if abs(nx) < 0.22 and nz < 0.70:
            return 'team_bright'
        return 'allied_white'

    if bid == 'GAAIRC':
        # Allied Airforce Command: asphalt helipads with yellow lines + white ATC tower + blue glass!
        if nz < 0.10:
            if fnz > 0.7:
                return 'hazard_yellow' if (abs(nx) < 0.06 or abs(ny) < 0.06) else 'asphalt'
            return 'concrete_dark'
        if 0.52 < nz < 0.68 and abs(fnz) < 0.5:
            return 'glass_blue'
        if nz > 0.78:
            return 'team_bright'
        if 0.34 < nz < 0.46:
            return 'team_bright'
        return 'allied_white'

    if bid == 'GAOREP':
        # Allied Ore Purifier: glowing amber furnace core + encircling silver conduit + blue clamps!
        if nz < 0.11:
            return 'concrete_light'
        if r < 0.36 and 0.36 < nz < 0.54:
            return 'lamp_amber'
        if r > 0.52 and 0.16 < nz < 0.42:
            return 'team_bright' if abs(fnz) < 0.45 else 'allied_white'
        if nz > 0.68:
            return 'allied_steel'
        return 'allied_white'

    if bid == 'GAGAP':
        # Allied Gap Generator: sleek tower + amber emitter crown!
        if nz < 0.14:
            return 'concrete_light' if r > 0.65 else 'team_bright'
        if nz > 0.68:
            return 'lamp_amber' if r < 0.28 else 'allied_white'
        if 0.24 < nz < 0.42:
            return 'team_bright'
        return 'allied_steel' if r < 0.25 else 'allied_white'

    if bid == 'GASPYSAT':
        # Allied Spy Satellite: huge white parabolic dish + blue trim + cyan beacon!
        if nz < 0.10:
            return 'concrete_light'
        if nz > 0.85:
            return 'lamp_cyan'
        if 0.24 < nz < 0.40:
            return 'team_bright'
        return 'allied_white' if fnz > 0.15 else 'allied_steel'

    if bid == 'NARADR':
        # Soviet Radar: concrete bunker + crimson buttresses + yellow turret collar + metallic dish!
        if nz < 0.12:
            return 'concrete_dark'
        if 0.12 <= nz < 0.34:
            return 'team_bright' if r > 0.48 else 'concrete'
        if 0.34 <= nz < 0.46:
            return 'hazard_yellow'
        if nz > 0.88:
            return 'lamp_amber'
        return 'concrete_light' if fnz > 0.15 else 'soviet_iron'

    if bid == 'NAPSIS':
        # Soviet Psychic Sensor: dark iron pedestal + glowing golden core + red trim!
        if nz < 0.16:
            return 'soviet_iron' if r < 0.55 else 'team_bright'
        if 0.32 < nz < 0.64 and r < 0.26:
            return 'lamp_amber'
        if nz > 0.64:
            return 'soviet_dark' if abs(fnz) < 0.5 else 'team_bright'
        return 'soviet_iron'

    if bid in ('GADEPT', 'NADEPT'):
        # Service Depots: concrete/asphalt pad + hazard yellow rim + booth (clean team/steel, yellow only on narrow crane/rim!)
        if nz < 0.16:
            if fnz > 0.7:
                return 'hazard_yellow' if r > 0.82 else ('concrete_light' if is_allied else 'asphalt')
            return 'concrete_dark'
        if nz > 0.72 and r < 0.55:
            return 'hazard_yellow'
        if 0.42 < nz <= 0.72 and fnz > 0.45:
            return 'team_bright'
        if 0.24 < nz < 0.40 and abs(fnz) < 0.45:
            return 'team'
        return 'allied_white' if is_allied else 'brick'

    if bid in ('GACNST', 'NACNST'):
        # Construction Yards: concrete pad + yellow crane boom + bold team roofs!
        if nz < 0.10:
            return 'concrete_light' if is_allied else 'concrete'
        if nz > 0.68:
            return 'hazard_yellow' if (wear > 0.30 and r > 0.22) else ('allied_steel' if is_allied else 'soviet_iron')
        if 0.38 < nz <= 0.68 and fnz > 0.35:
            return 'team_bright'
        if 0.16 < nz < 0.30 and abs(fnz) < 0.4:
            return 'team'
        return 'allied_white' if is_allied else ('brick' if abs(fnz) < 0.6 else 'soviet_iron')

    if bid in ('GAWEAP', 'GAREFN', 'GAPILE'):
        # Allied Factories & Barracks: concrete pad + crisp brushed steel arch + royal blue ribs + clean mechanical props!
        if nz < 0.10:
            return 'asphalt' if (fnz > 0.72 and r < 0.75) else 'concrete_light'
        if nz > 0.76 and fnz > 0.35:
            return 'team_bright'
        if 0.32 < nz < 0.48 and abs(fnz) < 0.45:
            return 'team_bright'
        if nz < 0.22 and r > 0.68:
            return 'allied_steel'
        return 'allied_white' if fnz > -0.05 else 'allied_steel'

    if bid == 'NAREFN':
        # Soviet Ore Refinery: concrete pad + twin iron blast furnaces + crimson crusher hall + hazard hopper!
        if nz < 0.10:
            return 'concrete'
        if nz > 0.72:
            return 'soviet_dark' if fnz > 0.45 else 'soviet_iron'
        if 0.36 < nz < 0.58 and r < 0.48:
            return 'team_bright'
        if 0.10 <= nz < 0.22 and r > 0.58 and fnz > 0.5:
            return 'hazard_yellow'
        return 'brick' if abs(fnz) < 0.55 else 'soviet_iron'

    if bid == 'GAPILL':
        # Allied Pillbox: concrete bunker + dark gun slit + blue top trim!
        if nz < 0.16:
            return 'concrete_dark'
        if 0.46 < nz < 0.66 and abs(fnz) < 0.35:
            return 'soviet_dark'
        if nz > 0.78:
            return 'team_bright'
        return 'concrete_light'

    # Fallback faction painter
    if nz < 0.10:
        return 'concrete_light' if is_allied else 'concrete'
    if 0.45 < nz < 0.65:
        return 'team_bright'
    return 'allied_white' if is_allied else 'brick'


def pack_3mf_to_bin(verts, tris, bid, faction, base_span, yaw_deg, scale_mul, z_stretch=1.0, damaged=False):
    # Rotate vertices around Z by yaw_deg
    rad = math.radians(yaw_deg)
    cy, sy = math.cos(rad), math.sin(rad)
    rverts = [(x * cy - y * sy, x * sy + y * cy, z) for (x, y, z) in verts]

    xs = [v[0] for v in rverts]
    ys = [v[1] for v in rverts]
    zs = [v[2] for v in rverts]
    min_x, max_x = min(xs), max(xs)
    min_y, max_y = min(ys), max(ys)
    min_z, max_z = min(zs), max(zs)
    cx0 = (min_x + max_x) * 0.5
    cy0 = (min_y + max_y) * 0.5
    sx = max(max_x - min_x, 1e-4)
    sy_span = max(max_y - min_y, 1e-4)
    sz = max(max_z - min_z, 1e-4)

    # Fit cleanly inside existing Iron Tide footprint base_span
    span_x, span_y = float(base_span[0]), float(base_span[1])
    scale = min((span_x * 0.94) / sx, (span_y * 0.94) / sy_span) * scale_mul
    z_scale = scale * z_stretch
    sverts = [((x - cx0) * scale, (y - cy0) * scale, (z - min_z) * z_scale) for (x, y, z) in rverts]
    s_half_x = max(sx * scale * 0.5, 1e-4)
    s_half_y = max(sy_span * scale * 0.5, 1e-4)
    s_height = max(sz * z_scale, 1e-4)

    # Compute per-triangle face normals & smooth vertex normals (for crisp edge wear & lighting)
    v_norm = [[0.0, 0.0, 0.0] for _ in range(len(sverts))]
    tri_norms = []
    for a, b, c in tris:
        pa, pb, pc = sverts[a], sverts[b], sverts[c]
        ux, uy, uz = pb[0] - pa[0], pb[1] - pa[1], pb[2] - pa[2]
        vx, vy, vz = pc[0] - pa[0], pc[1] - pa[1], pc[2] - pa[2]
        nx = uy * vz - uz * vy
        ny = uz * vx - ux * vz
        nz = ux * vy - uy * vx
        nl = math.hypot(nx, ny, nz)
        if nl > 1e-8:
            fn = (nx / nl, ny / nl, nz / nl)
            # Weight vertex normal by area (raw cross product)
            for idx in (a, b, c):
                vn = v_norm[idx]
                vn[0] += nx; vn[1] += ny; vn[2] += nz
        else:
            fn = (0.0, 0.0, 1.0)
        tri_norms.append(fn)

    smooth_vn = []
    for vn in v_norm:
        nl = math.hypot(vn[0], vn[1], vn[2])
        smooth_vn.append((vn[0]/nl, vn[1]/nl, vn[2]/nl) if nl > 1e-8 else (0.0, 0.0, 1.0))

    # Pack into Iron Tide 14-float vertex binary format (+X, +Y=old +Z, -Z=old +Y)
    vert_count = len(tris) * 3
    buf = bytearray(4 + vert_count * 14 * 4)
    struct.pack_into('<I', buf, 0, vert_count)
    off = 4
    pack_vert = struct.Struct('<14f').pack_into

    min_gx = min_gy = min_gz = 1e9
    max_gx = max_gy = max_gz = -1e9

    for ti, (a, b, c) in enumerate(tris):
        pa, pb, pc = sverts[a], sverts[b], sverts[c]
        fnx, fny, fnz = tri_norms[ti]
        # Triangle centroid in normalized local coordinates
        tcx = ((pa[0] + pb[0] + pc[0]) / 3.0) / s_half_x
        tcy = ((pa[1] + pb[1] + pc[1]) / 3.0) / s_half_y
        tcz = ((pa[2] + pb[2] + pc[2]) / 3.0) / s_height
        tr = math.hypot(tcx, tcy)

        # Average dihedral sharpness = edge wear!
        w_sum = 0.0
        for idx in (a, b, c):
            vn = smooth_vn[idx]
            dotp = max(-1.0, min(1.0, fnx * vn[0] + fny * vn[1] + fnz * vn[2]))
            w_sum += max(0.0, 1.0 - dotp)
        wear_avg = min(1.0, (w_sum / 3.0) * 1.6)

        mat_name = choose_material(bid, faction, tcx, tcy, tcz, tr, fnx, fny, fnz, wear_avg, damaged)
        base_rgb, edge_rgb, metal, rough, flag, tex_str = MATS[mat_name]
        is_lamp = (flag == 0.66)

        for idx in (a, b, c):
            px, py, pz = sverts[idx]
            vn = smooth_vn[idx]
            dotp = max(-1.0, min(1.0, fnx * vn[0] + fny * vn[1] + fnz * vn[2]))
            # Use crease shading: smooth when angle < 38 deg, crisp flat normal on hard architectural edges!
            if dotp > 0.78:
                onx, ony, onz = vn
            else:
                onx, ony, onz = fnx, fny, fnz
            w = min(1.0, max(0.0, (1.0 - dotp) * 1.45))
            sw = (w ** 1.25) * 0.45
            if is_lamp:
                rr, gg, bb = base_rgb[0] / 255.0, base_rgb[1] / 255.0, base_rgb[2] / 255.0
            else:
                rr = (base_rgb[0] * (1.0 - sw) + edge_rgb[0] * sw) / 255.0
                gg = (base_rgb[1] * (1.0 - sw) + edge_rgb[1] * sw) / 255.0
                bb = (base_rgb[2] * (1.0 - sw) + edge_rgb[2] * sw) / 255.0

            # Convert to Godot right-handed coordinates (+X, +Y=Z, -Z=Y)
            gx, gy, gz = px, pz, -py
            if gx < min_gx: min_gx = gx
            if gx > max_gx: max_gx = gx
            if gy < min_gy: min_gy = gy
            if gy > max_gy: max_gy = gy
            if gz < min_gz: min_gz = gz
            if gz > max_gz: max_gz = gz

            pack_vert(
                buf, off,
                gx, gy, gz,
                onx, onz, -ony,
                rr, gg, bb,
                w, metal, rough, flag, tex_str
            )
            off += 56

    bounds = {
        'min': [round(min_gx, 3), round(min_gy, 3), round(min_gz, 3)],
        'max': [round(max_gx, 3), round(max_gy, 3), round(max_gz, 3)],
    }
    return bytes(buf), len(tris), bounds


def main():
    t0 = time.time()
    zips = {}
    index_path = OUT_ROOT / 'index.json'
    index = json.loads(index_path.read_text(encoding='utf-8')) if index_path.exists() else {}

    for mf_name, oid, bid, faction, yaw_deg, scale_mul, z_stretch, target_tris in IMPORT_PLAN:
        if mf_name not in zips:
            zips[mf_name] = zipfile.ZipFile(MF_DIR / mf_name, 'r')
        zf = zips[mf_name]
        raw_v, raw_t = load_3mf_object(zf, oid)
        dec_v, dec_t = decimate_vertex_cluster(raw_v, raw_t, target_tris)

        for damaged in (False, True):
            var_id = f'{bid}_DAMAGED' if damaged else bid
            bld_dir = OUT_ROOT / var_id.lower()
            meta_path = bld_dir / 'building.json'
            meta = json.loads(meta_path.read_text(encoding='utf-8'))
            keep_yaw = float(meta.get('yaw_offset_deg', 0.0))
            base_span = meta.get('base_span', [60.0, 60.0])

            buf, final_tris, bounds = pack_3mf_to_bin(
                dec_v, dec_t, bid, faction, base_span, yaw_deg, scale_mul, z_stretch=z_stretch, damaged=damaged
            )
            (bld_dir / 'body.bin').write_bytes(buf)
            meta['parts'] = [{'name': 'body', 'file': 'body.bin', 'anim': None}]
            meta['bounds'] = bounds
            meta['height'] = round(bounds['max'][1] - bounds['min'][1], 3)
            meta['tri_count'] = final_tris
            meta['yaw_offset_deg'] = keep_yaw
            # Remove wall-projected decals that might float on complex 3MF silhouettes
            meta['decals'] = []
            # Keep ATESLA 3D top prism laser muzzle locked to exact 3MF tower apex!
            if bid == 'ATESLA':
                meta['muzzle_local'] = [0.0, round(bounds['max'][1] * 0.90, 2), 0.0]
                meta['muzzle_part'] = 'body'
            meta['source_3mf'] = f'{mf_name}#oid={oid}'
            meta_path.write_text(json.dumps(meta, indent=2), encoding='utf-8')
            index[var_id] = f'{var_id.lower()}/building.json'

        print(f'[3MF->RA2] {bid:8s} (oid={oid:>2}): {len(raw_t):>7} -> {final_tris:>6} tris | h={bounds["max"][1]:.1f} | span={base_span}')

    index_path.write_text(json.dumps(index, indent=2), encoding='utf-8')
    for zf in zips.values():
        zf.close()
    print(f'\n[DONE] Imported 24 pure RA2 3MF buildings (48 intact+damaged variants) in {time.time() - t0:.1f}s!')


if __name__ == '__main__':
    main()
