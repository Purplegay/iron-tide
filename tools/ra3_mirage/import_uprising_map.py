"""Extract and package a native Command & Conquer: Red Alert 3 Uprising 3D map slice
(heightmap, multi-layer terrain albedo/normal atlas + splat control, roads, and all
static 3D building/prop meshes & textures) into a self-contained Godot 3D map pack.

Usage example:
    python tools/ra3_mirage/import_uprising_map.py ^
        --map camp_ep01_s02_murmansk_white ^
        --out-id murmansk_outpost ^
        --center-x 4260 --center-y 560 --span 960 --scale 0.1666667
"""
from __future__ import annotations

import argparse
import io
import json
import math
import re
import struct
import sys
from collections import Counter
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools/ra3_mirage"
sys.path.insert(0, str(TOOLS))
import extract_uprising as eu
from import_expansion import cv, rotate, mul

DEFAULT_GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising\Data")
DEFAULT_OUT_ROOT = ROOT / "iron_tide/assets/ra3/uprising_maps"

# Exclude dynamic RTS combat units, playable faction buildings, sound emitters, and editor markers
EXCLUDE_PREFIXES = (
    "Allied", "Soviet", "Japan", "Amb_", "Audio", "FX", "Beacon", "Crate",
    "CivilianVehicle", "Neutral", "OreNode", "OilDerrick", "Tech", "Bridge",
)
# Keep specific static environmental pieces even if they start with excluded prefixes
KEEP_EXACT_OR_SUB = (
    "AP_WORKLIGHT", "AP_SNOWY", "AP_SUPPLY", "SV_", "KR_", "IL_", "GI_", "FI_",
    "MY_ALLYFENCE", "MY_ALLYOILDRUM", "MY_ALLYCRATE", "MY_ALLYBORDER",
    "SP_SNOWY", "VL_", "NR_", "RM_", "HB_", "HA_", "CC_", "EI_", "SB_Bridge",
    "ST_", "HV_", "GE_", "YC_", "CP_", "AM_", "EU_", "SA_",
)

ROAD_WIDTH_SAGE = {
    "NorthernRussiaRoad02": 58.0,
    "KremlinDirtRoad01": 44.0,
    "KremlinSidewalk02": 22.0,
    "HavanaSidewalk04": 22.0,
    "IslandFortressSidewalk01": 24.0,
    "KremlinSnowyTracks01": 28.0,
    "KremlinBrickTrim01": 10.0,
    "HawaiiTireMarks01": 18.0,
    "HawaiiRoadMarking02": 18.0,
    "HavanaWhiteLine01": 8.0,
    "HavanaCrosswalk01": 26.0,
    "HawaiiCrosswalk01": 26.0,
}


def uint(b: bytes, p: int = 0, n: int = 1):
    v = struct.unpack_from("<" + "I" * n, b, p)
    return v[0] if n == 1 else list(v)


def floats(b: bytes, p: int, n: int):
    return list(struct.unpack_from("<" + "f" * n, b, p))


def safe_id(name: str) -> str:
    return re.sub(r"[^\w.-]", "_", name).lower()


def resolve_map_key(archive, requested):
    query = requested.replace("/", chr(92)).casefold()
    paths = [k for k in archive.entries if k.lower().endswith(".map")]
    exact = [k for k in paths if k.casefold() == query or
             k.rsplit(chr(92), 1)[-1].casefold().removesuffix(".map") == query.removesuffix(".map")]
    matches = exact or [k for k in paths if query and query in k.casefold()]
    if not matches:
        raise FileNotFoundError(f"Map {requested!r} not found in {archive.path}")
    if len(matches) != 1:
        raise ValueError(f"Ambiguous map {requested!r}: {matches}")
    return matches[0]


def ckmp_records(raw: bytes):
    if raw[:4] == b"EAR\x00":
        raw = eu.unpack(raw[8:])
    elif len(raw) > 2 and raw[1] == 0xFB:
        raw = eu.unpack(raw)
        if raw[:4] == b"EAR\x00":
            raw = eu.unpack(raw[8:])
    assert raw[:4] == b"CkMp", f"Expected CkMp, got {raw[:16]!r}"
    pos = 4
    num_s = struct.unpack_from("<I", raw, pos)[0]
    pos += 4
    strings = {}
    for _ in range(num_s):
        sl = raw[pos]
        pos += 1
        s = raw[pos:pos + sl].decode("latin1")
        pos += sl
        sid = struct.unpack_from("<I", raw, pos)[0]
        pos += 4
        strings[sid] = s
    records = []
    while pos < len(raw):
        cid, ver, sz = struct.unpack_from("<IHI", raw, pos)
        start = pos + 10
        end = start + sz
        if end > len(raw):
            raise ValueError(f"Chunk {cid} exceeds document at {pos}")
        records.append((strings.get(cid, f"UNK_{cid}"), ver, pos, raw[start:end]))
        pos = end
    return strings, records


def parse_ckmp(raw: bytes):
    strings, records = ckmp_records(raw)
    return strings, {name: (ver, data) for name, ver, _, data in records}


_TERRAIN_XML_MAP: dict[str, str] | None = None


