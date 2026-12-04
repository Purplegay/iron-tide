"""Build the Soviet T1 skirmish pack from SDK rules and converted retail W3D."""
import json, shutil, re
import xml.etree.ElementTree as ET
from pathlib import Path
import import_soviet as skin

ROOT = skin.ROOT
DATA = ROOT/'iron_tide/data'
OUT = ROOT/'iron_tide/assets/ra3/t1_soviet'
SRC = ROOT/'refs/ra3-t1-soviet'
ROWS = [line.split() for line in """YARD ConstructionYard 建造厂 NACNST -
POWER PowerPlant 反应堆 NAPOWR YARD
CRANE Crane 粉碎起重机 NADEPT YARD
BARR Barracks 兵营 NAHAND YARD
REF Refinery 矿石精炼厂 NAREFN YARD
FACT WarFactory 战车工厂 NAWEAP YARD
NAV NavalYard 造船厂 NAYARD YARD
WALL WallPiece 围墙 NAWALL YARD
SENTRY BaseDefenseGround 哨戒炮 NALASR YARD
AA BaseDefenseAir 防空炮 NAFLAK YARD
POST OutPost 前哨站 NACNST -
BEAR ScoutInfantry 战熊 SOV_DOG BARR
CONS AntiInfantryInfantry 动员兵 E2 BARR
FLAK AntiVehicleInfantry 防空步兵 FLAKT BARR
ENG Engineer 工程师 SENGINEER BARR
MINER Miner 采矿车 HARV FACT,NAV
SPUT Surveyor 勘探车 SMCV FACT,NAV
DRONE ScoutVehicle 恐怖机器人 DRON FACT
SICKLE AntiInfantryVehicle 镰刀机甲 HTNK FACT
FROG AntiAirShip 牛蛙 HTK FACT,NAV
RAY AntiNavyShipTech1 黄貂鱼 HYD NAV
MCV MCV 基地车 SMCV FACT,NAV""".splitlines()]
def uid(key):
    return 'R3S_'+key

def source(row):
    key,kind,label,base,factories = row
    building = base.startswith('NA')
    xml = skin.SDK/'Soviet'/('Structures' if building else 'Units')/('Soviet'+kind+'.xml')
    stem = ('SB' if building else 'SU')+{'Miner':'HARVESTER','WallPiece':'WALL'}.get(kind,kind.upper())
    plain = key in ('YARD','POST','SPUT')
    return uid(key),label,xml,stem,stem+('' if plain else '_SKN'),stem+('' if plain else '_SKL')

def engineer_boat():
    """Combine independent retail rigs without changing land bone indices."""
    import gzip, struct, tempfile
    dst = OUT/'R3S_ENG'
    xml = skin.SDK/'Soviet/Units/SovietEngineer.xml'
    with tempfile.TemporaryDirectory() as tmp:
        skin.export_models(SRC, Path(tmp), [('boat','工程艇',xml,'SUENGINEERBOAT',
            'SUENGINEERBOAT_SKN','SUENGINEERBOAT_SKL')], SRC/'converted/icons')
        src = Path(tmp)/'boat'
        boat = skin.read(src/'skin.json')
        moves = skin.read(src/'animations.json')
        for texture in src.glob('SUEngineerBoat*.png'):
            shutil.copyfile(texture, dst/texture.name)
    def load(name):
        path = dst/name
        return skin.read(path) if path.exists() else json.loads(gzip.decompress((dst/(name+'.bin')).read_bytes()[8:]))
    body, clips = load('skin.json'), load('animations.json')
    body['bones'] = [b for b in body['bones'] if not b['name'].startswith('BOAT_')]
    body['meshes'] = [m for m in body['meshes'] if not m['name'].startswith('SUENGINEERBOAT_')]
    offset = len(body['bones'])
    for bone in boat['bones']:
        bone['name'] = 'BOAT_'+bone['name']
        if bone['parent'] >= 0: bone['parent'] += offset
        body['bones'].append(bone)
    for mesh in boat['meshes']:
        mesh['name'] = mesh['name'].replace('.', '.BOAT_', 1)
        mesh['bones'] = [i+offset for i in mesh['bones']]
        body['meshes'].append(mesh)
    for key, clip in moves.items():
        for channel in clip['channels']: channel['bone'] += offset
        clips['BOAT_'+key] = clip
    for name, data in [('skin.json',body),('animations.json',clips)]:
        if (dst/name).exists(): skin.dump(dst/name,data)
        raw = json.dumps(data,separators=(',',':')).encode()
        (dst/(name+'.bin')).write_bytes(b'ITGZ'+struct.pack('<I',len(raw))+gzip.compress(raw,mtime=0))

