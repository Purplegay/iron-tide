import fs from 'node:fs';
import path from 'node:path';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const OUT_DIR = path.join(ROOT, 'iron_tide/assets/cnc4/gdi/fx3d');

const supplyOnly = process.argv.includes('--supplies-only');
const restoreOnly = process.argv.includes('--restore-only');
const RESTORE_FX = ['FXNOD_UA_CleansePurge', 'FXSpark'];
const attackOnly = process.argv.includes('--attack-only');
const CONTAINERS = [
  { id: 'artillery_shell', container: 'FXGDIARTILLERYPROJECTILE', kind: 'projectile' },
  { id: 'condor_bomb', meshOnly: 'GDI_CONDORBOMB', kind: 'projectile' },
  {id:'crystal_green',container:'NB_TECHSTRUCTO_TIBLIFT_GREENCRYSTAL',kind:'supply'},
  {id:'crystal_blue',container:'NB_TECHSTRUCTO_TIBLIFT_BLUECRYSTAL',kind:'supply'},
  {id:'veterancy_crate',container:'VETERANCYCRATE',kind:'supply'},
  {id:'equipment_crate',container:'NPCRATE01',kind:'supply'},
  { id: 'crawler_b_col', container: 'GUX_CRAWLERB_COL', kind: 'wreck' },
  { id: 'debris_large_col', container: 'GDIDEBRISLARGE_COL', kind: 'wreck' },
  { id: 'debris_medium_col', container: 'GDIDEBRISMEDIUM_COL', kind: 'wreck' },
  { id: 'debris_small_col', container: 'GDIDEBRISSMALL_COL', kind: 'wreck' },
  { id: 'rocket_medium', container: 'GDIROCKETMEDIUM', kind: 'projectile' },
  { id: 'rocket_medium_vet', container: 'GDIROCKETMEDIUM_VETERAN', kind: 'projectile' },
  { id: 'cannon_bolt', meshOnly: 'FXGDICANNON', kind: 'projectile' },
  { id: 'cannon_bolt_vet', meshOnly: 'FXGDICANNON_VETERAN', kind: 'projectile' },
  { id: 'sonic_projectile', meshOnly: 'FXSONICPROJECTILE', kind: 'projectile' },
  { id: 'crawler_def_shield', meshOnly: 'FXSHIELDLARGEB', kind: 'shield' },
];

const ATTACK_FX = ['FXBulletHit', 'FXDirtClumps', 'FXEmpDistort', 'FXFireballA_BW_6x6', 'FXRailGunCore', 'FXRailgunThread', 'FXSmokeTrail', 'FXSparkGDI', 'FXtracersGDIDiscThrower', 'FXBlast01', 'FXBlast02', 'FXBullethitAlien', 'FXCloud4x', 'FXEmbersLight', 'FXExplosionBallB', 'FXExplosionBallD', 'FXFireBlast_5x5', 'FXFlakExplosionGDI_5x5', 'FXFlakExplosion_5x5', 'FXFlamesBW_6x6', 'FXNRMStar', 'FXNukeMarkA', 'FXPropaneBlast_6x6', 'FXRock01', 'FXSphereNRM'];
const EXTRA_2D_FX = ['FXFlamesBlue_6x6', 'FXRing01', 'FXSonicShockwave', 'FXSonicShock'];
const OUT_2D_FX_DIR = path.join(ROOT, 'iron_tide/assets/cnc4/gdi/fx');

