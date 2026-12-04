// High-detail procedural hard-surface PBR 3D builders for core RA2 structures
// rendered in Iron Tide's RA3 3D Stage (Allied & Soviet Construction Yard, Power Plant, Barracks).
// Coordinates: PbrMesh convention (+X = NE, -X = SW, +Y = NW, -Y = SE, +Z = Up, ground Z = 0).
// In RA3 default camera (+Z looking toward -Z with rotation.y = +45°):
//   -X,-Y points toward the viewer (South corner)
//   -X face is SW (front-left), -Y face is SE (front-right)
//   +X face is NE (back-right), +Y face is NW (back-left)

import {
  PbrMesh, PBR_MATERIALS,
  add, sub, mul, cross, unit,
} from './pbr_mesh_core.mjs';
import {
  addDetailedPad, addFlangedPipe, addValveWheel, addHandrailRun,
  addCircularCatwalk, addCagedLadder, addLouverVent, addControlCabinet,
  addGearRing, addHydraulicCylinder, addCoolingDrumWithFan, addCorrugatedArchHall,
  addBlastCraterRubble,
} from './ra2_buildings_hd_kit.mjs';

export const BLD_MATS = {
  ...PBR_MATERIALS,
  // Architectural concrete & masonry (weathered warm-gray slab)
  concrete: {
    base: [138, 134, 122], edge: [184, 178, 166],
    metalness: 0.05, roughness: 0.90, texStrength: 0.56,
  },
  concrete_dark: {
    base: [88, 86, 80], edge: [134, 130, 122],
    metalness: 0.08, roughness: 0.92, texStrength: 0.58,
  },
  concrete_light: {
    base: [164, 160, 148], edge: [206, 202, 190],
    metalness: 0.06, roughness: 0.86, texStrength: 0.48,
  },
  asphalt: {
    base: [52, 55, 60], edge: [88, 92, 98],
    metalness: 0.06, roughness: 0.92, texStrength: 0.45,
  },
  // Soviet weathered industrial brick & mortar
  brick: {
    base: [138, 76, 56], edge: [178, 114, 88],
    metalness: 0.05, roughness: 0.88, texStrength: 0.54,
  },
  brick_dark: {
    base: [96, 50, 38], edge: [138, 84, 66],
    metalness: 0.06, roughness: 0.90, texStrength: 0.54,
  },
  // Allied military brushed composite steel (rich metallic tone, never blown-out plastic white)
  allied_white: {
    base: [152, 160, 172], edge: [212, 220, 232],
    metalness: 0.54, roughness: 0.40, texStrength: 0.38,
  },
  allied_steel: {
    base: [112, 122, 136], edge: [184, 196, 210],
    metalness: 0.76, roughness: 0.34, texStrength: 0.38,
  },
  allied_trim: {
    base: [66, 76, 90], edge: [134, 148, 166],
    metalness: 0.78, roughness: 0.36, texStrength: 0.34,
  },
  // Soviet heavy weathered iron & bronze/stone statue
  soviet_iron: {
    base: [94, 92, 88], edge: [152, 148, 140],
    metalness: 0.68, roughness: 0.44, texStrength: 0.34,
  },
  soviet_dark: {
    base: [46, 48, 52], edge: [92, 96, 102],
    metalness: 0.62, roughness: 0.48, texStrength: 0.30,
  },
  statue_stone: {
    base: [168, 170, 166], edge: [216, 218, 212],
    metalness: 0.22, roughness: 0.62, texStrength: 0.34,
  },
  statue_dark: {
    base: [118, 120, 118], edge: [164, 166, 162],
    metalness: 0.28, roughness: 0.66, texStrength: 0.36,
  },
  // Safety yellow / hazard paint & gold onion dome
  hazard_yellow: {
    base: [224, 168, 28], edge: [246, 208, 92],
    metalness: 0.24, roughness: 0.46, texStrength: 0.24,
  },
  hazard_orange: {
    base: [216, 126, 22], edge: [244, 168, 66],
    metalness: 0.32, roughness: 0.40, texStrength: 0.22,
  },
  dome_gold: {
    base: [208, 172, 74], edge: [246, 222, 134],
    metalness: 0.88, roughness: 0.22, texStrength: 0.16,
  },
  dome_ivory: {
    base: [204, 198, 182], edge: [238, 234, 220],
    metalness: 0.42, roughness: 0.36, texStrength: 0.20,
  },
  // House team-color panels (Shader remaps via flag = 0.33; slightly weathered industrial finish)
  team: {
    base: [152, 152, 152], edge: [212, 212, 212],
    metalness: 0.46, roughness: 0.44, texStrength: 0.34, isTeam: true,
  },
  team_bright: {
    base: [182, 182, 182], edge: [232, 232, 232],
    metalness: 0.40, roughness: 0.40, texStrength: 0.32, isTeam: true,
  },
  team_dark: {
    base: [108, 108, 108], edge: [164, 164, 164],
    metalness: 0.52, roughness: 0.48, texStrength: 0.36, isTeam: true,
  },
  // Reflective chrome / glass lens (flag = 1.0)
  tesla_orb: {
    base: [142, 174, 218], edge: [236, 246, 255],
    metalness: 0.98, roughness: 0.10, texStrength: 0.0, lens: true,
  },
  glass_blue: {
    base: [78, 148, 208], edge: [164, 222, 255],
    metalness: 0.20, roughness: 0.14, texStrength: 0.0, lens: true,
  },
  // Self-luminous lamps (flag = 0.66)
  lamp_amber: {
    base: [255, 192, 54], edge: [255, 232, 132],
    metalness: 0.0, roughness: 0.20, texStrength: 0.0, emissive: true,
  },
  lamp_gold: {
    base: [255, 148, 28], edge: [255, 204, 84],
    metalness: 0.0, roughness: 0.20, texStrength: 0.0, emissive: true,
  },
  lamp_cyan: {
    base: [76, 228, 255], edge: [180, 248, 255],
    metalness: 0.0, roughness: 0.20, texStrength: 0.0, emissive: true,
  },
  lamp_red: {
    base: [255, 76, 46], edge: [255, 160, 120],
    metalness: 0.0, roughness: 0.20, texStrength: 0.0, emissive: true,
  },
  lamp_green: {
    base: [72, 245, 92], edge: [178, 255, 168],
    metalness: 0.0, roughness: 0.20, texStrength: 0.0, emissive: true,
  },
  water_dock: {
    base: [28, 72, 108], edge: [64, 128, 168],
    metalness: 0.24, roughness: 0.16, texStrength: 0.0, lens: true,
  },
  // Battle-damage scorched metal / charred crater concrete & glowing hot embers
  charred: {
    base: [22, 20, 19], edge: [58, 52, 48],
    metalness: 0.22, roughness: 0.90, texStrength: 0.52,
  },
  charred_metal: {
    base: [28, 26, 25], edge: [68, 62, 56],
    metalness: 0.45, roughness: 0.82, texStrength: 0.48,
  },
  ember_glow: {
    base: [255, 92, 18], edge: [255, 178, 56],
    metalness: 0.0, roughness: 0.20, texStrength: 0.0, emissive: true,
  },
};

// -----------------------------------------------------------------------------
// Reusable Architectural Helpers
// -----------------------------------------------------------------------------

function addFoundationPad(m, hx, hy, h = 2.6, matMain = 'concrete', matBorder = 'concrete_dark', matStripe = null) {
  // Lower beveled apron
  m.chamferBox(-hx, hx, -hy, hy, 0.0, h * 0.55, matBorder, { b: 0.65, wear: 0.34 });
  // Upper deck slab inset slightly
  m.chamferBox(-hx + 0.9, hx - 0.9, -hy + 0.9, hy - 0.9, h * 0.45, h, matMain, { b: 0.45, wear: 0.28 });
  // Corner reinforcement bollards/plates
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      const cx = sx * (hx - 2.2);
      const cy = sy * (hy - 2.2);
      m.chamferBox(cx - 1.5, cx + 1.5, cy - 1.5, cy + 1.5, h * 0.6, h + 0.55, matBorder, { b: 0.25, wear: 0.52 });
    }
  }
  if (matStripe) {
    // Subtle recessed expansion grooves
    m.chamferBox(-hx + 2.5, hx - 2.5, -0.35, 0.35, h - 0.15, h + 0.12, matStripe, { b: 0.08, wear: 0.2 });
    m.chamferBox(-0.35, 0.35, -hy + 2.5, hy - 2.5, h - 0.15, h + 0.12, matStripe, { b: 0.08, wear: 0.2 });
  }
}

function addHazardZone(m, x0, x1, y0, y1, z0, stripeCount = 5, alongX = true) {
  m.chamferBox(x0, x1, y0, y1, z0, z0 + 0.42, 'asphalt', { b: 0.12, wear: 0.3 });
  const border = 0.75;
  // Yellow border frame
  m.chamferBox(x0, x1, y0, y0 + border, z0 + 0.28, z0 + 0.54, 'hazard_yellow', { b: 0.08, wear: 0.42 });
  m.chamferBox(x0, x1, y1 - border, y1, z0 + 0.28, z0 + 0.54, 'hazard_yellow', { b: 0.08, wear: 0.42 });
  m.chamferBox(x0, x0 + border, y0, y1, z0 + 0.28, z0 + 0.54, 'hazard_yellow', { b: 0.08, wear: 0.42 });
  m.chamferBox(x1 - border, x1, y0, y1, z0 + 0.28, z0 + 0.54, 'hazard_yellow', { b: 0.08, wear: 0.42 });
  // Inner warning bars
  for (let i = 0; i < stripeCount; i++) {
    const t0 = (i + 0.15) / stripeCount;
    const t1 = (i + 0.55) / stripeCount;
    if (alongX) {
      const sx0 = x0 + border + (x1 - x0 - 2 * border) * t0;
      const sx1 = x0 + border + (x1 - x0 - 2 * border) * t1;
      m.chamferBox(sx0, sx1, y0 + border + 0.4, y1 - border - 0.4, z0 + 0.32, z0 + 0.50, 'hazard_yellow', { b: 0.06, wear: 0.35 });
    } else {
      const sy0 = y0 + border + (y1 - y0 - 2 * border) * t0;
      const sy1 = y0 + border + (y1 - y0 - 2 * border) * t1;
      m.chamferBox(x0 + border + 0.4, x1 - border - 0.4, sy0, sy1, z0 + 0.32, z0 + 0.50, 'hazard_yellow', { b: 0.06, wear: 0.35 });
    }
  }
}

// Quonset-style ribbed arch hangar along X axis (front doors at x0, back wall at x1)
function addArchHangar(m, x0, x1, yc, halfW, zBase, wallH, archH, {
  matShell = 'allied_white',
  matRib = 'allied_steel',
  matTeam = 'team',
  matDoor = 'soviet_dark',
  ribCount = 5,
  doorOpenEnd = 'minX',
} = {}) {
  const segs = 14;
  // Build outer vault via loftRings along X
  const xs = [];
  const xSteps = 6;
  for (let i = 0; i <= xSteps; i++) {
    xs.push(x0 + (x1 - x0) * (i / xSteps));
  }
  const makeProfile = (x, expand = 0) => {
    const pts = [];
    const w = halfW + expand;
    const ah = archH + expand;
    pts.push([x, yc - w, zBase]);
    pts.push([x, yc - w, zBase + wallH]);
    for (let s = 1; s < segs; s++) {
      const ang = Math.PI * (1 - s / segs); // pi -> 0
      pts.push([x, yc + Math.cos(ang) * w, zBase + wallH + Math.sin(ang) * ah]);
    }
    pts.push([x, yc + w, zBase + wallH]);
    pts.push([x, yc + w, zBase]);
    return pts;
  };
  const rings = xs.map(x => makeProfile(x, 0));
  m.loftRings(rings, matShell, { capStart: true, capEnd: true, hardness: 0.20 });

  // Structural steel ribs + team-color trim ribs
  for (let r = 0; r < ribCount; r++) {
    const t = ribCount === 1 ? 0.5 : r / (ribCount - 1);
    const rx = x0 + 0.9 + (x1 - x0 - 1.8) * t;
    const isEnd = r === 0 || r === ribCount - 1;
    const rw = isEnd ? 1.35 : 0.72;
    const mat = isEnd ? matTeam : matRib;
    const rr0 = makeProfile(rx - rw, 0.72);
    const rr1 = makeProfile(rx + rw, 0.72);
    m.loftRings([rr0, rr1], mat, { capStart: true, capEnd: true, hardness: 0.72 });
  }

  // Top center team-color ridge strip
  m.chamferBox(x0 + 0.8, x1 - 0.8, yc - 1.65, yc + 1.65, zBase + wallH + archH - 0.5, zBase + wallH + archH + 1.05, matTeam, { b: 0.26, wear: 0.44 });

  // Recessed armored garage door on the front end
  const doorX = doorOpenEnd === 'minX' ? x0 : x1;
  const dir = doorOpenEnd === 'minX' ? -1 : 1;
  const dw = halfW * 0.62;
  const dh = wallH + archH * 0.55;
  // Door surround frame
  m.chamferBox(doorX + dir * 0.9, doorX - dir * 0.6, yc - dw - 1.1, yc + dw + 1.1, zBase, zBase + dh + 1.1, 'allied_trim', { b: 0.28, wear: 0.48 });
  // Recessed rolling shutter slats
  const slats = 6;
  for (let s = 0; s < slats; s++) {
    const sz0 = zBase + 0.4 + (dh - 0.6) * (s / slats);
    const sz1 = zBase + 0.4 + (dh - 0.6) * ((s + 0.82) / slats);
    m.chamferBox(doorX + dir * 1.15, doorX - dir * 0.2, yc - dw, yc + dw, sz0, sz1, matDoor, { b: 0.10, wear: 0.35 });
  }
}

