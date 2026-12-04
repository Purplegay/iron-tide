"""Trace the installed RA3/GDI object graph, texture leaves and documented exceptions."""
from pathlib import Path
from collections import defaultdict, deque
import argparse
import json
import re
import xml.etree.ElementTree as ET

from audit_native_rosters import ROOT, cnc, audit, Big
from extract_uprising import u

GAME = ROOT / 'iron_tide'
RA = ROOT / 'refs/ea-modding-support/Uprising/Xml'
FIELDS = cnc.EDGE_FIELDS | {'ParticleSys', 'PerParticleAttachedSystem', 'FireVeteranFX',
    'Projectile', 'Object', 'WeaponOverride', 'FXList', 'SpawnedObject', 'ObjectCreationList',
    'DeathWeapon', 'WeaponFireFX', 'TargetObjectFX', 'InitiateFX', 'GroundHitFX', 'WeaponTemplateName', 'SpecialPowerTemplateName'}
IMAGES = {'.png', '.webp', '.dds', '.jpg', '.tga'}


def relative(path):
    return path.relative_to(ROOT).as_posix()


def ra_index():
    index = defaultdict(list)
    errors = []
    for path in sorted(RA.rglob('*.xml')):
        if 'Maps' in path.relative_to(RA).parts:
            continue  # Campaign map overrides do not participate in global skirmish definitions.
        try:
            for item in ET.parse(path).getroot():
                if item.get('id'):
                    index[item.get('id').lower()].append((path, item))
        except ET.ParseError as exc:
            errors.append([relative(path), str(exc)])
    return index, errors


def skirmish_candidates(field, candidates):
    # IDs are scoped to the asset type. Campaign include layers are not global.
    types = {'Object': 'GameObject', 'ProjectileTemplate': 'GameObject',
             'DisplayUpgrade': 'UpgradeTemplate', 'TriggeredBy': 'UpgradeTemplate',
             'Weapon': 'WeaponTemplate', 'AttributeModifier': 'AttributeModifier'}
    typed = [(p,n) for p,n in candidates if field not in types or cnc.tag(n) == types[field]]
    base = [(p,n) for p,n in typed if not (p.stem.startswith('YurikoOverrides_')
            or 'CampaignOverrides' in p.parts or p.stem == 'CampaignOverrides')]
    return base


def walk(index, path, name):
    roots = [(p,n) for p,n in index[name.lower()] if p == path and cnc.tag(n) == 'GameObject']
    todo = deque(roots)
    visited, links, unknown = set(), set(), set()
    decisions = set()
    while todo:
        p, node = todo.popleft()
        key = (relative(p), cnc.tag(node), node.get('id'))
        if key in visited:
            continue
        visited.add(key)
        for el in node.iter():
            for field, ref in [*el.attrib.items(), (cnc.tag(el), (el.text or '').strip())]:
                if field not in FIELDS or not ref or ref.lower() in ('none', 'false', 'true'):
                    continue
                candidates = index.get(ref.rsplit(':', 1)[-1].lower(), [])
                if field == 'inheritFrom':
                    candidates = [(q,c) for q,c in candidates if cnc.tag(c) == cnc.tag(el)]
                if field in ('Particle','ParticleSys','PerParticleAttachedSystem','FXParticleSystemTemplate'):
                    candidates = cnc.particle_candidates([(q,c) for q,c in candidates if cnc.tag(c) == 'FXParticleSystemTemplate'])
                local = [(q,c) for q,c in candidates if q == p]
                choices = local or candidates
                if len(choices) > 1:
                    selected = skirmish_candidates(field, choices)
                    for q,c in choices:
                        decisions.add((key[2], field, ref, relative(q), cnc.tag(c), (q,c) in selected))
                    choices = selected
                if not choices:
                    unknown.add((key[2], field, ref))
                for q,c in choices:
                    links.add((key[2], field, c.get('id'), relative(q), len(choices)))
                    todo.append((q,c))
    return dict(nodes=sorted(visited), edges=sorted(links), candidates=sorted(decisions), external_or_unresolved=sorted(unknown))


