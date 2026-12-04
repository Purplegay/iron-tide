"""Audit the installed CNC4 roster against EA declarations. Run from any directory."""
import argparse
import gzip
import hashlib
import json
import re
from collections import defaultdict, deque
from pathlib import Path
from xml.etree import ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
XML = ROOT / "refs/ea-modding-support/Tiberian Twilight/Xml"
GAME = ROOT / "iron_tide"
XAI = "{uri:ea.com:eala:asset:instance}"
XI = "{http://www.w3.org/2001/XInclude}include"
ALIASES = {"UT1_IDLA":"IDLA", "UT1_AIDA":"IDLA", "UT2_AIDA":"UT2_IDLA", "UT3_AIDA":"UT3_IDLA", "T1_BLDA":"BLDA"}
SKIP = {"maps", "mapspecific", "obsolete", "pathfindertest"}

def tag(e):
    return e.tag.rsplit("}", 1)[-1]

def load(path):
    sidecar = path.with_name(path.name + ".bin")
    if sidecar.is_file():
        data = sidecar.read_bytes()
        if data[:4] != b"ITGZ":
            raise ValueError(f"Invalid asset header: {sidecar}")
        raw = gzip.decompress(data[8:])
        if len(raw) != int.from_bytes(data[4:8], "little"):
            raise ValueError(f"Invalid asset length: {sidecar}")
        return json.loads(raw)
    return json.loads(path.read_text("utf-8-sig"))

def targets():
    pack = load(GAME / "data/cnc4_gdi.json")
    text = (ROOT / "tools/cnc4/extract_gdi_prototype.mjs").read_text("utf-8")
    specs = {key:(file, prefix) for key,file,prefix in re.findall(
        r"id: '(C4GDI_\w+)',\s+xml: path.join\(XML_ROOT, '([^']+)'\),[^{}]+?animPrefix: '([^']+)'", text)}
    ext_path = ROOT / "tools/cnc4/extract_gdi_roster_ext.mjs"
    if ext_path.exists():
        ext_text = ext_path.read_text("utf-8")
        for key, file in re.findall(r"id:\s*'(C4GDI_\w+)',\s*xml:\s*'([^']+)'", ext_text):
            specs.setdefault(key, (file, ""))
    for obj in pack["units"] + pack["buildings"]:
        if obj["id"] not in specs:
            continue
        file, prefix = specs[obj["id"]]
        yield obj, XML / "GDI" / file, prefix

def particle_candidates(candidates):
    independent = [(p,e) for p,e in candidates if p.name.lower() != "zzzarenafxparticlesystem.xml"]
    return independent or candidates

# Only these exact EA source revisions are known to be malformed. A corrected
# release goes through the ordinary parser. Any new damage remains an error.
XML_REPAIRS = {
    "BaseObjects/BaseCivilian.xml": (
        "a5f5b11d4b8745d2889e30621a62b2affd95850e31181477f1d318aa27f7351c",
        "close GameObject start tag", b'MOVE_FOR_NOONE"', b'MOVE_FOR_NOONE">'),
    "Templates/Structure.xml": (
        "13e5232b5a5d552e0b58c7fbfbe650e9862c28a4992c5e90a66d22b7486816e2",
        "close Shape", b'Height="100.0">', b'Height="100.0"/>'),
    "Includes/GarrisonableStructureBehaviors.xml": (
        "781a64e6f0e420fb43219202e15a3ca9f1d94043d1525dd61e1f1979aca80403",
        "empty include (no behavior definitions in source)", b'-->',
        b'<Behaviors xmlns="uri:ea.com:eala:asset"/>'),
}


def parse_xml(path, repairs=None):
    try:
        return ET.parse(path)
    except ET.ParseError:
        relative = path.resolve().relative_to(XML.resolve()).as_posix()
        rule = XML_REPAIRS.get(relative)
        if not rule:
            raise
        digest, action, old, new = rule
        raw = path.read_bytes().replace(b"\r\n", b"\n")
        if hashlib.sha256(raw).hexdigest() != digest or raw.count(old) != 1:
            raise
        tree = ET.ElementTree(ET.fromstring(raw.replace(old, new, 1)))
        if repairs is not None:
            repairs[relative] = action
        return tree


