"""Aggiunte dei rami potenziati: ogni ramo completo aggiunge un pezzo visibile al modello
base, e con piu' rami completi i pezzi si sommano (scelta di Mauro, 15 dic).

I rami sono quelli di scripts/balance.gd BRANCHES, nell'ordine 0, 1, 2.
Qui ci sono i pezzi riusabili e le aggiunte di casa e negozio; quelle degli altri
edifici sono in edifici.py, accanto al loro modello base.
"""
import math
import random

import casa as k
from edifici import cyl, tree, bench, lamp, WHITE, DARK, METAL, CONCRETE, WATER, RED, PATH, FLOWERS
from kit import hcyl

FENCE = (0.97, 0.96, 0.92)
POOL = (0.30, 0.70, 0.92)


# --- pezzi riusabili ------------------------------------------------------------------

def fence_x(b, xa, xb, y, gap=None, h=0.9):
    """Staccionata lungo X (paletti ogni 0.45 m e due traverse), con un varco opzionale."""
    x = xa
    while x <= xb + 1e-6:
        if not (gap and gap[0] < x < gap[1]):
            b.box(x - 0.06, y - 0.06, 0, x + 0.06, y + 0.06, h, FENCE)
        x += 0.45
    segs = [(xa, xb)] if not gap else [(xa, gap[0]), (gap[1], xb)]
    for a, c in segs:
        if c - a > 0.1:
            for z in (h * 0.4, h * 0.8):
                b.box(a, y - 0.04, z, c, y + 0.04, z + 0.08, FENCE)


def fence_y(b, ya, yb, x, h=0.9):
    y = ya
    while y <= yb + 1e-6:
        b.box(x - 0.06, y - 0.06, 0, x + 0.06, y + 0.06, h, FENCE)
        y += 0.45
    for z in (h * 0.4, h * 0.8):
        b.box(x - 0.04, ya, z, x + 0.04, yb, z + 0.08, FENCE)


def swing(b, x, y):
    for sx in (-0.9, 0.9):
        b.poly([(x + sx - 0.06, y - 0.6, 0), (x + sx + 0.06, y - 0.6, 0), (x + sx - 0.06, y + 0.6, 0),
                (x + sx + 0.06, y + 0.6, 0), (x + sx - 0.06, y - 0.04, 2.0), (x + sx + 0.06, y - 0.04, 2.0),
                (x + sx - 0.06, y + 0.04, 2.0), (x + sx + 0.06, y + 0.04, 2.0)], RED)
    b.box(x - 0.95, y - 0.06, 1.95, x + 0.95, y + 0.06, 2.08, RED)
    for sx in (-0.4, 0.4):
        b.box(x + sx - 0.02, y - 0.02, 0.55, x + sx + 0.02, y + 0.02, 1.95, DARK)
        b.box(x + sx - 0.22, y - 0.14, 0.5, x + sx + 0.22, y + 0.14, 0.58, (0.98, 0.82, 0.22))


def pool(b, x0, y0, x1, y1):
    b.box(x0, y0, 0, x1, y1, 0.25, WHITE)
    b.box(x0 + 0.3, y0 + 0.3, 0, x1 - 0.3, y1 - 0.3, 0.27, POOL)
    # lettino e ombrellone
    lx = x1 + 0.4
    b.box(lx, y0 + 0.3, 0.2, lx + 0.7, y0 + 2.0, 0.35, (0.98, 0.98, 0.96))
    b.poly([(lx, y0 + 1.6, 0.35), (lx + 0.7, y0 + 1.6, 0.35), (lx, y0 + 2.0, 0.8), (lx + 0.7, y0 + 2.0, 0.8),
            (lx, y0 + 1.7, 0.35), (lx + 0.7, y0 + 1.7, 0.35)], (0.98, 0.98, 0.96))
    cyl(b, lx + 1.2, y0 + 1.0, 0, 2.0, 0.04, 0.04, DARK, 6)
    cyl(b, lx + 1.2, y0 + 1.0, 1.7, 2.2, 1.0, 0.0, (0.98, 0.56, 0.16), 8)


