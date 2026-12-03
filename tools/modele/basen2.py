# OpenAirfix Rozszerzona — Etap 295 (E9) [rozszerzenie, zasób własny]
# Drugi kryty basen („basen tropikalny”) według grafiki referencyjnej użytkownika (2026-12-02): ciepła hala z dachem
# dwuspadowym na stalowych kratownicach i świetlikami, pas okien, kafle z niebieskim pasem, chorągiewki, lampy wiszące,
# wieża do skoków z dwoma pomostami, brodzik z kaczką i piłką, duży basen z liniami torów na dnie (BEZ lin torowych —
# wymaganie użytkownika), dwie wyspy na wodzie (dmuchana obręcz, trawa, palmy, bunkier, flaga), materace dmuchane,
# koła ratunkowe, piłki plażowe, słupki startowe, ławki, palmy w donicach, zegar, kinkiety, kratki wentylacji.
# Format jak pierwszy basen (basen.py): <wyjście>.glb (extras.room = „pool_hall2”, materiały bez cieniowania z kolorami
# wierzchołków) i <wyjście>.json (kolizja w formacie converted/collision + „lights” i „radar”).
#   python3 basen2.py <katalog_tekstur> <wyjście bez rozszerzenia>
import json
import math
import struct
import sys

import modele_lib as L
from modele_lib import bmesh, bpy, Vector, Matrix

L.start(sys.argv[-2])
OUT = sys.argv[-1]

ROOM = "pool_hall2"
HX, HZ = 72.0, 48.0          # hala
HW, HR = 12.0, 20.0          # okap, kalenica (dach dwuspadowy, kalenica wzdłuż x w z = 24)
POOL = (18.0, 62.0, 10.0, 38.0)          # niecka główna x0, x1, z0, z1
WATER, DEPTH = -0.6, -4.6
KIDS = (2.0, 13.0, 30.0, 46.0)           # brodzik
KWATER, KDEPTH = -0.3, -1.3
DOORS = [("x1", 24.0, 10.0), ("z0", 42.0, 8.0), ("z1", 54.0, 8.0)]   # ściana, środek, szerokość (wys. 7)
DH = 7.0
WIN0, WIN1 = 8.0, 11.5
BAYS = [12.0 * k for k in range(7)]      # podział dachu i kratownice co 12 j.
LANES = [12.0 + 4.0 * k for k in range(7)]
C1 = 0.34
# powierzchnia kolizji konstrukcji (kratownice, pilastry, klosze lamp, pnie palm): zwykła przeszkoda, ale generator nie
# stawia na niej obiektów (OaLevelGen.NO_FLOOR_SURFACE; w danych gry wartość 11 nie występuje — pomiar Etapu 295)
STRUCT = 11


def roof_y(z):
    return HW + (HR - HW) * (1.0 - abs(z - HZ / 2) / (HZ / 2))


LIGHTS = []
for k in range(6):
    for z in (14.0, 34.0):
        LIGHTS.append({"pos": [6.0 + 12.0 * k, 12.3, z], "col": [1.0, 0.86, 0.66], "inner": 13.0, "range": 25.0, "inten": 0.38})
    LIGHTS.append({"pos": [6.0 + 12.0 * k, 17.5, 24.0], "col": [1.0, 0.95, 0.86], "inner": 10.0, "range": 22.0, "inten": 0.3})
# Etap 295b: słońce przez świetliki i okna (tylko wypalone kolory wierzchołków — plamy światła jak na grafice); kierunek
# padania z lewej-przodu, z góry
SUN_D = Vector((0.42, -1.0, 0.5)).normalized()
SUN_COL = (1.0, 0.84, 0.58)
SUN_K = 0.7

mats = {}
groups = {}
col_tris, col_surf, col_portal = [], [], []
pb_tris, pb_portal = [], []


def V(*a):
    return Vector(a)


def B(p):
    return (p[0], -p[2], p[1])


def mat(name, tex=None, alpha=False):
    tex = tex or name
    if name not in mats:
        mats[name] = L.mat(name, tex, rough=0.8, alpha=alpha)
    return mats[name]


def face(obj, m, pts, n_in, uv=8.0, surf=None, portal=-1, sub=2.0, uvs=None, uvmode=None):
    """wielokąt wypukły (punkty Godota) widoczny od strony n_in; obj None — tylko kolizja; surf — kolizja"""
    pts = [V(*p) for p in pts]
    n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
    if n.dot(V(*n_in)) < 0:
        pts = list(reversed(pts))
        if uvs:
            uvs = list(reversed(uvs))
    if obj is not None:
        g = groups.setdefault(obj, {"mat": m, "faces": [], "uv": uv, "uvmode": uvmode})
        if len(pts) == 4 and sub and not uvs:
            a, b, c, d = pts
            nu = max(1, int(math.ceil((b - a).length / sub)))
            nv = max(1, int(math.ceil((d - a).length / sub)))
            for i in range(nu):
                for j in range(nv):
                    def P(u, v):
                        return a.lerp(b, u).lerp(d.lerp(c, u), v)
                    g["faces"].append(([P(i / nu, j / nv), P((i + 1) / nu, j / nv), P((i + 1) / nu, (j + 1) / nv),
                                        P(i / nu, (j + 1) / nv)], None))
        else:
            g["faces"].append((pts, uvs))
    if surf is not None:
        for k in range(1, len(pts) - 1):   # iloczyn krawędzi na zewnątrz pokoju (odwrotnie niż obraz)
            col_tris.append([pts[0], pts[k + 1], pts[k]])
            col_surf.append(surf)
            col_portal.append(portal)


def two_sided(obj, m, pts, uvs):
    """liść, flaga, chorągiewka — obie strony, bez kolizji"""
    a, b, c = (V(*p) for p in pts[:3])
    n = (b - a).cross(c - a)
    face(obj, m, pts, tuple(n), uvs=list(uvs), sub=0)
    face(obj, m, pts, tuple(-n), uvs=list(uvs), sub=0)


