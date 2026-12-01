// Bake 3D multi-pitch missile atlases (V3ROCKET, DMISL, CMISL) with native YR VPL lighting + 2x detail,
// Dreadnought single-rail hulls (DRED_L, DRED_R), V3TAKOFF takeoff FX, and exact 3D launch sockets.
// Usage (from IronTide root): node ra2pipe/missile_pitch_art.mjs "<YR game dir>"
import fs from 'node:fs';
import path from 'node:path';
import { YrSource, sha256 } from './lib/yr_source.mjs';
import { decodePal, decodeShp, encodePng, encodePngIndexed, montageIndexed } from './art_lib.mjs';
import { parseVxl, parseHva, poseVxl } from './vxl_lib.mjs';
import { renderSurface, parseVpl } from './voxel_surface.mjs';

const gameDir = process.argv[2] || 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Command & Conquer Red Alert II';
const project = path.resolve('iron_tide');
const src = new YrSource(gameDir);

const unitPal = decodePal(src.read('unittem.pal').data);
for (let i = 16; i < 32; i++) {
  const level = unitPal[i * 4] / 252;
  [87, 168, 255].forEach((value, channel) => { unitPal[i * 4 + channel] = Math.round(value * level); });
}
const animPal = decodePal(src.read('anim.pal').data);
const vpl = parseVpl(src.read('voxels.vpl').data);

const FACINGS = 32;
// 15 exact 3D pitch angles covering dive (-60..0), rail raise (0..18.9..45), climb, and Boomer vertical (90).
const PITCHES = [-60, -45, -30, -15, 0, 7.5, 15, 18.9, 24, 30, 37.5, 45, 60, 75, 90];

function loadPosed(stem) {
  const vxlHit = src.read(stem + '.vxl');
  if (!vxlHit) throw new Error('Missing ' + stem + '.vxl');
  const hvaHit = src.read(stem + '.hva');
  let model = parseVxl(vxlHit.data);
  if (hvaHit) model = poseVxl(model, parseHva(hvaHit.data), 0);
  return { model, source: vxlHit.source, sha256: sha256(vxlHit.data) };
}

function mulPitchMatrix(m, pitchDeg) {
  const rad = (pitchDeg * Math.PI) / 180;
  const cp = Math.cos(rad), sp = Math.sin(rad);
  // Left-multiply by pitch rotation around local Y axis (+X pitches up toward +Z):
  // x' = cp*x - sp*z, y' = y, z' = sp*x + cp*z
  return [
    cp * m[0] - sp * m[8], cp * m[1] - sp * m[9], cp * m[2] - sp * m[10], cp * m[3] - sp * m[11],
    m[4], m[5], m[6], m[7],
    sp * m[0] + cp * m[8], sp * m[1] + cp * m[9], sp * m[2] + cp * m[10], sp * m[3] + cp * m[11],
  ];
}

function pitchModel(model, pitchDeg) {
  return {
    ...model,
    limbs: model.limbs.map(limb => ({
      ...limb,
      matrix: mulPitchMatrix(limb.matrix, pitchDeg),
    })),
  };
}

function projectPoint(p, facing) {
  const az = Math.PI / 4 - (facing * Math.PI * 2) / FACINGS;
  const c = Math.cos(az), s = Math.sin(az), ce = Math.sqrt(3) / 2;
  const right = [-s, c, 0];
  const up = [-c * 0.5, -s * 0.5, ce];
  return [
    p[0] * right[0] + p[1] * right[1] + p[2] * right[2],
    -(p[0] * up[0] + p[1] * up[1] + p[2] * up[2]),
  ];
}

function rotatePointPitch(p, pitchDeg) {
  const rad = (pitchDeg * Math.PI) / 180;
  const cp = Math.cos(rad), sp = Math.sin(rad);
  return [p[0] * cp - p[2] * sp, p[1], p[0] * sp + p[2] * cp];
}

