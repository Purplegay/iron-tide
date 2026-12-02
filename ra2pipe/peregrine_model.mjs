// Hero Peregrine — Polar Cruise Stealth Interceptor (游隼 · 极昼巡航)
// High-precision procedural hard-surface 3D model + GGX PBR 32-facing 6x HD baker (576x384, 2x SSAA)
// Faithfully sculpted to match: docs/concepts/progression-expansion-2/falcon-polar-v1.png
// Coordinates: X forward (+29 nose), Y left, Z up. Baked in native FALC coordinates.

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh, renderPbr, writePreviewPack, loadAiTexture,
  clamp, hash, MATERIAL_SHA256,
} from './pbr_mesh_core.mjs';

const output = new URL('../iron_tide/assets/cosmetics/heroes/', import.meta.url);
const TACTICAL_TEX = loadAiTexture(path.join(path.dirname(fileURLToPath(import.meta.url)), 'textures/tactical_composite_armor_tex.png'));
// 6x RA3-grade HD detail: 576x384 per frame (2x SSAA = 1152x768 internal), 4608x1536 atlas
const S = 6, W = 96, H = 64, OX = 48, OY = 42, FW = W * S, FH = H * S, AW = FW * 8, AH = FH * 4;

// Refined Polar-Cruise PBR palette: crisp snow-ceramic ivory, deep aerospace slate-navy,
// luminous true champagne gold (no greenish ACES cast!), dark gunmetal turbines, electric ice-cyan plasma.
export const PEREGRINE_MATS = {
  ivory: {
    base: [232, 234, 232], edge: [255, 255, 255],
    metalness: 0.28, roughness: 0.22, clearcoat: 0.88, aiTex: 0.78, bump: 0.30, texScale: 24.0, keepNeutral: true,
  },
  ivory_warm: {
    base: [212, 210, 204], edge: [248, 246, 240],
    metalness: 0.32, roughness: 0.26, clearcoat: 0.72, aiTex: 0.72, bump: 0.26, texScale: 24.0,
  },
  navy: {
    base: [32, 42, 60], edge: [118, 138, 170],
    metalness: 0.68, roughness: 0.26, clearcoat: 0.68, aiTex: 0.62, bump: 0.24, texScale: 22.0, keepNeutral: true,
  },
  navy_dark: {
    base: [18, 24, 36], edge: [76, 92, 120],
    metalness: 0.64, roughness: 0.34, clearcoat: 0.46, aiTex: 0.50, bump: 0.18, texScale: 22.0, keepNeutral: true,
  },
  gunmetal: {
    base: [46, 52, 62], edge: [148, 158, 172],
    metalness: 0.88, roughness: 0.24, clearcoat: 0.64, aiTex: 0.46, bump: 0.18, texScale: 20.0, keepNeutral: true,
  },
  gold: {
    // Warm luminous champagne gold with unclipped warm red so ACES renders radiant gold, never olive!
    base: [238, 184, 82], edge: [255, 234, 152],
    metalness: 0.92, roughness: 0.16, clearcoat: 0.90, aiTex: 0.28, bump: 0.12, texScale: 20.0, warmMetal: true, maxR: 255,
  },
  gold_dark: {
    base: [186, 138, 54], edge: [242, 200, 108],
    metalness: 0.88, roughness: 0.22, clearcoat: 0.72, aiTex: 0.32, bump: 0.14, texScale: 20.0, warmMetal: true, maxR: 245,
  },
  steel: {
    base: [138, 146, 158], edge: [238, 246, 255],
    metalness: 0.94, roughness: 0.16, clearcoat: 0.80, aiTex: 0.36, bump: 0.14, texScale: 20.0, keepNeutral: true,
  },
  glass: {
    base: [20, 86, 142], edge: [176, 238, 255],
    metalness: 0.32, roughness: 0.05, clearcoat: 1.0, lens: true,
  },
  team: {
    // Clean neutral aerospace ceramic base; peregrine_polar.gdshader tints via paint_mask.r!
    base: [220, 226, 234], edge: [252, 254, 255],
    metalness: 0.36, roughness: 0.24, clearcoat: 0.80, aiTex: 0.64, bump: 0.24, texScale: 24.0, keepNeutral: true,
  },
};

