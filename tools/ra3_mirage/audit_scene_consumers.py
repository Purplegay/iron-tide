"""Cross-reference the existing retail loading audit and the Godot scene records."""
import argparse
from collections import Counter, defaultdict
import hashlib
import json
from pathlib import Path
import sys
from uprising_scene import ROOT
from import_uprising_map import DEFAULT_GAME

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'refs/ra3-mirage/code-audit/python'))
import capstone
import pefile


def classify(engine, image):
    raw = image.read_bytes()
    if hashlib.sha256(raw).hexdigest() != engine['sha256']:
        raise ValueError('Retail image differs from loading audit')
    pe = pefile.PE(data=raw,fast_load=True)
    pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_IMPORT']])
    imports = {sym.address:lib.dll.decode()+'.'+(sym.name or b'ordinal').decode()
               for lib in pe.DIRECTORY_ENTRY_IMPORT for sym in lib.imports}
    code = capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_32)
    code.detail = True
    owners = defaultdict(set)
    methods = engine['methods']
    for label, registrations in engine['registration'].items():
        for reg in registrations:
            entry = reg.get('virtual_reader',reg['callback'])
            if entry == '0x574ae0':
                continue  # shared dispatcher is not evidence of a specific consumer
            stack = [entry]
            while stack:
                key = stack.pop()
                if label in owners[key]:
                    continue
                owners[key].add(label)
                stack.extend(methods[key]['direct_calls'])
    tally = Counter()
    for key, method in methods.items():
        method['reachable_from'] = sorted(owners[key])
        evidence = {}
        for site in method['indirect_sites']:
            address = int(site,16)
            data = pe.get_data(address-pe.OPTIONAL_HEADER.ImageBase,15)
            ins = next(code.disasm(data,address,count=1))
            arg = ins.operands[0]
            kind = 'register'
            binding = None
            if arg.type == capstone.x86.X86_OP_MEM:
                kind = 'memory'
                if not arg.mem.base and not arg.mem.index:
                    binding = imports.get(arg.mem.disp)
                    if binding:
                        kind = 'import'
                elif arg.mem.index:
                    kind = 'indexed'
            evidence[site] = dict(kind=kind,operation=ins.mnemonic,operand=ins.op_str,binding=binding)
            tally[kind] += 1
        method['indirect_evidence'] = evidence
    return dict(sites=tally,methods=len(methods),edges=sum(len(m['direct_calls']) for m in methods.values()),
                shared=sum(len(owners[k])>1 for k in methods),unattributed=sum(not owners[k] for k in methods))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--audit',type=Path,required=True)
    parser.add_argument('--out',type=Path,required=True)
    args = parser.parse_args()
    audit = json.loads(args.audit.read_bytes())
    sku = DEFAULT_GAME.parent/audit['sku']
    exe = next(DEFAULT_GAME.parent/l.split(None,1)[1] for l in sku.read_text(encoding='utf-8-sig').splitlines() if l.startswith('set-exe '))
    engine = audit['engine']
    summary = classify(engine,exe)
    print(summary)
    scenes = json.loads((ROOT/'_shared/scene.json').read_bytes())
    maps = []
    for name, scene in scenes.items():
        meta = json.loads((ROOT/name/'map_meta.json').read_bytes())
        src = scene['source_map']
        matches = [v for k,v in audit['maps'].items() if k.split(chr(92))[-1] == src+'.map']
        if len(matches)!=1 or meta['source_map'] != src:
            raise ValueError(name)
        retail = matches[0]
        if retail['sha256'] != json.loads((ROOT.parents[2]/'data/maps'/(name+'.json')).read_bytes())['sha256']:
            raise ValueError('source mismatch '+name)
        paths = [w for w in scene['waves'] if w['effect']=='FXShorelineDense01' and len(w['points'])>=2]
        maps.append(dict(map=name,source=src,sha256=retail['sha256'],light=scene['light_index'],fog=scene['fog'][0],
                         environment=scene['environment'],waves=len(paths),excluded=len(scene['waves'])-len(paths),
                         effects=meta['post_effects'],objects=Counter(o['name'] for o in scene['objects']),
                         blocks=retail['top_level']))
    print(len(maps),'maps,',sum(m['waves'] for m in maps),'shorelines')
    args.out.write_text(json.dumps(dict(summary=summary,maps=maps,engine=engine),indent=1),encoding='utf8')


if __name__ == '__main__':
    main()
