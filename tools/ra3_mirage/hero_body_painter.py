"""1024x1024 Full-Body UV Texture + Tangent-Space Normal + SPM (Spec/Gloss/Emissive)
Repainter for Iron Tide's RA3-rigged Hero Infantry.

Directly upgrades the low-res 128x128 native RA3 infantry UV atlases into crisp 1024x1024
PBR textures with complete lower-body redesigns (armored coat hems, tactical trousers,
cargo belts, riveted knee pads, laced combat boots, neon cyber tights, or tactical boardshorts)
while preserving exact UV island alignment and clean 12-house team color masks in Alpha.
"""
from pathlib import Path
import math
from PIL import Image, ImageDraw, ImageFilter

from hero_gear_builder import _load_armor_tile, height_to_normal


def _clamp(v: float, lo: int = 0, hi: int = 255) -> int:
    return lo if v < lo else (hi if v > hi else int(v))


def _mix_rgb(c0, c1, t: float):
    t = max(0.0, min(1.0, t))
    return (
        _clamp(c0[0] * (1.0 - t) + c1[0] * t),
        _clamp(c0[1] * (1.0 - t) + c1[1] * t),
        _clamp(c0[2] * (1.0 - t) + c1[2] * t),
    )


def _draw_rivet_row(ad, hd, sd, pts, r=4, fill=(142, 148, 156, 0), outline=(32, 34, 38, 0)):
    for x, y in pts:
        ad.ellipse([x - r, y - r, x + r, y + r], fill=fill, outline=outline)
        hd.ellipse([x - r, y - r, x + r, y + r], fill=232)
        sd.ellipse([x - r, y - r, x + r, y + r], fill=(225, 190, 0))


def rasterize_bone_region_mask(mesh: dict, target_bones: set, W: int = 1024, dilate_px: int = 2) -> Image.Image:
    """Rasterize exact 1024x1024 UV triangles belonging to `target_bones` (handling wrapped UV coords cleanly!)."""
    mask = Image.new("L", (W, W), 0)
    draw = ImageDraw.Draw(mask)
    uv = mesh["uv"]
    bs = mesh["bones"]
    ws = mesh["weights"]
    idx = mesh["indices"]
    for i in range(0, len(idx), 3):
        tri = (idx[i], idx[i + 1], idx[i + 2])
        # Dominant bone across triangle vertices
        hit = False
        for vi in tri:
            best_b, best_w = 0, -1.0
            for j in range(4):
                if ws[vi * 4 + j] > best_w:
                    best_w = ws[vi * 4 + j]
                    best_b = bs[vi * 4 + j]
            if best_b in target_bones:
                hit = True
                break
        if not hit:
            continue
        pts = [(uv[vi * 2] * W, uv[vi * 2 + 1] * W) for vi in tri]
        # Draw across integer tile shifts so wrapped UVs (e.g. v > 1.0) map cleanly into [0, W)
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        ox_lo, ox_hi = int(math.floor(min(xs) / W)), int(math.floor(max(xs) / W))
        oy_lo, oy_hi = int(math.floor(min(ys) / W)), int(math.floor(max(ys) / W))
        for ox in range(ox_lo, ox_hi + 1):
            for oy in range(oy_lo, oy_hi + 1):
                shifted = [(p[0] - ox * W, p[1] - oy * W) for p in pts]
                draw.polygon(shifted, fill=255)
    if dilate_px > 0:
        k = dilate_px * 2 + 1
        return mask.filter(ImageFilter.MaxFilter(k))
    return mask


# =============================================================================
# 1. SPARKCORE (燃芯 / TERROR) — 1024x1024 Full-Body Conscript UV Overhaul
#    Matches sparkcore-terror-hero-v1.png:
#      - Lower-right (576..1024, 600..1024): Heavy tactical belt + pleated blast-coat hem
#        with reinforced seams, scorched carbon-charred bottom border & copper rivets!
#      - Bottom-center (320..580, 615..1024): Heavy laced steel-toe combat boots, ankle straps,
#        treaded soles & olive-brown bloused trouser cuffs!
#      - Left (0..345, 390..1024): Woven blast-coat sleeves, copper-trimmed cuffs & armored gloves!
#      - Mid-right (585..755, 330..515): Stitched heavy leather ammo pouches with brass snaps!
#      - Upper-center (310..610, 280..615): Dark-iron balaclava/collar under-helmet liner (zero skin leak)!
# =============================================================================