def leaves(data, loc=''):
    if isinstance(data, dict):
        for key, val in data.items():
            if key not in ('vertices','normals','indices','weights','uv','tangents','frames_data'):
                yield from leaves(val, loc + '/' + key)
    elif isinstance(data, list):
        for i, val in enumerate(data):
            if isinstance(val, (dict,list,str)):
                yield from leaves(val, loc + '/' + str(i))
    elif isinstance(data, str) and data.lower().endswith(tuple(IMAGES)):
        yield loc, data


def scan_assets():
    roots = [GAME/'assets/ra3'/folder for folder in ('t1_soviet','soviet','expansion','mirage','yuriko','uprising_molotov','heroes','targeting')]
    roots.append(GAME/'assets/cnc4/gdi')
    files = [p for root in roots for p in root.rglob('*') if p.is_file()]
    images = {p for p in files if p.suffix.lower() in IMAGES}
    for root in (GAME/'assets/ra3/hero_vehicles', GAME/'assets/ra3/skirmish_3d/_shared', GAME/'assets/ra3/ui'):
        images.update(p for p in root.rglob('*') if p.suffix.lower() in IMAGES and p.is_file())
    images.update(p for p in (GAME/'assets/ra3').iterdir() if p.suffix.lower() in IMAGES)
    names = defaultdict(list)
    for p in sorted(images):
        names[p.name.lower()].append(relative(p))
    records, issues = [], []
    def resolve(path, slot, name):
        folder = path.parent
        if folder.name in ('drawables','projectiles') and folder.parent.name == 'weapon_fx':
            folder = folder.parent
        if path.name.startswith('FXYURIKOSHIELD'):
            folder = folder/'powers'
        target = GAME/name[6:] if name.startswith('res://') else folder/name
        if not target.is_file() and target.suffix.lower() == '.png':
            target = target.with_suffix('.webp')
        if target.is_file():
            records.append([relative(path),slot,name,relative(target)])
        else:
            issues.append([relative(path),slot,name,names.get(Path(name).name.lower(),[])])
    docs = sorted({p.with_suffix('') if p.suffix == '.bin' else p for p in files if p.name.endswith(('.json','.json.bin'))})
    for path in docs:
        if path.name.startswith('animations') or path.name == 'provenance.json':
            continue
        data = cnc.load(path)
        for slot,name in leaves(data):
            resolve(path,slot,name)
    return dict(texture_files=sorted(map(relative,images)), resolved=records, needs_review=issues)


