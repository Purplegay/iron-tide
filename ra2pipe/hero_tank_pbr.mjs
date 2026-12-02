// Full-body high-detail hard-surface 3D PBR rebuild for Legacy Tank Heroes:
//   - MTNK: 北辰 · 星铠 (Star-Aegis Allied MBT Hero)
//   - HTNK: 铁脊 · 熔炉 (Iron-Spine Soviet Heavy Tank Hero)
// Bakes separate 384x256 (3072x1024) 2x SSAA hull + turret + emissive glow atlases
// in exact native RA2 VXL projection coordinates (W=96, H=64, scale=4, origin=[48,42])
// with exact native muzzle alignment and house_remap.gdshader (#57a8ff) faction recoloring!

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh, renderPbr, loadAiTexture,
  add, sub, mul, unit, mix3, clamp, hash,
} from './pbr_mesh_core.mjs';

const __dir = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dir, '..');
const outDir = path.join(root, 'iron_tide/assets/cosmetics/skins');

const TACTICAL_TEX = loadAiTexture(path.join(__dir, 'textures/tactical_composite_armor_tex.png'));
const HEAVY_TEX = loadAiTexture(path.join(__dir, 'textures/heavy_industrial_armor_tex.png'));

const S = 4, W = 96, H = 64, OX = 48, OY = 42;
const FW = W * S, FH = H * S, AW = FW * 8, AH = FH * 4;
const TAU = Math.PI * 2;

// house_remap.gdshader matches #57a8ff = (0.341176, 0.658824, 1.0) AFTER Color(0.98, 1.0, 1.0) tint!
// So pre-compensated exact direction is (0.34814, 0.65882, 1.0) -> we bake team panels in pure red internally
// and convert them to exact #57a8ff / 0.98 house-color blue post-shade so ALL 12 house colors remap 100% cleanly!
const HOUSE_BLUE_DIR = [0.3411764706 / 0.98, 0.6588235294, 1.0];
const BASE_BLUE_UNIT = unit([0.3411764706, 0.6588235294, 1.0]);

export const MTNK_MATS = {
  ivory: {
    base: [204, 210, 214], edge: [248, 250, 252],
    metalness: 0.42, roughness: 0.22, clearcoat: 0.80, aiTex: 0.84, bump: 0.34, texScale: 20.0, keepNeutral: true,
  },
  ivory_hi: {
    base: [222, 228, 232], edge: [255, 255, 255],
    metalness: 0.48, roughness: 0.18, clearcoat: 0.88, aiTex: 0.74, bump: 0.28, texScale: 18.0, keepNeutral: true,
  },
  slate: {
    base: [64, 72, 82], edge: [152, 162, 174],
    metalness: 0.74, roughness: 0.28, clearcoat: 0.56, aiTex: 0.66, bump: 0.26, texScale: 18.0, keepNeutral: true,
  },
  dark: {
    base: [22, 26, 32], edge: [72, 80, 90],
    metalness: 0.58, roughness: 0.44, clearcoat: 0.24, aiTex: 0.42, bump: 0.16, texScale: 16.0, keepNeutral: true,
  },
  track: {
    base: [20, 23, 27], edge: [64, 70, 78],
    metalness: 0.44, roughness: 0.58, clearcoat: 0.12, aiTex: 0.34, bump: 0.16, texScale: 14.0, keepNeutral: true,
  },
  steel: {
    base: [128, 136, 144], edge: [232, 240, 248],
    metalness: 0.92, roughness: 0.16, clearcoat: 0.78, aiTex: 0.42, bump: 0.16, texScale: 16.0, keepNeutral: true,
  },
  chrome: {
    base: [194, 202, 210], edge: [255, 255, 255],
    metalness: 0.96, roughness: 0.10, clearcoat: 0.94, aiTex: 0.16, bump: 0.06, texScale: 16.0, keepNeutral: true,
  },
  gold: {
    base: [194, 158, 76], edge: [248, 224, 138],
    metalness: 0.92, roughness: 0.16, clearcoat: 0.80, aiTex: 0.32, bump: 0.14, texScale: 16.0, warmMetal: true, maxR: 226,
  },
  glass: {
    base: [24, 96, 112], edge: [180, 248, 252],
    metalness: 0.30, roughness: 0.06, clearcoat: 1.0, lens: true,
  },
  // Direct pre-compensated #57a8ff house_remap blue BEFORE 2x SSAA downsample (zero fringe!)
  team: {
    base: [200, 24, 24], edge: [240, 38, 38],
    metalness: 0.44, roughness: 0.22, clearcoat: 0.72, aiTex: 0.62, bump: 0.24, texScale: 20.0,
    isTeam: true, teamBlue: true, teamBlueDir: HOUSE_BLUE_DIR,
  },
  // Pure ice-cyan starlight (G > B*0.92 so strictly outside #57a8ff blue cone!)
  core: {
    base: [86, 244, 242], edge: [212, 255, 252], emissive: true,
  },
};

