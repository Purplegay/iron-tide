// High-detail industrial architectural kitbashing helpers built on PbrMesh
// for next-gen RTS 3D RA2 structures (flanged pipes, handwheels, caged ladders,
// safety handrails, louver vents, gears, hydraulic pistons, cooling fan wells, corrugated arch halls).

import { add, sub, mul, unit, len, cross } from './pbr_mesh_core.mjs';

// Multi-tier industrial concrete pad with beveled curb, corner steel anchor bollards & recessed drain grates
export function addDetailedPad(m, hx, hy, h = 3.0, {
  matSlab = 'concrete',
  matCurb = 'concrete_dark',
  matLight = 'concrete_light',
  matSteel = 'allied_trim',
  grates = true,
} = {}) {
  // Ground skirt bevel
  m.chamferBox(-hx - 0.8, hx + 0.8, -hy - 0.8, hy + 0.8, 0.0, h * 0.42, matCurb, { b: 0.55, wear: 0.36 });
  // Main concrete deck
  m.chamferBox(-hx, hx, -hy, hy, h * 0.35, h, matSlab, { b: 0.48, wear: 0.28 });
  // Raised perimeter concrete lip curbing on corners & mid-edges
  const cw = Math.min(8.5, hx * 0.28);
  for (const sx of [-1, 1]) {
    for (const sy of [-1, 1]) {
      const cx = sx * (hx - 2.0);
      const cy = sy * (hy - 2.0);
      // Heavy steel corner bumper + bolted anchor plate
      m.chamferBox(cx - 2.2, cx + 2.2, cy - 2.2, cy + 2.2, h * 0.5, h + 0.85, matSteel, { b: 0.28, wear: 0.58 });
      m.chamferBox(cx - 1.3, cx + 1.3, cy - 1.3, cy + 1.3, h + 0.75, h + 1.45, 'hazard_yellow', { b: 0.16, wear: 0.45 });
      // Perimeter concrete kerb blocks flanking the corner
      m.chamferBox(sx * (hx - cw), sx * (hx - 3.6), sy * (hy - 1.6), sy * (hy - 0.2), h - 0.2, h + 0.65, matLight, { b: 0.18, wear: 0.38 });
      m.chamferBox(sx * (hx - 1.6), sx * (hx - 0.2), sy * (hy - cw), sy * (hy - 3.6), h - 0.2, h + 0.65, matLight, { b: 0.18, wear: 0.38 });
    }
  }
  // Recessed steel drainage grates along slab edges
  if (grates) {
    for (const s of [-1, 1]) {
      m.chamferBox(-8.0, 8.0, s * (hy - 4.2) - 1.3, s * (hy - 4.2) + 1.3, h - 0.18, h + 0.18, 'soviet_dark', { b: 0.08, wear: 0.4 });
      for (let gx = -6.8; gx <= 6.8; gx += 2.25) {
        m.chamferBox(gx - 0.35, gx + 0.35, s * (hy - 4.2) - 1.15, s * (hy - 4.2) + 1.15, h + 0.05, h + 0.26, 'steel', { b: 0.06, wear: 0.58 });
      }
    }
  }
}

// Industrial pipe run with bolted flange collars at every bend & endpoint
export function addFlangedPipe(m, pts, r, matPipe = 'allied_white', matFlange = 'allied_steel', segs = 12) {
  m.tubeStrip(pts, r, matPipe, segs);
  for (let i = 0; i < pts.length; i++) {
    const p = pts[i];
    let dir;
    if (i === 0) dir = unit(sub(pts[1], pts[0]));
    else if (i === pts.length - 1) dir = unit(sub(pts[i], pts[i - 1]));
    else dir = unit(sub(pts[i + 1], pts[i - 1]));
    const a = sub(p, mul(dir, r * 0.42));
    const b = add(p, mul(dir, r * 0.42));
    m.cylinder(a, b, r * 1.48, r * 1.48, matFlange, Math.max(10, segs), true, true, 0.18);
  }
}

// Red industrial handwheel valve mounted on a pipe stem
export function addValveWheel(m, center, axis = [0, 0, 1], r = 1.65, matWheel = 'hazard_orange', matStem = 'steel') {
  const ax = unit(axis);
  const ref = Math.abs(ax[2]) < 0.9 ? [0, 0, 1] : [1, 0, 0];
  const u = unit(cross(ax, ref));
  const v = unit(cross(ax, u));
  // Stem & bonnet
  m.cylinder(sub(center, mul(ax, r * 0.85)), add(center, mul(ax, r * 0.2)), r * 0.28, r * 0.24, matStem, 8, true, true, 0.15);
  // Wheel rim
  m.torus(center, r, r * 0.18, matWheel, 16, 6, { axis: ax, wear: 0.45 });
  // 4 spokes
  for (let k = 0; k < 4; k++) {
    const ang = (k * Math.PI) / 2;
    const dir = add(mul(u, Math.cos(ang)), mul(v, Math.sin(ang)));
    m.cylinder(center, add(center, mul(dir, r * 0.95)), r * 0.12, r * 0.12, matWheel, 6, true, true, 0.1);
  }
}

// Industrial safety handrail run with stanchions, kickplate & double horizontal rails
export function addHandrailRun(m, p0, p1, height = 4.2, {
  postSpacing = 6.5,
  matRail = 'silver',
  matPost = 'allied_steel',
  matKick = 'hazard_yellow',
} = {}) {
  const d = sub(p1, p0);
  const dist = len(d);
  if (dist < 0.5) return;
  const steps = Math.max(1, Math.round(dist / postSpacing));
  for (let i = 0; i <= steps; i++) {
    const t = i / steps;
    const bx = p0[0] + d[0] * t;
    const by = p0[1] + d[1] * t;
    const bz = p0[2] + d[2] * t;
    m.cylinder([bx, by, bz], [bx, by, bz + height], 0.28, 0.26, matPost, 6, true, true, 0.1);
  }
  // Top rail & mid rail
  m.tubeStrip([[p0[0], p0[1], p0[2] + height], [p1[0], p1[1], p1[2] + height]], 0.24, matRail, 6);
  m.tubeStrip([[p0[0], p0[1], p0[2] + height * 0.52], [p1[0], p1[1], p1[2] + height * 0.52]], 0.18, matRail, 6);
  // Kickplate along bottom
  m.chamferBeam(
    [p0[0], p0[1], p0[2] + 0.35],
    [p1[0], p1[1], p1[2] + 0.35],
    0.22, 0.55, 0.22, 0.55, matKick, matPost, [0, 0, 1], 0.4
  );
}

