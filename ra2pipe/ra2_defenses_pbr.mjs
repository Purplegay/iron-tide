// High-detail procedural hard-surface PBR 3D builders for Batch 2:
// Core Allied & Soviet RA2 Base Defenses (Intact + Geometric Damaged variants)
// rendered in Iron Tide's RA3 3D Stage:
//   Allied: ATESLA (Prism Tower), GAPILL (Pillbox), NASAM (Patriot Missile)
//   Soviet: TESLA (Tesla Coil), NALASR (Sentry Gun), NAFLAK (Flak Cannon)
//
// Coordinates: PbrMesh convention (+X = NE / turret forward 0 rad, +Y = NW, -Y = SE, +Z = Up).
// Export transforms (x, y, z) -> Godot (x, z, -y).
// All turret parts are built with their barrel/launcher pointing along +X around pivot (0, 0, pivotZ)
// so setting Godot local rotation.y = -b._turret_art.angle aligns 100% with Ra3World3DStage!

import {
  PbrMesh,
  add, sub, mul,
} from './pbr_mesh_core.mjs';
import {
  addFlangedPipe, addGearRing, addHydraulicCylinder, addLouverVent,
  addBlastCraterRubble,
} from './ra2_buildings_hd_kit.mjs';

// Local helper: transform a point by tilting around an axis through a pivot (for authentic tilted damaged towers!)
function tiltPoint(p, pivot, tiltRad, dirAng = 0.785) {
  const dx = p[0] - pivot[0];
  const dy = p[1] - pivot[1];
  const dz = p[2] - pivot[2];
  const ca = Math.cos(dirAng);
  const sa = Math.sin(dirAng);
  // Project horizontal offset onto tilt direction (u) and perpendicular (v)
  const u = dx * ca + dy * sa;
  const v = -dx * sa + dy * ca;
  const ct = Math.cos(tiltRad);
  const st = Math.sin(tiltRad);
  const u2 = u * ct + dz * st;
  const z2 = -u * st + dz * ct;
  return [
    pivot[0] + u2 * ca - v * sa,
    pivot[1] + u2 * sa + v * ca,
    pivot[2] + z2,
  ];
}

// Helper: add an angled solid box along direction +X with pitch elevation (used for angled missile pods & cannons)
function addPitchedBox(m, origin, pitchRad, x0, x1, y0, y1, z0, z1, mat, wear = 0.35) {
  const cp = Math.cos(pitchRad);
  const sp = Math.sin(pitchRad);
  const pt = (lx, ly, lz) => [
    origin[0] + lx * cp - lz * sp,
    origin[1] + ly,
    origin[2] + lx * sp + lz * cp,
  ];
  const v000 = pt(x0, y0, z0);
  const v100 = pt(x1, y0, z0);
  const v110 = pt(x1, y1, z0);
  const v010 = pt(x0, y1, z0);
  const v001 = pt(x0, y0, z1);
  const v101 = pt(x1, y0, z1);
  const v111 = pt(x1, y1, z1);
  const v011 = pt(x0, y1, z1);
  const w = (val) => [val, val, val, val];
  // Outward CCW faces
  m.quad(v001, v101, v111, v011, mat, null, w(wear)); // +Z top
  m.quad(v000, v010, v110, v100, mat, null, w(wear * 0.6)); // -Z bottom
  m.quad(v100, v110, v111, v101, mat, null, w(wear * 0.9)); // +X front
  m.quad(v010, v000, v001, v011, mat, null, w(wear * 0.7)); // -X back
  m.quad(v010, v011, v111, v110, mat, null, w(wear * 0.8)); // +Y left
  m.quad(v000, v100, v101, v001, mat, null, w(wear * 0.8)); // -Y right
}

function addPitchedCyl(m, origin, pitchRad, x0, x1, yOff, zOff, r0, r1, mat, segs = 14, wear = 0.22) {
  const cp = Math.cos(pitchRad);
  const sp = Math.sin(pitchRad);
  const p0 = [origin[0] + x0 * cp - zOff * sp, origin[1] + yOff, origin[2] + x0 * sp + zOff * cp];
  const p1 = [origin[0] + x1 * cp - zOff * sp, origin[1] + yOff, origin[2] + x1 * sp + zOff * cp];
  m.cylinder(p0, p1, r0, r1, mat, segs, true, true, wear);
}

// Helper: loft a closed 4-vertex bottom quad to a 4-vertex top quad (outward CCW)
function addPrism(m, b, t, mat, wear = 0.38) {
  const w = (val) => [val, val, val, val];
  m.quad(t[0], t[1], t[2], t[3], mat, null, w(wear));
  m.quad(b[3], b[2], b[1], b[0], mat, null, w(wear * 0.6));
  for (let i = 0; i < 4; i++) {
    const j = (i + 1) % 4;
    m.quad(b[i], b[j], t[j], t[i], mat, null, w(wear * 0.9));
  }
}

