"""Procedural PBR material atlas for the building kit (no downloaded textures, CC0 by construction).

Atlas: 2048 x 2560, 4 x 5 regions of 512 px. Each region is one surface material, seamless, and stands for
4 x 4 metres (128 px/m). Modules in Blender are UV-mapped by box projection in metres into their region
(see kit.py REGION), so all opaque parts of a building kit share one texture set and one draw call.

Outputs <out>/atlas_albedo.png (sRGB), atlas_normal.png (OpenGL +Y), atlas_orm.png (R occlusion,
G roughness, B metallic).

    python3 tools/bldkit/atlas.py assets/bldkit
"""
import os
import sys

import numpy as np
from PIL import Image

R = 512          # region size in px
M = 128.0        # px per metre
rng = np.random.default_rng(1966)   # the year of the Tashkent earthquake: panel blocks came after it

fy = np.fft.fftfreq(R)[:, None]
fx = np.fft.fftfreq(R)[None, :]
FR = np.sqrt(fx * fx + fy * fy) + 1e-6
YY, XX = np.mgrid[0:R, 0:R].astype(np.float32)


def noise(beta=2.0, lo=0.0, hi=0.5):
    """Seamless fractal noise (periodic by construction), 0..1."""
    w = rng.standard_normal((R, R)) + 1j * rng.standard_normal((R, R))
    amp = FR ** (-beta / 2)
    amp[(FR < lo) | (FR > hi)] = 0
    x = np.real(np.fft.ifft2(w * amp))
    x -= x.min()
    return (x / (x.max() + 1e-9)).astype(np.float32)


def blur_y(a, k):
    """Vertical streaks (rain run-off): box blur downwards, wraps."""
    acc = a.copy()
    for i in range(1, k):
        acc += np.roll(a, i, 0) * (1 - i / k)
    return acc / (k / 2)


def C(*rgb):
    return np.array(rgb, np.float32) / 255.0


def mix(a, b, t):
    return a * (1 - t[..., None]) + b * t[..., None]


def tint(col, var):
    """colour * per-pixel brightness variation"""
    return col[None, None, :] * var[..., None]


CC0 = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "cc0")


def cc0_detail(name, metres=2.0, w=0.5):
    """Real surface detail from an ambientCG CC0 scan (assets/textures/cc0/<name>, source files only):
    its luminance, normalised to mean 1, tiled every `metres` m across the 4 m region. Returns
    (albedo multiplier HxW, height delta HxW). w = contrast kept; the region keeps its own colour and layout."""
    img = Image.open(os.path.join(CC0, name, name + "_Color.png")).convert("RGB")
    t = int(round(M * metres))
    a = np.asarray(img.resize((t, t), Image.LANCZOS), np.float32) / 255.0
    lum = (a ** 2.2) @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    n = int(np.ceil(R / t))
    lum = np.tile(lum, (n, n))[:R, :R]
    d = lum / max(float(lum.mean()), 1e-4)
    return 1.0 + (np.clip(d, 0.4, 1.8) - 1.0) * w, (d - 1.0) * 0.25


REGIONS = {}


def region(idx, name):
    def deco(fn):
        REGIONS[idx] = (name, fn)
        return fn
    return deco


# Each function returns (albedo HxWx3 0..1, height HxW 0..1, rough HxW, metal HxW, normal strength)

@region(0, "panel")
def panel():
    """Precast concrete panel: smooth trowelled face, sparse pores, soft blotches and faint rain streaks.
    Vertex colour / building paint tints it."""
    base = 0.88 + 0.07 * noise(1.8, 0.002, 0.05) + 0.025 * noise(0.6, 0.1, 0.5)
    pores = (rng.random((R, R)) < 0.0012).astype(np.float32)
    streak = blur_y((noise(1.0, 0.02, 0.3) > 0.74).astype(np.float32) * noise(2.0, 0.0, 0.1), 110)
    v = base - pores * 0.12 - np.clip(streak, 0, 1) * 0.06
    dm, dh = cc0_detail("Concrete046", 4.0, 0.25)
    alb = tint(C(226, 216, 196), v * dm)
    h = 0.5 + 0.12 * noise(1.2, 0.03, 0.4) - pores * 0.3 + dh * 0.5
    rough = 0.86 + 0.08 * noise(1.0, 0.02, 0.3)
    return alb, h, rough, np.zeros_like(h), 1.0


