# OpenAirfix Rozszerzona — Etap 289 (E8) [rozszerzenie, zasób własny]
# Model śmigłowca AcHoverfly (wzorowany na Sikorsky R-4 „Hoverfly”, 1943) w stylu plastikowego modelu do sklejania,
# w skali samolotów gry (Spitfire: rozpiętość ≈ 0.6 j., długość ≈ 0.5 j.). Budowany skryptem w Blenderze (bpy):
#   python3 hoverfly.py <katalog_tekstur> <plik.glb>
# Układ Blendera: nos −Y, góra +Z, lewa burta +X → po eksporcie glTF (Godot): nos +Z, góra +Y, lewa burta +X —
# tak jak modele samolotów portu (śmigło Spitfire'a przy z = +0.245).
# Węzły dla gry: „rotor” (wirnik główny: rotor1 łopaty, rotor2 tarcza rozmycia, oś Y), „rotor_tail” (wirnik ogonowy:
# rotor_tail1 / rotor_tail2, oś X), „pilot”, „canopyout” (szyba), punkty uzbrojenia jak w modelach gry:
# mgun_left0 / mgun_right0, rocket_*0, bomb_*0, cannon_*0, special0. Materiały mają extras ccf_color1 = 0.25
# (jak materiały samolotów gry — kolor otoczenia w shaderze oświetlenia wierzchołków).
import math
import sys
from pathlib import Path

import bpy
import bmesh  # po bpy (moduł Blendera)
from mathutils import Matrix, Vector

TEX = Path(sys.argv[-2]).resolve()
OUT = Path(sys.argv[-1]).resolve()

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
col = scene.collection
MATS = {}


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
    col.objects.link(o)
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
    col.objects.link(e)
    if parent:
        e.parent = parent
    return e


olive = mat("oliwka", "oliwka")
fabric = mat("oliwka_plotno", "oliwka_plotno")
grey = mat("szary", "szary")
metal = mat("metal", "metal", rough=0.4, metal=0.3)
rubber = mat("guma", "guma", rough=0.9)
glass = mat("szyba", "szyba", rough=0.1, alpha=True)
blade = mat("lopata", "lopata", rough=0.5)
disc = mat("tarcza", "tarcza", alpha=True)
star = mat("kalkomania", "gwiazda", rough=0.35, alpha=True)
pilotm = mat("pilot", "pilot", rough=0.8)

# --- kadłub: kabina (spód oliwkowy + oszklenie z przodu i u góry), część silnikowa, belka ogonowa (płótno)
CAB_C, CAB_R = (0.0, -0.085, 0.012), (0.036, 0.062, 0.045)
cab = ellipsoid("cabin", CAB_C, CAB_R, olive, cut=lambda v: not (v.y < -0.2 and v.z > -0.3))
glz = ellipsoid("canopyout", CAB_C, (CAB_R[0] * 1.01, CAB_R[1] * 1.01, CAB_R[2] * 1.01), glass,
                cut=lambda v: v.y < -0.05 and v.z > -0.45)
uv_box(cab, 0.12)
uv_box(glz, 0.12)
eng = loft("body", [
    (-0.03, 0.010, 0.036, 0.046),
    (0.02, 0.016, 0.034, 0.042),
    (0.06, 0.024, 0.026, 0.032),
], olive)
uv_box(eng, 0.12)
boom = loft("boom", [
    (0.055, 0.025, 0.024, 0.028),
    (0.16, 0.030, 0.016, 0.018),
    (0.27, 0.034, 0.010, 0.011),
    (0.305, 0.036, 0.009, 0.009),
], fabric)
uv_box(boom, 0.1)
# płetwa pod końcem belki i płoza ogonowa
fin = box("fin", (0.0, 0.285, 0.018), (0.003, 0.03, 0.03), olive)
uv_box(fin, 0.1)
# wloty powietrza silnika (żaluzje) — paski ciemnego metalu po bokach
for side, sx in (("l", 1), ("r", -1)):
    for k in range(4):
        lv = box(f"louver_{side}{k}", (sx * 0.0345, 0.005 + k * 0.012, 0.03), (0.002, 0.008, 0.02), metal)
        uv_box(lv, 0.1)
# maszt i piasta wirnika głównego
mast = cyl("mast", (0.0, -0.035, 0.075), 0.006, 0.05, "z", metal)
uv_box(mast, 0.1)
ROT_C = (0.0, -0.035, 0.103)
rotor = empty("rotor", ROT_C)
hub = cyl("hub", (0.0, 0.0, 0.0), 0.012, 0.01, "z", metal)
hub.parent = rotor
uv_box(hub, 0.1)
# łopaty: trzy, co 120°, z żółtymi końcówkami (tekstura wzdłuż łopaty)
bm = bmesh.new()
for k in range(3):
    a = k * 2 * math.pi / 3
    ca, sa = math.cos(a), math.sin(a)
    L, ch, th = 0.26, 0.009, 0.0015
    quad = [(0.012, -ch, th), (L, -ch * 0.8, th), (L, ch * 0.8, th), (0.012, ch, th),
            (0.012, -ch, -th), (L, -ch * 0.8, -th), (L, ch * 0.8, -th), (0.012, ch, -th)]
    vs = [bm.verts.new((x * ca - y * sa, x * sa + y * ca, z)) for (x, y, z) in quad]
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7), (1, 5, 6, 2)):
        bm.faces.new([vs[i] for i in f])
bm.verts.ensure_lookup_table()
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        r = math.hypot(lp.vert.co.x, lp.vert.co.y)
        lp[uvl].uv = (r / 0.26, 0.5 + lp.vert.co.z * 50)
