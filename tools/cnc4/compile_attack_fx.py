"""Compile EA GDI attack visuals independently of gameplay weapon and hit rules."""
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
XML = ROOT / 'refs/ea-modding-support/Tiberian Twilight/Xml'
GAME = ROOT / 'iron_tide'
ALIASES = dict(GDIZoneTrooperCannon='GDIInfantryRCannon', GDIHunterCannon='GDIVehicleVPrimary',
               GDIOrcaRockets='GDIAircraftARocketWeapon', GDIGuardianCannon='GDIStructureCWeapon',
               GDIMissileTurret='GDIStructureDRocketPacks')
def tag(e):
    return e.tag.split('}')[-1]

def load(path):
    return ET.parse(path).getroot()

def first(e, name):
    return next((i for i in e.iter() if tag(i) == name), None)

def mean(e, default=0):
    if e is None or 'Low' not in e.attrib:
        return default
    return (float(e.get('Low')) + float(e.get('High', e.get('Low')))) / 2

ARENA = {e.get('id'):e for e in load(XML/'FXParticleSystems/ZZZArenaFXParticleSystem.xml')}

def particle(key):
    file = XML / 'FXParticleSystems' / (key + '.xml')
    e = first(load(file), 'FXParticleSystemTemplate') if file.exists() else ARENA.get(key)
    if e is None or not e.get('ParticleTexture'):
        return None
    gpu = first(e, 'Gpu')
    if gpu is None:
        gpu = ET.Element('Default')
    colors, alphas = [], []
    for i in e.iter():
        age = round(float(i.get('RelativeAge', 0))/100, 4)
        if tag(i) == 'Color' and len(i) and (not colors or age > colors[-1][0]):
            colors.append([age] + [float(i[0].get(k)) for k in 'rgb'])
        if tag(i) == 'Alpha' and (not alphas or age > alphas[-1][0]):
            alphas.append([age, mean(i, 1)])
    if not colors:
        colors = [[0, 1, 1, 1]]
    if not alphas or alphas[0][0] > 0:
        alphas.insert(0, [0, 1])
    size = first(e, 'StartSize')
    return dict(texture=e.get('ParticleTexture'), life=mean(first(e, 'Lifetime'), 4),
                size=mean(first(size, 'x') if size is not None else None, mean(first(e, 'Size'), 8)),
                growth=mean(first(e, 'SizeRate')), damping=mean(first(e, 'SizeRateDamping'), 1),
                cols=int(gpu.get('FramesPerRow', 1)), frames=int(gpu.get('TotalFrames', 1)),
                shader=gpu.get('Shader', '').lower(), colors=colors, alphas=alphas,
                burst=mean(first(e, 'BurstCount'), 1), boost=mean(first(e, 'ColorScale'), 1))

def chain(index, key):
    while key in index:
        obj = index[key]
        yield obj
        key = obj.get('inheritFrom')

