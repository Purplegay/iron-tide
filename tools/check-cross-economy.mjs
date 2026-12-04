// Check source packs even before Godot imports them. No dependency on a running editor.
import {readFileSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
const dir = fileURLToPath(new URL('../iron_tide/data/',import.meta.url));
const read = name => JSON.parse(readFileSync(dir+name+'.json','utf8').replace(/^\uFEFF/,''));
const rules = read('cross_economy');
const errors = [], registered = new Map(), seen = new Set();
const positive = n => Number.isFinite(n) && n>0;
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
for(const key of ['pace','durability','matchups','cnc4_vs_roles']) if(key in rules) errors.push('禁止重新引入专项倍率 '+key);
const kinds=['infantry','light','tank','heavy','air','building','naval'];
if ('standard' in rules) errors.push('运行时不能包含动态伤害标尺');
if (Object.keys(rules.fixed).length!==kinds.length) errors.push('固定表只允许七类');
for(const kind of kinds){
  const table=rules.fixed[kind];
  if(!Array.isArray(table)||table.length!==3||table.some((row,i)=>!Array.isArray(row)||row.length!==3||row[i]!==1||!row.every(positive))) errors.push('无效固定倍率 '+kind);
}
for(const key of Object.keys(rules.roles)) if(!kinds.includes(rules.categories[key])) errors.push('定位缺少受击类别 '+key);
for(const key of Object.keys(rules.categories)) if(!Object.hasOwn(rules.roles,key)) errors.push('无效定位 '+key);
console.log(JSON.stringify({mapped:registered.size,excluded:Object.keys(rules.excluded).length,errors},null,2));
if(errors.length) process.exitCode=1;