export const HTNK_MATS = {
  iron: {
    base: [72, 78, 84], edge: [164, 172, 180],
    metalness: 0.76, roughness: 0.30, clearcoat: 0.50, aiTex: 0.84, bump: 0.34, texScale: 18.0, keepNeutral: true,
  },
  iron_hi: {
    base: [106, 114, 120], edge: [204, 212, 220],
    metalness: 0.84, roughness: 0.24, clearcoat: 0.62, aiTex: 0.72, bump: 0.28, texScale: 18.0, keepNeutral: true,
  },
  iron_dark: {
    base: [38, 42, 48], edge: [104, 112, 120],
    metalness: 0.68, roughness: 0.38, clearcoat: 0.34, aiTex: 0.64, bump: 0.24, texScale: 18.0, keepNeutral: true,
  },
  dark: {
    base: [18, 21, 25], edge: [62, 68, 76],
    metalness: 0.56, roughness: 0.48, clearcoat: 0.20, aiTex: 0.42, bump: 0.16, texScale: 16.0, keepNeutral: true,
  },
  track: {
    base: [20, 22, 26], edge: [64, 68, 74],
    metalness: 0.48, roughness: 0.56, clearcoat: 0.14, aiTex: 0.36, bump: 0.16, texScale: 14.0, keepNeutral: true,
  },
  steel: {
    base: [128, 134, 140], edge: [228, 236, 244],
    metalness: 0.92, roughness: 0.18, clearcoat: 0.74, aiTex: 0.46, bump: 0.18, texScale: 16.0, keepNeutral: true,
  },
  copper: {
    base: [176, 94, 42], edge: [234, 152, 86],
    metalness: 0.90, roughness: 0.20, clearcoat: 0.74, aiTex: 0.40, bump: 0.18, texScale: 16.0, warmMetal: true, maxR: 222,
  },
  brass: {
    base: [186, 144, 58], edge: [242, 206, 108],
    metalness: 0.90, roughness: 0.20, clearcoat: 0.76, aiTex: 0.36, bump: 0.16, texScale: 16.0, warmMetal: true, maxR: 224,
  },
  // Direct pre-compensated #57a8ff house_remap blue BEFORE 2x SSAA downsample (zero fringe!)
  team: {
    base: [200, 24, 24], edge: [240, 38, 38],
    metalness: 0.46, roughness: 0.24, clearcoat: 0.66, aiTex: 0.68, bump: 0.26, texScale: 18.0,
    isTeam: true, teamBlue: true, teamBlueDir: HOUSE_BLUE_DIR,
  },
  core: {
    base: [255, 118, 36], edge: [255, 214, 96], emissive: true,
  },
};

