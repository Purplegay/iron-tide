// Batch 4 & 5 (HD Remaster): Core Allied & Soviet RA2 Tech, Support, Repair,
// Grand Cannon & Superweapon Structures (15 buildings x Intact/Damaged = 30 variants):
//   Batch 4: GADEPT, NADEPT, GATECH, NATECH, GAGAP, GASPYSAT, NACLON, NAPSIS
//   Batch 5: NANRCT, GAOREP, GTGCAN, GACSPH, GAWEAT, NAIRON, NAMISL

import { PbrMesh } from './pbr_mesh_core.mjs';
import {
  addDetailedPad, addFlangedPipe, addValveWheel, addHandrailRun,
  addCircularCatwalk, addCagedLadder, addLouverVent, addControlCabinet,
  addGearRing, addHydraulicCylinder, addBlastCraterRubble,
  addHollowCoolingTower, addParabolicDish, addSteelTrussSpan, addRibbedDome,
} from './ra2_buildings_hd_kit.mjs';

function addPad(m, hx, hy, h = 3.0, soviet = false, grates = true) {
  addDetailedPad(m, hx, hy, h, {
    matSlab: soviet ? 'concrete' : 'concrete_light',
    matCurb: 'concrete_dark',
    matLight: 'concrete_light',
    matSteel: soviet ? 'soviet_iron' : 'allied_steel',
    grates,
  });
}

function addPitchedCyl(m, origin, pitchRad, x0, x1, yOff, zOff, r0, r1, mat, segs = 14, wear = 0.25) {
  const cp = Math.cos(pitchRad), sp = Math.sin(pitchRad);
  const p0 = [origin[0] + x0 * cp - zOff * sp, origin[1] + yOff, origin[2] + x0 * sp + zOff * cp];
  const p1 = [origin[0] + x1 * cp - zOff * sp, origin[1] + yOff, origin[2] + x1 * sp + zOff * cp];
  m.cylinder(p0, p1, r0, r1, mat, segs, true, true, wear);
}

// ============================================================================
// 1. GADEPT — Allied Service Depot (3x3, recessed pit grate + hydraulic jacks + truss arm)
// ============================================================================
export function buildGadept({ damaged = false } = {}) {
  const body = new PbrMesh();
  const arm = new PbrMesh();
  const px = 4.0, py = -4.0;

  // Heavy circular concrete/steel repair turntable with recessed maintenance pit & steel grating
  body.cylinder([px, py, 0.0], [px, py, 3.2], 43.0, 41.2, 'concrete_dark', 26, true, true, 0.36);
  body.torus([px, py, 3.2], 39.8, 1.5, 'hazard_yellow', 26, 6, { wear: 0.42 });
  body.cylinder([px, py, 2.8], [px, py, 3.9], 36.0, 36.0, 'allied_steel', 26, true, true, 0.40);
  // Central recessed service inspection trench + steel cross-grate
  body.chamferBox(px - 18.0, px + 18.0, py - 11.0, py + 11.0, 3.4, 4.15, 'charred', { b: 0.1, wear: 0.2 });
  for (let gx = -15.0; gx <= 15.0; gx += 3.75) {
    body.chamferBox(px + gx - 0.6, px + gx + 0.6, py - 10.6, py + 10.6, 4.0, 4.5, 'steel', { b: 0.08, wear: 0.52 });
  }
  // 4 team-colored corner bumper clamps + hydraulic vehicle lift jacks + work floodlights
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBox(px + ca * 37.5 - 4.6, px + ca * 37.5 + 4.6, py + sa * 37.5 - 4.6, py + sa * 37.5 + 4.6, 2.8, 8.2, 'team_bright', { b: 0.35, wear: 0.4 });
    body.cylinder([px + ca * 37.5, py + sa * 37.5, 8.0], [px + ca * 37.5, py + sa * 37.5, 11.5], 1.1, 0.9, 'allied_steel', 8, true, true, 0.45);
    body.sphere([px + ca * 37.5, py + sa * 37.5, 12.2], 1.2, damaged && k === 1 ? 'charred' : 'lamp_cyan', 8, 6, 0.0);
    // Diagonal hydraulic jack struts clamping deck
    const a2 = a + Math.PI / 4;
    addHydraulicCylinder(body, [px + Math.cos(a2) * 34.0, py + Math.sin(a2) * 34.0, 3.8], [px + Math.cos(a2) * 26.0, py + Math.sin(a2) * 26.0, 6.2], 0.95);
  }

  // NW repair control workshop booth with glass window, louvers, roof railing & gear pedestal
  body.chamferBox(-44.0, -20.0, 18.0, 42.0, 0.0, 21.0, 'allied_white', { b: 0.55, wear: 0.38 });
  body.chamferBox(-42.5, -21.5, 19.5, 40.5, 20.6, 25.0, 'team_bright', { b: 0.32, wear: 0.38 });
  body.chamferBox(-21.0, -19.2, 23.0, 36.0, 11.5, 18.0, 'glass_blue', { b: 0.15, wear: 0.12 });
  addLouverVent(body, [-32.0, 17.8, 12.0], [0, -1, 0], 12.0, 7.5, 4, 'allied_trim', 'steel');
  addHandrailRun(body, [-41.0, 20.5, 25.0], [-22.5, 20.5, 25.0], 3.2, { postSpacing: 6.5 });
  addControlCabinet(body, -14.0, 34.0, 0.0, 6.0, 4.5, 9.5, 'lamp_cyan');
  addCagedLadder(body, -44.2, 30.0, 0.0, 21.0, [-1, 0], 2.0);
  addGearRing(body, -27.0, 25.0, 24.8, 28.0, 5.2, 6.6, 14, 'allied_trim', 'steel');

  // Animated robotic open-truss welding/repair gantry arm with hydraulic actuator & plasma torch head!
  arm.cylinder([-27.0, 25.0, 27.5], [-27.0, 25.0, 34.5], 4.2, 3.2, 'allied_steel', 12, true, true, 0.45);
  addSteelTrussSpan(arm, [-27.0, 25.0, 33.0], [-2.0, 2.0, 37.0], 2.0, 2.2, {
    bays: 5, matChord: 'hazard_yellow', matBrace: 'allied_steel',
  });
  addHydraulicCylinder(arm, [-25.0, 23.0, 28.5], [-14.0, 13.0, 34.5], 0.9);
  arm.cylinder([-2.0, 2.0, 36.5], [-1.0, 1.0, 21.0], 2.0, 1.0, 'silver', 10, true, true, 0.4);
  arm.sphere([-1.0, 1.0, 20.2], 1.6, damaged ? 'charred' : 'lamp_cyan', 8, 6, 0.0);

  if (damaged) {
    addBlastCraterRubble(body, 6.0, -6.0, 4.2, 7.5, true);
  }

  return {
    id: damaged ? 'GADEPT_DAMAGED' : 'GADEPT',
    faction: 'allied',
    footprint: [3, 3],
    baseSpan: [88.0, 88.0],
    buildBaseY: 2.0,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'arm', mesh: arm, anim: damaged ? null : { type: 'sway_y', speed: 0.8, amp: 0.35, pivot: [-27.0, 28.0, -25.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [-1.0, 20.2, -1.0], col: [0.42, 0.90, 1.0], rad: 7.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [6.0, 5.5, 6.0], scale: 1.0 },
      { pos: [-32.0, 24.0, -30.0], scale: 0.85 },
    ],
  };
}