def _terrain_xml_lookup() -> dict[str, str]:
    global _TERRAIN_XML_MAP
    if _TERRAIN_XML_MAP is not None:
        return _TERRAIN_XML_MAP
    mapping: dict[str, str] = {}
    xml_path = ROOT / "refs/ea-modding-support/Uprising/Xml/Terrain/Terrain.xml"
    if xml_path.exists():
        import xml.etree.ElementTree as ET
        try:
            root = ET.parse(xml_path).getroot()
            for el in root.iter():
                if el.tag.split("}")[-1] == "TerrainAsset":
                    tid = el.get("id", "").strip()
                    tex = el.get("Texture", "").strip()
                    if tid and tex:
                        mapping[tid.lower()] = f"art\\terrain\\{tex.lower()}"
        except Exception:
            pass
    _TERRAIN_XML_MAP = mapping
    return mapping


def resolve_terrain_tga(tname: str, tbig_lower: dict[str, str]) -> str | None:
    low = tname.lower()
    xml_map = _terrain_xml_lookup()
    if low in xml_map and xml_map[low] in tbig_lower:
        return tbig_lower[xml_map[low]]
    # WorldBuilder sometimes omits the leading zero of the texture number.
    padded = re.sub(r"(?<!\d)(\d)$", r"0\1", low)
    if padded in xml_map and xml_map[padded] in tbig_lower:
        return tbig_lower[xml_map[padded]]
    cands = [
        f"art\\terrain\\{low}.tga",
        f"art\\terrain\\t{low}.tga",
        f"art\\terrain\\tmisc_{low}.tga",
    ]
    pref_map = [
        ("cliff_", "tclif_"), ("grass_", "tgras_"), ("snow_", "tsnow_"),
        ("dirt_", "tdirt_"), ("sand_", "tsand_"), ("gravel_", "tgrav_"),
        ("pavement_", "tpave_"), ("transition_", "ttran_"), ("reef_", "treef_"),
        ("rock_", "trock_"), ("mud_", "tmud_"),
    ]
    for a, b in pref_map:
        if low.startswith(a):
            cands.append(f"art\\terrain\\{b}{low[len(a):]}.tga")
    if padded != low:
        cands += [s.replace(low, padded) for s in cands]
    for c in cands:
        if c in tbig_lower:
            return tbig_lower[c]
    if "_" in low:
        suf = low.split("_", 1)[1]
        for k, orig in tbig_lower.items():
            if suf in k and not k.endswith("_nrm.tga"):
                return orig
    return None


def decode_dds_to_image(raw_tex_bin: bytes) -> Image.Image | None:
    offset = raw_tex_bin.find(b"DDS ")
    if offset < 0:
        return None
    dds = raw_tex_bin[offset:]
    try:
        if uint(dds, 84) == 113:  # D3DFMT_A16B16G16R16F
            h, w = uint(dds, 12, 2)
            vals = struct.unpack_from("<" + "e" * (w * h * 4), dds, 128)
            return Image.frombytes("RGBA", (w, h), bytes(round(max(0.0, min(1.0, v)) * 255) for v in vals))
        return Image.open(io.BytesIO(dds)).convert("RGBA")
    except Exception as exc:
        print(f"  [WARN] DDS decode failed: {exc}", flush=True)
        return None


class StreamPool:
    """Unified asset lookup across map.bin + StaticStream.big + GlobalStream.big + WBData.big."""

    def __init__(self, game_data: Path, map_big: eu.Big, map_dir_prefix: str):
        self.rows_by_name: dict[str, dict] = {}
        self.rows_by_id: dict[tuple[int, int], dict] = {}
        self.bins: dict[str, bytes] = {}
        self.imps: dict[str, bytes] = {}
        self._bigs: dict[str, tuple[eu.Big, str]] = {}

        # Load map stream first
        m_man = map_big.read(map_dir_prefix + "map.manifest")
        m_rows, _ = eu.manifest(m_man, "map")
        self.bins["map"] = map_big.read(map_dir_prefix + "map.bin")
        self.imps["map"] = map_big.read(map_dir_prefix + "map.imp")
        self._register(m_rows)

        # Register StaticStream & GlobalStream manifests (lazy bin load)
        for big_name, stream_id, prefix in [
            ("StaticStream.big", "static", r"data\static"),
            ("GlobalStream.big", "global", r"data\global"),
            ("WBData.big", "wb", r"data\worldbuilder"),
        ]:
            bp = game_data / big_name
            if not bp.exists():
                continue
            big = eu.Big(bp)
            man_key = prefix + ".manifest"
            if man_key not in big.entries:
                continue
            rows, _ = eu.manifest(big.read(man_key), stream_id)
            self._bigs[stream_id] = (big, prefix)
            self._register(rows)

    def _register(self, rows: list[dict]):
        for r in rows:
            key = r["name"].lower()
            prev = self.rows_by_name.get(key)
            if prev is None or (prev["size"] == 0 and r["size"] > 0):
                self.rows_by_name[key] = r
            rid = (r["type"], r["instance"])
            prev_id = self.rows_by_id.get(rid)
            if prev_id is None or (prev_id["size"] == 0 and r["size"] > 0):
                self.rows_by_id[rid] = r

    def _ensure_bin(self, stream: str):
        if stream not in self.bins and stream in self._bigs:
            big, prefix = self._bigs[stream]
            print(f"  [INFO] Loading {stream} stream binary...", flush=True)
            self.bins[stream] = big.read(prefix + ".bin")
            imp_key = prefix + ".imp"
            self.imps[stream] = big.read(imp_key) if imp_key in big.entries else b""

    def get_bin(self, r: dict) -> bytes:
        if r["size"] <= 0:
            return b""
        s = r["stream"]
        self._ensure_bin(s)
        return self.bins[s][r["offset"]:r["offset"] + r["size"]]

    def get_imp(self, r: dict) -> bytes:
        if r["imp_size"] <= 0:
            return b""
        s = r["stream"]
        self._ensure_bin(s)
        return self.imps[s][r["imp_offset"]:r["imp_offset"] + r["imp_size"]]

    def ref_names(self, r: dict) -> list[str]:
        out = []
        for ref in r.get("references", []):
            tr = self.rows_by_id.get(tuple(ref))
            out.append(tr["name"] if tr else "")
        return out