// =============================================================================
// 1. GAPOWR — High-Detail Allied Power Plant (2x2, base_span = 60, ~25k+ tris)
//    Signature next-gen industrial overhaul:
//    - Multi-tier concrete pad with corner bollards, drainage grates & field control cabinets
//    - Deep recessed thermal reaction cauldron with radial fin baffles, 10-blade chrome turbine rotor & cross gantry
//    - 3 curved armored turbine pylons with circular maintenance catwalks, caged ladders, louver vents,
//      triple-tiered plasma containment cages with helical copper accelerator coils & multi-petal emitter domes
//    - Front South cooling manifold with bolted flanged pipes, twin red handwheel valves & pressure vessels
// =============================================================================
export function buildGapowr({ damaged = false } = {}) {
  const body = new PbrMesh();
  const rotor = new PbrMesh(); // Rotating inner 10-blade precision turbine rotor

  // Detailed multi-tier concrete industrial pad (2x2)
  addDetailedPad(body, 29.5, 29.5, 3.0, { matSlab: 'concrete', matCurb: 'concrete_dark', matLight: 'concrete_light', matSteel: 'allied_trim', grates: true });

  // Perimeter industrial control cabinets & junction boxes on pad corners
  if (damaged) {
    // Blasted & tilted west control cabinet + scorched crater rubble on concrete deck
    addControlCabinet(body, -23.2, -16.5, 2.9, 4.4, 3.2, 5.0, 'charred');
    addBlastCraterRubble(body, -20.5, -20.5, 3.0, 6.2, true);
    addBlastCraterRubble(body, 19.5, -21.0, 3.0, 5.2, true);
  } else {
    addControlCabinet(body, -23.2, -16.5, 2.9, 4.4, 3.2, 6.4, 'lamp_cyan');
    addControlCabinet(body, 22.8, -22.2, 2.9, 4.0, 3.2, 5.8, 'lamp_amber');
  }
  // Safety handrails guarding outer pad flanks (one side blown off when damaged)
  if (!damaged) {
    addHandrailRun(body, [-26.5, -26.5, 3.0], [-18.0, -26.5, 3.0], 3.6, { postSpacing: 4.2 });
  }
  addHandrailRun(body, [18.0, -26.5, 3.0], [26.5, -26.5, 3.0], 3.6, { postSpacing: 4.2 });

  // Central Deep Stepped Thermal Generator Basin
  body.cylinder([0, 0, 2.6], [0, 0, 7.2], 18.4, 16.5, 'concrete_dark', 28, true, true, 0.10);
  body.cylinder([0, 0, 6.8], [0, 0, 12.8], 16.2, 14.2, damaged ? 'charred' : 'allied_trim', 28, true, true, 0.08);
  body.cylinder([0, 0, 12.4], [0, 0, 21.0], 12.6, 14.4, 'allied_steel', 28, true, true, 0.08);
  for (let i = 0; i < 12; i++) {
    if (damaged && (i === 7 || i === 8)) continue;
    const a = (i / 12) * Math.PI * 2;
    const ux = Math.cos(a), uy = Math.sin(a);
    body.chamferBeam(
      [ux * 15.2, uy * 15.2, 7.0],
      [ux * 14.0, uy * 14.0, 21.2],
      0.72, 1.45, 0.58, 1.05, 'allied_trim', 'silver', [ux, uy, 0], 0.62
    );
  }
  // Upper heavy flanged containment lip + glowing molten-amber thermal cauldron
  body.torus([0, 0, 21.4], 12.2, 2.15, damaged ? 'soviet_iron' : 'allied_white', 32, 12, { ribCount: 16, ribAmp: 0.12, wear: 0.48 });
  body.torus([0, 0, 22.8], 10.2, 0.72, damaged ? 'charred' : 'silver', 28, 8, { wear: 0.55 });
  body.cylinder([0, 0, 17.5], [0, 0, 20.6], 9.6, 10.6, damaged ? 'ember_glow' : 'lamp_amber', 26, true, true, 0.04);
  body.cylinder([0, 0, 20.2], [0, 0, 21.4], 5.4, 6.6, damaged ? 'charred' : 'lamp_gold', 22, true, true, 0.08);
  if (damaged) {
    // Jagged blasted steel debris & crooked collapsed crossbeam inside central reactor bowl
    body.chamferBeam([-9.2, -7.2, 19.2], [-1.2, -1.8, 28.4], 0.88, 0.78, 0.45, 0.40, 'charred', 'silver', [0, 0, 1], 0.85);
    body.chamferBeam([-7.5, 4.5, 20.5], [2.5, -6.5, 24.8], 0.72, 0.55, 0.50, 0.42, 'soviet_dark', 'steel', [0, 0, 1], 0.82);
    body.chamferBox(-6.4, -2.2, -6.8, -2.8, 19.8, 22.8, 'charred', { b: 0.35, wear: 0.8 });
    body.chamferBox(-4.6, -2.4, -5.2, -3.2, 21.8, 23.4, 'ember_glow', { b: 0.20, wear: 0.2 });
  }
  for (let k = 0; k < 3; k++) {
    if (damaged && k === 2) continue;
    const a = Math.PI * 0.25 + (k * Math.PI * 2) / 3;
    const ux = Math.cos(a), uy = Math.sin(a);
    body.chamferBeam([ux * 12.4, uy * 12.4, 22.2], [ux * 5.2, uy * 5.2, 24.4], 0.65, 0.65, 0.48, 0.52, 'allied_steel', 'silver', [0, 0, 1], 0.6);
  }

  // Dynamic Part: Precision 10-blade chrome turbine rotor (jammed & missing blades when damaged)
  rotor.cylinder([0, 0, 20.8], [0, 0, 24.4], 2.8, 1.9, damaged ? 'soviet_iron' : 'chrome', 18, true, true, 0.14);
  rotor.sphere([0, 0, 24.6], 1.85, damaged ? 'charred' : 'silver', 14, 8);
  rotor.torus([0, 0, 22.4], 6.4, 0.36, 'steel', 24, 6, { wear: 0.5 });
  for (let i = 0; i < 10; i++) {
    if (damaged && (i === 5 || i === 6 || i === 7)) continue;
    const ang = (i * Math.PI * 2) / 10;
    const p0 = [Math.cos(ang) * 2.2, Math.sin(ang) * 2.2, 21.8];
    const p1 = [Math.cos(ang + 0.24) * 9.5, Math.sin(ang + 0.24) * 9.5, 22.6 + (damaged && i === 4 ? 2.4 : 0.0)];
    rotor.chamferBeam(p0, p1, 0.68, 0.42, 0.48, 0.32, damaged ? 'soviet_iron' : 'silver', 'chrome', [0, 0, 1], 0.65);
  }

  // Helper to construct each high-detail Allied turbine pylon (pylonDmg: 0=intact, 1=heavy breach, 2=collapsed spire)
  const buildPylon = (cx, cy, height, yawOut, radius = 9.0, pylonDmg = 0) => {
    const ux = Math.cos(yawOut), uy = Math.sin(yawOut);

    // 3-tier armored stepped pylon skirt & anchor collar
    body.cylinder([cx, cy, 2.8], [cx, cy, 5.4], radius * 1.32, radius * 1.18, 'concrete_dark', 24, true, true, 0.12);
    body.cylinder([cx, cy, 5.0], [cx, cy, 8.2], radius * 1.16, radius * 1.05, pylonDmg ? 'charred' : 'allied_trim', 24, true, true, 0.12);
    body.cylinder([cx, cy, 7.8], [cx, cy, height * 0.47], radius * 1.02, radius * 0.90, pylonDmg === 2 ? 'soviet_iron' : 'allied_white', 24, true, true, 0.06);

    // Mid-level semicircular steel maintenance catwalk (half blown away on damaged pylons!)
    if (pylonDmg === 0) {
      addCircularCatwalk(body, cx, cy, height * 0.45, radius * 0.92, radius * 1.32, yawOut - 1.35, yawOut + 1.35, 10);
    } else {
      addCircularCatwalk(body, cx, cy, height * 0.45, radius * 0.92, radius * 1.32, yawOut - 1.35, yawOut - 0.15, 5);
    }
    const ladAng = yawOut + 1.55;
    addCagedLadder(body, cx + Math.cos(ladAng) * (radius * 0.96), cy + Math.sin(ladAng) * (radius * 0.96), 3.0, height * (pylonDmg ? 0.32 : 0.46), [Math.cos(ladAng), Math.sin(ladAng), 0], 2.2);

    // Outer curved team-colored armored shield (blasted open exposing blackened core when damaged!)
    body.curvedArmorPlate(
      10, 7,
      (u, v) => {
        const ang = yawOut + (u - 0.5) * (pylonDmg ? 1.15 : 1.82) + (pylonDmg ? -0.32 : 0.0);
        const r = radius * (1.10 - v * 0.08);
        const z = 6.2 + v * (height * (pylonDmg ? 0.28 : 0.38));
        return [cx + Math.cos(ang) * r, cy + Math.sin(ang) * r, z];
      },
      1.45, 'team_bright', 'allied_steel', 'allied_trim',
      { outwardHint: [ux, uy, 0.1], hardness: 0.18, wearEdge: 0.68 }
    );
    if (pylonDmg > 0) {
      // Jagged blasted breach & snapped protruding steel rib on the pylon flank
      const bx = cx + Math.cos(yawOut + 0.45) * (radius * 0.94);
      const by = cy + Math.sin(yawOut + 0.45) * (radius * 0.94);
      body.chamferBox(bx - 2.4, bx + 2.4, by - 2.4, by + 2.4, height * 0.22, height * 0.36, 'charred', { b: 0.32, wear: 0.85 });
      body.chamferBeam([bx, by, height * 0.24], [bx + ux * 4.8, by + uy * 4.8, height * 0.37], 0.68, 0.58, 0.36, 0.32, 'charred', 'silver', [0, 0, 1], 0.85);
      body.chamferBeam([bx, by, height * 0.34], [bx + ux * 3.6, by + uy * 3.6, height * 0.25], 0.52, 0.42, 0.28, 0.24, 'soviet_dark', 'copper_dark', [0, 0, 1], 0.82);
    }

    body.torus([cx, cy, height * 0.25], radius * 1.06, 0.58, 'allied_steel', 24, 6, { wear: 0.55 });
    if (pylonDmg === 0) {
      addLouverVent(body, [cx + ux * (radius * 1.14), cy + uy * (radius * 1.14), 11.5], [ux, uy, 0.0], 5.4, 3.8, 4, 'allied_trim', 'silver');
    }

    for (const s of [-1, 1]) {
      const a = yawOut + s * 1.02;
      const bx = Math.cos(a), by = Math.sin(a);
      body.chamferBeam(
        [cx + bx * (radius * 1.36), cy + by * (radius * 1.36), 3.0],
        [cx + bx * (radius * 0.92), cy + by * (radius * 0.92), height * 0.50],
        1.25, 1.85, 0.80, 1.05, 'allied_steel', 'silver', [bx, by, 0.25], 0.68
      );
    }

    // Upper plasma containment column
    const colZ0 = height * 0.48;
    const colZ1 = pylonDmg === 2 ? (colZ0 + (height - colZ0) * 0.45) : (height - 4.8);
    body.torus([cx, cy, colZ0], radius * 0.94, 1.45, pylonDmg ? 'charred' : 'allied_steel', 26, 10, { ribCount: 12, ribAmp: 0.12, wear: 0.58 });
    // Core rod: blown-out dark stub on pylonDmg===2, flickering ember on pylonDmg===1, bright amber on intact
    const coreMat = pylonDmg === 2 ? 'charred' : (pylonDmg === 1 ? 'ember_glow' : 'lamp_amber');
    body.cylinder([cx, cy, colZ0 + 0.4], [cx, cy, colZ1], radius * 0.45, radius * 0.44, coreMat, 22, true, true, 0.04);
    if (pylonDmg === 0) {
      body.cylinder([cx, cy, colZ0 + 1.8], [cx, cy, colZ1 - 1.5], radius * 0.51, radius * 0.51, 'lamp_gold', 14, false, false, 0.0);
    }

    const coils = pylonDmg === 2 ? 2 : 5;
    for (let c = 0; c < coils; c++) {
      if (pylonDmg === 1 && c === 3) continue;
      const cz = colZ0 + 2.4 + (colZ1 - colZ0 - 3.6) * (coils === 1 ? 0.5 : c / (coils - 1));
      body.torus([cx, cy, cz], radius * 0.62, 0.46, pylonDmg ? 'copper_dark' : 'copper', 22, 8, { wear: 0.55 });
    }
    for (let k = 0; k < 6; k++) {
      if (pylonDmg > 0 && (k === 1 || k === 2)) {
        // Snapped bent tie-rod stub!
        const ka = yawOut + (k * Math.PI) / 3 + Math.PI / 6;
        const rx = cx + Math.cos(ka) * (radius * 0.78);
        const ry = cy + Math.sin(ka) * (radius * 0.78);
        body.chamferBeam([rx, ry, colZ0], [rx + Math.cos(ka) * 2.8, ry + Math.sin(ka) * 2.8, colZ0 + 6.5], 0.68, 0.68, 0.52, 0.52, 'charred', 'silver', [Math.cos(ka), Math.sin(ka), 0.3], 0.8);
        continue;
      }
      const ka = yawOut + (k * Math.PI) / 3 + Math.PI / 6;
      const rx = cx + Math.cos(ka) * (radius * 0.78);
      const ry = cy + Math.sin(ka) * (radius * 0.78);
      body.chamferBeam([rx, ry, colZ0], [rx, ry, colZ1 + 1.4], 0.68, 0.68, 0.56, 0.56, pylonDmg === 2 ? 'soviet_iron' : 'allied_white', 'silver', [Math.cos(ka), Math.sin(ka), 0], 0.6);
      body.cylinder([rx, ry, colZ0 + 0.8], [rx, ry, colZ0 + 2.4], 0.95, 0.95, 'allied_trim', 8, true, true, 0.16);
    }

    if (pylonDmg === 2) {
      // Jagged sheared-off hollow crown rim with bent broken ribs & glowing core slag (zero smooth sphere!)
      body.torus([cx, cy, colZ1 + 0.4], radius * 0.54, 0.95, 'charred', 18, 6, { wear: 0.85 });
      body.chamferBox(cx - 2.6, cx + 2.6, cy - 2.6, cy + 2.6, colZ1 - 0.8, colZ1 + 1.4, 'ember_glow', { b: 0.28, wear: 0.2 });
      for (let j = 0; j < 5; j++) {
        const ja = yawOut + j * 1.25;
        const jh = 2.8 + (j % 3) * 2.2;
        body.chamferBeam(
          [cx + Math.cos(ja) * (radius * 0.58), cy + Math.sin(ja) * (radius * 0.58), colZ1 - 0.6],
          [cx + Math.cos(ja) * (radius * 0.78), cy + Math.sin(ja) * (radius * 0.78), colZ1 + jh],
          0.95, 0.45, 0.32, 0.22, 'charred', 'allied_steel', [Math.cos(ja), Math.sin(ja), 0.2], 0.85
        );
      }
      body.chamferBeam([cx - 1.8, cy, colZ1], [cx + 5.0, cy - 3.4, colZ1 + 7.4], 0.52, 0.52, 0.22, 0.22, 'soviet_dark', 'chrome', [0, 0, 1], 0.8);
    } else {
      body.torus([cx, cy, (colZ0 + colZ1) * 0.5], radius * 0.80, 0.62, 'allied_trim', 24, 8, { wear: 0.52 });
      body.cylinder([cx, cy, colZ1], [cx, cy, colZ1 + 2.4], radius * 0.88, radius * 0.74, 'allied_white', 24, true, true, 0.14);
      body.torus([cx, cy, colZ1 + 2.1], radius * 0.76, 0.52, 'team_bright', 24, 8, { wear: 0.45 });
      body.sphere([cx, cy, colZ1 + 2.2], radius * 0.68, 'allied_steel', 20, 10);
      for (let k = 0; k < 4; k++) {
        const ka = yawOut + (k * Math.PI) / 2;
        body.chamferBeam(
          [cx + Math.cos(ka) * (radius * 0.82), cy + Math.sin(ka) * (radius * 0.82), colZ1 + 0.6],
          [cx + Math.cos(ka) * (radius * 0.25), cy + Math.sin(ka) * (radius * 0.25), colZ1 + 6.6],
          0.55, 0.85, 0.35, 0.55, 'allied_white', 'silver', [Math.cos(ka), Math.sin(ka), 0.5], 0.62
        );
      }
      // Crooked bent lightning needle on pylonDmg === 1
      if (pylonDmg === 1) {
        body.cylinder([cx, cy, colZ1 + 5.8], [cx + 3.2, cy - 2.4, colZ1 + 10.2], 0.52, 0.16, 'soviet_iron', 10, true, true, 0.08);
      } else {
        body.cylinder([cx, cy, colZ1 + 5.8], [cx, cy, colZ1 + 11.2], 0.52, 0.16, 'chrome', 10, true, true, 0.08);
        body.sphere([cx, cy, colZ1 + 11.4], 0.55, 'lamp_cyan', 8, 6);
      }
    }

    const px = cx + ux * (radius * 0.88);
    const py = cy + uy * (radius * 0.88);
    body.chamferBeam([px, py, colZ0 + 1.4], [px, py, colZ0 + 7.8], 2.4, 1.0, 2.2, 0.9, 'team_bright', 'allied_steel', [ux, uy, 0], 0.52);
  };

  // Classic pin-shaped 3-pylon layout (when damaged: East pylon sheared off, West pylon heavily breached, North pylon battered)
  buildPylon(12.2, 12.2, 54.0, Math.PI * 0.25, 8.8, damaged ? 1 : 0);
  buildPylon(-12.8, 8.2, 41.0, Math.PI * 0.82, 8.3, damaged ? 1 : 0);
  buildPylon(8.2, -12.8, 41.0, -Math.PI * 0.32, 8.3, damaged ? 2 : 0);

  for (const [px, py] of [[12.2, 12.2], [-12.8, 8.2], [8.2, -12.8]]) {
    addFlangedPipe(body, [
      [px * 0.78, py * 0.78, 12.8],
      [px * 0.56, py * 0.56, 15.8],
      [px * 0.38, py * 0.38, 15.8],
    ], 1.42, damaged ? 'soviet_iron' : 'silver', 'allied_trim', 12);
    addFlangedPipe(body, [
      [px * 0.84, py * 0.84, 7.6],
      [px * 0.50, py * 0.50, 7.6],
    ], 1.15, 'copper_dark', 'steel', 10);
  }

  // Front South industrial cooling manifold & twin red handwheel valve station (ruptured pipe when damaged!)
  const sx = -13.2, sy = -13.2;
  body.chamferBox(sx - 6.2, sx + 6.2, sy - 6.2, sy + 6.2, 2.8, 5.6, damaged ? 'charred' : 'allied_trim', { b: 0.38, wear: 0.52 });
  body.chamferBox(sx - 5.2, sx + 5.2, sy - 5.2, sy + 5.2, 5.4, 6.2, 'allied_steel', { b: 0.22, wear: 0.45 });
  for (const [idx, off] of [-3.6, 0.0, 3.6].entries()) {
    const px = sx + off * 0.707;
    const py = sy - off * 0.707;
    if (damaged && idx === 2) {
      // Snapped bent pipe jutting sideways
      addFlangedPipe(body, [[px, py, 5.8], [px + 1.8, py - 2.6, 10.8]], 0.92, 'charred', 'allied_steel', 10);
    } else {
      addFlangedPipe(body, [[px, py, 5.8], [px, py, 11.4], [px, py, 16.6]], 0.92, 'allied_white', 'allied_steel', 12);
      body.sphere([px, py, 17.0], 1.25, 'chrome', 12, 8);
    }
  }
  addFlangedPipe(body, [[sx - 4.2, sy + 4.2, 9.4], [sx, sy, 9.4], [sx + (damaged ? 1.8 : 4.2), sy - (damaged ? 1.8 : 4.2), 9.4]], 0.88, 'allied_white', 'silver', 10);
  if (!damaged) {
    addFlangedPipe(body, [[sx - 4.2, sy + 4.2, 13.8], [sx, sy, 13.8], [sx + 4.2, sy - 4.2, 13.8]], 0.88, 'allied_white', 'silver', 10);
    addValveWheel(body, [sx + 1.4, sy - 5.2, 13.8], [-0.707, -0.707, 0.0], 1.55, 'hazard_orange', 'steel');
  }
  addValveWheel(body, [sx - 2.6, sy - 2.6, 9.4], [-0.707, -0.707, 0.0], 1.75, 'hazard_orange', 'steel');
  addFlangedPipe(body, [[sx, sy, 10.6], [-5.4, -5.4, 10.6], [-5.4, -5.4, 13.5]], 1.32, 'silver', 'allied_trim', 12);

  return {
    id: damaged ? 'GAPOWR_DAMAGED' : 'GAPOWR',
    faction: 'allied',
    footprint: [2, 2],
    baseSpan: [60.0, 60.0],
    buildBaseY: 3.2,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'rotor', mesh: rotor, anim: damaged ? null : { type: 'spin_y', speed: 2.6, pivot: [0, 22.0, 0] } },
    ],
    neons: damaged ? [
      { pos: [0.0, 22.5, 0.0], col: [1.0, 0.36, 0.08], rad: 8.0, powerDriven: false },
      { pos: [8.2, 29.0, 12.8], col: [1.0, 0.32, 0.06], rad: 6.5, powerDriven: false },
    ] : [
      { pos: [12.2, 41.0, -12.2], col: [1.0, 0.78, 0.25], rad: 8.5, powerDriven: true },
      { pos: [-12.8, 30.0, -8.2], col: [1.0, 0.78, 0.25], rad: 7.2, powerDriven: true },
      { pos: [8.2, 30.0, 12.8], col: [1.0, 0.78, 0.25], rad: 7.2, powerDriven: true },
      { pos: [0.0, 23.0, 0.0], col: [1.0, 0.64, 0.18], rad: 9.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [8.2, 28.5, 12.8], scale: 1.05 },
      { pos: [-3.5, 22.5, 4.0], scale: 0.95 },
      { pos: [-20.5, 5.5, 20.5], scale: 0.75 },
    ],
  };
}

