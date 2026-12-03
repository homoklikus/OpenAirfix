# OpenAirfix Rozszerzony — tło menu głównego (makieta E10) [zasób własny]
# Scena: własne modele Rozszerzonego (AcHoverfly na pierwszym planie, AcKolibri dalej) nad morzem przy białych klifach,
# niebo z obłokami. Wszystko proceduralne (Blender 5.3, Cycles CPU), bez cudzych obrazów.
#   python3 menu_tlo.py <katalog z GLB> <wyjście.png> [szerokość] [wysokość] [próbki]
import math
import sys

import bpy
from mathutils import Euler, Vector

src, out = sys.argv[1], sys.argv[2]
W = int(sys.argv[3]) if len(sys.argv) > 3 else 1920
H = int(sys.argv[4]) if len(sys.argv) > 4 else 1080
SPP = int(sys.argv[5]) if len(sys.argv) > 5 else 48

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
sc.render.engine = "CYCLES"
sc.cycles.device = "CPU"
sc.cycles.samples = SPP
try:
    sc.cycles.use_denoising = True
except Exception:
    pass
sc.render.resolution_x, sc.render.resolution_y = W, H
sc.view_settings.view_transform = "AgX"
sc.view_settings.exposure = -0.3
sc.view_settings.look = "AgX - Medium High Contrast" if "AgX - Medium High Contrast" in [
    i.identifier for i in sc.view_settings.bl_rna.properties["look"].enum_items] else "None"


def node_mat(name, build):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    o = nt.nodes.new("ShaderNodeOutputMaterial")
    build(nt, o)
    return m


# --- niebo: Nishita + obłoki (szum w kopule jako mieszanka z bielą)
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
nt = w.node_tree
for n in list(nt.nodes):
    nt.nodes.remove(n)
out_n = nt.nodes.new("ShaderNodeOutputWorld")
sky_g = nt.nodes.new("ShaderNodeSeparateXYZ")
sky = nt.nodes.new("ShaderNodeValToRGB")
sky.color_ramp.elements[0].position = 0.0
sky.color_ramp.elements[0].color = (0.62, 0.75, 0.88, 1)
sky.color_ramp.elements[1].position = 0.45
sky.color_ramp.elements[1].color = (0.10, 0.30, 0.66, 1)
tc = nt.nodes.new("ShaderNodeTexCoord")
mp = nt.nodes.new("ShaderNodeMapping")
mp.inputs["Scale"].default_value = (1.0, 1.0, 3.2)
nz = nt.nodes.new("ShaderNodeTexNoise")
nz.inputs["Scale"].default_value = 2.4
nz.inputs["Detail"].default_value = 8.0
nz.inputs["Roughness"].default_value = 0.6
ramp = nt.nodes.new("ShaderNodeValToRGB")
ramp.color_ramp.elements[0].position = 0.58
ramp.color_ramp.elements[1].position = 0.75
sep = nt.nodes.new("ShaderNodeSeparateXYZ")
hor = nt.nodes.new("ShaderNodeMapRange")       # obłoki tylko nad horyzontem
hor.inputs["From Min"].default_value = 0.02
hor.inputs["From Max"].default_value = 0.25
mul = nt.nodes.new("ShaderNodeMath")
mul.operation = "MULTIPLY"
bg_sky = nt.nodes.new("ShaderNodeBackground")
bg_sky.inputs["Strength"].default_value = 1.0
bg_cl = nt.nodes.new("ShaderNodeBackground")
bg_cl.inputs["Color"].default_value = (1.0, 0.97, 0.92, 1)
bg_cl.inputs["Strength"].default_value = 1.3
mix = nt.nodes.new("ShaderNodeMixShader")
L = nt.links.new
L(tc.outputs["Generated"], mp.inputs["Vector"])
L(mp.outputs["Vector"], nz.inputs["Vector"])
L(nz.outputs["Fac"], ramp.inputs["Fac"])
L(tc.outputs["Generated"], sep.inputs["Vector"])
L(sep.outputs["Z"], hor.inputs["Value"])
L(ramp.outputs["Color"], mul.inputs[0])
L(hor.outputs["Result"], mul.inputs[1])
L(tc.outputs["Generated"], sky_g.inputs["Vector"])
L(sky_g.outputs["Z"], sky.inputs["Fac"])
L(sky.outputs["Color"], bg_sky.inputs["Color"])
L(mul.outputs["Value"], mix.inputs["Fac"])
L(bg_sky.outputs["Background"], mix.inputs[1])
L(bg_cl.outputs["Background"], mix.inputs[2])
L(mix.outputs["Shader"], out_n.inputs["Surface"])

sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy = 3.2
sun.data.color = (1.0, 0.93, 0.82)
sun.data.angle = math.radians(1.5)
sun.rotation_euler = Euler((math.radians(50), 0, math.radians(35)))
sc.collection.objects.link(sun)


