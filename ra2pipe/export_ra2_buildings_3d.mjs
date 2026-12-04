// Export the 6 core RA2 prototype building PbrMeshes into lightweight native 3D binary meshes
// for real-time Godot 3D rendering in the RA3 3D Stage preview.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { BLD_MATS, RA2_BUILDING_BUILDERS } from './ra2_buildings_pbr.mjs';
import { RA2_DEFENSE_BUILDERS } from './ra2_defenses_pbr.mjs';
import { RA2_ECONOMY_BUILDERS } from './ra2_economy_pbr.mjs';
import { RA2_TECH_SUPER_BUILDERS } from './ra2_tech_super_pbr.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(HERE, '..');
const OUT_ROOT = path.join(ROOT, 'iron_tide', 'assets', 'ra3', 'ra2_buildings');

function clamp(v, lo, hi) { return v < lo ? lo : v > hi ? hi : v; }

// Convert PbrMesh (+X NE, +Y NW, +Z Up) -> Godot 3D right-handed (+X, +Y = old +Z, -Z = old +Y)
// det([[1,0,0],[0,0,1],[0,-1,0]]) = +1 -> exact right-handed transform preserving winding!
function packMeshBinary(mesh, mats) {
  const faces = mesh.faces;
  const vertCount = faces.length * 3;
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
    const rough = clamp(mat.roughness ?? 0.5, 0.06, 0.96);
    const texStr = clamp(mat.texStrength ?? 0.25, 0.0, 1.0);
    const base = mat.base || [140, 140, 140];
    const edge = mat.edge || base;

    for (let k = 0; k < 3; k++) {
      const p = f.p[k];
      const n = f.n[k];
      const w = clamp(f.w ? f.w[k] : 0.0, 0.0, 1.0);

      const gx = p[0];
      const gy = p[2];
      const gz = -p[1];
      if (!Number.isFinite(gx) || !Number.isFinite(gy) || !Number.isFinite(gz)) {
        throw new Error(`Non-finite vertex in material '${f.material}' face ${i}`);
      }
      if (gx < minX) minX = gx; if (gx > maxX) maxX = gx;
      if (gy < minY) minY = gy; if (gy > maxY) maxY = gy;
      if (gz < minZ) minZ = gz; if (gz > maxZ) maxZ = gz;

      let nx = n[0], ny = n[2], nz = -n[1];
      let nl = Math.hypot(nx, ny, nz);
      if (!Number.isFinite(nl) || nl < 1e-6) {
        nx = 0; ny = 1; nz = 0; nl = 1;
      }

      const sw = Math.pow(w, 1.35) * 0.48;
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
      f32[ptr++] = (isLamp || isLens) ? 0.0 : texStr;
    }
  }

  return {
    buf,
    faceCount: faces.length,
    vertCount,
    bounds: {
      min: [Number(minX.toFixed(3)), Number(minY.toFixed(3)), Number(minZ.toFixed(3))],
      max: [Number(maxX.toFixed(3)), Number(maxY.toFixed(3)), Number(maxZ.toFixed(3))],
    },
  };
}

fs.mkdirSync(OUT_ROOT, { recursive: true });
const index = {};

