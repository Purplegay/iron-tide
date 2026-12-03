import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';

const ROOT = path.resolve(import.meta.dirname, '..', '..');
const GAME_DATA = 'C:/Program Files (x86)/Steam/steamapps/common/Command and Conquer 4 Tiberian Twilight/Data';
const VGMSTREAM = path.join(ROOT, 'refs/ra3-mirage/vgmstream/vgmstream-cli.exe');
const REF_OUT = path.join(ROOT, 'refs/cnc4-gdi');
const ASSET_OUT = path.join(ROOT, 'iron_tide/assets/cnc4/gdi');
const GDI_JSON = path.join(ROOT, 'iron_tide/data/cnc4_gdi.json');
const MINING_JSON = path.join(ROOT, 'iron_tide/data/cnc4_mining.json');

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

const gdi = JSON.parse(fs.readFileSync(GDI_JSON, 'utf8'));
gdi.sounds = gdi.sounds || { entries: {}, specs: {} };

function extractSlot(unitId, slot, candidates, preferVoice, maxFiles = 3) {
  const outDir = path.join(ASSET_OUT, unitId);
  const resPrefix = `res://assets/cnc4/gdi/${unitId}`;
  const snrDir = path.join(REF_OUT, 'snr', unitId);
  fs.mkdirSync(outDir, { recursive: true });
  fs.mkdirSync(snrDir, { recursive: true });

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
      for (const af of pick.slice(0, maxFiles)) audioFiles.push(af);
    } else {
      for (const af of collected.slice(0, maxFiles)) audioFiles.push(af);
    }
    if (audioFiles.length > 0) break;
  }

  const keys = [];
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
    if (!(soundKey in gdi.sounds.entries)) {
      gdi.sounds.entries[soundKey] = {
        file: `${resPrefix}/${safe}.wav`,
        sampleRate: winfo.sampleRate,
        channels: winfo.channels,
        durMs: winfo.durMs,
      };
    }
    keys.push(soundKey);
  }
  return keys;
}

// 1. Check any retail VoiceDie events for GDI units in BIG
const voiceDieEvents = allRows
  .filter(r => /^(?:AudioEvent|Multisound):GDI_.*VoiceDie/i.test(r.name))
  .map(r => r.name.split(':')[1]);
console.log('Available GDI VoiceDie events in BIG:', voiceDieEvents);

// 2. Patch missing / mis-selected native audio slots from retail BIG
const PATCHES = [
  // Normal idle VoiceSelectMS for Engineer & Juggernaut (previously shadowed by ModelCondition override)
  { id: 'C4GDI_ENGINEER', slot: 'select', cands: ['GDI_InfJEngineer_VoiceSelectMS', 'GDI_InfJEngineer_VoiceSelect'], preferVoice: true, vol: 88 },
  { id: 'C4GDI_JUGGERNAUT', slot: 'select', cands: ['GDI_VehGJuggernaut_VoiceSelectMS', 'GDI_VehGJuggernaut_VoiceSelect'], preferVoice: true, vol: 88 },
  // Missing / mis-selected weapon fire sounds (FiringLoopSound & inherited FireSound)
  { id: 'C4GDI_ARMADILLO', slot: 'fire', cands: ['GDI_Armadillo_VehM_MachineGunFireLoop', 'GDI_GuardianCannon_StrC_CannonWeaponFire'], preferVoice: false, vol: 88, setWeaponReport: true },
  { id: 'C4GDI_CAPTAIN', slot: 'fire', cands: ['GDI_ZoneCaptain_InfW_IonCannonWeaponImpactExplosionMS', 'GDI_IonCannon_StrJ_Fire'], preferVoice: false, vol: 90, setWeaponReport: true },
  { id: 'C4GDI_ARCHANGEL', slot: 'fire', cands: ['GDI_Archangel_AirD_HealBeamFireMS', 'NOD_Engineer_InfP_RepairWeaponBeamMS'], preferVoice: false, vol: 88, setWeaponReport: true },
  { id: 'C4GDI_BUNKER', slot: 'fire', cands: ['GDI_Bunker_StrB_MachineGunFireLoop', 'GDI_Armadillo_VehM_MachineGunFireLoop'], preferVoice: false, vol: 88, setWeaponReport: true, isBuilding: true },
  { id: 'C4GDI_HURRICANE', slot: 'fire', cands: ['GDI_Hurricane_AirC_GatlingGunWeaponFireLoop', 'GDI_Hammerhead_AirQ_GatlingGunWeaponFireLoop'], preferVoice: false, vol: 88, setWeaponReport: true },
  { id: 'C4GDI_ENFORCER', slot: 'fire', cands: ['GDI_ZoneEnforcer_InfS_MachineGunFireLoopMS', 'GDI_ZoneEnforcer_InfS_GrenadeLauncherWeaponFireMS'], preferVoice: false, vol: 88, setWeaponReport: true },
  { id: 'C4GDI_HAMMERHEAD', slot: 'fire', cands: ['GDI_Hammerhead_AirQ_GatlingGunWeaponFireLoop', 'GDI_Hurricane_AirC_GatlingGunWeaponFireLoop'], preferVoice: false, vol: 88, setWeaponReport: true },
  { id: 'C4GDI_WOLF', slot: 'fire', cands: ['GDI_Wolf_VehAB_MachineGunFireLoop', 'GDI_Bulldog_VehA_AutoShotgunWeaponFire'], preferVoice: false, vol: 88, setWeaponReport: true },
  { id: 'C4GDI_FIREHAWK', slot: 'fire', cands: ['GDI_Fireahwk_AirH_RocketWeaponFire', 'GDI_Fireahwk_AirH_BombWeaponIncomingWhistle'], preferVoice: false, vol: 90, setWeaponReport: true },
];

