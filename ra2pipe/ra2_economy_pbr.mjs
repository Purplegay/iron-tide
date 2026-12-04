// Batch 3 (HD Remaster): Core Allied & Soviet RA2 Economy, Factory, Radar & Naval Structures
// (Intact + Geometric Damaged variants, all natively aligned SE facing -Y in PbrMesh!):
//   GAREFN (Allied Ore Refinery 4x3), NAREFN (Soviet Ore Refinery 4x3),
//   GAWEAP (Allied War Factory 5x3), NAWEAP (Soviet War Factory 5x3),
//   GAAIRC (Allied Airforce Command 3x2), NARADR (Soviet Radar 2x2),
//   GAYARD (Allied Naval Shipyard 4x4), NAYARD (Soviet Naval Yard 4x4)

import { PbrMesh } from './pbr_mesh_core.mjs';
import {
  addDetailedPad, addFlangedPipe, addValveWheel, addHandrailRun,
  addCircularCatwalk, addCagedLadder, addLouverVent, addControlCabinet,
  addGearRing, addCoolingDrumWithFan, addCorrugatedArchHall, addBlastCraterRubble,
  addParabolicDish, addSteelTrussSpan,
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

// ============================================================================
// 1. GAREFN — Allied Ore Refinery (4x3, SE ramp facing -Y)
// ============================================================================
export function buildGarefn({ damaged = false } = {}) {
  const body = new PbrMesh();
  addPad(body, 44.0, 58.0, 3.2, false, true);

  // Twin rear conical Allied refinery smokestacks with circular catwalks, caged ladders & flanged ducts
  for (const [sx, sy, h, broken, ladAng] of [[-24.0, 32.0, 56.0, damaged, Math.PI], [20.0, 36.0, 64.0, false, 0.0]]) {
    body.cylinder([sx, sy, 3.0], [sx, sy, 15.0], 14.5, 11.4, 'allied_white', 18, true, true, 0.35);
    body.torus([sx, sy, 14.6], 11.6, 1.0, 'team_bright', 18, 8, { wear: 0.42 });
    // Base buttress ribs around silo skirt
    for (let k = 0; k < 6; k++) {
      const a = (k / 6) * Math.PI * 2;
      body.chamferBeam(
        [sx + Math.cos(a) * 14.8, sy + Math.sin(a) * 14.8, 3.4],
        [sx + Math.cos(a) * 11.6, sy + Math.sin(a) * 11.6, 14.2],
        0.9, 1.1, 0.7, 0.85, 'allied_steel', 'silver', [Math.cos(a), Math.sin(a), 0], 0.5
      );
    }
    const topH = broken ? 32.0 : h;
    body.cylinder([sx, sy, 15.0], [sx, sy, topH], 8.4, broken ? 7.2 : 5.8, broken ? 'charred_metal' : 'allied_steel', 16, true, true, 0.42);
    body.torus([sx, sy, 28.0], 7.8, 0.75, 'allied_trim', 16, 6, { wear: 0.48 });
    if (!broken) {
      addCircularCatwalk(body, sx, sy, 28.5, 7.6, 11.2, -Math.PI * 0.65, Math.PI * 0.65, 10);
      body.cylinder([sx, sy, topH - 2.5], [sx, sy, topH + 3.2], 6.5, 7.1, 'allied_white', 16, true, true, 0.45);
      body.torus([sx, sy, topH + 3.0], 6.4, 0.85, 'team_bright', 16, 6, { wear: 0.42 });
      body.cylinder([sx, sy, topH + 1.2], [sx, sy, topH + 2.6], 5.1, 5.1, 'charred', 14, true, true, 0.1);
      addCagedLadder(body, sx + Math.cos(ladAng) * 8.6, sy + Math.sin(ladAng) * 8.6, 15.0, topH - 4.0, [Math.cos(ladAng), Math.sin(ladAng)], 2.1);
    }
  }
  // Overhead pressure duct linking twin stacks with red handwheel valve
  addFlangedPipe(body, [[-17.0, 32.0, 26.0], [-4.0, 34.0, 34.0], [13.0, 36.0, 28.0]], 2.1, 'silver', 'allied_trim', 10);
  addValveWheel(body, [-4.0, 31.2, 34.0], [0, -1, 0], 2.2, 'hazard_orange', 'steel');

  // Team-colored central processor hall with louvered vents, roof turbine drums & control cabinet
  body.chamferBox(-33.0, 29.0, 8.0, 25.0, 3.0, 28.5, 'team', { b: 0.65, wear: 0.38 });
  body.chamferBox(-30.0, 26.0, 10.0, 23.0, 28.0, 31.8, 'allied_white', { b: 0.4, wear: 0.35 });
  addLouverVent(body, [-33.2, 16.5, 17.0], [-1, 0, 0], 10.5, 9.0, 5, 'allied_trim', 'steel');
  addLouverVent(body, [29.2, 16.5, 17.0], [1, 0, 0], 10.5, 9.0, 5, 'allied_trim', 'steel');
  addHandrailRun(body, [-28.0, 11.0, 31.8], [24.0, 11.0, 31.8], 3.4, { postSpacing: 8.5 });
  for (const cx of [-18.0, 0.0, 18.0]) {
    body.cylinder([cx, 17.0, 31.5], [cx, 17.0, 36.2], 4.6, 4.2, 'allied_steel', 14, true, true, 0.45);
    body.torus([cx, 17.0, 36.0], 4.2, 0.55, 'allied_white', 14, 6, { wear: 0.4 });
    body.cylinder([cx, 17.0, 35.5], [cx, 17.0, 36.2], 3.3, 3.3, 'charred', 12, true, true, 0.1);
  }
  addControlCabinet(body, -37.0, -8.0, 3.2, 5.5, 3.6, 8.5, 'lamp_cyan');
  addFlangedPipe(body, [[-34.0, 14.0, 20.0], [-38.0, 14.0, 20.0], [-38.0, -4.0, 12.0], [-32.0, -4.0, 12.0]], 1.6, 'allied_white', 'allied_trim', 10);

  // Front corrugated Allied refining arch hall (full HD ribbed Quonset vault!)
  addCorrugatedArchHall(body, -32.0, 28.0, -7.0, 18.5, 3.2, 10.0, 16.0, {
    matShell: 'allied_white', matRib: 'allied_steel', matTeam: 'team_bright',
    ribCount: 6, doorOpenEnd: 'minX', damaged,
  });

  // Front SE (-Y) Chrono Miner docking ramp, recessed ore hopper grate & guide bollards
  body.chamferBox(-24.0, 24.0, -56.0, -24.0, 3.0, 4.6, 'asphalt', { b: 0.2, wear: 0.35 });
  // Recessed dark ore dump pit with steel intake grate bars
  body.chamferBox(-16.0, 16.0, -44.0, -28.0, 4.2, 4.9, 'charred', { b: 0.1, wear: 0.2 });
  for (let gx = -13.5; gx <= 13.5; gx += 3.0) {
    body.chamferBox(gx - 0.55, gx + 0.55, -43.5, -28.5, 4.7, 5.25, 'steel', { b: 0.08, wear: 0.52 });
  }
  // Heavy sloped side guide walls with team stripes, safety handrails & glowing guide beacons
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 22.0 - 4.2, sx * 22.0 + 4.2, -53.0, -25.0, 3.2, 11.8, 'team', { b: 0.38, wear: 0.44 });
    body.chamferBox(sx * 22.0 - 3.2, sx * 22.0 + 3.2, -51.0, -27.0, 11.4, 13.2, 'allied_white', { b: 0.2, wear: 0.4 });
    addHandrailRun(body, [sx * 22.0, -51.0, 13.2], [sx * 22.0, -28.0, 13.2], 3.2, { postSpacing: 7.5 });
    // Front safety bumper bollards
    body.cylinder([sx * 23.0, -55.0, 3.2], [sx * 23.0, -55.0, 10.5], 1.5, 1.35, 'hazard_yellow', 10, true, true, 0.45);
    body.sphere([sx * 23.0, -55.0, 11.2], 1.25, damaged && sx < 0 ? 'charred' : 'lamp_amber', 8, 6, 0.0);
  }
  for (const rx of [-11.0, 0.0, 11.0]) {
    body.chamferBox(rx - 1.3, rx + 1.3, -55.0, -45.5, 4.4, 5.15, 'hazard_yellow', { b: 0.08, wear: 0.4 });
  }
  if (damaged) {
    addBlastCraterRubble(body, -14.0, -36.0, 4.4, 6.8, true);
  }

  return {
    id: damaged ? 'GAREFN_DAMAGED' : 'GAREFN',
    faction: 'allied',
    footprint: [3, 4],
    baseSpan: [88.0, 116.0],
    buildBaseY: 3.2,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [{ name: 'body', mesh: body, anim: null }],
    neons: damaged ? [] : [
      { pos: [0.0, 32.0, -16.0], col: [0.38, 0.88, 1.0], rad: 6.5, powerDriven: true },
      { pos: [23.0, 11.5, 55.0], col: [1.0, 0.72, 0.22], rad: 5.0, powerDriven: true },
    ],
    fireSites: [
      { pos: [-22.0, 32.0, -32.0], scale: 1.05 },
      { pos: [4.0, 26.0, 10.0], scale: 1.1 },
      { pos: [-14.0, 6.0, 36.0], scale: 0.9 },
    ],
  };
}

