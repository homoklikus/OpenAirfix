# Etap 311 [rozszerzenie]: płomień i smuga z dyszy odrzutowca Rozszerzonego (F-16). Płomień — stożek z shaderem
# ext_dysza (długość i jasność z obrotów silnika: bieg jałowy — krótki niebieskawy, pełny gaz — długi dopalacz),
# smuga — cząstki CPU (renderer Compatibility) w układzie świata, gęstsze przy większej mocy. Wyłączone, gdy silnik
# stoi albo maszyna zniknęła (wrak). Położenie i średnica z siatki dyszy modelu (najdalszy tył siatki „Dysza”).
extends Node3D
class_name OaJetFlame

const FLAME_SHADER := preload("res://shaders/ext_dysza.gdshader")

var ac: OaAircraft
var flame: MeshInstance3D
var mat: ShaderMaterial
var smoke: CPUParticles3D
var radius := 0.012
var max_len := 0.34
var glow: MeshInstance3D

static func attach(model: Node3D, aircraft: OaAircraft, nozzle_name := "Dysza") -> OaJetFlame:
	var dz := model.find_child(nozzle_name, true, false) as MeshInstance3D
	if dz == null or dz.mesh == null:
		return null
	var f := OaJetFlame.new()
	f.name = "_oa_plomien"
	f.ac = aircraft
	# tył dyszy w układzie modelu (nos +Z — tył to najmniejsze z)
	var xf := OaExtAircraft.rel_xf(dz, model)
	var box: AABB = xf * dz.get_aabb()
	f.radius = maxf(0.004, minf(box.size.x, box.size.y) * 0.36)   # Etap 312: średnica wylotu (pomiar siatki: r ≈ 0.022)
	f.position = Vector3(box.get_center().x, box.get_center().y, box.position.z + 0.002)
	model.add_child(f)
	return f

func _ready() -> void:
	flame = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = radius
	cone.bottom_radius = radius * 0.22
	cone.height = 1.0
	cone.radial_segments = 16
	cone.rings = 6
	cone.cap_top = false      # bez denek — patrząc z tyłu widać przejrzysty stożek, nie jasny krążek
	cone.cap_bottom = false
	flame.mesh = cone
	mat = ShaderMaterial.new()
	mat.shader = FLAME_SHADER
	flame.material_override = mat
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.rotation = Vector3(-PI / 2, 0, 0)   # oś stożka Y → −Z (do tyłu)
	add_child(flame)
	smoke = CPUParticles3D.new()
	smoke.local_coords = false
	smoke.amount = 48
	smoke.lifetime = 1.6
	smoke.emitting = false
	smoke.direction = Vector3(0, 0, -1)
	smoke.spread = 4.0
	smoke.initial_velocity_min = 0.05
	smoke.initial_velocity_max = 0.12
	smoke.gravity = Vector3(0, 0.02, 0)
	smoke.damping_min = 0.3
	smoke.damping_max = 0.6
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 1.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 2.2))
	smoke.scale_amount_curve = sc
	var g := Gradient.new()
	g.set_color(0, Color(0.72, 0.71, 0.69, 0.0))
	g.add_point(0.15, Color(0.75, 0.74, 0.72, 0.16))
	g.set_color(g.get_point_count() - 1, Color(0.8, 0.8, 0.8, 0.0))
	smoke.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2(radius * 3.0, radius * 3.0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_texture = _soft_dot()
	q.material = sm
	smoke.mesh = q
	smoke.position = Vector3(0, 0, -radius * 6.0)   # smuga zaczyna się za płomieniem, nie kula przy dyszy
	add_child(smoke)
	# żar wylotu dyszy — jasny krążek widoczny z tyłu i z boku (płomień sam jest przejrzysty)
	glow = MeshInstance3D.new()
	var gq := QuadMesh.new()
	gq.size = Vector2(radius * 2.6, radius * 2.6)
	glow.mesh = gq
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	gm.no_depth_test = false
	gm.albedo_texture = _soft_dot()
	gm.albedo_color = Color(1.0, 0.62, 0.28)
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = Vector3(0, 0, -radius * 0.4)
	add_child(glow)

static var _dot: Texture2D = null
static func _soft_dot() -> Texture2D:
	if _dot == null:
		var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
		for y in 32:
			for x in 32:
				var d := Vector2(x - 15.5, y - 15.5).length() / 15.5
				img.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.6))
		_dot = ImageTexture.create_from_image(img)
	return _dot

var _log_t := 0.0

func _process(dt: float) -> void:
	# płomień od rozruchu (obroty rosną, zanim is_engine_running() zgłosi pracę silnika)
	var on := ac != null and is_instance_valid(ac) and ac.visible and (ac.is_engine_running() or ac.get_rpm() > 0.02)
	var p := clampf(ac.get_rpm(), 0.0, 1.0) if on else 0.0
	if OS.has_environment("OA_FLAME_TEST"):   # test wyglądu: stała moc (np. 1 — pełny dopalacz) niezależnie od silnika
		on = ac != null and ac.visible
		p = float(OS.get_environment("OA_FLAME_TEST"))
	if OS.has_environment("OA_FLAME_LOG"):
		_log_t += dt
		if _log_t > 1.0:
			_log_t = 0.0
			print("[płomień] %s silnik=%s rpm=%.2f gaz=%.2f poz=%s r=%.3f tył=%s góra=%s" % [ac.name, ac.is_engine_running(), ac.get_rpm(), ac.get_hud_throttle(), global_position, radius, -global_basis.z.normalized(), global_basis.y.normalized()])
	flame.visible = on
	glow.visible = on
	smoke.emitting = on and p > 0.3
	if not on:
		return
	var l := max_len * (0.18 + 0.82 * p * p) * (0.92 + 0.08 * sin(Time.get_ticks_msec() * 0.05))
	flame.scale = Vector3(1, l, 1)
	flame.position = Vector3(0, 0, -l * 0.5)
	mat.set_shader_parameter("power", p)
	# CPUParticles3D nie ma amount_ratio (tylko GPUParticles3D) — gęstość smugi przez przezroczystość
	smoke.color = Color(1, 1, 1, clampf((p - 0.3) / 0.7, 0.15, 1.0))
	var gs := 0.55 + 0.6 * p
	glow.scale = Vector3(gs, gs, gs)
	(glow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.55 + 0.25 * p, 0.25 + 0.35 * p) * (0.5 + 0.6 * p)
