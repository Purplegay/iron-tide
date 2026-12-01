// Siege Chopper Skin — Obsidian Night Owl (武装直升机 · 黑曜夜枭)
// High-detail procedural hard-surface 3D model + GGX PBR 32-facing x 5-pose baker
// sculpted to match: docs/concepts/progression-expansion-2/siege-helicopter-obsidian-v1.png
// Coordinates: X forward, Y left, Z up (ground Z = 0).

import fs from 'node:fs';
import { encodePng } from './art_lib.mjs';
import {
  PbrMesh, renderPbr, projectIso, writePreviewPack,
  add, sub, mul, unit, mix3, clamp, hash, MATERIAL_SHA256,
} from './pbr_mesh_core.mjs';

// Build Obsidian Night Owl fuselage + 5-stage unfolding siege outrigger legs (pose 0..4)
export function buildNightOwlMesh(pose) {
  const m = new PbrMesh();
  const f = pose / 4; // 0 = flight, 1 = fully deployed siege artillery mode

  // =========================================================================
  // 1. ANGULAR STEALTH OBSIDIAN FUSELAGE & LOWER ARTILLERY BELLY BAY
  // =========================================================================
  // Sculpted stealth cross-section loft (faceted octagonal attack-chopper fuselage!)
  const bodySections = [
    { x: -18.5, w: 4.8, zBot: 11.8, zMid: 15.2, zTop: 18.6 },
    { x: -12.0, w: 7.4, zBot: 10.6, zMid: 15.0, zTop: 19.6 },
    { x: 0.0,   w: 8.2, zBot: 9.8,  zMid: 14.8, zTop: 20.0 },
    { x: 12.0,  w: 6.8, zBot: 9.4,  zMid: 13.8, zTop: 17.8 },
    { x: 21.5,  w: 4.6, zBot: 9.2,  zMid: 12.6, zTop: 15.2 },
    { x: 26.8,  w: 2.5, zBot: 9.6,  zMid: 11.4, zTop: 13.0 },
  ];
  const makeOctaRing = ({ x, w, zBot, zMid, zTop }) => [
    [x, 0, zTop],
    [x, w * 0.62, zTop - (zTop - zMid) * 0.25],
    [x, w, zMid + (zTop - zMid) * 0.15],
    [x, w * 0.92, zMid - (zMid - zBot) * 0.35],
    [x, w * 0.52, zBot],
    [x, -w * 0.52, zBot],
    [x, -w * 0.92, zMid - (zMid - zBot) * 0.35],
    [x, -w, zMid + (zTop - zMid) * 0.15],
    [x, -w * 0.62, zTop - (zTop - zMid) * 0.25],
  ];
  m.loftRings(bodySections.map(makeOctaRing), 'armor', {
    hardness: 0.32,
    wearFn: (r, c) => (c === 1 || c === 2 || c === 7 || c === 8 ? 0.68 : 0.22),
  });

  // Armored lower belly siege-cannon cradle housing
  m.bevelPanel(
    [[-12, -5.2], [16, -4.6], [22, -2.6], [22, 2.6], [16, 4.6], [-12, 5.2]],
    7.8, 2.4, 'dark', 'gunmetal', { bevel: 0.88, wear: 0.65 },
  );

  // Iconic Armored Chin Optical Targeting Turret Pod (prominent in concept art nose!)
  m.cylinder([25.2, 0, 11.2], [27.9, 0, 11.2], 2.15, 1.85, 'dark', 16, true, true, 0.22);
  m.cylinder([27.5, 0, 11.2], [28.3, 0, 11.2], 1.72, 1.55, 'brass', 16, false, true, 0.25);
  m.cylinder([28.15, 0, 11.2], [28.55, 0, 11.2], 1.15, 1.05, 'lamp_amber', 14, false, true);
  // Secondary optical cyan laser rangefinder above nose
  m.cylinder([23.4, 0, 13.6], [25.6, 0, 13.4], 0.95, 0.78, 'gunmetal', 10, true, true, 0.2);
  m.cylinder([25.5, 0, 13.4], [25.9, 0, 13.4], 0.52, 0.45, 'optic', 10, false, true);

  // =========================================================================
  // 2. STEPPED TANDEM GLAZED COCKPIT CANOPY WITH BRASS-GOLD FRAME
  // =========================================================================
  // Sleek reflective tinted glass canopy (X: +3.5..+22.2)
  const canopySections = [
    { x: 3.5,  w: 4.5, zBot: 17.5, zTop: 21.8 },
    { x: 9.5,  w: 4.8, zBot: 16.5, zTop: 21.4 },
    { x: 16.0, w: 3.6, zBot: 14.8, zTop: 18.6 },
    { x: 22.0, w: 1.8, zBot: 13.2, zTop: 14.9 },
  ];
  const makeCanopyRing = ({ x, w, zBot, zTop }) => [
    [x, 0, zTop],
    [x, w * 0.65, zTop - (zTop - zBot) * 0.22],
    [x, w, zBot],
    [x, -w, zBot],
    [x, -w * 0.65, zTop - (zTop - zBot) * 0.22],
  ];
  m.loftRings(canopySections.map(makeCanopyRing), 'glass', {
    hardness: 0.25,
    wearFn: (r, c) => (c === 0 || c === 1 || c === 4 ? 0.55 : 0.12),
  });
  // Armored brass-gold canopy frame ribs & center spine mullion!
  m.chamferBeam([3.5, 0, 21.85], [9.5, 0, 21.5], 0.45, 0.42, 0.42, 0.40, 'armor_hi', 'gold', [0, 0, 1], 0.85);
  m.chamferBeam([9.5, 0, 21.5], [16.0, 0, 18.7], 0.42, 0.40, 0.38, 0.36, 'armor_hi', 'gold', [0, 0, 1], 0.85);
  m.chamferBeam([16.0, 0, 18.7], [22.0, 0, 15.0], 0.38, 0.36, 0.34, 0.32, 'gold', 'brass', [0, 0, 1], 0.88);
  for (const [fx, fw, zb, zt] of [[4.2, 4.6, 17.4, 21.85], [10.0, 4.85, 16.4, 21.45], [16.2, 3.65, 14.8, 18.7]]) {
    for (const s of [-1, 1]) {
      m.chamferBeam([fx, 0, zt], [fx, s * fw * 0.68, zt - (zt - zb) * 0.22], 0.38, 0.34, 0.38, 0.34, 'gold', 'brass', [1, 0, 0], 0.85);
      m.chamferBeam([fx, s * fw * 0.68, zt - (zt - zb) * 0.22], [fx, s * fw, zb], 0.38, 0.34, 0.38, 0.34, 'gold', 'brass', [1, 0, 0], 0.85);
    }
  }

  // =========================================================================
  // 3. TWIN ENGINE NACELLES, SWEPT STUB WINGS & QUAD MISSILE PODS
  // =========================================================================
  for (const s of [-1, 1]) {
    // Sculpted beveled cheek armor plate with crisp gold trim strip along nose flank!
    m.curvedArmorPlate(4, 4, (u, v) => {
      const x = -14 + u * 35;
      const wBase = x < 8 ? 8.2 : 8.2 - (x - 8) * 0.26;
      const y = s * (wBase * (0.72 + 0.32 * v));
      const z = (x < 8 ? 16.5 : 16.5 - (x - 8) * 0.24) - v * 3.8;
      return [x, y, z];
    }, 0.95, 'armor_hi', 'gold', 'dark', {
      bevelInset: 0.14, edgeWear: 0.85, hardness: 0.24, outwardHint: [0, s, 0.35],
    });
    // Crisp lower nose brass-gold accent stripe & amber side sensor light!
    m.chamferBeam([12.0, s * 6.8, 12.6], [23.8, s * 3.6, 11.4], 0.55, 0.42, 0.42, 0.36, 'gold', 'brass', [0, 0, 1], 0.85);
    m.chamferBeam([17.5, s * 5.2, 12.2], [22.2, s * 3.8, 11.7], 0.34, 0.30, 0.34, 0.30, 'lamp_amber', 'lamp_amber', [0, 0, 1], 0.0);
    // Cockpit side cyan optic indicator
    m.chamferBeam([11.8, s * 5.2, 17.2], [14.6, s * 4.5, 16.4], 0.28, 0.24, 0.28, 0.24, 'optic', 'optic', [0, 0, 1], 0.0);

    // Upper armored shoulder fairing & team-color identification stripe (team_mask!)
    const mirror2 = pts => pts.map(([x, y]) => [x, y * s]);
    m.bevelPanel(mirror2([[11, 3.8], [2, 9.6], [-13, 9.0], [-17, 4.8], [-5, 3.8]]), 17.4, 1.5, 'armor_hi', 'gold', { bevel: 0.9, wear: 0.82 });
    m.bevelPanel(mirror2([[7.5, 5.4], [1.5, 8.2], [-4.5, 8.0], [1.2, 5.4]]), 18.95, 0.32, 'team', 'team_dark', { bevel: 0.92, wear: 0.65 });

    // Twin Heavy Armored Side Turbine Engine Nacelles (exhaust root at [-18, s*6.8, 19])
    const nacSections = [
      { x: -17.5, ry: 2.8, rz: 2.8, z: 19.0 },
      { x: -11.0, ry: 3.6, rz: 3.5, z: 19.2 },
      { x: -2.0,  ry: 3.6, rz: 3.5, z: 19.2 },
      { x: 2.2,   ry: 3.2, rz: 3.2, z: 19.0 },
    ];
    const nacRings = nacSections.map(({ x, ry, rz, z }) => Array.from({ length: 12 }, (_, i) => {
      const a = (i * Math.PI * 2) / 12;
      return [x, s * 6.8 + Math.cos(a) * ry, z + Math.sin(a) * rz];
    }));
    m.loftRings(nacRings, 'armor_hi', { hardness: 0.26 });
    // Bold beveled brass-gold front air intake shroud + dark slatted turbine grill!
    m.cylinder([1.8, s * 6.8, 19.0], [3.0, s * 6.8, 19.0], 3.35, 2.95, 'gold', 12, false, true, 0.25);
    m.cylinder([2.85, s * 6.8, 19.0], [3.15, s * 6.8, 19.0], 2.35, 2.25, 'dark', 12, false, true);
    for (let v = -1; v <= 1; v++) {
      m.chamferBeam([3.1, s * 6.8 + v * 0.9, 17.2], [3.1, s * 6.8 + v * 0.9, 20.8], 0.24, 0.22, 0.24, 0.22, 'brass', 'gold', [1, 0, 0], 0.8);
    }
    // Exhaust nozzle aligned to [-18, s*6.8, 19]
    m.cylinder([-17.2, s * 6.8, 19.0], [-18.6, s * 6.8, 19.0], 2.65, 2.25, 'gunmetal', 14, false, true, 0.22);
    m.cylinder([-18.4, s * 6.8, 19.0], [-18.75, s * 6.8, 19.0], 1.55, 1.45, 'lamp_amber', 12, false, true);
    // Top dorsal turbine cooling fins
    for (let j = 0; j < 5; j++) {
      m.chamferBeam([-14 + j * 2.2, s * 5.6, 22.7], [-14 + j * 2.2, s * 8.4, 22.4], 0.34, 0.26, 0.34, 0.26, 'steel', 'gold', [0, 0, 1], 0.78);
    }

    // Thick Swept Obsidian Weapon Stub Wings with Gold Edge Trim & Team Stripe!
    m.bevelPanel(mirror2([[4.8, 7.2], [0.2, 20.8], [-9.2, 21.8], [-12.5, 7.2]]), 12.2, 1.8, 'armor', 'steel', { bevel: 0.92, wear: 0.82 });
    m.bevelPanel(mirror2([[2.2, 8.2], [-1.0, 18.6], [-8.0, 19.6], [-10.4, 8.2]]), 14.0, 0.45, 'armor_hi', 'gold', { bevel: 0.92, wear: 0.86 });
    // Team-color wing identification bar (remaps to house_color!)
    m.bevelPanel(mirror2([[-1.5, 14.2], [-1.5, 19.8], [-7.5, 20.0], [-7.2, 14.6]]), 14.48, 0.24, 'team', 'team_dark', { bevel: 0.94, wear: 0.65 });
    // Wingtip armored pod & bright amber navigation light
    m.chamferBeam([-0.5, s * 20.8, 13.4], [-8.8, s * 21.5, 13.4], 1.15, 1.25, 1.05, 1.15, 'armor_hi', 'gold', [0, 0, 1], 0.85);
    m.chamferBeam([0.2, s * 20.8, 13.6], [-2.8, s * 21.2, 13.6], 0.55, 0.45, 0.55, 0.45, 'lamp_amber', 'lamp_amber', [0, 0, 1], 0.0);

    // Quad Armored Underwing Rocket/Missile Pods (4 missiles per wing, matching concept art!)
    for (const [my, mz] of [[11.8, 10.6], [15.8, 10.6], [11.8, 8.2], [15.8, 8.2]]) {
      m.cylinder([-8.2, s * my, mz], [5.2, s * my, mz], 1.18, 1.15, 'gunmetal', 10, true, true, 0.16);
      m.cylinder([5.0, s * my, mz], [7.6, s * my, mz], 1.02, 0.45, 'gold', 10, false, true, 0.18);
      m.cylinder([-8.2, s * my, mz], [-9.0, s * my, mz], 0.95, 0.82, 'dark', 10, true, false);
    }
    // Pylon mounting brackets under wing
    for (const py of [11.8, 15.8]) {
      m.chamferBeam([-3.5, s * py, 12.4], [2.5, s * py, 12.4], 0.85, 1.85, 0.85, 1.85, 'dark', 'brass', [0, 0, 1], 0.72);
    }

    // =========================================================================
    // 4. FOUR ARTICULATED FOLDING SIEGE OUTRIGGER LEGS (pose 0..4!)
    // =========================================================================
    // Matches top-right & bottom-right vignettes of siege-helicopter-obsidian-v1.png:
    // Flight (f=0): neatly stowed compactly against belly; Deployed (f=1): wide braced siege platform!
    for (const lx of [-11.0, 11.2]) {
      const root = [lx, s * 5.6, 9.6];
      const knee = mix3([lx - 2.8, s * 7.8, 8.8], [lx + (lx > 0 ? 1.8 : -2.2), s * 16.2, 8.6], f);
      const foot = mix3([lx - 5.2, s * 7.6, 7.6], [lx + (lx > 0 ? 4.4 : -3.4), s * 22.8, 0.6], f);
      // Armored hip drum
      m.cylinder(add(root, [0, -s * 1.1, 0]), add(root, [0, s * 1.1, 0]), 1.65, 1.65, 'gunmetal', 10, true, true, 0.18);
      // Heavy upper armored outrigger thigh with brass-gold trim & chrome piston
      m.chamferBeam(root, knee, 1.55, 1.15, 1.35, 1.05, 'armor_hi', 'gold', [0, 0, 1], 0.84);
      if (f > 0.15) m.cylinder(add(root, [0, 0, 1.1]), add(knee, [0, 0, 1.0]), 0.45, 0.45, 'chrome', 8, true, true);
      // Circular mechanical knee joint
      m.cylinder(add(knee, [-1.1, 0, 0]), add(knee, [1.1, 0, 0]), 1.55, 1.55, 'steel', 12, true, true, 0.2);
      m.cylinder(add(knee, [-1.35, 0, 0]), add(knee, [1.35, 0, 0]), 0.75, 0.75, 'gold', 10, false, true);
      // Lower hydraulic leg strut with gold hazard accent
      m.chamferBeam(knee, foot, 1.25, 0.95, 1.05, 0.85, 'armor', 'steel', [0, 0, 1], 0.8);
      m.chamferBeam(mix3(knee, foot, 0.22), mix3(knee, foot, 0.78), 0.55, 1.05, 0.48, 0.92, 'gold', 'brass', [0, 0, 1], 0.85);
      // Broad armored stabilizing footpad (grounded at Z=0 when deployed!)
      m.bevelPanel(
        [[foot[0] - 3.2, foot[1] - 2.0], [foot[0] + 3.2, foot[1] - 2.0], [foot[0] + 3.2, foot[1] + 2.0], [foot[0] - 3.2, foot[1] + 2.0]],
        Math.max(0, foot[2] - 0.6), 1.0, 'dark', 'gold', { bevel: 0.86, wear: 0.85 },
      );
    }
  }

  // =========================================================================
  // 5. STEALTH TAIL BOOM, SWEPT VERTICAL FIN, TAIL ROTOR & MAIN ROTOR HUB
  // =========================================================================
  // Tapered angular stealth tail boom (X: -42.5..-17)
  const tailSections = [
    { x: -42.2, w: 1.5, zBot: 17.0, zMid: 18.4, zTop: 19.6 },
    { x: -31.0, w: 2.6, zBot: 15.0, zMid: 16.8, zTop: 18.8 },
    { x: -17.5, w: 4.5, zBot: 12.2, zMid: 15.2, zTop: 18.4 },
  ];
  m.loftRings(tailSections.map(makeOctaRing), 'armor', {
    hardness: 0.34,
    wearFn: (r, c) => (c === 0 || c === 1 || c === 8 ? 0.75 : 0.25),
  });
  // Gold dorsal spine trim along tail boom
  m.chamferBeam([-40.5, 0, 19.5], [-18.0, 0, 18.5], 0.65, 0.45, 0.95, 0.55, 'gold', 'brass', [0, 0, 1], 0.85);

  // Swept Armored Vertical Tail Fin with Team Stripe & Top Amber Beacon!
  m.curvedArmorPlate(4, 3, (u, v) => {
    const x = -42.2 + u * 8.2 - v * 4.5;
    const z = 17.5 + v * 15.6;
    const y = 0.95 * (1 - v * 0.25);
    return [x, y, z];
  }, 1.9, 'armor_hi', 'gold', 'armor', { bevelInset: 0.14, edgeWear: 0.86, hardness: 0.26, outwardHint: [0, 1, 0] });
  // Team-color tail fin insignia panel (both sides!)
  for (const s of [-1, 1]) {
    m.curvedArmorPlate(2, 2, (u, v) => {
      const x = -41.5 + u * 4.2 - v * 1.4;
      const z = 25.5 + v * 5.2;
      return [x, s * 1.05, z];
    }, 0.25, 'team', 'team_dark', 'dark', { bevelInset: 0.08, edgeWear: 0.6, hardness: 0.2, outwardHint: [0, s, 0] });
  }
  // Top tail amber navigation beacon
  m.chamferBeam([-41.5, 0, 32.8], [-39.6, 0, 33.3], 0.92, 0.82, 0.82, 0.72, 'lamp_amber', 'gold', [0, 0, 1], 0.0);

  // 4-Blade Tail Rotor Assembly (on right side of tail fin)
  m.cylinder([-40.2, -0.8, 24.5], [-40.2, -3.5, 24.5], 1.55, 1.25, 'steel', 12, true, true, 0.2);
  m.cylinder([-40.2, -3.4, 24.5], [-40.2, -4.0, 24.5], 0.85, 0.65, 'gold', 10, false, true);
  for (let i = 0; i < 4; i++) {
    const a = (i * Math.PI) / 2 + 0.35;
    m.chamferBeam(
      [-40.2, -3.5, 24.5],
      [-40.2 + Math.cos(a) * 7.2, -3.5, 24.5 + Math.sin(a) * 7.2],
      0.55, 0.24, 0.42, 0.18, 'dark', 'gold', [0, 1, 0], 0.82,
    );
  }

  // Heavy Main Rotor Mast & Domed Armored Hub Cap registered strictly at [0, 0, 27.6]!
  // (Main blades omitted — drawn live & rotating by night_owl_rotor.gd!)
  m.cylinder([0, 0, 19.6], [0, 0, 24.8], 2.25, 1.85, 'steel', 16, false, true, 0.16);
  m.cylinder([0, 0, 24.2], [0, 0, 26.8], 3.85, 3.65, 'dark', 20, true, true, 0.2);
  m.cylinder([0, 0, 26.5], [0, 0, 27.9], 3.35, 2.45, 'armor_hi', 20, false, true, 0.24);
  m.torus([0, 0, 27.2], 2.85, 0.36, 'gold', 24, 8);
  m.torus([0, 0, 27.55], 1.75, 0.28, 'lamp_amber', 20, 8);

  return m;
}