// ============================================================================
// 2. NAREFN — Soviet Ore Refinery (4x3, SE recessed ore hopper facing -Y)
// ============================================================================
export function buildNarefn({ damaged = false } = {}) {
  const body = new PbrMesh();
  addPad(body, 44.0, 58.0, 3.2, true, true);

  // Twin heavy Soviet domed blast furnaces with hollow stack mouths, circular catwalks & flanged pipes
  for (const [sx, sy, rBase, h, broken, ladAng] of [[-24.0, 18.0, 17.5, 56.0, damaged, Math.PI], [21.0, 32.0, 19.2, 68.0, false, 0.0]]) {
    body.cylinder([sx, sy, 3.0], [sx, sy, 23.0], rBase, rBase * 0.64, 'soviet_iron', 16, true, true, 0.44);
    body.torus([sx, sy, 13.0], rBase * 0.84, 1.0, 'team', 16, 6, { wear: 0.45 });
    body.torus([sx, sy, 22.8], rBase * 0.66, 1.1, 'soviet_dark', 16, 6, { wear: 0.48 });
    const topH = broken ? 34.0 : h;
    body.cylinder([sx, sy, 23.0], [sx, sy, topH], rBase * 0.44, rBase * 0.32, broken ? 'charred_metal' : 'concrete_dark', 14, true, true, 0.46);
    if (!broken) {
      addCircularCatwalk(body, sx, sy, 24.0, rBase * 0.64, rBase * 0.88, -Math.PI * 0.7, Math.PI * 0.7, 10);
      body.torus([sx, sy, topH - 1.5], rBase * 0.35, 1.25, 'soviet_iron', 14, 6, { wear: 0.5 });
      body.cylinder([sx, sy, topH - 1.8], [sx, sy, topH + 0.4], rBase * 0.26, rBase * 0.26, 'charred', 12, true, true, 0.1);
      addCagedLadder(body, sx + Math.cos(ladAng) * (rBase * 0.46), sy + Math.sin(ladAng) * (rBase * 0.46), 23.0, topH - 4.0, [Math.cos(ladAng), Math.sin(ladAng)], 2.1);
    }
    // Exterior heavy furnace feed pipes with bolted collars
    for (let k = 0; k < 4; k++) {
      const a = k * (Math.PI / 2) + 0.45;
      addFlangedPipe(body, [
        [sx + Math.cos(a) * (rBase + 1.4), sy + Math.sin(a) * (rBase + 1.4), 3.2],
        [sx + Math.cos(a) * (rBase * 0.85), sy + Math.sin(a) * (rBase * 0.85), 18.0],
        [sx + Math.cos(a) * (rBase * 0.55), sy + Math.sin(a) * (rBase * 0.55), 24.0],
      ], 1.45, 'steel', 'soviet_dark', 8);
    }
  }
  // Overhead iron gas collector manifold linking furnaces to crusher tower
  addFlangedPipe(body, [[-14.0, 18.0, 26.0], [-6.0, 14.0, 32.0], [14.0, 30.0, 30.0]], 2.2, 'soviet_dark', 'steel', 10);
  addValveWheel(body, [-6.0, 11.4, 32.0], [0, -1, 0], 2.2, 'hazard_orange', 'steel');

  // Central tall team-colored crusher tower with louvered vents, roof exhaust hood & handrail
  body.chamferBox(-15.5, 15.5, -7.0, 26.0, 3.2, 35.5, 'team', { b: 0.55, wear: 0.42 });
  body.chamferBox(-16.2, 16.2, -7.6, 26.6, 33.8, 37.6, 'soviet_dark', { b: 0.35, wear: 0.48 });
  body.chamferBox(-11.0, 11.0, 2.0, 22.0, 37.2, 42.5, 'brick', { b: 0.35, wear: 0.44 });
  addLouverVent(body, [-15.8, 10.0, 20.0], [-1, 0, 0], 12.0, 9.5, 5, 'soviet_dark', 'steel');
  addLouverVent(body, [15.8, 10.0, 20.0], [1, 0, 0], 12.0, 9.5, 5, 'soviet_dark', 'steel');
  addHandrailRun(body, [-14.0, -6.0, 37.6], [14.0, -6.0, 37.6], 3.2, { postSpacing: 7.0 });
  addControlCabinet(body, 28.0, -6.0, 3.2, 5.5, 3.8, 8.2, 'lamp_amber');

  // Inclined open-lattice steel truss ore conveyor feeding crusher from unloading pit!
  addSteelTrussSpan(body, [0.0, -32.0, 8.5], [0.0, -5.0, 28.0], 4.6, 2.2, {
    bays: 5, matChord: 'hazard_yellow', matBrace: 'soviet_iron',
  });
  body.chamferBeam([0.0, -31.0, 8.2], [0.0, -5.0, 27.6], 3.8, 0.9, 3.8, 0.9, 'soviet_dark', 'steel', [0, 0, 1], 0.48);

  // Iconic Soviet recessed circular ore unloading hopper (true hollow multi-step pit with steel grate!)
  body.cylinder([0.0, -34.0, 3.0], [0.0, -34.0, 8.2], 20.2, 18.8, 'concrete_light', 20, true, true, 0.40);
  body.torus([0.0, -34.0, 8.4], 18.2, 1.5, 'hazard_yellow', 20, 8, { wear: 0.45 });
  // Recessed dark pit interior & crushed glowing ore bed + heavy grate ribs
  body.cylinder([0.0, -34.0, 6.2], [0.0, -34.0, 7.2], 16.5, 16.5, 'charred', 18, true, true, 0.15);
  body.cylinder([0.0, -34.0, 7.0], [0.0, -34.0, 7.7], 11.5, 11.5, damaged ? 'charred_metal' : 'dome_gold', 14, true, true, 0.48);
  for (let gx = -12.0; gx <= 12.0; gx += 4.0) {
    body.chamferBox(gx - 0.55, gx + 0.55, -48.0, -20.0, 7.7, 8.4, 'soviet_iron', { b: 0.08, wear: 0.52 });
  }
  addCircularCatwalk(body, 0.0, -34.0, 8.0, 18.5, 22.0, -Math.PI * 0.2, Math.PI * 1.2, 12);

  // SE (-Y) War Miner approach apron + red armored bumper piers
  body.chamferBox(-22.0, 22.0, -56.0, -45.0, 3.0, 4.5, 'asphalt', { b: 0.15, wear: 0.35 });
  for (const sx of [-22.0, 22.0]) {
    body.chamferBox(sx - 4.0, sx + 4.0, -55.5, -45.5, 3.2, 9.8, 'team_bright', { b: 0.28, wear: 0.45 });
    body.cylinder([sx, -55.0, 9.5], [sx, -55.0, 12.5], 1.2, 1.2, 'lamp_amber', 8, true, true, 0.0);
  }
  if (damaged) {
    addBlastCraterRubble(body, -18.0, 12.0, 18.0, 7.0, true);
  }

  return {
    id: damaged ? 'NAREFN_DAMAGED' : 'NAREFN',
    faction: 'soviet',
    footprint: [3, 4],
    baseSpan: [88.0, 116.0],
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [{ name: 'body', mesh: body, anim: null }],
    neons: damaged ? [
      { pos: [-20.0, 20.0, -10.0], col: [1.0, 0.38, 0.08], rad: 9.0, powerDriven: false },
    ] : [
      { pos: [0.0, 12.0, 34.0], col: [1.0, 0.64, 0.22], rad: 6.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [-22.0, 22.0, -14.0], scale: 1.1 },
      { pos: [2.0, 36.0, -8.0], scale: 0.95 },
      { pos: [0.0, 9.0, 34.0], scale: 0.90 },
    ],
  };
}

