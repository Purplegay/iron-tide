import fs from 'node:fs';
import path from 'node:path';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const XML_ROOT = path.join(ROOT, 'refs/ea-modding-support/Tiberian Twilight/Xml');
const GAME = path.join(ROOT, 'iron_tide');
const OUT_DIR = path.join(GAME, 'assets/cnc4/gdi/ui/entitlements');
const REF_CATALOG = path.join(ROOT, 'refs/cnc4-gdi/commander_entitlement_catalog.json');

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
    for (let j = 0; j < refCnt; j++) {
      references.push([buf.readUInt32LE(refsBase + refOff + j * 8), buf.readUInt32LE(refsBase + refOff + j * 8 + 4)]);
    }
    rows.push({ name, stream, type, inst, typeHash, instHash, offset, sz, relo, rsz, imp, isz, references });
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
  throw new Error(`Unsupported DDS format: fourCC=${fourCC} rgbBits=${rgbBits}`);
}

function cropRgba(img, x, y, w, h) {
  const out = new Uint8Array(w * h * 4);
  for (let row = 0; row < h; row++) {
    const srcOff = ((y + row) * img.width + x) * 4;
    out.set(img.rgba.subarray(srcOff, srcOff + w * 4), row * w * 4);
  }
  return out;
}

function parseCsf(buf) {
  const map = new Map();
  if (!buf || buf.length < 24) return map;
  const numLabels = buf.readUInt32LE(8);
  let pos = 24;
  for (let i = 0; i < numLabels && pos + 12 <= buf.length; i++) {
    const magic = buf.subarray(pos, pos + 4).toString('ascii');
    if (magic !== ' LBL' && magic !== 'LBL ') break;
    pos += 4;
    const strCnt = buf.readUInt32LE(pos); pos += 4;
    const lblLen = buf.readUInt32LE(pos); pos += 4;
    const label = buf.subarray(pos, pos + lblLen).toString('ascii'); pos += lblLen;
    let text = '';
    for (let s = 0; s < strCnt; s++) {
      const sm = buf.subarray(pos, pos + 4).toString('ascii'); pos += 4;
      const slen = buf.readUInt32LE(pos); pos += 4;
      const chars = [];
      for (let c = 0; c < slen; c++) {
        const b0 = buf[pos++] ^ 0xff;
        const b1 = buf[pos++] ^ 0xff;
        chars.push(String.fromCharCode(b0 | (b1 << 8)));
      }
      if (s === 0) text = chars.join('');
      if (sm === 'WRTS' || sm === 'STRW') {
        const elen = buf.readUInt32LE(pos); pos += 4 + elen;
      }
    }
    map.set(label.toLowerCase(), text);
  }
  return map;
}

// ---------- Collect XML metadata ----------
const commanderData = JSON.parse(fs.readFileSync(path.join(GAME, 'data/cnc4_commander.json'), 'utf8'));
const gdiEntries = Object.entries(commanderData.entitlements).filter(([, v]) => v.faction === 'GDI');

const objMeta = new Map();
function walkXml(dir) {
  for (const ent of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, ent.name);
    if (ent.isDirectory()) walkXml(p);
    else if (ent.name.endsWith('.xml')) {
      const txt = fs.readFileSync(p, 'utf8');
      for (const m of txt.matchAll(/<(GameObject|UpgradeTemplate)\b([^>]*)>/g)) {
        const tag = m[1], attrs = m[2];
        const id = (attrs.match(/\bid="([^"]+)"/) || [])[1];
        if (!id) continue;
        const btn = (attrs.match(/\bButtonImage="([^"]+)"/) || [])[1]
          || (attrs.match(/\bGDIIconImage="([^"]+)"/) || [])[1] || '';
        const disp = (attrs.match(/\bDisplayName="([^"]+)"/) || [])[1] || '';
        const desc = (attrs.match(/\bDescription="([^"]+)"/) || [])[1] || '';
        const key = tag + ':' + id;
        if (!objMeta.has(key) || btn) objMeta.set(key, { btn, disp, desc });
      }
    }
  }
}
walkXml(XML_ROOT);

const powerMeta = new Map();
const ppTxt = fs.readFileSync(path.join(XML_ROOT, 'PlayerProgression/EntitlementPlayerPowers.xml'), 'utf8');
for (const m of ppTxt.matchAll(/<PowerEntitlementTemplate\b([^>]*)>/g)) {
  const attrs = m[1];
  const id = (attrs.match(/\bid="([^"]+)"/) || [])[1];
  powerMeta.set(id, {
    btn: (attrs.match(/\bButtonImage="([^"]+)"/) || [])[1] || '',
    disp: (attrs.match(/\bDisplayName="([^"]+)"/) || [])[1] || '',
    desc: (attrs.match(/\bDescription="([^"]+)"/) || [])[1] || '',
  });
}

// ---------- Open BIGs ----------
const engBig = new BigArchive(path.join(GAME_DATA, 'English.big'));
const csf = parseCsf(engBig.read('data\\gamestrings.csf'));
engBig.close();
console.log(`Parsed CSF strings: ${csf.size}`);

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
const texCache = new Map();
function getTextureRgba(texRow) {
  if (texCache.has(texRow.name)) return texCache.get(texRow.name);
  let b = rawBin(texRow);
  const ddsOff = b.indexOf(Buffer.from('DDS '));
  let dds = ddsOff >= 0 ? b.subarray(ddsOff) : cdataBuf(texRow);
  if (!dds) throw new Error('Missing DDS for ' + texRow.name);
  const off2 = dds.indexOf(Buffer.from('DDS '));
  if (off2 > 0) dds = dds.subarray(off2);
  const img = decodeDDS(dds);
  texCache.set(texRow.name, img);
  return img;
}