def parse_hierarchy(pool: StreamPool, h_row: dict) -> list[tuple[list[float], list[float]]]:
    b = pool.get_bin(h_row)
    if len(b) < 12:
        return []
    count, ptr = uint(b, 4, 2)
    poses = []
    for i in range(count):
        p = ptr + i * 100
        parent = struct.unpack_from("<i", b, p + 4)[0]
        t = floats(b, p + 8, 3)
        q = floats(b, p + 20, 4)
        if 0 <= parent < len(poses):
            pt, pq = poses[parent]
            t = [x + y for x, y in zip(pt, rotate(pq, t))]
            q = mul(pq, q)
        poses.append((t, q))
    return poses


def parse_w3d_mesh(pool: StreamPool, m_row: dict, poses: list, bone_idx: int, scale: float, tex_dir: Path, exported_tex: dict[str, str]):
    b = pool.get_bin(m_row)
    if len(b) < 88:
        return None
    n, stride, start, ds, dp, nb, bp = uint(b, uint(b, 4), 7)
    if n == 0 or stride == 0:
        return None
    decl = b[dp:dp + ds].rstrip(b"\0").decode("latin1")
    fields = {k: (int(o, 16), f) for k, o, f in (s.split(":") for s in decl.split())}
    if "p0" not in fields or "t0" not in fields:
        return None

    attrs = {}
    for k, (offset, fmt) in fields.items():
        if k not in ("p0", "p1", "n0", "n1", "t0", "i0", "w0"):
            continue
        vals = []
        for i in range(n):
            p = start + i * stride + offset
            if fmt.endswith("f32"):
                sz = int(fmt[:-3])
                vals.append(floats(b, p, sz))
            else:
                vals.append(list(b[p:p + 4]))
        attrs[k] = vals

    palette = list(struct.unpack_from("<" + "H" * nb, b, bp)) if nb else []
    tri_count, tri_ptr = uint(b, 52, 2)
    if tri_count == 0:
        return None
    indices = []
    for i in range(tri_count):
        sz, off = uint(b, tri_ptr + i * 24, 2)
        if sz != 3:
            continue
        tri = uint(b, off, 3)
        if max(tri) < n:
            # Flip winding DirectX CW -> Godot CCW
            indices.extend([tri[0], tri[2], tri[1]])
    if not indices:
        return None

    # Parse material constants
    sl, sp, tl, tp, cc, cp = uint(b, 60, 6)
    shader_name = b[sp:sp + sl].rstrip(b"\0").decode("latin1", errors="ignore")
    rr = pool.ref_names(m_row)
    imp = pool.get_imp(m_row)
    slots = set(uint(imp, 0, len(imp) // 4)) if imp else set()
    ptrs = uint(b, cp, cc) if cc > 1 else ([uint(b, cp)] if cc == 1 else [])
    mat_tex = {}
    alpha_test = False
    for p in ptrs:
        typ, nl, np = uint(b, p, 3)
        key = b[np:np + nl].rstrip(b"\0").decode("latin1", errors="ignore")
        if typ == 0xA59096A6:
            idx = uint(b, p + 12)
            if p + 12 in slots and 1 <= idx <= len(rr):
                tname = rr[idx - 1]
                if tname.startswith("Texture:"):
                    mat_tex[key] = tname
        elif typ == 0xA3F84C3D and "alpha" in key.lower():
            alpha_test = bool(b[p + 12])

    diff_asset = mat_tex.get("DiffuseTexture") or mat_tex.get("BaseTexture")
    if not diff_asset:
        for k, v in mat_tex.items():
            if not any(s in k.lower() for s in ("normal", "nrm", "spec", "spm", "env", "bump", "glow")):
                diff_asset = v
                break
    if not diff_asset:
        return None

    def export_tex(asset_name: str, max_dim: int = 256) -> str:
        if asset_name in exported_tex:
            return exported_tex[asset_name]
        trow = pool.rows_by_name.get(asset_name.lower())
        if not trow:
            return ""
        im = decode_dds_to_image(pool.get_bin(trow))
        if im is None:
            return ""
        if max(im.width, im.height) > max_dim:
            im.thumbnail((max_dim, max_dim), Image.Resampling.LANCZOS)
        fname = safe_id(asset_name.split(":", 1)[1]) + ".png"
        im.save(tex_dir / fname, format="PNG", optimize=True)
        exported_tex[asset_name] = fname
        return fname

    diff_png = export_tex(diff_asset, 512)
    if not diff_png:
        return None
    nrm_png = export_tex(mat_tex["NormalMap"], 512) if "NormalMap" in mat_tex else ""

    # Bake rest-pose vertices into Godot coordinates scaled to meters
    verts = []
    norms = []
    uvs = []
    n0 = attrs.get("n0", [[0.0, 0.0, 1.0]] * n)
    has_poses = len(poses) > 0
    for i, p0 in enumerate(attrs["p0"]):
        if has_poses:
            ws = attrs["w0"][i] if "w0" in attrs else [255, 0, 0, 0]
            total = float(sum(ws))
            if total <= 0.0:
                ws = [255, 0, 0, 0]
                total = 255.0
            pos = [0.0, 0.0, 0.0]
            nrm = [0.0, 0.0, 0.0]
            for j, wv in enumerate(ws):
                if not wv:
                    continue
                if palette and "i0" in attrs and j < len(attrs["i0"][i]) and attrs["i0"][i][j] < len(palette):
                    k = palette[attrs["i0"][i][j]]
                else:
                    k = bone_idx
                if k < 0 or k >= len(poses):
                    k = 0
                t, q = poses[k]
                pv = attrs.get(f"p{j}", attrs["p0"])[i]
                nv = attrs.get(f"n{j}", n0)[i]
                v = rotate(q, pv)
                nv_r = rotate(q, nv)
                frac = wv / total
                for axis in range(3):
                    pos[axis] += (t[axis] + v[axis]) * frac
                    nrm[axis] += nv_r[axis] * frac
        else:
            pos = p0
            nrm = n0[i]

        gv = cv(pos)
        gn = cv(nrm)
        nl_len = math.sqrt(gn[0] * gn[0] + gn[1] * gn[1] + gn[2] * gn[2])
        if nl_len > 1e-5:
            gn = [gn[0] / nl_len, gn[1] / nl_len, gn[2] / nl_len]
        else:
            gn = [0.0, 1.0, 0.0]
        verts.extend([round(gv[0] * scale, 4), round(gv[1] * scale, 4), round(gv[2] * scale, 4)])
        norms.extend([round(gn[0], 4), round(gn[1], 4), round(gn[2], 4)])
        uvs.extend([round(attrs["t0"][i][0], 4), round(attrs["t0"][i][1], 4)])

    # Foliage / fence shaders should always use alpha scissor
    if any(kw in shader_name.lower() for kw in ("tree", "foliage", "fence", "alpha")) or any(
        kw in m_row["name"].lower() for kw in ("tree", "bush", "shrub", "fence", "grass", "plant")
    ):
        alpha_test = True

    return {
        "name": m_row["name"].split(":", 1)[1],
        "vertices": verts,
        "normals": norms,
        "uv": uvs,
        "indices": indices,
        "diffuse": diff_png,
        "normal": nrm_png,
        "alpha_test": alpha_test,
    }


def extract_prop_model(pool: StreamPool, template_name: str, scale: float, props_dir: Path, tex_dir: Path, exported_tex: dict[str, str]):
    """Resolve a map object template name to a baked static 3D model json."""
    go = pool.rows_by_name.get("gameobject:" + template_name.lower())
    container = None
    direct_meshes = []

    if go:
        # Pick the primary intact model (prefer non-damaged/non-rubble/non-build container or mesh)
        q = list(go["references"])
        seen = set()
        cand_containers = []
        cand_meshes = []
        while q:
            ref = tuple(q.pop(0))
            if ref in seen:
                continue
            seen.add(ref)
            tr = pool.rows_by_id.get(ref)
            if not tr:
                continue
            nm = tr["name"]
            low = nm.lower()
            if any(bad in low for bad in ("_d1", "_d2", "_d3", "_rubble", "_buildup", "_build_", "_garrison", "shadow", "obbox", "fx_", "muzzle")):
                continue
            if nm.startswith("W3DContainer:"):
                cand_containers.append(tr)
            elif nm.startswith("W3DMesh:"):
                cand_meshes.append(tr)
            elif not nm.startswith(("Texture:", "W3DAnimation:", "W3DHierarchy:", "Audio", "Weapon", "FX", "W3DCollisionBox:")):
                q.extend(tr.get("references", []))
        if cand_containers:
            # Prefer exact match with template_name
            cand_containers.sort(key=lambda r: (0 if template_name.lower() in r["name"].lower() else 1, len(r["name"])))
            container = cand_containers[0]
        elif cand_meshes:
            direct_meshes = cand_meshes
    else:
        container = pool.rows_by_name.get("w3dcontainer:" + template_name.lower())
        if not container:
            dm = pool.rows_by_name.get("w3dmesh:" + template_name.lower())
            if dm:
                direct_meshes = [dm]

    parts = []
    if container:
        # Find hierarchy
        poses = []
        for rname in pool.ref_names(container):
            if rname.startswith("W3DHierarchy:"):
                hrow = pool.rows_by_name.get(rname.lower())
                if hrow:
                    poses = parse_hierarchy(pool, hrow)
                    break
        if not poses:
            poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]
        cdata = pool.get_bin(container)
        if len(cdata) < 16:
            return None
        count, ptr = struct.unpack_from("<II", cdata, 8)
        refs = container["references"]
        for i in range(count):
            bone, _, _, ref_idx = struct.unpack_from("<4I", cdata, ptr + 16 * i)
            if 1 <= ref_idx <= len(refs):
                tr = pool.rows_by_id.get(tuple(refs[ref_idx - 1]))
                if tr and tr["name"].startswith("W3DMesh:"):
                    if any(skip in tr["name"].lower() for skip in ("obbox", "shadow", "collision", "garrison", "_fill", "alertlight")):
                        continue
                    part = parse_w3d_mesh(pool, tr, poses, bone if 0 <= bone < len(poses) else 0, scale, tex_dir, exported_tex)
                    if part and not str(part.get("diffuse", "")).lower().startswith("fxlenzflare"):
                        parts.append(part)
    elif direct_meshes:
        for mrow in direct_meshes:
            part = parse_w3d_mesh(pool, mrow, [], 0, scale, tex_dir, exported_tex)
            if part:
                parts.append(part)

    if not parts:
        return None

    # Compute combined AABB in meters
    min_v = [1e9, 1e9, 1e9]
    max_v = [-1e9, -1e9, -1e9]
    for p in parts:
        vs = p["vertices"]
        for i in range(0, len(vs), 3):
            for ax in range(3):
                if vs[i + ax] < min_v[ax]:
                    min_v[ax] = vs[i + ax]
                if vs[i + ax] > max_v[ax]:
                    max_v[ax] = vs[i + ax]

    pid = safe_id(template_name)
    out_obj = {
        "template": template_name,
        "aabb_min": [round(x, 3) for x in min_v],
        "aabb_max": [round(x, 3) for x in max_v],
        "parts": parts,
    }
    (props_dir / f"{pid}.json").write_text(json.dumps(out_obj, separators=(",", ":")), encoding="utf-8")
    return {
        "prop_id": pid,
        "template": template_name,
        "aabb_min": out_obj["aabb_min"],
        "aabb_max": out_obj["aabb_max"],
        "part_count": len(parts),
    }


def classify_collision(template_name: str, aabb_size: list[float]) -> str:
    low = template_name.lower()
    if any(k in low for k in ("bush", "shrub", "grass", "plant", "decal", "tire", "marking", "line", "crosswalk")):
        return "none"
    if any(k in low for k in ("fence", "rail", "wire")):
        return "fence"
    if any(k in low for k in ("worklight", "lamp", "light", "post", "pole")):
        return "pole"
    if any(k in low for k in ("tree",)):
        return "trunk"
    if aabb_size[0] < 0.35 and aabb_size[2] < 0.35:
        return "none"
    return "solid"


def should_include_object(template_name: str) -> bool:
    if not template_name or template_name.startswith("*"):
        return False
    for keep in KEEP_EXACT_OR_SUB:
        if keep.lower() in template_name.lower():
            return True
    for exc in EXCLUDE_PREFIXES:
        if template_name.startswith(exc):
            return False
    return True


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--game", type=Path, default=DEFAULT_GAME)
    ap.add_argument("--big", default="MapsCampaign.big")
    ap.add_argument("--map", required=True, help="Map folder/file stem, e.g. camp_ep01_s02_murmansk_white")
    ap.add_argument("--out-id", required=True, help="Output folder name under assets/ra3/uprising_maps/")
    ap.add_argument("--center-x", type=float, required=True, help="SAGE world X center")
    ap.add_argument("--center-y", type=float, required=True, help="SAGE world Y center")
    ap.add_argument("--span", type=float, default=960.0, help="SAGE world square span (overridden by --span-x/--span-y)")
    ap.add_argument("--span-x", type=float, default=0.0, help="Optional SAGE world X span")
    ap.add_argument("--span-y", type=float, default=0.0, help="Optional SAGE world Y span")
    ap.add_argument("--scale", type=float, default=1.0 / 6.0, help="Meters per SAGE world unit (default 1/6)")
    ap.add_argument("--clear-center-radius", type=float, default=11.0, help="Clear props within N meters of map center for gameplay plaza")
    args = ap.parse_args()
    span_x = args.span_x if args.span_x > 0 else args.span
    span_y = args.span_y if args.span_y > 0 else args.span

    map_big = eu.Big(args.game / args.big)
    map_key = resolve_map_key(map_big, args.map)
    out_dir = DEFAULT_OUT_ROOT / args.out_id
    props_dir = out_dir / "props"
    tex_dir = out_dir / "textures"
    for d in (props_dir, tex_dir):
        if d.exists():
            for old_f in d.iterdir():
                if old_f.is_file():
                    old_f.unlink()
    props_dir.mkdir(parents=True, exist_ok=True)
    tex_dir.mkdir(parents=True, exist_ok=True)

    print(f"=== Importing RA3 Uprising 3D Map: {args.map} -> {args.out_id} ===", flush=True)
    map_dir_prefix = map_key.rsplit("\\", 1)[0] + "\\"
    raw = map_big.read(map_key)
    strings, chunks = parse_ckmp(raw)

    # 1. HeightMapData
    _, hmd = chunks["HeightMapData"]
    w, h, border = struct.unpack_from("<III", hmd, 0)
    num_borders = struct.unpack_from("<I", hmd, 12)[0]
    elev_off = 16 + num_borders * 16 + 4
    u16s = struct.unpack_from(f"<{w * h}H", hmd, elev_off)

    def sage_height_grid(gx: int, gy: int) -> float:
        gx = max(0, min(w - 1, gx))
        gy = max(0, min(h - 1, gy))
        return u16s[gy * w + gx] / 32.0

    def sage_height_world(wx: float, wy: float) -> float:
        fx = wx / 10.0 + border
        fy = wy / 10.0 + border
        ix = int(math.floor(fx))
        iy = int(math.floor(fy))
        tx = fx - ix
        ty = fy - iy
        h00 = sage_height_grid(ix, iy)
        h10 = sage_height_grid(ix + 1, iy)
        h01 = sage_height_grid(ix, iy + 1)
        h11 = sage_height_grid(ix + 1, iy + 1)
        return (h00 * (1 - tx) + h10 * tx) * (1 - ty) + (h01 * (1 - tx) + h11 * tx) * ty

    x0_sage = args.center_x - span_x * 0.5
    y0_sage = args.center_y - span_y * 0.5
    gx0 = int(round(x0_sage / 10.0)) + border
    gy0 = int(round(y0_sage / 10.0)) + border
    tiles_x = int(round(span_x / 10.0))
    tiles_z = int(round(span_y / 10.0))
    # Snap x0/y0 cleanly to tile grid
    x0_sage = (gx0 - border) * 10.0
    y0_sage = (gy0 - border) * 10.0
    cx_sage = x0_sage + tiles_x * 5.0
    cy_sage = y0_sage + tiles_z * 5.0
    base_h_sage = sage_height_world(cx_sage, cy_sage)

    cell_m = 10.0 * args.scale
    span_x_m = tiles_x * cell_m
    span_z_m = tiles_z * cell_m
    print(f"  Slice: SAGE ({x0_sage:.0f}..{x0_sage + tiles_x * 10:.0f}, {y0_sage:.0f}..{y0_sage + tiles_z * 10:.0f}) -> {tiles_x}x{tiles_z} tiles ({span_x_m:.1f}m x {span_z_m:.1f}m), base_h={base_h_sage:.2f}", flush=True)

    vw = tiles_x + 1
    vh = tiles_z + 1
    heights_m = []
    min_y = 1e9
    max_y = -1e9
    for rz in range(vh):
        gy = gy0 + (tiles_z - rz)  # rz=0 is North (highest wy -> lowest Godot Z)
        for rx in range(vw):
            gx = gx0 + rx
            hm = round((sage_height_grid(gx, gy) - base_h_sage) * args.scale, 3)
            heights_m.append(hm)
            if hm < min_y:
                min_y = hm
            if hm > max_y:
                max_y = hm

    # Water height
    water_enabled = False
    water_y_m = -10.0
    if "GlobalWaterSettings" in chunks:
        en, wh_sage = struct.unpack("<If", chunks["GlobalWaterSettings"][1])
        water_enabled = bool(en)
        water_y_m = round((wh_sage - base_h_sage) * args.scale, 3)
    print(f"  Elevation range: [{min_y:.2f}m, {max_y:.2f}m], water={water_enabled} @ {water_y_m:.2f}m", flush=True)

    # 2. BlendTileData -> 4x4 Albedo + Normal Atlas (2048x2048) & 96x96 Splat Control Image
    _, btd = chunks["BlendTileData"]
    num_tiles_total = struct.unpack_from("<I", btd, 0)[0]
    tiles_arr = struct.unpack_from(f"<{num_tiles_total}H", btd, 4)
    # Locate texture class table header after bitsets (scan dynamically for exact compatibility across maps)
    # 4 * uint16 arrays + 1 * uint8 array + 8 * ceil(w/8)*h bitsets
    bitset_bytes = ((w + 7) // 8) * h
    p_tex = 4 + num_tiles_total * 9 + bitset_bytes * 8
    num_bmp, num_blend, num_cliff, num_tex = struct.unpack_from("<4I", btd, p_tex)
    p_tex += 16
    tex_classes = []
    for i in range(num_tex):
        ft, nt, wc, unk = struct.unpack_from("<4I", btd, p_tex)
        p_tex += 16
        nlen = struct.unpack_from("<H", btd, p_tex)[0]
        p_tex += 2
        tname = btd[p_tex:p_tex + nlen].decode("latin1")
        p_tex += nlen
        tex_classes.append((i, ft, nt, tname))

    def tile_to_class_name(tv: int) -> str:
        base = tv >> 2
        for _, ft, nt, tn in tex_classes:
            if ft <= base < ft + nt:
                return tn
        return tex_classes[0][3] if tex_classes else "Snow_Solvang01"

    # Count textures in our slice
    slice_tex_grid = [[""] * tiles_x for _ in range(tiles_z)]
    tex_counts = Counter()
    for rz in range(tiles_z):
        gy = gy0 + (tiles_z - 1 - rz)
        for rx in range(tiles_x):
            gx = gx0 + rx
            tn = tile_to_class_name(tiles_arr[gy * w + gx])
            slice_tex_grid[rz][rx] = tn
            tex_counts[tn] += 1

    # Pick top 16 textures for 4x4 atlas
    top_tex = [tn for tn, _ in tex_counts.most_common(16)]
    tex_to_slot = {tn: idx for idx, tn in enumerate(top_tex)}
    print(f"  Terrain textures in slice: {len(tex_counts)} total, packing top {len(top_tex)} into 4x4 atlas", flush=True)

    tbig = eu.Big(args.game / "Terrain.big")
    tbig_lower = {k.lower(): k for k in tbig.entries}
    tile_px = 256
    atlas_diff = Image.new("RGB", (tile_px * 4, tile_px * 4), (210, 218, 226))
    atlas_nrm = Image.new("RGB", (tile_px * 4, tile_px * 4), (128, 128, 255))
    atlas_names = []
    for slot, tn in enumerate(top_tex):
        ax = (slot % 4) * tile_px
        ay = (slot // 4) * tile_px
        tga_key = resolve_terrain_tga(tn, tbig_lower)
        atlas_names.append({"slot": slot, "name": tn, "tga": tga_key or ""})
        if tga_key:
            im_d = Image.open(io.BytesIO(tbig.read(tga_key))).convert("RGB").resize((tile_px, tile_px), Image.Resampling.LANCZOS)
            atlas_diff.paste(im_d, (ax, ay))
            nrm_key = tbig_lower.get(tga_key.lower().replace(".tga", "_nrm.tga"))
            if nrm_key:
                im_n = Image.open(io.BytesIO(tbig.read(nrm_key))).convert("RGB").resize((tile_px, tile_px), Image.Resampling.LANCZOS)
                atlas_nrm.paste(im_n, (ax, ay))
    atlas_diff.save(out_dir / "terrain_albedo_atlas.png", format="PNG", optimize=True)
    atlas_nrm.save(out_dir / "terrain_normal_atlas.png", format="PNG", optimize=True)

    # Build 96x96 RGBA index/blend control texture:
    # R = primary slot (0..15) * 16 + 8  (decoded via floor(r * 16.0))
    # G = neighbor secondary slot (0..15) * 16 + 8
    # B = blend factor toward secondary (0..255) for smooth transitions along texture borders
    splat_im = Image.new("RGBA", (tiles_x, tiles_z))
    splat_px = splat_im.load()
    slot_grid = [[tex_to_slot.get(slice_tex_grid[rz][rx], 0) for rx in range(tiles_x)] for rz in range(tiles_z)]
    for rz in range(tiles_z):
        for rx in range(tiles_x):
            s0 = slot_grid[rz][rx]
            neigh = Counter()
            for dz, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                nz, nx = rz + dz, rx + dx
                if 0 <= nz < tiles_z and 0 <= nx < tiles_x:
                    ns = slot_grid[nz][nx]
                    if ns != s0:
                        neigh[ns] += 1
            if neigh:
                s1, cnt = neigh.most_common(1)[0]
                w_blend = min(140, cnt * 42)
            else:
                s1 = s0
                w_blend = 0
            splat_px[rx, rz] = (s0 * 16 + 8, s1 * 16 + 8, w_blend, 255)
    splat_im.save(out_dir / "terrain_splat.png", format="PNG")

    # 3. Parse ObjectsList -> Static Props & Roads
    pool = StreamPool(args.game, map_big, map_dir_prefix)
    _, obj_data = chunks["ObjectsList"]
    pos = 0
    raw_objs = []
    while pos + 10 <= len(obj_data):
        cid, ver_sub, sz = struct.unpack_from("<IHI", obj_data, pos)
        pos += 10
        sub = obj_data[pos:pos + sz]
        pos += sz
        if strings.get(cid) == "Object":
            ox, oy, oz, angle, flags = struct.unpack_from("<ffffI", sub, 0)
            nlen = struct.unpack_from("<H", sub, 20)[0]
            tname = sub[22:22 + nlen].decode("latin1", errors="replace")
            raw_objs.append((ox, oy, oz, angle, flags, tname))

    # Extract Road segments (pairs of consecutive road objects with same template & flags & 2 -> flags & 4)
    road_segments = []
    road_tex_exported: dict[str, str] = {}
    exported_tex: dict[str, str] = {}
    i = 0
    margin = 40.0
    x_min, x_max = x0_sage - margin, x0_sage + tiles_x * 10.0 + margin
    y_min, y_max = y0_sage - margin, y0_sage + tiles_z * 10.0 + margin

    while i < len(raw_objs):
        ox, oy, oz, ang, fl, tn = raw_objs[i]
        is_road_asset = ("road:" + tn.lower()) in pool.rows_by_name
        if is_road_asset and (fl & 2) and i + 1 < len(raw_objs):
            nx, ny, nz, nang, nfl, ntn = raw_objs[i + 1]
            if ntn == tn and (nfl & 4):
                # Keep if either endpoint is inside slice
                if (x_min <= ox <= x_max and y_min <= oy <= y_max) or (x_min <= nx <= x_max and y_min <= ny <= y_max):
                    if tn not in road_tex_exported:
                        rrow = pool.rows_by_name["road:" + tn.lower()]
                        tex_ref = next((rn for rn in pool.ref_names(rrow) if rn.startswith("Texture:") and "_nrm" not in rn.lower()), "")
                        png_file = ""
                        if tex_ref:
                            trow = pool.rows_by_name.get(tex_ref.lower())
                            if trow:
                                im = decode_dds_to_image(pool.get_bin(trow))
                                if im:
                                    if max(im.width, im.height) > 512:
                                        im.thumbnail((512, 512), Image.Resampling.LANCZOS)
                                    png_file = "road_" + safe_id(tn) + ".png"
                                    im.save(tex_dir / png_file, format="PNG", optimize=True)
                        road_tex_exported[tn] = png_file
                    if road_tex_exported[tn]:
                        road_segments.append({
                            "template": tn,
                            "texture": road_tex_exported[tn],
                            "width": round(ROAD_WIDTH_SAGE.get(tn, 24.0) * args.scale, 3),
                            "a": [round((ox - cx_sage) * args.scale, 3), round(-(oy - cy_sage) * args.scale, 3)],
                            "b": [round((nx - cx_sage) * args.scale, 3), round(-(ny - cy_sage) * args.scale, 3)],
                        })
                i += 2
                continue
        i += 1
    print(f"  Roads extracted: {len(road_segments)} segments across {len([v for v in road_tex_exported.values() if v])} textures", flush=True)

    # Extract static 3D props inside slice
    slice_props = []
    prop_catalog: dict[str, dict] = {}
    failed_templates = set()
    x_in0, x_in1 = x0_sage + 15.0, x0_sage + tiles_x * 10.0 - 15.0
    y_in0, y_in1 = y0_sage + 15.0, y0_sage + tiles_z * 10.0 - 15.0

    for ox, oy, oz, ang, fl, tn in raw_objs:
        if (fl & 6) != 0:
            continue
        if ("road:" + tn.lower()) in pool.rows_by_name:
            continue
        if not (x_in0 <= ox <= x_in1 and y_in0 <= oy <= y_in1):
            continue
        if not should_include_object(tn):
            continue
        gx_m = (ox - cx_sage) * args.scale
        gz_m = -(oy - cy_sage) * args.scale
        if math.hypot(gx_m, gz_m) < args.clear_center_radius:
            continue

        if tn not in prop_catalog and tn not in failed_templates:
            info = extract_prop_model(pool, tn, args.scale, props_dir, tex_dir, exported_tex)
            if info:
                sz = [info["aabb_max"][k] - info["aabb_min"][k] for k in range(3)]
                info["collision"] = classify_collision(tn, sz)
                prop_catalog[tn] = info
            else:
                failed_templates.add(tn)

        if tn in prop_catalog:
            ground_sage = sage_height_world(ox, oy)
            gy_m = (ground_sage + oz - base_h_sage) * args.scale
            slice_props.append({
                "prop_id": prop_catalog[tn]["prop_id"],
                "template": tn,
                "pos": [round(gx_m, 3), round(gy_m, 3), round(gz_m, 3)],
                "yaw": round(ang, 4),
                "collision": prop_catalog[tn]["collision"],
            })

    print(f"  Static 3D props: {len(slice_props)} instances across {len(prop_catalog)} extracted models (skipped {len(failed_templates)} non-mesh templates)", flush=True)
    if failed_templates:
        print(f"    Non-mesh templates: {sorted(failed_templates)[:12]}", flush=True)

    # 4. Write compact metadata & data files
    lighting = {}
    if "GlobalLighting" in chunks and len(chunks["GlobalLighting"][1]) >= 40:
        gl_f = struct.unpack_from("<9f", chunks["GlobalLighting"][1], 4)
        lighting = {
            "ambient": [round(x, 3) for x in gl_f[0:3]],
            "sun_color": [round(x, 3) for x in gl_f[3:6]],
            "sun_dir_sage": [round(x, 3) for x in gl_f[6:9]],
        }

    meta = {
        "map_id": args.out_id,
        "source_map": args.map,
        "source_big": args.big,
        "scale_m_per_sage": round(args.scale, 6),
        "center_sage": [round(cx_sage, 2), round(cy_sage, 2)],
        "base_height_sage": round(base_h_sage, 3),
        "tiles_x": tiles_x,
        "tiles_z": tiles_z,
        "cell_size_m": round(cell_m, 4),
        "span_x_m": round(span_x_m, 3),
        "span_z_m": round(span_z_m, 3),
        "min_y_m": round(min_y, 3),
        "max_y_m": round(max_y, 3),
        "water_enabled": water_enabled,
        "water_y_m": water_y_m,
        "atlas_slots": atlas_names,
        "lighting": lighting,
        "prop_catalog": list(prop_catalog.values()),
        "prop_instance_count": len(slice_props),
        "road_segment_count": len(road_segments),
    }
    (out_dir / "map_meta.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    (out_dir / "heightmap.json").write_text(json.dumps({"vw": vw, "vh": vh, "heights": heights_m}, separators=(",", ":")), encoding="utf-8")
    (out_dir / "placements.json").write_text(json.dumps(slice_props, separators=(",", ":")), encoding="utf-8")
    (out_dir / "roads.json").write_text(json.dumps(road_segments, separators=(",", ":")), encoding="utf-8")

    total_kb = sum(f.stat().st_size for f in out_dir.rglob("*") if f.is_file()) / 1024.0
    print(f"=== Done! Output: {out_dir} (total {total_kb:.1f} KB) ===", flush=True)


if __name__ == "__main__":
    main()
