"""Read EA data and compile the native acquisition and T1 weapon overlay."""
import argparse
import json
from pathlib import Path
import xml.etree.ElementTree as ET
from import_native_voices import GAME, XML, sources, tech

DATA = GAME/'data'
SOURCE = XML/'Uprising/Xml'
DEST = DATA/'native_combat_rules.json'


def read(name):
    return json.loads((DATA/(name+'.json')).read_text(encoding='utf-8-sig'))


def seconds(node):
    return {e.tag.split('}')[-1]:float(e.get('MinSeconds').rstrip('s'))
            for e in node if e.get('MinSeconds')}


def gun(name,kind,air=False):
    node = tech.wp[name]
    body = node.find('.//{*}DamageNugget')
    times = seconds(node)
    interval = times.get('FiringDuration',0.0)
    count = node.get('ClipSize','1')
    count = int(count) if count.isdigit() else 1
    cycle = times.get('PreAttackDelay',0) + interval*count + times.get('ClipReloadTime',0)
    return dict(name=name, attack_type=kind, damage=float(body.get('Damage')),
                range=float(node.get('AttackRange'))*1.5, min_range=float(node.get('MinimumAttackRange',0))*1.5,
                cooldown=round(cycle,6),burst=count,burst_delay=interval,
                projectile_speed=0,aoe=float(body.get('Radius',0))*1.5,
                ra2_aa=air,ra2_ag=not air,report='')


def compile_rules():
    defines = {e.get('name'):e.get('value') for e in ET.parse(SOURCE/'GlobalData/GlobalDefines.xml').iter() if e.get('name')}
    rows = {}
    paths = list(sources('ra3')) + [
        ('YURIKO',SOURCE/'EP1/BaseObjects/BaseYuriko.xml'),
        ('R3S_BUNKER',SOURCE/'Soviet/Structures/SovietBunker.xml'),
        ('R3MIRAGE', SOURCE/'Allied/Units/AlliedAntiVehicleVehicleTech3.xml'),
        ('R3FUTURE',SOURCE/'EP1/Allied/Units/AlliedFutureTank.xml'),
        ('R3HARBINGER',SOURCE/'EP1/Allied/Units/AlliedGunshipAircraft.xml'),
        ('R3REAPERTURRET',SOURCE/'EP1/Soviet/Units/SovietHeavyWalkerDeployedTurret.xml')]
    for uid,path in paths:
        doc = ET.parse(path)
        obj = doc.find('.//{*}GameObject')
        info = obj.find('.//*[@VisionRange]')
        if info is None: continue
        row = rows[uid] = {'source':obj.get('id')}
        for key,field in [('vision','VisionRange'),('shroud','ShroudClearingRange')]:
            value = info.get(field)
            if value: row[key] = float(defines.get(value.removeprefix('=$'),value))*1.5
        expected = {}
        health_obj = obj
        if uid in ('R3S_MIG','R3S_RAY'):
            health_obj = ET.parse(SOURCE/'Soviet/Units'/(obj.get('id')+'.xml')).find('.//{*}GameObject')
        health = health_obj.find('.//*[@MaxHealth]')
        if health is not None and health.get('MaxHealth').replace('.','').isdigit():
            expected['hp'] = float(health.get('MaxHealth'))
        if uid.startswith('R3S_') and uid != 'R3S_BUNKER':
            if obj.get('EnergyProduction'): expected['power'] = float(obj.get('EnergyProduction'))
            seconds_text = obj.get('BuildTime','0')
            if not float(seconds_text.rstrip('s')):
                unpack = obj.find('.//*[@UnpackTime]')
                if unpack is not None:
                    seconds_text = unpack.get('UnpackTime')
                    local = {e.get('name'):e.get('value') for e in doc.findall('.//{*}Define')}
                    seconds_text = local.get(seconds_text.removeprefix('=$'),seconds_text)
            if float(seconds_text.rstrip('s')): expected['build_time'] = float(seconds_text.rstrip('s'))
        row['expected'] = expected
        if uid in ('R3S_BEAR','R3S_CONS','R3S_ENG','R3S_FLAK','R3S_SENTRY','R3S_AA','R3S_SICKLE','R3S_RAY','R3S_FROG'):
            name = obj.find('.//{*}Weapon').get('Template')
            kind = {'R3S_FLAK':'flak','R3S_AA':'flak','R3S_FROG':'flak','R3S_RAY':'tesla'}.get(uid,'bullet')
            row['weapon'] = gun(name,kind,uid in ('R3S_AA','R3S_FROG'))
            w = tech.wp[name]
            if w.get('FireSound') or w.get('FireSoundPerClip') or w.get('FiringLoopSound'):
                row['weapon']['report'] = 'ra3_'+uid+'_fire'
                row['weapon']['report_per_clip'] = bool(w.get('FireSoundPerClip') or w.get('FiringLoopSound'))
            if uid=='R3S_FLAK':
                aa = tech.wp[name+'_Aircraft']
                row['anti_air_weapon'] = dict(row['weapon'],name=aa.get('id'),range=float(aa.get('AttackRange'))*1.5,ra2_aa=True,ra2_ag=False)
        if uid=='R3S_DRONE':
            attach = tech.wp['SovietScoutVehicleMeleeAttachWeapon']
            row['inside'] = gun('SovietScoutVehicleMeleeWeapon','melee')
            row['weapon'] = dict(row['inside'],name=attach.get('id'),range=float(attach.get('AttackRange'))*1.5,
                                 cooldown=sum(seconds(attach).values()))
            row['special_weapon'] = gun('SovietScoutVehicleAntiInfantryWeapon','melee')
        if uid=='R3S_MINER':
            assert obj.find('.//{*}Weapon') is None
            row['unarmed'] = True
    for item in read('ra3_soviet_tech')['units']:
        w=item.get('weapon')
        if not w: continue
        node=tech.wp[w['name']]
        times=seconds(node)
        interval=times.get('FiringDuration',.12)
        # The engine starts the reload clock at the first round.
        period=sum(times.values()) + (w.get('burst',1)-1)*interval
        rows[item['id']]['timing']=dict(cooldown=round(period,6),burst_delay=interval)
    for uid, obj in read('cnc4_commander')['units'].items():
        rows[uid] = dict(vision=obj['vision'],shroud=obj['sight'],source=obj['ea_id'])
    return rows


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write',action='store_true')
    args=parser.parse_args()
    result=compile_rules()
    if args.write: DEST.write_text(json.dumps(result,indent=2,sort_keys=True)+'\n',encoding='utf8')
    assert read('native_combat_rules')==result
    print('Native rules:',len(result),'objects')

