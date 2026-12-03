# OpenAirfix — pokój malowania (Paint Room, Etap 76), docs/PAINTROOM.md.
#
# Odtworzone z Dogfighter.exe [kod]:
# - pokój (0x418d3a…0x418f59): tło paintroom1…12 (12 kafli jak inne ekrany), panel naklejek (0x4206f0), panel
#   podglądu (0x41ac20), przycisk wyjścia (prostokąt 503,404 94×45, obraz pr_exit w 483,401) i okno
#   „Exit Paint Room?” (PrExit, tekst 771, „Quit”);
# - panel naklejek (0x4206f0): płótno id 0x12 (188,35 256×256) — naklejka 64×64 powiększona 4×, pod nią tekstura
#   greysquares; podgląd 64×64 w (53,31) (Render 0x421740); przyciski z prostokątami, obrazami wciśnięcia
#   (pieces) i podpowiedziami 750–770 (tabela niżej); paleta id 0x13 (0x422060): 8×8 pól po 10×8 px w (508,184);
#   maski pędzla 16×16: promień < 2 i < 4 (0x4207…);
# - narzędzia: okrąg (0x41fed0) — elipsa o środku w punkcie wciśnięcia i półosiach |dx|, |dy| (z Shiftem koło
#   o promieniu max), łamana co 0.1 rad; kwadrat (0x41f6d0) — 4 odcinki; ustawienia pod PPM: rozmiar pędzla
#   Mały / Średni / Duży (teksty 241–244, okna PrPaint*Tool), wypełnianie — „No settings for this tool”;
# - zapis: User\Save\Stickers\%s.tga (64×64, 32 bity, TGA 2.0 jak naklejki gry), domyślna nazwa „MySticker”,
#   znaki [A-Za-z0-9_ ], pusty obraz nie jest zapisywany (tekst 250); wczytanie z tego katalogu (tekst 252 przy błędzie);
# - panel podglądu (0x41ac20): okno kamery (186,335 260×114) w osobnym świecie z trzema światłami, przyciski
#   widoku (id 14), modelu (id 2, lista Game\Objects\AirCrafts\*.object) i kamuflażu (id 3, katalogi modelu),
#   klawisze PgUp/PgDn/Home/End (id 5/4/7/6).
# Pokój nie zmienia ustawień gracza (playerskin / playersticker — wybiera się je w ustawieniach gracza gry
# wieloosobowej, GuiStickerSetup w AfEngine) [kod: brak odwołań do tych zmiennych w Dogfighter.exe].
# Etap 77 (docs/PAINTROOM.md): odcinek jak 0x41d3a0 (obcinanie, krok po osi dłuższej, maska 16×16, pojedynczy
# piksel bez maski), pędzel/gumka co klatkę, rozmiary domyślne 0, Shift wg 0x41f6d0/0x41fed0, podpowiedź po 1 s,
# klawisze i kamera podglądu wg 0x41bb00/0x41b4c0, nazwa modelu (0x41b3c0), śmigła (0x41a3c1) [kod].
# Projekt własny: zapis do user://Stickers (plików gry nie zmieniamy). Przybliżenia: punkt kamery w widoku
# miejsca (pole +0x70 węzła nieodczytane).
extends Control

const Skins := preload("res://scripts/skins.gd")
const CFG := "user://openairfix.cfg"
const PR := "Graphics/Frontend/PaintRoom/"
const CANVAS := Rect2(188, 35, 256, 256)
const PREVIEW := Vector2(53, 31)
const PALETTE := Rect2(508, 184, 80, 64)
const VIEW := Rect2(186, 335, 260, 114)

# id → [prostokąt, [[obraz, x, y, tryb]…], tekst podpowiedzi, zapas] (tryb 2 — wciśnięty, 4 — wybrany) [kod]
const BUTTONS := {
	"undo": [Rect2(503, 106, 46, 48), [["pr_undo", 485, 98, 2]], 750, "Undo last change."],
	"clear": [Rect2(549, 106, 46, 48), [["pr_clear", 534, 98, 2]], 751, "Clear image."],
	"pen": [Rect2(501, 32, 33, 33), [["pr_tool_1_pen", 485, 17, 4]], 752, "Pen tool."],
	"line": [Rect2(534, 32, 33, 33), [["pr_tool_2_line", 518, 17, 4]], 753, "Line tool."],
	"fill": [Rect2(567, 32, 33, 33), [["pr_tool_3_fill", 548, 17, 4]], 754, "Fill tool."],
	"eraser": [Rect2(501, 65, 33, 33), [["pr_tool_4_zoom", 485, 41, 4]], 755, "Eraser tool."],
	"circle": [Rect2(534, 65, 33, 33), [["pr_tool_5_circle", 518, 41, 4]], 756, "Circle tool."],
	"square": [Rect2(567, 65, 33, 33), [["pr_tool_6_square", 548, 41, 4]], 757, "Square tool."],
	"place": [Rect2(38, 290, 46, 32), [["pr_place", 20, 276, 2]], 758, "Place sticker on current slot."],
	"fetch": [Rect2(84, 290, 46, 32), [["pr_edit", 67, 276, 2]], 759, "Fetch sticker from current slot."],
	"delete": [Rect2(38, 322, 46, 32), [["pr_delete", 20, 303, 2]], 760, "Remove sticker from current slot."],
	"view": [Rect2(84, 322, 46, 32), [["pr_view", 67, 303, 2]], 761, "View current slot."],
	"load": [Rect2(503, 282, 94, 45), [["pr_load", 483, 279, 2]], 762, "Load sticker."],
	"save": [Rect2(503, 327, 94, 45), [["pr_save", 483, 326, 2]], 763, "Save current sticker."],
	"slot0": [Rect2(36, 124, 33, 34), [["pr_slot_1", 11, 111, 4], ["pr_light_1", 49, 195, 4]], 764, "Sticker slot: Wing top."],
	"slot1": [Rect2(69, 124, 33, 34), [["pr_slot_2", 46, 111, 4], ["pr_light_2", 77, 195, 4]], 765, "Sticker slot: Wing bot."],
	"slot2": [Rect2(102, 124, 33, 34), [["pr_slot_3", 74, 111, 4], ["pr_light_3", 78, 251, 4]], 766, "Sticker slot: Tail."],
	"camo": [Rect2(84, 419, 46, 32), [["pr_camo", 67, 407, 2]], 767, "Change camoflauge."],
	"model": [Rect2(38, 419, 46, 32), [["pr_model", 20, 407, 2]], 768, "Change aircraft."],
	"exit": [Rect2(503, 404, 94, 45), [["pr_exit", 483, 401, 2]], -1, ""],
}
const TOOLS := ["pen", "line", "fill", "eraser", "circle", "square"]
# Klawisze przycisków (FUN_00417f80(klawisz DIK, 1, 2) po utworzeniu przycisku 0x418a80): wciśnięcie → stan 1,
# puszczenie → stan 2 i akcja [kod: 0x418eb8 (wyjście), 0x41af0b…0x41b152 (podgląd), 0x420803…0x4213ba (naklejki)];
# zgodne z readme.txt 1.2. PgUp/PgDn/Home/End (id 5/4/7/6) — _step_model / _step_camo.
const KEYS := {
	KEY_ESCAPE: "exit", KEY_V: "view", KEY_M: "model", KEY_C: "camo", KEY_Z: "undo", KEY_BACKSPACE: "clear",
	KEY_F1: "pen", KEY_F2: "line", KEY_F3: "fill", KEY_F4: "eraser", KEY_F5: "circle", KEY_F6: "square",
	KEY_P: "place", KEY_E: "fetch", KEY_D: "delete", KEY_L: "load", KEY_S: "save",
	KEY_1: "slot0", KEY_2: "slot1", KEY_3: "slot2",
}
var key_pressed := ""        # przycisk trzymany klawiszem (obraz wciśnięcia do puszczenia)
# paleta (0x422060): kolumna = kolor bazowy, wiersz = odcień [kod: indeks pola = wiersz + kolumna·8 — PAINTROOM.md]
const BASE := [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(0, 1, 1), Color(1, 1, 0), Color(1, 0.502, 0),
	Color(1, 0, 0.784), Color(0.498, 0.498, 0.498)]

