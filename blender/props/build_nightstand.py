"""Mesita de noche con lámpara de huella (referencia: lamp_reference.png).

Escena "Prop_Nightstand". Unidades: metros del juego, mira hacia -Y, origen en
el suelo. La pantalla de la lámpara es emisiva; en Godot se le añade una luz.
Empty "LampLight": dónde va la luz en el juego.
Exporta a assets/models/props/nightstand.glb.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

OUT = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\assets\models\props\nightstand.glb"

scene = bpy.data.scenes.get("Prop_Nightstand") or bpy.data.scenes.new("Prop_Nightstand")
bpy.context.window.scene = scene
for ob in list(scene.objects):
    bpy.data.objects.remove(ob)


def mat(name, color, rough=0.6, emit=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0.0
    b.inputs["Emission Color"].default_value = (*color, 1)
    b.inputs["Emission Strength"].default_value = emit
    return m


WOOD = mat("BedWood", (0.85, 0.5, 0.22), 0.45)
WOOD_D = mat("BedWoodDark", (0.72, 0.4, 0.16), 0.5)
SHADE = mat("LampShade", (1.0, 0.9, 0.62), 0.7, emit=1.5)
SHADE_RIM = mat("LampRim", (1.0, 0.78, 0.35), 0.6, emit=0.6)
PAW = mat("LampPaw", (0.98, 0.65, 0.2), 0.6, emit=0.8)
KNOB = mat("Knob", (0.95, 0.75, 0.3), 0.4)

root = bpy.data.objects.new("Nightstand", None)
scene.collection.objects.link(root)


def finish(ob, material, bevel=0.0, sub=0):
    ob.data.materials.append(material)
    scene.collection.objects.link(ob)
    ob.parent = root
    for p in ob.data.polygons:
        p.use_smooth = True
    if bevel:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 3, "ANGLE"
    if sub:
        s = ob.modifiers.new("Sub", "SUBSURF")
        s.levels = s.render_levels = sub
    return ob


def box(name, size, loc, material, bevel=0.02):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return finish(ob, material, bevel)


def cone(name, r1, r2, depth, loc, material, segs=48, bevel=0.0, open_ends=False):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=not open_ends, segments=segs, radius1=r1, radius2=r2, depth=depth)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return finish(ob, material, bevel)


def sphere(name, r, loc, material):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=r)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return finish(ob, material)


# --- Mesita -----------------------------------------------------------------
TW, TD, TH = 0.6, 0.5, 0.6
box("Top", (TW + 0.04, TD + 0.04, 0.05), (0, 0, TH - 0.025), WOOD, bevel=0.015)
box("Body", (TW, TD, TH - 0.15), (0, 0, 0.1 + (TH - 0.15) / 2), WOOD_D, bevel=0.015)
box("Drawer", (TW - 0.08, 0.02, 0.2), (0, -TD / 2 - 0.005, 0.38), WOOD, bevel=0.012)
sphere("DrawerKnob", 0.025, (0, -TD / 2 - 0.035, 0.38), KNOB)
for x in (-TW / 2 + 0.05, TW / 2 - 0.05):
    for y in (-TD / 2 + 0.05, TD / 2 - 0.05):
        box(f"Leg.{x:+.2f}{y:+.2f}", (0.06, 0.06, 0.12), (x, y, 0.06), WOOD, bevel=0.012)

# --- Lámpara ----------------------------------------------------------------
Z0 = TH
cone("LampBase", 0.13, 0.12, 0.05, (0, 0, Z0 + 0.025), WOOD, bevel=0.015)
cone("LampBase2", 0.07, 0.06, 0.04, (0, 0, Z0 + 0.07), WOOD_D, bevel=0.01)
cone("LampStem", 0.025, 0.025, 0.24, (0, 0, Z0 + 0.2), WOOD, segs=24)
SH_Z, SH_H, SH_R1, SH_R2 = Z0 + 0.42, 0.26, 0.21, 0.13
shade = cone("Shade", SH_R1, SH_R2, SH_H, (0, 0, SH_Z), SHADE, segs=64, open_ends=True)
shade.modifiers.new("Solid", "SOLIDIFY").thickness = 0.008
for nm, r, z in (("RimBottom", SH_R1 + 0.006, SH_Z - SH_H / 2), ("RimTop", SH_R2 + 0.006, SH_Z + SH_H / 2)):
    me = bpy.data.meshes.new(nm)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=False, segments=64, radius1=r, radius2=r, depth=0.025)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(nm, me)
    ob.location = (0, 0, z)
    finish(ob, SHADE_RIM).modifiers.new("Solid", "SOLIDIFY").thickness = 0.01

# Huella en la pantalla, siguiendo la inclinación del cono
slope = math.atan2(SH_R1 - SH_R2, SH_H)
pr = (SH_R1 + SH_R2) / 2 + 0.006
me = bpy.data.meshes.new("ShadePaw")
bm = bmesh.new()
parts = [((0.0, -0.12), (0.42, 0.34))]
parts += [((tx, ty), (rr, rr * 1.15)) for tx, ty, rr in
          ((-0.36, 0.22, 0.15), (-0.13, 0.4, 0.16), (0.13, 0.4, 0.16), (0.36, 0.22, 0.15))]
for (px, py), (rx, ry) in parts:
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=1, radius2=1, depth=0.03)
    for v in ret["verts"]:
        v.co = Vector((px + v.co.x * rx, py + v.co.y * ry, v.co.z)) * 0.17
bm.to_mesh(me)
bm.free()
paw = bpy.data.objects.new("ShadePaw", me)
paw.location = (0, -pr, SH_Z)
paw.rotation_euler = (math.radians(90) - slope, 0, 0)
finish(paw, PAW)

# Cordón con bolita
cord_x = SH_R1 * 0.75
cone("Cord", 0.004, 0.004, 0.16, (cord_x, -SH_R1 * 0.5, SH_Z - SH_H / 2 - 0.08), KNOB, segs=8)
sphere("CordBead", 0.022, (cord_x, -SH_R1 * 0.5, SH_Z - SH_H / 2 - 0.17), KNOB)

e = bpy.data.objects.new("LampLight", None)
e.location = (0, 0, SH_Z)
scene.collection.objects.link(e)
e.parent = root

os.makedirs(os.path.dirname(OUT), exist_ok=True)
for ob in scene.objects:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, use_active_scene=True,
                          export_apply=True, export_skins=False, export_animations=False)
print("Mesita exportada:", OUT)
