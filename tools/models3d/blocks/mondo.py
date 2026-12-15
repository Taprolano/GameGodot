"""Pezzi del mondo nello stile a blocchi colorati (come casa.py e kit.py).

- abitanti: 12 persone a blocchi, testa grande e corpo piccolo. Braccia e gambe sono
  oggetti separati con il perno alla spalla e all'anca: la camminata la fa il codice
  (city_view.gd) ruotandoli, senza animazioni nel file.
- segnali: "!" degli edifici senza strada, cartellino della stima, cartello "Ingresso".
  Le scritte NON sono nei modelli: le mette il gioco (Label3D) cosi' si traducono.
- terreno: zolla sotto la citta' e terrapieno della strada che arriva da fuori.
- natura: alberi tondi, pini, betulle, cespugli, ciuffi d'erba, fiori e sassi.

Uso:  python -c "import sys,runpy; sys.argv=['x','--',OUT]; runpy.run_path('mondo.py', run_name='__main__')"
      (argomento facoltativo dopo OUT: parte del nome dei pezzi da fare, separati da virgola)
Esce: OUT/people/pNN.glb, OUT/signs/*.glb, OUT/ground/*.glb, OUT/nature/*.glb
Misure gia' quelle del gioco (1 = un lotto). Assi: Godot +Z = Blender -Y (davanti).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casa as k  # noqa: E402
import bpy  # noqa: E402
import bmesh  # noqa: E402
from edifici import cyl  # noqa: E402

DARK = (0.22, 0.23, 0.28)
WHITE = (0.97, 0.97, 0.95)
TRUNK = (0.50, 0.34, 0.22)
GRASS = (0.46, 0.70, 0.34)
GRASS_D = (0.36, 0.58, 0.28)
EARTH = (0.58, 0.40, 0.26)
EARTH_D = (0.46, 0.31, 0.21)
ROCK = (0.50, 0.50, 0.54)
ROCK_D = (0.40, 0.40, 0.45)
RED = (0.90, 0.20, 0.18)
RED_D = (0.66, 0.12, 0.12)
WOOD = (0.62, 0.42, 0.26)
SIGN_BLUE = (0.20, 0.44, 0.78)

# --- abitanti ---------------------------------------------------------------------
SKINS = [(0.98, 0.84, 0.70), (0.92, 0.74, 0.58), (0.78, 0.56, 0.40), (0.56, 0.38, 0.26)]
HAIRS = [(0.24, 0.16, 0.10), (0.12, 0.10, 0.10), (0.86, 0.68, 0.32), (0.62, 0.30, 0.14),
         (0.70, 0.70, 0.72)]
SHIRTS = [(0.90, 0.30, 0.26), (0.24, 0.50, 0.86), (0.98, 0.78, 0.22), (0.30, 0.70, 0.40),
          (0.62, 0.42, 0.84), (0.98, 0.56, 0.30), (0.22, 0.70, 0.72), (0.94, 0.52, 0.66)]
PANTS = [(0.24, 0.30, 0.48), (0.30, 0.30, 0.34), (0.50, 0.40, 0.30), (0.20, 0.38, 0.62)]
SHOES = [(0.20, 0.18, 0.18), (0.44, 0.28, 0.18), (0.92, 0.92, 0.92)]
HAIR_STYLES = ["corti", "lunghi", "coda", "cappellino", "cappello", "ricci"]

# quote (altezza totale ~0.18 di lotto: un'auto e' lunga 0.4)
LEG_TOP = 0.055
BODY_TOP = 0.105
SHOULDER = 0.098
HEAD = (0.105, 0.177)


def _pivot(ob, p):
    """Sposta l'origine dell'oggetto nel punto p (perno per ruotare braccia e gambe)."""
    for v in ob.data.vertices:
        v.co.x -= p[0]
        v.co.y -= p[1]
        v.co.z -= p[2]
    ob.location = p


def person(seed):
    r = random.Random(seed)
    skin = r.choice(SKINS)
    hair = r.choice(HAIRS)
    shirt = SHIRTS[seed % len(SHIRTS)]
    pants = r.choice(PANTS)
    shoes = r.choice(SHOES)
    style = HAIR_STYLES[seed % len(HAIR_STYLES)]
    skirt = seed % 4 == 1
    bag = seed % 3 == 0
    obs = []

    # corpo (busto + testa + capelli)
    b = k.Builder()
    b.box(-0.03, -0.02, LEG_TOP, 0.03, 0.02, BODY_TOP, shirt)
    if skirt:
        b.poly([(-0.03, -0.02, LEG_TOP + 0.02), (0.03, -0.02, LEG_TOP + 0.02),
                (-0.03, 0.02, LEG_TOP + 0.02), (0.03, 0.02, LEG_TOP + 0.02),
                (-0.038, -0.027, LEG_TOP - 0.008), (0.038, -0.027, LEG_TOP - 0.008),
                (-0.038, 0.027, LEG_TOP - 0.008), (0.038, 0.027, LEG_TOP - 0.008)], pants)
    else:
        b.box(-0.031, -0.021, LEG_TOP, 0.031, 0.021, LEG_TOP + 0.01, pants)   # cintura dei pantaloni
    b.box(-0.012, -0.021, BODY_TOP - 0.012, 0.012, -0.0205, BODY_TOP - 0.002, WHITE)   # colletto
    z0, z1 = HEAD
    b.box(-0.036, -0.032, z0, 0.036, 0.032, z1, skin)
    # viso: occhi e guance
    for s in (-1, 1):
        b.box(s * 0.014 - 0.005, -0.0335, 0.138, s * 0.014 + 0.005, -0.031, 0.149, DARK)
        b.box(s * 0.024 - 0.006, -0.0328, 0.127, s * 0.024 + 0.006, -0.031, 0.132, (0.96, 0.62, 0.58))
    b.box(-0.005, -0.0332, 0.121, 0.005, -0.031, 0.124, (0.66, 0.30, 0.26))   # bocca
    # capelli
    if style in ("corti", "lunghi", "coda"):
        b.box(-0.039, -0.034, z1 - 0.018, 0.039, 0.035, z1 + 0.008, hair)      # sopra
        b.box(-0.039, 0.022, z0 + 0.03, 0.039, 0.036, z1, hair)                # dietro
        for s in (-1, 1):
            b.box(s * 0.036, -0.02, z0 + 0.04, s * 0.04, 0.035, z1, hair)      # lati
        b.box(-0.036, -0.035, z1 - 0.026, 0.01, -0.031, z1 - 0.016, hair)      # ciuffo
    if style == "lunghi":
        b.box(-0.04, 0.012, BODY_TOP - 0.035, 0.04, 0.038, z0 + 0.04, hair)
        for s in (-1, 1):
            b.box(s * 0.036, -0.012, BODY_TOP - 0.02, s * 0.042, 0.035, z0 + 0.045, hair)
    if style == "coda":
        b.box(-0.012, 0.035, z1 - 0.04, 0.012, 0.05, z1 - 0.012, hair)
        b.box(-0.009, 0.042, z1 - 0.075, 0.009, 0.056, z1 - 0.04, hair)
    if style == "cappellino":
        col = r.choice(SHIRTS)
        b.box(-0.039, -0.034, z1 - 0.014, 0.039, 0.035, z1 + 0.012, col)
        b.box(-0.03, -0.058, z1 - 0.014, 0.03, -0.034, z1 - 0.008, col)       # visiera
        b.box(-0.038, 0.024, z0 + 0.03, 0.038, 0.035, z1 - 0.014, hair)
    if style == "cappello":
        col = r.choice([(0.86, 0.76, 0.52), (0.30, 0.30, 0.36), (0.66, 0.24, 0.22)])
        b.box(-0.054, -0.05, z1 - 0.006, 0.054, 0.05, z1 + 0.002, col)        # tesa
        b.box(-0.034, -0.03, z1 + 0.002, 0.034, 0.03, z1 + 0.028, col)
        b.box(-0.0345, -0.0305, z1 + 0.004, 0.0345, 0.0305, z1 + 0.01, DARK)  # nastro
    if style == "ricci":
        b.box(-0.039, -0.034, z1 - 0.016, 0.039, 0.036, z1 + 0.006, hair)
        b.box(-0.039, 0.022, z0 + 0.03, 0.039, 0.036, z1, hair)
        for s in (-1, 1):
            b.box(s * 0.036, -0.02, z0 + 0.035, s * 0.041, 0.035, z1, hair)
        for i in range(3):
            for j in range(3):
                x, y = -0.026 + i * 0.026, -0.024 + j * 0.026
                b.box(x - 0.011, y - 0.011, z1 + 0.004, x + 0.011, y + 0.011, z1 + 0.018, hair)
    if bag:   # zainetto
        col = r.choice(SHIRTS)
        b.box(-0.022, 0.02, LEG_TOP + 0.012, 0.022, 0.036, BODY_TOP - 0.006, col)
        b.box(-0.016, 0.036, LEG_TOP + 0.016, 0.016, 0.04, LEG_TOP + 0.032, k.BAND)
    obs.append(b.finish("corpo"))

    # gambe: perno all'anca
    for s, name in ((-1, "gamba_s"), (1, "gamba_d")):
        b = k.Builder()
        x0, x1 = s * 0.026, s * 0.004
        lo, hi = min(x0, x1), max(x0, x1)
        b.box(lo, -0.014, 0.012, hi, 0.014, LEG_TOP + 0.004, skin if skirt else pants)
        b.box(lo - 0.001, -0.022, 0.0, hi + 0.001, 0.016, 0.013, shoes)
        ob = b.finish(name)
        _pivot(ob, (s * 0.015, 0.0, LEG_TOP))
        obs.append(ob)
    # braccia: perno alla spalla
    for s, name in ((-1, "braccio_s"), (1, "braccio_d")):
        b = k.Builder()
        x0, x1 = s * 0.03, s * 0.046
        lo, hi = min(x0, x1), max(x0, x1)
        b.box(lo, -0.011, 0.078, hi, 0.011, BODY_TOP - 0.002, shirt)          # manica
        b.box(lo + 0.001, -0.01, 0.058, hi - 0.001, 0.01, 0.078, skin)         # braccio e mano
        ob = b.finish(name)
        _pivot(ob, (s * 0.038, 0.0, SHOULDER))
        obs.append(ob)
    return obs


# --- segnali ----------------------------------------------------------------------
def warning():
    """Punto esclamativo rosso, 3D (il gioco lo fa girare e saltellare)."""
    b = k.Builder()
    d = 0.06
    # asta: piu' larga in alto, con lo smusso scuro sotto
    b.poly([(-0.1, -d, 0.52), (0.1, -d, 0.52), (-0.1, d, 0.52), (0.1, d, 0.52),
            (-0.06, -d, 0.2), (0.06, -d, 0.2), (-0.06, d, 0.2), (0.06, d, 0.2)], RED)
    b.box(-0.102, -d - 0.002, 0.52, 0.102, d + 0.002, 0.545, (0.98, 0.42, 0.38))   # luce sopra
    b.box(-0.07, -d, 0.0, 0.07, d, 0.13, RED)
    b.box(-0.07, -d, -0.012, 0.07, d, 0.0, RED_D)
    b.box(-0.06, -d, 0.188, 0.06, d, 0.2, RED_D)
    return [b.finish("punto")]


def estimate():
    """Cartellino della stima sul lotto: palo + tabella. La tabella si allarga in x
    secondo il testo (il gioco scala 'tabella' e 'cornice') e il colore lo decide il gioco."""
    b = k.Builder()
    cyl(b, 0, 0, 0, 0.012, 0.03, 0.03, DARK, 8)
    b.box(-0.008, -0.008, 0.0, 0.008, 0.008, 0.26, DARK)
    pole = b.finish("palo")
    b = k.Builder()
    b.box(-0.5, -0.022, 0.24, 0.5, 0.022, 0.42, WHITE)
    frame = b.finish("cornice")
    b = k.Builder()
    b.box(-0.47, -0.026, 0.255, 0.47, 0.026, 0.405, (0.30, 0.72, 0.36))
    board = b.finish("tabella")
    return [pole, frame, board]


def entrance():
    """Cartello di benvenuto all'ingresso: due pali di legno, tabella blu con cornice,
    tettuccio e fioriera. La scritta "Ingresso" la mette il gioco sulle due facce."""
    b = k.Builder()
    for s in (-1, 1):
        b.box(s * 0.36 - 0.025, -0.025, 0, s * 0.36 + 0.025, 0.025, 0.62, WOOD)
        b.box(s * 0.36 - 0.035, -0.035, 0, s * 0.36 + 0.035, 0.035, 0.04, k.PLINTH)
    b.box(-0.46, -0.03, 0.3, 0.46, 0.03, 0.6, WHITE)                 # cornice
    b.box(-0.43, -0.035, 0.32, 0.43, 0.035, 0.58, SIGN_BLUE)          # tabella
    b.poly([(-0.5, -0.07, 0.62), (0.5, -0.07, 0.62), (-0.5, 0.07, 0.62), (0.5, 0.07, 0.62),
            (-0.5, 0, 0.68), (0.5, 0, 0.68)], (0.82, 0.30, 0.22))       # tettuccio
    b.box(-0.3, -0.07, 0.0, 0.3, 0.07, 0.08, WOOD)                    # fioriera
    for i, col in enumerate([(0.95, 0.35, 0.40), (0.98, 0.82, 0.25), (0.62, 0.45, 0.90),
                             (0.95, 0.35, 0.40), (0.98, 0.95, 0.95)]):
        x = -0.24 + i * 0.12
        b.blob(x, 0, 0.1, 0.05, k.BUSHES[i % 3], 0.8)
        b.box(x - 0.016, -0.045, 0.12, x + 0.016, -0.02, 0.15, col)
    return [b.finish("cartello")]


# --- terreno ------------------------------------------------------------------------
def _layers(b, x0, y0, x1, y1, top, r, sides=("n", "s", "e", "w")):
    """Strati della zolla: erba, terra, roccia, con sassi che sporgono dai lati."""
    b.box(x0, y0, top - 0.06, x1, y1, top, GRASS)
    b.box(x0 + 0.01, y0 + 0.01, top - 0.3, x1 - 0.01, y1 - 0.01, top - 0.06, EARTH)
    b.box(x0 + 0.05, y0 + 0.05, top - 0.46, x1 - 0.05, y1 - 0.05, top - 0.3, ROCK)
    # bordo d'erba che sporge un poco, come una zolla
    b.box(x0 - 0.015, y0 - 0.015, top - 0.035, x1 + 0.015, y1 + 0.015, top - 0.005, GRASS_D)
    for side in sides:
        length = (x1 - x0) if side in ("n", "s") else (y1 - y0)
        n = max(1, int(length * 2.2))
        for _ in range(n):
            t = r.uniform(0.05, 0.95)
            z = r.uniform(top - 0.42, top - 0.1)
            w = r.uniform(0.06, 0.16)
            h = r.uniform(0.04, 0.08)
            col = EARTH_D if z > top - 0.3 else ROCK_D
            inset = 0.01 if z > top - 0.3 else 0.05
            if side == "s":
                x = x0 + t * (x1 - x0)
                b.box(x - w / 2, y0 + inset - 0.02, z, x + w / 2, y0 + inset + 0.02, z + h, col)
            elif side == "n":
                x = x0 + t * (x1 - x0)
                b.box(x - w / 2, y1 - inset - 0.02, z, x + w / 2, y1 - inset + 0.02, z + h, col)
            elif side == "w":
                y = y0 + t * (y1 - y0)
                b.box(x0 + inset - 0.02, y - w / 2, z, x0 + inset + 0.02, y + w / 2, z + h, col)
            else:
                y = y0 + t * (y1 - y0)
                b.box(x1 - inset - 0.02, y - w / 2, z, x1 - inset + 0.02, y + w / 2, z + h, col)


GRID = 20   # balance.gd GRID_SIZE


def base():
    """Zolla sotto la citta': (GRID+1) x (GRID+1) lotti, il prato dei lotti sta sopra a quota 0."""
    b = k.Builder()
    h = (GRID + 1) / 2
    _layers(b, -h, -h, h, h, -0.1, random.Random(5))
    return [b.finish("zolla")]


