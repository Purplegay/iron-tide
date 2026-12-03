"""Extract RA3 ability icons from the installed Uprising stream."""
import sys,subprocess
from import_soviet_tech import ROOT,TOOLS,skin,OUT
work=ROOT/'refs/ra3-command-icons'
if '--extract' in sys.argv:
    game=skin.read(ROOT/'refs/ra3-t1-voices/extraction.json')['source']
    pattern=r'^PackedTextureImage:(?:SUA_.*|AUA_.*|.*(?:MortarCycle|Grinder|Reaper|Desolator|Gunship|FutureTank|Bullfrog|ManCannon).*)$'
    subprocess.run([sys.executable,'-B',TOOLS/'extract_uprising.py','--game',game,'--output',work,'--pattern',pattern],check=True)
    subprocess.run([sys.executable,'-B',TOOLS/'convert_uprising_media.py','--source',work,'--audio-decoder',ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'],check=True)
# ButtonStateDataCommon.xml and EP1 button state pairs, in action order.
import shutil
for line in """BEAR Bear_Roar
CONS Conscript_Molotov Conscript_Rifle
FLAK FlakTrooper_MagneticMine FlakTrooper_FlakCannon
ENG Engineer_Bunker
MINER Harvester_Armor Harvester_NormalMode
SPUT Unpack
DRONE TerrorDrone_Electrostasis TerrorDrone_Claw
SICKLE Sickle_Leap
FROG Evacuate
RAY Stingray_TeslaSurge
MCV Unpack
TROOP TeslaTrooper_EMP TeslaTrooper_Teslaguns
NAT Natasha_PilotSnipe
HAMMER Tank_LeechBeam Tank_MainCannon
V4 RocketLauncher_MultiWarhead RocketLauncher_Precision
AKULA AkulaSub_SuperTorpedos
DREAD Dreadnought_SacrificeLaunchers Dreadnought_Normal
TWIN Twinblade_Evacuate
MIG ReturnToBase
KIROV Kirov_Afterburners Kirov_Props
DESOL Desolator_GlopGun Desolator_PoisonSpray
GRIND Grinder_TurboBoost
BIKE Mortarcycle_Mortar Conscript_Molotov""".splitlines():
    key,*icons=line.split()
    for icon,dest in zip(icons,['q.png','q_off.png']):
        shutil.copyfile(work/'converted/icons'/('PackedTextureImage_SUA_'+icon+'.png'),OUT/('R3S_'+key)/dest)

for state in ['Chaingun','Cannon']:
    shutil.copyfile(work/'converted/icons'/('PackedTextureImage_AUA_Harbinger_'+state+'.png'),
                    OUT.parent/'expansion/harbinger'/('ability_'+state.lower()+'.png'))
