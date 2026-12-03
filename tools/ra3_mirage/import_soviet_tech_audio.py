"""Build skirmish audio from the same XML weapon slots used by the Soviet catalog."""
from import_soviet_tech import ROOT, ROWS, obj, wp
from import_t1_skill_audio import extract, compile_pack, SOURCE, ET
import json,sys

for event in ET.parse(ROOT/'refs/ea-modding-support/Uprising/Xml/Sounds/SoundEffects.xml').getroot():
    if event.tag.endswith('AudioEvent') and event.get('id'):
        SOURCE[event.get('id').lower()]=event
work=ROOT/'refs/ra3-tech-audio'
names={'tech_lab':'SOV_TechCenter_Select','tech_charge':'SOV_TeslaCoil_PreFireCharge'}
names.update(tech_vac_launch='SOV_VacuumBomb_MissileLaunch',tech_vac_ready='SOV_VacuumImploder_Ready',tech_hammer_switch='SOV_HammerTank_LeechBeamArmed',tech_hammer_gain='SOV_HammerTank_WeaponLeechedMS',tech_v4_on='SOV_V4MissileLauncher_MIRVonMS',tech_v4_off='SOV_V4MissileLauncher_MIRVoffMS')
for row in ROWS:
    for i,node in enumerate(obj(row).findall('.//{*}Weapon')):
        weapon=wp.get(node.get('Template'))
        if weapon is None:continue
        name=weapon.get('FireSoundPerClip') or weapon.get('FireSound')
        if name:names['tech_'+row[0].lower()+str(i)]=name.split(':')[-1]
if '--extract' in sys.argv:extract(work,names.values())
events=json.loads((work/'converted/audio/events.json').read_text(encoding='utf8'))
available={e.split(':')[-1].lower() for e in events}
print('Not present:',{k:v for k,v in names.items() if v.lower() not in available})
compile_pack(work,{k:v for k,v in names.items() if v.lower() in available},'tech_audio')