// ============================================================================
// 3. GAWEAP — Allied War Factory (5x3, SE vehicle rollout gate + live spinning fan!)
// ============================================================================
export function buildGaweap({ damaged = false } = {}) {
  const body = new PbrMesh();
  const gate = new PbrMesh();
  const fan = new PbrMesh();
  addPad(body, 45.0, 74.0, 3.2, false, true);

  // Rear NW (+Y) cooling drum with real spinning fan + power housing + flanged coolant pipes!
  addCoolingDrumWithFan(body, fan, -17.0, 54.0, 3.2, 28.0, 14.5, 8);
  body.chamferBox(2.0, 36.0, 44.0, 68.0, 3.2, 28.0, 'allied_steel', { b: 0.55, wear: 0.42 });
  body.chamferBox(5.0, 33.0, 46.0, 65.0, 27.5, 33.2, 'team_bright', { b: 0.4, wear: 0.38 });
  addLouverVent(body, [36.2, 56.0, 15.0], [1, 0, 0], 14.0, 10.5, 6, 'allied_trim', 'steel');
  addHandrailRun(body, [6.0, 46.0, 33.2], [32.0, 46.0, 33.2], 3.4, { postSpacing: 8.5 });
  addFlangedPipe(body, [[4.0, 54.0, 24.0], [-4.0, 54.0, 24.0], [-4.0, 44.0, 16.0]], 1.8, 'allied_white', 'allied_trim', 10);
  addValveWheel(body, [-4.0, 54.0, 26.8], [0, 0, 1], 2.0, 'hazard_orange', 'steel');
  addControlCabinet(body, 38.0, 22.0, 3.2, 5.2, 3.8, 8.2, 'lamp_cyan');

  // Massive iconic long corrugated silver-white Allied War Factory arch hangar along Y!
  const archSegs = 20;
  const rArch = 30.5;
  const wallTop = 12.5;
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 31.5 - 3.0, sx * 31.5 + 3.0, -50.0, 43.0, 3.2, wallTop, 'concrete_dark', { b: 0.32, wear: 0.42 });
    // Side industrial louver vents & maintenance ladders along flanks
    addLouverVent(body, [sx * 34.7, -18.0, 8.0], [sx, 0, 0], 16.0, 6.2, 4, 'allied_trim', 'steel');
    addLouverVent(body, [sx * 34.7, 14.0, 8.0], [sx, 0, 0], 16.0, 6.2, 4, 'allied_trim', 'steel');
  }
  addCagedLadder(body, -34.5, 36.0, 3.2, 26.0, [-1, 0], 2.2);

  const grid = [];
  const ySteps = 22;
  for (let yi = 0; yi <= ySteps; yi++) {
    const ty = yi / ySteps;
    const py = -50.0 + ty * 92.0;
    const wave = Math.sin(ty * Math.PI * 18.0) * 0.65;
    const row = [];
    for (let si = 0; si <= archSegs; si++) {
      const ang = (si / archSegs) * Math.PI;
      let rr = rArch + wave;
      if (damaged && py > -18 && py < 14 && si > 5 && si < 14) rr -= 7.2;
      row.push([Math.cos(ang) * rr, py, wallTop + Math.sin(ang) * (rr * 0.72)]);
    }
    grid.push(row);
  }
  body.addGrid(grid, damaged ? 'allied_steel' : 'allied_white', { hardness: 0.65 });

  // Heavy exterior structural arch ribs, anchor piers & recessed glowing skylight spine
  for (let ri = 0; ri < 7; ri++) {
    if (damaged && ri === 3) continue;
    const ry = -47.0 + ri * 14.8;
    const isEnd = ri === 0 || ri === 6;
    body.torus([0.0, ry, wallTop], rArch * 0.93, isEnd ? 1.75 : 1.25, isEnd || ri % 2 === 0 ? 'team_bright' : 'allied_steel', 20, 6, { axis: [0, 1, 0], wear: 0.45 });
    for (const sx of [-1, 1]) {
      body.chamferBox(sx * 33.2 - 1.8, sx * 33.2 + 1.8, ry - 1.8, ry + 1.8, 3.2, wallTop + 2.5, 'allied_trim', { b: 0.25, wear: 0.5 });
    }
  }
  const ridgeZ = wallTop + rArch * 0.72;
  body.chamferBox(-6.5, 6.5, -48.0, 41.0, ridgeZ - 0.6, ridgeZ + 1.8, 'allied_trim', { b: 0.3, wear: 0.44 });
  body.chamferBox(-4.8, 4.8, -46.0, 39.0, ridgeZ + 1.4, ridgeZ + 2.6, 'team_bright', { b: 0.22, wear: 0.38 });
  for (let b = 0; b < 5; b++) {
    const by0 = -40.0 + b * 16.0;
    const skyMat = (damaged && (b === 1 || b === 2)) ? 'charred' : 'lamp_cyan';
    body.chamferBox(-2.2, 2.2, by0, by0 + 10.5, ridgeZ + 2.4, ridgeZ + 3.0, skyMat, { b: 0.08, wear: 0.0 });
  }
  for (const sx of [-8.0, 8.0]) {
    addFlangedPipe(body, [[sx, -46.0, ridgeZ - 0.4], [sx, 39.0, ridgeZ - 0.4]], 0.72, 'silver', 'allied_trim', 8);
  }

  // Heavy front SE (-Y) armored portal frame, safety bollards, lintel beacons & rollout ramp
  body.chamferBox(-26.5, -20.5, -53.0, -47.0, 3.2, 27.0, 'allied_trim', { b: 0.32, wear: 0.52 });
  body.chamferBox(20.5, 26.5, -53.0, -47.0, 3.2, 27.0, 'allied_trim', { b: 0.32, wear: 0.52 });
  body.chamferBox(-27.0, 27.0, -53.5, -46.5, 24.5, 29.0, 'allied_steel', { b: 0.35, wear: 0.48 });
  body.chamferBox(-21.0, 21.0, -52.0, -38.0, 3.4, 24.5, 'charred', { b: 0.2, wear: 0.25 });
  body.chamferBox(-25.0, 25.0, -72.0, -50.0, 3.0, 4.6, 'asphalt', { b: 0.2, wear: 0.35 });
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 25.5 - 2.6, sx * 25.5 + 2.6, -70.0, -52.0, 3.2, 7.6, 'hazard_yellow', { b: 0.2, wear: 0.45 });
    body.cylinder([sx * 26.0, -54.5, 3.2], [sx * 26.0, -54.5, 10.5], 1.4, 1.25, 'hazard_yellow', 10, true, true, 0.45);
    body.chamferBox(sx * 23.0 - 1.6, sx * 23.0 + 1.6, -54.2, -52.6, 25.5, 28.0, damaged && sx < 0 ? 'charred' : 'lamp_amber', { b: 0.1, wear: 0.0 });
  }
  // Animated ribbed rising hangar roller door
  gate.chamferBox(-20.5, 20.5, -51.5, -48.5, 4.2, 24.0, 'allied_steel', { b: 0.25, wear: 0.48 });
  for (let s = 0; s < 6; s++) {
    const sz = 5.5 + s * 3.0;
    gate.chamferBox(-19.5, 19.5, -52.2, -51.2, sz, sz + 1.4, s === 0 ? 'hazard_yellow' : (s === 3 ? 'team_bright' : 'allied_trim'), { b: 0.1, wear: 0.42 });
  }

  if (damaged) {
    addBlastCraterRubble(body, 4.0, -4.0, ridgeZ - 4.0, 7.8, true);
    addBlastCraterRubble(body, -16.0, -58.0, 3.2, 6.8, true);
  }

  return {
    id: damaged ? 'GAWEAP_DAMAGED' : 'GAWEAP',
    faction: 'allied',
    footprint: [3, 5],
    baseSpan: [90.0, 148.0],
    buildBaseY: 3.2,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'gate', mesh: gate, anim: { type: 'door_lift', lift: 18.0 } },
      { name: 'fan', mesh: fan, anim: damaged ? null : { type: 'spin_y', speed: 4.2, pivot: [-17.0, 28.8, -54.0] } },
    ],
    neons: damaged ? [
      { pos: [6.0, 32.0, 6.0], col: [1.0, 0.36, 0.08], rad: 12.0, powerDriven: false },
    ] : [
      { pos: [0.0, 27.0, 53.0], col: [0.38, 0.88, 1.0], rad: 7.0, powerDriven: true },
    ],
    fireSites: [
      { pos: [6.0, 32.0, 6.0], scale: 1.2 },
      { pos: [-16.0, 34.0, -54.0], scale: 1.0 },
      { pos: [-16.0, 6.0, 58.0], scale: 0.9 },
    ],
  };
}