def models():
    for row in ROWS:
        src = ROOT/'refs/ra3-t1-miner' if row[0]=='MINER' else SRC
        skin.export_models(src, OUT, [source(row)], SRC/'converted/icons')

    engineer_boat()
    from assemble_miner_cargo import assemble
    assemble()

def voices(pack,rows=ROWS,resolve=source,audio=None,prefix='t1_'):
    import wave
    audio = audio or ROOT/'refs/ra3-t1-voices/converted/audio'
    events = skin.read(audio/'events.json')
    keys = {k.split(':')[-1].lower():k for k in events}
    pack['sounds'] = dict(specs={},entries={})
    fields = dict(voiceSelect='select',voiceMove='move',voiceAttack='attack',voiceCreated='create',voiceDie='die')
    for row,entry in zip(rows,pack['buildings']+pack['units']):
        obj = ET.parse(resolve(row)[2]).find('.//{*}GameObject')
        voice = {}
        for ev in obj.findall('.//{*}AudioEntry'):
            key = fields.get(ev.get('AudioType'))
            event = keys.get(ev.get('Sound','').lower())
            if not key or not event: continue
            stack,seen,names = [event],set(),[]
            while stack:
                name = stack.pop()
                if name in seen: continue
                seen.add(name)
                if not name.startswith('AudioFile:'):
                    stack.extend(events.get(name,[]))
                    continue
                wav = name.replace(':','_')+'.wav'
                sound = (prefix+name.split(':')[1]).lower()
                dest = OUT/entry['id']/wav
                if sound not in pack['sounds']['entries']:
                    shutil.copyfile(audio/wav,dest)
                    with wave.open(str(dest)) as f:
                        pack['sounds']['entries'][sound]=dict(file=entry['cnc4_model']+wav,sampleRate=f.getframerate(),channels=f.getnchannels(),durMs=round(1000*f.getnframes()/f.getframerate()))
                names.append(sound)
            if names:
                voice[key]=entry['id']+'_'+key
                pack['sounds']['specs'][voice[key]]=dict(sounds=sorted(names),volume=85,priority=10,loop=False)
        entry['voice']=voice
        print(entry['id'],sorted(voice))

def native_health(obj):
    # These two base-game SDK health values changed in retail Uprising.
    if obj.get('id') in ('SovietFighterAircraft', 'SovietAntiNavyShipTech1'):
        path = ROOT/'refs/ea-modding-support/Uprising/Xml/Soviet/Units'/(obj.get('id')+'.xml')
        obj = ET.parse(path).find('.//{*}GameObject')
    return next(n.get('MaxHealth') for n in obj.iter() if n.get('MaxHealth'))


