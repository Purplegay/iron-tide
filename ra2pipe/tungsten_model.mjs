// High-detail procedural hard-surface 3D model & GGX PBR baker with AI armor detail texture
// for Allied Hero "Tungsten Edge (钨锋)" (based on TNKD Tank Destroyer).
//
// Faithfully recreates approved FutureTech concept:
//   docs/concepts/progression-expansion-2/tungsten-edge-tnkd-hero-v2.png
// Features:
//   - ~22,000+ triangles sculpted with multi-section beveled lofts (zero blocky boxes)
//   - AI-painted FutureTech pearl-white titanium armor detail texture (triplanar albedo + normal bump)
//   - Split front/rear beveled stealth side skirts with recessed graphite waist & cyan strip
//   - Pure-crimson house-color panels (remapped to all 12 house colors in hero_pair6_pbr.gdshader)
//   - Open split twin-rail electromagnetic cannon with 3 segmented champagne-gold accelerator coils,
//     glowing ice-cyan capacitor drum, and interior plasma channel + jagged arc filaments
//   - Sleek chamfered dual-lens optical turret on roof
//   - Trapezoidal rear champagne-gold louver frame with vertical glowing cyan fusion radiator + twin vents
//   - 2 Poses x 32 Facings: Pose 0 = Mobile (spades folded), Pose 1 = Braced (hydraulic spades + cyan lock rings)
//
// Usage:
//   node ra2pipe/tungsten_model.mjs --preview
//   node ra2pipe/tungsten_model.mjs

import fs from 'node:fs';
import { encodePng } from './art_lib.mjs';
import { decodePng } from './shp_detail_lib.mjs';
import {
  PbrMesh,
  add,
  sub,
  cross,
  unit,
  mix3,
  clamp,
  smoothstep,
} from './pbr_mesh_core.mjs';

const PROJECT = new URL('../iron_tide/', import.meta.url);
const OUT_BASE = new URL('assets/cosmetics/heroes/tungsten_rail_model32', PROJECT);
const PORTRAIT_OUT = new URL('assets/ui/heroes/tnkd_hero.png', PROJECT);

// Load AI-generated FutureTech armor surface texture (512x512 RGB) for triplanar albedo + bump mapping
const AI_TEX_PATH = new URL('textures/tungsten_armor_tex.png', import.meta.url);
const AI_TEX = decodePng(fs.readFileSync(AI_TEX_PATH));
// Precompute grayscale height map from AI texture for fast crisp normal bump gradients
const AI_W = AI_TEX.width;
const AI_H = AI_TEX.height;
const AI_HEIGHT = new Float32Array(AI_W * AI_H);
for (let i = 0; i < AI_W * AI_H; i++) {
  const k = i * 4;
  AI_HEIGHT[i] = (AI_TEX.rgba[k] * 0.299 + AI_TEX.rgba[k + 1] * 0.587 + AI_TEX.rgba[k + 2] * 0.114) / 255;
}

const TILE = 384; // 8x8 RA3-grade HD atlas (2 poses x 32 facings) = 3072x3072 (768px 2x SSAA internal) for razor-sharp seams & speculars
const MODEL_SCALE = 1.48;
const ORIGIN128 = [64, 75];
const ORIGIN = [ORIGIN128[0] * (TILE / 128), ORIGIN128[1] * (TILE / 128)];
const TAU = Math.PI * 2;
const CE = Math.sqrt(0.75);

const wrap01 = x => x - Math.floor(x);

function sampleAiTex(u, v) {
  const fu = wrap01(u) * (AI_W - 1);
  const fv = wrap01(v) * (AI_H - 1);
  const x0 = fu | 0, y0 = fv | 0;
  const x1 = (x0 + 1) % AI_W, y1 = (y0 + 1) % AI_H;
  const fx = fu - x0, fy = fv - y0;
  const w00 = (1 - fx) * (1 - fy), w10 = fx * (1 - fy), w01 = (1 - fx) * fy, w11 = fx * fy;
  const i00 = y0 * AI_W + x0, i10 = y0 * AI_W + x1, i01 = y1 * AI_W + x0, i11 = y1 * AI_W + x1;
  const rgba = AI_TEX.rgba;
  const r = (rgba[i00 * 4] * w00 + rgba[i10 * 4] * w10 + rgba[i01 * 4] * w01 + rgba[i11 * 4] * w11) / 255;
  const g = (rgba[i00 * 4 + 1] * w00 + rgba[i10 * 4 + 1] * w10 + rgba[i01 * 4 + 1] * w01 + rgba[i11 * 4 + 1] * w11) / 255;
  const b = (rgba[i00 * 4 + 2] * w00 + rgba[i10 * 4 + 2] * w10 + rgba[i01 * 4 + 2] * w01 + rgba[i11 * 4 + 2] * w11) / 255;
  const h = AI_HEIGHT[i00] * w00 + AI_HEIGHT[i10] * w10 + AI_HEIGHT[i01] * w01 + AI_HEIGHT[i11] * w11;
  return [r, g, b, h];
}

function triplanarAi(wp, n, scale = 34.0) {
  const ax = Math.abs(n[0]), ay = Math.abs(n[1]), az = Math.abs(n[2]);
  // Dominant plane + slight smooth blend for crisp seams without blur
  const px = ax * ax * ax, py = ay * ay * ay, pz = az * az * az;
  const sum = px + py + pz + 1e-6;
  const wx = px / sum, wy = py / sum, wz = pz / sum;
  const sz = sampleAiTex((wp[0] + 22) / scale, (wp[1] + 19) / scale);
  const sy = sampleAiTex((wp[0] + 22) / scale, (wp[2] + 11) / scale);
  const sx = sampleAiTex((wp[1] + 19) / scale, (wp[2] + 11) / scale);
  return [
    sx[0] * wx + sy[0] * wy + sz[0] * wz,
    sx[1] * wx + sy[1] * wy + sz[1] * wz,
    sx[2] * wx + sy[2] * wy + sz[2] * wz,
    sx[3] * wx + sy[3] * wy + sz[3] * wz,
  ];
}

// --- Calibrated Materials for hero_pair6_pbr.gdshader ---
// Pure crimson (`team`) remaps to all 12 house colors; pearl-white, graphite, champagne-gold,
// and glowing ice-cyan stay 100% preserved!
export const MATS = {
  white_armor: {
    base: [204, 214, 226], edge: [252, 254, 255],
    metalness: 0.44, roughness: 0.22, clearcoat: 0.72, aiTex: 0.82, bump: 0.34, texScale: 28.0, keepNeutral: true,
  },
  white_hi: {
    base: [222, 232, 244], edge: [255, 255, 255],
    metalness: 0.50, roughness: 0.18, clearcoat: 0.85, aiTex: 0.72, bump: 0.30, texScale: 25.0, keepNeutral: true,
  },
  white_matte: {
    base: [176, 188, 202], edge: [232, 240, 248],
    metalness: 0.36, roughness: 0.30, clearcoat: 0.45, aiTex: 0.76, bump: 0.28, texScale: 28.0, keepNeutral: true,
  },
  graphite: {
    base: [26, 32, 40], edge: [118, 130, 146],
    metalness: 0.74, roughness: 0.28, clearcoat: 0.40, aiTex: 0.50, bump: 0.22, texScale: 22.0, keepNeutral: true,
  },
  graphite_dark: {
    base: [13, 17, 23], edge: [72, 82, 96],
    metalness: 0.64, roughness: 0.38, clearcoat: 0.20, aiTex: 0.40, bump: 0.16, texScale: 22.0, keepNeutral: true,
  },
  track: {
    base: [18, 22, 27], edge: [84, 92, 104],
    metalness: 0.62, roughness: 0.42, clearcoat: 0.15, aiTex: 0.34, bump: 0.14, texScale: 16.0, keepNeutral: true,
  },
  steel: {
    base: [108, 120, 134], edge: [232, 242, 252],
    metalness: 0.94, roughness: 0.15, clearcoat: 0.65, aiTex: 0.36, bump: 0.14, texScale: 20.0, keepNeutral: true,
  },
  chrome: {
    base: [184, 196, 210], edge: [255, 255, 255],
    metalness: 0.98, roughness: 0.08, clearcoat: 0.95, aiTex: 0.16, bump: 0.06, texScale: 20.0, keepNeutral: true,
  },
  gold: {
    base: [198, 160, 78], edge: [255, 236, 162],
    metalness: 0.94, roughness: 0.14, clearcoat: 0.78, aiTex: 0.32, bump: 0.14, texScale: 20.0, warmMetal: true,
  },
  gold_dark: {
    base: [142, 110, 48], edge: [220, 184, 102],
    metalness: 0.88, roughness: 0.20, clearcoat: 0.55, aiTex: 0.32, bump: 0.14, texScale: 20.0, warmMetal: true,
  },
  // Pure crimson red channel for owner house_color remapping (with crisp ceramic clearcoat reflection)
  team: {
    base: [182, 22, 22], edge: [244, 60, 60],
    metalness: 0.44, roughness: 0.24, clearcoat: 0.65, aiTex: 0.52, bump: 0.22, texScale: 26.0, teamRed: true,
  },
  optics_lens: {
    base: [10, 162, 192], edge: [188, 252, 255],
    metalness: 0.22, roughness: 0.05, clearcoat: 1.0, lens: true,
  },
  cyan_core: {
    base: [46, 224, 255], edge: [218, 254, 255],
    metalness: 0.06, roughness: 0.08, lamp: 'cyan',
  },
  cyan_bright: {
    base: [152, 248, 255], edge: [250, 255, 255],
    metalness: 0.04, roughness: 0.06, lamp: 'cyan_hot',
  },
};

// --- Geometry Helpers ---
class SculptMesh extends PbrMesh {
  loftX(sections, mat, { capBack = true, capFront = true, wear = 0.28, hardness = 0.92 } = {}) {
    const grid = sections.map(s => s.pts.map(([y, z]) => [s.x, y, z]));
    this.addGrid(grid, mat, {
      closedU: false,
      closedV: true,
      hardness,
      wearFn: (r) => (r === 0 || r === sections.length - 1 ? wear * 1.25 : wear * 0.45),
    });
    if (capBack) {
      const s = sections[0];
      let cy = 0, cz = 0;
      for (const [y, z] of s.pts) { cy += y; cz += z; }
      cy /= s.pts.length; cz /= s.pts.length;
      const ctr = [s.x, cy, cz];
      for (let i = 0; i < s.pts.length; i++) {
        const j = (i + 1) % s.pts.length;
        this.tri(ctr, grid[0][j], grid[0][i], mat, null, [0.05, wear * 0.55, wear * 0.55]);
      }
    }
    if (capFront) {
      const last = sections.length - 1;
      const s = sections[last];
      let cy = 0, cz = 0;
      for (const [y, z] of s.pts) { cy += y; cz += z; }
      cy /= s.pts.length; cz /= s.pts.length;
      const ctr = [s.x, cy, cz];
      for (let i = 0; i < s.pts.length; i++) {
        const j = (i + 1) % s.pts.length;
        this.tri(ctr, grid[last][i], grid[last][j], mat, null, [0.05, wear * 0.55, wear * 0.55]);
      }
    }
  }

