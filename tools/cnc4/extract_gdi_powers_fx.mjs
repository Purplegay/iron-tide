import fs from 'node:fs';
import path from 'node:path';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const ASSET_GDI = path.join(ROOT, 'iron_tide/assets/cnc4/gdi');
const OUT_FX = path.join(ASSET_GDI, 'fx');
const OUT_DECALS = path.join(ASSET_GDI, 'fx/decals');
const OUT_FX3D = path.join(ASSET_GDI, 'fx3d');

// 1. Native EA C&C4 GDI Player Powers & Ion Cannon 2D FX / Buff / Particle Textures
const POWER_FX_TEXTURES = [
  // Power buff hologram totems & rings (EA FXListGDI.xml)
  'FXGDI_SP_StatusReboot',
  'FXGDI_AcceleratedConstruction',
  'FXShieldStructure',
  'FXGDI_SP_Overkill',
  'FXGDI_SP_BattleHardening',
  'FXGDI_SP_DisplacementField',
  'FXMGDefense',
  // Repair / Healing / Warning Flare
  'FXHealingFlare',
  'FXHealingSpotlight',
  'FXRing04',
  // Sonic Artillery / EMP / Ion Cannon lightning & blast flipbooks
  'FXLightning01Centered_5x5',
  'FXLightning01_5x5',
  'FXLightning01_BW',
  'FXIonCannon',
  'FXIonCannonBlast_6x6',
  'FXIonCannonFire',
  'FXIonLightning_5x5',
  'FXIonPulse',
  // Seismic / DropPod / Firehawk Airstrike / LevelUp particles
  'FX_Blades_White',
  'FXRocks',
  'FXSmokeBallA',
  'FXSmoke01',
  'FXBloomAdd',
  'FXLenzFlare02',
  'FXSparks',
  'FX_Debris01',
  'FXFireball4x4_02',
  'FXAlienBlood',
  'FXCloud4xNRM',
  'FXEmbers',
  'FXBloom',
  'FXtracers02',
  'FXDebris02',
];

// 2. Native EA C&C4 Targeting & Ground Decals (15 GDI Support Powers + Ion Cannon + Seismic Cracks)
const POWER_DECALS = [
  'TargetingDecalReconDrone',
  'TargetingDecalFieldRepairs',
  'TargetingDecalStatusReboot',
  'TargetingDecalOverkill',
  'TargetingDecalTechSupport',
  'TargetingDecalEMPMineDrop',
  'TargetingDecalPointDefenceShields',
  'TargetingDecalSupplyDrop',
  'TargetingDecalMirrorCoat',
  'TargetingDecalBattleHardening',
  'TargetingDecalDisplacementField',
  'TargetingDecalSonicArtillery',
  'TargetingDecalFireHawkAirstrike',
  'TargetingDecalSeismicDisturbance',
  'TargetingDecalIonCannonStrike',
  'FXTiberium_Blast_Cracks',
];

// 3. Static / Single-container 3D models exported to assets/cnc4/gdi/fx3d/
const FX3D_MODELS = [
  { id: 'scout_drone', container: 'GDIAIRCRAFTZ', kind: 'power_unit' },
  { id: 'gdi_mine', container: 'GDIMINE', kind: 'power_prop' },
  { id: 'levelup_rays', meshOnly: 'FXLEVELUPRAYS', kind: 'power_fx' },
  { id: 'healing_sphere', meshOnly: 'FXHEALINGSPHERE', kind: 'power_fx' },
];

// 4. Skinned + animated 3D containers exported to assets/cnc4/gdi/<id>/
const RIGGED_MODELS = [
  {
    id: 'C4GDI_DROPPOD_SML',
    container: 'GDI_DROPPOD_SML_SKN',
    skeleton: 'GDI_DROPPOD_SML_SKN',
    anims: [{ asset: 'GDI_DROPPOD_SML_SKN', key: 'DROP' }],
  },
  {
    id: 'C4GDI_ION_STRIKE',
    container: 'FXIONCANNONEXPLOSION',
    skeleton: 'FXIONCANNONEXPLOSION',
    anims: [{ asset: 'FXIONCANNONEXPLOSION', key: 'STRIKE' }],
  },
];

// ---------- RefPack & BIG4 ----------
function unpack(data) {
  if (data.length < 2 || data[1] !== 0xfb || (data[0] !== 0x10 && data[0] !== 0x90)) return data;
  const width = (data[0] & 0x80) ? 4 : 3;
  let expected = 0;
  for (let i = 0; i < width; i++) expected = expected * 256 + data[2 + i];
  let p = 2 + width;
  const out = Buffer.allocUnsafe(expected);
  let op = 0;
  while (p < data.length) {
    const a = data[p++];
    let lit = 0, cnt = 0, off = 0, fin = false;
    if (a < 0x80) { const b = data[p++]; lit = a & 3; cnt = ((a & 0x1c) >> 2) + 3; off = ((a & 0x60) << 3) + b + 1; }
    else if (a < 0xc0) { const b = data[p++], c = data[p++]; lit = b >> 6; cnt = (a & 0x3f) + 4; off = ((b & 0x3f) << 8) + c + 1; }
    else if (a < 0xe0) { const b = data[p++], c = data[p++], d = data[p++]; lit = a & 3; cnt = ((a & 0xc) << 6) + d + 5; off = ((a & 0x10) << 12) + (b << 8) + c + 1; }
    else if (a < 0xfc) { lit = ((a & 0x1f) << 2) + 4; }
    else { lit = a & 3; fin = true; }
    data.copy(out, op, p, p + lit); op += lit; p += lit;
    for (let i = 0; i < cnt; i++) { out[op] = out[op - off]; op++; }
    if (fin) break;
  }
  return out.subarray(0, op);
}

