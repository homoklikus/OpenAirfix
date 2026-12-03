# OpenAirfix — okno „Ustawienia gracza” (GuiMultiplayer z AfEngine) w trybie Pojedynek (Etap 78).
#
# Dogfight.mode (Refresh 0x10001330) [kod]: w stanie +0x560 = 0 bez otwartego okna zamyka okna, pokazuje kursor,
# tworzy GuiMultiplayer (podklasa z vtable 0x10004378 nadpisuje tylko destruktor), dodaje modele (AddAircraft,
# lista jak dogfight.AIRCRAFT_LIST), SelectAircraft i ForceActiveWindow — okno na środku ekranu. Po zamknięciu
# okna (Graj!) wysyła serwerowi playertype i przechodzi w stan 2 (podpowiedzi 171/172); ProcessPlayerEvent
# 0x10001ff0 w stanie 2: strzał (0xb9) — pojawienie, broń dodatkowa (0xba) — stan 0, czyli okno od nowa.
# Za pierwszym razem (+0x560 bajt +0x56a = 1 z konstruktora 0x10001115, zerowany po pierwszym otwarciu 0x10001a0d)
# — Etap 227 (R68) [kod]: HideMouseCursor, GuiMessage(tekst 169, tekst 168, bez przycisku) (0x100017f9, podklasa
# vtable 0x10004334), przy każdym modelu przed AddAircraft SetMessage(sprintf("¤3%s (¤4%d%%¤3)\n¤3%s %s\n\n¤4%s",
# t168, 100·i / n, t170, typ, t271)) (0x10001963…0x10001999, i od 0, dzielenie całkowite); po SelectAircraft
# i ForceActiveWindow — ShowMouseCursor i usunięcie okna ([vtbl+0x10](1)). Port: gui_message.gd, po każdym SetMessage
# jedna klatka; okno ustawień ukryte do końca listy [uproszczenie]; bez okna (headless) od razu.
#
# GuiMultiplayer (AfEngine 0x10078370) [kod]: AfWindow styl 1, 360×295, podpis 73 „Ustawienia gracza”;
# GadFolderGroup w (0, 0) z zakładkami (od lewej, bo lista dopisuje na początek): Samolot (76), Kamuflaże (75),
# Kalkomanie (74); aktywna Samolot. GadScene (podgląd, styl 2) w (10, 160) 330×90. GadTextButton „Graj!” (28)
# w (0, 260) szer. 160 i „Wyjście do głównego menu” (72) w (150, 260) szer. 210 (WindowEvent 0x10079060:
# Graj! — Destroy; Wyjście — Destroy, „shutdown”, „menu true”).
# GuiPlaneSetup (0x10079140) [kod]: Samolot — GadText 70 w (15, 0), GadFileListbox (10, 10) 150×115 z plikami
# game\objects\aircrafts\<typ>.object (wpis = blok NAME, tekst @NNNN z tabeli tekstów), GadText 71 w (195, 0),
# AfWindow styl 2 (190, 10) 150×115 ze statystykami: ikony modelinfo\speed_16 / control_16 / fuel_16 / armor_16
# w (5, 24i + 12), klocki statsblock1…4 w (23 + 30j, 24i + 10) dla j < clamp(int(stat·4), 1, 4), staty
# GetVehicleStat 0, 1, 4, 3. Kamuflaże — GadText 75 w (15, 0), lista (10, 10) 310×115 z kamuflaży typu bez
# „textures”. Wybór modelu (zdarzenie 7): „sets playertype”, lista kamuflaży od nowa, wybór playerskin albo
# pierwszego („sets playerskin”), podgląd; wybór kamuflażu: „sets playerskin”, podgląd.
# GuiStickerSetup (0x10079f70) [kod]: GadText 74 w (15, 10), AfWindow styl 2 (10, 20) 330×105 z GadFolderGroup:
# zakładki Wierzch (79), Spód (78), Ogon (77); w każdej GadImage (200, 5) i lista user\save\stickers\*.tga
# (50, 5) 100×70. Wybór (WindowEvent 0x1007a590): SetSticker(miejsce, nazwa), obraz, „sets playerstickerN”.
# SelectStickers 0x1007a6c0: zaznaczenie wg playerstickerN, bez niej — brak zaznaczenia.
# Podgląd (ShowAircraft 0x10078720, Refresh 0x10078d00, Render 0x10078c80, GadScene 0x10071930/0x10071bb0)
# [kod]: kamuflaż, naklejki, śmigła (prop1 widoczny, prop2/prop3 ukryte, obrót 10·dt rad), obrót modelu
# y = t (1 rad/s), x = sin(0.7t)·0.3, z = cos(0.8t)·0.3; kamera (0, 0, −1.05·|e|) − środek, y + 0.2, patrzy na
# model; Cc bez SetFov — 90° poziomo, odcięcie 0.02…2000. Kolejność osi obrotu z kodu (Etap 228); światło — _pv_light_materials
# (CcLight punktowe, Etap 258) [kod].
# Kolejność wpisów list: dopisywanie na początek (GadListbox::Attach 0x10071320) — odwrotna do dodawania [kod];
# Etap 258: kamuflaże — lista typu +0xc8 z UpFileInfo „Graphics\\Models\\%s\\*.*” z dopisywaniem na początek
# (AfEngine 0x1001a1df…0x1001a278), przepisana do listy okna od głowy (0x10079790…0x100797d4) [kod]; w Wine kamuflaże
# (Hurricane: GreenBlue, GreenBrown) i naklejki (0, Ace_of_Spades, Aces_High, Airfix…) rosnąco, małymi literami, „_” przed
# literami [pomiar: work/test_mcp/zrzuty/po_akcji_20261201_195002.png / _195013.png]. Wcześniej port: odwrotnie.
extends Control

