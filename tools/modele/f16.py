# OpenAirfix Rozszerzona — Etap 293 (E8) [rozszerzenie, zasób własny]
# Model odrzutowca AcF16 (wzór: General Dynamics F-16 Fighting Falcon, 1978) w stylu plastikowego modelu do sklejania.
# Budowany w metrach i przeskalowany na końcu (K = 0.042 j./m: długość ≈ 0.63 j., rozpiętość ≈ 0.40 j. — jak Me262
# portu, 0.58 / 0.68 j.).   python3 f16.py <katalog_tekstur> <plik.glb>
# Węzły dla gry: punkty broni (mgun / cannon / rocket / bomb _left0 / _right0, special0), naklejki (stickertop / bot
# na skrzydłach, stickertail na stateczniku — osie jak w modelach gry), vapor_left1/2, vapor_right1/2 (końcówki
# skrzydeł, jak modele gry), „pilot”, „canopyout”. Bez śmigła (odrzutowiec, jak AcMe262 / AcKomet).
import math
import sys

import modele_lib as L
from modele_lib import bmesh, bpy, Matrix, Vector

K = 0.042
L.start(sys.argv[-2])
OUT = sys.argv[-1]

top = L.mat("f16_gora", "f16_gora", rough=0.6)
bot = L.mat("f16_spod", "f16_spod", rough=0.6)
dark = L.mat("dysza", "f16_dysza", rough=0.45, metal=0.4)
metal = L.mat("metal", "metal", rough=0.4, metal=0.3)
rubber = L.mat("guma", "guma", rough=0.9)
glass = L.mat("szyba", "szyba_f16", rough=0.1, alpha=True)
pilotm = L.mat("pilot", "pilot", rough=0.8)
decal = L.mat("kalkomania", "insygnia", rough=0.35, alpha=True)


def two_tone(o, size=1.5):
    """góra — szary średni, spód (normalna w dół) — szary jasny, jak malowanie modelu"""
    me = o.data
    me.materials.clear()
    me.materials.append(top)
    me.materials.append(bot)
    for p in me.polygons:
        p.material_index = 1 if p.normal.z < -0.2 else 0
    L.uv_box(o, size)
    return o


