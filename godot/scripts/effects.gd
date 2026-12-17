extends Node3D
class_name OaEffects
# Etap 60: efekty wizualne AfFX.type (FxFire …) — sprite'y CcSprite jako czworokąty zwrócone do kamery.
#
# CcSprite (Cc.dll): SetSize(w, h) 0x10014690 zapisuje półwymiary w·0.5, h·0.5 (+0x44, +0x48) i promień
# odcięcia √(…) (+0x40) — rozmiar podany do SetSize to pełna szerokość / wysokość czworokąta [kod].
# CcSpriteTemplate::SetAlphaMode: 1 — INVDESTCOLOR / ONE („screen”: 1 − (1 − dst)(1 − src)), 3 — SRCALPHA /
# INVSRCALPHA [kod gtDirect3D 0x10004520 / 0x10004550]. W trybie 1 sterownik mnoży kolor wierzchołka przez krycie
# (ARGB = 0xff, a·r, a·g, a·b — 0x100033f5…0x1000342f), alfa w mieszaniu nie bierze udziału [kod, Etap 269].
# Port (R108): blend_add z kolorem s·(1 − d), d z tekstury ekranu (obraz po przebiegu nieprzezroczystym) — wynik
# s + d − s·d jak w grze; nakładające się sprite'y trybu 1 sumują s·(1 − d) zamiast składać „screen” po kolei
# [uproszczenie: różnica rzędu s₁·s₂·(1 − d); tekstura ekranu Godota kopiowana raz przed przebiegiem przezroczystym].
# CcLight (dwa promienie: pełne i zanikające) — OaLightMapLight: warstwa mapy światła na wielokątach pokoju (Etap 91,
# lightmap_light.gd); OmniLight3D tylko bez danych BSP [uproszczenie].

const TEX_DIR := "Graphics/Effects/Textures/"

