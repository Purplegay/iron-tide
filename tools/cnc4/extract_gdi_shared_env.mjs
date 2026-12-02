import fs from 'node:fs';
import path from 'node:path';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const ASSET_OUT = path.join(ROOT, 'iron_tide/assets/cnc4/gdi');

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

function rgb565(c) {
  return [Math.round(((c >> 11) & 31) * 255 / 31), Math.round(((c >> 5) & 63) * 255 / 63), Math.round((c & 31) * 255 / 31)];
}

function decodeDDS(dds) {
  const h = dds.readUInt32LE(12), w = dds.readUInt32LE(16);
  const pfFlags = dds.readUInt32LE(80), fourCC = dds.subarray(84, 88).toString('ascii'), rgbBits = dds.readUInt32LE(88);
  const rgba = new Uint8Array(w * h * 4), src = dds.subarray(128);
  if ((pfFlags & 0x4) && (fourCC === 'DXT1' || fourCC === 'DXT3' || fourCC === 'DXT5')) {
    const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2), bs = fourCC === 'DXT1' ? 8 : 16;
    let p = 0;
    for (let by = 0; by < bh; by++) for (let bx = 0; bx < bw; bx++) {
      const alphas = new Uint8Array(16).fill(255);
      let cp = p;
      if (fourCC === 'DXT5') {
        const a0 = src[p], a1 = src[p + 1], lut = [a0, a1, 0, 0, 0, 0, 0, 0];
        if (a0 > a1) { for (let i = 1; i <= 6; i++) lut[i + 1] = Math.round(((7 - i) * a0 + i * a1) / 7); }
        else { for (let i = 1; i <= 4; i++) lut[i + 1] = Math.round(((5 - i) * a0 + i * a1) / 5); lut[6] = 0; lut[7] = 255; }
        let bits = BigInt(src[p + 2]) | (BigInt(src[p + 3]) << 8n) | (BigInt(src[p + 4]) << 16n) | (BigInt(src[p + 5]) << 24n) | (BigInt(src[p + 6]) << 32n) | (BigInt(src[p + 7]) << 40n);
        for (let i = 0; i < 16; i++) alphas[i] = lut[Number((bits >> BigInt(i * 3)) & 7n)];
        cp = p + 8;
      }
      const c0 = src.readUInt16LE(cp), c1 = src.readUInt16LE(cp + 2), bits = src.readUInt32LE(cp + 4);
      const col0 = rgb565(c0), col1 = rgb565(c1);
      const cols = [col0, col1, [Math.round((2 * col0[0] + col1[0]) / 3), Math.round((2 * col0[1] + col1[1]) / 3), Math.round((2 * col0[2] + col1[2]) / 3)], [Math.round((col0[0] + 2 * col1[0]) / 3), Math.round((col0[1] + 2 * col1[1]) / 3), Math.round((col0[2] + 2 * col1[2]) / 3)]];
      for (let py = 0; py < 4; py++) for (let px = 0; px < 4; px++) {
        const y = by * 4 + py, x = bx * 4 + px; if (y >= h || x >= w) continue;
        const idx = py * 4 + px, ci = (bits >> (idx * 2)) & 3, dst = (y * w + x) * 4;
        rgba[dst] = cols[ci][0]; rgba[dst + 1] = cols[ci][1]; rgba[dst + 2] = cols[ci][2]; rgba[dst + 3] = alphas[idx];
      }
      p += bs;
    }
    return { width: w, height: h, rgba };
  }
  if (rgbBits === 32) {
    for (let i = 0; i < w * h; i++) { rgba[i*4]=src[i*4+2]; rgba[i*4+1]=src[i*4+1]; rgba[i*4+2]=src[i*4]; rgba[i*4+3]=src[i*4+3]; }
    return { width: w, height: h, rgba };
  }
  throw new Error('Unsupported DDS ' + fourCC + ' ' + rgbBits);
}

for (const [bigName, stream] of [['StaticStream.big', 'static'], ['GlobalStream.big', 'global']]) {
  const bigPath = path.join(GAME_DATA, bigName);
  const fd = fs.openSync(bigPath, 'r');
  const h = Buffer.alloc(16); fs.readSync(fd, h, 0, 16, 0);
  const count = h.readUInt32BE(8);
  const tbl = Buffer.alloc(Math.min(4 * 1024 * 1024, fs.statSync(bigPath).size - 16));
  fs.readSync(fd, tbl, 0, tbl.length, 16);
  const entries = new Map();
  let pos = 0;
  for (let i = 0; i < count; i++) {
    const off = tbl.readUInt32BE(pos), sz = tbl.readUInt32BE(pos + 4); pos += 8;
    const end = tbl.indexOf(0, pos);
    const name = tbl.subarray(pos, end).toString('ascii'); pos = end + 1;
    entries.set(name.toLowerCase(), { name, off, sz });
  }
  const readEnt = name => {
    const e = entries.get(name.toLowerCase());
    if (!e) return null;
    const b = Buffer.alloc(e.sz); fs.readSync(fd, b, 0, e.sz, e.off);
    return unpack(b);
  };
  const m = readEnt(`data\\${stream}.manifest`);
  const bin = readEnt(`data\\${stream}.bin`);
  const cnt = m.readUInt32LE(16);
  const refsBase = 52 + cnt * 48;
  const namesBase = refsBase + m.readUInt32LE(36) + m.readUInt32LE(40);
  let off = 8;
  for (let i = 0; i < cnt; i++) {
    const p = 52 + i * 48;
    const type = m.readUInt32LE(p), inst = m.readUInt32LE(p + 4);
    const typeHash = m.readUInt32LE(p + 8), instHash = m.readUInt32LE(p + 12);
    const nameOff = m.readUInt32LE(p + 24), sz = m.readUInt32LE(p + 32);
    const s = namesBase + nameOff, e = m.indexOf(0, s);
    const name = m.subarray(s, e).toString('utf8');
    if (/GDI_Scroll|GDI_Env_cube/i.test(name)) {
      const raw = bin.subarray(off, off + sz);
      let ddsOff = raw.indexOf(Buffer.from('DDS '));
      let dds = ddsOff >= 0 ? raw.subarray(ddsOff) : readEnt(`data\\${stream}\\cdata\\${type.toString(16).padStart(8,'0')}.${typeHash.toString(16).padStart(8,'0')}.${inst.toString(16).padStart(8,'0')}.${instHash.toString(16).padStart(8,'0')}.cdata`);
      if (dds) {
        const o2 = dds.indexOf(Buffer.from('DDS '));
        if (o2 > 0) dds = dds.subarray(o2);
        const shortName = name.split(':')[1];
        const dwCaps2 = dds.readUInt32LE(112);
        const isCube = (dwCaps2 & 0x200) !== 0;
        console.log('FOUND in', bigName, ':', name, 'w=', dds.readUInt32LE(16), 'h=', dds.readUInt32LE(12), 'fourCC=', dds.subarray(84,88).toString('ascii'), 'isCube=', isCube);
        if (isCube) {
          fs.writeFileSync(path.join(ASSET_OUT, shortName + '.dds'), dds);
        } else {
          const img = decodeDDS(dds);
          fs.writeFileSync(path.join(ASSET_OUT, shortName + '.png'), encodePng(img.width, img.height, img.rgba));
        }
      }
    }
    off += sz;
  }
  fs.closeSync(fd);
}