class BigArchive {
  constructor(filePath) {
    this.fd = fs.openSync(filePath, 'r');
    const h = Buffer.alloc(16);
    fs.readSync(this.fd, h, 0, 16, 0);
    const count = h.readUInt32BE(8);
    const szAll = fs.statSync(filePath).size;
    const tbl = Buffer.alloc(Math.min(8 * 1024 * 1024, szAll - 16));
    fs.readSync(this.fd, tbl, 0, tbl.length, 16);
    this.entries = new Map();
    let pos = 0;
    for (let i = 0; i < count; i++) {
      const off = tbl.readUInt32BE(pos), sz = tbl.readUInt32BE(pos + 4); pos += 8;
      const end = tbl.indexOf(0, pos);
      const name = tbl.subarray(pos, end).toString('ascii'); pos = end + 1;
      this.entries.set(name.toLowerCase(), { name, off, sz });
    }
  }
  read(name) {
    const e = this.entries.get(name.toLowerCase());
    if (!e) return null;
    const buf = Buffer.alloc(e.sz);
    fs.readSync(this.fd, buf, 0, e.sz, e.off);
    return unpack(buf);
  }
  close() { fs.closeSync(this.fd); }
}

function parseManifest(buf, stream) {
  const count = buf.readUInt32LE(16);
  const refsBase = 52 + count * 48;
  const namesBase = refsBase + buf.readUInt32LE(36) + buf.readUInt32LE(40);
  const rows = [];
  let offset = 8, relo = 8, imp = 8;
  for (let i = 0; i < count; i++) {
    const p = 52 + i * 48;
    const type = buf.readUInt32LE(p), inst = buf.readUInt32LE(p + 4);
    const typeHash = buf.readUInt32LE(p + 8), instHash = buf.readUInt32LE(p + 12);
    const refOff = buf.readUInt32LE(p + 16), refCnt = buf.readUInt32LE(p + 20);
    const nameOff = buf.readUInt32LE(p + 24);
    const sz = buf.readUInt32LE(p + 32), rsz = buf.readUInt32LE(p + 36), isz = buf.readUInt32LE(p + 40);
    const s = namesBase + nameOff, e = buf.indexOf(0, s);
    const name = buf.subarray(s, e).toString('utf8');
    const references = [];
    for (let j = 0; j < refCnt; j++) references.push([buf.readUInt32LE(refsBase + refOff + j * 8), buf.readUInt32LE(refsBase + refOff + j * 8 + 4)]);
    rows.push({ name, stream, type, inst, typeHash, instHash, offset, sz, relo, rsz, imp, isz, references });
    offset += sz; relo += rsz; imp += isz;
  }
  return rows;
}

function rgb565(c) {
  return [Math.round(((c >> 11) & 31) * 255 / 31), Math.round(((c >> 5) & 63) * 255 / 63), Math.round((c & 31) * 255 / 31)];
}

function decodeDDS(dds) {
  if (dds.subarray(0, 4).toString('ascii') !== 'DDS ') throw new Error('Invalid DDS');
  const h = dds.readUInt32LE(12), w = dds.readUInt32LE(16);
  const pfFlags = dds.readUInt32LE(80), fourCC = dds.subarray(84, 88).toString('ascii'), rgbBits = dds.readUInt32LE(88);
  const rgba = new Uint8Array(w * h * 4), src = dds.subarray(128);
  if ((pfFlags & 0x4) && (fourCC === 'DXT1' || fourCC === 'DXT3' || fourCC === 'DXT5')) {
    const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2), blockBytes = fourCC === 'DXT1' ? 8 : 16;
    let p = 0;
    for (let by = 0; by < bh; by++) for (let bx = 0; bx < bw; bx++) {
      const alphas = new Uint8Array(16).fill(255);
      let cp = p;
      if (fourCC === 'DXT3') {
        for (let i = 0; i < 8; i++) { const byte = src[p + i]; alphas[i * 2] = (byte & 0xf) * 17; alphas[i * 2 + 1] = (byte >> 4) * 17; }
        cp = p + 8;
      } else if (fourCC === 'DXT5') {
        const a0 = src[p], a1 = src[p + 1], lut = [a0, a1, 0, 0, 0, 0, 0, 0];
        if (a0 > a1) { for (let i = 1; i <= 6; i++) lut[i + 1] = Math.round(((7 - i) * a0 + i * a1) / 7); }
        else { for (let i = 1; i <= 4; i++) lut[i + 1] = Math.round(((5 - i) * a0 + i * a1) / 5); lut[6] = 0; lut[7] = 255; }
        let bits = BigInt(src[p + 2]) | (BigInt(src[p + 3]) << 8n) | (BigInt(src[p + 4]) << 16n)
          | (BigInt(src[p + 5]) << 24n) | (BigInt(src[p + 6]) << 32n) | (BigInt(src[p + 7]) << 40n);
        for (let i = 0; i < 16; i++) alphas[i] = lut[Number((bits >> BigInt(i * 3)) & 7n)];
        cp = p + 8;
      }
      const c0 = src.readUInt16LE(cp), c1 = src.readUInt16LE(cp + 2), bits = src.readUInt32LE(cp + 4);
      const col0 = rgb565(c0), col1 = rgb565(c1);
      const cols = [col0, col1, [0, 0, 0], [0, 0, 0]];
      let dxt1Alpha = false;
      if (fourCC === 'DXT1' && c0 <= c1) {
        dxt1Alpha = true;
        cols[2] = [(col0[0] + col1[0]) >> 1, (col0[1] + col1[1]) >> 1, (col0[2] + col1[2]) >> 1];
      } else {
        cols[2] = [Math.round((2 * col0[0] + col1[0]) / 3), Math.round((2 * col0[1] + col1[1]) / 3), Math.round((2 * col0[2] + col1[2]) / 3)];
        cols[3] = [Math.round((col0[0] + 2 * col1[0]) / 3), Math.round((col0[1] + 2 * col1[1]) / 3), Math.round((col0[2] + 2 * col1[2]) / 3)];
      }
      for (let py = 0; py < 4; py++) {
        const y = by * 4 + py; if (y >= h) continue;
        for (let px = 0; px < 4; px++) {
          const x = bx * 4 + px; if (x >= w) continue;
          const idx = py * 4 + px, ci = (bits >> (idx * 2)) & 3, dst = (y * w + x) * 4;
          rgba[dst] = cols[ci][0]; rgba[dst + 1] = cols[ci][1]; rgba[dst + 2] = cols[ci][2];
          rgba[dst + 3] = (dxt1Alpha && ci === 3) ? 0 : alphas[idx];
        }
      }
      p += blockBytes;
    }
    return { width: w, height: h, rgba };
  }
  if (rgbBits === 32) {
    const isBgra = (dds.readUInt32LE(92) === 0x00ff0000);
    for (let i = 0; i < w * h; i++) {
      const s = i * 4, d = i * 4;
      rgba[d] = isBgra ? src[s + 2] : src[s]; rgba[d + 1] = src[s + 1]; rgba[d + 2] = isBgra ? src[s] : src[s + 2]; rgba[d + 3] = src[s + 3];
    }
    return { width: w, height: h, rgba };
  }
  if (rgbBits === 8) {
    for (let i = 0; i < w * h; i++) {
      const v = src[i], d = i * 4;
      rgba[d] = v; rgba[d + 1] = v; rgba[d + 2] = v; rgba[d + 3] = v;
    }
    return { width: w, height: h, rgba };
  }
  throw new Error(`Unsupported DDS: fourCC=${fourCC} bits=${rgbBits}`);
}