function modelBounds(model) {
  let min = [1e9, 1e9, 1e9], max = [-1e9, -1e9, -1e9];
  for (const l of model.limbs) {
    const m = l.matrix;
    const sx = (l.maxBounds[0] - l.minBounds[0]) / l.sizeX;
    const sy = (l.maxBounds[1] - l.minBounds[1]) / l.sizeY;
    const sz = (l.maxBounds[2] - l.minBounds[2]) / l.sizeZ;
    for (const vx of l.voxels) {
      const px = l.minBounds[0] + (vx.x + 0.5) * sx;
      const py = l.minBounds[1] + (vx.y + 0.5) * sy;
      const pz = l.minBounds[2] + (vx.z + 0.5) * sz;
      const wx = m[0] * px + m[1] * py + m[2] * pz + m[3];
      const wy = m[4] * px + m[5] * py + m[6] * pz + m[7];
      const wz = m[8] * px + m[9] * py + m[10] * pz + m[11];
      min[0] = Math.min(min[0], wx); min[1] = Math.min(min[1], wy); min[2] = Math.min(min[2], wz);
      max[0] = Math.max(max[0], wx); max[1] = Math.max(max[1], wy); max[2] = Math.max(max[2], wz);
    }
  }
  return { min, max };
}

function writeVxlAtlas(outStem, rows, metadata, shadow = false) {
  const all = rows.flat();
  const minX = Math.min(...all.map(f => f.minX));
  const minY = Math.min(...all.map(f => f.minY));
  const cw = Math.ceil(Math.max(...all.map(f => f.minX + f.width)) - minX) + 4;
  const ch = Math.ceil(Math.max(...all.map(f => f.minY + f.height)) - minY) + 4;
  const poses = rows.length;
  const width = FACINGS * (cw + 2) + 2;
  const height = poses * (ch + 2) + 2;
  if (width * 2 > 16384 || height * 2 > 16384) {
    throw new Error(`${outStem}: 2x detail atlas ${width * 2}x${height * 2} exceeds 16384`);
  }
  const pixels = new Uint8Array(width * height * 4);
  rows.forEach((row, poseIdx) => {
    row.forEach((im, f) => {
      const ox = 2 + f * (cw + 2) + Math.round(im.minX - minX);
      const oy = 2 + poseIdx * (ch + 2) + Math.round(im.minY - minY);
      for (let y = 0; y < im.height; y++) {
        for (let x = 0; x < im.width; x++) {
          const s = (y * im.width + x) * 4;
          if (!im.rgba[s + 3]) continue;
          const d = ((oy + y) * width + (ox + x)) * 4;
          pixels[d] = shadow ? 0 : im.rgba[s];
          pixels[d + 1] = shadow ? 0 : im.rgba[s + 1];
          pixels[d + 2] = shadow ? 0 : im.rgba[s + 2];
          pixels[d + 3] = im.rgba[s + 3];
        }
      }
    });
  });
  const basePath = path.join(project, 'assets/ra2/vxl', outStem);
  fs.writeFileSync(basePath + '.png', encodePng(width, height, pixels));
  if (!shadow) {
    const hdW = width * 2, hdH = height * 2;
    const hd = new Uint8Array(hdW * hdH * 4);
    rows.forEach((row, poseIdx) => {
      row.forEach((im, f) => {
        const ox = (2 + f * (cw + 2) + Math.round(im.minX - minX)) * 2;
        const oy = (2 + poseIdx * (ch + 2) + Math.round(im.minY - minY)) * 2;
        const stride = im.width * 2 * 4;
        for (let y = 0; y < im.height * 2; y++) {
          hd.set(im.detailRgba.subarray(y * stride, (y + 1) * stride), ((oy + y) * hdW + ox) * 4);
        }
      });
    });
    fs.writeFileSync(basePath + '_detail.png', encodePng(hdW, hdH, hd));
  }
  const meta = {
    ...metadata,
    facings: FACINGS,
    frameW: cw,
    frameH: ch,
    facing_offset: 16,
    poses,
    fps: 0,
    surface_render: 'surface-vpl-2x',
    detail_scale: shadow ? 1 : 2,
    palette_lit: true,
  };
  fs.writeFileSync(basePath + '.json', JSON.stringify(meta, null, 2) + '\n');
  return { cw, ch, minX, minY, width, height };
}

// 1. Export V3TAKOFF.SHP
console.log('1. Extracting V3TAKOFF.SHP...');
{
  const tk = src.read('v3takoff.shp');
  if (!tk) throw new Error('Missing v3takoff.shp');
  const shp = decodeShp(tk.data);
  const cols = Math.min(12, shp.frames.length);
  const sheet = montageIndexed(shp, cols);
  fs.writeFileSync(path.join(project, 'assets/ra2/fx/V3TAKOFF.png'), encodePngIndexed(sheet.width, sheet.height, sheet.indices, animPal));
  fs.writeFileSync(path.join(project, 'assets/ra2/fx/V3TAKOFF.json'), JSON.stringify({
    id: 'V3TAKOFF',
    source: tk.source,
    source_sha256: sha256(tk.data),
    palette: 'ANIM.PAL',
    cell: [shp.width, shp.height],
    cols,
    count: shp.frames.length,
    rects: sheet.rects,
    fps: 225 / 60,
    translucent: true,
    translucency: 50,
  }) + '\n');
  console.log(`   V3TAKOFF: ${shp.frames.length} frames ${shp.width}x${shp.height} @ 3.75fps`);
}

