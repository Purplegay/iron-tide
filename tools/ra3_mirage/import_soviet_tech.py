"""Compile Soviet skirmish tiers from the installed SDK and Uprising EP1."""
import sys,subprocess,re,json,shutil,wave
import xml.etree.ElementTree as ET
from pathlib import Path
import import_soviet as skin
ROOT=skin.ROOT
SRC=ROOT/'refs/ra3-soviet-tech'
OUT=ROOT/'iron_tide/assets/ra3/t1_soviet'
DATA=ROOT/'iron_tide/data'
TOOLS=Path(__file__).resolve().parent
ROWS=[line.split() for line in """REACTOR PowerPlantAdvanced 超级反应堆 NANRCT YARD
AIR Airfield 机场 GAAIRC YARD
COIL BaseDefenseAdvanced 磁暴线圈 TESLA YARD
LAB TechStructure 作战实验室 NATECH YARD
IRON SuperWeapon 铁幕装置 NAIRON YARD
VAC SuperWeaponAdvanced 真空内爆弹 NAMISL YARD
TROOP HeavyAntiVehicleInfantry 磁暴步兵 SHK BARR
NAT CommandoTech1 娜塔莎 BORIS BARR
HAMMER AntiVehicleVehicleTech1 铁锤坦克 HTNK FACT
V4 AntiStructureVehicle V4发射车 V3 FACT
AKULA AntiNavyShipTech2 阿库拉潜艇 SUB NAV
DREAD AntiStructureShip 无畏舰 DRED NAV
TWIN AntiGroundAircraft 双刃直升机 SHAD AIR
MIG FighterAircraft 米格战机 ORCA AIR
KIROV BomberAircraft 基洛夫空艇 ZEP AIR
DESOL DesolatorInfantry 化学部队 DESO BARR
GRIND GrinderVehicle 粉碎者 HTNK FACT
BIKE Mortarcycle 迫击炮摩托 HTNK FACT""".splitlines()]
def source(row):
 k,n,label,base,f=row
 root=skin.EP if k in ['GRIND','DESOL','BIKE'] else skin.SDK
 path=root/'Soviet'/('Structures' if f=='YARD' else 'Units')/('Soviet'+n+'.xml')
 stem={'COIL':'SSBASEDEFENSEADVANCED','NAT':'SUCOMMANDO','DESOL':'SUDESOLATOR'}.get(k,('SB' if f=='YARD' else 'SU')+n.upper())
 return 'R3S_'+k,label,path,stem,stem+'_SKN',stem+'_SKL'
