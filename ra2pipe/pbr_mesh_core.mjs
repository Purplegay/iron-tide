// Shared high-detail procedural hard-surface 3D mesh & GGX PBR offline baker
// for Iron Tide hero models and unit skins.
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
export const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
export const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
export const mul = (a, s) => [a[0] * s, a[1] * s, a[2] * s];
export const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
export const cross = (a, b) => [
  a[1] * b[2] - a[2] * b[1],
  a[2] * b[0] - a[0] * b[2],
  a[0] * b[1] - a[1] * b[0],
];
export const len = a => Math.hypot(a[0], a[1], a[2]);
export const unit = a => {
  const d = len(a);
  return d > 1e-8 ? [a[0] / d, a[1] / d, a[2] / d] : [0, 0, 1];
};
export const mix3 = (a, b, t) => [
  a[0] + (b[0] - a[0]) * t,
  a[1] + (b[1] - a[1]) * t,
  a[2] + (b[2] - a[2]) * t,
];
export const clamp = (x, lo, hi) => (x < lo ? lo : x > hi ? hi : x);
export const smoothstep = (e0, e1, x) => {
  const t = clamp((x - e0) / (e1 - e0), 0, 1);
  return t * t * (3 - 2 * t);
};
const wrap01 = x => x - Math.floor(x);