def small_car(b, cx, cy, rgb, along_y=True):
    """Auto parcheggiata (misure vere: 1.8 x 4.0), muso verso -Y."""
    if along_y:
        b.box(cx - 0.9, cy - 2.0, 0.3, cx + 0.9, cy + 2.0, 0.95, rgb)
        b.box(cx - 0.8, cy - 0.6, 0.95, cx + 0.8, cy + 1.3, 1.5, rgb)
        b.box(cx - 0.82, cy - 0.5, 1.02, cx + 0.82, cy + 1.2, 1.42, (0.30, 0.46, 0.66))
        b.box(cx - 0.7, cy - 0.62, 1.0, cx + 0.7, cy - 0.58, 1.44, (0.30, 0.46, 0.66))
        for y in (cy - 1.3, cy + 1.3):
            hcyl(b, "x", (cx, y, 0.36), 1.9, 0.36, (0.16, 0.16, 0.18), 10)
        for s in (-1, 1):
            b.box(cx + s * 0.6 - 0.18, cy - 2.03, 0.6, cx + s * 0.6 + 0.18, cy - 2.0, 0.78, (1.0, 0.93, 0.62))


def car_x(b, cx, cy, rgb, s=0.85):
    """Auto parcheggiata lungo X (muso verso +X), un po' piu' piccola del vero (s)."""
    hw, hl = 0.9 * s, 2.0 * s
    b.box(cx - hl, cy - hw, 0.3 * s, cx + hl, cy + hw, 0.95 * s, rgb)
    b.box(cx - 1.3 * s, cy - 0.8 * s, 0.95 * s, cx + 0.6 * s, cy + 0.8 * s, 1.5 * s, rgb)
    b.box(cx - 1.2 * s, cy - 0.82 * s, 1.02 * s, cx + 0.5 * s, cy + 0.82 * s, 1.42 * s, (0.30, 0.46, 0.66))
    for x in (cx - 1.3 * s, cx + 1.3 * s):
        hcyl(b, "y", (x, cy, 0.36 * s), 1.9 * s, 0.36 * s, (0.16, 0.16, 0.18), 10)
    for sy in (-1, 1):
        b.box(cx + hl, cy + sy * 0.6 * s - 0.18 * s, 0.6 * s, cx + hl + 0.03, cy + sy * 0.6 * s + 0.18 * s, 0.78 * s,
              (1.0, 0.93, 0.62))


def pylon(b, x, y, h=12.0, rgb=(0.62, 0.64, 0.70), s=1.0):
    """Traliccio dell'alta tensione: 4 gambe che si stringono, traversi e bracci (s = larghezza)."""
    w0, w1 = 1.4 * s, 0.35 * s
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.poly([(x + sx * w0 - 0.1, y + sy * w0 - 0.1, 0), (x + sx * w0 + 0.1, y + sy * w0 - 0.1, 0),
                    (x + sx * w0 - 0.1, y + sy * w0 + 0.1, 0), (x + sx * w0 + 0.1, y + sy * w0 + 0.1, 0),
                    (x + sx * w1 - 0.08, y + sy * w1 - 0.08, h), (x + sx * w1 + 0.08, y + sy * w1 - 0.08, h),
                    (x + sx * w1 - 0.08, y + sy * w1 + 0.08, h), (x + sx * w1 + 0.08, y + sy * w1 + 0.08, h)], rgb)
    for t in (0.3, 0.55, 0.8):
        w = w0 + (w1 - w0) * t
        z = h * t
        b.box(x - w, y - w, z, x + w, y - w + 0.1, z + 0.1, rgb)
        b.box(x - w, y + w - 0.1, z, x + w, y + w, z + 0.1, rgb)
        b.box(x - w, y - w, z, x - w + 0.1, y + w, z + 0.1, rgb)
        b.box(x + w - 0.1, y - w, z, x + w, y + w, z + 0.1, rgb)
    for z, a in ((h * 0.72, 2.4 * s), (h * 0.9, 1.8 * s)):
        b.box(x - a, y - 0.1, z, x + a, y + 0.1, z + 0.18, rgb)
        for sx in (-a + 0.2, a - 0.2):
            cyl(b, x + sx, y, z - 0.5, z, 0.09, 0.09, WHITE, 6)
    cyl(b, x, y, h, h + 0.8, 0.12, 0.02, rgb, 6)