const SHADER := """
shader_type spatial;
render_mode unshaded, %s, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
instance uniform vec4 tint = vec4(1.0);
instance uniform float size = 1.0;
instance uniform float rot = 0.0;
void vertex() {
	vec2 v = VERTEX.xy * size;
	float c = cos(rot);
	float s = sin(rot);
	vec4 centre = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	centre.xy += vec2(c * v.x - s * v.y, s * v.x + c * v.y);
	POSITION = PROJECTION_MATRIX * centre;
	//SOFTV
}
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * tint.rgb;
	ALPHA = t.a * tint.a;
	//SOFTF ALPHA *= soft_fade(SCREEN_UV, INV_PROJECTION_MATRIX);
}
"""
# tryb 1 (R108, Etap 269): kolor·krycie (gtDirect3D 0x100033f5), mieszanie INVDESTCOLOR / ONE = s·(1 − d) + d
const SCREEN_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
instance uniform vec4 tint = vec4(1.0);
instance uniform float size = 1.0;
instance uniform float rot = 0.0;
void vertex() {
	vec2 v = VERTEX.xy * size;
	float c = cos(rot);
	float s = sin(rot);
	vec4 centre = MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0);
	centre.xy += vec2(c * v.x - s * v.y, s * v.x + c * v.y);
	POSITION = PROJECTION_MATRIX * centre;
	//SOFTV
}
void fragment() {
	vec4 t = texture(tex, UV);
	vec3 s = t.rgb * tint.rgb * tint.a;
	//SOFTF s *= soft_fade(SCREEN_UV, INV_PROJECTION_MATRIX);
	vec3 d = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	ALBEDO = s * (vec3(1.0) - d);
	ALPHA = 1.0;
}
"""

# Etap 283 (E5) [rozszerzenie]: miękkie cząstki — krycie sprite'a zanika, gdy sprite wchodzi w geometrię (różnica głębi
# sceny i sprite'a w układzie kamery, zakres 0.4·rozmiar); głębia z hint_depth_texture (Compatibility: NDC = 2·d − 1)
const SOFT_CODE := """
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
varying float v_depth;
float soft_fade(vec2 suv, mat4 inv_proj) {
	float d = textureLod(depth_tex, suv, 0.0).r;
	vec4 vp = inv_proj * vec4(suv * 2.0 - 1.0, d * 2.0 - 1.0, 1.0);
	float scene = -vp.z / vp.w;
	return clamp((scene - v_depth) / max(0.4 * size, 0.02), 0.0, 1.0);
}
"""
static func _soft(code: String) -> String:
	if not OaDisplay.soft_particles:
		return code
	return code.replace("instance uniform float rot = 0.0;", "instance uniform float rot = 0.0;" + SOFT_CODE) \
		.replace("//SOFTV", "v_depth = -centre.z;").replace("//SOFTF ", "")

# Etap 283 (E5) [rozszerzenie]: gęstość efektów ×1…3 — dodatkowe cząstki gromad NfParticle w osobnej liście „xparts”,
# losowane własnym generatorem (_xrng), więc ciąg MSVCRT rand() rozgrywki (OaRand) zostaje bez zmian
var _xrng := RandomNumberGenerator.new()

var _quad: QuadMesh
var _mats := {}          # "nazwa|tryb" → ShaderMaterial
var _shaders := {}
var effects: Array = []  # słowniki efektów aktywnych
var game = null          # mission_game (obrażenia od ognia)

# Detal efektów NfMain+0x13c (Etap 68): ustawienie „detail_effects” (zakres 1…100, AfEngine 0x1004a26d…0x1004a293:
# int w +0x138, float +0x13c = int·0.01) [kod]. Wartość z user.ini gracza („sets detail_effects "100"”), domyślnie 100
# (Cc.dll: sets detail_effects "100"). Mnoży liczby cząstek: odłamki FxDebrisBurst i ich dym, FxSmoke.
static var detail := 1.0

static func load_detail(game_dir: String) -> void:
	detail = 1.0
	if game_dir == "":
		return
	var f := FileAccess.open(game_dir.path_join("user.ini"), FileAccess.READ)
	if f == null:
		return
	while not f.eof_reached():
		var ln := f.get_line().strip_edges()
		if ln.to_lower().begins_with("sets detail_effects"):
			var v := ln.substr(19).strip_edges().trim_prefix("\"").trim_suffix("\"").to_int()
			if v >= 1 and v <= 100:
				detail = 0.01 * v

func _ready() -> void:
	_quad = QuadMesh.new()
	_quad.size = Vector2.ONE

# --------------------------------------------------------------------------------- wspólne

func _texture(name: String) -> Texture2D:
	var t: Texture2D = null
	if OaUi.game_dir != "":
		t = OaUi.tex(name if name.contains("/") else TEX_DIR + name)
	if t == null:   # bez archiwum gry: miękkie koło [uproszczenie]
		if OaUi.game_dir != "":
			OaUi.r87("tekstura efektu: " + name)
		var g := GradientTexture2D.new()
		g.fill = GradientTexture2D.FILL_RADIAL
		g.fill_from = Vector2(0.5, 0.5)
		g.fill_to = Vector2(1.0, 0.5)
		var gr := Gradient.new()
		gr.set_color(0, Color(1, 1, 1, 1))
		gr.set_color(1, Color(0, 0, 0, 0))
		g.gradient = gr
		t = g
	return t

func material(tex_name: String, alpha_mode: int) -> ShaderMaterial:
	var key := "%s|%d" % [tex_name, alpha_mode]
	if _mats.has(key):
		return _mats[key]
	var blend := "screen" if alpha_mode == 1 else "blend_mix"
	if not _shaders.has(blend):
		var sh := Shader.new()
		sh.code = _soft(SCREEN_SHADER if alpha_mode == 1 else SHADER % blend)
		_shaders[blend] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[blend]
	m.set_shader_parameter("tex", _texture(tex_name))
	_mats[key] = m
	return m

func new_sprite(mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 64.0
	mi.visible = false
	add_child(mi)
	return mi

static func sprite_set(mi: MeshInstance3D, p: Vector3, size: float, col: Color, rot := 0.0) -> void:
	mi.global_position = p
	mi.set_instance_shader_parameter("size", size)
	mi.set_instance_shader_parameter("tint", col)
	mi.set_instance_shader_parameter("rot", rot)

func _process(dt: float) -> void:
	if dt <= 0.0:
		return
	vertex_lights = vertex_lights.filter(func(x): return is_instance_valid(x))
	var prof := OS.has_environment("OA_FPS_LOG")
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		var t0 := Time.get_ticks_usec() if prof else 0
		if not bool(call("_update_" + String(e["kind"]), e, dt)):
			_free(e)
			effects.remove_at(i)
		if prof:
			var k := String(e["kind"])
			_prof[k] = int(_prof.get(k, 0)) + Time.get_ticks_usec() - t0
			_prof_cnt[k] = int(_prof_cnt.get(k, 0)) + 1
	if prof:
		_prof_t += dt
		_prof_fr += 1
		if _prof_t >= 1.0:
			var out := []
			for k in _prof:
				out.append("%s %.1f ms/kl. (%d)" % [k, _prof[k] / 1000.0 / _prof_fr, _prof_cnt[k] / _prof_fr])
			print("[fps] efekty: %d, %s; światła wierzchołkowe %d" % [effects.size(), ", ".join(out), vertex_lights.size()])
			_prof.clear()
			_prof_cnt.clear()
			_prof_t = 0.0
			_prof_fr = 0

var _prof := {}
var _prof_cnt := {}
var _prof_t := 0.0
var _prof_fr := 0

func _free(e: Dictionary) -> void:
	for n in e.get("nodes", []):
		if is_instance_valid(n):
			n.queue_free()

func clear() -> void:
	for e in effects:
		_free(e)
	effects.clear()

# --------------------------------------------------------------------------------- FxFire (AfFX 0x10008090)
# Szablony: ogień af_fire (SetAlphaMode 1), dym af_smoke_white (SetAlphaMode 3) [kod].
# Instancja 0x10008400: 31 CcSprite, kolor (0.878, 0.498, 0.498, 1), rozmiar 1, ukryte; życie +0x78/+0x7c = 5 [kod].
# Zdarzenia (0x10008b60): 0xa2 życie, 0xa0 R, 0x6d położenie, 0x6e prędkość (|v|), 0x72 pokój, 0x7a dryf,
# 0xa5 start [kod]. Argumenty jak w IaFlammable::Ignite 0x100115f0 (życie 100000, R, prędkość 1.5) [kod].

const FIRE_COL := Color(0.878, 0.498, 0.498, 1.0)

func fire(pos: Vector3, r: float, speed := 1.5, life := 5.0, drift := Vector3.ZERO) -> Dictionary:
	var e := {"kind": "fire", "pos": pos, "r": r, "speed": speed, "life": life, "drift": drift,
		"intensity": 0.0, "phase": 0.0, "dmg_t": 0.0, "parts": [], "nodes": []}
	var mf := material("af_fire", 1)
	# start 0xa5: 30 cząstek, y = (i + rand)·R/30, x/z = (rand − 0.5)·0.1R [kod]
	for i in 30:
		var mi := new_sprite(mf)
		e["nodes"].append(mi)
		e["parts"].append({"node": mi, "y": (i + OaRand.randf()) * r / 30.0,
			"off": Vector3((OaRand.randf() - 0.5) * 0.1 * r, 0.0, (OaRand.randf() - 0.5) * 0.1 * r)})
	var glow := new_sprite(mf)   # sprite 30 — blask w położeniu ognia
	e["glow"] = glow
	e["nodes"].append(glow)
	# dwa CcLight: pierwsze z mapą af_lightmap_1 (promień 0.35R, 0x10008e27), drugie bez mapy (1.5R) [kod, Etap 237]
	var l1 := _omni()
	l1.light_color = Color(0.937, 0.365, 0.078)
	l1.shadow_enabled = false
	var l2 := _omni(-1, false)   # drugie światło bez mapy (0x10008e70…, Etap 237) [kod]
	l2.light_color = Color(1.0, 0.498, 0.063)
	l2.omni_range = 1.5 * r
	l2.shadow_enabled = false
	for l in [l1, l2]:
		l.light_energy = 0.0
		add_child(l)
		l.global_position = pos
		e["nodes"].append(l)
	e["l1"] = l1
	e["l2"] = l2
	effects.append(e)
	return e

# Update 0x100085d0 [kod]
func _update_fire(e: Dictionary, dt: float) -> bool:
	var r: float = e["r"]
	var pos: Vector3 = e["pos"]
	e["life"] = float(e["life"]) - dt
	if float(e["life"]) > 0.0:
		e["intensity"] = minf(1.0, float(e["intensity"]) + dt)
	else:
		e["intensity"] = float(e["intensity"]) - 0.5 * dt
		if float(e["intensity"]) < 0.0:
			return false
	var inten: float = e["intensity"]
	e["phase"] = float(e["phase"]) + OaRand.randf() * 10.0 * dt
	var flick := clampf(0.75 + 0.25 * sin(float(e["phase"])) + 0.3 * OaRand.randf() - 0.15, 0.0, 1.0)
	var l1: OmniLight3D = e["l1"]
	l1.omni_range = maxf(0.001, flick * r * 0.35)   # promienie 0.15R / 0.35R · flick
	l1.light_energy = inten
	var l2: OmniLight3D = e["l2"]
	l2.light_energy = flick * inten
	var mf := material("af_fire", 1)
	var ms := material("af_smoke_white", 3)
	var drift: Vector3 = e["drift"]
	var k := 0
	for pt in e["parts"]:
		var y: float = float(pt["y"]) + float(e["speed"]) * r * dt * 0.3
		if y > r:
			y -= r
			pt["off"] = Vector3((OaRand.randf() - 0.5) * 0.1 * r, 0.0, (OaRand.randf() - 0.5) * 0.1 * r)
		pt["y"] = y
		var h := y / r
		var t := (1.0 - h) * inten
		var mi: MeshInstance3D = pt["node"]
		var a: float
		var size: float
		var col: Color
		if t >= 0.6:
			a = (t - 0.6) * 2.5
			size = a * r * 0.2 + 0.05
			col = Color(FIRE_COL.r, FIRE_COL.g, FIRE_COL.b, a)
			mi.material_override = mf
		else:
			a = t * 1.6667 * 0.8 + 0.2
			size = a * 0.3 * r
			col = Color(0.627, FIRE_COL.g, FIRE_COL.b, a)
			mi.material_override = ms
		var off: Vector3 = pt["off"]
		var p := Vector3(pos.x + a * off.x + h * h * drift.x * r, pos.y + y, pos.z + a * off.z + h * h * drift.z * r)
		var sgn := 1.0 if k % 2 == 0 else -1.0
		sprite_set(mi, p, size, col, sgn * TAU * h * h)
		mi.visible = true
		k += 1
	var glow: MeshInstance3D = e["glow"]
	sprite_set(glow, pos, 0.16 * r + 0.05 * inten, Color(FIRE_COL.r, FIRE_COL.g, FIRE_COL.b, inten * 0.8))
	glow.visible = true
	# obrażenia co 0.2 s (serwer): pojazdy z d² < (0.2R)⁴ od pos + (0, 0.2R, 0), zdarzenie 0x7d
	# o wartości 5·(1 − d²/(0.2R)⁴) [kod]
	e["dmg_t"] = float(e["dmg_t"]) + dt
	if game != null and float(e["dmg_t"]) >= 0.2:
		e["dmg_t"] = float(e["dmg_t"]) - 0.2
		var c := pos + Vector3(0.0, 0.2 * r, 0.0)
		var lim := pow(0.2 * r, 4.0)
		for uid in game.actors.keys():
			var ac: Dictionary = game.actors[uid]
			if not ac["alive"] or not (ac["kind"] in ["air", "ground"]):
				continue
			var d2: float = (ac["node"].global_position - c).length_squared()
			if d2 < lim:
				game.damage(uid, 5.0 * (1.0 - d2 / lim), 0)
	return true

# --------------------------------------------------------------------------------- FxExplosionAnim (AfFX 0x10005c10)
# Typ: 3 animacje × 6 klatek „expl%d_%d” z Graphics\Effects\Explosions, szablony z SetAlphaMode(1) [kod: 0x10005e42…].
# Instancja 0x100060b0: czas +0xa0 = 5, animacja +0xdc = 0.8, R +0xac = 8; dwa CcLight z af_lightmap_1 [kod].
# Zdarzenie 0xe3 (0x100066b0): +0x11 położenie, +0x1d kierunek v, +0x29 pokój, +0x31 R, +0x35, +0x39 D,
# +0x3d fala uderzeniowa; potem start (slot 14, 0x10006770) [kod]. Rakieta 0x100104b0 podaje jako v pole +0xe8
# pocisku = PhLine +0x40 — normalna płaszczyzny węzła BSP trafienia, zero bez trafienia BSP (Cc 0x1003975b; Etap 127,
# OQ 21) [kod]. Ślad wybuchu AfImpactMark::Feed(pos, −v, 0.5R) —
# rzutnik na wielokąty pokoju (Etap 90, impact_feed); fala z abomb.ccf — Etap 66.

func explosion_anim(pos: Vector3, r: float, v := Vector3.ZERO, uw := false, normal := Vector3.ZERO, surface := -1, wave := false,
		room := -1) -> Dictionary:
	# wiersz: int(rand·3/32767), 3 → 2 [kod 0x100069a8]; FxUwExplosionAnim (0x10007030): jeden wiersz
	# „uwexpl1_%d” (int(rand/32767), 1 → 0), bez fali; światło 1 białe [kod 0x100079c4, 0x100076d4]; ślad też jest —
	# Feed(pos, pokój, −v, 0.5R) w starcie 0x10007851…0x100078c6 (Etap 224, R74; dawniej „bez śladu” — błędnie) [kod]
	var row := 1 if uw else mini(int(OaRand.randf() * 3.0), 2) + 1
	var base := "Graphics/Effects/Explosions/uwexpl%d_%d" if uw else "Graphics/Effects/Explosions/expl%d_%d"
	# ślad: AfImpactMark::Feed(pos, pokój, −v, 0.5R) (0x10006770…0x10006804) [kod] — zawsze z −v, także v = 0
	# (FromDirection(0) daje kąty 0, rzut wzdłuż osi z gry) [kod]; bez trójkątów pokoju (brak danych BSP) —
	# dawny czworokąt na trafionej powierzchni [uproszczenie]
	if _has_room_geo():
		impact_feed(pos, -(v.normalized() if v.length_squared() > 1e-12 else Vector3.ZERO), 0.5 * r, room)
	elif not uw and normal != Vector3.ZERO:
		impact_mark(pos, normal, 0.5 * r, surface)
	elif not uw and v.length_squared() > 1e-12:
		_impact_project(pos, v.normalized(), 0.5 * r)
	var rot := OaRand.randf() * TAU   # +0x7c = rand·2π/32767, wspólny dla obu sprite'ów [kod]
	var sp := pos - 0.3 * (2.0 * r) * v   # położenie sprite'ów: pos − 0.3·2R·v [kod 0x10006a44…]
	var e := {"kind": "expl", "pos": pos, "sp": sp, "r": r, "row": row, "rot": rot, "age": 0.0, "nodes": [],
		"base": base, "uw": uw}
	var s1 := new_sprite(material(base % [row, 1], 1))
	var s2 := new_sprite(material(base % [row, 1], 1))
	e["s1"] = s1
	e["s2"] = s2
	# start: światło 1 — promień 4R, kolor biały; światło 2 — promień R [kod 0x10006900…0x10006983]
	var l1 := _omni(room)
	l1.omni_range = 4.0 * r
	var l2 := _omni(room, false)   # bez mapy (0x100061d5 / 0x1000747f, Etap 237) [kod]
	l2.omni_range = r
	for l in [l1, l2]:
		l.shadow_enabled = false
		l.light_energy = 1.0
		add_child(l)
		l.global_position = pos
	e["l1"] = l1
	e["l2"] = l2
	e["nodes"] = [s1, s2, l1, l2]
	# fala uderzeniowa (flaga +0xd4 z pola +0x3d zdarzenia 0xe3; start 0x1000680a…: instancja „shockwave” w pos,
	# skala 1, ukryta) — wysyła ją m.in. baza (Etap 66) [kod]
	if wave and not uw:
		var w := _shockwave_node()
		if w:
			w.visible = false
			e["wave"] = w
			e["nodes"].append(w)
	effects.append(e)
	_update_expl(e, 0.0)
	return e

# węzeł „shockwave” z abomb.ccf (tekstura af_shockwave) — wspólny dla FxABombExplosion i FxExplosionAnim
func _shockwave_node() -> MeshInstance3D:
	if not ResourceLoader.exists(ABOMB_GLB):
		return null
	var sc: Node = (load(ABOMB_GLB) as PackedScene).instantiate()
	var w: MeshInstance3D = null
	var mi := sc.find_child("shockwave", true, false) as MeshInstance3D
	if mi:
		w = MeshInstance3D.new()
		w.mesh = mi.mesh
		var m := (mi.mesh.surface_get_material(0) as StandardMaterial3D)
		if m:
			m = m.duplicate()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			w.material_override = m
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(w)
	sc.free()
	return w

# Update 0x10006300 (TimeDependant, przesunięcie −0x18) [kod]: f = 1 − wiek/0.8;
# światło 1: natężenie f, promień (1 − f²)·3R, kolor (1, (f² + 1)/2, f²); światło 2: natężenie f,
# promień ((1 − f²)·10 + 1)·R, ten sam kolor; klatka x = wiek/0.8·6: sprite 1 — klatka ⌊x⌋, krycie 1 − ułamek,
# sprite 2 — klatka ⌊x⌋ + 1, krycie ułamek; po 0.8 s sprite'y i światła są usuwane.
const EXPL_ANIM := 0.8

# Fala (update 0x10006300…0x10006443): k = min(wiek, 0.1·czas)/(0.1·czas), czas = 0xa2 (domyślnie 5);
# skala R·(0.2 + 20k), SetColor((0, 0, 0, −k)) — CcObject::SetColor (Cc.dll 0x100160f0, vtable+0x58) zapisuje
# kolor +0x174…+0x180, który render (0x10019a25…) DODAJE do kolorów wierzchołków z obcięciem do [0, 1], więc krycie
# fali = 1 − k (znika, rosnąc); widoczna;
# węzeł usuwany dopiero z efektem (DeleteHierarchy w destruktorze 0x100062e1), sprite'y i światła po 0.8 s [kod].
func _update_expl(e: Dictionary, dt: float) -> bool:
	e["age"] = float(e["age"]) + dt
	var age: float = e["age"]
	if e.has("wave"):
		var life: float = e.get("life", 5.0)
		if age >= life:
			return false
		var k := minf(age, 0.1 * life) / (0.1 * life)
		var w: MeshInstance3D = e["wave"]
		w.global_transform = Transform3D(Basis().scaled(Vector3.ONE * float(e["r"]) * (0.2 + 20.0 * k)), e["pos"])
		var wm := w.material_override as StandardMaterial3D
		if wm:
			wm.albedo_color.a = clampf(1.0 - k, 0.0, 1.0)
		w.visible = k < 1.0
		if age >= EXPL_ANIM:
			for k2 in ["s1", "s2", "l1", "l2"]:
				if e.has(k2) and is_instance_valid(e[k2]):
					(e[k2] as Node).queue_free()
				e.erase(k2)
			return true
	if age >= EXPL_ANIM:
		return false
	if not e.has("s1"):
		return true
	var r: float = e["r"]
	var f := 1.0 - age / EXPL_ANIM
	var f2 := f * f
	var col := Color(1.0, (f2 + 1.0) * 0.5, f2)
	var l1: OmniLight3D = e["l1"]
	l1.light_energy = f
	l1.omni_range = maxf(0.001, (1.0 - f2) * r * 3.0)
	l1.light_color = Color(1, 1, 1) if e.get("uw", false) else col
	var l2: OmniLight3D = e["l2"]
	l2.light_energy = f
	l2.omni_range = ((1.0 - f2) * 10.0 + 1.0) * r
	l2.light_color = col
	var x := age / EXPL_ANIM * 6.0
	var i := int(x)
	var frac := x - i
	var s1: MeshInstance3D = e["s1"]
	var s2: MeshInstance3D = e["s2"]
	s1.visible = false
	s2.visible = false
	if i < 6:
		s1.material_override = material(String(e["base"]) % [e["row"], i + 1], 1)
		sprite_set(s1, e["sp"], 2.0 * r, Color(1, 1, 1, 1.0 - frac), e["rot"])
		s1.visible = true
		if i + 1 < 6:
			s2.material_override = material(String(e["base"]) % [e["row"], i + 2], 1)
			sprite_set(s2, e["sp"], 2.0 * r, Color(1, 1, 1, frac), e["rot"])
			s2.visible = true
	return true

# --------------------------------------------------------------------------------- FxRicochet (AfFX 0x1000b790)
# Typ: Ricochet.ccf — obiekty „ricochet_1” i „splash_1”, mapa af_lightmap_1, próbki Rico1…5, ImpactWater(2) [kod].
# Karabin (Projectiles 0x1000b44c) wysyła: 0xa0 rozmiar 1, 0xa2 życie 0.2, 0xb7 kierunek (+0xe8 pocisku),
# 0xb6 powierzchnia trafionego wielokąta, 0xa6 położenie + pokój [kod]. Wspólne zdarzenia efektów — ProcessEvent
# 0x100016a0: 0x6d +0x80, 0x72 +0x8c, 0xa0 +0xac, 0xa2 +0xa0, 0xa5 start, 0xa6 +0x80/+0x8c, 0xb6 +0xc8,
# 0xb7 +0x90 [kod].
# Start (slot 14, 0x1000bfe0): powierzchnia 15 (woda) → „splash_1” bez światła, inaczej „ricochet_1” i CcLight
# kolor (1, 0.816, 0.502), promień 0.1·rozmiar; obrót +0xe4 = rand·π [kod].
# Update 0x1000bc80: k = 1 − wiek/życie; obrót += 10·dt; macierz: obrót wokół Y, 90° wokół X, potem kierunek
# (FromDirection); skala 2·rozmiar·k; światło: natężenie 0.8·skala, promień 0.15·rozmiar·skala [kod].
# Złożenie obrotów: M = Ry(obrót)·Rx(π/2)·Rx(atan2(y, h))·Ry(atan2(x, z)) (AfFX 0x1000bd71…0x1000bf52, CcAxisRot
# +0xc = 0 → kolejność Z, X, Y; RotateBy*Axis mnożą z prawej; wiersze = osie lokalne, Cc v·M) — lokalna oś Y obiektu
# = −kierunek (wylot od powierzchni, rozprysk w górę) [kod, Etap 257].
# Mieszanie materiałów obiektu z trybu +0x4 materiału CCF (chunk 0x2150): ricochet_1 (mat4) tryb 0 — nieprzezroczysty,
# alfa tekstury bez wpływu; splash_1 (mat5) tryb 3 — SRCALPHA / INVSRCALPHA [kod gtDirect3D 0x10003890 + dane, Etap 257;
# dawny wniosek „ricochet addytywnie” był błędny]. Bez archiwum (brak converted/effects/Ricochet.glb) — tylko światło
# [uproszczenie].

const RICO_GLB := "res://converted/effects/Ricochet.glb"
var _rico_meshes := {}

func _rico_mesh(name: String) -> Array:
	if _rico_meshes.has(name):
		return _rico_meshes[name]
	var out: Array = []
	if ResourceLoader.exists(RICO_GLB):
		var sc: Node = (load(RICO_GLB) as PackedScene).instantiate()
		var mi := sc.find_child(name, true, false) as MeshInstance3D
		if mi:
			var m: StandardMaterial3D = (mi.mesh.surface_get_material(0) as StandardMaterial3D).duplicate()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.no_depth_test = false
			# Przezroczystość z materiału glb (ccf2gltf ≥ 0.7.2: BLEND tylko przy trybie +0x4 ≠ 0) [kod, Etap 182/257].
			out = [mi.mesh, m]
		sc.free()
	_rico_meshes[name] = out
	return out

func ricochet(pos: Vector3, dir: Vector3, surface := 0, size := 1.0, life := 0.2) -> Dictionary:
	var water := surface == 15
	var e := {"kind": "rico", "pos": pos, "dir": dir.normalized() if dir.length_squared() > 1e-12 else Vector3.UP,
		"size": size, "life": life, "age": 0.0, "spin": OaRand.randf() * PI, "nodes": []}
	var mm := _rico_mesh("splash_1" if water else "ricochet_1")
	if not mm.is_empty():
		var mi := MeshInstance3D.new()
		mi.mesh = mm[0]
		mi.material_override = mm[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		e["mesh"] = mi
		e["nodes"].append(mi)
	if not water:
		var l := _omni()
		l.light_color = Color(1.0, 0.816, 0.502)
		l.omni_range = 0.1 * size
		l.light_energy = 0.0
		l.shadow_enabled = false
		add_child(l)
		l.global_position = pos
		e["light"] = l
		e["nodes"].append(l)
	effects.append(e)
	_update_rico(e, 0.0)
	return e

func _update_rico(e: Dictionary, dt: float) -> bool:
	e["age"] = float(e["age"]) + dt
	if float(e["age"]) > float(e["life"]):
		return false
	var k := 1.0 - float(e["age"]) / float(e["life"])
	e["spin"] = float(e["spin"]) + dt * 10.0
	var sc := 2.0 * float(e["size"]) * k
	if e.has("mesh"):
		var up: Vector3 = -e["dir"]
		var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var b := Basis(side, up, side.cross(up)).orthonormalized() * Basis(Vector3.UP, float(e["spin"]))
		(e["mesh"] as MeshInstance3D).global_transform = Transform3D(b.scaled(Vector3.ONE * maxf(sc, 1e-4)), e["pos"])
	if e.has("light"):
		var l: OmniLight3D = e["light"]
		l.light_energy = 0.8 * sc
		l.omni_range = maxf(0.001, 0.15 * float(e["size"]) * sc)
	return true

# --------------------------------------------------------------------------------- NfParticle (AfEngine)
# Gromada cząstek ze sferycznym generatorem (NfParticleSphereBurst) — opis w docs/EFFECTS.md [kod]:
# generator SetData(L, Lf, S, Sf, V, Vf, Af): życie L − rand·(1 − Lf)·L, obrót ±(S − rand·(1 − Sf)·S),
# kierunek z sześcianu (0.5 − rand)×3, prędkość V − rand·(1 − Vf)·V, przyspieszenie a·(1 − rand·(1 − Af));
# ruch bez zderzeń: p += v·dt + ½·a·dt², v += a·dt; sprite: rozmiar (·wiek względny, gdy rośnie),
# krycie 1 − wiek_wzgl² [kod, Etap 258: NfParticle::Refresh 0x1004c41f…0x1004c42f zapisuje sprite +0x78 = 1 − w²
# co klatkę; A z InitSprites (0x1004c89f) to tylko krycie przed pierwszym odświeżeniem — dawne mnożenie przez A
# (wniosek) usunięte], obrót += S·dt.

func cluster_new(pos: Vector3, count: int, data: Array, accel := Vector3.ZERO, argb := 0xffffffff,
		size := 1.0, grow := false, tex := "", alpha_mode := 1, extras_ok := true) -> Dictionary:
	var c := {"pos": pos, "data": data, "accel": accel, "size": size, "grow": grow, "parts": [],
		"col": Color(float((argb >> 16) & 0xff) / 255.0, float((argb >> 8) & 0xff) / 255.0,
			float(argb & 0xff) / 255.0, float((argb >> 24) & 0xff) / 255.0), "mat": null}
	if tex != "" and size >= 0.05:
		c["mat"] = material(tex, alpha_mode)
	for i in count:
		c["parts"].append({"age": 0.0, "w": 0.0, "life": 1.0, "p": pos, "v": Vector3.ZERO, "a": Vector3.ZERO,
			"spin": 0.0, "rot": 0.0, "live": false, "dead": false, "node": null})
	# +0x4 pętla (martwa cząstka startuje ponownie), +0x5 zachowaj martwe (ukryj zamiast usuwać),
	# +0x28 liczba, +0x2c aktywne (SetActiveParticles 0x1004c620: int(liczba·x)), +0x30 wyzwolona [kod]
	c["loop"] = false
	c["keep"] = false
	c["active"] = count
	c["triggered"] = false
	c["xparts"] = []
	if extras_ok and c["mat"] != null and OaDisplay.effects_density > 1:
		for i in count * (OaDisplay.effects_density - 1):
			c["xparts"].append({"age": 0.0, "w": 0.0, "life": 1.0, "p": pos, "v": Vector3.ZERO, "a": Vector3.ZERO,
				"spin": 0.0, "rot": 0.0, "live": false, "dead": false, "node": null})
	c["xactive"] = (c["xparts"] as Array).size()
	return c

func cluster_set_active(c: Dictionary, x: float) -> void:
	c["active"] = int(float(c["parts"].size()) * x)
	c["xactive"] = int(float((c["xparts"] as Array).size()) * x)

# Trigger(rozrzut) 0x1004c7b0: wiek cząstki i = −i/N·rozrzut [kod]
func cluster_trigger(c: Dictionary, spread := 0.0) -> void:
	if c["triggered"]:
		return
	var n: int = c["parts"].size()
	for i in n:
		var pt: Dictionary = c["parts"][i]
		pt["age"] = -float(i) / float(n) * spread if spread != 0.0 else 0.0
		pt["dead"] = false
		pt["live"] = false
	var xn: int = (c["xparts"] as Array).size()
	for i in xn:
		var pt: Dictionary = c["xparts"][i]
		pt["age"] = -float(i) / float(xn) * spread if spread != 0.0 else 0.0
		pt["dead"] = false
		pt["live"] = false
	c["triggered"] = true

static func _frac_rand(x: float, f: float) -> float:
	return x - OaRand.randf() * (1.0 - f) * x

# losowanie dla cząstek gromad: rozgrywka (OaRand) albo cząstki dodatkowe (_xrng) [Etap 283]
func _crf(x: bool) -> float:
	return _xrng.randf() if x else OaRand.randf()
func _cfr(x: bool, v: float, f: float) -> float:
	return v - _crf(x) * (1.0 - f) * v

func _cluster_generate(c: Dictionary, pt: Dictionary, x := false) -> void:
	var d: Array = c["data"]   # [L, Lf, S, Sf, V, Vf, Af]
	var v := Vector3.ZERO
	if float(d[4]) != 0.0:
		v = Vector3(0.5 - _crf(x), 0.5 - _crf(x), 0.5 - _crf(x))
		var m := float(d[4]) if float(d[5]) == 1.0 else _cfr(x, float(d[4]), float(d[5]))
		v = v.normalized() * m if v.length_squared() > 1e-12 else Vector3.ZERO
	pt["v"] = v
	pt["p"] = c["pos"]
	var s := 0.0
	if float(d[2]) != 0.0:
		s = (float(d[2]) if float(d[3]) == 1.0 else _cfr(x, float(d[2]), float(d[3]))) * (1.0 if ((_xrng.randi() if x else OaRand.rand()) & 1) else -1.0)
	pt["spin"] = s
	pt["life"] = maxf(1e-4, float(d[0]) if float(d[1]) == 1.0 else _cfr(x, float(d[0]), float(d[1])))
	var a: Vector3 = c["accel"]
	if float(d[6]) != 1.0 and a.length_squared() != 0.0:
		a = a * (1.0 - _crf(x) * (1.0 - float(d[6])))
	pt["a"] = a
	pt["w"] = 0.0
	pt["live"] = true
	if c["mat"] != null:
		var mi := new_sprite(c["mat"])
		pt["node"] = mi
		pt["rot"] = _crf(x) * TAU if s != 0.0 else 0.0

# Refresh gromady 0x1004c670 + cząstki 0x1004bca0 [kod]; zwraca true, gdy gromada jest wyzwolona
func cluster_refresh(c: Dictionary, dt: float) -> bool:
	if not c["triggered"]:
		return false
	var any := false
	var idx := 0
	var xs: Array = c.get("xparts", [])
	var lst: Array = (c["parts"] as Array) + xs
	var n0: int = (c["parts"] as Array).size()
	for pt in lst:
		idx += 1
		var x := idx > n0   # cząstka dodatkowa (Etap 283)
		var act: int = (int(c["xactive"]) + n0) if x else int(c["active"])
		if pt["dead"]:
			continue
		if float(pt["age"]) < 0.0:
			pt["age"] = float(pt["age"]) + dt
			any = any or not x
			if float(pt["age"]) < 0.0:
				continue
			pt["age"] = 0.0
		if float(pt["age"]) == 0.0 and not pt["live"]:
			if idx > act:
				if not x:
					any = any or c["loop"]
				continue
			_cluster_generate(c, pt, x)
		if not pt["live"]:
			continue
		pt["age"] = float(pt["age"]) + dt
		pt["w"] = float(pt["w"]) + dt / float(pt["life"])
		if float(pt["age"]) > float(pt["life"]):
			# martwa: bez +0x5 — usunięcie; z +0x5 — ukrycie, a z pętlą +0x4 — wiek 0 (ponowny start) [kod]
			if pt["node"] != null:
				pt["node"].queue_free()
				pt["node"] = null
			pt["live"] = false
			if c["keep"] and c["loop"]:
				pt["age"] = 0.0
				any = any or not x
			else:
				pt["dead"] = true
			continue
		any = any or not x
		var a: Vector3 = pt["a"]
		var v: Vector3 = pt["v"]
		pt["p"] = (pt["p"] as Vector3) + v * dt + a * (0.5 * dt * dt)
		pt["v"] = v + a * dt
		pt["rot"] = float(pt["rot"]) + float(pt["spin"]) * dt
		if pt["node"] != null:
			var w: float = pt["w"]
			var col: Color = c["col"]
			sprite_set(pt["node"], pt["p"], float(c["size"]) * (w if c["grow"] else 1.0),
				Color(col.r, col.g, col.b, 1.0 - w * w), pt["rot"])
			pt["node"].visible = true
	# cząstki dodatkowe nie przedłużają życia gromady (koniec efektu jak w grze) [Etap 283]
	if not any:
		c["triggered"] = false
		for pt in xs:
			if pt["node"] != null:
				pt["node"].queue_free()
				pt["node"] = null
	return any

func cluster_free(c: Dictionary) -> void:
	for pt in (c["parts"] as Array) + (c.get("xparts", []) as Array):
		if pt["node"] != null:
			pt["node"].queue_free()
			pt["node"] = null

# CcLight efektu: z mapą światła af_lightmap_1 (SetLightMap(…, 1) we wszystkich 10 wywołaniach AfFX) [kod] —
# OaLightMapLight (warstwa na wielokątach pokoju, Etap 91); bez trójkątów pokoju (brak danych BSP) — OmniLight3D
# [uproszczenie]. Pokój: podany (np. z pocisku) albo room_of przy pierwszym malowaniu.
# Etap 237 (OQ 62) [kod, AfFX: wywołania CcLight::CcLight / SetLightMap]: mapę af_lightmap_1 dostaje tylko pierwsze
# światło efektu — FxExplosion +0x134 (0x100028fd), FxExplosionAnim +0xec (0x10006196), FxUwExplosionAnim +0xe8
# (0x10007440), FxFire +0x29c (0x10008e55), FxMultiExplosion +0xec (0x10009830), FxPersistentLight (0x1000af10),
# FxRicochet (0x1000c415), FxABombExplosion (0x10005466); drugie światła (0x1000293c, 0x100061d5, 0x1000747f,
# 0x10008e70, 0x1000986f) są zwykłymi CcLight bez mapy — trafiają na listę +0x128 obiektów (oświetlenie wierzchołków
# obiektów niestatycznych, AddAffectingLights 0x10021232), bez warstwy na wielokątach. Pomiar w Wine (ogień w kominku
# AxisMission5, `work/pomiary/etap237/`): ściany paleniska prawie nieoświetlone, polana jasne.
# Etap 277 [kod]: CcObject::AddAffectingLights (Cc 0x10021150) — światło trafia do obiektu, gdy (+0x154 = 0 albo obiekt
# niestatyczny) i włączone (+0x155) i natężenie +0x148 > 0 i (zasięg +0x150 = FLT_MAX albo |środek obiektu − światło|
# < promień obiektu +0x148 + zasięg); bez mapy (+0x138 = 0) → lista +0x128 (oświetlenie wierzchołków), z mapą → +0x12c.
# CcLight::ResetMembers (0x10006250): wewn. +0x14c = 0, zasięg FLT_MAX, +0x154 = 0, +0x155 = 1. Port: światła bez mapy
# (OmniLight3D bez wpływu na Godota, light_cull_mask = 0) zapisane w `vertex_lights`; mission_game dokłada je co klatkę
# do świateł pokoju aktorów (vertex_lights_for).
var vertex_lights: Array = []

func _omni(room := -1, lightmap := true) -> OmniLight3D:
	if not lightmap:
		var p := OmniLight3D.new()
		p.light_cull_mask = 0
		p.set_meta("oa_room", room)
		vertex_lights.append(p)
		return p
	if _has_room_geo():
		var l := OaLightMapLight.new()
		l.room = room
		l.room_of = Callable(game, "point_room") if game.has_method("point_room") else \
			func(q: Vector3) -> int: return OaAircraft.world_room_index(game.room_of(q))
		l.tex = _texture("af_lightmap_1")
		return l
	return OmniLight3D.new()

# Światła efektów bez mapy dla obiektu o środku c i promieniu rad w pokoju ri (indeks świata) — wpisy jak room_lights
func vertex_lights_for(c: Vector3, rad: float, ri: int) -> Array:
	var out: Array = []
	for l in vertex_lights:
		if not is_instance_valid(l):
			continue
		var o := l as OmniLight3D
		if not o.visible or not o.is_inside_tree() or o.light_energy <= 0.0:
			continue
		var lr: int = int(o.get_meta("oa_room", -1))
		if lr < 0:
			lr = int(game.point_room(o.global_position)) if game.has_method("point_room") else -1
			o.set_meta("oa_room", lr)
		if lr != ri:
			continue
		var lp := o.global_position
		if (c - lp).length_squared() >= (rad + o.omni_range) * (rad + o.omni_range):
			continue
		out.append({"pos": lp, "col": Vector3(o.light_color.r, o.light_color.g, o.light_color.b), "inner": 0.0,
			"range": o.omni_range, "inten": o.light_energy})
	return out

func _light(col: Color, rng: float, pos: Vector3, energy := 0.0, room := -1, lightmap := true) -> OmniLight3D:
	var l := _omni(room, lightmap)
	l.light_color = col
	l.omni_range = maxf(rng, 0.001)
	l.light_energy = energy
	l.shadow_enabled = false
	add_child(l)
	l.global_position = pos
	return l

# --------------------------------------------------------------------------------- FxMultiExplosion (AfFX 0x10009350)
# Etap 258: blok AfVehicle 0x1001c853… (0xa2 = 3, 0xb5 = 4L, 0xa0 = 0.4L, L = |GetSpeed()|) wysyła FxWaterSplash przy
# zmianie IsInWater, nie ten efekt (dawny wniosek „półwymiary OBB” błędny). Etap 259 (R103): typ śmierci +0x3e0 =
# FxMultiExplosion ustawia tylko sterowiec AuGrafZeppelin (0x1000ad5d), który ginie własną sekwencją bez zdarzenia 0xe3
# do tego typu (mission_game._dying_tick); zwykłe pojazdy mają FxExplosionAnim R = 2 [kod]. Efekt zostaje dla CreateFX.
# Zdarzenia (0x1000a290): 0xa0 R (+0x84), 0xa2 czas (+0x78, +0x7c), 0xa6 położenie + start, 0xa7 D (+0x88,
# domyślnie 50) [kod]. Szablony: dym af_smoke (tryb 3), af_explosion (tryb 1) [kod 0x100095a2…].
# Start (0x1000a376…): światło 1 (1, 0.753, 0) promień R, światło 2 białe 2R; 3 sprite'y dymu (0.122, rozmiar 0);
# 4 sprite'y wybuchu w pos + (rand − 0.5)·R/2 (x, z) i 12 w pos + (rand − 0.5)·0.3R; gromada 5 cząstek
# SetData(czas, 0.25, 0, 0.5, 0.5, 0.2, 0.2) [kod]. Na serwerze obrażenia k = (R² − d²)·D/R² > 1 i impuls [kod].
# Update 0x10009b60: przez 0.2 s błysk (e = wiek/0.2, g = (1 − e)², h = 1 − g): światło 1 natężenie 1 − e,
# promień 10·h·R; światło 2 natężenie g, promień (25h + 1)·R, kolor (1, (g + 1)/2, g); sprite'y wybuchu:
# krycie g, obrót 2·(±1)·e² + i, 4 — rozmiar i·R/3, wysokość + i/3·R·h·0.25; 12 — rozmiar 0.4R, wysokość
# + i/12·R·h·0.35. Potem do 5 × FxExplosion w położeniach kolejnych cząstek (R' = 0.75R, czas 2, D = 10),
# gdy 5 − (0.7 + rand/65535)·n > 5·T/(czas − 0.2). Dym zawsze: q = (T/czas)², u = 1 − q, krycie 0.5q,
# rozmiar s = (2u + 0.5h)·R (pierwszy 1.5s), drugi i trzeci w pos ± d̂·u·R/2 (d̂ — kierunek do kamery),
# obrót u / −u [kod].

const SMOKE_COL := Color(0.122, 0.122, 0.122)
const EXPL_COL := Color(0.498, 0.498, 0.498)

func multi_explosion(pos: Vector3, r: float, life := 3.0, dmg := 50.0) -> Dictionary:
	var e := {"kind": "multi", "pos": pos, "r": r, "life": life, "t": life, "dmg": dmg, "n": 0, "nodes": []}
	e["l1"] = _light(Color(1.0, 0.753, 0.0), r, pos, 1.0)
	e["l2"] = _light(Color(1, 1, 1), 2.0 * r, pos, 0.0, -1, false)   # bez mapy (0x1000986f, Etap 237) [kod]
	e["nodes"] += [e["l1"], e["l2"]]
	var ms := material("af_smoke", 3)
	var mx := material("af_explosion", 1)
	e["smoke"] = []
	for i in 3:
		var sp := new_sprite(ms)
		e["smoke"].append(sp)
		e["nodes"].append(sp)
	e["x4"] = []
	for i in 4:
		var sp := new_sprite(mx)
		sp.set_meta("off", Vector3((OaRand.randf() - 0.5) * r * 0.5, 0.0, (OaRand.randf() - 0.5) * r * 0.5))
		e["x4"].append(sp)
		e["nodes"].append(sp)
	e["x12"] = []
	for i in 12:
		var sp := new_sprite(mx)
		sp.set_meta("off", Vector3((OaRand.randf() - 0.5) * r * 0.3, 0.0, (OaRand.randf() - 0.5) * r * 0.3))
		e["x12"].append(sp)
		e["nodes"].append(sp)
	e["cl"] = cluster_new(pos, 5, [life, 0.25, 0.0, 0.5, 0.5, 0.2, 0.2], Vector3.ZERO, 0x60c0c0c0, 0.01)
	cluster_trigger(e["cl"], 0.0)
	effects.append(e)
	if game != null and game.get("weapons") != null:
		game.weapons.blast(pos, r, dmg, 0, 1.0)
	_update_multi(e, 0.0)
	return e

const MULTI_FLASH := 0.2

func _update_multi(e: Dictionary, dt: float) -> bool:
	e["t"] = float(e["t"]) - dt
	var t: float = e["t"]
	if t <= 0.0:
		cluster_free(e["cl"])
		return false
	var r: float = e["r"]
	var life: float = e["life"]
	var pos: Vector3 = e["pos"]
	var h := 1.0
	if life - MULTI_FLASH < t:
		var el := (life - t) / MULTI_FLASH
		var g := (1.0 - el) * (1.0 - el)
		h = 1.0 - g
		var l1: OmniLight3D = e["l1"]
		l1.light_energy = 1.0 - el
		l1.omni_range = maxf(0.001, h * r * 10.0)
		var l2: OmniLight3D = e["l2"]
		l2.light_energy = g
		l2.omni_range = (h * 25.0 + 1.0) * r
		l2.light_color = Color(1.0, (g + 1.0) * 0.5, g)
		for i in 4:
			var sp: MeshInstance3D = e["x4"][i]
			var sg := 1.0 if i % 2 == 1 else -1.0
			var off: Vector3 = sp.get_meta("off")
			sprite_set(sp, Vector3(pos.x + off.x, pos.y + float(i) / 3.0 * r * h * 0.25, pos.z + off.z),
				float(i) * r / 3.0, Color(EXPL_COL.r, EXPL_COL.g, EXPL_COL.b, g), 2.0 * sg * el * el + i)
			sp.visible = true
		for i in 12:
			var sp: MeshInstance3D = e["x12"][i]
			var sg := 1.0 if i % 2 == 1 else -1.0
			var off: Vector3 = sp.get_meta("off")
			sprite_set(sp, Vector3(pos.x + off.x, pos.y + float(i) / 12.0 * r * h * 0.35, pos.z + off.z),
				0.4 * r, Color(EXPL_COL.r, EXPL_COL.g, EXPL_COL.b, g), 2.0 * sg * el * el + i)
			sp.visible = true
	else:
		if e.has("l1"):
			for k in ["l1", "l2"]:
				(e[k] as Node).queue_free()
				e.erase(k)
			for sp in e["x4"] + e["x12"]:
				sp.queue_free()
			e["x4"] = []
			e["x12"] = []
		cluster_refresh(e["cl"], dt)
		var n: int = e["n"]
		if n < 5 and 5.0 - (0.7 + OaRand.randf() * 0.5) * n > t / (life - MULTI_FLASH) * 5.0:
			var pts: Array = e["cl"]["parts"]
			var pp: Vector3 = pts[mini(n, pts.size() - 1)]["p"]
			explosion_fx(pp, 0.75 * r, 2.0, 10.0)
			e["n"] = n + 1
	var q := (t / life) * (t / life)
	var u := 1.0 - q
	var s := (2.0 * u + 0.5 * h) * r
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	var d := Vector3.UP
	if cam:
		var dd := cam.global_position - pos
		if dd.length_squared() > 1e-12:
			d = dd.normalized()
	var sm: Array = e["smoke"]
	var sc := Color(SMOKE_COL.r, SMOKE_COL.g, SMOKE_COL.b, 0.5 * q)
	sprite_set(sm[0], pos, 1.5 * s, sc, u)
	sprite_set(sm[1], pos + d * (u * r * 0.5), s, sc, -u)
	sprite_set(sm[2], pos - d * (u * r * 0.5), s, sc, -u)
	for sp in sm:
		sp.visible = true
	return true

# --------------------------------------------------------------------------------- FxExplosion (AfFX 0x10002420)
# Instancja 0x10002790: czas 5, faza świateł +0xd8 = 1, R 8; światła (1, 1, 0.667) i białe [kod].
# Start 0x10003150: liczby sprite'ów/cząstek = int(gęstość·detal·6 / 4 / 17), gęstość +0xbc z 0xa8 —
# FxMultiExplosion jej nie wysyła, więc zostają światła, dźwięk, ślad i obrażenia [kod]. Światło 1: promień 4R,
# kolor (1, 0.941, 0.502); światło 2: promień R. Dźwięk Xplo1: promienie 2R…32R, wysokość 1.1 − 0.15R.
# Serwer: obrażenia k = (R² − d²)·D/R² > 0 i impuls [kod].
# Update 0x10002ac0: przez fazę (e = wiek/1, m = 1 − (1 − e)²): światło 1 natężenie 1 − e, promień 3·m·R,
# kolor (1, 0.9 − min(R, 1)·m·0.15, 0.9 − min(R, 1)·m·0.8); światło 2 natężenie 1 − e, promień (10m + 1)·R,
# kolor (1, ((1 − e)² + 1)/2, (1 − e)²); potem światła usuwane [kod].
# Etap 224 (R73): start 0x10003150…0x100031d0 woła AfImpactMark::Feed(pos +0x80, pokój +0x8c, −v (+0x90), 0.5·R)
# na własnym śladzie typu (+0x68; ten sam konstruktor AfImpactMark co FxExplosionAnim — af_scorchmark) [kod];
# v z 0xb7 (tryb wybuchu światła: (0, −1, 0)), bez niego 0.

func explosion_fx(pos: Vector3, r: float, life := 2.0, dmg := 10.0, v := Vector3.ZERO, room := -1) -> Dictionary:
	if _has_room_geo():
		impact_feed(pos, -(v.normalized() if v.length_squared() > 1e-12 else Vector3.ZERO), 0.5 * r, room)
	var e := {"kind": "explfx", "pos": pos, "r": r, "life": life, "age": 0.0, "nodes": []}
	e["l1"] = _light(Color(1.0, 0.941, 0.502), 4.0 * r, pos, 1.0)
	e["l2"] = _light(Color(1, 1, 1), r, pos, 1.0, -1, false)   # bez mapy (0x1000293c, Etap 237) [kod]
	e["nodes"] = [e["l1"], e["l2"]]
	effects.append(e)
	if game != null:
		if game.get("snd") != null and game.snd:
			game.snd.play3d("Sound\\Ingame\\Effects\\Xplo1", pos, 2.0 * r, 32.0 * r, 1.0, 1.1 - 0.15 * r)
		if game.get("weapons") != null:
			game.weapons.blast(pos, r, dmg, 0, 0.0)
	return e

func _update_explfx(e: Dictionary, dt: float) -> bool:
	e["age"] = float(e["age"]) + dt
	var age: float = e["age"]
	if age >= float(e["life"]):
		return false
	if e.has("l1"):
		if age >= 1.0:
			for k in ["l1", "l2"]:
				(e[k] as Node).queue_free()
				e.erase(k)
		else:
			var r: float = e["r"]
			var m := 1.0 - (1.0 - age) * (1.0 - age)
			var mr := minf(r, 1.0)
			var l1: OmniLight3D = e["l1"]
			l1.light_energy = 1.0 - age
			l1.omni_range = maxf(0.001, 3.0 * m * r)
			l1.light_color = Color(1.0, 0.9 - mr * m * 0.15, 0.9 - mr * m * 0.8)
			var l2: OmniLight3D = e["l2"]
			l2.light_energy = 1.0 - age
			l2.omni_range = (10.0 * m + 1.0) * r
			var g := (1.0 - age) * (1.0 - age)
			l2.light_color = Color(1.0, (g + 1.0) * 0.5, g)
	return true

# --------------------------------------------------------------------------------- ogony (AfFX: FxSmokeTail 0x1000ca30,
# FxFireTail 0x10009170, FxDDSmokeTail 0x1000cbc0, FxDDFireTail 0x10009300, FxBubbleTail 0x1000dfe0)
# Typy: dym af_smoke_white (tryb 3), ogień af_fire (tryb 1), bąble af_bubble (tryb 3); światła +0x58/+0x59 = 0 —
# ogony nie świecą [kod]. Instancja 0x1000ccd0: gromada + SphereBurst, przyspieszenie (0, 2, 0) (bąble: (0, 0.005, 0)),
# kolor 0x60c0c0c0, rozmiar 1, życie 1.5, prędkość 0.8 [kod]. Zdarzenia (0x1000d130): 0x6d pos, 0x6e prędkość,
# 0x88 właściciel, 0xa0 rozmiar, 0xa2 życie, 0xb5 gęstość, 0xb8 kolor ARGB, 0xa5 start; DD (0x1000da20): 0xad próg
# zdrowia, 0xa7 (+0x14c, nieużywane w wyglądzie), 0xae zdrowie względne [kod].
# Start: n = int(gęstość·10); SphereBurst SetData(życie, 0.05·życie, 1, 1, V, Vf, 1) — zwykły ogon/bąble:
# V = prędkość, Vf = 0.1·prędkość; DD: V = rozmiar, Vf = 0.5 [kod]. InitSprites(kolor, 0.5·rozmiar, rośnie: zwykły
# i bąble — tak, DD — nie); pętla +0x4, zachowanie +0x5; zwykły ogon od razu Trigger(życie) [kod].
# Update 0x1000ce50: położenie aktora właściciela (vtable+0x5c); emisja w krokach 10 ms wzdłuż drogi od poprzedniego
# położenia; bez właściciela — koniec pętli, a po wygaśnięciu usunięcie [kod].
# DD (0x1000d874): h = zdrowie/maks.; h ≤ próg i nie w wodzie: pętla, Trigger(życie), aktywne 1 − h/próg;
# w wodzie: bez pętli, aktywne 0; h > próg: bez pętli [kod]. Bąble (0x1000e1f0): pętla = w wodzie, Trigger przy zmianie.
# Samolot (AirCraft 0x10002324…0x100027a7) tworzy przy starcie trzy ogony [kod]:
#   FxBubbleTail: 0xb8 0x7fffffff, 0xa2 1.5, 0x6e 0.01, 0xb5 0.6, 0xa0 0.4;
#   FxDDSmokeTail: 0xb8 0x5f111111, 0xa2 0.7, 0xad 0.8, 0xa7 0, 0xb5 1, 0xa0 0.8;
#   FxDDFireTail: 0xb8 0x7fe07f7f, 0xa2 0.2, 0xad 0.3, 0xa7 2, 0xb5 1, 0xa0 0.5.

const TAIL_TYPES := {
	"smoke": ["af_smoke_white", 3], "fire": ["af_fire", 1], "bubble": ["af_bubble", 3],
}

func tail(owner: Node3D, kind: String, dd: bool, argb: int, life: float, size: float, density: float,
		speed := 0.8, threshold := 0.0, uid := 0) -> Dictionary:
	var tt: Array = TAIL_TYPES[kind]
	var n := int(density * 10.0)
	var data: Array
	if dd:
		data = [life, 0.05 * life, 1.0, 1.0, size, 0.5, 1.0]
	else:
		data = [life, 0.05 * life, 1.0, 1.0, speed, 0.1 * speed, 1.0]
	var acc := Vector3(0.0, 0.005, 0.0) if kind == "bubble" else Vector3(0.0, 2.0, 0.0)
	var c := cluster_new(owner.global_position, n, data, acc, argb, 0.5 * size, not dd, tt[0], tt[1])
	c["keep"] = true
	var e := {"kind": "tail", "owner": owner, "uid": uid, "type": kind, "dd": dd, "life": life,
		"thr": threshold, "cl": c, "prev": Vector3.ZERO, "has_prev": false, "nodes": []}
	if kind == "bubble":
		c["loop"] = false
	elif not dd:
		c["loop"] = true
		cluster_trigger(c, life)
	effects.append(e)
	return e

func _update_tail(e: Dictionary, dt: float) -> bool:
	var c: Dictionary = e["cl"]
	var own = e["owner"]
	var ok: bool = is_instance_valid(own) and (own as Node3D).is_visible_in_tree()
	var ac: Dictionary = {}
	if ok and game != null and game.actors.has(e["uid"]):
		ac = game.actors[e["uid"]]
	var cur: Vector3 = e["prev"]
	if ok:
		cur = (own as Node3D).global_position
	elif not c["triggered"]:
		cluster_free(c)
		return false
	else:
		c["loop"] = false
	# emisja w krokach 10 ms wzdłuż drogi (0x1000cf4f…0x1000d01d) [kod]
	var start: Vector3 = e["prev"] if e["has_prev"] else cur
	var steps := maxi(1, int(round(dt / 0.01)))
	for k in steps:
		c["pos"] = start.lerp(cur, float(k + 1) / float(steps))
		cluster_refresh(c, dt / float(steps))
	e["prev"] = cur
	e["has_prev"] = true
	if not ok:
		return true
	var water := _in_water(own)
	if e["type"] == "bubble":
		if c["loop"] != water:
			cluster_trigger(c, float(e["life"]))
			c["loop"] = water
	elif e["dd"] and not ac.is_empty():
		var mh: float = maxf(float(ac.get("max_health", 100.0)), 1e-6)
		var h: float = float(ac.get("health", mh)) / mh
		var thr: float = e["thr"]
		if h <= thr:
			var f := h / thr if (h >= 0.0 and thr > 0.0) else 0.0
			if not water:
				c["loop"] = true
				cluster_trigger(c, float(e["life"]))
				cluster_set_active(c, 1.0 - f)
			else:
				c["loop"] = false
				cluster_trigger(c, float(e["life"]))
				cluster_set_active(c, 0.0)
		else:
			c["loop"] = false
	return true

# trzy ogony samolotu (AirCraft 0x10002324…) [kod]
func aircraft_tails(node: Node3D, uid: int) -> void:
	tail(node, "bubble", false, 0x7fffffff, 1.5, 0.4, 0.6, 0.01, 0.0, uid)
	tail(node, "smoke", true, 0x5f111111, 0.7, 0.8, 1.0, 0.8, 0.8, uid)
	tail(node, "fire", true, 0x7fe07f7f, 0.2, 0.5, 1.0, 0.8, 0.3, uid)

# Etap 210 — gra sieciowa: ogony tworzy tylko serwer (AirCraft 0x10002300, IsServer) i rozsyła; kukły i samolot klienta
# nie mają ogonów lokalnych, klient tworzy je z sieci (0x89 Fx…Tail + 0x88 / 0xa0–0xb8, start 0xa5) [kod + pomiar]
func remove_tails(uid: int) -> void:
	for i in range(effects.size() - 1, -1, -1):
		var e: Dictionary = effects[i]
		if e["kind"] == "tail" and int(e["uid"]) == uid:
			cluster_free(e["cl"])
			_free(e)
			effects.remove_at(i)

func net_tail(owner: Node3D, uid: int, tname: String, p: Dictionary) -> void:
	var kind := "bubble" if tname == "FxBubbleTail" else ("fire" if tname.ends_with("FireTail") else "smoke")
	var dd := tname.begins_with("FxDD")
	tail(owner, kind, dd, int(p.get(0xb8, 0x60c0c0c0)), float(p.get(0xa2, 1.5)), float(p.get(0xa0, 1.0)),
		float(p.get(0xb5, 1.0)), float(p.get(0x6e, 0.8)), float(p.get(0xad, 0.0)), uid)

# AfVehicle::IsInWater (0x10020fd0) zwraca flagę +0x465, aktualizowaną w kroku pojazdu (0x1001bcac…0x1001bdd6)
# — dla pojazdów niebędących jednostką pływającą (vtable+0xf0) [kod]:
#  - w wodzie i y (+0x27c) > zapamiętanej linii wody (+0x468) → wyjście z wody;
#  - odcinek PhLine od poprzedniego położenia do bieżącego (+0x278), obie strony wielokątów; trafiony wielokąt
#    z materiałem o powierzchni 15 (woda): flaga = trafienie od przodu (wejście z góry), linia wody = bieżące y.
# Port: odcinek od położenia z poprzedniego wywołania (meta węzła) przez trace_line_flags; strona — znak
# składowej y ruchu względem normalnej (wielokąt wody poziomy) — dla poziomej wody to reguła PhLine „ruch·n > 0”
# z normalną danych w dół (Etap 99, mission_game._check_crashes) [kod].
func _in_water(own: Node3D) -> bool:
	# Etap 95: samolot ma flagę +0x465 z kroku pojazdu (mission_game._check_crashes, OaAircraft.in_water)
	if own is OaAircraft and OaAircraft.world_room_count() > 0:
		return (own as OaAircraft).in_water
	if game == null or OaAircraft.world_room_count() == 0 or not game.has_method("room_of"):
		return false
	var p := own.global_position
	var iw: bool = own.get_meta("oa_iw", false)
	if iw and p.y > float(own.get_meta("oa_iw_y", p.y)):
		iw = false
	if own.has_meta("oa_iw_prev"):
		var q: Vector3 = own.get_meta("oa_iw_prev")
		if q.distance_squared_to(p) > 1e-10:
			var room := OaAircraft.world_room_index(game.room_of(p))
			if room >= 0:
				var th: Dictionary = OaAircraft.trace_line_flags(q, p, room, own, true, false, true, true)
				if bool(th.get("hit", false)) and int(th.get("surface", -1)) == 15:
					var n: Vector3 = th.get("normal", Vector3.UP)
					if absf(n.y) < 1e-6:
						n = Vector3.UP
					iw = (p - q).dot(n.normalized() if n.y > 0.0 else -n.normalized()) < 0.0
					own.set_meta("oa_iw_y", p.y)
	own.set_meta("oa_iw_prev", p)
	own.set_meta("oa_iw", iw)
	return iw

# --------------------------------------------------------------------------------- FxWaterSplash (AfFX 0x1000e3b0)
# Pociski (Projectiles 0x100076a2, 0x10008a72, 0x10009e00, 0x1000c80c, 0x1000d8b2, 0x1001082c — wszystkie tak samo):
# 0xa2 = 3, 0xb5 = Q = |v|, 0xa0 = R = 0.1·|v|, 0xa6 położenie trafienia + pokój [kod].
# Instancja 0x1000e5d0: czas 2, Q 12, R 1; dwie gromady i 3 rzutniki (CcProjector); obiekt splash_1 (+0x194)
# nie jest tworzony [kod]. Start 0x1000ea00 [kod]:
#   gromada 1 (af_smoke_white, tryb 3): n = max(1, int(0.3Q)), przyspieszenie (0, −0.491, 0),
#     SetData(czas, 0.05·czas, 1, 0.2, 0.4R, 0.04R, 1), InitSprites(0xafdfffef, 0.8R, bez wzrostu), Trigger(0);
#   gromada 2 (af_bubble, tryb 3): n = max(1, int(0.7Q)), to samo przyspieszenie,
#     SetData(czas, 0.05·czas, 1, 0.2, 0.5R, 0.05R, 1), InitSprites(0xffffffff, 0.05R, bez wzrostu), Trigger(0);
#   rzutnik water_ripple w pos + (0, 0.1, 0) skierowany w dół, kolor biały.
# Update 0x1000e7e0: k = wiek/czas; obie gromady; rzutnik 0: wymiary 2kR, +0xc4 = 0.8, +0xc8 = 1 − k [kod].
# CcProjector (Cc.dll, Etap 68): +0xbc / +0xc0 szerokość i wysokość, +0xc4 głębokość rzutu (1/x i 0.5·x wzdłuż osi
# — 0x100040e7, 0x1000434b), +0xc8 przepisywane do warstwy tekstury (+0x44, 0x10004942) — natężenie: alfa wierzchołka warstwy
# = (1 − w)·natężenie (RenderLayerPolys, Etap 93) [kod]. Start 0x1000ec79…0x1000eef6: AddToRoom(pokój zdarzenia), kierunek (0, −1, 0), SetRoom, SetColor(1, 1, 1),
# SetPartial, AddMaterial(15, water_ripple) — bez SetTexture, więc tekstura trafia tylko na wielokąty wody;
# Update 0x1000e859…0x1000e90a: co klatkę usunięcie warstwy i PaintProjection na nowo [kod].
# Port (Etap 90): OaProjector.paint na trójkątach pokoju raz dla największego rozmiaru (2R, k = 1), a co klatkę
# skala UV 1/k w shaderze — trójkąty, które oryginał odrzuca przy mniejszym rozmiarze (trzy wierzchołki po jednej
# stronie u / v ∉ [0, 1]), leżą wtedy całe poza u, v ∈ [0, 1] i shader odrzuca je w całości [kod: test 0x1000458a…];
# część trójkąta poza [0, 1] — odrzucana jak w grze: warstwy przycinane do u, v ∈ [0, 1] (Cc 0x1001ee00, R92, Etap 249) [kod].
# Bez trójkątów pokoju — dawny poziomy czworokąt [uproszczenie].

const RIPPLE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D tex : source_color, filter_linear_mipmap;
instance uniform vec4 tint = vec4(1.0);
void fragment() {
	vec4 t = texture(tex, UV);
	ALBEDO = t.rgb * tint.rgb;
	ALPHA = t.a * tint.a;
}
"""
var _ripple_mat: ShaderMaterial = null

