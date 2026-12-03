# Okno trybu wieloosobowego MmMultiplayer (Etap 210, audyt R2) — Dogfighter.exe 0x40b430: AfWindow styl 1 465×300,
# podpis 466, nazwa układu „MmMultiplayer”, GadFolderGroup z zakładkami tworzonymi w kolejności Książka adresowa (467,
# 0x40c800), Przyłącz się do gry (23, 0x40bf50), Uruchomienie serwera (469, 0x40b660); aktywna — Przyłącz [kod].
# Położenia gadżetów z Game\Layout\MmMultiplayer.txt (pakiet Polski nadpisuje konstruktory; kolejność w pliku odwrotna
# do tworzenia) [dane, odczyt Etapu 210]:
# - Uruchomienie serwera: „Tryby gry” 470 (15,10), lista trybów (10,20) 190×100 (NfMissionInfo::IsMultiplayer —
#   Dogfight), „Dostępne poziomy:” 471 (15,135), lista poziomów (10,145) 190×100 (ListFiles user\save\levels *.afs),
#   „Nazwa serwera” 472 (245,10), pole (242,20) 150 (zmienna gamename, inaczej 473), Ustawienia 21 (230,40) 180,
#   Uruchom serwer 22 (300,225) 175, Zamknij 10 (300,245) 175, stopka „¤2Airfix Dogfighter server (v1.10)” (10,260).
#   Uruchom (0x40be20…): wymagane tryb, poziom i nazwa → „set force_mission false”, „sets gamename "…"”,
#   „sets userlevel <poziom bez rozszerzenia>”, „set mission Multiplayer”, „set network true”, „server”, „mode <tryb>”.
#   Ustawienia (0x40bf0a): okno ustawień trybu (Dogfight.mode — teksty 160–164).
# - Przyłącz: „Dostępne serwery:” 474 (15,10), GadServerList (10,20) 420×100, pole informacji (10,140) 295×125,
#   Odśwież listę 475 (315,130) 160, Przyłącz 23 (315,225) 160, Zamknij (315,245) 160. Informacja (0x40c37e…): ¤3 etykieta
#   ¤4 wartość — Serwer 479 „nazwa (vX.YY)”, Status 483 (Loading / Online / Full), Protokół 478 (¤5UDP / ¤5IPX),
#   Adres 482, Tryb gry 477, Poziom 481, Gracze 476 „n / max”. Przyłącz (0x40c64e…): wersja 0x6e, flaga gotowości,
#   wolne miejsce → „set force_mission false”, „join <adres>”.
# - Książka adresowa: „Adresy” 484 (15,10), lista (10,20) 190×240 ze zmiennych address_* (0x40cdf0), „Nowy adres” 485
#   (245,10), pole (240,20) 150 (64 znaki), Dodaj 24 (230,40) 125, Usuń 25 (340,40) 125, Zamknij (315,245) 160,
#   pole opisu (GadTextbox (240,80) 190×150, SetText(486) — 0x40cb8c…0x40cc04; wcześniej port 205 px). Odśwież listę
#   (0x40c760): ClearList, ListServers dla każdej zmiennej address_* (GetVariableByPrefix), potem rozgłoszenie
#   (adres NULL) [kod, Etap 257].
# Port: wybór serwera / poziomu uruchamia misję tak jak dotychczasowe okno pojedynku (frontend._start_dogfight).
extends RefCounted

var host: Control
var tab := 1                  # w kolejności rysowania: 0 Uruchomienie serwera, 1 Przyłącz, 2 Książka adresowa
var hit := {}
var pressed := ""
var focus := ""
var sel_srv := -1
var sel_mode := 0
var sel_level := -1
var sel_addr := -1
var gamename := ""
var new_addr := ""
var edit := ""                # pole z kursorem: „name” / „addr” / „s_maxplayers”…
# Okno ustawień trybu „DogfightSetup” (Dogfight.mode 0x100025d0…0x10002b2e) [kod]: AfWindow styl 1 355×190, podpis 160,
# „Max players allowed” 161 (10,10) + pole (180,10) szer. 50 — maxplayers (domyślnie 4), „Time limit (minutes)” 162
# (10,40) + pole (180,40) — dogfight_timelimit (0), „Crash limit” 163 (10,70) + pole (180,70) — dogfight_fraglimit (0);
# pola tylko cyfry ([0-9]); Ok (245,125) i Cancel (245,145) szer. 100; stopka „¤2Dogfight module (v1.10)” (12,170).
# Gra zespołowa (dogfight_teamplay) nie ma pola w oknie — tylko zmienna konsoli [kod].
var setup_open := false
var setup := {}