var game_dir := ""
var language := "Polski"
var texts := {}
var mouse := Vector2(-1, -1)
var pressed := ""          # przycisk trzymany LPM
var tool := "pen"
var sizes := {"pen": 0, "line": 0, "square": 0, "circle": 0, "eraser": 0}   # 0 mały, 1 średni, 2 duży; konstruktory narzędzi: 0 [kod]
var color := Color(1, 0, 0)
var palette: Array[Color] = []
var slot := 0
var canvas := Image.create(64, 64, false, Image.FORMAT_RGBA8)
var canvas_tex: ImageTexture
var undo_img: Image = null
var drawing := false        # LPM wciśnięty na płótnie
var drag_start := Vector2.ZERO
var drag_prev := Vector2.ZERO
var masks: Array = []       # [PackedByteArray 16×16] dla rozmiaru 1 i 2
var tip_time := 0.0         # czas bez ruchu myszy (podpowiedź po 1 s)
var drag_base: Image = null
var shift := false
var slots: Array = [null, null, null]   # Image naklejki na miejscu
var window := ""            # "" | exit | settings | camo | model | load | save | message
var win_items: Array = []
var win_sel := 0
var win_text := ""
var message := ""
var edit: LineEdit
var types: Array = []
var type := "AcSpitfire"
var skin := "Textures"

var vp: SubViewport
var vp_root: Node3D
var pr_lights: Array = []
var vp_model: Node3D
var vp_cam: Camera3D
var cam_pos := Vector3.ZERO      # kamera podglądu (+0x94), układ Godota
var cam_yaw := 0.0               # +0xd0
var cam_pitch := 0.0             # +0xd4
var model_rot := 0.0             # obrót modelu wokół Y (tryb swobodny)
var model_center := Vector3.ZERO # środek prostopadłościanu modelu
var model_extent := Vector3.ONE  # połowy wymiarów
var props: Array = []            # węzły propeller / propeller0…3
var view_slot := false           # +0x130

func _ready() -> void:
	add_child(preload("res://scripts/side_fill.gd").new())   # Etap 279 (E2): pasy boczne na ekranach szerszych niż 4:3 [rozszerzenie]
	if OS.has_environment("OA_KEYS") and not Engine.has_meta("oa_key_feeder"):   # testy przepływu (tests/key_feeder.gd)
		Engine.set_meta("oa_key_feeder", true)
		get_tree().root.add_child.call_deferred(load("res://tests/key_feeder.gd").new())
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		game_dir = String(cfg.get_value("gra", "katalog", ""))
		language = String(cfg.get_value("gra", "jezyk", language))
	for a in Array(OS.get_cmdline_user_args()):
		if a.begins_with("--game="): game_dir = a.substr(7)
	OaUi.setup(game_dir, language)
	Controls.load_all(game_dir)
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	for p in ["res://converted/texts/loc_%s.json" % language, root.path_join("work/texts/loc_%s.json" % language)]:
		var path: String = ProjectSettings.globalize_path(p) if p.begins_with("res://") else p
		if FileAccess.file_exists(path):
			var t = JSON.parse_string(FileAccess.get_file_as_string(path))
			if t is Dictionary:
				texts = t.get("text", {})
				break
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	_build_palette()
	color = palette[0]   # kolor startowy = pole 0 (zrzut z Wine: pasek (57, 0, 0) = 0.25·czerwony) [pomiar]
	# maski pędzla (0x421459…0x4214da): m[(r+8)·16 + (c+8)] = √(c²+r²) < 2 lub < 4 [kod]
	for lim in [2.0, 4.0]:
		var m := PackedByteArray()
		m.resize(256)
		for r in range(-8, 8):
			for c in range(-8, 8):
				m[(r + 8) * 16 + (c + 8)] = 1 if sqrt(float(c * c + r * r)) < lim else 0
		masks.append(m)
	canvas.fill(Color(0, 0, 0, 0))
	canvas_tex = ImageTexture.create_from_image(canvas)
	edit = LineEdit.new()
	edit.visible = false
	edit.max_length = 31
	edit.text_changed.connect(func(s): win_text = _filter_name(s); queue_redraw())
	edit.text_submitted.connect(func(_s): _win_ok())
	OaUi.gad_text_edit(edit)   # Etap 226 (R64): GadTextEdit::Input
	add_child(edit)
	types = _aircraft_types()
	# Etap 169: pokój malowania nie czyta „playertype” (odwołania tylko w odprawie, 0x403de7…0x404425) [kod]; start =
	# czoło listy modeli (_aircraft_types) — zrzut z Wine: Typhoon przy `sets playertype "AcHurricane"` w user.ini [pomiar]
	type = types[0] if types.size() > 0 else "AcSpitfire"
	if OS.has_environment("OA_PR_TYPE") and OS.get_environment("OA_PR_TYPE") in types:   # test: model od startu
		type = OS.get_environment("OA_PR_TYPE")
	_setup_viewer()
	# Etap 292: test ekranu (OA_KEYS / OA_SHOTS jak w frontend.gd i house_editor.gd — tests/key_feeder.gd)
	if (OS.has_environment("OA_KEYS") or OS.has_environment("OA_SHOTS")) and not Engine.has_meta("oa_key_feeder"):
		Engine.set_meta("oa_key_feeder", true)
		get_tree().root.add_child.call_deferred(load("res://tests/key_feeder.gd").new())
	if OS.has_environment("OA_PR_TEST"):
		_self_test.call_deferred()
	if OS.has_environment("OA_PR_WINDOW"):   # test: okno otwarte od startu (camo, model, load, save, settings, exit)
		_open.call_deferred(OS.get_environment("OA_PR_WINDOW"))
	if OS.has_environment("OA_PR_MOUSE"):    # test: położenie myszy (podpowiedź), „x,y” w 640×480
		var v := OS.get_environment("OA_PR_MOUSE").split(",")
		mouse = Vector2(float(v[0]), float(v[1]))
	if OS.has_environment("OA_PR_SLOTVIEW"):  # test: widok miejsca n (0–2) od startu
		(func(): slot = int(OS.get_environment("OA_PR_SLOTVIEW")); view_slot = true).call_deferred()

func T(id: int, fb: String) -> String:
	return String(texts.get(str(id), fb)) if id >= 0 else fb

func _build_palette() -> void:
	palette.resize(64)
	for esi in 8:
		var b: Color = BASE[esi]
		for edi in 8:
			var c: Color
			if edi < 4:
				var f := (edi + (0 if esi == 7 else 1)) * 0.25
				c = Color(b.r * f, b.g * f, b.b * f)
			else:
				var t := (edi - 4) * 0.33 if esi == 7 else (edi - 3) * 0.2
				c = Color(b.r + (1 - b.r) * t, b.g + (1 - b.g) * t, b.b + (1 - b.b) * t)
			# ftol(·255) — obcięcie [kod: 0x422260…]
			palette[edi + esi * 8] = Color8(int(c.r * 255.0), int(c.g * 255.0), int(c.b * 255.0), 255)

var _type_names := {}
func _type_name(t: String) -> String:
	if _type_names.has(t):
		return _type_names[t]
	if OaExtAircraft.has(t):   # Etap 292 [rozszerzenie]: maszyny Rozszerzonej — nazwa z rejestru
		return OaExtAircraft.display_name(t)
	var out := t
	var d := OaUi.read("Game/Objects/AirCrafts/%s.object" % t)
	var o := 8
	while o + 8 <= d.size():
		var n := d.decode_u32(o + 4)
		if d.slice(o, o + 4).get_string_from_ascii() == "NAME":
			var v := d.slice(o + 8, o + 8 + n).get_string_from_ascii()
			out = T(int(v.substr(1)), t) if v.begins_with("@") and v.substr(1).is_valid_int() else (v if v != "" else t)
			break
		o += 8 + n
	_type_names[t] = out
	return out

func _aircraft_types() -> Array:
	# Game\Objects\AirCrafts\*.object (0x43880…0x4388c) → modele z konwersji
	var out := []
	var d := DirAccess.open("res://converted/aircraft")
	if d:
		for f in d.get_files():
			if f.begins_with("Ac") and f.ends_with(".glb"):
				out.append(f.get_basename())
	# Etap 169: kolejność jak w grze — pliki z UpFileInfo::FindFirst / FindNext (0x41bdb1…0x41c050, kolejność archiwum)
	# [kod], a na start pokazywany ostatni z nich (zrzut z Wine: AcTyphoon, ostatni plik archiwum) [pomiar; mechanizm
	# (dopisywanie na początek listy) nieodczytany — port odwzorowuje wynik]. Bez archiwum — alfabetycznie [projekt własny].
	var arch: Array = []
	if OaUi.mission and OaUi.game_dir != "":
		for f in OaUi.mission.list_game_files("Game\\Objects\\AirCrafts", "object"):
			var t := String(f).get_basename()
			if t in out:
				arch.push_front(t)
	# Etap 292 [rozszerzenie]: maszyny Rozszerzonej (własne modele) na końcu listy, po modelach gry
	var ext := []
	for t in OaExtAircraft.types():
		if OaExtAircraft.model_path(t) != "":
			ext.append(t)
	if arch.size() == out.size() and not arch.is_empty():
		return arch + ext
	out.sort()
	return out + ext