@region(1, "plinth")
def plinth():
    """Darker cast concrete of the basement plinth, dirtier towards the bottom (v = height in m)."""
    v = 0.72 + 0.14 * noise(1.4, 0.004, 0.2) + 0.06 * noise(0.5, 0.15, 0.5)
    dirt = np.clip(1.0 - YY / (M * 0.8), 0, 1) ** 2   # image row 0 = v 4 m ... see flip in save; row R-1 = ground
    dirt = dirt[::-1]
    v = v * (1 - 0.35 * dirt * (0.6 + 0.4 * noise(1.0, 0.02, 0.3)))
    dm, dh = cc0_detail("Concrete046", 4.0, 0.4)
    alb = tint(C(168, 164, 156), v * dm)
    h = 0.5 + 0.3 * noise(0.9, 0.03, 0.5) + dh
    return alb, h, np.full_like(h, 0.93), np.zeros_like(h), 1.6


@region(2, "paint_white")
def paint_white():
    """Old white oil paint on wood or steel: small cracks, grey dirt in pores."""
    v = 0.93 + 0.05 * noise(1.2, 0.01, 0.3)
    cracks = (noise(0.2, 0.15, 0.5) > 0.8).astype(np.float32) * 0.12
    grime = noise(2.2, 0.0, 0.06) * 0.08
    dm, dh = cc0_detail("Plaster002", 2.0, 0.3)
    alb = tint(C(238, 236, 230), (v - cracks - grime) * dm)
    h = 0.5 + 0.2 * noise(0.8, 0.1, 0.5) - cracks + dh * 0.6
    return alb, h, 0.45 + 0.2 * noise(1.0, 0.02, 0.3), np.zeros_like(h), 1.0


@region(3, "paint_brown")
def paint_brown():
    """Brown painted wood (old window frames, doors), visible grain under the paint."""
    grain = 0.5 + 0.5 * np.sin((XX / R * 2 * np.pi * 40) + noise(1.5, 0.0, 0.05) * 25)
    v = 0.85 + 0.08 * grain + 0.06 * noise(1.0, 0.02, 0.4)
    alb = tint(C(110, 72, 46), v)
    h = 0.5 + 0.15 * grain
    return alb, h, 0.5 + 0.15 * noise(1.0, 0.02, 0.3), np.zeros_like(h), 1.2


@region(4, "aluminium")
def aluminium():
    """Anodised aluminium loggia frames and window sills: brushed, light."""
    brush = noise(0.3, 0.0, 0.5)
    brush = (brush + np.roll(brush, 3, 1) + np.roll(brush, 7, 1) + np.roll(brush, 12, 1)) / 4
    v = 0.82 + 0.1 * brush + 0.05 * noise(2.0, 0.0, 0.05)
    alb = tint(C(196, 198, 200), v)
    h = 0.5 + 0.1 * brush
    return alb, h, 0.38 + 0.12 * brush, np.full_like(h, 0.85), 0.6


@region(5, "door_steel")
def door_steel():
    """Painted steel entrance door (green-brown hammer paint), scratches near the handle height."""
    hammer = noise(0.4, 0.06, 0.3)
    scratches = (noise(0.1, 0.2, 0.5) > 0.86).astype(np.float32)
    v = 0.8 + 0.12 * hammer
    alb = mix(tint(C(78, 92, 74), v), C(150, 150, 146)[None, None, :] * np.ones((R, R, 1)), scratches * 0.6)
    h = 0.5 + 0.25 * hammer - scratches * 0.2
    return alb, h, 0.55 - 0.1 * hammer, scratches * 0.6, 1.5


@region(6, "rail_steel")
def rail_steel():
    """Painted steel railing, paint flaking to rust."""
    rust = np.clip((noise(1.6, 0.005, 0.3) - 0.55) * 4, 0, 1)
    alb = mix(tint(C(60, 66, 70), 0.9 + 0.1 * noise(1.0, 0.02, 0.4)), tint(C(120, 64, 36), 0.8 + 0.3 * noise(0.5, 0.1, 0.5)), rust)
    h = 0.5 + 0.2 * rust * noise(0.5, 0.1, 0.5)
    return alb, h, 0.5 + 0.4 * rust, 0.3 * (1 - rust), 1.5


