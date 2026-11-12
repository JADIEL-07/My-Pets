"""Construye el dormitorio de My Pets en Blender (escena "Bedroom").

Basado en bedroom_reference.png: paredes moradas con huellas, suelo de madera,
ventana de noche con cortinas, cuadro de la gatita, lámparas con forma de
cabeza de gato, cuatro camas (azul, rosa, naranja y la morada con orejas, que
es la de la mascota) y alfombra con forma de huella.

Unidades: metros del juego. Ejes de Blender: X derecha, +Y hacia la pared del
fondo (en Godot es -Z), Z arriba. La sala mide 6 x 5 x 4 m centrada en el origen.

Uso (desde Blender): exec(open(r".../build_bedroom.py").read())
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(bpy.data.filepath)) if bpy.data.filepath else ""
ROOMS_DIR = r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\blender\rooms"

W, D, H = 6.0, 5.0, 4.0
BACK = D / 2  # y de la pared del fondo

# ----------------------------------------------------------------------------
# Utilidades
# ----------------------------------------------------------------------------
scene = bpy.data.scenes.get("Bedroom") or bpy.data.scenes.new("Bedroom")
bpy.context.window.scene = scene
for ob in list(scene.objects):
    bpy.data.objects.remove(ob)


def mat(name, color, rough=0.8, emit=0.0):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = 0.0
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m


def link(ob, parent=None):
    scene.collection.objects.link(ob)
    if parent:
        ob.parent = parent
    return ob


def smooth(ob, bevel=0.0, sub=0):
    for p in ob.data.polygons:
        p.use_smooth = True
    if bevel:
        b = ob.modifiers.new("Bevel", "BEVEL")
        b.width = bevel
        b.segments = 3
        b.limit_method = "ANGLE"
    if sub:
        s = ob.modifiers.new("Sub", "SUBSURF")
        s.levels = sub
        s.render_levels = sub
    return ob


def box(name, size, loc, material, bevel=0.0, sub=0, parent=None):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    ob = link(bpy.data.objects.new(name, me), parent)
    ob.location = loc
    return smooth(ob, bevel, sub)


def cyl(name, r, depth, loc, material, segs=48, rot=(0, 0, 0), scale=(1, 1, 1), bevel=0.0, parent=None):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=segs, radius1=r, radius2=r, depth=depth)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    ob = link(bpy.data.objects.new(name, me), parent)
    ob.location = loc
    ob.rotation_euler = rot
    ob.scale = scale
    return smooth(ob, bevel)


def paw(name, center, size, material, facing="up", thick=0.01, parent=None):
    """Huella: almohadilla grande + 4 deditos, plana. facing: up / -y / +x / -x."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    parts = [((0.0, -0.12), (0.42, 0.34))]
    for tx, ty, rr in ((-0.36, 0.22, 0.15), (-0.13, 0.4, 0.16), (0.13, 0.4, 0.16), (0.36, 0.22, 0.15)):
        parts.append(((tx, ty), (rr, rr * 1.15)))
    for (px, py), (rx, ry) in parts:
        ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=32, radius1=1, radius2=1, depth=thick / size)
        for v in ret["verts"]:
            v.co = Vector((px + v.co.x * rx, py + v.co.y * ry, v.co.z))
    for v in bm.verts:
        v.co *= size
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    ob = link(bpy.data.objects.new(name, me), parent)
    ob.location = center
    ob.rotation_euler = {"up": (0, 0, 0), "-y": (math.radians(90), 0, math.pi),
                         "+x": (math.radians(90), 0, math.radians(-90)),
                         "-x": (math.radians(90), 0, math.radians(90))}[facing]
    return smooth(ob)


