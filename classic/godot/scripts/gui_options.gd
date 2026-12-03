# Okno opcji MmOptions (Etap 85, audyt R3) — Dogfighter.exe 0x40cec0 (okno 460×360, GadFolderGroup), zakładki
# „Sterowanie” (0x40dac0) i „Opcje gry” (0x40e9f0); położenie gadżetów z Game\Layout\MmOptions.txt (plik układu
# nadpisuje współrzędne z konstruktorów, gadżety w kolejności odwrotnej do tworzenia) [kod + dane]:
# - Opcje gry: okno stylu 2 (10,20) 430×270, w nim pola wyboru (245, 10/30/50/130) i suwaki szer. 100
#   (245, 70/90/110) z opisami w (10, y+3): 519 Lightmaps → option_lightmaps, 520 Dynamic shadows →
#   option_actorshadows, 521 Player vapour trails → option_vaportrail, 522 Detail effects → detail_effects
#   (suwak (v − 1)·0.0101), 523 View distance → view_distance (v·0.004), 524 Gamma correction → screen_gamma
#   (v·0.01), 525 Wait for vertical blank → screen_sync; nagłówek 518 w (15,10);
# - Sterowanie: nagłówek 490 (15,10), okno (10,20) 430×150 z zakładkami Aircraft 509 / Weapons 496 / Misc 491
#   (GadFolderButton 16/103/175), w każdej lista 405×120 w (10,10) z wierszami „nazwa — klawisze” (0x40da60,
#   klawisze z tablicy wiązań NfMain+0x154, 106 pozycji, i przycisków joysticka +0x578, 32 — 0x40e7b0);
#   „Default key configuration” 418 (0,180) szer. 330; nagłówek 516 (15,220); okno (10,230) 430×60: suwak
#   mouse_sensitivity (245,5) ((v − 20)·0.00333), opis 517 (10,8), pole option_joystick (245,20), „Joystick” (10,23);
# - przyciski obu zakładek: Apply 26 (0,300), Ok 13 (149,300), Cancel 14 (298,300), szer. 165.
# Wiersz listy (Etap 223, R65) [kod]: GadListboxEntry 405 × 10 (0x40d240, vtable 0x43923c) — nazwa „¤5%s” (żółta),
#   pierwszy klawisz w x = 160, drugi w x = 300, między nimi „¤5&” w x = 280 (0x40d750); najwyżej dwa klawisze —
#   nowy idzie na pierwsze miejsce, dawny pierwszy na drugie, dawny drugi wypada; przed przypisaniem klawisz znika
#   z wszystkich wierszy (0x40e990 → 0x40d5b0). Wypełnienie (0x40e7b0): klawisze w kolejności tabeli 0x442e90,
#   potem przyciski joysticka 0…31 („Joystick%d”, tekst 599).
# Zmiana (Input 0x40d480): klik albo Enter w JUŻ zaznaczony wiersz → czekanie (wiersz zakryty 0x7f0000ff); klawisz
#   z tabeli albo przycisk joysticka przypisuje (także Esc — jest w tabeli), klik kończy czekanie bez zmiany;
#   zaznaczenie innego wiersza też (Select / Deselect 0x40d3c0 / 0x40d3e0).
# Apply (0x40e6b0): „controls_reset” (wszystkie wiązania usunięte), potem klawisze z wierszy listy (0x40e870) —
#   polecenia spoza listy (np. screenshot) po Zastosuj nie mają klawisza, jak w grze [kod].
# Anuluj po Zastosuj: zastosowane zmiany zostają (Apply od razu wykonuje polecenia) [kod]; zapis do user://user.ini.
# Projekt własny: trzecia zakładka „OpenAirfix” otwiera ustawienia portu (katalog gry, język, obraz, głośność).
extends RefCounted

const POS := Vector2(78, 36)   # = środek ekranu dla 460×360 (ForceActiveWindow, Etap 87)
var slider_focus := ""          # suwak — aktywny gadżet po kliknięciu (klawisze strzałek, Etap 236)
var focus := ""                 # przycisk z fokusem (kliknięty) — bez fokusu przyciski przyciemnione (IsActive) [kod]

