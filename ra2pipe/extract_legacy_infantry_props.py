"""Extract 256x256 transparent PBR stickers for legacy infantry heroes (E1, E2, TANY, BORIS).
Uses border flood-fill matting (preserving interior white dial/ceramic highlights),
white-fringe decontamination, crisp sharpening, and house_remap blue-cone protection."""

from collections import deque
from pathlib import Path
from PIL import Image, ImageEnhance, ImageFilter
import math

BRAIN = Path(r"C:\Users\admin\.gemini\antigravity\brain\f730bed7-4ef3-4179-8a97-ee15b68a790a")
OUT_DIR = Path(r"c:\Users\admin\IronTide\iron_tide\assets\cosmetics\heroes")
OUT_DIR.mkdir(parents=True, exist_ok=True)

GRIDS = [
    (BRAIN / "sentinel_props_grid_v2_1796182658806.jpg", [
        ("sentinel_optic.png", 0, 0),
        ("sentinel_aegis.png", 1, 0),
        ("sentinel_torso.png", 0, 1),
        ("sentinel_helmet.png", 1, 1),
    ]),
    (BRAIN / "ember_props_grid_v3_1796182700444.jpg", [
        ("ember_furnace.png", 0, 0),
        ("ember_pauldron.png", 1, 0),
        ("ember_torso.png", 0, 1),
        ("ember_helmet.png", 1, 1),
    ]),
    (BRAIN / "tanya_props_grid_clean_1796182738114.jpg", [
        ("tanya_spine.png", 0, 0),
        ("tanya_torso.png", 1, 0),
        ("tanya_c4.png", 0, 1),
        ("tanya_visor.png", 1, 1),
    ]),
    (BRAIN / "boris_props_grid_v2_1796182740661.jpg", [
        ("boris_pack.png", 0, 0),
        ("boris_rifle.png", 1, 0),
        ("boris_beret.png", 0, 1),
        ("boris_watch.png", 1, 1),
    ]),
]

# house_remap.gdshader base_color (#57a8ff)
BASE_BLUE = (0.3411764706, 0.6588235294, 1.0)
BASE_LEN = math.sqrt(sum(c * c for c in BASE_BLUE))


def is_bg_white(r, g, b):
    return r >= 232 and g >= 232 and b >= 232 and (max(r, g, b) - min(r, g, b)) <= 20


def flood_fill_cutout(crop_rgb: Image.Image) -> Image.Image:
    im = crop_rgb.convert("RGBA")
    w, h = im.size
    px = im.load()
    visited = bytearray(w * h)
    q = deque()

    def push(x, y):
        idx = y * w + x
        if visited[idx]:
            return
        r, g, b, _ = px[x, y]
        if is_bg_white(r, g, b):
            visited[idx] = 1
            q.append((x, y))

    for x in range(w):
        push(x, 0)
        push(x, h - 1)
    for y in range(h):
        push(0, y)
        push(w - 1, y)

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h:
                idx = ny * w + nx
                if not visited[idx]:
                    r, g, b, _ = px[nx, ny]
                    if is_bg_white(r, g, b):
                        visited[idx] = 1
                        q.append((nx, ny))

    # 2-pass anti-white-fringe decontamination on pixels adjacent to transparent bg
    for _ in range(2):
        border_edits = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                r, g, b, a = px[x, y]
                if a == 0:
                    continue
                adj_trans = 0
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if px[nx, ny][3] == 0:
                        adj_trans += 1
                if adj_trans > 0:
                    lum = (r + g + b) / 3.0
                    sat = max(r, g, b) - min(r, g, b)
                    if lum > 205 and sat < 28:
                        new_a = max(0, int((242 - lum) / 37.0 * 255))
                        if new_a < 28:
                            border_edits.append((x, y, (0, 0, 0, 0)))
                        else:
                            scale = max(0.35, min(1.0, (255 - lum) / 85.0))
                            border_edits.append((x, y, (int(r * scale), int(g * scale), int(b * scale), new_a)))
        for x, y, val in border_edits:
            px[x, y] = val

    # Tight crop to opaque bounding box + square pad to 256x256
    bbox = im.getbbox()
    if bbox is None:
        raise RuntimeError("Empty cutout!")
    cropped = im.crop(bbox)
    cw, ch = cropped.size
    side = max(cw, ch)
    pad = max(6, int(side * 0.05))
    canvas = Image.new("RGBA", (side + pad * 2, side + pad * 2), (0, 0, 0, 0))
    canvas.paste(cropped, (pad + (side - cw) // 2, pad + (side - ch) // 2))
    out = canvas.resize((256, 256), Image.Resampling.LANCZOS)

    # Crisp metallic sheen & slight sharpen (preserving alpha)
    rgb = out.convert("RGB")
    rgb = ImageEnhance.Contrast(rgb).enhance(1.10)
    rgb = rgb.filter(ImageFilter.UnsharpMask(radius=1.1, percent=115, threshold=2))
    out_px = out.load()
    rgb_px = rgb.load()
    shifted = 0
    for y in range(256):
        for x in range(256):
            a = out_px[x, y][3]
            if a == 0:
                continue
            r, g, b = rgb_px[x, y]
            # Verify zero pixels fall inside house_remap.gdshader blue cone (cos_tol >= 0.985)
            rf, gf, bf = r / 255.0, g / 255.0, b / 255.0
            ln = math.sqrt(rf * rf + gf * gf + bf * bf)
            if ln > 0.09:
                sim = (rf * BASE_BLUE[0] + gf * BASE_BLUE[1] + bf * BASE_BLUE[2]) / (ln * BASE_LEN)
                if sim > 0.982:
                    # Shift slightly toward crisp ice-cyan (boost G, calm B) so it never gets faction-recolored!
                    g = min(255, int(g * 1.18 + 18))
                    b = max(0, int(b * 0.92))
                    shifted += 1
            out_px[x, y] = (r, g, b, a)
    return out, shifted


def main():
    for src_path, items in GRIDS:
        im = Image.open(src_path).convert("RGB")
        W, H = im.size
        hw, hh = W // 2, H // 2
        for name, gx, gy in items:
            margin = 8
            box = (gx * hw + margin, gy * hh + margin, (gx + 1) * hw - margin, (gy + 1) * hh - margin)
            cut, shifted = flood_fill_cutout(im.crop(box))
            dest = OUT_DIR / name
            cut.save(dest, "PNG", optimize=True)
            print(f"OK {name:22s} size={dest.stat().st_size:7d}B  blue_cone_purified={shifted}")


if __name__ == "__main__":
    main()
