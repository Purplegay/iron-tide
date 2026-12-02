"""High-detail procedural 3D hard-surface gear mesh & PBR texture generator
for Iron Tide's RA3-rigged Hero Infantry (zero cheap flat primitive blocks).

Every gear part exports clean vertices, normals, UVs, indices (no flip needed),
paired with 512x512 Albedo + tangent-space Normal + SPM (R=spec/metal, G=gloss, B=emissive)
textures sampled with real brushed metal / industrial armor grain, rivets, wear,
pressure gauge dials, hazard stripes, glowing coils, and holographic HUD overlays.
"""
from pathlib import Path
import math
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
BRAIN_DIR = Path(r"C:\Users\admin\.gemini\antigravity\brain\f730bed7-4ef3-4179-8a97-ee15b68a790a")


def _load_armor_tile(kind: str = "heavy", size: int = 512) -> Image.Image:
    """Load AI-generated industrial/composite armor grain tile if available, else procedural."""
    cands = []
    if kind == "heavy":
        cands = [
            ROOT / "ra2pipe/materials/heavy_industrial_armor_tex.png",
            BRAIN_DIR / "heavy_industrial_armor_tex_v3_1796180867398.jpg",
            BRAIN_DIR / "heavy_industrial_armor_tex_v2_1796180813395.jpg",
        ]
    else:
        cands = [
            ROOT / "ra2pipe/materials/tactical_composite_armor_tex.png",
            BRAIN_DIR / "tactical_composite_armor_tex_1796180669854.jpg",
        ]
    for p in cands:
        if p.exists():
            return Image.open(p).convert("RGB").resize((size, size), Image.Resampling.BICUBIC)
    # Procedural brushed-metal fallback
    im = Image.new("RGB", (size, size), (128, 128, 128))
    px = im.load()
    for y in range(size):
        for x in range(size):
            v = int(128 + 18 * math.sin(x * 0.13 + y * 0.03) + 9 * math.cos(y * 0.41))
            px[x, y] = (v, v, v)
    return im


def height_to_normal(height_img: Image.Image, strength: float = 2.6) -> Image.Image:
    """Convert grayscale height image into tangent-space OpenGL normal map (RGB)."""
    w, h = height_img.size
    src = height_img.convert("L").load()
    out = Image.new("RGB", (w, h), (128, 128, 255))
    dst = out.load()
    for y in range(h):
        ym = (y - 1) % h
        yp = (y + 1) % h
        for x in range(w):
            xm = (x - 1) % w
            xp = (x + 1) % w
            dx = (src[xp, y] - src[xm, y]) * (strength / 255.0)
            dy = (src[x, yp] - src[x, ym]) * (strength / 255.0)
            nx, ny, nz = -dx, -dy, 1.0
            ln = math.sqrt(nx * nx + ny * ny + nz * nz)
            dst[x, y] = (
                int(max(0, min(255, (nx / ln * 0.5 + 0.5) * 255.0))),
                int(max(0, min(255, (ny / ln * 0.5 + 0.5) * 255.0))),
                int(max(0, min(255, (nz / ln * 0.5 + 0.5) * 255.0))),
            )
    return out


def _v_sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def _v_add(a, b):
    return (a[0] + b[0], a[1] + b[1], a[2] + b[2])


def _v_scale(a, s):
    return (a[0] * s, a[1] * s, a[2] * s)


def _v_cross(a, b):
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def _v_norm(a):
    ln = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    if ln < 1e-8:
        return (0.0, 1.0, 0.0)
    return (a[0] / ln, a[1] / ln, a[2] / ln)


