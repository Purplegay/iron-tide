// Re-palette only the 4th (rubble, index 3) frame of LeaveRubble building sheets
// using the retail theater ISO palette (iso*.pal), preserving frames 0..2 and shadow frames pixel-identically.
// Usage: node ra2pipe/fix_rubble_palettes.mjs "<RA2/YR game directory>"
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { YrSource } from './lib/yr_source.mjs';
import { parseIni } from './lib/ini.mjs';
import { decodeShp, decodePal, montageIndexed, encodePng, encodePngIndexed } from './art_lib.mjs';
import { decodePng, scaleFrame } from './shp_detail_lib.mjs';
import { theaterReader } from '../iron_tide/tools/theater_shapes.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const PROJECT = path.join(ROOT, 'iron_tide');
const gameDir = process.argv[2];
if (!gameDir) {
  console.error('Usage: node ra2pipe/fix_rubble_palettes.mjs "<RA2/YR game directory>"');
  process.exit(1);
}

const origLog = console.log;
console.log = () => {};
const src = new YrSource(gameDir);
const rules = parseIni(src.read('rulesmd.ini').data.toString('latin1'));
const THEATERS = [
  ['NEWURBAN', 'ubn'],
  ['URBAN', 'urb'],
  ['TEMPERATE', 'tem'],
  ['SNOW', 'sno'],
  ['DESERT', 'des'],
  ['LUNAR', 'lun'],
];
const readers = {};
const isoPals = {};
for (const [th, suf] of THEATERS) {
  readers[th] = theaterReader(src, th);
  const palHit = readers[th].read(`iso${suf}.pal`) || src.read(`iso${suf}.pal`);
  if (!palHit) throw new Error(`Missing iso${suf}.pal`);
  isoPals[th] = decodePal(palHit.data);
}
console.log = origLog;

const rulesRubble = new Set();
for (const [secName, sec] of rules.entries()) {
  const kv = Object.fromEntries(sec.keys);
  if (/^(yes|true)$/i.test(String(kv.leaverubble || ''))) rulesRubble.add(secName.toUpperCase());
}

// CAEUR1's retail 4th frame was authored with unittem.pal; CATRAN03 is already low-sat normal.
const SKIP_IDS = new Set(['CAEUR1', 'CATRAN03']);

function inferTheater(sourceStr, filePath) {
  const s = (sourceStr + ' ' + filePath).toLowerCase();
  if (s.includes('allied_finale') || s.includes('isosno') || s.includes('snow')) return 'SNOW';
  if (s.includes('isoubn') || s.includes('newurban') || s.includes('all01_')) return 'NEWURBAN';
  if (s.includes('isotem') || s.includes('temperat')) return 'TEMPERATE';
  if (s.includes('isourb') || s.includes('urban')) return 'URBAN';
  if (s.includes('isodes') || s.includes('desert')) return 'DESERT';
  if (s.includes('isolun') || s.includes('lunar')) return 'LUNAR';
  // Flat CAHOSP.SHP in assets/ra2/shp is the snow hospital.
  if (s.includes('cahosp')) return 'SNOW';
  return 'NEWURBAN';
}

function findShp(image, preferredTheater) {
  const order = [preferredTheater, 'NEWURBAN', 'URBAN', 'TEMPERATE', 'SNOW', 'DESERT', 'LUNAR'];
  for (const th of new Set(order)) {
    const hit = readers[th].shape(image) || readers[th].read(image + '.shp');
    if (hit) return { hit, theater: th };
  }
  const direct = src.read(image + '.shp');
  if (direct) return { hit: direct, theater: preferredTheater };
  return null;
}

function walkJsons(dir, out = []) {
  if (!fs.existsSync(dir)) return out;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) walkJsons(p, out);
    else if (e.name.endsWith('.json')) out.push(p);
  }
  return out;
}

const targets = [
  ...walkJsons(path.join(PROJECT, 'assets/ra2/shp')),
  ...walkJsons(path.join(PROJECT, 'assets/maps/yr/allied_finale')),
];

const updatedShpIds = [];
const updatedFinale = [];