// ============================================================================
// 2. NADEPT — Soviet Service Depot (4x3, brick garage + pit grate + truss crane!)
// ============================================================================
export function buildNadept({ damaged = false } = {}) {
  const body = new PbrMesh();
  const arm = new PbrMesh();
  addPad(body, 42.0, 56.0, 2.8, true, true);

  // NW heavy Soviet brick vehicle workshop + louvered vents + hollow smokestack + roof ducting
  body.chamferBox(-36.0, 22.0, 16.0, 51.0, 2.8, 25.0, 'brick', { b: 0.55, wear: 0.45 });
  body.chamferBox(-34.0, 20.0, 18.0, 49.0, 24.5, 29.0, 'team', { b: 0.35, wear: 0.42 });
  // Garage service roll-up shutter facing SE repair bay
  body.chamferBox(-24.0, -4.0, 15.2, 17.0, 3.2, 18.0, 'soviet_dark', { b: 0.2, wear: 0.48 });
  body.chamferBox(-23.0, -5.0, 14.8, 15.8, 3.4, 5.4, 'hazard_yellow', { b: 0.1, wear: 0.45 });
  addLouverVent(body, [22.2, 34.0, 14.5], [1, 0, 0], 16.0, 9.0, 5, 'soviet_dark', 'steel');
  addHandrailRun(body, [-33.0, 19.0, 29.0], [19.0, 19.0, 29.0], 3.2, { postSpacing: 8.5 });
  addControlCabinet(body, 30.0, 26.0, 2.8, 6.2, 4.5, 9.0, 'lamp_amber');
  addCagedLadder(body, -36.2, 34.0, 2.8, 25.0, [-1, 0], 2.0);
  // Hollow foundry exhaust stack with flanged pipe & handwheel valve
  const sh = damaged ? 36.0 : 52.0;
  body.cylinder([-20.0, 36.0, 28.0], [-20.0, 36.0, sh], 5.8, 4.4, damaged ? 'charred_metal' : 'soviet_iron', 14, true, true, 0.46);
  if (!damaged) {
    body.torus([-20.0, 36.0, sh - 1.2], 4.6, 0.75, 'team_bright', 14, 6, { wear: 0.45 });
    body.cylinder([-20.0, 36.0, sh - 1.5], [-20.0, 36.0, sh + 0.4], 3.6, 3.6, 'charred', 12, true, true, 0.1);
  }
  addFlangedPipe(body, [[-14.0, 36.0, 32.0], [4.0, 36.0, 32.0], [4.0, 36.0, 28.5]], 1.6, 'steel', 'soviet_dark', 8);
  addValveWheel(body, [-4.0, 33.8, 32.0], [0, -1, 0], 1.8, 'hazard_orange', 'steel');
  addGearRing(body, 2.0, 20.0, 28.8, 31.8, 5.0, 6.4, 14, 'soviet_dark', 'steel');

  // SE open vehicle repair bay with recessed crawler grease pit, steel grates, hazard curb & floodlight bollards!
  body.chamferBox(-32.0, 32.0, -50.0, 10.0, 2.8, 4.0, 'concrete_light', { b: 0.22, wear: 0.35 });
  body.chamferBox(-14.0, 14.0, -38.0, -6.0, 3.6, 4.3, 'charred', { b: 0.1, wear: 0.2 });
  for (let gy = -34.0; gy <= -10.0; gy += 4.8) {
    body.chamferBox(-13.5, 13.5, gy - 0.65, gy + 0.65, 4.1, 4.6, 'soviet_iron', { b: 0.08, wear: 0.52 });
  }
  for (const sy of [-48.0, 8.0]) {
    body.chamferBox(-30.0, 30.0, sy - 2.2, sy + 2.2, 3.8, 4.6, 'hazard_yellow', { b: 0.1, wear: 0.42 });
  }
  for (const sx of [-30.0, 30.0]) {
    body.chamferBox(sx - 2.2, sx + 2.2, -48.0, 8.0, 3.8, 4.6, 'hazard_yellow', { b: 0.1, wear: 0.42 });
    body.cylinder([sx, -48.0, 4.2], [sx, -48.0, 12.0], 1.35, 1.15, 'soviet_iron', 8, true, true, 0.45);
    body.sphere([sx, -48.0, 12.8], 1.3, damaged && sx < 0 ? 'charred' : 'lamp_amber', 8, 6, 0.0);
  }

  // Animated Soviet steel-truss repair crane boom with hydraulic cylinder & welding head
  arm.cylinder([2.0, 20.0, 31.5], [2.0, 20.0, 37.5], 3.8, 3.0, 'soviet_iron', 12, true, true, 0.45);
  addSteelTrussSpan(arm, [2.0, 20.0, 36.0], [2.0, -20.0, 39.5], 2.2, 2.2, {
    bays: 6, matChord: 'hazard_yellow', matBrace: 'soviet_dark',
  });
  addHydraulicCylinder(arm, [2.0, 18.0, 31.5], [2.0, 2.0, 37.5], 0.95);
  arm.cylinder([2.0, -19.0, 39.0], [2.0, -19.0, 24.0], 1.8, 0.9, 'steel', 8, true, true, 0.42);
  arm.sphere([2.0, -19.0, 23.2], 1.5, damaged ? 'charred' : 'lamp_amber', 8, 6, 0.0);

  if (damaged) {
    addBlastCraterRubble(body, 2.0, -22.0, 4.0, 7.2, true);
  }

  return {
    id: damaged ? 'NADEPT_DAMAGED' : 'NADEPT',
    faction: 'soviet',
    footprint: [3, 4],
    baseSpan: [84.0, 112.0],
    buildBaseY: 2.8,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'arm', mesh: arm, anim: damaged ? null : { type: 'sway_y', speed: 0.75, amp: 0.35, pivot: [2.0, 30.0, -20.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [2.0, 23.2, 19.0], col: [1.0, 0.72, 0.22], rad: 7.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [-16.0, 28.0, -34.0], scale: 1.0 },
      { pos: [2.0, 5.0, 22.0], scale: 0.9 },
    ],
  };
}

// ============================================================================
// 3. GATECH — Allied Battle Lab (3x2, tiered glass curtain skyscraper + mini dish + fins!)
// ============================================================================
export function buildGatech({ damaged = false } = {}) {
  const body = new PbrMesh();
  const dish = new PbrMesh();
  addPad(body, 32.0, 44.0, 3.0, false, true);

  // Lower reinforced Allied steel lobby plinth with entrance canopy, louvers & control unit
  body.chamferBox(-26.0, 26.0, -34.0, 34.0, 3.0, 18.5, 'allied_steel', { b: 0.65, wear: 0.38 });
  body.chamferBox(-27.2, 27.2, -35.2, 35.2, 17.5, 20.2, 'allied_white', { b: 0.35, wear: 0.34 });
  // Front SE recessed entrance portal & glowing canopy
  body.chamferBox(-12.0, 12.0, -36.5, -31.0, 13.5, 16.0, 'team_bright', { b: 0.3, wear: 0.38 });
  body.chamferBox(-8.5, 8.5, -34.8, -32.5, 3.2, 13.5, 'glass_blue', { b: 0.15, wear: 0.12 });
  addLouverVent(body, [-26.2, 8.0, 10.5], [-1, 0, 0], 18.0, 8.0, 4, 'allied_trim', 'steel');
  addLouverVent(body, [26.2, 8.0, 10.5], [1, 0, 0], 18.0, 8.0, 4, 'allied_trim', 'steel');
  addControlCabinet(body, -28.0, -24.0, 3.0, 5.2, 4.2, 8.5, 'lamp_cyan');

  // Tier 2: Iconic curved/chamfered Allied Battle Lab glass-curtain atrium with white structural exoskeleton ribs!
  body.chamferBox(-24.5, 24.5, -24.0, 26.0, 19.5, 40.5, 'allied_white', { b: 2.2, wear: 0.32 });
  body.chamferBox(-25.4, 25.4, -22.5, 24.5, 23.5, 36.5, 'glass_blue', { b: 1.4, wear: 0.12 });
  // Horizontal sunshade floor slabs & vertical structural mullions framing the glass!
  body.chamferBox(-26.5, 26.5, -24.5, 26.5, 29.2, 31.2, 'allied_white', { b: 0.4, wear: 0.34 });
  body.chamferBox(-26.5, 26.5, -24.5, 26.5, 39.2, 41.8, 'allied_white', { b: 0.4, wear: 0.34 });
  for (const mx of [-20.0, -10.0, 10.0, 20.0]) {
    body.chamferBox(mx - 1.1, mx + 1.1, -25.8, 27.2, 19.8, 41.0, 'allied_steel', { b: 0.18, wear: 0.42 });
  }
  for (const my of [-14.0, 0.0, 14.0]) {
    body.chamferBox(-26.2, 26.2, my - 1.1, my + 1.1, 19.8, 41.0, 'allied_steel', { b: 0.18, wear: 0.42 });
  }
  addHandrailRun(body, [-24.0, -24.0, 41.8], [24.0, -24.0, 41.8], 3.0, { postSpacing: 8.0 });

  // Tier 3: Penthouse research core + bold central team-color sweeping spine fin!
  body.chamferBox(-17.5, 17.5, -18.0, 20.0, 41.5, 58.0, damaged ? 'charred_metal' : 'allied_white', { b: 1.6, wear: 0.34 });
  body.chamferBox(-18.4, 18.4, -15.5, 17.5, 45.5, 54.5, 'glass_blue', { b: 0.9, wear: 0.12 });
  body.chamferBox(-18.8, 18.8, -19.0, 21.0, 57.2, 59.8, 'allied_steel', { b: 0.35, wear: 0.4 });
  body.chamferBox(-6.5, 6.5, -36.0, -16.0, 3.0, 57.0, 'team_bright', { b: 0.65, wear: 0.38 });
  body.chamferBox(-2.2, 2.2, -37.2, -34.8, 18.0, 54.0, damaged ? 'charred' : 'lamp_cyan', { b: 0.12, wear: 0.0 });
  // Flanked rooftop HVAC cooling drums & tall precision science spire array
  for (const [ax, ay, h] of [[-11.0, 10.0, 82.0], [11.0, 10.0, 76.0]]) {
    const th = damaged && ax < 0 ? 64.0 : h;
    body.cylinder([ax, ay, 59.0], [ax, ay, th], 1.35, 0.45, 'silver', 8, true, true, 0.35);
    body.torus([ax, ay, 66.0], 2.8, 0.65, 'team_bright', 12, 6, { wear: 0.4 });
    body.torus([ax, ay, 72.0], 2.0, 0.55, 'team_bright', 12, 6, { wear: 0.4 });
  }
  addCagedLadder(body, -17.8, 12.0, 41.5, 59.5, [-1, 0], 1.8);

  // Rotating rooftop research telemetry parabolic dish!
  dish.cylinder([0.0, -4.0, 59.2], [0.0, -4.0, 65.5], 2.4, 1.8, 'allied_steel', 10, true, true, 0.45);
  addParabolicDish(dish, [0.0, -4.0, 69.5], [0.75, 0.0, 0.66], 9.8, 3.2, {
    matFace: 'allied_white', matBack: 'allied_steel', matRim: 'team_bright',
    matStrut: 'silver', matBeacon: 'lamp_cyan', segs: 16, damaged,
  });

  if (damaged) {
    addBlastCraterRubble(body, 14.0, -24.0, 3.5, 6.2, true);
  }

  return {
    id: damaged ? 'GATECH_DAMAGED' : 'GATECH',
    faction: 'allied',
    footprint: [2, 3],
    baseSpan: [64.0, 88.0],
    buildBaseY: 3.0,
    buildGlow: [0.35, 0.88, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'dish', mesh: dish, anim: damaged ? null : { type: 'spin_y', speed: 1.3, pivot: [0.0, 65.0, 4.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [-11.0, 82.5, -10.0], col: [0.42, 0.90, 1.0], rad: 7.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [14.0, 26.0, 18.0], scale: 0.95 },
      { pos: [-8.0, 56.0, -6.0], scale: 0.85 },
    ],
  };
}

// ============================================================================
// 4. NATECH — Soviet Battle Lab (3x3, grand Kremlin brick palace + colonnade + gold dome!)
// ============================================================================
export function buildNatech({ damaged = false } = {}) {
  const body = new PbrMesh();
  addPad(body, 42.0, 42.0, 3.2, true, true);

  // Grand multi-story Kremlin brick palace base with recessed colonnade windows & SE ceremonial portico
  body.chamferBox(-34.0, 34.0, -34.0, 34.0, 3.2, 24.5, 'brick', { b: 0.6, wear: 0.42 });
  body.chamferBox(-35.8, 35.8, -35.8, 35.8, 22.5, 26.2, 'concrete_light', { b: 0.35, wear: 0.4 });
  // Recessed palace windows + white classical pilasters along all 4 walls
  for (const wPos of [-16.0, -6.0, 6.0, 16.0]) {
    body.chamferBox(wPos - 2.6, wPos + 2.6, -34.8, -33.2, 8.5, 19.5, 'soviet_dark', { b: 0.12, wear: 0.32 });
    body.chamferBox(wPos - 2.6, wPos + 2.6, 33.2, 34.8, 8.5, 19.5, 'soviet_dark', { b: 0.12, wear: 0.32 });
    body.chamferBox(-34.8, -33.2, wPos - 2.6, wPos + 2.6, 8.5, 19.5, 'soviet_dark', { b: 0.12, wear: 0.32 });
    body.chamferBox(33.2, 34.8, wPos - 2.6, wPos + 2.6, 8.5, 19.5, 'soviet_dark', { b: 0.12, wear: 0.32 });
  }
  // SE Grand Ceremonial Entrance Portico & steps
  body.chamferBox(-12.0, 12.0, -40.0, -33.0, 3.2, 6.5, 'concrete_light', { b: 0.2, wear: 0.38 });
  body.chamferBox(-11.0, 11.0, -39.0, -33.0, 17.5, 22.0, 'team_bright', { b: 0.3, wear: 0.4 });
  for (const cx of [-8.5, -3.5, 3.5, 8.5]) {
    body.cylinder([cx, -37.5, 6.2], [cx, -37.5, 17.8], 1.3, 1.1, 'concrete_light', 10, true, true, 0.38);
  }
  addHandrailRun(body, [-24.0, -33.0, 26.2], [24.0, -33.0, 26.2], 3.0, { postSpacing: 8.0 });

  // 4 Corner Kremlin watchtower minarets with tiered spires & glowing red stars
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      body.chamferBox(sx * 28.5 - 7.5, sx * 28.5 + 7.5, sy * 28.5 - 7.5, sy * 28.5 + 7.5, 3.2, 34.5, 'brick', { b: 0.35, wear: 0.45 });
      body.chamferBox(sx * 28.5 - 8.2, sx * 28.5 + 8.2, sy * 28.5 - 8.2, sy * 28.5 + 8.2, 24.0, 26.5, 'concrete_light', { b: 0.25, wear: 0.4 });
      body.chamferBox(sx * 28.5 - 6.2, sx * 28.5 + 6.2, sy * 28.5 - 6.2, sy * 28.5 + 6.2, 34.2, 38.2, 'team_bright', { b: 0.25, wear: 0.42 });
      body.cylinder([sx * 28.5, sy * 28.5, 38.0], [sx * 28.5, sy * 28.5, 51.0], 2.2, 0.45, 'dome_gold', 10, true, true, 0.25);
      if (!damaged) {
        body.sphere([sx * 28.5, sy * 28.5, 51.8], 1.4, 'lamp_red', 8, 6, 0.0);
      }
    }
  }

  // Stepped circular Kremlin drum tiers with colonnade ribs & bold team-color domes
  body.cylinder([0, 0, 25.5], [0, 0, 41.5], 24.5, 22.5, 'concrete_light', 20, true, true, 0.38);
  for (let k = 0; k < 12; k++) {
    const a = (k / 12) * Math.PI * 2;
    body.cylinder([Math.cos(a) * 23.6, Math.sin(a) * 23.6, 26.0], [Math.cos(a) * 22.6, Math.sin(a) * 22.6, 40.5], 1.1, 1.0, 'brick', 8, true, true, 0.42);
  }
  body.torus([0, 0, 41.0], 22.8, 2.3, 'team_bright', 20, 8, { wear: 0.42 });
  body.cylinder([0, 0, 41.5], [0, 0, 55.5], 16.8, 14.8, damaged ? 'charred_metal' : 'brick', 18, true, true, 0.40);
  body.torus([0, 0, 55.0], 15.2, 1.9, 'team_bright', 18, 8, { wear: 0.42 });

  // Towering ribbed golden Kremlin onion dome + glowing red star spire
  if (!damaged) {
    body.sphere([0, 0, 66.5], 14.2, 'dome_gold', 20, 14, 0.14);
    for (let k = 0; k < 8; k++) {
      const a = (k / 8) * Math.PI * 2;
      const pts = [];
      for (let vi = 0; vi <= 6; vi++) {
        const phi = -0.35 + (vi / 6) * (Math.PI * 0.65);
        pts.push([Math.cos(a) * Math.cos(phi) * 14.4, Math.sin(a) * Math.cos(phi) * 14.4, 66.5 + Math.sin(phi) * 14.4]);
      }
      body.tubeStrip(pts, 0.55, 'copper', 6);
    }
    body.cylinder([0, 0, 78.5], [0, 0, 96.0], 3.4, 0.6, 'dome_gold', 12, true, true, 0.2);
    body.sphere([0, 0, 97.2], 3.1, 'lamp_red', 10, 6, 0.0);
  } else {
    body.cylinder([0, 0, 55.0], [0, 0, 67.0], 13.5, 8.2, 'charred_metal', 14, true, true, 0.72);
    addBlastCraterRubble(body, 14.0, -16.0, 26.0, 7.5, true);
  }

  return {
    id: damaged ? 'NATECH_DAMAGED' : 'NATECH',
    faction: 'soviet',
    footprint: [3, 3],
    baseSpan: [84.0, 84.0],
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [{ name: 'body', mesh: body, anim: null }],
    neons: damaged ? [] : [
      { pos: [0.0, 97.2, 0.0], col: [1.0, 0.22, 0.14], rad: 8.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [14.0, 28.0, 16.0], scale: 1.05 },
      { pos: [0.0, 62.0, 0.0], scale: 0.95 },
    ],
  };
}

