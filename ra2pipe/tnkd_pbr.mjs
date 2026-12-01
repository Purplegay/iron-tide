// High-detail procedural hard-surface 3D model & GGX PBR baker for
// TNKD exclusive skin "casemate_frame" (猎隼外骨骼).
//
// Preserves all 4 signature design elements of casemate_frame:
//   1. Fixed heavy anti-tank railgun aligned to TNKD.json muzzle_model_point,
//      wrapped by 4 counter-spiraling red/blue heartbeat plasma tubes (bank 4..7)
//      passing under 3 machined locking collars.
//   2. Integrated angled armored track skirts with 2 embedded convex neon tubes
//      per side (bank 0..3, mirrored red/blue order, 5s smooth breathing),
//      each secured by 3 bolted steel+brass pipe clasps.
//   3. Low-profile armored twin-lens optical rangefinder on the rear casemate roof
//      with deep cyan-teal multi-coated lenses.
//   4. Integrated rear high-caliber turbine exhaust cowling centered at (-20, 0, 13.5)
//      with rear open cap at CAP_X = -26.37, CAP_Z = 13.5, RING_RADIUS = 5.35,
//      matching tnkd_exoframe.gd's live spinning rotor and blue spiral jet.
//
// Usage:
//   node ra2pipe/tnkd_pbr.mjs --preview   # Fast 4-angle preview + composite sheet
//   node ra2pipe/tnkd_pbr.mjs             # Full 32-facing 2x SSAA production bake

import fs from 'node:fs';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh,
  PBR_MATERIALS,
  armorTexSample,
  add,
  sub,
  cross,
  unit,
  mix3,
  clamp,
  smoothstep,
} from './pbr_mesh_core.mjs';

const PROJECT = new URL('../iron_tide/', import.meta.url);
const ART = JSON.parse(fs.readFileSync(new URL('assets/ra2/unitweapon/TNKD.json', PROJECT), 'utf8'));
const MUZZLE = ART.muzzle_model_point; // [34.630576, -0.340399, 19.580945]

const SCALE = 8;
const TILE_W = 80 * SCALE; // 640
const TILE_H = 56 * SCALE; // 448
const ATLAS_W = 8 * TILE_W; // 5120
const ATLAS_H = 4 * TILE_H; // 1792

const SHRINK = 4;
const GLOW_W = TILE_W / SHRINK; // 160
const GLOW_H = TILE_H / SHRINK; // 112
const GLOW_ATLAS_W = GLOW_W * 8; // 1280
const GLOW_ATLAS_H = GLOW_H * 4 * 16; // 7168

const TAU = Math.PI * 2;
const CE = Math.sqrt(0.75);

// --- High-Contrast Obsidian-Titanium & Gunmetal PBR Materials ---
// Calibrated for tnkd_exoframe.gd Color(0.98, 1, 1) + house_remap.gdshader
const MATS = {
  ...PBR_MATERIALS,
  // Main heavy stealth casemate armor: dark charcoal-titanium with crisp bright edge bevels
  hull: {
    base: [32, 37, 44], edge: [112, 122, 134],
    metalness: 0.58, roughness: 0.44, texStrength: 0.34, bumpStrength: 0.14, keepNeutral: true,
  },
  // Secondary dark obsidian structural armor / skirt plates / lower hull
  hull_dark: {
    base: [18, 21, 26], edge: [72, 80, 90],
    metalness: 0.54, roughness: 0.48, texStrength: 0.30, bumpStrength: 0.12, keepNeutral: true,
  },
  // Raised brushed titanium carapace plates & reactive armor tiles
  hull_light: {
    base: [54, 60, 69], edge: [152, 162, 174],
    metalness: 0.70, roughness: 0.38, texStrength: 0.30, bumpStrength: 0.12, keepNeutral: true,
  },
  // Brushed machined gunmetal (barrel, turbine shroud, recoil cradle)
  gunmetal: {
    base: [44, 49, 56], edge: [142, 152, 162],
    metalness: 0.80, roughness: 0.32, texStrength: 0.28, bumpStrength: 0.10, keepNeutral: true,
  },
  // High-polish machined steel (clasps, collars, louvres, muzzle lip)
  steel: {
    base: [96, 104, 114], edge: [204, 212, 222],
    metalness: 0.90, roughness: 0.22, texStrength: 0.20, keepNeutral: true,
  },
  silver: {
    base: [142, 150, 160], edge: [236, 242, 248],
    metalness: 0.94, roughness: 0.18, texStrength: 0.16, keepNeutral: true,
  },
  chrome: {
    base: [186, 194, 204], edge: [250, 252, 255],
    metalness: 0.97, roughness: 0.12, texStrength: 0.10, keepNeutral: true,
  },
  // Deep mechanical recesses, track belts, intake cavities
  dark: {
    base: [10, 12, 16], edge: [38, 43, 50],
    metalness: 0.44, roughness: 0.56, texStrength: 0.20, keepNeutral: true,
  },
  track: {
    base: [18, 20, 24], edge: [64, 70, 78],
    metalness: 0.52, roughness: 0.54, texStrength: 0.30, keepNeutral: true,
  },
  wheel_rim: {
    base: [58, 64, 72], edge: [148, 156, 166],
    metalness: 0.80, roughness: 0.30, texStrength: 0.22, keepNeutral: true,
  },
  bore: {
    base: [4, 5, 8], edge: [16, 18, 22],
    metalness: 0.18, roughness: 0.80, texStrength: 0.05, keepNeutral: true,
  },
  // House-color team paint: pre-divided R/0.98 so Color(0.98,1,1) hits #57a8ff (sim >= 0.999)
  team: {
    base: [89, 168, 255], edge: [89, 168, 255],
    metalness: 0.36, roughness: 0.36, texStrength: 0.16, teamExact: true,
  },
  // Deep multi-coated cyan-teal optical rangefinder lenses (G > B => sim ~ 0.86 << 0.995)
  optics_lens: {
    base: [12, 136, 132], edge: [132, 248, 240],
    metalness: 0.22, roughness: 0.08, texStrength: 0.0, lens: true,
  },
  // Warm white armored headlights
  headlight: {
    base: [242, 234, 202], edge: [255, 252, 236],
    metalness: 0.10, roughness: 0.14, texStrength: 0.0, headlight: true,
  },
  // Deep recessed blue-teal turbine inner core (sim ~ 0.935 << 0.995, never remapped on red armor!)
  turbine_core: {
    base: [8, 136, 172], edge: [30, 198, 224],
    metalness: 0.28, roughness: 0.28, texStrength: 0.0, turbineCore: true,
  },
  // Rich brushed champagne-gold / brass industrial accents (heat shield, collar bands, bolts)
  heat_gold: {
    base: [176, 132, 62], edge: [236, 198, 114],
    metalness: 0.88, roughness: 0.22, texStrength: 0.16, warmMetal: true,
  },
  copper_trim: {
    base: [148, 86, 44], edge: [212, 140, 82],
    metalness: 0.84, roughness: 0.26, texStrength: 0.18, warmMetal: true,
  },
};

// Glass tube emitter materials (banks 0..7 => emitterId 1..8)
for (let bank = 0; bank < 8; bank++) {
  MATS[`tube_${bank}`] = {
    base: [20, 25, 32], edge: [148, 160, 174],
    metalness: 0.15, roughness: 0.10, texStrength: 0.0,
    emitterId: bank + 1,
  };
}

// --- Extended Mesh class carrying UV coordinates ---
class TnkdMesh extends PbrMesh {
  triUV(a, b, c, material, normals, wear, uvs) {
    const fn = unit(cross(sub(b, a), sub(c, a)));
    this.faces.push({
      p: [a, b, c],
      n: normals || [fn, fn, fn],
      w: wear || [0, 0, 0],
      uv: uvs || [[0, 0], [1, 0], [1, 1]],
      material,
    });
  }

  quadUV(a, b, c, d, material, normals, wear, uvs) {
    const w = wear || [0, 0, 0, 0];
    const u = uvs || [[0, 0], [1, 0], [1, 1], [0, 1]];
    if (normals) {
      this.triUV(a, b, c, material, [normals[0], normals[1], normals[2]], [w[0], w[1], w[2]], [u[0], u[1], u[2]]);
      this.triUV(a, c, d, material, [normals[0], normals[2], normals[3]], [w[0], w[2], w[3]], [u[0], u[2], u[3]]);
    } else {
      this.triUV(a, b, c, material, null, [w[0], w[1], w[2]], [u[0], u[1], u[2]]);
      this.triUV(a, c, d, material, null, [w[0], w[2], w[3]], [u[0], u[2], u[3]]);
    }
  }

  box(x0, x1, y0, y1, z0, z1, mat, { wear = 0.28, topMat = null, frontMat = null, sideMat = null } = {}) {
    const p = [
      [x0, y0, z0], [x1, y0, z0], [x1, y1, z0], [x0, y1, z0],
      [x0, y0, z1], [x1, y0, z1], [x1, y1, z1], [x0, y1, z1],
    ];
    const w = [wear, wear, wear, wear];
    this.quad(p[4], p[5], p[6], p[7], topMat || mat, null, w);       // +Z
    this.quad(p[0], p[3], p[2], p[1], mat, null, [0, 0, 0, 0]);       // -Z
    this.quad(p[1], p[2], p[6], p[5], frontMat || mat, null, w);      // +X
    this.quad(p[0], p[4], p[7], p[3], mat, null, w);                  // -X
    this.quad(p[3], p[7], p[6], p[2], sideMat || mat, null, w);       // +Y
    this.quad(p[0], p[1], p[5], p[4], sideMat || mat, null, w);       // -Y
  }