// ============================================================================
// 1. ATESLA — Allied Prism Tower (1x1)
//    Octagonal armored base with 4 house-color armor shields, 3 slender steel
//    pylons cradling a central dark energy conduit, amber charge lamps, and
//    animated rotating top optical prism head + pulsing focusing ring.
// ============================================================================
export function buildAtesla({ damaged = false } = {}) {
  const body = new PbrMesh();
  const prismCore = new PbrMesh();
  const chargeRing = new PbrMesh();

  // Multi-tiered octagonal armored plinth
  body.cylinder([0, 0, 0.0], [0, 0, 2.2], 18.2, 17.4, 'concrete_dark', 8, true, true, 0.35);
  body.cylinder([0, 0, 2.2], [0, 0, 5.2], 16.8, 15.0, 'allied_steel', 8, true, true, 0.42);
  body.cylinder([0, 0, 5.2], [0, 0, 10.8], 14.5, 11.4, 'allied_white', 8, true, true, 0.36);
  body.cylinder([0, 0, 10.8], [0, 0, 13.6], 11.0, 9.2, 'allied_trim', 16, true, true, 0.45);
  body.torus([0, 0, 13.4], 9.4, 0.72, 'allied_steel', 18, 8, { wear: 0.55 });

  // 4 iconic cardinal Allied blue/team armored buttresses around base (matching ATESLA.png)
  for (let k = 0; k < 4; k++) {
    const ang = k * (Math.PI / 2);
    const ca = Math.cos(ang), sa = Math.sin(ang);
    const brokenShield = damaged && k === 2; // SW shield blown open
    const rOut = 16.4;
    const bx = ca * 12.6, by = sa * 12.6;
    if (!brokenShield) {
      // Sloped outer team-colored armor block
      addPrism(body, [
        [ca * 9.8 - sa * 3.8, sa * 9.8 + ca * 3.8, 12.2],
        [ca * 9.8 + sa * 3.8, sa * 9.8 - ca * 3.8, 12.2],
        [ca * rOut + sa * 4.5, sa * rOut - ca * 4.5, 2.4],
        [ca * rOut - sa * 4.5, sa * rOut + ca * 4.5, 2.4],
      ], [
        [ca * 8.2 - sa * 3.4, sa * 8.2 + ca * 3.4, 12.4],
        [ca * 8.2 + sa * 3.4, sa * 8.2 - ca * 3.4, 12.4],
        [ca * 13.8 + sa * 4.1, sa * 13.8 - ca * 4.1, 2.4],
        [ca * 13.8 - sa * 4.1, sa * 13.8 + ca * 4.1, 2.4],
      ], 'team', 0.44);
      // Dark recessed armored tech window inset on each buttress
      body.chamferBeam(
        [ca * 13.4, sa * 13.4, 4.2],
        [ca * 11.4, sa * 11.4, 9.8],
        2.1, 1.6, 1.9, 1.5, 'allied_trim', 'allied_white', [ca, sa, 0.4], 0.45
      );
      body.chamferBeam(
        [ca * 13.9, sa * 13.9, 5.2],
        [ca * 12.6, sa * 12.6, 8.6],
        1.1, 0.7, 1.1, 0.7, damaged ? 'charred_metal' : 'glass_blue', 'allied_steel', [ca, sa, 0.4], 0.15
      );
    } else {
      // Blasted shield remnant + jagged shards
      body.chamferBox(bx - 3.0, bx + 3.0, by - 3.0, by + 3.0, 2.2, 6.2, 'charred_metal', { b: 0.4, wear: 0.75 });
      addBlastCraterRubble(body, ca * 11.5, sa * 11.5, 5.6, 5.2);
    }
    // Diagonal corner armored stabilizer rib between buttresses
    const dang = ang + Math.PI / 4;
    const dca = Math.cos(dang), dsa = Math.sin(dang);
    body.chamferBeam(
      [dca * 10.0, dsa * 10.0, 12.0],
      [dca * 16.0, dsa * 16.0, 2.2],
      1.35, 1.1, 1.85, 1.35, 'allied_white', 'allied_trim', [dca, dsa, 0.5], 0.45
    );
  }

  // Central dark energy conduit column (slightly bent when damaged)
  const colPivot = [0, 0, 14.0];
  const dmgTilt = damaged ? 0.22 : 0.0;
  const dmgDir = -0.35; // Tilts right-upward like original damaged SHP
  const tp = (p) => damaged ? tiltPoint(p, colPivot, dmgTilt, dmgDir) : p;

  body.cylinder(tp([0, 0, 13.2]), tp([0, 0, 55.5]), 3.5, 2.8, 'soviet_dark', 14, true, true, 0.35);
  for (const cz of [20.5, 31.0, 41.5, 50.5]) {
    const p0 = tp([0, 0, cz - 0.8]);
    const p1 = tp([0, 0, cz + 0.8]);
    body.cylinder(p0, p1, 4.3, 4.3, 'allied_steel', 14, true, true, 0.5);
  }
  // Base flange collar & power conduits entering central stem
  for (let k = 0; k < 3; k++) {
    const a = k * (Math.PI * 2 / 3) + Math.PI / 6;
    const ca = Math.cos(a), sa = Math.sin(a);
    addFlangedPipe(body, [
      [ca * 9.2, sa * 9.2, 13.0],
      [ca * 5.8, sa * 5.8, 16.5],
      [ca * 3.4, sa * 3.4, 19.0],
    ], 0.95, 'allied_white', 'allied_trim', 8);
  }

  // 3 slender chrome-steel support struts cradling the top emitter head (classic ATESLA silhouette!)
  const pylonAngles = [Math.PI / 6, Math.PI / 6 + Math.PI * 2 / 3, Math.PI / 6 + Math.PI * 4 / 3];
  for (let i = 0; i < 3; i++) {
    const a = pylonAngles[i];
    const ca = Math.cos(a), sa = Math.sin(a);
    const rBot = 7.4;
    const rTop = 6.2;
    if (damaged && i === 1) {
      // Snapped & bent pylon hanging halfway
      body.cylinder([ca * rBot, sa * rBot, 12.8], [ca * (rBot + 1.2), sa * (rBot + 1.2), 34.5], 1.15, 0.95, 'allied_white', 10, true, true, 0.45);
      body.cylinder([ca * (rBot + 1.2), sa * (rBot + 1.2), 34.0], [ca * (rBot + 5.8), sa * (rBot + 5.8), 25.0], 0.9, 0.65, 'charred_metal', 8, true, true, 0.72);
      continue;
    }
    const baseP = [ca * rBot, sa * rBot, 12.8];
    const topP = tp([ca * rTop, sa * rTop, 55.2]);
    // Lower hydraulic collar
    body.cylinder(baseP, [ca * rBot, sa * rBot, 19.5], 1.65, 1.35, 'allied_trim', 10, true, true, 0.45);
    // Main slender silver-white strut
    body.cylinder([ca * rBot, sa * rBot, 18.8], topP, 1.02, 0.88, 'silver', 10, true, true, 0.35);
    // Mid-height stiffening ring collar
    const midP = [
      baseP[0] * 0.5 + topP[0] * 0.5,
      baseP[1] * 0.5 + topP[1] * 0.5,
      baseP[2] * 0.5 + topP[2] * 0.5,
    ];
    body.cylinder(sub(midP, [0, 0, 1.2]), add(midP, [0, 0, 1.2]), 1.42, 1.42, 'allied_steel', 10, true, true, 0.5);
    // Top amber capacitor node lamp (signature orange dots around top ring in ATESLA.png!)
    const lampP = tp([ca * (rTop + 0.6), sa * (rTop + 0.6), 54.4]);
    body.sphere(lampP, 1.35, damaged ? 'ember_glow' : 'lamp_amber', 8, 6, 0.0);
  }

  // Top emitter deck ring
  const deckA = tp([0, 0, 53.8]);
  const deckB = tp([0, 0, 57.6]);
  body.cylinder(deckA, deckB, 7.6, 6.8, 'allied_steel', 16, true, true, 0.42);
  body.cylinder(tp([0, 0, 55.0]), tp([0, 0, 56.6]), 8.1, 8.1, 'team', 16, true, true, 0.45);

  // --- Animated Part 1: Top Rotating Optical Prism Core & Focusing Mirrors ---
  const corePivot = tp([0, 0, 62.5]);
  // Central glowing crystal prism column (hexagonal optical crystal)
  prismCore.cylinder(
    [corePivot[0], corePivot[1], corePivot[2] - 4.8],
    [corePivot[0], corePivot[1], corePivot[2] + 6.8],
    2.9, 2.2, damaged ? 'charred_metal' : 'lamp_cyan', 6, true, true, 0.0
  );
  // Reflective chrome-glass optical cap crown
  prismCore.cylinder(
    [corePivot[0], corePivot[1], corePivot[2] + 6.6],
    [corePivot[0], corePivot[1], corePivot[2] + 9.2],
    3.6, 1.4, 'tesla_orb', 6, true, true, 0.15
  );
  // 3 precision angled optical reflector mirror wings cradling the crystal
  for (let k = 0; k < 3; k++) {
    const a = k * (Math.PI * 2 / 3);
    const ca = Math.cos(a), sa = Math.sin(a);
    if (damaged && k === 2) continue; // Missing blown-off reflector blade
    // Outer metallic backing frame
    prismCore.chamferBeam(
      [corePivot[0] + ca * 5.6, corePivot[1] + sa * 5.6, corePivot[2] - 4.5],
      [corePivot[0] + ca * 7.4, corePivot[1] + sa * 7.4, corePivot[2] + 6.5],
      1.3, 2.3, 0.9, 2.6, 'allied_white', 'allied_trim', [ca, sa, 0.15], 0.42
    );
    // Inner blue optical mirror facet
    prismCore.chamferBeam(
      [corePivot[0] + ca * 4.5, corePivot[1] + sa * 4.5, corePivot[2] - 3.6],
      [corePivot[0] + ca * 6.0, corePivot[1] + sa * 6.0, corePivot[2] + 5.8],
      0.55, 1.9, 0.45, 2.1, 'glass_blue', 'tesla_orb', [ca, sa, 0.15], 0.12
    );
  }

  // --- Animated Part 2: Mid-Upper Pulsing Charge Ring ---
  const ringZ = 47.0;
  const ringC = tp([0, 0, ringZ]);
  chargeRing.torus(ringC, 7.6, 0.78, 'copper', 20, 8, { wear: 0.4 });
  chargeRing.torus([ringC[0], ringC[1], ringC[2] + 2.4], 7.1, 0.55, 'allied_white', 20, 8, { wear: 0.35 });
  for (let k = 0; k < 3; k++) {
    const a = k * (Math.PI * 2 / 3);
    chargeRing.sphere([ringC[0] + Math.cos(a) * 7.6, ringC[1] + Math.sin(a) * 7.6, ringC[2] + 1.2], 1.15, 'lamp_cyan', 8, 6, 0.0);
  }

  const headNeon = tp([0, 0, 64.5]);
  const fireA = tp([3.0, -3.5, 50.0]);

  return {
    id: damaged ? 'ATESLA_DAMAGED' : 'ATESLA',
    faction: 'allied',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.2,
    buildGlow: [0.35, 0.88, 1.0],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    muzzleLocal: [headNeon[0], headNeon[2], -headNeon[1]],
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'prism_core',
        mesh: prismCore,
        anim: {
          type: 'charge_spin',
          pivot: [corePivot[0], corePivot[2], -corePivot[1]],
          idle_speed: damaged ? 0.15 : 0.75,
          charge_speed: 7.5,
        },
      },
      {
        name: 'charge_ring',
        mesh: chargeRing,
        anim: {
          type: 'charge_pulse_y',
          pivot: [ringC[0], ringC[2], -ringC[1]],
          idle_amp: damaged ? 0.25 : 0.9,
          charge_lift: 4.5,
          speed: 2.6,
        },
      },
    ],
    neons: damaged ? [
      { pos: [headNeon[0], headNeon[2], -headNeon[1]], col: [0.45, 0.85, 1.0], rad: 7.5, powerDriven: true, chargeDriven: true },
      { pos: [-11.5, 6.8, 0.0], col: [1.0, 0.36, 0.08], rad: 7.0, powerDriven: false },
    ] : [
      { pos: [headNeon[0], headNeon[2], -headNeon[1]], col: [0.55, 0.92, 1.0], rad: 9.5, powerDriven: true, chargeDriven: true },
    ],
    fireSites: [
      { pos: [-11.0, 7.0, 1.0], scale: 0.72 },
      { pos: [fireA[0], fireA[2], -fireA[1]], scale: 0.65 },
    ],
  };
}