// ============================================================================
// 5. GAGAP — Allied Gap Generator (1x1, insulator mast + 4-wing emitter rotor!)
// ============================================================================
export function buildGagap({ damaged = false } = {}) {
  const body = new PbrMesh();
  const rotor = new PbrMesh();

  // Octagonal armored pedestal with 4 sloped team-color fins, louvers & cable conduits
  body.cylinder([0, 0, 0.0], [0, 0, 14.5], 17.5, 14.5, 'allied_white', 8, true, true, 0.36);
  body.torus([0, 0, 14.2], 14.4, 1.1, 'allied_steel', 16, 6, { wear: 0.44 });
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBeam([ca * 11.5, sa * 11.5, 16.0], [ca * 17.5, sa * 17.5, 2.0], 3.2, 3.0, 3.8, 3.4, 'team_bright', 'allied_steel', [ca, sa, 0.4], 0.44);
  }
  addControlCabinet(body, -13.5, -10.5, 0.0, 4.2, 3.4, 7.2, 'lamp_amber');
  // Tall stepped insulator mast with 3 copper/steel capacitor rings & exterior conduit pipes
  body.cylinder([0, 0, 14.0], [0, 0, 50.0], 6.4, 4.8, 'allied_steel', 14, true, true, 0.42);
  for (const [hz, rr] of [[24.0, 7.6], [34.0, 7.0], [44.0, 6.4]]) {
    body.torus([0, 0, hz], rr, 1.1, 'team_bright', 16, 6, { wear: 0.4 });
  }
  for (const s of [-1, 1]) {
    addFlangedPipe(body, [[s * 10.5, 0.0, 14.0], [s * 7.2, 0.0, 22.0], [s * 6.0, 0.0, 46.0]], 0.95, 'copper', 'allied_trim', 8);
  }

  // Spinning 4-blade electromagnetic cloaking emitter crown + central glowing plasma core!
  rotor.cylinder([0, 0, 49.0], [0, 0, 55.0], 7.4, 6.6, 'allied_white', 14, true, true, 0.38);
  rotor.sphere([0, 0, 62.5], 4.4, damaged ? 'charred' : 'lamp_amber', 14, 10, 0.0);
  rotor.torus([0, 0, 62.5], 8.2, 0.85, 'silver', 18, 6, { wear: 0.35 });
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    if (damaged && k === 2) continue;
    rotor.chamferBeam([ca * 7.5, sa * 7.5, 51.0], [ca * 10.5, sa * 10.5, 74.0], 1.8, 2.2, 1.2, 1.4, 'allied_white', 'team_bright', [ca, sa, 0], 0.42);
    rotor.chamferBox(ca * 6.2 - 1.1, ca * 6.2 + 1.1, sa * 6.2 - 1.1, sa * 6.2 + 1.1, 55.0, 71.0, damaged ? 'charred' : 'lamp_amber', { b: 0.12, wear: 0.0 });
  }
  rotor.cylinder([0, 0, 66.5], [0, 0, 78.0], 0.9, 0.35, 'silver', 8, true, true, 0.3);

  return {
    id: damaged ? 'GAGAP_DAMAGED' : 'GAGAP',
    faction: 'allied',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.0,
    buildGlow: [0.35, 0.88, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'rotor', mesh: rotor, anim: damaged ? null : { type: 'spin_y', speed: 3.2, pivot: [0.0, 52.0, 0.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [0.0, 63.0, 0.0], col: [1.0, 0.72, 0.22], rad: 9.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 52.0, 0.0], scale: 0.75 },
      { pos: [-8.0, 12.0, 8.0], scale: 0.65 },
    ],
  };
}

