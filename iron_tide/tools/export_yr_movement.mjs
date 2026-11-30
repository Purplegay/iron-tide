// Read-only retail input; regenerate from the installed copy, not rules.ini.
import fs from 'node:fs';
import { fileURLToPath } from 'node:url';
import { YrSource, sha256 } from '../../ra2pipe/lib/yr_source.mjs';
import { parseIni, listSection } from '../../ra2pipe/lib/ini.mjs';
import { DataStream, MixEntry, MixFile } from '../../tools/ra2bundle.mjs';

const [game, out = fileURLToPath(new URL('../data/yr_movement.json', import.meta.url))] = process.argv.slice(2);
if (!game) throw Error('Usage: node tools/export_yr_movement.mjs GAME_DIR [OUTPUT]');
const source = new YrSource(game);
const raw = source.read('rulesmd.ini');
const parse = data => parseIni(data.toString('latin1'));
const ini = parse(raw.data);
const locomotors = Object.fromEntries(Object.entries({
  '4A582741':'drive', '4A582742':'hover', '4A582744':'foot', '4A582746':'winged', '4A582747':'chrono',
  '92612C46':'jumpjet', 'B7B49766':'missile', '2BEA74E1':'ship',
}));
const fields = ['speed','locomotor','speedtype','crusher','consideredaircraft','jumpjetspeed','jumpjetaccel'];
function profile(keys, kind) {
  const locomotor = locomotors[keys.get('locomotor')?.slice(1,9).toUpperCase()];
  if (!locomotor || !keys.has('speed')) return null;
  const speed = Number(keys.get('speed'));
  if (!Number.isFinite(speed) || speed < 0) throw Error('Invalid retail Speed');
  const speedType = keys.get('speedtype')?.toLowerCase() || ({foot:'foot', ship:'float', hover:'hover', winged:'winged', jumpjet:'winged', missile:'winged'})[locomotor] ||
    (kind === 'aircraft' || /^(yes|true|1)$/i.test(keys.get('consideredaircraft')) ? 'winged' : kind === 'infantry' ? 'foot' : /^(yes|true|1)$/i.test(keys.get('crusher')) ? 'track' : 'wheel');
  const result = {speed, locomotor, type:speedType};
  if (locomotor === 'jumpjet') {
    result.jump_speed = Number(keys.get('jumpjetspeed') ?? 14);
    result.jump_accel = Number(keys.get('jumpjetaccel') ?? 2);
  }
  return result;
}
const types = new Map();
for (const kind of ['infantry','vehicle','aircraft']) for (const {id} of listSection(ini, kind + 'Types')) types.set(id.toUpperCase(),kind);
const units = {};
for (const [id,kind] of [...types].sort()) {
  const entry = profile(ini.get(id.toLowerCase())?.keys ?? new Map(), kind);
  if (entry) units[id] = entry;
}
const terrain = {};
for (const name of ['clear','road','rough','water','beach','railroad','rock','ice','weeds','tiberium','wall','tunnel']) {
  terrain[name] = Object.fromEntries([...ini.get(name).keys].filter(([,v])=>/^\d+%$/.test(v)).map(([k,v])=>[k,Number.parseInt(v)/100]));
}
const mapArchives = new Map();
function openArchive(name) {
  if (mapArchives.has(name)) return mapArchives.get(name);
  const {data} = source.loose(name);
  const log = console.log;
  let mix;
  try { console.log = ()=>{}; mix = new MixFile(new DataStream(new DataView(data.buffer,data.byteOffset,data.byteLength))); }
  finally { console.log = log; }
  const value = {data,mix};
  mapArchives.set(name,value);
  return value;
}
const local = fileURLToPath(new URL('../data/maps/', import.meta.url));
const map_profiles = {}, map_sources = {};
for (const file of fs.readdirSync(local).filter(f=>f.startsWith('yr_') && f.endsWith('.json')).sort()) {
  const row = JSON.parse(fs.readFileSync(local+file));
  if (!row.cells || !row.archive) continue;
  let hit = null;
  const container = row.container || row.archive;
  const archive = openArchive(container);
  const hashes = row.container && row.archive.includes('.') ? [MixEntry.hashFilename(row.archive.toUpperCase()) >>> 0] : archive.mix.getEntryHashes();
  for (const hash of hashes) {
    const entry = archive.mix.getEntry(hash);
    if (!entry) continue;
    const start = archive.mix.getDataStart()+entry.offset;
    const data = archive.data.subarray(start,start+entry.length);
    if (sha256(data) === row.sha256) { hit = {data, source:container+' > 0x'+(hash >>> 0).toString(16)}; break; }
  }
  if (!hit || sha256(hit.data)!==row.sha256) throw Error('Could not verify source for '+file);
  map_sources[row.id] = {source:hit.source,sha256:row.sha256};
  const map = parse(hit.data);
  const overrides = {};
  for (const [id,kind] of [...types].sort()) {
    const changes = map.get(id.toLowerCase())?.keys;
    if (!changes || !fields.some(key=>changes.has(key))) continue;
    const keys = new Map(ini.get(id.toLowerCase())?.keys);
    for (const key of fields) if (changes.has(key)) keys.set(key,changes.get(key));
    const entry = profile(keys,kind);
    if (entry && JSON.stringify(entry)!==JSON.stringify(units[id])) overrides[id] = entry;
  }
  if (Object.keys(overrides).length) map_profiles[row.id] = overrides;
}
const result = {source:raw.source, sha256:sha256(raw.data), units, terrain, map_sources, map_profiles};
const text = JSON.stringify(result,null,2)+'\n';
fs.writeFileSync(out,text);
console.log(`${Object.keys(units).length} retail profiles; ${Object.keys(map_sources).length} maps; overrides:`,Object.fromEntries(Object.entries(map_profiles).map(([key,value])=>[key,Object.keys(value)])));