  chamferBox(x0, x1, y0, y1, z0, z1, mat, { b = 0.45, wear = 0.28 } = {}) {
    const bx = Math.min(b, (x1 - x0) * 0.28);
    const by = Math.min(b, (y1 - y0) * 0.28);
    const bz = Math.min(b, (z1 - z0) * 0.28);
    const rectPts = (ya, yb, za, zb, inset) => {
      const ci = Math.min(inset, (yb - ya) * 0.24, (zb - za) * 0.24);
      return [
        [ya + ci, za], [yb - ci, za], [yb, za + ci], [yb, zb - ci],
        [yb - ci, zb], [ya + ci, zb], [ya, zb - ci], [ya, za + ci],
      ];
    };
    this.loftX([
      { x: x0, pts: rectPts(y0 + by * 0.8, y1 - by * 0.8, z0 + bz * 0.8, z1 - bz * 0.8, by * 0.7) },
      { x: x0 + bx, pts: rectPts(y0, y1, z0, z1, Math.min(by, bz)) },
      { x: x1 - bx, pts: rectPts(y0, y1, z0, z1, Math.min(by, bz)) },
      { x: x1, pts: rectPts(y0 + by * 0.8, y1 - by * 0.8, z0 + bz * 0.8, z1 - bz * 0.8, by * 0.7) },
    ], mat, { wear, hardness: 0.90 });
  }

  extrudeY(polyXZ, y0, y1, mat, { sideMat = null, capMat = null, wear = 0.28, bevel = 0.35 } = {}) {
    const n = polyXZ.length;
    let cx = 0, cz = 0;
    for (const [x, z] of polyXZ) { cx += x; cz += z; }
    cx /= n; cz /= n;
    if (bevel > 0 && Math.abs(y1 - y0) > bevel * 2.1) {
      const inset = polyXZ.map(([x, z]) => {
        const dx = x - cx, dz = z - cz;
        const d = Math.hypot(dx, dz) || 1;
        const sh = Math.min(bevel, d * 0.32);
        return [x - (dx / d) * sh, z - (dz / d) * sh];
      });
      const rings = [
        inset.map(([x, z]) => [x, y0, z]),
        polyXZ.map(([x, z]) => [x, y0 + bevel, z]),
        polyXZ.map(([x, z]) => [x, y1 - bevel, z]),
        inset.map(([x, z]) => [x, y1, z]),
      ];
      for (let r = 0; r < 3; r++) {
        const mm = r === 1 ? mat : (sideMat || mat);
        const w0 = r === 0 ? wear * 1.15 : wear * 0.45;
        const w1 = r === 2 ? wear * 1.15 : wear * 0.45;
        for (let i = 0; i < n; i++) {
          const j = (i + 1) % n;
          this.quad(rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i], mm, null, [w0, w0, w1, w1]);
        }
      }
      const c0 = [cx, y0, cz], c1 = [cx, y1, cz];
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
    const c0 = [cx, y0, cz], c1 = [cx, y1, cz];
    for (let i = 0; i < n; i++) {
      const j = (i + 1) % n;
      this.tri(c0, r0[j], r0[i], capMat || mat, null, [0.05, wear * 0.45, wear * 0.45]);
      this.tri(c1, r1[i], r1[j], capMat || mat, null, [0.05, wear * 0.45, wear * 0.45]);
    }
  }

  tubeStrip(pts, r, mat, segs = 8) {
    for (let i = 0; i < pts.length - 1; i++) {
      this.cylinder(pts[i], pts[i + 1], r, r, mat, segs, i === 0, i === pts.length - 2);
    }
  }

  sphere(center, r, mat, segU = 12, segV = 8) {
    const [cx, cy, cz] = center;
    const grid = [];
    for (let iv = 0; iv <= segV; iv++) {
      const phi = (iv / segV) * Math.PI;
      const sp = Math.sin(phi), cp = Math.cos(phi);
      const row = [];
      for (let iu = 0; iu < segU; iu++) {
        const th = (iu / segU) * TAU;
        row.push([cx + r * sp * Math.cos(th), cy + r * sp * Math.sin(th), cz + r * cp]);
      }
      grid.push(row);
    }
    this.addGrid(grid, mat, { closedU: false, closedV: true, hardness: 0.25, wearFn: () => 0.18 });
  }
}

