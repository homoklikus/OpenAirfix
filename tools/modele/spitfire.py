# OpenAirfix Rozszerzony — własny model Spitfire Mk I (wzór: Supermarine Spitfire, 1938) [zasób własny]
# Na razie do tła menu (E10); budowany jak AcF16 — w metrach, skala K = 0.042 j./m, nos −Y, góra +Z.
#   python3 spitfire.py <katalog_tekstur> <plik.glb>
import math
import sys

import modele_lib as L
from modele_lib import bmesh, bpy, Matrix, Vector

K = 0.042
L.start(sys.argv[-2])
OUT = sys.argv[-1]

top = L.mat("spit_gora", "spit_gora", rough=0.6)
bot = L.mat("spit_spod", "spit_spod", rough=0.6)
band = L.mat("spit_pas", "spit_pas", rough=0.6)
dark = L.mat("spinner", "spinner", rough=0.4)
prop = L.mat("smiglo", "smiglo", rough=0.5)
metal = L.mat("metal", "metal", rough=0.4, metal=0.3)
exh = L.mat("wydech", "wydech", rough=0.7)
glass = L.mat("szyba", "szyba", rough=0.05, alpha=True)
pilotm = L.mat("pilot", "pilot", rough=0.8)
disc = L.mat("tarcza", "tarcza", rough=0.5, alpha=True)
dec = {n: L.mat(n, n, rough=0.4, alpha=True) for n in ("kokarda_a1", "kokarda_b", "flaga_ster", "kod_oa", "kod_f")}


def two_tone(o, size=3.0):
    me = o.data
    me.materials.clear()
    me.materials.append(top)
    me.materials.append(bot)
    for p in me.polygons:
        p.material_index = 1 if p.normal.z < -0.15 else 0
    L.uv_box(o, size)
    return o


# kadłub (przekroje: y, środek z, półszerokość, półwysokość)
body = L.loft("body", [
    (-4.35, 0.05, 0.26, 0.30), (-4.10, 0.05, 0.40, 0.46), (-3.40, 0.08, 0.46, 0.56), (-2.30, 0.12, 0.50, 0.62),
    (-1.20, 0.16, 0.48, 0.62), (0.20, 0.14, 0.42, 0.56), (1.60, 0.16, 0.32, 0.46), (3.00, 0.24, 0.20, 0.34),
    (4.10, 0.34, 0.09, 0.22), (4.55, 0.40, 0.03, 0.10)], top)
two_tone(body)
L.loft("band", [(2.05, 0.19, 0.285, 0.425), (2.35, 0.21, 0.265, 0.405)], band)   # pas „sky”
L.ellipsoid("spinner", (0.0, -4.4, 0.05), (0.27, 0.55, 0.27), dark, cut=lambda v: v.y < 0.05)
for k in range(3):   # łopaty (statyczne, rozmyte tarczą)
    a = math.radians(30 + 120 * k)
    L.box(f"blade{k}", (1.05 * math.cos(a), -4.62, 0.05 + 1.05 * math.sin(a)), (2.0, 0.05, 0.24), prop,
          rot=Matrix.Rotation(a, 3, "Y").inverted())
bm = bmesh.new()
bmesh.ops.create_circle(bm, cap_ends=True, segments=48, radius=1.6)
bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "X"), verts=bm.verts)
bmesh.ops.translate(bm, vec=(0, -4.66, 0.05), verts=bm.verts)
uvl = bm.loops.layers.uv.new("UVMap")
for f in bm.faces:
    for lp in f.loops:
        lp[uvl].uv = (0.5 + lp.vert.co.x / 3.2, 0.5 + (lp.vert.co.z - 0.05) / 3.2)
L.obj_from_bm("prop_disc", bm, disc)

# wydechy (6 par na stronę)
for sx in (1, -1):
    for k in range(6):
        L.box(f"exh_{sx}_{k}", (sx * 0.47, -3.85 + 0.22 * k, 0.32), (0.08, 0.12, 0.09), exh)


# skrzydło eliptyczne (z wzniosem), grubość zanika ku końcówce
def ewing(name, span, chord, y0, z0, dih, thick, n=18):
    bm = bmesh.new()
    rows = []
    for i in range(n + 1):
        t = i / n
        x = span * (1 - math.cos(t * math.pi / 2))   # gęściej przy końcówce
        f = math.sqrt(max(0.0, 1 - (x / span) ** 2))
        c = max(chord * f, 0.04)
        le = y0 - 0.38 * c
        z = z0 + x * dih
        th = max(thick * f, 0.01)
        rows.append([(x, le, z), (x, le + c, z), th])
    for sx in (1, -1):
        prev = None
        for (a, b, th) in rows:
            vs = [bm.verts.new((sx * a[0], a[1], a[2] + th * 0.6)), bm.verts.new((sx * b[0], b[1], b[2] + th * 0.1)),
                  bm.verts.new((sx * b[0], b[1], b[2] - th * 0.1)), bm.verts.new((sx * a[0], a[1], a[2] - th * 0.4))]
            if prev:
                for k in range(4):
                    q = (prev[k], prev[(k + 1) % 4], vs[(k + 1) % 4], vs[k])
                    bm.faces.new(q if sx > 0 else tuple(reversed(q)))
            prev = vs
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return two_tone(L.obj_from_bm(name, bm, top, smooth=True))


