"""Old-city mahalla houses (Shayxontohur first), modelled from scratch: one- and two-storey courtyard houses
with a raised plinth, plastered walls, small barred street windows, a courtyard ayvon on carved wooden columns,
carved double doors with blue frames, and hip / gable / flat roofs. Same atlas + conventions as kit.py.

Module frame (the game scales it to the OSM footprint): x along the long side (-L/2..L/2), y up, +z = street
side, -z = courtyard (ayvon). The whole model, roof overhang included, stays inside the L x W box.
COLOR.a = 1 parts take the instance colour (wall paint); everything else keeps its own colour.

Each house also gets a light "_lo" variant (kit.SIMPLE) used from HOUSE_NEAR to the far end of the tile.
"""
import math

import kit
from kit import Mod

PAINT = (1, 1, 1, 1)                  # wall: instance colour
PLINTH = (0.42, 0.40, 0.38, 0)        # dark cement band
BLUE = (0.16, 0.36, 0.62, 0)          # window / door frames (classic old-city blue)
TEAL = (0.15, 0.5, 0.5, 0)
WOOD = (0.62, 0.42, 0.26, 0)          # columns, doors
WOOD_D = (0.44, 0.29, 0.18, 0)
CEIL = (0.78, 0.62, 0.42, 0)
GAS = (0.93, 0.74, 0.1, 0)            # yellow gas pipe (every old-city street has one under the eaves)
GRIME = (0.74, 0.71, 0.66, 1)         # instance paint darkened: splash band, rain streaks
LINTEL = (0.93, 0.92, 0.9, 1)         # plaster lintel / sill band, a shade off the wall paint
GALV = (0.64, 0.65, 0.64, 0)          # galvanised gutters
ROOF_AUTO = (1.0, 1.0, 1.0, 0.5)     # roof sheet: colour picked per house in bldkit_atlas (a 0.46..0.54 = roof palette +offset)
RIDGE = (0.6, 0.61, 0.6, 0)
GAS_Y = 2.92                          # pipe height: above the street windows, below the eaves
ABANDON = False                       # building an empty, boarded-up house (h7)
RICH = False                          # building the rich two-storey hovli (h9)
GANCH = False                         # street windows get a carved ganch hood (h0, h5, h9)
PAXSA = False                         # plaster fallen off the street wall in places: the paxsa shows (h1, h4, h6)
GANCH_C = (0.97, 0.96, 0.92, 0)       # ganch: carved gypsum, whiter than any wall paint
PAXSA_C = (0.62, 0.5, 0.37, 0)


# ------------------------------------------------------------------ helpers

def place(dst, src, fn):
    """Append src's faces into dst with every vertex mapped by fn(x, y, z) -> (x, y, z)."""
    i0 = len(dst.v)
    dst.v.extend(fn(*p) for p in src.v)
    for idx, mat, uvs, col in src.f:
        dst.f.append(([i + i0 for i in idx], mat, uvs, col))


def face_fn(side, L, D, zc=0.0):
    """Map a wall built in its own frame (x along the wall, facing +z, wall plane z = 0) onto a house side.
    side: 'street' (+z, at z = zc + D/2), 'yard' (-z, at z = zc - D/2), 'east' (+x at L/2), 'west' (-x at -L/2)."""
    if side == "street":
        return lambda x, y, z: (x, y, zc + D / 2 + z)
    if side == "yard":
        return lambda x, y, z: (-x, y, zc - D / 2 - z)
    if side == "east":
        return lambda x, y, z: (L / 2 + z, y, zc - x)
    return lambda x, y, z: (-L / 2 - z, y, zc + x)


def hwin(m, x0, y0, x1, y1, frame=BLUE, bars_=False, shutters=False, wear=True):
    """Old-city window in a hole of a wall at z = 0: deep reveal (old walls are 40-60 cm of paxsa/brick), painted
    frame with mullion and transom, glass, a tin sill; optional steel grille (street side) and wooden shutters.
    wear: a proud plaster lintel and a rain streak running down from the sill corners."""
    d = 0.32
    if ABANDON:           # boarded up: dark hole, three nailed planks, no glass
        m.reveal(x0, y0, x1, y1, d, "plaster", PAINT)
        for k, yy in enumerate((0.22, 0.5, 0.78)):
            y = y0 + (y1 - y0) * yy
            t = 0.05 * (k - 1)
            m.poly([(x0 - 0.06, y - 0.07 + t, 0.03), (x1 + 0.06, y - 0.07 - t, 0.03), (x1 + 0.06, y + 0.07 - t, 0.03), (x0 - 0.06, y + 0.07 + t, 0.03)],
                   "wood_boards", (0.5, 0.44, 0.36, 0))
        return
    if wear:
        m.box(x0 - 0.12, y1, 0.0, x1 + 0.12, y1 + 0.14, 0.035, "plaster", LINTEL, skip=("back", "bottom") if kit.SIMPLE else ("back",))
        if not kit.SIMPLE:
            for xs, w, ln in ((x0 + 0.08, 0.16, 0.75), (x1 - 0.2, 0.12, 0.55)):
                if y0 - 0.06 - ln > 0.55:
                    m.poly([(xs + w * 0.35, y0 - 0.06 - ln, 0.004), (xs + w * 0.7, y0 - 0.06 - ln, 0.004), (xs + w, y0 - 0.06, 0.004), (xs, y0 - 0.06, 0.004)],   # CCW = faces +z
                           "plaster", (0.9, 0.88, 0.85, 1))
    if GANCH and bars_ and not kit.SIMPLE:
        ganch_hood(m, x0, x1, y1)
    m.reveal(x0, y0, x1, y1, d, "plaster", PAINT)
    fz = -d + 0.07
    fw = 0.06
    kit.frame_rect(m, x0, y0, x1, y1, fz, fw, 0.06, "enamel", frame)
    xm = (x0 + x1) / 2
    ytr = y1 - min(0.45, (y1 - y0) * 0.3)
    if kit.SIMPLE:
        m.quad((xm - 0.03, y0, fz + 0.002), (xm + 0.03, y0, fz + 0.002), (xm + 0.03, y1, fz + 0.002), (xm - 0.03, y1, fz + 0.002), "enamel", frame)
        m.glass(x0 + fw, y0 + fw, x1 - fw, y1 - fw, fz - 0.03)
    else:
        m.box(xm - 0.03, y0 + fw, fz - 0.06, xm + 0.03, y1 - fw, fz, "enamel", frame, skip=("back",))
        for a, b in ((x0 + fw, xm - 0.03), (xm + 0.03, x1 - fw)):     # transom either side of the mullion
            m.box(a, ytr - 0.03, fz - 0.06, b, ytr + 0.03, fz, "enamel", frame, skip=("back", "left", "right"))
        for (a, b, c, e) in [(x0 + fw, y0 + fw, xm - 0.03, ytr - 0.03), (xm + 0.03, y0 + fw, x1 - fw, ytr - 0.03),
                             (x0 + fw, ytr + 0.03, xm - 0.03, y1 - fw), (xm + 0.03, ytr + 0.03, x1 - fw, y1 - fw)]:
            m.glass(a, b, c, e, fz - 0.03)
    # tin sill sloping out
    m.quad((x0 - 0.05, y0, -0.02), (x1 + 0.05, y0, -0.02), (x1 + 0.05, y0 - 0.04, 0.09), (x0 - 0.05, y0 - 0.04, 0.09), "aluminium", (0.75, 0.75, 0.73, 0))
    if bars_:
        n = max(3, int((x1 - x0) / 0.14))
        if kit.SIMPLE:
            for i in range(n + 1):
                x = x0 + (x1 - x0) * i / n
                m.quad((x - 0.012, y0, 0.03), (x + 0.012, y0, 0.03), (x + 0.012, y1, 0.03), (x - 0.012, y1, 0.03), "rail_steel", (0.5, 0.5, 0.5, 0))
        else:
            for i in range(1, n):
                x = x0 + (x1 - x0) * i / n
                m.box(x - 0.01, y0, 0.02, x + 0.01, y1, 0.04, "rail_steel", (0.45, 0.45, 0.45, 0), skip=("back",))
            for y in (y0 + 0.02, (y0 + y1) / 2, y1 - 0.02):
                m.box(x0, y - 0.012, 0.02, x1, y + 0.012, 0.05, "rail_steel", (0.45, 0.45, 0.45, 0), skip=("back",))
    if shutters and not kit.SIMPLE:
        w = (x1 - x0) / 2
        for sx, sgn in ((x0, -1), (x1, 1)):
            a, b = (sx + sgn * w, sx) if sgn < 0 else (sx, sx + sgn * w)
            m.box(a, y0, 0.0, b, y1, 0.035, "wood_boards", WOOD)
            for k in range(3):
                yy = y0 + (y1 - y0) * (k + 0.5) / 3
                m.box(a + 0.05, yy - 0.15, 0.035, b - 0.05, yy + 0.15, 0.05, "wood_boards", WOOD_D, skip=("back",))


def ganch_hood(m, x0, x1, y1):
    """Carved ganch panel over a street window (wall frame, wall plane z = 0): a pointed-arch tympanum in white
    gypsum on top of the lintel, a recessed field with a row of small rosettes, a thin moulded frame."""
    w = x1 - x0 + 0.3
    cx = (x0 + x1) / 2
    yb = y1 + 0.14
    hh = 0.27
    n = 8
    arch = []
    for i in range(1, n):                          # pointed arch, left to right (end points = the base corners)
        t = i / n
        a = math.pi * (1 - t)
        arch.append((cx + w / 2 * math.cos(a), yb + hh * (math.sin(a) ** 0.7) + 0.08 * (1 - abs(1 - 2 * t)), 0.03))
    m.poly([(cx - w / 2, yb, 0.03), (cx + w / 2, yb, 0.03)] + arch[::-1], "plaster", GANCH_C)   # CCW seen from +z
    inner = [(cx + (x - cx) * 0.8, yb + 0.05 + (y - yb) * 0.72, 0.034) for x, y, _ in arch]
    m.poly([(cx - w * 0.4, yb + 0.05, 0.034), (cx + w * 0.4, yb + 0.05, 0.034)] + inner[::-1], "plaster", (0.8, 0.8, 0.78, 0))   # carved field in shadow
    m.box(cx - w / 2, yb - 0.02, 0.0, cx + w / 2, yb + 0.02, 0.05, "plaster", GANCH_C, skip=("back",))
    for k in range(5):                             # rosettes in the field
        rx = cx - w * 0.32 + w * 0.64 * k / 4
        ry = yb + 0.15 + 0.1 * (1 - abs(k - 2) / 2)
        kit.star8(m, rx, ry, 0.065, 0.034, 0.055, "plaster", GANCH_C)


def carved_door(m, x0, x1, y0, y1, frame=BLUE, wood=WOOD, wood_d=WOOD_D, mat="wood_boards", d=0.24):
    """Carved wooden double door (o'ymakor eshik) in a hole of a wall at z = 0, with a blue frame and a fanlight."""
    WOOD, WOOD_D = wood, wood_d
    m.reveal(x0, y0, x1, y1, d, "plaster", PAINT)
    fz = -d + 0.1
    kit.frame_rect(m, x0, y0, x1, y1, fz, 0.08, 0.08, "enamel", frame)
    yf = y1 - 0.45
    m.box(x0 + 0.08, yf - 0.04, fz - 0.08, x1 - 0.08, yf + 0.04, fz, "enamel", frame, skip=("back",))
    m.glass(x0 + 0.08, yf + 0.04, x1 - 0.08, y1 - 0.08, fz - 0.04)
    xm = (x0 + x1) / 2
    for a, b in ((x0 + 0.08, xm), (xm, x1 - 0.08)):
        m.box(a, y0 + 0.006, fz - 0.06, b, yf - 0.04, fz - 0.01, mat, WOOD, skip=("back",))
        if kit.SIMPLE:
            continue
        # raised panels: tall lower panel, square upper panel with an 8-point star rosette
        w = b - a
        m.box(a + 0.08, y0 + 0.15, fz - 0.01, b - 0.08, y0 + 1.05, fz + 0.02, mat, WOOD_D, skip=("back",))
        m.box(a + 0.12, y0 + 0.2, fz + 0.02, b - 0.12, y0 + 1.0, fz + 0.035, mat, WOOD, skip=("back",))
        cy = (y0 + 1.15 + yf - 0.1) / 2
        m.box(a + 0.08, y0 + 1.15, fz - 0.01, b - 0.08, yf - 0.12, fz + 0.02, mat, WOOD_D, skip=("back",))
        kit.star8(m, (a + b) / 2, cy, min(w, yf - y0 - 1.3) * 0.32, fz + 0.02, fz + 0.05, mat, WOOD)
        # door knocker ring (halqa)
        kx = b - 0.1 if a < xm - 0.01 else a + 0.1
        m.box(kx - 0.03, y0 + 1.05, fz + 0.02, kx + 0.03, y0 + 1.11, fz + 0.06, "gold", (0.5, 0.4, 0.25, 0))
    # stone threshold
    m.box(x0 - 0.05, y0 - 0.06, -d, x1 + 0.05, y0 - 0.004, 0.12, "steps", (0.8, 0.78, 0.74, 0))


