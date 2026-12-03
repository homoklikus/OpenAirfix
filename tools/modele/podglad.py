# podgląd modelu GLB (Cycles, CPU): python3 podglad.py <plik.glb> <wyjście.png> [kąt_stopnie] [wysokość]
import math
import sys

import bpy
from mathutils import Vector

src, out = sys.argv[-4], sys.argv[-3]
ang = math.radians(float(sys.argv[-2]))
elev = float(sys.argv[-1])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.samples = 24
sc.cycles.device = "CPU"
sc.render.resolution_x, sc.render.resolution_y = 800, 500
sc.render.film_transparent = False
w = bpy.data.worlds.new("w")
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.78, 0.8, 0.84, 1)
w.node_tree.nodes["Background"].inputs[1].default_value = 0.9
sc.world = w
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
d = 0.9
cam.location = (d * math.sin(ang), -d * math.cos(ang), elev)
cam.rotation_euler = (Vector((0, 0.05, 0.02)) - cam.location).to_track_quat("-Z", "Y").to_euler()
cam.data.lens = 50
sc.camera = cam
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (0.7, 0.2, 0.8)
sc.collection.objects.link(sun)
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("podgląd", out)