// ============================================================================
// MTNK — 北辰 · 星铠 (Allied Star-Aegis Main Battle Tank Hero)
// Exact native muzzle: [32.643, -0.715, 12.936]
// ============================================================================
export function buildMtnkHull() {
  const m = new PbrMesh();

  // 1. Sleek Heavy Allied Tracks + 6 Pairs Deep-Dish Road Wheels + 32 Cleats
  for (const s of [-1, 1]) {
    const yc = s * 11.4;
    const ya = Math.min(yc - s * 2.7, yc + s * 2.7);
    const yb = Math.max(yc - s * 2.7, yc + s * 2.7);
    const trackPoly = [
      [-19.8, 3.6], [-16.2, 0.4], [16.8, 0.4], [20.4, 3.8],
      [19.2, 7.6], [14.8, 8.6], [-15.2, 8.6], [-18.8, 7.4],
    ];
    m.extrudeY(trackPoly, ya + 0.2, yb - 0.2, 'track', { capMat: 'dark', bevel: 0.35, wear: 0.26 });
    const wellPoly = [[-16.4, 3.6], [-14.2, 1.4], [14.4, 1.4], [16.8, 3.8], [15.4, 6.6], [-15.4, 6.6]];
    m.extrudeY(wellPoly, yc + s * 1.7, yc + s * 2.78, 'dark', { bevel: 0.20, wear: 0.12 });

    // 32 steel track cleats
    for (let i = 0; i < 14; i++) {
      const cx = -15.4 + i * (31.4 / 13);
      m.chamferBox(cx - 0.62, cx + 0.62, ya + 0.04, yb - 0.04, 0.16, 0.70, 'slate', { b: 0.10, wear: 0.34 });
    }
    for (let i = 0; i < 12; i++) {
      const cx = -14.2 + i * (28.6 / 11);
      m.chamferBox(cx - 0.58, cx + 0.58, ya + 0.04, yb - 0.04, 8.4, 8.95, 'slate', { b: 0.10, wear: 0.32 });
    }
    for (let i = 0; i < 3; i++) {
      const t = (i + 0.5) / 3;
      m.chamferBox(16.8 + t * 3.4 - 0.5, 16.8 + t * 3.4 + 0.5, ya + 0.06, yb - 0.06, 0.5 + t * 3.2 - 0.25, 0.5 + t * 3.2 + 0.25, 'slate', { b: 0.10 });
      m.chamferBox(-16.2 - t * 3.4 - 0.5, -16.2 - t * 3.4 + 0.5, ya + 0.06, yb - 0.06, 0.5 + t * 3.0 - 0.25, 0.5 + t * 3.0 + 0.25, 'slate', { b: 0.10 });
    }

    // 6 pairs of deep-dish steel road wheels + bolts
    for (let i = 0; i < 6; i++) {
      const wx = -13.0 + i * 5.2;
      const wz = 3.55;
      m.cylinder([wx, yc + s * 0.4, wz], [wx, yc + s * 2.85, wz], 2.35, 2.25, 'dark', 16, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.1, wz], [wx, yc + s * 3.05, wz], 1.88, 1.78, 'steel', 16, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.5, wz], [wx, yc + s * 3.22, wz], 0.96, 0.86, 'slate', 12, true, true);
      m.cylinder([wx, yc + s * 2.9, wz], [wx, yc + s * 3.36, wz], 0.46, 0.38, 'chrome', 10, true, true);
    }
    for (const [wx, wz, r] of [[17.6, 5.4, 2.25], [-17.4, 5.2, 2.25]]) {
      m.cylinder([wx, yc + s * 0.4, wz], [wx, yc + s * 2.92, wz], r, r - 0.08, 'slate', 16, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.3, wz], [wx, yc + s * 3.20, wz], r * 0.55, r * 0.48, 'steel', 12, true, true);
    }

    // 2. Signature Star-Aegis Segmented Reactive Side Skirts + Glowing Ice-Cyan Energy Rails!
    // Base armored fender bridge
    m.loftX([
      { x: -19.8, pts: [[s * 8.2, 6.2], [s * 14.4, 6.4], [s * 14.8, 9.6], [s * 13.4, 10.6], [s * 8.2, 10.6]] },
      { x: 18.6,  pts: [[s * 8.2, 6.2], [s * 14.4, 6.4], [s * 14.8, 9.6], [s * 13.4, 10.6], [s * 8.2, 10.6]] },
      { x: 22.0,  pts: [[s * 8.2, 5.4], [s * 13.8, 5.4], [s * 14.0, 8.2], [s * 12.6, 9.2], [s * 8.2, 9.4]] },
    ], 'ivory', { wear: 0.34, hardness: 0.90 });

    // 3 sculpted chamfered reactive armor pods per flank with chrome pistons & glowing cyan Star-Aegis rails!
    for (const px of [-12.2, -1.0, 10.2]) {
      m.chamferBox(px - 4.6, px + 4.6, Math.min(s * 13.6, s * 16.0), Math.max(s * 13.6, s * 16.0), 6.2, 10.8, 'ivory_hi', { b: 0.42, wear: 0.38 });
      m.chamferBox(px - 3.6, px + 3.6, Math.min(s * 14.8, s * 16.35), Math.max(s * 14.8, s * 16.35), 7.6, 9.4, 'slate', { b: 0.16 });
      // Crisp glowing ice-cyan starlight conduit bar
      m.chamferBox(px - 2.9, px + 2.9, Math.min(s * 15.8, s * 16.65), Math.max(s * 15.8, s * 16.65), 8.2, 8.9, 'core', { b: 0.08 });
      // Twin chrome hydraulic mounting bolts
      for (const dx of [-2.8, 2.8]) {
        m.cylinder([px + dx, s * 14.4, 10.4], [px + dx, s * 14.4, 11.4], 0.42, 0.36, 'chrome', 8, true, true);
      }
    }
    // Faction-colored front & rear fender accent shoulders!
    m.chamferBox(16.2, 21.6, Math.min(s * 9.8, s * 14.4), Math.max(s * 9.8, s * 14.4), 8.4, 10.4, 'team', { b: 0.28, wear: 0.34 });
    m.chamferBox(-19.4, -15.6, Math.min(s * 9.8, s * 14.4), Math.max(s * 9.8, s * 14.4), 9.4, 11.2, 'team', { b: 0.24, wear: 0.32 });

    // Twin rear Star-Aegis thruster exhaust pods with glowing cyan afterburner cores & chrome cooling fins!
    m.cylinder([-17.6, s * 6.0, 9.6], [-22.4, s * 6.0, 9.6], 2.25, 2.05, 'slate', 16, true, true, 0.14);
    m.cylinder([-21.8, s * 6.0, 9.6], [-22.9, s * 6.0, 9.6], 1.55, 1.48, 'core', 14, true, true);
    for (let f = 0; f < 3; f++) {
      m.chamferBox(-21.2 + f * 1.4, -20.6 + f * 1.4, Math.min(s * 3.8, s * 8.2), Math.max(s * 3.8, s * 8.2), 11.2, 12.6, 'steel', { b: 0.08 });
    }
    // Front twin LED tactical headlights
    m.chamferBox(20.8, 22.4, Math.min(s * 10.2, s * 12.8), Math.max(s * 10.2, s * 12.8), 6.8, 8.2, 'core', { b: 0.08 });
  }

  // 3. Central Sleek Sloped Allied MBT Chassis + Faction-Painted Front Glacis + Rear Louver Deck
  m.loftX([
    { x: -20.6, pts: [[-9.2, 4.4], [9.2, 4.4], [9.8, 10.2], [8.4, 11.6], [-8.4, 11.6], [-9.8, 10.2]] },
    { x: 12.2,  pts: [[-9.4, 4.0], [9.4, 4.0], [9.8, 10.4], [8.6, 11.8], [-8.6, 11.8], [-9.8, 10.4]] },
    { x: 19.6,  pts: [[-9.2, 4.6], [9.2, 4.6], [9.4, 8.2],  [8.0, 9.2],  [-8.0, 9.2],  [-9.4, 8.2]] },
    { x: 22.6,  pts: [[-8.0, 5.4], [8.0, 5.4], [8.2, 7.0],  [7.0, 7.8],  [-7.0, 7.8],  [-8.2, 7.0]] },
  ], 'ivory', { wear: 0.34, hardness: 0.90 });

  // Bold faction-colored sloped front glacis armor plate (12-house remap focal anchor!)
  m.loftX([
    { x: 11.2, pts: [[-8.2, 11.2], [8.2, 11.2], [7.6, 12.3], [-7.6, 12.3]] },
    { x: 18.6, pts: [[-7.8, 8.8],  [7.8, 8.8],  [7.2, 9.9],  [-7.2, 9.9]] },
    { x: 21.6, pts: [[-6.8, 7.4],  [6.8, 7.4],  [6.2, 8.3],  [-6.2, 8.3]] },
  ], 'team', { wear: 0.34, hardness: 0.90 });
  // Gold front glacis star trim bar & driver periscope hood
  m.chamferBox(19.4, 22.2, -5.8, 5.8, 6.8, 8.1, 'gold', { b: 0.18, wear: 0.36 });
  m.chamferBox(12.2, 15.8, -2.6, 2.6, 11.4, 12.9, 'slate', { b: 0.16 });
  m.chamferBox(15.2, 16.1, -1.8, 1.8, 11.7, 12.5, 'glass', { b: 0.06 });

  // Recessed rear engine cooling radiator grilles
  m.chamferBox(-18.6, -11.4, -7.2, 7.2, 11.2, 12.2, 'dark', { b: 0.14 });
  for (let i = 0; i < 6; i++) {
    const gx = -17.8 + i * 1.15;
    m.chamferBox(gx, gx + 0.52, -6.6, 6.6, 11.9, 12.45, 'steel', { b: 0.06 });
  }
  // Turret ring race collar
  m.cylinder([0.5, 0, 10.6], [0.5, 0, 12.4], 7.8, 7.4, 'slate', 24, true, true, 0.12);
  return m;
}