# x pól wyboru i suwaków z pliku układu: Resource 245, pakiet Polski 255 (Etap 87) [pomiar: pliki układu]
var _ox := -1
func ox() -> int:
	if _ox < 0:
		_ox = 245
		var L := OaUi.layout("MmOptions")
		var stack := [L]
		while not stack.is_empty():
			var n: Dictionary = stack.pop_back()
			if n.is_empty():
				continue
			if n["cls"] == "GadButton" and n["xywh"][2] == 16:
				_ox = n["xywh"][0]
				break
			stack.append_array(n["kids"])
	return _ox
var host: Control
var tab := 0                  # 0 sterowanie, 1 opcje gry, 2 OpenAirfix (indeks w kolejności rysowania)
var ktab := 0                 # 0 Aircraft, 1 Weapons, 2 Misc
var sel := -1
var first := 0
var wait_key := false
var vals := {}
var binds := {}
var slots := {}               # polecenie → [klawisz1, klawisz2] wierszy listy (nazwy jak w user.ini, małe litery)
var hit := {}
var pressed := ""
var dragging := ""            # suwak przeciągany (GadHorizDragbar +0x84)

const AIRCRAFT := [["+pitchup", 510, "Pitch up"], ["+pitchdown", 511, "Pitch down"], ["+bankleft", 512, "Bank left"],
	["+bankright", 513, "Bank right"], ["+thrustdec", 514, "Decrease thrust"], ["+thrustinc", 515, "Increase thrust"]]
const WEAPONS := [["use abomb", 497, "A-Bomb"], ["use paramine", 498, "Paramine"], ["use missile", 499, "Homing missile"],
	["use particlebeam", 501, "Particlebeam"], ["use teslacoil", 502, "Teslacoil"], ["use bomb", 503, "Bomb"],
	["use rocket", 504, "Rocket"], ["use cannon", 505, "Cannon"], ["use next", 506, "Next weapon"],
	["+secattack", 507, "Secondary weapon"], ["+primattack", 508, "Primary weapon"]]
const MISC := [["togglecamera", 492, "Toggle view"], ["+camera_rear", 493, "Look rear"], ["status", 494, "Mission info"],
	["pause_toggle", 495, "Toggle pause"], ["msgwin", 543, "Multiplayer message"]]

func _init(h: Control) -> void:
	host = h
	reset()

func T(id: int, fb: String) -> String:
	return host.T(id, fb)

func reset() -> void:
	if not Controls._loaded:
		Controls.load_all(OaUi.game_dir)
	vals = {
		"option_lightmaps": _b("option_lightmaps", true), "option_actorshadows": _b("option_actorshadows", true),
		"option_vaportrail": _b("option_vaportrail", true), "screen_sync": _b("screen_sync", true),
		"detail_effects": int(Controls.get_var("detail_effects", "100")), "view_distance": int(Controls.get_var("view_distance", "250")),
		"screen_gamma": int(Controls.get_var("screen_gamma", "50")), "mouse_sensitivity": int(Controls.get_var("mouse_sensitivity", "100")),  # „set mouse_sensitivity 100” (AfEngine 0x10044653) [kod]
		"option_joystick": Controls.joystick,
	}
	binds = Controls.binds.duplicate()
	_build_slots()
	sel = -1
	wait_key = false
	focus = ""

func _b(n: String, def: bool) -> bool:
	return Controls.get_var(n, "true" if def else "false").to_lower() == "true"

func apply() -> void:
	for k in ["option_lightmaps", "option_actorshadows", "option_vaportrail", "screen_sync"]:
		Controls.vars[k] = "true" if vals[k] else "false"
	for k in ["detail_effects", "view_distance", "screen_gamma", "mouse_sensitivity"]:
		Controls.vars[k] = str(int(vals[k]))
	Controls.joystick = bool(vals["option_joystick"])
	Controls.vars["option_joystick"] = "true" if vals["option_joystick"] else "false"
	binds = {}   # „controls_reset”
	for cmd in slots:
		for k in slots[cmd]:
			binds[k] = cmd
	Controls.binds = binds.duplicate()
	Controls.set_bind("", "")
	OaDisplay.apply_gamma(Engine.get_main_loop() as SceneTree)   # Etap 139: rampa gamma jak SetGammaRamp gtDirect3D

