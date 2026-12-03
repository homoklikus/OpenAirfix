# OpenAirfix — edytor domu (HouseEditor, Etap 79 — część A), docs/HOUSE_EDITOR.md.
#
# Odtworzone z Dogfighter.exe [kod]:
# - ekran (HouseEditor 0x4244f0, Render 0x424a10): 12 kafli editor_0…11 (wiersze y 0/256/384/448), pod nimi okno
#   kamery 35,35 520×310 (CcCamera::SetWindow 0x42b8d0) albo mapa piętra (0x42eb10); przyciski grupy z
#   obrazami wciśnięcia (GadButton 0x423920/0x423bc0: obraz widoczny w stanie s1, chowany w s2; wyłączony
#   przycisk rysuje obraz zastępczy), podpowiedzi (teksty 700–714), klawisze DIK, dźwięki button_down/up,
#   freecam, switch; muzyka „cd_play 3”;
# - kamera (0x42ab80): stała — cel = <pokój>_aim, przesunięcie = <pokój>_cam − aim, pochylenie (x, z ×0.5,
#   y ×1.5), obrót o idx·π/4 wokół Y (CcCoord3d::RotateByVector, Cc.dll 0x1002b9c0), zbliżenie ×0.5, położenie
#   zbliżane z min(2dt, 1), kąty z min(10dt, 1), przechył = różnica kursu ×0.2; FOV 50, odcięcie 8–500;
#   swobodna (0x42ba20) — FOV 90, odcięcie 0.25–500 (0.1 w 0x42b8d0, 0.25 po przebiegu tła 0x42b450), start w
#   <pokój>_import_aim albo aim, ruch strzałkami przy wciśniętym LPM w oknie (prędkość +1/klatkę wzdłuż osi
#   kamery, tłumienie ×max(0, 1 − dt)·0.85, przesunięcie ×min(2dt, 1)), mysz: kurs +dx·0.004, pochylenie −dy·0.004;
# - pokoje (0x42b700): wymagają węzłów <pokój>_aim i <pokój>_cam; nazwa pokoju (ROOM, tekst @NNNN) wjeżdża z
#   lewej: k = 1 po zmianie, k −= dt·k·4 (0x428cd0), tło 0xd0000030 w (83, 323 + 30k), napis aeroplane w
#   (85 − (w + 50)k, 325) (0x42b450);
# - piętra i mapa (0x42e840, 0x42e730, 0x42eb10): piętro ± → pierwszy dostępny pokój piętra, przenikanie map
#   3·dt, mapa 320×256 wyśrodkowana w oknie kamery (135, 62), szum noise1…8 po 32×32 w szarości 127 + rand>>10,
#   klik → maska .msk (320×256 bajtów = id pokoju) → pokój albo komunikat 216; mapa wyłącza przyciski 7–11;
# - okna (układy Game\Layout\He*.txt): HeExit (228, Tak/Nie), HeNewLevel (226, lista NAME światów
#   Game\Worlds\Dogfights\*.world), HeLoadLevel (217, lista User\Save\Levels\*.level, opis 218/219),
#   HeSaveLevel (221, lista + pole nazwy [A-Za-z0-9_ åäöÅÄÖøæØÆ], spacje → '_'), HePlrStartPos (222–225, gdy
#   brak HeYellow), komunikat 0x423160.
# - kolejność obiektów: lista z dopisywaniem na początek (0x4254e0), wczytanie najpierw OBJE, potem MODL
#   (0x429a20) — zapis odwraca kolejność w grupach jak oryginał (pliki z gry: MODL…, OBJE…).
# Projekt własny: zapis do user://Save/Levels (plików gry nie zmieniamy). Uproszczenia: kolizja kamery
# swobodnej z fizyką Godota (kula 0.4 jak 0x42a4d0, ale bez BSP i portali), pokój kamery swobodnej z prostopadłościanów
# siatek pokoju. Część B/C (wstawianie i edycja obiektów, ustawienia aktorów i obiektów interaktywnych) — kolejne etapy.
extends Control

const CFG := "user://openairfix.cfg"
const HE := "Graphics/Frontend/HouseEditor/"
const VIEW := Rect2(35, 35, 520, 310)
const MAP_POS := Vector2(135, 62)        # ((520 − 320)/2 + 35, (310 − 256)/2 + 35) [kod: 0x42eb10]
const DEFAULT_WORLD := "Game\\Worlds\\Dogfights\\df_1.world"

# id: [prostokąt, klawisz, tekst podpowiedzi, podpowiedź angielska, akcja przy wciśnięciu (true) / puszczeniu]
# [kod: 0x4244f0 (wyjście), 0x426be0 (kamera, mapa, pliki), 0x431570 (typy obiektów); zdarzenie 1 = wciśnięcie,
# 2 = puszczenie (0x428d50)]
const BUTTONS := {
	0: [Rect2(581, 186, 31, 37), KEY_M, 708, "Toggle on/off. House maps.", true],
	1: [Rect2(581, 133, 31, 52), KEY_KP_ADD, 709, "One floor up.", true],
	2: [Rect2(581, 224, 31, 48), KEY_KP_SUBTRACT, 710, "One floor down.", true],
	3: [Rect2(293, 418, 46, 62), KEY_1, 711, "Select new furniture.", false],
	4: [Rect2(340, 418, 47, 62), KEY_2, 713, "Select new accessory.", false],
	5: [Rect2(388, 418, 45, 62), KEY_3, 712, "Select new toy.", false],
	7: [Rect2(226, 408, 39, 38), KEY_SPACE, 704, "Toggle camera modes.", true],
	8: [Rect2(151, 405, 23, 42), KEY_LEFT, 703, "Rotate counter clockwise", true],
	9: [Rect2(175, 405, 25, 42), KEY_RIGHT, 702, "Rotate clockwise", true],
	10: [Rect2(98, 406, 36, 45), KEY_DOWN, 701, "Camera zoom.", true],
	11: [Rect2(40, 406, 38, 45), KEY_UP, 700, "Camera tilt.", true],
	12: [Rect2(458, 367, 47, 46), KEY_L, 705, "Load new house.", false],
	13: [Rect2(506, 367, 49, 46), KEY_S, 706, "Save current house.", false],
	14: [Rect2(458, 414, 47, 50), KEY_N, 707, "Create new house.", false],
	15: [Rect2(506, 414, 49, 50), KEY_ESCAPE, 714, "Exit House Editor?", false],
}
# obrazy przycisków: [nazwa, x, y, stan pokazania, stan ukrycia, obraz przycisku wyłączonego] (0x423920)
const IMAGES := {
	0: [["map_1", 576, 183, 1, 2, ""]],
	1: [["scroll_1", 576, 130, 1, 2, ""]],
	2: [["scroll_2", 576, 223, 1, 2, ""]],
	3: [["object_type_1", 288, 416, 1, 2, ""]],
	4: [["object_type_2", 338, 416, 1, 2, ""]],
	5: [["object_type_3", 386, 416, 1, 2, ""]],
	7: [["cam_free", 214, 416, 0, 0, ""]],
	8: [["cam_rot_left", 143, 395, 1, 2, ""]],
	9: [["cam_rot_right", 176, 395, 1, 2, ""], ["", 144, 416, 0, 0, "cam_rot_off"]],
	10: [["cam_zoom_1", 84, 352, 0, 0, "cam_zoom_3"], ["cam_zoom_2", 84, 352, 0, 0, "cam_zoom_4"]],
	11: [["cam_tilt_1", 24, 352, 0, 0, "cam_tilt_3"], ["cam_tilt_2", 24, 352, 0, 0, "cam_tilt_4"]],
	12: [["housebuttons_1", 449, 352, 1, 2, ""]],
	13: [["housebuttons_2", 449, 352, 1, 2, ""]],
	14: [["housebuttons_3", 449, 352, 1, 2, ""]],
	15: [["housebuttons_4", 449, 352, 1, 2, ""]],
}
const SOUNDS := {7: "freecam", 10: "switch", 11: "switch"}   # dźwięk stanu 1; pozostałe button_down / button_up

var game_dir := ""
var language := "Polski"
var texts := {}
var mouse := Vector2(-1, -1)
var tip_time := 0.0
var snd: OaSound
var cheat_extra := false      # kod „extra” (0x42472d): New pokazuje też Game\Worlds\*.world, Load — „Add objects only”
var cheat_freerotate := false # kod „freerotate” (Etap 266)
# Kody edytora (Etap 266, R105) [kod]: konstruktor 0x4244f0 rejestruje AfCheat::AddCheat „extra” (0) i „freerotate” (1)
# (0x42472d / 0x424740), destruktor RemoveCheat (0x42481b / 0x424828); CheatCode (0x425060): flaga +0x4bc + id := 1
# (odczyt 0x425080), potem wywołanie vtable[0](−1) obiektu przekazanego do konstruktora (0x414162, +0x18) — skutku
# nie odczytałem [nieodczytane]. Wcześniej port: tylko flaga `--extra` [projekt własny — zostaje jako skrót testowy].
var cheat := _new_cheat()

static func _new_cheat() -> OaCheat:
	var c := OaCheat.new()
	c.add("extra", 0)
	c.add("freerotate", 1)
	return c

func _cheat_code(id: int) -> void:
	if id == 0:
		cheat_extra = true
	else:
		cheat_freerotate = true

# przyciski
var enabled := {}             # id → bool (+0x30)
var img_vis := {}             # id → [bool…]
var held_btn := -1            # przycisk trzymany myszą
var key_held := {}            # id → true (klawisz trzymany)

# dom i poziom
var world_path := ""
var bsp_ok := PackedByteArray()   # Etap 170: świat kolizji BSP (OaAircraft) — pokój i → ma węzły _aim/_cam (0x42b640)
var bsp_room := -1                # pokój kuli kamery swobodnej (indeks świata kolizji)
var bsp_portal_pts := {}          # test: [pokój, pokój docelowy] → środek trójkątów portalu
var bsp_portal_tris := []         # Etap 171: pokój → [trójkąty portalu (Godot), pokoje docelowe]
var portal_sig := ""
var bsp_geo := []                 # Etap 187: pokój → {tris, surface, portal} statycznego BSP (Godot, świat) — rzutnik znacznika
var marker_proj: MeshInstance3D = null   # Etap 187: znacznik CcProjector +0x4a8 (rzut na wielokąty pokoju)
var _marker_sig := ""
var bsp_room_center := PackedVector3Array()   # Etap 174: środek trójkątów statycznych pokoju (strona portalu)
var portal_mask: MeshInstance3D = null
var portal_mask2: MeshInstance3D = null   # Etap 185: drugi poziom portali (szablon 2)
var _p2_cand := 0   # diagnostyka OA_HE_PORTAL2: kandydaci 2. poziomu przed przycięciem
var world := {}               # OaHouseLevel.parse_world
var level_path := ""          # +0x4b4 — nazwa wczytanego / zapisanego poziomu
var objects: Array = []       # lista obiektów (głowa = indeks 0, jak lista 0x4254e0)
var ias: Array = []
var masks: Array = []         # PackedByteArray 320×256 na piętro
var floor_cur := 0            # +0x550
var floor_prev := 0           # +0x54c
var fade := 1.0               # +0x554
var map_on := false           # +0x504
var room := ""                # bieżący pokój kamery
var room_title := ""          # +0x4bc
var title_k := 0.0            # +0x4c0
var room_aabb := {}           # pokój → AABB siatek (Godot)

# kamera (układ Godota; kąty w konwencji gry: pitch +0xd0, yaw +0xd4, roll +0xd8)
var vp: SubViewport
var vp_root: Node3D
var cam: Camera3D
var light: OmniLight3D
var house: Node3D
var obj_root: Node3D
var aim := Vector3.ZERO       # +0x4c4
var cam_ofs_src := Vector3.ZERO  # +0x4d0 (położenie <pokój>_cam)
var free_start := Vector3.ZERO   # +0x480
var cam_pos := Vector3.ZERO
var pitch := 0.0
var yaw := 0.0
var roll := 0.0
var rot_idx := 0              # +0x46c
var tilt := false             # +0x470
var zoom := false             # +0x471
var free := false             # +0x472
var look := false             # +0x473
var vel := Vector3.ZERO       # +0x474
var ball: SphereShape3D

# okna
var window := ""              # "" | exit | new | load | save | startpos | message
var win_items: Array = []     # [tekst, wartość]
var win_sel := -1
var win_first := 0
var win_text := ""
var win_info := ""
var message := ""
var _hit := {}
var pressed_btn := ""
var edit: LineEdit

# część B (Etap 80)
var catalog: Array = []       # szablony obiektów (0x431cc0)
var sel_type := 0
var sel_tabs: Array = []
var sel_items := {}
var sel_tab := 0
var sel_last := {}             # typ → ścieżka szablonu ostatnio wybranego obiektu (+0x474[typ] → +0xc, Etap 258)
var prev_vp: SubViewport
var prev_cam: Camera3D
var prev_model: Node3D
var prev_center := Vector3.ZERO
var held := {}                # obiekt trzymany (+0x4f8)
var held_node: Node3D
var held_move := Vector3.ZERO # +0x490…0x498
var held_yaw := 0.0           # +0x4b0
var held_valid := true        # +0x48c
var marker: MeshInstance3D
var held_new := false         # obiekt nowy (bez zapamiętanego położenia +0x58)
var held_snap := {}           # zapamiętane położenie (0x425b20) — Esc przywraca (0x425b70)
var snap_test := false        # test: krok π/4 bez wciśniętego Shiftu

# część C (Etap 81)
var door_angles := {}
var dark_rooms := {}          # pokój → ciemny (+0x4c, wyłączony włącznik)
var ia_mesh_cache := {}
var cfg_ia := {}
var cfg_vals: Array = []
var cfg_obj := {}
var cfg_actor := {}
var cfg_field := ""

func _ready() -> void:
	add_child(preload("res://scripts/side_fill.gd").new())   # Etap 279 (E2): pasy boczne na ekranach szerszych niż 4:3 [rozszerzenie]
	if OS.has_environment("OA_KEYS") and not Engine.has_meta("oa_key_feeder"):
		Engine.set_meta("oa_key_feeder", true)
		get_tree().root.add_child.call_deferred(load("res://tests/key_feeder.gd").new())
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		game_dir = String(cfg.get_value("gra", "katalog", ""))
		language = String(cfg.get_value("gra", "jezyk", language))
	for a in Array(OS.get_cmdline_user_args()):
		if a.begins_with("--game="): game_dir = a.substr(7)
		if a == "--extra": cheat_extra = true
	OaUi.setup(game_dir, language)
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
	focus_mode = Control.FOCUS_ALL
	snd = OaSound.new()
	add_child(snd)
	OaSound.music(get_tree(), 3)    # „cd_play 3” (0x424583) [kod]
	for id in BUTTONS:
		enabled[id] = true
		var v := []
		for im in IMAGES.get(id, []):
			v.append(false)
		img_vis[id] = v
	_set_image(9, "cam_rot_off")      # obraz wyłączonego obrotu widoczny od startu (0x4270e2)
	_set_image(11, "cam_tilt_1")
	_set_image(10, "cam_zoom_1")
	edit = LineEdit.new()
	edit.visible = false
	edit.max_length = 255
	edit.text_changed.connect(_on_edit)
	edit.text_submitted.connect(func(_s): _win_button("ok"))
	edit.gui_input.connect(_edit_input)
	OaUi.gad_text_edit(edit)   # Etap 226 (R64): GadTextEdit::Input
	add_child(edit)
	ball = SphereShape3D.new()
	ball.radius = 0.4
	_setup_view()
	# Etap 272 (R115) [kod 0x429a95…0x429c48]: ProgressInit (tło z menu), ProgressRange(0, 50) — dom (0x429c80),
	# ProgressRange(50, 100) — katalog obiektów z ProgressUpdatef(ftol(i / n · 100), „Furnishing %s”) po każdym, ProgressExit
	var bg := int(Engine.get_meta("oa_loading_idx", 0))
	if bg <= 0:
		bg = RandomNumberGenerator.new().randi_range(1, 25)
	var ld := OaLoading.begin(self, bg)
	var vp := get_viewport()
	var d3 := vp.disable_3d
	if ld:
		vp.disable_3d = true
		ld.set_range(0, 50)
	var start := OS.get_environment("OA_HE_LEVEL") if OS.has_environment("OA_HE_LEVEL") else ""
	if start != "":
		_load_catalog(null)   # poziom z pliku: szablony obiektów potrzebne przy budowie (port), pasek bez zmian
		load_level(start, true)
	else:
		new_house(OS.get_environment("OA_HE_WORLD") if OS.has_environment("OA_HE_WORLD") else DEFAULT_WORLD)
	if ld:
		ld.set_range(50, 100)
	_load_catalog(ld)
	if ld:
		vp.disable_3d = d3
		ld.end()
	if Engine.has_meta("oa_loading_idx"):
		Engine.remove_meta("oa_loading_idx")
	if OS.has_environment("OA_HE_WINDOW"):
		_open.call_deferred(OS.get_environment("OA_HE_WINDOW"))
	if OS.has_environment("OA_HE_SELECT"):   # test: okno wyboru obiektu (0 meble, 1 akcesoria, 2 zabawki)
		_open_select.call_deferred(int(OS.get_environment("OA_HE_SELECT")))
	if OS.has_environment("OA_HE_CREATE"):   # test: nowy trzymany obiekt z szablonu
		create_object.call_deferred(OS.get_environment("OA_HE_CREATE"))
	if OS.has_environment("OA_HE_IACLICK"):   # test: klik w obiekt interaktywny nr n
		(func(): ia_click(ias[int(OS.get_environment("OA_HE_IACLICK"))])).call_deferred()
	if OS.has_environment("OA_HE_ACTOR"):     # test: okno ustawień pierwszego aktora
		(func(): open_actor(objects.filter(func(x): return x["kind"] == "MODL")[0])).call_deferred()
	if OS.has_environment("OA_HE_MOUSE"):
		var v := OS.get_environment("OA_HE_MOUSE").split(",")
		mouse = Vector2(float(v[0]), float(v[1]))
	if OS.has_environment("OA_HE_TEST"):
		_self_test.call_deferred()
	if OS.has_environment("OA_HE_ROOM"):   # Etap 171: pokój startowy kamery (test zrzutów)
		var rr := OS.get_environment("OA_HE_ROOM")
		(func(): if _set_room(rr): cam_pos = aim + (cam_ofs_src - aim)).call_deferred()
	if OS.has_environment("OA_HE_PORTAL2"):   # Etap 185: diagnostyka — poziomy portali z kamery stałej każdego pokoju
		(func():
			await get_tree().create_timer(2.0).timeout
			print("PORTAL2 start: pokoi %d, bsp %d, kamera %s" % [world.get("rooms", []).size(), bsp_ok.size(), cam != null])
			for rr in world.get("rooms", []):
				if not _set_room(String(rr["name"])) or bsp_room < 0:
					continue
				var spots := [["cam", cam_ofs_src], ["środek", bsp_room_center[bsp_room]]]
				var ptr: PackedVector3Array = bsp_portal_tris[bsp_room][0]
				for k in range(0, ptr.size(), 3):
					var pc := (ptr[k] + ptr[k + 1] + ptr[k + 2]) / 3.0
					for f in [0.5, 0.9, -0.5, -1.0, -1.5]:
						spots.append(["portal%d@%.1f" % [k / 3, f], bsp_room_center[bsp_room].lerp(pc, f)])
				for sp in spots:
					var where: String = sp[0]
					cam.global_position = sp[1]
					_p2_cand = 0
					var lv := _portal_levels()
					var l2: Array = (lv["rooms"] as Dictionary).keys().filter(func(k): return int(lv["rooms"][k]) == 2)
					print("PORTAL2 %s/%s %s %s: poziomy %s, maska2 %d tr." % [String(world.get("name", "")), room, where, str(cam.global_position), str(lv["rooms"]), (lv["mask2"] as PackedVector3Array).size() / 3] + (" ← 2. POZIOM %s" % str(l2) if l2.size() > 0 else ""))
			get_tree().quit()).call_deferred()
	if OS.has_environment("OA_HE_MAPDUMP"):   # Etap 176: punkt mapy (ekran 640×480) każdego pokoju — do klików w Wine
		(func():
			var acc := {}
			for y in 256:
				for x in 320:
					var id: int = masks[floor_cur][y * 320 + x] if masks[floor_cur].size() > 0 else 0
					if id >= 128: id -= 256
					if id == 0: continue
					var a: Array = acc.get(id, [0.0, 0.0, 0])
					a[0] += x; a[1] += y; a[2] += 1
					acc[id] = a
			for rr in world.get("rooms", []):
				var a = acc.get(int(rr["id"]), null)
				if a != null:
					print("MAPA %s id=%d punkt=%s n=%d" % [rr["name"], int(rr["id"]), MAP_POS + Vector2(a[0] / a[2], a[1] / a[2]), a[2]])
		).call_deferred()
	if OS.has_environment("OA_HE_FREE"):   # Etap 175: kamera swobodna na starcie (zrzuty porównawcze z Wine)
		toggle_free.call_deferred()
	if OS.has_environment("OA_HE_SHOT"):   # Etap 171: zrzut okna po 2 s (porównania z Wine) i wyjście
		_shot_and_quit.call_deferred(OS.get_environment("OA_HE_SHOT"))

func _on_edit(s: String) -> void:
	if window == "actor" and cfg_field != "":
		cfg_actor[cfg_field.substr(2)] = s
	else:
		win_text = _filter_name(s)
		edit.text = win_text
		edit.caret_column = win_text.length()
	queue_redraw()

func T(id: int, fb: String) -> String:
	return String(texts.get(str(id), fb)) if id >= 0 else fb

# napis „@NNNN” z plików gry → tekst NNNN
func _text(s: String) -> String:
	if s.begins_with("@") and s.substr(1).is_valid_int():
		return T(int(s.substr(1)), s)
	return s

# ------------------------------------------------------------------ widok 3D

func _setup_view() -> void:
	vp = SubViewport.new()
	vp.size = Vector2i(520, 310)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	vp_root = Node3D.new()
	vp.add_child(vp_root)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# Etap 172: tło czarne — sterownik gtDirect3D czyści ekran na czarno (Clear 0, Etap 126) [kod]; w Wine poza domem
	# czerń (0, 0, 0) [pomiar `work/pomiary/etap172/wine_edytor_obrot.png`] (wcześniej szare tło portu [projekt własny])
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.7
	env.environment = e
	vp_root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	vp_root.add_child(sun)
	cam = Camera3D.new()
	cam.keep_aspect = Camera3D.KEEP_WIDTH   # CcCamera: ogniskowa z szerokości okna (jak pokój malowania) [kod]
	vp_root.add_child(cam)
	cam.current = true
	# światło za kamerą (+0x4e0, zasięg 5…9 z 0x42b8d0): z archiwum gry działa jak CcLight w wierzchołkach (OaObjLight,
	# `_lights_for`, Etap 173) [kod]; ten OmniLight3D, słońce i otoczenie oświetlają tylko tryb bez archiwum — z archiwum
	# 0 z 378 powierzchni ma materiał cieniowany przez Godota (pomiar Etapu 264, `OA_E264_LIT`) [uproszczenie bez archiwum]
	light = OmniLight3D.new()
	light.omni_range = 9.0
	light.light_energy = 0.8
	vp_root.add_child(light)
	_cam_params()