  // Extruded polygon along Y with clean outward bevels
  extrudeY(polyXZ, y0, y1, mat, { sideMat = null, capMat = null, wear = 0.30, bevel = 0 } = {}) {
    const n = polyXZ.length;
    if (bevel > 0 && Math.abs(y1 - y0) > bevel * 2.2) {
      let cx = 0, cz = 0;
      for (const [x, z] of polyXZ) { cx += x; cz += z; }
      cx /= n; cz /= n;
      const inset = polyXZ.map(([x, z]) => {
        const dx = x - cx, dz = z - cz;
        const d = Math.hypot(dx, dz) || 1;
        const sh = Math.min(bevel, d * 0.35);
        return [x - (dx / d) * sh, z - (dz / d) * sh];
      });
      const ya = y0, yb = y0 + bevel, yc = y1 - bevel, yd = y1;
      const rings = [
        inset.map(([x, z]) => [x, ya, z]),
        polyXZ.map(([x, z]) => [x, yb, z]),
        polyXZ.map(([x, z]) => [x, yc, z]),
        inset.map(([x, z]) => [x, yd, z]),
      ];
      for (let r = 0; r < 3; r++) {
        const m = r === 1 ? mat : (sideMat || mat);
        const w0 = r === 0 ? wear * 1.05 : wear * 0.45;
        const w1 = r === 2 ? wear * 1.05 : wear * 0.45;
        for (let i = 0; i < n; i++) {
          const j = (i + 1) % n;
          this.quad(rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], m, null, [w0, w0, w1, w1]);
        }
      }
      const c0 = [cx, ya, cz];
      const c1 = [cx, yd, cz];
      for (let i = 0; i < n; i++) {
        const j = (i + 1) % n;
        this.tri(c0, rings[0][j], rings[0][i], capMat || mat, null, [0.05, wear * 0.5, wear * 0.5]);
        this.tri(c1, rings[3][i], rings[3][j], capMat || mat, null, [0.05, wear * 0.5, wear * 0.5]);
      }
      return;
    }
    const r0 = polyXZ.map(([x, z]) => [x, y0, z]);
    const r1 = polyXZ.map(([x, z]) => [x, y1, z]);
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      this.quad(r0[i], r0[j], r1[j], r1[i], mat, null, [wear, wear, wear, wear]);
    }
    let cx = 0, cz = 0;
    for (const [x, z] of polyXZ) { cx += x; cz += z; }
    cx /= n; cz /= n;
    const c0 = [cx, y0, cz];
    const c1 = [cx, y1, cz];
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      this.tri(c0, r0[j], r0[i], capMat || mat, null, [0.05, wear * 0.4, wear * 0.4]);
      this.tri(c1, r1[i], r1[j], capMat || mat, null, [0.05, wear * 0.4, wear * 0.4]);
    }
  }

  loftX(sections, mat, { capBack = true, capFront = true, wear = 0.28, hardness = 0.94 } = {}) {
    const grid = sections.map(s => s.pts.map(([y, z]) => [s.x, y, z]));
    this.addGrid(grid, mat, {
      closedU: false,
      closedV: true,
      hardness,
      wearFn: (r) => (r === 0 || r === sections.length - 1 ? wear * 1.15 : wear * 0.45),
    });
    if (capBack) {
      const s = sections[0];
      let cy = 0, cz = 0;
      for (const [y, z] of s.pts) { cy += y; cz += z; }
      cy /= s.pts.length; cz /= s.pts.length;
      const ctr = [s.x, cy, cz];
      for (let i = 0; i < s.pts.length; i++) {
        const j = (i + 1) % s.pts.length;
        this.tri(ctr, grid[0][j], grid[0][i], mat, null, [0.05, wear * 0.5, wear * 0.5]);
      }
    }
    if (capFront) {
      const s = sections[sections.length - 1];
      let cy = 0, cz = 0;
      for (const [y, z] of s.pts) { cy += y; cz += z; }
      cy /= s.pts.length; cz /= s.pts.length;
      const ctr = [s.x, cy, cz];
      const last = grid[grid.length - 1];
      for (let i = 0; i < s.pts.length; i++) {
        const j = (i + 1) % s.pts.length;
        this.tri(ctr, last[i], last[j], mat, null, [0.05, wear * 0.5, wear * 0.5]);
      }
    }
  }

  // Thick extruded beveled armor plate defined by 4 outer corners + inward thickness vector
  thickPlate(corners, thicknessVec, faceMat, rimMat, { wear = 0.22, rimWear = 0.50 } = {}) {
    const p = corners;
    const q = corners.map(v => add(v, thicknessVec));
    this.quad(p[0], p[1], p[2], p[3], faceMat, null, [wear, wear, wear, wear]);
    for (let i = 0; i < 4; i++) {
      const j = (i + 1) % 4;
      this.quad(q[i], q[j], p[j], p[i], rimMat, null, [rimWear, rimWear, rimWear, rimWear]);
    }
  }

  latheX(cy, cz, stations, mat, { segs = 28, capStart = false, capEnd = false, hardness = 0.0, wear = 0.22, startMat = null, endMat = null } = {}) {
    const grid = stations.map(([x, r]) => {
      const ring = [];
      for (let i = 0; i < segs; i++) {
        const a = (i / segs) * TAU;
        ring.push([x, cy + r * Math.cos(a), cz + r * Math.sin(a)]);
      }
      return ring;
    });
    this.addGrid(grid, mat, {
      closedU: false,
      closedV: true,
      hardness,
      wearFn: (r) => (r === 0 || r === stations.length - 1 ? wear * 1.1 : wear * 0.35),
    });
    if (capStart) {
      const ctr = [stations[0][0], cy, cz];
      for (let i = 0; i < segs; i++) {
        const j = (i + 1) % segs;
        this.tri(ctr, grid[0][j], grid[0][i], startMat || mat, null, [0.05, wear * 0.4, wear * 0.4]);
      }
    }
    if (capEnd) {
      const last = grid[grid.length - 1];
      const ctr = [stations[stations.length - 1][0], cy, cz];
      for (let i = 0; i < segs; i++) {
        const j = (i + 1) % segs;
        this.tri(ctr, last[i], last[j], endMat || mat, null, [0.05, wear * 0.4, wear * 0.4]);
      }
    }
  }
}