def box(obj, m, lo, hi, surf=None, uv=4.0, sub=4.0):
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    face(obj, m, [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1)], (-1, 0, 0), uv, surf, sub=sub)
    face(obj, m, [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, -1), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1), uv, surf, sub=sub)


def beam(obj, m, a, b, w, h, surf=None, uv=2.0):
    """belka o przekroju w × h od a do b (dowolny kierunek)"""
    a, b = V(*a), V(*b)
    d = (b - a).normalized()
    up = V(0, 1, 0) if abs(d.y) < 0.95 else V(1, 0, 0)
    s = d.cross(up).normalized() * (w / 2)
    u = s.cross(d).normalized() * (h / 2)
    c = [a - s - u, a + s - u, a + s + u, a - s + u, b - s - u, b + s - u, b + s + u, b - s + u]
    mid = (a + b) / 2
    for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (0, 3, 2, 1), (4, 5, 6, 7)):
        pts = [tuple(c[i]) for i in q]
        cen = sum((c[i] for i in q), Vector()) / 4
        face(obj, m, pts, tuple(cen - mid), uv, surf, sub=0)


def prism(obj, m, c, r, y0, y1, n=12, surf=None, uv=2.0):
    ring = [(c[0] + r * math.cos(2 * math.pi * k / n), c[1] + r * math.sin(2 * math.pi * k / n)) for k in range(n)]
    face(obj, m, [(x, y1, z) for x, z in ring], (0, 1, 0), uv, surf, sub=0)
    face(obj, m, [(x, y0, z) for x, z in ring], (0, -1, 0), uv, surf, sub=0)
    for k in range(n):
        (xa, za), (xb, zb) = ring[k], ring[(k + 1) % n]
        out = ((xa + xb) / 2 - c[0], 0, (za + zb) / 2 - c[1])
        face(obj, m, [(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], out, uv, surf, sub=0)


# --- materiały
m_deck = mat("kafle_posadzka")
m_basin = mat("kafle_niecka")
m_kbasin = mat("kafle_brodzik")
m_line = mat("kafle_linia")
m_tile = mat("kafle_sciana")
m_stripe = mat("kafle_pas")
m_wall = mat("sciana")
m_win = mat("okno")
m_roof = mat("strop")
m_sky = mat("swietlik")
m_water = mat("woda", alpha=True)
m_steel = mat("stal")
m_conc = mat("beton")
m_bunk = mat("bunkier")
m_chrome = mat("metal_chrom")
m_wood = mat("drewno")
m_shade = mat("lampa_klosz")
m_lamp = mat("lampa")
m_frame = mat("ramka")
m_pot = mat("doniczka")
m_grass = mat("trawa")
m_duck = mat("kaczka")
m_beak = mat("dziob")
m_white = mat("biel")
m_vent = mat("wentylacja")
m_bark = mat("kora")
m_leaf = mat("lisc", alpha=True)
m_ring = mat("obrecz")
m_buoy = mat("kolo")
m_ball = mat("pilka")
m_bunt = mat("choragiewki")
m_flag1 = mat("flaga_1")
m_flag2 = mat("flaga_2")
m_clock = mat("zegar")
m_sconce = mat("kinkiet")
m_matr = {c: mat(f"materac_{c}") for c in ("czerwony", "zolty", "niebieski")}


# --- posadzka (siatka prostokątów bez niecek)
def inside(x, z, r):
    return r[0] <= x <= r[1] and r[2] <= z <= r[3]


xs = sorted({0.0, HX, POOL[0], POOL[1], KIDS[0], KIDS[1]})
zs = sorted({0.0, HZ, POOL[2], POOL[3], KIDS[2], KIDS[3]})
for i in range(len(xs) - 1):
    for j in range(len(zs) - 1):
        cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
        if inside(cx, cz, POOL) or inside(cx, cz, KIDS):
            continue
        face("floor_deck", m_deck, [(xs[i], 0, zs[j]), (xs[i + 1], 0, zs[j]), (xs[i + 1], 0, zs[j + 1]), (xs[i], 0, zs[j + 1])],
             (0, 1, 0), 8.0, surf=3)


def pool(prefix, r, water, depth, m):
    x0, x1, z0, z1 = r
    face(prefix + "_floor", m, [(x0, depth, z0), (x1, depth, z0), (x1, depth, z1), (x0, depth, z1)], (0, 1, 0), 4.0, surf=3)
    face(prefix + "_walls", m, [(x0, depth, z0), (x0, 0, z0), (x0, 0, z1), (x0, depth, z1)], (1, 0, 0), 4.0, surf=3)
    face(prefix + "_walls", m, [(x1, depth, z0), (x1, 0, z0), (x1, 0, z1), (x1, depth, z1)], (-1, 0, 0), 4.0, surf=3)
    face(prefix + "_walls", m, [(x0, depth, z0), (x1, depth, z0), (x1, 0, z0), (x0, 0, z0)], (0, 0, 1), 4.0, surf=3)
    face(prefix + "_walls", m, [(x0, depth, z1), (x1, depth, z1), (x1, 0, z1), (x0, 0, z1)], (0, 0, -1), 4.0, surf=3)
    face(prefix + "_water", m_water, [(x0, water, z0), (x1, water, z0), (x1, water, z1), (x0, water, z1)], (0, 1, 0), 10.0, surf=15)


pool("basin", POOL, WATER, DEPTH, m_basin)
pool("kids", KIDS, KWATER, KDEPTH, m_kbasin)
# linie torów na dnie (bez lin torowych na wodzie): pas wzdłuż toru i poprzeczki „T” przy ścianach
for zc in LANES:
    y = DEPTH + 0.03
    face("basin_lines", m_line, [(POOL[0] + 2, y, zc - 0.3), (POOL[1] - 2, y, zc - 0.3), (POOL[1] - 2, y, zc + 0.3),
                                 (POOL[0] + 2, y, zc + 0.3)], (0, 1, 0), 4.0)
    for xe in (POOL[0] + 2.0, POOL[1] - 2.0):
        face("basin_lines", m_line, [(xe - 0.3, y, zc - 1.0), (xe + 0.3, y, zc - 1.0), (xe + 0.3, y, zc + 1.0),
                                     (xe - 0.3, y, zc + 1.0)], (0, 1, 0), 4.0, sub=0)


# --- Etap 295b: niebieskie obrzeże niecek na plaży i kratki odpływowe (obraz, tuż nad posadzką)
m_rim = mat("obrzeze")
m_grate = mat("kratka")
for (rr, wr) in ((POOL, 1.0), (KIDS, 0.8)):
    x0, x1, z0, z1 = rr
    y = 0.012
    for (a0, a1, b0, b1) in ((x0 - wr, x1 + wr, z0 - wr, z0), (x0 - wr, x1 + wr, z1, z1 + wr), (x0 - wr, x0, z0, z1), (x1, x1 + wr, z0, z1)):
        a0, a1, b0, b1 = max(a0, 0.0), min(a1, HX), max(b0, 0.0), min(b1, HZ)
        face("pool_rim", m_rim, [(a0, y, b0), (a1, y, b0), (a1, y, b1), (a0, y, b1)], (0, 1, 0), 4.0)
gy = 0.012
for (z0, z1) in ((POOL[2] - 1.6, POOL[2] - 1.1), (POOL[3] + 1.1, POOL[3] + 1.6)):
    face("pool_grates", m_grate, [(POOL[0] - 1.0, gy, z0), (POOL[1] + 1.0, gy, z0), (POOL[1] + 1.0, gy, z1), (POOL[0] - 1.0, gy, z1)],
         (0, 1, 0), 1.0)


# --- ściany: pasy kafli (0–4), niebieski pas (4–4.6), farba (4.6–8), okna (8–11.5, tylko boki), farba (11.5–12)
def wall(side):
    gable = side in ("x0", "x1")
    if gable:
        x = 0.0 if side == "x0" else HX
        n_in = (1, 0, 0) if side == "x0" else (-1, 0, 0)
        L1 = HZ
        P = lambda s, y: (x, y, s)
    else:
        z = 0.0 if side == "z0" else HZ
        n_in = (0, 0, 1) if side == "z0" else (0, 0, -1)
        L1 = HX
        P = lambda s, y: (s, y, z)
    doors = [(c, w) for (sd, c, w) in DOORS if sd == side]
    bands = [(0.0, 4.0, "tilewall_hall", m_tile, 2, 8.0), (4.0, 4.6, "stripe_hall", m_stripe, 2, 8.0)]
    # Etap 295b: drugi niebieski pas pod oknami (jak na grafice)
    bands += [(4.6, 7.4, "wall_hall", m_wall, 2, 8.0), (7.4, WIN0, "stripe_hall", m_stripe, 2, 8.0)]
    if gable:
        bands.append((WIN0, HW, "wall_hall", m_wall, 2, 8.0))
    else:
        bands += [(WIN0, WIN1, "okna_hall", m_win, 5, 8.0), (WIN1, HW, "wall_hall", m_wall, 2, 8.0)]
    for (y0, y1, obj, m, sv, uv) in bands:
        cuts = [0.0]
        for c, w in doors:
            if y0 < DH:
                cuts += [c - w / 2, c + w / 2]
        cuts.append(L1)
        for i in range(0, len(cuts), 2):
            face(obj, m, [P(cuts[i], y0), P(cuts[i + 1], y0), P(cuts[i + 1], y1), P(cuts[i], y1)], n_in, uv, surf=sv,
                 uvmode=("band", y0, y1, 8.0) if obj == "okna_hall" else None)
        for c, w in doors:
            if y0 < DH < y1:
                face(obj, m, [P(c - w / 2, DH), P(c + w / 2, DH), P(c + w / 2, y1), P(c - w / 2, y1)], n_in, uv, surf=sv)
    if gable:   # szczyt
        face("wall_hall", m_wall, [P(0, HW), P(HZ, HW), P(HZ / 2, HR)], n_in, 16.0, surf=2, sub=0)
    for c, w in doors:
        q = [V(*P(c - w / 2, 0)), V(*P(c + w / 2, 0)), V(*P(c + w / 2, DH)), V(*P(c - w / 2, DH))]
        for tri in ([q[0], q[1], q[2]], [q[0], q[2], q[3]], [q[0], q[2], q[1]], [q[0], q[3], q[2]]):
            col_tris.append(tri)
            col_surf.append(0)
            col_portal.append(1)
        for tri in ([q[0], q[1], q[2]], [q[0], q[2], q[3]]):
            pb_tris.append(tri)
            pb_portal.append(1)
        ni = V(*n_in) * 0.4
        t = 0.6
        for (a, b) in ((P(c - w / 2 - t, 0), P(c - w / 2, DH + t)), (P(c + w / 2, 0), P(c + w / 2 + t, DH + t)),
                       (P(c - w / 2 - t, DH), P(c + w / 2 + t, DH + t))):
            lo = [min(a[i], b[i], a[i] + ni[i]) for i in range(3)]
            hi = [max(a[i], b[i], a[i] + ni[i]) for i in range(3)]
            box("door_frames", m_frame, lo, hi, uv=2.0, sub=0)


for sd in ("x0", "x1", "z0", "z1"):
    wall(sd)

# --- dach: dwie połacie, w każdym przęśle świetlik (szkło, powierzchnia 5)
for (za, zb) in ((0.0, HZ / 2), (HZ, HZ / 2)):
    n_in = (0, -1, 0)
    def R(x, v):
        z = za + (zb - za) * v
        return (x, roof_y(z), z)
    for k in range(6):
        x0, x1 = BAYS[k], BAYS[k + 1]
        for (u0, u1, v0, v1) in ((x0, x1, 0.0, 0.3), (x0, x1, 0.8, 1.0), (x0, x0 + 2, 0.3, 0.8), (x1 - 2, x1, 0.3, 0.8)):
            face("ceiling_roof", m_roof, [R(u0, v0), R(u1, v0), R(u1, v1), R(u0, v1)], n_in, 6.0, surf=2)   # 2 jak sufity domów gry (0 pomija śledzenie kamery)
        face("skylights", m_sky, [R(x0 + 2, 0.3), R(x1 - 2, 0.3), R(x1 - 2, 0.8), R(x0 + 2, 0.8)], n_in, surf=5,
             uvs=[(0, 0), (2, 0), (2, 1), (0, 1)])

# --- kratownice, płatew kalenicowa, pilastry (z kolizją)
for x in BAYS[1:-1]:
    beam("trusses", m_steel, (x, HW - 0.3, 0.3), (x, HR - 0.4, HZ / 2), 0.5, 0.6, surf=STRUCT)
    beam("trusses", m_steel, (x, HR - 0.4, HZ / 2), (x, HW - 0.3, HZ - 0.3), 0.5, 0.6, surf=STRUCT)
    beam("trusses", m_steel, (x, HW - 0.3, 0.3), (x, HW - 0.3, HZ - 0.3), 0.4, 0.5, surf=STRUCT)
    for z in (12.0, HZ / 2, 36.0):
        beam("trusses", m_steel, (x, HW - 0.05, z), (x, roof_y(z) - 0.6, z), 0.3, 0.3, surf=STRUCT)
    for z0 in (0.0, HZ - 0.5):
        box("pilasters", m_steel, (x - 0.4, 0, z0), (x + 0.4, HW, z0 + 0.5), surf=STRUCT, uv=2.0, sub=0)
beam("trusses", m_steel, (0.3, HR - 0.6, HZ / 2), (HX - 0.3, HR - 0.6, HZ / 2), 0.4, 0.5, surf=STRUCT)


# --- lampy wiszące (klosz z kolizją)
def cone_obj(name, c, r1, r2, depth, m, seg=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r1, radius2=r2, depth=depth)
    bmesh.ops.translate(bm, vec=Vector(B(c)), verts=bm.verts)
    o = L.obj_from_bm(name, bm, m, smooth=True)
    L.uv_box(o, 1.0)
    return o


for lt in LIGHTS:
    x, y, z = lt["pos"]
    if y > 15:
        continue
    cone_obj(f"lamp_shade_{x}_{z}", (x, 13.0, z), 1.2, 0.35, 0.9, m_shade)
    L.cyl(f"lamp_bulb_{x}_{z}", B((x, 12.6, z)), 0.9, 0.08, "z", m_lamp)
    L.strut(f"lamp_cord_{x}_{z}", B((x, 13.4, z)), B((x, roof_y(z), z)), 0.04, m_shade)
    prism(None, None, (x, z), 1.2, 12.5, 13.5, 8, surf=STRUCT)

# --- wieża do skoków: słup, dwa pomosty, drabina, poręcze
box("tower", m_conc, (13.5, 0, 15.0), (16.5, 7.4, 19.0), surf=9, uv=3.0, sub=0)
box("tower", m_conc, (14.0, 3.4, 15.6), (21.5, 3.8, 18.4), surf=9, uv=3.0, sub=0)
box("tower", m_conc, (14.0, 7.0, 15.4), (23.5, 7.4, 18.6), surf=9, uv=3.0, sub=0)
box("tower_band", m_stripe, (13.45, 0, 14.95), (16.55, 1.2, 19.05), uv=2.0, sub=0)
for zz in (16.2, 17.8):
    L.strut(f"tladder_{zz}", B((13.2, 0, zz)), B((13.2, 8.4, zz)), 0.07, m_chrome)
for k in range(10):
    L.strut(f"trung_{k}", B((13.2, 0.6 + k * 0.75, 16.2)), B((13.2, 0.6 + k * 0.75, 17.8)), 0.05, m_chrome)
for (yp, xe, z0, z1) in ((3.8, 20.0, 15.7, 18.3), (7.4, 22.0, 15.5, 18.5)):
    for zz in (z0, z1):
        L.strut(f"rail_{yp}_{zz}", B((14.2, yp + 1.1, zz)), B((xe, yp + 1.1, zz)), 0.05, m_chrome)
        for xp in (14.2, (14.2 + xe) / 2, xe):
            L.strut(f"post_{yp}_{zz}_{xp}", B((xp, yp, zz)), B((xp, yp + 1.1, zz)), 0.05, m_chrome)

# --- słupki startowe na końcu toru (wschód)
for zc in LANES:
    box("blocks", m_stripe, (POOL[1] + 0.3, 0, zc - 0.8), (POOL[1] + 2.1, 1.1, zc + 0.8), surf=9, uv=2.0, sub=0)
    box("blocks_top", m_white, (POOL[1] + 0.2, 1.1, zc - 0.9), (POOL[1] + 2.2, 1.35, zc + 0.9), surf=9, uv=2.0, sub=0)

# --- ławki
for (x0, x1, z0, z1) in ((4.0, 12.0, 1.4, 2.8), (20.0, 30.0, 1.4, 2.8), (50.0, 60.0, 1.4, 2.8),
                         (20.0, 30.0, HZ - 2.8, HZ - 1.4), (34.0, 44.0, HZ - 2.8, HZ - 1.4), (66.0, 70.6, 32.0, 40.0)):
    box("benches", m_wood, (x0, 0.9, z0), (x1, 1.25, z1), surf=9, uv=3.0, sub=0)
    if x1 - x0 > z1 - z0:
        legs = [(x0 + 0.4, z0 + 0.2, x0 + 0.9, z1 - 0.2), (x1 - 0.9, z0 + 0.2, x1 - 0.4, z1 - 0.2)]
    else:
        legs = [(x0 + 0.2, z0 + 0.4, x1 - 0.2, z0 + 0.9), (x0 + 0.2, z1 - 0.9, x1 - 0.2, z1 - 0.4)]
    for (a0, b0, a1, b1) in legs:
        box("benches_legs", m_frame, (a0, 0, b0), (a1, 0.9, b1), uv=2.0, sub=0)


# --- palmy (Etap 295b): wygięty pień z trzech odcinków, 10 liści z trzech odcinków opadających łukiem, orzechy;
# kolizja pnia
def palm(name, base, h, lean, rot):
    bx, by, bz = base
    dx, dz = math.cos(rot), math.sin(rot)
    pts = [V(bx, by, bz)]
    for k, (fy, fl) in enumerate(((0.35, 0.12), (0.7, 0.4), (1.0, 1.0))):
        pts.append(V(bx + dx * lean * fl, by + h * fy, bz + dz * lean * fl))
    for k in range(3):
        r = 0.26 - 0.05 * k
        L.strut(f"{name}_trunk", B(tuple(pts[k])), B(tuple(pts[k + 1])), r, m_bark)
        beam(None, None, tuple(pts[k]), tuple(pts[k + 1]), 0.5, 0.5, surf=STRUCT)
    t = pts[-1]
    for k in range(3):
        a = rot + k * 2.1
        sphere(f"{name}_nut{k}", tuple(t + V(math.cos(a) * 0.22, -0.25, math.sin(a) * 0.22)), 0.17, m_bark, seg=8)
    n = 10
    for k in range(n):
        a = rot + k * 2 * math.pi / n + 0.15 * (k % 2)
        u = V(math.cos(a), 0, math.sin(a))
        s_ = V(-u.z, 0, u.x)
        ln = 3.2 + 0.5 * (k % 3)
        rise = 0.5 if k % 2 else 0.2
        prof = [(0.0, 0.0, 0.15), (0.35, rise, 0.6), (0.7, rise - 0.5, 0.5), (1.0, -1.4, 0.12)]
        P = [t + u * (ln * f) + V(0, dy, 0) for (f, dy, w) in prof]
        W = [w for (f, dy, w) in prof]
        for q in range(3):
            two_sided(f"{name}_leaves", m_leaf,
                      [tuple(P[q] - s_ * W[q]), tuple(P[q] + s_ * W[q]), tuple(P[q + 1] + s_ * W[q + 1]), tuple(P[q + 1] - s_ * W[q + 1])],
                      [(0.5 - W[q], q / 3), (0.5 + W[q], q / 3), (0.5 + W[q + 1], (q + 1) / 3), (0.5 - W[q + 1], (q + 1) / 3)])


def torus(name, c, R, r, m, axis="y"):
    rot = (0, 0, 0) if axis == "y" else ((math.pi / 2, 0, 0) if axis == "z" else (0, math.pi / 2, 0))
    bpy.ops.mesh.primitive_torus_add(major_radius=R, minor_radius=r, major_segments=24, minor_segments=10,
                                     location=B(c), rotation=rot)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


def sphere(name, c, r, m, seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=10, radius=r, location=B(c))
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(m)
    for p in o.data.polygons:
        p.use_smooth = True
    return o


# --- wyspy: dmuchana obręcz, trawa, bunkier, palmy, flaga
ISLANDS = [((36.0, 19.0), 3.5, m_flag1, 2), ((49.0, 29.0), 4.0, m_flag2, 3)]
for ii, ((cx, cz), r, mflag, npalm) in enumerate(ISLANDS):
    torus(f"island{ii}_ring", (cx, WATER + 0.25, cz), r + 0.1, 0.95, m_ring)
    L.cyl(f"island{ii}_grass", B((cx, 0.15, cz)), r, 0.3, "z", m_grass, seg=24)
    dome = sphere(f"island{ii}_dome", (cx, 0.3, cz), r * 0.92, m_grass, seg=24)
    dome.scale = (1.0, 1.0, 0.16)
    prism(None, None, (cx, cz), r + 0.95, WATER - 0.7, 0.45, 12, surf=9)
    box(f"island{ii}_bunker", m_bunk, (cx - 1.0, 0.3, cz - 0.9), (cx + 1.0, 1.4, cz + 0.9), surf=9, uv=1.5, sub=0)
    box(f"island{ii}_bunker", m_bunk, (cx - 0.6, 1.4, cz - 0.5), (cx + 0.6, 1.7, cz + 0.5), surf=9, uv=1.5, sub=0)
    box(f"island{ii}_slit", m_shade, (cx + 0.98, 0.85, cz - 0.6), (cx + 1.02, 1.05, cz + 0.6), uv=1.0, sub=0)
    for k in range(npalm):
        a = 2.4 + k * 2.1
        palm(f"island{ii}_palm{k}", (cx + math.cos(a) * r * 0.62, 0.4, cz + math.sin(a) * r * 0.62),
             5.2 + 0.7 * k, 1.3, a)
    fx, fz = cx - r * 0.2, cz - r * 0.55
    L.strut(f"island{ii}_pole", B((fx, 0.3, fz)), B((fx, 3.6, fz)), 0.05, m_chrome)
    two_sided(f"island{ii}_flag", mflag, [(fx, 3.5, fz), (fx + 1.6, 3.5, fz), (fx + 1.6, 2.7, fz), (fx, 2.7, fz)],
              [(0, 1), (1, 1), (1, 0), (0, 0)])

# --- materace dmuchane (kolizja jak przeszkoda; ruch na wodzie — później)
for (x, z, a, c) in ((27.0, 33.0, 0.3, "czerwony"), (28.0, 24.5, -0.25, "zolty"), (56.0, 16.0, 0.15, "niebieski"),
                     (43.0, 35.0, -0.5, "czerwony"), (57.0, 34.5, 0.6, "zolty"), (43.0, 12.5, 1.45, "niebieski")):
    d = V(math.sin(a), 0, math.cos(a)) * 1.7
    sd_ = V(d.z, 0, -d.x).normalized()
    y = WATER + 0.18
    # Etap 295b: materac z pięciu rurek z zaokrąglonymi końcami i poprzeczną poduszką (obraz); kolizja — prostopadłościan
    for q in range(5):
        o_ = sd_ * (-0.56 + 0.28 * q)
        a_ = V(x, y, z) - d * 0.86 + o_
        b_ = V(x, y, z) + d + o_
        L.strut(f"mattresses_{c}_{x}_{q}", B(tuple(a_)), B(tuple(b_)), 0.15, m_matr[c])
        for e_ in (a_, b_):
            sphere(f"mattresses_{c}_{x}_{q}_end", tuple(e_), 0.15, m_matr[c], seg=8)
    p0 = V(x, y + 0.08, z) - d
    L.strut(f"mattresses_{c}_{x}_pillow", B(tuple(p0 - sd_ * 0.7)), B(tuple(p0 + sd_ * 0.7)), 0.24, m_matr[c])
    beam(None, None, (x - d.x, WATER + 0.12, z - d.z), (x + d.x, WATER + 0.12, z + d.z), 1.4, 0.38, surf=9)

# --- koła ratunkowe na wodzie, piłki plażowe, kaczka w brodziku
for (x, z) in ((52.5, 22.0), (31.0, 29.0)):
    torus(f"buoy_{x}", (x, WATER + 0.05, z), 0.75, 0.22, m_buoy)
    prism(None, None, (x, z), 1.0, WATER - 0.2, WATER + 0.3, 8, surf=9)
for (x, y, z, r) in ((55.0, WATER + 0.45, 33.0, 0.55), (9.0, KWATER + 0.4, 36.0, 0.45), (66.0, 0.45, 44.0, 0.45)):
    sphere(f"ball_{x}", (x, y, z), r, m_ball)
    prism(None, None, (x, z), r, y - r, y + r, 8, surf=9)
sphere("duck_body", (6.0, KWATER + 0.35, 40.0), 0.55, m_duck)
sphere("duck_head", (6.45, KWATER + 0.95, 40.0), 0.32, m_duck)
cone_obj("duck_beak", (6.85, KWATER + 0.9, 40.0), 0.12, 0.02, 0.3, m_beak, seg=8)
prism(None, None, (6.2, 40.0), 0.7, KWATER - 0.2, KWATER + 1.3, 8, surf=9)

# --- drabinki
for (xx, zz, axis, s) in ((POOL[0] + 3.0, POOL[2], "z", 1), (POOL[1] - 3.0, POOL[3], "z", -1), (8.0, KIDS[2], "z", 1)):
    dep = DEPTH if zz in (POOL[2], POOL[3]) else KDEPTH
    for dx in (-0.6, 0.6):
        L.strut(f"ladder_{xx}_{dx}", B((xx + dx, dep + 0.5, zz + s * 0.3)), B((xx + dx, 1.1, zz + s * 0.3)), 0.07, m_chrome)
        L.strut(f"ladder_top_{xx}_{dx}", B((xx + dx, 1.1, zz + s * 0.3)), B((xx + dx, 1.1, zz - s * 0.8)), 0.07, m_chrome)
        L.strut(f"ladder_foot_{xx}_{dx}", B((xx + dx, 1.1, zz - s * 0.8)), B((xx + dx, 0, zz - s * 0.8)), 0.07, m_chrome)
    for k in range(int((0.8 - dep) / 1.0)):
        y = dep + 0.9 + k * 1.0
        L.strut(f"lrung_{xx}_{k}", B((xx - 0.6, y, zz + s * 0.3)), B((xx + 0.6, y, zz + s * 0.3)), 0.05, m_chrome)

# --- palmy w donicach na plaży
for (x, z, a) in ((3.0, 3.0, 0.8), (69.0, 3.0, 2.3), (69.0, 45.0, 3.9), (16.0, 45.0, 5.4)):
    L.cyl(f"pot_{x}_{z}", B((x, 0.6, z)), 0.8, 1.2, "z", m_pot)
    prism(None, None, (x, z), 0.8, 0.0, 1.2, 8, surf=9)
    palm(f"potpalm_{x}_{z}", (x, 1.2, z), 2.8, 0.4, a)

# --- koła ratunkowe na wieży i ścianie, zegar, kinkiety, kratki, chorągiewki (tylko obraz)
torus("buoy_tower", (15.0, 2.2, 19.25), 0.7, 0.2, m_buoy, axis="z")
for zc in (31.0, 33.0):
    torus(f"buoy_wall_{zc}", (HX - 0.25, 2.4, zc), 0.6, 0.18, m_buoy, axis="x")
L.cyl("clock", B((HX - 0.15, 9.8, 24.0)), 1.1, 0.2, "x", m_clock, seg=24)
for k in range(6):
    x = 6.0 + 12.0 * k
    for (z0, z1) in ((0.0, 0.3), (HZ - 0.3, HZ)):
        if any(sd == ("z0" if z0 == 0 else "z1") and abs(x - c) < w / 2 + 1 for (sd, c, w) in DOORS):
            continue
        box("sconces", m_sconce, (x - 0.5, 5.6, z0), (x + 0.5, 6.4, z1), uv=1.0, sub=0)
for zc in (8.0, 40.0):
    box("vents", m_vent, (HX - 0.2, 8.6, zc - 1.2), (HX, 9.6, zc + 1.2), uv=2.4, sub=0)
    box("vents", m_vent, (0.0, 8.6, zc - 1.2), (0.2, 9.6, zc + 1.2), uv=2.4, sub=0)
for (z, zs_) in ((0.9, 1), (HZ - 0.9, -1)):
    for k in range(6):
        xa, xb = BAYS[k] + 0.5, BAYS[k + 1] - 0.5
        n = 9
        for i in range(n):
            t0, t1 = i / n, (i + 0.8) / n
            def S(t):
                return (xa + (xb - xa) * t, 9.6 - 1.2 * math.sin(math.pi * t), z)
            a_, b_ = S(t0), S(t1)
            tip = ((a_[0] + b_[0]) / 2, (a_[1] + b_[1]) / 2 - 0.8, z)
            u = (i % 3 + 0.5) / 3.0
            two_sided("bunting", m_bunt, [a_, b_, tip], [(u - 0.1, 1), (u + 0.1, 1), (u, 0)])


# --- powłoka zewnętrzna (tylko obraz, Etap 295): kamera pościgowa staje na ścianie / suficie w punkcie trafienia
# (OaAircraft.trace_line_flags, jak oryginał), a płaszczyzna bliska (0.25 j.) sięga wtedy za ścianę — w domach gry
# widać tam sąsiednie pokoje albo ogród, w samodzielnej hali pustkę (czarne trójkąty). Powłoka 1 j. za ścianami,
# dachem i pod niecką, widoczna od środka, w kolorze ściany; przy drzwiach otwór (korytarze domu złożonego).
def shell(x0, x1, y0, y1, z0, z1, m, doors):
    """doors: [(ściana x0|x1|z0|z1, środek, szerokość)] — otwory w powłoce (korytarze domu złożonego)"""
    face("shell_outer", m, [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, -1, 0), 16.0, sub=8.0)
    face("shell_outer", m, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, 1, 0), 16.0, sub=8.0)
    hd = DH + 1.0
    for side in ("x0", "x1", "z0", "z1"):
        if side in ("x0", "x1"):
            x = x0 if side == "x0" else x1
            n = (1, 0, 0) if side == "x0" else (-1, 0, 0)
            a0, a1 = z0, z1
            P = lambda s, y: (x, y, s)
        else:
            z = z0 if side == "z0" else z1
            n = (0, 0, 1) if side == "z0" else (0, 0, -1)
            a0, a1 = x0, x1
            P = lambda s, y: (s, y, z)
        cuts = [a0]
        for (sd, c, w) in doors:
            if sd == side:
                cuts += [c - w / 2 - 1.0, c + w / 2 + 1.0]
        cuts.append(a1)
        for i in range(0, len(cuts), 2):
            face("shell_outer", m, [P(cuts[i], y0), P(cuts[i + 1], y0), P(cuts[i + 1], hd), P(cuts[i], hd)], n, 16.0, sub=8.0)
        face("shell_outer", m, [P(a0, hd), P(a1, hd), P(a1, y1), P(a0, y1)], n, 16.0, sub=8.0)


