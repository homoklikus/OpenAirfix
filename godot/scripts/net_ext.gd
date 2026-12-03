# Etap 304 (E10): ekran „Gra sieciowa” OpenAirfix Rozszerzonego [rozszerzenie]
#
# Pkt 15 ustaleń: zakładki „Załóż grę” (mapa: gotowe mapy i zachowane mapy z generatora, które da się grać w sieci;
# nazwa serwera, maks. graczy, boty u serwera, limity, drużyny, życia, maszyna) i „Dołącz do gry” (lista serwerów
# z sieci lokalnej — zapytanie jak oryginał, scripts/net_game.gd / net_udp.gd — odświeżana co 2 s). Start przez
# frontend._start_dogfight (te same argumenty co dotąd). Mapy z domem złożonym w sieci: tylko stałe poziomy
# Rozszerzonego (baseny) — klienci Rozszerzonego mają je lokalnie (Etap 296b); mapy z generatora z domem złożonym
# dalej tylko bez sieci (plik domu nie jest przesyłany). Okno MmMultiplayer z oryginału zostaje pod klawiszem D.
extends OaDogfightExt
class_name OaNetExt

var ntab := 0                 # 0 załóż, 1 dołącz
var sel_srv := 0
var net_levels: Array = []    # [poziom, czy z generatora]
var nscroll := 0
var name_edit: LineEdit   # nazwa serwera (zmienna gamename, jak okno MmMultiplayer)

func _ready() -> void:
	super._ready()
	name_edit = LineEdit.new()
	name_edit.max_length = 31   # NetServerInfo: 32 bajty z zerem (net_udp.gd)
	name_edit.visible = false
	name_edit.text_changed.connect(func(t): Controls.set_var("gamename", t.strip_edges()))
	name_edit.text_submitted.connect(func(_t): name_edit.release_focus())
	add_child(name_edit)

func open() -> void:
	maps_meta = load_meta()
	net_levels.clear()
	for lv in OaHouseLevel.all_levels():
		var c := _cat(lv)
		if c == 4 and not (maps_meta["mapy"] as Dictionary).has(lv):
			continue   # mapa tymczasowa — w sieci tylko zachowane (pkt 15)
		if c != 2 and OaCompositeWorld.is_composite(String(OaHouseLevel.parse_level(OaHouseLevel.load_bytes(lv)).get("world", ""))):
			continue   # dom złożony z generatora — plik domu nie jest przesyłany klientom
		net_levels.append(lv)
	net_levels.sort_custom(func(a, b): return _cat(a) < _cat(b) if _cat(a) != _cat(b) else a.to_lower() < b.to_lower())
	if sel_map == "" or not net_levels.has(sel_map):
		sel_map = net_levels[0] if not net_levels.is_empty() else ""
	if name_edit:
		name_edit.text = Controls.get_var("gamename", "")
	if fe:
		fe.set("df_from_mm", false)
		fe.call("_df_discover")
	queue_redraw()

func _process(dt: float) -> void:
	super._process(dt)
	if name_edit and not visible and name_edit.visible:
		name_edit.visible = false
		name_edit.release_focus()

func _servers() -> Array:
	return (fe.get("df_servers") as Array) if fe else []

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.62))
	# belka
	var r := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.end.y), Vector2(size.x, r.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	_btn(R(36, 26, 236, 52), L("Menu główne", "Main menu"), "back", null, false, 22, "back")
	_draw_icon("net", P(326, 52), fs(58), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(372, 66), L("Gra sieciowa", "Multiplayer"), fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(720, 64), L("Sieć lokalna — zgodna z oryginalną grą", "Local network — compatible with the original game"), fs(18), Color("d2c8a6"))
	# zakładki
	var x := 40.0
	for i in 2:
		var label := L("Załóż grę", "Host a game") if i == 0 else L("Dołącz do gry", "Join a game")
		var w := f_osw.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(25)).x / _s + 100
		var tr := R(x, 128, w, 58)
		_z(tr, "ntab", i)
		var on := ntab == i
		if on:
			_vgrad(_rect_pts(tr), Color("f1e7cd"), Color("eadfc2"))
		else:
			_vgrad(_rect_pts(tr), Color("6a7650") if _hot("ntab", i) else Color("56603f"), Color("363e27"))
		draw_rect(tr, Color("a8976a") if on else Color("23281a"), false, maxf(1.0, 2 * _s))
		_draw_icon("maps" if i == 0 else "net", tr.position + Vector2(36, 29) * _s, fs(26), C_INK if on else Color("ece0bb"))
		_text(f_osw, tr.position + Vector2(64, 38) * _s, label, fs(25), C_INK if on else Color("ece0bb"))
		x += w + 6
	var pr := R(40, 184, 1150, 790)
	_shadow(pr, 12)
	_paper(pr)
	if ntab == 0:
		_draw_host_maps()
	else:
		_draw_servers()
	_draw_net_settings()
	_draw_net_keys()