// ============================================================================
// 4. NAWEAP — Soviet War Factory (5x3, Kremlin tower + sawtooth skylight roof!)
// ============================================================================
export function buildNaweap({ damaged = false } = {}) {
  const body = new PbrMesh();
  const gate = new PbrMesh();
  addPad(body, 45.0, 74.0, 3.2, true, true);

  // Iconic Soviet Kremlin onion dome watchtower on NW (+Y) end with recessed arch windows & cornice
  body.chamferBox(-28.0, 8.0, 42.0, 69.0, 3.2, 34.5, 'brick', { b: 0.55, wear: 0.42 });
  body.chamferBox(-30.0, 10.0, 40.0, 71.0, 33.8, 38.0, 'concrete_light', { b: 0.35, wear: 0.42 });
  for (const wx of [-20.0, -10.0, 0.0]) {
    body.chamferBox(wx - 2.6, wx + 2.6, 68.5, 69.8, 18.0, 29.0, 'soviet_dark', { b: 0.15, wear: 0.35 });
    body.chamferBox(wx - 3.2, wx + 3.2, 68.8, 70.0, 28.5, 30.2, 'concrete_light', { b: 0.12, wear: 0.4 });
  }
  addLouverVent(body, [-28.2, 55.0, 20.0], [-1, 0, 0], 14.0, 10.0, 5, 'soviet_dark', 'steel');
  // Twin stout industrial foundry smokestacks flanking NE side of tower
  for (const [sx, sy] of [[22.0, 54.0], [22.0, 64.0]]) {
    body.cylinder([sx, sy, 3.2], [sx, sy, 48.0], 5.6, 4.2, 'soviet_iron', 12, true, true, 0.46);
    body.torus([sx, sy, 47.0], 4.4, 0.75, 'team_bright', 12, 6, { wear: 0.45 });
    body.cylinder([sx, sy, 46.8], [sx, sy, 48.3], 3.4, 3.4, 'charred', 10, true, true, 0.1);
  }
  if (!damaged) {
    body.cylinder([-10.0, 55.0, 37.5], [-10.0, 55.0, 43.0], 12.2, 11.4, 'team_bright', 16, true, true, 0.40);
    body.sphere([-10.0, 55.0, 51.0], 12.2, 'dome_gold', 18, 12, 0.15);
    body.cylinder([-10.0, 55.0, 60.0], [-10.0, 55.0, 74.0], 2.8, 0.55, 'dome_gold', 10, true, true, 0.2);
    body.sphere([-10.0, 55.0, 74.8], 2.4, 'lamp_red', 10, 6, 0.0);
  } else {
    body.cylinder([-10.0, 55.0, 37.5], [-10.0, 55.0, 47.0], 11.5, 7.2, 'charred_metal', 14, true, true, 0.72);
  }

  // Main long heavy Soviet armored brick & steel vehicle assembly hall
  body.chamferBox(-30.0, 30.0, -48.0, 44.0, 3.2, 28.5, 'soviet_iron', { b: 0.65, wear: 0.44 });
  body.chamferBox(-26.0, 26.0, -45.0, 42.0, 28.0, 32.8, 'concrete_light', { b: 0.45, wear: 0.38 });
  // Signature industrial SAWTOOTH roof skylights & roof exhaust ducts (no bare flat slab!)
  for (let i = 0; i < 4; i++) {
    const sy0 = -38.0 + i * 19.0;
    const isBroken = damaged && i === 2;
    body.chamferBox(-21.0, 21.0, sy0, sy0 + 13.5, 32.5, isBroken ? 34.0 : 39.2, isBroken ? 'charred_metal' : 'soviet_iron', { b: 0.45, wear: 0.45 });
    body.chamferBox(-19.5, 19.5, sy0 - 0.6, sy0 + 1.2, 33.5, isBroken ? 34.2 : 38.2, isBroken ? 'charred' : 'lamp_amber', { b: 0.12, wear: 0.0 });
    body.chamferBox(-21.6, 21.6, sy0 + 11.5, sy0 + 14.0, 38.0, isBroken ? 34.4 : 40.2, 'team_bright', { b: 0.25, wear: 0.42 });
  }
  addFlangedPipe(body, [[23.0, -42.0, 34.0], [23.0, 46.0, 34.0]], 1.4, 'steel', 'soviet_dark', 8);
  addHandrailRun(body, [-25.0, -44.0, 32.8], [-25.0, 40.0, 32.8], 3.2, { postSpacing: 10.5 });
  addCagedLadder(body, 30.2, 34.0, 3.2, 32.5, [1, 0], 2.2);

  // 3 pairs of bold team-colored vertical industrial buttress vents with recessed steel louvers
  for (const vy of [-24.0, 2.0, 28.0]) {
    for (const sx of [-1, 1]) {
      const broken = damaged && vy === 2.0 && sx === -1;
      body.chamferBox(sx * 28.5 - 5.8, sx * 28.5 + 5.8, vy - 7.8, vy + 7.8, 3.2, broken ? 18.0 : 38.5, broken ? 'charred_metal' : 'team', { b: 0.45, wear: 0.42 });
      body.chamferBox(sx * 33.8 - 3.6, sx * 33.8 + 3.6, vy - 5.8, vy + 5.8, 3.2, 13.0, 'team_bright', { b: 0.25, wear: 0.45 });
      if (!broken) {
        addLouverVent(body, [sx * 34.6, vy, 26.0], [sx, 0, 0], 9.5, 11.0, 5, 'soviet_dark', 'steel');
      }
    }
  }

  // Front SE (-Y) sloped brick armored portal, heavy lintel, safety bollards & rollout ramp
  body.chamferBox(-26.0, 26.0, -53.0, -44.0, 3.2, 30.0, 'brick', { b: 0.45, wear: 0.45 });
  body.chamferBox(-27.2, 27.2, -53.8, -43.5, 28.5, 32.2, 'soviet_dark', { b: 0.32, wear: 0.5 });
  body.chamferBox(-19.5, 19.5, -50.0, -40.0, 3.4, 25.0, 'charred', { b: 0.15, wear: 0.2 });
  body.chamferBox(-24.0, 24.0, -72.0, -50.0, 3.0, 4.6, 'asphalt', { b: 0.2, wear: 0.35 });
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 24.5 - 2.6, sx * 24.5 + 2.6, -70.0, -52.0, 3.2, 8.2, 'hazard_yellow', { b: 0.22, wear: 0.45 });
    body.cylinder([sx * 25.0, -55.0, 3.2], [sx * 25.0, -55.0, 10.8], 1.45, 1.3, 'hazard_yellow', 10, true, true, 0.48);
    body.chamferBox(sx * 22.0 - 1.6, sx * 22.0 + 1.6, -54.2, -52.8, 28.8, 31.4, damaged && sx < 0 ? 'charred' : 'lamp_red', { b: 0.1, wear: 0.0 });
  }
  // Animated heavy ribbed iron blast gate
  gate.chamferBox(-19.0, 19.0, -52.5, -49.5, 4.0, 25.0, 'soviet_dark', { b: 0.35, wear: 0.52 });
  gate.chamferBox(-16.5, 16.5, -53.1, -52.0, 11.0, 20.0, 'team_bright', { b: 0.15, wear: 0.42 });
  gate.chamferBox(-18.5, 18.5, -53.1, -52.0, 4.4, 7.2, 'hazard_yellow', { b: 0.1, wear: 0.45 });

  if (damaged) {
    addBlastCraterRubble(body, 0.0, -6.0, 33.5, 8.8, true);
  }

  return {
    id: damaged ? 'NAWEAP_DAMAGED' : 'NAWEAP',
    faction: 'soviet',
    footprint: [3, 5],
    baseSpan: [90.0, 148.0],
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'gate', mesh: gate, anim: { type: 'door_lift', lift: 18.0 } },
    ],
    neons: damaged ? [
      { pos: [0.0, 36.0, 8.0], col: [1.0, 0.36, 0.08], rad: 12.0, powerDriven: false },
    ] : [
      { pos: [-10.0, 74.8, -55.0], col: [1.0, 0.24, 0.16], rad: 7.0, powerDriven: true },
    ],
    fireSites: [
      { pos: [0.0, 36.0, 8.0], scale: 1.2 },
      { pos: [-10.0, 48.0, -55.0], scale: 1.0 },
      { pos: [-28.0, 18.0, -2.0], scale: 0.9 },
    ],
  };
}

