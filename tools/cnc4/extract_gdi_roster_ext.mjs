import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { encodePng } from '../../ra2pipe/art_lib.mjs';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const XML_ROOT = path.join(ROOT, 'refs/ea-modding-support/Tiberian Twilight/Xml/GDI');
const XML_GLOBAL = path.join(ROOT, 'refs/ea-modding-support/Tiberian Twilight/Xml/GlobalData');
const VGMSTREAM = path.join(ROOT, 'refs/ra3-mirage/vgmstream/vgmstream-cli.exe');
const REF_OUT = path.join(ROOT, 'refs/cnc4-gdi');
const ASSET_OUT = path.join(ROOT, 'iron_tide/assets/cnc4/gdi');
const AUDIO_JSON = path.join(ROOT, 'iron_tide/data/cnc4_gdi_audio.json');

const NEW_ROSTER = [
  // Shared Engineer
  { id: 'C4GDI_ENGINEER', xml: 'Units/GDIInfantryJ.xml', isStructure: false },
  // Defense Units (10)
  { id: 'C4GDI_DOZER', xml: 'Units/GDIInfantryU.xml', isStructure: false },
  { id: 'C4GDI_SPARTAN', xml: 'Units/GDIVehicleY.xml', isStructure: false },
  { id: 'C4GDI_LANCER', xml: 'Units/GDIInfantryT.xml', isStructure: false },
  { id: 'C4GDI_ENFORCER', xml: 'Units/GDIInfantryS.xml', isStructure: false },
  { id: 'C4GDI_DEFENDER', xml: 'Units/GDIInfantryO.xml', isStructure: false },
  { id: 'C4GDI_RAIDER', xml: 'Units/GDIInfantryV.xml', isStructure: false },
  { id: 'C4GDI_ARMADILLO', xml: 'Units/GDIVehicleM.xml', isStructure: false },
  { id: 'C4GDI_CAPTAIN', xml: 'Units/GDIInfantryW.xml', isStructure: false },
  { id: 'C4GDI_RHINO', xml: 'Units/GDIVehicleAG.xml', isStructure: false },
  { id: 'C4GDI_JUGGERNAUT', xml: 'Units/GDIVehicleG.xml', isStructure: false },
  // Defense Structures (7)
  { id: 'C4GDI_BUNKER', xml: 'Structures/GDIStructureB.xml', isStructure: true },
  { id: 'C4GDI_TUNNEL', xml: 'Structures/GDIStructureE.xml', isStructure: true },
  { id: 'C4GDI_FALCON', xml: 'Structures/GDIStructureF.xml', isStructure: true },
  { id: 'C4GDI_FOCUS', xml: 'Structures/GDIStructureG.xml', isStructure: true },
  { id: 'C4GDI_SKYSTRIKE', xml: 'Structures/GDIStructureH.xml', isStructure: true },
  { id: 'C4GDI_CRYSTAL_SHIELD', xml: 'Structures/GDIStructureI.xml', isStructure: true },
  { id: 'C4GDI_ION_CANNON', xml: 'Structures/GDIStructureJ.xml', isStructure: true },
  // Support Units (10)
  { id: 'C4GDI_SHEPPARD', xml: 'Units/GDIVehicleAH.xml', isStructure: false },
  { id: 'C4GDI_HURRICANE', xml: 'Units/GDIAircraftC.xml', isStructure: false },
  { id: 'C4GDI_SPANNER', xml: 'Units/GDIAircraftO.xml', isStructure: false },
  { id: 'C4GDI_PALADIN', xml: 'Units/GDIAircraftP.xml', isStructure: false },
  { id: 'C4GDI_HAMMERHEAD', xml: 'Units/GDIAircraftQ.xml', isStructure: false },
  { id: 'C4GDI_FIREHAWK', xml: 'Units/GDIAircraftH.xml', isStructure: false },
  { id: 'C4GDI_CONDUCTOR', xml: 'Units/GDIVehicleAJ.xml', isStructure: false },
  { id: 'C4GDI_THUNDERHEAD', xml: 'Units/GDIVehicleAK.xml', isStructure: false },
  { id: 'C4GDI_ARCHANGEL', xml: 'Units/GDIAircraftD.xml', isStructure: false },
  { id: 'C4GDI_KODIAK', xml: 'Units/GDIAircraftF.xml', isStructure: false },
];

