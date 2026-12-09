"""Prepara un mueble generado con Hunyuan3D para el juego.

Uso (Blender en segundo plano):
    blender -b --python prep_ai_prop.py -- <entrada.glb> <salida.glb> <alto_m> [<archivo.blend>]

Centra el modelo, lo apoya en el suelo (z = 0), lo escala a 'alto_m' metros,
quita el aspecto metálico que pone Hunyuan y lo exporta. El frente del modelo
(la vista de la imagen de referencia) queda hacia -Y en Blender = +Z en Godot.
"""
import sys
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, dst, height = args[0], args[1], float(args[2])
blend = args[3] if len(args) > 3 else None

bpy.ops.wm.read_homefile(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
meshes = [o for o in bpy.context.scene.objects if o.type == 'MESH']
bpy.ops.object.select_all(action='DESELECT')
for o in meshes:
    o.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
obj = bpy.context.view_layer.objects.active
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

pts = [obj.matrix_world @ v.co for v in obj.data.vertices]
lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
s = height / (hi.z - lo.z)
center = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
for v in obj.data.vertices:
    v.co = (v.co - center) * s
obj.location = (0, 0, 0)
for m in obj.data.materials:
    b = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if b:
        b.inputs['Metallic'].default_value = 0.0
        b.inputs['Roughness'].default_value = 0.4
dims = obj.dimensions
print(f"PREP {obj.name} medidas={dims.x:.3f} x {dims.y:.3f} x {dims.z:.3f}")
bpy.ops.export_scene.gltf(filepath=dst, use_selection=False)
if blend:
    for img in bpy.data.images:
        if img.has_data and not img.packed_file:
            img.pack()
    bpy.ops.wm.save_as_mainfile(filepath=blend)
