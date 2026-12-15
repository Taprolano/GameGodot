"""Gli altri edifici a blocchi colorati, stesso stile e stessi pezzi di casa.py e negozio.py.

Uso:  blender -b -P edifici.py -- <cartella_uscita> <tipo> <semi> [maschere rami, 0-7]
      tipo: segheria (fabbrica), centrale, torre_acqua, raffineria, campo_solare,
            parco, piazza, porto, belvedere
Esce: <cartella>/<tipo>_<seme>.glb    (davanti = -Y in Blender = +Z in Godot, la strada)

I tipi che occupano tutto il lotto (campo solare, parco, piazza, porto) sono un
quadrato 10x10 con la superficie quasi a filo del terreno (niente base).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casa as k  # noqa: E402
import bmesh  # noqa: E402  (dopo casa, che importa bpy)
import bpy  # noqa: E402
from mathutils import Matrix  # noqa: E402

WHITE = (0.97, 0.97, 0.95)
DARK = (0.26, 0.28, 0.34)
METAL = (0.70, 0.72, 0.76)
CONCRETE = (0.82, 0.80, 0.76)
GRASS = (0.50, 0.74, 0.36)
PATH = (0.90, 0.82, 0.64)
STONE = (0.86, 0.82, 0.74)
STONE2 = (0.74, 0.70, 0.64)
WATER = (0.22, 0.56, 0.86)
TRUNK = (0.50, 0.34, 0.22)
BRICK = (0.72, 0.38, 0.30)
RED = (0.84, 0.22, 0.20)
FLOWERS = [(0.92, 0.30, 0.36), (0.98, 0.82, 0.22), (0.90, 0.50, 0.80), (0.98, 0.98, 0.96)]
CONTAINERS = [(0.84, 0.24, 0.20), (0.18, 0.42, 0.76), (0.22, 0.58, 0.32), (0.94, 0.58, 0.14),
              (0.16, 0.58, 0.60)]


# --- pezzi in piu' ---------------------------------------------------------------

def _ag():
    """Pezzi delle aggiunte dei rami (import qui: aggiunte.py importa questo file)."""
    import aggiunte
    return aggiunte


def cyl(b, cx, cy, z0, z1, r0, r1, rgb, seg=12):
    """Cilindro o tronco di cono (low-poly) tra z0 e z1."""
    res = bmesh.ops.create_cone(b.bm, cap_ends=True, cap_tris=False, segments=seg,
                                radius1=r0, radius2=r1, depth=z1 - z0)
    bmesh.ops.translate(b.bm, vec=(cx, cy, (z0 + z1) / 2), verts=res["verts"])
    mi = b._mi(rgb)
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mi


def tree(b, x, y, z, r, size=1.0, pine=False):
    if pine:
        cyl(b, x, y, z, z + 0.8 * size, 0.18 * size, 0.18 * size, TRUNK, 6)
        cyl(b, x, y, z + 0.6 * size, z + 2.4 * size, 1.0 * size, 0.0, r.choice(k.BUSHES), 7)
        cyl(b, x, y, z + 1.5 * size, z + 3.1 * size, 0.75 * size, 0.0, r.choice(k.BUSHES), 7)
    else:
        cyl(b, x, y, z, z + 1.3 * size, 0.2 * size, 0.16 * size, TRUNK, 6)
        b.blob(x, y, z + 2.0 * size, 1.05 * size, r.choice(k.BUSHES), 0.9)
        b.blob(x + 0.35 * size, y - 0.3 * size, z + 2.5 * size, 0.7 * size, r.choice(k.BUSHES), 0.9)


def bench(b, x, y, z, along_x=True):
    if along_x:
        b.box(x - 0.8, y - 0.25, z + 0.35, x + 0.8, y + 0.25, z + 0.45, TRUNK)
        b.box(x - 0.8, y + 0.2, z + 0.45, x + 0.8, y + 0.28, z + 0.85, TRUNK)
        for sx in (-0.65, 0.65):
            b.box(x + sx - 0.06, y - 0.2, z, x + sx + 0.06, y + 0.2, z + 0.35, DARK)
    else:
        b.box(x - 0.25, y - 0.8, z + 0.35, x + 0.25, y + 0.8, z + 0.45, TRUNK)
        b.box(x + 0.2, y - 0.8, z + 0.45, x + 0.28, y + 0.8, z + 0.85, TRUNK)
        for sy in (-0.65, 0.65):
            b.box(x - 0.2, y + sy - 0.06, z, x + 0.2, y + sy + 0.06, z + 0.35, DARK)


def lamp(b, x, y, z):
    cyl(b, x, y, z, z + 2.6, 0.07, 0.07, DARK, 6)
    b.box(x - 0.18, y - 0.18, z + 2.6, x + 0.18, y + 0.18, z + 2.85, (0.98, 0.92, 0.60))
    b.box(x - 0.24, y - 0.24, z + 2.85, x + 0.24, y + 0.24, z + 2.95, DARK)


def slab(b, x0, y0, x1, y1, z0, z1, rgb):
    b.box(x0, y0, z0, x1, y1, z1, rgb)


def windows_band(b, face, wall, a0, a1, z0, z1, frame, step=1.6):
    """Finestre a nastro (edifici industriali): vetro continuo con montanti."""
    k.face_box(b, face, wall, a0, a1, 0, 0.03, z0, z1, k.GLASS)
    k.face_box(b, face, wall, a0 - 0.1, a1 + 0.1, 0, 0.14, z1, z1 + 0.14, frame)
    k.face_box(b, face, wall, a0 - 0.1, a1 + 0.1, 0, 0.18, z0 - 0.16, z0, frame)
    n = max(1, int((a1 - a0) / step))
    for i in range(n + 1):
        u = a0 + (a1 - a0) * i / n
        k.face_box(b, face, wall, u - 0.06, u + 0.06, 0, 0.12, z0, z1, frame)


def roller_door(b, x0, x1, y, h, frame):
    k.face_box(b, "-y", y, x0 - 0.2, x1 + 0.2, 0, 0.14, k.BASE, h + 0.2, frame)
    k.face_box(b, "-y", y, x0, x1, 0, 0.18, k.BASE, h, (0.80, 0.80, 0.78))
    z = k.BASE + 0.35
    while z < h - 0.1:
        k.face_box(b, "-y", y, x0, x1, 0, 0.22, z, z + 0.06, (0.64, 0.64, 0.64))
        z += 0.4


def walls(b, x0, y0, x1, y1, h, rgb):
    """Corpo semplice con fascia scura alla base, come le case."""
    b.box(x0 - 0.12, y0 - 0.12, 0, x1 + 0.12, y1 + 0.12, k.BASE, k.BAND)
    b.box(x0, y0, k.BASE, x1, y1, h, rgb)


def parapet(b, x0, y0, x1, y1, z, rgb):
    b.box(x0 - 0.15, y0 - 0.15, z, x1 + 0.15, y1 + 0.15, z + 0.25, k.BAND)
    for a in ((x0 - 0.15, y0 - 0.15, x1 + 0.15, y0 + 0.1), (x0 - 0.15, y1 - 0.1, x1 + 0.15, y1 + 0.15),
              (x0 - 0.15, y0 - 0.15, x0 + 0.1, y1 + 0.15), (x1 - 0.1, y0 - 0.15, x1 + 0.15, y1 + 0.15)):
        b.box(a[0], a[1], z + 0.25, a[2], a[3], z + 0.55, rgb)


def steam(b, x, y, z, r):
    for i, (dx, dy, s) in enumerate(((0, 0, 1.0), (0.5, 0.3, 0.8), (-0.3, 0.6, 0.7))):
        b.blob(x + dx * r, y + dy * r, z + 0.6 * r + i * 0.55 * r, r * s, (0.96, 0.96, 0.98), 0.8)


# --- fabbrica (id interno "segheria") -----------------------------------------

def fabbrica(r, b, br=frozenset()):
    wall = r.choice([(0.96, 0.78, 0.30), (0.98, 0.70, 0.24), (0.92, 0.82, 0.40)])
    roof = r.choice([(0.36, 0.40, 0.48), (0.30, 0.34, 0.40)])
    frame = DARK
    W, D = r.choice([11.0, 12.0]), r.choice([8.0, 9.0])
    x0, x1, y0, y1 = -W / 2, W / 2, -D / 2, D / 2
    H = 5.0
    walls(b, x0, y0, x1, y1, H, wall)
    # tetto a shed: denti con la vetrata verticale verso il davanti
    n = r.choice([3, 4])
    tooth = D / n
    th = 1.6
    for i in range(n):
        ya, yb = y0 + i * tooth, y0 + (i + 1) * tooth
        b.poly([(x0 - 0.2, ya, H), (x1 + 0.2, ya, H), (x0 - 0.2, ya, H + th), (x1 + 0.2, ya, H + th),
                (x0 - 0.2, yb, H), (x1 + 0.2, yb, H)], roof)
        k.face_box(b, "-y", ya, x0 + 0.3, x1 - 0.3, 0, 0.04, H + 0.2, H + th - 0.25, k.GLASS)
        for u in [x0 + 0.3 + (W - 0.6) * j / 6 for j in range(7)]:
            k.face_box(b, "-y", ya, u - 0.06, u + 0.06, 0, 0.1, H + 0.2, H + th - 0.25, frame)
    # fascia colorata in alto e portoni
    k.face_box(b, "-y", y0, x0, x1, 0, 0.12, H - 0.6, H - 0.3, k.BAND)
    nd = 2 if W < 12 else r.choice([2, 3])
    for i in range(nd):
        cx = x0 + 1.6 + i * 3.4
        roller_door(b, cx - 1.2, cx + 1.2, y0, 3.4, frame)
    # rampa davanti ai portoni
    k.face_box(b, "-y", y0, x0 + 0.2, x0 + 1.6 + (nd - 1) * 3.4 + 1.6, 0, 0.8, 0, 0.2, k.BAND)
    windows_band(b, "+x", x1, y0 + 0.8, y1 - 0.8, 2.2, 3.6, frame)
    windows_band(b, "-x", x0, y0 + 0.8, y1 - 0.8, 2.2, 3.6, frame)
    # palazzina uffici a 2 piani sul lato destro davanti
    ox0, ox1 = x1 - 3.6, x1 + 0.6
    oy0, oy1 = y0 - 0.6, y0 + 3.4
    walls(b, ox0, oy0, ox1, oy1, 6.4, WHITE)
    parapet(b, ox0, oy0, ox1, oy1, 6.4, WHITE)
    for fl in range(2):
        windows_band(b, "-y", oy0, ox0 + 0.4, ox1 - 0.4, k.BASE + 1.0 + fl * 2.9, k.BASE + 2.3 + fl * 2.9, frame, 1.2)
        windows_band(b, "+x", ox1, oy0 + 0.4, oy1 - 0.4, k.BASE + 1.0 + fl * 2.9, k.BASE + 2.3 + fl * 2.9, frame, 1.2)
    # ciminiera di mattoni con anelli
    cx, cy = x0 + 1.4, y1 - 1.4
    cyl(b, cx, cy, 0, 11.0, 0.75, 0.55, BRICK, 12)
    for z in (8.6, 10.0):
        cyl(b, cx, cy, z, z + 0.4, 0.66, 0.64, WHITE, 12)
    cyl(b, cx, cy, 11.0, 11.3, 0.68, 0.68, k.BAND, 12)
    if r.random() < 0.6:  # silo
        sx, sy = x1 - 1.6, y1 + 1.2
        cyl(b, sx, sy, 0, 6.5, 1.1, 1.1, METAL, 12)
        cyl(b, sx, sy, 6.5, 7.4, 1.1, 0.2, METAL, 12)
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 0 in br:   # Più materiali: fila di silos dietro e nastro trasportatore
        for i in range(3):
            sx = x0 + 3.2 + i * 2.4
            cyl(b, sx, y1 + 1.4, 0, 7.5, 1.05, 1.05, WHITE, 12)
            cyl(b, sx, y1 + 1.4, 5.0, 5.4, 1.07, 1.07, wall, 12)
            cyl(b, sx, y1 + 1.4, 7.5, 8.4, 1.05, 0.2, WHITE, 12)
        b.poly([(x0 + 2.0, y1 + 0.9, 7.6), (x0 + 2.0, y1 + 1.9, 7.6), (x0 + 8.6, y1 + 0.9, 7.6),
                (x0 + 8.6, y1 + 1.9, 7.6), (x0 + 2.0, y1 + 0.9, 8.0), (x0 + 2.0, y1 + 1.9, 8.0),
                (x0 + 8.6, y1 + 0.9, 8.0), (x0 + 8.6, y1 + 1.9, 8.0)], DARK)
    if 1 in br:   # Zona industriale: piazzale con gru a portale e container a sinistra
        b.box(x0 - 2.7, y0, 0, x0 - 0.1, y1, 0.06, CONCRETE)
        ag.containers(b, x0 - 2.6, y0 + 0.4, int((y1 - y0 - 0.6) / 1.15), r2, along_x=True)
        ag.gantry(b, x0 - 2.7, x0 - 0.15, y0 + 0.2, y1 - 0.2, (0.24, 0.46, 0.76), 3.4)
    if 2 in br:   # Meno rumore: tetto verde sui denti e alberi davanti
        for i in range(n):
            ya, yb = y0 + i * tooth, y0 + (i + 1) * tooth
            b.poly([(x0 - 0.1, ya + 0.15, H + th - 0.05), (x1 + 0.1, ya + 0.15, H + th - 0.05),
                    (x0 - 0.1, yb, H + 0.1), (x1 + 0.1, yb, H + 0.1), (x0 - 0.1, ya + 0.15, H + th + 0.1),
                    (x1 + 0.1, ya + 0.15, H + th + 0.1), (x0 - 0.1, yb, H + 0.25), (x1 + 0.1, yb, H + 0.25)],
                   GRASS)
        ag.tree_row(b, r2, [(x0 - 1.0, y0 + 1.0), (x0 - 1.0, y1 - 1.0), (x1 + 1.4, y1 - 0.6)], 0, 1.2)


# --- centrale (torri di raffreddamento) -----------------------------------------

def centrale(r, b, br=frozenset()):
    hall = r.choice([(0.44, 0.58, 0.82), (0.60, 0.50, 0.80), (0.36, 0.62, 0.70)])
    band = r.choice([RED, (0.94, 0.56, 0.14)])
    # sala turbine davanti
    x0, x1, y0, y1 = -5.5, 1.5, -5.0, -0.5
    walls(b, x0, y0, x1, y1, 5.6, hall)
    parapet(b, x0, y0, x1, y1, 5.6, hall)
    windows_band(b, "-y", y0, x0 + 0.6, x1 - 0.6, 2.6, 4.4, DARK)
    windows_band(b, "+x", x1, y0 + 0.5, y1 - 0.5, 2.6, 4.4, DARK)
    k.face_box(b, "-y", y0, x0 + 0.8, x0 + 2.4, 0, 0.18, k.BASE, 2.3, DARK)
    for i in range(2):
        b.box(x0 + 1.5 + i * 2.6, y0 + 1.2, 6.15, x0 + 2.7 + i * 2.6, y0 + 2.6, 6.8, METAL)
    # due torri: iperboloide fatto con 3 tronchi di cono, bordo colorato, bocca scura
    towers = [(2.6, 2.4), (-2.4, 3.0)] if r.random() < 0.5 else [(-2.0, 2.6), (3.0, 3.0)]
    for tx, ty in towers:
        cyl(b, tx, ty, 0, 3.4, 2.7, 2.05, CONCRETE, 16)
        cyl(b, tx, ty, 3.4, 6.8, 2.05, 1.75, CONCRETE, 16)
        cyl(b, tx, ty, 6.8, 8.4, 1.75, 1.95, CONCRETE, 16)
        cyl(b, tx, ty, 7.6, 8.0, 1.88, 1.93, band, 16)
        cyl(b, tx, ty, 8.3, 8.45, 1.7, 1.7, DARK, 16)
        steam(b, tx, ty, 8.4, 1.5)
    # camino sottile a strisce
    cx, cy = x0 + 0.9, y1 + 1.2
    for i in range(5):
        cyl(b, cx, cy, i * 2.0, (i + 1) * 2.0, 0.45, 0.45, band if i % 2 else WHITE, 10)
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 0 in br:   # Più energia: terza torre, piu' piccola, accanto alla sala turbine
        tx, ty = 4.6, -3.0
        cyl(b, tx, ty, 0, 2.8, 2.1, 1.6, CONCRETE, 16)
        cyl(b, tx, ty, 2.8, 5.6, 1.6, 1.35, CONCRETE, 16)
        cyl(b, tx, ty, 5.6, 6.9, 1.35, 1.5, CONCRETE, 16)
        cyl(b, tx, ty, 6.2, 6.5, 1.45, 1.48, band, 16)
        cyl(b, tx, ty, 6.8, 6.95, 1.3, 1.3, DARK, 16)
        steam(b, tx, ty, 6.9, 1.2)
    if 1 in br:   # Energia in vendita: traliccio dell'alta tensione
        ag.pylon(b, -5.0, 6.6, 11.0, s=0.8)
    if 2 in br:   # Filtri: cappe filtranti sul camino e sulla sala, alberi
        for z in (4.0, 8.0):
            b.box(cx - 0.75, cy - 0.75, z, cx + 0.75, cy + 0.75, z + 0.6, METAL)
        b.box(x0 + 4.0, y0 + 2.8, 5.85, x0 + 6.4, y0 + 4.2, 7.2, METAL)
        b.box(x0 + 4.2, y0 + 2.75, 6.1, x0 + 6.2, y0 + 2.8, 6.9, DARK)
        ag.tree_row(b, r2, [(x0 - 0.9, y0 + 0.6), (x0 - 0.9, y0 + 3.0), (x1 + 0.9, y0 + 0.4)], 0, 1.2)


# --- torre dell'acqua -----------------------------------------------------------

def torre_acqua(r, b, br=frozenset()):
    tank = r.choice([(0.48, 0.74, 0.92), (0.40, 0.66, 0.88)])
    legs = k.BAND
    hl = 7.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.poly([(sx * 2.4 - 0.2, sy * 2.4 - 0.2, 0), (sx * 2.4 + 0.2, sy * 2.4 - 0.2, 0),
                    (sx * 2.4 - 0.2, sy * 2.4 + 0.2, 0), (sx * 2.4 + 0.2, sy * 2.4 + 0.2, 0),
                    (sx * 1.6 - 0.18, sy * 1.6 - 0.18, hl), (sx * 1.6 + 0.18, sy * 1.6 - 0.18, hl),
                    (sx * 1.6 - 0.18, sy * 1.6 + 0.18, hl), (sx * 1.6 + 0.18, sy * 1.6 + 0.18, hl)], legs)
            b.box(sx * 2.4 - 0.4, sy * 2.4 - 0.4, 0, sx * 2.4 + 0.4, sy * 2.4 + 0.4, 0.4, CONCRETE)
    for z, s in ((2.6, 2.1), (5.0, 1.8)):   # anelli di rinforzo
        b.box(-s, -s - 0.1, z, s, -s + 0.1, z + 0.18, legs)
        b.box(-s, s - 0.1, z, s, s + 0.1, z + 0.18, legs)
        b.box(-s - 0.1, -s, z, -s + 0.1, s, z + 0.18, legs)
        b.box(s - 0.1, -s, z, s + 0.1, s, z + 0.18, legs)
    tr, th = (2.9, 4.0) if 1 in br else (2.3, 2.9)   # Rete più lunga: serbatoio piu' grande
    cyl(b, 0, 0, hl, hl + 0.3, tr + 0.3, tr + 0.3, legs, 16)          # ballatoio
    cyl(b, 0, 0, hl + 0.3, hl + 0.3 + th, tr, tr, tank, 16)
    cyl(b, 0, 0, hl + 1.5, hl + 1.9, tr + 0.03, tr + 0.03, WHITE, 16)
    if 1 in br:
        cyl(b, 0, 0, hl + 3.0, hl + 3.4, tr + 0.03, tr + 0.03, WHITE, 16)
    cyl(b, 0, 0, hl + 0.3 + th, hl + 1.4 + th, tr + 0.1, 0.3, tank, 16)
    cyl(b, 0, 0, hl + 1.4 + th, hl + 1.7 + th, 0.35, 0.35, legs, 8)
    # scala davanti
    b.box(-0.35, -2.6, 0, 0.35, -2.5, hl, METAL)
    for z in range(1, int(hl)):
        b.box(-0.35, -2.66, z, 0.35, -2.5, z + 0.08, METAL)
    # pompa alla base
    b.box(-1.0, -1.0, 0, 1.0, 1.0, 1.8, WHITE)
    k.face_box(b, "-y", -1.0, -0.4, 0.4, 0, 0.08, 0, 1.4, k.DOORS[1])
    if not br:
        return
    ag = _ag()
    if 0 in br:   # Acqua più buona: due vasche rotonde di depurazione a sinistra
        for vx, vy in ((-1.6, -3.1), (1.6, -3.1)):
            cyl(b, vx, vy, 0, 0.7, 0.85, 0.85, CONCRETE, 14)
            cyl(b, vx, vy, 0.7, 0.73, 0.7, 0.7, WATER, 14)
            b.box(vx - 0.8, vy - 0.06, 0.75, vx + 0.8, vy + 0.06, 0.83, METAL)    # ponte rotante
    if 2 in br:   # Case più grandi: stazione di pompaggio con tubi a destra
        b.box(-1.3, 2.9, 0, 1.3, 3.9, 1.7, (0.24, 0.46, 0.76))
        b.box(-1.4, 2.8, 1.7, 1.4, 4.0, 1.85, WHITE)
        for px in (-0.5, 0.5):
            ag.hcyl(b, "y", (px, 1.95, 0.5), 1.9, 0.18, METAL, 8)


# --- raffineria -------------------------------------------------------------------

def raffineria(r, b, br=frozenset()):
    orange = r.choice([(0.96, 0.56, 0.16), (0.94, 0.48, 0.18)])
    # serbatoi bassi
    for tx, ty, rr in ((-3.0, 2.6, 2.0), (1.0, 2.9, 1.8), (-3.3, -1.6, 1.6)):
        cyl(b, tx, ty, 0, 3.4, rr, rr, WHITE, 16)
        cyl(b, tx, ty, 2.3, 2.8, rr + 0.02, rr + 0.02, orange, 16)
        cyl(b, tx, ty, 3.4, 3.9, rr, rr * 0.7, WHITE, 16)
        b.box(tx - 0.1, ty - rr - 0.08, 0, tx + 0.1, ty - rr, 3.4, METAL)   # scaletta
    # colonne di distillazione con piattaforme
    for cx, cy, h, rr in ((2.6, 0.8, 10.0, 0.75), (3.8, -1.6, 7.0, 0.5)):
        cyl(b, cx, cy, 0, h, rr, rr, orange, 12)
        for z in range(3, int(h), 3):
            cyl(b, cx, cy, z, z + 0.15, rr + 0.45, rr + 0.45, DARK, 12)
        cyl(b, cx, cy, h, h + 0.5, rr, 0.15, orange, 12)
    # torcia con fiamma
    cyl(b, 4.2, 3.6, 0, 10.0, 0.4, 0.25, METAL, 8)
    cyl(b, 4.2, 3.6, 9.6, 10.0, 0.3, 0.3, RED, 8)
    cyl(b, 4.2, 3.6, 10.0, 11.2, 0.45, 0.0, (0.98, 0.62, 0.14), 8)
    # rack di tubi
    for x in (-1.8, 0.0, 1.6):
        b.box(x - 0.1, -0.2, 0, x + 0.1, 0.0, 2.4, DARK)
    b.box(-3.4, -0.25, 2.2, 3.0, 0.05, 2.4, DARK)
    for i, rgb in enumerate((METAL, orange, METAL)):
        y = -0.3 + i * 0.25
        b.box(-3.4, y - 0.08, 2.45, 3.0, y + 0.08, 2.62, rgb)
    # sala controllo davanti
    x0, x1, y0, y1 = -1.4, 1.6, -5.0, -2.6
    walls(b, x0, y0, x1, y1, 3.2, WHITE)
    parapet(b, x0, y0, x1, y1, 3.2, WHITE)
    windows_band(b, "-y", y0, x0 + 0.4, x1 - 0.4, 1.4, 2.5, DARK, 1.0)
    k.face_box(b, "-y", y0, x0 - 0.1, x1 + 0.1, 0, 0.12, 2.7, 3.0, orange)
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 0 in br:   # Più energia: altri due serbatoi davanti a sinistra
        for tx, ty, rr in ((-3.4, -4.4, 1.1), (-5.9, -4.2, 1.2)):
            cyl(b, tx, ty, 0, 2.8, rr, rr, WHITE, 16)
            cyl(b, tx, ty, 1.8, 2.2, rr + 0.02, rr + 0.02, orange, 16)
            cyl(b, tx, ty, 2.8, 3.2, rr, rr * 0.7, WHITE, 16)
    if 1 in br:   # Rete più lunga: traliccio
        ag.pylon(b, 5.6, -4.2, 10.0, s=0.7)
    if 2 in br:   # Filtri: cappe sulle colonne, torcia spenta piu' bassa, alberi
        for cx, cy, h, rr in ((2.6, 0.8, 10.0, 0.75), (3.8, -1.6, 7.0, 0.5)):
            b.box(cx - rr - 0.2, cy - rr - 0.2, h + 0.3, cx + rr + 0.2, cy + rr + 0.2, h + 1.0, METAL)
        ag.tree_row(b, r2, [(-2.6, -4.4), (2.8, -4.4), (-5.6, 1.0), (5.2, 0.6)], 0, 1.1)


# --- lotti interi: campo solare, parco, piazza, porto ---------------------------

L = 5.0  # mezzo lato del lotto


def campo_solare(r, b, br=frozenset()):
    slab(b, -L, -L, L, L, 0, 0.08, GRASS)
    # vialetto di ghiaia davanti alla cabina
    slab(b, -L, -L, -L + 3.2, -L + 1.2, 0.08, 0.1, PATH)
    rows = 5 if 0 in br else 4      # Più energia: una fila in piu'
    step = 1.7 if 0 in br else 2.2
    for i in range(rows):
        y = -L + 2.4 + i * step
        for xs in ((-L + 3.6, -0.2), (0.4, L - 0.4)):
            x0, x1 = xs
            # pannello inclinato verso il sole (verso -Y) su due pali
            b.poly([(x0, y - 0.8, 0.7), (x1, y - 0.8, 0.7), (x0, y + 0.8, 1.6), (x1, y + 0.8, 1.6),
                    (x0, y - 0.8, 0.8), (x1, y - 0.8, 0.8), (x0, y + 0.8, 1.7), (x1, y + 0.8, 1.7)],
                   (0.16, 0.26, 0.52))
            for u in (x0 + 0.4, x1 - 0.4):
                b.box(u - 0.07, y - 0.07, 0.08, u + 0.07, y + 0.07, 1.2, METAL)
            # righe chiare delle celle
            n = int((x1 - x0) / 1.0)
            for j in range(1, n):
                u = x0 + (x1 - x0) * j / n
                b.poly([(u - 0.03, y - 0.8, 0.81), (u + 0.03, y - 0.8, 0.81),
                        (u - 0.03, y + 0.8, 1.71), (u + 0.03, y + 0.8, 1.71),
                        (u - 0.03, y - 0.8, 0.83), (u + 0.03, y - 0.8, 0.83),
                        (u - 0.03, y + 0.8, 1.73), (u + 0.03, y + 0.8, 1.73)], (0.62, 0.70, 0.84))
    # cabina inverter
    cx0, cx1, cy0, cy1 = -L + 0.4, -L + 3.0, -L + 0.3, -L + 1.9
    b.box(cx0, cy0, 0.08, cx1, cy1, 2.4, WHITE)
    b.box(cx0 - 0.1, cy0 - 0.1, 2.4, cx1 + 0.1, cy1 + 0.1, 2.6, (0.24, 0.46, 0.76))
    k.face_box(b, "-y", cy0, cx0 + 0.4, cx0 + 1.2, 0, 0.08, 0.08, 2.0, (0.24, 0.46, 0.76))
    b.box(cx1 - 0.9, cy0 - 0.06, 1.5, cx1 - 0.3, cy0, 1.9, (0.98, 0.82, 0.22))  # cartello
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 1 in br:   # Rete più lunga: seconda cabina e traliccio davanti a destra
        b.box(cx1 + 0.3, cy0, 0.08, cx1 + 2.2, cy1, 2.0, WHITE)
        b.box(cx1 + 0.2, cy0 - 0.1, 2.0, cx1 + 2.3, cy1 + 0.1, 2.2, (0.24, 0.46, 0.76))
        ag.pylon(b, 3.6, -4.0, 7.0, s=0.6)
    if 2 in br:   # Energia pulita: prato fiorito tra le file e piccola pala eolica
        for _ in range(18):
            x, y = r2.uniform(-4.6, 4.6), r2.uniform(-2.0, 4.6)
            b.blob(x, y, 0.18, 0.18, r2.choice(FLOWERS), 0.7)
        ag.wind_turbine(b, 0.9 if 1 not in br else 1.2, -4.0, 7.5)


def parco(r, b, br=frozenset()):
    slab(b, -L, -L, L, L, 0, 0.08, GRASS)
    layout = r.choice(["croce", "anello", "diagonale"])
    z = 0.08
    if layout == "croce":
        slab(b, -0.8, -L, 0.8, L, z, z + 0.03, PATH)
        slab(b, -L, -0.8, L, 0.8, z, z + 0.03, PATH)
        cyl(b, 0, 0, z, z + 0.04, 2.2, 2.2, PATH, 16)
        centre = (0.0, 0.0)
    elif layout == "anello":
        for a in ((-3.6, -3.6, 3.6, -2.4), (-3.6, 2.4, 3.6, 3.6), (-3.6, -3.6, -2.4, 3.6), (2.4, -3.6, 3.6, 3.6)):
            slab(b, a[0], a[1], a[2], a[3], z, z + 0.03, PATH)
        slab(b, -0.7, -L, 0.7, -3.6, z, z + 0.03, PATH)
        centre = (0.0, 0.0)
    else:
        # sentiero diagonale fatto a gradini di lastre
        for i in range(10):
            t = -L + 0.5 + i
            slab(b, t - 0.75, t - 0.75, t + 0.75, t + 0.75, z, z + 0.03, PATH)
        centre = (2.4, -2.4)
    # elemento centrale: laghetto o fontanella
    cx, cy = centre
    if layout == "diagonale" or r.random() < 0.5:
        cyl(b, cx, cy, z, z + 0.25, 1.8, 1.8, STONE2, 14)
        cyl(b, cx, cy, z + 0.25, z + 0.28, 1.55, 1.55, WATER, 14)
    else:
        cyl(b, cx, cy, z, z + 0.5, 1.2, 1.2, STONE2, 10)
        cyl(b, cx, cy, z + 0.5, z + 0.53, 1.0, 1.0, WATER, 10)
        cyl(b, cx, cy, z + 0.5, z + 1.3, 0.2, 0.2, STONE, 8)
    # alberi agli angoli e sui bordi, lontani dai sentieri
    spots = [(-3.4, -3.4), (3.4, 3.4), (-3.4, 3.4), (3.4, -3.4), (-1.8, 4.0), (4.0, 1.6), (-4.1, 1.0),
             (1.6, -4.1)]
    if layout == "diagonale":
        spots = [(-3.0, 2.6), (-1.0, 3.8), (2.6, 3.8), (3.9, 1.2), (-3.9, -0.4), (0.8, -3.9), (-2.6, 0.6),
                 (4.0, 4.0)]
    # posti tenuti liberi per le aggiunte dei rami (gli alberi li' non si fanno)
    reserved = []
    if 1 in br:
        reserved.append((-3.0, 3.0, 2.3))
    if 2 in br:
        reserved += [(3.3, -3.3, 1.8), (3.0, 3.0, 2.3)]
    for x, y in spots:
        size, pine = r.uniform(0.85, 1.1), r.random() < 0.3
        if any((x - a) ** 2 + (y - c) ** 2 < d * d for a, c, d in reserved):
            r.choice(k.BUSHES), r.choice(k.BUSHES)   # stessi numeri a caso della base
            continue
        tree(b, x, y, z, r, size, pine=pine)
    # panchine, lampioni e aiuole
    bench(b, -2.4, -1.4, z) if layout != "diagonale" else bench(b, 0.6, 1.8, z)
    bench(b, 2.4, 1.4, z) if layout != "diagonale" else bench(b, -1.6, -0.2, z, False)
    lamp(b, 1.3, -1.3, z)
    lamp(b, -1.3, 1.3, z)
    for _ in range(6):
        x, y = r.uniform(-4.4, 4.4), r.uniform(-4.4, 4.4)
        if abs(x) < 1.2 or abs(y) < 1.2:
            continue
        b.blob(x, y, z + 0.15, 0.3, r.choice(FLOWERS), 0.7)
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 0 in br:   # Più verde: alberelli e aiuole fiorite lungo i bordi
        for x, y in ((-4.5, -1.8), (4.5, -1.6), (-1.8, -4.5), (4.5, 4.4), (-4.5, 4.5)):
            if not any((x - a) ** 2 + (y - c) ** 2 < d * d for a, c, d in reserved):
                tree(b, x, y, z, r2, 0.7)
        for _ in range(14):
            x, y = r2.uniform(-4.6, 4.6), r2.uniform(-4.6, 4.6)
            if (abs(x) > 1.4 and abs(y) > 1.4) and not any((x - a) ** 2 + (y - c) ** 2 < d * d
                                                         for a, c, d in reserved):
                b.blob(x, y, z + 0.15, 0.3, r2.choice(FLOWERS), 0.7)
    if 1 in br:   # Parco più grande: laghetto con ponticello
        cyl(b, -3.0, 3.0, z, z + 0.2, 2.1, 2.1, STONE2, 14)
        cyl(b, -3.0, 3.0, z + 0.2, z + 0.23, 1.9, 1.9, WATER, 14)
        ag.bridge(b, -5.0, -1.0, 3.0, z + 0.2)
    if 2 in br:   # Visitatori: chiosco dei gelati e giostrina
        ag.kiosk(b, 3.3, -3.4, (0.92, 0.50, 0.80), 1.8)
        ag.carousel(b, 3.0, 3.0)


def piazza(r, b, br=frozenset()):
    slab(b, -L, -L, L, L, 0, 0.08, STONE)
    z = 0.08
    # bordo e disegno a raggiera piu' scuri
    for a in ((-L, -L, L, -L + 0.5), (-L, L - 0.5, L, L), (-L, -L, -L + 0.5, L), (L - 0.5, -L, L, L)):
        slab(b, a[0], a[1], a[2], a[3], z, z + 0.02, STONE2)
    cyl(b, 0, 0, z, z + 0.02, 3.4, 3.4, STONE2, 16)
    cyl(b, 0, 0, z, z + 0.03, 3.0, 3.0, STONE, 16)
    # fontana ottagonale
    cyl(b, 0, 0, z, z + 0.6, 2.2, 2.2, STONE2, 8)
    cyl(b, 0, 0, z + 0.6, z + 0.63, 1.95, 1.95, WATER, 8)
    cyl(b, 0, 0, z + 0.6, z + 1.8, 0.3, 0.25, STONE, 8)
    cyl(b, 0, 0, z + 1.8, z + 2.1, 0.9, 1.0, STONE2, 8)
    cyl(b, 0, 0, z + 2.1, z + 2.12, 0.85, 0.85, WATER, 8)
    cyl(b, 0, 0, z + 2.1, z + 2.7, 0.12, 0.08, STONE, 6)
    # alberi in vasi quadrati agli angoli, panchine e lampioni
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 3.6, sy * 3.6
            b.box(x - 0.7, y - 0.7, z, x + 0.7, y + 0.7, z + 0.6, STONE2)
            b.box(x - 0.55, y - 0.55, z + 0.6, x + 0.55, y + 0.55, z + 0.62, (0.40, 0.30, 0.22))
            tree(b, x, y, z + 0.6, r, 0.9)
            lamp(b, sx * 3.6, sy * 1.2, z)
    if 1 not in br:
        bench(b, 0, -3.8, z)
    if 0 not in br:
        bench(b, 0, 3.8, z)
    bench(b, -3.8, 0, z, False)
    bench(b, 3.8, 0, z, False)
    # chiosco con tenda colorata (con il bar dei tavolini prende il suo posto)
    has_kiosk, kcol, kside = r.random() < 0.7, r.choice(CONTAINERS), r.random() < 0.5
    if has_kiosk and 2 not in br:
        x, y = 2.2, -2.6 if kside else 2.6
        b.box(x - 0.6, y - 0.5, z, x + 0.6, y + 0.5, z + 1.6, WHITE)
        b.box(x - 0.8, y - 0.7, z + 1.6, x + 0.8, y + 0.7, z + 1.9, kcol)
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 0 in br:   # Più monete: bancarelle del mercato dietro la fontana
        for i, x in enumerate((-2.3, 0.0, 2.3)):
            ag.stall(b, x, 3.5, CONTAINERS[(i * 2) % len(CONTAINERS)])
    if 1 in br:   # Clienti da lontano: fermata del bus sul davanti
        ag.bus_stop(b, -0.6, -4.3)
    if 2 in br:   # Clienti affezionati: bar con tavolini e ombrelloni
        ag.kiosk(b, -2.4, -2.6, (0.94, 0.56, 0.14), 1.8)
        for x, y in ((2.6, -2.4), (2.2, 2.3) if 0 not in br else (-2.6, 2.2)):
            ag.table_parasol(b, x, y, r2.choice(CONTAINERS))


def porto(r, b, br=frozenset()):
    # acqua dietro, banchina davanti (verso la strada)
    yq = 0.6
    slab(b, -L, yq, L, L, 0, 0.03, WATER)
    slab(b, -L, -L, L, yq, 0, 0.2, CONCRETE)
    slab(b, -L, yq - 0.25, L, yq, 0.2, 0.23, (0.98, 0.82, 0.22))   # bordo giallo
    for x in (-3.6, -1.2, 1.2, 3.6):
        cyl(b, x, yq - 0.5, 0.2, 0.55, 0.18, 0.15, DARK, 8)
    # gru a portale che sporge sull'acqua
    crane = r.choice([RED, (0.94, 0.56, 0.14), (0.24, 0.46, 0.76)])
    cx0, cx1 = 0.4, 3.4
    for x in (cx0, cx1):
        for y in (-2.0, yq - 0.6):
            b.box(x - 0.15, y - 0.15, 0.2, x + 0.15, y + 0.15, 6.0, crane)
        b.box(x - 0.15, -2.0, 5.8, x + 0.15, yq - 0.6, 6.1, crane)
    b.box(cx0 - 0.2, -2.6, 6.0, cx1 + 0.2, L + 1.2, 6.5, crane)    # braccio
    b.box(cx0 + 0.6, -1.6, 6.5, cx1 - 0.6, -0.2, 7.6, WHITE)       # cabina
    k.face_box(b, "-y", -1.6, cx0 + 0.9, cx1 - 0.9, 0, 0.05, 6.8, 7.3, k.GLASS)
    b.box(1.8, 3.0, 3.2, 2.0, 3.2, 6.0, DARK)                      # cavo
    # container impilati (Più materiali: pile piu' alte)
    for i in range(r.choice([5, 6, 7]) + (5 if 0 in br else 0)):
        col = r.choice(CONTAINERS)
        x = -4.4 + (i % 3) * 1.15
        y0 = -3.8 if i < 3 else -1.2
        zc = 0.2 + (i // 6) * 1.1 if 0 not in br else 0.2 + (i // 6) * 1.1
        b.box(x, y0, zc, x + 1.0, y0 + 2.4, zc + 1.05, col)
        for j in range(1, 6):
            yy = y0 + j * 0.4
            b.box(x - 0.03, yy - 0.04, zc + 0.1, x + 1.03, yy + 0.04, zc + 0.95, col)
        b.box(x + 0.1, y0 - 0.03, zc + 0.1, x + 0.9, y0, zc + 0.95, DARK)
    if 1 in br:   # Commercio: nave cargo attraccata (al posto della barchetta)
        _ag().cargo_ship(b, -4.6, 2.2, 3.1)
    if 2 in br:   # Meno rumore: fila di alberi sul bordo sinistro e davanti
        _ag().tree_row(b, random.Random(7), [(-4.5, -4.5), (-4.5, -2.6), (-4.5, -0.8), (-2.6, -4.5)], 0.2, 0.9)
    if 1 in br:
        return
    # barchetta
    bx, by = -2.2, 3.0
    b.poly([(bx - 1.6, by - 0.6, 0.0), (bx + 1.2, by - 0.6, 0.0), (bx - 1.6, by + 0.6, 0.0),
            (bx + 1.2, by + 0.6, 0.0), (bx - 1.8, by - 0.8, 0.6), (bx + 1.4, by - 0.8, 0.6),
            (bx - 1.8, by + 0.8, 0.6), (bx + 1.4, by + 0.8, 0.6), (bx + 2.4, by, 0.6)], WHITE)
    b.box(bx - 1.0, by - 0.5, 0.6, bx + 0.4, by + 0.5, 1.5, RED)
    k.face_box(b, "+x", bx + 0.4, by - 0.35, by + 0.35, 0, 0.04, 1.0, 1.35, k.GLASS)


# --- belvedere ---------------------------------------------------------------------

def belvedere(r, b, br=frozenset()):
    accent = r.choice([(0.36, 0.42, 0.82), (0.52, 0.32, 0.72), (0.16, 0.56, 0.62)])
    # padiglione d'ingresso basso
    x0, x1, y0, y1 = -3.0, 3.0, -3.0, 3.0
    walls(b, x0, y0, x1, y1, 3.0, WHITE)
    parapet(b, x0, y0, x1, y1, 3.0, WHITE)
    windows_band(b, "-y", y0, x0 + 0.4, x1 - 0.4, 0.9, 2.5, accent, 1.2)
    windows_band(b, "+x", x1, y0 + 0.4, y1 - 0.4, 0.9, 2.5, accent, 1.2)
    k.face_box(b, "-y", y0, -0.7, 0.7, 0, 0.2, k.BASE, 2.5, DARK)
    # fusto
    cyl(b, 0, 0, 3.0, 17.0, 1.0, 0.8, CONCRETE, 12)
    for z in (7.0, 11.0):
        cyl(b, 0, 0, z, z + 0.3, 0.95, 0.9, accent, 12)
    # capsula panoramica: anello basso, vetro, tetto
    cyl(b, 0, 0, 16.4, 17.2, 1.2, 2.6, WHITE, 16)
    cyl(b, 0, 0, 17.2, 18.6, 2.6, 2.6, k.GLASS, 16)
    for a in range(8):
        ang = a * math.pi / 4
        x, y = 2.55 * math.cos(ang), 2.55 * math.sin(ang)
        b.box(x - 0.1, y - 0.1, 17.2, x + 0.1, y + 0.1, 18.6, WHITE)
    cyl(b, 0, 0, 18.6, 19.0, 2.8, 2.8, accent, 16)
    cyl(b, 0, 0, 19.0, 19.8, 2.4, 1.2, WHITE, 16)
    # antenna con luce rossa
    cyl(b, 0, 0, 19.8, 23.5, 0.12, 0.06, METAL, 6)
    b.blob(0, 0, 23.6, 0.2, RED, 1.0)
    if not br:
        return
    ag, r2 = _ag(), random.Random(r.random())
    if 0 in br:   # Più monete: ristorante panoramico, un anello di vetro piu' largo sotto la capsula
        cyl(b, 0, 0, 14.4, 15.0, 1.0, 3.4, WHITE, 16)
        cyl(b, 0, 0, 15.0, 16.2, 3.4, 3.4, k.GLASS, 16)
        cyl(b, 0, 0, 16.2, 16.45, 3.55, 3.55, accent, 16)
    if 1 in br:   # Clienti da lontano: insegna sul fusto e fari sul tetto
        for z in (8.0, 9.2, 10.4):
            b.box(-0.55, -1.15, z, 0.55, -0.85, z + 0.8, accent)
            b.box(-0.35, -1.2, z + 0.2, 0.35, -1.15, z + 0.6, WHITE)
        for a in range(4):
            ang = a * math.pi / 2 + math.pi / 4
            x, y = 1.8 * math.cos(ang), 1.8 * math.sin(ang)
            cyl(b, x, y, 19.0, 19.6, 0.25, 0.35, (1.0, 0.93, 0.62), 8)
    if 2 in br:   # Clienti affezionati: giardino con alberi, panchine e negozio di souvenir
        b.box(3.5, -3.0, 0, 5.1, -0.6, 2.4, (0.94, 0.56, 0.14))
        b.box(3.4, -3.1, 2.4, 5.2, -0.5, 2.6, WHITE)
        k.face_box(b, "-y", -3.0, 3.8, 4.8, 0, 0.05, 0.6, 2.0, k.GLASS)
        b.box(-5.2, -3.4, 0, -3.4, 3.4, 0.06, GRASS)
        ag.tree_row(b, r2, [(-4.4, -2.4), (-4.4, 2.2), (4.4, 2.0)], 0, 0.9)
        bench(b, -4.0, -0.2, 0, False)


BUILDERS = {"segheria": fabbrica, "centrale": centrale, "torre_acqua": torre_acqua,
            "raffineria": raffineria, "campo_solare": campo_solare, "parco": parco,
            "piazza": piazza, "porto": porto, "belvedere": belvedere}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out, kind = argv[0].rstrip("/\\"), argv[1]
    fn = BUILDERS[kind]
    masks = [int(m) for m in argv[3].split(",")] if len(argv) > 3 else list(range(8))
    for seed, mask in [(s, m) for s in [int(x) for x in argv[2].split(",")] for m in masks]:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        k._mats.clear()
        b = k.Builder()
        fn(random.Random(seed * 104729 + len(kind)), b, frozenset(i for i in range(3) if mask >> i & 1))
        ob = b.finish("%s_%d" % (kind, seed))
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        path = "%s/%s_%d%s.glb" % (out, kind, seed, "_b%d" % mask if mask else "")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
        print("fatto", path, "triangoli", sum(len(p.vertices) - 2 for p in ob.data.polygons))


if __name__ == "__main__":
    main()
