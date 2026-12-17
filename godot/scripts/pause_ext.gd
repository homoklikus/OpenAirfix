# Etap 310 (E10): menu pauzy w grze OpenAirfix Rozszerzonego (Esc) — zamiast okna „Airfix Dogfighter” z oryginału
# (mission_game.PauseWindow; zostaje w Classic i przy OA_OLD_MENU) [rozszerzenie]
#
# Te same polecenia co ImStandard: Wznowienie gry, Opcje, Restartowanie misji (tylko gra jednoosobowa), Wyjście do menu
# głównego; skróty R / Q jak dotąd. „Opcje” otwierają ekran Ustawień Rozszerzonego (OaSettingsExt) nad grą — bez
# zakładek, których w grze nie da się zmienić (język, pilot, katalog gry). Ten sam interfejs dla mission_game co
# PauseWindow: game, opt, open(), esc_event(), key().
extends OaMenuExt
class_name OaPauseExt

class SettingsInGame extends OaSettingsExt:
	func _rows() -> Array:
		var r := super._rows()
		if tab == 0:
			r = r.filter(func(x): return not (String(x[0]) in ["lang", "pilot", "dir"]))
		return r

var game                     # mission_game.gd
var opt = null               # otwarte Ustawienia (OaSettingsExt) albo null
var sel := 0
var _zones: Array = []
var _hz := -1
# pola czytane przez OaSettingsExt jako „frontend”
var language := "Polski"
var game_dir := ""
var pilot := ""
var screen := "pause": set = _set_screen

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fe = self
	_load_common()
	if OS.has_environment("OA_PAUSE_SHOT"):   # test: menu pauzy po 3 s („…:opcje” — z Ustawieniami), zrzut, koniec
		_pause_test.call_deferred(OS.get_environment("OA_PAUSE_SHOT"))

func _pause_test(spec: String) -> void:
	await get_tree().create_timer(3.0, true).timeout
	game._set_paused(true)
	if spec.ends_with(":opcje"):
		run_entry("options")
		opt.tab = 1
	await get_tree().create_timer(1.0, true, false, true).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(spec.trim_suffix(":opcje"))
	print("OA_PAUSE_SHOT: zapisano, wpisy %s" % [entries().map(func(x): return x[0])])
	get_tree().quit()

func T(id: int, fb: String) -> String:
	return String(game.texts.get(str(id), fb)) if game else fb

func _option(_k: String) -> void:
	pass

func _activate_main(_i: int) -> void:
	pass

func _set_screen(v: String) -> void:
	screen = v
	if v != "pause" and opt:   # „Wróć” w Ustawieniach (OaSettingsExt.act("back") ustawia screen = "main")
		opt.queue_free()
		opt = null
		screen = "pause"
		queue_redraw()

func entries() -> Array:
	var e := [["resume", L("Wznów grę", "Resume game"), "play"], ["options", L("Opcje", "Options"), "gear"]]
	if game and game.dogfight == null:
		e.append(["restart", L("Restartuj misję", "Restart mission"), "arrow"])
	e.append(["exit", L("Wyjście do menu głównego", "Exit to main menu"), "exit"])
	return e

func open() -> void:
	sel = 0
	if game:
		language = String(game.language)
		game_dir = String(game.game_dir)
		pilot = String(game.pilot_name)
	if opt:
		opt.queue_free()
		opt = null
	queue_redraw()

func esc_event() -> void:
	pass   # Esc obsługuje _nav (wciśnięcie zamyka menu)

func key(e: InputEventKey) -> void:
	if opt:
		return
	match e.keycode:
		KEY_R:
			if game and game.dogfight == null:
				game._restart()
		KEY_Q:
			if game:
				game._to_campaign("main")

func run_entry(k: String) -> void:
	if game == null:
		return
	match k:
		"resume": game._set_paused(false)
		"restart": game._restart()
		"exit": game._to_campaign("main")
		"options":
			opt = SettingsInGame.new(self)
			opt.back_label = L("Wróć", "Back")
			opt.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(opt)
			opt.open()
	queue_redraw()

func _process(_dt: float) -> void:
	if visible:
		queue_redraw()

# ------------------------------------------------------------------ rysowanie

func _z(r: Rect2, act: String, arg = null) -> void:
	_zones.append([r, act, arg])

func _draw() -> void:
	_layout()
	_zones.clear()
	if opt:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.03, 0.62))
	var ents := entries()
	var h := 210.0 + ents.size() * 88.0
	var r := R(660, 540 - h * 0.5, 600, h)
	_shadow(r, 12)
	_metal(r)
	for v in [Vector2(10, 10), Vector2(585, 10), Vector2(10, h - 15), Vector2(585, h - 15)]:
		_rivet(P(665 + v.x, 540 - h * 0.5 + 5 + v.y))
	var y := 540.0 - h * 0.5
	_text(f_bar_b, P(700, y + 52), L("GRA WSTRZYMANA", "GAME PAUSED"), fs(14), Color("c8bf9f"))
	_italic(f_osw_b, P(700, y + 108), L("Pauza", "Pause"), fs(54), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	var mn := String(game.get("mission_title")) if game and game.get("mission_title") != null else ""
	if mn != "":
		_text(f_bar, P(700, y + 140), _clip(f_bar, mn, fs(17), 520 * _s), fs(17), Color("d2c8a6"))
	y += 166.0
	for i in ents.size():
		var br := R(700, y, 520, 72)
		_z(br, "pick", i)
		var hot := sel == i
		var red := i == 0
		if red:
			_vgrad(_rect_pts(br), Color("d14334") if hot else Color("b8342a"), Color("7c160f"))
			draw_rect(br, Color("ffd0a0") if hot else Color("e1685b"), false, maxf(1.0, (3 if hot else 2) * _s))
		else:
			_vgrad(_rect_pts(br), Color("6a7650") if hot else Color("2b3122"), Color("2b3122"))
			draw_rect(br, Color("e3c97e") if hot else Color("6f7852"), false, maxf(1.0, 2 * _s))
		var col := Color("fff3e0") if red else Color("ece0bb")
		_draw_icon(String(ents[i][2]), br.position + Vector2(44, 36) * _s, fs(30), col, String(ents[i][2]) == "play", 2.2)
		_text(f_osw_b if red else f_osw, br.position + Vector2(84, 47) * _s, String(ents[i][1]), fs(30), col)
		y += 88.0
	var keys := L("↑ ↓ wybór · Enter zatwierdź · Esc wznów", "↑ ↓ select · Enter confirm · Esc resume")
	_text(f_bar, P(700, y + 14), keys, fs(15), Color("c8bf9f"))

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	for i in range(_zones.size() - 1, -1, -1):
		if (_zones[i][0] as Rect2).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if opt:
		return
	if e is InputEventMouseMotion:
		var h := _zone_at(e.position)
		if h >= 0 and _zones[h][1] == "pick":
			sel = int(_zones[h][2])
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		accept_event()
		var h := _zone_at(e.position)
		if h >= 0 and _zones[h][1] == "pick":
			run_entry(String(entries()[int(_zones[h][2])][0]))

func _nav(e: InputEvent) -> void:
	if not visible or opt:
		return
	var n := entries().size()
	var handled := true
	if e.is_action_pressed("ui_cancel"):
		run_entry("resume")
	elif e.is_action_pressed("ui_accept"):
		run_entry(String(entries()[sel][0]))
	elif e.is_action_pressed("ui_up"):
		sel = posmod(sel - 1, n)
	elif e.is_action_pressed("ui_down"):
		sel = posmod(sel + 1, n)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		queue_redraw()
