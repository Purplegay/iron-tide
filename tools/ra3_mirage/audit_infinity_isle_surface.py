"""只读取零售无限岛与移植产物，核对高度、灯光、地表子块和道路高光。"""
import argparse
import hashlib
import json
import struct
from pathlib import Path

from PIL import Image
from export_ra3_skirmish_3d import DEFAULT_GAME, DEFAULT_OUT_ROOT
from extract_uprising import Big
from import_uprising_map import StreamPool, decode_dds_to_image, parse_ckmp


def audit(game: Path, package: Path) -> dict:
    archive = Big(game / "MapsMultiplayer.big")
    key = r"data\maps\official\map_mp_2_rao1\map_mp_2_rao1.map"
    raw = archive.read(key)
    _, chunks = parse_ckmp(raw)
    meta = json.loads((package / "map_meta.json").read_text(encoding="utf-8"))
    height = chunks["HeightMapData"][1]
    w, h, border, borders = struct.unpack_from("<4I", height)
    cells = w * h
    heights = struct.unpack_from(f"<{cells}H", height, 20 + borders * 16)
    hp = Image.open(package / "terrain_height.png").convert("RGB")
    heights_out = hp.load()
    worst = 0.0
    for y in range(border, h - border):
        for x in range(border, w - border):
            hi, lo, _ = heights_out[x, h - y - 1]
            value = -20.0 + 32.0 * ((hi << 8) + lo) / 65535
            original = heights[y * w + x] / 256.0 - 21.0
            worst = max(worst, abs(value - original))

    blend = chunks["BlendTileData"][1]
    pos = 4 + 9 * cells + ((w + 7) // 8) * h * 8
    _, count, _, class_count = struct.unpack_from("<4I", blend, pos)
    pos += 16
    classes = {}
    for _ in range(class_count):
        first, length, width, _, chars = struct.unpack_from("<4IH", blend, pos)
        pos += 18
        name = blend[pos:pos + chars].decode("latin1")
        pos += chars
        if width != 4 or length != 16:
            raise ValueError(f"未支持的纹理布局 {name}: {width}/{length}")
        for tile in range(first, first + length):
            classes[tile] = (name, first)
    ids = [0] + [struct.unpack_from("<I", blend, pos + 8 + 18 * i)[0] for i in range(count - 1)]
    layers = [struct.unpack_from(f"<{cells}H", blend, 4 + n * cells * 2) for n in range(3)]
    splat = Image.open(package / "terrain_splat.png").convert("RGBA").load()
    extra = Image.open(package / "terrain_splat_extra.png").convert("RGB").load()
    names = [layer["name"] for layer in meta["atlas_slots"]]
    errors = [0, 0, 0]
    checked = [0, 0, 0]
    for j in range(cells):
        x, y = j % w, j // w
        primary, secondary, mix1, uv1 = splat[x, h - 1 - y]
        third, mix2, uv2 = extra[x, h - 1 - y]
        for layer, slot, phase in [(0, primary, 0), (1, secondary, 255 - uv1), (2, third, uv2)]:
            if (layer == 1 and not mix1) or (layer == 2 and not mix2):
                continue
            index = layers[layer][j]
            tile = ids[index] if layer else index
            name, first = classes[tile // 4]
            macro = tile // 4 - first
            source_xy = (2 * (macro % 4) + tile % 2, 2 * (macro // 4) + (tile // 2) % 2)
            exported_xy = ((x + phase % 8) % 8, (y + phase // 8) % 8)
            checked[layer] += 1
            errors[layer] += int(name != names[slot // meta["slot_stride"]] or source_xy != exported_xy)

    pool = StreamPool(game, archive, key.rsplit(chr(92), 1)[0] + chr(92))
    road = pool.rows_by_name["road:yucatandirtroad01"]
    name = next(s for s in pool.ref_names(road) if s.startswith("Texture:") and "_nrm" in s.lower())
    src = decode_dds_to_image(pool.get_bin(pool.rows_by_name[name.lower()])).getchannel("A")
    baked = Image.open(package / "textures/road_yucatandirtroad01_spec.png").convert("L")
    same_road = src.size == baked.size and src.tobytes() == baked.tobytes()
    light = struct.unpack_from("<9f", chunks["GlobalLighting"][1], 4)
    baked_light = sum((meta["lighting"][k] for k in ["ambient", "sun_color", "sun_dir_sage"]), [])
    light_error = max(abs(a - b) for a, b in zip(light, baked_light))
    return dict(map_sha256=hashlib.sha256(raw).hexdigest(), playable_vertices=(w-2*border)*(h-2*border),
                max_height_error=worst, layer_cells_checked=checked, layer_mismatches=errors,
                road_source_alpha=src.getextrema(), road_mask_exact=same_road,
                lighting_metadata_error=light_error, passed=worst <= 32/65535 and not any(errors)
                and same_road and light_error < 0.00051 and meta["texture_period_cells"] == 8)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=DEFAULT_GAME)
    parser.add_argument("--package", type=Path, default=DEFAULT_OUT_ROOT / "ra3_infinity_isle")
    parser.add_argument("--report", type=Path)
    args = parser.parse_args()
    result = audit(args.game, args.package)
    output = json.dumps(result, indent=2) + "\n"
    print(output, end="")
    if args.report:
        args.report.write_text(output, encoding="utf-8")
    raise SystemExit(0 if result["passed"] else 1)