// =============================================================================
// 2. NAPOWR — High-Detail Soviet Tesla Reactor (3x2, base_span = [58, 88])
//    Next-gen overhaul:
//    - Detailed 3x2 fortified Soviet concrete slab with recessed deep intake pit & iron grate
//    - Giant mirror-chrome Tesla sphere with equatorial riveted clamp band, top discharge finial,
//      4 heavy diagonal cradle struts & dual counter-rotating electric arc rings (arc_ring_a / b)
//    - Twin weathered brick-and-concrete masonry towers with stepped buttress pilasters,
//      slanted armored control consoles with glowing cyan/red gauges, flanged exterior steam exhaust
//      pipes with red handwheel valves, caged maintenance ladders & rooftop team-color deck frames
//    - Damaged state: blasted-off NW tower parapet, ruptured steam pipes, darkened cracked sphere,
//      blast craters & angular glowing slag embers
// =============================================================================
export function buildNapowr({ damaged = false } = {}) {
  const body = new PbrMesh();
  const arcRingA = new PbrMesh();
  const arcRingB = new PbrMesh();

  addDetailedPad(body, 28.5, 43.5, 3.0, { matSlab: 'concrete', matCurb: 'concrete_dark', matLight: 'concrete_light', matSteel: 'soviet_iron', grates: true });

  // Deep recessed cooling intake pit under central sphere + dense iron grate bars
  body.chamferBox(-17.2, 17.2, -19.2, 19.2, 2.2, 3.7, 'soviet_dark', { b: 0.36, wear: 0.48 });
  body.chamferBox(-15.5, 15.5, -17.5, 17.5, 2.4, 3.3, 'charred', { b: 0.2, wear: 0.4 });
  for (let gx = -14.0; gx <= 14.0; gx += 3.5) {
    body.chamferBox(gx - 0.52, gx + 0.52, -17.4, 17.4, 3.25, 3.95, 'soviet_iron', { b: 0.12, wear: 0.58 });
  }
  for (let gy = -14.0; gy <= 14.0; gy += 5.6) {
    body.chamferBox(-15.6, 15.6, gy - 0.52, gy + 0.52, 3.25, 3.95, 'soviet_iron', { b: 0.12, wear: 0.58 });
  }
  // Safety handrails flanking central pit edges
  addHandrailRun(body, [-24.5, -18.5, 3.0], [-24.5, 18.5, 3.0], 3.8, { postSpacing: 6.2, matRail: 'soviet_iron', matPost: 'soviet_dark', matKick: 'hazard_orange' });
  addHandrailRun(body, [24.5, -18.5, 3.0], [24.5, 18.5, 3.0], 3.8, { postSpacing: 6.2, matRail: 'soviet_iron', matPost: 'soviet_dark', matKick: 'hazard_orange' });

  // Giant central mirror-chrome Tesla Reactor sphere
  const orbZ = 20.8;
  const orbR = 14.8;
  body.sphere([0, 0, orbZ], orbR, damaged ? 'soviet_iron' : 'tesla_orb', 30, 18);
  // Heavy equatorial & meridional riveted steel stabilizer bands
  body.torus([0, 0, orbZ], orbR + 0.38, 0.78, damaged ? 'charred' : 'soviet_iron', 32, 8, { axis: [0, 0, 1], ribCount: 16, ribAmp: 0.12, wear: 0.62 });
  body.torus([0, 0, orbZ], orbR + 0.28, 0.58, 'steel', 32, 8, { axis: [1, 0, 0], wear: 0.55 });
  // Top discharge insulator mast & finial orb
  if (damaged) {
    body.cylinder([0, 0, orbZ + orbR - 1.0], [3.5, -2.5, orbZ + orbR + 3.2], 3.2, 1.4, 'charred', 14, true, true, 0.12);
    body.chamferBox(-4.2, 2.2, -5.8, -0.6, orbZ + orbR - 3.0, orbZ + orbR + 0.6, 'charred', { b: 0.35, wear: 0.85 });
    body.chamferBox(-2.2, 0.8, -4.2, -1.8, orbZ + orbR - 1.2, orbZ + orbR + 0.8, 'ember_glow', { b: 0.2, wear: 0.2 });
  } else {
    body.cylinder([0, 0, orbZ + orbR - 1.2], [0, 0, orbZ + orbR + 4.0], 3.4, 1.5, 'steel', 18, true, true, 0.14);
    body.torus([0, 0, orbZ + orbR + 1.4], 2.8, 0.45, 'copper', 18, 6, { wear: 0.45 });
    body.sphere([0, 0, orbZ + orbR + 4.4], 1.9, 'lamp_cyan', 14, 8);
  }
  // Heavy polar coupling flanges where side conduits plug into the sphere
  body.cylinder([0, -orbR - 1.5, orbZ], [0, -orbR + 2.4, orbZ], 5.8, 6.8, 'soviet_iron', 20, true, true, 0.14);
  body.cylinder([0, orbR - 2.4, orbZ], [0, orbR + 1.5, orbZ], 6.8, 5.8, 'soviet_iron', 20, true, true, 0.14);
  // 4 heavy braced support cradle legs anchoring sphere to pit
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      body.chamferBeam(
        [sx * 12.2, sy * 13.0, 3.2],
        [sx * 7.2, sy * 7.8, orbZ - 7.8],
        1.65, 1.65, 1.15, 1.15, 'soviet_iron', 'steel', [sx, sy, 0.3], 0.62
      );
      body.chamferBox(sx * 12.2 - 2.2, sx * 12.2 + 2.2, sy * 13.0 - 2.2, sy * 13.0 + 2.2, 3.0, 5.4, 'concrete_dark', { b: 0.28, wear: 0.5 });
    }
  }

  // Dynamic Parts: Dual counter-rotating Tesla electric stabilizer rings around the orb
  arcRingA.torus([0, 0, orbZ], orbR + 1.65, 0.48, damaged ? 'charred' : 'lamp_cyan', 36, 8, { axis: [0.35, 0.92, 0.18], wear: 0.2 });
  arcRingB.torus([0, 0, orbZ], orbR + 2.25, 0.38, damaged ? 'soviet_iron' : 'copper', 32, 8, { axis: [-0.42, 0.85, 0.32], wear: 0.45 });
  if (!damaged) {
    for (let k = 0; k < 4; k++) {
      const a = (k / 4) * Math.PI * 2;
      arcRingB.sphere([Math.cos(a) * (orbR + 2.25), 0, orbZ + Math.sin(a) * (orbR + 2.25)], 0.95, 'lamp_cyan', 8, 6);
    }
  }

  // Twin heavy Soviet brick-and-concrete end towers (Y = +30 NW, Y = -30 SE)
  const buildEndTower = (sy, towerBroken = false) => {
    const yc = sy * 30.0;
    const yIn = yc - sy * 9.8;
    const yOut = yc + sy * 9.8;
    const y0 = Math.min(yIn, yOut);
    const y1 = Math.max(yIn, yOut);
    const topZ = towerBroken ? 26.5 : 34.0;

    // Stepped concrete skirt plinth
    body.chamferBox(-16.2, 16.2, y0 - 1.0, y1 + 1.0, 2.8, 6.2, 'concrete_dark', { b: 0.42, wear: 0.48 });
    // Main weathered brick masonry tower core
    body.chamferBox(-14.6, 14.6, y0, y1, 5.8, topZ, 'brick', { b: 0.65, wear: 0.36 });
    // Horizontal concrete stringcourses & iron tie-plates
    for (const bz of [11.5, 19.5, 27.5]) {
      if (bz > topZ - 2.0) continue;
      body.chamferBox(-15.3, 15.3, y0 - 0.45, y1 + 0.45, bz, bz + 1.55, 'concrete_light', { b: 0.26, wear: 0.45 });
    }
    // Heavy corner concrete pilasters with riveted iron corner caps
    for (const px of [-14.4, 14.4]) {
      for (const py of [y0 + 0.7, y1 - 0.7]) {
        body.chamferBox(px - 2.3, px + 2.3, py - 2.3, py + 2.3, 3.0, topZ + 1.0, 'concrete_light', { b: 0.38, wear: 0.50 });
      }
    }
    // Recessed industrial ventilation louvers on tower faces
    addLouverVent(body, [14.8, yc, 15.5], [1, 0, 0], 11.0, 5.2, 5, 'soviet_dark', 'soviet_iron');
    addCagedLadder(body, 14.8, yOut - sy * 2.2, 3.2, topZ - 1.0, [1, 0, 0], 2.2);

    if (towerBroken) {
      // Blasted-off crenellated brick parapet + exposed iron rebar + hot embers
      body.chamferBox(-12.5, 8.5, y0 + 1.2, y1 - 1.2, topZ - 1.0, topZ + 1.2, 'charred', { b: 0.35, wear: 0.85 });
      body.chamferBox(-5.5, 3.5, y0 + 4.5, y1 - 4.5, topZ + 0.4, topZ + 2.4, 'ember_glow', { b: 0.25, wear: 0.2 });
      for (let k = 0; k < 4; k++) {
        body.chamferBeam(
          [-10.0 + k * 6.5, yc + (k % 2 ? 3.5 : -3.5), topZ - 0.5],
          [-8.0 + k * 6.2, yc + (k % 2 ? 5.5 : -5.5), topZ + 5.8 + (k % 2) * 2.0],
          0.62, 0.62, 0.25, 0.25, 'charred', 'steel', [0, 0, 1], 0.82
        );
      }
    } else {
      // Heavy parapet cornice + bright team-color insulated roof panel + warning strobe
      body.chamferBox(-14.6, 14.6, y0 + 0.5, y1 - 0.5, topZ - 0.4, topZ + 1.6, 'concrete_dark', { b: 0.35, wear: 0.48 });
      body.chamferBox(-11.2, 11.2, y0 + 2.4, y1 - 2.4, topZ + 1.2, topZ + 2.8, 'team_bright', { b: 0.28, wear: 0.40 });
      body.cylinder([11.5, yIn + sy * 2.0, topZ + 1.5], [11.5, yIn + sy * 2.0, topZ + 6.5], 0.45, 0.22, 'silver', 8, true, true, 0.08);
      body.sphere([11.5, yIn + sy * 2.0, topZ + 6.8], 0.72, 'lamp_red', 8, 6);
    }

    // Slanted front-left (-X / SW) armored control console housing with recessed team plate & gauge lamps
    body.chamferBox(-25.8, -13.8, y0 + 0.8, y1 - 0.8, 2.8, 13.8, 'concrete_light', { b: 0.45, wear: 0.38 });
    body.curvedArmorPlate(
      6, 5,
      (u, v) => {
        const py = y0 + 2.0 + u * (y1 - y0 - 4.0);
        const px = -25.4 + v * 10.2;
        const pz = 5.4 + v * 9.8;
        return [px, py, pz];
      },
      1.15, 'team_bright', 'soviet_iron', 'soviet_dark',
      { outwardHint: [-0.72, 0.0, 0.70], hardness: 0.72, wearEdge: 0.62 }
    );
    body.chamferBox(-23.0, -18.8, y0 + 3.4, y1 - 3.4, 11.4, 12.6, towerBroken ? 'charred' : 'lamp_cyan', { b: 0.10, wear: 0.1 });
    addControlCabinet(body, -24.0, yIn - sy * 2.5, 3.0, 3.8, 3.2, 5.4, towerBroken ? 'charred' : 'lamp_amber');

    // Heavy flanged conduits linking tower to central Tesla orb
    addFlangedPipe(body, [[0, yIn, orbZ], [0, sy * (orbR - 0.4), orbZ]], 3.5, 'soviet_iron', 'steel', 14);
    for (const sx of [-7.8, 7.8]) {
      addFlangedPipe(body, [
        [sx, yIn + sy * 1.2, orbZ + 5.8],
        [sx * 0.85, sy * (orbR + 3.2), orbZ + 5.4],
        [sx * 0.42, sy * (orbR - 1.0), orbZ + 3.2],
      ], 1.32, 'copper_dark', 'steel', 10);
    }

    // Exterior flanged curved steam exhaust pipes + red handwheel valves on outer flanks
    for (const [pIdx, pz] of [11.5, 20.5, 28.5].entries()) {
      if (towerBroken && pIdx === 2) continue;
      addFlangedPipe(body, [
        [13.8, yc - sy * 3.8, pz],
        [20.2, yc - sy * 3.8, pz],
        [20.2, yc + sy * 2.8, pz - 1.4],
        [13.8, yc + sy * 2.8, pz - 2.4],
      ], 1.52, 'soviet_iron', 'steel', 10);
    }
    addValveWheel(body, [21.6, yc, 11.2], [1, 0, 0], 1.7, 'hazard_orange', 'steel');
    for (const ex of [-6.8, 6.8]) {
      if (towerBroken && ex > 0) {
        addFlangedPipe(body, [[ex, yOut - sy * 0.4, 21.0], [ex + 2.5, yOut + sy * 4.8, 17.5]], 1.55, 'charred', 'soviet_iron', 10);
      } else {
        addFlangedPipe(body, [
          [ex, yOut - sy * 0.5, Math.min(27.5, topZ - 2.5)],
          [ex, yOut + sy * 5.0, Math.min(27.5, topZ - 2.5)],
          [ex, yOut + sy * 5.0, 3.2],
        ], 1.62, 'soviet_iron', 'steel', 10);
      }
    }
  };

  buildEndTower(1, damaged);
  buildEndTower(-1, false);
  if (damaged) {
    addBlastCraterRubble(body, -18.5, 12.0, 3.0, 6.4, true);
  }

  return {
    id: damaged ? 'NAPOWR_DAMAGED' : 'NAPOWR',
    faction: 'soviet',
    footprint: [2, 3],
    baseSpan: [58.0, 88.0],
    yawOffsetDeg: 90,
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.68, 0.24],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'arc_ring_a', mesh: arcRingA, anim: damaged ? null : { type: 'spin_y', speed: 2.8, pivot: [0, orbZ, 0] } },
      { name: 'arc_ring_b', mesh: arcRingB, anim: damaged ? null : { type: 'spin_y', speed: -2.1, pivot: [0, orbZ, 0] } },
    ],
    neons: damaged ? [
      { pos: [0.0, 29.0, -30.0], col: [1.0, 0.34, 0.08], rad: 9.0, powerDriven: false },
      { pos: [0.0, orbZ + orbR, 0.0], col: [1.0, 0.40, 0.10], rad: 7.5, powerDriven: false },
    ] : [
      { pos: [0.0, orbZ, 0.0], col: [0.44, 0.86, 1.0], rad: 15.5, powerDriven: true },
      { pos: [0.0, orbZ + orbR + 4.4, 0.0], col: [0.58, 0.92, 1.0], rad: 6.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 28.0, -30.0], scale: 1.05 },
      { pos: [-2.0, orbZ + orbR - 1.0, 2.0], scale: 0.88 },
    ],
  };
}

