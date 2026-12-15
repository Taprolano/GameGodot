"""Casa a blocchi semplici (stile low-poly a colori piatti), costruita da zero con Blender.

Niente IA e niente texture: solo scatole e prismi con un colore pieno ciascuno
(materiale metallic 0, roughness 1). Ogni seme da una variante diversa:
misure, piani, tipo di tetto, colori, annesso (garage), comignolo, portico.

Uso:  blender -b -P casa.py -- <cartella_uscita> <semi separati da virgola>
      (oppure python con il modulo bpy)
Esce: <cartella>/casa_<seme>.glb

Assi: in Blender Z e' l'alto e il davanti (porta) guarda -Y, che in Godot
diventa +Z, cioe' la strada.
"""
import math
import random
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # per aggiunte.py

import bpy  # prima di bmesh: con il modulo bpy, bmesh arriva solo dopo
import bmesh
from mathutils import Matrix, Vector

# --- tavolozza: colori "normali", niente neon -------------------------------
# Mauro 15 dic: "un po' di colore in piu'" -> muri pastello decisi, niente bianco
WALLS = [(0.96, 0.80, 0.50), (0.60, 0.78, 0.92), (0.95, 0.64, 0.54), (0.68, 0.84, 0.58),
         (0.98, 0.88, 0.62), (0.84, 0.60, 0.46), (0.78, 0.68, 0.90), (0.56, 0.82, 0.78)]
ROOFS = [(0.82, 0.30, 0.22), (0.24, 0.38, 0.64), (0.18, 0.54, 0.52), (0.56, 0.30, 0.20),
         (0.36, 0.38, 0.46), (0.30, 0.54, 0.28), (0.62, 0.22, 0.34)]
TRIMS = [(0.97, 0.97, 0.95), (0.44, 0.32, 0.24), (0.34, 0.38, 0.46)]
BAND = (0.36, 0.38, 0.46)      # fascia alla base e tra i piani, uguale per tutte (come un kit)
BUSHES = [(0.36, 0.60, 0.30), (0.28, 0.50, 0.26), (0.42, 0.64, 0.32)]
DOORS = [(0.55, 0.30, 0.16), (0.16, 0.36, 0.64), (0.78, 0.18, 0.16), (0.22, 0.50, 0.28),
         (0.92, 0.70, 0.12)]
GLASS = (0.32, 0.52, 0.74)   # piu' scuro: al sole non deve sbiadire
PLINTH = (0.55, 0.55, 0.55)
CHIMNEY = (0.62, 0.40, 0.32)

_mats = {}


def mat(rgb):
    key = tuple(round(c, 3) for c in rgb)
    if key in _mats:
        return _mats[key]
    m = bpy.data.materials.new("c_%02x%02x%02x" % tuple(int(c * 255) for c in key))
    m.use_nodes = True
    p = m.node_tree.nodes["Principled BSDF"]
    # la tavolozza e' scritta in sRGB (come un color picker), Blender vuole lineare
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in key]
    p.inputs["Base Color"].default_value = (*lin, 1.0)
    p.inputs["Metallic"].default_value = 0.0
    p.inputs["Roughness"].default_value = 1.0
    _mats[key] = m
    return m


class Builder:
    """Accumula pezzi in un solo bmesh, un materiale per colore."""

    def __init__(self):
        self.bm = bmesh.new()
        self.mat_index = {}
        self.mats = []

    def _mi(self, rgb):
        m = mat(rgb)
        if m.name not in self.mat_index:
            self.mat_index[m.name] = len(self.mats)
            self.mats.append(m)
        return self.mat_index[m.name]

    def box(self, x0, y0, z0, x1, y1, z1, rgb):
        """Scatola tra due angoli."""
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        c = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        s = Matrix.Diagonal((abs(x1 - x0), abs(y1 - y0), abs(z1 - z0), 1.0))
        bmesh.ops.transform(self.bm, matrix=Matrix.Translation(c) @ s, verts=res["verts"])
        mi = self._mi(rgb)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = mi

    def blob(self, cx, cy, cz, r, rgb, squash=0.85):
        """Cespuglio: icosfera grezza schiacciata."""
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=1, radius=1.0)
        m = Matrix.Translation((cx, cy, cz)) @ Matrix.Diagonal((r, r, r * squash, 1.0))
        bmesh.ops.transform(self.bm, matrix=m, verts=res["verts"])
        mi = self._mi(rgb)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = mi

    def poly(self, pts, rgb):
        """Solido convesso da una lista di vertici (scafo convesso)."""
        verts = [self.bm.verts.new(p) for p in pts]
        res = bmesh.ops.convex_hull(self.bm, input=verts)
        mi = self._mi(rgb)
        faces = [g for g in res["geom"] if isinstance(g, bmesh.types.BMFace)]
        for f in faces:
            f.material_index = mi
        # le facce complanari a triangoli diventano una sola faccia
        bmesh.ops.dissolve_limit(self.bm, angle_limit=0.01, verts=verts,
                                 edges=list({e for f in faces for e in f.edges}))

    def finish(self, name):
        me = bpy.data.meshes.new(name)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        for m in self.mats:
            me.materials.append(m)
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