# ------------------------------------------------------------------ podgląd 3D

func _setup_viewer() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(520, 228)
	vp.transparent_bg = false
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp_root = Node3D.new()
	vp.add_child(vp_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# okno kamery leży pod grafiką pokoju (kafle paintroom* mają tam alfę 0) — tło czarne: ScreenClear Cc pusty,
	# gtDirect3D Clear kolorem 0 / 0xff000000 (0x10003020…0x10003036, 0x100046b6…) [kod, Etap 126 — PAINTROOM.md]
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.5
	env.environment = e
	vp_root.add_child(env)
	# trzy światła panelu (0x41acca…0x41add7) [kod, Etap 118]: CcLight w punktach +0x94 = (0.5, 0, 0), (−0.5, 0, 0),
	# (0, 0.1, −0.5) układu gry; natężenie +0x148 = 1, promień wewnętrzny +0x14c = 1, zasięg +0x150 = 2, włączone (+0x155).
	# CcLight::LitPoint (Cc 0x10007760): światło punktowe — kierunek do światła z położenia +0x4c, tylko strona zwrócona
	# (iloczyn z normalną > 0), poza zasięgiem nic, między promieniem wewnętrznym a zasięgiem spadek liniowy
	# (zasięg − d)·+0x118. Do Etapu 117 port miał tu światła kierunkowe (dawne uproszczenie). Od Etapu 131 model oświetla
	# shader pr_vertex_light wzorem LitPoint (pełna jasność do 1 j., spadek liniowy do 2 j.) [kod]; OmniLight3D zostają
	# jako położenia świateł (z odbiciem z: p' = (x, y, −z)), niewidoczne. Naklejki rysuje materiał warstwy bez oświetlenia
	# (RenderLayerPolys: kolor warstwy, Etap 93 [kod]) — R107 (Etap 269): dawna uwaga o świetle Godota nieaktualna.
	for pos in [Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0, 0.1, -0.5)]:
		var l := OmniLight3D.new()
		l.light_energy = 1.0
		l.omni_range = 2.0
		l.omni_attenuation = 1.0
		vp_root.add_child(l)
		l.position = Vector3(pos.x, pos.y, -pos.z)
		# Etap 131: model oświetla shader z wzorem Cc (pr_vertex_light.gdshader); węzeł zostaje jako położenie światła
		l.visible = false
		pr_lights.append(l)
	vp_cam = Camera3D.new()
	# CcCamera bez SetFov: domyślnie 90° (Cc.dll 0x1001a1ac), ogniskowa liczona z szerokości okna (0x1001bbfd) —
	# kąt poziomy [kod]
	vp_cam.keep_aspect = Camera3D.KEEP_WIDTH
	vp_cam.fov = 90
	vp_cam.near = 0.01
	vp_root.add_child(vp_cam)
	vp_cam.current = true
	_load_model()

func _load_model() -> void:
	if vp_model:
		# Etap 131: najpierw poza drzewo — przy dwóch wczytaniach w jednej klatce (PgDn, PgUp) instancje starego modelu
		# odwoływały się w gles3 do zwolnionych materiałów shadera („material is null”)
		if vp_model.get_parent():
			vp_model.get_parent().remove_child(vp_model)
		vp_model.queue_free()
		vp_model = null
	var p := OaExtAircraft.model_path(type) if OaExtAircraft.has(type) else "res://converted/aircraft/%s.glb" % type
	if not ResourceLoader.exists(p):
		return
	vp_model = (load(p) as PackedScene).instantiate()
	vp_root.add_child(vp_model)
	for k in ["rotor2", "rotor_tail2", "rotor_b2"]:   # Etap 292: tarcze rozmycia wirników śmigłowców ukryte (łopaty)
		var dn := vp_model.find_child(k, true, false)
		if dn is Node3D:
			(dn as Node3D).visible = false
	if not skin in Skins.skins_for(type):
		skin = "Textures"
	Skins.apply_skin(vp_model, type, skin)
	_apply_slots()
	_pr_light_materials()
	var aabb := AABB()
	var first := true
	for mi in vp_model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb() if mi.is_inside_tree() else (mi.transform * mi.get_aabb())
		aabb = b if first else aabb.merge(b)
		first = false
	model_center = aabb.get_center()
	model_extent = aabb.size * 0.5
	model_rot = 0.0
	view_slot = false              # 0x41c30f: zmiana modelu zeruje +0x130 [kod]
	# 0x41c1c9…0x41c30d: macierz modelu = jednostkowa obrócona o 0.3 rad wokół X (nos w dół), kamera w
	# (0, 0.1, −1.2·|połowy wymiarów|) w układzie gry, PointAt(0, 0, 0) [kod]
	vp_model.transform = Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO)
	cam_pos = Vector3(0, 0.1, 1.2 * model_extent.length())
	cam_yaw = 0.0
	cam_pitch = atan2(-cam_pos.y, cam_pos.z)
	# śmigła (0x41a3c1…0x41a4db): węzeł „propeller” albo „propeller0…3”; w nim prop1 widoczny, prop2/prop3 ukryte [kod]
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
			var c := (pn as Node).find_child(k, true, false)
			if c is Node3D:
				(c as Node3D).visible = k == "prop1"

# Oświetlenie modelu jak w Cc.dll (Etap 131) [kod; wzór w shaders/pr_vertex_light.gdshader]: jasność wierzchołka
# = clamp(1 − (1 − kolor1)·(1 − kolor2·L)), L = 1 − Π(1 − kᵢ) z trzech świateł panelu (LitPoint), tekstura mnożona
# w przestrzeni ekranu. kolor1 = chunk 0x2140 materiału (extras „ccf_color1”; samoloty 0.25), kolor2 = baseColorFactor.
# Wcześniej: cieniowanie Godota z otoczeniem 0.5 i OmniLight3D (dawne uproszczenie, Etapy 118/130).
func _pr_light_materials() -> void:
	if vp_model == null:
		return
	var lp := PackedVector3Array()
	for l in pr_lights:
		lp.append((l as Node3D).global_position if (l as Node3D).is_inside_tree() else (l as Node3D).position)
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
			var sm := ShaderMaterial.new()
			sm.shader = _pr_shader(variant, bm.cull_mode == BaseMaterial3D.CULL_DISABLED)
			sm.set_shader_parameter("tex", bm.albedo_texture)
			sm.set_shader_parameter("has_tex", bm.albedo_texture != null)
			var ac := bm.albedo_color
			sm.set_shader_parameter("base_color", Vector3(ac.r, ac.g, ac.b))
			sm.set_shader_parameter("c2", Vector3(ac.r, ac.g, ac.b))
			sm.set_shader_parameter("alpha_mul", ac.a)
			# bez chunka 0x2140: CcMaterial::ResetMembers (Cc 0x1000bf34…0x1000bf48) — color1 = color2 = 1, alfa 1 [kod];
			# w danych każdy materiał CCF ma ccf_color1 (16 908 / 16 908 materiałów glb, pomiar Etapu 257)
			var c1 := Vector3(1.0, 1.0, 1.0)
			var ex = bm.get_meta("extras", {})
			if ex is Dictionary and ex.get("ccf_color1", null) is Array and (ex["ccf_color1"] as Array).size() == 3:
				var a: Array = ex["ccf_color1"]
				c1 = Vector3(float(a[0]), float(a[1]), float(a[2]))
			sm.set_shader_parameter("c1", c1)
			sm.set_shader_parameter("light_pos", lp)
			m.set_surface_override_material(i, sm)
			_pr_mats.append(sm)

var _pr_mats: Array = []   # materiały trzymane do końca sceny (zwalniane w _exit_tree po zdjęciu z instancji)
var _pr_shaders := {}   # bufor na czas sceny (statyczny przeżywał serwer renderowania przy wyjściu)