// Build Independent Deployable Heavy Siege Artillery Cannon (night_owl_mesh_gun, 192px)
export function buildNightOwlGunMesh() {
  const m = new PbrMesh();
  // Heavy armored artillery breech & recoil cradle
  m.bevelPanel([[-8.5, -4.6], [6.5, -4.6], [8.5, -3.4], [8.5, 3.4], [6.5, 4.6], [-8.5, 4.6]], 6.2, 4.8, 'armor_hi', 'gold', { bevel: 0.90, wear: 0.82 });
  // Twin hydraulic recoil buffers flanking barrel root
  for (const s of [-1, 1]) {
    m.cylinder([4.0, s * 2.8, 9.0], [18.5, s * 2.4, 9.0], 1.05, 0.88, 'gunmetal', 10, true, true, 0.18);
    m.cylinder([18.0, s * 2.4, 9.0], [23.5, s * 2.2, 9.0], 0.55, 0.55, 'chrome', 8, true, true);
  }
  // Stepped heavy fluted siege artillery barrel (reaches X = +38.2, Z = 9.0 matching muzzle()!)
  m.cylinder([4.0, 0, 9.0], [16.5, 0, 9.0], 2.75, 2.35, 'steel', 18, true, true, 0.16);
  m.cylinder([16.0, 0, 9.0], [34.8, 0, 9.0], 1.75, 1.55, 'gunmetal', 18, false, true, 0.14);
  // Brass-gold barrel reinforcing bands
  for (const bx of [10.0, 16.4, 24.5, 31.2]) {
    m.cylinder([bx, 0, 9.0], [bx + 1.05, 0, 9.0], 2.15, 2.15, 'gold', 16, true, true, 0.22);
  }
  // Heavy rectangular slotted siege muzzle brake (signature detail in concept art!)
  m.chamferBeam([34.5, 0, 9.0], [38.4, 0, 9.0], 2.45, 2.25, 2.35, 2.15, 'armor_hi', 'gold', [0, 0, 1], 0.88);
  m.cylinder([38.2, 0, 9.0], [38.6, 0, 9.0], 1.35, 1.30, 'dark', 12, false, true);
  return m;
}