// Curved circular catwalk + safety railing wrapping a tower at radius R
export function addCircularCatwalk(m, cx, cy, z0, rIn, rOut, angStart, angEnd, segs = 12) {
  const ptsIn = [];
  const ptsOut = [];
  for (let i = 0; i <= segs; i++) {
    const a = angStart + (angEnd - angStart) * (i / segs);
    const ca = Math.cos(a), sa = Math.sin(a);
    ptsIn.push([cx + ca * rIn, cy + sa * rIn, z0]);
    ptsOut.push([cx + ca * rOut, cy + sa * rOut, z0]);
  }
  // Deck segments + steel support brackets beneath
  for (let i = 0; i < segs; i++) {
    const a0 = angStart + (angEnd - angStart) * (i / segs);
    const a1 = angStart + (angEnd - angStart) * ((i + 1) / segs);
    const am = (a0 + a1) * 0.5;
    const pA = [cx + Math.cos(a0) * ((rIn + rOut) * 0.5), cy + Math.sin(a0) * ((rIn + rOut) * 0.5), z0];
    const pB = [cx + Math.cos(a1) * ((rIn + rOut) * 0.5), cy + Math.sin(a1) * ((rIn + rOut) * 0.5), z0];
    m.chamferBeam(pA, pB, (rOut - rIn) * 0.52, 0.52, (rOut - rIn) * 0.52, 0.52, 'allied_trim', 'steel', [0, 0, 1], 0.55);
    if (i % 3 === 0) {
      // Diagonal knee brace underneath catwalk
      m.chamferBeam(
        [cx + Math.cos(am) * (rIn - 0.2), cy + Math.sin(am) * (rIn - 0.2), z0 - 3.6],
        [cx + Math.cos(am) * (rOut - 0.4), cy + Math.sin(am) * (rOut - 0.4), z0 - 0.3],
        0.42, 0.42, 0.36, 0.36, 'allied_steel', 'steel', [Math.cos(am), Math.sin(am), 0], 0.5
      );
    }
  }
  // Outer curved handrail
  for (let i = 0; i <= segs; i += 2) {
    const p = ptsOut[i];
    m.cylinder([p[0], p[1], z0 + 0.3], [p[0], p[1], z0 + 3.8], 0.24, 0.24, 'allied_steel', 6, true, true, 0.08);
  }
  const topRail = ptsOut.map(p => [p[0], p[1], z0 + 3.8]);
  const midRail = ptsOut.map(p => [p[0], p[1], z0 + 2.1]);
  m.tubeStrip(topRail, 0.22, 'silver', 6);
  m.tubeStrip(midRail, 0.16, 'silver', 6);
}

// Vertical caged maintenance ladder
export function addCagedLadder(m, bx, by, z0, z1, outDir, width = 2.6) {
  const n = unit([outDir[0], outDir[1], 0]);
  const t = [-n[1], n[0], 0];
  const hw = width * 0.5;
  // Side rails
  for (const s of [-1, 1]) {
    const rx = bx + t[0] * hw * s + n[0] * 0.8;
    const ry = by + t[1] * hw * s + n[1] * 0.8;
    m.cylinder([rx, ry, z0], [rx, ry, z1], 0.24, 0.24, 'steel', 6, true, true, 0.08);
  }
  // Rungs
  for (let z = z0 + 1.4; z <= z1 - 0.8; z += 2.2) {
    const a = [bx - t[0] * hw + n[0] * 0.8, by - t[1] * hw + n[1] * 0.8, z];
    const b = [bx + t[0] * hw + n[0] * 0.8, by + t[1] * hw + n[1] * 0.8, z];
    m.cylinder(a, b, 0.16, 0.16, 'silver', 6, true, true, 0.05);
  }
  // Safety cage hoops above z0 + 7
  const cageStart = z0 + Math.min(7.5, (z1 - z0) * 0.35);
  for (let z = cageStart; z <= z1 - 1.0; z += 5.0) {
    const hoopPts = [];
    for (let k = 0; k <= 6; k++) {
      const ang = -Math.PI * 0.5 + Math.PI * (k / 6);
      const px = bx + t[0] * Math.sin(ang) * (hw + 0.6) + n[0] * (1.2 + Math.cos(ang) * 2.2);
      const py = by + t[1] * Math.sin(ang) * (hw + 0.6) + n[1] * (1.2 + Math.cos(ang) * 2.2);
      hoopPts.push([px, py, z]);
    }
    m.tubeStrip(hoopPts, 0.16, 'allied_steel', 5);
  }
}

// Recessed louvered ventilation grille with frame & slanted metal slats
export function addLouverVent(m, center, normal, width, height, slats = 5, matFrame = 'allied_trim', matSlat = 'steel') {
  const n = unit(normal);
  const up = Math.abs(n[2]) < 0.9 ? [0, 0, 1] : [1, 0, 0];
  const right = unit(cross(up, n));
  const trueUp = unit(cross(n, right));
  const hw = width * 0.5, hh = height * 0.5;
  const pt = (r, u, d) => add(add(add(center, mul(right, r)), mul(trueUp, u)), mul(n, d));

  // Recessed dark interior backing
  const b0 = pt(-hw, -hh, -0.2);
  const b1 = pt(hw, -hh, -0.2);
  const b2 = pt(hw, hh, -0.2);
  const b3 = pt(-hw, hh, -0.2);
  m.quad(b0, b1, b2, b3, 'dark');

  // 4-sided raised metal border frame
  const fw = 0.42;
  m.chamferBeam(pt(-hw, -hh, 0.3), pt(hw, -hh, 0.3), fw, fw, fw, fw, matFrame, matSlat, trueUp, 0.55);
  m.chamferBeam(pt(-hw, hh, 0.3), pt(hw, hh, 0.3), fw, fw, fw, fw, matFrame, matSlat, trueUp, 0.55);
  m.chamferBeam(pt(-hw, -hh, 0.3), pt(-hw, hh, 0.3), fw, fw, fw, fw, matFrame, matSlat, right, 0.55);
  m.chamferBeam(pt(hw, -hh, 0.3), pt(hw, hh, 0.3), fw, fw, fw, fw, matFrame, matSlat, right, 0.55);

  // Horizontal angled louver blades
  for (let i = 0; i < slats; i++) {
    const u = -hh + height * ((i + 0.5) / slats);
    m.chamferBeam(pt(-hw + 0.4, u, 0.35), pt(hw - 0.4, u, 0.35), 0.36, 0.22, 0.36, 0.22, matSlat, 'silver', trueUp, 0.5);
  }
}

