"""Extract and package native RA3 Uprising Soviet Mortar Cycle Molotov Cocktail assets:
- Native 3D bottle model (SUMOLOTOV + hierarchy + textures)
- Native Mortar Cycle Molotov explosion & bottle flame sprite textures
  (FXFireScroll 4x4, FXFire01 6x6, FXFire02 6x6, FXFireScroll3, FXEmbersLight 2x2)
- Native ability icon (SUA_Conscript_Molotov)
- Native throw & explosion audio WAVs (SOV_Conscript_MolotovCocktailThrow / Explosion)
"""
from pathlib import Path
import json, shutil, struct, subprocess, sys, wave

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools/ra3_mirage"
GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising")
WORK = ROOT / "refs/ra3-uprising-molotov"
OUT = ROOT / "iron_tide/assets/ra3/uprising_molotov"

sys.path.insert(0, str(TOOLS))
from import_expansion import cv, rotate, mul


def read_json(p: Path):
    return json.loads(p.read_text(encoding="utf-8"))


def dump_json(p: Path, obj):
    p.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def package_container(container_name: str, out_dir: Path, rows: dict, ids: dict, raw_map: dict, conv: Path):
    cname = "W3DContainer:" + container_name
    hier = None
    if cname in rows:
        for ref in rows[cname].get("references", []):
            target = ids.get(tuple(ref), "")
            if target.startswith("W3DHierarchy:"):
                hp = conv / "hierarchies" / f"W3DHierarchy_{target.split(':', 1)[1]}.json"
                if hp.exists():
                    hier = read_json(hp)
                    break
    bones = []
    poses = []
    if hier and hier.get("bones"):
        for b in hier["bones"]:
            t, q = b["translation"], b["rotation_xyzw"]
            parent = b["parent"]
            h = b["name_hash"]
            bones.append({
                "name": "bone_" + str(h),
                "position": cv(t),
                "rotation": cv(q[:3]) + [q[3]],
                "parent": parent,
            })
            if parent >= 0:
                pt, pq = poses[parent]
                t = [x + y for x, y in zip(pt, rotate(pq, t))]
                q = mul(pq, q)
            poses.append((t, q))
    else:
        bones = [{"name": "root", "position": [0.0, 0.0, 0.0], "rotation": [0.0, 0.0, 0.0, 1.0], "parent": -1}]
        poses = [([0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 1.0])]

    attach = {}
    if cname in rows and (cname, "bin") in raw_map:
        data = (WORK / raw_map[(cname, "bin")]).read_bytes()
        count, ptr = struct.unpack_from("<II", data, 8)
        refs = rows[cname]["references"]
        for i in range(count):
            bone, _, _, ref = struct.unpack_from("<4I", data, ptr + 16 * i)
            if 1 <= ref <= len(refs):
                tname = ids.get(tuple(refs[ref - 1]), "")
                if tname.startswith("W3DMesh:"):
                    attach[tname] = bone if 0 <= bone < len(poses) else 0
    else:
        for m in rows:
            if m.startswith(f"W3DMesh:{container_name}"):
                attach[m] = 0

    out_dir.mkdir(parents=True, exist_ok=True)
    meshes = []
    for mname, bn in attach.items():
        meshid = mname.split(":", 1)[1]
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
            total = sum(ws) or 1.0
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
        if "DiffuseTexture" not in material and "Texture_0" in material:
            material["DiffuseTexture"] = material["Texture_0"]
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

    dump_json(out_dir / "skin.json", {"bones": bones, "meshes": meshes})
    print(f"[MODEL] {container_name}: {len(meshes)} meshes, {len(bones)} bones", flush=True)
    for m in meshes:
        print(f"  mesh={m['name']} verts={len(m['vertices'])//3} tris={len(m['indices'])//3} mat={m['material']}", flush=True)


