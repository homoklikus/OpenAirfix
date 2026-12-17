# Etap 301 (E10): ekran „Hangar” OpenAirfix Rozszerzonego — przegląd maszyn [rozszerzenie]
#
# Pkt 16 ustaleń (docs/E10_INTERFEJS_USTALENIA.md): wszystkie maszyny, którymi można grać (gry + Rozszerzonego):
# obracany model 3D (przeciąganie myszą obraca, kółko przybliża), nazwa, strona / kraj (NATY z .object), krótki opis
# (tekst własny), paski statystyk jak w oknie gracza (gui_bars z aircraft_types / OaExtAircraft), dostępne kamuflaże
# (klik — podgląd na modelu), „Leć w pojedynku” (ekran Pojedynek z tą maszyną). Modele z converted/ (lokalnie) albo
# własne modele Rozszerzonego; światło podglądu jak w oknie gracza (gui_player_settings._pv_light_materials).
extends OaMenuExt
class_name OaHangarExt

const Skins := preload("res://scripts/skins.gd")
const Settings := preload("res://scripts/gui_player_settings.gd")

# strona: 0 Alianci, 1 Oś, 2 Rozszerzony
const AC := [
	["AcSpitfire", 0, "Brytyjski myśliwiec o eliptycznych skrzydłach, symbol Bitwy o Anglię.", "British fighter with elliptical wings, symbol of the Battle of Britain."],
	["AcHurricane", 0, "Wytrzymały koń roboczy RAF-u — zestrzelił więcej maszyn niż Spitfire w 1940 r.", "Rugged RAF workhorse that downed more aircraft than the Spitfire in 1940."],
	["AcTyphoon", 0, "Ciężki myśliwiec szturmowy RAF-u, groźny dla celów naziemnych.", "Heavy RAF fighter-bomber, deadly against ground targets."],
	["AcMustang", 0, "Amerykański myśliwiec dalekiego zasięgu eskortujący bombowce nad Rzeszą.", "American long-range fighter that escorted bombers over Germany."],
	["AcHellcat", 0, "Pokładowy myśliwiec US Navy, pogromca japońskich Zero.", "US Navy carrier fighter, the bane of the Japanese Zero."],
	["AcDauntless", 0, "Pokładowy bombowiec nurkujący US Navy.", "US Navy carrier-based dive bomber."],
	["AcBlackWidow", 0, "Dwusilnikowy amerykański nocny myśliwiec z radarem.", "Twin-engine American night fighter with radar."],
	["AcBf109", 1, "Podstawowy myśliwiec Luftwaffe przez całą wojnę.", "The Luftwaffe's main fighter throughout the war."],
	["AcFw190", 1, "Szybki i mocno uzbrojony myśliwiec Luftwaffe.", "Fast, heavily armed Luftwaffe fighter."],
	["AcStuka", 1, "Niemiecki bombowiec nurkujący ze słynną syreną.", "German dive bomber with its famous siren."],
	["AcMe262", 1, "Pierwszy bojowy myśliwiec odrzutowy świata.", "The world's first operational jet fighter."],
	["AcKomet", 1, "Myśliwiec rakietowy — bardzo szybki, ale z paliwem na kilka minut.", "Rocket-powered interceptor: very fast, fuel for only minutes."],
	["AcFiatG50", 1, "Włoski myśliwiec Regia Aeronautica.", "Italian fighter of the Regia Aeronautica."],
	["AcZero", 1, "Zwrotny japoński myśliwiec pokładowy, główna maszyna nad Pearl Harbor.", "Agile Japanese carrier fighter, the main aircraft over Pearl Harbor."],
	["AcHoverfly", 2, "Pierwszy seryjny śmigłowiec — Sikorsky R-4. Zawis, lot w każdą stronę.", "The first production helicopter, the Sikorsky R-4. Hover and fly in any direction."],
	["AcKolibri", 2, "Niemiecki śmigłowiec z dwoma przeplatającymi się wirnikami.", "German helicopter with two intermeshing rotors."],
	["AcF16", 2, "Współczesny odrzutowiec w polskich barwach — najszybsza maszyna w grze.", "Modern jet in Polish markings — the fastest aircraft in the game."],
]
const SIDES := [["Alianci", "Allies"], ["Oś", "Axis"], ["Rozszerzony", "Extended"]]
const NATY := {"raf": ["Wielka Brytania (RAF)", "United Kingdom (RAF)"], "usaaf": ["USA (USAAF)", "USA (USAAF)"],
	"usaf": ["USA (USAAF)", "USA (USAAF)"], "usn": ["USA (US Navy)", "USA (US Navy)"], "lw": ["Niemcy (Luftwaffe)", "Germany (Luftwaffe)"],
	"luftwaffe": ["Niemcy (Luftwaffe)", "Germany (Luftwaffe)"], "ra": ["Włochy (Regia Aeronautica)", "Italy (Regia Aeronautica)"],
	"ijn": ["Japonia", "Japan"], "japan": ["Japonia", "Japan"]}
