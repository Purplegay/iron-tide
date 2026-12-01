"""Extract and package native RA3 Uprising complete 3D building/prop models (mesh + original bound textures)
for the 3D Backyard Garden scenes and Chronicles TPS stage."""
from pathlib import Path
import json, shutil, struct, subprocess, sys

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools/ra3_mirage"
GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising")
WORK = ROOT / "refs/ra3-chronicles-props"
OUT = ROOT / "iron_tide/assets/ra3/chronicles_props"

sys.path.insert(0, str(TOOLS))
from import_expansion import cv, rotate, mul

TARGETS = [
    ("sb_warfactory", "SBWARFACTORY_SKN"),
    ("sb_crane", "SBCRANE_SKN"),
    ("sb_tech", "SBTECHSTRUCTURE_SKN"),
    ("sb_conyard", "SBCONSTRUCTIONYARD"),
    ("sb_airfield", "SBAIRFIELD_SKN"),
    ("sb_navalyard", "SBNAVALYARD_SKN"),
    ("sb_barracks", "SBBARRACKS_SKN"),
    ("sb_bunker", "SBBUNKER_SKN"),
    ("sb_outpost", "SBOUTPOST"),
    ("au_healthtent", "AUHEALTHTENT_SKN"),
    ("np_healcrate", "NPHEALCRATE"),
    ("np_crate", "NPCRATE01"),
]

def read_json(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))

def dump_json(p: Path, obj):
    p.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")

def find_hierarchy(container_name: str, rows: dict, ids: dict, conv: Path):
    row = rows.get("W3DContainer:" + container_name)
    if not row:
        return None
    for ref in row.get("references", []):
        target = ids.get(tuple(ref), "")
        if target.startswith("W3DHierarchy:"):
            h_stem = target.split(":", 1)[1]
            hp = conv / "hierarchies" / f"W3DHierarchy_{h_stem}.json"
            if hp.exists():
                return read_json(hp)
    return None