def plain_wall(m, side, L, D, W, y0, y1, holes, zc=0.0):
    """Plastered wall of width W on a house side with rectangular holes; returns the map function."""
    s = Mod("w")
    s.wall(W, y1 - y0, holes, "plaster", PAINT, y0=y0, seams=False)
    fn = face_fn(side, L, D, zc)
    place(m, s, fn)
    return fn


def hip_roof(m, x0, x1, z0, z1, ye, hr, col, ridge_x=True, gable=False):
    """Tin / asbestos roof over the rectangle (x0..x1, z0..z1) from eave height ye, rise hr.
    ridge along x (hip ends at x) or gable (vertical plastered triangles at the x ends)."""
    cz = (z0 + z1) / 2
    hw = (z1 - z0) / 2
    yr = ye + hr
    if gable:
        a, b = x0, x1
    else:
        a, b = x0 + hw, x1 - hw
        if b < a:
            a = b = (x0 + x1) / 2
    R0, R1 = (a, yr, cz), (b, yr, cz)
    m.poly([(x0, ye, z1), (x1, ye, z1), R1, R0], "corrugated", col)                 # street slope
    m.poly([(x1, ye, z0), (x0, ye, z0), R0, R1], "corrugated", col)                 # yard slope
    if not gable:
        m.poly([(x1, ye, z1), (x1, ye, z0), R1], "corrugated", col)
        m.poly([(x0, ye, z0), (x0, ye, z1), R0], "corrugated", col)
    if kit.SIMPLE:
        return
    # galvanised ridge cap along the ridge and down the hips
    if b - a > 0.05:
        ridge_strip(m, R0, R1)
    if not gable:
        for (P, Q) in [((x0, ye, z0), R0), ((x0, ye, z1), R0), ((x1, ye, z0), R1), ((x1, ye, z1), R1)]:
            ridge_strip(m, P, Q)
    if col[3] == 0.5:
        # one or two replaced sheets in another colour (palette offset), eave to ridge, a hair above the slope
        for (zs, xc, off) in [(z1, a + (b - a) * 0.3, 0.02), (z0, a + (b - a) * 0.72, -0.02)]:
            w = 0.95
            if b - a < w + 0.4:
                continue
            ny, nz = (zs - cz), hr            # slope normal ~ (0, ny, nz) up to scale
            ln = math.hypot(ny, nz)
            dy, dz = abs(ny) / ln * 0.012, (nz / ln * 0.012) * (1 if zs > cz else -1)
            pts = [(xc - w / 2, ye + dy, zs + dz), (xc + w / 2, ye + dy, zs + dz), (xc + w / 2, yr + dy, cz + dz), (xc - w / 2, yr + dy, cz + dz)]
            m.poly(pts if zs > cz else pts[::-1], "corrugated", (1.0, 1.0, 1.0, 0.5 + off))


def ridge_strip(m, P, Q, w=0.16, h=0.05):
    """Bent tin cap over a ridge / hip line P->Q: two narrow sloped faces meeting above the line."""
    ux, uy, uz = Q[0] - P[0], Q[1] - P[1], Q[2] - P[2]
    sx, sz = -uz, ux                       # horizontal side vector (u x up)
    ln = math.hypot(sx, sz) or 1.0
    sx, sz = sx / ln * w, sz / ln * w
    lift = lambda p, k, dy: (p[0] + sx * k, p[1] + dy, p[2] + sz * k)
    for k in (1, -1):
        quad = [lift(P, k, -0.02), lift(Q, k, -0.02), lift(Q, 0, h), lift(P, 0, h)]
        ax = [quad[1][i] - quad[0][i] for i in range(3)]; bx = [quad[2][i] - quad[0][i] for i in range(3)]
        ny = ax[2] * bx[0] - ax[0] * bx[2]
        m.poly(quad if ny > 0 else quad[::-1], "aluminium", RIDGE)


def eaves(m, x0, x1, z0, z1, ye, col=(0.85, 0.83, 0.8, 0), soffit=CEIL):
    """Fascia board round the eaves and a soffit (so no sky shows from below)."""
    t = 0.12
    m.box(x0, ye - t, z1 - 0.03, x1, ye, z1, "paint_white", col, skip=("back", "top", "bottom"))
    m.box(x0, ye - t, z0, x1, ye, z0 + 0.03, "paint_white", col, skip=("front", "top", "bottom"))
    m.box(x0, ye - t, z0 + 0.03, x0 + 0.03, ye, z1 - 0.03, "paint_white", col, skip=("right", "top", "bottom"))
    m.box(x1 - 0.03, ye - t, z0 + 0.03, x1, ye, z1 - 0.03, "paint_white", col, skip=("left", "top", "bottom"))
    m.poly([(x0, ye - t, z0), (x1, ye - t, z0), (x1, ye - t, z1), (x0, ye - t, z1)], "wood_boards", soffit)


def column(m, x, z, y0, y1):
    """Carved ayvon column (ustun): stone base, octagonal shaft with a waist ring, stalactite capital and a
    bracket under the beam."""
    if kit.SIMPLE:
        m.box(x - 0.1, y0, z - 0.1, x + 0.1, y1, z + 0.1, "wood_boards", WOOD, skip=("bottom",))
        return
    m.box(x - 0.17, y0, z - 0.17, x + 0.17, y0 + 0.22, z + 0.17, "steps", (0.7, 0.68, 0.64, 0), skip=("bottom",))
    m.box(x - 0.13, y0 + 0.22, z - 0.13, x + 0.13, y0 + 0.4, z + 0.13, "wood_boards", WOOD_D, skip=("bottom",))
    m.cyl(x, y0 + 0.4, y1 - 0.45, z, 0.1, "wood_boards", WOOD, seg=8, caps=False)
    m.cyl(x, y0 + 0.95, y0 + 1.05, z, 0.12, "wood_boards", WOOD_D, seg=8, caps=False)
    # muqarnas-like capital: three stepped blocks
    for k, (r, h) in enumerate(((0.13, 0.12), (0.18, 0.12), (0.24, 0.13))):
        yy = y1 - 0.45 + k * 0.15
        m.box(x - r, yy, z - r * 0.8, x + r, yy + h, z + r * 0.8, "wood_boards", WOOD if k % 2 == 0 else WOOD_D, skip=("bottom",) if k else ())
    m.box(x - 0.55, y1 - 0.08, z - 0.12, x + 0.55, y1, z + 0.12, "wood_boards", WOOD_D)    # bracket (sharafa)


def ayvon(m, x0, x1, z0, z1, y_floor, ye, ncol):
    """Raised ayvon terrace (x0..x1, z0..z1) with a front beam on ncol columns along z0."""
    m.box(x0, 0.0, z0, x1, y_floor - 0.06, z1, "steps", (0.74, 0.72, 0.68, 0), skip=("bottom", "back"))
    m.box(x0, y_floor - 0.06, z0 - 0.04, x1, y_floor, z1, "steps", (0.82, 0.8, 0.76, 0), skip=("bottom",))  # edge slab
    # two steps in the middle
    xm = (x0 + x1) / 2
    for k in range(2):
        hgt = y_floor * (2 - k) / 3
        m.box(xm - 0.7, 0.0, z0 - 0.32 * (k + 1), xm + 0.7, hgt, z0 - 0.32 * k, "steps", (0.78, 0.76, 0.72, 0), skip=("bottom",))
    zc = z0 + 0.22
    cols = [x0 + 0.22 + (x1 - x0 - 0.44) * i / max(1, ncol - 1) for i in range(ncol)]
    for x in cols:
        column(m, x, zc, y_floor, ye - 0.22)
    m.box(x0, ye - 0.22, zc - 0.13, x1, ye - 0.02, zc + 0.13, "wood_boards", WOOD_D)    # beam
    if not kit.SIMPLE:
        # thin rail along the terrace edge between the columns, open at the steps
        for a, b in ((x0 + 0.3, xm - 0.75), (xm + 0.75, x1 - 0.3)):
            if b - a > 0.4:
                m.box(a, y_floor + 0.75, zc - 0.03, b, y_floor + 0.8, zc + 0.03, "wood_boards", WOOD)
                n = int((b - a) / 0.25)
                for k in range(n + 1):
                    x = a + (b - a) * k / max(1, n)
                    if min(abs(x - c) for c in cols) > 0.2:      # not inside a column base
                        m.box(x - 0.02, y_floor, zc - 0.02, x + 0.02, y_floor + 0.75, zc + 0.02, "wood_boards", WOOD, skip=("bottom",))


def supa(m, x0, x1, z0, z1, y):
    """Low wooden day-bench (supa) with a striped kurpacha mattress and two cushions."""
    h = 0.42
    m.box(x0, y, z0, x1, y + h - 0.08, z1, "wood_boards", WOOD, skip=("bottom",))
    m.box(x0 + 0.05, y + h - 0.08, z0 + 0.05, x1 - 0.05, y + h, z1 - 0.05, "plaster", (0.75, 0.18, 0.2, 0), skip=("bottom",))
    n = 6
    for k in range(n):
        xa = x0 + 0.05 + (x1 - x0 - 0.1) * k / n
        xb = xa + (x1 - x0 - 0.1) / n * 0.35
        m.box(xa, y + h, z0 + 0.06, xb, y + h + 0.005, z1 - 0.06, "plaster", (0.95, 0.75, 0.2, 0), skip=("bottom",))
    for xc in (x0 + 0.35, x1 - 0.35):
        m.box(xc - 0.25, y + h + 0.006, z1 - 0.3, xc + 0.25, y + h + 0.3, z1 - 0.08, "plaster", (0.2, 0.35, 0.7, 0), skip=("bottom",))


def pot(m, x, z, y, col=(0.25, 0.55, 0.22, 0)):
    """Clay flower pot with a geranium / basil bush."""
    m.cyl(x, y + 0.004, y + 0.32, z, 0.16, "brick", (0.95, 0.6, 0.42, 0), seg=8)
    m.box(x - 0.2, y + 0.32, z - 0.2, x + 0.2, y + 0.6, z + 0.2, "plaster", col, skip=("bottom",))
    m.box(x - 0.08, y + 0.55, z - 0.08, x + 0.08, y + 0.66, z + 0.08, "plaster", (0.9, 0.2, 0.25, 0), skip=("bottom",))


def carpet(m, x0, x1, z, ytop, ybot):
    """Rug hung over the ayvon rail to air: red field, dark border, medallion."""
    for s in (1, -1):
        zz = z + s * 0.045
        m.box(x0, ybot, zz - 0.012, x1, ytop, zz + 0.012, "plaster", (0.55, 0.08, 0.1, 0))
        m.box(x0 + 0.06, ybot + 0.06, zz + s * 0.012 - 0.004, x1 - 0.06, ytop - 0.06, zz + s * 0.012 + 0.004, "plaster", (0.72, 0.14, 0.14, 0))
        xm, ym = (x0 + x1) / 2, (ytop + ybot) / 2
        m.box(xm - 0.15, ym - 0.12, zz + s * 0.016 - 0.004, xm + 0.15, ym + 0.12, zz + s * 0.016 + 0.004, "plaster", (0.12, 0.2, 0.45, 0))
    m.box(x0, ytop - 0.01, z - 0.06, x1, ytop + 0.02, z + 0.06, "plaster", (0.55, 0.08, 0.1, 0))