shell(-1.0, HX + 1.0, DEPTH - 1.0, HR + 1.0, -1.0, HZ + 1.0, m_wall, DOORS)


# --- siatki obrazu z grup (Godot → Blender), UV planarne albo podane
def build(obj, g):
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    s = g["uv"]
    um = g["uvmode"]
    for (f, uvs) in g["faces"]:
        vs = [bm.verts.new(B(p)) for p in f]
        fc = bm.faces.new(vs)
        n = (f[1] - f[0]).cross(f[2] - f[0])
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li, (lp, p) in enumerate(zip(fc.loops, f)):
            if uvs:
                u, v = uvs[li]
            elif um and um[0] == "band":
                u, v = (p.x + p.z) / um[3], (p.y - um[1]) / (um[2] - um[1])
            elif ax == 1:
                u, v = p.x / s, p.z / s
            elif ax == 0:
                u, v = p.z / s, p.y / s
            else:
                u, v = p.x / s, p.y / s
            lp[uvl].uv = (u, v)
    return L.obj_from_bm(obj, bm, g["mat"])


for name, g in groups.items():
    build(name, g)


# --- kolory wierzchołków: światła pokoju (LitPoint) i kolor podstawowy (PaintObject)
def lit(p, n):
    s = [0.0, 0.0, 0.0]
    for lt in LIGHTS:
        d = V(*lt["pos"]) - p
        dl = d.length
        if dl < 1e-6 or dl >= lt["range"]:
            continue
        k = max(0.0, n.dot(d) / dl)
        f = 1.0 if dl <= lt["inner"] else (lt["range"] - dl) / (lt["range"] - lt["inner"])
        for i in range(3):
            s[i] += lt["inten"] * k * f * lt["col"][i]
    k = sun(p, n)
    if k > 0.0:
        for i in range(3):
            s[i] += SUN_K * k * SUN_COL[i]
    return [min(1.0, 1.0 - (1.0 - C1) * (1.0 - min(1.0, x))) for x in s]