// Field electrical / hydraulic control cabinet with status LEDs & rain hood
export function addControlCabinet(m, cx, cy, z0, sx = 4.2, sy = 2.8, h = 6.2, lampMat = 'lamp_cyan') {
  m.chamferBox(cx - sx * 0.5, cx + sx * 0.5, cy - sy * 0.5, cy + sy * 0.5, z0, z0 + h, 'allied_steel', { b: 0.24, wear: 0.45 });
  // Slanted rain hood cap
  m.chamferBox(cx - sx * 0.56, cx + sx * 0.56, cy - sy * 0.58, cy + sy * 0.58, z0 + h - 0.2, z0 + h + 0.55, 'allied_trim', { b: 0.16, wear: 0.52 });
  // Status screen + indicator lamps on both front-facing walls (-X and -Y)
  m.chamferBox(cx - sx * 0.54, cx - sx * 0.44, cy - sy * 0.3, cy + sy * 0.3, z0 + h * 0.55, z0 + h * 0.80, lampMat, { b: 0.06, wear: 0.1 });
  m.chamferBox(cx - sx * 0.3, cx + sx * 0.3, cy - sy * 0.54, cy - sy * 0.44, z0 + h * 0.55, z0 + h * 0.80, lampMat, { b: 0.06, wear: 0.1 });
}

// Heavy industrial gear ring with physical teeth (great for crane slewing rings & turrets!)
export function addGearRing(m, cx, cy, z0, z1, rInner, rOuter, teeth = 20, mat = 'gunmetal', matEdge = 'steel') {
  m.cylinder([cx, cy, z0], [cx, cy, z1], rInner, rInner, mat, teeth, true, true, 0.10);
  const zm = (z0 + z1) * 0.5;
  const zh = (z1 - z0) * 0.44;
  for (let i = 0; i < teeth; i++) {
    const a = (i / teeth) * Math.PI * 2;
    const p0 = [cx + Math.cos(a) * (rInner - 0.3), cy + Math.sin(a) * (rInner - 0.3), zm];
    const p1 = [cx + Math.cos(a) * rOuter, cy + Math.sin(a) * rOuter, zm];
    const tw = ((Math.PI * rOuter) / teeth) * 0.45;
    m.chamferBeam(p0, p1, tw, zh, tw * 0.72, zh * 0.92, matEdge, 'silver', [0, 0, 1], 0.65);
  }
}

// Hydraulic piston assembly (outer cylinder barrel + gleaming chrome rod + clevis mounts)
export function addHydraulicCylinder(m, a, b, rBarrel = 1.0, matBarrel = 'hazard_orange', matRod = 'chrome') {
  const dir = sub(b, a);
  const mid = add(a, mul(dir, 0.56));
  const collarEnd = add(a, mul(dir, 0.62));
  m.sphere(a, rBarrel * 1.15, 'allied_trim', 8, 6);
  m.sphere(b, rBarrel * 0.95, 'allied_trim', 8, 6);
  m.cylinder(a, mid, rBarrel, rBarrel, matBarrel, 12, true, true, 0.12);
  m.cylinder(mid, collarEnd, rBarrel * 1.24, rBarrel * 1.24, 'allied_trim', 12, true, true, 0.15);
  m.cylinder(mid, b, rBarrel * 0.54, rBarrel * 0.54, matRod, 10, true, true, 0.08);
}

// Deep ventilation cooling drum with hollow fan well, perimeter structural ribs, crossguard & spinning rotor blades
export function addCoolingDrumWithFan(bodyMesh, fanMesh, cx, cy, zBase, height, radius, bladeCount = 8) {
  const zTop = zBase + height;
  // Base plinth ring
  bodyMesh.cylinder([cx, cy, zBase], [cx, cy, zBase + 3.2], radius * 1.12, radius * 1.04, 'allied_trim', 24, true, true, 0.12);
  // Outer drum shell (stopped below rim to form real recessed fan well)
  bodyMesh.cylinder([cx, cy, zBase + 2.8], [cx, cy, zTop - 4.2], radius, radius * 0.96, 'allied_steel', 24, true, true, 0.06);
  // 8 external vertical stiffener buttresses around the drum
  for (let i = 0; i < 8; i++) {
    const a = (i / 8) * Math.PI * 2;
    const ux = Math.cos(a), uy = Math.sin(a);
    bodyMesh.chamferBeam(
      [cx + ux * (radius * 1.04), cy + uy * (radius * 1.04), zBase + 2.5],
      [cx + ux * (radius * 0.98), cy + uy * (radius * 0.98), zTop - 1.5],
      0.85, 1.15, 0.65, 0.85, 'allied_trim', 'silver', [ux, uy, 0], 0.58
    );
  }
  // Upper heavy toroidal fan shroud creating a true recessed dark cavity
  bodyMesh.torus([cx, cy, zTop - 1.2], radius * 0.92, 2.35, 'allied_white', 28, 12, { wear: 0.46 });
  bodyMesh.cylinder([cx, cy, zTop - 5.2], [cx, cy, zTop - 4.0], radius * 0.82, radius * 0.82, 'dark', 20, true, true, 0.05);
  // Cross safety grille bars spanning above the spinning fan
  bodyMesh.chamferBeam([cx - radius * 0.88, cy, zTop + 0.6], [cx + radius * 0.88, cy, zTop + 0.6], 0.45, 0.45, 0.45, 0.45, 'allied_trim', 'silver', [0, 0, 1], 0.5);
  bodyMesh.chamferBeam([cx, cy - radius * 0.88, zTop + 0.6], [cx, cy + radius * 0.88, zTop + 0.6], 0.45, 0.45, 0.45, 0.45, 'allied_trim', 'silver', [0, 0, 1], 0.5);
  bodyMesh.torus([cx, cy, zTop + 0.55], radius * 0.48, 0.28, 'steel', 20, 6, { wear: 0.4 });

  // Spinning 8-blade industrial fan rotor inside the recessed well
  const fanZ = zTop - 2.4;
  fanMesh.cylinder([cx, cy, fanZ - 1.4], [cx, cy, fanZ + 1.4], radius * 0.22, radius * 0.16, 'silver', 14, true, true, 0.14);
  for (let i = 0; i < bladeCount; i++) {
    const a = (i / bladeCount) * Math.PI * 2;
    const p0 = [cx + Math.cos(a) * (radius * 0.18), cy + Math.sin(a) * (radius * 0.18), fanZ - 0.2];
    const p1 = [cx + Math.cos(a + 0.18) * (radius * 0.78), cy + Math.sin(a + 0.18) * (radius * 0.78), fanZ + 0.35];
    fanMesh.chamferBeam(p0, p1, 1.45, 0.36, 2.05, 0.28, 'gunmetal', 'silver', [0, 0, 1], 0.55);
  }
}

