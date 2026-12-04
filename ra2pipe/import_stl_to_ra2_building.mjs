// Auto-converter & smart PBR auto-painter for 3D-printable RA2 building STL / 3MF files
// (e.g. from MakerWorld / Thingiverse / Printables).
//
// Usage:
//   1. Drop any downloaded .stl or .3mf files into:
//        iron_tide/assets/ra3/ra2_buildings_stl/<BUILDING_ID>.stl  (or .3mf)
//      Example: NANRCT.stl, GACSPH.3mf, GAWEAT.stl, NAIRON.3mf, NAMISL.stl
//   2. Run:
//        node ../ra2pipe/import_stl_to_ra2_building.mjs
//      Optional yaw override per file: <BUILDING_ID>.json with { "yaw_deg": 90, "scale_mul": 1.0 }
//
// What it does automatically:
//   - Parses Binary STL, ASCII STL, or Bambu/MakerWorld .3mf (ZIP + 3D/3dmodel.model XML)
//   - Centers on XY footprint, grounds Z=0, scales uniformly to match the existing building.json footprint
//   - Smart procedural PBR coloring by faction, height, surface normal & 3MF object/color groups:
//       * Ground base plinth -> weathered concrete
//       * Upward accents & mid-upper armored trims -> live dynamic house team color (flag = 0.33)
//       * Vertical structural walls -> Allied brushed white-steel / Soviet brick & weathered iron
//       * High-slope ridges & bevels -> subtle metallic edge wear
//   - Replaces body.bin while preserving decals, fire_sites, neons, and footprint metadata!