const Skins := preload("res://scripts/skins.gd")
const W := 360.0
const H := 295.0
const STAT_ICONS := ["speed_16", "control_16", "fuel_16", "armor_16"]
const STAT_KEYS := ["speed", "control", "fuel", "armour"]

var df                        # dogfight.gd
var game
var mouse := Vector2(-1, -1)
var pressed := ""             # wciśnięty przycisk / strzałka
var tab := 0                  # 0 Samolot, 1 Kamuflaże, 2 Kalkomanie
var stab := 0                 # 0 Wierzch, 1 Spód, 2 Ogon
var types: Array = []         # typy w kolejności wyświetlania
var names: Array = []         # nazwy z bloku NAME
var model_sel := 0
var model_first := 0
var camos: Array = []
var camo_sel := -1
var camo_first := 0
var stickers: Array = []
var st_sel := [-1, -1, -1]
var st_first := [0, 0, 0]
var stats := {}
var _hit := {}                # obszary kliknięć z ostatniego rysowania
var vp: SubViewport
var vp_root: Node3D
var vp_model: Node3D
var vp_cam: Camera3D
var props: Array = []
var rot_t := 0.0

func T(id: int, fb: String) -> String:
	return String(game.texts.get(str(id), fb)) if game else fb

func pos() -> Vector2:
	return OaUi.af_centered(1, W, H)

func _xf() -> Transform2D:
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	return OaDisplay.fit_xform(size)

# ------------------------------------------------------------------ dane

var loading := false   # lista modeli w trakcie dodawania (okno GuiMessage) — dogfight.gd nie otwiera okna

func setup(d, aircraft: Array) -> void:
	df = d
	game = d.game
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	loading = true
	var msg: OaGuiMessage = null
	if DisplayServer.get_name() != "headless" and is_inside_tree():   # poza drzewem (test) — od razu
		msg = OaGuiMessage.create(get_parent(), T(169, "Loading..."), T(168, "Loading available models"))
	types = []
	names = []
	for i in aircraft.size():
		var t := String(aircraft[i])
		if msg:
			msg.set_message("¤3%s (¤4%d%%¤3)\n¤3%s %s\n\n¤4%s" % [T(168, "Loading available models"),
				100 * i / aircraft.size(), T(170, "Processing:"), t, T(271, "Please wait...")])
			await get_tree().process_frame
			if i == 7 and OS.has_environment("OA_MSG_SHOT"):   # test Etapu 227: zrzut okna w połowie listy
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_MSG_SHOT"))
		types.push_front(t)                  # AddAircraft → Attach — na początek listy
		names.push_front(_object_name(t))
	if msg:
		msg.queue_free()
	loading = false
	var st: Array = Skins.sticker_names(OaUi.game_dir)
	st.sort_custom(func(x, y): return String(x).to_lower() < String(y).to_lower())
	stickers = st
	_setup_viewer()
	open()
	if OS.has_environment("OA_GPS_TAB"):      # test: zakładka od startu (0–2), „2:1” — z zakładką miejsca
		var v := OS.get_environment("OA_GPS_TAB").split(":")
		tab = int(v[0])
		if v.size() > 1:
			stab = int(v[1])
			if stickers.size() > 0 and st_sel[stab] < 0:
				_select_sticker(stab, 0)

