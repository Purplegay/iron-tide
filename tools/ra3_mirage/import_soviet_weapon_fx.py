"""Extract & compile original RA3 Uprising Soviet weapon VFX (FXLists, Particles, LaserDraws, StreamDraws, Drawables, 3D Projectiles & Textures) from installed Steam Uprising + EA XML."""
from pathlib import Path
import hashlib, io, json, math, re, struct, sys
import xml.etree.ElementTree as ET
from PIL import Image

TOOLS_DIR = Path(__file__).resolve().parent
sys.path.insert(0, str(TOOLS_DIR))
from extract_uprising import Big, manifest
from import_reaper_fx import tree
from import_expansion import cv

ROOT = TOOLS_DIR.parents[1]
XML_ROOT = ROOT / 'refs/ea-modding-support/Uprising/Xml'
GAME_DIR = Path(r'C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising')
CACHE_DIR = ROOT / 'refs/ra3-soviet-weapon-fx'
DEST = ROOT / 'iron_tide/assets/ra3/soviet/weapon_fx'

TARGET_UNITS = {
    # T1
    'R3S_BEAR': 'SovietScoutInfantry',
    'R3S_CONS': 'SovietAntiInfantryInfantry',
    'R3S_FLAK': 'SovietAntiVehicleInfantry',
    'R3S_ENG': 'SovietEngineer',
    'R3S_MINER': 'SovietMiner',
    'R3S_DRONE': 'SovietScoutVehicle',
    'R3S_SICKLE': 'SovietAntiInfantryVehicle',
    'R3S_FROG': 'SovietAntiAirShip',
    'R3S_RAY': 'SovietAntiNavyShipTech1',
    'R3S_SENTRY': 'SovietBaseDefenseGround',
    'R3S_AA': 'SovietBaseDefenseAir',
    # Tech
    'R3S_TROOP': 'SovietHeavyAntiVehicleInfantry',
    'R3S_NAT': 'SovietCommandoTech1',
    'R3S_HAMMER': 'SovietAntiVehicleVehicleTech1',
    'R3S_V4': 'SovietAntiStructureVehicle',
    'R3S_AKULA': 'SovietAntiNavyShipTech2',
    'R3S_DREAD': 'SovietAntiStructureShip',
    'R3S_TWIN': 'SovietAntiGroundAircraft',
    'R3S_MIG': 'SovietFighterAircraft',
    'R3S_KIROV': 'SovietBomberAircraft',
    'R3S_DESOL': 'SovietDesolatorInfantry',
    'R3S_GRIND': 'SovietGrinderVehicle',
    'R3S_BIKE': 'SovietMortarcycle',
    'R3S_COIL': 'SovietBaseDefenseAdvanced',
}

EXTRA_PROJS = [
    'SovietAntiStructureVehicleMIRVMiniRocketProjectile',
    'SovietAntiStructureVehicleMIRVMiniRocketProjectile_Veteran',
    'SovietAntiNavyShipTech2SuperTorpedoProjectile',
    'SovietMortarcycleMolotovCocktailProjectile',
    'SovietBombingRunBombProjectile',
    'SovietAntiVehicleVehicleTech1TankProjectile',
    'SovietAntiGroundAircraftWeaponProjectile',
    'SovietAntiInfantryInfantryMolotovCocktailProjectile',
    'SovietAntiVehicleInfantryMagneticBombProjectile',
    'SovietBlatGunProjectile',
    'SovietMortarcycleMortarWeaponProjectile',
]

EXTRA_WEAPONS = [
    'SovietScoutInfantryRoar',
    'SovietAntiNavyShipTech1TeslaNova',
    'SovietCommandoPilotSnipeWeapon',
    'SovietBombingRunWeapon',
    'SovietBombingRunWeaponWarhead',
]