@region(7, "corrugated")
def corrugated():
    """Corrugated asbestos-cement sheet (balcony parapets, garage roofs): ribs along v every 0.15 m."""
    ribs = 0.5 + 0.5 * np.sin(XX / R * 2 * np.pi * 27)   # 27 ribs per 4 m = 0.148 m pitch, seamless
    v = 0.78 + 0.1 * ribs + 0.08 * noise(1.5, 0.004, 0.2) - 0.1 * np.clip(noise(1.2, 0.01, 0.2) - 0.6, 0, 1)
    alb = tint(C(170, 172, 166), v)
    return alb, ribs, np.full_like(v, 0.9), np.zeros_like(v), 6.0


@region(8, "steps")
def steps():
    """Small ceramic tiles, 5 x 5 cm with grey grout: tiled porches, loggia floors and the big mosaic
    panels on Tashkent end walls (vertex colour gives each ornament shape its colour). Each tile has its own
    slight shade and tilt, so a flat colour area reads as a real hand-laid mosaic."""
    n = 80                                   # tiles per 4 m region -> 5 cm, tiles exactly
    t = R / n
    tx = np.floor(XX / t); ty = np.floor(YY / t)
    rnd = np.sin(tx * 12.9898 + ty * 78.233) * 43758.5453
    rnd = rnd - np.floor(rnd)
    rnd2 = np.sin(tx * 39.346 + ty * 11.135) * 24634.6345
    rnd2 = rnd2 - np.floor(rnd2)
    gx = (XX % t); gy = (YY % t)
    grout = ((gx < 1.0) | (gy < 1.0)).astype(np.float32)
    v = 0.86 + 0.12 * rnd + 0.03 * noise(1.0, 0.02, 0.3)
    alb = tint(C(250, 250, 248), v)
    alb = mix(alb, C(196, 192, 184)[None, None, :] * np.ones((R, R, 1)), grout * 0.45)
    # each tile slightly tilted (height ramp), grout recessed
    h = 0.6 + 0.08 * ((gx / t - 0.5) * (rnd - 0.5) + (gy / t - 0.5) * (rnd2 - 0.5)) - grout * 0.35
    rough = 0.35 + 0.2 * rnd2 + grout * 0.5
    return alb, h, rough, np.zeros_like(h), 2.5


@region(9, "bitumen")
def bitumen():
    """Roof edge flashing / bitumen felt, dark grey, granular."""
    v = 0.7 + 0.2 * noise(0.3, 0.1, 0.5) + 0.1 * noise(1.5, 0.004, 0.1)
    alb = tint(C(70, 70, 72), v)
    return alb, v, np.full_like(v, 0.95), np.zeros_like(v), 2.5


@region(10, "brick")
def brick():
    """Yellow-buff Tashkent brick (250 x 65 mm with 10 mm joints): 0.26 m x 0.075 m courses."""
    bw, bh = R / 15.0, R / 53.0   # 0.267 x 0.075 m, whole bricks per region so it tiles
    row = np.floor(YY / bh)
    off = (row % 2) * bw / 2
    bx = np.floor((XX + off) / bw)
    jx = ((XX + off) % bw) < 0.012 * M
    jy = (YY % bh) < 0.012 * M
    joint = (jx | jy).astype(np.float32)
    rnd = np.sin(bx * 12.9898 + row * 78.233) * 43758.5453
    rnd = rnd - np.floor(rnd)
    v = 0.82 + 0.16 * rnd + 0.06 * noise(0.8, 0.05, 0.5)
    alb = mix(tint(C(206, 170, 120), v), C(180, 176, 166)[None, None, :] * np.ones((R, R, 1)), joint)
    h = 0.6 - joint * 0.5 + 0.1 * noise(0.8, 0.1, 0.5)
    return alb, h, 0.9 - 0.05 * joint, np.zeros_like(h), 3.0


@region(11, "plaster")
def plaster():
    """Lime plaster (mahalla walls, stairwells): soft blotches. Vertex colour tints it."""
    v = 0.88 + 0.08 * noise(1.8, 0.002, 0.1) + 0.05 * noise(0.4, 0.15, 0.5)
    dm, dh = cc0_detail("Plaster007", 4.0, 0.4)      # old lime render: chips, patches, brush marks
    alb = tint(C(236, 232, 222), v * dm)
    h = 0.5 + 0.35 * noise(0.5, 0.1, 0.5) + dh
    return alb, h, np.full_like(h, 0.92), np.zeros_like(h), 2.0


@region(12, "rubber")
def rubber():
    """Black rubber / plastic: seals, AC grilles, intercom buttons."""
    v = 0.9 + 0.1 * noise(0.8, 0.05, 0.5)
    alb = tint(C(34, 34, 36), v)
    return alb, v, np.full_like(v, 0.7), np.zeros_like(v), 0.5