// =========================================================================
// BUILD TUNGSTEN EDGE HIGH-DETAIL FUTURETECH HARD-SURFACE MESH
// =========================================================================
export function buildTungstenMesh(braced) {
  const m = new SculptMesh();

  // -----------------------------------------------------------------------
  // 1. HEAVY TRACK ASSEMBLIES, 6 PAIRS DEEP-DISH ROAD WHEELS + 38 CLEATS
  // -----------------------------------------------------------------------
  for (const s of [-1, 1]) {
    const yc = s * 13.8;
    const yin = yc - s * 2.95;
    const yout = yc + s * 2.95;
    const ya = Math.min(yin, yout), yb = Math.max(yin, yout);

    // Sculpted chamfered track loop silhouette
    const trackProfile = [
      [-19.2, 5.2], [-15.2, 0.7], [15.2, 0.7], [19.4, 5.4],
      [18.2, 9.6], [13.6, 10.6], [-13.8, 10.6], [-18.2, 9.5],
    ];
    m.extrudeY(trackProfile, ya + 0.35, yb - 0.35, 'track', { capMat: 'graphite_dark', bevel: 0.45, wear: 0.26 });

    // Outer recessed track wheel well cavity
    const wellPoly = [
      [-15.8, 4.6], [-13.4, 1.9], [13.4, 1.9], [16.0, 4.8],
      [14.8, 8.2], [-14.8, 8.2],
    ];
    m.extrudeY(wellPoly, yc + s * 1.9, yc + s * 3.05, 'graphite_dark', { bevel: 0.25, wear: 0.14 });

    // 38 individual raised track grouser cleats wrapping bottom, slopes & top
    const cleats = [];
    for (let i = 0; i < 16; i++) cleats.push([-14.6 + i * (29.2 / 15), 0.55, 0]);
    for (let i = 0; i < 4; i++) {
      const t = (i + 0.5) / 4;
      cleats.push([15.2 + t * 4.2, 0.7 + t * 4.7, 0.82]);
      cleats.push([-15.2 - t * 4.0, 0.7 + t * 4.5, -0.82]);
    }
    for (let i = 0; i < 14; i++) cleats.push([-13.2 + i * (26.4 / 13), 10.75, 0]);
    for (const [cx, cz, tilt] of cleats) {
      const dx = 0.72 * Math.cos(tilt), dz = 0.72 * Math.sin(tilt);
      m.chamferBox(cx - 0.65, cx + 0.65, ya + 0.1, yb - 0.1, cz - 0.32, cz + 0.32, 'graphite', { b: 0.14, wear: 0.34 });
    }

    // 6 pairs of multi-layer deep-dish FutureTech road wheels + bolts
    for (let i = 0; i < 6; i++) {
      const wx = -12.6 + i * 5.04;
      const wz = 4.35;
      m.cylinder([wx, yc + s * 0.5, wz], [wx, yc + s * 3.18, wz], 2.55, 2.48, 'graphite_dark', 16, true, true);
      m.cylinder([wx, yc + s * 2.5, wz], [wx, yc + s * 3.35, wz], 2.10, 1.98, 'steel', 16, true, true);
      m.cylinder([wx, yc + s * 2.8, wz], [wx, yc + s * 3.45, wz], 1.52, 1.44, 'graphite', 14, true, true);
      m.cylinder([wx, yc + s * 3.0, wz], [wx, yc + s * 3.58, wz], 0.85, 0.74, 'steel', 12, true, true);
      for (let b = 0; b < 5; b++) {
        const ang = b * TAU / 5;
        const bx = wx + Math.cos(ang) * 1.15;
        const bz = wz + Math.sin(ang) * 1.15;
        m.cylinder([bx, yc + s * 3.25, bz], [bx, yc + s * 3.60, bz], 0.18, 0.16, 'chrome', 6, true, true);
      }
    }
    // Front idler & rear drive sprocket (with toothed hub ring)
    for (const [wx, wz, rad] of [[16.9, 6.9, 2.50], [-16.7, 6.7, 2.45]]) {
      m.cylinder([wx, yc + s * 0.5, wz], [wx, yc + s * 3.22, wz], rad, rad - 0.08, 'graphite', 16, true, true);
      m.cylinder([wx, yc + s * 2.6, wz], [wx, yc + s * 3.45, wz], rad * 0.68, rad * 0.62, 'steel', 14, true, true);
      m.cylinder([wx, yc + s * 3.0, wz], [wx, yc + s * 3.62, wz], rad * 0.34, rad * 0.28, 'chrome', 10, true, true);
    }

    // ---------------------------------------------------------------------
    // 2. SPLIT FRONT & REAR SCULPTED BEVELED STEALTH SIDE SKIRTS
    //    (Concept centerpiece: dramatic front + rear pearl-white pods separated
    //     by a recessed dark-graphite waist with glowing cyan trim!)
    // ---------------------------------------------------------------------
    const sign = s;
    const pt = (yAbs, z) => [sign * yAbs, z];

    // Inner dark graphite structural waist / chassis spine connecting both pods
    m.loftX([
      { x: -19.8, pts: [pt(9.8, 5.6), pt(16.2, 6.0), pt(16.6, 11.2), pt(14.0, 12.8), pt(9.8, 12.8)] },
      { x: -16.5, pts: [pt(9.8, 5.2), pt(17.4, 5.8), pt(17.8, 11.8), pt(14.4, 13.6), pt(9.8, 13.6)] },
      { x: 16.5,  pts: [pt(9.8, 5.2), pt(17.4, 5.8), pt(17.8, 11.8), pt(14.4, 13.6), pt(9.8, 13.6)] },
      { x: 20.2,  pts: [pt(9.8, 5.8), pt(16.2, 6.4), pt(16.4, 11.0), pt(13.8, 12.6), pt(9.8, 12.6)] },
    ], 'graphite', { wear: 0.24, hardness: 0.90 });

    // Glowing cyan accent slit recessed in the mid-waist gap (x = -1.5..2.8)
    m.chamferBox(-1.6, 2.8, Math.min(s * 17.55, s * 18.05), Math.max(s * 17.55, s * 18.05), 8.2, 9.1, 'cyan_core', { b: 0.12 });
    // Upper glowing cyan horizontal light bar along hull-casemate waist seam
    m.chamferBox(-7.8, 7.6, Math.min(s * 11.8, s * 12.65), Math.max(s * 11.8, s * 12.65), 13.3, 14.05, 'cyan_core', { b: 0.14 });

    // FRONT PEARL-WHITE STEALTH FENDER POD (x = 2.6 .. 16.2, faceted 8-point bevel section)
    const frontPodSec = (x, wIn, wOut, zBot, zMid, zTop, zSlope) => ({
      x,
      pts: [
        pt(wIn, zBot + 1.0),
        pt(wOut - 0.8, zBot),
        pt(wOut + 0.55, zMid),
        pt(wOut + 0.35, zSlope),
        pt(wOut - 1.35, zTop),
        pt(wIn + 0.6, zTop + 0.35),
        pt(wIn, zTop - 0.6),
      ],
    });
    m.loftX([
      frontPodSec(2.4,  11.4, 17.5, 8.0, 9.8, 12.5, 11.4),
      frontPodSec(4.0,  11.0, 18.7, 7.3, 9.5, 13.5, 12.0),
      frontPodSec(12.2, 10.8, 18.8, 7.3, 9.5, 13.5, 12.0),
      frontPodSec(15.6, 11.0, 18.3, 7.8, 9.8, 12.9, 11.6),
    ], 'white_armor', { wear: 0.32, hardness: 0.92 });

    // Recessed chamfered armor seam panel on top of front fender pod
    m.loftX([
      frontPodSec(4.8,  12.4, 17.6, 12.6, 13.0, 13.92, 13.6),
      frontPodSec(11.4, 12.4, 17.6, 12.6, 13.0, 13.92, 13.6),
    ], 'white_hi', { wear: 0.24, hardness: 0.94 });

    // FRONT FACTION-COLORED ANGLED NOSE CAP (x = 15.3 .. 21.0 — matches blue tips in concept!)
    m.loftX([
      frontPodSec(15.2, 11.2, 18.4, 7.8, 9.8, 13.0, 11.6),
      frontPodSec(18.6, 11.6, 17.9, 7.2, 9.2, 11.9, 10.8),
      frontPodSec(21.2, 12.0, 16.5, 6.8, 8.2, 10.1, 9.3),
    ], 'team', { wear: 0.30, hardness: 0.90 });

    // Front recessed LED micro-slit under fender tip
    m.chamferBox(19.6, 21.1, Math.min(s * 12.8, s * 15.6), Math.max(s * 12.8, s * 15.6), 7.8, 8.5, 'cyan_core', { b: 0.1 });

    // REAR PEARL-WHITE STEALTH FENDER POD (x = -19.2 .. -2.0, swept tapered back)
    m.loftX([
      frontPodSec(-19.2, 11.4, 17.4, 8.4, 10.2, 12.6, 11.5),
      frontPodSec(-16.2, 11.0, 18.8, 7.5, 9.7, 13.9, 12.3),
      frontPodSec(-5.2,  10.8, 18.8, 7.3, 9.6, 13.8, 12.2),
      frontPodSec(-1.8,  11.2, 17.7, 8.0, 9.9, 12.6, 11.4),
    ], 'white_armor', { wear: 0.32, hardness: 0.92 });

    // Raised upper detail carapace plate on rear fender
    m.loftX([
      frontPodSec(-15.0, 12.4, 17.6, 13.0, 13.3, 14.3, 13.9),
      frontPodSec(-6.2,  12.4, 17.6, 13.0, 13.3, 14.3, 13.9),
    ], 'white_hi', { wear: 0.24, hardness: 0.94 });

    // Rear angled faction-colored fender tail accent (matches rear view concept)
    m.loftX([
      frontPodSec(-21.2, 11.8, 16.0, 8.0, 9.4, 10.8, 10.2),
      frontPodSec(-19.0, 11.4, 17.5, 8.2, 10.0, 12.6, 11.4),
    ], 'team', { wear: 0.28, hardness: 0.90 });
    // Rear cyan taillight vent slit
    m.chamferBox(-21.1, -19.8, Math.min(s * 12.8, s * 15.5), Math.max(s * 12.8, s * 15.5), 8.6, 9.3, 'cyan_core', { b: 0.1 });
  }

  // -----------------------------------------------------------------------
  // 3. CENTRAL BEVELED HULL & V-SHAPED GLACIS + CHAMPAGNE-GOLD CHIN PLATE
  // -----------------------------------------------------------------------
  m.loftX([
    { x: -20.5, pts: [[-11.2, 6.2], [11.2, 6.2], [12.0, 12.6], [10.0, 14.4], [-10.0, 14.4], [-12.0, 12.6]] },
    { x: -14.0, pts: [[-11.6, 5.4], [11.6, 5.4], [12.4, 12.8], [10.8, 14.8], [-10.8, 14.8], [-12.4, 12.8]] },
    { x: 10.5,  pts: [[-11.6, 5.4], [11.6, 5.4], [12.2, 12.4], [10.6, 14.2], [-10.6, 14.2], [-12.2, 12.4]] },
    { x: 18.6,  pts: [[-10.4, 5.8], [10.4, 5.8], [11.2, 9.6],  [9.4, 11.0],  [-9.4, 11.0],  [-11.2, 9.6]] },
    { x: 21.8,  pts: [[-8.6, 6.4],  [8.6, 6.4],  [9.2, 8.2],   [7.6, 9.2],   [-7.6, 9.2],   [-9.2, 8.2]] },
  ], 'graphite', { wear: 0.24, hardness: 0.90 });

  // Sleek white upper glacis nose deck (matching concept forward white wedge)
  m.loftX([
    { x: 9.8,  pts: [[-10.4, 13.6], [10.4, 13.6], [9.6, 14.7], [-9.6, 14.7]] },
    { x: 15.8, pts: [[-10.2, 11.2], [10.2, 11.2], [9.4, 12.6], [-9.4, 12.6]] },
    { x: 20.6, pts: [[-8.4, 9.0],   [8.4, 9.0],   [7.5, 10.1], [-7.5, 10.1]] },
  ], 'white_hi', { wear: 0.28, hardness: 0.92 });

  // Champagne-gold forward beveled nose bumper / chin trim + recessed hex bolt sockets (concept detail!)
  m.loftX([
    { x: 19.6, pts: [[-9.0, 8.3], [9.0, 8.3], [8.3, 10.0], [-8.3, 10.0]] },
    { x: 22.3, pts: [[-7.4, 7.5], [7.4, 7.5], [6.8, 9.0], [-6.8, 9.0]] },
  ], 'gold', { wear: 0.34, hardness: 0.90 });
  for (const by of [-4.2, 4.2]) {
    m.cylinder([20.6, by, 9.3], [21.6, by, 9.6], 0.55, 0.52, 'graphite_dark', 8, true, true);
    m.cylinder([21.1, by, 9.4], [21.7, by, 9.65], 0.28, 0.26, 'chrome', 8, true, true);
  }
  // Small cyan edge bars flanking gold nose bumper + center glacis glowing intake vent
  for (const s of [-1, 1]) {
    m.chamferBox(19.6, 21.8, Math.min(s * 6.8, s * 10.0), Math.max(s * 6.8, s * 10.0), 8.2, 8.95, 'cyan_bright', { b: 0.1 });
  }
  m.chamferBox(12.2, 16.4, -3.4, 3.4, 12.1, 13.4, 'graphite_dark', { b: 0.14 });
  for (let k = -2; k <= 2; k++) {
    m.chamferBox(12.6, 16.0, k * 1.15 - 0.22, k * 1.15 + 0.22, 12.6, 13.55, 'steel', { b: 0.06 });
  }

  // -----------------------------------------------------------------------
  // 4. SCULPTED OCTAGONAL FUTURETECH STEALTH CASEMATE (MULTI-SECTION LOFT)
  //    (Sloped white composite hull, dark recess plinth, layered side plates,
  //     champagne-gold intake ears, faction-colored rear shoulders)
  // -----------------------------------------------------------------------
  // Dark graphite recessed base collar separating hull & casemate
  m.loftX([
    { x: -16.8, pts: [[-11.2, 13.8], [11.2, 13.8], [11.8, 15.6], [-11.8, 15.6]] },
    { x: -12.0, pts: [[-12.0, 13.8], [12.0, 13.8], [12.6, 15.8], [-12.6, 15.8]] },
    { x: 7.5,   pts: [[-11.6, 13.6], [11.6, 13.6], [12.0, 15.6], [-12.0, 15.6]] },
    { x: 11.4,  pts: [[-9.6, 13.4],  [9.6, 13.4],  [9.8, 15.2],  [-9.8, 15.2]] },
  ], 'graphite_dark', { wear: 0.22, hardness: 0.92 });

  // Main multi-faceted stealth casemate body (sleek low-slung FutureTech silhouette)
  const casemateSec = (x, wBot, wMid, wTop, zBot, zMid, zShoulder, zTop) => ({
    x,
    pts: [
      [-wBot, zBot], [wBot, zBot],
      [wMid, zMid], [wTop + 1.2, zShoulder],
      [wTop, zTop], [-wTop, zTop],
      [-wTop - 1.2, zShoulder], [-wMid, zMid],
    ],
  });
  m.loftX([
    casemateSec(-17.8, 9.8,  10.4, 6.4, 14.4, 17.2, 21.4, 22.8),
    casemateSec(-13.8, 11.4, 12.2, 7.8, 14.6, 18.0, 23.0, 24.6),
    casemateSec(-6.5,  12.0, 12.8, 8.4, 14.6, 18.4, 24.0, 25.4),
    casemateSec(1.8,   11.8, 12.4, 8.0, 14.6, 18.2, 23.8, 25.2),
    casemateSec(8.2,   10.2, 10.6, 6.6, 14.4, 17.6, 22.2, 23.4),
    casemateSec(12.4,  8.0,  8.2,  4.8, 14.2, 16.8, 20.4, 21.4),
  ], 'white_armor', { wear: 0.30, hardness: 0.90 });

  // Top raised FutureTech stealth deck plate with crisp recessed perimeter shadow
  m.loftX([
    { x: -12.6, pts: [[-6.8, 24.3], [6.8, 24.3], [6.0, 25.4], [-6.0, 25.4]] },
    { x: -5.5,  pts: [[-7.6, 25.0], [7.6, 25.0], [6.8, 26.1], [-6.8, 26.1]] },
    { x: 1.5,   pts: [[-7.2, 24.8], [7.2, 24.8], [6.4, 25.9], [-6.4, 25.9]] },
    { x: 6.6,   pts: [[-5.6, 23.4], [5.6, 23.4], [4.8, 24.4], [-4.8, 24.4]] },
  ], 'white_hi', { wear: 0.26, hardness: 0.92 });

  // Side sculpted layered armor cheeks + champagne-gold angled intake ear + rear team-color shoulder
  for (const s of [-1, 1]) {
    const pt = (yAbs, z) => [s * yAbs, z];
    // Layered forward white cheek carapace plate (offset outward for crisp seam shadow)
    m.loftX([
      { x: -8.2, pts: [pt(11.6, 15.2), pt(13.0, 15.8), pt(12.6, 18.8), pt(9.8, 22.6), pt(8.6, 22.4)] },
      { x: -2.0, pts: [pt(11.8, 15.0), pt(13.3, 15.8), pt(12.9, 19.0), pt(10.0, 23.0), pt(8.8, 22.8)] },
      { x: 6.8,  pts: [pt(10.6, 15.0), pt(11.9, 15.8), pt(11.5, 18.4), pt(8.8, 21.8), pt(7.8, 21.6)] },
      { x: 9.8,  pts: [pt(9.0, 14.8),  pt(10.1, 15.6), pt(9.7, 17.6),  pt(7.4, 20.4), pt(6.6, 20.2)] },
    ], 'white_hi', { wear: 0.28, hardness: 0.92 });

    // Champagne-gold sculpted swept FutureTech side intake ear wrapping waist -> rear shoulder (concept highlight!)
    m.loftX([
      { x: -15.2, pts: [pt(11.0, 18.2), pt(13.2, 19.0), pt(12.6, 21.2), pt(10.6, 20.6)] },
      { x: -10.2, pts: [pt(11.6, 17.2), pt(14.1, 18.0), pt(13.5, 20.4), pt(11.2, 19.8)] },
      { x: -5.0,  pts: [pt(12.0, 15.6), pt(14.3, 16.4), pt(13.8, 18.6), pt(11.6, 18.0)] },
      { x: -2.2,  pts: [pt(11.8, 15.4), pt(13.4, 16.0), pt(13.1, 17.4), pt(11.5, 17.0)] },
    ], 'gold', { wear: 0.34, hardness: 0.90 });
    // Dark recessed turbine vent slot + 3 horizontal gold fins inside side ear
    m.chamferBox(-12.6, -5.8, Math.min(s * 13.1, s * 14.35), Math.max(s * 13.1, s * 14.35), 16.8, 18.8, 'graphite_dark', { b: 0.14 });
    for (let k = 0; k < 3; k++) {
      m.chamferBox(-12.0, -6.4, Math.min(s * 13.5, s * 14.42), Math.max(s * 13.5, s * 14.42), 17.1 + k * 0.62, 17.32 + k * 0.62, 'gold', { b: 0.05 });
    }

    // FACTION-COLORED REAR-SHOULDER CHEVRON ARMOR (maps cleanly to 12 house colors!)
    m.loftX([
      { x: -17.6, pts: [pt(9.6, 18.6),  pt(11.4, 19.2), pt(9.6, 22.8), pt(7.0, 23.4), pt(6.4, 22.4)] },
      { x: -13.6, pts: [pt(11.2, 18.6), pt(13.1, 19.4), pt(11.0, 23.6), pt(8.0, 24.8), pt(7.4, 23.8)] },
      { x: -9.6,  pts: [pt(11.4, 19.2), pt(13.0, 19.8), pt(10.8, 23.8), pt(8.2, 25.0), pt(7.6, 24.0)] },
    ], 'team', { wear: 0.30, hardness: 0.90 });

    // Dual concept cyan energy seams on casemate flank: vertical shoulder node + long lower cheek light strip
    m.chamferBox(-8.6, -7.6, Math.min(s * 10.6, s * 12.1), Math.max(s * 10.6, s * 12.1), 19.8, 22.8, 'cyan_bright', { b: 0.1 });
    m.chamferBox(-2.4, 7.8, Math.min(s * 11.4, s * 12.6), Math.max(s * 11.4, s * 12.6), 15.2, 15.85, 'cyan_bright', { b: 0.1 });
  }

  // -----------------------------------------------------------------------
  // 5. FRONT HEXAGONAL MANTLET CAVITY & GLOWING ICE-CYAN CAPACITOR DRUM
  // -----------------------------------------------------------------------
  const barrelZ = 18.9;
  // Dark armored hexagonal bevel surround framing the railgun breach
  m.loftX([
    { x: 9.0,  pts: [[-5.6, barrelZ - 4.2], [5.6, barrelZ - 4.2], [6.4, barrelZ], [4.6, barrelZ + 4.2], [-4.6, barrelZ + 4.2], [-6.4, barrelZ]] },
    { x: 13.4, pts: [[-4.8, barrelZ - 3.6], [4.8, barrelZ - 3.6], [5.5, barrelZ], [4.0, barrelZ + 3.6], [-4.0, barrelZ + 3.6], [-5.5, barrelZ]] },
  ], 'graphite', { wear: 0.28, hardness: 0.92 });
  // Deep recessed bore shadow
  m.cylinder([11.8, 0, barrelZ], [14.2, 0, barrelZ], 4.2, 4.0, 'graphite_dark', 16, true, true);
  // Glowing ice-cyan plasma capacitor drum at cannon breech (iconic concept visual!)
  m.cylinder([12.6, 0, barrelZ], [17.8, 0, barrelZ], 3.55, 3.45, 'cyan_core', 20, true, true);
  m.cylinder([13.2, 0, barrelZ], [17.4, 0, barrelZ], 2.75, 2.70, 'cyan_bright', 18, true, true);
  // Gold compression retainer bands & dark structural ribs around capacitor drum
  for (const bx of [13.5, 16.4]) {
    m.torus([bx, 0, barrelZ], 3.64, 0.36, 'gold', 22, 10, { axis: [1, 0, 0] });
  }
  for (let i = 0; i < 6; i++) {
    const ang = i * TAU / 6 + 0.26;
    const cy = Math.cos(ang) * 3.62, cz = barrelZ + Math.sin(ang) * 3.62;
    m.cylinder([12.8, cy, cz], [17.6, cy, cz], 0.24, 0.22, 'graphite', 6, true, true);
  }

  // -----------------------------------------------------------------------
  // 6. OPEN SPLIT TWIN-RAIL ELECTROMAGNETIC CANNON + 3 BOLD GOLD COIL RINGS
  //    (Extends x = 16.8 .. 43.2 with open central plasma & jagged arc core!)
  // -----------------------------------------------------------------------
  const barrelTipX = 43.2;

  // 3 bold sculpted champagne-gold & cyan electromagnetic accelerator rings (concept hero feature!)
  for (const cx of [19.4, 23.0, 26.6]) {
    // Prominent inner glowing cyan energy ring
    m.torus([cx, 0, barrelZ], 3.42, 0.44, 'cyan_bright', 24, 10, { axis: [1, 0, 0] });
    // Twin bold outer champagne-gold accelerator coil hoops
    m.torus([cx - 0.56, 0, barrelZ], 4.08, 0.48, 'gold', 26, 12, { axis: [1, 0, 0] });
    m.torus([cx + 0.56, 0, barrelZ], 4.08, 0.48, 'gold', 26, 12, { axis: [1, 0, 0] });
    // Central recessed dark graphite ring slot
    m.torus([cx, 0, barrelZ], 3.76, 0.44, 'graphite', 24, 10, { axis: [1, 0, 0] });
    // 4 sleek gold-trimmed anchor lugs at 45-deg diagonals
    for (let k = 0; k < 4; k++) {
      const ang = k * (Math.PI / 2) + Math.PI / 4;
      const ky = Math.cos(ang) * 4.18;
      const kz = barrelZ + Math.sin(ang) * 4.18;
      m.chamferBox(cx - 0.80, cx + 0.80, ky - 0.36, ky + 0.36, kz - 0.36, kz + 0.36, 'gold_dark', { b: 0.10, wear: 0.32 });
    }
  }

  // Twin open left/right C-channel pearl-white railgun arms (s = -1, +1)
  for (const s of [-1, 1]) {
    const pt = (yAbs, zOff) => [s * yAbs, barrelZ + zOff];
    // Main sculpted outer white rail shroud (tapered beveled polygon, zero flat box)
    m.loftX([
      { x: 17.4, pts: [pt(1.55, -2.55), pt(3.20, -2.10), pt(3.55, -0.95), pt(3.55, 0.95), pt(3.20, 2.10), pt(1.55, 2.55), pt(1.35, 1.45), pt(1.95, 1.25), pt(1.95, -1.25), pt(1.35, -1.45)] },
      { x: 27.6, pts: [pt(1.50, -2.50), pt(3.12, -2.05), pt(3.48, -0.92), pt(3.48, 0.92), pt(3.12, 2.05), pt(1.50, 2.50), pt(1.32, 1.40), pt(1.88, 1.20), pt(1.88, -1.20), pt(1.32, -1.40)] },
      { x: 42.6, pts: [pt(1.35, -2.18), pt(2.75, -1.78), pt(3.05, -0.82), pt(3.05, 0.82), pt(2.75, 1.78), pt(1.35, 2.18), pt(1.18, 1.24), pt(1.68, 1.05), pt(1.68, -1.05), pt(1.18, -1.24)] },
      { x: barrelTipX, pts: [pt(1.30, -2.02), pt(2.48, -1.62), pt(2.74, -0.74), pt(2.74, 0.74), pt(2.48, 1.62), pt(1.30, 2.02), pt(1.15, 1.15), pt(1.58, 0.96), pt(1.58, -0.96), pt(1.15, -1.15)] },
    ], 'white_hi', { wear: 0.30, hardness: 0.94 });

    // Outer recessed dark-graphite longitudinal cooling channel along each rail
    m.chamferBox(27.8, 43.2, Math.min(s * 2.90, s * 3.42), Math.max(s * 2.90, s * 3.42), barrelZ - 0.56, barrelZ + 0.56, 'graphite_dark', { b: 0.12 });
    // Glowing cyan flux strip recessed inside each rail's outer groove
    m.chamferBox(28.4, 42.8, Math.min(s * 3.10, s * 3.48), Math.max(s * 3.10, s * 3.48), barrelZ - 0.24, barrelZ + 0.24, 'cyan_core', { b: 0.06 });

    // Inner conductive steel magnetic rail faces lining the plasma channel
    m.chamferBox(17.6, 44.2, Math.min(s * 1.15, s * 1.85), Math.max(s * 1.15, s * 1.85), barrelZ - 1.08, barrelZ - 0.55, 'steel', { b: 0.1 });
    m.chamferBox(17.6, 44.2, Math.min(s * 1.15, s * 1.85), Math.max(s * 1.15, s * 1.85), barrelZ + 0.55, barrelZ + 1.08, 'steel', { b: 0.1 });

    // 5 machined vertical cooling ribs / clamp fins along the front half of each rail
    for (let i = 0; i < 5; i++) {
      const rx = 29.2 + i * 3.1;
      m.chamferBox(rx - 0.34, rx + 0.34, Math.min(s * 2.6, s * 3.46), Math.max(s * 2.6, s * 3.46), barrelZ - 1.55, barrelZ + 1.55, 'steel', { b: 0.08 });
    }
  }

  // Central glowing ice-cyan plasma channel suspended between the open rails
  m.cylinder([17.2, 0, barrelZ], [barrelTipX - 0.2, 0, barrelZ], 1.15, 0.88, 'cyan_core', 14, true, true);
  m.cylinder([17.4, 0, barrelZ], [barrelTipX + 0.1, 0, barrelZ], 0.68, 0.50, 'cyan_bright', 12, true, true);

  // Two bold counter-spiraling electric plasma arc filaments + muzzle bridging spark!
  for (let arc = 0; arc < 2; arc++) {
    const pts = [];
    const steps = 18;
    for (let i = 0; i <= steps; i++) {
      const t = i / steps;
      const ax = 26.8 + t * (barrelTipX - 26.4);
      const phase = t * TAU * 2.6 + arc * Math.PI;
      const amp = 0.92 + 0.38 * Math.sin(t * Math.PI * 7 + arc);
      pts.push([ax, Math.cos(phase) * amp, barrelZ + Math.sin(phase) * amp * 0.9]);
    }
    m.tubeStrip(pts, 0.24, 'cyan_bright', 6);
  }
  // Muzzle transverse jagged plasma bridge connecting the open twin rail tips (concept signature!)
  m.tubeStrip([
    [barrelTipX - 0.6, -1.5, barrelZ + 0.6],
    [barrelTipX + 0.3, -0.5, barrelZ - 0.4],
    [barrelTipX + 0.6, 0.4,  barrelZ + 0.5],
    [barrelTipX - 0.4, 1.5,  barrelZ - 0.3],
  ], 0.24, 'cyan_bright', 6);

  // -----------------------------------------------------------------------
  // 7. ROOF SLEEK CHAMFERED DUAL-LENS OPTICAL TURRET (ZERO BOXY BLOCK!)
  // -----------------------------------------------------------------------
  const optX = -4.2, optZ = 25.8;
  // Circular mechanical gimbal pedestal
  m.cylinder([optX, 0, optZ - 0.4], [optX, 0, optZ + 1.3], 3.7, 3.3, 'graphite', 18, true, true);
  m.cylinder([optX, 0, optZ + 1.0], [optX, 0, optZ + 1.6], 3.0, 2.8, 'steel', 16, true, true);
  // Sleek aerodynamic chamfered white optical sensor head (6-station loft)
  m.loftX([
    { x: optX - 5.2, pts: [[-2.6, optZ + 1.9], [2.6, optZ + 1.9], [3.1, optZ + 3.0], [2.4, optZ + 4.4], [-2.4, optZ + 4.4], [-3.1, optZ + 3.0]] },
    { x: optX - 3.6, pts: [[-3.8, optZ + 1.5], [3.8, optZ + 1.5], [4.5, optZ + 3.0], [3.6, optZ + 4.9], [-3.6, optZ + 4.9], [-4.5, optZ + 3.0]] },
    { x: optX + 2.4, pts: [[-3.7, optZ + 1.5], [3.7, optZ + 1.5], [4.4, optZ + 3.0], [3.5, optZ + 4.8], [-3.5, optZ + 4.8], [-4.4, optZ + 3.0]] },
    { x: optX + 4.2, pts: [[-2.9, optZ + 1.8], [2.9, optZ + 1.8], [3.4, optZ + 3.0], [2.6, optZ + 4.3], [-2.6, optZ + 4.3], [-3.4, optZ + 3.0]] },
  ], 'white_hi', { wear: 0.28, hardness: 0.90 });

  // Deep recessed front black optics bezel + dual multi-coated cyan lenses + micro sensor eye
  m.chamferBox(optX + 3.4, optX + 4.55, -2.7, 2.7, optZ + 2.0, optZ + 4.0, 'graphite_dark', { b: 0.16 });
  m.cylinder([optX + 4.1, -1.15, optZ + 3.0], [optX + 4.75, -1.15, optZ + 3.0], 0.92, 0.86, 'steel', 14, true, true);
  m.cylinder([optX + 4.4, -1.15, optZ + 3.0], [optX + 4.88, -1.15, optZ + 3.0], 0.72, 0.66, 'optics_lens', 14, true, true);
  m.cylinder([optX + 4.1, 1.30, optZ + 3.0], [optX + 4.72, 1.30, optZ + 3.0], 0.68, 0.62, 'steel', 12, true, true);
  m.cylinder([optX + 4.35, 1.30, optZ + 3.0], [optX + 4.84, 1.30, optZ + 3.0], 0.50, 0.46, 'cyan_bright', 12, true, true);
  // Subtle gold trim strip & cyan status node on turret top
  m.chamferBox(optX - 2.4, optX + 1.8, -0.55, 0.55, optZ + 4.75, optZ + 5.15, 'gold', { b: 0.1 });

  // -----------------------------------------------------------------------
  // 8. REAR TRAPEZOIDAL GOLD LOUVER FRAME + BRIGHT CYAN FUSION RADIATOR
  //    + TWIN ANGLED ION EXHAUST NOZZLES (Matches top-right concept back view!)
  // -----------------------------------------------------------------------
  // Trapezoidal gold surround frame proud of the rear slope
  m.loftX([
    { x: -18.8, pts: [[-7.6, 14.8], [7.6, 14.8], [5.8, 21.8], [-5.8, 21.8]] },
    { x: -16.4, pts: [[-8.2, 15.0], [8.2, 15.0], [6.4, 22.4], [-6.4, 22.4]] },
  ], 'gold', { wear: 0.28, hardness: 0.90 });

  // Dark backing plate recessed slightly behind the glowing tubes
  m.loftX([
    { x: -18.3, pts: [[-6.5, 15.3], [6.5, 15.3], [5.0, 21.1], [-5.0, 21.1]] },
    { x: -17.0, pts: [[-6.8, 15.5], [6.8, 15.5], [5.2, 21.4], [-5.2, 21.4]] },
  ], 'graphite_dark', { wear: 0.16, hardness: 0.92 });

  // 7 bold vertical glowing ice-cyan fusion radiator core tubes proud on the rear face!
  for (let i = -3; i <= 3; i++) {
    const ty = i * 1.05;
    m.cylinder([-19.25, ty, 15.4], [-18.05, ty, 21.1], 0.44, 0.42, 'cyan_bright', 10, true, true);
  }
  // Horizontal dark retainer bars crossing the cyan core for industrial grille realism
  for (const lz of [16.8, 18.6, 20.2]) {
    const lx = -19.52 + ((lz - 15.4) / 5.7) * 1.2;
    m.chamferBox(lx - 0.18, lx + 0.22, -3.7, 3.7, lz - 0.14, lz + 0.14, 'graphite', { b: 0.05 });
  }
  // 6 angled horizontal champagne-gold louver slats on left & right wings of the radiator frame
  for (const s of [-1, 1]) {
    for (let k = 0; k < 6; k++) {
      const t = k / 5;
      const lz = 15.6 + t * 5.0;
      const lx = -19.15 + t * 1.15;
      const yIn = s * 3.85;
      const yOut = s * (6.9 - t * 1.35);
      m.chamferBox(lx - 0.50, lx + 0.45, Math.min(yIn, yOut), Math.max(yIn, yOut), lz - 0.24, lz + 0.24, 'gold', { b: 0.08 });
    }
  }

  // Twin beveled hexagonal rear ion thruster exhaust vents
  for (const s of [-1, 1]) {
    const vy = s * 5.4;
    m.loftX([
      { x: -22.2, pts: [[vy - 1.9, 8.2], [vy + 1.9, 8.2], [vy + 2.3, 10.6], [vy + 1.5, 12.6], [vy - 1.5, 12.6], [vy - 2.3, 10.6]] },
      { x: -19.2, pts: [[vy - 2.2, 8.6], [vy + 2.2, 8.6], [vy + 2.6, 11.2], [vy + 1.8, 13.4], [vy - 1.8, 13.4], [vy - 2.6, 11.2]] },
    ], 'graphite', { wear: 0.30, hardness: 0.90 });
    m.chamferBox(-22.4, -20.8, vy - 1.35, vy + 1.35, 9.1, 11.7, 'graphite_dark', { b: 0.14 });
    m.chamferBox(-22.2, -21.4, vy - 0.95, vy + 0.95, 9.6, 11.1, 'steel', { b: 0.08 });
  }

  // -----------------------------------------------------------------------
  // 9. DUAL-POSE ARTICULATED HYDRAULIC GROUND SPADES (POSE 0 vs POSE 1)
  //    (3-segment white & graphite mechanical legs + dual cyan lock rings)
  // -----------------------------------------------------------------------
  for (const s of [-1, 1]) {
    const hip = [19.4, s * 9.8, 8.2];
    m.sphere(hip, 1.55, 'graphite', 10, 8);
    m.sphere([hip[0] + 0.4, hip[1], hip[2]], 0.92, 'steel', 8, 6);

    if (braced) {
      const knee = [24.2, s * 13.8, 7.8];
      const ankle = [27.0, s * 16.0, 1.9];
      // Heavy articulated upper graphite boom + bright chrome hydraulic actuator piston
      m.cylinder(hip, knee, 1.32, 1.18, 'graphite', 12, true, true);
      m.cylinder([hip[0] + 0.5, hip[1], hip[2] + 1.05], [knee[0] - 0.3, knee[1], knee[2] + 0.95], 0.58, 0.52, 'chrome', 10, true, true);
      m.sphere(knee, 1.62, 'graphite_dark', 12, 8);
      m.cylinder([knee[0], knee[1] - 1.65, knee[2]], [knee[0], knee[1] + 1.65, knee[2]], 0.68, 0.68, 'gold', 10, true, true);
      // Concept-accurate armored faceted white-titanium lower spade leg (sculpted shield plate, NOT a thin stick!)
      m.loftX([
        { x: knee[0] - 0.9,  pts: [[knee[1] - 1.55, knee[2] + 0.5], [knee[1] + 1.55, knee[2] + 0.5], [knee[1] + 1.2, knee[2] - 1.5], [knee[1] - 1.2, knee[2] - 1.5]] },
        { x: (knee[0] + ankle[0]) * 0.5 - 0.4, pts: [[(knee[1] + ankle[1]) * 0.5 - 1.75, (knee[2] + ankle[2]) * 0.5 + 1.0], [(knee[1] + ankle[1]) * 0.5 + 1.75, (knee[2] + ankle[2]) * 0.5 + 1.0], [(knee[1] + ankle[1]) * 0.5 + 1.35, (knee[2] + ankle[2]) * 0.5 - 1.2], [(knee[1] + ankle[1]) * 0.5 - 1.35, (knee[2] + ankle[2]) * 0.5 - 1.2]] },
        { x: ankle[0] + 0.6, pts: [[ankle[1] - 1.45, ankle[2] + 1.1], [ankle[1] + 1.45, ankle[2] + 1.1], [ankle[1] + 1.15, ankle[2] - 0.4], [ankle[1] - 1.15, ankle[2] - 0.4]] },
      ], 'white_hi', { wear: 0.32, hardness: 0.92 });
      // Side steel hydraulic rod & dark recessed hinge joint
      m.cylinder([knee[0] - 0.4, knee[1] - s * 1.1, knee[2] - 0.2], [ankle[0] - 0.4, ankle[1] - s * 0.9, ankle[2] + 0.6], 0.58, 0.52, 'chrome', 10, true, true);
      // Wide bolted heavy steel ground footpad
      m.chamferBox(ankle[0] - 2.6, ankle[0] + 2.8, ankle[1] - 2.3, ankle[1] + 2.3, 0.25, 2.05, 'graphite', { b: 0.32, wear: 0.38 });
      m.chamferBox(ankle[0] - 1.8, ankle[0] + 2.0, ankle[1] - 1.5, ankle[1] + 1.5, 1.55, 2.35, 'steel', { b: 0.18 });
      // Signature dual concentric cyan electromagnetic ground-lock rings!
      m.torus([ankle[0], ankle[1], 0.50], 4.05, 0.34, 'cyan_bright', 26, 8, { axis: [0, 0, 1] });
      m.torus([ankle[0], ankle[1], 0.40], 5.55, 0.18, 'cyan_core', 30, 6, { axis: [0, 0, 1] });
    } else {
      // Folded compactly under forward fender cheeks during mobile mode
      const foldKnee = [22.2, s * 11.4, 7.2];
      const foldFoot = [19.8, s * 11.6, 5.4];
      m.cylinder(hip, foldKnee, 0.95, 0.85, 'graphite', 10, true, true);
      m.sphere(foldKnee, 1.15, 'steel', 8, 6);
      m.cylinder(foldKnee, foldFoot, 1.05, 0.92, 'white_matte', 10, true, true);
      m.chamferBox(foldFoot[0] - 1.4, foldFoot[0] + 1.4, foldFoot[1] - 1.1, foldFoot[1] + 1.1, 4.4, 5.7, 'graphite', { b: 0.2 });
    }
  }

  return m;
}

