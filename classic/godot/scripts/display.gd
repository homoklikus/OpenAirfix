# OpenAirfix — obraz i interfejs na współczesnych ekranach (Etap 59).
#
# Oryginał działał w 640×480 („screen 640 480 0”, Dogfighter.exe); HUD rysował w pikselach tego ekranu, a menu było
# obrazem 640×480. Ten moduł nie zmienia układu oryginału — skaluje go:
#  * ui_scale(): skala interfejsu (HUD, okna w misji) — „auto” = wysokość ekranu / 480 (Etap 162; 1080p → 2.25, 1440p → 3,
#    2160p → 4.5), z „ostrymi pikselami” zaokrąglona w dół do liczby całkowitej (filtr najbliższy), albo stała;
#  * hud_rect(): obszar HUD — cały ekran albo środkowe 16:9 na ekranach szerszych (ultrawide 21:9, 32:9);
#  * fit_xform(): ekran 640×480 menu i okien dopasowany do okna z zachowaniem proporcji (pasy po bokach
#    wypełnia rysujący, np. przyciemnionym tłem);
#  * tryb okna (okno / pełny ekran / pełny ekran bez ramki), rozdzielczość okna, V-Sync, MSAA, limit klatek;
#  * skróty: Alt+Enter i F11 — pełny ekran (węzeł autoload „DisplayHub”).
# Ustawienia: user://openairfix.cfg, sekcja [obraz]. [projekt własny — nie dotyczy zachowania oryginału]
class_name OaDisplay
extends Node

const CFG := "user://openairfix.cfg"
const MODES := ["okno", "pelny", "bez_ramki"]
const MODE_NAMES := {"okno": "okno", "pelny": "pełny ekran", "bez_ramki": "pełny ekran bez ramki"}
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440),
	Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(1280, 960), Vector2i(1600, 1200)]
const UI_SCALES := ["auto", 1.0, 1.5, 2.0, 2.5, 3.0, 4.0]
const MSAA := [0, 2, 4, 8]
const FPS := [0, 60, 120, 144, 240]

static var mode := "okno"
static var window_size := Vector2i(1280, 720)
static var vsync := true
static var msaa := 2
static var fps_limit := 0
static var ui_scale_setting = "auto"     # "auto" albo liczba
static var crisp := false                # ostre piksele: tylko całkowite skale, filtr najbliższy
static var hud_16_9 := true              # HUD w środkowym 16:9 na ekranach szerszych
static var _loaded := false

static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		mode = String(cfg.get_value("obraz", "tryb", mode))
		if not mode in MODES:
			mode = "okno"
		var ws = cfg.get_value("obraz", "rozdzielczosc", window_size)
		if ws is Vector2i:
			window_size = ws
		vsync = bool(cfg.get_value("obraz", "vsync", vsync))
		msaa = int(cfg.get_value("obraz", "msaa", msaa))
		fps_limit = int(cfg.get_value("obraz", "limit_fps", fps_limit))
		ui_scale_setting = cfg.get_value("obraz", "skala_ui", ui_scale_setting)
		crisp = bool(cfg.get_value("obraz", "ostre_piksele", crisp))
		hud_16_9 = bool(cfg.get_value("obraz", "hud_16_9", hud_16_9))
	_loaded = true
	_launcher_overrides()

# Poprawka błędu (zgłoszenie użytkownika 2026-12-02; Classic poprawiana za zgodą — „zawsze wykryte błędy w wersji Classic
# poprawiaj”): tryb okna i rozdzielczość z launchera mają pierwszeństwo przed ustawieniem zapisanym w grze (dotąd zapisane
# „okno” wyłączało --fullscreen launchera — pełny ekran dopiero po F11, a „Okno bez ramki” launcher przekazywał jako zwykłe
# okno). Launcher podaje po „--”: --okno=pelny|okno|bez_ramki i --rozdzielczosc=SZERxWYS (flagi Godota --fullscreen /
# --resolution nie są widoczne dla skryptów). Wartości z wiersza poleceń nie są zapisywane — obowiązują w tej sesji.
static func _launcher_overrides() -> void:
	for a in OS.get_cmdline_user_args():
		var v := String(a)
		if v.begins_with("--okno="):
			var m := v.substr(7)
			if m in MODES:
				mode = m
		elif v.begins_with("--rozdzielczosc="):
			var p := v.substr(16).split("x")
			if p.size() == 2 and p[0].is_valid_int() and p[1].is_valid_int():
				window_size = Vector2i(int(p[0]), int(p[1]))