func water_splash(pos: Vector3, vlen: float, life := 3.0, room := -1) -> Dictionary:
	var r := 0.1 * vlen
	var q := vlen
	var e := {"kind": "wsplash", "pos": pos, "r": r, "life": life, "age": 0.0, "nodes": []}
	var g := Vector3(0.0, -0.491, 0.0)
	var c1 := cluster_new(pos, maxi(1, int(0.3 * q)), [life, 0.05 * life, 1.0, 0.2, 0.4 * r, 0.04 * r, 1.0], g,
		0xafdfffef, 0.8 * r, false, "af_smoke_white", 3)
	var c2 := cluster_new(pos, maxi(1, int(0.7 * q)), [life, 0.05 * life, 1.0, 0.2, 0.5 * r, 0.05 * r, 1.0], g,
		0xffffffff, 0.05 * r, false, "af_bubble", 3)
	cluster_trigger(c1, 0.0)
	cluster_trigger(c2, 0.0)
	e["c1"] = c1
	e["c2"] = c2
	if _ripple_mat == null:
		var sh := Shader.new()
		sh.code = RIPPLE_SHADER
		_ripple_mat = ShaderMaterial.new()
		_ripple_mat.shader = sh
		_ripple_mat.set_shader_parameter("tex", _texture("water_ripple"))
	var pn: Array = []
	if _has_room_geo():
		pn = _proj_nodes(pos, pos + Vector3(0.0, 0.1, 0.0), OaProjector.axes_from_direction(Vector3.DOWN),
			2.0 * r, 2.0 * r, 0.8, {15: "water_ripple"}, "", room)
		e["proj"] = pn
		e["nodes"].append_array(pn)
	if pn.is_empty():
		var pm := PlaneMesh.new()
		pm.size = Vector2.ONE
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.material_override = _ripple_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_position = pos + Vector3(0.0, 0.01, 0.0)
		e["ripple"] = mi
		e["nodes"].append(mi)
	effects.append(e)
	_update_wsplash(e, 0.0)
	return e