def embankment():
    """Un lotto di terrapieno per la strada che arriva da fuori (la strada sta sopra, a quota 0).
    Lati aperti verso E e W: si mettono in fila."""
    b = k.Builder()
    r = random.Random(9)
    _layers(b, -0.5, -0.72, 0.5, 0.72, 0.0, r, sides=("n", "s"))
    # ciuffi sulle banchine
    for y in (-0.62, 0.62):
        for x in (-0.3, 0.15):
            _tuft(b, x + r.uniform(-0.08, 0.08), y, 0.0, r, 0.6)
    return [b.finish("terrapieno")]


def embankment_end():
    """Testata del terrapieno (lato W chiuso), da mettere in fondo alla fila."""
    b = k.Builder()
    r = random.Random(11)
    _layers(b, -0.5, -0.72, 0.5, 0.72, 0.0, r, sides=("n", "s", "w"))
    for y in (-0.62, 0.62):
        _tuft(b, -0.2, y, 0.0, r, 0.6)
    return [b.finish("terrapieno")]


# --- natura -------------------------------------------------------------------------
LEAVES = [(0.36, 0.62, 0.30), (0.28, 0.52, 0.26), (0.44, 0.68, 0.32), (0.52, 0.72, 0.34)]
PINE = [(0.20, 0.44, 0.30), (0.16, 0.38, 0.26), (0.24, 0.50, 0.32)]


