"""Read-only Uprising 1.1 map call-site provenance. No process attachment."""
from collections import Counter, deque
from pathlib import Path
import argparse, csv, hashlib, json, re, struct
from audit_scene_consumers import capstone, pefile, DEFAULT_GAME
from audit_laser_cpu import SOURCE_SHA

SWITCH = {0x653d9c:(0x6541f8,7),0x63debb:(0x63df24,4),
          0x642375:(0x642444,7),0x642482:(0x642550,7)}
REG = re.compile(r'e(?:[abcd]x|[sd]i|[sb]p)$')
MEM = re.compile(r'dword ptr \[(e\w\w)(?: \+ (0x[0-9a-f]+|\d+))?\]$')
DEBUG = 'debug'
# Fallback Debug::PreStaticInit constructor 414330, table store 41433d.
# The external factory at 415e98 may return another implementation.
RETURNS_SELF = {0x78,0x3c,0x30}  # 415579 delegates to slot 3c.
# Verified constructor stores in the SHA-pinned image.
BINDINGS = {
    0xcb5248: ('scope_name_table','b7fdbf',[0xb847a3,0xb8489c]),
    0xbf7df0: ('scope_allocator_fallback','416d38',[0xb849d6,0xb84a55,0xb7e354,0xb7e378,0xb7e391,0xb7e3b4,0xb7e3dc,0xb7e41e,0xb82bee]),
    0xc0382c: ('registration_cleanup','57c572',[0x574935]),
    0xc02d48: ('chunk_cleanup','579565',[0x57c80d]),
    0xbf7dcc: ('string_lock','4d14a8',[0x4d1943,0x4d1983,0x4d1a04,0x4d1a1e,0x4d18f6,0x4d316c,0x4d30b7]),
    0xc267f4: ('object_table','657500',[0x56f6b8,0x56f741,0x655fee]),
}


def paths(engine,texture_only=False):
    q = deque()
    for name, regs in engine['registration'].items():
        for r in regs:
            key = r.get('virtual_reader',r['callback'])
            q.append(('shared' if key=='0x574ae0' else name,[key]))
    result = {}
    while q:
        label, path = q.popleft()
        if path[-1] in result:
            continue
        result[path[-1]] = [label]+path
        calls = engine['methods'][path[-1]]['direct_calls']
        # 4ba9a9 checks 21e727da. 4baa3c..4baa67 is the Texture arm.
        if texture_only and path[-1]=='0x4b7750':
            calls=['0x416920','0x41faf0']
        for callee in calls:
            q.append((label,path+[callee]))
    return result


def read_method(start,code,base,decoder):
    pending = [start]
    ins = {}
    while pending:
        pc = pending.pop()
        if pc in ins or pc < base or pc >= base+len(code):
            continue
        for addr,size,op,arg in decoder.disasm_lite(code[pc-base:pc-base+4096],pc):
            if addr in ins:
                break
            ins[addr] = (size,op,arg)
            if op.startswith('j') and arg.startswith('0x'):
                pending.append(int(arg,16))
            if op.startswith('ret') or op in ('int3','ud2','jmp'):
                break
        else:
            if addr+size>pc:
                pending.append(addr+size)
    return ins


def expr(arg,regs):
    if arg in regs:
        return regs[arg]
    if arg == 'dword ptr [0xcf069c]':
        return DEBUG
    m = MEM.fullmatch(arg)
    if m:
        root = regs.get(m[1],m[1])
        return 'load('+root+','+str(int(m[2] or '0',0))+')'
    return arg


def transfer(op,arg,regs):
    dest,_,src = arg.partition(', ')
    if op == 'call':
        target = expr(arg,regs)
        same_debug = target in ('0x40ec20','0x40ec40') and regs.get('ecx')==DEBUG
        for r in ('eax','ecx','edx'): regs.pop(r,None)
        if same_debug: regs['eax']=DEBUG
        if target in {'load(load(debug,0),'+str(k)+')' for k in RETURNS_SELF}:
            regs['eax'] = DEBUG
    elif REG.fullmatch(dest) and op not in ('cmp','test','push','jmp'):
        if op == 'mov':
            val = expr(src,regs)
            if len(val)<120: regs[dest] = val
            else: regs.pop(dest,None)
        else:
            regs.pop(dest,None)
    elif dest in ('al','ah','cl','ch','bl','bh','dl','dh'):
        regs.pop('e'+dest[0]+'x',None)


