// Hero Peregrine — Polar Cruise Stealth Interceptor (游隼 · 极昼巡航)
// High-detail procedural hard-surface 3D model + GGX PBR 32-facing baker
// sculpted to match: docs/concepts/progression-expansion-2/falcon-polar-v1.png
// Coordinates: X forward (+29 nose), Y left, Z up. Baked in native FALC coordinates.

import fs from 'node:fs';
import { createHash } from 'node:crypto';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh, renderPbr, writePreviewPack,
  add, sub, mul, unit, mix3, clamp, hash, MATERIAL_SHA256,
} from './pbr_mesh_core.mjs';

const output = new URL('../iron_tide/assets/cosmetics/heroes/', import.meta.url);
const S = 4, W = 96, H = 64, OX = 48, OY = 42, FW = W * S, FH = H * S, AW = FW * 8, AH = FH * 4;

// Custom Peregrine PBR palette (clean polar ceramic ivory + stealth navy + muted gold + cyan optics)
const PEREGRINE_MATS = {
  ivory: {
    base: [224, 228, 224], edge: [248, 250, 246],
    metalness: 0.16, roughness: 0.34, texStrength: 0.10,
  },
  ivory_warm: {
    base: [212, 212, 200], edge: [242, 240, 228],
    metalness: 0.20, roughness: 0.38, texStrength: 0.12,
  },
  navy: {
    base: [38, 49, 66], edge: [110, 128, 152],
    metalness: 0.50, roughness: 0.38, texStrength: 0.14, keepNeutral: true,
  },
  navy_dark: {
    base: [22, 30, 44], edge: [72, 86, 108],
    metalness: 0.48, roughness: 0.46, texStrength: 0.12, keepNeutral: true,
  },
  team: {
    // Neutral bright ceramic-white base; peregrine_polar.gdshader recolors via paint_mask.r!
    base: [218, 224, 232], edge: [244, 248, 252],
    metalness: 0.28, roughness: 0.34, texStrength: 0.10, keepNeutral: true,
  },
};

