"""Offline follow-up to audit_indirect_map_calls.py. Does not open a game process."""
import argparse, csv, hashlib, json, struct
from collections import Counter
from pathlib import Path
from audit_scene_consumers import capstone, pefile, DEFAULT_GAME
from audit_laser_cpu import SOURCE_SHA
from uprising_scene import maps, Big, ROOT, weather


def resources():
    archive = Big(DEFAULT_GAME / 'MapsMultiplayer.big')
    scenes = json.loads((ROOT / '_shared/scene.json').read_bytes())
    observed = {}
    for path in sorted(ROOT.glob('ra3_*/map_meta.json')):
        key = maps.resolve_map_key(archive, json.loads(path.read_bytes())['source_map'])
        strings, chunks = maps.parse_ckmp(archive.read(key))
        name = path.parent.name
        observed[name] = weather(strings, chunks['WorldInfo'])
        if observed[name] != scenes[name]['weather']:
            raise ValueError(name)
    if len(observed) != 50:
        raise ValueError(len(observed))
    key = maps.resolve_map_key(archive, 'map_mp_2_rao1')
    pool = maps.StreamPool(DEFAULT_GAME, archive, key.rsplit(chr(92), 1)[0]+chr(92))
    raw = pool.get_bin(pool.rows_by_name['weather:weather'])
    rain, _, cloud, count, entries = struct.unpack_from('<5I', raw, 4)
    rows = [struct.unpack_from('<III', raw, entries+12*i) for i in range(count)]
    environment = pool.get_bin(pool.rows_by_name['environment:environment'])
    # Environment starts with its own 4-byte header. Offsets in 5fc32e are CloudEffect-relative.
    chance, freq = struct.unpack_from('<ff', environment, 4 + 0x30)
    if struct.pack('<f',freq) != struct.pack('<f',0.1):
        raise ValueError(('CloudEffect layout', environment[:72].hex()))
    if sorted(rows) != [(1,0,0),(2,0,1),(3,0,1),(4,0,0)] or chance or raw[rain+56]:
        raise ValueError(('Review weather audio and lightning gates', rows, chance, freq, rain, cloud, struct.unpack_from('<I',raw,rain+56)))
    env = pool.get_bin(pool.rows_by_name['texture:evdefault'])[12:]
    if env != (ROOT.parent/'EVDefault.dds').read_bytes():
        raise ValueError('EVDefault mismatch')
    return dict(maps=observed, weather_counts=dict(Counter(observed.values())), weather_rows=rows,
                lightning_chance=chance, frequency=freq, environment_dds=hashlib.sha256(env).hexdigest())


STREAM = {0x4d009e:'header',0x4d00bb:'close',0x4d02c5:'close',0x4181bc:'check',
          0x4181cf:'reset flag',0x4181df:'stream state',0x4181ec:'stream setup',
          0x4cf807:'read',0x4cf836:'read via preadjusted +16',0x4cf896:'kind 2 uses +44, others +40',
          0x4cf8d0:'close dependency',0x4cf945:'close tail',0x4cfc21:'queue read',0x4cfc6d:'collect read'}
GATES = {0xb8475c:'zero at b8472f, skip b8473a',0xb81933:'edi cleared b818f5, skip b8190f',
         0xb84806:'field +10 cleared b84761, checked b847e4 before assignment',
         0x9fb09d:'allocator callback +4ac null at snapshot, guard 9fb032',
         0x9fa69d:'callback list d19f70 empty at snapshot, guard 9fa692'}

def classify(r):
    site, kind = int(r['site'],16), r['status']
    slots = [r.get('slot')]
    if site in STREAM:
        if site == 0x4cf836: slots = [16]
        if site == 0x4cf896: slots = [44,40]
        return 'provider_candidate',0xbf8ea0,slots,'4aac22 constructor, cf1530 off at snapshot; '+STREAM[site]
    if site in GATES:
        return 'guard',0,[],GATES[site]
    if site == 0x5a6ef4:
        return 'listener',0,[],'484d73 supplies 6ded40; cf15f8 empty at snapshot; forwards listener +8'
    if site in (0x4ac255,0x4aba69,0x4abbcc):
        return 'observed_table',0xbfc57c,slots,'cf1528 type 21e727da only; texture handler'
    if kind == 'weather_audio_slot':
        return 'observed_table',0xc00878,slots,'cfa290; '+('stop old handle' if site==0x506b18 else 'start requires nonzero weather sound')
    if kind == 'texture_release_slot':
        return 'constructor_candidate',0xcb54c0,[0],('balanced temporary reference' if site==0x4eeb67 else 'last reference')+'; b80f26 fallback only, cached subtype unknown'
    if kind == 'optional_string_writer':
        return 'guard',0,[],'4d19c3..4d19ca map reader supplies null writers'
    if kind == 'audio_release_slot':
        return 'guard',0,[],'506b28 weather sound absent on 50 maps; no new event to release'
    raise ValueError(r)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--input',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    args = parser.parse_args()
    data = json.loads(args.input.read_bytes())
    sku = DEFAULT_GAME.parent/'RA3EP1_english_1.1.SkuDef'
    exe = next(sku.parent/l.split(None,1)[1] for l in sku.read_text(encoding='utf-8-sig').splitlines() if l.startswith('set-exe '))
    raw = exe.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=SOURCE_SHA or data['image']!=SOURCE_SHA:
        raise ValueError('Unexpected retail image')
    pe = pefile.PE(data=raw,fast_load=True)
    base = pe.OPTIONAL_HEADER.ImageBase
    decoder = capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_32)
    records = []
    for r in data['rows']:
        if r['targets']: continue
        site = int(r['site'],16)
        ins = next(decoder.disasm(pe.get_data(site-base,15),site,count=1))
        if ins.mnemonic+' '+ins.op_str != r['instruction']:
            raise ValueError(r)
        evidence,table,slots,reason = classify(r)
        targets = [hex(pe.get_dword_at_rva(table-base+s)) for s in slots]
        if evidence == 'listener': targets = ['0x6ded40']
        records.append(dict(site=r['site'], method=r['method'], instruction=r['instruction'],
                            path=' / '.join(r['path']), receiver=r.get('receiver'), evidence=evidence,
                            table=hex(table) if table else '', offsets=str(slots), targets=' '.join(targets), reason=reason))
    if len(records)!=48 or len(set(r['site'] for r in records))!=48:
        raise ValueError('Unmatched call sites')
    report = dict(image=SOURCE_SHA, counts=dict(Counter(r['evidence'] for r in records)),
                  resources=resources(), rows=records)
    args.out.parent.mkdir(parents=True,exist_ok=True)
    args.out.write_text(json.dumps(report,indent=2),encoding='utf8')
    with args.out.with_suffix('.csv').open('w',newline='',encoding='utf-8-sig') as f:
        writer = csv.DictWriter(f,fieldnames=records[0])
        writer.writeheader()
        writer.writerows(records)
    print(report['counts'],report['resources']['weather_counts'])


if __name__ == '__main__':
    main()
