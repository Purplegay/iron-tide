"""Build native one-shot ability events separately from weapon reports."""
from import_t1_skill_audio import ROOT, SOURCE, ET, extract, compile_pack
import sys
for event in ET.parse(ROOT/'refs/ea-modding-support/Uprising/Xml/Sounds/SoundEffects.xml').getroot():
    if event.get('id'): SOURCE[event.get('id').lower()]=event
work=ROOT/'refs/ra3-extra-actions'
names={
    'nat_pilot':'Commando_PilotSnipe',
    'hammer_off':'HammerTank_LeechBeamUnarmedMS',
    'kirov_on':'Kirov_CastroBurnersOn','kirov_off':'Kirov_CastroBurnersOff',
    'dread_on':'Dreadnought_Ability_SacrificeLaunchers_Begin','dread_off':'Dreadnought_Ability_SacrificeLaunchers_End',
    'desol_on':'DesolatorTrooper_BlatGunToggle','desol_off':'DesolatorTrooper_SprayGunToggle',
    'bike_on':'MortarCycle_MortarGunToggleOnMS','bike_off':'MortarCycle_MortarGunToggleOffMS',
    'akula_launch':'AkulaSub_WeaponFire_UltraTorpedoMS','akula_hit':'AkulaSub_WeaponImpact_UltraTorpedo',
    'grind_boost':'Grinder_NitroBoostPlayerMS','grind_other':'Grinder_NitroBoostOthersMS',
    'reactor_die':'SuperReactor_Die','reactor_blast':'SuperReactor_DieFireballExplosion'}
events={k:'SOV_'+v for k,v in names.items()}
if '--extract' in sys.argv: extract(work,events.values())
compile_pack(work,events,'extra_audio')