export function buildPeregrineMesh() {
  const m = new PbrMesh();

  // =========================================================================
  // 1. CHISELED STEALTH INTERCEPTOR FUSELAGE (Ivory Composite + Navy Subframe)
  // =========================================================================
  // Lower dark stealth navy underbelly keel
  const keelSections = [
    { x: -24.5, w: 3.4, zBot: 5.0, zTop: 7.4 },
    { x: -16.0, w: 6.8, zBot: 4.4, zTop: 7.8 },
    { x: -4.0,  w: 7.4, zBot: 4.0, zTop: 8.2 },
    { x: 10.0,  w: 5.4, zBot: 4.0, zTop: 7.4 },
    { x: 21.5,  w: 2.8, zBot: 4.0, zTop: 6.0 },
    { x: 29.0,  w: 0.3, zBot: 4.0, zTop: 4.5 },
  ];
  const makeStealthRing = ({ x, w, zBot, zTop }) => {
    const zMid = zBot + (zTop - zBot) * 0.56;
    return [
      [x, 0, zTop],
      [x, w * 0.65, zTop - (zTop - zMid) * 0.35],
      [x, w, zMid],
      [x, w * 0.72, zBot],
      [x, -w * 0.72, zBot],
      [x, -w, zMid],
      [x, -w * 0.65, zTop - (zTop - zMid) * 0.35],
    ];
  };
  m.loftRings(keelSections.map(makeStealthRing), 'navy', {
    hardness: 0.35,
    wearFn: (r, c) => (c === 2 || c === 5 ? 0.65 : 0.18),
  });

  // Upper sculpted ivory-ceramic faceted dorsal spine & stealth nose cone!
  const spineSections = [
    { x: -22.5, w: 3.2, zBot: 7.0, zTop: 10.2 },
    { x: -14.0, w: 5.2, zBot: 7.4, zTop: 11.4 },
    { x: -2.0,  w: 5.0, zBot: 7.8, zTop: 11.6 },
    { x: 11.0,  w: 3.6, zBot: 7.0, zTop: 9.8 },
    { x: 22.0,  w: 2.0, zBot: 5.2, zTop: 7.2 },
    { x: 29.0,  w: 0.15, zBot: 4.1, zTop: 4.4 },
  ];
  m.loftRings(spineSections.map(makeStealthRing), 'ivory', {
    hardness: 0.28,
    wearFn: (r, c) => (c === 0 || c === 1 || c === 6 ? 0.55 : 0.15),
  });

  // Crisp gold & navy armored collar stripes wrapping around the forward stealth nose!
  for (const [nx, nw, nz] of [[19.5, 2.3, 6.8], [23.8, 1.5, 5.7]]) {
    m.chamferBeam([nx, -nw, nz], [nx, nw, nz], 0.34, 0.25, 0.34, 0.25, 'gold', 'brass', [0, 0, 1], 0.8);
  }
  // Dorsal team-color spine identification bar (painted by paint_mask.r!)
  m.bevelPanel([[-16.5, -1.6], [-4.0, -1.6], [-2.8, 1.6], [-16.5, 1.6]], 11.55, 0.32, 'team', 'gold', { bevel: 0.90, wear: 0.55 });
  // Rear dorsal cooling louvers
  for (let i = 0; i < 4; i++) {
    m.chamferBeam([-21.2 + i * 1.15, -1.3, 10.8], [-21.2 + i * 1.15, 1.3, 10.8], 0.26, 0.22, 0.26, 0.22, 'navy_dark', 'steel', [0, 0, 1], 0.6);
  }

  // =========================================================================
  // 2. SLEEK ANGULAR GLASS COCKPIT CANOPY WITH GOLD FRAME
  // =========================================================================
  const canopySections = [
    { x: 0.5,  w: 1.8, zBot: 11.2, zTop: 12.6 },
    { x: 4.2,  w: 3.0, zBot: 10.2, zTop: 13.0 },
    { x: 10.5, w: 2.5, zBot: 9.0,  zTop: 11.7 },
    { x: 16.5, w: 1.5, zBot: 7.4,  zTop: 9.2 },
    { x: 19.8, w: 0.4, zBot: 6.8,  zTop: 7.4 },
  ];
  const makeCanopyRing = ({ x, w, zBot, zTop }) => [
    [x, 0, zTop],
    [x, w * 0.68, zTop - (zTop - zBot) * 0.22],
    [x, w, zBot],
    [x, -w, zBot],
    [x, -w * 0.68, zTop - (zTop - zBot) * 0.22],
  ];
  m.loftRings(canopySections.map(makeCanopyRing), 'glass', {
    hardness: 0.18,
    wearFn: (r, c) => (c === 0 || c === 1 || c === 4 ? 0.55 : 0.12),
  });
  // Canopy structural gold bows & center spine
  for (const [cx, cw, zb, zt] of [[4.5, 3.05, 10.2, 13.05], [10.5, 2.55, 9.0, 11.75], [15.5, 1.75, 7.7, 9.65]]) {
    for (const s of [-1, 1]) {
      m.chamferBeam([cx, 0, zt], [cx, s * cw * 0.70, zt - (zt - zb) * 0.22], 0.24, 0.20, 0.24, 0.20, 'gold', 'brass', [1, 0, 0], 0.85);
      m.chamferBeam([cx, s * cw * 0.70, zt - (zt - zb) * 0.22], [cx, s * cw, zb], 0.24, 0.20, 0.24, 0.20, 'gold', 'brass', [1, 0, 0], 0.85);
    }
  }
  m.chamferBeam([0.8, 0, 12.6], [4.5, 0, 13.05], 0.26, 0.22, 0.26, 0.22, 'ivory', 'gold', [0, 0, 1], 0.8);
  m.chamferBeam([4.5, 0, 13.05], [16.5, 0, 9.25], 0.24, 0.20, 0.20, 0.18, 'gold', 'brass', [0, 0, 1], 0.85);

  // =========================================================================
  // 3. SWEPT STEALTH WINGS, DORSAL ANGULAR TURBINE NACELLES & TWIN CANTED FINS
  // =========================================================================
  for (const side of [-1, 1]) {
    const mirror = pts => pts.map(([x, y]) => [x, y * side]);

    // Swept main wing base (dark navy composite understructure) + layered ivory ceramic upper armor!
    m.bevelPanel(mirror([[9.5, 3.6], [-5.5, 25.8], [-17.5, 27.2], [-15.8, 14.2], [-22.5, 6.8], [-11.5, 3.6]]), 5.8, 1.45, 'navy', 'navy_dark', { bevel: 0.94, wear: 0.65 });
    m.bevelPanel(mirror([[7.8, 4.6], [-5.2, 23.8], [-15.2, 25.2], [-13.6, 13.8], [-18.5, 7.6], [-9.2, 4.6]]), 7.25, 0.62, 'ivory', 'gold', { bevel: 0.93, wear: 0.72 });
    // Secondary stepped ivory wing panel with crisp seam separation
    m.bevelPanel(mirror([[2.5, 6.5], [-4.8, 18.8], [-12.0, 20.0], [-10.5, 11.2], [-4.2, 6.5]]), 7.85, 0.28, 'ivory_warm', 'navy', { bevel: 0.94, wear: 0.52 });

    // Owner team-color wing chevron stripe (remapped cleanly via paint_mask.r!)
    m.bevelPanel(mirror([[-5.8, 24.4], [-14.8, 25.4], [-13.8, 20.8], [-4.4, 19.6]]), 7.90, 0.22, 'team', 'gold', { bevel: 0.94, wear: 0.50 });

    // Iconic dark stealth falcon wing-emblem chevron (matches falcon-polar-v1.png!)
    m.bevelPanel(mirror([[-2.2, 12.6], [-6.8, 18.5], [-10.4, 18.8], [-7.2, 14.8], [-11.4, 14.5], [-8.8, 11.5]]), 8.15, 0.14, 'navy_dark', 'navy', { bevel: 0.95, wear: 0.35 });
    // Crisp glowing cyan wing leading-edge tactical strip & wingtip nav beacon!
    m.chamferBeam([2.2, side * 12.2, 7.5], [-3.8, side * 20.8, 7.5], 0.36, 0.22, 0.32, 0.20, 'optic', 'optic', [0, 0, 1], 0.0);
    m.chamferBeam([-13.5, side * 25.6, 7.6], [-16.6, side * 26.2, 7.6], 0.45, 0.28, 0.40, 0.25, 'optic_core', 'optic', [0, 0, 1], 0.0);
    // Forward shoulder cyan optical sensor
    m.chamferBeam([2.5, side * 4.9, 8.6], [7.2, side * 3.8, 8.0], 0.28, 0.20, 0.24, 0.18, 'optic', 'navy', [0, 0, 1], 0.0);

    // Swept rear horizontal tailplanes (gold-edged ivory over navy)
    m.bevelPanel(mirror([[-14.5, 10.5], [-22.5, 19.8], [-27.2, 18.6], [-23.8, 8.2]]), 5.0, 1.15, 'ivory', 'gold', { bevel: 0.92, wear: 0.72 });

    // --- TWIN ANGULAR STEALTH DORSAL TURBINE NACELLES (replaces old round tubes!) ---
    // Rectangular/hexagonal stealth cowling with gold intake lip & horizontal glowing cyan plasma slats!
    const ny = side * 8.2;
    const nacSections = [
      { x: -23.0, w: 3.1, zBot: 7.4, zTop: 12.2 },
      { x: -17.5, w: 4.1, zBot: 7.6, zTop: 14.2 },
      { x: -4.0,  w: 4.1, zBot: 7.8, zTop: 14.4 },
      { x: 1.5,   w: 3.6, zBot: 8.0, zTop: 13.6 },
    ];
    const nacRings = nacSections.map(({ x, w, zBot, zTop }) => {
      const zm = (zBot + zTop) * 0.52;
      return [
        [x, ny - w * 0.65, zTop], [x, ny + w * 0.65, zTop],
        [x, ny + w, zm], [x, ny + w * 0.78, zBot],
        [x, ny - w * 0.78, zBot], [x, ny - w, zm],
      ];
    });
    m.loftRings(nacRings, 'ivory', {
      hardness: 0.32,
      wearFn: (r, c) => (c === 0 || c === 1 ? 0.62 : 0.18),
    });
    // Heavy navy armored side cheek along outer nacelle flank
    m.bevelPanel([[ -19.5, ny + side * 2.2 ], [ -2.5, ny + side * 2.2 ], [ -2.5, ny + side * 4.3 ], [ -19.5, ny + side * 4.3 ]], 8.6, 3.8, 'navy', 'navy_dark', { bevel: 0.92, wear: 0.6 });
    // Iconic gold hexagonal intake collar frame + recessed dark cavity + 3 glowing cyan plasma intake slats!
    m.chamferBeam([1.2, ny - 3.4, 13.5], [1.2, ny + 3.4, 13.5], 0.55, 0.45, 0.55, 0.45, 'gold', 'brass', [0, 0, 1], 0.88);
    m.chamferBeam([1.2, ny - 3.4, 8.2],  [1.2, ny + 3.4, 8.2],  0.55, 0.45, 0.55, 0.45, 'gold', 'brass', [0, 0, 1], 0.88);
    m.chamferBeam([1.2, ny - 3.4, 8.2],  [1.2, ny - 3.4, 13.5], 0.55, 0.45, 0.55, 0.45, 'gold', 'brass', [1, 0, 0], 0.88);
    m.chamferBeam([1.2, ny + 3.4, 8.2],  [1.2, ny + 3.4, 13.5], 0.55, 0.45, 0.55, 0.45, 'gold', 'brass', [1, 0, 0], 0.88);
    // Dark recessed intake core + 3 bright glowing cyan horizontal plasma slats (signature concept look!)
    m.cylinder([0.8, ny, 10.9], [1.3, ny, 10.9], 2.75, 2.70, 'navy_dark', 12, false, true);
    for (const sz of [9.6, 10.9, 12.2]) {
      m.chamferBeam([1.4, ny - 2.2, sz], [1.4, ny + 2.2, sz], 0.34, 0.26, 0.34, 0.26, 'optic_core', 'optic', [0, 0, 1], 0.0);
    }
    // Top dorsal gold-trimmed turbine access hatch & cooling vents
    m.bevelPanel([[-15.5, ny - 2.0], [-5.0, ny - 2.0], [-5.0, ny + 2.0], [-15.5, ny + 2.0]], 14.3, 0.38, 'navy', 'gold', { bevel: 0.90, wear: 0.72 });
    for (let j = 0; j < 5; j++) {
      m.chamferBeam([-14.2 + j * 1.9, ny - 1.3, 14.78], [-14.2 + j * 1.9, ny + 1.3, 14.78], 0.24, 0.16, 0.24, 0.16, 'navy_dark', 'steel', [0, 0, 1], 0.5);
    }
    // Rear vectoring exhaust thruster nozzle with glowing cyan afterburner ring!
    m.cylinder([-22.6, ny, 9.8], [-24.4, ny, 9.8], 2.95, 2.35, 'gunmetal', 16, false, true, 0.22);
    m.cylinder([-24.2, ny, 9.8], [-24.6, ny, 9.8], 1.85, 1.75, 'optic', 14, false, true);
    m.cylinder([-24.5, ny, 9.8], [-24.75, ny, 9.8], 1.05, 0.95, 'optic_core', 12, false, true);

    // --- TWIN BROAD CANTED STEALTH VERTICAL TAIL FINS (ivory both sides + gold edge & cyan spine slit!) ---
    m.curvedArmorPlate(4, 3, (u, v) => {
      const x = -22.8 + u * 10.5 - v * 5.2;
      const z = 11.2 + v * 10.6;
      const y = side * (9.6 + v * 4.4);
      return [x, y, z];
    }, 1.15, 'ivory', 'gold', 'ivory_warm', {
      bevelInset: 0.12, edgeWear: 0.78, hardness: 0.24, outwardHint: [0, side, 0.3],
    });
    // Team-color insignia strip on vertical tail fin
    m.curvedArmorPlate(2, 2, (u, v) => {
      const x = -22.2 + u * 5.2 - v * 2.4;
      const z = 14.8 + v * 5.2;
      const y = side * (11.2 + v * 2.15 + 0.18);
      return [x, y, z];
    }, 0.22, 'team', 'gold', 'navy', {
      bevelInset: 0.08, edgeWear: 0.5, hardness: 0.2, outwardHint: [0, side, 0.3],
    });
    // Glowing cyan leading-edge sensor slit on tail fin
    m.chamferBeam([-13.2, side * 10.2, 12.6], [-17.4, side * 13.6, 20.6], 0.34, 0.24, 0.28, 0.20, 'optic', 'navy', [1, 0, 0], 0.0);

    // --- DUAL UNDERWING MISSILE CLUSTERS (Gold-collared stealth missiles!) ---
    for (const my of [12.8, 17.6]) {
      m.chamferBeam([-10.5, side * my, 5.8], [0.5, side * my, 5.8], 0.65, 1.35, 0.65, 1.35, 'navy', 'gold', [0, 0, 1], 0.7);
      m.cylinder([-12.5, side * my, 3.6], [2.2, side * my, 3.6], 1.05, 1.02, 'ivory_warm', 10, true, true, 0.16);
      m.cylinder([2.0, side * my, 3.6], [6.6, side * my, 3.6], 0.98, 0.18, 'navy', 10, false, true);
      m.cylinder([-5.5, side * my, 3.6], [-3.8, side * my, 3.6], 1.15, 1.15, 'gold', 10, true, true, 0.2);
      m.cylinder([-10.2, side * my, 3.6], [-8.8, side * my, 3.6], 1.12, 1.12, 'team', 10, true, true);
    }
  }

  return m;
}