# --- pezzi --------------------------------------------------------------------

FH = 2.8      # altezza di un piano
BASE = 0.45   # altezza della fascia alla base
ROOF_T = 0.3  # spessore del tetto
OVER = 0.45   # sporgenza del tetto


def face_box(b, face, wall, u0, u1, v0, v1, z0, z1, rgb):
    """Scatola appoggiata a un muro: u lungo il muro, v verso l'esterno."""
    if face == "-y":
        b.box(u0, wall - v0, z0, u1, wall - v1, z1, rgb)
    elif face == "+y":
        b.box(u0, wall + v0, z0, u1, wall + v1, z1, rgb)
    elif face == "-x":
        b.box(wall - v0, u0, z0, wall - v1, u1, z1, rgb)
    else:
        b.box(wall + v0, u0, z0, wall + v1, u1, z1, rgb)


def window(b, face, wall, cu, cz, w, h, frame):
    """Cornice spessa a 4 lati, vetro rientrato, traversa e davanzale."""
    f, d = 0.16, 0.16
    u0, u1, z0, z1 = cu - w / 2, cu + w / 2, cz - h / 2, cz + h / 2
    face_box(b, face, wall, u0 - f, u1 + f, 0, d, z1, z1 + f, frame)          # sopra
    face_box(b, face, wall, u0 - f, u1 + f, 0, d, z0 - f, z0, frame)          # sotto
    face_box(b, face, wall, u0 - f, u0, 0, d, z0, z1, frame)                  # sinistra
    face_box(b, face, wall, u1, u1 + f, 0, d, z0, z1, frame)                  # destra
    face_box(b, face, wall, u0 - f - 0.08, u1 + f + 0.08, 0, d + 0.1, z0 - f - 0.1, z0 - f, frame)  # davanzale
    face_box(b, face, wall, u0, u1, 0, 0.03, z0, z1, GLASS)                   # vetro, rientrato
    face_box(b, face, wall, u0, u1, 0, 0.1, (z0 + z1) / 2 - 0.04, (z0 + z1) / 2 + 0.04, frame)  # traversa


def windows_on(b, face, wall, a0, a1, floors, frame, avoid=()):
    n = max(1, int((a1 - a0) / 2.4))
    for fl in range(floors):
        cz = BASE + fl * FH + 1.45
        for i in range(n):
            c = a0 + (a1 - a0) * (i + 0.5) / n
            if fl == 0 and any(abs(c - a) < 1.3 for a in avoid):
                continue
            window(b, face, wall, c, cz, 0.9, 1.1, frame)


def gable(b, x0, y0, x1, y1, z, rise, wall_rgb, roof_rgb, ridge_x):
    """Timpani + tetto a due falde con spessore e sporgenza."""
    if ridge_x:
        ym = (y0 + y1) / 2
        b.poly([(x0, y0, z), (x0, y1, z), (x0, ym, z + rise),
                (x1, y0, z), (x1, y1, z), (x1, ym, z + rise)], wall_rgb)
    else:
        xm = (x0 + x1) / 2
        b.poly([(x0, y0, z), (x1, y0, z), (xm, y0, z + rise),
                (x0, y1, z), (x1, y1, z), (xm, y1, z + rise)], wall_rgb)
    t = ROOF_T
    # la falda scende oltre il muro della stessa pendenza della sporgenza
    if ridge_x:
        k = rise / ((y1 - y0) / 2)
        X0, X1 = x0 - OVER * 0.6, x1 + OVER * 0.6
        ym = (y0 + y1) / 2
        for ya, s in ((y0 - OVER, 1), (y1 + OVER, -1)):
            za = z - OVER * k
            b.poly([(X0, ya, za), (X1, ya, za), (X0, ym, z + rise), (X1, ym, z + rise),
                    (X0, ya, za + t), (X1, ya, za + t), (X0, ym, z + rise + t), (X1, ym, z + rise + t)], roof_rgb)
    else:
        k = rise / ((x1 - x0) / 2)
        Y0, Y1 = y0 - OVER * 0.6, y1 + OVER * 0.6
        xm = (x0 + x1) / 2
        for xa in (x0 - OVER, x1 + OVER):
            za = z - OVER * k
            b.poly([(xa, Y0, za), (xa, Y1, za), (xm, Y0, z + rise), (xm, Y1, z + rise),
                    (xa, Y0, za + t), (xa, Y1, za + t), (xm, Y0, z + rise + t), (xm, Y1, z + rise + t)], roof_rgb)


