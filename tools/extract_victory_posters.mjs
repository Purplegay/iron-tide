import fs from 'node:fs';
import path from 'node:path';
import { encodePng } from '../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..');
const RA3_BIG = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer Red Alert 3 Uprising/Data/Apt.big';
const CNC4_BIG = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data/Apt.big';
const SEP = String.fromCharCode(92);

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
    data.copy(out, op, p, p + lit);
    op += lit;
    p += lit;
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
    const tbl = Buffer.alloc(Math.min(8 * 1024 * 1024, fs.statSync(filePath).size - 16));
    fs.readSync(this.fd, tbl, 0, tbl.length, 16);
    this.entries = new Map();
    let pos = 0;
    for (let i = 0; i < count; i++) {
      const off = tbl.readUInt32BE(pos), sz = tbl.readUInt32BE(pos + 4);
      pos += 8;
      const end = tbl.indexOf(0, pos);
      const name = tbl.subarray(pos, end).toString('ascii');
      pos = end + 1;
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

function parseManifest(buf) {
  const count = buf.readUInt32LE(16);
  const refsBase = 52 + count * 48;
  const namesBase = refsBase + buf.readUInt32LE(36) + buf.readUInt32LE(40);
  const rows = [];
  let offset = 8;
  for (let i = 0; i < count; i++) {
    const p = 52 + i * 48;
    const nameOff = buf.readUInt32LE(p + 24), sz = buf.readUInt32LE(p + 32);
    const s = namesBase + nameOff, e = buf.indexOf(0, s);
    rows.push({ name: buf.subarray(s, e).toString('utf8'), offset, sz });
    offset += sz;
  }
  return rows;
}

function rgb565(c) {
  return [
    Math.round(((c >> 11) & 31) * 255 / 31),
    Math.round(((c >> 5) & 63) * 255 / 63),
    Math.round((c & 31) * 255 / 31),
  ];
}

function decodeDDS(dds) {
  const h = dds.readUInt32LE(12), w = dds.readUInt32LE(16);
  const pfFlags = dds.readUInt32LE(80);
  const fourCC = dds.subarray(84, 88).toString('ascii');
  const rgbBits = dds.readUInt32LE(88);
  const rgba = new Uint8Array(w * h * 4);
  const src = dds.subarray(128);
  if ((pfFlags & 0x4) && (fourCC === 'DXT1' || fourCC === 'DXT3' || fourCC === 'DXT5')) {
    const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2);
    const blockBytes = fourCC === 'DXT1' ? 8 : 16;
    let p = 0;
    for (let by = 0; by < bh; by++) {
      for (let bx = 0; bx < bw; bx++) {
        const alphas = new Uint8Array(16).fill(255);
        let cp = p;
        if (fourCC === 'DXT3') {
          for (let i = 0; i < 8; i++) {
            const byte = src[p + i];
            alphas[i * 2] = (byte & 0xf) * 17;
            alphas[i * 2 + 1] = (byte >> 4) * 17;
          }
          cp = p + 8;
        } else if (fourCC === 'DXT5') {
          const a0 = src[p], a1 = src[p + 1], lut = [a0, a1, 0, 0, 0, 0, 0, 0];
          if (a0 > a1) {
            for (let i = 1; i <= 6; i++) lut[i + 1] = Math.round(((7 - i) * a0 + i * a1) / 7);
          } else {
            for (let i = 1; i <= 4; i++) lut[i + 1] = Math.round(((5 - i) * a0 + i * a1) / 5);
            lut[6] = 0;
            lut[7] = 255;
          }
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
          cols[2] = [Math.round((col0[0] + col1[0]) / 2), Math.round((col0[1] + col1[1]) / 2), Math.round((col0[2] + col1[2]) / 2)];
          dxt1Alpha = true;
        } else {
          cols[2] = [Math.round((2 * col0[0] + col1[0]) / 3), Math.round((2 * col0[1] + col1[1]) / 3), Math.round((2 * col0[2] + col1[2]) / 3)];
          cols[3] = [Math.round((col0[0] + 2 * col1[0]) / 3), Math.round((col0[1] + 2 * col1[1]) / 3), Math.round((col0[2] + 2 * col1[2]) / 3)];
        }
        for (let i = 0; i < 16; i++) {
          const px = bx * 4 + (i & 3), py = by * 4 + (i >> 2);
          if (px >= w || py >= h) continue;
          const idx = (bits >>> (i * 2)) & 3;
          const o = (py * w + px) * 4;
          rgba[o] = cols[idx][0];
          rgba[o + 1] = cols[idx][1];
          rgba[o + 2] = cols[idx][2];
          rgba[o + 3] = (dxt1Alpha && idx === 3) ? 0 : alphas[i];
        }
        p += blockBytes;
      }
    }
  } else if (rgbBits === 32) {
    const isBgra = (dds.readUInt32LE(92) === 0x00ff0000);
    for (let i = 0; i < w * h; i++) {
      const s = i * 4, o = i * 4;
      rgba[o] = isBgra ? src[s + 2] : src[s];
      rgba[o + 1] = src[s + 1];
      rgba[o + 2] = isBgra ? src[s] : src[s + 2];
      rgba[o + 3] = src[s + 3];
    }
  } else if (rgbBits === 24) {
    for (let i = 0; i < w * h; i++) {
      const s = i * 3, o = i * 4;
      rgba[o] = src[s + 2];
      rgba[o + 1] = src[s + 1];
      rgba[o + 2] = src[s];
      rgba[o + 3] = 255;
    }
  }
  return { w, h, rgba };
}

