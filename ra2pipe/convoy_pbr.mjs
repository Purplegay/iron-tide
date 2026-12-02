// High-detail hard-surface 3D models & GGX PBR + AI triplanar bump + Clearcoat/IBL bakers
// for Convoy Heroes:
//   - HARV: 老秤 · 第九地磅 (Weighbridge Armored Miner)
//   - FV:   引片 · 雨幕放映师 (Rainscreen Optical IFV)
// Faithfully sculpted from: docs/concepts/hero-convoy-duo.png
// Coordinates: X forward, Y left, Z up (ground Z = 0).

import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh, renderPbr, projectIso, writePreviewPack, loadAiTexture,
  add, sub, mul, unit, mix3, clamp,
} from './pbr_mesh_core.mjs';

const __dir = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dir, '..');
const outFolder = path.join(root, 'iron_tide/assets/cosmetics/heroes');

const HEAVY_TEX = loadAiTexture(path.join(__dir, 'textures/heavy_industrial_armor_tex.png'));
const TACTICAL_TEX = loadAiTexture(path.join(__dir, 'textures/tactical_composite_armor_tex.png'));

const TAU = Math.PI * 2;

// ============================================================================
// CALIBRATED MATERIALS FOR convoy_surface.gdshader
// Shader rules:
//   paint (team): hue.r - hue.g >= 0.72 AND abs(hue.g - hue.b) <= 0.035  (pure crimson!)
//   cyan  (glow): hue.g - hue.r >= 0.44 AND hue.b >= 0.91 AND peak >= 0.87
//   amber (glow): hue.r - hue.b >= 0.35 AND hue.g >= 0.65 AND peak >= 0.91
// Therefore:
//   - Rust-red Soviet paint ('oxide') MUST keep G - B >= 0.16*peak so it NEVER triggers team remap!
//   - Pure 'team' uses isTeam: true (G == B <= 40, R up to 220) -> 100% faction recolor!
// ============================================================================
export const HARV_MATS = {
  oxide: {
    base: [148, 48, 22], edge: [204, 102, 52],
    metalness: 0.46, roughness: 0.34, clearcoat: 0.52, aiTex: 0.82, bump: 0.36, texScale: 22.0,
    warmMetal: true, maxR: 214, warmGap: 0.16,
  },
  oxide_dark: {
    base: [88, 30, 14], edge: [148, 70, 34],
    metalness: 0.50, roughness: 0.42, clearcoat: 0.36, aiTex: 0.76, bump: 0.30, texScale: 22.0,
    warmMetal: true, maxR: 172, warmGap: 0.16,
  },
  olive: {
    base: [68, 82, 58], edge: [132, 146, 112],
    metalness: 0.38, roughness: 0.42, clearcoat: 0.34, aiTex: 0.78, bump: 0.32, texScale: 20.0,
  },
  olive_dark: {
    base: [42, 52, 38], edge: [92, 104, 80],
    metalness: 0.42, roughness: 0.48, clearcoat: 0.26, aiTex: 0.66, bump: 0.26, texScale: 20.0,
  },
  ochre: {
    base: [206, 146, 36], edge: [244, 202, 92],
    metalness: 0.48, roughness: 0.32, clearcoat: 0.54, aiTex: 0.56, bump: 0.24, texScale: 20.0,
    warmMetal: true, maxR: 224, warmGap: 0.38,
  },
  hazard_black: {
    base: [20, 23, 28], edge: [72, 78, 88],
    metalness: 0.44, roughness: 0.44, clearcoat: 0.28, aiTex: 0.44, bump: 0.18, texScale: 18.0,
    keepNeutral: true,
  },
  armor: {
    base: [56, 64, 74], edge: [146, 156, 168],
    metalness: 0.78, roughness: 0.30, clearcoat: 0.52, aiTex: 0.78, bump: 0.32, texScale: 20.0,
    keepNeutral: true,
  },
  armor_light: {
    base: [104, 112, 122], edge: [198, 208, 220],
    metalness: 0.84, roughness: 0.24, clearcoat: 0.62, aiTex: 0.72, bump: 0.30, texScale: 18.0,
    keepNeutral: true,
  },
  dark: {
    base: [18, 22, 28], edge: [66, 74, 84],
    metalness: 0.58, roughness: 0.48, clearcoat: 0.24, aiTex: 0.44, bump: 0.18, texScale: 18.0,
    keepNeutral: true,
  },
  rubber: {
    base: [18, 20, 24], edge: [54, 58, 66],
    metalness: 0.18, roughness: 0.74, clearcoat: 0.08, aiTex: 0.34, bump: 0.16, texScale: 16.0,
    keepNeutral: true,
  },
  steel: {
    base: [122, 130, 142], edge: [226, 234, 244],
    metalness: 0.92, roughness: 0.18, clearcoat: 0.72, aiTex: 0.48, bump: 0.20, texScale: 18.0,
    keepNeutral: true,
  },
  chrome: {
    base: [192, 202, 214], edge: [252, 254, 255],
    metalness: 0.96, roughness: 0.10, clearcoat: 0.94, aiTex: 0.18, bump: 0.06, texScale: 18.0,
    keepNeutral: true,
  },
  brass: {
    base: [182, 136, 52], edge: [238, 198, 102],
    metalness: 0.90, roughness: 0.20, clearcoat: 0.76, aiTex: 0.44, bump: 0.18, texScale: 18.0,
    warmMetal: true, maxR: 222, warmGap: 0.30,
  },
  copper: {
    base: [168, 92, 42], edge: [222, 146, 82],
    metalness: 0.90, roughness: 0.22, clearcoat: 0.72, aiTex: 0.38, bump: 0.18, texScale: 18.0,
    warmMetal: true, maxR: 214, warmGap: 0.22,
  },
  dial_face: {
    base: [226, 220, 202], edge: [244, 240, 228],
    metalness: 0.08, roughness: 0.26, clearcoat: 0.84, aiTex: 0.14, bump: 0.04, texScale: 24.0,
  },
  dial_needle: {
    base: [192, 52, 24], edge: [222, 78, 38],
    metalness: 0.35, roughness: 0.30, clearcoat: 0.5, aiTex: 0,
    warmMetal: true, maxR: 212, warmGap: 0.16,
  },
  ore_gold: {
    base: [236, 166, 28], edge: [255, 226, 98],
    metalness: 0.82, roughness: 0.18, clearcoat: 0.88, aiTex: 0.32, bump: 0.22, texScale: 12.0,
    warmMetal: true, maxR: 244, warmGap: 0.42,
  },
  ore_dark: {
    base: [134, 86, 20], edge: [196, 142, 42],
    metalness: 0.66, roughness: 0.34, clearcoat: 0.48, aiTex: 0.42, bump: 0.24, texScale: 12.0,
    warmMetal: true, maxR: 196, warmGap: 0.34,
  },
  glass: {
    base: [32, 74, 88], edge: [148, 214, 234],
    metalness: 0.28, roughness: 0.08, clearcoat: 0.96, lens: true,
  },
  // Pure crimson for 12-faction house_color remapping
  team: {
    base: [182, 24, 24], edge: [224, 38, 38],
    metalness: 0.42, roughness: 0.26, clearcoat: 0.66, aiTex: 0.58, bump: 0.24, texScale: 22.0,
    isTeam: true,
  },
  // Amber emissives calibrated to convoy_surface.gdshader amber glow channel
  lamp_amber: {
    base: [255, 182, 48], edge: [255, 226, 122], emissive: true,
  },
  lamp_molten: {
    base: [255, 196, 62], edge: [255, 244, 174], emissive: true,
  },
};

export const FV_MATS = {
  ivory: {
    base: [222, 222, 214], edge: [252, 252, 248],
    metalness: 0.28, roughness: 0.26, clearcoat: 0.76, aiTex: 0.84, bump: 0.34, texScale: 24.0,
  },
  ivory_hi: {
    base: [238, 238, 232], edge: [255, 255, 252],
    metalness: 0.32, roughness: 0.22, clearcoat: 0.86, aiTex: 0.76, bump: 0.30, texScale: 22.0,
  },
  ivory_dark: {
    base: [164, 170, 172], edge: [216, 222, 224],
    metalness: 0.38, roughness: 0.34, clearcoat: 0.50, aiTex: 0.72, bump: 0.26, texScale: 22.0,
    keepNeutral: true,
  },
  navy: {
    base: [30, 44, 70], edge: [108, 138, 182],
    metalness: 0.62, roughness: 0.26, clearcoat: 0.66, aiTex: 0.68, bump: 0.26, texScale: 22.0,
    keepNeutral: true,
  },
  navy_dark: {
    base: [18, 26, 40], edge: [72, 90, 120],
    metalness: 0.62, roughness: 0.34, clearcoat: 0.44, aiTex: 0.54, bump: 0.20, texScale: 20.0,
    keepNeutral: true,
  },
  graphite: {
    base: [26, 32, 40], edge: [108, 118, 132],
    metalness: 0.74, roughness: 0.30, clearcoat: 0.46, aiTex: 0.58, bump: 0.24, texScale: 20.0,
    keepNeutral: true,
  },
  dark: {
    base: [14, 18, 24], edge: [58, 66, 78],
    metalness: 0.56, roughness: 0.46, clearcoat: 0.22, aiTex: 0.38, bump: 0.16, texScale: 18.0,
    keepNeutral: true,
  },
  rubber: {
    base: [20, 22, 26], edge: [62, 66, 74],
    metalness: 0.14, roughness: 0.76, clearcoat: 0.06, aiTex: 0.36, bump: 0.20, texScale: 16.0,
    keepNeutral: true,
  },
  steel: {
    base: [128, 138, 152], edge: [232, 242, 252],
    metalness: 0.92, roughness: 0.18, clearcoat: 0.78, aiTex: 0.44, bump: 0.18, texScale: 18.0,
    keepNeutral: true,
  },
  chrome: {
    base: [198, 208, 222], edge: [252, 255, 255],
    metalness: 0.96, roughness: 0.10, clearcoat: 0.94, aiTex: 0.14, bump: 0.06, texScale: 18.0,
    keepNeutral: true,
  },
  copper: {
    base: [192, 102, 42], edge: [244, 162, 92],
    metalness: 0.90, roughness: 0.18, clearcoat: 0.84, aiTex: 0.36, bump: 0.16, texScale: 16.0,
    warmMetal: true, maxR: 238, warmGap: 0.24,
  },
  gold: {
    base: [232, 178, 76], edge: [255, 228, 142],
    metalness: 0.92, roughness: 0.16, clearcoat: 0.88, aiTex: 0.30, bump: 0.14, texScale: 18.0,
    warmMetal: true, maxR: 250, warmGap: 0.32,
  },
  glass: {
    base: [22, 76, 114], edge: [184, 240, 255],
    metalness: 0.34, roughness: 0.05, clearcoat: 1.0, lens: true,
  },
  mirror_deep: {
    base: [42, 84, 134], edge: [168, 218, 252],
    metalness: 0.76, roughness: 0.06, clearcoat: 1.0, lens: true,
  },
  mirror_sky: {
    base: [108, 174, 226], edge: [238, 250, 255],
    metalness: 0.70, roughness: 0.04, clearcoat: 1.0, lens: true,
  },
  mirror_horizon: {
    base: [238, 192, 126], edge: [255, 242, 204],
    metalness: 0.55, roughness: 0.06, clearcoat: 1.0, warmMetal: true, maxR: 248, warmGap: 0.24,
  },
  team: {
    base: [196, 20, 20], edge: [232, 32, 32],
    metalness: 0.44, roughness: 0.24, clearcoat: 0.72, aiTex: 0.56, bump: 0.24, texScale: 22.0,
    isTeam: true,
  },
  optic_cyan: {
    base: [66, 232, 255], edge: [204, 252, 255], emissive: true,
  },
  lamp_amber: {
    base: [255, 194, 68], edge: [255, 238, 164], emissive: true,
  },
};