// =========================================================================
// BUILD FULL-BODY HIGH-DETAIL OBSIDIAN-TITANIUM STEALTH TANK DESTROYER
// =========================================================================
export function buildTnkdMesh() {
  const m = new TnkdMesh();

  // -----------------------------------------------------------------------
  // 1. LOWER HULL & HEAVY TRACK ASSEMBLIES (X: -24.2 .. +23.2, Z: 0.4 .. 10.4)
  // -----------------------------------------------------------------------
  const trackOuterXZ = [
    [-22.6, 5.4], [-19.8, 0.8], [18.4, 0.8], [22.2, 5.5],
    [21.0, 9.6], [17.0, 10.4], [-18.6, 10.4], [-23.0, 9.0],
  ];
  const trackInnerXZ = [
    [-21.0, 5.5], [-18.5, 1.9], [17.4, 1.9], [20.4, 5.6],
    [19.4, 8.7], [-17.8, 8.7],
  ];

  for (const side of [-1, 1]) {
    const yIn = side * 9.6;
    const yOut = side * 14.8;
    const y0 = Math.min(yIn, yOut);
    const y1 = Math.max(yIn, yOut);

    // Main track belt
    m.extrudeY(trackOuterXZ, y0, y1, 'track', { sideMat: 'hull_dark', capMat: 'dark', wear: 0.28, bevel: 0.45 });
    // Deep wheel bay recess
    const bayY0 = side > 0 ? 11.4 : -14.95;
    const bayY1 = side > 0 ? 14.95 : -11.4;
    m.extrudeY(trackInnerXZ, bayY0, bayY1, 'dark', { wear: 0.12 });

    // Heavy metallic track grouser cleats
    for (let x = -18.4; x <= 17.2; x += 2.25) {
      m.box(x - 0.55, x + 0.55, y0 + 0.18, y1 - 0.18, 10.22, 10.72, 'steel', { wear: 0.45 });
      m.box(x - 0.55, x + 0.55, y0 + 0.18, y1 - 0.18, 0.62, 1.05, 'gunmetal', { wear: 0.30 });
    }
    for (let k = 0; k < 4; k++) {
      const t = (k + 0.5) / 4;
      const fx = 18.4 + t * 3.8, fz = 1.0 + t * 4.4;
      m.box(fx - 0.48, fx + 0.48, y0 + 0.22, y1 - 0.22, fz - 0.42, fz + 0.42, 'steel', { wear: 0.45 });
      const rx = -19.8 - t * 2.8, rz = 1.0 + t * 4.2;
      m.box(rx - 0.48, rx + 0.48, y0 + 0.22, y1 - 0.22, rz - 0.42, rz + 0.42, 'steel', { wear: 0.45 });
    }

    // 6 heavy armored road wheels + toothed drive sprocket + front idler
    const wheels = [
      { x: -20.5, z: 6.4, r: 2.55, hub: 1.15, mat: 'steel' },
      { x: -15.6, z: 3.55, r: 2.65, hub: 1.05, mat: 'wheel_rim' },
      { x: -9.8,  z: 3.55, r: 2.65, hub: 1.05, mat: 'wheel_rim' },
      { x: -4.0,  z: 3.55, r: 2.65, hub: 1.05, mat: 'wheel_rim' },
      { x: 1.8,   z: 3.55, r: 2.65, hub: 1.05, mat: 'wheel_rim' },
      { x: 7.6,   z: 3.55, r: 2.65, hub: 1.05, mat: 'wheel_rim' },
      { x: 13.4,  z: 3.55, r: 2.65, hub: 1.05, mat: 'wheel_rim' },
      { x: 19.6,  z: 6.4, r: 2.45, hub: 1.05, mat: 'steel' },
    ];
    for (const w of wheels) {
      const wy0 = side > 0 ? 11.8 : -15.1;
      const wy1 = side > 0 ? 15.1 : -11.8;
      m.cylinder([w.x, wy0, w.z], [w.x, wy1, w.z], w.r, w.r, 14, 'rubber', true);
      const wOut = side > 0 ? 15.18 : -15.18;
      const wIn = side > 0 ? 14.3 : -14.3;
      m.cylinder([w.x, wIn, w.z], [w.x, wOut, w.z], w.r * 0.78, w.r * 0.72, 14, w.mat, true);
      const hOut = side > 0 ? 15.34 : -15.34;
      m.cylinder([w.x, wOut, w.z], [w.x, hOut, w.z], w.hub, w.hub * 0.75, 10, 'heat_gold', true);
    }

    // Heavy beveled stealth front & rear armored mudguards / track fenders
    const fenderFront = [
      [14.2, 10.6], [22.2, 10.6], [24.0, 8.2], [23.2, 6.7], [21.3, 9.4], [14.2, 9.4],
    ];
    m.extrudeY(fenderFront, side > 0 ? 9.5 : -15.9, side > 0 ? 15.9 : -9.5, 'hull', {
      sideMat: 'hull_light', wear: 0.48, bevel: 0.38,
    });
    // Fender top reinforcement armor strip
    m.box(16.2, 21.8, side > 0 ? 10.6 : -14.8, side > 0 ? 14.8 : -10.6, 10.55, 11.15, 'hull_dark', { wear: 0.42 });

    const fenderRear = [
      [-24.2, 8.2], [-22.8, 10.6], [-16.2, 10.6], [-16.2, 9.4], [-21.8, 9.4], [-23.4, 7.0],
    ];
    m.extrudeY(fenderRear, side > 0 ? 9.5 : -15.8, side > 0 ? 15.8 : -9.5, 'hull', {
      sideMat: 'hull_light', wear: 0.44, bevel: 0.35,
    });

    // Armored recessed dual front tactical headlight pod + tow shackle
    const hy = side * 12.6;
    m.box(19.6, 22.1, hy - 1.45, hy + 1.45, 10.4, 12.0, 'hull_dark', { wear: 0.45 });
    m.box(21.9, 22.35, hy - 0.98, hy + 0.98, 10.75, 11.65, 'headlight', { wear: 0.0 });
    m.box(21.6, 23.6, side * 7.1 - 0.72, side * 7.1 + 0.72, 6.2, 7.6, 'steel', { wear: 0.55 });
  }

  // Central lower hull tub & sloped lower glacis
  m.loftX([
    { x: -23.4, pts: [[-10.0, 5.2], [10.0, 5.2], [10.6, 9.8], [-10.6, 9.8]] },
    { x: -19.2, pts: [[-10.0, 2.1], [10.0, 2.1], [11.0, 10.6], [-11.0, 10.6]] },
    { x: 18.0,  pts: [[-10.0, 2.1], [10.0, 2.1], [11.0, 10.6], [-11.0, 10.6]] },
    { x: 23.0,  pts: [[-9.6, 5.8],  [9.6, 5.8],  [10.2, 9.5],  [-10.2, 9.5]] },
  ], 'hull_dark', { wear: 0.26, hardness: 0.95 });

  // Heavy front glacis reactive plow ribs + gold tow bolt caps
  for (const ry of [-6.0, -2.0, 2.0, 6.0]) {
    m.box(20.2, 23.4, ry - 0.58, ry + 0.58, 5.4, 8.9, 'gunmetal', { wear: 0.50 });
  }
  m.box(22.4, 23.5, -8.5, 8.5, 8.5, 9.5, 'steel', { wear: 0.52 });

  // -----------------------------------------------------------------------
  // 2. SLEEK PREDATOR WEDGE CASEMATE SUPERSTRUCTURE
  // -----------------------------------------------------------------------
  // Lower-slung, sharper Jagdpanther/stealth wedge geometry with clean geometric facets
  const casemateSections = [
    // Rear engine bulkhead blending cleanly into turbine cowling
    { x: -21.8, pts: [
      [-12.8, 9.8], [12.8, 9.8],
      [11.4, 14.8], [7.4, 18.2], [-7.4, 18.2], [-11.4, 14.8],
    ]},
    // Rear casemate shoulder
    { x: -15.8, pts: [
      [-14.2, 9.8], [14.2, 9.8],
      [13.4, 14.4], [8.8, 19.9], [-8.8, 19.9], [-13.4, 14.4],
    ]},
    // Mid-casemate fighting compartment (wide low-slung stealth profile)
    { x: 2.8, pts: [
      [-14.5, 9.8], [14.5, 9.8],
      [13.6, 14.5], [9.0, 20.4], [-9.0, 20.4], [-13.6, 14.5],
    ]},
    // Front casemate brow framing gun mantlet
    { x: 11.4, pts: [
      [-14.0, 9.8], [14.0, 9.8],
      [12.4, 14.2], [8.2, 19.7], [-8.2, 19.7], [-12.4, 14.2],
    ]},
    // Steeply sloped upper front glacis
    { x: 17.2, pts: [
      [-12.2, 9.8], [12.2, 9.8],
      [11.0, 12.6], [7.2, 14.6], [-7.2, 14.6], [-11.0, 12.6],
    ]},
    // Razor front nose
    { x: 22.8, pts: [
      [-10.2, 8.9], [10.2, 8.9],
      [9.4, 10.3], [6.2, 11.1], [-6.2, 11.1], [-9.4, 10.3],
    ]},
  ];
  m.loftX(casemateSections, 'hull', { wear: 0.42, hardness: 0.96 });

  // Multi-plate raised roof composite carapace with dark recessed armor seams
  m.loftX([
    { x: -14.8, pts: [[-7.2, 19.7], [7.2, 19.7], [6.3, 20.8], [-6.3, 20.8]] },
    { x: 2.2,   pts: [[-7.8, 20.2], [7.8, 20.2], [6.8, 21.3], [-6.8, 21.3]] },
    { x: 9.8,   pts: [[-6.8, 19.6], [6.8, 19.6], [5.8, 20.6], [-5.8, 20.6]] },
  ], 'hull_light', { wear: 0.48, hardness: 0.96 });

  // --- SLEEK FORWARD-SWEPT FALCON-WING FACTION ARMOR PLATES (#57a8ff -> house_remap) ---
  // Low-slung, beveled trapezoidal tactical armor panels with dark recessed dividers & metallic grain!
  for (const side of [-1, 1]) {
    const s = side;
    const liftY = s * 0.64;
    const liftZ = 0.50;
    // Two forward-raked falcon-wing chevron armor plates along the casemate cheek
    const segs = [
      { x0Bot: -13.2, x1Bot: -3.4, x0Top: -11.4, x1Top: -2.0 },
      { x0Bot: -2.2,  x1Bot: 8.6,  x0Top: -0.8,  x1Top: 7.4 },
    ];
    for (const seg of segs) {
      // Lower half (z 15.2..17.6) and subtle chamfered upper half (z 17.6..19.1) for rich 2-tone metallic bevel!
      const b0 = [seg.x0Bot, s * 13.05 + liftY, 15.3 + liftZ];
      const b1 = [seg.x1Bot, s * 13.05 + liftY, 15.3 + liftZ];
      const m1 = [seg.x1Top + 0.35, s * 10.65 + liftY, 18.2 + liftZ];
      const m0 = [seg.x0Top - 0.35, s * 10.65 + liftY, 18.2 + liftZ];
      const t1 = [seg.x1Top, s * 10.05 + liftY * 0.72, 19.0 + liftZ * 0.72];
      const t0 = [seg.x0Top, s * 10.05 + liftY * 0.72, 19.0 + liftZ * 0.72];
      const mainC = s > 0 ? [b0, b1, m1, m0] : [b1, b0, m0, m1];
      const topC  = s > 0 ? [m0, m1, t1, t0] : [m1, m0, t0, t1];
      m.thickPlate(mainC, [0, -liftY * 1.22, -liftZ * 1.22], 'team', 'hull_dark', { wear: 0.12, rimWear: 0.52 });
      m.thickPlate(topC,  [0, -liftY * 0.90, -liftZ * 0.90], 'team', 'steel',     { wear: 0.18, rimWear: 0.58 });

      // Dark titanium rivet clamps along bottom edge of each wing panel
      const midX = (seg.x0Bot + seg.x1Bot) * 0.5;
      m.cylinder(
        [midX, s * 12.8 + liftY * 0.85, 15.6 + liftZ * 0.85],
        [midX, s * 12.8 + liftY * 1.22, 15.6 + liftZ * 1.22],
        0.34, 0.28, 6, 'heat_gold', true,
      );
    }

    // Sleek forward-tapered glacis tactical faction stripe (cleanly seated inside glacis slope)
    const gyIn = s * 3.6, gyOut = s * 7.6;
    const gLo = Math.min(gyIn, gyOut), gHi = Math.max(gyIn, gyOut);
    const glCorners = [
      [15.8 + 0.32, gLo, 15.3 + 0.52],
      [20.4 + 0.32, gLo, 12.4 + 0.52],
      [20.4 + 0.32, gHi, 12.4 + 0.52],
      [15.8 + 0.32, gHi, 15.3 + 0.52],
    ];
    m.thickPlate(glCorners, [-0.52, 0, -0.80], 'team', 'hull_dark', { wear: 0.10, rimWear: 0.45 });

    // Rear angled stabilizing shoulder strake leading toward rear turbine
    const strakeXZ = [[-23.2, 12.2], [-22.6, 15.5], [-15.2, 18.6], [-15.2, 13.8]];
    m.extrudeY(strakeXZ, s > 0 ? 7.2 : -9.8, s > 0 ? 9.8 : -7.2, 'hull_light', {
      sideMat: 'gunmetal', capMat: 'hull_dark', wear: 0.42, bevel: 0.32,
    });
    m.box(-22.0, -16.4, s > 0 ? 9.55 : -10.05, s > 0 ? 10.05 : -9.55, 13.7, 15.1, 'team', { wear: 0.10 });
  }

  // Front glacis center reactive armor block + armored driver periscope visor
  m.box(14.0, 18.4, -3.1, 3.1, 13.8, 15.85, 'hull_light', { wear: 0.48 });
  m.box(18.0, 18.8, -2.35, 2.35, 14.3, 15.25, 'optics_lens', { wear: 0.0 });
  // Twin ERA armored blocks flanking glacis nose
  for (const sy of [-1, 1]) {
    m.box(11.6, 14.8, sy * 9.4 - 1.6, sy * 9.4 + 1.6, 11.2, 13.8, 'hull_dark', { wear: 0.45 });
  }

  // Roof armored commander cupola + periscope blocks + gold lock cap
  m.cylinder([2.8, -3.6, 20.8], [2.8, -3.6, 21.85], 2.85, 2.55, 16, 'hull_dark', true);
  m.cylinder([2.8, -3.6, 21.85], [2.8, -3.6, 22.2], 2.1, 1.95, 14, 'steel', true);
  m.cylinder([2.8, -3.6, 22.2], [2.8, -3.6, 22.42], 0.58, 0.45, 8, 'heat_gold', true);
  // Roof auxiliary thermal sensor dome (front-right)
  m.cylinder([3.8, 4.0, 20.8], [3.8, 4.0, 21.75], 1.75, 1.45, 12, 'hull_dark', true);
  m.cylinder([3.8, 4.0, 21.75], [3.8, 4.0, 22.08], 1.05, 0.85, 10, 'optics_lens', true);

  // Rear engine deck deep recessed cooling louvres (high-contrast dark cavity + bright steel slats)
  m.box(-20.4, -12.6, -6.4, 6.4, 17.8, 19.15, 'dark', { wear: 0.15 });
  for (let gx = -19.6; gx <= -13.2; gx += 1.15) {
    m.box(gx - 0.28, gx + 0.28, -5.9, 5.9, 18.85, 19.52, 'steel', { wear: 0.55 });
  }
  // Armored center spine + twin heat-vent caps on rear deck
  m.box(-20.6, -12.2, -0.82, 0.82, 18.6, 19.75, 'hull_light', { wear: 0.48 });

  // Sleek low-profile swept tactical blade antennas on rear casemate corners
  for (const sy of [-1, 1]) {
    m.cylinder([-13.2, sy * 7.8, 19.6], [-13.2, sy * 7.8, 20.8], 0.60, 0.42, 8, 'gunmetal', true);
    m.cylinder([-13.2, sy * 7.8, 20.8], [-17.4, sy * 8.1, 24.0], 0.22, 0.10, 6, 'steel', true);
  }

  // -----------------------------------------------------------------------
  // 3. ORIGINAL IDEA #2: INTEGRATED ANGLED ARMORED TRACK SKIRTS
  //    + 4 EMBEDDED CONVEX NEON TUBES (bank 0..3) + 3 BOLTED STEEL/BRASS CLASPS
  // -----------------------------------------------------------------------
  const SKIRT_X0 = -18.8;
  const SKIRT_X1 = 15.5;
  const TUBE_X0 = -16.8;
  const TUBE_X1 = 13.4;
  const TUBE_Z = [10.65, 7.25]; // upper (tube 0), lower (tube 1) -> strictly inside y >= 0.62*H!
  const CLAMP_XS = [-12.2, -1.8, 8.6];

  for (let sideIdx = 0; sideIdx < 2; sideIdx++) {
    const s = sideIdx === 0 ? -1 : 1; // -Y for side 0 (bank 0,1), +Y for side 1 (bank 2,3)

    // Sculpted dark-obsidian beveled stealth armored skirt fused directly to hull
    const skirtProfile = [
      { x: SKIRT_X0 - 1.5, yIn: 13.6, yMid: 15.2, yOut: 15.45, zBot: 5.7, zTop: 12.2 },
      { x: SKIRT_X0 + 0.8, yIn: 13.6, yMid: 15.65, yOut: 16.12, zBot: 4.9, zTop: 13.5 },
      { x: SKIRT_X1 - 0.8, yIn: 13.6, yMid: 15.65, yOut: 16.12, zBot: 4.9, zTop: 13.5 },
      { x: SKIRT_X1 + 1.5, yIn: 13.6, yMid: 15.2, yOut: 15.45, zBot: 5.7, zTop: 12.2 },
    ];
    const skirtSections = skirtProfile.map(k => {
      const pts = [
        [s * k.yIn, k.zBot],
        [s * k.yMid, k.zBot],
        [s * k.yOut, k.zBot + 1.0],
        [s * k.yOut, k.zTop - 1.1],
        [s * k.yMid, k.zTop],
        [s * k.yIn, k.zTop],
      ];
      return { x: k.x, pts: s > 0 ? pts : pts.slice().reverse() };
    });
    m.loftX(skirtSections, 'hull_dark', { wear: 0.46, hardness: 0.96 });

    // Top brushed titanium protective brow & bottom armored rail framing the neon tubes
    const yLip0 = s > 0 ? 15.1 : -16.82;
    const yLip1 = s > 0 ? 16.82 : -15.1;
    m.box(SKIRT_X0 + 0.8, SKIRT_X1 - 0.8, yLip0, yLip1, 12.35, 13.38, 'hull_light', { wear: 0.56 });
    m.box(SKIRT_X0 + 0.8, SKIRT_X1 - 0.8, yLip0, yLip1, 4.88, 5.72, 'gunmetal', { wear: 0.48 });

    // Recessed dark ventilation slots along the top armor overhang
    for (let vx = -14.5; vx <= 11.5; vx += 3.2) {
      m.box(vx - 0.85, vx + 0.85, s > 0 ? 15.6 : -16.65, s > 0 ? 16.65 : -15.6, 13.22, 13.55, 'dark', { wear: 0.1 });
    }

    // Center vented separator rib between upper & lower glass tubes
    const yMid0 = s > 0 ? 15.6 : -16.68;
    const yMid1 = s > 0 ? 16.68 : -15.6;
    m.box(TUBE_X0 - 0.6, TUBE_X1 + 0.6, yMid0, yMid1, 8.60, 9.30, 'hull_dark', { wear: 0.40 });

    // Endcap armored sockets with brass pressure caps at both ends of each skirt
    for (const ex of [TUBE_X0 - 0.55, TUBE_X1 + 0.55]) {
      const ey0 = s > 0 ? 15.5 : -17.15;
      const ey1 = s > 0 ? 17.15 : -15.5;
      m.box(ex - 0.78, ex + 0.78, ey0, ey1, 5.72, 12.35, 'gunmetal', { wear: 0.52 });
    }

    // 2 convex glass plasma tubes + 3 sculpted bolted steel & brass clasps per tube
    for (let tube = 0; tube < 2; tube++) {
      const bank = sideIdx * 2 + tube;
      const tz = TUBE_Z[tube];
      const tyCenter = s * 16.40;

      // Deep black reflector channel behind glass tube for max contrast
      const chY0 = s > 0 ? 15.75 : -16.25;
      const chY1 = s > 0 ? 16.25 : -15.75;
      m.box(TUBE_X0, TUBE_X1, chY0, chY1, tz - 1.12, tz + 1.12, 'bore', { wear: 0.0 });

      const stations = [
        [TUBE_X0, 0.25],
        [TUBE_X0 + 0.4, 0.88],
        [TUBE_X0 + 0.9, 1.06],
        [TUBE_X1 - 0.9, 1.06],
        [TUBE_X1 - 0.4, 0.88],
        [TUBE_X1, 0.25],
      ];
      const segs = 24;
      for (let j = 1; j < stations.length; j++) {
        const [x0, r0] = stations[j - 1];
        const [x1, r1] = stations[j];
        const u0 = (x0 - TUBE_X0) / (TUBE_X1 - TUBE_X0);
        const u1 = (x1 - TUBE_X0) / (TUBE_X1 - TUBE_X0);
        for (let k = 0; k < segs; k++) {
          const a0 = (k / segs) * TAU;
          const a1 = ((k + 1) / segs) * TAU;
          const v0 = k / segs;
          const v1 = (k + 1) / segs;
          const pt = (x, r, a) => [x, tyCenter + s * r * Math.cos(a), tz + r * Math.sin(a)];
          const nm = (a) => [0, s * Math.cos(a), Math.sin(a)];
          const p00 = pt(x0, r0, a0), p10 = pt(x1, r1, a0);
          const p11 = pt(x1, r1, a1), p01 = pt(x0, r0, a1);
          const n0 = nm(a0), n1 = nm(a1);
          if (s > 0) {
            m.quadUV(p00, p10, p11, p01, `tube_${bank}`, [n0, n0, n1, n1], [0, 0, 0, 0], [[u0, v0], [u1, v0], [u1, v1], [u0, v1]]);
          } else {
            m.quadUV(p00, p01, p11, p10, `tube_${bank}`, [n0, n1, n1, n0], [0, 0, 0, 0], [[u0, v0], [u0, v1], [u1, v1], [u1, v0]]);
          }
        }
      }

      // 3 sculpted steel & champagne-gold bolted pipe clasps
      for (const cx of CLAMP_XS) {
        const halfW = 0.90;
        const rIn = 1.07;
        const rOut = 1.42;
        const arcSteps = 16;
        const aStart = -1.78, aEnd = 1.78;
        for (let i = 0; i < arcSteps; i++) {
          const a0 = aStart + (i / arcSteps) * (aEnd - aStart);
          const a1 = aStart + ((i + 1) / arcSteps) * (aEnd - aStart);
          const pOut = (dx, a) => [cx + dx, tyCenter + s * rOut * Math.cos(a), tz + rOut * Math.sin(a)];
          const pIn  = (dx, a) => [cx + dx, tyCenter + s * rIn  * Math.cos(a), tz + rIn  * Math.sin(a)];
          const n0 = [0, s * Math.cos(a0), Math.sin(a0)];
          const n1 = [0, s * Math.cos(a1), Math.sin(a1)];
          if (s > 0) {
            m.quad(pOut(-halfW, a0), pOut(halfW, a0), pOut(halfW, a1), pOut(-halfW, a1), 'steel', [n0, n0, n1, n1], [0.55, 0.55, 0.55, 0.55]);
          } else {
            m.quad(pOut(-halfW, a0), pOut(-halfW, a1), pOut(halfW, a1), pOut(halfW, a0), 'steel', [n0, n1, n1, n0], [0.55, 0.55, 0.55, 0.55]);
          }
          for (const dx of [-halfW, halfW]) {
            m.quad(pIn(dx, a0), pOut(dx, a0), pOut(dx, a1), pIn(dx, a1), 'hull_dark', null, [0.35, 0.45, 0.45, 0.35]);
          }
        }
        // Upper & lower bolted mounting tabs + gold hex bolts
        for (const signZ of [-1, 1]) {
          const fz = tz + signZ * 1.40;
          const by0 = s > 0 ? 15.85 : -16.72;
          const by1 = s > 0 ? 16.72 : -15.85;
          m.box(cx - 1.05, cx + 1.05, by0, by1, fz - 0.30, fz + 0.30, 'gunmetal', { wear: 0.45 });
          const boltY0 = s > 0 ? 16.60 : -16.94;
          const boltY1 = s > 0 ? 16.94 : -16.60;
          m.cylinder([cx, boltY0, fz], [cx, boltY1, fz], 0.28, 0.23, 6, 'heat_gold', true);
        }
      }
    }
  }

  // -----------------------------------------------------------------------
  // 4. ORIGINAL IDEA #1: FIXED HEAVY RAILGUN CANNON + SCULPTED MANTLET
  //    + 4 TIGHTLY-HUGGING COUNTER-SPIRALING PLASMA TUBES (bank 4..7)
  //    + 3 MACHINED LOCKING COLLARS
  // -----------------------------------------------------------------------
  const MX = MUZZLE[0]; // 34.630576
  const MY = MUZZLE[1]; // -0.340399
  const MZ = MUZZLE[2]; // 19.580945

  // Heavy faceted obsidian-gunmetal armored casemate gun mantlet
  m.loftX([
    { x: 4.5,  pts: [[-6.8, 15.0], [6.2, 15.0], [6.6, 19.5], [4.6, 22.8], [-5.2, 22.8], [-7.2, 19.5]] },
    { x: 10.6, pts: [[-5.6, 15.6], [5.0, 15.6], [5.4, 19.5], [3.6, 22.3], [-4.2, 22.3], [-6.0, 19.5]] },
    { x: 14.6, pts: [[-4.3, 16.4], [3.7, 16.4], [4.0, 19.5], [2.6, 21.8], [-3.2, 21.8], [-4.6, 19.5]] },
  ], 'hull_dark', { wear: 0.50, hardness: 0.94 });

  // Heavy machined breech recoil collar + twin hydraulic recoil buffers
  m.latheX(MY, MZ, [
    [13.4, 4.35], [14.1, 4.78], [15.4, 4.78], [16.1, 4.10],
  ], 'gunmetal', { segs: 24, hardness: 0.35, wear: 0.50 });
  m.latheX(MY, MZ, [
    [14.5, 4.80], [14.95, 4.80],
  ], 'heat_gold', { segs: 24, hardness: 0.25, wear: 0.45 });
  for (const sy of [-1, 1]) {
    m.cylinder([7.0, MY + sy * 4.5, MZ - 1.3], [15.8, MY + sy * 4.1, MZ - 1.3], 1.12, 0.95, 12, 'gunmetal', true);
    m.cylinder([15.2, MY + sy * 4.1, MZ - 1.3], [17.8, MY + sy * 4.0, MZ - 1.3], 0.62, 0.60, 10, 'silver', true);
  }

  const barrelRadius = lx => {
    if (lx < -21.0) return 3.30;
    if (lx < -14.5) return 3.30 - 0.85 * ((lx + 21.0) / 6.5);
    return 2.45;
  };

  // Multi-tiered dark-gunmetal precision railgun barrel
  m.latheX(MY, MZ, [
    [MX - 28.5, 3.60],
    [MX - 21.2, 3.30],
    [MX - 14.5, 2.48],
    [MX - 1.6,  2.40],
    [MX - 0.9,  2.66],
    [MX + 0.56, 2.66],
    [MX + 0.72, 2.38],
  ], 'gunmetal', { segs: 28, hardness: 0.15, wear: 0.34, capEnd: false });

  // Top & bottom stealth railgun dorsal/ventral stabilizer rails
  for (const signZ of [-1, 1]) {
    m.box(MX - 25.5, MX - 2.4, MY - 0.92, MY + 0.92,
      MZ + signZ * 2.26 - 0.42, MZ + signZ * 2.26 + 0.42, 'hull_dark', { wear: 0.52 });
  }

  // Dual-baffle slotted muzzle brake + gleaming steel lip + deep black bore
  for (const sy of [-1, 1]) {
    m.box(MX - 1.35, MX + 0.48, MY + sy * 2.45 - 0.45, MY + sy * 2.45 + 0.45, MZ - 1.25, MZ + 1.25, 'steel', { wear: 0.58 });
    m.box(MX - 0.95, MX - 0.12, MY + sy * 2.86 - 0.16, MY + sy * 2.86 + 0.16, MZ - 0.78, MZ + 0.78, 'bore', { wear: 0.0 });
  }
  {
    const segs = 24;
    const lipX = MX + 0.72;
    const ctr = [MX - 1.3, MY, MZ];
    for (let i = 0; i < segs; i++) {
      const a0 = (i / segs) * TAU;
      const a1 = ((i + 1) / segs) * TAU;
      const pOut0 = [lipX, MY + 2.38 * Math.cos(a0), MZ + 2.38 * Math.sin(a0)];
      const pOut1 = [lipX, MY + 2.38 * Math.cos(a1), MZ + 2.38 * Math.sin(a1)];
      const pIn0  = [lipX, MY + 1.55 * Math.cos(a0), MZ + 1.55 * Math.sin(a0)];
      const pIn1  = [lipX, MY + 1.55 * Math.cos(a1), MZ + 1.55 * Math.sin(a1)];
      const pDeep0 = [MX - 1.1, MY + 1.48 * Math.cos(a0), MZ + 1.48 * Math.sin(a0)];
      const pDeep1 = [MX - 1.1, MY + 1.48 * Math.cos(a1), MZ + 1.48 * Math.sin(a1)];
      m.quad(pOut0, pOut1, pIn1, pIn0, 'silver', null, [0.55, 0.55, 0.55, 0.55]);
      m.quad(pIn0, pIn1, pDeep1, pDeep0, 'bore', null, [0, 0, 0, 0]);
      m.tri(ctr, pDeep0, pDeep1, 'bore', null, [0, 0, 0]);
    }
  }

  // 4 tightly-hugging counter-spiraling quartz plasma feed tubes (bank 4..7)
  const COLLAR_LX = [-25.5, -14.2, -2.6];
  for (let feed = 0; feed < 4; feed++) {
    const bank = 4 + feed;
    const parity = feed % 2;
    const winding = parity === 0 ? 1 : -1;
    const steps = 76;
    const kSegs = 14;

    const sampleRing = (t) => {
      const lx = -26.2 + 24.4 * t;
      const twist = 6.95 * t;
      const ang = (feed >> 1) * Math.PI + (parity === 0 ? 0.35 : 1.98) + winding * twist;
      const collarGap = Math.min(...COLLAR_LX.map(c => Math.abs(c - lx)));
      const lift = clamp((collarGap - 0.55) / 1.1, 0, 1);
      const relief = 0.52 * winding * Math.cos(2 * twist - 1.63) * lift;
      const rCenter = barrelRadius(lx) + 0.60 + 0.24 * lift + relief;
      const tubeR = (t < 0.04 || t > 0.96) ? 0.72 : 0.54;
      const ring = [];
      for (let k = 0; k < kSegs; k++) {
        const th = (k / kSegs) * TAU;
        const rad = rCenter + tubeR * Math.cos(th);
        const cir = tubeR * Math.sin(th);
        const wy = MY + rad * Math.cos(ang) - cir * Math.sin(ang);
        const wz = MZ + rad * Math.sin(ang) + cir * Math.cos(ang);
        const ny = Math.cos(th) * Math.cos(ang) - Math.sin(th) * Math.sin(ang);
        const nz = Math.cos(th) * Math.sin(ang) + Math.sin(th) * Math.cos(ang);
        ring.push({ p: [MX + lx, wy, wz], n: [0, ny, nz], v: k / kSegs });
      }
      return { ring, plug: t < 0.04 || t > 0.96, u: t };
    };

    const rings = [];
    for (let s = 0; s <= steps; s++) rings.push(sampleRing(s / steps));
    for (let s = 0; s < steps; s++) {
      const rA = rings[s], rB = rings[s + 1];
      const matName = (rA.plug || rB.plug) ? 'steel' : `tube_${bank}`;
      for (let k = 0; k < kSegs; k++) {
        const kn = (k + 1) % kSegs;
        const a0 = rA.ring[k], a1 = rA.ring[kn];
        const b0 = rB.ring[k], b1 = rB.ring[kn];
        const v1 = k === kSegs - 1 ? 1.0 : a1.v;
        m.quadUV(
          a0.p, b0.p, b1.p, a1.p,
          matName,
          [a0.n, b0.n, b1.n, a1.n],
          matName === 'steel' ? [0.48, 0.48, 0.48, 0.48] : [0, 0, 0, 0],
          [[rA.u, a0.v], [rB.u, b0.v], [rB.u, v1], [rA.u, v1]],
        );
      }
    }
  }

  // 3 machined brushed-steel + champagne-gold locking collars clamping the 4 cannon feeds
  for (const lx of COLLAR_LX) {
    const cx = MX + lx;
    const r = barrelRadius(lx) + 1.46;
    m.latheX(MY, MZ, [
      [cx - 0.84, r - 0.62],
      [cx - 0.56, r],
      [cx - 0.24, r],
      [cx - 0.20, r - 0.14],
      [cx + 0.20, r - 0.14],
      [cx + 0.24, r],
      [cx + 0.56, r],
      [cx + 0.84, r - 0.62],
    ], 'steel', { segs: 28, hardness: 0.35, wear: 0.55 });
    m.latheX(MY, MZ, [
      [cx - 0.22, r - 0.02],
      [cx + 0.22, r - 0.02],
    ], 'heat_gold', { segs: 28, hardness: 0.20, wear: 0.45 });
  }

  // -----------------------------------------------------------------------
  // 5. ORIGINAL IDEA #3: LOW-PROFILE ARMORED TWIN-LENS RANGEFINDER OPTICS
  //    Anchored around (-8.0, 0.0, 20.5) on rear-upper fixed casemate
  // -----------------------------------------------------------------------
  const OX = -8.0, OZ = 20.4;
  // Sleek sloped armored base plinth fused smoothly onto roof carapace
  m.loftX([
    { x: OX - 3.6, pts: [[-5.4, OZ - 0.6], [5.4, OZ - 0.6], [4.2, OZ + 2.2], [-4.2, OZ + 2.2]] },
    { x: OX + 3.0, pts: [[-5.0, OZ - 0.5], [5.0, OZ - 0.5], [3.9, OZ + 2.2], [-3.9, OZ + 2.2]] },
  ], 'hull_dark', { wear: 0.44, hardness: 0.95 });

  // Horizontal optical crossbar + armored central elevation turret + brass trunnion rings
  m.cylinder([OX - 0.2, -7.0, OZ + 2.7], [OX - 0.2, 7.0, OZ + 2.7], 1.32, 1.32, 16, 'gunmetal', true);
  m.box(OX - 2.1, OX + 1.8, -3.2, 3.2, OZ + 1.7, OZ + 4.15, 'hull_light', { wear: 0.48 });
  m.box(OX - 1.5, OX + 1.2, -2.4, 2.4, OZ + 4.12, OZ + 4.48, 'steel', { wear: 0.52 });
  for (const sy of [-1, 1]) {
    m.cylinder([OX - 0.2, sy * 3.1, OZ + 2.7], [OX - 0.2, sy * 4.05, OZ + 2.7], 1.58, 1.58, 16, 'heat_gold', true);
  }

  // Twin beveled stealth armored optical pods with visored hoods & cyan-teal coated lenses
  for (const sy of [-1, 1]) {
    const py = sy * 6.35;
    const pz = OZ + 2.75;
    m.loftX([
      { x: OX - 3.6, pts: [[py - 1.48, pz - 1.38], [py + 1.48, pz - 1.38], [py + 1.62, pz + 1.32], [py - 1.62, pz + 1.32]] },
      { x: OX + 2.2, pts: [[py - 1.72, pz - 1.52], [py + 1.72, pz - 1.52], [py + 1.88, pz + 1.58], [py - 1.88, pz + 1.58]] },
      { x: OX + 3.3, pts: [[py - 1.62, pz - 1.32], [py + 1.62, pz - 1.32], [py + 1.78, pz + 1.72], [py - 1.78, pz + 1.72]] },
    ], 'hull_dark', { wear: 0.48, hardness: 0.92, capFront: false });

    // Top sun-visor brow hood + steel lens bezel ring + gold accent rim
    m.box(OX + 1.7, OX + 4.15, py - 1.80, py + 1.80, pz + 1.28, pz + 1.84, 'steel', { wear: 0.58 });
    m.latheX(py, pz, [
      [OX + 2.5, 1.56], [OX + 3.45, 1.62], [OX + 3.56, 1.24], [OX + 3.05, 1.18],
    ], 'silver', { segs: 20, hardness: 0.25, wear: 0.50 });
    m.latheX(py, pz, [
      [OX + 2.95, 1.63], [OX + 3.22, 1.63],
    ], 'heat_gold', { segs: 20, hardness: 0.25, wear: 0.40 });

    // Deep multi-coated cyan-teal convex optical lens dome
    m.latheX(py, pz, [
      [OX + 3.12, 1.24],
      [OX + 3.32, 0.92],
      [OX + 3.44, 0.45],
      [OX + 3.48, 0.02],
    ], 'optics_lens', { segs: 20, hardness: 0.0, wear: 0.0, capEnd: true, endMat: 'optics_lens' });
  }

  // -----------------------------------------------------------------------
  // 6. ORIGINAL IDEA #4: INTEGRATED REAR ARMORED TURBINE EXHAUST COWLING
  //    Center (-20.0, 0.0, 13.5); exact rear open cap at CAP_X = -26.37,
  //    CAP_Z = 13.5, RING_RADIUS = 5.35, outer lip 6.85 (matches tnkd_exoframe.gd!)
  // -----------------------------------------------------------------------
  const TX = -20.0, TZ = 13.5;
  const CAP_X = -26.37;

  // Armored engine cowling smoothly fairing rear casemate into turbine barrel
  m.loftX([
    { x: -24.4, pts: [[-7.2, 8.8], [7.2, 8.8], [7.2, 17.5], [4.6, 19.3], [-4.6, 19.3], [-7.2, 17.5]] },
    { x: -19.2, pts: [[-9.6, 8.4], [9.6, 8.4], [9.6, 17.6], [6.2, 19.6], [-6.2, 19.6], [-9.6, 17.6]] },
  ], 'hull_dark', { wear: 0.42, hardness: 0.90 });

  // Outer stepped gunmetal-titanium turbine barrel & bright steel rear open lip (r = 5.35..6.85)
  m.latheX(0, TZ, [
    [TX + 2.5,     7.18],
    [TX - 1.5,     7.05],
    [TX - 2.55,    6.72],
    [TX - 4.45,    6.72],
    [CAP_X + 1.0,  6.88],
    [CAP_X + 0.14, 6.85],
  ], 'gunmetal', { segs: 32, hardness: 0.25, wear: 0.45 });

  // Machined brushed steel rear lip rim matching tnkd_rotor.png's gunmetal-steel ring
  m.latheX(0, TZ, [
    [CAP_X + 0.14, 6.85],
    [CAP_X,        6.55],
    [CAP_X,        5.42],
    [CAP_X + 0.35, 5.28],
  ], 'steel', { segs: 32, hardness: 0.22, wear: 0.48 });

  // Deep dark inner exhaust bell wall
  m.latheX(0, TZ, [
    [CAP_X + 0.35, 5.28],
    [CAP_X + 2.85, 5.20],
  ], 'dark', { segs: 32, hardness: 0.15, wear: 0.1 });

  // Segmented brushed champagne-gold & copper heat-shield collar
  m.latheX(0, TZ, [
    [TX - 4.35, 6.86],
    [TX - 4.05, 7.18],
    [TX - 2.80, 7.18],
    [TX - 2.50, 6.86],
  ], 'heat_gold', { segs: 32, hardness: 0.25, wear: 0.50 });

  // 8 radial steel structural ribs & locking bolts around the rear nozzle lip
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * TAU + Math.PI / 8;
    const ny = Math.cos(a), nz = Math.sin(a);
    const ty = -nz, tz = ny;
    const w = 0.55;
    const r0 = 6.72, r1 = 7.26;
    const x0 = CAP_X + 0.35, x1 = TX - 1.2;
    const pt = (x, r, o) => [x, r * ny + o * ty, TZ + r * nz + o * tz];
    m.quad(pt(x0, r1, -w), pt(x1, r1, -w), pt(x1, r1, w), pt(x0, r1, w), 'steel', null, [0.55, 0.55, 0.55, 0.55]);
    m.quad(pt(x0, r0, -w), pt(x0, r1, -w), pt(x0, r1, w), pt(x0, r0, w), 'silver', null, [0.55, 0.55, 0.55, 0.55]);
  }

  // Static recessed inner turbine cavity (dark blue-teal core + 8 dark-gunmetal swept blades + steel hub)
  // Matches tnkd_rotor.png's high-contrast brushed metallic aesthetic seamlessly!
  {
    const backX = CAP_X + 2.70;
    const segs = 24;
    const ctr = [backX, 0, TZ];
    for (let i = 0; i < segs; i++) {
      const a0 = (i / segs) * TAU;
      const a1 = ((i + 1) / segs) * TAU;
      const p0 = [backX, 5.22 * Math.cos(a0), TZ + 5.22 * Math.sin(a0)];
      const p1 = [backX, 5.22 * Math.cos(a1), TZ + 5.22 * Math.sin(a1)];
      m.tri(ctr, p1, p0, 'turbine_core', null, [0.15, 0.0, 0.0]);
    }
    for (let b = 0; b < 8; b++) {
      const baseA = (b / 8) * TAU;
      const rSteps = 4;
      for (let s = 0; s < rSteps; s++) {
        const t0 = s / rSteps, t1 = (s + 1) / rSteps;
        const r0 = 1.45 + t0 * 3.65, r1 = 1.45 + t1 * 3.65;
        const a0 = baseA + t0 * 0.55, a1 = baseA + t1 * 0.55;
        const w0 = 0.44, w1 = 0.54;
        const p00 = [CAP_X + 1.30 + t0 * 0.5, r0 * Math.cos(a0 - w0 / r0), TZ + r0 * Math.sin(a0 - w0 / r0)];
        const p01 = [CAP_X + 1.85 + t0 * 0.5, r0 * Math.cos(a0 + w0 / r0), TZ + r0 * Math.sin(a0 + w0 / r0)];
        const p11 = [CAP_X + 1.85 + t1 * 0.5, r1 * Math.cos(a1 + w1 / r1), TZ + r1 * Math.sin(a1 + w1 / r1)];
        const p10 = [CAP_X + 1.30 + t1 * 0.5, r1 * Math.cos(a1 - w1 / r1), TZ + r1 * Math.sin(a1 - w1 / r1)];
        m.quad(p00, p10, p11, p01, 'gunmetal', null, [0.65, 0.65, 0.20, 0.20]);
      }
    }
    m.latheX(0, TZ, [
      [CAP_X + 0.85, 0.22],
      [CAP_X + 1.05, 1.15],
      [CAP_X + 1.55, 1.55],
      [CAP_X + 2.55, 1.60],
    ], 'steel', { segs: 16, hardness: 0.1, wear: 0.50, capStart: true, startMat: 'chrome' });
  }

  return m;
}