func _cam_params() -> void:
	# 0x42b8d0: swobodna — odcięcie 0.1 (0.25 po przebiegu tła), FOV 90; stała — odcięcie 8, FOV 50; dal 500 [kod]
	cam.near = 0.25 if free else (float(OS.get_environment("OA_HE_NEAR")) if OS.has_environment("OA_HE_NEAR") else 8.0)   # OA_HE_NEAR: test Etapu 185
	cam.far = 500.0
	cam.fov = 90.0 if free else 50.0

func _clear_house() -> void:
	if house:
		house.queue_free()
		house = null
	if backdrop:
		backdrop.queue_free()
		backdrop = null
	if obj_root:
		obj_root.queue_free()
		obj_root = null
	room_aabb.clear()

# Etap 172 (R60): tło domu z chunku BCKD pliku .world [kod, Dogfighter.exe]:
# - wczytanie (0x429f59…0x429fbb): GetChunkByID('BCKD') → nazwa sceny, AddSearchPath(Graphics\Backdrops\textures),
#   CcRoom::LoadScene, węzeł „backdrop” → +0x4f0;
# - co klatkę (0x42b2ca…0x42b433): położenie węzła (+0x94) = położenie kamery (+0x84), a w siatkach clouds0, clouds1, …
#   druga współrzędna mapowania każdego narożnika (+0x4/+0xc/+0x14) += 0.05·dt, zawijana o 1;
# - rysowanie (0x42b470…0x42b549): tylko w trybie swobodnym (+0x472 ≠ 0): najpierw tło (pokój sceny tła, odcięcie
#   0.25…10000, Render(false)), potem dom (0.25…500, Render(true)); w trybie stałym bez tła.
# Port: wspólny OaBackdrop (scripts/backdrop.gd, Etap 173) — scena tła w położeniu kamery, głębia w paśmie tuż przy
# dalszej płaszczyźnie (dom zawsze przed tłem jak po osobnym przebiegu) [projekt własny: zamiast drugiego Render].
var backdrop: Node3D = null

func _load_backdrop(path: String) -> void:
	if vp_root == null:
		return
	backdrop = OaBackdrop.create(path)
	if backdrop:
		vp_root.add_child(backdrop)
		backdrop.visible = free

func _update_backdrop(dt: float) -> void:
	if backdrop == null:
		return
	backdrop.visible = free
	OaBackdrop.update(backdrop, cam.global_position, dt)

# Etap 173 (R30): oświetlenie jak w misji — obiekty domu niepomalowane przy wczytaniu (`ccf_runtime_lit`) i meble
# światłami pokoju wzorem Cc (OaObjLight, shader obj_vertex_light; render Cc 0x10017d63…, AddAffectingLights
# 0x10021150) [kod]. Edytor nie maluje świata przy wczytaniu (VertexPaint woła tylko NfMission, AfEngine 0x1002e842),
# więc meble statyczne (0xF0B0 → +0x19a) zostają przy kolorze bazowym bez świateł poziomu (AddAffectingLights pomija
# światła +0x154 dla +0x19a, Etap 140; wszystkie 203 światła mają 0xF0B0 = 1 — pomiar Etapu 137) [kod + pomiar]. Światło kamery +0x4e0 (0x42b930…0x42b980: kolor 1, natężenie 1,
# promień 5…9; włączane w ciemnym pokoju, 0x42ab80) [kod] — dokładane do świateł pokoju kamery. Wcześniej meble
# oświetlał Godot (otoczenie 0.7 + słońce) [projekt własny].
var room_lights := {}        # pokój → światła wierzchołkowe (OaObjLight.room_lights)
var _obj_light_t := 0.0

func _setup_room_lights() -> void:
	room_lights = {}
	if house == null or String(world.get("ccf", "")) == "":
		return
	var xf: Transform3D = house.global_transform if house.is_inside_tree() else Transform3D()
	room_lights = OaObjLight.room_lights(OaUi.read(String(world["ccf"])), xf)["lights"]
	if room_lights.is_empty():
		return
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var ex = m.get_meta("extras") if m.has_meta("extras") else null
		if not (ex is Dictionary and ex.get("ccf_runtime_lit", false)) or m.mesh == null:
			continue
		if OaObjLight.convert_mesh(m, true) > 0:
			m.set_meta("oa_lit_room", String(ex.get("room", "")))
			OaObjLight.set_list([m], _lights_for(String(ex.get("room", ""))))

func _cam_light() -> Dictionary:
	return {"pos": cam.global_position if cam else cam_pos, "col": Vector3.ONE, "inner": 5.0, "range": 9.0, "inten": 1.0}

func _lights_for(r: String) -> Array:
	var l: Array = room_lights.get(r, []).duplicate()
	if dark_rooms.get(r, false) and r == room:
		l.append(_cam_light())
	return l

# co 0.1 s: nowe / przeniesione meble (materiały i zestaw świateł pokoju), w ciemnym pokoju — światło kamery
func _update_obj_lights(dt: float) -> void:
	if room_lights.is_empty():
		return
	_obj_light_t -= dt
	if _obj_light_t > 0.0:
		return
	_obj_light_t = 0.1
	var dark: bool = dark_rooms.get(room, false)
	if obj_root:
		for n in obj_root.get_children():
			var r := String(n.get_meta("room", ""))
			var meshes := n.find_children("*", "MeshInstance3D", true, false)
			var conv := 0
			for mi in meshes:
				conv += OaObjLight.convert_mesh(mi, false)
			if conv == 0 and String(n.get_meta("oa_lit_room", "\u0001")) == r and not (dark and r == room):
				continue
			n.set_meta("oa_lit_room", r)
			for mi in meshes:
				var ex = mi.get_meta("extras") if mi.has_meta("extras") else null
				var stat: bool = ex is Dictionary and bool(ex.get("ccf_static", false))
				var l := _lights_for(r)
				if stat:   # +0x19a: bez świateł poziomu; światło kamery (+0x154 = 0) działa
					l = [_cam_light()] if dark and r == room else []
				OaObjLight.set_list([mi], l)
	if house and (dark or bool(get_meta("oa_was_dark", false))):
		for mi in house.find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta("oa_lit_room"):
				OaObjLight.set_list([mi], _lights_for(String(mi.get_meta("oa_lit_room"))))
	set_meta("oa_was_dark", dark)

# Nowy dom (0x429c80 z czyszczeniem obiektów): świat, pokoje, mapy, pierwszy dostępny pokój.
func new_house(path: String) -> bool:
	var wb := OaUi.read(path)
	var w := OaHouseLevel.parse_world(wb)
	if w.is_empty():
		_message("Brak świata " + path)
		return false
	_clear_house()
	if not held.is_empty():
		_release_hold()
	world_path = path
	world = w
	objects = []
	ia_mesh_cache.clear()
	ias = OaHouseLevel.world_interactives(path)   # 0x42df50 [kod]
	level_path = ""
	var res := OaHouseLevel.model_path(path)
	# Etap 175: edytor nie maluje świata (VertexPaint woła tylko NfMission) — kolory narożników z pliku:
	# `converted/worlds_editor` (ccf2gltf 0.6.9 --file-colors); bez nich — wersja misji [uproszczenie]
	var res_ed := res.replace("res://converted/worlds/", "res://converted/worlds_editor/")
	if res != "" and res_ed != res and ResourceLoader.exists(res_ed):
		res = res_ed
	if res != "":
		var ps: PackedScene = load(res)
		if ps:
			house = ps.instantiate()
			vp_root.add_child(house)
			# Etap 171: kolory narożników mnożą teksturę jak w misji (OaPrelit, gtDirect3D MODULATE 0x100042da) [kod] —
			# edytor tego nie robił (ściany i podłoga pełną jasnością tekstury; porównanie z Wine)
			OaPrelit.fix(house)
			_unpainted_base(house)
			preload("res://scripts/mission_game.gd")._hide_ccf_hidden(house)   # Etap 173: +0x199 = 0 → niewidoczne
			preload("res://scripts/mission_game.gd")._hide_covered_duplicates(house)   # Etap 174: późniejszy wygrywa
			_house_collision()
			_world_bsp(path)
	_load_backdrop(String(w.get("backdrop", "")))
	_setup_room_lights()
	obj_root = Node3D.new()
	vp_root.add_child(obj_root)
	masks = []
	for fl in world["floors"]:
		var m := OaUi.read(fl["mask"])
		masks.append(m if m.size() >= 0x14000 else PackedByteArray())
	floor_cur = 0
	floor_prev = 0
	fade = 1.0
	_ia_apply_all()
	# pierwszy pokój z listy ROOM, który ma węzły aim/cam (0x429c80) [kod]
	for r in world["rooms"]:
		if _set_room(r["name"]):
			cam_pos = free_start
			break
	return true

func _house_collision() -> void:
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var ex = mi.get_meta("extras", null)
		if ex is Dictionary and ex.has("room"):
			var box: AABB = mi.global_transform * mi.get_aabb() if mi.is_inside_tree() else mi.get_aabb()
			room_aabb[ex["room"]] = room_aabb[ex["room"]].merge(box) if room_aabb.has(ex["room"]) else box
		mi.create_trimesh_collision()

# Etap 170: BSP domu z pliku świata (te same dane co w misji — OaMission.world_collision albo
# res://converted/collision/<świat>.json) dla kuli kamery swobodnej i śledzenia pokoju przez portale (0x42a4d0) [kod].
func _world_bsp(path: String) -> void:
	OaAircraft.clear_collision_bodies()
	bsp_ok = PackedByteArray()
	bsp_room = -1
	bsp_portal_tris = []
	var d: Dictionary = {}
	if OaUi.mission and OaUi.mission.has_method("world_collision"):
		d = OaUi.mission.world_collision(path)
	if d.is_empty() or d.has("error"):
		var name := path.replace("\\", "/").get_file().get_basename().to_lower()
		var fp := ProjectSettings.globalize_path("res://converted/collision/%s.json" % name)
		if not FileAccess.file_exists(fp):
			return
		var j = JSON.parse_string(FileAccess.get_file_as_string(fp))
		if not (j is Dictionary):
			return
		d = preload("res://scripts/mission_game.gd")._collision_from_json(j)
	var xf: Transform3D = house.global_transform if house and house.is_inside_tree() else Transform3D()
	bsp_geo = []
	for i in d["rooms"].size():
		var st: Dictionary = d["static"][i]
		bsp_geo.append({"tris": xf * PackedVector3Array(st["tris"]), "surface": PackedInt32Array(st["surface"]),
			"portal": PackedInt32Array(st["portal"])})
		OaAircraft.world_add_room(d["rooms"][i], xf * PackedVector3Array(st["tris"]), PackedInt32Array(st["surface"]),
			PackedInt32Array(st["portal"]))
	bsp_room_center = PackedVector3Array()
	for i in d["rooms"].size():
		var sp := xf * PackedVector3Array(d["static"][i]["tris"])
		var c := Vector3.ZERO
		for v in sp:
			c += v
		bsp_room_center.append(c / maxf(1.0, sp.size()))
	for i in d["rooms"].size():
		var pb: Dictionary = d["portal_bsp"][i]
		OaAircraft.world_set_room_portals(i, xf * PackedVector3Array(pb["tris"]), PackedInt32Array(pb["portal"]))
		var pt := xf * PackedVector3Array(pb["tris"])
		var tg := PackedInt32Array(pb["portal"])
		bsp_portal_tris.append([pt, tg])
		for k in tg.size():
			var key := [i, tg[k]]
			var acc: Array = bsp_portal_pts.get(key, [Vector3.ZERO, 0])
			acc[0] += pt[k * 3] + pt[k * 3 + 1] + pt[k * 3 + 2]
			acc[1] += 3
			bsp_portal_pts[key] = acc
	bsp_ok.resize(d["rooms"].size())
	for i in d["rooms"].size():
		bsp_ok[i] = 1 if room_ok(String(d["rooms"][i])) else 0

func _null(n: String) -> Node3D:
	return house.find_child(n, true, false) as Node3D if house else null

# 0x42b640 / 0x42b700: pokój dostępny, gdy świat ma <pokój>_aim i <pokój>_cam [kod]
func room_ok(r: String) -> bool:
	return _null(r + "_aim") != null and _null(r + "_cam") != null

func _set_room(r: String) -> bool:
	var a := _null(r + "_aim")
	var c := _null(r + "_cam")
	if a == null or c == null:
		return false
	aim = a.global_position
	cam_ofs_src = c.global_position
	var ia := _null(r + "_import_aim")
	free_start = ia.global_position if ia else aim
	room = r
	if bsp_ok.size() > 0:
		bsp_room = OaAircraft.world_room_index(r)
	# 0x42e9e0: napis pokoju i piętro (gdy piętro ma mapę) [kod]
	for rr in world.get("rooms", []):
		if rr["name"] == r:
			room_title = _text(rr["text"])
			if _floor_has_map(floor_cur):
				floor_cur = int(rr["floor"])
			break
	title_k = 1.0
	_room_visibility()
	return true

# Etap 175: edytor nie maluje świata, a FreezeAll (0x429e9f) zamraża obiekty (+0x19a) — obiekt bez farby w pliku
# (np. drzwi kuchni df_1) gra rysuje kolorem podstawowym materiału (color1, chunk 0x2140): drzwi w Wine ≈ 0.2 jasności
# tekstury = color1 0.2 [pomiar work/pomiary/etap175/por_drzwi12.png, zgodny z color1 = 0.2 w danych]. Port: tekstura × color1 bez świateł.
func _unpainted_base(root: Node) -> int:
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var ex = m.get_meta("extras", {})
		if m.mesh == null or (ex is Dictionary and bool(ex.get("ccf_runtime_lit", false))):
			continue
		for i in m.mesh.get_surface_count():
			var bm := m.get_active_material(i) as BaseMaterial3D
			if bm == null:
				continue
			var mex = bm.get_meta("extras") if bm.has_meta("extras") else {}
			if not (mex is Dictionary) or int(mex.get("ccf_paint_mode", 0)) == 0 or not (mex.get("ccf_color1", null) is Array):
				continue
			if m.mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR] != null:
				continue
			var ca: Array = mex["ccf_color1"]
			var nm := bm.duplicate() as BaseMaterial3D
			nm.vertex_color_use_as_albedo = false
			nm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			nm.albedo_color = Color(float(ca[0]), float(ca[1]), float(ca[2]), bm.albedo_color.a)
			m.set_surface_override_material(i, nm)
			n += 1
	return n

# CcCamera::SetRoom + Render (0x42b700, 0x42b450): obraz zaczyna się w pokoju kamery i sąsiednie pokoje widać
# tylko przez portale; kamera stała stoi zwykle poza pokojem (odcięcie 8). Tu: w trybie stałym rysowane są
# siatki i obiekty bieżącego pokoju oraz (Etap 171) siatki pokoi za portalami w obrysie portali — _portal_rooms.
func _room_visibility() -> void:
	var lv := _portal_levels()
	var through: Dictionary = lv["rooms"]
	if OS.has_environment("OA_HE_PICK") and not free and bsp_room >= 0 and bsp_room < bsp_portal_tris.size():   # diagnostyka Etapu 174
		print("PORTAL room=%d cam=%s all=%d front=%d through=%s" % [bsp_room, cam.global_position if cam else Vector3.ZERO,
			PackedInt32Array(bsp_portal_tris[bsp_room][1]).size(), PackedInt32Array(_portal_front()[1]).size(), through.keys()])
	_portal_mask_update(through)
	_portal_mask2_update(lv["mask2"])
	if house:
		for mi in house.find_children("*", "MeshInstance3D", true, false):
			var ex = mi.get_meta("extras", null)
			var r: String = String(ex["room"]) if ex is Dictionary and ex.has("room") else ""
			# Etap 186: także kamera swobodna — Cc rysuje od pokoju kamery przez portale (0x42b48c GetRoom → SetRoom,
			# RenderRoom 0x1001c6a0) [kod]; cały dom tylko bez danych BSP (pokój kamery nieznany) [uproszczenie]
			var whole := free and bsp_room < 0
			var behind := not whole and r != "" and r != room and through.has(r)
			if (ex is Dictionary and bool(ex.get("ccf_hidden", false))) or mi.has_meta("oa_covered"):   # Etap 173 / 174
				mi.visible = false
				continue
			mi.visible = whole or r == "" or r == room or behind or (OS.has_environment("OA_HE_ROOMS") and r in OS.get_environment("OA_HE_ROOMS").split(","))
			_stencil_materials(mi, int(through[r]) if behind else 0)
	# Etap 186: obiekty pokoi za portalami — pętla RenderRoom rysuje obiekty każdego odwiedzonego pokoju (0x1001d9c2 →
	# 0x10020d30), w obrysie portalu [kod]; port: siatki obiektu z testem szablonu poziomu pokoju
	if obj_root:
		var whole_o := free and bsp_room < 0
		for n in obj_root.get_children():
			var orr := String(n.get_meta("room", ""))
			var lvl := int(through.get(orr, 0)) if not whole_o and orr != room and n != held_node else 0
			n.visible = whole_o or orr == room or n == held_node or lvl > 0
			for omi in n.find_children("*", "MeshInstance3D", true, false):
				_stencil_materials(omi, lvl)
		if OS.has_environment("OA_HE_OBJDBG"):   # diagnostyka Etapu 186
			var cnt := {}
			for n in obj_root.get_children():
				if n.visible:
					var key := "%s/%s" % [String(n.get_meta("room", "")), "poziom %d" % (int(through.get(String(n.get_meta("room", "")), 0)) if String(n.get_meta("room", "")) != room else 0)]
					cnt[key] = int(cnt.get(key, 0)) + 1
			print("OBJDBG pokój=%s swobodna=%s przez portale=%s widoczne obiekty=%s" % [room, free, str(through), str(cnt)])

# Etap 171: CcCamera::RenderRoom (Cc 0x1001c6a0) rysuje pokój kamery, a dla każdego portalu (+0x13c) — rekurencyjnie
# pokój docelowy przycięty do kształtu portalu na ekranie (CcScreenClip, vtable +0x10; głębokość + 1, 0x1001de13) [kod].
# Port: jeden poziom — trójkąty portali pokoju kamery zapisują bufor szablonu (1), pokoje docelowe rysowane tylko tam,
# gdzie szablon = 1 (materiały przezroczyste z testem szablonu, po masce). Etapy 185–186: drugi poziom portali i obiekty
# pokoi docelowych jak RenderRoom [kod] (dawne uproszczenie „jeden poziom, bez obiektów”).
func _portal_rooms() -> Dictionary:
	var out := {}
	if free or bsp_room < 0 or bsp_room >= bsp_portal_tris.size():
		return out
	for t in PackedInt32Array(_portal_front()[1]):
		if t >= 0 and t != bsp_room:
			out[OaAircraft.world_room_name(t)] = true
	return out

# Etap 174: tylko trójkąty portalu, przed którymi stoi kamera — po tej samej stronie płaszczyzny co wnętrze pokoju
# kamery. Kamera stała stoi poza pokojem (odcięcie 8); portal w ścianie bliżej kamery prowadzi wtedy do pokoju między
# kamerą a pokojem i w grze go nie widać (zrzut z Wine: ściana kuchni w miejscu drzwi jadalni,
# work/pomiary/etap174/por_portal_4.png) [pomiar; warunek z kodu RenderRoom — Etap 176: rekurencja przy niepustym przycięciu, strona portalu]
func _portal_front() -> Array:
	return _front_tris(bsp_room)

func _front_tris(r: int) -> Array:
	var pt: PackedVector3Array = bsp_portal_tris[r][0]
	var tg := PackedInt32Array(bsp_portal_tris[r][1])
	if cam == null or r >= bsp_room_center.size():
		return [pt, tg]
	var cpos := cam.global_position
	var rc := bsp_room_center[r]
	var opt := PackedVector3Array()
	var otg := PackedInt32Array()
	for k in tg.size():
		var a := pt[k * 3]
		var n := (pt[k * 3 + 1] - a).cross(pt[k * 3 + 2] - a)
		if n.length_squared() < 1e-12:
			continue
		if signf(n.dot(cpos - a)) != signf(n.dot(rc - a)):
			continue
		opt.append_array([a, pt[k * 3 + 1], pt[k * 3 + 2]])
		otg.append(tg[k])
	return [opt, otg]

# Etap 185: drugi poziom portali jak RenderRoom — rekurencja głębokość + 1 (0x1001de13), najwyżej 2 poziomy za pokojem
# kamery (CcCamera +0x9f0 = 2, 0x1001a25e…) [kod]; portal pokoju docelowego przycięty do kształtu portalu poprzedniego
# poziomu (CcScreenClip, dwa wywołania przycinania, pusty wynik = brak rekurencji, 0x1001dd29…0x1001dd7d) [kod].
# Port: przycięcie trójkątów portali 2. poziomu do ostrosłupa kamera–trójkąt portalu 1. poziomu (płaszczyzny przez
# kamerę i krawędzie + płaszczyzna portalu) na procesorze, bo zapis szablonu z porównaniem nie działa w gl_compatibility
# (Etap 174) [projekt własny: równoważne przycięciu na ekranie]. Wynik: pokój → poziom (1 / 2) i trójkąty maski 2.
func _portal_levels() -> Dictionary:
	var rooms := {}
	var mask2 := PackedVector3Array()
	if bsp_room < 0 or bsp_room >= bsp_portal_tris.size() or cam == null:
		return {"rooms": rooms, "mask2": mask2}
	var cpos := cam.global_position
	var f1 := _front_tris(bsp_room)
	var p1: PackedVector3Array = f1[0]
	var t1 := PackedInt32Array(f1[1])
	for k in t1.size():
		if t1[k] >= 0 and t1[k] != bsp_room:
			rooms[OaAircraft.world_room_name(t1[k])] = 1
	for k in t1.size():
		var r1 := t1[k]
		if r1 < 0 or r1 == bsp_room or r1 >= bsp_portal_tris.size():
			continue
		var a := p1[k * 3]
		var b := p1[k * 3 + 1]
		var c := p1[k * 3 + 2]
		var planes := _frustum_planes(cpos, a, b, c)
		var f2 := _front_tris(r1)
		var p2: PackedVector3Array = f2[0]
		var t2 := PackedInt32Array(f2[1])
		for j in t2.size():
			var r2 := t2[j]
			if r2 < 0 or r2 == bsp_room or r2 == r1:
				continue
			var poly := PackedVector3Array([p2[j * 3], p2[j * 3 + 1], p2[j * 3 + 2]])
			if OS.has_environment("OA_HE_PORTAL2"):
				_p2_cand += 1
			for pl in planes:
				poly = _clip_poly(poly, pl)
				if poly.size() < 3:
					break
			if poly.size() < 3:
				continue
			for q in range(1, poly.size() - 1):
				mask2.append_array([poly[0], poly[q], poly[q + 1]])
			var nm := OaAircraft.world_room_name(r2)
			if not rooms.has(nm):
				rooms[nm] = 2
	return {"rooms": rooms, "mask2": mask2}