static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("obraz", "tryb", mode)
	cfg.set_value("obraz", "rozdzielczosc", window_size)
	cfg.set_value("obraz", "vsync", vsync)
	cfg.set_value("obraz", "msaa", msaa)
	cfg.set_value("obraz", "limit_fps", fps_limit)
	cfg.set_value("obraz", "skala_ui", ui_scale_setting)
	cfg.set_value("obraz", "ostre_piksele", crisp)
	cfg.set_value("obraz", "hud_16_9", hud_16_9)
	cfg.save(CFG)

static func _headless() -> bool:
	return DisplayServer.get_name() == "headless"

# smooth flight on a player's PC. The planes step 12 ms (83.3 Hz, AfVehicle) and Godot ran them from its
# 60 Hz physics: one or two steps a frame (1-1-2), so the plane, and the world behind the following camera, jerked
# about 20 times a second, more on a monitor above 60 Hz. Physics at 83 Hz steps every plane once a frame
# (OaAircraft.tick_rate = the physics rate, 12.05 ms), and physics interpolation draws the planes between physics
# frames; only the planes (mission_game.create_actor), everything else moves in _process as before. The camera,
# crosshair and trails follow the drawn plane. The headless server keeps 60 Hz and the 12 ms step.
# OA_SMOOTH=0 turns it off, OA_SMOOTH=1 forces it without a window (tests).
const SMOOTH_HZ := 83
static func smooth() -> bool:
	var e := OS.get_environment("OA_SMOOTH")
	return e == "1" or (e != "0" and not _headless())

# zastosowanie trybu okna, V-Sync, MSAA i limitu klatek
static func apply(tree: SceneTree) -> void:
	if not _loaded:
		load_settings()
	Engine.max_fps = fps_limit
	if smooth():
		Engine.physics_ticks_per_second = SMOOTH_HZ
		Engine.physics_jitter_fix = 0.0   # Godot: not with physics interpolation
		if tree and tree.root:
			tree.physics_interpolation = true
			tree.root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # planes switch it on
	if tree and tree.root:
		tree.root.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][MSAA.find(msaa) if msaa in MSAA else 1]
	if _headless():
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	match mode:
		"pelny":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		"bez_ramki":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		_:
			if Array(OS.get_cmdline_args()).any(func(x): return String(x).begins_with("--resolution")):
				return   # rozmiar z wiersza poleceń (testy, skróty) ma pierwszeństwo
			if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			var scr := DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			var ws := Vector2i(mini(window_size.x, scr.size.x), mini(window_size.y, scr.size.y))
			DisplayServer.window_set_size(ws)
			DisplayServer.window_set_position(scr.position + (scr.size - ws) / 2)

static func toggle_fullscreen(tree: SceneTree) -> void:
	mode = "okno" if mode != "okno" else "bez_ramki"
	save_settings()
	apply(tree)

# rozdzielczości do wyboru w trybie okna: lista stała + rozdzielczość ekranu, bez większych niż ekran
static func resolutions() -> Array:
	var out: Array = []
	var scr := Vector2i(1920, 1080) if _headless() else DisplayServer.screen_get_size(DisplayServer.window_get_current_screen())
	for r in RESOLUTIONS + [scr]:
		if r.x <= scr.x and r.y <= scr.y and not r in out:
			out.append(r)
	out.sort_custom(func(a, b): return a.x * a.y < b.x * b.y)
	return out

# ---------------------------------------------------------------- skala interfejsu

# skala HUD/okien dla wysokości ekranu h (piksele): auto = h/480; ostre piksele — w dół do całkowitej (min. 1)
static func ui_scale(h: float) -> float:
	if not _loaded:
		load_settings()
	# Etap 162: „auto” = h/480 — przy 640×480 HUD 1:1 jak w oryginale (wcześniej h/540 → 0.89 przy 480) [pomiar zrzutu]
	var s: float = h / 480.0 if String(ui_scale_setting) == "auto" else float(ui_scale_setting)
	s = maxf(s, 0.5)
	if crisp:
		s = maxf(1.0, floorf(s + 1e-4))
	return s

static func is_integer_scale(s: float) -> bool:
	return absf(s - roundf(s)) < 1e-4

# filtr tekstur interfejsu dla skali s: całkowita → najbliższy (piksele jak w oryginale), ułamkowa → liniowy
static func ui_filter(s: float) -> int:
	return CanvasItem.TEXTURE_FILTER_NEAREST if is_integer_scale(s) else CanvasItem.TEXTURE_FILTER_LINEAR

