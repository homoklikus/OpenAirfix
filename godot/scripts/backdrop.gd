class_name OaBackdrop
extends RefCounted
# Etap 173 (R60): tło świata z chunku BCKD (.world) — sceny Graphics\Backdrops\*.ccf, przekonwertowane do
# res://converted/backdrops/<nazwa>.glb (ccf2gltf --ccf … --frame scene).
# Misja (AfEngine, NfEngine): co klatkę węzeł „backdrop” w położeniu kamery (+0x84 → +0x94, 0x10040505…0x10040525),
# siatki clouds0, clouds1, … przesuwają drugą współrzędną mapowania o dt·0.05 (dt = czas klatki w ms · 0.001, prędkość
# NfEngine +0x10c = 0.05 z konstruktora 0x1003f9e0; 0x10040529…0x1004062c); rysowanie (0x10040777…0x10040848): pokój tła
# z odcięciem near…10000 i Render(false), potem dom z odcięciem near…far i Render(true) — dom zawsze przykrywa tło [kod].
# Edytor domu (Dogfighter.exe 0x42b2ca…0x42b549): to samo, tylko w trybie kamery swobodnej, prędkość 0.05 [kod].
# Port: materiały tła z shaderem, który przesuwa głębię w wąskie pasmo tuż przy dalszej płaszczyźnie (kolejność
# według odległości zachowana — chmury przed kopułą), więc każda inna geometria jest przed tłem jak po osobnym
# przebiegu [projekt własny: zamiast drugiego Render]. Tło bez oświetlenia (unshaded), tekstura × kolor wierzchołka.

const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_always;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float v_offset = 0.0;
uniform float z_near_band = -0.9996;
uniform float z_far_band = -0.9998;
varying vec2 uv;
void vertex() {
	vec4 vpos = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec4 p = PROJECTION_MATRIX * vpos;
	float t = clamp(length(vpos.xyz) / 2000.0, 0.0, 1.0);
	p.z = p.w * mix(z_near_band, z_far_band, t);
	POSITION = p;
	uv = UV + vec2(0.0, v_offset);
}
void fragment() {
	vec4 c = texture(tex, uv) * albedo * COLOR;
	ALBEDO = c.rgb;
}
"""

static var _shader: Shader = null

# Pasmo głębi z/w w przestrzeni przycięcia: renderer gl_compatibility Godota 4.7 ma głębię odwróconą z NDC −1…1
# (−1 = dal) — ustalone doświadczalnie (Etap 173: przy +0.0002 tło przykrywało dom dalej niż ≈ 0.5 j., przy +0.9998
# — cały dom; przy −0.9996…−0.9998 dom zawsze przed tłem) [pomiar].
static func band() -> Vector2:
	if OS.has_environment("OA_BKD_BAND"):   # diagnostyka konwencji głębi
		var v := OS.get_environment("OA_BKD_BAND").split(",")
		return Vector2(float(v[0]), float(v[1]))
	return Vector2(-0.9996, -0.9998)

static func scene_path(bckd: String) -> String:
	if bckd == "":
		return ""
	var nm := bckd.replace("\\", "/").get_file().get_basename().to_lower()
	var res := "res://converted/backdrops/%s.glb" % nm
	return res if ResourceLoader.exists(res) else ""

# Tworzy węzeł tła; materiały chmur (siatki clouds%d) w meta „clouds”.
static func create(bckd: String) -> Node3D:
	var res := scene_path(bckd)
	if res == "":
		return null
	var ps: PackedScene = load(res)
	if ps == null:
		return null
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var root := Node3D.new()
	root.name = "Backdrop"
	var sc := ps.instantiate()
	root.add_child(sc)
	var clouds: Array = []
	var b := band()
	for mi in sc.find_children("*", "MeshInstance3D", true, false):
		var cl := String(mi.name).to_lower().begins_with("clouds")
		for i in mi.mesh.get_surface_count():
			var src = mi.get_active_material(i)
			var m := ShaderMaterial.new()
			m.shader = _shader
			if src is BaseMaterial3D:
				m.set_shader_parameter("tex", src.albedo_texture)
				m.set_shader_parameter("albedo", src.albedo_color)
			m.set_shader_parameter("z_near_band", b.x)
			m.set_shader_parameter("z_far_band", b.y)
			mi.set_surface_override_material(i, m)
			if cl:
				clouds.append(m)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 16384.0   # kopuła wokół kamery — bez odrzucania przez bryłę widzenia / dal
	root.set_meta("clouds", clouds)
	root.set_meta("v", 0.0)
	return root

# Co klatkę: położenie kamery i przesunięcie chmur o dt·speed (zawijane o 1).
static func update(node: Node3D, cam_pos: Vector3, dt: float, speed := 0.05) -> void:
	if node == null:
		return
	node.global_position = cam_pos
	var v := fposmod(float(node.get_meta("v", 0.0)) + dt * speed, 1.0)
	node.set_meta("v", v)
	for m in node.get_meta("clouds", []):
		m.set_shader_parameter("v_offset", v)
