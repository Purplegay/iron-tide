"""Direct high-precision extractor for Chronicles FPS/TPS animated 3D RA3 buildings.
Extracts for all 12 playable/enemy RA3 structures:
  - skin.json        : Clean native 3D meshes + Skeleton3D hierarchy + Diffuse/Normal/Spec/Damaged textures
                       (keeps ATTACKGLOW on ab_prism tagged as attack_glow=True).
  - animations.json  : Decoded main-skeleton animations (idle/bored/attack/preattack/build)
                       including transform channels and visibility channels.
  - build_anim.json  : Separate native *_BLD_SKN / AUMCV_TRANS build-unfold model + animation (Allied buildings).
  - extras.json      : Native sub-module animated attachments (door / gag / arm / tesla charge shell).
  - collapse.json    : Native *_COL multi-piece destruction meshes + official DynamicsDraw physics profile.
  - _fx/*.png        : Native RA3 structure attack/damage FX textures (holes, prism beam, lightning, muzzle, tracer).
"""
from pathlib import Path
import io, json, math, re, struct, sys
import xml.etree.ElementTree as ET
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
TOOLS = ROOT / "tools/ra3_mirage"
GAME = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer Red Alert 3 Uprising")
SDK = ROOT / "refs/ra3-sdk/installed/SAGEXML"
EP1 = ROOT / "refs/ea-modding-support/Uprising/Xml/EP1"
OUT = ROOT / "iron_tide/assets/ra3/chronicles_animated"

sys.path.insert(0, str(TOOLS))
from extract_uprising import Big, manifest
from import_expansion import cv, rotate, mul, poid
from import_uprising_runtime import decode_delta


def uint(b, p=0, n=1):
    v = struct.unpack_from("<" + "I" * n, b, p)
    return v[0] if n == 1 else list(v)


def floats(b, p, n):
    return list(struct.unpack_from("<" + "f" * n, b, p))