func _pr_shader(variant: String, no_cull: bool) -> Shader:
	var key := variant + ("/nocull" if no_cull else "")
	if _pr_shaders.has(key):
		return _pr_shaders[key]
	var code := FileAccess.get_file_as_string("res://shaders/pr_vertex_light.gdshader")
	if variant != "":
		code = code.replace("shader_type spatial;", "shader_type spatial;\n#define %s" % variant)
	if no_cull:
		code = code.replace("cull_back", "cull_disabled")
	var sh := Shader.new()
	sh.code = code
	_pr_shaders[key] = sh
	return sh

func _apply_slots() -> void:
	if vp_model == null:
		return
	for i in 3:
		var tex: Texture2D = ImageTexture.create_from_image(slots[i]) if slots[i] != null else null
		Skins.apply_sticker_tex(vp_model, type, i, tex)

func _process(dt: float) -> void:
	tip_time += dt
	if drawing and tool in ["pen", "eraser"]:
		_pen_step(_canvas_pos(mouse))
	if vp_cam and vp_model:
		_update_view(min(dt, 1.0))
	queue_redraw()

# kamera podglądu (0x41b4c0, argument = czas klatki). Gra: układ lewoskrętny, tu z odbitym Z (oa_mission.cpp).
func _move_cam(target: Vector3, dt: float) -> void:
	# krok ku celowi: kierunek jednostkowy, gdy dalej niż 1, inaczej cała różnica; razy dt [kod]
	var d := target - cam_pos
	cam_pos += (d.normalized() if d.length() > 1.0 else d) * dt

func _aim_cam(look: Vector3, dt: float) -> void:
	# kąty ku punktowi, zbliżane liniowo o dt (+0xd0, +0xd4; +0xd8 = 0) [kod; oś kątów — rachunek: cel i kąty
	# w tym samym odbitym układzie, tor kamery = lustro toru gry]
	var v := look - cam_pos
	cam_yaw += (atan2(v.x, -v.z) - cam_yaw) * dt
	cam_pitch += (atan2(v.y, Vector2(v.x, v.z).length()) - cam_pitch) * dt

func _update_view(dt: float) -> void:
	if not view_slot:
		# tryb swobodny (0x41b823): model obracany wokół Y o dt rad, przesunięty tak, by środek był w zerze;
		# kamera ku (0, 0.1, −1.2·|połowy wymiarów|) w układzie gry, patrzy na zero [kod]
		model_rot += dt
		# macierz·R_Y (wiersze gry): obrót w układzie świata po pochyleniu 0.3 rad; znaki po odbiciu Z [kod]
		var b := Basis(Vector3.UP, -model_rot) * Basis(Vector3.RIGHT, 0.3)
		vp_model.transform = Transform3D(b, -(b * model_center))
		_move_cam(Vector3(0, 0.1, 1.2 * model_extent.length()), dt)
		_aim_cam(Vector3.ZERO, dt)
	else:
		# widok miejsca (0x41b4ff…0x41b72f): węzeł stickertop_1 / stickerbot_1 / stickertail_1, kamera ku punktowi
		# „węzeł + 0.1·wektor +0x70”, patrzy na węzeł; model nie obraca się [kod]. Etap 120: +0x70 to trzeci wiersz
		# macierzy świata węzła (+0x58: wiersze osi lokalnych, położenie +0x84 — CcSrtNode::GetWorldRelation Cc
		# 0x1000e440), czyli lokalna oś z węzła; mnożnik 0.1 (0x438894); kamera patrzy na położenie węzła +0x84 [kod].
		# Po odbiciu z: oś z gry = −basis.z Godota.
		var nn: String = ["stickertop_1", "stickerbot_1", "stickertail_1"][slot]
		var nd := vp_model.find_child(nn, true, false) as Node3D
		if nd:
			var c := nd.global_position
			_move_cam(c - nd.global_transform.basis.z * 0.1, dt)
			_aim_cam(c, dt)
	# śmigła: obrót wokół lokalnej osi Z o 10·dt rad w każdym trybie (0x41b735…0x41b806) [kod]
	for pn in props:
		if pn is Node3D:
			(pn as Node3D).rotate_object_local(Vector3.BACK, -10.0 * dt)
	var fwd := Vector3(sin(cam_yaw) * cos(cam_pitch), sin(cam_pitch), -cos(cam_yaw) * cos(cam_pitch))
	vp_cam.global_position = cam_pos
	vp_cam.look_at(cam_pos + fwd, Vector3.UP if abs(fwd.y) < 0.99 else Vector3.FORWARD)

func _node_center(nd: Node3D) -> Vector3:
	var first := true
	var bb := AABB()
	for mi in [nd] + nd.find_children("*", "MeshInstance3D", true, false):
		if mi is MeshInstance3D and not String(mi.name).begins_with("_oa_"):
			var b: AABB = mi.global_transform * (mi as MeshInstance3D).get_aabb()
			bb = b if first else bb.merge(b)
			first = false
	return nd.global_position if first else bb.get_center()

# ------------------------------------------------------------------ rysowanie

func _xf() -> Transform2D:
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	return OaDisplay.fit_xform(size)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var xf := _xf()
	OaUi.base_xform = xf
	draw_set_transform_matrix(xf)
	# podgląd 3D pod grafiką pokoju (przezroczyste okno w kaflach)
	if vp:
		draw_texture_rect(vp.get_texture(), VIEW, false)
	var i := 1
	var y := 0.0
	for h in [256, 128, 64, 32]:
		for x in [0, 256, 512]:
			var t := OaUi.tex(PR + "paintroom%d" % i)
			if t:
				draw_texture(t, Vector2(x, y))
			i += 1
		y += h
	# płótno: greysquares powtarzane pod naklejką, naklejka 4×
	var gs := OaUi.tex(PR + "misc/greysquares")
	if gs:
		draw_texture_rect(gs, CANVAS, true)
	draw_texture_rect(canvas_tex, CANVAS, false)
	if gs:
		draw_texture_rect(gs, Rect2(PREVIEW, Vector2(64, 64)), true)
	draw_texture_rect(canvas_tex, Rect2(PREVIEW, Vector2(64, 64)), false)
	# paleta (0x422370) [kod]: najpierw pasek bieżącego koloru Fill(kolor, 508, 168, szer. palety, y palety − 2 − 168),
	# potem pola 10 × 8 bez ramki zaznaczenia (Etap 165; wcześniej port: biała ramka na polu — dawne uproszczenie)
	draw_rect(Rect2(Vector2(508, 168), Vector2(PALETTE.size.x, PALETTE.position.y - 2.0 - 168.0)), color)
	for esi in 8:
		for edi in 8:
			var r := Rect2(PALETTE.position + Vector2(esi * 10, edi * 8), Vector2(10, 8))
			draw_rect(r, palette[edi + esi * 8])
	# obrazy wciśnięcia / wyboru
	for k in BUTTONS:
		var b: Array = BUTTONS[k]
		for img in b[1]:
			var on := false
			if int(img[3]) == 2:
				on = (pressed == k and Rect2(b[0]).has_point(mouse)) or key_pressed == k
			else:
				on = k == tool or k == "slot%d" % slot
			if on:
				var t := OaUi.tex(PR + "pieces/" + String(img[0]))
				if t:
					draw_texture(t, Vector2(img[1], img[2]))
	# nazwa modelu (0x41b3c0): digital_small, biała, wyśrodkowana w poziomie, dolna krawędź okna kamery [kod]
	# Etap 165: napis = nazwa typu (obiekt modelu +0x1c, 0x41b442) — chunk NAME pliku .object („@3014” → „Hawker
	# Typhoon”), zrzut z Wine [kod + pomiar]; wcześniej port pisał nazwę typu („AcHurricane”)
	var dg := OaUi.font("digital_small")
	if dg and type != "":
		var label := _type_name(type)
		var tw := dg.width(label)
		dg.draw_line(self, Vector2(int(VIEW.position.x + (VIEW.size.x - tw) * 0.5), VIEW.end.y - dg.height), label, Vector2(1, 0), Color.WHITE)
	# podpowiedź (teksty 750–770): po 1 s bez wejścia, tło 0xf0111120, położenie mysz + (28, 10), dół ≤ 470,
	# prawa ≤ 630 (inaczej w lewo o 40 + szerokość) [kod: czas, kolor, położenie; bez marginesu ramki — Etap 257, OaUi.af_tooltip]
	var tip := ""
	for k in BUTTONS:
		if Rect2(BUTTONS[k][0]).has_point(mouse) and int(BUTTONS[k][2]) >= 0:
			tip = T(BUTTONS[k][2], BUTTONS[k][3])
	if CANVAS.has_point(mouse):
		tip = T(769, "Press LMB to use current tool.")
	elif PALETTE.has_point(mouse):
		tip = T(770, "Press LMB to select color.")
	if tip != "" and window == "" and tip_time >= 1.0 and not drawing:
		OaUi.af_tooltip(self, mouse, tip)
	_draw_window(null)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	OaUi.base_xform = Transform2D.IDENTITY

