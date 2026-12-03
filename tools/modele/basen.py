# OpenAirfix Rozszerzona — Etap 294 (E9) [rozszerzenie, zasób własny]
# Kryty basen — nowy pokój do grania, w formacie domów gry przerobionych przez konwersję:
#   <wyjście>.glb  — siatki (extras.room = „pool_hall”, materiały bez cieniowania z kolorami wierzchołków jak
#                    wypalone światło domów gry — COLOR_0 × tekstura, OaPrelit),
#   <wyjście>.json — kolizja jak converted/collision/<świat>.json (rooms, static: tris / surface / portal / object,
#                    portal_bsp, portals, objects, world) + „lights” (światła pokoju jak CcLight z CCF) i „radar”
#                    (zarys pokoju, odcinki x, z gry).
# Układ: współrzędne Godota (x, y w górę, z) — kolizja zapisywana wprost, siatki w Blenderze jako (x, −z, y).
# Trójkąty kolizji mają iloczyn krawędzi skierowany na zewnątrz pokoju (jak dane gry): obrót kolejności względem
# siatki obrazu (normalna obrazu — do wnętrza). Woda = powierzchnia 15 (flaga „w wodzie”), szyby okien = 5.
# Drzwi = pionowe portale do pokoju-zaślepki „na_zewnatrz” (dom złożony łączy je korytarzami albo zamyka).
#   python3 basen.py <katalog_tekstur> <wyjście bez rozszerzenia>
import json
import math
import struct
import sys

import modele_lib as L
from modele_lib import bmesh, bpy, Vector

L.start(sys.argv[-2])
OUT = sys.argv[-1]

ROOM = "pool_hall"
# wymiary (jednostki gry; salon df_1 ma ok. 36 × 32 × 12)
HX, HZ, HH = 64.0, 44.0, 18.0              # hala
PX0, PX1, PZ0, PZ1 = 12.0, 52.0, 12.0, 32.0   # niecka
WATER, DEPTH = -0.6, -4.6                  # lustro wody, dno
DOORS = [("x0", 22.0), ("x1", 22.0), ("z0", 32.0)]   # ściana, środek drzwi (szer. 8, wys. 7)
DW, DH = 8.0, 7.0
WIN0, WIN1 = 10.0, 15.0                    # pas okien
LIGHTS = [{"pos": [x, 16.5, z], "col": [0.9, 0.95, 1.0], "inner": 14.0, "range": 26.0, "inten": 1.0}
          for x in (16.0, 32.0, 48.0) for z in (13.0, 31.0)]
C1 = 0.32                                  # kolor „otoczenia” jak color1 materiałów domu

mats = {}
groups = {}      # nazwa obiektu → {"mat", "faces": [[pkt…]], "uv": skala}
col_tris, col_surf, col_portal = [], [], []
pb_tris, pb_portal = [], []


def V(*a):
    return Vector(a)


def mat(name, tex, alpha=False):
    if name not in mats:
        mats[name] = L.mat(name, tex, rough=0.8, alpha=alpha)
    return mats[name]


def face(obj, m, pts, n_in, uv=8.0, surf=None, portal=-1, sub=4.0, uvmode=None):
    """czworokąt / wielokąt wypukły (punkty Godota) widoczny od strony n_in; surf ≠ None → także kolizja"""
    pts = [V(*p) for p in pts]
    n = (pts[1] - pts[0]).cross(pts[2] - pts[0])
    if n.dot(V(*n_in)) < 0:
        pts = list(reversed(pts))
    g = groups.setdefault(obj, {"mat": m, "faces": [], "uv": uv, "uvmode": uvmode})
    if len(pts) == 4 and sub:   # podział na komórki — gradient kolorów wierzchołków
        a, b, c, d = pts
        nu = max(1, int(math.ceil((b - a).length / sub)))
        nv = max(1, int(math.ceil((d - a).length / sub)))
        for i in range(nu):
            for j in range(nv):
                def P(u, v):
                    return a.lerp(b, u).lerp(d.lerp(c, u), v)
                g["faces"].append([P(i / nu, j / nv), P((i + 1) / nu, j / nv), P((i + 1) / nu, (j + 1) / nv),
                                   P(i / nu, (j + 1) / nv)])
    else:
        g["faces"].append(pts)
    if surf is not None:
        for k in range(1, len(pts) - 1):   # wachlarz, kolejność odwrócona (iloczyn na zewnątrz pokoju)
            tri = [pts[0], pts[k + 1], pts[k]]
            col_tris.append(tri)
            col_surf.append(surf)
            col_portal.append(portal)


def box(obj, m, lo, hi, surf=None, uv=4.0, sub=4.0):
    x0, y0, z0 = lo
    x1, y1, z1 = hi
    face(obj, m, [(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1)], (-1, 0, 0), uv, surf, sub=sub)
    face(obj, m, [(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)], (0, 0, -1), uv, surf, sub=sub)
    face(obj, m, [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1), uv, surf, sub=sub)


