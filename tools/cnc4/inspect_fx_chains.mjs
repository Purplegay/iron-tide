import fs from 'node:fs';
import path from 'node:path';

const XML_ROOT = 'C:/Users/admin/IronTide/refs/ea-modding-support/Tiberian Twilight/Xml';
const idx = new Map();
const allXmlFiles = [];
function scan(d) {
  for (const e of fs.readdirSync(d, { withFileTypes: true })) {
    const p = path.join(d, e.name);
    if (e.isDirectory()) scan(p);
    else if (e.name.endsWith('.xml')) {
      idx.set(e.name.toLowerCase(), p);
      allXmlFiles.push(p);
    }
  }
}
scan(XML_ROOT);

const unitFiles = [
  'gdivehicleae.xml', 'gdivehiclev.xml', 'gdiinfantryr.xml',
  'gdiaircrafta.xml', 'gdistructurec.xml', 'gdistructured.xml',
  'gdicrawlerbstructure.xml',
];

const fxLists = new Set();
const projectiles = new Set();
const psNames = new Set([
  'GDILaser_MedChargeup_Light', 'GDILaser_MedChargeup_Rings',
  'GDILaser_MedChargeup_Sparks', 'GDIWheelDustLight',
]);

for (const u of unitFiles) {
  const p = idx.get(u);
  if (!p) continue;
  const t = fs.readFileSync(p, 'utf8');
  console.log('=== ' + u + ' ===');
  for (const m of t.matchAll(/<FXShader[\s\S]*?<\/FXShader>/g)) {
    console.log('  LaserShader:', m[0].replace(/\s+/g, ' '));
  }
  for (const m of t.matchAll(/ProjectileTemplate="([^"]+)"/g)) {
    projectiles.add(m[1]);
    console.log('  Projectile:', m[1]);
  }
  for (const m of t.matchAll(/(?:FireFX|HitGroundFX)="([^"]+)"/g)) {
    fxLists.add(m[1]);
    console.log('  FX:', m[1]);
  }
}

// Build fast lookup for FXList / FXParticleSystemTemplate / GameObject(Projectiles)
const fxXmlFiles = allXmlFiles.filter(p => /FXList|FXParticle|Projectile|DamageFX/i.test(p));
fxXmlFiles.sort((a,b) => Number(/ZZZArenaFXParticleSystem\.xml$/i.test(a)) - Number(/ZZZArenaFXParticleSystem\.xml$/i.test(b)));
const fileTextCache = new Map();
function readCached(p) {
  let s = fileTextCache.get(p);
  if (s === undefined) { s = fs.readFileSync(p, 'utf8'); fileTextCache.set(p, s); }
  return s;
}
function findDef(tag, id) {
  const re = new RegExp('<' + tag + '[^>]*\\bid="' + id.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '"[\\s\\S]*?</' + tag + '>', 'i');
  for (const p of fxXmlFiles) {
    const m = readCached(p).match(re);
    if (m) return { file: path.basename(p), xml: m[0] };
  }
  return null;
}

console.log('\n=== PROJECTILES ===');
for (const pr of projectiles) {
  const hit = findDef('GameObject', pr);
  if (hit) {
    const models = [...hit.xml.matchAll(/<Model[^>]*Name="([^"]+)"/g)].map(m => m[1]);
    const ps = [...hit.xml.matchAll(/FXParticleSystemTemplate="([^"]+)"/g)].map(m => m[1]);
    const det = [...hit.xml.matchAll(/DetonateFX="([^"]+)"/g)].map(m => m[1]);
    console.log(' ', pr, 'models=', models, 'trailPS=', ps, 'detonateFX=', det);
    for (const s of ps) psNames.add(s);
    for (const f of det) fxLists.add(f);
  }
}

console.log('\n=== FXLISTS ===');
for (const fx of fxLists) {
  const hit = findDef('FXList', fx);
  if (hit) {
    const sys = [...hit.xml.matchAll(/Particle="([^"]+)"/g)].map(m => m[1]);
    console.log(' ', fx, '->', sys.join(', '));
    for (const s of sys) psNames.add(s);
  }
}

// Also inspect DamageFX for GDI_LASER / GDI_CANNON / GDI_MISSILE
console.log('\n=== DAMAGE FX ===');
for (const p of fxXmlFiles.filter(x => /DamageFX/i.test(x))) {
  const t = readCached(p);
  for (const kind of ['GDI_LASER', 'GDI_CANNON', 'GDI_MISSILE']) {
    const m = t.match(new RegExp('<FXGroup[^>]*Type="' + kind + '"[\\s\\S]*?</FXGroup>', 'i'));
    if (m) {
      const fxs = [...m[0].matchAll(/MajorFX="([^"]+)"/g)].map(x => x[1]);
      console.log(' ', kind, '->', [...new Set(fxs)].join(', '));
      for (const f of fxs) {
        const fh = findDef('FXList', f);
        if (fh) {
          const sys = [...fh.xml.matchAll(/Particle="([^"]+)"/g)].map(x => x[1]);
          console.log('   ', f, '->', sys.join(', '));
          sys.forEach(s => psNames.add(s));
        }
      }
    }
  }
}

console.log('\n=== PARTICLE SYSTEMS (TEXTURES) ===');
const textures = new Set();
for (const ps of psNames) {
  const hit = findDef('FXParticleSystemTemplate', ps);
  if (!hit) continue;
  const sh = hit.xml.match(/Shader="([^"]+)"/)?.[1] || '';
  const tx = hit.xml.match(/ParticleTexture="([^"]+)"/)?.[1] || '';
  const lt = hit.xml.match(/<Lifetime[^>]*>/)?.[0] || '';
  const sz = hit.xml.match(/<Size[^>]*>/)?.[0] || '';
  const c1 = hit.xml.match(/<Color1[\s\S]*?<\/Color1>/)?.[0]?.replace(/\s+/g, ' ') || '';
  const c2 = hit.xml.match(/<Color2[\s\S]*?<\/Color2>/)?.[0]?.replace(/\s+/g, ' ') || '';
  if (tx) textures.add(tx);
  console.log(' ', ps, '| tex=' + tx, '| shader=' + sh, lt, sz, c1.slice(0, 80), c2.slice(0, 80));
}
console.log('\nUNIQUE FX TEXTURES:', [...textures].sort().join(', '));