def _sun_ray(p, d):
    """promień od punktu ku słońcu (−d): świetlik w dachu albo szyba okna bocznego → 1"""
    u = -d
    best = None
    # dach: dwie płaszczyzny połaci
    for half in (0, 1):
        # y = HW + (HR − HW)·g(z), g = z/24 (half 0) albo (48 − z)/24 (half 1)
        sl = (HR - HW) / (HZ / 2) * (1 if half == 0 else -1)
        c0 = HW if half == 0 else HW + (HR - HW) * 2
        den = u.y - sl * u.z
        if abs(den) < 1e-6:
            continue
        t = (c0 + sl * p.z - p.y) / den
        q = p + u * t
        if t > 0 and (q.z <= HZ / 2) == (half == 0) and 0 <= q.z <= HZ:
            if best is None or t < best[0]:
                best = (t, q, "roof")
    for (zw, sgn) in ((0.0, 1), (HZ, -1)):
        if abs(u.z) > 1e-6:
            t = (zw - p.z) / u.z
            q = p + u * t
            if t > 0 and (best is None or t < best[0]):
                best = (t, q, "wall")
    for xw in (0.0, HX):
        if abs(u.x) > 1e-6:
            t = (xw - p.x) / u.x
            q = p + u * t
            if t > 0 and (best is None or t < best[0]):
                best = (t, q, "gable")
    if best is None:
        return 0.0
    t, q, kind = best
    if kind == "roof":
        if not (0 <= q.x <= HX):
            return 0.0
        v = q.z / (HZ / 2) if q.z <= HZ / 2 else (HZ - q.z) / (HZ / 2)
        bx = q.x % 12.0
        return 1.0 if 0.3 <= v <= 0.8 and 2.0 <= bx <= 10.0 else 0.0
    if kind == "wall":
        if not (WIN0 + 0.2 <= q.y <= WIN1 - 0.2 and 0 <= q.x <= HX):
            return 0.0
        return 0.0 if min(abs(q.x - b) for b in BAYS) < 0.5 else 0.8
    return 0.0