# płaszczyzny [normalna, punkt] skierowane do wnętrza ostrosłupa kamera–trójkąt i za płaszczyznę portalu
func _frustum_planes(cp: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Array:
	var out := []
	var tri := [a, b, c]
	for i in 3:
		var e0: Vector3 = tri[i]
		var e1: Vector3 = tri[(i + 1) % 3]
		var o: Vector3 = tri[(i + 2) % 3]
		var n := (e0 - cp).cross(e1 - cp)
		if n.dot(o - cp) < 0.0:
			n = -n
		out.append([n, cp])
	var np := (b - a).cross(c - a)
	if np.dot(cp - a) > 0.0:
		np = -np
	out.append([np, a])
	return out

# Sutherland–Hodgman: część wielokąta po stronie n·(x − p) ≥ 0
func _clip_poly(poly: PackedVector3Array, pl: Array) -> PackedVector3Array:
	var n: Vector3 = pl[0]
	var p0: Vector3 = pl[1]
	var out := PackedVector3Array()
	for i in poly.size():
		var cur := poly[i]
		var nxt := poly[(i + 1) % poly.size()]
		var dc := n.dot(cur - p0)
		var dn := n.dot(nxt - p0)
		if dc >= 0.0:
			out.append(cur)
		if (dc >= 0.0) != (dn >= 0.0):
			out.append(cur + (nxt - cur) * (dc / (dc - dn)))
	return out

func _portal_mask2_update(tris: PackedVector3Array) -> void:
	if portal_mask2 == null:
		if vp_root == null or portal_mask == null:
			return
		portal_mask2 = MeshInstance3D.new()
		var m := (portal_mask.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.render_priority = 102   # po pokojach 1. poziomu (101), z testem głębokości
		m.stencil_reference = 2
		portal_mask2.material_override = m
		vp_root.add_child(portal_mask2)
	if tris.is_empty():
		portal_mask2.visible = false
		return
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = tris
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	portal_mask2.mesh = am
	portal_mask2.visible = true

func _portal_mask_update(through: Dictionary) -> void:
	if portal_mask == null:
		if vp_root == null:
			return
		portal_mask = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0, 0, 0, 0)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		# Etap 174: kolejność jak RenderRoom — pokój kamery, potem maska (z testem głębokości, więc tylko odsłonięta część
		# portalu), potem pokoje za portalem (priorytet 101). Wyższy render_priority rysuje się później [pomiar, scena
		# testowa gl_compatibility]. Priorytet −100 (maska przed pokojem kamery) odsłaniał drzwi jadalni przez ścianę
		# kuchni; zrzut z Wine pokazuje tam ścianę [pomiar work/pomiary/etap174/por_portal_4.png]
		m.render_priority = 100
		m.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
		m.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
		m.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
		m.stencil_reference = 1
		portal_mask.material_override = m
		vp_root.add_child(portal_mask)
	if through.is_empty():
		portal_mask.visible = false
		return
	var pt: PackedVector3Array = _portal_front()[0]
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pt
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	portal_mask.mesh = am
	portal_mask.visible = true

func _stencil_materials(mi: MeshInstance3D, level: int) -> void:
	if mi.mesh == null:
		return
	if level > 0 and mi.has_meta("oa_stencil") and int(mi.get_meta("oa_stencil")) != level:
		_stencil_materials(mi, 0)   # zmiana poziomu: najpierw przywrócenie materiałów
	if level <= 0:
		if mi.has_meta("oa_stencil"):
			# Etap 174: przywrócenie wcześniejszych nadpisań (np. shader świateł pokoju), nie kasowanie wszystkich
			var orig: Array = mi.get_meta("oa_orig_mats", [])
			for i in mi.mesh.get_surface_count():
				mi.set_surface_override_material(i, orig[i] if i < orig.size() else null)
			mi.remove_meta("oa_stencil")
		return
	if mi.has_meta("oa_stencil"):
		return
	var orig2: Array = []
	for i in mi.mesh.get_surface_count():
		orig2.append(mi.get_surface_override_material(i))
	mi.set_meta("oa_orig_mats", orig2)
	var mkey := "oa_stencil_mats%d" % level
	var mats: Array = mi.get_meta(mkey) if mi.has_meta(mkey) else []
	if mats.is_empty():
		for i in mi.mesh.get_surface_count():
			var act := mi.get_active_material(i)
			if act is ShaderMaterial and act.has_meta("oa_src"):
				# Etap 174: shader świateł pokoju (OaObjLight) — wariant przezroczysty z testem szablonu
				var v := String(act.get_meta("oa_variant", ""))
				if not v.contains("OA_ALPHA"):
					v = "OA_ALPHA" if v == "" else v + "\n#define OA_ALPHA"
				var sm := (act as ShaderMaterial).duplicate() as ShaderMaterial
				sm.shader = OaObjLight.shader(v, bool(act.get_meta("oa_nocull", false)), level)
				sm.render_priority = 99 + 2 * level   # 101 / 103
				mats.append(sm)
				continue
			var src := act as BaseMaterial3D
			if src == null:
				mats.append(null)
				continue
			var m := src.duplicate() as BaseMaterial3D
			if m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
			m.render_priority = 99 + 2 * level   # 101 / 103
			m.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
			m.stencil_flags = BaseMaterial3D.STENCIL_FLAG_READ
			m.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_EQUAL
			m.stencil_reference = level
			mats.append(m)
		mi.set_meta(mkey, mats)
	for i in mats.size():
		if mats[i] != null:
			mi.set_surface_override_material(i, mats[i])
	mi.set_meta("oa_stencil", level)

func _floor_has_map(f: int) -> bool:
	return f >= 0 and f < world.get("floors", []).size() and world["floors"][f]["img"].size() >= 2 \
		and f < masks.size() and masks[f].size() >= 0x14000

# 0x42e840: piętro f (0–5) → pierwszy dostępny pokój tego piętra, kamera w punkcie startu, przenikanie map
func change_floor(f: int) -> bool:
	if f < 0 or f >= 6:
		return false
	var old := floor_cur
	for rr in world.get("rooms", []):
		if int(rr["floor"]) == f and _set_room(rr["name"]):
			cam_pos = free_start
			if _floor_has_map(f):
				fade = 0.0
				floor_prev = old
			return true
	return false

# ------------------------------------------------------------------ poziom

func _level_objects(lv: Dictionary) -> Array:
	# 0x429a20: najpierw wszystkie OBJE, potem MODL; każdy obiekt na początek listy (0x4254e0) [kod]
	var out := []
	for kind in ["OBJE", "MODL"]:
		for o in lv["objects"]:
			if o["kind"] == kind:
				out.push_front(o)
	return out

# Wczytanie poziomu (0x429a20): full — nowy dom z HOUS i obiekty; inaczej tylko dopisanie obiektów.
func load_level(name: String, full := true) -> bool:
	var lv := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(name))
	if lv.is_empty():
		_message("Nie można wczytać poziomu " + name)
		return false
	if full:
		if OaCompositeWorld.is_composite(String(lv["world"])):   # Etap 287: dom złożony — edytor go nie wczytuje
			_message("Poziom z domem złożonym (generator) - edytor domu go nie otwiera.")
			return false
		if not new_house(lv["world"]):
			return false
		ias = OaHouseLevel.apply_ias(ias, lv["ias"])
		_ia_apply_all()
	# nowe obiekty przed dotychczasowymi (dopisywanie na początek listy)
	var add := _level_objects(lv)
	add.append_array(objects)
	objects = add
	level_path = name
	_build_objects()
	return true

func _build_objects() -> void:
	if obj_root == null:
		return
	for c in obj_root.get_children():
		c.queue_free()
	for o in objects:
		obj_root.add_child(_make_node(o))
	_room_visibility()

func level_dict() -> Dictionary:
	return {"world": world_path, "objects": objects, "ias": ias}

# 0x42a480: zapis wymaga pozycji startowej (obiekt HeYellow) [kod]
func has_start_pos() -> bool:
	for o in objects:
		if OaHouseLevel._base(o["path"]).to_lower() == "heyellow":
			return true
	return false

func save_level(name: String) -> bool:
	var fn := OaHouseLevel.file_name(name)
	if fn == "":
		return false
	if not OaHouseLevel.save(fn, level_dict()):
		_message("Błąd zapisu " + fn)
		return false
	level_path = fn
	return true

# ------------------------------------------------------------------ przyciski (GadButton)

func _set_state(id: int, st: int) -> void:
	var ims: Array = IMAGES.get(id, [])
	for i in ims.size():
		if int(ims[i][3]) == st and st != 0:
			img_vis[id][i] = true
		if int(ims[i][4]) == st and st != 0 or (st == 4 and int(ims[i][4]) != 0):
			img_vis[id][i] = false
	if st == 1:
		_sound(SOUNDS.get(id, "button_down"))
	elif st == 2 and not SOUNDS.has(id):
		_sound("button_up")

# 0x4239a0: pokaż tylko obraz o tej nazwie (obrazu albo obrazu wyłączonego); "" — schowaj wszystkie
func _set_image(id: int, name: String) -> void:
	var ims: Array = IMAGES.get(id, [])
	for i in ims.size():
		img_vis[id][i] = false
	if name == "":
		return
	for i in ims.size():
		if ims[i][0] == name or (ims[i][0] == "" and ims[i][5] == name):
			img_vis[id][i] = true
			return

func _sound(n: String) -> void:
	if snd and n != "":
		snd.play2d("Sound\\Frontend\\" + n)

func _press(id: int) -> void:
	if not enabled.get(id, false):
		return
	_set_state(id, 1)
	if BUTTONS[id][4]:
		_action(id)

func _release(id: int) -> void:
	if not enabled.get(id, false):
		return
	_set_state(id, 2)
	if not BUTTONS[id][4]:
		_action(id)

# 0x428d50 / HouseEditor: akcje przycisków
func _action(id: int) -> void:
	match id:
		0: toggle_map()
		1: change_floor(floor_cur + 1)
		2: change_floor(floor_cur - 1)
		3, 4, 5: _open_select(id - 3)   # mebel / akcesorium / zabawka (0x431570) [kod]
		7: toggle_free()
		8: rot_idx = 7 if rot_idx - 1 < 0 else rot_idx - 1     # rotate(1) [kod]
		9: rot_idx = 0 if rot_idx + 1 > 7 else rot_idx + 1     # rotate(0)
		10:
			zoom = not zoom
			_set_image(10, "cam_zoom_2" if zoom else "cam_zoom_1")
		11:
			tilt = not tilt
			_set_image(11, "cam_tilt_2" if tilt else "cam_tilt_1")
		12: _open("load")
		13: _open("save" if has_start_pos() else "startpos")
		14: _open("new")
		15: _open("exit")
	queue_redraw()

# 0x42ba20
func toggle_free() -> void:
	free = not free
	if free:
		_set_image(7, "cam_free")
		for id in [8, 9]:
			_set_state(id, 4)
			enabled[id] = false
		enabled[10] = false
		enabled[11] = false
		vel = Vector3.ZERO
		cam_pos = free_start
		if OS.has_environment("OA_HE_PITCH"):   # test Etapu 172: pochylenie kamery swobodnej (zrzut nieba)
			pitch = float(OS.get_environment("OA_HE_PITCH"))
			if OS.has_environment("OA_HE_YAW"):
				yaw = float(OS.get_environment("OA_HE_YAW"))
		if OS.has_environment("OA_HE_CAMPOS"):   # Etap 176: położenie kamery swobodnej w układzie gry (zrzut nieba z Wine)
			var cp := OS.get_environment("OA_HE_CAMPOS").split_floats(",")
			cam_pos = Vector3(cp[0], cp[1], -cp[2])
	else:
		_set_image(7, "")
		for id in [8, 9, 10, 11]:
			enabled[id] = true
		look = false
	_cam_params()
	_room_visibility()

# 0x42e730
func toggle_map() -> void:
	map_on = not map_on
	if map_on:
		for id in [7, 8, 9, 10, 11]:
			enabled[id] = false
	else:
		enabled[7] = true
		if not free:
			for id in [8, 9, 10, 11]:
				enabled[id] = true

# klik w mapę (0x4290eb): bajt maski → ROOM o tym id → pokój albo komunikat 216
func map_click(p: Vector2) -> void:
	var q := p - MAP_POS
	if q.x < 0 or q.x >= 320 or q.y < 0 or q.y >= 256 or not _floor_has_map(floor_cur):
		return
	var id: int = masks[floor_cur][int(q.y) * 320 + int(q.x)]
	if id >= 128:
		id -= 256      # ReadChar — znak ze znakiem
	for rr in world.get("rooms", []):
		if int(rr["id"]) == id:
			if _set_room(rr["name"]):
				cam_pos = free_start
				toggle_map()
			else:
				_message(T(216, "That room is not available in this house scene."), T(229, "Message"))
			return

# ------------------------------------------------------------------ klatka

func _process(dt: float) -> void:
	tip_time += dt
	# 0x428cd0: wjazd nazwy pokoju
	if title_k > 0.0:
		title_k -= dt * title_k * 4.0
		if title_k <= 0.0:
			title_k = 0.0
	# 0x42ed70: przenikanie map
	if fade < 1.0:
		fade = minf(1.0, fade + dt * 3.0)
	_update_camera(minf(dt, 1.0))
	_update_backdrop(minf(dt, 1.0))
	_update_obj_lights(dt)
	_ia_tick(minf(dt, 1.0))
	if free and held.is_empty():
		_track_room()
	if falling:
		fall_step(minf(dt, 1.0))
	else:
		_update_held()
	# 0x42bb49…0x42bb5c: kamera stała bez trzymanego obiektu — kursor ukryty → ShowMouseCursor [kod, Etap 264]
	if not free and held.is_empty() and not look and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if prev_model and window == "select":
		# podgląd [kod, Etap 258]: GadScene okna (vtable 0x439e94, +0x34 = 0x4321e0) co klatkę obraca KAMERĘ
		# RotateByVector((0, 1, 0), dt) i PointAt(0, 0, 0); RotateByVector (Cc 0x1002b9c0) to v·c + (v × a)·s + …,
		# w osiach Godota obrót kamery o +dt wokół Y — model widać obracający się o −dt (1 rad/s). Wcześniej port: +dt.
		prev_model.rotate_y(-dt)
	queue_redraw()

func _wrap(a: float) -> float:
	while a > PI:
		a -= TAU
	while a < -PI:
		a += TAU
	return a

# 0x42ab80. Układ gry ma odbite Z; obrót wokół Y w Godocie ma ten sam kąt co RotateByVector w grze
# (x' = x cos θ − z sin θ w grze ⇒ x' = x cos θ + z sin θ po odbiciu Z) [kod: Cc.dll 0x1002b9c0].
func _update_camera(dt: float) -> void:
	if cam == null:
		return
	var k2 := minf(dt + dt, 1.0)
	var k10 := minf(dt * 10.0, 1.0)
	var target := held_center() if not held.is_empty() else aim
	if not free:
		var o := cam_ofs_src - aim
		if tilt:
			o = Vector3(o.x * 0.5, o.y * 1.5, o.z * 0.5)
		o = o.rotated(Vector3.UP, float(rot_idx) * 0.7853982)
		if zoom:
			o *= 0.5
		var want := target + o
		cam_pos += (want - cam_pos) * k2
	else:
		if look or not held.is_empty():
			var fwd := -cam.global_transform.basis.z
			var right := cam.global_transform.basis.x
			if Input.is_physical_key_pressed(KEY_UP): vel += fwd
			if Input.is_physical_key_pressed(KEY_DOWN): vel -= fwd
			if Input.is_physical_key_pressed(KEY_LEFT): vel -= right
			if Input.is_physical_key_pressed(KEY_RIGHT): vel += right
		var damp := maxf(0.0, 1.0 - dt)
		vel *= damp * 0.85
		roll *= damp * 0.85
		_move_free(vel * k2)
	if not free and OS.has_environment("OA_HE_FIXCAM"):   # Etap 185 (test): kamera stała w punkcie i cel (Godot)
		var fc := OS.get_environment("OA_HE_FIXCAM").split_floats(",")
		cam_pos = Vector3(fc[0], fc[1], fc[2])
		target = Vector3(fc[3], fc[4], fc[5])
	if not free:
		# kąty ku celowi: kurs atan2(dx, dz) i pochylenie w układzie gry [kod]
		var d := target - cam_pos
		var dg := Vector3(d.x, d.y, -d.z)
		var dyaw := _wrap(atan2(dg.x, dg.z) - yaw)
		pitch += (atan2(dg.y, Vector2(dg.x, dg.z).length()) - pitch) * k10
		yaw = _wrap(yaw + dyaw * k10)
		roll = dyaw * 0.2
	cam.position = cam_pos
	if bsp_room >= 0 and bsp_room < bsp_portal_tris.size():
		# Etap 174: zestaw portali zależy od strony płaszczyzny, po której stoi kamera — przelicz przy zmianie
		# Etap 185: także pokoje 2. poziomu; maska 2 (przycięta do portalu 1. poziomu) zależy od położenia kamery — co klatkę
		var lv2 := _portal_levels()
		var sig := str(_portal_front()[1]) + str(lv2["rooms"])
		if sig != portal_sig:
			portal_sig = sig
			_room_visibility()
		elif not (lv2["mask2"] as PackedVector3Array).is_empty():
			_portal_mask2_update(lv2["mask2"])
	# kurs gry ψ → obrót Godota −ψ (przód gry +Z, Godota −Z po odbiciu); przechył ze znakiem odwróconym
	# [kod + rachunek: CcAxisRot (+0xc = 0) składa wierszowo Rz·Rx·Ry, w kolumnach Ry(ψ)·Rx(−p)·Rz(−r); odbicie z daje
	# Ry(−ψ)·Rx(p)·Rz(−r) = kolejność YXZ Godota z kątami (p, −ψ, −r)]
	cam.rotation = Vector3(pitch, -yaw, -roll)
	light.position = cam_pos
	light.visible = dark_rooms.get(room, false)   # 0x42ab80: światło za kamerą tylko w pokoju z +0x4c [kod]

# 0x42a4d0: przesunięcie kuli 0.4 z kolizją. Z BSP domu — OaAircraft.editor_camera_move (kroki 0.4, portale do
# pokoi z _aim/_cam, kula z AttemptMove, podłoga do 28 j. pod kulą) [kod, Etap 170]; bez danych BSP — fizyka Godota
# [uproszczenie].
func _move_free(m: Vector3) -> void:
	if m.length_squared() < 1e-5:
		return
	if bsp_ok.size() > 0 and bsp_room >= 0:
		var r: Dictionary = OaAircraft.editor_camera_move(cam_pos, m, bsp_room, bsp_ok)
		cam_pos = r["pos"]
		if int(r["room"]) != bsp_room:   # 0x42ab1c: SetRoom pokoju kuli
			var keep := cam_pos
			_set_room(OaAircraft.world_room_name(int(r["room"])))
			cam_pos = keep
		return
	var space := vp_root.get_world_3d().direct_space_state if vp_root and vp_root.is_inside_tree() else null
	if space == null:
		cam_pos += m
		return
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.transform = Transform3D(Basis(), cam_pos)
	q.motion = m
	var r := space.cast_motion(q)
	var safe: float = r[0] if r.size() > 0 else 1.0
	cam_pos += m * safe
	if safe < 1.0:
		# ślizg po płaszczyźnie kontaktu
		q.transform = Transform3D(Basis(), cam_pos + m * 0.001)
		var info := space.get_rest_info(q)
		if info.has("normal"):
			var n: Vector3 = info["normal"]
			var rest := m * (1.0 - safe)
			rest -= n * rest.dot(n)
			q.transform = Transform3D(Basis(), cam_pos)
			q.motion = rest
			var r2 := space.cast_motion(q)
			cam_pos += rest * (r2[0] if r2.size() > 0 else 0.0)

# pokój kamery swobodnej bez danych BSP: prostopadłościan siatek pokoju z węzłami aim/cam [uproszczenie trybu bez danych];
# z BSP — portale (_move_free, Etap 170) [kod]
func _track_room() -> void:
	if bsp_ok.size() > 0 and bsp_room >= 0:
		return   # pokój zmienia _move_free (portale BSP)
	if room_aabb.has(room) and room_aabb[room].has_point(cam_pos):
		return
	for r in room_aabb:
		if r != room and room_aabb[r].has_point(cam_pos) and room_ok(r):
			var keep := cam_pos
			_set_room(r)
			cam_pos = keep
			return

# ------------------------------------------------------------------ rysowanie

func _xf() -> Transform2D:
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	return OaDisplay.fit_xform(size)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var xf := _xf()
	OaUi.base_xform = xf
	draw_set_transform_matrix(xf)
	if map_on:
		_draw_map()
	else:
		if vp:
			draw_texture_rect(vp.get_texture(), VIEW, false)
		_draw_title()
	# kafle editor_0…11 (0x424e30): wiersze y = 0, 256, 384, 448, kolumny co 256 [kod]
	var i := 0
	for y in [0, 256, 384, 448]:
		for x in [0, 256, 512]:
			var t := OaUi.tex(HE + "editor_%d" % i)
			if t:
				draw_texture(t, Vector2(x, y))
			i += 1
	# obrazy przycisków (0x423810)
	for id in IMAGES:
		var ims: Array = IMAGES[id]
		for j in ims.size():
			if not img_vis[id][j]:
				continue
			var n: String = ims[j][5] if (not enabled[id] and ims[j][5] != "") else ims[j][0]
			if n == "":
				continue
			var t := OaUi.tex(HE + n)
			if t:
				draw_texture(t, Vector2(ims[j][1], ims[j][2]))
	_draw_tip()
	_draw_help()
	_draw_window()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	OaUi.base_xform = Transform2D.IDENTITY

func _map_tex(f: int, i: int) -> Texture2D:
	var n: String = world["floors"][f]["img"][i]
	var t := OaUi.tex(HE + "Maps/" + n)
	return t if t else OaUi.tex(HE + n)

func _draw_map() -> void:
	if not _floor_has_map(floor_cur):
		return
	var a := int(fade * 255.0)
	var c := Color8(255, 255, 255, a)
	var t1 := _map_tex(floor_cur, 0)
	var t2 := _map_tex(floor_cur, 1)
	if t1: draw_texture(t1, MAP_POS, c)
	if t2: draw_texture(t2, MAP_POS + Vector2(256, 0), c)
	if fade < 1.0 and _floor_has_map(floor_prev):
		# poprzednia mapa rysowana po nowej (na wierzchu), alfa 0xff − a (`or cl,0xff; sub cl,dl`), gdy fade < 1
		# [kod 0x42ec1f…0x42ec66]
		var cp := Color8(255, 255, 255, 255 - a)
		var p1 := _map_tex(floor_prev, 0)
		var p2 := _map_tex(floor_prev, 1)
		if p1: draw_texture(p1, MAP_POS, cp)
		if p2: draw_texture(p2, MAP_POS + Vector2(256, 0), cp)
	# szum: szarość 127 + (rand >> 10) na klatkę, losowa tekstura noise1…8 na pole 32×32 (rand 15-bitowy) [kod]
	var g := 127 + (randi() % 32768 >> 10)
	var nc := Color8(g, g, g, 255)
	var x := 0.0
	while x < 640.0:
		var y := 0.0
		while y < 384.0:
			var r := Rect2(x, y, 32, 32).intersection(VIEW)
			if r.size.x > 0 and r.size.y > 0:
				var t := OaUi.tex(HE + "noise%d" % (randi() % 8 + 1))
				if t:
					draw_texture_rect_region(t, r, Rect2(r.position - Vector2(x, y), r.size), nc)
			y += 32.0
		x += 32.0

