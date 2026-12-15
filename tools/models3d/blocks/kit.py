"""Strade, auto e piccoli oggetti a blocchi colorati, al posto dei pezzi Kenney.

Ogni pezzo ha lo STESSO nome, la stessa misura e la stessa orientazione del pezzo
Kenney che sostituisce (misurati dai file in assets/kenney), cosi' il codice del
gioco non cambia: Models.instance() prende assets/models/kit/<pacchetto>/<nome>.glb
se esiste, altrimenti il Kenney.

Uso:  blender -b -P kit.py -- <cartella_uscita>        (fa tutti i pezzi)
Assi: Godot +X = Blender +X, Godot +Z = Blender -Y, Godot +Y = Blender +Z.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casa as k  # noqa: E402
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix  # noqa: E402
from edifici import cyl  # noqa: E402

ASPHALT = (0.38, 0.40, 0.47)
SIDEWALK = (0.88, 0.86, 0.80)
CURB = (0.66, 0.66, 0.70)
LINE = (0.96, 0.94, 0.84)
DARK = (0.22, 0.23, 0.28)
WHITE = (0.97, 0.97, 0.95)
METAL = (0.70, 0.72, 0.76)
TRUNK = (0.50, 0.34, 0.22)
GLASS = (0.30, 0.46, 0.66)
LAMP = (1.0, 0.93, 0.62)
RED_L = (0.92, 0.16, 0.14)
TYRE = (0.16, 0.16, 0.18)


def hcyl(b, axis, c, length, r, rgb, seg=10):
    """Cilindro orizzontale lungo 'x' o 'y', centrato in c."""
    res = bmesh.ops.create_cone(b.bm, cap_ends=True, cap_tris=False, segments=seg,
                                radius1=r, radius2=r, depth=length)
    rot = Matrix.Rotation(math.pi / 2, 4, "Y" if axis == "x" else "X")
    bmesh.ops.transform(b.bm, matrix=Matrix.Translation(c) @ rot, verts=res["verts"])
    mi = b._mi(rgb)
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mi


# --- strade (tessera 1x1, alta 0.02 come Kenney) ----------------------------------
# lati come in Models.ROAD_PIECES: E = +X, W = -X, S = Godot +Z = Blender -Y, N = Blender +Y
ROADS = {
    "road-straight": ["E", "W"],
    "road-end": ["E"],
    "road-bend": ["W", "S"],
    "road-intersection": ["E", "W", "S"],
    "road-crossroad": ["E", "W", "S", "N"],
    "road-square": [],
}
SIDE_VEC = {"E": (1, 0), "W": (-1, 0), "S": (0, -1), "N": (0, 1)}
SW, ZA, ZS = 0.35, 0.012, 0.026   # bordo del marciapiede, quota asfalto, quota marciapiede


def road(b, open_sides):
    b.box(-0.5, -0.5, 0, 0.5, 0.5, ZA, ASPHALT)
    # marciapiede agli angoli (sempre) e sui lati chiusi
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box(min(sx * SW, sx * 0.5), min(sy * SW, sy * 0.5), 0, max(sx * SW, sx * 0.5),
                  max(sy * SW, sy * 0.5), ZS, SIDEWALK)
    for side, (dx, dy) in SIDE_VEC.items():
        if side in open_sides:
            continue
        if dx:
            b.box(min(dx * SW, dx * 0.5), -0.5, 0, max(dx * SW, dx * 0.5), 0.5, ZS, SIDEWALK)
        else:
            b.box(-0.5, min(dy * SW, dy * 0.5), 0, 0.5, max(dy * SW, dy * 0.5), ZS, SIDEWALK)
    # cordolo: bordino piu' scuro dove il marciapiede incontra l'asfalto
    for side, (dx, dy) in SIDE_VEC.items():
        closed = side not in open_sides
        if closed:
            if dx:
                b.box(dx * SW - 0.012, -SW, 0, dx * SW + 0.012, SW, ZS + 0.003, CURB)
            else:
                b.box(-SW, dy * SW - 0.012, 0, SW, dy * SW + 0.012, ZS + 0.003, CURB)
        else:
            # due pezzetti di cordolo ai lati del braccio aperto
            for s in (-1, 1):
                if dx:
                    b.box(min(dx * SW, dx * 0.5), s * SW - 0.012, 0, max(dx * SW, dx * 0.5),
                          s * SW + 0.012, ZS + 0.003, CURB)
                else:
                    b.box(s * SW - 0.012, min(dy * SW, dy * 0.5), 0, s * SW + 0.012,
                          max(dy * SW, dy * 0.5), ZS + 0.003, CURB)
    # mezzeria tratteggiata (solo strade semplici: negli incroci ci sono le strisce pedonali)
    if 1 <= len(open_sides) <= 2:
        for side in open_sides:
            dx, dy = SIDE_VEC[side]
            t = 0.04
            while t < 0.46:
                t1 = min(t + 0.11, 0.5)
                if dx:
                    b.box(min(dx * t, dx * t1), -0.012, 0, max(dx * t, dx * t1), 0.012, ZA + 0.002, LINE)
                else:
                    b.box(-0.012, min(dy * t, dy * t1), 0, 0.012, max(dy * t, dy * t1), ZA + 0.002, LINE)
                t += 0.2
    if not open_sides:   # piazzola: aiuola al centro
        b.box(-0.18, -0.18, 0, 0.18, 0.18, ZS, SIDEWALK)
        b.box(-0.14, -0.14, 0, 0.14, 0.14, ZS + 0.004, (0.46, 0.70, 0.34))


# --- arredo stradale ------------------------------------------------------------------

def traffic_light(b):
    # Kenney: alto 0.515, sottile; luci verso +Z Godot (strada) e verso -Z
    cyl(b, 0, 0, 0, 0.04, 0.05, 0.045, DARK, 8)
    cyl(b, 0, 0, 0.04, 0.36, 0.016, 0.016, DARK, 8)
    b.box(-0.035, -0.03, 0.34, 0.035, 0.03, 0.515, (0.20, 0.21, 0.25))
    for i, col in enumerate((RED_L, (0.98, 0.76, 0.14), (0.22, 0.80, 0.36))):
        z = 0.48 - i * 0.05
        for s in (-1, 1):
            b.box(-0.018, s * 0.03, z - 0.018, 0.018, s * 0.04, z + 0.018, col)


def light_square(b):
    # lampione: palo e braccio verso -Z Godot (= +Y Blender), alto 0.6
    cyl(b, 0, 0, 0, 0.03, 0.045, 0.04, DARK, 8)
    cyl(b, 0, 0, 0.03, 0.6, 0.016, 0.014, DARK, 8)
    b.box(-0.012, 0, 0.57, 0.012, 0.2, 0.595, DARK)
    b.box(-0.03, 0.15, 0.545, 0.03, 0.215, 0.585, DARK)
    b.box(-0.025, 0.155, 0.535, 0.025, 0.21, 0.545, LAMP)


def light_curved_double(b):
    cyl(b, 0, 0, 0, 0.03, 0.045, 0.04, DARK, 8)
    cyl(b, 0, 0, 0.03, 0.675, 0.016, 0.014, DARK, 8)
    for s in (-1, 1):
        b.box(-0.012, min(0, s * 0.2), 0.63, 0.012, max(0, s * 0.2), 0.65, DARK)
        cyl(b, 0, s * 0.17, 0.57, 0.63, 0.04, 0.025, DARK, 8)
        cyl(b, 0, s * 0.17, 0.56, 0.57, 0.035, 0.035, LAMP, 8)


def electricity_pole(b):
    cyl(b, 0, 0, 0, 0.52, 0.03, 0.022, TRUNK, 8)
    b.box(-0.29, -0.02, 0.44, 0.29, 0.02, 0.48, TRUNK)
    for x in (-0.24, 0.0, 0.24):
        cyl(b, x, 0, 0.48, 0.525, 0.014, 0.01, WHITE, 6)


# --- verde -----------------------------------------------------------------------------

def tree_small(b):
    # Kenney: ~0.24 di larghezza, 0.57 di altezza
    cyl(b, 0, 0, 0, 0.22, 0.025, 0.02, TRUNK, 6)
    b.blob(0, 0, 0.3, 0.115, k.BUSHES[0], 1.05)
    b.blob(0.01, -0.01, 0.45, 0.085, k.BUSHES[2], 1.1)


def tree_large(b):
    cyl(b, 0, 0, 0, 0.3, 0.03, 0.024, TRUNK, 6)
    b.blob(0, 0, 0.38, 0.12, k.BUSHES[1], 1.0)
    b.blob(0.0, 0.0, 0.55, 0.1, k.BUSHES[0], 1.05)
    b.blob(0.0, 0.0, 0.69, 0.07, k.BUSHES[2], 1.1)


def planter(b):
    b.box(-0.2, -0.15, 0, 0.2, 0.15, 0.1, (0.62, 0.42, 0.28))
    b.box(-0.17, -0.12, 0.1, 0.17, 0.12, 0.105, (0.40, 0.30, 0.22))
    for x, col in ((-0.1, k.BUSHES[0]), (0.0, (0.92, 0.30, 0.36)), (0.1, k.BUSHES[2])):
        b.blob(x, 0, 0.13, 0.065, col, 0.9)


def parasol(b, col):
    cyl(b, 0, 0, 0, 0.18, 0.08, 0.08, WHITE, 10)            # tavolino
    cyl(b, 0, 0, 0.18, 0.4, 0.01, 0.01, DARK, 6)
    cyl(b, 0, 0, 0.33, 0.45, 0.19, 0.0, col, 8)
    for a in range(3):                                         # sgabelli
        ang = a * 2 * math.pi / 3
        cyl(b, 0.15 * math.cos(ang), 0.15 * math.sin(ang), 0, 0.1, 0.035, 0.035, col, 6)


# --- oggetti industriali -----------------------------------------------------------

def chimney_large(b):
    b.box(-0.54, -0.54, 0, 0.54, 0.54, 0.25, (0.62, 0.62, 0.64))
    cyl(b, 0, 0, 0.25, 1.65, 0.36, 0.26, (0.72, 0.38, 0.30), 12)
    for z in (1.2, 1.45):
        cyl(b, 0, 0, z, z + 0.08, 0.31, 0.3, WHITE, 12)
    cyl(b, 0, 0, 1.65, 1.7, 0.29, 0.29, DARK, 12)


def detail_tank(b):
    for x in (-0.25, 0.25):
        b.box(x - 0.05, -0.2, 0, x + 0.05, 0.2, 0.12, DARK)
    hcyl(b, "x", (0, 0, 0.26), 0.82, 0.155, WHITE, 12)
    hcyl(b, "x", (0, 0, 0.26), 0.12, 0.16, (0.96, 0.56, 0.16), 12)
    b.box(-0.02, -0.02, 0.4, 0.02, 0.02, 0.415, DARK)


def detail_tank_large(b):
    cyl(b, 0, 0, 0, 0.8, 0.74, 0.74, WHITE, 16)
    cyl(b, 0, 0, 0.55, 0.62, 0.745, 0.745, (0.96, 0.56, 0.16), 16)
    cyl(b, 0, 0, 0.8, 0.96, 0.74, 0.4, WHITE, 16)
    b.box(-0.04, 0.74, 0, 0.04, 0.89, 0.8, METAL)             # scala (verso -Z Godot)


def container(b, col):
    # Kenney: 0.37 x 0.35 x 0.82 (lungo sull'asse Z di Godot)
    b.box(-0.18, -0.41, 0, 0.18, 0.41, 0.34, col)
    for i in range(1, 8):
        y = -0.41 + i * 0.1025
        b.box(-0.186, y - 0.012, 0.03, 0.186, y + 0.012, 0.31, col)
    b.box(-0.15, -0.416, 0.03, 0.15, -0.41, 0.31, DARK)        # porte
    b.box(-0.005, -0.42, 0.04, 0.005, -0.41, 0.3, METAL)


def solar_group(b):
    for i in range(2):
        for j in range(3):
            cx, cy = -0.5 + j * 0.5, -0.22 + i * 0.44
            b.poly([(cx - 0.22, cy - 0.2, 0.08), (cx + 0.22, cy - 0.2, 0.08), (cx - 0.22, cy + 0.2, 0.24),
                    (cx + 0.22, cy + 0.2, 0.24), (cx - 0.22, cy - 0.2, 0.1), (cx + 0.22, cy - 0.2, 0.1),
                    (cx - 0.22, cy + 0.2, 0.262), (cx + 0.22, cy + 0.2, 0.262)], (0.16, 0.26, 0.52))
            for x in (cx - 0.15, cx + 0.15):
                b.box(x - 0.015, cy - 0.015, 0, x + 0.015, cy + 0.015, 0.16, METAL)


# --- auto (stesse proporzioni da giocattolo dei Kenney: larga 1.5, lunga ~2.6) ---------

def wheels(b, y_front, y_back, x=0.62):
    for y in (y_front, y_back):
        for s in (-1, 1):
            hcyl(b, "x", (s * x, y, 0.28), 0.22, 0.28, TYRE, 10)
            hcyl(b, "x", (s * (x + 0.02), y, 0.28), 0.2, 0.13, METAL, 8)


def lights(b, y0, y1, z):
    """Fari davanti (y0, verso -Y) e fanali dietro (y1)."""
    for s in (-1, 1):
        b.box(s * 0.5 - 0.12, y0 - 0.03, z, s * 0.5 + 0.12, y0, z + 0.12, LAMP)
        b.box(s * 0.52 - 0.1, y1, z, s * 0.52 + 0.1, y1 + 0.03, z + 0.12, RED_L)
    b.box(-0.74, y0 - 0.06, 0.2, 0.74, y0, 0.32, DARK)          # paraurti
    b.box(-0.74, y1, 0.2, 0.74, y1 + 0.06, 0.32, DARK)


def cabin(b, x, y0, y1, z0, z1, col, slope=0.15):
    """Abitacolo con vetri tutto intorno (montanti del colore della carrozzeria)."""
    b.poly([(-x, y0 + slope, z1), (x, y0 + slope, z1), (-x, y1 - slope * 0.5, z1), (x, y1 - slope * 0.5, z1),
            (-x - 0.02, y0, z0), (x + 0.02, y0, z0), (-x - 0.02, y1, z0), (x + 0.02, y1, z0)], col)
    t = 0.012
    # parabrezza, lunotto e finestrini: pannelli scuri appena fuori dalla superficie
    b.poly([(-x + 0.08, y0 + 0.02 - t, z0 + 0.05), (x - 0.08, y0 + 0.02 - t, z0 + 0.05),
            (-x + 0.08, y0 + slope - 0.02 - t, z1 - 0.05), (x - 0.08, y0 + slope - 0.02 - t, z1 - 0.05),
            (-x + 0.08, y0 + 0.02 + 0.01, z0 + 0.05), (x - 0.08, y0 + 0.02 + 0.01, z0 + 0.05)], GLASS)
    for s in (-1, 1):
        b.box(s * (x + 0.005), y0 + slope + 0.06, z0 + 0.06, s * (x + 0.03), y1 - 0.12, z1 - 0.07, GLASS)
    b.box(-x + 0.08, y1 - 0.03, z0 + 0.06, x - 0.08, y1 + 0.01, z1 - 0.08, GLASS)


def car(b, kind):
    col = {"sedan": (0.20, 0.44, 0.82), "sedan-sports": (0.86, 0.20, 0.18),
           "hatchback-sports": (0.40, 0.72, 0.30), "suv": (0.70, 0.72, 0.76),
           "suv-luxury": (0.18, 0.19, 0.22), "taxi": (0.98, 0.78, 0.12),
           "police": WHITE, "van": WHITE}.get(kind, WHITE)
    if kind in ("sedan", "taxi", "police", "sedan-sports"):
        low = kind == "sedan-sports"
        zt = 0.68 if low else 0.75
        b.box(-0.74, -1.25, 0.22, 0.74, 1.25, zt, col)
        cabin(b, 0.64, -0.45, 0.8, zt, 1.05 if low else 1.25, col, 0.25 if low else 0.18)
        wheels(b, -0.8, 0.8)
        lights(b, -1.25, 1.25, zt - 0.2)
        if kind == "taxi":
            b.box(-0.18, 0.1, 1.25, 0.18, 0.35, 1.36, WHITE)
            b.box(-0.745, -1.0, 0.45, 0.745, 1.0, 0.52, DARK)    # scacchi semplificati: fascia
        if kind == "police":
            b.box(-0.745, -0.9, 0.3, 0.745, 0.9, 0.62, (0.16, 0.26, 0.56))
            b.box(-0.3, 0.05, 1.25, -0.02, 0.3, 1.36, RED_L)
            b.box(0.02, 0.05, 1.25, 0.3, 0.3, 1.36, (0.20, 0.40, 0.92))
    elif kind == "hatchback-sports":
        b.box(-0.72, -1.1, 0.22, 0.72, 1.05, 0.72, col)
        cabin(b, 0.62, -0.35, 1.0, 0.72, 1.18, col, 0.2)
        wheels(b, -0.7, 0.7)
        lights(b, -1.1, 1.05, 0.5)
    elif kind in ("suv", "suv-luxury"):
        b.box(-0.75, -1.3, 0.3, 0.75, 1.3, 0.85, col)
        cabin(b, 0.66, -0.5, 1.2, 0.85, 1.3, col, 0.14)
        wheels(b, -0.85, 0.85, 0.63)
        lights(b, -1.3, 1.3, 0.62)
        b.box(-0.5, -0.2, 1.3, -0.44, 1.0, 1.34, DARK)          # barre sul tetto
        b.box(0.44, -0.2, 1.3, 0.5, 1.0, 1.34, DARK)
    elif kind in ("van", "ambulance"):
        b.box(-0.75, -1.4, 0.22, 0.75, 1.35, 0.8, col)
        b.box(-0.74, -0.5, 0.8, 0.74, 1.35, 1.35, col)
        b.poly([(-0.72, -1.4, 0.8), (0.72, -1.4, 0.8), (-0.72, -0.5, 1.33), (0.72, -0.5, 1.33),
                (-0.72, -0.5, 0.8), (0.72, -0.5, 0.8)], col)
        b.poly([(-0.6, -1.43, 0.84), (0.6, -1.43, 0.84), (-0.6, -0.58, 1.3), (0.6, -0.58, 1.3),
                (-0.6, -1.38, 0.84), (0.6, -1.38, 0.84)], GLASS)
        for s in (-1, 1):
            b.box(s * 0.745, -0.45, 0.88, s * 0.76, 0.05, 1.22, GLASS)
        wheels(b, -0.85, 0.85)
        lights(b, -1.4, 1.35, 0.55)
        if kind == "ambulance":
            b.box(-0.755, -1.2, 0.6, 0.755, 1.3, 0.72, RED_L)
            b.box(-0.3, -0.45, 1.35, -0.02, -0.2, 1.45, RED_L)
            b.box(0.02, -0.45, 1.35, 0.3, -0.2, 1.45, (0.20, 0.40, 0.92))
    else:
        # mezzi da lavoro: cabina davanti + cassone dietro
        cab_col = {"delivery": WHITE, "truck": (0.24, 0.46, 0.80), "firetruck": (0.86, 0.18, 0.16),
                   "garbage-truck": (0.26, 0.62, 0.34)}[kind]
        L = 1.7 if kind == "firetruck" else 1.5
        b.box(-0.75, -L, 0.25, 0.75, -L + 1.0, 1.0, cab_col)
        b.box(-0.68, -L + 0.1, 1.0, 0.68, -L + 0.95, 1.3, cab_col)
        b.box(-0.6, -L - 0.01, 1.03, 0.6, -L + 0.12, 1.25, GLASS)
        for s in (-1, 1):
            b.box(s * 0.685, -L + 0.2, 1.04, s * 0.7, -L + 0.8, 1.25, GLASS)
        b.box(-0.7, -L + 1.0, 0.22, 0.7, L, 0.4, DARK)          # telaio
        box_col = {"delivery": (0.92, 0.56, 0.20), "truck": WHITE, "firetruck": cab_col,
                   "garbage-truck": cab_col}[kind]
        if kind == "garbage-truck":
            b.poly([(-0.75, -L + 1.05, 0.4), (0.75, -L + 1.05, 0.4), (-0.75, L, 0.4), (0.75, L, 0.4),
                    (-0.75, -L + 1.05, 1.3), (0.75, -L + 1.05, 1.3), (-0.75, L - 0.3, 1.1),
                    (0.75, L - 0.3, 1.1)], box_col)
            b.box(-0.6, L - 0.1, 0.35, 0.6, L + 0.05, 0.9, DARK)
        else:
            top = 1.45 if kind != "firetruck" else 1.15
            b.box(-0.75, -L + 1.05, 0.4, 0.75, L, top, box_col)
        if kind == "firetruck":
            b.box(-0.76, -L + 1.05, 0.62, 0.76, L, 0.72, WHITE)
            for s in (-0.3, 0.3):                                 # scala
                b.box(s - 0.04, -L + 0.6, 1.22, s + 0.04, L - 0.1, 1.3, METAL)
            for i in range(9):
                y = -L + 0.7 + i * 0.3
                b.box(-0.3, y - 0.025, 1.24, 0.3, y + 0.025, 1.28, METAL)
            b.box(-0.3, -L + 0.3, 1.3, 0.3, -L + 0.55, 1.4, (0.20, 0.40, 0.92))
        if kind == "delivery":
            b.box(-0.755, -0.2, 0.8, 0.755, 0.9, 1.1, WHITE)        # fascia col "logo"
        wheels(b, -L + 0.45, L - 0.45)
        lights(b, -L, L, 0.5)


CARS = ["sedan", "sedan-sports", "hatchback-sports", "suv", "suv-luxury", "van", "taxi", "delivery",
        "truck", "police", "ambulance", "firetruck", "garbage-truck"]

PIECES = {}
for _n, _s in ROADS.items():
    PIECES["roads/" + _n] = (lambda s: lambda b: road(b, s))(_s)
PIECES.update({
    "roads/traffic-light": traffic_light, "roads/light-square": light_square,
    "roads/light-curved-double": light_curved_double, "roads/electricity-pole": electricity_pole,
    "suburban/tree-small": tree_small, "suburban/tree-large": tree_large, "suburban/planter": planter,
    "commercial/detail-parasol-a": lambda b: parasol(b, (0.86, 0.22, 0.20)),
    "commercial/detail-parasol-b": lambda b: parasol(b, (0.20, 0.44, 0.82)),
    "industrial/chimney-large": chimney_large, "industrial/detail-tank": detail_tank,
    "industrial/detail-tank-large": detail_tank_large,
    "industrial/shipping-container-a": lambda b: container(b, (0.84, 0.24, 0.20)),
    "industrial/shipping-container-b": lambda b: container(b, (0.18, 0.42, 0.76)),
    "industrial/shipping-container-c": lambda b: container(b, (0.22, 0.58, 0.32)),
    "industrial/solar-panel-landscape-group": solar_group,
})
for _c in CARS:
    PIECES["cars/" + _c] = (lambda c: lambda b: car(b, c))(_c)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0].rstrip("/\\")
    only = argv[1].split(",") if len(argv) > 1 else None
    for name, fn in PIECES.items():
        if only and not any(o in name for o in only):
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        k._mats.clear()
        b = k.Builder()
        fn(b)
        ob = b.finish(name.split("/")[-1])
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        path = "%s/%s.glb" % (out, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
        print("fatto", path, "triangoli", sum(len(p.vertices) - 2 for p in ob.data.polygons))


if __name__ == "__main__":
    main()
