# Okno ImInfo „Mission info” (Etap 255, audyt R100) — Dogfighter.exe [kod + pomiar Wine]:
# - polecenie „status” (7, obsługa 0x4131e7): w misji najpierw „keyboard_reset”; w grze sieciowej okno statusu
#   trybu (NfMissionInfo::ShowInfo), w kampanii nowe ImInfo (0x406e20) i ForceActiveWindow(okno, 1);
# - konstruktor 0x406e20: AfWindow styl 1, obszar 330 × 330, podpis 537; GadFolderGroup w (0, 0); zakładki tworzone
#   w kolejności Mapy (538, panel 0x4076c0), Historia (51, 0x407910), Cele (540, 0x407290) — na ekranie od lewej
#   Cele, Historia, Mapy (lista z dopisywaniem na początek); aktywna Cele; „pause”, ShowMouseCursor;
# - Cele (0x407290): GadTextbox (10, 10) 303 × 256 bez paska; bez zmiennej „briefing” — SetText("\nTop secret\n");
#   inaczej z pliku odprawy AppendText kolejno: SCND (znaczniki <…> usunięte), „%s:\n” z tekstem 541, „\n”, PRIM,
#   „%s:\n” z 542, „\n”, NAME (znacznik zamieniony na spację). AppendText dopisuje wiersze na początek listy (wpis
#   GadText → Attach bez flag), więc na ekranie: NAME, 2 puste, „Cel główny:”, pusty, PRIM, 2 puste,
#   „Cel drugorzędny:”, pusty, SCND (zrzut z Wine, AlliedMission1) [pomiar];
# - Historia (0x407910): GadTextbox (10, 10) 286 × 256 z GadVertiDragbar; „- %.1000s” dla każdego komunikatu misji
#   (NfMission+0x458 → lista +0x28, następny +0xc) — na ekranie od najnowszego; zaznaczony pierwszy wiersz [pomiar];
# - Mapy (0x4076c0): GadImageListbox (10, 10) 286 × 256 z flagą sorted (+0x90), ListImages("Graphics\Ingame\Maps",
#   "*.gti"), Select(brak) — bez zaznaczenia; GadVertiDragbar; obraz w lewym górnym rogu wpisu. GadImage nie ma
#   klucza sortowania (vtable+0x34 = GadListboxEntry::GetSortString 0x10029270 → NULL), więc Attach przy pustym
#   kluczu wstawia na początek (0x100713b7 → 0x1007135c): odwrócona kolejność wyliczania — w Wine pierwsza mapa
#   allies1_6 („Strych”) [kod + pomiar];
# - w każdej zakładce GadTextButton „Close” (10) w (268, 280) zakładki;
# - Input (0x407150), klawisz wciśnięty: Esc albo Enter — Destroy, „unpause”, HideMouseCursor (0x40721a); Tab —
#   następna zakładka Cele → Historia → Mapy → Cele (0x40717f…0x407211); Close (zdarzenie 2, 0x407660) — jak Esc.
# Port: okno nad zatrzymaną grą (get_tree().paused), „keyboard_reset” przed otwarciem — Controls.keyboard_reset
# (Etap 273, R117) [kod].
class_name OaInfoWindow
extends Control

var game
var tab := 0                 # 0 Cele, 1 Historia, 2 Mapy
var mouse := Vector2(-1, -1)
var down := ""
var drag := ""
var obj_lines: Array = []
var hist_lines: Array = []
var hist_sel := 0
var hist_first := 0
var maps: Array = []         # [nazwa, tekstura]
var map_sel := -1
var map_first := 0
var hit := {}

func T(id: int, fb: String) -> String:
	return String(game.texts.get(str(id), fb)) if game else fb

func _xf() -> Transform2D:
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	return OaDisplay.fit_xform(size)

func open() -> void:
	tab = 0
	down = ""
	drag = ""
	obj_lines = OaUi.wrap_words(_objectives(), 303)
	hist_lines = []
	var msgs: Array = game.messages if game else []
	for i in range(msgs.size() - 1, -1, -1):
		hist_lines.append_array(OaUi.wrap_words("- " + String(msgs[i]["text"]).left(1000), 286))
	hist_sel = 0
	hist_first = 0
	maps = []
	var names: Array = OaHouseLevel._game_files("Graphics\\Ingame\\Maps", ".gti")
	names.reverse()
	for n in names:
		var t := OaUi.tex("Graphics/Ingame/Maps/" + String(n).get_basename())
		if t:
			maps.append([String(n).get_basename(), t])
	map_sel = -1
	map_first = 0
	visible = true
	queue_redraw()

func close() -> void:
	visible = false
	if game:
		game._info_closed()

func _strip(s: String, space: bool) -> String:
	var out := ""
	var tag := false
	for ch in s:
		if tag:
			if ch == ">":
				tag = false
				if space:
					out += " "
		elif ch == "<":
			tag = true
		else:
			out += ch
	return out

func _objectives() -> String:
	var b: Dictionary = game.briefing_chunks() if game else {}
	if b.is_empty():
		return "\nTop secret\n"
	# kolejność wywołań AppendText odwrócona na ekranie (wpisy na początek listy) — tu od góry ekranu
	var parts := [_strip(String(b.get("NAME", "")), true), "\n"]
	if b.has("PRIM"):
		parts += ["%s:\n" % T(542, "Primary objective"), _strip(String(b["PRIM"]), false), "\n"]
	if b.has("SCND"):
		parts += ["%s:\n" % T(541, "Secondary objective"), _strip(String(b["SCND"]), false)]
	return _join(parts)