// ============================================================================
// 2. TESLA — Soviet Tesla Coil (1x1)
//    4 tall vertical house-color armored legs bracing an octagonal iron base,
//    3 stepped heavy copper/steel induction rings, towering chrome discharge orb,
//    and dual intersecting high-voltage arc rings.
//    Damaged variant tilts the entire upper coil & chrome sphere right-upward
//    faithfully matching the iconic original TESLA.png damaged sprite!
// ============================================================================
export function buildTesla({ damaged = false } = {}) {
  const body = new PbrMesh();
  const arcA = new PbrMesh();
  const arcB = new PbrMesh();

  // Heavy iron base pad
  body.cylinder([0, 0, 0.0], [0, 0, 2.8], 17.8, 16.6, 'concrete_dark', 8, true, true, 0.38);
  body.cylinder([0, 0, 2.8], [0, 0, 6.8], 15.0, 13.0, 'soviet_iron', 8, true, true, 0.42);
  body.cylinder([0, 0, 6.8], [0, 0, 14.5], 9.2, 7.6, 'soviet_dark', 12, true, true, 0.38);
  // Central ceramic insulator bulb at base of mast
  body.sphere([0, 0, 18.5], 7.4, 'soviet_dark', 14, 10, 0.35);
  body.torus([0, 0, 16.0], 7.8, 0.85, 'steel', 16, 8, { wear: 0.5 });

  // 4 iconic tall vertical team-colored armored buttress legs (matching TESLA.png!)
  for (let k = 0; k < 4; k++) {
    const ang = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(ang), sa = Math.sin(ang);
    const r = 13.0;
    const lx = ca * r, ly = sa * r;
    const blasted = damaged && k === 1;
    const legH = blasted ? 14.5 : 29.5;
    // Foot anchor plate
    body.chamferBox(lx - 3.6, lx + 3.6, ly - 3.6, ly + 3.6, 2.0, 5.4, 'soviet_iron', { b: 0.35, wear: 0.5 });
    // Tall angled-top team-colored pillar
    addPrism(body, [
      [lx - 2.9, ly - 2.9, 4.8],
      [lx + 2.9, ly - 2.9, 4.8],
      [lx + 2.9, ly + 2.9, 4.8],
      [lx - 2.9, ly + 2.9, 4.8],
    ], [
      [lx - 2.3 + ca * 0.4, ly - 2.3 + sa * 0.4, legH - (blasted ? 0 : 2.6)],
      [lx + 2.3 + ca * 0.4, ly - 2.3 + sa * 0.4, legH - (blasted ? 2.2 : 0.0)],
      [lx + 2.3 + ca * 0.4, ly + 2.3 + sa * 0.4, legH],
      [lx - 2.3 + ca * 0.4, ly + 2.3 + sa * 0.4, legH - 1.5],
    ], blasted ? 'charred_metal' : 'team', 0.42);
    // Steel reinforcement band around leg
    if (!blasted) {
      body.chamferBox(lx - 3.15, lx + 3.15, ly - 3.15, ly + 3.15, 13.5, 16.0, 'steel', { b: 0.25, wear: 0.55 });
    }
    // Arched high-voltage power conduit from leg into central insulator core
    addFlangedPipe(body, [
      [ca * 10.6, sa * 10.6, 8.2],
      [ca * 8.6, sa * 8.6, 13.8],
      [ca * 6.2, sa * 6.2, 16.8],
    ], 1.05, 'steel', 'soviet_iron', 8);
  }
  if (damaged) {
    addBlastCraterRubble(body, -9.2, 9.2, 5.2, 4.8);
  }

  // Upper coil assembly — tilts sharply toward NE (+X, +Y in PbrMesh -> right-up in view!) when damaged!
  const tiltPivot = [0, 0, 24.0];
  const dmgTilt = damaged ? 0.42 : 0.0; // ~24 deg classic Soviet Tesla Coil lean
  const dmgDir = 0.65;
  const tp = (p) => damaged ? tiltPoint(p, tiltPivot, dmgTilt, dmgDir) : p;

  // Central iron mast rising through the 3 induction coils up to the discharge sphere
  body.cylinder(tp([0, 0, 21.0]), tp([0, 0, 68.5]), 4.4, 2.3, 'soviet_dark', 14, true, true, 0.35);
  // 4 vertical steel insulator rods framing the coil tiers
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2);
    const ca = Math.cos(a), sa = Math.sin(a);
    if (damaged && k === 2) continue;
    body.cylinder(tp([ca * 7.8, sa * 7.8, 25.0]), tp([ca * 4.4, sa * 4.4, 59.0]), 0.68, 0.55, 'steel', 8, true, true, 0.4);
  }

  // 3 stepped heavy induction coils (outer chrome-steel ring + inner copper winding + glowing insulator beads)
  const tiers = [
    { z: 33.5, r: 10.2, tube: 1.45, mat: 'steel' },
    { z: 45.0, r: 8.6, tube: 1.32, mat: 'copper' },
    { z: 55.5, r: 7.0, tube: 1.18, mat: 'steel' },
  ];
  // Compute tilted up axis for toruses
  const tUp = sub(tp([0, 0, 30.0]), tp([0, 0, 29.0]));
  for (let ti = 0; ti < tiers.length; ti++) {
    const t = tiers[ti];
    const c = tp([0, 0, t.z]);
    const extraTilt = (damaged && ti === 1) ? [tUp[0] + 0.18, tUp[1] - 0.14, tUp[2]] : tUp;
    body.torus(c, t.r, t.tube, t.mat, 22, 10, { axis: extraTilt, wear: 0.48 });
    body.torus(tp([0, 0, t.z - 1.9]), t.r * 0.86, t.tube * 0.62, 'copper', 18, 8, { axis: extraTilt, wear: 0.35 });
    // 4 radial strut spokes connecting coil to central mast
    for (let k = 0; k < 4; k++) {
      const a = k * (Math.PI / 2);
      body.cylinder(c, tp([Math.cos(a) * t.r, Math.sin(a) * t.r, t.z]), 0.52, 0.45, 'soviet_iron', 6, true, true, 0.3);
    }
  }

  // Top insulator neck collar & iconic giant chrome discharge sphere!
  body.cylinder(tp([0, 0, 61.5]), tp([0, 0, 68.0]), 4.4, 3.0, 'soviet_iron', 14, true, true, 0.45);
  const orbCenter = tp([0, 0, 74.5]);
  body.sphere(orbCenter, 8.2, 'tesla_orb', 22, 14, 0.12);
  // Equatorial weld seam & crown cap on discharge sphere
  body.torus(orbCenter, 8.32, 0.36, 'silver', 22, 6, { axis: tUp, wear: 0.35 });
  body.cylinder(tp([0, 0, 81.8]), tp([0, 0, 84.5]), 2.6, 0.9, 'silver', 12, true, true, 0.35);
  if (damaged) {
    // Scorched plasma gouge on the tilted sphere
    body.sphere(tp([4.2, -3.5, 76.0]), 3.1, 'charred_metal', 10, 8, 0.72);
    body.sphere(tp([4.5, -3.2, 76.2]), 1.6, 'ember_glow', 8, 6, 0.0);
  }

  // --- Animated Parts: Dual Intersecting High-Voltage Arc Rings orbiting the discharge sphere ---
  arcA.torus(orbCenter, 10.6, 0.42, 'lamp_cyan', 24, 6, { axis: [0.35, 0.18, 0.92], wear: 0.0 });
  arcB.torus(orbCenter, 9.6, 0.38, 'lamp_cyan', 24, 6, { axis: [-0.38, 0.32, 0.87], wear: 0.0 });

  const midFire = tp([2.0, -2.0, 44.0]);

  return {
    id: damaged ? 'TESLA_DAMAGED' : 'TESLA',
    faction: 'soviet',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.8,
    buildGlow: [0.42, 0.78, 1.0],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    muzzleLocal: [orbCenter[0], orbCenter[2], -orbCenter[1]],
    teslaArcs: true,
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'arc_ring_a',
        mesh: arcA,
        anim: {
          type: 'charge_spin',
          pivot: [orbCenter[0], orbCenter[2], -orbCenter[1]],
          idle_speed: damaged ? 0.6 : 1.8,
          charge_speed: 11.5,
        },
      },
      {
        name: 'arc_ring_b',
        mesh: arcB,
        anim: {
          type: 'charge_spin',
          pivot: [orbCenter[0], orbCenter[2], -orbCenter[1]],
          idle_speed: damaged ? -0.5 : -2.2,
          charge_speed: -13.0,
        },
      },
    ],
    neons: [
      {
        pos: [orbCenter[0], orbCenter[2], -orbCenter[1]],
        col: [0.48, 0.86, 1.0],
        rad: damaged ? 8.5 : 11.5,
        powerDriven: true,
        chargeDriven: true,
      },
    ],
    fireSites: [
      { pos: [-9.0, 10.5, -8.5], scale: 0.72 },
      { pos: [midFire[0], midFire[2], -midFire[1]], scale: 0.68 },
    ],
  };
}

