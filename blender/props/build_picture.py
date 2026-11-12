"""Cuadro con marco naranja y lámina de huella con estrellas (referencia: picture_reference.png).

Escena "Prop_Picture". Unidades: metros del juego. Mira hacia -Y; el origen es
el centro de la parte de atrás (se apoya en la pared).
Exporta a assets/models/props/picture.glb.
"""
import os

import bmesh
import bpy
from mathutils import Vector

OUT = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\assets\models\props\picture.glb"
ART = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\blender\props\picture_art.png"
AW, AH = 0.8, 0.6  # lámina
F = 0.11  # ancho del marco
DEPTH = 0.06

scene = bpy.data.scenes.get("Prop_Picture") or bpy.data.scenes.new("Prop_Picture")
bpy.context.window.scene = scene
for ob in list(scene.objects):
    bpy.data.objects.remove(ob)

frame_mat = bpy.data.materials.get("PicFrame") or bpy.data.materials.new("PicFrame")
frame_mat.use_nodes = True
b = next(n for n in frame_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
b.inputs["Base Color"].default_value = (0.95, 0.5, 0.12, 1)
b.inputs["Roughness"].default_value = 0.45
b.inputs["Metallic"].default_value = 0.0

art_mat = bpy.data.materials.get("PicArt") or bpy.data.materials.new("PicArt")
art_mat.use_nodes = True
nt = art_mat.node_tree
b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
tex.image = bpy.data.images.load(ART, check_existing=True)
nt.links.new(tex.outputs["Color"], b.inputs["Base Color"])
b.inputs["Roughness"].default_value = 0.8

root = bpy.data.objects.new("Picture", None)
scene.collection.objects.link(root)


def add(ob, material, bevel=0.0):
    ob.data.materials.append(material)
    scene.collection.objects.link(ob)
    ob.parent = root
    for p in ob.data.polygons:
        p.use_smooth = True
    if bevel:
        m = ob.modifiers.new("Bevel", "BEVEL")
        m.width, m.segments, m.limit_method = bevel, 4, "ANGLE"
    return ob


# Marco: caja con un hueco rectangular (bmesh, luego bisel redondeado)
me = bpy.data.meshes.new("Frame")
bm = bmesh.new()
ow, oh = AW / 2 + F, AH / 2 + F
iw, ih = AW / 2, AH / 2
outer = [(-ow, -oh), (ow, -oh), (ow, oh), (-ow, oh)]
inner = [(-iw, -ih), (iw, -ih), (iw, ih), (-iw, ih)]
rings = []
for y, pts in ((0.0, outer), (-DEPTH, outer), (-DEPTH, inner), (-DEPTH * 0.4, inner)):
    rings.append([bm.verts.new((x, y, z)) for x, z in pts])
for a, c in zip(rings[:-1], rings[1:]):
    for i in range(4):
        bm.faces.new((a[i], a[(i + 1) % 4], c[(i + 1) % 4], c[i]))
bm.faces.new(rings[0][::-1])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(me)
bm.free()
add(bpy.data.objects.new("Frame", me), frame_mat, bevel=0.025)

# Lámina
me = bpy.data.meshes.new("Art")
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
y = -DEPTH * 0.4 - 0.002
q = [bm.verts.new((x * iw, y, z * ih)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
f = bm.faces.new(q[::-1])
for loop in f.loops:
    loop[uv].uv = (loop.vert.co.x / AW + 0.5, loop.vert.co.z / AH + 0.5)
bm.to_mesh(me)
bm.free()
add(bpy.data.objects.new("Art", me), art_mat)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
for ob in scene.objects:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, use_active_scene=True,
                          export_apply=True, export_skins=False, export_animations=False)
print("Cuadro exportado:", OUT)
