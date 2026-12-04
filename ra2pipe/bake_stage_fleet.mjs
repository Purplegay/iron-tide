// node ra2pipe/bake_stage_fleet.mjs <YR directory> [--audit]
import fs from 'node:fs';
import {gzipSync} from 'node:zlib';
import {YrSource} from './lib/yr_source.mjs';
import {parseVxl,parseHva,poseVxl} from './vxl_lib.mjs';
import {decodePal} from './art_lib.mjs';
const source=new YrSource(process.argv[2]);
const palette=decodePal(source.read('unittem.pal').data);
const input='iron_tide/assets/ra2/vxl/', out='iron_tide/assets/ra3/legacy_fleet/';
const originals=new Set('MTNK HTNK ORCA FV HARV TTNK TNKD'.split(' '));
const onlyOriginals=process.argv.includes('--originals');
const separate=new Set(['DESTWO','DREDWO','V3WO']);
const originalTips={};
function front(data){
  let x=-Infinity,loY=Infinity,loZ=Infinity,hiY=-Infinity,hiZ=-Infinity;
  for(let i=0;i<data.length;i+=14)x=Math.max(x,data[i]);
  for(let i=0;i<data.length;i+=14)if(x-data[i]<0.01){
    loY=Math.min(loY,data[i+1]);hiY=Math.max(hiY,data[i+1]);
    loZ=Math.min(loZ,data[i+2]);hiZ=Math.max(hiZ,data[i+2]);
  }
  return [x,(loY+hiY)/2,(loZ+hiZ)/2];
}
const bases={CMISL:'BSUBMISL'};
const towers={CAOUTP:['OUTP'],GTGCAN:['GTGCANTUR','GTGCANBARL'],NAFLAK:['FLAKTUR'],NALASR:['LASER'],NASAM:['SAM'],YAGGUN:['YAGGUN'],YAREFN:['SMINTUR']};
const audit=process.argv.includes('--audit');
if(!audit)fs.mkdirSync(out,{recursive:true});
function read(base){
  const get=ext=>{const hit=source.read(base+ext);if(!hit)throw Error(base+ext);return hit.data};
  const v=parseVxl(get('.vxl')),h=parseHva(get('.hva'));
  return Array.from({length:h.frameCount},(_,i)=>poseVxl(v,h,i).limbs);
}
// Godot: +X forward, +Y up. Exclude faces shared by adjacent voxels.
function bake(limbs,sign){
  const vertices=[];
  for(const l of limbs){
    const dims=[l.sizeX,l.sizeY,l.sizeZ],m=l.matrix;
    const step=dims.map((d,i)=>(l.maxBounds[i]-l.minBounds[i])/d);
    const point=p=>{
      const q=p.map((x,i)=>l.minBounds[i]+x*step[i]);
      const row=i=>m[i]*q[0]+m[i+1]*q[1]+m[i+2]*q[2]+m[i+3];
      return [sign*row(0),row(8),-sign*row(4)];
    };
    const index=([x,y,z])=>x+512*y+262144*z;
    const solid=new Set(l.voxels.map(v=>index([v.x,v.y,v.z])));
    for(const {x,y,z,colorIndex:c} of l.voxels){
      const team=c>=16&&c<32, rgb=[0,1,2].map(i=>palette[4*c+(team?0:i)]/255);
      for(let a=0;a<3;a++)for(const d of [-1,1]){
        const next=[x,y,z];next[a]+=d;
        if(solid.has(index(next)))continue;
        const b=(a+1)%3,k=(a+2)%3;
        const corners=[0,1,2,3].map(i=>{
          const p=[x,y,z];p[a]+=+(d>0);p[b]+=i&1;p[k]+=i>>1;return point(p);
        });
        const n=[m[a]*sign*d,m[8+a]*d,-m[4+a]*sign*d],len=Math.hypot(...n)||1;
        const attr=[...n.map(v=>v/len),...rgb,0,0.25,0.62,team?0.32:0,0.1];
        for(const i of d>0?[0,2,1,1,2,3]:[0,1,2,1,3,2])vertices.push(...corners[i],...attr);
      }
    }
  }
  if(!vertices.length)throw Error('empty mesh');
  return new Float32Array(vertices);
}
// 与现有单侧空载帧使用相同的 VXL 世界坐标差集，保留两侧独立可见性。
function rackParts(limbs, empty) {
  function center(l,v) {
    const m=l.matrix;
    const q=[v.x,v.y,v.z].map((x,i)=>l.minBounds[i]+(x+0.5)*(l.maxBounds[i]-l.minBounds[i])/[l.sizeX,l.sizeY,l.sizeZ][i]);
    return [0,4,8].map(i=>Math.round(m[i]*q[0]+m[i+1]*q[1]+m[i+2]*q[2]+m[i+3]));
  }
  const fixed=new Set(empty.flatMap(l=>l.voxels.map(v=>center(l,v).join())));
  return [1,-1].map(side=>limbs.map(l=>({...l,voxels:l.voxels.filter(v=>{
    const p=center(l,v);
    return !fixed.has(p.join()) && (p[1]>=0 ? 1 : -1)===side;
  })})));
}
let total=0,parsed=0,trial=0;
const roster=onlyOriginals&&!audit?JSON.parse(fs.readFileSync(out+'roster.json')):{};
for(const f of fs.readdirSync(input).filter(x=>/^[a-z0-9]+\.json$/i.test(x))){
  if(onlyOriginals&&!originals.has(f.split('.')[0]))continue;
  total++;
  const id=f.split('.')[0], meta=JSON.parse(fs.readFileSync(input+f));
  const base=bases[id]||(meta.vxl||meta.image||id).replace(/\.vxl$/i,'');
  try{
    const hull=read(base),top=meta.turret?['tur','barl'].filter(s=>source.read(base+s+'.vxl')).map(s=>read(base+s)):[];
    if(meta.turret&&!top.length)throw Error('missing turret');
    const variants=id==='FV'?[1,2,3].map(n=>read('fvtur'+n)):[];
    if(variants.some(v=>v.length!==1))throw Error('unexpected FV animation');
    parsed++;
    if(audit){
      for(const group of [hull,...top,...variants])for(const limbs of group){
        const raw=bake(limbs,meta.facing_offset===16?1:-1);
        if(raw.length%42 || !raw.every(Number.isFinite))throw Error('bad geometry');
      }
      trial++;
      continue;
    }
    if(separate.has(id))continue;
    if([hull,...top].some(x=>x.length>2))throw Error('unsupported animation');
    const sign=meta.facing_offset===16?1:-1;
    const meshes={body:bake(hull[0],sign)};
    if(hull.length>1)meshes.body_alt=bake(hull[1],sign);
    if(id==='V3')meshes.vacant=bake(read('V3WO')[0],sign);
    if(id==='DEST')meshes.vacant=bake(read('DESTWO')[0],sign);
    if(id==='DRED'){
      const empty=read('DREDWO')[0];
      const [left,right]=rackParts(hull[0],empty);
      meshes.body=bake(empty,sign);
      meshes.left=bake(left,sign);
      meshes.right=bake(right,sign);
    }
    if(top.length)meshes.turret=bake(top.flatMap(t=>t[0]),sign);
    if(top.some(t=>t.length>1))meshes.turret_alt=bake(top.flatMap(t=>t[1]||t[0]),sign);
    variants.forEach(([limbs],i)=>meshes['turret'+(i+1)]=bake(limbs,sign));
    let floor=Infinity;
    for(let i=1;i<meshes.body.length;i+=14)floor=Math.min(floor,meshes.body[i]);
    roster[id]=Object.keys(meshes);
    for(const [part,data] of Object.entries(meshes)){
      for(let i=1;i<data.length;i+=14)data[i]-=floor;
      if(data.length%42||!data.every(Number.isFinite))throw Error('bad geometry '+part);
      if(originals.has(id)&&(part.startsWith('turret')||!top.length)){
        (originalTips[id]??={})[part]=front(data);
      }
      fs.writeFileSync(out+id+'_'+part+'.bin',gzipSync(Buffer.from(data.buffer)));
    }
  }catch(e){console.log('SKIP',id,e.message);process.exitCode=1}
}
const defenses={};
if(!onlyOriginals)for(const [id,names] of Object.entries(towers)){
  const descriptor=JSON.parse(fs.readFileSync('iron_tide/assets/ra2/bldturret/'+id+'.json'));
  const parts={};
  for(const [index,name] of names.entries()){
    for(const [pose,limbs] of read(name).entries()){
      const key=index?'barrel':pose?'alternate':'base';
      const data=bake(limbs,1);
      if(data.length%42||!data.every(Number.isFinite))throw Error(id);
      if(!audit)fs.writeFileSync(out+id+'_'+key+'.bin',gzipSync(Buffer.from(data.buffer)));
      parts[key]=name;
    }
  }
  const pt=descriptor.muzzle_model_point;
  defenses[id]={parts:Object.keys(parts),tip:pt?[pt[0],pt[2],-pt[1]]:[]};
}
if(process.exitCode||originals.size!==total&&onlyOriginals)throw Error('incomplete bake');
if(!audit)fs.writeFileSync(out+'original_tips.json',JSON.stringify(originalTips,null,2)+'\n');
if(!audit&&!onlyOriginals)fs.writeFileSync(out+'defenses.json',JSON.stringify(defenses,null,2)+'\n');
if(!audit)fs.writeFileSync(out+'roster.json',JSON.stringify(roster,null,2)+'\n');
console.log({total,parsed,trial,baked:Object.keys(roster).length});