def obj(row):return ET.parse(source(row)[2]).find('.//{*}GameObject')
def extract():
 game=skin.read(ROOT/'refs/ra3-t1-voices/extraction.json')['source']
 patterns=[]
 for row in ROWS:
  u=obj(row)
  patterns.append('W3D(?:Container|Hierarchy|Animation):'+source(row)[3]+'.*')
  for key in ['ButtonImage','SelectPortrait']:patterns.append('PackedTextureImage:'+u.get(key))
  for e in u.findall('.//{*}AudioEntry'):
   if e.get('AudioType') in ['voiceSelect','voiceMove','voiceAttack','voiceCreated','voiceDie'] and e.get('Sound'):
    patterns.append('(?:AudioEvent|Multisound):'+e.get('Sound'))
 pattern='^(?:'+'|'.join(sorted(set(patterns)))+')$'
 subprocess.run([sys.executable,'-B',TOOLS/'extract_uprising.py','--game',game,'--output',SRC,'--pattern',pattern],check=True)
 subprocess.run([sys.executable,'-B',TOOLS/'convert_uprising_media.py','--source',SRC,'--audio-decoder',ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'],check=True)
if __name__=='__main__' and '--extract' in sys.argv: extract()

def models():
 import traceback
 for row in ROWS:
  try: skin.export_models(SRC,OUT,[source(row)],SRC/'converted/icons')
  except Exception: traceback.print_exc()
if __name__=='__main__' and '--models' in sys.argv: models()

import import_soviet_t1 as t1
wp={}
for p in [skin.SDK/'GlobalData/Weapon.xml',*list((skin.EP/'GlobalData').glob('Weapon*.xml'))]:
 for x in ET.parse(p).getroot():
  if x.get('id'): wp[x.get('id')]=x

def weapon(row,u):
 k=row[0]
 slots=u.findall('.//{*}Weapon')
 if not slots:return None
 name=slots[2 if k=='AKULA' else 0].get('Template')
 w=wp[name]
 hit=wp[{'KIROV':'SovietBomberAircraftBombWarhead','DESOL':'SovietDesolatorAttachedDamage','HAMMER':'SovietAntiVehicleVehicleTech1CannonWarhead'}.get(k,name+'Warhead' if name+'Warhead' in wp else name)]
 dmg=next(a for a in hit.iter() if a.get('Damage'))
 delays={a.tag.split('}')[-1]:float(a.get('MinSeconds').rstrip('s')) for a in w if a.get('MinSeconds')}
 kind={'TROOP':'tesla','COIL':'tesla','NAT':'bullet','MIG':'flak','GRIND':'crush','DESOL':'radiation'}.get(k,'shell')
 return dict(name=name,attack_type=kind,damage=float(dmg.get('Damage')),range=max(38,float(w.get('AttackRange'))*1.5),min_range=float(w.get('MinimumAttackRange','0'))*1.5,
  cooldown=2*sum(delays.values()),projectile_speed=650,burst={'MIG':2,'TWIN':8,'DREAD':3,'AKULA':2}.get(k,1),burst_delay=delays.get('FiringDuration',.12)*2,aoe=1.5*float(dmg.get('Radius',0)),ra2_aa=k=='MIG',report='')
def inherited(node,seen=()):
 name=node.get('id')
 if name in seen:raise ValueError(('cyclic weapon',seen,name))
 yield node
 parent=node.get('inheritFrom')
 if parent in wp:yield from inherited(wp[parent],seen+(name,))

def leech_catalog():
 hammer=obj(next(r for r in ROWS if r[0]=='HAMMER'))
 models={e.get('Upgrade'):e.get('ShowSubObjects').upper().split() for e in hammer.findall('.//{*}Nugget') if e.get('ShowSubObjects')}
 result={}
 for link in hammer.findall('.//{*}ObjectEffectTuple'):
  upgrade=link.findtext('{*}UpgradeSelf')
  key={'Leech_Ship_CannonUpgrade':'Leech_ShipWeapon','Leech_AlliedAntiAir_Upgrade':'Leech_AlliedAntiAir_PhalanxGun'}.get(upgrade,upgrade.removesuffix('Upgrade'))
  if key not in wp or upgrade not in models:continue
  chain=list(inherited(wp[key]))
  attrs={}
  for part in reversed(chain):attrs.update(part.attrib)
  hit=next((e for node in chain for e in node.iter() if e.get('Damage') or e.get('WarheadTemplate')),None)
  if hit is None:continue
  if hit.get('WarheadTemplate'):
   hit=next((e for node in inherited(wp[hit.get('WarheadTemplate')]) for e in node.iter() if e.get('Damage')),None)
  if hit is None:continue
  delays={e.tag.split('}')[-1]:float(e.get('MinSeconds').rstrip('s')) for node in reversed(chain) for e in node if e.get('MinSeconds')}
  size=attrs.get('ClipSize','1')
  mask=attrs.get('RequiredAntiMask','')
  spec=dict(name=key,models=models[upgrade],damage=float(hit.get('Damage')),aoe=float(hit.get('Radius',0))*1.5,range=float(attrs['AttackRange'])*1.5,min_range=float(attrs.get('MinimumAttackRange',0))*1.5,burst=int(size) if size.isdigit() else 1,interval=delays.get('FiringDuration',0.1),reload=delays.get('ClipReloadTime',0),windup=delays.get('PreAttackDelay',0),air='ANTI_AIRBORNE_VEHICLE' in mask,ground='ANTI_GROUND' in mask,attack_type='tesla' if key=='Leech_TeslaCoil' else 'shell',projectile_speed=650)
  for source_id in link.findall('.//{*}IncludeThing'):result[source_id.text]=spec
 return result

def wire_tech(item):
 k=item['id'].removeprefix('R3S_')
 if k=='HAMMER':item['leech_catalog']=leech_catalog()
 if k=='LAB':item['voice']={'select':'r3sfx_tech_lab'}
 if k in ('COIL','TROOP','NAT','HAMMER','V4','DREAD','AKULA','KIROV','MIG','BIKE'):
  item['weapon']['report']='r3sfx_tech_'+k.lower()+('2' if k=='AKULA' else '0')
 if k=='COIL':
  xml=wp[item['weapon']['name']]
  durations={node.tag.split('}')[-1]:float(node.get('MinSeconds').rstrip('s')) for node in xml if node.get('MinSeconds')}
  item['fire_delay']=durations['PreAttackDelay']
  item['weapon'].update(projectile_speed=0,cooldown=sum(durations.values()))

def catalog():
 import copy
 templates={i['id']:i for p in ['yr_soviet','ra2_allied'] for k in ['buildings','units'] for i in skin.read(DATA/(p+'.json'))[k]}
 ids={'Soviet'+r[1]:'R3S_'+r[0] for r in t1.ROWS+ROWS}
 pack=dict(units=[],buildings=[],art={},source_units={},source_buildings={})
 for row in ROWS:
  k,n,label,base,f=row
  uid,_,xml,*_=source(row)
  u=obj(row);building=f=='YARD'
  folder=OUT/uid
  model=skin.read(folder/'skin.json')
  for part in model['meshes']:
   pivots={b for b,w in zip(part['bones'],part['weights']) if w>0}
   if len(pivots)==1:part['rigid_pivot']=pivots.pop()
   mat=part['material']
   if part['native_material']['shader']=='Infantry.fx' and 'Texture_0' in mat:mat['DiffuseTexture']=mat.pop('Texture_0')
  skin.dump(folder/'skin.json',model)
  entry=copy.deepcopy(templates[base])
  for field in ['buildup','image','cameo','undeploys_into','built_at','built_at_any','builds','voice','weapon','elite_weapon','secondary_weapon','charged_weapon','superweapon','skills','deploys_into','build_limit','build_time_multiplier','free_unit']:
   entry.pop(field,None)
  req=list(dict.fromkeys(['R3S_'+f]+[ids[node.text.strip()] for node in u.findall('.//{*}RequiredObject')]))
  defines={a.get('name'):a.get('value') for a in ET.parse(xml).findall('.//{*}Define')}
  duration=next(a.get('UnpackTime') for a in u.iter() if a.get('UnpackTime')) if building else u.get('BuildTime')
  duration=defines.get(duration.removeprefix('=$'),duration)
  hp=next(a.get('MaxHealth') for a in u.iter() if a.get('MaxHealth'))
  path='res://assets/ra3/t1_soviet/'+uid+'/'
  entry.update(id=uid,name=label,faction='ra3_soviet',ra3_source=u.get('id'),desc='红警3 · 苏联 '+label,
   cost=int(u.find('.//{*}BuildCost').get('Amount')),hp=float(hp),tech_level=3 if 'R3S_LAB' in req else (1 if k=='BIKE' else 2),
   build_time=float(duration.rstrip('s')),production_seconds_native=True,ra2_prereq=req,cnc4_model=path,cnc4_frame_size=352 if building else 200,cnc4_scale=1.0,voxel=False)
  w=weapon(row,u)
  if w:entry['weapon']=w
  if k=='MIG':w['ra2_ag']=False
  if k=='LAB':entry['tags']=['structure','tech']
  if building:
   entry.update(ra3_angle=float(u.get('PlacementViewAngle').rstrip('d')),power=int(u.get('EnergyProduction')),powered=k in ['IRON','VAC','COIL','LAB'],
    foundation={'REACTOR':'4x4','AIR':'5x4','COIL':'2x2','LAB':'4x4','IRON':'4x3','VAC':'4x3'}[k],ra3_water=k in ['REACTOR','AIR','COIL','VAC'],builds=['R3S_'+r[0] for r in ROWS if r[4]==k])
   if k in ['IRON','VAC']:
    entry['buildlimit']=1
    typ='IronCurtain' if k=='IRON' else 'VacuumBomb'
    entry['superweapon']=dict(id='SpecialPower'+typ,type=typ,name=label,ui_name=label,recharge_seconds=360 if k=='IRON' else 720,radius=150 if k=='IRON' else 300,duration=60)
  else:
   speeds=[float(a.get('Speed'))*1.5 for a in u.findall('.//{*}LocomotorSet') if a.get('Speed')]
   speed=speeds[1] if f=='AIR' else speeds[0]
   entry.update(ra3_speeds=speeds,speed=speed,move=dict(entry['move'],speed=speed),built_at='R3S_'+f)
   if k in ['NAT','GRIND']:
    entry['move'].update(movement_zone='Amphibious',speed_type='Amphibious')
    entry['movement_zone']='Amphibious'
   if k=='TWIN':entry.update(passengers=5,size_limit=4)
  for key in ['button','portrait']:assert (folder/(key+'.png')).exists(),uid
  pack['art'][uid]=dict(cameo=path+'button.png',portrait=path+'portrait.png')
  category='buildings' if building else 'units'
  pack[category].append(entry)
  pack['source_'+category][uid]=dict(owner=['RA3Soviet'])
  if k=='MIG':pack['source_units'][uid]['extra']=dict(Ammo=16,Dock='R3S_AIR')
  if k=='AIR':pack['source_buildings'][uid]['extra']=dict(NumberOfDocks=4)
  print(uid,entry['cost'],duration,req)
 t1.voices(pack,ROWS,source,SRC/'converted/audio','tech_')
 for item in pack['units']+pack['buildings']:wire_tech(item)
 (DATA/'ra3_soviet_tech.json').write_text(json.dumps(pack,ensure_ascii=False,indent=2)+'\n',encoding='utf8')
if __name__=='__main__' and '--catalog' in sys.argv: catalog()

def layers():
 import assemble_soviet_t1 as a
 a.STAGE=SRC/'layers'
 a.SRC=SRC
 a.source=source
 a.LAYERS={r[0]:source(r)[3]+'_SCAFFOLD' for r in ROWS[:6]}
 for key in ['AIR','REACTOR','VAC']:
  stem=next(source(r)[3] for r in ROWS if r[0]==key)
  a.LAYERS[key]+=' '+stem+'_PLATFORM '+stem+'_PLATFORM_BLD'
 a.LAYERS['VAC']+=' SBSUPERWEAPONADVANCED_MISSLE_SKN'
 a.LAYERS['LAB']+=' SBPOWERPLANTADVANCED_PLATFORM SBPOWERPLANTADVANCED_PLATFORM_BLD'
 a.LAYERS['IRON']+=' SBSUPERWEAPONADVANCED_PLATFORM SBSUPERWEAPONADVANCED_PLATFORM_BLD'
 a.LAYERS['COIL']+=' SBBASEDEFENSEAIR_PLATFORM SSBASEDEFENSEADVANCED_CHARGE'
 a.LAYERS['AIR']+=' SBAIRFIELD_LIGHTS'+''.join(f' SBAIRFIELD_DOOR_{i:02d}_SKN' for i in range(1,6))
 for r in ROWS[:6]:a.assemble(r)
if __name__=='__main__' and '--layers' in sys.argv:layers()