def hip(b, x0, y0, x1, y1, z, rise, roof_rgb):
    """Tetto a padiglione con spessore (bordo verticale) e sporgenza."""
    x0 -= OVER; x1 += OVER; y0 -= OVER; y1 += OVER
    b.box(x0, y0, z - 0.05, x1, y1, z - 0.05 + ROOF_T, roof_rgb)
    z += ROOF_T - 0.05
    inset = min(x1 - x0, y1 - y0) / 2
    cx0, cx1, cy0, cy1 = x0 + inset, x1 - inset, y0 + inset, y1 - inset
    b.poly([(x0, y0, z), (x1, y0, z), (x0, y1, z), (x1, y1, z),
            (cx0, cy0, z + rise), (cx1, cy0, z + rise), (cx0, cy1, z + rise), (cx1, cy1, z + rise)], roof_rgb)


def body(b, x0, y0, x1, y1, floors, wall_rgb):
    """Corpo: fascia scura alla base, muri, fascia tra i piani. Ritorna la quota della gronda."""
    b.box(x0 - 0.12, y0 - 0.12, 0, x1 + 0.12, y1 + 0.12, BASE, BAND)
    top = BASE + floors * FH
    b.box(x0, y0, BASE, x1, y1, top, wall_rgb)
    for fl in range(1, floors):
        z = BASE + fl * FH
        b.box(x0 - 0.1, y0 - 0.1, z - 0.1, x1 + 0.1, y1 + 0.1, z + 0.1, BAND)
    return top


# --- casa -----------------------------------------------------------------------

