"""Extract & build RA3 Uprising native 3D rigs + 1024px full-body PBR UV maps +
sculpted beveled 3D gear meshes for Iron Tide's 5 Hero Infantry:
  1. sparkcore (燃芯 / TERROR) <- SUAntiInfantryInfantry_SKN (Conscript)
  2. sentinel  (守望者 / E1)   <- AUAntiInfantryInfantry_SKN (Peacekeeper)
  3. ember     (炉火 / E2)     <- SUAntiVehicleInfantry_SKN  (Flak Trooper)
  4. tanya     (谭雅 / TANY)   <- AUCommandoTech1_SKN        (RA3 Tanya)
  5. boris     (鲍里斯 / BORIS)<- JUAntiInfantryInfantry_SKN (stripped weapon + tactical rifle)
"""
from pathlib import Path
import json, re, sys

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools/ra3_mirage"
sys.path.insert(0, str(TOOLS))

from import_chronicles_animated import (
    StreamReader, extract_container_skinned, decode_animation,
    GAME, SDK, COMMON_BONE_NAMES,
)
from import_expansion import poid
from hero_body_painter import (
    paint_sparkcore_body,
    paint_sparkcore_mecha_scale,
    paint_sentinel_body,
    paint_ember_body,
    paint_tanya_body,
    paint_boris_body,
)
from hero_gear_builder import (
    build_sparkcore_gear,
    build_sentinel_gear,
    build_ember_gear,
    build_tanya_gear,
    build_boris_gear,
)

OUT = ROOT / "iron_tide/assets/ra3/heroes"

EXTRA_BONES = [
    "ROOTTRANSFORM", "B_ROOT", "B_PELVIS", "PELVIS", "HIPS",
    "B_SPINE", "B_SPINE1", "B_SPINE2", "SPINE", "SPINE1", "SPINE2",
    "B_NECK", "B_HEAD", "HEAD",
    "B_L_CLAVICLE", "B_L_UPPERARM", "B_L_FOREARM", "B_L_HAND", "LEFTHAND",
    "B_R_CLAVICLE", "B_R_UPPERARM", "B_R_FOREARM", "B_R_HAND", "RIGHTHAND",
    "B_L_THIGH", "B_L_CALF", "B_L_FOOT", "B_R_THIGH", "B_R_CALF", "B_R_FOOT",
    "B_WEAPON", "B_GUN", "AK47", "MOLOTOV", "B_BACKPACK", "SHOTGUN", "SHIELD", "SWORD", "ROCKET",
    "FX_WEAPON_01", "FX_WEAPON_02", "FXMUZZLE", "FX_MUZZLE", "FX_PRIMARY", "FX_SECONDARY",
]


def build_name_map(xml_path: Path):
    words = set(COMMON_BONE_NAMES) | set(EXTRA_BONES)
    if xml_path.exists():
        txt = xml_path.read_text(encoding="utf-8-sig", errors="ignore")
        words.update(re.findall(r"[a-zA-Z][a-zA-Z0-9_]+", txt))
    nmap = {poid(w): w for w in words}
    for w in list(words):
        for i in range(1, 16):
            for s in (f"{w}{i}", f"{w}{i:02d}", f"{w}_{i}", f"{w}_{i:02d}"):
                nmap.setdefault(poid(s), s)
    return nmap


def compute_bounds(meshes):
    xs, ys, zs = [], [], []
    for m in meshes:
        v = m["vertices"]
        xs.extend(v[0::3])
        ys.extend(v[1::3])
        zs.extend(v[2::3])
    if not xs:
        return {}
    return {
        "min": [round(min(xs), 3), round(min(ys), 3), round(min(zs), 3)],
        "max": [round(max(xs), 3), round(max(ys), 3), round(max(zs), 3)],
    }