def package_container(out_id: str, container_name: str, ex: dict, rows: dict, ids: dict, raw_map: dict, conv: Path):
    cname = "W3DContainer:" + container_name
    if cname not in rows or (cname, "bin") not in raw_map:
        # 有些静态模型可能直接以 W3DMesh 存在
        direct_meshes = [n for n in rows if n.startswith(f"W3DMesh:{container_name}")]
        if not direct_meshes:
            print(f"[SKIP] Missing {container_name}", flush=True)
            return False
        attach = {m: 0 for m in direct_meshes}
        bones = [{"name": "root", "position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0, 1.0], "parent": -1}]
        poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]
    else:
        hier = find_hierarchy(container_name, rows, ids, conv)
        bones = []
        poses = []
        if hier and hier.get("bones"):
            for b in hier["bones"]:
                t, q = b["translation"], b["rotation_xyzw"]
                parent = b["parent"]
                h = b["name_hash"]
                bones.append({"name": "bone_" + str(h), "position": cv(t), "rotation": cv(q[:3]) + [q[3]], "parent": parent})
                if parent >= 0:
                    pt, pq = poses[parent]
                    t = [x + y for x, y in zip(pt, rotate(pq, t))]
                    q = mul(pq, q)
                poses.append((t, q))
        else:
            bones = [{"name": "root", "position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0, 1.0], "parent": -1}]
            poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]

        data = (WORK / raw_map[(cname, "bin")]).read_bytes()
        count, ptr = struct.unpack_from("<II", data, 8)
        attach = {}
        refs = rows[cname]["references"]
        for i in range(count):
            bone, _, _, ref = struct.unpack_from("<4I", data, ptr + 16 * i)
            if 1 <= ref <= len(refs):
                tname = ids.get(tuple(refs[ref - 1]), "")
                if tname.startswith("W3DMesh:"):
                    attach[tname] = bone if 0 <= bone < len(poses) else 0

    out_dir = OUT / out_id
    out_dir.mkdir(parents=True, exist_ok=True)
    meshes = []
    for mname, bn in attach.items():
        meshid = mname.split(":", 1)[1]
        if "_FILL" in meshid.upper():
            continue
        mp = conv / "meshes" / f"W3DMesh_{meshid}.json"
        if not mp.exists():
            continue
        r = read_json(mp)
        a = r.get("attributes", {})
        if "p0" not in a or "t0" not in a:
            continue
        pal = r.get("bone_palette", [])
        verts, normals, joints, weights = [], [], [], []
        n0 = a.get("n0", [[0.0, 0.0, 1.0]] * len(a["p0"]))
        for i, p in enumerate(a["p0"]):
            ws = a["w0"][i] if "w0" in a else [1.0, 0.0, 0.0, 0.0]
            total = sum(ws)
            if total <= 0:
                ws = [1.0, 0.0, 0.0, 0.0]
                total = 1.0
            pos = [0.0, 0.0, 0.0]
            nrm = [0.0, 0.0, 0.0]
            for j, w in enumerate(ws):
                if w:
                    k = pal[a["i0"][i][j]] if (pal and "i0" in a and j < len(a["i0"][i]) and a["i0"][i][j] < len(pal)) else bn
                    if k < 0 or k >= len(poses):
                        k = 0
                else:
                    k = 0
                joints.append(k)
                weights.append(w / total)
                if not w:
                    continue
                t, q = poses[k]
                pv = a.get("p" + str(j), a["p0"])[i]
                nv = a.get("n" + str(j), n0)[i]
                v = rotate(q, pv)
                n = rotate(q, nv)
                for axis in range(3):
                    pos[axis] += (t[axis] + v[axis]) * w / total
                    nrm[axis] += n[axis] * w / total
            verts.extend(cv(pos))
            normals.extend(cv(nrm))

        material = {}
        consts = r.get("material", {}).get("constants", {})
        for channel, val in consts.items():
            if isinstance(val, dict) and str(val.get("asset", "")).startswith("Texture:"):
                tex = val["asset"].split(":", 1)[1]
                tpath = conv / "textures" / f"Texture_{tex}.png"
                if tpath.exists():
                    shutil.copyfile(tpath, out_dir / f"{tex}.png")
                    material[channel] = f"{tex}.png"

        # 只保留带漫反射贴图或物理几何体的有效网格
        if not material.get("DiffuseTexture"):
            continue
        meshes.append({
            "name": meshid,
            "vertices": verts,
            "normals": normals,
            "uv": sum(a["t0"], []),
            "bones": joints,
            "weights": weights,
            "indices": r["indices"],
            "material": material,
        })

    if not meshes:
        print(f"[SKIP] No textured meshes for {out_id} ({container_name})", flush=True)
        return False

    dump_json(out_dir / "skin.json", {"bones": bones, "meshes": meshes})
    print(f"[OK] {out_id} <- {container_name}: {len(meshes)} meshes, {len(bones)} bones", flush=True)
    return True

def main():
    seed_regex = "^(?:W3DContainer|W3DMesh):(?:" + "|".join(t[1] for t in TARGETS) + ")(?:$|\\.)"
    if not (WORK / "extraction.json").exists():
        print("Step 1: Extracting scoped RA3 Uprising buildings/props...", flush=True)
        subprocess.run([
            sys.executable, "-B", str(TOOLS / "extract_uprising.py"),
            "--game", str(GAME),
            "--output", str(WORK),
            "--pattern", seed_regex,
        ], check=True)
    else:
        print("Step 1: Reusing existing extraction.json", flush=True)
    print("Step 2: Converting meshes & textures...", flush=True)
    subprocess.run([
        sys.executable, "-B", str(TOOLS / "convert_uprising_media.py"),
        "--source", str(WORK),
        "--audio-decoder", str(ROOT / "refs/ra3-mirage/vgmstream/vgmstream-cli.exe"),
    ], check=True)

    ex = read_json(WORK / "extraction.json")
    rows = {a["name"]: a for a in ex["assets"]}
    ids = {(a["type"], a["instance"]): a["name"] for a in rows.values()}
    raw_map = {(f["asset"], f["part"]): f["file"] for f in ex["files"]}
    conv = WORK / "converted"

    print("Step 3: Packaging complete 3D models into iron_tide/assets/ra3/chronicles_props/ ...", flush=True)
    ok_cnt = 0
    for out_id, cname in TARGETS:
        if package_container(out_id, cname, ex, rows, ids, raw_map, conv):
            ok_cnt += 1
    print(f"Done: {ok_cnt} / {len(TARGETS)} models packaged.", flush=True)

if __name__ == "__main__":
    main()