const POWER_AUDIO_MAP = {
  CNC4_POWER_SCOUT_DRONE: ['GDI_Power_ReconDrone', 'GDI_CrawlerCSupport_VoiceSelect'],
  CNC4_POWER_REPAIR_ZONE: ['GDI_Power_Repair', 'GDI_Generic_VehicleUpgrade'],
  CNC4_POWER_RESTORATION: ['GDI_Power_StatusRebootMS', 'GDI_Power_Repair'],
  CNC4_POWER_ENHANCE_CONSTRUCTION: ['GDI_Power_EnhanceConstruction', 'GDI_Generic_VehicleUpgrade'],
  CNC4_POWER_RAPID_FIRE: ['GDI_Power_Overkill', 'GDI_Generic_VehicleUpgrade'],
  CNC4_POWER_ENGINEER_ELITE: ['Gui_GDI_WarningFlareCursor', 'GDI_InfJEngineer_VoiceCreate'],
  CNC4_POWER_EMP_MINE_DROP: ['Gui_GDI_WarningFlareCursor', 'GDI_CrawlerBVehicle_DeployMS'],
  CNC4_POWER_PERSONAL_SHIELDS: ['GDI_Power_MirrorCoatMS', 'GDI_Power_Repair'],
  CNC4_POWER_SUPPLY_DROP: ['Gui_GDI_WarningFlareCursor', 'GDI_Generic_VehicleUpgrade'],
  CNC4_POWER_MIRROR_COAT: ['GDI_Power_MirrorCoatMS', 'GDI_Power_Repair'],
  CNC4_POWER_MASS_PROMOTION: ['GDI_Generic_VehicleUpgrade', 'GDI_Power_Overkill'],
  CNC4_POWER_RESONANCE: ['GDI_Power_Resonance', 'GDI_Power_Overkill'],
  CNC4_POWER_SONIC_ARTILLERY: ['GDI_Power_SonicArtilleryFireMS', 'GDI_Shockwave_SonicCannonFire'],
  CNC4_POWER_FIREHAWK_STRIKE: ['GDI_Power_FirehawkAirstrike_FlyByMS', 'GDI_Orca_AirA_RocketFire'],
  CNC4_POWER_SEISMIC_DISTURBANCE: ['GDI_Power_SonicArtilleryFireMS', 'VehicleMedium_DieExplosion'],
  CNC4_ION_CANNON_FIRE: ['GDI_IonCannon_StrJ_Fire', 'GDI_IonCannon_Fire', 'GDI_Power_SonicArtilleryFireMS'],
};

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
    const h = Buffer.alloc(16); fs.readSync(this.fd, h, 0, 16, 0);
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
    for (let j = 0; j < refCnt; j++) {
      references.push([buf.readUInt32LE(refsBase + refOff + j * 8), buf.readUInt32LE(refsBase + refOff + j * 8 + 4)]);
    }
    rows.push({ name, stream, type, inst, typeHash, instHash, offset, sz, relo, rsz, imp, isz, references });
    offset += sz; relo += rsz; imp += isz;
  }
  return rows;
}