const cv = v => [v[0], v[2], -v[1]];
function rotate(q, v) {
  const [x, y, z, w] = q, [a, b, c] = v;
  const u = 2 * (y * c - z * b), vv = 2 * (z * a - x * c), t = 2 * (x * b - y * a);
  return [a + w * u + y * t - z * vv, b + w * vv + z * u - x * t, c + w * t + x * vv - y * u];
}
function mul(a, b) {
  const [x, y, z, w] = a, [X, Y, Z, W] = b;
  return [w * X + x * W + y * Z - z * Y, w * Y - x * Z + y * W + z * X, w * Z + x * Y - y * X + z * W, w * W - x * X - y * Y - z * Z];
}
function poid(s) {
  const b = Buffer.from(s.toLowerCase(), 'utf8');
  let h = b.length >>> 0, p = 0;
  while (p + 4 <= b.length) {
    h = (h + b.readUInt16LE(p)) >>> 0;
    const tmp = (((b.readUInt16LE(p + 2) ^ ((h << 5) >>> 0)) << 11) >>> 0);
    h = (h ^ tmp) >>> 0;
    h = (h + (h >>> 11)) >>> 0;
    p += 4;
  }
  const rem = b.length - p;
  if (rem === 1) { h = (h + b[p]) >>> 0; h = (h ^ ((h << 10) >>> 0)) >>> 0; h = (h + (h >>> 1)) >>> 0; }
  else if (rem >= 2) {
    h = (h + b.readUInt16LE(p)) >>> 0;
    if (rem === 2) { h = (h ^ ((h << 11) >>> 0)) >>> 0; h = (h + (h >>> 17)) >>> 0; }
    else { h = (h ^ (((h ^ ((b[p + 2] << 2) >>> 0)) << 16) >>> 0)) >>> 0; h = (h + (h >>> 11)) >>> 0; }
  }
  h = (h ^ ((h << 3) >>> 0)) >>> 0; h = (h + (h >>> 5)) >>> 0; h = (h ^ ((h << 2) >>> 0)) >>> 0;
  h = (h + (h >>> 15)) >>> 0; h = (h ^ ((h << 10) >>> 0)) >>> 0;
  return h.toString(16).padStart(8, '0');
}

function decodeDelta(ch, frames) {
  let value = ch.initial.slice();
  const result = [value.slice()];
  const data = ch.compressed_values;
  let p = 0;
  const bits = ch.num_bits, size = ch.vector_length;
  const blocks = Math.floor((ch.num_frames + 15) / 16);
  for (let blk = 0; blk < blocks; blk++) {
    const vectors = [];
    for (let axis = 0; axis < size; axis++) {
      const index = data[p++];
      const scale = (index < 16 ? Math.pow(10, index - 8) : 1 - Math.sin(((index - 16) / 240) * Math.PI / 2)) * ch.scale;
      const deltas = [];
      const len = bits * 2;
      if (bits === 8) {
        for (let i = 0; i < len; i++) { const bv = data[p++]; deltas.push(((bv > 127 ? bv - 256 : bv) / 16) * scale); }
      } else {
        for (let i = 0; i < len; i++) {
          const bv = data[p++], lo = bv & 15, hi = bv >> 4;
          deltas.push((lo > 7 ? lo - 16 : lo) * scale);
          deltas.push((hi > 7 ? hi - 16 : hi) * scale);
        }
      }
      vectors.push(deltas);
    }
    for (let f = 0; f < 16; f++) {
      value = value.map((v, i) => v + vectors[i][f]);
      if (size === 4) {
        const len = Math.hypot(value[0], value[1], value[2], value[3]);
        if (len > 1e-6) value = value.map(v => v / len);
      }
      result.push(value.slice());
    }
  }
  return result.slice(0, frames);
}