// ============================================================================
// 3. GAPILL — Allied Pillbox (1x1)
//    Low-profile heavy reinforced circular concrete & steel bunker with
//    perimeter sandbag/blast apron, deep 360-deg firing slit, domed white
//    armor cap, house-color circular top hatch, and animated internal
//    360-deg tracking twin heavy machine gun with recoil & muzzle flash!
// ============================================================================
export function buildGapill({ damaged = false } = {}) {
  const body = new PbrMesh();
  const gun = new PbrMesh();

  // Outer perimeter concrete & sandbag blast berm (8 radial armored ribs matching GAPILL.png)
  body.cylinder([0, 0, 0.0], [0, 0, 3.2], 18.4, 17.2, 'concrete_dark', 16, true, true, 0.42);
  body.cylinder([0, 0, 3.2], [0, 0, 7.6], 16.4, 14.0, 'concrete', 16, true, true, 0.36);

  for (let k = 0; k < 8; k++) {
    const a = k * (Math.PI / 4);
    const ca = Math.cos(a), sa = Math.sin(a);
    const blown = damaged && (k === 3 || k === 4);
    if (blown) {
      // Scattered shattered concrete slabs
      body.chamferBox(ca * 15.5 - 2.6, ca * 15.5 + 2.6, sa * 15.5 - 2.6, sa * 15.5 + 2.6, 0.6, 3.6, 'concrete_dark', { b: 0.4, wear: 0.7 });
      continue;
    }
    // Sloped concrete buttress rib + sandbag bolster
    body.chamferBeam(
      [ca * 12.2, sa * 12.2, 8.0],
      [ca * 17.8, sa * 17.8, 2.0],
      1.6, 2.2, 2.2, 2.4, 'concrete_light', 'concrete_dark', [ca, sa, 0.6], 0.45
    );
    // Bolted steel tie-down bracket
    body.chamferBox(ca * 14.2 - 1.1, ca * 14.2 + 1.1, sa * 14.2 - 1.1, sa * 14.2 + 1.1, 5.2, 7.4, 'allied_steel', { b: 0.18, wear: 0.55 });
  }

  // Deep shadowed 360-deg interior gun casemate core (dark steel recess)
  body.cylinder([0, 0, 7.4], [0, 0, 14.2], 10.6, 10.6, 'soviet_dark', 16, true, true, 0.3);
  // 4 slim armor pillars supporting the overhanging roof cap across the firing slit
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(a), sa = Math.sin(a);
    if (damaged && k === 2) continue;
    body.cylinder([ca * 12.2, sa * 12.2, 7.2], [ca * 12.2, sa * 12.2, 14.6], 1.45, 1.35, 'allied_trim', 8, true, true, 0.5);
  }

  // Heavy domed Allied white-steel bunker roof cap + signature circular team-color top hatch!
  const roofPivot = [0, 0, 14.5];
  const tp = (p) => damaged ? tiltPoint(p, roofPivot, 0.14, 2.4) : p;
  body.cylinder(tp([0, 0, 13.8]), tp([0, 0, 17.6]), 14.4, 12.2, 'allied_white', 20, true, true, 0.42);
  body.cylinder(tp([0, 0, 17.6]), tp([0, 0, 19.6]), 12.2, 9.6, 'allied_white', 20, true, true, 0.36);
  // Circular team-color hatch lid right on top (exact GAPILL.png focal point)
  body.cylinder(tp([0, 0, 19.4]), tp([0, 0, 21.0]), 7.6, 7.1, 'team_bright', 18, true, true, 0.38);
  body.torus(tp([0, 0, 20.1]), 7.45, 0.55, 'allied_trim', 18, 8, { wear: 0.55 });
  // Small armor periscope / vent hood on rear rim of hatch
  body.chamferBox(3.5, 6.2, 3.2, 5.8, 18.8, 21.6, 'allied_steel', { b: 0.25, wear: 0.5 });

  if (damaged) {
    // Blasted breach in front-left roof lip + glowing rubble crater
    addBlastCraterRubble(body, -10.5, -5.0, 5.8, 5.5);
    body.chamferBox(-13.5, -7.2, -7.5, -1.5, 11.5, 16.2, 'charred_metal', { b: 0.4, wear: 0.78 });
  }

  // --- Animated Part: Internal 360-deg Tracking Twin Heavy Machine Gun (points along +X) ---
  const gunZ = 11.0;
  // Rotating central drum mount inside the firing slit
  gun.cylinder([0, 0, gunZ - 2.6], [0, 0, gunZ + 2.4], 4.8, 4.5, 'allied_trim', 12, true, true, 0.45);
  // Twin gun receivers & ammo feed box
  gun.chamferBox(1.5, 10.5, -3.4, 3.4, gunZ - 1.8, gunZ + 1.8, 'soviet_dark', { b: 0.25, wear: 0.52 });
  // Twin protruding perforated heavy MG barrels reaching out of the firing slit
  for (const sy of [-1.6, 1.6]) {
    gun.cylinder([9.5, sy, gunZ], [18.8, sy, gunZ], 0.92, 0.78, 'gunmetal', 10, true, true, 0.45);
    // Perforated cooling jacket collar
    gun.cylinder([10.4, sy, gunZ], [15.4, sy, gunZ], 1.26, 1.22, 'allied_steel', 10, true, true, 0.55);
    // Flash hider cone
    gun.cylinder([18.4, sy, gunZ], [20.0, sy, gunZ], 0.76, 1.12, 'steel', 10, true, true, 0.5);
  }

  return {
    id: damaged ? 'GAPILL_DAMAGED' : 'GAPILL',
    faction: 'allied',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.0,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    muzzleLocal: [19.5, gunZ, 0.0],
    muzzlePart: 'turret_gun',
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'turret_gun',
        mesh: gun,
        anim: {
          type: 'turret_track',
          pivot: [0, gunZ, 0],
          recoil_dist: 2.2,
          recoil_pitch: 0.0,
          track_target: true,
        },
      },
    ],
    neons: [
      { pos: [19.5, gunZ, 0.0], col: [1.0, 0.78, 0.26], rad: 6.5, powerDriven: false, muzzleDriven: true, attachPart: 'turret_gun' },
    ],
    fireSites: [
      { pos: [-9.5, 11.0, 4.5], scale: 0.70 },
      { pos: [4.5, 18.5, -3.5], scale: 0.58 },
    ],
  };
}

