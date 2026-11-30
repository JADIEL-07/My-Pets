"""Ojos y parpadeo estilo Talking Tom para una mascota de My Pets.

Configuración aprobada con la gatita (noviembre 2026). Sirve para cualquier
mascota nueva generada con Hunyuan3D (modelo con los ojos PINTADOS en la textura).

Idea: los ojos abiertos son los de la textura. Para parpadear se cambia de
dibujo: delante de cada ojo hay dos láminas pegadas a la cara (entrecerrado y
cerrado), con su propia imagen plana vista de frente. Los huesos Lid.X (cerrado)
y LidLow.X (entrecerrado) las muestran con escala 1 y las esconden con 0.01,
con claves CONSTANTES (cambio instantáneo de dibujo).

Uso (en Blender, con la mascota ya rigueada, en reposo):
    exec(open(r".../eye_blink_pipeline.py", encoding="utf-8").read())
    run(CONFIG)                   # pasos 1-3 (Blender)
    # paso 4 (pintar dibujos) se hace fuera de Blender con paint_eyes() (OpenCV)
    apply_images(CONFIG)          # paso 5
    key_blinks(CONFIG)            # paso 6

Ajustar CONFIG para cada mascota: centros de los ojos y semiejes (en metros,
modelo de 1 m de alto mirando a -Y) y el contorno real del ojo pintado medido
en la imagen frontal (EYE_PX, EA/EB en píxeles de 512).
"""
import math
import os

import numpy as np

CONFIG = {
    "mesh": "Kitten",                 # malla del cuerpo (con UV y textura de piel)
    "rig": "Armature",
    "eyes": {"L": (0.08, -0.235, 0.66), "R": (-0.155, -0.235, 0.66)},  # centro aprox. de cada ojo
    "A": 0.112, "B": 0.106,           # semiejes aprox. del ojo (m)
    "K": 1.15,                        # margen de la imagen frontal alrededor del ojo
    "N": 512,                         # resolución de la imagen frontal
    # contorno real del ojo pintado en la imagen frontal (px): centro y semiejes
    "EYE_PX": {"L": (284, 268), "R": (228, 268)}, "EA": 166, "EB": 160,
    "out_dir": r"C:\Users\JADIEL\Desktop\Mis Proyectos\My Pets\blender\pets",
    "patch_offset": 0.006,            # separación lámina-cara (m): evita parpadeos de profundidad en Godot
}


# --------------------------------------------------------------------------
# Blender
# --------------------------------------------------------------------------
def _eye_world(cfg, s):
    import mathutils
    c = mathutils.Vector(cfg["eyes"][s])
    A, B, K, N = cfg["A"], cfg["B"], cfg["K"], cfg["N"]
    px, py = cfg["EYE_PX"][s]
    ex = c.x - A * K + 2 * A * K * px / N
    ez = c.z + B * K - 2 * B * K * py / N
    return ex, ez, 2 * A * K * cfg["EA"] / N, 2 * B * K * cfg["EB"] / N


def smooth_sockets(cfg, iterations=40):
    """Paso 1: alisa el relieve de la cuenca alrededor de cada ojo (evita que el
    ojo cerrado parezca un hueco o que 'se salga')."""
    import bmesh
    import bpy
    from mathutils import Vector
    me = bpy.data.objects[cfg["mesh"]].data
    bm = bmesh.new()
    bm.from_mesh(me)
    wts = {}
    for v in bm.verts:
        for s in cfg["eyes"]:
            ex, ez, ra, rb = _eye_world(cfg, s)
            if v.co.y < -0.12:
                r = math.hypot((v.co.x - ex) / (ra / 1.06 * 1.0), (v.co.z - ez) / (rb / 1.06))
                if r < 1.45:
                    wts[v] = max(wts.get(v, 0), 1.0 if r < 1.15 else (1.45 - r) / 0.3)
    for _ in range(iterations):
        new = {v: v.co.lerp(sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges), 0.5 * w)
               for v, w in wts.items()}
        for v, p in new.items():
            v.co = p
    bm.to_mesh(me)
    bm.free()
    me.update()