func _init(h: Control) -> void:
	host = h
	gamename = Controls.get_var("gamename", "")
	if gamename == "":
		gamename = T(473, "Your Airfix server")

func T(id: int, fb: String) -> String:
	return host.T(id, fb)

func addresses() -> Array:
	var out := []
	for k in Controls.vars:
		if String(k).begins_with("address_") and String(Controls.vars[k]) != "":
			out.append([String(k), String(Controls.vars[k])])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

func _text(pos: Vector2, s: String) -> void:
	# napis z kodami ¤N (GtFont::Print) — kolory odcinków jak w oryginale
	var f := OaUi.font("typewriter")
	var col := Color.WHITE
	var x := pos.x
	var parts := s.split("¤")
	for i in parts.size():
		var seg: String = parts[i]
		if i > 0 and seg.length() > 0:
			col = OaUi.cc_text_color(seg.substr(0, 1))
			seg = seg.substr(1)
		if seg != "":
			f.draw_line(host, Vector2(x, pos.y), seg, Vector2(1, 0), col)
			x += f.width(seg)

func _btn(key: String, pos: Vector2, w: float, label: String) -> void:
	hit[key] = OaUi.af_button(host, pos, w, label, pressed == key and Rect2(pos, Vector2(w, 32)).has_point(host.mouse),
		focus == key)

func _layout_w() -> Array:
	return OaUi.af_layout_window("MmMultiplayer", 465, 300)

func info_lines(sv: Dictionary) -> Array:
	var st := "Loading" if int(sv.get("flag", 1)) == 0 else ("Full" if int(sv["players"]) >= int(sv["maxplayers"]) else "Online")
	var v := int(sv.get("version", 110))
	return ["¤3%s ¤4%s ¤3(¤4v%d.%02d¤3)" % [T(479, "Server:"), sv["gamename"], v / 100, v % 100],
		"¤3%s ¤4%s" % [T(483, "Status:"), st], "",
		"¤3%s ¤5UDP" % T(478, "Protocol:"), "¤3%s ¤4%s" % [T(482, "Address:"), sv["address"]], "",
		"¤3%s ¤4%s" % [T(477, "Gamemode:"), sv.get("mission", "Dogfight")], "¤3%s ¤4%s" % [T(481, "Level:"), _lname(sv["level"])],
		"¤3%s ¤4%d ¤3/ ¤4%d" % [T(476, "Players:"), int(sv["players"]), int(sv["maxplayers"])]]

# Etap 296 [rozszerzenie]: nazwa poziomu do wyświetlenia (polska przy języku Polski — OaHouseLevel.display_name)
func _lname(level) -> String:
	return OaHouseLevel.display_name(String(level), String(host.language))

func level_order() -> Array:
	var idx := range(host.df_levels.size())
	idx.sort_custom(func(a, b): return _lname(host.df_levels[a]).to_lower() < _lname(host.df_levels[b]).to_lower())
	return idx

func open_setup() -> void:
	setup = {"maxplayers": Controls.get_var("maxplayers", "4"), "dogfight_timelimit": Controls.get_var("dogfight_timelimit", "0"),
		"dogfight_fraglimit": Controls.get_var("dogfight_fraglimit", "0")}
	setup_open = true
	edit = ""

func _draw_setup() -> void:
	var P := OaUi.af_centered(1, 355, 190)
	var C: Vector2 = OaUi.af_window(host, P, 355, 190, 1, T(160, "Dogfight setup"))
	var rows := [["maxplayers", 161, "Max players allowed", 10], ["dogfight_timelimit", 162, "Time limit (minutes)", 40],
		["dogfight_fraglimit", 163, "Crash limit", 70]]
	for r in rows:
		_text(C + Vector2(10, r[3]), T(r[1], r[2]))
		hit["s_" + r[0]] = OaUi.af_textedit(host, C + Vector2(180, r[3]), 50, String(setup[r[0]]), edit == "s_" + r[0])
	_btn("s_ok", C + Vector2(245, 125), 100, "Ok")
	_btn("s_cancel", C + Vector2(245, 145), 100, "Cancel")
	_text(C + Vector2(12, 170), "¤2Dogfight module (v1.10)")

func draw() -> void:
	hit.clear()
	_draw_main()
	if setup_open:   # okno ustawień nad MmMultiplayer (ForceActiveWindow); MmMultiplayer zostaje pod spodem [pomiar: Wine,
		# work/test_mcp/zrzuty/po_akcji_20261201_193555.png, Etap 257]
		_draw_setup()