func _rows() -> Array:
	return [AIRCRAFT, WEAPONS, MISC][ktab]

func _keys(cmd: String) -> String:   # (test) nazwy klawiszy wiersza, jak na ekranie
	return " & ".join(slots.get(cmd, []).map(func(k): return _key_label(k)))

func _all_cmds() -> Array:
	var out := []
	for l in [AIRCRAFT, WEAPONS, MISC]:
		for r in l:
			out.append(r[0])
	return out

# 0x40e7b0: wiersze od nowa z tabeli wiązań — klawisze w kolejności tabeli, potem przyciski joysticka
func _build_slots() -> void:
	slots = {}
	for c in _all_cmds():
		slots[c] = []
	for c in _all_cmds():
		for e in Controls.KEY_TABLE:
			if binds.get(String(e[0]).to_lower(), "") == c:
				_assign(c, String(e[0]).to_lower())
		for b in 32:
			if binds.get("jbutton%d" % (b + 1), "") == c:
				_assign(c, "jbutton%d" % (b + 1))

# 0x40d750 z 0x40e990 / 0x40d5b0
func _assign(cmd: String, k: String) -> void:
	for c in slots:
		var s2: Array = slots[c]
		if s2.size() > 0 and s2[0] == k:
			s2.remove_at(0)
		elif s2.size() > 1 and s2[1] == k:
			s2.remove_at(1)
	var s: Array = slots[cmd]
	slots[cmd] = [k] + ([s[0]] if s.size() > 0 else [])

func _key_label(k: String) -> String:
	if k.begins_with("jbutton"):   # „%s%d” z tekstem 599 i numerem przycisku 0…31 (0x40d8ae…) [kod]
		return T(599, "Joystick") + str(int(k.substr(7)) - 1)
	for e in Controls.KEY_TABLE:
		if String(e[0]).to_lower() == k:
			return T(int(e[1]), String(e[0])) if int(e[1]) > 0 else String(e[0])
	return k

func _table_key(e: InputEventKey) -> String:
	for t in Controls.KEY_TABLE:
		if Controls.keycode(String(t[0])) == e.keycode:
			return String(t[0]).to_lower()
	return ""

func _slider(key: String, pos: Vector2, v: float) -> void:
	var Wd := "Graphics/Frontend/Window/"
	var l := OaUi.tex(Wd + "scroll_left")
	var r := OaUi.tex(Wd + "scroll_right")
	var tr := OaUi.tex(Wd + "scrollbar_horiz")
	var mk := OaUi.tex(Wd + "scrollbarmarker")
	var sw := float(l.get_width()) if l else 16.0
	var w := 100.0
	if tr: host.draw_texture_rect(tr, Rect2(pos + Vector2(sw, 0), Vector2(w - 2 * sw, sw)), true)
	if l: host.draw_texture(l, pos)
	if r: host.draw_texture(r, pos + Vector2(w - sw, 0))
	if mk: host.draw_texture(mk, pos + Vector2(sw + floorf((w - 3 * sw) * clampf(v, 0, 1)), 0))
	hit[key] = Rect2(pos, Vector2(w, sw))

func _check(key: String, pos: Vector2, on: bool) -> void:
	var t := OaUi.tex("Graphics/Frontend/Window/" + ("checkbox_check" if on else "checkbox_uncheck"))
	if t:
		host.draw_texture(t, pos)
	hit[key] = Rect2(pos, Vector2(16, 16))

func _text(pos: Vector2, s: String) -> void:
	OaUi.font("typewriter").draw_line(host, pos, s, Vector2(1, 0), Color.WHITE)

func _btn(key: String, pos: Vector2, w: float, label: String) -> void:
	hit[key] = OaUi.af_button(host, pos, w, label, pressed == key and Rect2(pos, Vector2(w, 32)).has_point(host.mouse),
		focus == key)