function unpack(data) {
  if (data.length < 2 || data[1] !== 0xfb || (data[0] !== 0x10 && data[0] !== 0x90)) return data;
  const width = (data[0] & 0x80) ? 4 : 3;
  let expected = 0; for (let i = 0; i < width; i++) expected = expected * 256 + data[2 + i];
  let p = 2 + width; const out = Buffer.allocUnsafe(expected); let op = 0;
  while (p < data.length) {
    const a = data[p++]; let lit = 0, cnt = 0, off = 0, fin = false;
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
    const h = Buffer.alloc(16); fs.readSync(this.fd, h, 0, 16, 0);
    const count = h.readUInt32BE(8);
    const tbl = Buffer.alloc(Math.min(8 * 1024 * 1024, fs.statSync(filePath).size - 16));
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
    const buf = Buffer.alloc(e.sz); fs.readSync(this.fd, buf, 0, e.sz, e.off);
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
  const h = dds.readUInt32LE(12), w = dds.readUInt32LE(16);
  const pfFlags = dds.readUInt32LE(80), fourCC = dds.subarray(84, 88).toString('ascii'), rgbBits = dds.readUInt32LE(88);
  const rgba = new Uint8Array(w * h * 4), src = dds.subarray(128);
  if ((pfFlags & 0x4) && (fourCC === 'DXT1' || fourCC === 'DXT3' || fourCC === 'DXT5')) {
    const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2), blockBytes = fourCC === 'DXT1' ? 8 : 16;
    let p = 0;
    for (let by = 0; by < bh; by++) for (let bx = 0; bx < bw; bx++) {
      const alphas = new Uint8Array(16).fill(255); let cp = p;
      if (fourCC === 'DXT3') {
        for (let i = 0; i < 8; i++) { const b = src[p + i]; alphas[i * 2] = (b & 0xf) * 17; alphas[i * 2 + 1] = (b >> 4) * 17; }
        cp = p + 8;
      } else if (fourCC === 'DXT5') {
        const a0 = src[p], a1 = src[p + 1], lut = [a0, a1, 0, 0, 0, 0, 0, 0];
        if (a0 > a1) { for (let i = 1; i <= 6; i++) lut[i + 1] = Math.round(((7 - i) * a0 + i * a1) / 7); }
        else { for (let i = 1; i <= 4; i++) lut[i + 1] = Math.round(((5 - i) * a0 + i * a1) / 5); lut[6] = 0; lut[7] = 255; }
        let bits = BigInt(src[p + 2]) | (BigInt(src[p + 3]) << 8n) | (BigInt(src[p + 4]) << 16n) | (BigInt(src[p + 5]) << 24n) | (BigInt(src[p + 6]) << 32n) | (BigInt(src[p + 7]) << 40n);
        for (let i = 0; i < 16; i++) alphas[i] = lut[Number((bits >> BigInt(i * 3)) & 7n)];
        cp = p + 8;
      }
      const c0 = src.readUInt16LE(cp), c1 = src.readUInt16LE(cp + 2), bits = src.readUInt32LE(cp + 4);
      const col0 = rgb565(c0), col1 = rgb565(c1), cols = [col0, col1, [0, 0, 0], [0, 0, 0]];
      let dxt1Alpha = false;
      if (fourCC === 'DXT1' && c0 <= c1) { dxt1Alpha = true; cols[2] = [(col0[0] + col1[0]) >> 1, (col0[1] + col1[1]) >> 1, (col0[2] + col1[2]) >> 1]; }
      else { cols[2] = [Math.round((2 * col0[0] + col1[0]) / 3), Math.round((2 * col0[1] + col1[1]) / 3), Math.round((2 * col0[2] + col1[2]) / 3)]; cols[3] = [Math.round((col0[0] + 2 * col1[0]) / 3), Math.round((col0[1] + 2 * col1[1]) / 3), Math.round((col0[2] + 2 * col1[2]) / 3)]; }
      for (let py = 0; py < 4; py++) {
        const y = by * 4 + py; if (y >= h) continue;
        for (let px = 0; px < 4; px++) {
          const x = bx * 4 + px; if (x >= w) continue;
          const idx = py * 4 + px, ci = (bits >> (idx * 2)) & 3, dst = (y * w + x) * 4;
          rgba[dst] = cols[ci][0]; rgba[dst + 1] = cols[ci][1]; rgba[dst + 2] = cols[ci][2]; rgba[dst + 3] = (dxt1Alpha && ci === 3) ? 0 : alphas[idx];
        }
      }
      p += blockBytes;
    }
    return { width: w, height: h, rgba };
  }
  const isBgra = (dds.readUInt32LE(92) === 0x00ff0000);
  for (let i = 0; i < w * h; i++) {
    const s = i * 4, d = i * 4;
    rgba[d] = isBgra ? src[s + 2] : src[s]; rgba[d + 1] = src[s + 1]; rgba[d + 2] = isBgra ? src[s] : src[s + 2]; rgba[d + 3] = src[s + 3];
  }
  return { width: w, height: h, rgba };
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

fs.mkdirSync(OUT_DIR, { recursive: true });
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

const savedTex = new Set();
function saveTexture(texRow) {
  const fn = texRow.name.split(':')[1] + '.png';
  if (!savedTex.has(fn)) {
    savedTex.add(fn);
    let b = rawBin(texRow);
    let ddsOff = b.indexOf(Buffer.from('DDS '));
    let dds = ddsOff >= 0 ? b.subarray(ddsOff) : cdataBuf(texRow);
    const off2 = dds.indexOf(Buffer.from('DDS '));
    if (off2 > 0) dds = dds.subarray(off2);
    const img = decodeDDS(dds);
    fs.writeFileSync(path.join(OUT_DIR, fn), encodePng(img.width, img.height, img.rgba));
  }
  return fn;
}

for (const item of restoreOnly ? [] : CONTAINERS) {
  if (attackOnly && !['artillery_shell', 'condor_bomb'].includes(item.id)) continue;
  if (supplyOnly && item.kind !== 'supply') continue;
  let subEntries = [];
  let poses = [];
  if (item.meshOnly) {
    const mRow = byName.get(('W3DMesh:' + item.meshOnly).toLowerCase());
    if (!mRow) { console.log('[MISS MESH]', item.meshOnly); continue; }
    subEntries.push({ boneIdx: 0, subRow: mRow });
  } else {
    const contRow = byName.get(('W3DContainer:' + item.container).toLowerCase());
    if (!contRow) { console.log('[MISS]', item.container); continue; }
    const cb = rawBin(contRow);
    const subCnt = cb.readUInt32LE(8), subPtr = cb.readUInt32LE(12);
    let hierRow = byName.get(('W3DHierarchy:' + item.container).toLowerCase());
    if (!hierRow) {
      for (const pair of contRow.references) {
        const r = byId.get(`${pair[0]}:${pair[1]}`);
        if (r && r.name.startsWith('W3DHierarchy:')) { hierRow = r; break; }
      }
    }
    if (hierRow) {
      const sb = rawBin(hierRow);
      const boneCount = sb.readUInt32LE(4), bonePtr = sb.readUInt32LE(8);
      for (let i = 0; i < boneCount; i++) {
        const p = bonePtr + i * 100;
        const parent = sb.readInt32LE(p + 4);
        let tr = [sb.readFloatLE(p + 8), sb.readFloatLE(p + 12), sb.readFloatLE(p + 16)];
        let rq = [sb.readFloatLE(p + 20), sb.readFloatLE(p + 24), sb.readFloatLE(p + 28), sb.readFloatLE(p + 32)];
        if (parent >= 0 && poses[parent]) {
          const [pt, pq] = poses[parent];
          const rt = rotate(pq, tr);
          tr = [pt[0] + rt[0], pt[1] + rt[1], pt[2] + rt[2]];
          rq = mul(pq, rq);
        }
        poses.push([tr, rq]);
      }
    }
    for (let i = 0; i < subCnt; i++) {
      const boneIdx = cb.readUInt32LE(subPtr + i * 16);
      const refIdx = cb.readUInt32LE(subPtr + i * 16 + 12);
      const refPair = contRow.references[refIdx - 1];
      if (!refPair) continue;
      const subRow = byId.get(`${refPair[0]}:${refPair[1]}`);
      if (!subRow || !subRow.name.startsWith('W3DMesh:')) continue;
      subEntries.push({ boneIdx, subRow });
    }
  }

  const pieces = [];
  for (const { boneIdx, subRow } of subEntries) {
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
        if (refObj && refObj.name.startsWith('Texture:')) material[key] = saveTexture(refObj);
      } else if (typ === 0xdf08df25) {
        const len = mb.readUInt32LE(ptr + 12), off = mb.readUInt32LE(ptr + 16), arr = [];
        for (let fi = 0; fi < len; fi++) arr.push(mb.readFloatLE(off + fi * 4));
        constants[key] = arr;
      } else if (typ === 0xa3f84c3d) constants[key] = Boolean(mb[ptr + 12]);
    }

    // Parse all vertices in bind-pose world space + record primary bone
    const vData = [];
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
      let bestBone = boneIdx, bestW = -1;
      const pos = [0, 0, 0], nrm = [0, 0, 0];
      for (let j = 0; j < 4; j++) {
        const w = w0[j];
        if (w <= 0) continue;
        const k = palette.length ? (palette[i0[j]] ?? boneIdx) : boneIdx;
        if (w > bestW) { bestW = w; bestBone = k; }
        const [bt, bq] = poses[k] || [[0, 0, 0], [0, 0, 0, 1]];
        const rv = rotate(bq, fields['p' + j] ? readVec('p' + j, p0) : p0);
        const rn = rotate(bq, fields['n' + j] ? readVec('n' + j, n0) : n0);
        const frac = w / total;
        pos[0] += (bt[0] + rv[0]) * frac; pos[1] += (bt[1] + rv[1]) * frac; pos[2] += (bt[2] + rv[2]) * frac;
        nrm[0] += rn[0] * frac; nrm[1] += rn[1] * frac; nrm[2] += rn[2] * frac;
      }
      vData.push({ bone: bestBone, pos: cv(pos), nrm: cv(nrm), uv: t0 });
    }

    const triCount = mb.readUInt32LE(52), triPtr = mb.readUInt32LE(56);
    const tris = [];
    for (let ti = 0; ti < triCount; ti++) {
      const tOff = mb.readUInt32LE(triPtr + ti * 24 + 4);
      tris.push([mb.readUInt32LE(tOff), mb.readUInt32LE(tOff + 4), mb.readUInt32LE(tOff + 8)]);
    }

    if (item.kind === 'wreck') {
      // Split skinned COL mesh into independent rigid 3D debris chunks per bone!
      const buckets = new Map();
      for (const tri of tris) {
        const bk = vData[tri[0]].bone;
        if (!buckets.has(bk)) buckets.set(bk, []);
        buckets.get(bk).push(tri);
      }
      for (const [bk, btris] of buckets.entries()) {
        if (btris.length < 2) continue;
        const remap = new Map();
        const localIdx = [];
        let cx = 0, cy = 0, cz = 0;
        const usedVerts = [];
        for (const tri of btris) {
          for (const vi of tri) {
            if (!remap.has(vi)) {
              remap.set(vi, usedVerts.length);
              usedVerts.push(vData[vi]);
              cx += vData[vi].pos[0]; cy += vData[vi].pos[1]; cz += vData[vi].pos[2];
            }
            localIdx.push(remap.get(vi));
          }
        }
        const nUsed = usedVerts.length;
        const center = [cx / nUsed, cy / nUsed, cz / nUsed];
        const verts = [], normals = [], uv = [];
        for (const vd of usedVerts) {
          verts.push(Number((vd.pos[0] - center[0]).toFixed(4)), Number((vd.pos[1] - center[1]).toFixed(4)), Number((vd.pos[2] - center[2]).toFixed(4)));
          normals.push(Number(vd.nrm[0].toFixed(4)), Number(vd.nrm[1].toFixed(4)), Number(vd.nrm[2].toFixed(4)));
          uv.push(Number(vd.uv[0].toFixed(5)), Number(vd.uv[1].toFixed(5)));
        }
        pieces.push({
          name: `${subRow.name.split(':')[1]}_B${bk}`,
          bone: bk,
          center: center.map(v => Number(v.toFixed(3))),
          shader,
          material,
          constants,
          vertices: verts,
          normals,
          uv,
          indices: localIdx,
        });
      }
    } else {
      const verts = [], normals = [], uv = [], indices = [];
      for (const vd of vData) {
        verts.push(Number(vd.pos[0].toFixed(4)), Number(vd.pos[1].toFixed(4)), Number(vd.pos[2].toFixed(4)));
        normals.push(Number(vd.nrm[0].toFixed(4)), Number(vd.nrm[1].toFixed(4)), Number(vd.nrm[2].toFixed(4)));
        uv.push(Number(vd.uv[0].toFixed(5)), Number(vd.uv[1].toFixed(5)));
      }
      for (const t of tris) indices.push(t[0], t[1], t[2]);
      pieces.push({
        name: subRow.name.split(':')[1],
        bone: boneIdx,
        center: [0, 0, 0],
        shader,
        material,
        constants,
        vertices: verts,
        normals,
        uv,
        indices,
      });
    }
  }
  fs.writeFileSync(path.join(OUT_DIR, item.id + '.json'), JSON.stringify({ id: item.id, container: item.container || item.meshOnly, kind: item.kind, pieces }));
  console.log(`[OK] ${item.id} (${item.container || item.meshOnly}): chunks=${pieces.length}, tris=${pieces.reduce((s, p) => s + p.indices.length / 3, 0)}`);
}

fs.mkdirSync(OUT_2D_FX_DIR, { recursive: true });
for (const texName of restoreOnly ? RESTORE_FX : supplyOnly ? [] : (attackOnly ? ATTACK_FX : [...EXTRA_2D_FX, ...ATTACK_FX, ...RESTORE_FX])) {
  const row = byName.get(('Texture:' + texName).toLowerCase());
  if (!row) { console.log('[MISS 2D FX]', texName); continue; }
  let b = rawBin(row);
  let ddsOff = b.indexOf(Buffer.from('DDS '));
  let dds = ddsOff >= 0 ? b.subarray(ddsOff) : cdataBuf(row);
  const off2 = dds.indexOf(Buffer.from('DDS '));
  if (off2 > 0) dds = dds.subarray(off2);
  const img = decodeDDS(dds);
  fs.writeFileSync(path.join(OUT_2D_FX_DIR, texName + '.png'), encodePng(img.width, img.height, img.rgba));
  console.log(`[OK 2D FX] ${texName}.png (${img.width}x${img.height})`);
}

staticBig.close();
globalBig.close();