func _object_name(type: String) -> String:
	if OaExtAircraft.has(type):   # Etap 289 (E8) [rozszerzenie]
		return OaExtAircraft.display_name(type)
	# Game\Objects\AirCrafts\<typ>.object: MODL{…, NAME "@NNNN", …}; AfChunk::ReadString (0x10038850) zamienia
	# „@N” na tekst N tabeli [kod]
	var d := OaUi.read("Game/Objects/AirCrafts/%s.object" % type)
	var off := 8
	while off + 8 <= d.size():
		var id := d.slice(off, off + 4).get_string_from_ascii()
		var n := d.decode_u32(off + 4)
		if id == "NAME":
			var s := d.slice(off + 8, off + 8 + n).get_string_from_ascii()
			if s.begins_with("@"):
				return T(int(s.substr(1)), type)
			return s
		off += 8 + n
	return type

# Otwarcie okna (stan 0): SelectAircraft(playertype), SelectStickers [kod]
func open() -> void:
	visible = true
	tab = 0
	var pt := Controls.get_var("playertype", "")
	model_sel = 0
	for i in types.size():
		if String(types[i]).to_lower() == pt.to_lower():
			model_sel = i
	_ensure_visible_model()
	_select_model(model_sel)
	for k in 3:
		var v := Controls.get_var("playersticker%d" % (k + 1), "")
		st_sel[k] = -1
		for i in stickers.size():
			if String(stickers[i]).to_lower() == v.to_lower():
				st_sel[k] = i
		_apply_sticker(k)
	queue_redraw()

func type() -> String:
	return String(types[model_sel]) if model_sel >= 0 and model_sel < types.size() else "AcSpitfire"

func skin() -> String:
	return String(camos[camo_sel]) if camo_sel >= 0 and camo_sel < camos.size() else "Textures"

func _ensure_visible_model() -> void:
	# lista 115 px / wysokość wpisu — przewinięcie, by zaznaczenie było widać (GadListbox::Select 0x100714f0) [kod, Etap 123]
	var vis := int(115.0 / OaUi.font("typewriter").height)
	if model_sel < model_first:
		model_first = model_sel
	elif model_sel >= model_first + vis:
		model_first = model_sel - vis + 1

func _select_model(i: int) -> void:
	model_sel = i
	Controls.set_var("playertype", type())            # „sets playertype %s” (0x100a1f5c) [kod]
	var all: Array = Skins.skins_for(type())
	var c := []
	for s in all:
		if String(s).to_lower() != "textures":          # 0x1007979f: pominięcie „textures” [kod]
			c.append(s)
	c.sort_custom(func(a, b): return String(a).to_lower() < String(b).to_lower())
	camos = c
	camo_first = 0
	var ps := Controls.get_var("playerskin", "")
	camo_sel = -1
	for k in camos.size():
		if String(camos[k]).to_lower() == ps.to_lower():
			camo_sel = k
	if camo_sel < 0 and camos.size() > 0:
		camo_sel = 0
		Controls.set_var("playerskin", skin())       # „sets playerskin %s” z pierwszym [kod]
	stats = {}
	var row = _type_row(type())
	if row:
		stats = row.get("gui_bars", {})
	_show_aircraft()

static var _rows := {}

# typy z work/research/aircraft_types.json (GetVehicleStat 0x10001cb0 → gui_bars, docs/BINARIES.md) [kod]
func _type_row(t: String):
	if OaExtAircraft.has(t):   # Etap 289 (E8) [rozszerzenie]: paski z rejestru maszyn
		return {"gui_bars": OaExtAircraft.TYPES[t].get("stats", {})}
	if _rows.is_empty():
		var p := ProjectSettings.globalize_path("res://").path_join("../work/research/aircraft_types.json").simplify_path()
		if FileAccess.file_exists(p):
			var j = JSON.parse_string(FileAccess.get_file_as_string(p))
			if j is Dictionary:
				for r in j.get("aircraft", []):
					_rows[String(r.get("type", ""))] = r
	return _rows.get(t)