export function buildMtnkTurret() {
  const m = new PbrMesh();
  // Exact native MTNK muzzle: [32.643, -0.715, 12.936]
  const gunZ = 12.94;
  const gunY = -0.35;

  // Sleek low-profile Western/Allied faceted wedge turret (Abrams/Grizzly Star-Aegis silhouette!)
  m.loftX([
    { x: -13.6, pts: [[-7.6, 12.2], [7.6, 12.2], [8.2, 16.4], [6.4, 18.2], [-6.4, 18.2], [-8.2, 16.4]] },
    { x: -4.2,  pts: [[-8.6, 11.8], [8.6, 11.8], [9.4, 16.2], [7.4, 18.6], [-7.4, 18.6], [-9.4, 16.2]] },
    { x: 5.4,   pts: [[-7.8, 11.8], [7.8, 11.8], [8.4, 15.8], [6.6, 18.0], [-6.6, 18.0], [-8.4, 15.8]] },
    { x: 11.2,  pts: [[-5.4, 12.2], [5.4, 12.2], [5.8, 15.2], [4.4, 16.8], [-4.4, 16.8], [-5.8, 15.2]] },
  ], 'ivory', { wear: 0.36, hardness: 0.90 });

  // Faction-colored angular turret top crown & side cheek plates!
  m.loftX([
    { x: -9.8, pts: [[-6.0, 17.8], [6.0, 17.8], [5.4, 19.2], [-5.4, 19.2]] },
    { x: 4.8,  pts: [[-6.4, 17.6], [6.4, 17.6], [5.8, 19.0], [-5.8, 19.0]] },
    { x: 9.8,  pts: [[-4.4, 16.2], [4.4, 16.2], [3.8, 17.4], [-3.8, 17.4]] },
  ], 'team', { wear: 0.34, hardness: 0.90 });

  // Twin side Star-Aegis shoulder armor pods, glowing ice-cyan rails & swept stabilizer wings!
  for (const s of [-1, 1]) {
    m.chamferBox(-11.4, 4.6, Math.min(s * 7.8, s * 10.6), Math.max(s * 7.8, s * 10.6), 13.4, 17.6, 'ivory_hi', { b: 0.36, wear: 0.38 });
    m.chamferBox(-10.2, 2.2, Math.min(s * 9.8, s * 11.0), Math.max(s * 9.8, s * 11.0), 14.8, 16.4, 'slate', { b: 0.16 });
    m.chamferBox(-9.4, 1.4, Math.min(s * 10.5, s * 11.3), Math.max(s * 10.5, s * 11.3), 15.3, 15.95, 'core', { b: 0.08 });
    // Swept ceramic Star-Aegis stabilizer fin with cyan leading edge (signature 北辰 silhouette!)
    m.curvedArmorPlate(3, 3, (u, v) => {
      const x = -12.6 + u * 6.4 - v * 3.8;
      const y = s * (8.6 + v * 4.4);
      const z = 16.8 + v * 5.2;
      return [x, y, z];
    }, 0.72, 'ivory_hi', 'gold', 'slate', { bevelInset: 0.14, edgeWear: 0.78, hardness: 0.14, outwardHint: [0.2, s * 0.8, 0.55] });
    m.chamferBeam([-10.2, s * 9.2, 17.6], [-14.2, s * 12.8, 22.0], 0.30, 0.24, 0.24, 0.20, 'core', 'core', [1, 0, 0], 0);
    // 3 chrome rear cooling vanes
    for (let k = 0; k < 3; k++) {
      m.chamferBox(-12.2 + k * 1.8, -11.4 + k * 1.8, Math.min(s * 5.6, s * 8.4), Math.max(s * 5.6, s * 8.4), 18.2, 20.4, 'steel', { b: 0.08 });
    }
  }

  // Commander cupola, gold optical periscope sight & glowing cyan rear Star-Core reactor dome!
  m.cylinder([-2.6, -2.8, 18.4], [-2.6, -2.8, 20.2], 2.65, 2.35, 'slate', 16, true, true, 0.14);
  m.cylinder([-2.6, -2.8, 19.9], [-2.6, -2.8, 20.8], 1.85, 1.65, 'ivory_hi', 14, true, true);
  m.chamferBox(3.4, 7.6, 1.8, 5.2, 17.6, 20.2, 'slate', { b: 0.20 });
  m.chamferBox(7.2, 8.0, 2.3, 4.7, 18.1, 19.7, 'glass', { b: 0.08 });
  // Rear Star-Core reactor ring
  m.cylinder([-11.6, 0, 17.6], [-11.6, 0, 20.6], 3.1, 2.8, 'slate', 18, true, true, 0.14);
  m.cylinder([-11.6, 0, 20.2], [-11.6, 0, 21.1], 2.1, 1.95, 'core', 16, true, true);

  // Heavy precision 105mm Rail-Assisted Main Cannon ending EXACTLY at X=32.64, Z=12.94!
  m.chamferBox(8.6, 13.8, -3.4, 3.4, gunZ - 2.2, gunZ + 2.4, 'slate', { b: 0.34, wear: 0.38 });
  m.cylinder([11.8, gunY, gunZ], [18.8, gunY, gunZ], 1.85, 1.55, 'slate', 16, true, true, 0.12);
  m.cylinder([18.4, gunY, gunZ], [31.6, gunY, gunZ], 1.18, 1.02, 'steel', 16, true, true);
  // Twin gold accelerator collars + glowing cyan parallel stabilizer rails along barrel!
  for (const cx of [19.4, 24.4, 28.8]) {
    m.cylinder([cx, gunY, gunZ], [cx + 1.15, gunY, gunZ], 1.56, 1.56, 'gold', 16, true, true, 0.16);
  }
  for (const s of [-1, 1]) {
    m.cylinder([14.2, gunY + s * 1.48, gunZ + 0.35], [29.8, gunY + s * 1.32, gunZ + 0.35], 0.32, 0.28, 'core', 8, true, true);
  }
  // Machined muzzle brake terminating at X = 32.64
  m.cylinder([30.8, gunY, gunZ], [32.64, gunY, gunZ], 1.46, 1.38, 'dark', 16, true, true, 0.16);
  m.cylinder([32.45, gunY, gunZ], [32.72, gunY, gunZ], 0.72, 0.72, 'core', 10, true, true);

  return m;
}