// ---------- DDS Decoder ----------
function rgb565(c) {
  return [Math.round(((c >> 11) & 31) * 255 / 31), Math.round(((c >> 5) & 63) * 255 / 63), Math.round((c & 31) * 255 / 31)];
}
function decodeDDS(dds) {
  if (dds.subarray(0, 4).toString('ascii') !== 'DDS ') throw new Error('Invalid DDS magic');
  const h = dds.readUInt32LE(12), w = dds.readUInt32LE(16);
  const fourCC = dds.subarray(84, 88).toString('ascii');
  const rgbBits = dds.readUInt32LE(88);
  const src = dds.subarray(128);
  const rgba = new Uint8Array(w * h * 4);
  if (fourCC === 'DXT1' || fourCC === 'DXT3' || fourCC === 'DXT5') {
    const bw = Math.max(1, (w + 3) >> 2), bh = Math.max(1, (h + 3) >> 2);
    const blockBytes = fourCC === 'DXT1' ? 8 : 16;
    let p = 0;
    for (let by = 0; by < bh; by++) for (let bx = 0; bx < bw; bx++) {
      const alphas = new Uint8Array(16).fill(255);
      let cp = p;
      if (fourCC === 'DXT3') {
        for (let i = 0; i < 8; i++) { const b = src[p + i]; alphas[i * 2] = (b & 15) * 17; alphas[i * 2 + 1] = (b >> 4) * 17; }
        cp = p + 8;
      } else if (fourCC === 'DXT5') {
        const a0 = src[p], a1 = src[p + 1], lut = [a0, a1, 0, 0, 0, 0, 0, 0];
        if (a0 > a1) { for (let i = 1; i <= 6; i++) lut[i + 1] = Math.round(((7 - i) * a0 + i * a1) / 7); }
        else { for (let i = 1; i <= 4; i++) lut[i + 1] = Math.round(((5 - i) * a0 + i * a1) / 5); lut[6] = 0; lut[7] = 255; }
        let bits = BigInt(src[p + 2]) | (BigInt(src[p + 3]) << 8n) | (BigInt(src[p + 4]) << 16n) |
                   (BigInt(src[p + 5]) << 24n) | (BigInt(src[p + 6]) << 32n) | (BigInt(src[p + 7]) << 40n);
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

const cv = v => [v[0], v[2], -v[1]];
function rotate(q, v) {
  const [x, y, z, w] = q, [a, b, c] = v;
  const u = 2 * (y * c - z * b), vv = 2 * (z * a - x * c), t = 2 * (x * b - y * a);
  return [a + w * u + y * t - z * vv, b + w * vv + z * u - x * t, c + w * t + x * vv - y * u];
}
function mul(a, b) {
  const [x, y, z, w] = a, [X, Y, Z, W] = b;
  return [
    w * X + x * W + y * Z - z * Y,
    w * Y - x * Z + y * W + z * X,
    w * Z + x * Y - y * X + z * W,
    w * W - x * X - y * Y - z * Z,
  ];
}
function poid(s) {
  const b = Buffer.from(s.toLowerCase(), 'utf8');
  let h = b.length >>> 0, p = 0;
  while (p + 4 <= b.length) {
    h = (h + b.readUInt16LE(p)) >>> 0;
    const tmp = (((b.readUInt16LE(p + 2) ^ ((h << 5) >>> 0)) << 11) >>> 0);
    h = (h ^ tmp) >>> 0; h = (h + (h >>> 11)) >>> 0; p += 4;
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

function parseWavInfo(buf) {
  const channels = buf.readUInt16LE(22), sampleRate = buf.readUInt32LE(24), bitsPerSample = buf.readUInt16LE(34);
  let pos = 12, dataSize = 0;
  while (pos + 8 <= buf.length) {
    const id = buf.subarray(pos, pos + 4).toString('ascii'), sz = buf.readUInt32LE(pos + 4);
    if (id === 'data') { dataSize = sz; break; }
    pos += 8 + sz + (sz & 1);
  }
  return { sampleRate, channels, durMs: Math.round((1000 * (dataSize / (channels * (bitsPerSample / 8)))) / sampleRate) };
}

// ---------- Open BIG Archives ----------
console.log('Opening C&C4 BIG archives...');
const staticBig = new BigArchive(path.join(GAME_DATA, 'StaticStream.big'));
const globalBig = new BigArchive(path.join(GAME_DATA, 'GlobalStream.big'));
const audioBig = new BigArchive(path.join(GAME_DATA, 'EnglishAudio.big'));

const streams = {
  static: { big: staticBig, rows: parseManifest(staticBig.read('data\\static.manifest'), 'static'), bin: staticBig.read('data\\static.bin') },
  global: { big: globalBig, rows: parseManifest(globalBig.read('data\\global.manifest'), 'global'), bin: globalBig.read('data\\global.bin') },
  audio: { big: audioBig, rows: parseManifest(audioBig.read('data\\audio.manifest'), 'audio'), bin: audioBig.read('data\\audio.bin') },
};

const allRows = [...streams.static.rows, ...streams.global.rows, ...streams.audio.rows];
const byName = new Map(allRows.map(r => [r.name.toLowerCase(), r]));
const byId = new Map(allRows.map(r => [`${r.type}:${r.inst}`, r]));
const rawBin = r => streams[r.stream].bin.subarray(r.offset, r.offset + r.sz);
const cdataBuf = r => {
  const key = `data\\${r.stream}\\cdata\\${r.type.toString(16).padStart(8, '0')}.${r.typeHash.toString(16).padStart(8, '0')}.${r.inst.toString(16).padStart(8, '0')}.${r.instHash.toString(16).padStart(8, '0')}.cdata`;
  return streams[r.stream].big.read(key);
};

const containers = allRows.filter(r => r.name.startsWith('W3DContainer:')).map(r => r.name.slice(13));
const skels = allRows.filter(r => r.name.startsWith('W3DHierarchy:')).map(r => r.name.slice(13));
const animRows = allRows.filter(r => r.name.startsWith('W3DAnimation:'));
const texes = allRows.filter(r => r.name.startsWith('Texture:')).map(r => r.name.slice(8));

const texCache = new Map();
function getTextureRgba(texRow) {
  if (texCache.has(texRow.name)) return texCache.get(texRow.name);
  let b = rawBin(texRow);
  let ddsOff = b.indexOf(Buffer.from('DDS '));
  let dds = ddsOff >= 0 ? b.subarray(ddsOff) : cdataBuf(texRow);
  if (!dds) throw new Error('Missing DDS for ' + texRow.name);
  const off2 = dds.indexOf(Buffer.from('DDS '));
  if (off2 > 0) dds = dds.subarray(off2);
  const img = decodeDDS(dds);
  texCache.set(texRow.name, img);
  return img;
}
function saveTexturePng(texRow, outPath) {
  const img = getTextureRgba(texRow);
  fs.writeFileSync(outPath, encodePng(img.width, img.height, img.rgba));
}
function extractIcon(iconName, outPath) {
  const row = byName.get(('PackedTextureImage:' + iconName).toLowerCase());
  if (!row) return false;
  const b = rawBin(row);
  const w = b.readUInt32LE(8), h = b.readUInt32LE(12), x = b.readUInt32LE(16), y = b.readUInt32LE(20);
  const atlas = byId.get(`${row.references[0][0]}:${row.references[0][1]}`);
  fs.writeFileSync(outPath, encodePng(w, h, cropRgba(getTextureRgba(atlas), x, y, w, h)));
  return true;
}

// Build bone hash dictionary from all GDI XML + common bone names
const boneNames = new Map();
const regBone = s => { if (s) boneNames.set(poid(s), s); };
for (const base of ['ROOT', 'ROOTTRANSFORM', 'TURRET', 'TURRET01', 'TURRET02', 'PITCH', 'BARREL', 'BARREL01', 'BARREL02', 'MUZZLE', 'CHASSIS', 'HULL', 'BONE_ROOT', 'FXWEAPON', 'FXMUZZLE', 'B_HIPS', 'B_SPINE', 'B_HEAD', 'B_GUN', 'SHIELD']) regBone(base);
for (let i = 1; i <= 16; i++) {
  const n = String(i).padStart(2, '0');
  for (const pre of ['FXWEAPON', 'FX_WEAPON', 'FXMUZZLE', 'FX_MUZZLE', 'FXMUZZLEFLASH', 'FX_MUZZLEFLASH', 'FXCANNON', 'FX_CANNON', 'FXROCKET', 'FX_ROCKET', 'FXLASER', 'FX_LASER', 'FXAA', 'FX_AA', 'FXEXHAUST', 'FX_EXHAUST', 'TIRE', 'TIREL', 'TIRER', 'GP_TYRE_', 'WHEEL', 'WHEEL_L', 'WHEEL_R', 'BONE_TIRE', 'TURRET', 'PITCH', 'RECOIL', 'BARREL', 'GUN', 'POD', 'JET', 'THRUSTER', 'FAN', 'ROTOR', 'PROP', 'FXJET', 'FXTHRUSTER', 'FXDAMAGE', 'FXFIRE', 'FXSMOKE', 'FXHEAL', 'FXREPAIR', 'FXSHIELD', 'FXLIGHT', 'UG_', 'BONE_']) {
    regBone(pre + n); regBone(pre + i);
  }
}
function scanBoneTokens(dir) {
  if (!fs.existsSync(dir)) return;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) scanBoneTokens(p);
    else if (e.name.endsWith('.xml')) {
      const txt = fs.readFileSync(p, 'utf8');
      for (const m of txt.matchAll(/(?:BoneName|TurretNameKey|TurretPitch|LaunchBoneName|FireFXBone|RecoilBoneName|TargetBone|SourceBone|Bone)="([^"]+)"/g)) {
        regBone(m[1]);
        regBone(m[1] + '01'); regBone(m[1] + '02'); regBone(m[1] + '03'); regBone(m[1] + '04');
      }
      for (const m of txt.matchAll(/\b((?:FX|B_|GP_|T[123]_|UG_|BONE_|TURRET|TIRE|WHEEL|BARREL|PITCH|RECOIL|MUZZLE|ROTOR|FAN|THRUSTER|ENGINE|JET|SHIELD)[A-Z0-9_]{1,24})\b/gi)) {
        regBone(m[1]);
      }
    }
  }
}
scanBoneTokens(XML_ROOT);

// Collect weapon fire sounds from GDI XML
const weaponFireSound = new Map();
function scanWeaponSounds(dir) {
  if (!fs.existsSync(dir)) return;
  for (const e of fs.readdirSync(dir, { withFileTypes: true })) {
    const p = path.join(dir, e.name);
    if (e.isDirectory()) scanWeaponSounds(p);
    else if (e.name.endsWith('.xml')) {
      const txt = fs.readFileSync(p, 'utf8');
      for (const m of txt.matchAll(/<WeaponTemplate\b[^>]*\bid="([^"]+)"[^>]*>[\s\S]*?<\/WeaponTemplate>/g)) {
        const fsnd = (m[0].match(/FireSound="([^"]+)"/) || [])[1];
        if (fsnd) weaponFireSound.set(m[1], fsnd);
      }
    }
  }
}
scanWeaponSounds(XML_ROOT);
scanWeaponSounds(XML_GLOBAL);

const KEEP_ANIM_RE = /(?:_IDLA|_IDLU|_AIDA|_AIDB|_AIDD|_AIDU|_BIDA|_MOVA|_MOVD|_RUNA|_RUNB|_ATKA|_ATKA[1-6]|_ATKB|_ATKC|_ATKD|_BLDA|_BLDA01|_DPLY|_DPLY[12]|_PACK|_UPCK|_PCKA|_UPCKA|_FLYA|_FLYB|_FLYD|_HVRA|_HVRD|_TKFA|_LNDA|_RPRA|_SHLD[23]|_STAS|_TRNL|_TRNR|_JMP[123]|_BATA|_ABTA|_EMPA|_DIEA|_DIEB|_DIEC|_DIED|_MINA|_RVRS|_ACLA|_DCLA)$/i;

function collectAnimations(animPrefix, skeletonName, xmlTxt) {
  const referenced = new Set(Array.from(xmlTxt.replace(/<!--[\s\S]*?-->/g, '').matchAll(/\bAnimationName\s*=\s*"([^"]+)"/gi), m => m[1].toUpperCase()));
  const clips = {};
  const prefLo = animPrefix.toLowerCase();
  const matched = animRows.filter(r => r.name.slice(13).toLowerCase().startsWith(prefLo));
  for (const row of matched) {
    const animName = row.name.split(':')[1];
    if (!referenced.has(animName.toUpperCase()) && !KEEP_ANIM_RE.test(animName)) continue;
    const ab = rawBin(row);
    const hierIdx = ab.readUInt32LE(4), nframes = ab.readUInt32LE(8), fps = ab.readUInt32LE(12), chCnt = ab.readUInt32LE(16), chPtr = ab.readUInt32LE(20);
    if (!row.references[hierIdx - 1]) continue;
    const hierRef = byId.get(`${row.references[hierIdx - 1][0]}:${row.references[hierIdx - 1][1]}`);
    if (!hierRef || hierRef.name.split(':')[1].toUpperCase() !== skeletonName.toUpperCase()) continue;
    const channels = [];
    const typeNames = ['XTranslation', 'YTranslation', 'ZTranslation', 'Orientation', 'Visibility'];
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
        const slerpQuat = (a, b, t) => {
          let bx = b[0], by = b[1], bz = b[2], bw = b[3];
          let dot = a[0] * bx + a[1] * by + a[2] * bz + a[3] * bw;
          if (dot < 0) { dot = -dot; bx = -bx; by = -by; bz = -bz; bw = -bw; }
          let s0, s1;
          if (dot > 0.9995) { s0 = 1 - t; s1 = t; }
          else { const th = Math.acos(Math.min(1, dot)), sn = Math.sin(th); s0 = Math.sin((1 - t) * th) / sn; s1 = Math.sin(t * th) / sn; }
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
              const t = (f - f0) / (f1 - f0);
              const v1 = vals.slice((ki + 1) * vecLen, (ki + 2) * vecLen);
              if (vecLen === 4) framesArr.push(slerpQuat(v0, v1, t));
              else framesArr.push(v0.map((a, idx) => a + (v1[idx] - a) * t));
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
    let key = animName.toUpperCase().replace(animPrefix.toUpperCase(), '');
    if (key === 'BLDA01') key = 'BLDA';
    clips[key] = { fps, frames: nframes, channels };
  }
  return clips;
}

const audioCatalog = { entries: {}, specs: {} };

function extractAudioSlot(unitId, slot, candidates, outDir, resPrefix, snrDir, preferVoice) {
  const audioFiles = [];
  for (const evName of candidates) {
    if (!evName) continue;
    const startRow = byName.get(('AudioEvent:' + evName).toLowerCase()) || byName.get(('Multisound:' + evName).toLowerCase());
    if (!startRow) continue;
    const queue = [startRow], seen = new Set(), collected = [];
    while (queue.length && collected.length < 16) {
      const cur = queue.shift();
      if (!cur || seen.has(cur.name)) continue;
      seen.add(cur.name);
      if (cur.name.startsWith('AudioFile:')) {
        if (slot === 'select' && /NUEnlig|NUDevou/i.test(cur.name)) continue;
        if (slot === 'deploy' && /dieExplo|NBLarge/i.test(cur.name)) continue;
        collected.push(cur);
      } else {
        for (const ref of cur.references) {
          const nxt = byId.get(`${ref[0]}:${ref[1]}`);
          if (nxt) queue.push(nxt);
        }
      }
    }
    if (preferVoice) {
      const voicesOnly = collected.filter(c => /voi/i.test(c.name));
      const pick = voicesOnly.length > 0 ? voicesOnly : collected;
      for (const af of pick.slice(0, 3)) audioFiles.push(af);
    } else {
      for (const af of collected.slice(0, 2)) audioFiles.push(af);
    }
    if (audioFiles.length > 0) break;
  }
  const soundKeys = [];
  for (const af of audioFiles) {
    const afName = af.name.split(':')[1];
    const safe = 'AudioFile_' + afName.replace(/[^\w.-]/g, '_');
    const soundKey = ('cnc4_' + afName).toLowerCase();
    const wavPath = path.join(outDir, safe + '.wav');
    if (!fs.existsSync(wavPath)) {
      const hdr = rawBin(af), cd = cdataBuf(af);
      const hp = hdr.readUInt32LE(20), hl = hdr.readUInt32LE(24);
      let snrBuf = cd;
      if (hl > 0 && hp + hl <= hdr.length) {
        if (cd) fs.writeFileSync(path.join(snrDir, safe + '.sns'), cd);
        snrBuf = hdr.subarray(hp, hp + hl);
      }
      if (!snrBuf) continue;
      const snrPath = path.join(snrDir, safe + '.snr');
      fs.writeFileSync(snrPath, snrBuf);
      try {
        execFileSync(VGMSTREAM, ['-i', '-o', wavPath, snrPath], { stdio: 'pipe' });
      } catch (e) {
        continue;
      }
    }
    if (!fs.existsSync(wavPath)) continue;
    const winfo = parseWavInfo(fs.readFileSync(wavPath));
    audioCatalog.entries[soundKey] = {
      file: `${resPrefix}/${safe}.wav`,
      sampleRate: winfo.sampleRate,
      channels: winfo.channels,
      durMs: winfo.durMs,
    };
    soundKeys.push(soundKey);
  }
  return soundKeys;
}

const summary = [];

// Separate retail containers referenced by ModelConditionState and AttachToBoneInAnotherModule.
const layersOnly = process.argv.includes('--visual-layers');
const layers = [
  ['BUNKER', 'GSL_STRUCTUREBBLD_SKN', 'build'],
  ['TUNNEL', 'GSL_STRUCTUREE_BLDA01_SKN', 'build'],
  ['SKYSTRIKE', 'GSL_STRUCTUREH_BLDA', 'build'],
  ['ARCHANGEL', 'GUAIRCRAFTD_R', 'dying'],
  ['KODIAK', 'GUAIRCRAFTFGUNS_SKN', 'main_mount'],
  ['KODIAK', 'GUAIRCRAFTFAA_SKN', 'air_mount'],
].map(([id, model, layer]) => ({...NEW_ROSTER.find(it => it.id === 'C4GDI_' + id), model, layer}));
if (layersOnly) saveTexturePng(byName.get('texture:filtered_noise'), path.join(ASSET_OUT, 'filtered_noise.png'));
for (const item of layersOnly ? layers : NEW_ROSTER) {
  const xmlPath = path.join(XML_ROOT, item.xml);
  const txt = fs.readFileSync(xmlPath, 'utf8');
  const model = item.model || (txt.match(/<Model\b[^>]*Name="([^"]+)"/) || [])[1] || '';
  const base = model.replace(/_SKN$/i, '');
  const btnIcon = (txt.match(/ButtonImage="([^"]+)"/) || [])[1] || '';
  const contName = containers.find(c => c.toLowerCase() === model.toLowerCase()) || containers.find(c => c.toLowerCase().startsWith(base.toLowerCase()));
  const sklName = skels.find(s => s.toLowerCase() === (base + '_skl').toLowerCase()) || skels.find(s => s.toLowerCase() === base.toLowerCase()) || skels.find(s => s.toLowerCase().startsWith(base.toLowerCase()));
  const dmgName = texes.find(t => t.toLowerCase() === (base + '_dmg').toLowerCase()) || texes.find(t => t.toLowerCase() === (base + '_d').toLowerCase()) || '';

  if (!contName || !sklName) {
    console.error(`[FAIL] ${item.id}: missing cont=${contName} skl=${sklName}`);
    continue;
  }

  const unitOut = path.join(ASSET_OUT, item.id);
  fs.mkdirSync(unitOut, { recursive: true });

  // 1. Skeleton
  const sklRow = byName.get(('W3DHierarchy:' + sklName).toLowerCase());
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

  // 2. Meshes
  const contRow = byName.get(('W3DContainer:' + contName).toLowerCase());
  const cb = rawBin(contRow);
  const subCnt = cb.readUInt32LE(8), subPtr = cb.readUInt32LE(12);
  const meshes = [], savedTextures = new Set();
  let minX = Infinity, maxX = -Infinity, minY = Infinity, maxY = -Infinity, minZ = Infinity, maxZ = -Infinity;

  for (let i = 0; i < subCnt; i++) {
    const boneIdx = cb.readUInt32LE(subPtr + i * 16);
    const refIdx = cb.readUInt32LE(subPtr + i * 16 + 12);
    const refPair = contRow.references[refIdx - 1];
    if (!refPair) continue;
    const subRow = byId.get(`${refPair[0]}:${refPair[1]}`);
    if (!subRow || !subRow.name.startsWith('W3DMesh:')) continue;
    const meshId = subRow.name.split(':')[1];
    if (/\.PLANE/i.test(meshId)) continue;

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

    const verts = [], normals = [], uv = [], uv2 = [], colors = [], joints = [], weights = [];
    for (let vi = 0; vi < n; vi++) {
      const bOff = start + vi * stride;
      const readVec = (key, def) => {
        const f = fields[key]; if (!f) return def;
        const cnt = parseInt(f.fmt, 10), out = [];
        for (let a = 0; a < cnt; a++) out.push(mb.readFloatLE(bOff + f.offset + a * 4));
        return out;
      };
      const readU8x4 = (key, def) => {
        const f = fields[key]; if (!f) return def;
        return [mb[bOff + f.offset], mb[bOff + f.offset + 1], mb[bOff + f.offset + 2], mb[bOff + f.offset + 3]];
      };
      const p0 = readVec('p0', [0, 0, 0]), n0 = readVec('n0', [0, 0, 1]);
      const t0 = readVec('t0', [0, 0]), t1 = fields.t1 ? readVec('t1', t0) : t0;
      const c0 = fields.c0 ? readU8x4('c0', [255, 255, 255, 255]) : null;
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
      if (cp[0] < minX) minX = cp[0]; if (cp[0] > maxX) maxX = cp[0];
      if (cp[1] < minY) minY = cp[1]; if (cp[1] > maxY) maxY = cp[1];
      if (cp[2] < minZ) minZ = cp[2]; if (cp[2] > maxZ) maxZ = cp[2];
      verts.push(Number(cp[0].toFixed(4)), Number(cp[1].toFixed(4)), Number(cp[2].toFixed(4)));
      normals.push(Number(cn[0].toFixed(4)), Number(cn[1].toFixed(4)), Number(cn[2].toFixed(4)));
      uv.push(Number(t0[0].toFixed(5)), Number(t0[1].toFixed(5)));
      uv2.push(Number(t1[0].toFixed(5)), Number(t1[1].toFixed(5)));
      if (c0) colors.push(c0);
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
          if (!savedTextures.has(pngFile)) {
            if (!fs.existsSync(path.join(unitOut, pngFile))) saveTexturePng(refObj, path.join(unitOut, pngFile));
            savedTextures.add(pngFile);
          }
          material[key] = pngFile;
          constants[key] = { import_index: idx, asset: refObj.name };
        }
      } else if (typ === 0xdf08df25) {
        const len = mb.readUInt32LE(ptr + 12), off = mb.readUInt32LE(ptr + 16), arr = [];
        for (let fi = 0; fi < len; fi++) arr.push(mb.readFloatLE(off + fi * 4));
        constants[key] = arr;
      } else if (typ === 0x89181982) constants[key] = mb.readInt32LE(ptr + 12);
      else if (typ === 0xa3f84c3d) constants[key] = Boolean(mb[ptr + 12]);
    }
    const tech_tier = /\.TECH3$/i.test(meshId) ? 3 : ((/\.TECH2$/i.test(meshId) || /_UPG$/i.test(meshId) || /\.UPGRADE$/i.test(meshId) || /_UPGRADE$/i.test(meshId)) ? 2 : 1);
    meshes.push({ name: meshId, tech_tier, vertices: verts, normals, uv, uv2, colors, bones: joints, weights, indices, material, native_material: { shader, technique, constants } });
  }

  // 3. Animations & Damage Texture
  const clips = collectAnimations(base + '_', sklName, txt);
  if (item.layer) {
    if (item.layer === 'build' && !clips.BLDA) {
      const prefix = base.replace(/_BLDA(01)?$/, '') + '_';
      Object.assign(clips, collectAnimations(prefix, sklName, txt));
    }
    if (item.layer === 'build' && !clips.BLDA) throw new Error('Missing construction clip ' + model);
    const mounts = [...txt.matchAll(/AttachToBoneInAnotherModule="([^"]+)"/gi)].map(m => m[1]);
    const joints = item.layer.endsWith('_mount') ? mounts.filter(n => item.layer === 'main_mount' ? /gun/i.test(n) : /aa/i.test(n)).map(name => ({name, hash: 'bone_' + poid(name)})) : [];
    if (!meshes.length) throw new Error('Missing visual meshes ' + model);
    fs.writeFileSync(path.join(unitOut, item.layer + '.json'), JSON.stringify({bones, meshes, clips, joints}));
    console.log(item.id, model, bones.length, meshes.map(m => m.name), Object.keys(clips), joints);
    continue;
  }
  let damage_texture = '';
  if (dmgName) {
    const dmgObj = byName.get(('Texture:' + dmgName).toLowerCase());
    if (dmgObj) {
      const dmgFile = dmgObj.name.split(':')[1] + '.png';
      if (!fs.existsSync(path.join(unitOut, dmgFile))) saveTexturePng(dmgObj, path.join(unitOut, dmgFile));
      damage_texture = dmgFile;
    }
  }
  fs.writeFileSync(path.join(unitOut, 'skin.json'), JSON.stringify({ bones, meshes, damage_texture }));
  fs.writeFileSync(path.join(unitOut, 'animations.json'), JSON.stringify(clips));

  // 4. Icon
  if (btnIcon) {
    const ok = extractIcon(btnIcon, path.join(unitOut, 'button.png'));
    if (ok) fs.copyFileSync(path.join(unitOut, 'button.png'), path.join(unitOut, 'portrait.png'));
    else {
      // fallback from entitlements icon
      const entIcon = path.join(ASSET_OUT, 'ui/entitlements', btnIcon + '.png');
      if (fs.existsSync(entIcon)) {
        fs.copyFileSync(entIcon, path.join(unitOut, 'button.png'));
        fs.copyFileSync(entIcon, path.join(unitOut, 'portrait.png'));
      }
    }
  }

  // 5. Audio from XML
  const snrDir = path.join(REF_OUT, 'snr', item.id);
  fs.mkdirSync(snrDir, { recursive: true });
  const getAudioEntries = typeRe => [...txt.matchAll(/<AudioEntry\b[^>]*Sound="([^"]+)"[^>]*AudioType="([^"]+)"/g)].filter(m => typeRe.test(m[2])).map(m => m[1]);
  const weaponIds = [...txt.matchAll(/<Weapon\b[^>]*Template="([^"]+)"/g)].map(m => m[1]);
  const fireCands = weaponIds.map(w => weaponFireSound.get(w)).filter(Boolean);
  const audioSlots = {
    select: [...getAudioEntries(/^voiceSelect$/i), ...getAudioEntries(/^voiceSelect/i)],
    move: [...getAudioEntries(/^voiceMove$/i)],
    attack: [...getAudioEntries(/^voiceAttack$/i), ...getAudioEntries(/^voiceAttackAfterMoving$/i)],
    created: [...getAudioEntries(/^voiceCreated$/i), ...getAudioEntries(/^voiceSelect$/i)],
    die: [...getAudioEntries(/^voiceDie$/i), item.isStructure ? 'VehicleMedium_DieExplosion' : 'GDI_CrawlerBVehicle_DieExplosionMS'],
    fire: fireCands,
  };
  if (item.isStructure) {
    audioSlots.deploy = ['NOD_GenericTurret_Deploy', 'GDI_MissileTurret_StrD_Deploy1'];
  }
  const unitVoices = {};
  for (const [slot, cands] of Object.entries(audioSlots)) {
    if (!cands.length) continue;
    const preferVoice = ['select', 'move', 'attack', 'created'].includes(slot) && !item.isStructure;
    const keys = extractAudioSlot(item.id, slot, cands, unitOut, `res://assets/cnc4/gdi/${item.id}`, snrDir, preferVoice);
    if (keys.length) {
      const specName = `CNC4_${item.id}_${slot}`;
      unitVoices[slot] = specName;
      audioCatalog.specs[specName] = { sounds: keys, volume: (slot === 'fire' || slot === 'impact') ? 90 : 88, priority: 10, loop: false };
    }
  }

  const dx = Number.isFinite(maxX - minX) ? maxX - minX : 20;
  const dy = Number.isFinite(maxY - minY) ? maxY - minY : 20;
  const dz = Number.isFinite(maxZ - minZ) ? maxZ - minZ : 20;
  const radius3d = Math.hypot(dx, dy, dz) * 0.5;
  summary.push({
    id: item.id,
    xml: item.xml,
    container: contName,
    skeleton: sklName,
    animPrefix: base + '_',
    isStructure: item.isStructure,
    bones: bones.length,
    meshes: meshes.length,
    textures: [...savedTextures],
    damage_texture,
    clips: Object.keys(clips),
    voices: unitVoices,
    bbox: { dx: Number(dx.toFixed(1)), dy: Number(dy.toFixed(1)), dz: Number(dz.toFixed(1)), radius3d: Number(radius3d.toFixed(1)), maxY: Number(maxY.toFixed(1)) },
    namedBones: bones.map(b => b.name).filter(n => !n.startsWith('bone_')),
  });
  console.log(`[OK] ${item.id.padEnd(21)} meshes=${String(meshes.length).padStart(2)} clips=${String(Object.keys(clips).length).padStart(2)} voices=${Object.keys(unitVoices).length} r3d=${radius3d.toFixed(1)}`);
}

if (layersOnly) {
  staticBig.close(); globalBig.close(); audioBig.close();
  process.exit(0);
}
// 6. Player Powers Audio
const powersOut = path.join(ASSET_OUT, 'powers');
const powersSnr = path.join(REF_OUT, 'snr', 'powers');
fs.mkdirSync(powersOut, { recursive: true });
fs.mkdirSync(powersSnr, { recursive: true });
let powerAudioOk = 0;
for (const [specName, cands] of Object.entries(POWER_AUDIO_MAP)) {
  const keys = extractAudioSlot('POWERS', specName, cands, powersOut, 'res://assets/cnc4/gdi/powers', powersSnr, false);
  if (keys.length) {
    audioCatalog.specs[specName] = { sounds: keys, volume: 92, priority: 12, loop: false };
    powerAudioOk++;
  }
}
console.log(`[OK] Player power audio specs extracted: ${powerAudioOk}/${Object.keys(POWER_AUDIO_MAP).length}`);

// Save ext summary & audio catalog
fs.writeFileSync(path.join(REF_OUT, 'extract_summary_ext.json'), JSON.stringify({ summary, audioCatalog, powerAudioOk }, null, 2));

staticBig.close(); globalBig.close(); audioBig.close();
console.log(`Done! Extracted ${summary.length}/28 GDI units/structures. Total audio specs: ${Object.keys(audioCatalog.specs).length}`);