func _update_wsplash(e: Dictionary, dt: float) -> bool:
	e["age"] = float(e["age"]) + dt
	var k := float(e["age"]) / float(e["life"])
	var a1 := cluster_refresh(e["c1"], dt)
	var a2 := cluster_refresh(e["c2"], dt)
	if e.has("ripple"):
		# czworokąt: pełna szerokość = 2·półwymiar = 4kR
		var mi: MeshInstance3D = e["ripple"]
		var w := maxf(4.0 * k * float(e["r"]), 1e-4)
		mi.scale = Vector3(w, 1.0, w)
		mi.set_instance_shader_parameter("tint", Color(1, 1, 1, maxf(0.0, 1.0 - k)))
	for pm in e.get("proj", []):
		var gi := pm as GeometryInstance3D
		gi.visible = k > 1e-3 and k < 1.0
		gi.set_instance_shader_parameter("uvs", 1.0 / maxf(k, 1e-3))
		gi.set_instance_shader_parameter("tint", Color(1, 1, 1, maxf(0.0, 1.0 - k)))
	if k >= 1.0 and not a1 and not a2:
		cluster_free(e["c1"])
		cluster_free(e["c2"])
		return false
	return true

# --------------------------------------------------------------------------------- FxDebrisBurst (AfFX 0x10001fb0)
# Nadawcy (Projectiles): rakieta 0x100105e4 — 0xa2 = 2, 0xa0 = 0.025·D, 0xb5 = 3·D; Missile 0x1000c5c4 — 1, 0.05·D, D;
# ParaMine 0x1000d671 — 4, 0.05·D, D; potem 0xa6 położenie + pokój (start) [kod].
# Typ: debris.ccf (debris_1, debris_2), af_smoke_white. Instancja 0x10002130: czas 1, R 1, Q = 10·detal [kod].
# Start 0x10002230: SetData(czas, 0.05·czas, 3, 2, 2(R + 1), 0.1R, 1), przyspieszenie (0, −1.964, 0);
# n = int(detal·Q) cząstek-obiektów (0x10001dc0 / AfScaledObjectParticle 0x100394c0): obiekt debris_1/2 (rand & 1),
# skala rand·R + 0.5, obrót wokół osi X o S·dt (Refresh 0x10039590); każda ciągnie dym: gromada 14·detal cząstek
# af_smoke_white (tryb 3), SetData(0.2, 0.09, 0.8, 0.1, 0.5, 0.1, 0.1), InitSprites(0x3f7f7f7f, 0.1·skala),
# pętla, Trigger(0.2); co klatkę rozmiar 0.08·skala·(1 − wiek/życie) i położenie obiektu (0x10001f20) [kod].
# Detal (NfMain+0x13c) — `detail`, z user.ini (Etap 68) [kod]. Obiekty bez zderzeń (+0x59 = 0) [kod].