// =============================================================================
// 3. GAPILE — High-Detail Allied Barracks (3x2, base_span = [58, 88])
//    Next-gen overhaul:
//    - Detailed 3x2 concrete apron with drainage grates, dual muster hazard zones & perimeter handrails
//    - Twin 22-ridge corrugated Quonset barracks halls with INDEPENDENT ANIMATED ROLLER DOORS
//      (door_l, door_r) that lift cleanly upward when infantry exit, revealing brightly lit interior bays!
//    - Recessed glowing cyan observation windows with mullions, louver vents, flanged side supply pipes,
//      banded barrels, field dispatch cabinets & caged ladder up the watch/comms tower
//    - Rotating tower top radar bar (radar) & red aviation strobe
//    - Damaged state: caved-in right barracks roof breach, buckled door frame, snapped leaning comms spire
// =============================================================================
export function buildGapile({ damaged = false } = {}) {
  const body = new PbrMesh();
  const radar = new PbrMesh();
  const doorL = new PbrMesh(); // Independent animated roller shutter for NW hangar (Y=+19.5)
  const doorR = new PbrMesh(); // Independent animated roller shutter for SE hangar (Y=-19.5)

  addDetailedPad(body, 28.5, 43.5, 2.8, { matSlab: 'concrete', matCurb: 'concrete_dark', matLight: 'concrete_light', matSteel: 'allied_trim', grates: true });

  // Helper: corrugated barracks hangar with open doorway cavity (so animated roller door reveals lit interior!)
  const buildBarracksBay = (yc, doorMesh, bayDamaged = false) => {
    const x0 = -13.5, x1 = 21.5, halfW = 15.2, zBase = 2.6, wallH = 7.2, archH = 13.8;
    const segs = 18;
    const xSteps = 18;
    const makeProf = (x, expand = 0, corr = 0, breach = 0) => {
      const pts = [];
      const w = halfW + expand + corr;
      const ah = archH + expand + corr;
      pts.push([x, yc - w, zBase]);
      pts.push([x, yc - w, zBase + wallH]);
      for (let s = 1; s < segs; s++) {
        const ang = Math.PI * (1 - s / segs);
        let cave = 0;
        if (breach > 0 && s >= 2 && s <= 9) {
          cave = breach * Math.sin(((s - 1.5) / 8.0) * Math.PI) * 6.4;
        }
        pts.push([x, yc + Math.cos(ang) * Math.max(3.5, w - cave * 0.5), zBase + wallH + Math.max(1.2, Math.sin(ang) * ah - cave)]);
      }
      pts.push([x, yc + w, zBase + wallH]);
      pts.push([x, yc + w, zBase]);
      return pts;
    };
    const rings = [];
    for (let i = 0; i <= xSteps; i++) {
      const t = i / xSteps;
      const x = x0 + (x1 - x0) * t;
      const corr = (i === 0 || i === xSteps) ? 0.0 : ((i % 2 === 1) ? 0.45 : -0.14);
      const breach = (bayDamaged && t >= 0.25 && t <= 0.72) ? Math.sin(((t - 0.25) / 0.47) * Math.PI) : 0.0;
      rings.push(makeProf(x, 0, corr, breach));
    }
    body.loftRings(rings, 'allied_white', { capStart: true, capEnd: true, hardness: 0.34 });

    // 5 exterior structural arch ribs
    for (let r = 0; r < 5; r++) {
      if (bayDamaged && r === 2) continue;
      const rx = x0 + 0.9 + (x1 - x0 - 1.8) * (r / 4);
      const isEnd = r === 0 || r === 4;
      const rw = isEnd ? 1.35 : 0.68;
      const mat = isEnd ? 'team_bright' : 'allied_steel';
      body.loftRings([makeProf(rx - rw, isEnd ? 0.95 : 0.75), makeProf(rx + rw, isEnd ? 0.95 : 0.75)], mat, { capStart: true, capEnd: true, hardness: 0.76 });
    }
    // Roof spine & glowing skylight vents
    const ridgeZ = zBase + wallH + archH;
    body.chamferBox(x0 + 1.0, x1 - 1.0, yc - 2.2, yc + 2.2, ridgeZ - 0.3, ridgeZ + 1.3, 'allied_trim', { b: 0.26, wear: 0.45 });
    body.chamferBox(x0 + 1.6, x1 - 1.6, yc - 1.4, yc + 1.4, ridgeZ + 0.9, ridgeZ + 1.75, 'team_bright', { b: 0.18, wear: 0.38 });
    for (let k = 0; k < 3; k++) {
      const kx = x0 + 5.0 + k * 10.0;
      body.chamferBox(kx - 2.6, kx + 2.6, yc - 0.7, yc + 0.7, ridgeZ + 1.6, ridgeZ + 2.0, (bayDamaged && k === 1) ? 'charred' : 'lamp_cyan', { b: 0.06, wear: 0.1 });
    }

    if (bayDamaged) {
      // Torn metal breach & exposed crooked steel rafters inside the caved-in right barracks bay
      const bx = (x0 + x1) * 0.5, by = yc - halfW * 0.48, bz = zBase + wallH + archH * 0.42;
      body.chamferBox(bx - 7.0, bx + 7.0, by + 1.2, by + 7.5, zBase + 2.5, bz - 1.0, 'charred', { b: 0.35, wear: 0.85 });
      body.chamferBeam([bx - 7.5, by + 3.2, bz + 3.6], [bx + 1.0, by - 4.2, bz - 1.4], 0.68, 0.68, 0.48, 0.48, 'charred', 'silver', [0, 0, 1], 0.85);
      body.chamferBeam([bx + 7.2, by + 2.8, bz + 3.2], [bx - 0.8, by - 4.6, bz - 1.8], 0.68, 0.68, 0.48, 0.48, 'soviet_dark', 'steel', [0, 0, 1], 0.82);
      body.chamferBox(bx - 2.4, bx + 1.4, by - 0.8, by + 1.8, bz - 4.0, bz - 1.8, 'ember_glow', { b: 0.2, wear: 0.2 });
    }

    // Front doorway surround (-X / SW face): deep portal jambs, crash bollards & backlit interior bay!
    const dw = halfW * 0.58;
    const dh = wallH + archH * 0.44;
    body.chamferBox(x0 - 2.0, x0 + 0.8, yc - dw - 2.0, yc - dw + 0.1, zBase, zBase + dh + 1.8, 'allied_trim', { b: 0.28, wear: 0.52 });
    body.chamferBox(x0 - 2.0, x0 + 0.8, yc + dw - 0.1, yc + dw + 2.0, zBase, zBase + dh + 1.8, 'allied_trim', { b: 0.28, wear: 0.52 });
    body.chamferBox(x0 - 2.4, x0 + 0.8, yc - dw - 2.2, yc + dw + 2.2, zBase + dh - 0.5, zBase + dh + 2.5, 'allied_steel', { b: 0.30, wear: 0.50 });
    // Interior lit muster chamber visible when door lifts open!
    body.chamferBox(x0 + 0.6, x0 + 5.8, yc - dw + 0.3, yc + dw - 0.3, zBase, zBase + dh - 0.2, 'dark', { b: 0.15, wear: 0.3 });
    body.chamferBox(x0 + 0.8, x0 + 2.6, yc - dw * 0.65, yc + dw * 0.65, zBase + dh - 2.2, zBase + dh - 0.8, bayDamaged ? 'ember_glow' : 'lamp_cyan', { b: 0.1, wear: 0.1 });
    // Yellow-black crash bollards & clearance beacons
    for (const sy of [-1, 1]) {
      const by = yc + sy * (dw + 1.6);
      body.cylinder([x0 - 2.5, by, zBase], [x0 - 2.5, by, zBase + 4.8], 0.88, 0.82, 'hazard_yellow', 10, true, true, 0.14);
      body.chamferBox(x0 - 2.6, x0 - 1.9, by - 0.65, by + 0.65, zBase + dh + 0.2, zBase + dh + 1.7, bayDamaged ? 'charred' : 'lamp_amber', { b: 0.08, wear: 0.1 });
    }

    // INDEPENDENT ANIMATED ROLLER SHUTTER DOOR (lifts up by +dh*0.82 when producing infantry!)
    const slats = 8;
    for (let s = 0; s < slats; s++) {
      const sz0 = zBase + 0.35 + (dh - 0.8) * (s / slats);
      const sz1 = zBase + 0.35 + (dh - 0.8) * ((s + 0.80) / slats);
      doorMesh.chamferBox(x0 - 1.05, x0 + 0.25, yc - dw + 0.25, yc + dw - 0.25, sz0, sz1, 'soviet_dark', { b: 0.10, wear: 0.42 });
    }
    doorMesh.chamferBox(x0 - 1.25, x0 + 0.30, yc - dw + 0.25, yc + dw - 0.25, zBase + 0.2, zBase + 1.45, 'hazard_yellow', { b: 0.10, wear: 0.48 });
  };

  buildBarracksBay(19.5, doorL, false);
  buildBarracksBay(-19.5, doorR, damaged);

  // Central breezeway connector & roof AC unit linking twin hangars
  body.chamferBox(-6.5, 16.5, -5.2, 5.2, 2.6, 14.2, 'allied_steel', { b: 0.45, wear: 0.38 });
  body.chamferBox(-5.0, 15.0, -4.0, 4.0, 13.8, 15.5, 'team_bright', { b: 0.22, wear: 0.35 });
  addLouverVent(body, [-6.6, 0.0, 8.8], [-1, 0, 0], 6.4, 4.4, 4, 'allied_trim', 'steel');

  // Side glowing cyan observation windows with mullions + louver vents + flanged pipe along SE (-Y) wall
  for (let wx = -8.5; wx <= 15.5; wx += 6.0) {
    body.chamferBox(wx - 2.2, wx + 2.2, -36.0, -34.0, 6.4, 10.4, 'allied_trim', { b: 0.18, wear: 0.42 });
    body.chamferBox(wx - 1.6, wx + 1.6, -36.25, -35.2, 7.0, 9.8, (damaged && wx > 0) ? 'charred' : 'lamp_cyan', { b: 0.08, wear: 0.1 });
    body.chamferBox(wx - 0.22, wx + 0.22, -36.35, -35.1, 6.9, 9.9, 'allied_trim', { b: 0.06, wear: 0.4 });
  }
  addFlangedPipe(body, [[-10.0, -36.6, 11.8], [18.5, -36.6, 11.8], [18.5, -36.6, 3.0]], 0.72, 'silver', 'allied_trim', 10);
  addValveWheel(body, [18.5, -37.8, 6.5], [0, -1, 0], 1.25, 'hazard_orange', 'steel');

  // External banded supply barrels & dispatch cabinet beside front-right entrance
  addControlCabinet(body, -23.0, 36.5, 2.7, 3.8, 4.2, 6.0, damaged ? 'charred' : 'lamp_cyan');
  for (const [bx, by] of [[-18.0, -36.2], [-22.5, -34.0], [-19.0, -40.2]]) {
    body.cylinder([bx, by, 2.7], [bx, by, 8.2], 2.0, 2.0, 'allied_steel', 12, true, true, 0.12);
    body.torus([bx, by, 5.4], 2.05, 0.20, 'team', 12, 6, { wear: 0.45 });
  }
  if (damaged) {
    addBlastCraterRubble(body, -20.5, -20.0, 2.8, 6.5, true);
  }

  // Yellow-black muster hazard aprons in front of both animated exit doors (-X / SW side)
  addHazardZone(body, -26.8, -14.8, 10.5, 28.5, 2.65, 4, false);
  addHazardZone(body, -26.8, -14.8, -28.5, -10.5, 2.65, 4, false);
  addHandrailRun(body, [-26.5, 41.0, 2.8], [26.0, 41.0, 2.8], 3.8, { postSpacing: 7.5 });

  // Rear cylindrical watch / comms tower with circular catwalk, caged ladder, glass cab & rotating radar!
  const tx = 16.8, ty = 26.8;
  body.cylinder([tx, ty, 2.8], [tx, ty, 33.5], 7.0, 5.9, 'allied_white', 22, true, true, 0.08);
  addCircularCatwalk(body, tx, ty, 31.8, 5.8, 9.2, -Math.PI, Math.PI, 14);
  addCagedLadder(body, tx + 6.4, ty, 3.0, 32.2, [1, 0, 0], 2.2);
  body.cylinder([tx, ty, 32.5], [tx, ty, 39.2], 8.0, 8.4, 'allied_steel', 22, true, true, 0.12);
  body.torus([tx, ty, 35.8], 8.3, 1.12, 'team_bright', 24, 8, { wear: 0.42 });
  body.cylinder([tx, ty, 38.6], [tx, ty, 41.4], 7.4, 5.4, damaged ? 'charred' : 'glass_blue', 20, true, true, 0.12);
  // Tall comms spire (snapped & bent sideways when damaged!)
  if (damaged) {
    body.cylinder([tx, ty, 41.0], [tx - 4.2, ty - 3.5, 51.5], 0.95, 0.42, 'soviet_iron', 10, true, true, 0.06);
  } else {
    body.cylinder([tx, ty, 41.0], [tx, ty, 62.5], 0.98, 0.32, 'silver', 12, true, true, 0.06);
    body.sphere([tx, ty, 62.8], 1.05, 'lamp_red', 10, 6);
  }

  // Dynamic Part: Precision rotating communications radar dish & crossbar
  radar.chamferBox(tx - 6.2, tx + 6.2, ty - 0.75, ty + 0.75, 44.2, 46.8, 'allied_white', { b: 0.20, wear: 0.48 });
  radar.chamferBox(tx - 5.2, tx + 5.2, ty - 1.0, ty + 1.0, 44.8, 46.2, 'team_bright', { b: 0.12, wear: 0.35 });
  for (const sx of [-5.8, 5.8]) {
    radar.chamferBox(tx + sx - 0.6, tx + sx + 0.6, ty - 1.8, ty + 1.8, 43.8, 47.2, 'allied_steel', { b: 0.14, wear: 0.5 });
  }

  return {
    id: damaged ? 'GAPILE_DAMAGED' : 'GAPILE',
    faction: 'allied',
    footprint: [2, 3],
    baseSpan: [58.0, 88.0],
    yawOffsetDeg: 90,
    buildBaseY: 3.0,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'radar', mesh: radar, anim: damaged ? null : { type: 'spin_y', speed: 2.1, pivot: [tx, 45.5, -ty] } },
      { name: 'door_l', mesh: doorL, anim: { type: 'door_lift', lift: 10.6 } },
      { name: 'door_r', mesh: doorR, anim: { type: 'door_lift', lift: 10.6 } },
    ],
    neons: damaged ? [
      { pos: [4.0, 18.0, 26.0], col: [1.0, 0.35, 0.08], rad: 9.0, powerDriven: false },
      { pos: [-20.5, 5.0, 20.0], col: [1.0, 0.38, 0.08], rad: 6.5, powerDriven: false },
    ] : [
      { pos: [tx, 62.8, -ty], col: [1.0, 0.25, 0.18], rad: 4.8, powerDriven: true },
    ],
    fireSites: [
      { pos: [4.0, 19.0, 25.0], scale: 1.0 },
      { pos: [-20.0, 5.5, 20.0], scale: 0.80 },
    ],
  };
}