# obszar HUD w pikselach okna: cały ekran albo środkowe 16:9, gdy ekran jest szerszy
static func hud_rect(vs: Vector2) -> Rect2:
	if not _loaded:
		load_settings()
	if hud_16_9 and vs.x > vs.y * 16.0 / 9.0 + 1.0:
		var w := vs.y * 16.0 / 9.0
		return Rect2(Vector2((vs.x - w) * 0.5, 0.0), Vector2(w, vs.y))
	return Rect2(Vector2.ZERO, vs)

# ekran 640×480 dopasowany do prostokąta size (proporcje zachowane); ostre piksele — skala całkowita, gdy ≥ 1
static func fit_xform(size: Vector2) -> Transform2D:
	if not _loaded:
		load_settings()
	var s: float = minf(size.x / 640.0, size.y / 480.0)
	if crisp and s >= 1.0:
		s = floorf(s)
	return Transform2D(0.0, Vector2(s, s), 0.0, ((size - Vector2(640, 480) * s) * 0.5).floor())

static func fit_scale(size: Vector2) -> float:
	return fit_xform(size).get_scale().x

# opisy do ekranu opcji
static func describe() -> Array:
	var sc := "auto (%.2f×)" % ui_scale(DisplayServer.window_get_size().y if not _headless() else 1080.0) if String(ui_scale_setting) == "auto" else "%.1f×" % float(ui_scale_setting)
	return [
		"Tryb: " + String(MODE_NAMES.get(mode, mode)) + ("    Okno: %d×%d" % [window_size.x, window_size.y] if mode == "okno" else ""),
		"V-Sync: %s    MSAA: %s    Limit klatek: %s" % ["tak" if vsync else "nie", ("%d×" % msaa) if msaa > 0 else "wył.", str(fps_limit) if fps_limit > 0 else "brak"],
		"Skala interfejsu: %s    Ostre piksele: %s" % [sc, "tak" if crisp else "nie"],
		"HUD na ekranach panoramicznych: %s" % ("środkowe 16:9" if hud_16_9 else "cała szerokość"),
	]

# następna wartość z listy (cyklicznie)
static func cycle(list: Array, cur) -> Variant:
	var i := list.find(cur)
	return list[(i + 1) % list.size()]

# ---------------------------------------------------------------- węzeł autoload „DisplayHub”: skróty i start

# Wyjście z programu bez wycieków ObjectDB: najpierw OaSound.shutdown, potem chwila (0.2 s czasu zegarowego,
# drzewo zatrzymane) na zwolnienie odtwarzań przez wątek dźwięku, potem SceneTree.quit. Także zamknięcie okna
# (auto_accept_quit wyłączone w _ready). [projekt własny]
static var _quitting := false
static func quit(tree: SceneTree, code := 0) -> void:
	if _quitting or tree == null:
		return
	_quitting = true
	OaSound.shutdown(tree)
	tree.paused = true
	# czas zegarowy, nie klatek: przy --fixed-fps klatki biegną szybciej niż wątek dźwięku
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 200:
		await tree.process_frame
	# statyczne zasoby OaUi (OaMission — RefCounted z rozszerzenia, tekstury, czcionki) zwalniane na samym końcu,
	# bo rysowanie HUD w czasie oczekiwania tworzy je ponownie
	# Etap 108 (audyt R6, OQ 42): kursor menu (Input.set_custom_mouse_cursor w frontend.gd) trzymał teksturę do końca
	# procesu — zwalniana po RenderingServer („Texture with GL ID … leaked 5460 bytes”). Zdejmujemy go przed release.
	# Tylko gdy menu go ustawiło — w trybie headless samo wywołanie z null zostawia obiekt w ObjectDB.
	if Engine.has_meta("oa_custom_cursor"):
		Input.set_custom_mouse_cursor(null)
		Engine.remove_meta("oa_custom_cursor")
	OaUi.release()
	# diagnostyka (Etap 115): OA_LEAKID=<id> — opis obiektu o tym id przed wyjściem
	if OS.has_environment("OA_LEAKID"):
		var lo = instance_from_id(int(OS.get_environment("OA_LEAKID")))
		print("OA_LEAKID: ", lo, " klasa=", lo.get_class() if lo else "-", " skrypt=", lo.get_script().resource_path if lo and lo.get_script() else "-")
	tree.quit(code)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		OaDisplay.quit(get_tree())

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().auto_accept_quit = false
	load_settings()
	# konsola NfConsole (Etap 267) — warstwa nad grą, pod korekcją gamma
	var cl := CanvasLayer.new()
	cl.name = "OaConsoleLayer"
	cl.layer = 127
	add_child(cl)
	cl.add_child(OaConsole.new())
	apply.call_deferred(get_tree())
	if OS.has_environment("OA_DISP_LOG"):   # diagnostyka trybu okna (poprawka ustawień launchera, 2026-12-02)
		get_tree().create_timer(1.5).timeout.connect(func():
			print("OA_DISP_LOG: tryb=%s okno=%d rozmiar=%s ekran=%s" % [mode, DisplayServer.window_get_mode(),
				DisplayServer.window_get_size(), DisplayServer.screen_get_size()]))
	apply_gamma.call_deferred(get_tree())