// 2. Bake 3D multi-pitch missile atlases (V3ROCKET_pitch, DMISL_pitch, CMISL_pitch)
console.log('2. Baking 3D multi-pitch missile atlases...');
const missileMeta = {};
for (const [id, stem] of [['V3ROCKET', 'v3rocket'], ['DMISL', 'dmisl'], ['CMISL', 'bsubmisl']]) {
  const { model, source, sha256: hash } = loadPosed(stem);
  const bounds = modelBounds(model);
  const noseLen = bounds.max[0];
  const noseCenterZ = (bounds.min[2] + bounds.max[2]) * 0.5;
  const rows = PITCHES.map(deg => {
    const pitched = pitchModel(model, deg);
    return Array.from({ length: FACINGS }, (_, f) =>
      renderSurface(pitched, { pal: unitPal, vpl, facing: f, facings: FACINGS, yrVoxelLight: true })
    );
  });
  const atlas = writeVxlAtlas(id + '_pitch', rows, {
    id: id + '_pitch',
    image: stem.toUpperCase(),
    vxl: stem.toUpperCase() + '.VXL',
    source,
    source_sha256: hash,
    pitches: PITCHES,
  }, false);
  // Origin (0,0,0) = nozzle pivot inside each cell:
  const pivot = [+(1 - atlas.minX).toFixed(2), +(1 - atlas.minY).toFixed(2)];
  const noseRel = PITCHES.map(deg => {
    const nose3d = rotatePointPitch([noseLen, 0, noseCenterZ], deg);
    return Array.from({ length: FACINGS }, (_, f) => {
      const [sx, sy] = projectPoint(nose3d, f);
      return [+sx.toFixed(2), +sy.toFixed(2)];
    });
  });
  missileMeta[id] = {
    atlas: id + '_pitch',
    pitches: PITCHES,
    pivot,
    nose_len: +noseLen.toFixed(2),
    nose_rel: noseRel,
  };
  console.log(`   ${id}_pitch: ${atlas.cw}x${atlas.ch} x ${PITCHES.length} pitches (2x: ${atlas.width * 2}x${atlas.height * 2}), pivot=${JSON.stringify(pivot)}`);
}

