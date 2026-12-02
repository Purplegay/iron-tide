// Hero Leizhu — Copper Crown Tesla Furnace (雷铸 · 铜冕雷炉)
// High-detail procedural hard-surface 3D model + GGX PBR 32-facing baker
// sculpted to match: docs/concepts/progression-expansion-2/thunder-copper-v1.png
// Coordinates: X forward, Y left, Z up (ground Z = 0).

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh, renderPbr, projectIso, writePreviewPack, loadAiTexture,
  add, sub, mul, unit, mix3, clamp, hash, MATERIAL_SHA256,
} from './pbr_mesh_core.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const folder = root + '/iron_tide/assets/cosmetics/heroes';
const selfPath = fileURLToPath(import.meta.url);
const corePath = path.join(path.dirname(selfPath), 'pbr_mesh_core.mjs');
const HEAVY_TEX = loadAiTexture(path.join(path.dirname(selfPath), 'textures/heavy_industrial_armor_tex.png'));

export const LEIZHU_MATS = {
  armor: {
    base: [38, 44, 52], edge: [132, 142, 156],
    metalness: 0.64, roughness: 0.34, clearcoat: 0.56, aiTex: 0.72, bump: 0.28, texScale: 24.0, keepNeutral: true,
  },
  dark: {
    base: [18, 22, 28], edge: [64, 72, 82],
    metalness: 0.54, roughness: 0.48, clearcoat: 0.28, aiTex: 0.44, bump: 0.16, texScale: 22.0, keepNeutral: true,
  },
  gunmetal: {
    base: [72, 80, 90], edge: [168, 178, 190],
    metalness: 0.84, roughness: 0.26, clearcoat: 0.66, aiTex: 0.56, bump: 0.22, texScale: 22.0, keepNeutral: true,
  },
  steel: {
    base: [128, 138, 150], edge: [226, 236, 246],
    metalness: 0.92, roughness: 0.18, clearcoat: 0.76, aiTex: 0.42, bump: 0.16, texScale: 20.0, keepNeutral: true,
  },
  copper: {
    base: [164, 72, 26], edge: [226, 128, 62],
    metalness: 0.90, roughness: 0.22, clearcoat: 0.78, aiTex: 0.36, bump: 0.16, texScale: 18.0, warmMetal: true, maxR: 200,
  },
  copper_dark: {
    base: [108, 44, 16], edge: [172, 86, 38],
    metalness: 0.86, roughness: 0.30, clearcoat: 0.56, aiTex: 0.42, bump: 0.18, texScale: 18.0, warmMetal: true, maxR: 184,
  },
  brass: {
    base: [168, 122, 46], edge: [222, 182, 92],
    metalness: 0.88, roughness: 0.22, clearcoat: 0.74, aiTex: 0.38, bump: 0.16, texScale: 20.0, warmMetal: true, maxR: 200,
  },
  ceramic: {
    base: [220, 218, 206], edge: [250, 248, 240],
    metalness: 0.16, roughness: 0.18, clearcoat: 0.88, aiTex: 0.22, bump: 0.08, texScale: 22.0,
  },
  team: {
    base: [174, 28, 28], edge: [200, 40, 40],
    metalness: 0.40, roughness: 0.28, clearcoat: 0.68, aiTex: 0.62, bump: 0.26, texScale: 24.0, isTeam: true,
  },
  team_dark: {
    base: [112, 18, 18], edge: [168, 30, 30],
    metalness: 0.42, roughness: 0.36, clearcoat: 0.48, aiTex: 0.52, bump: 0.20, texScale: 24.0, isTeam: true,
  },
};

const LEIZHU_RENDER_OPTS = {
  ss: 2,
  smScale: 5.4,
  materials: LEIZHU_MATS,
  aiTex: HEAVY_TEX,
  aces: true,
  teamMaxR: 200,
  teamMaxGB: 43,
  bounceLights: [
    // Warm amber glow spilling from central furnace core onto surrounding copper crown & armor
    { pos: [1.5, 0, 20.5], color: [1.0, 0.58, 0.14], radius: 13.5, strength: 0.46 },
    // Crisp electric cyan bounce from the 6 crown discharge electrodes
    { pos: [1.5, 0, 31.5], color: [0.16, 0.78, 1.0], radius: 11.0, strength: 0.32 },
  ],
};