// ============================================================================
// 6. GASPYSAT — Allied Spy Satellite Uplink (2x2, TRUE concave deep-space dish!)
// ============================================================================
export function buildGaspysat({ damaged = false } = {}) {
  const body = new PbrMesh();
  const dish = new PbrMesh();
  addPad(body, 28.0, 28.0, 3.0, false, true);

  // Left uplink telemetry relay block with glass observation bay, louver & whip mast
  body.cylinder([-16.5, 11.0, 3.0], [-16.5, 11.0, 24.0], 9.6, 8.4, 'allied_white', 16, true, true, 0.36);
  body.torus([-16.5, 11.0, 20.5], 8.9, 1.1, 'team_bright', 16, 6, { wear: 0.4 });
  body.cylinder([-16.5, 11.0, 24.0], [-16.5, 11.0, 29.0], 7.4, 7.8, 'glass_blue', 14, true, true, 0.14);
  body.cylinder([-16.5, 11.0, 28.8], [-16.5, 11.0, 32.0], 8.2, 5.2, 'allied_steel', 14, true, true, 0.42);
  body.cylinder([-16.5, 11.0, 31.5], [-16.5, 11.0, 45.0], 0.9, 0.4, 'silver', 8, true, true, 0.35);
  addFlangedPipe(body, [[-10.0, 8.0, 12.0], [-2.0, 2.0, 12.0]], 1.4, 'silver', 'allied_trim', 8);
  addControlCabinet(body, -16.0, -14.0, 3.0, 5.8, 4.4, 8.5, 'lamp_cyan');

  // Right slewing pedestal with toothed gear ring, hydraulic elevation pistons & catwalk
  body.cylinder([8.0, -4.0, 3.0], [8.0, -4.0, 17.5], 14.5, 12.0, 'allied_steel', 18, true, true, 0.40);
  body.torus([8.0, -4.0, 11.0], 13.5, 1.1, 'team_bright', 18, 6, { wear: 0.4 });
  addGearRing(body, 8.0, -4.0, 17.2, 20.6, 9.5, 11.6, 16, 'allied_trim', 'steel');
  addCagedLadder(body, 22.0, -4.0, 3.0, 17.5, [1, 0], 1.9);

  // Giant rotating skyward TRUE concave parabolic deep-space dish with rear truss & tripod feed horn!
  dish.cylinder([8.0, -4.0, 20.0], [8.0, -4.0, 30.0], 5.8, 4.5, 'allied_steel', 14, true, true, 0.45);
  addHydraulicCylinder(dish, [2.0, -4.0, 22.0], [4.0, -4.0, 34.0], 0.95);
  addHydraulicCylinder(dish, [14.0, -4.0, 22.0], [13.0, -4.0, 32.0], 0.95);
  addParabolicDish(dish, [8.0, -4.0, 35.5], [0.62, 0.0, 0.78], 21.5, 6.5, {
    matFace: 'allied_white',
    matBack: 'allied_steel',
    matRim: 'team_bright',
    matStrut: 'silver',
    matBeacon: 'lamp_cyan',
    segs: 22,
    damaged,
  });

  if (damaged) {
    addBlastCraterRubble(body, -6.0, -16.0, 3.2, 5.6, true);
  }

  return {
    id: damaged ? 'GASPYSAT_DAMAGED' : 'GASPYSAT',
    faction: 'allied',
    footprint: [2, 2],
    baseSpan: [56.0, 56.0],
    buildBaseY: 3.0,
    buildGlow: [0.35, 0.88, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'dish', mesh: dish, anim: damaged ? null : { type: 'sway_y', speed: 0.65, amp: 0.8, pivot: [8.0, 22.0, 4.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [14.0, 48.0, 4.0], col: [0.42, 0.90, 1.0], rad: 7.0, powerDriven: true },
    ],
    fireSites: [
      { pos: [8.0, 28.0, 4.0], scale: 0.9 },
      { pos: [-16.0, 24.0, -11.0], scale: 0.8 },
    ],
  };
}

// ============================================================================
// 7. NACLON — Soviet Cloning Vats (2x2, caged bio-vat chamber + nutrient manifold!)
// ============================================================================
export function buildNaclon({ damaged = false } = {}) {
  const body = new PbrMesh();
  addPad(body, 28.0, 28.0, 3.0, true, true);

  // Rear heavy Soviet brick bio-lab housing with louvers, roof exhaust & handrail
  body.chamferBox(-23.0, 23.0, 7.0, 25.0, 3.0, 27.5, 'brick', { b: 0.5, wear: 0.45 });
  body.chamferBox(-21.0, 21.0, 9.0, 23.0, 27.0, 35.5, 'team', { b: 0.35, wear: 0.42 });
  addLouverVent(body, [-23.2, 16.0, 16.0], [-1, 0, 0], 11.0, 8.5, 4, 'soviet_dark', 'steel');
  addLouverVent(body, [23.2, 16.0, 16.0], [1, 0, 0], 11.0, 8.5, 4, 'soviet_dark', 'steel');
  addHandrailRun(body, [-20.0, 10.0, 35.5], [20.0, 10.0, 35.5], 3.0, { postSpacing: 8.0 });
  addCagedLadder(body, 23.2, 20.0, 3.0, 27.5, [1, 0], 1.9);

  // Front armored steel containment plinth & twin control consoles
  body.chamferBox(-24.0, 24.0, -24.0, 7.0, 3.0, 12.5, 'soviet_iron', { b: 0.45, wear: 0.45 });
  addControlCabinet(body, -19.0, -14.0, 12.5, 5.2, 4.2, 7.5, 'lamp_amber');
  addControlCabinet(body, 19.0, -14.0, 12.5, 5.2, 4.2, 7.5, 'lamp_amber');

  // Iconic central glowing amber cloning vat tank ENCASED IN 6-RIB STEEL PROTECTIVE CAGE!
  body.cylinder([0.0, -4.0, 12.0], [0.0, -4.0, 15.0], 13.5, 12.6, 'soviet_dark', 18, true, true, 0.48);
  body.cylinder([0.0, -4.0, 14.5], [0.0, -4.0, 37.5], 11.4, 11.0, damaged ? 'charred_metal' : 'lamp_amber', 18, true, true, 0.08);
  // Heavy pressure bulkhead cap + pressure dome + 6 vertical cage ribs + 3 steel clamping bands!
  body.cylinder([0.0, -4.0, 37.0], [0.0, -4.0, 41.0], 13.2, 11.8, 'soviet_iron', 18, true, true, 0.46);
  body.sphere([0.0, -4.0, 41.0], 7.8, 'team_bright', 14, 8, 0.35);
  for (const hz of [20.0, 27.0, 34.0]) {
    body.torus([0.0, -4.0, hz], 11.8, 0.85, 'soviet_dark', 18, 6, { wear: 0.5 });
  }
  for (let k = 0; k < 6; k++) {
    const a = (k / 6) * Math.PI * 2 + Math.PI / 6;
    const ca = Math.cos(a), sa = Math.sin(a);
    if (damaged && k === 1) continue;
    body.chamferBeam([ca * 12.4, -4.0 + sa * 12.4, 13.0], [ca * 12.4, -4.0 + sa * 12.4, 39.5], 0.95, 1.15, 0.95, 1.15, 'soviet_iron', 'steel', [ca, sa, 0], 0.52);
  }

  // Twin side flanged bio-nutrient feed pipes with orange handwheel valves!
  for (const sx of [-1, 1]) {
    addFlangedPipe(body, [[sx * 16.5, 13.0, 28.0], [sx * 16.5, -4.0, 28.0], [sx * 12.0, -4.0, 24.0]], 2.0, 'steel', 'soviet_dark', 8);
    addValveWheel(body, [sx * 16.5, 4.0, 30.8], [0, 0, 1], 2.0, 'hazard_orange', 'steel');
  }
  // Front SE armored troop exit gate with safety bollards & warning beacon
  body.chamferBox(-10.5, 10.5, -26.0, -18.0, 3.2, 17.5, 'team_bright', { b: 0.32, wear: 0.42 });
  body.chamferBox(-7.2, 7.2, -26.4, -23.0, 3.4, 14.2, 'charred', { b: 0.12, wear: 0.2 });
  for (const sx of [-9.8, 9.8]) {
    body.cylinder([sx, -26.5, 3.0], [sx, -26.5, 8.8], 1.1, 1.0, 'hazard_yellow', 8, true, true, 0.45);
  }
  if (damaged) {
    addBlastCraterRubble(body, -12.0, -18.0, 3.2, 5.8, true);
  }

  return {
    id: damaged ? 'NACLON_DAMAGED' : 'NACLON',
    faction: 'soviet',
    footprint: [2, 2],
    baseSpan: [56.0, 56.0],
    buildBaseY: 3.0,
    buildGlow: [1.0, 0.65, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [{ name: 'body', mesh: body, anim: null }],
    neons: damaged ? [] : [
      { pos: [0.0, 26.0, 4.0], col: [1.0, 0.78, 0.24], rad: 12.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 28.0, 4.0], scale: 0.95 },
      { pos: [-14.0, 14.0, -12.0], scale: 0.8 },
    ],
  };
}

// ============================================================================
// 8. NAPSIS — Soviet Psychic Sensor (2x2, armored emitter petals + golden pulse core!)
// ============================================================================
export function buildNapsis({ damaged = false } = {}) {
  const body = new PbrMesh();
  const crown = new PbrMesh();
  addPad(body, 28.0, 28.0, 3.0, true, true);

  // Heavy octagonal iron pedestal + 4 sloped red buttress legs + louvers
  body.cylinder([0, 0, 3.0], [0, 0, 16.5], 18.8, 15.2, 'soviet_iron', 12, true, true, 0.42);
  body.torus([0, 0, 16.2], 15.4, 1.3, 'soviet_dark', 16, 6, { wear: 0.48 });
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    body.chamferBeam([Math.cos(a) * 14.5, Math.sin(a) * 14.5, 16.5], [Math.cos(a) * 24.5, Math.sin(a) * 24.5, 3.2], 3.8, 3.0, 4.2, 3.4, 'team_bright', 'soviet_dark', [Math.cos(a), Math.sin(a), 0.5], 0.45);
  }
  addLouverVent(body, [0.0, -17.5, 9.5], [0, -1, 0], 9.0, 6.2, 4, 'soviet_dark', 'steel');
  addControlCabinet(body, -19.5, 0.0, 3.0, 4.6, 5.2, 8.0, 'lamp_gold');

  // Central glowing psychic amplifier column + 3 copper resonance rings + 4 trussed iron support pylons
  body.cylinder([0, 0, 15.5], [0, 0, 40.0], 6.4, 5.4, damaged ? 'charred' : 'lamp_gold', 14, true, true, 0.0);
  for (const hz of [22.0, 28.0, 34.0]) {
    body.torus([0, 0, hz], 8.6, 0.9, 'copper', 16, 6, { wear: 0.32 });
  }
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBeam([ca * 13.5, sa * 13.5, 15.5], [ca * 11.2, sa * 11.2, 40.5], 1.6, 1.8, 1.3, 1.5, 'soviet_dark', 'steel', [ca, sa, 0], 0.48);
  }

  // Rotating dark-iron multi-petal psychic sensor dome crown + tall spire antenna!
  crown.cylinder([0, 0, 39.0], [0, 0, 44.5], 16.2, 14.2, 'soviet_dark', 16, true, true, 0.44);
  crown.torus([0, 0, 41.8], 16.5, 1.25, 'team_bright', 18, 6, { wear: 0.45 });
  addRibbedDome(crown, 0.0, 0.0, 44.0, 13.2, {
    matShell: 'soviet_iron', matRib: 'soviet_dark', matTeam: 'team_bright',
    ribCount: 6, heightScale: 0.78, damaged,
  });
  for (let k = 0; k < 6; k++) {
    if (damaged && k === 2) continue;
    const a = (k / 6) * Math.PI * 2;
    crown.chamferBeam([Math.cos(a) * 14.0, Math.sin(a) * 14.0, 42.5], [Math.cos(a) * 20.5, Math.sin(a) * 20.5, 48.0], 2.2, 0.85, 1.4, 0.65, 'team', 'soviet_dark', [0, 0, 1], 0.46);
  }
  crown.cylinder([0, 0, 54.0], [0, 0, 66.0], 1.6, 0.45, 'silver', 8, true, true, 0.35);
  if (!damaged) {
    crown.sphere([0, 0, 66.8], 1.8, 'lamp_gold', 8, 6, 0.0);
  }

  return {
    id: damaged ? 'NAPSIS_DAMAGED' : 'NAPSIS',
    faction: 'soviet',
    footprint: [2, 2],
    baseSpan: [56.0, 56.0],
    buildBaseY: 3.0,
    buildGlow: [1.0, 0.68, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'crown', mesh: crown, anim: damaged ? null : { type: 'spin_y', speed: 1.6, pivot: [0.0, 42.0, 0.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [0.0, 29.0, 0.0], col: [1.0, 0.78, 0.26], rad: 10.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 30.0, 0.0], scale: 0.9 },
      { pos: [-12.0, 12.0, 12.0], scale: 0.75 },
    ],
  };
}

