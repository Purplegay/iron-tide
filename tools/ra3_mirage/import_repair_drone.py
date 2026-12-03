import sys,subprocess

from import_soviet_tech import ROOT,TOOLS,skin,OUT
work=ROOT/'refs/ra3-drone38'
game=skin.read(ROOT/'refs/ra3-t1-voices/extraction.json')['source']
if '--extract' in sys.argv:
 subprocess.run([sys.executable,'-B',TOOLS/'extract_uprising.py','--game',game,'--output',work,'--pattern',r'^(?:W3D(?:Container|Hierarchy|Animation|Mesh):SURepairDrone.*|FXParticleSystemTemplate:VacuumBombExplosion.*|AudioEvent:GDI_RepairDrone_sparks_delayedLoop)$'],check=True)
 subprocess.run([sys.executable,'-B',TOOLS/'convert_uprising_media.py','--source',work,'--audio-decoder',ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'],check=True)
import shutil
skin.export_models(work,OUT/'support',[('SUREPAIRDRONE','',skin.SDK/'Soviet/Units/SovietRepairDrone.xml','SUREPAIRDRONE','SUREPAIRDRONE_SKN','SUREPAIRDRONE_SKL')],work/'converted/icons')
for name in ('FXWaterFall','FXFactorySmoke01'):
 shutil.copyfile(work/'converted/textures'/('Texture_'+name+'.png'),OUT/'support'/(name+'.png'))

from import_t1_skill_audio import extract, compile_pack
audio=ROOT/'refs/ra3-drone-audio38'
events={'repair_sparks':'Global_RepairDrone_Sparks_DelayedLoop'}
if '--extract' in sys.argv: extract(audio,events.values())
compile_pack(audio,events,'repair_audio')