// =========================================================================
// CUSTOM GGX PBR RASTERIZER WITH AI TRIPLANAR TEXTURE + NORMAL BUMP MAPPING
// =========================================================================
const keyDir = unit([0.48, -0.58, 0.66]);
const fillDir = unit([-0.55, 0.45, 0.56]);
const rimDir = unit([-0.62, -0.56, 0.54]);
const viewDir = unit([0, 0.8660254, 0.5]);
const halfKey = unit(add(keyDir, viewDir));
const halfRim = unit(add(rimDir, viewDir));
const keyRight = unit(cross([0, 0, 1], keyDir));
const keyUp = cross(keyDir, keyRight);

const edge2 = (a, b, x, y) => (x - a.x) * (b.y - a.y) - (y - a.y) * (b.x - a.x);

function projectTungsten(p, cs, sn, size, ox, oy, scale) {
  const rx = p[0] * cs - p[1] * sn;
  const ry = p[0] * sn + p[1] * cs;
  const rz = p[2];
  return {
    x: ox + rx * scale,
    y: oy + (ry * 0.5 - rz * CE) * scale,
    d: ry * CE + rz * 0.5,
  };
}

function renderTungstenFrame(mesh, frame, size, origin128, modelScale, { ssaa = 2, smSize = 512 } = {}) {
  const rw = size * ssaa;
  const rh = size * ssaa;
  const scale = modelScale * (size / 128) * ssaa;
  const ox = origin128[0] * (size / 128) * ssaa;
  const oy = origin128[1] * (size / 128) * ssaa;

  // RA2 32-facing clock angle matching pbr_mesh_core.mjs projectIso:
  // frame 0 faces N (up-left in iso), clockwise around 32 steps
  const ang = -Math.PI / 2 - (frame / 32) * TAU;
  const cs = Math.cos(ang), sn = Math.sin(ang);
  const rot = v => [v[0] * cs - v[1] * sn, v[0] * sn + v[1] * cs, v[2]];

  const depth = new Float32Array(rw * rh).fill(-Infinity);
  const rgba = new Uint8Array(rw * rh * 4);
  const lampMask = new Uint8Array(rw * rh);

  // --- Pass 1: Directional Shadow Map ---
  const shadow = new Float32Array(smSize * smSize).fill(-Infinity);
  const smHalf = smSize * 0.5;
  const smScale = smSize / 108;
  const projSm = p => {
    const q = rot(p);
    return {
      x: smHalf + (q[0] * keyRight[0] + q[1] * keyRight[1] + q[2] * keyRight[2]) * smScale,
      y: smHalf + (q[0] * keyUp[0] + q[1] * keyUp[1] + q[2] * keyUp[2]) * smScale,
      d: q[0] * keyDir[0] + q[1] * keyDir[1] + q[2] * keyDir[2],
    };
  };

  for (let fi = 0; fi < mesh.faces.length; fi++) {
    const f = mesh.faces[fi];
    const mat = MATS[f.material];
    if (mat && mat.lamp) continue; // glowing energy rings do not cast hard shadows
    let a = projSm(f.p[0]), b = projSm(f.p[1]), c = projSm(f.p[2]);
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

  // --- Pass 2: Cook-Torrance GGX PBR + AI Detail Albedo + Gradient Normal Bump ---
  for (let fi = 0; fi < mesh.faces.length; fi++) {
    const f = mesh.faces[fi];
    const mat = MATS[f.material];
    if (!mat) throw new Error('Unknown material: ' + f.material);

    let a = { ...projectTungsten(f.p[0], cs, sn, size, ox, oy, scale), p: f.p[0], n: rot(f.n[0]), rn: f.n[0], w: f.w[0] };
    let b = { ...projectTungsten(f.p[1], cs, sn, size, ox, oy, scale), p: f.p[1], n: rot(f.n[1]), rn: f.n[1], w: f.w[1] };
    let c = { ...projectTungsten(f.p[2], cs, sn, size, ox, oy, scale), p: f.p[2], n: rot(f.n[2]), rn: f.n[2], w: f.w[2] };

    let area = edge2(a, b, c.x, c.y);
    if (area < 0) { const t = b; b = c; c = t; area = -area; }
    if (area < 0.002) continue;
    const invA = 1 / area;

    const y0 = Math.max(0, Math.floor(Math.min(a.y, b.y, c.y)));
    const y1 = Math.min(rh, Math.ceil(Math.max(a.y, b.y, c.y)));
    const x0 = Math.max(0, Math.floor(Math.min(a.x, b.x, c.x)));
    const x1 = Math.min(rw, Math.ceil(Math.max(a.x, b.x, c.x)));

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
        lampMask[idx] = mat.lamp ? 1 : 0;

        const wpx = A * a.p[0] + B * b.p[0] + C * c.p[0];
        const wpy = A * a.p[1] + B * b.p[1] + C * c.p[1];
        const wpz = A * a.p[2] + B * b.p[2] + C * c.p[2];
        const wp = [wpx, wpy, wpz];

        // Model-space normal for triplanar texture lookup (rotates seamlessly with the tank!)
        let mnx = A * a.rn[0] + B * b.rn[0] + C * c.rn[0];
        let mny = A * a.rn[1] + B * b.rn[1] + C * c.rn[1];
        let mnz = A * a.rn[2] + B * b.rn[2] + C * c.rn[2];
        const mnl = Math.hypot(mnx, mny, mnz) || 1;
        mnx /= mnl; mny /= mnl; mnz /= mnl;

        let nx = A * a.n[0] + B * b.n[0] + C * c.n[0];
        let ny = A * a.n[1] + B * b.n[1] + C * c.n[1];
        let nz = A * a.n[2] + B * b.n[2] + C * c.n[2];
        const nl = Math.hypot(nx, ny, nz) || 1;
        nx /= nl; ny /= nl; nz /= nl;

        let NdotV = nx * viewDir[0] + ny * viewDir[1] + nz * viewDir[2];
        if (NdotV < 0) { nx = -nx; ny = -ny; nz = -nz; NdotV = -NdotV; }
        NdotV = Math.max(0.06, NdotV);

        const k = idx * 4;

        // --- Self-Luminous Ice-Cyan Plasma & Lock Rings ---
        if (mat.lamp) {
          const hot = mat.lamp === 'cyan_hot' ? 1.15 : 0.92;
          const core = Math.pow(NdotV, 0.75);
          const rim = Math.pow(1 - NdotV, 2.0);
          const rr = clamp((mat.base[0] * 0.55 + mat.edge[0] * (0.45 * core + 0.25 * rim)) * hot, 0, 255);
          const gg = clamp((mat.base[1] * 0.45 + mat.edge[1] * (0.62 * core + 0.18 * rim)) * hot, 0, 255);
          const bb = clamp((mat.base[2] * 0.45 + mat.edge[2] * (0.65 * core + 0.15 * rim)) * hot, 0, 255);
          rgba[k] = Math.round(rr);
          rgba[k + 1] = Math.round(gg);
          rgba[k + 2] = Math.round(bb);
          rgba[k + 3] = 255;
          continue;
        }

        const wear = clamp(A * a.w + B * b.w + C * c.w, 0, 1);

        // 3x3 PCF soft shadow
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
              if (sd + 0.48 >= shadow[(iy + dy) * smSize + (ix + dx)]) vis++;
            }
          }
          lit = 0.24 + 0.76 * (vis / 9);
        }

        // AI Armor Texture Triplanar Sample + Height-Gradient Normal Bump!
        let texRGB = [0.78, 0.80, 0.82];
        let texH = 0.78;
        if (mat.aiTex) {
          const ts = mat.texScale || 30.0;
          const smp = triplanarAi(wp, [mnx, mny, mnz], ts);
          texRGB = [smp[0], smp[1], smp[2]];
          texH = smp[3];
          if (mat.bump) {
            const eps = 0.42;
            const hx = triplanarAi([wpx + eps, wpy, wpz], [mnx, mny, mnz], ts)[3] - texH;
            const hy = triplanarAi([wpx, wpy + eps, wpz], [mnx, mny, mnz], ts)[3] - texH;
            const hz = triplanarAi([wpx, wpy, wpz + eps], [mnx, mny, mnz], ts)[3] - texH;
            // Rotate bump gradient into view/world space
            const bRot = rot([hx, hy, hz]);
            nx -= bRot[0] * mat.bump * 3.8;
            ny -= bRot[1] * mat.bump * 3.8;
            nz -= bRot[2] * mat.bump * 3.8;
            const bl = Math.hypot(nx, ny, nz) || 1;
            nx /= bl; ny /= bl; nz /= bl;
            NdotV = Math.max(0.06, Math.abs(nx * viewDir[0] + ny * viewDir[1] + nz * viewDir[2]));
          }
        }

        const groundAo = smoothstep(0.0, 5.2, wpz) * 0.36 + 0.64;
        const NdotL = Math.max(0, nx * keyDir[0] + ny * keyDir[1] + nz * keyDir[2]);
        const NdotH = Math.max(0, nx * halfKey[0] + ny * halfKey[1] + nz * halfKey[2]);
        const NdotR = Math.max(0, nx * rimDir[0] + ny * rimDir[1] + nz * rimDir[2]);
        const NdotHR = Math.max(0, nx * halfRim[0] + ny * halfRim[1] + nz * halfRim[2]);
        const NdotF = Math.max(0, nx * fillDir[0] + ny * fillDir[1] + nz * fillDir[2]);

        const rough = clamp(mat.roughness - wear * 0.06 + (0.78 - texH) * 0.14, 0.08, 0.90);
        const alphaR = rough * rough;
        const a2 = alphaR * alphaR;

        const dDen = NdotH * NdotH * (a2 - 1) + 1;
        const D = a2 / (Math.PI * dDen * dDen + 1e-6);
        const F0s = 0.04 + 0.88 * mat.metalness;
        const fresnel = F0s + (1 - F0s) * Math.pow(1 - NdotV, 5);
        const specKey = Math.min(2.15, D * fresnel * 0.54 * lit * (NdotL > 0 ? 1 : 0));

        // Secondary sharp Ceramic Clearcoat Specular Layer (glossy FutureTech titanium sheen!)
        const ccStrength = mat.clearcoat || 0.0;
        const clearcoatSpec = ccStrength * (Math.pow(NdotH, 68) * 1.35 * lit + Math.pow(NdotHR, 36) * 0.52);

        // Procedural Studio IBL Environment Reflection (overhead crisp sky strip + dark horizon + warm ground bounce)
        const rdx = 2 * NdotV * nx - viewDir[0];
        const rdy = 2 * NdotV * ny - viewDir[1];
        const rdz = 2 * NdotV * nz - viewDir[2];
        const skyBand = smoothstep(0.18, 0.72, rdz) * 0.65 + smoothstep(0.55, 0.92, rdz) * 0.55;
        const horizonCrisp = Math.exp(-Math.pow((rdz - 0.08) * 7.5, 2)) * 0.48;
        const iblRefl = (skyBand + horizonCrisp) * (0.28 + 0.72 * fresnel) * (1.0 - rough * 0.65);

        // Local Ice-Cyan Plasma Bounce Light near capacitor drum, open railgun gap & rear fusion radiator!
        const distDrum = Math.hypot(wpx - 16.0, wpy * 1.1, (wpz - 18.9) * 1.1);
        const distRail = (wpx >= 17.0 && wpx <= 44.0) ? Math.hypot(wpy, wpz - 18.9) : 99.0;
        const distRear = Math.hypot(wpx + 18.8, wpy * 0.8, (wpz - 18.2) * 0.9);
        const cyanBounce = (
          Math.exp(-distDrum * 0.16) * 0.52 +
          Math.exp(-distRail * 0.34) * 0.44 +
          Math.exp(-distRear * 0.20) * 0.48
        ) * (0.55 + 0.45 * (1.0 - rough));

        const dDenR = NdotHR * NdotHR * (a2 - 1) + 1;
        const DR = a2 / (Math.PI * dDenR * dDenR + 1e-6);
        const specRim = Math.min(1.25, DR * fresnel * 0.32 * (0.45 + 0.55 * NdotR));

        const hemi = 0.5 + 0.5 * nz;
        const rimFres = Math.pow(1 - NdotV, 2.8) * (0.26 + 0.74 * hemi);

        // Modulate material base albedo with AI armor texture panels/seams/rivets (higher crisp contrast!)
        const texStr = mat.aiTex || 0;
        const texMulR = 1.0 + (texRGB[0] - 0.76) * 1.75 * texStr;
        const texMulG = 1.0 + (texRGB[1] - 0.78) * 1.75 * texStr;
        const texMulB = 1.0 + (texRGB[2] - 0.80) * 1.75 * texStr;
        // Deep crisp cavity darkening inside AI panel seam lines & bolt holes (texH < 0.46)
        const seamAo = texStr > 0 ? smoothstep(0.22, 0.58, texH) * 0.54 + 0.46 : 1.0;

        const alb = [
          clamp((mat.base[0] * (1 - wear * 0.48) + mat.edge[0] * wear * 0.48) * texMulR / 255, 0.02, 1),
          clamp((mat.base[1] * (1 - wear * 0.48) + mat.edge[1] * wear * 0.48) * texMulG / 255, 0.02, 1),
          clamp((mat.base[2] * (1 - wear * 0.48) + mat.edge[2] * wear * 0.48) * texMulB / 255, 0.02, 1),
        ];

        let r, g, bCol;
        if (mat.lens) {
          const glint = Math.pow(NdotH, 48) * 1.95 + Math.pow(NdotHR, 24) * 0.75 + skyBand * 0.35;
          const rimG = Math.pow(1 - NdotV, 2.0) * 0.48;
          r = (0.04 + 0.10 * NdotL + 0.62 * glint) * 255;
          g = (0.34 + 0.36 * NdotV + 0.32 * rimG + 0.78 * glint) * 255;
          bCol = (0.44 + 0.38 * NdotV + 0.36 * rimG + 0.84 * glint) * 255;
        } else if (mat.teamRed) {
          // Pure crimson hue ratio (R high, G==B very low) + glossy clearcoat metallic highlights!
          const panelMod = clamp(0.74 + (texH - 0.65) * 0.72, 0.58, 1.10);
          const shade = clamp(
            groundAo * (0.30 + 0.20 * hemi + 0.68 * NdotL * lit + 0.12 * NdotF)
            + specKey * 0.32 + clearcoatSpec * 0.28 + iblRefl * 0.22 + rimFres * 0.10,
            0.30, 1.15
          );
          const lum = clamp(shade * panelMod, 0.30, 1.0);
          r = clamp(lum * 242 + wear * 22 + clearcoatSpec * 32, 92, 255);
          g = clamp(lum * 16 + (specKey + clearcoatSpec) * 18, 4, 68);
          bCol = g;
        } else {
          const diffScale = 1 - mat.metalness * 0.62;
          const ambR = 0.16 + 0.20 * hemi;
          const ambG = 0.17 + 0.22 * hemi;
          const ambB = 0.20 + 0.25 * hemi;

          const keyR = NdotL * lit * 1.24;
          const keyG = NdotL * lit * 1.22;
          const keyB = NdotL * lit * 1.19;
          const fillAmt = NdotF * 0.22;
          const envSpec = mat.metalness * (0.14 + 0.46 * iblRefl + 0.24 * rimFres);
          const specTint = mix3([1, 1, 1], alb, mat.metalness * 0.52);

          let rr = alb[0] * groundAo * seamAo * (diffScale * (ambR + keyR + fillAmt) + envSpec)
            + specTint[0] * (specKey * 1.12 + specRim * 0.80)
            + clearcoatSpec * 0.48 + rimFres * 0.11 + wear * 0.065 * lit
            + cyanBounce * 0.06;
          let gg = alb[1] * groundAo * seamAo * (diffScale * (ambG + keyG + fillAmt) + envSpec)
            + specTint[1] * (specKey * 1.12 + specRim * 0.84)
            + clearcoatSpec * 0.50 + rimFres * 0.13 + wear * 0.065 * lit
            + cyanBounce * 0.34;
          let bb = alb[2] * groundAo * seamAo * (diffScale * (ambB + keyB + fillAmt) + envSpec)
            + specTint[2] * (specKey * 1.12 + specRim * 0.90)
            + clearcoatSpec * 0.54 + rimFres * 0.16 + wear * 0.065 * lit
            + cyanBounce * 0.44;

          const tone = v => v <= 0 ? 0 : (v * (2.51 * v + 0.03)) / (v * (2.43 * v + 0.59) + 0.14);
          r = clamp(tone(rr * 1.16), 0, 1) * 255;
          g = clamp(tone(gg * 1.16), 0, 1) * 255;
          bCol = clamp(tone(bb * 1.16), 0, 1) * 255;

          if (mat.keepNeutral && cyanBounce < 0.08) {
            const avg = (r + g + bCol) / 3;
            r = avg + (r - avg) * 0.64;
            g = avg + (g - avg) * 0.70;
            bCol = avg + (bCol - avg) * 0.76;
          }
        }

        rgba[k] = clamp(Math.round(r), 0, 255);
        rgba[k + 1] = clamp(Math.round(g), 0, 255);
        rgba[k + 2] = clamp(Math.round(bCol), 0, 255);
        rgba[k + 3] = 255;
      }
    }
  }

  // --- Pass 3: 12-Tap Screen-Space Cavity AO ---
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
      if (d0 === -Infinity || lampMask[idx]) continue;
      let occ = 0;
      for (let t = 0; t < aoOffsets.length; t++) {
        const nd = depth[(y + aoOffsets[t][1] * aoStride) * rw + (x + aoOffsets[t][0] * aoStride)];
        if (nd > d0 + 0.45 && nd < d0 + 13.5) occ++;
      }
      if (occ > 0) {
        const mult = 1.0 - (occ / aoOffsets.length) * 0.40;
        const k = idx * 4;
        rgba[k] = Math.round(rgba[k] * mult);
        rgba[k + 1] = Math.round(rgba[k + 1] * mult);
        rgba[k + 2] = Math.round(rgba[k + 2] * mult);
      }
    }
  }

  // --- Pass 4: Downsample SSAA -> size x size ---
  const out = new Uint8Array(size * size * 4);
  if (ssaa === 1) {
    out.set(rgba);
  } else {
    const ss2 = ssaa * ssaa;
    for (let y = 0; y < size; y++) {
      for (let x = 0; x < size; x++) {
        let rr = 0, gg = 0, bb = 0, aa = 0;
        for (let dy = 0; dy < ssaa; dy++) {
          for (let dx = 0; dx < ssaa; dx++) {
            const sk = ((y * ssaa + dy) * rw + (x * ssaa + dx)) * 4;
            const a = rgba[sk + 3];
            if (a > 0) {
              rr += rgba[sk]; gg += rgba[sk + 1]; bb += rgba[sk + 2]; aa += a;
            }
          }
        }
        const dk = (y * size + x) * 4;
        if (aa > 0) {
          const cov = aa / 255;
          out[dk] = Math.round(rr / cov);
          out[dk + 1] = Math.round(gg / cov);
          out[dk + 2] = Math.round(bb / cov);
          out[dk + 3] = Math.round(aa / ss2);
        }
      }
    }
  }

  let minX = size, maxX = -1, minY = size, maxY = -1;
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      if (out[(y * size + x) * 4 + 3] > 24) {
        if (x < minX) minX = x; if (x > maxX) maxX = x;
        if (y < minY) minY = y; if (y > maxY) maxY = y;
      }
    }
  }
  return {
    rgba: out,
    bounds: maxX >= minX ? [minX, minY, maxX - minX + 1, maxY - minY + 1] : [0, 0, 0, 0],
  };
}

