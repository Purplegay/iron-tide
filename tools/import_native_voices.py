"""Rebuild native acknowledgement and faction EVA supplements from installed BIGs."""
import json, re, struct, subprocess, sys, wave
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path[:0] = [str(ROOT/'tools'/folder) for folder in ('ra3_mirage','cnc4')]
from extract_uprising import Big, manifest, sha
import import_soviet as sov
import import_soviet_t1 as t1
import import_soviet_tech as tech
import audit_port

GAME = ROOT/'iron_tide'
XML = ROOT/'refs/ea-modding-support'
DECODER = ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'
KINDS = dict(voiceSelectBattle='select_battle', voiceSelectUnderFire='select_under_fire',
             voiceAttackAfterMoving='move_attack', voiceRetreatToCastle='retreat',
             voiceCreated='created', voiceDie='die', voiceEnter='enter', voiceCapture='capture',
             voiceHarvest='harvest', voiceMoveToPosition='move', voiceAttack='attack',
             voiceSelect='select',voiceMove='move',voiceGuard='guard')
EVA = dict(BaseUnderAttack='StructureUnderAttack', OurBaseIsUnderAttack='StructureUnderAttack',
           ConstructionComplete='BuildingConstructionComplete', Building='BuildingConstructionStarted',
           InsufficientFunds='CannotBuildDueToFunds', Canceled='BuildCancelled', OnHold='BuildOnHold',
           OreMinerUnderAttack='HarvesterUnderAttack', PlayerDefeated='EnemyDefeated',
           Victory='LocalPlayerVictorious', Defeat='LocalPlayerDefeated',
           EstablishBattlefieldControl='EstablishingBattlefieldControl', Repairing='StructureRepairing')
for kind in 'LowPower UnitLost UnitReady UnitPromoted UnitUnderAttack HarvesterUnderAttack BuildingCaptured NewConstructionOptions StructureSold UpgradeComplete BridgeRepaired'.split():
    EVA[kind] = kind


def sources(era):
    if era == 'cnc4':
        for obj, path, _ in audit_port.targets():
            yield obj['id'], path
        return
    for module in (t1, tech):
        for row in module.ROWS:
            uid, _, path, *_ = module.source(row)
            yield uid, path
    for uid, _, path, *_ in sov.UNITS:
        yield uid, path


def retail(era):
    folder = 'Command and Conquer 4 Tiberian Twilight' if era=='cnc4' else 'Command and Conquer Red Alert 3 Uprising'
    data = Path('C:/Program Files (x86)/Steam/steamapps/common')/folder/'Data'
    rows = []
    for archive, stream in [('StaticStream','static'),('GlobalStream','global'),('EnglishAudio','audio')]:
        big = Big(data/(archive+'.big'))
        m = big.read('data\\'+stream+'.manifest')
        print(era, stream, sha(m), flush=True)
        rows.extend(manifest(m,stream)[0])
    return big, big.read(r'data\audio.bin'), {r['name'].lower():r for r in rows}, {(r['type'],r['instance']):r for r in rows}


def clips(event, names, ids):
    todo = [names.get(t+':'+event.lower()) for t in ('audioevent','multisound','audiofile')]
    seen = set()
    while todo:
        r = todo.pop()
        if not r or r['name'] in seen: continue
        seen.add(r['name'])
        if r['name'].startswith('AudioFile:'):
            yield r
        elif r['name'].startswith(('Multisound:', 'AudioEvent:')):
            for ref in r['references']:
                child = ids.get(tuple(ref))
                if child and not (r['name'].startswith('Multisound:') and 'voice' in event.lower() and 'soundselect' in child['name'].lower()):
                    todo.append(child)