func _draw_title() -> void:
	if room_title == "":
		return
	var f := OaUi.font("aeroplane")
	var w := float(int(f.width(room_title)))
	var h := float(f.height)
	var r := Rect2(83, 323 + title_k * 30.0, w + 4, h + 4).intersection(VIEW)
	if r.size.y > 0:
		draw_rect(r, OaUi.cc_color(0xd0000030))
	f.draw_line(self, Vector2(85 - int((w + 50) * title_k), 325), room_title, Vector2(1, 0), Color.WHITE)

# 0x42d960: przy trzymanym obiekcie GadTextbox 0xf0111120 w (180, 390) z tekstem 715 (swobodna) / 716 (stała) [kod]
func _draw_help() -> void:
	if held.is_empty() or window != "":
		return
	var t := T(715, "") if free else T(716, "")
	if t == "":
		return
	var f := OaUi.font("typewriter")   # GadText bez czcionki — typewriter (0x10072f81) [kod, Etap 121]
	var lines := t.split("\n")
	var w := 0.0
	for l in lines:
		w = maxf(w, f.width(l))
	draw_rect(Rect2(Vector2(178, 389), Vector2(w + 4, f.height * lines.size() + 2)), OaUi.cc_color(0xf0111120))
	var yy := 390.0
	for l in lines:
		f.draw_line(self, Vector2(180, yy), l, Vector2(1, 0), Color.WHITE)
		yy += f.height

func _tip_text() -> String:
	# 0x42dae0: podpowiedź obiektu pod kursorem w oknie kamery — 718 drzwi / klapa, 719 włącznik [kod]
	if VIEW.has_point(mouse) and held.is_empty() and not map_on and window == "":
		var ia := ia_at(mouse)
		if not ia.is_empty():
			match String(ia["class"]):
				"IaDoor", "IaHatch": return T(718, "Press LMB on door to open/close.")
				"IaLightswitch": return T(719, "Press LMB on switch to toggle light on/off.")
	for id in BUTTONS:
		if BUTTONS[id][2] > 0 and Rect2(BUTTONS[id][0]).has_point(mouse):
			return T(BUTTONS[id][2], BUTTONS[id][3])
	return ""

# podpowiedź jak w pokoju malowania (0x424b05: GadTextbox 0xf0111120 w mysz + (28, 10), dół ≤ 470, prawa ≤ 630)
func _draw_tip() -> void:
	var tip := _tip_text()
	if tip == "" or window != "" or tip_time < 1.0 or held_btn >= 0:
		return
	OaUi.af_tooltip(self, mouse, tip)

# ------------------------------------------------------------------ okna (układy Game\Layout\He*.txt)

# położenie ramki i wymiary okna (pola +0x40/+0x44 i +0x60/+0x64 z pliku układu) [kod: AfWindow::LoadLayout]
func _win_layout() -> Array:
	match window:
		"exit": return [Vector2(175, 180), 255, 70, T(227, "Exit")]
		"new": return [Vector2(175, 101), 265, 270, T(226, "Select new house")]
		"load": return [Vector2(70, 99), 475, 230, T(217, "Load house")]
		"save": return [Vector2(110, 101), 445, 230, T(221, "Save house")]
		"startpos": return [Vector2(158, 181), 360, 85, T(222, "Player startpos")]
		"door": return [OaUi.af_centered(1, 200, 210), 200, 210, T(200, "Door Settings")]
		"hatch": return [OaUi.af_centered(1, 210, 80), 210, 80, T(209, "Hatch Settings")]
		"window": return [OaUi.af_centered(1, 230, 80), 230, 80, T(210, "Window Settings")]
		"actor": return [OaUi.af_centered(1, 310, 320), 310, 320, "Settings"]
		"select": return [OaUi.af_centered(1, 500, 330), 500, 330, T(213 + sel_type, ["Select Furniture", "Select Accessory", "Select Toy"][sel_type])]
		"message":
			var f := OaUi.font("typewriter")
			var w := 0.0
			for l in message.split("\n"):
				w = maxf(w, f.width(l))
			var hh := float(f.height * message.split("\n").size())
			var W := float(int(w) + 20)
			var H := hh + 40.0
			return [OaUi.af_centered(1, W, H), W, H, win_info]
	return [Vector2.ZERO, 0, 0, ""]

func _btn(key: String, pos: Vector2, w: float, label: String) -> void:
	_hit[key] = OaUi.af_button(self, pos, w, label, pressed_btn == key and Rect2(pos, Vector2(w, 32)).has_point(mouse))

func _draw_window() -> void:
	_hit.clear()
	if window == "":
		edit.visible = false
		return
	var L := _win_layout()
	var C := OaUi.af_window(self, L[0], L[1], L[2], 1, L[3])
	var f := OaUi.font("typewriter")
	var items := win_items.map(func(it): return it[0])
	match window:
		"exit":
			f.draw_line(self, C + Vector2(30, 10), T(228, "Are you sure?"), Vector2(1, 0), Color.WHITE)
			_btn("ok", C + Vector2(20, 25), 115, T(11, "Yes"))
			_btn("cancel", C + Vector2(125, 25), 115, T(12, "No"))
		"startpos":
			f.draw_line(self, C + Vector2(20, 10), T(223, "You can not save this level because it does"), Vector2(1, 0), Color.WHITE)
			f.draw_line(self, C + Vector2(20, 20), T(224, "not contain a player startposition."), Vector2(1, 0), Color.WHITE)
			f.draw_line(self, C + Vector2(20, 30), T(225, "Do you want to place one now?"), Vector2(1, 0), Color.WHITE)
			_btn("ok", C + Vector2(65, 40), 125, T(11, "Yes"))
			_btn("cancel", C + Vector2(180, 40), 125, T(12, "No"))
		"new":
			_hit["list"] = OaUi.af_listbox(self, C + Vector2(10, 10), 220, 180, items, win_sel, win_first)
			_btn("ok", C + Vector2(0, 200), 265, T(29, "Select"))
			_btn("cancel", C + Vector2(0, 225), 265, T(14, "Cancel"))
		"load":
			_hit["list"] = OaUi.af_listbox(self, C + Vector2(10, 10), 255, 200, items, win_sel, win_first)
			# GadTextbox 150×80, tło 0x4f202060 (0x42f770) [kod]
			draw_rect(Rect2(C + Vector2(305, 10), Vector2(150, 80)), OaUi.cc_color(0x4f202060))
			var yy := C.y + 12
			for l in win_info.split("\n"):
				f.draw_line(self, Vector2(C.x + 307, yy), l, Vector2(1, 0), Color.WHITE)
				yy += f.height
			_btn("ok", C + Vector2(295, 170), 175, T(31, "Load"))
			_btn("cancel", C + Vector2(295, 190), 175, T(14, "Cancel"))
			if cheat_extra:
				_btn("add", C + Vector2(320, 165), 150, T(30, "Add objects only"))
		"save":
			_hit["list"] = OaUi.af_listbox(self, C + Vector2(10, 10), 240, 180, items, win_sel, win_first)
			var er := Rect2(C + Vector2(10, 200), Vector2(260, 12))
			draw_rect(er, Color(0, 0, 0, 0.7))
			f.draw_line(self, er.position + Vector2(2, 0), win_text + ("_" if int(Time.get_ticks_msec() / 400) % 2 == 0 else ""), Vector2(1, 0), Color.WHITE)
			_btn("ok", C + Vector2(280, 170), 165, T(32, "Save"))
			_btn("cancel", C + Vector2(280, 190), 165, T(14, "Cancel"))
		"door", "hatch", "window", "actor":
			_draw_cfg(C)
		"select":
			var tabs := sel_tabs.duplicate()
			tabs.reverse()   # GadFolderGroup: przyciski w kolejności odwrotnej do tworzenia [kod]
			var rects := OaUi.af_tabs(self, C, tabs, sel_tabs.size() - 1 - sel_tab)
			for i in rects.size():
				_hit["tab%d" % (sel_tabs.size() - 1 - i)] = rects[i]
			var F := C + Vector2(0, 16)
			_hit["list"] = OaUi.af_listbox(self, F + Vector2(10, 5), 240, 295, items, win_sel, win_first)
			if prev_vp:
				draw_texture_rect(prev_vp.get_texture(), Rect2(C + Vector2(285, 20), Vector2(200, 260)), false)
			_btn("ok", C + Vector2(275, 290), 105, T(29, "Select"))
			_btn("cancel", C + Vector2(385, 290), 105, T(14, "Cancel"))
		"message":
			var yy := C.y + 5
			for l in message.split("\n"):
				f.draw_line(self, Vector2(C.x + 10, yy), l, Vector2(1, 0), Color.WHITE)
				yy += f.height
			var bw := 110.0
			_btn("ok", C + Vector2(int((float(L[1]) - bw) * 0.5), float(L[2]) - 30), bw, T(13, "Ok"))

func _filter_name(s: String) -> String:
	var out := ""
	for ch in s:
		var c := ch.unicode_at(0)
		if (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or ch == "_" or ch == " " \
				or ch in ["å", "ä", "ö", "Å", "Ä", "Ö", "ø", "æ", "Ø", "Æ"]:
			out += ch
	return out

func _message(s: String, caption := "") -> void:
	message = s
	win_info = caption if caption != "" else T(229, "Message")
	window = "message"
	queue_redraw()

func _open(w: String) -> void:
	window = w
	win_items = []
	win_sel = -1
	win_first = 0
	win_text = ""
	win_info = ""
	pressed_btn = ""
	held_btn = -1
	look = false
	match w:
		"new":
			# lista światów z napisem chunku NAME (GadFileListbox::ListFiles z identyfikatorem NAME) [kod]
			for p in OaHouseLevel.world_files(cheat_extra):
				var wd := OaHouseLevel.parse_world(OaUi.read(p))
				win_items.append([_text(wd.get("name", p.get_file())), p])
			if win_items.size() > 0:
				win_sel = 0
		"load", "save":
			for n in OaHouseLevel.all_levels():
				win_items.append([n, n])
			if w == "save":
				var cur := level_path
				for i in win_items.size():
					if win_items[i][1] == cur:
						_list_select(i)
				edit.text = win_text
				edit.visible = true
				edit.position = Vector2(-1000, -1000)
				edit.grab_focus()
			elif win_items.size() > 0:
				_list_select(0)
	queue_redraw()

# zaznaczenie na liście (zdarzenie 7): Load — opis poziomu, Save — nazwa w polu [kod: 0x42fb80, 0x430670]
var list_drag := false

func _list_drag_set(L: Dictionary, i: int) -> void:
	if win_items.is_empty():
		return
	i = clampi(i, 0, win_items.size() - 1)
	win_first = OaUi.list_first_for(i, win_first, int(L.get("visible", 1)))
	if i != win_sel:
		_list_select(i)

func _list_select(i: int) -> void:
	if i < 0 or i >= win_items.size():
		return
	win_sel = i
	match window:
		"load":
			var lv := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(win_items[i][1]))
			var hn := "Unknown"
			if not lv.is_empty():
				var wd := OaHouseLevel.parse_world(OaUi.read(lv["world"]))
				if not wd.is_empty() and wd["name"] != "":
					hn = _text(wd["name"])
			var n: int = lv.get("objects", []).size()
			win_info = "%s\n %s\n\n%s\n %d\n" % [T(218, "House name:"), hn, T(219, "Number of objects:"), n]
		"save":
			win_text = String(win_items[i][1])
			edit.text = win_text
		"select":
			_preview(win_items[i][1])

func _win_close() -> void:
	window = ""
	edit.visible = false
	grab_focus()
	queue_redraw()

func _win_button(k: String) -> void:
	var w := window
	match w:
		"exit":
			_win_close()
			if k == "ok":
				_quit()
		"startpos":
			_win_close()
			if k == "ok":
				# 0x42d7b0: mapa zamknięta, nowy obiekt HeYellow z panelu (0x432000) [kod]
				if map_on:
					toggle_map()
				for e in catalog:
					if OaHouseLevel._base(e["path"]).to_lower() == "heyellow":
						create_object(e["path"])
						break
		"new":
			_win_close()
			if k == "ok" and win_sel >= 0:
				new_house(win_items[win_sel][1])
		"load":
			_win_close()
			if (k == "ok" or k == "add") and win_sel >= 0:
				load_level(win_items[win_sel][1], k == "ok")
		"save":
			if k == "ok":
				if win_text.strip_edges() == "":
					return
				_win_close()
				save_level(win_text)
			else:
				_win_close()
		"message":
			_win_close()
		"select":
			_win_close()
			if k == "ok" and win_sel >= 0:
				sel_last[sel_type] = String(win_items[win_sel][1])
				create_object(win_items[win_sel][1])
		"door", "hatch", "window", "actor":
			if k == "ok":
				_cfg_ok()
			cfg_field = ""
			_win_close()

# ------------------------------------------------------------------ wejście

func _button_at(p: Vector2) -> int:
	for id in BUTTONS:
		if Rect2(BUTTONS[id][0]).has_point(p):
			return id
	return -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse and not (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not held.is_empty()):
		# kursor ukryty przy trzymanym obiekcie stoi w miejscu (Etap 264) [kod: AfEngine 0x10046d13]
		var m: Vector2 = _xf().affine_inverse() * e.position
		if e is InputEventMouseButton or m.floor() != mouse.floor():
			tip_time = 0.0
		mouse = m
	if e is InputEventMouseMotion and list_drag and _hit.has("list"):
		_list_drag_set(_hit["list"], OaUi.dragbar_index(_hit["list"], mouse.y, win_items.size()))
	if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		list_drag = false
	if e is InputEventMouseMotion and look and free:
		# zdarzenia 7/8 (0x427a00): kurs += dx·0.004, pochylenie −= dy·0.004 (w pikselach ekranu 640×480) [kod]
		var rel: Vector2 = e.relative / maxf(0.01, OaDisplay.fit_scale(size))
		yaw = _wrap(yaw + rel.x * 0.004)
		pitch -= rel.y * 0.004
	elif e is InputEventMouseMotion and not held.is_empty() and window == "" and \
			(VIEW.has_point(mouse) or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED):
		_held_mouse(e.relative / maxf(0.01, OaDisplay.fit_scale(size)))
	if e is InputEventMouseButton:
		if window != "":
			_window_mouse(e)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				# z trzymanym obiektem kursor jest ukryty — LMB stawia obiekt niezależnie od miejsca kursora
				# (zdarzenie 5 edytora 0x4284b7 bez testu położenia) [kod, Etap 264]
				if not held.is_empty() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
					drop_held()
				elif VIEW.has_point(mouse):
					if not held.is_empty():
						drop_held()
					elif map_on:
						map_click(mouse)
					elif _click_pick(mouse):
						pass
					elif free:
						look = true       # 0x428ede: HideMouseCursor i ruch kamery przy wciśniętym LPM
						Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				else:
					var id := _button_at(mouse)
					if id >= 0:
						held_btn = id
						_press(id)
			else:
				if look:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				look = false
				if held_btn >= 0:
					var id := held_btn
					held_btn = -1
					_release(id)
	queue_redraw()

func _window_mouse(e: InputEventMouseButton) -> void:
	if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed and _hit.has("list"):
		# GadListbox::Input (0x10070fe0) zdarzenie 9 (kółko) [kod, Etap 124]: bez zaznaczenia — pierwszy wpis, inaczej
		# następny (w dół) / poprzedni (w górę) przez Select(wpis, true) — z przewinięciem i paskiem
		var L: Dictionary = _hit["list"]
		if Rect2(L["area"]).has_point(mouse):
			if win_sel < 0:
				_list_drag_set(L, 0)
			else:
				_list_drag_set(L, win_sel + (-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1))
		return
	if e.button_index != MOUSE_BUTTON_LEFT:
		return
	if e.pressed:
		pressed_btn = ""
		for k in ["ok", "cancel", "add"]:
			if _hit.has(k) and Rect2(_hit[k]).has_point(mouse):
				pressed_btn = k
				_sound("button_down")
				return
		if _cfg_click(mouse):
			return
		for i in sel_tabs.size():
			if window == "select" and _hit.has("tab%d" % i) and Rect2(_hit["tab%d" % i]).has_point(mouse):
				_select_tab(i)
				return
		if _hit.has("list"):
			var L: Dictionary = _hit["list"]
			for row in L["rows"]:
				if Rect2(row[1]).has_point(mouse):
					_list_select(row[0])
					if e.double_click:
						_win_button("ok")
					return
			# pasek GadVertiDragbar (Etap 123) [kod]: strzałki ∓ 1 wpis, tor → przeciąganie; lista zaznacza wpis
			# round(w·(n − 1)) i przewija do niego (GadListbox 0x10071250 → Select 0x100714f0)
			var n: int = win_items.size()
			if Rect2(L["up"]).has_point(mouse):
				_list_drag_set(L, win_sel - 1 if win_sel >= 0 else 0)
			elif Rect2(L["down"]).has_point(mouse):
				_list_drag_set(L, win_sel + 1)
			elif L.has("track") and Rect2(L["track"]).has_point(mouse) and n > 0:
				list_drag = true
				_list_drag_set(L, OaUi.dragbar_index(L, mouse.y, n))
	else:
		var k := pressed_btn
		pressed_btn = ""
		# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
		# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
		if k != "" and _hit.has(k):
			_sound("button_up")
			_win_button(k)

# pole nazwy okna zapisu ma fokus — Esc i strzałki obsługiwane jak w oknie
func _edit_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_ESCAPE, KEY_UP, KEY_DOWN]:
		edit.accept_event()
		_unhandled_key_input(e)

func _key_button(k: int) -> int:
	for id in BUTTONS:
		if BUTTONS[id][1] == k and BUTTONS[id][1] != 0:
			return id
	return -1

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or e.echo:
		return
	if e.pressed and e.unicode > 0:
		for id in cheat.input(char(e.unicode)):
			_cheat_code(id)
	tip_time = 0.0
	var k: int = e.keycode
	if window != "":
		if not e.pressed:
			return
		if k == KEY_ESCAPE:
			_win_button("cancel")
		elif k in [KEY_ENTER, KEY_KP_ENTER]:
			_win_button("ok")
		elif k in [KEY_UP, KEY_DOWN] and win_items.size() > 0:
			_list_select(clampi(win_sel + (-1 if k == KEY_UP else 1), 0, win_items.size() - 1))
			if _hit.has("list"):
				var vis: int = maxi(1, _hit["list"]["visible"])
				if win_sel < win_first: win_first = win_sel
				elif win_sel >= win_first + vis: win_first = win_sel - vis + 1
		queue_redraw()
		return
	# Esc (DIK 1, zdarzenie 3 — 0x428975) z trzymanym obiektem: przywrócenie zapamiętanego położenia, obrotu
	# i pokoju (0x425b70), a obiekt nowy — usunięcie; przyciski z powrotem (0x429970) [kod; readme: „Undo object movement”]
	if k == KEY_ESCAPE and e.pressed and not held.is_empty() and not falling:   # spadanie: 0x42898b → bez zmian
		undo_held()
		queue_redraw()
		return
	# D (DIK 0x20, 0x4285fe) bez trzymanego obiektu i bez mapy: duplikat obiektu pod kursorem — nowy z tego samego
	# szablonu (0x42c430) w miejscu, pokoju i z obrotem oryginału, trzymany [kod; readme: „Duplicate appointed object”]
	if k == KEY_D and e.pressed and held.is_empty() and not map_on:
		duplicate_at(mouse)
		queue_redraw()
		return
	# Delete (0xd3): usunięcie trzymanego obiektu (0x428595) [kod]
	if k == KEY_DELETE and e.pressed and not held.is_empty() and not falling:   # spadanie: 0x4285ae
		delete_held()
		queue_redraw()
		return
	# klawisze przycisków (0x4238b0: wciśnięcie → stan 1, puszczenie → stan 2) [kod]
	var id := _key_button(k)
	if id >= 0:
		if e.pressed:
			key_held[id] = true
			_press(id)
		elif key_held.has(id):
			key_held.erase(id)
			_release(id)
	queue_redraw()

func _quit() -> void:
	Engine.set_meta("oa_frontend_screen", "main")
	get_tree().change_scene_to_file("res://scenes/frontend.tscn")

func _shot_and_quit(path: String) -> void:
	await get_tree().create_timer(2.0).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	if OS.has_environment("OA_HE_PICK"):   # diagnostyka Etapu 174: widoczne siatki pod pikselem ekranu (x,y w 640×480)
		var pp := OS.get_environment("OA_HE_PICK").split_floats(",")
		var vpp := (Vector2(pp[0], pp[1]) - VIEW.position) / VIEW.size * Vector2(vp.size)
		var o := cam.project_ray_origin(vpp)
		var dir := cam.project_ray_normal(vpp)
		for mi in vp_root.find_children("*", "MeshInstance3D", true, false):
			if not mi.is_visible_in_tree() or mi.mesh == null:
				continue
			var inv: Transform3D = mi.global_transform.affine_inverse()
			var hit = mi.get_aabb().intersects_ray(inv * o, (inv.basis * dir).normalized())
			if hit != null:
				print("PICK %s room=%s dist=%.2f extras=%s" % [mi.get_path(), mi.get_meta("extras", {}).get("room", ""),
					(mi.global_transform * hit - o).length(), mi.get_meta("extras", {})])
	OaDisplay.quit(get_tree(), 0)

func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	OaHouseLevel.clear_cache()
	if bsp_ok.size() > 0:
		OaAircraft.clear_collision_bodies()

# ================================================================== część B (Etap 80): obiekty

# Katalog szablonów (panel 0x431570, wczytanie 0x431cc0): Game\Objects\{Static,Dynamic,Units,AirCrafts}\*.object;
# TYPE furniture / accessory / toy → panel 0 / 1 / 2, CATG → zakładka (brak → tekst 491 „Misc.”), NAME (brak →
# „Unknown name”), HIDE → ukryty (pokazywany tylko z kodem „extra”), chunk główny MODL → obiekt z ustawieniami
# aktora (0x431090) [kod].
func _load_catalog(ld: OaLoading = null) -> void:
	catalog.clear()
	var files: Array = []
	for d in ["Static", "Dynamic", "Units", "AirCrafts"]:
		var dir: String = "Game\\Objects\\" + d
		for f in OaHouseLevel._game_files(dir, ".object"):
			files.append(dir + "\\" + f)
	for fi in files.size():
		if ld:
			ld.update(int(float(fi) / files.size() * 100.0), "Furnishing %s" % String(files[fi]).get_file())
		var p: String = files[fi]
		var b := OaUi.read(p)
		if b.size() < 8:
			continue
		var e := {"path": p, "modl": OaHouseLevel.container_id(b) == "MODL", "type": -1, "cat": "", "name": "",
			"hide": false}
		for ch in OaHouseLevel.chunks(b):
			var r := OaHouseLevel.Reader.new(ch[1])
			match ch[0]:
				"NAME": e["name"] = r.s()
				"CATG": e["cat"] = r.s()
				"TYPE":
					var t := r.s()
					e["type"] = {"furniture": 0, "accessory": 1, "toy": 2}.get(t, -1)
				"HIDE": e["hide"] = true
				# GRAV (0x4311b8 / 0x431250): kierunek spadania +0x28 w układzie obiektu, flaga +0x4d = 1;
				# bez GRAV (0x430f18): (0, −1, 0) w układzie świata [kod]
				"GRAV": e["grav"] = Vector3(r.f(), r.f(), r.f())
		if e["type"] < 0:
			continue
		if e["cat"] == "":
			e["cat"] = T(491, "Misc.")
		if e["name"] == "":
			e["name"] = "Unknown name"
		catalog.append(e)