def wind_turbine(b, x, y, h=9.0):
    cyl(b, x, y, 0, h, 0.3, 0.18, WHITE, 10)
    b.box(x - 0.3, y - 0.2, h - 0.25, x + 0.3, y + 0.9, h + 0.3, WHITE)
    for i in range(3):
        a = i * 2 * math.pi / 3 + 0.3
        ex, ez = math.cos(a) * 3.0, math.sin(a) * 3.0
        b.poly([(x - 0.1, y - 0.3, h), (x + 0.1, y - 0.3, h), (x + ex - 0.1, y - 0.3, h + ez),
                (x + ex + 0.1, y - 0.3, h + ez), (x - 0.1, y - 0.24, h), (x + ex, y - 0.24, h + ez)], WHITE)
    cyl(b, x, y - 0.3, h - 0.15, h + 0.15, 0.2, 0.2, RED, 8)


def billboard(b, x, y, z, w, h, rgb):
    """Cartellone: due gambe, pannello colorato con una "scritta" a blocchi chiari."""
    for sx in (-w / 3, w / 3):
        b.box(x + sx - 0.1, y - 0.1, z, x + sx + 0.1, y + 0.1, z + 1.4, DARK)
    b.box(x - w / 2, y - 0.15, z + 1.4, x + w / 2, y + 0.15, z + 1.4 + h, WHITE)
    b.box(x - w / 2 + 0.15, y - 0.2, z + 1.55, x + w / 2 - 0.15, y - 0.15, z + 1.25 + h, rgb)
    for i in range(int(w / 0.8)):
        u = x - w / 2 + 0.6 + i * 0.8
        b.box(u - 0.25, y - 0.24, z + 1.4 + h * 0.4, u + 0.25, y - 0.2, z + 1.4 + h * 0.7, WHITE)


def table_parasol(b, x, y, rgb, s=1.0):
    cyl(b, x, y, 0, 0.75, 0.45 * s, 0.45 * s, WHITE, 10)
    cyl(b, x, y, 0.75, 2.3, 0.04, 0.04, DARK, 6)
    cyl(b, x, y, 1.9, 2.5, 1.3 * s, 0.0, rgb, 8)
    for a in range(3):
        ang = a * 2 * math.pi / 3
        b.box(x + 0.8 * s * math.cos(ang) - 0.2, y + 0.8 * s * math.sin(ang) - 0.2, 0,
              x + 0.8 * s * math.cos(ang) + 0.2, y + 0.8 * s * math.sin(ang) + 0.2, 0.45, rgb)


def kiosk(b, x, y, rgb, w=2.2):
    b.box(x - w / 2, y - 0.9, 0, x + w / 2, y + 0.9, 2.2, WHITE)
    k.face_box(b, "-y", y - 0.9, x - w / 2 + 0.3, x + w / 2 - 0.3, 0, 0.3, 0.9, 1.0, rgb)   # bancone
    b.box(x - w / 2 - 0.2, y - 1.4, 2.2, x + w / 2 + 0.2, y + 1.0, 2.5, rgb)