func _draw_main() -> void:
	var L := _layout_w()
	var C: Vector2 = OaUi.af_window(host, L[0], L[1], L[2], 1, T(466, "Multiplayer"))
	var tabs := OaUi.af_tabs(host, C, [T(469, "Start server"), T(23, "Join game"), T(467, "Address book")], tab)
	for i in tabs.size():
		hit["tab%d" % i] = tabs[i]
	var F := C + Vector2(0, 16)
	match tab:
		0:
			_text(F + Vector2(15, 10), T(470, "Game modes"))
			hit["modes"] = OaUi.af_listbox(host, F + Vector2(10, 20), 190, 100, ["Dogfight"], sel_mode, 0, focus == "modes")
			_text(F + Vector2(15, 135), T(471, "Available levels:"))
			# nazwy z odstępami zamiast „_”, alfabetycznie, pierwszy wpis zaznaczony [pomiar: zrzut serwera oryginału, Etap 210]
			var order := level_order()
			if sel_level < 0 and not order.is_empty():
				sel_level = 0
			hit["levels"] = OaUi.af_listbox(host, F + Vector2(10, 145), 190, 100,
				order.map(func(i): return _lname(host.df_levels[i])), sel_level,
				OaUi.list_first_for(sel_level, 0, 9), focus == "levels")
			_text(F + Vector2(245, 10), T(472, "Server name"))
			hit["name"] = OaUi.af_textedit(host, F + Vector2(242, 20), 150, gamename, edit == "name")
			_btn("settings", F + Vector2(230, 40), 180, T(21, "Settings"))
			_btn("start", F + Vector2(300, 225), 175, T(22, "Start server"))
			_btn("close", F + Vector2(300, 245), 175, T(10, "Close"))
			_text(F + Vector2(10, 260), "¤2Airfix Dogfighter server (v1.10)")
		1:
			_text(F + Vector2(15, 10), T(474, "Available servers:"))
			var rows := []
			for sv in host.df_servers:
				rows.append(sv)
			var items := rows.map(func(sv): return "%s" % sv["gamename"])
			var lb := OaUi.af_listbox(host, F + Vector2(10, 20), 420, 100, items, sel_srv, 0, focus == "servers")
			hit["servers"] = lb
			var f := OaUi.font("typewriter")
			for r in lb["rows"]:   # kolumny GadServerList: nazwa, poziom, gracze [pomiar: zrzut Etapu 208]
				var sv2: Dictionary = rows[int(r[0])]
				var rr: Rect2 = r[1]
				f.draw_line(host, rr.position + Vector2(210, 0), String(sv2["level"]), Vector2(1, 0), Color.WHITE)
				f.draw_line(host, rr.position + Vector2(350, 0), "%d/%d" % [int(sv2["players"]), int(sv2["maxplayers"])], Vector2(1, 0), Color.WHITE)
			var lines: Array = info_lines(rows[sel_srv]) if sel_srv >= 0 and sel_srv < rows.size() else []
			var tb: Dictionary = OaUi.af_textbox(host, F + Vector2(10, 140), 295, 125, [], 0, false)
			var yy := 0.0
			for l in lines:
				_text(Rect2(tb["area"]).position + Vector2(0, yy), l)
				yy += f.height + 1
			_btn("refresh", F + Vector2(315, 130), 160, T(475, "Refresh list"))
			_btn("join", F + Vector2(315, 225), 160, T(23, "Join game"))
			_btn("close", F + Vector2(315, 245), 160, T(10, "Close"))
		2:
			_text(F + Vector2(15, 10), T(484, "Addresses"))
			var ad := addresses()
			hit["addrs"] = OaUi.af_listbox(host, F + Vector2(10, 20), 190, 240, ad.map(func(x): return x[1]), sel_addr, 0, focus == "addrs")
			_text(F + Vector2(245, 10), T(485, "New address"))
			hit["addr"] = OaUi.af_textedit(host, F + Vector2(240, 20), 150, new_addr, edit == "addr")
			_btn("add", F + Vector2(230, 40), 125, T(24, "Add"))
			_btn("remove", F + Vector2(340, 40), 125, T(25, "Remove"))
			_btn("close", F + Vector2(315, 245), 160, T(10, "Close"))
			var lines2 := OaUi.wrap_words(T(486, "This is your personal address book."), 190)
			OaUi.af_textbox(host, F + Vector2(240, 80), 190, 150, lines2, 0, false)

