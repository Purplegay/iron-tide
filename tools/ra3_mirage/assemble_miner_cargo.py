"""Attach the retail Soviet miner's independent Ore_Gold draw after T1 model export."""
import gzip
import shutil
import json
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
LAYER = ROOT / 'refs/ra3-t1-soviet/layers/ORE_GOLD_SKN'
MINER = ROOT / 'iron_tide/assets/ra3/t1_soviet/R3S_MINER'


def load(name):
    raw = (MINER / (name + '.json.bin')).read_bytes()
    assert raw[:4] == b'ITGZ'
    return json.loads(gzip.decompress(raw[8:]))


def save(name, doc):
    data = json.dumps(doc, separators=(',', ':'), ensure_ascii=False).encode()
    (MINER / (name + '.json.bin')).write_bytes(b'ITGZ' + struct.pack('<I', len(data)) + gzip.compress(data, mtime=0))


def assemble():
    body, clips = load('skin'), load('animations')
    ore = json.loads((LAYER / 'skin.json').read_text('utf8'))
    anim = json.loads((LAYER / 'animations.json').read_text('utf8'))
    body['bones'] = [b for b in body['bones'] if not b['name'].startswith(('ORE_CARGO_', 'ORE_ARMOR_'))]
    body['meshes'] = [m for m in body['meshes'] if m['name'] not in ('ORE_GOLD_SKN.CARGO', 'SUHARVESTER_ARMOR.ARMOR')]
    offset = len(body['bones'])
    for bone in ore['bones']:
        bone['name'] = 'ORE_CARGO_' + bone['name']
        if bone['parent'] >= 0:
            bone['parent'] += offset
        body['bones'].append(bone)
    part, = ore['meshes']
    part['name'] = 'ORE_GOLD_SKN.CARGO'
    part['bones'] = [i + offset for i in part['bones']]
    part['material'] = {key: '../R3S_REF/' + tex for key, tex in part['material'].items() if key in ('DiffuseTexture', 'NormalMap', 'SpecMap')}
    assert all((MINER / path).is_file() for path in part['material'].values())
    body['meshes'].append(part)
    for name in ('SHFILL', 'SHIDL', 'AHFILL'):
        clip = anim[name]
        for channel in clip['channels']:
            channel['bone'] += offset
        clips['ORE_' + name] = clip
    # Armor is a separate retail draw with its own skeleton and visibility tracks.
    import import_soviet as skin
    key = 'SUHARVESTER_ARMOR'
    stage = LAYER.parent / key
    skin.export_models(ROOT/'refs/ra3-t1-miner', LAYER.parent,
                       [(key, '', skin.SDK/'Soviet/Units/SovietMiner.xml', 'SUHARVESTER', key, key)],
                       ROOT/'refs/ra3-t1-soviet/converted/icons')
    armor = skin.read(stage/'skin.json')
    clip = skin.read(stage/'animations.json')['ARMOR']
    offset = len(body['bones'])
    for bone in armor['bones']:
        bone['name'] = 'ORE_ARMOR_' + bone['name']
        if bone['parent'] >= 0:
            bone['parent'] += offset
        body['bones'].append(bone)
    part, = armor['meshes']
    part['name'] = key + '.ARMOR'
    part['bones'] = [i + offset for i in part['bones']]
    for tex in part['material'].values():
        shutil.copyfile(stage/tex, MINER/tex)
    body['meshes'].append(part)
    for channel in clip['channels']:
        channel['bone'] += offset
    clips['ARMOR'] = clip
    save('skin', body)
    save('animations', clips)


if __name__ == '__main__':
    assemble()