def build(seed, br=frozenset()):
    """br: rami completi (0, 1, 2), vedi aggiunte.py. Il caso non cambia con i rami."""
    r = random.Random(seed)
    b = Builder()
    wall = r.choice(WALLS)
    roof = r.choice(ROOFS)
    frame = r.choice(TRIMS)
    door_rgb = r.choice(DOORS)

    W = r.choice([7.0, 8.0, 9.0])
    D = r.choice([5.5, 6.0, 6.5])
    floors = r.choice([1, 2, 2])
    if 0 in br:   # ramo "Più abitanti": un piano in più
        floors += 1
    shape = r.choice(["L", "L", "T", "simple"])
    x0, x1, y0, y1 = -W / 2, W / 2, -D / 2, D / 2

    # corpo principale, colmo lungo X
    top = body(b, x0, y0, x1, y1, floors, wall)
    rise = r.choice([1.8, 2.2, 2.6])
    if shape == "simple" and r.random() < 0.5:
        hip(b, x0, y0, x1, y1, top, rise * 0.75, roof)
    else:
        gable(b, x0, y0, x1, y1, top, rise, wall, roof, True)

    # ala: davanti (L) o sul lato (T), con il timpano verso fuori
    door_x = 0.0
    wing_front = None
    xmin, xmax, front = x0, x1, y0
    if shape == "L":
        side = r.choice([-1, 1])
        ww = round(W * 0.42, 1)
        p = r.choice([2.0, 2.6])
        wx0, wx1 = (x1 - ww, x1) if side > 0 else (x0, x0 + ww)
        wf = r.choice([floors, 1])
        wy0, wy1 = y0 - p, y0 + D * 0.3
        wtop = body(b, wx0, wy0, wx1, wy1, wf, wall)
        # colmo dell'ala sotto la falda principale nel punto dove l'ala finisce,
        # cosi' il suo tetto non buca quello principale
        y_end = wy1 + OVER * 0.6
        main_h = top + rise * (1 - abs(y_end) / (D / 2)) - 0.15
        wrise = min((wx1 - wx0) / 2 * 0.9, main_h - wtop)
        gable(b, wx0, wy0, wx1, wy1, wtop, wrise, wall, roof, False)
        windows_on(b, "-y", wy0, wx0, wx1, wf, frame)
        windows_on(b, "-x" if side < 0 else "+x", wx0 if side < 0 else wx1, wy0, y0, wf, frame)
        door_x = (x0 + wx0) / 2 if side > 0 else (wx1 + x1) / 2
        wing_front = (wx0, wx1)
        front = wy0
    elif shape == "T":
        side = r.choice([-1, 1])
        ww = r.choice([3.2, 3.6])
        wx0, wx1 = (x1 - 0.2, x1 + ww) if side > 0 else (x0 - ww, x0 + 0.2)
        wy0, wy1 = y0 + 0.5, y1 - 0.5
        wtop = body(b, wx0, wy0, wx1, wy1, 1, wall)
        gable(b, wx0, wy0, wx1, wy1, wtop, min(1.6, (wy1 - wy0) / 2), wall, roof, True)
        windows_on(b, "-y", wy0, wx0 + 0.3, wx1 - 0.3, 1, frame)
        door_x = r.choice([-W / 4, W / 4])
        xmin, xmax = min(x0, wx0), max(x1, wx1)
    else:
        door_x = r.choice([-W / 4, 0.0, W / 4]) if floors == 2 else r.choice([-W / 4, W / 4])

    # porta con cornice, gradino e pensilina
    face_box(b, "-y", y0, door_x - 0.7, door_x + 0.7, 0, 0.55, 0, 0.22, BAND)
    face_box(b, "-y", y0, door_x - 0.62, door_x + 0.62, 0, 0.12, BASE, 2.55, frame)
    face_box(b, "-y", y0, door_x - 0.48, door_x + 0.48, 0, 0.16, BASE, 2.42, door_rgb)
    face_box(b, "-y", y0, door_x - 0.95, door_x + 0.95, 0, 1.0, 2.75, 2.92, roof)

    # finestre del corpo principale (davanti saltando la porta e l'ala)
    if wing_front:
        a0, a1 = (x0, wing_front[0]) if wing_front[0] > x0 else (wing_front[1], x1)
        windows_on(b, "-y", y0, a0, a1, floors, frame, avoid=(door_x,))
    else:
        windows_on(b, "-y", y0, x0, x1, floors, frame, avoid=(door_x,))
    windows_on(b, "+y", y1, x0, x1, floors, frame)
    windows_on(b, "-x", x0, y0, y1, floors, frame)
    windows_on(b, "+x", x1, y0, y1, floors, frame)

    # comignolo
    if r.random() < 0.7:
        cx = r.choice([x0 + 1.3, x1 - 1.3])
        b.box(cx - 0.4, 0.6, top, cx + 0.4, 1.4, top + rise + 0.9, CHIMNEY)
        b.box(cx - 0.5, 0.5, top + rise + 0.9, cx + 0.5, 1.5, top + rise + 1.1, BAND)

    # pluviale all'angolo davanti
    gx = x0 + 0.1 if door_x > 0 else x1 - 0.1
    if not wing_front or not (wing_front[0] - 0.2 <= gx <= wing_front[1] + 0.2):
        b.box(gx - 0.08, y0 - 0.2, 0.2, gx + 0.08, y0 - 0.04, top, BAND)

    # cespugli davanti, lontani dalla porta
    for _ in range(r.choice([2, 3, 4])):
        for _try in range(10):
            bx = r.uniform(x0 + 0.5, x1 - 0.5)
            if abs(bx - door_x) > 1.4 and not (wing_front and wing_front[0] - 0.6 < bx < wing_front[1] + 0.6):
                break
        else:
            continue
        rr = r.uniform(0.45, 0.65)
        b.blob(bx, y0 - 0.65, rr * 0.8, rr, r.choice(BUSHES))

    if br:
        import aggiunte
        aggiunte.casa(b, seed, br, {"xmin": xmin, "xmax": xmax, "front": front, "y0": y0, "y1": y1,
                                    "door_x": door_x})
    return b.finish("casa_%d" % seed)


def main(build_fn=None, prefix="casa"):
    """Costruisce ed esporta un GLB per ogni seme. Usato anche dagli altri edifici."""
    build_fn = build_fn or build
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0].rstrip("/\\")
    seeds = [int(s) for s in argv[1].split(",")]
    # terzo argomento facoltativo: maschere dei rami (0 = base, 1..7 = rami completi in bit)
    masks = [int(m) for m in argv[2].split(",")] if len(argv) > 2 else list(range(8))
    for seed in seeds:
        for mask in masks:
            bpy.ops.wm.read_factory_settings(use_empty=True)
            _mats.clear()
            ob = build_fn(seed, frozenset(i for i in range(3) if mask >> i & 1))
            bpy.ops.object.select_all(action="DESELECT")
            ob.select_set(True)
            bpy.context.view_layer.objects.active = ob
            path = "%s/%s_%d%s.glb" % (out, prefix, seed, "_b%d" % mask if mask else "")
            bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                      export_apply=True)
            tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            print("fatto", path, "triangoli", tris)


# importato dagli altri script (negozio.py...) non parte da solo
if __name__ == "__main__":
    main()