def ladder(m, x, z0, y1, out=1):
    """Welded steel ladder to the roof (item 68) against a side wall at x, from the ground to y1."""
    xo = x + out * 0.09
    for z in (z0 - 0.22, z0 + 0.22):
        m.box(xo - 0.025, 0.0, z - 0.02, xo + 0.025, y1 + 0.7, z + 0.02, "rail_steel", (0.4, 0.42, 0.44, 0), skip=("bottom",))
    y = 0.3
    while y < y1 + 0.5:
        m.box(xo - 0.015, y - 0.015, z0 - 0.22, xo + 0.015, y + 0.015, z0 + 0.22, "rail_steel", (0.42, 0.44, 0.46, 0))
        y += 0.32


def dish(m, x, y, z, r=0.42):
    """Satellite dish on a short mast, facing south-ish (+z)."""
    m.cyl(x, y - 0.2, y + 0.5, z - 0.1, 0.025, "aluminium", (0.7, 0.7, 0.7, 0), seg=5, caps=False)
    seg = 10
    c = (x, y + 0.7, z)
    rim = [(x + r * math.cos(math.tau * i / seg), y + 0.7 + r * 0.85 * math.sin(math.tau * i / seg), z + 0.12) for i in range(seg)]
    for i in range(seg):
        m.poly([c, rim[i], rim[(i + 1) % seg]][::-1], "plastic_white", (0.92, 0.92, 0.9, 0))
        m.poly([c, rim[i], rim[(i + 1) % seg]], "plastic_white", (0.8, 0.8, 0.78, 0))
    m.box(x - 0.02, y + 0.68, z + 0.12, x + 0.02, y + 0.72, z + 0.45, "aluminium", (0.6, 0.6, 0.6, 0))


def apricots(m, x0, x1, z0, z1, y):
    """Drying apricots on wooden trays on a flat roof (item 68)."""
    k = 0
    x = x0
    while x + 1.0 <= x1:
        m.box(x, y, z0, x + 0.9, y + 0.05, z1, "wood_boards", WOOD, skip=("bottom",))
        # rows of orange halves
        for j in range(5):
            zz = z0 + 0.1 + (z1 - z0 - 0.2) * j / 4
            m.box(x + 0.06, y + 0.05, zz - 0.06, x + 0.84, y + 0.075, zz + 0.06, "plaster",
                  (0.98, 0.55 + 0.05 * ((k + j) % 3), 0.12, 0), skip=("bottom",))
        x += 1.1
        k += 1


def ayvon_life(m, x0, x1, zf, zw, y, variant):
    """Everyday things on an ayvon between the column line (zf) and the house wall (zw)."""
    if kit.SIMPLE:
        return
    supa(m, x0 + 0.35, x0 + 2.1, zw - 1.0, zw - 0.1, y)
    pot(m, x1 - 0.45, zw - 0.35, y)
    pot(m, x1 - 1.0, zw - 0.3, y, (0.3, 0.6, 0.25, 0))
    if variant % 2 == 0:
        carpet(m, x0 + 0.5, x0 + 1.9, zf + 0.22, y + 0.8, y + 0.12)


def downpipe(m, x, z, ye, zg=None):
    """Rain downpipe at (x, z) from the eave to a kick-out shoe; zg: gutter line it bends out to."""
    if kit.SIMPLE:
        return
    z = z + 0.16                         # clear of the gas line
    m.cyl(x, 0.15, ye - 0.25, z, 0.045, "aluminium", GALV, seg=6, caps=False)
    m.box(x - 0.05, 0.08, z - 0.05, x + 0.05, 0.18, z + 0.16, "aluminium", GALV, skip=("back",))   # shoe
    if zg is not None and zg > z:
        m.box(x - 0.04, ye - 0.27, z - 0.04, x + 0.04, ye - 0.13, zg, "aluminium", GALV)


def antenna(m, x, y, z):
    """Old TV aerial on a steel mast with a guy wire (still on most mahalla roofs)."""
    if kit.SIMPLE:
        return
    m.cyl(x, y, y + 2.4, z, 0.025, "rail_steel", (0.45, 0.45, 0.45, 0), seg=4, caps=False)
    m.box(x - 0.6, y + 2.25, z - 0.012, x + 0.6, y + 2.28, z + 0.012, "rail_steel", (0.5, 0.5, 0.5, 0))
    for k in range(5):
        xx = x - 0.5 + 0.25 * k
        m.box(xx - 0.01, y + 2.28, z - 0.35 + 0.05 * k, xx + 0.01, y + 2.3, z + 0.35 - 0.05 * k, "rail_steel", (0.5, 0.5, 0.5, 0))


def flue(m, x, y, z, h=0.9):
    """Gas boiler flue pipe with a little cap on the roof."""
    m.cyl(x, y - 0.3, y + h, z, 0.06, "aluminium", (0.6, 0.6, 0.6, 0), seg=6, caps=False)
    m.box(x - 0.12, y + h, z - 0.12, x + 0.12, y + h + 0.06, z + 0.12, "aluminium", (0.55, 0.55, 0.55, 0))


def grime(m, W, y0, h=0.42, seed=0):
    """Splash band above the plinth on a wall frame (x -W/2..W/2 at z = 0): rain and street dust darken the
    bottom of every old plastered wall; ragged top edge."""
    n = 1 if kit.SIMPLE else max(2, int(W / 0.7))
    tops = [y0 + h * (0.75 + 0.45 * ((math.sin((i + 1) * 12.9898 + seed * 78.233) * 43758.5453) % 1.0)) for i in range(n + 1)]
    for i in range(n):
        a, b = -W / 2 + W * i / n, -W / 2 + W * (i + 1) / n
        m.poly([(a, y0, 0.006), (b, y0, 0.006), (b, tops[i + 1], 0.006), (a, tops[i], 0.006)], "plaster", GRIME)
        if not kit.SIMPLE and seed % 3 != 1:   # white salt tide line where the damp dries out
            m.poly([(a, tops[i] - 0.02, 0.008), (b, tops[i + 1] - 0.02, 0.008), (b, tops[i + 1] + 0.05, 0.008), (a, tops[i] + 0.06, 0.008)],
                   "plaster", (0.97, 0.96, 0.93, 0))


def paxsa_patch(m, x, y, w, h):
    """Plaster fallen off a paxsa house wall: an irregular patch of clay with a darker broken plaster rim."""
    if kit.SIMPLE:
        return
    pts = [(x, y + h * 0.3), (x + w * 0.35, y), (x + w * 0.8, y + h * 0.1), (x + w, y + h * 0.55), (x + w * 0.75, y + h), (x + w * 0.2, y + h * 0.9)]
    rim = [(px + (px - (x + w / 2)) * 0.08, py + (py - (y + h / 2)) * 0.1) for px, py in pts]
    m.poly([(px, py, 0.002) for px, py in rim], "plaster", (0.7, 0.67, 0.6, 1))
    m.poly([(px, py, 0.004) for px, py in pts], "plaster", PAXSA_C)


def crack_patch(m, x, y, w, h):
    """Plaster fallen off near a corner: a ragged patch of the brick underneath, a little behind the plaster."""
    if kit.SIMPLE:
        return
    m.poly([(x, y + h * 0.2, 0.003), (x + w * 0.7, y, 0.003), (x + w, y + h * 0.45, 0.003), (x + w * 0.8, y + h, 0.003), (x + w * 0.15, y + h * 0.85, 0.003)],
           "brick", (0.78, 0.7, 0.62, 0))


