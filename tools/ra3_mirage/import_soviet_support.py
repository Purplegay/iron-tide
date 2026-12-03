"""Extract Soviet support visuals from the installed Uprising stream."""
import sys,subprocess
from import_soviet_tech import ROOT,TOOLS,skin,OUT
work=ROOT/'refs/ra3-tech-visuals'
if '--extract' in sys.argv:
    game=skin.read(ROOT/'refs/ra3-t1-voices/extraction.json')['source']
    pattern=r'^(?:W3D(?:Container|Hierarchy|Animation):(?:SUSUPPORTBOMBER(?:BOMB)?|SUMIRVROCKET_.*)|W3DMesh:SUMIRVROCKET_MIRV|FXParticleSystemTemplate:(?:Vacuum_.*|Sov_Vacuum_.*|VacuumBombExplosion.*)|FXList:FX_(?:VacuumSuck|SOV_VacuumBomb_.*)|Texture:Target_Soviet_VacuumImploder)$'
    subprocess.run([sys.executable,'-B',TOOLS/'extract_uprising.py','--game',game,'--output',work,'--pattern',pattern],check=True)
    subprocess.run([sys.executable,'-B',TOOLS/'convert_uprising_media.py','--source',work,'--audio-decoder',ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'],check=True)
if '--models' in sys.argv:
    for stem in ['SUSUPPORTBOMBER','SUSUPPORTBOMBERBOMB','SUMIRVROCKET_MISSLE']:
        skin.export_models(work,OUT/'support',[(stem,'',skin.SDK/'Soviet/Units/BaseSovietSupportBomber.xml',stem,stem,stem)],work/'converted/icons')
    import shutil
    raw=skin.read(work/'converted/meshes/W3DMesh_SUMIRVROCKET_MIRV.json')
    a=raw['attributes']
    folder=OUT/'support/SUMIRVROCKET_MISSLE'
    maps={}
    for channel,val in raw['material']['constants'].items():
        if isinstance(val,dict) and val.get('asset','').startswith('Texture:'):
            tex=val['asset'].split(':')[1]+'.png'
            maps[channel]=tex
            shutil.copyfile(work/'converted/textures'/('Texture_'+tex),folder/tex)
    mini=dict(name='SUMIRVROCKET_MIRV',vertices=sum([list(skin.cv(v)) for v in a['p0']],[]),
              normals=sum([list(skin.cv(v)) for v in a['n0']],[]),uv=sum(a['t0'],[]),
              indices=raw['indices'],material=maps,native_material=raw['material'])
    skin.dump(folder/'mini.json',{'meshes':[mini]})
    for tex in ['Target_Soviet_VacuumImploder','FXLightRays01','FXFire04','FXStreak','FXFireGrid','FXLenzFlare01','FXRing01']:
        shutil.copyfile(work/'converted/textures'/('Texture_'+tex+'.png'),OUT/'support'/(tex+'.png'))

if '--audio' in sys.argv:
    from import_t1_skill_audio import compile_pack
    compile_pack(work,{'vacuum_start':'SOV_VacuumBomb_Explosion1MS','vacuum_flash':'SOV_VacuumBomb_Explosion2'},'vacuum_audio')