// Bake full 5-pose x 32-facing Night Owl atlas + 32-facing independent siege cannon atlas
export function bakeNightOwlAtlases({ folder, source_sha256, previewDir }) {
  const origin = [64, 94];
  const modelScale = 1.2; // MUST stay 1.2 so rotor_center & muzzle() match regression line 86!
  const poses = ['flight', 'deploy_25', 'deploy_50', 'deploy_75', 'deployed'];
  const tile = 256;
  const extraRows = 1;
  const width = tile * 8;
  const height = tile * (poses.length * 4 + extraRows);
  const rgba = new Uint8Array(width * height * 4);

  const owlMeta = {
    facings: 32,
    texture_tile: tile,
    poses,
    method: 'single articulated mesh; offline depth-buffered 32-facing bake',
    revision: 'model-20261118',
    material_sha256: MATERIAL_SHA256,
    source_sha256,
    rotor_radius_pixels: 48,
    rotor_model: [0, 0, 27.6],
    rotor_centers: [],
    pose_rotor_centers: [],
    exhaust_roots: [],
    limb_count: 4,
    deployment: [0, 0.25, 0.5, 0.75, 1],
    bounds: [],
    pose_anchors: [],
    frame_hashes: [],
  };

  for (let pose = 0; pose < poses.length; pose++) {
    const mesh = buildNightOwlMesh(pose);
    if (pose === 0) owlMeta.triangles = mesh.faces.length;
    for (let frame = 0; frame < 32; frame++) {
      const hub = projectIso(owlMeta.rotor_model, frame, origin, modelScale);
      owlMeta.pose_rotor_centers.push([hub.x, hub.y]);
      if (pose === 0) owlMeta.rotor_centers.push([hub.x, hub.y]);
      owlMeta.exhaust_roots.push([-1, 1].map(s => {
        const p = projectIso([-18, s * 6.8, 19], frame, origin, modelScale);
        return [p.x, p.y];
      }));
      const image = renderPbr(mesh, frame, tile, origin, modelScale, { ss: 2, smScale: 4.8 });
      owlMeta.bounds.push(image.bounds.map(v => (v * 128) / tile));
      owlMeta.pose_anchors.push([...origin]);
      owlMeta.frame_hashes.push(image.hash);
      for (let y = 0; y < tile; y++) {
        rgba.set(
          image.rgba.subarray(y * tile * 4, (y + 1) * tile * 4),
          ((pose * 4 + Math.floor(frame / 8)) * tile * width + y * width + (frame % 8) * tile) * 4,
        );
      }
    }
  }
  owlMeta.anchors = owlMeta.pose_anchors.slice(0, 32);

  // Shared exhaust flame patch on bottom extra row
  const y0 = height - tile;
  for (let y = 0; y < tile; y++) {
    for (let x = 0; x < tile * 3; x++) {
      const u = x / (tile * 3);
      const v = (y / tile - 0.5) / (Math.max(0.02, 1 - u) * 0.43);
      const a = Math.max(0, 1 - v * v) * Math.pow(1 - u, 0.7) * 220;
      const k = ((y0 + y) * width + x) * 4;
      rgba.set([255, 240, 210, a], k);
    }
  }
  owlMeta.exhaust_uv = [0, y0 / height, 3 / 8, tile / height];

  fs.mkdirSync(folder, { recursive: true });
  fs.writeFileSync(`${folder}/night_owl_mesh32.png`, encodePng(width, height, rgba));
  fs.writeFileSync(`${folder}/night_owl_mesh32.json`, JSON.stringify(owlMeta, null, 2) + '\n');
  console.log(JSON.stringify({ stem: 'night_owl_mesh32', tile, poses: poses.length, triangles: owlMeta.triangles, bytes: fs.statSync(`${folder}/night_owl_mesh32.png`).size }));

  // Independent 192px 32-facing cannon atlas
  const gTile = 192;
  const gW = gTile * 8, gH = gTile * 4;
  const gRgba = new Uint8Array(gW * gH * 4);
  const gMesh = buildNightOwlGunMesh();
  const gMeta = {
    facings: 32,
    texture_tile: gTile,
    poses: ['gun'],
    method: 'single articulated mesh; offline depth-buffered 32-facing bake',
    revision: 'model-20261118',
    material_sha256: MATERIAL_SHA256,
    source_sha256,
    triangles: gMesh.faces.length,
    bounds: [],
    pose_anchors: [],
    frame_hashes: [],
  };
  for (let frame = 0; frame < 32; frame++) {
    const image = renderPbr(gMesh, frame, gTile, origin, modelScale, { ss: 2, smScale: 5.4 });
    gMeta.bounds.push(image.bounds.map(v => (v * 128) / gTile));
    gMeta.pose_anchors.push([...origin]);
    gMeta.frame_hashes.push(image.hash);
    for (let y = 0; y < gTile; y++) {
      gRgba.set(
        image.rgba.subarray(y * gTile * 4, (y + 1) * gTile * 4),
        (Math.floor(frame / 8) * gTile * gW + y * gW + (frame % 8) * gTile) * 4,
      );
    }
  }
  gMeta.anchors = gMeta.pose_anchors.slice(0, 32);
  fs.writeFileSync(`${folder}/night_owl_mesh_gun.png`, encodePng(gW, gH, gRgba));
  fs.writeFileSync(`${folder}/night_owl_mesh_gun.json`, JSON.stringify(gMeta, null, 2) + '\n');
  console.log(JSON.stringify({ stem: 'night_owl_mesh_gun', tile: gTile, triangles: gMeta.triangles, bytes: fs.statSync(`${folder}/night_owl_mesh_gun.png`).size }));
}

if (process.argv.includes('--preview')) {
  const outDir = process.argv[process.argv.indexOf('--preview') + 1] || '.';
  writePreviewPack(pose => buildNightOwlMesh(pose), outDir, 'night_owl_pbr', {
    modelScale: 1.2, origin: [64, 94], heroFrame: 4, heroOrigin: [64, 92], heroScale: 1.32,
    poses: [
      { p: 0, f: 4 }, { p: 0, f: 12 }, { p: 0, f: 20 }, { p: 0, f: 28 },
      { p: 2, f: 4 }, { p: 4, f: 4 }, { p: 4, f: 12 }, { p: 4, f: 20 },
    ],
  });
}