def front_images(cfg):
    """Paso 2: guarda una imagen frontal (N×N) de la piel alrededor de cada ojo:
    eyefront_L.png / eyefront_R.png en out_dir."""
    import bpy
    from mathutils import Vector, geometry
    o = bpy.data.objects[cfg["mesh"]]
    me = o.data
    uvl = me.uv_layers.active.data
    src = next(n.image for n in me.materials[0].node_tree.nodes if n.type == "TEX_IMAGE")
    W, H = src.size
    px = np.array(src.pixels[:], dtype=np.float32).reshape(H, W, 4)
    A, B, K, N = cfg["A"], cfg["B"], cfg["K"], cfg["N"]
    for s, c in cfg["eyes"].items():
        c = Vector(c)
        out = np.ones((N, N, 4), np.float32)
        for j in range(N):
            z = c.z - B * K + 2 * B * K * (j + 0.5) / N
            for i in range(N):
                x = c.x - A * K + 2 * A * K * (i + 0.5) / N
                hit, loc, _, fi = o.ray_cast(Vector((x, -2, z)), Vector((0, 1, 0)))
                if not hit:
                    continue
                L = list(me.polygons[fi].loop_indices)[:3]
                P = [me.vertices[me.loops[l].vertex_index].co for l in L]
                U = [uvl[l].uv.to_3d() for l in L]
                u = geometry.barycentric_transform(loc, *P, *U)
                out[j, i] = px[int(u.y * H) % H, int(u.x * W) % W]
        img = bpy.data.images.new(f"eyefront_{s}", N, N)
        img.pixels[:] = out.ravel()
        img.filepath_raw = os.path.join(cfg["out_dir"], f"eyefront_{s}.png")
        img.file_format = "PNG"
        img.save()


def make_patches(cfg):
    """Paso 3: crea EyeClosedX / EyeHalfX: copia de la cara alrededor del ojo,
    separada patch_offset hacia delante, con UV planas (vista frontal), unidas
    a los huesos Lid.X (cerrado) y LidLow.X (entrecerrado)."""
    import bmesh
    import bpy
    from mathutils import Matrix, Vector
    o = bpy.data.objects[cfg["mesh"]]
    rig = bpy.data.objects[cfg["rig"]]
    A, B, K = cfg["A"], cfg["B"], cfg["K"]
    for kind, bone in (("Closed", "Lid"), ("Half", "LidLow")):
        for s, c in cfg["eyes"].items():
            c = Vector(c)
            name = f"Eye{kind}{s}"
            if name in bpy.data.objects:
                bpy.data.objects.remove(bpy.data.objects[name])
            bm = bmesh.new()
            bm.from_mesh(o.data)
            keep = {f for f in bm.faces if ((f.calc_center_median().x - c.x) / (A * 1.08)) ** 2
                    + ((f.calc_center_median().z - c.z) / (B * 1.08)) ** 2 < 1 and f.calc_center_median().y < c.y + 0.06}
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f not in keep], context="FACES")
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
            for v in bm.verts:
                v.co.y -= cfg["patch_offset"]
            uv = bm.loops.layers.uv.active or bm.loops.layers.uv.new("UVMap")
            for f in bm.faces:
                for lp in f.loops:
                    p = lp.vert.co
                    lp[uv].uv = ((p.x - (c.x - A * K)) / (2 * A * K), (p.z - (c.z - B * K)) / (2 * B * K))
            me = bpy.data.meshes.new(name)
            bm.to_mesh(me)
            bm.free()
            ob = bpy.data.objects.new(name, me)
            bpy.context.scene.collection.objects.link(ob)
            ob.parent = rig
            ob.parent_type = "BONE"
            ob.parent_bone = f"{bone}.{s}"
            bb = rig.data.bones[f"{bone}.{s}"]
            ob.matrix_parent_inverse = (rig.matrix_world @ bb.matrix_local @ Matrix.Translation((0, bb.length, 0))).inverted()


def apply_images(cfg):
    """Paso 5: asigna eye_closed_X.png / eye_half_X.png a las láminas."""
    import bpy
    for kind, f in (("Closed", "closed"), ("Half", "half")):
        for s in cfg["eyes"]:
            ob = bpy.data.objects[f"Eye{kind}{s}"]
            m = bpy.data.materials.get(f"Eye{kind}{s}") or bpy.data.materials.new(f"Eye{kind}{s}")
            m.use_nodes = True
            nt = m.node_tree
            bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
            t = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None) or nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(os.path.join(cfg["out_dir"], f"eye_{f}_{s}.png"), check_existing=True)
            t.extension = "EXTEND"
            nt.links.new(t.outputs["Color"], bs.inputs["Base Color"])
            bs.inputs["Roughness"].default_value = 0.6
            bs.inputs["Metallic"].default_value = 0.0
            ob.data.materials.clear()
            ob.data.materials.append(m)


