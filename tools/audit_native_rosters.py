"""Cross-check installed rosters against retail Uprising and EA XML without altering assets."""
from pathlib import Path
import argparse
import json
import sys
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools/ra3_mirage"))
from audit_soviet_roster import roster
from extract_uprising import Big, manifest, sha
from cnc4 import audit_port as cnc


def declarations(path, name, defines=None):
    obj = next(n for n in ET.parse(path).getroot() if cnc.tag(n) == "GameObject" and n.get("id") == name)
    health = {n.get("MaxHealth") for n in obj.iter() if n.get("MaxHealth")}
    values = {(defines or {}).get(v.removeprefix("=$"), v) for v in health}
    return {
        "xml": path.relative_to(ROOT).as_posix(),
        "object": name,
        "health_values": sorted({float(v) for v in values if v.replace(".", "", 1).isdigit()}),
        "draws": [cnc.tag(n) for n in obj.findall("./{*}Draws/*")],
        "powers": sorted({n.get("SpecialPowerTemplate") for n in obj.iter() if n.get("SpecialPowerTemplate")}),
        "weapons": sorted({n.get("Template") for n in obj.findall(".//{*}Weapon") if n.get("Template")}),
        "emitters": [dict(n.attrib) for n in obj.findall(".//{*}ParticleSysBone")],
        "behaviors": [cnc.tag(n) for n in obj.findall("./{*}Behaviors/*")],
    }


def audit(runtime=None):
    meta = cnc.load(ROOT / "refs/ra3-t1-voices/extraction.json")
    data = Big(Path(meta["source"]) / "Data/StaticStream.big").read("data\\static.manifest")
    if sha(data) != meta["manifest_sha256"]["StaticStream.big"]:
        raise ValueError("起义时刻零售清单发生变化")
    rows, _ = manifest(data, "static")
    retail = {r["name"].lower(): r for r in rows}
    xml = ROOT / "refs/ea-modding-support/Uprising/Xml"
    paths, records, _ = roster()
    paths["YURIKO"] = xml / "EP1/Japan/Units/JapanYurikoTech1.xml"
    records["YURIKO"] = cnc.load(cnc.GAME / "data/yuriko.json")["unit"]
    paths["R3REAPERTURRET"] = xml / "EP1/Soviet/Units/SovietHeavyWalkerDeployedTurret.xml"
    records["R3REAPERTURRET"] = {"name": "收割者部署炮塔"}
    results = {}
    problems = []
    for uid, src in sorted(paths.items()):
        row = records[uid]
        name = row.get("ra3_source", src.stem)
        entry = retail.get("gameobject:" + name.lower())
        if not entry:
            problems.append([uid, "零售对象缺失"])
        else:
            native = xml / entry["source"].split(":", 1)[-1]
            if native.is_file():
                src = native
        item = declarations(src, name)
        item["retail"] = entry["source"] if entry else None
        item["kind"] = "建筑" if "ra3_angle" in row or uid == "R3REAPERTURRET" else "单位"
        item["name"] = row.get("name", uid)
        if "cnc4_model" in row:
            folder = cnc.GAME / row["cnc4_model"].removeprefix("res://")
            for file in ["skin.json", "animations.json"]:
                if not (folder / file).exists() and not (folder / (file + ".bin")).exists():
                    problems.append([uid, file])
        results[uid] = item
    repairs = {}
    defs, errors = cnc.inventory(repairs)
    c4 = cnc.analyze(defs)
    defines = {n.get("name"): n.get("value") for n in
               ET.parse(cnc.XML / "GlobalData/GlobalDefines.xml").findall(".//{*}Define")}
    pack = cnc.load(cnc.GAME / "data/cnc4_gdi.json")
    for group in ["units", "buildings"]:
        for row in pack[group]:
            uid = row["id"]
            if uid not in c4:
                problems.append([uid, "缺少 XML 映射"])
                continue
            cfg = c4[uid]
            item = declarations(cnc.XML / cfg["source"], cfg["object"], defines)
            item.update(name=row["name"], kind="单位" if group == "units" else "建筑",
                        modules=cfg["modules"], materials=cfg["materials"], animations=cfg["animations"])
            for key in ["ambiguous", "unresolved"]:
                if cfg[key]:
                    problems.append([uid, key, cfg[key]])
            for clip, present in cfg["animations"].items():
                if not present:
                    problems.append([uid, clip])
            results[uid] = item
    station = cnc.load(cnc.GAME / "data/cnc4_mining.json")["buildings"][0]
    folder = cnc.GAME / station["cnc4_model"].removeprefix("res://")
    if not cnc.load(folder / "skin.json")["meshes"] or not cnc.load(folder / "animations.json"):
        problems.append([station["id"], "采集站模型或动画缺失"])
    results[station["id"]] = {"name": station["name"], "kind": "建筑", "object": "项目扩展", "xml": None}
    if runtime:
        active = {k: v for k, v in cnc.load(runtime).items() if v["era"] in ("ra3", "cnc4")}
        for uid in sorted(active.keys() ^ results.keys()):
            problems.append([uid, "运行时与源清单不一致"])
        for uid in active.keys() & results.keys():
            results[uid]["runtime"] = active[uid]
            hp = results[uid].get("health_values", [])
            if results[uid]["xml"] and len(hp) != 1:
                problems.append([uid, "生命值需核对继承或表达式", hp])
            elif len(hp) == 1 and active[uid].get("hp") != hp[0]:
                problems.append([uid, "原版和运行时生命值", hp[0], active[uid].get("hp")])
    return {"manifest": sha(data), "objects": results, "problems": problems, "xml_errors": errors, "xml_repairs": repairs,
            "scope": "直接声明和资源映射。CNC4 modules 含继承。未逐模块验证运行结果及渲染像素。"}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--report", type=Path)
    parser.add_argument("--runtime", type=Path, help="native_era_audit 导出的 roster.json")
    args = parser.parse_args()
    result = audit(args.runtime)
    if args.report:
        args.report.write_text(json.dumps(result, indent=2, ensure_ascii=False), encoding="utf8")
    print(len(result["objects"]), "objects", len(result["xml_errors"]), "XML errors", result["problems"])
    sys.exit(int(bool(result["problems"] or result["xml_errors"])))