func draw() -> void:
	if dragging != "":
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and "mouse" in host:
			_slider_drag(host.get("mouse"))
		else:
			dragging = ""
	hit.clear()
	var C := OaUi.af_window(host, POS, 460, 360, 1, T(487, "Options"))
	# zakładki: kolejność odwrotna do tworzenia — „Sterowanie” (utworzona druga) z lewej [kod: GadFolderGroup]
	var tabs := OaUi.af_tabs(host, C, [T(601, "Controls"), T(518, "Game options"), "OpenAirfix"], tab)
	for i in tabs.size():
		hit["tab%d" % i] = tabs[i]
	var F := C + Vector2(0, 16)
	match tab:
		0:
			_text(F + Vector2(15, 10), T(490, "Key configuration"))
			var W := OaUi.af_window(host, F + Vector2(10, 20), 430, 150, 2)
			var kt := OaUi.af_tabs(host, W, [T(509, "Aircraft"), T(496, "Weapons"), T(491, "Misc.")], ktab)
			for i in kt.size():
				hit["ktab%d" % i] = kt[i]
			var items := []
			for r in _rows():
				items.append("")
			# wpisy 10 px (+0x64 = 10, 0x40d2a9) [kod]
			hit["list"] = OaUi.af_listbox(host, W + Vector2(10, 26), 387, 108, items, sel, first, true, 10.0)
			var f := OaUi.font("typewriter")
			var yel := OaUi.cc_text_color("5")
			for row in hit["list"]["rows"]:
				var rr: Rect2 = row[1]
				var r: Array = _rows()[row[0]]
				f.draw_line(host, rr.position, T(int(r[1]), String(r[2])), Vector2(1, 0), yel)
				var ks: Array = slots.get(r[0], [])
				if ks.size() > 0:
					f.draw_line(host, rr.position + Vector2(160, 0), _key_label(ks[0]), Vector2(1, 0), Color.WHITE)
				if ks.size() > 1:
					f.draw_line(host, rr.position + Vector2(280, 0), "&", Vector2(1, 0), yel)
					f.draw_line(host, rr.position + Vector2(300, 0), _key_label(ks[1]), Vector2(1, 0), Color.WHITE)
				if wait_key and row[0] == sel:   # 0x40d40c…0x40d466: prostokąt 0x7f0000ff na szerokość wpisu
					host.draw_rect(Rect2(rr.position, Vector2(minf(405.0, rr.size.x), 10.0)), OaUi.cc_color(0x7f0000ff))
			_btn("default", F + Vector2(0, 180), 330, T(418, "Default key configuration"))
			_text(F + Vector2(15, 220), T(516, "Input configuration"))
			var I := OaUi.af_window(host, F + Vector2(10, 230), 430, 60, 2)
			_slider("s_mouse_sensitivity", I + Vector2(ox(), 5), (float(vals["mouse_sensitivity"]) - 20.0) * 0.0033333334)
			_text(I + Vector2(10, 8), T(517, "Menu mouse sensitivity"))
			_check("c_option_joystick", I + Vector2(ox(), 20), bool(vals["option_joystick"]))
			_text(I + Vector2(10, 23), "Joystick")
		1:
			_text(F + Vector2(15, 10), T(518, "Game options"))
			var G := OaUi.af_window(host, F + Vector2(10, 20), 430, 270, 2)
			var rows := [["c", "option_lightmaps", 519, "Lightmaps", 10], ["c", "option_actorshadows", 520, "Dynamic shadows", 30],
				["c", "option_vaportrail", 521, "Player vapour trails", 50], ["s", "detail_effects", 522, "Detail effects", 70],
				["s", "view_distance", 523, "View distance", 90], ["s", "screen_gamma", 524, "Gamma correction", 110],
				["c", "screen_sync", 525, "Wait for vertical blank", 130]]
			for r in rows:
				_text(G + Vector2(10, int(r[4]) + 3), T(int(r[2]), String(r[3])))
				if r[0] == "c":
					_check("c_" + r[1], G + Vector2(ox(), int(r[4])), bool(vals[r[1]]))
				else:
					_slider("s_" + r[1], G + Vector2(ox(), int(r[4])), _to_slider(r[1], int(vals[r[1]])))
		2:
			_text(F + Vector2(15, 10), "Ustawienia portu (projekt własny)")
			_btn("port", F + Vector2(10, 40), 300, "Katalog gry, język, obraz, dźwięk…")
	if tab != 2:
		_btn("apply", F + Vector2(0, 300), 165, T(26, "Apply"))
		_btn("ok", F + Vector2(149, 300), 165, T(13, "Ok"))
		_btn("cancel", F + Vector2(298, 300), 165, T(14, "Cancel"))
	else:
		_btn("cancel", F + Vector2(298, 300), 165, T(13, "Ok"))