def _tuft(b, x, y, z, r, s=1.0):
    for i in range(3):
        a = r.uniform(0, math.tau)
        dx, dy = math.cos(a) * 0.012 * s, math.sin(a) * 0.012 * s
        hh = r.uniform(0.03, 0.05) * s
        w = 0.006 * s
        b.box(x + dx - w, y + dy - w, z, x + dx + w, y + dy + w, z + hh, r.choice((GRASS, GRASS_D, LEAVES[2])))


def tree_round(seed):
    r = random.Random(seed)
    b = k.Builder()
    h = r.uniform(0.26, 0.34)
    cyl(b, 0, 0, 0, h, 0.03, 0.024, TRUNK, 6)
    b.box(-0.008, -0.05, h * 0.55, 0.008, 0.0, h * 0.6, TRUNK)          # ramo
    c = LEAVES[seed % len(LEAVES)]
    b.blob(0, 0, h + 0.1, 0.15, c, 0.95)
    b.blob(r.uniform(-0.06, 0.06), r.uniform(-0.06, 0.06), h + 0.22, 0.1, k.BUSHES[seed % 3], 1.0)
    b.blob(r.choice((-0.1, 0.1)), r.uniform(-0.05, 0.05), h + 0.04, 0.08, c, 0.9)
    if seed % 3 == 0:   # frutti
        for _ in range(5):
            a = r.uniform(0, math.tau)
            b.box(math.cos(a) * 0.13 - 0.012, math.sin(a) * 0.13 - 0.012, h + 0.06,
                  math.cos(a) * 0.13 + 0.012, math.sin(a) * 0.13 + 0.012, h + 0.084, (0.92, 0.26, 0.22))
    return [b.finish("albero")]


