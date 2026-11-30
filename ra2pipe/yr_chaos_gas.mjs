// Usage: node ra2pipe/yr_chaos_gas.mjs <installed YR> <Godot project>
import fs from 'node:fs';
import path from 'node:path';
import { YrSource, sha256 } from './lib/yr_source.mjs';
import { parseIni, getSec } from './lib/ini.mjs';
import { decodeShp, decodePal, montageIndexed, encodePngIndexed } from './art_lib.mjs';

const [game, project] = process.argv.slice(2);
if (!game || !project) throw Error('Supply the installed YR and Godot project paths');
const source = new YrSource(game);
const provenance = {};
function read(name) {
  const entry = source.read(name);
  if (!entry) throw Error(`Missing ${name}`);
  provenance[name] = { source: entry.source, sha256: sha256(entry.data) };
  return entry.data;
}
const section = (ini, id) => Object.fromEntries(getSec(ini, id)?.keys || []);
const rules = parseIni(read('rulesmd.ini').toString('latin1'));
const art = parseIni(read('artmd.ini').toString('latin1'));
const weapon = section(rules, 'ChaosAttack');
const id = section(rules, weapon.warhead).animlist?.toUpperCase();
if (id !== 'CDGAS' || weapon.areafire?.toLowerCase() !== 'yes') throw Error('Unexpected ChaosAttack mapping');
const anim = section(art, id);
const rate = Number(anim.rate);
if (!(rate > 0) || anim.translucent?.toLowerCase() !== 'no') throw Error('Unexpected CDGAS playback rule');
const shp = decodeShp(read(`${id.toLowerCase()}.shp`));
const pal = decodePal(read('anim.pal'));
const sheet = montageIndexed(shp, 8);
const out = path.join(project, 'assets', 'ra2', 'fx');
fs.writeFileSync(path.join(out, `${id}.png`), encodePngIndexed(sheet.width, sheet.height, sheet.indices, pal));
fs.writeFileSync(path.join(out, `${id}.json`), JSON.stringify({
  id, provenance, palette: 'ANIM.PAL', cell: [shp.width, shp.height], count: shp.frames.length,
  rects: sheet.rects, fps: rate / 60, rate, translucent: false, flat: anim.flat?.toLowerCase() === 'true',
}) + '\n');
