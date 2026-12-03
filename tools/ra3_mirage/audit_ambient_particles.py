"""Report SDK draw state bindings. A literal match is a lead, not proof of playback."""
from collections import Counter
from audit_soviet_roster import roster, ROOT, ET

def main():
    paths, records, _ = roster()
    scripts = '\n'.join(p.read_text(encoding='utf-8') for p in (ROOT/'iron_tide/scripts').rglob('*.gd'))
    counts = Counter()
    for uid, path in sorted(paths.items()):
        obj = ET.parse(path).find('.//{*}GameObject')
        kind = 'building' if 'ra3_angle' in records.get(uid, {}) else 'unit'
        counts[kind] += 1
        for draw in obj.findall('./{*}Draws/*'):
            for state in draw.iter():
                for p in state.findall('{*}ParticleSysBone'):
                    fx = p.get('FXParticleSystemTemplate','')
                    if not fx: continue
                    condition = state.get('ConditionsYes') or state.get('Conditions') or state.get('StateName') or ('base' if state.tag.endswith('ModelConditionState') else state.tag.split('}')[-1])
                    if state.get('ConditionsNo'): condition += ' excluding ' + state.get('ConditionsNo')
                    counts[kind + (' base' if condition == 'base' else ' conditional')] += 1
                    print(uid, records.get(uid,{}).get('name',''), draw.get('id'), condition, p.get('BoneName'), fx, 'literal' if fx in scripts else 'review', sep='|')
    print(dict(counts))

if __name__ == '__main__':
    main()