// ============================================================================
// PART 1: HARV — 老秤 · 第九地磅 (20,000+ tri Heavy Industrial Armored Miner)
// Concept anchors (docs/concepts/hero-convoy-duo.png right):
//   - Heavy tracked chassis w/ 6 deep-dish steel road wheels & 38 grouser cleats
//   - Front oxide-red hazard bumper with yellow/black chevron stripes + twin warm headlights
//   - Olive-drab armored forward cab with slatted grille, divided safety glass & yellow safety rail
//   - Rear splayed oxide-red ore hopper with heavy olive/steel vertical ribs & faceted gleaming gold ore
//   - Oversized cast-iron & brass weighbridge pressure dials on both flanks (needle tracks load!)
//   - Towering rear-pivoted lattice truss crane boom + huge twin gear drums + chrome hydraulic rams
//   - Oversized heavy red-star molten ingot crusher jaw with hazard stripes & glowing furnace vents
// ============================================================================
export function buildHarvBody(pose) {
  const loaded = [1, 2, 6, 7].includes(pose);
  const pressing = [2, 5, 7, 8].includes(pose);
  const halfPress = [7, 8].includes(pose);
  const kick = [3, 6].includes(pose);
  const hotPress = pose === 2 || pose === 7;

  const m = new PbrMesh();

  // --------------------------------------------------------------------------
  // 1. HEAVY TRACKED UNDERCARRIAGE (6 pairs deep-dish road wheels + 36 cleats)
  // --------------------------------------------------------------------------
  for (const s of [-1, 1]) {
    const yc = s * 13.6;
    const yIn = yc - s * 3.1;
    const yOut = yc + s * 3.1;
    const ya = Math.min(yIn, yOut), yb = Math.max(yIn, yOut);

    // Sculpted chamfered heavy Soviet track belt silhouette
    const trackPoly = [
      [-26.2, 4.6], [-21.8, 0.7], [21.6, 0.7], [25.8, 4.8],
      [24.6, 9.6], [19.4, 10.6], [-20.4, 10.6], [-25.0, 9.5],
    ];
    m.extrudeY(trackPoly, ya + 0.25, yb - 0.25, 'rubber', { capMat: 'dark', bevel: 0.45, wear: 0.26 });

    // Recessed inner wheel well
    const wellPoly = [
      [-21.8, 4.4], [-19.2, 1.9], [19.2, 1.9], [21.8, 4.6],
      [20.6, 8.2], [-20.6, 8.2],
    ];
    m.extrudeY(wellPoly, yc + s * 2.0, yc + s * 3.18, 'dark', { bevel: 0.25, wear: 0.14 });

    // 38 raised heavy steel track grouser plates wrapping bottom, ramps & top
    for (let i = 0; i < 16; i++) {
      const cx = -20.8 + i * (41.6 / 15);
      m.chamferBox(cx - 0.78, cx + 0.78, ya + 0.05, yb - 0.05, 0.28, 0.92, 'armor', { b: 0.14, wear: 0.36 });
    }
    for (let i = 0; i < 14; i++) {
      const cx = -19.2 + i * (38.4 / 13);
      m.chamferBox(cx - 0.75, cx + 0.75, ya + 0.05, yb - 0.05, 10.35, 11.02, 'armor', { b: 0.14, wear: 0.34 });
    }
    for (let i = 0; i < 4; i++) {
      const t = (i + 0.5) / 4;
      const fx = 21.6 + t * 4.2, fz = 0.8 + t * 4.1;
      m.chamferBox(fx - 0.65, fx + 0.65, ya + 0.08, yb - 0.08, fz - 0.35, fz + 0.35, 'armor', { b: 0.12, wear: 0.32 });
      const rx = -21.8 - t * 4.2, rz = 0.8 + t * 3.9;
      m.chamferBox(rx - 0.65, rx + 0.65, ya + 0.08, yb - 0.08, rz - 0.35, rz + 0.35, 'armor', { b: 0.12, wear: 0.32 });
    }

    // 6 pairs of multi-tiered heavy steel road wheels + 6 bolts per hub
    for (let i = 0; i < 6; i++) {
      const wx = -17.5 + i * 7.0;
      const wz = 4.65;
      m.cylinder([wx, yc + s * 0.4, wz], [wx, yc + s * 3.28, wz], 2.95, 2.86, 'dark', 18, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.5, wz], [wx, yc + s * 3.52, wz], 2.38, 2.24, 'armor', 18, true, true, 0.14);
      m.cylinder([wx, yc + s * 2.9, wz], [wx, yc + s * 3.68, wz], 1.56, 1.44, 'olive_dark', 14, true, true);
      m.cylinder([wx, yc + s * 3.2, wz], [wx, yc + s * 3.88, wz], 0.82, 0.72, 'steel', 12, true, true);
      for (let b = 0; b < 6; b++) {
        const ang = (b * TAU) / 6;
        const bx = wx + Math.cos(ang) * 1.18, bz = wz + Math.sin(ang) * 1.18;
        m.cylinder([bx, yc + s * 3.45, bz], [bx, yc + s * 3.86, bz], 0.22, 0.18, 'steel', 6, true, true);
      }
    }
    // Front idler & rear heavy toothed drive sprocket
    for (const [wx, wz, rad] of [[22.6, 6.8, 2.75], [-22.8, 6.6, 2.85]]) {
      m.cylinder([wx, yc + s * 0.5, wz], [wx, yc + s * 3.32, wz], rad, rad - 0.1, 'armor', 18, true, true, 0.12);
      m.cylinder([wx, yc + s * 2.7, wz], [wx, yc + s * 3.62, wz], rad * 0.62, rad * 0.56, 'steel', 14, true, true);
      m.cylinder([wx, yc + s * 3.2, wz], [wx, yc + s * 3.88, wz], rad * 0.30, rad * 0.24, 'brass', 10, true, true);
    }

    // Heavy armored oxide-red track mudguard / side skirt deck with riveted segments
    m.loftX([
      { x: -25.4, pts: [[s * 9.8, 9.2], [s * 17.2, 9.4], [s * 17.5, 11.4], [s * 16.2, 12.6], [s * 9.8, 12.6]] },
      { x: -20.0, pts: [[s * 9.8, 9.2], [s * 17.6, 9.4], [s * 17.9, 11.6], [s * 16.4, 13.0], [s * 9.8, 13.0]] },
      { x: 20.5,  pts: [[s * 9.8, 9.2], [s * 17.6, 9.4], [s * 17.9, 11.6], [s * 16.4, 13.0], [s * 9.8, 13.0]] },
      { x: 26.2,  pts: [[s * 9.8, 8.2], [s * 16.8, 8.2], [s * 17.2, 10.2], [s * 15.8, 11.4], [s * 9.8, 11.6]] },
    ], 'oxide', { wear: 0.36, hardness: 0.88 });

    // Segmented dark steel fender armor blocks & faction-color side stripe plates
    for (const fx of [-18.5, -6.5, 5.5, 17.0]) {
      m.chamferBox(fx - 4.4, fx + 4.4, Math.min(s * 11.6, s * 16.6), Math.max(s * 11.6, s * 16.6), 12.5, 13.65, 'oxide_dark', { b: 0.28, wear: 0.34 });
      m.chamferBox(fx - 3.6, fx + 3.6, Math.min(s * 12.4, s * 16.0), Math.max(s * 12.4, s * 16.0), 13.5, 14.05, 'armor', { b: 0.14, wear: 0.30 });
    }
    // Distinct pure-crimson faction color plates on rear & front fender shoulders (12-house remap!)
    m.chamferBox(-21.8, -14.8, Math.min(s * 13.2, s * 17.2), Math.max(s * 13.2, s * 17.2), 11.8, 14.25, 'team', { b: 0.22, wear: 0.32 });
    m.chamferBox(13.6, 20.4, Math.min(s * 13.2, s * 17.2), Math.max(s * 13.2, s * 17.2), 11.6, 13.9, 'team', { b: 0.22, wear: 0.32 });

    // Yellow industrial safety handrails & boarding step ladder beside the cab (concept signature!)
    const railY = s * 15.8;
    for (const rx of [6.5, 12.8, 19.2, 24.0]) {
      m.cylinder([rx, railY, 13.2], [rx, railY, 17.6], 0.30, 0.28, 'ochre', 8);
    }
    m.cylinder([6.2, railY, 17.5], [24.2, railY, 17.5], 0.34, 0.34, 'ochre', 8);
    m.cylinder([6.2, railY, 15.5], [24.2, railY, 15.5], 0.24, 0.24, 'ochre', 8);
    // Side step ladder below cab rail
    for (const sz of [7.8, 9.8, 11.8]) {
      m.chamferBox(10.5, 14.5, Math.min(s * 16.6, s * 17.8), Math.max(s * 16.6, s * 17.8), sz - 0.22, sz + 0.22, 'steel', { b: 0.08 });
    }
  }

  // --------------------------------------------------------------------------
  // 2. CENTRAL ARMORED CHASSIS TUB + FRONT HAZARD BUMPER & TWIN WARM HEADLIGHTS
  // --------------------------------------------------------------------------
  m.loftX([
    { x: -25.2, pts: [[-10.6, 5.2], [10.6, 5.2], [11.4, 12.4], [-11.4, 12.4]] },
    { x: 20.5,  pts: [[-10.6, 4.8], [10.6, 4.8], [11.4, 12.6], [-11.4, 12.6]] },
    { x: 25.8,  pts: [[-11.2, 5.4], [11.2, 5.4], [11.8, 11.8], [-11.8, 11.8]] },
    { x: 27.6,  pts: [[-10.6, 6.0], [10.6, 6.0], [11.0, 10.6], [-11.0, 10.6]] },
  ], 'oxide', { wear: 0.32, hardness: 0.88 });

  // Iconic heavy front bumper beam with alternating yellow/oxide industrial hazard stripes!
  m.chamferBox(25.2, 28.4, -12.6, 12.6, 5.6, 10.4, 'oxide_dark', { b: 0.45, wear: 0.36 });
  for (let i = -4; i <= 4; i++) {
    const y0 = i * 2.4 - 0.85, y1 = i * 2.4 + 0.85;
    const matH = (i & 1) === 0 ? 'ochre' : 'oxide';
    m.chamferBox(27.4, 28.75, y0, y1, 6.2, 9.8, matH, { b: 0.14, wear: 0.30 });
  }
  // Twin heavy forged steel front tow shackles
  for (const s of [-1, 1]) {
    m.torus([29.1, s * 7.8, 7.6], 1.25, 0.38, 'steel', 14, 8, { axis: [0, 1, 0], wear: 0.65 });
    m.cylinder([27.8, s * 6.8, 7.8], [27.8, s * 8.8, 7.8], 0.55, 0.55, 'armor', 8);
    // Armored recessed glowing warm amber headlights (with steel guard cage!)
    m.chamferBox(24.2, 27.8, Math.min(s * 9.8, s * 14.6), Math.max(s * 9.8, s * 14.6), 9.6, 13.0, 'armor', { b: 0.25, wear: 0.38 });
    m.chamferBox(27.2, 28.25, Math.min(s * 10.5, s * 13.9), Math.max(s * 10.5, s * 13.9), 10.3, 12.3, 'lamp_amber', { b: 0.12 });
    // Horizontal steel headlight guard bars
    for (const lz of [10.8, 11.7]) {
      m.cylinder([28.4, s * 10.2, lz], [28.4, s * 14.2, lz], 0.18, 0.18, 'dark', 6);
    }
  }

  // --------------------------------------------------------------------------
  // 3. OLIVE-DRAB SOVIET INDUSTRIAL ARMORED CAB (Front-left offset, turret on front-right!)
  //    Matches concept: olive-green armored cab, slatted radiator grille, divided armored glass
  // --------------------------------------------------------------------------
  const cabY = -4.2;
  // Lower engine hood & radiator block
  m.loftX([
    { x: 9.2,  pts: [[cabY - 6.8, 12.2], [cabY + 6.8, 12.2], [cabY + 6.4, 17.6], [cabY - 6.4, 17.6]] },
    { x: 18.6, pts: [[cabY - 6.6, 12.2], [cabY + 6.6, 12.2], [cabY + 6.2, 17.4], [cabY - 6.2, 17.4]] },
    { x: 24.8, pts: [[cabY - 6.0, 12.0], [cabY + 6.0, 12.0], [cabY + 5.6, 16.4], [cabY - 5.6, 16.4]] },
    { x: 26.2, pts: [[cabY - 5.4, 11.8], [cabY + 5.4, 11.8], [cabY + 5.0, 15.2], [cabY - 5.0, 15.2]] },
  ], 'olive', { wear: 0.34, hardness: 0.90 });

  // Heavy recessed armored radiator grille on cab nose (7 dark horizontal louver slats)
  m.chamferBox(24.6, 26.5, cabY - 4.4, cabY + 4.4, 12.3, 15.6, 'dark', { b: 0.18 });
  for (let i = 0; i < 6; i++) {
    const gz = 12.6 + i * 0.52;
    m.chamferBox(25.2, 26.75, cabY - 4.0, cabY + 4.0, gz, gz + 0.24, 'steel', { b: 0.06 });
  }

  // Upper armored cab cabin with slanted forward windshield & reinforced steel roof visor
  m.loftX([
    { x: 8.6,  pts: [[cabY - 6.2, 16.8], [cabY + 6.2, 16.8], [cabY + 5.6, 22.8], [cabY - 5.6, 22.8]] },
    { x: 17.4, pts: [[cabY - 6.0, 16.8], [cabY + 6.0, 16.8], [cabY + 5.4, 22.6], [cabY - 5.4, 22.6]] },
    { x: 21.4, pts: [[cabY - 5.6, 16.4], [cabY + 5.6, 16.4], [cabY + 5.0, 19.6], [cabY - 5.0, 19.6]] },
  ], 'olive', { wear: 0.34, hardness: 0.88 });

  // Armored sloped windscreen glazing with central & side reinforced frames
  m.curvedArmorPlate(3, 5, (u, v) => {
    const x = 17.3 + u * 3.8;
    const y = cabY + (v - 0.5) * 9.8;
    const z = 22.0 - u * 4.4;
    return [x, y, z];
  }, 0.55, 'glass', 'olive_dark', 'dark', { bevelInset: 0.12, edgeWear: 0.55, hardness: 0.18, outwardHint: [0.75, 0, 0.65] });
  // Windshield divider mullions & armored sun visor brow
  for (const dy of [-4.6, 0.0, 4.6]) {
    m.chamferBeam([17.1, cabY + dy, 22.3], [21.3, cabY + dy, 17.4], 0.44, 0.42, 0.44, 0.42, 'olive_dark', 'steel', [0, 0, 1], 0.65);
  }
  m.chamferBox(16.6, 21.2, cabY - 5.8, cabY + 5.8, 22.2, 23.1, 'olive_dark', { b: 0.22, wear: 0.38 });
  // Side armored cab windows
  for (const ws of [-1, 1]) {
    m.chamferBox(10.6, 16.2, cabY + ws * 5.65, cabY + ws * 6.25, 18.2, 21.4, 'glass', { b: 0.12 });
  }
  // Cab roof cooling louver deck & twin amber cab beacon lights
  m.chamferBox(9.8, 16.2, cabY - 4.4, cabY + 4.4, 22.6, 23.45, 'armor', { b: 0.16, wear: 0.34 });
  for (let i = 0; i < 6; i++) {
    const lx = 10.6 + i * 0.95;
    m.chamferBox(lx, lx + 0.42, cabY - 3.6, cabY + 3.6, 23.35, 23.82, 'steel', { b: 0.06 });
  }
  // Vertical heavy exhaust stack rising behind cab
  m.cylinder([8.8, cabY - 6.8, 13.5], [8.8, cabY - 6.8, 25.2], 0.85, 0.85, 'armor', 12, true, true);
  m.cylinder([8.8, cabY - 6.8, 16.2], [8.8, cabY - 6.8, 22.6], 1.18, 1.18, 'dark', 12, true, true);
  m.cylinder([8.8, cabY - 6.8, 25.0], [7.8, cabY - 7.4, 26.4], 0.80, 0.72, 'steel', 10, true, false);

  // Turret mounting ring platform on front-right (strictly preserves live mount [15, 6.3, 14]!)
  m.cylinder([15.0, 6.3, 11.8], [15.0, 6.3, 14.3], 5.1, 4.7, 'armor', 24, true, true, 0.12);
  m.cylinder([15.0, 6.3, 13.8], [15.0, 6.3, 14.55], 4.2, 4.0, 'steel', 20, true, true);

  // --------------------------------------------------------------------------
  // 4. SPLAYED HEAVY ORE HOPPER (Oxide-red sloped armor + olive/steel ribs + GOLDEN ORE!)
  // --------------------------------------------------------------------------
  // Hopper floor & thick trapezoidal sloped side walls (splayed outward like concept art!)
  m.chamferBox(-25.8, 6.8, -11.4, 11.4, 11.4, 13.2, 'dark', { b: 0.30 });
  for (const s of [-1, 1]) {
    // Splayed outer armored hopper wall (curvedArmorPlate guarantees outward normal!)
    m.curvedArmorPlate(6, 4, (u, v) => {
      const x = -26.2 + u * 33.4;
      const y = s * (11.2 + v * 5.8);
      const z = 12.2 + v * 11.4 + (1 - u) * 0.8;
      return [x, y, z];
    }, 1.35, 'oxide', 'oxide_dark', 'dark', {
      bevelInset: 0.12, edgeWear: 0.72, hardness: 0.18, outwardHint: [0, s * 0.9, -0.3],
    });
    // Heavy steel top hopper rim rail with yellow/brass edge cap
    m.chamferBeam([-26.8, s * 17.0, 24.4], [7.4, s * 17.0, 23.6], 1.15, 0.95, 1.15, 0.95, 'armor', 'ochre', [0, 0, 1], 0.78);
    // 5 heavy exterior slanted olive-drab & steel structural buttress ribs along hopper flanks!
    for (const rx of [-23.4, -16.2, -9.0, -1.8, 4.8]) {
      const topZ = 23.6 + ((-rx + 7.2) / 33.4) * 0.8;
      m.chamferBeam([rx, s * 11.6, 12.4], [rx, s * 17.4, topZ], 1.10, 0.95, 1.25, 1.05, 'olive', 'steel', [1, 0, 0], 0.75);
      // Heavy bolts on each rib
      for (const frac of [0.28, 0.62, 0.88]) {
        const by = s * (11.6 + frac * 6.0);
        const bz = 12.4 + frac * (topZ - 12.4);
        m.cylinder([rx, by, bz], [rx, by + s * 0.75, bz], 0.34, 0.28, 'steel', 6, true, true);
      }
    }
  }
  // Sloped armored rear tailgate wall + rear vertical ribs
  m.curvedArmorPlate(4, 5, (u, v) => {
    const x = -25.8 - u * 3.0;
    const y = (v - 0.5) * (22.6 + u * 10.6);
    const z = 12.2 + u * 12.2;
    return [x, y, z];
  }, 1.35, 'oxide', 'armor', 'dark', {
    bevelInset: 0.12, edgeWear: 0.70, hardness: 0.18, outwardHint: [-0.95, 0, -0.25],
  });
  for (const ry of [-8.5, 0, 8.5]) {
    m.chamferBeam([-25.8, ry, 12.4], [-28.8, ry * 1.3, 24.4], 1.15, 0.95, 1.15, 0.95, 'olive', 'steel', [0, 1, 0], 0.72);
  }
  // Front hopper bulkhead separating cab & ore bin
  m.chamferBox(5.6, 7.6, -14.2, 14.2, 12.6, 22.4, 'oxide_dark', { b: 0.35, wear: 0.34 });

  // Gleaming multi-faceted golden ore heap when laden!
  if (loaded) {
    // Base mound of rich golden ore
    m.loftX([
      { x: -24.5, pts: [[-11.8, 13.5], [11.8, 13.5], [13.2, 22.8], [6.5, 25.8], [-6.5, 25.8], [-13.2, 22.8]] },
      { x: -12.0, pts: [[-12.2, 13.5], [12.2, 13.5], [13.8, 24.2], [7.2, 28.4], [-7.2, 28.4], [-13.8, 24.2]] },
      { x: -1.5,  pts: [[-11.6, 13.5], [11.6, 13.5], [13.0, 23.2], [6.2, 26.8], [-6.2, 26.8], [-13.0, 23.2]] },
      { x: 5.0,   pts: [[-10.4, 13.5], [10.4, 13.5], [11.0, 19.6], [4.0, 22.0], [-4.0, 22.0], [-11.0, 19.6]] },
    ], 'ore_dark', { wear: 0.42, hardness: 0.95 });

    // 16 jagged crystal gold ore boulders protruding above the rim!
    const nuggets = [
      [-20.5, -6.5, 23.2, 3.8, 5.4, 'ore_gold'], [-19.0, 5.2, 23.6, 4.1, 5.8, 'ore_gold'],
      [-15.2, -1.0, 25.2, 4.6, 6.8, 'ore_gold'], [-13.5, -8.8, 23.4, 3.6, 5.0, 'ore_dark'],
      [-11.8, 8.2, 23.8, 3.9, 5.4, 'ore_gold'],  [-9.0, -3.5, 26.4, 4.8, 7.2, 'ore_gold'],
      [-7.4, 4.5, 26.0, 4.4, 6.4, 'ore_gold'],   [-4.2, -8.0, 23.2, 3.4, 4.8, 'ore_dark'],
      [-2.8, 0.5, 25.6, 4.3, 6.2, 'ore_gold'],   [-1.0, 7.6, 23.0, 3.5, 5.0, 'ore_gold'],
      [1.8, -4.5, 22.8, 3.4, 4.8, 'ore_gold'],   [2.2, 3.6, 22.4, 3.2, 4.5, 'ore_dark'],
      [-17.2, -9.4, 22.6, 3.2, 4.4, 'ore_gold'], [-16.0, 9.6, 22.8, 3.2, 4.6, 'ore_gold'],
      [-10.5, 1.5, 27.6, 3.8, 5.6, 'ore_gold'],  [-5.5, -0.8, 27.2, 3.5, 5.2, 'ore_gold'],
    ];
    for (const [nx, ny, nz, nr, nh, matO] of nuggets) {
      m.cylinder([nx, ny, nz - 2.6], [nx + 0.6, ny - 0.4, nz + nh * 0.55], nr, nr * 0.52, matO, 5, false, true);
      m.cylinder([nx + 0.6, ny - 0.4, nz + nh * 0.52], [nx + 0.9, ny - 0.5, nz + nh * 0.95], nr * 0.52, 0.4, 'ore_gold', 5, false, true);
    }
  }

  // --------------------------------------------------------------------------
  // 5. OVERSIZED CAST-IRON & BRASS WEIGHBRIDGE PRESSURE DIALS ON BOTH FLANKS
  //    Concept signature: huge industrial round gauge with bolts, enamel face, ticks, red needle & copper pipes!
  // --------------------------------------------------------------------------
  for (const s of [-1, 1]) {
    const dx = -2.2, dy = s * 15.8, dz = 21.8;
    // Heavy cast-iron mounting bracket housing
    m.chamferBox(dx - 5.2, dx + 5.2, Math.min(dy - s * 2.2, dy + s * 1.2), Math.max(dy - s * 2.2, dy + s * 1.2), dz - 5.2, dz + 5.2, 'olive_dark', { b: 0.45, wear: 0.36 });
    // Deep machined steel outer bezel + brass trim ring
    m.cylinder([dx, dy, dz], [dx, dy + s * 2.5, dz], 5.65, 5.55, 'armor_light', 28, true, true, 0.14);
    m.cylinder([dx, dy + s * 2.1, dz], [dx, dy + s * 2.75, dz], 5.15, 5.05, 'brass', 28, true, true, 0.10);
    // Clean recessed ivory-enamel dial face
    m.cylinder([dx, dy + s * 2.55, dz], [dx, dy + s * 2.86, dz], 4.55, 4.55, 'dial_face', 28, true, true);
    // 8 outer bezel hex bolts
    for (let b = 0; b < 8; b++) {
      const ang = (b * TAU) / 8 + Math.PI / 8;
      const bx = dx + Math.cos(ang) * 5.25, bz = dz + Math.sin(ang) * 5.25;
      m.cylinder([bx, dy + s * 2.45, bz], [bx, dy + s * 2.95, bz], 0.34, 0.28, 'steel', 6, true, true);
    }
    // High-contrast radial gauge graduation ticks (270-degree sweep)
    const faceY = dy + s * 2.94;
    for (let k = 0; k <= 16; k++) {
      const a = Math.PI * 1.25 - (k * Math.PI * 1.5) / 16;
      const major = k % 4 === 0;
      const rIn = major ? 3.10 : 3.58;
      const rOut = 4.18;
      m.chamferBeam(
        [dx + rIn * Math.cos(a), faceY, dz + rIn * Math.sin(a)],
        [dx + rOut * Math.cos(a), faceY, dz + rOut * Math.sin(a)],
        major ? 0.19 : 0.11, 0.14, major ? 0.19 : 0.11, 0.14, 'dark', 'dark', [0, s, 0], 0,
      );
    }
    // Bold dynamic red needle (points left when empty, sweeps right-up when loaded/pressing!)
    const nAng = pressing ? -0.18 : loaded ? 0.42 : 2.55;
    m.chamferBeam(
      [dx - 0.9 * Math.cos(nAng), faceY + s * 0.18, dz - 0.9 * Math.sin(nAng)],
      [dx + 3.65 * Math.cos(nAng), faceY + s * 0.18, dz + 3.65 * Math.sin(nAng)],
      0.34, 0.18, 0.12, 0.14, 'dial_needle', 'dial_needle', [0, s, 0], 0.2,
    );
    m.cylinder([dx, faceY, dz], [dx, faceY + s * 0.45, dz], 0.72, 0.56, 'dark', 12, true, true);
    m.cylinder([dx, faceY + s * 0.35, dz], [dx, faceY + s * 0.56, dz], 0.34, 0.28, 'brass', 10, true, true);
    // Twin copper hydraulic gauge pipes dropping from dial bottom into chassis!
    for (const pxOff of [-1.4, 1.4]) {
      m.tubeStrip([
        [dx + pxOff, dy + s * 1.5, dz - 5.2],
        [dx + pxOff, dy + s * 1.8, dz - 7.8],
        [dx + pxOff, dy + s * 0.4, dz - 9.4],
      ], 0.44, 'copper', 8);
    }
  }

  // --------------------------------------------------------------------------
  // 6. TOWERING REAR-PIVOTED LATTICE TRUSS CRANE BOOM + TWIN GEAR DRUMS + HYDRAULICS
  //    Concept centerpiece: massive Soviet red steel truss arm arching forward from rear turret drum!
  // --------------------------------------------------------------------------
  const boomLift = kick ? 3.2 : pressing ? -2.8 : halfPress ? -1.4 : 0.0;
  const boomReach = kick ? -3.6 : pressing ? 2.2 : halfPress ? 1.0 : 0.0;

  // Rear heavy gantry tower A-frame uprights & huge pivot gear drums (X ≈ -14.. -21, Z ≈ 32..37)
  const pivotX = -15.5, pivotZ = 33.8;
  for (const s of [-1, 1]) {
    // Heavy rear A-frame truss legs anchored to hopper chassis
    m.chamferBeam([-22.5, s * 11.4, 15.0], [pivotX, s * 8.6, pivotZ], 2.1, 1.8, 1.9, 1.6, 'oxide', 'armor', [0, 1, 0], 0.72);
    m.chamferBeam([-7.2, s * 11.2, 16.0], [pivotX, s * 8.6, pivotZ], 1.75, 1.55, 1.65, 1.45, 'oxide_dark', 'armor', [0, 1, 0], 0.70);
    // Massive cast-steel rotary winch gear drums flanking pivot axle
    m.cylinder([pivotX, s * 6.4, pivotZ], [pivotX, s * 11.6, pivotZ], 5.4, 5.2, 'armor', 24, true, true, 0.14);
    m.cylinder([pivotX, s * 10.6, pivotZ], [pivotX, s * 12.2, pivotZ], 4.2, 3.9, 'oxide_dark', 20, true, true, 0.12);
    m.cylinder([pivotX, s * 11.6, pivotZ], [pivotX, s * 12.8, pivotZ], 2.4, 2.1, 'brass', 16, true, true);
    m.cylinder([pivotX, s * 12.4, pivotZ], [pivotX, s * 13.4, pivotZ], 1.15, 0.95, 'steel', 12, true, true);
    // Ring of 10 perimeter bolts recessed flush onto gear drum rim
    for (let b = 0; b < 10; b++) {
      const ang = (b * TAU) / 10;
      const bx = pivotX + Math.cos(ang) * 4.35, bz = pivotZ + Math.sin(ang) * 4.35;
      m.cylinder([bx, s * 11.4, bz], [bx, s * 11.95, bz], 0.32, 0.28, 'steel', 6, true, true);
    }
    // Lower front hydraulic lift cylinders pushing boom up from behind the cab!
    const ramBase = [4.5, s * 6.8, 17.5];
    const ramTip = [1.5 + boomReach * 0.45, s * 5.6, 29.2 + boomLift * 0.45];
    const ramMid = mix3(ramBase, ramTip, 0.56);
    m.cylinder(ramBase, ramMid, 1.55, 1.48, 'oxide', 14, true, true, 0.10);
    m.cylinder(ramMid, ramTip, 0.88, 0.85, 'chrome', 12, true, true);
    m.cylinder(ramBase, mix3(ramBase, ramTip, 0.08), 1.85, 1.85, 'brass', 12, true, true);
  }
  // Central heavy pivot axle shaft
  m.cylinder([pivotX, -10.5, pivotZ], [pivotX, 10.5, pivotZ], 3.2, 3.2, 'dark', 18, true, true);

  // Main arching lattice-truss boom extending from rear pivot forward over the cab!
  const elbowX = 4.2 + boomReach * 0.55;
  const elbowZ = 37.8 + boomLift * 0.55;
  const wristX = 18.8 + boomReach;
  const wristZ = 31.2 + boomLift;

  for (const s of [-1, 1]) {
    const by = s * 5.2;
    // Upper and lower thick oxide-red truss chord beams (rear -> elbow -> wrist)
    m.chamferBeam([pivotX, by, pivotZ + 2.4], [elbowX, by, elbowZ + 1.8], 1.25, 1.15, 1.18, 1.08, 'oxide', 'armor', [0, 0, 1], 0.72);
    m.chamferBeam([pivotX, by, pivotZ - 2.6], [elbowX, by, elbowZ - 3.6], 1.20, 1.10, 1.15, 1.05, 'oxide_dark', 'armor', [0, 0, 1], 0.72);
    // Elbow -> wrist descending forward boom chords
    m.chamferBeam([elbowX, by, elbowZ + 1.8], [wristX, by * 0.88, wristZ + 2.0], 1.22, 1.12, 1.25, 1.15, 'oxide', 'armor', [0, 0, 1], 0.74);
    m.chamferBeam([elbowX, by, elbowZ - 3.6], [wristX, by * 0.88, wristZ - 2.6], 1.18, 1.08, 1.18, 1.08, 'oxide_dark', 'armor', [0, 0, 1], 0.72);

    // 5 diagonal X-truss lattice web struts between upper & lower chords (real openwork silhouette!)
    for (let j = 0; j < 4; j++) {
      const t0 = j / 4, t1 = (j + 1) / 4;
      const pTop0 = [pivotX + (elbowX - pivotX) * t0, by, pivotZ + 2.4 + (elbowZ - pivotZ - 0.6) * t0];
      const pBot0 = [pivotX + (elbowX - pivotX) * t0, by, pivotZ - 2.6 + (elbowZ - pivotZ - 1.0) * t0];
      const pTop1 = [pivotX + (elbowX - pivotX) * t1, by, pivotZ + 2.4 + (elbowZ - pivotZ - 0.6) * t1];
      const pBot1 = [pivotX + (elbowX - pivotX) * t1, by, pivotZ - 2.6 + (elbowZ - pivotZ - 1.0) * t1];
      m.chamferBeam(pBot0, pTop1, 0.65, 0.58, 0.65, 0.58, 'oxide', 'copper', [0, 1, 0], 0.60);
      m.chamferBeam(pTop0, pBot1, 0.58, 0.52, 0.58, 0.52, 'oxide_dark', 'armor', [0, 1, 0], 0.55);
      m.chamferBeam(pBot1, pTop1, 0.62, 0.58, 0.62, 0.58, 'armor', 'steel', [1, 0, 0], 0.62);
    }
    // 2 diagonal struts on forward elbow-to-wrist boom section
    for (let j = 0; j < 2; j++) {
      const t0 = j / 2, t1 = (j + 1) / 2;
      const pTop0 = [elbowX + (wristX - elbowX) * t0, by * (1 - 0.12 * t0), elbowZ + 1.8 + (wristZ - elbowZ + 0.2) * t0];
      const pBot0 = [elbowX + (wristX - elbowX) * t0, by * (1 - 0.12 * t0), elbowZ - 3.6 + (wristZ - elbowZ + 1.0) * t0];
      const pTop1 = [elbowX + (wristX - elbowX) * t1, by * (1 - 0.12 * t1), elbowZ + 1.8 + (wristZ - elbowZ + 0.2) * t1];
      const pBot1 = [elbowX + (wristX - elbowX) * t1, by * (1 - 0.12 * t1), elbowZ - 3.6 + (wristZ - elbowZ + 1.0) * t1];
      m.chamferBeam(pBot0, pTop1, 0.68, 0.62, 0.68, 0.62, 'oxide', 'copper', [0, 1, 0], 0.62);
    }

    // Twin overhead heavy hydraulic actuators atop the lattice boom (oxide cylinder + chrome piston!)
    const topCylA = [pivotX + 2.5, s * 2.7, pivotZ + 4.4];
    const topCylB = [elbowX + 3.2, s * 2.7, elbowZ + 3.4];
    const topCylMid = mix3(topCylA, topCylB, 0.62);
    m.cylinder(topCylA, topCylMid, 1.55, 1.50, 'oxide', 14, true, true, 0.12);
    m.cylinder(topCylMid, topCylB, 0.86, 0.84, 'chrome', 12, true, true);
    m.cylinder(topCylMid, mix3(topCylMid, topCylB, 0.10), 1.72, 1.72, 'brass', 12, true, true);
  }
  // Cross-bracing tie bars across boom top & elbow joint drum
  for (const frac of [0.25, 0.55, 0.85]) {
    const cx = pivotX + (elbowX - pivotX) * frac;
    const cz = pivotZ + 2.2 + (elbowZ - pivotZ - 0.5) * frac;
    m.chamferBeam([cx, -5.4, cz], [cx, 5.4, cz], 0.78, 0.72, 0.78, 0.72, 'armor', 'steel', [0, 0, 1], 0.65);
  }
  m.cylinder([elbowX, -6.6, elbowZ - 0.8], [elbowX, 6.6, elbowZ - 0.8], 2.75, 2.75, 'armor', 18, true, true, 0.12);
  m.cylinder([elbowX, -7.2, elbowZ - 0.8], [elbowX, 7.2, elbowZ - 0.8], 1.55, 1.55, 'brass', 14, true, true);

  // --------------------------------------------------------------------------
  // 7. MASSIVE SOVIET RED-STAR MOLTEN INGOT CRUSHER HEAD & HEAVY JAWS
  //    Concept focal point: huge red-armored crusher housing with golden 5-point star,
  //    glowing molten furnace vents on flanks, thick steel hazard-striped jaws & incandescent ore core!
  // --------------------------------------------------------------------------
  const headX = wristX + 4.2;
  const headZ = wristZ - 2.6;

  // Heavy beveled red-oxide crusher head housing (sloped front brow carrying the iconic 5-point star!)
  m.loftX([
    { x: wristX - 1.2, pts: [[-5.6, headZ - 3.0], [5.6, headZ - 3.0], [6.2, headZ + 3.4], [4.6, headZ + 5.2], [-4.6, headZ + 5.2], [-6.2, headZ + 3.4]] },
    { x: headX + 2.6,  pts: [[-6.0, headZ - 3.8], [6.0, headZ - 3.8], [6.6, headZ + 2.6], [5.0, headZ + 4.6], [-5.0, headZ + 4.6], [-6.6, headZ + 2.6]] },
    { x: headX + 5.4,  pts: [[-5.2, headZ - 4.2], [5.2, headZ - 4.2], [5.6, headZ + 1.2], [4.2, headZ + 2.6], [-4.2, headZ + 2.6], [-5.6, headZ + 1.2]] },
  ], 'oxide', { wear: 0.38, hardness: 0.88 });

  // Faction-colored armor trim stripe across crusher shoulder
  m.chamferBox(wristX - 0.6, headX + 1.6, -5.8, 5.8, headZ + 4.5, headZ + 5.45, 'team', { b: 0.22, wear: 0.34 });

  // ICONIC RAISED GOLDEN-BRASS 5-POINT SOVIET STAR EMBLEM ON CRUSHER HEAD TOP BROW!
  m.starEmblem([headX + 0.6, 0, headZ + 4.95], [0.28, 0, 0.96], [1, 0, -0.28], 3.35, 1.38, 0.72, 'brass');

  // Side glowing molten furnace radiator louvers on crusher head (amber glow in concept!)
  for (const s of [-1, 1]) {
    m.chamferBox(wristX + 0.5, headX + 2.2, Math.min(s * 6.0, s * 6.8), Math.max(s * 6.0, s * 6.8), headZ - 1.8, headZ + 2.4, 'dark', { b: 0.14 });
    for (let j = 0; j < 4; j++) {
      const gx = wristX + 1.2 + j * 1.35;
      m.chamferBox(gx, gx + 0.78, Math.min(s * 6.3, s * 7.05), Math.max(s * 6.3, s * 7.05), headZ - 1.3, headZ + 1.9,
        hotPress || loaded ? 'lamp_amber' : 'copper', { b: 0.08 });
    }
    // Side brass actuator pins on crusher head
    m.cylinder([wristX + 0.2, s * 5.8, headZ + 2.8], [wristX + 0.2, s * 7.2, headZ + 2.8], 1.25, 1.15, 'steel', 12, true, true);
  }

  // Heavy articulated twin steel ingot crusher jaws (upper jaw with hazard stripes + lower anvil jaw!)
  const jawOpen = pressing ? 2.15 : halfPress ? 2.95 : 4.15;
  const jawTipX = headX + 11.2;
  const jawMidZ = headZ - 4.4;

  // UPPER HEAVY BEVELED STEEL JAW WITH YELLOW/BLACK HAZARD STRIPES!
  const uJawZ = jawMidZ + jawOpen;
  m.loftX([
    { x: headX + 3.0, pts: [[-6.4, uJawZ - 0.8], [6.4, uJawZ - 0.8], [6.0, uJawZ + 3.2], [-6.0, uJawZ + 3.2]] },
    { x: headX + 7.8, pts: [[-6.6, uJawZ - 1.5], [6.6, uJawZ - 1.5], [6.2, uJawZ + 2.6], [-6.2, uJawZ + 2.6]] },
    { x: jawTipX,     pts: [[-5.8, uJawZ - 3.4], [5.8, uJawZ - 3.4], [5.2, uJawZ + 0.8], [-5.2, uJawZ + 0.8]] },
  ], 'armor_light', { wear: 0.48, hardness: 0.88 });
  // Yellow/black industrial hazard chevron bars on top of upper jaw (exact concept detail!)
  for (let i = -2; i <= 2; i++) {
    const matJ = (i & 1) === 0 ? 'ochre' : 'hazard_black';
    m.chamferBox(headX + 4.2, headX + 8.8, i * 2.2 - 0.92, i * 2.2 + 0.92, uJawZ + 2.35, uJawZ + 3.2, matJ, { b: 0.10, wear: 0.34 });
  }
  // Thick steel crushing teeth on upper jaw underside
  for (const ty of [-3.8, 0, 3.8]) {
    m.chamferBox(headX + 7.4, jawTipX - 0.5, ty - 1.15, ty + 1.15, uJawZ - 4.1, uJawZ - 1.9, 'steel', { b: 0.16, wear: 0.58 });
  }

  // LOWER HEAVY STEEL ANVIL JAW + SIDE CLAMP CHEEKS
  const lJawZ = jawMidZ - jawOpen;
  m.loftX([
    { x: headX + 2.8, pts: [[-6.0, lJawZ - 2.8], [6.0, lJawZ - 2.8], [6.2, lJawZ + 0.8], [-6.2, lJawZ + 0.8]] },
    { x: headX + 7.6, pts: [[-6.0, lJawZ - 2.4], [6.0, lJawZ - 2.4], [6.2, lJawZ + 1.4], [-6.2, lJawZ + 1.4]] },
    { x: jawTipX - 0.5, pts: [[-5.2, lJawZ - 1.0], [5.2, lJawZ - 1.0], [5.4, lJawZ + 2.4], [-5.4, lJawZ + 2.4]] },
  ], 'armor_light', { wear: 0.48, hardness: 0.88 });
  for (const s of [-1, 1]) {
    m.chamferBox(headX + 3.4, jawTipX - 1.4, Math.min(s * 5.2, s * 7.0), Math.max(s * 5.2, s * 7.0), lJawZ - 1.0, uJawZ + 1.0, 'armor', { b: 0.25, wear: 0.42 });
    m.cylinder([headX + 4.8, s * 6.4, jawMidZ], [headX + 4.8, s * 7.45, jawMidZ], 1.45, 1.32, 'steel', 12, true, true);
  }

  // INCANDESCENT MOLTEN HOT-INGOT CORE INSIDE THE JAWS (sculpted ingot bar gripped by steel jaws!)
  if (hotPress || loaded) {
    const ingotX0 = headX + 5.2;
    const ingotX1 = hotPress ? jawTipX + 2.0 : headX + 8.8;
    const ingotR = hotPress ? 2.10 : 1.55;
    m.chamferBox(ingotX0, ingotX1, -ingotR * 1.15, ingotR * 1.15, jawMidZ - ingotR * 0.72, jawMidZ + ingotR * 0.72,
      hotPress ? 'lamp_molten' : 'lamp_amber', { b: 0.38 });
  } else {
    // Recessed warm furnace chamber even when cold
    m.chamferBox(headX + 3.8, headX + 6.8, -3.0, 3.0, jawMidZ - 1.6, jawMidZ + 1.6, 'copper', { b: 0.20 });
  }

  return m;
}