ewing("wing", 5.6, 2.55, -0.9, -0.38, 0.11, 0.34)
ewing("tailplane", 1.65, 1.15, 3.95, 0.30, 0.0, 0.12)
# statecznik pionowy (eliptyczny) — płyta w płaszczyźnie x = 0
bm = bmesh.new()
pts = []
for i in range(17):
    a = math.pi * i / 16
    pts.append((3.85 + 0.62 * (1 - math.cos(a)) + (0.15 if i > 8 else 0), 0.35 + 1.45 * math.sin(a)))
pts = [(3.75, 0.3)] + pts + [(4.6, 0.3)]
a_ = [bm.verts.new((0.05, y, z)) for (y, z) in pts]
b_ = [bm.verts.new((-0.05, y, z)) for (y, z) in pts]
bm.faces.new(a_)
bm.faces.new(list(reversed(b_)))
for i in range(len(pts)):
    j = (i + 1) % len(pts)
    bm.faces.new((a_[i], b_[i], b_[j], a_[j]))
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
two_tone(L.obj_from_bm("fin", bm, top))

# osłona kabiny, pilot, chłodnica pod prawym skrzydłem, antena
L.ellipsoid("canopy", (0.0, -0.45, 0.62), (0.30, 0.95, 0.38), glass, cut=lambda v: v.z > -0.05)
L.ellipsoid("pilot", (0.0, -0.35, 0.82), (0.16, 0.18, 0.19), pilotm, seg=12, ring=8)
two_tone(L.box("radiator", (-1.4, -0.4, -0.58), (0.45, 1.4, 0.3), top))
L.strut("mast", (0.0, 0.7, 0.7), (0.0, 0.95, 1.15), 0.02, metal)


def decal(name, m, c, axis, w, h, flip=False):
    """kwadrat kalkomanii: axis „x” — na boku (normalna ±x), „z” — na górze skrzydła"""
    bm = bmesh.new()
    x, y, z = c
    if axis == "x":
        q = [(x, y - w / 2, z - h / 2), (x, y + w / 2, z - h / 2), (x, y + w / 2, z + h / 2), (x, y - w / 2, z + h / 2)]
        uv = [(0, 0), (1, 0), (1, 1), (0, 1)] if not flip else [(1, 0), (0, 0), (0, 1), (1, 1)]
    else:
        q = [(x - w / 2, y - h / 2, z), (x + w / 2, y - h / 2, z), (x + w / 2, y + h / 2, z), (x - w / 2, y + h / 2, z)]
        uv = [(0, 1), (1, 1), (1, 0), (0, 0)]
    vs = [bm.verts.new(p) for p in q]
    f = bm.faces.new(vs if not flip else list(reversed(vs)))
    ul = bm.loops.layers.uv.new("UVMap")
    for lp, t in zip(f.loops, uv if not flip else list(reversed(uv))):
        lp[ul].uv = t
    L.obj_from_bm(name, bm, m)


def hw(y):
    """półszerokość kadłuba w y (z przekrojów, liniowo)"""
    S = [(-4.35, 0.26), (-4.10, 0.40), (-3.40, 0.46), (-2.30, 0.50), (-1.20, 0.48), (0.20, 0.42), (1.60, 0.32),
         (3.00, 0.20), (4.10, 0.09), (4.55, 0.03)]
    for (y0, w0), (y1, w1) in zip(S, S[1:]):
        if y0 <= y <= y1:
            return w0 + (w1 - w0) * (y - y0) / (y1 - y0)
    return 0.03


for sx in (1, -1):
    yo, yf = (0.35, 1.85) if sx > 0 else (1.85, 0.35)   # kolejność liter: przód → tył po obu stronach jak w RAF
    decal(f"rnd_{sx}", dec["kokarda_a1"], (sx * (hw(1.1) + 0.02), 1.1, 0.2), "x", 0.74, 0.74, flip=sx < 0)
    decal(f"oa_{sx}", dec["kod_oa"], (sx * (hw(yo) + 0.025), yo, 0.18), "x", 0.95, 0.48, flip=sx < 0)
    decal(f"f_{sx}", dec["kod_f"], (sx * (hw(yf) + 0.03), yf, 0.2), "x", 0.8, 0.42, flip=sx < 0)
    decal(f"flash_{sx}", dec["flaga_ster"], (sx * 0.06, 4.15, 0.75), "x", 0.55, 0.6, flip=sx < 0)
    decal(f"wrnd_{sx}", dec["kokarda_b"], (sx * 3.6, -0.6, -0.38 + 3.6 * 0.11 + 0.12), "z", 1.15, 1.15)

for o in bpy.context.scene.objects:
    o.location = o.location * K
    if o.type == "MESH":
        o.data.transform(Matrix.Scale(K, 4))
L.export(OUT)
