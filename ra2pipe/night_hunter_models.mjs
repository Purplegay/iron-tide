import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { hash } from './pbr_mesh_core.mjs';
import { bakeNightOwlAtlases } from './night_owl_pbr.mjs';
import { bakeRiftHunterAtlas } from './rift_hunter_pbr.mjs';

const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const folder = root + '/iron_tide/assets/cosmetics/night_hunters';
const preview = root + '/.validation/model-skins-20261118';
fs.mkdirSync(preview, { recursive: true });

const selfPath = fileURLToPath(import.meta.url);
const owl_source_sha256 = [hash(fs.readFileSync(selfPath)), hash(fs.readFileSync(root + '/ra2pipe/night_owl_pbr.mjs'))];
const drone_source_sha256 = [hash(fs.readFileSync(selfPath)), hash(fs.readFileSync(root + '/ra2pipe/rift_hunter_pbr.mjs'))];

const droneOnly = process.argv.includes('--drone-only');
const owlOnly = process.argv.includes('--owl-only');

if (!droneOnly) {
  bakeNightOwlAtlases({
    folder,
    source_sha256: owl_source_sha256,
    previewDir: preview,
  });
}

if (!owlOnly) {
  bakeRiftHunterAtlas({
    stem: 'rift_hunter_mesh32',
    folder,
    tile: 192,
    origin: [64, 94],
    modelScale: 1.42,
    source_sha256: drone_source_sha256,
    preview: preview + '/drone-model.png',
  });
}