// ---------- Open BIGs ----------
fs.mkdirSync(OUT_FX, { recursive: true });
fs.mkdirSync(OUT_DECALS, { recursive: true });
fs.mkdirSync(OUT_FX3D, { recursive: true });

const staticBig = new BigArchive(path.join(GAME_DATA, 'StaticStream.big'));
const globalBig = new BigArchive(path.join(GAME_DATA, 'GlobalStream.big'));
const streams = {
  static: { big: staticBig, rows: parseManifest(staticBig.read('data\\static.manifest'), 'static'), bin: staticBig.read('data\\static.bin') },
  global: { big: globalBig, rows: parseManifest(globalBig.read('data\\global.manifest'), 'global'), bin: globalBig.read('data\\global.bin') },
};
const allRows = [...streams.static.rows, ...streams.global.rows];
const byName = new Map(allRows.map(r => [r.name.toLowerCase(), r]));
const byId = new Map(allRows.map(r => [`${r.type}:${r.inst}`, r]));
const rawBin = r => streams[r.stream].bin.subarray(r.offset, r.offset + r.sz);
const cdataBuf = r => {
  const key = `data\\${r.stream}\\cdata\\${r.type.toString(16).padStart(8, '0')}.${r.typeHash.toString(16).padStart(8, '0')}.${r.inst.toString(16).padStart(8, '0')}.${r.instHash.toString(16).padStart(8, '0')}.cdata`;
  return streams[r.stream].big.read(key);
};

// Build bone name dictionary
const boneNames = new Map();
const knownBones = [
  'ROOTTRANSFORM', 'B_ROOT', 'GDI_DROPPOD_SML', 'FXEXHAUST01', 'FXEXHAUST02', 'FXEXHAUST03',
  'FXIONBEAM_CENTER', 'FXIONCANNONBEAM', 'FXIONBEAM_SECONDARYGLOWCENTER',
  'FXIONBEAM_SECONDARY01', 'FXIONBEAM_SECONDARY02', 'FXIONBEAM_SECONDARY03', 'FXIONBEAM_SECONDARY04',
  'FXIONBEAM_SECONDARY05', 'FXIONBEAM_SECONDARY06', 'FXIONBEAM_SECONDARY07',
  'FXIONBEAM_SECONDARYGLOW01', 'FXIONBEAM_SECONDARYGLOW02', 'FXIONBEAM_SECONDARYGLOW03', 'FXIONBEAM_SECONDARYGLOW04',
  'FXIONBEAM_SECONDARYGLOW05', 'FXIONBEAM_SECONDARYGLOW06', 'FXIONBEAM_SECONDARYGLOW07',
  'GDIAIRCRAFTZ', 'GDIMINE', 'NODMINE', 'INVISBONE01', 'INVISBONE02', 'FXGLOW',
];
for (const n of knownBones) boneNames.set(poid(n), n);
for (const r of allRows) {
  const part = r.name.split(':')[1] || '';
  for (const tok of part.split('.')) if (tok) boneNames.set(poid(tok), tok);
}

function saveTexRow(texRow, outPath) {
  let b = rawBin(texRow);
  let ddsOff = b.indexOf(Buffer.from('DDS '));
  let dds = ddsOff >= 0 ? b.subarray(ddsOff) : cdataBuf(texRow);
  if (!dds) return null;
  const off2 = dds.indexOf(Buffer.from('DDS '));
  if (off2 > 0) dds = dds.subarray(off2);
  const img = decodeDDS(dds);
  fs.writeFileSync(outPath, encodePng(img.width, img.height, img.rgba));
  return `${img.width}x${img.height}`;
}

// 1. Extract 2D Power FX Textures
console.log('--- Extracting Native GDI Power FX Textures ---');
let fxOk = 0;
for (const name of POWER_FX_TEXTURES) {
  const row = byName.get(('texture:' + name).toLowerCase());
  if (!row) { console.log('[MISS FX]', name); continue; }
  const dim = saveTexRow(row, path.join(OUT_FX, name + '.png'));
  if (dim) { console.log(`[OK FX] ${name}.png (${dim})`); fxOk++; }
}
console.log(`Power FX Textures: ${fxOk}/${POWER_FX_TEXTURES.length}`);

// 2. Extract 16 Native Targeting & Ground Decals
console.log('\n--- Extracting Native GDI Targeting & Ground Decals ---');
let decOk = 0;
for (const name of POWER_DECALS) {
  const row = byName.get(('texture:' + name).toLowerCase());
  if (!row) { console.log('[MISS DECAL]', name); continue; }
  const dim = saveTexRow(row, path.join(OUT_DECALS, name + '.png'));
  if (dim) { console.log(`[OK DECAL] ${name}.png (${dim})`); decOk++; }
}
console.log(`Power Decals: ${decOk}/${POWER_DECALS.length}`);

