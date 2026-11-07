"""Genera la gata atigrada base de My Pets (referencia: cat_reference.png).

Uso (desde la raíz del proyecto):
    blender -b -P blender/pets/build_cat.py              # crea .blend y .glb
    blender -b -P blender/pets/build_cat.py -- --render  # además renderiza una vista previa

Resultado:
    blender/pets/cat.blend         -> archivo editable
    assets/models/pets/cat.glb     -> modelo para Godot

El pelaje (rayas, pecho/hocico/patas blancos, orejas rosas) se pinta en
colores de vértice, así que se exporta a glTF sin necesidad de hornear texturas.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
BLEND_OUT = os.path.join(HERE, "cat.blend")
GLB_OUT = os.path.join(ROOT, "assets", "models", "pets", "cat.glb")
PREVIEW_OUT = os.path.join(HERE, "cat_preview.png")
TEXTURES_DIR = os.path.join(ROOT, "assets", "textures", "pets")
TEXTURE_SIZE = 2048  # resolución del pelaje horneado

TARGET_FACES = 14000  # detalle medio, sigue siendo ligero para celular

# Colores del pelaje (espacio lineal)
TAN = (0.42, 0.22, 0.10)
TAN_BACK = (0.26, 0.13, 0.06)  # lomo un poco más oscuro
DARK = (0.03, 0.017, 0.01)
WHITE = (0.88, 0.85, 0.79)
PINK = (0.85, 0.38, 0.35)


# ----------------------------------------------------------------------------
# Utilidades
# ----------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def sphere(name, loc, scale, segments=32):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return obj


def cylinder(name, loc, radius, depth, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=radius, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    return obj


def cone(name, loc, r1, depth, rot):
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=r1, radius2=0.004, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    return obj


# Puntos de la cola (base -> punta). La malla y los huesos usan los mismos,
# así cada hueso dobla exactamente su tramo de cola.
TAIL_PTS = [
    (0, 0.24, 0.30), (0, 0.33, 0.35), (0, 0.40, 0.43), (0, 0.44, 0.53),
    (0, 0.43, 0.62), (-0.015, 0.39, 0.69), (-0.04, 0.32, 0.72),
]
TAIL_RADII = [1.0, 0.97, 1.0, 1.05, 1.12, 1.15, 0.9]  # esponjosa cerca de la punta
TAIL_BONES = [f"Tail.{i + 1}" for i in range(len(TAIL_PTS) - 1)]


def tail(name):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    spline = curve.splines.new("BEZIER")
    pts = TAIL_PTS
    spline.bezier_points.add(len(pts) - 1)
    for bp, p in zip(spline.bezier_points, pts):
        bp.co = p
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    for bp, r in zip(spline.bezier_points, TAIL_RADII):
        bp.radius = r
    curve.bevel_depth = 0.034
    curve.bevel_resolution = 4
    curve.use_fill_caps = True
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def make_material(name, color, roughness=0.6, use_vertex_color=False, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    if use_vertex_color:
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        mat.node_tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


# ----------------------------------------------------------------------------
# Cuerpo (todas las piezas se fusionan en una sola malla orgánica)
# ----------------------------------------------------------------------------
# Una metaball aislada de radio R produce una superficie de ~0.574 R
META_SURFACE = 0.574


def metaball_body():
    """Torso, cuello y patas como metaballs: se funden en una forma orgánica
    continua (muslos, codos, tobillos) en vez de piezas sueltas."""
    mb = bpy.data.metaballs.new("BodyMeta")
    mb.resolution = 0.006
    obj = bpy.data.objects.new("BodyMeta", mb)
    bpy.context.collection.objects.link(obj)

    def blob(co, radii, stiffness=2.0):
        """radii: radios de la superficie deseada (x, y, z) en metros."""
        r = max(radii) / META_SURFACE
        e = mb.elements.new()
        e.type = "ELLIPSOID"
        e.co = co
        e.radius = r
        e.size_x, e.size_y, e.size_z = (radii[0] / max(radii), radii[1] / max(radii), radii[2] / max(radii))
        e.stiffness = stiffness

    # Torso: pecho alto, cintura y cadera redondeada
    blob((0, -0.12, 0.30), (0.105, 0.11, 0.125))
    blob((0, 0.03, 0.285), (0.10, 0.13, 0.105))
    blob((0, 0.18, 0.28), (0.105, 0.10, 0.11))
    # Cuello que sube hacia la cabeza
    blob((0, -0.20, 0.38), (0.08, 0.08, 0.09))
    for s in (-1, 1):
        # Pata delantera: hombro -> codo -> muñeca -> pata
        x = s * 0.075
        blob((x, -0.13, 0.22), (0.055, 0.06, 0.07))
        blob((x, -0.14, 0.14), (0.04, 0.042, 0.05))
        blob((x, -0.145, 0.075), (0.036, 0.038, 0.04))
        blob((x, -0.155, 0.028), (0.042, 0.052, 0.028))
        # Pata trasera: muslo -> corvejón hacia atrás -> pata
        x = s * 0.08
        blob((x, 0.19, 0.215), (0.052, 0.068, 0.078))
        blob((x, 0.228, 0.115), (0.036, 0.038, 0.045))
        blob((x, 0.22, 0.065), (0.033, 0.035, 0.038))
        blob((x, 0.205, 0.028), (0.042, 0.052, 0.028))

    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


def build_body():
    parts = [metaball_body()]
    # Cabeza grande estilo chibi
    parts.append(sphere("Head", (0, -0.30, 0.53), (0.165, 0.15, 0.145)))
    for s in (-1, 1):
        parts.append(sphere(f"Cheek{s}", (s * 0.095, -0.36, 0.48), (0.085, 0.075, 0.07)))
    parts.append(sphere("Muzzle", (0, -0.425, 0.475), (0.065, 0.045, 0.045)))
    for s in (-1, 1):  # almohadillas de los bigotes
        parts.append(sphere(f"WhiskerPad{s}", (s * 0.028, -0.44, 0.468), (0.038, 0.03, 0.032)))
    parts.append(sphere("Chin", (0, -0.425, 0.442), (0.035, 0.03, 0.025)))
    # Orejas: triángulos anchos y planos (no conos delgados)
    for s in (-1, 1):
        ear = cone(f"Ear{s}", (s * 0.088, -0.275, 0.685), 0.06, 0.10, (-0.2, s * 0.28, 0))
        ear.scale = (1, 0.5, 1)
        parts.append(ear)
    # Deditos al frente de cada pata
    for s in (-1, 1):
        for x, y in ((s * 0.075, -0.155), (s * 0.08, 0.205)):
            for t in (-1, 0, 1):
                parts.append(sphere(f"Toe{s}{y}{t}", (x + t * 0.022, y - 0.042, 0.02), (0.018, 0.02, 0.019), 16))
    parts.append(tail("Tail"))
    # Mechones de pelo en las mejillas (como en la referencia)
    for s in (-1, 1):
        for dz, tilt, length in ((0.02, 0.25, 0.05), (-0.02, -0.25, 0.045)):
            parts.append(cone(f"CheekTuft{s}{dz}", (s * 0.17, -0.34, 0.47 + dz), 0.028, length,
                              (0, s * (math.pi / 2 - 0.35), tilt * s)))

    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = "CatBody"

    # Remesh para unir las piezas en una superficie continua
    remesh = body.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = 0.0045
    bpy.ops.object.modifier_apply(modifier=remesh.name)
    smooth = body.modifiers.new("Smooth", "CORRECTIVE_SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = 8
    smooth.use_only_smooth = True
    bpy.ops.object.modifier_apply(modifier=smooth.name)

    # Copia densa (cientos de miles de caras) para pintar y hornear el pelaje
    hi = body.copy()
    hi.data = body.data.copy()
    hi.name = "CatBodyHigh"
    bpy.context.collection.objects.link(hi)

    # Reducir a low-poly
    dec = body.modifiers.new("Decimate", "DECIMATE")
    # Decimate cuenta triángulos; el remesh deja quads (2 triángulos cada uno)
    dec.ratio = min(1.0, TARGET_FACES / max(1, 2 * len(body.data.polygons)))
    bpy.ops.object.modifier_apply(modifier=dec.name)
    body.data.name = "CatBody"
    body.data.validate()
    bpy.ops.object.shade_smooth()
    return body, hi


def head_stripes(x, y, z):
    """Dibujo atigrado de la cabeza: la "M" de la frente, líneas que salen de
    los ojos hacia las mejillas y líneas verticales en la nuca."""
    ax = abs(x)
    hy = y + 0.30  # negativo hacia la cara, positivo hacia la nuca
    if hy >= 0.03:
        # Nuca: líneas verticales que bajan hacia el cuello
        return math.sin(ax * 85 + 0.6 + math.sin(z * 30) * 0.4)
    if z > 0.56 and ax < 0.10:
        # Frente: líneas finas que forman la "M", abriéndose al subir
        return math.sin(ax * 125 + 1.4 - (z - 0.56) * 25)
    # Lados: líneas que salen del rabillo del ojo y se curvan hacia atrás
    return math.sin((z + hy * 0.45) * 115 + 0.8)


def fur_color(p):
    x, y, z = p
    ax = abs(x)

    # Rayas atigradas según la zona
    skull = (x / 0.165) ** 2 + ((y + 0.30) / 0.15) ** 2 + ((z - 0.53) / 0.145) ** 2
    is_head = z > 0.40 and (y < -0.17 or skull < 1.35)
    if is_head:
        stripe = head_stripes(x, y, z)
    elif y > 0.30 and z > 0.28:  # cola: anillos
        stripe = math.sin((z + y) * 48)
    elif z < 0.22:  # patas: bandas horizontales
        stripe = math.sin(z * 70)
    else:  # torso: rayas verticales onduladas
        stripe = math.sin(y * 48 + math.sin(z * 16) * 1.8 + ax * 8)
    # Borde irregular, como mechones de pelo, y rayas nítidas
    stripe += noise.noise(Vector((x, y, z)) * 55.0) * 0.35
    if is_head:  # en la cabeza las líneas son más finas
        dark = smoothstep(0.5, 0.68, stripe) * 0.9
    else:
        dark = smoothstep(0.28, 0.48, stripe) * 0.92
    base = mix(TAN, TAN_BACK, smoothstep(0.25, 0.40, z) * smoothstep(0.12, 0.0, ax))
    color = mix(base, DARK, dark)

    # Zonas blancas
    white = 0.0
    # Pecho y vientre
    if y < -0.05:
        white = max(white, smoothstep(0.12, 0.06, ax) * smoothstep(0.47, 0.40, z) * smoothstep(-0.02, -0.12, y))
    white = max(white, smoothstep(0.17, 0.12, z) * smoothstep(0.10, 0.04, ax) * smoothstep(0.25, 0.15, y))
    # Hocico, mejillas bajas y mentón
    d_muzzle = (Vector((x, y, z)) - Vector((0, -0.42, 0.47))).length
    white = max(white, smoothstep(0.12, 0.07, d_muzzle) * smoothstep(0.56, 0.50, z))
    # Franja blanca entre los ojos
    white = max(white, smoothstep(0.035, 0.015, ax) * smoothstep(0.62, 0.55, z) * smoothstep(-0.36, -0.42, y))
    # Patas (las delanteras más altas, como en la referencia)
    paw_top = 0.13 if y < 0.05 else 0.09
    if z < 0.22:
        white = max(white, smoothstep(paw_top + 0.02, paw_top - 0.02, z))
    # Punta de la cola
    d_tip = (Vector((x, y, z)) - Vector((-0.04, 0.32, 0.72))).length
    white = max(white, smoothstep(0.07, 0.04, d_tip))
    # Borde blanco nítido pero irregular, como pelo y no como degradado
    white += noise.noise(Vector((x, y, z)) * 70.0) * 0.22
    white = smoothstep(0.38, 0.62, white)
    color = mix(color, WHITE, white)

    # Interior rosa de las orejas (cara frontal)
    skull = (x / 0.165) ** 2 + ((y + 0.30) / 0.15) ** 2 + ((z - 0.53) / 0.145) ** 2
    if skull > 1.08 and z > 0.64 and y < -0.27:
        # Línea central de la oreja (se inclina hacia afuera al subir)
        center_x = 0.088 + (z - 0.685) * 0.29
        half_width = max(0.0, 0.05 * (0.775 - z) / 0.13)  # se angosta hacia la punta
        edge = abs(ax - center_x) / max(half_width, 1e-4)
        inner = (smoothstep(1.09, 1.17, skull)          # lejos de la base (no toca el cráneo)
                 * smoothstep(-0.275, -0.29, y)          # solo la cara frontal
                 * smoothstep(0.75, 0.5, edge))          # deja un borde de pelo alrededor
        color = mix(color, PINK, inner * 0.9)
    return color


def bake_fur(low, hi):
    """Hornea el pelaje de la malla densa en texturas para la malla ligera:
    color (rayas nítidas) y normales (relieve de mechones de pelo)."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4
    bake = scene.render.bake
    bake.use_selected_to_active = True
    bake.cage_extrusion = 0.012
    bake.margin = 16

    # UVs de la malla ligera
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = low
    low.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")

    color_img = bpy.data.images.new("CatFurColor", TEXTURE_SIZE, TEXTURE_SIZE)
    normal_img = bpy.data.images.new("CatFurNormal", TEXTURE_SIZE, TEXTURE_SIZE)
    normal_img.colorspace_settings.name = "Non-Color"

    # Material final: textura de color + mapa de normales
    mat = bpy.data.materials.new("Fur")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.85
    color_node = nodes.new("ShaderNodeTexImage")
    color_node.image = color_img
    normal_node = nodes.new("ShaderNodeTexImage")
    normal_node.image = normal_img
    normal_map = nodes.new("ShaderNodeNormalMap")
    links.new(color_node.outputs["Color"], bsdf.inputs["Base Color"])
    links.new(normal_node.outputs["Color"], normal_map.inputs["Color"])
    links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])
    low.data.materials.append(mat)

    def run_bake(target_node, bake_type, **kwargs):
        nodes.active = target_node
        bpy.ops.object.select_all(action="DESELECT")
        hi.select_set(True)
        low.select_set(True)
        bpy.context.view_layer.objects.active = low
        bpy.ops.object.bake(type=bake_type, **kwargs)

    # 1) Color: rayas y manchas tal cual están pintadas en la malla densa
    run_bake(color_node, "DIFFUSE", pass_filter={"COLOR"})

    # 2) Normales: relieve fino de mechones sobre la malla densa
    fur = bpy.data.textures.new("FurStrands", "CLOUDS")
    fur.noise_scale = 0.008
    fur.noise_depth = 2
    disp = hi.modifiers.new("FurDisplace", "DISPLACE")
    disp.texture = fur
    disp.texture_coords = "LOCAL"
    disp.strength = 0.0022
    run_bake(normal_node, "NORMAL", normal_space="TANGENT")

    os.makedirs(TEXTURES_DIR, exist_ok=True)
    for img, name in ((color_img, "cat_fur_color.png"), (normal_img, "cat_fur_normal.png")):
        img.filepath_raw = os.path.join(TEXTURES_DIR, name)
        img.file_format = "PNG"
        img.save()

    bpy.data.objects.remove(hi, do_unlink=True)
    scene.render.engine = "BLENDER_EEVEE"