// ============================================================================
// 5. GAAIRC — Allied Airforce Command HQ (3x2, 4 helipads + ATC tower catwalk)
// ============================================================================
export function buildGaairc({ damaged = false } = {}) {
  const body = new PbrMesh();
  const radar = new PbrMesh();
  addPad(body, 32.0, 46.0, 3.0, false, true);

  // NW (+Y) multi-cylinder Allied ATC control tower with catwalk balcony & recessed louvers
  body.cylinder([0.0, 26.0, 3.0], [0.0, 26.0, 34.0], 14.2, 12.0, 'allied_white', 18, true, true, 0.36);
  body.torus([0.0, 26.0, 18.0], 13.4, 0.9, 'allied_steel', 18, 6, { wear: 0.42 });
  body.torus([0.0, 26.0, 31.2], 12.5, 1.2, 'team_bright', 18, 8, { wear: 0.4 });
  addCircularCatwalk(body, 0.0, 26.0, 33.2, 12.0, 15.8, -Math.PI, Math.PI, 16);
  // Panoramic blue tinted ATC glass cab with vertical mullions
  body.cylinder([0.0, 26.0, 34.0], [0.0, 26.0, 42.0], 12.0, 13.8, 'glass_blue', 16, true, true, 0.14);
  for (let k = 0; k < 8; k++) {
    const a = (k / 8) * Math.PI * 2;
    body.cylinder([Math.cos(a) * 12.2, 26.0 + Math.sin(a) * 12.2, 34.0], [Math.cos(a) * 14.0, 26.0 + Math.sin(a) * 14.0, 42.0], 0.55, 0.55, 'allied_trim', 6, true, true, 0.45);
  }
  body.cylinder([0.0, 26.0, 42.0], [0.0, 26.0, 45.8], 14.5, 11.0, 'allied_steel', 16, true, true, 0.42);
  body.torus([0.0, 26.0, 42.4], 14.4, 0.85, 'team_bright', 16, 6, { wear: 0.4 });
  addCagedLadder(body, 13.6, 26.0, 3.0, 33.0, [1, 0], 2.0);

  // Secondary comms drum + flanged duct + whip antenna mast array
  body.cylinder([-18.5, 30.0, 3.0], [-18.5, 30.0, 24.0], 9.8, 9.0, 'allied_white', 16, true, true, 0.38);
  body.torus([-18.5, 30.0, 20.0], 9.4, 0.95, 'team', 16, 6, { wear: 0.4 });
  addFlangedPipe(body, [[-12.0, 28.0, 16.0], [-9.0, 26.0, 16.0]], 1.4, 'silver', 'allied_trim', 8);
  addControlCabinet(body, 19.0, 28.0, 3.0, 6.2, 4.6, 9.2, 'lamp_cyan');
  for (const [ax, ay, ah] of [[15.0, 36.0, 50.0], [20.5, 36.0, 44.0], [25.0, 33.0, 38.0]]) {
    body.cylinder([ax, ay, 3.0], [ax, ay, damaged ? 24.0 : ah], 0.85, 0.42, 'silver', 8, true, true, 0.35);
    body.torus([ax, ay, 22.0], 1.6, 0.35, 'team_bright', 10, 6, { wear: 0.4 });
  }

  // Rotating high-detail lattice Allied ATC radar bar + secondary mini-dish
  radar.cylinder([0.0, 26.0, 45.2], [0.0, 26.0, 51.0], 2.6, 2.0, 'allied_steel', 12, true, true, 0.45);
  addSteelTrussSpan(radar, [-13.5, 26.0, 53.2], [13.5, 26.0, 53.2], 2.2, 2.4, {
    bays: 5, matChord: 'allied_white', matBrace: 'team_bright',
  });
  radar.chamferBox(-12.5, 12.5, 23.6, 24.8, 51.2, 55.4, 'team_bright', { b: 0.15, wear: 0.35 });
  radar.sphere([0.0, 26.0, 57.5], 1.4, 'lamp_red', 8, 6, 0.0);

  // SE (-Y) 2x2 Quad Harrier Landing Pad Deck with precision touchdown rings, beacons & perimeter safety rail
  body.chamferBox(-29.0, 29.0, -44.5, 9.0, 3.0, 4.5, 'allied_steel', { b: 0.25, wear: 0.38 });
  body.chamferBox(-28.0, 28.0, -19.5, -16.5, 4.4, 5.0, 'hazard_yellow', { b: 0.08, wear: 0.35 });
  body.chamferBox(-1.6, 1.6, -43.5, 8.0, 4.4, 5.0, 'hazard_yellow', { b: 0.08, wear: 0.35 });
  for (const px of [-14.2, 14.2]) {
    for (const py of [-31.0, -5.0]) {
      body.chamferBox(px - 10.8, px + 10.8, py - 10.8, py + 10.8, 4.2, 4.75, 'team', { b: 0.15, wear: 0.38 });
      body.chamferBox(px - 8.8, px + 8.8, py - 8.8, py + 8.8, 4.6, 5.1, 'asphalt', { b: 0.12, wear: 0.35 });
      body.torus([px, py, 5.15], 6.4, 0.45, 'hazard_yellow', 18, 6, { wear: 0.35 });
      // Corner landing guide lights
      for (const lx of [-8.8, 8.8]) {
        for (const ly of [-8.8, 8.8]) {
          body.cylinder([px + lx, py + ly, 4.8], [px + lx, py + ly, 6.2], 0.55, 0.45, damaged && px < 0 ? 'charred' : 'lamp_cyan', 6, true, true, 0.0);
        }
      }
    }
  }
  addHandrailRun(body, [-29.0, -43.0, 4.5], [-29.0, 8.0, 4.5], 2.6, { postSpacing: 10.0 });
  addHandrailRun(body, [29.0, -43.0, 4.5], [29.0, 8.0, 4.5], 2.6, { postSpacing: 10.0 });
  if (damaged) {
    addBlastCraterRubble(body, -14.0, -31.0, 4.8, 6.4, true);
  }

  return {
    id: damaged ? 'GAAIRC_DAMAGED' : 'GAAIRC',
    faction: 'allied',
    footprint: [2, 3],
    baseSpan: [64.0, 92.0],
    buildBaseY: 3.0,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'radar', mesh: radar, anim: damaged ? null : { type: 'spin_y', speed: 2.2, pivot: [0.0, 50.0, -26.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [0.0, 57.5, -26.0], col: [1.0, 0.28, 0.16], rad: 5.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [-14.0, 6.0, 31.0], scale: 0.9 },
      { pos: [0.0, 42.0, -26.0], scale: 0.85 },
    ],
  };
}

