"""Cama de madera con manta azul de huellas (referencia: bed_reference.png).

Escena "Prop_Bed" en Blender. Unidades: metros del juego. Mira hacia -Y
(el cabecero queda en +Y, contra la pared). Origen en el suelo, en el centro.
Exporta a assets/models/props/bed.glb.

Además del modelo deja dos empties para la jugabilidad:
  POI    -> punto donde se acercará la cámara
  Sleep  -> dónde se acuesta la mascota (cabeza hacia la almohada)
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

OUT = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\assets\models\props\bed.glb"

W, L = 1.4, 2.0  # ancho y largo (exterior)
MATT_TOP = 0.6

scene = bpy.data.scenes.get("Prop_Bed") or bpy.data.scenes.new("Prop_Bed")
bpy.context.window.scene = scene
for ob in list(scene.objects):
    bpy.data.objects.remove(ob)


def mat(name, color, rough=0.6):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0.0
    return m


WOOD = mat("BedWood", (0.85, 0.5, 0.22), 0.45)
WOOD_D = mat("BedWoodDark", (0.72, 0.4, 0.16), 0.5)
WHITE = mat("BedSheet", (0.93, 0.93, 1.0), 0.8)
BLUE = mat("BedBlanket", (0.2, 0.42, 0.95), 0.75)
PAW = mat("BedPaw", (0.68, 0.8, 1.0), 0.75)

root = bpy.data.objects.new("Bed", None)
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


def box(name, size, loc, material, bevel=0.03, sub=0):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return finish(ob, material, bevel, sub)


def sphere(name, r, loc, material):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=32, v_segments=16, radius=r)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return finish(ob, material)


def arched_panel(name, width, base_z, height, arch, thick, y, material):
    """Tabla con el borde superior en arco."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    n = 32
    front, back = [], []
    for i in range(n + 1):
        x = -width / 2 + width * i / n
        top = base_z + height + arch * math.cos(math.pi * (x / width))
        for lst, yy in ((front, y - thick / 2), (back, y + thick / 2)):
            lst.append((bm.verts.new((x, yy, base_z)), bm.verts.new((x, yy, top))))
    for lst, flip in ((front, False), (back, True)):
        for i in range(n):
            q = (lst[i][0], lst[i + 1][0], lst[i + 1][1], lst[i][1])
            bm.faces.new(q[::-1] if flip else q)
    for i in range(n):
        bm.faces.new((front[i][1], front[i + 1][1], back[i + 1][1], back[i][1]))
        bm.faces.new((front[i][0], back[i][0], back[i + 1][0], front[i + 1][0]))
    for i in (0, n):
        bm.faces.new((front[i][0], front[i][1], back[i][1], back[i][0]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return finish(bpy.data.objects.new(name, me), material, bevel=0.02)


def paw(name, center, size, normal_tilt=(0, 0, 0)):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    parts = [((0.0, -0.12), (0.42, 0.34))]
    parts += [((tx, ty), (rr, rr * 1.15)) for tx, ty, rr in
              ((-0.36, 0.22, 0.15), (-0.13, 0.4, 0.16), (0.13, 0.4, 0.16), (0.36, 0.22, 0.15))]
    for (px, py), (rx, ry) in parts:
        ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=1, radius2=1, depth=0.006 / size)
        for v in ret["verts"]:
            v.co = Vector((px + v.co.x * rx, py + v.co.y * ry, v.co.z)) * size
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = center
    ob.rotation_euler = normal_tilt
    return finish(ob, PAW)


# --- Estructura de madera ---------------------------------------------------
P = 0.16  # grosor de los postes
hx, hy = W / 2 - P / 2, L / 2 - P / 2
for name, x, y, h in (("PostHL", -hx, hy, 1.25), ("PostHR", hx, hy, 1.25),
                      ("PostFL", -hx, -hy, 0.78), ("PostFR", hx, -hy, 0.78)):
    box(name, (P, P, h), (x, y, h / 2), WOOD, bevel=0.025)
    box(name + "Cap", (P + 0.03, P + 0.03, 0.05), (x, y, h + 0.02), WOOD_D, bevel=0.015)
    sphere(name + "Ball", 0.11, (x, y, h + 0.13), WOOD)
arched_panel("Headboard", W - 2 * P + 0.02, 0.35, 0.62, 0.1, 0.07, hy, WOOD)
arched_panel("Footboard", W - 2 * P + 0.02, 0.2, 0.32, 0.05, 0.07, -hy, WOOD)
for side in (-1, 1):
    box(f"Rail{side}", (0.07, L - 2 * P + 0.02, 0.16), (side * hx, 0, 0.3), WOOD_D, bevel=0.02)

# --- Colchón, sábana y almohada --------------------------------------------
IW, IL = W - 2 * P, L - 2 * P
box("Mattress", (IW, IL, 0.2), (0, 0, MATT_TOP - 0.1), WHITE, bevel=0.06)
box("Pillow", (IW * 0.82, 0.42, 0.26), (0, hy - P / 2 - 0.26, MATT_TOP + 0.12), BLUE, bevel=0.1, sub=2)
paw("PillowPaw", (0, hy - P / 2 - 0.47, MATT_TOP + 0.13), 0.2, (math.radians(75), 0, 0))

# --- Manta azul con dobladillo blanco y huellas -----------------------------
BL_LEN = IL * 0.68
BL_Y = -IL / 2 + BL_LEN / 2 - 0.01
blanket = box("Blanket", (IW + 0.06, BL_LEN, 0.06), (0, BL_Y, MATT_TOP + 0.02), BLUE, bevel=0.025)
# faldones laterales y de los pies
for side in (-1, 1):
    box(f"BlanketSide{side}", (0.03, BL_LEN, 0.24), (side * (IW / 2 + 0.03), BL_Y, MATT_TOP - 0.1), BLUE, bevel=0.012)
box("BlanketFoot", (IW + 0.06, 0.03, 0.24), (0, -IL / 2 - 0.02, MATT_TOP - 0.1), BLUE, bevel=0.012)
box("SheetFold", (IW + 0.07, 0.14, 0.075), (0, BL_Y + BL_LEN / 2 + 0.05, MATT_TOP + 0.025), WHITE, bevel=0.03)
for i, (px, py, s) in enumerate(((-0.28, 0.3, 0.17), (0.28, 0.3, 0.16), (0.0, -0.02, 0.19), (-0.3, -0.33, 0.16),
                                 (0.3, -0.33, 0.17))):
    paw(f"BlanketPaw.{i}", (px, BL_Y + py, MATT_TOP + 0.054), s)
for side in (-1, 1):
    paw(f"SidePaw{side}", (side * (IW / 2 + 0.047), BL_Y, MATT_TOP - 0.09), 0.15,
        (math.radians(90), 0, math.radians(90 * side)))

# --- Empties de jugabilidad -------------------------------------------------
for name, loc in (("POI", (0, -0.2, MATT_TOP + 0.3)), ("Sleep", (0, 0, MATT_TOP))):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    e.empty_display_size = 0.15
    scene.collection.objects.link(e)
    e.parent = root

# --- Exportar ---------------------------------------------------------------
os.makedirs(os.path.dirname(OUT), exist_ok=True)
for ob in scene.objects:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, use_active_scene=True,
                          export_apply=True, export_skins=False, export_animations=False)
print("Cama exportada:", OUT)