func _to_slider(k: String, v: int) -> float:
	match k:
		"detail_effects": return float(v - 1) * 0.01010101
		"view_distance": return float(v) * 0.004
		"screen_gamma": return float(v) * 0.01
		"mouse_sensitivity": return (float(v) - 20.0) * 0.0033333334
	return 0.0

# GadHorizDragbar::Input (AfEngine 0x1006dbc0) [kod, Etap 223, R64]: wciśnięcie lewym w gadżecie — strzałka prawa
# (IsInsideInc 0x1006d7b0) wartość + krok, lewa (IsInsideDec 0x1006d720) − krok, tor (IsInsideRail 0x1006d850) —
# przeciąganie (+0x84 = 1) do puszczenia przycisku; krok +0x80 = 0.05 (konstruktor 0x1006d600; MmOptions nie woła
# SetSteps); SetValue (0x1006d650) przycina do 0…1. Kółko (zdarzenie 9): wartość > 0 → − krok, < 0 → + krok;
# DIK_LEFT / DIK_RIGHT (0xcb / 0xcd) — ∓ krok przy fokusie [port: bez fokusu suwaka — uproszczenie].
# Przeciąganie w Render (0x1006dadd…0x1006db56): wartość = (kursor.x − x − szer. lewej strzałki) / (tor − szer.
# znacznika), tor = w − obie strzałki — lewa krawędź znacznika idzie za kursorem [kod; odczyt stosu].
const SLIDER_STEP := 0.05

func _slider_value(k: String) -> float:
	match k:
		"detail_effects": return (float(vals[k]) - 1.0) * 0.0101
		"view_distance": return float(vals[k]) * 0.004
		"screen_gamma": return float(vals[k]) * 0.01
		"mouse_sensitivity": return (float(vals[k]) - 20.0) * 0.0033333334
	return 0.0

func _slider_press(k: String, p: Vector2) -> void:
	# Etap 236 (R64): klik czyni suwak aktywnym gadżetem okna [kod: AfWindow::PreprocessInput 0x10074bb1…0x10074c75 — wciśnięcie myszy nad widocznym dzieckiem: ReqDeactivate bieżącego, ReqActivate dziecka (domyślnie 1, 0x10028f00) → +0x24 = dziecko]
	slider_focus = k
	var r: Rect2 = hit["s_" + k]
	var v := _slider_value(k)
	if p.x >= r.end.x - 16.0:
		vals[k] = _from_slider(k, v + SLIDER_STEP)
	elif p.x < r.position.x + 16.0:
		vals[k] = _from_slider(k, v - SLIDER_STEP)
	else:
		dragging = k
		_slider_drag(p)

func _slider_drag(p: Vector2) -> void:
	if dragging == "" or not hit.has("s_" + dragging):
		return
	var r: Rect2 = hit["s_" + dragging]
	vals[dragging] = _from_slider(dragging, (p.x - r.position.x - 16.0) / (r.size.x - 48.0))

func wheel(p: Vector2, up: bool) -> void:
	for k in vals:
		if hit.has("s_" + k) and Rect2(hit["s_" + k]).has_point(p):
			vals[k] = _from_slider(k, _slider_value(k) + (-SLIDER_STEP if up else SLIDER_STEP))