m_deck = mat("posadzka", "kafle_posadzka")
m_basin = mat("niecka", "kafle_niecka")
m_lane = mat("pas", "kafle_pas")
m_wall = mat("sciana", "sciana")
m_tile = mat("kafle_sciana", "kafle_sciana")
m_win = mat("okno", "okno")
m_ceil = mat("sufit", "sufit")
m_water = mat("woda", "woda", alpha=True)
m_frame = mat("ramka", "ramka")
m_blue = mat("plastik_niebieski", "plastik_niebieski")
m_white = mat("plastik_bialy", "plastik_bialy")
m_wood = mat("drewno", "drewno")
m_lamp = mat("lampa", "lampa")
m_chrome = mat("chrom", "metal_chrom")
m_rope = mat("lina", "lina")

# --- plaża (posadzka wokół niecki) i niecka
for (x0, x1, z0, z1) in ((0, HX, 0, PZ0), (0, HX, PZ1, HZ), (0, PX0, PZ0, PZ1), (PX1, HX, PZ0, PZ1)):
    face("floor_deck", m_deck, [(x0, 0, z0), (x1, 0, z0), (x1, 0, z1), (x0, 0, z1)], (0, 1, 0), 8.0, surf=3)
face("basin_floor", m_basin, [(PX0, DEPTH, PZ0), (PX1, DEPTH, PZ0), (PX1, DEPTH, PZ1), (PX0, DEPTH, PZ1)], (0, 1, 0), 4.0, surf=3)
face("basin_walls", m_basin, [(PX0, DEPTH, PZ0), (PX0, 0, PZ0), (PX0, 0, PZ1), (PX0, DEPTH, PZ1)], (1, 0, 0), 4.0, surf=3)
face("basin_walls", m_basin, [(PX1, DEPTH, PZ0), (PX1, 0, PZ0), (PX1, 0, PZ1), (PX1, DEPTH, PZ1)], (-1, 0, 0), 4.0, surf=3)
face("basin_walls", m_basin, [(PX0, DEPTH, PZ0), (PX1, DEPTH, PZ0), (PX1, 0, PZ0), (PX0, 0, PZ0)], (0, 0, 1), 4.0, surf=3)
face("basin_walls", m_basin, [(PX0, DEPTH, PZ1), (PX1, DEPTH, PZ1), (PX1, 0, PZ1), (PX0, 0, PZ1)], (0, 0, -1), 4.0, surf=3)
# pasy torów na dnie (obraz, tuż nad dnem) i lustro wody (kolizja: powierzchnia 15)
for zc in (14.5, 19.5, 24.5, 29.5):
    face("basin_lanes", m_lane, [(PX0 + 2, DEPTH + 0.03, zc - 0.4), (PX1 - 2, DEPTH + 0.03, zc - 0.4),
                                 (PX1 - 2, DEPTH + 0.03, zc + 0.4), (PX0 + 2, DEPTH + 0.03, zc + 0.4)], (0, 1, 0), 4.0)
face("water", m_water, [(PX0, WATER, PZ0), (PX1, WATER, PZ0), (PX1, WATER, PZ1), (PX0, WATER, PZ1)], (0, 1, 0), 10.0, surf=15)


