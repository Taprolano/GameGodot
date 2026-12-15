"""Icone dell'interfaccia fatte come modellini 3D a blocchi (stesso stile degli edifici)
e fotografate con Blender (Cycles) su fondo trasparente.

Ogni icona riprende il soggetto della vecchia icona SVG (assets/ui/icons/<nome>.svg),
con gli stessi colori, ma in 3D. Il contorno scuro (#2B3440, come le icone SVG e il
tema dell'interfaccia) lo aggiunge contorno() dopo il render, cosi' restano leggibili
anche a 32 pixel.

Uso:  python -c "import sys,runpy; sys.argv=['x','--',OUT]; runpy.run_path('icone.py', run_name='__main__')"
      (argomento facoltativo dopo OUT: nomi da fare, separati da virgola)
Esce: OUT/<nome>.png, 256x256 con trasparenza. Nel gioco: assets/ui/icons_3d/<nome>.png
(Ui.icon() le preferisce alle SVG).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casa as k  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from edifici import cyl  # noqa: E402
from kit import hcyl  # noqa: E402

INK = (0.169, 0.204, 0.251)          # #2B3440
GOLD = (0.96, 0.72, 0.18)
GOLD_D = (0.84, 0.56, 0.10)
YELLOW = (0.99, 0.84, 0.22)
WOOD = (0.86, 0.62, 0.38)
WOOD_D = (0.66, 0.44, 0.26)
BRICK = (0.80, 0.42, 0.30)
SKIN = (0.96, 0.80, 0.64)
BLUE = (0.30, 0.56, 0.86)
BLUE_L = (0.56, 0.76, 0.94)
PINK = (0.97, 0.52, 0.56)
PURPLE = (0.66, 0.54, 0.92)
PURPLE_D = (0.46, 0.34, 0.78)
TEAL = (0.30, 0.76, 0.71)
CREAM = (0.99, 0.96, 0.88)
GREEN = (0.34, 0.72, 0.40)
GREEN_D = (0.24, 0.56, 0.30)
GRASS = (0.62, 0.82, 0.42)
SAND = (0.96, 0.86, 0.60)
WATER = (0.30, 0.64, 0.90)
ROCK = (0.60, 0.62, 0.68)
SNOW = (0.97, 0.97, 0.98)
ORANGE = (0.94, 0.56, 0.22)
RED = (0.92, 0.30, 0.28)
WHITE = (0.98, 0.98, 0.96)
METAL = (0.70, 0.72, 0.76)
DARK = (0.24, 0.26, 0.32)


def sphere(b, c, r, rgb, sx=1.0, sy=1.0, sz=1.0, seg=16):
    res = bmesh.ops.create_uvsphere(b.bm, u_segments=seg, v_segments=seg // 2, radius=1.0)
    m = Matrix.Translation(c) @ Matrix.Diagonal((r * sx, r * sy, r * sz, 1.0))
    bmesh.ops.transform(b.bm, matrix=m, verts=res["verts"])
    mi = b._mi(rgb)
    for f in {f for v in res["verts"] for f in v.link_faces}:
        f.material_index = mi
        f.smooth = True


def prism(b, pts2d, y0, y1, rgb):
    """Prisma convesso: poligono nel piano XZ estruso lungo Y (davanti = -Y)."""
    b.poly([(x, y0, z) for x, z in pts2d] + [(x, y1, z) for x, z in pts2d], rgb)


def coin(b, x, y, z, r=0.42, t=0.14, axis="z"):
    if axis == "z":
        cyl(b, x, y, z, z + t, r, r, GOLD_D, 24)
        cyl(b, x, y, z + t, z + t + 0.02, r * 0.78, r * 0.78, GOLD, 24)
        cyl(b, x, y, z + t - 0.001, z + t + 0.001, r * 0.98, r * 0.98, GOLD, 24)
    else:   # moneta in piedi, faccia verso -Y
        hcyl(b, "y", (x, y, z), t, r, GOLD_D, 24)
        hcyl(b, "y", (x, y - t / 2 - 0.01, z), 0.02, r * 0.78, GOLD, 24)
        b.box(x - 0.05, y - t / 2 - 0.04, z - 0.2, x + 0.05, y - t / 2 - 0.01, z + 0.2, GOLD_D)


# --- risorse ----------------------------------------------------------------------
def i_coins(b):
    for i in range(4):
        coin(b, -0.3, 0.1, -0.7 + i * 0.16, 0.42, 0.14)
    coin(b, 0.38, -0.05, -0.15, 0.5, 0.16, axis="y")


def i_materials(b):
    # assi di legno sopra, mattoni sotto (come la vecchia icona)
    for i in range(3):
        x0 = -0.85 + i * 0.58
        b.box(x0, -0.52, -0.45, x0 + 0.54, -0.05, -0.12, BRICK)
        b.box(x0 + 0.29, 0.02, -0.45, x0 + 0.29 + 0.54 if i < 2 else 0.85, 0.5, -0.12, BRICK)
    b.box(-0.85, -0.52, -0.77, 0.85, 0.5, -0.47, (0.70, 0.36, 0.26))
    for i in range(3):
        y0 = -0.5 + i * 0.34
        b.box(-0.95, y0, -0.1, 0.95, y0 + 0.3, 0.12, WOOD if i % 2 == 0 else WOOD_D)
    for i in range(2):
        y0 = -0.33 + i * 0.34
        b.box(-0.8, y0, 0.12, 0.8, y0 + 0.3, 0.34, WOOD_D if i % 2 == 0 else WOOD)
    b.box(-0.1, -0.53, 0.14, 0.1, -0.5, 0.3, DARK)


def i_energy(b):
    prism(b, [(-0.15, 0.95), (0.45, 0.95), (0.15, 0.1), (-0.45, 0.1)], -0.14, 0.14, YELLOW)
    prism(b, [(-0.05, 0.12), (0.55, 0.12), (-0.2, -0.95)], -0.14, 0.14, YELLOW)
    prism(b, [(-0.45, 0.1), (0.15, 0.1), (0.0, -0.1), (-0.5, -0.05)], -0.14, 0.14, YELLOW)


def _bust(b, x, y, z, s, shirt, hair):
    b.box(x - 0.42 * s, y - 0.28 * s, z, x + 0.42 * s, y + 0.28 * s, z + 0.5 * s, shirt)
    b.box(x - 0.3 * s, y - 0.3 * s, z + 0.5 * s, x + 0.3 * s, y + 0.3 * s, z + 1.08 * s, SKIN)
    b.box(x - 0.32 * s, y - 0.32 * s, z + 0.92 * s, x + 0.32 * s, y + 0.32 * s, z + 1.14 * s, hair)
    b.box(x - 0.32 * s, y + 0.15 * s, z + 0.6 * s, x + 0.32 * s, y + 0.32 * s, z + 1.0 * s, hair)
    for sx in (-1, 1):
        b.box(x + sx * 0.12 * s - 0.04 * s, y - 0.31 * s, z + 0.74 * s, x + sx * 0.12 * s + 0.04 * s, y - 0.29 * s,
              z + 0.84 * s, DARK)


def i_residents(b):
    _bust(b, 0.38, 0.35, -0.55, 1.05, BLUE_L, (0.86, 0.68, 0.32))
    _bust(b, -0.3, -0.2, -0.85, 1.2, BLUE, (0.30, 0.20, 0.12))


def i_happiness(b):
    hcyl(b, "y", (0, 0, 0), 0.34, 0.92, PINK, 32)
    hcyl(b, "y", (0, -0.19, 0), 0.04, 0.8, (0.98, 0.62, 0.66), 32)
    for sx in (-1, 1):
        b.box(sx * 0.3 - 0.08, -0.25, 0.12, sx * 0.3 + 0.08, -0.2, 0.38, DARK)
        hcyl(b, "y", (sx * 0.56, -0.215, -0.12), 0.02, 0.13, (0.99, 0.74, 0.76), 16)
    for i in range(15):
        a = math.radians(205 + i * 9.3)
        x, z = math.cos(a) * 0.45, math.sin(a) * 0.45 - 0.02
        b.box(x - 0.06, -0.25, z - 0.06, x + 0.06, -0.2, z + 0.06, DARK)


def i_specpoints(b):
    # esagono turchese con i 3 cerchi collegati (albero delle specializzazioni)
    hcyl(b, "y", (0, 0, 0), 0.36, 0.95, TEAL, 6)
    bmesh.ops.rotate(b.bm, verts=b.bm.verts, cent=(0, 0, 0), matrix=Matrix.Rotation(math.radians(30), 3, "Y"))
    for (x, z) in ((0, 0.4), (-0.38, -0.3), (0.38, -0.3)):
        hcyl(b, "y", (x, -0.2, z), 0.12, 0.2, WHITE, 16)
    for (x0, z0, x1, z1) in ((0, 0.4, 0, 0.0), (0, 0, -0.38, -0.3), (0, 0, 0.38, -0.3)):
        mx, mz = (x0 + x1) / 2, (z0 + z1) / 2
        ln = math.hypot(x1 - x0, z1 - z0)
        a = math.atan2(z1 - z0, x1 - x0)
        verts = []
        for dx, dz in ((-ln / 2, -0.05), (ln / 2, -0.05), (ln / 2, 0.05), (-ln / 2, 0.05)):
            rx = dx * math.cos(a) - dz * math.sin(a)
            rz = dx * math.sin(a) + dz * math.cos(a)
            verts.append((mx + rx, mz + rz))
        prism(b, verts, -0.2, -0.17, DARK)


def i_prestige(b):
    b.box(-0.88, -0.36, -0.72, 0.88, 0.36, -0.3, GOLD)
    # punte della corona
    prism(b, [(-0.85, -0.3), (-0.3, -0.3), (-0.85, 0.75)], -0.3, 0.3, PURPLE)
    prism(b, [(0.85, -0.3), (0.3, -0.3), (0.85, 0.75)], -0.3, 0.3, PURPLE)
    prism(b, [(-0.45, -0.3), (0.45, -0.3), (0.0, 0.85)], -0.3, 0.3, PURPLE)
    b.box(-0.86, -0.32, -0.3, 0.86, 0.32, 0.05, PURPLE)
    for x, z in ((-0.85, 0.78), (0.0, 0.9), (0.85, 0.78)):
        sphere(b, (x, 0, z), 0.12, GOLD)
    for x in (-0.45, 0.0, 0.45):
        b.box(x - 0.1, -0.37, -0.6, x + 0.1, -0.34, -0.4, (0.40, 0.84, 0.92) if x else RED)


def i_achievements(b):
    cyl(b, 0, 0, -0.95, -0.72, 0.55, 0.55, WOOD_D, 4)
    cyl(b, 0, 0, -0.72, -0.62, 0.42, 0.42, WOOD, 4)
    cyl(b, 0, 0, -0.62, -0.25, 0.1, 0.1, GOLD_D, 10)
    cyl(b, 0, 0, -0.3, 0.75, 0.18, 0.62, GOLD, 20)
    cyl(b, 0, 0, 0.75, 0.82, 0.66, 0.66, GOLD_D, 20)
    for sx in (-1, 1):
        hcyl(b, "y", (sx * 0.66, 0, 0.28), 0.1, 0.24, GOLD_D, 16)
    sphere(b, (0, -0.42, 0.32), 0.15, YELLOW, sy=0.3)


def i_objectives(b):
    b.box(-0.68, -0.08, -0.95, 0.68, 0.08, 0.8, WOOD)
    b.box(-0.58, -0.12, -0.85, 0.58, -0.08, 0.7, CREAM)
    b.box(-0.3, -0.16, 0.62, 0.3, 0.02, 0.9, BLUE)
    for i, z in enumerate((0.35, -0.05, -0.45)):
        b.box(-0.45, -0.14, z - 0.1, -0.25, -0.12, z + 0.1, WHITE)
        b.box(-0.15, -0.14, z - 0.04, 0.42, -0.12, z + 0.04, (0.70, 0.70, 0.74))
    # spunte verdi
    for z in (0.35, -0.05):
        prism(b, [(-0.48, z + 0.02), (-0.42, z + 0.08), (-0.36, z - 0.02), (-0.4, z - 0.08)], -0.2, -0.13, GREEN)
        prism(b, [(-0.4, z - 0.08), (-0.36, z - 0.02), (-0.18, z + 0.2), (-0.24, z + 0.24)], -0.2, -0.13, GREEN)


def i_bulldozer(b):
    b.box(-0.75, -0.42, -0.75, 0.55, 0.42, -0.45, DARK)        # cingoli
    for x in (-0.6, -0.2, 0.2, 0.45):
        hcyl(b, "y", (x, -0.43, -0.6), 0.02, 0.12, METAL, 10)
    b.box(-0.7, -0.38, -0.45, 0.45, 0.38, -0.05, YELLOW)       # corpo
    b.box(-0.7, -0.32, -0.05, -0.05, 0.32, 0.55, YELLOW)       # cabina
    b.box(-0.6, -0.33, 0.1, -0.15, -0.31, 0.45, (0.56, 0.80, 0.96))
    b.box(-0.75, -0.36, 0.55, 0.0, 0.36, 0.65, GOLD_D)
    b.box(-0.0, -0.06, -0.05, 0.12, 0.06, 0.35, DARK)          # scarico
    b.box(0.45, -0.3, -0.25, 0.65, 0.3, -0.15, DARK)           # braccio
    prism(b, [(0.62, -0.85), (0.85, -0.85), (0.92, -0.1), (0.62, -0.1)], -0.5, 0.5, METAL)   # lama


# --- regioni -----------------------------------------------------------------------
def _tile(b, top_rgb, side_rgb=(0.62, 0.44, 0.30)):
    b.box(-0.95, -0.95, -0.55, 0.95, 0.95, -0.25, side_rgb)
    b.box(-0.95, -0.95, -0.25, 0.95, 0.95, -0.12, top_rgb)


def i_plains(b):
    _tile(b, GRASS)
    for x in (-0.6, -0.3, 0.0, 0.3, 0.6):
        for y in (-0.55, 0.0, 0.55):
            b.box(x - 0.08, y - 0.08, -0.12, x + 0.08, y + 0.08, 0.15, (0.96, 0.80, 0.36))
    sphere(b, (0.55, 0.6, 0.75), 0.25, YELLOW)


def i_coast(b):
    b.box(-0.95, -0.95, -0.55, 0.95, 0.95, -0.3, (0.62, 0.44, 0.30))
    b.box(-0.95, -0.95, -0.3, 0.95, 0.05, -0.2, WATER)
    for x in (-0.6, 0.0, 0.6):
        b.box(x - 0.18, -0.55, -0.2, x + 0.18, -0.45, -0.17, WHITE)
    b.box(-0.95, 0.05, -0.3, 0.95, 0.95, -0.1, SAND)
    b.box(-0.95, 0.05, -0.3, 0.95, 0.15, -0.15, SAND)
    cyl(b, 0.45, 0.5, -0.1, 0.4, 0.04, 0.03, (0.50, 0.34, 0.22), 6)
    for a in range(5):
        an = a * math.tau / 5
        b.box(0.45 + math.cos(an) * 0.18 - 0.12, 0.5 + math.sin(an) * 0.18 - 0.05, 0.38,
              0.45 + math.cos(an) * 0.18 + 0.12, 0.5 + math.sin(an) * 0.18 + 0.05, 0.44, GREEN)
    sphere(b, (-0.55, 0.65, 0.75), 0.25, YELLOW)


def i_mountains(b):
    _tile(b, GRASS)
    cyl(b, -0.2, 0.15, -0.12, 1.3, 0.85, 0.0, ROCK, 5)
    cyl(b, -0.2, 0.15, 0.82, 1.32, 0.3, 0.0, SNOW, 5)
    cyl(b, 0.5, -0.3, -0.12, 0.5, 0.45, 0.0, (0.52, 0.54, 0.60), 5)
    cyl(b, 0.5, -0.3, 0.32, 0.52, 0.15, 0.0, SNOW, 5)


def i_hills(b):
    _tile(b, GRASS)
    sphere(b, (-0.35, 0.2, -0.12), 0.6, GREEN, sz=0.7)
    sphere(b, (0.4, -0.2, -0.12), 0.48, (0.48, 0.78, 0.42), sz=0.7)
    cyl(b, 0.45, 0.55, -0.12, 0.1, 0.03, 0.03, (0.50, 0.34, 0.22), 6)
    sphere(b, (0.45, 0.55, 0.2), 0.15, GREEN_D)


# --- specializzazioni ------------------------------------------------------------------
def i_green(b):
    # foglia: due metà a punta, con la nervatura
    prism(b, [(-0.8, -0.8), (-0.62, 0.05), (-0.15, 0.6), (0.8, 0.8), (0.6, -0.15), (0.05, -0.62)], -0.12, 0.12, GREEN)
    prism(b, [(-0.7, -0.66), (-0.66, -0.7), (0.7, 0.66), (0.66, 0.7)], -0.16, -0.12, GREEN_D)
    prism(b, [(-0.95, -0.95), (-0.85, -0.95), (-0.6, -0.65), (-0.7, -0.62)], -0.08, 0.08, GREEN_D)


def i_industrial(b):
    b.box(-0.9, -0.45, -0.8, 0.6, 0.45, -0.15, ORANGE)
    for i in range(3):
        x0 = -0.9 + i * 0.5
        prism(b, [(x0, -0.15), (x0 + 0.5, -0.15), (x0 + 0.5, 0.25)], -0.45, 0.45, (0.98, 0.66, 0.30))
    b.box(0.55, -0.25, -0.8, 0.85, 0.25, 0.85, (0.84, 0.44, 0.20))
    b.box(0.52, -0.27, 0.6, 0.88, 0.27, 0.7, WHITE)
    for x in (-0.65, -0.15, 0.3):
        b.box(x - 0.12, -0.47, -0.6, x + 0.12, -0.44, -0.38, (0.98, 0.86, 0.40))
    sphere(b, (0.7, 0, 1.0), 0.18, (0.86, 0.86, 0.88))


def i_tourist(b):
    b.box(-0.85, -0.35, -0.6, 0.85, 0.35, 0.45, (0.27, 0.70, 0.86))
    b.box(-0.35, -0.3, 0.45, 0.3, 0.3, 0.68, (0.27, 0.70, 0.86))
    b.box(0.5, -0.38, 0.25, 0.72, -0.34, 0.37, RED)
    hcyl(b, "y", (0, -0.42, -0.08), 0.18, 0.45, DARK, 24)
    hcyl(b, "y", (0, -0.52, -0.08), 0.06, 0.32, (0.40, 0.62, 0.90), 24)
    hcyl(b, "y", (0, -0.555, -0.08), 0.01, 0.14, (0.80, 0.90, 1.0), 16)
    b.box(-0.85, -0.37, 0.3, 0.85, 0.37, 0.36, DARK)


# --- minigiochi -----------------------------------------------------------------------
def _box(b, x, y, z, s, rgb=WOOD, tape=WOOD_D):
    b.box(x - s, y - s, z, x + s, y + s, z + 2 * s * 0.85, rgb)
    b.box(x - s - 0.005, y - 0.08 * s, z, x + s + 0.005, y + 0.08 * s, z + 2 * s * 0.85 + 0.005, tape)
    b.box(x - 0.08 * s, y - s - 0.005, z, x + 0.08 * s, y + s + 0.005, z + 2 * s * 0.85 + 0.005, tape)


def i_mg_catch(b):
    b.box(-0.9, -0.95, -0.95, 0.9, 0.95, -0.85, DARK)
    _box(b, 0, 0, -0.85, 0.55)
    _box(b, 0.1, 0.05, 0.1, 0.32, (0.96, 0.84, 0.62))
    for x in (-0.4, 0.4):
        b.box(x - 0.04, -0.04, 0.75, x + 0.04, 0.04, 0.98, DARK)


def i_mg_traffic(b):
    b.box(-0.08, -0.08, -1.0, 0.08, 0.08, -0.4, DARK)
    b.box(-0.38, -0.3, -0.45, 0.38, 0.3, 0.98, (0.28, 0.30, 0.36))
    for i, col in enumerate((RED, YELLOW, (0.30, 0.80, 0.42))):
        z = 0.65 - i * 0.43
        hcyl(b, "y", (0, -0.32, z), 0.06, 0.14, col, 16)
        b.box(-0.2, -0.42, z + 0.14, 0.2, -0.3, z + 0.18, (0.20, 0.22, 0.26))


def i_mg_pipes(b):
    hcyl(b, "x", (-0.3, 0, 0.3), 1.0, 0.24, BLUE_L, 16)
    hcyl(b, "x", (-0.75, 0, 0.3), 0.12, 0.3, BLUE, 16)
    sphere(b, (0.25, 0, 0.3), 0.27, BLUE_L)
    cyl(b, 0.25, 0, -0.75, 0.3, 0.24, 0.24, BLUE_L, 16)
    cyl(b, 0.25, 0, -0.85, -0.65, 0.3, 0.3, BLUE, 16)
    hcyl(b, "x", (0.0, 0, 0.3), 0.08, 0.3, BLUE, 16)
    sphere(b, (0.75, -0.2, 0.75), 0.13, (0.30, 0.64, 0.95), sz=1.3)
    cyl(b, 0.75, -0.2, 0.8, 0.98, 0.1, 0.0, (0.30, 0.64, 0.95), 12)


def i_mg_blackout(b):
    sphere(b, (0, 0, 0.3), 0.6, (1.0, 0.94, 0.56), seg=20)
    cyl(b, 0, 0, -0.55, -0.1, 0.3, 0.36, (1.0, 0.94, 0.56), 16)
    for i in range(3):
        cyl(b, 0, 0, -0.62 - i * 0.12, -0.52 - i * 0.12, 0.33, 0.33, METAL if i % 2 == 0 else (0.56, 0.58, 0.62), 16)
    cyl(b, 0, 0, -0.98, -0.86, 0.18, 0.24, DARK, 12)
    prism(b, [(-0.05, 0.55), (0.15, 0.55), (0.05, 0.3), (-0.15, 0.3)], -0.65, -0.55, ORANGE)
    prism(b, [(-0.0, 0.32), (0.18, 0.32), (-0.08, 0.0)], -0.65, -0.55, ORANGE)


def i_mg_match3(b):
    b.box(-0.95, -0.5, -0.95, 0.95, 0.5, -0.45, WOOD)
    for i in range(4):
        b.box(-0.95, -0.52, -0.9 + i * 0.12, 0.95, -0.5, -0.86 + i * 0.12, WOOD_D)
    for x, col in ((-0.55, RED), (0.0, (0.98, 0.62, 0.20)), (0.55, (0.60, 0.80, 0.30))):
        sphere(b, (x, -0.05, -0.15), 0.32, col)
        b.box(x - 0.03, -0.08, 0.15, x + 0.03, -0.02, 0.28, (0.40, 0.26, 0.16))
        b.box(x, -0.08, 0.2, x + 0.16, -0.02, 0.26, GREEN)


def i_mg_plan(b):
    col = (0.70, 0.56, 0.96)
    for (x, z) in ((-0.55, 0.55), (-0.55, 0.0), (-0.55, -0.55), (0.0, -0.55)):
        b.box(x - 0.26, -0.26, z - 0.26, x + 0.26, 0.26, z + 0.26, col)
        b.box(x - 0.18, -0.28, z - 0.18, x + 0.18, -0.26, z + 0.18, (0.80, 0.70, 0.98))
    b.box(0.5, -0.1, 0.05, 0.62, 0.1, 0.8, DARK)
    prism(b, [(0.3, 0.1), (0.82, 0.1), (0.56, -0.2)], -0.1, 0.1, DARK)


def i_mg_drone(b):
    b.box(-0.42, -0.42, -0.2, 0.42, 0.42, 0.16, (0.32, 0.36, 0.44))
    b.box(-0.3, -0.3, 0.16, 0.3, 0.3, 0.24, (0.42, 0.46, 0.54))
    sphere(b, (0, -0.43, -0.08), 0.18, (0.30, 0.56, 0.86))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p0 = Vector((sx * 0.3, sy * 0.3, 0))
            p1 = Vector((sx * 0.75, sy * 0.75, 0))
            m = (p0 + p1) / 2
            b.poly([(m.x - 0.05 + sx * dx, m.y - 0.05 + sy * dx, z)
                    for dx in (-0.25, 0.25) for z in (-0.04, 0.08)] +
                   [(m.x + 0.08 + sx * dx, m.y + 0.08 + sy * dx, z)
                    for dx in (-0.25, 0.25) for z in (-0.04, 0.08)], DARK)
            cyl(b, p1.x, p1.y, 0.0, 0.18, 0.06, 0.06, DARK, 8)
            cyl(b, p1.x, p1.y, 0.18, 0.22, 0.32, 0.32, (0.70, 0.80, 0.90), 16)
    for sx in (-1, 1):
        b.box(sx * 0.25 - 0.03, -0.2, -0.4, sx * 0.25 + 0.03, 0.2, -0.15, DARK)
        b.box(sx * 0.25 - 0.04, -0.3, -0.44, sx * 0.25 + 0.04, 0.3, -0.38, DARK)


def i_mg_bike(b):
    for x in (-0.55, 0.55):
        hcyl(b, "y", (x, 0, -0.45), 0.1, 0.42, DARK, 20)
        hcyl(b, "y", (x, 0, -0.45), 0.12, 0.3, (0.94, 0.94, 0.92), 20)
        hcyl(b, "y", (x, 0, -0.45), 0.14, 0.07, METAL, 10)
    col = RED

    def bar(x0, z0, x1, z1, w=0.05):
        a = math.atan2(z1 - z0, x1 - x0)
        dx, dz = -math.sin(a) * w, math.cos(a) * w
        prism(b, [(x0 - dx, z0 - dz), (x1 - dx, z1 - dz), (x1 + dx, z1 + dz), (x0 + dx, z0 + dz)], -0.05, 0.05, col)
    bar(-0.55, -0.45, -0.1, -0.45)
    bar(-0.1, -0.45, 0.35, 0.0)
    bar(-0.55, -0.45, -0.2, 0.05)
    bar(-0.2, 0.05, 0.35, 0.0)
    bar(-0.1, -0.45, -0.25, 0.15)
    bar(0.55, -0.45, 0.35, 0.25)
    b.box(-0.38, -0.08, 0.15, -0.1, 0.08, 0.22, DARK)            # sella
    b.box(0.25, -0.25, 0.25, 0.45, 0.25, 0.3, DARK)              # manubrio
    _box(b, -0.62, 0, -0.0, 0.2, ORANGE, (0.80, 0.40, 0.12))     # pacco dietro


ICONS = {
    "coins": (i_coins, "iso"), "materials": (i_materials, "iso"), "energy": (i_energy, "front"),
    "residents": (i_residents, "front"), "happiness": (i_happiness, "front"),
    "specpoints": (i_specpoints, "front"), "prestige": (i_prestige, "front"),
    "achievements": (i_achievements, "front"), "objectives": (i_objectives, "front"),
    "bulldozer": (i_bulldozer, "side"),
    "plains": (i_plains, "iso"), "coast": (i_coast, "iso"), "mountains": (i_mountains, "iso"),
    "hills": (i_hills, "iso"),
    "green": (i_green, "front"), "industrial": (i_industrial, "front"), "tourist": (i_tourist, "front"),
    "mg_catch": (i_mg_catch, "iso"), "mg_traffic": (i_mg_traffic, "front"), "mg_pipes": (i_mg_pipes, "front"),
    "mg_blackout": (i_mg_blackout, "front"), "mg_match3": (i_mg_match3, "front"),
    "mg_plan": (i_mg_plan, "front"), "mg_drone": (i_mg_drone, "iso"), "mg_bike": (i_mg_bike, "side"),
}

VIEWS = {   # (elevazione, azimut) in gradi; azimut 0 = da davanti (-Y)
    "iso": (35, 35), "front": (14, 22), "side": (16, 28),
}


def setup_scene(view):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = 256
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.80, 0.90, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sc.world = world
    sun = bpy.data.lights.new("sole", "SUN")
    sun.energy = 3.2
    sun.angle = math.radians(8)
    so = bpy.data.objects.new("sole", sun)
    # la luce arriva da davanti, da sinistra e dall'alto (come il sole della citta')
    so.rotation_euler = Vector((0.45, 0.75, -0.9)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    el, az = VIEWS[view]
    el, az = math.radians(el), math.radians(az)
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    co.location = d * 10
    co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return co


def frame_camera(co, ob):
    """Inquadra l'oggetto: scala ortografica sulla misura vista dalla telecamera."""
    bpy.context.view_layer.update()
    inv = co.matrix_world.inverted()
    pts = [inv @ (ob.matrix_world @ v.co) for v in ob.data.vertices]
    xs = [p.x for p in pts]
    ys = [p.y for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    co.location = co.matrix_world @ Vector((cx, cy, 0))
    co.data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) * 1.12


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0].rstrip("/\\")
    only = argv[1].split(",") if len(argv) > 1 else None
    os.makedirs(out, exist_ok=True)
    for name, (fn, view) in ICONS.items():
        if only and name not in only:
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        k._mats.clear()
        b = k.Builder()
        fn(b)
        ob = b.finish(name)
        co = setup_scene(view)
        frame_camera(co, ob)
        bpy.context.scene.render.filepath = "%s/%s.png" % (out, name)
        bpy.ops.render.render(write_still=True)
        print("fatta", name)


if __name__ == "__main__":
    main()