def stall(b, x, y, rgb):
    """Bancarella del mercato: tavolo con merce colorata e tetto a strisce."""
    b.box(x - 1.0, y - 0.6, 0, x + 1.0, y + 0.6, 0.9, (0.62, 0.42, 0.28))
    for i, c in enumerate(FLOWERS[:3]):
        b.blob(x - 0.6 + i * 0.6, y, 1.05, 0.25, c, 0.8)
    for sx in (-0.95, 0.95):
        b.box(x + sx - 0.05, y + 0.5, 0, x + sx + 0.05, y + 0.6, 2.1, DARK)
        b.box(x + sx - 0.05, y - 0.6, 0, x + sx + 0.05, y - 0.5, 1.9, DARK)
    for i in range(4):
        c = rgb if i % 2 == 0 else WHITE
        xa = x - 1.1 + i * 0.55
        b.poly([(xa, y - 0.9, 1.85), (xa + 0.55, y - 0.9, 1.85), (xa, y + 0.7, 2.25), (xa + 0.55, y + 0.7, 2.25),
                (xa, y - 0.9, 1.92), (xa + 0.55, y - 0.9, 1.92), (xa, y + 0.7, 2.32), (xa + 0.55, y + 0.7, 2.32)], c)


def bus_stop(b, x, y):
    b.box(x - 1.4, y - 0.5, 0, x + 1.4, y + 0.5, 0.1, CONCRETE)
    for sx in (-1.3, 1.3):
        b.box(x + sx - 0.05, y + 0.35, 0.1, x + sx + 0.05, y + 0.45, 2.4, DARK)
    b.box(x - 1.3, y + 0.38, 0.4, x + 1.3, y + 0.42, 2.2, (0.55, 0.72, 0.85))   # vetro dietro
    b.box(x - 1.5, y - 0.4, 2.4, x + 1.5, y + 0.6, 2.55, (0.24, 0.46, 0.76))     # tettoia
    b.box(x - 0.9, y + 0.1, 0.45, x + 0.9, y + 0.35, 0.55, (0.62, 0.42, 0.28))   # panchina
    b.box(x + 1.7, y - 0.05, 0, x + 1.8, y + 0.05, 2.8, DARK)                     # palina
    b.box(x + 1.55, y - 0.08, 2.4, x + 1.95, y + 0.08, 2.9, (0.24, 0.46, 0.76))


def carousel(b, x, y):
    cyl(b, x, y, 0, 0.35, 1.7, 1.7, WHITE, 12)
    cyl(b, x, y, 0.35, 2.6, 0.2, 0.2, (0.98, 0.82, 0.22), 8)
    for i in range(6):
        a = i * math.pi / 3
        px, py = x + 1.3 * math.cos(a), y + 1.3 * math.sin(a)
        cyl(b, px, py, 0.35, 2.4, 0.04, 0.04, METAL, 6)
        b.box(px - 0.2, py - 0.3, 0.8, px + 0.2, py + 0.3, 1.2, FLOWERS[i % 3])
    cyl(b, x, y, 2.4, 3.2, 1.9, 0.2, RED, 12)
    cyl(b, x, y, 2.38, 2.5, 1.92, 1.92, WHITE, 12)


def bridge(b, x0, x1, y, z=0.35):
    """Ponticello ad arco sopra il laghetto (lungo X)."""
    xm = (x0 + x1) / 2
    for xa, xb, za, zb in ((x0, xm, 0.05, z + 0.4), (xm, x1, z + 0.4, 0.05)):
        b.poly([(xa, y - 0.6, za), (xb, y - 0.6, zb), (xa, y + 0.6, za), (xb, y + 0.6, zb),
                (xa, y - 0.6, za + 0.15), (xb, y - 0.6, zb + 0.15), (xa, y + 0.6, za + 0.15),
                (xb, y + 0.6, zb + 0.15)], (0.62, 0.42, 0.28))
    for s in (-0.6, 0.6):
        b.box(xm - 0.8, y + s - 0.04, z + 0.55, xm + 0.8, y + s + 0.04, z + 0.95, RED)


