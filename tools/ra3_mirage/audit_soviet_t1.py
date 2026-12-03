"""Compare the playable Soviet T1 catalog to local RA3 SDK XML and exported clips."""
import gzip, json
import xml.etree.ElementTree as ET
import import_soviet_t1 as t


def check(obj, building):
    key = obj['id']
    name = obj['ra3_source']
    directory = 'Structures' if building else 'Units'
    tree = ET.parse(t.skin.SDK / 'Soviet' / directory / (name + '.xml'))
    root = tree.find('.//{*}GameObject')
    assert root.get('id') == name, key
    defines = {n.get('name'): n.get('value') for n in tree.findall('.//{*}Define')}
    duration = root.get('BuildTime')
    folder = t.OUT/key
    binary = folder/'animations.json.bin'
    clips = json.loads(gzip.decompress(binary.read_bytes()[8:])) if binary.exists() else t.skin.read(folder/'animations.json')
    if building:
        duration = next(n.get('UnpackTime') for n in root.iter() if n.get('UnpackTime'))
        assert float(root.get('PlacementViewAngle','0d').rstrip('d')) == obj['ra3_angle'], key
        assert 'BLD' in clips or any(k.endswith(('_TRANS', '_UNPACK')) for k in clips), key
        details = ', '.join(k for k in clips if 'BLD' in k or 'SCAFFOLD' in k or k.endswith(('_TRANS','_UNPACK')))
        source = str(obj['ra3_angle'])+'°'
    else:
        locs = sorted(root.findall('.//{*}LocomotorSet'),key=lambda n:'Water' in n.get('Locomotor',''))
        values = [float(n.get('Speed')) for n in locs]
        if len(values)>1:
            assert [v*1.5 for v in values] == obj['ra3_speeds'] and obj['movement_zone']=='Amphibious',key
        source = '/'.join('%g'%v for v in values)
        powers = sorted({n.get('SpecialPowerTemplate') for n in root.iter() if n.get('SpecialPowerTemplate')})
        details = ', '.join(powers) or '对象行为或继承'
    seconds = float(defines.get(duration.removeprefix('=$'),duration).rstrip('s'))
    assert seconds == obj['build_time'], (key,seconds)
    return f"| {obj['name']} | {name} | {seconds:g} | {source} | {details} |"


if __name__ == '__main__':
    pack = t.skin.read(t.DATA/'ra3_soviet_t1.json')
    for group in ['units','buildings']:
        assert len(pack[group]) == 11
        print('| 对象 | SDK XML | 秒 | '+('陆速/水速' if group=='units' else '原始朝向')+' | '+('直接引用的技能模板' if group=='units' else '导入的施工片段')+' |')
        print('|---|---|---:|---|---|')
        for row in pack[group]:
            print(check(row,group=='buildings'))
        print()

