"""Check RA3 unit draw bindings against the imported rig and script references."""
from collections import Counter
from audit_soviet_roster import asset, roster, ROOT, ET


from import_soviet import poid


def secondary(uid, draw, bone, bones):
    parent = draw.get('AttachToBoneInAnotherModule','').upper()
    if bone == 'INVISBONE01' and parent and parent in bones:
        return 'attached:' + parent
    if uid == 'R3S_ENG' and bone == 'FX01' and 'BOAT_FX01' in bones:
        return 'boat alias'
    if uid == 'R3S_BEAR' and bone == 'HIPS' and 'BONE_' + poid('Pelvis').upper() in bones:
        return 'Pelvis alias'
    banks = {'R3APOC':'ra3-soviet/retail', 'R3MIRAGE':'ra3-mirage/uprising',
             'R3S_HAMMER':'ra3-soviet-tech', 'R3S_MCV':'ra3-t1-soviet', 'R3S_DRONE':'ra3-t1-soviet'}
    if uid in banks:
        for model in draw.findall('.//{*}Model'):
            name = model.get('Name','').upper()
            if not name.endswith('_FX'):
                continue
            path = ROOT/'refs'/banks[uid]/'converted/hierarchies'/('W3DHierarchy_'+name+'.json')
            if path.exists() and any(b['name_hash'].lower() == poid(bone) for b in asset(path)['bones']):
                return 'secondary:' + name
    return 'check secondary rig'


def category(state):
    for label, keys in [
        ('damage', ('DAMAGED', 'DYING')),
        ('attack', ('ATTACK', 'FIRING', 'USING_WEAPON', 'ENGAGED')),
        ('water', ('WATER', 'TOLAND')),
        ('movement', ('MOVING', 'ACCELERATE')),
        ('idle', ('IDLE', 'SELECTED')),
    ]:
        if any(k in state.upper() for k in keys):
            return label
    return 'other'


def main():
    paths, records, _ = roster()
    scripts = {p.name: p.read_text(encoding='utf-8') for p in (ROOT/'iron_tide/scripts').rglob('*.gd')}
    counts, pivots = Counter(), Counter()
    units = 0
    for uid, path in sorted(paths.items()):
        row = records.get(uid, {})
        if 'ra3_angle' in row:
            continue
        units += 1
        folder = row.get('cnc4_model', '').removeprefix('res://')
        if uid in ('R3APOC','R3REAPER','R3TESLA'):
            folder = 'assets/ra3/soviet/' + uid
        elif uid in ('R3FUTURE','R3HARBINGER'):
            folder = 'assets/ra3/expansion/' + uid[2:].lower()
        elif uid == 'R3MIRAGE':
            folder = 'assets/ra3/mirage/native'
        bones = set()
        if folder:
            skin = asset(ROOT/'iron_tide'/folder/'skin.json')
            bones = {b['name'].upper() for b in skin['bones']}
        obj = ET.parse(path).find('.//{*}GameObject')
        for draw in obj.findall('./{*}Draws/*'):
            for state in draw.iter():
                cond = state.get('ConditionsYes') or state.get('Conditions') or state.get('StateName')
                if not cond and state.tag.endswith('ModelConditionState') and not state.get('ConditionsNo'):
                    continue
                cond = cond or state.tag.split('}')[-1]
                if state.get('ConditionsNo'):
                    cond += ' excluding ' + state.get('ConditionsNo')
                for p in state.findall('{*}ParticleSysBone'):
                    fx = p.get('FXParticleSystemTemplate')
                    if not fx:
                        continue
                    bone = p.get('BoneName','NONE').upper()
                    status = 'root' if bone == 'NONE' else 'rig' if bone in bones else 'other rig' if not bones else 'check secondary rig'
                    if uid == 'R3S_MIG' and bone in ('FX_BONE1','FX_BONE2'):
                        status = 'FX_MigBones'
                    if status == 'check secondary rig':
                        status = secondary(uid, draw, bone, bones)
                    group = category(cond)
                    counts[group] += 1
                    pivots[status] += 1
                    refs = sorted(name for name, text in scripts.items() if fx in text)
                    print(uid, row.get('name',''), group, draw.get('id'), cond, bone, status, fx, ','.join(refs) or '-', sep='|')
    print('units', units, 'bindings', sum(counts.values()), dict(counts), dict(pivots))


if __name__ == '__main__':
    main()