def dump_json(path: Path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


def strip_bone_triangles(mesh: dict, banned_bones: set):
    bones = mesh["bones"]
    weights = mesh["weights"]
    n_verts = len(mesh["vertices"]) // 3
    banned_verts = set()
    for vi in range(n_verts):
        base = vi * 4
        for j in range(4):
            if weights[base + j] > 0.01 and bones[base + j] in banned_bones:
                banned_verts.add(vi)
                break
    idx = mesh["indices"]
    kept = []
    for i in range(0, len(idx), 3):
        a, b, c = idx[i], idx[i + 1], idx[i + 2]
        if a in banned_verts or b in banned_verts or c in banned_verts:
            continue
        kept.extend((a, b, c))
    mesh["indices"] = kept
    return len(banned_verts), len(kept) // 3


def extract_clips(sr: StreamReader, wanted_clips: dict) -> dict:
    anims = {}
    for key, cands in wanted_clips.items():
        for cname in cands:
            row = sr.find_ci("W3DAnimation", cname)
            if row is not None:
                anims[key] = decode_animation(sr, row, include_visibility=False)
                anims[key]["source"] = cname
                break
    return anims


def _finalize_hero(hdir: Path, hero_key: str, skin: dict, anims: dict, gears: list,
                   raw_tex_name: str, render_cfg: dict, mat_override: dict):
    for m in skin["meshes"]:
        if m["material"].get("DiffuseTexture") == raw_tex_name:
            m["material"] = dict(mat_override)
    skin["bounds"] = compute_bounds(skin["meshes"])
    skin["render"] = render_cfg
    dump_json(hdir / "skin.json", skin)
    dump_json(hdir / "animations.json", anims)
    dump_json(hdir / "gear.json", gears)
    raw_p = hdir / raw_tex_name
    if raw_p.exists():
        raw_p.unlink()
    total_gear_tris = sum(len(g["indices"]) // 3 for g in gears)
    print(f"[{hero_key.upper()}] OK: bounds={skin['bounds']} clips={list(anims.keys())} gear_parts={len(gears)} gear_tris={total_gear_tris}")


def build_sparkcore(sr: StreamReader):
    """Sparkcore (燃芯 / TERROR) — Zero Cloak, Zero Tesla-Bucket!
    Built on clean athletic leg-separated human infantry rig (JUAntiInfantryInfantry_SKN, weapons stripped)
    with 1024px bone-masked Mecha Dragon-Scale Armor + sculpted triple thermobaric backpack +
    hand-locked directional breach launcher & curved riveted blast shield!"""
    hdir = OUT / "sparkcore"
    hdir.mkdir(parents=True, exist_ok=True)
    nmap = build_name_map(SDK / "Japan/Units/JapanAntiInfantryInfantry.xml")
    skin = extract_container_skinned(sr, "JUAntiInfantryInfantry_SKN", hdir, nmap)
    assert skin and skin["meshes"], "Failed to extract JUAntiInfantryInfantry_SKN for Sparkcore"

    banned = {i for i, b in enumerate(skin["bones"]) if b["name"].upper() in ("SWORD", "BONE_C2FF2497", "FX01")}
    for m in skin["meshes"]:
        removed_v, kept_tris = strip_bone_triangles(m, banned)
        print(f"  [sparkcore] stripped {removed_v} imperial weapon verts, kept {kept_tris} body tris")

    paint_sparkcore_mecha_scale(hdir / "JUAntiInfantryInfantry.png", hdir, mesh=skin["meshes"][0])
    gears = build_sparkcore_gear(hdir)
    anims = extract_clips(sr, {
        "idle": ["JUANTIINFANTRYINFANTRY_BIDA", "JUANTIINFANTRYINFANTRY_AIDA"],
        "ready": ["JUANTIINFANTRYINFANTRY_AIDA", "JUANTIINFANTRYINFANTRY_BIDA"],
        "run": ["JUANTIINFANTRYINFANTRY_RUNA"],
        "attack": ["JUANTIINFANTRYINFANTRY_ATKB", "JUANTIINFANTRYINFANTRY_ATKC"],
        "throw": ["JUANTIINFANTRYINFANTRY_ATKC", "JUANTIINFANTRYINFANTRY_ATKB"],
        "die": ["JUANTIINFANTRYINFANTRY_DTFA", "JUANTIINFANTRYINFANTRY_DTBA"],
    })
    _finalize_hero(
        hdir, "sparkcore", skin, anims, gears, "JUAntiInfantryInfantry.png",
        render_cfg={
            "frame_size": [54.0, 54.0], "camera_size": 34.0, "camera_target_y": 9.8,
            "draw_y_ratio": 0.72, "rim_color": [1.0, 0.72, 0.42], "aura_color": [1.0, 0.44, 0.08],
        },
        mat_override={
            "DiffuseTexture": "sparkcore_diffuse.png", "NormalMap": "sparkcore_nrm.png",
            "SpecMap": "sparkcore_spm.png", "normal_strength": 1.35, "emissive_boost": 2.35,
            "emissive_tint": [1.0, 0.80, 0.52], "team_blend": 0.88, "rim_boost": 0.16,
        },
    )


def strip_uv_box_triangles(mesh: dict, u0: float, u1: float, v0: float, v1: float):
    """Remove triangles whose centroid UV falls inside [u0,u1] x [v0,v1] (e.g. Peacekeeper riot visor)."""
    uv = mesh["uv"]
    idx = mesh["indices"]
    kept = []
    removed = 0
    for i in range(0, len(idx), 3):
        a, b, c = idx[i], idx[i + 1], idx[i + 2]
        cu = (uv[a * 2] + uv[b * 2] + uv[c * 2]) / 3.0
        cv = (uv[a * 2 + 1] + uv[b * 2 + 1] + uv[c * 2 + 1]) / 3.0
        if u0 <= cu <= u1 and v0 <= cv <= v1:
            removed += 1
            continue
        kept.extend((a, b, c))
    mesh["indices"] = kept
    return removed, len(kept) // 3


def build_sentinel(sr: StreamReader):
    hdir = OUT / "sentinel"
    hdir.mkdir(parents=True, exist_ok=True)
    nmap = build_name_map(SDK / "Allied/Units/AlliedAntiInfantryInfantry.xml")
    skin = extract_container_skinned(sr, "AUAntiInfantryInfantry_SKN", hdir, nmap)
    # Strip BOTH native floor Shotgun AND bulky rectangular Peacekeeper riot Shield so Sentinel has a
    # completely distinct Polar-Night Exo-Trooper silhouette (transparent hex holo-buckler + railgun + exposed face)!
    banned = {i for i, b in enumerate(skin["bones"]) if b["name"].upper() in ("SHOTGUN", "B_WEAPONA_FX", "SHIELD")}
    for m in skin["meshes"]:
        rv, kt = strip_bone_triangles(m, banned)
        # Also strip the opaque blue police face visor (u < 0.25, 0.51 <= v <= 0.68) to reveal the sculpted scarred face!
        v_rem, kt2 = strip_uv_box_triangles(m, 0.0, 0.25, 0.51, 0.68)
        print(f"  [sentinel] stripped {rv} shotgun/shield verts & {v_rem} visor tris, kept {kt2} body tris")
    paint_sentinel_body(hdir / "AUAntiInfantryInfantry.png", hdir, mesh=skin["meshes"][0])
    gears = build_sentinel_gear(hdir)
    anims = extract_clips(sr, {
        "idle": ["AUANTIINFANTRYINFANTRY_AIDA", "AUANTIINFANTRYINFANTRY_BIDA"],
        "ready": ["AUANTIINFANTRYINFANTRY_BIDA", "AUANTIINFANTRYINFANTRY_AIDA"],
        "run": ["AUANTIINFANTRYINFANTRY_RUNA", "AUANTIINFANTRYINFANTRY_RUNB"],
        "attack": ["AUANTIINFANTRYINFANTRY_ATKA", "AUANTIINFANTRYINFANTRY_ATKB"],
        "die": ["AUANTIINFANTRYINFANTRY_DTFA", "AUANTIINFANTRYINFANTRY_DTBA"],
    })
    _finalize_hero(
        hdir, "sentinel", skin, anims, gears, "AUAntiInfantryInfantry.png",
        render_cfg={
            "frame_size": [54.0, 54.0], "camera_size": 34.0, "camera_target_y": 10.2,
            "draw_y_ratio": 0.72, "rim_color": [0.55, 0.88, 1.0], "aura_color": [0.28, 0.88, 1.0],
        },
        mat_override={
            "DiffuseTexture": "sentinel_diffuse.png", "NormalMap": "sentinel_nrm.png",
            "SpecMap": "sentinel_spm.png", "normal_strength": 1.25, "emissive_boost": 2.2,
            "emissive_tint": [0.78, 0.96, 1.0], "team_blend": 0.86, "rim_boost": 0.26,
        },
    )


def build_ember(sr: StreamReader):
    hdir = OUT / "ember"
    hdir.mkdir(parents=True, exist_ok=True)
    # Use Conscript rig (keeps native 327-vert 3D AK47 assault rifle + clean heroic silhouette matching e2.png!)
    nmap = build_name_map(SDK / "Soviet/Units/SovietAntiInfantryInfantry.xml")
    skin = extract_container_skinned(
        sr, "SUAntiInfantryInfantry_SKN", hdir, nmap,
        mesh_filter=lambda mid: mid.split(".", 1)[-1].upper() == "MOLOTOV",
    )
    banned = {i for i, b in enumerate(skin["bones"]) if b["name"].upper() == "MOLOTOV"}
    for m in skin["meshes"]:
        strip_bone_triangles(m, banned)
    paint_ember_body(hdir / "SUAntiInfantryInfantry.png", hdir)
    gears = build_ember_gear(hdir)
    anims = extract_clips(sr, {
        "idle": ["SUANTIINFANTRYINFANTRY_BIDA", "SUANTIINFANTRYINFANTRY_AIDA"],
        "ready": ["SUANTIINFANTRYINFANTRY_AIDA", "SUANTIINFANTRYINFANTRY_BIDA"],
        "run": ["SUANTIINFANTRYINFANTRY_RUNA", "SUANTIINFANTRYINFANTRY_RUNB"],
        "attack": ["SUANTIINFANTRYINFANTRY_ATKA", "SUANTIINFANTRYINFANTRY_ATKB"],
        "die": ["SUANTIINFANTRYINFANTRY_DTFA", "SUANTIINFANTRYINFANTRY_DTBA"],
        "prone_down": ["SUANTIINFANTRYINFANTRY_SDVA"],
        "prone_idle": ["SUANTIINFANTRYINFANTRY_SIDA"],
        "prone_crawl": ["SUANTIINFANTRYINFANTRY_SMVA"],
        "prone_attack": ["SUANTIINFANTRYINFANTRY_SATA"],
        "prone_up": ["SUANTIINFANTRYINFANTRY_SGTA"],
        "prone_die": ["SUANTIINFANTRYINFANTRY_SDIA"],
    })
    _finalize_hero(
        hdir, "ember", skin, anims, gears, "SUAntiInfantryInfantry.png",
        render_cfg={
            # Keep exact standing screen scale (73/46 ~= 54/34) while giving wide margin for prone + rifle length (zero clip!)
            "frame_size": [73.0, 73.0], "camera_size": 46.0, "camera_target_y": 8.5,
            "draw_y_ratio": 0.635, "rim_color": [1.0, 0.68, 0.36], "aura_color": [1.0, 0.48, 0.12],
        },
        mat_override={
            "DiffuseTexture": "ember_diffuse.png", "NormalMap": "ember_nrm.png",
            "SpecMap": "ember_spm.png", "normal_strength": 1.30, "emissive_boost": 2.4,
            "emissive_tint": [1.0, 0.80, 0.48], "team_blend": 0.88, "rim_boost": 0.26,
        },
    )


def build_tanya(sr: StreamReader):
    hdir = OUT / "tanya"
    hdir.mkdir(parents=True, exist_ok=True)
    nmap = build_name_map(SDK / "Allied/Units/AlliedCommandoTech1.xml")
    skin = extract_container_skinned(sr, "AUCommandoTech1_SKN", hdir, nmap)
    # Strip native detached root-parented pistol bones (bone_b3b6ca29 / bone_3bed844d) so sculpted dual
    # cyber pistols locked into RIGHTHAND & LEFTHAND local bone space never detach in any animation!
    banned = {i for i, b in enumerate(skin["bones"]) if b["name"].upper() in ("BONE_B3B6CA29", "BONE_3BED844D", "B_WEAPONA_01", "B_WEAPONA_02")}
    for m in skin["meshes"]:
        removed_v, kept_tris = strip_bone_triangles(m, banned)
        print(f"  [tanya] stripped {removed_v} detached pistol verts, kept {kept_tris} body tris")
    paint_tanya_body(hdir / "AUCommandoTech1.png", hdir)
    gears = build_tanya_gear(hdir)
    anims = extract_clips(sr, {
        "idle": ["AUCOMMANDOTECH1_AIDA", "AUCOMMANDOTECH1_BIDA"],
        "ready": ["AUCOMMANDOTECH1_BIDA", "AUCOMMANDOTECH1_AIDA"],
        "run": ["AUCOMMANDOTECH1_RUNA"],
        "attack": ["AUCOMMANDOTECH1_ATKA", "AUCOMMANDOTECH1_ATKB2"],
        "die": ["AUCOMMANDOTECH1_DTFA", "AUCOMMANDOTECH1_DTBA"],
    })
    _finalize_hero(
        hdir, "tanya", skin, anims, gears, "AUCommandoTech1.png",
        render_cfg={
            "frame_size": [56.0, 56.0], "camera_size": 38.0, "camera_target_y": 11.8,
            "draw_y_ratio": 0.73, "rim_color": [0.72, 0.86, 1.0], "aura_color": [0.95, 0.24, 0.72],
        },
        mat_override={
            "DiffuseTexture": "tanya_diffuse.png", "NormalMap": "tanya_nrm.png",
            "SpecMap": "tanya_spm.png", "normal_strength": 1.25, "emissive_boost": 2.35,
            "emissive_tint": [1.0, 0.96, 1.0], "team_blend": 0.55, "rim_boost": 0.20,
        },
    )


def build_boris(sr: StreamReader):
    hdir = OUT / "boris"
    hdir.mkdir(parents=True, exist_ok=True)
    nmap = build_name_map(SDK / "Japan/Units/JapanAntiInfantryInfantry.xml")
    skin = extract_container_skinned(sr, "JUAntiInfantryInfantry_SKN", hdir, nmap)
    # Strip native Imperial rifle/sword bones so Boris wields our sculpted red-dot tactical carbine cleanly
    banned = {i for i, b in enumerate(skin["bones"]) if b["name"].upper() in ("SWORD", "BONE_C2FF2497", "FX01")}
    for m in skin["meshes"]:
        removed_v, kept_tris = strip_bone_triangles(m, banned)
        print(f"  [boris] stripped {removed_v} imperial weapon verts, kept {kept_tris} body tris")
    paint_boris_body(hdir / "JUAntiInfantryInfantry.png", hdir, mesh=skin["meshes"][0])
    gears = build_boris_gear(hdir)
    anims = extract_clips(sr, {
        "idle": ["JUANTIINFANTRYINFANTRY_BIDA", "JUANTIINFANTRYINFANTRY_AIDA"],
        "ready": ["JUANTIINFANTRYINFANTRY_AIDA", "JUANTIINFANTRYINFANTRY_BIDA"],
        "run": ["JUANTIINFANTRYINFANTRY_RUNA"],
        "attack": ["JUANTIINFANTRYINFANTRY_ATKB", "JUANTIINFANTRYINFANTRY_ATKC"],
        "die": ["JUANTIINFANTRYINFANTRY_DTFA", "JUANTIINFANTRYINFANTRY_DTBA"],
    })
    _finalize_hero(
        hdir, "boris", skin, anims, gears, "JUAntiInfantryInfantry.png",
        render_cfg={
            "frame_size": [54.0, 54.0], "camera_size": 34.0, "camera_target_y": 9.8,
            "draw_y_ratio": 0.72, "rim_color": [1.0, 0.78, 0.56], "aura_color": [0.98, 0.26, 0.22],
        },
        mat_override={
            "DiffuseTexture": "boris_diffuse.png", "NormalMap": "boris_nrm.png",
            "SpecMap": "boris_spm.png", "normal_strength": 0.78, "emissive_boost": 2.0,
            "team_blend": 0.45, "rim_boost": 0.20, "skin_sss": 0.95,
        },
    )


def main():
    sr = StreamReader(GAME)
    wanted = set(sys.argv[1:]) if len(sys.argv) > 1 else {"all"}
    builders = {
        "sparkcore": build_sparkcore,
        "sentinel": build_sentinel,
        "ember": build_ember,
        "tanya": build_tanya,
        "boris": build_boris,
    }
    for key, fn in builders.items():
        if "all" in wanted or key in wanted:
            fn(sr)


if __name__ == "__main__":
    main()