# --- ściany hali z otworami drzwi; pasy: kafle (0–3), farba (3–10), okna (10–15), farba (15–18)
def wall(side):
    if side in ("x0", "x1"):
        x = 0.0 if side == "x0" else HX
        n_in = (1, 0, 0) if side == "x0" else (-1, 0, 0)
        L0, L1 = 0.0, HZ
        P = lambda s, y: (x, y, s)
    else:
        z = 0.0 if side == "z0" else HZ
        n_in = (0, 0, 1) if side == "z0" else (0, 0, -1)
        L0, L1 = 0.0, HX
        P = lambda s, y: (s, y, z)
    doors = [c for (sd, c) in DOORS if sd == side]
    bands = [(0.0, 3.0, "tilewall_hall", m_tile, 2, 6.0), (3.0, WIN0, "wall_hall", m_wall, 2, 16.0),
             (WIN0, WIN1, "okna_hall", m_win, 5, 8.0), (WIN1, HH, "wall_hall", m_wall, 2, 16.0)]
    for (y0, y1, obj, m, sv, uv) in bands:
        cuts = [L0]
        for c in doors:
            if y0 < DH:
                cuts += [c - DW / 2, c + DW / 2]
        cuts.append(L1)
        segs = [(cuts[i], cuts[i + 1]) for i in range(0, len(cuts), 2)]
        for (s0, s1) in segs:
            face(obj, m, [P(s0, y0), P(s1, y0), P(s1, y1), P(s0, y1)], n_in, uv, surf=sv)
        for c in doors:   # nad drzwiami w paśmie, który przecinają
            if y0 < DH < y1:
                face(obj, m, [P(c - DW / 2, DH), P(c + DW / 2, DH), P(c + DW / 2, y1), P(c - DW / 2, y1)], n_in, uv, surf=sv)
            elif y0 < DH and y1 <= DH:
                pass
    for c in doors:
        # portal: obie strony w statycznym BSP (jak dane gry), jedna w portal_bsp; ramka drzwi (obraz)
        q = [V(*P(c - DW / 2, 0)), V(*P(c + DW / 2, 0)), V(*P(c + DW / 2, DH)), V(*P(c - DW / 2, DH))]
        for tri in ([q[0], q[1], q[2]], [q[0], q[2], q[3]], [q[0], q[2], q[1]], [q[0], q[3], q[2]]):
            col_tris.append(tri)
            col_surf.append(0)
            col_portal.append(1)
        for tri in ([q[0], q[1], q[2]], [q[0], q[2], q[3]]):
            pb_tris.append(tri)
            pb_portal.append(1)
        ni = V(*n_in) * 0.4
        t = 0.6
        for (a, b) in ((P(c - DW / 2 - t, 0), P(c - DW / 2, DH + t)), (P(c + DW / 2, 0), P(c + DW / 2 + t, DH + t)),
                       (P(c - DW / 2 - t, DH), P(c + DW / 2 + t, DH + t))):
            lo = [min(a[i], b[i], a[i] + ni[i]) for i in range(3)]
            hi = [max(a[i], b[i], a[i] + ni[i]) for i in range(3)]
            box("door_frames", m_frame, lo, hi, uv=2.0, sub=0)


for sd in ("x0", "x1", "z0", "z1"):
    wall(sd)
face("ceiling_hall", m_ceil, [(0, HH, 0), (HX, HH, 0), (HX, HH, HZ), (0, HH, HZ)], (0, -1, 0), 16.0, surf=2)   # sufit: 2 jak w domach gry (0 pomija śledzenie kamery — poprawka Etapu 295)

# --- wyposażenie z kolizją: słupki startowe, trampolina (deska na postumencie), ławki
for zc in (14.5, 19.5, 24.5, 29.5):
    box("blocks", m_blue, (PX0 - 2.0, 0, zc - 1.1), (PX0 - 0.2, 1.2, zc + 1.1), surf=9, uv=2.0, sub=0)
    box("blocks_top", m_white, (PX0 - 2.1, 1.2, zc - 1.2), (PX0 - 0.1, 1.45, zc + 1.2), surf=9, uv=2.0, sub=0)
box("board_base", m_frame, (55.0, 0, 20.5), (57.5, 2.2, 23.5), surf=9, uv=2.0, sub=0)
box("board", m_white, (48.0, 2.2, 21.2), (57.5, 2.5, 22.8), surf=9, uv=4.0, sub=0)
for (x0, x1) in ((6.0, 18.0), (24.0, 40.0), (46.0, 58.0)):
    box("benches", m_wood, (x0, 0.9, HZ - 2.6), (x1, 1.3, HZ - 1.0), surf=9, uv=4.0, sub=0)
    for xl in (x0 + 0.5, x1 - 1.0):
        box("benches_legs", m_frame, (xl, 0, HZ - 2.4), (xl + 0.5, 0.9, HZ - 1.2), uv=2.0, sub=0)
# lampy pod sufitem (obraz)
for lt in LIGHTS:
    x, y, z = lt["pos"]
    box("lamps", m_lamp, (x - 2.5, HH - 0.5, z - 1.0), (x + 2.5, HH, z + 1.0), uv=4.0, sub=0)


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


shell(-1.0, HX + 1.0, DEPTH - 1.0, HH + 1.0, -1.0, HZ + 1.0, m_wall, [(s, c, DW) for (s, c) in DOORS])


# --- obiekty z modele_lib (współrzędne Blendera): liny torowe, drabinki
def B(p):
    return (p[0], -p[2], p[1])


for zc in (17.0, 22.0, 27.0):
    o = L.cyl(f"rope_{int(zc)}", B((32.0, WATER + 0.05, zc)), 0.18, PX1 - PX0, "x", m_rope, seg=8)
    L.uv_box(o, 1.0)