def effect_dependencies():
    bank_dir = GAME/'assets/ra3/soviet/weapon_fx'
    bank = cnc.load(bank_dir/'source.json')
    errors, refs = [], []
    def check(source, kind, ref, ok):
        (refs if ok else errors).append([source,kind,ref])
    for name, stream in bank['streams'].items():
        for ref in stream['particles']:
            check(name, 'stream_particle', ref, ref in bank['particles'])
    for group, table in bank['damage'].items():
        for kind, row in table.items():
            for slot, name in row.items():
                if slot.endswith('FX') and name and name != 'FX_None':
                    check(group+'/'+kind,slot,name,name in bank['effects'])
    for name, entries in bank['effects'].items():
        stack = [entries]
        while stack:
            entry = stack.pop()
            stack.extend(entry.get('children', []))
            if entry['tag'] == 'ParticleSystem':
                p = entry['attrs']['Particle']
                check(name,'particle',p,p in bank['particles'])
    for name, data in bank['particles'].items():
        attrs = data['attrs']
        tex = attrs.get('ParticleTexture')
        if tex:
            leaf = GAME/'assets/ra3/FXLenzflareHDR01.dds' if tex.lower() == 'fxlenzflarehdr01' else bank_dir/(tex+'.png')
            check(name,'texture',relative(leaf),leaf.is_file())
        drawable = attrs.get('Drawable')
        if drawable:
            leaf = bank_dir/(drawable.lower()+'.json')
            check(name,'drawable',relative(leaf),leaf.is_file())
    for name, entry in bank['projectiles'].items():
        for slot, table in [('models', 'projectile_models'), ('particles', 'particles'), ('impacts', 'effects')]:
            for ref in entry[slot]:
                check(name, slot, ref, ref in bank[table])
        if 'ground_impact' in entry:
            ref = entry['ground_impact']
            check(name, 'ground_impact', ref, ref in bank['effects'])
    for name, entry in bank['projectile_models'].items():
        path = bank_dir/entry['file']
        check(name,'model',entry['file'],path.is_file() and len(cnc.load(path)['pieces']) == entry['piece_count'])
    # Generated GDScript dictionaries have one JSON record per line.
    profiles = GAME/'scripts/units/cnc4_attack_profiles.gd'
    records = {}
    for line in profiles.read_text(encoding='utf8').splitlines():
        if line.startswith('const '):
            table = records.setdefault(line.split()[1], {})
        elif line.strip().startswith('"'):
            table.update(json.loads('{'+line.strip().rstrip(',')+'}'))
    fx = GAME/'assets/cnc4/gdi/fx'
    for key in ('FX_SystemRestore', 'FX_GDISpecialPowerCast'):
        for ref in records['EFFECTS'][key]:
            check(key, 'particle', ref, ref in records['PARTICLES'])
    for name, row in records['PARTICLES'].items():
        tex = row['texture']
        check(name,'texture',tex,(fx/(tex+'.png')).is_file())
    for key, row in records['WEAPONS'].items():
        for beam in row['beams']:
            for tex in beam[:2]:
                if tex:
                    check(key,'beam',tex,(fx/(tex+'.png')).is_file())
        for slot in ('muzzle','veteran','trail','Vehicle','Infantry','FactionStructure'):
            for p in row[slot]:
                check(key,slot,p,p in records['PARTICLES'])
    return dict(resolved=refs, errors=errors)



def documentation(objects):
    regex = re.compile(r'特例|特殊处理|替代|回退|近似|例外|硬编码|兼容|fallback|override', re.I)
    rows = []
    paths = {ROOT/'README.md', GAME/'AGENTS.md'}
    for folder in (GAME/'docs', ROOT/'docs', ROOT/'tools'):
        paths.update(folder.rglob('*.md'))
    topic = re.compile(r'ra3|cnc4|C&C4|R3S_|C4GDI_|uprising|起义时刻|红警3|GDI', re.I)
    for path in sorted(paths):
        scoped = topic.search(str(path)) or 'native' in path.name.lower()
        for i,line in enumerate(path.read_text(encoding='utf-8-sig').splitlines(),1):
            if regex.search(line) and (scoped or topic.search(line) or any(k in line or v['object'] and v['object'] in line for k,v in objects.items())):
                rows.append([relative(path), i, [k for k,v in objects.items() if k in line or v['object'] and v['object'] in line or v['name'] and v['name'] in line], line.strip()])
    return rows


