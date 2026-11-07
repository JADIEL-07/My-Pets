"""Genera la gatita bebé de My Pets, estilo animación (referencia: kitten_reference.png).

Uso (desde la raíz del proyecto):
    blender -b -P blender/pets/build_kitten.py                 # modelo completo (.blend + .glb)
    blender -b -P blender/pets/build_kitten.py -- --render     # además vistas previas
    blender -b -P blender/pets/build_kitten.py -- --shape      # solo forma (rápido, para ajustar)

Medidas tomadas de la referencia: altura total = 1.0 (de las patas a la punta
de las orejas). La gatita mira hacia -Y; +X es su lado izquierdo (derecha en pantalla).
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
TEXTURE_SIZE = 2048
TARGET_FACES = 16000

EAR_TIP = {}  # (base, punta) de cada oreja; se llena al construirlas

# --- Proporciones (medidas de la referencia) ----------------------------------
HEAD_C = Vector((0.0, 0.0, 0.66))       # centro del cráneo
HEAD_R = Vector((0.255, 0.215, 0.23))   # radios del cráneo
EYE_X, EYE_Z = 0.145, 0.635             # posición de los ojos
EYE_R = (0.078, 0.045, 0.082)           # ojos grandes
NOSE = Vector((0.0, -0.243, 0.565))

# --- Colores del pelaje (lineales) --------------------------------------------
BROWN = (0.075, 0.042, 0.022)    # base atigrada marrón oscuro
BROWN_LIGHT = (0.30, 0.17, 0.08)  # reflejos canela (alrededor de ojos y bordes)
DARK = (0.012, 0.008, 0.006)     # rayas casi negras
WHITE = (0.90, 0.88, 0.84)
PINK = (0.80, 0.33, 0.33)
NOSE_BROWN = (0.22, 0.09, 0.06)


# ----------------------------------------------------------------------------
# Utilidades
# ----------------------------------------------------------------------------
def smoothstep(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def sphere(name, loc, scale, segments=32):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    return obj


def cone(name, loc, r1, depth, rot, flatten=1.0):
    bpy.ops.mesh.primitive_cone_add(vertices=32, radius1=r1, radius2=r1 * 0.06, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = (1, flatten, 1)
    return obj


def ear(s):
    """Oreja: pirámide triangular (cara plana al frente) aplanada; el remesh la
    redondea. Guarda su base y punta para pintar el interior y crear el hueso."""
    center = Vector((s * 0.23, -0.035, 0.875))
    height, r1, tilt = 0.24, 0.14, s * 0.38
    bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=r1, radius2=0.012, depth=height, location=(0, 0, 0))
    obj = bpy.context.active_object
    obj.name = f"Ear{s}"
    obj.rotation_euler = (0, 0, math.pi / 2)  # una arista atrás, la cara plana al frente
    bpy.ops.object.transform_apply(rotation=True)
    obj.scale = (1, 0.42, 1)
    bpy.ops.object.transform_apply(scale=True)
    obj.rotation_euler = (-0.1, tilt, 0)
    obj.location = center
    axis = Vector((math.sin(tilt), 0, math.cos(tilt)))
    EAR_TIP[s] = (center - axis * height * 0.5, center + axis * height * 0.5)
    return obj


def to_mesh(obj):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


def curve_tube(name, pts, radii, bevel, caps=True):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    sp = curve.splines.new("BEZIER")
    sp.bezier_points.add(len(pts) - 1)
    for bp, p, r in zip(sp.bezier_points, pts, radii):
        bp.co = p
        bp.radius = r
        bp.handle_left_type = bp.handle_right_type = "AUTO"
    curve.bevel_depth = bevel
    curve.bevel_resolution = 4
    curve.use_fill_caps = caps
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    return to_mesh(obj)


def make_material(name, color, roughness=0.6, metallic=0.0, emission=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def skull_value(p):
    """1.0 sobre la superficie del cráneo, <1 dentro, >1 fuera."""
    d = p - HEAD_C
    return (d.x / HEAD_R.x) ** 2 + (d.y / HEAD_R.y) ** 2 + (d.z / HEAD_R.z) ** 2


# ----------------------------------------------------------------------------
# Cuerpo: metaballs que se funden en una forma suave tipo peluche
# ----------------------------------------------------------------------------
META_SURFACE = 0.574  # una metaball de radio R produce una superficie de ~0.574 R

# Patas delanteras levantadas frente al pecho y patas traseras cortas
FRONT_PAW = (0.12, -0.165, 0.285)
HIND_PAW = (0.155, -0.06, 0.035)

# Cola: sale por detrás a la izquierda de la gatita y sube curvándose
TAIL_PTS = [
    (0.05, 0.13, 0.11), (0.17, 0.14, 0.085), (0.29, 0.12, 0.11), (0.37, 0.10, 0.18),
    (0.415, 0.08, 0.26), (0.425, 0.07, 0.33), (0.40, 0.06, 0.385),
]
TAIL_RADII = [1.1, 1.15, 1.25, 1.35, 1.5, 1.6, 1.25]  # se ensancha: punta esponjosa
TAIL_BONES = [f"Tail.{i + 1}" for i in range(len(TAIL_PTS) - 1)]


def metaball_body():
    mb = bpy.data.metaballs.new("BodyMeta")
    mb.resolution = 0.007
    obj = bpy.data.objects.new("BodyMeta", mb)
    bpy.context.collection.objects.link(obj)

    def blob(co, radii, stiffness=2.0):
        r = max(radii) / META_SURFACE
        e = mb.elements.new()
        e.type = "ELLIPSOID"
        e.co = co
        e.radius = r
        e.size_x, e.size_y, e.size_z = (radii[0] / max(radii), radii[1] / max(radii), radii[2] / max(radii))
        e.stiffness = stiffness

    # Torso en forma de pera: pecho estrecho, panza redonda
    blob((0, 0.0, 0.335), (0.115, 0.10, 0.09))
    blob((0, 0.0, 0.20), (0.135, 0.12, 0.12))
    blob((0, 0.02, 0.10), (0.135, 0.115, 0.08))
    blob((0, 0.0, 0.415), (0.10, 0.09, 0.05))  # cuello (bajo el collar)
    for s in (-1, 1):
        fx, fy, fz = FRONT_PAW
        # Brazo: hombro -> patita levantada al frente del pecho
        blob((s * 0.13, -0.03, 0.345), (0.045, 0.045, 0.05))
        blob((s * 0.13, -0.09, 0.315), (0.036, 0.04, 0.036))
        blob((s * fx, fy, fz), (0.066, 0.058, 0.064), stiffness=2.5)  # "manopla" redonda
        # Pierna trasera: muslo redondo -> pie grande hacia el frente
        hx, hy, hz = HIND_PAW
        blob((s * 0.12, 0.02, 0.11), (0.075, 0.085, 0.085))
        blob((s * hx, hy, hz), (0.075, 0.09, 0.04))
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


def build_body():
    parts = [metaball_body()]
    # Cabeza grande y redonda, más ancha abajo por las mejillas esponjosas
    parts.append(sphere("Head", HEAD_C, HEAD_R))
    # Mejillas: ensanchan la cara por abajo sin formar bultos al frente
    for s in (-1, 1):
        parts.append(sphere(f"Cheek{s}", (s * 0.12, -0.03, 0.565), (0.165, 0.15, 0.135)))
    parts.append(sphere("Muzzle", (0, -0.15, 0.54), (0.10, 0.07, 0.06)))
    for s in (-1, 1):
        parts.append(sphere(f"WhiskerPad{s}", (s * 0.035, -0.205, 0.54), (0.042, 0.03, 0.035)))
    parts.append(sphere("Chin", (0, -0.175, 0.495), (0.05, 0.04, 0.03)))
    # Orejas grandes, hacia afuera
    for s in (-1, 1):
        parts.append(ear(s))
    # Mechones de las mejillas
    for s in (-1, 1):
        for dz, tilt in ((0.0, 0.25), (-0.055, -0.25)):
            parts.append(cone(f"Tuft{s}{dz}", (s * 0.285, -0.02, 0.54 + dz), 0.045, 0.05,
                              (0, s * (math.pi / 2 - 0.2), tilt * s)))
    # Deditos en las cuatro patas
    for s in (-1, 1):
        fx, fy, fz = FRONT_PAW
        for t in (-1, 0, 1):
            parts.append(sphere(f"FToe{s}{t}", (s * fx + t * 0.024, fy - 0.035, fz - 0.03), (0.02, 0.02, 0.02), 16))
        hx, hy, hz = HIND_PAW
        for t in (-1, 0, 1):
            parts.append(sphere(f"HToe{s}{t}", (s * hx + t * 0.03, hy - 0.075, 0.028), (0.026, 0.026, 0.026), 16))
    parts.append(curve_tube("Tail", TAIL_PTS, TAIL_RADII, 0.045))

    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    bpy.ops.object.join()
    body = bpy.context.active_object
    body.name = "CatBody"

    remesh = body.modifiers.new("Remesh", "REMESH")
    remesh.mode = "VOXEL"
    remesh.voxel_size = 0.005
    bpy.ops.object.modifier_apply(modifier=remesh.name)
    smooth = body.modifiers.new("Smooth", "CORRECTIVE_SMOOTH")
    smooth.factor = 0.8
    smooth.iterations = 8
    smooth.use_only_smooth = True
    bpy.ops.object.modifier_apply(modifier=smooth.name)

    hi = body.copy()
    hi.data = body.data.copy()
    hi.name = "CatBodyHigh"
    bpy.context.collection.objects.link(hi)

    dec = body.modifiers.new("Decimate", "DECIMATE")
    dec.ratio = min(1.0, TARGET_FACES / max(1, 2 * len(body.data.polygons)))
    bpy.ops.object.modifier_apply(modifier=dec.name)
    body.data.name = "CatBody"
    body.data.validate()
    bpy.ops.object.shade_smooth()
    return body, hi


# ----------------------------------------------------------------------------
# Collar con cascabel
# ----------------------------------------------------------------------------
def build_collar():
    bpy.ops.mesh.primitive_torus_add(major_radius=0.108, minor_radius=0.016, location=(0, -0.005, 0.418),
                                     rotation=(0.12, 0, 0), major_segments=48, minor_segments=12)
    collar = bpy.context.active_object
    collar.name = "Collar"
    collar.scale = (1.0, 0.94, 0.7)
    collar.data.materials.append(make_material("Collar", (0.02, 0.016, 0.014), roughness=0.45))
    bell = sphere("Bell", (0, -0.125, 0.383), (0.03, 0.03, 0.03), 32)
    bell.data.materials.append(make_material("Bell", (1.0, 0.68, 0.22), roughness=0.22, metallic=1.0))
    slot = sphere("BellSlot", (0, -0.152, 0.372), (0.004, 0.006, 0.013), 12)
    slot.data.materials.append(make_material("BellSlot", (0.01, 0.008, 0.005), roughness=0.5))
    for o in (collar, bell, slot):
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.shade_smooth()
    return [collar, bell, slot]


# ----------------------------------------------------------------------------
# Vista rápida de la forma (sin texturas)
# ----------------------------------------------------------------------------
def shape_preview(objs):
    flat = make_material("Clay", (0.55, 0.42, 0.32), roughness=0.7)
    for o in objs:
        if not o.data.materials:
            o.data.materials.append(flat)
    render_views("shape")


def render_views(tag):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = scene.render.resolution_y = 800
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("World")
    world.color = (0.9, 0.9, 0.9)
    scene.world = world
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 1.12
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    for name, loc, energy in (("Key", (-1.2, -2.2, 2.2), 260), ("Fill", (2, -1.5, 1), 110), ("Rim", (0.5, 2, 2), 160)):
        light = bpy.data.lights.new(name, "AREA")
        light.energy = energy
        light.size = 2.0
        obj = bpy.data.objects.new(name, light)
        scene.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (Vector((0, 0, 0.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    target = Vector((0.03, 0, 0.5))
    for view, loc in (("front", (0, -3, 0.5)), ("side", (-3, 0, 0.5)), ("q", (-2.0, -2.2, 0.9))):
        cam.location = Vector(loc)
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(HERE, f"kitten_{tag}_{view}.png")
        bpy.ops.render.render(write_still=True)


# ----------------------------------------------------------------------------
# Cara: ojos, nariz, boca, bigotes y párpados
# ----------------------------------------------------------------------------
EYE_Y = -0.15
LID_RADII = (0.085, 0.062, 0.089)


def eye_center(s):
    return Vector((s * EYE_X, EYE_Y, EYE_Z))


def build_face():
    rim = make_material("EyeRim", (0.015, 0.02, 0.016), roughness=0.2)
    iris = make_material("Iris", (0.20, 0.30, 0.24), roughness=0.12)
    iris_light = make_material("IrisLight", (0.40, 0.50, 0.40), roughness=0.12)
    pupil = make_material("Pupil", (0.004, 0.004, 0.005), roughness=0.08)
    shine = make_material("Shine", (1, 1, 1), emission=4.0)
    nose_mat = make_material("Nose", (0.13, 0.05, 0.035), roughness=0.35)
    mouth_mat = make_material("Mouth", (0.08, 0.03, 0.025), roughness=0.6)
    lid_mat = make_material("Eyelid", (0.09, 0.05, 0.026), roughness=0.9)
    lash_mat = make_material("Lash", (0.01, 0.008, 0.006), roughness=0.6)

    parts = {"Head": [], "Eye.L": [], "Eye.R": [], "Lid.L": [], "Lid.R": []}
    for s in (-1, 1):
        side = "L" if s < 0 else "R"
        c = eye_center(s)
        objs = []
        objs.append(sphere(f"Eye{side}", c, EYE_R, 48))
        objs[-1].data.materials.append(rim)
        # Iris verde con un anillo más claro y pupila enorme
        objs.append(sphere(f"IrisRing{side}", c + Vector((0, -0.024, 0)), (0.07, 0.022, 0.074), 48))
        objs[-1].data.materials.append(iris_light)
        objs.append(sphere(f"Iris{side}", c + Vector((0, -0.028, 0)), (0.062, 0.02, 0.066), 48))
        objs[-1].data.materials.append(iris)
        objs.append(sphere(f"Pupil{side}", c + Vector((0, -0.036, 0)), (0.05, 0.014, 0.054), 40))
        objs[-1].data.materials.append(pupil)
        # Brillos: uno grande arriba y otro pequeño abajo
        objs.append(sphere(f"Shine{side}", c + Vector((0.022, -0.05, 0.03)), (0.02, 0.006, 0.02), 24))
        objs[-1].data.materials.append(shine)
        objs.append(sphere(f"Shine2{side}", c + Vector((-0.025, -0.048, -0.03)), (0.008, 0.004, 0.008), 16))
        objs[-1].data.materials.append(shine)
        parts["Eye." + side] += objs
        parts["Lid." + side] += [eyelid(f"Lid{side}", c, lid_mat), lash(f"Lash{side}", c, lash_mat)]

    nose = sphere("Nose", NOSE, (0.032, 0.02, 0.022), 24)
    nose.data.materials.append(nose_mat)
    parts["Head"].append(nose)
    # Boca: dos pequeños arcos bajo la nariz ("w")
    for s in (-1, 1):
        m = curve_tube(f"Mouth{s}", [(0, -0.236, 0.535), (s * 0.014, -0.238, 0.522), (s * 0.03, -0.232, 0.527)],
                       [1, 1, 0.6], 0.0028, caps=True)
        m.data.materials.append(mouth_mat)
        parts["Head"].append(m)
    for objs in parts.values():
        for p in objs:
            bpy.context.view_layer.objects.active = p
            bpy.ops.object.shade_smooth()
    parts["Head"].append(build_whiskers())
    return parts


def eyelid(name, center, mat):
    obj = sphere(name, center, LID_RADII, 40)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > 0.25], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.materials.append(mat)
    return obj


def lash(name, center, mat):
    rx, ry, rz = LID_RADII
    pts = []
    for t in (-1.0, -0.5, 0.0, 0.5, 1.0):
        lx = t * 0.072
        lz = -0.004 - 0.012 * (1 - t * t)
        ly = -ry * math.sqrt(max(0.0, 1 - (lx / rx) ** 2 - (lz / rz) ** 2)) - 0.0015
        pts.append(center + Vector((lx, ly, lz)))
    obj = curve_tube(name, pts, [0.6, 1, 1, 1, 0.6], 0.0026)
    obj.data.materials.append(mat)
    return obj


def build_whiskers():
    """Cuatro bigotes largos y finos por lado, saliendo del hocico."""
    curve = bpy.data.curves.new("Whiskers", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = 0.0019
    curve.bevel_resolution = 1
    for s in (-1, 1):
        for dz, spread in ((0.018, 0.06), (0.006, 0.02), (-0.006, -0.02), (-0.018, -0.07)):
            sp = curve.splines.new("BEZIER")
            sp.bezier_points.add(2)
            pts = [(s * 0.06, -0.228, 0.54 + dz), (s * 0.24, -0.25, 0.545 + dz + spread * 0.5),
                   (s * 0.46, -0.19, 0.53 + dz + spread * 1.4)]
            for bp, co in zip(sp.bezier_points, pts):
                bp.co = co
                bp.handle_left_type = bp.handle_right_type = "AUTO"
            sp.bezier_points[-1].radius = 0.3
    obj = bpy.data.objects.new("Whiskers", curve)
    bpy.context.collection.objects.link(obj)
    obj = to_mesh(obj)
    obj.data.materials.append(make_material("Whisker", (0.95, 0.94, 0.92), roughness=0.4))
    return obj


# ----------------------------------------------------------------------------
# Pelaje
# ----------------------------------------------------------------------------


def tail_param(p):
    """Posición a lo largo de la cola (0 base .. 1 punta) y distancia al eje."""
    best = (1e9, 0.0)
    n = len(TAIL_PTS) - 1
    for i in range(n):
        a, b = Vector(TAIL_PTS[i]), Vector(TAIL_PTS[i + 1])
        ab = b - a
        t = max(0.0, min(1.0, (p - a).dot(ab) / ab.length_squared))
        d = (p - (a + ab * t)).length
        if d < best[0]:
            best = (d, (i + t) / n)
    return best[1], best[0]


FRECKLES = [(0.045, 0.548), (0.06, 0.538), (0.05, 0.528), (0.072, 0.546), (0.068, 0.53), (0.085, 0.54)]


def fur_color(p):
    x, y, z = p
    ax = abs(x)
    v = Vector(p)
    n = noise.noise(v * 55.0)
    tail_t, tail_d = tail_param(v)
    on_tail = tail_d < 0.1 and (x > 0.1 or y > 0.1) and z < 0.5
    on_head = z > 0.44 and not on_tail

    # --- Rayas ---
    if on_tail:
        stripe = math.sin(tail_t * 42.0)
    elif on_head:
        if y < -0.02 and z > 0.66:  # frente: líneas alrededor de la mancha blanca
            stripe = math.sin(ax * 110 - (z - 0.66) * 25 + 0.6)
        elif y < 0.02:  # lados: líneas que salen de los ojos hacia atrás
            stripe = math.sin((z + y * 0.5) * 95 + 1.0)
        else:  # nuca
            stripe = math.sin(ax * 80 + math.sin(z * 25) * 0.5)
    else:  # cuerpo, brazos y piernas: bandas horizontales
        stripe = math.sin(z * 95 + math.sin(x * 14) * 0.9)
    stripe += n * 0.35
    dark = smoothstep(0.25, 0.55, stripe) * 0.95
    # Reflejos canela alrededor de los ojos y en las mejillas
    light = 0.0
    if on_head and y < 0.0:
        for s in (-1, 1):
            d = (v - eye_center(s)).length
            light = max(light, smoothstep(0.13, 0.09, d) * smoothstep(0.075, 0.09, d))
    # Pelo moteado: mezcla de marrón oscuro y canela, como en la referencia
    speckle = noise.noise(v * 160.0) * 0.5 + 0.5
    base = mix(BROWN, BROWN_LIGHT, max(light * 0.85, speckle * 0.45))
    color = mix(base, DARK, dark * (1 - light * 0.6))

    # --- Blanco ---
    white = 0.0
    if on_head and y < -0.06:
        # Mancha de la frente: angosta arriba, se abre hacia la nariz
        half = 0.022 + (0.9 - z) * 0.11
        white = max(white, smoothstep(half + 0.012, half - 0.012, ax) * smoothstep(0.92, 0.86, z))
        # Parte baja de la cara: hocico, mentón y mejillas internas
        e = (x / 0.2) ** 2 + ((z - 0.495) / 0.1) ** 2
        white = max(white, smoothstep(1.1, 0.9, e))
    if not on_head and not on_tail:
        # Pecho y panza
        if y < 0.02:
            # Óvalo blanco del pecho a la panza
            e = (x / 0.105) ** 2 + ((z - 0.26) / 0.175) ** 2
            white = max(white, smoothstep(1.1, 0.85, e) * smoothstep(0.03, -0.04, y))
        # Patitas delanteras y pies
        for s in (-1, 1):
            d = (v - Vector((s * FRONT_PAW[0], FRONT_PAW[1], FRONT_PAW[2]))).length
            white = max(white, smoothstep(0.085, 0.07, d))
        white = max(white, smoothstep(0.07, 0.05, z))  # solo los pies
    if on_tail:
        white = max(white, smoothstep(0.82, 0.9, tail_t))
    white = smoothstep(0.35, 0.65, white + noise.noise(v * 70.0) * 0.2)
    color = mix(color, WHITE, white)

    # --- Detalles de la cara ---
    if on_head and y < -0.15:
        # Manchita marrón sobre la nariz
        d = ((x / 0.026) ** 2 + ((z - 0.598) / 0.02) ** 2)
        color = mix(color, NOSE_BROWN, smoothstep(1.2, 0.7, d + noise.noise(v * 140) * 0.3) * 0.9)
        # Pequitas en las almohadillas de los bigotes
        for fx, fz in FRECKLES:
            if math.hypot(ax - fx, z - fz) < 0.0055:
                color = mix(color, (0.08, 0.04, 0.025), 0.85)

    # --- Interior rosa de las orejas ---
    if z > 0.72 and skull_value(v) > 1.08:
        s = 1 if x > 0 else -1
        base_pt, tip_pt = EAR_TIP[s]
        axis = tip_pt - base_pt
        t = (v - base_pt).dot(axis) / axis.length_squared
        radial = (v - (base_pt + axis * t))
        radial.y = 0
        half_width = 0.11 * (1 - t)
        front = smoothstep(-0.02, -0.045, y)
        inner = front * smoothstep(0.85, 0.55, radial.length / max(half_width, 1e-4)) * smoothstep(0.05, 0.12, t)
        color = mix(color, PINK, inner * 0.9)
    return color


def paint_fur(body):
    mesh = body.data
    attr = mesh.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    mesh.color_attributes.active_color = attr
    for vtx in mesh.vertices:
        p = body.matrix_world @ vtx.co
        c = fur_color(p)
        grain = 1.0 + noise.noise(Vector((p.x * 320, p.y * 320, p.z * 110))) * 0.14
        attr.data[vtx.index].color = (c[0] * grain, c[1] * grain, c[2] * grain, 1.0)
    mat = bpy.data.materials.new("FurHigh")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    col = nodes.new("ShaderNodeVertexColor")
    col.layer_name = "Col"
    mat.node_tree.links.new(col.outputs["Color"], nodes.get("Principled BSDF").inputs["Base Color"])
    body.data.materials.append(mat)


def bake_fur(low, hi):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 4
    bake = scene.render.bake
    bake.use_selected_to_active = True
    bake.cage_extrusion = 0.015
    bake.margin = 16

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

    run_bake(color_node, "DIFFUSE", pass_filter={"COLOR"})
    fur = bpy.data.textures.new("FurStrands", "CLOUDS")
    fur.noise_scale = 0.008
    fur.noise_depth = 2
    disp = hi.modifiers.new("FurDisplace", "DISPLACE")
    disp.texture = fur
    disp.texture_coords = "LOCAL"
    disp.strength = 0.0024
    run_bake(normal_node, "NORMAL", normal_space="TANGENT")

    os.makedirs(TEXTURES_DIR, exist_ok=True)
    for img, name in ((color_img, "cat_fur_color.png"), (normal_img, "cat_fur_normal.png")):
        img.filepath_raw = os.path.join(TEXTURES_DIR, name)
        img.file_format = "PNG"
        img.save()
    bpy.data.objects.remove(hi, do_unlink=True)
    scene.render.engine = "BLENDER_EEVEE"


# ----------------------------------------------------------------------------
# Esqueleto (mismos nombres de huesos que usa el juego)
# ----------------------------------------------------------------------------
def build_bones():
    bones = [
        ("Root", (0, 0, 0), (0, 0, 0.1), None),
        ("Hips", (0, 0.02, 0.10), (0, 0.01, 0.25), "Root"),
        ("Spine", (0, 0.01, 0.25), (0, 0.0, 0.40), "Hips"),
        ("Neck", (0, 0.0, 0.40), (0, 0.0, 0.47), "Spine"),
        ("Head", (0, 0.0, 0.47), (0, 0.0, 0.85), "Neck"),
    ]
    for s, side in ((-1, "L"), (1, "R")):
        base, tip = EAR_TIP[s]
        bones.append((f"Ear.{side}", tuple(base), tuple(tip), "Head"))
        c = eye_center(s)
        bones.append((f"Eye.{side}", tuple(c - Vector((0, 0, 0.005))), tuple(c + Vector((0, 0, 0.005))), "Head"))
        bones.append((f"Lid.{side}", tuple(c - Vector((0, 0, 0.005))), tuple(c + Vector((0, 0, 0.005))), "Head"))
        fx, fy, fz = FRONT_PAW
        bones.append((f"FrontLeg.{side}", (s * 0.13, -0.03, 0.35), (s * 0.13, -0.10, 0.31), "Spine"))
        bones.append((f"FrontPaw.{side}", (s * 0.13, -0.10, 0.31), (s * fx, fy - 0.04, fz - 0.01), f"FrontLeg.{side}"))
        hx, hy, hz = HIND_PAW
        bones.append((f"BackLeg.{side}", (s * 0.12, 0.02, 0.16), (s * 0.14, -0.02, 0.06), "Hips"))
        bones.append((f"BackPaw.{side}", (s * 0.14, -0.02, 0.06), (s * hx, hy - 0.06, 0.03), f"BackLeg.{side}"))
    for i, bone in enumerate(TAIL_BONES):
        bones.append((bone, TAIL_PTS[i], TAIL_PTS[i + 1], TAIL_BONES[i - 1] if i else "Hips"))
    return bones


NON_DEFORM = ("Root", "Eye.L", "Eye.R", "Lid.L", "Lid.R")


def build_armature():
    arm_data = bpy.data.armatures.new("CatRig")
    rig = bpy.data.objects.new("CatRig", arm_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, head, tail_, parent in build_bones():
        b = arm_data.edit_bones.new(name)
        b.head, b.tail = head, tail_
        if parent:
            b.parent = arm_data.edit_bones[parent]
            b.use_connect = (Vector(b.parent.tail) - Vector(head)).length < 1e-4
        b.use_deform = name not in NON_DEFORM
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def skin(body, face_parts, extra_head, extra_neck, rig):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    rigid_head_weights(body)
    groups = dict(face_parts)
    groups["Head"] = groups["Head"] + extra_head
    groups["Neck"] = extra_neck
    for bone, objs in groups.items():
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
    """La cabeza se mueve como un solo bloque (sin efecto gelatina) y cada
    oreja solo con lo que sobresale del cráneo."""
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
        _, tail_d = tail_param(p)
        if tail_d < 0.1 and p.z < 0.5:
            continue
        take_over(v, "Head", smoothstep(0.43, 0.48, p.z))
        ear = smoothstep(1.05, 1.15, skull_value(p)) * smoothstep(0.74, 0.78, p.z)
        take_over(v, "Ear.L" if p.x < 0 else "Ear.R", ear)


# ----------------------------------------------------------------------------
# Animaciones (24 fps)
# ----------------------------------------------------------------------------
LIDS = ("Lid.L", "Lid.R")
EYES = ("Eye.L", "Eye.R")
HIDDEN = (0.01, 0.01, 0.01)
EYE_CLOSED = (1, 0.1, 0.3)


def key(rig, bone, path, frames):
    pb = rig.pose.bones[bone]
    pb.rotation_mode = "XYZ"
    for frame, value in frames:
        setattr(pb, path, value)
        pb.keyframe_insert(path, frame=frame)


def lids(rig, frames):
    for lid in LIDS:
        key(rig, lid, "scale", [(f, sc) for f, sc, _ in frames])
        key(rig, lid, "rotation_euler", [(f, (rx, 0, 0)) for f, _, rx in frames])


def eyes(rig, frames):
    for eye in EYES:
        key(rig, eye, "scale", frames)


def blink(rig, start):
    eyes(rig, [(start, (1, 1, 1)), (start + 2, EYE_CLOSED), (start + 4, (1, 1, 1))])
    lids(rig, [(start, HIDDEN, 0), (start + 1, (1, 1, 1), 0), (start + 3, (1, 1, 1), 0), (start + 4, HIDDEN, 0)])


def tail_wave(rig, frames, period, amp_base, amp_tip, phase=0.5, step=2):
    n = len(TAIL_BONES)
    for i, bone in enumerate(TAIL_BONES):
        amp = amp_base + (amp_tip - amp_base) * i / (n - 1)
        keys = []
        for f in range(1, frames + 1, step):
            t = 2 * math.pi * (f - 1) / period - i * phase
            keys.append((f, (0, 0, amp * math.sin(t))))
        keys.append((frames + 1, keys[0][1]))
        key(rig, bone, "rotation_euler", keys)


def anim_idle(rig):
    tail_wave(rig, 96, 96, 0.003, 0.015)
    key(rig, "Ear.R", "rotation_euler", [(1, (0, 0, 0)), (44, (0, 0, 0)), (46, (0.15, 0, 0)), (50, (0, 0, 0)), (97, (0, 0, 0))])
    key(rig, "Ear.L", "rotation_euler", [(1, (0, 0, 0)), (78, (0, 0, 0)), (80, (0.1, 0, 0)), (85, (0, 0, 0)), (97, (0, 0, 0))])
    eyes(rig, [(1, (1, 1, 1)), (97, (1, 1, 1))])
    lids(rig, [(1, HIDDEN, 0), (97, HIDDEN, 0)])
    blink(rig, 60)


def anim_blink(rig):
    blink(rig, 1)


def anim_happy(rig):
    tail_wave(rig, 36, 18, 0.01, 0.04, step=1)
    eyes(rig, [(1, (1, 1, 1)), (5, EYE_CLOSED), (31, EYE_CLOSED), (35, (1, 1, 1))])
    lids(rig, [(1, HIDDEN, 0), (5, (1, 1, 1), 0), (31, (1, 1, 1), 0), (35, HIDDEN, 0)])
    for ear in ("Ear.L", "Ear.R"):
        key(rig, ear, "rotation_euler", [(1, (0, 0, 0)), (10, (0.1, 0, 0)), (28, (0.1, 0, 0)), (37, (0, 0, 0))])


def closed_eyes(rig, end):
    eyes(rig, [(1, EYE_CLOSED), (end, EYE_CLOSED)])
    lids(rig, [(1, (1, 1, 1), 0), (end, (1, 1, 1), 0)])
    for ear in ("Ear.L", "Ear.R"):
        key(rig, ear, "rotation_euler", [(1, (-0.12, 0, 0)), (end, (-0.12, 0, 0))])


def anim_sleep(rig):
    closed_eyes(rig, 121)
    tail_wave(rig, 120, 120, 0.002, 0.012)


def anim_lie(rig):
    """Dormida sobre la cama: sentada, patitas abajo y la cola alrededor."""
    end = 121
    closed_eyes(rig, end)
    for side in ("L", "R"):
        key(rig, f"FrontLeg.{side}", "rotation_euler", [(1, (-0.6, 0, 0)), (end, (-0.6, 0, 0))])
    key(rig, "Head", "rotation_euler", [(1, (0.08, 0, 0.1)), (end, (0.08, 0, 0.1))])
    tail_wave(rig, 120, 120, 0.002, 0.012)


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
    for lid in LIDS:
        rig.pose.bones[lid].scale = HIDDEN


# ----------------------------------------------------------------------------
# Principal
# ----------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body, hi = build_body()
    collar = build_collar()
    if "--shape" in sys.argv:
        bpy.data.objects.remove(hi, do_unlink=True)
        shape_preview([body] + collar)
        return
    paint_fur(hi)
    bake_fur(body, hi)
    face = build_face()
    rig = build_armature()
    skin(body, face, [], collar, rig)
    build_animations(rig)
    os.makedirs(os.path.dirname(GLB_OUT), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND_OUT)
    bpy.ops.export_scene.gltf(filepath=GLB_OUT, export_format="GLB", export_skins=True, export_animations=True,
                              export_animation_mode="ACTIONS")
    print(f"Caras del cuerpo: {len(body.data.polygons)}")
    if "--render" in sys.argv:
        # El exportador deja aplicada la última animación; volver a la pose de reposo
        rig.animation_data.action = None
        reset_pose(rig)
        for lid in LIDS:
            rig.pose.bones[lid].scale = HIDDEN
        bpy.context.view_layer.update()
        render_views("final")
        bpy.context.scene.render.filepath = PREVIEW_OUT


main()