# --- morze
def sea(nt, o):
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    b.inputs["Base Color"].default_value = (0.02, 0.12, 0.2, 1)
    b.inputs["Roughness"].default_value = 0.22
    wv = nt.nodes.new("ShaderNodeTexWave")
    wv.inputs["Scale"].default_value = 18.0
    wv.inputs["Distortion"].default_value = 9.0
    wv.inputs["Detail"].default_value = 4.0
    bm = nt.nodes.new("ShaderNodeBump")
    bm.inputs["Strength"].default_value = 0.08
    nt.links.new(wv.outputs["Fac"], bm.inputs["Height"])
    nt.links.new(bm.outputs["Normal"], b.inputs["Normal"])
    nt.links.new(b.outputs["BSDF"], o.inputs["Surface"])


bpy.ops.mesh.primitive_plane_add(size=4000, location=(0, 0, 0))
bpy.context.active_object.data.materials.append(node_mat("morze", sea))


# --- białe klify z zielonym grzbietem (kreda): wydłużona bryła z przemieszczeniem
def chalk(nt, o):
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tc_ = nt.nodes.new("ShaderNodeTexCoord")
    sp = nt.nodes.new("ShaderNodeSeparateXYZ")
    rp = nt.nodes.new("ShaderNodeValToRGB")
    rp.color_ramp.elements[0].position = 0.88
    rp.color_ramp.elements[0].color = (0.86, 0.85, 0.8, 1)
    rp.color_ramp.elements[1].position = 0.92
    rp.color_ramp.elements[1].color = (0.22, 0.42, 0.14, 1)
    nz_ = nt.nodes.new("ShaderNodeTexNoise")
    nz_.inputs["Scale"].default_value = 60.0
    nz_.inputs["Detail"].default_value = 10.0
    bm = nt.nodes.new("ShaderNodeBump")
    bm.inputs["Strength"].default_value = 0.5
    nt.links.new(tc_.outputs["Generated"], sp.inputs["Vector"])
    nt.links.new(sp.outputs["Z"], rp.inputs["Fac"])
    nt.links.new(rp.outputs["Color"], b.inputs["Base Color"])
    nt.links.new(nz_.outputs["Fac"], bm.inputs["Height"])
    nt.links.new(bm.outputs["Normal"], b.inputs["Normal"])
    b.inputs["Roughness"].default_value = 0.9
    nt.links.new(b.outputs["BSDF"], o.inputs["Surface"])


m_chalk = node_mat("kreda", chalk)
import random
import bmesh
rnd = random.Random(7)


def cliff(name, x0, x1, y0, h0, n=160):
    """pas klifu: urwista ściana od strony morza (−y), wierzch z trawą; poszarpana krawędź i wysokość"""
    bm = bmesh.new()
    cols = []
    hh = h0
    for i in range(n + 1):
        t = i / n
        x = x0 + (x1 - x0) * t
        hh = max(h0 * 0.6, min(h0 * 1.25, hh + rnd.uniform(-2.5, 2.5)))
        dy = rnd.uniform(-3.0, 3.0) + 10 * math.sin(t * 9.0)
        y = y0 + dy + (x - x0) * 0.35
        col = [bm.verts.new((x, y + rnd.uniform(-1, 1), z)) for z in (-2.0, hh * 0.35, hh * 0.7)]
        col.append(bm.verts.new((x, y + 1.5, hh)))
        col.append(bm.verts.new((x, y + 60.0, hh * 0.92)))
        cols.append(col)
    for i in range(n):
        for k in range(4):
            bm.faces.new((cols[i][k], cols[i + 1][k], cols[i + 1][k + 1], cols[i][k + 1]))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    sc.collection.objects.link(o)
    me.materials.append(m_chalk)
    return o


cliff("klif1", -500.0, 900.0, 650.0, 40.0)


# --- maszyny Rozszerzonego (własne modele)
def load(name, loc, rot, scale):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=f"{src}/{name}.glb")
    new = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new(name + "_root", None)
    sc.collection.objects.link(root)
    for o in new:
        if o.parent is None:
            o.parent = root
    root.location = loc
    root.rotation_euler = Euler([math.radians(a) for a in rot])
    root.scale = (scale,) * 3
    return root


load("AcHoverfly", (5.0, 8.0, 31.0), (3, -10, 283), 22.0)
load("AcKolibri", (48.0, 95.0, 52.0), (-4, 8, 280), 22.0)
load("AcF16", (5.0, 170.0, 62.0), (0, -25, 250), 22.0)

cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
sc.collection.objects.link(cam)
cam.location = (-4.0, -9.0, 29.5)
cam.data.lens = 30
look = Vector((2.2, 9.5, 32.3))
cam.rotation_euler = (look - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.camera = cam
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
print("zapisano", out)