// ============================================================================
// 4. NASAM — Allied Patriot Missile Site (1x1)
//    Circular white armored dome base with bold house-color perimeter ring
//    (NASAM.png) topped by a 360-deg tracking twin 2x2 (8-tube) angled Patriot
//    SAM launcher box with central radar unit & recoil kick (NASAM_turret.png)!
// ============================================================================
export function buildNasam({ damaged = false } = {}) {
  const body = new PbrMesh();
  const turret = new PbrMesh();

  // Circular stepped foundation + signature wide Allied team-color ring + white armored dome
  body.cylinder([0, 0, 0.0], [0, 0, 2.8], 18.2, 17.4, 'concrete_dark', 22, true, true, 0.36);
  body.cylinder([0, 0, 2.8], [0, 0, 6.2], 16.8, 15.2, 'team_bright', 22, true, true, 0.38);
  body.torus([0, 0, 6.0], 15.3, 0.65, 'allied_trim', 22, 8, { wear: 0.52 });
  // White armored dome collar
  body.cylinder([0, 0, 6.2], [0, 0, 11.4], 14.0, 11.2, 'allied_white', 22, true, true, 0.34);
  body.cylinder([0, 0, 11.4], [0, 0, 14.2], 11.2, 8.6, 'allied_white', 20, true, true, 0.30);
  // Exposed steel slewing gear ring on top of dome
  addGearRing(body, 0, 0, 14.0, 7.6, 2.0, 14, 'allied_steel', 'allied_trim');
  // 4 base maintenance access hatches around perimeter
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBox(ca * 15.6 - 2.1, ca * 15.6 + 2.1, sa * 15.6 - 2.1, sa * 15.6 + 2.1, 1.5, 5.8, 'allied_steel', { b: 0.28, wear: 0.52 });
  }

  if (damaged) {
    addBlastCraterRubble(body, -10.0, -7.0, 5.8, 5.2);
    body.chamferBox(-13.2, -5.5, -10.5, -2.8, 5.0, 12.2, 'charred_metal', { b: 0.45, wear: 0.78 });
  }

  // --- Animated Part: 360-deg Tracking Patriot Twin-Quad (8-Tube) Missile Launcher (+X forward) ---
  const turZ = 16.0;
  const pitch = 0.54; // ~31 deg authentic Patriot launch elevation
  const podOrigin = [0, 0, turZ + 8.5];

  // Heavy slewing turntable + twin elevation trunnion stanchions
  turret.cylinder([0, 0, turZ - 1.5], [0, 0, turZ + 2.5], 7.4, 6.8, 'allied_trim', 16, true, true, 0.45);
  for (const sy of [-3.6, 3.6]) {
    turret.chamferBox(-3.2, 3.2, sy - 1.5, sy + 1.5, turZ + 1.8, turZ + 11.2, 'allied_steel', { b: 0.3, wear: 0.48 });
  }
  // Elevation hydraulic actuator pistons supporting the missile pods
  addHydraulicCylinder(turret, [3.4, -4.6, turZ + 2.0], [6.2, -4.6, turZ + 9.2], 0.9, 'allied_trim', 'silver');
  addHydraulicCylinder(turret, [3.4, 4.6, turZ + 2.0], [6.2, 4.6, turZ + 9.2], 0.9, 'allied_trim', 'silver');

  // Left & Right 2x2 Patriot launcher boxes (exact silhouette of NASAM_turret.png!)
  for (const side of [-1, 1]) {
    const cy = side * 7.8;
    const isBlastedPod = damaged && side === 1;
    const podPitch = isBlastedPod ? (pitch - 0.24) : pitch;
    const boxMat = isBlastedPod ? 'charred_metal' : 'allied_white';

    // Main outer missile canister housing
    addPitchedBox(turret, podOrigin, podPitch, -11.5, 11.5, cy - 5.2, cy + 5.2, -4.8, 4.8, boxMat, 0.38);
    // Signature bold team-color armor strap wrapping around the waist of both pods
    addPitchedBox(turret, podOrigin, podPitch, -2.6, 2.8, cy - 5.55, cy + 5.55, -5.15, 5.15, isBlastedPod ? 'team_dark' : 'team_bright', 0.42);
    // Front & rear heavy reinforcement end-collars
    addPitchedBox(turret, podOrigin, podPitch, 9.6, 11.9, cy - 5.45, cy + 5.45, -5.05, 5.05, 'allied_trim', 0.55);
    addPitchedBox(turret, podOrigin, podPitch, -11.9, -9.8, cy - 5.45, cy + 5.45, -5.05, 5.05, 'allied_steel', 0.50);

    // 4 individual circular/beveled missile launch tubes (2x2 matrix) on front + exhaust nozzles on rear
    for (const dy of [-2.35, 2.35]) {
      for (const dz of [-2.15, 2.15]) {
        // Protruding metallic tube lip
        addPitchedCyl(turret, podOrigin, podPitch, 11.2, 13.0, cy + dy, dz, 1.85, 1.78, 'allied_steel', 12, 0.48);
        // Dark recessed launch tube throat + missile warhead nose cone peeking inside!
        addPitchedCyl(turret, podOrigin, podPitch, 12.6, 13.15, cy + dy, dz, 1.38, 1.32, 'soviet_dark', 10, 0.15);
        if (!isBlastedPod || dz < 0) {
          addPitchedCyl(turret, podOrigin, podPitch, 11.6, 13.5, cy + dy, dz, 0.72, 0.18, 'allied_white', 8, 0.2);
        }
        // Rear exhaust blast port
        addPitchedCyl(turret, podOrigin, podPitch, -12.6, -11.4, cy + dy, dz, 1.42, 1.55, 'soviet_dark', 10, 0.4);
      }
    }
  }

  // Central top phased-array fire-control radar box between the two missile pods
  addPitchedBox(turret, podOrigin, pitch * 0.4, -4.8, 4.6, -2.5, 2.5, 2.2, 8.2, 'allied_steel', 0.44);
  addPitchedBox(turret, podOrigin, pitch * 0.4, 4.2, 5.1, -1.9, 1.9, 3.2, 7.2, damaged ? 'charred_metal' : 'team', 0.35);
  // Small amber tracking beacon on radar top
  turret.sphere([0.0, 0.0, turZ + 17.6], 1.05, 'lamp_amber', 8, 6, 0.0);

  return {
    id: damaged ? 'NASAM_DAMAGED' : 'NASAM',
    faction: 'allied',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.8,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    muzzleLocal: [12.5, turZ + 15.2, 0.0],
    muzzlePart: 'turret_sam',
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'turret_sam',
        mesh: turret,
        anim: {
          type: 'turret_track',
          pivot: [0, turZ, 0],
          recoil_dist: 2.8,
          recoil_pitch: pitch,
        },
      },
    ],
    neons: [
      { pos: [12.5, turZ + 15.2, 0.0], col: [1.0, 0.68, 0.22], rad: 7.5, powerDriven: false, muzzleDriven: true, attachPart: 'turret_sam' },
    ],
    fireSites: [
      { pos: [-9.5, 9.5, 6.5], scale: 0.72 },
      { pos: [2.0, 26.0, -7.5], scale: 0.65 },
    ],
  };
}