# Korekcja gamma (Etap 139) [kod]: zmienna „screen_gamma” (0…100, domyślnie 50; user.ini „sets screen_gamma”) →
# AfEngine 0x1002afd2…0x1002aff8: g = 0.5 + 0.015·v (stałe 0x1007df0c / 0x1007d1f8) → wirtualna +0x28 ekranu.
# W gtDirect3D to nie jest pusta GtScreen::SetGamma z Cc.dll, lecz własna metoda ekranu D3D (vtable 0x1000510c,
# 0x10003d70): rampa IDirectDrawGammaControl::SetGammaRamp (+0x10) — wpis i = min(0xffff, ftol(i·256·g)) dla R, G
# i B, czyli liniowe mnożenie jasności ekranu przez g z obcięciem (domyślnie ×1.25). Rampa obejmuje cały obraz
# (także menu i HUD). Port: warstwa nad wszystkim mnożąca obraz ekranu; zrzut ekranu bez niej, jak bufor gry (Etap 273).
const GAMMA_SHADER := "shader_type canvas_item;\nuniform sampler2D scr : hint_screen_texture, filter_nearest;\nuniform float g = 1.25;\nvoid fragment() {\n\tCOLOR = vec4(min(texture(scr, SCREEN_UV).rgb * g, vec3(1.0)), 1.0);\n}\n"
static var _gamma_layer: CanvasLayer = null

static func gamma_value() -> float:
	return 0.5 + 0.015 * clampf(float(Controls.get_var("screen_gamma", "50")), 0.0, 100.0)

static func apply_gamma(tree: SceneTree) -> void:
	if tree == null:
		return
	var g := gamma_value()
	if _gamma_layer == null or not is_instance_valid(_gamma_layer):
		var cl := CanvasLayer.new()
		cl.name = "OaGamma"
		cl.layer = 128
		var r := ColorRect.new()
		r.name = "Rect"
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = GAMMA_SHADER
		sm.shader = sh
		r.material = sm
		cl.add_child(r)
		tree.root.add_child.call_deferred(cl)   # wołane także w trakcie budowania drzewa (autoload, wczytanie user.ini)
		_gamma_layer = cl
	var rect := _gamma_layer.get_node("Rect") as ColorRect
	(rect.material as ShaderMaterial).set_shader_parameter("g", g)
	_gamma_layer.visible = absf(g - 1.0) > 1e-4 and not OS.has_environment("OA_GAMMA_OFF")   # OA_GAMMA_OFF: pomiary [projekt własny, test]

# Kody silnika (Etap 266, R105) [kod AfEngine]: NfMain przy starcie (0x10043c0a…0x10043c2a) rejestruje AfCheat::AddCheat
# „hacker” (0) i „gogates” (1) z sobą jako AfCheatCallback — działają na każdym ekranie (WM_CHAR → AfCheat::Input,
# Dogfighter.exe 0x410c4a). NfMain::CheatCode (0x10048750): 1 → NfConsole::Execute("quit") (wyjście z gry); 0 → konsola
# (+0x644): niewidoczna → Activate(0.9), widoczna → Deactivate; oba grają próbkę `hidden` z Sound\Ingame (bank +0x6b0,
# 0x1004529c / 0x100487a1…). Konsola — scripts/console.gd (Etap 267).
static var engine_cheat: OaCheat = null

func _engine_cheat(c: String) -> void:
	if engine_cheat == null:
		engine_cheat = OaCheat.new()
		engine_cheat.add("hacker", 0)
		engine_cheat.add("gogates", 1)
	for id in engine_cheat.input(c):
		if OaSound.instance:
			OaSound.instance.play2d("Sound\\Ingame\\hidden")
		if id == 1:
			quit(get_tree())
		else:
			OaConsole.toggle()   # Etap 267: konsola NfConsole