const PEREGRINE_RENDER_OPTS = {
  ss: 2,
  smScale: 6.2,
  materials: PEREGRINE_MATS,
  aiTex: TACTICAL_TEX,
  aces: true,
  allowClip: true,
  bounceLights: [
    // Crisp ice-cyan plasma bounce from twin dorsal intake grilles onto fuselage & nacelles
    { pos: [2.0, 6.2, 10.6], color: [0.16, 0.82, 1.0], radius: 9.0, strength: 0.36 },
    { pos: [2.0, -6.2, 10.6], color: [0.16, 0.82, 1.0], radius: 9.0, strength: 0.36 },
    // Rear turbine cyan afterburner reflection onto twin fins
    { pos: [-20.0, 0, 8.6], color: [0.18, 0.80, 1.0], radius: 10.5, strength: 0.34 },
  ],
};

export function buildPeregrineMesh() {
  const m = new PbrMesh();

  // =========================================================================
  // 1. SLEEK ARROWHEAD STEALTH FUSELAGE (Elongated, Razor-Sharp Diamond Profile)
  // =========================================================================
  // Lower sculpted deep-navy stealth keel (sleek, tucked belly with sharp chines)
  const keelSections = [
    { x: -24.0, w: 3.0, zBot: 5.2, zTop: 7.4 },
    { x: -16.5, w: 5.8, zBot: 4.5, zTop: 8.0 },
    { x: -6.0,  w: 6.4, zBot: 4.1, zTop: 8.2 },
    { x: 5.0,   w: 5.6, zBot: 4.1, zTop: 7.8 },
    { x: 14.5,  w: 3.9, zBot: 4.1, zTop: 6.8 },
    { x: 22.0,  w: 2.1, zBot: 4.0, zTop: 5.7 },
    { x: 27.2,  w: 0.85, zBot: 4.0, zTop: 4.7 },
    { x: 29.0,  w: 0.18, zBot: 4.0, zTop: 4.28 },
  ];
  const makeStealthChine = ({ x, w, zBot, zTop }) => {
    const zMid = zBot + (zTop - zBot) * 0.54;
    const zUp = zMid + (zTop - zMid) * 0.52;
    return [
      [x, 0, zTop],
      [x, w * 0.48, zUp],
      [x, w * 0.86, zMid + 0.35],
      [x, w, zMid],
      [x, w * 0.78, zBot + 0.55],
      [x, w * 0.42, zBot],
      [x, -w * 0.42, zBot],
      [x, -w * 0.78, zBot + 0.55],
      [x, -w, zMid],
      [x, -w * 0.86, zMid + 0.35],
      [x, -w * 0.48, zUp],
    ];
  };
  m.loftRings(keelSections.map(makeStealthChine), 'navy', {
    hardness: 0.34,
    wearFn: (r, c) => (c === 3 || c === 8 ? 0.65 : 0.14),
  });

  // Upper chiseled Polar-Ivory dorsal fuselage fairing & razor nose cone!
  const spineSections = [
    { x: -23.0, w: 2.6, zBot: 7.2, zTop: 9.8 },
    { x: -14.0, w: 4.6, zBot: 7.5, zTop: 10.9 },
    { x: -3.5,  w: 4.8, zBot: 7.6, zTop: 11.2 },
    { x: 5.5,   w: 4.2, zBot: 7.4, zTop: 10.4 },
    { x: 14.0,  w: 3.1, zBot: 6.4, zTop: 8.8 },
    { x: 21.5,  w: 1.85, zBot: 5.2, zTop: 6.9 },
    { x: 26.8,  w: 0.72, zBot: 4.35, zTop: 5.05 },
    { x: 29.0,  w: 0.14, zBot: 4.05, zTop: 4.30 },
  ];
  m.loftRings(spineSections.map(makeStealthChine), 'ivory', {
    hardness: 0.24,
    wearFn: (r, c) => (c === 0 || c === 1 || c === 10 ? 0.52 : 0.12),
  });

  // Sculpted armor step panels along dorsal spine (breaks up flat surfaces into crisp aerospace plates!)
  m.bevelPanel([[-13.5, -2.5], [-4.5, -2.8], [-3.2, -1.6], [-3.2, 1.6], [-4.5, 2.8], [-13.5, 2.5]], 10.95, 0.42, 'ivory', 'gold', { bevel: 0.90, wear: 0.65 });
  // Refined dorsal team-color stripe integrated cleanly along spine centerline
  m.bevelPanel([[-12.6, -1.25], [-4.8, -1.35], [-4.8, 1.35], [-12.6, 1.25]], 11.35, 0.20, 'team', 'gold', { bevel: 0.92, wear: 0.45 });
  // Forward nose gold precision bands + dark sensor slits + metallic pitot probe
  for (const [nx, nw, nz] of [[18.8, 2.15, 7.2], [23.6, 1.32, 5.85]]) {
    m.chamferBeam([nx, -nw, nz], [nx, nw, nz], 0.30, 0.22, 0.30, 0.22, 'gold', 'gold_dark', [0, 0, 1], 0.85);
  }
  m.chamferBeam([20.2, 0, 7.15], [27.4, 0, 4.95], 0.22, 0.18, 0.14, 0.14, 'navy_dark', 'steel', [0, 0, 1], 0.6);
  // Chin electro-optical cyan sensor bar & recessed belly seam
  m.chamferBeam([17.5, -1.1, 4.15], [21.5, -0.7, 4.05], 0.28, 0.20, 0.24, 0.18, 'optic', 'navy', [0, 0, 1], 0.0);
  m.chamferBeam([17.5,  1.1, 4.15], [21.5,  0.7, 4.05], 0.28, 0.20, 0.24, 0.18, 'optic', 'navy', [0, 0, 1], 0.0);
  m.cylinder([28.4, 0, 4.18], [29.4, 0, 4.18], 0.18, 0.06, 'steel', 10, false, true);

  // Rear dorsal cooling louvers (between twin nacelles) + sleek center exhaust tailcone
  for (let i = 0; i < 8; i++) {
    m.chamferBeam([-21.6 + i * 0.95, -1.65, 10.35], [-21.6 + i * 0.95, 1.65, 10.35], 0.22, 0.18, 0.22, 0.18, 'navy_dark', 'steel', [0, 0, 1], 0.65);
  }
  m.bevelPanel([[-24.5, -1.8], [-21.2, -2.2], [-21.2, 2.2], [-24.5, 1.8]], 8.4, 1.35, 'navy', 'gold', { bevel: 0.90, wear: 0.70 });

  // =========================================================================
  // 2. SLEEK ELONGATED DOUBLE-BUBBLE BLUE GLASS CANOPY WITH CHAMPAGNE GOLD BOWS
  // =========================================================================
  const canopySections = [
    { x: 1.5,  w: 1.65, zBot: 10.5, zTop: 11.7 },
    { x: 4.8,  w: 2.65, zBot: 9.8,  zTop: 12.65 },
    { x: 9.2,  w: 2.55, zBot: 9.0,  zTop: 12.35 },
    { x: 13.8, w: 2.10, zBot: 8.1,  zTop: 11.05 },
    { x: 18.2, w: 1.42, zBot: 7.1,  zTop: 9.25 },
    { x: 21.4, w: 0.55, zBot: 6.45, zTop: 7.35 },
  ];
  const makeCanopyRing = ({ x, w, zBot, zTop }) => {
    const h = zTop - zBot;
    return [
      [x, 0, zTop],
      [x, w * 0.46, zBot + h * 0.88],
      [x, w * 0.82, zBot + h * 0.52],
      [x, w, zBot],
      [x, -w, zBot],
      [x, -w * 0.82, zBot + h * 0.52],
      [x, -w * 0.46, zBot + h * 0.88],
    ];
  };
  m.loftRings(canopySections.map(makeCanopyRing), 'glass', {
    hardness: 0.12,
    wearFn: (r, c) => (c === 0 || c === 1 || c === 6 ? 0.50 : 0.10),
  });
  // Crisp tapered champagne-gold canopy frame ribs & heavy armored rear canopy turtledeck
  for (const [cx, cw, zb, zt] of [
    [4.8, 2.70, 9.8, 12.70],
    [9.4, 2.60, 9.0, 12.40],
    [14.0, 2.15, 8.1, 11.10],
    [18.0, 1.48, 7.15, 9.30],
  ]) {
    const h = zt - zb;
    for (const s of [-1, 1]) {
      m.chamferBeam([cx, 0, zt], [cx, s * cw * 0.50, zb + h * 0.88], 0.20, 0.18, 0.20, 0.18, 'gold', 'gold_dark', [1, 0, 0], 0.90);
      m.chamferBeam([cx, s * cw * 0.50, zb + h * 0.88], [cx, s * cw * 0.85, zb + h * 0.50], 0.20, 0.18, 0.20, 0.18, 'gold', 'gold_dark', [1, 0, 0], 0.90);
      m.chamferBeam([cx, s * cw * 0.85, zb + h * 0.50], [cx, s * cw, zb], 0.20, 0.18, 0.20, 0.18, 'gold', 'gold_dark', [1, 0, 0], 0.90);
    }
  }
  // Canopy sill rails & dorsal spine frame
  m.chamferBeam([1.5, 0, 11.75], [4.8, 0, 12.70], 0.28, 0.22, 0.26, 0.20, 'ivory', 'gold', [0, 0, 1], 0.85);
  m.chamferBeam([4.8, 0, 12.70], [18.2, 0, 9.30], 0.22, 0.18, 0.18, 0.16, 'gold', 'gold_dark', [0, 0, 1], 0.90);
  for (const s of [-1, 1]) {
    m.chamferBeam([4.5, s * 2.75, 9.75], [18.2, s * 1.50, 7.10], 0.24, 0.22, 0.20, 0.18, 'gold', 'gold_dark', [0, 0, 1], 0.88);
  }

  // =========================================================================
  // 3. SYMMETRIC LERX CHEEKS, RAZOR SWEPT WINGS, TUCKED NACELLES & TALL FINS
  // =========================================================================
  for (const side of [-1, 1]) {
    const mirror = pts => pts.map(([x, y]) => [x, y * side]);

    // --- A. STEPPED AEROSPACE LERX SHOULDER CHEEKS (Signature Concept Art Detail!) ---
    m.bevelPanel(mirror([[15.5, 2.4], [6.5, 6.2], [-2.5, 6.6], [1.5, 3.6], [11.5, 2.0]]), 6.8, 1.55, 'navy', 'navy_dark', { bevel: 0.92, wear: 0.65 });
    m.bevelPanel(mirror([[14.2, 2.7], [6.8, 5.4], [0.5, 5.6], [3.5, 3.5], [11.2, 2.2]]), 8.32, 0.42, 'ivory', 'gold', { bevel: 0.91, wear: 0.78 });
    // Glowing cyan forward cheek intake slit & gold shoulder trim bar
    m.chamferBeam([12.2, side * 4.4, 7.6], [7.2, side * 5.8, 7.8], 0.28, 0.20, 0.28, 0.20, 'gold', 'gold_dark', [0, 0, 1], 0.88);
    m.chamferBeam([10.5, side * 4.8, 7.1], [6.6, side * 5.9, 7.2], 0.24, 0.18, 0.24, 0.18, 'optic_core', 'optic', [0, 0, 1], 0.0);
    // Lower side maneuvering thruster glow pod
    m.chamferBeam([4.2, side * 6.4, 5.6], [0.8, side * 6.6, 5.6], 0.42, 0.34, 0.38, 0.30, 'navy_dark', 'gold', [0, 0, 1], 0.7);
    m.chamferBeam([4.4, side * 6.5, 5.6], [2.4, side * 6.7, 5.6], 0.22, 0.18, 0.20, 0.16, 'optic', 'optic_core', [0, 0, 1], 0.0);

    // --- B. RAZOR-THIN SWEPT TRAPEZOIDAL STEALTH WINGS (Crisp Ivory + Gold Tips + Falcon Insignia) ---
    // Structural dark-navy stealth wing core (thinner, wider, sleeker sweep!)
    m.bevelPanel(mirror([[9.2, 4.4], [-3.2, 24.8], [-11.8, 26.8], [-15.8, 24.4], [-13.6, 12.2], [-17.5, 5.2], [-8.5, 4.4]]), 6.0, 1.15, 'navy', 'navy_dark', { bevel: 0.94, wear: 0.62 });
    // Primary Polar-Ivory ceramic upper wing skin (cleanly recessed seam margins!)
    m.bevelPanel(mirror([[7.6, 5.4], [-3.4, 23.2], [-10.8, 24.9], [-14.2, 22.8], [-12.2, 12.0], [-14.5, 6.2], [-7.6, 5.4]]), 7.12, 0.56, 'ivory', 'ivory_warm', { bevel: 0.94, wear: 0.60 });
    // Stepped inner wing armor fairing plate
    m.bevelPanel(mirror([[4.2, 6.2], [-2.8, 17.6], [-9.2, 18.8], [-10.5, 11.4], [-5.2, 6.2]]), 7.66, 0.22, 'ivory_warm', 'navy', { bevel: 0.95, wear: 0.45 });
    // Trailing-edge flaperon & outboard aileron panels (crisp aerospace panel break!)
    m.bevelPanel(mirror([[-11.6, 12.4], [-13.6, 22.2], [-15.4, 22.8], [-13.4, 12.4]]), 6.85, 0.36, 'ivory_warm', 'navy_dark', { bevel: 0.94, wear: 0.58 });
    // Signature Champagne-Gold Wingtip Cap & Leading-Edge Accent Bar!
    m.bevelPanel(mirror([[-3.2, 23.0], [-11.2, 25.2], [-15.4, 24.2], [-13.8, 21.8], [-4.8, 20.8]]), 7.45, 0.36, 'gold', 'gold_dark', { bevel: 0.92, wear: 0.85 });
    // Integrated owner team-color tactical band nestled neatly beside the gold wingtip (no floating blue tape!)
    m.bevelPanel(mirror([[-4.8, 21.0], [-13.4, 22.0], [-12.6, 18.8], [-3.8, 17.8]]), 7.70, 0.20, 'team', 'gold', { bevel: 0.94, wear: 0.48 });

    // Sculpted Multi-Feather Deep-Navy Falcon Wing Emblem (matches falcon-polar-v1.png!)
    m.bevelPanel(mirror([[-1.6, 10.6], [-4.2, 15.8], [-6.6, 16.2], [-5.0, 12.8], [-7.8, 13.8], [-9.2, 13.6], [-6.8, 10.8], [-9.6, 11.2], [-7.4, 9.2]]), 7.88, 0.14, 'navy_dark', 'navy', { bevel: 0.95, wear: 0.30 });

    // Glowing ice-cyan wing leading-edge optical bar + wingtip nav crystal
    m.chamferBeam([2.6, side * 12.0, 7.2], [-2.2, side * 19.6, 7.2], 0.32, 0.20, 0.28, 0.18, 'optic_core', 'optic', [0, 0, 1], 0.0);
    m.chamferBeam([-9.4, side * 25.0, 7.35], [-13.2, side * 25.5, 7.35], 0.36, 0.24, 0.32, 0.22, 'optic_core', 'optic', [0, 0, 1], 0.0);
    // 6 crisp flush titanium wing fasteners
    for (const [bx, by] of [[3.0, 9.0], [0.2, 13.2], [-2.5, 17.2], [-6.8, 10.8], [-9.2, 15.2], [-11.2, 19.2]]) {
      m.cylinder([bx, side * by, 7.72], [bx, side * by, 7.98], 0.20, 0.16, 'steel', 8, false, true);
    }

    // --- C. SLEEK TUCKED TWIN STEALTH TURBINE NACELLES (No More Boxy White Pipes!) ---
    // Tucked tight against rear spine (ny = 6.6) with dramatic tapered profile & exposed gunmetal turbine rear!
    const ny = side * 6.6;
    const nacSections = [
      { x: -17.0, w: 2.8, zBot: 7.4, zTop: 11.4 },
      { x: -12.5, w: 3.3, zBot: 7.6, zTop: 12.8 },
      { x: -5.5,  w: 3.4, zBot: 7.8, zTop: 13.2 },
      { x: -0.5,  w: 3.1, zBot: 8.0, zTop: 12.6 },
    ];
    const nacRings = nacSections.map(({ x, w, zBot, zTop }) => {
      const zm = (zBot + zTop) * 0.54;
      return [
        [x, ny - w * 0.56, zTop], [x, ny + w * 0.56, zTop],
        [x, ny + w, zm], [x, ny + w * 0.80, zBot],
        [x, ny - w * 0.80, zBot], [x, ny - w, zm],
      ];
    });
    m.loftRings(nacRings, 'ivory', {
      hardness: 0.26,
      wearFn: (r, c) => (c === 0 || c === 1 ? 0.58 : 0.14),
    });
    // Dark navy contoured armor flank along outer nacelle + 5 angled bypass gills
    m.bevelPanel([[-16.5, ny + side * 1.4], [-1.8, ny + side * 1.4], [-1.8, ny + side * 3.45], [-16.5, ny + side * 3.45]], 8.2, 3.2, 'navy', 'navy_dark', { bevel: 0.90, wear: 0.58 });
    for (let g = 0; g < 5; g++) {
      const gx = -14.8 + g * 2.4;
      m.chamferBeam([gx, ny + side * 3.42, 9.1], [gx + 1.1, ny + side * 3.42, 11.0], 0.20, 0.20, 0.20, 0.20, 'gold', 'steel', [1, 0, 0], 0.82);
    }
    // Signature Hexagonal Champagne-Gold Intake Collar Frame + Recessed Cavity + 3 Glowing Cyan Plasma Slats!
    m.chamferBeam([-0.3, ny - 2.6, 12.5], [-0.3, ny + 2.6, 12.5], 0.48, 0.40, 0.48, 0.40, 'gold', 'gold_dark', [0, 0, 1], 0.92);
    m.chamferBeam([-0.3, ny - 2.6, 8.2],  [-0.3, ny + 2.6, 8.2],  0.48, 0.40, 0.48, 0.40, 'gold', 'gold_dark', [0, 0, 1], 0.92);
    m.chamferBeam([-0.3, ny - 2.6, 8.2],  [-0.3, ny - 2.6, 12.5], 0.48, 0.40, 0.48, 0.40, 'gold', 'gold_dark', [1, 0, 0], 0.92);
    m.chamferBeam([-0.3, ny + 2.6, 8.2],  [-0.3, ny + 2.6, 12.5], 0.48, 0.40, 0.48, 0.40, 'gold', 'gold_dark', [1, 0, 0], 0.92);
    m.cylinder([-0.8, ny, 10.35], [-0.2, ny, 10.35], 2.35, 2.30, 'navy_dark', 16, false, true);
    for (const sz of [9.35, 10.35, 11.35]) {
      m.chamferBeam([-0.1, ny - 1.85, sz], [-0.1, ny + 1.85, sz], 0.28, 0.22, 0.28, 0.22, 'optic_core', 'optic', [0, 0, 1], 0.0);
    }
    // Dorsal nacelle gold trim strips & louvered hatch
    m.bevelPanel([[-13.5, ny - 1.5], [-3.2, ny - 1.5], [-3.2, ny + 1.5], [-13.5, ny + 1.5]], 13.05, 0.32, 'navy', 'gold', { bevel: 0.90, wear: 0.72 });
    for (let j = 0; j < 7; j++) {
      m.chamferBeam([-12.6 + j * 1.4, ny - 1.0, 13.45], [-12.6 + j * 1.4, ny + 1.0, 13.45], 0.18, 0.14, 0.18, 0.14, 'navy_dark', 'steel', [0, 0, 1], 0.62);
    }

    // Exposed mechanical gunmetal rear turbine barrel + 14 sawtooth vectoring petals + glowing cyan afterburner!
    m.cylinder([-16.2, ny, 9.4], [-22.4, ny, 9.4], 2.75, 2.45, 'gunmetal', 24, false, true, 0.25);
    for (const rx of [-17.4, -19.2, -21.0]) {
      m.torus([rx, ny, 9.4], 2.66, 0.24, 'steel', 20, 8, { axis: [1, 0, 0], wear: 0.65 });
    }
    m.cylinder([-22.2, ny, 9.4], [-24.4, ny, 9.4], 2.50, 1.98, 'navy_dark', 24, false, true, 0.24);
    for (let p = 0; p < 14; p++) {
      const pa = (p * Math.PI * 2) / 14;
      const py0 = ny + Math.cos(pa) * 2.46, pz0 = 9.4 + Math.sin(pa) * 2.46;
      const py1 = ny + Math.cos(pa) * 1.92, pz1 = 9.4 + Math.sin(pa) * 1.92;
      m.chamferBeam([-22.3, py0, pz0], [-24.55, py1, pz1], 0.24, 0.16, 0.15, 0.12, p % 2 === 0 ? 'gunmetal' : 'steel', 'gold', [0, Math.cos(pa), Math.sin(pa)], 0.80);
    }
    m.cylinder([-24.1, ny, 9.4], [-24.58, ny, 9.4], 1.62, 1.54, 'optic', 20, false, true);
    m.cylinder([-24.45, ny, 9.4], [-24.75, ny, 9.4], 0.96, 0.86, 'optic_core', 14, false, true);

    // Swept rear horizontal tail stabilizer (crisp ivory + champagne gold tip trim)
    m.bevelPanel(mirror([[-15.5, 8.2], [-23.0, 17.6], [-26.6, 16.4], [-23.4, 7.2]]), 5.6, 0.85, 'ivory', 'gold', { bevel: 0.92, wear: 0.78 });
    m.bevelPanel(mirror([[-21.8, 10.6], [-24.6, 16.6], [-26.2, 15.8], [-23.4, 9.8]]), 6.40, 0.18, 'navy', 'gold', { bevel: 0.93, wear: 0.68 });

    // --- D. TALL, RAZOR-SLEEK CANTED TWIN VERTICAL TAIL FINS (Gold-Capped Tip + Clean Falcon Insignia!) ---
    // No floating blue tape! Crisp ceramic fin with gold apex cap, gold base collar & slim cyan leading sensor slit!
    m.curvedArmorPlate(6, 5, (u, v) => {
      const x = -23.6 + u * 10.4 - v * 5.8 - u * v * 2.2;
      const z = 10.4 + v * 11.4;
      const y = side * (8.4 + v * 4.6);
      return [x, y, z];
    }, 0.86, 'ivory', 'gold', 'ivory_warm', {
      bevelInset: 0.12, edgeWear: 0.82, hardness: 0.20, outwardHint: [0, side, 0.3],
    });
    // Signature Champagne-Gold Fin Apex Cap (straight off concept art!)
    m.curvedArmorPlate(3, 2, (u, v) => {
      const vv = 0.82 + v * 0.19;
      const x = -23.6 + u * 10.4 - vv * 5.8 - u * vv * 2.2;
      const z = 10.4 + vv * 11.4;
      const y = side * (8.4 + vv * 4.6 + 0.04);
      return [x, y, z];
    }, 0.94, 'gold', 'gold_dark', 'gold', {
      bevelInset: 0.10, edgeWear: 0.88, hardness: 0.18, outwardHint: [0, side, 0.3],
    });
    // Dark navy fin root fairing & rudder hinge line + razor cyan leading-edge optical slit
    m.chamferBeam([-21.2, side * 9.0, 11.4], [-25.6, side * 12.6, 20.6], 0.16, 0.15, 0.14, 0.13, 'navy_dark', 'steel', [1, 0, 0], 0.65);
    m.chamferBeam([-13.4, side * 8.8, 11.2], [-19.4, side * 12.6, 20.2], 0.26, 0.20, 0.20, 0.16, 'optic_core', 'optic', [1, 0, 0], 0.0);

    // --- E. DUAL UNDERWING STEALTH MISSILE RACKS (4 Gold-Collared Precision Missiles!) ---
    for (const my of [12.4, 16.8]) {
      // Aerodynamic pylon rail
      m.chamferBeam([-9.8, side * my, 5.8], [0.8, side * my, 5.8], 0.58, 1.25, 0.58, 1.25, 'navy', 'gold', [0, 0, 1], 0.78);
      // Missile body, dark nosecone, glass seeker, dual champagne-gold rings & team stripe
      m.cylinder([-11.8, side * my, 3.8], [2.4, side * my, 3.8], 0.98, 0.96, 'ivory_warm', 14, true, true, 0.14);
      m.cylinder([2.2, side * my, 3.8], [6.2, side * my, 3.8], 0.94, 0.22, 'navy', 14, false, true);
      m.cylinder([6.0, side * my, 3.8], [6.6, side * my, 3.8], 0.22, 0.08, 'glass', 10, false, true);
      m.cylinder([-4.8, side * my, 3.8], [-3.4, side * my, 3.8], 1.08, 1.08, 'gold', 14, true, true, 0.20);
      m.cylinder([-9.6, side * my, 3.8], [-8.4, side * my, 3.8], 1.06, 1.06, 'gold', 14, true, true, 0.20);
      for (let f = 0; f < 4; f++) {
        const fa = (f * Math.PI) / 2 + Math.PI / 4;
        const dy = Math.cos(fa) * 1.75, dz = Math.sin(fa) * 1.75;
        m.chamferBeam([-11.6, side * my, 3.8], [-10.2, side * my + dy, 3.8 + dz], 0.12, 0.36, 0.10, 0.20, 'navy', 'gold', [1, 0, 0], 0.78);
      }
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
    revision: 'detail-20261202-sleek6x',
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

    const square = renderPbr(mesh, (12 - facing + 32) % 32, 128 * S, [OX, OY], 1.0, PEREGRINE_RENDER_OPTS);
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
    manifest.engines.push([-1, 1].map(side => project([-9, side * 6.6, 6])));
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
    tile: [FW, FH],
    atlas: `${AW}x${AH}`,
    triangles: mesh.faces.length,
    bodyBytes: bodyPng.length,
    maskBytes: maskPng.length,
    totalBytes: bodyPng.length + maskPng.length,
    under4_5MB: bodyPng.length + maskPng.length < 4500000,
  }));
}

if (process.argv[1] && process.argv[1].endsWith('peregrine_model.mjs')) {
  if (process.argv.includes('--preview')) {
    const outDir = process.argv[process.argv.indexOf('--preview') + 1] || '.';
    writePreviewPack(() => buildPeregrineMesh(), outDir, 'peregrine_pbr', {
      modelScale: 1.55, origin: [64, 86], heroFrame: 4, heroOrigin: [64, 84], heroScale: 1.65,
      renderOpts: PEREGRINE_RENDER_OPTS,
    });
  } else {
    bakePeregrineAtlas();
  }
}
