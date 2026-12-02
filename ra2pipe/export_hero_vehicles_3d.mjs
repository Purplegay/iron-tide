// Export all 7 Hero Vehicle PbrMeshes directly as lightweight native 3D binary meshes
// for real-time Godot 3D SubViewport rendering + real 3D Z-buffered FX (following RA3 3D pipeline).
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { PBR_MATERIALS } from './pbr_mesh_core.mjs';
import { MTNK_MATS, HTNK_MATS, buildMtnkHull, buildMtnkTurret, buildHtnkHull, buildHtnkTurret } from './hero_tank_pbr.mjs';
import { MATS as TUNGSTEN_MATS, buildTungstenMesh } from './tungsten_model.mjs';
import { LEIZHU_MATS, buildLeizhuMesh } from './leizhu_model.mjs';
import { HARV_MATS, FV_MATS, buildHarvBody, buildHarvGun, buildFvBody, buildFvHead } from './convoy_pbr.mjs';
import { PEREGRINE_MATS, buildPeregrineMesh } from './peregrine_model.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const OUT_ROOT = path.join(ROOT, 'iron_tide', 'assets', 'ra3', 'hero_vehicles');
const TEX_OUT = path.join(OUT_ROOT, 'tex');

function clamp(v, lo, hi) { return v < lo ? lo : v > hi ? hi : v; }

// Convert PbrMesh (+X forward, +Y right/left, +Z up) -> Godot 3D right-handed (+X forward, +Y up, -Z = old +Y)
// det([[1,0,0],[0,0,1],[0,-1,0]]) = +1 -> exact right-handed transform preserving triangle winding!
function packMeshBinary(mesh, mats) {
  const faces = mesh.faces;
  const vertCount = faces.length * 3;
  // Header: 1 uint32 (vertCount) + vertCount * 12 float32 (px,py,pz, nx,ny,nz, r,g,b,wear, metal,rough, flags,texStr) -> 14 floats!
  const FLOATS_PER_VERT = 14;
  const buf = Buffer.allocUnsafe(4 + vertCount * FLOATS_PER_VERT * 4);
  buf.writeUInt32LE(vertCount, 0);
  const f32 = new Float32Array(buf.buffer, buf.byteOffset + 4, vertCount * FLOATS_PER_VERT);

  let minX = 1e9, minY = 1e9, minZ = 1e9;
  let maxX = -1e9, maxY = -1e9, maxZ = -1e9;
  let ptr = 0;

  for (let i = 0; i < faces.length; i++) {
    const f = faces[i];
    const mat = mats[f.material];
    if (!mat) throw new Error(`Missing material '${f.material}'`);

    const isLamp = !!mat.emissive;
    const isTeam = !!mat.isTeam;
    const isLens = !!mat.lens;
    const flag = isLamp ? 0.66 : (isTeam ? 0.33 : (isLens ? 1.0 : 0.0));
    const metal = clamp(mat.metalness ?? 0.5, 0.0, 1.0);
    const rough = clamp(mat.roughness ?? 0.44, 0.06, 0.96);
    const texStr = clamp(mat.aiTex ?? (mat.texStrength ? clamp(mat.texStrength * 2.2, 0.18, 0.72) : 0.30), 0.0, 1.0);
    const base = mat.base || [140, 140, 140];
    const edge = mat.edge || base;

    for (let k = 0; k < 3; k++) {
      const p = f.p[k];
      const n = f.n[k];
      const w = clamp(f.w ? f.w[k] : 0.0, 0.0, 1.0);

      const gx = p[0];
      const gy = p[2];
      const gz = -p[1];
      if (gx < minX) minX = gx; if (gx > maxX) maxX = gx;
      if (gy < minY) minY = gy; if (gy > maxY) maxY = gy;
      if (gz < minZ) minZ = gz; if (gz > maxZ) maxZ = gz;

      const nx = n[0], ny = n[2], nz = -n[1];
      const nl = Math.hypot(nx, ny, nz) || 1.0;

      // Blend base -> edge wear in sRGB color; shader converts to linear & applies bare-steel wear response!
      const sw = Math.pow(w, 1.35) * 0.50;
      const r = isLamp ? (base[0] / 255.0) : ((base[0] * (1.0 - sw) + edge[0] * sw) / 255.0);
      const g = isLamp ? (base[1] / 255.0) : ((base[1] * (1.0 - sw) + edge[1] * sw) / 255.0);
      const b = isLamp ? (base[2] / 255.0) : ((base[2] * (1.0 - sw) + edge[2] * sw) / 255.0);

      f32[ptr++] = gx;
      f32[ptr++] = gy;
      f32[ptr++] = gz;
      f32[ptr++] = nx / nl;
      f32[ptr++] = ny / nl;
      f32[ptr++] = nz / nl;
      f32[ptr++] = clamp(r, 0.0, 1.0);
      f32[ptr++] = clamp(g, 0.0, 1.0);
      f32[ptr++] = clamp(b, 0.0, 1.0);
      f32[ptr++] = w;
      f32[ptr++] = metal;
      f32[ptr++] = rough;
      f32[ptr++] = flag;
      f32[ptr++] = isLamp || isLens ? 0.0 : texStr;
    }
  }

  return {
    buf,
    tris: faces.length,
    bounds: { min: [minX, minY, minZ], max: [maxX, maxY, maxZ] },
  };
}

