import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';

const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const OUT_DIR = 'C:/Users/admin/IronTide/iron_tide/assets/cnc4/gdi/fx';

const WANTED_TEXTURES = [
  // Laser.fx dual textures (GDIVehicleAE, GDIStructureD)
  'FXGDIHealingBeam', 'FXCloudCR01',
  'FXGDILaser',
  'FXEnergyBeam',
  'FXGDILaser_Secondary',
  'FXGDILaser_Veteran',
  'FXGDILaser_Veteran_Secondary',
  'FXRailDistort02',
  'FXObeliskLaser',
  'FXObeliskLaserHeroic',
  'FXLaserOverlay',
  'FXGravityLaser',
  'FXSightLaser',
  'FXAlienAABeam02',
  'FXGDIShellTrail',
  'FXGradientCookie',
  // Native C&C4 projectiles, tracers & missile trails (GDICannonProjectiles, GDIAircraftAProps, GDIStructureDProps)
  'FXGDICannon',
  'FXGDICannon_Veteran',
  'FXGDICannonFlash_5x5',
  'FXMissileStreak',
  'FXTracerGDI',
  'FXTracerGDIAPAmmo',
  'FXTracerGDIAPAmmoHeroic',
  'FXShell01',
  'FXPlasmaDisk',
  // Muzzle flash, flares, sparks, fire scrolls
  'FXGDICannonFlash',
  'FXLenzFlare01',
  'FXLenzFlare03',
  'FXLenzFlare04',
  'FXEmbersLight_Blue',
  'FXFireScroll',
  'FXFireScroll2',
  // Flipbooks (6x6 / 4x4 / 2x2) & smoke
  'FXPropaneBlast_6x6_02',
  'FXFlamesOrange_6x6',
  'FXArtilleryBlast02_6x6',
  'FXArtilleryBlast_4x4',
  'FXSmoke4x',
  'FXSmoke2x2_01',
  'FXSmokeBallB',
];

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
    const nameOff = buf.readUInt32LE(p + 24);
    const sz = buf.readUInt32LE(p + 32), rsz = buf.readUInt32LE(p + 36), isz = buf.readUInt32LE(p + 40);
    const s = namesBase + nameOff, e = buf.indexOf(0, s);
    const name = buf.subarray(s, e).toString('utf8');
    rows.push({ name, stream, type, inst, typeHash, instHash, offset, sz });
    offset += sz; relo += rsz; imp += isz;
  }
  return rows;
}

function rgb565(c) {
  return [Math.round(((c >> 11) & 31) * 255 / 31), Math.round(((c >> 5) & 63) * 255 / 63), Math.round((c & 31) * 255 / 31)];
}

function decodeDDS(dds) {
  if (dds.subarray(0, 4).toString('ascii') !== 'DDS ') throw new Error('Invalid DDS magic');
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
  throw new Error('Unsupported DDS: ' + fourCC + ' bits=' + rgbBits);
}

function crc32(buf) {
  let c = 0xffffffff;
  for (let i = 0; i < buf.length; i++) { c ^= buf[i]; for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1)); }
  return (c ^ 0xffffffff) >>> 0;
}
function pngChunk(type, data) {
  const b = Buffer.alloc(12 + data.length);
  b.writeUInt32BE(data.length, 0); b.write(type, 4, 4, 'ascii'); data.copy(b, 8);
  b.writeUInt32BE(crc32(b.subarray(4, 8 + data.length)), 8 + data.length);
  return b;
}
function encodePng(w, h, rgba) {
  const raw = Buffer.alloc((w * 4 + 1) * h);
  for (let y = 0; y < h; y++) {
    raw[y * (w * 4 + 1)] = 0;
    Buffer.from(rgba.buffer, rgba.byteOffset + y * w * 4, w * 4).copy(raw, y * (w * 4 + 1) + 1);
  }
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 6;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), pngChunk('IHDR', ihdr), pngChunk('IDAT', zlib.deflateSync(raw)), pngChunk('IEND', Buffer.alloc(0))]);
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
const rawBin = r => streams[r.stream].bin.subarray(r.offset, r.offset + r.sz);
const cdataBuf = r => {
  const key = `data\\${r.stream}\\cdata\\${r.type.toString(16).padStart(8, '0')}.${r.typeHash.toString(16).padStart(8, '0')}.${r.inst.toString(16).padStart(8, '0')}.${r.instHash.toString(16).padStart(8, '0')}.cdata`;
  return streams[r.stream].big.read(key);
};

let ok = 0;
const selected = process.argv.length > 2 ? process.argv.slice(2) : WANTED_TEXTURES;
for (const name of selected) {
  if (!WANTED_TEXTURES.includes(name)) throw new Error('Unknown FX texture: ' + name);
  const row = byName.get(('texture:' + name).toLowerCase());
  if (!row) { console.log('[MISS]', name); continue; }
  let b = rawBin(row);
  let off = b.indexOf(Buffer.from('DDS '));
  let dds = off >= 0 ? b.subarray(off) : cdataBuf(row);
  if (!dds) { console.log('[NO_DDS]', name); continue; }
  const off2 = dds.indexOf(Buffer.from('DDS '));
  if (off2 > 0) dds = dds.subarray(off2);
  const img = decodeDDS(dds);
  fs.writeFileSync(path.join(OUT_DIR, name + '.png'), encodePng(img.width, img.height, img.rgba));
  console.log('[OK]', name + '.png', img.width + 'x' + img.height);
  ok++;
}
staticBig.close(); globalBig.close();
console.log('Extracted', ok, '/', selected.length, 'native C&C4 FX textures.');
if (ok !== selected.length) process.exitCode = 1;