// High-detail Corrugated Military Quonset Fabrication Hall with exterior truss ribs,
// roof catwalk, recessed glowing skylight bays, armored roller shutter & Allied winged emblem.
// When damaged=true: blasts an authentic charred breach hole through the front-right vault,
// exposing bent I-beam skeleton ribs, torn roof flaps, glowing embers & warped roller slats!
export function addCorrugatedArchHall(m, x0, x1, yc, halfW, zBase, wallH, archH, {
  matShell = 'allied_white',
  matRib = 'allied_steel',
  matTeam = 'team_bright',
  matDoor = 'soviet_dark',
  ribCount = 7,
  doorOpenEnd = 'minX',
  damaged = false,
} = {}) {
  const segs = 20;
  // Base concrete stem walls along both sides of the hall
  for (const sy of [-1, 1]) {
    const wy = yc + sy * (halfW + 0.45);
    m.chamferBox(x0 - 0.6, x1 + 0.6, wy - 1.4, wy + 1.4, zBase, zBase + wallH * 0.55, 'concrete_dark', { b: 0.32, wear: 0.45 });
  }

  // Corrugated steel roof & upper vault shell (periodic subtle wave ridges along X!)
  const xSteps = 22;
  const makeProfile = (x, expand = 0, corrugate = 0, breachBias = 0) => {
    const pts = [];
    const w = halfW + expand + corrugate;
    const ah = archH + expand + corrugate;
    pts.push([x, yc - w, zBase]);
    pts.push([x, yc - w, zBase + wallH]);
    for (let s = 1; s < segs; s++) {
      const ang = Math.PI * (1 - s / segs);
      // When damaged, cave in the front-right (-Y, low s) upper arch around the blast zone!
      let cave = 0.0;
      if (breachBias > 0.0 && s >= 1 && s <= 9) {
        const arcBell = Math.sin(((s - 0.5) / 9.0) * Math.PI);
        cave = breachBias * arcBell * 8.5;
      }
      pts.push([x, yc + Math.cos(ang) * Math.max(4.0, w - cave * 0.55), zBase + wallH + Math.max(1.5, Math.sin(ang) * ah - cave)]);
    }
    pts.push([x, yc + w, zBase + wallH]);
    pts.push([x, yc + w, zBase]);
    return pts;
  };
  const rings = [];
  for (let i = 0; i <= xSteps; i++) {
    const t = i / xSteps;
    const x = x0 + (x1 - x0) * t;
    const corr = (i === 0 || i === xSteps) ? 0.0 : ((i % 2 === 1) ? 0.55 : -0.18);
    let breach = 0.0;
    if (damaged && t >= 0.24 && t <= 0.72) {
      breach = Math.sin(((t - 0.24) / 0.48) * Math.PI);
    }
    rings.push(makeProfile(x, 0.0, corr, breach));
  }
  m.loftRings(rings, matShell, { capStart: true, capEnd: true, hardness: 0.36 });

  // If damaged, build a TRUE recessed inward blast breach (zero protruding box!)
  // with dark sunken floor backing, jagged curled roof shards, twisted internal rafters & angular hot slag!
  if (damaged) {
    const bx = x0 + (x1 - x0) * 0.48;
    const by = yc - halfW * 0.56;
    const bz = zBase + wallH + archH * 0.44;
    // Deep recessed dark floor & inner backing strictly INSIDE the caved-in hull cavity
    m.chamferBox(bx - 10.5, bx + 10.5, by + 1.5, by + 10.5, zBase + 3.2, bz - 1.2, 'charred', { b: 0.45, wear: 0.85 });
    // Jagged torn steel roof flaps peeling outward right along the breach perimeter
    const shards = [
      [[bx - 11.2, by - 0.8, bz + 2.5], [bx - 13.8, by - 5.2, bz + 7.4]],
      [[bx + 10.6, by - 0.6, bz + 2.2], [bx + 13.4, by - 5.4, bz + 6.8]],
      [[bx - 3.5, by + 4.4, bz + 6.2], [bx - 4.8, by + 0.8, bz + 10.6]],
      [[bx + 5.2, by + 3.8, bz + 5.8], [bx + 6.8, by - 0.6, bz + 9.8]],
      [[bx - 7.8, by - 6.8, bz - 5.0], [bx - 10.8, by - 10.4, bz - 2.2]],
      [[bx + 6.5, by - 6.2, bz - 4.5], [bx + 9.4, by - 9.8, bz - 1.6]],
    ];
    for (const [sa, sb] of shards) {
      m.chamferBeam(sa, sb, 1.85, 0.38, 0.55, 0.24, 'charred', 'allied_steel', [0, -1, 1], 0.88);
    }
    // Exposed twisted internal I-beam rafters & severed conduits spanning the sunken hole
    m.chamferBeam([bx - 11.2, by + 4.5, bz + 4.8], [bx - 1.2, by - 4.8, bz - 2.2], 0.82, 0.82, 0.62, 0.62, 'soviet_dark', 'steel', [0, 0, 1], 0.84);
    m.chamferBeam([bx + 10.8, by + 4.2, bz + 4.4], [bx + 1.4, by - 5.4, bz - 2.6], 0.82, 0.82, 0.62, 0.62, 'soviet_dark', 'steel', [0, 0, 1], 0.84);
    m.chamferBeam([bx - 5.5, by - 5.8, zBase + 6.5], [bx + 4.2, by - 3.2, bz + 2.6], 0.62, 0.62, 0.48, 0.48, 'charred', 'copper_dark', [0, 0, 1], 0.80);
    // Angular glowing slag embers nestled deep inside the caved-in hole
    m.chamferBox(bx - 4.2, bx - 0.8, by - 1.2, by + 2.2, bz - 5.2, bz - 2.6, 'ember_glow', { b: 0.35, wear: 0.2 });
    m.chamferBox(bx + 1.2, bx + 3.8, by - 2.0, by + 0.8, bz - 6.0, bz - 3.8, 'ember_glow', { b: 0.28, wear: 0.2 });
  }

  // Heavy exterior arched structural I-beam ribs + anchor buttress piers at each rib foot
  for (let r = 0; r < ribCount; r++) {
    const t = ribCount === 1 ? 0.5 : r / (ribCount - 1);
    const rx = x0 + 1.0 + (x1 - x0 - 2.0) * t;
    const isEnd = r === 0 || r === ribCount - 1;
    // Skip middle blown-out rib on damaged hall to reveal the blast breach cleanly
    if (damaged && r === 3) continue;
    const rw = isEnd ? 1.55 : 0.78;
    const mat = isEnd ? matTeam : (damaged && (r === 2 || r === 4) ? 'charred' : matRib);
    const rr0 = makeProfile(rx - rw, isEnd ? 1.15 : 0.92, 0, damaged && (r === 2 || r === 4) ? 0.5 : 0);
    const rr1 = makeProfile(rx + rw, isEnd ? 1.15 : 0.92, 0, damaged && (r === 2 || r === 4) ? 0.5 : 0);
    m.loftRings([rr0, rr1], mat, { capStart: true, capEnd: true, hardness: 0.78 });
    for (const sy of [-1, 1]) {
      const py = yc + sy * (halfW + 1.45);
      m.chamferBox(rx - rw - 0.5, rx + rw + 0.5, py - 1.3, py + 1.3, zBase, zBase + wallH + 1.4, 'allied_trim', { b: 0.25, wear: 0.52 });
    }
  }

  // Top center raised team-color spine with recessed glowing skylight vents & longitudinal walkway pipes
  const ridgeZ = zBase + wallH + archH;
  m.chamferBox(x0 + 1.2, x1 - 1.2, yc - 3.2, yc + 3.2, ridgeZ - 0.4, ridgeZ + 1.55, damaged ? 'charred' : 'allied_trim', { b: 0.32, wear: 0.48 });
  m.chamferBox(x0 + 2.0, x1 - 2.0, yc - 2.1, yc + 2.1, ridgeZ + 1.1, ridgeZ + 2.15, matTeam, { b: 0.22, wear: 0.40 });
  const bays = Math.max(3, ribCount - 1);
  for (let b = 0; b < bays; b++) {
    const bx0 = x0 + 2.8 + (x1 - x0 - 5.6) * ((b + 0.18) / bays);
    const bx1 = x0 + 2.8 + (x1 - x0 - 5.6) * ((b + 0.82) / bays);
    const skyMat = (damaged && (b === 1 || b === 2 || b === 4)) ? 'charred' : 'lamp_cyan';
    m.chamferBox(bx0, bx1, yc - 1.0, yc + 1.0, ridgeZ + 1.95, ridgeZ + 2.45, skyMat, { b: 0.08, wear: 0.1 });
  }
  for (const sy of [-1, 1]) {
    if (damaged && sy === -1) {
      addFlangedPipe(m, [[x0 + 2.2, yc + sy * 4.2, ridgeZ + 0.8], [x0 + 18.0, yc + sy * 4.6, ridgeZ - 1.4]], 0.48, 'charred', 'allied_trim', 8);
    } else {
      addFlangedPipe(m, [[x0 + 2.2, yc + sy * 4.2, ridgeZ + 0.8], [x1 - 2.2, yc + sy * 4.2, ridgeZ + 0.8]], 0.48, 'silver', 'allied_trim', 8);
    }
  }

  // Monumental front armored roller door with deep-recessed frame, safety bollards, lintel lights & Allied winged crest
  const doorX = doorOpenEnd === 'minX' ? x0 : x1;
  const dir = doorOpenEnd === 'minX' ? -1 : 1;
  const dw = halfW * 0.64;
  const dh = wallH + archH * 0.56;

  m.chamferBox(doorX + dir * 2.2, doorX - dir * 1.0, yc - dw - 2.4, yc - dw + 0.2, zBase, zBase + dh + 2.2, 'allied_trim', { b: 0.32, wear: 0.56 });
  m.chamferBox(doorX + dir * 2.2, doorX - dir * 1.0, yc + dw - 0.2, yc + dw + 2.4, zBase, zBase + dh + 2.2, 'allied_trim', { b: 0.32, wear: 0.56 });
  m.chamferBox(doorX + dir * 2.6, doorX - dir * 1.0, yc - dw - 2.8, yc + dw + 2.8, zBase + dh - 0.6, zBase + dh + 3.2, damaged ? 'charred' : 'allied_steel', { b: 0.36, wear: 0.52 });

  for (const sy of [-1, 1]) {
    const by = yc + sy * (dw + 2.1);
    const bx = doorX + dir * 3.1;
    if (damaged && sy === -1) {
      // Knocked-over bent bollard lying on the ground!
      m.cylinder([bx, by, zBase + 1.0], [bx + dir * 5.2, by - 2.6, zBase + 1.1], 1.1, 1.0, 'hazard_yellow', 10, true, true, 0.14);
    } else {
      m.cylinder([bx, by, zBase], [bx, by, zBase + 6.4], 1.15, 1.05, 'hazard_yellow', 10, true, true, 0.15);
      m.torus([bx, by, zBase + 4.2], 1.12, 0.24, 'soviet_dark', 12, 6, { wear: 0.4 });
      m.torus([bx, by, zBase + 2.0], 1.14, 0.24, 'soviet_dark', 12, 6, { wear: 0.4 });
    }
    m.chamferBox(doorX + dir * 2.9, doorX + dir * 2.1, by - 0.9, by + 0.9, zBase + dh + 0.4, zBase + dh + 2.2, (damaged && sy === -1) ? 'charred' : 'lamp_amber', { b: 0.10, wear: 0.1 });
  }

  // Deeply ribbed steel roller shutter slats (lower slats warped & blasted inward when damaged!)
  const slats = 11;
  for (let s = 0; s < slats; s++) {
    if (damaged && s <= 2) continue; // Blown-in dark gap at bottom of shutter
    const sz0 = zBase + 0.4 + (dh - 0.9) * (s / slats);
    const sz1 = zBase + 0.4 + (dh - 0.9) * ((s + 0.80) / slats);
    const warp = (damaged && s <= 4) ? dir * -0.9 : 0.0;
    m.chamferBox(doorX + dir * 0.95 + warp, doorX - dir * 0.4 + warp, yc - dw + 0.2, yc + dw - 0.2, sz0, sz1, matDoor, { b: 0.12, wear: 0.42 });
  }
  if (damaged) {
    // Blackened interior cavity behind blown-out lower door + crooked fallen shutter slat
    m.chamferBox(doorX - dir * 0.2, doorX - dir * 4.5, yc - dw + 0.5, yc + dw - 0.5, zBase, zBase + dh * 0.42, 'charred', { b: 0.2, wear: 0.5 });
    m.chamferBeam([doorX + dir * 1.4, yc - dw + 1.2, zBase + 1.2], [doorX + dir * 3.8, yc + dw * 0.5, zBase + 4.8], 1.2, 0.85, 1.1, 0.75, 'hazard_yellow', 'charred', [dir, 0, 0.3], 0.8);
  } else {
    m.chamferBox(doorX + dir * 1.25, doorX - dir * 0.2, yc - dw + 0.2, yc + dw - 0.2, zBase + 0.2, zBase + 1.75, 'hazard_yellow', { b: 0.12, wear: 0.48 });
  }

  // Sculpted Allied Winged Emblem Plaque above the main portal
  const emX = doorX + dir * 3.0;
  const emZ = zBase + dh + 6.2;
  m.chamferBox(emX - 0.6, emX + 0.6, yc - 7.5, yc + 7.5, emZ - 3.6, emZ + 3.6, 'allied_trim', { b: 0.28, wear: 0.55 });
  m.chamferBox(emX + dir * 0.45, emX - dir * 0.15, yc - 6.4, yc + 6.4, emZ - 2.6, emZ + 2.6, matTeam, { b: 0.18, wear: 0.35 });
  m.chamferBox(emX + dir * 0.95, emX + dir * 0.25, yc - 1.5, yc + 1.5, emZ - 2.0, emZ + 2.1, 'silver', { b: 0.16, wear: 0.6 });
  for (const sy of [-1, 1]) {
    for (let f = 0; f < 3; f++) {
      const fz = emZ + 1.1 - f * 1.05;
      const flen = 5.4 - f * 0.9;
      m.chamferBeam(
        [emX + dir * 0.72, yc + sy * 1.3, fz],
        [emX + dir * 0.72, yc + sy * (1.3 + flen), fz + 0.55],
        0.38, 0.32, 0.22, 0.24, 'silver', 'chrome', [dir, 0, 0], 0.7
      );
    }
  }
}