def cat_head(name, center, size, material, depth=0.08, parent=None):
    """Silueta de cabeza de gato (círculo + orejas) extruida, mirando a -Y."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    pts = []
    for i in range(48):
        a = 2 * math.pi * i / 48
        x, z = math.cos(a), math.sin(a) * 0.82
        # orejas: picos hacia arriba a ±50°
        for ear in (math.radians(50), math.radians(130)):
            d = abs((a - ear + math.pi) % (2 * math.pi) - math.pi)
            if d < 0.45:
                k = 1 - d / 0.45
                x, z = x * (1 + 0.45 * k), z * (1 + 0.75 * k)
        pts.append(bm.verts.new((x * size, 0, z * size)))
    f = bm.faces.new(pts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[f])
    for v in [e for e in ext["geom"] if isinstance(e, bmesh.types.BMVert)]:
        v.co.y += depth
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(material)
    ob = link(bpy.data.objects.new(name, me), parent)
    ob.location = center
    return smooth(ob, bevel=0.015)


def empty(name, loc=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    return link(e)


# ----------------------------------------------------------------------------
# Materiales
# ----------------------------------------------------------------------------
M = {
    "wall": mat("Wall", (0.55, 0.38, 0.86)),
    "wall_band": mat("WallBand", (0.72, 0.6, 0.93)),
    "wall_paw": mat("WallPaw", (0.45, 0.28, 0.78)),
    "ceiling": mat("Ceiling", (0.93, 0.86, 0.95)),
    "cove": mat("CoveLight", (1.0, 0.82, 0.62), emit=3.0),
    "wood": mat("Wood", (0.78, 0.48, 0.24), rough=0.45),
    "wood2": mat("Wood2", (0.72, 0.43, 0.21), rough=0.45),
    "wood_dark": mat("WoodDark", (0.55, 0.32, 0.15), rough=0.5),
    "night": mat("NightSky", (0.08, 0.12, 0.42), emit=1.2),
    "trees": mat("Trees", (0.05, 0.22, 0.14), emit=0.4),
    "moon": mat("Moon", (1.0, 0.97, 0.85), emit=6.0),
    "curtain": mat("Curtain", (0.97, 0.93, 0.95)),
    "tie": mat("CurtainTie", (0.5, 0.32, 0.8)),
    "lamp": mat("LampGlow", (1.0, 0.85, 0.6), emit=4.0),
    "lamp_frame": mat("LampFrame", (0.85, 0.55, 0.25)),
    "white": mat("Linen", (0.97, 0.95, 0.98)),
    "rug_out": mat("RugOuter", (0.82, 0.62, 0.92)),
    "rug_in": mat("RugInner", (0.5, 0.3, 0.8)),
    "rug_pad": mat("RugPad", (0.98, 0.9, 0.95)),
}
BEDS = [  # nombre, centro x, ancho, color fuerte, color claro
    ("Blue", -2.3, 1.1, (0.25, 0.4, 0.9), (0.6, 0.72, 1.0)),
    ("Pink", -1.08, 1.1, (0.93, 0.3, 0.6), (1.0, 0.72, 0.85)),
    ("Orange", 0.14, 1.1, (0.95, 0.62, 0.15), (1.0, 0.85, 0.55)),
]
PET_BED_X, PET_BED_W = 1.62, 1.55
BED_LEN = 1.9

root = empty("Bedroom")

# ----------------------------------------------------------------------------
# Sala
# ----------------------------------------------------------------------------
# Suelo de tablones
n = 12
for i in range(n):
    x0 = -W / 2 + i * W / n
    box(f"Plank.{i}", (W / n - 0.012, D, 0.1), (x0 + W / n / 2, 0, -0.05), M["wood" if i % 2 else "wood2"], parent=root)
# Paredes
box("BackWall", (W, 0.2, H), (0, BACK + 0.1, H / 2), M["wall"], parent=root)
box("LeftWall", (0.2, D, H), (-W / 2 - 0.1, 0, H / 2), M["wall"], parent=root)
box("RightWall", (0.2, D, H), (W / 2 + 0.1, 0, H / 2), M["wall"], parent=root)
# Franja clara y zócalo
box("BandBack", (W, 0.04, 0.12), (0, BACK - 0.01, 1.55), M["wall_band"], bevel=0.01, parent=root)
box("BandLeft", (0.04, D, 0.12), (-W / 2 + 0.01, 0, 1.55), M["wall_band"], bevel=0.01, parent=root)
box("BandRight", (0.04, D, 0.12), (W / 2 - 0.01, 0, 1.55), M["wall_band"], bevel=0.01, parent=root)
box("BaseBack", (W, 0.05, 0.14), (0, BACK - 0.02, 0.07), M["wood_dark"], bevel=0.01, parent=root)
box("BaseLeft", (0.05, D, 0.14), (-W / 2 + 0.02, 0, 0.07), M["wood_dark"], bevel=0.01, parent=root)
box("BaseRight", (0.05, D, 0.14), (W / 2 - 0.02, 0, 0.07), M["wood_dark"], bevel=0.01, parent=root)
# Techo con moldura iluminada
box("Ceiling", (W, D, 0.1), (0, 0, H + 0.05), M["ceiling"], parent=root)
box("CoveBack", (W - 0.6, 0.08, 0.06), (0, BACK - 0.35, H - 0.3), M["cove"], parent=root)
box("SoffitBack", (W, 0.4, 0.3), (0, BACK - 0.2, H - 0.15), M["ceiling"], bevel=0.02, parent=root)
for x in (-1.6, 1.6):
    cyl(f"Spot.{x}", 0.09, 0.02, (x, 0.6, H - 0.005), M["lamp"], parent=root)

# Ventana (pared izquierda) con luna y cortinas
WY, WZ, WW, WH = 0.6, 2.1, 1.5, 1.5
gl = box("WindowGlass", (0.02, WW, WH), (-W / 2 + 0.02, WY, WZ), M["night"], parent=root)
box("WindowTrees", (0.015, WW, 0.45), (-W / 2 + 0.035, WY, WZ - WH / 2 + 0.22), M["trees"], bevel=0.05, parent=root)
cyl("Moon", 0.2, 0.02, (-W / 2 + 0.045, WY + 0.35, WZ + 0.35), M["moon"], rot=(0, math.radians(90), 0), parent=root)
for dy in (-WW / 2, 0, WW / 2):
    box(f"FrameV.{dy}", (0.12, 0.08, WH + 0.08), (-W / 2 + 0.06, WY + dy, WZ), M["wood"], bevel=0.015, parent=root)
for dz in (-WH / 2, 0, WH / 2):
    box(f"FrameH.{dz}", (0.12, WW + 0.08, 0.08), (-W / 2 + 0.06, WY, WZ + dz), M["wood"], bevel=0.015, parent=root)
box("Sill", (0.22, WW + 0.3, 0.06), (-W / 2 + 0.11, WY, WZ - WH / 2 - 0.06), M["wood"], bevel=0.015, parent=root)
cyl("CurtainRod", 0.035, WW + 1.3, (-W / 2 + 0.25, WY, WZ + WH / 2 + 0.3), M["wood_dark"], rot=(math.radians(90), 0, 0), parent=root)
for side in (-1, 1):
    cyl(f"RodEnd.{side}", 0.06, 0.08, (-W / 2 + 0.25, WY + side * (WW / 2 + 0.66), WZ + WH / 2 + 0.3), M["wood_dark"],
        rot=(math.radians(90), 0, 0), parent=root)
    # cortina ondulada
    me = bpy.data.meshes.new(f"Curtain.{side}")
    bm = bmesh.new()
    cols, rows, cw, ch = 24, 10, 0.55, WH + 0.75
    vs = [[bm.verts.new((0.04 * math.sin(c / cols * 6 * math.pi), c / cols * cw, -r / rows * ch)) for c in range(cols + 1)]
          for r in range(rows + 1)]
    for r in range(rows):
        for c in range(cols):
            bm.faces.new((vs[r][c], vs[r][c + 1], vs[r + 1][c + 1], vs[r + 1][c]))
    # recogido a media altura
    for r in range(rows + 1):
        t = r / rows
        pinch = math.exp(-((t - 0.62) / 0.2) ** 2) * 0.55
        for c in range(cols + 1):
            v = vs[r][c]
            v.co.y = v.co.y * (1 - pinch)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(M["curtain"])
    cu = link(bpy.data.objects.new(f"Curtain.{side}", me), root)
    cu.location = (-W / 2 + 0.25, WY + side * (WW / 2 + 0.05) + (0 if side > 0 else -cw * 0.45), WZ + WH / 2 + 0.28)
    smooth(cu)
    sol = cu.modifiers.new("Solid", "SOLIDIFY")
    sol.thickness = 0.03
    tie_y = WY + side * (WW / 2 + 0.05 + cw * 0.22)
    cyl(f"CurtainTie.{side}", 0.075, 0.1, (-W / 2 + 0.27, tie_y, WZ - 0.3), M["tie"], rot=(0, 0, 0), scale=(1, 1.4, 1), parent=root)

# Cuadro de la gatita
pic_img = bpy.data.images.load(os.path.join(ROOMS_DIR, "picture_kitten.png"), check_existing=True)
pm = bpy.data.materials.get("PictureKitten") or bpy.data.materials.new("PictureKitten")
pm.use_nodes = True
pnt = pm.node_tree
pb = next(nd for nd in pnt.nodes if nd.type == "BSDF_PRINCIPLED")
tex = next((nd for nd in pnt.nodes if nd.type == "TEX_IMAGE"), None) or pnt.nodes.new("ShaderNodeTexImage")
tex.image = pic_img
pnt.links.new(tex.outputs["Color"], pb.inputs["Base Color"])
pb.inputs["Roughness"].default_value = 0.6
PW, PH, PZ = 2.0, 1.04, 2.75
me = bpy.data.meshes.new("Picture")
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
q = [bm.verts.new((x * PW / 2, 0, z * PH / 2)) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
f = bm.faces.new(q)
for loop, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
    loop[uv].uv = (u, v)
bm.to_mesh(me)
bm.free()
me.materials.append(pm)
pic = link(bpy.data.objects.new("Picture", me), root)
pic.location = (0, BACK - 0.03, PZ)
for nm, sz, lc in (("FrameTop", (PW + 0.16, 0.06, 0.08), (0, BACK - 0.04, PZ + PH / 2 + 0.04)),
                   ("FrameBottom", (PW + 0.16, 0.06, 0.08), (0, BACK - 0.04, PZ - PH / 2 - 0.04)),
                   ("FrameLeft", (0.08, 0.06, PH), (-PW / 2 - 0.04, BACK - 0.04, PZ)),
                   ("FrameRight", (0.08, 0.06, PH), (PW / 2 + 0.04, BACK - 0.04, PZ))):
    box(nm, sz, lc, M["wood"], bevel=0.012, parent=root)

# Lámparas cabeza de gato
for x in (-1.75, 1.75):
    cat_head(f"LampFrame.{x}", (x, BACK - 0.06, 2.7), 0.27, M["lamp_frame"], depth=0.05, parent=root)
    cat_head(f"LampGlow.{x}", (x, BACK - 0.1, 2.7), 0.21, M["lamp"], depth=0.04, parent=root)

# Huellas en las paredes
for i, (x, z, s, r) in enumerate(((-2.4, 2.9, 0.22, -15), (2.55, 3.1, 0.24, 15), (2.25, 2.35, 0.2, -10))):
    p = paw(f"WallPaw.{i}", (x, BACK - 0.012, z), s, M["wall_paw"], facing="-y", parent=root)
    p.rotation_euler.y += math.radians(r)
paw("WallPawR", (W / 2 - 0.012, 0.3, 2.6), 0.24, M["wall_paw"], facing="-x", parent=root)
paw("WallPawL", (-W / 2 + 0.012, -1.4, 2.4), 0.22, M["wall_paw"], facing="+x", parent=root)


# ----------------------------------------------------------------------------
# Camas
# ----------------------------------------------------------------------------
def single_bed(name, cx, w, strong, light):
    ms = mat(f"Bed{name}", strong, rough=0.6)
    ml = mat(f"Bed{name}Light", light)
    y0 = BACK - 0.05 - BED_LEN / 2
    box(f"{name}.Frame", (w, BED_LEN, 0.28), (cx, y0, 0.2), ms, bevel=0.05, parent=root)
    for dx in (-w / 2 + 0.1, w / 2 - 0.1):
        for dy in (-BED_LEN / 2 + 0.1, BED_LEN / 2 - 0.1):
            box(f"{name}.Leg", (0.09, 0.09, 0.1), (cx + dx, y0 + dy, 0.05), M["wood_dark"], bevel=0.01, parent=root)
    box(f"{name}.Mattress", (w - 0.1, BED_LEN - 0.12, 0.2), (cx, y0 - 0.02, 0.43), M["white"], bevel=0.06, parent=root)
    # cabecero en arco
    hb = cyl(f"{name}.Headboard", w / 2, 0.14, (cx, BACK - 0.08, 0.75), ms, rot=(math.radians(90), 0, 0),
             scale=(1, 0.75, 1), bevel=0.04, parent=root)
    box(f"{name}.HeadPost", (w, 0.14, 0.55), (cx, BACK - 0.08, 0.4), ms, bevel=0.04, parent=root)
    # almohada con huella
    box(f"{name}.Pillow", (w * 0.62, 0.38, 0.16), (cx, BACK - 0.38, 0.6), M["white"], bevel=0.07, parent=root)
    paw(f"{name}.PillowPaw", (cx, BACK - 0.58, 0.6), 0.12, ms, facing="-y", parent=root)
    # manta con dobladillo y huellas
    by = y0 - 0.25
    box(f"{name}.Blanket", (w - 0.04, BED_LEN - 0.62, 0.22), (cx, by, 0.44), ms, bevel=0.06, parent=root)
    box(f"{name}.BlanketFold", (w - 0.02, 0.14, 0.23), (cx, by + (BED_LEN - 0.62) / 2, 0.45), M["white"], bevel=0.05,
        parent=root)
    for i, (px, py) in enumerate(((0, 0.15), (-w * 0.28, -0.25), (w * 0.28, -0.25), (0, -0.55))):
        paw(f"{name}.BlanketPaw.{i}", (cx + px, by + py, 0.556), 0.11 if i else 0.15, ml, parent=root)


for name, cx, w, s, l in BEDS:
    single_bed(name, cx, w, s, l)

# Cama de la mascota: sofá redondo con orejas de gato
pm_s = mat("BedPurple", (0.56, 0.3, 0.86), rough=0.6)
pm_l = mat("BedPurpleLight", (0.9, 0.82, 0.98), rough=0.7)
py0 = BACK - 0.05 - BED_LEN / 2
base = cyl("PetBed.Base", 1.0, 0.3, (PET_BED_X, py0, 0.17), pm_l, segs=64, scale=(PET_BED_W / 2, BED_LEN / 2, 1),
           bevel=0.08, parent=root)
cyl("PetBed.Plinth", 1.0, 0.06, (PET_BED_X, py0, 0.03), pm_s, segs=64, scale=(PET_BED_W / 2 + 0.03, BED_LEN / 2 + 0.03, 1),
    bevel=0.02, parent=root)
box("PetBed.Mattress", (PET_BED_W - 0.18, BED_LEN - 0.25, 0.16), (PET_BED_X, py0 - 0.02, 0.4), M["white"], bevel=0.07,
    parent=root)
# respaldo: media rosca alrededor del fondo
me = bpy.data.meshes.new("PetBed.Back")
bm = bmesh.new()
U, V = 48, 16
rows = []
for i in range(U + 1):
    a = math.pi * i / U  # de 0 (derecha) a pi (izquierda), por detrás
    row = []
    for j in range(V):
        b = 2 * math.pi * j / V
        r = 0.13 + 0.0 * math.cos(b)
        cx = math.cos(a) * (PET_BED_W / 2 - 0.05) + math.cos(a) * r * math.cos(b)
        cy = math.sin(a) * (BED_LEN / 2 - 0.05) * 0.85 + math.sin(a) * r * math.cos(b)
        hz = 0.55 + 0.35 * math.sin(a) ** 0.6
        cz = 0.3 + hz * 0.5 + (hz * 0.5) * math.sin(b)
        row.append(bm.verts.new((PET_BED_X + cx, py0 + cy + 0.12, cz)))
    rows.append(row)
for i in range(U):
    for j in range(V):
        bm.faces.new((rows[i][j], rows[i + 1][j], rows[i + 1][(j + 1) % V], rows[i][(j + 1) % V]))
for end in (rows[0], rows[U]):
    bm.faces.new(end)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(me)
bm.free()
me.materials.append(pm_l)
smooth(link(bpy.data.objects.new("PetBed.Back", me), root), sub=1)
# orejas del respaldo
for side in (-1, 1):
    me = bpy.data.meshes.new(f"PetBed.Ear.{side}")
    bm = bmesh.new()
    ret = bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.24, radius2=0.0, depth=0.42)
    bmesh.ops.scale(bm, vec=(1, 0.45, 1), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(pm_l)
    ear = link(bpy.data.objects.new(f"PetBed.Ear.{side}", me), root)
    ear.location = (PET_BED_X + side * 0.55, BACK - 0.2, 1.38)
    ear.rotation_euler = (0, side * math.radians(18), math.radians(45))
    smooth(ear, bevel=0.03, sub=1)
    me = bpy.data.meshes.new(f"PetBed.EarIn.{side}")
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=4, radius1=0.14, radius2=0.0, depth=0.26)
    bmesh.ops.scale(bm, vec=(1, 0.3, 1), verts=bm.verts)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(pm_s)
    ein = link(bpy.data.objects.new(f"PetBed.EarIn.{side}", me), root)
    ein.location = (PET_BED_X + side * 0.55, BACK - 0.27, 1.33)
    ein.rotation_euler = (0, side * math.radians(18), math.radians(45))
    smooth(ein, sub=1)
# almohada y manta (manta normal, cuando no está durmiendo)
box("PetBed.Pillow", (0.7, 0.34, 0.18), (PET_BED_X, BACK - 0.45, 0.58), pm_s, bevel=0.08, parent=root)
paw("PetBed.PillowPaw", (PET_BED_X, BACK - 0.63, 0.58), 0.12, pm_l, facing="-y", parent=root)
box("PetBed.Blanket", (PET_BED_W - 0.14, 1.0, 0.16), (PET_BED_X, py0 - 0.42, 0.43), pm_s, bevel=0.06, parent=root)
for i, (px, py) in enumerate(((-0.35, -0.2), (0.35, -0.2), (0, -0.55), (-0.2, 0.15), (0.3, 0.2))):
    paw(f"PetBed.BlanketPaw.{i}", (PET_BED_X + px, py0 - 0.42 + py, 0.513), 0.12, pm_l, parent=root)

# ----------------------------------------------------------------------------
# Alfombra huella
# ----------------------------------------------------------------------------
RUG = Vector((0.0, -0.85, 0.0))
cyl("Rug.Outer", 1.0, 0.025, RUG + Vector((0, 0, 0.012)), M["rug_out"], segs=64, scale=(1.75, 1.15, 1), bevel=0.01,
    parent=root)
cyl("Rug.Inner", 1.0, 0.03, RUG + Vector((0, 0, 0.015)), M["rug_in"], segs=64, scale=(1.55, 0.98, 1), parent=root)
cyl("Rug.Pad", 1.0, 0.035, RUG + Vector((0, -0.3, 0.018)), M["rug_pad"], segs=64, scale=(0.7, 0.42, 1), parent=root)
for i, (tx, ty) in enumerate(((-1.05, 0.12), (-0.38, 0.55), (0.38, 0.55), (1.05, 0.12))):
    cyl(f"Rug.Toe.{i}", 1.0, 0.035, RUG + Vector((tx, ty, 0.018)), M["rug_pad"], segs=48, scale=(0.3, 0.2, 1), parent=root)

print("Dormitorio construido:", len([o for o in scene.objects]), "objetos")