def paint_fur(body):
    mesh = body.data
    attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    mesh.color_attributes.active_color = attr
    for v in mesh.vertices:
        p = body.matrix_world @ v.co
        c = fur_color(p)
        # Grano fino de pelo: variación sutil de brillo
        grain = 1.0 + noise.noise(Vector((p.x * 320, p.y * 320, p.z * 110))) * 0.14
        attr.data[v.index].color = (c[0] * grain, c[1] * grain, c[2] * grain, 1.0)
    body.data.materials.append(make_material("Fur", TAN, roughness=0.85, use_vertex_color=True))


# ----------------------------------------------------------------------------
# Ojos y nariz (piezas separadas para que se puedan animar)
# ----------------------------------------------------------------------------
def build_face():
    iris = make_material("Iris", (0.38, 0.52, 0.50), roughness=0.15)
    pupil = make_material("Pupil", (0.01, 0.01, 0.012), roughness=0.1)
    shine = make_material("Shine", (1, 1, 1), emission=3.0)
    nose_mat = make_material("Nose", (0.75, 0.33, 0.30), roughness=0.4)
    parts = {"Head": [], "Eye.L": [], "Eye.R": [], "Lid.L": [], "Lid.R": []}
    lid_mat = make_material("Eyelid", (0.27, 0.14, 0.06), roughness=0.9)
    lash_mat = make_material("Lash", (0.02, 0.012, 0.008), roughness=0.6)
    for s in (-1, 1):
        side = "Eye.L" if s < 0 else "Eye.R"
        eye = sphere(f"Eye{'L' if s < 0 else 'R'}", (s * 0.068, -0.404, 0.556), (0.05, 0.032, 0.054), 40)
        eye.data.materials.append(iris)
        pup = sphere(f"Pupil{'L' if s < 0 else 'R'}", (s * 0.068, -0.428, 0.554), (0.034, 0.012, 0.039), 32)
        pup.data.materials.append(pupil)
        hi = sphere(f"Shine{'L' if s < 0 else 'R'}", (s * 0.068 + 0.015, -0.438, 0.575), (0.011, 0.004, 0.011), 16)
        hi.data.materials.append(shine)
        parts[side] += [eye, pup, hi]
        center = Vector((s * 0.068, -0.404, 0.556))
        parts["Lid." + side[-1]] += [eyelid(f"Lid{side[-1]}", center, lid_mat),
                                     lash(f"Lash{side[-1]}", center, lash_mat)]
    nose = sphere("Nose", (0, -0.468, 0.497), (0.017, 0.011, 0.011), 16)
    nose.data.materials.append(nose_mat)
    parts["Head"].append(nose)
    for objs in parts.values():
        for p in objs:
            bpy.context.view_layer.objects.active = p
            bpy.ops.object.shade_smooth()
    parts["Head"].append(build_whiskers())
    return parts