// Reusable battle-damage debris cluster: scorched blast crater rim, scattered concrete rubble & glowing hot embers
export function addBlastCraterRubble(m, cx, cy, z0, radius = 6.5, withEmbers = true) {
  // Scorched crater ring
  m.torus([cx, cy, z0 + 0.35], radius * 0.78, radius * 0.22, 'charred', 18, 6, { wear: 0.85 });
  m.cylinder([cx, cy, z0 - 0.1], [cx, cy, z0 + 0.32], radius * 0.74, radius * 0.68, 'charred', 16, true, true, 0.08);
  // Angular rubble chunks scattered around crater
  for (let i = 0; i < 7; i++) {
    const a = (i / 7) * Math.PI * 2 + 0.35;
    const dist = radius * (0.55 + (i % 3) * 0.28);
    const rx = cx + Math.cos(a) * dist;
    const ry = cy + Math.sin(a) * dist;
    const sz = 1.1 + (i % 3) * 0.65;
    const mat = (i % 2 === 0) ? 'concrete_dark' : 'charred';
    m.chamferBox(rx - sz, rx + sz, ry - sz * 0.85, ry + sz * 0.85, z0, z0 + sz * 1.1, mat, { b: 0.22, wear: 0.75 });
  }
  // Exposed bent rebar rods sticking out of rubble
  for (let k = 0; k < 3; k++) {
    const a = k * 2.1 + 0.4;
    m.chamferBeam(
      [cx + Math.cos(a) * radius * 0.4, cy + Math.sin(a) * radius * 0.4, z0 + 0.4],
      [cx + Math.cos(a) * radius * 0.95, cy + Math.sin(a) * radius * 0.95, z0 + 3.8 + k * 0.7],
      0.26, 0.26, 0.18, 0.18, 'soviet_dark', 'copper_dark', [0, 0, 1], 0.8
    );
  }
  if (withEmbers) {
    // Angular cracked glowing slag chunks (never smooth round balls!)
    const e1 = radius * 0.20;
    const e2 = radius * 0.14;
    m.chamferBox(cx - e1, cx + e1 * 1.1, cy - e1 * 0.8, cy + e1, z0 + 0.1, z0 + e1 * 1.1, 'ember_glow', { b: 0.22, wear: 0.2 });
    m.chamferBox(cx - radius * 0.32 - e2, cx - radius * 0.32 + e2, cy + radius * 0.16 - e2, cy + radius * 0.16 + e2, z0 + 0.1, z0 + e2 * 1.1, 'ember_glow', { b: 0.18, wear: 0.2 });
  }
}