// ============================================================================
// 5. NALASR — Soviet Sentry Gun (1x1)
//    Octagonal dark-iron armored deck ringed by 6 iconic yellow-capped anchor
//    cones (NALASR.png) + 360-deg tracking twin heavy autocannon turret with
//    sloped house-color twin ammo cowls & ribbed barrels (NALASR_turret.png)!
// ============================================================================
export function buildNalasr({ damaged = false } = {}) {
  const body = new PbrMesh();
  const turret = new PbrMesh();

  // Heavy octagonal dark-iron armored base deck
  body.cylinder([0, 0, 0.0], [0, 0, 2.6], 18.0, 17.2, 'soviet_dark', 8, true, true, 0.42);
  body.cylinder([0, 0, 2.6], [0, 0, 6.4], 16.5, 14.6, 'soviet_iron', 8, true, true, 0.45);
  // Central recessed dark steel turret well + gear teeth
  body.cylinder([0, 0, 6.2], [0, 0, 9.4], 11.2, 10.6, 'soviet_dark', 16, true, true, 0.35);
  addGearRing(body, 0, 0, 9.2, 9.5, 1.8, 16, 'steel', 'soviet_iron');

  // 6 iconic perimeter yellow-tipped anchor bollards + armored foot lugs (exact NALASR.png detail!)
  for (let k = 0; k < 6; k++) {
    const a = k * (Math.PI / 3) + Math.PI / 6;
    const ca = Math.cos(a), sa = Math.sin(a);
    const broken = damaged && (k === 1 || k === 2);
    // Protruding octagonal foot lug
    body.chamferBeam(
      [ca * 12.2, sa * 12.2, 4.5],
      [ca * 18.4, sa * 18.4, 1.8],
      2.2, 2.6, 2.5, 2.2, 'soviet_iron', 'soviet_dark', [ca, sa, 0.5], 0.48
    );
    if (!broken) {
      // Conical hazard-yellow / brass anchor bolt cap
      body.cylinder([ca * 14.5, sa * 14.5, 5.2], [ca * 14.5, sa * 14.5, 10.6], 2.2, 1.15, 'hazard_yellow', 10, true, true, 0.42);
      body.cylinder([ca * 14.5, sa * 14.5, 10.4], [ca * 14.5, sa * 14.5, 11.6], 1.15, 0.55, 'steel', 8, true, true, 0.55);
    } else {
      body.cylinder([ca * 14.5, sa * 14.5, 5.0], [ca * 15.2, sa * 15.2, 7.6], 2.0, 1.5, 'charred_metal', 8, true, true, 0.72);
    }
  }

  if (damaged) {
    addBlastCraterRubble(body, -7.5, 9.5, 5.4, 5.2);
  }

  // --- Animated Part: 360-deg Tracking Soviet Twin Heavy Autocannon Turret (+X forward) ---
  const turZ = 10.8;
  // Rotating armored drum pedestal
  turret.cylinder([0, 0, turZ - 1.2], [0, 0, turZ + 5.2], 8.2, 7.6, 'soviet_dark', 16, true, true, 0.45);
  turret.torus([0, 0, turZ + 4.8], 7.7, 0.55, 'soviet_iron', 16, 8, { wear: 0.5 });

  // Twin sloped Soviet team-colored rear ammo cowls (left & right, exact match to NALASR_turret.png!)
  for (const sy of [-4.6, 4.6]) {
    const brokenCowl = damaged && sy > 0;
    const cowlMat = brokenCowl ? 'charred_metal' : 'team';
    // Rear main armored housing block
    addPrism(turret, [
      [-11.8, sy - 3.6, turZ + 3.2],
      [3.8, sy - 3.6, turZ + 3.2],
      [3.8, sy + 3.6, turZ + 3.2],
      [-11.8, sy + 3.6, turZ + 3.2],
    ], [
      [-10.4, sy - 3.0, turZ + 11.2],
      [2.6, sy - 3.0, turZ + 12.6],
      [2.6, sy + 3.0, turZ + 12.6],
      [-10.4, sy + 3.0, turZ + 11.2],
    ], cowlMat, 0.42);
    // Steel ammo belt rib along top
    turret.chamferBox(-9.5, 1.5, sy - 1.2, sy + 1.2, turZ + 11.4, turZ + 13.1, 'soviet_iron', { b: 0.22, wear: 0.55 });
  }
  // Central armored optical targeting bridge between the two cowls
  turret.chamferBox(-6.5, 4.5, -1.6, 1.6, turZ + 4.0, turZ + 10.8, 'soviet_iron', { b: 0.25, wear: 0.48 });
  turret.chamferBox(3.8, 5.2, -1.1, 1.1, turZ + 7.2, turZ + 9.8, damaged ? 'charred_metal' : 'lamp_amber', { b: 0.12, wear: 0.1 });

  // Twin long heavy autocannon barrels with cooling sleeves & ribbed rings
  for (const sy of [-3.6, 3.6]) {
    const bentBarrel = damaged && sy > 0;
    // Heavy breech block
    turret.chamferBox(2.2, 8.2, sy - 2.3, sy + 2.3, turZ + 5.0, turZ + 10.6, 'soviet_dark', { b: 0.3, wear: 0.5 });
    if (!bentBarrel) {
      // Main chrome-steel barrel jacket + inner bore tube
      turret.cylinder([7.8, sy, turZ + 7.8], [22.8, sy, turZ + 7.8], 2.05, 1.72, 'concrete_light', 14, true, true, 0.44);
      turret.cylinder([22.2, sy, turZ + 7.8], [26.5, sy, turZ + 7.8], 1.42, 1.32, 'gunmetal', 12, true, true, 0.5);
      // 3 signature cooling ring collars along each barrel
      for (const rx of [11.2, 16.0, 20.6]) {
        turret.cylinder([rx - 0.75, sy, turZ + 7.8], [rx + 0.75, sy, turZ + 7.8], 2.38, 2.38, 'soviet_dark', 14, true, true, 0.55);
      }
      // Flared muzzle brake
      turret.cylinder([25.8, sy, turZ + 7.8], [27.8, sy, turZ + 7.8], 1.35, 1.92, 'steel', 12, true, true, 0.55);
    } else {
      // Damaged bent & drooping barrel
      turret.cylinder([7.8, sy, turZ + 7.8], [16.5, sy + 0.5, turZ + 7.0], 2.0, 1.78, 'charred_metal', 12, true, true, 0.68);
      turret.cylinder([16.2, sy + 0.5, turZ + 7.0], [23.8, sy + 2.2, turZ + 2.4], 1.65, 1.35, 'charred_metal', 10, true, true, 0.75);
    }
  }

  return {
    id: damaged ? 'NALASR_DAMAGED' : 'NALASR',
    faction: 'soviet',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.6,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    muzzleLocal: [28.0, turZ + 7.8, 0.0],
    muzzlePart: 'turret_sentry',
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'turret_sentry',
        mesh: turret,
        anim: {
          type: 'turret_track',
          pivot: [0, turZ, 0],
          recoil_dist: 3.0,
          recoil_pitch: 0.0,
        },
      },
    ],
    neons: [
      { pos: [28.0, turZ + 7.8, 0.0], col: [1.0, 0.76, 0.25], rad: 7.8, powerDriven: false, muzzleDriven: true, attachPart: 'turret_sentry' },
    ],
    fireSites: [
      { pos: [-7.0, 8.2, -9.0], scale: 0.70 },
      { pos: [4.5, 20.5, -4.5], scale: 0.62 },
    ],
  };
}