# _input: przed menu i grą (oba obsługują Enter w _unhandled_key_input)
func _input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if e.unicode > 0 and e.unicode != 0xa7:   # WM_CHAR bez „§” (0x410c59) [kod]
		_engine_cheat(char(e.unicode))
	# konsola (Etap 267): WM_CHAR → NfConsole::Input("%c"); klawisze przy aktywnej konsoli tylko do niej (0x411d23…),
	# DIK 0x29 („`”) zamyka (0x1003e190) [kod]; F11 / Print obsłużone niżej jak dotąd
	var con := OaConsole.instance
	if con and con.active and not (e.keycode == KEY_F11 or e.keycode == KEY_PRINT):
		if e.physical_keycode == KEY_QUOTELEFT:
			con.active = false
		else:
			var ch := 0
			match e.keycode:
				KEY_BACKSPACE: ch = 8
				KEY_TAB: ch = 9
				KEY_ENTER, KEY_KP_ENTER: ch = 13
				KEY_ESCAPE: ch = 27
				_: ch = e.unicode if e.unicode >= 32 and e.unicode != 0xa7 else 0
			if ch > 0:
				con.char_input(ch)
		get_viewport().set_input_as_handled()
		return
	if e.keycode == KEY_F11 or (e.keycode in [KEY_ENTER, KEY_KP_ENTER] and e.alt_pressed):
		toggle_fullscreen(get_tree())
		get_viewport().set_input_as_handled()
	elif e.keycode == KEY_PRINT:
		# klawisz SysRq (DIK 0xb7) obsłużony w pętli wejścia przed menu i grą (0x411c5b) [kod]
		screenshot(get_tree())
		get_viewport().set_input_as_handled()


# Zrzut ekranu (Dogfighter.exe 0x412260) [kod]: przy pierwszym zrzucie CreateDirectory „ScreenShots” i szukanie
# pierwszego wolnego „ScreenShots\Img%05d.tga” od 0, potem kolejne numery; obraz ekranu jako GtTga
# (Convert(7)), w konsoli „Wrote %s.”. Zapis GtTga::Save (Cc.dll 0x10047630, Etap 253) [kod]: Convert(0x14), a gdy
# się nie da — Convert(8); nagłówek 18 B: typ 2 (bez kompresji, bez palety), szer./wys. z obrazu, bpp = 32 dla
# formatu 8, inaczej 24, bajt opisu 0x20 (początek w lewym górnym rogu — wiersze od góry), potem same piksele.
# Wywołanie: klawisz SysRq / PrintScreen albo polecenie „screenshot” (domyślnie F12). Port: user://ScreenShots
# (plików gry nie zmieniamy).

# Plik TGA jak GtTga::Save (Cc.dll 0x10047630) dla obrazu 24-bitowego [kod]; osobno, żeby dało się sprawdzić bez okna.
static func tga_bytes(img: Image) -> PackedByteArray:
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	var out := PackedByteArray()
	out.resize(18)
	out[2] = 2                                   # obraz RGB bez kompresji
	out.encode_u16(12, w)
	out.encode_u16(14, h)
	out[16] = 24
	out[17] = 0x20                               # początek w lewym górnym rogu (GtTga::Save 0x100476d9) [kod]
	var data := img.get_data()
	var px := PackedByteArray()
	px.resize(w * h * 3)
	for y in h:                                  # wiersze od góry (opis 0x20), kolejność BGR
		var src := y * w * 3
		var dst := y * w * 3
		for x in w:
			px[dst + x * 3] = data[src + x * 3 + 2]
			px[dst + x * 3 + 1] = data[src + x * 3 + 1]
			px[dst + x * 3 + 2] = data[src + x * 3]
	out.append_array(px)
	return out

static var _shot_n := -1
static func screenshot(tree: SceneTree) -> String:
	# Etap 273 (R117): gra zapisuje bufor (GtTga::Save), a rampa gamma działa dopiero przy wyświetlaniu — zrzut bez
	# korekcji; port: klatka narysowana bez warstwy gamma
	var hid := _gamma_layer != null and is_instance_valid(_gamma_layer) and _gamma_layer.visible
	if hid:
		_gamma_layer.visible = false
		RenderingServer.force_draw()
	var img := tree.root.get_texture().get_image()
	if hid:
		_gamma_layer.visible = true
	if img == null:
		return ""
	DirAccess.make_dir_recursive_absolute("user://ScreenShots")
	if _shot_n < 0:
		_shot_n = 0
		while FileAccess.file_exists("user://ScreenShots/Img%05d.tga" % _shot_n):
			_shot_n += 1
	var path := "user://ScreenShots/Img%05d.tga" % _shot_n
	_shot_n += 1
	var out := tga_bytes(img)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_buffer(out)
	f.close()
	print("Wrote %s." % ProjectSettings.globalize_path(path))
	OaConsole.output("Wrote %s.\n" % ProjectSettings.globalize_path(path))
	return path
