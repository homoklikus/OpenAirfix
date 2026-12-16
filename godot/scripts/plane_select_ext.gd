# Etap 309 (E10): wybór maszyny w trakcie pojedynku — okno w stylu nowego interfejsu zamiast „Ustawień gracza”
# z oryginału (gui_player_settings.gd zostaje w Classic i przy OA_OLD_MENU) [rozszerzenie]
#
# To samo zadanie co GuiMultiplayer w stanie 0: lista maszyn dozwolonych w pojedynku, podgląd 3D, kamuflaż
# (playerskin), „Leć!” → dogfight.on_settings_closed(typ), „Wyjście do menu”. Naklejki z Warsztatu (playersticker1…3)
# widać na podglądzie. Podgląd, paski osiągów i kamuflaże — jak Hangar (OaHangarExt). Ten sam interfejs co okno
# z oryginału: setup(df, lista), open(), loading, play(), exit_to_menu() — dogfight.gd go nie rozróżnia.
extends OaHangarExt
class_name OaPlaneSelectExt

var df                      # dogfight.gd
var game                    # mission_game.gd
var loading := false
var allowed: Array = []     # indeksy AC dozwolone w tym pojedynku (kolejność jak w Hangarze)
var extra: Array = []       # typy spoza AC (np. maszyny z modów) — na końcu listy
var _names := {}

func setup(d, aircraft: Array) -> void:
	df = d
	game = d.game
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	allowed.clear()
	for i in AC.size():
		if aircraft.has(AC[i][0]):
			allowed.append(i)
	if allowed.is_empty():
		allowed = range(AC.size())
	open()

func pl() -> bool:
	return game == null or String(game.get("language")) != "English"

func _name(t: String) -> String:
	if OaExtAircraft.has(t):
		return OaExtAircraft.display_name(t)
	if not _names.has(t):
		var h = Settings.new()
		h.game = game
		_names[t] = h._object_name(t)
		h.free()
	return String(_names[t])

func open(t := "") -> void:
	visible = true
	_auto_t = 0.0
	var pt := t if t != "" else Controls.get_var("playertype", "")
	var k := 0
	for j in allowed.size():
		if String(AC[allowed[j]][0]).to_lower() == pt.to_lower():
			k = j
	sel = allowed[k]
	_auto = true
	zoom = 1.0
	_show()
	var ps := Controls.get_var("playerskin", "")
	var i := skins.find(ps)
	if i >= 0 and i != skin_sel:
		skin_sel = i
		_show(true)
	queue_redraw()

func _show(keep_skin := false) -> void:
	super._show(keep_skin)
	if model:
		for s in 3:
			Skins.apply_sticker(model, _type(), s, Controls.get_var("playersticker%d" % (s + 1), ""))

func play() -> void:
	visible = false
	Controls.set_var("playertype", _type())
	Controls.set_var("playerskin", String(skins[skin_sel]) if skin_sel < skins.size() else "Textures")
	if df:
		df.on_settings_closed(_type())

func exit_to_menu() -> void:
	visible = false
	if game:
		game._to_campaign("main")

var _auto_t := 0.0
var _shot_done := false

func _process(dt: float) -> void:
	super._process(dt)
	if not visible:
		return
	_auto_t += dt
	if OS.has_environment("OA_PSE_SHOT") and not _shot_done and _auto_t >= 2.0:   # test: zrzut okna po 2 s
		_shot_done = true
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_PSE_SHOT"))
	if OS.has_environment("OA_GPS_AUTOPLAY") and _auto_t >= float(OS.get_environment("OA_GPS_AUTOPLAY")):   # jak w oknie z oryginału
		_auto_t = -1e9
		play()

# ------------------------------------------------------------------ rysowanie