def readers(engine,pe,base,decoder):
    result={}
    for name,registrations in engine['registration'].items():
        for reg in registrations:
            if reg['callback']!='0x574ae0' or reg.get('virtual_reader'): continue
            start=int(reg['site'],16)
            registered=False
            for pc,_,op,arg in decoder.disasm_lite(pe.get_data(start-base,160),start):
                if op.startswith('ret'): break
                if op=='call' and arg=='0x57c560': registered=True
                if registered and op=='mov' and arg.startswith('dword ptr [esi], 0x'):
                    table=int(arg.split(', ')[1],16)
                    target=struct.unpack('<I',pe.get_data(table-base+4,4))[0]
                    result[name]=dict(site=reg['site'],store=hex(pc),table=hex(table),reader=hex(target))
                    break
    if len(result)!=12: raise ValueError(result)
    return result


def analyze(start,ins,sites,read):
    # Re-evaluate the local block when a loop join discarded a register.
    previous={pc+size:pc for pc,(size,op,arg) in ins.items()
              if not op.startswith(('j','ret')) and op not in ('int3','ud2')}
    entries={int(arg,16) for _,op,arg in ins.values() if op.startswith('j') and arg.startswith('0x')}
    entries.add(start)

    # Meet over all incoming branches. Discard disagreements, never
    # propagate a candidate from a single predecessor through a join.
    states = {start:{}}
    todo = deque([start])
    while todo:
        pc = todo.popleft()
        if pc not in ins: continue
        size,op,arg = ins[pc]
        regs = states[pc].copy()
        transfer(op,arg,regs)
        successors = []
        if op.startswith('j') and arg.startswith('0x'): successors.append(int(arg,16))
        if op not in ('jmp','int3','ud2') and not op.startswith('ret'): successors.append(pc+size)
        for nxt in successors:
            if nxt not in ins: continue
            old = states.get(nxt)
            merged = regs.copy() if old is None else {k:v for k,v in old.items() if regs.get(k)==v}
            if old!=merged:
                states[nxt]=merged
                todo.append(nxt)
    for pc in sites:
        size,op,arg=ins[pc]
        value=expr(arg,states[pc])
        if REG.fullmatch(value):
            block=[]
            cursor=pc
            while cursor in previous and cursor not in entries:
                cursor=previous[cursor]
                block.append(cursor)
            local={}
            for addr in reversed(block):
                transfer(*ins[addr][1:],local)
            value=expr(arg,local)
        row=dict(site=hex(pc),instruction=op+' '+arg,source=value,targets=[],status='unknown')
        if pc in SWITCH:
            table,n=SWITCH[pc]
            row.update(status='bounded_switch',targets=[hex(i) for i in struct.unpack('<%dI'%n,read(table,n*4))])
        elif m:=re.fullmatch(r'load\(load\(debug,0\),(\d+)\)',value):
            offset=int(m[1])
            row.update(status='debug_fallback',slot=offset,targets=[hex(struct.unpack('<I',read(0xbf6b40+offset,4))[0])])
        elif m:=re.fullmatch(r'load\((.*),(\d+)\)',value):
            row.update(status='indirect_load',slot=int(m[2]),receiver=m[1])
        elif value.startswith('0x') and int(value,16) in ins:
            row.update(status='local_constant',targets=[value])
        elif re.fullmatch(r'dword ptr \[0x[0-9a-f]+\]',value):
            row.update(status='global_pointer')
        yield row


# 6292df supplies c204e0 via 628800. 628610 takes the null branch at 613877.
PROVIDER = {
    '0x5885c2': ('StandingWaterAreas',0x89ad00),
    '0xaf4372': ('RiverAreas',0x899e20),
    '0x6ded42': ('StandingWaveAreas',0x89aeb0),
    '0x65ff32': ('MissionHotSpots',0x51f5c0),
    '0x88f712': ('MissionObjectives',0x519ae0),
}