# Okna z kodu i układów Game\Layout\Pr*.txt (Etap 86, audyt R26) — AfWindow styl 1 (OaUi.af_window), pozycje
# gadżetów względem obszaru okna, lista w kolejności odwrotnej do tworzenia [kod]:
# - PrExit (0x4196xx…0x4197da): podpis 227 „Wyjście”, napis 228 (30, 10), 11 Tak (20, 30), 12 Nie (115, 30), szer. 110;
# - Pr*Tool (pióro 0x41f160, gumka 0x41ec60, linia 0x41f650, kwadrat 0x41fc40, koło 0x420410): podpis 246/245/247/248/249,
#   napis 241 (10, 10), GadCheckbox 242/243/244 w (40, 25), (125, 25), (210, 25) — jak przełączniki grupy,
#   13 Ok (135 | gumka 175, 45), 14 Anuluj (230 | 270, 45), szer. 110;
# - PrChangePlane / PrChangeCamo (0x41c681 / 0x41cb46): podpis 255 / 256, lista (10, 10) 255×150, 33 Zmień (0, 165),
#   14 Anuluj (0, 185), szer. 300;
# - PrLoadSticker (0x422766): podpis 251, lista plików (10, 10) 210×150, 31 Wczytaj (245, 120), Anuluj (245, 140), szer. 140;
# - PrSaveSticker (0x422d38): podpis 253, pole (10, 170) 210×10, lista (10, 10) 195×150, 32 Zapisz (230, 135),
#   Anuluj (230, 155), szer. 135;
# - komunikat (0x417780): podpis 229 „Wiadomość”, napis (10, 5), okno: szer. napisu + 20 × wys. napisu + 40, środek
#   ekranu; przycisk „Ok” (napis stały) o szerokości domyślnej w ((w − szer.)/2, h − 30).
var win_pressed := ""
var win_lb := {}
# Etap 87: wszystkie okna otwiera ForceActiveWindow(okno, 1) (0x4197da, 0x41c68c, 0x41cb51, 0x422771, 0x422d43,
# 0x41f16b, 0x41ec6b, 0x41f65b, 0x4178ff) — środek ekranu według rozmiaru z pliku układu; ctory nie ustawiają fokusu
# (+0x24), więc przyciski są przyciemnione do kliknięcia [kod].
var win_focus := ""
func _win_rect() -> Rect2:
	var C := func(w: float, h: float) -> Rect2: return Rect2(OaUi.af_centered(1, w, h), Vector2(w, h))
	match window:
		"exit": return C.call(245, 75)
		"settings": return C.call(380, 85) if tool == "eraser" else C.call(340, 85)
		"camo", "model": return C.call(300, 225)
		"load": return C.call(385, 180)
		"save": return C.call(365, 200)
		"message":
			var f := OaUi.font("typewriter")
			var sz := Vector2(OaUi.af_text_width(message) + 20, f.height + 40)
			return Rect2(OaUi.af_centered(1, sz.x, sz.y), sz)
	return Rect2()

func _win_c() -> Vector2:
	return OaUi.af_content(1, _win_rect().position)

func _win_buttons() -> Dictionary:
	var o := _win_c()
	var B := func(x: float, y: float, w: float) -> Rect2: return Rect2(o + Vector2(x, y), Vector2(w, 32))
	match window:
		"exit": return {"ok": B.call(20, 30, 110), "cancel": B.call(115, 30, 110)}
		"settings":
			var d := {}
			for k in 3:
				d["s%d" % k] = OaUi.af_checkbox(null, o + Vector2([40, 125, 210][k], 25), T(242 + k, ["Small", "Medium", "Large"][k]), false)
			var cx := 270.0 if tool == "eraser" else 230.0
			d["ok"] = B.call(cx - 95, 45, 110)
			d["cancel"] = B.call(cx, 45, 110)
			return d
		"camo", "model": return {"ok": B.call(0, 165, 300), "cancel": B.call(0, 185, 300)}
		"load": return {"ok": B.call(245, 120, 140), "cancel": B.call(245, 140, 140)}
		"save": return {"ok": B.call(230, 135, 135), "cancel": B.call(230, 155, 135)}
		"message":
			var bw := OaUi.af_button_width("Ok")
			var r := _win_rect()
			return {"ok": B.call(floorf((r.size.x - bw) * 0.5), r.size.y - 30, bw)}
	return {}

func _list_size() -> Vector2:
	match window:
		"camo", "model": return Vector2(255, 150)
		"load": return Vector2(210, 150)
		"save": return Vector2(195, 150)
	return Vector2.ZERO

func _draw_window(_f) -> void:
	if window == "":
		return
	var r := _win_rect()
	var title := ""
	match window:
		"exit": title = T(227, "Quit")
		"settings": title = T({"pen": 246, "line": 247, "square": 248, "circle": 249, "eraser": 245}[tool], "Settings")
		"camo": title = T(256, "Change camouflage")
		"model": title = T(255, "Change aircraft")
		"load": title = T(251, "Load sticker")
		"save": title = T(253, "Save sticker")
		"message": title = T(229, "Message")
	var C := OaUi.af_window(self, r.position, r.size.x, r.size.y, 1, title)
	var bt := _win_buttons()
	var push := func(k: String) -> bool:
		return win_pressed == k and Rect2(bt[k]).has_point(mouse) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var fa := func(k: String) -> bool: return win_focus == k
	var oktxt := ""
	match window:
		"exit":
			OaUi.af_text(self, C + Vector2(30, 10), T(228, "Are you sure?"))
			OaUi.af_button(self, bt["ok"].position, 110, T(11, "Yes"), push.call("ok"), fa.call("ok"))
			OaUi.af_button(self, bt["cancel"].position, 110, T(12, "No"), push.call("cancel"), fa.call("cancel"))
			return
		"settings":
			OaUi.af_text(self, C + Vector2(10, 10), T(241, "Pen size"))
			for k in 3:
				OaUi.af_checkbox(self, bt["s%d" % k].position, T(242 + k, ["Small", "Medium", "Large"][k]), win_sel == k)
			oktxt = T(13, "Ok")
		"message":
			OaUi.af_text(self, C + Vector2(10, 5), message)
			OaUi.af_button(self, bt["ok"].position, bt["ok"].size.x, "Ok", push.call("ok"), fa.call("ok"))
			return
		"camo", "model", "load", "save":
			var ls := _list_size()
			var first: int = max(0, win_sel - 9)
			win_lb = OaUi.af_listbox(self, C + Vector2(10, 10), ls.x, ls.y, win_items, win_sel, first)
			if win_lb["visible"] > 0 and (win_sel < first or win_sel >= first + int(win_lb["visible"])):
				win_lb = OaUi.af_listbox(self, C + Vector2(10, 10), ls.x, ls.y, win_items, win_sel, maxi(0, win_sel - int(win_lb["visible"]) + 1))
			if window == "save":
				OaUi.af_textedit(self, C + Vector2(10, 170), 210, win_text, true)
			oktxt = T(33, "Change")
			if window == "load": oktxt = T(31, "Load")
			if window == "save": oktxt = T(32, "Save")
	OaUi.af_button(self, bt["ok"].position, bt["ok"].size.x, oktxt, push.call("ok"), fa.call("ok"))
	OaUi.af_button(self, bt["cancel"].position, bt["cancel"].size.x, T(14, "Cancel"), push.call("cancel"), fa.call("cancel"))