// =========================================================================
// TNKD-PROJECTION GGX PBR + GLASS TUBE + SHADOW + SSAO RASTERIZER
// =========================================================================
function projectTnkd(p, c, s, outScale) {
  const qx = -p[0] * s + p[1] * c;
  const qy = p[0] * c + p[1] * s;
  const qz = p[2];
  return {
    x: (40 + qx) * outScale,
    y: (38 + qy * 0.5 - qz * CE) * outScale,
    d: qy * CE + qz * 0.5,
  };
}

function renderTnkdFacing(mesh, index, { ssaa = 2 } = {}) {
  const az = Math.PI / 4 - (index * Math.PI) / 16;
  const cs = Math.cos(az);
  const sn = Math.sin(az);

  const rw = TILE_W * ssaa;
  const rh = TILE_H * ssaa;
  const outScale = SCALE * ssaa;

  const rgba = new Uint8Array(rw * rh * 4);
  const depth = new Float32Array(rw * rh).fill(-Infinity);
  const emittersHi = new Uint8Array(rw * rh);
  const filamentHi = new Uint8Array(rw * rh);

  const edge2 = (a, b, x, y) => (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x);
  const rot = v => [-v[0] * sn + v[1] * cs, v[0] * cs + v[1] * sn, v[2]];

  const viewDir = [0, CE, 0.5];
  // Dramatic high-contrast studio key + cool sky bounce + sharp metallic rim
  const keyDir = unit([-0.58, 0.54, 1.28]);
  const keyRight = unit(cross(keyDir, [0, 0, 1]));
  const keyUp = cross(keyDir, keyRight);
  const halfKey = unit(add(keyDir, viewDir));

  const rimDir = unit([0.78, -0.38, 0.72]);
  const halfRim = unit(add(rimDir, viewDir));
  const fillDir = unit([0.42, 0.80, 0.45]);

  // --- Pass 1: 640x640 Shadow Map ---
  const smSize = 640;
  const smHalf = smSize * 0.5;
  const smScale = 7.2;
  const shadow = new Float32Array(smSize * smSize).fill(-Infinity);
  const lightPoint = p => {
    const q = rot(p);
    return {
      x: smHalf + (q[0] * keyRight[0] + q[1] * keyRight[1] + q[2] * keyRight[2]) * smScale,
      y: smHalf + (q[0] * keyUp[0] + q[1] * keyUp[1] + q[2] * keyUp[2]) * smScale,
      d: q[0] * keyDir[0] + q[1] * keyDir[1] + q[2] * keyDir[2],
    };
  };

  for (let fi = 0; fi < mesh.faces.length; fi++) {
    const f = mesh.faces[fi];
    let a = lightPoint(f.p[0]), b = lightPoint(f.p[1]), c = lightPoint(f.p[2]);
    let area = edge2(a, b, c.x, c.y);
    if (area < 0) { const t = b; b = c; c = t; area = -area; }
    if (area < 0.002) continue;
    const invA = 1 / area;
    const y0 = Math.max(0, Math.floor(Math.min(a.y, b.y, c.y)));
    const y1 = Math.min(smSize, Math.ceil(Math.max(a.y, b.y, c.y)));
    const x0 = Math.max(0, Math.floor(Math.min(a.x, b.x, c.x)));
    const x1 = Math.min(smSize, Math.ceil(Math.max(a.x, b.x, c.x)));
    for (let y = y0; y < y1; y++) {
      const py = y + 0.5;
      for (let x = x0; x < x1; x++) {
        const px = x + 0.5;
        const A = edge2(b, c, px, py) * invA;
        if (A < 0) continue;
        const B = edge2(c, a, px, py) * invA;
        if (B < 0) continue;
        const C = 1 - A - B;
        if (C < 0) continue;
        const d = A * a.d + B * b.d + C * c.d;
        const idx = y * smSize + x;
        if (d > shadow[idx]) shadow[idx] = d;
      }
    }
  }

  // --- Pass 2: Cook-Torrance GGX PBR + Glass Tubes ---
  for (let fi = 0; fi < mesh.faces.length; fi++) {
    const f = mesh.faces[fi];
    const mat = MATS[f.material];
    if (!mat) throw new Error('Unknown material: ' + f.material);
    const uv = f.uv || [[0, 0], [1, 0], [1, 1]];

    let a = { ...projectTnkd(f.p[0], cs, sn, outScale), p: f.p[0], n: rot(f.n[0]), w: f.w[0], uv: uv[0] };
    let b = { ...projectTnkd(f.p[1], cs, sn, outScale), p: f.p[1], n: rot(f.n[1]), w: f.w[1], uv: uv[1] };
    let c = { ...projectTnkd(f.p[2], cs, sn, outScale), p: f.p[2], n: rot(f.n[2]), w: f.w[2], uv: uv[2] };

    let area = edge2(a, b, c.x, c.y);
    if (area < 0) { const t = b; b = c; c = t; area = -area; }
    if (area < 0.002) continue;
    const invA = 1 / area;

    const y0 = Math.max(0, Math.floor(Math.min(a.y, b.y, c.y)));
    const y1 = Math.min(rh, Math.ceil(Math.max(a.y, b.y, c.y)));
    const x0 = Math.max(0, Math.floor(Math.min(a.x, b.x, c.x)));
    const x1 = Math.min(rw, Math.ceil(Math.max(a.x, b.x, c.x)));

    const emitterId = mat.emitterId || 0;

    for (let y = y0; y < y1; y++) {
      const py = y + 0.5;
      for (let x = x0; x < x1; x++) {
        const px = x + 0.5;
        const A = edge2(b, c, px, py) * invA;
        if (A < 0) continue;
        const B = edge2(c, a, px, py) * invA;
        if (B < 0) continue;
        const C = 1 - A - B;
        if (C < 0) continue;

        const d = A * a.d + B * b.d + C * c.d;
        const idx = y * rw + x;
        if (d <= depth[idx]) continue;
        depth[idx] = d;
        emittersHi[idx] = emitterId;

        const wpx = A * a.p[0] + B * b.p[0] + C * c.p[0];
        const wpy = A * a.p[1] + B * b.p[1] + C * c.p[1];
        const wpz = A * a.p[2] + B * b.p[2] + C * c.p[2];
        const wp = [wpx, wpy, wpz];

        let nx = A * a.n[0] + B * b.n[0] + C * c.n[0];
        let ny = A * a.n[1] + B * b.n[1] + C * c.n[1];
        let nz = A * a.n[2] + B * b.n[2] + C * c.n[2];
        const nl = Math.hypot(nx, ny, nz) || 1;
        nx /= nl; ny /= nl; nz /= nl;

        let NdotV = nx * viewDir[0] + ny * viewDir[1] + nz * viewDir[2];
        if (NdotV < 0) {
          nx = -nx; ny = -ny; nz = -nz;
          NdotV = -NdotV;
        }
        NdotV = Math.max(0.05, NdotV);

        const k = idx * 4;

        // --- Quartz Glass Neon Tube Shader ---
        if (emitterId > 0) {
          const u = A * a.uv[0] + B * b.uv[0] + C * c.uv[0];
          const v = A * a.uv[1] + B * b.uv[1] + C * c.uv[1];
          const NdotH = Math.max(0, nx * halfKey[0] + ny * halfKey[1] + nz * halfKey[2]);
          const spec = Math.pow(NdotH, 28);
          const coreView = Math.pow(clamp(NdotV, 0, 1), 1.65);
          const seamDist = Math.abs(((u * 9) % 1) - 0.5);
          const seal = Math.max(0, 1 - seamDist / 0.075);
          const winding = Math.pow(0.5 + 0.5 * Math.cos(TAU * (u * 15 - v)), 5);
          const glass = (18 * (0.42 + 0.58 * coreView) + 135 * spec + 28 * winding) * (1 - 0.72 * seal) + 46 * seal * coreView;
          rgba[k]     = clamp(Math.round(glass * 0.94), 0, 255);
          rgba[k + 1] = clamp(Math.round(glass * 1.00 + 3), 0, 255);
          rgba[k + 2] = clamp(Math.round(glass * 1.06 + 8), 0, 255);
          rgba[k + 3] = 255;
          const hot = clamp((0.66 * Math.pow(NdotV, 2.2) + 0.54 * spec + 0.25 * winding) * (1 - 0.75 * seal), 0, 1);
          filamentHi[idx] = Math.round(hot * 255);
          continue;
        }
        filamentHi[idx] = 0;

        const wear = clamp(A * a.w + B * b.w + C * c.w, 0, 1);

        // 3x3 PCF soft shadow lookup (stronger depth contrast for crisp mechanical grounding)
        const q = rot(wp);
        const sx = smHalf + (q[0] * keyRight[0] + q[1] * keyRight[1] + q[2] * keyRight[2]) * smScale;
        const sy = smHalf + (q[0] * keyUp[0] + q[1] * keyUp[1] + q[2] * keyUp[2]) * smScale;
        const sd = q[0] * keyDir[0] + q[1] * keyDir[1] + q[2] * keyDir[2];
        let lit = 1.0;
        const ix = Math.floor(sx), iy = Math.floor(sy);
        if (ix >= 1 && ix < smSize - 1 && iy >= 1 && iy < smSize - 1) {
          let vis = 0;
          for (let dy = -1; dy <= 1; dy++) {
            for (let dx = -1; dx <= 1; dx++) {
              if (sd + 0.50 >= shadow[(iy + dy) * smSize + (ix + dx)]) vis++;
            }
          }
          lit = 0.18 + 0.82 * (vis / 9);
        }

        const texVal = mat.texStrength > 0 ? armorTexSample(wp, [nx, ny, nz]) : 0.55;
        const grain = 1.0 + (texVal - 0.55) * mat.texStrength;
        // Subtle procedural surface micro-bump breaks up flat specular blowouts on large armor facets
        if (mat.bumpStrength) {
          const b1 = armorTexSample([wpx + 0.65, wpy, wpz], [nx, ny, nz]) - texVal;
          const b2 = armorTexSample([wpx, wpy + 0.65, wpz + 0.65], [nx, ny, nz]) - texVal;
          nx += b1 * mat.bumpStrength * 2.2;
          ny += b2 * mat.bumpStrength * 2.2;
          const bl = Math.hypot(nx, ny, nz) || 1;
          nx /= bl; ny /= bl; nz /= bl;
        }
        const groundAo = smoothstep(0.0, 4.6, wpz) * 0.42 + 0.58;

        const NdotL = Math.max(0, nx * keyDir[0] + ny * keyDir[1] + nz * keyDir[2]);
        const NdotH = Math.max(0, nx * halfKey[0] + ny * halfKey[1] + nz * halfKey[2]);
        const NdotR = Math.max(0, nx * rimDir[0] + ny * rimDir[1] + nz * rimDir[2]);
        const NdotHR = Math.max(0, nx * halfRim[0] + ny * halfRim[1] + nz * halfRim[2]);
        const NdotF = Math.max(0, nx * fillDir[0] + ny * fillDir[1] + nz * fillDir[2]);

        const rough = clamp(mat.roughness - wear * 0.08, 0.08, 0.92);
        const alphaR = rough * rough;
        const a2 = alphaR * alphaR;

        const dDen = NdotH * NdotH * (a2 - 1) + 1;
        const D = a2 / (Math.PI * dDen * dDen + 1e-6);
        const F0s = 0.04 + 0.88 * mat.metalness;
        const fresnel = F0s + (1 - F0s) * Math.pow(1 - NdotV, 5);
        const specCap = mat.bumpStrength ? 1.05 : 2.4;
        const specKey = Math.min(specCap, D * fresnel * 0.38 * lit * (NdotL > 0 ? 1 : 0));

        const dDenR = NdotHR * NdotHR * (a2 - 1) + 1;
        const DR = a2 / (Math.PI * dDenR * dDenR + 1e-6);
        const specRim = Math.min(0.95, DR * fresnel * 0.24 * (0.45 + 0.55 * NdotR));

        const hemi = 0.5 + 0.5 * nz;
        const rimFres = Math.pow(1 - NdotV, 3.2) * (0.28 + 0.72 * hemi);

        const alb = [
          clamp((mat.base[0] * (1 - wear * 0.55) + mat.edge[0] * wear * 0.55) * grain / 255, 0, 1),
          clamp((mat.base[1] * (1 - wear * 0.55) + mat.edge[1] * wear * 0.55) * grain / 255, 0, 1),
          clamp((mat.base[2] * (1 - wear * 0.55) + mat.edge[2] * wear * 0.55) * grain / 255, 0, 1),
        ];

        let r, g, bCol;

        if (mat.teamExact) {
          // Pure #57a8ff / (0.98,1,1) hue preservation with rich military painted-steel tonal contrast
          // and brushed battle-wear grain (avoids flat bright sticker look on red/gold/green armor!)
          const rawShade = (groundAo * (0.20 + 0.18 * hemi + 0.48 * NdotL * lit + 0.10 * NdotF)
            + specKey * 0.22 + rimFres * 0.10 + wear * 0.09) * (0.76 + 0.44 * texVal);
          const shade = clamp(rawShade, 0.22, 0.78);
          const scaleTeam = shade * 255;
          r = (89 / 255) * scaleTeam;
          g = (168 / 255) * scaleTeam;
          bCol = scaleTeam;
        } else if (mat.lens) {
          // Deep multi-coated dark-cyan optical rangefinder glass with vivid turquoise reflection
          const glint = Math.pow(NdotH, 42) * 1.55 + Math.pow(NdotHR, 22) * 0.55;
          const rimGlow = Math.pow(1 - NdotV, 2.0) * 0.42;
          r = (0.03 + 0.08 * NdotL + 0.52 * glint) * 255;
          g = (0.26 + 0.34 * NdotV + 0.28 * rimGlow + 0.68 * glint) * 255;
          bCol = (0.24 + 0.32 * NdotV + 0.26 * rimGlow + 0.64 * glint) * 255;
        } else if (mat.headlight) {
          const glow = 0.80 + 0.20 * NdotV + 0.35 * specKey;
          r = clamp(alb[0] * glow, 0, 1) * 255;
          g = clamp(alb[1] * glow, 0, 1) * 255;
          bCol = clamp(alb[2] * glow, 0, 1) * 255;
        } else if (mat.turbineCore) {
          // Self-luminous subtle deep cyan-blue turbine core ring (matches tnkd_rotor.png, sim < 0.94 so safe on red armor)
          const rad = Math.hypot(wpy, wpz - 13.5);
          const ringGlow = smoothstep(1.4, 3.6, rad) * (1.0 - smoothstep(4.2, 5.2, rad));
          const glow = 0.25 + 0.95 * ringGlow;
          r = clamp(alb[0] * glow, 0, 1) * 255;
          g = clamp(alb[1] * glow, 0, 1) * 255;
          bCol = clamp(alb[2] * glow, 0, 1) * 255;
        } else {
          // Rich high-contrast dark obsidian-titanium PBR response (matches Rift Hunter / Night Owl!)
          const diffScale = (1 - mat.metalness * 0.64);
          const ambR = 0.14 + 0.18 * hemi;
          const ambG = 0.15 + 0.19 * hemi;
          const ambB = 0.17 + 0.21 * hemi;

          const keyR = NdotL * lit * 1.15;
          const keyG = NdotL * lit * 1.13;
          const keyB = NdotL * lit * 1.10;

          const fillAmt = NdotF * 0.20;
          const envSpec = mat.metalness * (0.14 + 0.34 * hemi + 0.26 * rimFres);

          const specTint = mix3([1, 1, 1], alb, mat.metalness * 0.62);
          let rr = alb[0] * groundAo * (diffScale * (ambR + keyR + fillAmt) + envSpec)
            + specTint[0] * (specKey * 1.05 + specRim * 0.76)
            + rimFres * 0.11;
          let gg = alb[1] * groundAo * (diffScale * (ambG + keyG + fillAmt) + envSpec)
            + specTint[1] * (specKey * 1.03 + specRim * 0.80)
            + rimFres * 0.12;
          let bb = alb[2] * groundAo * (diffScale * (ambB + keyB + fillAmt) + envSpec)
            + specTint[2] * (specKey * 1.01 + specRim * 0.86)
            + rimFres * 0.14;

          // Subtle worn bevel edge highlight
          const edgeBoost = wear * (0.04 + 0.08 * lit);
          rr += edgeBoost; gg += edgeBoost; bb += edgeBoost;

          const tone = v => v <= 0 ? 0 : (v * (2.51 * v + 0.03)) / (v * (2.43 * v + 0.59) + 0.14);
          r = clamp(tone(rr * 1.08), 0, 1) * 255;
          g = clamp(tone(gg * 1.08), 0, 1) * 255;
          bCol = clamp(tone(bb * 1.08), 0, 1) * 255;

          if (mat.keepNeutral) {
            const avg = (r + g + bCol) / 3;
            r = avg + (r - avg) * 0.58;
            g = avg + (g - avg) * 0.58;
            bCol = avg + (bCol - avg) * 0.58;
          }
        }

        rgba[k]     = clamp(Math.round(r), 0, 255);
        rgba[k + 1] = clamp(Math.round(g), 0, 255);
        rgba[k + 2] = clamp(Math.round(bCol), 0, 255);
        rgba[k + 3] = 255;
      }
    }
  }

  // --- Pass 3: Screen-space Cavity AO (12-tap ring on opaque non-emitter metal) ---
  const aoOffsets = [
    [-2, 0], [2, 0], [0, -2], [0, 2],
    [-2, -2], [2, -2], [-2, 2], [2, 2],
    [-4, 0], [4, 0], [0, -4], [0, 4],
  ];
  const aoStride = ssaa;
  for (let y = 4 * aoStride; y < rh - 4 * aoStride; y++) {
    for (let x = 4 * aoStride; x < rw - 4 * aoStride; x++) {
      const idx = y * rw + x;
      const d0 = depth[idx];
      if (d0 === -Infinity || emittersHi[idx] > 0) continue;
      let occ = 0;
      for (let t = 0; t < aoOffsets.length; t++) {
        const nd = depth[(y + aoOffsets[t][1] * aoStride) * rw + (x + aoOffsets[t][0] * aoStride)];
        if (nd > d0 + 0.42 && nd < d0 + 14.0) occ++;
      }
      if (occ > 0) {
        const mult = 1.0 - (occ / aoOffsets.length) * 0.42;
        const k = idx * 4;
        rgba[k]     = Math.round(rgba[k] * mult);
        rgba[k + 1] = Math.round(rgba[k + 1] * mult);
        rgba[k + 2] = Math.round(rgba[k + 2] * mult);
      }
    }
  }

  // --- Pass 4: Downsample SSAA -> 640x448 tile + emitters/filament ---
  const tileRgba = new Uint8Array(TILE_W * TILE_H * 4);
  const emitters = new Uint8Array(TILE_W * TILE_H);
  const filament = new Uint8Array(TILE_W * TILE_H);

  if (ssaa === 1) {
    tileRgba.set(rgba);
    emitters.set(emittersHi);
    filament.set(filamentHi);
  } else {
    const ss2 = ssaa * ssaa;
    for (let y = 0; y < TILE_H; y++) {
      for (let x = 0; x < TILE_W; x++) {
        let rr = 0, gg = 0, bb = 0, aa = 0;
        let emitWin = 0, filSum = 0, emitCnt = 0;
        for (let dy = 0; dy < ssaa; dy++) {
          for (let dx = 0; dx < ssaa; dx++) {
            const si = (y * ssaa + dy) * rw + (x * ssaa + dx);
            const sk = si * 4;
            const a = rgba[sk + 3];
            if (a > 0) {
              rr += rgba[sk];
              gg += rgba[sk + 1];
              bb += rgba[sk + 2];
              aa += a;
            }
            const e = emittersHi[si];
            if (e > 0) {
              emitWin = e;
              filSum += filamentHi[si];
              emitCnt++;
            }
          }
        }
        const di = y * TILE_W + x;
        const dk = di * 4;
        if (aa > 0) {
          const cov = aa / 255;
          tileRgba[dk]     = Math.round(rr / cov);
          tileRgba[dk + 1] = Math.round(gg / cov);
          tileRgba[dk + 2] = Math.round(bb / cov);
          tileRgba[dk + 3] = Math.round(aa / ss2);
        }
        if (emitCnt >= Math.ceil(ss2 * 0.5)) {
          emitters[di] = emitWin;
          filament[di] = Math.round(filSum / emitCnt);
        }
      }
    }
  }

  return { tileRgba, emitters, filament };
}