_SUN_J = [Vector((0, 0, 0)), Vector((0.05, 0, 0)), Vector((-0.05, 0, 0)), Vector((0, 0, 0.05)), Vector((0, 0, -0.05))]


def sun(p, n):
    k = n.dot(-SUN_D)
    if k <= 0.0:
        return 0.0
    v = sum(_sun_ray(p, (SUN_D + j).normalized()) for j in _SUN_J) / len(_SUN_J)
    return k * v


SELF_LIT = ("skylights", "lamp_bulb", "okna_hall")
for o in bpy.context.scene.objects:
    if o.type != "MESH":
        continue
    me = o.data
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    mw = o.matrix_world
    bright = o.name.startswith(SELF_LIT)
    two = any(k in o.name for k in ("leaves", "flag", "bunting"))
    for poly in me.polygons:
        nb = (mw.to_3x3() @ poly.normal).normalized()
        ng = V(nb.x, nb.z, -nb.y)
        for li in poly.loop_indices:
            if bright:
                c = [1.0, 1.0, 1.0]
            else:
                pb = mw @ me.vertices[me.loops[li].vertex_index].co
                pg = V(pb.x, pb.z, -pb.y)
                c = lit(pg + ng * 0.05, ng)
                if two:
                    c2 = lit(pg - ng * 0.05, -ng)
                    c = [max(a, b) for a, b in zip(c, c2)]
            ca.data[li].color = (c[0], c[1], c[2], 1.0)
    me.color_attributes.active_color = ca
    o["room"] = ROOM
    o["ccf_static"] = True