// ============================================================================
// 9. NANRCT — Soviet Nuclear Reactor (4x4, 3 TRUE HOLLOW hyperbolic cooling towers + green core!)
// ============================================================================
export function buildNanrct({ damaged = false } = {}) {
  const body = new PbrMesh();
  addPad(body, 56.0, 56.0, 3.6, true, true);

  // Central radioactive GREEN nuclear containment core with protective steel cage, catwalk & louvers!
  body.cylinder([0, 0, 3.6], [0, 0, 26.5], 21.0, 19.5, 'concrete', 20, true, true, 0.42);
  body.torus([0, 0, 26.2], 20.0, 2.5, 'team_bright', 20, 8, { wear: 0.42 });
  addCircularCatwalk(body, 0.0, 0.0, 22.0, 19.8, 24.0, -Math.PI, Math.PI, 18);
  // True glowing GREEN radioactive heavy-water core with armored steel blast-grate cage!
  body.cylinder([0, 0, 24.5], [0, 0, 28.0], 15.8, 15.8, damaged ? 'ember_glow' : 'lamp_green', 18, true, true, 0.0);
  body.torus([0, 0, 28.2], 12.0, 0.9, 'soviet_dark', 18, 6, { wear: 0.48 });
  for (let k = 0; k < 4; k++) {
    const a = (k / 4) * Math.PI;
    body.chamferBeam([Math.cos(a) * -17.0, Math.sin(a) * -17.0, 29.0], [Math.cos(a) * 17.0, Math.sin(a) * 17.0, 29.0], 1.1, 0.85, 1.1, 0.85, 'soviet_dark', 'steel', [0, 0, 1], 0.5);
  }
  addControlCabinet(body, 0.0, -34.0, 3.6, 10.0, 5.5, 11.0, 'lamp_green');
  addLouverVent(body, [0.0, -20.5, 13.0], [0, -1, 0], 12.0, 8.0, 4, 'soviet_dark', 'steel');

  // 3 TRUE HOLLOW hyperbolic Soviet brick/concrete cooling towers (NO flat yellow caps!)
  const towers = [
    { x: 0.0, y: 35.0, h: 64.0, broken: false, lad: Math.PI * 0.5 },
    { x: -34.5, y: -21.0, h: 54.0, broken: damaged, lad: Math.PI * 1.15 },
    { x: 34.5, y: -21.0, h: 54.0, broken: false, lad: -Math.PI * 0.15 },
  ];
  for (const t of towers) {
    addHollowCoolingTower(body, t.x, t.y, 3.6, t.h, 19.2, 12.6, 14.8, {
      matOuter: 'brick',
      matRim: 'concrete_light',
      matBand: 'soviet_iron',
      matInner: 'charred',
      segs: 20,
      damaged: t.broken,
      ladderAngle: t.lad,
    });
    // Heavy twin arched flanged coolant manifolds with orange handwheel valves!
    addFlangedPipe(body, [
      [t.x * 0.62, t.y * 0.62, 20.0],
      [t.x * 0.42, t.y * 0.42, 36.5],
      [t.x * 0.16, t.y * 0.16, 26.8],
    ], 3.2, 'steel', 'soviet_dark', 10);
    addValveWheel(body, [t.x * 0.42, t.y * 0.42, 40.4], [0, 0, 1], 2.5, 'hazard_orange', 'steel');
  }
  if (damaged) {
    addBlastCraterRubble(body, -28.0, -18.0, 34.0, 7.8, true);
  }

  return {
    id: damaged ? 'NANRCT_DAMAGED' : 'NANRCT',
    faction: 'soviet',
    footprint: [4, 4],
    baseSpan: [116.0, 116.0],
    buildBaseY: 3.6,
    buildGlow: [0.32, 1.0, 0.45],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [{ name: 'body', mesh: body, anim: null }],
    neons: [
      { pos: [0.0, 32.0, 0.0], col: [0.30, 1.0, 0.36], rad: 16.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [-32.0, 36.0, 20.0], scale: 1.2 },
      { pos: [0.0, 30.0, 0.0], scale: 1.1 },
      { pos: [28.0, 22.0, 18.0], scale: 0.95 },
    ],
  };
}

// ============================================================================
// 10. GAOREP — Allied Ore Purifier (3x3, finned furnace + clamped silver ring + valves!)
// ============================================================================
export function buildGaorep({ damaged = false } = {}) {
  const body = new PbrMesh();
  const rotor = new PbrMesh();
  addPad(body, 42.0, 42.0, 3.0, false, true);

  // Central multi-tier Allied molecular purifying furnace with 8 vertical radiator fins & circular catwalk!
  body.cylinder([0, 0, 3.0], [0, 0, 21.0], 21.5, 18.2, 'allied_white', 20, true, true, 0.36);
  body.cylinder([0, 0, 20.8], [0, 0, 26.2], 17.8, 16.8, damaged ? 'ember_glow' : 'lamp_amber', 20, true, true, 0.0);
  body.cylinder([0, 0, 26.0], [0, 0, 40.0], 16.8, 11.2, damaged ? 'charred_metal' : 'allied_white', 20, true, true, 0.38);
  body.cylinder([0, 0, 40.0], [0, 0, 56.0], 8.2, 6.4, 'allied_steel', 16, true, true, 0.42);
  body.torus([0, 0, 55.6], 6.6, 0.9, 'team_bright', 16, 6, { wear: 0.42 });
  body.cylinder([0, 0, 54.5], [0, 0, 56.4], 5.1, 5.1, 'charred', 14, true, true, 0.1);
  // 8 vertical armored heat-sink fins spanning furnace waist
  for (let k = 0; k < 8; k++) {
    const a = (k / 8) * Math.PI * 2;
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBeam([ca * 21.0, sa * 21.0, 6.0], [ca * 16.5, sa * 16.5, 38.0], 1.1, 1.5, 0.85, 1.1, 'allied_steel', 'silver', [ca, sa, 0], 0.46);
  }
  addCircularCatwalk(body, 0.0, 0.0, 28.5, 16.8, 21.0, -Math.PI, Math.PI, 16);
  addCagedLadder(body, 0.0, 21.5, 3.0, 28.5, [0, 1], 2.0);
  addControlCabinet(body, -30.0, -28.0, 3.0, 6.5, 4.8, 9.5, 'lamp_amber');

  // Iconic encircling silver molecular conduit torus clamped by 6 team-color electromagnetic yokes & flanged feed pipes!
  body.torus([0, 0, 13.0], 31.0, 3.5, 'allied_white', 28, 12, { wear: 0.38 });
  body.torus([0, 0, 13.0], 31.0, 1.0, 'silver', 28, 6, { wear: 0.35 });
  for (let k = 0; k < 6; k++) {
    const a = k * (Math.PI / 3) - Math.PI / 2;
    const ca = Math.cos(a), sa = Math.sin(a);
    const isMajor = k % 2 === 0;
    if (isMajor) {
      body.chamferBox(ca * 31.0 - 5.8, ca * 31.0 + 5.8, sa * 31.0 - 5.8, sa * 31.0 + 5.8, 3.0, 25.0, 'team_bright', { b: 0.45, wear: 0.4 });
      addFlangedPipe(body, [[ca * 28.0, sa * 28.0, 19.0], [ca * 22.0, sa * 22.0, 22.0], [ca * 18.0, sa * 18.0, 18.0]], 1.9, 'silver', 'allied_trim', 8);
      addValveWheel(body, [ca * 24.0, sa * 24.0, 25.0], [0, 0, 1], 1.9, 'hazard_orange', 'steel');
    } else {
      body.chamferBox(ca * 31.0 - 3.6, ca * 31.0 + 3.6, sa * 31.0 - 3.6, sa * 31.0 + 3.6, 3.0, 18.5, 'allied_steel', { b: 0.3, wear: 0.45 });
    }
  }
  // Spinning molecular separator ring on upper furnace neck
  rotor.torus([0, 0, 44.5], 11.8, 1.0, 'team_bright', 20, 6, { wear: 0.4 });
  for (let k = 0; k < 4; k++) {
    const a = (k / 4) * Math.PI * 2;
    rotor.chamferBox(Math.cos(a) * 11.8 - 1.6, Math.cos(a) * 11.8 + 1.6, Math.sin(a) * 11.8 - 1.6, Math.sin(a) * 11.8 + 1.6, 42.8, 46.2, 'lamp_amber', { b: 0.15, wear: 0.0 });
  }
  if (damaged) {
    addBlastCraterRubble(body, -20.0, -20.0, 3.2, 6.8, true);
  }

  return {
    id: damaged ? 'GAOREP_DAMAGED' : 'GAOREP',
    faction: 'allied',
    footprint: [3, 3],
    baseSpan: [84.0, 84.0],
    buildBaseY: 3.0,
    buildGlow: [1.0, 0.72, 0.24],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'rotor', mesh: rotor, anim: damaged ? null : { type: 'spin_y', speed: 2.0, pivot: [0.0, 44.5, 0.0] } },
    ],
    neons: [
      { pos: [0.0, 24.0, 0.0], col: [1.0, 0.68, 0.20], rad: 12.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 32.0, 0.0], scale: 1.05 },
      { pos: [-22.0, 14.0, 14.0], scale: 0.9 },
    ],
  };
}