// ============================================================================
// 6. NAFLAK — Soviet Flak Cannon (1x1)
//    Iconic X-shaped 4-legged heavy field cruciform outrigger carriage with
//    team-colored leg armor plates & yellow shock dampers (NAFLAK.png) +
//    360-deg tracking high-elevation flak cannon with U-shaped team shield,
//    recoil recuperator drum, and flared AA barrel (NAFLAK_turret.png)!
// ============================================================================
export function buildNaflak({ damaged = false } = {}) {
  const body = new PbrMesh();
  const turret = new PbrMesh();

  // Central circular cruciform hub & slewing ring
  body.cylinder([0, 0, 0.0], [0, 0, 4.6], 10.2, 9.4, 'soviet_dark', 16, true, true, 0.42);
  body.cylinder([0, 0, 4.6], [0, 0, 9.8], 8.6, 8.2, 'soviet_iron', 16, true, true, 0.48);
  addGearRing(body, 0, 0, 9.6, 7.6, 1.8, 14, 'steel', 'soviet_dark');

  // 4 iconic X-shaped outrigger legs with team-colored mid-plates & heavy ground spades (NAFLAK.png!)
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(a), sa = Math.sin(a);
    const brokenLeg = damaged && k === 2;
    const rTip = brokenLeg ? 13.8 : 20.2;
    // Main heavy I-beam outrigger leg sloping outward to ground
    body.chamferBeam(
      [ca * 6.8, sa * 6.8, 5.4],
      [ca * rTip, sa * rTip, 1.8],
      2.3, 2.2, 2.0, 1.8, brokenLeg ? 'charred_metal' : 'soviet_iron', 'soviet_dark', [ca, sa, 0.7], 0.48
    );
    // Bold team-colored armor sleeve on mid-leg
    if (!brokenLeg) {
      body.chamferBeam(
        [ca * 10.2, sa * 10.2, 5.4],
        [ca * 15.6, sa * 15.6, 3.6],
        2.6, 1.4, 2.5, 1.3, 'team', 'soviet_dark', [ca, sa, 0.7], 0.42
      );
      // Ground stabilizer spade pad + anchor spike at tip of each leg
      body.cylinder([ca * rTip, sa * rTip, 0.0], [ca * rTip, sa * rTip, 3.2], 3.4, 2.8, 'soviet_dark', 10, true, true, 0.5);
      body.cylinder([ca * rTip, sa * rTip, 3.2], [ca * rTip, sa * rTip, 5.6], 1.6, 1.1, 'steel', 8, true, true, 0.55);
    } else {
      addBlastCraterRubble(body, ca * 13.5, sa * 13.5, 4.8, 4.4);
    }
    // Yellow shock absorber pad around central ring hub
    const ha = a + Math.PI / 4;
    body.chamferBox(
      Math.cos(ha) * 8.4 - 1.8, Math.cos(ha) * 8.4 + 1.8,
      Math.sin(ha) * 8.4 - 1.8, Math.sin(ha) * 8.4 + 1.8,
      4.5, 8.6, 'hazard_yellow', { b: 0.25, wear: 0.45 }
    );
  }

  // --- Animated Part: 360-deg Tracking High-Elevation Flak Cannon (+X forward, ~48 deg pitch) ---
  const turZ = 11.4;
  const pitch = damaged ? 0.56 : 0.84; // ~48 deg classic AA pitch (droops when damaged)
  const gunOrigin = [0, 0, turZ + 8.0];

  // Turret swivel carriage base + U-shaped team-colored cheek shields (exact match to NAFLAK_turret.png!)
  turret.cylinder([0, 0, turZ - 1.2], [0, 0, turZ + 3.0], 7.8, 7.2, 'soviet_dark', 16, true, true, 0.45);
  // Rear curved team-colored base apron
  turret.chamferBox(-9.5, 6.2, -7.8, 7.8, turZ + 1.2, turZ + 4.4, damaged ? 'team_dark' : 'team', { b: 0.35, wear: 0.48 });
  // Twin tall side trunnion cheek plates in team color
  for (const sy of [-6.8, 6.8]) {
    const torn = damaged && sy < 0;
    turret.chamferBox(-7.8, 5.6, sy - 1.35, sy + 1.35, turZ + 3.2, turZ + (torn ? 9.5 : 14.8), torn ? 'charred_metal' : 'team', { b: 0.3, wear: 0.45 });
    // Gunner handwheel & elevation gear housing on exterior
    turret.cylinder([-1.5, sy + (sy > 0 ? 1.5 : -1.5), turZ + 8.2], [-1.5, sy + (sy > 0 ? 2.6 : -2.6), turZ + 8.2], 2.2, 2.2, 'soviet_iron', 12, true, true, 0.5);
  }

  // Heavy cylindrical flak breech, twin side ammo drums & recoil recuperator cradle
  addPitchedBox(turret, gunOrigin, pitch, -10.5, 5.5, -4.6, 4.6, -4.2, 4.5, 'soviet_iron', 0.45);
  // Twin dark rotary flak ammo drums flanking the breech + red warning lamps
  for (const sy of [-4.8, 4.8]) {
    turret.cylinder([-3.0, sy, turZ + 7.2], [2.8, sy, turZ + 7.2], 3.8, 3.8, 'soviet_dark', 14, true, true, 0.42);
    turret.sphere([-3.4, sy * 1.15, turZ + 9.2], 0.85, 'lamp_red', 8, 6, 0.0);
  }
  // Hydraulic recoil cylinders above & below the main flak barrel
  addPitchedCyl(turret, gunOrigin, pitch, -6.0, 12.5, 0.0, -3.4, 1.35, 1.28, 'steel', 10, 0.48);
  addPitchedCyl(turret, gunOrigin, pitch, -4.5, 11.0, -2.4, 1.8, 0.95, 0.88, 'soviet_dark', 10, 0.42);
  addPitchedCyl(turret, gunOrigin, pitch, -4.5, 11.0, 2.4, 1.8, 0.95, 0.88, 'soviet_dark', 10, 0.42);

  // Iconic long thick silver-white AA flak barrel + team-colored jacket collar + flared muzzle funnel!
  addPitchedCyl(turret, gunOrigin, pitch, 4.5, 15.5, 0.0, 0.5, 3.1, 2.6, 'allied_white', 16, 0.40);
  addPitchedCyl(turret, gunOrigin, pitch, 11.5, 16.8, 0.0, 0.5, 3.35, 3.25, damaged ? 'charred_metal' : 'team_bright', 16, 0.46);
  addPitchedCyl(turret, gunOrigin, pitch, 16.4, 32.8, 0.0, 0.5, 2.25, 1.75, 'concrete_light', 16, 0.44);
  // Flared conical AA flash suppressor / muzzle brake
  addPitchedCyl(turret, gunOrigin, pitch, 32.0, 35.8, 0.0, 0.5, 1.75, 2.75, 'gunmetal', 14, 0.52);
  addPitchedCyl(turret, gunOrigin, pitch, 35.4, 36.0, 0.0, 0.5, 1.45, 1.45, 'soviet_dark', 12, 0.1);

  // Compute muzzle glow position along pitched barrel tip
  const mzDist = 36.2;
  const mzX = gunOrigin[0] + mzDist * Math.cos(pitch);
  const mzZ = gunOrigin[2] + mzDist * Math.sin(pitch);

  return {
    id: damaged ? 'NAFLAK_DAMAGED' : 'NAFLAK',
    faction: 'soviet',
    footprint: [1, 1],
    baseSpan: [36.0, 36.0],
    buildBaseY: 2.6,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    muzzleLocal: [mzX, mzZ, 0.0],
    muzzlePart: 'turret_flak',
    parts: [
      { name: 'body', mesh: body, anim: null },
      {
        name: 'turret_flak',
        mesh: turret,
        anim: {
          type: 'turret_track',
          pivot: [0, turZ, 0],
          recoil_dist: 3.6,
          recoil_pitch: pitch,
        },
      },
    ],
    neons: [
      { pos: [mzX, mzZ, 0.0], col: [1.0, 0.62, 0.18], rad: 9.2, powerDriven: false, muzzleDriven: true, attachPart: 'turret_flak' },
    ],
    fireSites: [
      { pos: [-9.5, 5.2, 9.5], scale: 0.72 },
      { pos: [-1.0, 19.5, 4.5], scale: 0.65 },
    ],
  };
}

export const RA2_DEFENSE_BUILDERS = [
  buildAtesla,
  () => buildAtesla({ damaged: true }),
  buildTesla,
  () => buildTesla({ damaged: true }),
  buildGapill,
  () => buildGapill({ damaged: true }),
  buildNasam,
  () => buildNasam({ damaged: true }),
  buildNalasr,
  () => buildNalasr({ damaged: true }),
  buildNaflak,
  () => buildNaflak({ damaged: true }),
];