// HARV Independent Rotating Auto-Cannon Turret (Pose 4, mounted at [15, 6.3, 14])
export function buildHarvGun() {
  const m = new PbrMesh();
  // Heavy cast-steel turret base ring & sloped armored oxide-red mantlet housing
  m.cylinder([0, 0, -0.4], [0, 0, 2.2], 4.2, 3.9, 'armor', 20, true, true, 0.14);
  m.loftX([
    { x: -4.8, pts: [[-3.4, 1.8], [3.4, 1.8], [3.8, 4.6], [2.4, 6.2], [-2.4, 6.2], [-3.8, 4.6]] },
    { x: 1.8,  pts: [[-3.8, 1.8], [3.8, 1.8], [4.2, 4.8], [2.8, 6.4], [-2.8, 6.4], [-4.2, 4.8]] },
    { x: 4.8,  pts: [[-3.0, 2.2], [3.0, 2.2], [3.2, 4.6], [2.0, 5.6], [-2.0, 5.6], [-3.2, 4.6]] },
  ], 'oxide', { wear: 0.36, hardness: 0.88 });
  // Faction-colored turret roof cap + brass optical sight
  m.chamferBox(-3.4, 2.2, -2.2, 2.2, 5.9, 6.85, 'team', { b: 0.20, wear: 0.32 });
  m.chamferBox(-0.8, 2.4, 2.6, 4.2, 4.4, 6.1, 'olive', { b: 0.16 });
  m.cylinder([2.2, 3.4, 5.2], [2.8, 3.4, 5.2], 0.62, 0.58, 'glass', 10, true, true);
  // Heavy rotary industrial barrel with 5 machined copper cooling fins & perforated muzzle brake
  m.cylinder([3.6, 0, 4.0], [13.6, 0, 4.0], 1.32, 1.18, 'steel', 16, true, true);
  for (let i = 0; i < 5; i++) {
    const fx = 5.2 + i * 1.45;
    m.cylinder([fx, 0, 4.0], [fx + 0.65, 0, 4.0], 1.85, 1.82, 'copper', 16, true, true, 0.16);
  }
  m.cylinder([13.2, 0, 4.0], [15.4, 0, 4.0], 1.62, 1.54, 'armor', 16, true, true, 0.14);
  m.cylinder([15.2, 0, 4.0], [15.6, 0, 4.0], 0.72, 0.68, 'lamp_amber', 10, true, true);
  return m;
}

