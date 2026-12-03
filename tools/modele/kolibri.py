# OpenAirfix Rozszerzona — Etap 291 (E8) [rozszerzenie, zasób własny]
# Model śmigłowca AcKolibri (wzór: Flettner Fl 282 „Kolibri”, 1942 — dwa przeplatające się wirniki, otwarta kabina,
# silnik gwiazdowy w środku kadłuba) w stylu plastikowego modelu do sklejania, skala jak AcHoverfly (0.0448 j./m).
#   python3 kolibri.py <katalog_tekstur> <plik.glb>
# Węzły dla gry: „rotor” (lewy wirnik: rotor1 łopaty, rotor2 tarcza) i „rotor_b” (prawy, przeciwny kierunek:
# rotor_b1 / rotor_b2) — osie pochylone 12° na zewnątrz i 6° do przodu (oś obrotu = oś Y węzła), „pilot”,
# punkty broni jak w modelach gry. Góra kadłuba w kamuflażu RLM 70/71, spód RLM 65 (podział po normalnej ściany).
import math
import sys

import modele_lib as L
from modele_lib import bmesh, bpy, Matrix, Vector

L.start(sys.argv[-2])
OUT = sys.argv[-1]

camo = L.mat("rlm7071", "rlm7071")
blue = L.mat("rlm65", "rlm65")
metal = L.mat("metal", "metal", rough=0.4, metal=0.3)
rubber = L.mat("guma", "guma", rough=0.9)
inner = L.mat("wnetrze", "wnetrze", rough=0.8)
glass = L.mat("szyba", "szyba", rough=0.1, alpha=True)
blade = L.mat("lopata", "lopata", rough=0.5)
disc = L.mat("tarcza", "tarcza", alpha=True)
cross = L.mat("kalkomania", "krzyz", rough=0.35, alpha=True)
pilotm = L.mat("pilot", "pilot", rough=0.8)


def two_tone(o, size=0.1):
    """góra — kamuflaż, spód (normalna w dół) — RLM 65, jak malowanie modelu"""
    me = o.data
    me.materials.clear()
    me.materials.append(camo)
    me.materials.append(blue)
    for p in me.polygons:
        p.material_index = 1 if p.normal.z < -0.25 else 0
    L.uv_box(o, size)


# kadłub: gondola z otwartą kabiną (przód), część silnikowa, belka ogonowa
nose = L.loft("body", [
    (-0.135, -0.005, 0.012, 0.014),
    (-0.115, -0.006, 0.022, 0.026),
    (-0.07, -0.004, 0.026, 0.032),
    (-0.02, 0.002, 0.030, 0.036),
    (0.04, 0.004, 0.028, 0.032),
    (0.07, 0.008, 0.016, 0.018),
], camo)
two_tone(nose)
# wnętrze kabiny: wycięcie zaznaczone ciemną płytą i owiewką
cock = L.box("cockpit", (0.0, -0.088, 0.024), (0.034, 0.05, 0.006), inner)
L.uv_box(cock, 0.1)
ws = L.box("canopyout", (0.0, -0.116, 0.036), (0.032, 0.002, 0.02), glass, rot=Matrix.Rotation(0.5, 3, "X"))
L.uv_box(ws, 0.1)
L.ellipsoid("pilot", (0.0, -0.085, 0.042), (0.011, 0.011, 0.013), pilotm, seg=12, ring=8)
# silnik gwiazdowy pod wirnikami: osłona i żebra cylindrów
cowl = L.cyl("cowling", (0.0, 0.0, 0.0), 0.036, 0.05, "y", metal, seg=18)
cowl.location = (0.0, 0.0, 0.006)
for k in range(9):
    a = 2 * math.pi * k / 9
    fin = L.box(f"cylinder{k}", (0.038 * math.cos(a), 0.0, 0.006 + 0.038 * math.sin(a)), (0.008, 0.03, 0.008), metal)
    L.uv_box(fin, 0.05)
boom = L.loft("boom", [
    (0.06, 0.010, 0.016, 0.018),
    (0.13, 0.016, 0.010, 0.012),
    (0.175, 0.020, 0.006, 0.007),
], camo)
two_tone(boom)
# usterzenie: duży statecznik pionowy ze sterem i statecznik poziomy
fin_v = L.box("fin", (0.0, 0.17, 0.045), (0.003, 0.035, 0.055), camo)
two_tone(fin_v)
fin_h = L.box("stab", (0.0, 0.165, 0.02), (0.1, 0.025, 0.003), camo)
two_tone(fin_h)