def export(era, r, big, binary):
    name = r['name'].split(':')[-1]
    assert re.fullmatch(r'[\w.-]+',name)
    out = GAME/'assets'/era/'native_voices'/(name+'.wav')
    if not out.exists():
        out.parent.mkdir(parents=True,exist_ok=True)
        tmp = ROOT/'refs'/'native-voices'/era
        tmp.mkdir(parents=True,exist_ok=True)
        key = '.'.join('%08x'%r[k] for k in ('type','type_hash','instance','instance_hash'))
        raw = big.read('data\\audio\\cdata\\'+key+'.cdata')
        header = binary[r['offset']:r['offset']+r['size']]
        hp, hl = struct.unpack_from('<II',header,20)
        if hl:
            (tmp/(name+'.sns')).write_bytes(raw)
            raw = header[hp:hp+hl]
        snr = tmp/(name+'.snr')
        snr.write_bytes(raw)
        subprocess.run([DECODER,'-i','-o',out,snr],capture_output=True,check=True,creationflags=subprocess.CREATE_NO_WINDOW)
    with wave.open(str(out)) as f:
        return dict(file='res://'+out.relative_to(GAME).as_posix(), channels=f.getnchannels(),
                    sampleRate=f.getframerate(),durMs=round(f.getnframes()*1000/f.getframerate()))


def apply_fire_events(pack, xml_dir):
    """Preserve child events and decay roles after exporting the retail samples."""
    events = {e.get('id'): e for e in ET.parse(xml_dir/'SoundEffects.xml').getroot()}
    base = next(int(e.get('value')) for e in ET.parse(xml_dir/'BaseSoundEffect.xml').iter()
                if e.get('name') == 'WEAPON_FIRE')
    specs = pack['sounds']['specs']
    for uid, name in [('SICKLE', 'SOV_Sickle_WeaponFireMS'), ('CONS', 'SOV_Conscript_GunFireMS'),
                      ('SENTRY', 'SOV_SentryGun_WeaponFireLoop')]:
        key = 'ra3_R3S_'+uid+'_fire'
        children = [s.text.strip() for s in events[name].findall('{*}Subsound')] or [name]
        for i, child in enumerate(children):
            node = events[child]
            volume = base + int(node.get('Volume').replace('=$WEAPON_FIRE', '').replace(' ', ''))
            pitch = node.find('{*}PitchShift')
            spec = dict(source=child, volume=volume, volume_shift=int(node.get('VolumeShift')),
                        pitch_percent=[int(pitch.get(k)) for k in ('Low','High')],
                        limit=int(node.get('Limit')), priority=10, loop=False)
            delay = node.find('{*}Delay')
            if delay is not None:
                spec['delay_ms'] = [int(delay.get(k)) for k in ('Low','High')]
            for tag, suffix in [('Sound', ''), ('Decay', '_tail')]:
                files = ['ra3_'+s.text.strip().lower() for s in node.findall('{*}'+tag)]
                if not files:
                    continue
                assert all(f in pack['sounds']['entries'] for f in files)
                event_key = key if i == 0 else key+'_layer'+str(i)
                specs[event_key+suffix] = dict(spec, sounds=files)
                if suffix:
                    specs[key]['decay'] = key+suffix
                    specs[key]['sequential_loop'] = True
                elif i:
                    specs[key].setdefault('layers', []).append(event_key)


def import_continuous_fire(pack, big, binary, names, ids):
    events = {e.get('id'): e for e in ET.parse(XML/'Uprising/Xml/Sounds/SoundEffects.xml').getroot()}
    for key, name in {
        'hammer': 'SOV_HammerTank_LeechBeamLoop',
        'desol': 'SOV_DesolatorTrooper_SprayGunFire',
        'grind': 'SOV_Grinder_WeaponLoop',
        'drone': 'SOV_TerrorDrone_DismantleLoop',
        'dismantle': 'SOV_TerrorDrone_Dismantle',
    }.items():
        node = events[name]
        retail_files = {r['name'].split(':')[-1].lower(): r for r in clips(name, names, ids)}
        files = [s.text.strip().lower() for s in node.findall('{*}Sound')]
        assert set(files) == set(retail_files)
        for file in files:
            sid = 'ra3_'+file
            if sid not in pack['sounds']['entries']:
                pack['sounds']['entries'][sid] = export('ra3', retail_files[file], big, binary)
        pitch = node.find('{*}PitchShift')
        delay = node.find('{*}Delay')
        control = node.get('Control', '').split()
        volume = node.get('Volume').lstrip('=')
        if volume.startswith('$WEAPON_FIRE'):
            volume = 50 + int(volume.removeprefix('$WEAPON_FIRE').replace(' ', ''))
        spec = dict(source=name, sounds=['ra3_'+f for f in files], volume=int(volume),
                    limit=int(node.get('Limit')), volume_shift=int(node.get('VolumeShift')),
                    pitch_percent=[int(pitch.get(k)) for k in ('Low', 'High')],
                    sequential='SEQUENTIAL' in control, fade_on_kill='FADE_ON_KILL' in control,
                    loop='LOOP' in control, priority=10)
        if delay is not None:
            spec['delay_ms'] = [int(delay.get(k)) for k in ('Low','High')]
        pack['sounds']['specs']['ra3_attack_'+key] = spec