const DEBRIS_GLB := "res://converted/effects/Debris.glb"
var _debris_meshes: Array = []

func _debris_mesh(i: int) -> Array:
	if _debris_meshes.is_empty():
		_debris_meshes = [[], []]
		if ResourceLoader.exists(DEBRIS_GLB):
			var sc: Node = (load(DEBRIS_GLB) as PackedScene).instantiate()
			for j in 2:
				var mi := sc.find_child("debris_%d" % (j + 1), true, false) as MeshInstance3D
				if mi:
					_debris_meshes[j] = [mi.mesh]
			sc.free()
	return _debris_meshes[i]

func debris_burst(pos: Vector3, r: float, q: float, life: float) -> Dictionary:
	var e := {"kind": "debris", "life": life, "r": r, "nodes": [], "parts": []}
	var c := cluster_new(pos, int(detail * q), [life, 0.05 * life, 3.0, 2.0, 2.0 * (r + 1.0), 0.1 * r, 1.0],
		Vector3(0.0, -1.964, 0.0), 0xffffffff, 0.0)
	cluster_trigger(c, 0.0)
	e["cl"] = c
	effects.append(e)
	return e

func _update_debris(e: Dictionary, dt: float) -> bool:
	var c: Dictionary = e["cl"]
	var alive := cluster_refresh(c, dt)
	for pt in c["parts"]:
		if pt["live"] and not pt.has("obj"):
			var sc := OaRand.randf() * float(e.get("r", 0.0)) + 0.5
			pt["scale"] = sc
			var mm := _debris_mesh(OaRand.rand() & 1)
			var obj := MeshInstance3D.new()
			if not mm.is_empty():
				obj.mesh = mm[0]
			obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(obj)
			pt["obj"] = obj
			pt["ang"] = 0.0
			var tr := cluster_new(pt["p"], int(14.0 * detail), [0.2, 0.09, 0.8, 0.1, 0.5, 0.1, 0.1], Vector3.ZERO, 0x3f7f7f7f,
				0.1 * sc, false, "af_smoke_white", 3)
			tr["loop"] = true
			tr["keep"] = true
			cluster_trigger(tr, 0.2)
			pt["trail"] = tr
		if pt.has("obj") and is_instance_valid(pt["obj"]):
			var obj: MeshInstance3D = pt["obj"]
			var tr: Dictionary = pt["trail"]
			if pt["live"]:
				pt["ang"] = float(pt["ang"]) + float(pt["spin"]) * dt
				obj.global_transform = Transform3D(Basis(Vector3.RIGHT, pt["ang"]).scaled(Vector3.ONE * float(pt["scale"])), pt["p"])
				var rem := 1.0 - float(pt["age"]) / float(pt["life"])
				tr["size"] = 0.08 * float(pt["scale"]) * maxf(rem, 0.0)
				tr["pos"] = pt["p"]
				cluster_refresh(tr, dt)
			else:
				obj.queue_free()
				cluster_free(tr)
				tr["triggered"] = false
	if not alive:
		for pt in c["parts"]:
			if pt.has("obj") and is_instance_valid(pt["obj"]):
				pt["obj"].queue_free()
				cluster_free(pt["trail"])
		return false
	return true