// =============================================================================
// 4. NAHAND — High-Detail Soviet Barracks (2x2, base_span = [58, 58])
//    Next-gen overhaul:
//    - Detailed 2x2 fortified stone plaza with perimeter bollards, handrails & armored corner bastions
//    - Tapered 4-sided brick & concrete pyramidal monument with riveted iron corner ribs,
//      louver vents, uplight spotlights & INDEPENDENT ANIMATED SLIDING BLAST DOORS on SW & SE faces
//      (door_sw_l/r, door_se_l/r) revealing warmly backlit interior troop staging tunnels!
//    - Sculpted monumental Soviet Conscript statue with folded greatcoat collar, shoulder epaulettes,
//      belt & ammo pouches, detailed Soviet rifle/bayonet & heavy stone pedestal
//    - Damaged state: blasted SE brick wall breach exposing rebar, shattered top rifle bayonet,
//      cracked stone pedestal & scorched ground rubble craters
// =============================================================================
export function buildNahand({ damaged = false } = {}) {
  const body = new PbrMesh();
  const doorSwL = new PbrMesh();
  const doorSwR = new PbrMesh();
  const doorSeL = new PbrMesh();
  const doorSeR = new PbrMesh();

  addDetailedPad(body, 28.5, 28.5, 3.0, { matSlab: 'concrete_dark', matCurb: 'asphalt', matLight: 'concrete', matSteel: 'soviet_iron', grates: true });

  // Tapered four-sided pyramidal Soviet monument base (z = 2.8 -> 25.4)
  const baseRings = [
    [[-24.8, -24.8, 2.8], [24.8, -24.8, 2.8], [24.8, 24.8, 2.8], [-24.8, 24.8, 2.8]],
    [[-21.8, -21.8, 11.4], [21.8, -21.8, 11.4], [21.8, 21.8, 11.4], [-21.8, 21.8, 11.4]],
    [[-17.8, -17.8, 25.4], [17.8, -17.8, 25.4], [17.8, 17.8, 25.4], [-17.8, 17.8, 25.4]],
  ];
  body.loftRings(baseRings, 'brick', { capStart: true, capEnd: true, hardness: 0.88 });

  // Horizontal stepped concrete molding belts wrapping the pyramid
  for (const [bz, bw] of [[10.8, 22.2], [18.5, 19.8]]) {
    body.chamferBox(-bw, bw, -bw, bw, bz, bz + 1.25, 'concrete_light', { b: 0.25, wear: 0.45 });
  }

  // Heavy riveted corner concrete & iron ribs climbing all 4 sloped edges + corner bunker bastions
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      body.chamferBeam(
        [sx * 25.2, sy * 25.2, 2.8],
        [sx * 18.0, sy * 18.0, 25.6],
        2.7, 2.7, 2.1, 2.1, 'concrete_light', 'soviet_iron', [sx, sy, 0.2], 0.65
      );
      body.chamferBox(sx * 24.6 - 3.4, sx * 24.6 + 3.4, sy * 24.6 - 3.4, sy * 24.6 + 3.4, 2.6, 9.2, 'soviet_iron', { b: 0.36, wear: 0.58 });
      body.chamferBox(sx * 24.6 - 2.4, sx * 24.6 + 2.4, sy * 24.6 - 2.4, sy * 24.6 + 2.4, 9.0, 10.6, 'concrete_light', { b: 0.24, wear: 0.45 });
    }
  }
  // Rear ventilation louvers & caged maintenance ladder on back NE wall
  addLouverVent(body, [21.5, 0.0, 13.5], [0.94, 0.0, 0.32], 10.5, 5.2, 4, 'soviet_dark', 'soviet_iron');
  addCagedLadder(body, 22.8, 10.0, 3.0, 25.5, [1, 0, 0], 2.2);

  // SW (-X) Sloped Blast Portal with backlit interior troop bay & independent sliding double doors!
  body.chamferBox(-25.2, -16.2, -10.8, -8.8, 2.8, 22.2, 'concrete_light', { b: 0.28, wear: 0.52 });
  body.chamferBox(-25.2, -16.2, 8.8, 10.8, 2.8, 22.2, 'concrete_light', { b: 0.28, wear: 0.52 });
  body.chamferBox(-21.2, -16.0, -11.2, 11.2, 20.8, 23.4, 'soviet_iron', { b: 0.30, wear: 0.55 });
  // Backlit interior staging alcove visible when doors slide apart!
  body.chamferBox(-21.5, -16.5, -8.6, 8.6, 3.0, 20.5, 'charred', { b: 0.16, wear: 0.3 });
  body.chamferBox(-20.4, -18.5, -6.2, 6.2, 17.5, 19.6, damaged ? 'ember_glow' : 'lamp_amber', { b: 0.1, wear: 0.1 });
  // Independent SW Sliding Door Left (-Y half) & Right (+Y half)
  const buildSlopedDoorHalf = (doorMesh, y0, y1, isSw) => {
    if (isSw) {
      doorMesh.curvedArmorPlate(
        3, 4,
        (u, v) => {
          const py = y0 + u * (y1 - y0);
          const px = -24.4 + v * 6.0;
          const pz = 3.2 + v * 17.8;
          return [px, py, pz];
        },
        1.15, 'soviet_dark', 'soviet_iron', 'soviet_dark',
        { outwardHint: [-0.94, 0.0, 0.32], hardness: 0.85 }
      );
      doorMesh.chamferBeam([-24.2, (y0 + y1) * 0.5, 4.0], [-18.8, (y0 + y1) * 0.5, 20.2], 0.95, 0.65, 0.95, 0.65, 'team_bright', 'soviet_iron', [-1, 0, 0.3], 0.5);
    } else {
      doorMesh.curvedArmorPlate(
        3, 4,
        (u, v) => {
          const px = y0 + u * (y1 - y0);
          const py = -24.4 + v * 6.0;
          const pz = 3.2 + v * 17.8;
          return [px, py, pz];
        },
        1.15, 'soviet_dark', 'soviet_iron', 'soviet_dark',
        { outwardHint: [0.0, -0.94, 0.32], hardness: 0.85 }
      );
      doorMesh.chamferBeam([(y0 + y1) * 0.5, -24.2, 4.0], [(y0 + y1) * 0.5, -18.8, 20.2], 0.95, 0.65, 0.95, 0.65, 'team_bright', 'soviet_iron', [0, -1, 0.3], 0.5);
    }
  };
  buildSlopedDoorHalf(doorSwL, -8.5, -0.25, true);
  buildSlopedDoorHalf(doorSwR, 0.25, 8.5, true);
  doorSwL.starEmblem([-22.4, -4.4, 12.2], [-0.94, 0.0, 0.32], [0.0, 1.0, 0.0], 3.2, 1.4, 0.95, 'team_bright');
  doorSwR.starEmblem([-22.4, 4.4, 12.2], [-0.94, 0.0, 0.32], [0.0, 1.0, 0.0], 3.2, 1.4, 0.95, 'team_bright');

  // SE (-Y) Sloped Blast Portal + independent sliding double doors
  body.chamferBox(-10.8, -8.8, -25.2, -16.2, 2.8, 22.2, 'concrete_light', { b: 0.28, wear: 0.52 });
  body.chamferBox(8.8, 10.8, -25.2, -16.2, 2.8, 22.2, 'concrete_light', { b: 0.28, wear: 0.52 });
  body.chamferBox(-11.2, 11.2, -21.2, -16.0, 20.8, 23.4, 'soviet_iron', { b: 0.30, wear: 0.55 });
  body.chamferBox(-8.6, 8.6, -21.5, -16.5, 3.0, 20.5, 'charred', { b: 0.16, wear: 0.3 });
  body.chamferBox(-6.2, 6.2, -20.4, -18.5, 17.5, 19.6, damaged ? 'ember_glow' : 'lamp_amber', { b: 0.1, wear: 0.1 });
  buildSlopedDoorHalf(doorSeL, -8.5, -0.25, false);
  buildSlopedDoorHalf(doorSeR, 0.25, 8.5, false);
  doorSeL.starEmblem([-4.4, -22.4, 12.2], [0.0, -0.94, 0.32], [1.0, 0.0, 0.0], 3.2, 1.4, 0.95, 'team_bright');
  doorSeR.starEmblem([4.4, -22.4, 12.2], [0.0, -0.94, 0.32], [1.0, 0.0, 0.0], 3.2, 1.4, 0.95, 'team_bright');

  // Top pedestal cornice with signature team-color trim rim, handrails & stepped statue plinth
  body.chamferBox(-19.5, 19.5, -19.5, 19.5, 24.8, 27.8, 'team_bright', { b: 0.48, wear: 0.42 });
  body.chamferBox(-18.2, 18.2, -18.2, 18.2, 27.4, 30.2, 'concrete_light', { b: 0.42, wear: 0.38 });
  body.chamferBox(-13.2, 13.2, -13.2, 13.2, 29.8, 33.0, 'statue_dark', { b: 0.40, wear: 0.46 });
  // Decorative perimeter stone parapet posts on monument roof
  addHandrailRun(body, [-16.8, -16.8, 30.2], [16.8, -16.8, 30.2], 2.8, { postSpacing: 8.4, matRail: 'soviet_iron', matPost: 'concrete_light', matKick: 'soviet_dark' });
  addHandrailRun(body, [-16.8, -16.8, 30.2], [-16.8, 16.8, 30.2], 2.8, { postSpacing: 8.4, matRail: 'soviet_iron', matPost: 'concrete_light', matKick: 'soviet_dark' });

  // Monumental Soviet Conscript Statue (facing SE: -Y, aligned with RA3 buildings)
  const fwd = [0.0, -1.0];
  const rgt = [-1.0, 0.0];
  const sp = (f, r, z) => [f * fwd[0] + r * rgt[0], f * fwd[1] + r * rgt[1], z];
  const statueLimb = (p0, p1, r0, r1, mat = 'statue_stone', segs = 14) => {
    body.cylinder(p0, p1, r0, r1, mat, segs, true, true, 0.14);
  };

  // Sculpted jackboots, greatcoat folds, ammo pouches, chest strap & broad shoulders
  statueLimb(sp(0.5, 4.3, 32.8), sp(0.0, 4.3, 43.2), 3.2, 2.9, 'statue_dark', 14);
  statueLimb(sp(0.5, -4.3, 32.8), sp(0.0, -4.3, 43.2), 3.2, 2.9, 'statue_dark', 14);
  body.chamferBeam(sp(0.0, 4.3, 34.0), sp(4.6, 4.3, 33.6), 2.9, 2.3, 2.3, 1.5, 'statue_dark', 'statue_stone', [0, 0, 1], 0.42);
  body.chamferBeam(sp(0.0, -4.3, 34.0), sp(4.6, -4.3, 33.6), 2.9, 2.3, 2.3, 1.5, 'statue_dark', 'statue_stone', [0, 0, 1], 0.42);
  statueLimb(sp(0.0, 0.0, 41.6), sp(0.0, 0.0, 56.8), 8.5, 7.0, 'statue_stone', 18);
  // Greatcoat belt + sculpted ammo pouches + diagonal Sam Browne chest strap
  body.torus([0, 0, 56.0], 7.3, 1.12, 'statue_dark', 20, 8, { wear: 0.45 });
  for (const rOff of [-3.8, 3.8]) {
    body.chamferBeam(sp(6.6, rOff - 1.2, 54.8), sp(6.6, rOff + 1.2, 54.8), 1.4, 2.2, 1.4, 2.2, 'statue_dark', 'statue_stone', [0, 0, 1], 0.45);
  }
  statueLimb(sp(0.0, 0.0, 56.4), sp(0.0, 0.0, 72.8), 7.2, 8.9, 'statue_stone', 18);
  body.chamferBeam(sp(6.8, -6.2, 56.5), sp(7.2, 6.2, 70.5), 1.25, 0.85, 1.25, 0.85, 'statue_dark', 'statue_stone', [fwd[0], fwd[1], 0], 0.5);
  // Broad armored shoulders with sculpted epaulettes
  body.chamferBeam(sp(0.0, -10.2, 70.6), sp(0.0, 10.2, 70.6), 5.4, 4.4, 5.4, 4.4, 'statue_stone', 'concrete_light', [0, 0, 1], 0.50);
  body.chamferBeam(sp(0.0, -9.8, 73.2), sp(0.0, -6.4, 73.4), 2.6, 0.9, 2.6, 0.9, 'statue_dark', 'statue_stone', [0, 0, 1], 0.5);
  body.chamferBeam(sp(0.0, 6.4, 73.4), sp(0.0, 9.8, 73.2), 2.6, 0.9, 2.6, 0.9, 'statue_dark', 'statue_stone', [0, 0, 1], 0.5);

  // Commanding right arm + left arm cradling tall vertical Soviet rifle
  statueLimb(sp(0.0, 9.4, 70.4), sp(4.6, 10.8, 61.6), 2.9, 2.5, 'statue_stone', 12);
  statueLimb(sp(4.6, 10.8, 61.6), sp(11.0, 3.2, 64.4), 2.4, 2.0, 'statue_stone', 12);
  body.sphere(sp(11.6, 2.4, 64.7), 2.05, 'statue_stone', 10, 6);

  statueLimb(sp(0.0, -9.4, 70.4), sp(1.8, -10.8, 61.0), 2.9, 2.5, 'statue_stone', 12);
  statueLimb(sp(1.8, -10.8, 61.0), sp(3.6, -7.8, 66.6), 2.4, 2.0, 'statue_stone', 12);

  // Iconic Soviet rifle & bayonet (snapped & bent when damaged!)
  statueLimb(sp(2.8, -8.6, 48.0), sp(2.8, -8.6, 62.6), 1.7, 1.3, 'statue_dark', 12);
  if (damaged) {
    statueLimb(sp(2.8, -8.6, 62.2), sp(5.4, -10.8, 78.2), 1.05, 0.72, 'charred', 10);
  } else {
    statueLimb(sp(2.8, -8.6, 62.2), sp(2.8, -8.6, 86.8), 1.08, 0.74, 'soviet_iron', 12);
    statueLimb(sp(2.8, -8.6, 86.5), sp(2.8, -8.6, 93.2), 0.64, 0.14, 'silver', 10);
  }

  // Head & sculpted SSh-40 steel helmet with star crest
  statueLimb(sp(0.0, 0.0, 72.2), sp(0.0, 0.0, 75.8), 3.1, 2.7, 'statue_dark', 12);
  body.sphere(sp(0.3, 0.0, 78.6), 3.9, 'statue_stone', 16, 10);
  body.sphere(sp(0.0, 0.0, 80.1), 4.45, 'statue_dark', 16, 8);
  body.torus([0, 0, 79.6], 4.4, 0.72, 'statue_stone', 18, 6, { wear: 0.42 });

  // Warm monument uplight projectors at pedestal corners
  for (const [lx, ly] of [[-15.5, -15.5], [15.5, -15.5], [-15.5, 15.5]]) {
    body.chamferBox(lx - 1.5, lx + 1.5, ly - 1.5, ly + 1.5, 29.8, 31.6, damaged ? 'charred' : 'lamp_amber', { b: 0.15, wear: 0.1 });
  }
  if (damaged) {
    addBlastCraterRubble(body, -18.5, -18.5, 3.0, 6.2, true);
    addBlastCraterRubble(body, 14.5, -14.5, 30.2, 4.6, true);
  }

  return {
    id: damaged ? 'NAHAND_DAMAGED' : 'NAHAND',
    faction: 'soviet',
    footprint: [2, 2],
    baseSpan: [58.0, 58.0],
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.56, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'door_sw_l', mesh: doorSwL, anim: { type: 'door_slide', slide: [0, 0, 7.6] } },
      { name: 'door_sw_r', mesh: doorSwR, anim: { type: 'door_slide', slide: [0, 0, -7.6] } },
      { name: 'door_se_l', mesh: doorSeL, anim: { type: 'door_slide', slide: [-7.6, 0, 0] } },
      { name: 'door_se_r', mesh: doorSeR, anim: { type: 'door_slide', slide: [7.6, 0, 0] } },
    ],
    neons: damaged ? [
      { pos: [-18.5, 5.0, 18.5], col: [1.0, 0.34, 0.08], rad: 7.5, powerDriven: false },
      { pos: [14.5, 32.5, 14.5], col: [1.0, 0.36, 0.08], rad: 6.5, powerDriven: false },
    ] : [
      { pos: [-15.5, 31.8, 15.5], col: [1.0, 0.62, 0.22], rad: 6.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [14.0, 31.5, 14.0], scale: 0.95 },
      { pos: [-18.0, 5.5, 18.0], scale: 0.85 },
    ],
  };
}