const EXT_NAT := {"AcHoverfly": ["USA", "USA"], "AcKolibri": ["Niemcy", "Germany"], "AcF16": ["Polska", "Poland"]}
const STATS := [["speed", "Prędkość", "Speed"], ["control", "Sterowność", "Handling"], ["fuel", "Paliwo", "Fuel"], ["armour", "Pancerz", "Armour"]]

var sel := 0
var skin_sel := 0
var skins: Array = []
var _zones: Array = []
var _hz := -1
var vp: SubViewport
var vp_root: Node3D
var vp_cam: Camera3D
var model: Node3D
var props: Array = []
var yaw := 0.6
var pitch := -0.25
var zoom := 1.0
var _drag := false
var _auto := true
var _light_helper = null
var _rows := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_common()
	vp = SubViewport.new()
	vp.size = Vector2i(1200, 700)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp_root = Node3D.new()
	vp.add_child(vp_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color.WHITE
	e.ambient_light_energy = 0.45
	env.environment = e
	vp_root.add_child(env)
	var l := DirectionalLight3D.new()
	l.light_energy = 1.1
	vp_root.add_child(l)
	l.look_at_from_position(Vector3.ZERO, Vector3(-0.4, -1, -0.5), Vector3.FORWARD)
	vp_cam = Camera3D.new()
	vp_cam.fov = 32
	vp_cam.near = 0.005
	vp_cam.far = 200
	vp_root.add_child(vp_cam)
	vp_cam.current = true

func _icon_path(name: String) -> String:
	if name == "back":
		return "M15 5l-7 7 7 7"
	return String(ICON.get(name, ""))

func open(t := "") -> void:
	if t != "":
		for i in AC.size():
			if AC[i][0] == t:
				sel = i
	_show()
	queue_redraw()

func _type() -> String:
	return String(AC[sel][0])

func _name(t: String) -> String:
	if OaExtAircraft.has(t):
		return OaExtAircraft.display_name(t)
	return String(fe.call("_ac_name", t)) if fe else t.trim_prefix("Ac")

func _naty(t: String) -> String:
	if EXT_NAT.has(t):
		return L(EXT_NAT[t][0], EXT_NAT[t][1])
	var d := OaUi.read("Game/Objects/AirCrafts/%s.object" % t)
	var off := 8
	while off + 8 <= d.size():
		var id := d.slice(off, off + 4).get_string_from_ascii()
		var n := d.decode_u32(off + 4)
		if id == "NATY":
			var k := d.slice(off + 8, off + 8 + n).get_string_from_ascii().strip_edges().to_lower()
			return L(NATY[k][0], NATY[k][1]) if NATY.has(k) else k.to_upper()
		off += 8 + n
	return ""

func _ac_stats(t: String) -> Dictionary:
	if OaExtAircraft.has(t):
		return OaExtAircraft.TYPES[t].get("stats", {})
	if _rows.is_empty():
		var p := ProjectSettings.globalize_path("res://").path_join("../work/research/aircraft_types.json").simplify_path()
		if FileAccess.file_exists(p):
			var j = JSON.parse_string(FileAccess.get_file_as_string(p))
			if j is Dictionary:
				for r in j.get("aircraft", []):
					_rows[String(r.get("type", ""))] = r.get("gui_bars", {})
	return _rows.get(t, {})

func _show(keep_skin := false) -> void:
	if model:
		model.queue_free()
		model = null
	var t := _type()
	var all: Array = Skins.skins_for(t)
	skins = all.filter(func(s): return String(s).to_lower() != "textures")
	skins.sort_custom(func(a, b): return String(a).to_lower() < String(b).to_lower())
	if not keep_skin or skin_sel >= skins.size():
		skin_sel = 0
	var p := OaExtAircraft.model_path(t) if OaExtAircraft.has(t) else "res://converted/aircraft/%s.glb" % t
	if p == "" or not ResourceLoader.exists(p):
		return
	model = (load(p) as PackedScene).instantiate()
	vp_root.add_child(model)
	_apply_skin()
	props = []
	var one := model.find_child("propeller", true, false)
	if one:
		props.append(one)
	else:
		for i in 4:
			var n := model.find_child("propeller%d" % i, true, false)
			if n == null:
				break
			props.append(n)
	for pn in props:
		for k in ["prop1", "prop2", "prop3"]:
			var ch := (pn as Node).find_child(k, true, false)
			if ch is Node3D:
				(ch as Node3D).visible = k == "prop1"
	for k in ["rotor2", "rotor_tail2", "rotor_b2"]:
		var rb := model.find_child(k, true, false)
		if rb is Node3D:
			(rb as Node3D).visible = false
	# rozmiar: kamera w odległości zależnej od promienia modelu
	var aabb := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name).begins_with("_oa_sticker") or (mi as MeshInstance3D).mesh == null or not (mi as MeshInstance3D).is_visible_in_tree():
			continue
		var b: AABB = (model.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		aabb = b if first else aabb.merge(b)
		first = false
	model.set_meta("c", aabb.get_center())
	model.set_meta("r", maxf(0.001, (aabb.size * 0.5).length()))
	_place()

func _apply_skin() -> void:
	if model == null:
		return
	Skins.apply_skin(model, _type(), String(skins[skin_sel]) if skin_sel < skins.size() else "Textures")
	if not OaExtAircraft.has(_type()):
		if _light_helper == null:
			_light_helper = Settings.new()
		_light_helper.vp_model = model
		_light_helper._pv_mats = []
		_light_helper._pv_light_materials()

func _place() -> void:
	if model == null:
		return
	var c: Vector3 = model.get_meta("c")
	var r: float = model.get_meta("r")
	model.basis = Basis.from_euler(Vector3(pitch, yaw, 0))
	model.position = -(model.basis * c)
	vp_cam.position = Vector3(0, 0, r / tan(deg_to_rad(vp_cam.fov * 0.5)) * 0.78 * zoom)
	vp_cam.look_at(Vector3.ZERO, Vector3.UP)

func _process(dt: float) -> void:
	var par := get_parent() as Control
	if par and size != par.size:
		position = Vector2.ZERO
		size = par.size
	# Etap 312: podgląd 3D renderowany tylko przy widocznym oknie (ukryte okno wyboru maszyny w pojedynku
	# renderowało model co klatkę i obniżało płynność lotu)
	var vis := is_visible_in_tree()
	var mode := SubViewport.UPDATE_ALWAYS if vis else SubViewport.UPDATE_DISABLED
	if vp and vp.render_target_update_mode != mode:
		vp.render_target_update_mode = mode
	if not visible:
		return
	if _auto and not _drag:
		yaw += dt * 0.35
	_place()
	for pn in props:
		if pn is Node3D:
			(pn as Node3D).rotate_object_local(Vector3.BACK, -10.0 * dt)
	queue_redraw()

# ------------------------------------------------------------------ rysowanie

func _z(r: Rect2, act: String, arg = null) -> void:
	_zones.append([r, act, arg])

func _hot(act: String, arg = null) -> bool:
	return _hz >= 0 and _hz < _zones.size() and _zones[_hz][1] == act and _zones[_hz][2] == arg

func _btn(r: Rect2, label: String, act: String, red := false, px := 24, icon := "") -> void:
	_z(r, act)
	var hot := _hot(act)
	if red:
		_vgrad(_rect_pts(r), Color("d14334") if hot else Color("c3362a"), Color("7c160f"))
		draw_rect(r, Color("e1685b"), false, maxf(1.0, 2 * _s))
	else:
		_vgrad(_rect_pts(r), Color("6a7650") if hot else Color("2b3122"), Color("2b3122"))
		draw_rect(r, Color("e3c97e") if hot else Color("6f7852"), false, maxf(1.0, 2 * _s))
	var f := f_osw_b if red else f_osw
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(px)).x
	var iw := (fs(px) + 10 * _s) if icon != "" else 0.0
	var x0 := r.position.x + (r.size.x - tw - iw) * 0.5
	if icon != "":
		_draw_icon(icon, Vector2(x0 + fs(px) * 0.5, r.get_center().y), fs(px), Color("fff3e0") if red else Color("ece0bb"), icon == "play", 2.2)
	_text(f, Vector2(x0 + iw, r.get_center().y + fs(px) * 0.36), label, fs(px), Color("fff3e0") if red else Color("ece0bb"))

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.6))
	_draw_top()
	_draw_list()
	_draw_stage()
	_draw_info()
	_draw_keys()