blades = obj_from_bm("rotor1", bm, blade, parent=rotor)
# tarcza rozmycia
bm = bmesh.new()
bmesh.ops.create_circle(bm, segments=32, radius=0.262, cap_ends=True)
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        lp[uvl].uv = (0.5 + lp.vert.co.x / 0.524, 0.5 + lp.vert.co.y / 0.524)
obj_from_bm("rotor2", bm, disc, parent=rotor)

# wirnik ogonowy (prawa burta, oś X)
TR_C = (-0.014, 0.305, 0.040)
rtail = empty("rotor_tail", TR_C)
bm = bmesh.new()
for k in range(3):
    a = k * 2 * math.pi / 3
    ca, sa = math.cos(a), math.sin(a)
    L, ch, th = 0.042, 0.005, 0.001
    quad = [(0.004, -ch, th), (L, -ch, th), (L, ch, th), (0.004, ch, th),
            (0.004, -ch, -th), (L, -ch, -th), (L, ch, -th), (0.004, ch, -th)]
    # łopata w płaszczyźnie YZ (obrót wokół X)
    vs = [bm.verts.new((z, x * ca - y * sa, x * sa + y * ca)) for (x, y, z) in quad]
    for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7), (1, 5, 6, 2)):
        bm.faces.new([vs[i] for i in f])
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        r = math.hypot(lp.vert.co.y, lp.vert.co.z)
        lp[uvl].uv = (r / 0.042, 0.5)
obj_from_bm("rotor_tail1", bm, blade, parent=rtail)
bm = bmesh.new()
bmesh.ops.create_circle(bm, segments=20, radius=0.043, cap_ends=True)
bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"), verts=bm.verts)
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        lp[uvl].uv = (0.5 + lp.vert.co.y / 0.086, 0.5 + lp.vert.co.z / 0.086)
obj_from_bm("rotor_tail2", bm, disc, parent=rtail)
tr_hub = cyl("tail_hub", (0.0, 0.0, 0.0), 0.004, 0.008, "x", metal)
tr_hub.parent = rtail

# podwozie: dwa koła główne na zastrzałach, koło ogonowe
for side, sx in (("l", 1), ("r", -1)):
    w = cyl(f"wheel_{side}", (sx * 0.072, -0.055, -0.062), 0.018, 0.009, "x", rubber)
    uv_box(w, 0.05)
    cyl(f"hubcap_{side}", (sx * 0.0765, -0.055, -0.062), 0.008, 0.002, "x", grey)
    strut(f"strut_{side}a", (sx * 0.072, -0.055, -0.062), (sx * 0.028, -0.085, -0.02), 0.0025, metal)
    strut(f"strut_{side}b", (sx * 0.072, -0.055, -0.062), (sx * 0.028, -0.02, -0.015), 0.0025, metal)
    strut(f"strut_{side}c", (sx * 0.072, -0.055, -0.062), (sx * 0.03, -0.055, 0.03), 0.003, metal)
cyl("wheel_t", (0.0, 0.29, -0.012), 0.009, 0.006, "x", rubber)
strut("strut_t", (0.0, 0.29, -0.012), (0.0, 0.275, 0.025), 0.002, metal)

# pilot w kabinie
ellipsoid("pilot", (0.0, -0.095, 0.022), (0.011, 0.011, 0.013), pilotm, seg=12, ring=8)

# kalkomanie: gwiazda z belkami na obu bokach belki ogonowej (cienkie płytki tuż nad powierzchnią)
for side, sx in (("l", 1), ("r", -1)):
    bm = bmesh.new()
    w, h = 0.05, 0.025
    y0, z0 = 0.125, 0.029
    xx = sx * 0.0215
    vs = [bm.verts.new((xx, y0 - w / 2, z0 - h / 2)), bm.verts.new((xx, y0 + w / 2, z0 - h / 2)),
          bm.verts.new((xx, y0 + w / 2, z0 + h / 2)), bm.verts.new((xx, y0 - w / 2, z0 + h / 2))]
    f = bm.faces.new(vs if sx > 0 else list(reversed(vs)))
    uvl = bm.loops.layers.uv.new("UVMap")
    for lp in f.loops:
        u = (lp.vert.co.y - (y0 - w / 2)) / w
        if sx < 0:
            u = 1.0 - u
        lp[uvl].uv = (u, 0.25 + 0.5 * (lp.vert.co.z - (z0 - h / 2)) / h)
    obj_from_bm(f"decal_star_{side}", bm, star)

# punkty uzbrojenia (nazwy jak w modelach samolotów gry; broń przy zastrzałach podwozia)
for side, sx in (("left", 1), ("right", -1)):
    empty(f"mgun_{side}0", (sx * 0.045, -0.11, -0.03))
    empty(f"cannon_{side}0", (sx * 0.05, -0.1, -0.035))
    empty(f"rocket_{side}0", (sx * 0.06, -0.07, -0.04))
    empty(f"bomb_{side}0", (sx * 0.03, -0.05, -0.045))
empty("special0", (0.0, -0.06, -0.05))

# Etap 292: miejsca naklejek (pokój malowania, ustawienia gracza): góra belki ogonowej (2), spód kadłuba (2), boki belki
import modele_lib as ML  # noqa: E402
for nm, c, k in (("stickertop_1", (0.0, 0.09, 0.050), "top"), ("stickertop_2", (0.0, 0.19, 0.046), "top"),
                 ("stickerbot_1", (0.0, -0.05, -0.025), "bot"), ("stickerbot_2", (0.0, 0.02, -0.026), "bot"),
                 ("stickertail_1", (0.013, 0.21, 0.032), "tail_l"), ("stickertail_2", (-0.013, 0.21, 0.032), "tail_r")):
    ML.sticker(nm, c, k)
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_extras=True, export_yup=True,
                          export_apply=True, export_materials="EXPORT")
print("zapisano", OUT, "obiekty:", len(col.objects))