// 3. Extract Static / Single-container 3D Models into fx3d/
console.log('\n--- Extracting Static/Container 3D Power Models ---');
for (const item of FX3D_MODELS) {
  const pieces = [];
  let submeshes = [];
  let poses = [[[0, 0, 0], [0, 0, 0, 1]]];
  if (item.meshOnly) {
    const mRow = byName.get(('w3dmesh:' + item.meshOnly).toLowerCase());
    if (!mRow) { console.log('[MISS MESH]', item.meshOnly); continue; }
    submeshes = [{ boneIdx: 0, subRow: mRow }];
  } else {
    const contRow = byName.get(('w3dcontainer:' + item.container).toLowerCase());
    if (!contRow) { console.log('[MISS CONT]', item.container); continue; }
    const cb = rawBin(contRow);
    const hierRef = contRow.references[cb.readUInt32LE(4) - 1];
    if (hierRef) {
      const sklRow = byId.get(`${hierRef[0]}:${hierRef[1]}`);
      if (sklRow) {
        const sb = rawBin(sklRow);
        const bc = sb.readUInt32LE(4), bp = sb.readUInt32LE(8);
        poses = [];
        for (let i = 0; i < bc; i++) {
          const p = bp + i * 100;
          const parent = sb.readInt32LE(p + 4);
          let tr = [sb.readFloatLE(p + 8), sb.readFloatLE(p + 12), sb.readFloatLE(p + 16)];
          let rq = [sb.readFloatLE(p + 20), sb.readFloatLE(p + 24), sb.readFloatLE(p + 28), sb.readFloatLE(p + 32)];
          if (parent >= 0) {
            const [pt, pq] = poses[parent];
            const rt = rotate(pq, tr);
            tr = [pt[0] + rt[0], pt[1] + rt[1], pt[2] + rt[2]];
            rq = mul(pq, rq);
          }
          poses.push([tr, rq]);
        }
      }
    }
    const subCnt = cb.readUInt32LE(8), subPtr = cb.readUInt32LE(12);
    for (let i = 0; i < subCnt; i++) {
      const boneIdx = cb.readUInt32LE(subPtr + i * 16);
      const refIdx = cb.readUInt32LE(subPtr + i * 16 + 12);
      const refPair = contRow.references[refIdx - 1];
      if (!refPair) continue;
      const subRow = byId.get(`${refPair[0]}:${refPair[1]}`);
      if (subRow && subRow.name.startsWith('W3DMesh:')) submeshes.push({ boneIdx, subRow });
    }
  }

  for (const { boneIdx, subRow } of submeshes) {
    const mb = rawBin(subRow);
    const vptr = mb.readUInt32LE(4);
    const n = mb.readUInt32LE(vptr), stride = mb.readUInt32LE(vptr + 4), start = mb.readUInt32LE(vptr + 8);
    const ds = mb.readUInt32LE(vptr + 12), dp = mb.readUInt32LE(vptr + 16);
    const nb = mb.readUInt32LE(vptr + 20), bp = mb.readUInt32LE(vptr + 24);
    const decl = mb.subarray(dp, dp + ds).toString('ascii').replace(/\0+$/, '');
    const fields = {};
    for (const part of decl.trim().split(/\s+/)) {
      const [k, oHex, fmt] = part.split(':');
      fields[k] = { offset: parseInt(oHex, 16), fmt };
    }
    const palette = [];
    for (let j = 0; j < nb; j++) palette.push(mb.readUInt16LE(bp + j * 2));

    const sl = mb.readUInt32LE(60), sp = mb.readUInt32LE(64);
    const cc = mb.readUInt32LE(76), cp2 = mb.readUInt32LE(80);
    const shader = mb.subarray(sp, sp + sl).toString('ascii').replace(/\0+$/, '');
    const mRefs = subRow.references.map(k => byId.get(`${k[0]}:${k[1]}`));
    const material = {}, constants = {};
    for (let ci = 0; ci < cc; ci++) {
      const ptr = cc > 1 ? mb.readUInt32LE(cp2 + ci * 4) : mb.readUInt32LE(cp2);
      const typ = mb.readUInt32LE(ptr), nl = mb.readUInt32LE(ptr + 4), np = mb.readUInt32LE(ptr + 8);
      const key = mb.subarray(np, np + nl).toString('ascii').replace(/\0+$/, '');
      if (typ === 0xa59096a6) {
        const idx = mb.readUInt32LE(ptr + 12), refObj = mRefs[idx - 1];
        if (refObj && refObj.name.startsWith('Texture:')) {
          const fn = refObj.name.split(':')[1] + '.png';
          saveTexRow(refObj, path.join(OUT_FX3D, fn));
          material[key] = fn;
        }
      } else if (typ === 0xdf08df25) {
        const len = mb.readUInt32LE(ptr + 12), off = mb.readUInt32LE(ptr + 16), arr = [];
        for (let fi = 0; fi < len; fi++) arr.push(mb.readFloatLE(off + fi * 4));
        constants[key] = arr;
      } else if (typ === 0xa3f84c3d) constants[key] = Boolean(mb[ptr + 12]);
    }

    const verts = [], normals = [], uv = [];
    for (let vi = 0; vi < n; vi++) {
      const base = start + vi * stride;
      const readVec = (key, def) => {
        const f = fields[key]; if (!f) return def;
        const cnt = parseInt(f.fmt, 10), out = [];
        for (let a = 0; a < cnt; a++) out.push(mb.readFloatLE(base + f.offset + a * 4));
        return out;
      };
      const readU8x4 = (key, def) => {
        const f = fields[key]; if (!f) return def;
        return [mb[base + f.offset], mb[base + f.offset + 1], mb[base + f.offset + 2], mb[base + f.offset + 3]];
      };
      const p0 = readVec('p0', [0, 0, 0]), n0 = readVec('n0', [0, 0, 1]), t0 = readVec('t0', [0, 0]);
      const i0 = fields.i0 ? readU8x4('i0', [0, 0, 0, 0]) : [0, 0, 0, 0];
      let w0 = fields.w0 ? (fields.w0.fmt.endsWith('f32') ? readVec('w0', [1, 0, 0, 0]) : readU8x4('w0', [255, 0, 0, 0])) : [1, 0, 0, 0];
      while (w0.length < 4) w0.push(0);
      let total = w0[0] + w0[1] + w0[2] + w0[3];
      if (total <= 0) { w0 = [1, 0, 0, 0]; total = 1; }
      const pos = [0, 0, 0], nrm = [0, 0, 0];
      for (let j = 0; j < 4; j++) {
        const w = w0[j];
        if (w <= 0) continue;
        const k = palette.length ? (palette[i0[j]] ?? boneIdx) : boneIdx;
        const [bt, bq] = poses[k] || [[0, 0, 0], [0, 0, 0, 1]];
        const rv = rotate(bq, fields['p' + j] ? readVec('p' + j, p0) : p0);
        const rn = rotate(bq, fields['n' + j] ? readVec('n' + j, n0) : n0);
        const frac = w / total;
        pos[0] += (bt[0] + rv[0]) * frac; pos[1] += (bt[1] + rv[1]) * frac; pos[2] += (bt[2] + rv[2]) * frac;
        nrm[0] += rn[0] * frac; nrm[1] += rn[1] * frac; nrm[2] += rn[2] * frac;
      }
      const cp = cv(pos), cn = cv(nrm);
      verts.push(Number(cp[0].toFixed(4)), Number(cp[1].toFixed(4)), Number(cp[2].toFixed(4)));
      normals.push(Number(cn[0].toFixed(4)), Number(cn[1].toFixed(4)), Number(cn[2].toFixed(4)));
      uv.push(Number(t0[0].toFixed(5)), Number(t0[1].toFixed(5)));
    }
    const triCount = mb.readUInt32LE(52), triPtr = mb.readUInt32LE(56), indices = [];
    for (let ti = 0; ti < triCount; ti++) {
      const tOff = mb.readUInt32LE(triPtr + ti * 24 + 4);
      indices.push(mb.readUInt32LE(tOff), mb.readUInt32LE(tOff + 4), mb.readUInt32LE(tOff + 8));
    }
    pieces.push({ name: subRow.name.split(':')[1], bone: boneIdx, center: [0, 0, 0], shader, material, constants, vertices: verts, normals, uv, indices });
  }
  fs.writeFileSync(path.join(OUT_FX3D, item.id + '.json'), JSON.stringify({ id: item.id, container: item.container || item.meshOnly, kind: item.kind, pieces }));
  console.log(`[OK FX3D] ${item.id}.json pieces=${pieces.length} tris=${pieces.reduce((s, p) => s + p.indices.length / 3, 0)} mats=${pieces.map(p => Object.values(p.material).join('+')).join(' | ')}`);
}

