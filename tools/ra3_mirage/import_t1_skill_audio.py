"""Compile T1 ability audio from the local Uprising manifests. Run from IronTide root."""
import json
import shutil
import subprocess
import sys
import wave
import re
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / 'refs/ra3-t1-skill-audio'
TOOLS = ROOT / 'tools/ra3_mirage'
OUT = ROOT / 'iron_tide/assets/ra3/t1_soviet/skill_audio'
EVENTS = {
    "bear_roar": "Bear_RoarStun",
    "cons_on": "Conscript_ArmMolotovCocktailMS",
    "cons_off": "Conscript_ArmGunMS",
    "cons_throw": "Conscript_MolotovCocktailThrow",
    "cons_hit": "Conscript_MolotovCocktailExplosion",
    "flak_on": "FlakTrooper_ArmMineMS",
    "flak_off": "FlakTrooper_ArmBazookaMS",
    "flak_voice_on": "FlakTrooper_VoiceArmMine",
    "flak_voice_off": "FlakTrooper_VoiceArmCannon",
    "flak_throw": "FlakTrooper_MagneticMineThrow",
    "flak_hit": "FlakTrooper_MagneticMineExplosion",
    "miner_on": "OreCollector_ReactiveArmorOn",
    "miner_off": "OreCollector_ReactiveArmorOff",
    "drone_toggle": "TerrorDrone_WeaponToggle",
    "drone_fire": "TerrorDrone_WeaponFireMS",
    "sickle_leap": "Sickle_MoveLeapMS",
    "sickle_voice": "Sickle_VoiceLeap",
    "frog_launch": "BullFrog_ManCannonLaunch",
    "ray_surge": "Stingray_TeslaSurge",
    "ray_nova": "Stingray_TeslaNova"
}

ACTION_EVENTS = {
    "tracks": "Tank_Land_MoveLoop",
    "splash": "SOV_Miner_WaterSplashMS",
    "mcv_splash": "SOV_MCV_WaterSplashMS",
    "scrape": "AmphibiousWaterUnitToLand_ScrapeTreadsOut",
    "bear_splash": "Infantry_WaterSplash",
    "drone_splash": "SOV_Commando_WaterSplash",
    "build": "BuildingUnderConstructionLoop",
    "wall": "SOV_Wall_Placed",
    "yard_land": "SOV_MCV_PackLand",
    "yard_water": "SOV_MCV_PackWater",
    "yard_land1": "SOV_MCV_Animation_Unpack1",
    "yard_land2": "SOV_MCV_Animation_Unpack2",
    "yard_water1": "SOV_MCV_Animation_UnpackWater1MS",
    "yard_water2": "SOV_MCV_Animation_UnpackWater2MS",
    "post_land": "SOV_Outpost_Deploy",
    "post_water": "SOV_Outpost_DeployWaterMS",
    "grab": "SOV_Refinery_LoadGrab",
    "lift": "SOV_Refinery_CraneMoveCCW",
    "drop": "SOV_Refinery_LoadDrop",
    "back": "SOV_Refinery_CraneMoveCW",
    "table": "ALL_Refinery_Platform_Rotate",
    "mcv_land": "SOV_MCV_MoveByLandLoop",
    "mcv_water": "SOV_MCV_MoveByWaterLoop",
    "frog_water": "SOV_Bullfrog_MoveLoopWaterMS",
    "ray_water": "SOV_Stingray_MoveLoopWaterMS",
    "eng_water": "SOV_Engineer_MoveLoopWaterMS",
    "bear_water": "Scout_MoveLoopWater",
    "ship_water": "Ship_Small_MoveLoopWater",
    "drone_land": "SOV_TerrorDrone_MoveLoop"
}

SDK_SOUNDS = ROOT/'refs/ra3-sdk/installed/SAGEXML/Sounds'
BASE = ET.parse(SDK_SOUNDS/'BaseSoundEffect.xml')
DEFINES = {n.get('name'): int(n.get('value')) for n in BASE.findall('.//{*}Define')
           if n.get('value','').isdigit()}
SOURCE = {n.get('id').lower(): n for tree in [BASE, ET.parse(SDK_SOUNDS/'SoundEffects.xml'),
                                            ET.parse(SDK_SOUNDS/'Voice.xml')]
          for n in tree.getroot() if n.get('id') and n.tag.endswith('AudioEvent')}
TRACKS = ['AudioFile:'+node.text.strip() for node in SOURCE['tank_land_moveloop'].findall('{*}Sound')]
assert len(TRACKS) == 9 and len(set(TRACKS)) == 9

