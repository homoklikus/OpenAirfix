import math, sys, bpy
from mathutils import Vector
src, out = sys.argv[-2], sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE" if "BLENDER_EEVEE" in [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items] else "CYCLES"
sc.render.resolution_x, sc.render.resolution_y = 960, 540
sc.cycles.samples = 16 if sc.render.engine == "CYCLES" else 0
# materiały unlit: dopnij kolor wierzchołków (mnożenie) jak OaPrelit
for m in bpy.data.materials:
    if not m.use_nodes: continue
    nt = m.node_tree
    tex = next((n for n in nt.nodes if n.type == "TEX_IMAGE"), None)
    outn = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    for n in list(nt.nodes):
        if n not in (tex, outn): nt.nodes.remove(n)
    va = nt.nodes.new("ShaderNodeVertexColor"); va.layer_name = "Color"
    mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = "RGBA"; mul.blend_type = "MULTIPLY"; mul.inputs[0].default_value = 1
    em = nt.nodes.new("ShaderNodeEmission")
    if tex: nt.links.new(tex.outputs[0], mul.inputs[6])
    nt.links.new(va.outputs[0], mul.inputs[7])
    nt.links.new(mul.outputs[2], em.inputs[0])
    if tex and ("woda" in m.name or "lisc" in m.name):
        tr = nt.nodes.new("ShaderNodeBsdfTransparent"); mx = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(tex.outputs[1], mx.inputs[0]); nt.links.new(tr.outputs[0], mx.inputs[1]); nt.links.new(em.outputs[0], mx.inputs[2])
        nt.links.new(mx.outputs[0], outn.inputs[0])
    else:
        nt.links.new(em.outputs[0], outn.inputs[0])
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam)
B = lambda x, y, z: Vector((x, -z, y))
import json as _j
VIEWS = _j.loads(sys.argv[-3]) if sys.argv[-3].startswith("[") else [((3, 9, 41), (40, 0, 16)), ((60, 14, 4), (24, -3, 30))]
for i, (p, t) in enumerate(VIEWS):
    cam.location = B(*p)
    cam.rotation_euler = (B(*t) - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 18
    sc.camera = cam
    sc.render.filepath = out.replace(".png", f"_{i}.png")
    bpy.ops.render.render(write_still=True)
