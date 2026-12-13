"""Riduce un modello TRELLIS.2: decimazione, nuove UV e colore ricotto (bake) dal modello pieno.

Uso: blender -b -P tools/models3d/reduce.py -- in.glb out.glb triangoli lato_texture
"""
import bpy, sys, os
src, out, target, texres = sys.argv[-4], sys.argv[-3], int(sys.argv[-2]), int(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
hi=[o for o in bpy.context.scene.objects if o.type=='MESH'][0]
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