// --- Multi-radius Gaussian blur for volumetric neon glow & sharp filament banks ---
function blurField(field, sigma) {
  const radius = Math.ceil(sigma * 3);
  const weights = new Float32Array(radius * 2 + 1);
  let total = 0;
  for (let i = -radius; i <= radius; i++) {
    const w = Math.exp(-(i * i) / (2 * sigma * sigma));
    weights[i + radius] = w;
    total += w;
  }
  for (let i = 0; i < weights.length; i++) weights[i] /= total;

  const tmp = new Float32Array(field.length);
  const out = new Float32Array(field.length);
  for (let y = 0; y < GLOW_H; y++) {
    const row = y * GLOW_W;
    for (let x = 0; x < GLOW_W; x++) {
      let s = 0;
      const i0 = Math.max(-radius, -x);
      const i1 = Math.min(radius, GLOW_W - 1 - x);
      for (let i = i0; i <= i1; i++) s += field[row + x + i] * weights[i + radius];
      tmp[row + x] = s;
    }
  }
  for (let y = 0; y < GLOW_H; y++) {
    for (let x = 0; x < GLOW_W; x++) {
      let s = 0;
      const i0 = Math.max(-radius, -y);
      const i1 = Math.min(radius, GLOW_H - 1 - y);
      for (let i = i0; i <= i1; i++) s += tmp[(y + i) * GLOW_W + x] * weights[i + radius];
      out[y * GLOW_W + x] = s;
    }
  }
  return out;
}