def tree_pine(seed):
    r = random.Random(seed)
    b = k.Builder()
    cyl(b, 0, 0, 0, 0.12, 0.03, 0.026, TRUNK, 6)
    tiers = 3 if seed % 2 else 4
    z = 0.08
    rad = 0.16
    for i in range(tiers):
        cyl(b, 0, 0, z, z + 0.2, rad, 0.0, PINE[(seed + i) % 3], 7)
        z += 0.12
        rad *= 0.78
    return [b.finish("pino")]


def tree_birch(seed):
    r = random.Random(seed)
    b = k.Builder()
    h = 0.4
    cyl(b, 0, 0, 0, h, 0.022, 0.018, (0.94, 0.94, 0.90), 6)
    for i in range(4):
        z = 0.06 + i * 0.08 + r.uniform(0, 0.03)
        b.box(-0.023, -0.023, z, 0.0, 0.023, z + 0.012, DARK)
    b.blob(0, 0, h + 0.04, 0.1, (0.62, 0.78, 0.36), 1.5)
    b.blob(0.03, -0.02, h + 0.17, 0.07, (0.70, 0.82, 0.40), 1.4)
    return [b.finish("betulla")]


def bush(seed):
    r = random.Random(seed)
    b = k.Builder()
    for i in range(3):
        b.blob(r.uniform(-0.08, 0.08), r.uniform(-0.05, 0.05), 0.06, r.uniform(0.07, 0.1), k.BUSHES[(seed + i) % 3], 0.75)
    if seed % 2:
        for _ in range(4):
            x, y = r.uniform(-0.1, 0.1), r.uniform(-0.06, 0.06)
            b.box(x - 0.012, y - 0.012, 0.1, x + 0.012, y + 0.012, 0.125, (0.98, 0.82, 0.86))
    return [b.finish("cespuglio")]


