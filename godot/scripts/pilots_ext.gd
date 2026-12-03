# Etap 305 (E10): ekran „Piloci” OpenAirfix Rozszerzonego — logowanie, nowy pilot, karta pilota [rozszerzenie]
#
# Jeden ekran zamiast okien MmLogin / MmNewPilot / MmPilotRoster / „Skasuj pilota” / MmLoginQuit (gui_pilots.gd):
# lista pilotów (zdjęcie, stopień), karta wybranego (zdjęcie, stopień i punkty, statystyki jak w karcie oryginału,
# medale z opisem), „Zaloguj”, „Nowy pilot” (nazwa + zdjęcie), „Usuń” (z potwierdzeniem; plik przemianowany jak dotąd,
# bez utraty danych), wyjście z gry z potwierdzeniem. Dane i zapis jak okna oryginału (frontend._scan_pilots,
# _select_pilot, _create_pilot, profil Rosters/<nazwa>.roster). Zdjęcia, medale, teksty — z danych gry gracza.
extends OaMenuExt
class_name OaPilotsExt

const Roster := preload("res://scripts/roster.gd")
const PR := "Graphics/Frontend/PilotRoster/"
const ICON5 := {"back": "M15 5l-7 7 7 7", "plus": "M12 5v14M5 12h14", "trash": "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13",
	"login": "M10 4h9v16h-9M4 12h11M11 8l4 4-4 4"}

var sel := 0
var mode := "list"            # list | new
var photos: Array = []
var photo_sel := 0
var medal_sel := 0
var confirm := ""             # "" | delete | quit
var _zones: Array = []
var _hz := -1
var _R = null
var _R_name := ""
var edit: LineEdit
var _msg := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_common()
	edit = LineEdit.new()
	edit.visible = false
	edit.max_length = 15
	edit.placeholder_text = ""
	edit.text_submitted.connect(func(_t): act("enlist"))
	add_child(edit)

func _icon_path(name: String) -> String:
	return String(ICON5.get(name, ICON.get(name, "")))

func open(start_new := false) -> void:
	fe.call("_scan_pilots")
	var ps: Array = fe.get("pilots")
	sel = maxi(0, ps.find(String(fe.get("pilot"))))
	confirm = ""
	_msg = ""
	if ps.is_empty() or start_new:
		_new()
	else:
		mode = "list"
		edit.visible = false
	_load_sel()
	queue_redraw()

func _new() -> void:
	mode = "new"
	photos = []
	for f in OaHouseLevel._game_files("User\\Save\\Photos", ".tga"):
		var n := String(f).get_basename()
		if n.to_lower() != "unknown":
			photos.append(n)
	if photos.is_empty():
		for i in range(1, 13):
			photos.append("pilot%02d" % i)
	photos.sort()
	photo_sel = 0
	edit.text = ""
	edit.visible = true
	edit.grab_focus()

func _load_sel() -> void:
	var ps: Array = fe.get("pilots")
	_R = null
	_R_name = ""
	if sel >= 0 and sel < ps.size():
		var R = Roster.new()
		if R.load_file("user://Rosters/%s.roster" % ps[sel]):
			_R = R
			_R_name = String(ps[sel])
	medal_sel = maxi(0, (_R.medals() as Array).size() - 1) if _R else 0

func _T(id: int, fb: String) -> String:
	return String(fe.call("T", id, fb))

func _rank(R) -> String:
	return _T(int(fe.call("rank_text_id", R.get_int("SCOR"))), "—")

# ------------------------------------------------------------------ rysowanie

func _z(r: Rect2, a: String, arg = null) -> void:
	_zones.append([r, a, arg])

func _hot(a: String, arg = null) -> bool:
	return _hz >= 0 and _hz < _zones.size() and _zones[_hz][1] == a and _zones[_hz][2] == arg