// ============================================================================
// PART 2: FV — 引片 · 雨幕放映师 (20,000+ tri 6x6 Optical Recon IFV)
// Concept anchors (docs/concepts/hero-convoy-duo.png left):
//   - Heavy sloped ivory-white & stealth-navy/faction-blue 6x6 armored recon vehicle
//   - 6 oversized rugged deep-tread off-road tires with bolted steel rims & arched fenders
//   - Faceted sloped armored front glacis, inset twin warm halogen headlights, tow shackles
//   - Compact armored side vision slits, louvered rear engine vents, panel seams & rivets
//   - Rear-mounted precision bronze/copper optical gimbal turret + twin V-angled rainscreen
//     reflective projection mirror wings (folded in cruise, spread wide in projection!)
//   - 3 interchangeable live weapon turrets (rack / gun / repair) mounted at [1, 0, 15.3]
// ============================================================================
export function buildFvBody(openAmt) {
  const m = new PbrMesh();

  // --------------------------------------------------------------------------
  // 1. 6 OVERSIZED RUGGED DEEP-TREAD OFF-ROAD WHEELS (3 per side, 26 lugs each!)
  // --------------------------------------------------------------------------
  for (const s of [-1, 1]) {
    for (const wx of [-15.8, -0.4, 15.2]) {
      const wz = 5.9;
      const yIn = s * 9.8, yOut = s * 15.8;
      // Wide rounded rubber tire carcass + sidewall shoulder rib
      m.cylinder([wx, yIn, wz], [wx, yOut, wz], 5.80, 5.68, 'rubber', 26, true, true, 0.16);
      m.torus([wx, yOut - s * 0.45, wz], 4.65, 0.42, 'rubber', 24, 8, { axis: [0, 1, 0], wear: 0.25 });
      // 26 deep sculptural off-road staggered chevron tread lugs!
      for (let j = 0; j < 26; j++) {
        const a = (j * TAU) / 26;
        const ca = Math.cos(a), sa = Math.sin(a);
        const rLug = 5.88;
        const pA = [wx + rLug * ca, yIn + s * 0.35, wz + rLug * sa];
        const pB = [wx + rLug * Math.cos(a + 0.13), yOut - s * 0.35, wz + rLug * Math.sin(a + 0.13)];
        m.chamferBeam(pA, pB, 0.50, 0.34, 0.50, 0.34, 'rubber', 'dark', [ca, 0, sa], 0.28);
      }
      // Deep-dish armored steel wheel rim + 8 chrome lug bolts + brass center hub cap
      m.cylinder([wx, yOut - s * 1.4, wz], [wx, yOut + s * 0.28, wz], 3.85, 3.62, 'steel', 22, true, true, 0.18);
      m.cylinder([wx, yOut - s * 0.5, wz], [wx, yOut + s * 0.55, wz], 2.70, 2.48, 'graphite', 18, true, true);
      m.cylinder([wx, yOut + s * 0.22, wz], [wx, yOut + s * 0.88, wz], 1.32, 1.12, 'steel', 14, true, true);
      m.cylinder([wx, yOut + s * 0.68, wz], [wx, yOut + s * 1.08, wz], 0.62, 0.52, 'gold', 10, true, true);
      for (let b = 0; b < 8; b++) {
        const ang = (b * TAU) / 8;
        const bx = wx + Math.cos(ang) * 2.02, bz = wz + Math.sin(ang) * 2.02;
        m.cylinder([bx, yOut + s * 0.35, bz], [bx, yOut + s * 0.80, bz], 0.25, 0.20, 'chrome', 6, true, true);
      }
      // Heavy independent suspension axle + twin shock struts
      m.cylinder([wx, s * 5.8, wz], [wx, yIn + s * 0.4, wz], 1.20, 1.20, 'graphite', 10, true, true);
      m.cylinder([wx - 1.1, s * 10.6, wz + 1.4], [wx - 0.8, s * 9.8, 11.6], 0.65, 0.65, 'steel', 8, true, true);
      m.cylinder([wx + 1.1, s * 10.6, wz + 1.4], [wx + 0.8, s * 9.8, 11.6], 0.58, 0.58, 'copper', 8, true, true);
    }
  }

  // --------------------------------------------------------------------------
  // 2. SCULPTED ASYMMETRIC 6x6 RECON APC HULL (Long Sloped Front Glacis + Tall Rear Cabin!)
  //    Clearly distinct front nose vs tall rear compartment — matches concept silhouette 1:1!
  // --------------------------------------------------------------------------
  // Dark armored lower V-hull tub & front skid plate
  m.loftX([
    { x: -24.4, pts: [[-9.8, 6.2], [9.8, 6.2], [11.8, 10.6], [-11.8, 10.6]] },
    { x: 18.8,  pts: [[-10.0, 5.4], [10.0, 5.4], [12.0, 10.4], [-12.0, 10.4]] },
    { x: 26.8,  pts: [[-8.8, 7.0], [8.8, 7.0], [10.8, 10.2], [-10.8, 10.2]] },
  ], 'graphite', { wear: 0.28, hardness: 0.90 });

  // Main Polar-Ivory faceted armored APC hull (tall rear compartment sloping smoothly to low front nose!)
  m.loftX([
    { x: -24.8, pts: [[-11.8, 10.0], [11.8, 10.0], [13.2, 14.2], [10.6, 18.4], [-10.6, 18.4], [-13.2, 14.2]] },
    { x: -16.5, pts: [[-12.2, 9.8],  [12.2, 9.8],  [13.8, 14.2], [11.0, 18.6], [-11.0, 18.6], [-13.8, 14.2]] },
    { x: 3.8,   pts: [[-12.2, 9.8],  [12.2, 9.8],  [13.8, 14.0], [10.8, 18.2], [-10.8, 18.2], [-13.8, 14.0]] },
    { x: 14.8,  pts: [[-11.8, 9.6],  [11.8, 9.6],  [13.0, 12.6], [9.8, 15.2],  [-9.8, 15.2],  [-13.0, 12.6]] },
    { x: 24.4,  pts: [[-10.6, 8.8],  [10.6, 8.8],  [11.4, 11.4], [8.6, 12.6],  [-8.6, 12.6],  [-11.4, 11.4]] },
    { x: 27.6,  pts: [[-9.4, 8.4],   [9.4, 8.4],   [10.0, 10.0], [7.6, 11.0],  [-7.6, 11.0],  [-10.0, 10.0]] },
  ], 'ivory', { wear: 0.34, hardness: 0.88 });

  // Signature raised sloped armored front glacis hood plate (matches concept twin hood seams!)
  m.curvedArmorPlate(5, 5, (u, v) => {
    const x = 6.2 + u * 19.6;
    const halfW = 8.8 - u * 1.4;
    const y = (v - 0.5) * 2.0 * halfW;
    const z = 18.2 - u * 6.5 - Math.pow(u, 1.8) * 0.45;
    return [x, y, z];
  }, 0.72, 'ivory_hi', 'ivory_dark', 'dark', { bevelInset: 0.12, edgeWear: 0.72, hardness: 0.16, outwardHint: [0.35, 0, 0.94] });
  // Twin longitudinal front glacis armor seam ribs + dark recessed driver periscope slot!
  for (const s of [-1, 1]) {
    m.chamferBeam([7.6, s * 6.6, 17.8], [24.8, s * 5.8, 11.8], 0.48, 0.42, 0.44, 0.38, 'ivory_dark', 'steel', [0, 0, 1], 0.72);
  }
  // Recessed dark armored front driver visor slit (signature dark horizontal bar on concept glacis!)
  m.chamferBox(11.4, 15.4, -5.2, 5.2, 15.6, 17.3, 'dark', { b: 0.18 });
  for (const vy of [-3.0, 0.0, 3.0]) {
    m.chamferBox(14.5, 16.0, vy - 1.25, vy + 1.25, 15.9, 16.85, 'glass', { b: 0.08 });
  }
  // Recessed glacis inspection hatch & twin forged front steel tow shackles on nose
  m.chamferBox(17.8, 22.0, -3.6, 3.6, 13.0, 13.9, 'graphite', { b: 0.12 });
  for (const s of [-1, 1]) {
    m.torus([28.0, s * 6.0, 8.6], 1.10, 0.32, 'steel', 14, 8, { axis: [0, 1, 0], wear: 0.68 });
    m.cylinder([26.8, s * 5.1, 8.8], [26.8, s * 6.9, 8.8], 0.45, 0.45, 'graphite', 8);
    // Concept twin warm halogen dual-lamp headlight clusters with dark steel protective grilles!
    m.chamferBox(24.6, 27.4, Math.min(s * 7.2, s * 11.8), Math.max(s * 7.2, s * 11.8), 9.2, 11.5, 'dark', { b: 0.18 });
    m.chamferBox(26.9, 27.75, Math.min(s * 7.7, s * 9.4), Math.max(s * 7.7, s * 9.4), 9.7, 11.0, 'lamp_amber', { b: 0.08 });
    m.chamferBox(26.9, 27.75, Math.min(s * 9.7, s * 11.3), Math.max(s * 9.7, s * 11.3), 9.7, 11.0, 'lamp_amber', { b: 0.08 });
    m.cylinder([27.9, s * 7.4, 10.35], [27.9, s * 11.6, 10.35], 0.16, 0.16, 'dark', 6);
  }

  // HEAVY SCULPTED FACTION-COLORED WHEEL FENDERS WITH DARK RUBBER TRIM SEAMS (ZERO RED FRINGE!)
  // Concept signature: forward fender extends all the way forward over front nose & headlights,
  // while mid & rear fenders form bold armored trapezoidal wheel arches!
  for (const s of [-1, 1]) {
    // 1) Extended wrap-around front nose wing fender (X: +8.8 -> +27.0!)
    const frontPoly = [
      [8.6, 9.2], [11.2, 13.6], [20.6, 13.2], [26.6, 11.6],
      [26.6, 10.2], [20.2, 11.8], [18.8, 11.4], [11.8, 11.6], [9.8, 8.6],
    ];
    // Dark rubber gasket backing separates faction paint cleanly from ivory hull (prevents 1px red AA bleed!)
    m.extrudeY(frontPoly, Math.min(s * 10.8, s * 12.2), Math.max(s * 10.8, s * 12.2), 'dark', {
      sideMat: 'dark', capMat: 'dark', bevel: 0.20,
    });
    m.extrudeY(frontPoly, Math.min(s * 11.8, s * 16.8), Math.max(s * 11.8, s * 16.8), 'team', {
      sideMat: 'team', capMat: 'team', bevel: 0.30, wear: 0.34,
    });
    m.chamferBox(11.6, 20.0, Math.min(s * 12.0, s * 12.8), Math.max(s * 12.0, s * 12.8), 13.0, 13.9, 'dark', { b: 0.10 });

    // 2) Mid & rear bold trapezoidal wheel arch fenders (with dark rubber gasket collar!)
    for (const fx of [-15.8, -0.4]) {
      const fPoly = [
        [fx - 6.8, 9.2], [fx - 4.6, 13.6], [fx + 4.6, 13.6], [fx + 6.8, 9.2],
        [fx + 5.2, 8.6], [fx + 3.4, 11.8], [fx - 3.4, 11.8], [fx - 5.2, 8.6],
      ];
      m.extrudeY(fPoly, Math.min(s * 10.8, s * 12.2), Math.max(s * 10.8, s * 12.2), 'dark', {
        sideMat: 'dark', capMat: 'dark', bevel: 0.20,
      });
      m.extrudeY(fPoly, Math.min(s * 11.8, s * 16.8), Math.max(s * 11.8, s * 16.8), 'team', {
        sideMat: 'team', capMat: 'team', bevel: 0.32, wear: 0.34,
      });
      // Crisp gunmetal top shoulder trim strip with bolts
      m.chamferBox(fx - 3.8, fx + 3.8, Math.min(s * 12.2, s * 13.2), Math.max(s * 12.2, s * 13.2), 13.3, 14.0, 'dark', { b: 0.10 });
    }

    // Side hull armored recessed louvers, side viewing slits & stowage rail (concept detail!)
    for (const sx of [-19.6, -8.2, 4.2]) {
      m.chamferBox(sx - 2.6, sx + 2.6, Math.min(s * 12.2, s * 13.7), Math.max(s * 12.2, s * 13.7), 14.4, 16.8, 'graphite', { b: 0.16 });
      for (let l = 0; l < 4; l++) {
        m.chamferBox(sx - 2.1, sx + 2.1, Math.min(s * 12.9, s * 14.0), Math.max(s * 12.9, s * 14.0), 14.7 + l * 0.48, 14.92 + l * 0.48, 'steel', { b: 0.05 });
      }
    }
    // Roof grab rails & flush titanium hull rivets along upper flank
    m.cylinder([-21.5, s * 10.8, 18.8], [1.8, s * 10.8, 18.6], 0.24, 0.24, 'steel', 8, true, true);
    for (const rx of [-21.0, -11.0, -1.0]) {
      m.cylinder([rx, s * 10.6, 17.8], [rx, s * 10.8, 18.9], 0.22, 0.22, 'graphite', 6, true, true);
    }

    // Tall rear engine deck armored vents & twin vertical exhaust mufflers
    m.chamferBox(-23.6, -17.2, Math.min(s * 4.4, s * 9.8), Math.max(s * 4.4, s * 9.8), 18.0, 18.9, 'navy_dark', { b: 0.16 });
    for (let j = 0; j < 6; j++) {
      const vx = -22.9 + j * 1.0;
      m.chamferBox(vx, vx + 0.44, Math.min(s * 5.0, s * 9.2), Math.max(s * 5.0, s * 9.2), 18.7, 19.2, 'steel', { b: 0.05 });
    }
    // Rear twin armored tail bumper blocks & discreet rear cyan optical beacons
    m.chamferBox(-25.6, -24.2, Math.min(s * 6.8, s * 10.8), Math.max(s * 6.8, s * 10.8), 10.2, 13.0, 'graphite', { b: 0.16 });
    m.chamferBox(-25.8, -25.1, Math.min(s * 7.6, s * 10.0), Math.max(s * 7.6, s * 10.0), 11.4, 12.4, 'optic_cyan', { b: 0.06 });
  }
  // Tall rear armored crew access ramp door with heavy steel hinges & center tread steps (distinct tail!)
  m.chamferBox(-25.5, -24.0, -5.8, 5.8, 10.4, 17.4, 'ivory_dark', { b: 0.24, wear: 0.38 });
  m.chamferBox(-25.9, -24.8, -4.4, 4.4, 11.2, 16.4, 'graphite', { b: 0.14 });
  for (const hz of [12.4, 15.2]) {
    m.chamferBox(-26.1, -24.6, -5.2, 5.2, hz - 0.35, hz + 0.35, 'steel', { b: 0.08 });
  }

  // Forward-mid turret mounting ring collar (strictly preserves live mount [1, 0, 15.3]!)
  m.cylinder([1.0, 0, 15.2], [1.0, 0, 18.4], 6.4, 5.8, 'navy', 26, true, true, 0.16);
  m.cylinder([1.0, 0, 18.0], [1.0, 0, 18.8], 5.2, 5.0, 'steel', 22, true, true);

  // --------------------------------------------------------------------------
  // 3. REAR-MOUNTED PRECISION BRONZE OPTICAL GIMBAL & TWIN BUTTERFLY V-SHAPED MIRROR WINGS!
  //    Concept centerpiece: ornate copper/bronze optical drum on rear roof + two sweeping,
  //    razor-tapered V-shaped reflective wings (clearly V-angled even in cruise, wide in projection!)
  // --------------------------------------------------------------------------
  const gimX = -12.6, gimZ = 18.4;
  // Stepped dark armored pedestal + machined copper/bronze rotary azimuth drum + gold gear ring
  m.cylinder([gimX, 0, gimZ - 0.5], [gimX, 0, gimZ + 1.6], 5.2, 4.8, 'navy_dark', 24, true, true, 0.14);
  m.cylinder([gimX, 0, gimZ + 1.4], [gimX, 0, gimZ + 4.4], 3.9, 3.6, 'copper', 24, true, true, 0.14);
  m.torus([gimX, 0, gimZ + 2.8], 4.0, 0.36, 'gold', 24, 8, { axis: [0, 0, 1], ribCount: 16, ribAmp: 0.06, wear: 0.5 });
  m.cylinder([gimX, 0, gimZ + 4.1], [gimX, 0, gimZ + 5.6], 2.9, 2.4, 'gold', 20, true, true, 0.12);
  // Prominent forward-facing bronze cylindrical optical projector barrel with glowing cyan lens!
  m.cylinder([gimX + 1.4, 0, gimZ + 3.2], [gimX + 5.0, 0, gimZ + 3.2], 2.05, 1.92, 'copper', 20, true, true, 0.14);
  m.torus([gimX + 4.4, 0, gimZ + 3.2], 2.02, 0.28, 'gold', 20, 8, { axis: [1, 0, 0], wear: 0.65 });
  m.cylinder([gimX + 4.8, 0, gimZ + 3.2], [gimX + 5.6, 0, gimZ + 3.2], 1.46, 1.38, 'optic_cyan', 16, true, true);

  // Twin sweeping butterfly-wing V-angled holographic rainscreen mirrors!
  // Always form a crisp unmistakable V silhouette (narrow V in cruise, majestic wide V in projection!)
  for (const s of [-1, 1]) {
    const spreadY = 4.6 + openAmt * 3.4;
    const liftZ = 22.4 + openAmt * 1.4;
    const tipY = spreadY + 8.6 + openAmt * 4.4;
    const tipZ = liftZ + 9.2 + openAmt * 2.4;

    // Curved twin bronze/copper articulated support struts cradling mirror root
    m.chamferBeam([gimX, s * 2.2, gimZ + 2.6], [gimX - 0.4, s * spreadY, liftZ - 0.4], 1.05, 0.95, 0.85, 0.80, 'copper', 'gold', [0, 0, 1], 0.78);
    m.chamferBeam([gimX - 1.4, s * 2.8, gimZ + 1.8], [gimX - 1.2, s * (spreadY + 2.4), liftZ + 1.6], 0.65, 0.58, 0.55, 0.50, 'gold', 'copper', [0, 0, 1], 0.72);
    m.cylinder([gimX - 0.3, s * 2.6, gimZ + 2.0], [gimX - 0.8, s * (spreadY + 1.0), liftZ - 0.8], 0.46, 0.42, 'chrome', 10, true, true);
    // Wing-root optical emitter housing with glowing sapphire lens
    m.cylinder([gimX - 3.2, s * spreadY, liftZ - 0.2], [gimX + 2.2, s * spreadY, liftZ - 0.2], 1.85, 1.78, 'navy', 16, true, true, 0.14);
    m.cylinder([gimX + 1.8, s * spreadY, liftZ - 0.2], [gimX + 2.8, s * spreadY, liftZ - 0.2], 1.62, 1.54, 'gold', 16, true, true);
    m.cylinder([gimX + 2.6, s * spreadY, liftZ - 0.2], [gimX + 3.1, s * spreadY, liftZ - 0.2], 1.18, 1.12, 'optic_cyan', 14, true, true);

    // Tapered razor-angled butterfly mirror sail (narrow at inner root, sweeping wide & sharply pointed at outer tip!)
    const wingPt = (u, v) => {
      // u: chord (rear -> front), v: span (root 0 -> outer tip 1)
      const chord = 6.8 + v * 6.4;
      const xStart = (gimX - 3.4) - v * 2.8;
      const x = xStart + u * chord;
      const y = s * (spreadY - 0.5 + v * (tipY - spreadY + 0.5));
      const z = liftZ + v * (tipZ - liftZ) + u * (1.2 + v * 0.9);
      return [x, y, z];
    };
    // Back armored mirror housing (navy + steel backing) & upper reflective sky-blue prism face
    m.curvedArmorPlate(4, 5, wingPt, 0.76, 'mirror_deep', 'ivory_hi', 'navy', {
      bevelInset: 0.12, edgeWear: 0.78, hardness: 0.12, outwardHint: [0.68, -s * 0.52, 0.50],
    });
    // Multi-layered sky-reflection prism bands inside the mirror pane (deep blue -> sky blue -> warm horizon glow!)
    m.curvedArmorPlate(3, 4, (u, v) => {
      const p = wingPt(0.14 + u * 0.74, 0.12 + v * 0.76);
      return [p[0] + 0.18, p[1] - s * 0.14, p[2] + 0.12];
    }, 0.14, 'mirror_sky', 'mirror_sky', 'mirror_deep', {
      bevelInset: 0.08, edgeWear: 0.30, hardness: 0.08, outwardHint: [0.68, -s * 0.52, 0.50],
    });
    m.curvedArmorPlate(2, 3, (u, v) => {
      const p = wingPt(0.46 + u * 0.36, 0.16 + v * 0.44);
      return [p[0] + 0.28, p[1] - s * 0.22, p[2] + 0.18];
    }, 0.10, 'mirror_horizon', 'mirror_horizon', 'mirror_sky', {
      bevelInset: 0.06, edgeWear: 0.20, hardness: 0.08, outwardHint: [0.68, -s * 0.52, 0.50],
    });

    // Crisp chamfered ivory-steel outer frame rails + gold corner brackets around all 4 edges!
    const corners = [[0, 0], [1, 0], [1, 1], [0, 1]].map(([u, v]) => wingPt(u, v));
    for (let e = 0; e < 4; e++) {
      m.chamferBeam(corners[e], corners[(e + 1) % 4], 0.52, 0.46, 0.52, 0.46, 'ivory_hi', 'steel', [1, 0, 0], 0.80);
    }
    // Fine glowing cyan optical projection lattice ribs across mirror surface
    for (const vf of [0.35, 0.70]) {
      const a = wingPt(0.10, vf), b = wingPt(0.90, vf);
      m.chamferBeam([a[0] + 0.24, a[1] - s * 0.18, a[2] + 0.14], [b[0] + 0.24, b[1] - s * 0.18, b[2] + 0.14], 0.14, 0.12, 0.14, 0.12, 'optic_cyan', 'optic_cyan', [1, 0, 0], 0);
    }
    m.cylinder(wingPt(0.06, 0.02), wingPt(0.94, 0.02), 0.68, 0.68, 'copper', 12, true, true);
  }

  return m;
}