@region(13, "plastic_white")
def plastic_white():
    """White PVC (new window frames, split AC units): clean, slightly yellowed."""
    v = 0.95 + 0.04 * noise(1.5, 0.004, 0.2)
    alb = tint(C(240, 238, 232), v)
    return alb, v * 0.2 + 0.4, np.full_like(v, 0.32), np.zeros_like(v), 0.3


@region(14, "wood_boards")
def wood_boards():
    """Weathered painted boards (self-made balcony cladding): 0.12 m planks along u."""
    pw = 0.12 * M
    plank = np.floor(YY / pw)
    rnd = np.sin(plank * 91.7) * 43758.5
    rnd = rnd - np.floor(rnd)
    grain = 0.5 + 0.5 * np.sin(XX / R * 2 * np.pi * 9 + noise(1.5, 0.0, 0.08) * 30 + plank)
    gap = ((YY % pw) < 0.008 * M).astype(np.float32)
    v = 0.75 + 0.12 * grain + 0.12 * rnd - gap * 0.4
    col = mix(C(150, 120, 86)[None, None, :] * np.ones((R, R, 1)), C(120, 140, 130)[None, None, :] * np.ones((R, R, 1)), (rnd > 0.6).astype(np.float32))
    alb = col * v[..., None]
    h = 0.5 + 0.2 * grain - gap * 0.5
    return alb, h, np.full_like(h, 0.85), np.zeros_like(h), 0.8


@region(15, "enamel_blue")
def enamel_blue():
    """Blue enamel plate (entrance and flat numbers) and glossy painted parts. Vertex colour tints it."""
    v = 0.92 + 0.06 * noise(1.0, 0.01, 0.3)
    alb = tint(C(250, 250, 250), v)
    return alb, np.full_like(v, 0.5), np.full_like(v, 0.3), np.zeros_like(v), 0.2


@region(16, "marble")
def marble():
    """White marble cladding (Minor, Hazrati Imom, Ezgulik): 1 x 0.5 m slabs with fine joints, soft grey
    veins running diagonally, slight polish."""
    sw, sh = R / 4.0, R / 8.0
    row = np.floor(YY / sh)
    off = (row % 2) * sw / 2
    sx = np.floor((XX + off) / sw)
    joint = ((((XX + off) % sw) < 1.2) | ((YY % sh) < 1.2)).astype(np.float32)
    rnd = np.sin(sx * 12.9898 + row * 78.233) * 43758.5453
    rnd = rnd - np.floor(rnd)
    warp = noise(1.6, 0.003, 0.06) * 9.0
    vein = np.abs(np.sin((XX + YY) / R * 2 * np.pi * 3 + warp + rnd * 6))
    vein = np.clip(1.0 - vein * 6.0, 0, 1) * (0.4 + 0.6 * noise(1.0, 0.01, 0.2))
    v = 0.93 + 0.04 * rnd + 0.02 * noise(1.2, 0.01, 0.3) - vein * 0.16
    alb = tint(C(246, 244, 240), v)
    alb = mix(alb, C(205, 202, 196)[None, None, :] * np.ones((R, R, 1)), joint * 0.7)
    h = 0.6 - joint * 0.4
    return alb, h, 0.22 + 0.1 * rnd + joint * 0.5, np.zeros_like(h), 1.2


@region(17, "glazed")
def glazed():
    """Glazed ceramic tiles 12.5 cm (domes, portal frames, friezes): glossy, each tile its own shade,
    tinted by vertex colour (turquoise, cobalt, white, ochre)."""
    n = 32
    t = R / n
    tx = np.floor(XX / t); ty = np.floor(YY / t)
    rnd = np.sin(tx * 12.9898 + ty * 78.233) * 43758.5453
    rnd = rnd - np.floor(rnd)
    gx = XX % t; gy = YY % t
    grout = ((gx < 1.5) | (gy < 1.5)).astype(np.float32)
    v = 0.84 + 0.16 * rnd
    # glaze pooling: darker near the tile edges, brighter centre
    e = np.minimum(np.minimum(gx, t - gx), np.minimum(gy, t - gy)) / (t / 2)
    v = v * (0.9 + 0.1 * np.clip(e * 2, 0, 1))
    alb = tint(C(250, 250, 250), v)
    alb = mix(alb, C(210, 204, 192)[None, None, :] * np.ones((R, R, 1)), grout * 0.8)
    h = 0.6 + 0.05 * np.clip(e * 3, 0, 1) - grout * 0.4
    return alb, h, 0.12 + 0.08 * rnd + grout * 0.6, np.zeros_like(h), 1.5


