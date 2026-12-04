"""Rebuild Uprising vegetation and ObjectsTerrain cliff bindings with DXT mip chains from Uprising WBData. Read-only unless --write."""
import argparse, gzip, hashlib, json, struct
from collections import defaultdict
from pathlib import Path
from uprising_scene import Big, ROOT, maps

SHARED = ROOT / '_shared'


def mesh(pool, row):
    b = pool.get_bin(row)
    sl, sp, _, _, cc, cp = maps.uint(b, 60, 6)
    fx = b[sp:sp+sl].rstrip(b'\0').decode().lower()
    if fx == 'objectsterrain.fx' and 'cliffwall' not in row['name'].lower():
        return
    if fx not in ('treesway.fx','objectsterrain.fx'):
        if fx == 'objectsgeneric.fx' and '_shrub' not in row['name'].lower():
            return
        if fx not in ('tree.fx','basicw3d.fx','defaultw3d.fx','objectsgeneric.fx'):
            return
        if not any(w in row['name'].lower() for w in ('_grass','_bush','_palm','_tree','_shrub')):
            return
    n, stride, start, ds, dp = maps.uint(b, maps.uint(b, 4), 5)
    fields = {k: (int(o,16),fmt) for k,o,fmt in
              (s.split(':') for s in b[dp:dp+ds].rstrip(b'\0').decode().split())}
    assert fields['c0'][1] == '4u8n' and fields['t0'][1] == '2f32'
    weights = bytes(b[start+i*stride+fields['c0'][0]+3] for i in range(n))
    uv = tuple(round(x,4) for i in range(n) for x in
               struct.unpack_from('<2f', b, start+i*stride+fields['t0'][0]))
    params = {}
    for p in struct.unpack_from(f'<{cc}I', b, cp):
        _, size, ptr = maps.uint(b, p, 3)
        key = b[ptr:ptr+size].rstrip(b'\0').decode()
        if key in ('DiffuseTexture','Texture_0'):
            tex = pool.ref_names(row)[maps.uint(b,p+12)-1].lower()
        elif key in ('NormalMap','SpecMap'):
            params[key] = pool.ref_names(row)[maps.uint(b,p+12)-1].lower().split(':')[1]
        elif key in ('SwayEnable','AlphaTestEnable','CullingEnable','BlendMode','DepthWriteEnable'):
            params[key] = b[p+12]
        elif key in ('AmbientColor','DiffuseColor','ColorAmbient','ColorDiffuse','ColorEmissive','Opacity','BumpScale','Amp1','Freq1','Phase1'):
            count, pos = maps.uint(b,p+12,2)
            params[key] = list(struct.unpack_from(f'<{count}f',b,pos))
    if fx == 'objectsterrain.fx':
        params.update(AmbientColor=[1.0]*3, AlphaTestEnable=1, CullingEnable=1, BumpScale=[0.75])
    elif fx not in ('treesway.fx','objectsgeneric.fx'):
        assert params.get('Opacity',[1])[0] == 1
        params['AmbientColor'] = params['ColorAmbient']
        params['DiffuseColor'] = params['ColorDiffuse']
    data = dict(shader=fx, cull=bool(params.get('CullingEnable',fx=='objectsgeneric.fx')),
                blend=params.get('BlendMode',0), depth_write=bool(params.get('DepthWriteEnable',1)),
                alpha_test=fx=='treesway.fx' or bool(params['AlphaTestEnable']),
                emissive=params.get('ColorEmissive',[0.0]*3)[:3],
                texture=tex.split(':')[1], weights=weights.hex(),
                ambient=params.get('AmbientColor',[0.4]*3)[:3],
                diffuse=params.get('DiffuseColor',[1.0]*3)[:3],
                sway=[params.get(k,[d])[0] for k,d in [('Amp1',1),('Freq1',10),('Phase1',1)]]
                if params.get('SwayEnable',False) else [0,0,0])
    if fx in ('objectsgeneric.fx','objectsterrain.fx'):
        # W3D b0 follows increasing U and g0 increasing V on these shrub meshes.
        tangents = []
        for i in range(n):
            normal, tangent, bitangent = [struct.unpack_from('<3f', b, start+i*stride+fields[k][0])
                                          for k in ('n0','b0','g0')]
            x,y,z = normal
            u,v,w = tangent
            cross = (y*w-z*v, z*u-x*w, x*v-y*u)
            sign = 1 if sum(a*b for a,b in zip(cross,bitangent)) >= 0 else -1
            tangents.extend((u,w,-v,sign))
        data['tangents'] = struct.pack(f'<{len(tangents)}f',*tangents).hex()
        data.update(normal=params['NormalMap'], spec=params['SpecMap'], bump=params['BumpScale'][0])
    if fx not in ('treesway.fx','objectsgeneric.fx'):
        rgba = [b[start+i*stride+fields['c0'][0]:start+i*stride+fields['c0'][0]+4] for i in range(n)]
        data['colors'] = b''.join(bytes((v[2],v[1],v[0],v[3])) for v in rgba).hex()
    return (data['texture'],uv), data