// ============================================================================
// 6. NARADR — Soviet Radar Tower (2x2, armored bunker + TRUE concave parabolic dish!)
// ============================================================================
export function buildNaradr({ damaged = false } = {}) {
  const body = new PbrMesh();
  const dish = new PbrMesh();
  addPad(body, 28.0, 28.0, 3.2, true, true);

  // Heavy circular Soviet armored concrete command bunker + 4 sloped buttresses + louvers + ladder
  body.cylinder([0, 0, 3.2], [0, 0, 16.0], 21.8, 19.2, 'concrete', 18, true, true, 0.42);
  body.torus([0, 0, 15.8], 19.0, 2.0, 'team_bright', 18, 8, { wear: 0.42 });
  addGearRing(body, 0, 0, 16.5, 20.0, 12.2, 14.5, 18, 'soviet_dark', 'steel');
  body.cylinder([0, 0, 16.0], [0, 0, 24.5], 11.8, 8.2, 'hazard_yellow', 16, true, true, 0.35);
  body.torus([0, 0, 24.2], 8.5, 0.9, 'soviet_iron', 16, 6, { wear: 0.46 });
  for (let k = 0; k < 4; k++) {
    const a = k * (Math.PI / 2) + Math.PI / 4;
    const ca = Math.cos(a), sa = Math.sin(a);
    body.chamferBeam(
      [ca * 16.5, sa * 16.5, 14.8],
      [ca * 26.8, sa * 26.8, 3.2],
      4.0, 3.2, 4.6, 3.6, 'team', 'soviet_dark', [ca, sa, 0.6], 0.45
    );
  }
  addLouverVent(body, [0.0, -20.8, 9.5], [0, -1, 0], 9.5, 6.5, 4, 'soviet_dark', 'steel');
  addControlCabinet(body, -20.5, 0.0, 3.2, 4.8, 6.0, 8.2, 'lamp_amber');
  addCagedLadder(body, 0.0, 21.0, 3.2, 16.2, [0, 1], 2.0);
  addCircularCatwalk(body, 0.0, 0.0, 16.2, 14.2, 18.8, -Math.PI * 0.8, Math.PI * 0.8, 14);

  // Rotating TRUE concave Soviet parabolic radar dish with 8 rear truss ribs & tripod feed horn!
  dish.cylinder([0, 0, 24.0], [0, 0, 32.5], 4.8, 3.8, 'soviet_iron', 14, true, true, 0.45);
  dish.chamferBox(-6.0, 4.0, -4.5, 4.5, 31.0, 38.0, 'soviet_dark', { b: 0.35, wear: 0.48 });
  addParabolicDish(dish, [2.0, 0.0, 39.5], [0.80, 0.0, 0.60], 19.5, 5.8, {
    matFace: 'concrete_light',
    matBack: 'soviet_iron',
    matRim: 'team_bright',
    matStrut: 'steel',
    matBeacon: 'lamp_amber',
    segs: 20,
    damaged,
  });

  if (damaged) {
    addBlastCraterRubble(body, -14.0, -12.0, 3.5, 5.8, true);
  }

  return {
    id: damaged ? 'NARADR_DAMAGED' : 'NARADR',
    faction: 'soviet',
    footprint: [2, 2],
    baseSpan: [56.0, 56.0],
    buildBaseY: 3.2,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'radar', mesh: dish, anim: damaged ? null : { type: 'spin_y', speed: 1.4, pivot: [0.0, 28.0, 0.0] } },
    ],
    neons: damaged ? [] : [
      { pos: [0.0, 44.0, 0.0], col: [1.0, 0.68, 0.22], rad: 6.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [-14.0, 8.0, 12.0], scale: 0.9 },
      { pos: [2.0, 34.0, 0.0], scale: 0.85 },
    ],
  };
}