def annotate(row,read):
    site = row['site']
    for table,(kind,store,sites) in BINDINGS.items():
        if int(site,16) in sites:
            target, = struct.unpack('<I',read(table+row['slot'],4))
            row.update(status=kind,targets=[hex(target)],context='table '+hex(table)+' stored at 0x'+store)
            return
    if site=='0xb0f7b1':
        row.update(status='object_key_lock',targets=['0x4164a0'],context='b0f71a stores bf7dcc at +2bf88')
    elif site in ('0xb8475c','0xb81933'):
        row.update(status='null_branch',context='zeroed on entry, compare before release at b8473a or b8190f')
    elif site=='0xb84806':
        row.update(status='scope_release_slot',context='release prior +10 reference only when non-null')
    elif row['method']=='0x4d1750' and row.get('slot')==12:
        row.update(status='optional_string_writer',context='4d19c3 passes null writers on the 579770 string read path')
    elif site in ('0x62f2e0','0x6258ac'):
        # Initializers bc6310/30/50. Each ctor installs its own table.
        tables={'Bloom':0xc22830,'Distortion':0xc2283c,'LookupTable':0xc22848}
        choices={k:hex(struct.unpack('<I',read(v+row['slot'],4))[0]) for k,v in tables.items()}
        row.update(status='post_effect',targets=sorted(set(choices.values())),context=str(choices))
    elif site in ('0x486533','0x4865b0'):
        row.update(status='pool_fallback',targets=['0x47f9f0'],context='4864da if cf1524 is null, bf8a84+4')
    elif site in ('0x40ec2f','0x40ec4f'):
        row.update(status='debug_fallback',targets=['0x40ee50'],context='only on 4ab880 diagnostic formatting path')
    elif site in ('0x506b18','0x506b53'):
        row.update(status='weather_audio_slot',context='TheAudio cfA290, stop prior handle' if site=='0x506b18'
                   else 'TheAudio cfA290, only for non-null WeatherData audio reference')
    elif row['method'] in ('0x5e6300','0x5e65a0','0x5e66e0'):
        row.update(status='audio_release_slot',context='weather audio event lifetime, slot 0 with deleting flag')
    elif site in ('0x4e82c0','0x4eeb67'):
        row.update(status='texture_release_slot',context='release after reference count update')
    elif site in PROVIDER:
        name,reader = PROVIDER[site]
        entry, = struct.unpack('<I',read(0xc204e0+row['slot'],4))
        row.update(status='map_provider',targets=[hex(entry)],block=name,reader=hex(reader))
    elif site=='0x608468':
        entry, = struct.unpack('<I',read(0xc216a0+row['slot'],4))
        row.update(status='blend_reader',targets=[hex(entry)],block='BlendTileData')
    elif site=='0x5ee91b':
        row.update(status='member_callback',targets=['0x89c390','0x89c4d0','0x897b80']+
                   [hex(int(x,16)-2) for x in PROVIDER])
    elif site=='0x4cf896':
        row.update(status='dependency_slots',source='[esp+0xb0] -> manager -> vtable',
                   slots={'kind == 2':44,'kind != 2':40})
    elif row['status']=='indirect_load':
        addr=int(site,16)
        if not row['texture_only_reachable'] and row['source'].startswith('load(load(load('):
            row.update(status='asset_slot_candidate',candidate='0x4b0860',
                       context='4cfd7c table bf843c at 4cfdaa, only if forwarded unchanged')
        elif 0x5749c0<=addr<=0x574a61 or 0x579550<=addr<=0x5797d4 or 0x57c600<=addr<=0x57c817:
            target,=struct.unpack('<I',read(0xc01b00+row['slot'],4))
            row.update(status='memory_stream',targets=[hex(target)],
                       context='c01b00 via 56f84f/56f8b2 or 63e722/63e744, '+{0:'read',4:'position',8:'seek',12:'end'}[row['slot']])
        elif 0x8ba490<=addr<=0x8ba711:
            row.update(status='texture_release_slot')
        else:
            domain = {
                '0x4d1750':'string writer',
                '0x4d0030':'asset stream', '0x418190':'asset stream', '0x4cf770':'asset manager',
                '0x4ab880':'asset reference', '0x4ac140':'resource lookup', '0x5a6eb0':'asset dependency',
                '0x9fac00':'allocator path', '0x9fa4c0':'allocator path', '0xb0f780':'object key',
            }.get(row['method'])
            if domain is None and '0xb85890' in row['path']: domain='post-effect parameter conversion'
            row.update(status='runtime_slot',context=domain or 'unresolved receiver')