// FV 3 Interchangeable Live Turrets (rack / gun / repair — mounted at [1, 0, 15.3])
export function buildFvHead(kind) {
  const m = new PbrMesh();
  // Precision rotating armored turret collar & faceted low-profile ivory-white recon turret (concept 1:1!)
  m.cylinder([0, 0, 0.0], [0, 0, 3.0], 5.3, 4.9, 'navy_dark', 24, true, true, 0.14);
  m.loftX([
    { x: -6.4, pts: [[-4.3, 2.8], [4.3, 2.8], [4.7, 5.4], [3.0, 7.6], [-3.0, 7.6], [-4.7, 5.4]] },
    { x: 1.6,  pts: [[-5.0, 2.8], [5.0, 2.8], [5.4, 5.6], [3.6, 8.0], [-3.6, 8.0], [-5.4, 5.6]] },
    { x: 5.6,  pts: [[-3.5, 3.2], [3.5, 3.2], [3.8, 5.6], [2.2, 6.8], [-2.2, 6.8], [-3.8, 5.6]] },
  ], 'ivory', { wear: 0.36, hardness: 0.88 });

  // Turret roof commander cupola, armored panoramic electro-optical sight & twin smoke dischargers
  m.cylinder([-1.8, -1.3, 7.6], [-1.8, -1.3, 8.6], 2.1, 1.9, 'ivory_hi', 16, true, true, 0.14);
  m.chamferBox(1.2, 4.6, -1.7, 1.7, 7.2, 8.9, 'navy', { b: 0.18 });
  m.chamferBox(4.2, 4.85, -1.15, 1.15, 7.55, 8.5, 'optic_cyan', { b: 0.08 });
  for (const s of [-1, 1]) {
    for (let k = 0; k < 2; k++) {
      m.cylinder([1.8 - k * 1.1, s * 4.6, 5.4], [3.2 - k * 1.1, s * 5.6, 6.6], 0.44, 0.40, 'graphite', 8, true, true);
    }
  }
  // Dark rubber gasket beneath faction turret stripe (zero red AA edge!)
  m.chamferBox(-4.2, 1.4, -2.5, 2.5, 7.55, 7.95, 'dark', { b: 0.10 });
  m.chamferBox(-3.8, 1.0, -2.1, 2.1, 7.85, 8.45, 'team', { b: 0.14 });

  if (kind === 'repair') {
    for (const s of [-1, 1]) {
      m.chamferBeam([2.2, s * 2.8, 5.2], [8.2, s * 3.8, 6.0], 0.92, 0.88, 0.82, 0.78, 'gold', 'steel', [0, 0, 1], 0.74);
      m.cylinder([7.8, s * 3.8, 6.0], [9.8, s * 3.8, 6.0], 1.42, 1.32, 'navy', 14, true, true, 0.14);
      m.cylinder([9.6, s * 3.8, 6.0], [10.2, s * 3.8, 6.0], 1.02, 0.95, 'optic_cyan', 12, true, true);
    }
    m.cylinder([3.6, 0, 5.0], [10.0, 0, 5.0], 1.42, 1.22, 'copper', 14, true, true);
  } else if (kind === 'rack') {
    for (const s of [-1, 1]) {
      m.chamferBox(-4.8, 6.8, Math.min(s * 3.8, s * 7.6), Math.max(s * 3.8, s * 7.6), 4.0, 8.2, 'navy', { b: 0.28, wear: 0.36 });
      m.chamferBox(-3.6, 4.4, Math.min(s * 4.2, s * 7.2), Math.max(s * 4.2, s * 7.2), 7.9, 8.3, 'dark', { b: 0.10 });
      m.chamferBox(-3.2, 4.0, Math.min(s * 4.5, s * 6.9), Math.max(s * 4.5, s * 6.9), 8.2, 8.75, 'team', { b: 0.12 });
      for (const dz of [-0.98, 0.98]) {
        for (const dy of [-0.92, 0.92]) {
          m.cylinder([6.4, s * 5.7 + dy, 6.1 + dz], [7.6, s * 5.7 + dy, 6.1 + dz], 0.74, 0.70, 'steel', 10, true, true);
          m.cylinder([7.4, s * 5.7 + dy, 6.1 + dz], [8.0, s * 5.7 + dy, 6.1 + dz], 0.48, 0.32, 'lamp_amber', 8, true, true);
        }
      }
    }
  } else {
    // Concept signature long-barrel autocannon with armored mantlet, cooling shroud & slotted muzzle brake!
    m.chamferBox(3.4, 6.8, -2.0, 2.0, 4.0, 6.6, 'ivory_dark', { b: 0.22 });
    m.cylinder([5.2, 0, 5.2], [9.6, 0, 5.2], 1.55, 1.38, 'graphite', 16, true, true, 0.14);
    m.cylinder([9.0, 0, 5.2], [14.6, 0, 5.2], 0.96, 0.86, 'steel', 16, true, true);
    m.cylinder([14.0, 0, 5.2], [16.2, 0, 5.2], 1.34, 1.28, 'dark', 16, true, true, 0.14);
    m.cylinder([16.0, 0, 5.2], [16.45, 0, 5.2], 0.56, 0.52, 'optic_cyan', 10, true, true);
  }
  return m;
}