# --------------------------------------------------------------------------------- AfImpactMark (AfEngine 0x10039150)
# Rzutnik CcProjector z af_scorchmark; materiały 0 i 15 (woda) bez tekstury, materiał 5 (szkło) — af_glasshole_big
# [kod 0x100391bd…0x10039235]. Feed(pos, pokój, kierunek, rozmiar) 0x10039290: początek pos + 0.1·kierunek, rzut
# w stronę −kierunku, wymiary rozmiar × rozmiar, +0xc4 = 0.8, +0xc8 = 1; Refresh 0x10039460: wiek += dt, po 30 s
# usunięcie, krycie warstwy (30 − wiek)/30 [kod]. Konstruktor: SetTexture(af_scorchmark), AddMaterial(0, NULL),
# AddMaterial(15, NULL), AddMaterial(5, af_glasshole_big) — tekstura według materiału każdego wielokąta [kod].
# Feed: SetRoom(pokój), PaintProjection(+0xc, false) na wielokątach pokoju [kod]. Port (Etap 90): impact_feed —
# OaProjector.paint na trójkątach pokoju (BSP oryginału), nakładka w miejsce warstwy tekstury [projekt własny: sposób
# przechowywania warstwy — R77].
# Półwymiar rzutnika = rozmiar (+0xbc), więc ślad ma szerokość 2·rozmiar = R [kod; przed Etapem 90 port rysował
# czworokąt o boku rozmiar — o połowę za mały].
const MARK_LIFE := 30.0

# rysowanie warstwy rzutnika — OaProjector.LAYER_SHADER (Etap 93: ·0.998 w układzie kamery, alfa (1 − w)·natężenie)

func _has_room_geo() -> bool:
	return game != null and "room_geo" in game and not (game.room_geo as Array).is_empty() \
		and OaAircraft.world_room_count() > 0

func _proj_mat(tex: String, room_proj := false) -> ShaderMaterial:
	var key := ("rproj|" if room_proj else "proj|") + tex
	var m: ShaderMaterial = _mats.get(key)
	if m == null:
		m = OaProjector.layer_material(_texture(tex))   # warstwa jak RenderLayerPolys (Etap 93)
		# Etap 232 (R77): ślady / zmarszczki (PaintProjection → CcTexLayer) i rzutniki pokoju (cienie) rysowane
		# w RenderLayerPolys po wielokątach bez mieszania, przed listą sortowaną (OaProjector.PRI_*) [kod]
		m.render_priority = OaProjector.PRI_ROOM_PROJ if room_proj else OaProjector.PRI_TEX_LAYER
		_mats[key] = m
	return m

# CcProjector z SetRoom(pokój) i PaintProjection — węzły nakładek (po jednym na teksturę). Pokój: z pocisku
# (śledzony przez portale, pole +0x29 zdarzenia) albo — gdy nieznany — przybliżenie room_of [uproszczenie].
func _proj_nodes(room_pt: Vector3, origin: Vector3, axes: Array, sx: float, sy: float, depth: float,
		mats: Dictionary, default_tex: String, room := -1, room_proj := false) -> Array:
	var out: Array = []
	var ri: int = room if room >= 0 else (game.point_room(room_pt) if game.has_method("point_room") \
		else OaAircraft.world_room_index(game.room_of(room_pt)))
	if ri < 0 or ri >= (game.room_geo as Array).size():
		return out
	# Etap 250 [kod]: PaintProjection przechodzi przez portale, których dotyka bryła rzutu (PhOBB +0x6c = 1,
	# kolejka PhCollidedRoom — OaProjector.portal_rooms); wcześniej port malował tylko pokój rzutnika
	var rooms: Array = [ri]
	var res := {}
	var qi := 0
	while qi < rooms.size():
		var rr: int = rooms[qi]
		qi += 1
		if rr < 0 or rr >= (game.room_geo as Array).size():
			continue
		var g: Dictionary = game.room_geo[rr]
		var part := OaProjector.paint(g["tris"], g["surface"], g["portal"], origin, axes, sx, sy, depth, mats, default_tex)
		for tex in part:
			if not res.has(tex):
				res[tex] = part[tex]
			else:
				var acc: Array = res[tex]
				var v3: PackedVector3Array = acc[0]
				var uv: PackedVector2Array = acc[1]
				var nn: PackedVector3Array = acc[2]
				var ww: PackedFloat32Array = acc[3]
				v3.append_array(part[tex][0])
				uv.append_array(part[tex][1])
				nn.append_array(part[tex][2])
				ww.append_array(part[tex][3])
				res[tex] = [v3, uv, nn, ww]
		for nr in OaProjector.portal_rooms(g["tris"], g["portal"], origin, axes, sx, sy, depth):
			if not (nr in rooms):
				rooms.append(nr)
	if OS.has_environment("OA_PROJ_DEBUG"):   # diagnostyka rzutników (Etap 90)
		var nt := {}
		for tex in res:
			nt[tex] = (res[tex][0] as PackedVector3Array).size() / 3
		print("OA_PROJ pokój %s (+%d przez portale) początek %s osie %s półwymiary %.3f×%.3f głębokość %.2f trójkąty %s" % [
			OaAircraft.world_room_name(ri), rooms.size() - 1, origin, axes, sx, sy, depth, nt])
	for tex in res:
		var mi := MeshInstance3D.new()
		mi.top_level = true
		mi.mesh = OaProjector.mesh(res[tex])
		mi.material_override = _proj_mat(tex, room_proj)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		mi.global_transform = Transform3D.IDENTITY
		out.append(mi)
	return out

# AfImpactMark::Feed(pos, pokój, kierunek, rozmiar) 0x10039290 [kod]: początek pos + 0.1·kierunek,
# osie FromDirection(−kierunek), półwymiary rozmiar × rozmiar, głębokość 0.8, natężenie 1
func impact_feed(pos: Vector3, dir: Vector3, size: float, room := -1) -> void:
	var nodes := _proj_nodes(pos, pos + 0.1 * dir, OaProjector.axes_from_direction(-dir), size, size, 0.8,
		{0: "", 15: "", 5: "af_glasshole_big"}, "af_scorchmark", room)
	if nodes.is_empty():
		return
	effects.append({"kind": "mark", "age": 0.0, "nodes": nodes})

# Ślad przy wybuchu bez trafionej powierzchni (np. trafienie aktora) [kod, Etap 71]: AfImpactMark::Feed (0x10039290)
# z kierunkiem −v — rzutnik zaczyna się w pos − 0.1·v̂ i sięga 0.8 j. (+0xc4) wzdłuż v̂; ślad powstaje na
# wielokątach w tym zasięgu. Port z trójkątami pokoju — impact_feed (jak gra); bez nich (tryb bez danych BSP) odcinek
# po statycznym BSP i czworokąt w punkcie trafienia [uproszczenie trybu bez danych].
func _impact_project(pos: Vector3, vn: Vector3, size: float) -> void:
	if game == null or not game.has_method("room_of") or OaAircraft.world_room_count() <= 0:
		return
	var a := pos - vn * 0.1
	var b := a + vn * 0.8
	var ri := OaAircraft.world_room_index(game.room_of(a))
	if ri < 0:
		return
	var h: Dictionary = OaAircraft.trace_line_flags(a, b, ri, null, true, false, true, true)
	if not h["hit"]:
		return
	var n: Vector3 = (h["normal"] as Vector3).normalized()
	if n.dot(vn) > 0.0:
		n = -n
	impact_mark(a + (b - a) * float(h["t"]), n, size, int(h["surface"]))

func impact_mark(pos: Vector3, normal: Vector3, size: float, surface := -1) -> void:
	if surface == 0 or surface == 15:
		return
	var tex := "af_glasshole_big" if surface == 5 else "af_scorchmark"
	var m: ShaderMaterial = _mats.get("mark|" + tex)
	if m == null:
		var sh := Shader.new()
		sh.code = RIPPLE_SHADER
		m = ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("tex", _texture(tex))
		_mats["mark|" + tex] = m
	var n := normal.normalized()
	var side := n.cross(Vector3.UP if absf(n.dot(Vector3.UP)) < 0.9 else Vector3.RIGHT).normalized()
	var fwd := side.cross(n)
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# pełna szerokość = 2·półwymiar (+0xbc = rozmiar) [kod]
	mi.global_transform = Transform3D(Basis(side, n, fwd).scaled(Vector3(2.0 * size, 1.0, 2.0 * size)), pos + n * 0.003)
	mi.set_instance_shader_parameter("tint", Color(1, 1, 1, 1))
	effects.append({"kind": "mark", "age": 0.0, "nodes": [mi]})

func _update_mark(e: Dictionary, dt: float) -> bool:
	e["age"] = float(e["age"]) + dt
	if float(e["age"]) >= MARK_LIFE:
		return false
	for n in e["nodes"]:
		(n as GeometryInstance3D).set_instance_shader_parameter("tint", Color(1, 1, 1, (MARK_LIFE - float(e["age"])) / MARK_LIFE))
	return true

# --------------------------------------------------------------------------------- FxABombExplosion (AfFX 0x10003fb0)
# Nadawca: ABomb (Projectiles 0x100074c0) — zdarzenie 0xe3: R = 0.03·D, D, gęstość Q = 6 [kod].
# Start 0x10005320: dźwięk Abomb; światło białe (promień 0.5R); `shockwave` (abomb.ccf, af_shockwave) w pos;
# pierścień n1 = int((R + 1)·Q + 10) sprite'ów af_smoke_black (kolor 0.067, krycie 0.623); chmura
# n2 = int((R + 1)·Q) białych sprite'ów rozmiaru R w pos + ((0.5 − r)·0.7R, (0.3 + (0.5 − r)·0.7)·R, (0.5 − r)·0.7R),
# losowy obrót [kod]. Szablon chmury (+0x68) — af_explosion, SetAlphaMode(1) [kod 0x100042fd…0x1000435d].
# Update 0x100045f3: k = wiek/czas, T4 = czas/4 [kod]:
#  - światło: a = min(3k, 1), natężenie 1 − a, promień R + (1 − a)R;
#  - fala do T4: pos + (0, 0.1, 0), skala R·(wiek/T4 + 10.2); potem usunięta; SetColor((0, 0, 0, 0)) — kolor
#    dodawany do wierzchołków (Cc.dll 0x10019a25), zero nic nie zmienia [kod];
#  - pierścień: u = 1 − (1 − k)², E = 1 − (1 − u)², środek pos + (0, E, 0); kąty: faza = fmod(S, 2π),
#    b = fmod(0.01S, 2π), krok 2π/n1; dla sprite'a: w = 0.5·cos(faza) + 0.5k², krycie clamp((w + 0.2)·0.6(1 − k⁴)),
#    kolor (255 − ⌊255w⌋, ⌊0.7·(255 − ⌊255w⌋)⌋ ×2)/255, rozmiar (0.5w + 0.3)·R/2, położenie środek +
#    (cos(4.89b)·0.1R·w·E, sin(−faza)·0.05R·w·(1 − E/2), sin(4.89b)·0.1R·w·E), obrót += 0.7·dt·(1 − k²);
#    faza, b += krok; po pętli S += (1 − k²)·dt;
#  - chmura: q = min(4k, 1), rozmiar (1 − 0.7q)·0.7R, położenie += (pos − położenie)·0.02 na klatkę,
#    obrót += (±1)·dt·(1 − q)·3, krycie 1 − q.
# Obrażenia i impuls — weapons.detonate (Etap 45).