func _template(path: String) -> Dictionary:
	for e in catalog:
		if String(e["path"]).to_lower() == path.to_lower():
			return e
	return {}

# Okno HeSelectObject (0x432910): 500×330, zakładki kategorii (GadFolderGroup), w każdej lista nazw
# 10,5 240×295 (0x432680), podgląd GadScene 285,20 200×260 z obracanym modelem (0x432dd0), Wybierz (275,290) /
# Anuluj (385,290); tytuł 213 / 214 / 215 [kod].
func _open_select(t: int) -> void:
	_open("select")
	sel_type = t
	sel_tabs = []
	sel_items = {}
	for e in catalog:
		if e["type"] != t or (e["hide"] and not cheat_extra):
			continue
		var c := _text(e["cat"])
		if not c in sel_tabs:
			sel_tabs.append(c)
			sel_items[c] = []
		sel_items[c].append(e)
	# aktywna na start [kod, Etap 258 — 0x432a35…0x432b52]: zakładka z szablonem bieżącego obiektu typu (0x431fc0:
	# +0x474[+0x480] → +0xc), z zaznaczonym wpisem; bez niego głowa listy zakładek +0xcc — ostatnio utworzona (0x432801…
	# 0x432812 dopisuje na początek) — i SetState jej przycisku. Port: bieżący obiekt = ostatnio wybrany w tym oknie
	# szablon [uproszczenie: bez wyzerowania po usunięciu obiektu].
	var want := String(sel_last.get(t, ""))
	var ti := sel_tabs.size() - 1
	for k in sel_tabs.size():
		for e in sel_items[sel_tabs[k]]:
			if want != "" and String(e["path"]).to_lower() == want.to_lower():
				ti = k
	_select_tab(ti)
	if want != "":
		for k in win_items.size():
			if String(win_items[k][1]).to_lower() == want.to_lower():
				_list_select(k)

func _select_tab(i: int) -> void:
	sel_tab = clampi(i, 0, maxi(0, sel_tabs.size() - 1))
	win_items = []
	if sel_tabs.size() > 0:
		for e in sel_items[sel_tabs[sel_tab]]:
			win_items.append([_text(e["name"]), e["path"]])
	win_first = 0
	win_sel = -1
	_list_select(0) if win_items.size() > 0 else _preview("")

func _preview(path: String) -> void:
	if prev_vp == null:
		prev_vp = SubViewport.new()
		prev_vp.size = Vector2i(200, 260)
		prev_vp.own_world_3d = true
		prev_vp.transparent_bg = true
		prev_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(prev_vp)
		var root := Node3D.new()
		prev_vp.add_child(root)
		var env := WorldEnvironment.new()
		var e := Environment.new()
		e.background_mode = Environment.BG_CLEAR_COLOR
		e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		e.ambient_light_color = Color(1, 1, 1)
		e.ambient_light_energy = 0.6
		env.environment = e
		root.add_child(env)
		var l := DirectionalLight3D.new()
		l.rotation_degrees = Vector3(-40, 30, 0)
		root.add_child(l)
		prev_cam = Camera3D.new()
		prev_cam.keep_aspect = Camera3D.KEEP_WIDTH
		root.add_child(prev_cam)
		prev_cam.current = true
	if prev_model:
		prev_model.queue_free()
		prev_model = null
	var res := OaHouseLevel.model_path(path)
	if res == "":
		return
	var ps: PackedScene = load(res)
	if ps == null:
		return
	prev_model = ps.instantiate()
	OaLod.mark(prev_model)
	prev_vp.get_child(0).add_child(prev_model)
	var box := _node_aabb(prev_model, Transform3D())
	var c := box.get_center()
	var r := maxf(0.2, box.size.length() * 0.5)
	# kamera wycelowana w środek z odległości 2 · promień (0x432ed5: 2.0, CcCamera::PointAt) [kod: współczynnik]
	prev_center = c
	prev_cam.position = c + Vector3(0, r * 0.6, r * 2.0)
	prev_cam.look_at(c, Vector3.UP)

# Etap 271 (R112) [kod]: bryła szablonu (0x4312f5…0x4313fb) — instancja modelu bez węzłów „broken” (wszystkie), „shards”
# i „beam” (beam zostaje tylko przy nazwie szablonu „Search Light”, _stricmp z polem +0x14 = surowy napis NAME, np. „@3040”
# — w danych nigdy), z jednostkową macierzą i położeniem 0, potem CalcBox(+0x40, +0x34, true) (Cc 0x10016150 → 0x10016210:
# min / max po wszystkich wierzchołkach siatek +0x120 → +0x130, rekurencyjnie, także ukrytych i LOD; +0x34 = środek,
# +0x40 = półwymiary). Port: dokładne min / max wierzchołków siatek (wcześniej AABB siatek przekształcone macierzą —
# powiększone przy obrotach siatek) z tymi samymi wyłączeniami. CalcBox ma „else if”: wierzchołek, który podnosi maksimum,
# nie jest porównywany z minimum (0x10016210) — minimum zależy od kolejności wierzchołków CCF (np. łóżko z baldachimem:
# w grze z ∈ [−2.800, 2.853], w porcie ±2.853 — Etap 244) [uproszczenie: kolejność wierzchołków CCF nie trafia do glb].
var _mesh_verts := {}   # id siatki → PackedVector3Array

func _verts_of(mesh: Mesh) -> PackedVector3Array:
	var k := mesh.get_instance_id()
	if not _mesh_verts.has(k):
		var all := PackedVector3Array()
		if mesh is ArrayMesh:
			for si in mesh.get_surface_count():
				var arr := (mesh as ArrayMesh).surface_get_arrays(si)
				if arr[Mesh.ARRAY_VERTEX] != null:
					all.append_array(arr[Mesh.ARRAY_VERTEX])
		else:
			all = mesh.get_faces()
		_mesh_verts[k] = all
	return _mesh_verts[k]

# siatki usuwane z szablonu: węzeł o nazwie broken / shards / beam albo jego potomek (hierarchia z extras ccf_parent)
func _tmpl_skipped(n: Node3D) -> Dictionary:
	var keep_beam := false
	if n.has_meta("obj"):
		var t := _template(String((n.get_meta("obj") as Dictionary).get("path", "")))
		keep_beam = String(t.get("name", "")).to_lower() == "search light"
	var cut := ["broken", "shards"] if keep_beam else ["broken", "shards", "beam"]
	var par := {}
	var nodes := n.find_children("*", "Node3D", true, false)
	for c in nodes:
		var ex = c.get_meta("extras") if c.has_meta("extras") else null
		if ex is Dictionary and ex.has("ccf_parent"):
			par[String(c.name)] = String(ex["ccf_parent"])
	var out := {}
	for c in nodes:
		if not (c is MeshInstance3D):
			continue
		var nm := String(c.name)
		var guard := 0
		while nm != "" and guard < 64:
			if nm.to_lower() in cut:
				out[c] = true
				break
			nm = String(par.get(nm, ""))
			guard += 1
	return out

# bryła w układzie węzła (pamiętana na węzeł; model obiektu się nie zmienia), w innym układzie — AABB jej przekształcenia
var _tmpl_box := {}

func _node_aabb(n: Node3D, base: Transform3D) -> AABB:
	var k := n.get_instance_id()
	if not _tmpl_box.has(k):
		_tmpl_box[k] = _node_aabb_exact(n, Transform3D.IDENTITY)
	var lb: AABB = _tmpl_box[k]
	if base == Transform3D.IDENTITY:
		return lb
	return base * lb   # base przekształca układ węzła (jak dawne base · (węzeł⁻¹ · siatka))

func _node_aabb_exact(n: Node3D, base: Transform3D) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var skip := _tmpl_skipped(n)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if skip.has(mi) or (mi as MeshInstance3D).mesh == null:
			continue
		var xf: Transform3D = base * (n.global_transform.affine_inverse() * mi.global_transform if n.is_inside_tree() else _rel_xf(n, mi))
		for v in _verts_of((mi as MeshInstance3D).mesh):
			var p: Vector3 = xf * v
			lo = lo.min(p)
			hi = hi.max(p)
	if lo.x > hi.x:
		return AABB()
	return AABB(lo, hi - lo)

