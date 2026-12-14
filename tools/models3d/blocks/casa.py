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
import sys

import bpy  # prima di bmesh: con il modulo bpy, bmesh arriva solo dopo
import bmesh
from mathutils import Matrix, Vector

# --- tavolozza: colori "normali", niente neon -------------------------------
WALLS = [(0.93, 0.89, 0.80), (0.96, 0.94, 0.90), (0.86, 0.72, 0.55), (0.80, 0.86, 0.90),
         (0.92, 0.80, 0.62), (0.78, 0.84, 0.72), (0.90, 0.75, 0.70)]
ROOFS = [(0.70, 0.30, 0.22), (0.45, 0.28, 0.22), (0.35, 0.38, 0.45), (0.55, 0.22, 0.20),
         (0.30, 0.32, 0.36)]
TRIMS = [(0.98, 0.98, 0.97), (0.42, 0.30, 0.22), (0.30, 0.33, 0.38)]
DOORS = [(0.50, 0.30, 0.18), (0.25, 0.40, 0.55), (0.60, 0.20, 0.18), (0.30, 0.45, 0.30)]
GLASS = (0.55, 0.72, 0.85)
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

def gable_roof(b, x0, y0, x1, y1, z, rise, over, rgb, ridge_x=True):
    """Tetto a due falde. ridge_x: colmo parallelo a X."""
    x0 -= over; x1 += over; y0 -= over; y1 += over
    t = 0.12  # spessore della falda
    if ridge_x:
        ym = (y0 + y1) / 2
        for ya, yb in ((y0, ym), (y1, ym)):
            b.poly([(x0, ya, z), (x1, ya, z), (x0, yb, z + rise), (x1, yb, z + rise),
                    (x0, ya, z + t), (x1, ya, z + t), (x0, yb, z + rise + t), (x1, yb, z + rise + t)], rgb)
    else:
        xm = (x0 + x1) / 2
        for xa, xb in ((x0, xm), (x1, xm)):
            b.poly([(xa, y0, z), (xa, y1, z), (xb, y0, z + rise), (xb, y1, z + rise),
                    (xa, y0, z + t), (xa, y1, z + t), (xb, y0, z + rise + t), (xb, y1, z + rise + t)], rgb)


def gable_wall(b, x0, y0, x1, y1, z, rise, rgb, ridge_x=True):
    """Triangoli di muro sotto le falde (timpani)."""
    if ridge_x:
        ym = (y0 + y1) / 2
        b.poly([(x0, y0, z), (x0, y1, z), (x0, ym, z + rise),
                (x1, y0, z), (x1, y1, z), (x1, ym, z + rise)], rgb)
    else:
        xm = (x0 + x1) / 2
        b.poly([(x0, y0, z), (x1, y0, z), (xm, y0, z + rise),
                (x0, y1, z), (x1, y1, z), (xm, y1, z + rise)], rgb)


def hip_roof(b, x0, y0, x1, y1, z, rise, over, rgb):
    """Tetto a padiglione (4 falde)."""
    x0 -= over; x1 += over; y0 -= over; y1 += over
    inset = min(x1 - x0, y1 - y0) / 2
    cx0, cx1 = x0 + inset, x1 - inset
    cy0, cy1 = y0 + inset, y1 - inset
    if cx1 - cx0 < 0.01:
        cx0 = cx1 = (x0 + x1) / 2
    if cy1 - cy0 < 0.01:
        cy0 = cy1 = (y0 + y1) / 2
    b.poly([(x0, y0, z), (x1, y0, z), (x0, y1, z), (x1, y1, z),
            (cx0, cy0, z + rise), (cx1, cy0, z + rise), (cx0, cy1, z + rise), (cx1, cy1, z + rise)], rgb)


def flat_roof(b, x0, y0, x1, y1, z, rgb, trim):
    b.box(x0 - 0.1, y0 - 0.1, z, x1 + 0.1, y1 + 0.1, z + 0.15, trim)
    b.box(x0 + 0.1, y0 + 0.1, z + 0.15, x1 - 0.1, y1 - 0.1, z + 0.2, rgb)


def window(b, cx, cz, face, x_or_y, w, h, trim):
    """Finestra su una faccia: cornice + vetro sporgenti di poco.
    face: '-y', '+y', '-x', '+x'; x_or_y = coordinata del muro."""
    d, f = 0.06, 0.08  # sporgenza, spessore cornice
    if face in ("-y", "+y"):
        s = -1 if face == "-y" else 1
        y = x_or_y
        b.box(cx - w / 2 - f, y, cz - h / 2 - f, cx + w / 2 + f, y + s * d, cz + h / 2 + f, trim)
        b.box(cx - w / 2, y, cz - h / 2, cx + w / 2, y + s * (d + 0.02), cz + h / 2, GLASS)
    else:
        s = -1 if face == "-x" else 1
        x = x_or_y
        b.box(x, cx - w / 2 - f, cz - h / 2 - f, x + s * d, cx + w / 2 + f, cz + h / 2 + f, trim)
        b.box(x, cx - w / 2, cz - h / 2, x + s * (d + 0.02), cx + w / 2, cz + h / 2, GLASS)


def windows_row(b, a0, a1, cz, face, wall, n, w, h, trim, skip=None):
    for i in range(n):
        c = a0 + (a1 - a0) * (i + 0.5) / n
        if skip is not None and abs(c - skip) < w:
            continue
        window(b, c, cz, face, wall, w, h, trim)


# --- casa -----------------------------------------------------------------------