const ABOMB_GLB := "res://converted/effects/Abomb.glb"

func abomb(pos: Vector3, r: float, life := 10.0, q := 6.0) -> Dictionary:
	var e := {"kind": "abomb", "pos": pos, "r": r, "life": life, "age": 0.0, "spin": 0.0, "nodes": []}
	var l := _light(Color(1, 1, 1), 0.5 * r, pos, 1.0)
	e["light"] = l
	e["nodes"].append(l)
	var w := _shockwave_node()
	if w:
		e["wave"] = w
		e["nodes"].append(w)
	var ms := material("af_smoke_black", 3)
	e["ring"] = []
	for i in int((r + 1.0) * q + 10.0):
		var sp := new_sprite(ms)
		e["ring"].append(sp)
		e["nodes"].append(sp)
	var mx := material("af_explosion", 1)
	e["cloud"] = []
	for i in int((r + 1.0) * q):
		var sp := new_sprite(mx)
		var cp := pos + Vector3((0.5 - OaRand.randf()) * r * 0.7, (0.3 + (0.5 - OaRand.randf()) * 0.7) * r, (0.5 - OaRand.randf()) * r * 0.7)
		sp.set_meta("p", cp)
		sp.set_meta("rot", OaRand.randf() * 32767.0)
		e["cloud"].append(sp)
		e["nodes"].append(sp)
	effects.append(e)
	_update_abomb(e, 0.0)
	return e

func _update_abomb(e: Dictionary, dt: float) -> bool:
	e["age"] = float(e["age"]) + dt
	var age: float = e["age"]
	var life: float = e["life"]
	if age >= life:
		return false
	var r: float = e["r"]
	var pos: Vector3 = e["pos"]
	var k := age / life
	var t4 := life * 0.25
	var l: OmniLight3D = e["light"]
	var a := minf(3.0 * k, 1.0)
	l.light_energy = 1.0 - a
	l.omni_range = r + (1.0 - a) * r
	if e.has("wave"):
		if age <= t4:
			var s := r * (age / t4 + 10.2)
			(e["wave"] as MeshInstance3D).global_transform = Transform3D(Basis().scaled(Vector3.ONE * s), pos + Vector3(0.0, 0.1, 0.0))
		else:
			(e["wave"] as Node).queue_free()
			e.erase("wave")
	var u := 1.0 - (1.0 - k) * (1.0 - k)
	var ee := 1.0 - (1.0 - u) * (1.0 - u)
	var k2 := k * k
	var fade := (1.0 - k2 * k2) * 0.6
	var c := pos + Vector3(0.0, ee, 0.0)
	var ring: Array = e["ring"]
	var n := ring.size()
	var step := TAU / float(maxi(n, 1))
	var ph := fmod(float(e["spin"]), TAU)
	var b := fmod(float(e["spin"]) * 0.01, TAU)
	for sp in ring:
		var w := 0.5 * cos(ph) + 0.5 * k2
		var gi := 255 - int(w * 255.0)
		var bi := int(float(gi) * 0.7)
		var al := clampf((w + 0.2) * fade, 0.0, 1.0)
		var p := c + Vector3(cos(b * 4.89) * r * 0.1 * w * ee, sin(-ph) * r * 0.05 * w * (1.0 - 0.5 * ee), sin(b * 4.89) * r * 0.1 * w * ee)
		var rot: float = float(sp.get_meta("rot", 0.0)) + dt * 0.7 * (1.0 - k2)
		sp.set_meta("rot", rot)
		sprite_set(sp, p, (0.5 * w + 0.3) * r * 0.5, Color(gi / 255.0, bi / 255.0, bi / 255.0, al), rot)
		sp.visible = true
		ph = fmod(ph + step, TAU)
		b = fmod(b + step, TAU)
	e["spin"] = float(e["spin"]) + (1.0 - k2) * dt
	var qq := minf(4.0 * k, 1.0)
	var j := 0
	for sp in e["cloud"]:
		var cp: Vector3 = sp.get_meta("p")
		if dt > 0.0:
			cp += (pos - cp) * 0.02
			sp.set_meta("p", cp)
		var sg := 1.0 if j % 2 == 1 else -1.0
		var rot: float = float(sp.get_meta("rot")) + sg * dt * (1.0 - qq) * 3.0
		sp.set_meta("rot", rot)
		sprite_set(sp, cp, (1.0 - 0.7 * qq) * r * 0.7, Color(1, 1, 1, 1.0 - qq), rot)
		sp.visible = true
		j += 1
	return true

# --------------------------------------------------------------------------------- FxPersistentLight (AfFX 0x1000ac50)
# Bazy (klasa AfEngine z węzłami normal%d / twinkler%d / rotator / broken%d, 0x10001600…): dla twinkler0…9
# FxPersistentLight z 0x6d położenie węzła, 0x7a kolor (0.8, 1, 0.3), 0x72 pokój, 0xb5 opóźnienie 0.25·i,
# 0xa2 zanik 1, 0xa0 okres 0.25, 0xa5 [kod 0x100016ec…0x100018c8]. Zdarzenia (0x1000b490): 0x6d pos, 0x72 pokój,
# 0x7a kolor światła, 0xa0 okres (+0x88), 0xa2 zanik (+0x84), 0xb5 następny błysk (+0x7c), 0x87 tryb wybuchu,
# 0xa5 start: CcLight natężenie 1, promień 0.5, z rozbłyskiem CcLensFlare (gwiazda af_lightmap_1, +0x15c = 0.1,
# jasność +0x160 = 1, +0x164 = 0.3) [kod]. Update 0x1000afd0: czas += dt; gdy czas ≥ następny: jasność (0 → 1)
# −= dt·zanik, a poniżej 0 — następny = czas + okres, jasność 0; natężenie światła = 0.7·jasność [kod].
# Rozbłysk → gwiazda RenderLensStar (kwadrat B, półwymiar 0.1 j., kolor I, I, I) — zob. _update_plight [kod, Etap 70].

func persistent_light(pos: Vector3, col: Color, delay: float, decay := 1.0, period := 0.25) -> Dictionary:
	var e := {"kind": "plight", "t": 0.0, "next": delay, "b": 0.0, "decay": decay, "period": period,
		"col": col, "nodes": []}
	var l := _light(col, 0.5, pos, 0.0)
	var sp := new_sprite(material("af_lightmap_1", 1))
	sprite_set(sp, pos, 0.0, Color(col.r, col.g, col.b, 0.0))
	if game != null and game.has_method("room_of"):
		e["room"] = game.room_of(pos)
	e["light"] = l
	e["star"] = sp
	e["pos"] = pos
	e["nodes"] = [l, sp]
	effects.append(e)
	return e

# Tryb wybuchu (zdarzenie 0x87, +0x8d; update 0x1000b090…0x1000b44c): po zgaśnięciu FxExplosion (0x88 = 0,
# 0xa2 = 10, 0xb5 = 1, 0xa0 = 0.2, 0xa7 = 0 — bez obrażeń, 0xb7 (0, −1, 0), 0xa6 położenie i pokój), z prawd.
# 50% (rand()%100 < 50) FxFire (0x6d, 0x72, 0xb5 = 25, 0xa2 = 2 + 0.1·(rand()%100), 0xa0 = 0.01·(rand()%100),
# 0x6e = 1 + 0.002·(rand()%100), 0xa5); potem światło przestaje się odświeżać (Remove) [kod].
func _plight_boom(e: Dictionary) -> void:
	var pos: Vector3 = e["pos"]
	explosion_fx(pos, 0.2, 10.0, 0.0, Vector3(0.0, -1.0, 0.0))
	if OaRand.rand() % 100 < 50:
		var life := 2.0 + 0.1 * float(OaRand.rand() % 100)
		var r := 0.01 * float(OaRand.rand() % 100)
		var spd := 1.0 + 0.002 * float(OaRand.rand() % 100)
		if r > 0.0:
			fire(pos, r, spd, life)

func _update_plight(e: Dictionary, dt: float) -> bool:
	e["t"] = float(e["t"]) + dt
	if float(e["t"]) >= float(e["next"]):
		var b: float = e["b"]
		if b == 0.0:
			b = 1.0
		b -= dt * float(e["decay"])
		if b < 0.0:
			e["next"] = float(e["period"]) + float(e["t"])
			b = 0.0
			if e.get("boom", false):
				_plight_boom(e)
				return false
		e["b"] = b
	var bb: float = e["b"]
	(e["light"] as OmniLight3D).light_energy = 0.7 * bb
	var sp: MeshInstance3D = e["star"]
	# Gwiazda CcLensEffect::RenderLensStar (Cc 0x1000acd0) [kod, Etap 70]: I = jasność (+0x160)·zanik (+0x24 =
	# cos((z − near)/(far − near)·π/2), Cc 0x10020c31); kwadrat B: półwymiar 0.1 j. w świecie (S = +0x15c·f·near/z),
	# kolor szary (I, I, I); kwadrat A (kolor światła, półwymiar 0.3·(near/z)·c²·S) przy near/z ≪ 1 niewidoczny —
	# pominięty. Widoczna tylko, gdy kamera i światło są w tym samym pokoju, a odcinek kamera → światło nie trafia
	# w BSP (GetWBufferValue 0x1000a280, PhLine z obiektami dynamicznymi). Flara (RenderLensFlare, 15 elementów) —
	# nigdy: +0x168 = 0 i brak tekstury flary (AfFX ustawia tylko SetStarTexture) [kod].
	var vis := bb > 0.001
	var fade := 1.0
	var cam: Camera3D = game.camera if game != null and "camera" in game else null
	if vis and cam != null:
		var cp := cam.global_position
		var pos: Vector3 = e["pos"]
		var z: float = -(cam.global_transform.affine_inverse() * pos).z
		if z <= cam.near or z >= cam.far:
			vis = false
		else:
			fade = cos((z - cam.near) / (cam.far - cam.near) * PI * 0.5)
			if game.has_method("room_of") and OaAircraft.world_room_count() > 0:
				var rc: String = game.room_of(cp)
				if e.has("room") and rc != String(e["room"]):
					vis = false
				else:
					var ri := OaAircraft.world_room_index(rc)
					if ri >= 0:
						var h: Dictionary = OaAircraft.trace_line_flags(cp, pos, ri, null, true, true, true, false)
						if h["hit"]:
							vis = false
	var ii := bb * fade
	sprite_set(sp, e["pos"], 0.2, Color(ii, ii, ii, 1.0))
	sp.visible = vis and ii > 0.001
	return true

# obracający się węzeł „rotator” (radar bazy): kąt osi += 1.25664·dt (AfEngine 0x10001cfc) [kod];
# +0xd4 CcSrtNode = kąt osi Y (CcAxisRot +0xd0/+0xd4/+0xd8 = x/y/z; GetRotation Cc 0x1000eb23…0x1000eb43 →
# RotateByYAxis) [kod, Etap 257]. Etap 65: model w Godocie jest spłaszczony, więc dzieci węzła z CCF (parts —
# OaMission.ccf_tree) obracają się razem z nim (położenia względne zapamiętane na starcie).
func rotator(node: Node3D, parts: Array = []) -> Dictionary:
	var rel: Array = []
	for p in parts:
		if p is Node3D:
			rel.append([p, node.global_transform.affine_inverse() * (p as Node3D).global_transform])
	var e := {"kind": "rot", "node": node, "parts": rel, "stop": false, "nodes": []}
	effects.append(e)
	return e

func _update_rot(e: Dictionary, dt: float) -> bool:
	var n = e["node"]
	if not is_instance_valid(n) or e["stop"]:
		return false
	(n as Node3D).rotate_object_local(Vector3.UP, 1.25664 * dt)
	for pr in e["parts"]:
		if is_instance_valid(pr[0]):
			(pr[0] as Node3D).global_transform = (n as Node3D).global_transform * (pr[1] as Transform3D)
	return true

# --------------------------------------------------------------------------------- FxSmoke (AfFX 0x1000c570)
# Dym zniszczonej bazy (Etap 64). Typ 0x1000c570, szablon af_smoke_white (AddTexture, tryb 3 przy CreateTemplate)
# [kod]. Instancja 0x1000c690: gromada NfParticleCluster (+0xd0) z NfParticleSphereBurst (+0x104), domyślnie
# 0x6e = 1 (+0xb4), 0xb5 = 10 (+0xc4), kolor (1, 1, 1, 1) (+0x130…+0x13c) [kod]. Zdarzenie 0xb8 (0x1000c950): kolor
# ARGB z u32 (bajty /255) [kod]. Start 0x1000c800: SetData(3, 0.3, 1.5, 0.5, 0.05, 0.005, 0.1·v), przyspieszenie
# (0, v, 0), gdzie v = 0x6e; pętla i zachowanie martwych (+0x4, +0x5 = 1); liczba cząstek int(k·0xb5), k — pole
# +0x13c obiektu NfMain (+0x4c) = `detail` (Etap 68) [kod]; InitSprites(kolor, 0xa0, rośnie), Trigger(3) [kod].
# Odświeżanie 0x1000c780: dopóki wiek ≤ życie (0xa2); w ostatnich 3 s gromada przestaje zachowywać martwe
# cząstki (+0x5 = 0), więc dym wygasa [kod].
func smoke(pos: Vector3, life := 40.0, v := 0.9, argb := 0xffffffff, size := 1.0, count := 20.0) -> Dictionary:
	var c := cluster_new(pos, int(detail * count), [3.0, 0.3, 1.5, 0.5, 0.05, 0.005, 0.1 * v], Vector3(0.0, v, 0.0),
		argb, size, true, "af_smoke_white", 3)
	c["loop"] = true
	c["keep"] = true
	cluster_trigger(c, 3.0)
	var e := {"kind": "smoke", "cl": c, "age": 0.0, "life": life}
	effects.append(e)
	return e

func _update_smoke(e: Dictionary, dt: float) -> bool:
	var c: Dictionary = e["cl"]
	e["age"] = float(e["age"]) + dt
	if float(e["age"]) > float(e["life"]):
		cluster_free(c)
		return false
	if float(e["life"]) - 3.0 < float(e["age"]):
		c["keep"] = false
	if not cluster_refresh(c, dt) and float(e["age"]) > 3.0:
		cluster_free(c)
		return false
	return true