function decalsForBuilding(baseId, damaged) {
  // Coordinates in Godot model space: (x = pbr.x, y = pbr.z [Up], z = -pbr.y)
  switch (baseId) {
    case 'GACNST':
      return [
        { tex: 'allied_eagle.png', pos: [-14.2, 31.0, 17.0], normal: [-1, 0, 0], size: [11.5, 11.5] },
        { tex: 'hazard_stripes.png', pos: [-51.5, 4.35, 15.0], normal: [0, 1, 0], up: [1, 0, 0], size: [34.0, 4.6] },
        { tex: 'stencil_allied.png', pos: [16.0, 13.5, 44.5], normal: [0, 0, 1], size: [18.0, 9.0] },
        { tex: 'high_voltage.png', pos: [-40.0, 16.5, -24.5], normal: [-1, 0, 0], size: [7.5, 7.5] },
      ];
    case 'GAPOWR':
      return [
        { tex: 'high_voltage.png', pos: [-19.5, 3.65, 19.5], normal: [0, 1, 0], up: [1, 0, -1], size: [9.5, 9.5] },
        { tex: 'allied_eagle.png', pos: [-22.6, 15.5, 0.0], normal: [-1, 0, 0], size: [7.6, 7.6] },
        { tex: 'allied_eagle.png', pos: [0.0, 15.5, 22.6], normal: [0, 0, 1], size: [7.6, 7.6] },
      ];
    case 'GAPILE':
      return [
        { tex: 'hazard_stripes.png', pos: [-24.5, 3.45, -18.0], normal: [0, 1, 0], up: [1, 0, 0], size: [22.0, 3.8] },
        { tex: 'hazard_stripes.png', pos: [-24.5, 3.45, 18.0], normal: [0, 1, 0], up: [1, 0, 0], size: [22.0, 3.8] },
        { tex: 'allied_eagle.png', pos: [-19.8, 25.4, -18.0], normal: [-1, 0, 0], size: [7.8, 7.8] },
        { tex: 'allied_eagle.png', pos: [-19.8, 25.4, 18.0], normal: [-1, 0, 0], size: [7.8, 7.8] },
        { tex: 'stencil_allied.png', pos: [2.0, 12.0, 39.2], normal: [0, 0, 1], size: [14.0, 7.0] },
      ];
    case 'NACNST':
      return [
        { tex: 'hazard_stripes.png', pos: [-20.0, 4.35, 51.5], normal: [0, 1, 0], up: [0, 0, 1], size: [34.0, 4.8] },
        { tex: 'soviet_star.png', pos: [28.0, 17.5, 37.8], normal: [0, 0, 1], size: [10.5, 10.5] },
        { tex: 'stencil_soviet.png', pos: [-51.5, 18.0, -4.0], normal: [-1, 0, 0], size: [18.0, 9.0] },
      ];
    case 'NAPOWR':
      return [
        { tex: 'high_voltage.png', pos: [-20.2, 16.5, -28.0], normal: [-1, 0, 0], size: [9.0, 9.0] },
        { tex: 'high_voltage.png', pos: [-20.2, 16.5, 28.0], normal: [-1, 0, 0], size: [9.0, 9.0] },
        { tex: 'soviet_star.png', pos: [0.0, 31.2, -30.0], normal: [0, 1, 0], up: [1, 0, 0], size: [8.5, 8.5] },
        { tex: 'hazard_stripes.png', pos: [-25.0, 3.65, 0.0], normal: [0, 1, 0], up: [1, 0, 0], size: [38.0, 4.0] },
      ];
    case 'NAHAND':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 26.8, 19.8], normal: [0, 0.25, 1], size: [7.6, 7.6] },
        { tex: 'soviet_star.png', pos: [-19.8, 26.8, 0.0], normal: [-1, 0.25, 0], size: [7.6, 7.6] },
        { tex: 'hazard_stripes.png', pos: [0.0, 3.65, 26.4], normal: [0, 1, 0], up: [0, 0, 1], size: [18.0, 3.4] },
      ];
    case 'ATESLA':
      return [
        { tex: 'high_voltage.png', pos: [0.0, 7.5, 14.8], normal: [0, 0.35, 1], size: [5.2, 5.2] },
        { tex: 'allied_eagle.png', pos: [14.8, 7.5, 0.0], normal: [1, 0.35, 0], size: [5.2, 5.2] },
      ];
    case 'TESLA':
      return [
        { tex: 'high_voltage.png', pos: [9.4, 21.0, 9.4], normal: [0.707, 0, 0.707], size: [5.4, 5.4] },
        { tex: 'soviet_star.png', pos: [-9.4, 21.0, 9.4], normal: [-0.707, 0, 0.707], size: [5.4, 5.4] },
      ];
    case 'GAPILL':
      return damaged ? [] : [
        { tex: 'allied_eagle.png', pos: [0.0, 21.35, 0.0], normal: [0, 1, 0], up: [0, 0, 1], size: [9.2, 9.2] },
      ];
    case 'NASAM':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 25.2, 13.5], normal: [0, 0, 1], size: [6.8, 6.8], part: 'turret_sam' },
        { tex: 'stencil_allied.png', pos: [0.0, 25.2, -13.5], normal: [0, 0, -1], size: [9.2, 4.6], part: 'turret_sam' },
      ];
    case 'NALASR':
      return [
        { tex: 'soviet_star.png', pos: [-4.0, 19.0, 8.6], normal: [0, 0.15, 1], size: [5.8, 5.8], part: 'turret_sentry' },
        { tex: 'stencil_soviet.png', pos: [-4.0, 19.0, -8.6], normal: [0, 0.15, -1], size: [8.4, 4.2], part: 'turret_sentry' },
      ];
    case 'NAFLAK':
      return [
        { tex: 'soviet_star.png', pos: [-1.2, 20.5, 8.5], normal: [0, 0, 1], size: [6.2, 6.2], part: 'turret_flak' },
        { tex: 'soviet_star.png', pos: [-1.2, 20.5, -8.5], normal: [0, 0, -1], size: [6.2, 6.2], part: 'turret_flak' },
      ];
    case 'GAREFN':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 22.0, 26.5], normal: [0, 0, 1], size: [10.0, 10.0] },
        { tex: 'hazard_stripes.png', pos: [0.0, 4.9, 52.0], normal: [0, 1, 0], up: [0, 0, 1], size: [34.0, 4.2] },
      ];
    case 'NAREFN':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 24.0, 7.0], normal: [0, 0, 1], size: [9.5, 9.5] },
        { tex: 'hazard_stripes.png', pos: [0.0, 4.6, 52.0], normal: [0, 1, 0], up: [0, 0, 1], size: [34.0, 4.2] },
      ];
    case 'GAWEAP':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 28.5, 50.5], normal: [0, 0, 1], size: [11.5, 11.5] },
        { tex: 'hazard_stripes.png', pos: [0.0, 4.9, 68.0], normal: [0, 1, 0], up: [0, 0, 1], size: [40.0, 4.6] },
      ];
    case 'NAWEAP':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 26.5, 52.5], normal: [0, 0, 1], size: [11.5, 11.5] },
        { tex: 'hazard_stripes.png', pos: [0.0, 4.9, 68.0], normal: [0, 1, 0], up: [0, 0, 1], size: [40.0, 4.6] },
      ];
    case 'GAAIRC':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 22.0, -13.5], normal: [0, 0, 1], size: [8.0, 8.0] },
        { tex: 'hazard_stripes.png', pos: [0.0, 5.2, 42.0], normal: [0, 1, 0], up: [0, 0, 1], size: [36.0, 3.6] },
      ];
    case 'NARADR':
      return [
        { tex: 'soviet_star.png', pos: [14.0, 11.0, 14.0], normal: [0.707, 0, 0.707], size: [6.8, 6.8] },
        { tex: 'high_voltage.png', pos: [-14.0, 11.0, 14.0], normal: [-0.707, 0, 0.707], size: [6.4, 6.4] },
      ];
    case 'GAYARD':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 26.0, -21.0], normal: [0, 0, 1], size: [11.0, 11.0] },
        { tex: 'stencil_allied.png', pos: [-43.0, 14.0, 23.0], normal: [0, 0, 1], size: [13.0, 6.5] },
        { tex: 'stencil_allied.png', pos: [43.0, 14.0, 23.0], normal: [0, 0, 1], size: [13.0, 6.5] },
      ];
    case 'NAYARD':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 22.0, -23.5], normal: [0, 0, 1], size: [10.5, 10.5] },
        { tex: 'stencil_soviet.png', pos: [-43.0, 14.0, 21.0], normal: [0, 0, 1], size: [13.0, 6.5] },
        { tex: 'stencil_soviet.png', pos: [43.0, 14.0, 21.0], normal: [0, 0, 1], size: [13.0, 6.5] },
      ];
    case 'GADEPT':
      return [
        { tex: 'allied_eagle.png', pos: [-32.0, 13.0, -17.5], normal: [0, 0, 1], size: [8.0, 8.0] },
        { tex: 'hazard_stripes.png', pos: [4.0, 4.1, 36.0], normal: [0, 1, 0], up: [0, 0, 1], size: [26.0, 3.8] },
      ];
    case 'NADEPT':
      return [
        { tex: 'soviet_star.png', pos: [8.0, 14.5, -15.6], normal: [0, 0, 1], size: [8.5, 8.5] },
        { tex: 'hazard_stripes.png', pos: [0.0, 4.2, 48.0], normal: [0, 1, 0], up: [0, 0, 1], size: [34.0, 4.0] },
      ];
    case 'GATECH':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 48.0, 36.4], normal: [0, 0, 1], size: [9.5, 9.5] },
        { tex: 'stencil_allied.png', pos: [0.0, 10.0, 34.4], normal: [0, 0, 1], size: [14.0, 7.0] },
      ];
    case 'NATECH':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 19.8, 39.4], normal: [0, 0, 1], size: [8.5, 8.5] },
        { tex: 'stencil_soviet.png', pos: [28.5, 16.0, 36.2], normal: [0, 0, 1], size: [11.0, 5.5] },
      ];
    case 'GAGAP':
      return [
        { tex: 'high_voltage.png', pos: [0.0, 9.0, 16.2], normal: [0, 0, 1], size: [5.5, 5.5] },
      ];
    case 'GASPYSAT':
      return [
        { tex: 'allied_eagle.png', pos: [-16.5, 14.0, -1.0], normal: [0, 0, 1], size: [6.8, 6.8] },
        { tex: 'stencil_allied.png', pos: [8.0, 10.5, 18.2], normal: [0, 0, 1], size: [10.0, 5.0] },
      ];
    case 'NACLON':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 11.0, 26.4], normal: [0, 0, 1], size: [7.6, 7.6] },
        { tex: 'high_voltage.png', pos: [-19.0, 9.0, 24.4], normal: [0, 0, 1], size: [5.8, 5.8] },
      ];
    case 'NAPSIS':
      return [
        { tex: 'high_voltage.png', pos: [12.0, 10.0, 12.0], normal: [0.707, 0, 0.707], size: [6.0, 6.0] },
        { tex: 'soviet_star.png', pos: [-12.0, 10.0, 12.0], normal: [-0.707, 0, 0.707], size: [6.0, 6.0] },
      ];
    case 'GAOREP':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 16.5, 37.0], normal: [0, 0, 1], size: [8.8, 8.8] },
        { tex: 'high_voltage.png', pos: [26.8, 16.5, -15.5], normal: [0.866, 0, -0.5], size: [7.2, 7.2] },
      ];
    case 'GTGCAN':
      return [
        { tex: 'allied_eagle.png', pos: [-4.0, 24.5, 12.0], normal: [0, 0, 1], size: [8.2, 8.2], part: 'turret_gcannon' },
        { tex: 'allied_eagle.png', pos: [-4.0, 24.5, -12.0], normal: [0, 0, -1], size: [8.2, 8.2], part: 'turret_gcannon' },
      ];
    case 'GACSPH':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 12.0, 48.0], normal: [0, 0, 1], size: [10.0, 10.0] },
        { tex: 'high_voltage.png', pos: [-18.0, 28.0, -24.5], normal: [0, 0, 1], size: [7.6, 7.6] },
        { tex: 'high_voltage.png', pos: [18.0, 28.0, -24.5], normal: [0, 0, 1], size: [7.6, 7.6] },
      ];
    case 'GAWEAT':
      return [
        { tex: 'allied_eagle.png', pos: [0.0, 10.5, 36.2], normal: [0, 0, 1], size: [8.5, 8.5] },
        { tex: 'high_voltage.png', pos: [22.0, 15.0, 22.0], normal: [0.707, 0, 0.707], size: [7.0, 7.0] },
      ];
    case 'NAIRON':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 10.5, 35.8], normal: [0, 0, 1], size: [8.8, 8.8] },
        { tex: 'high_voltage.png', pos: [24.0, 12.0, 24.0], normal: [0.707, 0, 0.707], size: [7.2, 7.2] },
      ];
    case 'NANRCT':
      return [
        { tex: 'high_voltage.png', pos: [0.0, 16.0, 21.5], normal: [0, 0, 1], size: [9.5, 9.5] },
        { tex: 'soviet_star.png', pos: [0.0, 9.0, 39.8], normal: [0, 0, 1], size: [8.0, 8.0] },
      ];
    case 'NAMISL':
      return [
        { tex: 'soviet_star.png', pos: [0.0, 11.0, 34.0], normal: [0, 0, 1], size: [9.0, 9.0] },
        { tex: 'high_voltage.png', pos: [24.0, 11.0, 24.0], normal: [0.707, 0, 0.707], size: [7.5, 7.5] },
      ];
    default:
      return [];
  }
}

