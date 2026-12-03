"""Compile Soviet skirmish protocols from RA3 SDK and installed Uprising assets."""
import json, sys, re, shutil, subprocess
from pathlib import Path
import xml.etree.ElementTree as ET
from import_t1_skill_audio import ROOT, TOOLS, compile_pack
SDK=ROOT/'refs/ra3-sdk/installed/SAGEXML'
WORK=ROOT/'refs/ra3-t1-protocols'
OUT=ROOT/'iron_tide/assets/ra3/t1_soviet/protocols'
AUDIO=dict(p_bounty='SOV_CashBounty',p_toxic='SOV_ToxicCorrosion_Launch',p_sat='SOV_MagneticSatellite3_Start',
           p_orbit='SOV_OrbitalDrop_SatteliteImpactExplosion1',p_poison='SOV_DesolatorBomber_Beacon',p_pull='SOV_MagneticSatellite_Attack')
def table(path):
    return {n.get('id'):n for n in ET.parse(SDK/(path+'.xml')).getroot() if n.get('id')}
def main():
    ui=table('UI/PlayerTechStoreTemplates')
    states=table('UI/ButtonStateDataCommon')
    techs=table('System/PlayerTechs')
    powers=table('GlobalData/SpecialPowerTemplates')
    rank=list(table('System/PlayerTechRanks').values())
    player=next(n for n in table('System/PlayerTemplates').values() if n.get('DefaultTech')=='PlayerTech_Soviet')
    buttons=[n.text.strip() for n in ui['PlayerTechStore_Soviet'].findall('.//{*}Button')]
    ids=[ui[b].get('PlayerTech') for b in buttons]
    assert len(ids)==15
    nodes=[]
    for i,b in enumerate(buttons):
        name=ids[i]
        image=states[ui[b].get('StateData')].find('{*}State').get('Image')
        power=next(p for p in powers.values() if p.get('RequiredPlayerTech')==name)
        base=powers.get(power.get('inheritFrom'))
        fields={**(base.attrib if base is not None else {}),**power.attrib}
        deps=[n.text.strip() for n in techs[name].findall('{*}TechDependency')]
        nodes.append(dict(id=name,icon=image,level=max([int(d.split('_')[-1]) for d in deps if 'Generic_Rank' in d]+[1]),
                          prev=next((ids.index(d) for d in deps if d in ids),-1),cost=int(techs[name].get('TechPointsRequired')),
                          power=power.get('id'),target=fields['TargetType'],cooldown=float(fields['ReloadTime'].rstrip('s')),
                          radius=1.5*float(fields.get('RadiusCursorRadius',0))))
    if '--extract' in sys.argv:
        game=json.loads((ROOT/'refs/ra3-t1-voices/extraction.json').read_text(encoding='utf8'))['source']
        pattern='^(?:'+'|'.join(['PackedTextureImage:'+n['icon'] for n in nodes]+['AudioEvent:'+v for v in AUDIO.values()])+')$'
        subprocess.run([sys.executable,'-B',TOOLS/'extract_uprising.py','--game',game,'--output',WORK,'--pattern',pattern],check=True)
        subprocess.run([sys.executable,'-B',TOOLS/'convert_uprising_media.py','--source',WORK,'--audio-decoder',ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'],check=True)
    OUT.mkdir(exist_ok=True)
    icons={p.stem.lower():p for p in (WORK/'converted/icons').glob('*.png')}
    for n in nodes:
        shutil.copyfile(icons['packedtextureimage_'+n['icon'].lower()],OUT/(n['icon']+'.png'))
    compile_pack(WORK,AUDIO,'protocol_audio')
    pack=dict(nodes=nodes,initial=int(player.get('InitialTechPoints')),rate=float(player.get('TechRankPointsPerSecond')),
              ranks=[int(n.get('ExperiencePointsToNextRank',0)) for n in rank])
    (ROOT/'iron_tide/data/ra3_soviet_protocols.json').write_text(json.dumps(pack,indent=2)+'\n',encoding='utf8')
    print(len(nodes), 'nodes',pack['ranks'])
if __name__=='__main__': main()
