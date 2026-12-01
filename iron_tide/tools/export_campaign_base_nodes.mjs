// Export retail per-house Credits and BaseNodes (NodeCount) for campaign missions from Steam mapsmd03.mix.
import fs from 'node:fs';
import {createHash} from 'node:crypto';
import {parseIni} from '../../ra2pipe/lib/ini.mjs';
import {YrSource} from '../../ra2pipe/lib/yr_source.mjs';
import {DataStream, MixEntry, MixFile} from '../../tools/ra2bundle.mjs';

const game = process.argv[2] || 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\Command & Conquer Red Alert II';
const src = new YrSource(game);
const archive = src.loose('mapsmd03.mix').data;
const origLog = console.log;
let mapsMix;
try { console.log = () => {}; mapsMix = new MixFile(new DataStream(new DataView(archive.buffer, archive.byteOffset, archive.byteLength))); }
finally { console.log = origLog; }
function readMap(member) {
  const entry = mapsMix.getEntry(MixEntry.hashFilename(member.toLowerCase()));
  if (!entry) throw Error(`Missing ${member} in mapsmd03.mix`);
  const off = mapsMix.getDataStart() + entry.offset;
  return archive.subarray(off, off + entry.length);
}

const SPECS = [
  {
    mission: 'yr_allied_first',
    member: 'all01umd.map',
    layoutPath: 'data/maps/yr_all01umd.json',
    origin: null,
    houses: ['Confederation', 'YuriCountry', 'Arabs', 'French', 'Russians'],
    nodeHouses: [],
  },
  {
    mission: 'yr_hollywood',
    member: 'all02umd.map',
    layoutPath: 'data/maps/yr_all02umd.json',
    origin: [12, 206],
    houses: ['YuriCountry', 'Yuri2', 'Yuri3', 'Yuri4', 'Germans', 'Nod'],
    nodeHouses: ['YuriCountry'],
  },
  {
    mission: 'yr_head_games',
    member: 'sov07tmd.map',
    layoutPath: 'data/maps/yr_sov07.json',
    origin: [11, 201],
    houses: ['BadGuy1 House', 'BadGuy2 House', 'BadGuy3 House'],
    nodeHouses: ['BadGuy1 House', 'BadGuy2 House', 'BadGuy3 House'],
  },
  {
    mission: 'yr_allied_finale',
    member: 'all07smd.map',
    layoutPath: 'data/maps/yr_all07smd.json',
    origin: null,
    houses: ['YuriCountry', 'Yuri2', 'Yuri3', 'Africans', 'Arabs'],
    nodeHouses: ['YuriCountry', 'Yuri2'],
  },
  {
    mission: 'yr_deja_vu',
    member: 'sov02smd.map',
    layoutPath: 'data/maps/yr_sov02smd.json',
    origin: null,
    houses: ['BadGuy1 House', 'BadGuy2 House', 'BadGuy3 House', 'German1 House', 'German2 House', 'German3 House', 'Einstein House'],
    nodeHouses: ['BadGuy1 House', 'BadGuy2 House', 'BadGuy3 House', 'Einstein House'],
  },
];

const out = {};
for (const spec of SPECS) {
  const raw = readMap(spec.member);
  const layout = JSON.parse(fs.readFileSync(spec.layoutPath, 'utf8'));
  const sha = createHash('sha256').update(raw).digest('hex');
  if (sha !== layout.sha256) throw Error(`SHA mismatch for ${spec.mission}: ${sha} vs ${layout.sha256}`);
  const origin = spec.origin ?? layout.retail_origin;
  const tiles = new Set(layout.cells.map(([u, v]) => u + ',' + v));
  const map = parseIni(raw.toString('latin1'));
  const credits = {};
  const nodes = {};
  for (const h of spec.houses) {
    const sec = map.get(h.toLowerCase());
    if (!sec) continue;
    credits[h] = Number(sec.keys.get('credits') ?? 0) * 100;
    if (!spec.nodeHouses.includes(h)) continue;
    const count = Number(sec.keys.get('nodecount') ?? 0);
    const list = [];
    for (let i = 0; i < count; i++) {
      const k = String(i).padStart(3, '0');
      const v = sec.keys.get(k);
      if (!v) continue;
      const [id, sx, sy] = v.split(',');
      const x = Number(sx), y = Number(sy);
      const u = origin[1] - y + 0.5;
      const vv = x - origin[0] + 0.5;
      const inside = tiles.has(Math.floor(u) + ',' + Math.floor(vv));
      list.push({ id, uv: [u, vv], inside });
    }
    nodes[h] = list;
  }
  out[spec.mission] = { sha256: sha, credits, nodes };
  const nodeSummary = Object.fromEntries(Object.entries(nodes).map(([k, v]) => [k, `${v.filter(n => n.inside).length}/${v.length}`]));
  console.log(spec.mission, 'credits:', credits, 'nodes(inside/total):', nodeSummary);
}
fs.writeFileSync('data/maps/campaign_base_nodes.json', JSON.stringify(out, null, 2) + '\n', 'utf8');
console.log('Wrote data/maps/campaign_base_nodes.json');
