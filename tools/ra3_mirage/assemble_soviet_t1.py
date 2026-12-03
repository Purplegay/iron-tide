"""Assemble Soviet construction layers with their independent retail skeletons."""
from import_soviet_t1 import ROOT, OUT, SRC, ROWS, source, skin, DATA
from pathlib import Path
import shutil, json, xml.etree.ElementTree as ET

LAYERS = {
 'REF':'SBREFINERY_ARM_SKN SBREFINERY_PLATFORM SBREFINERY_PLATFORM_BLD SBREFINERY_SCAFFOLD ORE_GOLD_SKN',
 'POWER':'SBPOWERPLANT_SCAFFOLD SBPOWERPLANT_PLATFORM_SKN',
 'CRANE':'SBCRANE_SCAFFOLD SBPOWERPLANT_PLATFORM_SKN',
 'BARR':'SBBARRACKS_DOOR SBBARRACKS_SCAFFOLD',
 'NAV':'SBNAVALYARD_DOOR SBNAVALYARD_SCAFFOLD_BLD SBNAVALYARD_GAG_SKN',
 'FACT':'SBWARFACTORY_DOOR_SKN SBWARFACTORY_SCAFFOLD SBWARFACTORY_PLATFORM_SKN SBWARFACTORY_GAG_SKN',
 'POST':'SBOUTPOST_PLATFORM SBOUTPOST_PLATFORM_BLD SUSURVEYOR_UNPACK',
 'YARD':'SUMCV_TRANS SBSUPERWEAPONADVANCED_PLATFORM SBSUPERWEAPONADVANCED_PLATFORM_BLD',
 'AA':'SBBASEDEFENSEAIR_PLATFORM SSBASEDEFENSEADVANCED_SCAFFOLD',
 'SENTRY':'SBBASEDEFENSEAIR_PLATFORM SSBASEDEFENSEADVANCED_SCAFFOLD',
 'WALL':'SBWALLHUB SBWALLHUB_BLD',
}
STAGE=ROOT/'refs/ra3-t1-soviet/layers'

def layer(row, container):
    src = SRC
    if container.startswith('ORE_'): src=ROOT/'refs/ra3-t1-supplement'
    if SRC.name=='ra3-t1-soviet' and container.startswith(('SBSUPER','SSBASE')): src=ROOT/'refs/ra3-t1-platform'
    stem=container.removesuffix('_SKN')
    skel=stem+'_SKL' if container.endswith('_SKN') or container=='SBBASEDEFENSEAIR_PLATFORM' else container
    if container.startswith('SBAIRFIELD_DOOR_'):
        stem,skel='SBAIRFIELD_DOOR','SBAIRFIELD_DOOR_SKL'
    if container=='SBBASEDEFENSEAIR_PLATFORM': src=ROOT/'refs/ra3-t1-soviet'
    xml=source(row)[2]
    if not (STAGE/container/'skin.json').exists():
        skin.export_models(src,STAGE,[(container,'',xml,stem,container,skel)],SRC/'converted/icons')
    return STAGE/container

def assemble(row):
    uid,_,xml,*_=source(row)
    folder=OUT/uid
    model=skin.read(folder/'skin.json')
    clips=skin.read(folder/'animations.json')
    model['bones']=[b for b in model['bones'] if not b.get('layer')]
    model['meshes']=[p for p in model['meshes'] if not p.get('layer')]
    clips={k:v for k,v in clips.items() if ':' not in k}
    for container in LAYERS[row[0]].split():
        path=layer(row,container)
        extra=skin.read(path/'skin.json')
        offset=len(model['bones'])
        for i,b in enumerate(extra['bones']):
            b['name']=container+'_'+str(i)+'_'+b['name']
            b['layer']=container
            if b['parent']>=0: b['parent']+=offset
            model['bones'].append(b)
        for part in extra['meshes']:
            if part['material'].get('Texture_0','').upper().startswith('FX') and container not in ('SSBASEDEFENSEADVANCED_CHARGE','SBAIRFIELD_LIGHTS'): continue
            part['layer']=container
            part['bones']=[v+offset for v in part['bones']]
            for tex in part['material'].values():
                shutil.copyfile(path/tex,folder/tex)
            if 'Texture_0' in part['material']: part['material']['DiffuseTexture']=part['material'].pop('Texture_0')
            model['meshes'].append(part)
        for key,c in skin.read(path/'animations.json').items():
            for ch in c['channels']: ch['bone']+=offset
            clips[container+':'+key]=c
    model['t1_layers']=LAYERS[row[0]].split()
    skin.dump(folder/'skin.json',model)
    skin.dump(folder/'animations.json',clips)
    print('OK',uid,len(model['meshes']),list(clips))

if __name__=='__main__':
    for row in ROWS:
        if row[0] in LAYERS: assemble(row)