// ============================================================================
// HTNK — 铁脊 · 熔炉 (Soviet Iron-Spine Heavy Tank Hero)
// Exact native muzzle: [30.166, 0.0, 14.570]
// ============================================================================
export function buildHtnkHull() {
  const m = new PbrMesh();

  // 1. Massive Wide Soviet Heavy Tracks + 6 Pairs Heavy Bolted Road Wheels + 34 Cleats
  for (const s of [-1, 1]) {
    const yc = s * 12.6;
    const ya = Math.min(yc - s * 3.1, yc + s * 3.1);
    const yb = Math.max(yc - s * 3.1, yc + s * 3.1);
    const trackPoly = [
      [-21.2, 4.0], [-17.4, 0.5], [18.2, 0.5], [21.8, 4.2],
      [20.6, 8.6], [15.8, 9.6], [-16.4, 9.6], [-20.0, 8.4],
    ];
    m.extrudeY(trackPoly, ya + 0.2, yb - 0.2, 'track', { capMat: 'dark', bevel: 0.40, wear: 0.28 });
    const wellPoly = [[-17.4, 4.0], [-15.2, 1.6], [15.6, 1.6], [18.0, 4.2], [16.6, 7.4], [-16.6, 7.4]];
    m.extrudeY(wellPoly, yc + s * 2.0, yc + s * 3.18, 'dark', { bevel: 0.22, wear: 0.14 });

    for (let i = 0; i < 14; i++) {
      const cx = -16.4 + i * (33.4 / 13);
      m.chamferBox(cx - 0.72, cx + 0.72, ya + 0.04, yb - 0.04, 0.20, 0.80, 'iron_dark', { b: 0.12, wear: 0.36 });
    }
    for (let i = 0; i < 12; i++) {
      const cx = -15.2 + i * (30.4 / 11);
      m.chamferBox(cx - 0.68, cx + 0.68, ya + 0.04, yb - 0.04, 9.4, 10.0, 'iron_dark', { b: 0.12, wear: 0.34 });
    }
    for (let i = 0; i < 3; i++) {
      const t = (i + 0.5) / 3;
      m.chamferBox(18.2 + t * 3.4 - 0.55, 18.2 + t * 3.4 + 0.55, ya + 0.06, yb - 0.06, 0.6 + t * 3.5 - 0.28, 0.6 + t * 3.5 + 0.28, 'iron_dark', { b: 0.10 });
      m.chamferBox(-17.4 - t * 3.4 - 0.55, -17.4 - t * 3.4 + 0.55, ya + 0.06, yb - 0.06, 0.6 + t * 3.3 - 0.28, 0.6 + t * 3.3 + 0.28, 'iron_dark', { b: 0.10 });
    }

    for (let i = 0; i < 6; i++) {
      const wx = -14.0 + i * 5.6;
      const wz = 4.0;
      m.cylinder([wx, yc + s * 0.4, wz], [wx, yc + s * 3.25, wz], 2.65, 2.55, 'dark', 16, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.4, wz], [wx, yc + s * 3.48, wz], 2.12, 2.00, 'iron_hi', 16, true, true, 0.14);
      m.cylinder([wx, yc + s * 2.9, wz], [wx, yc + s * 3.66, wz], 1.15, 1.02, 'iron_dark', 12, true, true);
      m.cylinder([wx, yc + s * 3.3, wz], [wx, yc + s * 3.82, wz], 0.56, 0.48, 'copper', 10, true, true);
    }
    for (const [wx, wz, r] of [[18.8, 6.0, 2.50], [-18.4, 5.8, 2.55]]) {
      m.cylinder([wx, yc + s * 0.4, wz], [wx, yc + s * 3.32, wz], r, r - 0.10, 'iron', 16, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.6, wz], [wx, yc + s * 3.60, wz], r * 0.56, r * 0.50, 'steel', 12, true, true);
    }

    // 2. Heavy Soviet Iron-Spine Furnace Armor Skirts + Copper Reinforcements + Molten Slits!
    m.loftX([
      { x: -21.0, pts: [[s * 9.0, 7.0], [s * 16.0, 7.2], [s * 16.4, 10.6], [s * 14.8, 11.8], [s * 9.0, 11.8]] },
      { x: 19.6,  pts: [[s * 9.0, 7.0], [s * 16.0, 7.2], [s * 16.4, 10.6], [s * 14.8, 11.8], [s * 9.0, 11.8]] },
      { x: 23.2,  pts: [[s * 9.0, 6.0], [s * 15.2, 6.0], [s * 15.4, 9.0], [s * 14.0, 10.2], [s * 9.0, 10.4]] },
    ], 'iron', { wear: 0.38, hardness: 0.88 });

    // 3 massive riveted Soviet furnace skirt blocks with copper bands & molten amber furnace slits!
    for (const px of [-11.8, 0.2, 12.2]) {
      m.chamferBox(px - 5.0, px + 5.0, Math.min(s * 15.0, s * 17.6), Math.max(s * 15.0, s * 17.6), 6.8, 11.8, 'iron_hi', { b: 0.42, wear: 0.42 });
      m.chamferBox(px - 4.0, px + 4.0, Math.min(s * 16.4, s * 17.95), Math.max(s * 16.4, s * 17.95), 8.2, 10.2, 'copper', { b: 0.16, wear: 0.36 });
      m.chamferBox(px - 3.0, px + 3.0, Math.min(s * 17.4, s * 18.25), Math.max(s * 17.4, s * 18.25), 8.85, 9.55, 'core', { b: 0.08 });
    }
    // Faction-colored front & rear heavy fender caps!
    m.chamferBox(17.6, 22.8, Math.min(s * 10.6, s * 15.8), Math.max(s * 10.6, s * 15.8), 9.2, 11.4, 'team', { b: 0.28, wear: 0.36 });
    m.chamferBox(-20.6, -16.2, Math.min(s * 10.6, s * 15.8), Math.max(s * 10.6, s * 15.8), 10.2, 12.4, 'team', { b: 0.24, wear: 0.34 });

    // Twin heavy rear furnace exhaust barrels with glowing molten afterburners & copper fins!
    m.cylinder([-16.8, s * 6.4, 10.6], [-22.6, s * 6.4, 10.6], 2.55, 2.35, 'iron_dark', 16, true, true, 0.14);
    m.cylinder([-21.8, s * 6.4, 10.6], [-23.2, s * 6.4, 10.6], 1.78, 1.70, 'core', 14, true, true);
    for (let f = 0; f < 3; f++) {
      m.chamferBox(-21.2 + f * 1.5, -20.4 + f * 1.5, Math.min(s * 4.0, s * 8.8), Math.max(s * 4.0, s * 8.8), 12.4, 14.0, 'copper', { b: 0.08 });
    }
    // Armored front ramming tusks & warm molten headlights
    m.chamferBox(22.0, 24.4, Math.min(s * 7.8, s * 10.8), Math.max(s * 7.8, s * 10.8), 5.6, 8.8, 'steel', { b: 0.20, wear: 0.48 });
    m.chamferBox(21.6, 23.2, Math.min(s * 11.4, s * 14.0), Math.max(s * 11.4, s * 14.0), 7.6, 9.2, 'core', { b: 0.08 });
  }

  // 3. Broad Heavy Soviet Cast-Steel Hull + Sloped Faction-Painted Front Glacis + Front Star
  m.loftX([
    { x: -21.6, pts: [[-10.2, 4.8], [10.2, 4.8], [10.8, 11.4], [9.2, 12.8], [-9.2, 12.8], [-10.8, 11.4]] },
    { x: 13.0,  pts: [[-10.4, 4.4], [10.4, 4.4], [10.8, 11.6], [9.4, 13.0], [-9.4, 13.0], [-10.8, 11.6]] },
    { x: 20.6,  pts: [[-10.0, 5.0], [10.0, 5.0], [10.4, 9.0],  [8.8, 10.2], [-8.8, 10.2], [-10.4, 9.0]] },
    { x: 23.8,  pts: [[-8.6, 5.8],  [8.6, 5.8],  [8.8, 7.6],   [7.6, 8.6],  [-7.6, 8.6],  [-8.8, 7.6]] },
  ], 'iron', { wear: 0.36, hardness: 0.88 });

  // Bold faction-colored front sloped armor plate + raised brass Soviet star emblem!
  m.loftX([
    { x: 12.2, pts: [[-8.8, 12.2], [8.8, 12.2], [8.2, 13.4], [-8.2, 13.4]] },
    { x: 19.8, pts: [[-8.4, 9.6],  [8.4, 9.6],  [7.8, 10.8], [-7.8, 10.8]] },
    { x: 22.8, pts: [[-7.2, 8.0],  [7.2, 8.0],  [6.6, 9.0],  [-6.6, 9.0]] },
  ], 'team', { wear: 0.36, hardness: 0.88 });
  m.starEmblem([18.0, 0, 11.6], [0.35, 0, 0.94], [1, 0, -0.35], 2.45, 1.0, 0.48, 'brass');

  // Heavy rear engine furnace radiator deck
  m.chamferBox(-19.4, -11.6, -8.0, 8.0, 12.4, 13.4, 'dark', { b: 0.16 });
  for (let i = 0; i < 6; i++) {
    const gx = -18.5 + i * 1.25;
    m.chamferBox(gx, gx + 0.56, -7.2, 7.2, 13.1, 13.75, 'steel', { b: 0.06 });
  }
  m.cylinder([0.0, 0, 11.6], [0.0, 0, 13.6], 8.6, 8.2, 'iron_dark', 24, true, true, 0.12);
  return m;
}

