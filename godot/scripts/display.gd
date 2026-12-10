# OpenAirfix — obraz i interfejs na współczesnych ekranach (Etap 59).
#
# Oryginał działał w 640×480 („screen 640 480 0”, Dogfighter.exe); HUD rysował w pikselach tego ekranu, a menu było
# obrazem 640×480. Ten moduł nie zmienia układu oryginału — skaluje go:
#  * ui_scale(): skala interfejsu (HUD, okna w misji) — „auto” = wysokość ekranu / 480 (Etap 162; 1080p → 2.25, 1440p → 3,
#    2160p → 4.5), z „ostrymi pikselami” zaokrąglona w dół do liczby całkowitej (filtr najbliższy), albo stała;
#  * hud_rect(): obszar HUD — cały ekran albo środkowe 16:9 na ekranach szerszych (ultrawide 21:9, 32:9);
#  * fit_xform(): ekran 640×480 menu i okien dopasowany do okna z zachowaniem proporcji (pasy po bokach
#    wypełnia rysujący: menu — przyciemnione powiększone tło pokoju; pokój malowania, edytor domu i ekrany ładowania —
#    OaSideFill, przedłużenie blatu z krawędzi obrazu, Etap 279 [rozszerzenie]);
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
# Etap 280 (E3) [rozszerzenie]: filtrowanie anizotropowe, rozdzielczość renderowania 3D (ułamek okna; > 1 = supersampling,
# skalowanie dwuliniowe — jedyne w rendererze Compatibility), wygładzanie krawędzi przezroczystych (alpha to coverage
# przy MSAA dla materiałów z progiem alfy — płoty, liście, druty)
const ANISO := [0, 2, 4, 8, 16]
const RENDER_SCALES := [0.5, 0.75, 1.0, 1.5, 2.0]

static var mode := "okno"
static var window_size := Vector2i(1280, 720)
static var vsync := true
static var msaa := 2
static var fps_limit := 0
static var ui_scale_setting = "auto"     # "auto" albo liczba
static var crisp := false                # ostre piksele: tylko całkowite skale, filtr najbliższy
static var hud_16_9 := true              # HUD w środkowym 16:9 na ekranach szerszych
static var aniso := 8
static var render_scale := 1.0
static var alpha_aa := true
# Etap 282 (E5) [rozszerzenie]: oświetlenie obiektów w pikselach (wzór Cc LitPoint w shaderze fragmentów), cień pojazdu
# z sylwetki modelu (rzutnik pokoju z teksturą renderowaną z kierunku światła zamiast stałej tekstury `<typ>shadow`),
# poświata jasnych miejsc (glow Environment)
static var pixel_light := true
static var silhouette_shadow := true
static var glow := false
# Etap 283 (E5) [rozszerzenie]: gęstość efektów (cząstki dodatkowe z własnym losowaniem) i miękkie cząstki
const DENSITIES := [1, 2, 3]
static var effects_density := 2
static var soft_particles := true
static var pixel_fx_lights := true   # Etap 284: światła efektów na ścianach w pikselach (OaLightMapLight.PIX_SHADER)
static var _loaded := false

static func aniso_level() -> int:
	return maxi(ANISO.find(aniso), 0)

static func aniso_restart() -> bool:
	return int(ProjectSettings.get_setting("rendering/textures/default_filters/anisotropic_filtering_level", 3)) != aniso_level()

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
		aniso = int(cfg.get_value("obraz", "anizotropia", aniso))
		render_scale = float(cfg.get_value("obraz", "skala_3d", render_scale))
		alpha_aa = bool(cfg.get_value("obraz", "krawedzie_alfa", alpha_aa))
		pixel_light = bool(cfg.get_value("obraz", "oswietlenie_pikseli", pixel_light))
		silhouette_shadow = bool(cfg.get_value("obraz", "cien_sylwetki", silhouette_shadow))
		glow = bool(cfg.get_value("obraz", "poswiata", glow))
		effects_density = clampi(int(cfg.get_value("obraz", "gestosc_efektow", effects_density)), 1, 3)
		soft_particles = bool(cfg.get_value("obraz", "miekkie_czastki", soft_particles))
		pixel_fx_lights = bool(cfg.get_value("obraz", "swiatla_efektow_pikseli", pixel_fx_lights))
	_loaded = true
	_launcher_overrides()

