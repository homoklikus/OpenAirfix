# OpenAirfix Rozszerzona — wspólne funkcje skryptów modeli (Blender bpy) [rozszerzenie, Etap 291]
# Układ Blendera: nos −Y, góra +Z, lewa burta +X → glTF / Godot: nos +Z, góra +Y, lewa burta +X.
import math
from pathlib import Path

import bpy
import bmesh  # po bpy (moduł Blendera)
from mathutils import Matrix, Vector

TEX = Path(".")
MATS = {}


def start(tex_dir):
    global TEX
    TEX = Path(tex_dir).resolve()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()


def col():
    return bpy.context.scene.collection


def mat(name, tex, rough=0.55, alpha=False, metal=0.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    img = bpy.data.images.load(str(TEX / f"{tex}.png"))
    tn = nt.nodes.new("ShaderNodeTexImage")
    tn.image = img
    nt.links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        nt.links.new(tn.outputs["Alpha"], bsdf.inputs["Alpha"])
        m.blend_method = "BLEND" if hasattr(m, "blend_method") else None
        m.surface_render_method = "BLENDED"
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    m["ccf_color1"] = [0.25, 0.25, 0.25]
    MATS[name] = m
    return m


def obj_from_bm(name, bm, material, smooth=False, parent=None):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    col().objects.link(o)
    me.materials.append(material)
    if smooth:
        for p in me.polygons:
            p.use_smooth = True
    if parent:
        o.parent = parent
    return o


def uv_box(o, size):
    """rzut sześcienny UV (wzór farby powtarza się co `size` j.)"""
    me = o.data
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uv = me.uv_layers.active.data
    mw = o.matrix_world
    for p in me.polygons:
        n = p.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in p.loop_indices:
            v = mw @ me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                u, w = v.y, v.z
            elif ax == 1:
                u, w = v.x, v.z
            else:
                u, w = v.x, v.y
            uv[li].uv = (u / size, w / size)


def ellipsoid(name, c, r, material, seg=24, ring=14, cut=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=ring, radius=1.0)
    if cut:   # warunek na kuli jednostkowej (przed skalowaniem)
        dead = [v for v in bm.verts if not cut(v.co)]
        bmesh.ops.delete(bm, geom=dead, context="VERTS")
    bmesh.ops.scale(bm, vec=Vector(r), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(c), verts=bm.verts)
    return obj_from_bm(name, bm, material, smooth=True)


def loft(name, sections, material, smooth=True, cap=True):
    """sekcje: (y, środek_z, półszerokość, półwysokość) — przekrój zaokrąglony (8 boków)"""
    bm = bmesh.new()
    rings = []
    n = 12
    for (y, cz, hw, hh) in sections:
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n
            ring.append(bm.verts.new((hw * math.cos(a), y, cz + hh * math.sin(a))))
        rings.append(ring)
    for k in range(len(rings) - 1):
        for i in range(n):
            a, b = rings[k][i], rings[k][(i + 1) % n]
            c, d = rings[k + 1][(i + 1) % n], rings[k + 1][i]
            bm.faces.new((a, b, c, d))
    if cap:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj_from_bm(name, bm, material, smooth=smooth)


def box(name, c, s, material, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(s), verts=bm.verts)
    if rot is not None:
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=rot, verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(c), verts=bm.verts)
    return obj_from_bm(name, bm, material)


def cyl(name, c, r, depth, axis, material, seg=16, smooth=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=depth)
    if axis == "x":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"), verts=bm.verts)
    elif axis == "y":
        bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"), verts=bm.verts)
    bmesh.ops.translate(bm, vec=Vector(c), verts=bm.verts)
    return obj_from_bm(name, bm, material, smooth=smooth)


def strut(name, a, b, r, material):
    a, b = Vector(a), Vector(b)
    d = b - a
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=8, radius1=r, radius2=r, depth=d.length)
    rot = d.to_track_quat("Z", "Y").to_matrix()
    bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=rot, verts=bm.verts)
    bmesh.ops.translate(bm, vec=(a + b) / 2, verts=bm.verts)
    return obj_from_bm(name, bm, material, smooth=True)


def empty(name, c, parent=None):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = 0.02
    e.location = c
    col().objects.link(e)
    if parent:
        e.parent = parent
    return e




# Etap 292: węzły naklejek jak w modelach samolotów gry (stickertop_1/_2, stickerbot_1/_2, stickertail_1/_2).
# Osie węzłów w układzie Godota zmierzone na AcSpitfire / AcBf109 (oś Z = kierunek rzutu w głąb powierzchni):
STICKER_AXES = {
    "top": ((-1, 0, 0), (0, 0, -1), (0, -1, 0)),
    "bot": ((-1, 0, 0), (0, 0, 1), (0, 1, 0)),
    "tail_l": ((0, 0, 1), (0, 1, 0), (-1, 0, 0)),
    "tail_r": ((0, 0, -1), (0, 1, 0), (1, 0, 0)),
}
# glTF = C · Blender (x, z, −y); węzeł w glTF ma macierz C · M_b · C⁻¹, więc M_b = C⁻¹ · B · C
_C = Matrix(((1, 0, 0), (0, 0, 1), (0, -1, 0)))


def sticker(name, c, kind):
    X, Y, Z = (Vector(v) for v in STICKER_AXES[kind])
    B = Matrix((X, Y, Z)).transposed()   # kolumny = osie węzła w Godocie
    e = empty(name, c)
    e.matrix_world = (_C.inverted() @ B @ _C).to_4x4() @ Matrix.Identity(4)
    e.location = c
    return e


def export(out):
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", export_extras=True, export_yup=True,
                              export_apply=True, export_materials="EXPORT")
    print("zapisano", out, "obiekty:", len(col().objects))