bpy.ops.export_scene.gltf(filepath=OUT + ".glb", export_format="GLB", export_extras=True, export_yup=True,
                          export_apply=True, export_materials="EXPORT", export_vertex_color="ACTIVE")


def patch_unlit(path):
    data = open(path, "rb").read()
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    rest = data[20 + jl:]
    for m in j.get("materials", []):
        m.setdefault("extensions", {})["KHR_materials_unlit"] = {}
        if m.get("name") in ("lisc",):   # liście: wycinanie alfą zamiast mieszania (bez sortowania)
            m["alphaMode"] = "MASK"
            m["alphaCutoff"] = 0.5
        if m.get("name") in ("lisc", "flaga_1", "flaga_2", "choragiewki"):
            m["doubleSided"] = True
    used = j.setdefault("extensionsUsed", [])
    if "KHR_materials_unlit" not in used:
        used.append("KHR_materials_unlit")
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + len(rest)) + struct.pack("<I", len(js)) + b"JSON" + js + rest
    open(path, "wb").write(out)
    return len(j.get("materials", []))


nm = patch_unlit(OUT + ".glb")


def flat(tris):
    out = []
    for t in tris:
        for p in t:
            out += [round(p.x, 4), round(p.y, 4), round(p.z, 4)]
    return out