# ------------------------------------------------------------------ wejście

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse:
		var m: Vector2 = _xf().affine_inverse() * e.position
		if e is InputEventMouseButton or m.floor() != mouse.floor():
			tip_time = 0.0
		mouse = m
		shift = e.shift_pressed
	if e is InputEventMouseButton:
		_mouse_button(e.button_index, e.pressed, e.double_click)
	elif e is InputEventMouseMotion:
		if drawing and tool in ["line", "circle", "square"]:
			_shape_preview(_canvas_pos(mouse))
	queue_redraw()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey):
		return
	if e.keycode == KEY_SHIFT:
		shift = e.pressed      # klawisze 0x2a / 0x36 [kod]
	if not e.pressed:
		# puszczenie klawisza przycisku → akcja (stan 2)
		if window == "" and KEYS.get(e.keycode, "") == key_pressed and key_pressed != "":
			var kk := key_pressed
			key_pressed = ""
			_action(kk)
			queue_redraw()
		return
	if e.echo:
		return
	tip_time = 0.0
	var k: int = e.keycode
	if window != "":
		if k == KEY_ESCAPE:
			_win_close()
		elif k in [KEY_ENTER, KEY_KP_ENTER]:
			_win_ok()
		elif k == KEY_UP:
			win_sel = max(0, win_sel - 1)
		elif k == KEY_DOWN:
			win_sel = min(win_items.size() - 1, win_sel + 1)
		queue_redraw()
		return
	if KEYS.has(k) and not e.ctrl_pressed:
		key_pressed = KEYS[k]
		queue_redraw()
		return
	match k:
		# 0x41bb00: PgDn (id 4) / PgUp (id 5) — następny / poprzedni samolot (0x41c0d0 / 0x41c0f0, bez zawijania),
		# End (id 6) / Home (id 7) — następny / poprzedni kamuflaż bez zawijania (0x41aad0 / 0x41aaf0: +0x3c → +0x18 / +0x14,
		# brak wpisu — nic) [kod, Etap 258]
		KEY_PAGEDOWN: _step_model(1)
		KEY_PAGEUP: _step_model(-1)
		KEY_END: _step_camo(1)
		KEY_HOME: _step_camo(-1)
	queue_redraw()

func _step_model(d: int) -> void:
	var i := types.find(type) + d
	if i >= 0 and i < types.size():
		type = String(types[i])
		_load_model()

func _step_camo(d: int) -> void:
	var l := Skins.skins_for(type)
	var i := l.find(skin) + d
	if i >= 0 and i < l.size():
		skin = String(l[i])
		_load_model()

# współrzędne płótna: (x − 188)·64/256 (odcinek 0x41d3a0: (x − b0)·c8·(1/256) + c0) z całkowitych pikseli myszy [kod]
func _canvas_pos(p: Vector2) -> Vector2:
	return (p.floor() - CANVAS.position) * 0.25

func _mouse_button(b: int, down: bool, dbl: bool) -> void:
	if window != "":
		if b == MOUSE_BUTTON_LEFT:
			_win_click(down)
		return
	if b == MOUSE_BUTTON_LEFT:
		if down:
			if CANVAS.has_point(mouse):
				_tool_down(_canvas_pos(mouse))
				return
			if dbl and VIEW.has_point(mouse):   # podwójne kliknięcie w oknie kamery — okno zmiany samolotu [kod]
				_open("model")
				return
			if PALETTE.has_point(mouse):
				var q := mouse - PALETTE.position
				color = palette[clampi(int(q.y / 8), 0, 7) + clampi(int(q.x / 10), 0, 7) * 8]
				return
			for k in BUTTONS:
				if Rect2(BUTTONS[k][0]).has_point(mouse):
					pressed = k
					return
		else:
			if drawing:
				_tool_up(_canvas_pos(mouse))
			if pressed != "" and Rect2(BUTTONS[pressed][0]).has_point(mouse):
				_action(pressed)
			pressed = ""
	elif b == MOUSE_BUTTON_RIGHT and down:
		for k in TOOLS:
			if Rect2(BUTTONS[k][0]).has_point(mouse):
				tool = k
				if k == "fill":
					_message(T(240, "No settings for this tool"))   # 0x41e75d [kod]
				else:
					win_sel = int(sizes.get(k, 0))
					_open("settings")
				return

func _action(k: String) -> void:
	match k:
		"undo":
			if undo_img:
				var cur := canvas.duplicate()
				canvas.copy_from(undo_img)
				undo_img = cur
				_canvas_changed()
		"clear":
			_snapshot()
			canvas.fill(Color(0, 0, 0, 0))
			_canvas_changed()
		"pen", "line", "fill", "eraser", "circle", "square":
			tool = k
		"slot0", "slot1", "slot2":
			slot = int(k.substr(4))
		"place":
			slots[slot] = canvas.duplicate()
			_apply_slots()
		"fetch":
			if slots[slot] != null:
				_snapshot()
				canvas.copy_from(slots[slot])
				_canvas_changed()
		"delete":
			slots[slot] = null
			_apply_slots()
		"view":
			view_slot = not view_slot
		"load": _open("load")
		"save": _open("save")
		"camo": _open("camo")
		"model": _open("model")
		"exit": _open("exit")

# ------------------------------------------------------------------ narzędzia

func _snapshot() -> void:
	undo_img = canvas.duplicate()

func _canvas_changed() -> void:
	canvas_tex.update(canvas)
	queue_redraw()

func _in(p: Vector2i) -> bool:
	return p.x >= 0 and p.y >= 0 and p.x < 64 and p.y < 64

func _mask(sz: int) -> PackedByteArray:
	return masks[sz - 1] if sz > 0 else PackedByteArray()

# punkt (0x41da90): ftol obu współrzędnych (obcięcie), zapis, gdy < 64 [kod; warunek ≥ 0 — zabezpieczenie]
func _plot(c: Color, x: float, y: float) -> void:
	var ix := int(x)
	var iy := int(y)
	if ix >= 0 and iy >= 0 and ix < 64 and iy < 64:
		canvas.set_pixel(ix, iy, c)

func _stamp(c: Color, x: float, y: float, m: PackedByteArray) -> void:
	if m.is_empty():
		_plot(c, x, y)
		return
	for r in range(-8, 8):
		var py := y + r
		for cc in range(-8, 8):
			var px := x + cc
			if px >= 0.0 and py >= 0.0 and int(px) < 64 and int(py) < 64 and m[(r + 8) * 16 + (cc + 8)] != 0:
				_plot(c, px, py)

static func _outcode(x: float, y: float) -> int:
	return (1 if x < 0.0 else 0) | (2 if x >= 64.0 else 0) | (4 if y < 0.0 else 0) | (8 if y >= 64.0 else 0)

# odcinek (0x41d3a0, vtable 0x439828 +0x48): obcinanie Cohena–Sutherlanda do [0, 64) (prawa/dolna krawędź na 63),
# różnice całkowite ftol; 0/0 — jeden piksel bez maski; krok 1 po osi o większej różnicy, druga oś o iloraz,
# od końca o mniejszej współrzędnej do ftol(końca); w każdym kroku maska 16×16 [kod]
func _line(c: Color, x0: float, y0: float, x1: float, y1: float, sz: int) -> void:
	var o0 := _outcode(x0, y0)
	var o1 := _outcode(x1, y1)
	if o0 & o1:
		return
	if o0:
		if x0 < 0.0:
			y0 = (y1 - y0) / (x1 - x0) * (0.0 - x0) + y0; x0 = 0.0
		elif x0 >= 64.0:
			y0 = (y1 - y0) / (x1 - x0) * (63.0 - x0) + y0; x0 = 63.0
		if y0 < 0.0:
			x0 = (x1 - x0) / (y1 - y0) * (0.0 - y0) + x0; y0 = 0.0
		elif y0 >= 64.0:
			x0 = (x1 - x0) / (y1 - y0) * (63.0 - y0) + x0; y0 = 63.0
	if o1:
		if x1 < 0.0:
			y1 = (y0 - y1) / (x0 - x1) * (0.0 - x1) + y1; x1 = 0.0
		elif x1 >= 64.0:
			y1 = (y0 - y1) / (x0 - x1) * (63.0 - x1) + y1; x1 = 63.0
		if y1 < 0.0:
			x1 = (x0 - x1) / (y0 - y1) * (0.0 - y1) + x1; y1 = 0.0
		elif y1 >= 64.0:
			x1 = (x0 - x1) / (y0 - y1) * (63.0 - y1) + x1; y1 = 63.0
	var idx := int(x1) - int(x0)
	var idy := int(y1) - int(y0)
	if idx == 0 and idy == 0:
		_plot(c, x0, y0)
		return
	var m := _mask(sz)
	if absi(idy) < absi(idx):
		if x0 > x1:
			var t := x0; x0 = x1; x1 = t
			t = y0; y0 = y1; y1 = t
		var k := float(idy) / idx
		var e := int(x1)
		if int(x0) > e:
			return
		var x := x0
		var y := y0
		while true:
			_stamp(c, x, y, m)
			y += k
			x += 1.0
			if int(x) > e:
				break
	else:
		if y0 > y1:
			var t := x0; x0 = x1; x1 = t
			t = y0; y0 = y1; y1 = t
		var k := float(idx) / idy
		var e := int(y1)
		if int(y0) > e:
			return
		var x := x0
		var y := y0
		while true:
			_stamp(c, x, y, m)
			x += k
			y += 1.0
			if int(y) > e:
				break