def retail_exceptions(unresolved, cnc_data):
    """Keep absent XML definitions visible, and verify their compiled owners independently."""
    meta = cnc.load(ROOT/'refs/ra3-t1-voices/extraction.json')
    evidence = []
    for game, folder in [('RA3', Path(meta['source'])/'Data'), ('CNC4', cnc_data)]:
        rows = {}
        for stream in ('static', 'global'):
            data = Big(folder/(stream.title()+'Stream.big')).read('data\\'+stream+'.manifest')
            count = u(data, 16)
            refs = 52 + count * 48
            names = refs + u(data, 36) + u(data, 40)
            for i in range(count):
                entry = u(data, 52+i*48, 12)
                start = names + entry[6]
                name = data[start:data.index(0, start)].decode('utf8')
                links = [tuple(u(data, refs+entry[4]+j*8, 2)) for j in range(entry[5])]
                rows[entry[0], entry[1]] = name, links
        index = {name.lower(): links for name,links in rows.values()}
        for source, field, ref in unresolved:
            if source.startswith('Soviet') != (game == 'RA3'):
                continue
            particle = field == 'PerParticleAttachedSystem'
            owner = ('FXParticleSystemTemplate:' if particle else 'GameObject:') + source
            expected = ('FXParticleSystemTemplate:' if particle else 'UpgradeTemplate:') + ref
            links = index.get(owner.lower())
            deps = sorted({rows[key][0] for key in links or [] if key in rows})
            names = sorted(n for n,_ in rows.values() if n.split(':')[-1].lower() == ref.lower())
            known = (source,field,ref) in {
                ('SovietAntiVehicleVehicleTech1','Upgrade','Leech_Cryo_Weapon'),
                ('SovietPowerPlant','TriggeredBy','Upgrade_PowerPlantTurbine'),
                ('SovietPowerPlantAdvanced','TriggeredBy','Upgrade_PowerPlantTurbine'),
                ('GDIAircraftO','TriggeredBy','Upgrade_GDIAircraftOPurge'),
            } or (particle and ref == 'FXDIRT' and source in {
                'GDIVehicleL_DamageChunks','GDIVehicleMed_DeathChunks','GDIVehicleN_DeathChunks'})
            verified = known and bool(links) and expected.lower() not in index and all(k in rows for k in links)
            if particle:
                verified = verified and deps == ['Texture:FX_Debris01']
            evidence.append(dict(game=game, source=owner, field=field, expected=expected,
                                 same_name=names, compiled_dependencies=deps, verified=verified))
    return evidence


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--runtime', type=Path, required=True)
    parser.add_argument('--report', type=Path, required=True)
    parser.add_argument('--cnc-data', type=Path, default=Path(
        'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data'))
    args = parser.parse_args()
    result = audit(args.runtime)
    objects = result['objects']
    result['assets'] = scan_assets()
    result['exceptions'] = documentation(objects)
    result['effects'] = effect_dependencies()
    result['problems'].extend(result['effects']['errors'])
    result['problems'].extend(result['assets']['needs_review'])
    linked = {r[-1] for r in result['assets']['resolved']}
    result['assets']['not_in_json'] = sorted(set(result['assets']['texture_files']) - linked)
    for ra in (False,True):
        index, errors = ra_index() if ra else cnc.inventory()
        result['ra_xml_parse_notes' if ra else 'gdi_xml_parse_notes'] = errors
        for uid,row in objects.items():
            if not row.get('xml') or ('Uprising/' in row['xml']) != ra:
                continue
            row['graph'] = walk(index, ROOT/row['xml'], row['object'])
            if not row['graph']['nodes']:
                result['problems'].append([uid,'missing graph root'])
        del index
    graphs = [row['graph'] for row in objects.values() if 'graph' in row]
    decisions = sorted({tuple(d) for g in graphs for d in g['candidates']})
    unresolved = sorted({tuple(d) for g in graphs for d in g['external_or_unresolved'] if d[1] != 'Sound'})
    ambiguous = sorted({tuple(d) for g in graphs for d in g['edges'] if d[-1] > 1})
    result['resolution'] = dict(candidates=decisions, ambiguous=ambiguous, unresolved=unresolved)
    evidence = retail_exceptions(unresolved, args.cnc_data)
    result['resolution']['retail'] = evidence
    result['problems'].extend([e['source'], e['expected']] for e in evidence if not e['verified'])
    result['problems'].extend(ambiguous)
    result['summary'] = dict(objects=len(objects), images=len(result['assets']['texture_files']),
        fx_links=len(result['effects']['resolved']), references=len(result['assets']['resolved']), review=len(result['assets']['needs_review']),
        documents=len({r[0] for r in result['exceptions']}), notes=len(result['exceptions']),
        edges=sum(len(r.get('graph',{}).get('edges',[])) for r in objects.values()))
    args.report.write_text(json.dumps(result, ensure_ascii=False, indent=1),encoding='utf8')
    print(result['summary'],result['problems'][:6],flush=True)
    return int(bool(result['problems'] or result['xml_errors']))


if __name__ == '__main__':
    raise SystemExit(main())