func _draw_top() -> void:
	var r := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.end.y), Vector2(size.x, r.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	_btn(R(36, 26, 236, 52), L("Menu główne", "Main menu"), "back", false, 22, "back")
	_draw_icon("hangar", P(326, 52), fs(58), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(372, 66), "Hangar", fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(580, 64), L("Przegląd maszyn, którymi można latać", "All the aircraft you can fly"), fs(18), Color("d2c8a6"))
	_text(f_bar_b, P(1880, 59) - Vector2(f_bar_b.get_string_size(L("%d maszyn", "%d aircraft") % AC.size(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x, 0), L("%d maszyn", "%d aircraft") % AC.size(), fs(18), Color("e3dabd"))

func _draw_list() -> void:
	var pr := R(40, 136, 400, 838)
	_shadow(pr, 10)
	_metal(pr)
	var y := 150.0
	var last := -1
	for i in AC.size():
		var sd := int(AC[i][1])
		if sd != last:
			last = sd
			_text(f_bar_b, P(62, y + 22), L(SIDES[sd][0], SIDES[sd][1]).to_upper(), fs(14), Color("e3c97e"))
			draw_line(P(62, y + 30), P(418, y + 30), Color("6e7454"), maxf(1.0, _s))
			y += 36
		var r := R(52, y, 376, 40)
		_z(r, "pick", i)
		var on := sel == i
		if on:
			draw_rect(r, Color(0.89, 0.79, 0.49, 0.25))
			draw_rect(r, Color("e3c97e"), false, maxf(1.0, 2 * _s))
		elif _hot("pick", i):
			draw_rect(r, Color(1, 1, 1, 0.08))
		_text(f_bar_b if on else f_bar, r.position + Vector2(14, 27) * _s, _clip(f_bar_b, _name(String(AC[i][0])), fs(17), 350 * _s), fs(17), Color("fff3d0") if on else C_CREAM)
		y += 42

func _draw_stage() -> void:
	var r := R(464, 136, 900, 560)
	# „stół” pod modelem
	# tło sceny: ciemne „studio” z jaśniejszą plamą światła pod modelem
	_vgrad(_rect_pts(r), Color("3a4230"), Color("15180f"))
	var c := r.get_center() + Vector2(0, r.size.y * 0.22)
	for k in 24:
		var rr := r.size.x * (0.40 - k * 0.015)
		draw_set_transform(c, 0.0, Vector2(1.0, 0.32))
		draw_circle(Vector2.ZERO, rr, Color(0.85, 0.8, 0.6, 0.012))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(r, Color("6e7454"), false, maxf(1.0, 2 * _s))
	var tex := vp.get_texture()
	var want := Vector2i(int(r.size.x), int(r.size.y))
	if vp.size != want and want.x > 16:
		vp.size = want
	if tex:
		draw_texture_rect(tex, r, false)
	_z(r, "stage")
	_text(f_bar, r.position + Vector2(16, 540) * _s, L("Przeciągnij — obrót · kółko — przybliżenie", "Drag to rotate · wheel to zoom"), fs(14), Color("c8bf9f"))
	# kamuflaże
	var y := 716.0
	_text(f_bar_b, P(464, y + 18), L("KAMUFLAŻE", "CAMOUFLAGES") + "  (%d)" % skins.size(), fs(14), Color("e3c97e"))
	var x := 464.0
	y += 30
	if skins.is_empty():
		_text(f_bar, P(464, y + 24), L("Kamuflaż podstawowy", "Default paint scheme"), fs(16), C_CREAM)
	for i in skins.size():
		var label := String(skins[i]).replace("_", " ")
		var w := f_bar_b.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 30
		if x + w > 1364:
			x = 464.0
			y += 44
		if y > 940:
			break
		var cr := R(x, y, w, 36)
		_z(cr, "skin", i)
		var on := skin_sel == i
		draw_rect(cr, Color("4a5436") if on else (Color(1, 1, 1, 0.1) if _hot("skin", i) else Color(0, 0, 0, 0.3)))
		draw_rect(cr, Color("e3c97e") if on else Color("6e7454"), false, maxf(1.0, 2 * _s))
		_text(f_bar_b, cr.position + Vector2(15, 24) * _s, label, fs(15), Color("fff3d0") if on else C_CREAM)
		x += w + 10

func _draw_info() -> void:
	var r := R(1388, 136, 492, 838)
	_shadow(r, 10)
	_paper(r)
	for v in [Vector2(10, 10), Vector2(477, 10), Vector2(10, 823), Vector2(477, 823)]:
		_rivet(P(1393 + v.x, 141 + v.y))
	var t := _type()
	var sd := int(AC[sel][1])
	_text(f_bar_b, P(1416, 182), L(SIDES[sd][0], SIDES[sd][1]).to_upper() + "  ·  " + _naty(t), fs(14), Color("6a6248"))
	var nl := _wrap2(f_osw_b, _name(t), fs(36), 440 * _s)
	var y := 226.0
	for l in nl:
		_italic(f_osw_b, P(1416, y), l, fs(36), C_RED)
		y += 42
	y += 6
	for l in _wrap2(f_bar, L(AC[sel][2], AC[sel][3]), fs(17), 440 * _s):
		_text(f_bar, P(1416, y), l, fs(17), C_INK)
		y += 25
	y += 24
	_text(f_bar_b, P(1416, y), L("OSIĄGI", "PERFORMANCE"), fs(14), Color("6a6248"))
	y += 16
	var st := _ac_stats(t)
	for s in STATS:
		var v := clampi(int(st.get(s[0], 0)), 0, 4)
		_text(f_bar_b, P(1416, y + 26), L(s[1], s[2]), fs(17), C_INK)
		for j in 4:
			var br := R(1560 + j * 74, y + 10, 66, 22)
			draw_rect(br, C_GREEN if j < v else Color(0.35, 0.3, 0.2, 0.18))
			draw_rect(br, Color("8f825f"), false, maxf(1.0, _s))
		y += 40
	if OaExtAircraft.is_heli(t):
		y += 10
		_text(f_bar, P(1416, y + 20), L("Śmigłowiec: zawis i lot w bok.", "Helicopter: hover and sideways flight."), fs(15), C_GREEN)
	_btn(R(1416, 874, 436, 76), L("Leć w pojedynku", "Fly in a dogfight"), "fly", true, 28, "play")

func _wrap2(f: Font, s: String, px: int, w: float) -> Array:
	var out := []
	var line := ""
	for word in s.split(" ", false):
		var tt := word if line == "" else line + " " + word
		if f.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w and line != "":
			out.append(line)
			line = word
		else:
			line = tt
	if line != "":
		out.append(line)
	return out

func _draw_keys() -> void:
	var r := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	for k in [["↑ ↓", L("maszyna", "aircraft")], ["← →", L("kamuflaż", "camouflage")], ["Enter", L("leć w pojedynku", "fly in a dogfight")], ["Esc", L("powrót do menu", "back to menu")]]:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	for i in range(_zones.size() - 1, -1, -1):
		if (_zones[i][0] as Rect2).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if _drag:
			yaw += e.relative.x * 0.01
			pitch = clampf(pitch + e.relative.y * 0.01, -1.3, 1.3)
		var h := _zone_at(e.position)
		if h != _hz:
			_hz = h
			queue_redraw()
		accept_event()
	elif e is InputEventMouseButton:
		accept_event()
		if e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			_drag = false
			return
		if not e.pressed:
			return
		var h := _zone_at(e.position)
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if h >= 0 and _zones[h][1] == "stage":
				zoom = clampf(zoom * (0.9 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1), 0.45, 2.0)
			else:
				act("pick", clampi(sel + (-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1), 0, AC.size() - 1))
		elif e.button_index == MOUSE_BUTTON_LEFT and h >= 0:
			if _zones[h][1] == "stage":
				_drag = true
				_auto = false
			else:
				act(String(_zones[h][1]), _zones[h][2])
		queue_redraw()

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	var handled := true
	if e.is_action_pressed("ui_cancel"):
		act("back")
	elif e.is_action_pressed("ui_accept"):
		act("fly")
	elif e.is_action_pressed("ui_up"):
		act("pick", maxi(0, sel - 1))
	elif e.is_action_pressed("ui_down"):
		act("pick", mini(AC.size() - 1, sel + 1))
	elif e.is_action_pressed("ui_left") and skins.size() > 0:
		act("skin", posmod(skin_sel - 1, skins.size()))
	elif e.is_action_pressed("ui_right") and skins.size() > 0:
		act("skin", posmod(skin_sel + 1, skins.size()))
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()

func act(a: String, arg = null) -> void:
	match a:
		"back":
			if fe:
				fe.set("screen", "main")
		"pick":
			if int(arg) != sel:
				sel = int(arg)
				_auto = true
				zoom = 1.0
				_show()
		"skin":
			# model od nowa: kamuflaż podmienia tylko część tekstur (np. PolishAF — same insygnia), więc nadpisania
			# z poprzedniego kamuflażu nie mogą zostać
			skin_sel = int(arg)
			_show(true)
		"fly":
			if fe == null:
				return
			var acs: Array = fe.get("DF_AIRCRAFT")
			var i := acs.find(_type())
			if i >= 0:
				fe.get("df")["ac"] = i
			if skin_sel < skins.size():
				Controls.set_var("playerskin", String(skins[skin_sel]))
			Controls.set_var("playertype", _type())
			fe.call("_open_dogfight_ext")
	queue_redraw()

func _exit_tree() -> void:
	if _light_helper:
		_light_helper.free()
		_light_helper = null