// 4. Extract Rigged + Animated 3D Power Models (Small DropPod & Ion Cannon 3D Strike)
console.log('\n--- Extracting Rigged + Animated 3D Power Models ---');
for (const t of RIGGED_MODELS) {
  const outDir = path.join(ASSET_GDI, t.id);
  fs.mkdirSync(outDir, { recursive: true });
  const sklRow = byName.get(('w3dhierarchy:' + t.skeleton).toLowerCase());
  const contRow = byName.get(('w3dcontainer:' + t.container).toLowerCase());
  if (!sklRow || !contRow) { console.log('[MISS RIG]', t.id); continue; }
  const sb = rawBin(sklRow);
  const boneCount = sb.readUInt32LE(4), bonePtr = sb.readUInt32LE(8);
  const bones = [], poses = [];
  for (let i = 0; i < boneCount; i++) {
    const p = bonePtr + i * 100;
    const hash = sb.readUInt32LE(p).toString(16).padStart(8, '0');
    const parent = sb.readInt32LE(p + 4);
    let tr = [sb.readFloatLE(p + 8), sb.readFloatLE(p + 12), sb.readFloatLE(p + 16)];
    let rq = [sb.readFloatLE(p + 20), sb.readFloatLE(p + 24), sb.readFloatLE(p + 28), sb.readFloatLE(p + 32)];
    bones.push({ name: boneNames.get(hash) || ('bone_' + hash), position: cv(tr), rotation: [...cv(rq.slice(0, 3)), rq[3]], parent });
    if (parent >= 0) {
      const [pt, pq] = poses[parent];
      const rt = rotate(pq, tr);
      tr = [pt[0] + rt[0], pt[1] + rt[1], pt[2] + rt[2]];
      rq = mul(pq, rq);
    }
    poses.push([tr, rq]);
  }

  const cb = rawBin(contRow);
  const subCnt = cb.readUInt32LE(8), subPtr = cb.readUInt32LE(12);
  const meshes = [], savedTex = new Set();
  for (let i = 0; i < subCnt; i++) {
    const boneIdx = cb.readUInt32LE(subPtr + i * 16);
    const refIdx = cb.readUInt32LE(subPtr + i * 16 + 12);
    const refPair = contRow.references[refIdx - 1];
    if (!refPair) continue;
    const subRow = byId.get(`${refPair[0]}:${refPair[1]}`);
    if (!subRow || !subRow.name.startsWith('W3DMesh:')) continue;
    const meshId = subRow.name.split(':')[1];
    const mb = rawBin(subRow);
    const vptr = mb.readUInt32LE(4);
    const n = mb.readUInt32LE(vptr), stride = mb.readUInt32LE(vptr + 4), start = mb.readUInt32LE(vptr + 8);
    const ds = mb.readUInt32LE(vptr + 12), dp = mb.readUInt32LE(vptr + 16);
    const nb = mb.readUInt32LE(vptr + 20), bp = mb.readUInt32LE(vptr + 24);
    const decl = mb.subarray(dp, dp + ds).toString('ascii').replace(/\0+$/, '');
    const fields = {};
    for (const part of decl.trim().split(/\s+/)) {
      const [k, oHex, fmt] = part.split(':');
      fields[k] = { offset: parseInt(oHex, 16), fmt };
    }
    const palette = [];
    for (let j = 0; j < nb; j++) palette.push(mb.readUInt16LE(bp + j * 2));

    const verts = [], normals = [], uv = [], uv2 = [], joints = [], weights = [];
    for (let vi = 0; vi < n; vi++) {
      const base = start + vi * stride;
      const readVec = (key, def) => {
        const f = fields[key]; if (!f) return def;
        const cnt = parseInt(f.fmt, 10), out = [];
        for (let a = 0; a < cnt; a++) out.push(mb.readFloatLE(base + f.offset + a * 4));
        return out;
      };
      const readU8x4 = (key, def) => {
        const f = fields[key]; if (!f) return def;
        return [mb[base + f.offset], mb[base + f.offset + 1], mb[base + f.offset + 2], mb[base + f.offset + 3]];
      };
      const p0 = readVec('p0', [0, 0, 0]), n0 = readVec('n0', [0, 0, 1]);
      const t0 = readVec('t0', [0, 0]), t1 = fields.t1 ? readVec('t1', t0) : t0;
      const i0 = fields.i0 ? readU8x4('i0', [0, 0, 0, 0]) : [0, 0, 0, 0];
      let w0 = fields.w0 ? (fields.w0.fmt.endsWith('f32') ? readVec('w0', [1, 0, 0, 0]) : readU8x4('w0', [255, 0, 0, 0])) : [1, 0, 0, 0];
      while (w0.length < 4) w0.push(0);
      let total = w0[0] + w0[1] + w0[2] + w0[3];
      if (total <= 0) { w0 = [1, 0, 0, 0]; total = 1; }
      const pos = [0, 0, 0], nrm = [0, 0, 0];
      for (let j = 0; j < 4; j++) {
        const w = w0[j];
        const k = w > 0 ? (palette.length ? (palette[i0[j]] ?? boneIdx) : boneIdx) : 0;
        joints.push(k); weights.push(w / total);
        if (w <= 0) continue;
        const [bt, bq] = poses[k] || [[0, 0, 0], [0, 0, 0, 1]];
        const rv = rotate(bq, fields['p' + j] ? readVec('p' + j, p0) : p0);
        const rn = rotate(bq, fields['n' + j] ? readVec('n' + j, n0) : n0);
        const frac = w / total;
        pos[0] += (bt[0] + rv[0]) * frac; pos[1] += (bt[1] + rv[1]) * frac; pos[2] += (bt[2] + rv[2]) * frac;
        nrm[0] += rn[0] * frac; nrm[1] += rn[1] * frac; nrm[2] += rn[2] * frac;
      }
      const cp = cv(pos), cn = cv(nrm);
      verts.push(Number(cp[0].toFixed(4)), Number(cp[1].toFixed(4)), Number(cp[2].toFixed(4)));
      normals.push(Number(cn[0].toFixed(4)), Number(cn[1].toFixed(4)), Number(cn[2].toFixed(4)));
      uv.push(Number(t0[0].toFixed(5)), Number(t0[1].toFixed(5)));
      uv2.push(Number(t1[0].toFixed(5)), Number(t1[1].toFixed(5)));
    }
    const triCount = mb.readUInt32LE(52), triPtr = mb.readUInt32LE(56), indices = [];
    for (let ti = 0; ti < triCount; ti++) {
      const tOff = mb.readUInt32LE(triPtr + ti * 24 + 4);
      indices.push(mb.readUInt32LE(tOff), mb.readUInt32LE(tOff + 4), mb.readUInt32LE(tOff + 8));
    }
    const sl = mb.readUInt32LE(60), sp = mb.readUInt32LE(64);
    const tl = mb.readUInt32LE(68), tp = mb.readUInt32LE(72);
    const cc = mb.readUInt32LE(76), cp = mb.readUInt32LE(80);
    const shader = mb.subarray(sp, sp + sl).toString('ascii').replace(/\0+$/, '');
    const technique = mb.subarray(tp, tp + tl).toString('ascii').replace(/\0+$/, '');
    const mRefs = subRow.references.map(k => byId.get(`${k[0]}:${k[1]}`));
    const constants = {}, material = {};
    for (let ci = 0; ci < cc; ci++) {
      const ptr = cc > 1 ? mb.readUInt32LE(cp + ci * 4) : mb.readUInt32LE(cp);
      const typ = mb.readUInt32LE(ptr), nl = mb.readUInt32LE(ptr + 4), np = mb.readUInt32LE(ptr + 8);
      const key = mb.subarray(np, np + nl).toString('ascii').replace(/\0+$/, '');
      if (typ === 0xa59096a6) {
        const idx = mb.readUInt32LE(ptr + 12), refObj = mRefs[idx - 1];
        if (refObj && refObj.name.startsWith('Texture:')) {
          const pngFile = refObj.name.split(':')[1] + '.png';
          if (!savedTex.has(pngFile)) {
            saveTexRow(refObj, path.join(outDir, pngFile));
            savedTex.add(pngFile);
          }
          material[key] = pngFile;
        }
      } else if (typ === 0xdf08df25) {
        const len = mb.readUInt32LE(ptr + 12), off = mb.readUInt32LE(ptr + 16), arr = [];
        for (let fi = 0; fi < len; fi++) arr.push(mb.readFloatLE(off + fi * 4));
        constants[key] = arr;
      } else if (typ === 0x89181982) constants[key] = mb.readInt32LE(ptr + 12);
      else if (typ === 0xa3f84c3d) constants[key] = Boolean(mb[ptr + 12]);
    }
    meshes.push({ name: meshId, bone: boneIdx, vertices: verts, normals, uv, uv2, bones: joints, weights, indices, material, native_material: { shader, technique, constants } });
  }

  // Extract animations
  const clips = {};
  const typeNames = ['XTranslation', 'YTranslation', 'ZTranslation', 'Orientation', 'Visibility'];
  for (const aSpec of t.anims) {
    const aRow = byName.get(('w3danimation:' + aSpec.asset).toLowerCase());
    if (!aRow) { console.log('[MISS ANIM]', aSpec.asset); continue; }
    const ab = rawBin(aRow);
    const nframes = ab.readUInt32LE(8), fps = ab.readUInt32LE(12), chCnt = ab.readUInt32LE(16), chPtr = ab.readUInt32LE(20);
    const channels = [];
    for (let ci = 0; ci < chCnt; ci++) {
      const p = chCnt > 1 ? ab.readUInt32LE(chPtr + ci * 4) : ab.readUInt32LE(chPtr);
      const typ = ab.readUInt32LE(p), kind = ab.readUInt32LE(p + 4), padded = ab.readUInt32LE(p + 8), vecLen = ab.readUInt32LE(p + 12), pivot = ab.readUInt32LE(p + 16);
      if (kind > 4) continue;
      let framesArr = null;
      if (typ === 0x77f97305) {
        const scale = ab.readFloatLE(p + 20);
        const initCnt = ab.readUInt32LE(p + 24), initPtr = ab.readUInt32LE(p + 28);
        const bits = ab.readUInt32LE(p + 32), compCnt = ab.readUInt32LE(p + 36), compPtr = ab.readUInt32LE(p + 40);
        const initial = [];
        for (let k = 0; k < initCnt; k++) initial.push(ab.readFloatLE(initPtr + k * 4));
        framesArr = decodeDelta({ num_frames: padded, vector_length: vecLen, scale, initial, num_bits: bits, compressed_values: ab.subarray(compPtr, compPtr + compCnt) }, nframes);
      } else if (typ === 0x60d8cf69) {
        const kc = ab.readUInt32LE(p + 20), kp = ab.readUInt32LE(p + 24), vc = ab.readUInt32LE(p + 28), vp = ab.readUInt32LE(p + 32);
        const keys = [], vals = [];
        for (let k = 0; k < kc; k++) keys.push(ab.readUInt16LE(kp + k * 2));
        for (let k = 0; k < vc; k++) vals.push(ab.readFloatLE(vp + k * 4));
        const slerpQuat = (a, b, f) => {
          let bx = b[0], by = b[1], bz = b[2], bw = b[3];
          let dot = a[0] * bx + a[1] * by + a[2] * bz + a[3] * bw;
          if (dot < 0) { dot = -dot; bx = -bx; by = -by; bz = -bz; bw = -bw; }
          let s0, s1;
          if (dot > 0.9995) { s0 = 1 - f; s1 = f; }
          else { const th = Math.acos(Math.min(1, dot)), sn = Math.sin(th); s0 = Math.sin((1 - f) * th) / sn; s1 = Math.sin(f * th) / sn; }
          const out = [s0 * a[0] + s1 * bx, s0 * a[1] + s1 * by, s0 * a[2] + s1 * bz, s0 * a[3] + s1 * bw];
          const nrm = Math.hypot(out[0], out[1], out[2], out[3]) || 1;
          return out.map(v => v / nrm);
        };
        framesArr = [];
        for (let f = 0; f < nframes; f++) {
          let ki = 0;
          for (let j = keys.length - 1; j >= 0; j--) { if ((keys[j] & 0x7fff) <= f) { ki = j; break; } }
          const f0 = keys[ki] & 0x7fff;
          const v0 = vals.slice(ki * vecLen, (ki + 1) * vecLen);
          if (ki + 1 < keys.length) {
            const rawNext = keys[ki + 1];
            const binaryMove = (rawNext & 0x8000) !== 0;
            const f1 = rawNext & 0x7fff;
            if (!binaryMove && f1 > f0 && f > f0) {
              const frac = (f - f0) / (f1 - f0);
              const v1 = vals.slice((ki + 1) * vecLen, (ki + 2) * vecLen);
              framesArr.push(vecLen === 4 ? slerpQuat(v0, v1, frac) : v0.map((a, idx) => a + (v1[idx] - a) * frac));
              continue;
            }
          }
          framesArr.push(v0);
        }
      }
      if (!framesArr) continue;
      channels.push({
        bone: pivot,
        type: typeNames[kind],
        frames: vecLen > 1 ? framesArr.map(v => v.map(x => Number(x.toFixed(5)))) : framesArr.map(v => Number(v[0].toFixed(5))),
      });
    }
    clips[aSpec.key] = { fps, frames: nframes, channels };
  }
  fs.writeFileSync(path.join(outDir, 'skin.json'), JSON.stringify({ id: t.id, container: t.container, bones, meshes }));
  fs.writeFileSync(path.join(outDir, 'animations.json'), JSON.stringify(clips));
  console.log(`[OK RIG] ${t.id}: bones=${bones.length} meshes=${meshes.length} tex=[${[...savedTex].join(',')}] clips=${Object.entries(clips).map(([k, v]) => `${k}(${v.frames}f@${v.fps}fps,${v.channels.length}ch)`).join(',')}`);
}

staticBig.close();
globalBig.close();
console.log('\nDone extracting native C&C4 GDI Support Power VFX & 3D assets.');
