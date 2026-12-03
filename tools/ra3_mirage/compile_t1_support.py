import sys,json
sys.path.insert(0,'tools/ra3_mirage')
import import_soviet_t1 as t
import xml.etree.ElementTree as ET
p=t.DATA/'ra3_soviet_t1.json'
pack=t.skin.read(p)
xml=t.skin.SDK/'Soviet/Structures/SovietBunker.xml'
src=t.ROOT/'refs/ra3-t1-supplement'
t.skin.export_models(src,t.OUT,[('R3S_BUNKER','地堡',xml,'SBBUNKER','SBBUNKER_SKN','SBBUNKER_SKL')],src/'converted/icons')
b=next(d for d in t.skin.read(t.DATA/'yr_soviet.json')['buildings'] if d['id']=='NABNKR')
b.update(id='R3S_BUNKER',name='工程师地堡',faction='ra3_soviet',ra3_angle=225,ra3_source='SovietBunker',cost=500,hp=1500,build_time=10,production_seconds_native=True,cnc4_model='res://assets/ra3/t1_soviet/R3S_BUNKER/',cnc4_scale=1.0,cnc4_frame_size=240,garrison_slots=5,ra2_prereq=[],power=0,builds=[],desc='工程师就地建造，可驻扎五名步兵。')
b.pop('buildup',None)
(t.DATA/'ra3_t1_support.json').write_text(json.dumps(dict(buildings=[b],source_buildings={'R3S_BUNKER':dict(owner=['RA3Soviet'])},art={'R3S_BUNKER':dict(cameo=b['cnc4_model']+'button.png',portrait=b['cnc4_model']+'portrait.png')}),ensure_ascii=False,indent=2)+'\n',encoding='utf8')
for obj in pack['buildings']:
 obj['ra3_water']=obj['id'] in ['R3S_YARD','R3S_POWER','R3S_CRANE','R3S_REF','R3S_FACT','R3S_POST','R3S_AA','R3S_SENTRY']
for u in pack['units']:
 o=ET.parse(t.skin.SDK/('Soviet/Units/'+u['ra3_source']+'.xml')).find('.//{*}GameObject')
 if u['id']=='R3S_MINER':
  miner=ET.parse(t.skin.SDK/'BaseObjects/BaseMiner.xml').find('.//{*}OreMinerBehavior[@DeliveryTime]')
  pack['miner_delivery_seconds']=float(miner.attrib['DeliveryTime'].removesuffix('s'))
 locs=o.findall('.//{*}LocomotorSet')
 if len(locs)>1:
  for loc in locs:
   print(u['id'],loc.attrib)
  u['ra3_speeds']=[float(loc.get('Speed'))*1.5 for loc in sorted(locs,key=lambda n:'Water' in n.get('Locomotor',''))]
p.write_text(json.dumps(pack,ensure_ascii=False,indent=2)+'\n',encoding='utf8')

