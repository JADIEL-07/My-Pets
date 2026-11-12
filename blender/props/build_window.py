"""Ventana de madera con cortinas azules de huellas (referencia: window_reference.png).

Escena "Prop_Window". Unidades: metros del juego. Construida mirando hacia -Y
(el cristal en el plano XZ); en Godot se gira para colocarla en una pared.
Origen: centro del cristal, sobre la superficie de la pared.
Exporta a assets/models/props/window.glb.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

OUT = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\assets\models\props\window.glb"
WW, WH = 1.4, 1.3  # hueco de la ventana (ancho, alto)

scene = bpy.data.scenes.get("Prop_Window") or bpy.data.scenes.new("Prop_Window")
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


WOOD = mat("WinWood", (0.85, 0.5, 0.22), 0.45)
WOOD_D = mat("WinWoodDark", (0.72, 0.4, 0.16), 0.5)
SKY = mat("WinSky", (0.45, 0.75, 1.0), 0.9, emit=0.8)
CLOUD = mat("WinCloud", (1.0, 1.0, 1.0), 0.9, emit=0.8)
TREE = mat("WinTree", (0.3, 0.68, 0.25), 0.9, emit=0.4)
TREE2 = mat("WinTree2", (0.2, 0.55, 0.2), 0.9, emit=0.35)
CURTAIN = mat("WinCurtain", (0.3, 0.55, 0.95), 0.8)
CPAW = mat("WinCurtainPaw", (0.8, 0.88, 1.0), 0.8)

root = bpy.data.objects.new("Window", None)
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


def box(name, size, loc, material, bevel=0.015):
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


def blob(name, loc, radii, material, sub=2):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=12, radius=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * radii[0], v.co.y * radii[1], v.co.z * radii[2]))
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = loc
    return finish(ob, material)


def paw(name, center, size, rot):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    parts = [((0.0, -0.12), (0.42, 0.34))]
    parts += [((tx, ty), (rr, rr * 1.15)) for tx, ty, rr in
              ((-0.36, 0.22, 0.15), (-0.13, 0.4, 0.16), (0.13, 0.4, 0.16), (0.36, 0.22, 0.15))]
    for (px, py), (rx, ry) in parts:
        ret = bmesh.ops.create_circle(bm, cap_ends=True, segments=24, radius=1)
        for v in ret["verts"]:
            v.co = Vector((px + v.co.x * rx, py + v.co.y * ry, 0)) * size
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    ob.location = center
    ob.rotation_euler = rot
    return finish(ob, CPAW)


# --- Paisaje: dibujo plano detrás del cristal (window_view.png) ------------
BACK = 0.03
view = bpy.data.images.load(os.path.join(os.path.dirname(OUT).replace("assets\\models\\props", "blender\\props"), "window_view.png"), check_existing=True) if False else bpy.data.images.load(r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\blender\props\window_view.png", check_existing=True)
vm = bpy.data.materials.get("WinView") or bpy.data.materials.new("WinView")
vm.use_nodes = True
nt = vm.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
tex.image = view
nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
bsdf.inputs["Emission Strength"].default_value = 0.6
me = bpy.data.meshes.new("View")
bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")
q = [bm.verts.new((x * WW / 2, BACK, z * WH / 2)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
f = bm.faces.new(q[::-1])
for loop in f.loops:
    loop[uvl].uv = ((loop.vert.co.x / WW) + 0.5, (loop.vert.co.z / WH) + 0.5)
bm.to_mesh(me)
bm.free()
finish(bpy.data.objects.new("View", me), vm)

# --- Marco de madera --------------------------------------------------------
F = 0.1  # ancho del marco
D = 0.1  # profundidad
box("FrameTop", (WW + 2 * F, D, F), (0, 0, WH / 2 + F / 2), WOOD)
box("FrameBottom", (WW + 2 * F, D, F), (0, 0, -WH / 2 - F / 2), WOOD)
box("FrameLeft", (F, D, WH), (-WW / 2 - F / 2, 0, 0), WOOD)
box("FrameRight", (F, D, WH), (WW / 2 + F / 2, 0, 0), WOOD)
box("MullionV", (0.06, D * 0.8, WH), (0, 0.01, 0), WOOD)
box("MullionH", (WW, D * 0.8, 0.06), (0, 0.01, 0.05), WOOD)
box("Sill", (WW + 2 * F + 0.16, 0.2, 0.07), (0, -0.07, -WH / 2 - F - 0.03), WOOD_D, bevel=0.02)

# --- Barra y cortinas -------------------------------------------------------
ROD_Z = WH / 2 + F + 0.12
ROD_L = WW + 2 * F + 0.7
me = bpy.data.meshes.new("Rod")
bm = bmesh.new()
bmesh.ops.create_cone(bm, cap_ends=True, segments=24, radius1=0.035, radius2=0.035, depth=ROD_L)
bm.to_mesh(me)
bm.free()
rod = bpy.data.objects.new("Rod", me)
rod.location = (0, -0.3, ROD_Z)
rod.rotation_euler = (0, math.radians(90), 0)
finish(rod, WOOD_D)
for side in (-1, 1):
    blob(f"RodEnd.{side}", (side * ROD_L / 2, -0.3, ROD_Z), (0.07, 0.07, 0.07), WOOD)

CW = 0.5  # ancho de cada cortina recogida
CH = WH + F + 0.3  # largo
TIE_Z = -0.1
for side in (-1, 1):
    cx = side * (WW / 2 + F - 0.08)
    me = bpy.data.meshes.new(f"Curtain.{side}")
    bm = bmesh.new()
    cols, rows = 28, 24
    grid = []
    for r in range(rows + 1):
        t = r / rows
        z = ROD_Z - 0.02 - t * CH
        # recogida en el lazo, más ancha arriba y abajo
        pinch = math.exp(-((z - TIE_Z) / 0.22) ** 2) * 0.55
        flare = 0.15 * max(0.0, (TIE_Z - z) / (TIE_Z - (ROD_Z - CH)))
        w = CW * (1 - pinch + flare)
        row = []
        for c in range(cols + 1):
            u = c / cols
            x = cx + side * (u - 0.5) * w
            y = -0.32 - 0.04 * math.sin(u * 8 * math.pi) * (1 - pinch * 0.6) - 0.06 * pinch
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for r in range(rows):
        for c in range(cols):
            bm.faces.new((grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]))
    bm.to_mesh(me)
    bm.free()
    cu = bpy.data.objects.new(f"Curtain.{side}", me)
    finish(cu, CURTAIN, sub=1).modifiers.new("Solid", "SOLIDIFY").thickness = 0.025
    # anillas de la barra
    for k in range(5):
        blob(f"Ring.{side}.{k}", (cx + side * (k / 4 - 0.5) * CW, -0.3, ROD_Z - 0.02), (0.04, 0.025, 0.045), CURTAIN)
    # lazo
    blob(f"Tie.{side}", (cx, -0.38, TIE_Z), (CW * 0.3, 0.07, 0.07), CURTAIN)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
for ob in scene.objects:
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, use_active_scene=True,
                          export_apply=True, export_skins=False, export_animations=False)
print("Ventana exportada:", OUT)