def setting(event, key):
    while event is not None:
        value = event.get(key)
        if value is not None:
            value = value.replace(' ','')
            if value.isdigit():
                return int(value)
            expr = re.fullmatch(r'=\$(\w+)([+-]\d+)?',value)
            if expr and expr[1] in DEFINES:
                return DEFINES[expr[1]] + int(expr[2] or 0)
            raise ValueError((event.get('id'), key, value))
        event = SOURCE.get(event.get('inheritFrom','').split(':')[-1].lower())
    return None

def apply_mix(spec, name):
    event = SOURCE.get(name.split(':')[-1].lower())
    if event is None:
        raise KeyError(name)
    for source, key in [('Volume','volume'), ('Limit','limit')]:
        value = setting(event,source)
        if value is not None:
            spec[key] = value
    distance = setting(event,'MaxRange')
    if distance:
        spec['range'] = round(distance*1.5/55.0, 5)

def extract(work, names):
    game = json.loads((ROOT/'refs/ra3-t1-voices/extraction.json').read_text(encoding='utf8'))['source']
    pattern = '^(AudioEvent|Multisound):('+'|'.join(names)+')$'
    if 'Tank_Land_MoveLoop' in names:
        pattern += '|^('+'|'.join(TRACKS)+')$'
    subprocess.run([sys.executable, '-B', TOOLS/'extract_uprising.py', '--game', game,
                    '--output', work, '--pattern', pattern], check=True)
    subprocess.run([sys.executable, '-B', TOOLS/'convert_uprising_media.py', '--source', work,
                    '--audio-decoder', ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'], check=True)

def compile_pack(work, names, folder):
    audio = work/'converted/audio'
    events = json.loads((audio/'events.json').read_text(encoding='utf8'))
    if 'tracks' in names:
        # Uprising ships the original files without the SDK event name.
        events['AudioEvent:Tank_Land_MoveLoop'] = TRACKS
    lookup = {k.split(':')[-1].lower(): k for k in events}
    out = OUT.parent/folder
    out.mkdir(exist_ok=True)
    specs, entries = {}, {}
    for key, event in names.items():
        root = lookup[event.lower()]
        pending, seen, sounds = [root], set(), set()
        while pending:
            ref = pending.pop()
            if ref in seen:
                continue
            seen.add(ref)
            if not ref.startswith('AudioFile:'):
                pending.extend(events[ref])
                continue
            name = ref.replace(':','_')+'.wav'
            sid = 'r3sfx_'+ref.split(':')[1].lower()
            sounds.add(sid)
            if sid in entries:
                continue
            with wave.open(str(audio/name)) as stream:
                rate = stream.getframerate()
                frames = stream.getnframes()
                assert frames > 0 and rate > 0, name
                entries[sid] = dict(file='res://assets/ra3/t1_soviet/'+folder+'/'+name,
                                    sampleRate=rate, channels=stream.getnchannels(), durMs=round(1000*frames/rate))
            shutil.copyfile(audio/name, out/name)
        assert sounds, root
        specs['r3sfx_'+key] = dict(source=root, sounds=sorted(sounds), volume=75, priority=10, loop=False)
        if not root.startswith('Multisound:'):
            apply_mix(specs['r3sfx_'+key], root)
        if root.startswith('Multisound:'):
            groups = {}
            for child in events[root]:
                files = tuple(sorted('r3sfx_'+ref.split(':')[1].lower() for ref in events[child]))
                if files and files not in groups:
                    groups[files] = child
            if groups:
                apply_mix(specs['r3sfx_'+key], next(iter(groups.values())))
            # Player and world variations frequently share identical samples.
            # Only layer disjoint components, never double a duplicate pool.
            if len(groups) > 1:
                main = specs['r3sfx_'+key]
                main['sounds'] = list(next(iter(groups)))
                main['layers'] = []
                for i, (files, child) in enumerate(list(groups.items())[1:],1):
                    layer = f'r3sfx_{key}_layer{i}'
                    specs[layer] = dict(source=child, sounds=list(files), volume=75, priority=10, loop=False)
                    apply_mix(specs[layer], child)
                    main['layers'].append(layer)
    path = ROOT/f'iron_tide/data/ra3_t1_{folder}.json'
    path.write_text(json.dumps(dict(sounds=dict(specs=specs, entries=entries)),indent=2)+'\n',encoding='utf8')
    print(len(specs), 'events',len(entries),'clips')

if __name__ == '__main__':
    action = '--actions' in sys.argv
    names = ACTION_EVENTS if action else {key:'SOV_'+value for key,value in EVENTS.items()}
    work = ROOT/'refs/ra3-t1-action-audio' if action else WORK
    if '--extract' in sys.argv:
        extract(work, names.values())
    compile_pack(work, names, 'action_audio' if action else 'skill_audio')
