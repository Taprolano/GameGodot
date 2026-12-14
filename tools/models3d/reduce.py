"""Riduce un modello TRELLIS.2: decimazione, nuove UV e colore ricotto (bake) dal modello pieno.

Uso: blender -b -P tools/models3d/reduce.py -- in.glb out.glb triangoli lato_texture [taglia]
Con "taglia" toglie la piattaforma sotto l'edificio (la piu' bassa superficie piana grande),
cosi' l'edificio poggia sul terreno del gioco. Per parco, campo solare, porto e piazza si usa
"rasa": tiene la superficie (prato, acqua, selciato) e toglie solo lo spessore sotto.
"""
import bpy, sys, os, bmesh, collections
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[-5:]
mode = args[4] if len(args) > 4 else ""
cut = mode in ("taglia", "rasa")
src, out, target, texres = args[0], args[1], int(args[2]), int(args[3])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
hi=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
bpy.context.view_layer.objects.active=hi; hi.select_set(True)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
hi.select_set(False)
if cut:
    me=hi.data
    zs=[v.co.z for v in me.vertices]; z0,z1=min(zs),max(zs); H=z1-z0
    xs=[v.co.x for v in me.vertices]; ys=[v.co.y for v in me.vertices]
    W, D = max(xs)-min(xs), max(ys)-min(ys)
    area=collections.Counter(); ext={}
    for p in me.polygons:
        if p.normal.z>0.95:
            k=(p.center.z-z0)/H*100 // 0.5 * 0.5
            area[k]+=p.area
            e=ext.setdefault(k,[9,-9,9,-9])
            e[0]=min(e[0],p.center.x); e[1]=max(e[1],p.center.x); e[2]=min(e[2],p.center.y); e[3]=max(e[3],p.center.y)
    # una piattaforma vera arriva ai bordi della pianta, sta in basso e ha una certa superficie
    limit = 12 if mode == "taglia" else 60
    low=[k for k,v in area.items() if k<limit and v>0.05*W*D
         and ext[k][1]-ext[k][0]>0.85*W and ext[k][3]-ext[k][2]>0.85*D]
    top=min(low) if low else None
    if top is None:
        print("piattaforma non trovata: modello lasciato intero")
        cut=False
    # taglia: via tutta la piattaforma; rasa: tiene la superficie (prato, acqua, selciato)
    # e toglie solo lo spessore sotto, cosi' il lotto resta raso a terra
if cut:
    zc=z0+(top+1.0)/100*H if mode=="taglia" else z0+(top-0.5)/100*H
    bm=bmesh.new(); bm.from_mesh(me)
    dead=[f for f in bm.faces if all(v.co.z<zc for v in f.verts)]
    bmesh.ops.delete(bm, geom=dead, context='FACES')
    loose=[v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context='VERTS')
    bm.to_mesh(me); bm.free()
    print("taglio a", round(top,1), "% dell'altezza, facce tolte", len(dead))
# make low copy
lo=hi.copy(); lo.data=hi.data.copy(); bpy.context.collection.objects.link(lo); lo.name="low"
bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active=lo; lo.select_set(True)
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.mesh.remove_doubles(threshold=0.0005); bpy.ops.object.mode_set(mode='OBJECT')
n=len(lo.data.polygons)
m=lo.modifiers.new("d",'DECIMATE'); m.ratio=target/n; m.use_collapse_triangulate=True
bpy.ops.object.modifier_apply(modifier="d")
for p in lo.data.polygons: p.use_smooth=False
while lo.data.uv_layers: lo.data.uv_layers.remove(lo.data.uv_layers[0])
lo.data.uv_layers.new(name="UV")
bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
bpy.ops.object.mode_set(mode='OBJECT')
img=bpy.data.images.new("bake", texres, texres)
mat=bpy.data.materials.new("lowmat"); mat.use_nodes=True
nt=mat.node_tree; tex=nt.nodes.new('ShaderNodeTexImage'); tex.image=img
bsdf=nt.nodes['Principled BSDF']; nt.links.new(tex.outputs['Color'], bsdf.inputs['Base Color'])
bsdf.inputs['Roughness'].default_value=0.8
nt.nodes.active=tex
lo.data.materials.clear(); lo.data.materials.append(mat)
sc=bpy.context.scene; sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=1
bk=sc.render.bake; bk.use_selected_to_active=True; bk.cage_extrusion=0.01; bk.max_ray_distance=0.05; bk.margin=4
bk.use_pass_direct=False; bk.use_pass_indirect=False; bk.use_pass_color=True
bpy.ops.object.select_all(action='DESELECT'); hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active=lo
bpy.ops.object.bake(type='DIFFUSE')
img.pack()
bpy.data.objects.remove(hi)
print("faces", n, "->", len(lo.data.polygons))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_image_format='JPEG', export_jpeg_quality=88, use_selection=False)
print("size", os.path.getsize(out))