FLOWERS = [(0.95, 0.35, 0.40), (0.98, 0.82, 0.25), (0.62, 0.45, 0.90), (0.98, 0.98, 0.98), (0.98, 0.56, 0.30)]


def flowers(seed):
    r = random.Random(seed)
    b = k.Builder()
    for _ in range(7):
        x, y = r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12)
        hh = r.uniform(0.04, 0.07)
        b.box(x - 0.004, y - 0.004, 0, x + 0.004, y + 0.004, hh, GRASS_D)
        c = r.choice(FLOWERS)
        b.box(x - 0.014, y - 0.014, hh, x + 0.014, y + 0.014, hh + 0.016, c)
        b.box(x - 0.005, y - 0.005, hh + 0.016, x + 0.005, y + 0.005, hh + 0.02, (0.98, 0.86, 0.30))
    for _ in range(3):
        _tuft(b, r.uniform(-0.12, 0.12), r.uniform(-0.12, 0.12), 0, r)
    return [b.finish("fiori")]


def tufts(seed):
    r = random.Random(seed)
    b = k.Builder()
    for _ in range(6):
        _tuft(b, r.uniform(-0.14, 0.14), r.uniform(-0.14, 0.14), 0, r)
    return [b.finish("ciuffi")]


def rocks(seed):
    r = random.Random(seed)
    b = k.Builder()
    b.blob(0, 0, 0.02, 0.06, ROCK, 0.6)
    b.blob(0.07, 0.03, 0.012, 0.035, ROCK_D, 0.6)
    _tuft(b, -0.06, 0.04, 0, r)
    return [b.finish("sassi")]