// ============================================================================
// 11. GTGCAN — French Grand Cannon (2x2, hydraulic outriggers + optical rangefinder!)
// ============================================================================
export function buildGtgcan({ damaged = false } = {}) {
  const body = new PbrMesh();
  const turret = new PbrMesh();

  // Heavy X-shaped concrete/steel recoil anchor base + toothed slewing ring + hydraulic stabilizer jacks
  body.cylinder([0, 0, 0.0], [0, 0, 5.8], 21.5, 19.8, 'allied_steel', 20, true, true, 0.40);
  body.cylinder([0, 0, 5.8], [0, 0, 9.2], 17.5, 16.4, 'team_bright', 20, true, true, 0.38);
  addGearRing(body, 0, 0, 8.8, 11.8, 13.8, 15.8, 18, 'allied_trim', 'steel');
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBeam([ca * 14.0, sa * 14.0, 5.5], [ca * 31.0, sa * 31.0, 2.2], 4.4, 3.4, 3.4, 2.8, 'allied_white', 'allied_steel', [ca, sa, 0.6], 0.42);
    body.cylinder([ca * 30.0, sa * 30.0, 0.0], [ca * 30.0, sa * 30.0, 6.2], 4.4, 3.8, 'allied_trim', 12, true, true, 0.48);
    body.torus([ca * 30.0, sa * 30.0, 5.6], 3.8, 0.7, 'hazard_yellow', 12, 6, { wear: 0.45 });
    addHydraulicCylinder(body, [ca * 17.0, sa * 17.0, 8.2], [ca * 29.0, sa * 29.0, 5.2], 0.9);
  }
  addControlCabinet(body, -18.0, -18.0, 0.0, 5.0, 4.0, 7.5, 'lamp_cyan');

  // --- Animated Part: 360-deg Tracking Colossal Grand Cannon Turret (+X forward, ~22 deg pitch) ---
  const turZ = 11.2;
  const pitch = damaged ? 0.14 : 0.38;
  const gunOrig = [0, 0, turZ + 9.2];
  turret.cylinder([0, 0, turZ - 1.0], [0, 0, turZ + 4.8], 14.4, 13.4, 'allied_steel', 18, true, true, 0.42);
  // Heavy sloped Allied white + team-color breech gunhouse + rear ammo bustle + side rangefinder optics
  turret.chamferBox(-20.0, 12.5, -11.0, 11.0, turZ + 3.5, turZ + 18.2, damaged ? 'charred_metal' : 'allied_white', { b: 0.8, wear: 0.38 });
  turret.chamferBox(-17.0, 9.5, -11.6, 11.6, turZ + 8.5, turZ + 14.5, 'team_bright', { b: 0.4, wear: 0.40 });
  turret.chamferBox(-24.0, -19.5, -8.5, 8.5, turZ + 5.5, turZ + 15.5, 'allied_steel', { b: 0.4, wear: 0.45 });
  // Side optical fire-control rangefinder cupola & whip antenna
  turret.chamferBox(-4.0, 6.0, 10.5, 15.0, turZ + 12.0, turZ + 17.5, 'allied_steel', { b: 0.3, wear: 0.42 });
  turret.chamferBox(5.5, 6.8, 11.4, 14.2, turZ + 13.2, turZ + 16.2, 'glass_blue', { b: 0.1, wear: 0.1 });
  turret.cylinder([-14.0, -8.0, turZ + 18.0], [-14.0, -8.0, turZ + 30.0], 0.55, 0.25, 'silver', 6, true, true, 0.3);
  // Massive long siege barrel + fume extractor + recoil jackets + perforated muzzle brake!
  addPitchedCyl(turret, gunOrig, pitch, 6.0, 23.0, 0.0, 1.0, 5.4, 4.5, 'allied_steel', 18, 0.42);
  addPitchedCyl(turret, gunOrig, pitch, 22.0, 53.0, 0.0, 1.0, 3.7, 2.9, 'allied_white', 18, 0.36);
  addPitchedCyl(turret, gunOrig, pitch, 31.0, 39.0, 0.0, 1.0, 4.6, 4.6, 'team_bright', 16, 0.38); // Bore evacuator
  addPitchedCyl(turret, gunOrig, pitch, 50.0, 57.5, 0.0, 1.0, 3.4, 4.8, 'gunmetal', 16, 0.52); // Heavy muzzle brake
  for (const sy of [-4.4, 4.4]) {
    addPitchedCyl(turret, gunOrig, pitch, 4.0, 25.0, sy, -3.2, 1.5, 1.25, 'silver', 10, 0.42);
  }
  const mzDist = 58.5;
  const mzX = gunOrig[0] + mzDist * Math.cos(pitch);
  const mzZ = gunOrig[2] + mzDist * Math.sin(pitch);

  return {
    id: damaged ? 'GTGCAN_DAMAGED' : 'GTGCAN',
    faction: 'allied',
    footprint: [2, 2],
    baseSpan: [60.0, 60.0],
    buildBaseY: 2.5,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    muzzleLocal: [mzX, mzZ, 0.0],
    muzzlePart: 'turret_gcannon',
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'turret_gcannon',
        mesh: turret,
        anim: { type: 'turret_track', pivot: [0, turZ, 0], recoil_dist: 6.8, recoil_pitch: pitch },
      },
    ],
    neons: [
      { pos: [mzX, mzZ, 0.0], col: [1.0, 0.72, 0.22], rad: 14.5, powerDriven: false, muzzleDriven: true, attachPart: 'turret_gcannon' },
    ],
    fireSites: [
      { pos: [-10.0, 16.0, 8.0], scale: 1.0 },
      { pos: [12.0, 10.0, -10.0], scale: 0.85 },
    ],
  };
}