export function buildLeizhuMesh() {
  const m = new PbrMesh();

  // =========================================================================
  // 1. HEAVY ARMORED SOVIET CHASSIS & SLOPED FRONT GLACIS
  // =========================================================================
  // Dark heavy lower armored hull tub (tapered under front glacis so glacis + star sit 100% unobstructed!)
  m.bevelPanel(
    [[-24.5, -13.2], [16.5, -13.2], [24.2, -10.5], [24.2, 10.5], [16.5, 13.2], [-24.5, 13.2]],
    2.8, 5.4, 'dark', 'gunmetal', { bevel: 0.94, wear: 0.55 },
  );
  // Main armored upper deck (stops cleanly at X=+15.8 where the sloped crimson front glacis begins!)
  m.bevelPanel(
    [[-24.8, -12.8], [15.8, -12.8], [16.8, -10.8], [16.8, 10.8], [15.8, 12.8], [-24.8, 12.8]],
    8.2, 4.0, 'armor', 'steel', { bevel: 0.92, wear: 0.78 },
  );

  // Iconic sloped crimson front glacis plate (X: +15.2..+26.4, Z: 12.55 -> 7.2)
  m.curvedArmorPlate(5, 6, (u, v) => {
    const x = 15.2 + u * 11.2;
    const s = (v - 0.5) * 2;
    const halfW = 11.4 - u * 1.4;
    const z = 12.65 - u * 4.8 - Math.pow(u, 2) * 0.45;
    return [x, s * halfW, z];
  }, 1.35, 'team', 'steel', 'dark', { bevelInset: 0.14, edgeWear: 0.72, hardness: 0.16, outwardHint: [0.42, 0, 0.9] });

  // Heavy lower nose bumper beam & twin steel tow shackles (prominent in concept art!)
  m.chamferBeam([25.8, -10.4, 6.4], [25.8, 10.4, 6.4], 1.55, 1.45, 1.55, 1.45, 'gunmetal', 'steel', [0, 0, 1], 0.78);
  for (const side of [-1, 1]) {
    // Raised vertical armor bumper ribs framing the front star
    m.chamferBeam([16.4, side * 7.6, 12.3], [26.0, side * 7.4, 7.5], 1.15, 0.95, 1.15, 0.95, 'gunmetal', 'steel', [0, 0, 1], 0.8);
    // Forged steel tow shackle hanging on front bumper
    m.torus([27.0, side * 6.8, 5.5], 1.35, 0.42, 'steel', 14, 8, { axis: [0, 1, 0], wear: 0.65 });
    m.cylinder([25.8, side * 5.6, 6.6], [25.8, side * 8.0, 6.6], 0.65, 0.65, 'brass', 10);
    // Twin armored amber front headlights
    m.chamferBeam([23.6, side * 12.0, 10.6], [25.4, side * 11.8, 10.2], 1.25, 1.05, 1.15, 0.95, 'dark', 'brass', [0, 0, 1], 0.65);
    m.cylinder([25.2, side * 11.8, 10.2], [25.8, side * 11.8, 10.1], 0.78, 0.74, 'lamp_amber', 12, false, true);
  }

  // Iconic raised ivory-white Soviet 5-point star emblem on the sloped front glacis!
  m.starEmblem([21.0, 0, 10.35], [0.44, 0, 0.90], [1, 0, -0.45], 3.10, 1.25, 0.55, 'ceramic');

  // =========================================================================
  // 2. MASSIVE TRACK UNITS, 6 ROAD WHEELS & LAYERED CRIMSON SIDE SKIRTS
  // =========================================================================
  // Track loop profile in (x, z) plane: realistic heavy tank track silhouette
  const trackProfile = [
    [-22.0, 0.5], [20.5, 0.5], [25.8, 3.2], [26.8, 6.4], [24.2, 9.6],
    [16.0, 10.6], [-18.5, 10.6], [-25.0, 8.8], [-26.4, 5.6], [-24.8, 2.6],
  ];
  const sampleTrack = t => {
    const N = trackProfile.length;
    const f = ((t % 1) + 1) % 1 * N;
    const i0 = Math.floor(f) % N, i1 = (i0 + 1) % N, u = f - Math.floor(f);
    return [
      trackProfile[i0][0] * (1 - u) + trackProfile[i1][0] * u,
      trackProfile[i0][1] * (1 - u) + trackProfile[i1][1] * u,
    ];
  };

  for (const side of [-1, 1]) {
    const yIn = side * 12.8;
    const yMid = side * 16.4;
    const yOut = side * 19.8;

    // Inner dark armored track core wall
    const coreRingA = trackProfile.map(([x, z]) => [x, yIn, z]);
    const coreRingB = trackProfile.map(([x, z]) => [x, yOut - side * 0.4, z]);
    m.addGrid(side > 0 ? [coreRingA, coreRingB] : [coreRingB, coreRingA], 'rubber', { closedV: true, hardness: 0.4 });
    m.poly(side > 0 ? coreRingB : [...coreRingB].reverse(), 'dark', 0.15);

    // 36 heavy articulated steel track grouser shoes around the full track loop!
    const shoes = 36;
    for (let i = 0; i < shoes; i++) {
      const p0 = sampleTrack(i / shoes);
      const p1 = sampleTrack((i + 0.68) / shoes);
      const midX = (p0[0] + p1[0]) * 0.5, midZ = (p0[1] + p1[1]) * 0.5;
      const dx = p1[0] - p0[0], dz = p1[1] - p0[1];
      const outN = unit([-dz, 0, dx]); // outward track normal in XZ
      // Ensure outward normal points away from track center [0, 5.5]
      const toC = [midX, 0, midZ - 5.5];
      const nOut = (outN[0] * toC[0] + outN[2] * toC[2]) >= 0 ? outN : mul(outN, -1);
      const sA = [midX + nOut[0] * 0.45, yIn + side * 0.1, midZ + nOut[2] * 0.45];
      const sB = [midX + nOut[0] * 0.45, yOut + side * 0.2, midZ + nOut[2] * 0.45];
      m.chamferBeam(sA, sB, 0.85, 0.55, 0.85, 0.55, 'gunmetal', 'steel', nOut, 0.72);
    }

    // 6 heavy deep-dished road wheels + front idler & rear drive sprocket!
    for (let i = 0; i < 6; i++) {
      const wx = -19.2 + i * 7.6;
      const wz = 4.2;
      m.cylinder([wx, yMid, wz], [wx, yOut + side * 0.3, wz], 3.35, 3.35, 'rubber', 16, false, true, 0.14);
      m.cylinder([wx, yOut + side * 0.25, wz], [wx, yOut + side * 0.65, wz], 2.55, 2.40, 'steel', 16, false, true, 0.2);
      m.cylinder([wx, yOut + side * 0.62, wz], [wx, yOut + side * 0.92, wz], 1.15, 0.95, 'brass', 12, false, true, 0.2);
    }
    // Front & rear sprocket wheels
    for (const [sx, sz] of [[23.6, 6.2], [-23.2, 5.8]]) {
      m.cylinder([sx, yMid, sz], [sx, yOut + side * 0.4, sz], 3.1, 3.0, 'gunmetal', 14, false, true, 0.18);
      m.cylinder([sx, yOut + side * 0.35, sz], [sx, yOut + side * 0.75, sz], 1.5, 1.3, 'steel', 12, false, true, 0.2);
    }

    // Heavy stepped crimson side fender sponsons (team color!) with rivets & white stripe trim!
    const skirtPanels = [
      { x0: -23.5, x1: -11.5, mat: 'team' },
      { x0: -10.8, x1: 2.0,   mat: 'team' },
      { x0: 2.8,   x1: 14.5,  mat: 'team' },
      { x0: 15.2,  x1: 23.2,  mat: 'gunmetal' }, // heavy armored steel front mudguard nose
    ];
    for (const sp of skirtPanels) {
      // Top beveled deck fender over track
      m.curvedArmorPlate(3, 3, (u, v) => {
        const x = sp.x0 + (sp.x1 - sp.x0) * u;
        const y = side * (12.6 + v * 8.2);
        const z = 11.4 + (1 - v) * 0.9 - Math.pow(v, 2) * 0.55;
        return [x, y, z];
      }, 1.35, sp.mat, 'steel', 'dark', { bevelInset: 0.14, edgeWear: 0.78, hardness: 0.2, outwardHint: [0, side * 0.3, 0.95] });

      // Angled armored side skirt hanging over upper track
      m.curvedArmorPlate(3, 3, (u, v) => {
        const x = sp.x0 + (sp.x1 - sp.x0) * u;
        const y = side * (20.6 + v * 0.4);
        const z = 11.0 - v * 4.2;
        return [x, y, z];
      }, 1.15, sp.mat, 'steel', 'dark', { bevelInset: 0.14, edgeWear: 0.76, hardness: 0.2, outwardHint: [0, side, 0.1] });

      // Crisp silver/steel fastener bolts along fender top
      for (const frac of [0.22, 0.78]) {
        const bx = sp.x0 + (sp.x1 - sp.x0) * frac;
        m.cylinder([bx, side * 19.2, 11.1], [bx, side * 19.2, 11.65], 0.34, 0.28, 'silver', 6, false, true);
      }
    }

    // Iconic cream-white tactical stripe band across mid-rear fender (distinct in concept art!)
    m.curvedArmorPlate(2, 3, (u, v) => {
      const x = -16.8 + u * 2.8;
      const y = side * (12.8 + v * 7.8);
      const z = 11.62 + (1 - v) * 0.9 - Math.pow(v, 2) * 0.55;
      return [x, y, z];
    }, 0.35, 'ceramic', 'ceramic', 'dark', { bevelInset: 0.08, edgeWear: 0.3, hardness: 0.15, outwardHint: [0, side * 0.2, 1] });

    // Stepped gleaming brass/copper side heat-sink louvers beside the front crown (signature concept detail!)
    for (let j = 0; j < 3; j++) {
      m.chamferBeam(
        [10.8 - j * 0.4, side * (12.4 + j * 1.45), 13.8 - j * 0.75],
        [15.8 - j * 0.2, side * (12.4 + j * 1.45), 13.8 - j * 0.75],
        0.72, 0.65, 0.72, 0.65, 'brass', 'gold', [0, 0, 1], 0.8,
      );
    }

    // Dark recessed radiator grill slats mid-hull
    for (let j = 0; j < 5; j++) {
      m.chamferBeam(
        [3.2 + j * 1.35, side * 13.6, 12.25],
        [3.2 + j * 1.35, side * 19.2, 11.85],
        0.34, 0.28, 0.34, 0.28, 'dark', 'steel', [0, 0, 1], 0.55,
      );
    }
  }

  // =========================================================================
  // 3. CENTERPIECE: DOUBLE-TIER COPPER TESLA CROWN & AMBER FURNACE CORE!
  // =========================================================================
  const cx = 1.5; // slightly forward of hull midpoint, balancing the rear inductor drum

  // Stepped armored octagonal/circular crimson + steel turret plinth
  m.cylinder([cx, 0, 11.4], [cx, 0, 13.8], 13.6, 12.6, 'team', 24, false, true, 0.18);
  m.cylinder([cx, 0, 13.6], [cx, 0, 15.2], 12.4, 11.4, 'gunmetal', 24, false, true, 0.22);
  m.cylinder([cx, 0, 15.0], [cx, 0, 16.0], 9.4, 8.6, 'brass', 20, false, true, 0.20);
  // 12 bolted steel radial armor ribs around the crimson turret plinth
  for (let i = 0; i < 12; i++) {
    const a = (i * Math.PI * 2) / 12;
    const pA = [cx + Math.cos(a) * 11.6, Math.sin(a) * 11.6, 14.8];
    const pB = [cx + Math.cos(a) * 13.8, Math.sin(a) * 13.8, 11.9];
    m.chamferBeam(pA, pB, 0.68, 0.52, 0.82, 0.55, 'gunmetal', 'steel', [0, 0, 1], 0.78);
  }

  // Glowing Industrial Amber Furnace Core (triggers leizhu_copper.gdshader breathing & shutdown!)
  m.cylinder([cx, 0, 15.6], [cx, 0, 24.4], 5.3, 5.1, 'lamp_amber', 24, false, true);
  // Brighter vertical glowing reactor filament strips on the amber furnace core
  for (let i = 0; i < 8; i++) {
    const a = ((i + 0.5) * Math.PI * 2) / 8;
    const rx = cx + Math.cos(a) * 5.25, ry = Math.sin(a) * 5.25;
    m.cylinder([rx, ry, 16.5], [rx, ry, 23.4], 0.85, 0.82, 'lamp_amber_core', 8, true, true);
  }
  // Heavy dark-steel & brass protective lantern cage bars around the glowing furnace
  for (let i = 0; i < 8; i++) {
    const a = (i * Math.PI * 2) / 8;
    const rx = cx + Math.cos(a) * 5.65, ry = Math.sin(a) * 5.65;
    m.chamferBeam([rx, ry, 15.4], [rx, ry, 24.8], 0.56, 0.52, 0.52, 0.48, 'dark', 'brass', [0, 0, 1], 0.72);
  }
  // Horizontal mid cage band & heavy domed bolted brass/steel furnace roof cap!
  m.torus([cx, 0, 19.8], 5.65, 0.46, 'brass', 28, 8);
  m.cylinder([cx, 0, 24.0], [cx, 0, 25.4], 6.0, 5.4, 'gunmetal', 24, true, true, 0.22);
  m.cylinder([cx, 0, 25.2], [cx, 0, 26.8], 5.0, 3.2, 'brass', 20, false, true, 0.25);
  m.cylinder([cx, 0, 26.6], [cx, 0, 27.6], 2.2, 1.4, 'gunmetal', 14, false, true, 0.22);
  // Top cold-cyan arc cap pin
  m.cylinder([cx, 0, 27.5], [cx, 0, 28.4], 0.75, 0.55, 'optic', 10, false, true);

  // DOUBLE-TIER WOUND COPPER TESLA CROWN RINGS (massive gleaming copper coils with 56 ribs!)
  const crownR = 11.8;
  m.torus([cx, 0, 18.2], crownR, 1.52, 'copper', 64, 12, { ribCount: 56, ribAmp: 0.14, wear: 0.42 });
  m.torus([cx, 0, 24.8], crownR, 1.44, 'copper', 64, 12, { ribCount: 56, ribAmp: 0.14, wear: 0.46 });

  // 6 Ribbed White Porcelain Insulator Pillars + Heavy Steel Clamps + Cyan Arc Tips!
  for (let i = 0; i < 6; i++) {
    const a = (i * Math.PI) / 3 + Math.PI / 6; // symmetric left/right facing silhouette
    const px = cx + Math.cos(a) * crownR;
    const py = Math.sin(a) * crownR;
    // Heavy base socket & central support rod
    m.cylinder([px, py, 13.0], [px, py, 27.2], 1.15, 1.05, 'dark', 12, false, false);
    m.cylinder([px, py, 12.8], [px, py, 14.4], 2.15, 1.85, 'gunmetal', 14, true, true, 0.2);

    // Lower stack of 4 gleaming white porcelain insulator discs (below lower copper ring)
    for (let j = 0; j < 4; j++) {
      const z = 14.5 + j * 0.85;
      m.cylinder([px, py, z], [px, py, z + 0.55], 2.05, 1.85, 'ceramic', 16, true, true, 0.22);
    }
    // Heavy steel clamping bracket locking lower copper ring
    m.cylinder([px, py, 17.1], [px, py, 19.4], 2.25, 2.25, 'steel', 14, true, true, 0.2);

    // Upper stack of 4 gleaming white porcelain insulator discs (between lower & upper copper rings!)
    for (let j = 0; j < 4; j++) {
      const z = 19.7 + j * 0.95;
      m.cylinder([px, py, z], [px, py, z + 0.62], 2.00, 1.80, 'ceramic', 16, true, true, 0.22);
    }
    // Upper brass & steel clamping collar locking upper copper ring
    m.cylinder([px, py, 23.6], [px, py, 26.0], 2.18, 2.08, 'brass', 14, true, true, 0.2);

    // Top Tesla arc electrode tip (glowing cold cyan `optic` for electric crown spark!)
    m.cylinder([px, py, 26.0], [px, py, 27.2], 1.35, 1.05, 'steel', 12, false, true, 0.2);
    m.cylinder([px, py, 27.1], [px, py, 28.1], 0.92, 0.62, 'optic', 12, false, true);
    m.cylinder([px, py, 27.9], [px, py, 28.4], 0.52, 0.35, 'optic_core', 10, false, true);
  }

  // =========================================================================
  // 4. REAR TRANSVERSE COPPER INDUCTOR DRUM & ARMORED GENERATOR HOUSING
  // =========================================================================
  const drumX = -17.6;
  const drumZ = 17.8;
  // Armored rear generator base box
  m.bevelPanel(
    [[-24.2, -10.8], [-11.8, -10.8], [-11.8, 10.8], [-24.2, 10.8]],
    11.6, 4.2, 'armor', 'gunmetal', { bevel: 0.92, wear: 0.72 },
  );
  // Heavy circular spoked gunmetal/brass drum end-flanges (left & right of horizontal spool!)
  for (const sy of [-8.8, 8.8]) {
    m.cylinder([drumX, sy - 0.85, drumZ], [drumX, sy + 0.85, drumZ], 5.8, 5.8, 'gunmetal', 22, true, true, 0.2);
    m.cylinder([drumX, sy + (sy > 0 ? 0.75 : -0.75), drumZ], [drumX, sy + (sy > 0 ? 1.35 : -1.35), drumZ], 4.4, 4.2, 'brass', 18, true, true, 0.2);
    m.cylinder([drumX, sy + (sy > 0 ? 1.25 : -1.25), drumZ], [drumX, sy + (sy > 0 ? 1.85 : -1.85), drumZ], 1.75, 1.55, 'steel', 14, false, true, 0.2);
  }
  // Massive wound horizontal copper inductor coils (9 thick gleaming copper coil windings across rear spool!)
  for (let i = 0; i < 9; i++) {
    const cy = -7.2 + i * 1.8;
    m.cylinder([drumX, cy - 0.68, drumZ], [drumX, cy + 0.68, drumZ], 5.15, 5.15, 'copper', 24, true, true, 0.25);
  }
  // Twin curved heavy copper power busbars feeding forward from rear inductor into central crown!
  for (const side of [-1, 1]) {
    m.cylinder([drumX + 3.5, side * 5.2, 16.2], [-7.8, side * 7.2, 14.8], 1.05, 1.05, 'copper_dark', 10, true, true);
    m.cylinder([-7.8, side * 7.2, 14.8], [-4.2, side * 7.8, 15.8], 1.05, 1.05, 'copper', 10, true, true);
  }
  // Rear corner tall white porcelain power insulator stack (distinct silhouette cue in concept art!)
  const postP = [-21.8, -8.2];
  m.cylinder([postP[0], postP[1], 15.4], [postP[0], postP[1], 24.2], 0.95, 0.85, 'dark', 10);
  for (let j = 0; j < 5; j++) {
    m.cylinder([postP[0], postP[1], 16.5 + j * 1.15], [postP[0], postP[1], 17.2 + j * 1.15], 1.85, 1.65, 'ceramic', 14, true, true, 0.22);
  }
  m.cylinder([postP[0], postP[1], 22.8], [postP[0], postP[1], 24.4], 1.05, 0.72, 'brass', 10, false, true);

  // Rear glowing amber power-transfer port strip on rear tailgate (matches bottom-right vignette!)
  m.chamferBeam([-24.6, -4.5, 13.8], [-24.6, 4.5, 13.8], 0.85, 1.15, 0.85, 1.15, 'dark', 'brass', [0, 0, 1], 0.6);
  m.chamferBeam([-25.0, -3.4, 13.8], [-25.0, 3.4, 13.8], 0.45, 0.58, 0.45, 0.58, 'lamp_amber', 'lamp_amber', [0, 0, 1], 0.0);

  return m;
}