def inventory(repairs=None):
    defs = defaultdict(list)
    errors = []
    for p in sorted(XML.rglob("*.xml")):
        if any(part.lower() in SKIP for part in p.relative_to(XML).parts[:-1]) or p.name.lower() in ("voice_betaonly.xml","soundeffects_betaonly.xml"):
            continue
        try:
            tree = parse_xml(p, repairs)
        except (ET.ParseError, ValueError) as err:
            errors.append([p.relative_to(XML).as_posix(), str(err)])
            continue
        for e in tree.getroot():
            if e.get("id"):
                defs[e.get("id").lower()].append((p,e))
    return defs, errors

# Only cross asset-typed edges. Names such as "GDI", "ALL" and local module IDs are not references.
EDGE_FIELDS = set("""inheritFrom Template ProjectileTemplate FXParticleSystemTemplate FireFX FireVeteranFX FireStrongCounterFX HitGroundFX DetonateFX Effect Particle FireSound Sound FX DeathFX OCL CreationList ObjectCreationList WeaponTemplate Weapon WeaponName Warhead AttributeModifier AttributeModifierName Armor Locomotor SpecialPowerTemplate SpecialPower GameObject ObjectFilter VictimObjectFilter RefractionAdditionalTargetFilter CommandSet Cmd TriggeredBy ConflictsWith NeededUpgrade Upgrade DisplayUpgrade SpawnTemplate UnitTemplate AudioEvent MajorFX MinorFX AnimationSound LaserTemplate WarheadTemplate WeaponOCL ObjectTemplate DeathWeapon""".split())

def graph(start, defs):
    queue = deque([start])
    seen = {}
    ambiguous = set()
    missing = set()
    while queue:
        p, node = queue.popleft()
        key = (p, tag(node), node.get("id"))
        if key in seen:
            continue
        seen[key] = node
        for e in node.iter():
            values = [(k,v) for k,v in e.attrib.items() if k != "id"]
            values.append((tag(e), (e.text or "").strip()))
            for field, value in values:
                if not value or field not in EDGE_FIELDS:
                    continue
                ref = value.rsplit(":", 1)[-1].lower()
                candidates = defs.get(ref, [])
                if field in ("Particle","FXParticleSystemTemplate"):
                    candidates = particle_candidates([(path,n) for path,n in candidates if tag(n)=="FXParticleSystemTemplate"])
                if field in ("WeaponTemplate","DeathWeapon","WarheadTemplate","WeaponName"):
                    candidates = [(path,n) for path,n in candidates if tag(n)=="WeaponTemplate"]
                if field in ("TriggeredBy","ConflictsWith","NeededUpgrade","DisplayUpgrade","Upgrade"):
                    candidates = [(path,n) for path,n in candidates if tag(n)=="UpgradeTemplate"]
                if field == "inheritFrom":
                    candidates = [(path,n) for path,n in candidates if tag(n) == tag(e)]
                local = [(path,n) for path,n in candidates if path == p]
                candidates = local or candidates
                if len(candidates) == 1:
                    queue.append(candidates[0])
                elif len(candidates) > 1:
                    for candidate in candidates:
                        queue.append(candidate)
                    ambiguous.add((p.relative_to(XML).as_posix(), field, value))
                elif field in ("inheritFrom","ProjectileTemplate","VictimObjectFilter","FXParticleSystemTemplate","HitGroundFX","FireFX","FireSound"):
                    missing.add((p.relative_to(XML).as_posix(), field, value))
            if e.tag == XI:
                href = e.get("href", "")
                inc = XML / href[5:] if href.upper().startswith("DATA:") else p.parent / href
                if inc.exists():
                    queue.append((inc, parse_xml(inc).getroot()))
                else:
                    missing.add((p.relative_to(XML).as_posix(), "include", href))
    return seen, sorted(ambiguous), sorted(missing)

