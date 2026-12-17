# Etap 311 (E10): podsumowanie misji OpenAirfix Rozszerzonego — zamiast okna ImMissionEnd z oryginału
# (mission_game.EndWindow; zostaje w Classic i przy OA_OLD_MENU) [rozszerzenie]
#
# Te same dane i decyzje co w oryginale: wiersze punktacji SCORE_ROWS (liczba × wartość, wiersze z zerem pominięte),
# wynik misji i całkowity (od wyniku sprzed misji), osiągnięcia po sukcesie (newmedal / newweapon / newaircraft —
# teksty 534–536), przyciski „Kontynuuj kampanię” / „Powtórka misji” i „Wyjście do głównego menu” → _end_choice(0 / 1).
# Klawisze jak dotąd obsługuje mission_game._menu_key (Enter, Esc, R). Wiersze pojawiają się po kolei, liczniki
# odliczają do wyniku (jak GadCounter oryginału, bez jego grafiki).
extends OaMenuExt
class_name OaEndExt

const LABELS := {
	"ackills": ["Zestrzelone samoloty", "Aircraft shot down"], "gukills": ["Zniszczone cele naziemne", "Ground targets destroyed"],
	"wukills": ["Zatopione okręty", "Ships sunk"], "friendlykills": ["Straty własne", "Friendly kills"],
	"armor": ["Stan kadłuba (%)", "Hull condition (%)"], "fuel": ["Paliwo (%)", "Fuel (%)"],
	"tech_star": ["Technika — gwiazdy", "Tech — stars"], "tech_cross": ["Technika — krzyże", "Tech — crosses"],
	"paintglue": ["Farba i klej", "Paint and glue"], "schematics": ["Plany", "Plans"], "modelkits": ["Modele", "Model kits"],
	"crashes": ["Rozbicia", "Crashes"]}

var game                     # mission_game.gd
var rows: Array = []         # [nazwa, liczba, wartość, razem]
var _t := 0.0
var _zones: Array = []
var _hz := -1
var _shot_done := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	fe = self
	_load_common()

var language: String:
	get:
		return String(game.language) if game else "Polski"

func success() -> bool:
	return game != null and String(game.result).contains("SUKCES")

func build() -> void:
	rows.clear()
	var counts: Dictionary = game.end_score.get("counts", {}) if game else {}
	for r in game.SCORE_ROWS:
		var k := int(counts.get(r[0], 0))
		if k != 0:
			rows.append([String(r[0]), k, int(r[1]), k * int(r[1])])

func mission_total() -> int:
	return int(game.end_score.get("total", 0)) if game else 0

func achievements() -> Array:
	var out := []
	if not success():
		return out
	for pair in [["newmedal", 534, "Nowy medal.", "medal"], ["newweapon", 535, "Nowa broń.", "target"], ["newaircraft", 536, "Nowy samolot.", "plane"]]:
		if String(game.console_vars.get(pair[0], "")).to_lower() == "true" or (pair[0] == "newmedal" and not game.medals.is_empty()):
			out.append([String(game.texts.get(str(pair[1]), pair[2])), pair[3]])
	return out

func _process(dt: float) -> void:
	if not visible:
		_t = 0.0
		rows.clear()
		return
	if rows.is_empty() and _t == 0.0:
		build()
	_t += dt
	queue_redraw()
	if OS.has_environment("OA_END_SHOT") and not _shot_done and _t > 4.0:   # test: zrzut po 4 s i koniec
		_shot_done = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_END_SHOT"))
		print("OA_END_SHOT: zapisano, wiersze %s, wynik %d" % [rows.map(func(r): return r[0]), mission_total()])
		get_tree().quit()

# ile z wiersza widać po czasie: wiersze co 0.45 s, liczenie 0.35 s
func _row_progress(i: int) -> float:
	return clampf((_t - 0.3 - i * 0.45) / 0.35, 0.0, 1.0)

func _done_counting() -> float:
	return clampf((_t - 0.3 - rows.size() * 0.45) / 0.6, 0.0, 1.0)

