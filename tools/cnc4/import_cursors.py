"""Extract authentic Command & Conquer 4: Tiberian Twilight cursors from retail Steam install."""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/ra3_mirage"))
from extract_uprising import Big, manifest  # noqa: E402

GAME_DATA = Path(r"C:\Program Files (x86)\Steam\steamapps\common\Command and Conquer 4 Tiberian Twilight\Data")
OUT_DIR = ROOT / "iron_tide/assets/cnc4/cursors"
REF_OUT = ROOT / "refs/cnc4-gdi/cursors_extraction.json"


def chunks(raw: bytes):
    p = 0
    while p + 8 <= len(raw):
        tag, n = struct.unpack_from("<4sI", raw, p)
        yield tag, raw[p + 8 : p + 8 + n]
        p += 8 + n + (n & 1)


def decode_ani(path: Path) -> tuple[list[tuple[Image.Image, int, int]], list[int], list[int]]:
    raw = path.read_bytes()
    assert raw[:4] == b"RIFF" and raw[8:12] == b"ACON", f"Invalid ANI header: {path}"
    parts = dict(chunks(raw[12:]))
    _, count, steps, _, _, _, _, rate, _ = struct.unpack("<9I", parts[b"anih"])
    order = list(struct.unpack(f"<{steps}I", parts[b"seq "])) if b"seq " in parts else list(range(count))
    rates = list(struct.unpack(f"<{steps}I", parts[b"rate"])) if b"rate" in parts else [rate] * steps
    images: list[tuple[Image.Image, int, int]] = []
    for tag, b in chunks(parts[b"LIST"][4:]):
        if tag != b"icon":
            continue
        w, h, _, _, hx, hy, _, off = struct.unpack_from("<4B2H2I", b, 6)
        w = 256 if w == 0 else w
        h = 256 if h == 0 else h
        depth = struct.unpack_from("<H", b, off + 14)[0]
        assert depth in (24, 32), f"Unsupported bit depth {depth} in {path}"
        pixels = b[off + 40 :]
        if depth == 32:
            im = Image.frombytes("RGBA", (w, h), pixels, "raw", "BGRA", 0, -1)
        else:
            im = Image.frombytes("RGB", (w, h), pixels, "raw", "BGR", 0, -1)
            mask = Image.frombytes("1", (w, h), pixels[3 * w * h :], "raw", "1;I", 0, -1)
            im.putalpha(mask.convert("L"))
        assert im.getbbox() is not None, f"Blank cursor frame in {path}"
        assert 0 <= hx < w and 0 <= hy < h, f"Hotspot {(hx, hy)} out of bounds {(w, h)} in {path}"
        assert max(w, h) <= 64, f"Unexpected cursor size {(w, h)} in {path}"
        images.append((im, hx, hy))
    assert len(images) == count, f"Expected {count} frames in {path}, got {len(images)}"
    assert len(order) == len(rates) == steps
    return images, order, rates


def resolve_cursor_file(cursor_dir: Path, stem: str) -> Path:
    wanted = (stem + ".ani").lower()
    for p in cursor_dir.iterdir():
        if p.name.lower() == wanted:
            return p
    raise FileNotFoundError(f"Missing C&C4 cursor ANI: {stem}.ani in {cursor_dir}")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    REF_OUT.parent.mkdir(parents=True, exist_ok=True)
    cursor_dir = GAME_DATA / "Data/Cursors"
    big = Big(GAME_DATA / "GlobalStream.big")
    rows = manifest(big.read(r"data\global.manifest"), "global")[0]
    blob = big.read(r"data\global.bin")

    cell = 32
    cols = 16
    atlas = Image.new("RGBA", (cols * cell, cols * cell), (0, 0, 0, 0))
    pos = 0
    file_cache: dict[str, list[list[int]]] = {}
    mapping: dict[str, list[list[int]]] = {}
    source_files: dict[str, dict] = {}

    for row in rows:
        if not row["name"].startswith("MouseCursor:"):
            continue
        key = row["name"].split(":", 1)[1]
        raw_name = blob[row["offset"] + 16 : row["offset"] + row["size"]].split(b"\0")[0].decode("ascii")
        stem = raw_name[:-4] if raw_name.lower().endswith(".cur") else raw_name
        directions = 8 if stem.lower() == "sccscroll" else 1
        for direction in range(directions):
            file_stem = f"{stem}{direction}" if directions > 1 else stem
            cache_key = file_stem.lower()
            if cache_key not in file_cache:
                ani_path = resolve_cursor_file(cursor_dir, file_stem)
                images, order, rates = decode_ani(ani_path)
                placed: list[tuple[int, int, int, int, int, int]] = []
                for im, hx, hy in images:
                    assert im.size == (cell, cell), f"Expected 32x32 in {ani_path}, got {im.size}"
                    left = (pos % cols) * cell
                    top = (pos // cols) * cell
                    atlas.paste(im, (left, top))
                    placed.append((left, top, im.width, im.height, hx, hy))
                    pos += 1
                seq = []
                for idx, ticks in zip(order, rates):
                    left, top, w, h, hx, hy = placed[idx]
                    seq.append([left, top, w, h, hx, hy, max(1, int(ticks))])
                file_cache[cache_key] = seq
                source_files[ani_path.name] = {
                    "unique_frames": len(images),
                    "steps": len(seq),
                    "total_ticks": sum(item[6] for item in seq),
                    "hotspot": [images[0][1], images[0][2]],
                }
            out_key = f"{key}{direction}" if direction else key
            mapping[out_key] = file_cache[cache_key]

    assert pos <= cols * cols, f"Atlas overflow: {pos} unique frames"
    atlas_h = ((pos + cols - 1) // cols) * cell
    atlas.crop((0, 0, cols * cell, atlas_h)).save(OUT_DIR / "mouse.png")
    (OUT_DIR / "mouse.json").write_text(json.dumps(mapping, separators=(",", ":")), encoding="utf-8")
    summary = {
        "source": str(GAME_DATA),
        "definitions": sum(1 for row in rows if row["name"].startswith("MouseCursor:")),
        "sequences": len(mapping),
        "ani_files": len(file_cache),
        "unique_frames": pos,
        "atlas_size": [cols * cell, atlas_h],
        "files": source_files,
    }
    REF_OUT.write_text(json.dumps(summary, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(
        f"CNC4_CURSORS definitions={summary['definitions']} sequences={summary['sequences']} "
        f"ani_files={summary['ani_files']} unique_frames={pos} atlas={cols * cell}x{atlas_h}"
    )


if __name__ == "__main__":
    main()