# Poprawka po zgłoszeniu użytkownika (2026-12-02): tryb okna i rozdzielczość z launchera mają pierwszeństwo przed
# ustawieniem zapisanym w grze (dotąd zapisane „okno” wyłączało --fullscreen launchera, a „Okno bez ramki” launcher
# przekazywał jako zwykłe okno). Launcher podaje po „--”: --okno=pelny|okno|bez_ramki i --rozdzielczosc=SZERxWYS
# (flagi Godota --fullscreen / --resolution nie są widoczne dla skryptów). Wartości z wiersza poleceń nie są zapisywane —
# obowiązują w tej sesji (F11 i ekran Obraz dalej zmieniają i zapisują ustawienie gry) [rozszerzenie].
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
	cfg.set_value("obraz", "anizotropia", aniso)
	cfg.set_value("obraz", "skala_3d", render_scale)
	cfg.set_value("obraz", "krawedzie_alfa", alpha_aa)
	cfg.set_value("obraz", "oswietlenie_pikseli", pixel_light)
	cfg.set_value("obraz", "cien_sylwetki", silhouette_shadow)
	cfg.set_value("obraz", "poswiata", glow)
	cfg.set_value("obraz", "gestosc_efektow", effects_density)
	cfg.set_value("obraz", "miekkie_czastki", soft_particles)
	cfg.set_value("obraz", "swiatla_efektow_pikseli", pixel_fx_lights)
	cfg.save(CFG)
	# Etap 283 (poprawka E3): w rendererze Compatibility poziom anizotropii próbników bierze się z ustawienia projektu
	# rendering/textures/default_filters/anisotropic_filtering_level (czytanego przy starcie), a nie z Viewport —
	# zapis do pliku nadpisań projektu (application/config/project_settings_override), działa od następnego uruchomienia
	var ov := ConfigFile.new()
	ov.set_value("rendering", "textures/default_filters/anisotropic_filtering_level", aniso_level())
	ov.save("user://ustawienia_startowe.cfg")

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
		apply_viewport(tree.root, true)
		for vp in tree.root.find_children("*", "SubViewport", true, false):
			apply_viewport(vp, false)
		for mi in tree.root.find_children("*", "MeshInstance3D", true, false):
			apply_mesh(mi)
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

# Etap 280 (E3): jakość obrazu viewportu — anizotropia; skala renderowania 3D tylko dla okna gry (podglądy w pokoju
# malowania i edytorze mają stały rozmiar 640×480); podglądy dostają też MSAA okna [rozszerzenie]
static func apply_viewport(vp: Viewport, main: bool) -> void:
	vp.anisotropic_filtering_level = [Viewport.ANISOTROPY_DISABLED, Viewport.ANISOTROPY_2X, Viewport.ANISOTROPY_4X,
		Viewport.ANISOTROPY_8X, Viewport.ANISOTROPY_16X][ANISO.find(aniso) if aniso in ANISO else 3]
	if main:
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
		vp.scaling_3d_scale = clampf(render_scale, 0.25, 2.0)
	else:
		vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][MSAA.find(msaa) if msaa in MSAA else 1]

