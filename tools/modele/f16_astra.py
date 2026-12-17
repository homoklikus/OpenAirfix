# OpenAirfix Rozszerzona — Etap 311 [rozszerzenie]: model F-16C „Jastrząb 4040” (Astra, Referencje/F16C_4040) dopasowany
# do gry: obrót (nos −Y Blendera = +Z Godota, jak wszystkie modele gry), skala do długości poprzedniego AcF16
# (0.652 j.), środek jak poprzedni kadłub (bez podwozia), węzły gry przeniesione z poprzedniego modelu (punkty broni,
# smugi z końcówek skrzydeł, special0), naklejki rzutowane na nową powierzchnię (promień w pionie / w poziomie).
#   python3 f16_astra.py <F16C_4040.glb> <stary AcF16.glb> <wyjście AcF16.glb>
import sys, math
import bpy
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

src, old, out = sys.argv[-3:]

def bbox(objs):
    lo = Vector((1e9,) * 3); hi = Vector((-1e9,) * 3)
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w)); hi = Vector(map(max, hi, w))
    return lo, hi

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=old)
old_objs = list(bpy.data.objects)
gear = ("wheel", "strut")
olo, ohi = bbox([o for o in old_objs if o.type == 'MESH' and not o.name.startswith(gear)])
keep = {}
for o in old_objs:
    if o.type == 'EMPTY' and o.name.startswith(("mgun", "cannon", "rocket", "bomb", "special", "vapor", "sticker")):
        keep[o.name] = o.matrix_world.copy()
    if o.name == "pilot":   # fotel pilota: znacznik w miejscu figurki poprzedniego modelu (nowy model ma własną kabinę)
        lo_, hi_ = bbox([o])
        keep["pilot"] = Matrix.Translation((lo_ + hi_) / 2)
for o in old_objs:
    bpy.data.objects.remove(o, do_unlink=True)
for m in list(bpy.data.meshes):
    bpy.data.meshes.remove(m)

bpy.ops.import_scene.gltf(filepath=src)
new = [o for o in bpy.data.objects]
meshes = [o for o in new if o.type == 'MESH']
root = bpy.data.objects.new("AcF16_model", None)
bpy.context.scene.collection.objects.link(root)
for o in new:
    if o.parent is None:
        o.parent = root
root.rotation_euler = (0, 0, math.pi)
bpy.context.view_layer.update()
nlo, nhi = bbox(meshes)
s = (ohi.y - olo.y) / (nhi.y - nlo.y)
root.scale = (s, s, s)
bpy.context.view_layer.update()
nlo, nhi = bbox(meshes)
oc = (olo + ohi) / 2; nc = (nlo + nhi) / 2
root.location = Vector((oc.x - nc.x, olo.y - nlo.y, oc.z - nc.z))
bpy.context.view_layer.update()
nlo, nhi = bbox(meshes)
print("skala %.5f  stary kadłub %s..%s  nowy %s..%s" % (s, tuple(round(v, 3) for v in olo), tuple(round(v, 3) for v in ohi), tuple(round(v, 3) for v in nlo), tuple(round(v, 3) for v in nhi)))
# zastosowanie przekształceń (siatki w jednostkach gry, bez korzenia ze skalą)
bpy.ops.object.select_all(action='DESELECT')
for o in new:
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
bpy.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
bpy.data.objects.remove(root, do_unlink=True)
for o in new:
    if o.type == 'EMPTY':
        bpy.data.objects.remove(o, do_unlink=True)
meshes = [o for o in bpy.data.objects if o.type == 'MESH']
# owiewka kabiny jako osobny węzeł „canopyout” (jak w modelach gry) — ściany z materiałem „Oslona kabiny”
for o in list(meshes):
    idx = [i for i, m in enumerate(o.data.materials) if m and m.name.startswith("Oslona kabiny")]
    if not idx:
        continue
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='DESELECT')
    for i in idx:
        o.active_material_index = i
        bpy.ops.object.material_slot_select()
    bpy.ops.mesh.separate(type='SELECTED')
    bpy.ops.object.mode_set(mode='OBJECT')
    for c in bpy.context.selected_objects:
        if c != o:
            c.name = "canopyout"
            print("owiewka kabiny wydzielona z %s: %d ścian" % (o.name, len(c.data.polygons)))
    break
meshes = [o for o in bpy.data.objects if o.type == 'MESH']

# BVH całego modelu do rzutowania naklejek
import bmesh
bm = bmesh.new()
dg = bpy.context.evaluated_depsgraph_get()
for o in meshes:
    t = bmesh.new(); t.from_object(o, dg); t.transform(o.matrix_world)
    me = bpy.data.meshes.new("_tmp"); t.to_mesh(me); bm.from_mesh(me); bpy.data.meshes.remove(me); t.free()
tree = BVHTree.FromBMesh(bm)
span_old = ohi.x - olo.x; span_new = nhi.x - nlo.x
for name, mw in keep.items():
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    loc = mw.translation.copy()
    if name.startswith("vapor"):
        loc.x *= span_new / span_old
    if name.startswith("sticker"):
        d = None
        if name.startswith("stickertop"):
            hit = tree.ray_cast(Vector((loc.x, loc.y, nhi.z + 0.1)), Vector((0, 0, -1)))
        elif name.startswith("stickerbot"):
            hit = tree.ray_cast(Vector((loc.x, loc.y, nlo.z - 0.1)), Vector((0, 0, 1)))
        else:
            sx = 1 if loc.x > 0 else -1
            hit = tree.ray_cast(Vector((sx * 0.5, loc.y, loc.z)), Vector((-sx, 0, 0)))
        if hit[0] is not None:
            print("  %s: %s → %s" % (name, tuple(round(v, 3) for v in loc), tuple(round(v, 3) for v in hit[0])))
            loc = hit[0]
        else:
            print("  %s: brak trafienia — położenie z poprzedniego modelu" % name)
    e.matrix_world = Matrix.Translation(loc) @ mw.to_3x3().to_4x4()
bm.free()
tris = sum(len(o.data.loop_triangles) for o in meshes if (o.data.calc_loop_triangles() or True))
print("siatek %d, trójkątów %d, węzłów gry %d (%s)" % (len(meshes), tris, len(keep), ", ".join(sorted(keep))))
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_extras=True, export_yup=True)
