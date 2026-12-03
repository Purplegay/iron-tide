"""Decode retail PostEffectsChunk v2 and its uncompressed DirectDraw volume LUT."""
import argparse
import json
import struct
from pathlib import Path

from PIL import Image

import import_uprising_map as maps
from extract_uprising import Big


def read_text(data, offset):
    size, = struct.unpack_from("<H", data, offset)
    end = offset + 2 + size
    if end > len(data):
        raise ValueError("Truncated map string")
    return data[offset + 2:end].decode("latin1"), end


def post_effects(version, data):
    if version != 2:
        raise ValueError(f"Unsupported PostEffectsChunk version {version}")
    count, = struct.unpack_from("<I", data)
    offset = 4
    effects = []
    for _ in range(count):
        name, offset = read_text(data, offset)
        fields, = struct.unpack_from("<I", data, offset)
        offset += 4
        params = {}
        for _ in range(fields):
            key, offset = read_text(data, offset)
            kind, offset = read_text(data, offset)
            if kind == "Texture":
                value, offset = read_text(data, offset)
            elif kind in ("Float", "Float2", "Float3", "Float4"):
                n = int(kind[-1]) if kind[-1].isdigit() else 1
                values = struct.unpack_from(f"<{n}f", data, offset)
                offset += 4 * n
                value = values[0] if n == 1 else list(values)
            else:
                raise ValueError(f"Unsupported {name}.{key} value type {kind}")
            if key in params:
                raise ValueError(f"Repeated parameter {name}.{key}")
            params[key] = value
        effects.append({"name": name, "parameters": params})
    if offset != len(data):
        raise ValueError(f"Unconsumed post-effect bytes: {len(data) - offset}")
    return effects


def water_areas(version, data):
    if version != 2:
        raise ValueError(f"Unsupported StandingWaterAreas version {version}")
    count, = struct.unpack_from("<I", data)
    pos = 4
    areas = []
    for _ in range(count):
        area_id, = struct.unpack_from("<I", data, pos)
        name, pos = read_text(data, pos + 4)
        layer, pos = read_text(data, pos)
        speed, additive = struct.unpack_from("<fB", data, pos)
        bump, pos = read_text(data, pos + 5)
        sky, pos = read_text(data, pos)
        npoints, = struct.unpack_from("<I", data, pos)
        pos += 4
        end = pos + npoints * 8
        if end + 4 > len(data):
            raise ValueError("Invalid water polygon extent")
        points = list(struct.iter_unpack("<ff", data[pos:end]))
        height, = struct.unpack_from("<I", data, end)
        shader, pos = read_text(data, end + 4)
        tint, pos = read_text(data, pos)
        areas.append(dict(id=area_id, name=name, layer=layer, uv_speed=speed, additive=additive,
                          bump=bump, sky=sky, points=points, height=height, shader=shader, tint=tint))
    if pos != len(data):
        raise ValueError(f"Unconsumed water bytes: {len(data) - pos}")
    return areas


def volume_strip(data):
    _, start, length = struct.unpack_from("<III", data)
    dds = data[start:start + length]
    if len(dds) != length or dds[:4] != b"DDS " or len(dds) < 128:
        raise ValueError("Invalid retail DDS extent")
    height, width, pitch, depth = struct.unpack_from("<4I", dds, 12)
    fmt_size, flags, fourcc, bits, red, green, blue, _ = struct.unpack_from("<8I", dds, 76)
    caps2, = struct.unpack_from("<I", dds, 112)
    if not (width == height == depth and width > 1 and caps2 & 0x200000 and
            (fmt_size, fourcc, bits, red, green, blue) == (32, 0, 32, 0xff0000, 0xff00, 0xff)
            and flags & 0x40 and len(dds) == 128 + width**3 * 4):
        raise ValueError("Unsupported volume format or mip layout")
    # Texture3D axis order is X=red, Y=green, Z=blue. Stack the slices vertically.
    return Image.frombytes("RGB", (width, height * depth), dds[128:], "raw", "BGRX")


def export_color_grade(pool, chunks, out_dir):
    record = chunks.get("PostEffectsChunk")
    if not record:
        return {}
    effects = post_effects(*record)
    result = {"post_effects": effects, "standing_water": water_areas(*chunks["StandingWaterAreas"])}
    lookup = next((item["parameters"] for item in effects if item["name"] == "LookupTable"), {})
    if lookup.get("LookupTexture") and "BlendFactor" in lookup:
        name = "Texture:" + lookup["LookupTexture"]
        row = pool.rows_by_name[name.lower()]
        strip = volume_strip(pool.get_bin(row))
        relative = "ea_fx/map_lookup_strip.png"
        (out_dir / relative).parent.mkdir(exist_ok=True)
        strip.save(out_dir / relative)
        result["color_grade"] = {"texture": relative, "asset": row["name"], "size": strip.width,
                                 "blend": lookup["BlendFactor"][0]}
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=maps.DEFAULT_GAME)
    parser.add_argument("--package", type=Path, required=True)
    args = parser.parse_args()
    archive = Big(args.game / "MapsMultiplayer.big")
    key = r"data\maps\official\map_mp_2_rao1\map_mp_2_rao1.map"
    _, chunks = maps.parse_ckmp(archive.read(key))
    pool = maps.StreamPool(args.game, archive, key.rsplit(chr(92), 1)[0] + chr(92))
    meta_path = args.package / "map_meta.json"
    meta = json.loads(meta_path.read_text(encoding="utf-8"))
    if meta.get("source_map") != "map_mp_2_rao1" or meta.get("source_big") != "MapsMultiplayer.big":
        raise SystemExit("Expected Infinity Isle package")
    derived = export_color_grade(pool, chunks, args.package)
    meta.update(derived)
    meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(derived))