// ============================================================================
// BAKE & PREVIEW PIPELINE (Preserves 100% convoy_art.gd JSON & Atlas Contract)
// ============================================================================
function harvRenderOpts(pose) {
  const hot = [1, 2, 6, 7].includes(pose);
  return {
    ss: 2,
    smScale: 4.8,
    materials: HARV_MATS,
    aiTex: HEAVY_TEX,
    aces: true,
    teamMaxR: 224,
    teamMaxGB: 40,
    bounceLights: hot ? [
      { pos: [27.0, 0, 24.5], color: [1.0, 0.52, 0.12], radius: 13.5, strength: pose === 2 || pose === 7 ? 0.58 : 0.30 },
      { pos: [-10.0, 0, 26.5], color: [1.0, 0.72, 0.18], radius: 11.0, strength: 0.22 },
    ] : [
      { pos: [27.5, 0, 11.2], color: [1.0, 0.62, 0.22], radius: 7.5, strength: 0.22 },
    ],
  };
}

function fvRenderOpts(pose) {
  const open = pose === 1 || pose === 5;
  return {
    ss: 2,
    smScale: 5.4,
    materials: FV_MATS,
    aiTex: TACTICAL_TEX,
    aces: true,
    teamMaxR: 224,
    teamMaxGB: 40,
    bounceLights: [
      { pos: [-13.0, 0, 26.0], color: [0.16, 0.78, 1.0], radius: 14.0, strength: open ? 0.42 : 0.24 },
      { pos: [26.8, 0, 10.4], color: [1.0, 0.70, 0.24], radius: 6.5, strength: 0.20 },
    ],
  };
}