def cargo_ship(b, x0, x1, y):
    """Nave cargo lungo X, ancorata davanti a y."""
    hull = (0.18, 0.30, 0.56)
    b.poly([(x0 + 0.8, y - 1.1, 0.0), (x1, y - 1.1, 0.0), (x0 + 0.8, y + 1.1, 0.0), (x1, y + 1.1, 0.0),
            (x0, y - 1.3, 1.2), (x1 + 0.2, y - 1.3, 1.2), (x0, y + 1.3, 1.2), (x1 + 0.2, y + 1.3, 1.2)], hull)
    b.box(x0 + 0.2, y - 1.3, 1.2, x1 + 0.2, y + 1.3, 1.35, RED)
    b.box(x1 - 1.6, y - 1.0, 1.35, x1, y + 1.0, 3.6, WHITE)          # ponte di comando
    k.face_box(b, "-x", x1 - 1.6, y - 0.8, y + 0.8, 0, 0.04, 2.8, 3.3, k.GLASS)
    cyl(b, x1 - 0.8, y, 3.6, 4.6, 0.3, 0.3, RED, 8)
    cols = [(0.84, 0.24, 0.20), (0.18, 0.42, 0.76), (0.22, 0.58, 0.32), (0.94, 0.58, 0.14)]
    r = random.Random(5)
    x = x0 + 0.6
    while x + 1.2 < x1 - 1.8:
        for row in (-0.55, 0.55):
            for lev in range(r.choice([1, 2])):
                b.box(x, y + row - 0.5, 1.35 + lev * 0.95, x + 1.2, y + row + 0.5, 2.25 + lev * 0.95, r.choice(cols))
        x += 1.3


def gantry(b, x0, x1, y0, y1, rgb, h=5.0):
    for x in (x0, x1):
        for y in (y0, y1):
            b.box(x - 0.15, y - 0.15, 0, x + 0.15, y + 0.15, h, rgb)
        b.box(x - 0.15, y0, h - 0.3, x + 0.15, y1, h, rgb)
    b.box(x0 - 0.2, (y0 + y1) / 2 - 0.25, h, x1 + 0.2, (y0 + y1) / 2 + 0.25, h + 0.5, rgb)
    b.box((x0 + x1) / 2 - 0.5, (y0 + y1) / 2 - 0.5, h - 0.6, (x0 + x1) / 2 + 0.5, (y0 + y1) / 2 + 0.5, h, WHITE)


def containers(b, x0, y0, n, r, along_x=False, levels=(1, 2)):
    cols = [(0.84, 0.24, 0.20), (0.18, 0.42, 0.76), (0.22, 0.58, 0.32), (0.94, 0.58, 0.14), (0.16, 0.58, 0.60)]
    for i in range(n):
        for lev in range(r.choice(levels)):
            col = r.choice(cols)
            if along_x:
                b.box(x0, y0 + i * 1.15, lev * 1.05, x0 + 2.4, y0 + i * 1.15 + 1.0, lev * 1.05 + 1.0, col)
            else:
                b.box(x0 + i * 1.15, y0, lev * 1.05, x0 + i * 1.15 + 1.0, y0 + 2.4, lev * 1.05 + 1.0, col)


def tree_row(b, r, pts, z=0.0, size=1.0):
    for x, y in pts:
        tree(b, x, y, z, r, size * r.uniform(0.9, 1.1), pine=r.random() < 0.25)


# --- casa -------------------------------------------------------------------------------
# 0 Più abitanti: un piano in più (fatto dentro casa.build)
# 1 Case accoglienti: giardino davanti con staccionata, vialetto, altalena e fiori
# 2 Tasse: piscina dietro e auto nel vialetto di lato

