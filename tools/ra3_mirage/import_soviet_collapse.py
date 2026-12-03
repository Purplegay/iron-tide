"""Extract Soviet support visuals from the installed Uprising stream."""
import sys,subprocess
from import_soviet_tech import ROOT,TOOLS,skin,OUT
work=ROOT/'refs/ra3-sov-collapse'
if '--extract' in sys.argv:
    game=skin.read(ROOT/'refs/ra3-t1-voices/extraction.json')['source']
    pattern=r'^W3D(?:Container|Hierarchy):SB.*_COL$'
    subprocess.run([sys.executable,'-B',TOOLS/'extract_uprising.py','--game',game,'--output',work,'--pattern',pattern],check=True)
    subprocess.run([sys.executable,'-B',TOOLS/'convert_uprising_media.py','--source',work,'--audio-decoder',ROOT/'refs/ra3-mirage/vgmstream/vgmstream-cli.exe'],check=True)
from pathlib import Path
import xml.etree.ElementTree as ET
import gzip,json,struct
STEMS = dict(BUNKER='BUNKER',YARD='CONSTRUCTIONYARD',POWER='POWERPLANT',CRANE='CRANE',BARR='BARRACKS',REF='REFINERY',
             FACT='WARFACTORY',NAV='NAVALYARD',WALL='WALL',SENTRY='BASEDEFENSEGROUND',AA='BASEDEFENSEAIR',
             POST='OUTPOST',REACTOR='POWERPLANTADVANCED',AIR='AIRFIELD',COIL='BASEDEFENSEADVANCED',
             LAB='TECHSTRUCTURE',IRON='SUPERWEAPON',VAC='SUPERWEAPONADVANCED')
if '--models' in sys.argv:
    out=OUT/'collapse'
    out.mkdir(exist_ok=True)
    props={}
    for p in (skin.SDK/'Soviet/Props').glob('*Collapse*.xml'):
        r=ET.parse(p)
        node=r.find('.//{*}Model')
        if node is not None:props[node.get('Name').upper()]=r
    base=ET.parse(skin.SDK/'BaseObjects/BaseCollapsingObject.xml')
    for key,stem in STEMS.items():
        for suffix in ['', '_PLATFORM']:
            name='SB'+stem+suffix
            if name+'_COL' not in props:continue
            root=props[name+'_COL']
            draw=root.find('.//{*}DynamicsDraw')
            data=skin.collapse_data(work/'converted',out,name,draw,base,building=True)
            assert data['pieces'],name
            raw=json.dumps(data,separators=(',',':')).encode()
            path=out/('R3S_'+key+suffix+'.json.bin')
            path.write_bytes(b'ITGZ'+struct.pack('<I',len(raw))+gzip.compress(raw,mtime=0))
            print(path.name,len(data['pieces']))
