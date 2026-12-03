// Check source packs even before Godot imports them. No dependency on a running editor.
import {readFileSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
const dir = fileURLToPath(new URL('../iron_tide/data/',import.meta.url));
const read = name => JSON.parse(readFileSync(dir+name+'.json','utf8').replace(/^\uFEFF/,''));
const rules = read('cross_economy');
const errors = [], registered = new Map(), seen = new Set();
const positive = n => Number.isFinite(n) && n>0;
if(rules.pace){
  if(!Array.isArray(rules.pace)||rules.pace.length!==3||rules.pace.some((r,i)=>!Array.isArray(r)||r.length!==3||!r.every(positive)||r[i]!==1))
    errors.push('跨作节奏矩阵异常');
}
for(const [role,row] of Object.entries(rules.roles)){
  if(row.length!==6 || row.slice(0,2).some(a=>a.length!==3||!a.every(positive)) ||
     !Number.isFinite(row[2])||row[2]<0||row[2]>1) errors.push('参考值异常 '+role);
  for(let i=0;i<3;i++) for(const id of row[i+3].split(' ').filter(Boolean)){
    if(registered.has(id)||rules.excluded[id]) errors.push('重复归属 '+id);
    registered.set(id,rules.games[i]);
  }
}
const packs = new Map(Object.entries(rules.packs).flatMap(([g,list])=>list.map(n=>[n,g])));
for(const file of readdirSync(dir).filter(f=>f.endsWith('.json'))){
  const name=file.slice(0,-5);
  if(name==='units') continue; // Iron Tide original factions
  const p=read(name);
  for(const item of [p.unit,...[p.units,p.buildings].filter(Array.isArray).flat()]){
    if(!item?.id || (!packs.has(name) && !('cost' in item) && !item.ra2 && !item.ra3_native && !item.cnc4_model)) continue;
    const id=item.id;
    seen.add(id);
    if(rules.excluded[id]) continue;
    if(!packs.has(name)||registered.get(id)!==packs.get(name)) errors.push(name+' 未登记来源或定位 '+id);
    if(!positive(item.hp)||!positive(item.cost)) errors.push(id+' 缺少正造价或基础血量');
  }
}
for(const id of [...registered.keys(),...Object.keys(rules.excluded)]) if(!seen.has(id)) errors.push('失效 ID '+id);
for(const [id,x] of Object.entries(rules.durability)) if(!registered.has(id)||!positive(x)) errors.push('耐久异常 '+id);
for(const [id,targets] of Object.entries(rules.matchups)) for(const [dst,x] of Object.entries(targets)){
  if(!registered.has(id)||!registered.has(dst)||registered.get(id)===registered.get(dst)||!positive(x)) errors.push('跨作修正异常 '+id+' → '+dst);
}
console.log(JSON.stringify({mapped:registered.size,excluded:Object.keys(rules.excluded).length,errors},null,2));
if(errors.length) process.exitCode=1;