function writeGlowBanks(glowAtlas, index, emitters, filament) {
  const glassCoverage = new Float32Array(GLOW_W * GLOW_H);
  const invS2 = 1 / (SHRINK * SHRINK);
  for (let y = 0; y < TILE_H; y++) {
    const gy = (y / SHRINK) | 0;
    for (let x = 0; x < TILE_W; x++) {
      if (emitters[y * TILE_W + x] > 0) {
        glassCoverage[gy * GLOW_W + ((x / SHRINK) | 0)] += invS2;
      }
    }
  }

  for (let bank = 0; bank < 8; bank++) {
    const field = new Float32Array(GLOW_W * GLOW_H);
    const hot = new Float32Array(GLOW_W * GLOW_H);
    const targetId = bank + 1;
    for (let y = 0; y < TILE_H; y++) {
      const gy = (y / SHRINK) | 0;
      for (let x = 0; x < TILE_W; x++) {
        const si = y * TILE_W + x;
        if (emitters[si] !== targetId) continue;
        const di = gy * GLOW_W + ((x / SHRINK) | 0);
        field[di] += invS2;
        hot[di] += filament[si] * (invS2 / 255);
      }
    }
    const inner = blurField(field, 1.8);
    const outer = blurField(field, 5.2);
    const halo = blurField(field, 9.2);

    const tileRow = ((index / 8) | 0) + 4 * bank;
    const tileCol = index % 8;
    const filOffset = 8 * 4 * GLOW_H * GLOW_ATLAS_W * 4;

    for (let y = 0; y < GLOW_H; y++) {
      for (let x = 0; x < GLOW_W; x++) {
        const i = y * GLOW_W + x;
        const soft = (1 - Math.exp(-1.18 * inner[i] - 1.05 * outer[i] - 0.80 * halo[i]))
          * (1 - glassCoverage[i] + field[i]);
        const alpha = soft + (1 - soft) * 0.96 * field[i];
        const dest = ((tileRow * GLOW_H + y) * GLOW_ATLAS_W + tileCol * GLOW_W + x) * 4;
        glowAtlas[dest]     = 255;
        glowAtlas[dest + 1] = 255;
        glowAtlas[dest + 2] = 255;
        glowAtlas[dest + 3] = clamp(Math.round(alpha * 255), 0, 255);

        const hd = dest + filOffset;
        glowAtlas[hd]     = 255;
        glowAtlas[hd + 1] = 255;
        glowAtlas[hd + 2] = 255;
        glowAtlas[hd + 3] = clamp(Math.round(hot[i] * 255), 0, 255);
      }
    }
  }
}