def catalog():
    yr = skin.read(DATA/'yr_soviet.json')
    templates = {o['id']:o for k in ['units','buildings'] for o in yr[k]}
    ids = {'Soviet'+r[1]:uid(r[0]) for r in ROWS}
    pack = dict(units=[],buildings=[],art={},source_units={},source_buildings={})
    for row in ROWS:
        key,kind,label,base,factories = row
        id,_,xml,*_ = source(row)
        tree = ET.parse(xml)
        obj = tree.find('.//{*}GameObject')
        defines = {d.get('name'):d.get('value') for d in tree.findall('.//{*}Define')}
        building = base.startswith('NA')
        duration = obj.get('BuildTime')
        if building:
            duration = next(n.get('UnpackTime') for n in obj.iter() if n.get('UnpackTime'))
            duration = defines.get(duration.removeprefix('=$'),duration)
        hp = native_health(obj)
        producers = [] if factories=='-' else list(map(uid,factories.split(',')))
        req = [ids[n.text.strip()] for n in obj.findall('.//{*}RequiredObject') if n.text.strip() in ids]
        if not building: req = producers if len(producers)==1 else ['R3S_FACTORY_ANY']
        elif producers: req = list(dict.fromkeys(producers+req))
        folder = 'res://assets/ra3/t1_soviet/'+id+'/'
        # The older renderer treats every Texture_0 as additive FX. Infantry uses it for opaque albedo.
        mesh_file = OUT/id/'skin.json'
        model = skin.read(mesh_file)
        model['meshes'] = [p for p in model['meshes'] if not (p['native_material']['shader']=='DefaultW3D.fx' and p['material'].get('Texture_0','').upper().startswith('FX'))]
        for part in model['meshes']:
            pivots = {b for b,w in zip(part['bones'],part['weights']) if w>0}
            if len(pivots)==1: part['rigid_pivot']=pivots.pop()
            mat = part['material']
            if part['native_material']['shader']=='Infantry.fx' and 'Texture_0' in mat:
                mat['DiffuseTexture']=mat.pop('Texture_0')
        assert model['meshes'], id
        skin.dump(mesh_file,model)
        entry = templates[base].copy()
        for field in ['buildup','image','cameo','undeploys_into','built_at','built_at_any','builds','voice']:
            entry.pop(field,None)
        entry.update(id=id,name=label,faction='ra3_soviet',ra3_source=obj.get('id'),desc='红警3 · 苏联 '+label,
                     cost=int(obj.find('.//{*}BuildCost').get('Amount')),hp=float(hp),tech_level=1,
                     build_time=float(duration.rstrip('s')),production_seconds_native=True,ra2_prereq=req,
                     cnc4_model=folder,cnc4_frame_size=320 if building else 160,cnc4_scale=1.0,voxel=False)
        if building:
            entry["ra3_angle"] = float(obj.get("PlacementViewAngle","0d").rstrip("d"))
            # One RA3 placement cell spans 30 SAGE units. Composite buildings use a grid envelope.
            placement = obj.find('.//{*}PlacementShape')
            if placement is not None:
                dims = [max(1,round(float(placement.get(k))/15)) for k in ('MajorRadius','MinorRadius')]
                entry['foundation']='%dx%d'%tuple(dims)
            else:
                entry['foundation']={'POWER':'2x2','CRANE':'2x2','BARR':'3x3','FACT':'4x4'}.get(key,entry['foundation'])
            entry.update(power=int(obj.get('EnergyProduction','0')),builds=[uid(r[0]) for r in ROWS if key in r[4].split(',')])
            if key=='YARD': entry['undeploys_into']=uid('MCV')
            if key=='POST': entry.update(tags=['structure'],foundation='2x2',radius=40,base_normal=True)
            if key=='CRANE': entry.update(tags=['structure','repair'])
        else:
            speeds = [float(n.get('Speed'))*1.5 for n in obj.findall('.//{*}LocomotorSet') if n.get('Speed')]
            entry.update(speed=speeds[0],move=dict(entry['move'],speed=speeds[0]))
            entry['built_at']=producers[0]
            if len(producers)>1: entry['built_at_any']=producers
            if key in ('MCV','SPUT'): entry['deploys_into']=uid('YARD' if key=='MCV' else 'POST')
            if key in ('FROG','RAY','SPUT','MCV','MINER','BEAR','ENG','DRONE'):
                entry['move']=dict(entry['move'],movement_zone='Amphibious',speed_type='Amphibious')
                entry['movement_zone']='Amphibious'
        for prop,file in [('SelectPortrait','portrait'),('ButtonImage','button')]:
            dest=OUT/id/(file+'.png')
            if not dest.exists():
                shutil.copyfile(ROOT/'refs/ra3-t1-icons/converted/icons'/('PackedTextureImage_'+obj.get(prop)+'.png'),dest)
        pack['art'][id]=dict(cameo=folder+'button.png',portrait=folder+'portrait.png')
        category = 'buildings' if building else 'units'
        pack[category].append(entry)
        pack['source_'+category][id]=dict(owner=['RA3Soviet'])
        print(id,entry['cost'],entry['build_time'],hp,req)
    voices(pack)
    (DATA/'ra3_soviet_t1.json').write_text(json.dumps(pack,ensure_ascii=False,indent=2)+'\n',encoding='utf8')

if __name__=='__main__':
    import sys
    if '--models' in sys.argv: models()
    catalog()