for (xx, zz, s) in ((PX0 + 2.5, PZ0, 1), (PX1 - 2.5, PZ1, -1)):
    for dx in (-0.8, 0.8):
        L.strut(f"ladder_{xx}_{dx}", B((xx + dx, DEPTH + 0.5, zz + s * 0.3)), B((xx + dx, 1.2, zz + s * 0.3)), 0.08, m_chrome)
        L.strut(f"ladder_top_{xx}_{dx}", B((xx + dx, 1.2, zz + s * 0.3)), B((xx + dx, 1.2, zz - s * 0.9)), 0.08, m_chrome)
    for k in range(4):
        y = DEPTH + 1.0 + k * 1.1
        L.strut(f"rung_{xx}_{k}", B((xx - 0.8, y, zz + s * 0.3)), B((xx + 0.8, y, zz + s * 0.3)), 0.06, m_chrome)


# --- siatki obrazu z grup (Godot → Blender), UV planarne
def build(obj, g):
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    s = g["uv"]
    for f in g["faces"]:
        vs = [bm.verts.new(B(p)) for p in f]
        fc = bm.faces.new(vs)
        n = (f[1] - f[0]).cross(f[2] - f[0])
        ax = max(range(3), key=lambda i: abs(n[i]))
        for lp, p in zip(fc.loops, f):
            if obj == "okna_hall":   # pas okien: v na całą wysokość pasa
                u = (p.x + p.z) / s
                v = (p.y - WIN0) / (WIN1 - WIN0)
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


# --- kolory wierzchołków: światła pokoju wzorem CcLight::LitPoint i farby PaintObject (c = 1 − (1 − c1)(1 − L))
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
    return [min(1.0, 1.0 - (1.0 - C1) * (1.0 - min(1.0, x))) for x in s]


for o in bpy.context.scene.objects:
    if o.type != "MESH":
        continue
    me = o.data
    ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    mw = o.matrix_world
    for poly in me.polygons:
        nb = (mw.to_3x3() @ poly.normal).normalized()
        ng = V(nb.x, nb.z, -nb.y)
        for li in poly.loop_indices:
            pb = mw @ me.vertices[me.loops[li].vertex_index].co
            c = lit(V(pb.x, pb.z, -pb.y) + ng * 0.05, ng)
            ca.data[li].color = (c[0], c[1], c[2], 1.0)
    me.color_attributes.active_color = ca
    o["room"] = ROOM
    o["ccf_static"] = True

bpy.ops.export_scene.gltf(filepath=OUT + ".glb", export_format="GLB", export_extras=True, export_yup=True,
                          export_apply=True, export_materials="EXPORT", export_vertex_color="ACTIVE")


# --- materiały bez cieniowania (KHR_materials_unlit, jak domy z ccf2gltf): dopisanie rozszerzenia w GLB
def patch_unlit(path):
    data = open(path, "rb").read()
    jl = struct.unpack("<I", data[12:16])[0]
    j = json.loads(data[20:20 + jl])
    rest = data[20 + jl:]
    for m in j.get("materials", []):
        m.setdefault("extensions", {})["KHR_materials_unlit"] = {}
    used = j.setdefault("extensionsUsed", [])
    if "KHR_materials_unlit" not in used:
        used.append("KHR_materials_unlit")
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    out = struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(js) + len(rest)) + struct.pack("<I", len(js)) + b"JSON" + js + rest
    open(path, "wb").write(out)
    return len(j.get("materials", []))


nm = patch_unlit(OUT + ".glb")


# --- kolizja i dane pokoju
def flat(tris):
    out = []
    for t in tris:
        for p in t:
            out += [round(p.x, 4), round(p.y, 4), round(p.z, 4)]
    return out


radar = []
for (a, b) in (((0, 0), (HX, 0)), ((HX, 0), (HX, HZ)), ((HX, HZ), (0, HZ)), ((0, HZ), (0, 0)),
               ((PX0, PZ0), (PX1, PZ0)), ((PX1, PZ0), (PX1, PZ1)), ((PX1, PZ1), (PX0, PZ1)), ((PX0, PZ1), (PX0, PZ0))):
    radar += [a[0], -a[1], b[0], -b[1]]   # x, z gry (z = −z Godota)
data = {
    "world": "Ext\\basen",
    "rooms": [ROOM, "na_zewnatrz"],
    "static": [{"tris": flat(col_tris), "surface": col_surf, "portal": col_portal, "object": [0] * len(col_tris)},
               {"tris": [], "surface": [], "portal": [], "object": []}],
    "portal_bsp": [{"tris": flat(pb_tris), "portal": pb_portal, "surface": [0] * len(pb_tris), "object": [0] * len(pb_tris)},
                   {"tris": [], "portal": [], "surface": [], "object": []}],
    "portals": [],
    "objects": [],
    "lights": {ROOM: LIGHTS},
    "radar": {ROOM: radar},
}
json.dump(data, open(OUT + ".json", "w"))
print("basen: obiekty", len(bpy.context.scene.objects), "materiały", nm, "trójkąty kolizji", len(col_tris),
      "woda", col_surf.count(15), "portale", len(pb_tris))