def main():
    seed_regex = (
        r"^(?:"
        r"W3DContainer:SUMOLOTOV$|"
        r"W3DMesh:SUMOLOTOV\.|"
        r"W3DHierarchy:SUMOLOTOV$|"
        r"W3DAnimation:SUMOLOTOV$|"
        r"W3DMesh:SUMORTARCYCLE_SKN\.MOLOTOV$|"
        r"Texture:(?:FXFireScroll|FXFireScroll3|FXFire01|FXFire02|FXEmbersLight)$|"
        r"PackedTextureImage:SUA_Conscript_Molotov$|"
        r"AudioEvent:SOV_Conscript_MolotovCocktail(?:Throw|Explosion)$"
        r")"
    )
    if not (WORK / "extraction.json").exists():
        print("Step 1: Extracting native RA3 Uprising MortarCycle Molotov assets...", flush=True)
        subprocess.run([
            sys.executable, "-B", str(TOOLS / "extract_uprising.py"),
            "--game", str(GAME),
            "--output", str(WORK),
            "--pattern", seed_regex,
        ], check=True)
    else:
        print("Step 1: Reusing existing extraction.json", flush=True)

    print("Step 2: Converting meshes, textures, icon, and WAV audio...", flush=True)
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

    OUT.mkdir(parents=True, exist_ok=True)
    # 1. 3D bottle model (SUMOLOTOV)
    package_container("SUMOLOTOV", OUT / "model", rows, ids, raw_map, conv)

    # 2. Check SUMORTARCYCLE_SKN.MOLOTOV too for inspection
    mc_mesh = conv / "meshes" / "W3DMesh_SUMORTARCYCLE_SKN.MOLOTOV.json"
    if mc_mesh.exists():
        mc_data = read_json(mc_mesh)
        print(f"[INFO] SUMORTARCYCLE_SKN.MOLOTOV verts={len(mc_data.get('attributes', {}).get('p0', []))} tris={len(mc_data.get('indices', []))//3} mat={mc_data.get('material', {}).get('constants', {})}", flush=True)

    # 3. Copy FX textures (FXFireScroll, FXFireScroll3, FXFire01, FXFire02, FXEmbersLight)
    fx_dir = OUT / "fx"
    fx_dir.mkdir(parents=True, exist_ok=True)
    for tex in ["FXFireScroll", "FXFireScroll3", "FXFire01", "FXFire02", "FXEmbersLight"]:
        src = conv / "textures" / f"Texture_{tex}.png"
        if src.exists():
            shutil.copyfile(src, fx_dir / f"{tex}.png")
            print(f"[FX] {tex}.png copied", flush=True)
        else:
            print(f"[WARN] Missing texture {tex}", flush=True)

    # 4. Copy ability icon (SUA_Conscript_Molotov)
    icon_src = conv / "icons" / "PackedTextureImage_SUA_Conscript_Molotov.png"
    if icon_src.exists():
        shutil.copyfile(icon_src, OUT / "SUA_Conscript_Molotov.png")
        print("[ICON] SUA_Conscript_Molotov.png copied", flush=True)

    # 5. Copy WAV audio (throw + explosion)
    audio_dir = OUT / "audio"
    audio_dir.mkdir(parents=True, exist_ok=True)
    audio_manifest = {"throw": [], "explosion": []}
    for wav in sorted((conv / "audio").glob("AudioFile_*.wav")):
        stem = wav.stem.replace("AudioFile_", "")
        dst = audio_dir / f"{stem}.wav"
        shutil.copyfile(wav, dst)
        with wave.open(str(dst), "rb") as w:
            dur = round(w.getnframes() / w.getframerate(), 3)
        rel = f"res://assets/ra3/uprising_molotov/audio/{stem}.wav"
        if "WIFireB_throw" in stem:
            audio_manifest["throw"].append({"path": rel, "duration": dur})
        elif "SUKirov_bombExplos" in stem:
            audio_manifest["explosion"].append({"path": rel, "duration": dur})
    dump_json(OUT / "audio_manifest.json", audio_manifest)
    print(f"[AUDIO] throw={len(audio_manifest['throw'])}, explosion={len(audio_manifest['explosion'])}", flush=True)


if __name__ == "__main__":
    main()