function writeVehicle(key, spec) {
  const dir = path.join(OUT_ROOT, key);
  fs.mkdirSync(dir, { recursive: true });
  const partsOut = {};
  let totalTris = 0;
  for (const [pname, mesh] of Object.entries(spec.parts)) {
    const packed = packMeshBinary(mesh, { ...PBR_MATERIALS, ...spec.mats });
    const fname = `${pname}.bin`;
    fs.writeFileSync(path.join(dir, fname), packed.buf);
    partsOut[pname] = { file: fname, tris: packed.tris, bounds: packed.bounds };
    totalTris += packed.tris;
  }
  const manifest = {
    version: 1,
    key,
    armor_tex: spec.armorTex,
    tex_scale: spec.texScale ?? 26.0,
    bump_strength: spec.bumpStrength ?? 0.55,
    camera_size: spec.cameraSize,
    camera_target_y: spec.cameraTargetY,
    frame_size: spec.frameSize,
    draw_y_ratio: spec.drawYRatio ?? 0.56,
    model_scale: spec.modelScale ?? 1.0,
    turret_pivot: spec.turretPivot || [0, 0, 0],
    turret_local: !!spec.turretLocal,
    anchors: spec.anchors || {},
    parts: partsOut,
  };
  fs.writeFileSync(path.join(dir, 'vehicle.json'), JSON.stringify(manifest, null, 2));
  console.log(`[3D-EXPORT] ${key}: parts=${Object.keys(partsOut).join(',')} totalTris=${totalTris}`);
}

function copyArmorTextures() {
  fs.mkdirSync(TEX_OUT, { recursive: true });
  for (const name of ['heavy_industrial_armor_tex.png', 'tactical_composite_armor_tex.png']) {
    const src = path.join(HERE, 'textures', name);
    const dst = path.join(TEX_OUT, name);
    if (fs.existsSync(src)) {
      fs.copyFileSync(src, dst);
    }
  }
}

const wanted = new Set(process.argv.slice(2));
const doAll = wanted.size === 0 || wanted.has('all');

copyArmorTextures();

if (doAll || wanted.has('ttnk')) {
  writeVehicle('ttnk', {
    mats: LEIZHU_MATS,
    armorTex: 'heavy_industrial_armor_tex.png',
    texScale: 24.0,
    bumpStrength: 0.58,
    cameraSize: 96.0,
    cameraTargetY: 13.0,
    frameSize: [88.0, 88.0],
    drawYRatio: 0.58,
    parts: { body: buildLeizhuMesh() },
    anchors: {
      // Exact 3D Godot coords (+X forward, +Y up, -Z = old +Y) of Leizhu's 6 crown electrodes & reactor core!
      reactor: [4.2, 24.8, 0.0],
      coil_center: [4.2, 23.0, 0.0],
      electrodes: [0, 1, 2, 3, 4, 5].map(i => {
        const a = (i * Math.PI * 2) / 6 + Math.PI / 6;
        return [Number((4.2 + Math.cos(a) * 11.4).toFixed(2)), 28.4, Number((-Math.sin(a) * 11.4).toFixed(2))];
      }),
      cap_drum: [-16.0, 16.5, 0.0],
    },
  });
}

if (doAll || wanted.has('tnkd')) {
  writeVehicle('tnkd', {
    mats: TUNGSTEN_MATS,
    armorTex: 'tactical_composite_armor_tex.png',
    texScale: 24.0,
    bumpStrength: 0.52,
    cameraSize: 122.0,
    cameraTargetY: 14.0,
    frameSize: [104.0, 104.0],
    drawYRatio: 0.57,
    parts: {
      mobile: buildTungstenMesh(false),
      braced: buildTungstenMesh(true),
    },
    anchors: {
      breech: [20.0, 18.9, 0.0],
      muzzle: [43.2, 18.9, 0.0],
      optic: [0.8, 28.8, 0.0],
      spade_l: [26.8, 0.6, 15.8],
      spade_r: [26.8, 0.6, -15.8],
    },
  });
}