// Subtle triplanar sample of hero-tank-armor.png luminance for authentic battle-worn grain
export function armorTexSample(p, n) {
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

// --- Shared Calibrated PBR Material Presets ---
export const PBR_MATERIALS = {
  armor: {
    base: [34, 38, 44], edge: [114, 122, 132],
    metalness: 0.44, roughness: 0.46, texStrength: 0.24, keepNeutral: true,
  },
  armor_hi: {
    base: [46, 51, 59], edge: [136, 144, 156],
    metalness: 0.50, roughness: 0.42, texStrength: 0.22, keepNeutral: true,
  },
  dark: {
    base: [18, 21, 26], edge: [58, 65, 74],
    metalness: 0.46, roughness: 0.54, texStrength: 0.18, keepNeutral: true,
  },
  rubber: {
    base: [24, 26, 30], edge: [56, 60, 66],
    metalness: 0.12, roughness: 0.78, texStrength: 0.26, keepNeutral: true,
  },
  gunmetal: {
    base: [70, 76, 85], edge: [152, 160, 170],
    metalness: 0.76, roughness: 0.36, texStrength: 0.24, keepNeutral: true,
  },
  steel: {
    base: [122, 130, 140], edge: [204, 212, 220],
    metalness: 0.86, roughness: 0.28, texStrength: 0.22, keepNeutral: true,
  },
  silver: {
    base: [168, 176, 185], edge: [236, 242, 248],
    metalness: 0.91, roughness: 0.22, texStrength: 0.18, keepNeutral: true,
  },
  chrome: {
    base: [206, 214, 222], edge: [248, 251, 255],
    metalness: 0.96, roughness: 0.15, texStrength: 0.10, keepNeutral: true,
  },
  // Warm industrial metals (keep G-B >= 0.18*peak and non-lamp so shaders never confuse them with team paint or lamps!)
  copper: {
    base: [184, 108, 52], edge: [216, 148, 86],
    metalness: 0.88, roughness: 0.26, texStrength: 0.18, warmMetal: true,
  },
  copper_dark: {
    base: [126, 70, 34], edge: [176, 108, 56],
    metalness: 0.82, roughness: 0.34, texStrength: 0.22, warmMetal: true,
  },
  gold: {
    base: [188, 152, 74], edge: [228, 198, 118],
    metalness: 0.86, roughness: 0.24, texStrength: 0.14, warmMetal: true,
  },
  brass: {
    base: [162, 128, 66], edge: [204, 174, 104],
    metalness: 0.80, roughness: 0.32, texStrength: 0.18, warmMetal: true,
  },
  // Ceramics, ivory stealth composite, navy composite & glazed cockpit glass
  ceramic: {
    base: [218, 214, 198], edge: [244, 242, 232],
    metalness: 0.12, roughness: 0.26, texStrength: 0.10,
  },
  ivory: {
    base: [212, 218, 222], edge: [244, 246, 244],
    metalness: 0.18, roughness: 0.36, texStrength: 0.14, keepNeutral: true,
  },
  navy: {
    base: [42, 54, 72], edge: [108, 126, 148],
    metalness: 0.45, roughness: 0.40, texStrength: 0.18, keepNeutral: true,
  },
  glass: {
    base: [26, 62, 84], edge: [124, 198, 228],
    metalness: 0.32, roughness: 0.11, texStrength: 0.04, keepNeutral: true,
  },
  glass_amber: {
    base: [74, 54, 34], edge: [178, 138, 86],
    metalness: 0.34, roughness: 0.12, texStrength: 0.04, warmMetal: true,
  },
  // Pure owner-paint crimson (G == B <= 43, R <= 200 -> 100% team_mask, 0% accidental lamp!)
  team: {
    base: [168, 29, 29], edge: [200, 41, 41],
    metalness: 0.28, roughness: 0.44, texStrength: 0.24, isTeam: true,
  },
  team_dark: {
    base: [108, 18, 18], edge: [162, 30, 30],
    metalness: 0.32, roughness: 0.50, texStrength: 0.18, isTeam: true,
  },
  // Emissives calibrated to mechanical_glow.gdshaderinc
  lamp: { base: [248, 72, 22], emissive: true },
  lamp_core: { base: [255, 86, 30], emissive: true },
  lamp_amber: { base: [255, 162, 34], emissive: true },
  lamp_amber_core: { base: [255, 198, 56], emissive: true },
  optic: { base: [48, 204, 255], emissive: true },
  optic_core: { base: [82, 232, 255], emissive: true },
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

  // Smooth machined cylinder / drum with optional chamfered shoulders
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
      const R0 = makeRing(a, rA * 0.84), R1 = makeRing(aIn, rA), R2 = makeRing(bIn, rB), R3 = makeRing(b, rB * 0.84);
      const emitBand = (P, Q, wP, wQ) => {
        for (let i = 0; i < segs; i++) {
          const j = (i + 1) % segs;
          this.quad(P[i], P[j], Q[j], Q[i], material, [nRing[i], nRing[j], nRing[j], nRing[i]], [wP, wP, wQ, wQ]);
        }
      };
      emitBand(R0, R1, 0.55, 0.82);
      emitBand(R1, R2, 0.24, 0.24);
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

  // Smooth wound torus ring (for copper Tesla crowns, porcelain rings, induction coils!)
  torus(center, majorR, minorR, material, segU = 40, segV = 12, { axis = [0, 0, 1], ribCount = 0, ribAmp = 0.0, wear = 0.28 } = {}) {
    const ax = unit(axis);
    const ref = Math.abs(ax[2]) > 0.9 ? [0, 1, 0] : [0, 0, 1];
    const u = unit(cross(ax, ref));
    const v = cross(ax, u);
    const grid = [];
    for (let i = 0; i < segU; i++) {
      const a = (i * Math.PI * 2) / segU;
      const ca = Math.cos(a), sa = Math.sin(a);
      const radDir = [u[0] * ca + v[0] * sa, u[1] * ca + v[1] * sa, u[2] * ca + v[2] * sa];
      const rib = ribCount > 0 ? Math.sin(a * ribCount) * ribAmp : 0;
      const rEff = minorR + rib;
      const ringCenter = add(center, mul(radDir, majorR));
      const row = [];
      for (let j = 0; j < segV; j++) {
        const b = (j * Math.PI * 2) / segV;
        const cb = Math.cos(b), sb = Math.sin(b);
        row.push(add(ringCenter, add(mul(radDir, rEff * cb), mul(ax, rEff * sb))));
      }
      grid.push(row);
    }
    this.addGrid(grid, material, {
      closedU: true, closedV: true, hardness: 0.06,
      wearFn: (r, c) => {
        const ridge = ribCount > 0 ? Math.max(0, Math.sin((r * Math.PI * 2 * ribCount) / segU)) * 0.45 : 0;
        const top = Math.max(0, Math.sin((c * Math.PI * 2) / segV)) * wear;
        return clamp(top + ridge, 0, 1);
      },
    });
  }

  // Smooth beveled armor polygon slab (2D outline extruded from z0 to z0+depth with chamfered top)
  bevelPanel(pointsXY, z0, depth, matTop, matSide = matTop, { bevel = 0.90, wear = 0.78 } = {}) {
    const n = pointsXY.length;
    const cx = pointsXY.reduce((s, p) => s + p[0], 0) / n;
    const cy = pointsXY.reduce((s, p) => s + p[1], 0) / n;
    const low = pointsXY.map(([x, y]) => [x, y, z0]);
    const mid = pointsXY.map(([x, y]) => [x, y, z0 + depth * 0.72]);
    const top = pointsXY.map(([x, y]) => [cx + (x - cx) * bevel, cy + (y - cy) * bevel, z0 + depth]);
    this.poly([...low].reverse(), 'dark', 0.1);
    this.poly(top, matTop, 0.12);
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      this.quad(low[i], low[j], mid[j], mid[i], matSide, null, [0.18, 0.18, 0.45, 0.45]);
      this.quad(mid[i], mid[j], top[j], top[i], matSide, null, [wear, wear, wear, wear]);
    }
  }

  // Oriented chamfered box / beam between a and b
  chamferBeam(a, b, wA, dA, wB, dB, matMain, matEdge = matMain, upHint = [0, 0, 1], wearEdge = 0.72) {
    const axis = unit(sub(b, a));
    let u = cross(axis, upHint);
    if (len(u) < 1e-4) u = cross(axis, [1, 0, 0]);
    u = unit(u);
    const v = unit(cross(axis, u));
    const c = 0.68;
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
    this.poly([...A].reverse(), matEdge, 0.32);
    this.poly(B, matEdge, 0.32);
    for (let i = 0; i < 8; i++) {
      const j = (i + 1) % 8;
      const isChamfer = i % 2 === 0;
      const m = isChamfer ? matEdge : matMain;
      const wv = isChamfer ? wearEdge : 0.12;
      this.quad(A[i], A[j], B[j], B[i], m, null, [wv, wv, wv, wv]);
    }
  }

  // Thick double-sided beveled armor plate with GUARANTEED outward normal orientation!
  curvedArmorPlate(uSteps, vSteps, surfaceFn, thickness, matOuter, matBevel = matOuter, matBack = 'dark', opts = {}) {
    const bevelInset = opts.bevelInset ?? 0.14;
    const edgeWear = opts.edgeWear ?? 0.85;
    const hardness = opts.hardness ?? 0.14;
    const outwardHint = opts.outwardHint || [0, 0, 1];
    const eps = 0.005;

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

  // Smooth loft along arbitrary cross-section rings [[p0, p1, ...], ...]
  loftRings(rings, material, { capStart = true, capEnd = true, hardness = 0.14, wearFn = null } = {}) {
    this.addGrid(rings, material, { closedV: true, hardness, wearFn });
    if (capStart) this.poly([...rings[0]].reverse(), material, 0.25);
    if (capEnd) this.poly(rings[rings.length - 1], material, 0.25);
  }

  // Raised 5-point star emblem on an angled surface
  starEmblem(center, normal, forwardDir, rOut, rIn, thickness, material) {
    const n = unit(normal);
    const f = unit(sub(forwardDir, mul(n, dot(forwardDir, n))));
    const r = unit(cross(n, f));
    const pts = [];
    for (let i = 0; i < 10; i++) {
      const a = (i * Math.PI) / 5;
      const rad = i % 2 === 0 ? rOut : rIn;
      const p = add(center, add(mul(f, Math.cos(a) * rad), mul(r, Math.sin(a) * rad)));
      pts.push(add(p, mul(n, thickness)));
    }
    const apex = add(center, mul(n, thickness * 1.45));
    for (let i = 0; i < 10; i++) {
      const j = (i + 1) % 10;
      this.tri(apex, pts[i], pts[j], material, null, [0.45, 0.75, 0.75]);
    }
  }
}

// --- 2-Bone Analytical Leg IK ---
export function solveLegIK(hip, foot, L1, L2, poleDir) {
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

// --- RA2 Isometric Orthographic Projection ---
export function projectIso(p, frame, origin = [64, 94], modelScale = 1.2) {
  const a = (frame * Math.PI) / 16;
  const c = Math.cos(a), s = Math.sin(a);
  return {
    x: origin[0] + (p[0] * c - p[1] * s) * modelScale,
    y: origin[1] + ((p[0] * s + p[1] * c) * 0.5 - p[2] * Math.sqrt(0.75)) * modelScale,
    d: (p[0] * s + p[1] * c) * Math.sqrt(0.75) + p[2] * 0.5,
  };
}

// --- Shared GGX PBR + Smooth Normal + Soft Shadow + 12-Tap SSAO Offline Renderer ---
export function renderPbr(mesh, frame, tile, origin = [64, 94], modelScale = 1.2, opts = {}) {
  const ss = opts.ss || 2;
  const mats = opts.materials ? { ...PBR_MATERIALS, ...opts.materials } : PBR_MATERIALS;
  const size = tile * ss;
  const scale = size / 128;
  const rgba = new Uint8Array(size * size * 4);
  const depth = new Float32Array(size * size).fill(-Infinity);
  const emissive = new Uint8Array(size * size);

  const edge2 = (a, b, x, y) => (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x);
  const az = (frame * Math.PI) / 16;
  const cs = Math.cos(az), sn = Math.sin(az);
  const viewDir = [0, Math.sqrt(0.75), 0.5];

  const keyDir = unit(opts.keyDir || [-0.55, -0.70, 1.38]);
  const keyRight = unit(cross(keyDir, [0, 0, 1]));
  const keyUp = cross(keyDir, keyRight);
  const halfKey = unit(add(keyDir, viewDir));

  const rimDir = unit(opts.rimDir || [0.72, 0.55, 0.72]);
  const halfRim = unit(add(rimDir, viewDir));
  const fillDir = unit(opts.fillDir || [0.48, 0.85, 0.42]);

  // --- Pass 1: 640x640 Shadow Map ---
  const smSize = 640;
  const smHalf = smSize * 0.5;
  const smScale = opts.smScale || 6.4;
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
    const mat = mats[f.material];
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
    const keepNeutral = !!mat.keepNeutral;
    const warmMetal = !!mat.warmMetal;
    const rough = mat.roughness ?? 0.42;
    const rough2 = rough * rough;
    const alpha2 = rough2 * rough2;
    const metal = mat.metalness ?? 0.5;
    const texStr = mat.texStrength ?? 0.22;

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

          if (keepNeutral && outB < outR) outB = outR;
          if (warmMetal) {
            // Keep warm metals (copper/gold/brass) strictly out of both team_mask (needs G-B>=0.18*peak)
            // and mechanical_emission warm lamp (keep R <= 202 unless B >= 104)!
            outR = clamp(outR, 0, 200);
            const pk = Math.max(outR, outG, outB, 1);
            const minGap = pk * 0.20;
            if (outG - outB < minGap) {
              outB = Math.max(0, outG - minGap);
            }
          }
          rgba[at] = clamp(Math.round(outR), 0, 255);
          rgba[at + 1] = clamp(Math.round(outG), 0, 255);
          rgba[at + 2] = clamp(Math.round(outB), 0, 255);
          rgba[at + 3] = 255;
        }
      }
    }
  }

  // --- Pass 3: Strong Multi-Radius 12-Tap Crevice SSAO ---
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
          occ += k < 8 ? 0.064 : 0.034;
        }
      }
      if (occ > 0) {
        const factor = Math.max(0.40, 1 - occ);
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

// Helper to save a 512px hero close-up + 8-view turnaround on neutral slate studio bg
export function writePreviewPack(meshFn, outDir, stem, { modelScale = 1.35, origin = [64, 94], heroFrame = 3, heroOrigin = [64, 90], heroScale = 1.55, poses = null, materials = null } = {}) {
  fs.mkdirSync(outDir, { recursive: true });
  const mesh0 = meshFn(0);
  const heroSize = 512;
  const hero = renderPbr(mesh0, heroFrame, heroSize, heroOrigin, heroScale, { ss: 2, allowClip: true, materials });
  const heroBg = new Uint8Array(heroSize * heroSize * 4);
  for (let i = 0; i < heroSize * heroSize; i++) {
    const a = hero.rgba[i * 4 + 3] / 255;
    heroBg[i * 4] = Math.round(hero.rgba[i * 4] * a + 184 * (1 - a));
    heroBg[i * 4 + 1] = Math.round(hero.rgba[i * 4 + 1] * a + 188 * (1 - a));
    heroBg[i * 4 + 2] = Math.round(hero.rgba[i * 4 + 2] * a + 195 * (1 - a));
    heroBg[i * 4 + 3] = 255;
  }
  fs.writeFileSync(`${outDir}/${stem}_hero.png`, encodePng(heroSize, heroSize, heroBg));

  const tile = 256;
  const slots = poses || [
    { p: 0, f: 4 }, { p: 0, f: 8 }, { p: 0, f: 12 }, { p: 0, f: 20 },
    { p: 0, f: 0 }, { p: 0, f: 16 }, { p: 0, f: 24 }, { p: 0, f: 28 },
  ];
  const cols = 4, rows = Math.ceil(slots.length / cols);
  const W = tile * cols, H = tile * rows;
  const sheet = new Uint8Array(W * H * 4);
  for (let i = 0; i < W * H; i++) {
    sheet[i * 4] = 178; sheet[i * 4 + 1] = 182; sheet[i * 4 + 2] = 190; sheet[i * 4 + 3] = 255;
  }
  const cache = new Map([[0, mesh0]]);
  for (let idx = 0; idx < slots.length; idx++) {
    const { p, f } = slots[idx];
    if (!cache.has(p)) cache.set(p, meshFn(p));
    const r = renderPbr(cache.get(p), f, tile, origin, modelScale, { ss: 2, allowClip: true, materials });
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
  fs.writeFileSync(`${outDir}/${stem}_turnaround.png`, encodePng(W, H, sheet));
  console.log(JSON.stringify({ stem, triangles: mesh0.faces.length, outDir }));
}