func _btn(r: Rect2, label: String, a: String, red := false, px := 24, icon := "") -> void:
	_z(r, a)
	var hot := _hot(a)
	if red:
		_vgrad(_rect_pts(r), Color("d14334") if hot else Color("c3362a"), Color("7c160f"))
		draw_rect(r, Color("e1685b"), false, maxf(1.0, 2 * _s))
	else:
		_vgrad(_rect_pts(r), Color("6a7650") if hot else Color("56603f"), Color("363e27"))
		draw_rect(r, Color("e3c97e") if hot else Color("23281a"), false, maxf(1.0, 2 * _s))
	var f := f_osw_b if red else f_osw
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(px)).x
	var iw := (fs(px) + 10 * _s) if icon != "" else 0.0
	var x0 := r.position.x + (r.size.x - tw - iw) * 0.5
	if icon != "":
		_draw_icon(icon, Vector2(x0 + fs(px) * 0.5, r.get_center().y), fs(px), Color("fff3e0") if red else Color("ece0bb"), icon == "play", 2.2)
	_text(f, Vector2(x0 + iw, r.get_center().y + fs(px) * 0.36), label, fs(px), Color("fff3e0") if red else C_CREAM)

func _photo_rect(t: Texture2D, r: Rect2) -> void:
	draw_rect(r.grow(3 * _s), Color("f6efdc"))
	draw_rect(Rect2(r.position + Vector2(3, 5) * _s, r.size), Color(0, 0, 0, 0.35))
	if t:
		draw_texture_rect(t, r, false)
	else:
		draw_rect(r, Color("8a8066"))
		_draw_icon("pilot", r.get_center(), fs(r.size.y / _s * 0.6), Color("f1ecdc"))

