// Export all retail SOV02SMD (Deja Vu) field, scenery, wall overlays, script triggers, and map AI data.
// Usage: node tools/export_sov02_retail.mjs GAME_DIR
import fs from 'node:fs';
import { createHash } from 'node:crypto';
import { DataStream, MixEntry, MixFile } from '../../tools/ra2bundle.mjs';
import { parseIni } from '../../ra2pipe/lib/ini.mjs';
import { YrSource, sha256 } from '../../ra2pipe/lib/yr_source.mjs';
import { decodeShp, decodePal, frameToRgba, encodePng, montageIndexed, encodePngIndexed } from '../../ra2pipe/art_lib.mjs';
import { decodePng, scaleFrame } from '../../ra2pipe/shp_detail_lib.mjs';
import { theaterReader } from './theater_shapes.mjs';
import { unpackOverlay } from './head_games_overlays.mjs';

const gameDir = process.argv[2] || 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Command & Conquer Red Alert II';
const source = new YrSource(gameDir);
const archive = source.loose('mapsmd03.mix').data;
const origLog = console.log;
let mapsMix;
try { console.log = () => {}; mapsMix = new MixFile(new DataStream(new DataView(archive.buffer, archive.byteOffset, archive.byteLength))); }
finally { console.log = origLog; }

const member = 'sov02smd.map';
const entry = mapsMix.getEntry(MixEntry.hashFilename(member));
if (!entry) throw Error('Missing sov02smd.map in mapsmd03.mix');
const raw = archive.subarray(mapsMix.getDataStart() + entry.offset, mapsMix.getDataStart() + entry.offset + entry.length);
const mapSha = createHash('sha256').update(raw).digest('hex');

const layout = JSON.parse(fs.readFileSync('data/maps/yr_sov02smd.json', 'utf8'));
if (layout.sha256 !== mapSha) throw Error(`SHA mismatch: ${mapSha} vs ${layout.sha256}`);

const [x0, y0] = layout.retail_origin;
const cells = new Set(layout.cells.map(r => `${r[0]},${r[1]}`));
const toUv = (x, y) => [y0 - y + 0.5, x - x0 + 0.5];
const isInside = (u, v) => cells.has(`${Math.floor(u)},${Math.floor(v)}`);

const mapText = raw.toString('latin1');
const map = parseIni(mapText);
const rulesText = source.read('rulesmd.ini').data.toString('latin1');
const rules = parseIni(rulesText);

// 1. Field inventory: structures, units, infantry, waypoints, celltags, wall overlays
const structures = [];
for (const [key, val] of (map.get('structures')?.keys ?? new Map()).entries()) {
  const p = val.split(',');
  // House,Type,Health,X,Y,Facing,Tag,AI Sellable,AI Rebuildable,...
  const house = p[0], id = p[1], hp = Number(p[2]), x = Number(p[3]), y = Number(p[4]);
  const facing = Number(p[5] ?? 0), tag = p[6] || 'None';
  const sellable = p[7] === '1', rebuildable = p[8] === '1';
  const [u, v] = toUv(x, y);
  structures.push([key, house, id, hp, u, v, facing, tag, isInside(u, v), sellable, rebuildable]);
}

const units = [];
for (const [key, val] of (map.get('units')?.keys ?? new Map()).entries()) {
  const p = val.split(',');
  // House,Type,Health,X,Y,Facing,Mission,Tag,...
  const house = p[0], id = p[1], hp = Number(p[2]), x = Number(p[3]), y = Number(p[4]);
  const facing = Number(p[5] ?? 0), order = p[6] || 'Guard', tag = p[7] || 'None';
  const [u, v] = toUv(x, y);
  units.push([key, house, id, hp, u, v, facing, order, tag, isInside(u, v)]);
}

const infantry = [];
for (const [key, val] of (map.get('infantry')?.keys ?? new Map()).entries()) {
  const p = val.split(',');
  // House,Type,Health,X,Y,SubCell,Mission,Facing,Tag,...
  const house = p[0], id = p[1], hp = Number(p[2]), x = Number(p[3]), y = Number(p[4]);
  const subcell = Number(p[5] ?? 0), order = p[6] || 'Guard', facing = Number(p[7] ?? 0), tag = p[8] || 'None';
  const [u, v] = toUv(x, y);
  infantry.push([key, house, id, hp, u, v, facing, order, tag, isInside(u, v), subcell]);
}

