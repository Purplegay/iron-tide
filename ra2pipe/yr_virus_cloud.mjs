// node ra2pipe/yr_virus_cloud.mjs <retail YR directory> <Godot project>
import fs from 'node:fs';
import path from 'node:path';
import { YrSource, sha256 } from './lib/yr_source.mjs';
import { parseIni, getSec, numOf } from './lib/ini.mjs';
import { decodeShp, decodePal, montageIndexed, encodePngIndexed } from './art_lib.mjs';
const [game, project] = process.argv.slice(2);
if (!game || !project) throw Error('Supply both directories');
const source = new YrSource(game), provenance = {};
function read(id) {
  const f = source.read(id);
  if (!f) throw Error(`Missing ${id}`);
  provenance[id] = {source:f.source, sha256:sha256(f.data)};
  return f.data;
}
const rules = parseIni(read('rulesmd.ini').toString('latin1'));
const art = parseIni(read('artmd.ini').toString('latin1'));
const sec = (doc,id) => Object.fromEntries(getSec(doc,id)?.keys || []);
const death = sec(art,'VIRUSD'), active = sec(rules,death.spawnsparticle), tail = sec(rules,active.nextparticle);
const wh = sec(rules,active.warhead);
if (active.image !== 'TXGASG' || tail.image !== active.image || active.warhead !== 'VirusGas') throw Error('Unexpected source chain');
const pal = decodePal(read('anim.pal'));
const out = path.join(project,'assets/ra2/fx');
for (const [id,fps] of [['VIRUSD',Number(death.rate || 900)/60],['TXGASG',15/Number(active.stateaiadvance)]]) {
  const shp = decodeShp(read(id.toLowerCase()+'.shp')), sheet = montageIndexed(shp,8);
  fs.writeFileSync(path.join(out,id+'.png'),encodePngIndexed(sheet.width,sheet.height,sheet.indices,pal));
  fs.writeFileSync(path.join(out,id+'.json'),JSON.stringify({id,cell:[shp.width,shp.height],count:shp.frames.length,rects:sheet.rects,fps,provenance})+'\n');
}
const armor = ['none','flak','plate','light','medium','heavy','wood','steel','concrete','special_1','special_2'];
const raw = wh.verses.split(',').map(x=>parseFloat(x)/100);
fs.writeFileSync(path.join(project,'data/yr_virus_cloud.json'), JSON.stringify({provenance,death,active,tail,warhead:{verses:Object.fromEntries(armor.map((x,i)=>[x,raw[i]])),inf_death:Number(wh.infdeath),cell_spread:Number(wh.cellspread),prone_damage:numOf(wh.pronedamage,1),extra:{ProneDamage:wh.pronedamage,PercentAtMax:wh.percentatmax,Poison:wh.poison}}}, null,2)+'\n');