// ============================================================================
// 7. GAYARD — Allied Naval Shipyard (4x4, recessed drydock basin + truss gantry crane!)
// ============================================================================
export function buildGayard({ damaged = false } = {}) {
  const body = new PbrMesh();
  const crane = new PbrMesh();

  // U-shaped armored floating drydock pontoons framing a REAL recessed deep-water ship slipway!
  // Left & Right side pontoon piers + Rear quay + Recessed deep water basin
  body.chamferBox(-56.0, -30.0, -56.0, 56.0, 0.0, 6.2, 'allied_steel', { b: 0.45, wear: 0.4 });
  body.chamferBox(30.0, 56.0, -56.0, 56.0, 0.0, 6.2, 'allied_steel', { b: 0.45, wear: 0.4 });
  body.chamferBox(-32.0, 32.0, 22.0, 56.0, 0.0, 6.2, 'allied_steel', { b: 0.45, wear: 0.4 });
  body.chamferBox(-32.0, 32.0, -54.0, 24.0, 0.0, 2.2, 'water_dock', { b: 0.1, wear: 0.05 });
  // Yellow safety quay coping & mooring bollards along both slipway walls
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 31.0 - 1.4, sx * 31.0 + 1.4, -54.0, 22.0, 5.8, 6.8, 'hazard_yellow', { b: 0.12, wear: 0.44 });
    addHandrailRun(body, [sx * 54.0, -52.0, 6.2], [sx * 54.0, 52.0, 6.2], 3.4, { postSpacing: 13.0 });
    for (const my of [-44.0, -24.0, -4.0, 16.0]) {
      body.cylinder([sx * 33.8, my, 6.2], [sx * 33.8, my, 9.5], 1.35, 1.15, 'allied_trim', 8, true, true, 0.5);
      body.torus([sx * 33.8, my, 9.2], 1.45, 0.45, 'hazard_yellow', 8, 6, { wear: 0.45 });
    }
    // Side slipway repair workshops with louver vents
    body.chamferBox(sx * 43.0 - 9.0, sx * 43.0 + 9.0, -22.0, 18.0, 6.2, 20.0, 'allied_white', { b: 0.42, wear: 0.36 });
    body.chamferBox(sx * 43.0 - 7.8, sx * 43.0 + 7.8, -20.0, 16.0, 19.6, 22.8, 'team_bright', { b: 0.25, wear: 0.38 });
    addLouverVent(body, [sx * 33.8, -2.0, 13.5], [-sx, 0, 0], 18.0, 6.8, 4, 'allied_trim', 'steel');
  }
  addHandrailRun(body, [-30.0, 23.0, 6.2], [30.0, 23.0, 6.2], 3.4, { postSpacing: 10.0 });

  // 4 signature corner cylindrical Allied naval pontoon control towers with beacon domes & catwalks
  for (const [cx, cy, broken] of [[-43, -44, false], [43, -44, damaged], [-43, 44, false], [43, 44, false]]) {
    const h = broken ? 24.0 : 38.0;
    body.cylinder([cx, cy, 5.5], [cx, cy, h], 11.8, 10.2, broken ? 'charred_metal' : 'allied_white', 16, true, true, 0.36);
    body.torus([cx, cy, 18.0], 11.4, 0.9, 'allied_steel', 16, 6, { wear: 0.44 });
    body.torus([cx, cy, h - 1.5], 10.6, 1.5, 'team_bright', 16, 8, { wear: 0.42 });
    if (!broken) {
      body.cylinder([cx, cy, h], [cx, cy, h + 4.5], 8.2, 8.8, 'glass_blue', 14, true, true, 0.14);
      body.cylinder([cx, cy, h + 4.4], [cx, cy, h + 6.4], 9.2, 6.2, 'allied_steel', 14, true, true, 0.42);
      body.sphere([cx, cy, h + 7.8], 1.5, 'lamp_cyan', 8, 6, 0.0);
    }
  }
  // Overhead steel truss drydock bridge arch spanning the rear slipway!
  addSteelTrussSpan(body, [-43.0, 42.0, 34.0], [43.0, 42.0, 34.0], 3.0, 3.2, {
    bays: 8, matChord: 'allied_steel', matBrace: 'silver',
  });

  // Central Allied naval command tower & slewing gear ring
  body.cylinder([0.0, 38.0, 6.0], [0.0, 38.0, 44.0], 16.5, 13.0, 'allied_white', 16, true, true, 0.38);
  body.torus([0.0, 38.0, 30.0], 15.2, 1.4, 'team', 16, 8, { wear: 0.4 });
  addCircularCatwalk(body, 0.0, 38.0, 36.0, 13.2, 17.5, -Math.PI, Math.PI, 14);
  addGearRing(body, 0.0, 38.0, 43.8, 47.2, 10.0, 12.2, 16, 'allied_trim', 'steel');
  addCagedLadder(body, 0.0, 22.0, 6.0, 36.0, [0, -1], 2.2);

  // Rotating high-detail steel truss shipyard crane boom + yellow operator cab + suspended hook!
  crane.chamferBox(-6.5, 6.5, 31.0, 45.0, 47.0, 56.0, 'hazard_yellow', { b: 0.38, wear: 0.44 });
  crane.chamferBox(-5.2, 5.2, 29.8, 31.6, 50.0, 54.5, 'glass_blue', { b: 0.12, wear: 0.12 });
  addSteelTrussSpan(crane, [0.0, 36.0, 55.5], [0.0, -22.0, 68.0], 2.6, 2.8, {
    bays: 7, matChord: 'hazard_yellow', matBrace: 'allied_steel',
  });
  addSteelTrussSpan(crane, [0.0, 42.0, 55.5], [0.0, 54.0, 58.0], 2.4, 2.2, {
    bays: 2, matChord: 'allied_steel', matBrace: 'silver',
  });
  crane.chamferBox(-5.0, 5.0, 51.0, 56.5, 53.5, 59.0, 'concrete_dark', { b: 0.3, wear: 0.48 }); // Counterweight
  // Hanging hoist cables & heavy steel hook over drydock basin
  crane.cylinder([-1.6, -18.0, 65.0], [-1.6, -18.0, 32.0], 0.38, 0.38, 'steel', 6, true, true, 0.3);
  crane.cylinder([1.6, -18.0, 65.0], [1.6, -18.0, 32.0], 0.38, 0.38, 'steel', 6, true, true, 0.3);
  crane.chamferBox(-3.2, 3.2, -20.5, -15.5, 28.0, 33.0, 'hazard_yellow', { b: 0.25, wear: 0.48 });

  if (damaged) {
    addBlastCraterRubble(body, 42.0, -42.0, 24.0, 6.8, true);
  }

  return {
    id: damaged ? 'GAYARD_DAMAGED' : 'GAYARD',
    faction: 'allied',
    footprint: [4, 4],
    baseSpan: [116.0, 116.0],
    buildBaseY: 2.0,
    buildGlow: [0.35, 0.84, 1.0],
    armorTex: 'tactical_composite_armor_tex.png',
    panelMap: 'mtnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'crane', mesh: crane, anim: damaged ? null : { type: 'sway_y', speed: 0.55, amp: 0.45, pivot: [0.0, 50.0, -38.0] } },
    ],
    neons: [
      { pos: [0.0, 57.0, -38.0], col: [0.38, 0.88, 1.0], rad: 7.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [43.0, 26.0, 44.0], scale: 1.1 },
      { pos: [0.0, 44.0, -38.0], scale: 1.0 },
    ],
  };
}

