"""Match retail maps to Uprising's civilian structure definitions and W3D containers."""
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2] / "refs/ea-modding-support/Uprising/Xml"


def sites(templates):
    definitions = ET.parse(ROOT / "GlobalData/GlobalDefines.xml")
    values = {e.get("name"): e.get("value") for e in definitions.iter() if e.get("name", "").startswith("CIV_")}
    paths = {p.stem.lower(): p for p in (ROOT / "Civilian").glob("*/Buildings/*.xml")}
    # Floating Island stores two occupiable buildings alongside scenery.
    for name in ("FI_Building01","FI_Building02"):
        paths[name.lower()] = ROOT / "Civilian/Floating_Island_FI/Props" / (name+".xml")
    result = {}
    for name in sorted(set(templates)):
        path = paths.get(name.lower())
        if not path or name.lower() == "yu_tikihut01":
            continue
        root = ET.parse(path)
        parent = next((e.get("inheritFrom", "") for e in root.iter()
                       if e.get("inheritFrom", "").startswith("BaseCivilianStructure")), "")
        size = parent.removeprefix("BaseCivilianStructure").upper()
        if "CIV_CONTAIN_" + size not in values:
            continue
        model = next(e.get("Name") for e in root.iter() if e.tag.split("}")[-1] == "Model" and e.get("Name"))
        result[name] = ("RA3_CIV_" + name.upper(), model, int(float(values["CIV_CONTAIN_" + size])),
                        int(float(values["CIV_HEALTH_" + size])))
    return result