# Materiały siatki: filtr tekstur z mipmapami i anizotropią (poziom z viewportu), alpha to coverage dla progu alfy
# (bez wpływu na wygląd przy wyłączonym MSAA). Materiały wspólne zmieniane raz (meta). Shadery własne mają podpowiedź
# filter_linear_mipmap_anisotropic w próbniku [rozszerzenie]
static func apply_mesh(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	for i in mi.mesh.get_surface_count():
		var bm := mi.get_active_material(i) as BaseMaterial3D
		if bm == null:
			continue
		if bm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS or bm.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
			bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC if aniso > 0 else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR or bm.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_HASH:
			bm.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE if alpha_aa else BaseMaterial3D.ALPHA_ANTIALIASING_OFF

func _on_node_added(n: Node) -> void:
	if n is MeshInstance3D:
		apply_mesh.call_deferred(n)   # po ustawieniu siatki i materiałów przez tworzącego
	elif n is SubViewport:
		apply_viewport.call_deferred(n, false)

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
	var sc := "auto (%.2fx)" % ui_scale(DisplayServer.window_get_size().y if not _headless() else 1080.0) if String(ui_scale_setting) == "auto" else "%.1fx" % float(ui_scale_setting)
	return [
		"Tryb: " + String(MODE_NAMES.get(mode, mode)) + ("    Okno: %dx%d" % [window_size.x, window_size.y] if mode == "okno" else ""),
		"V-Sync: %s    MSAA: %s    Limit klatek: %s" % ["tak" if vsync else "nie", ("%dx" % msaa) if msaa > 0 else "wył.", str(fps_limit) if fps_limit > 0 else "brak"],
		"Skala interfejsu: %s    Ostre piksele: %s" % [sc, "tak" if crisp else "nie"],
		"HUD na ekranach panoramicznych: %s" % ("środkowe 16:9" if hud_16_9 else "cała szerokość"),
		"Filtrowanie anizotropowe: %s%s    Rozdzielczość 3D: %d%%" % [("%dx" % aniso) if aniso > 0 else "wył.",
			" (po restarcie)" if aniso_restart() else "", roundi(render_scale * 100.0)],
		"Wygładzanie krawędzi przezroczystych (z MSAA): %s" % ("tak" if alpha_aa else "nie"),
		"Oświetlenie: %s    Cienie: %s    Poświata: %s" % ["w pikselach" if pixel_light else "w wierzchołkach",
			"z sylwetki" if silhouette_shadow else "oryginalne", "tak" if glow else "nie"],
		"Efekty: gęstość %dx    Miękkie cząstki: %s    Światła: %s" % [effects_density, "tak" if soft_particles else "nie",
			"piksele" if pixel_fx_lights else "mapa"],
	]

# Etap 282 (E5): poświata (glow) w Environment misji [rozszerzenie]; obraz jest LDR (materiały unshaded, kolory ≤ 1),
# więc próg poniżej 1 — świecą wybuchy, ogień, światła i jasne ściany
static func apply_glow(e: Environment) -> void:
	e.glow_enabled = glow
	if glow:
		e.glow_hdr_threshold = 0.8
		e.glow_intensity = 1.0
		e.glow_strength = 1.0
		e.glow_bloom = 0.0
		e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
		for i in 7:
			e.set_glow_level(i, i >= 2 and i <= 4)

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
	apply_gamma.call_deferred(get_tree())
	if OS.has_environment("OA_DISP_LOG"):   # diagnostyka trybu okna (poprawka ustawień launchera, 2026-12-02)
		get_tree().create_timer(1.5).timeout.connect(func():
			print("OA_DISP_LOG: tryb=%s okno=%d rozmiar=%s ekran=%s" % [mode, DisplayServer.window_get_mode(),
				DisplayServer.window_get_size(), DisplayServer.screen_get_size()]))
	get_tree().node_added.connect(_on_node_added)   # Etap 280 (E3) [rozszerzenie]
	if OS.has_environment("OA_E280_LOG"):   # diagnostyka E3: filtry materiałów i poziom anizotropii po 5 s
		get_tree().create_timer(5.0).timeout.connect(func():
			var cnt := {}
			for mi in get_tree().root.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null: continue
				for i in m.mesh.get_surface_count():
					var am = m.get_active_material(i)
					var k: String = ("std f%d" % (am as BaseMaterial3D).texture_filter) if am is BaseMaterial3D else (am.get_class() if am else "brak")
					if am is ShaderMaterial and am.shader: k = "shader " + am.shader.resource_path.get_file()
					cnt[k] = int(cnt.get(k, 0)) + 1
			print("E280 aniso=", get_tree().root.anisotropic_filtering_level, " skala=", get_tree().root.scaling_3d_scale, " ", cnt))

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
	if e is InputEventJoypadButton:
		_pad_button(e)
		return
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

# Etap 281 (E4) [rozszerzenie]: pad w układzie pada (Controls.pad_mode) obsługuje menu bez klawiatury — Start = Esc
# zawsze; A = Enter, B = Esc, Back = Tab, krzyżak = strzałki tylko gdy scena zgłasza menu (pad_menu_active),
# w locie przyciski zostają przy wiązaniach jbuttonN z user.ini
const PAD_MENU_KEYS := {JOY_BUTTON_A: KEY_ENTER, JOY_BUTTON_B: KEY_ESCAPE, JOY_BUTTON_BACK: KEY_TAB,
	JOY_BUTTON_DPAD_UP: KEY_UP, JOY_BUTTON_DPAD_DOWN: KEY_DOWN, JOY_BUTTON_DPAD_LEFT: KEY_LEFT,
	JOY_BUTTON_DPAD_RIGHT: KEY_RIGHT}

func _pad_button(e: InputEventJoypadButton) -> void:
	if e.device != 0 or not Controls.pad_mode():
		return
	var key := 0
	if e.button_index == JOY_BUTTON_START:
		key = KEY_ESCAPE
	else:
		var sc := get_tree().current_scene
		if sc == null or not sc.has_method("pad_menu_active") or not sc.pad_menu_active():
			return
		key = int(PAD_MENU_KEYS.get(e.button_index, 0))
	if key == 0:
		return
	var k := InputEventKey.new()
	k.keycode = key
	k.physical_keycode = key
	k.pressed = e.pressed
	get_viewport().set_input_as_handled()
	Input.parse_input_event(k)