@region(18, "gold")
def gold():
    """Gilded metal (finials, crescents, ornaments)."""
    v = 0.9 + 0.1 * noise(1.0, 0.01, 0.3)
    alb = tint(C(232, 180, 80), v)
    return alb, v * 0.3, 0.28 + 0.1 * noise(1.0, 0.02, 0.3), np.ones_like(v), 0.3


@region(19, "limestone")
def limestone():
    """Warm sand-yellow dressed stone (Navoi theatre, Soviet public buildings): 0.6 x 0.3 m ashlar with
    soft weathering."""
    sw, sh = R / 6.67, R / 13.33
    row = np.floor(YY / sh)
    off = (row % 2) * sw / 2
    sx = np.floor((XX + off) / sw)
    joint = ((((XX + off) % sw) < 1.5) | ((YY % sh) < 1.5)).astype(np.float32)
    rnd = np.sin(sx * 12.9898 + row * 78.233) * 43758.5453
    rnd = rnd - np.floor(rnd)
    v = 0.86 + 0.1 * rnd + 0.06 * noise(1.4, 0.004, 0.2) + 0.04 * noise(0.5, 0.15, 0.5)
    alb = tint(C(228, 206, 160), v)
    alb = mix(alb, C(190, 176, 146)[None, None, :] * np.ones((R, R, 1)), joint * 0.6)
    h = 0.55 + 0.2 * noise(0.6, 0.1, 0.5) - joint * 0.4
    return alb, h, np.full_like(h, 0.85), np.zeros_like(h), 2.0


def roof():
    """Flat roof of a panel block, 4 x 4 m tile: rolled bitumen felt in 1 m strips with overlapping seams,
    grey gravel dust, darker patched repairs and pale dried puddle rings."""
    strip = 1.0 * M
    seam = ((YY % strip) < 0.05 * M).astype(np.float32)
    sid = np.floor(YY / strip)
    rnd = np.sin(sid * 17.3) * 43758.5
    rnd = rnd - np.floor(rnd)
    v = 0.62 + 0.1 * rnd + 0.18 * noise(0.4, 0.1, 0.5) + 0.12 * noise(1.6, 0.003, 0.08)
    patch = (noise(1.8, 0.004, 0.06) > 0.72).astype(np.float32)
    ring = noise(2.2, 0.002, 0.04)
    puddle = np.clip(1.0 - np.abs(ring - 0.62) * 25.0, 0, 1) * 0.5
    v = v * (1 - 0.35 * patch) + puddle * 0.25 - seam * 0.1
    alb = tint(C(92, 90, 88), v)
    h = 0.5 + 0.25 * noise(0.3, 0.15, 0.5) + seam * 0.3 + patch * 0.08
    return alb, h, np.full_like(h, 0.93), np.zeros_like(h), 2.0


def normal_from(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def main(out):
    os.makedirs(out, exist_ok=True)
    A = np.zeros((5 * R, 4 * R, 3), np.float32)
    N = np.zeros((5 * R, 4 * R, 3), np.float32)
    O = np.zeros((5 * R, 4 * R, 3), np.float32)
    for idx in range(20):
        name, fn = REGIONS[idx]
        alb, h, rough, metal, ns = fn()
        occ = 0.85 + 0.15 * np.clip((h - h.min()) / (np.ptp(h) + 1e-6), 0, 1)
        gx, gy = idx % 4, idx // 4
        sl = (slice(gy * R, gy * R + R), slice(gx * R, gx * R + R))
        A[sl] = np.clip(alb, 0, 1)
        N[sl] = normal_from(h, ns)
        O[sl] = np.dstack([occ, np.clip(rough, 0, 1), np.clip(metal, 0, 1)])
        print("region", idx, name)
    Image.fromarray((A * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, "atlas_albedo.png"))
    Image.fromarray((N * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, "atlas_normal.png"))
    Image.fromarray((O * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, "atlas_orm.png"))
    alb, h, rough, metal, ns = roof()
    Image.fromarray((np.clip(alb, 0, 1) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, "roof_albedo.png"))
    Image.fromarray((normal_from(h, ns) * 255 + 0.5).astype(np.uint8)).save(os.path.join(out, "roof_normal.png"))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "assets/bldkit")