def module_inventory(path, actor, defs):
    """Resolve module membership, retaining the source of each override."""
    lineage = []
    while actor is not None:
        if any(key == actor.get("id") for _,key,_ in lineage):
            raise ValueError("cyclic actor inheritance: "+actor.get("id"))
        lineage.append((path,actor.get("id"),actor))
        parent = actor.get("inheritFrom","").split(":")[-1].lower()
        bases = [(p,n) for p,n in defs.get(parent,[]) if tag(n)=="GameObject"]
        if len(bases)!=1: break
        path,actor = bases[0]
    def expand(path,node,stack=()):
        if node.tag != XI:
            yield path,node
            return
        href = node.get("href","")
        inc = XML / href[5:] if href.upper().startswith("DATA:") else path.parent / href
        if not inc.exists() or inc in stack: return
        root = parse_xml(inc).getroot()
        for entry in list(root) if tag(root) in ("AssetDeclaration","Behaviors","Draws","ClientBehaviors") else [root]:
            yield from expand(inc,entry,stack+(inc,))
    modules = {}
    for path,_,actor in reversed(lineage):
        for group in actor:
            kind = tag(group)
            if kind not in ("Behaviors","Draws","ClientBehaviors","ClientUpdates","Body","AI"): continue
            if group.get(XAI+"joinAction") in ("Replace","Remove"):
                modules = {k:v for k,v in modules.items() if k[0]!=kind}
            if group.get(XAI+"joinAction")=="Remove": continue
            for item in group:
                for origin,module in expand(path,item):
                    key = kind,module.get("id",tag(module))
                    action = module.get(XAI+"joinAction","Merge")
                    if action=="Remove":
                        modules.pop(key,None)
                        continue
                    if action=="Replace": modules.pop(key,None)
                    record = modules.setdefault(key,{"group":kind,"id":key[1],"sources":[]})
                    record["type"] = tag(module)
                    record["sources"].append(origin.relative_to(XML).as_posix())
    return [key for _,key,_ in reversed(lineage)],list(modules.values())

def analyze(defs):
    result = {}
    for obj,p,prefix in targets():
        uid = obj["id"]
        xml = parse_xml(p).getroot()
        actor = next(e for e in xml if tag(e) == "GameObject")
        closure, ambiguous, missing = graph((p,actor), defs)
        folder = GAME / obj["cnc4_model"].removeprefix("res://")
        clips = load(folder / "animations.json")
        if any((folder / name).is_file() for name in ("death_animations.json", "death_animations.json.bin")):
            clips.update(load(folder / "death_animations.json"))
        layers = {}
        for key in ("build", "dying", "main_mount", "air_mount"):
            if any((folder / (key + ext)).is_file() for ext in (".json", ".json.bin")):
                layers[key] = load(folder / (key + ".json"))
        clips.update(layers.get("build", {}).get("clips", {}))
        extended = not prefix
        if extended:
            model = next((e.get("Name") for e in actor.iter() if tag(e) == "Model" and e.get("Name")), "")
            prefix = model.upper().removesuffix("_SKN") + "_"
        anims = {}
        for e in actor.iter():
            name = e.get("AnimationName", "").upper()
            if name and name.startswith(prefix):
                short = name[len(prefix):]
                if extended and short == "BLDA01":
                    short = "BLDA"
                anims[name] = short in clips or ALIASES.get(short,short) in clips
        mats = defaultdict(set)
        meshes = load(folder / "skin.json")["meshes"]
        for layer in layers.values():
            meshes.extend(layer["meshes"])
        for mesh in meshes:
            shader = mesh.get("native_material",{}).get("shader","")
            mats[shader].update(mesh.get("material",{}).values())
        lineage, modules = module_inventory(p,actor,defs)
        result[uid] = {"lineage":lineage,"modules":modules,"source":p.relative_to(XML).as_posix(), "object":actor.get("id"),
            "declarations":[[path.relative_to(XML).as_posix(), kind, ident] for path,kind,ident in closure],
            "ambiguous":ambiguous, "unresolved":missing, "animations":anims,
            "materials":{k:sorted(v) for k,v in mats.items()},
            "layers":{k:{"clips":sorted(v["clips"]), "joints":v["joints"]} for k,v in layers.items()},
            "behaviors":[[tag(b),b.get("id",""),b.get(XAI+"joinAction","")] for group in actor if tag(group) in ("Behaviors","Draws","ClientBehaviors") for b in group]}
    return result

def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--report", type=Path, help="optional JSON report destination")
    args = cli.parse_args()
    repairs = {}
    defs, errors = inventory(repairs)
    result = analyze(defs)
    for uid,row in result.items():
        clips = row["animations"]
        absent = [k for k,v in clips.items() if not v]
        print(f"{uid}: assets={len(row['declarations'])} animations={sum(clips.values())}/{len(clips)} missing={','.join(absent)} unresolved={len(row['unresolved'])} ambiguous={len(row['ambiguous'])}")
    if args.report:
        args.report.write_text(json.dumps({"parse_errors":errors,"xml_repairs":repairs,"objects":result},indent=2,ensure_ascii=False),encoding="utf-8")
    print("Objects:",len(result),"XML parse errors:",len(errors), "XML repairs:",len(repairs))
    if errors: raise SystemExit(1)
if __name__ == "__main__":
    main()