# 12 clean RA3 3D structures & defenses for Chronicles FPS/TPS
TARGETS = [
    ("sb_sentry", SDK / "Soviet/Structures/SovietBaseDefenseGround.xml",
     ["FX", "MUZZLE", "UPGRADE", "MOLOTOV"],
     {
         "collapse_xml": "SovietBaseDefenseGround_Collapse",
         "collapse_model": "SBBaseDefenseGround_COL",
         "main_anims": {
             "idle": "SBBaseDefenseGround_AIDA",
             "bored": "SBBaseDefenseGround_BIDA",
             "attack": "SBBaseDefenseGround_ATKA",
             "build": "SBBaseDefenseGround_BLD",
         },
         "extras": [],
     }),
    ("sb_flak", SDK / "Soviet/Structures/SovietBaseDefenseAir.xml",
     ["FX", "MUZZLE", "UPGRADE"],
     {
         "collapse_xml": "SovietBaseDefenseAir_Collapse",
         "collapse_model": "SBBaseDefenseAir_COL",
         "main_anims": {
             "build": "SBBaseDefenseAir_BLD",
         },
         "extras": [],
     }),
    ("sb_tesla", SDK / "Soviet/Structures/SovietBaseDefenseAdvanced.xml",
     ["FX_LIGHTNING", "FX", "MUZZLE", "CHARGE"],
     {
         "collapse_xml": "SovietBaseDefenseAdvanced_Collapse",
         "collapse_model": "SBBaseDefenseAdvanced_COL",
         "main_anims": {
             "build": "SSBaseDefenseAdvanced_BLD",
         },
         "extras": [
             {"slot": "charge", "container": "SSBaseDefenseAdvanced_Charge", "anim": "", "attach_bone": "BONE_CONTACT_POINT_04", "fx_additive": True},
         ],
     }),
    ("sb_power", SDK / "Soviet/Structures/SovietPowerPlant.xml",
     ["FX", "MUZZLE", "STEAM"],
     {
         "collapse_xml": "SovietPowerPlant_Collapse",
         "collapse_model": "SBPowerPlant_COL",
         "main_anims": {
             "idle": "SBPowerPlant_IDLA",
             "build": "SBPowerPlant_BLD",
         },
         "extras": [],
     }),
    ("ab_pillbox", SDK / "Allied/Structures/AlliedBaseDefense.xml",
     ["UPGRADE_", "FX", "MUZZLE"],
     {
         "collapse_xml": "AlliedBaseDefense_Collapse",
         "collapse_model": "ABBaseDefense_COL",
         "main_anims": {},
         "build_module": {"container": "ABBaseDefense_BLD_SKN", "anim": "ABBaseDefense_BLD_BLD"},
         "extras": [],
     }),
    ("ab_barracks", SDK / "Allied/Structures/AlliedBarracks.xml",
     ["FX", "MUZZLE", "UPGRADE_"],
     {
         "collapse_xml": "AlliedBarracks_Collapse",
         "collapse_model": "ABBarracks_COL",
         "main_anims": {},
         "build_module": {"container": "ABBarracks_BLD_SKN", "anim": "ABBarracks_BLD_BLD"},
         "extras": [
             {"slot": "door", "container": "ABBarracks_DOOR", "anim": "ABBarracks_DOOR", "attach_bone": ""},
         ],
     }),
    ("ab_warfactory", SDK / "Allied/Structures/AlliedWarFactory.xml",
     ["FX", "MUZZLE", "UPGRADE_"],
     {
         "collapse_xml": "AlliedWarFactory_Collapse",
         "collapse_model": "ABWarFactory_COL",
         "main_anims": {},
         "build_module": {"container": "ABWarfactory_BLD", "anim": "ABWarfactory_BLD"},
         "extras": [
             {"slot": "door", "container": "ABWarFactory_Door", "anim": "ABWarFactory_Door", "attach_bone": ""},
             {"slot": "gag", "container": "ABWarfactory_GAG", "anim": "ABWarfactory_GAG", "attach_bone": ""},
         ],
     }),
    ("ab_conyard", SDK / "Allied/Structures/AlliedConstructionYard.xml",
     ["FX", "MUZZLE", "UPGRADE_", "_FILL", "BUILD"],
     {
         "collapse_xml": "AlliedConYard_Collapse",
         "collapse_model": "ABConYard_COL",
         "main_anims": {
             "idle": "ABConYard_IDLA",
         },
         "build_module": {"container": "AUMCV_TRANS", "anim": "AUMCV_TRANS"},
         "extras": [],
     }),
    ("ab_power", SDK / "Allied/Structures/AlliedPowerPlant.xml",
     ["FX", "MUZZLE", "UPGRADE_", "_FILL", "STEAM"],
     {
         "collapse_xml": "AlliedPowerPlant_Collapse",
         "collapse_model": "ABPowerPlant_COL",
         "main_anims": {},
         "build_module": {"container": "ABPowerPlant_BLD_SKN", "anim": "ABPowerPlant_BLD_BLD"},
         "extras": [],
     }),
    ("ab_prism", SDK / "Allied/Structures/AlliedBaseDefenseAdvanced.xml",
     ["FX", "MUZZLE", "UPGRADE_", "_FILL", "BEAM", "LASER"],
     {
         "collapse_xml": "AlliedBaseDefenseAdvanced_Collapse",
         "collapse_model": "ABBaseDefenseAdvanced_COL",
         "keep_attack_glow": True,
         "main_anims": {
             "preattack": "ABBaseDefenseAdvanced_PATK",
             "attack": "ABBaseDefenseAdvanced_ATK",
         },
         "build_module": {"container": "ABBaseDefenseAdvanced_BLD_SKN", "anim": "ABBaseDefenseAdvanced_BLD_BLD"},
         "extras": [],
     }),
    ("ab_refinery", SDK / "Allied/Structures/AlliedRefinery.xml",
     ["FX", "MUZZLE", "UPGRADE_", "_FILL", "ORE_PILE"],
     {
         "collapse_xml": "AlliedRefinery_Collapse",
         "collapse_model": "ABRefinery_COL",
         "main_anims": {
             "idle": "ABRefinery_IDLA",
         },
         "build_module": {"container": "ABRefinery_BLD_SKN", "anim": "ABRefinery_BLD_BLD"},
         "extras": [
             {"slot": "arm", "container": "ABRefinery_ARM_SKN", "anim": "ABRefinery_ARM_UNLOAD", "attach_bone": ""},
         ],
     }),
    ("ab_airfield", SDK / "Allied/Structures/AlliedAirfield.xml",
     ["FX", "MUZZLE", "UPGRADE_", "_FILL"],
     {
         "collapse_xml": "AlliedAirField_Collapse",
         "collapse_model": "ABAirfield_COL",
         "main_anims": {
             "idle": "ABAirfield",
         },
         "build_module": {"container": "ABAirfield_BLD_SKN", "anim": "ABAirfield_BLD_BLD"},
         "extras": [
             {"slot": "door", "container": "ABAirfield_DOOR_01_SKN", "anim": "ABAirfield_DOOR_OPN", "attach_bone": ""},
         ],
     }),
]

SHARED_FX_TEXTURES = [
    "SBBuilding_Holes",
    "ABBuilding_Holes",
    "FXLightning",
    "FXLightningTeslaHit",
    "FXLightningHitMJ01",
    "FXAlliedPrismBeam",
    "FXPrismMuzzle02",
    "FXMuzzle",
    "FXMuzzleSoviet01",
    "FXMuzzleAllies01",
    "FXMuzzleSovietTank",
    "FXTracer",
    "FXLenzFlare03",
    "FXLenzFlare01",
    "FXLenzflareHDR01",
    "FXDustAnim",
    "FXSmoke01",
    "FXSpark",
    "FXShell01",
]

# Shared RA3 Uprising native construction-site scaffolding models + 500-frame build/dismantle animations
SHARED_SCAFFOLDS = [
    ("small", "SSBaseDefenseAdvanced_Scaffold"),
    ("medium", "SBPowerPlant_Scaffold"),
    ("large", "SBPowerPlantAdvanced_Scaffold"),
]

