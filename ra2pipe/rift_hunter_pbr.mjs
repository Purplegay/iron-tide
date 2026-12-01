// High-detail procedural hard-surface 3D model + GGX PBR offline baker for
// Terror Drone "Rift Hunter" (缝隙猎蛛), sculpted to match concept art:
// docs/concepts/progression-expansion-2/terror-drone-rift-hunter-large-v1.png
// Coordinates: X forward, Y left, Z up (ground Z = 0).

import fs from 'node:fs';
import { createHash } from 'node:crypto';
import { encodePng } from './art_lib.mjs';
import { decodePng } from './shp_detail_lib.mjs';

const materialBytes = fs.readFileSync(new URL('materials/hero-tank-armor.png', import.meta.url));
const materialTex = decodePng(materialBytes);

export const hash = b => createHash('sha256').update(b).digest('hex');
export const MATERIAL_SHA256 = hash(materialBytes);

// --- Vector math helpers ---
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const cross = (a, b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
const len = a => Math.hypot(a[0], a[1], a[2]);
const unit = a => {
  const d = len(a);
  return d > 1e-8 ? [a[0] / d, a[1] / d, a[2] / d] : [0, 0, 1];
};
const mix3 = (a, b, t) => [
  a[0] + (b[0] - a[0]) * t,
  a[1] + (b[1] - a[1]) * t,
  a[2] + (b[2] - a[2]) * t,
];
const clamp = (x, lo, hi) => (x < lo ? lo : x > hi ? hi : x);
const smoothstep = (e0, e1, x) => {
  const t = clamp((x - e0) / (e1 - e0), 0, 1);
  return t * t * (3 - 2 * t);
};
const wrap01 = x => x - Math.floor(x);

// Subtle triplanar sample of hero-tank-armor.png luminance for weathered metal grain
function armorTexSample(p, n) {
  const ax = Math.abs(n[0]), ay = Math.abs(n[1]), az = Math.abs(n[2]);
  const axes = az >= ax && az >= ay ? [0, 1] : ay >= ax ? [0, 2] : [1, 2];
  const u = (0.51 + 0.48 * wrap01((p[axes[0]] + 31) / 46)) * (materialTex.width - 2);
  const v = wrap01((p[axes[1]] + 29) / 42) * (materialTex.height - 2);
  const ix = u | 0, iy = v | 0, fx = u - ix, fy = v - iy;
  const w = materialTex.width;
  const rgba = materialTex.rgba;
  let lum = 0;
  for (let dy = 0; dy < 2; dy++) {
    for (let dx = 0; dx < 2; dx++) {
      const k = ((iy + dy) * w + (ix + dx)) * 4;
      const wt = (dx ? fx : 1 - fx) * (dy ? fy : 1 - fy);
      lum += ((rgba[k] * 0.22 + rgba[k + 1] * 0.7 + rgba[k + 2] * 0.08) / 255) * wt;
    }
  }
  return lum;
}

// --- PBR Material Table ---
// Calibrated to night_hunter.gdshader & mechanical_glow.gdshaderinc:
// - 'team' & 'team_dark': G == B <= 43, R <= 200 -> team_mask=1.0, lamp=0.0
// - neutral metals/obsidian: B >= R -> team_mask=0.0, lamp=0.0
// - 'lamp' & 'lamp_core': R >= 246, G in [72..86], B in [20..30] -> warm=1.0 (vivid crimson!)
export const PBR_MATERIALS = {
  armor: {
    // Rich dark charcoal-obsidian stealth armor with crisp silver-steel edge wear
    base: [33, 36, 42],
    edge: [112, 120, 130],
    metalness: 0.42,
    roughness: 0.48,
    texStrength: 0.24,
  },
  armor_hi: {
    // Upper central carapace slabs (slightly lifted gunmetal-charcoal for tier separation)
    base: [42, 46, 53],
    edge: [130, 138, 148],
    metalness: 0.48,
    roughness: 0.44,
    texStrength: 0.22,
  },
  dark: {
    // Deep mechanical sub-frame, panel seams, visor bay recess
    base: [16, 18, 23],
    edge: [52, 58, 66],
    metalness: 0.45,
    roughness: 0.56,
    texStrength: 0.16,
  },
  gunmetal: {
    // Machined mechanical joints, pistons, undercarriage, armor bevels
    base: [66, 72, 80],
    edge: [148, 156, 166],
    metalness: 0.76,
    roughness: 0.36,
    texStrength: 0.22,
  },
  steel: {
    // Forged steel blade legs & rotary knee drums
    base: [122, 130, 140],
    edge: [204, 212, 220],
    metalness: 0.86,
    roughness: 0.28,
    texStrength: 0.22,
  },
  silver: {
    // Bright brushed silver-steel blade feet, saw disk, knee outer rim
    base: [168, 176, 185],
    edge: [236, 242, 248],
    metalness: 0.91,
    roughness: 0.22,
    texStrength: 0.18,
  },
  chrome: {
    // Honed blade crest, hydraulic piston rods, saw tooth tips
    base: [206, 214, 222],
    edge: [248, 251, 255],
    metalness: 0.96,
    roughness: 0.15,
    texStrength: 0.10,
  },
  team: {
    // Deep crimson scythe knee armor plates (remaps cleanly to house_color!)
    base: [168, 29, 29],
    edge: [200, 41, 41],
    metalness: 0.28,
    roughness: 0.44,
    texStrength: 0.24,
    isTeam: true,
  },
  team_dark: {
    // Recessed crimson bevels & lower overlapping trim
    base: [108, 18, 18],
    edge: [162, 30, 30],
    metalness: 0.32,
    roughness: 0.50,
    texStrength: 0.18,
    isTeam: true,
  },
  lamp: {
    base: [248, 72, 22],
    emissive: true,
  },
  lamp_core: {
    base: [255, 86, 30],
    emissive: true,
  },
};

// --- High-Precision PBR Mesh Builder ---
export class PbrMesh {
  constructor() {
    this.faces = []; // { p:[a,b,c], n:[na,nb,nc], w:[wa,wb,wc], material }
    this.parts = [];
  }

  tri(a, b, c, material, normals = null, wear = [0, 0, 0]) {
    const fn = cross(sub(b, a), sub(c, a));
    const d = len(fn);
    if (d < 1e-7) return;
    const fnu = [fn[0] / d, fn[1] / d, fn[2] / d];
    const n = normals || [fnu, fnu, fnu];
    this.faces.push({ p: [a, b, c], n, w: wear, material });
  }

  quad(a, b, c, d, material, normals = null, wear = [0, 0, 0, 0]) {
    if (normals) {
      this.tri(a, b, c, material, [normals[0], normals[1], normals[2]], [wear[0], wear[1], wear[2]]);
      this.tri(a, c, d, material, [normals[0], normals[2], normals[3]], [wear[0], wear[2], wear[3]]);
    } else {
      this.tri(a, b, c, material, null, [wear[0], wear[1], wear[2]]);
      this.tri(a, c, d, material, null, [wear[0], wear[2], wear[3]]);
    }
  }

  poly(points, material, wearVal = 0) {
    for (let i = 1; i < points.length - 1; i++) {
      this.tri(points[0], points[i], points[i + 1], material, null, [wearVal, wearVal, wearVal]);
    }
  }

  addGrid(grid, material, { closedU = false, closedV = false, wearFn = null, flip = false, hardness = 0.0 } = {}) {
    const R = grid.length;
    const C = grid[0].length;
    const normals = Array.from({ length: R }, () => Array.from({ length: C }, () => [0, 0, 0]));
    const accum = (r0, c0, r1, c1, r2, c2) => {
      const a = grid[r0][c0], b = grid[r1][c1], c = grid[r2][c2];
      const n = cross(sub(b, a), sub(c, a));
      if (flip) { n[0] = -n[0]; n[1] = -n[1]; n[2] = -n[2]; }
      for (const [r, col] of [[r0, c0], [r1, c1], [r2, c2]]) {
        normals[r][col][0] += n[0];
        normals[r][col][1] += n[1];
        normals[r][col][2] += n[2];
      }
    };
    const rMax = closedU ? R : R - 1;
    const cMax = closedV ? C : C - 1;
    for (let r = 0; r < rMax; r++) {
      const rn = (r + 1) % R;
      for (let c = 0; c < cMax; c++) {
        const cn = (c + 1) % C;
        accum(r, c, rn, c, rn, cn);
        accum(r, c, rn, cn, r, cn);
      }
    }
    for (let r = 0; r < R; r++) {
      for (let c = 0; c < C; c++) {
        normals[r][c] = unit(normals[r][c]);
      }
    }
    const emitTri = (p0, p1, p2, n0, n1, n2, w0, w1, w2) => {
      if (hardness >= 0.99) {
        this.tri(p0, p1, p2, material, null, [w0, w1, w2]);
      } else if (hardness > 0.01) {
        const fn = unit(cross(sub(p1, p0), sub(p2, p0)));
        this.tri(
          p0, p1, p2, material,
          [unit(mix3(n0, fn, hardness)), unit(mix3(n1, fn, hardness)), unit(mix3(n2, fn, hardness))],
          [w0, w1, w2],
        );
      } else {
        this.tri(p0, p1, p2, material, [n0, n1, n2], [w0, w1, w2]);
      }
    };
    for (let r = 0; r < rMax; r++) {
      const rn = (r + 1) % R;
      for (let c = 0; c < cMax; c++) {
        const cn = (c + 1) % C;
        const w00 = wearFn ? wearFn(r, c) : 0;
        const w10 = wearFn ? wearFn(rn, c) : 0;
        const w11 = wearFn ? wearFn(rn, cn) : 0;
        const w01 = wearFn ? wearFn(r, cn) : 0;
        if (!flip) {
          emitTri(grid[r][c], grid[rn][c], grid[rn][cn], normals[r][c], normals[rn][c], normals[rn][cn], w00, w10, w11);
          emitTri(grid[r][c], grid[rn][cn], grid[r][cn], normals[r][c], normals[rn][cn], normals[r][cn], w00, w11, w01);
        } else {
          emitTri(grid[r][c], grid[r][cn], grid[rn][cn], normals[r][c], normals[r][cn], normals[rn][cn], w00, w01, w11);
          emitTri(grid[r][c], grid[rn][cn], grid[rn][c], normals[r][c], normals[rn][cn], normals[rn][c], w00, w11, w10);
        }
      }
    }
  }

  cylinder(a, b, rA, rB, material, segs = 18, capA = true, capB = true, bevelFrac = 0.0) {
    const axis = unit(sub(b, a));
    const ref = Math.abs(axis[2]) > 0.9 ? [0, 1, 0] : [0, 0, 1];
    const u = unit(cross(axis, ref));
    const v = cross(axis, u);
    const makeRing = (pos, rad) => Array.from({ length: segs }, (_, i) => {
      const ang = (i * Math.PI * 2) / segs;
      const ca = Math.cos(ang), sa = Math.sin(ang);
      return [
        pos[0] + rad * (u[0] * ca + v[0] * sa),
        pos[1] + rad * (u[1] * ca + v[1] * sa),
        pos[2] + rad * (u[2] * ca + v[2] * sa),
      ];
    });
    const nRing = Array.from({ length: segs }, (_, i) => {
      const ang = (i * Math.PI * 2) / segs;
      const ca = Math.cos(ang), sa = Math.sin(ang);
      return unit([u[0] * ca + v[0] * sa, u[1] * ca + v[1] * sa, u[2] * ca + v[2] * sa]);
    });

    if (bevelFrac > 0) {
      const aIn = mix3(a, b, bevelFrac);
      const bIn = mix3(b, a, bevelFrac);
      const R0 = makeRing(a, rA * 0.82), R1 = makeRing(aIn, rA), R2 = makeRing(bIn, rB), R3 = makeRing(b, rB * 0.82);
      const emitBand = (P, Q, wP, wQ) => {
        for (let i = 0; i < segs; i++) {
          const j = (i + 1) % segs;
          this.quad(P[i], P[j], Q[j], Q[i], material, [nRing[i], nRing[j], nRing[j], nRing[i]], [wP, wP, wQ, wQ]);
        }
      };
      emitBand(R0, R1, 0.55, 0.82);
      emitBand(R1, R2, 0.25, 0.25);
      emitBand(R2, R3, 0.82, 0.55);
      if (capA) this.poly([...R0].reverse(), material, 0.22);
      if (capB) this.poly(R3, material, 0.22);
    } else {
      const A = makeRing(a, rA), B = makeRing(b, rB);
      for (let i = 0; i < segs; i++) {
        const j = (i + 1) % segs;
        this.quad(A[i], A[j], B[j], B[i], material, [nRing[i], nRing[j], nRing[j], nRing[i]], [0.22, 0.22, 0.22, 0.22]);
      }
      if (capA) this.poly([...A].reverse(), material, 0.2);
      if (capB) this.poly(B, material, 0.2);
    }
  }

  chamferBeam(a, b, wA, dA, wB, dB, matMain, matEdge = matMain, upHint = [0, 0, 1], wearEdge = 0.72) {
    const axis = unit(sub(b, a));
    let u = cross(axis, upHint);
    if (len(u) < 1e-4) u = cross(axis, [1, 0, 0]);
    u = unit(u);
    const v = unit(cross(axis, u));
    const c = 0.66;
    const prof = [
      [-1, -c], [-c, -1], [c, -1], [1, -c],
      [1, c], [c, 1], [-c, 1], [-1, c],
    ];
    const ring = (p, w, d) => prof.map(([su, sv]) => [
      p[0] + u[0] * w * su + v[0] * d * sv,
      p[1] + u[1] * w * su + v[1] * d * sv,
      p[2] + u[2] * w * su + v[2] * d * sv,
    ]);
    const A = ring(a, wA, dA);
    const B = ring(b, wB, dB);
    this.poly([...A].reverse(), matEdge, 0.35);
    this.poly(B, matEdge, 0.35);
    for (let i = 0; i < 8; i++) {
      const j = (i + 1) % 8;
      const isChamfer = i % 2 === 0;
      const m = isChamfer ? matEdge : matMain;
      const wv = isChamfer ? wearEdge : 0.12;
      this.quad(A[i], A[j], B[j], B[i], m, null, [wv, wv, wv, wv]);
    }
  }

  // Thick double-sided beveled armor plate with GUARANTEED outward normal orientation!
  // outwardHint: vector indicating which side is the visible outer armor face (eliminates mirror flips!)
  curvedArmorPlate(uSteps, vSteps, surfaceFn, thickness, matOuter, matBevel = matOuter, matBack = 'dark', opts = {}) {
    const bevelInset = opts.bevelInset ?? 0.14;
    const edgeWear = opts.edgeWear ?? 0.85;
    const hardness = opts.hardness ?? 0.16;
    const outwardHint = opts.outwardHint || [0, 0, 1];
    const eps = 0.005;

    // Determine consistent sign from center sample against outwardHint!
    const rawNorm = (u, v) => {
      const pu = surfaceFn(clamp(u + eps, 0, 1), v);
      const pv = surfaceFn(u, clamp(v + eps, 0, 1));
      const mu = surfaceFn(clamp(u - eps, 0, 1), v);
      const mv = surfaceFn(u, clamp(v - eps, 0, 1));
      return unit(cross(sub(pu, mu), sub(pv, mv)));
    };
    const centerN = rawNorm(0.5, 0.5);
    const flipSign = dot(centerN, outwardHint) < 0;
    const sign = flipSign ? -1 : 1;

    const outer = [], inner = [];
    for (let iu = 0; iu <= uSteps; iu++) {
      const u = iu / uSteps;
      const rowO = [], rowI = [];
      for (let iv = 0; iv <= vSteps; iv++) {
        const v = iv / vSteps;
        const p = surfaceFn(u, v);
        const n = mul(rawNorm(u, v), sign);
        const edgeDist = Math.min(u, 1 - u, v, 1 - v);
        const drop = edgeDist < bevelInset ? (1 - edgeDist / bevelInset) * thickness * 0.42 : 0;
        rowO.push(add(p, mul(n, -drop)));
        rowI.push(add(p, mul(n, -thickness)));
      }
      outer.push(rowO);
      inner.push(rowI);
    }

    this.addGrid(outer, matOuter, {
      hardness,
      flip: flipSign,
      wearFn: (r, c) => {
        const isBorder = r === 0 || r === uSteps || c === 0 || c === vSteps;
        const nearBorder = r === 1 || r === uSteps - 1 || c === 1 || c === vSteps - 1;
        return isBorder ? edgeWear : nearBorder ? edgeWear * 0.40 : 0.04;
      },
    });
    this.addGrid(inner, matBack, { flip: !flipSign, hardness: 0.5 });

    const stitchEdge = (ptsA, ptsB) => {
      for (let i = 0; i < ptsA.length - 1; i++) {
        if (!flipSign) {
          this.quad(ptsA[i], ptsA[i + 1], ptsB[i + 1], ptsB[i], matBevel, null, [edgeWear, edgeWear, 0.16, 0.16]);
        } else {
          this.quad(ptsA[i], ptsB[i], ptsB[i + 1], ptsA[i + 1], matBevel, null, [edgeWear, 0.16, 0.16, edgeWear]);
        }
      }
    };
    stitchEdge(outer[0], inner[0]);
    stitchEdge([...outer[uSteps]].reverse(), [...inner[uSteps]].reverse());
    stitchEdge(outer.map(r => r[vSteps]), inner.map(r => r[vSteps]));
    stitchEdge(outer.map(r => r[0]).reverse(), inner.map(r => r[0]).reverse());
  }
}

// --- 2-Bone Analytical Leg IK ---
function solveLegIK(hip, foot, L1, L2, poleDir) {
  const delta = sub(foot, hip);
  const dRaw = len(delta);
  const d = clamp(dRaw, Math.abs(L1 - L2) + 0.5, L1 + L2 - 0.15);
  const dir = unit(delta);
  const poleProj = sub(poleDir, mul(dir, dot(poleDir, dir)));
  const bendAxis = len(poleProj) > 1e-4 ? unit(poleProj) : [0, 0, 1];
  const along = (L1 * L1 - L2 * L2 + d * d) / (2 * d);
  const perp = Math.sqrt(Math.max(0, L1 * L1 - along * along));
  return add(hip, add(mul(dir, along), mul(bendAxis, perp)));
}

// --- Sculpted Rift Hunter 3D Model Builder ---
export function buildRiftHunterMesh(pose) {
  const m = new PbrMesh();
  const phase = pose === 0 ? 0 : (pose - 1) / 8;

  let bodyZShift = 0;
  let bodyXShift = 0;
  let bodyPitch = 0;
  let sawSpin = 0;

  if (pose >= 1 && pose <= 8) {
    bodyZShift = Math.sin(phase * Math.PI * 4) * 0.42;
    bodyPitch = Math.cos(phase * Math.PI * 2) * 0.025;
    sawSpin = phase * Math.PI * 2;
  } else if (pose === 9) {
    bodyZShift = -1.6;
    bodyXShift = -1.2;
    bodyPitch = -0.05;
    sawSpin = 0.4;
  } else if (pose === 10) {
    bodyZShift = 1.6;
    bodyXShift = 1.4;
    bodyPitch = 0.16;
    sawSpin = 1.1;
  }

  const cP = Math.cos(bodyPitch), sP = Math.sin(bodyPitch);
  const xformHull = p => {
    const rx = p[0];
    const rz = p[2] - 13.5;
    return [
      rx * cP + rz * sP + bodyXShift,
      p[1],
      -rx * sP + rz * cP + 13.5 + bodyZShift,
    ];
  };

  // --- Broad, Low-Slung Stealth Beetle Carapace Surface ---
  const hullHalfWidth = x => {
    const t = clamp((x + 16.5) / 34.5, 0, 1);
    const profile = Math.pow(Math.sin(t * Math.PI), 0.62);
    const snoutHold = x > 6 ? 1 - 0.24 * smoothstep(6, 18, x) : 1;
    const rearRound = x < -8 ? 1 - 0.14 * smoothstep(-8, -16.5, x) : 1;
    return 13.6 * profile * snoutHold * rearRound;
  };

  const hullTopZ = (x, y) => {
    const hw = Math.max(2.5, hullHalfWidth(x));
    const ny = clamp(Math.abs(y) / hw, 0, 1);
    const t = clamp((x + 16.5) / 34.5, 0, 1);
    const arch = 12.4 + 9.0 * Math.pow(Math.sin(Math.pow(t, 0.84) * Math.PI), 0.66);
    let crownDrop = 0;
    if (ny < 0.34) {
      crownDrop = ny * 0.9;
    } else if (ny < 0.72) {
      crownDrop = 0.306 + (ny - 0.34) * 7.8;
    } else {
      crownDrop = 3.27 + (ny - 0.72) * 14.0;
    }
    return Math.max(9.8, arch - crownDrop);
  };

  const hullBotZ = (x, y) => {
    const hw = Math.max(2.5, hullHalfWidth(x));
    const ny = clamp(Math.abs(y) / hw, 0, 1);
    const t = clamp((x + 16.5) / 34.5, 0, 1);
    const keel = 8.4 + 1.6 * Math.pow(Math.abs(t - 0.52) * 2, 1.5);
    return keel + ny * ny * 2.4;
  };

  // =========================================================================
  // 1. DARK INNER MECHANICAL SUB-CHASSIS (recessed shadow gaps between plates)
  // =========================================================================
  {
    const uN = 14, vN = 18;
    const grid = [];
    for (let iu = 0; iu <= uN; iu++) {
      const t = iu / uN;
      const x = -15.6 + t * 31.8;
      const hw = hullHalfWidth(x) * 0.88;
      const zMid = 12.4 + 2.0 * Math.sin(t * Math.PI);
      const zBot = hullBotZ(x, 0);
      const zTop = hullTopZ(x, 0) - 0.8;
      const row = [];
      for (let iv = 0; iv < vN; iv++) {
        const ang = (iv / vN) * Math.PI * 2;
        const cy = Math.cos(ang), sz = Math.sin(ang);
        const py = cy * hw;
        const pz = sz >= 0
          ? zMid + (zTop - zMid) * Math.pow(sz, 0.8)
          : zMid - (zMid - zBot) * Math.pow(-sz, 0.85);
        row.push(xformHull([x, py, pz]));
      }
      grid.push(row);
    }
    m.addGrid(grid, 'dark', { closedV: true, hardness: 0.3 });
    m.poly([...grid[0]].reverse(), 'dark', 0.1);
    m.poly(grid[uN], 'dark', 0.1);
  }

  // =========================================================================
  // 2. STEPPED ANGULAR CENTRAL SPINE CARAPACE PLATES (5 overlapping tiers!)
  // =========================================================================
  const spineSegs = [
    { x0: -15.4, x1: -10.8, w0: 3.8, w1: 5.0, lift: 0.55, thick: 1.2, mat: 'armor' },
    { x0: -10.2, x1: -5.2,  w0: 5.3, w1: 5.6, lift: 0.85, thick: 1.35, mat: 'armor_hi' },
    { x0: -4.6,  x1: 0.8,   w0: 5.6, w1: 5.4, lift: 0.92, thick: 1.35, mat: 'armor_hi' },
    { x0: 1.4,   x1: 7.4,   w0: 5.2, w1: 5.0, lift: 0.78, thick: 1.25, mat: 'armor' },
    // Bold overhanging armored snout hood above the glowing crimson visor!
    { x0: 8.0,   x1: 17.6,  w0: 5.2, w1: 4.0, lift: 0.78, thick: 1.15, mat: 'armor_hi', snout: true },
  ];

  for (const seg of spineSegs) {
    m.curvedArmorPlate(8, 8, (u, v) => {
      const x = seg.x0 + (seg.x1 - seg.x0) * u;
      const wBase = seg.w0 + (seg.w1 - seg.w0) * u;
      const yNorm = (v - 0.5) * 2;
      const y = yNorm * wBase;
      const shingle = (1 - u) * 0.42;
      let z = hullTopZ(x, y) + seg.lift + shingle;
      if (seg.snout) {
        z += 0.52 * Math.sin(u * Math.PI) - Math.pow(u, 2.4) * 0.30;
        // Crisp central nose crease ridge
        z += (1 - Math.abs(yNorm)) * 0.58;
      } else {
        const rail = smoothstep(0.42, 0.72, Math.abs(yNorm)) * 0.58;
        z += rail;
      }
      return xformHull([x, y, z]);
    }, seg.thick, seg.mat, 'gunmetal', 'dark', {
      bevelInset: 0.14, edgeWear: 0.88, hardness: 0.12, outwardHint: [0, 0, 1],
    });
  }

  // =========================================================================
  // 3. THREE RECESSED CRIMSON DORSAL STATUS LIGHTS (Embedded in spine channel)
  // =========================================================================
  const dorsalLights = [
    { x: -7.6, lenX: 1.75, halfY: 2.35 },
    { x: -1.9, lenX: 1.90, halfY: 2.50 },
    { x: 4.1,  lenX: 1.55, halfY: 2.10 },
  ];
  for (const dl of dorsalLights) {
    const zSlot = hullTopZ(dl.x, 0) + 1.18;
    m.chamferBeam(
      xformHull([dl.x - dl.lenX * 0.78, -dl.halfY - 0.65, zSlot + 0.15]),
      xformHull([dl.x - dl.lenX * 0.78,  dl.halfY + 0.65, zSlot + 0.15]),
      0.52, 0.42, 0.52, 0.42, 'dark', 'gunmetal', [0, 0, 1], 0.65,
    );
    m.chamferBeam(
      xformHull([dl.x + dl.lenX * 0.78, -dl.halfY - 0.65, zSlot + 0.02]),
      xformHull([dl.x + dl.lenX * 0.78,  dl.halfY + 0.65, zSlot + 0.02]),
      0.50, 0.38, 0.50, 0.38, 'dark', 'gunmetal', [0, 0, 1], 0.65,
    );
    m.curvedArmorPlate(2, 4, (u, v) => {
      const lx = dl.x + (u - 0.5) * dl.lenX;
      const ly = (v - 0.5) * 2 * dl.halfY;
      const lz = hullTopZ(lx, ly) + 1.32;
      return xformHull([lx, ly, lz]);
    }, 0.30, 'lamp', 'lamp', 'dark', { bevelInset: 0.04, edgeWear: 0.0, hardness: 0.2, outwardHint: [0, 0, 1] });
    m.curvedArmorPlate(2, 4, (u, v) => {
      const lx = dl.x + (u - 0.5) * dl.lenX * 0.52;
      const ly = (v - 0.5) * 2 * dl.halfY * 0.74;
      const lz = hullTopZ(lx, ly) + 1.44;
      return xformHull([lx, ly, lz]);
    }, 0.16, 'lamp_core', 'lamp', 'dark', { bevelInset: 0.04, edgeWear: 0.0, hardness: 0.2, outwardHint: [0, 0, 1] });
  }

  // =========================================================================
  // 4. LAYERED FACETED FLANK CARAPACE PLATES (Symmetrical on BOTH sides!)
  // =========================================================================
  for (const side of [-1, 1]) {
    const flankPlates = [
      { x0: -14.8, x1: -7.8, yIn: 4.9, yOut: 12.8, lift: 0.42, thick: 1.15, mat: 'armor' },
      { x0: -7.0,  x1: 0.6,  yIn: 5.4, yOut: 14.2, lift: 0.68, thick: 1.25, mat: 'armor_hi' },
      { x0: 1.3,   x1: 8.6,  yIn: 5.0, yOut: 13.0, lift: 0.58, thick: 1.18, mat: 'armor' },
      { x0: 9.2,   x1: 16.5, yIn: 4.5, yOut: 9.6,  lift: 0.48, thick: 1.05, mat: 'armor_hi' },
    ];
    for (const fp of flankPlates) {
      m.curvedArmorPlate(7, 7, (u, v) => {
        const x = fp.x0 + (fp.x1 - fp.x0) * u - v * 1.5;
        const hw = hullHalfWidth(x);
        const yMax = Math.min(fp.yOut, hw + 1.0);
        const yAbs = fp.yIn + (yMax - fp.yIn) * v;
        const y = side * yAbs;
        const shingle = (1 - u) * 0.38;
        const shoulderBend = Math.sin(v * Math.PI) * 0.45 - Math.pow(v, 2.0) * 0.55;
        const z = hullTopZ(x, y) + fp.lift + shingle + shoulderBend;
        return xformHull([x, y, z]);
      }, fp.thick, fp.mat, 'gunmetal', 'dark', {
        bevelInset: 0.14, edgeWear: 0.88, hardness: 0.12,
        outwardHint: [0, side * 0.45, 0.9],
      });
      // Pinpoint machined armor bolts along outer plate shoulder
      const bx = (fp.x0 + fp.x1) * 0.5 - 0.9;
      const by = side * Math.min(fp.yOut - 1.4, hullHalfWidth(bx) - 0.8);
      const bz = hullTopZ(bx, by) + fp.lift + 0.35;
      m.cylinder(xformHull([bx, by, bz - 0.2]), xformHull([bx, by, bz + 0.25]), 0.28, 0.24, 'silver', 6, false, true);
    }

    // Armored side cheek block + 4 bright recessed cooling vents flanking visor
    m.chamferBeam(
      xformHull([9.8, side * 7.8, 12.6]),
      xformHull([15.2, side * 6.0, 12.2]),
      1.30, 1.00, 1.00, 0.88, 'armor', 'gunmetal', [0, 0, 1], 0.75,
    );
    for (let i = 0; i < 4; i++) {
      const gx = 10.8 + i * 0.92;
      const gy = side * (7.9 - i * 0.44);
      m.cylinder(
        xformHull([gx, gy, 12.15]),
        xformHull([gx, gy + side * 0.58, 12.85]),
        0.20, 0.20, 'silver', 6, true, true,
      );
    }

    // Thick armored hip cowls above leg mounts
    for (const hx of [-7.0, 6.2]) {
      m.chamferBeam(
        xformHull([hx - 2.6, side * 10.4, 13.8]),
        xformHull([hx + 2.6, side * 10.4, 13.8]),
        1.65, 1.05, 1.65, 1.05, 'armor', 'steel', [0, 0, 1], 0.75,
      );
    }
  }

  // =========================================================================
  // 5. UNOBSTRUCTED GLOWING CURVED CRIMSON VISOR SLIT & ARMORED LOWER JAW
  // =========================================================================
  // Deep recessed black visor bay (outwardHint: [+1, 0, 0.2] -> extrudes INWARD, NEVER blocks eye!)
  m.curvedArmorPlate(3, 10, (u, v) => {
    const t = (v - 0.5) * 2;
    const vx = 17.8 - t * t * 2.9;
    const vy = t * 5.8;
    const vz = 12.2 + (u - 0.5) * 2.4 + t * t * 0.65;
    return xformHull([vx, vy, vz]);
  }, 1.4, 'dark', 'dark', 'dark', {
    bevelInset: 0.04, edgeWear: 0.08, hardness: 0.4, outwardHint: [1, 0, 0.2],
  });

  // Iconic bold curved crimson glowing visor slit — cleanly nested inside the cheek cowls!
  m.curvedArmorPlate(3, 14, (u, v) => {
    const t = (v - 0.5) * 2;
    const pinch = 1 - 0.55 * Math.pow(Math.abs(t), 1.9);
    const vx = 18.25 - t * t * 2.55 + (u - 0.5) * 0.22;
    const vy = t * 4.55;
    const vz = 12.35 + t * t * 0.58 + (u - 0.5) * 1.25 * pinch;
    return xformHull([vx, vy, vz]);
  }, 0.42, 'lamp', 'lamp', 'dark', {
    bevelInset: 0.03, edgeWear: 0.0, hardness: 0.1, outwardHint: [1, 0, 0.3],
  });

  // Hot bright inner core of the glowing visor slit
  m.curvedArmorPlate(2, 12, (u, v) => {
    const t = (v - 0.5) * 2;
    const pinch = 1 - 0.60 * Math.pow(Math.abs(t), 1.9);
    const vx = 18.45 - t * t * 2.50 + (u - 0.5) * 0.10;
    const vy = t * 3.95;
    const vz = 12.38 + t * t * 0.56 + (u - 0.5) * 0.58 * pinch;
    return xformHull([vx, vy, vz]);
  }, 0.20, 'lamp_core', 'lamp', 'dark', {
    bevelInset: 0.03, edgeWear: 0.0, hardness: 0.1, outwardHint: [1, 0, 0.3],
  });

  // Heavy lower mandible / chin armor below the visor (smooth curved stealth plate!)
  m.curvedArmorPlate(5, 9, (u, v) => {
    const t = (v - 0.5) * 2;
    const cx = 17.6 - t * t * 2.7 - u * 2.4;
    const cy = t * (5.2 - u * 1.5);
    const cz = 11.45 - u * 2.85 + t * t * 0.55;
    return xformHull([cx, cy, cz]);
  }, 1.25, 'armor', 'gunmetal', 'dark', {
    bevelInset: 0.14, edgeWear: 0.80, hardness: 0.14, outwardHint: [1, 0, -0.2],
  });

  // Twin vertical forged-steel front chin struts under the visor
  for (const side of [-1, 1]) {
    m.chamferBeam(
      xformHull([16.0, side * 3.1, 11.1]),
      xformHull([14.8, side * 2.5, 8.5]),
      0.72, 0.72, 0.58, 0.62, 'steel', 'silver', [1, 0, 0], 0.85,
    );
  }

  // Rear armored tail plate + triple exhaust ports
  m.curvedArmorPlate(5, 8, (u, v) => {
    const t = (v - 0.5) * 2;
    const rx = -15.4 - u * 1.6 + t * t * 1.3;
    const ry = t * (5.0 - u * 1.0);
    const rz = 14.2 - u * 4.0 - t * t * 0.4;
    return xformHull([rx, ry, rz]);
  }, 1.2, 'armor', 'gunmetal', 'dark', {
    bevelInset: 0.14, edgeWear: 0.80, hardness: 0.14, outwardHint: [-1, 0, 0.2],
  });
  for (const sy of [-2.4, 0, 2.4]) {
    m.cylinder(
      xformHull([-15.8, sy, 11.6]),
      xformHull([-17.4, sy, 11.2]),
      0.85, 0.65, 'gunmetal', 10, true, true, 0.15,
    );
    m.cylinder(
      xformHull([-17.35, sy, 11.2]),
      xformHull([-17.55, sy, 11.15]),
      0.45, 0.42, 'dark', 10, false, true,
    );
  }

  // =========================================================================
  // 6. PROMINENT UNDERSIDE ROTARY SAW CUTTER (Clearly visible under chin!)
  // =========================================================================
  {
    const sawCenter = xformHull([7.8, 0, 5.4]);
    const sawTop = xformHull([7.8, 0, 9.2]);
    m.cylinder(sawTop, sawCenter, 2.8, 3.3, 'dark', 16, true, true, 0.15);
    m.cylinder(
      add(sawCenter, [0, 0, 1.1]),
      add(sawCenter, [0, 0, -0.35]),
      5.2, 4.9, 'gunmetal', 20, true, true, 0.22,
    );
    m.cylinder(
      add(sawCenter, [0, 0, 0.42]),
      add(sawCenter, [0, 0, -0.58]),
      6.7, 6.6, 'silver', 24, true, true, 0.15,
    );
    const teeth = 14;
    for (let i = 0; i < teeth; i++) {
      const a0 = sawSpin + (i * Math.PI * 2) / teeth;
      const a1 = a0 + 0.25;
      const aTip = a0 + 0.40;
      const rIn = 6.0, rOut = 8.7;
      const zHi = sawCenter[2] + 0.34;
      const zLo = sawCenter[2] - 0.48;
      const p0T = [sawCenter[0] + Math.cos(a0) * rIn, sawCenter[1] + Math.sin(a0) * rIn, zHi];
      const p1T = [sawCenter[0] + Math.cos(a1) * rIn, sawCenter[1] + Math.sin(a1) * rIn, zHi];
      const pTipT = [sawCenter[0] + Math.cos(aTip) * rOut, sawCenter[1] + Math.sin(aTip) * rOut, zHi - 0.08];
      const p0B = [p0T[0], p0T[1], zLo];
      const p1B = [p1T[0], p1T[1], zLo];
      const pTipB = [pTipT[0], pTipT[1], zLo + 0.06];
      m.tri(p0T, p1T, pTipT, 'silver', null, [0.45, 0.45, 0.98]);
      m.tri(p0B, pTipB, p1B, 'gunmetal', null, [0.2, 0.85, 0.2]);
      m.quad(p0T, pTipT, pTipB, p0B, 'chrome', null, [0.65, 0.98, 0.95, 0.5]);
      m.quad(pTipT, p1T, p1B, pTipB, 'steel', null, [0.9, 0.35, 0.35, 0.85]);
    }
    m.cylinder(
      add(sawCenter, [0, 0, -0.52]),
      add(sawCenter, [0, 0, -1.12]),
      2.1, 1.5, 'dark', 12, false, true, 0.2,
    );
  }

  // =========================================================================
  // 7. FOUR HEAVY ARTICULATED MECHANICAL LEGS + SWEEPING RED SCYTHE SHIELDS
  // =========================================================================
  for (const side of [-1, 1]) {
    for (const front of [-1, 1]) {
      const offset = front * side > 0 ? 0 : 0.5;
      const cycle = (phase + offset) % 1;
      const sinC = Math.sin(cycle * Math.PI * 2);
      const cosC = Math.cos(cycle * Math.PI * 2);

      const hip = xformHull([front > 0 ? 6.6 : -7.2, side * 9.2, 11.4]);

      // Compact, crouched, broad planted predatory stance matching concept art!
      let footX = front > 0 ? 18.8 : -19.4;
      let footY = side * (front > 0 ? 19.2 : 19.4);
      let footZ = 0.0;

      if (pose >= 1 && pose <= 8) {
        const stride = cosC * 4.5;
        const lift = sinC > 0 ? Math.pow(sinC, 0.85) * 4.4 : 0.0;
        footX += stride;
        footY += side * (sinC > 0 ? -0.8 * sinC : 0.0);
        footZ = lift;
      } else if (pose === 9) {
        footX = front > 0 ? 14.6 : -15.2;
        footY = side * 16.2;
        footZ = 2.6;
      } else if (pose === 10) {
        footX = front > 0 ? 24.8 : -25.0;
        footY = side * (front > 0 ? 13.8 : 14.8);
        footZ = front > 0 ? 5.2 : 6.6;
      }

      const foot = [footX, footY, footZ];

      // Rigid 2-bone analytical IK: high arched knee drums framing the carapace!
      const L1 = 12.2;
      const L2 = 18.0;
      const pole = [front * 0.22, side * 0.36, 1.0];
      const knee = solveLegIK(hip, foot, L1, L2, pole);

      m.parts.push({
        name: (front > 0 ? 'front' : 'rear') + (side > 0 ? '_left' : '_right'),
        hip,
        knee,
        foot,
      });

      const legOut = unit([knee[0] - hip[0], knee[1] - hip[1], 0]);
      const legSide = unit(cross([0, 0, 1], legOut));
      const tibiaDir = unit(sub(foot, knee));
      const tibiaOutRaw = unit(cross(legSide, tibiaDir));
      const shinOut = dot(tibiaOutRaw, legOut) >= 0 ? tibiaOutRaw : mul(tibiaOutRaw, -1);

      // --- 7a. Heavy Armored Hip Drum ---
      m.cylinder(
        sub(hip, mul(legSide, 2.5)),
        add(hip, mul(legSide, 2.5)),
        2.85, 2.85, 'gunmetal', 14, true, true, 0.2,
      );
      m.cylinder(
        sub(hip, mul(legSide, 2.9)),
        add(hip, mul(legSide, 2.9)),
        1.7, 1.7, 'steel', 12, true, true, 0.2,
      );

      // --- 7b. Muscular Dual-Strut Mechanical Femur + Twin Chrome Pistons ---
      m.chamferBeam(hip, knee, 2.25, 1.85, 2.10, 1.75, 'gunmetal', 'steel', [0, 0, 1], 0.72);
      m.chamferBeam(
        add(hip, [0, 0, -1.85]),
        add(knee, [0, 0, -1.95]),
        0.92, 0.88, 0.82, 0.82, 'dark', 'gunmetal', [0, 0, 1], 0.55,
      );
      for (const sgn of [-1, 1]) {
        const pA = add(hip, add([0, 0, 2.15], mul(legSide, sgn * 0.90)));
        const pB = add(knee, add([0, 0, 1.75], mul(legSide, sgn * 0.90)));
        const pM = mix3(pA, pB, 0.54);
        m.cylinder(pA, pM, 0.92, 0.92, 'dark', 10, true, true, 0.15);
        m.cylinder(pM, pB, 0.50, 0.50, 'chrome', 10, true, true);
      }

      // --- 7c. Iconic Circular Mechanical Rotary Knee Drum (cleanly nested INSIDE shield!) ---
      m.cylinder(
        sub(knee, mul(legSide, 2.05)),
        add(knee, mul(legSide, 2.05)),
        2.85, 2.85, 'steel', 20, true, true, 0.2,
      );
      for (const sgn of [-1, 1]) {
        const capA = add(knee, mul(legSide, sgn * 2.02));
        const capB = add(knee, mul(legSide, sgn * 2.34));
        const capC = add(knee, mul(legSide, sgn * 2.60));
        m.cylinder(capA, capB, 2.00, 1.92, 'dark', 16, false, true);
        m.cylinder(capB, capC, 1.08, 0.90, 'silver', 12, false, true, 0.22);
      }

      // --- 7d. Heavy Faceted Forged Silver-Steel Lower Blade Leg ---
      const ankle = mix3(knee, foot, 0.60);
      // Dark mechanical inner core behind shin (recessed inward so never pokes through red shield!)
      m.chamferBeam(
        add(knee, mul(shinOut, -1.1)),
        add(ankle, mul(shinOut, -0.9)),
        1.85, 1.55, 1.40, 1.30, 'dark', 'gunmetal', shinOut, 0.55,
      );
      // Upper silver-steel shin shaft (cleanly nested inside shield radius <= 2.4!)
      m.chamferBeam(
        add(knee, mul(shinOut, 0.1)),
        add(ankle, mul(shinOut, 0.35)),
        2.10, 1.75, 1.95, 1.65, 'steel', 'silver', shinOut, 0.85,
      );
      // Prominent circular ankle knuckle joint
      m.cylinder(
        sub(ankle, mul(legSide, 2.25)),
        add(ankle, mul(legSide, 2.25)),
        1.98, 1.98, 'gunmetal', 14, true, true, 0.2,
      );
      m.cylinder(
        sub(ankle, mul(legSide, 2.58)),
        add(ankle, mul(legSide, 2.58)),
        1.02, 0.88, 'silver', 12, true, true, 0.2,
      );
      // Broad, chunky faceted forged silver-steel wedge blade foot -> sharp chisel tip on ground!
      m.chamferBeam(
        add(ankle, mul(shinOut, 0.35)),
        add(foot, [0, 0, 0.42]),
        2.30, 2.05, 0.68, 1.02, 'silver', 'chrome', shinOut, 0.94,
      );
      // Rear dark mechanical heel spur strut
      m.chamferBeam(
        add(ankle, mul(shinOut, -1.25)),
        add(foot, add(mul(shinOut, -0.42), [0, 0, 1.4])),
        0.92, 0.82, 0.45, 0.52, 'dark', 'gunmetal', shinOut, 0.6,
      );
      // Honed chrome outer blade spine
      m.chamferBeam(
        add(ankle, mul(shinOut, 1.80)),
        add(foot, add(mul(shinOut, 0.52), [0, 0, 0.35])),
        0.62, 1.00, 0.30, 0.48, 'chrome', 'silver', shinOut, 0.96,
      );

      // --- 7e. SLEEK ANGULAR 2-TIER DEEP-RED SCYTHE KNEE ARMOR SHIELD! ---
      // Swept-back angular predatory scythe blade silhouette hugging the knee drum & upper shin!
      const shieldCrest = add(knee, add(mul(tibiaDir, -6.5), mul(shinOut, 0.75)));
      const shieldKnee = add(knee, add(mul(tibiaDir, 0.3), mul(shinOut, 4.05)));
      const shieldMid = add(mix3(knee, foot, 0.44), mul(shinOut, 2.95));

      // Tier 1: Sharp angular swept-back scythe crest plate (V-ridged samurai blade armor!)
      m.curvedArmorPlate(10, 8, (u, v) => {
        const s = (v - 0.5) * 2;
        const om = 1 - u;
        const spine = [
          om * om * shieldCrest[0] + 2 * om * u * shieldKnee[0] + u * u * shieldMid[0],
          om * om * shieldCrest[1] + 2 * om * u * shieldKnee[1] + u * u * shieldMid[1],
          om * om * shieldCrest[2] + 2 * om * u * shieldKnee[2] + u * u * shieldMid[2],
        ];
        // Sharp swept-back pointed crest -> sleek flared angular knee guard -> clean chevron cut
        const halfW = 3.55 * Math.pow(Math.sin(Math.pow(u, 0.82) * Math.PI), 0.72) + 0.32;
        // Diagonal V-notch silhouette at bottom edge (sides sweep slightly higher than center tip!)
        const vNotch = Math.abs(s) * 1.15 * smoothstep(0.55, 1.0, u);
        // Clean faceted V-wrap cupping around shin sides without puffy roundness
        const wrapBack = Math.pow(Math.abs(s), 1.45) * 1.85;
        const ridgeLift = (1 - Math.abs(s)) * 0.95 * (0.25 + 0.75 * Math.sin(u * Math.PI));
        return add(
          add(spine, mul(tibiaDir, -vNotch)),
          add(mul(legSide, s * halfW), mul(shinOut, ridgeLift - wrapBack)),
        );
      }, 0.95, 'team', 'team_dark', 'dark', {
        bevelInset: 0.13, edgeWear: 0.78, hardness: 0.14,
        outwardHint: add(shinOut, mul(tibiaDir, -0.3)),
      });

      // Tier 2: Sharp overlapping lower chevron red guard plate tapering cleanly onto forged steel shin!
      const seg2Top = add(mix3(knee, foot, 0.28), mul(shinOut, 3.45));
      const seg2Mid = add(mix3(knee, foot, 0.48), mul(shinOut, 2.95));
      const seg2Bot = add(mix3(knee, foot, 0.68), mul(shinOut, 1.85));
      m.curvedArmorPlate(8, 6, (u, v) => {
        const s = (v - 0.5) * 2;
        const om = 1 - u;
        const spine = [
          om * om * seg2Top[0] + 2 * om * u * seg2Mid[0] + u * u * seg2Bot[0],
          om * om * seg2Top[1] + 2 * om * u * seg2Mid[1] + u * u * seg2Bot[1],
          om * om * seg2Top[2] + 2 * om * u * seg2Mid[2] + u * u * seg2Bot[2],
        ];
        const halfW = 3.05 * (1 - u * 0.72) * (0.72 + 0.28 * Math.sin(u * Math.PI));
        const vNotch = Math.abs(s) * 1.25 * u;
        const wrapBack = Math.pow(Math.abs(s), 1.45) * 1.45;
        const ridgeLift = (1 - Math.abs(s)) * 0.68;
        return add(
          add(spine, mul(tibiaDir, -vNotch)),
          add(mul(legSide, s * halfW), mul(shinOut, ridgeLift - wrapBack)),
        );
      }, 0.80, 'team', 'team_dark', 'dark', {
        bevelInset: 0.13, edgeWear: 0.76, hardness: 0.14,
        outwardHint: shinOut,
      });

      // Crisp dark-steel accent fastener rib on upper-outer knee shield flank
      for (const sgn of [-1, 1]) {
        const boltP = add(mix3(knee, foot, 0.22), add(mul(shinOut, 2.85), mul(legSide, sgn * 2.25)));
        m.cylinder(boltP, add(boltP, mul(legSide, sgn * 0.45)), 0.36, 0.28, 'steel', 8, false, true);
      }
    }
  }

  if (m.parts.length !== 4) throw new Error('Rift Hunter must have exactly 4 legs');
  return m;
}

// --- Isometric RA2 Projection ---
export function projectIso(p, frame, origin = [64, 94], modelScale = 1.42) {
  const a = (frame * Math.PI) / 16;
  const c = Math.cos(a), s = Math.sin(a);
  return {
    x: origin[0] + (p[0] * c - p[1] * s) * modelScale,
    y: origin[1] + ((p[0] * s + p[1] * c) * 0.5 - p[2] * Math.sqrt(0.75)) * modelScale,
    d: (p[0] * s + p[1] * c) * Math.sqrt(0.75) + p[2] * 0.5,
  };
}

// --- Cook-Torrance GGX PBR + Smooth/Faceted Normals + Soft Shadow + SSAO ---
export function renderPbr(mesh, frame, tile, origin = [64, 94], modelScale = 1.42, opts = {}) {
  const ss = opts.ss || 2;
  const size = tile * ss;
  const scale = size / 128;
  const rgba = new Uint8Array(size * size * 4);
  const depth = new Float32Array(size * size).fill(-Infinity);
  const emissive = new Uint8Array(size * size);

  const edge2 = (a, b, x, y) => (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x);
  const az = (frame * Math.PI) / 16;
  const cs = Math.cos(az), sn = Math.sin(az);

  const viewDir = [0, Math.sqrt(0.75), 0.5];

  const keyDir = unit([-0.55, -0.70, 1.38]);
  const keyRight = unit(cross(keyDir, [0, 0, 1]));
  const keyUp = cross(keyDir, keyRight);
  const halfKey = unit(add(keyDir, viewDir));

  const rimDir = unit([0.72, 0.55, 0.72]);
  const halfRim = unit(add(rimDir, viewDir));

  const fillDir = unit([0.48, 0.85, 0.42]);

  // --- Pass 1: 640x640 Shadow Map ---
  const smSize = 640;
  const smHalf = smSize * 0.5;
  const smScale = 7.4;
  const shadow = new Float32Array(smSize * smSize).fill(-Infinity);
  const lightPoint = p => {
    const qx = p[0] * cs - p[1] * sn;
    const qy = p[0] * sn + p[1] * cs;
    const qz = p[2];
    return {
      x: smHalf + (qx * keyRight[0] + qy * keyRight[1] + qz * keyRight[2]) * smScale,
      y: smHalf + (qx * keyUp[0] + qy * keyUp[1] + qz * keyUp[2]) * smScale,
      d: qx * keyDir[0] + qy * keyDir[1] + qz * keyDir[2],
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

  // --- Pass 2: Cook-Torrance GGX PBR Rasterization ---
  for (let fi = 0; fi < mesh.faces.length; fi++) {
    const f = mesh.faces[fi];
    const mat = PBR_MATERIALS[f.material];
    if (!mat) throw new Error('Unknown material: ' + f.material);

    const rotN = n => [n[0] * cs - n[1] * sn, n[0] * sn + n[1] * cs, n[2]];
    let a = { ...projectIso(f.p[0], frame, origin, modelScale), p: f.p[0], n: rotN(f.n[0]), w: f.w[0] };
    let b = { ...projectIso(f.p[1], frame, origin, modelScale), p: f.p[1], n: rotN(f.n[1]), w: f.w[1] };
    let c = { ...projectIso(f.p[2], frame, origin, modelScale), p: f.p[2], n: rotN(f.n[2]), w: f.w[2] };
    a.x *= scale; a.y *= scale;
    b.x *= scale; b.y *= scale;
    c.x *= scale; c.y *= scale;

    let area = edge2(a, b, c.x, c.y);
    if (area < 0) { const t = b; b = c; c = t; area = -area; }
    if (area < 0.002) continue;
    const invA = 1 / area;

    const y0 = Math.max(0, Math.floor(Math.min(a.y, b.y, c.y)));
    const y1 = Math.min(size, Math.ceil(Math.max(a.y, b.y, c.y)));
    const x0 = Math.max(0, Math.floor(Math.min(a.x, b.x, c.x)));
    const x1 = Math.min(size, Math.ceil(Math.max(a.x, b.x, c.x)));

    const isLamp = !!mat.emissive;
    const isTeam = !!mat.isTeam;
    const rough = mat.roughness ?? 0.45;
    const rough2 = rough * rough;
    const alpha2 = rough2 * rough2;
    const metal = mat.metalness ?? 0.5;
    const texStr = mat.texStrength ?? 0.25;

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

        const z = A * a.d + B * b.d + C * c.d;
        const idx = y * size + x;
        if (z < depth[idx]) continue;
        depth[idx] = z;

        const at = idx * 4;
        if (isLamp) {
          rgba[at] = mat.base[0];
          rgba[at + 1] = mat.base[1];
          rgba[at + 2] = mat.base[2];
          rgba[at + 3] = 255;
          emissive[idx] = 1;
          continue;
        }
        emissive[idx] = 0;

        const wp0 = A * a.p[0] + B * b.p[0] + C * c.p[0];
        const wp1 = A * a.p[1] + B * b.p[1] + C * c.p[1];
        const wp2 = A * a.p[2] + B * b.p[2] + C * c.p[2];
        let nx = A * a.n[0] + B * b.n[0] + C * c.n[0];
        let ny = A * a.n[1] + B * b.n[1] + C * c.n[1];
        let nz = A * a.n[2] + B * b.n[2] + C * c.n[2];
        const nl = Math.hypot(nx, ny, nz) || 1;
        nx /= nl; ny /= nl; nz /= nl;

        let ndv = nx * viewDir[0] + ny * viewDir[1] + nz * viewDir[2];
        if (ndv < 0) { nx = -nx; ny = -ny; nz = -nz; ndv = -ndv; }
        ndv = Math.max(ndv, 0.04);

        const wear = clamp(A * a.w + B * b.w + C * c.w, 0, 1);

        const lp = lightPoint([wp0, wp1, wp2]);
        const sx0 = clamp(Math.floor(lp.x), 1, smSize - 2);
        const sy0 = clamp(Math.floor(lp.y), 1, smSize - 2);
        let litCount = 0;
        for (let dy = -1; dy <= 1; dy++) {
          const rowOff = (sy0 + dy) * smSize;
          for (let dx = -1; dx <= 1; dx++) {
            if (shadow[rowOff + sx0 + dx] <= lp.d + 0.55) litCount++;
          }
        }
        const sunVis = 0.30 + 0.70 * (litCount / 9);

        const texL = armorTexSample([wp0, wp1, wp2], [nx, ny, nz]);
        const microGrain = Math.sin(wp0 * 21.3 + wp1 * 29.7 + wp2 * 15.1) * 0.025;
        const texMod = 1 - texStr * 0.45 + texL * texStr * 1.15 + microGrain;

        // Sharp weathered steel edge highlight on beveled rims
        const scratchWear = Math.pow(wear, 1.35) * (0.62 + 0.55 * smoothstep(0.26, 0.68, texL));

        let rA = (mat.base[0] * (1 - scratchWear * 0.65) + mat.edge[0] * (scratchWear * 0.65)) * texMod;
        let gA = (mat.base[1] * (1 - scratchWear * 0.65) + mat.edge[1] * (scratchWear * 0.65)) * texMod;
        let bA = (mat.base[2] * (1 - scratchWear * 0.65) + mat.edge[2] * (scratchWear * 0.65)) * texMod;

        const ndlKey = Math.max(0, nx * keyDir[0] + ny * keyDir[1] + nz * keyDir[2]);
        const ndlFill = Math.max(0, nx * fillDir[0] + ny * fillDir[1] + nz * fillDir[2]);
        const ndlRim = Math.max(0, nx * rimDir[0] + ny * rimDir[1] + nz * rimDir[2]);
        const skyFactor = 0.5 + 0.5 * nz;

        const ndhKey = Math.max(0, nx * halfKey[0] + ny * halfKey[1] + nz * halfKey[2]);
        const dKeyDen = ndhKey * ndhKey * (alpha2 - 1) + 1;
        const ggxKey = alpha2 / (Math.PI * dKeyDen * dKeyDen + 1e-4);

        const ndhRim = Math.max(0, nx * halfRim[0] + ny * halfRim[1] + nz * halfRim[2]);
        const dRimDen = ndhRim * ndhRim * (alpha2 - 1) + 1;
        const ggxRim = alpha2 / (Math.PI * dRimDen * dRimDen + 1e-4);

        const fresnel = Math.pow(1 - ndv, 3.6);
        const f0 = 0.04 + 0.72 * metal;
        const F = f0 + (1 - f0) * fresnel;

        const reflZ = 2 * ndv * nz - viewDir[2];
        const envFactor = smoothstep(-0.3, 0.85, reflZ);
        const envR = 20 + envFactor * 74;
        const envG = 23 + envFactor * 80;
        const envB = 30 + envFactor * 92;

        const diffScale = 1 - metal * 0.38;
        const keyDiffuse = ndlKey * sunVis * 0.92;
        const fillDiffuse = ndlFill * 0.28;
        const ambDiffuse = 0.25 + 0.20 * skyFactor;

        const specKey = Math.min(1.4, ggxKey * ndlKey * sunVis * F * 0.32);
        const specRim = Math.min(0.95, ggxRim * ndlRim * F * 0.22) + fresnel * (0.14 + 0.22 * metal) * (0.35 + 0.65 * ndlRim);

        if (isTeam) {
          const shade = (ambDiffuse + keyDiffuse + fillDiffuse) * 0.96 + specKey * 0.48 + specRim * 0.28 + scratchWear * 0.16;
          const outR = clamp(Math.round(rA * shade), 28, 200);
          const outGB = clamp(Math.round(gA * shade * 0.84), 5, 43);
          rgba[at] = outR;
          rgba[at + 1] = outGB;
          rgba[at + 2] = outGB;
          rgba[at + 3] = 255;
        } else {
          const totalDiff = (ambDiffuse + keyDiffuse + fillDiffuse) * diffScale;
          const envWeight = (0.10 + 0.34 * metal) * (1 - rough * 0.68);
          const sr = (1 - metal * 0.55) * 234 + metal * 0.55 * Math.min(255, rA * 1.4);
          const sg = (1 - metal * 0.55) * 240 + metal * 0.55 * Math.min(255, gA * 1.4);
          const sb = (1 - metal * 0.55) * 252 + metal * 0.55 * Math.min(255, bA * 1.4);

          let outR = rA * totalDiff + envR * envWeight * (0.4 + 0.6 * sunVis) + sr * specKey + 185 * specRim;
          let outG = gA * totalDiff + envG * envWeight * (0.4 + 0.6 * sunVis) + sg * specKey + 198 * specRim;
          let outB = bA * totalDiff + envB * envWeight * (0.4 + 0.6 * sunVis) + sb * specKey + 218 * specRim;

          const groundAO = 0.85 + 0.15 * smoothstep(0, 6.5, wp2);
          outR *= groundAO; outG *= groundAO; outB *= groundAO;

          if (outB < outR) outB = outR;
          rgba[at] = clamp(Math.round(outR), 0, 255);
          rgba[at + 1] = clamp(Math.round(outG), 0, 255);
          rgba[at + 2] = clamp(Math.round(outB), 0, 255);
          rgba[at + 3] = 255;
        }
      }
    }
  }

  // --- Pass 3: Strong Multi-Radius Crevice SSAO ---
  const aoOffsets = [
    [2, 0], [-2, 0], [0, 2], [0, -2],
    [2, 2], [-2, 2], [2, -2], [-2, -2],
    [5, 0], [-5, 0], [0, 5], [0, -5],
  ];
  for (let y = 6; y < size - 6; y++) {
    const row = y * size;
    for (let x = 6; x < size - 6; x++) {
      const idx = row + x;
      if (!rgba[idx * 4 + 3] || emissive[idx]) continue;
      const d0 = depth[idx];
      let occ = 0;
      for (let k = 0; k < aoOffsets.length; k++) {
        const [ox, oy] = aoOffsets[k];
        const dn = depth[(y + oy) * size + (x + ox)];
        const delta = dn - d0;
        if (delta > 0.30 && delta < 8.5) {
          occ += k < 8 ? 0.068 : 0.036;
        }
      }
      if (occ > 0) {
        const factor = Math.max(0.38, 1 - occ);
        const at = idx * 4;
        rgba[at] = Math.round(rgba[at] * factor);
        rgba[at + 1] = Math.round(rgba[at + 1] * factor);
        rgba[at + 2] = Math.round(rgba[at + 2] * factor);
      }
    }
  }

  // --- Pass 4: Supersampled Downsample + Tight Bounds ---
  const out = new Uint8Array(tile * tile * 4);
  let l = tile, t = tile, r = 0, bottom = 0;
  const ss2 = ss * ss;
  for (let y = 0; y < tile; y++) {
    for (let x = 0; x < tile; x++) {
      let count = 0, cr = 0, cg = 0, cb = 0;
      for (let dy = 0; dy < ss; dy++) {
        const sRow = (y * ss + dy) * size;
        for (let dx = 0; dx < ss; dx++) {
          const i = (sRow + x * ss + dx) * 4;
          if (rgba[i + 3]) {
            count++;
            cr += rgba[i];
            cg += rgba[i + 1];
            cb += rgba[i + 2];
          }
        }
      }
      if (!count) continue;
      const o = (y * tile + x) * 4;
      out[o] = Math.round(cr / count);
      out[o + 1] = Math.round(cg / count);
      out[o + 2] = Math.round(cb / count);
      out[o + 3] = Math.round((count / ss2) * 255);
      if (x < l) l = x;
      if (y < t) t = y;
      if (x > r) r = x;
      if (y > bottom) bottom = y;
    }
  }
  if (!opts.allowClip && (l < 3 || t < 3 || r > tile - 4 || bottom > tile - 4)) {
    throw new Error(`Clipped geometry frame ${frame}: [${l}, ${t}, ${r}, ${bottom}]`);
  }
  return {
    rgba: out,
    bounds: [l, t, r - l + 1, bottom - t + 1],
    hash: hash(out),
  };
}

// Bake complete 32-facing x 11-pose atlas matching rift_hunter_mesh32 contract
export function bakeRiftHunterAtlas({ folder, stem = 'rift_hunter_mesh32', tile = 192, origin = [64, 94], modelScale = 1.42, source_sha256, preview }) {
  const poses = ['idle', ...Array.from({ length: 8 }, (_, i) => 'walk_' + i), 'pounce_coil', 'pounce_extend'];
  const width = tile * 8;
  const height = tile * poses.length * 4;
  const rgba = new Uint8Array(width * height * 4);
  const legRig = [];
  const data = {
    facings: 32,
    texture_tile: tile,
    poses,
    method: 'single articulated mesh; offline depth-buffered 32-facing bake',
    revision: 'model-20261118',
    material_sha256: MATERIAL_SHA256,
    bounds: [],
    pose_anchors: [],
    frame_hashes: [],
    source_sha256,
    limb_count: 4,
    gait_frames: 8,
    stride_world: 40,
    ground_z: 0,
    pounce_poses: [9, 10],
  };

  const previews = [];
  for (let pose = 0; pose < poses.length; pose++) {
    const mesh = buildRiftHunterMesh(pose);
    if (pose === 0) data.triangles = mesh.faces.length;
    legRig.push(mesh.parts);
    for (let frame = 0; frame < 32; frame++) {
      const image = renderPbr(mesh, frame, tile, origin, modelScale, { ss: 2 });
      data.bounds.push(image.bounds.map(v => (v * 128) / tile));
      data.pose_anchors.push([...origin]);
      data.frame_hashes.push(image.hash);
      for (let y = 0; y < tile; y++) {
        rgba.set(
          image.rgba.subarray(y * tile * 4, (y + 1) * tile * 4),
          ((pose * 4 + Math.floor(frame / 8)) * tile * width + y * width + (frame % 8) * tile) * 4,
        );
      }
      if (preview && pose === 0 && [0, 4, 12, 20].includes(frame)) previews.push(image.rgba);
    }
  }
  data.anchors = data.pose_anchors.slice(0, 32);
  data.leg_rig = legRig;

  fs.mkdirSync(folder, { recursive: true });
  fs.writeFileSync(`${folder}/${stem}.png`, encodePng(width, height, rgba));
  fs.writeFileSync(`${folder}/${stem}.json`, JSON.stringify(data, null, 2) + '\n');
  if (preview) {
    const previewRgba = new Uint8Array(tile * tile * 4 * previews.length);
    for (let i = 0; i < previews.length; i++) {
      for (let y = 0; y < tile; y++) {
        previewRgba.set(
          previews[i].subarray(y * tile * 4, (y + 1) * tile * 4),
          (y * tile * previews.length + i * tile) * 4,
        );
      }
    }
    fs.writeFileSync(preview, encodePng(tile * previews.length, tile, previewRgba));
  }
  console.log(JSON.stringify({ stem, tile, poses: poses.length, triangles: data.triangles, bytes: fs.statSync(`${folder}/${stem}.png`).size }));
  return data;
}

// --- Standalone visual inspection CLI ---
if (process.argv.includes('--preview')) {
  const outDir = process.argv[process.argv.indexOf('--preview') + 1] || '.';
  fs.mkdirSync(outDir, { recursive: true });
  const meshIdle = buildRiftHunterMesh(0);
  const meshWalk = buildRiftHunterMesh(2);
  const meshCoil = buildRiftHunterMesh(9);
  const meshExtend = buildRiftHunterMesh(10);
  console.log('Triangles:', meshIdle.faces.length);

  // 1) Large 512x512 Hero Close-up (front-right 3/4, matching concept art!)
  const heroSize = 512;
  const hero = renderPbr(meshIdle, 3, heroSize, [64, 90], 1.55, { ss: 2, allowClip: true });
  const heroBg = new Uint8Array(heroSize * heroSize * 4);
  for (let i = 0; i < heroSize * heroSize; i++) {
    const a = hero.rgba[i * 4 + 3] / 255;
    heroBg[i * 4]     = Math.round(hero.rgba[i * 4]     * a + 186 * (1 - a));
    heroBg[i * 4 + 1] = Math.round(hero.rgba[i * 4 + 1] * a + 190 * (1 - a));
    heroBg[i * 4 + 2] = Math.round(hero.rgba[i * 4 + 2] * a + 198 * (1 - a));
    heroBg[i * 4 + 3] = 255;
  }
  fs.writeFileSync(`${outDir}/rift_hunter_hero_closeup.png`, encodePng(heroSize, heroSize, heroBg));

  // 2) 12-tile turnaround & pose sheet at 256px
  const tile = 256;
  const cols = 4, rows = 3;
  const W = tile * cols, H = tile * rows;
  const sheet = new Uint8Array(W * H * 4);
  for (let i = 0; i < W * H; i++) {
    sheet[i * 4] = 178; sheet[i * 4 + 1] = 183; sheet[i * 4 + 2] = 191; sheet[i * 4 + 3] = 255;
  }
  const slots = [
    { m: meshIdle, f: 4 }, { m: meshIdle, f: 8 }, { m: meshIdle, f: 12 }, { m: meshIdle, f: 20 },
    { m: meshIdle, f: 0 }, { m: meshIdle, f: 16 }, { m: meshIdle, f: 24 }, { m: meshIdle, f: 28 },
    { m: meshWalk, f: 4 }, { m: meshCoil, f: 4 }, { m: meshExtend, f: 4 }, { m: meshExtend, f: 12 },
  ];
  for (let idx = 0; idx < slots.length; idx++) {
    const { m, f } = slots[idx];
    const r = renderPbr(m, f, tile, [64, 94], 1.42, { ss: 2, allowClip: true });
    const dx = (idx % cols) * tile, dy = Math.floor(idx / cols) * tile;
    for (let y = 0; y < tile; y++) {
      for (let x = 0; x < tile; x++) {
        const si = (y * tile + x) * 4;
        const di = ((dy + y) * W + (dx + x)) * 4;
        const a = r.rgba[si + 3] / 255;
        sheet[di] = Math.round(r.rgba[si] * a + sheet[di] * (1 - a));
        sheet[di + 1] = Math.round(r.rgba[si + 1] * a + sheet[di + 1] * (1 - a));
        sheet[di + 2] = Math.round(r.rgba[si + 2] * a + sheet[di + 2] * (1 - a));
      }
    }
  }
  fs.writeFileSync(`${outDir}/rift_hunter_pbr_preview.png`, encodePng(W, H, sheet));
  console.log('Saved close-up and turnaround previews in', outDir);
}
