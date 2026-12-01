// tools/bake_ra2_vxl_3d.mjs
// 从本机正版 Steam《红色警戒2：尤里的复仇》MIX 直接读取原版 .vxl + .hva + unittem.pal，
// 将 FPS 模式所需载具重烘为紧凑二进制真 3D 立体体素网格（.v3d）：
//   - 外露面剔除 + 原版 VXL 法线高光融合 + 房色重映射标记 + 车身/炮塔独立拆分
//   - 映射坐标系：车头 +X -> Godot -Z（正前方），高度 +Z -> Godot +Y，右手系 det=+1
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { openAll, readFileFromMix, decodePal } from '../ra2pipe/art_lib.mjs';
import { parseVxl, parseHva, poseVxl } from '../ra2pipe/vxl_lib.mjs';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
process.chdir(ROOT);
const OUT_DIR = path.join(ROOT, 'iron_tide', 'assets', 'ra2', 'vxl_3d');
const DEFAULT_MIX = 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Command & Conquer Red Alert II';

const TARGETS = [
  // rules.ini 中 [MTNK]（灰熊坦克）的 Image=GTNK；art.ini 的 [MTNK] 是天启坦克
  { id: 'MTNK', base: 'gtnk', turret: ['gtnktur', 'gtnkbarl'] },
  { id: 'HTNK', base: 'htnk', turret: ['htnktur', 'htnkbarl'] },
  { id: 'TTNK', base: 'ttnk', turret: ['ttnktur', 'ttnkbarl'] },
  { id: 'MGTK', base: 'rtnk', turret: ['rtnktur', 'rtnkbarl'] },
  { id: 'SREF', base: 'sref', turret: ['sreftur', 'srefbarl'] },
  { id: 'FV',      base: 'fv',      turret: ['fvtur', 'fvbarl'] },
  { id: 'HTK',     base: 'htk',     turret: ['htktur', 'htkbarl'] },
  { id: 'PDPLANE', base: 'pdplane', turret: [] },
];

const FACES = [
  { dir: [ 1, 0, 0], corners: [[1,0,0],[1,1,0],[1,1,1],[1,0,1]] },
  { dir: [-1, 0, 0], corners: [[0,1,0],[0,0,0],[0,0,1],[0,1,1]] },
  { dir: [ 0, 1, 0], corners: [[1,1,0],[0,1,0],[0,1,1],[1,1,1]] },
  { dir: [ 0,-1, 0], corners: [[0,0,0],[1,0,0],[1,0,1],[0,0,1]] },
  { dir: [ 0, 0, 1], corners: [[0,0,1],[1,0,1],[1,1,1],[0,1,1]] },
  { dir: [ 0, 0,-1], corners: [[0,1,0],[1,1,0],[1,0,0],[0,0,0]] },
];

function mat3Apply(m, x, y, z) {
  return [
    m[0] * x + m[1] * y + m[2] * z + m[3],
    m[4] * x + m[5] * y + m[6] * z + m[7],
    m[8] * x + m[9] * y + m[10] * z + m[11],
  ];
}

function mat3Rot(m, x, y, z) {
  const rx = m[0] * x + m[1] * y + m[2] * z;
  const ry = m[4] * x + m[5] * y + m[6] * z;
  const rz = m[8] * x + m[9] * y + m[10] * z;
  const l = Math.hypot(rx, ry, rz) || 1;
  return [rx / l, ry / l, rz / l];
}

function vxlToGodotPos(vx, vy, vz) {
  return [-vy, vz, -vx];
}

function vxlToGodotNorm(nx, ny, nz) {
  const gx = -ny, gy = nz, gz = -nx;
  const l = Math.hypot(gx, gy, gz) || 1;
  return [gx / l, gy / l, gz / l];
}

function loadPosedModel(baseName) {
  const vxlData = readFileFromMix(baseName + '.vxl');
  if (!vxlData) return null;
  let model = parseVxl(vxlData);
  const hvaData = readFileFromMix(baseName + '.hva');
  if (hvaData) {
    try {
      const hva = parseHva(hvaData);
      model = poseVxl(model, hva, 0);
    } catch {
      // 无动画部件保留静态矩阵
    }
  }
  return model;
}