COMMON_BONE_NAMES = [
    "ROOTTRANSFORM", "ROOT", "B_ROOT", "B_PELVIS", "PELVIS",
    "B_SPINE", "B_SPINE1", "B_SPINE2", "SPINE", "SPINE1", "SPINE2", "CHEST",
    "B_NECK", "B_HEAD", "HEAD",
    "B_WEAPON", "WEAPON", "GUN", "B_GUN", "B_GUN01", "B_GUN02",
    "TURRET", "B_TURRET", "BONE_TURRET", "TURRET01", "TURRET_01", "TURRET_PITCH",
    "BONE_PITCH", "PITCH", "BARREL", "B_BARREL", "BONE_BARREL", "BONE_GUN",
    "BONE_GUN_01", "BONE_GUN_02", "FX_WEAPON", "FX_WEAPON_01", "FX_WEAPON_02",
    "FX_WEAPONA", "FXMUZZLE", "FX_MUZZLE", "FX_MUZZLE01", "FX_MUZZLE02",
    "FXMUZZLEFLASH_01", "FXMUZZLEFLASH_02", "FXMUZZLEFLASH_03", "MUZZLEFLASH",
    "BONE_CONTACT_POINT_01", "BONE_CONTACT_POINT_02", "BONE_CONTACT_POINT_03",
    "BONE_CONTACT_POINT_04", "BONE_CONTACT_POINT_05",
    "BONE_D_01", "BONE_D_02", "BONE_D_03", "BONE_TOP", "BONE_COIL", "BONE_RADAR",
    "BONE_TURBINE", "TURBINE", "RADAR", "CRANE", "DOOR", "NEW_SKIN", "UG_TURRET",
    "GUN_BASE", "GUN_PIVOT", "GUN_BARREL",
]


def parse_xml_info(xml_path: Path):
    txt = xml_path.read_text(encoding="utf-8-sig", errors="ignore")
    root = ET.fromstring(txt)
    draw = next(el for el in root.iter() if el.tag.endswith("ScriptedModelDraw"))

    model_name = None
    for mcs in [c for c in draw if c.tag.endswith("ModelConditionState")]:
        cond = mcs.get("ParseCondStateType", "")
        m = next((c for c in mcs if c.tag.endswith("Model")), None)
        if cond == "PARSE_DEFAULT" and m is not None:
            model_name = m.get("Name")
            break
    if not model_name:
        m = next((el for el in draw.iter() if el.tag.endswith("Model") and el.get("Name")), None)
        model_name = m.get("Name") if m is not None else ""

    xml_hides = set(m.upper() for m in re.findall(r'HideSubObject[A-Za-z]*\(\s*"([^"]+)"', txt))

    words = set(re.findall(r"[a-zA-Z][a-zA-Z0-9_]+", txt))
    words.update(COMMON_BONE_NAMES)
    name_map = {poid(w): w for w in words}
    for w in list(words):
        for i in range(1, 32):
            for s in (w + str(i), w + str(i).zfill(2), w + "_" + str(i), w + "_" + str(i).zfill(2)):
                name_map.setdefault(poid(s), s)

    turret_meta = {}
    for el in root.iter():
        if el.tag.endswith("Turret") and el.get("TurretNameKey"):
            turret_meta = {
                "turret_bone": el.get("TurretNameKey", ""),
                "pitch_bone": el.get("TurretPitch", ""),
            }
            break

    return model_name, xml_hides, name_map, turret_meta


class StreamReader:
    def __init__(self, game_dir: Path):
        self.archives = {}
        self.rows = {}
        self.byid = {}
        self.blobs = {}
        for big_name, stream in [("StaticStream.big", "static"), ("GlobalStream.big", "global")]:
            big = Big(game_dir / "Data" / big_name)
            self.archives[stream] = big
            mdata = big.read("data\\" + stream + ".manifest")
            rr, _size = manifest(mdata, stream)
            for r in rr:
                self.rows[r["name"]] = r
                self.byid[(r["type"], r["instance"])] = r
            self.blobs[(stream, "bin")] = big.read("data\\" + stream + ".bin")
            self.blobs[(stream, "imp")] = big.read("data\\" + stream + ".imp")
            print(f"[LOADED] {big_name}: {len(rr)} assets", flush=True)

    def raw(self, row, part="bin"):
        if part == "bin":
            off, sz = row["offset"], row["size"]
        elif part == "imp":
            off, sz = row["imp_offset"], row["imp_size"]
        else:
            return b""
        if sz <= 0:
            return b""
        return self.blobs[(row["stream"], part)][off:off + sz]

    def refs(self, row):
        out = []
        for k in row["references"]:
            t = self.byid.get(tuple(k))
            out.append(t["name"] if t else "")
        return out

    def find_ci(self, prefix: str, stem: str):
        exact = f"{prefix}:{stem}"
        if exact in self.rows:
            return self.rows[exact]
        low = exact.lower()
        for k, v in self.rows.items():
            if k.lower() == low:
                return v
        return None


def decode_hierarchy(reader: StreamReader, row):
    b = reader.raw(row, "bin")
    count, ptr = uint(b, 4, 2)
    bones = []
    for i in range(count):
        p = ptr + i * 100
        parent = struct.unpack_from("<i", b, p + 4)[0]
        bones.append({
            "name_hash": f"{uint(b, p):08x}",
            "parent": parent,
            "translation": floats(b, p + 8, 3),
            "rotation_xyzw": floats(b, p + 20, 4),
        })
    return bones