// ============================================================================
// 12. GACSPH — Allied Chronosphere (4x3, ribbed exoskeleton dome + twin coil towers!)
// ============================================================================
export function buildGacsph({ damaged = false } = {}) {
  const body = new PbrMesh();
  const ring = new PbrMesh();
  addPad(body, 42.0, 56.0, 3.2, false, true);

  // Giant ribbed Allied Chronosphere dome on SE (-Y) half with meridional armor skeleton & glowing chrono panels!
  body.cylinder([0.0, -14.0, 3.2], [0.0, -14.0, 11.5], 34.5, 32.5, 'team_bright', 24, true, true, 0.38);
  addRibbedDome(body, 0.0, -14.0, 10.5, 31.5, {
    matShell: 'allied_white', matRib: 'allied_steel', matTeam: 'team_bright',
    ribCount: 10, heightScale: 0.90, damaged,
  });
  // Signature row of glowing cyan/blue chrono emitter louvers arching over the dome
  for (let k = -3; k <= 3; k++) {
    const ang = k * 0.25;
    const py = -14.0 + Math.sin(ang) * 32.0;
    const pz = 10.5 + Math.cos(ang) * 28.8;
    body.chamferBox(-6.5, 6.5, py - 2.4, py + 2.4, pz - 1.2, pz + 2.0, 'team_bright', { b: 0.2, wear: 0.32 });
    if (!damaged || k !== 0) {
      body.chamferBox(-4.8, 4.8, py - 1.2, py + 1.2, pz + 1.5, pz + 2.4, 'lamp_cyan', { b: 0.08, wear: 0.0 });
    }
  }
  addCircularCatwalk(body, 0.0, -14.0, 11.5, 32.5, 36.2, -Math.PI * 0.9, Math.PI * 0.1, 14);
  addControlCabinet(body, -34.0, -44.0, 3.2, 6.5, 4.8, 9.2, 'lamp_cyan');

  // NW (+Y) Twin High-Energy Chrono Accelerator Coil Towers with copper induction rings, truss bridge & coolant pipes!
  body.chamferBox(-26.0, 26.0, 22.0, 50.0, 3.2, 18.0, 'allied_steel', { b: 0.5, wear: 0.42 });
  addLouverVent(body, [-26.2, 36.0, 11.0], [-1, 0, 0], 18.0, 8.5, 4, 'allied_trim', 'steel');
  addLouverVent(body, [26.2, 36.0, 11.0], [1, 0, 0], 18.0, 8.5, 4, 'allied_trim', 'steel');
  for (const sx of [-18.0, 18.0]) {
    const broken = damaged && sx < 0;
    const th = broken ? 24.0 : 44.0;
    body.chamferBox(sx - 6.5, sx + 6.5, 25.0, 48.0, 17.5, th, broken ? 'charred_metal' : 'team', { b: 0.6, wear: 0.38 });
    body.chamferBox(sx - 3.0, sx + 3.0, 23.8, 49.2, 20.0, th - 2.0, broken ? 'charred' : 'lamp_cyan', { b: 0.15, wear: 0.0 });
    if (!broken) {
      for (const cz of [24.0, 31.0, 38.0]) {
        body.torus([sx, 36.5, cz], 8.2, 1.0, 'copper', 16, 6, { wear: 0.32 });
      }
      body.sphere([sx, 36.5, th + 2.8], 4.2, 'tesla_orb', 14, 10, 0.14);
    }
    // Flanged conduit pipe feeding energy from accelerator tower straight into Chronosphere dome!
    addFlangedPipe(body, [[sx, 25.0, 26.0], [sx * 0.72, 12.0, 28.0], [sx * 0.55, 6.0, 22.0]], 2.1, 'silver', 'allied_trim', 10);
  }
  addSteelTrussSpan(body, [-18.0, 36.5, 36.0], [18.0, 36.5, 36.0], 2.2, 2.2, {
    bays: 4, matChord: 'allied_white', matBrace: 'silver',
  });
  addCagedLadder(body, 26.2, 44.0, 3.2, 18.5, [1, 0], 2.0);

  // Rotating glowing cyan chrono torus ring with 4 metallic phase nodes hovering around dome crown!
  ring.torus([0.0, -14.0, 37.5], 23.5, 1.35, 'lamp_cyan', 28, 8, { wear: 0.0 });
  for (let k = 0; k < 4; k++) {
    const a = (k / 4) * Math.PI * 2;
    ring.chamferBox(Math.cos(a) * 23.5 - 2.2, Math.cos(a) * 23.5 + 2.2, -14.0 + Math.sin(a) * 23.5 - 2.2, -14.0 + Math.sin(a) * 23.5 + 2.2, 35.2, 39.8, 'allied_white', { b: 0.25, wear: 0.38 });
  }

  return {
    id: damaged ? 'GACSPH_DAMAGED' : 'GACSPH',
    faction: 'allied',
    footprint: [3, 4],
    baseSpan: [84.0, 112.0],
    buildBaseY: 3.2,
    buildGlow: [0.32, 0.90, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'chrono_ring', mesh: ring, anim: damaged ? null : { type: 'spin_y', speed: 2.4, pivot: [0.0, 37.5, 14.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [0.0, 42.0, 14.0], col: [0.35, 0.92, 1.0], rad: 16.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 36.0, 14.0], scale: 1.15 },
      { pos: [-18.0, 24.0, -36.0], scale: 0.95 },
    ],
  };
}

// ============================================================================
// 13. GAWEAT — Allied Weather Control Device (3x3, stacked insulator rings + caged orb!)
// ============================================================================
export function buildGaweat({ damaged = false } = {}) {
  const body = new PbrMesh();
  const ring = new PbrMesh();
  addPad(body, 42.0, 42.0, 3.2, false, true);

  // Heavy tiered octagonal armored weather-control generator base + 4 radiator fin piers + louvers
  body.cylinder([0, 0, 3.2], [0, 0, 11.5], 35.5, 31.0, 'allied_steel', 8, true, true, 0.40);
  body.torus([0, 0, 11.2], 31.2, 1.8, 'team_bright', 20, 8, { wear: 0.40 });
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    addLouverVent(body, [ca * 32.8, sa * 32.8, 7.5], [ca, sa, 0], 11.5, 5.5, 3, 'allied_trim', 'steel');
  }
  addControlCabinet(body, 0.0, -35.5, 3.2, 8.5, 4.8, 9.0, 'lamp_cyan');

  // Central high-voltage column wrapped in 5 stacked copper/steel electromagnetic insulator discs!
  body.cylinder([0, 0, 11.0], [0, 0, 44.0], 13.5, 9.2, 'allied_white', 18, true, true, 0.36);
  for (let i = 0; i < 5; i++) {
    const hz = 16.0 + i * 5.8;
    const rr = 15.8 - i * 0.95;
    body.torus([0, 0, hz], rr, 1.35, i % 2 === 0 ? 'team_bright' : 'copper', 20, 8, { wear: 0.35 });
  }
  // Central giant lightning storm metal sphere ENCASED IN MERIDIONAL FARADAY CAGE & LIGHTNING SPIRE!
  body.sphere([0, 0, 58.5], 17.5, damaged ? 'charred_metal' : 'tesla_orb', 24, 16, 0.14);
  for (let k = 0; k < 4; k++) {
    const a = (k / 4) * Math.PI;
    body.torus([0, 0, 58.5], 18.2, 0.85, 'allied_steel', 24, 6, { axis: [Math.cos(a), Math.sin(a), 0.0], wear: 0.42 });
  }
  body.torus([0, 0, 58.5], 18.4, 1.15, 'team_bright', 24, 6, { wear: 0.40 });
  body.cylinder([0, 0, 75.0], [0, 0, 88.0], 2.0, 0.45, 'silver', 10, true, true, 0.3);
  if (!damaged) {
    body.sphere([0, 0, 88.8], 2.2, 'lamp_cyan', 10, 6, 0.0);
  }

  // 4 Corner Satellite Ionizer Pylons with stacked insulator collars, flanged feeder conduits & orbs!
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(a), sa = Math.sin(a);
    const broken = damaged && k === 2;
    const px = ca * 27.5, py = sa * 27.5;
    body.cylinder([px, py, 3.2], [px, py, broken ? 14.0 : 24.5], 8.6, 6.8, 'allied_white', 14, true, true, 0.38);
    body.torus([px, py, 14.5], 8.4, 1.0, 'team_bright', 14, 6, { wear: 0.4 });
    body.torus([px, py, 20.5], 7.6, 0.9, 'copper', 14, 6, { wear: 0.35 });
    if (!broken) {
      body.sphere([px, py, 29.0], 7.4, 'tesla_orb', 16, 10, 0.14);
      body.torus([px, py, 29.0], 7.8, 0.55, 'allied_steel', 16, 6, { wear: 0.4 });
    }
    // Arched high-voltage bus pipe connecting satellite pylon straight to central tower!
    addFlangedPipe(body, [[px * 0.82, py * 0.82, 19.0], [px * 0.58, py * 0.58, 28.0], [px * 0.38, py * 0.38, 25.0]], 1.65, 'silver', 'allied_trim', 8);
  }

  // Dual intersecting rotating electric storm rings around central orb!
  ring.torus([0, 0, 58.5], 23.8, 1.15, 'lamp_cyan', 28, 6, { axis: [0.35, 0.2, 0.91], wear: 0.0 });
  ring.torus([0, 0, 58.5], 22.0, 0.85, 'silver', 28, 6, { axis: [-0.32, 0.28, 0.90], wear: 0.35 });

  return {
    id: damaged ? 'GAWEAT_DAMAGED' : 'GAWEAT',
    faction: 'allied',
    footprint: [3, 3],
    baseSpan: [84.0, 84.0],
    buildBaseY: 3.2,
    buildGlow: [0.42, 0.88, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'storm_ring', mesh: ring, anim: damaged ? null : { type: 'spin_y', speed: 3.0, pivot: [0.0, 58.5, 0.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [0.0, 58.5, 0.0], col: [0.48, 0.90, 1.0], rad: 16.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 54.0, 0.0], scale: 1.1 },
      { pos: [-22.0, 16.0, 22.0], scale: 0.95 },
    ],
  };
}