# zwraca polecenie dla frontendu: "" / "close" / "settings" / "start:<poziom>" / "join:<indeks>" / "refresh"
func click(p: Vector2, down: bool) -> String:
	if setup_open:
		if down:
			edit = ""
			for k in ["s_ok", "s_cancel"]:
				if hit.has(k) and Rect2(hit[k]).has_point(p):
					pressed = k
					return ""
			for k in ["s_maxplayers", "s_dogfight_timelimit", "s_dogfight_fraglimit"]:
				if hit.has(k) and Rect2(hit[k]).grow(2).has_point(p):
					edit = k
			return ""
		var kk := pressed
		pressed = ""
		# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
		# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
		if kk != "" and hit.has(kk):
			if kk == "s_ok":
				for k2 in setup:
					Controls.set_var(k2, String(setup[k2]) if String(setup[k2]) != "" else "0")
			setup_open = false
		return ""
	if down:
		pressed = ""
		for k in ["settings", "start", "close", "refresh", "join", "add", "remove"]:
			if hit.has(k) and Rect2(hit[k]).has_point(p):
				pressed = k
				focus = k
				return ""
		for i in 3:
			if hit.has("tab%d" % i) and Rect2(hit["tab%d" % i]).has_point(p):
				tab = i
				edit = ""
				return ""
		edit = ""
		for k in ["name", "addr"]:
			if hit.has(k) and Rect2(hit[k]).grow(2).has_point(p):
				edit = k
				return ""
		for k in ["modes", "levels", "servers", "addrs"]:
			if hit.has(k):
				for row in hit[k]["rows"]:
					if Rect2(row[1]).has_point(p):
						focus = k
						match k:
							"modes": sel_mode = int(row[0])
							"levels": sel_level = int(row[0])
							"servers": sel_srv = int(row[0])
							"addrs": sel_addr = int(row[0])
						return ""
		return ""
	var k2 := pressed
	pressed = ""
	# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
	# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
	if k2 == "" or not hit.has(k2):
		return ""
	match k2:
		"close": return "close"
		"settings":
			open_setup()   # Ustawienia (0x40bf0a): okno ustawień trybu [kod]
			return ""
		"refresh": return "refresh"
		"start":
			var order2 := level_order()
			if sel_level >= 0 and sel_level < order2.size() and gamename.strip_edges() != "":
				Controls.set_var("gamename", gamename)
				return "start:%d" % int(order2[sel_level])
		"join":
			if sel_srv >= 0 and sel_srv < host.df_servers.size():
				var sv: Dictionary = host.df_servers[sel_srv]
				if int(sv.get("version", 110)) == 110 and int(sv.get("flag", 1)) != 0 and int(sv["players"]) < int(sv["maxplayers"]):
					return "join:%d" % sel_srv
		"add":
			if new_addr.strip_edges() != "":
				var n := 0
				while Controls.vars.has("address_%d" % n) and String(Controls.vars["address_%d" % n]) != "":
					n += 1
				Controls.set_var("address_%d" % n, new_addr.strip_edges())
				new_addr = ""
		"remove":
			var ad := addresses()
			if sel_addr >= 0 and sel_addr < ad.size():
				Controls.vars.erase(ad[sel_addr][0])
				Controls.save()
				sel_addr = -1
	return ""

# znaki pól: gamename [A-Za-z0-9_ + litery], adres [0-9a-zA-Z._- + litery] (SetInputValidator 0x441d18 / 0x4421ac) [kod]
func key(e: InputEventKey) -> bool:
	if edit == "":
		return false
	var k := e.keycode
	if edit.begins_with("s_"):
		var key2 := edit.substr(2)
		var v: String = setup[key2]
		if k == KEY_BACKSPACE:
			v = v.substr(0, maxi(0, v.length() - 1))
		elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_ESCAPE:
			edit = ""
		elif e.unicode >= 48 and e.unicode <= 57 and v.length() < 4:   # walidator [0-9] (0x10007308) [kod]
			v += char(e.unicode)
		setup[key2] = v
		return true
	var s: String = gamename if edit == "name" else new_addr
	var maxlen := 32 if edit == "name" else 64
	if k == KEY_BACKSPACE:
		s = s.substr(0, maxi(0, s.length() - 1))
	elif k == KEY_ENTER or k == KEY_KP_ENTER or k == KEY_ESCAPE:
		edit = ""
		return true
	elif e.unicode > 0:
		var c := char(e.unicode)
		var ok := (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_" \
			or (edit == "addr" and c in [".", "-"]) or c in ["å", "ä", "ö", "Å", "Ä", "Ö", "ø", "æ", "Ø", "Æ"]
		if ok and s.length() < maxlen - 1:
			s += c
	if edit == "name":
		gamename = s
	else:
		new_addr = s
	return true