if (doAll || wanted.has('mtnk')) {
  writeVehicle('mtnk', {
    mats: MTNK_MATS,
    armorTex: 'tactical_composite_armor_tex.png',
    texScale: 24.0,
    bumpStrength: 0.52,
    cameraSize: 94.0,
    cameraTargetY: 10.5,
    frameSize: [80.0, 80.0],
    drawYRatio: 0.57,
    turretPivot: [0.0, 0.0, 0.0],
    parts: {
      hull: buildMtnkHull(),
      turret: buildMtnkTurret(),
    },
    anchors: {
      muzzle: [32.64, 12.94, 0.71],
      thruster_l: [-22.4, 9.8, 6.2],
      thruster_r: [-22.4, 9.8, -6.2],
      core: [-9.2, 19.6, 0.0],
    },
  });
}

if (doAll || wanted.has('htnk')) {
  writeVehicle('htnk', {
    mats: HTNK_MATS,
    armorTex: 'heavy_industrial_armor_tex.png',
    texScale: 24.0,
    bumpStrength: 0.62,
    cameraSize: 96.0,
    cameraTargetY: 11.5,
    frameSize: [84.0, 84.0],
    drawYRatio: 0.57,
    turretPivot: [0.0, 0.0, 0.0],
    parts: {
      hull: buildHtnkHull(),
      turret: buildHtnkTurret(),
    },
    anchors: {
      muzzle: [30.17, 14.57, 0.0],
      stack_l: [-12.0, 23.8, 6.6],
      stack_r: [-12.0, 23.8, -6.6],
      furnace: [-10.0, 21.5, 0.0],
    },
  });
}

if (doAll || wanted.has('harv')) {
  writeVehicle('harv', {
    mats: HARV_MATS,
    armorTex: 'heavy_industrial_armor_tex.png',
    texScale: 26.0,
    bumpStrength: 0.62,
    cameraSize: 118.0,
    cameraTargetY: 15.0,
    frameSize: [104.0, 104.0],
    drawYRatio: 0.57,
    turretPivot: [15.0, 14.0, -6.3],
    turretLocal: true,
    parts: {
      empty: buildHarvBody({ loaded: false, press: 0.0, recoil: 0.0 }),
      laden: buildHarvBody({ loaded: true, press: 0.0, recoil: 0.0 }),
      press: buildHarvBody({ loaded: true, press: 1.0, recoil: 0.0 }),
      gun: buildHarvGun(),
    },
    anchors: {
      claw_tip: [32.5, 19.8, 0.0],
      claw_press: [34.5, 14.5, 0.0],
    },
  });
}

if (doAll || wanted.has('fv')) {
  writeVehicle('fv', {
    mats: FV_MATS,
    armorTex: 'tactical_composite_armor_tex.png',
    texScale: 24.0,
    bumpStrength: 0.54,
    cameraSize: 96.0,
    cameraTargetY: 12.0,
    frameSize: [84.0, 84.0],
    drawYRatio: 0.58,
    turretPivot: [1.0, 15.3, 0.0],
    turretLocal: true,
    parts: {
      cruise: buildFvBody(0.0),
      open: buildFvBody(1.0),
      rack: buildFvHead('rack'),
      gun: buildFvHead('gun'),
      repair: buildFvHead('repair'),
    },
    anchors: {
      mirror_center: [-14.2, 23.5, 0.0],
      headlight_l: [22.2, 8.2, 6.2],
      headlight_r: [22.2, 8.2, -6.2],
    },
  });
}

if (doAll || wanted.has('orca')) {
  writeVehicle('orca', {
    mats: PEREGRINE_MATS,
    armorTex: 'tactical_composite_armor_tex.png',
    texScale: 24.0,
    bumpStrength: 0.48,
    cameraSize: 108.0,
    cameraTargetY: 11.5,
    frameSize: [88.0, 88.0],
    drawYRatio: 0.58,
    parts: { body: buildPeregrineMesh() },
    anchors: {
      nozzle_l: [-22.5, 8.0, 6.6],
      nozzle_r: [-22.5, 8.0, -6.6],
      wingtip_l: [-8.5, 8.5, 22.0],
      wingtip_r: [-8.5, 8.5, -22.0],
    },
  });
}