def compile_fx():
    weapons, objects, lasers, lists = {}, {}, {}, {}
    for path in [XML/'GlobalData/Weapon.xml', *sorted((XML/'GDI').rglob('*.xml'))]:
        doc = load(path)
        defines = {i.get('name'):i.get('value') for i in doc.iter() if tag(i)=='Define'}
        for i in doc.iter():
            if tag(i)=='LaserDraw' and i.get('LaserWidth','').startswith('=$'):
                i.set('LaserWidth',defines[i.get('LaserWidth')[2:]])
        for e in doc:
            if tag(e) == 'GameObject':
                objects[e.get('id')] = e
            if tag(e) == 'WeaponTemplate':
                weapons[e.get('id')] = e
                lasers[e.get('id')] = [i for i in doc.iter() if tag(i) == 'LaserDraw']
    for path in sorted((XML/'GlobalData').glob('FXList*.xml')):
        for e in load(path):
            if tag(e) == 'FXList':
                lists[e.get('id')] = [i.get('Particle') for i in e.iter() if i.get('Particle')]
    damage = {e.get('id'):{g.get('Type'):g.get('MajorFX') for g in e if tag(g)=='FXGroup'}
              for e in load(XML/'GlobalData/DamageFX.xml')}
    profiles, particles = {}, {}
    data = json.loads((GAME/'data/cnc4_gdi.json').read_text('utf8'))
    runtime = json.loads((GAME/'data/cnc4_commander.json').read_text('utf8'))['units']
    for u in data['units'] + data['buildings']:
        for w in (u.get('weapon'), u.get('cnc4_secondary_weapon'), u.get('cnc4_machine_gun'), u.get('weapon', {}).get('cnc4_paired_weapon')):
            if not w or w['cnc4_fx'] == 'repair_beam':
                continue
            key = ALIASES.get(w['name'], w['name'])
            if w is u.get('weapon'):
                key = runtime.get(u['id'], {}).get('weapons', {}).get('primary', {}).get('name', key)
            assert key in weapons, key
            parents = list(chain(weapons, key))
            def attr(name):
                return next((i.get(name) for i in parents if i.get(name)), '')
            proj = next((i.get('ProjectileTemplate') for obj in parents for i in obj.iter() if i.get('ProjectileTemplate')), '')
            props = list(chain(objects, proj))
            model = next((i.get('Name') for obj in props for i in obj.iter() if tag(i)=='Model' and i.get('Name')), '')
            trails = [i.get('FXParticleSystemTemplate') for obj in props[:1] for i in obj.iter() if i.get('FXParticleSystemTemplate')]
            fx = attr('FireFX')
            strong = attr('FireStrongCounterFX')
            beams = []
            for laser in lasers[key]:
                textures = [i.text.strip() for i in laser.iter() if tag(i)=='Value' and i.text and i.text.strip().startswith('FX')]
                if len(textures)>=2 and 'veteran' not in textures[0].lower() and not any(b[0]==textures[0] for b in beams):
                    beams.append([*textures[:2],float(laser.get('LaserWidth', 10))])
            if model or w['cnc4_fx']=='mg_gun':
                beams = []
            else:
                beams = [b for b in beams if b[0] in ('FXGDILaser','FXGDILaser_Secondary')]
            profile = dict(id=u['id'], source=key, scale=u['cnc4_scale'], model=model, projectile=proj,
                           fire=fx, strong=strong, muzzle=lists.get(fx, []), veteran=lists.get(strong, []),
                           trail=trails, beams=beams, category=w['cnc4_fx'])
            if proj:
                profile['targetable_missile'] = any(
                    obj.get('inheritFrom','').lower() == 'basetargetableprojectile'
                    or 'TARGETABLE_MISSILE' in obj.get('KindOf','').split() for obj in props)
            warhead = next((i.get('WarheadTemplate') for obj in parents for i in obj.iter() if i.get('WarheadTemplate')), '')
            damage_type = next((i.get('DamageFXType') for obj in [*chain(weapons,warhead), *parents] for i in obj.iter() if i.get('DamageFXType')), '')
            profile['damage_type'] = damage_type
            for target in ('Vehicle','Infantry','FactionStructure'):
                impact = damage[target+'DamageFX'].get(damage_type) or damage['NormalDamageFX'].get(damage_type)
                if not impact:
                    # Adapt missing vehicle/infantry groups with the corresponding GDI FXList.
                    if w['cnc4_fx']=='mg_gun':
                        impact = 'FX_BulletHitLargeGDI' if 'Heavy' in fx else 'FX_BulletHitGDI'
                    elif beams:
                        impact = damage['VehicleDamageFX'].get('GDI_LASER')
                    elif model=='FXSonicProjectile':
                        impact = 'FX_GDISonicBlast_Large_Hit' if w['cnc4_fx']=='sonic_heavy' else 'FX_GDISonicBlast_Medium_Hit'
                    elif model in ('FXGDIArtilleryProjectile','GDIRocketMedium'):
                        impact = 'FX_GDIArtilleryHit'
                profile[target] = lists.get(impact, [])
            for group in ('muzzle','veteran','trail','Vehicle','Infantry','FactionStructure'):
                for name in profile[group]:
                    if name not in particles:
                        particles[name] = particle(name)
                profile[group] = [name for name in profile[group] if particles[name]]
            profiles[u['id']+'/'+key] = profile
            print(u['id'],key,model,fx,len(profile['muzzle']),len(profile['veteran']),len(profile['trail']),beams)
    assert len(profiles)==53
    # Repair beams and the switchable Sandstorm muzzle share the native particle renderer.
    storm = weapons[runtime['C4GDI_SANDSTORM']['weapons']['storm']['name']]
    storm_names = lists[storm.get('FireFX')]
    for name in ['HealingBeamFireFlash', 'HealingBeamFireSmoke', 'HealingBeamHit', *storm_names, *lists['FX_SystemRestore'], *lists['FX_GDISpecialPowerCast']]:
        particles[name] = particle(name)
        assert particles[name], name
    base = runtime['C4GDI_SANDSTORM']['weapons']['primary']['name']
    profiles['C4GDI_SANDSTORM/'+base]['storm_muzzle'] = storm_names
    particles = {k:v for k,v in particles.items() if v}
    missing = sorted({v['texture'] for v in particles.values() if not (GAME/'assets/cnc4/gdi/fx'/(v['texture']+'.png')).exists()})
    print('Missing textures:', missing)
    output = GAME/'scripts/units/cnc4_attack_profiles.gd'
    with output.open('w',encoding='utf8') as out:
        out.write('# Generated by tools/cnc4/compile_attack_fx.py from EA XML.\nextends RefCounted\n')
        for name,table in [('WEAPONS',profiles),('PARTICLES',particles),('EFFECTS',{k: lists[k] for k in ('FX_SystemRestore','FX_GDISpecialPowerCast')})]:
            out.write('\nconst '+name+' := {\n')
            for k,v in sorted(table.items()):
                out.write('\t'+json.dumps(k)+': '+json.dumps(v)+',\n')
            out.write('}\n')

if __name__ == '__main__':
    compile_fx()