class MeshBuilder:
    """Clean procedural hard-surface 3D mesh builder with UV regions & beveled solids."""

    def __init__(self):
        self.vertices = []
        self.normals = []
        self.uv = []
        self.indices = []

    def add_quad(self, p0, p1, p2, p3, uv_rect=(0.0, 0.0, 1.0, 1.0), n0=None, n1=None, n2=None, n3=None):
        u0, v0, u1, v1 = uv_rect
        fn = _v_norm(_v_cross(_v_sub(p1, p0), _v_sub(p2, p0)))
        base = len(self.vertices) // 3
        pts = (p0, p1, p2, p3)
        ns = (n0 or fn, n1 or fn, n2 or fn, n3 or fn)
        uvs = ((u0, v0), (u1, v0), (u1, v1), (u0, v1))
        for p, n, t in zip(pts, ns, uvs):
            self.vertices.extend((round(p[0], 4), round(p[1], 4), round(p[2], 4)))
            self.normals.extend((round(n[0], 4), round(n[1], 4), round(n[2], 4)))
            self.uv.extend((round(t[0], 4), round(t[1], 4)))
        self.indices.extend((base, base + 1, base + 2, base, base + 2, base + 3))

    def add_tri(self, p0, p1, p2, uv0, uv1, uv2, n0=None, n1=None, n2=None):
        fn = _v_norm(_v_cross(_v_sub(p1, p0), _v_sub(p2, p0)))
        base = len(self.vertices) // 3
        for p, n, t in ((p0, n0 or fn, uv0), (p1, n1 or fn, uv1), (p2, n2 or fn, uv2)):
            self.vertices.extend((round(p[0], 4), round(p[1], 4), round(p[2], 4)))
            self.normals.extend((round(n[0], 4), round(n[1], 4), round(n[2], 4)))
            self.uv.extend((round(t[0], 4), round(t[1], 4)))
        self.indices.extend((base, base + 1, base + 2))

    def add_beveled_box(self, center, size, bevel=0.14, uv_rect=(0.0, 0.0, 0.5, 0.5), rx=0.0, ry=0.0, rz=0.0):
        """Chamfered 3D armor block (26 faces) — crisp edge highlights, never flat lego box."""
        cx, cy, cz = center
        hx, hy, hz = size[0] * 0.5, size[1] * 0.5, size[2] * 0.5
        b = min(bevel, hx * 0.42, hy * 0.42, hz * 0.42)
        crx, srx = math.cos(rx), math.sin(rx)
        cry, sry = math.cos(ry), math.sin(ry)
        crz, srz = math.cos(rz), math.sin(rz)

        def xform(x, y, z):
            # Rx -> Ry -> Rz + translate
            y, z = y * crx - z * srx, y * srx + z * crx
            x, z = x * cry + z * sry, -x * sry + z * cry
            x, y = x * crz - y * srz, x * srz + y * crz
            return (x + cx, y + cy, z + cz)

        # Build by lofting 4 rings along Y: [-hy, -hy+b, hy-b, hy]
        rings = []
        for yv, inset in ((-hy, b), (-hy + b, 0.0), (hy - b, 0.0), (hy, b)):
            ix = hx - inset
            iz = hz - inset
            ib = b if inset == 0.0 else 0.0
            pts = [
                (ix - ib, yv, iz),
                (ix, yv, iz - ib),
                (ix, yv, -iz + ib),
                (ix - ib, yv, -iz),
                (-ix + ib, yv, -iz),
                (-ix, yv, -iz + ib),
                (-ix, yv, iz - ib),
                (-ix + ib, yv, iz),
            ]
            rings.append([xform(*p) for p in pts])

        u0, v0, u1, v1 = uv_rect
        for r in range(3):
            va = v0 + (v1 - v0) * (r / 3.0)
            vb = v0 + (v1 - v0) * ((r + 1) / 3.0)
            for k in range(8):
                kn = (k + 1) % 8
                ua = u0 + (u1 - u0) * (k / 8.0)
                ub = u0 + (u1 - u0) * ((k + 1) / 8.0)
                self.add_quad(rings[r][k], rings[r][kn], rings[r + 1][kn], rings[r + 1][k], (ua, va, ub, vb))
        # Top and bottom caps
        top_c = xform(0.0, hy, 0.0)
        bot_c = xform(0.0, -hy, 0.0)
        uc, vc = (u0 + u1) * 0.5, (v0 + v1) * 0.5
        for k in range(8):
            kn = (k + 1) % 8
            self.add_tri(top_c, rings[3][kn], rings[3][k], (uc, vc), (u1, v0), (u0, v0))
            self.add_tri(bot_c, rings[0][k], rings[0][kn], (uc, vc), (u0, v1), (u1, v1))

    def add_lathe(self, profile, axis="y", center=(0, 0, 0), segs=18, uv_rect=(0.0, 0.0, 1.0, 1.0), cap_ends=True):
        """Revolve a 2D (radius, axial_pos) profile into a high-detail cylindrical solid."""
        cx, cy, cz = center
        u0, v0, u1, v1 = uv_rect

        def make_pt(rad, ax, ang):
            ca, sa = math.cos(ang), math.sin(ang)
            if axis == "y":
                return (cx + rad * ca, cy + ax, cz + rad * sa)
            elif axis == "x":
                return (cx + ax, cy + rad * ca, cz + rad * sa)
            else:
                return (cx + rad * ca, cy + rad * sa, cz + ax)

        def make_nrm(nr, na, ang):
            ca, sa = math.cos(ang), math.sin(ang)
            if axis == "y":
                return _v_norm((nr * ca, na, nr * sa))
            elif axis == "x":
                return _v_norm((na, nr * ca, nr * sa))
            else:
                return _v_norm((nr * ca, nr * sa, na))

        n_prof = len(profile)
        rings = []
        nrings = []
        for pi in range(n_prof):
            r, a = profile[pi]
            # Approximate profile normal
            r0, a0 = profile[max(0, pi - 1)]
            r1, a1 = profile[min(n_prof - 1, pi + 1)]
            dr, da = r1 - r0, a1 - a0
            nr, na = da, -dr
            if abs(nr) + abs(na) < 1e-6:
                nr, na = 1.0, 0.0
            ring = []
            nring = []
            for s in range(segs + 1):
                ang = (s / segs) * math.tau
                ring.append(make_pt(r, a, ang))
                nring.append(make_nrm(nr, na, ang))
            rings.append(ring)
            nrings.append(nring)

        for pi in range(n_prof - 1):
            va = v0 + (v1 - v0) * (pi / max(1, n_prof - 1))
            vb = v0 + (v1 - v0) * ((pi + 1) / max(1, n_prof - 1))
            for s in range(segs):
                ua = u0 + (u1 - u0) * (s / segs)
                ub = u0 + (u1 - u0) * ((s + 1) / segs)
                self.add_quad(
                    rings[pi][s], rings[pi][s + 1], rings[pi + 1][s + 1], rings[pi + 1][s],
                    (ua, va, ub, vb),
                    nrings[pi][s], nrings[pi][s + 1], nrings[pi + 1][s + 1], nrings[pi + 1][s],
                )
        if cap_ends:
            if profile[0][0] > 1e-4:
                c0 = make_pt(0.0, profile[0][1], 0.0)
                for s in range(segs):
                    self.add_tri(c0, rings[0][s], rings[0][s + 1], ((u0 + u1) * 0.5, v0), (u0, v0), (u1, v0))
            if profile[-1][0] > 1e-4:
                c1 = make_pt(0.0, profile[-1][1], 0.0)
                for s in range(segs):
                    self.add_tri(c1, rings[-1][s + 1], rings[-1][s], ((u0 + u1) * 0.5, v1), (u1, v1), (u0, v1))

    def add_tube(self, path_pts, radius=0.22, segs=10, uv_rect=(0.0, 0.0, 1.0, 1.0)):
        """Sweep a circular cross-section along an arbitrary 3D curve (for coils, hoses, pipes)."""
        u0, v0, u1, v1 = uv_rect
        rings = []
        nrings = []
        n_pts = len(path_pts)
        for i, p in enumerate(path_pts):
            p_prev = path_pts[max(0, i - 1)]
            p_next = path_pts[min(n_pts - 1, i + 1)]
            tang = _v_norm(_v_sub(p_next, p_prev))
            up = (0.0, 1.0, 0.0) if abs(tang[1]) < 0.85 else (1.0, 0.0, 0.0)
            side = _v_norm(_v_cross(tang, up))
            binorm = _v_norm(_v_cross(side, tang))
            ring = []
            nring = []
            for s in range(segs + 1):
                ang = (s / segs) * math.tau
                ca, sa = math.cos(ang), math.sin(ang)
                nrm = _v_add(_v_scale(side, ca), _v_scale(binorm, sa))
                ring.append(_v_add(p, _v_scale(nrm, radius)))
                nring.append(nrm)
            rings.append(ring)
            nrings.append(nring)
        for i in range(n_pts - 1):
            va = v0 + (v1 - v0) * (i / max(1, n_pts - 1))
            vb = v0 + (v1 - v0) * ((i + 1) / max(1, n_pts - 1))
            for s in range(segs):
                ua = u0 + (u1 - u0) * (s / segs)
                ub = u0 + (u1 - u0) * ((s + 1) / segs)
                self.add_quad(
                    rings[i][s], rings[i][s + 1], rings[i + 1][s + 1], rings[i + 1][s],
                    (ua, va, ub, vb),
                    nrings[i][s], nrings[i][s + 1], nrings[i + 1][s + 1], nrings[i + 1][s],
                )

    def add_curved_plate(self, center, width, height, thickness, bend_angle_deg=55.0,
                         x_segs=10, y_segs=8, taper_bottom=0.84, uv_rect=(0.0, 0.0, 1.0, 1.0),
                         front_normal_x=1.0):
        """Curved beveled armor shield / pauldron plate facing +X (or -X) with thickness & wrap edges."""
        cx, cy, cz = center
        u0, v0, u1, v1 = uv_rect
        half_ang = math.radians(bend_angle_deg) * 0.5
        rad = (width * 0.5) / max(0.05, math.sin(half_ang)) if bend_angle_deg > 1.0 else 1e5

        def eval_surf(fx, fy, offset):
            # fx in [-1, 1] along Z curve; fy in [-1, 1] along Y
            w_scale = 1.0 if fy >= 0 else (1.0 - (1.0 - taper_bottom) * (-fy))
            ang = fx * half_ang * w_scale
            # Curve bows forward (+X*front_normal_x) at center, sweeps back at sides
            if bend_angle_deg > 1.0:
                lx = (math.cos(ang) - 1.0) * rad * front_normal_x
                lz = math.sin(ang) * rad
                nx = math.cos(ang) * front_normal_x
                nz = math.sin(ang)
            else:
                lx = 0.0
                lz = fx * width * 0.5 * w_scale
                nx = front_normal_x
                nz = 0.0
            ly = fy * height * 0.5
            # Slight vertical crown curve
            lx -= (fy * fy) * (height * 0.035) * front_normal_x
            return (cx + lx + nx * offset, cy + ly, cz + lz + nz * offset), _v_norm((nx, 0.0, nz))

        front_grid = []
        back_grid = []
        fn_grid = []
        bn_grid = []
        for j in range(y_segs + 1):
            fy = -1.0 + 2.0 * (j / y_segs)
            fr, br, fnr, bnr = [], [], [], []
            for i in range(x_segs + 1):
                fx = -1.0 + 2.0 * (i / x_segs)
                fp, fn = eval_surf(fx, fy, thickness * 0.5)
                bp, bn = eval_surf(fx, fy, -thickness * 0.5)
                fr.append(fp); br.append(bp)
                fnr.append(fn); bnr.append((-bn[0], -bn[1], -bn[2]))
            front_grid.append(fr); back_grid.append(br)
            fn_grid.append(fnr); bn_grid.append(bnr)

        for j in range(y_segs):
            va = v1 - (v1 - v0) * (j / y_segs)
            vb = v1 - (v1 - v0) * ((j + 1) / y_segs)
            for i in range(x_segs):
                ua = u0 + (u1 - u0) * (i / x_segs)
                ub = u0 + (u1 - u0) * ((i + 1) / x_segs)
                # Front face
                self.add_quad(
                    front_grid[j][i], front_grid[j][i + 1], front_grid[j + 1][i + 1], front_grid[j + 1][i],
                    (ua, va, ub, vb),
                    fn_grid[j][i], fn_grid[j][i + 1], fn_grid[j + 1][i + 1], fn_grid[j + 1][i],
                )
                # Back face
                self.add_quad(
                    back_grid[j][i + 1], back_grid[j][i], back_grid[j + 1][i], back_grid[j + 1][i + 1],
                    (ua, va, ub, vb),
                    bn_grid[j][i + 1], bn_grid[j][i], bn_grid[j + 1][i], bn_grid[j + 1][i + 1],
                )
        # Perimeter thickness rim
        edge_uv = (u0 + (u1 - u0) * 0.02, v0 + (v1 - v0) * 0.02, u0 + (u1 - u0) * 0.08, v0 + (v1 - v0) * 0.08)
        for i in range(x_segs):
            self.add_quad(front_grid[0][i + 1], front_grid[0][i], back_grid[0][i], back_grid[0][i + 1], edge_uv)
            self.add_quad(front_grid[y_segs][i], front_grid[y_segs][i + 1], back_grid[y_segs][i + 1], back_grid[y_segs][i], edge_uv)
        for j in range(y_segs):
            self.add_quad(front_grid[j][0], front_grid[j + 1][0], back_grid[j + 1][0], back_grid[j][0], edge_uv)
            self.add_quad(front_grid[j + 1][x_segs], front_grid[j][x_segs], back_grid[j][x_segs], back_grid[j + 1][x_segs], edge_uv)

    def to_dict(self, name, bone, material, position=(0, 0, 0), rotation_deg=(0, 0, 0), scale=(1, 1, 1),
                bone_fallback=3, pulse_emissive=False, condition="", local_bone_space=False):
        d = {
            "name": name,
            "bone": bone,
            "bone_fallback": bone_fallback,
            "flip_winding": False,
            "vertices": self.vertices,
            "normals": self.normals,
            "uv": self.uv,
            "indices": self.indices,
            "material": material,
            "position": list(position),
            "rotation_deg": list(rotation_deg),
            "scale": list(scale),
        }
        if pulse_emissive:
            d["pulse_emissive"] = True
        if condition:
            d["condition"] = condition
        if local_bone_space:
            d["local_bone_space"] = True
        return d


# =============================================================================
# SPARKCORE (燃芯 / TERROR) Bespoke PBR Atlas + Sculpted 3D Gear Meshes
# Atlas Layout (512x512, 4 crisp quadrants):
#   Q1 (0..256, 0..256): Dark gunmetal riveted battle-worn EOD shield & chest/pauldron armor (scratches, soot, silver edge wear, rivets)
#   Q2 (256..512, 0..256): Brushed burnished copper canister + black/yellow 45° hazard bands + riveted copper flanges + pressure gauge dial
#   Q3 (0..256, 256..512): Welded helmet steel + crimson Soviet star emblem + glowing molten-orange goggle visor glass + respirator grille
#   Q4 (256..512, 256..512): Molten furnace core coils + glowing breach launcher interior + corrugated copper hose rings
# =============================================================================