def key_blinks(cfg):
    """Paso 6: claves del parpadeo (abierto → medio 3f → cerrado 5f → medio 4f → abierto)."""
    import bpy
    rig = bpy.data.objects[cfg["rig"]]
    pb = rig.pose.bones
    H, S1 = (0.01, 0.01, 0.01), (1, 1, 1)
    OPEN = {"Lid": H, "LidLow": H}
    HALF = {"Lid": H, "LidLow": S1}
    SHUT = {"Lid": S1, "LidLow": H}

    def curves(act):
        for layer in act.layers:
            for st in layer.strips:
                for cb in st.channelbags:
                    for fc in list(cb.fcurves):
                        if fc.data_path.startswith(('pose.bones["Lid.', 'pose.bones["LidLow.')):
                            yield cb, fc

    def rekey(act, keys):
        for cb, fc in list(curves(act)):
            cb.fcurves.remove(fc)
        rig.animation_data.action = act
        for f, st in keys:
            for s in cfg["eyes"]:
                for n, sc in st.items():
                    b = pb[f"{n}.{s}"]
                    b.scale = sc
                    b.keyframe_insert("scale", frame=f)
        for _, fc in curves(act):
            for k in fc.keyframe_points:
                k.interpolation = "CONSTANT"

    def blink(s):
        return [(s, HALF), (s + 3, SHUT), (s + 8, HALF), (s + 12, OPEN)]

    acts = bpy.data.actions
    if "Blink" in acts:
        rekey(acts["Blink"], [(1, OPEN)] + blink(2) + [(16, OPEN)])
    if "Idle" in acts:
        rekey(acts["Idle"], [(1, OPEN)] + blink(58) + [(97, OPEN)])
    if "Happy" in acts:
        rekey(acts["Happy"], [(1, OPEN), (3, HALF), (6, SHUT), (31, HALF), (35, OPEN), (37, OPEN)])
    for n in ("Sleep", "Lie", "Pet"):
        if n in acts:
            last = int(acts[n].frame_range[1])
            rekey(acts[n], [(1, SHUT), (last, SHUT)])
    rig.animation_data.action = None


def run(cfg=CONFIG):
    smooth_sockets(cfg)
    front_images(cfg)
    make_patches(cfg)


# --------------------------------------------------------------------------
# Fuera de Blender (Python con OpenCV, p. ej. el .venv de Hunyuan3D)
# --------------------------------------------------------------------------
def paint_eyes(cfg=CONFIG):
    """Paso 4: pinta eye_closed_X.png y eye_half_X.png a partir de eyefront_X.png.
    Relleno de pelaje difuminado sobre TODO el ojo (incluido el blanco y el
    contorno) y línea de pestañas a lo largo del borde INFERIOR del ojo real
    (cerrado) o del borde del párpado a media altura (entrecerrado)."""
    import cv2
    N, EA, EB = cfg["N"], cfg["EA"], cfg["EB"]
    col = (30, 22, 20)

    def stroke(img, pts):
        n = len(pts) - 1
        top, bot = [], []
        for k, (x, y) in enumerate(pts):
            w = 2.5 + 8 * math.sin(math.pi * k / n) ** 0.6
            x2, y2 = pts[min(k + 1, n)]
            x1, y1 = pts[max(k - 1, 0)]
            L = math.hypot(x2 - x1, y2 - y1)
            nx, ny = -(y2 - y1) / L, (x2 - x1) / L
            top.append((x + nx * w, y + ny * w))
            bot.append((x - nx * w, y - ny * w))
        cv2.fillPoly(img, [np.array(top + bot[::-1], np.int32)], col, cv2.LINE_AA)

    for s in cfg["eyes"]:
        im = cv2.imread(os.path.join(cfg["out_dir"], f"eyefront_{s}.png"))
        ex, ey = cfg["EYE_PX"][s]
        hard = np.zeros((N, N), np.uint8)
        cv2.ellipse(hard, (ex, ey), (int(EA * 1.17), int(EB * 1.17)), 0, 0, 360, 255, -1)
        sm = cv2.resize(im, (128, 128))
        ms = cv2.resize(cv2.dilate(hard, np.ones((9, 9), np.uint8)), (128, 128), interpolation=cv2.INTER_NEAREST)
        fur = cv2.inpaint(sm, ms, 20, cv2.INPAINT_TELEA)
        fur = cv2.GaussianBlur(cv2.resize(fur, (N, N), interpolation=cv2.INTER_CUBIC), (0, 0), 6)
        # cerrado
        soft = np.clip(cv2.GaussianBlur(hard, (0, 0), 14)[..., None] / 255.0 * 1.25, 0, 1)
        closed = (im * (1 - soft) + fur * soft).astype(np.uint8)
        stroke(closed, [(ex + EA * 0.9 * math.cos(t), ey - EB * 0.9 * math.sin(t))
                        for t in np.radians(np.linspace(200, 340, 81))])
        cv2.imwrite(os.path.join(cfg["out_dir"], f"eye_closed_{s}.png"), closed)
        # entrecerrado
        lid = [(ex + EA * 1.02 * math.cos(t), ey + EB * 0.05 - EB * 0.28 * math.sin(t))
               for t in np.radians(np.linspace(180, 360, 60))]
        up = np.zeros((N, N), np.uint8)
        cv2.fillPoly(up, [np.array(lid + [(lid[-1][0], 0), (lid[0][0], 0)], np.int32)], 255)
        up = cv2.bitwise_and(up, hard)
        us = cv2.GaussianBlur(up, (0, 0), 3)[..., None] / 255.0
        half = (im * (1 - us) + fur * us).astype(np.uint8)
        stroke(half, lid[5:-5])
        cv2.imwrite(os.path.join(cfg["out_dir"], f"eye_half_{s}.png"), half)