// --- Bake 32-facing 384px RA3-grade HD atlas (2x SSAA = 768px internal) ---
export function bakeLeizhuAtlas() {
  const tile = 384;
  const pxScale = tile / 128;
  const origin = [64, 94];
  const modelScale = 1.44;
  const width = tile * 8;
  const height = tile * 4;
  const rgba = new Uint8Array(width * height * 4);
  const mesh = buildLeizhuMesh();

  const data = {
    facings: 32,
    texture_tile: tile,
    tile,
    poses: ['body'],
    method: 'single articulated mesh; offline depth-buffered 32-facing HD bake',
    revision: 'model-20261202-hd384',
    material_sha256: MATERIAL_SHA256,
    source_sha256: [hash(fs.readFileSync(selfPath)), hash(fs.readFileSync(corePath))],
    triangles: mesh.faces.length,
    bounds: [],
    pose_anchors: [],
    anchors: [],
    frame_hashes: [],
    coils: [],
    reactors: [],
    coil_radius: 11.8 * modelScale * pxScale,
  };

  for (let frame = 0; frame < 32; frame++) {
    const image = renderPbr(mesh, frame, tile, origin, modelScale, LEIZHU_RENDER_OPTS);
    // Leizhu JSON stores bounds & anchors in tile pixel coordinates (384px HD)!
    data.bounds.push(image.bounds);
    data.anchors.push([origin[0] * pxScale, origin[1] * pxScale]);
    data.pose_anchors.push([origin[0] * pxScale, origin[1] * pxScale]);
    data.frame_hashes.push(image.hash);

    const coilP = projectIso([1.5, 0, 24.8], frame, origin, modelScale);
    const reactorP = projectIso([1.5, 0, 19.6], frame, origin, modelScale);
    data.coils.push([coilP.x * pxScale, coilP.y * pxScale]);
    data.reactors.push([reactorP.x * pxScale, reactorP.y * pxScale]);

    for (let y = 0; y < tile; y++) {
      rgba.set(
        image.rgba.subarray(y * tile * 4, (y + 1) * tile * 4),
        (Math.floor(frame / 8) * tile * width + y * width + (frame % 8) * tile) * 4,
      );
    }
  }
  data.preview_width = data.bounds.reduce((acc, b) => acc + b[2] / 32, 0);

  fs.mkdirSync(folder, { recursive: true });
  const pngPath = `${folder}/leizhu_copper_model32.png`;
  const jsonPath = `${folder}/leizhu_copper_model32.json`;
  fs.writeFileSync(pngPath, encodePng(width, height, rgba));
  fs.writeFileSync(jsonPath, JSON.stringify(data, null, 2) + '\n');
  const bytes = fs.statSync(pngPath).size;
  console.log(JSON.stringify({ stem: 'leizhu_copper_model32', tile, atlas: `${width}x${height}`, triangles: data.triangles, bytes, under4_5MB: bytes < 4500000 }));
  return data;
}

if (process.argv[1] && process.argv[1].endsWith('leizhu_model.mjs')) {
  if (process.argv.includes('--preview')) {
    const outDir = process.argv[process.argv.indexOf('--preview') + 1] || '.';
    writePreviewPack(() => buildLeizhuMesh(), outDir, 'leizhu_pbr', {
      modelScale: 1.44, origin: [64, 94], heroFrame: 4, heroOrigin: [64, 92], heroScale: 1.50,
      renderOpts: LEIZHU_RENDER_OPTS,
    });
  } else {
    bakeLeizhuAtlas();
  }
}