func _process(_d: float) -> void:
	var par := get_parent() as Control
	if par and size != par.size:
		position = Vector2.ZERO
		size = par.size
	if visible:
		queue_redraw()
	elif edit and edit.visible:
		edit.visible = false

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.62))
	var tr := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(tr, Color("1f2416"), 0)
	draw_line(Vector2(0, tr.end.y), Vector2(size.x, tr.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var logged := String(fe.get("pilot")) != ""
	if logged:
		_btn(R(36, 26, 236, 52), L("Menu główne", "Main menu"), "back", false, 22, "back")
	_draw_icon("pilot", P(326, 52), fs(58), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(372, 66), L("Piloci", "Pilots"), fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(560, 64), L("Wybierz pilota albo zaciągnij nowego", "Pick a pilot or enlist a new one"), fs(18), Color("d2c8a6"))
	_draw_list()
	if mode == "new":
		_draw_new()
	else:
		_draw_card()
	_draw_keys5()
	if confirm != "":
		_draw_confirm()

func _draw_list() -> void:
	var pr := R(40, 136, 470, 838)
	_shadow(pr, 10)
	_metal(pr)
	_text(f_bar_b, P(62, 172), L("PILOCI", "PILOTS") + "  (%d)" % (fe.get("pilots") as Array).size(), fs(14), Color("e3c97e"))
	var ps: Array = fe.get("pilots")
	for i in mini(ps.size(), 9):
		var r := R(52, 186 + i * 76, 446, 70)
		_z(r, "pick", i)
		var on := i == sel and mode == "list"
		if on:
			draw_rect(r, Color(0.89, 0.79, 0.49, 0.25))
			draw_rect(r, Color("e3c97e"), false, maxf(1.0, 2 * _s))
		elif _hot("pick", i):
			draw_rect(r, Color(1, 1, 1, 0.08))
		var R0 = Roster.new()
		var pict := "unknown"
		var rank := ""
		if R0.load_file("user://Rosters/%s.roster" % ps[i]):
			pict = R0.get_string("PICT", "unknown")
			rank = _rank(R0)
		var t: Texture2D = fe.call("_photo", pict)
		var ph := Rect2(r.position + Vector2(8, 7) * _s, Vector2(56, 56) * _s)
		if t:
			draw_texture_rect(t, ph, false)
		else:
			draw_rect(ph, Color("8a8066"))
		draw_rect(ph, Color("f6efdc"), false, maxf(1.0, 2 * _s))
		_text(f_osw, r.position + Vector2(78, 32) * _s, _clip(f_osw, String(ps[i]), fs(22), 350 * _s), fs(22), Color("fff3d0") if on else C_CREAM)
		_text(f_bar, r.position + Vector2(78, 56) * _s, _clip(f_bar, rank, fs(15), 350 * _s), fs(15), Color("c8bf9f"))
		if String(ps[i]) == String(fe.get("pilot")):
			_draw_icon("check", r.position + Vector2(420, 35) * _s, fs(22), Color("8fc06a"), false, 3.2)
	if ps.size() > 9:
		_text(f_bar, P(62, 880), L("… i %d więcej", "… and %d more") % (ps.size() - 9), fs(14), Color("c8bf9f"))
	_btn(R(62, 896, 206, 56), L("Nowy pilot", "New pilot"), "new", false, 21, "plus")
	if mode == "list" and not ps.is_empty():
		_btn(R(282, 896, 206, 56), L("Usuń", "Delete"), "delete", false, 21, "trash")

func _draw_card() -> void:
	var pr := R(534, 136, 1346, 838)
	_shadow(pr, 12)
	_paper(pr)
	for v in [Vector2(10, 10), Vector2(1331, 10), Vector2(10, 823), Vector2(1331, 823)]:
		_rivet(P(539 + v.x, 141 + v.y))
	if _R == null:
		_text(f_bar, P(570, 200), L("Brak pilotów — zaciągnij nowego.", "No pilots — enlist a new one."), fs(20), C_INK2)
		return
	var ro = _R
	_photo_rect(fe.call("_photo", ro.get_string("PICT", "unknown")), R(570, 172, 200, 200))
	_text(f_bar_b, P(800, 196), L("KARTA PILOTA", "PILOT ROSTER"), fs(14), Color("6a6248"))
	_italic(f_osw_b, P(800, 248), _clip(f_osw_b, ro.get_string("NAME", _R_name), fs(48), 1000 * _s), fs(48), C_RED)
	var sc: int = ro.get_int("SCOR")
	_text(f_bar_b, P(800, 290), "%s  ·  %d %s" % [_rank(ro), sc, L("pkt", "pts")], fs(22), C_INK)
	var camp := "%s %d/10   ·   %s %d/10" % [L("Alianci", "Allies"), mini(ro.get_int("ALMI"), 10), L("Oś", "Axis"), mini(ro.get_int("AXMI"), 10)]
	_text(f_bar, P(800, 326), L("Kampanie: ", "Campaigns: ") + camp, fs(18), C_INK2)
	# statystyki (jak karta oryginału, teksty z pakietu języka)
	var stats := [[427, "Dogfights won", "ACKI"], [428, "Ground units destroyed", "GUKI"], [429, "Water units sunk", "WUKI"],
		[430, "Crashes", "DEAT"], [431, "Multiplayer dogfights won", "PKIL"], [432, "Multiplayer crashes", "PDEA"]]
	for i in stats.size():
		var x := 570.0 + (i % 3) * 430.0
		var y := 404.0 + int(i / 3) * 84.0
		var sr := R(x, y, 410, 72)
		draw_rect(sr, Color(0.55, 0.47, 0.3, 0.12))
		draw_rect(sr, Color("c9b98d"), false, maxf(1.0, _s))
		_text(f_osw_b, sr.position + Vector2(18, 50) * _s, str(ro.get_int(stats[i][2])), fs(34), C_RED)
		_text(f_bar_b, sr.position + Vector2(100, 44) * _s, _clip(f_bar_b, _T(stats[i][0], stats[i][1]), fs(16), 300 * _s), fs(16), C_INK)
	# medale
	var med: Array = ro.medals()
	_italic(f_osw_b, P(570, 612), L("Medale", "Medals") + "  (%d)" % med.size(), fs(28), C_RED)
	for i in mini(med.size(), 9):
		var mr := R(570 + i * 74, 630, 66, 92)
		_z(mr, "medal", i)
		var on := i == medal_sel
		draw_rect(mr, Color(0.79, 0.6, 0.18, 0.25) if on else (Color(0, 0, 0, 0.06) if _hot("medal", i) else Color(0, 0, 0, 0)))
		if on:
			draw_rect(mr, Color("c99a2e"), false, maxf(1.0, 2 * _s))
		var t := OaUi.tex(PR + String(med[i]))
		if t:
			var k := minf(mr.size.x / t.get_width(), mr.size.y / t.get_height()) * 0.9
			var sz := t.get_size() * k
			draw_texture_rect(t, Rect2(mr.get_center() - sz * 0.5, sz), false)
	if medal_sel < med.size():
		var big := OaUi.tex(PR + "large" + String(med[medal_sel]))
		var br := R(1260, 600, 140, 196)
		if big:
			var k := minf(br.size.x / big.get_width(), br.size.y / big.get_height())
			var sz := big.get_size() * k
			draw_texture_rect(big, Rect2(br.get_center() - sz * 0.5, sz), false)
		# tekst medalu w kodowaniu pakietu języka (polskie litery jak odprawy — mission_game.decode_game_text)
		var mg := load("res://scripts/mission_game.gd") as GDScript
		var txt := String(mg.decode_game_text(OaUi.read("Game/Missions/Medals/%s.txt" % med[medal_sel]), pl()))
		var lines := _wrap5(f_bar, txt.replace("\r", "").replace("\n", " "), fs(15), 420 * _s)
		for k in mini(lines.size(), 9):
			_text(f_bar, P(1420, 624 + k * 21), lines[k], fs(15), C_INK2)
	var logged := String(fe.get("pilot")) != ""
	if logged:
		_btn(R(1250, 874, 250, 76), L("Wstecz", "Back"), "back", false, 26)
	else:
		_btn(R(1250, 874, 250, 76), L("Wyjście z gry", "Quit game"), "quit", false, 22)
	_btn(R(1514, 874, 340, 76), L("Zaloguj", "Log in"), "login", true, 32, "login")

func _wrap5(f: Font, s: String, px: int, w: float) -> Array:
	var out := []
	var line := ""
	for word in s.split(" ", false):
		var t := word if line == "" else line + " " + word
		if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w and line != "":
			out.append(line)
			line = word
		else:
			line = t
	if line != "":
		out.append(line)
	return out

func _draw_new() -> void:
	var pr := R(534, 136, 1346, 838)
	_shadow(pr, 12)
	_paper(pr)
	_italic(f_osw_b, P(570, 200), L("Nowy pilot", "New pilot"), fs(44), C_RED)
	_text(f_bar_b, P(570, 250), L("Pseudonim (do 15 znaków)", "Callsign (up to 15 characters)"), fs(17), C_INK)
	var er := R(570, 264, 560, 56)
	draw_rect(er, Color("fffaf0"))
	draw_rect(er, Color("8f825f"), false, maxf(1.0, 2 * _s))
	edit.position = er.position + Vector2(8, 4) * _s
	edit.size = er.size - Vector2(16, 8) * _s
	edit.add_theme_font_override("font", f_bar_b)
	edit.add_theme_font_size_override("font_size", fs(26))
	edit.add_theme_color_override("font_color", C_INK)
	edit.add_theme_color_override("caret_color", C_RED)
	edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if _msg != "":
		_text(f_bar_b, P(1150, 300), _msg, fs(16), C_RED)
	_text(f_bar_b, P(570, 366), L("Zdjęcie", "Photo"), fs(17), C_INK)
	for i in mini(photos.size(), 24):
		var r := R(570 + (i % 8) * 156, 382 + int(i / 8) * 156, 140, 140)
		_z(r, "photo", i)
		var t: Texture2D = fe.call("_photo", photos[i])
		if t:
			draw_texture_rect(t, r, false)
		else:
			draw_rect(r, Color("8a8066"))
		var on := i == photo_sel
		draw_rect(r.grow(3 * _s), Color("c99a2e") if on else (Color("8e9478") if _hot("photo", i) else Color("d8cba5")), false, maxf(1.0, (4 if on else 2) * _s))
	_btn(R(1250, 874, 250, 76), L("Anuluj", "Cancel"), "cancel", false, 26)
	_btn(R(1514, 874, 340, 76), L("Zaciągnij", "Enlist"), "enlist", true, 32, "plus")

func _draw_keys5() -> void:
	var r := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	var ks := [["↑ ↓", L("pilot", "pilot")], ["Enter", L("zaloguj", "log in")], ["N", L("nowy pilot", "new pilot")], ["Esc", L("wstecz", "back")]]
	if mode == "new":
		ks = [["Enter", L("zaciągnij", "enlist")], ["Esc", L("anuluj", "cancel")]]
	for k in ks:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

func _draw_confirm() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var r := R(610, 400, 700, 240)
	_shadow(r, 12)
	_paper(r)
	if confirm == "delete":
		_italic(f_osw_b, r.position + Vector2(30, 60) * _s, L("Usunąć pilota?", "Delete pilot?"), fs(36), C_RED)
		_text(f_bar_b, r.position + Vector2(30, 104) * _s, _R_name, fs(22), C_INK)
		_text(f_bar, r.position + Vector2(30, 134) * _s, L("Profil zostanie odłożony (plik .roster.usuniety) — da się go przywrócić.", "The profile is set aside (.roster.usuniety file) and can be restored."), fs(15), C_INK2)
	else:
		_italic(f_osw_b, r.position + Vector2(30, 60) * _s, L("Wyjść z gry?", "Quit the game?"), fs(36), C_RED)
	_btn(Rect2(r.position + Vector2(30, 160) * _s, Vector2(300, 56) * _s), L("Nie", "No"), "no", false, 24)
	_btn(Rect2(r.position + Vector2(370, 160) * _s, Vector2(300, 56) * _s), L("Tak", "Yes"), "yes", true, 26)

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	for i in range(_zones.size() - 1, -1, -1):
		var a := String(_zones[i][1])
		if confirm != "" and not (a == "yes" or a == "no"):
			continue
		if (_zones[i][0] as Rect2).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := _zone_at(e.position)
		if h != _hz:
			_hz = h
			queue_redraw()
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		var h := _zone_at(e.position)
		if h >= 0:
			act(String(_zones[h][1]), _zones[h][2])
		queue_redraw()

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	var handled := true
	if confirm != "":
		if e.is_action_pressed("ui_cancel"):
			act("no")
		elif e.is_action_pressed("ui_accept"):
			act("yes")
		else:
			handled = false
	elif mode == "new":
		if e.is_action_pressed("ui_cancel"):
			act("cancel")
		else:
			handled = false   # Enter — LineEdit (text_submitted)
	elif e.is_action_pressed("ui_cancel"):
		act("back" if String(fe.get("pilot")) != "" else "quit")
	elif e.is_action_pressed("ui_accept"):
		act("login")
	elif e.is_action_pressed("ui_up"):
		act("pick", maxi(0, sel - 1))
	elif e.is_action_pressed("ui_down"):
		act("pick", mini((fe.get("pilots") as Array).size() - 1, sel + 1))
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_N:
		act("new")
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		queue_redraw()

func act(a: String, arg = null) -> void:
	match a:
		"back":
			edit.visible = false
			fe.set("screen", "main")
		"pick":
			if mode == "new":
				mode = "list"
				edit.visible = false
			sel = int(arg)
			_load_sel()
		"medal":
			medal_sel = int(arg)
		"new":
			_new()
		"cancel":
			mode = "list"
			edit.visible = false
			_msg = ""
			if (fe.get("pilots") as Array).is_empty():
				confirm = "quit"
		"photo":
			photo_sel = int(arg)
		"enlist":
			var name := edit.text.strip_edges()
			if name == "" or not name.is_valid_filename():
				_msg = L("Podaj poprawny pseudonim.", "Enter a valid callsign.")
			elif (fe.get("pilots") as Array).has(name):
				_msg = L("Taki pilot już jest.", "That pilot already exists.")
			elif fe.call("_create_pilot", name, String(photos[photo_sel]) if photo_sel < photos.size() else "unknown"):
				_msg = ""
				mode = "list"
				edit.visible = false
				sel = maxi(0, (fe.get("pilots") as Array).find(name))
				_load_sel()
		"login":
			if _R_name != "":
				fe.call("_select_pilot", _R_name)
				fe.call("_save_cfg")
				edit.visible = false
				fe.set("screen", "main")
		"delete":
			if _R_name != "":
				confirm = "delete"
		"quit":
			confirm = "quit"
		"no":
			confirm = ""
		"yes":
			if confirm == "quit":
				OaDisplay.quit(get_tree())
				return
			if confirm == "delete":
				var d := DirAccess.open("user://Rosters")
				if d:
					d.rename(_R_name + ".roster", _R_name + ".roster.usuniety")
				if String(fe.get("pilot")) == _R_name:
					fe.set("pilot", "")
					fe.call("_save_cfg")
				confirm = ""
				fe.call("_scan_pilots")
				sel = 0
				_load_sel()
				if (fe.get("pilots") as Array).is_empty():
					_new()
	queue_redraw()