def forwarded(ins, start, dispatcher, pop_count):
    # On the 4cfdaa route arg3 points at bf843c. The dispatcher takes
    # its address and passes it as arg4 to cdecl field visitors. Track
    # only values identical on every incoming edge. Fail closed on stack
    # disagreement. 4b0860 returns with ret 8.
    states={start:(0,{})}
    q=deque([start])
    observed={}
    while q:
        pc=q.popleft()
        if pc not in ins: continue
        depth,regs=states[pc]
        regs=regs.copy()
        size,op,arg=ins[pc]
        dest,_,src=arg.partition(', ')
        value=regs.get(src)
        if op=='push':
            depth+=4
            regs[depth]=regs.get(arg)
        elif op=='pop':
            regs.pop(dest,None)
            regs.pop(depth,None)
            depth-=4
        elif dest=='esp' and op in ('add','sub'):
            depth+=int(src,0)*(1 if op=='sub' else -1)
        elif op=='call':
            if arg.startswith('dword ptr [0x'):
                # These visitors use cdecl CRT conversions (including atof).
                observed[pc]=(arg,False)
            elif arg.startswith('0x'):
                observed[pc]=(arg,regs.get(depth-12)=='ptr')
                if not dispatcher:
                    depth-=pop_count(int(arg,16))
            else:
                observed[pc]=(arg,regs.get(arg)=='fn' and regs.get('ecx')=='obj')
                if observed[pc][1]: depth-=8
                else: depth=-10000
            for r in ('eax','ecx','edx'): regs.pop(r,None)
        elif REG.fullmatch(dest) and op not in ('cmp','test','jmp'):
            m=MEM.fullmatch(src)
            if op=='lea' and dispatcher and src==f'[esp + {hex(depth+12)}]' and depth>=0:
                value='ptr'
            elif op!='mov': value=None
            elif m and m[1]=='esp' and int(m[2] or '0',0)-depth==16 and not dispatcher:
                value='ptr'
            elif m and not m[2]:
                value={'ptr':'obj','obj':'table','table':'fn'}.get(regs.get(m[1]))
            elif m: value=None
            regs[dest]=value
        elif dest in ('al','ah','cl','ch','bl','bh','dl','dh') and op not in ('cmp','test'):
            regs.pop('e'+dest[0]+'x',None)
        if depth<0 or depth>4096:
            depth=-10000
            regs={}
        nexts=[]
        if op.startswith('j') and arg.startswith('0x'): nexts.append(int(arg,16))
        if op not in ('jmp','int3','ud2') and not op.startswith('ret'): nexts.append(pc+size)
        for nxt in nexts:
            if nxt not in ins: continue
            old=states.get(nxt)
            clean={k:v for k,v in regs.items() if v and (not isinstance(k,int) or k<=depth)}
            if old and old[0]!=depth: merged=(-10000,{})
            elif old: merged=(depth,{k:v for k,v in clean.items() if old[1].get(k)==v})
            else: merged=(depth,clean)
            if old!=merged:
                states[nxt]=merged
                q.append(nxt)
    return observed


def follow_assets(rows,code,start,decoder):
    cache={}
    cleanup={0x4da238:0}  # jmp [bd84d0], MSVCR80 memset, cdecl
    def pop_count(addr):
        if addr not in cleanup:
            body=read_method(addr,code,start,decoder)
            counts={int(arg or '0',0) for _,op,arg in body.values() if op=='ret'}
            cleanup[addr]=counts.pop() if len(counts)==1 else 10000
        return cleanup[addr]
    for row in rows:
        if row['status']!='asset_slot_candidate': continue
        chain=row['path'][row['path'].index('0x4b7750'):]
        evidence=[]
        for idx,key in enumerate(chain):
            if key not in cache:
                pc=int(key,16)
                cache[key]=forwarded(read_method(pc,code,start,decoder),pc,key=='0x4b7750',pop_count)
            if idx+1<len(chain):
                matches=[hex(addr) for addr,(dest,ok) in cache[key].items() if dest==chain[idx+1] and ok]
            else:
                matches=[row['site']] if cache[key].get(int(row['site'],16),(None,False))[1] else []
            if not matches: break
            evidence.append(matches[0])
        row['forwarding']=evidence
        if len(evidence)==len(chain):
            row.update(status='asset_callback_path',targets=[row.pop('candidate')],
                       context='only via 4cfdaa, bf843c slot 0, ret 8, non-Texture arm')