# --------------------------------------------------------------------------------- odłamki szyby (IaWindow)
# IaWindow (AfEngine 0x10014a30, podklasa IaBreakable) przy rozbiciu (vtable+0xc4 → 0x10014f40) tworzy instancję
# szablonu „shards” z Graphics\Effects\Objects\Shards\Shards.ccf, ustawia odłamki „shard%d” w układzie węzła okna
# i rzuca je gromadą cząstek z generatorem NfParticleConeBurst (konstruktor 0x1004cf70 w 0x10014cdd):
# SetData(3, 0.5, 0.2, 0.05, 0.1, 4, 2, 1) → życie 3 (ułamek 0.5), obrót 0.2 (0.05), kąt stożka +0x38 = 0.1 rad,
# prędkość +0x28 = 4 z ułamkiem 2 (4…8), przyspieszenie +0x2c…: (0, −6, 0); oś stożka +0x1c = ± oś Z węzła zgodna
# z kierunkiem pocisku (ProjectileCollision 0x10014d80); Trigger(0.04) [kod, Etap 70].
# Ruch cząstki-odłamka (0x10014840): położenie cząstki + przesunięcie odłamka, obrót o S·dt·(0.9, −1.1, −1.3)
# wokół osi x, y, z [kod]. Bez zderzeń (+0x59 = 0).
const SHARDS_GLB := "res://converted/effects/Shards.glb"
var _shard_meshes: Array = []

func _shards_template() -> Array:
	if _shard_meshes.is_empty() and ResourceLoader.exists(SHARDS_GLB):
		var sc: Node = (load(SHARDS_GLB) as PackedScene).instantiate()
		for mi in sc.find_children("*", "MeshInstance3D", true, false):
			if String(mi.name).to_lower().begins_with("shard"):
				_shard_meshes.append([mi.mesh, (mi as Node3D).transform])
		sc.free()
	return _shard_meshes

# pos_scale — skala położeń odłamków w szablonie (IaWindow: 1 — położenia tylko obrócone, 0x100150bf…) [kod]
func shards(xf: Transform3D, scale: Vector3, dir: Vector3, pos_scale = null) -> Dictionary:
	var ps: Vector3 = scale if pos_scale == null else pos_scale
	var e := {"kind": "shards", "parts": [], "age": 0.0}
	var tmpl := _shards_template()
	var n := tmpl.size()
	for i in n:
		var obj := MeshInstance3D.new()
		obj.mesh = tmpl[i][0]
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
		var lt: Transform3D = tmpl[i][1]
		var p: Vector3 = xf * (lt.origin * ps)
		var v := _cone_dir(dir, 0.1) * _frac_rand(4.0, 2.0)
		e["parts"].append({"obj": obj, "p": p, "v": v, "b": xf.basis * lt.basis, "sc": scale,
			"age": -float(i) / float(n) * 0.04, "life": _frac_rand(3.0, 0.5),
			"s": _frac_rand(0.2, 0.05) * (1.0 if OaRand.rand() & 1 else -1.0)})
		obj.visible = false
	effects.append(e)
	return e

# NfParticleConeBurst::Generate (0x1004cfb0…0x1004d1f0) [kod, Etap 70 / 257]: φ = rand·2π, potem θ = rand·+0x38;
# w układzie gry, d = (+0x1c, +0x20, +0x24) bez normowania, L = √(dx² + dy²):
#   a = (dy/L, dx/L, 0) i b = (dx·dz, −dy·dz, dy² − dx²)/L (przy dx = dy = 0: a = (1, 0, 0), b = (0, −dz, 0)),
#   v = cos θ·d + sin θ·(cos φ·a + sin φ·b), bez normowania; potem prędkość (+0x28, ułamek +0x14).
# a nie jest prostopadłe do d, gdy dx·dy ≠ 0 (a·d = 2·dx·dy/L) — tak liczy oryginał. Port: z odbite (Godot ↔ gra).
static func _cone_dir(d: Vector3, max_ang: float) -> Vector3:
	var dx := d.x
	var dy := d.y
	var dz := -d.z
	var ax := 1.0
	var ay := 0.0
	if dx != 0.0 or dy != 0.0:
		var il := 1.0 / sqrt(dx * dx + dy * dy)
		ax = dy * il
		ay = dx * il
	var ph := OaRand.randf() * TAU
	var th := OaRand.randf() * max_ang
	var bx := ay * dz
	var by := -ax * dz
	var bz := ax * dy - ay * dx
	var sp := sin(ph)
	var cp := cos(ph)
	var st := sin(th)
	var ct := cos(th)
	var vx := ct * dx + st * (cp * ax + sp * bx)
	var vy := ct * dy + st * (cp * ay + sp * by)
	var vz := ct * dz + st * (sp * bz)
	return Vector3(vx, vy, -vz)

func _update_shards(e: Dictionary, dt: float) -> bool:
	var any := false
	for pt in e["parts"]:
		if not is_instance_valid(pt["obj"]):
			continue
		var obj: MeshInstance3D = pt["obj"]
		pt["age"] = float(pt["age"]) + dt
		if float(pt["age"]) < 0.0:
			any = true
			continue
		if float(pt["age"]) > float(pt["life"]):
			obj.queue_free()
			continue
		any = true
		var v: Vector3 = pt["v"]
		pt["p"] = (pt["p"] as Vector3) + v * dt + Vector3(0.0, -3.0 * dt * dt, 0.0)
		pt["v"] = v + Vector3(0.0, -6.0 * dt, 0.0)
		var s: float = float(pt["s"]) * dt
		# 0x100148e3…0x10014a07 [kod]: jak przy IaBreakable — M·R na wierszach-osiach, czyli obrót wokół osi świata
		# kolejno x (0.9σ, wzór Rx(−kąt)), y (−1.1σ, wzór Ry(+kąt)), z (RotateByZAxis(−1.3σ), Cc 0x10002390 — wzór
		# Rz(−kąt)). W układzie gry: Rx(−0.9σ), Ry(−1.1σ), Rz(+1.3σ); po odbiciu z: Rx(+0.9σ), Ry(+1.1σ), Rz(+1.3σ).
		# Do Etapu 111 port obracał wokół osi lokalnych z odwróconymi znakami y i z.
		var b: Basis = Basis(Vector3.BACK, 1.3 * s) * Basis(Vector3.UP, 1.1 * s) * Basis(Vector3.RIGHT, 0.9 * s) * (pt["b"] as Basis)
		pt["b"] = b.orthonormalized()
		obj.global_transform = Transform3D((pt["b"] as Basis) * Basis.from_scale(pt["sc"]), pt["p"])
		obj.visible = true
	return any

# --------------------------------------------------------------------------------- rozbicie IaBreakable (Etap 69)
# IaBreakable (AfEngine, vtable 0x1007d010) [kod]:
#  * 0x73 (0x1000cec8…0x1000d216): D (+0x400) = detail_effects·0.01·|półwymiary „normal”| (CalcBox, Cc 0x10016150);
#    liczba odłamków (+0x404) = int((3D + 1)·n), n = liczba dzieci „shards”; odłamek i to kopia dziecka i % n
#    (vtable+0x34), przesunięcie (+0x418) = położenie dziecka w układzie węzła „shards” obrócone do świata;
#  * rozbicie, vtable+0xc4 (0x1000d970): dźwięk +0x3fc; gromada odłamków (+0x41c) w położeniu „shards”:
#    NfParticleSphereBurst::SetData(20, 1, 5, 1, 4, 0.3, 1), przyspieszenie (0, −4.91, 0) (+0x474), Trigger(0);
#    cząstki dostają przesunięcie +0x2c i zderzenia +0x59 = 1; gromada dymu (+0x47c), gdy typ ma af_smoke_white:
#    SetData(1, 0.2, 1, 0.1, 0.2D, 0.05D, 0.1), int(4D) cząstek, InitSprites(0x6fe0e0e0, 2D, nie rośnie), Trigger(0);
#  * Refresh (0x1000db90): kopia odłamka = położenie cząstki + przesunięcie; skala 1 − wiek_wzgl; w locie obrót
#    o ±dt·S wokół x i y (znak: + dla nieparzystego indeksu) i −0.66·dt·S wokół z; po spoczynku tylko skala.
# NfParticle::Refresh ze zderzeniami (0x1004bca0) [kod]: odcinek (p + przesunięcie) → (p + v·dt + ½a·dt² +
# przesunięcie), PhLine z obiektami dynamicznymi; trafienie zwykłej powierzchni: p na punkt trafienia,
# v = 0.4·odbicie(v) (+0x54 = 0.4, RotateByVector(n, π) i −e); woda (15): p przy t + 0.1, v·0.2, a = (v.x, −1, v.z),
# S·0.5; bez trafienia przyspieszenie obracane wokół y o 2dt. Potem: |v| < 0.3 → S·max(0, 5|v| − 0.5);
# |v|² ≤ 0.005 przez ponad 1 s → spoczynek (S = 0, bez ruchu); v += a·dt.
# Obrót kopii wokół osi świata ze znakami po odbiciu osi z (R15, Etap 112) [kod]; obrazu z gry nie porównywałem.
func breakable_shatter(pos: Vector3, tmpl: Array, d: float, room: int, smoke_on := true) -> Dictionary:
	var e := {"kind": "brk", "parts": [], "age": 0.0, "cl": null}
	var n := tmpl.size()
	if n == 0:
		return e
	var cnt := int((3.0 * d + 1.0) * float(n))
	for i in cnt:
		var t: Array = tmpl[i % n]   # [mesh, Transform3D świata, przesunięcie]
		var obj := MeshInstance3D.new()
		obj.mesh = t[0]
		obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(obj)
		obj.visible = false
		var v := Vector3(0.5 - OaRand.randf(), 0.5 - OaRand.randf(), 0.5 - OaRand.randf())
		v = v.normalized() * _frac_rand(4.0, 0.3) if v.length_squared() > 1e-12 else Vector3.ZERO
		e["parts"].append({"obj": obj, "p": pos, "off": t[2], "b": (t[1] as Transform3D).basis.orthonormalized(),
			"sc": (t[1] as Transform3D).basis.get_scale(), "v": v, "a": Vector3(0.0, -4.91, 0.0),
			"s": 5.0 * (1.0 if OaRand.rand() & 1 else -1.0), "age": 0.0, "life": 20.0, "last": 0.0, "rest": false,
			"water": false, "room": room, "sign": 1.0 if (i & 1) else -1.0})
	if smoke_on and d > 0.0:
		var c := cluster_new(pos, int(4.0 * d), [1.0, 0.2, 1.0, 0.1, 0.2 * d, 0.05 * d, 0.1], Vector3.ZERO,
			0x6fe0e0e0, 2.0 * d, false, "af_smoke_white", 3)
		cluster_trigger(c, 0.0)
		e["cl"] = c
	effects.append(e)
	return e

func _update_brk(e: Dictionary, dt: float) -> bool:
	var any := false
	if e["cl"] != null:
		if cluster_refresh(e["cl"], dt):
			any = true
		else:
			cluster_free(e["cl"])
			e["cl"] = null
	for pt in e["parts"]:
		if not is_instance_valid(pt["obj"]):
			continue
		var obj: MeshInstance3D = pt["obj"]
		pt["age"] = float(pt["age"]) + dt
		if float(pt["age"]) > float(pt["life"]):
			obj.queue_free()
			continue
		any = true
		if not pt["rest"]:
			_brk_step(pt, dt)
			var ang: float = float(pt["sign"]) * dt * float(pt["s"])
			# 0x1000dd33…0x1000df9e [kod]: wiersze macierzy +0xa0 to osie (CcSRT::InheritParentSRT 0x1002bfd0: świat =
			# x·w0 + y·w1 + z·w2), M·R obraca osie wokół osi świata kolejno x, y, z: x — (y, z) → (c·y + s·z, c·z − s·y),
			# y — (x, z) → (c·x + s·z, c·z − s·x), z (kąt −0.66·dt·S) — (x, y) → (c·x + s·y, c·y − s·x). W układzie gry
			# to Rx(−a), Ry(+a), Rz(+0.66·dt·S); po odbiciu z (Godot: p' = (x, y, −z)) — Rx(+a), Ry(−a), Rz(+0.66·dt·S).
			# Do Etapu 111 port miał odwrócone znaki y i z (wartości z kodu bez odbicia).
			var b: Basis = Basis(Vector3.BACK, 0.66 * dt * float(pt["s"])) * Basis(Vector3.UP, -ang) * \
				Basis(Vector3.RIGHT, ang) * (pt["b"] as Basis)
			pt["b"] = b.orthonormalized()
		var k: float = maxf(0.0, 1.0 - float(pt["age"]) / float(pt["life"]))
		obj.global_transform = Transform3D((pt["b"] as Basis) * Basis.from_scale((pt["sc"] as Vector3) * k),
			(pt["p"] as Vector3) + (pt["off"] as Vector3))
		obj.visible = k > 0.0
	return any

func _brk_step(pt: Dictionary, dt: float) -> void:
	var p: Vector3 = pt["p"]
	var v: Vector3 = pt["v"]
	var a: Vector3 = pt["a"]
	var off: Vector3 = pt["off"]
	var np := p + v * dt + a * (0.5 * dt * dt)
	var room: int = pt["room"]
	var hit := {}
	if room >= 0:
		hit = OaAircraft.trace_line_flags(p + off, np + off, room, null, true, true, true, false)
	if not hit.is_empty() and hit["hit"]:
		var t: float = float(hit["t"])
		var nrm: Vector3 = (hit["normal"] as Vector3).normalized()
		if int(hit["surface"]) != 15:
			np = p + (np - p) * t
			v = 0.4 * (v - 2.0 * v.dot(nrm) * nrm)
		else:
			np = p + (np - p) * (t + 0.1)
			v *= 0.2
			a = Vector3(v.x, -1.0, v.z)
			pt["water"] = true
			pt["s"] = float(pt["s"]) * 0.5
	else:
		a = Basis(Vector3.UP, 2.0 * dt) * a
	if room >= 0:
		var nr := OaAircraft.world_trace_portals(p, np, room)
		if nr >= 0:
			pt["room"] = nr
	pt["p"] = np
	if v.length_squared() * 25.0 < 2.25:
		pt["s"] = float(pt["s"]) * maxf(0.0, v.length() * 5.0 - 0.5)
	if v.length_squared() <= 0.005:
		if float(pt["age"]) - float(pt["last"]) > 1.0:
			pt["rest"] = true
			pt["s"] = 0.0
	else:
		pt["last"] = pt["age"]
	pt["v"] = v + a * dt
	pt["a"] = a