import fs from 'node:fs';
import path from 'node:path';
import { execFileSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const STL_DIR = path.join(ROOT, 'iron_tide', 'assets', 'ra3', 'ra2_buildings_stl');
const OUT_ROOT = path.join(ROOT, 'iron_tide', 'assets', 'ra3', 'ra2_buildings');

function clamp(v, lo, hi) { return v < lo ? lo : v > hi ? hi : v; }

function parseStl(buf) {
  const tris = [];
  // Detect binary vs ASCII STL safely
  const isBinary = buf.length >= 84 && (84 + buf.readUInt32LE(80) * 50 === buf.length);
  if (isBinary) {
    const count = buf.readUInt32LE(80);
    let off = 84;
    for (let i = 0; i < count; i++) {
      const p0 = [buf.readFloatLE(off + 12), buf.readFloatLE(off + 16), buf.readFloatLE(off + 20)];
      const p1 = [buf.readFloatLE(off + 24), buf.readFloatLE(off + 28), buf.readFloatLE(off + 32)];
      const p2 = [buf.readFloatLE(off + 36), buf.readFloatLE(off + 40), buf.readFloatLE(off + 44)];
      tris.push({ p0, p1, p2, group: 0 });
      off += 50;
    }
    return tris;
  }
  const text = buf.toString('utf8');
  const re = /vertex\s+([+-]?\d*\.?\d+(?:[eE][+-]?\d+)?)\s+([+-]?\d*\.?\d+(?:[eE][+-]?\d+)?)\s+([+-]?\d*\.?\d+(?:[eE][+-]?\d+)?)/g;
  const pts = [];
  let m;
  while ((m = re.exec(text)) !== null) {
    pts.push([parseFloat(m[1]), parseFloat(m[2]), parseFloat(m[3])]);
  }
  for (let i = 0; i + 2 < pts.length; i += 3) {
    tris.push({ p0: pts[i], p1: pts[i + 1], p2: pts[i + 2], group: 0 });
  }
  return tris;
}

function parse3mf(filePath) {
  // Use Python's built-in zipfile + ElementTree (or PowerShell) to extract 3D/*.model from .3mf
  const pyExe = 'C:\\Users\\admin\\AppData\\Local\\Programs\\Python\\Python312\\python.exe';
  const script = `
import zipfile, xml.etree.ElementTree as ET, json, sys
tris = []
with zipfile.ZipFile(sys.argv[1], 'r') as z:
    models = [n for n in z.namelist() if n.lower().endswith('.model')]
    g = 0
    for mn in models:
        root = ET.fromstring(z.read(mn))
        for obj in root.iter():
            if obj.tag.endswith('mesh'):
                verts = []
                for v in obj.iter():
                    if v.tag.endswith('vertex'):
                        verts.append([float(v.attrib['x']), float(v.attrib['y']), float(v.attrib['z'])])
                for t in obj.iter():
                    if t.tag.endswith('triangle'):
                        i1, i2, i3 = int(t.attrib['v1']), int(t.attrib['v2']), int(t.attrib['v3'])
                        if i1 < len(verts) and i2 < len(verts) and i3 < len(verts):
                            tris.append([verts[i1], verts[i2], verts[i3], g])
                g += 1
print(json.dumps(tris))
`;
  const out = execFileSync(pyExe, ['-c', script, filePath], { maxBuffer: 256 * 1024 * 1024 }).toString('utf8');
  const raw = JSON.parse(out);
  return raw.map(([p0, p1, p2, group]) => ({ p0, p1, p2, group }));
}

function smartColorTri(t, minZ, spanZ, faction, maxGroup) {
  const cz = (t.p0[2] + t.p1[2] + t.p2[2]) / 3.0;
  const hNorm = clamp((cz - minZ) / Math.max(0.001, spanZ), 0.0, 1.0);
  // Compute triangle normal
  const ux = t.p1[0] - t.p0[0], uy = t.p1[1] - t.p0[1], uz = t.p1[2] - t.p0[2];
  const vx = t.p2[0] - t.p0[0], vy = t.p2[1] - t.p0[1], vz = t.p2[2] - t.p0[2];
  let nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
  const nl = Math.hypot(nx, ny, nz) || 1.0;
  nx /= nl; ny /= nl; nz /= nl;
  const isAllied = faction === 'allied';

  // 1. Ground slab / foundation (lowest 8%)
  if (hNorm < 0.08) {
    return { rgb: isAllied ? [0.62, 0.61, 0.57] : [0.52, 0.51, 0.47], metal: 0.08, rough: 0.88, flag: 0.0, tex: 0.45, n: [nx, ny, nz] };
  }
  // 2. Dynamic Team-Color accents (upper-mid trim bands, roof copings, or distinct 3MF secondary objects)
  const isTeamBand = (hNorm > 0.24 && hNorm < 0.34 && Math.abs(nz) < 0.65)
    || (hNorm > 0.64 && hNorm < 0.78 && nz > 0.35)
    || (maxGroup >= 2 && (t.group % 3 === 1));
  if (isTeamBand) {
    return { rgb: [0.68, 0.68, 0.68], metal: 0.44, rough: 0.42, flag: 0.33, tex: 0.32, n: [nx, ny, nz] };
  }
  // 3. Top energy / beacon accents (very top > 90% on sloped tips)
  if (hNorm > 0.90 && nz > 0.15) {
    return isAllied
      ? { rgb: [0.35, 0.88, 1.0], metal: 0.1, rough: 0.20, flag: 0.66, tex: 0.0, n: [nx, ny, nz] }
      : { rgb: [1.0, 0.36, 0.18], metal: 0.1, rough: 0.20, flag: 0.66, tex: 0.0, n: [nx, ny, nz] };
  }
  // 4. Upward roofs -> clean steel / concrete
  if (nz > 0.68) {
    return isAllied
      ? { rgb: [0.54, 0.58, 0.64], metal: 0.65, rough: 0.38, flag: 0.0, tex: 0.34, n: [nx, ny, nz] }
      : { rgb: [0.46, 0.45, 0.43], metal: 0.55, rough: 0.46, flag: 0.0, tex: 0.36, n: [nx, ny, nz] };
  }
  // 5. Main structural walls -> Allied white-steel composite vs Soviet weathered brick & iron
  if (isAllied) {
    return { rgb: [0.64, 0.67, 0.72], metal: 0.52, rough: 0.40, flag: 0.0, tex: 0.36, n: [nx, ny, nz] };
  }
  return hNorm < 0.52
    ? { rgb: [0.54, 0.31, 0.23], metal: 0.08, rough: 0.86, flag: 0.0, tex: 0.48, n: [nx, ny, nz] }
    : { rgb: [0.40, 0.39, 0.38], metal: 0.66, rough: 0.44, flag: 0.0, tex: 0.34, n: [nx, ny, nz] };
}

function packTrisToBodyBin(tris, targetSpanX, targetSpanY, faction, yawDeg = 0, scaleMul = 1.0) {
  let minX = 1e9, minY = 1e9, minZ = 1e9, maxX = -1e9, maxY = -1e9, maxZ = -1e9;
  let maxGroup = 0;
  for (const t of tris) {
    if (t.group > maxGroup) maxGroup = t.group;
    for (const p of [t.p0, t.p1, t.p2]) {
      if (p[0] < minX) minX = p[0]; if (p[0] > maxX) maxX = p[0];
      if (p[1] < minY) minY = p[1]; if (p[1] > maxY) maxY = p[1];
      if (p[2] < minZ) minZ = p[2]; if (p[2] > maxZ) maxZ = p[2];
    }
  }
  const cx = (minX + maxX) * 0.5, cy = (minY + maxY) * 0.5;
  const sx = Math.max(1e-4, maxX - minX), sy = Math.max(1e-4, maxY - minY), sz = Math.max(1e-4, maxZ - minZ);
  const scale = Math.min((targetSpanX * 0.92) / sx, (targetSpanY * 0.92) / sy) * scaleMul;
  const rad = yawDeg * Math.PI / 180.0;
  const cYaw = Math.cos(rad), sYaw = Math.sin(rad);

  // Decimate stride automatically if extremely dense STL (> 45k tris) to keep 60 FPS silky smooth
  const stride = tris.length > 45000 ? Math.ceil(tris.length / 40000) : 1;
  const kept = [];
  for (let i = 0; i < tris.length; i += stride) kept.push(tris[i]);

  const vertCount = kept.length * 3;
  const buf = Buffer.allocUnsafe(4 + vertCount * 14 * 4);
  buf.writeUInt32LE(vertCount, 0);
  const f32 = new Float32Array(buf.buffer, buf.byteOffset + 4, vertCount * 14);
  let ptr = 0;
  let gMinY = 1e9, gMaxY = -1e9;

  for (const t of kept) {
    const info = smartColorTri(t, minZ, sz, faction, maxGroup);
    const [r, g, b] = info.rgb;
    const nx0 = info.n[0] * cYaw - info.n[1] * sYaw;
    const ny0 = info.n[0] * sYaw + info.n[1] * cYaw;
    const nz0 = info.n[2];
    for (const p of [t.p0, t.p1, t.p2]) {
      const lx = (p[0] - cx) * scale;
      const ly = (p[1] - cy) * scale;
      const lz = (p[2] - minZ) * scale;
      const rx = lx * cYaw - ly * sYaw;
      const ry = lx * sYaw + ly * cYaw;
      const gx = rx, gy = lz, gz = -ry;
      if (gy < gMinY) gMinY = gy;
      if (gy > gMaxY) gMaxY = gy;
      f32[ptr++] = gx; f32[ptr++] = gy; f32[ptr++] = gz;
      f32[ptr++] = nx0; f32[ptr++] = nz0; f32[ptr++] = -ny0;
      f32[ptr++] = r; f32[ptr++] = g; f32[ptr++] = b;
      f32[ptr++] = 0.25;
      f32[ptr++] = info.metal;
      f32[ptr++] = info.rough;
      f32[ptr++] = info.flag;
      f32[ptr++] = info.tex;
    }
  }
  return { buf, triCount: kept.length, height: gMaxY - gMinY };
}

fs.mkdirSync(STL_DIR, { recursive: true });
const files = fs.readdirSync(STL_DIR).filter(f => /\.(stl|3mf)$/i.test(f));
if (files.length === 0) {
  console.log(`[STL-IMPORT] No .stl or .3mf files in ${STL_DIR}.`);
  console.log('[STL-IMPORT] Drop downloaded MakerWorld/Thingiverse files named e.g. NANRCT.3mf or GAWEAT.stl here and re-run.');
  process.exit(0);
}

for (const file of files) {
  const id = path.basename(file, path.extname(file)).toUpperCase();
  const bldDir = path.join(OUT_ROOT, id.toLowerCase());
  const metaPath = path.join(bldDir, 'building.json');
  if (!fs.existsSync(metaPath)) {
    console.warn(`[STL-IMPORT] Skipping ${file}: unknown building id '${id}' (no ${metaPath}).`);
    continue;
  }
  const meta = JSON.parse(fs.readFileSync(metaPath, 'utf8'));
  const cfgPath = path.join(STL_DIR, `${id}.json`);
  const cfg = fs.existsSync(cfgPath) ? JSON.parse(fs.readFileSync(cfgPath, 'utf8')) : {};
  const fullPath = path.join(STL_DIR, file);
  const tris = file.toLowerCase().endsWith('.3mf') ? parse3mf(fullPath) : parseStl(fs.readFileSync(fullPath));
  const packed = packTrisToBodyBin(
    tris,
    meta.base_span[0],
    meta.base_span[1],
    meta.faction || 'allied',
    cfg.yaw_deg ?? 0,
    cfg.scale_mul ?? 1.0
  );
  fs.writeFileSync(path.join(bldDir, 'body.bin'), packed.buf);
  meta.parts = [{ name: 'body', file: 'body.bin', anim: null }];
  meta.source_stl = file;
  fs.writeFileSync(metaPath, JSON.stringify(meta, null, 2));
  console.log(`[STL-IMPORT] Imported & auto-painted ${file} -> ${id} (${packed.triCount} tris, h=${packed.height.toFixed(1)})`);
}