function cropRgba(img, x0, y0, x1, y1) {
  const cw = x1 - x0, ch = y1 - y0;
  const out = new Uint8Array(cw * ch * 4);
  for (let y = 0; y < ch; y++) {
    const srcOff = ((y0 + y) * img.w + x0) * 4;
    out.set(img.rgba.subarray(srcOff, srcOff + cw * 4), y * cw * 4);
  }
  return { w: cw, h: ch, rgba: out };
}

function loadEndGamePages(bigPath) {
  const b = new BigArchive(bigPath);
  const base = `data${SEP}aptui${SEP}tacticalendgamedialog`;
  const rows = parseManifest(b.read(base + '.manifest'));
  const bin = b.read(base + '.bin');
  const pages = new Map();
  const mapping = new Map();
  const rects = new Map();
  for (const r of rows) {
    const part = bin.subarray(r.offset, r.offset + r.sz);
    if (r.name.startsWith('Texture:')) {
      const pageKey = r.name.split('_').pop();
      const ddsOff = part.indexOf(Buffer.from('DDS '));
      if (ddsOff >= 0) pages.set(pageKey, decodeDDS(part.subarray(ddsOff)));
    } else if (r.name.includes('AptDatData')) {
      for (const m of part.toString('ascii').matchAll(/(\d+)->(\w+)/g)) {
        mapping.set(Number(m[1]), m[2]);
      }
    } else if (r.name.startsWith('AptGeometryData:')) {
      const s = part.subarray(16).toString('ascii');
      const m = s.match(/tc:255:255:255:255:(\d+):([-.0-9]+):([-.0-9]+):([-.0-9]+):([-.0-9]+):([-.0-9]+):([-.0-9]+)/);
      if (!m) continue;
      const idx = Number(m[1]);
      const [a, b_, c, d, tx, ty] = m.slice(2).map(Number);
      const pts = [];
      for (const line of s.split(/\r?\n/)) {
        if (line.startsWith('t ')) {
          for (const k of line.slice(2).replace(/\0/g, '').split(':')) pts.push(Number(k));
        }
      }
      const xs = pts.filter((_, i) => i % 2 === 0);
      const ys = pts.filter((_, i) => i % 2 === 1);
      const ux = xs.map((x, i) => a * x + c * ys[i] + tx);
      const uy = xs.map((x, i) => b_ * x + d * ys[i] + ty);
      rects.set(idx, [
        Math.max(0, Math.round(Math.min(...ux))),
        Math.max(0, Math.round(Math.min(...uy))),
        Math.round(Math.max(...ux)),
        Math.round(Math.max(...uy)),
      ]);
    }
  }
  b.close();
  return { pages, mapping, rects };
}

function saveCrop(apt, imgIdx, relOutPath) {
  const pageKey = apt.mapping.get(imgIdx);
  const page = apt.pages.get(pageKey);
  const rect = apt.rects.get(imgIdx);
  if (!page || !rect) throw new Error(`Missing imgIdx=${imgIdx} (page=${pageKey}, rect=${rect})`);
  const [x0, y0, x1, y1] = rect;
  const cropped = cropRgba(page, x0, y0, Math.min(page.w, x1), Math.min(page.h, y1));
  const outPath = path.join(ROOT, relOutPath);
  fs.mkdirSync(path.dirname(outPath), { recursive: true });
  fs.writeFileSync(outPath, encodePng(cropped.w, cropped.h, cropped.rgba));
  console.log(`Wrote ${relOutPath} (${cropped.w}x${cropped.h}) from page=${pageKey} rect=${rect.join(',')}`);
}

const ra3 = loadEndGamePages(RA3_BIG);
// imgIdx 3 -> Allied victory (page 2), 5 -> Soviet victory (page 3), 7 -> Empire victory (page 3)
saveCrop(ra3, 7, 'iron_tide/assets/ra3/ui/victory/japan.png');

const cnc4 = loadEndGamePages(CNC4_BIG);
// imgIdx 3 -> GDI victory emblem (page 001), 8 -> Nod victory emblem (page 001)
saveCrop(cnc4, 3, 'iron_tide/assets/cnc4/ui/victory/gdi.png');
saveCrop(cnc4, 8, 'iron_tide/assets/cnc4/ui/victory/nod.png');