func _rel_xf(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D()
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = cur.transform * xf
		cur = cur.get_parent()
	return xf

# ------------------------------------------------------------------ obiekt trzymany (+0x4f8)

func _next_model_name() -> String:
	# licznik nazw „model%d” = największy numer z listy + 1 (0x42c303), nowy aktor go zwiększa (0x425c10) [kod]
	var n := 0
	for o in objects:
		var nm: String = o.get("name", "")
		if nm.length() > 5 and nm.begins_with("model") and nm.substr(5).is_valid_int():
			n = maxi(n, int(nm.substr(5)) + 1)
	return "model%d" % n

# 0x42c430: nowy obiekt z szablonu w punkcie startu kamery swobodnej (+0x480), w pokoju kamery, na początku listy;
# aktor: nazwa model%d, eskadra i znajdźka puste, drużyna 0, AI 1, pobyt w pokoju 1, agresja 50 (0x425c10) [kod]
func create_object(path: String) -> Dictionary:
	var t := _template(path)
	var o := {"kind": "MODL" if t.get("modl", false) else "OBJE", "pos": Vector3(free_start.x, free_start.y, -free_start.z),
		"rot": Vector3.ZERO, "room": room, "path": path}
	if o["kind"] == "MODL":
		o.merge({"name": _next_model_name(), "team": 0, "squad": "", "ai": 1, "pickup": "", "stay": 1, "aggr": 50})
	objects.push_front(o)
	var n := _make_node(o)
	obj_root.add_child(n)
	hold(o)
	held_new = true
	return o

func _make_node(o: Dictionary) -> Node3D:
	var res := OaHouseLevel.model_path(o["path"])
	var n: Node3D = null
	if res != "":
		var ps: PackedScene = load(res)
		if ps:
			n = ps.instantiate()
			OaLod.mark(n)
	if n == null:
		n = Marker3D.new()
	n.transform = OaHouseLevel.object_transform(o)
	n.set_meta("object", o["path"])
	n.set_meta("room", o.get("room", ""))
	n.set_meta("obj", o)
	return n

func _node_of(o: Dictionary) -> Node3D:
	if obj_root:
		for n in obj_root.get_children():
			if n.get_meta("obj", null) == o:
				return n
	return null

# 0x42c360: trzymanie obiektu — kursor ukryty, przyciski plików, mapy, pięter, wyjścia i panelu wyłączone (0x4298c0),
# kąt obrotu z macierzy obiektu (+0x4b0) [kod]
func hold(o: Dictionary) -> void:
	if not held.is_empty():
		return
	held = o
	held_node = _node_of(o)
	held_new = false
	held_snap = {"pos": o["pos"], "rot": o["rot"], "room": o.get("room", "")}
	held_move = Vector3.ZERO
	held_yaw = float(o["rot"].y)
	held_valid = true
	for id in [12, 13, 14, 0, 1, 2, 15, 3, 4, 5]:
		enabled[id] = false
	_ensure_marker()
	_room_visibility()
	# 0x42c38e…0x42c3a2: przy podniesieniu kursor ukryty (HideMouseCursor, gdy widoczny — NfMain +0x6a8); ruch myszy
	# przesuwa obiekt bez ruchu kursora (AfEngine rusza kursor tylko widoczny, Etap 253) [kod, Etap 264]
	if not OS.has_environment("OA_HE_TEST"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _release_hold() -> void:
	falling = false
	# postawienie / usunięcie / Esc (0x42c761, 0x42c803, 0x4285f3, 0x4289d5): ShowMouseCursor, gdy ukryty [kod]
	if not look:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	held = {}
	held_node = null
	if marker:
		marker.visible = false
	if marker_proj:   # 0x42cb01: bez obiektu +0x71 = 0
		marker_proj.visible = false
	_marker_sig = ""
	# 0x429970: przyciski z powrotem włączone
	for id in [12, 13, 14, 0, 1, 2, 15, 3, 4, 5]:
		enabled[id] = true
	if free:
		for id in [8, 9, 10, 11]:
			enabled[id] = false

func undo_held() -> void:
	if held.is_empty():
		return
	if held_new:
		delete_held()
		return
	held["pos"] = held_snap["pos"]
	held["rot"] = held_snap["rot"]
	held["room"] = held_snap["room"]
	if held_node:
		held_node.transform = OaHouseLevel.object_transform(held)
		held_node.set_meta("room", held["room"])
	_release_hold()
	_room_visibility()

func duplicate_at(p: Vector2) -> bool:
	if not VIEW.has_point(p):
		return false
	var ob := _pick_obj(p)
	if ob[0] == null:
		return false
	var src: Dictionary = ob[0].get_meta("obj")
	var o := create_object(src["path"])
	o["pos"] = src["pos"]
	o["rot"] = src["rot"]
	o["room"] = src.get("room", "")
	held_yaw = float(o["rot"].y)
	if held_node:
		held_node.transform = OaHouseLevel.object_transform(o)
		held_node.set_meta("room", o["room"])
	return true

func delete_held() -> void:
	if held.is_empty():
		return
	objects.erase(held)
	if held_node:
		held_node.queue_free()
	_release_hold()

func held_center() -> Vector3:
	if held_node == null:
		return aim
	var b := _node_aabb(held_node, Transform3D.IDENTITY)   # środek szablonu +0x34 w świecie (0x425a10) [kod]
	return held_node.global_transform * b.get_center() if b.size.length() > 0.0 else held_node.global_position

# Klatka (0x42c5d0): przesunięcie z myszy × odległość kamery od obiektu × 0.1, ruch z kontrolą (0x42ce10):
# podłoga najwyżej 8 (potem 25) jednostek pod środkiem — inaczej ruch cofnięty; nachodzenie na geometrię domu →
# znacznik czerwony, obiektu nie da się postawić (+0x48c = 0); przejście do innego pokoju zmienia pokój kamery
# stałej (0x42b700). Etap 170: z BSP domu — OaAircraft.editor_object_move (OBB po BSP: ściany i podłogi wypychają
# obiekt przez CcConstraint, portal → znacznik czerwony, na końcu kontrola z pozostałymi obiektami) [kod];
# OBB = bryła szablonu (+0x34 środek, +0x40 półwymiary) z wierzchołków siatek — _node_aabb (Etap 271, R112) [kod]. Bez danych
# BSP — fizyka Godota [uproszczenie].
func _update_held() -> void:
	if held.is_empty() or held_node == null:
		return
	var d := cam_pos.distance_to(held_center())
	var m := held_move * d * 0.1
	held_move = Vector3.ZERO
	if bsp_ok.size() > 0:
		_update_held_bsp(m)
		return
	if m.length_squared() > 0.0:
		var p0 := held_node.position
		held_node.position = p0 + m
		if not _floor_below(held_center(), 8.0) and not _floor_below(held_center(), 25.0):
			held_node.position = p0
	held_node.basis = OaMission.game_basis(Vector3(float(held["rot"].x), _shown_yaw(), float(held["rot"].z)))
	held_valid = not _overlaps(held_node)
	_sync_held()
	# pokój obiektu
	var c := held_center()
	if not (room_aabb.has(held["room"]) and room_aabb[held["room"]].has_point(c)):
		for r in room_aabb:
			if room_aabb[r].has_point(c):
				held["room"] = r
				held_node.set_meta("room", r)
				if not free and r != room and room_ok(r):
					var keep := cam_pos
					_set_room(r)
					cam_pos = keep
				break
	_update_marker()

func _update_held_bsp(m: Vector3, fall := false) -> Dictionary:
	_register_bodies()
	held_node.basis = OaMission.game_basis(Vector3(float(held["rot"].x), _shown_yaw(), float(held["rot"].z)))
	var lb := _node_aabb(held_node, Transform3D.IDENTITY)
	var xf := held_node.global_transform
	var c0: Vector3 = xf * lb.get_center()
	var sc := xf.basis.get_scale()
	var half := lb.size * 0.5 * sc
	var ri := OaAircraft.world_room_index(String(held.get("room", "")))
	if ri < 0:
		ri = bsp_room
	var r: Dictionary = OaAircraft.editor_object_move(null, c0, xf.basis.orthonormalized(), half, m, ri, bsp_ok, fall)
	var c: Vector3 = r["center"]
	held_node.global_position += c - c0
	held_valid = bool(r["valid"])
	_sync_held()
	var rn := OaAircraft.world_room_name(int(r["room"])) if int(r["room"]) >= 0 else String(held.get("room", ""))
	held["room"] = rn
	held_node.set_meta("room", rn)
	if int(r["cam_room"]) >= 0 and not free:   # 0x42d200: +0x472 = kamera swobodna
		var cr := OaAircraft.world_room_name(int(r["cam_room"]))
		if cr != room and room_ok(cr):
			var keep := cam_pos
			_set_room(cr)
			cam_pos = keep
	_update_marker()
	return r

# Etap 170: obiekty poziomu jako ciała dynamiczne (końcowa kontrola OBB 0x42d752 z +0x49 = 1); trzymany wyłączony.
func _register_bodies() -> void:
	if obj_root == null:
		return
	for n in obj_root.get_children():
		if not n.has_meta("oa_bodies"):
			var hs := []
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var mm: MeshInstance3D = mi
				if mm.mesh == null:
					continue
				var faces := mm.mesh.get_faces()
				if faces.is_empty():
					continue
				var hb := Node3D.new()
				mm.add_child(hb)
				OaAircraft.register_collision_body(hb, faces, OaAircraft.world_room_index(String(n.get_meta("room", ""))),
					PackedInt32Array())
				hs.append(hb)
			n.set_meta("oa_bodies", hs)
		for hb in n.get_meta("oa_bodies"):
			if is_instance_valid(hb):
				OaAircraft.set_collision_body_enabled(hb, n != held_node)

# kąt obrotu: krok π/4 z Shiftem (DIK 0x2a / 0x36 → ftol(kąt · 1.27324 + 0.5) · 0.785398, 0x42834c…0x428393),
# bez Shiftu kąt płynny [kod; readme.txt: „SHIFT — Snap object rotation 45 degrees”; Etap 80 miał to odwrotnie]
func _shown_yaw() -> float:
	if not Input.is_key_pressed(KEY_SHIFT) and not snap_test:
		return held_yaw
	return float(int(held_yaw * 1.27324 + 0.5)) * 0.785398

func _sync_held() -> void:
	var p := held_node.position
	held["pos"] = Vector3(p.x, p.y, -p.z)
	held["rot"] = Vector3(float(held["rot"].x), _shown_yaw(), float(held["rot"].z))

func _space() -> PhysicsDirectSpaceState3D:
	return vp_root.get_world_3d().direct_space_state if vp_root and vp_root.is_inside_tree() else null

func _floor_below(from: Vector3, dist: float) -> bool:
	return not _ray(from, from - Vector3(0, dist, 0)).is_empty()

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var s := _space()
	if s == null:
		return {}
	return s.intersect_ray(PhysicsRayQueryParameters3D.create(a, b))

func _overlaps(n: Node3D) -> bool:
	var s := _space()
	if s == null:
		return false
	var box := _node_aabb(n, n.global_transform)
	if box.size.length() < 0.001:
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	# prostopadłościan obiektu (wymiary ≥ 0.005 jak w 0x42ce10) zmniejszony o 5 %, uniesiony nad podłogę o 0.01
	sh.size = (box.size * 0.95).max(Vector3.ONE * 0.005)
	q.shape = sh
	q.transform = Transform3D(Basis(), box.get_center() + Vector3(0, 0.01, 0))
	return not s.intersect_shape(q, 1).is_empty()

# Etap 264 (R97): spadanie klatka po klatce jak w grze — niżej `fall_step`; poniższy opis i lot promieniem zostają
# dla domu bez danych BSP.
# Postawienie (LMB, 0x4284b7 → +0x48d, spadek do lądowania w 0x42c5d0): tylko przy znaczniku białym. Spadanie
# (0x428b04…0x428cdf): v += d·dt·3, położenie += v·dt·8, |v|² > 45 → obiekt usunięty (0x429970). d z szablonu
# (+0x10 → +0x28): GRAV w układzie obiektu (macierz węzła +0x58, 0x41baa0), bez GRAV (0, −1, 0) świata [kod].
# Przy |d| = 1 usunięcie wypada po t = √5 s, czyli po drodze 12·t² = 60 j. [rachunek z wzorów kodu: |v| = 3t, ∫8v dt]; d = 0 (znajdźki)
# — obiekt zostaje w miejscu. Bez danych BSP domu: lot do pierwszej przeszkody od razu (promień wzdłuż d) [uproszczenie
# tylko bez archiwum]; z BSP — klatkami (`fall_step`, Etap 264).
const DROP_MAX := 60.0

func drop_dir(o: Dictionary, n: Node3D) -> Vector3:
	var t := _template(String(o.get("path", "")))
	if t.has("grav"):
		var g: Vector3 = t["grav"]
		return n.global_transform.basis * Vector3(g.x, g.y, -g.z) if n else Vector3(g.x, g.y, -g.z)
	return Vector3(0, -1, 0)

var falling := false        # +0x48d — obiekt spada (Etap 264)
var fall_v := Vector3.ZERO  # +0x49c — prędkość spadania

# settle — test: klatki spadania od razu (dt 1/60), aż obiekt wyląduje albo zniknie.
func drop_held(settle := false) -> bool:
	if falling:
		return false        # 0x4284c9: LMB przy spadaniu bez skutku [kod]
	if held.is_empty() or not held_valid:
		_sound("wrong")
		return false
	if bsp_ok.size() > 0:
		falling = true
		fall_v = Vector3.ZERO
		held_move = Vector3.ZERO
		if settle:
			var p0 := held_center()
			var o0 := held
			var nk := 0
			for k in 6000:
				if not falling:
					break
				fall_step(1.0 / 60.0)
				nk += 1
			print("    spadanie %s: %d klatek, %s" % [OaHouseLevel._base(String(o0.get("path", ""))), nk,
				"usunięty" if not objects.has(o0) else "przesunięcie %s" % str((_node_of(o0).global_position if _node_of(o0) else p0) - p0)])
		return true
	var dir := drop_dir(held, held_node)
	if dir.length_squared() > 1e-8:
		dir = dir.normalized()
		var c := held_center()
		var box := _node_aabb(held_node, held_node.global_transform)
		var ext := absf(dir.x) * box.size.x * 0.5 + absf(dir.y) * box.size.y * 0.5 + absf(dir.z) * box.size.z * 0.5
		var hit := _ray(c, c + dir * (DROP_MAX + ext))
		if hit.is_empty() or c.distance_to(hit["position"]) - ext > DROP_MAX:
			delete_held()
			return true
		held_node.position += dir * (c.distance_to(hit["position"]) - ext)
	_sync_held()
	_place_held()
	return true

func _place_held() -> void:
	var placed := held
	_release_hold()
	_room_visibility()
	# 0x42c5d0: z kodem „extra” po postawieniu aktora okno ustawień (vtable +0x10 → 0x425d40) [kod]
	if cheat_extra and placed.get("kind", "") == "MODL":
		open_actor(placed)

# Spadanie (Etap 264, R97) [kod]: krok edytora (0x428b04…0x428cdf) — v += d·dt·3, przesunięcie += v·dt·8 (d jak
# `drop_dir`); klatka (0x42c5d0): |v|² > 45 → obiekt usunięty (0x42c71d…0x42c767); inaczej ruch z kontrolą 0x42ce10
# w trybie spadania (obiekty dynamiczne w liście kolizji, bez kontroli końcowej — 0x42d700); lądowanie, gdy ruch trafił
# na przeszkodę (wynik 0x42ce10) albo |d|² < 0.001 (0x42c7da): znacznik biały (+0x48c) → obiekt postawiony
# (0x425b20), czerwony → usunięty (0x42c843). Wcześniej port: lot promieniem do przeszkody w jednej klatce.
func fall_step(dt: float) -> void:
	if held.is_empty() or held_node == null:
		falling = false
		return
	var d := drop_dir(held, held_node)
	fall_v += d * dt * 3.0
	var m := fall_v * dt * 8.0
	if fall_v.length_squared() > 45.0:
		falling = false
		delete_held()
		return
	var yb := held_node.global_position
	var r := _update_held_bsp(m, true)
	if OS.has_environment("OA_E264_FALL"):
		print("E264 m=%s Δ=%s kol=%s ważny=%s" % [str(m), str(held_node.global_position - yb), r.get("collided"), held_valid])
	if bool(r.get("collided", false)) or d.length_squared() < 0.001:
		falling = false
		if held_valid:
			_place_held()
		else:
			delete_held()

# 0x42933c: jeden promień przez kursor — najbliższy obiekt z listy albo obiekt interaktywny [kod]
func _click_pick(p: Vector2) -> bool:
	var ia := ia_at(p)
	var r := _view_ray(p)
	var dia := _ia_hit(ia, r[0], r[1]) if not ia.is_empty() else INF
	var ob := _pick_obj(p)
	if ob[0] != null and float(ob[1]) <= dia:
		hold(ob[0].get_meta("obj"))
		return true
	if not ia.is_empty():
		ia_click(ia)
		return true
	return false

# podniesienie postawionego obiektu kliknięciem (0x42933c: promień przez kursor, obiekt z listy → 0x42c360) [kod;
# trafienie w prostopadłościan obiektu — uproszczenie]
func pick_at(p: Vector2) -> bool:
	var ob := _pick_obj(p)
	if ob[0] != null:
		hold(ob[0].get_meta("obj"))
		return true
	return false

func _pick_obj(p: Vector2) -> Array:
	if obj_root == null:
		return [null, INF]
	var vpp := (p - VIEW.position) / VIEW.size * Vector2(vp.size)
	var o := cam.project_ray_origin(vpp)
	var dir := cam.project_ray_normal(vpp)
	var best: Node3D = null
	var bd := INF
	for n in obj_root.get_children():
		if not n.visible or not n.has_meta("obj"):
			continue
		# prostopadłościan w układzie obiektu (ściślejszy niż AABB świata)
		var box := _node_aabb(n, Transform3D())
		var inv: Transform3D = n.global_transform.affine_inverse()
		var hit = box.intersects_ray(inv * o, (inv.basis * dir).normalized())
		if hit != null:
			var wd := o.distance_to(n.global_transform * Vector3(hit))
			if wd < bd:
				bd = wd
				best = n
	return [best, bd]

func _ensure_marker() -> void:
	if marker:
		return
	marker = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.orientation = PlaneMesh.FACE_Y
	marker.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = OaUi.tex(HE + "HE_marker")
	marker.material_override = mat
	vp_root.add_child(marker)

# Znacznik trzymanego obiektu — CcProjector +0x4a8 (Etap 187, z kodu):
# - konstruktor edytora (0x42a0a4…0x42a124): SetColor(0, 0, 0), SetPartial, AddToRoom(pokój startowy +0x4ec),
#   tekstura he_marker (+0x4ac), +0x71 = 0 (wyłączony), SetLighten — tryb końcowy 1 (rozjaśnianie);
# - klatka z trzymanym obiektem (0x42c898…0x42caef): kolor (1, 1, 1) przy +0x48c ≠ 0, inaczej (1, 0, 0); +0x71 = 1;
#   macierz +0x80 = jednostkowa obrócona o CcAxisRot::FromDirection(d) (d = GRAV szablonu +0x28, układ obiektu)
#   i przemnożona przez macierz węzła (wiersze × obrót węzła); początek +0x74 = środek bryły szablonu (+0x34)
#   w świecie (0x425a10); SetRoom(GetRoom węzła); głębokość +0xc4 = 30; półwymiary z d̂ i h = +0x40 szablonu:
#   +0xbc = (d̂z + d̂y)·h.x + d̂x·h.y, +0xc0 = (d̂x + d̂y)·h.z + d̂z·h.y (d spadania w dół → h.x, h.z; d = (0, 0, 1)
#   → h.x, h.y); bez obiektu +0x71 = 0 (0x42cb01).
# Rzutnik pokoju maluje przy rysowaniu tylko obiekty statyczne (+0x19a) — w edytorze geometria domu (Etap 146).
# Port: OaProjector.paint na statycznym BSP pokoju obiektu, warstwa w trybie rozjaśniania; bryła szablonu = AABB
# siatek obiektu w jego układzie (bryła szablonu, Etap 271 — _node_aabb) [kod]; znak półwymiaru < 0 = odwrócona oś (u → 1 − u).
# Bez danych BSP — dawny płaski prostokąt pod obiektem [uproszczenie].
func _update_marker() -> void:
	if marker == null or held_node == null:
		return
	if not bsp_geo.is_empty():
		marker.visible = false
		_update_marker_proj()
		return
	var box := _node_aabb(held_node, held_node.global_transform)
	var c := box.get_center()
	var hit := _ray(c, c - Vector3(0, 30, 0))
	marker.visible = not hit.is_empty()
	if hit.is_empty():
		return
	var s := maxf(box.size.x, box.size.z) * 1.2
	marker.position = hit["position"] + Vector3(0, 0.02, 0)
	marker.scale = Vector3(s, 1, s)
	(marker.material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1) if held_valid else Color(1, 0, 0)

# Etap 187: rzut znacznika (opis przy _update_marker)
func marker_params() -> Dictionary:
	var lb := _node_aabb(held_node, Transform3D.IDENTITY)
	var xf := held_node.global_transform
	var t := _template(String(held.get("path", "")))
	var g: Vector3 = t.get("grav", Vector3(0, -1, 0))   # układ gry (0x430f18: domyślnie (0, −1, 0))
	var dl := g
	if dl.length_squared() != 1.0 and dl.length_squared() > 0.0:   # 0x42ca83: normowanie, gdy |d|² ≠ 1
		dl = dl.normalized()
	var h := lb.size * 0.5
	var sx := (dl.z + dl.y) * h.x + dl.x * h.y
	var sy := (dl.x + dl.y) * h.z + dl.z * h.y
	var ax: Array = OaProjector.axes_from_direction(Vector3(g.x, g.y, -g.z))   # FromDirection(d) w układzie obiektu
	var bas := xf.basis.orthonormalized()
	var X: Vector3 = bas * (ax[0] as Vector3)
	var Y: Vector3 = bas * (ax[1] as Vector3)
	var Z: Vector3 = bas * (ax[2] as Vector3)
	if sx < 0.0:
		sx = -sx
		X = -X
	if sy < 0.0:
		sy = -sy
		Y = -Y
	return {"origin": xf * lb.get_center(), "axes": [X, Y, Z], "sx": sx, "sy": sy, "depth": 30.0,
		"color": Color(1, 1, 1) if held_valid else Color(1, 0, 0), "zero": g.length_squared() == 0.0}

func _update_marker_proj() -> void:
	var ri := OaAircraft.world_room_index(String(held.get("room", "")))
	if ri < 0:
		ri = bsp_room
	var p := marker_params()
	# GRAV (0, 0, 0) (znajdźki, bazy): w oryginale normowanie dzieli przez 0 (półwymiary NaN) i porównania z NaN odrzucają
	# każdy wielokąt — znacznik niewidoczny (Etap 246) [kod]; port też go nie rysuje
	if ri < 0 or ri >= bsp_geo.size() or bool(p["zero"]) or float(p["sx"]) <= 0.0 or float(p["sy"]) <= 0.0:
		if marker_proj:
			marker_proj.visible = false
		return
	if marker_proj == null:
		marker_proj = MeshInstance3D.new()
		marker_proj.name = "he_marker_proj"
		var mat := OaProjector.layer_material(OaUi.tex(HE + "HE_marker"), "cull_disabled", true)
		mat.render_priority = 1
		marker_proj.material_override = mat
		if OS.has_environment("OA_HE_MKTEST"):   # diagnostyka Etapu 187: siatka znacznika na wierzchu
			var sm := StandardMaterial3D.new()
			sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			sm.albedo_color = Color(1, 0, 1)
			sm.no_depth_test = true
			marker_proj.material_override = sm
		marker_proj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		vp_root.add_child(marker_proj)
	var sig := "%d|%s|%s|%s|%.4f|%.4f" % [ri, str(p["origin"]), str(p["axes"]), held_valid, p["sx"], p["sy"]]
	if sig != _marker_sig:
		_marker_sig = sig
		var g: Dictionary = bsp_geo[ri]
		var res := OaProjector.paint(g["tris"], g["surface"], g["portal"], p["origin"], p["axes"], p["sx"], p["sy"],
			p["depth"], {}, "he_marker")
		marker_proj.mesh = OaProjector.mesh(res["he_marker"]) if res.has("he_marker") else null
	marker_proj.set_instance_shader_parameter("tint", Color(p["color"].r, p["color"].g, p["color"].b, 1.0))
	marker_proj.visible = marker_proj.mesh != null and not OS.has_environment("OA_HE_NOMK")   # OA_HE_NOMK: test zrzutów
	if OS.has_environment("OA_HE_MKDBG") and marker_proj.mesh:   # diagnostyka Etapu 187
		print("MKDBG pokój %d środek %s sx %.3f sy %.3f siatka %s obiekt %s" % [ri, str(p["origin"]), p["sx"], p["sy"],
			str(marker_proj.mesh.get_aabb()), str(_node_aabb(held_node, held_node.global_transform))])

# mysz z trzymanym obiektem (0x427a00, zdarzenia 7/8): bez PPM — przesunięcie w poziomie wzdłuż osi kamery (kurs)
# × 0.02 na piksel; z PPM — x: obrót × 0.005, y: wysokość −dy × 0.02 [kod: zdarzenie 8 → oś −(+0x70) = −przód
# kamery, v > 0 = ruch myszy w dół przysuwa obiekt (0x427a24 / 0x42819e, AfEngine 0x10046cd0; OPEN_QUESTIONS 51) — w porcie
# +basis.z = ku kamerze, zgodnie]
func _held_mouse(rel: Vector2) -> void:
	if falling:   # 0x427a66 / 0x4282c7: ruch myszy przy spadaniu bez skutku [kod]
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		held_yaw += rel.x * 0.005
		held_move.y -= rel.y * 0.02
	elif cheat_freerotate and rel.y != 0.0 and (Input.is_physical_key_pressed(KEY_Z) or Input.is_physical_key_pressed(KEY_X)):
		# „freerotate” (zdarzenie 8, 0x427acc…0x427e30 / 0x427e35…): Z (DIK 0x2c) — obrót wokół lokalnej osi „przód”
		# (wiersz +0x70 macierzy świata), X (0x2d) — wokół osi „prawo” (+0x58), kąt = dy·0.02; wzór Rodriguesa na wierszach
		# macierzy węzła +0xa0 (v·c + (a × v)·s + a(a·v)(1 − c)), potem 0x42cb20 z kątami 0 [kod]; ruchu x nie zmienia.
		# Port: obrót w układzie Godota (odbicie z: oś przód → B.z, kąt bez zmiany znaku; oś prawo → B.x, kąt ze
		# znakiem przeciwnym) i powrót do kątów poziomu (`_game_angles`) [rachunek].
		_free_rotate(Input.is_physical_key_pressed(KEY_Z), rel.y * 0.02)
		return
	else:
		var b := Basis(Vector3.UP, cam.rotation.y)
		held_move += b.x * rel.x * 0.02
		held_move += b.z * rel.y * 0.02

func _free_rotate(fwd_axis: bool, th: float) -> void:
	if held.is_empty() or held_node == null:
		return
	var b := OaMission.game_basis(Vector3(float(held["rot"].x), _shown_yaw(), float(held["rot"].z)))
	var b2: Basis
	if fwd_axis:
		b2 = Basis(b.z.normalized(), th) * b
	else:
		b2 = Basis(b.x.normalized(), -th) * b
	var a := _game_angles(b2)
	held["rot"] = a
	held_yaw = a.y
	held_node.basis = OaMission.game_basis(a)
	_sync_held()

# Kąty poziomu (a1, a2, a3) z bazy Godota — odwrotność level_rotation M = Rz(−a3)·Rx(−a1)·Ry(a2) (wiersze):
# m21 = −sin(−a1), m20 / m22 = cos·sin a2 / cos·cos a2, m01 / m11 = sin(−a3)·cos / cos(−a3)·cos; m[i][j] = ±B.rows[j][i]
# (znak − przy (i == 2) ≠ (j == 2), game_basis) [rachunek]. Gra zamienia macierz na kąty przy zapisie przez
# CcAxisRot::FromMatrixRot (Cc 0x1002bb50) — gałąź rozkładu może dać inne kąty tej samej macierzy [rachunek].
static func _game_angles(b: Basis) -> Vector3:
	# GDScript b[i][j] = kolumna i, składowa j = B.rows[j][i]
	var m21 := -float(b[2][1])
	var m20 := -float(b[2][0])
	var m22 := float(b[2][2])
	var m01 := float(b[0][1])
	var m11 := float(b[1][1])
	var p := asin(clampf(-m21, -1.0, 1.0))
	var y := atan2(m20, m22)
	var r := atan2(m01, m11)
	return Vector3(-p, y, -r)

# ================================================================== część C (Etap 81): ustawienia

# Węzły obiektu interaktywnego: węzeł CcNull o nazwie z IAOB i siatka w jego punkcie (jak mission_game._mesh_at)
func _ia_mesh(ia: Dictionary) -> MeshInstance3D:
	if house == null:
		return null
	var key := String(ia["mesh"]).to_lower()
	if ia_mesh_cache.has(key):
		return ia_mesh_cache[key]
	var nn := house.find_child(String(ia["mesh"]), true, false) as Node3D
	if nn == null:
		return null
	var best: MeshInstance3D = null
	var bd := 0.1
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var d: float = mi.global_position.distance_to(nn.global_position)
		if d < bd:
			bd = d
			best = mi
	ia_mesh_cache[key] = best
	return best

func _ia_point(ia: Dictionary) -> Vector3:
	var nn := house.find_child(String(ia["mesh"]), true, false) as Node3D if house else null
	return nn.global_position if nn else Vector3.INF

# kąty otwarcia drzwi z danych instancji INS3 (+0x84, stopnie) — 0x433680: +0x24 = atof · (1/180) · (−π) [kod]
func _door_swing(name: String) -> float:
	if door_angles.is_empty():
		var wb := OaUi.read(world_path)
		for ch in OaHouseLevel.chunks(wb):
			if ch[0] == "CCFF":
				var ccf := OaUi.read(OaHouseLevel.Reader.new(ch[1]).s())
				var i := ccf.find(73)
				while i >= 0 and i + 0xa4 < ccf.size():
					if ccf.slice(i, i + 4).get_string_from_ascii() == "INS3":
						var nm := ccf.slice(i + 4 + 0x40, i + 4 + 0x80).get_string_from_ascii().to_lower()
						var ang := ccf.slice(i + 4 + 0x80, i + 4 + 0xa0).get_string_from_ascii()
						if nm != "" and ang != "":
							door_angles[nm] = ang.to_float()
					i = ccf.find(73, i + 1)
		door_angles["_"] = 0.0
	return float(door_angles.get(name.to_lower(), 95.0))

# Wygląd stanu (vtable[3], znacznik +8): drzwi otwarte obrócone o kąt z INS3 (0x4337d0); w Godocie znak jak w
# mission_game._set_door [kod + rachunek: kąt y przez RotateByYAxis z prawej to w kolumnach Ry(+θ), odbicie z — Ry(−θ)]; światło: pokój ciemny (+0x4c) przy wyłączonym (0x4357c0) — włącza światło za
# kamerą (0x42ab80) [kod]. Okno: węzły normal / broken (0x4350c0, Etap 170) [kod]. Roleta: vtable[1–3] = pusta 0x407260 —
# bez wyglądu i bez ruchu w edytorze, jak w porcie [kod]. Klapa — z kodu od Etapu 173 (niżej; audyt Etap 221).
func _ia_apply(ia: Dictionary) -> void:
	match String(ia["class"]):
		"IaDoor":
			var m := _ia_mesh(ia)
			if m:
				if not m.has_meta("base_yaw"):
					m.set_meta("base_yaw", m.rotation.y)
				# Etap 170: cel +0x24, kąt +0x28 dochodzi płynnie (+0x28 += (+0x24 − +0x28)·dt) — _ia_tick [kod, Etap 108]
				ia["swing_target"] = deg_to_rad(-_door_swing(ia["mesh"])) if int(ia["ints"][0]) != 0 else 0.0
				if not ia.has("swing"):
					ia["swing"] = ia["swing_target"]
					m.rotation.y = float(m.get_meta("base_yaw")) + float(ia["swing"])
		"IaHatch":
			# Etap 173 (R31): klapa edytora — konstruktor 0x4346d0…0x43470a: kąt zamknięcia +0x38 = składowa z kątów węzła
			# (+0x58), otwarcia +0x3c = z − π/2 (0x439fcc); wygląd vtable[3] 0x4347c0: z += (cel − z)·min(dt, 1), cel = +0x3c
			# przy Open (+0x18 = ints[0]) ≠ 0, inaczej +0x38; macierz z kątów węzła [kod]. Port: obrót wokół lokalnej osi z
			# węzła od kąta z pliku (odbicie osi z gry nie zmienia obrotu wokół z) [kod: CcAxisRot z flagą +0xc = 0 obraca
			# najpierw wokół z (0x1002bc4a…), więc z to obrót wokół lokalnej osi z węzła]. Znak: kąt z gry przez RotateByZAxis
			# (x' = c·x + s·y, z prawej) to w kolumnach Rz(−z), odbicie z go nie zmienia — otwarcie z − π/2 to w Godocie
			# +π/2 (jak klapa w misji: interactives.gd, kąt gry θ → −θ) [kod + rachunek, Etap 257; wcześniej port −π/2].
			var m := _ia_mesh(ia)
			if m:
				if not m.has_meta("base_basis"):
					m.set_meta("base_basis", m.basis)
				ia["hatch_target"] = PI * 0.5 if int(ia["ints"][0]) != 0 else 0.0
				if not ia.has("hatch"):
					ia["hatch"] = ia["hatch_target"]
					m.basis = (m.get_meta("base_basis") as Basis) * Basis(Vector3(0, 0, 1), float(ia["hatch"]))
		"IaLightswitch":
			dark_rooms[_room_of_point(_ia_point(ia))] = int(ia["ints"][0]) == 0
		"IaWindow":
			# Etap 170: wygląd okna (vtable[3] 0x4350c0): węzły GetByName „normal” i „broken” węzła okna; +0x18
			# (Broken, ints[0]) ≠ 0 → normal Hide, broken Unhide, inaczej odwrotnie (CcSrtNode vtable +0x1c / +0x20) [kod].
			# Części z extras ccf_parent; nazwy węzłów „broken” powtarzają się w domu — węzeł o tej nazwie najbliższy
			# siatce [uproszczenie — konwersja spłaszcza hierarchię, nazwy się powtarzają].
			var parts := _ia_window_parts(ia)
			var br := int(ia["ints"][0]) != 0
			for mi in parts[0]:
				mi.visible = not br
			for mi in parts[1]:
				mi.visible = br and not OaLod.is_lod(mi)

# Etap 170: hierarchia CCF domu z extras ccf_parent (konwersja jest płaska). Nazwa rodzica bywa niejednoznaczna
# (np. kilka węzłów „broken”; Godot dopisuje numer) — wybierany węzeł o tej nazwie najbliższy dziecku [uproszczenie].
func _house_children() -> Dictionary:
	if ia_mesh_cache.has("_children"):
		return ia_mesh_cache["_children"]
	var by_name := {}
	var all := house.find_children("*", "Node3D", true, false) if house else []
	for c in all:
		by_name[String(c.name)] = c
	var out := {}
	for c in all:
		var ex = c.get_meta("extras") if c.has_meta("extras") else null
		if not (ex is Dictionary and ex.has("ccf_parent")):
			continue
		var pn := String(ex["ccf_parent"])
		var best: Node3D = null
		var bd := INF
		for k in 64:
			var cand: String = pn if k == 0 else pn + str(k + 1)
			if by_name.has(cand):
				var d: float = (by_name[cand] as Node3D).global_position.distance_squared_to((c as Node3D).global_position)
				if d < bd:
					bd = d
					best = by_name[cand]
		if best:
			if not out.has(best):
				out[best] = []
			out[best].append(c)
	ia_mesh_cache["_children"] = out
	return out

func _ia_window_parts(ia: Dictionary) -> Array:
	var key := "w:" + String(ia["mesh"]).to_lower()
	if ia_mesh_cache.has(key):
		return ia_mesh_cache[key]
	var out := [[], []]
	var wn := house.find_child(String(ia["mesh"]), true, false) as Node3D if house else null
	if wn:
		var kids := _house_children()
		var stack: Array = []
		for c in kids.get(wn, []):
			var nm := String(c.name)
			var k := 0 if nm.begins_with("normal") else (1 if nm.begins_with("broken") else -1)
			if k >= 0:
				stack.append([c, k])
		while not stack.is_empty():
			var e: Array = stack.pop_back()
			var c: Node3D = e[0]
			if c is MeshInstance3D:
				out[e[1]].append(c)
			for cc in kids.get(c, []):
				stack.append([cc, e[1]])
	ia_mesh_cache[key] = out
	return out

func _ia_tick(dt: float) -> void:
	for ia in ias:
		if ia.has("swing_target"):
			var a: float = ia["swing"]
			a += (float(ia["swing_target"]) - a) * dt
			ia["swing"] = a
			var m := _ia_mesh(ia)
			if m and m.has_meta("base_yaw"):
				m.rotation.y = float(m.get_meta("base_yaw")) + a
		if ia.has("hatch_target"):
			var z: float = ia["hatch"]
			z += (float(ia["hatch_target"]) - z) * minf(dt, 1.0)
			ia["hatch"] = z
			var mh := _ia_mesh(ia)
			if mh and mh.has_meta("base_basis"):
				mh.basis = (mh.get_meta("base_basis") as Basis) * Basis(Vector3(0, 0, 1), z)

func _ia_apply_all() -> void:
	door_angles.clear()
	dark_rooms.clear()
	for ia in ias:
		_ia_apply(ia)

func _room_of_point(p: Vector3) -> String:
	for r in room_aabb:
		if room_aabb[r].has_point(p):
			return r
	return ""

# trafienie promieniem w obiekt interaktywny (siatka w jej układzie) — odległość albo INF
func _ia_hit(ia: Dictionary, o: Vector3, dir: Vector3) -> float:
	var m := _ia_mesh(ia)
	if m == null or not m.is_visible_in_tree():
		if String(ia["class"]) == "IaLightswitch":
			# włącznik: węzły on/off bez siatki — kula 0.5 wokół węzła [uproszczenie]
			var p := _ia_point(ia)
			if p == Vector3.INF:
				return INF
			var t := (p - o).dot(dir)
			return t if t > 0 and (o + dir * t).distance_to(p) < 0.5 else INF
		return INF
	var inv: Transform3D = m.global_transform.affine_inverse()
	var hit = m.get_aabb().intersects_ray(inv * o, (inv.basis * dir).normalized())
	return o.distance_to(m.global_transform * Vector3(hit)) if hit != null else INF

func _view_ray(p: Vector2) -> Array:
	var vpp := (p - VIEW.position) / VIEW.size * Vector2(vp.size)
	return [cam.project_ray_origin(vpp), cam.project_ray_normal(vpp)]

func ia_at(p: Vector2) -> Dictionary:
	if not VIEW.has_point(p) or house == null:
		return {}
	var r := _view_ray(p)
	var best := {}
	var bd := INF
	for ia in ias:
		var d := _ia_hit(ia, r[0], r[1])
		if d < bd:
			bd = d
			best = ia
	return best

# klik w obiekt interaktywny (vtable[2] z flagą „extra”, 0x429761) [kod]: drzwi — okno ustawień (0x433770);
# klapa — przełączenie otwarcia, z „extra” okno (0x434740); okno — tylko z „extra” okno (0x435060); roleta — nic;
# włącznik — przełączenie (0x4357a0)
func ia_click(ia: Dictionary) -> void:
	match String(ia["class"]):
		"IaDoor": _open_ia("door", ia)
		"IaHatch":
			if cheat_extra:
				_open_ia("hatch", ia)
			else:
				ia["ints"][0] = 1 if int(ia["ints"][0]) == 0 else 0
		"IaWindow":
			if cheat_extra:
				_open_ia("window", ia)
		"IaLightswitch":
			ia["ints"][0] = 1 if int(ia["ints"][0]) == 0 else 0
	_ia_apply(ia)

# Okna ustawień [kod: 0x433dd0, 0x434c80, 0x435320; bez plików układu — wyśrodkowane]:
# Door Settings (200): 200×210, „Open” (201) w (30,10), grupa wyłączna GadButtonGroup(30,35, krok 10×15):
# 202 Locked, 203–208 klucze niebieski / zielony / brązowy / różowy / biały / żółty (pola +0x1c, +0x58…+0x6c),
# Ok (0,170) / Cancel (95,170) szer. 105; Hatch Settings (209): 210×80, Open / Locked (30,10 / 30,30), Ok (45,45),
# Cancel (95,45); Window Settings (210): 230×80, Broken (211) / Bullet proof (212), Ok (55,45), Cancel (105,45).
func _open_ia(kind: String, ia: Dictionary) -> void:
	_open(kind)
	cfg_ia = ia
	cfg_vals = ia["ints"].duplicate()

const DOOR_FIELDS := [1, 2, 3, 4, 5, 6, 7]   # indeksy intów IAOB drzwi: +0x1c, +0x58…+0x6c
const DOOR_TEXTS := [[202, "Locked"], [203, "Locked (Blue Key)"], [204, "Locked (Green Key)"], [205, "Locked (Brown Key)"],
	[206, "Locked (Pink Key)"], [207, "Locked (White Key)"], [208, "Locked (Yellow Key)"]]

# GadCheckbox (AfEngine 0x1006c570): checkbox_check / checkbox_uncheck w (x, y), napis typewriter w
# (x + szer. obrazu, y + (wys. obrazu − wys. napisu) / 2) [kod]
func _checkbox(key: String, pos: Vector2, label: String, on: bool) -> void:
	var t := OaUi.tex("Graphics/Frontend/Window/" + ("checkbox_check" if on else "checkbox_uncheck"))
	var f := OaUi.font("typewriter")
	var w := 16.0
	var h := 16.0
	if t:
		draw_texture(t, pos)
		w = t.get_width()
		h = t.get_height()
	f.draw_line(self, pos + Vector2(w, int((h - f.height) / 2)), label, Vector2(1, 0), Color.WHITE)
	_hit[key] = Rect2(pos, Vector2(w + f.width(label), h))

# GadHorizDragbar (wartość 0–1): GadHorizDragbar::Render (AfEngine 0x1006d950) [kod, Etap 170]: scroll_left w (x, y),
# scroll_right w x + w − szer., tor scrollbar_horiz rozciągnięty między nimi, znacznik scrollbarmarker w
# x + szer.(lewy) + (w − lewy − prawy − znacznik)·wartość (+0x7c); wszystkie obrazy 16 × 16; wartość ×100 jak 0x426a30.
func _slider(key: String, pos: Vector2, w: float, v: float) -> void:
	var Wd := "Graphics/Frontend/Window/"
	var l := OaUi.tex(Wd + "scroll_left")
	var r := OaUi.tex(Wd + "scroll_right")
	var tr := OaUi.tex(Wd + "scrollbar_horiz")
	var mk := OaUi.tex(Wd + "scrollbarmarker")
	var sw := float(l.get_width()) if l else 16.0
	if tr: draw_texture_rect(tr, Rect2(pos + Vector2(sw, 0), Vector2(w - 2 * sw, sw)), true)
	if l: draw_texture(l, pos)
	if r: draw_texture(r, pos + Vector2(w - sw, 0))
	var span := w - 3 * sw
	if mk: draw_texture(mk, pos + Vector2(sw + floorf(span * clampf(v, 0, 1)), 0))
	_hit[key] = Rect2(pos, Vector2(w, sw))

func _textfield(key: String, pos: Vector2, w: float, text: String) -> void:
	var f := OaUi.font("typewriter")
	var r := Rect2(pos, Vector2(w, f.height + 2))
	draw_rect(r, Color(0, 0, 0, 0.7))
	var cur := "_" if cfg_field == key and int(Time.get_ticks_msec() / 400) % 2 == 0 else ""
	f.draw_line(self, pos + Vector2(2, 1), text + cur, Vector2(1, 0), Color.WHITE)
	_hit[key] = r

func _draw_cfg(C: Vector2) -> void:
	var f := OaUi.font("typewriter")
	match window:
		"door":
			_checkbox("c0", C + Vector2(30, 10), T(201, "Open"), int(cfg_vals[0]) != 0)
			for i in DOOR_FIELDS.size():
				_checkbox("c%d" % DOOR_FIELDS[i], C + Vector2(30, 35 + 15 * i), T(DOOR_TEXTS[i][0], DOOR_TEXTS[i][1]), int(cfg_vals[DOOR_FIELDS[i]]) != 0)
			_btn("ok", C + Vector2(0, 170), 105, T(13, "Ok"))
			_btn("cancel", C + Vector2(95, 170), 105, T(14, "Cancel"))
		"hatch", "window":
			var hw := window == "hatch"
			_checkbox("c0", C + Vector2(30, 10), T(201, "Open") if hw else T(211, "Broken"), int(cfg_vals[0]) != 0)
			_checkbox("c1", C + Vector2(30, 30), T(202, "Locked") if hw else T(212, "Bullet proof"), int(cfg_vals[1]) != 0)
			_btn("ok", C + Vector2(45 if hw else 55, 45), 100, T(13, "Ok"))
			_btn("cancel", C + Vector2(95 if hw else 105, 45), 100, T(14, "Cancel"))
		"actor":
			# okno „Settings” (0x426100, 310×320) [kod: układ, pola]
			var rows := [["Agressive", "aggr"], ["Skill", "skill"], ["Attack prio", "attack"], ["Pickup prio", "pprio"], ["Patrol prio", "patrol"]]
			for i in rows.size():
				f.draw_line(self, C + Vector2(10, 13 + 20 * i), rows[i][0], Vector2(1, 0), Color.WHITE)
				_slider("s_" + rows[i][1], C + Vector2(90, 10 + 20 * i), 200, float(cfg_actor[rows[i][1]]) * 0.01)
			_checkbox("c_ai", C + Vector2(10, 120), "Ai state", int(cfg_actor["ai"]) != 0)
			_checkbox("c_stay", C + Vector2(10, 140), "Stay in Room", int(cfg_actor["stay"]) != 0)
			var fl := [["Team", "team", 160], ["Squad", "squad", 180], ["Name", "name", 200], ["Pickup", "pickup", 220]]
			for r in fl:
				f.draw_line(self, C + Vector2(10, r[2]), r[0], Vector2(1, 0), Color.WHITE)
				_textfield("t_" + r[1], C + Vector2(90, r[2]), 100, String(cfg_actor[r[1]]))
			_btn("ok", C + Vector2(80, 270), 70, "Ok")
			_btn("cancel", C + Vector2(150, 270), 100, "Cancel")

# klik w oknie ustawień (poza przyciskami Ok/Cancel)
func _cfg_click(p: Vector2) -> bool:
	if window in ["door", "hatch", "window"]:
		for i in cfg_vals.size():
			if _hit.has("c%d" % i) and Rect2(_hit["c%d" % i]).has_point(p):
				var on := int(cfg_vals[i]) == 0
				# drzwi: zamki w grupie wyłącznej — GadButton::Input (0x1006be95…0x1006bea4, Enter 0x1006bd8b…) przy grupie
				# woła zawsze GadButtonGroup::SetState(ten, 1) (0x1006bb70: ten — 1, pozostałe — 0), więc ponowny klik
				# nie odznacza [kod, Etap 257; wcześniej port odznaczał]
				if window == "door" and i in DOOR_FIELDS:
					for k in DOOR_FIELDS:
						cfg_vals[k] = 0
					cfg_vals[i] = 1
					return true
				cfg_vals[i] = 1 if on else 0
				return true
	elif window == "actor":
		for k in ["ai", "stay"]:
			if _hit.has("c_" + k) and Rect2(_hit["c_" + k]).has_point(p):
				cfg_actor[k] = 0 if int(cfg_actor[k]) != 0 else 1
				return true
		for k in ["aggr", "skill", "attack", "pprio", "patrol"]:
			if _hit.has("s_" + k) and Rect2(_hit["s_" + k]).has_point(p):
				var r: Rect2 = _hit["s_" + k]
				cfg_actor[k] = clampi(int((p.x - r.position.x) / r.size.x * 100.0), 0, 100)
				return true
		for k in ["team", "squad", "name", "pickup"]:
			if _hit.has("t_" + k) and Rect2(_hit["t_" + k]).has_point(p):
				cfg_field = "t_" + k
				edit.text = String(cfg_actor[k])
				edit.visible = true
				edit.position = Vector2(-1000, -1000)
				edit.grab_focus()
				return true
	return false

# Ok: ustawienia obiektu interaktywnego zapisane w polach IAOB; aktor (0x426a30): agresja, umiejętność, priorytety
# = ftol(wartość · 100) (priorytet ataku nadpisywany przez patrol — +0x88, jak w kodzie), AI, pobyt, drużyna atoi,
# eskadra, nazwa, znajdźka [kod]
func _cfg_ok() -> void:
	match window:
		"door", "hatch", "window":
			for i in cfg_vals.size():
				cfg_ia["ints"][i] = int(cfg_vals[i])
			_ia_apply(cfg_ia)
		"actor":
			var o := cfg_obj
			o["aggr"] = int(cfg_actor["aggr"])
			o["ai"] = int(cfg_actor["ai"])
			o["stay"] = int(cfg_actor["stay"])
			o["team"] = OaHouseLevel._atoi(String(cfg_actor["team"]))
			o["squad"] = String(cfg_actor["squad"])
			o["name"] = String(cfg_actor["name"])
			o["pickup"] = String(cfg_actor["pickup"])
			o["skill"] = int(cfg_actor["skill"])
			o["pprio"] = int(cfg_actor["pprio"])
			o["patrol"] = int(cfg_actor["patrol"])
			o["attack"] = int(cfg_actor["patrol"])

func open_actor(o: Dictionary) -> void:
	_open("actor")
	cfg_obj = o
	cfg_field = ""
	cfg_actor = {"aggr": int(o.get("aggr", 50)), "skill": int(o.get("skill", 50)), "attack": int(o.get("attack", 50)),
		"pprio": int(o.get("pprio", 50)), "patrol": int(o.get("patrol", 50)), "ai": int(o.get("ai", 1)),
		"stay": int(o.get("stay", 1)), "team": str(int(o.get("team", 0))), "squad": String(o.get("squad", "")),
		"name": String(o.get("name", "")), "pickup": String(o.get("pickup", ""))}

# ------------------------------------------------------------------ test (OA_HE_TEST=1 / quit)

func _win_button_test_startpos() -> void:
	_open("startpos")
	_win_button("ok")

func _marker_check(_errors: Array, what: String) -> bool:
	_update_marker()
	var mp := marker_params()
	var nt := (marker_proj.mesh as ArrayMesh).get_faces().size() / 3 if marker_proj and marker_proj.mesh else 0
	print("    znacznik %s: zero %s, sx %.3f, sy %.3f, Z %s, trójkątów %d, widoczny %s, ważny %s" % [what, mp["zero"],
		mp["sx"], mp["sy"], str(mp["axes"][2]), nt, marker_proj != null and marker_proj.visible, held_valid])
	if bool(mp["zero"]):
		return marker_proj == null or not marker_proj.visible
	var tint: Color = marker_proj.get_instance_shader_parameter("tint") if marker_proj else Color()
	return marker_proj != null and marker_proj.visible and nt > 0 and not marker.visible \
		and tint.is_equal_approx(Color(1, 1, 1) if held_valid else Color(1, 0, 0))

func _check(errors: Array, ok: bool, what: String) -> void:
	print(("OK    " if ok else "BŁĄD  ") + what)
	if not ok:
		errors.append(what)

func _self_test() -> void:
	var errors := []
	await get_tree().process_frame
	_check(errors, house != null and world.get("rooms", []).size() > 0, "świat %s: %d pokoi, %d pięter" % [world_path,
		world.get("rooms", []).size(), world.get("floors", []).size()])
	_check(errors, room != "" and room_ok(room), "pokój startowy %s (%s), piętro %d" % [room, room_title, floor_cur])
	# kamera stała dąży do aim + (cam − aim)
	for i in 120:
		_update_camera(1.0 / 30.0)
	var want := aim + (cam_ofs_src - aim)
	_check(errors, cam_pos.distance_to(want) < 0.05, "kamera stała w <pokój>_cam (%.3f)" % cam_pos.distance_to(want))
	_press(9); _release(9)
	for i in 120:
		_update_camera(1.0 / 30.0)
	var w2 := aim + (cam_ofs_src - aim).rotated(Vector3.UP, PI / 4)
	_check(errors, rot_idx == 1 and cam_pos.distance_to(w2) < 0.05, "obrót o π/4 (idx %d)" % rot_idx)
	_press(8); _release(8)
	_press(8); _release(8)
	_check(errors, rot_idx == 7, "obrót wstecz z zawinięciem (idx %d)" % rot_idx)
	_press(8); _release(8)   # idx 6 → wróć do 0 kolejnymi
	rot_idx = 0
	_press(10); _release(10)
	_check(errors, zoom and img_vis[10][1] and not img_vis[10][0], "zbliżenie: obraz cam_zoom_2")
	_press(10); _release(10)
	_press(7); _release(7)
	_check(errors, free and not enabled[8] and not enabled[11] and img_vis[7][0] and cam.fov == 90.0, "kamera swobodna: przyciski wyłączone, FOV 90")
	# Etap 172 (R60): tło BCKD w trybie swobodnym, w położeniu kamery, chmury przesuwane 0.05·dt (0x42b2ca…) [kod]
	if String(world.get("backdrop", "")) != "":
		var v0: float = float(backdrop.get_meta("v", 0.0)) if backdrop else 0.0
		_update_backdrop(0.5)
		var dv: float = fposmod(float(backdrop.get_meta("v", 0.0)) - v0, 1.0) if backdrop else -1.0
		var ncl: int = backdrop.get_meta("clouds", []).size() if backdrop else 0
		_check(errors, backdrop != null and backdrop.visible and backdrop.global_position.distance_to(cam.global_position) < 1e-3
			and absf(dv - 0.025) < 1e-4,
			"tło %s: widoczne w trybie swobodnym, %d materiałów chmur (Δv %.4f)" % [world["backdrop"], ncl, dv])
	# Etap 170: kula kamery swobodnej po BSP domu (0x42a4d0)
	if bsp_ok.size() > 0:
		var p0 := cam_pos
		var r0 := room
		var dirs := [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, -1, 0)]
		var stops := 0
		var visited := {room: true}
		for dv in dirs:
			cam_pos = p0
			_set_room(r0)
			cam_pos = p0
			for k in 400:
				_move_free(dv * 0.1)
				visited[room] = true
			var far: float = (cam_pos - p0).dot(dv)
			if far < 39.0:
				stops += 1
			print("    kamera swobodna %s: %.2f j., pokój %s" % [str(dv), far, room])
		_check(errors, stops == dirs.size(), "kamera swobodna: kula zatrzymana przez BSP domu w %d/%d kierunkach" % [stops, dirs.size()])
		# przejścia przez portale: ruch ku <pokój>_aim pozostałych pokoi (cel przeliczany co krok)
		var reached := []
		for rr in world.get("rooms", []):
			var rn: String = rr["name"]
			if rn == r0 or not room_ok(rn):
				continue
			cam_pos = p0
			_set_room(r0)
			cam_pos = p0
			var goal: Vector3 = _null(rn + "_aim").global_position
			var key := [OaAircraft.world_room_index(r0), OaAircraft.world_room_index(rn)]
			var pts := []
			if bsp_portal_pts.has(key):
				var pc: Vector3 = bsp_portal_pts[key][0] / float(bsp_portal_pts[key][1])
				pts.append(Vector3(pc.x, cam_pos.y, pc.z))
			pts.append(goal)
			for g in pts:
				for k in 800:
					var dv2: Vector3 = g - cam_pos
					if dv2.length() < 0.2:
						break
					_move_free(dv2.normalized() * 0.1)
					visited[room] = true
			if room == rn:
				reached.append(rn)
			if OS.has_environment("OA_HE_DBG"):
				print("      portal %s→%s: %s" % [r0, rn, str(pts)])
				print("      ku %s: koniec %s (cel %s, %.2f j.) pokój %s" % [rn, str(cam_pos), str(goal), cam_pos.distance_to(goal), room])
		print("    pokoje odwiedzone: %s, osiągnięte wprost: %s" % [str(visited.keys()), str(reached)])
		_check(errors, visited.size() > 1, "kamera swobodna: zmiana pokoju przez portal BSP (%d pokoi)" % visited.size())
		cam_pos = p0
		_set_room(r0)
		cam_pos = p0
	_press(7); _release(7)
	_check(errors, not free and enabled[8] and cam.fov == 50.0, "kamera stała: FOV 50")
	if backdrop:
		_update_backdrop(0.0)
		_check(errors, not backdrop.visible, "tło ukryte w trybie stałym (0x42b47e) [kod]")
	# Etap 171: pokoje za portalami pokoju kamery (RenderRoom 0x1001c6a0) — maska szablonu i materiały z testem
	if bsp_ok.size() > 0:
		# Etap 174: z kamery startowej kuchni (poza pokojem, po stronie jadalni) portal do jadalni jest niewidoczny —
		# zrzut z Wine pokazuje ścianę [pomiar work/pomiary/etap174/por_portal_4.png]; z kamery we wnętrzu pokoju widać go
		var thr0 := _portal_rooms()
		_check(errors, room != "kitchen" or not thr0.has("dining_room"),
			"portale pokoju %s z kamery startowej: %s (bez jadalni, jak w Wine)" % [room, str(thr0.keys())])
		var keep_pos := cam.position
		cam.global_position = bsp_room_center[bsp_room]
		_room_visibility()
		var thr := _portal_rooms()
		var nb := 0
		for mi in house.find_children("*", "MeshInstance3D", true, false):
			if mi.visible and mi.has_meta("oa_stencil"):
				nb += 1
		_check(errors, thr.size() > 0 and portal_mask != null and portal_mask.visible and nb > 0,
			"portale pokoju %s z wnętrza: pokoje %s, siatek za portalami %d" % [room, str(thr.keys()), nb])
		# Etap 186: obiekt poziomu w pokoju za portalem (pętla obiektów RenderRoom 0x1001d9c2 → 0x10020d30) —
		# widoczny z materiałem z testem szablonu poziomu 1; obiekt w pokoju niewidocznym — ukryty
		if thr.size() > 0 and obj_root:
			var probe := Node3D.new()
			var pm := MeshInstance3D.new()
			pm.mesh = BoxMesh.new()
			probe.add_child(pm)
			probe.set_meta("room", String(thr.keys()[0]))
			obj_root.add_child(probe)
			var hidden := Node3D.new()
			var far_room := ""
			for rr in world.get("rooms", []):
				var rn := String(rr.get("name", "")) if rr is Dictionary else String(rr)
				if rn != "" and rn != room and not thr.has(rn):
					far_room = rn
					break
			hidden.set_meta("room", far_room)
			obj_root.add_child(hidden)
			portal_sig = ""
			_room_visibility()
			_check(errors, probe.visible and int(pm.get_meta("oa_stencil", 0)) == 1 and (far_room == "" or not hidden.visible),
				"obiekt w pokoju za portalem (%s): widoczny %s, poziom szablonu %d; obiekt w %s ukryty %s" % [thr.keys()[0], probe.visible,
				int(pm.get_meta("oa_stencil", 0)), far_room, not hidden.visible])
			obj_root.remove_child(probe); probe.free()
			obj_root.remove_child(hidden); hidden.free()
		# Etap 185: drugi poziom (RenderRoom głębokość + 1, CcCamera +0x9f0 = 2) — z punktu przy portalu kuchni df_1
		# widać przez jadalnię ogród; maska 2 = portal jadalni przycięty do ostrosłupa portalu kuchni
		if room == "kitchen":
			cam.global_position = Vector3(34.53, 5.33, -11.35)
			_room_visibility()
			var lv2 := _portal_levels()
			var n2 := 0
			for mi in house.find_children("*", "MeshInstance3D", true, false):
				if mi.visible and int(mi.get_meta("oa_stencil", 0)) == 2:
					n2 += 1
			_check(errors, int(lv2["rooms"].get("gablegarden", 0)) == 2 and portal_mask2 != null and portal_mask2.visible and n2 > 0,
				"portale 2. poziomu z kuchni: %s, maska2 %d tr., siatek 2. poziomu %d" % [str(lv2["rooms"]), (lv2["mask2"] as PackedVector3Array).size() / 3, n2])
		cam.position = keep_pos
		portal_sig = ""
		_room_visibility()
	# mapa i piętra
	_press(0); _release(0)
	_check(errors, map_on and not enabled[7], "mapa włączona, przyciski kamery wyłączone")
	# klik w mapie: szukamy punktu maski z pokojem dostępnym
	var clicked := false
	if _floor_has_map(floor_cur):
		var m: PackedByteArray = masks[floor_cur]
		for yy in range(0, 256, 4):
			for xx in range(0, 320, 4):
				var id := m[yy * 320 + xx]
				for rr in world["rooms"]:
					if int(rr["id"]) == id and rr["name"] != room and room_ok(rr["name"]):
						map_click(MAP_POS + Vector2(xx, yy))
						clicked = rr["name"] == room
						break
				if clicked: break
			if clicked: break
	_check(errors, clicked and not map_on, "klik w mapę → pokój %s, mapa zamknięta" % room)
	# piętra: df_3 ma pokoje z węzłami aim/cam na piętrach 1 i 2
	new_house("Game\\Worlds\\Dogfights\\df_3.world")
	var f0 := floor_cur
	var ok_floor := change_floor(f0 + 1) or change_floor(f0 - 1)
	_check(errors, ok_floor and floor_cur != f0 and fade == 0.0, "zmiana piętra %d → %d (%s)" % [f0, floor_cur, room])
	# zapis i odczyt
	var tn := "__oa_he_test"
	var lv0 := OaHouseLevel.parse_level(OaHouseLevel.load_bytes("A_Clean_Fight"))
	_check(errors, load_level("A_Clean_Fight", true) and objects.size() == lv0["objects"].size(), "wczytanie A_Clean_Fight: %d obiektów" % objects.size())
	_check(errors, has_start_pos(), "poziom ma pozycję startową")
	_check(errors, save_level(tn), "zapis " + tn)
	var back := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(tn))
	# kolejność: po wczytaniu i zapisie odwrócona w grupach MODL i OBJE (lista z dopisywaniem na początek)
	var m0: Array = lv0["objects"].filter(func(o): return o["kind"] == "MODL")
	var m1: Array = back["objects"].filter(func(o): return o["kind"] == "MODL")
	m0.reverse()
	var same := m0.size() == m1.size()
	for i in mini(m0.size(), m1.size()):
		same = same and m0[i]["name"] == m1[i]["name"]
	_check(errors, same and back["objects"][0]["kind"] == "MODL", "kolejność po zapisie: MODL odwrócone jak w oryginale")
	_check(errors, FileAccess.file_exists(OaHouseLevel.user_path(tn, ".afs")), "skrypt .afs zapisany")
	_check(errors, tn in OaHouseLevel.all_levels(), "zapis na liście poziomów")
	for e in [".level", ".afs"]:
		DirAccess.remove_absolute(OaHouseLevel.user_path(tn, e))
	# część B: obiekty (A_Clean_Fight wczytany, pokój sisters_room)
	for i in 3:
		await get_tree().physics_frame
	_check(errors, catalog.size() > 200, "katalog obiektów: %d szablonów" % catalog.size())
	# GRAV z kodu: obrazy / półki spadają w stronę ściany (+z obiektu), znajdźki nie spadają, reszta w dół świata
	var ng := catalog.filter(func(x): return x.has("grav")).size()
	var gp := _template("Game\\Objects\\Static\\painting_horse.object")
	var gz := catalog.filter(func(x): return x.has("grav") and Vector3(x["grav"]) == Vector3.ZERO).size()
	_check(errors, ng == 56 and gp.get("grav", Vector3.ONE) == Vector3(0, 0, 1) and gz == 33
		and drop_dir({"path": gp.get("path", "")}, null) == Vector3(0, 0, -1)
		and drop_dir({"path": "x"}, null) == Vector3(0, -1, 0), "GRAV: %d szablonów (%d zerowych), obraz → −z Godota" % [ng, gz])
	_open_select(0)
	await get_tree().process_frame
	_check(errors, window == "select" and sel_tabs.size() > 1 and win_items.size() > 0, "okno wyboru mebli: %d kategorii, %d pozycji" % [sel_tabs.size(), win_items.size()])
	_win_close()
	var n0 := objects.size()
	var o := create_object("Game\\Objects\\AirCrafts\\AcSpitfire.object")
	_check(errors, objects.size() == n0 + 1 and objects[0] == o and o["kind"] == "MODL" and not held.is_empty()
		and not enabled[13] and not enabled[15], "nowy aktor %s trzymany, przyciski plików wyłączone" % o.get("name", ""))
	_check(errors, o.get("name", "") == _next_model_name().replace(str(int(_next_model_name().substr(5))), str(int(_next_model_name().substr(5)) - 1)) and o["aggr"] == 50 and o["ai"] == 1 and o["stay"] == 1, "domyślne pola aktora (model%d, AI 1, pobyt 1, agresja 50)")
	var p0: Vector3 = held_node.position
	_held_mouse(Vector2(20, 0))
	_update_held()
	_check(errors, held_node.position.distance_to(p0) > 0.01, "przesunięcie myszą (%.2f)" % held_node.position.distance_to(p0))
	held_yaw = 0.5
	snap_test = true
	_update_held()
	snap_test = false
	_check(errors, absf(float(o["rot"].y) - 0.785398 * int(0.5 * 1.27324 + 0.5)) < 1e-5, "obrót z krokiem π/4 (%.3f)" % float(o["rot"].y))
	# Etap 170: OBB trzymanego obiektu po BSP domu (0x42ce10) — ściany zatrzymują obiekt
	if bsp_ok.size() > 0:
		var hp0: Vector3 = held_node.position
		var stopped := 0
		for dv in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0), Vector3(0, -1, 0)]:
			held_node.position = hp0
			for k in 300:
				held_move = dv * 0.2
				var dd := cam_pos.distance_to(held_center())
				held_move /= maxf(dd * 0.1, 1e-3)   # krok 0.2 j. niezależnie od odległości kamery
				_update_held()
			var far: float = (held_node.position - hp0).dot(dv)
			print("    obiekt %s: %.2f j., ważny %s, pokój %s" % [str(dv), far, held_valid, held.get("room", "")])
			if far < 59.0:
				stopped += 1
		_check(errors, stopped == 4, "trzymany obiekt zatrzymany przez BSP domu w %d/4 kierunkach" % stopped)
		held_node.position = hp0
		_sync_held()
		held_move = Vector3.ZERO
		_update_held()
	# Etap 187: znacznik = CcProjector na statycznym BSP pokoju (0x42c898…0x42caef)
	if not bsp_geo.is_empty():
		_check(errors, _marker_check(errors, "samolot"), "znacznik trzymanego samolotu (rzutnik)")
	var dropped := drop_held(true) if held_valid else false
	if not dropped:
		# miejsce zajęte — szukamy wolnego obok
		for k in 12:
			if held.is_empty(): break
			_held_mouse(Vector2(15, 0))
			_update_held()
			if held_valid:
				dropped = drop_held(true)
				break
	_check(errors, dropped and held.is_empty() and enabled[13], "postawienie obiektu (przyciski włączone)")
	# obraz spada w stronę ściany (−z Godota w układzie obiektu), wysokość bez zmian
	var nh := objects.size()
	var po := create_object("Game\\Objects\\Static\\painting_horse.object")
	var pn := held_node
	var pp0: Vector3 = pn.position
	var pdir := drop_dir(po, pn)
	if not bsp_geo.is_empty():
		_update_marker()
		var mp := marker_params()
		_check(errors, _marker_check(errors, "obraz") and absf((mp["axes"][2] as Vector3).y) < 1e-4,
			"znacznik obrazu: oś rzutu pozioma %s (GRAV (0, 0, 1))" % str(mp["axes"][2]))
	var pdrop := drop_held(true) if held_valid else false
	var pgone := objects.size() == nh
	# Etap 264: spadanie klatkami z kontrolą OBB (0x42ce10) — przy styku ze ścianą SAT może wypchnąć obiekt wzdłuż osi
	# o najmniejszej głębokości (półwymiary +0.007, 0x42d3b0), więc wysokość zmienia się najwyżej o jedną korektę
	# styku (< 0.01); wcześniej (lot promieniem) wysokość była dokładnie stała (1e-4)
	_check(errors, pdrop and held.is_empty() and absf(pdir.y) < 1e-5 and (pgone or (absf(pn.position.y - pp0.y) < 0.01
		and pn.position.distance_to(pp0) > 0.001)), "obraz: spadek poziomy %s (%.2f j.)" % ["— usunięty" if pgone else "do ściany",
		0.0 if pgone else pn.position.distance_to(pp0)])
	if not pgone:
		objects.erase(po)
		pn.queue_free()
	# podniesienie: obiekt widoczny w oknie kamery (środek prostopadłościanu w kadrze)
	for i in 60:
		_update_camera(1.0 / 30.0)
	var picked := false
	var target_o := {}
	for nd in obj_root.get_children():
		if not nd.visible or not nd.has_meta("obj"):
			continue
		var c := _node_aabb(nd, nd.global_transform).get_center()
		if cam.is_position_behind(c):
			continue
		var vpp := cam.unproject_position(c)
		if Rect2(Vector2.ZERO, Vector2(vp.size)).grow(-10).has_point(vpp):
			target_o = nd.get_meta("obj")
			picked = pick_at(VIEW.position + vpp / Vector2(vp.size) * VIEW.size)
			break
	_check(errors, picked and not held.is_empty(), "podniesienie obiektu kliknięciem (%s)" % (OaHouseLevel._base(held["path"]) if not held.is_empty() else "—"))
	if not held.is_empty():
		var hb := held
		_release_hold()
		_check(errors, objects.has(hb), "obiekt podniesiony i odłożony zostaje na liście")
	hold(o)
	delete_held()
	_check(errors, objects.size() == n0 and held.is_empty(), "usunięcie obiektu (Delete)")
	# Etap 266 (R105): kody AfCheat edytora — litery jak WM_CHAR, „extra” i „freerotate” ustawiają flagi [kod 0x425060]
	var ce0 := cheat_extra
	cheat_extra = false
	cheat_freerotate = false
	for ch in "xExtrafreerotat":
		for id in cheat.input(ch):
			_cheat_code(id)
	_check(errors, not cheat_extra and not cheat_freerotate, "kody: „Extra” / niedokończony „freerotat” bez skutku")
	for ch in "e1extra":
		for id in cheat.input(ch):
			_cheat_code(id)
	# bufor ciągły: „freerotat” + „e” (cyfra pominięta) wyzwala „freerotate”, potem „extra”
	_check(errors, cheat_extra and cheat_freerotate, "kod „extra” i „freerotate” z bufora ciągłego (cyfra pominięta)")
	cheat_freerotate = false
	for ch in "freerotate":
		for id in cheat.input(ch):
			_cheat_code(id)
	_check(errors, cheat_freerotate, "kod „freerotate”")
	# obrót wokół lokalnej osi „przód” (Z) i „prawo” (X): oś obrotu stała, pozostałe osie obrócone o kąt
	var fo := create_object("Game\\Objects\\Static\\painting_horse.object")
	var fb0 := held_node.global_transform.basis.orthonormalized()
	_free_rotate(true, 0.3)
	var fb1 := held_node.global_transform.basis.orthonormalized()
	_free_rotate(false, -0.2)
	var fb2 := held_node.global_transform.basis.orthonormalized()
	_check(errors, fb0.z.dot(fb1.z) > 0.99999 and absf(fb0.x.angle_to(fb1.x) - 0.3) < 1e-4
		and fb1.x.dot(fb2.x) > 0.99999 and absf(fb1.y.angle_to(fb2.y) - 0.2) < 1e-4
		and OaMission.game_basis(Vector3(held["rot"])).is_equal_approx(fb2),
		"freerotate: obrót 0.3 wokół osi „przód”, 0.2 wokół „prawo”, kąty poziomu %s" % str(held["rot"]))
	delete_held()
	cheat_extra = ce0
	cheat_freerotate = false
	# Esc: obiekt postawiony wraca na miejsce, nowy znika (0x425b70); D: duplikat pod kursorem (0x4285fe)
	o = objects.filter(func(x): return x["kind"] == "OBJE" and _node_of(x) != null and _node_of(x).visible)[0]
	hold(o)
	var pz: Vector3 = o["pos"]
	_held_mouse(Vector2(25, 0))
	_update_held()
	undo_held()
	_check(errors, held.is_empty() and Vector3(o["pos"]).distance_to(pz) < 1e-4 and objects.has(o), "Esc: obiekt wrócił na miejsce")
	var nd2 := _node_of(o)
	var c2 := _node_aabb(nd2, nd2.global_transform).get_center() if nd2 else Vector3.ZERO
	var dup := false
	var n1 := objects.size()
	if nd2 and not cam.is_position_behind(c2):
		var vp2 := cam.unproject_position(c2)
		dup = duplicate_at(VIEW.position + vp2 / Vector2(vp.size) * VIEW.size)
	_check(errors, dup and objects.size() == n1 + 1 and held_new and String(held["path"]) != "" , "D: duplikat obiektu pod kursorem (%s)" % (OaHouseLevel._base(held["path"]) if not held.is_empty() else "—"))
	if not held.is_empty():
		undo_held()
	_check(errors, objects.size() == n1 and held.is_empty(), "Esc: duplikat (nowy) usunięty")
	_win_button_test_startpos()
	_check(errors, not held.is_empty() and OaHouseLevel._base(held["path"]).to_lower() == "heyellow", "pozycja startowa z okna HePlrStartPos")
	delete_held()
	# część C: obiekty interaktywne i ustawienia (A_Clean_Fight: drzwi łazienka–pokój siostry, 2 włączniki)
	_check(errors, ias.size() == 3 and ias[0]["class"] == "IaDoor", "obiekty interaktywne poziomu: %d (%s)" % [ias.size(), ", ".join(ias.map(func(x): return x["mesh"]))])
	var wia := OaHouseLevel.world_interactives(world_path)
	_check(errors, wia.size() == 3, "obiekty interaktywne świata df_7: %d" % wia.size())
	var door: Dictionary = ias[0]
	var dm := _ia_mesh(door)
	var y0: float = dm.get_meta("base_yaw", dm.rotation.y) if dm else 0.0
	ia_click(door)
	_check(errors, window == "door" and cfg_vals.size() == 8, "klik w drzwi → okno ustawień drzwi")
	await get_tree().process_frame
	_cfg_click(Rect2(_hit["c4"]).get_center())   # zamek: klucz zielony (+0x5c)
	_cfg_click(Rect2(_hit["c1"]).get_center())   # „Locked” — gasi klucz (grupa wyłączna)
	var was_open := int(cfg_vals[0]) != 0
	_cfg_click(Rect2(_hit["c0"]).get_center())   # przełączenie „Open”
	_win_button("ok")
	if was_open:   # poziom miał drzwi otwarte — drugi raz, żeby skończyć na otwartych
		ia_click(door)
		await get_tree().process_frame
		_cfg_click(Rect2(_hit["c0"]).get_center())
		_win_button("ok")
	_check(errors, door["ints"] == [1, 1, 0, 0, 0, 0, 0, 0], "ustawienia drzwi zapisane (%s)" % [door["ints"]])
	# Etap 170: kąt dochodzi płynnie (+0x28 += (+0x24 − +0x28)·dt)
	_ia_tick(1.0 / 30.0)
	var part := absf(dm.rotation.y - y0) if dm else 0.0
	for k in 300:
		_ia_tick(1.0 / 30.0)
	_check(errors, dm != null and part < absf(dm.rotation.y - y0) * 0.9, "drzwi dochodzą do kąta płynnie (po 1 klatce %.2f rad)" % part)
	_check(errors, dm != null and absf(dm.rotation.y - y0) > 0.5, "drzwi otwarte obrócone (%.2f rad)" % ((dm.rotation.y - y0) if dm else 0.0))
	var afs := OaHouseLevel.afs_text("x", level_dict())
	_check(errors, afs.contains('DoorSetOpen( GetActorByName("%s") )' % door["mesh"]) and afs.contains('DoorLock( GetActorByName("%s"), false, false, false, false, false, false )' % door["mesh"]), "skrypt .afs: DoorSetOpen i DoorLock drzwi")
	var sw: Dictionary = ias[1]
	var v0 := int(sw["ints"][0])
	ia_click(sw)
	var sroom := _room_of_point(_ia_point(sw))
	_check(errors, int(sw["ints"][0]) != v0 and dark_rooms.get(sroom, false) == (int(sw["ints"][0]) == 0), "włącznik przełączony, pokój %s ciemny: %s" % [sroom, dark_rooms.get(sroom, false)])
	ia_click(sw)
	# okno ustawień aktora (kod „extra”)
	cheat_extra = true
	var actor: Dictionary = objects.filter(func(x): return x["kind"] == "MODL" and not OaHouseLevel._base(x["path"]).to_lower().begins_with("he"))[0]
	open_actor(actor)
	await get_tree().process_frame
	var sr: Rect2 = _hit["s_aggr"]
	_cfg_click(Vector2(sr.position.x + sr.size.x * 0.805, sr.get_center().y))
	_cfg_click(Rect2(_hit["c_ai"]).get_center())
	cfg_actor["team"] = "2"
	_win_button("ok")
	_check(errors, int(actor["aggr"]) == 80 and int(actor["team"]) == 2, "okno Settings aktora: agresja %d, drużyna %d, AI %d" % [actor["aggr"], actor["team"], actor["ai"]])
	cheat_extra = false
	# okna
	for w in ["new", "load", "save", "exit", "startpos"]:
		_open(w)
		queue_redraw()
		await get_tree().process_frame
		_check(errors, window == w and (w in ["exit", "startpos"] or win_items.size() > 0), "okno %s (%d pozycji)" % [w, win_items.size()])
		if w == "load" and _hit.has("list") and _hit["list"].has("track") and win_items.size() >= 2:
			# pasek listy (Etap 123): tor na dole → ostatni wpis, przeciągnięcie w górę → pierwszy, strzałka w dół → drugi
			var L: Dictionary = _hit["list"]
			var tr: Rect2 = L["track"]
			var ev := InputEventMouseButton.new(); ev.button_index = MOUSE_BUTTON_LEFT; ev.pressed = true
			mouse = Vector2(tr.get_center().x, tr.end.y - 1)
			_window_mouse(ev)
			var s_bot := win_sel
			var dragging := list_drag
			mouse = Vector2(tr.get_center().x, tr.position.y + 1)
			var mv := InputEventMouseMotion.new()
			mv.position = mouse
			if dragging:
				_list_drag_set(L, OaUi.dragbar_index(L, mouse.y, win_items.size()))
			var s_top := win_sel
			list_drag = false
			mouse = Rect2(L["down"]).get_center()
			_window_mouse(ev)
			_check(errors, dragging and s_bot == win_items.size() - 1 and s_top == 0 and win_sel == 1 and win_first <= win_sel,
				"pasek listy poziomów: tor → %d, przeciągnięcie → %d, strzałka → %d" % [s_bot, s_top, win_sel])
			# kółko (Etap 124): w dół → następny wpis
			var wv := InputEventMouseButton.new(); wv.button_index = MOUSE_BUTTON_WHEEL_DOWN; wv.pressed = true
			mouse = Rect2(L["area"]).get_center()
			var s0 := win_sel
			_window_mouse(wv)
			_check(errors, win_sel == s0 + 1, "kółko nad listą poziomów: %d → %d" % [s0, win_sel])
		_win_close()
	# Etap 170: okno — węzły normal / broken (0x4350c0); świat df_8 (okna window05 / window09)
	if new_house("Game\\Worlds\\Dogfights\\df_8.world"):
		var wins := ias.filter(func(x): return x["class"] == "IaWindow")
		var okw := 0
		for wi in wins:
			var parts := _ia_window_parts(wi)
			wi["ints"][0] = 1
			_ia_apply(wi)
			var a1: bool = parts[0].size() > 0 and parts[1].size() > 0 and parts[0].all(func(m): return not m.visible) \
				and parts[1].any(func(m): return m.visible)
			wi["ints"][0] = 0
			_ia_apply(wi)
			var a0: bool = parts[0].all(func(m): return m.visible) and parts[1].all(func(m): return not m.visible)
			print("    okno %s: normal %d, broken %d" % [wi["mesh"], parts[0].size(), parts[1].size()])
			if a1 and a0:
				okw += 1
		_check(errors, wins.size() > 0 and okw == wins.size(), "okna df_8: wygląd normal / broken (%d/%d)" % [okw, wins.size()])
	# Etap 173 (R31): klapa — otwarcie = z − π/2 wygładzane min(dt, 1) (0x4346d0, 0x4347c0); świat allied_4 (hatch01)
	if new_house("Game\\Worlds\\allied_4.world"):
		var hs := ias.filter(func(x): return x["class"] == "IaHatch")
		var okh := 0
		for h in hs:
			var m := _ia_mesh(h)
			if m == null:
				continue
			h["ints"][0] = 1
			_ia_apply(h)
			for k in 200:
				_ia_tick(0.05)
			var b0: Basis = m.get_meta("base_basis")
			var ang := (b0.inverse() * m.basis).get_euler().z
			h["ints"][0] = 0
			_ia_apply(h)
			for k in 200:
				_ia_tick(0.05)
			var zback := (b0.inverse() * m.basis).get_euler().z
			print("    klapa %s: otwarta z %.3f, zamknięta %.3f" % [h["mesh"], ang, zback])
			# kąt gry z − π/2 = w Godocie +π/2 wokół lokalnej z (Etap 257: rachunek RotateByZAxis + odbicie z, ta sama
			# konwencja co klapa misji potwierdzona obrazem w Etapie 64)
			if absf(ang - PI * 0.5) < 1e-3 and absf(zback) < 1e-3:
				okh += 1
		_check(errors, hs.size() > 0 and okh == hs.size(), "klapy allied_4: otwarcie (gra z − π/2 = Godot +π/2) i powrót (%d/%d)" % [okh, hs.size()])
	print("WYNIK: %d błędów" % errors.size())
	if OS.has_environment("OA_E264_LIT"):
		# Etap 264: ile widocznych powierzchni jeszcze oświetla Godot (materiał cieniowany, nie shader Cc, nie unshaded)
		var lit := {}
		var tot := 0
		for mi in vp_root.find_children("*", "MeshInstance3D", true, false):
			var m: MeshInstance3D = mi
			if not m.is_visible_in_tree() or m.mesh == null:
				continue
			for si in m.mesh.get_surface_count():
				tot += 1
				var mat = m.get_active_material(si)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
					var k := String(m.get_parent().name if m.get_parent() else "") + "/" + String(m.name)
					lit[k] = true
		print("E264 cieniowane przez Godota: %d z %d powierzchni; %s" % [lit.size(), tot, str(lit.keys().slice(0, 12))])
	if OS.get_environment("OA_HE_TEST") == "quit":
		OaDisplay.quit(get_tree(), 1 if errors.size() else 0)