// Overlays: GAWALL & GASAND
function rawSection(text, name) {
  const part = text.split(`[${name}]`)[1];
  return part ? part.split(/\n\s*\[/)[0] : '';
}
const overlayTypes = [...rawSection(rulesText, 'OverlayTypes').matchAll(/^\s*(\d+)\s*=\s*([^;\s]+)/gm)].map(m => m[2]);
const plane = name => unpackOverlay(rawSection(mapText, name).trim().split(/\r?\n/).map(l => l.slice(l.indexOf('=') + 1).trim()).join(''));
const ovCodes = plane('OverlayPack'), ovFrames = plane('OverlayDataPack');
const wallOverlays = [];
for (const [u, v] of layout.cells) {
  const idx = v + x0 + (y0 - u) * 512;
  const code = ovCodes[idx];
  if (code === 255) continue;
  const type = overlayTypes[code];
  if (type === 'GAWALL' || type === 'GASAND') {
    wallOverlays.push([u, v, type, ovFrames[idx]]);
  }
}

const waypointsUv = {};
for (const [k, packedStr] of (map.get('waypoints')?.keys ?? new Map()).entries()) {
  const packed = Number(packedStr);
  const x = packed % 1000, y = Math.floor(packed / 1000);
  const [u, v] = toUv(x, y);
  waypointsUv[k] = { id: Number(k), xy: [x, y], uv: [u, v], inside: isInside(u, v) };
}

const celltags = [];
for (const [cellStr, tag] of (map.get('celltags')?.keys ?? new Map()).entries()) {
  const packed = Number(cellStr);
  const x = packed % 1000, y = Math.floor(packed / 1000);
  const [u, v] = toUv(x, y);
  celltags.push({ cell: cellStr, tag: tag.toLowerCase(), xy: [x, y], uv: [u, v], inside: isInside(u, v) });
}

fs.writeFileSync('data/ra2/sov02_field.json', JSON.stringify({
  id: 'yr_sov02smd',
  sha256: mapSha,
  structures,
  units,
  infantry,
  wall_overlays: wallOverlays,
  waypoints: waypointsUv,
  celltags
}, null, 1) + '\n');

// 2. Scenery & Snow Civilian/Special Building Sheets (with 2x detail sheets)
const theater = theaterReader(source, 'SNOW');
const isoPal = decodePal(source.read('isosno.pal').data);
const unitPal = decodePal(theater.palette().data);
const sceneryFolder = 'assets/maps/yr/sov02';
fs.mkdirSync(sceneryFolder, { recursive: true });

const props = [];
const propFiles = {};
const missingArt = [];
for (const [cell, id] of (map.get('terrain')?.keys ?? new Map()).entries()) {
  const p = toUv(Number(cell) % 1000, Math.floor(Number(cell) / 1000));
  if (!isInside(p[0], p[1])) continue;
  if (!propFiles[id]) {
    const hit = theater.read(id + '.sno') || theater.read(id + '.shp') || source.read(id + '.shp');
    if (!hit) { if (!missingArt.includes(id)) missingArt.push(id); continue; }
    const shp = decodeShp(hit.data);
    const frame = shp.frames[0];
    fs.writeFileSync(`${sceneryFolder}/${id}.png`, encodePng(shp.width, shp.height, frameToRgba(frame, isoPal, { canvasW: shp.width, canvasH: shp.height })));
    propFiles[id] = { source: hit.source, sha256: sha256(hit.data) };
  }
  props.push([id, p[0], p[1]]);
}

const sites = {};
const remapSites = new Set(['CALAB', 'CAOUTP', 'CAGEFGL', 'CAGEFGL_A']);
const specialSiteIds = new Set(['CALAB', 'CAOUTP', 'CAGEFGL', 'AMMOCRAT', 'CAARMY01', 'CAARMY03', 'CAARMY04', 'CAEUR04', 'CAEUR1', 'CAEUR2', 'CAFARM01', 'CAFARM02', 'CAFRMB', 'CAMISC01', 'CAMISC02', 'CAMISC03', 'CAMISC05', 'CAMSC11', 'CAPARS07']);

function writeSheet(id, hit, damageFrames) {
  const shp = decodeShp(hit.data);
  const cols = Math.min(8, shp.frames.length);
  const atlas = montageIndexed(shp, cols);
  let shadowStart = Math.floor(shp.frames.length / 2);
  if (shp.frames.length % 2 !== 0 || !shp.frames.slice(shadowStart).every(f => f.data.every(px => px <= 1))) {
    shadowStart = shp.frames.length;
  }
  const palette = Buffer.from(unitPal);
  if (remapSites.has(id)) {
    for (let i = 16; i <= 31; i++) {
      const level = unitPal[i * 4] / 252;
      [87, 168, 255].forEach((val, k) => { palette[i * 4 + k] = Math.round(val * level); });
    }
  }
  const png = encodePngIndexed(atlas.width, atlas.height, atlas.indices, palette);
  const base = `${sceneryFolder}/${id}`;
  fs.writeFileSync(base + '.png', png);
  fs.writeFileSync(base + '.json', JSON.stringify({
    id, source: hit.source, cell: [shp.width, shp.height], cols,
    count: shp.frames.length, rects: atlas.rects, dmg: damageFrames, shadow_start: shadowStart
  }));
  // Always bake 2x detail sheet preserving palette shading & native alpha silhouette
  const image = decodePng(png);
  const w2 = atlas.width * 2, h2 = atlas.height * 2;
  const rgba = new Uint8Array(w2 * h2 * 4);
  for (const rect of atlas.rects) {
    const frame = scaleFrame(image, rect);
    const dx = 2 * (rect.x + frame.crop[0]), dy = 2 * (rect.y + frame.crop[1]);
    for (let row = 0; row < frame.height; row++) {
      rgba.set(frame.rgba.subarray(row * frame.width * 4, (row + 1) * frame.width * 4), ((dy + row) * w2 + dx) * 4);
    }
  }
  fs.writeFileSync(base + '_detail.png', encodePng(w2, h2, rgba));
}

for (const id of specialSiteIds) {
  const rule = rules.get(id.toLowerCase())?.keys;
  const image = rule?.get('image') || id;
  const hit = theater.shape(image) || source.read(image + '.shp');
  if (!hit) { if (!missingArt.includes(id)) missingArt.push(id); continue; }
  writeSheet(id, hit, 2);
  sites[id] = { source: hit.source, sha256: sha256(hit.data) };
}
const layers = {};
for (const animId of ['CAGEFGL_A', 'CAOUTP_A']) {
  const hit = theater.shape(animId) || source.read(animId + '.shp');
  if (hit) {
    writeSheet(animId, hit, 1);
    layers[animId] = { source: hit.source, sha256: sha256(hit.data) };
  }
}

fs.writeFileSync('data/ra2/sov02_scenery.json', JSON.stringify({
  props, files: propFiles, sites, layers, missing: missingArt
}, null, 1) + '\n');

// 3. Complete 86 Retail Triggers in allied_retail_script.gd schema
const locals = {};
for (const [k, v] of (map.get('variablenames')?.keys ?? new Map()).entries()) {
  locals[k] = v.split(',')[1]?.trim() === '1';
}

const tagsMap = map.get('tags')?.keys ?? new Map();
const tagsByTrigger = {};
const tagDefs = {};
for (const [tid, tval] of tagsMap.entries()) {
  const parts = tval.split(',');
  const trigId = parts[parts.length - 1].toLowerCase();
  const repeat = Number(parts[0]);
  tagDefs[tid.toLowerCase()] = { id: tid.toLowerCase(), repeat, name: parts[1], trigger: trigId };
  (tagsByTrigger[trigId] ??= []).push(tid.toLowerCase());
}

const teamDefs = {};
for (const id of (map.get('teamtypes')?.keys.values() ?? [])) {
  teamDefs[id.toLowerCase()] = Object.fromEntries(map.get(id.toLowerCase())?.keys ?? []);
}
const tfDefs = {};
for (const id of (map.get('taskforces')?.keys.values() ?? [])) {
  tfDefs[id.toLowerCase()] = Object.fromEntries(map.get(id.toLowerCase())?.keys ?? []);
}
const scDefs = {};
for (const id of (map.get('scripttypes')?.keys.values() ?? [])) {
  scDefs[id.toLowerCase()] = Object.fromEntries(map.get(id.toLowerCase())?.keys ?? []);
}

function packTeam(id) {
  const k = id.toLowerCase();
  const t = teamDefs[k];
  if (!t) throw Error('Missing TeamType ' + id);
  const tf = tfDefs[t.taskforce?.toLowerCase()];
  const sc = scDefs[t.script?.toLowerCase()];
  if (!tf || !sc) throw Error('Incomplete TeamType ' + id);
  return { team: t, task_force: tf, script: sc };
}

function letterToWp(code) {
  let n = 0;
  for (const ch of code) n = n * 26 + (ch.charCodeAt(0) - 64);
  return n - 1;
}

const triggers = [];
const scriptTeams = {};
const scriptWaypoints = {};
for (const [id, def] of (map.get('triggers')?.keys ?? new Map()).entries()) {
  const [house, linked, name, disabled, easy, normal, hard, transfer] = def.split(',');
  const evParts = (map.get('events')?.keys.get(id) ?? '0').split(',');
  const acParts = (map.get('actions')?.keys.get(id) ?? '0').split(',');
  const ev = [];
  let i = 1;
  for (let n = 0; n < Number(evParts[0]); n++) {
    const width = evParts[i + 1] === '2' ? 4 : 3;
    ev.push(evParts.slice(i, i + width));
    i += width;
  }
  const ac = [];
  for (let a = 1; a < acParts.length; a += 8) {
    const fields = acParts.slice(a, a + 8);
    ac.push(fields);
    if (['4', '5', '7', '80', '107'].includes(fields[0])) {
      const tid = fields[2].toLowerCase();
      if (!scriptTeams[tid]) scriptTeams[tid] = packTeam(tid);
      const wpCode = ['80', '107'].includes(fields[0]) ? fields[7] : scriptTeams[tid].team.waypoint;
      if (wpCode && /^[A-Z]+$/.test(wpCode) && !scriptWaypoints[wpCode]) {
        const num = letterToWp(wpCode);
        if (waypointsUv[String(num)]) scriptWaypoints[wpCode] = waypointsUv[String(num)];
      }
    }
    if (['17', '55', '99', '108', '112', '116'].includes(fields[0])) {
      const wpCode = fields[7];
      if (wpCode && /^[A-Z]+$/.test(wpCode) && !scriptWaypoints[wpCode]) {
        const num = letterToWp(wpCode);
        if (waypointsUv[String(num)]) scriptWaypoints[wpCode] = waypointsUv[String(num)];
      }
    }
  }
  triggers.push({
    id: id.toLowerCase(),
    name,
    house,
    linked: linked.toLowerCase(),
    transfer: transfer === '1',
    disabled: disabled === '1',
    difficulty: [easy === '1', normal === '1', hard === '1'],
    events: ev,
    actions: ac,
    tags: tagsByTrigger[id.toLowerCase()] ?? []
  });
}

fs.writeFileSync('data/ra2/sov02_script.json', JSON.stringify({
  id: 'yr_sov02smd',
  sha256: mapSha,
  locals,
  triggers,
  teams: scriptTeams,
  waypoints: scriptWaypoints,
  tag_defs: tagDefs,
  celltags
}, null, 1) + '\n');

// 4. Complete 81 Retail Map AI Triggers
const aiEnable = map.get('aitriggertypesenable')?.keys ?? new Map();
const aiRules = [];
for (const [id, line] of (map.get('aitriggertypes')?.keys ?? new Map()).entries()) {
  const a = line.split(',');
  const bytes = Buffer.from(a[6], 'hex');
  const count = bytes.readUInt32LE(0);
  const comparator = bytes.readUInt32LE(4);
  const teamId = a[1].toLowerCase();
  const pt = packTeam(teamId);
  const unitsList = Object.entries(pt.task_force).filter(([k]) => /^\d+$/.test(k)).map(([, v]) => {
    const [cnt, uType] = v.split(',');
    return [uType, Number(cnt)];
  });
  const scriptSteps = Object.entries(pt.script).filter(([k]) => /^\d+$/.test(k)).map(([, v]) => v.split(',').map(Number));
  const ownerRaw = a[2];
  const teamHouse = pt.team.house;
  const resolvedRoom = ownerRaw === '<all>' ? teamHouse : ownerRaw;
  aiRules.push({
    id: id.toLowerCase(),
    name: a[0],
    enabled: (aiEnable.get(id) ?? 'no').toLowerCase() === 'yes',
    owner_raw: ownerRaw,
    room: resolvedRoom,
    tech_level: Number(a[3]),
    condition: Number(a[4]),
    related: a[5],
    count,
    comparator,
    weight: Number(a[7]),
    min_weight: Number(a[8]),
    max_weight: Number(a[9]),
    difficulty: [a[14] === '1', a[15] === '1', a[16] === '1'],
    secondary_team: a[13] && a[13] !== '<none>' ? a[13].toLowerCase() : '',
    team: {
      id: teamId,
      name: pt.team.name,
      house: teamHouse,
      entry: pt.team.waypoint || '',
      max: Number(pt.team.max ?? 1),
      full: pt.team.full === 'yes',
      transports_return: pt.team.transportsreturnonunload === 'yes',
      units: unitsList,
      script: scriptSteps
    }
  });
}

fs.writeFileSync('data/ra2/sov02_ai.json', JSON.stringify({
  id: 'yr_sov02smd',
  sha256: mapSha,
  total: aiRules.length,
  rules: aiRules
}, null, 1) + '\n');

console.log(JSON.stringify({
  sha256: mapSha,
  structures: structures.length,
  units: units.length,
  infantry: infantry.length,
  wall_overlays: wallOverlays.length,
  props: props.length,
  prop_types: Object.keys(propFiles).length,
  sites: Object.keys(sites).length,
  layers: Object.keys(layers),
  missing_art: missingArt,
  triggers: triggers.length,
  script_teams: Object.keys(scriptTeams).length,
  ai_rules: aiRules.length
}, null, 2));