function findIconRow(iconName) {
  const exact = byName.get(('PackedTextureImage:' + iconName).toLowerCase());
  if (exact) return exact;
  // Also try Texture fallback or case-insensitive prefix match
  const tex = byName.get(('Texture:' + iconName).toLowerCase());
  if (tex) return tex;
  return null;
}

function extractIcon(iconName, outPath) {
  const row = findIconRow(iconName);
  if (!row) return false;
  if (row.name.startsWith('PackedTextureImage:')) {
    const b = rawBin(row);
    const w = b.readUInt32LE(8), h = b.readUInt32LE(12), x = b.readUInt32LE(16), y = b.readUInt32LE(20);
    const atlas = byId.get(`${row.references[0][0]}:${row.references[0][1]}`);
    fs.writeFileSync(outPath, encodePng(w, h, cropRgba(getTextureRgba(atlas), x, y, w, h)));
    return true;
  }
  const img = getTextureRgba(row);
  fs.writeFileSync(outPath, encodePng(img.width, img.height, img.rgba));
  return true;
}

fs.mkdirSync(OUT_DIR, { recursive: true });
fs.mkdirSync(path.dirname(REF_CATALOG), { recursive: true });

const catalog = [];
const extractedSet = new Set();
const missingIcons = [];

for (const [eid, row] of gdiEntries) {
  const meta = powerMeta.get(eid)
    || objMeta.get('GameObject:' + row.asset)
    || objMeta.get('UpgradeTemplate:' + row.asset)
    || { btn: '', disp: '', desc: '' };
  let iconName = meta.btn;
  if (!iconName && row.asset === 'Upgrade_Tech_Up_Rank0') iconName = 'Button_UpgradeGDITechTier1';
  if (!iconName && row.asset === 'Upgrade_Tech_Up_Rank1') iconName = 'Button_UpgradeGDITechTier2';
  if (!iconName && row.asset === 'Upgrade_Tech_Up_Rank2') iconName = 'Button_UpgradeGDITechTier3';

  let resIcon = '';
  if (row.unit && fs.existsSync(path.join(GAME, `assets/cnc4/gdi/${row.unit}/button.png`))) {
    resIcon = `res://assets/cnc4/gdi/${row.unit}/button.png`;
  } else if (row.asset === 'Upgrade_Tech_Up_Rank0') {
    resIcon = 'res://assets/cnc4/gdi/ui/tech_t1.png';
  } else if (row.asset === 'Upgrade_Tech_Up_Rank1') {
    resIcon = 'res://assets/cnc4/gdi/ui/tech_t2.png';
  } else if (row.asset === 'Upgrade_Tech_Up_Rank2') {
    resIcon = 'res://assets/cnc4/gdi/ui/tech_t3.png';
  } else if (iconName) {
    const outFile = path.join(OUT_DIR, `${iconName}.png`);
    let ok = fs.existsSync(outFile);
    if (!ok) ok = extractIcon(iconName, outFile);
    if (ok) {
      extractedSet.add(iconName);
      resIcon = `res://assets/cnc4/gdi/ui/entitlements/${iconName}.png`;
    } else {
      missingIcons.push({ eid, asset: row.asset, iconName });
    }
  }

  const dispCandidates = [
    meta.disp,
    'Name:' + row.asset,
    'Object:' + row.asset,
    'UpgradeName:' + row.asset,
  ].filter(Boolean);
  let nameEn = '';
  for (const k of dispCandidates) {
    const hit = csf.get(k.toLowerCase());
    if (hit) { nameEn = hit; break; }
  }
  const descCandidates = [
    meta.desc,
    'Desc:' + row.asset,
    'UpgradeDesc:' + row.asset,
  ].filter(Boolean);
  let descEn = '';
  for (const k of descCandidates) {
    const hit = csf.get(k.toLowerCase());
    if (hit) { descEn = hit.replace(/\s+/g, ' ').trim(); break; }
  }

  catalog.push({
    eid,
    faction: row.faction,
    class: row.class,
    level: row.level,
    kind: row.kind,
    asset: row.asset,
    unit: row.unit,
    icon_name: iconName,
    icon_res: resIcon,
    name_en: nameEn || row.asset,
    desc_en: descEn,
  });
}

staticBig.close();
globalBig.close();

fs.writeFileSync(REF_CATALOG, JSON.stringify(catalog, null, 2) + '\n', 'utf8');
console.log(`Catalog written: ${catalog.length} GDI entitlements, ${extractedSet.size} unique entitlement PNGs extracted, missing=${missingIcons.length}`);
if (missingIcons.length) {
  console.log('Missing icons:', missingIcons);
}
for (const c of catalog) {
  console.log(`${c.class.padEnd(7)} Lv${String(c.level).padStart(2)} ${c.kind.padEnd(11)} ${c.asset.padEnd(35)} ok=${c.icon_res ? 'Y' : 'N'} | ${c.name_en} :: ${c.desc_en.slice(0, 55)}`);
}