export function buildHtnkTurret() {
  const m = new PbrMesh();
  // Exact native HTNK muzzle: [30.166, 0.0, 14.570]
  const gunZ = 14.57;

  // Massive Brutal Soviet Cast-Iron Turret (thick sloped cheeks + heavy rear bustle!)
  m.loftX([
    { x: -14.8, pts: [[-8.8, 13.4], [8.8, 13.4], [9.4, 18.0], [7.2, 20.2], [-7.2, 20.2], [-9.4, 18.0]] },
    { x: -3.5,  pts: [[-9.8, 13.0], [9.8, 13.0], [10.6, 17.8], [8.2, 20.4], [-8.2, 20.4], [-10.6, 17.8]] },
    { x: 5.8,   pts: [[-8.8, 13.0], [8.8, 13.0], [9.4, 17.4], [7.4, 19.6], [-7.4, 19.6], [-9.4, 17.4]] },
    { x: 11.4,  pts: [[-6.2, 13.4], [6.2, 13.4], [6.6, 16.8], [5.0, 18.4], [-5.0, 18.4], [-6.6, 16.8]] },
  ], 'iron', { wear: 0.40, hardness: 0.88 });

  // Bold faction-colored turret roof armor slab
  m.loftX([
    { x: -10.8, pts: [[-6.8, 19.6], [6.8, 19.6], [6.0, 21.0], [-6.0, 21.0]] },
    { x: 5.2,   pts: [[-7.2, 19.2], [7.2, 19.2], [6.4, 20.6], [-6.4, 20.6]] },
    { x: 9.8,   pts: [[-4.8, 17.8], [4.8, 17.8], [4.2, 19.0], [-4.2, 19.0]] },
  ], 'team', { wear: 0.36, hardness: 0.88 });

  // Heavy Iron-Spine flanking reactive furnace shields, molten conduits & twin vertical furnace exhaust crowns!
  for (const s of [-1, 1]) {
    m.chamferBox(-12.4, 5.2, Math.min(s * 9.0, s * 12.0), Math.max(s * 9.0, s * 12.0), 14.6, 19.4, 'iron_hi', { b: 0.38, wear: 0.42 });
    m.chamferBox(-11.2, 2.8, Math.min(s * 11.2, s * 12.4), Math.max(s * 11.2, s * 12.4), 16.2, 17.8, 'copper', { b: 0.16 });
    m.chamferBox(-10.2, 1.8, Math.min(s * 11.9, s * 12.75), Math.max(s * 11.9, s * 12.75), 16.7, 17.35, 'core', { b: 0.08 });
    // Signature twin vertical Soviet furnace smokestack crowns with glowing molten tips!
    m.cylinder([-12.4, s * 9.8, 17.6], [-13.6, s * 10.6, 23.8], 1.65, 1.48, 'iron_dark', 14, true, true, 0.14);
    m.cylinder([-13.2, s * 10.3, 21.8], [-13.7, s * 10.7, 23.2], 1.88, 1.85, 'copper', 14, true, true, 0.14);
    m.cylinder([-13.6, s * 10.6, 23.6], [-13.8, s * 10.8, 24.3], 1.15, 1.05, 'core', 12, true, true);
    // 3 heavy steel rear radiator fins
    for (let k = 0; k < 3; k++) {
      m.chamferBox(-12.6 + k * 2.0, -11.6 + k * 2.0, Math.min(s * 6.2, s * 9.2), Math.max(s * 6.2, s * 9.2), 19.8, 22.0, 'steel', { b: 0.10 });
    }
  }

  // Heavy commander hatch cupola + Glowing Central Molten Furnace Reactor Core on rear turret bustle!
  m.cylinder([-2.2, -3.2, 20.2], [-2.2, -3.2, 22.2], 2.85, 2.55, 'iron_hi', 16, true, true, 0.14);
  m.cylinder([-2.2, -3.2, 21.8], [-2.2, -3.2, 22.8], 1.95, 1.75, 'copper', 14, true, true);
  m.cylinder([-12.2, 0, 19.2], [-12.2, 0, 22.6], 3.45, 3.10, 'iron_dark', 18, true, true, 0.14);
  m.cylinder([-12.2, 0, 22.2], [-12.2, 0, 23.3], 2.35, 2.15, 'core', 16, true, true);

  // Heavy 120mm Soviet Main Cannon with Heavy Armored Mantlet, Copper Heat Rings & Slotted Muzzle Brake ending EXACTLY at X=30.17, Z=14.57!
  m.chamferBox(8.6, 14.4, -4.4, 4.4, gunZ - 2.5, gunZ + 2.7, 'iron_hi', { b: 0.36, wear: 0.42 });
  m.cylinder([12.2, 0, gunZ], [18.4, 0, gunZ], 2.15, 1.85, 'iron_dark', 16, true, true, 0.14);
  m.cylinder([18.0, 0, gunZ], [28.6, 0, gunZ], 1.48, 1.32, 'steel', 16, true, true);
  for (const cx of [19.2, 23.6]) {
    m.cylinder([cx, 0, gunZ], [cx + 1.35, 0, gunZ], 1.92, 1.92, 'copper', 16, true, true, 0.16);
  }
  for (const s of [-1, 1]) {
    m.cylinder([14.4, s * 1.72, gunZ + 0.45], [27.2, s * 1.56, gunZ + 0.45], 0.36, 0.32, 'core', 8, true, true);
  }
  // Brutal heavy slotted muzzle brake terminating at X = 30.17
  m.chamferBox(27.6, 30.17, -2.05, 2.05, gunZ - 1.75, gunZ + 1.75, 'iron_dark', { b: 0.28, wear: 0.48 });
  m.cylinder([29.95, 0, gunZ], [30.25, 0, gunZ], 0.88, 0.88, 'core', 10, true, true);

  return m;
}

