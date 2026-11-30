// Bake the retail YR ground smudge shapes, not explosion sprites or terrain tiles.
import fs from 'node:fs';
import path from 'node:path';
import {YrSource, sha256} from '../../ra2pipe/lib/yr_source.mjs';
import {parseIni} from '../../ra2pipe/lib/ini.mjs';
import {decodeShp, decodePal, encodePng} from '../../ra2pipe/art_lib.mjs';
import {theaterReader} from './theater_shapes.mjs';

const [install, output] = process.argv.slice(2);
if (!install || !output) throw Error('Usage: node tools/export_building_craters.mjs <YR install> <output directory>');
const source = new YrSource(install);
const rules = source.read('rulesmd.ini');
const ini = parseIni(rules.data.toString('latin1'));
const ids = [...ini.get('smudgetypes').keys.values()].filter(id => /^CRATER\d\d$/.test(id) && ini.get(id.toLowerCase()).keys.get('crater') === 'yes');
if (ids.length !== 12) throw Error('Unexpected retail crater catalog');
const manifest = {rules: sha256(rules.data), cell: [112, 80], origin: [44, 24], columns: 4, small: 10, large: 2, theaters: {}};
const [w, h] = manifest.cell;
const [ox, oy] = manifest.origin;
fs.mkdirSync(output, {recursive: true});
for (const [theater, suffix] of Object.entries({TEMPERATE:'tem', SNOW:'sno', URBAN:'urb', NEWURBAN:'ubn', DESERT:'des', LUNAR:'lun'})) {
  const logger = console.log;
  let reader;
  try { console.log = () => {}; reader = theaterReader(source, theater); } finally { console.log = logger; }
  const palette = source.read(`iso${suffix}.pal`);
  const pal = decodePal(palette.data);
  const width = w * manifest.columns, height = h * 3;
  const pixels = Buffer.alloc(width * height * 4);
  manifest.theaters[theater] = {palette: sha256(palette.data), shapes: {}};
  for (const [i, id] of ids.entries()) {
    const hit = reader.read(`${id.toLowerCase()}.${suffix}`);
    if (!hit) throw Error(`${theater} missing ${id}`);
    const shp = decodeShp(hit.data);
    const frame = shp.frames[0];
    manifest.theaters[theater].shapes[id] = {source: hit.source, sha256: sha256(hit.data)};
    const column = (i % manifest.columns) * w, row = Math.floor(i / manifest.columns) * h;
    for (let y = 0; y < frame.h; y++) for (let x = 0; x < frame.w; x++) {
      const idx = frame.data[y * frame.w + x];
      if (!idx) continue;
      // Retail SHP is the projection of a ground tile; its center is h/2+15.
      const dx = frame.x + x - shp.width / 2 + ox, dy = frame.y + y - shp.height / 2 - 15 + oy;
      if (dx < 0 || dy < 0 || dx >= w || dy >= h) throw Error(`Clipped ${theater} ${id}: ${dx},${dy}`);
      pixels.set(pal.subarray(idx * 4, idx * 4 + 4), ((row + dy) * width + column + dx) * 4);
    }
  }
  fs.writeFileSync(path.join(output, `craters_${suffix}.png`), encodePng(width, height, pixels));
}
fs.writeFileSync(path.join(output, 'source.json'), JSON.stringify(manifest, null, 2) + '\n');