for (const p of PATCHES) {
  const keys = extractSlot(p.id, p.slot, p.cands, p.preferVoice, p.preferVoice ? 3 : 2);
  console.log(`[PATCH] ${p.id}.${p.slot}:`, keys);
  if (!keys.length) continue;
  const specName = `CNC4_${p.id}_${p.slot}`;
  gdi.sounds.specs[specName] = { sounds: keys, volume: p.vol, priority: 10, loop: false };
  const ent = p.isBuilding ? gdi.buildings.find(x => x.id === p.id) : gdi.units.find(x => x.id === p.id);
  if (ent) {
    ent.voice = ent.voice || {};
    ent.voice[p.slot] = specName;
    if (p.setWeaponReport && ent.weapon) ent.weapon.report = specName;
  }
}

// 2b. Ensure impact_sound for all ballistic/missile/artillery C&C4 GDI units & defenses
const IMPACT_MAP = {
  C4GDI_TROOPER: 'CNC4_C4GDI_HUNTER_impact',
  C4GDI_SPARTAN: 'CNC4_C4GDI_HUNTER_impact',
  C4GDI_DEFENDER: 'CNC4_C4GDI_ORCA_impact',
  C4GDI_RAIDER: 'CNC4_C4GDI_SHOCKWAVE_impact',
  C4GDI_RHINO: 'CNC4_C4GDI_MASTODON_impact',
  C4GDI_JUGGERNAUT: 'CNC4_C4GDI_MASTODON_impact',
  C4GDI_SHEPPARD: 'CNC4_C4GDI_HUNTER_impact',
  C4GDI_FIREHAWK: 'CNC4_C4GDI_MAMMOTH_impact',
  C4GDI_CONDUCTOR: 'CNC4_C4GDI_SHOCKWAVE_impact',
  C4GDI_KODIAK: 'CNC4_C4GDI_MASTODON_impact',
  C4GDI_FALCON: 'CNC4_C4GDI_SANDSTORM_impact',
  C4GDI_SKYSTRIKE: 'CNC4_C4GDI_MASTODON_impact',
};
for (const [id, impSpec] of Object.entries(IMPACT_MAP)) {
  const ent = gdi.units.find(x => x.id === id) || gdi.buildings.find(x => x.id === id);
  if (ent && ent.weapon && !ent.weapon.impact_sound) {
    ent.weapon.impact_sound = impSpec;
  }
}
console.log('[PATCH] Impact sounds wired for:', Object.keys(IMPACT_MAP).join(', '));