# ------------------------------------------------------------------ rysowanie

func _icon_path(name: String) -> String:
	if name == "medal":
		return "M12 3a6 6 0 100 12 6 6 0 000-12zM8 14l-2 8 6-3 6 3-2-8"
	return String(ICON.get(name, ""))

func _rtext(f: Font, pos: Vector2, s: String, px: int, col: Color) -> void:   # tekst wyrównany do prawej do pos.x
	_text(f, pos - Vector2(f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, 0), s, px, col)

func _z(r: Rect2, act: String, arg = null) -> void:
	_zones.append([r, act, arg])

func _hot(act: String) -> bool:
	return _hz >= 0 and _hz < _zones.size() and _zones[_hz][1] == act

func _btn(r: Rect2, label: String, act: String, red: bool, icon: String) -> void:
	_z(r, act)
	var hot := _hot(act)
	if red:
		_vgrad(_rect_pts(r), Color("d14334") if hot else Color("c3362a"), Color("7c160f"))
		draw_rect(r, Color("ffd0a0") if hot else Color("e1685b"), false, maxf(1.0, 2 * _s))
	else:
		_vgrad(_rect_pts(r), Color("6a7650") if hot else Color("2b3122"), Color("2b3122"))
		draw_rect(r, Color("e3c97e") if hot else Color("6f7852"), false, maxf(1.0, 2 * _s))
	var col := Color("fff3e0") if red else Color("ece0bb")
	var f := f_osw_b if red else f_osw
	var px := fs(26)
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x0 := r.position.x + (r.size.x - tw - px - 12 * _s) * 0.5
	_draw_icon(icon, Vector2(x0 + px * 0.5, r.get_center().y), px, col, icon == "play", 2.2)
	_text(f, Vector2(x0 + px + 12 * _s, r.get_center().y + px * 0.36), label, px, col)