PIECES = {}
for _i in range(1, 13):
    PIECES["people/p%02d" % _i] = (lambda s: lambda: person(s))(_i)
PIECES.update({
    "signs/warning": warning, "signs/estimate": estimate, "signs/entrance": entrance,
    "ground/base": base, "ground/embankment": embankment, "ground/embankment_end": embankment_end,
})
for _i in range(1, 4):
    PIECES["nature/tree_round_%d" % _i] = (lambda s: lambda: tree_round(s))(_i)
    PIECES["nature/pine_%d" % _i] = (lambda s: lambda: tree_pine(s))(_i)
    PIECES["nature/bush_%d" % _i] = (lambda s: lambda: bush(s))(_i)
for _i in range(1, 3):
    PIECES["nature/birch_%d" % _i] = (lambda s: lambda: tree_birch(s))(_i)
    PIECES["nature/flowers_%d" % _i] = (lambda s: lambda: flowers(s))(_i)
    PIECES["nature/tufts_%d" % _i] = (lambda s: lambda: tufts(s))(_i)
PIECES["nature/rocks_1"] = lambda: rocks(1)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0].rstrip("/\\")
    only = argv[1].split(",") if len(argv) > 1 else None
    for name, fn in PIECES.items():
        if only and not any(o in name for o in only):
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        k._mats.clear()
        obs = fn()
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        path = "%s/%s.glb" % (out, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
        tris = sum(len(p.vertices) - 2 for ob in obs for p in ob.data.polygons)
        print("fatto", path, "triangoli", tris)


if __name__ == "__main__":
    main()