// Post-process rendered tile:
//   Extract crisp separate emissive glow mask for TankHeroSkin's live pulsing glow layer!
//   (Team panels are already rendered directly in pre-compensated #57a8ff BEFORE 2x SSAA, zero fringe!)
function convertForHouseRemapAndGlow(rgba, isAllied) {
  const n = rgba.length / 4;
  const glow = new Uint8Array(rgba.length);
  for (let i = 0; i < n; i++) {
    const k = i * 4;
    const a = rgba[k + 3];
    if (a === 0) continue;
    const r = rgba[k], g = rgba[k + 1], b = rgba[k + 2];
    const isGlow = isAllied
      ? (g >= 205 && b >= 205 && r <= 220 && (g - r) >= 30)
      : (r >= 225 && g >= 90 && b <= 120 && (r - b) >= 120);
    if (isGlow) {
      glow[k] = 255;
      glow[k + 1] = 255;
      glow[k + 2] = 255;
      glow[k + 3] = Math.round(a * 0.78);
    }
  }
  return glow;
}

function makeRenderOpts(id) {
  const allied = id === 'MTNK';
  return {
    ss: 2,
    smScale: 6.0,
    materials: allied ? MTNK_MATS : HTNK_MATS,
    aiTex: allied ? TACTICAL_TEX : HEAVY_TEX,
    aces: true,
    allowClip: true,
    teamMaxR: 228,
    teamMaxGB: 36,
    bounceLights: allied
      ? [
        { pos: [-11.6, 0, 21.0], color: [0.18, 0.88, 0.92], radius: 9.0, strength: 0.34 },
        { pos: [-22.4, 0, 9.6], color: [0.18, 0.88, 0.92], radius: 8.5, strength: 0.28 },
      ]
      : [
        { pos: [-12.2, 0, 23.0], color: [1.0, 0.44, 0.10], radius: 10.0, strength: 0.44 },
        { pos: [-22.6, 0, 10.6], color: [1.0, 0.44, 0.10], radius: 9.0, strength: 0.32 },
      ],
  };
}

