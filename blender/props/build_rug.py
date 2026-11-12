"""Alfombra ovalada azul con aro y huella (referencia: rug_reference.png).

Escena "Prop_Rug". Unidades: metros del juego. Origen en el suelo, en el centro.
El dibujo (aro y huella) va pintado en rug_art.png, no en 3D.
Exporta a assets/models/props/rug.glb.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

OUT = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\assets\models\props\rug.glb"
ART = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\blender\props\rug_art.png"
RX, RY, T = 1.3, 0.65, 0.035  # semiejes y grosor

scene = bpy.data.scenes.get("Prop_Rug") or bpy.data.scenes.new("Prop_Rug")
bpy.context.window.scene = scene
for ob in list(scene.objects):
    bpy.data.objects.remove(ob)

m = bpy.data.materials.get("RugArt") or bpy.data.materials.new("RugArt")
m.use_nodes = True
nt = m.node_tree
b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
tex.image = bpy.data.images.load(ART, check_existing=True)
nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.95
b.inputs["Metallic"].default_value = 0.0

me = bpy.data.meshes.new("Rug")
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
N = 96
top = [bm.verts.new((RX * math.cos(2 * math.pi * i / N), RY * math.sin(2 * math.pi * i / N), T)) for i in range(N)]
bot = [bm.verts.new((v.co.x * 1.02, v.co.y * 1.02, 0.0)) for v in top]
ctop = bm.verts.new((0, 0, T))
for i in range(N):
    bm.faces.new((ctop, top[i], top[(i + 1) % N]))
    bm.faces.new((top[i], bot[i], bot[(i + 1) % N], top[(i + 1) % N]))
bm.faces.new(bot[::-1])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
for f in bm.faces:
    for loop in f.loops:
        co = loop.vert.co
        loop[uv].uv = (co.x / (2 * RX) * 0.98 + 0.5, co.y / (2 * RY) * 0.98 + 0.5)
bm.to_mesh(me)
bm.free()
me.materials.append(m)
ob = bpy.data.objects.new("Rug", me)
scene.collection.objects.link(ob)
for p in me.polygons:
    p.use_smooth = True
bev = ob.modifiers.new("Bevel", "BEVEL")
bev.width, bev.segments, bev.limit_method = 0.015, 3, "ANGLE"

os.makedirs(os.path.dirname(OUT), exist_ok=True)
ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, use_active_scene=True,
                          export_apply=True, export_skins=False, export_animations=False)
print("Alfombra exportada:", OUT)