// ============================================================================
// High-detail Architectural Kit Part 2 (Cooling Towers, Parabolic Dishes,
// Steel Truss Gantries, Ribbed Energy Domes, Silo Blast Doors)
// ============================================================================

// True HOLLOW hyperbolic nuclear cooling tower with dark recessed throat, exterior stiffening rings,
// base intake louvre arches & optional caged ladder (never a solid flat-capped cylinder!).
export function addHollowCoolingTower(m, cx, cy, zBase, height, rBot, rWaist, rTop, {
  matOuter = 'brick',
  matRim = 'concrete_light',
  matBand = 'soviet_iron',
  matInner = 'charred',
  segs = 20,
  damaged = false,
  ladderAngle = 0.0,
} = {}) {
  const h = damaged ? height * 0.62 : height;
  const levels = 7;
  const outerRings = [];
  for (let i = 0; i <= levels; i++) {
    const t = i / levels;
    const z = zBase + h * t;
    // Hyperbolic waist profile peaking inward around t = 0.68
    const u = (t - 0.68) / 0.68;
    const r = t <= 0.68
      ? rWaist + (rBot - rWaist) * (u * u)
      : rWaist + (rTop - rWaist) * Math.pow((t - 0.68) / 0.32, 1.5);
    const ring = [];
    for (let s = 0; s < segs; s++) {
      const a = (s / segs) * Math.PI * 2;
      let zj = z;
      if (damaged && i === levels && s >= 2 && s <= 9) {
        zj -= 4.2 + Math.sin((s - 2) * 0.85) * 3.8;
      }
      ring.push([cx + Math.cos(a) * r, cy + Math.sin(a) * r, zj]);
    }
    outerRings.push(ring);
  }
  m.loftRings(outerRings, damaged ? 'charred_metal' : matOuter, { capStart: false, capEnd: false, hardness: 0.42 });

  // Thick beveled upper lip rim & recessed dark hollow throat!
  const lipR = damaged ? rWaist * 1.03 : rTop;
  if (!damaged) {
    m.torus([cx, cy, zBase + h - 0.8], lipR - 0.6, 1.55, matRim, segs, 8, { wear: 0.42 });
    // Deep recessed dark inner lining descending inside the tower mouth
    const innerRings = [];
    for (const [zt, rr] of [[zBase + h - 0.6, lipR - 1.6], [zBase + h - 14.0, rWaist * 0.78]]) {
      const ring = [];
      for (let s = segs - 1; s >= 0; s--) {
        const a = (s / segs) * Math.PI * 2;
        ring.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr, zt]);
      }
      innerRings.push(ring);
    }
    m.loftRings(innerRings, matInner, { capStart: false, capEnd: true, hardness: 0.25 });
  } else {
    // Collapsed dark pit cap + twisted internal rebar beams
    m.cylinder([cx, cy, zBase + h - 8.5], [cx, cy, zBase + h - 6.8], lipR * 0.82, lipR * 0.82, 'charred', segs, true, true, 0.15);
    for (let k = 0; k < 4; k++) {
      const a = 0.6 + k * 0.65;
      m.chamferBeam(
        [cx + Math.cos(a) * (lipR * 0.88), cy + Math.sin(a) * (lipR * 0.88), zBase + h - 4.0],
        [cx + Math.cos(a) * (lipR * 0.55), cy + Math.sin(a) * (lipR * 0.55), zBase + h + 4.5],
        0.55, 0.55, 0.35, 0.35, 'soviet_dark', 'copper_dark', [0, 0, 1], 0.82
      );
    }
  }

  // Base concrete ring + slanted diagonal cooling air-intake piers around bottom skirt!
  m.cylinder([cx, cy, zBase], [cx, cy, zBase + 3.2], rBot + 1.8, rBot + 0.8, 'concrete_dark', segs, true, true, 0.42);
  for (let k = 0; k < 8; k++) {
    const a = (k / 8) * Math.PI * 2;
    const ca = Math.cos(a), sa = Math.sin(a);
    m.chamferBeam(
      [cx + ca * (rBot + 1.4), cy + sa * (rBot + 1.4), zBase + 1.8],
      [cx + ca * (rBot * 0.90), cy + sa * (rBot * 0.90), zBase + 11.5],
      1.1, 1.3, 0.9, 1.0, matBand, 'concrete_dark', [ca, sa, 0], 0.48
    );
  }
  // Mid-height external steel compression bands
  m.torus([cx, cy, zBase + h * 0.36], (rBot + rWaist) * 0.505, 0.85, matBand, segs, 6, { wear: 0.46 });
  m.torus([cx, cy, zBase + h * 0.68], rWaist + 0.45, 0.80, matBand, segs, 6, { wear: 0.46 });
  if (!damaged) {
    // External vertical maintenance ladder up to inspection ring
    const lx = cx + Math.cos(ladderAngle) * (rWaist + 1.4);
    const ly = cy + Math.sin(ladderAngle) * (rWaist + 1.4);
    addCagedLadder(m, lx, ly, zBase + 3.0, zBase + h * 0.72, [Math.cos(ladderAngle), Math.sin(ladderAngle)], 2.2);
  }
}