// ============================================================================
// 14. NAIRON — Soviet Iron Curtain Device (3x3, trussed heavy arms + ribbed obsidian orb!)
// ============================================================================
export function buildNairon({ damaged = false } = {}) {
  const body = new PbrMesh();
  const ring = new PbrMesh();
  addPad(body, 42.0, 42.0, 3.2, true, true);

  // Heavy octagonal reinforced Soviet blast dais + thick perimeter team-color power busbar torus!
  body.cylinder([0, 0, 3.2], [0, 0, 9.5], 37.5, 34.0, 'soviet_iron', 8, true, true, 0.44);
  body.torus([0, 0, 11.2], 33.8, 2.8, 'team_bright', 24, 10, { wear: 0.42 });
  body.cylinder([0, 0, 9.0], [0, 0, 19.5], 18.8, 15.0, 'team', 18, true, true, 0.40);
  body.torus([0, 0, 19.2], 15.2, 1.4, 'soviet_dark', 18, 6, { wear: 0.48 });
  body.cylinder([0, 0, 19.0], [0, 0, 24.5], 12.6, 11.8, damaged ? 'charred' : 'ember_glow', 16, true, true, 0.0);
  addControlCabinet(body, 0.0, -35.0, 3.2, 9.5, 5.2, 10.0, 'lamp_red');
  addLouverVent(body, [-34.5, 0.0, 6.5], [-1, 0, 0], 14.0, 5.5, 3, 'soviet_dark', 'steel');
  addLouverVent(body, [34.5, 0.0, 6.5], [1, 0, 0], 14.0, 5.5, 3, 'soviet_dark', 'steel');

  // Floating ominous armored dark-iron Curtain Core Sphere with 6 crimson energy seams & polar emitters!
  body.sphere([0, 0, 45.0], 17.8, 'soviet_dark', 24, 16, 0.25);
  for (let k = 0; k < 6; k++) {
    const a = (k / 6) * Math.PI * 2;
    const ca = Math.cos(a), sa = Math.sin(a);
    const pts = [];
    for (let vi = 0; vi <= 8; vi++) {
      const phi = -Math.PI * 0.42 + (vi / 8) * (Math.PI * 0.84);
      pts.push([ca * Math.cos(phi) * 18.3, sa * Math.cos(phi) * 18.3, 45.0 + Math.sin(phi) * 18.3]);
    }
    body.tubeStrip(pts, 1.05, k % 2 === 0 ? 'soviet_iron' : 'team_bright', 8);
  }
  body.torus([0, 0, 34.0], 15.2, 1.4, damaged ? 'charred' : 'lamp_red', 22, 6, { wear: 0.0 });
  body.torus([0, 0, 56.0], 13.8, 1.2, damaged ? 'charred' : 'lamp_red', 22, 6, { wear: 0.0 });
  body.cylinder([0, 0, 61.5], [0, 0, 74.0], 4.2, 0.9, 'soviet_iron', 12, true, true, 0.45);
  if (!damaged) {
    body.sphere([0, 0, 75.0], 2.5, 'lamp_red', 10, 6, 0.0);
  }

  // 3 Colossal open-truss steel clamping buttress arms + heavy flanged power conduits cradling the Iron Curtain!
  for (let k = 0; k < 3; k++) {
    const a = k * (Math.PI * 2 / 3) - Math.PI / 6;
    const ca = Math.cos(a), sa = Math.sin(a);
    // Base armored anchor pier
    body.chamferBox(ca * 33.0 - 6.0, ca * 33.0 + 6.0, sa * 33.0 - 6.0, sa * 33.0 + 6.0, 3.2, 18.5, 'soviet_dark', { b: 0.45, wear: 0.48 });
    addSteelTrussSpan(body, [ca * 32.0, sa * 32.0, 15.0], [ca * 24.5, sa * 24.5, 44.0], 3.0, 3.0, {
      bays: 5, matChord: 'soviet_iron', matBrace: 'team_bright',
    });
    addSteelTrussSpan(body, [ca * 24.5, sa * 24.5, 44.0], [ca * 17.5, sa * 17.5, 45.5], 2.6, 2.6, {
      bays: 2, matChord: 'team_bright', matBrace: 'soviet_dark',
    });
    addFlangedPipe(body, [
      [ca * 30.0, sa * 30.0, 12.0],
      [ca * 27.5, sa * 27.5, 36.0],
      [ca * 17.5, sa * 17.5, 41.0],
    ], 2.2, 'copper_dark', 'soviet_dark', 10);
  }
  ring.torus([0, 0, 45.0], 22.8, 1.1, 'lamp_red', 26, 6, { axis: [0.3, -0.35, 0.88], wear: 0.0 });

  return {
    id: damaged ? 'NAIRON_DAMAGED' : 'NAIRON',
    faction: 'soviet',
    footprint: [3, 3],
    baseSpan: [84.0, 84.0],
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.24, 0.16],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'curtain_ring', mesh: ring, anim: damaged ? null : { type: 'spin_y', speed: -2.6, pivot: [0.0, 45.0, 0.0] } },
    ],
    neons: [
      { pos: [0.0, 38.0, 0.0], col: [1.0, 0.24, 0.14], rad: 16.0, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 44.0, 0.0], scale: 1.15 },
      { pos: [-22.0, 16.0, 14.0], scale: 0.95 },
    ],
  };
}

// ============================================================================
// 15. NAMISL — Soviet Nuclear Missile Silo (3x3, blast doors + hydraulics + ICBM!)
// ============================================================================
export function buildNamisl({ damaged = false } = {}) {
  const body = new PbrMesh();
  const missile = new PbrMesh();
  addPad(body, 42.0, 42.0, 3.6, true, true);

  // Heavy octagonal reinforced concrete underground silo bunker + deep dark launch tube + exhaust deflectors
  body.cylinder([0, 0, 3.6], [0, 0, 14.5], 35.5, 30.5, 'concrete', 8, true, true, 0.42);
  body.torus([0, 0, 14.5], 29.0, 2.2, 'hazard_yellow', 20, 8, { wear: 0.45 });
  body.cylinder([0, 0, 6.0], [0, 0, 15.2], 23.5, 23.5, 'charred', 18, true, true, 0.18);

  // 4 Massive diagonal reinforced exhaust vents & team-colored corner bunker piers + safety handrails
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBox(ca * 29.5 - 6.8, ca * 29.5 + 6.8, sa * 29.5 - 6.8, sa * 29.5 + 6.8, 3.6, 19.5, 'team', { b: 0.42, wear: 0.42 });
    body.chamferBox(ca * 31.5 - 4.2, ca * 31.5 + 4.2, sa * 31.5 - 4.2, sa * 31.5 + 4.2, 6.0, 14.0, 'charred', { b: 0.2, wear: 0.35 });
    body.cylinder([ca * 29.5, sa * 29.5, 19.5], [ca * 29.5, sa * 29.5, 23.0], 1.2, 1.0, 'soviet_iron', 8, true, true, 0.45);
    body.sphere([ca * 29.5, sa * 29.5, 23.8], 1.4, damaged && k === 2 ? 'charred' : 'lamp_red', 8, 6, 0.0);
  }

  // Heavy PARTIALLY-OPENED Armored Sliding/Tilting Silo Blast Doors with Hydraulic Actuators!
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 24.0 - 7.5, sx * 24.0 + 7.5, -16.5, 16.5, 14.5, 18.8, 'soviet_iron', { b: 0.4, wear: 0.5 });
    body.chamferBox(sx * 24.0 - 6.5, sx * 24.0 + 6.5, -14.5, 14.5, 18.5, 19.6, 'hazard_yellow', { b: 0.12, wear: 0.45 });
    // Twin heavy hydraulic actuator rams opening the blast door leaves
    addHydraulicCylinder(body, [sx * 36.0, -9.0, 8.0], [sx * 28.0, -9.0, 16.5], 1.25);
    addHydraulicCylinder(body, [sx * 36.0, 9.0, 8.0], [sx * 28.0, 9.0, 16.5], 1.25);
  }
  // Small reinforced concrete Launch Control Bunker & Cryogenic Fuel Piping on NW side
  body.chamferBox(-14.0, 14.0, 28.0, 40.0, 3.6, 20.5, 'concrete_dark', { b: 0.4, wear: 0.44 });
  body.chamferBox(-10.0, 10.0, 26.8, 28.4, 13.0, 17.0, 'lamp_amber', { b: 0.1, wear: 0.0 });
  addFlangedPipe(body, [[-12.0, 34.0, 18.0], [-18.0, 22.0, 18.0], [-18.0, 14.0, 14.0]], 1.8, 'steel', 'soviet_dark', 8);
  addValveWheel(body, [-18.0, 22.0, 21.2], [0, 0, 1], 2.0, 'hazard_orange', 'steel');
  addHandrailRun(body, [-14.0, -37.0, 3.6], [14.0, -37.0, 3.6], 3.4, { postSpacing: 7.0 });

  // Iconic Two-Stage Soviet Nuclear ICBM poised inside launch silo (with umbilical tower & fins!)
  missile.cylinder([0, 0, 8.0], [0, 0, 28.0], 8.6, 8.0, 'allied_white', 18, true, true, 0.30);
  missile.torus([0, 0, 28.0], 8.2, 0.95, 'soviet_dark', 18, 6, { wear: 0.45 });
  missile.cylinder([0, 0, 28.0], [0, 0, 44.0], 7.8, 6.8, 'allied_white', 18, true, true, 0.30);
  missile.cylinder([0, 0, 44.0], [0, 0, 60.0], 6.8, 1.1, 'team_bright', 18, true, true, 0.25);
  missile.torus([0, 0, 43.8], 7.1, 0.9, 'hazard_yellow', 18, 6, { wear: 0.35 });
  missile.torus([0, 0, 21.0], 8.5, 0.9, 'team_bright', 18, 6, { wear: 0.35 });
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    missile.chamferBeam([Math.cos(a) * 8.0, Math.sin(a) * 8.0, 10.5], [Math.cos(a) * 15.5, Math.sin(a) * 15.5, 9.5], 1.4, 7.2, 0.9, 3.6, 'soviet_iron', 'team_bright', [0, 0, 1], 0.46);
  }
  if (damaged) {
    addBlastCraterRubble(body, -18.0, -18.0, 14.0, 7.0, true);
  }

  return {
    id: damaged ? 'NAMISL_DAMAGED' : 'NAMISL',
    faction: 'soviet',
    footprint: [3, 3],
    baseSpan: [84.0, 84.0],
    buildBaseY: 3.6,
    buildGlow: [1.0, 0.38, 0.16],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'missile', mesh: missile, anim: damaged ? null : { type: 'charge_pulse_y', pivot: [0, 24, 0], idle_amp: 0.6, charge_lift: 12.0, speed: 1.5 } },
    ],
    neons: [
      { pos: [0.0, 17.0, 0.0], col: [1.0, 0.32, 0.12], rad: 12.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [-16.0, 15.0, 16.0], scale: 1.1 },
      { pos: [14.0, 17.0, -14.0], scale: 0.95 },
    ],
  };
}

export const RA2_TECH_SUPER_BUILDERS = [
  buildGadept, () => buildGadept({ damaged: true }),
  buildNadept, () => buildNadept({ damaged: true }),
  buildGatech, () => buildGatech({ damaged: true }),
  buildNatech, () => buildNatech({ damaged: true }),
  buildGagap, () => buildGagap({ damaged: true }),
  buildGaspysat, () => buildGaspysat({ damaged: true }),
  buildNaclon, () => buildNaclon({ damaged: true }),
  buildNapsis, () => buildNapsis({ damaged: true }),
  buildNanrct, () => buildNanrct({ damaged: true }),
  buildGaorep, () => buildGaorep({ damaged: true }),
  buildGtgcan, () => buildGtgcan({ damaged: true }),
  buildGacsph, () => buildGacsph({ damaged: true }),
  buildGaweat, () => buildGaweat({ damaged: true }),
  buildNairon, () => buildNairon({ damaged: true }),
  buildNamisl, () => buildNamisl({ damaged: true }),
];