func _from_slider(k: String, s: float) -> int:
	s = clampf(s, 0.0, 1.0)
	match k:
		"detail_effects": return 1 + int(s * 99.0)
		"view_distance": return int(s * 250.0)
		"screen_gamma": return int(s * 100.0)
		"mouse_sensitivity": return 20 + int(s * 300.0)
	return 0

# zwraca: "" (zostań), "close", "port"
func click(p: Vector2, down: bool) -> String:
	if not down:
		dragging = ""   # zdarzenie 6, lewy przycisk (0x1006dd51) [kod]
		var k := pressed
		pressed = ""
		# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
		# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
		if k != "" and hit.has(k):
			match k:
				"apply": apply()
				"ok":
					apply()
					return "close"
				"cancel":
					reset()
					return "close"
				"default":
					# „controls_reset” + „controls_default” (0x40e760…0x40e79c) — tabela z kodu (0x4125d0), potem
					# wiersze od nowa (0x40e7b0) [kod]
					binds = Controls.default_binds()
					_build_slots()
				"port": return "port"
		return ""
	for k in ["apply", "ok", "cancel", "default", "port"]:
		if hit.has(k) and Rect2(hit[k]).has_point(p):
			pressed = k
			focus = k
			slider_focus = ""
			return ""
	for i in 3:
		if hit.has("tab%d" % i) and Rect2(hit["tab%d" % i]).has_point(p):
			tab = i
			return ""
		if hit.has("ktab%d" % i) and Rect2(hit["ktab%d" % i]).has_point(p):
			ktab = i
			sel = -1
			first = 0
			wait_key = false
			return ""
	for k in vals:
		if hit.has("c_" + k) and Rect2(hit["c_" + k]).has_point(p):
			vals[k] = not bool(vals[k])
			return ""
		if hit.has("s_" + k) and Rect2(hit["s_" + k]).has_point(p):
			_slider_press(k, p)
			return ""
	if hit.has("list"):
		for row in hit["list"]["rows"]:
			if Rect2(row[1]).has_point(p):
				if wait_key:
					wait_key = false            # klik w czekającym wierszu (0x40d4c9) albo Select innego
				elif sel == row[0]:
					wait_key = true             # klik w zaznaczony wiersz (0x40d521…0x40d530)
				sel = row[0]
				return ""
	return ""

# klawisz (Input 0x40d480): bez czekania Enter w zaznaczonym wierszu zaczyna czekanie; w czekaniu klawisz z tabeli
# 0x442e90 przypisuje (0x40d4d6…), inny jest pomijany [kod]
func key(e: InputEventKey) -> bool:
	# Etap 236 (R64): GadHorizDragbar::Input (0x1006dbc0): DIK_LEFT / DIK_RIGHT ∓ krok 0.05 dla aktywnego suwaka [kod]
	if slider_focus != "" and hit.has("s_" + slider_focus) and e.keycode in [KEY_LEFT, KEY_RIGHT]:
		vals[slider_focus] = _from_slider(slider_focus, _slider_value(slider_focus) + (-SLIDER_STEP if e.keycode == KEY_LEFT else SLIDER_STEP))
		return true
	if sel < 0 or tab != 0:
		return false
	if not wait_key:
		if e.keycode in [KEY_ENTER, KEY_KP_ENTER]:
			wait_key = true
			return true
		return false
	var k := _table_key(e)
	if k != "":
		_assign(_rows()[sel][0], k)
		wait_key = false
	return true

# przycisk joysticka w czekaniu (zdarzenie 10, numer < 32 — 0x40d4a7…) [kod]
func joy(button: int) -> bool:
	if not wait_key or sel < 0 or button < 0 or button >= 32:
		return false
	_assign(_rows()[sel][0], "jbutton%d" % (button + 1))
	wait_key = false
	return true


# --- test samodzielny (OA_OPT_TEST=quit): klik w zakładki, przebindowanie, Apply/Cancel ---
func _hit_click(k: String) -> String:
	if not hit.has(k):
		return "?brak " + k
	var c: Vector2 = Rect2(hit[k]).get_center()
	click(c, true)
	return click(c, false)