// True concave parabolic radar/satellite dish with outer reinforcement rim, rear radial truss ribs,
// central tripod feed-horn struts & glowing transceiver beacon.
export function addParabolicDish(m, center, aimDir, radius, depth, {
  matFace = 'allied_white',
  matBack = 'allied_steel',
  matRim = 'team_bright',
  matStrut = 'silver',
  matBeacon = 'lamp_cyan',
  segs = 20,
  damaged = false,
} = {}) {
  const n = unit(aimDir);
  const ref = Math.abs(n[2]) < 0.9 ? [0, 0, 1] : [1, 0, 0];
  const u = unit(cross(ref, n));
  const v = unit(cross(n, u));
  const pt = (r, ang, zOff) => add(
    add(center, mul(n, zOff)),
    add(mul(u, Math.cos(ang) * r), mul(v, Math.sin(ang) * r))
  );

  // Parabolic concave shell via concentric loft rings (back outer + front inner)
  const radSteps = 5;
  const frontRings = [];
  const backRings = [];
  for (let i = 0; i <= radSteps; i++) {
    const t = i / radSteps;
    const r = Math.max(0.4, radius * t);
    const zParab = depth * (t * t);
    const fRing = [];
    const bRing = [];
    for (let s = 0; s < segs; s++) {
      const a = (s / segs) * Math.PI * 2;
      const dent = (damaged && t > 0.4 && s >= 3 && s <= 7) ? -2.8 : 0.0;
      fRing.push(pt(r, a, zParab + 0.65 + dent));
      bRing.push(pt(r, a, zParab - 0.65 + dent));
    }
    frontRings.push(fRing);
    backRings.push(bRing);
  }
  m.loftRings(frontRings, damaged ? 'charred_metal' : matFace, { capStart: true, capEnd: false, hardness: 0.32 });
  m.loftRings(backRings.slice().reverse(), matBack, { capStart: false, capEnd: true, hardness: 0.45 });

  // Perimeter structural rim collar
  m.torus(add(center, mul(n, depth)), radius * 0.99, 1.05, matRim, segs, 8, { axis: n, wear: 0.44 });
  // Rear central hub & 8 radial backing ribs
  m.cylinder(add(center, mul(n, -4.2)), add(center, mul(n, 0.4)), radius * 0.28, radius * 0.22, matBack, 12, true, true, 0.45);
  for (let k = 0; k < 8; k++) {
    const a = (k / 8) * Math.PI * 2;
    const pHub = pt(radius * 0.22, a, -2.2);
    const pEdge = pt(radius * 0.94, a, depth - 0.8);
    m.chamferBeam(pHub, pEdge, 0.55, 0.72, 0.35, 0.48, matBack, matStrut, n, 0.5);
  }
  // Tripod feed-horn assembly protruding from dish focus
  const focusPt = add(center, mul(n, depth + radius * 0.58));
  for (let k = 0; k < 3; k++) {
    if (damaged && k === 1) continue;
    const a = (k / 3) * Math.PI * 2 + 0.35;
    const pBase = pt(radius * 0.78, a, depth * 0.62 + 0.6);
    m.cylinder(pBase, focusPt, 0.55, 0.35, matStrut, 6, true, true, 0.35);
  }
  m.cylinder(add(focusPt, mul(n, -2.0)), add(focusPt, mul(n, 2.2)), 1.9, 1.1, matBack, 10, true, true, 0.42);
  if (!damaged) {
    m.sphere(add(focusPt, mul(n, 2.6)), 1.35, matBeacon, 10, 6, 0.0);
  }
}

