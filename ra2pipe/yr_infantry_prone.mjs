// node ra2pipe/yr_infantry_prone.mjs <Steam YR directory> <Godot project>
import fs from 'node:fs';
import path from 'node:path';
import { YrSource, sha256 } from './lib/yr_source.mjs';
import { parseIni, getSec, listSection } from './lib/ini.mjs';
import { decodeShp } from './art_lib.mjs';

const [game, project] = process.argv.slice(2);
if (!game || !project) throw Error('Supply both directories');
const source = new YrSource(game);
const provenance = {};
function read(name) {
  const file = source.read(name);
  if (!file) throw Error(`Missing ${name}`);
  provenance[name] = { source: file.source, sha256: sha256(file.data) };
  return file.data;
}
const rules = parseIni(read('rulesmd.ini').toString('latin1'));
const art = parseIni(read('artmd.ini').toString('latin1'));
const sec = (doc, id) => getSec(doc, id)?.keys ?? new Map();
const local = path.join(project, 'assets/ra2/shp');
const units = {};
for (const { id } of listSection(rules, 'InfantryTypes')) {
  // Iron Tide uses DOG for the Allied sprite and SOV_DOG for the Soviet sprite.
  const atlas = id === 'DOG' ? 'SOV_DOG' : id === 'ADOG' ? 'DOG' : id;
  const metadata = path.join(local, `${atlas}.json`);
  const rulesRow = sec(rules, id);
  const image = rulesRow.get('image') ?? id;
  const artRow = sec(art, image);
  const seq = artRow.get('sequence');
  const actions = sec(art, seq);
  const row = units[atlas] = {
    retail_id: id, image, sequence: seq ?? '',
    fearless: rulesRow.get('fearless') === 'yes', fraidycat: rulesRow.get('fraidycat') === 'yes',
    crawls: artRow.get('crawls') !== 'no',
  };
  if (!fs.existsSync(metadata) || row.fearless || row.fraidycat) continue;
  const sheet = JSON.parse(fs.readFileSync(metadata, 'utf8'));
  if (sheet.image?.toUpperCase() !== image.toUpperCase()) continue;
  const clips = {};
  for (const name of ['Down', 'Prone', 'Crawl', 'Up', 'FireProne']) {
    const value = actions.get(name.toLowerCase());
    if (!value) continue;
    const [start, per, stride] = value.split(',').slice(0, 3).map(Number);
    if (per <= 0 || !Number.isInteger(start) || !Number.isInteger(per) || !Number.isInteger(stride)) continue;
    // Single-frame, zero-offset placeholders don't describe a change of stance.
    if (per === 1 && start === 0 && stride <= 1) continue;
    const facings = stride > 0 ? 8 : 1;
    clips[name] = { start, per, stride, facings };
  }
  if (!['Prone','Crawl'].every(name => clips[name]?.facings === 8)) continue;
  const atlasBodyCount = sheet.shadow ? sheet.count / 2 : sheet.count;
  // YURIX's directional transition ranges overlap its shared hover animation
  // and its last Up directions point into the shadow bank. Keep the usable
  // Prone/Crawl/FireProne clips; switch pose without an invalid transition.
  if (id === 'YURIPR') {
    delete clips.Down;
    delete clips.Up;
    row.art_gap = 'Down/Up overlap deploy, cheer or shadow frames';
  }
  const exceedsAtlas = Object.values(clips).some(({ start, per, stride, facings }) => start + (facings - 1) * stride + per > atlasBodyCount);
  if (exceedsAtlas) throw Error(`${atlas} retail sequence exceeds visible atlas frames`);
  const raw = source.read(`${image.toLowerCase()}.shp`);
  if (!raw) throw Error(`Missing retail art for ${atlas} (${image})`);
  const shp = decodeShp(raw.data);
  const bodyCount = Math.min(shp.frames.length, sheet.shadow ? sheet.count / 2 : sheet.count);
  for (const [name, { start, per, stride, facings }] of Object.entries(clips)) {
    for (let facing = 0; facing < facings; ++facing) for (let phase = 0; phase < per; ++phase) {
      const frame = start + facing * stride + phase;
      if (frame >= bodyCount || !sheet.rects[frame] || !shp.frames[frame]?.data?.some(index => index !== 0)) {
        throw Error(`${atlas} ${name} frame ${frame} missing body pixels`);
      }
    }
  }
  row.clips = clips;
  row.shp_sha256 = sha256(raw.data);
}
fs.writeFileSync(path.join(project, 'data/yr_infantry_prone.json'), JSON.stringify({ provenance, units }, null, 2) + '\n');
console.log(`${Object.keys(units).length} retail infantry definitions; ${Object.values(units).filter(x=>x.clips).length} backed by usable imported stance art`);