# Tamaño del párpado: apenas más grande que el ojo. Al cerrarse, el ojo también
# se aplana hacia adentro, así la pupila y el brillo no atraviesan el párpado.
LID_RADII = (0.054, 0.035, 0.058)


def eyelid(name, center, mat):
    """Mitad frontal de un elipsoide que cubre el ojo cuando se cierra."""
    obj = sphere(name, center, LID_RADII, 32)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.2], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.append(mat)
    return obj


def lash(name, center, mat):
    """Línea oscura en forma de "∪" sobre el párpado cerrado."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.0018
    curve.bevel_resolution = 2
    sp = curve.splines.new("BEZIER")
    ts = (-1.0, -0.5, 0.0, 0.5, 1.0)
    sp.bezier_points.add(len(ts) - 1)
    rx, ry, rz = LID_RADII
    for bp, t in zip(sp.bezier_points, ts):
        lx = t * 0.046
        lz = -0.003 - 0.008 * (1 - t * t)
        ly = -ry * math.sqrt(max(0.0, 1 - (lx / rx) ** 2 - (lz / rz) ** 2)) - 0.0012
        bp.co = center + Vector((lx, ly, lz))
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    obj.data.materials.append(mat)
    return obj


def build_whiskers():
    """Tres bigotes por lado, curvos y delgados."""
    curve = bpy.data.curves.new("Whiskers", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.0024  # lo bastante gruesos para no pixelarse en el celular
    curve.bevel_resolution = 1
    for s in (-1, 1):
        for dz, spread in ((0.012, 0.03), (0.0, 0.0), (-0.012, -0.035)):
            sp = curve.splines.new("BEZIER")
            sp.bezier_points.add(2)
            pts = [
                (s * 0.05, -0.456, 0.472 + dz),  # raíz dentro de la almohadilla
                (s * 0.14, -0.478, 0.478 + dz + spread * 0.6),  # por delante de la mejilla
                (s * 0.25, -0.455, 0.47 + dz + spread * 1.6),  # la punta pasa el borde de la cara
            ]
            for bp, co in zip(sp.bezier_points, pts):
                bp.co = co
                bp.handle_left_type = bp.handle_right_type = "AUTO"
            sp.bezier_points[-1].radius = 0.3  # más finos en la punta
    obj = bpy.data.objects.new("Whiskers", curve)
    bpy.context.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    obj.data.materials.append(make_material("Whisker", (0.95, 0.94, 0.92), roughness=0.4))
    return obj


# ----------------------------------------------------------------------------
# Esqueleto para animar (idle, comer, dormir, jugar...)
# ----------------------------------------------------------------------------
BONES = [
    # nombre, cabeza, cola, padre
    ("Root", (0, 0.05, 0.0), (0, 0.05, 0.10), None),
    ("Hips", (0, 0.20, 0.27), (0, 0.04, 0.28), "Root"),
    ("Spine", (0, 0.04, 0.28), (0, -0.14, 0.31), "Hips"),
    ("Neck", (0, -0.14, 0.31), (0, -0.25, 0.42), "Spine"),
    ("Head", (0, -0.25, 0.42), (0, -0.32, 0.62), "Neck"),
    ("Ear.L", (-0.085, -0.275, 0.635), (-0.11, -0.28, 0.735), "Head"),
    ("Ear.R", (0.085, -0.275, 0.635), (0.11, -0.28, 0.735), "Head"),
    ("Eye.L", (-0.068, -0.41, 0.551), (-0.068, -0.41, 0.561), "Head"),
    ("Eye.R", (0.068, -0.41, 0.551), (0.068, -0.41, 0.561), "Head"),
    ("Lid.L", (-0.068, -0.404, 0.551), (-0.068, -0.404, 0.561), "Head"),
    ("Lid.R", (0.068, -0.404, 0.551), (0.068, -0.404, 0.561), "Head"),
]
for i, bone in enumerate(TAIL_BONES):
    BONES.append((bone, TAIL_PTS[i], TAIL_PTS[i + 1], TAIL_BONES[i - 1] if i else "Hips"))
for side, sx in (("L", -1), ("R", 1)):
    for name, y, parent in (("Front", -0.14, "Spine"), ("Back", 0.22, "Hips")):
        BONES.append((f"{name}Leg.{side}", (sx * 0.085, y, 0.25), (sx * 0.085, y, 0.12), parent))
        BONES.append((f"{name}Paw.{side}", (sx * 0.085, y, 0.12), (sx * 0.085, y - 0.01, 0.01), f"{name}Leg.{side}"))


def build_armature():
    arm_data = bpy.data.armatures.new("CatRig")
    rig = bpy.data.objects.new("CatRig", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail_, parent in BONES:
        b = arm_data.edit_bones.new(name)
        b.head, b.tail = head, tail_
        if parent:
            b.parent = arm_data.edit_bones[parent]
            b.use_connect = (Vector(b.parent.tail) - Vector(head)).length < 1e-4
        b.use_deform = name not in ("Root", "Eye.L", "Eye.R", "Lid.L", "Lid.R")
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def skin(body, face_parts, rig):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    if not any(len(g.name) for g in body.vertex_groups) or all(
        not v.groups for v in body.data.vertices[:50]
    ):
        print("Pesos automáticos fallaron; usando envolventes.")
        bpy.ops.object.parent_set(type="ARMATURE_ENVELOPE")
    rigid_head_weights(body)
    # Ojos (hueso propio para parpadear), nariz y bigotes (cabeza)
    for bone, objs in face_parts.items():
        for p in objs:
            bpy.ops.object.select_all(action="DESELECT")
            p.select_set(True)
            rig.select_set(True)
            bpy.context.view_layer.objects.active = rig
            bpy.ops.object.mode_set(mode="POSE")
            rig.data.bones.active = rig.data.bones[bone]
            bpy.ops.object.mode_set(mode="OBJECT")
            p.select_set(True)
            bpy.ops.object.parent_set(type="BONE", keep_transform=True)


def rigid_head_weights(body):
    """Los pesos automáticos reparten la cabeza entre cuello y columna, y eso la
    deforma como gelatina. Aquí la cabeza queda 100% en el hueso Head (con una
    transición corta en el cuello) y cada oreja 100% en su hueso."""
    groups = {g.name: g for g in body.vertex_groups}
    for name in ("Head", "Ear.L", "Ear.R"):
        if name not in groups:
            groups[name] = body.vertex_groups.new(name=name)

    def take_over(v, target, amount):
        if amount <= 0:
            return
        for g in v.groups:
            g.weight *= 1.0 - amount
        groups[target].add([v.index], amount, "ADD")

    for v in body.data.vertices:
        p = body.matrix_world @ v.co
        head = smoothstep(0.37, 0.43, p.z) * smoothstep(-0.12, -0.18, p.y)
        take_over(v, "Head", head)
        # Elipsoide de la cabeza: valor 1 en la superficie del cráneo.
        # Solo lo que queda claramente por fuera (la oreja) sigue al hueso de la oreja.
        skull = (p.x / 0.165) ** 2 + ((p.y + 0.30) / 0.15) ** 2 + ((p.z - 0.53) / 0.145) ** 2
        ear = smoothstep(1.04, 1.15, skull) * smoothstep(0.60, 0.63, p.z) * smoothstep(-0.15, -0.20, p.y)
        take_over(v, "Ear.L" if p.x < 0 else "Ear.R", ear)


# ----------------------------------------------------------------------------
# Animaciones (24 fps). Cada una es una acción que Godot importa por nombre.
# ----------------------------------------------------------------------------
def key(rig, bone, path, frames):
    """frames: lista de (frame, valor) para rotation_euler / scale / location."""
    pb = rig.pose.bones[bone]
    pb.rotation_mode = "XYZ"
    for frame, value in frames:
        setattr(pb, path, value)
        pb.keyframe_insert(path, frame=frame)


LIDS = ("Lid.L", "Lid.R")
HIDDEN = (0.01, 0.01, 0.01)  # párpado escondido dentro del ojo (ojo abierto)
EYE_CLOSED = (1, 0.1, 0.3)  # ojo aplanado en alto y hacia adentro, detrás del párpado


def lids(rig, frames):
    """frames: (frame, escala, rotación_x). Rotación negativa sube el párpado."""
    for lid in LIDS:
        key(rig, lid, "scale", [(f, sc) for f, sc, _ in frames])
        key(rig, lid, "rotation_euler", [(f, (rx, 0, 0)) for f, _, rx in frames])


def blink(rig, start):
    for eye in ("Eye.L", "Eye.R"):
        key(rig, eye, "scale", [(start, (1, 1, 1)), (start + 2, EYE_CLOSED), (start + 4, (1, 1, 1))])
    # El párpado aparece, tapa el ojo y vuelve a esconderse
    lids(rig, [(start, HIDDEN, 0), (start + 1, (1, 1, 1), 0), (start + 3, (1, 1, 1), 0), (start + 4, HIDDEN, 0)])


def tail_wave(rig, frames, period, amp_base, amp_tip, phase=0.9, lift=0.0, step=2):
    """Onda que viaja de la base a la punta de la cola: cada hueso repite el
    movimiento del anterior con retraso, y la punta se mueve más que la base."""
    n = len(TAIL_BONES)
    for i, bone in enumerate(TAIL_BONES):
        amp = amp_base + (amp_tip - amp_base) * i / (n - 1)
        keys = []
        for f in range(1, frames + 1, step):
            t = 2 * math.pi * (f - 1) / period - i * phase
            keys.append((f, (lift * math.sin(t * 0.5 + i), 0, amp * math.sin(t))))
        # Último cuadro igual al primero para que el bucle no salte
        keys.append((frames + 1, keys[0][1]))
        key(rig, bone, "rotation_euler", keys)


def anim_idle(rig):
    # Cola: vaivén lento y elegante, en forma de "S"
    tail_wave(rig, 96, 96, 0.003, 0.015, phase=0.5)
    # Orejas: pequeños movimientos independientes
    key(rig, "Ear.R", "rotation_euler", [(1, (0, 0, 0)), (44, (0, 0, 0)), (46, (0.18, 0, 0)), (50, (0, 0, 0)), (97, (0, 0, 0))])
    key(rig, "Ear.L", "rotation_euler", [(1, (0, 0, 0)), (78, (0, 0, 0)), (80, (0.12, 0, 0)), (85, (0, 0, 0)), (97, (0, 0, 0))])
    for eye in ("Eye.L", "Eye.R"):
        key(rig, eye, "scale", [(1, (1, 1, 1)), (97, (1, 1, 1))])
    lids(rig, [(1, HIDDEN, 0), (97, HIDDEN, 0)])
    blink(rig, 60)


def anim_blink(rig):
    blink(rig, 1)


def anim_happy(rig):
    # Cola agitada rápido, orejas alertas y ojos entrecerrados de felicidad
    tail_wave(rig, 36, 18, 0.01, 0.04, phase=0.4, step=1)
    # Ojos cerrados de felicidad ("∪ ∪")
    for eye in ("Eye.L", "Eye.R"):
        key(rig, eye, "scale", [(1, (1, 1, 1)), (5, EYE_CLOSED), (31, EYE_CLOSED), (35, (1, 1, 1))])
    lids(rig, [(1, HIDDEN, 0), (5, (1, 1, 1), 0), (31, (1, 1, 1), 0), (35, HIDDEN, 0)])
    for ear in ("Ear.L", "Ear.R"):
        key(rig, ear, "rotation_euler", [(1, (0, 0, 0)), (10, (0.12, 0, 0)), (28, (0.12, 0, 0)), (37, (0, 0, 0))])


def anim_sleep(rig):
    # Ojos cerrados, orejas relajadas y la cola baja con la punta moviéndose despacio
    for eye in ("Eye.L", "Eye.R"):
        key(rig, eye, "scale", [(1, EYE_CLOSED), (121, EYE_CLOSED)])
    lids(rig, [(1, (1, 1, 1), 0), (121, (1, 1, 1), 0)])
    for ear in ("Ear.L", "Ear.R"):
        key(rig, ear, "rotation_euler", [(1, (-0.15, 0, 0)), (121, (-0.15, 0, 0))])
    n = len(TAIL_BONES)
    for i, bone in enumerate(TAIL_BONES):
        down = -0.55 if i < 2 else -0.2  # la base baja la cola, el resto la enrosca
        keys = []
        for f in range(1, 122, 4):
            t = 2 * math.pi * (f - 1) / 120 - i * 0.8
            keys.append((f, (down, 0, 0.012 * i / (n - 1) * math.sin(t))))
        key(rig, bone, "rotation_euler", keys)


def anim_lie(rig):
    """Acostada a dormir (sobre la cama): cuerpo abajo, patas delanteras al frente,
    traseras recogidas, cola rodeando el cuerpo y ojos cerrados."""
    end = 121
    pose = {
        "FrontLeg": (1.45, 0, 0), "FrontPaw": (-0.2, 0, 0),
        "BackLeg": (1.6, 0, 0), "BackPaw": (-1.8, 0, 0),
    }
    for part, rot in pose.items():
        for side in ("L", "R"):
            key(rig, f"{part}.{side}", "rotation_euler", [(1, rot), (end, rot)])
    key(rig, "Root", "location", [(1, (0, -0.17, 0)), (end, (0, -0.17, 0))])
    key(rig, "Neck", "rotation_euler", [(1, (0.15, 0, 0)), (end, (0.15, 0, 0))])
    key(rig, "Head", "rotation_euler", [(1, (-0.05, 0, 0.15)), (end, (-0.05, 0, 0.15))])
    for eye in ("Eye.L", "Eye.R"):
        key(rig, eye, "scale", [(1, EYE_CLOSED), (end, EYE_CLOSED)])
    lids(rig, [(1, (1, 1, 1), 0), (end, (1, 1, 1), 0)])
    for ear in ("Ear.L", "Ear.R"):
        key(rig, ear, "rotation_euler", [(1, (-0.15, 0, 0)), (end, (-0.15, 0, 0))])
    # Cola: baja desde la cadera y se enrosca hacia un lado del cuerpo;
    # solo la punta se mueve muy despacio
    curl = [(-1.15, 0, 0.3), (-0.3, 0, 0.5), (0, 0, 0.55), (0, 0, 0.55), (0, 0, 0.5), (0, 0, 0.45)]
    for i, (bone, rot) in enumerate(zip(TAIL_BONES, curl)):
        keys = []
        for f in range(1, end + 1, 6):
            wiggle = 0.03 * math.sin(2 * math.pi * (f - 1) / (end - 1)) if i >= 4 else 0.0
            keys.append((f, (rot[0], rot[1], rot[2] + wiggle)))
        key(rig, bone, "rotation_euler", keys)


ANIMATIONS = {"Idle": anim_idle, "Blink": anim_blink, "Happy": anim_happy, "Sleep": anim_sleep, "Lie": anim_lie}


def reset_pose(rig):
    for pb in rig.pose.bones:
        pb.location = (0, 0, 0)
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
        pb.scale = (1, 1, 1)


def build_animations(rig):
    rig.animation_data_create()
    for name, fn in ANIMATIONS.items():
        reset_pose(rig)
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        rig.animation_data.action = action
        fn(rig)
        track = rig.animation_data.nla_tracks.new()
        track.name = name
        track.strips.new(name, 1, action)
        track.mute = True
        rig.animation_data.action = None
    reset_pose(rig)
    # En la pose de reposo los ojos están abiertos (párpados escondidos)
    for lid in LIDS:
        rig.pose.bones[lid].scale = HIDDEN


# ----------------------------------------------------------------------------
# Vista previa
# ----------------------------------------------------------------------------
def render_preview():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = scene.render.resolution_y = 900
    scene.render.filepath = PREVIEW_OUT
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    world.color = (0.02, 0.02, 0.025)
    scene.world = world

    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 60
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (-0.75, -1.35, 0.62)
    direction = Vector((0, -0.05, 0.34)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam

    for name, loc, energy in (("Key", (-1.5, -2, 2.5), 160), ("Fill", (2, -1, 1), 50), ("Rim", (0.5, 2, 2), 140)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy = energy
        light.size = 1.5
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0, 0, 0.3)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    bpy.ops.render.render(write_still=True)
    # Vista frontal para revisar la cara
    cam.location = (0, -1.6, 0.48)
    cam.rotation_euler = (Vector((0, 0, 0.40)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = PREVIEW_OUT.replace(".png", "_front.png")
    bpy.ops.render.render(write_still=True)


def main():
    clear_scene()
    body, hi = build_body()
    paint_fur(hi)
    bake_fur(body, hi)
    face = build_face()
    rig = build_armature()
    skin(body, face, rig)
    build_animations(rig)

    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    bpy.ops.export_scene.gltf(filepath=GLB_OUT, export_format="GLB", export_skins=True, export_animations=True,
                              export_animation_mode="ACTIONS")
    print(f"Caras del cuerpo: {len(body.data.polygons)}")

    if "--render" in sys.argv:
        render_preview()
        print(f"Vista previa: {PREVIEW_OUT}")


main()