export function bakeTankHero(id) {
  const allied = id === 'MTNK';
  const hullMesh = allied ? buildMtnkHull() : buildHtnkHull();
  const turMesh = allied ? buildMtnkTurret() : buildHtnkTurret();
  const rOpts = makeRenderOpts(id);

  const layers = [
    { stem: `${id.toLowerCase()}_hero_hull`, mesh: hullMesh },
    { stem: `${id.toLowerCase()}_hero_turret`, mesh: turMesh },
  ];

  const stats = [];
  for (const { stem, mesh } of layers) {
    const atlas = new Uint8Array(AW * AH * 4);
    const glowAtlas = new Uint8Array(AW * AH * 4);
    let visible = 0;

    for (let facing = 0; facing < 32; facing++) {
      // Exact native RA2 VXL camera mapping: generic frame (12 - facing + 32) % 32!
      const square = renderPbr(mesh, (12 - facing + 32) % 32, 128 * S, [OX, OY], 1.0, rOpts);
      const tileRgba = new Uint8Array(FW * FH * 4);
      for (let y = 0; y < FH; y++) {
        tileRgba.set(square.rgba.subarray(y * 128 * S * 4, (y * 128 * S + FW) * 4), y * FW * 4);
      }
      const tileGlow = convertForHouseRemapAndGlow(tileRgba, allied);

      for (let y = 0; y < FH; y++) {
        const destRow = ((Math.floor(facing / 8) * FH + y) * AW + (facing % 8) * FW) * 4;
        const srcRow = y * FW * 4;
        atlas.set(tileRgba.subarray(srcRow, srcRow + FW * 4), destRow);
        glowAtlas.set(tileGlow.subarray(srcRow, srcRow + FW * 4), destRow);
        for (let x = 0; x < FW; x++) {
          if (tileRgba[srcRow + x * 4 + 3] > 20) visible++;
        }
      }
    }
    const pngBytes = encodePng(AW, AH, atlas);
    const glowBytes = encodePng(AW, AH, glowAtlas);
    fs.writeFileSync(path.join(outDir, `${stem}.png`), pngBytes);
    fs.writeFileSync(path.join(outDir, `${stem}_glow.png`), glowBytes);
    stats.push({ stem, triangles: mesh.faces.length, visible, bytes: pngBytes.length, glowBytes: glowBytes.length });
    console.log(JSON.stringify(stats[stats.length - 1]));
  }
  return stats;
}

// Preview mode: combines hull + turret into a crisp 512px hero close-up + 4-angle sheet!
function previewTank(id, previewDir) {
  fs.mkdirSync(previewDir, { recursive: true });
  const allied = id === 'MTNK';
  const hull = allied ? buildMtnkHull() : buildHtnkHull();
  const tur = allied ? buildMtnkTurret() : buildHtnkTurret();
  const combined = new PbrMesh();
  combined.faces = [...hull.faces, ...tur.faces];

  const rOpts = makeRenderOpts(id);
  const sz = 512;
  const r = renderPbr(combined, 4, sz, [64, 78], 1.75, rOpts);
  convertForHouseRemapAndGlow(r.rgba, allied);
  const bg = new Uint8Array(sz * sz * 4);
  for (let i = 0; i < sz * sz; i++) {
    const a = r.rgba[i * 4 + 3] / 255;
    bg[i * 4] = Math.round(r.rgba[i * 4] * a + 184 * (1 - a));
    bg[i * 4 + 1] = Math.round(r.rgba[i * 4 + 1] * a + 188 * (1 - a));
    bg[i * 4 + 2] = Math.round(r.rgba[i * 4 + 2] * a + 196 * (1 - a));
    bg[i * 4 + 3] = 255;
  }
  fs.writeFileSync(path.join(previewDir, `${id.toLowerCase()}_pbr_hero.png`), encodePng(sz, sz, bg));
  console.log(JSON.stringify({ preview: id, hullTris: hull.faces.length, turTris: tur.faces.length, totalTris: combined.faces.length }));
}

if (process.argv[1] && path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url))) {
  if (process.argv.includes('--preview')) {
    const out = process.argv[process.argv.indexOf('--preview') + 1] || path.join(root, '.validation/hero-pbr-upgrade-20261202/preview');
    previewTank('MTNK', out);
    previewTank('HTNK', out);
  } else {
    const target = process.argv[2];
    if (target === 'MTNK' || target === 'HTNK') {
      bakeTankHero(target);
    } else {
      bakeTankHero('MTNK');
      bakeTankHero('HTNK');
    }
  }
}