def main():
    cli=argparse.ArgumentParser()
    cli.add_argument('--input',type=Path,required=True)
    cli.add_argument('--out',type=Path,required=True)
    args=cli.parse_args()
    engine=json.loads(args.input.read_bytes())['engine']
    sku=DEFAULT_GAME.parent/'RA3EP1_english_1.1.SkuDef'
    exe=next(sku.parent/l.split(None,1)[1] for l in sku.read_text(encoding='utf-8-sig').splitlines() if l.startswith('set-exe '))
    raw=exe.read_bytes()
    if hashlib.sha256(raw).hexdigest()!=SOURCE_SHA or engine['sha256']!=SOURCE_SHA:
        raise ValueError('Unexpected retail image')
    pe=pefile.PE(data=raw,fast_load=True)
    base=pe.OPTIONAL_HEADER.ImageBase
    sec=next(s for s in pe.sections if s.Name.startswith(b'.text'))
    code=sec.get_data()
    decoder=capstone.Cs(capstone.CS_ARCH_X86,capstone.CS_MODE_32)
    roots=paths(engine)
    constrained=paths(engine,True)
    registered=readers(engine,pe,base,decoder)
    for name,store,table in [('HeightMapData','0x6138ce',0xc20aac),('HeightMapData_null_provider','0x613fe8',0xc20aa4)]:
        reader,=struct.unpack('<I',pe.get_data(table+4-base,4))
        registered[name]=dict(store=store,table=hex(table),reader=hex(reader))
    pe.parse_data_directories(directories=[pefile.DIRECTORY_ENTRY['IMAGE_DIRECTORY_ENTRY_IMPORT']])
    imports={i.address:d.dll.decode()+'!'+(i.name.decode() if i.name else str(i.ordinal))
             for d in pe.DIRECTORY_ENTRY_IMPORT for i in d.imports}
    rows=[]
    for key,m in engine['methods'].items():
        sites=[int(k,16) for k,v in m['indirect_evidence'].items() if v['kind']!='import']
        if not sites: continue
        start=int(key,16)
        ins=read_method(start,code,base+sec.VirtualAddress,decoder)
        for r in analyze(start,ins,sites,lambda a,n:pe.get_data(a-base,n)):
            r.update(method=key,path=roots[key],blocks=m['reachable_from'])
            r['texture_only_reachable']=key in constrained
            if r['status']=='global_pointer':
                addr=int(r['source'][11:-1],16)
                if addr in imports: r.update(status='register_import',targets=[imports[addr]])
            if r['site']=='0x574afa':
                r.update(status='reader_dispatch',targets=sorted({'0x629a50','0x629a60'} | {v['reader'] for v in registered.values()} |
                    {v['virtual_reader'] for regs in engine['registration'].values() for v in regs if v.get('virtual_reader')}))
            if r['site']=='0x57c7af':
                r.update(status='registered_callback',targets=sorted({v['callback'] for regs in engine['registration'].values() for v in regs if v['dispatcher']=='0x57c560'}))
            annotate(r,lambda a,n:pe.get_data(a-base,n))
            rows.append(r)
    follow_assets(rows,code,base+sec.VirtualAddress,decoder)
    if len(rows)!=1359 or len({r['site'] for r in rows})!=1249:
        raise ValueError('call inventory changed')
    print(Counter(r['status'] for r in rows))
    print('targets including conditional',sum(bool(r['targets']) for r in rows))
    if any(r.get('context')=='unresolved receiver' for r in rows): raise ValueError('missing domain')
    if sum(r['status']=='asset_callback_path' for r in rows)!=542: raise ValueError('asset callback chain changed')
    if any(r['status']=='unknown' for r in rows): raise ValueError('missing operand source')
    print('texture-only graph',sum(r['texture_only_reachable'] for r in rows))
    print('provider',[(r['block'],r['targets']) for r in rows if 'block' in r])
    args.out.parent.mkdir(exist_ok=True,parents=True)
    with args.out.with_suffix('.csv').open('w',newline='',encoding='utf-8-sig') as f:
        names=['method','site','instruction','status','source','slot','slots','targets','candidate',
               'context','forwarding','block','reader','texture_only_reachable','blocks','path']
        writer=csv.DictWriter(f,fieldnames=names,extrasaction='ignore')
        writer.writeheader()
        for r in rows:
            writer.writerow({k:' > '.join(v) if isinstance(v,list) else v for k,v in r.items()})
    args.out.write_text(json.dumps(dict(image=SOURCE_SHA,readers=registered,rows=rows),indent=1),encoding='utf8')


if __name__=='__main__':
    main()