for (const builder of [...RA2_BUILDING_BUILDERS, ...RA2_DEFENSE_BUILDERS, ...RA2_ECONOMY_BUILDERS, ...RA2_TECH_SUPER_BUILDERS]) {
  const spec = builder();
  const key = spec.id.toLowerCase();
  const dir = path.join(OUT_ROOT, key);
  fs.mkdirSync(dir, { recursive: true });

  let totalFaces = 0;
  let minY = 1e9, maxY = -1e9;
  const manifestParts = [];

  for (const part of spec.parts) {
    const packed = packMeshBinary(part.mesh, BLD_MATS);
    const binName = `${part.name}.bin`;
    fs.writeFileSync(path.join(dir, binName), packed.buf);
    totalFaces += packed.faceCount;
    if (packed.bounds.min[1] < minY) minY = packed.bounds.min[1];
    if (packed.bounds.max[1] > maxY) maxY = packed.bounds.max[1];
    manifestParts.push({
      name: part.name,
      file: binName,
      faces: packed.faceCount,
      bounds: packed.bounds,
      anim: part.anim || null,
    });
  }

  const baseId = spec.id.replace(/_DAMAGED$/, '');
  const isDamaged = spec.id.endsWith('_DAMAGED');
  const manifest = {
    id: spec.id,
    faction: spec.faction,
    footprint: spec.footprint,
    base_span: spec.baseSpan,
    yaw_offset_deg: spec.yawOffsetDeg || 0.0,
    build_base_y: spec.buildBaseY,
    build_max_y: Number(maxY.toFixed(3)),
    build_glow: spec.buildGlow,
    armor_tex: spec.armorTex,
    panel_map: spec.panelMap,
    muzzle_local: spec.muzzleLocal || null,
    muzzle_part: spec.muzzlePart || '',
    tesla_arcs: !!spec.teslaArcs,
    total_faces: totalFaces,
    parts: manifestParts,
    neons: spec.neons || [],
    fire_sites: spec.fireSites || [],
    decals: spec.decals || decalsForBuilding(baseId, isDamaged),
  };

  fs.writeFileSync(path.join(dir, 'building.json'), JSON.stringify(manifest, null, 2));
  index[spec.id] = key;
  console.log(`[EXPORT] ${spec.id} -> ${key}/ (${totalFaces} tris, height=${maxY.toFixed(1)}, parts=${manifestParts.length})`);
}

fs.writeFileSync(path.join(OUT_ROOT, 'manifest.json'), JSON.stringify({ buildings: index }, null, 2));
console.log(`[DONE] Exported ${Object.keys(index).length} RA2 3D building prototypes to ${OUT_ROOT}`);