// Rasterize exact paint_mask (R=team, B=emission) matching peregrine_polar.gdshader
function renderPeregrineMask(mesh, facing) {
  const az = Math.PI / 4 - (facing * Math.PI) / 16;
  const c = Math.cos(az), s = Math.sin(az), ce = Math.sqrt(0.75);
  const project = p => ({
    x: (OX - p[0] * s + p[1] * c) * S,
    y: (OY + (p[0] * c + p[1] * s) * 0.5 - p[2] * ce) * S,
    d: (p[0] * c + p[1] * s) * ce + p[2] * 0.5,
  });
  const edge = (a, b, x, y) => (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x);
  const MW = FW * 2, MH = FH * 2;
  const maskHi = new Uint8Array(MW * MH * 4);
  const depth = new Float32Array(MW * MH).fill(-Infinity);

  for (const f of mesh.faces) {
    let a = project(f.p[0]), b = project(f.p[1]), d = project(f.p[2]);
    a.x *= 2; a.y *= 2; b.x *= 2; b.y *= 2; d.x *= 2; d.y *= 2;
    let area = edge(a, b, d.x, d.y);
    if (area < 0) { const t = b; b = d; d = t; area = -area; }
    if (area < 0.002) continue;
    const invA = 1 / area;
    const isTeam = f.material === 'team';
    const isLamp = f.material === 'optic' || f.material === 'optic_core';
    const y0 = Math.max(0, Math.floor(Math.min(a.y, b.y, d.y)));
    const y1 = Math.min(MH, Math.ceil(Math.max(a.y, b.y, d.y)));
    const x0 = Math.max(0, Math.floor(Math.min(a.x, b.x, d.x)));
    const x1 = Math.min(MW, Math.ceil(Math.max(a.x, b.x, d.x)));
    for (let y = y0; y < y1; y++) {
      const py = y + 0.5;
      for (let x = x0; x < x1; x++) {
        const px = x + 0.5;
        const A = edge(b, d, px, py) * invA;
        if (A < 0) continue;
        const B = edge(d, a, px, py) * invA;
        if (B < 0) continue;
        const C = 1 - A - B;
        if (C < 0) continue;
        const z = A * a.d + B * b.d + C * d.d;
        const k = y * MW + x;
        if (z < depth[k]) continue;
        depth[k] = z;
        const at = k * 4;
        maskHi[at] = isTeam ? 255 : 0;
        maskHi[at + 1] = 0;
        maskHi[at + 2] = isLamp ? 255 : 0;
        maskHi[at + 3] = 255;
      }
    }
  }

  const localMask = new Uint8Array(FW * FH * 4);
  for (let y = 0; y < FH; y++) {
    for (let x = 0; x < FW; x++) {
      let covered = 0, tm = 0, em = 0;
      for (let dy = 0; dy < 2; dy++) {
        for (let dx = 0; dx < 2; dx++) {
          const k = ((y * 2 + dy) * MW + x * 2 + dx) * 4;
          if (maskHi[k + 3]) { covered++; tm += maskHi[k]; em += maskHi[k + 2]; }
        }
      }
      if (covered) {
        const o = (y * FW + x) * 4;
        localMask[o] = Math.round(tm / covered);
        localMask[o + 1] = 0;
        localMask[o + 2] = Math.round(em / covered);
        localMask[o + 3] = Math.round((covered / 4) * 255);
      }
    }
  }
  return localMask;
}

