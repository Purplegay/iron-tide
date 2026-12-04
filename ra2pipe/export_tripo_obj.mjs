// Export RA2 procedural PBR buildings as standard Wavefront OBJ + MTL files
// ready for TripoAI texture refinement, Blender inspection, or 3D viewers.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { BLD_MATS, RA2_BUILDING_BUILDERS } from './ra2_buildings_pbr.mjs';

const HERE = path.dirname(fileURLToPath(import.meta.url));
const OUT_DIR = path.join(HERE, 'tripo_pack');
fs.mkdirSync(OUT_DIR, { recursive: true });

const ALLIED_BLUE = [46, 128, 245];
const SOVIET_RED = [224, 42, 36];

function exportBuildingObj(spec) {
  const id = spec.id.toLowerCase();
  const teamRgb = spec.faction === 'soviet' ? SOVIET_RED : ALLIED_BLUE;
  const mtlName = `${id}.mtl`;
  const objLines = [`mtllib ${mtlName}`, `o ${spec.id}`];
  const usedMats = new Set();

  let vOffset = 1;
  let vnOffset = 1;
  let totalFaces = 0;

  for (const part of spec.parts) {
    objLines.push(`g ${spec.id}_${part.name}`);
    const faces = part.mesh.faces;
    let curMat = '';
    for (let i = 0; i < faces.length; i++) {
      const f = faces[i];
      if (f.material !== curMat) {
        curMat = f.material;
        usedMats.add(curMat);
        objLines.push(`usemtl ${curMat}`);
      }
      for (let k = 0; k < 3; k++) {
        const p = f.p[k];
        const n = f.n[k];
        // Godot / standard Y-up right-handed coordinates (+X, +Y=Z_up, -Z=Y) scaled to meters (~0.1x)
        const gx = (p[0] * 0.1).toFixed(4);
        const gy = (p[2] * 0.1).toFixed(4);
        const gz = (-p[1] * 0.1).toFixed(4);
        const nx = n[0], ny = n[2], nz = -n[1];
        const nl = Math.hypot(nx, ny, nz) || 1;
        objLines.push(`v ${gx} ${gy} ${gz}`);
        objLines.push(`vn ${(nx / nl).toFixed(4)} ${(ny / nl).toFixed(4)} ${(nz / nl).toFixed(4)}`);
      }
      const a = vOffset, b = vOffset + 1, c = vOffset + 2;
      const na = vnOffset, nb = vnOffset + 1, nc = vnOffset + 2;
      objLines.push(`f ${a}//${na} ${b}//${nb} ${c}//${nc}`);
      vOffset += 3;
      vnOffset += 3;
      totalFaces++;
    }
  }

  const mtlLines = [];
  for (const mname of usedMats) {
    const m = BLD_MATS[mname] || { base: [160, 160, 160], roughness: 0.5, metalness: 0.3 };
    let rgb = m.base || [160, 160, 160];
    if (m.isTeam) {
      const lum = (0.299 * rgb[0] + 0.587 * rgb[1] + 0.114 * rgb[2]) / 255;
      const mult = 0.25 + lum * 0.85;
      rgb = [teamRgb[0] * mult, teamRgb[1] * mult, teamRgb[2] * mult];
    }
    const r = Math.min(1, rgb[0] / 255).toFixed(4);
    const g = Math.min(1, rgb[1] / 255).toFixed(4);
    const b = Math.min(1, rgb[2] / 255).toFixed(4);
    mtlLines.push(`newmtl ${mname}`);
    mtlLines.push(`Kd ${r} ${g} ${b}`);
    mtlLines.push(`Ks ${((m.metalness ?? 0.3) * 0.8).toFixed(4)} ${((m.metalness ?? 0.3) * 0.8).toFixed(4)} ${((m.metalness ?? 0.3) * 0.8).toFixed(4)}`);
    mtlLines.push(`Ns ${Math.round((1 - (m.roughness ?? 0.5)) * 200 + 10)}`);
    if (m.emissive) mtlLines.push(`Ke ${r} ${g} ${b}`);
    mtlLines.push('');
  }

  const subDir = path.join(OUT_DIR, id);
  fs.mkdirSync(subDir, { recursive: true });
  fs.writeFileSync(path.join(subDir, `${id}.obj`), objLines.join('\n'));
  fs.writeFileSync(path.join(subDir, mtlName), mtlLines.join('\n'));
  console.log(`[OBJ] ${spec.id} -> tripo_pack/${id}/${id}.obj (${totalFaces} tris)`);
}

for (const builder of RA2_BUILDING_BUILDERS) {
  exportBuildingObj(builder());
}