EXTRA_FX = [
    'FX_DogStun',
    'FX_SovietManCannon',
    'FX_SovietPilotSnipeFire',
    'FX_SOV_Natasha_PilotSnipe',
    'FX_SovietSickleLand',
    'FX_Sov_Grinder_Grind',
    'FX_MuzzleSoviet',
    'FX_TeslaBoatFire',
    'FX_TeslaTrooperFire',
    'FX_TeslaTrooperFire_Vet',
    'FX_SOV_FlakTrooper_MagneticMineExplosion',
    'FX_Soviet_MolCocktailHit',
    'FX_Soviet_MolCocktailBIGHit',
    'FX_Soviet_MolCocktailBIGHitVet',
    'FX_SovietDesolatorBlatHit',
    'FX_SovietDesolatorPrimaryFireVet',
    'FX_SOV_MortarCycle_MortarExplo1',
    'FX_SOV_MortarCycle_MortarExplo1Vet',
    'FX_SOV_V4Explosion',
    'FX_SOV_V4Explosion_Vet',
    'FX_SOV_V4MissileLauncher_MIRVmissileSplit',
    'FX_SovWaterTorpedoExplosion',
    'FX_SovWaterTorpedoExplosion_Vet',
    'FX_SovietAntiNavyShipTech2SuperTorpedoWarhead',
    'FX_DreadnoughtV4Explosion',
    'FX_DreadnoughtV4Explosion_Vet',
    'FX_SOV_Hind_MissleFire',
    'FX_SOV_Hind_MissleExplosion',
    'FX_SOV_Hind_MissleExplosion_Vet',
    'FX_SovietMigMissilesFire',
    'FX_SovietMigMissilesFire_Vet',
    'FX_SOV_Mig_MissileImpact',
    'FX_SOV_KirovV4Explosion',
    'FX_TankImpactMed',
    'FX_SovietTankGun',
    'FX_SovietTankGun_Vet',
    'FX_V4MissileFire',
    'FX_V4MissileFire_Vet',
    'FX_MuzzleSovietSickle',
    'FX_MuzzleSovietAir',
    'FX_MuzzleSovietAir_Vet',
    'FX_MuzzleSovietSentryGun',
    'FX_SovBatteryFire',
    'FX_SovBatteryFire_Vet',
    'FX_SovietFlakTrooperFire',
    'FX_SovietFlakTrooperFire_Vet',
    'FX_BearSlashMaul',
    'FX_SOV_TerrorDrone_WeaponFire',
    'FX_SovietSniperFire',
    'FX_SovietSniperFireHeroic',
    'FX_SovietMortarLaunch',
    'FX_SovietMortarLaunchVet',
    'FX_SOV_TeslaStingray_Nova',
    'FX_SovPPXP',
]


def uint(b, p=0, n=1):
    v = struct.unpack_from('<' + 'I' * n, b, p)
    return v[0] if n == 1 else list(v)


def floats(b, p, n):
    return list(struct.unpack_from('<' + 'f' * n, b, p))