func _tool_color() -> Color:
	return Color(0, 0, 0, 0) if tool == "eraser" else color   # gumka: kolor 0 [kod]

# wciśnięcie na płótnie: zapis cofania (wspólny 0x41f240), wypełnianie od razu [kod]
func _tool_down(p: Vector2) -> void:
	_snapshot()
	if tool == "fill":
		_flood(Vector2i(int(p.x), int(p.y)), color)
		_canvas_changed()
		return
	drawing = true
	drag_start = p
	drag_prev = p
	drag_base = canvas.duplicate()

# pędzel / gumka co klatkę: gdy poprzedni lub bieżący punkt na płótnie — odcinek (bieżący, poprzedni) [kod]
func _pen_step(p: Vector2) -> void:
	var r := Rect2(0, 0, 64, 64)
	if r.has_point(p) or r.has_point(drag_prev):
		_line(_tool_color(), p.x, p.y, drag_prev.x, drag_prev.y, int(sizes[tool]))
		_canvas_changed()
	drag_prev = p

func _shape_preview(p: Vector2) -> void:
	canvas.copy_from(drag_base)
	_shape(drag_start, p)
	_canvas_changed()

func _tool_up(p: Vector2) -> void:
	if tool in ["line", "circle", "square"]:
		_shape_preview(p)
	elif tool in ["pen", "eraser"]:
		_pen_step(p)
	drawing = false
	drag_base = null

func _shape(a: Vector2, b: Vector2) -> void:
	var sz := int(sizes.get(tool, 0))
	match tool:
		"line":
			_line(color, b.x, b.y, a.x, a.y, sz)
		"square":
			# 0x41f6d0: z Shiftem krótszy bok: |dx| < |dy| → y = y0 + sgn(dy)·|dx|, inaczej x = x0 + sgn(dx)·|dy| [kod]
			var d := b - a
			if shift:
				if absf(d.x) < absf(d.y):
					b.y = a.y + signf(d.y) * absf(d.x)
				else:
					b.x = a.x + signf(d.x) * absf(d.y)
			_line(color, a.x, a.y, b.x, a.y, sz)
			_line(color, b.x, a.y, b.x, b.y, sz)
			_line(color, b.x, b.y, a.x, b.y, sz)
			_line(color, a.x, b.y, a.x, a.y, sz)
		"circle":
			# 0x41fed0…0x420040: półosie dx, dy (ze znakiem), z Shiftem obie = składowa o mniejszym module;
			# punkty (x + cos·rx, y + sin·ry) od 0 do 2π+0.1 co 0.1 rad, odcinek do poprzedniego [kod]
			var rx := b.x - a.x
			var ry := b.y - a.y
			if shift:
				var r := rx if absf(rx) < absf(ry) else ry
				rx = r
				ry = r
			var prev := Vector2.ZERO
			var ang := 0.0
			while ang <= 6.3831854:
				var q := Vector2(a.x + cos(ang) * rx, a.y + sin(ang) * ry)
				if ang != 0.0:
					_line(color, q.x, q.y, prev.x, prev.y, sz)
				prev = q
				ang += 0.1

func _flood(p: Vector2i, c: Color) -> void:
	if not _in(p):
		return
	var src := canvas.get_pixelv(p)
	if src == c:
		return
	var stack: Array[Vector2i] = [p]
	while stack.size() > 0:
		var q: Vector2i = stack.pop_back()
		if not _in(q) or canvas.get_pixelv(q) != src:
			continue
		canvas.set_pixelv(q, c)
		stack.append(q + Vector2i(1, 0))
		stack.append(q - Vector2i(1, 0))
		stack.append(q + Vector2i(0, 1))
		stack.append(q - Vector2i(0, 1))

# ------------------------------------------------------------------ okna

func _message(s: String) -> void:
	message = s
	window = "message"

func _sticker_names() -> Array:
	return Skins.sticker_names(game_dir)

func _open(w: String) -> void:
	window = w
	win_sel = 0
	win_items = []
	match w:
		"camo":
			win_items = Skins.skins_for(type)
			win_sel = max(0, win_items.find(skin))
		"model":
			win_items = types
			win_sel = max(0, types.find(type))
		"load":
			win_items = _sticker_names()
		"save":
			win_items = _sticker_names()
			win_text = "MySticker"
			edit.text = win_text
			edit.visible = true
			edit.modulate = Color(1, 1, 1, 0)
			edit.grab_focus()
	queue_redraw()

func _win_close() -> void:
	window = ""
	win_pressed = ""
	win_focus = ""
	win_lb = {}
	edit.visible = false
	edit.release_focus()

# GadButton: akcja przy puszczeniu LPM na przycisku wciśniętym wcześniej; wiersz listy i przełącznik — przy
# wciśnięciu [kod: GadButton; wiersz listy — GadListboxEntry::Input
# 0x10070ce0 (Select przy LPM, Etap 125); GadCheckbox nie ma własnego Input — GadButton::Input 0x1006bd60 przełącza
# stan przy wciśnięciu (+0x8d)]
func _win_click(down := true) -> void:
	var bt := _win_buttons()
	if not down:
		var k := win_pressed
		win_pressed = ""
		# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
		# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
		if k != "" and bt.has(k):
			if k == "ok":
				_win_ok()
			elif k == "cancel":
				_win_close()
		queue_redraw()
		return
	for k in bt:
		if Rect2(bt[k]).has_point(mouse):
			if k.begins_with("s"):
				win_sel = int(k.substr(1))
			else:
				win_pressed = k
				win_focus = k
			queue_redraw()
			return
	for row in win_lb.get("rows", []):
		if Rect2(row[1]).has_point(mouse):
			win_sel = row[0]
			if window == "save":
				win_text = String(win_items[win_sel])
				edit.text = win_text
			return
	if win_lb.has("up") and Rect2(win_lb["up"]).has_point(mouse):
		win_sel = maxi(0, win_sel - 1)
	elif win_lb.has("down") and Rect2(win_lb["down"]).has_point(mouse):
		win_sel = mini(win_items.size() - 1, win_sel + 1)

func _filter_name(s: String) -> String:
	var re := RegEx.new()
	re.compile("[^A-Za-z0-9_ ]")
	return re.sub(s, "", true)

func _win_ok() -> void:
	match window:
		"exit":
			_win_close()
			_quit()
			return
		"settings":
			sizes[tool] = win_sel
		"camo":
			if win_items.size() > 0:
				skin = String(win_items[win_sel])
				_load_model()
		"model":
			if win_items.size() > 0:
				type = String(win_items[win_sel])
				_load_model()
		"load":
			if win_items.size() > 0:
				_win_close()
				load_sticker(String(win_items[win_sel]))
				return
		"save":
			var n := _filter_name(win_text).strip_edges()
			_win_close()
			if n != "":
				save_sticker(n)
			return
		"message":
			pass
	_win_close()
	queue_redraw()

func load_sticker(n: String) -> bool:
	var data := PackedByteArray()
	if FileAccess.file_exists("user://Stickers/%s.tga" % n):
		data = FileAccess.get_file_as_bytes("user://Stickers/%s.tga" % n)
	if data.is_empty():
		data = OaUi.read("User/Save/Stickers/%s.tga" % n)
	var img := Image.new()
	if data.is_empty() or img.load_tga_from_buffer(data) != OK:
		_message(T(252, "Couldn't load sticker."))
		return false
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Vector2i(64, 64):
		img.resize(64, 64, Image.INTERPOLATE_NEAREST)
	_snapshot()
	canvas.copy_from(img)
	_canvas_changed()
	return true