const MODELS = {
  HARV: {
    stem: 'laocheng_weighbridge',
    poses: ['empty', 'laden', 'press', 'recoil', 'gun', 'cold_press', 'laden_recoil', 'half_press', 'cold_half_press'],
    make: i => (i === 4 ? buildHarvGun() : buildHarvBody(i)),
    opts: i => harvRenderOpts(i),
    mount: [15, 6.3, 14],
    tips: [15.4],
    tile: 384,
    origin: [64, 78],
    scale: 1.32,
  },
  FV: {
    stem: 'yinpian_rain',
    poses: ['cruise', 'projection', 'rack', 'gun', 'repair', 'half_open'],
    make: i => (i === 5 ? buildFvBody(0.5) : i < 2 ? buildFvBody(i) : buildFvHead(['rack', 'gun', 'repair'][i - 2])),
    opts: i => fvRenderOpts(i),
    mount: [1, 0, 15.3],
    tips: [7.5, 15.4, 9.6],
    tile: 384,
    origin: [64, 84],
    scale: 1.36,
  },
};

export function bakeConvoyModel(id) {
  const model = MODELS[id];
  if (!model) throw new Error('Unknown convoy model: ' + id);
  const { stem, poses, make, opts, mount, tips, tile, origin, scale } = model;
  const frames = [], bounds = [], atlasWidth = 4096, gutter = 6;
  let x = gutter, y = gutter, rowHeight = 0;
  let triCount = 0;

  for (let pose = 0; pose < poses.length; pose++) {
    const mesh = make(pose);
    if (pose === 1 || (pose === 0 && triCount === 0)) triCount = Math.max(triCount, mesh.faces.length);
    const rOpts = opts(pose);
    for (let frame = 0; frame < 32; frame++) {
      const sample = renderPbr(mesh, frame, tile, origin, scale, { ...rOpts, allowClip: false });
      const [left, top, w, h] = sample.bounds;
      if (x + w + gutter > atlasWidth) {
        x = gutter;
        y += rowHeight + 2 * gutter;
        rowHeight = 0;
      }
      const crop = new Uint8Array(w * h * 4);
      for (let j = 0; j < h; j++) {
        crop.set(sample.rgba.subarray(((j + top) * tile + left) * 4, ((j + top) * tile + left + w) * 4), j * w * 4);
      }
      frames.push({ crop, rect: [x, y, w, h] });
      // convoy_art.gd expects bounds in 128-unit projection plane coordinates
      bounds.push(sample.bounds.map(v => (v * 128) / tile));
      x += w + 2 * gutter;
      rowHeight = Math.max(rowHeight, h);
    }
    console.log(`  [${id}] baked pose ${pose + 1}/${poses.length} (${poses[pose]}, ${mesh.faces.length} tris)`);
  }

  const height = Math.ceil((y + rowHeight + gutter) / 4) * 4;
  if (height > 8192) throw new Error(`Atlas exceeds max height 8192: ${height}`);
  const atlas = new Uint8Array(atlasWidth * height * 4);
  for (const { crop, rect: [left, top, w, h] } of frames) {
    for (let j = 0; j < h; j++) {
      atlas.set(crop.subarray(j * w * 4, (j + 1) * w * 4), ((top + j) * atlasWidth + left) * 4);
    }
  }
  fs.mkdirSync(outFolder, { recursive: true });
  const pngPath = path.join(outFolder, `${stem}.png`);
  const jsonPath = path.join(outFolder, `${stem}.json`);
  const pngBytes = encodePng(atlasWidth, height, atlas);
  fs.writeFileSync(pngPath, pngBytes);

  const coord = (p, f) => {
    const v = projectIso(p, f, origin, scale);
    return [v.x - origin[0], v.y - origin[1]];
  };
  const packed = {
    tile,
    poses,
    origin,
    triangles: triCount,
    frames: frames.map(f => f.rect),
    bounds,
    mounts: Array.from({ length: 32 }, (_, f) => coord(mount, f)),
    muzzles: tips.map(tx => Array.from({ length: 32 }, (_, f) => coord([tx, 0, 4.4], f))),
  };
  fs.writeFileSync(jsonPath, JSON.stringify(packed) + '\n');
  console.log(JSON.stringify({ id, stem, frames: frames.length, triangles: triCount, atlas: `${atlasWidth}x${height}`, bytes: pngBytes.length }));
}