// Bilinear alpha lookup inside a glow tile (matches Godot's linear texture sampling!)
function sampleGlowAlpha(glowAtlas, tileRow, tileCol, gx, gy, offsetBytes) {
  const x0 = clamp(Math.floor(gx), 0, GLOW_W - 1);
  const y0 = clamp(Math.floor(gy), 0, GLOW_H - 1);
  const x1 = Math.min(GLOW_W - 1, x0 + 1);
  const y1 = Math.min(GLOW_H - 1, y0 + 1);
  const fx = clamp(gx - x0, 0, 1);
  const fy = clamp(gy - y0, 0, 1);
  const baseY = tileRow * GLOW_H;
  const baseX = tileCol * GLOW_W;
  const a00 = glowAtlas[((baseY + y0) * GLOW_ATLAS_W + baseX + x0) * 4 + 3 + offsetBytes];
  const a10 = glowAtlas[((baseY + y0) * GLOW_ATLAS_W + baseX + x1) * 4 + 3 + offsetBytes];
  const a01 = glowAtlas[((baseY + y1) * GLOW_ATLAS_W + baseX + x0) * 4 + 3 + offsetBytes];
  const a11 = glowAtlas[((baseY + y1) * GLOW_ATLAS_W + baseX + x1) * 4 + 3 + offsetBytes];
  const top = a00 + (a10 - a00) * fx;
  const bot = a01 + (a11 - a01) * fx;
  return (top + (bot - top) * fy) / 255;
}