def decode_mesh(reader: StreamReader, row):
    b = reader.raw(row, "bin")
    n, stride, start, ds, dp, nb, bp = uint(b, uint(b, 4), 7)
    decl = b[dp:dp + ds].rstrip(b"\0").decode()
    fields = {}
    for tok in decl.split():
        parts = tok.split(":")
        fields[parts[0]] = (int(parts[1], 16), parts[2])
    attrs = {}
    for k, (offset, fmt) in fields.items():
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
    count, ptr = uint(b, 52, 2)
    indices = []
    for i in range(count):
        _sz, offset = uint(b, ptr + i * 24, 2)
        indices.extend(uint(b, offset, 3))
    sl, sp, tl, tp, cc, cp = uint(b, 60, 6)
    rr = reader.refs(row)
    imp = reader.raw(row, "imp")
    slots = set(uint(imp, 0, len(imp) // 4)) if imp else set()
    constants = {}
    for p in (uint(b, cp, cc) if cc > 1 else ([uint(b, cp)] if cc else [])):
        typ, nl, np_ = uint(b, p, 3)
        key = b[np_:np_ + nl].rstrip(b"\0").decode()
        if typ == 0xa59096a6:
            idx = uint(b, p + 12)
            if p + 12 in slots and 1 <= idx <= len(rr):
                constants[key] = {"asset": rr[idx - 1]}
        elif typ == 0xdf08df25:
            length, offset = uint(b, p + 12, 2)
            constants[key] = floats(b, offset, length)
        elif typ == 0x89181982:
            constants[key] = struct.unpack_from("<i", b, p + 12)[0]
        elif typ == 0xa3f84c3d:
            constants[key] = bool(b[p + 12])
    shader_name = b[sp:sp + sl].rstrip(b"\0").decode()
    return {
        "attributes": attrs,
        "bone_palette": palette,
        "indices": indices,
        "shader": shader_name,
        "constants": constants,
    }


def decode_animation(reader: StreamReader, row, include_visibility=True):
    b = reader.raw(row, "bin")
    hierarchy_index, nframes, fps, count, ptr = uint(b, 4, 5)
    rr = reader.refs(row)
    hier_name = rr[hierarchy_index - 1] if 1 <= hierarchy_index <= len(rr) else ""
    pointers = uint(b, ptr, count) if count > 1 else ([uint(b, ptr)] if count == 1 else [])
    channels = []
    for p in pointers:
        typ, kind, padded, vector, pivot = uint(b, p, 5)
        if kind >= 4 and not (include_visibility and kind == 4):
            continue
        kind_names = {
            0: "XTranslation",
            1: "YTranslation",
            2: "ZTranslation",
            3: "Orientation",
            4: "Visibility",
        }
        kind_name = kind_names.get(kind, "")
        if not kind_name:
            continue
        if typ == 0x77f97305:
            scale = floats(b, p + 20, 1)[0]
            init_count, init_ptr, bits, comp_count, comp_ptr = uint(b, p + 24, 5)
            ch_dict = {
                "channel_type": kind,
                "num_frames": padded,
                "vector_length": vector,
                "scale": scale,
                "initial": floats(b, init_ptr, init_count),
                "num_bits": bits,
                "compressed_values": list(b[comp_ptr:comp_ptr + comp_count]),
            }
            vals = decode_delta(ch_dict, nframes)
            frames_out = vals if vector > 1 else [x[0] for x in vals]
        elif typ == 0x60d8cf69:
            kc, kp, vc, vp = uint(b, p + 20, 4)
            keys = list(struct.unpack_from("<" + "H" * kc, b, kp))
            raw_vals = floats(b, vp, vc)
            frames_out = []
            for f in range(nframes):
                idx = 0
                for ki in range(len(keys) - 1, -1, -1):
                    if (keys[ki] & 0x7fff) <= f:
                        idx = ki
                        break
                seg = raw_vals[idx * vector:(idx + 1) * vector]
                frames_out.append(seg if vector > 1 else seg[0])
        else:
            continue
        if vector > 1:
            frames_out = [[round(x, 4) for x in row_v] for row_v in frames_out]
        else:
            frames_out = [round(x, 4) for x in frames_out]
        channels.append({"bone": pivot, "type": kind_name, "frames": frames_out})
    return {"hierarchy": hier_name, "fps": fps, "frames": nframes, "channels": channels}


def save_texture_png(reader: StreamReader, tex_asset: str, out_path: Path):
    if out_path.exists():
        return True
    row = reader.rows.get(tex_asset)
    if not row:
        return False
    b = reader.raw(row, "bin")
    offset = b.find(b"DDS ")
    if offset < 0:
        return False
    dds = b[offset:]
    if uint(dds, 84) == 113:
        h, w = uint(dds, 12, 2)
        vals = struct.unpack_from("<" + "e" * (w * h * 4), dds, 128)
        im = Image.frombytes("RGBA", (w, h), bytes(round(max(0.0, min(1.0, v)) * 255) for v in vals))
    else:
        im = Image.open(io.BytesIO(dds)).convert("RGBA")
    im.save(out_path, format="PNG")
    return True


def should_hide_mesh(mesh_id: str, xml_hides: set, extra_hides: list, out_id: str, keep_attack_glow: bool = False) -> bool:
    sub = mesh_id.split(".", 1)[-1].upper()
    full = mesh_id.upper()
    if "_FILL" in sub or "_FILL" in full:
        return True
    if keep_attack_glow and sub == "ATTACKGLOW":
        return False
    if out_id == "ab_pillbox":
        return sub not in ("BASEDEFENSE", "UPGRADE_TURRET", "UPGRADE_MACHINEGUN")
    if sub in xml_hides:
        return True
    for kw in extra_hides:
        k = kw.upper()
        if k in sub or k in full:
            return True
    return False


def extract_container_skinned(
    reader: StreamReader,
    container_name: str,
    out_dir: Path,
    name_map: dict,
    mesh_filter=None,
    allow_texture0: bool = False,
):
    container = reader.find_ci("W3DContainer", container_name)
    if not container:
        container = reader.find_ci("W3DContainer", container_name + "_SKN")
    if not container:
        return None

    hier_row = None
    for rname in reader.refs(container):
        if rname.startswith("W3DHierarchy:"):
            hier_row = reader.rows.get(rname)
            break
    hier_stem = hier_row["name"].split(":", 1)[1] if hier_row else ""

    bones = []
    poses = []
    if hier_row:
        raw_bones = decode_hierarchy(reader, hier_row)
        for b in raw_bones:
            t, q = b["translation"], b["rotation_xyzw"]
            parent = b["parent"]
            h = b["name_hash"]
            bname = name_map.get(h, "bone_" + h)
            bones.append({
                "name": bname,
                "position": [round(x, 5) for x in cv(t)],
                "rotation": [round(x, 5) for x in (cv(q[:3]) + [q[3]])],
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

    cdata = reader.raw(container, "bin")
    count, ptr = struct.unpack_from("<II", cdata, 8)
    crefs = reader.refs(container)
    attach = []
    for i in range(count):
        bone_idx, _, _, ref_idx = struct.unpack_from("<4I", cdata, ptr + 16 * i)
        if 1 <= ref_idx <= len(crefs):
            tname = crefs[ref_idx - 1]
            if tname.startswith("W3DMesh:"):
                attach.append((tname, bone_idx if 0 <= bone_idx < len(poses) else 0))

    kept_meshes = []
    skipped_names = []
    for mname, bn in attach:
        mesh_id = mname.split(":", 1)[1]
        if mesh_filter is not None and mesh_filter(mesh_id):
            skipped_names.append(mesh_id.split(".", 1)[-1])
            continue
        mrow = reader.rows.get(mname)
        if not mrow:
            continue
        r = decode_mesh(reader, mrow)
        a = r["attributes"]
        if "p0" not in a or "t0" not in a:
            continue
        pal = r["bone_palette"]
        n0 = a.get("n0", [[0.0, 0.0, 1.0]] * len(a["p0"]))
        verts, normals, joints, weights = [], [], [], []
        for i, p in enumerate(a["p0"]):
            ws = a["w0"][i] if "w0" in a else [1, 0, 0, 0]
            total = sum(ws)
            if total <= 0:
                ws = [1, 0, 0, 0]
                total = 1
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
                weights.append(round(w / total, 4))
                if not w:
                    continue
                t, q = poses[k]
                pv = a.get("p" + str(j), a["p0"])[i]
                nv = a.get("n" + str(j), n0)[i]
                v = rotate(q, pv)
                n_vec = rotate(q, nv)
                for ax in range(3):
                    pos[ax] += (t[ax] + v[ax]) * w / total
                    nrm[ax] += n_vec[ax] * w / total
            verts.extend(round(x, 4) for x in cv(pos))
            normals.extend(round(x, 4) for x in cv(nrm))

        mat_out = {}
        is_infantry_shader = str(r.get("shader", "")).lower() == "infantry.fx"
        for ch in ("DiffuseTexture", "NormalMap", "SpecMap", "DamagedTexture"):
            val = r["constants"].get(ch)
            if isinstance(val, dict) and str(val.get("asset", "")).startswith("Texture:"):
                tasset = val["asset"]
                tstem = tasset.split(":", 1)[1]
                if save_texture_png(reader, tasset, out_dir / f"{tstem}.png"):
                    mat_out[ch] = f"{tstem}.png"
        if not mat_out.get("DiffuseTexture") and (allow_texture0 or is_infantry_shader):
            val0 = r["constants"].get("Texture_0")
            if isinstance(val0, dict) and str(val0.get("asset", "")).startswith("Texture:"):
                tasset = val0["asset"]
                tstem = tasset.split(":", 1)[1]
                if save_texture_png(reader, tasset, out_dir / f"{tstem}.png"):
                    mat_out["DiffuseTexture"] = f"{tstem}.png"
        if not mat_out.get("DiffuseTexture"):
            skipped_names.append(mesh_id.split(".", 1)[-1] + "(no_tex)")
            continue

        sub_up = mesh_id.split(".", 1)[-1].upper()
        kept_meshes.append({
            "name": mesh_id,
            "vertices": verts,
            "normals": normals,
            "uv": [round(x, 4) for pair in a["t0"] for x in pair],
            "bones": joints,
            "weights": weights,
            "indices": r["indices"],
            "material": mat_out,
            "alpha_test": bool(r["constants"].get("AlphaTestEnable", False)) and not is_infantry_shader,
            "alpha_house_mask": is_infantry_shader,
            "skinned_operator": is_infantry_shader,
            "shader": r["shader"],
            "attack_glow": sub_up == "ATTACKGLOW",
        })

    return {
        "hier_stem": hier_stem,
        "bones": bones,
        "meshes": kept_meshes,
        "skipped": skipped_names,
    }


def extract_collapse(reader: StreamReader, collapse_xml_stem: str, col_container_name: str, out_dir: Path):
    hits = [p for p in SDK.rglob("*.xml") if p.stem.lower() == collapse_xml_stem.lower()]
    if not hits:
        return None
    root = ET.parse(hits[0]).getroot()
    ns = {"s": "uri:ea.com:eala:asset"}
    draw = root.find(".//s:DynamicsDraw", ns)
    explodiness = float(draw.get("Explodiness", "3.0")) if draw is not None else 3.0
    fling = float(draw.get("FlingPerturbation", "20.0")) if draw is not None else 20.0

    bodies_by_hash = {}
    if draw is not None:
        for bv in draw.findall(".//s:BoneVolume", ns):
            bname = bv.get("BoneName", "")
            if not bname:
                continue
            bodies_by_hash[poid(bname)] = {
                "bone": bname,
                "mass": float(bv.get("Mass", "1000.0")),
                "spinniness": float(bv.get("Spinniness", "3.0")),
            }

    container = reader.find_ci("W3DContainer", col_container_name)
    if not container:
        return None
    hier_row = None
    for rname in reader.refs(container):
        if rname.startswith("W3DHierarchy:"):
            hier_row = reader.rows.get(rname)
            break
    if not hier_row:
        return None
    raw_bones = decode_hierarchy(reader, hier_row)
    wg = []
    for b in raw_bones:
        t, q = b["translation"], b["rotation_xyzw"]
        parent = b["parent"]
        if parent >= 0:
            pt, pq = wg[parent]
            t = [x + y for x, y in zip(pt, rotate(pq, t))]
            q = mul(pq, q)
        wg.append((t, q))

    cdata = reader.raw(container, "bin")
    count, ptr = struct.unpack_from("<II", cdata, 8)
    crefs = reader.refs(container)
    attach = []
    for i in range(count):
        bone_idx, _, _, ref_idx = struct.unpack_from("<4I", cdata, ptr + 16 * i)
        if 1 <= ref_idx <= len(crefs) and crefs[ref_idx - 1].startswith("W3DMesh:"):
            attach.append((crefs[ref_idx - 1], bone_idx if 0 <= bone_idx < len(wg) else 0))

    pieces = []
    for mname, bn in attach:
        mesh_id = mname.split(":", 1)[1]
        if "_FILL" in mesh_id.upper():
            continue
        mrow = reader.rows.get(mname)
        if not mrow:
            continue
        r = decode_mesh(reader, mrow)
        a = r["attributes"]
        if "p0" not in a or "t0" not in a:
            continue
        pal = r["bone_palette"]
        n0 = a.get("n0", [[0.0, 0.0, 1.0]] * len(a["p0"]))

        mat_out = {}
        for ch in ("DiffuseTexture", "NormalMap", "SpecMap"):
            val = r["constants"].get(ch)
            if isinstance(val, dict) and str(val.get("asset", "")).startswith("Texture:"):
                tasset = val["asset"]
                tstem = tasset.split(":", 1)[1]
                if save_texture_png(reader, tasset, out_dir / f"{tstem}.png"):
                    mat_out[ch] = f"{tstem}.png"
        if not mat_out.get("DiffuseTexture"):
            continue

        positions = []
        normals = []
        owners = []
        for i, v in enumerate(a["p0"]):
            bi = pal[a["i0"][i][0]] if (pal and "i0" in a and a["i0"][i][0] < len(pal)) else bn
            if bi < 0 or bi >= len(wg):
                bi = 0
            t, q = wg[bi]
            positions.append(cv([x + y for x, y in zip(t, rotate(q, v))]))
            normals.append(cv(rotate(q, n0[i])))
            # Walk up to nearest rigid debris bone in BoneVolumes if possible
            cur = bi
            while cur >= 0 and raw_bones[cur]["name_hash"] not in bodies_by_hash:
                cur = raw_bones[cur]["parent"]
            owners.append(cur if cur >= 0 else bi)

        groups = {}
        idxs = r["indices"]
        for t_i in range(0, len(idxs), 3):
            tri = idxs[t_i:t_i + 3]
            owner = owners[tri[0]]
            groups.setdefault(owner, []).extend(tri)

        for owner, tris in sorted(groups.items()):
            remap = {}
            pv, pn, pu, pi = [], [], [], []
            for oi in tris:
                ni = remap.get(oi)
                if ni is None:
                    ni = len(remap)
                    remap[oi] = ni
                    pv.append(positions[oi])
                    pn.append(normals[oi])
                    pu.append(a["t0"][oi])
                pi.append(ni)
            if not pv:
                continue
            cx = sum(p[0] for p in pv) / len(pv)
            cy = sum(p[1] for p in pv) / len(pv)
            cz = sum(p[2] for p in pv) / len(pv)
            center = [round(cx, 4), round(cy, 4), round(cz, 4)]
            bhash = raw_bones[owner]["name_hash"] if 0 <= owner < len(raw_bones) else ""
            bmeta = bodies_by_hash.get(bhash, {"bone": f"piece_{owner}", "mass": 1200.0, "spinniness": 3.0})
            pieces.append({
                "name": bmeta["bone"],
                "mass": round(float(bmeta["mass"]), 2),
                "spinniness": round(float(bmeta["spinniness"]), 3),
                "center": center,
                "vertices": [round(p[ax] - center[ax], 4) for p in pv for ax in range(3)],
                "normals": [round(n[ax], 4) for n in pn for ax in range(3)],
                "uv": [round(x, 4) for pair in pu for x in pair],
                "indices": pi,
                "material": mat_out,
                "alpha_test": bool(r["constants"].get("AlphaTestEnable", False)),
            })

    return {
        "model": col_container_name,
        "explodiness": explodiness,
        "fling_perturbation": fling,
        "pieces": pieces,
    }


def main():
    reader = StreamReader(GAME)
    OUT.mkdir(parents=True, exist_ok=True)

    # Export shared RA3 building FX & damage textures
    fx_dir = OUT / "_fx"
    fx_dir.mkdir(parents=True, exist_ok=True)
    fx_ok = []
    for tname in SHARED_FX_TEXTURES:
        trow = reader.find_ci("Texture", tname)
        if trow and save_texture_png(reader, trow["name"], fx_dir / f"{tname}.png"):
            fx_ok.append(tname)
    print(f"[FX] Exported {len(fx_ok)}/{len(SHARED_FX_TEXTURES)} shared FX textures: {fx_ok}", flush=True)

    # Export shared RA3 Uprising native construction-site scaffolds (_scaffolds/{small,medium,large}.json)
    scaf_dir = OUT / "_scaffolds"
    scaf_dir.mkdir(parents=True, exist_ok=True)
    scaf_ok = []
    for tier_id, cname in SHARED_SCAFFOLDS:
        spack = extract_container_skinned(
            reader,
            cname,
            scaf_dir,
            {},
            mesh_filter=lambda mid: "_FILL" in mid.upper(),
            allow_texture0=True,
        )
        arow = reader.find_ci("W3DAnimation", cname)
        if spack and spack["meshes"] and arow:
            sdec = decode_animation(reader, arow, include_visibility=True)
            xs = [x for m in spack["meshes"] for x in m["vertices"][0::3]]
            ys = [y for m in spack["meshes"] for y in m["vertices"][1::3]]
            zs = [z for m in spack["meshes"] for z in m["vertices"][2::3]]
            aabb_min = [round(min(xs), 4), round(min(ys), 4), round(min(zs), 4)] if xs else [-1.0, 0.0, -1.0]
            aabb_max = [round(max(xs), 4), round(max(ys), 4), round(max(zs), 4)] if xs else [1.0, 1.0, 1.0]
            (scaf_dir / f"{tier_id}.json").write_text(
                json.dumps({
                    "source": cname,
                    "aabb_min": aabb_min,
                    "aabb_max": aabb_max,
                    "bones": spack["bones"],
                    "meshes": spack["meshes"],
                    "clip": {
                        "name": arow["name"].split(":", 1)[1],
                        "fps": sdec["fps"],
                        "frames": sdec["frames"],
                        "channels": sdec["channels"],
                    },
                }, ensure_ascii=False, separators=(",", ":")),
                encoding="utf-8",
            )
            scaf_ok.append(f"{tier_id}={cname}({len(spack['meshes'])}m,{len(spack['bones'])}b,{sdec['frames']}f)")
    print(f"[SCAFFOLDS] Exported {len(scaf_ok)}/{len(SHARED_SCAFFOLDS)}: {scaf_ok}", flush=True)

    if "--scaffolds-only" in sys.argv:
        return

    only_ids = set(a.strip() for a in sys.argv[1:] if a.strip() and not a.startswith("-"))
    summary = []
    for out_id, xml_path, extra_hides, opts in TARGETS:
        if only_ids and out_id not in only_ids:
            continue
        model_name, xml_hides, name_map, turret_meta = parse_xml_info(xml_path)
        out_dir = OUT / out_id
        out_dir.mkdir(parents=True, exist_ok=True)

        keep_glow = bool(opts.get("keep_attack_glow", False))
        main_pack = extract_container_skinned(
            reader,
            model_name,
            out_dir,
            name_map,
            mesh_filter=lambda mid: should_hide_mesh(mid, xml_hides, extra_hides, out_id, keep_glow),
            allow_texture0=keep_glow,
        )
        if not main_pack:
            print(f"[MISS] {out_id}: W3DContainer:{model_name} not found", flush=True)
            continue

        # 1. skin.json
        skin_payload = {"bones": main_pack["bones"], "meshes": main_pack["meshes"]}
        if turret_meta:
            skin_payload["turret"] = turret_meta
        (out_dir / "skin.json").write_text(
            json.dumps(skin_payload, ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )

        # 2. animations.json (main skeleton animations, including visibility channels)
        clips_data = {}
        slot_map = {}
        hier_stem = main_pack["hier_stem"]
        for slot_name, aname in opts.get("main_anims", {}).items():
            if not aname:
                continue
            arow = reader.find_ci("W3DAnimation", aname)
            if not arow:
                continue
            ckey = arow["name"].split(":", 1)[1]
            decoded = decode_animation(reader, arow, include_visibility=True)
            if hier_stem and decoded["hierarchy"] and not decoded["hierarchy"].lower().endswith(hier_stem.lower()):
                continue
            clips_data[ckey] = {
                "fps": decoded["fps"],
                "frames": decoded["frames"],
                "channels": decoded["channels"],
            }
            slot_map[slot_name] = ckey
        (out_dir / "animations.json").write_text(
            json.dumps({"slots": slot_map, "clips": clips_data}, ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )

        # 3. build_anim.json (separate Allied *_BLD_SKN / AUMCV_TRANS unfold models + animations)
        bmod = opts.get("build_module")
        build_info = "main" if "build" in slot_map else "none"
        bmod_path = out_dir / "build_anim.json"
        if bmod:
            bpack = extract_container_skinned(
                reader,
                bmod["container"],
                out_dir,
                name_map,
                mesh_filter=lambda mid: "_FILL" in mid.upper() or "FX_" in mid.upper() or "MUZZLE" in mid.upper(),
                allow_texture0=True,
            )
            arow = reader.find_ci("W3DAnimation", bmod["anim"])
            if bpack and bpack["meshes"] and arow:
                bdec = decode_animation(reader, arow, include_visibility=True)
                bmod_path.write_text(
                    json.dumps({
                        "bones": bpack["bones"],
                        "meshes": bpack["meshes"],
                        "clip": {
                            "name": arow["name"].split(":", 1)[1],
                            "fps": bdec["fps"],
                            "frames": bdec["frames"],
                            "channels": bdec["channels"],
                        },
                    }, ensure_ascii=False, separators=(",", ":")),
                    encoding="utf-8",
                )
                build_info = f"ext({len(bpack['meshes'])}m,{bdec['frames']}f,{len(bdec['channels'])}ch)"
        elif bmod_path.exists():
            bmod_path.unlink()

        # 4. extras.json (animated sub-attachments: door / gag / arm / charge)
        extras_out = {}
        for ex in opts.get("extras", []):
            epack = extract_container_skinned(
                reader,
                ex["container"],
                out_dir,
                name_map,
                mesh_filter=lambda mid: "_FILL" in mid.upper(),
                allow_texture0=True,
            )
            if not epack or not epack["meshes"]:
                continue
            eclip = None
            if ex.get("anim"):
                arow = reader.find_ci("W3DAnimation", ex["anim"])
                if arow:
                    edec = decode_animation(reader, arow, include_visibility=True)
                    eclip = {
                        "name": arow["name"].split(":", 1)[1],
                        "fps": edec["fps"],
                        "frames": edec["frames"],
                        "channels": edec["channels"],
                    }
            extras_out[ex["slot"]] = {
                "attach_bone": ex.get("attach_bone", ""),
                "fx_additive": bool(ex.get("fx_additive", False)),
                "bones": epack["bones"],
                "meshes": epack["meshes"],
                "clip": eclip,
            }
        extras_path = out_dir / "extras.json"
        if extras_out:
            extras_path.write_text(
                json.dumps(extras_out, ensure_ascii=False, separators=(",", ":")),
                encoding="utf-8",
            )
        elif extras_path.exists():
            extras_path.unlink()

        # 5. collapse.json (native *_COL destruction pieces + official DynamicsDraw physics)
        col_data = extract_collapse(reader, opts["collapse_xml"], opts["collapse_model"], out_dir)
        col_cnt = 0
        if col_data and col_data["pieces"]:
            (out_dir / "collapse.json").write_text(
                json.dumps(col_data, ensure_ascii=False, separators=(",", ":")),
                encoding="utf-8",
            )
            col_cnt = len(col_data["pieces"])

        print(
            f"[OK] {out_id:14s} meshes={len(main_pack['meshes'])} slots={list(slot_map.keys())} "
            f"build={build_info} extras={list(extras_out.keys())} collapse_pieces={col_cnt}",
            flush=True,
        )
        summary.append(out_id)

    print(f"=== DONE: {len(summary)} / {len(TARGETS)} RA3 buildings fully exported ===", flush=True)


if __name__ == "__main__":
    main()