def paint_sparkcore_body(src_png: Path, out_dir: Path):
    W = 1024
    raw = Image.open(src_png).convert("RGBA")
    rgb = raw.convert("RGB").resize((W, W), Image.Resampling.BICUBIC)
    rgb = rgb.filter(ImageFilter.UnsharpMask(radius=2.0, percent=140, threshold=2))
    alpha = raw.getchannel("A").resize((W, W), Image.Resampling.BICUBIC)

    heavy_tile = _load_armor_tile("heavy", W)
    rp, ap, tp = rgb.load(), alpha.load(), heavy_tile.load()

    alb = Image.new("RGBA", (W, W), (40, 42, 46, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (90, 80, 0))  # R=spec, G=gloss, B=emissive
    out_p, hp, sp = alb.load(), hgt.load(), spm.load()

    # Pass 1: Upscale & enrich base fabric/metal texture while preserving original cloth shading & team mask
    for y in range(W):
        for x in range(W):
            r, g, b = rp[x, y]
            a = ap[x, y]
            tr, tg, tb = tp[x, y]
            t_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            weave = math.sin(x * 0.55 + y * 0.18) * 5.0 + math.cos(x * 0.22 - y * 0.62) * 4.0
            lum = 0.299 * r + 0.587 * g + 0.114 * b

            if a > 96:
                # Heavy flame-retardant blast coat (team-colored via alpha!)
                v = _clamp(lum * 0.88 + 18 + weave + (t_lum - 0.5) * 26, 36, 238)
                out_p[x, y] = (v, _clamp(v * 0.96), _clamp(v * 0.93), min(255, int(a * 0.96)))
                hp[x, y] = _clamp(124 + weave * 2.4 + (lum - 120) * 0.28 + (t_lum - 0.5) * 32)
                sp[x, y] = (46, 54, 0)
            else:
                # Non-team areas: dark iron, leather, gloves
                nr = _clamp(r * 0.78 + t_lum * 34 + weave * 0.6)
                ng = _clamp(g * 0.78 + t_lum * 32 + weave * 0.6)
                nb = _clamp(b * 0.80 + t_lum * 32 + weave * 0.6)
                out_p[x, y] = (nr, ng, nb, 0)
                hp[x, y] = _clamp(118 + (t_lum - 0.5) * 54 + weave)
                sp[x, y] = (145, 115, 0)

    ad = ImageDraw.Draw(alb)
    hd = ImageDraw.Draw(hgt)
    sd = ImageDraw.Draw(spm)

    # Pass 2: LOWER BODY — MECHA-STYLE SEGMENTED ARMOR TASSETS / SKIRT PLATES (x: 568..1024, y: 598..1024)
    # Distinct hard-surface mecha silhouette: beveled titanium-grey & team-painted armor plates,
    # recessed panel seams, glowing molten-orange circuit channels & industrial hazard-stripe lower rim!
    for y in range(598, 1024):
        for x in range(568, 1024):
            tr, tg, tb = tp[x, y]
            t_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 658:
                # Hard-surface mecha exo-waist belt (gunmetal titanium plates + orange core strips)
                seg = ((x - 568) % 76)
                seam = 0.55 if (seg < 5 or y < 606 or y > 650) else 1.0
                out_p[x, y] = (_clamp((52 + t_lum * 42) * seam), _clamp((56 + t_lum * 44) * seam), _clamp((64 + t_lum * 48) * seam), 0)
                hp[x, y] = 204 if seam > 0.8 else 64
                sp[x, y] = (228, 192, 0)
            else:
                fy = (y - 658) / 366.0
                # 5 discrete articulated mecha armor tasset panels across width
                panel_w = 91
                lx = (x - 568) % panel_w
                in_gap = (lx < 7 or lx > panel_w - 7)
                in_horiz_seam = (abs(fy - 0.42) < 0.028 or abs(fy - 0.78) < 0.025)
                if fy > 0.90:
                    # Industrial black/amber 45° mecha hazard stripe hem!
                    stripe = ((x + y) // 16) % 2 == 0
                    if stripe:
                        out_p[x, y] = (232, 168, 26, 0); sp[x, y] = (145, 165, 28)
                    else:
                        out_p[x, y] = (24, 26, 30, 0); sp[x, y] = (120, 110, 0)
                    hp[x, y] = 178
                elif in_gap:
                    # Deep recessed mechanical joint channel with subtle molten-orange energy conduit!
                    if 0.12 < fy < 0.84 and (lx in (2, 3, panel_w - 3, panel_w - 2)):
                        out_p[x, y] = (255, 116, 22, 0)
                        hp[x, y] = 88
                        sp[x, y] = (160, 235, 225)
                    else:
                        out_p[x, y] = (20, 22, 26, 0)
                        hp[x, y] = 48
                        sp[x, y] = (160, 140, 0)
                elif in_horiz_seam:
                    out_p[x, y] = (28, 30, 36, 0)
                    hp[x, y] = 56
                    sp[x, y] = (190, 160, 0)
                else:
                    # Beveled mecha armor plate: outer titanium frame + inner team-colored ceramic armor core!
                    bevel_rim = (lx < 16 or lx > panel_w - 16 or fy < 0.06 or fy > 0.84)
                    if bevel_rim:
                        out_p[x, y] = (_clamp(68 + t_lum * 56), _clamp(74 + t_lum * 58), _clamp(84 + t_lum * 64), 0)
                        hp[x, y] = 216
                        sp[x, y] = (236, 202, 0)
                    else:
                        v = _clamp(96 + t_lum * 76, 48, 224)
                        out_p[x, y] = (v, _clamp(v * 0.96), _clamp(v * 0.94), 215)
                        hp[x, y] = _clamp(158 + t_lum * 42)
                        sp[x, y] = (212, 185, 0)

    # Glowing mecha core buckle + hex bolts on every tasset armor plate
    ad.rectangle([762, 604, 830, 652], fill=(56, 62, 70, 0), outline=(146, 156, 168, 0), width=4)
    ad.rectangle([778, 618, 814, 638], fill=(255, 128, 24, 0))
    sd.rectangle([778, 618, 814, 638], fill=(160, 240, 245))
    hd.rectangle([762, 604, 830, 652], fill=232, outline=72, width=4)
    _draw_rivet_row(ad, hd, sd, [(568 + k * 91 + 45, ry) for k in range(5) for ry in (708, 898)], r=5,
                    fill=(172, 182, 194, 0), outline=(28, 30, 36, 0))

    # Pass 3: LOWER BODY — MECHA EXO-GREAVES & TITANIUM THRUSTER BOOTS (x: 318..576, y: 616..1024)
    for y in range(616, 1024):
        for x in range(318, 576):
            tr, tg, tb = tp[x, y]
            t_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 688:
                # Articulated knee-joint dark-titanium exo-shell
                out_p[x, y] = (_clamp(48 + t_lum * 44), _clamp(52 + t_lum * 46), _clamp(60 + t_lum * 50), 0)
                hp[x, y] = 192
                sp[x, y] = (224, 190, 0)
            elif y < 952:
                # Sleek gunmetal armored mecha shin greave with bright titanium bevels
                dist_c = abs(x - 446) / 128.0
                cyl_shade = max(0.45, 1.0 - dist_c * dist_c * 0.45)
                v = _clamp((54 + 56 * t_lum) * cyl_shade + 14)
                out_p[x, y] = (v, _clamp(v * 1.02), _clamp(v * 1.08), 0)
                hp[x, y] = _clamp(142 + t_lum * 52)
                sp[x, y] = (232, 198, 0)
            else:
                lug = 1.0 if ((x // 18) % 2 == 0) else 0.58
                v = _clamp(36 + 38 * lug + t_lum * 18)
                out_p[x, y] = (v, _clamp(v + 2), _clamp(v + 6), 0)
                hp[x, y] = 204 if lug > 0.8 else 72
                sp[x, y] = (175, 150, 0)
    # Glowing molten-orange mecha shin & ankle power stripes (instantly reads as high-tech mecha!)
    ad.rectangle([326, 706, 568, 722], fill=(255, 122, 24, 0))
    sd.rectangle([326, 706, 568, 722], fill=(160, 240, 240))
    ad.rectangle([332, 858, 562, 872], fill=(255, 122, 24, 0))
    sd.rectangle([332, 858, 562, 872], fill=(160, 240, 240))
    ad.line([(446, 722), (446, 858)], fill=(24, 26, 30, 0), width=6)
    hd.line([(446, 722), (446, 858)], fill=52, width=6)
    _draw_rivet_row(ad, hd, sd, [(406, ly) for ly in range(742, 848, 32)] + [(486, ly) for ly in range(742, 848, 32)], r=4, fill=(176, 186, 198, 0))

    # Pass 4: SLEEVE CUFFS & ARMORED BLAST GLOVES (x: 0..344, y: 660..1024)
    for y in range(660, 768):
        for x in range(0, 344):
            tr, tg, tb = tp[x, y]
            t_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            # Copper-trimmed iron blast wrist cuff
            if y < 684 or y > 744:
                out_p[x, y] = (_clamp(148 + t_lum * 64), _clamp(78 + t_lum * 42), _clamp(34 + t_lum * 22), 0)
                hp[x, y] = 198
                sp[x, y] = (225, 180, 0)
            else:
                out_p[x, y] = (_clamp(46 + t_lum * 42), _clamp(48 + t_lum * 44), _clamp(54 + t_lum * 46), 0)
                hp[x, y] = 158
                sp[x, y] = (195, 155, 0)
    for y in range(768, 1024):
        for x in range(0, 344):
            tr, tg, tb = tp[x, y]
            t_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            # Heavy reinforced charcoal-brown blast gloves with armored knuckle pad
            knuckle = 1.35 if (810 <= y <= 848) else 1.0
            out_p[x, y] = (_clamp((52 + t_lum * 38) * knuckle), _clamp((48 + t_lum * 34) * knuckle), _clamp((44 + t_lum * 32) * knuckle), 0)
            hp[x, y] = 205 if knuckle > 1.0 else _clamp(118 + t_lum * 40)
            sp[x, y] = (175 if knuckle > 1.0 else 110, 145 if knuckle > 1.0 else 95, 0)

    # Pass 5: TACTICAL LEATHER AMMO POUCHES (x: 586..756, y: 328..516)
    for y in range(328, 516):
        for x in range(586, 756):
            tr, tg, tb = tp[x, y]
            t_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            edge = min(x - 586, 755 - x, y - 328, 515 - y)
            sh = 0.72 if edge < 10 else 1.0
            out_p[x, y] = (_clamp((104 + t_lum * 46) * sh), _clamp((70 + t_lum * 34) * sh), _clamp((44 + t_lum * 22) * sh), 0)
            hp[x, y] = 172 if edge >= 10 else 86
            sp[x, y] = (115, 120, 0)
    ad.polygon([(594, 336), (748, 336), (748, 412), (671, 444), (594, 412)], outline=(42, 26, 16, 0), width=4)
    hd.polygon([(594, 336), (748, 336), (748, 412), (671, 444), (594, 412)], outline=228, width=4)
    _draw_rivet_row(ad, hd, sd, [(671, 424)], r=9, fill=(192, 138, 66, 0), outline=(48, 28, 14, 0))

    # Pass 6: SCULPTED ON-BODY DARK-IRON RIVETED CHESTPLATE & SHOULDERS (upper-right 730..1024, 0..598)
    # Replaces bulky external armor blocks with sleek 1024px painted + normal-mapped EOD steel cuirass!
    for y in range(0, 598):
        for x in range(730, 1024):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            # Dark iron riveted cuirass + crimson collar seam
            if y < 95:
                out_p[x, y] = (_clamp(132 + gl * 54), _clamp(32 + gl * 22), _clamp(28 + gl * 18), 185)
                hp[x, y] = _clamp(140 + gl * 36)
                sp[x, y] = (75, 82, 0)
            else:
                edge = min(x - 730, 1023 - x, y - 95, 597 - y)
                hi = 1.25 if edge < 14 else 1.0
                out_p[x, y] = (_clamp((38 + gl * 44) * hi), _clamp((42 + gl * 46) * hi), _clamp((48 + gl * 50) * hi), 0)
                hp[x, y] = 202 if edge < 14 else _clamp(126 + gl * 48)
                sp[x, y] = (218, 178, 0)
    # Copper breastplate piping & rivets
    ad.line([(746, 118), (1008, 118)], fill=(172, 92, 40, 0), width=8)
    hd.line([(746, 118), (1008, 118)], fill=216, width=8)
    ad.line([(746, 368), (1008, 368)], fill=(26, 28, 34, 0), width=6)
    hd.line([(746, 368), (1008, 368)], fill=62, width=6)
    _draw_rivet_row(ad, hd, sd, [(rx, ry) for rx in range(768, 1000, 56) for ry in (152, 340, 540)], r=6)

    # Pass 7: HEAD ISLAND — Sleek Welded Red-Star Blast Helmet + Recessed Molten-Orange Goggles + Respirator (316..608, 286..610)
    for y in range(286, 610):
        for x in range(316, 608):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 444:
                # Welded dark-iron helmet dome
                out_p[x, y] = (_clamp(36 + gl * 46), _clamp(40 + gl * 48), _clamp(46 + gl * 52), 0)
                hp[x, y] = _clamp(124 + gl * 48)
                sp[x, y] = (224, 188, 0)
            elif y < 516 and 432 <= x <= 596:
                # Glowing molten-orange panoramic blast visor directly on face UV!
                fx = (x - 514) / 82.0
                fy = (y - 480) / 36.0
                hot = max(0.0, 1.0 - (fx * fx * 0.6 + fy * fy * 0.9))
                out_p[x, y] = (_clamp(225 + 30 * hot), _clamp(72 + 148 * hot), _clamp(12 + 48 * hot * hot), 0)
                hp[x, y] = _clamp(155 + 45 * hot)
                sp[x, y] = (175, 245, _clamp(185 + 70 * hot))
            else:
                # Dark-iron respirator mask & balaclava
                out_p[x, y] = (_clamp(30 + gl * 32), _clamp(32 + gl * 34), _clamp(36 + gl * 38), 0)
                hp[x, y] = _clamp(118 + gl * 44)
                sp[x, y] = (165, 132, 0)
    # Crisp Soviet Red Star on helmet brow + goggle metal rim + respirator grille lines
    star_pts = []
    for k in range(10):
        ang = -math.pi * 0.5 + k * math.pi / 5.0
        rad = 26 if k % 2 == 0 else 11
        star_pts.append((542 + math.cos(ang) * rad, 378 + math.sin(ang) * rad))
    ad.polygon(star_pts, fill=(214, 34, 28, 0), outline=(235, 178, 112, 0))
    hd.polygon(star_pts, fill=232)
    sd.polygon(star_pts, fill=(175, 185, 55))
    ad.rectangle([428, 444, 598, 518], outline=(38, 42, 48, 0), width=7)
    hd.rectangle([428, 444, 598, 518], outline=228, width=7)
    for gx in range(476, 566, 16):
        ad.line([(gx, 534), (gx, 588)], fill=(18, 20, 24, 0), width=4)
        hd.line([(gx, 534), (gx, 588)], fill=62, width=4)

    alb.save(out_dir / "sparkcore_diffuse.png")
    height_to_normal(hgt, strength=2.6).save(out_dir / "sparkcore_nrm.png")
    spm.save(out_dir / "sparkcore_spm.png")


# =============================================================================
# 2. SENTINEL (守望者 / E1) — 1024x1024 Peacekeeper Full-Body Polar-Night UV Overhaul
#    UV layout (from peacekeeper_uv_zones.png x2):
#      - Shield front (0..268, 684..1024) + shield window (0..244, 536..684)
#      - Helmet shell (268..604, 704..1024) + helmet crown (576..804, 0..170)
#      - Face (0..260, 250..536)
#      - Lower body legs/kneepads/boots (254..654, 384..706) + boot toe/sole (194..444, 166..316)
#      - Heavy armored torso/arms/thighs (520..1024, 0..1024)
# =============================================================================

def paint_sentinel_body(src_png: Path, out_dir: Path, mesh: dict = None):
    """1024x1024 Full-Body 'Polar-Night Exo-Sentinel' Overhaul (ZERO Peacekeeper riot-cop look!):
    - Exposed scarred veteran face matching e1.png (police visor mesh stripped!) + dark-navy/titanium battle helmet
    - Matte carbon-black tactical undersuit + angled pearl-titanium/team-colored exo-plates + glowing ice-cyan chest core
    - Gold/ice-cyan chevron trim on dark tactical shoulders & arms + heavy titanium exo-kneepads & boots!"""
    W = 1024
    raw = Image.open(src_png).convert("RGBA")
    rgb = raw.convert("RGB").resize((W, W), Image.Resampling.BICUBIC).filter(ImageFilter.UnsharpMask(radius=1.8, percent=135, threshold=2))
    alpha = raw.getchannel("A").resize((W, W), Image.Resampling.BICUBIC)
    comp_tile = _load_armor_tile("composite", W)
    rp, ap, tp = rgb.load(), alpha.load(), comp_tile.load()

    head_mask = rasterize_bone_region_mask(mesh, {7}, W, dilate_px=4) if mesh else None
    shoulder_mask = rasterize_bone_region_mask(mesh, {8, 12}, W, dilate_px=3) if mesh else None
    arm_mask = rasterize_bone_region_mask(mesh, {9, 10, 11, 13, 14, 15}, W, dilate_px=2) if mesh else None
    torso_mask = rasterize_bone_region_mask(mesh, {4, 5, 6}, W, dilate_px=2) if mesh else None
    leg_mask = rasterize_bone_region_mask(mesh, {16, 17, 19, 20}, W, dilate_px=2) if mesh else None
    foot_mask = rasterize_bone_region_mask(mesh, {18, 21}, W, dilate_px=3) if mesh else None
    hmp = head_mask.load() if head_mask else None
    shmp = shoulder_mask.load() if shoulder_mask else None
    amp = arm_mask.load() if arm_mask else None
    tmp = torso_mask.load() if torso_mask else None
    lmp = leg_mask.load() if leg_mask else None
    fmp = foot_mask.load() if foot_mask else None

    alb = Image.new("RGBA", (W, W), (28, 34, 46, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (140, 130, 0))
    op, hp, sp = alb.load(), hgt.load(), spm.load()

    for y in range(W):
        for x in range(W):
            r, g, b = rp[x, y]
            a = ap[x, y]
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            weave = math.sin(x * 0.65) * 3.5 + math.cos(y * 0.65) * 3.5

            is_face = (x < 262 and 248 <= y <= 538)
            is_head = (hmp is not None and hmp[x, y] > 128)
            is_shoulder = (shmp is not None and shmp[x, y] > 128)
            is_arm = (amp is not None and amp[x, y] > 128)
            is_torso = (tmp is not None and tmp[x, y] > 128)
            is_foot = (fmp is not None and fmp[x, y] > 128) or (194 <= x <= 444 and 166 <= y <= 316)
            is_leg = (lmp is not None and lmp[x, y] > 128 and not is_foot)

            if is_face:
                # Exposed weathered veteran face matching e1.png (warm sun-tanned skin + chin stubble + crisp jaw!)
                stubble = 0.84 if y > 442 else 1.0
                op[x, y] = (_clamp((r * 1.12 + 16) * stubble), _clamp((g * 1.02 + 8) * stubble), _clamp((b * 0.92 + 2) * stubble), 0)
                hp[x, y] = _clamp(126 + (lum - 120) * 0.24)
                sp[x, y] = (54, 72, 0)
            elif is_head:
                # Weathered polar-navy tactical combat helmet with brushed pearl-titanium crown ridge & scuffs!
                ridge = (420 <= x <= 488 and y >= 710)
                rim = (y >= 956)
                if ridge:
                    op[x, y] = (_clamp(158 + gl * 58), _clamp(172 + gl * 56), _clamp(192 + gl * 52), 0)
                    hp[x, y] = 216; sp[x, y] = (232, 198, 0)
                elif rim:
                    op[x, y] = (_clamp(172 + gl * 46), _clamp(138 + gl * 38), _clamp(68 + gl * 22), 0)
                    hp[x, y] = 204; sp[x, y] = (228, 195, 0)
                else:
                    v = _clamp(112 + gl * 54 + (lum - 128) * 0.20, 42, 196)
                    op[x, y] = (_clamp(v * 0.72), _clamp(v * 0.86), _clamp(v * 1.08), 192)
                    hp[x, y] = _clamp(126 + (gl - 0.5) * 60)
                    sp[x, y] = (196, 174, 0)
            elif is_shoulder:
                # Matte carbon-black exo-shoulder core with sharp gold & titanium angled trim (NO silver riot dome!)
                diag = ((x - 680) * 0.6 + (y - 80))
                if abs(diag) < 16:
                    op[x, y] = (_clamp(195 + gl * 48), _clamp(158 + gl * 42), _clamp(72 + gl * 26), 0)
                    hp[x, y] = 220; sp[x, y] = (236, 204, 0)
                elif diag < -16:
                    v = _clamp(132 + gl * 48, 48, 204)
                    op[x, y] = (v, _clamp(v * 0.99), _clamp(v + 8), 210)
                    hp[x, y] = _clamp(145 + gl * 48); sp[x, y] = (198, 176, 0)
                else:
                    op[x, y] = (_clamp(32 + gl * 34 + weave), _clamp(38 + gl * 38 + weave), _clamp(48 + gl * 44 + weave), 0)
                    hp[x, y] = _clamp(124 + gl * 44); sp[x, y] = (182, 162, 0)
            elif is_torso:
                # Matte carbon-black tactical chest rig + angular pearl-titanium/team armor plates (totally replaces riot tunic!)
                plate_zone = (640 <= x <= 985 and 430 <= y <= 765)
                if plate_zone:
                    # Modular split carbon/titanium chest cuirass with diagonal bevel seams
                    seam = (abs(y - 590) < 10) or (abs(x - 815) < 8)
                    if seam:
                        op[x, y] = (22, 26, 34, 0); hp[x, y] = 54; sp[x, y] = (110, 100, 0)
                    elif y < 590:
                        # Upper armored collar/chest: rich team-tinted tactical composite
                        v = _clamp(118 + gl * 56, 46, 202)
                        op[x, y] = (v, _clamp(v * 0.98), _clamp(v + 8), 215)
                        hp[x, y] = _clamp(156 + gl * 44); sp[x, y] = (188, 168, 0)
                    else:
                        # Lower abdominal carbon exo-plates with matte charcoal gunmetal
                        op[x, y] = (_clamp(32 + gl * 36 + weave), _clamp(38 + gl * 40 + weave), _clamp(50 + gl * 46 + weave), 0)
                        hp[x, y] = _clamp(132 + gl * 48); sp[x, y] = (165, 148, 0)
                else:
                    # Tactical dark slate carbon undersuit & webbing
                    op[x, y] = (_clamp(30 + gl * 30 + weave), _clamp(36 + gl * 34 + weave), _clamp(48 + gl * 40 + weave), 0)
                    hp[x, y] = _clamp(118 + weave * 2.5 + gl * 36); sp[x, y] = (118, 110, 0)
            elif is_arm:
                # Dark carbon armored sleeves + brushed titanium forearm vambraces + subtle ice-cyan conduit!
                if 240 <= y <= 390 and 450 <= x <= 680:
                    op[x, y] = (_clamp(116 + gl * 58), _clamp(130 + gl * 62), _clamp(152 + gl * 66), 0)
                    hp[x, y] = _clamp(168 + gl * 46); sp[x, y] = (224, 192, 0)
                else:
                    op[x, y] = (_clamp(34 + gl * 34 + weave), _clamp(40 + gl * 38 + weave), _clamp(52 + gl * 44 + weave), 0)
                    hp[x, y] = _clamp(124 + gl * 44); sp[x, y] = (158, 144, 0)
            elif is_foot:
                # Heavy armored carbon-steel exo-boots with titanium toe cap & ice-cyan heel strip
                op[x, y] = (_clamp(34 + gl * 40), _clamp(40 + gl * 44), _clamp(52 + gl * 50), 0)
                hp[x, y] = _clamp(130 + gl * 52); sp[x, y] = (195, 170, 0)
            elif is_leg:
                # Matte carbon tactical combat trousers + bold pearl-titanium armored exo-kneepads!
                if 445 <= y <= 575 and 350 <= x <= 575:
                    edge = min(x - 350, 575 - x, y - 445, 575 - y)
                    if edge < 12:
                        op[x, y] = (_clamp(188 + gl * 42), _clamp(150 + gl * 36), _clamp(66 + gl * 22), 0)
                        hp[x, y] = 224; sp[x, y] = (234, 202, 0)
                    else:
                        op[x, y] = (_clamp(126 + gl * 56), _clamp(142 + gl * 58), _clamp(166 + gl * 62), 0)
                        hp[x, y] = 204; sp[x, y] = (228, 194, 0)
                else:
                    fold = 0.5 + 0.5 * math.sin((x - 254) * 0.05)
                    op[x, y] = (_clamp(28 + 24 * fold + gl * 24 + weave), _clamp(34 + 26 * fold + gl * 26 + weave), _clamp(46 + 30 * fold + gl * 30 + weave), 0)
                    hp[x, y] = _clamp(112 + 34 * fold + weave * 2.2); sp[x, y] = (96, 98, 0)
            else:
                op[x, y] = (_clamp(32 + gl * 32), _clamp(38 + gl * 36), _clamp(48 + gl * 42), 0)
                hp[x, y] = _clamp(122 + gl * 42); sp[x, y] = (155, 140, 0)

    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)

    # Battle scar across Sentinel's right cheek + dark leather helmet chinstrap (matching e1.png!)
    ad.line([(132, 386), (178, 434)], fill=(156, 62, 52, 0), width=6)
    hd.line([(132, 386), (178, 434)], fill=82, width=5)
    ad.line([(86, 444), (172, 514)], fill=(32, 34, 40, 0), width=12)
    hd.line([(86, 444), (172, 514)], fill=194, width=12)

    # Tactical waist utility belt & gold clasp + glowing ice-cyan leg hydraulic seams
    ad.rectangle([640, 725, 1005, 768], fill=(30, 34, 42, 0), outline=(188, 152, 68, 0), width=4)
    hd.rectangle([640, 725, 1005, 768], fill=208, outline=235, width=4)
    ad.line([(338, 390), (338, 700)], fill=(72, 232, 255, 0), width=6)
    sd.line([(338, 390), (338, 700)], fill=(170, 245, 225), width=6)
    _draw_rivet_row(ad, hd, sd, [(368, 462), (556, 462), (368, 558), (556, 558)], r=6, fill=(214, 178, 92, 0))
    ad.line([(200, 286), (440, 286)], fill=(78, 232, 255, 0), width=5)
    sd.line([(200, 286), (440, 286)], fill=(165, 240, 210), width=5)

    alb.save(out_dir / "sentinel_diffuse.png")
    height_to_normal(hgt, strength=2.8).save(out_dir / "sentinel_nrm.png")
    spm.save(out_dir / "sentinel_spm.png")


# =============================================================================
# 3. EMBER (炉火 / E2) — 1024x1024 Flak Trooper (1874 verts!) Full-Body Furnace Guard UV Overhaul
#    UV layout (from flak_uv_zones.png x2):
#      - Head & fur tanker cap (0..260, 275..645)
#      - Giant twin pauldrons (0..480, 645..1024) -> forged weathered copper-iron riveted armor!
#      - Lower body heavy trousers & steel-toe boots (255..655, 395..720) & boot island (460..625, 710..990)
#      - Heavy red-coat torso & waist belt (600..1024, 0..1024)
#      - Heavy weapon (0..720, 0..220)
# =============================================================================

def paint_ember_body(src_png: Path, out_dir: Path):
    """1024x1024 Conscript-rig Furnace Guard (炉火 / E2) full-body overhaul matching e2.png:
    Keeps native 327-vert 3D AK47 repainted into forged copper-iron furnace rifle,
    ribbed brown fur Soviet tanker cap + whiskered veteran face, crimson blast greatcoat,
    studded copper-iron waist belt & heavy laced foundry boots!"""
    W = 1024
    raw = Image.open(src_png).convert("RGBA")
    rgb = raw.convert("RGB").resize((W, W), Image.Resampling.BICUBIC).filter(ImageFilter.UnsharpMask(radius=1.8, percent=135, threshold=2))
    alpha = raw.getchannel("A").resize((W, W), Image.Resampling.BICUBIC)
    heavy_tile = _load_armor_tile("heavy", W)
    rp, ap, tp = rgb.load(), alpha.load(), heavy_tile.load()

    alb = Image.new("RGBA", (W, W), (54, 42, 36, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (140, 110, 0))
    op, hp, sp = alb.load(), hgt.load(), spm.load()

    for y in range(W):
        for x in range(W):
            r, g, b = rp[x, y]
            a = ap[x, y]
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if a > 96:
                v = _clamp(lum * 0.90 + 22 + (gl - 0.5) * 32, 42, 238)
                op[x, y] = (v, _clamp(v * 0.94), _clamp(v * 0.88), min(255, int(a * 0.94)))
                hp[x, y] = _clamp(124 + (gl - 0.5) * 40)
                sp[x, y] = (52, 58, 0)
            elif x < 740 and y < 290:
                # Native 3D AK47 -> Forged dark-iron & burnished walnut/copper furnace assault rifle!
                if r > b + 28:
                    op[x, y] = (_clamp(128 + gl * 72), _clamp(66 + gl * 42), _clamp(30 + gl * 22), 0)
                    sp[x, y] = (175, 145, 0)
                else:
                    op[x, y] = (_clamp(38 + gl * 46), _clamp(40 + gl * 46), _clamp(44 + gl * 48), 0)
                    sp[x, y] = (225, 175, 0)
                hp[x, y] = _clamp(122 + gl * 52)
            elif 316 <= x <= 608 and 286 <= y <= 610:
                # Conscript head island: top = ribbed dark-brown Soviet tanker helmet, lower = whiskered veteran face!
                if y < 448:
                    rib = 0.65 + 0.35 * math.sin((x - 316) * 0.12)
                    op[x, y] = (_clamp((64 + gl * 36) * rib), _clamp((46 + gl * 26) * rib), _clamp((34 + gl * 20) * rib), 0)
                    hp[x, y] = _clamp(108 + 78 * rib)
                    sp[x, y] = (88, 82, 0)
                else:
                    # Rugged weathered face with thick grey-brown mustache & soot matching e2.png
                    stache = 0.48 if (515 <= y <= 558 and 445 <= x <= 575) else 1.0
                    op[x, y] = (_clamp((r * 1.12 + 12) * stache), _clamp((g * 1.00 + 4) * stache), _clamp((b * 0.90) * stache), 0)
                    hp[x, y] = _clamp(126 + (lum - 120) * 0.18)
                    sp[x, y] = (52, 64, 0)
            else:
                op[x, y] = (_clamp(r * 0.85 + gl * 36 + 10), _clamp(g * 0.78 + gl * 28 + 4), _clamp(b * 0.70 + gl * 20), 0)
                hp[x, y] = _clamp(120 + (gl - 0.5) * 52)
                sp[x, y] = (170, 140, 0)

    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)
    # LOWER BODY — STEAMPUNK FORGE-LEATHER CAPE / APRON COAT WITH BRASS GEARS & GLOWING EMBER HEM (x: 568..1024, y: 598..1024)
    # Strongly differentiated from Sparkcore's hard mecha tassets: distressed warm saddle-leather pleats,
    # cross-laced leather seams, riveted antique-brass border trim, embossed brass cogs & glowing coal-ember hem!
    for y in range(598, 1024):
        for x in range(568, 1024):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 668:
                # Distressed antique brown leather double-strap steampunk belt with brass studs
                strap_gap = 0.62 if (628 <= y <= 638) else 1.0
                op[x, y] = (_clamp((96 + gl * 44) * strap_gap), _clamp((56 + gl * 28) * strap_gap), _clamp((28 + gl * 18) * strap_gap), 0)
                hp[x, y] = 198 if strap_gap > 0.8 else 72
                sp[x, y] = (148, 142, 0)
            else:
                fy = (y - 668) / 356.0
                fold = 0.5 + 0.5 * math.sin((x - 568) * 0.045 + fy * 0.6)
                leather_grain = math.sin(x * 0.42 + y * 0.37) * 5.0 + math.cos(x * 0.28 - y * 0.54) * 4.0
                if fy > 0.87:
                    # Forged antique-brass scalloped border trim with subtle glowing furnace coal underglow!
                    ember_pulse = 0.5 + 0.5 * math.sin((x - 568) * 0.08)
                    if fy > 0.94:
                        op[x, y] = (_clamp(235 + 20 * ember_pulse), _clamp(78 + 75 * ember_pulse), _clamp(14 + 22 * ember_pulse), 0)
                        hp[x, y] = 152
                        sp[x, y] = (140, 210, _clamp(120 + 95 * ember_pulse))
                    else:
                        op[x, y] = (_clamp(142 + gl * 72), _clamp(88 + gl * 48), _clamp(36 + gl * 24), 0)
                        hp[x, y] = 216
                        sp[x, y] = (232, 185, 0)
                else:
                    # Rich weathered reddish-brown blacksmith leather apron coat (keeps warm steampunk patina + team tint)
                    ember_glow = max(0.0, (fy - 0.62) / 0.25)
                    r_base = 108 + 56 * fold + gl * 46 + leather_grain + ember_glow * 55
                    g_base = 52 + 28 * fold + gl * 24 + leather_grain * 0.5 + ember_glow * 14
                    b_base = 30 + 16 * fold + gl * 14
                    op[x, y] = (_clamp(r_base), _clamp(g_base), _clamp(b_base), _clamp(150 * (1.0 - ember_glow * 0.55)))
                    hp[x, y] = _clamp(112 + 54 * fold + leather_grain * 2.5)
                    sp[x, y] = (88, 96, _clamp(ember_glow * 58))
    # Large embossed antique-brass steampunk cogwheels & cross-laced leather seams on cloak lower panels!
    for gx, gy in ((648, 868), (796, 868), (944, 868)):
        # Cog teeth
        for k in range(10):
            ang = k * (math.tau / 10.0)
            p0 = (gx + math.cos(ang) * 26, gy + math.sin(ang) * 26)
            p1 = (gx + math.cos(ang) * 38, gy + math.sin(ang) * 38)
            ad.line([p0, p1], fill=(178, 118, 52, 0), width=7)
            hd.line([p0, p1], fill=232, width=7)
            sd.line([p0, p1], fill=(235, 195, 0), width=7)
        ad.ellipse([gx - 28, gy - 28, gx + 28, gy + 28], fill=(156, 98, 42, 0), outline=(48, 28, 14, 0), width=4)
        ad.ellipse([gx - 12, gy - 12, gx + 12, gy + 12], fill=(255, 112, 20, 0), outline=(54, 30, 14, 0), width=3)
        hd.ellipse([gx - 28, gy - 28, gx + 28, gy + 28], fill=226, outline=64, width=4)
        sd.ellipse([gx - 10, gy - 10, gx + 10, gy + 10], fill=(150, 230, 215))
    # Cross-stitched leather apron seams & ornate brass belt buckle
    for sx in (722, 870):
        for sy in range(676, 946, 26):
            ad.line([(sx - 10, sy), (sx + 10, sy + 14)], fill=(182, 128, 66, 0), width=4)
            ad.line([(sx + 10, sy), (sx - 10, sy + 14)], fill=(182, 128, 66, 0), width=4)
            hd.line([(sx - 10, sy), (sx + 10, sy + 14)], fill=216, width=4)
    ad.ellipse([762, 602, 830, 666], fill=(188, 128, 54, 0), outline=(46, 26, 12, 0), width=5)
    ad.ellipse([782, 622, 810, 646], fill=(255, 118, 24, 0))
    sd.ellipse([782, 622, 810, 646], fill=(160, 235, 225))
    _draw_rivet_row(ad, hd, sd, [(rx, 634) for rx in range(596, 1012, 46) if abs(rx - 796) > 36], r=6, fill=(208, 146, 72, 0))
    # LOWER BODY — Heavy Laced Foundry Boots & Forge Trousers (x: 318..576, y: 616..1024)
    for y in range(616, 1024):
        for x in range(318, 576):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 692:
                op[x, y] = (_clamp(58 + gl * 28), _clamp(54 + gl * 26), _clamp(48 + gl * 22), 0)
                hp[x, y] = _clamp(116 + gl * 34)
                sp[x, y] = (50, 55, 0)
            elif y < 952:
                op[x, y] = (_clamp(38 + gl * 40), _clamp(34 + gl * 34), _clamp(30 + gl * 30), 0)
                hp[x, y] = _clamp(124 + gl * 44)
                sp[x, y] = (176, 152, 0)
            else:
                lug = 1.0 if ((x // 18) % 2 == 0) else 0.58
                op[x, y] = (_clamp(34 + 34 * lug), _clamp(32 + 30 * lug), _clamp(30 + 28 * lug), 0)
                hp[x, y] = 198 if lug > 0.8 else 72
                sp[x, y] = (86, 76, 0)
    for ly in range(734, 868, 24):
        ad.line([(416, ly), (476, ly + 14)], fill=(156, 104, 58, 0), width=4)
        ad.line([(476, ly), (416, ly + 14)], fill=(156, 104, 58, 0), width=4)
        hd.line([(416, ly), (476, ly + 14)], fill=212, width=4)
    # Armored copper wrist cuffs & foundry gloves (0..344, 660..1024)
    for y in range(660, 768):
        for x in range(0, 344):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            op[x, y] = (_clamp(132 + gl * 68), _clamp(70 + gl * 40), _clamp(34 + gl * 24), 0)
            hp[x, y] = 196
            sp[x, y] = (224, 175, 0)

    # ON-BODY FORGED COPPER-IRON CHESTPLATE & RIVETED SHOULDERS (upper-right 730..1024, 0..598)
    # Replaces bulky external shoulder blocks with sleek, form-fitting 1024px copper-iron armor matching e2.png!
    for y in range(0, 598):
        for x in range(730, 1024):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 88:
                # Warm olive-grey knitted collar scarf matching e2.png
                op[x, y] = (_clamp(78 + gl * 32), _clamp(74 + gl * 30), _clamp(58 + gl * 24), 0)
                hp[x, y] = _clamp(124 + gl * 40)
                sp[x, y] = (46, 52, 0)
            else:
                edge = min(x - 730, 1023 - x, y - 88, 597 - y)
                hi = 1.24 if edge < 14 else 1.0
                op[x, y] = (_clamp((118 + gl * 78) * hi), _clamp((58 + gl * 44) * hi), _clamp((28 + gl * 24) * hi), 0)
                hp[x, y] = 208 if edge < 14 else _clamp(126 + gl * 50)
                sp[x, y] = (224, 174, 0)
    _draw_rivet_row(ad, hd, sd, [(rx, ry) for rx in range(764, 1004, 52) for ry in (122, 336, 542)], r=7,
                    fill=(198, 134, 72, 0), outline=(42, 22, 12, 0))
    # Subtle glowing furnace ember seam on center breastplate
    ad.rectangle([836, 206, 922, 246], fill=(255, 118, 22, 0), outline=(52, 32, 18, 0), width=5)
    sd.rectangle([842, 212, 916, 240], fill=(140, 225, 225))

    alb.save(out_dir / "ember_diffuse.png")
    height_to_normal(hgt, strength=2.7).save(out_dir / "ember_nrm.png")
    spm.save(out_dir / "ember_spm.png")


# =============================================================================
# 4. TANYA (谭雅 / TANY) — 1024x1024 RA3 Tanya Full-Body Neon Breaker UV Overhaul
#    100% aligned with tanya-neon-breaker-v1.png:
#      - Head & Crimson Ponytail Hair (0..486, 0..316)
#      - Dual Cyber Pistols with Cyan/Magenta Neon Rails (465..670, 0..316)
#      - Matte-Black Tactical Cropped Jacket + Neon Seams (0..470, 316..1024)
#      - Sleeves, Cyber Forearm Bracers & Fingerless Gloves (460..675, 316..1024)
#      - LOWER BODY: Matte-Black Cyber Tights + Cyan Side Neon Stripes + Thigh Holster Straps + Steel Kneepads (675..1024, 0..750)
#      - LOWER BODY: Heavy Matte-Black Laced Combat Boots + Cyan Heel Light (675..1024, 750..1024)
# =============================================================================

def paint_tanya_body(src_png: Path, out_dir: Path):
    W = 1024
    raw = Image.open(src_png).convert("RGBA")
    rgb = raw.convert("RGB").resize((W, W), Image.Resampling.BICUBIC).filter(ImageFilter.UnsharpMask(radius=1.8, percent=135, threshold=2))
    comp_tile = _load_armor_tile("composite", W)
    rp, tp = rgb.load(), comp_tile.load()

    alb = Image.new("RGBA", (W, W), (28, 30, 36, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (110, 120, 0))
    op, hp, sp = alb.load(), hgt.load(), spm.load()

    # 1. Head & Crimson-Red Side-Swept Hair (0..486, 0..316) — clean face boundary, rich deep-to-bright crimson hair!
    for y in range(0, 316):
        for x in range(0, 486):
            r, g, b = rp[x, y]
            # Restrict face skin cleanly inside left facial oval (x < 138 and 70 <= y <= 270)
            in_face = (x < 142 and 76 <= y <= 278 and not (r > 165 and g > 135 and b < 95))
            if not in_face:
                lum = (0.3 * r + 0.59 * g + 0.11 * b) / 255.0
                strand = 0.5 + 0.5 * math.sin(x * 0.28 + y * 0.14)
                root_dark = 0.72 + 0.28 * min(1.0, (x / 240.0))
                op[x, y] = (_clamp((118 + 115 * lum + 20 * strand) * root_dark), _clamp((16 + 26 * lum + 8 * strand) * root_dark), _clamp((26 + 30 * lum + 8 * strand) * root_dark), 0)
                hp[x, y] = _clamp(112 + 48 * strand)
                sp[x, y] = (140, 172, 0)
            else:
                op[x, y] = (_clamp(r * 1.06 + 14), _clamp(g * 1.04 + 12), _clamp(b * 1.06 + 14), 0)
                hp[x, y] = 128
                sp[x, y] = (44, 68, 0)

    # 2. Dual Cyber Pistols (465..670, 0..316) — brushed titanium slides + cyan/magenta neon rails!
    for y in range(0, 316):
        for x in range(465, 670):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            op[x, y] = (_clamp(58 + gl * 96), _clamp(62 + gl * 98), _clamp(70 + gl * 104), 0)
            hp[x, y] = _clamp(124 + gl * 52)
            sp[x, y] = (232, 205, 0)

    # 3. Upper Torso: Matte-Black Cyber Cropped Tactical Jacket + Inner Bodysuit + Neon Piping (0..470, 316..1024)
    for y in range(316, 1024):
        for x in range(0, 470):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            weave = math.sin(x * 0.55) * 3.0 + math.cos(y * 0.55) * 3.0
            if y < 385:
                # Neck/collarbone warm skin peeking above tactical collar
                r, g, b = rp[x, y]
                op[x, y] = (_clamp(r * 1.06 + 10), _clamp(g * 1.02 + 6), _clamp(b * 1.02 + 6), 0)
                hp[x, y] = 128
                sp[x, y] = (48, 70, 0)
            elif y < 860:
                # Matte-black cyber tactical cropped jacket + carbon chest harness (subtle team accent on collar/shoulder band)
                team_band = 150 if (420 <= y <= 462) else 0
                v = 28 + 30 * gl + weave
                op[x, y] = (_clamp(v + (52 if team_band else 0)), _clamp(v + 2 + (54 if team_band else 0)), _clamp(v + 7 + (62 if team_band else 0)), team_band)
                hp[x, y] = _clamp(120 + gl * 42 + weave * 2)
                sp[x, y] = (145, 138, 0)
            else:
                # Tactical hip utility belt & lower corset armor
                op[x, y] = (_clamp(36 + gl * 42), _clamp(38 + gl * 44), _clamp(44 + gl * 48), 0)
                hp[x, y] = 182
                sp[x, y] = (188, 165, 0)

    # 4. Arms: Rolled Matte-Black Jacket Sleeves + Cyber Forearm Bracers + Tactical Gloves (460..675, 316..1024)
    for y in range(316, 1024):
        for x in range(460, 675):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y < 610:
                # Cropped jacket sleeve + magenta arm accent
                op[x, y] = (_clamp(28 + gl * 32), _clamp(30 + gl * 34), _clamp(36 + gl * 38), 0)
                hp[x, y] = _clamp(120 + gl * 36)
                sp[x, y] = (128, 125, 0)
            elif y < 710:
                # Exposed athletic forearm skin between rolled sleeve & cyber bracer
                r, g, b = rp[x, y]
                op[x, y] = (_clamp(r * 1.06 + 10), _clamp(g * 1.02 + 6), _clamp(b * 1.00 + 6), 0)
                hp[x, y] = 128
                sp[x, y] = (52, 72, 0)
            else:
                # Brushed titanium cyber forearm bracer & fingerless combat glove!
                op[x, y] = (_clamp(42 + gl * 56), _clamp(46 + gl * 60), _clamp(54 + gl * 66), 0)
                hp[x, y] = _clamp(146 + gl * 52)
                sp[x, y] = (218, 192, 0)

    # 5. LOWER BODY — Sleek Matte-Black Cyber Tactical Trousers + Thigh Holsters + Steel Kneepads (675..1024, 0..750)
    for y in range(0, 750):
        for x in range(675, 1024):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            weave = math.sin(x * 0.6) * 2.5 + math.cos(y * 0.6) * 2.5
            # Tactically paneled carbon-weave leggings
            if 415 <= y <= 540 and 755 <= x <= 935:
                # Sculpted matte-titanium armored kneepad!
                edge = min(x - 755, 935 - x, y - 415, 540 - y)
                hi = 1.24 if edge < 12 else 1.0
                op[x, y] = (_clamp((58 + gl * 58) * hi), _clamp((62 + gl * 62) * hi), _clamp((72 + gl * 68) * hi), 0)
                hp[x, y] = 222 if edge >= 12 else 172
                sp[x, y] = (234, 198, 0)
            elif 175 <= y <= 235:
                # Thigh tactical strap & side holster belt
                op[x, y] = (_clamp(46 + gl * 40), _clamp(48 + gl * 42), _clamp(56 + gl * 46), 0)
                hp[x, y] = 196
                sp[x, y] = (182, 155, 0)
            else:
                op[x, y] = (_clamp(26 + gl * 28 + weave), _clamp(28 + gl * 30 + weave), _clamp(35 + gl * 34 + weave), 0)
                hp[x, y] = _clamp(118 + gl * 34 + weave * 2)
                sp[x, y] = (112, 128, 0)

    # 6. LOWER BODY — Heavy Laced Tactical Combat Boots (675..1024, 750..1024)
    for y in range(750, 1024):
        for x in range(675, 1024):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if y > 968:
                lug = 1.0 if ((x // 18) % 2 == 0) else 0.55
                op[x, y] = (_clamp(28 + 26 * lug), _clamp(30 + 26 * lug), _clamp(34 + 28 * lug), 0)
                hp[x, y] = 196 if lug > 0.8 else 72
                sp[x, y] = (88, 76, 0)
            else:
                op[x, y] = (_clamp(30 + gl * 42), _clamp(32 + gl * 44), _clamp(38 + gl * 48), 0)
                hp[x, y] = _clamp(128 + gl * 44)
                sp[x, y] = (178, 162, 0)

    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)
    # Crisp Cyan & Magenta Neon Breaker glowing lines across jacket, pistols, bracers, trousers & boots!
    # Dual pistol glowing rails
    ad.line([(486, 78), (648, 78)], fill=(46, 242, 255, 0), width=8)
    sd.line([(486, 78), (648, 78)], fill=(160, 245, 255), width=8)
    ad.line([(486, 186), (648, 186)], fill=(255, 44, 152, 0), width=8)
    sd.line([(486, 186), (648, 186)], fill=(160, 245, 255), width=8)
    # Jacket neon cyan V-lines + magenta shoulder accents
    ad.line([(108, 465), (144, 745)], fill=(42, 240, 255, 0), width=7)
    sd.line([(108, 465), (144, 745)], fill=(160, 245, 245), width=7)
    ad.line([(328, 465), (292, 745)], fill=(42, 240, 255, 0), width=7)
    sd.line([(328, 465), (292, 745)], fill=(160, 245, 245), width=7)
    ad.line([(472, 472), (664, 472)], fill=(255, 42, 150, 0), width=10)
    sd.line([(472, 472), (664, 472)], fill=(160, 245, 245), width=10)
    ad.line([(566, 720), (566, 910)], fill=(42, 240, 255, 0), width=7)
    sd.line([(566, 720), (566, 910)], fill=(160, 245, 245), width=7)
    # Lower-body thigh cyan neon stripes + magenta tactical buckle + boot cyan heel accent + boot laces!
    ad.line([(724, 32), (724, 738)], fill=(42, 240, 255, 0), width=8)
    sd.line([(724, 32), (724, 738)], fill=(160, 245, 245), width=8)
    ad.line([(972, 32), (972, 738)], fill=(42, 240, 255, 0), width=8)
    sd.line([(972, 32), (972, 738)], fill=(160, 245, 245), width=8)
    ad.rectangle([824, 180, 874, 228], fill=(168, 174, 186, 0), outline=(255, 48, 152, 0), width=4)
    sd.rectangle([824, 180, 874, 228], fill=(220, 210, 180))
    for ly in range(780, 916, 26):
        ad.line([(812, ly), (882, ly + 14)], fill=(96, 102, 114, 0), width=4)
        ad.line([(882, ly), (812, ly + 14)], fill=(96, 102, 114, 0), width=4)
        hd.line([(812, ly), (882, ly + 14)], fill=210, width=4)
    ad.line([(696, 924), (776, 924)], fill=(42, 240, 255, 0), width=8)
    sd.line([(696, 924), (776, 924)], fill=(160, 245, 245), width=8)

    alb.save(out_dir / "tanya_diffuse.png")
    height_to_normal(hgt, strength=2.6).save(out_dir / "tanya_nrm.png")
    spm.save(out_dir / "tanya_spm.png")


# =============================================================================
# 5. BORIS (鲍里斯 / BORIS) — 1024x1024 Imperial-Warrior Rig Full-Body Red-Surf Holiday UV Overhaul
#    100% aligned with boris-red-surf-v1.png:
#      - Head/Face (0..185, 475..745): Rugged bearded heroic face + short dark hair
#      - Arms (0..345, 735..1024): Muscular sun-tanned bare arms + wrist strap
#      - Torso (330..1024, 475..1024): Muscular sun-tanned bare chest/abs/back + diagonal chest scar + black tactical belt!
#      - LOWER BODY: Red/Black/White Star-Emblem Tactical Boardshorts + Muscular Bare Calves (0..350, 0..380)
#      - LOWER BODY: Rugged Black/Red Tactical Sandals (625..820, 315..475)
# =============================================================================

def paint_boris_body(src_png: Path, out_dir: Path, mesh: dict = None):
    """1024x1024 Pure Organic Beach-Muscle & Red-Surf Holiday Overhaul matching boris-red-surf-v1.png:
    - ZERO metallic armor-tile rivets/vents on human skin! Uses fine multi-octave organic skin pores &
      anatomical muscle contour shading (pecs centered at x=740, abs, clavicles, lats, deltoids, biceps)
    - Dedicated SPM skin channel (R=86) triggers warm pre-integrated SSS & beach-sweat dual-lobe sheen
    - Exact bone masks (foot_mask never bleeds onto left shoulder!) + subtle silver dog-tags on chest!"""
    W = 1024
    raw = Image.open(src_png).convert("RGBA")
    rgb = raw.convert("RGB").resize((W, W), Image.Resampling.BICUBIC)
    rp = rgb.load()

    # Exact bone-derived UV masks! Upper-body dilation protects bare skin from shorts & sandal sole bleed!
    shorts_mask = rasterize_bone_region_mask(mesh, {13, 16}, W, dilate_px=2) if mesh else None
    upper_mask = rasterize_bone_region_mask(mesh, {2, 3, 5, 6, 7, 8, 9, 10, 11, 12}, W, dilate_px=6) if mesh else None
    arm_mask = rasterize_bone_region_mask(mesh, {5, 6, 7, 8, 9, 10, 11, 12}, W, dilate_px=3) if mesh else None
    calf_mask = rasterize_bone_region_mask(mesh, {14, 17}, W, dilate_px=2) if mesh else None
    foot_mask = rasterize_bone_region_mask(mesh, {15, 18}, W, dilate_px=1) if mesh else None
    smp = shorts_mask.load() if shorts_mask else None
    ump = upper_mask.load() if upper_mask else None
    amp = arm_mask.load() if arm_mask else None
    cmp_m = calf_mask.load() if calf_mask else None
    fmp = foot_mask.load() if foot_mask else None

    alb = Image.new("RGBA", (W, W), (212, 144, 102, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (86, 118, 0))
    op, hp, sp = alb.load(), hgt.load(), spm.load()

    def organic_skin(shade: float, warmth: float, x: int, y: int):
        """Warm sun-tanned Caucasian/Mediterranean beach skin with subtle organic pore grain & warm shadow chroma."""
        pore = (math.sin(x * 0.87 + y * 0.43) * math.cos(x * 0.39 - y * 0.91)) * 0.018
        micro = math.sin(x * 0.14 + y * 0.11) * 0.016
        s = max(0.62, min(1.20, shade + pore + micro))
        # Rich sun-tanned bronze skin tone (never blows out to chalky white on lit shoulders!)
        crevice = max(0.0, 1.0 - s) * 0.28
        r_v = 200.0 * s + 16.0 * crevice + 9.0 * warmth
        g_v = 132.0 * s - 10.0 * crevice + 2.0 * warmth
        b_v = 92.0 * s - 14.0 * crevice - 3.0 * warmth
        return (_clamp(r_v), _clamp(g_v), _clamp(b_v), 0)

    for y in range(W):
        for x in range(W):
            weave = math.sin(x * 0.58) * 3.0 + math.cos(y * 0.58) * 3.0
            is_upper = (ump is not None and ump[x, y] > 128)
            is_arm = (amp is not None and amp[x, y] > 128)
            # Strictly require foot_mask AND NOT upper_mask so sandal black sole NEVER touches left shoulder!
            is_foot = (fmp is not None and fmp[x, y] > 128 and not is_upper)
            is_shorts = (smp is not None and smp[x, y] > 128 and not is_upper and y < 236 and x < 360)
            is_calf = (cmp_m is not None and cmp_m[x, y] > 128 and not is_shorts and not is_foot)

            if is_foot:
                if y > 432:
                    # Matte dark rubber sandal sole (R=42 -> strictly outside skin SSS range!)
                    op[x, y] = (_clamp(28 + weave), _clamp(28 + weave), _clamp(32 + weave), 0)
                    hp[x, y] = 192; sp[x, y] = (42, 68, 0)
                elif (348 <= y <= 370) or (396 <= y <= 418):
                    # Woven black/charcoal tactical sandal straps
                    op[x, y] = (_clamp(36 + weave * 1.4), _clamp(34 + weave), _clamp(34 + weave), 0)
                    hp[x, y] = 202; sp[x, y] = (46, 82, 0)
                else:
                    op[x, y] = organic_skin(0.95, 0.1, x, y); hp[x, y] = 126; sp[x, y] = (84, 114, 0)
            elif is_shorts:
                # Matte quick-dry beach boardshorts (R=40..48 -> strictly matte cloth, zero SSS!)
                diag = x + y
                if diag > 382:
                    op[x, y] = (_clamp(32 + weave * 1.4), _clamp(34 + weave * 1.4), _clamp(42 + weave * 1.4), 0)
                    hp[x, y] = _clamp(124 + weave * 2.2); sp[x, y] = (42, 58, 0)
                elif diag > 362:
                    op[x, y] = (238, 236, 230, 0); hp[x, y] = 148; sp[x, y] = (44, 64, 0)
                else:
                    op[x, y] = (_clamp(192 + weave * 2.5), _clamp(28 + weave), _clamp(32 + weave), 82)
                    hp[x, y] = _clamp(122 + 20 * math.sin(x * 0.06) + weave * 2.0); sp[x, y] = (40, 56, 0)
            elif is_calf:
                fx = (x - 175) / 175.0
                calf_m = 0.13 * max(0.0, 1.0 - fx * fx) - 0.05 * math.exp(-((fx - 0.35) ** 2) * 18.0)
                op[x, y] = organic_skin(0.92 + calf_m, 0.15, x, y)
                hp[x, y] = _clamp(126 + calf_m * 145); sp[x, y] = (86, 118, 0)
            elif x < 185 and 475 <= y <= 745:
                # Sun-tanned veteran face matching Boris with warm cheek flush & realistic beard stubble
                r, g, b = rp[x, y]
                stubble = 0.72 if y > 638 else 1.0
                op[x, y] = (_clamp((r * 1.12 + 22) * stubble), _clamp((g * 0.96 + 10) * stubble), _clamp((b * 0.84 + 2) * stubble), 0)
                hp[x, y] = 128; sp[x, y] = (84, 112, 0)
            elif x >= 330 and y >= 895:
                # Heavy matte-black leather/nylon tactical waist belt (R=150 -> metallic buckle / leather sheen, no SSS)
                op[x, y] = (_clamp(32 + weave * 1.5), _clamp(34 + weave * 1.5), _clamp(38 + weave * 1.5), 0)
                hp[x, y] = 196; sp[x, y] = (150, 134, 0)
            elif is_arm or (x < 330 and y >= 740):
                # Sculpted sun-tanned deltoids, biceps & forearms (smooth cylindrical muscle shading, zero armor noise!)
                ax = ((x % 160) - 80.0) / 80.0
                ay = ((y % 260) - 130.0) / 130.0
                bicep = 0.12 * math.exp(-(ax * ax * 1.8 + ay * ay * 1.4))
                sun_top = 0.06 * (1.0 - max(0.0, min(1.0, (y - 740) / 280.0))) if y >= 740 else 0.08
                op[x, y] = organic_skin(0.93 + bicep + sun_top, 0.22 + sun_top, x, y)
                hp[x, y] = _clamp(126 + bicep * 135); sp[x, y] = (88, 124, 0)
            elif x >= 330 and 475 <= y < 895:
                # Anatomical Front Chest & Abs centered precisely at x=740 (measured from boris_uv_check.png!)
                if x >= 550:
                    fx = (x - 740.0) / 195.0
                    fy = (y - 475.0) / 415.0
                    # Sculpted pectorals + lower pec crease + sternum cleft + 6-pack abs + clavicle highlight
                    pec = math.exp(-((abs(fx) - 0.44) ** 2) * 8.5 - ((fy - 0.29) ** 2) * 24.0) * 0.18
                    pec_under = -math.exp(-((abs(fx) - 0.42) ** 2) * 7.5 - ((fy - 0.42) ** 2) * 140.0) * 0.14
                    clavicle = math.exp(-((abs(fx) - 0.35) ** 2) * 10.0 - ((fy - 0.11) ** 2) * 180.0) * 0.10
                    ab_col = math.exp(-((abs(fx) - 0.21) ** 2) * 32.0) if (0.46 < fy < 0.88) else 0.0
                    ab_row = (0.5 + 0.5 * math.sin((fy - 0.48) * 34.0)) * 0.11 * ab_col
                    mid_line = -math.exp(-(fx * fx) * 75.0) * 0.11 * (1.0 if fy > 0.18 else 0.3)
                    shade = 0.94 + pec + pec_under + clavicle + ab_row + mid_line
                    warmth = 0.25 + max(0.0, pec) * 0.8
                    op[x, y] = organic_skin(shade, warmth, x, y)
                    hp[x, y] = _clamp(126 + (pec + pec_under + clavicle + ab_row + mid_line) * 175)
                    sp[x, y] = (88, 126, 0)
                else:
                    # Muscular upper back: spine furrow + shoulder blades (scapulae) + lat sweep!
                    bx = (x - 445.0) / 110.0
                    by = (y - 540.0) / 340.0
                    spine_groov = -math.exp(-(bx * bx) * 42.0) * 0.12
                    scap = math.exp(-((abs(bx) - 0.45) ** 2) * 9.0 - ((by - 0.26) ** 2) * 14.0) * 0.15
                    shade = 0.92 + scap + spine_groov
                    op[x, y] = organic_skin(shade, 0.20, x, y)
                    hp[x, y] = _clamp(126 + (scap + spine_groov) * 160)
                    sp[x, y] = (86, 120, 0)
            else:
                op[x, y] = organic_skin(0.95, 0.18, x, y)
                hp[x, y] = 126; sp[x, y] = (86, 118, 0)

    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)
    # Battle scar across left pectoral (centered cleanly at x=650..720, y=565..612)
    ad.line([(652, 570), (718, 612)], fill=(168, 78, 66, 0), width=5)
    hd.line([(652, 570), (718, 612)], fill=104, width=4)
    # Subtle brushed-steel Soviet military dog-tag chain hanging around neck onto sternum (clean beach-hero detail!)
    chain_pts = [(678, 488), (702, 548), (738, 594), (776, 548), (802, 488)]
    ad.line(chain_pts, fill=(168, 174, 184, 0), width=4)
    hd.line(chain_pts, fill=190, width=4)
    sd.line(chain_pts, fill=(215, 195, 0), width=4)
    ad.rounded_rectangle([728, 590, 750, 622], radius=4, fill=(178, 184, 194, 0), outline=(72, 76, 84, 0), width=2)
    hd.rounded_rectangle([728, 590, 750, 622], radius=4, fill=216)
    sd.rounded_rectangle([728, 590, 750, 622], radius=4, fill=(228, 206, 0))
    # Red Soviet star belt buckle
    ad.rectangle([704, 916, 782, 996], fill=(214, 42, 32, 0), outline=(28, 28, 32, 0), width=5)
    hd.rectangle([704, 916, 782, 996], fill=226, outline=68, width=5)
    sd.rectangle([704, 916, 782, 996], fill=(185, 165, 0))
    # Crisp red rim accent on sandal sole edge (strictly inside foot_mask!)
    for rx in range(628, 818):
        if fmp is not None and fmp[rx, 434] > 128 and (ump is None or ump[rx, 434] <= 128):
            for dy in range(-2, 3):
                op[rx, 434 + dy] = (212, 46, 34, 0)
                sp[rx, 434 + dy] = (46, 72, 0)

    alb.save(out_dir / "boris_diffuse.png")
    height_to_normal(hgt, strength=1.55).save(out_dir / "boris_nrm.png")
    spm.save(out_dir / "boris_spm.png")


# =============================================================================
# 6. SPARKCORE MECHA-SCALE OVERHAUL (燃芯 / TERROR) — Zero Cloak / Zero Cape!
#    Built on native RA3 Soviet Tesla Trooper exoskeleton (SUHeavyAntiVehicleInfantry_SKN,
#    2,193 verts / 2,148 tris — pure armored mecha legs, torso, shoulders & gauntlets).
#    1024x1024 full-body overlapping beveled Mecha-Scale Armor (重装机甲鳞片) +
#    molten-orange scale-seam energy glow + fused tangent-space normal map +
#    burnished copper/titanium clearcoat highlights + molten-visor pilot head!
# =============================================================================

def paint_sparkcore_mecha_scale(src_png: Path, out_dir: Path, mesh: dict = None):
    """Sparkcore (燃芯 / TERROR) — Zero Cloak, Zero Tesla-Bucket!
    Built on clean athletic leg-separated human infantry rig (JUAntiInfantryInfantry_SKN, weapons stripped)
    with exact bone-masked 1024x1024 overlapping beveled Mecha Dragon-Scale Armor:
      - Head: dark-iron red-star blast helmet + glowing molten-orange panoramic visor + respirator
      - Torso & Arms: heavy dark-titanium & team-colored overlapping beveled mecha scales + copper trim
      - Legs (ZERO cloak!): articulated mecha dragon-scale greaves, armored kneepads & heavy titanium boots!"""
    W = 1024
    heavy_tile = _load_armor_tile("heavy", W)
    tp = heavy_tile.load()

    # Exact bone-derived masks on JUAntiInfantryInfantry_SKN (extra dilation on head_mask kills crown UV seam bleed!)
    head_mask = rasterize_bone_region_mask(mesh, {4}, W, dilate_px=8) if mesh else None
    torso_mask = rasterize_bone_region_mask(mesh, {1, 2, 3}, W) if mesh else None
    arm_mask = rasterize_bone_region_mask(mesh, {5, 6, 7, 8, 9, 10, 11, 12}, W) if mesh else None
    leg_mask = rasterize_bone_region_mask(mesh, {13, 14, 16, 17}, W) if mesh else None
    foot_mask = rasterize_bone_region_mask(mesh, {15, 18}, W, dilate_px=5) if mesh else None
    hmp = head_mask.load() if head_mask else None
    tmp = torso_mask.load() if torso_mask else None
    amp = arm_mask.load() if arm_mask else None
    lmp = leg_mask.load() if leg_mask else None
    fmp = foot_mask.load() if foot_mask else None

    alb = Image.new("RGBA", (W, W), (34, 38, 44, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (195, 165, 0))
    op, hp, sp = alb.load(), hgt.load(), spm.load()

    # Crisp overlapping heavy mecha dragon-scale armor geometry
    SC_W = 42.0
    SC_H = 34.0

    for y in range(W):
        row = int(y // SC_H)
        fy = (y % SC_H) / SC_H
        x_shift = (SC_W * 0.5) if (row % 2 == 1) else 0.0
        for x in range(W):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0

            fx = (((x + x_shift) % SC_W) / SC_W) * 2.0 - 1.0
            edge_y = 0.90 - 0.28 * abs(fx)
            in_lower_seam = abs(fy - edge_y) < 0.07
            in_side_seam = (abs(fx) > 0.90 and fy < edge_y)
            in_seam = in_lower_seam or in_side_seam
            bevel_hi = (not in_seam) and (abs(fy - (edge_y - 0.09)) < 0.07)
            scale_h = 0.26 + 0.74 * min(1.0, fy / max(0.25, edge_y)) - 0.14 * (fx * fx)
            if in_seam:
                scale_h = 0.04
            elif bevel_hi:
                scale_h = min(1.0, scale_h + 0.12)

            is_head = (hmp is not None and hmp[x, y] > 128) or (x < 190 and 475 <= y <= 745)
            is_foot = (fmp is not None and fmp[x, y] > 128) or (625 <= x <= 820 and 315 <= y <= 475)
            is_leg = (lmp is not None and lmp[x, y] > 128 and not is_foot)
            is_torso = (tmp is not None and tmp[x, y] > 128)
            is_arm = (amp is not None and amp[x, y] > 128)

            if is_head:
                # Face oval (0..185, 475..745) -> dark-iron blast helmet + glowing molten-orange visor + respirator!
                if x < 190 and 540 <= y <= 618:
                    # Glowing molten-orange panoramic blast goggle visor!
                    vx = (x - 95) / 95.0
                    vy = (y - 579) / 39.0
                    hot = max(0.0, 1.0 - (vx * vx * 0.55 + vy * vy * 0.9))
                    op[x, y] = (255, _clamp(78 + 148 * hot), _clamp(12 + 44 * hot * hot), 0)
                    hp[x, y] = _clamp(165 + 45 * hot)
                    sp[x, y] = (170, 245, _clamp(190 + 65 * hot))
                elif x < 190 and y > 618:
                    # Ribbed dark-iron gas-mask respirator
                    rib = 0.65 + 0.35 * math.sin(x * 0.32)
                    op[x, y] = (_clamp((34 + gl * 32) * rib), _clamp((36 + gl * 34) * rib), _clamp((42 + gl * 38) * rib), 0)
                    hp[x, y] = _clamp(112 + 78 * rib)
                    sp[x, y] = (185, 150, 0)
                else:
                    # Dark-titanium blast helmet dome
                    op[x, y] = (_clamp(34 + gl * 42), _clamp(38 + gl * 44), _clamp(44 + gl * 48), 0)
                    hp[x, y] = _clamp(128 + gl * 44)
                    sp[x, y] = (212, 178, 0)
            elif is_foot:
                # Heavy armored titanium mecha boots with molten-orange ankle accent & cleated sole
                if y > 432:
                    op[x, y] = (_clamp(26 + gl * 24), _clamp(28 + gl * 24), _clamp(32 + gl * 26), 0)
                    hp[x, y] = 198; sp[x, y] = (120, 105, 0)
                elif 364 <= y <= 382:
                    op[x, y] = (255, 114, 22, 0)
                    hp[x, y] = 175; sp[x, y] = (160, 235, 220)
                else:
                    op[x, y] = (_clamp(36 + gl * 40), _clamp(40 + gl * 42), _clamp(46 + gl * 48), 0)
                    hp[x, y] = _clamp(132 + gl * 48); sp[x, y] = (215, 182, 0)
            elif is_leg:
                # ZERO CLOAK! Heavy overlapping Mecha Dragon-Scale armored thighs & shins + titanium kneepads!
                if in_seam:
                    glow_s = 0.65 if (in_lower_seam and (row % 2 == 0)) else 0.0
                    op[x, y] = (_clamp(16 + 220 * glow_s), _clamp(18 + 84 * glow_s), _clamp(22 + 10 * glow_s), 0)
                    hp[x, y] = 34; sp[x, y] = (110, 120, _clamp(175 * glow_s))
                else:
                    sh = (0.70 + 0.38 * scale_h + (gl - 0.5) * 0.22) * (1.14 if bevel_hi else 1.0)
                    # Upper thighs carry rich team-colored mecha scales; lower shins are dark-titanium scales!
                    if y < 225:
                        v = _clamp(142 * sh, 44, 236)
                        op[x, y] = (v, _clamp(v * 0.95), _clamp(v * 0.92), 218)
                        sp[x, y] = (205, 178, 0)
                    else:
                        v = _clamp(58 * sh, 22, 165)
                        op[x, y] = (_clamp(v * 0.96), _clamp(v * 1.00), _clamp(v * 1.08), 0)
                        sp[x, y] = (224, 188, 0)
                    hp[x, y] = _clamp(80 + 162 * scale_h)
            elif is_torso and x >= 330 and y >= 895:
                # Heavy gunmetal exo-belt with black/amber hazard detail
                stripe = ((x + y) // 20) % 2 == 0
                op[x, y] = (212, 148, 24, 0) if (stripe and 920 <= y <= 952) else (_clamp(32 + gl * 34), _clamp(34 + gl * 36), _clamp(40 + gl * 40), 0)
                hp[x, y] = 204; sp[x, y] = (185, 155, 0)
            else:
                # Torso & Arms: overlapping heavy dark-titanium & team-painted Mecha Dragon-Scale Armor!
                if in_seam:
                    glow_s = 0.70 if (in_lower_seam and (row % 2 == 0)) else 0.0
                    op[x, y] = (_clamp(16 + 225 * glow_s), _clamp(18 + 86 * glow_s), _clamp(22 + 10 * glow_s), 0)
                    hp[x, y] = 34; sp[x, y] = (110, 120, _clamp(185 * glow_s))
                else:
                    sh = (0.72 + 0.36 * scale_h + (gl - 0.5) * 0.22) * (1.14 if bevel_hi else 1.0)
                    # Center chestplate & outer arm armor take dark gunmetal scales; shoulder/rib scales take vivid team color!
                    if is_arm and y > 860:
                        # Burnished copper-steel mecha gauntlets
                        op[x, y] = (_clamp(112 * sh), _clamp(58 * sh), _clamp(28 * sh), 0)
                        sp[x, y] = (228, 190, 0)
                    elif is_torso and 530 <= x <= 820 and 540 <= y <= 840:
                        # Dark-titanium overlapping chest dragon-scales
                        v = _clamp(64 * sh, 24, 178)
                        op[x, y] = (_clamp(v * 0.96), _clamp(v * 1.00), _clamp(v * 1.08), 0)
                        sp[x, y] = (226, 192, 0)
                    else:
                        # Team-colored overlapping mecha scales (crimson for Soviet, blue for Allied!)
                        v = _clamp(146 * sh, 46, 238)
                        op[x, y] = (v, _clamp(v * 0.95), _clamp(v * 0.92), 222)
                        sp[x, y] = (205, 178, 0)
                    hp[x, y] = _clamp(80 + 162 * scale_h)

    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)
    # Soviet Red Star on forehead & glowing core buckle on exo-belt
    star_pts = []
    for k in range(10):
        ang = -math.pi * 0.5 + k * math.pi / 5.0
        rad = 24 if k % 2 == 0 else 10
        star_pts.append((95 + math.cos(ang) * rad, 504 + math.sin(ang) * rad))
    ad.polygon(star_pts, fill=(224, 34, 24, 0), outline=(245, 198, 108, 0))
    hd.polygon(star_pts, fill=232)
    sd.polygon(star_pts, fill=(180, 180, 55))
    ad.rectangle([638, 916, 716, 988], fill=(42, 46, 54, 0), outline=(142, 150, 162, 0), width=4)
    ad.rectangle([654, 932, 700, 972], fill=(255, 118, 22, 0))
    sd.rectangle([654, 932, 700, 972], fill=(160, 240, 245))

    alb.save(out_dir / "sparkcore_diffuse.png")
    height_to_normal(hgt, strength=3.2).save(out_dir / "sparkcore_nrm.png")
    spm.save(out_dir / "sparkcore_spm.png")