func self_test() -> Array:
	var res := []
	var ok := func(name: String, cond: bool) -> void: res.append(("OK   " if cond else "FAIL ") + name)
	ok.call("wiersze klawiszy niepuste", _keys("+pitchup") != "")
	_hit_click("ktab1"); ok.call("podzakładka Uzbrojenie", ktab == 1)
	_hit_click("ktab0")
	# przebindowanie +pitchup na K
	var row0: Rect2 = hit["list"]["rows"][0][1]
	click(row0.get_center(), true); click(row0.get_center(), false)
	ok.call("pierwszy klik zaznacza bez czekania", sel == 0 and not wait_key)
	click(row0.get_center(), true); click(row0.get_center(), false)
	ok.call("drugi klik — czeka na klawisz", sel == 0 and wait_key)
	var old1: String = slots["+pitchup"][0] if slots["+pitchup"].size() > 0 else ""
	var e := InputEventKey.new(); e.keycode = KEY_K; e.pressed = true
	key(e)
	ok.call("K -> +pitchup na pierwszym miejscu, dawny na drugim", slots["+pitchup"] == ["k", old1] or (old1 == "" and slots["+pitchup"] == ["k"]))
	ok.call("K tylko w jednym wierszu", slots.values().filter(func(v): return "k" in v).size() == 1)
	ok.call("Controls niezmienione przed Apply", Controls.binds.get("k", "") != "+pitchup")
	_hit_click("tab1"); ok.call("zakładka Opcje gry", tab == 1)
	host.queue_redraw()
	await host.get_tree().process_frame
	await host.get_tree().process_frame   # pola zakładki istnieją dopiero po narysowaniu
	var lm: bool = vals["option_lightmaps"]
	_hit_click("c_option_lightmaps"); ok.call("checkbox lightmaps przełączony", vals["option_lightmaps"] != lm)
	ok.call("Zastosuj nie zamyka", _hit_click("apply") == "")
	ok.call("Apply zapisał wiązanie", Controls.binds.get("k", "") == "+pitchup")
	ok.call("Apply zapisał zmienną", Controls.vars.get("option_lightmaps", "") == ("true" if not lm else "false"))
	_hit_click("c_option_lightmaps")
	# suwak (GadHorizDragbar::Input, Etap 223): strzałka prawa + 0.05, tor — przeciąganie od lewej krawędzi znacznika
	var sr: Rect2 = hit["s_view_distance"]
	vals["view_distance"] = 100
	click(Vector2(sr.end.x - 4, sr.get_center().y), true); click(Vector2(sr.end.x - 4, sr.get_center().y), false)
	ok.call("strzałka prawa suwaka: +0.05", int(vals["view_distance"]) == 112)
	click(Vector2(sr.position.x + 16 + (sr.size.x - 48) * 0.5, sr.get_center().y), true)
	ok.call("tor suwaka: przeciąganie, wartość 0.5", dragging == "view_distance" and int(vals["view_distance"]) == 125)
	click(Vector2(0, 0), false)
	ok.call("puszczenie kończy przeciąganie", dragging == "")
	reset()
	ok.call("Anuluj zamyka", _hit_click("cancel") == "close")
	ok.call("Anuluj cofa niezastosowane", vals["option_lightmaps"] != lm)
	# Etap 236 (R64): klik w suwak, potem strzałki ∓ 0.05 (GadHorizDragbar::Input 0x1006dbc0) [kod]
	tab = 1
	host.queue_redraw()
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	var sk := ""
	for k in vals:
		if hit.has("s_" + k):
			sk = k
			break
	if sk != "":
		var r: Rect2 = hit["s_" + sk]
		click(r.get_center(), true)
		click(r.get_center(), false)
		dragging = ""
		var v0 := _slider_value(sk)
		var ev := InputEventKey.new(); ev.keycode = KEY_RIGHT; ev.pressed = true
		var used := key(ev)
		ok.call("suwak %s: strzałka w prawo + krok (R64)" % sk, used and _slider_value(sk) > v0 + 0.001)
	else:
		ok.call("suwak w zakładce Opcje gry (R64)", false)
	return res