export function bakePeregrineAtlas() {
  const mesh = buildPeregrineMesh();
  const atlas = new Uint8Array(AW * AH * 4);
  const mask = new Uint8Array(AW * AH * 4);
  const manifest = {
    format: 1,
    facings: 32,
    columns: 8,
    tile: [FW, FH],
    scale: S,
    origin: [OX * S, OY * S],
    source: 'authored mesh in FALC model coordinates, RA2 orthographic camera',
    revision: 'detail-20261118',
    supersampling: 2,
    material_sha256: MATERIAL_SHA256,
    inputs: {
      vxl: '1594b9766bf624bffc75887fa5cef70029b63882cf057572a31e19848c1f1d1c',
      hva: 'b73a3390ffcd11c0755fc23135b12b0df8203444cd1dbb04211bdcab0667cc4e',
    },
    triangles: mesh.faces.length,
    bounds: [],
    muzzles: [],
    engines: [],
    frame_hashes: [],
  };

  for (let facing = 0; facing < 32; facing++) {
    const az = Math.PI / 4 - (facing * Math.PI) / 16;
    const c = Math.cos(az), s = Math.sin(az), ce = Math.sqrt(0.75);
    const project = p => [(OX - p[0] * s + p[1] * c) * S, (OY + (p[0] * c + p[1] * s) * 0.5 - p[2] * ce) * S];

    // Generic camera frame (12 - facing + 32) % 32 matches native RA2 FALC projection!
    const square = renderPbr(mesh, (12 - facing + 32) % 32, 128 * S, [OX, OY], 1.0, {
      ss: 2, smScale: 5.8, materials: PEREGRINE_MATS, allowClip: true,
    });
    const tileRgba = new Uint8Array(FW * FH * 4);
    for (let y = 0; y < FH; y++) {
      tileRgba.set(square.rgba.subarray(y * 128 * S * 4, (y * 128 * S + FW) * 4), y * FW * 4);
    }
    const localMask = renderPeregrineMask(mesh, facing);

    let minX = FW, minY = FH, maxX = 0, maxY = 0;
    for (let y = 0; y < FH; y++) {
      for (let x = 0; x < FW; x++) {
        const i = (y * FW + x) * 4;
        if (tileRgba[i + 3]) {
          if (x < minX) minX = x; if (y < minY) minY = y;
          if (x > maxX) maxX = x; if (y > maxY) maxY = y;
        }
        const dest = ((Math.floor(facing / 8) * FH + y) * AW + (facing % 8) * FW + x) * 4;
        atlas.set(tileRgba.subarray(i, i + 4), dest);
        mask.set(localMask.subarray(i, i + 4), dest);
      }
    }
    if (minX <= 1 || minY <= 1 || maxX >= FW - 2 || maxY >= FH - 2) {
      throw new Error(`Clipped Peregrine frame ${facing}: [${minX}, ${minY}, ${maxX}, ${maxY}]`);
    }
    manifest.bounds.push([minX, minY, maxX - minX + 1, maxY - minY + 1]);
    manifest.muzzles.push(project([29, 0, 4]));
    manifest.engines.push([-1, 1].map(side => project([-9, side * 8, 6])));
    manifest.frame_hashes.push(hash(tileRgba));
  }

  if (new Set(manifest.frame_hashes).size !== 32) throw new Error('Duplicate Peregrine directions');
  fs.mkdirSync(output, { recursive: true });
  const bodyPng = encodePng(AW, AH, atlas);
  const maskPng = encodePng(AW, AH, mask);
  fs.writeFileSync(new URL('peregrine_polar_32.png', output), bodyPng);
  fs.writeFileSync(new URL('peregrine_polar_32_mask.png', output), maskPng);
  fs.writeFileSync(new URL('peregrine_polar_32.json', output), JSON.stringify(manifest, null, 2) + '\n');
  console.log(JSON.stringify({
    stem: 'peregrine_polar_32',
    triangles: mesh.faces.length,
    bodyBytes: bodyPng.length,
    maskBytes: maskPng.length,
    totalBytes: bodyPng.length + maskPng.length,
    under1_5MB: bodyPng.length + maskPng.length < 1500000,
  }));
}

if (process.argv.includes('--preview')) {
  const outDir = process.argv[process.argv.indexOf('--preview') + 1] || '.';
  writePreviewPack(() => buildPeregrineMesh(), outDir, 'peregrine_pbr', {
    modelScale: 1.55, origin: [64, 86], heroFrame: 4, heroOrigin: [64, 84], heroScale: 1.65,
    materials: PEREGRINE_MATS,
  });
} else {
  bakePeregrineAtlas();
}