def paint_sparkcore_gear_atlas(out_dir: Path):
    W = 512
    tile = _load_armor_tile("heavy", W)
    tp = tile.load()
    alb = Image.new("RGBA", (W, W), (45, 48, 54, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (160, 120, 0))  # R=spec/metal, G=gloss, B=emissive

    ap, hp, sp = alb.load(), hgt.load(), spm.load()

    # --- Q1 (0..256, 0..256): Battle-worn dark iron riveted shield & armor plate ---
    for y in range(256):
        for x in range(256):
            tr, tg, tb = tp[x, y]
            g_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            # Edge wear & bevel border
            edge_d = min(x, 255 - x, y, 255 - y)
            bevel_hi = 1.28 if edge_d < 14 else (0.76 if edge_d < 20 else 1.0)
            # Lower-right blast soot & rust scorching (matching concept shield wear!)
            soot = max(0.0, 1.0 - math.hypot((x - 175) / 95.0, (y - 185) / 85.0))
            r = int(max(18, min(230, (48 + 46 * g_lum) * bevel_hi + soot * 52)))
            g = int(max(18, min(225, (52 + 46 * g_lum) * bevel_hi + soot * 22)))
            b = int(max(20, min(230, (58 + 48 * g_lum) * bevel_hi - soot * 18)))
            ap[x, y] = (r, g, b, 0)
            hv = int(max(10, min(245, 118 + 38 * g_lum + (26 if edge_d < 14 else (-24 if edge_d < 20 else 0)))))
            hp[x, y] = hv
            sp[x, y] = (int(205 - soot * 90), int(155 - soot * 75), 0)

    ad = ImageDraw.Draw(alb)
    hd = ImageDraw.Draw(hgt)
    sd = ImageDraw.Draw(spm)
    # Recessed viewing slit + armored panel seam on Q1 shield face
    ad.rectangle([58, 44, 198, 60], fill=(16, 18, 22, 0), outline=(120, 128, 138, 0), width=2)
    hd.rectangle([58, 44, 198, 60], fill=40, outline=210, width=2)
    ad.rectangle([66, 48, 190, 56], fill=(255, 132, 28, 0))
    sd.rectangle([66, 48, 190, 56], fill=(90, 210, 210))
    # Horizontal armor reinforcement ribs + metallic scratches
    for ry in (110, 178):
        ad.line([(16, ry), (240, ry)], fill=(28, 30, 35, 0), width=3)
        ad.line([(16, ry + 3), (240, ry + 3)], fill=(116, 122, 132, 0), width=2)
        hd.line([(16, ry), (240, ry)], fill=64, width=3)
        hd.line([(16, ry + 3), (240, ry + 3)], fill=186, width=2)
    # Silver battle scratches on shield
    for sx0, sy0, sx1, sy1 in ((42, 82, 92, 124), (156, 94, 206, 138), (82, 146, 146, 192), (188, 152, 224, 176)):
        ad.line([(sx0, sy0), (sx1, sy1)], fill=(178, 186, 196, 0), width=2)
        hd.line([(sx0, sy0), (sx1, sy1)], fill=72, width=2)
        sd.line([(sx0, sy0), (sx1, sy1)], fill=(245, 220, 0), width=2)
    # Raised perimeter rivets around Q1
    for rx in range(24, 240, 26):
        for ry in (22, 234):
            ad.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=(138, 144, 152, 0), outline=(28, 30, 34, 0))
            hd.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=236)
            sd.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=(235, 195, 0))
    for ry in range(48, 220, 28):
        for rx in (22, 234):
            ad.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=(138, 144, 152, 0), outline=(28, 30, 34, 0))
            hd.ellipse([rx - 4, ry - 4, rx + 4, ry + 4], fill=236)

    # --- Q2 (256..512, 0..256): Burnished Copper Canisters + Hazard Bands + Pressure Gauge ---
    for y in range(256):
        for x in range(256, 512):
            tr, tg, tb = tp[x - 256, y]
            g_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            # Top & bottom hazard bands (y in 44..72 and 184..212)
            if (44 <= y <= 72) or (184 <= y <= 212):
                stripe = ((x + y) // 14) % 2 == 0
                if stripe:
                    ap[x, y] = (232, 182, 28, 0)
                    sp[x, y] = (95, 130, 0)
                else:
                    ap[x, y] = (26, 26, 28, 0)
                    sp[x, y] = (75, 90, 0)
                hp[x, y] = 148 if stripe else 120
            elif 72 < y < 184:
                # Glowing pressurized amber glass chamber with bright horizontal coil bands
                coil_wave = 0.5 + 0.5 * math.sin((y - 72) * 0.42)
                cage = ((x - 256) % 42) < 6
                if cage:
                    ap[x, y] = (62, 54, 48, 0)
                    hp[x, y] = 212
                    sp[x, y] = (210, 150, 0)
                else:
                    r = int(218 + 37 * coil_wave)
                    g = int(78 + 112 * coil_wave)
                    b = int(12 + 38 * coil_wave)
                    ap[x, y] = (r, g, b, 0)
                    hp[x, y] = int(128 + 32 * coil_wave)
                    sp[x, y] = (140, 220, int(185 + 70 * coil_wave))
            else:
                # Burnished heavy copper domes & welded caps
                r = int(max(40, min(255, 146 + 86 * g_lum)))
                g = int(max(24, min(220, 74 + 56 * g_lum)))
                b = int(max(12, min(140, 32 + 28 * g_lum)))
                ap[x, y] = (r, g, b, 0)
                hp[x, y] = int(112 + 48 * g_lum)
                sp[x, y] = (235, 185, 0)
    # Rivet rings on copper caps
    for rx in range(266, 506, 20):
        for ry in (28, 228):
            ad.ellipse([rx - 3, ry - 3, rx + 3, ry + 3], fill=(215, 145, 86, 0), outline=(65, 34, 16, 0))
            hd.ellipse([rx - 3, ry - 3, rx + 3, ry + 3], fill=232)

    # --- Q3 (0..256, 256..512): Welded Helmet Steel (top) + Molten Goggle Visor (bottom-left) + Pressure Gauge (bottom-right) ---
    for y in range(256, 512):
        for x in range(256):
            tr, tg, tb = tp[x, y - 256]
            g_lum = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            ap[x, y] = (int(42 + 48 * g_lum), int(46 + 50 * g_lum), int(52 + 54 * g_lum), 0)
            hp[x, y] = int(116 + 38 * g_lum)
            sp[x, y] = (210, 165, 0)
    # Helmet welded seam + red star emblem centered at (128, 320)
    ad.line([(0, 368), (256, 368)], fill=(24, 26, 30, 0), width=4)
    ad.line([(0, 372), (256, 372)], fill=(124, 130, 140, 0), width=2)
    hd.line([(0, 368), (256, 368)], fill=55, width=4)
    # 5-pointed Soviet Red Star at (128, 314)
    star_pts = []
    for k in range(10):
        ang = -math.pi * 0.5 + k * math.pi / 5.0
        rad = 26 if k % 2 == 0 else 11
        star_pts.append((128 + math.cos(ang) * rad, 314 + math.sin(ang) * rad))
    ad.polygon(star_pts, fill=(198, 32, 26, 0), outline=(235, 175, 110, 0))
    hd.polygon(star_pts, fill=225)
    sd.polygon(star_pts, fill=(170, 175, 45))

    # Molten-orange goggle glass swatch in (16..124, 392..496)
    for y in range(392, 496):
        for x in range(16, 124):
            fx = (x - 70) / 54.0
            fy = (y - 444) / 52.0
            d = min(1.0, math.hypot(fx * 0.85, fy * 1.15))
            hot = (1.0 - d * d)
            glint = max(0.0, 1.0 - abs((fx + fy * 0.7) + 0.35) * 4.5) * 0.55
            r = int(min(255, 225 + 30 * hot + 40 * glint))
            g = int(min(255, 68 + 148 * hot + 75 * glint))
            b = int(min(255, 8 + 48 * (hot ** 2) + 60 * glint))
            ap[x, y] = (r, g, b, 0)
            hp[x, y] = int(155 + 45 * hot)
            sp[x, y] = (180, 245, int(190 + 65 * hot))
    ad.rectangle([16, 392, 124, 496], outline=(42, 46, 52, 0), width=6)

    # Pressure gauge dial swatch in (140..244, 392..496)
    cx_g, cy_g = 192, 444
    ad.ellipse([cx_g - 48, cy_g - 48, cx_g + 48, cy_g + 48], fill=(228, 224, 210, 0), outline=(82, 54, 32, 0), width=7)
    hd.ellipse([cx_g - 48, cy_g - 48, cx_g + 48, cy_g + 48], fill=165, outline=235, width=7)
    sd.ellipse([cx_g - 48, cy_g - 48, cx_g + 48, cy_g + 48], fill=(120, 220, 30))
    for k in range(12):
        ang = -math.pi * 0.85 + k * (math.pi * 1.7 / 11.0)
        p0 = (cx_g + math.cos(ang) * 30, cy_g + math.sin(ang) * 30)
        p1 = (cx_g + math.cos(ang) * 39, cy_g + math.sin(ang) * 39)
        tcol = (210, 42, 24, 0) if k >= 9 else (32, 34, 38, 0)
        ad.line([p0, p1], fill=tcol, width=3)
    ad.line([(cx_g, cy_g), (cx_g + 24, cy_g - 18)], fill=(215, 28, 20, 0), width=4)
    ad.ellipse([cx_g - 6, cy_g - 6, cx_g + 6, cy_g + 6], fill=(42, 44, 48, 0))

    # --- Q4 (256..512, 256..512): Corrugated Copper Hose (left) + Molten Furnace Coil Glow (right) ---
    for y in range(256, 512):
        for x in range(256, 384):
            rib = 0.5 + 0.5 * math.sin(y * 0.55)
            r = int(112 + 106 * rib)
            g = int(52 + 62 * rib)
            b = int(20 + 26 * rib)
            ap[x, y] = (r, g, b, 0)
            hp[x, y] = int(84 + 142 * rib)
            sp[x, y] = (230, 175, 0)
    for y in range(256, 512):
        for x in range(384, 512):
            glow = 0.65 + 0.35 * math.sin((y - 256) * 0.28)
            ap[x, y] = (255, int(118 + 95 * glow), int(18 + 45 * glow), 0)
            hp[x, y] = int(135 + 45 * glow)
            sp[x, y] = (120, 230, 255)

    alb.save(out_dir / "gear_albedo.png")
    height_to_normal(hgt, strength=2.8).save(out_dir / "gear_nrm.png")
    spm.save(out_dir / "gear_spm.png")


def build_sparkcore_gear(out_dir: Path) -> list:
    """Build sculpted, beveled, UV-mapped 3D gear meshes for Sparkcore matching sparkcore-terror-hero-v1.png."""
    paint_sparkcore_gear_atlas(out_dir)

    mat_std = {
        "DiffuseTexture": "gear_albedo.png",
        "NormalMap": "gear_nrm.png",
        "SpecMap": "gear_spm.png",
        "normal_strength": 1.25,
        "emissive_boost": 2.35,
        "emissive_tint": [1.0, 0.85, 0.68],
        "team_blend": 0.0,
        "rim_boost": 0.28,
    }
    UV_IRON = (0.04, 0.04, 0.46, 0.46)
    UV_SHIELD = (0.01, 0.01, 0.49, 0.49)
    UV_CANISTER = (0.51, 0.01, 0.99, 0.49)
    UV_COPPER_CAP = (0.54, 0.02, 0.96, 0.14)
    UV_HELM = (0.04, 0.52, 0.46, 0.72)
    UV_GOGGLE = (0.05, 0.78, 0.22, 0.95)
    UV_GAUGE = (0.28, 0.78, 0.47, 0.96)
    UV_HOSE = (0.52, 0.52, 0.73, 0.98)
    UV_CORE = (0.77, 0.52, 0.98, 0.98)

    gears = []

    # 1. SPINE1: Sleek, Form-Fitting Triple Copper Thermobaric Backpack + Pressure Gauge + Collar Hoses
    # (No bulky external chest/shoulder boxes — breastplate & pauldrons are crisp 1024px normal-mapped UV body art!)
    sp = MeshBuilder()
    # Low-profile riveted dark-iron back harness hugging spine (-X)
    sp.add_beveled_box((-1.85, 1.15, 0.0), (0.85, 4.1, 4.1), bevel=0.16, uv_rect=(0.04, 0.22, 0.24, 0.44))
    # Corrugated copper collar hoses curving cleanly over collarbone
    for side in (-1.0, 1.0):
        hose_pts = [
            (-1.95, 2.95, side * 1.40),
            (-1.05, 3.25, side * 1.72),
            (0.10, 2.80, side * 1.78),
            (1.05, 2.05, side * 1.45),
        ]
        sp.add_tube(hose_pts, radius=0.22, segs=8, uv_rect=UV_HOSE)
    # Compact twin glowing canisters + center burnished copper pressure tank with crisp dial
    can_profile = [
        (0.01, -2.45), (0.72, -2.40), (0.98, -2.10), (1.02, -1.78),
        (0.88, -1.65), (0.88, 1.65), (1.02, 1.78), (0.98, 2.15), (0.68, 2.46), (0.01, 2.52),
    ]
    for side in (-1.0, 1.0):
        cz = side * 1.56
        sp.add_lathe(can_profile, axis="y", center=(-2.75, 1.35, cz), segs=18, uv_rect=UV_CANISTER, cap_ends=False)
        helix = []
        for i in range(41):
            t = i / 40.0
            ang = t * 4.5 * math.tau
            helix.append((-2.75 + math.cos(ang) * 0.92, 1.35 - 1.15 + t * 2.30, cz + math.sin(ang) * 0.92))
        sp.add_tube(helix, radius=0.11, segs=7, uv_rect=UV_CORE)
    mid_prof = [(0.01, -1.95), (0.72, -1.90), (0.86, -1.62), (0.86, 1.72), (0.66, 2.05), (0.01, 2.12)]
    sp.add_lathe(mid_prof, axis="y", center=(-2.82, 1.42, 0.0), segs=16, uv_rect=UV_COPPER_CAP, cap_ends=False)
    sp.add_beveled_box((-3.68, 1.35, 0.0), (0.42, 1.24, 1.24), bevel=0.14, uv_rect=(0.04, 0.22, 0.24, 0.44))
    gx = -3.91
    sp.add_quad(
        (gx, 0.82, -0.52), (gx, 0.82, 0.52), (gx, 1.88, 0.52), (gx, 1.88, -0.52),
        uv_rect=UV_GAUGE, n0=(-1, 0, 0), n1=(-1, 0, 0), n2=(-1, 0, 0), n3=(-1, 0, 0),
    )
    gears.append(sp.to_dict("sparkcore_pack_armor", "SPINE1", mat_std, bone_fallback=3, pulse_emissive=True))

    # 2. LEFT FOREARM (local_bone_space=True): Curved Battle-Worn Dark-Iron Blast Shield facing outward cleanly!
    sh = MeshBuilder()
    sh.add_curved_plate((1.45, -1.05, 0.20), width=4.6, height=6.2, thickness=0.38, bend_angle_deg=42.0,
                        x_segs=10, y_segs=8, taper_bottom=0.78, uv_rect=UV_SHIELD, front_normal_x=1.0)
    gears.append(sh.to_dict(
        "sparkcore_shield", "bone_0cf1939e", mat_std,
        position=(0.35, -0.15, 0.0), rotation_deg=(0.0, 14.0, 90.0), scale=(1.04, 1.04, 1.04),
        bone_fallback=11, local_bone_space=True,
    ))

    # 3. RIGHT HAND (local_bone_space=True): Sculpted Dark-Gunmetal Directional Breach Launcher (+X forward, +Z up!)
    gun = MeshBuilder()
    # Grip seated right inside Sparkcore's palm
    gun.add_beveled_box((0.75, 0.0, -0.45), (1.05, 0.62, 1.65), bevel=0.10, uv_rect=(0.04, 0.22, 0.24, 0.44), ry=0.24)
    # Compact matte gunmetal receiver + copper mid-barrel thermal jacket + glowing orange muzzle bore!
    gun.add_beveled_box((2.15, 0.0, 0.55), (3.85, 1.05, 1.18), bevel=0.16, uv_rect=(0.04, 0.22, 0.24, 0.44))
    gun.add_lathe([(0.01, 0.0), (0.62, 0.0), (0.66, 0.22), (0.66, 1.45), (0.62, 1.65), (0.01, 1.70)],
                  axis="x", center=(3.65, 0.0, 0.62), segs=14, uv_rect=UV_COPPER_CAP)
    gun.add_lathe([(0.01, 0.0), (0.64, 0.0), (0.78, 0.25), (0.84, 0.95), (0.74, 1.12), (0.52, 1.12), (0.01, 0.95)],
                  axis="x", center=(5.25, 0.0, 0.62), segs=16, uv_rect=(0.04, 0.22, 0.24, 0.44))
    gun.add_lathe([(0.01, 0.0), (0.48, 0.04), (0.46, 0.35), (0.01, 0.38)],
                  axis="x", center=(6.12, 0.0, 0.62), segs=12, uv_rect=UV_CORE)
    gears.append(gun.to_dict(
        "sparkcore_launcher", "RIGHTHAND", mat_std,
        position=(0.25, 0.0, 0.0), rotation_deg=(0.0, 0.0, 0.0), scale=(0.92, 0.92, 0.92),
        bone_fallback=8, pulse_emissive=True, local_bone_space=True,
    ))

    return gears


# =============================================================================
# 2. SENTINEL (守望者 / E1) — Polar-Night Shoulder Holo-Wings + Helmet Optic
# =============================================================================

def build_sentinel_gear(out_dir: Path) -> list:
    """Polar-Night Exo-Sentinel 3D gear suite — completely distinct from RA3 Peacekeeper:
    1. HEAD: Tactical angular brow crest + glowing ice-cyan left-eye monocular optic (e1.png)
    2. SPINE1: Sharp angled pearl-titanium exo-shoulder wings (reshapes round Peacekeeper pauldrons!)
       + streamlined polar-reactor spine pack + tall vertical ice-cyan holographic wing shields
    3. LEFT FOREARM (local_bone_space): Translucent hexagonal honeycomb ice-cyan holo-energy buckler
       (replaces Peacekeeper's solid rectangular riot door!)
    4. RIGHTHAND (local_bone_space): Heavy MK-IV Twin-Rail Pulse Assault Machine Gun!"""
    W = 512
    tile = _load_armor_tile("composite", W)
    tp = tile.load()
    alb = Image.new("RGBA", (W, W), (30, 38, 52, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (190, 165, 0))
    ap, hp, sp = alb.load(), hgt.load(), spm.load()
    for y in range(W):
        for x in range(W):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if x < 256 and y < 256:
                # Q1: Matte dark carbon-steel tactical frame
                ap[x, y] = (int(28 + 42 * gl), int(34 + 46 * gl), int(48 + 56 * gl), 0)
                hp[x, y] = int(116 + 48 * gl)
                sp[x, y] = (205, 172, 0)
            elif x >= 256 and y < 256:
                # Q2: Brushed pearl-titanium armor with tactical dark panel line
                stripe = (116 <= y <= 140)
                if stripe:
                    ap[x, y] = (int(184 + 46 * gl), int(146 + 38 * gl), int(64 + 24 * gl), 0)
                    hp[x, y] = 224; sp[x, y] = (236, 204, 0)
                else:
                    ap[x, y] = (int(118 + 64 * gl), int(132 + 66 * gl), int(154 + 68 * gl), 0)
                    hp[x, y] = int(132 + 48 * gl); sp[x, y] = (224, 192, 0)
            elif x < 256 and y >= 256:
                # Q3: Burnished tactical champagne-gold accents & emitter ring
                ap[x, y] = (int(176 + 56 * gl), int(138 + 48 * gl), int(62 + 28 * gl), 0)
                hp[x, y] = int(140 + 48 * gl)
                sp[x, y] = (238, 206, 0)
            else:
                # Q4: Glowing ice-cyan optical lens / pulse rail conduit
                fx = ((x - 256) - 128) / 128.0
                fy = ((y - 256) - 128) / 128.0
                d = min(1.0, math.hypot(fx, fy))
                hot = max(0.0, 1.0 - d * d)
                ap[x, y] = (int(62 + 185 * hot), int(212 + 43 * hot), 255, 0)
                hp[x, y] = int(150 + 55 * hot)
                sp[x, y] = (180, 248, int(195 + 60 * hot))
    alb.save(out_dir / "gear_albedo.png")
    height_to_normal(hgt, strength=2.6).save(out_dir / "gear_nrm.png")
    spm.save(out_dir / "gear_spm.png")

    # Holographic polar-night ice-cyan energy wing pane texture
    holo = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    hpx = holo.load()
    for y in range(256):
        for x in range(256):
            edge = min(x, 255 - x, y, 255 - y)
            scan = 0.72 + 0.28 * math.sin(y * 0.42)
            grad = 0.45 + 0.55 * (1.0 - y / 255.0)
            if edge < 12:
                hpx[x, y] = (160, 248, 255, 232)
            else:
                hpx[x, y] = (46, int(198 * grad + 46), 255, int((92 + 88 * grad) * scan))
    holo.save(out_dir / "holo_wing.png")

    # Translucent Hexagonal Honeycomb Aegis Energy Buckler texture (high-tech silhouette!)
    hex_img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    hxd = ImageDraw.Draw(hex_img)
    cx, cy = 128.0, 128.0
    outer_hex = [(cx + math.cos(k * math.pi / 3.0 - math.pi / 6.0) * 118, cy + math.sin(k * math.pi / 3.0 - math.pi / 6.0) * 118) for k in range(6)]
    mid_hex = [(cx + math.cos(k * math.pi / 3.0 - math.pi / 6.0) * 102, cy + math.sin(k * math.pi / 3.0 - math.pi / 6.0) * 102) for k in range(6)]
    hxd.polygon(outer_hex, fill=(56, 212, 255, 115), outline=(175, 250, 255, 245))
    hxd.line(outer_hex + [outer_hex[0]], fill=(175, 250, 255, 248), width=9)
    hxd.line(mid_hex + [mid_hex[0]], fill=(92, 232, 255, 200), width=4)
    # Honeycomb grid inside hex
    hxp = hex_img.load()
    for y in range(256):
        for x in range(256):
            r0, g0, b0, a0 = hxp[x, y]
            if a0 < 20 or a0 > 220:
                continue
            dx = (x - cx) / 28.0
            dy = (y - cy) / 24.0
            gx = abs((dx % 1.0) - 0.5)
            gy = abs((dy % 1.0) - 0.5)
            cell_edge = max(gx, gy * 0.85 + gx * 0.45)
            if cell_edge > 0.43:
                hxp[x, y] = (140, 244, 255, min(230, a0 + 85))
    # Glowing polar diamond emblem at center
    hxd.polygon([(128, 84), (160, 128), (128, 172), (96, 128)], fill=(155, 246, 255, 195), outline=(225, 254, 255, 245))
    hex_img.save(out_dir / "holo_hex_shield.png")

    mat_metal = {
        "DiffuseTexture": "gear_albedo.png",
        "NormalMap": "gear_nrm.png",
        "SpecMap": "gear_spm.png",
        "normal_strength": 1.20,
        "emissive_boost": 2.4,
        "emissive_tint": [0.75, 0.96, 1.0],
        "team_blend": 0.0,
        "rim_boost": 0.25,
    }
    mat_holo = {
        "DiffuseTexture": "holo_wing.png",
        "alpha_blend": True,
        "albedo": [0.68, 0.96, 1.0, 0.82],
        "emissive_tint": [0.45, 0.92, 1.0],
        "emissive_boost": 2.2,
    }
    mat_hex = {
        "DiffuseTexture": "holo_hex_shield.png",
        "alpha_blend": True,
        "albedo": [0.72, 0.96, 1.0, 0.88],
        "emissive_tint": [0.52, 0.94, 1.0],
        "emissive_boost": 2.4,
    }
    UV_DARK = (0.04, 0.04, 0.46, 0.46)
    UV_TITAN = (0.54, 0.04, 0.96, 0.46)
    UV_GOLD = (0.04, 0.54, 0.46, 0.96)
    UV_LENS = (0.56, 0.56, 0.94, 0.94)

    gears = []
    # 1. HEAD: Sleek left-brow ice-cyan tactical monocular optic (zero blocky flat cap on crown — clean e1.png helmet!)
    opt = MeshBuilder()
    opt.add_beveled_box((1.55, 2.28, -1.15), (1.28, 0.92, 1.05), bevel=0.16, uv_rect=UV_DARK)
    opt.add_beveled_box((1.65, 2.75, -0.65), (0.85, 0.24, 1.35), bevel=0.06, uv_rect=UV_GOLD)
    lens_prof = [(0.01, 0.0), (0.46, 0.04), (0.44, 0.34), (0.01, 0.38)]
    opt.add_lathe(lens_prof, axis="x", center=(2.15, 2.28, -1.15), segs=14, uv_rect=UV_LENS)
    gears.append(opt.to_dict("sentinel_optic", "HEAD", mat_metal, bone_fallback=7, pulse_emissive=True))

    # 2. SPINE1: Sharp Angular Pearl-Titanium Exo-Pauldrons + Low-Profile Chest Hex Reactor Core + Spine Pack + Tall Holo-Wings!
    frm = MeshBuilder()
    pane = MeshBuilder()
    # Flush sculpted hexagonal Polar-Night chest reactor core right on the front sternum (+X)
    frm.add_lathe([(0.01, 0.0), (1.02, 0.0), (1.12, 0.16), (0.94, 0.30), (0.01, 0.30)],
                  axis="x", center=(1.88, 1.72, 0.0), segs=6, uv_rect=UV_GOLD)
    frm.add_lathe([(0.01, 0.0), (0.72, 0.02), (0.68, 0.36), (0.01, 0.38)],
                  axis="x", center=(1.94, 1.72, 0.0), segs=6, uv_rect=UV_LENS)
    # Streamlined angular spine reactor housing with 3 cyan energy cells (replaces plain Peacekeeper back!)
    frm.add_beveled_box((-1.95, 1.40, 0.0), (1.05, 4.2, 2.55), bevel=0.22, uv_rect=UV_DARK)
    frm.add_beveled_box((-2.25, 2.35, 0.0), (0.75, 2.6, 1.85), bevel=0.16, uv_rect=UV_TITAN)
    for gy in (0.65, 1.55, 2.45):
        frm.add_beveled_box((-2.58, gy, 0.0), (0.22, 0.42, 1.15), bevel=0.05, uv_rect=UV_LENS)
    for side in (-1.0, 1.0):
        # Sharp swept-up angular titanium exo-shoulder fin plates (breaks the round Peacekeeper pauldron silhouette!)
        frm.add_beveled_box((0.15, 2.65, side * 3.15), (3.15, 0.56, 2.25), bevel=0.12, uv_rect=UV_TITAN, rx=side * 0.42)
        frm.add_beveled_box((0.25, 3.02, side * 3.55), (2.55, 0.24, 0.45), bevel=0.05, uv_rect=UV_GOLD, rx=side * 0.42)
        # Tall vertical Polar-Night Holographic Prism Wings matching e1.png!
        frm.add_beveled_box((-1.35, 3.15, side * 3.05), (0.54, 1.45, 0.50), bevel=0.08, uv_rect=UV_DARK, rx=side * 0.24)
        frm.add_beveled_box((-1.48, 5.25, side * 3.68), (0.34, 4.45, 0.36), bevel=0.06, uv_rect=UV_TITAN, rx=side * 0.18)
        frm.add_beveled_box((-1.48, 7.38, side * 3.15), (0.34, 0.34, 1.75), bevel=0.06, uv_rect=UV_GOLD, rx=side * 0.18)
        frm.add_beveled_box((-1.48, 3.35, side * 3.15), (0.34, 0.34, 1.75), bevel=0.06, uv_rect=UV_DARK, rx=side * 0.18)
        pane.add_curved_plate((-1.44, 5.36, side * 3.15), width=1.62, height=3.80, thickness=0.12,
                              bend_angle_deg=14.0, x_segs=4, y_segs=4, taper_bottom=0.88, uv_rect=(0.0, 0.0, 1.0, 1.0))
    gears.append(frm.to_dict("sentinel_wing_frames", "SPINE1", mat_metal, bone_fallback=6, pulse_emissive=True))
    gears.append(pane.to_dict("sentinel_wing_holo", "SPINE1", mat_holo, bone_fallback=6))

    # 3. LEFT FOREARM (local_bone_space=True): Compact Arm-Mounted Hexagonal Holo-Shield Emitter + Front-Angled Translucent Hex Buckler!
    emit = MeshBuilder()
    emit.add_beveled_box((1.35, -0.85, 0.0), (2.25, 0.65, 1.35), bevel=0.12, uv_rect=UV_DARK)
    emit.add_lathe([(0.01, 0.0), (0.68, 0.0), (0.76, 0.18), (0.55, 0.34), (0.01, 0.34)],
                   axis="y", center=(1.45, -1.15, 0.0), segs=6, uv_rect=UV_GOLD)
    emit.add_lathe([(0.01, 0.0), (0.42, 0.02), (0.38, 0.38), (0.01, 0.40)],
                   axis="y", center=(1.45, -1.18, 0.0), segs=6, uv_rect=UV_LENS)
    gears.append(emit.to_dict(
        "sentinel_hex_emitter", "bone_0cf1939e", mat_metal,
        position=(0.2, 0.0, 0.0), rotation_deg=(0.0, 0.0, 90.0), scale=(0.95, 0.95, 0.95),
        bone_fallback=14, pulse_emissive=True, local_bone_space=True,
    ))
    hsh = MeshBuilder()
    hsh.add_curved_plate((1.75, -1.85, 0.15), width=6.2, height=6.4, thickness=0.14, bend_angle_deg=28.0,
                         x_segs=8, y_segs=6, taper_bottom=0.92, uv_rect=(0.0, 0.0, 1.0, 1.0), front_normal_x=1.0)
    gears.append(hsh.to_dict(
        "sentinel_hex_holo", "bone_0cf1939e", mat_hex,
        position=(0.35, -0.20, 0.0), rotation_deg=(0.0, -48.0, 90.0), scale=(1.02, 1.02, 1.02),
        bone_fallback=14, local_bone_space=True,
    ))

    # 4. RIGHTHAND (local_bone_space=True): Heavy MK-IV Twin-Rail Polar-Night Pulse Assault Machine Gun!
    car = MeshBuilder()
    car.add_beveled_box((0.75, 0.0, -0.35), (0.98, 0.58, 1.68), bevel=0.08, uv_rect=UV_DARK, ry=0.24)
    car.add_beveled_box((2.35, 0.0, 0.62), (4.85, 0.86, 1.15), bevel=0.14, uv_rect=UV_DARK)
    # Pearl-titanium top receiver shroud + holographic sight box!
    car.add_beveled_box((2.20, 0.0, 1.12), (3.85, 0.72, 0.42), bevel=0.08, uv_rect=UV_TITAN)
    car.add_beveled_box((1.85, 0.0, 1.56), (1.45, 0.56, 0.56), bevel=0.08, uv_rect=UV_DARK)
    car.add_beveled_box((1.95, 0.0, 1.56), (0.95, 0.34, 0.30), bevel=0.04, uv_rect=UV_LENS)
    car.add_beveled_box((-0.95, 0.0, 0.46), (2.35, 0.68, 0.96), bevel=0.10, uv_rect=UV_DARK)
    # Twin extended pulse rails with glowing ice-cyan induction strips
    for sz in (0.36, 0.92):
        car.add_beveled_box((5.65, 0.0, sz), (3.35, 0.56, 0.32), bevel=0.06, uv_rect=UV_TITAN)
    for sy in (-0.36, 0.36):
        car.add_beveled_box((5.15, sy, 0.64), (3.45, 0.10, 0.24), bevel=0.02, uv_rect=UV_LENS)
    # Compact under-slung tactical drum magazine (classic GI heavy MG homage!)
    car.add_lathe([(0.01, -0.65), (0.86, -0.65), (0.92, -0.45), (0.92, 0.45), (0.86, 0.65), (0.01, 0.65)],
                  axis="y", center=(3.05, 0.0, -0.42), segs=16, uv_rect=UV_DARK)
    car.add_lathe([(0.01, -0.68), (0.42, -0.68), (0.42, 0.68), (0.01, 0.68)],
                  axis="y", center=(3.05, 0.0, -0.42), segs=12, uv_rect=UV_GOLD)
    gears.append(car.to_dict(
        "sentinel_carbine", "RIGHTHAND", mat_metal,
        position=(0.25, 0.0, 0.0), rotation_deg=(0.0, 0.0, 0.0), scale=(0.94, 0.94, 0.94),
        bone_fallback=11, pulse_emissive=True, local_bone_space=True,
    ))
    return gears


# =============================================================================
# 3. EMBER (炉火 / E2) — Twin Shoulder Cast-Iron Grated Molten Furnaces (matching e2.png!)
# =============================================================================

def build_ember_gear(out_dir: Path) -> list:
    W = 512
    tile = _load_armor_tile("heavy", W)
    tp = tile.load()
    alb = Image.new("RGBA", (W, W), (68, 44, 30, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (210, 155, 0))
    ap, hp, sp = alb.load(), hgt.load(), spm.load()
    for y in range(W):
        for x in range(W):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if x < 256:
                # Forged weathered copper-iron furnace casing
                ap[x, y] = (int(96 + 88 * gl), int(52 + 48 * gl), int(28 + 26 * gl), 0)
                hp[x, y] = int(112 + 52 * gl)
                sp[x, y] = (225, 165, 0)
            else:
                # Incandescent molten furnace core behind vertical cast-iron grate bars
                bar = ((x - 256) % 32) < 10
                if bar:
                    ap[x, y] = (int(44 + 26 * gl), int(38 + 22 * gl), int(34 + 20 * gl), 0)
                    hp[x, y] = 225
                    sp[x, y] = (195, 130, 0)
                else:
                    fy = 1.0 - abs(y - 256) / 256.0
                    ap[x, y] = (255, int(92 + 135 * fy), int(14 + 52 * (fy ** 2)), 0)
                    hp[x, y] = int(95 + 35 * fy)
                    sp[x, y] = (120, 220, int(195 + 60 * fy))
    ad = ImageDraw.Draw(alb)
    hd = ImageDraw.Draw(hgt)
    for rx in range(16, 248, 28):
        for ry in (36, 476):
            ad.ellipse([rx - 5, ry - 5, rx + 5, ry + 5], fill=(176, 118, 66, 0), outline=(42, 22, 12, 0))
            hd.ellipse([rx - 5, ry - 5, rx + 5, ry + 5], fill=236)
    alb.save(out_dir / "gear_albedo.png")
    height_to_normal(hgt, strength=2.8).save(out_dir / "gear_nrm.png")
    spm.save(out_dir / "gear_spm.png")

    mat_furn = {
        "DiffuseTexture": "gear_albedo.png",
        "NormalMap": "gear_nrm.png",
        "SpecMap": "gear_spm.png",
        "normal_strength": 1.3,
        "emissive_boost": 2.65,
        "emissive_tint": [1.0, 0.80, 0.52],
        "team_blend": 0.0,
        "rim_boost": 0.30,
    }
    UV_COP = (0.04, 0.04, 0.46, 0.96)
    UV_GRATE = (0.52, 0.06, 0.98, 0.94)

    fb = MeshBuilder()
    # Compact dark-copper spinal frame + Twin shoulder-rising grated molten furnace stacks (no bulky front/shoulder blocks!)
    fb.add_beveled_box((-1.95, 1.45, 0.0), (0.85, 3.2, 3.8), bevel=0.16, uv_rect=UV_COP)
    stack_prof = [
        (0.01, -1.75), (1.16, -1.68), (1.30, -1.35), (1.08, -1.22),
        (1.08, 1.05), (1.34, 1.24), (1.22, 1.56), (0.94, 1.72), (0.01, 1.78),
    ]
    for side in (-1.0, 1.0):
        cz = side * 2.18
        fb.add_lathe([(1.06, -1.20), (1.06, 1.04)], axis="y", center=(-2.45, 2.55, cz), segs=18, uv_rect=UV_GRATE, cap_ends=False)
        fb.add_lathe(stack_prof[:4], axis="y", center=(-2.45, 2.55, cz), segs=18, uv_rect=UV_COP, cap_ends=False)
        fb.add_lathe(stack_prof[5:], axis="y", center=(-2.45, 2.55, cz), segs=18, uv_rect=UV_COP, cap_ends=False)
        for k in range(6):
            ang = k * (math.tau / 6.0)
            rx = -2.45 + math.cos(ang) * 1.15
            rz = cz + math.sin(ang) * 1.15
            fb.add_beveled_box((rx, 2.48, rz), (0.22, 2.30, 0.22), bevel=0.04, uv_rect=UV_COP, ry=-ang)
    gears = [fb.to_dict("ember_twin_furnaces", "SPINE1", mat_furn, bone_fallback=3, pulse_emissive=True)]

    # --- Conditional 3D Golden Dragon-Scale Bastion Carapace (金鳞战垒, visible only when prone via W!) ---
    gs_alb = Image.new("RGBA", (W, W), (195, 138, 42, 0))
    gs_hgt = Image.new("L", (W, W), 128)
    gs_spm = Image.new("RGB", (W, W), (228, 178, 0))
    gap, ghp, gsp = gs_alb.load(), gs_hgt.load(), gs_spm.load()
    for y in range(W):
        for x in range(W):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if x < 256:
                # Overlapping forged dragon-scale armor plates (金鳞甲片) with bronze grooves & warm molten seam glow
                row_h = 34.0
                col_w = 42.0
                row = int(y // row_h)
                fy = (y % row_h) / row_h
                ox = (x + (col_w * 0.5 if row % 2 else 0.0)) % col_w
                fx = (ox / col_w) * 2.0 - 1.0  # -1..1
                # Shield-like pointed dragon scale profile
                arch = fy + 0.36 * (fx * fx)
                if arch > 0.94:
                    # Deep glowing ember seam between overlapping scales
                    gap[x, y] = (255, 152, 34, 0)
                    ghp[x, y] = 36
                    gsp[x, y] = (140, 210, 175)
                elif arch > 0.84:
                    # Dark burnished copper recessed bevel
                    gap[x, y] = (int(94 + 42 * gl), int(54 + 26 * gl), int(22 + 12 * gl), 0)
                    ghp[x, y] = 88
                    gsp[x, y] = (210, 145, 0)
                else:
                    # Raised forged gold scale face with central ridge
                    ridge = max(0.0, 1.0 - abs(fx) * 1.45) * 0.24
                    crown = (1.0 - fy * 0.35) * 0.18
                    lum = 0.78 + 0.32 * gl + ridge + crown
                    gap[x, y] = (
                        int(min(255, max(90, 212 * lum))),
                        int(min(238, max(58, 152 * lum))),
                        int(min(130, max(20, 44 * lum))),
                        0,
                    )
                    ghp[x, y] = int(min(248, max(95, 145 + 65 * ridge + 42 * crown + 22 * gl)))
                    gsp[x, y] = (242, int(172 + 46 * ridge), 0)
            else:
                # Right half: Forged dark-bronze dorsal spine frame with glowing molten-gold center channel
                dx = abs((x - 256) - 128)
                if dx < 22:
                    core = 1.0 - dx / 22.0
                    gap[x, y] = (255, int(175 + 72 * core), int(48 + 90 * core), 0)
                    ghp[x, y] = 190
                    gsp[x, y] = (145, 225, int(185 + 70 * core))
                elif dx < 46:
                    gap[x, y] = (int(196 + 44 * gl), int(138 + 38 * gl), int(42 + 18 * gl), 0)
                    ghp[x, y] = 232
                    gsp[x, y] = (244, 196, 0)
                else:
                    gap[x, y] = (int(78 + 56 * gl), int(48 + 34 * gl), int(26 + 20 * gl), 0)
                    ghp[x, y] = int(118 + 46 * gl)
                    gsp[x, y] = (218, 156, 0)
    gs_alb.save(out_dir / "gold_scale_albedo.png")
    height_to_normal(gs_hgt, strength=3.0).save(out_dir / "gold_scale_nrm.png")
    gs_spm.save(out_dir / "gold_scale_spm.png")

    mat_scales = {
        "DiffuseTexture": "gold_scale_albedo.png",
        "NormalMap": "gold_scale_nrm.png",
        "SpecMap": "gold_scale_spm.png",
        "normal_strength": 1.35,
        "emissive_boost": 2.35,
        "emissive_tint": [1.0, 0.82, 0.42],
        "team_blend": 0.0,
        "rim_boost": 0.34,
    }
    UV_SCALE = (0.02, 0.02, 0.48, 0.98)
    UV_SPINE = (0.52, 0.04, 0.98, 0.96)

    sc = MeshBuilder()
    # 3 tightly contoured overlapping golden dragon-scale plates hugging the upper/mid/lower back when prone
    # (-X faces skyward when prone; progressively tucking lower plates toward +X eliminates tail gap when torso arches up!)
    sc.add_curved_plate((-2.50, 2.72, 0.0), width=2.65, height=2.05, thickness=0.32,
                        bend_angle_deg=40.0, x_segs=8, y_segs=6, taper_bottom=0.92,
                        uv_rect=UV_SCALE, front_normal_x=-1.0)
    sc.add_curved_plate((-2.62, 0.72, 0.0), width=6.1, height=2.55, thickness=0.38,
                        bend_angle_deg=70.0, x_segs=10, y_segs=6, taper_bottom=0.92,
                        uv_rect=UV_SCALE, front_normal_x=-1.0)
    sc.add_curved_plate((-2.32, -1.22, 0.0), width=6.3, height=2.55, thickness=0.38,
                        bend_angle_deg=78.0, x_segs=10, y_segs=6, taper_bottom=0.80,
                        uv_rect=UV_SCALE, front_normal_x=-1.0)
    sc.add_curved_plate((-1.68, -2.55, 0.0), width=4.6, height=1.75, thickness=0.32,
                        bend_angle_deg=68.0, x_segs=8, y_segs=5, taper_bottom=0.70,
                        uv_rect=UV_SCALE, front_normal_x=-1.0)
    # Articulated molten-gold dorsal crest segments hugging the spine curve
    for cy, cw, ch, cx in (
        (2.65, 0.80, 1.45, -2.84),
        (0.92, 0.98, 1.65, -2.98),
        (-0.82, 1.02, 1.65, -2.72),
        (-2.15, 0.82, 1.30, -2.14),
    ):
        sc.add_beveled_box((cx, cy, 0.0), (0.50, ch, cw), bevel=0.11, uv_rect=UV_SPINE)
    # Compact contoured flank bastion guards hugging ribs (no floating outer wings)
    for side in (-1.0, 1.0):
        sc.add_beveled_box((-1.85, -0.25, side * 2.95), (0.38, 3.05, 1.25), bevel=0.09,
                           uv_rect=UV_SCALE, rx=side * 0.56, ry=side * 0.28)
        sc.add_beveled_box((-2.02, -0.25, side * 3.12), (0.24, 2.65, 0.30), bevel=0.05,
                           uv_rect=UV_SPINE, rx=side * 0.56, ry=side * 0.28)
    gears.append(sc.to_dict(
        "ember_gold_scales", "SPINE1", mat_scales,
        bone_fallback=3, pulse_emissive=True, condition="ember_prone",
    ))
    return gears


# =============================================================================
# 4. TANYA (谭雅 / TANY) — Triple 00:30 Digital C4 Hip Pack + Holo Eye Visor + Cyber Shoulder Guards
# =============================================================================

def build_tanya_gear(out_dir: Path) -> list:
    """Sculpted high-detail 3D gear for Tanya · Neon Breaker matching tanya-neon-breaker-v1.png:
    - Hand-locked Dual Cyber Pistols (RIGHTHAND cyan rail + LEFTHAND magenta rail) in local_bone_space
      so both pistols stay locked into her palms across idle/run/attack/die with ZERO detachment!
    - Sleek gunmetal triple 00:30 digital C4 hip pack on lower back
    - Low-profile carbon-black tactical shoulder guards & translucent cyan holo eye visor.
    """
    W = 512
    tile = _load_armor_tile("composite", W)
    tp = tile.load()
    alb = Image.new("RGBA", (W, W), (28, 30, 36, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (185, 165, 0))
    ap, hp, sp = alb.load(), hgt.load(), spm.load()
    for y in range(W):
        for x in range(W):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if x < 256 and y < 256:
                # Deep matte carbon-titanium armor / pistol lower frame & grip
                ap[x, y] = (int(22 + 28 * gl), int(24 + 30 * gl), int(30 + 34 * gl), 0)
                hp[x, y] = int(118 + 38 * gl)
                sp[x, y] = (188, 162, 0)
            elif x < 256 and y >= 256:
                # Brushed champagne-silver titanium pistol slide (matching concept art dual pistols!)
                ap[x, y] = (int(116 + 72 * gl), int(112 + 68 * gl), int(116 + 68 * gl), 0)
                hp[x, y] = int(126 + 44 * gl)
                sp[x, y] = (238, 212, 0)
            else:
                # Deep gunmetal housing for C4 & rear mounts
                ap[x, y] = (int(28 + 34 * gl), int(30 + 36 * gl), int(36 + 40 * gl), 0)
                hp[x, y] = int(118 + 42 * gl)
                sp[x, y] = (196, 172, 0)
    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)

    # Top-right quadrant (256..512, 0..256): Gunmetal C4 Breaching Charge with crisp "00:30" magenta LED readout!
    ad.rectangle([268, 18, 498, 238], fill=(44, 48, 56, 0), outline=(124, 130, 142, 0), width=6)
    hd.rectangle([268, 18, 498, 238], fill=168, outline=228, width=6)
    ad.rectangle([310, 66, 456, 178], fill=(12, 12, 18, 0), outline=(88, 92, 104, 0), width=4)
    hd.rectangle([310, 66, 456, 178], fill=68, outline=196, width=4)
    for bx in (282, 472):
        ad.rectangle([bx, 70, bx + 14, 174], fill=(255, 36, 142, 0))
        sd.rectangle([bx, 70, bx + 14, 174], fill=(140, 230, 255))

    def seg_rect(x0, y0, x1, y1):
        ad.rectangle([x0, y0, x1, y1], fill=(255, 48, 152, 0))
        sd.rectangle([x0, y0, x1, y1], fill=(150, 240, 255))

    for dx in (322, 350):
        seg_rect(dx, 92, dx + 20, 99); seg_rect(dx, 142, dx + 20, 149)
        seg_rect(dx, 92, dx + 6, 149); seg_rect(dx + 14, 92, dx + 20, 149)
    seg_rect(378, 108, 384, 115); seg_rect(378, 130, 384, 137)
    seg_rect(392, 92, 412, 99); seg_rect(392, 117, 412, 124); seg_rect(392, 142, 412, 149); seg_rect(406, 92, 412, 149)
    seg_rect(420, 92, 440, 99); seg_rect(420, 142, 440, 149); seg_rect(420, 92, 426, 149); seg_rect(434, 92, 440, 149)

    # Bottom-right quadrant (256..512, 256..512): Pure glowing Neon Cyan swatch (top) & Neon Magenta swatch (bottom)
    ad.rectangle([264, 264, 504, 380], fill=(32, 242, 255, 0))
    sd.rectangle([264, 264, 504, 380], fill=(160, 248, 255))
    ad.rectangle([264, 392, 504, 504], fill=(255, 36, 148, 0))
    sd.rectangle([264, 392, 504, 504], fill=(160, 248, 255))

    alb.save(out_dir / "gear_albedo.png")
    height_to_normal(hgt, strength=2.4).save(out_dir / "gear_nrm.png")
    spm.save(out_dir / "gear_spm.png")

    visor = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    vd = ImageDraw.Draw(visor)
    vd.rounded_rectangle([8, 20, 120, 108], radius=16, fill=(32, 235, 255, 135), outline=(180, 252, 255, 245), width=5)
    vd.ellipse([44, 44, 84, 84], outline=(210, 255, 255, 235), width=3)
    vd.line([(20, 64), (108, 64)], fill=(160, 250, 255, 190), width=2)
    visor.save(out_dir / "tanya_visor.png")

    mat_c4 = {
        "DiffuseTexture": "gear_albedo.png",
        "NormalMap": "gear_nrm.png",
        "SpecMap": "gear_spm.png",
        "normal_strength": 1.2,
        "emissive_boost": 2.35,
        "emissive_tint": [1.0, 0.96, 1.0],
        "team_blend": 0.0,
        "rim_boost": 0.24,
    }
    mat_visor = {
        "DiffuseTexture": "tanya_visor.png",
        "alpha_blend": True,
        "albedo": [0.78, 0.98, 1.0, 0.85],
        "emissive_tint": [0.35, 0.95, 1.0],
        "emissive_boost": 2.2,
    }

    UV_DARK = (0.04, 0.04, 0.44, 0.44)
    UV_SLIDE = (0.04, 0.54, 0.44, 0.94)
    UV_CYAN = (0.54, 0.54, 0.94, 0.72)
    UV_MAG = (0.54, 0.79, 0.94, 0.96)

    def make_cyber_pistol(rail_uv):
        """Build sculpted cyber pistol in local hand bone space:
        +X = muzzle forward, +Z = top slide up, Y = thin lateral thickness, grip seated right in palm at (0.8, 0, -0.3)!"""
        p = MeshBuilder()
        # Angled ergonomic matte-black grip sitting directly inside Tanya's clenched palm!
        p.add_beveled_box((0.75, 0.0, -0.35), (1.05, 0.54, 1.75), bevel=0.09, uv_rect=UV_DARK, ry=0.26)
        # Extended magazine baseplate
        p.add_beveled_box((0.48, 0.0, -1.25), (1.12, 0.58, 0.30), bevel=0.05, uv_rect=UV_SLIDE, ry=0.26)
        # Matte-black lower receiver & picatinny under-rail extending forward along +X
        p.add_beveled_box((2.05, 0.0, 0.42), (3.55, 0.58, 0.54), bevel=0.08, uv_rect=UV_DARK)
        # Trigger guard loop
        p.add_beveled_box((1.55, 0.0, -0.05), (0.85, 0.28, 0.42), bevel=0.05, uv_rect=UV_DARK)
        # Brushed champagne-silver titanium upper slide with beveled top crown & muzzle compensator!
        p.add_beveled_box((2.15, 0.0, 0.86), (3.85, 0.64, 0.56), bevel=0.11, uv_rect=UV_SLIDE)
        # Muzzle brake & protruding barrel bore tip
        p.add_lathe([(0.01, 0.0), (0.22, 0.02), (0.22, 0.45), (0.01, 0.48)], axis="x", center=(4.05, 0.0, 0.84), segs=10, uv_rect=UV_DARK)
        # Rear iron sights
        p.add_beveled_box((0.45, 0.0, 1.20), (0.36, 0.52, 0.20), bevel=0.04, uv_rect=UV_DARK)
        # Twin glowing neon side strips embedded cleanly along left/right flanks of slide!
        for sy in (-0.33, 0.33):
            p.add_beveled_box((2.35, sy, 0.68), (2.55, 0.08, 0.16), bevel=0.02, uv_rect=rail_uv)
        return p

    gears = []
    # 1. RIGHTHAND (local_bone_space=True): Sculpted Cyber Pistol with Cyan Neon Strip!
    gears.append(make_cyber_pistol(UV_CYAN).to_dict(
        "tanya_pistol_right", "RIGHTHAND", mat_c4,
        position=(0.15, 0.0, 0.0), rotation_deg=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0),
        bone_fallback=14, pulse_emissive=True, local_bone_space=True,
    ))
    # 2. LEFTHAND (local_bone_space=True): Sculpted Cyber Pistol with Magenta Neon Strip!
    gears.append(make_cyber_pistol(UV_MAG).to_dict(
        "tanya_pistol_left", "LEFTHAND", mat_c4,
        position=(0.15, 0.0, 0.0), rotation_deg=(0.0, 0.0, 0.0), scale=(1.0, 1.0, 1.0),
        bone_fallback=10, pulse_emissive=True, local_bone_space=True,
    ))

    # 3. HIPS: Triple 00:30 C4 charges clipped neatly across Tanya's lower back belt (gunmetal + sharp magenta readout!)
    c4 = MeshBuilder()
    for side in (-1.0, 0.0, 1.0):
        cz = side * 1.38
        c4.add_beveled_box((-1.82, 0.55, cz), (0.76, 1.36, 1.18), bevel=0.12, uv_rect=UV_DARK)
        c4.add_quad(
            (-2.22, -0.02, cz - 0.50), (-2.22, -0.02, cz + 0.50),
            (-2.22, 1.12, cz + 0.50), (-2.22, 1.12, cz - 0.50),
            uv_rect=(0.52, 0.04, 0.98, 0.46), n0=(-1, 0, 0), n1=(-1, 0, 0), n2=(-1, 0, 0), n3=(-1, 0, 0),
        )
    gears.append(c4.to_dict("tanya_c4_belt", "HIPS", mat_c4, bone_fallback=3, pulse_emissive=True))

    # 4. SPINE1: Sleek low-profile matte-carbon cyber shoulder guards + slim neon spine strip
    sh = MeshBuilder()
    for side in (-1.0, 1.0):
        sh.add_beveled_box((0.05, 1.88, side * 2.28), (1.35, 0.36, 0.96), bevel=0.09, uv_rect=UV_DARK, rx=side * 0.44)
        sh.add_beveled_box((0.05, 1.72, side * 2.72), (1.15, 0.14, 0.12), bevel=0.02, uv_rect=UV_MAG, rx=side * 0.44)
    sh.add_beveled_box((-1.48, 1.05, 0.0), (0.28, 2.25, 0.78), bevel=0.06, uv_rect=UV_DARK)
    sh.add_beveled_box((-1.64, 1.05, 0.0), (0.08, 1.55, 0.18), bevel=0.02, uv_rect=UV_CYAN)
    gears.append(sh.to_dict("tanya_cyber_pauldrons", "SPINE1", mat_c4, bone_fallback=5, pulse_emissive=True))

    # 5. HEAD: Right-eye translucent cyan holographic targeting visor
    vs = MeshBuilder()
    vs.add_curved_plate((1.72, 1.35, 0.60), width=1.12, height=0.72, thickness=0.08,
                        bend_angle_deg=28.0, x_segs=4, y_segs=2, taper_bottom=0.95, uv_rect=(0.0, 0.0, 1.0, 1.0))
    gears.append(vs.to_dict("tanya_holo_visor", "HEAD", mat_visor, bone_fallback=6))
    return gears


# =============================================================================
# 5. BORIS (鲍里斯 / BORIS) — Crimson Red-Star Beret + Field Radio Pack + MiG Holo Watch + Native RA3 AK47!
# =============================================================================

def build_boris_gear(out_dir: Path, ak47_mesh: dict = None) -> list:
    W = 512
    tile = _load_armor_tile("heavy", W)
    tp = tile.load()
    alb = Image.new("RGBA", (W, W), (44, 46, 52, 0))
    hgt = Image.new("L", (W, W), 128)
    spm = Image.new("RGB", (W, W), (160, 120, 0))
    ap, hp, sp = alb.load(), hgt.load(), spm.load()
    for y in range(W):
        for x in range(W):
            tr, tg, tb = tp[x, y]
            gl = (tr * 0.3 + tg * 0.59 + tb * 0.11) / 255.0
            if x < 256 and y < 256:
                # Crimson wool Soviet beret fabric with rich felt grain
                ap[x, y] = (int(156 + 62 * gl), int(22 + 18 * gl), int(24 + 16 * gl), 0)
                hp[x, y] = int(118 + 30 * gl)
                sp[x, y] = (48, 52, 0)
            elif x >= 256 and y < 256:
                # Brushed gold star emblem
                ap[x, y] = (int(210 + 45 * gl), int(165 + 45 * gl), int(48 + 32 * gl), 0)
                hp[x, y] = int(148 + 44 * gl)
                sp[x, y] = (240, 210, 0)
            else:
                # Deep matte tactical-black rifle polymer & dark-phosphate gunmetal (never pale grey!)
                ap[x, y] = (int(14 + 14 * gl), int(16 + 16 * gl), int(20 + 18 * gl), 0)
                hp[x, y] = int(116 + 46 * gl)
                sp[x, y] = (118, 95, 0)
    ad, hd, sd = ImageDraw.Draw(alb), ImageDraw.Draw(hgt), ImageDraw.Draw(spm)
    # Red glowing radio LED & red-dot rail highlight in bottom-right
    ad.rectangle([390, 380, 480, 440], fill=(255, 52, 34, 0))
    sd.rectangle([390, 380, 480, 440], fill=(140, 230, 255))
    alb.save(out_dir / "gear_albedo.png")
    height_to_normal(hgt, strength=2.4).save(out_dir / "gear_nrm.png")
    spm.save(out_dir / "gear_spm.png")

    # Holographic red MiG airstrike wrist display matching boris-red-surf-v1.png!
    holo = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    hdraw = ImageDraw.Draw(holo)
    hdraw.rounded_rectangle([12, 30, 244, 226], radius=14, fill=(220, 42, 28, 72), outline=(255, 118, 92, 245), width=6)
    # Crisp MiG fighter jet silhouette inside holo screen
    mig_pts = [
        (128, 60), (140, 96), (208, 134), (208, 152), (140, 144),
        (138, 174), (164, 192), (164, 202), (128, 192), (92, 202),
        (92, 192), (118, 174), (116, 144), (48, 152), (48, 134), (116, 96),
    ]
    hdraw.polygon(mig_pts, fill=(255, 142, 108, 220), outline=(255, 228, 190, 255))
    holo.save(out_dir / "boris_mig_holo.png")

    mat_std = {
        "DiffuseTexture": "gear_albedo.png",
        "NormalMap": "gear_nrm.png",
        "SpecMap": "gear_spm.png",
        "normal_strength": 1.2,
        "emissive_boost": 2.4,
        "emissive_tint": [1.0, 0.72, 0.56],
        "team_blend": 0.0,
        "rim_boost": 0.25,
    }
    mat_holo = {
        "DiffuseTexture": "boris_mig_holo.png",
        "alpha_blend": True,
        "albedo": [1.0, 0.72, 0.58, 0.88],
        "emissive_tint": [1.0, 0.36, 0.22],
        "emissive_boost": 2.3,
    }
    UV_BERET = (0.04, 0.04, 0.46, 0.46)
    UV_GOLD = (0.54, 0.04, 0.96, 0.46)
    UV_GUN = (0.04, 0.54, 0.68, 0.96)
    UV_REDLED = (0.78, 0.76, 0.92, 0.85)

    gears = []
    # 1. HEAD: Tilted Crimson Soviet Beret + Gold Star Badge + Tactical Comm Headset!
    br = MeshBuilder()
    beret_prof = [
        (1.86, 2.05), (2.28, 2.35), (2.42, 2.75), (2.15, 3.22),
        (1.48, 3.52), (0.68, 3.62), (0.01, 3.65),
    ]
    br.add_lathe(beret_prof, axis="y", center=(-0.12, 0.0, 0.18), segs=20, uv_rect=UV_BERET, cap_ends=False)
    # Dark leather beret band + raised gold star emblem at brow
    br.add_lathe([(1.92, 1.92), (1.96, 2.16)], axis="y", center=(-0.08, 0.0, 0.06), segs=20, uv_rect=UV_GUN, cap_ends=False)
    br.add_beveled_box((2.18, 2.58, 0.35), (0.28, 0.68, 0.68), bevel=0.08, uv_rect=UV_GOLD, rx=0.78)
    # Right-ear tactical comm mic
    br.add_beveled_box((0.25, 1.15, 1.88), (0.65, 0.78, 0.38), bevel=0.08, uv_rect=UV_GUN)
    gears.append(br.to_dict("boris_beret", "HEAD", mat_std, rotation_deg=(12.0, 0.0, -8.0), bone_fallback=4))

    # 2. SPINE1: Compact Diagonal Matte-Black Field Radio Pack + Whip Antenna hugging upper back!
    rad = MeshBuilder()
    rad.add_beveled_box((-1.78, 1.15, 0.95), (0.95, 2.35, 1.45), bevel=0.14, uv_rect=UV_GUN, rx=-0.16)
    rad.add_beveled_box((-2.28, 1.75, 0.95), (0.14, 0.36, 0.44), bevel=0.03, uv_rect=UV_REDLED)
    ant_prof = [(0.13, 0.0), (0.10, 1.4), (0.06, 3.8), (0.01, 3.9)]
    rad.add_lathe(ant_prof, axis="y", center=(-1.78, 2.35, 1.28), segs=8, uv_rect=UV_GUN)
    gears.append(rad.to_dict("boris_radio_pack", "SPINE1", mat_std, bone_fallback=3, pulse_emissive=True))

    # 3. LEFTHAND (local_bone_space=True): Tactical Wrist Watch + Floating Red MiG Hologram!
    wt = MeshBuilder()
    wt.add_beveled_box((0.25, 0.0, 0.0), (0.85, 0.78, 0.85), bevel=0.09, uv_rect=UV_GUN)
    wt.add_beveled_box((0.25, 0.0, 0.46), (0.58, 0.58, 0.12), bevel=0.03, uv_rect=UV_REDLED)
    gears.append(wt.to_dict("boris_watch", "LEFTHAND", mat_std, bone_fallback=12, pulse_emissive=True, local_bone_space=True))
    hl = MeshBuilder()
    hl.add_curved_plate((0.55, -0.25, 1.75), width=2.25, height=1.70, thickness=0.07,
                        bend_angle_deg=14.0, x_segs=4, y_segs=2, taper_bottom=1.0, uv_rect=(0.0, 0.0, 1.0, 1.0))
    gears.append(hl.to_dict("boris_mig_holo", "LEFTHAND", mat_holo, rotation_deg=(0.0, 25.0, 0.0), bone_fallback=12, local_bone_space=True))

    # 4. RIGHTHAND (local_bone_space=True): Deep Matte Gunmetal Tactical Red-Dot Assault Carbine (+X forward, +Z up!)
    rf = MeshBuilder()
    rf.add_beveled_box((0.75, 0.0, -0.35), (0.95, 0.56, 1.65), bevel=0.08, uv_rect=UV_GUN, ry=0.24)
    rf.add_beveled_box((2.15, 0.0, 0.55), (4.6, 0.72, 0.96), bevel=0.12, uv_rect=UV_GUN)
    rf.add_beveled_box((-0.95, 0.0, 0.40), (2.3, 0.62, 0.88), bevel=0.10, uv_rect=UV_GUN)
    rf.add_beveled_box((5.25, 0.0, 0.58), (3.0, 0.64, 0.74), bevel=0.08, uv_rect=UV_GUN)
    rf.add_lathe([(0.01, 0.0), (0.24, 0.0), (0.24, 2.2), (0.32, 2.45), (0.01, 2.65)],
                 axis="x", center=(6.75, 0.0, 0.62), segs=12, uv_rect=UV_GUN)
    rf.add_lathe([(0.01, 0.0), (0.32, 0.04), (0.32, 1.75), (0.36, 1.92), (0.01, 1.98)],
                 axis="x", center=(1.85, 0.0, 1.32), segs=12, uv_rect=UV_GUN)
    rf.add_beveled_box((2.95, 0.0, -0.62), (0.85, 0.54, 1.95), bevel=0.08, uv_rect=UV_GUN, ry=-0.24)
    for sy in (-0.36, 0.36):
        rf.add_beveled_box((4.65, sy, 0.60), (1.35, 0.08, 0.16), bevel=0.02, uv_rect=UV_REDLED)
    gears.append(rf.to_dict(
        "boris_tactical_rifle", "RIGHTHAND", mat_std,
        position=(0.25, 0.0, 0.0), rotation_deg=(0.0, 0.0, 0.0), scale=(0.90, 0.90, 0.90),
        bone_fallback=8, pulse_emissive=True, local_bone_space=True,
    ))
    return gears