def extract():
    archive = Big(maps.DEFAULT_GAME/'MapsMultiplayer.big')
    key = maps.resolve_map_key(archive,'map_mp_2_rao1')
    pool = maps.StreamPool(maps.DEFAULT_GAME,archive,key.rsplit(chr(92),1)[0]+chr(92))
    by_uv = defaultdict(dict)
    for name,row in pool.rows_by_name.items():
        if name.startswith('w3dmesh:') and row['stream']=='wb' and row['size']:
            item = mesh(pool,row)
            if item:
                by_uv[item[0]][name.split(':')[1]] = item[1]
    bindings, textures = {}, {}
    used = set()
    for path in ROOT.glob('ra3_*/placements.json'):
        used.update(e['prop_id'] for e in json.loads(path.read_bytes()))
    for pid in sorted(used):
        path = SHARED/'props'/f'{pid}.json'
        if not path.exists() and not path.with_suffix('.json.bin').exists():
            continue
        raw = path.read_bytes() if path.exists() else gzip.decompress(path.with_suffix('.json.bin').read_bytes()[8:])
        for index, part in enumerate(json.loads(raw)['parts']):
            tex = Path(part['diffuse']).stem.lower()
            choices = by_uv.get((tex,tuple(part['uvs'])))
            if not choices:
                continue
            exact = [k for k in choices if k.split('.')[0] == pid]
            chosen = exact if exact else list(choices)
            if not exact and pid not in ('hv_tree01','hv_tree02','hv_tree03'):
                continue
            if len({repr(choices[k]) for k in chosen}) != 1:
                raise ValueError((pid,chosen))
            bindings[f'{pid}/{index}'] = dict(choices[chosen[0]], mesh=chosen[0])
            data = choices[chosen[0]]
            for key in ('texture','normal','spec'):
                if key not in data or data[key] in textures:
                    continue
                dds = pool.get_bin(pool.rows_by_name['texture:'+data[key]])[12:]
                assert dds[:4]==b'DDS ' and dds[84:88] in (b'DXT1',b'DXT3',b'DXT5')
                textures[data[key]] = dds
    return bindings, textures


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--write',action='store_true')
    args = parser.parse_args()
    bindings, textures = extract()
    payload = bytearray()
    index = {}
    for name,dds in sorted(textures.items()):
        height,width = struct.unpack_from('<II',dds,12)
        levels = struct.unpack_from('<I',dds,28)[0]
        assert levels == max(width,height).bit_length()
        block = 8 if dds[84:88]==b'DXT1' else 16
        size = sum(max(1,((width>>i)+3)//4)*max(1,((height>>i)+3)//4)*block for i in range(levels))
        assert size == len(dds)-128, (name,size,len(dds))
        index[name] = [width,height,len(payload),size,dds[84:88].decode()]
        payload.extend(dds[128:])
    catalog = json.dumps(dict(parts=bindings,textures=index),separators=(',',':')).encode()
    for name,data in [('tree_sway.json',catalog),('tree_sway.bin',payload)]:
        path = SHARED/name
        if args.write:
            path.write_bytes(data)
        if path.read_bytes()!=data:
            raise ValueError(name)
        print(name,len(data),hashlib.sha256(data).hexdigest())
    print('cliffs',sum(v['shader']=='objectsterrain.fx' for v in bindings.values()))
    print('parts',len(bindings),'textures',len(textures),'sway',sum(bool(v['sway'][0]) for v in bindings.values()))


if __name__ == '__main__':
    main()