func _draw() -> void:
	_layout()
	_zones.clear()
	if game == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.04, 0.05, 0.03, 0.7))
	var ok := success()
	var r := R(360, 120, 1200, 840)
	_shadow(r, 14)
	_metal(r)
	for v in [Vector2(10, 10), Vector2(1185, 10), Vector2(10, 825), Vector2(1185, 825)]:
		_rivet(P(365 + v.x, 125 + v.y))
	_text(f_bar_b, P(400, 176), L("PODSUMOWANIE MISJI", "MISSION DEBRIEF"), fs(15), Color("c8bf9f"))
	var title := String(game.texts.get("529" if ok else "530", "Misja wygrana" if ok else "Misja przegrana"))
	_italic(f_osw_b, P(400, 240), title, fs(60), Color("bfe08a") if ok else Color("ff8a70"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	# lista punktów
	var pr := R(400, 270, 660, 560)
	_paper(pr)
	_text(f_bar_b, pr.position + Vector2(24, 36) * _s, L("PUNKTACJA", "SCORE"), fs(14), Color("6a6248"))
	_rtext(f_bar_b, P(800, 306), L("ILOŚĆ", "COUNT"), fs(12), Color("6a6248"))
	_rtext(f_bar_b, P(870, 306), L("× PKT", "× PTS"), fs(12), Color("6a6248"))
	_rtext(f_bar_b, P(1030, 306), L("RAZEM", "TOTAL"), fs(12), Color("6a6248"))
	var y := 318.0
	var per := mini(rows.size(), 12)
	if rows.is_empty():
		_text(f_type, P(424, y + 40), L("Brak punktów w tej misji.", "No points scored in this mission."), fs(20), C_INK2)
	for i in per:
		var p := _row_progress(i)
		if p <= 0.0:
			break
		var row: Array = rows[i]
		var rr := R(410, y, 640, 40)
		if i % 2 == 0:
			draw_rect(rr, Color(0.55, 0.47, 0.3, 0.08))
		var ic := OaUi.tex("Graphics/frontend/missionsuccess/" + String(row[0]))
		if ic:
			draw_texture_rect(ic, Rect2(rr.position + Vector2(8, 4) * _s, Vector2(32, 32) * _s), false)
		var lab: Array = LABELS.get(row[0], [row[0], row[0]])
		_text(f_bar, rr.position + Vector2(52, 27) * _s, L(lab[0], lab[1]), fs(18), C_INK)
		_rtext(f_bar_b, P(800, y + 27), str(row[1]), fs(18), C_INK)
		_rtext(f_bar, P(870, y + 27), str(row[2]), fs(16), C_INK2)
		var val := int(round(float(row[3]) * p))
		_rtext(f_bar_b, P(1030, y + 27), ("%+d" % val) if val != 0 else "0", fs(19), C_GREEN if row[3] >= 0 else C_RED)
		y += 42.0
	if rows.size() > per:
		_text(f_bar, P(424, y + 24), L("… i %d więcej", "… and %d more") % (rows.size() - per), fs(15), C_INK2)
	# osiągnięcia
	var ar := R(1090, 270, 430, 250)
	draw_rect(ar, Color(0, 0, 0, 0.25))
	draw_rect(ar, Color("6f7852"), false, maxf(1.0, _s))
	_text(f_bar_b, ar.position + Vector2(20, 34) * _s, String(game.texts.get("533", "Osiągnięcia:")).trim_suffix(":").to_upper(), fs(14), Color("e3c97e"))
	var ach := achievements()
	var show_ach := _done_counting() > 0.0
	if ach.is_empty() or not show_ach:
		_text(f_bar, ar.position + Vector2(20, 76) * _s, (L("Brak — tylko po wygranej misji.", "None — only after a won mission.") if not ok else L("Brak nowych osiągnięć.", "No new achievements.")) if show_ach else "…", fs(17), Color("d2c8a6"))
	else:
		var ay := 70.0
		for a in ach:
			_draw_icon(String(a[1]), ar.position + Vector2(36, ay) * _s, fs(30), Color("e3c97e"), false, 2.0)
			_text(f_osw, ar.position + Vector2(66, ay + 10) * _s, String(a[0]), fs(24), Color("f3e5bd"))
			ay += 52.0
	# wyniki
	var k := _done_counting()
	var cnt := 0.0
	for i in rows.size():
		cnt += float(rows[i][3]) * _row_progress(i)
	var mt := int(round(cnt)) if k < 1.0 else mission_total()
	var sr := R(1090, 540, 430, 290)
	draw_rect(sr, Color(0, 0, 0, 0.25))
	draw_rect(sr, Color("6f7852"), false, maxf(1.0, _s))
	_text(f_bar_b, sr.position + Vector2(20, 34) * _s, String(game.texts.get("532", "Wynik misji:")).trim_suffix(":").to_upper(), fs(14), Color("e3c97e"))
	_italic(f_osw_b, sr.position + Vector2(20, 110) * _s, str(mt), fs(66), Color("f3e5bd"))
	_text(f_bar_b, sr.position + Vector2(20, 170) * _s, String(game.texts.get("531", "Wynik całkowity:")).trim_suffix(":").to_upper(), fs(14), Color("e3c97e"))
	_italic(f_osw_b, sr.position + Vector2(20, 246) * _s, str(int(game.end_total_before) + mt), fs(52), Color("d2c8a6"))
	# przyciski
	_btn(R(400, 860, 540, 76), String(game.texts.get("419", "Kontynuuj kampanię")) if ok else String(game.texts.get("422", "Powtórka misji")), "c0", true, "play" if ok else "arrow")
	_btn(R(980, 860, 540, 76), String(game.texts.get("72", "Wyjście do głównego menu")), "c1", false, "exit")

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	for i in range(_zones.size() - 1, -1, -1):
		if (_zones[i][0] as Rect2).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		_hz = _zone_at(e.position)
		accept_event()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		accept_event()
		var h := _zone_at(e.position)
		if h >= 0 and game:
			game._end_choice(0 if _zones[h][1] == "c0" else 1)

func _nav(_e: InputEvent) -> void:
	pass   # klawisze: mission_game._menu_key (Enter / Esc / R)