def build(era, pack):
    big, binary, names, ids = retail(era)
    side, game = ('GDI','Tiberian Twilight') if era=='cnc4' else ('Soviet','Uprising')
    eva = ET.parse(XML/game/'Xml/Sounds/Eva.xml')
    sides = {i.get('id'):s.get('Sound') for i in eva.getroot() for s in i.iter() if s.get('Side')==side and s.get('Sound')}
    requests = [('eva', 'EVA_'+k, sides[v]) for k,v in EVA.items() if v in sides]
    for uid,path in sources(era):
        obj = ET.parse(path).find('.//{*}GameObject')
        entries = obj.findall('./{*}AudioArrayVoice/{*}AudioEntry')
        if era == 'cnc4':
            for override in obj.findall('.//{*}Override'):
                group = override.findall('./{*}AudioArrayVoice/{*}AudioEntry')
                if not override.get('RequiredFlags') and override.get('ExcludedFlags') == 'HIJACKED':
                    entries.extend(group)
                elif override.get('RequiredFlags') == 'REALLYDAMAGED':
                    for e in group:
                        if e.get('AudioType') == 'voiceSelect':
                            requests.append((uid,'select_damaged',e.get('Sound')))
        for e in entries:
            kind = KINDS.get(e.get('AudioType'))
            if kind and e.get('Sound') and kind not in ('select','move','attack'):
                requests.append((uid,kind,e.get('Sound')))
        if uid in ('R3APOC','R3S_HAMMER'):
            for e in obj.findall('.//{*}Override/{*}AudioArrayVoice/{*}AudioEntry'):
                if e.get('AudioType')=='voiceAttack': requests.append((uid,'attack_special',e.get('Sound')))
    if era == 'ra3':
        rules = json.loads((GAME/'data/native_combat_rules.json').read_text(encoding='utf8'))
        for uid, rule in rules.items():
            if 'weapon' not in rule: continue
            w = tech.wp[rule['weapon']['name']]
            event = w.get('FireSound') or w.get('FireSoundPerClip') or w.get('FiringLoopSound')
            if event: requests.append((uid,'fire',event))
    for uid,kind,event in requests:
        key = era+'_'+uid+'_'+kind
        files = []
        for r in clips(event, names, ids):
            if r['stream']!='audio': continue
            sid = era+'_'+r['name'].split(':')[-1].lower()
            if sid not in pack['sounds']['entries']:
                pack['sounds']['entries'][sid] = export(era,r,big,binary)
            files.append(sid)
        if not files:
            print('unavailable',uid,kind,event,flush=True)
            continue
        if uid=='eva':
            pack['eva'][era][kind.upper()] = [pack['sounds']['entries'][s]['file'] for s in sorted(files)]
        else:
            if kind != 'fire': pack['voices'].setdefault(uid,{})[kind]=key
            pack['sounds']['specs'][key]=dict(sounds=sorted(files),volume=85,priority=10,loop=False)
    if era == 'ra3':
        apply_fire_events(pack, XML/game/'Xml/Sounds')
        import_continuous_fire(pack, big, binary, names, ids)
    print(era,len(requests),len(pack['sounds']['entries']),flush=True)


if __name__=='__main__':
    pack = dict(sounds=dict(entries={},specs={}),voices={},eva=dict(ra3={},cnc4={}))
    for era in ['ra3','cnc4']: build(era,pack)
    (GAME/'data/native_voices.json').write_text(json.dumps(pack,indent=2,sort_keys=True)+'\n',encoding='utf8')

