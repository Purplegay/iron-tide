"""Compare existing v0.38 models to the SDK and Uprising XML. No source writes."""
from import_soviet_tech import ROOT, ROWS, source, skin, DATA, OUT, obj, weapon
from audit_unit_contracts import UNITS, XML
from pathlib import Path
import gzip, json, re, xml.etree.ElementTree as ET

def asset(path):
    binary=Path(str(path)+'.bin')
    if binary.exists():
        raw=binary.read_bytes()
        assert raw[:4]==b'ITGZ'
        return json.loads(gzip.decompress(raw[8:]))
    return skin.read(path)

def roster():
    paths={i:p for i,_,p,*_ in skin.UNITS}
    paths.update({k:XML/v for k,v in UNITS.items()})
    tech={source(r)[0]:r for r in ROWS}
    records={}
    for f in ['ra3_soviet_t1','ra3_soviet_tech','ra3_t1_support','ra3_soviet','ra3_expansion','ra3_mirage']:
        data=skin.read(DATA/(f+'.json'))
        for key in ['buildings','units']:
            for row in data.get(key,[]):
                uid=row['id']
                records[uid]=row
                if uid in paths:continue
                paths[uid]=source(tech[uid])[2] if uid in tech else skin.SDK/'Soviet'/('Structures' if key=='buildings' else 'Units')/(row['ra3_source']+'.xml')
    return paths, records, tech

def main():
    paths, records, tech = roster()
    defs=set()
    for name in ['ra3_soviet_tech','ra3_soviet_t1']:
        text=(ROOT/'iron_tide/scripts/units'/(name+'.gd')).read_text(encoding='utf8')
        defs.update(re.findall(r'"(R3S_\w+)":\[',text.split('const DEFINITIONS')[1].split('}')[0]))
    assert len(paths)==47
    abilities=0
    for uid,p in sorted(paths.items()):
        root=ET.parse(p).find('.//{*}GameObject')
        row=records.get(uid,{})
        assert root is not None and root.get('id')==row.get('ra3_source',p.stem),(uid,p)
        if uid in tech:
            slot=weapon(tech[uid],root)
            if slot:
                for k in ['name','damage','range','min_range']:
                    assert row['weapon'][k]==slot[k],(uid,k,row['weapon'][k],slot[k])
        if 'ra3_angle' in row:
            assert float(root.get('PlacementViewAngle','0d').rstrip('d'))==row['ra3_angle'],uid
            clips=asset(OUT/uid/'animations.json')
            assert any(k=='BLD' or k.endswith(('_TRANS','_UNPACK')) for k in clips),(uid,list(clips))
            assert asset(OUT/'collapse'/(uid+'.json'))['pieces']
        elif uid.startswith('R3S_'):
            assert uid in defs,uid
            abilities+=1
        powers=sorted({n.get('SpecialPowerTemplate') for n in root.iter() if n.get('SpecialPowerTemplate')})
        print(uid,root.get('id'),','.join(powers) or 'behavior/inherited',len(row.get('voice',{})))
    print('XML',len(paths),'Soviet skill definitions',abilities)
if __name__=='__main__':main()
