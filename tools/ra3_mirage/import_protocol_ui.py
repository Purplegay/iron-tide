from pathlib import Path
import json,sys,re,struct
sys.path.insert(0,str(Path(__file__).resolve().parent))
from extract_uprising import Big,manifest
import os,io
from PIL import Image
os.chdir(Path(__file__).resolve().parents[2])
game=Path(json.loads(Path('refs/ra3-t1-voices/extraction.json').read_text())['source'])
b=Big(game/'Data/Apt.big')
def rows(name):
 path='data\\aptui\\'+name
 return manifest(b.read(path+'.manifest'),'apt')[0],b.read(path+'.bin')
names=['igm_playertechstoredialog','tacticalhudexperiencepanel','tacticalhudplayerpowersbar','tacticalplayerpowercommandbutton']
work=Path('iron_tide/assets/ra3/t1_soviet/protocol_ui')
work.mkdir(exist_ok=True)
def part(r):return raw[r['offset']:r['offset']+r['size']]
def regions(j):
 global rr,raw
 rr,raw=rows(names[j])
 for r in rr:
  if not r['name'].startswith('AptGeometry'):continue
  s=part(r)[16:].decode('ascii','ignore')
  m=re.search(r'tc:255:255:255:255:(\d+):([-.0-9]+):([-.0-9]+):([-.0-9]+):([-.0-9]+):([-.0-9]+):([-.0-9]+)',s)
  if not m:continue
  idx=int(m.group(1))
  a,b_,c,d,tx,ty=map(float,m.groups()[1:])
  pts=[float(k) for line in s.splitlines() if line.startswith('t ') for k in line[2:].strip('\0').split(':')]
  if not pts:continue
  xs,ys=pts[::2],pts[1::2]
  ux=[a*x+c*y+tx for x,y in zip(xs,ys)]
  uy=[b_*x+d*y+ty for x,y in zip(xs,ys)]
  yield idx,(round(min(ux)),round(min(uy)),round(max(ux)),round(max(uy))),(round(min(xs)),round(min(ys)))

# The dialog's Soviet plate is on page 2. The other UI sprites use page 1.
def extract(j, keys):
 data=dict((idx,(rect,loc)) for idx,rect,loc in regions(j))
 pages={int(r['name'].rsplit('_',1)[1]):Image.open(io.BytesIO(part(r)[12:])).convert('RGBA') for r in rr if r['name'].startswith('Texture:')}
 mapping=dict((int(a),int(b)) for a,b in re.findall(rb'(\d+)->(\d+)',part(rr[2])))
 for key,idx in keys.items():
  im=pages[mapping[idx]].crop(data[idx][0])
  im.save(work/(key+'.png'))
  print(key,idx,im.size)
 return data,pages,mapping
extract(0,dict(panel=3,normal=16,hot=39,hover=30,selected=66,learned=73,arrow=62,coin=130,**{'point'+str(i+1):132+2*i for i in range(10)}))
exp_data,exp_pages,exp_map=extract(1,dict(meter=29,glow=162,segment=43))
# 24-segment radial experience ring centered at meter (35.5, 51.5) -> placed at (3, 19) with size 65x65.
ring=Image.new('RGBA',(65,65),(0,0,0,0))
for idx in range(83,131,2):
 rect,(lx,ly)=exp_data[idx]
 ring.alpha_composite(exp_pages[exp_map[idx]].crop(rect),(36+lx-3,22+ly-19))
ring.save(work/'exp_ring.png')
print('exp_ring','83..129',ring.size)
# 14-segment color-graded threat bar (yellow -> orange -> red) placed at meter (70, 42) with size 129x21.
threat=Image.new('RGBA',(129,21),(0,0,0,0))
threat_x=[0,13,22,31,40,49,58,67,76,85,94,103,112,121]
for px,idx in zip(threat_x,range(37,79,3)):
 rect,(lx,ly)=exp_data[idx]
 threat.alpha_composite(exp_pages[exp_map[idx]].crop(rect),(px+lx,ly))
threat.save(work/'threat_bar.png')
print('threat_bar','37..76',threat.size)
extract(3,dict(frame=107,focus=95))

if '--audio' in sys.argv:
 from import_t1_skill_audio import extract,compile_pack,ROOT
 sound_dir=ROOT/'refs/ra3-protocol-ui'
 events=dict(protocol_click='GuiTopSecretProtocolsButtonClick',protocol_hover='GuiTopSecretProtocolsButtonMouseOver')
 for tag,button in [('confirm','Confirm'),('cancel','Cancel'),('node','PlayerPowers')]:
  for kind,suffix in [('click','Click'),('hover','MouseOver')]:
   events['protocol_'+tag+'_'+kind]='GuiPlayerPowersMenu'+button+'Button'+suffix
 extract(sound_dir,events.values())
 decoded=json.loads((sound_dir/'converted/audio/events.json').read_text())
 events={key:v for key,v in events.items() if decoded.get('AudioEvent:'+v)}
 compile_pack(sound_dir,events,'protocol_ui_audio')