func _draw_host_maps() -> void:
	_text(f_bar_b, P(70, 232), L("Mapa serwera", "Server map"), fs(18), C_INK)
	_text(f_bar, P(1160, 232) - Vector2(f_bar.get_string_size(L("Gracze bez mapy pobiorą ją od serwera", "Players without the map download it from the server"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(14)).x, 0),
		L("Gracze bez mapy pobiorą ją od serwera", "Players without the map download it from the server"), fs(14), Color("6a6248"))
	var cols := 4
	var cw := (1090.0 - 3 * 16) / 4.0
	var rows := int(ceil(net_levels.size() / float(cols)))
	nscroll = clampi(nscroll, 0, maxi(0, rows - 4))
	for i in net_levels.size():
		var row := int(i / cols) - nscroll
		if row < 0 or row > 3:
			continue
		var name: String = net_levels[i]
		var cr := R(70 + (i % cols) * (cw + 16), 256 + row * 172, cw, 156)
		_z(cr, "map", name)
		var on := name == sel_map
		draw_rect(Rect2(cr.position + Vector2(0, 3) * _s, cr.size), Color(0.24, 0.18, 0.08, 0.3))
		draw_rect(cr, Color("f8f1df"))
		_thumb_or_icon(Rect2(cr.position, Vector2(cr.size.x, 108 * _s)), String(BUILTIN_THUMB.get(name, "")), "house" if _cat(name) != 4 else "gen", _tint(name))
		var c := _cat(name)
		var tag: Array = [[""], [L("Z GRY", "GAME"), "5a5440"], [L("ROZSZERZONY", "EXTENDED"), "3f6a2a"], [L("EDYTOR", "EDITOR"), "8a6a2a"], [L("GENERATOR", "GENERATOR"), "6a4a8a"]][c]
		var tw := f_bar_b.get_string_size(tag[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(12)).x
		draw_rect(Rect2(cr.position + Vector2(8, 8) * _s, Vector2(tw + 16 * _s, 20 * _s)), Color(tag[1]))
		_text(f_bar_b, cr.position + Vector2(16, 23) * _s, tag[0], fs(12), Color.WHITE)
		_text(f_osw, cr.position + Vector2(12, 140) * _s, _clip(f_osw, _lname(name), fs(20), cr.size.x - 24 * _s), fs(20), C_INK)
		draw_rect(cr, Color("c99a2e") if on else Color("d8cba5"), false, maxf(1.0, 3 * _s))
	if c_note() != "":
		_text(f_bar, P(70, 962), c_note(), fs(14), Color("6a6248"))

func c_note() -> String:
	if _cat(sel_map) == 2:
		return L("Baseny działają w sieci tylko między graczami OpenAirfix Rozszerzonego.", "Pools work online only between OpenAirfix Extended players.")
	return ""

func _draw_servers() -> void:
	var sv := _servers()
	_text(f_bar_b, P(70, 232), L("Serwery w sieci lokalnej", "Servers on the local network") + "  (%d)" % sv.size(), fs(18), C_INK)
	_btn(R(950, 206, 210, 40), L("Odśwież", "Refresh"), "refresh", null, false, 18, "regen")
	var hdr := [[L("Nazwa", "Name"), 90], [L("Mapa", "Map"), 470], [L("Gracze", "Players"), 820], [L("Adres", "Address"), 940]]
	for h in hdr:
		_text(f_bar_b, P(h[1], 276), String(h[0]).to_upper(), fs(13), Color("6a6248"))
	draw_line(P(70, 284), P(1160, 284), Color("b3a57c"), maxf(1.0, _s))
	if sv.is_empty():
		_text(f_bar, P(90, 330), L("Szukam serwerów… (zapytanie co 2 sekundy)", "Searching for servers… (every 2 seconds)"), fs(17), C_INK2)
		_text(f_bar, P(90, 360), L("Serwer musi działać w tej samej sieci (OpenAirfix albo oryginalna gra).", "The server must run on the same network (OpenAirfix or the original game)."), fs(15), Color("6a6248"))
	sel_srv = clampi(sel_srv, 0, maxi(0, sv.size() - 1))
	for i in mini(sv.size(), 12):
		var s: Dictionary = sv[i]
		var rr := R(70, 292 + i * 52, 1090, 48)
		_z(rr, "srv", i)
		var on := i == sel_srv
		draw_rect(rr, Color(0.79, 0.6, 0.18, 0.25) if on else (Color(0.56, 0.11, 0.08, 0.06) if _hot("srv", i) else Color(1, 0.98, 0.93, 0.5)))
		if on:
			draw_rect(rr, Color("c99a2e"), false, maxf(1.0, 2 * _s))
		var y := 292 + i * 52 + 31
		_text(f_bar_b, P(90, y), _clip(f_bar_b, String(s.get("gamename", "")), fs(17), 360 * _s), fs(17), C_INK)
		_text(f_bar, P(470, y), _clip(f_bar, OaHouseLevel.display_name(String(s.get("level", "")), "Polski" if pl() else "English"), fs(16), 330 * _s), fs(16), C_INK)
		_text(f_bar_b, P(820, y), "%d / %d" % [int(s.get("players", 0)), int(s.get("maxplayers", 0))], fs(16), C_INK)
		_text(f_bar, P(940, y), "%s:%d" % [s.get("address", ""), int(s.get("port", 0))], fs(15), Color("5a5440"))

func _draw_net_settings() -> void:
	var r := R(1214, 184, 666, 790)
	_shadow(r, 12)
	_metal(r)
	_italic(f_osw_b, P(1242, 236), L("Ustawienia serwera", "Server settings") if ntab == 0 else L("Twoja maszyna", "Your aircraft"), fs(34), Color("f1e8cf"))
	if fe == null:
		return
	var df: Dictionary = fe.get("df")
	var mb := R(1242, 256, 610, 66)
	draw_rect(mb, Color(0, 0, 0, 0.22))
	_draw_icon("maps", mb.position + Vector2(28, 33) * _s, fs(26), Color("e3c97e"))
	var gname := Controls.get_var("gamename", "")
	if gname == "":
		gname = String(fe.get("pilot")) if String(fe.get("pilot")) != "" else "OpenAirfix"
	if ntab == 0:
		_text(f_bar_b, mb.position + Vector2(56, 24) * _s, L("MAPA", "MAP"), fs(13), Color("c8bf9f"))
		_text(f_osw, mb.position + Vector2(56, 52) * _s, _clip(f_osw, _lname(sel_map) if sel_map != "" else "—", fs(22), 540 * _s), fs(22), Color("f3e5bd"))
	else:
		var sv := _servers()
		var s: Dictionary = sv[sel_srv] if sel_srv < sv.size() else {}
		_text(f_bar_b, mb.position + Vector2(56, 24) * _s, L("SERWER", "SERVER"), fs(13), Color("c8bf9f"))
		_text(f_osw, mb.position + Vector2(56, 52) * _s, _clip(f_osw, String(s.get("gamename", "—")), fs(22), 540 * _s), fs(22), Color("f3e5bd"))
	var acs: Array = fe.get("DF_AIRCRAFT")
	var ac := String(acs[int(df["ac"])])
	if OaExtAircraft.has(ac):
		ac = "AcSpitfire"   # maszyny Rozszerzonego tylko bez sieci (Etap 289)
		df["ac"] = acs.find(ac)
	_stepper(346, L("Maszyna", "Aircraft"), _ac_name(ac), "ac")
	name_edit.visible = ntab == 0 and visible
	if ntab == 0:
		# nazwa serwera (pole tekstowe; pusta — pseudonim pilota)
		var nr := R(1242, 790, 610, 44)
		_text(f_bar_b, P(1242, 780), L("NAZWA SERWERA", "SERVER NAME"), fs(13), Color("c8bf9f"))
		draw_rect(nr, Color("2b3122"))
		draw_rect(nr, Color("e3c97e") if name_edit.has_focus() else Color("6f7852"), false, maxf(1.0, 2 * _s))
		name_edit.position = nr.position + Vector2(10, 2) * _s
		name_edit.size = nr.size - Vector2(20, 4) * _s
		name_edit.placeholder_text = gname
		name_edit.add_theme_font_override("font", f_bar_b)
		name_edit.add_theme_font_size_override("font_size", fs(18))
		name_edit.add_theme_color_override("font_color", Color("f1e8cf"))
		name_edit.add_theme_color_override("font_placeholder_color", Color("8e9478"))
		name_edit.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		name_edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		var times: Array = fe.get("DF_TIMES")
		var frags: Array = fe.get("DF_FRAGS")
		var lives: Array = fe.get("DF_LIVES")
		var maxs: Array = fe.get("DF_MAX")
		var t := int(times[int(df["time"])])
		var f := int(frags[int(df["frags"])])
		var lv := int(lives[int(df["lives"])])
		var none := L("bez limitu", "unlimited")
		var y := 410.0
		for row in [
			[L("Maks. graczy", "Max players"), str(int(maxs[int(df["max"])])), "max"],
			[L("Boty u serwera", "Bots on the server"), str(int(df["bots"])), "bots"],
			[L("Limit czasu", "Time limit"), (("%d min" % t) if t > 0 else none), "time"],
			[L("Limit zestrzeleń", "Kill limit"), (str(f) if f > 0 else none), "frags"],
			[L("Gra zespołowa", "Team game"), (L("tak", "yes") if bool(df["team"]) else L("nie", "no")), "team"],
			[L("Życia (ostatni w powietrzu)", "Lives (last one flying)"), (str(lv) if lv > 0 else none), "lives"],
		]:
			_stepper(y, row[0], row[1], row[2])
			y += 58
	else:
		_text(f_bar, P(1242, 430), L("Mapę, limity i boty ustala serwer.", "The server sets the map, limits and bots."), fs(16), C_CREAM)
		_text(f_bar, P(1242, 456), L("Brakującą mapę gra pobierze od serwera.", "A missing map is downloaded from the server."), fs(16), C_CREAM)
	_btn(R(1242, 874, 196, 76), L("Wstecz", "Back"), "back", null, false, 26)
	_btn(R(1452, 874, 400, 76), L("Uruchom serwer", "Start server") if ntab == 0 else L("Dołącz", "Join"), "start", null, true, 30, "play")

func _draw_net_keys() -> void:
	var r := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	for k in [["Tab", L("zmiana zakładki", "switch tab")], ["← → ↑ ↓", L("wybór mapy / serwera", "pick a map / server")], ["Enter", L("start", "start")], ["Esc", L("powrót do menu", "back to menu")]]:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		accept_event()
		if ntab == 0:
			nscroll += -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		queue_redraw()
		return
	super._gui_input(e)

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	if name_edit and name_edit.has_focus():
		if e.is_action_pressed("ui_cancel"):
			name_edit.release_focus()
			get_viewport().set_input_as_handled()
		return
	var handled := true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		act("ntab", 1 - ntab)
	elif e.is_action_pressed("ui_cancel"):
		act("back")
	elif e.is_action_pressed("ui_accept"):
		act("start")
	elif ntab == 1 and (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down")):
		sel_srv = clampi(sel_srv + (-1 if e.is_action_pressed("ui_up") else 1), 0, maxi(0, _servers().size() - 1))
	elif ntab == 0 and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right") or e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down")):
		if not net_levels.is_empty():
			var i := maxi(0, net_levels.find(sel_map))
			if e.is_action_pressed("ui_left"): i -= 1
			elif e.is_action_pressed("ui_right"): i += 1
			elif e.is_action_pressed("ui_up"): i -= 4
			else: i += 4
			sel_map = net_levels[clampi(i, 0, net_levels.size() - 1)]
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		queue_redraw()

func act(a: String, arg = null) -> void:
	if fe == null:
		return
	var df: Dictionary = fe.get("df")
	match a:
		"ntab":
			ntab = int(arg)
		"srv":
			sel_srv = int(arg)
		"refresh":
			(fe.get("df_servers") as Array).clear()
			fe.call("_df_discover")
		"step":
			if String(arg[0]) == "max":
				df["max"] = posmod(int(df["max"]) + int(arg[1]), (fe.get("DF_MAX") as Array).size())
			elif String(arg[0]) == "ac":
				var acs: Array = fe.get("DF_AIRCRAFT")
				var i := int(df["ac"])
				for k in acs.size():
					i = posmod(i + int(arg[1]), acs.size())
					if not OaExtAircraft.has(String(acs[i])):
						break
				df["ac"] = i
			else:
				super.act(a, arg)
				return
		"start":
			if ntab == 0:
				if sel_map == "":
					return
				(fe.get("df_levels") as Array).assign(OaHouseLevel.all_levels())
				df["level"] = maxi(0, (fe.get("df_levels") as Array).find(sel_map))
				df["net"] = 1
			else:
				if _servers().is_empty():
					fe.call("_toast", L("Nie znaleziono serwera w sieci lokalnej.", "No server found on the local network."))
					return
				(fe.get("df_levels") as Array).assign(OaHouseLevel.all_levels())
				df["net"] = 2
				df["srv"] = sel_srv
			fe.call("_start_dogfight")
		_:
			super.act(a, arg)
			return
	queue_redraw()