function bakeModelsToMesh(models, pal) {
  const vertices = [];
  const normals = [];
  const colors = []; // RGBA (A=1.0 表示阵营色重映射区)
  const indices = [];
  let minB = [Infinity, Infinity, Infinity];
  let maxB = [-Infinity, -Infinity, -Infinity];

  for (const model of models) {
    if (!model) continue;
    for (const limb of model.limbs) {
      const { sizeX, sizeY, sizeZ } = limb;
      const sx = (limb.maxBounds[0] - limb.minBounds[0]) / Math.max(1, sizeX);
      const sy = (limb.maxBounds[1] - limb.minBounds[1]) / Math.max(1, sizeY);
      const sz = (limb.maxBounds[2] - limb.minBounds[2]) / Math.max(1, sizeZ);
      const m = limb.matrix;

      const occ = new Uint8Array(sizeX * sizeY * sizeZ);
      const idxOf = (x, y, z) => (z * sizeY + y) * sizeX + x;
      for (const v of limb.voxels) {
        if (v.x >= 0 && v.x < sizeX && v.y >= 0 && v.y < sizeY && v.z >= 0 && v.z < sizeZ) {
          occ[idxOf(v.x, v.y, v.z)] = 1;
        }
      }

      for (const v of limb.voxels) {
        const rawN = limb.normals[v.normalIndex] || [0, 0, 1];
        const worldVxlN = mat3Rot(m, rawN[0], rawN[1], rawN[2]);
        const gVxlN = vxlToGodotNorm(worldVxlN[0], worldVxlN[1], worldVxlN[2]);

        const isRemap = (v.colorIndex >= 16 && v.colorIndex <= 31) ? 1.0 : 0.0;
        const r = pal[v.colorIndex * 4] / 255.0;
        const g = pal[v.colorIndex * 4 + 1] / 255.0;
        const b = pal[v.colorIndex * 4 + 2] / 255.0;

        for (const face of FACES) {
          const nx = v.x + face.dir[0];
          const ny = v.y + face.dir[1];
          const nz = v.z + face.dir[2];
          if (nx >= 0 && nx < sizeX && ny >= 0 && ny < sizeY && nz >= 0 && nz < sizeZ) {
            if (occ[idxOf(nx, ny, nz)]) continue;
          }

          const fVxlN = mat3Rot(m, face.dir[0], face.dir[1], face.dir[2]);
          const gFaceN = vxlToGodotNorm(fVxlN[0], fVxlN[1], fVxlN[2]);
          const blendN = [
            gFaceN[0] * 0.42 + gVxlN[0] * 0.58,
            gFaceN[1] * 0.42 + gVxlN[1] * 0.58,
            gFaceN[2] * 0.42 + gVxlN[2] * 0.58,
          ];
          const bl = Math.hypot(blendN[0], blendN[1], blendN[2]) || 1;
          const fn = [blendN[0] / bl, blendN[1] / bl, blendN[2] / bl];

          const baseVert = vertices.length / 3;
          const quadPts = [];
          for (const c of face.corners) {
            const lx = limb.minBounds[0] + (v.x + c[0]) * sx;
            const ly = limb.minBounds[1] + (v.y + c[1]) * sy;
            const lz = limb.minBounds[2] + (v.z + c[2]) * sz;
            const wp = mat3Apply(m, lx, ly, lz);
            const gp = vxlToGodotPos(wp[0], wp[1], wp[2]);
            quadPts.push(gp);
            vertices.push(gp[0], gp[1], gp[2]);
            normals.push(fn[0], fn[1], fn[2]);
            colors.push(r, g, b, isRemap);
            for (let a = 0; a < 3; a++) {
              if (gp[a] < minB[a]) minB[a] = gp[a];
              if (gp[a] > maxB[a]) maxB[a] = gp[a];
            }
          }

          const e1 = [quadPts[1][0] - quadPts[0][0], quadPts[1][1] - quadPts[0][1], quadPts[1][2] - quadPts[0][2]];
          const e2 = [quadPts[2][0] - quadPts[0][0], quadPts[2][1] - quadPts[0][1], quadPts[2][2] - quadPts[0][2]];
          const cx = e2[1] * e1[2] - e2[2] * e1[1];
          const cy = e2[2] * e1[0] - e2[0] * e1[2];
          const cz = e2[0] * e1[1] - e2[1] * e1[0];
          const dot = cx * gFaceN[0] + cy * gFaceN[1] + cz * gFaceN[2];
          if (dot >= 0) {
            indices.push(baseVert, baseVert + 1, baseVert + 2, baseVert, baseVert + 2, baseVert + 3);
          } else {
            indices.push(baseVert, baseVert + 2, baseVert + 1, baseVert, baseVert + 3, baseVert + 2);
          }
        }
      }
    }
  }

  return {
    vCount: vertices.length / 3,
    iCount: indices.length,
    vertices: new Float32Array(vertices),
    normals: new Float32Array(normals),
    colors: new Float32Array(colors),
    indices: new Int32Array(indices),
    min: minB,
    max: maxB,
  };
}

