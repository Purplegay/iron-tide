"""Rebuild Uprising targeting art after extract_uprising + convert_uprising_media (refs/ra3-targeting)."""
import struct
from pathlib import Path
from PIL import Image
from extract_uprising import Big, manifest
import import_soviet as skin

root = Path(__file__).resolve().parents[2]
src = root/'refs/ra3-targeting'
out = root/'iron_tide/assets/ra3/targeting'
out.mkdir(parents=True,exist_ok=True)
data = Path(skin.read(src/'extraction.json')['source'])/'Data'
big = Big(data/'GlobalStream.big')
rows = manifest(big.read('data\\global.manifest'),'global')[0]
blob = big.read('data\\global.bin')

def chunks(raw):
    p=0
    while p<len(raw):
        tag,n=struct.unpack_from('<4sI',raw,p)
        yield tag,raw[p+8:p+8+n]
        p+=8+n+(n&1)

def ani(path):
    parts=dict(chunks(path.read_bytes()[12:]))
    _,count,steps,_,_,_,_,rate,_=struct.unpack('<9I',parts[b'anih'])
    order=struct.unpack('<%dI'%steps,parts[b'seq ']) if b'seq ' in parts else range(count)
    rates=struct.unpack('<%dI'%steps,parts[b'rate']) if b'rate' in parts else [rate]*steps
    images=[]
    for tag,b in chunks(parts[b'LIST'][4:]):
        assert tag==b'icon'
        w,h,_,_,x,y,_,p=struct.unpack_from('<4B2H2I',b,6)
        depth=struct.unpack_from('<H',b,p+14)[0]
        assert depth in (24,32)
        pixels=b[p+40:]
        if depth==32:
            im=Image.frombytes('RGBA',(w,h),pixels,'raw','BGRA',0,-1)
        else:
            im=Image.frombytes('RGB',(w,h),pixels,'raw','BGR',0,-1)
            mask=Image.frombytes('1',(w,h),pixels[3*w*h:],'raw','1;I',0,-1)
            im.putalpha(mask.convert('L'))
        assert im.getbbox() and max(w,h)<=64
        images.append([im,x,y])
    return [(images[i],t) for i,t in zip(order,rates)]

atlas=Image.new('RGBA',(1024,4096))
mapping={}
cache={}
pos=0
for row in rows:
    if not row['name'].startswith('MouseCursor:'):continue
    name=blob[row['offset']+16:row['offset']+row['size']].split(b'\0')[0].decode()
    key=row['name'].split(':')[1]
    for direction in range(8 if name=='RA3Scroll' else 1):
        file=name+str(direction) if name=='RA3Scroll' else name
        if file not in cache:
            seq=[]
            for (im,x,y),t in ani(data/'Data/Cursors'/(file+'.ani')):
                left,top=pos%16*64,pos//16*64
                atlas.paste(im,(left,top))
                seq.append([left,top,*im.size,x,y,t])
                pos+=1
            cache[file]=seq
        mapping[key+(str(direction) if direction else '')]=cache[file]
assert pos<=1024 and len(mapping)==57
atlas.crop((0,0,1024,((pos+15)//16)*64)).save(out/'mouse.png')
skin.dump(out/'mouse.json',mapping)
print(len(mapping),len(cache),pos)
# Convert additive decal RGB to straight alpha for the shared CanvasItem.
decal=Image.open(src/'converted/textures/Texture_Target_Allied_Paradrop.png').convert('RGBA')
decal.putdata([(round(r*255/a),round(g*255/a),round(b*255/a),a) if (a:=max(r,g,b)) else (0,0,0,0) for r,g,b,_ in decal.getdata()])
decal.save(out/'Target_Allied_Paradrop.png')
skin.export_models(src,out,[(side,side,None,'NPPARACHUTE','NPPARACHUTE'+side+'_SKN','NPPARACHUTE_SKL') for side in ('SOVIET','ALLIED','JAPAN')],None)

# GlobalData/ImageSequences.xml, RepairIconAnim0002 through 0020.
icons=root/'refs/ra3-repair-ui/converted/icons'
images=[Image.open(icons/('PackedTextureImage_RepairIconAnim%04d.png'%i)) for i in range(2,21,2)]
w,h=images[0].size
strip=Image.new('RGBA',(10*w,h))
for i,im in enumerate(images):
    assert im.size==(w,h)
    strip.paste(im,(i*w,0))
strip.save(out/'repair.png')