func _draw() -> void:
	_layout()
	_zones.clear()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.06, 0.03, 0.72))
	var r := R(40, 40, 1840, 84)
	_shadow(r, 8)
	_metal(r, Color("1f2416"))
	_draw_icon("plane", P(96, 82), fs(52), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(140, 102), L("Wybór maszyny", "Choose aircraft"), fs(46), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(520, 98), L("Pojedynek — wybierz maszynę i kamuflaż, potem „Leć!”", "Dogfight — pick an aircraft and camouflage, then “Fly!”"), fs(18), Color("d2c8a6"))
	_draw_list()
	_draw_stage()
	_draw_info()
	_draw_keys()

func _draw_list() -> void:
	var pr := R(40, 136, 400, 838)
	_shadow(pr, 10)
	_metal(pr)
	var y := 150.0
	var last := -1
	var row := 42.0 if allowed.size() <= 17 else 36.0
	for i in allowed:
		var sd := int(AC[i][1])
		if sd != last:
			last = sd
			_text(f_bar_b, P(62, y + 22), L(SIDES[sd][0], SIDES[sd][1]).to_upper(), fs(14), Color("e3c97e"))
			draw_line(P(62, y + 30), P(418, y + 30), Color("6e7454"), maxf(1.0, _s))
			y += 36
		var rr := R(52, y, 376, row - 2)
		_z(rr, "pick", i)
		var on: bool = sel == i
		if on:
			draw_rect(rr, Color(0.89, 0.79, 0.49, 0.25))
			draw_rect(rr, Color("e3c97e"), false, maxf(1.0, 2 * _s))
		elif _hot("pick", i):
			draw_rect(rr, Color(1, 1, 1, 0.08))
		_text(f_bar_b if on else f_bar, rr.position + Vector2(14, row * 0.65) * _s, _clip(f_bar_b, _name(String(AC[i][0])), fs(17), 350 * _s), fs(17), Color("fff3d0") if on else C_CREAM)
		y += row

func _draw_info() -> void:
	var r := R(1388, 136, 492, 838)
	_shadow(r, 10)
	_paper(r)
	for v in [Vector2(10, 10), Vector2(477, 10), Vector2(10, 823), Vector2(477, 823)]:
		_rivet(P(1393 + v.x, 141 + v.y))
	var t := _type()
	var sd := int(AC[sel][1])
	_text(f_bar_b, P(1416, 182), L(SIDES[sd][0], SIDES[sd][1]).to_upper() + "  ·  " + _naty(t), fs(14), Color("6a6248"))
	var y := 226.0
	for l in _wrap2(f_osw_b, _name(t), fs(36), 440 * _s):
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
	_text(f_bar, P(1416, 778), L("Naklejki — jak w Warsztacie.", "Stickers — as set in the Workshop."), fs(14), Color("6a6248"))
	_btn(R(1416, 796, 436, 64), L("Wyjście do menu", "Exit to menu"), "exit", false, 22, "back")
	_btn(R(1416, 874, 436, 76), L("Leć!", "Fly!"), "fly", true, 32, "play")

func _draw_keys() -> void:
	var r := R(40, 990, 1840, 56)
	_metal(r, Color("1f2416"))
	var x := 64.0
	for k in [["↑ ↓", L("maszyna", "aircraft")], ["← →", L("kamuflaż", "camouflage")], ["Enter", L("leć", "fly")]]:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1003, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1024), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

# ------------------------------------------------------------------ wejście

func _nav(e: InputEvent) -> void:
	if not visible:
		return
	var handled := true
	var k := allowed.find(sel)
	if e.is_action_pressed("ui_accept"):
		act("fly")
	elif e.is_action_pressed("ui_up"):
		act("pick", allowed[maxi(0, k - 1)])
	elif e.is_action_pressed("ui_down"):
		act("pick", allowed[mini(allowed.size() - 1, k + 1)])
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
		"pick":
			if not allowed.has(int(arg)):
				return
			super.act(a, arg)
			return
		"fly":
			play()
		"exit":
			exit_to_menu()
		"back":
			return
		_:
			super.act(a, arg)
			return
	queue_redraw()