// Preview mode: renders 512px hero close-up + 8-view turnaround (body + turret combined for authentic inspection!)
function previewConvoy(id, outDir) {
  const model = MODELS[id];
  const heroMesh = id === 'HARV' ? () => buildHarvBody(2) : () => buildFvBody(1);
  const poseSlots = id === 'HARV'
    ? [
      { p: 1, f: 4 }, { p: 2, f: 4 }, { p: 0, f: 12 }, { p: 1, f: 20 },
      { p: 2, f: 0 }, { p: 2, f: 8 }, { p: 1, f: 24 }, { p: 4, f: 4 },
    ]
    : [
      { p: 0, f: 4 }, { p: 1, f: 4 }, { p: 1, f: 12 }, { p: 0, f: 20 },
      { p: 1, f: 0 }, { p: 1, f: 8 }, { p: 1, f: 24 }, { p: 3, f: 4 },
    ];
  writePreviewPack(p => (p === 0 ? heroMesh() : model.make(p)), outDir, `${id.toLowerCase()}_pbr`, {
    modelScale: model.scale,
    origin: model.origin,
    heroFrame: 4,
    heroOrigin: model.origin,
    heroScale: id === 'HARV' ? 1.38 : 1.40,
    poses: poseSlots,
    renderOpts: model.opts(id === 'HARV' ? 2 : 1),
  });
}

if (process.argv[1] && path.resolve(process.argv[1]) === path.resolve(fileURLToPath(import.meta.url))) {
  if (process.argv.includes('--preview')) {
    const idx = process.argv.indexOf('--preview');
    const target = process.argv[idx + 1] || 'ALL';
    const outDir = process.argv[idx + 2] || path.join(root, '.validation/hero-pbr-upgrade-20261202/preview');
    if (target === 'ALL') {
      previewConvoy('HARV', outDir);
      previewConvoy('FV', outDir);
    } else {
      previewConvoy(target, outDir);
    }
  } else {
    const target = process.argv[2];
    if (target && MODELS[target]) {
      bakeConvoyModel(target);
    } else {
      bakeConvoyModel('HARV');
      bakeConvoyModel('FV');
    }
  }
}
