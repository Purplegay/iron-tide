// Export retail [Smudge] overlay PNGs for SOV01, SOV07, and ALL07.
import fs from 'node:fs';
import path from 'node:path';
import {createHash} from 'node:crypto';
import {parseIni} from '../../ra2pipe/lib/ini.mjs';
import {YrSource} from '../../ra2pipe/lib/yr_source.mjs';
import {decodeShp,decodePal,encodePng} from '../../ra2pipe/art_lib.mjs';
import {theaterReader} from './theater_shapes.mjs';

const game = process.argv[2] || 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Command & Conquer Red Alert II';
const src = new YrSource(game);

const SPECS = [
  {
    id: 'yr_sov01',
    mapPath: '.validation/three-trigger-ai-19/sov01umd.map',
    layoutPath: 'data/maps/yr_sov01.json',
    output: 'assets/maps/yr/yr_sov01_smudges.png',
    theater: 'NEWURBAN',
    pal: 'isoubn.pal',
    ext: '.ubn',
    origin: [10, 190],
  },
  {
    id: 'yr_sov07',
    mapPath: '.validation/three-trigger-ai-19/sov07umd.map',
    layoutPath: 'data/maps/yr_sov07.json',
    output: 'assets/maps/yr/yr_sov07_smudges.png',
    theater: 'TEMPERATE',
    pal: 'isotem.pal',
    ext: '.tem',
    origin: [11, 201],
  },
  {
    id: 'yr_all07smd',
    mapPath: '.validation/allied-ends-20261126/source/all07smd.map.map',
    layoutPath: 'data/maps/yr_all07smd.json',
    output: 'assets/maps/yr/yr_all07smd_smudges.png',
    theater: 'SNOW',
    pal: 'isosno.pal',
    ext: '.sno',
    origin: null, // read layout.retail_origin
  },
];

for (const spec of SPECS) {
  const raw = fs.readFileSync(spec.mapPath);
  const layout = JSON.parse(fs.readFileSync(spec.layoutPath, 'utf8'));
  const sha = createHash('sha256').update(raw).digest('hex');
  if (sha !== layout.sha256) throw Error(`SHA mismatch for ${spec.id}: ${sha} vs ${layout.sha256}`);
  const origin = spec.origin ?? layout.retail_origin;
  const map = parseIni(raw.toString('latin1'));
  const theater = theaterReader(src, spec.theater);
  const pal = decodePal(src.read(spec.pal).data);
  const cell = 24;
  const width = layout.side * cell;
  const pixels = Buffer.alloc(width * width * 4);
  const tiles = new Map(layout.cells.map(([u, v, , z]) => [u + ',' + v, z]));
  const cache = new Map();
  const lighting = Object.fromEntries(map.get('lighting').keys);
  let total = 0, drawn = 0;
  const smudgeSec = map.get('smudge');
  if (smudgeSec) {
    for (const entry of smudgeSec.keys.values()) {
      total++;
      const [type, x, y, frame] = entry.split(',');
      const u = origin[1] - Number(y);
      const v = Number(x) - origin[0];
      if (!tiles.has(u + ',' + v)) continue;
      if (!cache.has(type)) {
        const shp = theater.read(type + spec.ext) ?? theater.read(type + '.shp') ?? src.read(type + '.shp');
        if (!shp) throw Error(`Missing ${spec.theater} smudge ${type}`);
        cache.set(type, decodeShp(shp.data));
      }
      const shp = cache.get(type);
      const f = shp.frames[Number(frame)];
      if (!f) throw Error(`Invalid smudge frame ${entry}`);
      for (let dy = -2 * cell; dy < 2 * cell; dy++) {
        for (let dx = -2 * cell; dx < 2 * cell; dx++) {
          const sx = Math.floor(shp.width / 2 + 30 * (dx + dy + 1) / cell) - f.x;
          const sy = Math.floor(shp.height / 2 + 15 + 15 * (dy - dx) / cell) - f.y;
          if (sx < 0 || sy < 0 || sx >= f.w || sy >= f.h) continue;
          const col = f.data[sy * f.w + sx];
          if (!col) continue;
          const px = (u + 0.5) * cell + dx;
          const py = (v + 0.5) * cell + dy;
          if (px < 0 || py < 0 || px >= width || py >= width) continue;
          const z = tiles.get(Math.floor(px / cell) + ',' + Math.floor(py / cell)) ?? 0;
          const light = Number(lighting.ambient) + Number(lighting.ground) + (z - 1) * Number(lighting.level);
          const offset = (py * width + px) * 4;
          for (const [i, key] of ['red', 'green', 'blue'].entries()) {
            pixels[offset + i] = Math.min(255, Math.round(pal[col * 4 + i] * Number(lighting[key]) * light));
          }
          pixels[offset + 3] = 255;
        }
      }
      drawn++;
    }
  }
  fs.writeFileSync(spec.output, encodePng(width, width, pixels));
  console.log(`${spec.id}: ${drawn}/${total} smudges drawn (${cache.size} types) -> ${spec.output} (${width}x${width})`);
}