function packPartBuffers(part) {
  if (!part || part.vCount === 0) return [];
  return [
    Buffer.from(part.vertices.buffer, part.vertices.byteOffset, part.vertices.byteLength),
    Buffer.from(part.normals.buffer, part.normals.byteOffset, part.normals.byteLength),
    Buffer.from(part.colors.buffer, part.colors.byteOffset, part.colors.byteLength),
    Buffer.from(part.indices.buffer, part.indices.byteOffset, part.indices.byteLength),
  ];
}

function writeV3d(outPath, meta, hull, turret) {
  const headerJson = Buffer.from(JSON.stringify(meta), 'utf8');
  // 4字节对齐，确保后续 Float32/Int32 切片直接零拷贝对齐读取
  const pad = (4 - (headerJson.length % 4)) % 4;
  const headerBuf = Buffer.alloc(8 + headerJson.length + pad);
  headerBuf.write('V3D1', 0, 'ascii');
  headerBuf.writeUInt32LE(headerJson.length + pad, 4);
  headerJson.copy(headerBuf, 8);
  for (let i = 0; i < pad; i++) headerBuf[8 + headerJson.length + i] = 0x20; // space

  const chunks = [headerBuf, ...packPartBuffers(hull), ...packPartBuffers(turret)];
  fs.writeFileSync(outPath, Buffer.concat(chunks));
}

function main() {
  const mixDir = process.env.RA2_MIX_DIR || DEFAULT_MIX;
  console.log('Opening RA2/YR MIX from:', mixDir);
  openAll(mixDir, ['RA2MD.MIX', 'EXPANDMD01.MIX', 'RA2.MIX', 'LANGUAGE.MIX', 'LANGMD.MIX']);
  const palData = readFileFromMix('unittem.pal') || readFileFromMix('unitsno.pal');
  if (!palData) throw new Error('Cannot find unittem.pal in RA2 MIX');
  const pal = decodePal(palData);

  fs.mkdirSync(OUT_DIR, { recursive: true });
  // 清理旧的超大 JSON
  for (const f of fs.readdirSync(OUT_DIR)) {
    if (f.endsWith('.json')) fs.unlinkSync(path.join(OUT_DIR, f));
  }

  for (const t of TARGETS) {
    const hullModel = loadPosedModel(t.base);
    if (!hullModel) {
      console.error(`[MISS] ${t.id}: ${t.base}.vxl not found`);
      continue;
    }
    const turModels = [];
    for (const tn of t.turret) {
      const tm = loadPosedModel(tn);
      if (tm) turModels.push(tm);
    }

    const hullMesh = bakeModelsToMesh([hullModel], pal);
    const turMesh = turModels.length ? bakeModelsToMesh(turModels, pal) : null;

    const minAll = [...hullMesh.min];
    const maxAll = [...hullMesh.max];
    if (turMesh && turMesh.vCount > 0) {
      for (let a = 0; a < 3; a++) {
        minAll[a] = Math.min(minAll[a], turMesh.min[a]);
        maxAll[a] = Math.max(maxAll[a], turMesh.max[a]);
      }
    }

    const meta = {
      id: t.id,
      source: t.base,
      min: minAll,
      max: maxAll,
      hull: { v_count: hullMesh.vCount, i_count: hullMesh.iCount },
      turret: (turMesh && turMesh.vCount > 0) ? { v_count: turMesh.vCount, i_count: turMesh.iCount } : null,
    };

    const outPath = path.join(OUT_DIR, `${t.id}.v3d`);
    writeV3d(outPath, meta, hullMesh, turMesh);
    console.log(`[OK] ${t.id} -> ${path.relative(ROOT, outPath)} | hull=${hullMesh.iCount / 3} tris, turret=${turMesh ? turMesh.iCount / 3 : 0} tris, size=${(fs.statSync(outPath).size / 1024).toFixed(1)}KB`);
  }
}

main();