# maszty i wirniki (lewy +X, prawy −X); oś obrotu = oś Z węzła w Blenderze = oś Y w grze
ROT_TILT, ROT_FWD = math.radians(12), math.radians(6)
for side, sx, nm in (("l", 1, "rotor"), ("r", -1, "rotor_b")):
    hub = Vector((sx * 0.026, -0.005, 0.118))
    base = Vector((sx * 0.012, -0.005, 0.03))
    L.strut(f"mast_{side}", base, hub, 0.004, metal)
    e = L.empty(nm, hub)
    e.rotation_euler = (ROT_FWD, sx * ROT_TILT, 0.0)
    h = L.cyl(f"hub_{side}", (0, 0, 0), 0.008, 0.008, "z", metal)
    h.parent = e
    bm = bmesh.new()
    phase = 0.0 if sx > 0 else math.pi / 2   # przeplatanie: łopaty prawego wirnika przesunięte o 90°
    for k in range(2):
        a = phase + k * math.pi
        ca, sa = math.cos(a), math.sin(a)
        R, ch, th = 0.265, 0.007, 0.0012
        quad = [(0.01, -ch, th), (R, -ch * 0.8, th), (R, ch * 0.8, th), (0.01, ch, th),
                (0.01, -ch, -th), (R, -ch * 0.8, -th), (R, ch * 0.8, -th), (0.01, ch, -th)]
        vs = [bm.verts.new((x * ca - y * sa, x * sa + y * ca, z)) for (x, y, z) in quad]
        for f in ((0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7), (1, 5, 6, 2)):
            bm.faces.new([vs[i] for i in f])
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp in f.loops:
            lp[uvl].uv = (math.hypot(lp.vert.co.x, lp.vert.co.y) / 0.265, 0.5)
    L.obj_from_bm(nm + "1", bm, blade, parent=e)
    bm = bmesh.new()
    bmesh.ops.create_circle(bm, segments=32, radius=0.267, cap_ends=True)
    uvl = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for lp in f.loops:
            lp[uvl].uv = (0.5 + lp.vert.co.x / 0.534, 0.5 + lp.vert.co.y / 0.534)
    L.obj_from_bm(nm + "2", bm, disc, parent=e)

# podwozie: dwa koła główne na wspornikach i przednie koło
for side, sx in (("l", 1), ("r", -1)):
    w = L.cyl(f"wheel_{side}", (sx * 0.048, 0.005, -0.058), 0.013, 0.008, "x", rubber)
    L.uv_box(w, 0.05)
    L.strut(f"strut_{side}a", (sx * 0.048, 0.005, -0.058), (sx * 0.02, -0.03, -0.02), 0.0022, metal)
    L.strut(f"strut_{side}b", (sx * 0.048, 0.005, -0.058), (sx * 0.02, 0.04, -0.015), 0.0022, metal)
    L.strut(f"strut_{side}c", (sx * 0.048, 0.005, -0.058), (sx * 0.024, 0.005, 0.0), 0.0025, metal)
L.cyl("wheel_n", (0.0, -0.118, -0.058), 0.01, 0.006, "x", rubber)
L.strut("strut_n", (0.0, -0.118, -0.058), (0.0, -0.11, -0.012), 0.0025, metal)

# kalkomanie: krzyż belkowy na bokach belki ogonowej
for side, sx in (("l", 1), ("r", -1)):
    bm = bmesh.new()
    s_ = 0.026
    y0, z0 = 0.11, 0.014
    xx = sx * 0.0125
    vs = [bm.verts.new((xx, y0 - s_ / 2, z0 - s_ / 2)), bm.verts.new((xx, y0 + s_ / 2, z0 - s_ / 2)),
          bm.verts.new((xx, y0 + s_ / 2, z0 + s_ / 2)), bm.verts.new((xx, y0 - s_ / 2, z0 + s_ / 2))]
    f = bm.faces.new(vs if sx > 0 else list(reversed(vs)))
    uvl = bm.loops.layers.uv.new("UVMap")
    for lp in f.loops:
        u = (lp.vert.co.y - (y0 - s_ / 2)) / s_
        lp[uvl].uv = (u if sx > 0 else 1 - u, (lp.vert.co.z - (z0 - s_ / 2)) / s_)
    L.obj_from_bm(f"decal_cross_{side}", bm, cross)

# punkty uzbrojenia (broń po bokach nosa i pod kadłubem)
for side, sx in (("left", 1), ("right", -1)):
    L.empty(f"mgun_{side}0", (sx * 0.03, -0.11, -0.02))
    L.empty(f"cannon_{side}0", (sx * 0.035, -0.1, -0.025))
    L.empty(f"rocket_{side}0", (sx * 0.045, -0.05, -0.035))
    L.empty(f"bomb_{side}0", (sx * 0.02, -0.03, -0.045))
L.empty("special0", (0.0, -0.04, -0.05))

# Etap 292: miejsca naklejek: góra belki (2), spód kadłuba (2), statecznik pionowy (ogon)
for nm, c, k in (("stickertop_1", (0.0, 0.085, 0.028), "top"), ("stickertop_2", (0.0, 0.135, 0.028), "top"),
                 ("stickerbot_1", (0.0, -0.06, -0.035), "bot"), ("stickerbot_2", (0.0, 0.0, -0.032), "bot"),
                 ("stickertail_1", (0.0015, 0.17, 0.045), "tail_l"), ("stickertail_2", (-0.0015, 0.17, 0.045), "tail_r")):
    L.sticker(nm, c, k)
L.export(OUT)
