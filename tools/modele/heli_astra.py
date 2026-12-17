# OpenAirfix Rozszerzona — Etap 311 [rozszerzenie]: śmigłowce Astry (Referencje/Hoverfly_V2, Referencje/Kolibri)
# z dwiema poprawkami pod kontrakt modeli gry: (1) figurka pilota („pilot”) z poprzedniego modelu (Etap 289/291,
# zasób własny) w fotelu — nowe modele mają pusty fotel; (2) Hoverfly: punkty naklejek ogona zamienione stronami
# (stickertail_1 rzutuje na lewą burtę, stickertail_2 na prawą — konwencja węzłów gry, jak w poprzednich modelach).
# Reszta modelu bez zmian.   python3 heli_astra.py <nowy.glb> <stary.glb> <wyjście.glb> <x> <y> <z_góra_głowy> [zamień_ogon]
import sys
import bpy
from mathutils import Vector

a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
src, old, out = a[0], a[1], a[2]
px, py, ptop = float(a[3]), float(a[4]), float(a[5])
swap = len(a) > 6 and a[6] == "1"

def bbox(o):
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for c in o.bound_box:
        w = o.matrix_world @ Vector(c)
        lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=old)
pilot = bpy.data.objects["pilot"]
mw0 = pilot.matrix_world.copy()
pilot.parent = None
pilot.matrix_world = mw0
bpy.context.view_layer.update()
keep = {pilot}
for o in list(bpy.data.objects):
    if o not in keep:
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.outliner.orphans_purge(do_recursive=True)   # tekstury starego modelu — nazwy obrazów nowego bez „.001”
bpy.ops.import_scene.gltf(filepath=src)
for o in bpy.data.objects:
    if o.name.startswith("pilot") and o is not pilot:
        print("uwaga: nowy model ma już", o.name)
lo, hi = bbox(pilot)
c = (lo + hi) / 2
pilot.location += Vector((px, py, ptop)) - Vector((c.x, c.y, hi.z))
bpy.context.view_layer.update()
body = bpy.data.objects.get("body")
if body:
    mw = pilot.matrix_world.copy()
    pilot.parent = body
    pilot.matrix_world = mw
    bpy.context.view_layer.update()
print("pilot:", tuple(round(v, 3) for v in bbox(pilot)[0]), tuple(round(v, 3) for v in bbox(pilot)[1]))
if swap:
    t1, t2 = bpy.data.objects["stickertail_1"], bpy.data.objects["stickertail_2"]
    m1, m2 = t1.matrix_world.copy(), t2.matrix_world.copy()
    t1.matrix_world.translation = m2.translation
    t2.matrix_world.translation = m1.translation
    print("ogon: stickertail_1 →", tuple(round(v, 3) for v in t1.matrix_world.translation), "stickertail_2 →", tuple(round(v, 3) for v in t2.matrix_world.translation))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_extras=True, export_yup=True)
