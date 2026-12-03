# OpenAirfix Rozszerzona — Etap 292 (E8) [rozszerzenie, zasób własny]
# Ikona maszyny na wskaźnik kadłuba HUD (jak ikony Ac<typ> gry: 64×64, sylwetka z góry, nos w górę, złota farba
# z cieniowaniem). Sylwetka z modelu .glb renderowanego z góry (Blender, rzut prostokątny, maska alfa), kolory
# i cieniowanie dorysowane w PIL — bez cudzych obrazów.
#   python3 ikona.py <model.glb> <wyjście.png>
import math
import sys
import tempfile
from pathlib import Path

import bpy
from mathutils import Euler, Matrix, Vector
from PIL import Image, ImageChops, ImageFilter

SRC, OUT = Path(sys.argv[-2]).resolve(), Path(sys.argv[-1]).resolve()
SIZE, SS = 64, 8   # wynik i nadpróbkowanie

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(SRC))
# łopaty w położeniu symetrycznym względem osi kadłuba (jak skrzydła na ikonach samolotów gry): obrót węzła wirnika
# wokół jego osi; dla przeplatających się wirników Kolibri oba o ten sam kąt → lustrzane „X”
PHASE = {"AcHoverfly": {"rotor": math.pi / 2}, "AcKolibri": {"rotor": math.pi / 4, "rotor_b": math.pi / 4}}
for nm, a in PHASE.get(SRC.stem, {}).items():
    o = bpy.data.objects.get(nm)
    if o:
        o.matrix_world = o.matrix_world @ Matrix.Rotation(a, 4, "Z")
bpy.context.view_layer.update()
SKIP = ("rotor2", "rotor_b2", "rotor_tail2", "decal", "canopy", "sticker")
for o in list(bpy.context.scene.objects):
    if o.type != "MESH" or any(o.name.startswith(s) for s in SKIP):
        o.hide_render = True
lo, hi = Vector((1e9, 1e9, 1e9)), Vector((-1e9, -1e9, -1e9))
for o in bpy.context.scene.objects:
    if o.type == "MESH" and not o.hide_render:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
mid = (lo + hi) / 2
mid.x = 0.0   # oś kadłuba na środku ikony (jak samoloty gry); szerokość symetryczna wokół niej
span = max(2 * max(-lo.x, hi.x), hi.y - lo.y) * 1.04
cam = bpy.data.cameras.new("cam")
cam.type = "ORTHO"
cam.ortho_scale = span
co = bpy.data.objects.new("cam", cam)
bpy.context.scene.collection.objects.link(co)
co.location = (mid.x, mid.y, hi.z + 1.0)
co.rotation_euler = Euler((0.0, 0.0, math.pi))   # nos (−Y w Blenderze) u góry obrazu
sc = bpy.context.scene
sc.camera = co
sc.render.engine = "BLENDER_WORKBENCH"
sc.render.film_transparent = True
sc.render.resolution_x = sc.render.resolution_y = SIZE * SS
sc.display.shading.light = "FLAT"
sc.display.shading.color_type = "SINGLE"
sc.display.shading.single_color = (1, 1, 1)
tmp = Path(tempfile.mkdtemp()) / "maska.png"
sc.render.filepath = str(tmp)
bpy.ops.render.render(write_still=True)

mask = Image.open(tmp).getchannel("A").resize((SIZE, SIZE), Image.LANCZOS)
W = H = SIZE
# cieniowanie: jaśniej u góry (nos), ciemniej ku dołowi, krawędzie przyciemnione (wypukłość odlewu)
inner = mask.filter(ImageFilter.GaussianBlur(1.6))
img = Image.new("RGBA", (W, H))
px, mp, ip = img.load(), mask.load(), inner.load()
for y in range(H):
    t = y / (H - 1)
    top, bot = (214, 192, 40), (124, 90, 4)
    base = [top[i] + (bot[i] - top[i]) * t for i in range(3)]
    for x in range(W):
        a = mp[x, y]
        if a == 0:
            continue
        k = 0.62 + 0.38 * (ip[x, y] / 255.0)   # brzeg ciemniejszy
        px[x, y] = (int(base[0] * k), int(base[1] * k), int(base[2] * k), a)
img.save(OUT)
print("ikona", OUT, "pokrycie", sum(1 for v in mask.getdata() if v > 128))