// Open-lattice steel truss column / gantry beam (4 corner chords + X diagonal lacing)
export function addSteelTrussSpan(m, p0, p1, halfW = 2.6, halfH = 2.6, {
  bays = 4,
  matChord = 'allied_steel',
  matBrace = 'steel',
  upHint = [0, 0, 1],
} = {}) {
  const d = sub(p1, p0);
  const L = len(d);
  if (L < 0.5) return;
  const fwd = mul(d, 1 / L);
  const ref = Math.abs(fwd[2]) < 0.92 ? upHint : [1, 0, 0];
  const right = unit(cross(fwd, ref));
  const up = unit(cross(right, fwd));
  const corner = (t, sr, su) => add(
    add(p0, mul(d, t)),
    add(mul(right, sr * halfW), mul(up, su * halfH))
  );
  // 4 longitudinal chord rails
  for (const sr of [-1, 1]) {
    for (const su of [-1, 1]) {
      m.cylinder(corner(0, sr, su), corner(1, sr, su), 0.52, 0.52, matChord, 6, true, true, 0.45);
    }
  }
  // Cross frames & X-bracing per bay
  for (let i = 0; i <= bays; i++) {
    const t = i / bays;
    m.cylinder(corner(t, -1, -1), corner(t, 1, -1), 0.34, 0.34, matBrace, 6, true, true, 0.4);
    m.cylinder(corner(t, -1, 1), corner(t, 1, 1), 0.34, 0.34, matBrace, 6, true, true, 0.4);
    m.cylinder(corner(t, -1, -1), corner(t, -1, 1), 0.34, 0.34, matBrace, 6, true, true, 0.4);
    m.cylinder(corner(t, 1, -1), corner(t, 1, 1), 0.34, 0.34, matBrace, 6, true, true, 0.4);
    if (i < bays) {
      const t1 = (i + 1) / bays;
      // Diagonal lacing on left & right faces
      for (const sr of [-1, 1]) {
        m.cylinder(corner(t, sr, -1), corner(t1, sr, 1), 0.28, 0.28, matBrace, 6, true, true, 0.38);
      }
      // Top diagonal
      m.cylinder(corner(t, -1, 1), corner(t1, 1, 1), 0.28, 0.28, matBrace, 6, true, true, 0.38);
    }
  }
}

// Ribbed armored/energy dome with meridional steel ribs, equatorial belt & crown cap
export function addRibbedDome(m, cx, cy, zBase, radius, {
  matShell = 'allied_white',
  matRib = 'allied_steel',
  matTeam = 'team_bright',
  ribCount = 8,
  heightScale = 0.88,
  damaged = false,
} = {}) {
  const rings = [];
  const vSteps = 8;
  const hSegs = 24;
  for (let vi = 0; vi <= vSteps; vi++) {
    const phi = (vi / vSteps) * (Math.PI * 0.5);
    const r = Math.max(0.6, Math.cos(phi) * radius);
    const z = zBase + Math.sin(phi) * radius * heightScale;
    const ring = [];
    for (let si = 0; si < hSegs; si++) {
      const a = (si / hSegs) * Math.PI * 2;
      let rr = r;
      let zz = z;
      if (damaged && vi >= 3 && vi <= 7 && si >= 3 && si <= 9) {
        rr *= 0.86;
        zz -= 3.2;
      }
      ring.push([cx + Math.cos(a) * rr, cy + Math.sin(a) * rr, zz]);
    }
    rings.push(ring);
  }
  m.loftRings(rings, damaged ? 'charred_metal' : matShell, { capStart: false, capEnd: true, hardness: 0.34 });

  // Base collar & equatorial clamping ring
  m.torus([cx, cy, zBase + 1.2], radius + 0.6, 1.4, matTeam, 24, 8, { wear: 0.42 });
  m.torus([cx, cy, zBase + radius * heightScale * 0.45], radius * 0.90, 0.95, matRib, 24, 6, { wear: 0.46 });

  // Meridional heavy armored ribs arching from base to crown
  for (let k = 0; k < ribCount; k++) {
    if (damaged && k === 2) continue;
    const a = (k / ribCount) * Math.PI * 2;
    const ca = Math.cos(a), sa = Math.sin(a);
    const pts = [];
    for (let vi = 0; vi <= 7; vi++) {
      const phi = (vi / 7) * (Math.PI * 0.48);
      const r = Math.cos(phi) * (radius + 0.85);
      const z = zBase + Math.sin(phi) * (radius * heightScale + 0.85);
      pts.push([cx + ca * r, cy + sa * r, z]);
    }
    m.tubeStrip(pts, 1.05, (k % 2 === 0) ? matRib : matTeam, 8);
  }
  // Top crown cap ring
  m.cylinder([cx, cy, zBase + radius * heightScale - 1.2], [cx, cy, zBase + radius * heightScale + 2.6], radius * 0.26, radius * 0.20, matRib, 16, true, true, 0.45);
}