radar = []
for r in ((0, HX, 0, HZ), POOL, KIDS):
    x0, x1, z0, z1 = r
    for (a, b) in (((x0, z0), (x1, z0)), ((x1, z0), (x1, z1)), ((x1, z1), (x0, z1)), ((x0, z1), (x0, z0))):
        radar += [a[0], -a[1], b[0], -b[1]]
data = {
    "world": "Ext\\basen2",
    "rooms": [ROOM, "na_zewnatrz"],
    "static": [{"tris": flat(col_tris), "surface": col_surf, "portal": col_portal, "object": [0] * len(col_tris)},
               {"tris": [], "surface": [], "portal": [], "object": []}],
    "portal_bsp": [{"tris": flat(pb_tris), "portal": pb_portal, "surface": [0] * len(pb_tris), "object": [0] * len(pb_tris)},
                   {"tris": [], "portal": [], "surface": [], "object": []}],
    "portals": [],
    "objects": [],
    # światła dla aktorów (samoloty, znajdźki — oświetlenie na bieżąco): pełne natężenie jak lampy domów gry; do wypalenia
    # kolorów hali natężenie obniżone (słońce ze świetlików daje kontrast), Etap 295b
    "lights": {ROOM: [dict(l, inten=1.0 if l["pos"][1] < 15 else 0.5) for l in LIGHTS]},
    "radar": {ROOM: radar},
}
json.dump(data, open(OUT + ".json", "w"))
print("basen2: obiekty", len(bpy.context.scene.objects), "materiały", nm, "trójkąty kolizji", len(col_tris),
      "woda", col_surf.count(15), "portale", len(pb_tris))