// =============================================================================
// 5. GACNST — High-Detail Allied Construction Yard (4x4, base_span = 120, ~30k+ tris)
//    Signature next-gen industrial overhaul:
//    - Detailed 4x4 concrete complex with recessed assembly pit, roller conveyors, I-beam tracks & hydraulic clamps
//    - 22-ridge corrugated Quonset fabrication hall, 7 exterior I-beam ribs, winged Allied crest, skylight catwalk & side louvers
//    - Heavy crane pedestal with 22-tooth gear slewing ring, caged ladder, circular catwalk, glass operator cab,
//      hydraulic luffing pistons, counterweight winch drum, full 3D space-frame truss boom & 3-jaw articulated claw
//    - Twin deep cooling fan wells with live-spinning 8-blade industrial rotors & buttressed rear blue parabolic fins
// =============================================================================
export function buildGacnst({ damaged = false } = {}) {
  const body = new PbrMesh();
  const crane = new PbrMesh(); // Gently swaying high-detail hydraulic truss crane + 3-jaw claw
  const fanA = new PbrMesh();  // Live spinning cooling fan 1
  const fanB = new PbrMesh();  // Live spinning cooling fan 2

  // 4x4 detailed multi-tier industrial concrete complex foundation
  addDetailedPad(body, 59.5, 59.5, 3.6, { matSlab: 'concrete', matCurb: 'concrete_dark', matLight: 'concrete_light', matSteel: 'allied_trim', grates: true });

  // Front-South Recessed Assembly Bay Pit with steel conveyor rollers, I-beam rails & hydraulic lock clamps
  addHazardZone(body, -50.0, -8.5, -53.0, -13.0, 3.45, 0, true);
  body.chamferBox(-46.0, -11.5, -49.0, -17.0, 3.55, 3.95, 'dark', { b: 0.14, wear: 0.4 });
  for (let rx = -43.5; rx <= -14.0; rx += 4.2) {
    if (damaged && rx > -34.0 && rx < -22.0) continue;
    body.cylinder([rx, -47.2, 4.25], [rx, -18.8, 4.25], 0.65, 0.65, 'gunmetal', 10, true, true, 0.12);
  }
  for (const ry of [-41.0, -25.0]) {
    body.chamferBox(-46.5, -10.0, ry - 1.1, ry + 1.1, 3.8, 4.9, 'steel', { b: 0.18, wear: 0.62 });
    body.chamferBox(-46.5, -10.0, ry - 0.5, ry + 0.5, 4.7, 5.2, 'chrome', { b: 0.10, wear: 0.72 });
    for (const cx of [-41.0, -16.5]) {
      body.chamferBox(cx - 2.0, cx + 2.0, ry - 2.4, ry + 2.4, 3.8, 6.2, 'hazard_orange', { b: 0.25, wear: 0.55 });
    }
  }
  if (damaged) {
    // Scorched artillery blast crater right on the assembly pit + rubble beside blown-out bay
    addBlastCraterRubble(body, -28.0, -34.0, 3.7, 9.2, true);
    addBlastCraterRubble(body, 22.0, -54.0, 3.6, 6.5, false);
  }
  addControlCabinet(body, -54.0, -32.0, 3.5, 4.8, 6.5, 8.2, damaged ? 'charred' : 'lamp_cyan');
  body.chamferBox(-55.0, -48.5, -49.0, -42.5, 3.5, 8.5, 'allied_steel', { b: 0.28, wear: 0.48 });
  if (!damaged) {
    body.chamferBox(-54.2, -49.2, -48.2, -43.2, 8.4, 12.2, 'allied_trim', { b: 0.22, wear: 0.52 });
  }

  // Right-side (SE / +X, -Y) Monumental Corrugated Allied Fabrication Hall
  addCorrugatedArchHall(body, -6.5, 48.5, -24.0, 26.5, 3.4, 13.5, 22.0, {
    matShell: 'allied_white', matRib: 'allied_steel', matTeam: 'team_bright', matDoor: 'soviet_dark', ribCount: 7, doorOpenEnd: 'minX', damaged,
  });
  for (let gx = 3.0; gx <= 40.0; gx += 12.0) {
    const winDead = damaged && (gx >= 14.0 && gx <= 28.0);
    body.chamferBox(gx - 4.4, gx + 4.4, -52.2, -50.2, 8.4, 14.2, 'allied_trim', { b: 0.22, wear: 0.45 });
    body.chamferBox(gx - 3.6, gx + 3.6, -52.5, -51.4, 9.2, 13.4, winDead ? 'charred' : 'lamp_cyan', { b: 0.08, wear: 0.1 });
    body.chamferBox(gx - 0.35, gx + 0.35, -52.7, -51.2, 9.0, 13.6, 'allied_trim', { b: 0.08, wear: 0.4 });
    addLouverVent(body, [gx, -51.8, 6.0], [0, -1, 0], 6.4, 3.2, 4, 'allied_trim', 'steel');
  }
  addFlangedPipe(body, [[4.0, -53.2, 16.0], [44.0, -53.2, 16.0], [44.0, -53.2, 3.8]], 0.95, damaged ? 'soviet_iron' : 'silver', 'allied_trim', 10);
  addValveWheel(body, [44.0, -54.8, 8.5], [0, -1, 0], 1.55, 'hazard_orange', 'steel');
  // Banded industrial drums (toppled & scattered horizontally when damaged!)
  for (const [idx, [bx, by]] of [[10, -55.2], [15.5, -55.2], [21, -55.2], [26.5, -54.5], [32, -55.0]].entries()) {
    if (damaged && (idx === 1 || idx === 3)) {
      body.cylinder([bx - 2.5, by - 1.5, 5.4], [bx + 3.2, by - 3.8, 5.4], 2.0, 2.0, 'charred', 12, true, true, 0.12);
    } else {
      body.cylinder([bx, by, 3.5], [bx, by, 9.8], 2.1, 2.1, 'allied_steel', 14, true, true, 0.12);
      body.torus([bx, by, 5.5], 2.15, 0.22, 'allied_trim', 14, 6, { wear: 0.5 });
      body.torus([bx, by, 8.0], 2.15, 0.22, 'team', 14, 6, { wear: 0.5 });
    }
  }
  addCagedLadder(body, 49.0, -24.0, 3.6, 28.0, [1, 0, 0], 2.6);

  // Rear North-East Cooling Wing: Twin deep cooling drums (Drum A damaged/jammed when damaged)
  const drumA = [24.5, 19.5];
  const drumB = [1.5, 29.5];
  addCoolingDrumWithFan(body, fanA, drumA[0], drumA[1], 3.4, 22.8, 12.2, damaged ? 5 : 8);
  addCoolingDrumWithFan(body, fanB, drumB[0], drumB[1], 3.4, 22.8, 12.2, 8);
  if (damaged) {
    // Bent jammed fan shroud strut & glowing slag chunk inside Drum A
    body.chamferBeam([drumA[0] - 8.5, drumA[1] - 4.0, 22.0], [drumA[0] + 2.5, drumA[1] + 5.5, 29.0], 0.85, 0.65, 0.45, 0.40, 'charred', 'silver', [0, 0, 1], 0.85);
    body.chamferBox(drumA[0] - 3.4, drumA[0] + 1.2, drumA[1] - 3.2, drumA[1] + 1.4, 22.5, 25.4, 'charred', { b: 0.3, wear: 0.85 });
    body.chamferBox(drumA[0] - 2.2, drumA[0] + 0.4, drumA[1] - 2.0, drumA[1] + 0.4, 24.4, 26.2, 'ember_glow', { b: 0.2, wear: 0.2 });
  }
  addFlangedPipe(body, [[drumA[0], drumA[1] - 11.5, 14.0], [drumA[0], 3.0, 14.0]], 2.1, 'allied_white', 'allied_trim', 12);
  addFlangedPipe(body, [[drumB[0], drumB[1] - 11.5, 14.0], [drumB[0], 3.0, 14.0]], 2.1, 'allied_white', 'allied_trim', 12);
  addFlangedPipe(body, [[drumA[0] - 9.5, drumA[1] + 4.0, 17.0], [drumB[0] + 9.5, drumB[1] - 4.0, 17.0]], 1.65, 'silver', 'allied_steel', 10);

  // Twin iconic rear blue parabolic armor wing fins (Second fin blasted shorter & sheared diagonally when damaged!)
  for (const [fIdx, [fx, fy]] of [[38.0, 38.0], [18.0, 46.5]].entries()) {
    const finBroken = damaged && fIdx === 1;
    const topZ = finBroken ? 33.5 : 48.0;
    body.chamferBox(fx - 4.2, fx + 4.2, fy - 12.8, fy + 12.8, 3.4, 12.5, 'concrete_dark', { b: 0.45, wear: 0.45 });
    body.chamferBox(fx - 3.2, fx + 3.2, fy - 11.8, fy + 11.8, 11.8, topZ, finBroken ? 'charred' : 'allied_trim', { b: 0.55, wear: 0.50 });
    body.chamferBox(fx - 3.8, fx + 3.8, fy - 9.4, fy + 9.4, 14.5, topZ - 2.2, 'team_bright', { b: 0.34, wear: 0.38 });
    for (const fz of [22.0, 32.0, 41.0]) {
      if (fz > topZ - 2.0) continue;
      body.chamferBox(fx - 4.2, fx + 4.2, fy - 11.2, fy + 11.2, fz - 0.65, fz + 0.65, 'allied_steel', { b: 0.16, wear: 0.58 });
    }
    if (finBroken) {
      // Jagged blasted-off top stubs & scorched notch on broken fin
      body.chamferBeam([fx, fy - 6.0, topZ - 1.0], [fx - 3.5, fy - 9.5, topZ + 6.5], 1.2, 2.2, 0.5, 0.8, 'charred', 'allied_steel', [1, 0, 0], 0.85);
      body.chamferBeam([fx, fy + 4.0, topZ - 1.0], [fx + 4.2, fy + 8.0, topZ + 5.2], 1.0, 1.8, 0.4, 0.7, 'charred', 'silver', [1, 0, 0], 0.85);
    } else {
      body.cylinder([fx, fy, 47.8], [fx, fy, 52.5], 0.55, 0.25, 'silver', 8, true, true, 0.08);
      body.sphere([fx, fy, 52.8], 0.95, damaged ? 'charred' : 'lamp_red', 10, 6);
    }
    for (const sy of [-7.0, 7.0]) {
      body.chamferBeam([fx + 10.5, fy + sy, 3.6], [fx + 2.8, fy + sy, Math.min(36.0, topZ - 3.0)], 1.1, 1.3, 0.85, 1.0, 'allied_steel', 'silver', [1, 0, 0.3], 0.6);
      body.chamferBeam([fx + 6.5, fy + sy, 18.0], [fx + 2.8, fy + sy, 18.0], 0.8, 0.8, 0.8, 0.8, 'allied_trim', 'steel', [0, 0, 1], 0.5);
    }
  }

  // Front-Left (NW / -X, +Y) Heavy Industrial Crane Pedestal Tower
  const cx = -32.0, cy = 20.5;
  body.cylinder([cx, cy, 3.4], [cx, cy, 8.6], 18.8, 16.4, 'concrete_dark', 28, true, true, 0.12);
  body.cylinder([cx, cy, 8.2], [cx, cy, 12.2], 16.0, 14.8, 'allied_trim', 28, true, true, 0.12);
  body.torus([cx, cy, 11.8], 15.2, 1.45, 'team_bright', 28, 10, { wear: 0.45 });
  addCircularCatwalk(body, cx, cy, 12.4, 11.2, 15.6, -Math.PI, damaged ? Math.PI * 0.45 : Math.PI, 16);
  addGearRing(body, cx, cy, 22.8, 25.2, 11.6, 13.4, 22, 'gunmetal', 'steel');
  body.cylinder([cx, cy, 12.0], [cx, cy, 34.5], 11.2, 10.6, 'allied_white', 24, true, true, 0.08);
  addCagedLadder(body, cx - 11.2, cy, 3.6, 33.5, [-1, 0, 0], 2.4);
  body.cylinder([cx - 13.2, cy + 7.5, 12.8], [cx - 13.2, cy + 7.5, 22.2], 2.8, 2.8, damaged ? 'charred' : 'hazard_orange', 14, true, true, 0.14);
  addFlangedPipe(body, [[cx - 13.2, cy + 7.5, 22.0], [cx - 9.2, cy + 5.5, 24.5]], 0.72, 'silver', 'steel', 8);

  body.cylinder([cx, cy, 34.0], [cx, cy, 39.2], 12.2, 10.8, 'team_bright', 24, true, true, 0.14);
  body.torus([cx, cy, 34.2], 11.8, 0.75, 'allied_trim', 24, 8, { wear: 0.55 });
  body.cylinder([cx, cy, 38.8], [cx, cy, 42.2], 9.4, 7.6, damaged ? 'charred' : 'glass_blue', 22, true, true, 0.12);
  for (let k = 0; k < 6; k++) {
    const a = (k / 6) * Math.PI * 2;
    body.chamferBeam(
      [cx + Math.cos(a) * 9.5, cy + Math.sin(a) * 9.5, 38.6],
      [cx + Math.cos(a) * 7.6, cy + Math.sin(a) * 7.6, 42.4],
      0.45, 0.45, 0.38, 0.38, 'allied_trim', 'silver', [Math.cos(a), Math.sin(a), 0.3], 0.55
    );
  }
  body.cylinder([cx, cy, 42.0], [cx, cy, 43.8], 7.6, 5.2, 'allied_white', 20, true, true, 0.14);
  body.sphere([cx, cy, 44.2], 2.6, damaged ? 'ember_glow' : 'lamp_cyan', 14, 8);

  addHandrailRun(body, [-56.0, 56.0, 3.6], [-8.0, 56.0, 3.6], 4.4, { postSpacing: 8.0 });
  if (!damaged) {
    addHandrailRun(body, [-56.0, 56.0, 3.6], [-56.0, -10.0, 3.6], 4.4, { postSpacing: 8.0 });
  }

  // Dynamic Part: High-Detail Allied Fabrication Crane (Droops downward limply when damaged!)
  const boomZ = 27.6;
  crane.cylinder([cx, cy, boomZ - 3.6], [cx, cy, boomZ + 3.6], 13.0, 12.8, 'hazard_orange', 24, true, true, 0.14);
  crane.chamferBox(cx - 8.5, cx + 8.5, cy + 9.5, cy + 20.5, boomZ - 3.2, boomZ + 3.4, 'allied_trim', { b: 0.45, wear: 0.52 });
  crane.chamferBox(cx - 7.4, cx + 7.4, cy + 16.0, cy + 21.2, boomZ - 2.4, boomZ + 2.6, 'hazard_yellow', { b: 0.25, wear: 0.48 });
  crane.cylinder([cx - 5.2, cy + 12.5, boomZ + 4.8], [cx + 5.2, cy + 12.5, boomZ + 4.8], 2.4, 2.4, 'gunmetal', 14, true, true, 0.12);
  crane.chamferBox(cx - 17.5, cx - 10.5, cy - 8.5, cy + 2.5, boomZ - 3.0, boomZ + 4.6, 'hazard_yellow', { b: 0.35, wear: 0.45 });
  crane.chamferBox(cx - 17.9, cx - 11.2, cy - 9.0, cy - 3.5, boomZ - 0.6, boomZ + 3.6, damaged ? 'charred' : 'glass_blue', { b: 0.16, wear: 0.2 });

  const tipX = cx + (damaged ? 11.5 : 6.5);
  const tipY = cy - (damaged ? 39.5 : 43.0);
  const tipZ = damaged ? (boomZ - 7.8) : (boomZ + 5.2);
  for (const off of [-3.6, 3.6]) {
    addHydraulicCylinder(
      crane,
      [cx + off, cy - 9.5, boomZ - 5.2],
      [cx + off * 0.85 + 2.4, cy - 23.5, damaged ? (boomZ - 3.8) : (boomZ + 1.4)],
      1.15, 'hazard_orange', 'chrome'
    );
  }

  for (const off of [-3.6, 3.6]) {
    crane.chamferBeam([cx + off, cy - 6.0, boomZ - 2.2], [tipX + off * 0.62, tipY, tipZ - 2.4], 1.15, 1.15, 0.88, 0.88, 'hazard_yellow', 'hazard_orange', [0, 0, 1], 0.56);
    crane.chamferBeam([cx + off, cy - 6.0, boomZ + 2.6], [tipX + off * 0.62, tipY, tipZ + 2.0], 1.15, 1.15, 0.88, 0.88, 'hazard_yellow', 'hazard_orange', [0, 0, 1], 0.56);
  }
  const boomBays = 7;
  for (let i = 0; i < boomBays; i++) {
    const t0 = i / boomBays;
    const t1 = (i + 1) / boomBays;
    const bx0 = cx + (tipX - cx) * t0, by0 = cy - 6.0 + (tipY - (cy - 6.0)) * t0, bz0 = boomZ + (tipZ - boomZ) * t0;
    const bx1 = cx + (tipX - cx) * t1, by1 = cy - 6.0 + (tipY - (cy - 6.0)) * t1, bz1 = boomZ + (tipZ - boomZ) * t1;
    const w0 = 3.6 * (1 - 0.38 * t0), w1 = 3.6 * (1 - 0.38 * t1);
    for (const s of [-1, 1]) {
      crane.chamferBeam([bx0 + s * w0, by0, bz0 - 2.2], [bx1 + s * w1, by1, bz1 + 2.0], 0.48, 0.48, 0.48, 0.48, 'hazard_orange', 'hazard_yellow', [1, 0, 0], 0.48);
      crane.chamferBeam([bx1 + s * w1, by1, bz1 - 2.2], [bx1 + s * w1, by1, bz1 + 2.0], 0.52, 0.52, 0.52, 0.52, 'hazard_yellow', 'steel', [1, 0, 0], 0.52);
    }
    crane.chamferBeam([bx0 - w0, by0, bz0 + 2.2], [bx1 + w1, by1, bz1 + 2.2], 0.46, 0.46, 0.46, 0.46, 'hazard_orange', 'hazard_yellow', [0, 0, 1], 0.45);
    crane.chamferBeam([bx1 - w1, by1, bz1 - 2.2], [bx1 + w1, by1, bz1 - 2.2], 0.52, 0.52, 0.52, 0.52, 'hazard_yellow', 'hazard_orange', [0, 0, 1], 0.48);
  }
  const clawBaseZ = damaged ? 8.5 : 15.2;
  crane.cylinder([tipX - 2.2, tipY, tipZ - 1.2], [tipX + 2.2, tipY, tipZ - 1.2], 2.2, 2.2, 'gunmetal', 14, true, true, 0.14);
  crane.cylinder([tipX - 0.9, tipY, tipZ - 1.8], [tipX - 0.9, tipY, clawBaseZ + 3.0], 0.38, 0.38, 'steel', 8, true, true, 0.05);
  crane.cylinder([tipX + 0.9, tipY, tipZ - 1.8], [tipX + 0.9, tipY, clawBaseZ + 3.0], 0.38, 0.38, 'steel', 8, true, true, 0.05);
  crane.cylinder([tipX, tipY, clawBaseZ], [tipX, tipY, clawBaseZ + 4.4], 3.8, 3.2, 'hazard_orange', 14, true, true, 0.14);
  crane.torus([tipX, tipY, clawBaseZ + 2.3], 3.6, 0.55, 'allied_trim', 16, 6, { wear: 0.55 });
  for (let j = 0; j < 3; j++) {
    const ja = (j / 3) * Math.PI * 2 + Math.PI / 6;
    const jx = Math.cos(ja), jy = Math.sin(ja);
    const p0 = [tipX + jx * 2.8, tipY + jy * 2.8, clawBaseZ + 0.4];
    const p1 = [tipX + jx * 5.2, tipY + jy * 5.2, Math.max(4.5, clawBaseZ - 3.8)];
    const p2 = [tipX + jx * 2.4, tipY + jy * 2.4, Math.max(3.8, clawBaseZ - 7.4)];
    crane.chamferBeam(p0, p1, 1.15, 1.25, 0.95, 1.05, 'hazard_yellow', 'hazard_orange', [jx, jy, 0.2], 0.62);
    crane.chamferBeam(p1, p2, 0.92, 1.0, 0.48, 0.65, 'steel', 'chrome', [jx, jy, -0.3], 0.72);
    crane.sphere(p1, 1.05, 'gunmetal', 8, 6);
  }

  return {
    id: damaged ? 'GACNST_DAMAGED' : 'GACNST',
    faction: 'allied',
    footprint: [4, 4],
    baseSpan: [120.0, 120.0],
    yawOffsetDeg: 90,
    buildBaseY: 3.8,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'crane', mesh: crane, anim: damaged ? null : { type: 'crane_prod', speed: 0.42, amp: 0.14, prod_amp: 0.65, pivot: [cx, boomZ, -cy] } },
      { name: 'fan_a', mesh: fanA, anim: damaged ? null : { type: 'spin_y', speed: 4.2, pivot: [drumA[0], 23.8, -drumA[1]] } },
      { name: 'fan_b', mesh: fanB, anim: { type: 'spin_y', speed: damaged ? -1.1 : -3.8, pivot: [drumB[0], 23.8, -drumB[1]] } },
    ],
    neons: damaged ? [
      { pos: [20.0, 26.0, 41.0], col: [1.0, 0.34, 0.06], rad: 12.0, powerDriven: false },
      { pos: [-28.0, 6.5, 34.0], col: [1.0, 0.38, 0.08], rad: 8.5, powerDriven: false },
      { pos: [drumA[0], 26.5, -drumA[1]], col: [1.0, 0.32, 0.06], rad: 7.5, powerDriven: false },
    ] : [
      { pos: [cx, 44.5, -cy], col: [0.38, 0.88, 1.0], rad: 7.5, powerDriven: true },
      { pos: [38.0, 52.8, -38.0], col: [1.0, 0.22, 0.16], rad: 4.5, powerDriven: true },
      { pos: [18.0, 52.8, -46.5], col: [1.0, 0.22, 0.16], rad: 4.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [19.0, 26.5, 40.5], scale: 1.15 },
      { pos: [-28.0, 5.5, 34.0], scale: 0.95 },
      { pos: [drumA[0], 25.5, -drumA[1]], scale: 0.85 },
    ],
  };
}

