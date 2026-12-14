"""Per-car front and rear faces (own lamps and grilles), in Kobra space before the variant warp (game coords, m).

details.py reads STY: head / tail = left-side lamp outlines (x > 0), upper / lower / intake = grille openings
in the front view (x, y). Missing keys fall back to Kobra's shapes.
"""
import math
from common import pchip

# where the front / rear faces are, as a function of x (taken from the Kobra shell)
ZF = [(0.0, 2.205), (0.385, 2.19), (0.52, 2.135), (0.63, 2.075), (0.705, 1.99), (0.755, 1.90), (0.79, 1.84), (0.84, 1.83)]
ZR = [(0.0, -2.238), (0.40, -2.232), (0.56, -2.19), (0.70, -2.12), (0.80, -2.04), (0.848, -1.98), (0.86, -1.96)]


def _on(face, pts):
    return [(x, y, pchip(face, x)) for (x, y) in pts]


def rrect(x0, x1, y0, y1, r, seg=4):
    pts = []
    for (cx, cy, a0) in ((x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180), (x1 - r, y0 + r, 270)):
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def ellipse(cx, cy, rx, ry, tilt=0.0, n=20):
    out = []
    for k in range(n):
        a = 2 * math.pi * k / n
        x, y = rx * math.cos(a), ry * math.sin(a)
        out.append((cx + x * math.cos(tilt) - y * math.sin(tilt), cy + x * math.sin(tilt) + y * math.cos(tilt)))
    return out


def grille(x0, x1, y0, y1, r, top_w=None, seg=4):
    tw = top_w if top_w is not None else (x1 - x0)
    cx = (x0 + x1) / 2
    pts = []
    for (c, a0) in (((cx + tw / 2 - r, y1 - r), 0), ((cx - tw / 2 + r, y1 - r), 90), ((x0 + r, y0 + r), 180), ((x1 - r, y0 + r), 270)):
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a)))
    return pts


KOBRA_TAIL = [(0.40, 1.04, -2.228), (0.56, 1.065, -2.19), (0.70, 1.065, -2.12), (0.80, 1.05, -2.04),
              (0.848, 1.03, -1.975), (0.856, 0.985, -1.985), (0.85, 0.93, -2.04), (0.82, 0.87, -2.11),
              (0.74, 0.83, -2.18), (0.60, 0.815, -2.222), (0.45, 0.83, -2.238), (0.395, 0.93, -2.236)]

STYLES = {
    # Neksus: calm upright sedan face: square-ish lamps, one big chrome grille, wide flat tail lamps
    "neksus": {
        "head": _on(ZF, rrect(0.43, 0.80, 0.74, 0.865, 0.035)),
        # Kobra outline squashed to a flat band (a free rectangle here broke the boolean cut)
        "tail": [(x, 1.065 - (1.065 - y) * 0.72, z) for (x, y, z) in KOBRA_TAIL],
        "upper": grille(-0.34, 0.34, 0.70, 0.83, 0.03, top_w=0.62),
        "lower": grille(-0.44, 0.44, 0.47, 0.60, 0.03, top_w=0.84),
        "intake": grille(-0.30, 0.30, 0.33, 0.38, 0.02),
        "slats": 4,
    },
    # Uchqun: lamps swept up into the wings, slim upper grille + big lower mouth, tall corner tail lamps
    "uchqun": {
        "head": _on(ZF, [(0.30, 0.70), (0.42, 0.70), (0.60, 0.735), (0.74, 0.785), (0.82, 0.84), (0.845, 0.90),
                         (0.80, 0.915), (0.66, 0.875), (0.48, 0.825), (0.30, 0.80)]),
        "tail": _on(ZR, [(0.70, 0.86), (0.82, 0.86), (0.855, 0.92), (0.858, 1.06), (0.80, 1.08), (0.70, 1.08), (0.68, 0.97)]),
        "upper": grille(-0.28, 0.28, 0.765, 0.82, 0.02),
        "lower": grille(-0.46, 0.46, 0.42, 0.64, 0.05, top_w=0.72),
        "intake": grille(-0.24, 0.24, 0.33, 0.37, 0.015),
        "slats": 2,
    },
    # Matis: big round eyes, small smiling grille, round vertical tail lamps
    "matis": {
        "head": _on(ZF, ellipse(0.63, 0.80, 0.165, 0.08, tilt=0.18)),
        "tail": _on(ZR, ellipse(0.79, 0.965, 0.055, 0.095)),
        "upper": grille(-0.22, 0.22, 0.745, 0.80, 0.025),
        "lower": grille(-0.36, 0.36, 0.46, 0.58, 0.05, top_w=0.58),
        "intake": grille(-0.20, 0.20, 0.33, 0.365, 0.015),
        "slats": 2,
    },
}

