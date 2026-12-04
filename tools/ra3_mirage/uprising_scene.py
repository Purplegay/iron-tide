"""Read retail scene records without rebaking map geometry."""
from collections import Counter
import json, struct, argparse
from pathlib import Path
import import_uprising_map as maps
from extract_uprising import Big
from uprising_map_effects import read_text

ROOT = Path(__file__).resolve().parents[2] / 'iron_tide/assets/ra3/skirmish_3d'


def waves(version, data):
    if version != 4:
        raise ValueError(version)
    count, = struct.unpack_from('<I', data)
    pos, result = 4, []
    for _ in range(count):
        uid, = struct.unpack_from('<I', data, pos)
        name, pos = read_text(data, pos + 4)
        layer, pos = read_text(data, pos)
        speed, flags, n = struct.unpack_from('<fBI', data, pos)
        pos += 9
        points = list(struct.iter_unpack('<ff', data[pos:pos+n*8]))
        pos += n*8
        extra, = struct.unpack_from('<I', data, pos)
        effect, pos = read_text(data, pos+4)
        result.append(dict(id=uid, name=name, layer=layer, speed=speed, flags=flags,
                           points=points, extra=extra, effect=effect))
    if pos != len(data):
        raise ValueError(('wave trailing bytes', len(data)-pos))
    return result


def weather(strings, chunk):
    version, data = chunk
    if version != 1:
        raise ValueError(('WorldInfo',version))
    count, = struct.unpack_from('<H',data)
    pos, result = 2, 0
    for _ in range(count):
        field, = struct.unpack_from('<I',data,pos)
        kind = field & 255
        pos += 4
        if strings[field >> 8] == 'weather':
            if kind != 1:
                raise ValueError('weather field type')
            result, = struct.unpack_from('<I',data,pos)
        if kind in (3,4,5):
            size, = struct.unpack_from('<H',data,pos)
            pos += 2 + size * (2 if kind == 4 else 1)
        else:
            pos += {0:1,1:4,2:4}[kind]
    if pos != len(data) or result not in range(6):
        raise ValueError(('WorldInfo extent or weather',pos,len(data),result))
    return result


def scene(chunks):
    v, data = chunks['EnvironmentData']
    if v not in (5, 6):
        raise ValueError(v)
    fields, pos = [], 8
    for _ in range(4 if v == 6 else 3):
        value, pos = read_text(data, pos)
        fields.append(value)
    if pos != len(data):
        raise ValueError('environment extent')
    light = chunks['GlobalLighting'][1]
    if len(light) != 452:
        raise ValueError('lighting extent')
    version, water = chunks['GlobalWaterSettings']
    if version != 1:
        raise ValueError(('GlobalWaterSettings', version))
    enabled, height = struct.unpack('<If',water)
    return dict(global_water=dict(enabled=bool(enabled), height=height),
                waves=waves(*chunks['StandingWaveAreas']), environment=fields,
                environment_values=struct.unpack_from('<2f',data),
                fog=struct.unpack('<I5f', chunks['FogSettings'][1]),
                light_index=struct.unpack_from('<I',light)[0],
                lights=[struct.unpack_from('<9f',light,4+i*36) for i in range(12)],
                light_tail=light[436:].hex())


def objects(strings, chunks, templates):
    data = chunks['ObjectsList'][1]
    pos, result = 0, []
    while pos < len(data):
        key, version, size = struct.unpack_from('<IHI', data, pos)
        pos += 10
        obj = data[pos:pos+size]
        pos += size
        if strings[key] != 'Object':
            continue
        name, _ = read_text(obj, 20)
        if name in templates:
            x,y,z,angle,flags = struct.unpack_from('<4fI', obj)
            result.append(dict(name=name, x=x, y=y, z=z, angle=angle, flags=flags))
    if pos != len(data):
        raise ValueError('object extent')
    return result


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--write', action='store_true')
    parser.add_argument('--textures',action='store_true')
    args = parser.parse_args()
    archive = Big(maps.DEFAULT_GAME/'MapsMultiplayer.big')
    scenes = {}
    for path in sorted(ROOT.glob('ra3_*/map_meta.json')):
        meta = json.loads(path.read_text(encoding='utf8'))
        key = maps.resolve_map_key(archive, meta['source_map'])
        strings, chunks = maps.parse_ckmp(archive.read(key))
        if chunks['GlobalLighting'][0] != 11 or key.split(chr(92))[-1].lower() != meta['source_map'].lower()+'.map':
            raise ValueError(key)
        record = scene(chunks)
        record['weather'] = weather(strings, chunks['WorldInfo'])
        record['objects'] = objects(strings,chunks,set(meta.get('skipped_templates',[])) | {'FI_Building01','FI_Building02','Scorch','HotSpringsFX'})
        record['source_map'] = meta['source_map']
        scenes[path.parent.name] = record
        if record['objects']:
            print(path.parent.name, Counter(o['name'] for o in record['objects']),record['objects'][0])
    for field in ['weather','fog','light_index','environment','environment_values']:
        print(field, Counter(str(s[field]) for s in scenes.values()))
    print('wave effects', Counter(w['effect'] for s in scenes.values() for w in s['waves']))
    print('wave points',Counter(len(w['points']) for s in scenes.values() for w in s['waves']))
    target = ROOT/'_shared/scene.json'
    payload = json.dumps(scenes,ensure_ascii=False,indent=1)
    if args.write:
        target.write_text(payload,encoding='utf8')
    elif json.loads(payload) != json.loads(target.read_bytes()):
        raise ValueError('scene.json differs from retail data')
    if not args.textures:
        return
    pool = maps.StreamPool(maps.DEFAULT_GAME, archive, key.rsplit(chr(92),1)[0]+chr(92))
    raw = pool.get_bin(pool.rows_by_name['weather:weather'])
    rain, _, cloud, count, entries = struct.unpack_from('<5I',raw,4)
    size, velocity = struct.unpack_from('<II',raw,cloud)
    params = struct.unpack_from('<2f',raw,size) + struct.unpack_from('<2f',raw,velocity)
    lightning = [struct.unpack_from('<I',raw,entries+12*i)[0] for i in range(count)
                 if raw[entries+12*i+8]]
    if struct.pack('<4f',*params)!=struct.pack('<4f',660,660,-0.03,-0.02) or raw[rain+56] or lightning!=[2,3]:
        raise ValueError(('Weather:Weather changed',params,raw[rain+56],lightning))
    print('Weather:Weather',params,'rain',raw[rain+56],'lightning flags',lightning)
    for k,r in pool.rows_by_name.items():
        if any(x in k for x in ['shoreline','coastwaves','cm4_cloud','cm11_cloud','cm8b_cloud','cm8c_cloud','cm2_cloud','fxdepthlutmono','watermarshbump']):
            print(k,r['stream'],r['size'])
    if args.write:
        for name in ('FXCoastWaves01','FXDepthLutMono','CM2_cloud','CM4_cloud','CM8B_cloud','CM8C_cloud','CM11_cloud'):
            row = pool.rows_by_name['texture:'+name.lower()]
            im = maps.decode_dds_to_image(pool.get_bin(row))
            print(name, im.size, im.getextrema())
            im.save(ROOT/'_shared/ea_fx'/(name.lower()+'.png'))



if __name__ == '__main__':
    main()