for (const jf of targets) {
  let meta;
  try { meta = JSON.parse(fs.readFileSync(jf, 'utf8')); } catch { continue; }
  if (!meta || !Array.isArray(meta.rects) || !meta.count) continue;
  const id = String(meta.id || path.basename(jf, '.json')).toUpperCase();
  const baseId = id.replace(/^ALL01_/, '').replace(/^(TEMPERATE|SNOW|URBAN|NEWURBAN|DESERT|LUNAR)_/, '');
  const image = String(meta.image || baseId).toUpperCase();
  if (!rulesRubble.has(baseId) && !rulesRubble.has(id) && !rulesRubble.has(image)) continue;
  if (SKIP_IDS.has(baseId) || SKIP_IDS.has(id)) continue;

  const pf = jf.replace(/\.json$/, '.png');
  if (!fs.existsSync(pf)) continue;
  if (meta.count < 8 && !(meta.count === 4 && baseId === 'CAHOSP')) continue;
  if (!meta.rects[3]) continue;

  const preferredTheater = inferTheater(String(meta.source || ''), pf);
  const resolved = findShp(image, preferredTheater);
  if (!resolved) {
    console.warn(`WARN: cannot find retail SHP for ${id} (${image})`);
    continue;
  }

  const shp = decodeShp(resolved.hit.data);
  if (shp.frames.length < 4) continue;
  const rect = meta.rects[3];
  if (shp.width !== rect.w || shp.height !== rect.h) {
    console.warn(`WARN: cell size mismatch for ${id}: shp=${shp.width}x${shp.height} rect=${rect.w}x${rect.h}`);
    continue;
  }

  const pal = isoPals[preferredTheater] || isoPals[resolved.theater];
  const img = decodePng(fs.readFileSync(pf));
  const f3 = shp.frames[3];
  const outRgba = new Uint8Array(img.rgba); // preserve all other frames byte-for-byte

  // Clear rect[3] and write ISO-paletted frame 3
  for (let y = 0; y < rect.h; y++) {
    const dstRow = ((rect.y + y) * img.width + rect.x) * 4;
    outRgba.fill(0, dstRow, dstRow + rect.w * 4);
  }
  for (let fy = 0; fy < f3.h; fy++) {
    const dy = f3.y + fy;
    if (dy < 0 || dy >= rect.h) continue;
    for (let fx = 0; fx < f3.w; fx++) {
      const dx = f3.x + fx;
      if (dx < 0 || dx >= rect.w) continue;
      const idx = f3.data[fy * f3.w + fx];
      if (!idx) continue;
      const dst = ((rect.y + dy) * img.width + (rect.x + dx)) * 4;
      outRgba[dst] = pal[idx * 4];
      outRgba[dst + 1] = pal[idx * 4 + 1];
      outRgba[dst + 2] = pal[idx * 4 + 2];
      outRgba[dst + 3] = 255;
    }
  }

  // Verify non-rubble frames stayed 100% identical
  for (let i = 0; i < meta.rects.length; i++) {
    if (i === 3) continue;
    const r = meta.rects[i];
    for (let y = r.y; y < r.y + r.h; y++) {
      for (let x = r.x; x < r.x + r.w; x++) {
        const at = (y * img.width + x) * 4;
        if (outRgba[at] !== img.rgba[at] || outRgba[at + 1] !== img.rgba[at + 1] ||
            outRgba[at + 2] !== img.rgba[at + 2] || outRgba[at + 3] !== img.rgba[at + 3]) {
          throw new Error(`Unexpected pixel change outside frame 3 in ${pf}`);
        }
      }
    }
  }

  fs.writeFileSync(pf, encodePng(img.width, img.height, outRgba));
  const rel = path.relative(path.join(PROJECT, 'assets/ra2/shp'), pf);
  if (!rel.startsWith('..')) {
    updatedShpIds.push(rel.replace(/\\/g, '/').slice(0, -4));
  } else {
    updatedFinale.push({ pf, width: img.width, height: img.height, rgba: outRgba });
  }
}

// Re-bake full-atlas 2x detail for allied_finale files that already have *_detail.png
for (const item of updatedFinale) {
  const detailPath = item.pf.replace(/\.png$/, '_detail.png');
  if (!fs.existsSync(detailPath)) continue;
  const fullImg = { width: item.width, height: item.height, rgba: item.rgba };
  const W = item.width * 2, H = item.height * 2;
  const out = new Uint8Array(W * H * 4);
  const pixel = (u, v) => {
    u = Math.max(0, Math.min(item.width - 1, u));
    v = Math.max(0, Math.min(item.height - 1, v));
    const at = (v * item.width + u) * 4;
    return ((fullImg.rgba[at] << 24) | (fullImg.rgba[at + 1] << 16) | (fullImg.rgba[at + 2] << 8) | fullImg.rgba[at + 3]) >>> 0;
  };
  for (let v = 0; v < item.height; v++) {
    for (let u = 0; u < item.width; u++) {
      const center = pixel(u, v);
      if (!(center & 255)) continue;
      const north = pixel(u, v - 1), south = pixel(u, v + 1), west = pixel(u - 1, v), east = pixel(u + 1, v);
      const colors = [center, center, center, center];
      if (north !== south && west !== east) {
        if (west === north) colors[0] = west;
        if (north === east) colors[1] = east;
        if (west === south) colors[2] = west;
        if (south === east) colors[3] = east;
      }
      for (let q = 0; q < 4; q++) {
        const n = colors[q];
        const at = ((v * 2 + (q >> 1)) * W + (u * 2 + (q & 1))) * 4;
        out.set([n >>> 24, (n >>> 16) & 255, (n >>> 8) & 255, n & 255], at);
      }
    }
  }
  fs.writeFileSync(detailPath, encodePng(W, H, out));
  console.log(`Updated allied_finale detail: ${path.basename(detailPath)}`);
}

// Complete CAOILD_RUBBLE_<theater>.png for all 6 retail theaters (tem, sno, urb, ubn, des, lun)
const oilShp = decodeShp(src.read('CUOILD.shp').data);
const oilRubble = montageIndexed(oilShp, 1, [3]);
for (const [th, suf] of THEATERS) {
  const dst = path.join(PROJECT, 'assets/ra2/shp', `CAOILD_RUBBLE_${suf}.png`);
  if (!fs.existsSync(dst)) {
    fs.writeFileSync(dst, encodePngIndexed(oilRubble.width, oilRubble.height, oilRubble.indices, isoPals[th]));
    console.log(`Generated missing ${path.basename(dst)}`);
  }
}

console.log(JSON.stringify({
  updatedShpCount: updatedShpIds.length,
  updatedFinaleCount: updatedFinale.length,
  updatedShpIds,
}, null, 2));
