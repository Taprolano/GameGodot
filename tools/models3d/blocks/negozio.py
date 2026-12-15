"""Negozio a blocchi colorato (stesso stile e stessi pezzi delle case, casa.py).

Piano terra: vetrina grande con porta a vetri, insegna colorata, tenda a strisce.
Sopra: 0-2 piani di appartamenti con finestre (a volte con balcone).
Tetto piatto con parapetto e macchine dell'aria condizionata.

Uso:  blender -b -P negozio.py -- <cartella_uscita> <semi separati da virgola>
Esce: <cartella>/negozio_<seme>.glb    (davanti = -Y in Blender = +Z in Godot)
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import casa as k  # noqa: E402  (pezzi e tavolozza condivisi)

# colori dell'insegna e della tenda: decisi, uno per negozio
ACCENTS = [(0.84, 0.22, 0.20), (0.20, 0.56, 0.30), (0.18, 0.40, 0.74), (0.94, 0.56, 0.14),
           (0.52, 0.28, 0.68), (0.10, 0.58, 0.60), (0.90, 0.36, 0.52)]
SHOP_WALLS = k.WALLS + [(0.72, 0.38, 0.30), (0.62, 0.34, 0.28)]   # anche mattone
WHITE = (0.97, 0.97, 0.95)
DARK = (0.26, 0.28, 0.34)
METAL = (0.70, 0.72, 0.76)

SHOP_H = 3.6   # altezza del piano negozio


def awning(b, x0, x1, y, z_top, depth, drop, rgb_a, rgb_b, n):
    """Tenda a strisce inclinata, appesa al muro (y) e sporgente verso -Y."""
    w = (x1 - x0) / n
    t = 0.08
    for i in range(n):
        a, c = x0 + i * w, x0 + (i + 1) * w
        rgb = rgb_a if i % 2 == 0 else rgb_b
        b.poly([(a, y, z_top), (c, y, z_top), (a, y - depth, z_top - drop), (c, y - depth, z_top - drop),
                (a, y, z_top + t), (c, y, z_top + t), (a, y - depth, z_top - drop + t),
                (c, y - depth, z_top - drop + t)], rgb)
    # bordo frontale che pende
    b.box(x0, y - depth - 0.04, z_top - drop - 0.35, x1, y - depth + 0.04, z_top - drop + t, rgb_a)


def shopfront(b, x0, x1, y, door_x, frame):
    """Vetrina a tutta larghezza: montanti, vetri, porta a vetri, zoccolo."""
    z0, z1 = k.BASE + 0.35, SHOP_H - 0.5
    # zoccolo sotto la vetrina
    k.face_box(b, "-y", y, x0 + 0.3, x1 - 0.3, 0, 0.08, k.BASE, z0, frame)
    # vetro unico rientrato
    k.face_box(b, "-y", y, x0 + 0.3, x1 - 0.3, 0, 0.03, z0, z1, k.GLASS)
    # traverso alto e basso
    k.face_box(b, "-y", y, x0 + 0.2, x1 - 0.2, 0, 0.16, z1, z1 + 0.18, frame)
    k.face_box(b, "-y", y, x0 + 0.2, x1 - 0.2, 0, 0.16, z0 - 0.12, z0, frame)
    # montanti verticali ogni ~1.6 m, saltando la porta
    n = max(2, int((x1 - x0) / 1.6))
    for i in range(n + 1):
        u = x0 + 0.3 + (x1 - x0 - 0.6) * i / n
        if abs(u - door_x) < 0.9:
            continue
        k.face_box(b, "-y", y, u - 0.08, u + 0.08, 0, 0.16, z0, z1, frame)
    # porta a vetri: telaio spesso + maniglia
    k.face_box(b, "-y", y, door_x - 0.75, door_x + 0.75, 0, 0.1, k.BASE, z1 + 0.18, k.GLASS)
    for u in (door_x - 0.75, door_x + 0.6):
        k.face_box(b, "-y", y, u, u + 0.15, 0, 0.2, k.BASE, z1, frame)
    k.face_box(b, "-y", y, door_x - 0.75, door_x + 0.75, 0, 0.2, k.BASE, k.BASE + 0.15, frame)
    k.face_box(b, "-y", y, door_x + 0.35, door_x + 0.45, 0, 0.28, 1.4, 1.9, METAL)
    # gradino
    k.face_box(b, "-y", y, door_x - 0.9, door_x + 0.9, 0, 0.5, 0, 0.2, k.BAND)


def sign(b, x0, x1, y, z, accent):
    """Insegna: fascia colorata con un pannello chiaro e "scritte" a blocchetti."""
    k.face_box(b, "-y", y, x0 - 0.1, x1 + 0.1, 0, 0.3, z, z + 0.75, accent)
    cx, w = (x0 + x1) / 2, min(4.0, (x1 - x0) * 0.6)
    k.face_box(b, "-y", y, cx - w / 2, cx + w / 2, 0.3, 0.36, z + 0.15, z + 0.6, WHITE)
    # blocchetti scuri al posto delle lettere (niente testo vero)
    n = int(w / 0.45)
    for i in range(n):
        u = cx - w / 2 + 0.25 + i * (w - 0.5) / max(1, n - 1)
        h = 0.22 if i % 3 else 0.3
        k.face_box(b, "-y", y, u - 0.12, u + 0.12, 0.36, 0.4, z + 0.375 - h / 2, z + 0.375 + h / 2, accent)


def ac_unit(b, x, y, z):
    b.box(x - 0.55, y - 0.4, z, x + 0.55, y + 0.4, z + 0.7, METAL)
    b.box(x - 0.35, y - 0.42, z + 0.15, x + 0.35, y - 0.4, z + 0.55, DARK)


def build(seed, br=frozenset()):
    r = random.Random(seed * 7919 + 13)
    b = k.Builder()
    wall = r.choice(SHOP_WALLS)
    accent = r.choice(ACCENTS)
    frame = r.choice([DARK, WHITE, (0.44, 0.32, 0.24)])
    win_frame = r.choice(k.TRIMS)

    W = r.choice([7.0, 8.0, 9.0])
    D = r.choice([6.0, 6.5, 7.0])
    upper = r.choice([0, 1, 1, 2])
    x0, x1, y0, y1 = -W / 2, W / 2, -D / 2, D / 2

    # piano negozio
    b.box(x0 - 0.12, y0 - 0.12, 0, x1 + 0.12, y1 + 0.12, k.BASE, k.BAND)
    b.box(x0, y0, k.BASE, x1, y1, SHOP_H + 0.6, wall)
    door_x = r.choice([0.0, x0 + 1.6, x1 - 1.6])
    shopfront(b, x0, x1, y0, door_x, frame)
    sign(b, x0, x1, y0, SHOP_H - 0.15, accent)
    if r.random() < 0.75:
        awning(b, x0 + 0.2, x1 - 0.2, y0 - 0.3, SHOP_H - 0.25, 1.3, 0.7, accent, WHITE, int(W / 0.6))
    # vetrinetta laterale e finestre dietro al piano terra
    side = r.choice(["-x", "+x"])
    k.window(b, side, x0 if side == "-x" else x1, y0 + 1.6, 1.9, 1.6, 1.4, frame)
    k.windows_on(b, "+y", y1, x0, x1, 1, win_frame)

    # piani di sopra (appartamenti)
    top = SHOP_H + 0.6
    if upper:
        b.box(x0 - 0.1, y0 - 0.1, top - 0.1, x1 + 0.1, y1 + 0.1, top + 0.1, k.BAND)
        b.box(x0, y0, top, x1, y1, top + upper * k.FH, wall)
        for fl in range(upper):
            cz = top + fl * k.FH + 1.45
            n = max(1, int(W / 2.4))
            balcony = r.random() < 0.4
            for i in range(n):
                cu = x0 + W * (i + 0.5) / n
                k.window(b, "-y", y0, cu, cz, 0.9, 1.3, win_frame)
                if balcony:
                    k.face_box(b, "-y", y0, cu - 0.8, cu + 0.8, 0, 0.7, cz - 1.0, cz - 0.85, k.BAND)
                    k.face_box(b, "-y", y0, cu - 0.8, cu + 0.8, 0.62, 0.7, cz - 0.85, cz - 0.3, METAL)
            for face, w0 in (("+y", y1),):
                for i in range(n):
                    k.window(b, face, w0, x0 + W * (i + 0.5) / n, cz, 0.9, 1.3, win_frame)
            for face, w0 in (("-x", x0), ("+x", x1)):
                for i in range(max(1, int(D / 2.4))):
                    k.window(b, face, w0, y0 + D * (i + 0.5) / max(1, int(D / 2.4)), cz, 0.9, 1.3, win_frame)
        top += upper * k.FH

    # tetto piatto: parapetto e macchine
    b.box(x0 - 0.15, y0 - 0.15, top, x1 + 0.15, y1 + 0.15, top + 0.25, k.BAND)
    b.box(x0 - 0.15, y0 - 0.15, top + 0.25, x1 + 0.15, y0 + 0.1, top + 0.6, wall)
    b.box(x0 - 0.15, y1 - 0.1, top + 0.25, x1 + 0.15, y1 + 0.15, top + 0.6, wall)
    b.box(x0 - 0.15, y0 - 0.15, top + 0.25, x0 + 0.1, y1 + 0.15, top + 0.6, wall)
    b.box(x1 - 0.1, y0 - 0.15, top + 0.25, x1 + 0.15, y1 + 0.15, top + 0.6, wall)
    for _ in range(r.choice([1, 2, 3])):
        ac_unit(b, r.uniform(x0 + 1, x1 - 1), r.uniform(y0 + 1.2, y1 - 1.2), top + 0.25)

    # vasi con cespuglio ai lati della porta
    for px in (door_x - 1.5, door_x + 1.5):
        if x0 + 0.4 < px < x1 - 0.4 and r.random() < 0.7:
            b.box(px - 0.35, y0 - 0.95, 0, px + 0.35, y0 - 0.35, 0.55, DARK)
            b.blob(px, y0 - 0.65, 0.85, 0.42, r.choice(k.BUSHES))

    if br:
        import aggiunte
        aggiunte.negozio(b, seed, br, {"x0": x0, "x1": x1, "y0": y0, "y1": y1, "top": top,
                                       "accent": accent, "door_x": door_x})
    return b.finish("negozio_%d" % seed)


if __name__ == "__main__":
    k.main(build, "negozio")