// 3. Bake Dreadnought single-rail hulls (DRED_L = slot 0 port empty / slot 1 stbd loaded; DRED_R = slot 1 stbd empty / slot 0 port loaded)
console.log('3. Baking Dreadnought single-rail hulls DRED_L & DRED_R...');
{
  const dred = loadPosed('dred');
  const dredwo = loadPosed('dredwo');
  const emptySet = new Set();
  for (const l of dredwo.model.limbs) {
    const m = l.matrix;
    const sx = (l.maxBounds[0] - l.minBounds[0]) / l.sizeX;
    const sy = (l.maxBounds[1] - l.minBounds[1]) / l.sizeY;
    const sz = (l.maxBounds[2] - l.minBounds[2]) / l.sizeZ;
    for (const vx of l.voxels) {
      const px = l.minBounds[0] + (vx.x + 0.5) * sx;
      const py = l.minBounds[1] + (vx.y + 0.5) * sy;
      const pz = l.minBounds[2] + (vx.z + 0.5) * sz;
      const wx = m[0] * px + m[1] * py + m[2] * pz + m[3];
      const wy = m[4] * px + m[5] * py + m[6] * pz + m[7];
      const wz = m[8] * px + m[9] * py + m[10] * pz + m[11];
      emptySet.add(`${Math.round(wx)},${Math.round(wy)},${Math.round(wz)}`);
    }
  }
  const filterSide = (removeSign) => ({
    ...dred.model,
    limbs: dred.model.limbs.map(l => {
      const m = l.matrix;
      const sx = (l.maxBounds[0] - l.minBounds[0]) / l.sizeX;
      const sy = (l.maxBounds[1] - l.minBounds[1]) / l.sizeY;
      const sz = (l.maxBounds[2] - l.minBounds[2]) / l.sizeZ;
      const kept = l.voxels.filter(vx => {
        const px = l.minBounds[0] + (vx.x + 0.5) * sx;
        const py = l.minBounds[1] + (vx.y + 0.5) * sy;
        const pz = l.minBounds[2] + (vx.z + 0.5) * sz;
        const wx = m[0] * px + m[1] * py + m[2] * pz + m[3];
        const wy = m[4] * px + m[5] * py + m[6] * pz + m[7];
        const wz = m[8] * px + m[9] * py + m[10] * pz + m[11];
        const isMissile = !emptySet.has(`${Math.round(wx)},${Math.round(wy)},${Math.round(wz)}`);
        if (isMissile && wy * removeSign > 0) return false;
        return true;
      });
      return { ...l, voxels: kept };
    }),
  });

  // Match DRED's exact globalMinX/Y (combined with shadow) so frames align 0px with DRED & DREDWO.
  const bakeHullWithShadow = (name, model) => {
    const body = Array.from({ length: FACINGS }, (_, f) =>
      renderSurface(model, { pal: unitPal, vpl, facing: f, facings: FACINGS, yrVoxelLight: true })
    );
    const shd = Array.from({ length: FACINGS }, (_, f) =>
      renderSurface(model, { pal: unitPal, vpl, facing: f, facings: FACINGS, shadow: true, shadowGround: 0 })
    );
    const all = [...body, ...shd];
    const minX = Math.min(...all.map(f => f.minX)), minY = Math.min(...all.map(f => f.minY));
    const cw = Math.ceil(Math.max(...all.map(f => f.minX + f.width)) - minX) + 4;
    const ch = Math.ceil(Math.max(...all.map(f => f.minY + f.height)) - minY) + 4;
    if (cw !== 171 || ch !== 101) throw new Error(`${name} size ${cw}x${ch} != DRED 171x101`);
    const writeLayer = (stem, frames, isShadow) => {
      const width = FACINGS * (cw + 2) + 2, height = ch + 4;
      const pixels = new Uint8Array(width * height * 4);
      frames.forEach((im, f) => {
        const ox = 2 + f * (cw + 2) + Math.round(im.minX - minX);
        const oy = 2 + Math.round(im.minY - minY);
        for (let y = 0; y < im.height; y++) for (let x = 0; x < im.width; x++) {
          const s = (y * im.width + x) * 4;
          if (!im.rgba[s + 3]) continue;
          const d = ((oy + y) * width + (ox + x)) * 4;
          pixels[d] = isShadow ? 0 : im.rgba[s];
          pixels[d + 1] = isShadow ? 0 : im.rgba[s + 1];
          pixels[d + 2] = isShadow ? 0 : im.rgba[s + 2];
          pixels[d + 3] = im.rgba[s + 3];
        }
      });
      const basePath = path.join(project, 'assets/ra2/vxl', stem);
      fs.writeFileSync(basePath + '.png', encodePng(width, height, pixels));
      if (!isShadow) {
        const hdW = width * 2, hdH = height * 2;
        const hd = new Uint8Array(hdW * hdH * 4);
        frames.forEach((im, f) => {
          const ox = (2 + f * (cw + 2) + Math.round(im.minX - minX)) * 2;
          const oy = (2 + Math.round(im.minY - minY)) * 2;
          const stride = im.width * 2 * 4;
          for (let y = 0; y < im.height * 2; y++) {
            hd.set(im.detailRgba.subarray(y * stride, (y + 1) * stride), ((oy + y) * hdW + ox) * 4);
          }
        });
        fs.writeFileSync(basePath + '_detail.png', encodePng(hdW, hdH, hd));
      }
      fs.writeFileSync(basePath + '.json', JSON.stringify({
        id: stem,
        image: isShadow ? name : name,
        ...(isShadow ? { of: name } : { vxl: 'DRED.VXL' }),
        source: dred.source,
        facings: FACINGS,
        frameW: cw,
        frameH: ch,
        facing_offset: 16,
        poses: 1,
        fps: 0,
        pose_source: 'local VXL + HVA (single-rail diff against DREDWO)',
        shadow_projection: 'ground-plane-v2',
        surface_render: 'surface-vpl-2x',
        detail_scale: isShadow ? 1 : 2,
        palette_lit: true,
      }, null, 2) + '\n');
    };
    writeLayer(name, body, false);
    writeLayer(name + '_shd', shd, true);
    console.log(`   ${name}: ${cw}x${ch} (minX=${minX}, minY=${minY})`);
  };
  // DRED port is y > 0 (rail = +1), stbd is y < 0 (rail = -1).
  // DRED_L removes port (+1) missile; DRED_R removes stbd (-1) missile.
  bakeHullWithShadow('DRED_L', filterSide(+1));
  bakeHullWithShadow('DRED_R', filterSide(-1));
}