// =========================================================================
// MAIN CLI ENTRY
// =========================================================================
if (process.argv[1] && process.argv[1].endsWith('tungsten_model.mjs')) {
const args = process.argv.slice(2);
const isPreview = args.includes('--preview');

const meshMobile = buildTungstenMesh(false);
const meshBraced = buildTungstenMesh(true);
console.log(`[tungsten_model] Built high-detail FutureTech PBR meshes: mobile=${meshMobile.faces.length} tris, braced=${meshBraced.faces.length} tris`);

if (isPreview) {
  const t0 = Date.now();
  const S = 384;
  // 2x2 high-res inspection sheet:
  // TL: Front 3/4 Braced (frame 12, allied royal blue simulated), TR: Rear 3/4 Mobile (frame 28)
  // BL: Front-Left 3/4 Braced (frame 20), BR: Side Profile Mobile (frame 8)
  const panels = [
    { mesh: meshBraced, frame: 12, label: 'front34_braced' },
    { mesh: meshMobile, frame: 28, label: 'rear34_mobile' },
    { mesh: meshBraced, frame: 20, label: 'frontLeft_braced' },
    { mesh: meshMobile, frame: 8,  label: 'side_mobile' },
  ];
  const gw = S * 2, gh = S * 2;
  const grid = new Uint8Array(gw * gh * 4);
  // Dark slate backdrop with Allied royal blue team-color remap preview so we can directly compare against concept art!
  const houseBlue = [56 / 255, 118 / 255, 224 / 255];

  for (let i = 0; i < panels.length; i++) {
    const p = panels[i];
    const { rgba } = renderTungstenFrame(p.mesh, p.frame, S, ORIGIN128, MODEL_SCALE, { ssaa: 2, smSize: 512 });
    const ox = (i % 2) * S, oy = ((i / 2) | 0) * S;
    for (let y = 0; y < S; y++) {
      const bg = Math.round(20 + 12 * (1 - y / S));
      for (let x = 0; x < S; x++) {
        const sk = (y * S + x) * 4;
        const dk = ((oy + y) * gw + (ox + x)) * 4;
        let r = rgba[sk], g = rgba[sk + 1], b = rgba[sk + 2], a = rgba[sk + 3] / 255;
        // Preview house_pair6_pbr.gdshader pure-red -> Allied Royal Blue remap
        if (a > 0.05) {
          const rf = r / 255, gf = g / 255, bf = b / 255;
          const redness = rf - Math.max(gf, bf);
          const gbDiff = Math.abs(gf - bf);
          if (redness > 0.16 && gbDiff < 0.12) {
            const blend = smoothstep(0.16, 0.34, redness);
            const lum = rf * 0.95 + gf * 0.05;
            r = Math.round(r * (1 - blend) + clamp(houseBlue[0] * lum * 1.25, 0, 1) * 255 * blend);
            g = Math.round(g * (1 - blend) + clamp(houseBlue[1] * lum * 1.25, 0, 1) * 255 * blend);
            b = Math.round(b * (1 - blend) + clamp(houseBlue[2] * lum * 1.25, 0, 1) * 255 * blend);
          }
        }
        grid[dk]     = Math.round(bg * (1 - a) + r * a);
        grid[dk + 1] = Math.round((bg + 4) * (1 - a) + g * a);
        grid[dk + 2] = Math.round((bg + 10) * (1 - a) + b * a);
        grid[dk + 3] = 255;
      }
    }
  }
  const outPath = 'C:/Users/admin/.gemini/antigravity/brain/0cecb4bb-e317-4954-8841-f9c390d4c975/scratch/tungsten_pbr_hd_preview.png';
  fs.writeFileSync(outPath, encodePng(gw, gh, grid));
  console.log(`[tungsten_model] HD preview written to ${outPath} in ${((Date.now() - t0) / 1000).toFixed(2)}s`);
} else {
  const t0 = Date.now();
  const atlasW = TILE * 8;
  const atlasH = TILE * 8; // rows 0..3 = Pose 0 (mobile), rows 4..7 = Pose 1 (braced)
  const atlas = new Uint8Array(atlasW * atlasH * 4);
  const anchors = [];
  const muzzles = [];
  const boundsAll = [];
  const spades = [];

  for (let pose = 0; pose < 2; pose++) {
    const mesh = pose === 0 ? meshMobile : meshBraced;
    for (let f = 0; f < 32; f++) {
      const { rgba, bounds } = renderTungstenFrame(mesh, f, TILE, ORIGIN128, MODEL_SCALE, { ssaa: 2, smSize: 640 });
      const col = f % 8;
      const row = pose * 4 + ((f / 8) | 0);
      for (let y = 0; y < TILE; y++) {
        const srcOff = y * TILE * 4;
        const dstOff = ((row * TILE + y) * atlasW + col * TILE) * 4;
        atlas.set(rgba.subarray(srcOff, srcOff + TILE * 4), dstOff);
      }
      if (pose === 0) {
        const ang = -Math.PI / 2 - (f / 32) * TAU;
        const cs = Math.cos(ang), sn = Math.sin(ang);
        const effScale = MODEL_SCALE * (TILE / 128);
        const mp = projectTungsten([43.4, 0, 18.9], cs, sn, TILE, ORIGIN[0], ORIGIN[1], effScale);
        const spL = projectTungsten([26.8, -15.8, 0.45], cs, sn, TILE, ORIGIN[0], ORIGIN[1], effScale);
        const spR = projectTungsten([26.8, 15.8, 0.45], cs, sn, TILE, ORIGIN[0], ORIGIN[1], effScale);
        anchors.push([Number(ORIGIN[0].toFixed(2)), Number(ORIGIN[1].toFixed(2))]);
        muzzles.push([Number(mp.x.toFixed(2)), Number(mp.y.toFixed(2))]);
        spades.push([
          [Number(spL.x.toFixed(2)), Number(spL.y.toFixed(2))],
          [Number(spR.x.toFixed(2)), Number(spR.y.toFixed(2))],
        ]);
        boundsAll.push(bounds);
      }
    }
  }

  const widths = boundsAll.map(b => b[2]).filter(w => w > 0);
  const previewWidth = widths.length ? Math.round(widths.reduce((a, b) => a + b, 0) / widths.length) : 136;

  const pngBytes = encodePng(atlasW, atlasH, atlas);
  fs.writeFileSync(new URL('tungsten_rail_model32.png', new URL('assets/cosmetics/heroes/', PROJECT)), pngBytes);

  const meta = {
    version: 2,
    tile: TILE,
    facings: 32,
    poses: 2,
    preview_width: previewWidth,
    anchors,
    muzzles,
    bounds: boundsAll,
    spades,
    triangles: { mobile: meshMobile.faces.length, braced: meshBraced.faces.length },
  };
  fs.writeFileSync(new URL('tungsten_rail_model32.json', new URL('assets/cosmetics/heroes/', PROJECT)), JSON.stringify(meta, null, 2));

  console.log(`[tungsten_model] Baked 2x32 facings (2x SSAA) in ${((Date.now() - t0) / 1000).toFixed(2)}s`);
  console.log(`  tungsten_rail_model32.png: ${(pngBytes.length / 1024).toFixed(1)} KB (${atlasW}x${atlasH}), preview_width=${previewWidth}`);
}
}