func _select_camo(i: int) -> void:
	camo_sel = i
	Controls.set_var("playerskin", skin())
	_show_aircraft()

func _select_sticker(k: int, i: int) -> void:
	st_sel[k] = i
	Controls.set_var("playersticker%d" % (k + 1), String(stickers[i]) if i >= 0 else "")
	_apply_sticker(k)

func _apply_sticker(k: int) -> void:
	if vp_model:
		Skins.apply_sticker(vp_model, type(), k, String(stickers[st_sel[k]]) if st_sel[k] >= 0 else "")

func play() -> void:
	visible = false
	if df:
		df.on_settings_closed(type())

func exit_to_menu() -> void:
	visible = false
	if game:
		game._to_campaign("main")

# ------------------------------------------------------------------ podgląd (GadScene)

func _setup_viewer() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(660, 180)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp_root = Node3D.new()
	vp.add_child(vp_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# GadScene::Render czyści tylko Z (ClearZ) — pod modelem tło okna 0xef000010 [kod]
	e.background_mode = Environment.BG_COLOR
	e.background_color = OaUi.cc_color(0xff000010)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.4
	env.environment = e
	vp_root.add_child(env)
	# światło Godota tylko dla siatek naklejek; model oświetla _pv_light_materials (CcLight punktowe, Etap 258)
	var l := DirectionalLight3D.new()
	l.light_energy = 1.0
	vp_root.add_child(l)
	l.look_at_from_position(Vector3.ZERO, Vector3.DOWN, Vector3.FORWARD)
	vp_cam = Camera3D.new()
	vp_cam.keep_aspect = Camera3D.KEEP_WIDTH
	vp_cam.fov = 90
	vp_cam.near = 0.02
	vp_cam.far = 2000
	vp_root.add_child(vp_cam)
	vp_cam.current = true

func _show_aircraft() -> void:
	if vp_root == null:
		return
	if not vp_root.is_inside_tree():
		_show_aircraft.call_deferred()
		return
	if vp_model:
		vp_model.queue_free()
		vp_model = null
	var p := "res://converted/aircraft/%s.glb" % type()
	if OaExtAircraft.has(type()):   # Etap 289 (E8): własny model Rozszerzonej [rozszerzenie]
		p = OaExtAircraft.model_path(type())
	if p == "" or not ResourceLoader.exists(p):
		return
	vp_model = (load(p) as PackedScene).instantiate()
	vp_root.add_child(vp_model)
	Skins.apply_skin(vp_model, type(), skin())
	var aabb := AABB()
	var first := true
	for mi in vp_model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	var c := aabb.get_center()
	var r := (aabb.size * 0.5).length()
	# AddObject 0x10071c31: kamera (0, 0, −1.05·|e|) − środek (układ gry, tu odbity Z), ShowAircraft: y + 0.2 [kod]
	vp_cam.position = Vector3(-c.x, -c.y + 0.2, 1.05 * r - c.z)
	vp_cam.look_at(Vector3.ZERO, Vector3.UP)
	props = []
	var one := vp_model.find_child("propeller", true, false)
	if one:
		props.append(one)
	else:
		for i in 4:
			var n := vp_model.find_child("propeller%d" % i, true, false)
			if n == null:
				break
			props.append(n)
	for pn in props:
		for k in ["prop1", "prop2", "prop3"]:
			var ch := (pn as Node).find_child(k, true, false)
			if ch is Node3D:
				(ch as Node3D).visible = k == "prop1"
	# Etap 289 (E8): śmigłowiec — w podglądzie łopaty wirników widoczne, tarcze rozmycia ukryte [rozszerzenie]
	for k in ["rotor2", "rotor_tail2", "rotor_b2"]:
		var rb := vp_model.find_child(k, true, false)
		if rb is Node3D:
			(rb as Node3D).visible = false
	for k in 3:
		_apply_sticker(k)
	_pv_light_materials()

# Etap 258: światło podglądu jak w Cc — CcLight (0x1007890c…0x10078962): włączone (+0x155), natężenie 1 (+0x148),
# zasięg 2 (+0x150), położenie (0, 1, 0) (+0x94), promień wewnętrzny 0 i kolor 1 z ResetMembers (Cc 0x10006250);
# +0x118 = 1/(zasięg − wewn.) liczy AddAffectingLights (Cc 0x10021410…0x10021422) [kod]. Oświetlenie wierzchołków
# wzorem CcLight::LitPoint i „1 − (1 − color1)(1 − color2·L)” — shader pokoju malowania (pr_vertex_light). Wcześniej
# port: światło kierunkowe Godota z otoczeniem 0.4 (dawny wniosek). Naklejki (osobne siatki) — materiał warstwy bez
# oświetlenia jak RenderLayerPolys (kolor warstwy, Etap 93 [kod]; R107, Etap 269).
var _pv_mats: Array = []
var _pv_shaders := {}

func _pv_light_materials() -> void:
	if vp_model == null:
		return
	var lp := PackedVector3Array([Vector3(0, 1, 0), Vector3(1e6, 1e6, 1e6), Vector3(1e6, 1e6, 1e6)])
	for mi in vp_model.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if String(m.name).begins_with("_oa_sticker") or m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var bm := m.get_active_material(i) as BaseMaterial3D
			if bm == null:
				continue
			var variant := ""
			if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS:
				variant = "OA_ALPHA"
			elif bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				variant = "OA_SCISSOR"
			var key := variant + ("/nocull" if bm.cull_mode == BaseMaterial3D.CULL_DISABLED else "")
			if not _pv_shaders.has(key):
				var code := FileAccess.get_file_as_string("res://shaders/pr_vertex_light.gdshader")
				if variant != "":
					code = code.replace("shader_type spatial;", "shader_type spatial;\n#define %s" % variant)
				if bm.cull_mode == BaseMaterial3D.CULL_DISABLED:
					code = code.replace("cull_back", "cull_disabled")
				var sh := Shader.new()
				sh.code = code
				_pv_shaders[key] = sh
			var sm := ShaderMaterial.new()
			sm.shader = _pv_shaders[key]
			sm.set_shader_parameter("tex", bm.albedo_texture)
			sm.set_shader_parameter("has_tex", bm.albedo_texture != null)
			var ac := bm.albedo_color
			sm.set_shader_parameter("base_color", Vector3(ac.r, ac.g, ac.b))
			sm.set_shader_parameter("c2", Vector3(ac.r, ac.g, ac.b))
			sm.set_shader_parameter("alpha_mul", ac.a)
			var c1 := Vector3(1.0, 1.0, 1.0)
			var ex = bm.get_meta("extras", {})
			if ex is Dictionary and ex.get("ccf_color1", null) is Array and (ex["ccf_color1"] as Array).size() == 3:
				var ca: Array = ex["ccf_color1"]
				c1 = Vector3(float(ca[0]), float(ca[1]), float(ca[2]))
			sm.set_shader_parameter("c1", c1)
			sm.set_shader_parameter("light_pos", lp)
			sm.set_shader_parameter("light_inner", 0.0)
			sm.set_shader_parameter("light_range", 2.0)
			sm.set_shader_parameter("light_att", 0.5)
			sm.set_shader_parameter("light_int", 1.0)
			m.set_surface_override_material(i, sm)
			_pv_mats.append(sm)

var _auto_t := 0.0

func _process(dt: float) -> void:
	if not visible:
		return
	if OS.has_environment("OA_GPS_AUTOPLAY"):   # test: Graj! po N s widoczności okna
		_auto_t += dt
		if _auto_t >= float(OS.get_environment("OA_GPS_AUTOPLAY")):
			_auto_t = -1e9
			play()
			return
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	rot_t += dt                                        # +0xd4 += dt·0.001·ms [kod]
	if vp_model:
		# Etap 228 (OQ 50) [kod]: macierz węzła z CcAxisRot +0xd0…+0xdc (Cc 0x1000eaec…): tryb +0xdc = 0 (konstruktor
		# 0x1002a720) → najpierw Z (+0xd8, 0x10002390), potem X (+0xd0, 0x10002290), potem Y (+0xd4, 0x10002310), każdy
		# mnożony z prawej (wektory wierszowe); RotX i RotZ obracają w kierunku −kąt, RotY +kąt (względem zwykłej
		# rotacji). Po odbiciu osi Z gry: Godot YXZ = (x, −y, −z) — kolejność Euler YXZ Godota to ta sama Z → X → Y.
		vp_model.basis = Basis.from_euler(Vector3(sin(rot_t * 0.7) * 0.3, -rot_t, -cos(rot_t * 0.8) * 0.3))
		for pn in props:
			if pn is Node3D:
				(pn as Node3D).rotate_object_local(Vector3.BACK, -10.0 * dt)
	queue_redraw()

# ------------------------------------------------------------------ rysowanie

func _draw() -> void:
	if not visible:
		return
	var xf := _xf()
	OaUi.base_xform = xf
	draw_set_transform_matrix(xf)
	_hit = {}
	var C := OaUi.af_window(self, pos(), W, H, 1, T(73, "Player settings"))
	var labels := [T(76, "Aircraft"), T(75, "Camouflages"), T(74, "Stickers")]
	var tabs := OaUi.af_tabs(self, C, labels, tab)
	for i in tabs.size():
		_hit["tab%d" % i] = tabs[i]
	var F := C + Vector2(0, 16)
	var f := OaUi.font("typewriter")
	match tab:
		0:
			f.draw_line(self, F + Vector2(15, 0), T(70, "Models"), Vector2(1, 0), Color.WHITE)
			_hit["models"] = OaUi.af_listbox(self, F + Vector2(10, 10), 150, 115, names, model_sel, model_first)
			f.draw_line(self, F + Vector2(195, 0), T(71, "Statistics"), Vector2(1, 0), Color.WHITE)
			var S := OaUi.af_window(self, F + Vector2(190, 10), 150, 115, 2)
			for i in 4:
				var ic := OaUi.tex("Graphics/Frontend/ModelInfo/" + STAT_ICONS[i])
				if ic:
					draw_texture(ic, S + Vector2(5, 24 * i + 12))
				var n := int(stats.get(STAT_KEYS[i], 0))
				for j in n:
					var b := OaUi.tex("Graphics/Frontend/ModelInfo/statsblock%d" % (j + 1))
					if b:
						draw_texture(b, S + Vector2(23 + 30 * j, 24 * i + 10))
		1:
			f.draw_line(self, F + Vector2(15, 0), T(75, "Camouflages"), Vector2(1, 0), Color.WHITE)
			_hit["camos"] = OaUi.af_listbox(self, F + Vector2(10, 10), 310, 115, camos, camo_sel, camo_first)
		2:
			f.draw_line(self, F + Vector2(15, 10), T(74, "Stickers"), Vector2(1, 0), Color.WHITE)
			var I := OaUi.af_window(self, F + Vector2(10, 20), 330, 105, 2)
			var st := OaUi.af_tabs(self, I, [T(79, "Wing top"), T(78, "Wing bottom"), T(77, "Tail")], stab)
			for i in st.size():
				_hit["stab%d" % i] = st[i]
			var G := I + Vector2(0, 16)
			_hit["stickers"] = OaUi.af_listbox(self, G + Vector2(50, 5), 100, 70, stickers, st_sel[stab], st_first[stab])
			if st_sel[stab] >= 0:
				var tx: Texture2D = Skins.sticker_texture(String(stickers[st_sel[stab]]))
				if tx:
					draw_texture(tx, G + Vector2(200, 5))
	# podgląd: GadScene styl 2 w (10, 160), obszar 330×90
	var P := OaUi.af_window(self, C + Vector2(10, 160), 330, 90, 2)
	if vp:
		draw_texture_rect(vp.get_texture(), Rect2(P, Vector2(330, 90)), false)
	var bp := C + Vector2(0, 260)
	_hit["play"] = OaUi.af_button(self, bp, 160, T(28, "Play!"), pressed == "play" and Rect2(bp, Vector2(160, 32)).has_point(mouse))
	var be := C + Vector2(150, 260)
	_hit["exit"] = OaUi.af_button(self, be, 210, T(72, "Exit to main menu"), pressed == "exit" and Rect2(be, Vector2(210, 32)).has_point(mouse))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	OaUi.base_xform = Transform2D.IDENTITY

# ------------------------------------------------------------------ wejście

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		mouse = _xf().affine_inverse() * e.position
	if e is InputEventMouseMotion and drag_list != "" and _hit.has(drag_list):
		_drag_select(drag_list, OaUi.dragbar_index(_hit[drag_list], mouse.y, _count_of(drag_list)))
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			if b.pressed:
				click(mouse)
			else:
				release(mouse)
		elif b.pressed and b.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_scroll_at(mouse, -1 if b.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
	accept_event()
	queue_redraw()

func click(p: Vector2) -> void:
	for k in ["play", "exit"]:
		if _hit.has(k) and Rect2(_hit[k]).has_point(p):
			pressed = k
			return
	for i in 3:
		if _hit.has("tab%d" % i) and Rect2(_hit["tab%d" % i]).has_point(p):
			tab = i
			return
		if _hit.has("stab%d" % i) and Rect2(_hit["stab%d" % i]).has_point(p):
			stab = i
			return
	for k in ["models", "camos", "stickers"]:
		if not _hit.has(k):
			continue
		var L: Dictionary = _hit[k]
		# pasek GadVertiDragbar (Etap 123) [kod]: strzałki ∓ 1 wpis zaznaczenia, tor → przeciąganie (Select z paska)
		if Rect2(L["up"]).has_point(p):
			_drag_select(k, _sel_of(k) - 1)
			return
		if Rect2(L["down"]).has_point(p):
			_drag_select(k, _sel_of(k) + 1)
			return
		if L.has("track") and Rect2(L["track"]).has_point(p):
			drag_list = k
			_drag_select(k, OaUi.dragbar_index(L, p.y, _count_of(k)))
			return
		for row in L["rows"]:
			if Rect2(row[1]).has_point(p):
				match k:
					"models": _select_model(int(row[0]))
					"camos": _select_camo(int(row[0]))
					"stickers": _select_sticker(stab, int(row[0]))
				return

var drag_list := ""

func _count_of(k: String) -> int:
	return {"models": names.size(), "camos": camos.size(), "stickers": stickers.size()}[k]

func _sel_of(k: String) -> int:
	match k:
		"models": return model_sel
		"camos": return camo_sel
	return st_sel[stab]

func _drag_select(k: String, i: int) -> void:
	var n := _count_of(k)
	if n <= 0:
		return
	i = clampi(i, 0, n - 1)
	var vis := int(_hit[k]["visible"])
	match k:
		"models":
			model_first = OaUi.list_first_for(i, model_first, vis)
			if i != model_sel: _select_model(i)
		"camos":
			camo_first = OaUi.list_first_for(i, camo_first, vis)
			if i != camo_sel: _select_camo(i)
		"stickers":
			st_first[stab] = OaUi.list_first_for(i, st_first[stab], vis)
			if i != st_sel[stab]: _select_sticker(stab, i)

func release(p: Vector2) -> void:
	drag_list = ""
	var k := pressed
	pressed = ""
	# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
	# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
	if k != "" and _hit.has(k):
		if k == "play":
			play()
		elif k == "exit":
			exit_to_menu()

# kółko nad listą: GadListbox::Input zdarzenie 9 (0x10070fe0) [kod, Etap 124] — bez zaznaczenia pierwszy wpis,
# inaczej następny / poprzedni (Select z przewinięciem); wcześniej port przewijał pierwszy wpis
func _scroll_at(p: Vector2, d: int) -> void:
	for k in ["models", "camos", "stickers"]:
		if _hit.has(k) and Rect2(_hit[k]["area"]).has_point(p):
			var s := _sel_of(k)
			_drag_select(k, 0 if s < 0 else s + d)

func _scroll(k: String, d: int) -> void:
	var L: Dictionary = _hit[k]
	var vis := int(L["visible"])
	match k:
		"models": model_first = clampi(model_first + d, 0, maxi(0, names.size() - vis))
		"camos": camo_first = clampi(camo_first + d, 0, maxi(0, camos.size() - vis))
		"stickers": st_first[stab] = clampi(st_first[stab] + d, 0, maxi(0, stickers.size() - vis))