// 4. Compute exact 3D launch socket cell coordinates for V3 / V3WO / DRED* / BSUB
console.log('4. Computing exact 3D carrier launch sockets...');
function carrierSockets(carrierMinX, carrierMinY, points3d) {
  return points3d.map(pt =>
    Array.from({ length: FACINGS }, (_, f) => {
      const [sx, sy] = projectPoint(pt, f);
      return [+(sx - carrierMinX + 1).toFixed(2), +(sy - carrierMinY + 1).toFixed(2)];
    })
  );
}

// Inspect BSUB deck top along centerline for exact vertical launch tubes
const bsub = loadPosed('bsub').model;
let bsubDeckFrontZ = 0, bsubDeckRearZ = 0;
for (const l of bsub.limbs) {
  const m = l.matrix;
  const sx = (l.maxBounds[0] - l.minBounds[0]) / l.sizeX;
  const sy = (l.maxBounds[1] - l.minBounds[1]) / l.sizeY;
  const sz = (l.maxBounds[2] - l.minBounds[2]) / l.sizeZ;
  for (const vx of l.voxels) {
    const px = l.minBounds[0] + (vx.x + 0.5) * sx;
    const py = l.minBounds[1] + (vx.y + 0.5) * sy;
    const pz = l.minBounds[2] + (vx.z + 0.5) * sz;
    const wx = m[0] * px + m[1] * py + m[2] * pz + m[3];
    const wy = m[4] * px + m[5] * py + m[6] * pz + m[7];
    const wz = m[8] * px + m[9] * py + m[10] * pz + m[11];
    if (Math.abs(wy) <= 3.0) {
      if (wx >= -2 && wx <= 4) bsubDeckFrontZ = Math.max(bsubDeckFrontZ, wz);
      if (wx >= -16 && wx <= -10) bsubDeckRearZ = Math.max(bsubDeckRearZ, wz);
    }
  }
}
console.log(`   BSUB deck centerline Z: front(x~0)=${bsubDeckFrontZ.toFixed(2)}, rear(x~-13)=${bsubDeckRearZ.toFixed(2)}`);

const socketDoc = {
  version: 1,
  source: 'Exact 3D voxel alignment from local Steam YR VXL/HVA',
  missiles: missileMeta,
  carriers: {
    // Verified globalMinX/Y from existing atlases:
    // V3: (-34, -46), V3WO: (-33, -33), DRED/DREDWO/DRED_L/DRED_R: (-68, -60), BSUB: (-45, -40)
    V3: {
      rail_3d: [[-29.93, -0.27, 12.41]],
      sockets: carrierSockets(-34, -46, [[-29.93, -0.27, 12.41]]),
    },
    V3WO: {
      rail_3d: [[-29.93, -0.27, 12.41]],
      sockets: carrierSockets(-33, -33, [[-29.93, -0.27, 12.41]]),
    },
    // DRED: slot 0 = port (y > 0, rail = +1), slot 1 = starboard (y < 0, rail = -1)
    DRED: {
      rail_3d: [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]],
      sockets: carrierSockets(-68, -60, [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]]),
    },
    DREDWO: {
      rail_3d: [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]],
      sockets: carrierSockets(-68, -60, [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]]),
    },
    DRED_L: {
      rail_3d: [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]],
      sockets: carrierSockets(-68, -60, [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]]),
    },
    DRED_R: {
      rail_3d: [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]],
      sockets: carrierSockets(-68, -60, [[3.32, 7.62, 17.9], [3.32, -7.62, 17.9]]),
    },
    // BSUB: artmd SecondaryFireFLH=0,0,-40 & SecondSpawnOffset=-70,0,0 (forward/aft vertical tubes behind conning tower)
    BSUB: {
      rail_3d: [[0.0, 0.0, +(bsubDeckFrontZ - 2.0).toFixed(2)], [-13.0, 0.0, +(bsubDeckRearZ - 2.0).toFixed(2)]],
      sockets: carrierSockets(-45, -40, [[0.0, 0.0, +(bsubDeckFrontZ - 2.0).toFixed(2)], [-13.0, 0.0, +(bsubDeckRearZ - 2.0).toFixed(2)]]),
    },
  },
};
fs.writeFileSync(path.join(project, 'assets/ra2/vxl/missile_launch_sockets.json'), JSON.stringify(socketDoc, null, 1) + '\n');
console.log('Done!');