def plate(name, pts, z, th, vertical=False):
    """płyta o obrysie pts (x, y) na wysokości z i grubości th; vertical — obrys (y, z) w płaszczyźnie x = 0"""
    bm = bmesh.new()
    if vertical:
        a = [bm.verts.new((th / 2, y, zz)) for (y, zz) in pts]
        b = [bm.verts.new((-th / 2, y, zz)) for (y, zz) in pts]
    else:
        a = [bm.verts.new((x, y, z + th / 2)) for (x, y) in pts]
        b = [bm.verts.new((x, y, z - th / 2)) for (x, y) in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((a[i], b[i], b[j], a[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return two_tone(L.obj_from_bm(name, bm, top))


# kadłub: nos, kabina, szeroki kadłub zlany ze skrzydłem, część silnikowa (przekrój zaokrąglony)
body = L.loft("body", [
    (-7.5, 0.05, 0.04, 0.04),
    (-6.9, 0.08, 0.32, 0.32),
    (-5.6, 0.15, 0.52, 0.58),
    (-4.0, 0.2, 0.62, 0.72),
    (-2.5, 0.15, 0.82, 0.78),
    (-1.0, 0.05, 1.05, 0.8),
    (1.5, 0.0, 1.12, 0.8),
    (4.0, 0.0, 0.95, 0.74),
    (6.0, 0.05, 0.72, 0.65),
    (7.3, 0.05, 0.58, 0.56),
], top)
two_tone(body)
# wlot powietrza pod kadłubem i jego ciemne wnętrze
intake = L.loft("intake", [
    (-2.6, -0.78, 0.55, 0.38),
    (-1.0, -0.72, 0.6, 0.42),
    (1.5, -0.55, 0.65, 0.45),
    (2.8, -0.35, 0.55, 0.35),
], top)
two_tone(intake)
L.ellipsoid("intake_mouth", (0.0, -2.62, -0.78), (0.47, 0.02, 0.3), dark, seg=16, ring=8)
# kabina: owiewka kroplowa (złocista), pilot
L.ellipsoid("canopyout", (0.0, -4.3, 0.78), (0.42, 1.7, 0.62), glass, cut=lambda v: v.z > 0.0)
L.ellipsoid("pilot", (0.0, -4.15, 1.05), (0.17, 0.2, 0.2), pilotm, seg=12, ring=8)
# skrzydła z napływami (LERX): lewa burta +X, prawa −X (lustro)
WING = [(0.5, -4.4), (1.1, -1.0), (4.45, 2.55), (4.45, 3.6), (1.1, 4.0), (0.5, 4.0)]
STAB = [(0.5, 4.8), (1.0, 4.7), (3.0, 6.5), (3.0, 7.2), (1.0, 7.5), (0.5, 7.5)]
for side, sx in (("left", 1), ("right", -1)):
    plate(f"wing_{side}", [(sx * x, y) for (x, y) in (WING if sx > 0 else reversed(WING))], 0.1, 0.14)
    plate(f"stab_{side}", [(sx * x, y) for (x, y) in (STAB if sx > 0 else reversed(STAB))], 0.0, 0.1)
    # wyrzutnia i pocisk na końcówce skrzydła
    L.cyl(f"rail_{side}", (sx * 4.55, 3.0, 0.1), 0.06, 2.0, "y", metal, seg=8)
    m = L.cyl(f"missile_{side}", (sx * 4.55, 2.6, 0.1), 0.065, 2.9, "y", bot, seg=10)
    L.uv_box(m, 1.0)
    for k in range(4):   # stateczniki pocisku
        a = k * math.pi / 2
        L.box(f"mfin_{side}{k}", (sx * 4.55 + 0.12 * math.cos(a), 3.9, 0.1 + 0.12 * math.sin(a)),
              (0.02 + 0.14 * abs(math.cos(a)), 0.25, 0.02 + 0.14 * abs(math.sin(a))), metal)
    # płetwy brzuszne
    plate(f"ventral_{side}", [(4.5, -0.6), (5.9, -0.6), (6.0, -1.15), (5.0, -1.2)], 0, 0.06, vertical=True)
    bpy.data.objects[f"ventral_{side}"].location.x = sx * 0.55
# statecznik pionowy
plate("fin", [(3.4, 0.7), (6.2, 3.5), (7.1, 3.5), (7.4, 0.7)], 0, 0.12, vertical=True)
# dysza silnika
L.cyl("nozzle", (0.0, 7.65, 0.05), 0.55, 0.7, "y", dark, seg=20)
L.ellipsoid("nozzle_in", (0.0, 8.0, 0.05), (0.45, 0.02, 0.45), rubber, seg=16, ring=8)
# podwozie (wypuszczone, jak w modelu do sklejania)
L.strut("strut_n", (0.0, -2.1, -0.9), (0.0, -2.1, -1.9), 0.06, metal)
L.cyl("wheel_n", (0.0, -2.1, -1.95), 0.25, 0.18, "x", rubber)
for side, sx in (("l", 1), ("r", -1)):
    L.strut(f"strut_{side}", (sx * 0.9, 1.3, -0.6), (sx * 1.15, 1.3, -1.8), 0.07, metal)
    L.cyl(f"wheel_{side}", (sx * 1.2, 1.3, -1.85), 0.35, 0.22, "x", rubber)

# kalkomanie: insygnia na bokach kadłuba pod statecznikiem
for side, sx in (("l", 1), ("r", -1)):
    bm = bmesh.new()
    w, h = 1.3, 0.65
    y0, z0 = 4.4, 0.25
    xx = sx * 0.87
    vs = [bm.verts.new((xx, y0 - w / 2, z0 - h / 2)), bm.verts.new((xx, y0 + w / 2, z0 - h / 2)),
          bm.verts.new((xx, y0 + w / 2, z0 + h / 2)), bm.verts.new((xx, y0 - w / 2, z0 + h / 2))]
    f = bm.faces.new(vs if sx > 0 else list(reversed(vs)))
    uvl = bm.loops.layers.uv.new("UVMap")
    for lp in f.loops:
        u = (lp.vert.co.y - (y0 - w / 2)) / w
        lp[uvl].uv = (u if sx < 0 else 1 - u, 0.25 + 0.5 * (lp.vert.co.z - (z0 - h / 2)) / h)
    L.obj_from_bm(f"decal_ins_{side}", bm, decal)

# punkty uzbrojenia (działko przy nasadzie skrzydła, rakiety i bomby pod skrzydłami)
for side, sx in (("left", 1), ("right", -1)):
    L.empty(f"mgun_{side}0", (sx * 1.0, -2.5, 0.2))
    L.empty(f"cannon_{side}0", (sx * 1.1, -2.0, 0.15))
    L.empty(f"rocket_{side}0", (sx * 2.6, 2.0, -0.2))
    L.empty(f"bomb_{side}0", (sx * 1.8, 2.2, -0.4))
    L.empty(f"vapor_{side}1", (sx * 4.55, 1.1, 0.1))
    L.empty(f"vapor_{side}2", (sx * 4.55, 4.1, 0.1))
L.empty("special0", (0.0, 1.0, -1.0))
# naklejki: na skrzydłach (góra / spód) i stateczniku (ogon)
for nm, c, k in (("stickertop_1", (2.9, 2.4, 0.17), "top"), ("stickertop_2", (-2.9, 2.4, 0.17), "top"),
                 ("stickerbot_1", (2.9, 2.4, 0.03), "bot"), ("stickerbot_2", (-2.9, 2.4, 0.03), "bot"),
                 ("stickertail_1", (0.06, 6.2, 2.3), "tail_l"), ("stickertail_2", (-0.06, 6.2, 2.3), "tail_r")):
    L.sticker(nm, c, k)

# skala modelu: metry → jednostki gry
for o in bpy.context.scene.objects:
    o.location = o.location * K
    if o.type == "MESH":
        o.data.transform(Matrix.Scale(K, 4))
L.export(OUT)