# TGA 2.0, 64×64, 32 bity, początek u dołu (deskryptor 0x08) — jak User\Save\Stickers\Airfix.tga [pomiar]
static func tga_bytes(img: Image) -> PackedByteArray:
	var w := img.get_width()
	var h := img.get_height()
	var out := PackedByteArray()
	out.resize(18)
	out[2] = 2
	out.encode_u16(12, w)
	out.encode_u16(14, h)
	out[16] = 32
	out[17] = 0x08
	for y in range(h - 1, -1, -1):
		for x in w:
			var c := img.get_pixel(x, y)
			out.append(c.b8)
			out.append(c.g8)
			out.append(c.r8)
			out.append(c.a8)
	var foot := PackedByteArray()
	foot.resize(8)
	foot.append_array("TRUEVISION-XFILE.".to_ascii_buffer())
	foot.append(0)
	out.append_array(foot)
	return out

func save_sticker(n: String) -> bool:
	if canvas.is_invisible():
		_message(T(250, "This image is blank, and will not be saved."))
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://Stickers"))
	var f := FileAccess.open("user://Stickers/%s.tga" % n, FileAccess.WRITE)
	if f == null:
		_message(T(254, "Couldn't save sticker."))
		return false
	f.store_buffer(tga_bytes(canvas))
	f.close()
	Skins.forget_sticker(n)
	print("pokój malowania: zapisano naklejkę %s" % n)
	return true

func _exit_tree() -> void:

	# Etap 131: materiały shadera zdejmowane przed zwolnieniem świata podglądu (inaczej przy wyjściu
	# „material is null” w gles3 — instancje odwoływały się do zwolnionych materiałów)
	if vp_model:
		for mi in vp_model.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if m.mesh:
				for i in m.mesh.get_surface_count():
					m.set_surface_override_material(i, null)
	_pr_mats.clear()
	_pr_shaders.clear()
	Skins.clear_cache()

func _quit() -> void:
	Engine.set_meta("oa_frontend_screen", "warsztat" if Engine.has_meta("oa_paint_from_workshop") else "main")   # Etap 306: powrót do Warsztatu
	Engine.remove_meta("oa_paint_from_workshop")
	get_tree().change_scene_to_file("res://scenes/frontend.tscn")

# ------------------------------------------------------------------ test (OA_PR_TEST=1)

func _self_test() -> void:
	var errors := 0
	for k in sizes:
		if int(sizes[k]) != 0: errors += 1; print("BŁĄD rozmiar domyślny ", k)
	color = palette[0 + 0 * 8]
	tool = "pen"
	_tool_down(Vector2(10.5, 10.5)); _pen_step(Vector2(20.5, 10.5)); _tool_up(Vector2(20.5, 10.5))
	if canvas.get_pixel(15, 10).a < 0.5 or canvas.get_pixel(15, 11).a > 0.5: errors += 1; print("BŁĄD pędzel")
	tool = "square"
	_tool_down(Vector2(30, 30)); _tool_up(Vector2(40, 40))
	if canvas.get_pixel(35, 30).a < 0.5 or canvas.get_pixel(35, 35).a > 0.5: errors += 1; print("BŁĄD kwadrat")
	tool = "fill"
	color = palette[2 * 8 + 3]
	_tool_down(Vector2(35, 35))
	if canvas.get_pixel(35, 35) != palette[2 * 8 + 3]: errors += 1; print("BŁĄD wypełnianie")
	_action("undo")
	if canvas.get_pixel(35, 35).a > 0.5: errors += 1; print("BŁĄD cofnij")
	tool = "circle"
	color = palette[4 * 8 + 3]
	_tool_down(Vector2(50, 20)); _tool_up(Vector2(55, 25))
	if canvas.get_pixel(55, 20).a < 0.5 or canvas.get_pixel(50, 20).a > 0.5: errors += 1; print("BŁĄD okrąg")
	# odcinek 0x41d3a0: ten sam piksel — jeden punkt bez maski; maska r < 2 przy kroku; obcinanie
	var tmp := canvas.duplicate()
	canvas.fill(Color(0, 0, 0, 0))
	_line(color, 10.2, 40.7, 10.9, 40.1, 2)
	var n := 0
	for y in 64:
		for x in 64:
			if canvas.get_pixel(x, y).a > 0.5: n += 1
	if n != 1: errors += 1; print("BŁĄD pojedynczy punkt ", n)
	_line(color, 5, 50, 15, 50, 1)
	if canvas.get_pixel(10, 51).a < 0.5 or canvas.get_pixel(10, 52).a > 0.5: errors += 1; print("BŁĄD maska")
	_line(color, -10, 5, 80, 5, 0)
	if canvas.get_pixel(0, 5).a < 0.5 or canvas.get_pixel(63, 5).a < 0.5: errors += 1; print("BŁĄD obcinanie")
	shift = true
	tool = "square"
	_shape(Vector2(2, 2), Vector2(6, 20))
	shift = false
	if canvas.get_pixel(6, 6).a < 0.5 or canvas.get_pixel(6, 10).a > 0.5: errors += 1; print("BŁĄD kwadrat z Shiftem")
	canvas.copy_from(tmp)
	var t0 := type
	_step_model(1)
	if types.size() > 1 and type == t0 and types.find(t0) < types.size() - 1: errors += 1; print("BŁĄD PgDn")
	# ostatni model (np. start z OA_PR_TYPE): PgDn bez zawijania nie zmienia modelu — wtedy PgUp nie jest cofnięciem
	if types.find(t0) == types.size() - 1 and type != t0: errors += 1; print("BŁĄD PgDn zawija")
	if type != t0:
		_step_model(-1)
		if type != t0: errors += 1; print("BŁĄD PgUp")
	slot = 2
	_action("place")
	if slots[2] == null: errors += 1; print("BŁĄD umieść")
	var tris := 0
	for c in vp_model.find_children("_oa_sticker_2_*", "MeshInstance3D", true, false):
		tris += 1
	if tris == 0: errors += 1; print("BŁĄD nakładka na podglądzie")
	if not save_sticker("_oa_test"): errors += 1; print("BŁĄD zapis")
	var back := Image.new()
	back.load_tga_from_buffer(FileAccess.get_file_as_bytes("user://Stickers/_oa_test.tga"))
	back.convert(Image.FORMAT_RGBA8)
	if back.get_pixel(15, 10) != canvas.get_pixel(15, 10) or back.get_pixel(55, 20) != canvas.get_pixel(55, 20): errors += 1; print("BŁĄD TGA")
	_action("clear")
	if not load_sticker("_oa_test") or canvas.get_pixel(15, 10).a < 0.5: errors += 1; print("BŁĄD wczytanie")
	if not load_sticker("Airfix"): errors += 1; print("BŁĄD wczytanie Airfix")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://Stickers/_oa_test.tga"))
	if palette[0] != Color8(63, 0, 0) or palette[7] != Color8(255, 204, 204) or palette[7 * 8 + 0] != Color8(0, 0, 0):
		errors += 1; print("BŁĄD paleta ", palette[0], palette[7], palette[56])
	# klawisze przycisków (Etap 83): F2 → odcinek, F6 → kwadrat, 2 → miejsce 1, Backspace → czyszczenie, Z → cofnięcie
	var kp := func(code: Key):
		for down in [true, false]:
			var ev := InputEventKey.new()
			ev.keycode = code
			ev.pressed = down
			_unhandled_key_input(ev)
	kp.call(KEY_F2)
	if tool != "line": errors += 1; print("BŁĄD klawisz F2 → %s" % tool)
	kp.call(KEY_F6)
	if tool != "square": errors += 1; print("BŁĄD klawisz F6 → %s" % tool)
	kp.call(KEY_2)
	if slot != 1: errors += 1; print("BŁĄD klawisz 2 → miejsce %d" % slot)
	canvas.set_pixel(5, 5, Color(1, 0, 0))
	kp.call(KEY_BACKSPACE)
	if canvas.get_pixel(5, 5).a > 0.5: errors += 1; print("BŁĄD Backspace")
	kp.call(KEY_Z)
	if canvas.get_pixel(5, 5).a < 0.5: errors += 1; print("BŁĄD Z (cofnięcie)")
	kp.call(KEY_1)
	print("klawisze przycisków: %d" % KEYS.size())
	print("WYNIK pokoju malowania: %d błędów" % errors)
	if OS.get_environment("OA_PR_TEST") == "quit":
		OaDisplay.quit(get_tree(), errors)