# Każde wywołanie AppendText daje własne wiersze (podział po „\n” z pustymi częściami) — łączone jako lista.
func _join(parts: Array) -> String:
	var s := ""
	for i in parts.size():
		s += String(parts[i]) if i == 0 else "\n" + String(parts[i])
	return s

func _C() -> Vector2:
	return OaUi.af_content(1, OaUi.af_centered(1, 330, 330))

func _folder() -> Vector2:
	return _C() + Vector2(0, 16)

func _close_rect() -> Rect2:
	var lbl := T(10, "Close")
	return Rect2(_folder() + Vector2(268, 280), Vector2(OaUi.af_button_width(lbl), 32))

func key(e: InputEventKey) -> void:
	if game and OS.has_environment("OA_INFO_LOG"):
		game._log("okno ImInfo: klawisz %s %s" % [OS.get_keycode_string(e.keycode), e.pressed])
	if not e.pressed or e.echo:
		return
	match e.keycode:
		KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER:
			close()
		KEY_TAB:
			tab = (tab + 1) % 3
			if game and OS.has_environment("OA_INFO_LOG"):
				game._log("okno ImInfo: zakładka %d" % tab)
		KEY_UP, KEY_DOWN:
			_step(-1 if e.keycode == KEY_UP else 1)
	queue_redraw()

func _step(d: int) -> void:
	if tab == 1 and not hist_lines.is_empty():
		hist_sel = clampi(hist_sel + d, 0, hist_lines.size() - 1)
	elif tab == 2 and not maps.is_empty():
		map_sel = clampi(map_sel + d if map_sel >= 0 else 0, 0, maps.size() - 1)

func _gui_input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventMouse:
		mouse = _xf().affine_inverse() * e.position
		if drag != "" and e is InputEventMouseMotion:
			_drag_to(mouse)
		queue_redraw()
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and e.pressed:
			_step(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif e.button_index == MOUSE_BUTTON_LEFT:
			_click(e.pressed)
		accept_event()
		queue_redraw()

func _click(pressed: bool) -> void:
	if not pressed:
		drag = ""
		# GadButton: puszczenie po wciśnięciu na przycisku wykonuje go także poza nim (Etap 236) [kod + pomiar]
		if down == "close":
			down = ""
			close()
		down = ""
		return
	for i in hit.get("tabs", []).size():
		if Rect2(hit["tabs"][i]).has_point(mouse):
			tab = [0, 1, 2][i]
			return
	if _close_rect().has_point(mouse):
		down = "close"
		return
	var lb: Dictionary = hit.get("list", {})
	if lb.is_empty():
		return
	if Rect2(lb.get("up", Rect2())).has_point(mouse):
		_step(-1)
	elif Rect2(lb.get("down", Rect2())).has_point(mouse):
		_step(1)
	elif Rect2(lb.get("track", Rect2())).has_point(mouse):
		drag = "list"
		_drag_to(mouse)
	else:
		for row in lb.get("rows", []):
			if Rect2(row[1]).has_point(mouse):
				if tab == 1:
					hist_sel = row[0]
				elif tab == 2:
					map_sel = row[0]

func _drag_to(p: Vector2) -> void:
	var lb: Dictionary = hit.get("list", {})
	if tab == 1:
		hist_sel = maxi(0, OaUi.dragbar_index(lb, p.y, hist_lines.size()))
	elif tab == 2 and not maps.is_empty():
		map_sel = maxi(0, OaUi.dragbar_index(lb, p.y, maps.size()))

func _draw() -> void:
	if not visible or game == null:
		return
	var xf := _xf()
	OaUi.base_xform = xf
	draw_set_transform_matrix(xf)
	OaUi.af_window(self, OaUi.af_centered(1, 330, 330), 330, 330, 1, T(537, "Mission info"))
	var C := _C()
	hit = {"tabs": OaUi.af_tabs(self, C, [T(540, "Objectives"), T(51, "History"), T(538, "Maps")], tab)}
	var F := _folder()
	match tab:
		0:
			OaUi.af_textbox(self, F + Vector2(10, 10), 303, 256, obj_lines, 0, false)
		1:
			var vis := int(256 / (OaUi.font("typewriter").height + 1))
			hist_first = OaUi.list_first_for(hist_sel, hist_first, vis)
			hit["list"] = OaUi.af_listbox(self, F + Vector2(10, 10), 286, 256, hist_lines, hist_sel, hist_first)
		2:
			var rh := 256.0
			if not maps.is_empty():
				rh = float((maps[0][1] as Texture2D).get_height())
			var vis := maxi(1, int(256.0 / rh))
			map_first = OaUi.list_first_for(map_sel, map_first, vis)
			var blank := []
			for m in maps:
				blank.append("")
			var lb := OaUi.af_listbox(self, F + Vector2(10, 10), 286, 256, blank, map_sel, map_first, true, rh)
			for row in lb["rows"]:
				OaUi.af_image(self, maps[row[0]][1], Rect2(row[1]), false)
			hit["list"] = lb
	var r := _close_rect()
	var push := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	OaUi.af_button(self, r.position, r.size.x, T(10, "Close"), push and down == "close" and r.has_point(mouse))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	OaUi.base_xform = Transform2D.IDENTITY