function compositePreviewTile(tileRgba, glowAtlas, index) {
  const out = new Uint8Array(TILE_W * TILE_H * 4);
  for (let y = 0; y < TILE_H; y++) {
    const t = y / TILE_H;
    const bg = Math.round(22 + 12 * (1 - t));
    for (let x = 0; x < TILE_W; x++) {
      const k = (y * TILE_W + x) * 4;
      out[k] = bg; out[k + 1] = bg + 4; out[k + 2] = bg + 9; out[k + 3] = 255;
      const a = tileRgba[k + 3] / 255;
      if (a > 0) {
        out[k]     = Math.round(out[k]     * (1 - a) + tileRgba[k]     * 0.98 * a);
        out[k + 1] = Math.round(out[k + 1] * (1 - a) + tileRgba[k + 1] * a);
        out[k + 2] = Math.round(out[k + 2] * (1 - a) + tileRgba[k + 2] * a);
      }
    }
  }
  const RED = [255, 34, 68];
  const BLUE = [24, 123, 255];
  const filOffset = 8 * 4 * GLOW_H * GLOW_ATLAS_W * 4;
  const tileCol = index % 8;

  for (let bank = 0; bank < 8; bank++) {
    const lamp = bank % 4;
    const cannon = bank >= 4;
    const isRed = cannon ? (lamp % 2 === 0) : (lamp === 0 || lamp === 3);
    const col = isRed ? RED : BLUE;
    const core = [
      Math.round(col[0] + (255 - col[0]) * 0.78),
      Math.round(col[1] + (255 - col[1]) * 0.78),
      Math.round(col[2] + (255 - col[2]) * 0.78),
    ];
    const tileRow = ((index / 8) | 0) + 4 * bank;
    for (let y = 0; y < TILE_H; y++) {
      const gy = (y + 0.5) / SHRINK - 0.5;
      for (let x = 0; x < TILE_W; x++) {
        const gx = (x + 0.5) / SHRINK - 0.5;
        const ga = sampleGlowAlpha(glowAtlas, tileRow, tileCol, gx, gy, 0) * 0.92;
        const fa = sampleGlowAlpha(glowAtlas, tileRow, tileCol, gx, gy, filOffset) * 0.92;
        const k = (y * TILE_W + x) * 4;
        if (ga > 0.002) {
          out[k]     = clamp(Math.round(out[k]     * (1 - ga) + col[0] * ga), 0, 255);
          out[k + 1] = clamp(Math.round(out[k + 1] * (1 - ga) + col[1] * ga), 0, 255);
          out[k + 2] = clamp(Math.round(out[k + 2] * (1 - ga) + col[2] * ga), 0, 255);
        }
        if (fa > 0.002) {
          out[k]     = clamp(Math.round(out[k]     * (1 - fa) + core[0] * fa), 0, 255);
          out[k + 1] = clamp(Math.round(out[k + 1] * (1 - fa) + core[1] * fa), 0, 255);
          out[k + 2] = clamp(Math.round(out[k + 2] * (1 - fa) + core[2] * fa), 0, 255);
        }
      }
    }
  }
  return out;
}

// =========================================================================
// MAIN CLI ENTRY
// =========================================================================
const args = process.argv.slice(2);
const isPreview = args.includes('--preview');
const mesh = buildTnkdMesh();
console.log(`[tnkd_pbr] Built TNKD PBR mesh: ${mesh.faces.length} triangles`);

if (isPreview) {
  const previewFacings = [0, 12, 22, 28];
  const glowAtlas = new Uint8Array(GLOW_ATLAS_W * GLOW_ATLAS_H * 4);
  const gridW = TILE_W * 2;
  const gridH = TILE_H * 2;
  const gridRgba = new Uint8Array(gridW * gridH * 4);

  const t0 = Date.now();
  for (let i = 0; i < previewFacings.length; i++) {
    const f = previewFacings[i];
    const { tileRgba, emitters, filament } = renderTnkdFacing(mesh, f, { ssaa: 2 });
    writeGlowBanks(glowAtlas, f, emitters, filament);
    const comp = compositePreviewTile(tileRgba, glowAtlas, f);

    let minX = TILE_W, maxX = 0, minY = TILE_H, maxY = 0;
    for (let y = 0; y < TILE_H; y++) {
      for (let x = 0; x < TILE_W; x++) {
        if (tileRgba[(y * TILE_W + x) * 4 + 3] > 20) {
          if (x < minX) minX = x; if (x > maxX) maxX = x;
          if (y < minY) minY = y; if (y > maxY) maxY = y;
        }
      }
    }
    console.log(`  facing ${String(f).padStart(2)} bbox: x=[${minX}..${maxX}]/${TILE_W} y=[${minY}..${maxY}]/${TILE_H}`);

    const ox = (i % 2) * TILE_W;
    const oy = ((i / 2) | 0) * TILE_H;
    for (let y = 0; y < TILE_H; y++) {
      const srcRow = y * TILE_W * 4;
      const dstRow = ((oy + y) * gridW + ox) * 4;
      gridRgba.set(comp.subarray(srcRow, srcRow + TILE_W * 4), dstRow);
    }
  }
  const outIdx = args.indexOf('--out');
  const outPath = (outIdx >= 0 && args[outIdx + 1]) ? args[outIdx + 1] : 'C:/Users/admin/.gemini/antigravity/brain/0cecb4bb-e317-4954-8841-f9c390d4c975/scratch/tnkd_pbr_preview.png';
  fs.writeFileSync(outPath, encodePng(gridW, gridH, gridRgba));
  console.log(`[tnkd_pbr] Preview written to ${outPath} in ${((Date.now() - t0) / 1000).toFixed(2)}s`);
} else {
  const t0 = Date.now();
  const atlas = new Uint8Array(ATLAS_W * ATLAS_H * 4);
  const glowAtlas = new Uint8Array(GLOW_ATLAS_W * GLOW_ATLAS_H * 4);

  for (let f = 0; f < 32; f++) {
    const { tileRgba, emitters, filament } = renderTnkdFacing(mesh, f, { ssaa: 2 });
    const tileRow = (f / 8) | 0;
    const tileCol = f % 8;
    for (let y = 0; y < TILE_H; y++) {
      const src = y * TILE_W * 4;
      const dst = ((tileRow * TILE_H + y) * ATLAS_W + tileCol * TILE_W) * 4;
      atlas.set(tileRgba.subarray(src, src + TILE_W * 4), dst);
    }
    writeGlowBanks(glowAtlas, f, emitters, filament);

    if (f === 12 || f === 28) {
      const counts = new Int32Array(9);
      for (let i = 0; i < emitters.length; i++) counts[emitters[i]]++;
      console.log(`  facing ${f} emitters [b0..b7]:`, Array.from(counts.slice(1)).join(', '));
    }
  }

  const neonPath = new URL('assets/cosmetics/skins/tnkd_neon_hd.png', PROJECT);
  const glowPath = new URL('assets/cosmetics/skins/tnkd_glow.png', PROJECT);
  const casePath = new URL('assets/cosmetics/skins/tnkd_casemate.png', PROJECT);

  const neonPng = encodePng(ATLAS_W, ATLAS_H, atlas);
  const glowPng = encodePng(GLOW_ATLAS_W, GLOW_ATLAS_H, glowAtlas);
  const caseW = (ART.facings * (ART.frameW + 2) + 2) * 2;
  const caseH = (ART.frameH + 4) * 2;
  const casePng = encodePng(caseW, caseH, new Uint8Array(caseW * caseH * 4));

  fs.writeFileSync(neonPath, neonPng);
  fs.writeFileSync(glowPath, glowPng);
  fs.writeFileSync(casePath, casePng);

  console.log(`[tnkd_pbr] Baked 32 facings (2x SSAA) in ${((Date.now() - t0) / 1000).toFixed(2)}s`);
  console.log(`  tnkd_neon_hd.png:  ${(neonPng.length / 1024).toFixed(1)} KB (${ATLAS_W}x${ATLAS_H})`);
  console.log(`  tnkd_glow.png:     ${(glowPng.length / 1024).toFixed(1)} KB (${GLOW_ATLAS_W}x${GLOW_ATLAS_H})`);
  console.log(`  tnkd_casemate.png: ${(casePng.length / 1024).toFixed(1)} KB (${caseW}x${caseH})`);
}