// ============================================================================
// 8. NAYARD — Soviet Naval Yard (4x4, heavy armored drydock + truss gantry crane!)
// ============================================================================
export function buildNayard({ damaged = false } = {}) {
  const body = new PbrMesh();
  const crane = new PbrMesh();

  // Heavy Soviet U-shaped armored drydock pontoons framing a REAL recessed deep-water submarine slipway!
  body.chamferBox(-56.0, -30.0, -56.0, 56.0, 0.0, 6.5, 'soviet_iron', { b: 0.5, wear: 0.42 });
  body.chamferBox(30.0, 56.0, -56.0, 56.0, 0.0, 6.5, 'soviet_iron', { b: 0.5, wear: 0.42 });
  body.chamferBox(-32.0, 32.0, 20.0, 56.0, 0.0, 6.5, 'soviet_iron', { b: 0.5, wear: 0.42 });
  // Exterior red waterline stripe strictly along outer pontoon hulls (never covering center water slipway!)
  body.chamferBox(-57.0, -29.4, -57.0, 57.0, 1.5, 4.0, 'team_bright', { b: 0.2, wear: 0.45 });
  body.chamferBox(29.4, 57.0, -57.0, 57.0, 1.5, 4.0, 'team_bright', { b: 0.2, wear: 0.45 });
  body.chamferBox(-32.0, 32.0, 55.2, 57.0, 1.5, 4.0, 'team_bright', { b: 0.2, wear: 0.45 });
  body.chamferBox(-30.2, 30.2, -54.0, 20.4, 0.0, 2.2, 'water_dock', { b: 0.1, wear: 0.05 });

  // Slipway edge safety kerbs, bollards, handrails & submarine side repair sheds
  for (const sx of [-1, 1]) {
    body.chamferBox(sx * 30.8 - 1.4, sx * 30.8 + 1.4, -54.0, 20.0, 6.2, 7.2, 'hazard_yellow', { b: 0.12, wear: 0.46 });
    addHandrailRun(body, [sx * 54.0, -52.0, 6.5], [sx * 54.0, 52.0, 6.5], 3.4, { postSpacing: 13.0 });
    for (const my of [-42.0, -22.0, -2.0, 14.0]) {
      body.cylinder([sx * 33.8, my, 6.5], [sx * 33.8, my, 9.8], 1.45, 1.25, 'soviet_dark', 8, true, true, 0.5);
    }
    body.chamferBox(sx * 43.0 - 9.0, sx * 43.0 + 9.0, -20.0, 18.0, 6.5, 20.5, 'brick', { b: 0.45, wear: 0.44 });
    body.chamferBox(sx * 43.0 - 8.2, sx * 43.0 + 8.2, -18.5, 16.5, 20.0, 23.2, 'soviet_iron', { b: 0.3, wear: 0.46 });
    addLouverVent(body, [sx * 33.8, -1.0, 13.8], [-sx, 0, 0], 18.0, 7.2, 4, 'soviet_dark', 'steel');
  }
  addHandrailRun(body, [-30.0, 21.0, 6.5], [30.0, 21.0, 6.5], 3.4, { postSpacing: 10.0 });

  // 4 iconic Soviet brick/concrete corner winch towers with louvered vents, intakes & red roof caps
  for (const [cx, cy, broken] of [[-43, -42, false], [43, -42, damaged], [-43, 42, false], [43, 42, false]]) {
    const h = broken ? 22.0 : 38.0;
    body.chamferBox(cx - 11.5, cx + 11.5, cy - 11.5, cy + 11.5, 6.2, h, broken ? 'charred_metal' : 'brick', { b: 0.45, wear: 0.45 });
    body.chamferBox(cx - 12.2, cx + 12.2, cy - 12.2, cy + 12.2, 18.0, 20.5, 'concrete_light', { b: 0.25, wear: 0.42 });
    if (!broken) {
      body.chamferBox(cx - 10.5, cx + 10.5, cy - 10.5, cy + 10.5, h - 0.5, h + 5.2, 'team', { b: 0.35, wear: 0.42 });
      body.sphere([cx, cy, h + 6.5], 1.5, 'lamp_red', 8, 6, 0.0);
    }
    // Heavy flanged ballast intake pipes with handwheel valves descending into dock water
    const inDir = cx > 0 ? -1 : 1;
    addFlangedPipe(body, [[cx + inDir * 11.5, cy, 18.0], [cx + inDir * 15.5, cy, 12.0], [cx + inDir * 15.5, cy, 0.5]], 2.1, 'soviet_dark', 'steel', 8);
    addValveWheel(body, [cx + inDir * 15.5, cy - 2.2, 12.0], [0, -1, 0], 1.9, 'hazard_orange', 'steel');
  }
  // Overhead heavy Soviet steel truss bridge linking rear winch towers
  addSteelTrussSpan(body, [-43.0, 42.0, 33.0], [43.0, 42.0, 33.0], 3.2, 3.4, {
    bays: 8, matChord: 'soviet_iron', matBrace: 'team',
  });

  // Rear submarine maintenance workshop & crane slewing pedestal
  body.chamferBox(-26.0, 26.0, 24.0, 52.0, 6.5, 31.0, 'soviet_iron', { b: 0.5, wear: 0.45 });
  addLouverVent(body, [0.0, 23.8, 19.0], [0, -1, 0], 24.0, 9.5, 5, 'soviet_dark', 'steel');
  body.cylinder([0.0, 38.0, 30.5], [0.0, 38.0, 44.0], 11.8, 9.5, 'team', 14, true, true, 0.42);
  addGearRing(body, 0.0, 38.0, 43.8, 47.0, 8.8, 10.8, 16, 'soviet_dark', 'steel');

  // Rotating heavy Soviet truss crane boom + cab + counterweight + hanging hoist hook!
  crane.chamferBox(-6.5, 6.5, 31.5, 45.0, 46.8, 55.5, 'soviet_dark', { b: 0.35, wear: 0.48 });
  crane.chamferBox(-5.0, 5.0, 30.2, 32.0, 49.5, 54.0, 'lamp_amber', { b: 0.1, wear: 0.0 });
  addSteelTrussSpan(crane, [0.0, 36.0, 55.0], [0.0, -20.0, 66.0], 2.8, 3.0, {
    bays: 7, matChord: 'hazard_yellow', matBrace: 'soviet_dark',
  });
  crane.chamferBox(-5.2, 5.2, 46.0, 53.0, 51.0, 57.5, 'team_bright', { b: 0.3, wear: 0.45 });
  crane.cylinder([-1.6, -16.0, 63.0], [-1.6, -16.0, 32.0], 0.42, 0.42, 'steel', 6, true, true, 0.3);
  crane.cylinder([1.6, -16.0, 63.0], [1.6, -16.0, 32.0], 0.42, 0.42, 'steel', 6, true, true, 0.3);
  crane.chamferBox(-3.4, 3.4, -18.5, -13.5, 28.0, 33.2, 'hazard_yellow', { b: 0.25, wear: 0.5 });

  if (damaged) {
    addBlastCraterRubble(body, 42.0, -40.0, 22.0, 6.8, true);
  }

  return {
    id: damaged ? 'NAYARD_DAMAGED' : 'NAYARD',
    faction: 'soviet',
    footprint: [4, 4],
    baseSpan: [116.0, 116.0],
    buildBaseY: 2.0,
    buildGlow: [1.0, 0.54, 0.22],
    armorTex: 'heavy_industrial_armor_tex.png',
    panelMap: 'htnk_surface.res',
    parts: [
      { name: 'body', mesh: body, anim: null },
      { name: 'crane', mesh: crane, anim: damaged ? null : { type: 'sway_y', speed: 0.5, amp: 0.4, pivot: [0.0, 50.0, -38.0] } },
    ],
    neons: [
      { pos: [0.0, 56.0, -38.0], col: [1.0, 0.38, 0.16], rad: 7.5, powerDriven: true },
    ],
    fireSites: [
      { pos: [43.0, 24.0, 42.0], scale: 1.1 },
      { pos: [0.0, 34.0, -38.0], scale: 1.0 },
    ],
  };
}

export const RA2_ECONOMY_BUILDERS = [
  buildGarefn, () => buildGarefn({ damaged: true }),
  buildNarefn, () => buildNarefn({ damaged: true }),
  buildGaweap, () => buildGaweap({ damaged: true }),
  buildNaweap, () => buildNaweap({ damaged: true }),
  buildGaairc, () => buildGaairc({ damaged: true }),
  buildNaradr, () => buildNaradr({ damaged: true }),
  buildGayard, () => buildGayard({ damaged: true }),
  buildNayard, () => buildNayard({ damaged: true }),
];