def build(seed):
    r = random.Random(seed)
    b = Builder()
    wall = r.choice(WALLS)
    roof = r.choice(ROOFS)
    trim = r.choice(TRIMS)
    door = r.choice(DOORS)

    W = r.choice([6.0, 7.0, 8.0])          # larghezza (X)
    D = r.choice([5.5, 6.0, 7.0])          # profondita' (Y)
    floors = r.choice([1, 2, 2])
    fh = 2.8                               # altezza di un piano
    H = floors * fh
    roof_type = r.choice(["gable", "gable", "hip", "flat"])
    x0, x1, y0, y1 = -W / 2, W / 2, -D / 2, D / 2

    # zoccolo e corpo
    b.box(x0 - 0.1, y0 - 0.1, 0, x1 + 0.1, y1 + 0.1, 0.3, PLINTH)
    b.box(x0, y0, 0.3, x1, y1, H + 0.3, wall)
    top = H + 0.3
    # fascia tra i piani
    if floors == 2 and r.random() < 0.6:
        b.box(x0 - 0.05, y0 - 0.05, fh + 0.25, x1 + 0.05, y1 + 0.05, fh + 0.4, trim)

    # porta sul davanti (-Y), con gradino e pensilina
    dx = r.choice([-W / 4, 0.0, W / 4]) if floors == 2 else r.choice([-W / 4, W / 4])
    b.box(dx - 0.7, y0 - 0.5, 0, dx + 0.7, y0, 0.18, PLINTH)
    b.box(dx - 0.55, y0 - 0.02, 0.3, dx + 0.55, y0 - 0.08, 2.4, trim)
    b.box(dx - 0.45, y0 - 0.02, 0.3, dx + 0.45, y0 - 0.12, 2.3, door)
    porch = r.random() < 0.5
    if porch:
        b.box(dx - 1.0, y0 - 1.3, 2.6, dx + 1.0, y0, 2.75, roof)
        for px in (dx - 0.9, dx + 0.9):
            b.box(px - 0.08, y0 - 1.2, 0.18, px + 0.08, y0 - 1.04, 2.6, trim)
    else:
        b.box(dx - 0.8, y0 - 0.6, 2.55, dx + 0.8, y0, 2.68, trim)

    # finestre: piano terra sul davanti saltando la porta, poi tutti i lati
    nf = 3 if W >= 7 else 2
    ns = 2 if D >= 6 else 1
    ww, wh = 1.0, 1.2
    for fl in range(floors):
        cz = 0.3 + fl * fh + 1.5
        windows_row(b, x0, x1, cz, "-y", y0, nf, ww, wh, trim, skip=dx if fl == 0 else None)
        windows_row(b, x0, x1, cz, "+y", y1, nf, ww, wh, trim)
        windows_row(b, y0, y1, cz, "-x", x0, ns, ww, wh, trim)
        windows_row(b, y0, y1, cz, "+x", x1, ns, ww, wh, trim)

    # tetto
    rise = r.choice([1.6, 2.0, 2.4])
    ridge_x = r.random() < 0.6
    if roof_type == "gable":
        gable_wall(b, x0, y0, x1, y1, top, rise, wall, ridge_x)
        gable_roof(b, x0, y0, x1, y1, top, rise, 0.35, roof, ridge_x)
    elif roof_type == "hip":
        hip_roof(b, x0, y0, x1, y1, top, rise * 0.8, 0.35, roof)
    else:
        flat_roof(b, x0, y0, x1, y1, top, roof, trim)

    # comignolo
    if roof_type != "flat" and r.random() < 0.7:
        cx = r.choice([x0 + 1.2, x1 - 1.2])
        cy = r.choice([y0 + 1.5, y1 - 1.5]) if ridge_x else 0.0
        b.box(cx - 0.35, cy - 0.35, top, cx + 0.35, cy + 0.35, top + rise + 0.8, CHIMNEY)
        b.box(cx - 0.45, cy - 0.45, top + rise + 0.8, cx + 0.45, cy + 0.45, top + rise + 0.95, PLINTH)

    # garage di lato (un piano, tetto piatto)
    if r.random() < 0.5:
        side = r.choice([-1, 1])
        gw = 3.2
        gx0 = x1 if side > 0 else x0 - gw
        gx1 = gx0 + gw
        gy0, gy1 = y0 + 0.4, y0 + 0.4 + min(D - 0.4, 5.5)
        b.box(gx0 - 0.05 * side, gy0 - 0.1, 0, gx1, gy1 + 0.1, 0.3, PLINTH)
        b.box(gx0, gy0, 0.3, gx1, gy1, 2.9, wall)
        b.box(gx0 - 0.1, gy0 - 0.2, 2.9, gx1 + 0.1, gy1 + 0.1, 3.05, trim)
        b.box(gx0 + 0.4, gy0 - 0.06, 0.3, gx1 - 0.4, gy0, 2.4, (0.85, 0.85, 0.85))
        for k in range(4):  # righe della serranda
            z = 0.7 + k * 0.45
            b.box(gx0 + 0.4, gy0 - 0.09, z, gx1 - 0.4, gy0 - 0.06, z + 0.05, (0.7, 0.7, 0.7))

    return b.finish("casa_%d" % seed)


def main():
    argv = sys.argv[sys.argv.index("--") + 1:]
    out = argv[0].rstrip("/\\")
    seeds = [int(s) for s in argv[1].split(",")]
    for seed in seeds:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        _mats.clear()
        ob = build(seed)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        path = "%s/casa_%d.glb" % (out, seed)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_apply=True)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        print("fatto", path, "triangoli", tris)


main()