def decode_w3d_mesh(name, bin_data, imp_data, ref_names):
    b = bin_data
    n, stride, start, ds, dp, nb, bp = uint(b, uint(b, 4), 7)
    decl = b[dp:dp + ds].rstrip(b'\0').decode()
    fields = {k: (int(o, 16), f) for k, o, f in (s.split(':') for s in decl.split())}
    attrs = {}
    for k, (offset, fmt) in fields.items():
        values = []
        for i in range(n):
            p = start + i * stride + offset
            if fmt.endswith('f32'):
                size = int(fmt[:-3])
                values.append(floats(b, p, size))
            elif k.startswith(('i', 'w', 'c')):
                values.append(list(b[p:p + 4]))
        attrs[k] = values
    count, ptr = uint(b, 52, 2)
    indices = []
    for i in range(count):
        size, offset = uint(b, ptr + i * 24, 2)
        assert size == 3, (name, size)
        indices.extend(uint(b, offset, 3))
    sl, sp, tl, tp, cc, cp = uint(b, 60, 6)
    shader_name = b[sp:sp + sl].rstrip(b'\0').decode() if sl else ''
    tech_name = b[tp:tp + tl].rstrip(b'\0').decode() if tl else ''
    constants = {}
    slots = set(uint(imp_data, 0, len(imp_data) // 4)) if imp_data else set()
    ptrs = uint(b, cp, cc) if cc > 1 else ([uint(b, cp)] if cc else [])
    for p in ptrs:
        typ, nl, np = uint(b, p, 3)
        key = b[np:np + nl].rstrip(b'\0').decode()
        if typ == 0xa59096a6:
            idx = uint(b, p + 12)
            if p + 12 in slots and 1 <= idx <= len(ref_names):
                val = dict(import_index=idx, asset=ref_names[idx - 1])
            else:
                val = dict(import_index=idx, asset='')
        elif typ == 0xdf08df25:
            length, offset = uint(b, p + 12, 2)
            val = floats(b, offset, length)
        elif typ == 0x89181982:
            val = struct.unpack_from('<i', b, p + 12)[0]
        elif typ == 0xa3f84c3d:
            val = bool(b[p + 12])
        else:
            val = None
        constants[key] = val
    return dict(
        name=name,
        attributes=attrs,
        indices=indices,
        material=dict(shader=shader_name, technique=tech_name, constants=constants),
    )


def convert_mesh_to_part(mesh, tex_register):
    a = mesh['attributes']
    mat = mesh['material']
    p0 = a.get('p0', [])
    n0 = a.get('n0', [[0.0, 0.0, 1.0]] * len(p0))
    t0 = a.get('t0', [[0.0, 0.0]] * len(p0))
    t1 = a.get('t1', t0)
    c0 = a.get('c0', [])
    textures = {}
    for k, v in mat['constants'].items():
        if isinstance(v, dict) and str(v.get('asset', '')).startswith('Texture:'):
            tname = v['asset'].split(':', 1)[1]
            textures[k] = tex_register(tname)
    return dict(
        name=mesh['name'].split(':', 1)[-1],
        vertices=sum([cv(v) for v in p0], []),
        normals=sum([cv(v) for v in n0], []),
        uv=sum(t0, []),
        uv2=sum(t1, []),
        colors=c0,
        indices=mesh['indices'],
        material=mat,
        textures=textures,
    )


def decode_texture_png(bin_data):
    offset = bin_data.find(b'DDS ')
    assert offset >= 0, 'DDS header not found'
    dds = bin_data[offset:]
    if uint(dds, 84) == 113:  # A16B16G16R16F
        h, w = uint(dds, 12, 2)
        values = struct.unpack_from('<' + 'e' * (w * h * 4), dds, 128)
        im = Image.frombytes('RGBA', (w, h), bytes(round(max(0.0, min(1.0, v)) * 255) for v in values))
    else:
        im = Image.open(io.BytesIO(dds)).convert('RGBA')
    buf = io.BytesIO()
    im.save(buf, format='PNG')
    return buf.getvalue()


def main():
    DEST.mkdir(parents=True, exist_ok=True)
    (DEST / 'drawables').mkdir(exist_ok=True)
    (DEST / 'projectiles').mkdir(exist_ok=True)
    CACHE_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Load XML banks
    fxlists = {}
    for p in XML_ROOT.rglob('FXList*.xml'):
        try:
            for n in ET.parse(p).findall('.//{*}FXList'):
                if n.get('id'):
                    fxlists[n.get('id')] = n
        except Exception:
            pass

    damage_fx = {}
    for g in ET.parse(XML_ROOT / 'GlobalData/DamageFX.xml').getroot():
        gid = g.get('id')
        if not gid:
            continue
        damage_fx[gid] = {c.get('Type'): dict(c.attrib) for c in g if c.get('Type')}

    weapons = {}
    for p in XML_ROOT.rglob('*.xml'):
        if 'Weapon' not in p.name and p.parent.name != 'GlobalData':
            continue
        try:
            for w in ET.parse(p).findall('.//{*}WeaponTemplate'):
                if w.get('id'):
                    weapons[w.get('id')] = w
        except Exception:
            pass

    objs = {}
    for sub in ('Soviet', 'EP1/Soviet', 'GlobalData', 'Neutral', 'BaseObjects'):
        d = XML_ROOT / sub
        if not d.exists():
            continue
        for p in d.rglob('*.xml'):
            try:
                for go in ET.parse(p).findall('.//{*}GameObject'):
                    if go.get('id'):
                        objs[go.get('id')] = go
            except Exception:
                pass

    particles = {}
    for sub in ('FXParticleSystems', 'EP1'):
        d = XML_ROOT / sub
        if not d.exists():
            continue
        for p in d.rglob('*.xml'):
            try:
                for ps in ET.parse(p).findall('.//{*}FXParticleSystemTemplate'):
                    if ps.get('id'):
                        particles[ps.get('id')] = ps
            except Exception:
                pass

    print(f'XML Loaded: fxlists={len(fxlists)} weapons={len(weapons)} objs={len(objs)} particles={len(particles)}')

    need_fx = set(fid for fid in EXTRA_FX if fid in fxlists)
    need_ps = set()
    need_dmg_types = set(['ALLIED_DOG', 'SOVIET_AK47', 'SOVIET_FLAK', 'SOVIET_MACHINEGUN', 'SOVIET_MORTAR', 'SOVIET_TESLA', 'SOVIET_SNIPERRIFLE', 'SOVIET_CANNON'])
    need_proj_models = set()
    need_tex_names = set()
    need_drawables = set()
    lasers_out = {}
    streams_out = {}
    proj_specs = {}

    def collect_laser_draws(key, go):
        specs = []
        for ld in go.findall('.//{*}LaserDraw'):
            lid = ld.get('id', '')
            if key == 'R3S_HAMMER' and lid not in ('ModuleTag_LaserDrawOuter', 'ModuleTag_LaserDrawMid', 'ModuleTag_LaserDrawInner'):
                continue
            maps = [v.text for v in ld.findall('.//{*}Texture/{*}Value') if v.text]
            em = [float(v.text) for v in ld.findall(".//{*}Float[@Name='ColorEmissive']/{*}Value") if v.text]
            if not em:
                em = [1.0, 1.0, 1.0]
            for m in maps:
                need_tex_names.add(m)
            specs.append(dict(id=lid, attrs=dict(ld.attrib), maps=[m + '.png' for m in maps], emissive=em))
        if specs:
            lasers_out[key] = specs

    def collect_stream_draws(key, go):
        for sd in go.findall('.//{*}StreamDraw'):
            maps = [v.text for v in sd.findall('.//{*}Texture/{*}Value') if v.text]
            for m in maps:
                need_tex_names.add(m)
            ps_list = [p.text for p in sd.findall('.//{*}ParticleSys') if p.text]
            for psn in ps_list:
                need_ps.add(psn)
            streams_out[key] = dict(attrs=dict(sd.attrib), maps=[m + '.png' for m in maps], particles=ps_list)

    def inspect_projectile(pt):
        if pt in proj_specs:
            return
        po = objs.get(pt)
        if po is None:
            return
        mdls = []
        for m in po.findall('.//{*}Model'):
            mn = m.get('Name')
            if mn and mn not in mdls:
                mdls.append(mn)
                need_proj_models.add(mn)
        ps_list = []
        for ps in po.findall('.//{*}ParticleSysBone'):
            pn = ps.get('FXParticleSystemTemplate')
            if pn:
                need_ps.add(pn)
                if pn not in ps_list:
                    ps_list.append(pn)
        evs = []
        for ev in po.findall('.//{*}Event'):
            fxid = ev.get('FX')
            if fxid and fxid in fxlists:
                need_fx.add(fxid)
                if fxid not in evs:
                    evs.append(fxid)
        ground_fx = None
        for draw in po.iter():
            ground = draw.get('GroundHitFX')
            if ground in fxlists:
                need_fx.add(ground)
                ground_fx = ground
        proj_specs[pt] = dict(models=mdls, particles=ps_list, impacts=evs)
        if ground_fx:
            proj_specs[pt]['ground_impact'] = ground_fx

    def inspect_nugget(n):
        for entry in [n, *n.findall('{*}VeterancyProjectiles')]:
            if entry.get('ProjectileTemplate'):
                inspect_projectile(entry.get('ProjectileTemplate'))

    for uid, oid in TARGET_UNITS.items():
        go = objs.get(oid)
        if go is None:
            continue
        collect_laser_draws(uid, go)
        collect_stream_draws(uid, go)
        w_names = []
        for ws in go.findall('.//{*}WeaponSetUpdate//{*}Weapon'):
            wn = ws.get('Template')
            if wn and not wn.startswith('Leech_') and wn not in w_names:
                w_names.append(wn)
        for wn in w_names:
            w = weapons.get(wn)
            if w is None:
                continue
            for attr in ('FireFX', 'FireVeteranFX', 'PreAttackFX'):
                v = w.get(attr)
                if v and v in fxlists:
                    need_fx.add(v)
            for n in w.findall('.//{*}FireFXNugget'):
                if n.get('FXList') in fxlists:
                    need_fx.add(n.get('FXList'))
            for n in w.findall('.//{*}DamageNugget'):
                if n.get('DamageFXType'):
                    need_dmg_types.add(n.get('DamageFXType'))
            for n in w.findall('.//{*}ProjectileNugget'):
                inspect_nugget(n)

    for pt in EXTRA_PROJS:
        inspect_projectile(pt)

    for wn in EXTRA_WEAPONS:
        w = weapons.get(wn)
        if w is None:
            continue
        for attr in ('FireFX', 'FireVeteranFX'):
            if w.get(attr) in fxlists:
                need_fx.add(w.get(attr))
        for n in w.findall('.//{*}ParalyzeNugget'):
            if n.get('ParalyzeFX') in fxlists:
                need_fx.add(n.get('ParalyzeFX'))
        for n in w.findall('.//{*}ProjectileNugget'):
            inspect_nugget(n)

    # Collect DamageFX entries
    damage_out = {}
    for gid, entries in damage_fx.items():
        for dt in sorted(need_dmg_types):
            if dt in entries:
                damage_out.setdefault(gid, {})[dt] = entries[dt]
                for k, v in entries[dt].items():
                    if k.endswith('FX') and v in fxlists:
                        need_fx.add(v)

    # Expand FXList -> ParticleSystem
    effects_out = {}
    for fid in sorted(need_fx):
        fn = fxlists.get(fid)
        if fn is None:
            continue
        effects_out[fid] = tree(fn)
        for ps in fn.findall('.//{*}ParticleSystem'):
            if ps.get('Particle'):
                need_ps.add(ps.get('Particle'))

    # Expand SlaveSystem / PerParticleAttachedSystem
    q = list(need_ps)
    while q:
        pid = q.pop()
        pn = particles.get(pid)
        if pn is None:
            continue
        for attr in ('SlaveSystem', 'PerParticleAttachedSystem'):
            sub = pn.get(attr)
            if sub and sub not in need_ps:
                need_ps.add(sub)
                q.append(sub)

    particles_out = {}
    for pid in sorted(need_ps):
        pn = particles.get(pid)
        if pn is None:
            continue
        particles_out[pid] = tree(pn)
        if pn.get('ParticleTexture'):
            need_tex_names.add(pn.get('ParticleTexture'))
        if pn.get('Drawable'):
            need_drawables.add(pn.get('Drawable'))
        for gpu in pn.findall('.//{*}Gpu'):
            if gpu.get('DetailTexture'):
                need_tex_names.add(gpu.get('DetailTexture'))

    print(f'Collected: effects={len(effects_out)} particles={len(particles_out)} tex={len(need_tex_names)} drawables={len(need_drawables)} proj_models={len(need_proj_models)}')

    # 2. Read Uprising manifests and locate exact needed assets
    archives = {}
    rows = []
    for big_name, stream in [('StaticStream.big', 'static'), ('GlobalStream.big', 'global')]:
        big = Big(GAME_DIR / 'Data' / big_name)
        archives[stream] = big
        mdata = big.read('data\\' + stream + '.manifest')
        rr, _ = manifest(mdata, stream)
        rows.extend(rr)

    by_id = {(r['type'], r['instance']): r for r in rows}
    by_lower = {}
    for r in rows:
        by_lower.setdefault(r['name'].lower(), r)

    selected = {}

    def select_row(r):
        if r is None or r['name'] in selected:
            return
        selected[r['name']] = r
        kind = r['name'].split(':', 1)[0]
        if kind in ('W3DContainer', 'W3DMesh', 'W3DHierarchy'):
            for ref in r['references']:
                tgt = by_id.get(tuple(ref))
                if tgt is not None:
                    tk = tgt['name'].split(':', 1)[0]
                    if tk in ('W3DContainer', 'W3DMesh', 'W3DHierarchy', 'Texture'):
                        select_row(tgt)

    # Select textures (case-insensitive)
    tex_name_map = {}  # lower -> actual row name
    for tn in sorted(need_tex_names):
        r = by_lower.get('texture:' + tn.lower())
        if r:
            select_row(r)
            tex_name_map[tn.lower()] = r['name']
        else:
            print('WARN missing texture in BIG:', tn)

    # Select drawables (try W3DMesh first, then W3DContainer)
    drawable_rows = {}
    for dn in sorted(need_drawables):
        r = by_lower.get('w3dmesh:' + dn.lower())
        if r is None:
            # Find any W3DMesh starting with dn. or W3DContainer:dn
            rc = by_lower.get('w3dcontainer:' + dn.lower())
            if rc:
                select_row(rc)
                meshes = [by_id[tuple(ref)] for ref in rc['references'] if tuple(ref) in by_id and by_id[tuple(ref)]['name'].startswith('W3DMesh:')]
                if meshes:
                    r = meshes[0]
        if r is None:
            for k, v in by_lower.items():
                if k.startswith('w3dmesh:' + dn.lower() + '.'):
                    r = v
                    break
        if r:
            select_row(r)
            drawable_rows[dn.lower()] = r['name']
        else:
            print('WARN missing drawable in BIG:', dn)

    # Select projectile 3D models (W3DContainer or W3DMesh)
    proj_model_rows = {}
    for mn in sorted(need_proj_models):
        rc = by_lower.get('w3dcontainer:' + mn.lower())
        meshes = []
        if rc:
            select_row(rc)
            meshes = [by_id[tuple(ref)]['name'] for ref in rc['references'] if tuple(ref) in by_id and by_id[tuple(ref)]['name'].startswith('W3DMesh:')]
        if not meshes:
            # Try direct W3DMesh or prefix match
            for k, v in by_lower.items():
                if k == 'w3dmesh:' + mn.lower() or k.startswith('w3dmesh:' + mn.lower() + '.'):
                    select_row(v)
                    meshes.append(v['name'])
        if meshes:
            proj_model_rows[mn] = sorted(set(meshes))
        else:
            print('WARN missing projectile model in BIG:', mn)

    print(f'Selected BIG assets: {len(selected)} (drawables={len(drawable_rows)}/{len(need_drawables)}, proj_models={len(proj_model_rows)}/{len(need_proj_models)})')

    # 3. Extract needed slices from StaticStream & GlobalStream
    extracted_bin = {}
    extracted_imp = {}
    for stream, big in archives.items():
        wanted = [r for r in selected.values() if r['stream'] == stream]
        if not wanted:
            continue
        print(f'Reading {stream}.bin & .imp for {len(wanted)} assets...')
        bin_all = big.read('data\\' + stream + '.bin')
        imp_all = big.read('data\\' + stream + '.imp') if any(r['imp_size'] for r in wanted) else b''
        for r in wanted:
            if r['size']:
                extracted_bin[r['name']] = bin_all[r['offset']:r['offset'] + r['size']]
            if r['imp_size']:
                extracted_imp[r['name']] = imp_all[r['imp_offset']:r['imp_offset'] + r['imp_size']]
        del bin_all, imp_all

    # 4. Decode and save textures
    saved_textures = {}  # lower_base -> filename (e.g. 'FXFire01.png')

    def ensure_texture(tname):
        lk = tname.lower()
        if lk in saved_textures:
            return saved_textures[lk]
        rname = 'Texture:' + tname
        if rname not in extracted_bin:
            r = by_lower.get('texture:' + lk)
            if r:
                rname = r['name']
        if rname not in extracted_bin:
            print('WARN texture payload missing:', tname)
            return tname + '.png'
        out_name = rname.split(':', 1)[1] + '.png'
        png_bytes = decode_texture_png(extracted_bin[rname])
        (DEST / out_name).write_bytes(png_bytes)
        # Also save lowercase alias if XML referenced different casing (Godot on Windows is case-insensitive, Linux needs exact)
        saved_textures[lk] = out_name
        return out_name

    # Save all selected Texture assets
    for rname in sorted(extracted_bin):
        if rname.startswith('Texture:'):
            ensure_texture(rname.split(':', 1)[1])

    # Normalize ParticleTexture / DetailTexture casing in particles_out to actual saved PNG base
    for pid, ptree in particles_out.items():
        attrs = ptree.get('attrs', {})
        if attrs.get('ParticleTexture'):
            fn = saved_textures.get(attrs['ParticleTexture'].lower())
            if fn:
                attrs['ParticleTexture'] = fn[:-4]
        for ch in ptree.get('children', []):
            if ch.get('tag') == 'Draw':
                for dc in ch.get('children', []):
                    da = dc.get('attrs', {})
                    if da.get('DetailTexture'):
                        fn = saved_textures.get(da['DetailTexture'].lower())
                        if fn:
                            da['DetailTexture'] = fn[:-4]

    # Normalize laser & stream texture filenames
    for specs in lasers_out.values():
        for sp in specs:
            sp['maps'] = [saved_textures.get(m[:-4].lower(), m) for m in sp['maps']]
    for sp in streams_out.values():
        sp['maps'] = [saved_textures.get(m[:-4].lower(), m) for m in sp['maps']]

    # 5. Decode and save Drawable meshes
    for dlower, mname in sorted(drawable_rows.items()):
        r = selected[mname]
        refs = [by_id[tuple(k)]['name'] for k in r['references'] if tuple(k) in by_id]
        mesh = decode_w3d_mesh(mname, extracted_bin[mname], extracted_imp.get(mname, b''), refs)
        part = convert_mesh_to_part(mesh, ensure_texture)
        (DEST / 'drawables' / (dlower + '.json')).write_text(json.dumps(part, separators=(',', ':')), encoding='utf-8')
        # Also place directly in DEST root for ra3_gunship_impact.gd compatibility (media_folder + drawable + ".json")
        (DEST / (dlower + '.json')).write_text(json.dumps(part, separators=(',', ':')), encoding='utf-8')

    # 6. Decode and save 3D Projectile models
    proj_models_meta = {}
    for mn, mesh_names in sorted(proj_model_rows.items()):
        pieces = []
        for mname in mesh_names:
            r = selected[mname]
            refs = [by_id[tuple(k)]['name'] for k in r['references'] if tuple(k) in by_id]
            mesh = decode_w3d_mesh(mname, extracted_bin[mname], extracted_imp.get(mname, b''), refs)
            pieces.append(convert_mesh_to_part(mesh, ensure_texture))
        out_file = mn.lower() + '.json'
        (DEST / 'projectiles' / out_file).write_text(json.dumps(dict(id=mn, pieces=pieces), separators=(',', ':')), encoding='utf-8')
        proj_models_meta[mn] = dict(file='projectiles/' + out_file, piece_count=len(pieces))

    # 7. Write source.json & provenance cache
    out_doc = dict(
        effects=effects_out,
        particles=particles_out,
        damage=damage_out,
        lasers=lasers_out,
        streams=streams_out,
        projectiles=proj_specs,
        projectile_models=proj_models_meta,
        textures=sorted(set(saved_textures.values())),
    )
    (DEST / 'source.json').write_text(json.dumps(out_doc, separators=(',', ':')), encoding='utf-8')
    (CACHE_DIR / 'manifest_summary.json').write_text(json.dumps(dict(
        selected_count=len(selected),
        textures=len(saved_textures),
        drawables=sorted(drawable_rows.keys()),
        projectile_models=proj_models_meta,
        effects=len(effects_out),
        particles=len(particles_out),
    ), indent=2), encoding='utf-8')

    print('DONE! Wrote assets/ra3/soviet/weapon_fx/source.json')
    print(f'  Textures: {len(saved_textures)}')
    print(f'  Drawables: {len(drawable_rows)} -> {sorted(drawable_rows.keys())}')
    print(f'  3D Projectile Models: {len(proj_models_meta)} -> {sorted(proj_models_meta.keys())}')


if __name__ == '__main__':
    main()