def gas_pipe(m, x0, x1, y=GAS_Y, riser=None, zc=0.12):
    """Yellow street gas line on a wall frame (wall at z = 0): runs the whole frontage on small brackets so it
    meets the neighbours' pipes, drops at `riser` to a meter box and goes into the wall."""
    seg = 4 if kit.SIMPLE else 6
    m.hcyl(x0, x1, y, zc, 0.032, "enamel", GAS, seg=seg)
    if kit.SIMPLE:
        return
    n = max(2, int((x1 - x0) / 1.6))
    for i in range(n + 1):
        x = x0 + 0.05 + (x1 - x0 - 0.1) * i / n
        m.box(x - 0.02, y - 0.06, 0.0, x + 0.02, y - 0.03, zc, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    if riser is not None:
        m.cyl(riser, 1.55, y, zc, 0.026, "enamel", GAS, seg=6, caps=False)
        m.box(riser - 0.13, 1.2, 0.0, riser + 0.13, 1.55, 0.16, "rail_steel", (0.6, 0.62, 0.6, 0), skip=("back",))       # meter box
        m.box(riser - 0.07, 1.36, 0.16, riser + 0.07, 1.46, 0.165, "rubber", (0.3, 0.33, 0.36, 0), skip=("back",))
        m.box(riser - 0.15, 1.55, -0.0, riser + 0.15, 1.58, 0.19, "rail_steel", (0.5, 0.52, 0.5, 0), skip=("back",))     # little rain hood
        m.cyl(riser, 0.95, 1.2, 0.08, 0.022, "enamel", GAS, seg=6, caps=False)                                               # out of the box
        m.box(riser - 0.022, 0.93, 0.0, riser + 0.022, 0.975, 0.1, "enamel", GAS, skip=("back",))                          # into the wall


def gutter(m, x0, x1, z, ye):
    """Half-round galvanised gutter hung under the eave edge at z."""
    if kit.SIMPLE:
        return
    m.hcyl(x0, x1, ye - 0.08, z, 0.065, "aluminium", GALV, seg=6)


def street_life(m, fn, Lb, PL, seed, riser):
    """Street wall extras shared by the plastered houses: splash band, gas line with meter, a fallen plaster
    patch near a corner."""
    s = Mod("x")
    grime(s, Lb, PL, seed=seed)
    # to the model edge: meets the neighbour's pipe; over ganch hoods it runs just under the eaves
    gas_pipe(s, -Lb / 2 - 0.48, Lb / 2 + 0.48, y=3.15 if GANCH else GAS_Y, riser=riser)
    if seed % 2 == 0:
        crack_patch(s, -Lb / 2 + 0.2, 0.8, 0.9, 0.6)
    else:
        crack_patch(s, Lb / 2 - 1.15, 0.85, 0.8, 0.55)
    if PAXSA:
        paxsa_patch(s, -Lb / 6, 1.0, 1.3, 0.85)
        paxsa_patch(s, Lb / 2 - 2.6, 1.9, 0.75, 0.95)
        paxsa_patch(s, -Lb / 2 + 1.4, 0.55, 0.6, 0.45)
    place(m, s, fn)


# ------------------------------------------------------------------ houses

def house_hip(name, L=10.0, W=8.0, roof_col=ROOF_AUTO):
    """h0: the classic one: one storey, hip tin roof, full-length ayvon on four columns. With ABANDON set: an
    empty house (h7): boarded windows, no gas meter, nothing on the ayvon or the roof, bigger plaster damage."""
    m = Mod(name)
    O = 0.5                      # roof overhang
    PL = 0.5                      # plinth / floor height
    YE = 3.45                     # eave
    AY = 2.6                      # ayvon depth
    zb0, zb1 = -W / 2 + O + AY, W / 2 - O          # body z range
    D = zb1 - zb0
    zc = (zb0 + zb1) / 2
    Lb = L - 2 * O
    m.box(-Lb / 2 - 0.04, 0.0, zb0, Lb / 2 + 0.04, PL, zb1 + 0.04, "plinth", PLINTH, skip=("bottom", "back"))
    # street: two small high barred windows
    hs = [(-Lb / 4 - 0.45, 1.5, -Lb / 4 + 0.45, 2.6), (Lb / 4 - 0.45, 1.5, Lb / 4 + 0.45, 2.6)]
    fn = plain_wall(m, "street", Lb, D, Lb, PL, YE - 0.12, hs, zc)
    for h in hs:
        s = Mod("x"); hwin(s, *h, bars_=True); place(m, s, fn)
    street_life(m, fn, Lb, PL, 0, None if ABANDON else Lb / 2 - 0.6)
    if ABANDON:
        s = Mod("x"); crack_patch(s, Lb / 4 - 1.6, 1.6, 1.3, 0.9); crack_patch(s, -0.8, 0.7, 1.1, 0.7); place(m, s, fn)
    # yard: door in the middle, two tall windows with shutters
    dw = 1.5
    hy = [(-dw / 2, PL + 0.02, dw / 2, PL + 2.45), (-Lb / 2 + 0.9, PL + 0.6, -Lb / 2 + 2.3, PL + 2.4), (Lb / 2 - 2.3, PL + 0.6, Lb / 2 - 0.9, PL + 2.4)]
    fn = plain_wall(m, "yard", Lb, D, Lb, PL, YE - 0.12, hy, zc)
    s = Mod("x"); carved_door(s, *[hy[0][0], hy[0][2], hy[0][1], hy[0][3]]); place(m, s, fn)
    for h in hy[1:]:
        s = Mod("x"); hwin(s, *h, shutters=True); place(m, s, fn)
    # sides: one window on the east, blank west
    he = [(-0.6, 1.3, 0.6, 2.5)]
    fn = plain_wall(m, "east", Lb, D, D, PL, YE - 0.12, he, zc)
    s = Mod("x"); hwin(s, *he[0]); grime(s, D, PL, seed=3); place(m, s, fn)
    fn = plain_wall(m, "west", Lb, D, D, PL, YE - 0.12, [], zc)
    s = Mod("x"); grime(s, D, PL, seed=5); place(m, s, fn)
    # plinth band below the walls on the street side, slightly proud
    ayvon(m, -Lb / 2, Lb / 2, -W / 2 + 0.62, zb0, PL, YE, 4)
    if not ABANDON:
        ayvon_life(m, -Lb / 2, Lb / 2, -W / 2 + 0.62, zb0, PL, 0)
    if not kit.SIMPLE and not ABANDON:
        ladder(m, Lb / 2, zb0 + 0.7, YE)
        dish(m, -Lb / 4, YE + 0.5, zc + 0.6)
    eaves(m, -L / 2, L / 2, -W / 2, W / 2, YE)
    gutter(m, -L / 2 + 0.05, L / 2 - 0.05, W / 2 - 0.08, YE)
    hip_roof(m, -L / 2, L / 2, -W / 2, W / 2, YE, 1.55, roof_col)
    downpipe(m, -Lb / 2 + 0.1, zb1, YE, W / 2 - 0.08)
    downpipe(m, Lb / 2 - 0.1, zb1, YE, W / 2 - 0.08)
    if not kit.SIMPLE and not ABANDON:
        flue(m, Lb / 4, YE + 0.9, zc + 0.4)
        antenna(m, -Lb / 4 - 1.2, YE + 1.2, zc - 0.2)
    return m


def house_abandoned(name):
    global ABANDON
    ABANDON = True
    try:
        return house_hip(name, roof_col=(0.5, 0.4, 0.33, 0))       # rusted tin
    finally:
        ABANDON = False


def house_rich(name):
    global RICH
    RICH = True
    try:
        return house_two(name)
    finally:
        RICH = False


def house_site(name, L=11.0, W=8.0):
    """h8: a house being built (qurilayotgan): finished brick ground floor with bare window holes, a concrete
    slab, upper-floor walls half laid, rebar sticking out of the corner columns, steel scaffold on the street
    side, a pallet of bricks and cement bags."""
    m = Mod(name)
    PL, Y1, Y2 = 0.45, 3.2, 4.6         # plinth, slab, top of the half-built upper walls
    O = 0.35
    Lb = L - 2 * O
    zb0, zb1 = -W / 2 + O + 0.6, W / 2 - O
    D = zb1 - zb0
    zc = (zb0 + zb1) / 2
    BRICK = (0.98, 0.9, 0.8, 0)
    m.box(-Lb / 2 - 0.04, 0.0, zb0, Lb / 2 + 0.04, PL, zb1 + 0.04, "plinth", (0.6, 0.6, 0.58, 0), skip=("bottom",))
    for side, Wd in (("street", Lb), ("yard", Lb), ("east", D), ("west", D)):
        lo = [(x - 0.55, 1.2, x + 0.55, 2.6) for x in ((-Lb / 3, 0.0, Lb / 3) if side in ("street", "yard") else (0.0,))]
        if side == "yard":
            lo[1] = (-0.6, PL + 0.02, 0.6, PL + 2.3)
        s = Mod("w"); s.wall(Wd, Y1 - PL, lo, "brick", BRICK, y0=PL, seams=False)
        for h in lo:
            s.reveal(*h, 0.32, "plaster", (0.72, 0.68, 0.62, 0))      # raw cement jambs, dark empty room behind
            s.box(h[0] - 0.08, h[3], 0.0, h[2] + 0.08, h[3] + 0.2, 0.02, "panel", (0.75, 0.74, 0.72, 0), skip=("back",))   # concrete lintel
        up = [(x - 0.55, Y1 + 0.95, x + 0.55, Y2 + 0.5) for x in ((-Lb / 3, Lb / 3) if side in ("street", "yard") else ())]
        s2 = Mod("w"); s2.wall(Wd, Y2 - Y1 - 0.2, [(a, b, c, min(d, Y2 - 0.2)) for a, b, c, d in up], "brick", BRICK, y0=Y1 + 0.2, seams=False)
        place(m, s, face_fn(side, Lb, D, zc)); place(m, s2, face_fn(side, Lb, D, zc))
    # slab with a raw edge
    m.box(-Lb / 2 - 0.08, Y1, zb0 - 0.08, Lb / 2 + 0.08, Y1 + 0.2, zb1 + 0.08, "panel", (0.7, 0.7, 0.68, 0))
    m.poly([(-Lb / 2 + 0.25, Y2, zb1 - 0.25), (Lb / 2 - 0.25, Y2, zb1 - 0.25), (Lb / 2 - 0.25, Y2, zb0 + 0.25), (-Lb / 2 + 0.25, Y2, zb0 + 0.25)],
           "panel", (0.35, 0.34, 0.33, 0))       # dark inside seen over the wall tops
    if not kit.SIMPLE:
        for cx in (-Lb / 2 + 0.15, Lb / 2 - 0.15):                 # corner columns with rebar
            for cz in (zb0 + 0.15, zb1 - 0.15):
                m.box(cx - 0.15, Y2, cz - 0.15, cx + 0.15, Y2 + 0.35, cz + 0.15, "panel", (0.72, 0.72, 0.7, 0), skip=("bottom",))
                for dx in (-0.08, 0.08):
                    for dz in (-0.08, 0.08):
                        m.box(cx + dx - 0.01, Y2 + 0.35, cz + dz - 0.01, cx + dx + 0.01, Y2 + 1.3, cz + dz + 0.01, "rail_steel", (0.42, 0.3, 0.24, 0), skip=("bottom",))
        zs = W / 2 - 0.03                                          # scaffold on the street side, inside the footprint box
        for k in range(5):
            x = -Lb / 2 + 0.3 + (Lb - 0.6) * k / 4
            for z in (zb1 + 0.12, zs):
                m.cyl(x, 0.0, Y2 + 1.0, z, 0.03, "rail_steel", (0.5, 0.52, 0.5, 0), seg=4, caps=False)
        for y in (1.6, Y1 + 0.3, Y2 + 0.9):
            for z in (zb1 + 0.12, zs):
                m.hcyl(-Lb / 2 + 0.25, Lb / 2 - 0.25, y, z, 0.025, "rail_steel", (0.5, 0.52, 0.5, 0), seg=4)
            m.box(-Lb / 2 + 0.3, y + 0.03, zb1 + 0.1, Lb / 2 - 0.3, y + 0.07, zs, "wood_boards", (0.62, 0.5, 0.36, 0))
        # bricks on a pallet and cement bags in the yard
        m.box(-1.6, 0.0, -W / 2 + 0.9, -0.6, 0.12, -W / 2 + 1.9, "wood_boards", (0.55, 0.45, 0.32, 0), skip=("bottom",))
        m.box(-1.55, 0.12, -W / 2 + 0.95, -0.65, 0.9, -W / 2 + 1.85, "brick", BRICK, skip=("bottom",))
        for k in range(4):
            m.box(0.4 + 0.5 * (k % 2), 0.0 + 0.16 * (k // 2), -W / 2 + 0.9, 0.85 + 0.5 * (k % 2), 0.16 + 0.16 * (k // 2), -W / 2 + 1.5,
                  "plaster", (0.82, 0.8, 0.74, 0), skip=("bottom",))
    return m


def house_gable(name, L=11.0, W=8.0, roof_col=ROOF_AUTO):
    """h1: gable asbestos (shifer) roof along x, an L-shaped body: closed room on the west half reaching the yard,
    ayvon on three columns on the east half."""
    m = Mod(name)
    O = 0.5
    PL = 0.45
    YE = 3.3
    AY = 2.5
    Lb = L - 2 * O
    zy = -W / 2 + O                       # yard face of the west room
    zb0, zb1 = zy + AY, W / 2 - O          # main body
    D = zb1 - zb0
    zc = (zb0 + zb1) / 2
    m.box(-Lb / 2 - 0.04, 0.0, zy, Lb / 2 + 0.04, PL, zb1 + 0.04, "plinth", PLINTH, skip=("bottom",))
    # street: three windows with grilles
    hs = [(x - 0.45, 1.45, x + 0.45, 2.55) for x in (-Lb / 3, 0.0, Lb / 3)]
    fn = plain_wall(m, "street", Lb, D, Lb, PL, YE - 0.12, hs, zc)
    for h in hs:
        s = Mod("x"); hwin(s, *h, bars_=True); place(m, s, fn)
    street_life(m, fn, Lb, PL, 1, -Lb / 2 + 0.7)
    # main body yard wall (east half only: the west half is inside the extra room)
    Lh = Lb / 2
    s = Mod("w")
    hy = [(-0.7, PL + 0.02, 0.7, PL + 2.4)]
    hw2 = [(-Lh / 2 + 0.5, PL + 0.6, -Lh / 2 + 1.7, PL + 2.3)]
    s.wall(Lh, YE - 0.12 - PL, hy + hw2, "plaster", PAINT, y0=PL, seams=False)
    d1 = Mod("x"); carved_door(d1, -0.7, 0.7, PL + 0.02, PL + 2.4); place(s, d1, lambda x, y, z: (x, y, z))
    w1 = Mod("x"); hwin(w1, *hw2[0], shutters=True); place(s, w1, lambda x, y, z: (x, y, z))
    place(m, s, lambda x, y, z: (Lh / 2 - x, y, zb0 - z))     # yard-facing, centred on the east half
    # west room: its own yard wall at zy, inner wall facing east toward the ayvon
    s = Mod("w")
    hr = [(-0.6, PL + 0.6, 0.6, PL + 2.3)]
    s.wall(Lh, YE - 0.12 - PL, hr, "plaster", PAINT, y0=PL, seams=False)
    w2 = Mod("x"); hwin(w2, *hr[0], shutters=True); place(s, w2, lambda x, y, z: (x, y, z))
    place(m, s, lambda x, y, z: (-Lh / 2 - x, y, zy - z))
    s = Mod("w")
    s.wall(AY, YE - 0.12 - PL, [], "plaster", PAINT, y0=PL, seams=False)
    place(m, s, lambda x, y, z: (0.0 + z, y, (zy + zb0) / 2 - x))
    # sides
    plain_wall(m, "east", Lb, D, D, PL, YE - 0.12, [], zc)
    s = Mod("w")
    s.wall(zb1 - zy, YE - 0.12 - PL, [(-0.5, 1.3, 0.5, 2.4)], "plaster", PAINT, y0=PL, seams=False)
    w3 = Mod("x"); hwin(w3, -0.5, 1.3, 0.5, 2.4); place(s, w3, lambda x, y, z: (x, y, z))
    place(m, s, lambda x, y, z: (-Lb / 2 - z, y, (zy + zb1) / 2 + x))
    ayvon(m, 0.0, Lb / 2, -W / 2 + 0.62, zb0, PL, YE, 3)
    ayvon_life(m, 0.0, Lb / 2, -W / 2 + 0.62, zb0, PL, 1)
    if not kit.SIMPLE:
        dish(m, Lb / 4, YE + 0.7, -1.2)
    eaves(m, -L / 2, L / 2, -W / 2, W / 2, YE)
    gutter(m, -L / 2 + 0.05, L / 2 - 0.05, W / 2 - 0.08, YE)
    gutter(m, -L / 2 + 0.05, L / 2 - 0.05, -W / 2 + 0.08, YE)
    hip_roof(m, -L / 2, L / 2, -W / 2, W / 2, YE, 1.7, roof_col, gable=True)
    # plastered gable triangles at the ends
    for x, sgn in ((-L / 2 + 0.02, -1), (L / 2 - 0.02, 1)):
        a, b, c = (x, YE, -W / 2), (x, YE, W / 2), (x, YE + 1.7, 0.0)
        m.poly([a, b, c] if sgn < 0 else [b, a, c], "plaster", PAINT)
        if not kit.SIMPLE:   # small vent in the gable
            m.box(x - 0.03, YE + 0.55, -0.25, x + 0.03, YE + 0.95, 0.25, "wood_boards", WOOD_D)
    downpipe(m, Lb / 2 - 0.1, zb1, YE, W / 2 - 0.08)
    if not kit.SIMPLE:
        flue(m, -Lb / 4, YE + 1.0, 1.0)
    return m


def house_flat(name, L=10.0, W=8.0):
    """h2: newer brick house with a flat roof and parapet, PVC-like white windows, and a steel-post ayvon with a
    sloping tin canopy."""
    m = Mod(name)
    PL = 0.45
    YE = 3.5
    AY = 2.4
    zb0, zb1 = -W / 2 + AY, W / 2
    D = zb1 - zb0
    zc = (zb0 + zb1) / 2
    BRICK = (0.98, 0.95, 0.9, 0)
    WHITE = (0.93, 0.93, 0.92, 0)
    m.box(-L / 2 - 0.04, 0.0, zb0, L / 2 + 0.04, PL, zb1 + 0.04, "plinth", PLINTH, skip=("bottom", "back"))

    def bwall(side, Wd, holes):
        s = Mod("w")
        s.wall(Wd, YE - PL, holes, "brick", BRICK, y0=PL, seams=False)
        fn = face_fn(side, L, D, zc)
        place(m, s, fn)
        return fn

    hs = [(-L / 4 - 0.6, 1.2, -L / 4 + 0.6, 2.6), (L / 4 - 0.6, 1.2, L / 4 + 0.6, 2.6)]
    fn = bwall("street", L, hs)
    for h in hs:
        s = Mod("x"); hwin(s, *h, frame=WHITE, bars_=True, wear=False); place(m, s, fn)
    s = Mod("x"); gas_pipe(s, -L / 2 - 0.02, L / 2 + 0.02, y=3.0, riser=L / 2 - 0.7); place(m, s, fn)
    hy = [(-0.7, PL + 0.02, 0.7, PL + 2.4), (-L / 2 + 1.0, PL + 0.5, -L / 2 + 2.6, PL + 2.3), (L / 2 - 2.6, PL + 0.5, L / 2 - 1.0, PL + 2.3)]
    fn = bwall("yard", L, hy)
    s = Mod("x"); carved_door(s, -0.7, 0.7, PL + 0.02, PL + 2.4); place(m, s, fn)
    for h in hy[1:]:
        s = Mod("x"); hwin(s, *h, frame=WHITE); place(m, s, fn)
    bwall("east", D, [])
    he = [(-0.55, 1.3, 0.55, 2.5)]
    fn = bwall("west", D, he)
    s = Mod("x"); hwin(s, *he[0], frame=WHITE); place(m, s, fn)
    # concrete belt + parapet with a coping
    m.box(-L / 2 - 0.05, YE, zb0 - 0.05, L / 2 + 0.05, YE + 0.25, zb1 + 0.05, "panel", (0.85, 0.84, 0.8, 0), skip=("bottom",))
    m.box(-L / 2 - 0.05, YE + 0.25, zb0 - 0.05, L / 2 + 0.05, YE + 0.65, zb0 + 0.12, "brick", BRICK, skip=("bottom",))
    m.box(-L / 2 - 0.05, YE + 0.25, zb1 - 0.12, L / 2 + 0.05, YE + 0.65, zb1 + 0.05, "brick", BRICK, skip=("bottom",))
    m.box(-L / 2 - 0.05, YE + 0.25, zb0 + 0.12, -L / 2 + 0.12, YE + 0.65, zb1 - 0.12, "brick", BRICK, skip=("bottom",))
    m.box(L / 2 - 0.12, YE + 0.25, zb0 + 0.12, L / 2 + 0.05, YE + 0.65, zb1 - 0.12, "brick", BRICK, skip=("bottom",))
    m.poly([(-L / 2 + 0.12, YE + 0.2, zb1 - 0.12), (L / 2 - 0.12, YE + 0.2, zb1 - 0.12), (L / 2 - 0.12, YE + 0.2, zb0 + 0.12), (-L / 2 + 0.12, YE + 0.2, zb0 + 0.12)],
           "bitumen", (0.6, 0.6, 0.6, 0))
    # steel ayvon: floor, 3 posts, sloping canopy
    m.box(-L / 2 + 0.1, 0.0, -W / 2 + 0.05, L / 2 - 0.1, PL, zb0, "steps", (0.78, 0.76, 0.72, 0), skip=("bottom", "back"))
    ya, yb = YE - 0.3, YE + 0.15
    zf = -W / 2 + 0.15
    for i in range(3):
        x = -L / 2 + 0.4 + (L - 0.8) * i / 2
        m.box(x - 0.05, PL, zf - 0.05, x + 0.05, ya, zf + 0.05, "rail_steel", (0.35, 0.38, 0.4, 0), skip=("bottom",))
    m.box(-L / 2 + 0.2, ya - 0.1, zf - 0.06, L / 2 - 0.2, ya, zf + 0.06, "rail_steel", (0.35, 0.38, 0.4, 0))
    top = [(-L / 2 + 0.1, ya, -W / 2), (L / 2 - 0.1, ya, -W / 2), (L / 2 - 0.1, yb, zb0), (-L / 2 + 0.1, yb, zb0)]
    m.poly(top, "corrugated", (0.36, 0.52, 0.62, 0))
    m.poly(top[::-1], "corrugated", (0.3, 0.4, 0.46, 0))
    if not kit.SIMPLE:
        supa(m, -L / 2 + 0.5, -L / 2 + 2.3, zb0 - 1.0, zb0 - 0.1, PL)
        pot(m, L / 2 - 0.6, zb0 - 0.35, PL)
        ladder(m, L / 2, zb0 + 0.8, YE + 0.25)
        apricots(m, -L / 2 + 0.6, L / 2 - 2.0, zb0 + 0.5, zb1 - 0.6, YE + 0.2)
        flue(m, L / 4, YE + 0.3, zc, 1.1)
        # water tank on the roof
        m.cyl(-L / 4, YE + 0.25, YE + 1.2, zc, 0.5, "plastic_white", (0.25, 0.4, 0.7, 0), seg=12)
    return m


def house_two(name, L=11.0, W=8.0, roof_col=ROOF_AUTO):
    """h3: two-storey brick-and-plaster house: ground floor plastered, upper floor brick, a wooden balcony over
    the ayvon on the yard side, hip roof."""
    m = Mod(name)
    O = 0.5
    PL = 0.45
    Y1 = 3.3                      # floor level of the upper storey
    YE = 6.3
    AY = 2.4
    Lb = L - 2 * O
    zb0, zb1 = -W / 2 + O + AY, W / 2 - O
    D = zb1 - zb0
    zc = (zb0 + zb1) / 2
    BRICK = (0.98, 0.95, 0.9, 0)
    m.box(-Lb / 2 - 0.04, 0.0, zb0, Lb / 2 + 0.04, PL, zb1 + 0.04, "plinth", PLINTH, skip=("bottom", "back"))

    def storey(side, Wd, y0, y1, holes, mat, col):
        s = Mod("w")
        s.wall(Wd, y1 - y0, holes, mat, col, y0=y0, seams=False)
        fn = face_fn(side, Lb, D, zc)
        place(m, s, fn)
        return fn

    for side, Wd in (("street", Lb), ("yard", Lb), ("east", D), ("west", D)):
        if side in ("street", "yard"):
            xs = (-Lb / 3, 0.0, Lb / 3)
            lo = [(x - 0.5, 1.4, x + 0.5, 2.6) for x in xs] if side == "street" else \
                 [(-0.7, PL + 0.02, 0.7, PL + 2.4), (-Lb / 3 - 0.6, PL + 0.6, -Lb / 3 + 0.6, PL + 2.3), (Lb / 3 - 0.6, PL + 0.6, Lb / 3 + 0.6, PL + 2.3)]
            up = [(x - 0.55, Y1 + 0.8, x + 0.55, Y1 + 2.3) for x in xs]
            if side == "yard":
                up[1] = (-0.55, Y1 + 0.05, 0.55, Y1 + 2.3)   # balcony door
        else:
            lo = []
            up = [(-0.5, Y1 + 0.9, 0.5, Y1 + 2.2)]
        fn = storey(side, Wd, PL, Y1, lo, "plaster", PAINT)
        if side == "street":
            street_life(m, fn, Wd, PL, 2, Wd / 2 - 0.6)
        elif side in ("east", "west"):
            s = Mod("x"); grime(s, Wd, PL, seed=len(side)); place(m, s, fn)
        for k, h in enumerate(lo):
            s = Mod("x")
            if side == "yard" and k == 0:
                carved_door(s, h[0], h[2], h[1], h[3])
            else:
                hwin(s, *h, bars_=(side == "street"), shutters=(side == "yard"))
            place(m, s, fn)
        if RICH:
            fn = storey(side, Wd, Y1, YE - 0.12, up, "plaster", PAINT)
        else:
            fn = storey(side, Wd, Y1, YE - 0.12, up, "brick", BRICK)
        for h in up:
            s = Mod("x"); hwin(s, *h, frame=(0.94, 0.94, 0.92, 0) if RICH else TEAL, wear=False); place(m, s, fn)
    # belt course between the storeys
    m.box(-Lb / 2 - 0.06, Y1 - 0.12, zb0 - 0.06, Lb / 2 + 0.06, Y1, zb1 + 0.06, "panel", (0.86, 0.85, 0.82, 0), skip=("bottom",))
    # ayvon below, its roof = the balcony floor
    ayvon(m, -Lb / 2, Lb / 2, -W / 2 + 0.62, zb0, PL, Y1, 4)
    ayvon_life(m, -Lb / 2, Lb / 2, -W / 2 + 0.62, zb0, PL, 2)
    m.box(-Lb / 2, Y1 - 0.02, -W / 2 + O + 0.05, Lb / 2, Y1 + 0.12, zb0, "wood_boards", CEIL, skip=("back",))
    if not kit.SIMPLE:
        zr = -W / 2 + O + 0.12
        m.box(-Lb / 2, Y1 + 0.95, zr - 0.04, Lb / 2, Y1 + 1.02, zr + 0.04, "wood_boards", WOOD_D)
        n = int(Lb / 0.18)
        for k in range(n + 1):
            x = -Lb / 2 + Lb * k / n
            m.box(x - 0.025, Y1 + 0.12, zr - 0.025, x + 0.025, Y1 + 0.95, zr + 0.025, "wood_boards", WOOD, skip=("bottom",))
        for x in (-Lb / 2 + 0.2, Lb / 2 - 0.2):   # posts carrying the roof over the balcony
            m.box(x - 0.07, Y1 + 0.12, zr - 0.07, x + 0.07, YE - 0.1, zr + 0.07, "wood_boards", WOOD_D, skip=("bottom",))
    else:
        zr = -W / 2 + O + 0.12
        m.quad((-Lb / 2, Y1 + 0.12, zr), (Lb / 2, Y1 + 0.12, zr), (Lb / 2, Y1 + 1.0, zr), (-Lb / 2, Y1 + 1.0, zr), "wood_boards", WOOD)
    if RICH:   # street portico: two tall white columns, a balcony slab with a balustrade, a small pediment
        zp = zb1 + 0.38
        for x in (-1.3, 1.3):
            m.box(x - 0.24, PL, zp - 0.24, x + 0.24, PL + 0.3, zp + 0.24, "marble", (0.92, 0.9, 0.86, 0), skip=("bottom",))
            m.cyl(x, PL + 0.3, YE - 0.45, zp, 0.17, "marble", (0.95, 0.94, 0.9, 0), seg=12 if not kit.SIMPLE else 6, caps=False)
            m.box(x - 0.24, YE - 0.45, zp - 0.24, x + 0.24, YE - 0.3, zp + 0.24, "marble", (0.92, 0.9, 0.86, 0))
        m.box(-1.8, Y1 - 0.05, zb1, 1.8, Y1 + 0.12, zp + 0.3, "marble", (0.9, 0.88, 0.84, 0))
        m.box(-1.8, YE - 0.3, zb1, 1.8, YE - 0.12, zp + 0.3, "marble", (0.9, 0.88, 0.84, 0))
        if not kit.SIMPLE:
            m.box(-1.8, Y1 + 0.9, zp + 0.22, 1.8, Y1 + 1.0, zp + 0.3, "marble", (0.94, 0.93, 0.9, 0))
            for k in range(15):
                x = -1.7 + 3.4 * k / 14
                m.cyl(x, Y1 + 0.12, Y1 + 0.9, zp + 0.26, 0.035, "marble", (0.94, 0.93, 0.9, 0), seg=6, caps=False)
            m.poly([(-1.9, YE - 0.12, zp + 0.31), (1.9, YE - 0.12, zp + 0.31), (0.0, YE + 0.55, zp + 0.31)], "plaster", (0.95, 0.94, 0.9, 0))
    eaves(m, -L / 2, L / 2, -W / 2, W / 2, YE)
    gutter(m, -L / 2 + 0.05, L / 2 - 0.05, W / 2 - 0.08, YE)
    hip_roof(m, -L / 2, L / 2, -W / 2, W / 2, YE, 1.6, roof_col)
    downpipe(m, -Lb / 2 + 0.1, zb1, YE, W / 2 - 0.08)
    if not kit.SIMPLE:
        flue(m, -Lb / 4, YE + 0.9, zc + 0.3)
        antenna(m, Lb / 4, YE + 1.0, zc)
    return m


def house_ombor(name, L=5.0, W=3.6, brick=False):
    """h10 / h11: yard outbuilding (omborxona, oshxona, garaj) - the small 3-7 m blocks that fill every mahalla
    yard. One room on a low plinth, a painted steel or plank door and one small window on the +z side, a
    mono-pitch tin roof falling to the back (h10, plastered) or a flat bitumen roof behind a low brick
    parapet (h11, raw brick). Deep 0.3 m reveals and a proud lintel like the houses."""
    m = Mod(name)
    O = 0.25
    PL = 0.3
    YF, YB = 2.75, 2.35            # eave at the front / back (mono-pitch)
    Lb, Wb = L - 2 * O, W - 2 * O
    D, zc = Wb, 0.0
    col = (0.93, 0.6, 0.42, 0) if brick else PAINT
    wm = "brick" if brick else "plaster"
    ye = 2.6 if brick else YB
    m.box(-Lb / 2 - 0.03, 0.0, -Wb / 2 - 0.03, Lb / 2 + 0.03, PL, Wb / 2 + 0.03, "plinth", PLINTH, skip=("bottom",))

    def w(side, Wd, holes, y1):
        s = Mod("w")
        s.wall(Wd, y1 - PL, holes, wm, col, y0=PL, seams=False)
        fn = face_fn(side, Lb, D, zc)
        place(m, s, fn)
        return fn

    dx = -Lb / 2 + 0.55 if Lb > 3.2 else -0.5
    door = (dx, PL + 0.02, dx + 1.0, PL + 2.05)
    wx = min(Lb / 2 - 0.5, dx + 2.4)
    win = (wx - 0.75, 1.25, wx, 2.05)
    holes = [door] + ([win] if wx - 0.75 > dx + 1.25 else [])
    fn = w("street", Lb, holes, 2.6 if brick else YF - 0.1)
    s = Mod("x")
    d = 0.3
    s.reveal(door[0], door[1], door[2], door[3], d, wm, col)
    if brick:   # painted steel door with a rail and a hasp
        s.box(door[0], door[1], -d + 0.05, door[2], door[3], -d + 0.09, "door_steel", (0.32, 0.4, 0.46, 0), skip=("back",))
        s.box(door[0] + 0.05, door[1] + 1.0, -d + 0.09, door[2] - 0.05, door[1] + 1.05, -d + 0.11, "rail_steel", (0.3, 0.34, 0.36, 0), skip=("back",))
    else:       # plank door, two ledges
        s.box(door[0], door[1], -d + 0.05, door[2], door[3], -d + 0.09, "wood_boards", WOOD, skip=("back",))
        for yy in (door[1] + 0.35, door[3] - 0.35):
            s.box(door[0] + 0.06, yy - 0.06, -d + 0.09, door[2] - 0.06, yy + 0.06, -d + 0.12, "wood_boards", WOOD_D, skip=("back",))
    s.box(door[0] - 0.1, door[3], 0.0, door[2] + 0.1, door[3] + 0.14, 0.04, wm if brick else "plaster", LINTEL if not brick else (0.8, 0.5, 0.36, 0), skip=("back",))
    if len(holes) > 1:
        hwin(s, *win, frame=WOOD_D if not brick else (0.9, 0.9, 0.88, 0), bars_=brick, wear=not brick)
    if not brick:
        grime(s, Lb, PL, seed=7)
    place(m, s, fn)
    fn = w("yard", Lb, [], ye)
    if not brick:
        s = Mod("x"); grime(s, Lb, PL, seed=9); crack_patch(s, Lb / 4, 1.2, 0.9, 0.6); place(m, s, fn)
    for side in ("east", "west"):
        if brick:
            w(side, D, [], ye)
        else:   # gable side follows the roof slope: wall up to the back eave plus a sloped strip
            fn = w(side, D, [], YB)
            s = Mod("x")
            s.poly([(-D / 2, YB, 0.0), (D / 2, YB, 0.0), (D / 2, YB + (YF - YB) * (0.5 + (0.5 if side == "west" else -0.5)), 0.0),
                    (-D / 2, YB + (YF - YB) * (0.5 - (0.5 if side == "west" else -0.5)), 0.0)], "plaster", col)
            place(m, s, fn)
    if brick:
        # flat roof: concrete slab edge, bitumen, low parapet with a coping
        m.box(-Lb / 2 - 0.05, 2.6, -Wb / 2 - 0.05, Lb / 2 + 0.05, 2.78, Wb / 2 + 0.05, "panel", (0.8, 0.79, 0.76, 0), skip=("bottom",))
        m.poly([(-Lb / 2, 2.79, Wb / 2), (Lb / 2, 2.79, Wb / 2), (Lb / 2, 2.79, -Wb / 2), (-Lb / 2, 2.79, -Wb / 2)], "bitumen", (0.55, 0.55, 0.55, 0))
        m.box(-Lb / 2 - 0.05, 2.78, Wb / 2 - 0.1, Lb / 2 + 0.05, 3.05, Wb / 2 + 0.05, "brick", col, skip=("bottom",))
        if not kit.SIMPLE:
            m.box(-Lb / 2 + 0.3, 2.79, -Wb / 2 + 0.3, -Lb / 2 + 1.3, 2.95, -Wb / 2 + 0.9, "wood_boards", (0.5, 0.44, 0.36, 0))   # stacked planks
    else:
        rc = (0.6, 0.6, 0.58, 0)
        top = [(-L / 2, YF + 0.04, W / 2), (L / 2, YF + 0.04, W / 2), (L / 2, YB - 0.04, -W / 2), (-L / 2, YB - 0.04, -W / 2)]
        m.poly(top, "corrugated", rc)
        m.poly(top[::-1], "wood_boards", CEIL)
        m.box(-L / 2, YF - 0.08, W / 2 - 0.03, L / 2, YF + 0.04, W / 2, "paint_white", (0.8, 0.78, 0.74, 0), skip=("back", "top", "bottom"))
        if not kit.SIMPLE:
            flue(m, Lb / 4, YB + 0.25, -Wb / 4, 0.7)
    return m


def flags(fn, ganch=False, paxsa=False):
    """Build fn with the GANCH / PAXSA facade flags set (reset afterwards)."""
    def run(n):
        global GANCH, PAXSA
        GANCH, PAXSA = ganch, paxsa
        try:
            return fn(n)
        finally:
            GANCH = PAXSA = False
    return run


# ------------------------------------------------------------------ street-front old-city houses (h12, h13)
# Reference (view-only): alamy 2JKFPRG "Tashkent, December 2020, residents of the mahalla of the Old City in winter"
# https://www.alamy.com/tashkent-uzbekistan-december-2020-residents-of-the-mahalla-of-the-old-city-in-winter-image476705588.html
# The house wall IS the street wall: cream plaster on a dark red socle, big windows deep in the wall behind white
# steel grilles (diagonal or sunburst), dark wooden double door under a little tin hood, a deep eave lined with white
# boards, galvanised gutter and downpipe, the yellow gas pipe on brackets that jumps over the door in a "goalpost".

SOCLE_RED = (0.54, 0.21, 0.18, 0)
SOCLE_GREY = (0.6, 0.6, 0.58, 0)
GRILLE = (0.92, 0.92, 0.9, 0)          # white painted steel
FRAME_W = (0.93, 0.92, 0.88, 0)        # white window frame
FRAME_B = (0.33, 0.2, 0.13, 0)         # dark brown frame / door
DOOR_W = (0.62, 0.4, 0.24, 0)    # painted brown street door (paint_white region: colour reads as given)
DOOR_D = (0.5, 0.31, 0.19, 0)
SOFFIT_W = (0.9, 0.89, 0.86, 0)


def bar(m, x0, y0, x1, y1, w, z0, z1, mat="paint_white", col=GRILLE):
    """Square steel bar in a wall frame (wall at z = 0) from (x0, y0) to (x1, y1): front face at z1, two sides."""
    dx, dy = x1 - x0, y1 - y0
    ln = math.hypot(dx, dy)
    if ln < 1e-4:
        return
    nx, ny = -dy / ln * w / 2, dx / ln * w / 2
    a, b, c, d = (x0 - nx, y0 - ny), (x1 - nx, y1 - ny), (x1 + nx, y1 + ny), (x0 + nx, y0 + ny)
    m.poly([(a[0], a[1], z1), (b[0], b[1], z1), (c[0], c[1], z1), (d[0], d[1], z1)], mat, col)
    if kit.SIMPLE:
        return
    m.poly([(d[0], d[1], z1), (c[0], c[1], z1), (c[0], c[1], z0), (d[0], d[1], z0)], mat, col)
    m.poly([(b[0], b[1], z1), (a[0], a[1], z1), (a[0], a[1], z0), (b[0], b[1], z0)], mat, col)


def _clip_line(px, py, ux, uy, x0, y0, x1, y1):
    """Segment of the infinite line p + t*u inside the rectangle, or None."""
    t0, t1 = -1e9, 1e9
    for p, u, lo, hi in ((px, ux, x0, x1), (py, uy, y0, y1)):
        if abs(u) < 1e-9:
            if not lo <= p <= hi:
                return None
            continue
        ta, tb = (lo - p) / u, (hi - p) / u
        t0, t1 = max(t0, min(ta, tb)), min(t1, max(ta, tb))
    if t1 - t0 < 0.05:
        return None
    return (px + ux * t0, py + uy * t0, px + ux * t1, py + uy * t1)


def grille(m, x0, y0, x1, y1, kind):
    """Decorative white window grille standing 4 cm off the wall in front of the reveal: a frame and either a
    diagonal lattice ('diag') or a sunburst rising from the bottom middle with a half ring ('sun')."""
    z0, z1 = 0.015, 0.05
    w = 0.03 if kit.SIMPLE else 0.022
    e = 0.04
    X0, Y0, X1, Y1 = x0 - e, y0 - e, x1 + e, y1 + e
    for k, a in enumerate(((X0, Y0, X1, Y0), (X1, Y0, X1, Y1), (X1, Y1, X0, Y1), (X0, Y1, X0, Y0))):
        bar(m, *a, 0.04, z0, z1 + (0.012 if k % 2 else 0.006))      # sides proud of top/bottom: no coplanar corners
    if kit.SIMPLE:
        return
    if kind == "diag":
        sp = 0.3
        for sgn in (1, -1):
            n = int((X1 - X0 + Y1 - Y0) / sp) + 2
            for k in range(-n, n + 1):
                seg = _clip_line(X0 + k * sp, Y0, sgn * 0.7071, 0.7071, X0, Y0, X1, Y1)
                if seg:
                    bar(m, *seg, w, z0 + (0.006 if sgn > 0 else 0.0), z1 - (0.0 if sgn > 0 else 0.006))
    else:
        cx, cy = (X0 + X1) / 2, Y0
        r = min(0.38, (X1 - X0) * 0.3)
        for k in range(1, 9):              # rays between the half ring and the frame
            a = math.pi * k / 9
            ux, uy = math.cos(a), math.sin(a)
            seg = _clip_line(cx + ux * r, cy + uy * r, ux, uy, X0, Y0, X1, Y1)
            if seg:
                sx, sy = cx + ux * r, cy + uy * r
                ex, ey = (seg[2], seg[3]) if (seg[2] - sx) * ux + (seg[3] - sy) * uy > 0 else (seg[0], seg[1])
                bar(m, sx, sy, ex, ey, w, z0, z1)
        n = 10
        pts = [(cx + r * math.cos(math.pi * i / n), cy + r * math.sin(math.pi * i / n)) for i in range(n + 1)]
        for i in range(n):
            bar(m, *pts[i], *pts[i + 1], 0.03, z0 + 0.003, z1 + 0.003 + 0.0015 * (i % 2))
        bar(m, X0, (Y0 + Y1) * 0.5 + 0.2, X1, (Y0 + Y1) * 0.5 + 0.2, w, z0 + 0.008, z1 - 0.008)


def gas_run(m, x0, x1, y, gap=None, top=None, riser=None, zc=0.13):
    """Yellow gas line on brackets along a wall frame; gap=(a, b): it rises over a door to `top` and comes down
    again (the 'goalpost' every old-city door has); riser: meter box drop."""
    seg = 4 if kit.SIMPLE else 6
    runs = [(x0, x1)] if gap is None else [(x0, gap[0] - 0.04), (gap[1] + 0.04, x1)]
    for a, b in runs:
        m.hcyl(a, b, y, zc, 0.032, "enamel", GAS, seg=seg)
    if gap is not None:
        for x in gap:
            m.cyl(x, y + 0.04, top - 0.04, zc, 0.032, "enamel", GAS, seg=seg, caps=False)
            for yy in (y, top):         # elbow fitting
                m.box(x - 0.04, yy - 0.04, zc - 0.04, x + 0.04, yy + 0.04, zc + 0.04, "enamel", GAS, skip=("back",))
        m.hcyl(gap[0] + 0.04, gap[1] - 0.04, top, zc, 0.032, "enamel", GAS, seg=seg)
    if kit.SIMPLE:
        return
    n = max(2, int((x1 - x0) / 1.5))
    for i in range(n + 1):
        x = x0 + 0.1 + (x1 - x0 - 0.2) * i / n
        if gap is not None and gap[0] - 0.1 < x < gap[1] + 0.1:
            continue
        m.box(x - 0.02, y - 0.06, 0.0, x + 0.02, y - 0.035, zc, "rail_steel", (0.4, 0.4, 0.4, 0), skip=("back",))
    if riser is not None:
        m.cyl(riser, 1.6, y - 0.03, zc, 0.026, "enamel", GAS, seg=6, caps=False)
        m.box(riser - 0.14, 1.25, 0.0, riser + 0.14, 1.6, 0.17, "rail_steel", (0.62, 0.64, 0.62, 0), skip=("back",))   # meter box
        m.box(riser - 0.08, 1.4, 0.17, riser + 0.08, 1.5, 0.176, "rubber", (0.3, 0.33, 0.36, 0), skip=("back",))
        m.box(riser - 0.16, 1.6, 0.0, riser + 0.16, 1.63, 0.2, "rail_steel", (0.5, 0.52, 0.5, 0), skip=("back",))


def socle(m, W, holes, h, col, seed):
    """Painted socle band (dark red or grey oil paint) 3 cm proud of the plaster, broken at door holes, with a
    plaster drip moulding on top and a dusty bottom edge."""
    edges = [-W / 2]
    for (a, _, b, _) in sorted(holes):
        edges += [a, b]
    edges.append(W / 2)
    for i in range(0, len(edges), 2):
        a, b = edges[i], edges[i + 1]
        if b - a < 0.05:
            continue
        m.box(a, 0.0, 0.0, b, h, 0.03, "plaster", col, skip=("back", "bottom"))
        m.box(a, h, 0.0, b, h + 0.05, 0.045, "plaster", LINTEL, skip=("back", "bottom"))
        if not kit.SIMPLE:
            m.poly([(a, 0.0, 0.032), (b, 0.0, 0.032), (b, 0.16 + 0.05 * ((seed + i) % 3), 0.032), (a, 0.2, 0.032)], "plaster",
                   (col[0] * 0.78, col[1] * 0.76, col[2] * 0.74, 0))
            # chipped paint: two small plaster-coloured flakes
            for k in range(2):
                fx = a + (b - a) * (0.25 + 0.5 * k) + 0.2 * math.sin(seed * 3.1 + i + k)
                fy = 0.35 + 0.3 * ((seed + k * 7 + i) % 5) / 5
                if a + 0.1 < fx < b - 0.35:
                    m.poly([(fx, fy, 0.032), (fx + 0.22, fy - 0.03, 0.032), (fx + 0.28, fy + 0.1, 0.032), (fx + 0.05, fy + 0.14, 0.032)], "plaster",
                           (0.86, 0.82, 0.74, 0))


def door_hood(m, x0, x1, y):
    """Little tin hood over a street door: corrugated sheet sloping out on two steel brackets."""
    m.poly([(x0 - 0.25, y + 0.32, 0.0), (x0 - 0.25, y, 0.62), (x1 + 0.25, y, 0.62), (x1 + 0.25, y + 0.32, 0.0)][::-1], "corrugated", ROOF_AUTO)
    m.poly([(x0 - 0.25, y + 0.32, 0.003), (x1 + 0.25, y + 0.32, 0.003), (x1 + 0.25, y, 0.62), (x0 - 0.25, y, 0.62)][::-1], "aluminium", (0.6, 0.6, 0.58, 0))
    if kit.SIMPLE:
        return
    for x in (x0 - 0.1, x1 + 0.1):
        m.box(x - 0.015, y - 0.4, 0.0, x + 0.015, y - 0.01, 0.04, "rail_steel", (0.3, 0.3, 0.3, 0), skip=("back",))
        m.box(x - 0.015, y - 0.04, 0.04, x + 0.015, y - 0.01, 0.6, "rail_steel", (0.3, 0.3, 0.3, 0), skip=("back",))


def ac_unit(m, x, y):
    """Split air-conditioner outdoor unit on wall brackets (wall frame), with its fan grille and a drain hose."""
    m.box(x - 0.4, y, 0.12, x + 0.4, y + 0.55, 0.4, "plastic_white", (0.9, 0.9, 0.88, 0))
    if kit.SIMPLE:
        return
    m.box(x - 0.15, y + 0.08, 0.4, x + 0.3, y + 0.47, 0.405, "rubber", (0.3, 0.31, 0.32, 0), skip=("back",))
    for k in range(5):
        yy = y + 0.1 + 0.08 * k
        m.box(x - 0.15, yy, 0.405, x + 0.3, yy + 0.015, 0.415, "plastic_white", (0.85, 0.85, 0.83, 0), skip=("back",))
    for xx in (x - 0.3, x + 0.3):
        m.box(xx - 0.02, y - 0.04, 0.0, xx + 0.02, y, 0.42, "rail_steel", (0.35, 0.35, 0.35, 0))
    m.cyl(x - 0.35, y - 0.9, y, 0.2, 0.012, "rubber", (0.2, 0.2, 0.2, 0), seg=4, caps=False)


def house_street(name, two=False, L=11.0, W=8.0, roof_col=ROOF_AUTO):
    """h12 (one storey) / h13 (two storeys): old-city house built right on the street line (see the reference
    above). Street side: socle, two or three big grilled windows (h12 diagonal, h13 sunburst below and plain white
    frames above), door under a tin hood with the gas goalpost, deep white-lined eave. Yard side: ayvon (h12) or a
    plain wall with doors and windows (h13)."""
    m = Mod(name)
    seed = sum(map(ord, name))
    OS, O = 0.75, 0.45                 # eave overhang on the street side, elsewhere
    PL = 0.3
    Y1 = 3.35                          # upper floor level (h13)
    YE = 6.5 if two else 3.65
    AY = 0.0 if two else 2.4
    zb0, zb1 = -W / 2 + O + AY, W / 2 - OS
    D = zb1 - zb0
    zc = (zb0 + zb1) / 2
    Lb = L - 2 * O
    soc_col = SOCLE_GREY if two else SOCLE_RED
    frame = FRAME_W if two else FRAME_B
    m.box(-Lb / 2 - 0.04, 0.0, zb0, Lb / 2 + 0.04, PL, zb1 - 0.02, "plinth", PLINTH, skip=("bottom", "back", "front"))
    # ---- street side
    dw = 1.5
    dx = -Lb / 2 + 1.6 if two else Lb / 2 - 2.1       # door near one end, never in the middle
    door = (dx - dw / 2, 0.05, dx + dw / 2, 2.45)
    wins = []
    free = [(-Lb / 2 + 0.6, door[0] - 0.5), (door[2] + 0.5, Lb / 2 - 0.6)]
    for a, b in free:
        n = int((b - a + 0.6) / 2.4)
        for k in range(n):
            c = a + (b - a) * (k + 0.5) / n
            wins.append((c - 0.62, 1.05, c + 0.62, 2.7))
    fn = plain_wall(m, "street", Lb, D, Lb, 0.0, YE - 0.12, [door] + wins + ([(w[0], Y1 + 0.85, w[2], Y1 + 2.45) for w in wins] +
                                                                          [(door[0] + 0.1, Y1 + 0.85, door[2] - 0.1, Y1 + 2.45)] if two else []), zc)
    s = Mod("x")
    socle(s, Lb, [door], 0.95, soc_col, seed)
    carved_door(s, door[0], door[2], door[1], door[3], frame=FRAME_B, wood=DOOR_W, wood_d=DOOR_D, mat="paint_white", d=0.16)
    s.box(door[0] - 0.15, 0.0, 0.0, door[2] + 0.15, 0.035, 0.42, "steps", (0.72, 0.7, 0.66, 0), skip=("bottom", "back"))
    door_hood(s, door[0], door[2], door[3] + 0.18)
    for k, w in enumerate(wins):
        hwin(s, *w, frame=frame, bars_=False, wear=True)
        grille(s, *w, "sun" if two else "diag")
    gy = Y1 - 0.3 if two else YE - 0.55
    gas_run(s, -Lb / 2 - 0.44, Lb / 2 + 0.44, gy - 0.5 if two else 2.95, gap=None if two else (door[0] - 0.3, door[2] + 0.3),
            top=gy, riser=door[2] + 0.45 if door[2] + 0.45 < Lb / 2 - 0.3 else door[0] - 0.45)
    if two:
        s.box(-Lb / 2, Y1 - 0.15, 0.0, Lb / 2, Y1 + 0.05, 0.07, "plaster", LINTEL, skip=("back",))        # string course
        ups = [(w[0], Y1 + 0.85, w[2], Y1 + 2.45) for w in wins] + [(door[0] + 0.1, Y1 + 0.85, door[2] - 0.1, Y1 + 2.45)]
        for w in ups:
            hwin(s, *w, frame=FRAME_W, wear=True)
        if seed % 2 == 0 and len(ups) > 1:
            u = ups[1]
            ac_unit(s, u[2] + 0.75 if u[2] + 1.2 < Lb / 2 else u[0] - 0.75, Y1 + 1.2)
        if not kit.SIMPLE:
            dish(m, Lb / 2 - 0.8, YE - 1.0, zb1 + 0.35, r=0.36)
    crack_patch(s, (-Lb / 2 + 0.3) if seed % 2 else (Lb / 2 - 1.4), 1.6 if not two else 4.2, 0.9, 0.55)
    place(m, s, fn)
    # ---- yard side
    if two:
        hy = [(-0.75, PL + 0.02, 0.75, PL + 2.45), (-Lb / 2 + 0.9, PL + 0.6, -Lb / 2 + 2.3, PL + 2.4), (Lb / 2 - 2.3, PL + 0.6, Lb / 2 - 0.9, PL + 2.4),
              (-Lb / 2 + 0.9, Y1 + 0.8, -Lb / 2 + 2.3, Y1 + 2.4), (Lb / 2 - 2.3, Y1 + 0.8, Lb / 2 - 0.9, Y1 + 2.4), (-0.6, Y1 + 0.8, 0.6, Y1 + 2.4)]
    else:
        hy = [(-0.75, PL + 0.02, 0.75, PL + 2.45), (-Lb / 2 + 0.9, PL + 0.6, -Lb / 2 + 2.3, PL + 2.4), (Lb / 2 - 2.3, PL + 0.6, Lb / 2 - 0.9, PL + 2.4)]
    fn = plain_wall(m, "yard", Lb, D, Lb, PL, YE - 0.12, hy, zc)
    s = Mod("x")
    carved_door(s, hy[0][0], hy[0][2], hy[0][1], hy[0][3])
    for h in hy[1:]:
        hwin(s, *h, shutters=h[1] < Y1, wear=False)
    if two:
        s.box(-Lb / 2, Y1 - 0.15, 0.0, Lb / 2, Y1 + 0.05, 0.07, "plaster", LINTEL, skip=("back",))
    place(m, s, fn)
    if not two:
        ayvon(m, -Lb / 2, Lb / 2, -W / 2 + 0.62, zb0, PL, YE, 4)
        ayvon_life(m, -Lb / 2, Lb / 2, -W / 2 + 0.62, zb0, PL, seed)
    else:
        m.box(-0.9, 0.0, zb0 - 0.6, 0.9, PL, zb0, "steps", (0.76, 0.74, 0.7, 0), skip=("bottom", "back"))
    # ---- ends: blank walls with a splash band (the neighbour builds against them)
    for side in ("east", "west"):
        holes = [(-0.55, Y1 + 0.9, 0.55, Y1 + 2.2)] if two and side == "east" else []
        fn = plain_wall(m, side, Lb, D, D, PL, YE - 0.12, holes, zc)
        s = Mod("x")
        grime(s, D, PL, seed=seed + len(side))
        for h in holes:
            hwin(s, *h, frame=FRAME_W, wear=False)
        place(m, s, fn)
    # ---- eaves, gutter, roof
    eaves(m, -L / 2, L / 2, -W / 2, W / 2, YE, col=SOFFIT_W, soffit=SOFFIT_W)
    gutter(m, -L / 2 + 0.05, L / 2 - 0.05, W / 2 - 0.08, YE)
    hip_roof(m, -L / 2, L / 2, -W / 2, W / 2, YE, 1.25 if two else 1.15, roof_col)
    downpipe(m, -Lb / 2 + 0.12, zb1, YE, W / 2 - 0.08)
    downpipe(m, Lb / 2 - 0.12, zb1, YE, W / 2 - 0.08)
    if not kit.SIMPLE:
        antenna(m, -Lb / 4, YE + 0.75, zc - 0.4)
        flue(m, Lb / 4 + 0.6, YE + 0.7, zc - 0.6)
    return m


HOUSES = [
    ("h0", flags(lambda n: house_hip(n), ganch=True)),
    ("h1", flags(lambda n: house_gable(n), paxsa=True)),
    ("h2", lambda n: house_flat(n)),
    ("h3", lambda n: house_two(n)),
    ("h4", flags(lambda n: house_hip(n), paxsa=True)),
    ("h5", flags(lambda n: house_gable(n), ganch=True)),
    ("h6", flags(lambda n: house_hip(n), paxsa=True)),
    ("h7", house_abandoned),                                               # empty, boarded up
    ("h8", house_site),                                                    # under construction
    ("h9", flags(house_rich, ganch=True)),                                                  # rich two-storey hovli
    ("h10", lambda n: house_ombor(n)),                                     # yard outbuilding, plaster, tin
    ("h11", lambda n: house_ombor(n, brick=True)),                         # yard outbuilding, raw brick
    ("h12", lambda n: house_street(n)),                                    # street-front, one storey, red socle
    ("h13", lambda n: house_street(n, two=True)),                          # street-front, two storeys, grey socle
]
# footprint each model is built for (x = long side, z = depth) and its eave height: bld_kit scales to the OBB
DIMS = {"h0": (10.0, 8.0, 3.45), "h1": (11.0, 8.0, 3.3), "h2": (10.0, 8.0, 3.5), "h3": (11.0, 8.0, 6.3), "h4": (10.0, 8.0, 3.45)}


def house_far(name, kind, L, W, ye, hr, roof_col):
    """Far LOD (~40 tris, beyond LO_FAR): plastered box on a plinth, dark ayvon recess, window patches, roof."""
    m = Mod(name)
    AY = 2.5
    z0, z1 = -W / 2 + AY, W / 2 - 0.3
    x0, x1 = -L / 2 + 0.3, L / 2 - 0.3
    m.box(x0, 0.0, z0, x1, 0.5, z1, "plinth", PLINTH, skip=("bottom",))
    m.box(x0, 0.5, z0, x1, ye, z1, "plaster", PAINT, skip=("bottom", "top"))
    # ayvon: floor and a dark recess plane behind the column line
    m.box(x0, 0.0, -W / 2 + 0.6, x1, 0.5, z0, "steps", (0.74, 0.72, 0.68, 0), skip=("bottom", "back"))
    m.quad((x1, 0.5, -W / 2 + 0.75), (x0, 0.5, -W / 2 + 0.75), (x0, ye - 0.2, -W / 2 + 0.75), (x1, ye - 0.2, -W / 2 + 0.75), "wood_boards", WOOD_D)
    # window patches on the street side
    for x in (-L / 4, L / 4):
        m.quad((x - 0.45, 1.5, z1 + 0.01), (x + 0.45, 1.5, z1 + 0.01), (x + 0.45, 2.6, z1 + 0.01), (x - 0.45, 2.6, z1 + 0.01), "rubber", (0.35, 0.4, 0.45, 0))
    if kind == "flat":
        m.box(-L / 2, ye, z0, L / 2, ye + 0.6, z1 + 0.3, "brick", (0.98, 0.95, 0.9, 0), skip=("bottom",))
        m.quad((x1, ye, -W / 2), (x0, ye, -W / 2), (x0, ye + 0.3, z0), (x1, ye + 0.3, z0), "corrugated", (0.36, 0.52, 0.62, 0))
    else:
        m.poly([(-L / 2, ye, -W / 2), (L / 2, ye, -W / 2), (L / 2, ye, W / 2), (-L / 2, ye, W / 2)], "wood_boards", CEIL)
        hip_roof(m, -L / 2, L / 2, -W / 2, W / 2, ye, hr, roof_col, gable=(kind == "gable"))
        if kind == "gable":
            for x, sgn in ((-L / 2 + 0.02, -1), (L / 2 - 0.02, 1)):
                a, b, c = (x, ye, -W / 2), (x, ye, W / 2), (x, ye + hr, 0.0)
                m.poly([a, b, c] if sgn < 0 else [b, a, c], "plaster", PAINT)
    return m


FAR = {"h0": ("hip", 10.0, 8.0, 3.45, 1.55, ROOF_AUTO), "h1": ("gable", 11.0, 8.0, 3.3, 1.7, ROOF_AUTO),
       "h2": ("flat", 10.0, 8.0, 3.5, 0.0, None), "h3": ("hip", 11.0, 8.0, 6.3, 1.6, ROOF_AUTO),
       "h4": ("hip", 10.0, 8.0, 3.45, 1.55, ROOF_AUTO)}


def _proj(pts):
    """Same projection axes as kit.to_bpy: (u, v) metres for a face."""
    ax = [pts[1][k] - pts[0][k] for k in range(3)]
    bx = [pts[2][k] - pts[0][k] for k in range(3)]
    n = (ax[1] * bx[2] - ax[2] * bx[1], ax[2] * bx[0] - ax[0] * bx[2], ax[0] * bx[1] - ax[1] * bx[0])
    a = [abs(t) for t in n]
    if a[1] >= a[0] and a[1] >= a[2]:
        return lambda p: (p[0] + 2.0, p[2] + 2.0)
    if a[0] >= a[2]:
        return lambda p: (p[2] + 2.0, p[1])
    return lambda p: (p[0] + 2.0, p[1])


def _clip(poly, k, c, keep_ge):
    """Clip a convex polygon of (pt3, uv) pairs to uv[k] >= c (keep_ge) or <= c."""
    out = []
    n = len(poly)
    for i in range(n):
        P, Q = poly[i], poly[(i + 1) % n]
        pin = (P[1][k] >= c) if keep_ge else (P[1][k] <= c)
        qin = (Q[1][k] >= c) if keep_ge else (Q[1][k] <= c)
        if pin:
            out.append(P)
        if pin != qin:
            t = (c - P[1][k]) / (Q[1][k] - P[1][k])
            out.append((tuple(P[0][j] + (Q[0][j] - P[0][j]) * t for j in range(3)),
                        tuple(P[1][j] + (Q[1][j] - P[1][j]) * t for j in range(2))))
    return out


def tile_uv(m, cell=4.0):
    """Atlas regions are 4 m squares and kit.to_bpy clamps UVs at the edge, which streaks any face bigger than
    a module. Split every atlas face along a 4 m grid in its projection and give each piece explicit
    region-local UVs, so 10 m walls and roofs tile like the real material."""
    nv, nf = [], []
    for idx, mat, uvs, col in m.f:
        pts = [m.v[i] for i in idx]
        if mat in ("glass", "sign") or len(pts) < 3:
            i0 = len(nv); nv.extend(pts); nf.append((list(range(i0, i0 + len(pts))), mat, uvs, col)); continue
        pr = _proj(pts)
        poly = [(p, pr(p)) for p in pts]
        us = [q[1][0] for q in poly]; vs = [q[1][1] for q in poly]
        for ci in range(math.floor(min(us) / cell), math.floor((max(us) - 1e-6) / cell) + 1):
            a = _clip(_clip(poly, 0, ci * cell, True), 0, (ci + 1) * cell, False)
            if len(a) < 3:
                continue
            for cj in range(math.floor(min(vs) / cell), math.floor((max(vs) - 1e-6) / cell) + 1):
                b = _clip(_clip(a, 1, cj * cell, True), 1, (cj + 1) * cell, False)
                if len(b) < 3:
                    continue
                i0 = len(nv)
                nv.extend(q[0] for q in b)
                nf.append((list(range(i0, i0 + len(b))), mat, [(q[1][0] - ci * cell, q[1][1] - cj * cell) for q in b], col))
    m.v, m.f = nv, nf
    return m


def house_mods():
    """Full + light variants of every house."""
    out = []
    for name, fn in HOUSES:
        kit.SIMPLE = False
        out.append(tile_uv(fn(name)))
        kit.SIMPLE = True
        out.append(tile_uv(fn(name + "_lo")))

    kit.SIMPLE = False
    # one shared far box for every house (one MultiMesh per tile far away = few draw calls); two-storey
    # houses use it stretched in y
    out.append(tile_uv(house_far("hfar", "hip", 10.0, 8.0, 3.45, 1.55, (0.56, 0.6, 0.6, 0))))
    return out