// 3. Dedicated native VoiceDie events from retail BIG for infantry, vehicles, and crawlers
const NATIVE_VOICE_DIE = [
  ['C4GDI_ENGINEER', ['GDI_InfJEngineer_VoiceDie']],
  ['C4GDI_COMMANDO', ['GDI_Commando_VoiceDie']],
  ['C4GDI_DEFENDER', ['GDI_InfOZoneDefender_VoiceDie']],
  ['C4GDI_ENFORCER', ['GDI_InfSZoneEnforcer_VoiceDie']],
  ['C4GDI_LANCER', ['GDI_InfTZoneLancer_VoiceDie']],
  ['C4GDI_RAIDER', ['GDI_InfVZoneRaider_VoiceDie']],
  ['C4GDI_CAPTAIN', ['GDI_InfWZoneCaptain_VoiceDie']],
  ['C4GDI_WOLF', ['GDI_VehABWolf_VoiceDie']],
  ['C4GDI_TALON', ['GDI_VehACTalon_VoiceDie']],
  ['C4GDI_TITAN', ['GDI_VehAETitan_VoiceDie']],
  ['C4GDI_REFRACTOR', ['GDI_VehAFRefractor_VoiceDieMS', 'GDI_VehAFRefractor_VoiceDie']],
  ['C4GDI_SANDSTORM', ['GDI_VehHSandstorm_VoiceDie']],
  ['C4GDI_SPARTAN', ['GDI_VehYSpartanTank_VoiceDie']],
  ['C4GDI_MASTODON', ['GDI_VehLMastodon_VoiceDieMS']],
  ['C4GDI_MCV', ['GDI_CrawlerBOffense_VoiceDie']],
  ['C4GDI_MCV_DEF', ['GDI_CrawlerADefense_VoiceDie']],
  ['C4GDI_MCV_SUP', ['GDI_CrawlerCSupport_VoiceDie']],
  ['C4GDI_CRAWLER', ['GDI_CrawlerBOffense_VoiceDie']],
  ['C4GDI_CRAWLER_DEF', ['GDI_CrawlerADefense_VoiceDie']],
  ['C4GDI_CRAWLER_SUP', ['GDI_CrawlerCSupport_VoiceDie']],
];
for (const [id, cands] of NATIVE_VOICE_DIE) {
  const keys = extractSlot(id, 'die', cands, true, 3);
  if (!keys.length) continue;
  const specName = `CNC4_${id}_die`;
  gdi.sounds.specs[specName] = { sounds: keys, volume: 88, priority: 10, loop: false };
  const ent = gdi.units.find(x => x.id === id) || gdi.buildings.find(x => x.id === id);
  if (ent) {
    ent.voice = ent.voice || {};
    ent.voice.die = specName;
  }
  console.log(`[PATCH] Native VoiceDie ${id}:`, keys);
}

// 4. Fallback explosion die audio for remaining units/structures without dedicated VoiceDie
const VEH_DIE_KEYS = ['cnc4_wuvehic_explmgf', 'cnc4_wuvehic_explmgh'];
const BLD_DIE_KEYS = gdi.sounds.specs.CNC4_C4GDI_GUARDIAN_die?.sounds || ['cnc4_wuvehic_explmgf', 'cnc4_wuvehic_explmgh'];

const MISSING_VEH_DIE = ['C4GDI_BULLDOG', 'C4GDI_TALON', 'C4GDI_STRIKER', 'C4GDI_WOLF', 'C4GDI_SHOCKWAVE', 'C4GDI_SANDSTORM', 'C4GDI_MAMMOTH', 'C4GDI_REFRACTOR'];
for (const uid of MISSING_VEH_DIE) {
  const u = gdi.units.find(x => x.id === uid);
  if (!u) continue;
  u.voice = u.voice || {};
  if (!u.voice.die) {
    const specName = `CNC4_${uid}_die`;
    gdi.sounds.specs[specName] = { sounds: [...VEH_DIE_KEYS], volume: 88, priority: 10, loop: false };
    u.voice.die = specName;
  }
}
console.log('[PATCH] Remaining vehicle die ensured for:', MISSING_VEH_DIE.join(', '));

const MISSING_BLD_DIE = ['C4GDI_BUNKER', 'C4GDI_TUNNEL', 'C4GDI_FALCON', 'C4GDI_FOCUS', 'C4GDI_SKYSTRIKE', 'C4GDI_CRYSTAL_SHIELD', 'C4GDI_ION_CANNON'];
for (const bid of MISSING_BLD_DIE) {
  const b = gdi.buildings.find(x => x.id === bid);
  if (!b) continue;
  b.voice = b.voice || {};
  if (!b.voice.die) {
    const specName = `CNC4_${bid}_die`;
    gdi.sounds.specs[specName] = { sounds: [...BLD_DIE_KEYS], volume: 88, priority: 10, loop: false };
    b.voice.die = specName;
  }
}
console.log('[PATCH] Structure die explosions added for:', MISSING_BLD_DIE.join(', '));

delete gdi.audio;
fs.writeFileSync(GDI_JSON, JSON.stringify(gdi, null, 2) + '\n');

// 5. Patch C4GDI_MINING_STATION in data/cnc4_mining.json
const mining = JSON.parse(fs.readFileSync(MINING_JSON, 'utf8'));
for (const b of mining.buildings || []) {
  if (b.id === 'C4GDI_MINING_STATION') {
    b.voice = {
      select: 'CNC4_C4GDI_GUARDIAN_select',
      deploy: 'CNC4_C4GDI_GUARDIAN_deploy',
      die: 'CNC4_C4GDI_GUARDIAN_die',
    };
  }
}
fs.writeFileSync(MINING_JSON, JSON.stringify(mining, null, 2) + '\n');
console.log('[PATCH] C4GDI_MINING_STATION voice added in cnc4_mining.json');

staticBig.close(); globalBig.close(); audioBig.close();
console.log('ALL DONE. Total sounds entries:', Object.keys(gdi.sounds.entries).length, 'specs:', Object.keys(gdi.sounds.specs).length);
