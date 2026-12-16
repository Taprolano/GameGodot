"""Sprite dei minigiochi: modellini 3D a blocchi (stile degli edifici) fotografati con
Blender (Cycles) su fondo trasparente, con il contorno scuro aggiunto da
tools/ui/contorno_icone.py (funzione outline).

Pezzi e viste presi dalle liste del thread dei minigiochi:
- blackout (vista dall'alto): centrale con 2 torri di raffreddamento (normale e guasta),
  case con tetto a due falde in 4 colori (accese e spente), palo, cavo staccato con
  scintilla, trasformatore bruciato che fuma, 3 interruttori numerati con 4 stati.
- catch / Pacchi (vista di lato): furgoncino col cassone aperto e la cabina a destra,
  pacco, pacco fragile, sacco della spazzatura, pezzo di strada ripetibile.

Uso:  python -c "import sys,runpy; sys.argv=['x','--',OUT]; runpy.run_path('sprite_minigiochi.py', run_name='__main__')"
      (argomento facoltativo dopo OUT: nomi da fare, separati da virgola, es. "blackout/")
Esce: OUT/<gioco>/<pezzo>.png gia' con il contorno, alla misura doppia di quella del gioco.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "ui"))
import casa as k  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402
from edifici import cyl  # noqa: E402
from kit import hcyl  # noqa: E402
from icone import sphere, prism, INK  # noqa: E402,F401

WHITE = (0.98, 0.98, 0.96)
DARK = (0.24, 0.26, 0.32)
CONCRETE = (0.84, 0.82, 0.76)
GREY = (0.60, 0.65, 0.69)
TOWER = (0.90, 0.91, 0.93)
TOWER_IN = (0.66, 0.70, 0.76)
STEAM = (0.96, 0.97, 0.99)
YELLOW = (1.0, 0.86, 0.30)
RED = (0.92, 0.28, 0.26)
GREEN = (0.30, 0.78, 0.42)
ORANGE = (0.98, 0.56, 0.20)
SOOT = (0.18, 0.18, 0.20)
SMOKE = (0.42, 0.42, 0.46)
WOOD = (0.86, 0.62, 0.38)
WOOD_D = (0.66, 0.44, 0.26)
GLASS = (0.56, 0.78, 0.96)
ASPHALT = (0.38, 0.40, 0.47)
SIDEWALK = (0.88, 0.86, 0.80)
# i 4 colori dei tetti del Blackout (ROOFS in mg_blackout.gd)
ROOFS = {"rosso": (0.91, 0.45, 0.35), "azzurro": (0.37, 0.66, 0.83), "giallo": (0.95, 0.70, 0.20),
         "verde": (0.48, 0.78, 0.49)}
WALL = (0.96, 0.90, 0.78)
GRASS_T = (0.66, 0.84, 0.56)


# --- Blackout ---------------------------------------------------------------------------
def plant(b, broken=False):
    b.box(-1.6, -1.1, 0, 1.6, 1.1, 0.06, CONCRETE)                 # piazzale
    b.box(-1.4, 0.0, 0.06, 1.4, 0.9, 0.7, GREY)                     # sala macchine
    b.box(-1.45, -0.05, 0.7, 1.45, 0.95, 0.78, (0.48, 0.52, 0.58))
    for x in (-1.0, -0.3, 0.4, 1.1):
        b.box(x - 0.18, -0.02, 0.2, x + 0.18, 0.02, 0.5, (0.56, 0.78, 0.96))
    for x in (-0.75, 0.75):                                         # torri di raffreddamento
        cyl(b, x, -0.45, 0.06, 0.9, 0.62, 0.42, TOWER, 20)
        cyl(b, x, -0.45, 0.9, 1.25, 0.42, 0.5, TOWER, 20)
        cyl(b, x, -0.45, 1.2, 1.26, 0.4, 0.48, TOWER_IN, 20)
        cyl(b, x, -0.45, 0.55, 0.62, 0.53, 0.5, (0.86, 0.36, 0.30), 20)
        if broken:
            for i in range(3):
                sphere(b, (x + 0.1 * i, -0.45 + 0.05 * i, 1.4 + i * 0.22), 0.28 - i * 0.05, SMOKE)
        else:
            for i in range(2):
                sphere(b, (x, -0.45, 1.38 + i * 0.25), 0.3 - i * 0.07, STEAM)
    if broken:
        for x in (-1.2, 1.2):
            cyl(b, x, 0.95, 0.78, 0.9, 0.1, 0.08, RED, 12)
        prism(b, [(-0.2, 0.0), (0.2, 0.0), (0.0, 0.35)], 1.0, 1.05, YELLOW)


def house(b, roof, lit):
    w, d = 1.0, 0.75
    b.box(-w, -d, 0, w, d, 0.7, WALL if lit else (0.72, 0.70, 0.66))
    r = roof if lit else tuple(c * 0.6 + 0.12 for c in roof)
    # tetto a due falde: colmo lungo x
    b.poly([(-w - 0.12, -d - 0.12, 0.7), (w + 0.12, -d - 0.12, 0.7), (-w - 0.12, 0, 1.25), (w + 0.12, 0, 1.25)], r)
    b.poly([(-w - 0.12, d + 0.12, 0.7), (w + 0.12, d + 0.12, 0.7), (-w - 0.12, 0, 1.25), (w + 0.12, 0, 1.25)],
           tuple(c * 0.82 for c in r))
    b.box(-w - 0.13, -0.04, 1.22, w + 0.13, 0.04, 1.3, tuple(c * 0.7 for c in r))
    b.box(0.45, 0.2, 0.9, 0.65, 0.4, 1.45, (0.62, 0.40, 0.32))     # comignolo
    win = YELLOW if lit else (0.30, 0.34, 0.42)
    for x in (-0.6, 0.6):
        b.box(x - 0.18, -d - 0.02, 0.3, x + 0.18, -d, 0.55, win)
    b.box(-0.15, -d - 0.02, 0, 0.15, -d, 0.5, (0.55, 0.30, 0.16))


def pole(b):
    cyl(b, 0, 0, 0, 1.6, 0.09, 0.07, (0.50, 0.34, 0.22), 8)
    b.box(-0.7, -0.06, 1.35, 0.7, 0.06, 1.45, (0.50, 0.34, 0.22))
    for x in (-0.55, 0.0, 0.55):
        cyl(b, x, 0, 1.45, 1.58, 0.05, 0.04, WHITE, 8)


def broken_cable(b):
    # due capi di cavo staccati e una scintilla in mezzo
    hcyl(b, "x", (-0.75, 0, 0.1), 0.9, 0.06, DARK, 8)
    hcyl(b, "x", (0.75, 0, 0.1), 0.9, 0.06, DARK, 8)
    for x in (-0.3, 0.3):
        hcyl(b, "x", (x, 0, 0.1), 0.06, 0.05, (0.86, 0.56, 0.30), 8)  # rame
    for a in range(6):
        an = a * math.tau / 6
        prism(b, [(0, 0.1), (math.cos(an) * 0.42, 0.1 + math.sin(an) * 0.42), (math.cos(an + 0.3) * 0.12, 0.1 + math.sin(an + 0.3) * 0.12)],
              -0.04, 0.04, YELLOW)
    sphere(b, (0, 0, 0.1), 0.14, (1.0, 0.98, 0.80))


def transformer(b):
    b.box(-0.6, -0.45, 0, 0.6, 0.45, 0.9, (0.36, 0.38, 0.40))
    for x in (-0.45, -0.15, 0.15, 0.45):
        b.box(x - 0.06, -0.5, 0.1, x + 0.06, -0.45, 0.8, (0.30, 0.32, 0.34))   # alette
    for x in (-0.35, 0.0, 0.35):
        cyl(b, x, 0, 0.9, 1.15, 0.08, 0.06, (0.52, 0.34, 0.26), 10)
    b.box(-0.45, -0.46, 0.45, 0.1, -0.44, 0.85, SOOT)                         # bruciatura
    prism(b, [(-0.15, 0.62), (0.15, 0.62), (0.0, 0.75)], -0.47, -0.46, YELLOW)
    for i, (x, r) in enumerate(((-0.2, 0.3), (0.15, 0.34), (-0.05, 0.26), (0.25, 0.2))):
        sphere(b, (x, 0, 1.3 + i * 0.3), r, SMOKE if i < 2 else (0.58, 0.58, 0.62))
    for x in (-0.3, 0.3):
        sphere(b, (x, -0.3, 1.0), 0.1, ORANGE)


SWITCH_STATE = {   # lucina, leva su?, colore del fondo
    "spento": ((0.50, 0.52, 0.56), False, (0.70, 0.72, 0.76)),
    "prossimo": (YELLOW, False, (0.98, 0.92, 0.70)),
    "premuto": (GREEN, True, (0.78, 0.92, 0.80)),
    "sbagliato": (RED, False, (0.98, 0.78, 0.76)),
}


def switch(b, n, state):
    light, up, plate = SWITCH_STATE[state]
    b.box(-0.6, -0.6, 0, 0.6, 0.6, 0.2, plate)
    b.box(-0.52, -0.42, 0.2, 0.52, 0.42, 0.32, DARK)
    # numero grande sulla scatola, a sinistra (segmenti a blocchi, come un display)
    digit(b, n, -0.42, -0.3, 0.32, 0.6, WHITE)
    lx = 0.22
    b.box(lx - 0.08, -0.08, 0.32, lx + 0.08, 0.08, 0.38, (0.5, 0.5, 0.55))
    # leva: inclinata in avanti (giu') o indietro (su)
    tip = (lx, 0.3 if up else -0.3, 0.72)
    b.poly([(lx - 0.05, -0.05, 0.35), (lx + 0.05, -0.05, 0.35), (lx - 0.05, 0.05, 0.35), (lx + 0.05, 0.05, 0.35),
            (tip[0] - 0.05, tip[1] - 0.05, tip[2]), (tip[0] + 0.05, tip[1] - 0.05, tip[2]),
            (tip[0] - 0.05, tip[1] + 0.05, tip[2]), (tip[0] + 0.05, tip[1] + 0.05, tip[2])], (0.6, 0.62, 0.66))
    sphere(b, tip, 0.12, RED if state != "premuto" else GREEN)
    sphere(b, (0.44, 0.5, 0.24), 0.1, light)


SEG = {1: "bc", 2: "abged", 3: "abgcd"}


def digit(b, n, x, y, z, h, rgb):
    """Cifra a 7 segmenti fatta di blocchi, sdraiata sulla piastra (vista dall'alto)."""
    w, t = h * 0.55, h * 0.17
    segs = {"a": (x, y + h, x + w, y + h - t), "g": (x, y + h / 2 + t / 2, x + w, y + h / 2 - t / 2),
            "d": (x, y + t, x + w, y), "b": (x + w - t, y + h, x + w, y + h / 2),
            "c": (x + w - t, y + h / 2, x + w, y), "e": (x, y + h / 2, x + t, y), "f": (x, y + h, x + t, y + h / 2)}
    for i, s in enumerate(SEG[n]):
        x0, y0, x1, y1 = segs[s]
        # altezze un po' diverse: i segmenti si sovrappongono agli angoli
        b.box(min(x0, x1), min(y0, y1), z, max(x0, x1), max(y0, y1), z + 0.02 + i * 0.004, rgb)


# --- Pacchi --------------------------------------------------------------------------
def van(b):
    L = 2.0
    b.box(-L, -0.5, 0.25, 0.9, 0.5, 0.42, (0.30, 0.32, 0.38))      # telaio
    # cassone aperto in alto (sponde)
    b.box(-L, -0.5, 0.42, 0.75, 0.5, 0.5, (0.94, 0.56, 0.22))
    for y in (-0.5, 0.45):
        b.box(-L, y, 0.5, 0.75, y + 0.05, 1.05, (0.98, 0.66, 0.30))
    b.box(-L, -0.5, 0.5, -L + 0.05, 0.5, 1.05, (0.98, 0.66, 0.30))
    b.box(0.7, -0.5, 0.5, 0.75, 0.5, 1.05, (0.98, 0.66, 0.30))
    b.box(-L + 0.1, -0.51, 0.62, 0.65, -0.5, 0.68, WHITE)          # fascia
    # cabina a destra (+x)
    b.box(0.8, -0.5, 0.42, 2.0, 0.5, 1.4, (0.30, 0.56, 0.86))
    b.poly([(1.4, -0.48, 1.4), (1.95, -0.48, 1.4), (1.4, -0.48, 0.95), (2.0, -0.48, 0.95),
            (1.4, -0.51, 1.4), (1.95, -0.51, 1.4), (1.4, -0.51, 0.95), (2.0, -0.51, 0.95)], GLASS)
    b.box(0.95, -0.51, 0.95, 1.3, -0.5, 1.3, GLASS)
    b.box(1.95, -0.45, 0.45, 2.05, 0.45, 0.6, (0.78, 0.80, 0.84))  # paraurti
    b.box(1.98, -0.4, 0.68, 2.02, -0.2, 0.8, YELLOW)                # faro
    b.box(-L - 0.02, -0.4, 0.45, -L, -0.25, 0.6, RED)
    for x in (-1.35, 1.35):
        hcyl(b, "y", (x, 0, 0.25), 1.0, 0.25, (0.16, 0.16, 0.18), 16)
        hcyl(b, "y", (x, -0.02, 0.25), 1.02, 0.12, (0.78, 0.80, 0.84), 12)


def package(b, fragile=False):
    b.box(-0.9, -0.6, 0, 0.9, 0.6, 1.3, WOOD)
    b.box(-0.12, -0.62, 0, 0.12, 0.62, 1.32, WOOD_D)                # nastro
    b.box(-0.92, -0.62, 0.95, 0.92, -0.6, 1.02, WOOD_D)
    if fragile:
        b.box(-0.92, -0.63, 0.35, 0.92, -0.6, 0.6, RED)             # fascia rossa
        # bicchiere stilizzato
        b.poly([(0.3, -0.65, 1.05), (0.75, -0.65, 1.05), (0.42, -0.65, 0.75), (0.63, -0.65, 0.75),
                (0.3, -0.64, 1.05), (0.75, -0.64, 1.05), (0.42, -0.64, 0.75), (0.63, -0.64, 0.75)], RED)
        b.box(0.505, -0.65, 0.68, 0.545, -0.64, 0.78, RED)
        b.box(0.4, -0.65, 0.64, 0.65, -0.64, 0.68, RED)


def garbage(b):
    sphere(b, (0, 0, 0.55), 0.72, (0.22, 0.24, 0.30), sz=0.78, seg=12)
    cyl(b, 0, 0, 1.05, 1.25, 0.2, 0.12, (0.22, 0.24, 0.30), 10)
    for s in (-1, 1):
        prism(b, [(s * 0.05, 1.22), (s * 0.35, 1.4), (s * 0.3, 1.15)], -0.06, 0.06, (0.30, 0.32, 0.38))
    b.box(-0.2, -0.72, 0.5, 0.2, -0.65, 0.56, (0.40, 0.42, 0.48))


def road_side(b):
    """Pezzo di strada visto di lato, ripetibile in orizzontale (largo 2, alto 0.5)."""
    b.box(-1, -1, 0, 1, 1, 0.08, (0.50, 0.46, 0.42))
    b.box(-1, -1, 0.08, 1, 1, 0.42, ASPHALT)
    b.box(-1, -1.02, 0.36, 1, -1.0, 0.42, SIDEWALK)                 # bordo del marciapiede
    b.box(-0.8, -1.02, 0.22, -0.3, -1.0, 0.27, WHITE)               # mezzeria
    b.box(0.2, -1.02, 0.22, 0.7, -1.0, 0.27, WHITE)


# --- Traffico (vista dall'alto, muso verso +X = destra dell'immagine) ------------------------
CAR_COLORS = {"rossa": (0.90, 0.30, 0.28), "blu": (0.28, 0.52, 0.88), "gialla": (0.98, 0.80, 0.24),
              "verde": (0.36, 0.74, 0.42), "viola": (0.66, 0.50, 0.90)}


def car_top(b, col, roof=None, ambulance=False, wrecked=False):
    L, W = 1.0, 0.52
    for x in (-0.6, 0.6):
        for y in (-W - 0.02, W - 0.06):
            b.box(x - 0.2, y, 0.0, x + 0.2, y + 0.08, 0.28, (0.16, 0.16, 0.18))
    b.box(-L, -W, 0.12, L, W, 0.5, col)
    b.box(-L - 0.03, -W + 0.08, 0.12, -L, W - 0.08, 0.3, (0.78, 0.80, 0.84))      # paraurti
    b.box(L, -W + 0.08, 0.12, L + 0.03, W - 0.08, 0.3, (0.78, 0.80, 0.84))
    r = roof or tuple(c * 0.85 for c in col)
    b.box(-0.55, -W + 0.06, 0.5, 0.35, W - 0.06, 0.82, r)                        # abitacolo
    b.poly([(0.35, -W + 0.08, 0.82), (0.35, W - 0.08, 0.82), (0.62, -W + 0.08, 0.5), (0.62, W - 0.08, 0.5),
            (0.35, -W + 0.08, 0.5), (0.35, W - 0.08, 0.5)], GLASS)                # parabrezza davanti
    b.box(-0.68, -W + 0.1, 0.5, -0.55, W - 0.1, 0.75, (0.40, 0.56, 0.72))        # lunotto
    for y in (-W + 0.1, W - 0.25):
        b.box(L - 0.02, y, 0.3, L + 0.04, y + 0.15, 0.42, YELLOW)                 # fari
    if ambulance:
        b.box(-L + 0.05, -W - 0.005, 0.25, L - 0.05, W + 0.005, 0.33, RED)        # fascia rossa
        b.box(-0.1, -0.1, 0.82, 0.1, 0.1, 0.86, RED)                              # croce
        b.box(-0.25, -0.035, 0.82, 0.25, 0.035, 0.86, RED)
        b.box(-0.035, -0.25, 0.82, 0.035, 0.25, 0.86, RED)
        b.box(0.12, -0.32, 0.82, 0.3, -0.06, 0.94, (0.20, 0.50, 0.95))            # lampeggiante
        b.box(0.12, 0.06, 0.82, 0.3, 0.32, 0.94, RED)
    if wrecked:
        b.poly([(0.6, -W, 0.5), (1.0, -W, 0.5), (0.9, 0.0, 0.62), (0.6, 0.1, 0.55),
                (0.6, -W, 0.4), (1.0, -W, 0.4)], tuple(c * 0.6 for c in col))     # cofano piegato
        for i, (x, y, rr) in enumerate(((0.5, 0.1, 0.32), (0.2, -0.1, 0.26), (0.75, -0.2, 0.22))):
            sphere(b, (x, y, 1.0 + i * 0.15), rr, SMOKE if i else (0.55, 0.55, 0.6))
        prism(b, [(0.85, 0.55), (1.05, 0.55), (0.95, 0.75)], -0.3, -0.25, ORANGE)


def tow_truck(b):
    b.box(-1.6, -0.6, 0.12, 1.6, 0.6, 0.45, (0.30, 0.32, 0.38))
    for x in (-1.1, -0.4, 1.1):
        for y in (-0.66, 0.58):
            b.box(x - 0.22, y, 0.0, x + 0.22, y + 0.08, 0.3, (0.16, 0.16, 0.18))
    b.box(0.5, -0.58, 0.45, 1.6, 0.58, 1.05, ORANGE)                              # cabina davanti (+x)
    b.poly([(1.35, -0.5, 1.05), (1.35, 0.5, 1.05), (1.6, -0.5, 0.7), (1.6, 0.5, 0.7),
            (1.35, -0.5, 0.7), (1.35, 0.5, 0.7)], GLASS)
    b.box(0.8, -0.2, 1.05, 1.1, 0.2, 1.15, YELLOW)                                # lampeggiante
    b.box(-1.6, -0.55, 0.45, 0.45, 0.55, 0.55, (0.86, 0.56, 0.22))               # pianale
    b.box(-0.4, -0.1, 0.55, 0.3, 0.1, 1.0, (0.40, 0.42, 0.48))                    # gru
    b.box(-1.5, -0.08, 0.9, 0.0, 0.08, 1.0, (0.40, 0.42, 0.48))
    b.box(-1.55, -0.04, 0.5, -1.5, 0.04, 0.95, DARK)
    b.box(-1.65, -0.15, 0.4, -1.5, 0.15, 0.5, DARK)                               # gancio


def arrow(b, kind):
    """Freccia di svolta bianca su una piastrina, nel verso di marcia (+X).
    destra = verso il basso dell'immagine (svolta in senso orario)."""
    col = WHITE
    # pezzi ad altezze un po' diverse: dove si sovrappongono non devono avere facce allo stesso livello
    if kind == "dritto":
        b.box(-0.6, -0.12, 0.0, 0.2, 0.12, 0.12, col)
        b.poly([(0.15, -0.38, 0.0), (0.65, 0.0, 0.0), (0.15, 0.38, 0.0), (0.15, -0.38, 0.14), (0.65, 0.0, 0.14),
                (0.15, 0.38, 0.14)], col)
    else:
        s = -1 if kind == "destra" else 1
        b.box(-0.6, -0.12, 0.0, 0.12, 0.12, 0.12, col)
        b.box(-0.12, min(-0.12 * s, s * 0.3), 0.0, 0.12, max(-0.12 * s, s * 0.3), 0.13, col)
        b.poly([(-0.38, s * 0.25, 0.0), (0.38, s * 0.25, 0.0), (0.0, s * 0.72, 0.0),
                (-0.38, s * 0.25, 0.14), (0.38, s * 0.25, 0.14), (0.0, s * 0.72, 0.14)], col)


def traffic_light_top(b, vertical_green):
    """Semaforo d'angolo: luce in alto per le auto verticali, in basso per le orizzontali."""
    b.box(-0.5, -1.0, 0, 0.5, 1.0, 0.35, (0.24, 0.26, 0.30))
    b.box(-0.42, -0.92, 0.35, 0.42, 0.92, 0.4, (0.32, 0.34, 0.40))
    for y, green in ((0.45, vertical_green), (-0.45, not vertical_green)):
        col = GREEN if green else RED
        cyl(b, 0, y, 0.35, 0.5, 0.33, 0.33, (0.18, 0.18, 0.2), 20)
        cyl(b, 0, y, 0.5, 0.56, 0.27, 0.27, col, 20)
        b.box(-0.36, y + 0.3, 0.5, 0.36, y + 0.4, 0.62, (0.18, 0.18, 0.2))         # visiera


def road_tile(b, cross):
    b.box(-1, -1, 0, 1, 1, 0.1, ASPHALT)
    if cross:
        return
    x = -0.9
    while x < 0.9:
        b.box(x, -0.04, 0.1, x + 0.35, 0.04, 0.12, WHITE)
        x += 0.6


# --- Tubi (vista dall'alto; una cella = quadrato 2x2) -------------------------------------
# Lati aperti nel verso base (il gioco ruota di 90 gradi): E = destra, W = sinistra,
# S = basso dell'immagine, N = alto.
PIPE_SIDES = {"dritto": "EW", "curva": "ES", "t": "EWS", "croce": "EWSN", "tappo": "E"}
SIDE_XY = {"E": (1, 0), "W": (-1, 0), "S": (0, -1), "N": (0, 1)}
PIPE_DRY = ((0.66, 0.70, 0.76), (0.50, 0.54, 0.60))
PIPE_WET = ((0.36, 0.66, 0.96), (0.20, 0.46, 0.80))


def pipe_tile(b, wet):
    b.box(-1, -1, 0, 1, 1, 0.1, (0.86, 0.80, 0.68) if not wet else (0.72, 0.84, 0.92))
    b.box(-0.94, -0.94, 0.1, 0.94, 0.94, 0.14, (0.92, 0.87, 0.76) if not wet else (0.80, 0.90, 0.97))
    if wet:
        for x, y in ((-0.5, 0.55), (0.55, -0.45), (-0.3, -0.6)):
            sphere(b, (x, y, 0.14), 0.12, (0.56, 0.78, 0.96), sz=0.2)


def pipe(b, kind, wet):
    col, ring = PIPE_WET if wet else PIPE_DRY
    r = 0.36
    sides = PIPE_SIDES[kind]
    cyl(b, 0, 0, 0.0, 0.5, r + 0.04, r + 0.04, ring, 16)                     # snodo al centro
    for sd in sides:
        dx, dy = SIDE_XY[sd]
        mid = (dx * 0.5, dy * 0.5, 0.36)
        hcyl(b, "x" if dx else "y", mid, 1.0, r, col, 16)
        # flangia sul bordo della cella
        hcyl(b, "x" if dx else "y", (dx * 0.9, dy * 0.9, 0.36), 0.14, r + 0.08, ring, 16)
    if kind == "tappo":
        cyl(b, 0, 0, 0.5, 0.62, 0.3, 0.3, ring, 16)
        cyl(b, 0, 0, 0.62, 0.7, 0.12, 0.12, RED, 10)                         # rubinetto
    if wet:
        sphere(b, (0.1, 0.1, 0.55), 0.1, (0.80, 0.92, 1.0))


def pipe_house(b, wet):
    house(b, ROOFS["azzurro"], True)
    # prato verde con l'acqua, secco (giallo-marrone) senza
    b.box(-1.3, -1.2, -0.02, 1.3, 1.1, 0.0, GRASS_T if wet else (0.86, 0.76, 0.50))
    if wet:   # secchio pieno e pozzanghera
        cyl(b, 1.25, -0.6, 0, 0.3, 0.2, 0.24, (0.36, 0.66, 0.96), 12)
        sphere(b, (1.25, -0.6, 0.3), 0.16, (0.56, 0.80, 0.98), sz=0.3)
        sphere(b, (-1.0, -1.0, 0.0), 0.25, (0.48, 0.74, 0.96), sz=0.15)
    else:
        cyl(b, 1.25, -0.6, 0, 0.3, 0.2, 0.24, (0.70, 0.66, 0.60), 12)


def water_tank(b):
    for x, y in ((-0.6, -0.4), (0.6, -0.4), (-0.6, 0.4), (0.6, 0.4)):
        b.box(x - 0.07, y - 0.07, 0, x + 0.07, y + 0.07, 1.3, (0.60, 0.62, 0.68))
    b.box(-0.7, -0.5, 0.6, 0.7, -0.44, 0.66, (0.60, 0.62, 0.68))
    cyl(b, 0, 0, 1.3, 2.5, 0.85, 0.85, (0.40, 0.70, 0.92), 20)
    cyl(b, 0, 0, 1.75, 1.85, 0.86, 0.86, WHITE, 20)
    cyl(b, 0, 0, 2.5, 2.9, 0.88, 0.1, (0.30, 0.56, 0.82), 20)
    hcyl(b, "x", (0.9, 0, 0.3), 0.4, 0.18, PIPE_WET[0], 12)
    cyl(b, 0.72, 0, 0.3, 1.35, 0.15, 0.15, PIPE_WET[0], 12)


# --- Mercato (vista di fronte, un po' dall'alto) ---------------------------------------------
def apples(b):
    for (x, y, z, col) in ((-0.42, 0, 0.42, (0.90, 0.22, 0.20)), (0.42, 0.05, 0.42, (0.86, 0.18, 0.18)),
                           (0.0, -0.2, 1.05, (0.94, 0.30, 0.24))):
        sphere(b, (x, y, z), 0.46, col)
        b.box(x - 0.03, y - 0.03, z + 0.38, x + 0.03, y + 0.03, z + 0.6, (0.40, 0.26, 0.16))
        b.box(x, y - 0.03, z + 0.48, x + 0.25, y + 0.03, z + 0.56, (0.36, 0.70, 0.30))


def bread(b):
    b.poly([(-0.95, -0.4, 0), (0.95, -0.4, 0), (-0.95, 0.4, 0), (0.95, 0.4, 0),
            (-0.8, -0.3, 0.6), (0.8, -0.3, 0.6), (-0.8, 0.3, 0.6), (0.8, 0.3, 0.6),
            (-0.6, -0.15, 0.8), (0.6, -0.15, 0.8), (-0.6, 0.15, 0.8), (0.6, 0.15, 0.8)], (0.88, 0.60, 0.30))
    for x in (-0.45, 0.0, 0.45):
        b.poly([(x - 0.18, -0.31, 0.62), (x + 0.02, -0.31, 0.62), (x + 0.08, -0.31, 0.42), (x - 0.12, -0.31, 0.42),
                (x - 0.18, -0.33, 0.62), (x + 0.02, -0.33, 0.62), (x + 0.08, -0.33, 0.42), (x - 0.12, -0.33, 0.42)],
               (0.98, 0.86, 0.62))


def cheese(b):
    b.poly([(-0.9, -0.5, 0), (0.9, -0.5, 0), (-0.9, 0.5, 0), (-0.9, -0.5, 0.9), (0.9, -0.5, 0.9), (-0.9, 0.5, 0.9)],
           (0.98, 0.80, 0.30))
    for (x, z, r) in ((-0.4, 0.4, 0.14), (0.25, 0.25, 0.1), (-0.65, 0.7, 0.08), (0.0, 0.65, 0.11)):
        hcyl(b, "y", (x, -0.52, z), 0.04, r, (0.86, 0.64, 0.18), 12)


def fish(b):
    b.poly([(-0.7, 0, 0.5), (0.8, 0, 0.5), (0.0, 0, 0.95), (0.0, 0, 0.1),
            (0.0, -0.25, 0.5), (0.0, 0.25, 0.5)], (0.48, 0.70, 0.88))
    b.poly([(-0.7, 0, 0.5), (-1.1, 0, 0.9), (-1.1, 0, 0.1), (-0.7, -0.06, 0.5), (-1.1, -0.06, 0.9), (-1.1, -0.06, 0.1)],
           (0.36, 0.56, 0.78))
    sphere(b, (0.5, -0.17, 0.6), 0.08, WHITE)
    sphere(b, (0.52, -0.22, 0.6), 0.04, DARK)
    b.poly([(-0.2, -0.24, 0.5), (0.3, -0.12, 0.5), (0.0, -0.2, 0.3), (-0.2, -0.22, 0.5), (0.3, -0.1, 0.5),
            (0.0, -0.18, 0.3)], (0.90, 0.92, 0.96))


def flowers_bunch(b):
    b.poly([(-0.35, -0.3, 0), (0.35, -0.3, 0), (-0.35, 0.3, 0), (0.35, 0.3, 0),
            (-0.6, -0.5, 0.75), (0.6, -0.5, 0.75), (-0.6, 0.5, 0.75), (0.6, 0.5, 0.75)], (0.96, 0.92, 0.84))
    b.box(-0.4, -0.42, 0.3, 0.4, -0.38, 0.42, (0.90, 0.30, 0.40))
    for (x, z, col) in ((-0.42, 1.05, (0.95, 0.35, 0.45)), (0.0, 1.25, (0.98, 0.82, 0.25)), (0.42, 1.05, (0.66, 0.46, 0.92)),
                        (-0.2, 0.9, (0.98, 0.98, 0.98)), (0.22, 0.92, (0.98, 0.56, 0.30))):
        b.box(x - 0.03, -0.03, 0.6, x + 0.03, 0.03, z, (0.30, 0.60, 0.28))
        sphere(b, (x, -0.1, z), 0.22, col)
        sphere(b, (x, -0.28, z), 0.08, (0.98, 0.86, 0.30))


def veggies(b):
    # carota, broccolo e pomodoro
    b.poly([(-0.95, -0.15, 0.25), (-0.95, 0.15, 0.25), (-0.95, 0, 0.45), (-0.95, 0, 0.05), (0.2, 0, 0.25)],
           (0.98, 0.56, 0.20))
    for a in (-0.3, 0.0, 0.3):
        b.box(-1.25, -0.03 + a * 0.1, 0.2 + a, -0.95, 0.03 + a * 0.1, 0.28 + a, (0.36, 0.70, 0.30))
    b.box(0.25, -0.08, 0.0, 0.45, 0.08, 0.5, (0.56, 0.76, 0.36))
    for (x, z) in ((0.2, 0.75), (0.5, 0.75), (0.35, 0.95), (0.08, 0.55), (0.62, 0.55)):
        sphere(b, (x, -0.05, z), 0.22, (0.28, 0.58, 0.26))
    sphere(b, (0.9, -0.25, 0.3), 0.3, (0.92, 0.24, 0.20))
    b.box(0.85, -0.3, 0.58, 0.95, -0.2, 0.64, (0.30, 0.60, 0.28))


GOODS = {"mele": apples, "pane": bread, "formaggio": cheese, "pesce": fish, "fiori": flowers_bunch, "verdure": veggies}


def market_cell(b):
    b.box(-1, -1, 0, 1, 1, 0.1, (0.86, 0.72, 0.52))
    b.box(-0.9, -0.9, 0.1, 0.9, 0.9, 0.14, (0.92, 0.80, 0.60))
    for x in (-0.45, 0.45):
        b.box(x - 0.02, -0.9, 0.14, x + 0.02, 0.9, 0.15, (0.80, 0.66, 0.46))


def special(b, along):
    """Cassetta speciale: cornice gialla e due frecce bianche (riga = orizzontali, colonna = verticali)."""
    Y = (0.98, 0.80, 0.20)
    for (x0, y0, x1, y1) in ((-1, -1, 1, -0.84), (-1, 0.84, 1, 1), (-1, -0.84, -0.84, 0.84), (0.84, -0.84, 1, 0.84)):
        b.box(x0, y0, 0.0, x1, y1, 0.12, Y)
    for s in (-1, 1):
        if along == "riga":
            b.box(-0.62, s * 0.55 - 0.05, 0.0, 0.62, s * 0.55 + 0.05, 0.1, WHITE)
            for d in (-1, 1):
                b.poly([(d * 0.62, s * 0.55 - 0.14, 0.0), (d * 0.62, s * 0.55 + 0.14, 0.0), (d * 0.82, s * 0.55, 0.0),
                        (d * 0.62, s * 0.55 - 0.14, 0.1), (d * 0.62, s * 0.55 + 0.14, 0.1), (d * 0.82, s * 0.55, 0.1)], WHITE)
        else:
            b.box(s * 0.55 - 0.05, -0.62, 0.0, s * 0.55 + 0.05, 0.62, 0.1, WHITE)
            for d in (-1, 1):
                b.poly([(s * 0.55 - 0.14, d * 0.62, 0.0), (s * 0.55 + 0.14, d * 0.62, 0.0), (s * 0.55, d * 0.82, 0.0),
                        (s * 0.55 - 0.14, d * 0.62, 0.1), (s * 0.55 + 0.14, d * 0.62, 0.1), (s * 0.55, d * 0.82, 0.1)], WHITE)


def cart(b):
    b.box(-1.0, -0.5, 0.45, 1.0, 0.5, 0.9, WOOD)
    b.box(-1.05, -0.55, 0.85, 1.05, 0.55, 0.95, WOOD_D)
    for x in (-0.6, 0.6):
        hcyl(b, "y", (x, -0.56, 0.35), 0.1, 0.32, WOOD_D, 14)
        hcyl(b, "y", (x, -0.62, 0.35), 0.04, 0.1, DARK, 8)
    b.box(1.0, -0.04, 0.6, 1.6, 0.04, 0.68, WOOD_D)                      # timone
    cols = [(0.90, 0.22, 0.20), (0.88, 0.60, 0.30), (0.98, 0.80, 0.30), (0.48, 0.70, 0.88), (0.95, 0.35, 0.45),
            (0.36, 0.66, 0.30)]
    for i, c in enumerate(cols):
        sphere(b, (-0.75 + i * 0.3, -0.1 + (i % 2) * 0.2, 1.05 + (i % 2) * 0.12), 0.24, c)


# --- Piano del quartiere (vista dall'alto, un lotto = cella 2x2) ------------------------------
def plan_empty(b):
    b.box(-1, -1, 0, 1, 1, 0.1, (0.74, 0.86, 0.62))
    b.box(-0.92, -0.92, 0.1, 0.92, 0.92, 0.13, (0.80, 0.90, 0.68))


def plan_lot(b, kind):
    b.box(-1, -1, 0, 1, 1, 0.12, (0.86, 0.84, 0.78))
    if kind == "casa":
        b.box(-0.92, -0.92, 0.12, 0.92, 0.92, 0.15, (0.66, 0.84, 0.50))
        b.box(-0.6, -0.4, 0.15, 0.6, 0.55, 0.75, WALL)
        r = (0.95, 0.56, 0.24)
        b.poly([(-0.7, -0.5, 0.75), (0.7, -0.5, 0.75), (-0.7, 0.05, 1.15), (0.7, 0.05, 1.15)], r)
        b.poly([(-0.7, 0.65, 0.75), (0.7, 0.65, 0.75), (-0.7, 0.05, 1.15), (0.7, 0.05, 1.15)], tuple(c * 0.82 for c in r))
        b.box(-0.1, -0.42, 0.15, 0.12, -0.4, 0.5, (0.55, 0.30, 0.16))
        for x in (-0.38, 0.38):
            b.box(x - 0.1, -0.42, 0.38, x + 0.1, -0.4, 0.55, (0.32, 0.52, 0.74))
        b.blob(-0.75, -0.75, 0.25, 0.16, k.BUSHES[0], 0.8)
    elif kind == "negozio":
        b.box(-0.92, -0.92, 0.12, 0.92, 0.92, 0.15, (0.90, 0.88, 0.82))
        b.box(-0.75, -0.35, 0.15, 0.75, 0.75, 1.0, (0.62, 0.78, 0.94))
        b.box(-0.8, -0.4, 1.0, 0.8, 0.8, 1.08, (0.30, 0.48, 0.80))
        for i in range(6):
            x0 = -0.78 + i * 0.26
            b.poly([(x0, -0.36, 0.75), (x0 + 0.26, -0.36, 0.75), (x0, -0.7, 0.55), (x0 + 0.26, -0.7, 0.55),
                    (x0, -0.36, 0.7), (x0 + 0.26, -0.36, 0.7)], (0.24, 0.48, 0.86) if i % 2 == 0 else WHITE)
        b.box(-0.6, -0.37, 0.15, 0.6, -0.35, 0.5, (0.40, 0.58, 0.78))
        b.box(-0.4, -0.37, 0.82, 0.4, -0.34, 0.95, (0.98, 0.84, 0.30))
    else:   # parco
        b.box(-0.92, -0.92, 0.12, 0.92, 0.92, 0.15, (0.48, 0.76, 0.40))
        b.box(-0.92, -0.12, 0.15, 0.92, 0.12, 0.17, (0.92, 0.84, 0.66))
        b.box(-0.12, -0.92, 0.15, 0.12, 0.92, 0.17, (0.92, 0.84, 0.66))
        cyl(b, 0, 0, 0.15, 0.25, 0.3, 0.3, (0.80, 0.80, 0.82), 16)
        cyl(b, 0, 0, 0.25, 0.27, 0.24, 0.24, (0.40, 0.70, 0.95), 16)
        for (x, y) in ((-0.55, -0.55), (0.55, -0.55), (-0.55, 0.55), (0.55, 0.55)):
            cyl(b, x, y, 0.15, 0.4, 0.05, 0.05, (0.50, 0.34, 0.22), 6)
            b.blob(x, y, 0.6, 0.3, k.BUSHES[(int(x * 10) + int(y * 10)) % 3], 1.0)


# nome -> (funzione, vista, misura nel gioco in pixel)
SPRITES = {
    "blackout/centrale": (lambda b: plant(b), "top", (200, 150)),
    "blackout/centrale_guasta": (lambda b: plant(b, True), "top", (200, 150)),
    "blackout/palo": (pole, "top", (40, 40)),
    "blackout/cavo_staccato": (broken_cable, "top", (64, 40)),
    "blackout/trasformatore_bruciato": (transformer, "top", (64, 80)),
}
for _c in ROOFS:
    SPRITES["blackout/casa_%s_accesa" % _c] = ((lambda c: lambda b: house(b, ROOFS[c], True))(_c), "top_house", (96, 80))
    SPRITES["blackout/casa_%s_spenta" % _c] = ((lambda c: lambda b: house(b, ROOFS[c], False))(_c), "top_house", (96, 80))
for _n in (1, 2, 3):
    for _s in SWITCH_STATE:
        SPRITES["blackout/interruttore_%d_%s" % (_n, _s)] = ((lambda n, s: lambda b: switch(b, n, s))(_n, _s), "top", (64, 64))
SPRITES.update({
    "catch/furgoncino": (van, "side", (170, 84)),
    "catch/pacco": (lambda b: package(b), "side", (64, 52)),
    "catch/pacco_fragile": (lambda b: package(b, True), "side", (64, 52)),
    "catch/sacco_spazzatura": (garbage, "side", (64, 52)),
    "catch/strada": (road_side, "side_flat", (128, 32)),
    "traffic/ambulanza": (lambda b: car_top(b, WHITE, ambulance=True), "down", (46, 26)),
    "traffic/auto_incidentata": (lambda b: car_top(b, (0.62, 0.62, 0.66), wrecked=True), "down", (46, 26)),
    "traffic/carro_attrezzi": (tow_truck, "down", (82, 36)),
    "traffic/semaforo_verticale_verde": (lambda b: traffic_light_top(b, True), "down", (30, 56)),
    "traffic/semaforo_orizzontale_verde": (lambda b: traffic_light_top(b, False), "down", (30, 56)),
    "traffic/strada": (lambda b: road_tile(b, False), "down_flat", (80, 80)),
    "traffic/incrocio": (lambda b: road_tile(b, True), "down_flat", (80, 80)),
})
for _c, _rgb in CAR_COLORS.items():
    SPRITES["traffic/auto_%s" % _c] = ((lambda c: lambda b: car_top(b, c))(_rgb), "down", (46, 26))
for _w, _wn in ((False, "asciutta"), (True, "bagnata")):
    SPRITES["pipes/mattonella_%s" % _wn] = ((lambda w: lambda b: pipe_tile(b, w))(_w), "down_flat", (64, 64))
    for _k in PIPE_SIDES:
        SPRITES["pipes/%s_%s" % (_k, "bagnato" if _w else "asciutto")] = ((lambda k, w: lambda b: pipe(b, k, w))(_k, _w), "down_cell", (64, 64))
SPRITES["pipes/casa_senza_acqua"] = (lambda b: pipe_house(b, False), "top_house", (64, 64))
SPRITES["pipes/casa_con_acqua"] = (lambda b: pipe_house(b, True), "top_house", (64, 64))
SPRITES["pipes/serbatoio"] = (water_tank, "front_tank", (70, 100))
for _g, _fn in GOODS.items():
    SPRITES["market/%s" % _g] = (_fn, "front_item", (80, 80))
    SPRITES["market/%s_icona" % _g] = (_fn, "front_item", (48, 48))
SPRITES["market/cella"] = (market_cell, "down_flat", (80, 80))
SPRITES["market/speciale_riga"] = (lambda b: special(b, "riga"), "down_cell", (80, 80))
SPRITES["market/speciale_colonna"] = (lambda b: special(b, "colonna"), "down_cell", (80, 80))
SPRITES["market/carretto"] = (cart, "front_item", (80, 80))
SPRITES["plan/cella_vuota"] = (plan_empty, "down_flat", (64, 64))
for _l in ("casa", "negozio", "parco"):
    SPRITES["plan/lotto_%s" % _l] = ((lambda l: lambda b: plan_lot(b, l))(_l), "lot", (64, 64))
for _a in ("dritto", "destra", "sinistra"):
    SPRITES["traffic/freccia_%s" % _a] = ((lambda a: lambda b: arrow(b, a))(_a), "down", (26, 26))

VIEWS = {"down": (89.9, 0), "down_flat": (89.9, 0), "down_cell": (89.9, 0), "front_tank": (30, 0), "front_item": (24, 18), "lot": (70, 0), "top": (62, 0), "top_house": (48, 0), "side": (8, 14), "side_flat": (0, 0)}   # (elevazione, azimut)


def setup(view, size):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 48
    sc.cycles.use_denoising = False
    sc.render.resolution_x, sc.render.resolution_y = size[0] * 2, size[1] * 2
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.75, 0.80, 0.90, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.9
    sc.world = world
    sun = bpy.data.lights.new("sole", "SUN")
    sun.energy = 3.2
    so = bpy.data.objects.new("sole", sun)
    so.rotation_euler = Vector((0.45, 0.75, -0.9)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(so)
    cam = bpy.data.cameras.new("cam")
    cam.type = "ORTHO"
    co = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(co)
    sc.camera = co
    el, az = (math.radians(a) for a in VIEWS[view])
    d = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    co.location = d * 20
    co.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    return co


def frame(co, ob, size, fill):
    bpy.context.view_layer.update()
    inv = co.matrix_world.inverted()
    pts = [inv @ (ob.matrix_world @ v.co) for v in ob.data.vertices]
    xs, ys = [p.x for p in pts], [p.y for p in pts]
    cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
    co.location = co.matrix_world @ Vector((cx, cy, 0))
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    aspect = size[0] / size[1]
    # ortho_scale vale per il lato lungo dell'immagine
    co.data.ortho_scale = (max(w, h * aspect) if aspect >= 1 else max(h, w / aspect)) * fill


def glow(img):
    """Alone giallo attorno alla casa accesa (sotto il disegno)."""
    from PIL import Image, ImageFilter
    pad = 14
    big = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    big.paste(img, (pad, pad))
    a = big.getchannel("A").filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(8))
    a = a.point(lambda v: int(v * 0.85))
    halo = Image.new("RGBA", big.size, (255, 214, 80, 255))
    out = Image.new("RGBA", big.size, (0, 0, 0, 0))
    out.paste(halo, (0, 0), a)
    out.alpha_composite(big)
    return out.resize(img.size, Image.LANCZOS)


def main():
    from contorno_icone import outline  # noqa: E402
    from PIL import Image
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0].rstrip("/\\")
    only = argv[1].split(",") if len(argv) > 1 else None
    for name, (fn, view, size) in SPRITES.items():
        if only and not any(o in name for o in only):
            continue
        bpy.ops.wm.read_factory_settings(use_empty=True)
        k._mats.clear()
        b = k.Builder()
        fn(b)
        ob = b.finish(name.split("/")[-1])
        co = setup(view, size)
        flat = view in ("side_flat", "down_flat")
        if view == "lot":
            frame(co, ob, size, 1.0)
        elif view == "down_cell":
            bpy.context.view_layer.update()
            co.location = Vector((0, 0, 20))
            co.data.ortho_scale = 2.0
        else:
            frame(co, ob, size, 1.0 if flat else 1.12)
        path = "%s/%s.png" % (out, name)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        bpy.context.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        if not flat and view not in ("down_cell", "lot"):   # i pezzi che si affiancano: niente contorno
            img = Image.open(path).convert("RGBA")
            img = outline(img, width=4)
            if name.endswith("_accesa"):
                img = glow(img)
            img.save(path)
        print("fatto", name)


if __name__ == "__main__":
    main()