def casa(b, seed, br, g):
    """Le aggiunte stanno vicine alla casa (margine = 1/5 del lato), cosi' nel gioco la casa
    rimpicciolisce poco per farle entrare nel lotto."""
    r = random.Random(seed * 31 + 7)
    xmin, xmax, front, y1, door_x = g["xmin"], g["xmax"], g["front"], g["y1"], g["door_x"]
    mg = 0.2 * max(xmax - xmin, y1 - front)
    drive = 2 in br
    car_left = door_x > (xmin + xmax) / 2      # l'auto sta dal lato opposto alla porta
    if 1 in br:
        yf = front - mg * 0.95
        gx0, gx1 = xmin - 0.3, xmax + 0.3
        fence_x(b, gx0, gx1, yf, gap=(door_x - 0.8, door_x + 0.8), h=0.7)
        fence_y(b, yf, front + 0.5, gx0, h=0.7)
        fence_y(b, yf, front + 0.5, gx1, h=0.7)
        b.box(door_x - 0.55, yf, 0, door_x + 0.55, g["y0"], 0.05, PATH)
        if not drive and mg >= 1.3:
            sx = xmin + 1.4 if car_left else xmax - 1.4
            swing(b, sx, yf + mg * 0.5)
        for _ in range(8):
            x = r.uniform(gx0 + 0.4, gx1 - 0.4)
            if abs(x - door_x) > 1.0:
                b.blob(x, yf + 0.35, 0.18, 0.24, r.choice(FLOWERS), 0.8)
    if drive:
        cx = xmin + 2.0 if car_left else xmax - 2.0
        cy = front - mg * 0.5
        b.box(cx - 2.0, cy - 0.9, 0, cx + 2.0, cy + 0.9, 0.04, CONCRETE)
        car_x(b, cx, cy, r.choice([(0.20, 0.44, 0.82), (0.86, 0.20, 0.18), (0.18, 0.19, 0.22)]),
              s=min(0.85, mg / 1.9))
        # piscina dietro, larga quanto meta' casa
        pw = (xmax - xmin) * 0.5
        px0 = xmin + 0.4 if not car_left else xmax - 0.4 - pw
        b.box(px0, y1 + 0.15, 0, px0 + pw, y1 + 0.15 + mg * 0.85, 0.25, WHITE)
        b.box(px0 + 0.25, y1 + 0.4, 0, px0 + pw - 0.25, y1 + mg * 0.85 - 0.1, 0.27, POOL)
        ux = px0 + pw + 0.7 if not car_left else px0 - 0.7
        cyl(b, ux, y1 + 0.8, 0, 2.0, 0.04, 0.04, DARK, 6)
        cyl(b, ux, y1 + 0.8, 1.7, 2.2, 0.8, 0.0, (0.98, 0.56, 0.16), 8)


# --- negozio ------------------------------------------------------------------------------
# 0 Più monete: insegna a bandiera sullo spigolo e insegna grande sul tetto
# 1 Clienti da lontano: cartellone pubblicitario sul tetto
# 2 Meno concorrenza: tavolini con ombrelloni davanti

def negozio(b, seed, br, g):
    r = random.Random(seed * 37 + 11)
    x0, x1, y0, y1, top, acc = g["x0"], g["x1"], g["y0"], g["y1"], g["top"], g["accent"]
    if 0 in br:
        # insegna a bandiera sullo spigolo, alta due piani
        sx = x1 if g["door_x"] <= 0 else x0
        s = 1 if sx == x1 else -1
        b.box(sx + s * 0.1, y0 + 0.3, 2.6, sx + s * 1.0, y0 + 0.5, min(top - 0.5, 7.5), acc)
        for i in range(4):
            z = 3.0 + i * 0.9
            if z + 0.5 < min(top - 0.5, 7.5):
                b.box(sx + s * 0.3, y0 + 0.25, z, sx + s * 0.8, y0 + 0.55, z + 0.5, WHITE)
        # vetrina piu' grande: cornice colorata intorno alla vetrina
        k.face_box(b, "-y", y0, x0 - 0.05, x1 + 0.05, 0, 0.22, 3.5, 3.62, acc)
    if 1 in br:
        bx = (x0 + x1) / 2 + (1.2 if 0 in br else 0.0) * (-1 if g["door_x"] <= 0 else 1)
        billboard(b, bx, y0 + 1.6, top + 0.25, min(5.0, x1 - x0 - 1.4), 2.2, r.choice(
            [(0.18, 0.42, 0.76), (0.94, 0.56, 0.14), (0.52, 0.28, 0.68)]))
    if 2 in br:
        for i, x in enumerate((x0 + 1.4, (x0 + x1) / 2, x1 - 1.4)):
            if abs(x - g["door_x"]) < 1.2:
                x += 1.5 if x < x1 - 2 else -1.5
            table_parasol(b, x, y0 - 1.3, acc if i % 2 == 0 else WHITE, 0.7)