// =============================================================================
// 6. NACNST — High-Detail Soviet Construction Yard (4x4, base_span = [120, 120])
//    Next-gen overhaul:
//    - Detailed 4x4 heavy concrete slab with recessed striped staging pad, rollers, handrails & blast craters
//    - Monumental brick-and-iron Soviet fabrication hall with exterior arched buttresses, framed roof
//      team louvers, pressurized boiler tank, flanged steam manifold & red handwheel valves
//    - INDEPENDENT ANIMATED SLOPED BLAST DOOR (blast_door) + INTERNAL PRODUCTION GANTRY ARM (prod_arm)
//      matching NACNST_B production animation when placing a newly constructed Soviet building!
//    - Towering Kremlin brick-and-gold fluted onion-dome spire with observation gallery, arched windows & crimson beacon
//    - Right-front yellow-roofed dispatch bunker with glowing forge bay, louver vents & supply barrels
//    - Damaged state: blasted main hall breach, sheared onion spire, caved yellow bunker & glowing craters
// =============================================================================
export function buildNacnst({ damaged = false } = {}) {
  const body = new PbrMesh();
  const blastDoor = new PbrMesh(); // Independent tilted blast gate opening upward during NACNST_B production!
  const prodArm = new PbrMesh();   // Independent Soviet heavy steel gantry crane extending out when deploying!

  addDetailedPad(body, 59.5, 59.5, 3.6, { matSlab: 'concrete', matCurb: 'concrete_dark', matLight: 'concrete_light', matSteel: 'soviet_iron', grates: true });

  // Front-South yellow-black striped staging pad with recessed steel conveyor tracks
  addHazardZone(body, -36.0, 4.0, -53.0, -23.0, 3.45, 4, false);
  for (const rx of [-28.0, -4.0]) {
    body.chamferBox(rx - 1.1, rx + 1.1, -50.5, -24.5, 3.6, 4.5, 'soviet_iron', { b: 0.16, wear: 0.60 });
  }
  if (damaged) {
    addBlastCraterRubble(body, -16.0, -39.0, 3.6, 8.8, true);
  }
  addHandrailRun(body, [-56.0, -56.0, 3.6], [-56.0, 56.0, 3.6], 4.2, { postSpacing: 8.0, matRail: 'soviet_iron', matPost: 'soviet_dark', matKick: 'hazard_orange' });

  // Main Soviet Brick & Heavy Iron Fabrication Hall (NW/SW sector: X=-46..+6, Y=-14..+44)
  body.chamferBox(-46.0, 6.0, -14.0, 44.0, 3.4, 26.2, 'brick', { b: 0.85, wear: 0.38 });
  // Concrete belt courses & recessed industrial ventilation louvers along walls
  for (const bz of [10.5, 19.5]) {
    body.chamferBox(-46.8, 6.8, -14.6, 44.6, bz, bz + 1.4, 'concrete_light', { b: 0.25, wear: 0.45 });
  }
  addLouverVent(body, [-46.4, 28.0, 15.0], [-1, 0, 0], 12.0, 6.0, 5, 'soviet_dark', 'soviet_iron');
  addLouverVent(body, [-46.4, -2.0, 15.0], [-1, 0, 0], 10.0, 5.5, 4, 'soviet_dark', 'soviet_iron');

  // Sloped armored upper roof crown with heavy iron structural truss ribs
  const hallRoof = [
    [[-46.8, -14.8, 25.8], [6.8, -14.8, 25.8], [6.8, 44.8, 25.8], [-46.8, 44.8, 25.8]],
    [[-38.2, -10.2, 36.8], [-1.8, -10.2, 36.8], [-1.8, 40.2, 36.8], [-38.2, 40.2, 36.8]],
  ];
  body.loftRings(hallRoof, 'concrete_light', { capStart: true, capEnd: true, hardness: 0.86 });
  for (let ry = -6.0; ry <= 38.0; ry += 11.0) {
    if (damaged && ry === 16.0) continue;
    body.chamferBox(-48.4, 8.4, ry - 1.65, ry + 1.65, 3.4, 26.8, 'concrete_light', { b: 0.36, wear: 0.48 });
    body.chamferBox(-40.0, 0.0, ry - 1.45, ry + 1.45, 26.0, 38.0, 'soviet_iron', { b: 0.28, wear: 0.58 });
  }

  // Twin slanted steel-framed team-color roof ventilator louvers
  for (const [lIdx, ly] of [6.0, 26.0].entries()) {
    const louvDamaged = damaged && lIdx === 0;
    body.curvedArmorPlate(
      5, 4,
      (u, v) => {
        const px = -33.0 + u * (louvDamaged ? 17.0 : 26.0);
        const py = ly - 4.0 + v * 7.5;
        const pz = 36.4 + v * 11.2;
        return [px, py, pz];
      },
      1.3, 'team', 'soviet_iron', 'soviet_dark',
      { outwardHint: [0.0, -0.82, 0.56], hardness: 0.80, wearEdge: 0.62 }
    );
    for (const rx of [-32.5, -20.0, -7.5]) {
      if (louvDamaged && rx > -10.0) continue;
      body.chamferBeam([rx, ly - 4.2, 36.2], [rx, ly + 3.6, 47.8], 1.15, 1.35, 1.15, 1.35, 'soviet_iron', 'steel', [0, -1, 0.6], 0.65);
    }
  }
  if (damaged) {
    // Blasted-in roof crater & twisted iron rafters on main hall
    body.chamferBox(-14.0, 2.0, 8.0, 22.0, 32.0, 38.0, 'charred', { b: 0.4, wear: 0.85 });
    body.chamferBox(-9.5, -2.5, 11.5, 17.5, 36.5, 39.2, 'ember_glow', { b: 0.25, wear: 0.2 });
    body.chamferBeam([-15.0, 6.0, 37.0], [1.0, 22.0, 44.5], 0.85, 0.85, 0.55, 0.55, 'charred', 'silver', [0, 0, 1], 0.85);
  }

  // Heavy SW (-X) pressurized steam boiler drum, flanged steam pipes & red handwheel valve
  body.cylinder([-51.8, -6.0, 9.8], [-51.8, 22.0, 9.8], 5.4, 5.4, 'concrete_light', 18, true, true, 0.14);
  for (const ty of [-1.0, 8.0, 17.0]) {
    body.torus([-51.8, ty, 9.8], 5.65, 0.72, 'team', 20, 6, { axis: [0, 1, 0], wear: 0.48 });
  }
  addFlangedPipe(body, [[-51.8, 22.0, 9.8], [-51.8, 30.0, 9.8], [-51.8, 30.0, 22.0], [-45.5, 30.0, 22.0]], 1.45, 'soviet_iron', 'steel', 10);
  addValveWheel(body, [-53.8, 30.0, 14.5], [-1, 0, 0], 1.75, 'hazard_orange', 'steel');
  addCagedLadder(body, -46.4, 38.0, 3.6, 26.5, [-1, 0, 0], 2.4);

  // Monumental Sloped SE (-Y) Blast Portal + Backlit Forge Bay + INDEPENDENT ANIMATED BLAST DOOR & GANTRY ARM!
  body.chamferBeam([-42.5, -21.6, 3.4], [-42.5, -13.6, 30.2], 3.4, 3.4, 2.9, 2.9, 'brick', 'concrete_light', [-1, 0, 0], 0.58);
  body.chamferBeam([2.5, -21.6, 3.4], [2.5, -13.6, 30.2], 3.4, 3.4, 2.9, 2.9, 'brick', 'concrete_light', [1, 0, 0], 0.58);
  body.chamferBox(-43.5, 3.5, -15.8, -11.8, 28.4, 31.8, 'soviet_iron', { b: 0.35, wear: 0.55 });
  // Glowing fiery forge chamber behind blast door (visible when door lifts during NACNST_B!)
  body.chamferBox(-39.0, -1.0, -16.2, -9.0, 3.6, 27.5, 'charred', { b: 0.2, wear: 0.3 });
  body.chamferBox(-33.0, -7.0, -12.8, -10.2, 8.0, 22.0, 'lamp_amber', { b: 0.15, wear: 0.1 });

  // Independent Part 1: Sloped Soviet Heavy Blast Gate with bright team star emblem (pivots open at top lintel!)
  const gatePivotY = -13.8;
  const gatePivotZ = 28.8;
  blastDoor.curvedArmorPlate(
    6, 5,
    (u, v) => {
      const px = -39.2 + u * 38.4;
      const py = -20.8 + v * 7.2;
      const pz = 3.6 + v * 25.4;
      return [px, py, pz];
    },
    1.55, 'soviet_dark', 'soviet_iron', 'soviet_dark',
    { outwardHint: [0.0, -0.94, 0.32], hardness: 0.84, wearEdge: 0.65 }
  );
  blastDoor.starEmblem([-20.0, -17.8, 15.8], [0.0, -0.95, 0.30], [1.0, 0.0, 0.0], 8.4, 3.6, 1.65, 'team_bright');
  // Bottom yellow-black hazard bar on gate
  blastDoor.chamferBox(-38.5, -1.5, -21.4, -19.6, 3.8, 5.4, 'hazard_yellow', { b: 0.14, wear: 0.50 });

  // Independent Part 2: Heavy Soviet Internal Assembly Gantry Arm (slides out onto staging pad during NACNST_B!)
  prodArm.chamferBox(-26.0, -14.0, -18.0, -12.0, 17.5, 22.0, 'hazard_orange', { b: 0.32, wear: 0.55 });
  prodArm.chamferBeam([-25.0, -15.0, 19.5], [-25.0, -34.0, 19.5], 1.35, 1.35, 1.15, 1.15, 'soviet_iron', 'steel', [0, 0, 1], 0.6);
  prodArm.chamferBeam([-15.0, -15.0, 19.5], [-15.0, -34.0, 19.5], 1.35, 1.35, 1.15, 1.15, 'soviet_iron', 'steel', [0, 0, 1], 0.6);
  prodArm.chamferBox(-26.5, -13.5, -35.5, -31.5, 16.0, 21.0, 'hazard_yellow', { b: 0.25, wear: 0.52 });
  prodArm.cylinder([-20.0, -33.5, 16.5], [-20.0, -33.5, 9.5], 1.1, 0.85, 'chrome', 10, true, true, 0.12);

  // ---------------------------------------------------------------------------
  // Iconic North-Rear Kremlin Fluted Onion-Dome Tower (X = +32, Y = +30)
  // ---------------------------------------------------------------------------
  const kx = 32.0, ky = 30.0;
  body.chamferBox(kx - 17.2, kx + 17.2, ky - 17.2, ky + 17.2, 3.4, 21.0, 'brick_dark', { b: 0.68, wear: 0.42 });
  body.chamferBox(kx - 14.0, kx + 14.0, ky - 14.0, ky + 14.0, 20.5, 32.5, 'concrete_light', { b: 0.55, wear: 0.38 });
  // Decorative Kremlin merlons / parapet dentils & arched gallery windows around upper stone drum
  body.chamferBox(kx - 15.2, kx + 15.2, ky - 15.2, ky + 15.2, 31.6, 34.4, 'brick', { b: 0.35, wear: 0.48 });
  for (let m = -12.0; m <= 12.0; m += 6.0) {
    body.chamferBox(kx + m - 1.4, kx + m + 1.4, ky - 15.4, ky - 13.8, 34.2, 36.6, 'concrete_light', { b: 0.18, wear: 0.45 });
    body.chamferBox(kx - 15.4, kx - 13.8, ky + m - 1.4, ky + m + 1.4, 34.2, 36.6, 'concrete_light', { b: 0.18, wear: 0.45 });
  }
  body.cylinder([kx, ky, 34.0], [kx, ky, 43.4], 9.6, 9.1, 'dome_ivory', 24, true, true, 0.08);
  body.torus([kx, ky, 43.2], 9.3, 0.85, 'dome_gold', 24, 8, { wear: 0.4 });
  if (damaged) {
    // Blasted-open shattered half-dome with jagged golden shell & crooked spire
    body.chamferBox(kx - 8.5, kx + 8.5, ky - 8.5, ky + 8.5, 43.0, 52.0, 'charred', { b: 0.55, wear: 0.85 });
    body.chamferBox(kx - 3.5, kx + 3.5, ky - 3.5, ky + 3.5, 51.0, 54.5, 'ember_glow', { b: 0.25, wear: 0.2 });
    body.cylinder([kx, ky, 51.0], [kx - 7.5, ky - 4.5, 68.0], 0.95, 0.32, 'dome_gold', 10, true, true, 0.06);
  } else {
    const domeProfile = [
      [43.0, 8.8], [45.8, 11.8], [49.4, 13.0], [53.6, 12.1],
      [57.8, 9.4], [61.8, 5.5], [65.6, 2.4], [68.8, 0.95],
    ];
    const domeSegs = 24;
    const domeRings = domeProfile.map(([z, r]) => {
      const ring = [];
      for (let s = 0; s < domeSegs; s++) {
        const a = (s / domeSegs) * Math.PI * 2;
        const rib = 1.0 + 0.068 * Math.cos(a * 12);
        ring.push([kx + Math.cos(a) * r * rib, ky + Math.sin(a) * r * rib, z]);
      }
      return ring;
    });
    body.loftRings(domeRings, 'dome_gold', { capStart: true, capEnd: true, hardness: 0.24 });
    body.cylinder([kx, ky, 68.5], [kx, ky, 80.5], 0.98, 0.28, 'dome_gold', 12, true, true, 0.05);
    body.starEmblem([kx, ky, 81.8], [0.0, -1.0, 0.0], [1.0, 0.0, 0.0], 3.2, 1.35, 0.85, 'lamp_red');
  }

  // Right-Front (SE / +X, -Y) yellow-roofed Soviet dispatch & forge bunker
  const sx = 32.0, sy = -28.0;
  body.chamferBox(sx - 16.8, sx + 16.8, sy - 14.8, sy + 14.8, 3.4, 18.4, 'soviet_dark', { b: 0.55, wear: 0.44 });
  if (damaged) {
    body.chamferBox(sx - 17.2, sx + 8.0, sy - 15.2, sy + 15.2, 17.8, 20.8, 'hazard_yellow', { b: 0.42, wear: 0.55 });
    body.chamferBox(sx + 6.0, sx + 16.5, sy - 13.0, sy + 12.0, 12.0, 19.2, 'charred', { b: 0.35, wear: 0.85 });
    body.chamferBox(sx + 8.5, sx + 13.5, sy - 6.0, sy + 4.0, 18.2, 20.4, 'ember_glow', { b: 0.2, wear: 0.2 });
  } else {
    body.chamferBox(sx - 17.4, sx + 17.4, sy - 15.4, sy + 15.4, 17.8, 20.8, 'hazard_yellow', { b: 0.42, wear: 0.42 });
  }
  body.chamferBox(sx - 17.4, sx - 15.8, sy - 8.8, sy + 8.8, 4.0, 12.4, 'soviet_iron', { b: 0.22, wear: 0.42 });
  body.chamferBox(sx - 17.65, sx - 16.8, sy - 7.0, sy + 7.0, 5.2, 9.2, damaged ? 'ember_glow' : 'lamp_amber', { b: 0.1, wear: 0.1 });
  addLouverVent(body, [sx, sy - 15.0, 10.5], [0, -1, 0], 14.0, 6.2, 5, 'soviet_iron', 'steel');
  for (const py of [sy - 13.2, sy + 13.2]) {
    body.chamferBox(sx - 17.6, sx - 14.2, py - 2.2, py + 2.2, 3.4, 18.4, 'concrete_light', { b: 0.26, wear: 0.48 });
  }
  // Supply fuel drums beside dispatch bunker
  for (const [bx, by] of [[20, -48], [26, -48], [32, -48]]) {
    body.cylinder([bx, by, 3.5], [bx, by, 9.6], 2.1, 2.1, 'soviet_iron', 12, true, true, 0.12);
    body.torus([bx, by, 6.5], 2.16, 0.22, 'team', 12, 6, { wear: 0.48 });
  }

  // Heavy flanged industrial steam pipe bridges connecting main hall to Kremlin tower
  addFlangedPipe(body, [[5.0, 28.0, 16.8], [16.5, 28.0, 16.8]], 2.2, 'soviet_iron', 'steel', 12);
  addFlangedPipe(body, [[5.0, 19.0, 12.6], [16.5, 19.0, 12.6]], 1.6, 'steel', 'soviet_iron', 10);

  return {
    id: damaged ? 'NACNST_DAMAGED' : 'NACNST',
    faction: 'soviet',
    footprint: [4, 4],
    baseSpan: [120.0, 120.0],
    buildBaseY: 3.8,
    buildGlow: [1.0, 0.56, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'blast_door', mesh: blastDoor, anim: { type: 'prod_gate', pivot: [-20.0, gatePivotZ, -gatePivotY], angle: -1.15 } },
      { name: 'prod_arm', mesh: prodArm, anim: { type: 'prod_arm', slide: [0.0, 0.0, 14.5] } },
    ],
    neons: damaged ? [
      { pos: [-6.0, 39.5, -14.5], col: [1.0, 0.34, 0.06], rad: 12.0, powerDriven: false },
      { pos: [kx, 54.0, -ky], col: [1.0, 0.36, 0.08], rad: 9.5, powerDriven: false },
      { pos: [-16.0, 5.5, 39.0], col: [1.0, 0.38, 0.08], rad: 8.5, powerDriven: false },
    ] : [
      { pos: [kx, 81.8, -ky], col: [1.0, 0.22, 0.14], rad: 7.0, powerDriven: true },
      { pos: [sx - 17.8, 7.5, -sy], col: [1.0, 0.68, 0.22], rad: 6.0, powerDriven: true },
    ],
    fireSites: [
      { pos: [-6.0, 39.0, -14.5], scale: 1.2 },
      { pos: [kx, 53.0, -ky], scale: 1.0 },
      { pos: [-16.0, 5.5, 39.0], scale: 0.90 },
    ],
  };
}

export const RA2_BUILDING_BUILDERS = [
  buildGapowr,
  () => buildGapowr({ damaged: true }),
  buildNapowr,
  () => buildNapowr({ damaged: true }),
  buildGapile,
  () => buildGapile({ damaged: true }),
  buildNahand,
  () => buildNahand({ damaged: true }),
  buildGacnst,
  () => buildGacnst({ damaged: true }),
  buildNacnst,
  () => buildNacnst({ damaged: true }),
];
