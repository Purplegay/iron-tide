// 用靶场完整射击周期重放固定集火。保留连射、弹匣和装填，不模拟移动、地形和经济补兵。
import {readFileSync} from 'node:fs';
import assert from 'node:assert/strict';
const read = p => JSON.parse(readFileSync(p,'utf8').replace(/^\uFEFF/,''));
const lanes = read(process.argv[2]);
const budgets = [5000,10000,20000];
const rows = [];
// 可指定独立首发样本区间。默认继续使用原 200 场。
const trials = Number(process.argv[3] ?? 200);
const offset = Number(process.argv[4] ?? 0);
assert(Number.isSafeInteger(trials) && trials>0 && Number.isSafeInteger(offset) && offset>=0 && trials+offset<=1000000,"无效模拟样本区间");
function trace(a,b,period) {
  const {events,hp,cost,build,ttk} = lanes[a+'/'+b];
  assert(events.length && hp>0 && cost>0 && build>0,a+'/'+b);
  const first = events[0][0];
  const cycle = events.filter(([t])=>t<first+period).map(([t,d])=>[t-first,d]);
  assert.equal(events[cycle.length][0]-first,period,a+' 实发周期漂移');
  // 若后续轮次还穿插不同装填时钟的副武器，按完整观测窗口回放。
  const periodic=events.every(([t,d],i)=>Math.abs(t-first-cycle[i%cycle.length][0]-Math.floor(i/cycle.length)*period)<=1 && Math.abs(d-cycle[i%cycle.length][1])<1e-5);
  if(!periodic) return {cycle:events.map(([t,d])=>[t-first,d]),period:2160,hp,cost,build,ttk};
  return {cycle,period,hp,cost,build,ttk};
}
function wins(pair,budget) {
  let victories=0;
  for(let sample=0;sample<trials;sample++){
    let seed=48271*(offset+sample+31);
    const hp=pair.map(p=>p.hp);
    const armies=pair.map(p=>Array.from({length:Math.floor(budget/p.cost)},()=>{
      seed=seed*16807%2147483647;
      const phase=seed/2147483647*p.period;
      let i=p.cycle.findIndex(([t])=>t>=phase);
      if(i<0)return {time:p.period-phase,i:0};
      return {time:p.cycle[i][0]-phase,i};
    }));
    for(let steps=0;armies[0].length && armies[1].length;steps++){
      assert(steps<100000,'固定集火超时');
      let s=0,unit=armies[0][0];
      for(let side=0;side<2;side++)for(const u of armies[side])if(u.time<unit.time){unit=u;s=side}
      const {cycle,period}=pair[s], [t,damage]=cycle[unit.i];
      unit.i=(unit.i+1)%cycle.length;
      unit.time+=unit.i===0?period-t:cycle[unit.i][0]-t;
      hp[s]-=damage;
      if(hp[s]<=1e-6){hp[s]=pair[s].hp;armies[1-s].pop()}
    }
    if(armies[0].length) victories++;
  }
  return victories;
}
// 仅用于校验靶场样本，60 Hz 实测周期与游戏倍率配置分离。
const samples=[
  [['HTNK','R3S_HAMMER','C4GDI_HUNTER'],[130,48,180]],
  [['APOC','R3APOC','C4GDI_MAMMOTH'],[160,138,226]],
  [['E1','R3S_CONS','C4GDI_ENFORCER'],[40,42,297]],
  [['FV','R3S_SICKLE','C4GDI_BULLDOG'],[100,120,451]],
  [['DEST','R3S_RAY'],[220,105]]
];
for(const [ids,periods] of samples){
  for(let i=0;i<ids.length;i++)for(let j=i+1;j<ids.length;j++){
    const a=ids[i],b=ids[j];
    const pair=[trace(a,b,periods[i]),trace(b,a,periods[j])];
    const times=pair.map(p=>+p.ttk.toFixed(2));
    const gap=times.every(x=>x>0)?+(100*(Math.max(...times)/Math.min(...times)-1)).toFixed(1):null;
    const scores=budgets.map(v=>wins(pair,v)*100/trials);
    rows.push({a,b,cost:pair.map(p=>p.cost),build:pair.map(p=>p.build),times,gap,scores});
  }
}
console.log(JSON.stringify({trials,offset,budgets,rows,within:rows.flatMap(r=>r.scores).filter(v=>v>=40&&v<=60).length}));

