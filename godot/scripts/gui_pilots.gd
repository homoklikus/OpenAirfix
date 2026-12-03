extends RefCounted
# Okna pilotów z Dogfighter.exe (Etap 86, audyt R4) — stos okien AfWindow nad menu głównym:
#   login      MmLogin      0x40a4b0 (callback 0x40aab0), Game\Layout\MmLogin.txt
#   loginquit  MmLoginQuit  0x40a1c0 (callback 0x40a460 → 0x40b400)
#   delete     „Skasuj pilota” 0x409d70 (callback 0x40a0d0), bez pliku układu — na środku ekranu
#   newpilot   MmNewPilot   0x40adc0 (callback 0x40b1d0), Game\Layout\MmNewPilot.txt
#   roster     MmPilotRoster 0x40f380, Game\Layout\MmPilotRoster.txt
# Pozycje gadżetów — z plików układu (lista w kolejności odwrotnej do tworzenia), teksty — tablica tekstów
# (indeks = przesunięcie / 4 w kodzie). Aktywne jest tylko okno na wierzchu stosu (ForceActiveWindow) [kod].

# Etap 87 (porównanie z oryginałem w Wine): rozmiary i położenia gadżetów czytane z plików układu przez OaUi.layout
# (pakiet Polski nadpisuje MmLogin.txt: 315×250, gadżety +5 / +10 w poziomie), okna na środku ekranu
# (ForceActiveWindow(okno, 1)), tło przyciemnione Fill 0x7f000000, gdy aktywne okno ma +0x3e (NfMain 0x10047624…
# 0x1004764d; +0x3e = 1 ustawiają tylko okna pilotów: 0x409da8, 0x40a1f5, 0x40a4f7, 0x40adef, 0x40f3bc) [kod].
# Fokus (+0x24 okna): przycisk z fokusem jasny, pozostałe przyciemnione; Tab — następny gadżet w kolejności tworzenia,
# Enter — przycisk z fokusem, Esc w MmLogin nic nie robi (zrzuty z oryginału) [pomiar]. Fokus początkowy z kodu:
# MmLogin — Logowanie (0x40a9ab), pytania — Nie (0x40a3bc, 0x40a056), MmNewPilot — pole nazwy (0x40b141),
# MmPilotRoster — Zamknij (0x410068).
const DEFAULT := {   # układy z Resource (gdy brak pliku): [w, h, gadżety w kolejności pliku]
	"MmLogin": [305, 250, [[10, 25, 115, 110], [15, 10, 64, 11], [0, 205, 305, 30], [0, 185, 305, 30], [0, 165, 305, 30],
		[145, 145, 160, 30], [0, 145, 160, 30], [155, 5, 128, 128]]],
	"MmLoginQuit": [350, 70, [[170, 25, 130, 25], [50, 25, 130, 30]]],
	"MmNewPilot": [310, 200, [[0, 155, 160, 35], [0, 130, 160, 30], [10, 25, 130, 10], [15, 10, 108, 11], [160, 25, 130, 128],
		[165, 10, 75, 10]]],
	"MmPilotRoster": [450, 400, [[290, 363, 158, 32], [10, 160, 270, 70], [300, 160, 130, 190], [10, 270, 252, 110],
		[155, 10, 275, 130], [10, 10, 128, 128]]],
}
const ORDER := {   # gadżety przyjmujące fokus w kolejności tworzenia (Tab) [kod: kolejność konstruktorów; pomiar: Tab]
	"login": ["new", "delete", "info", "login", "quit", "list"],
	"loginquit": ["yes", "no"],
	"delete": ["yes", "no"],
	"newpilot": ["photos", "edit", "enlist", "cancel"],
	"roster": ["info", "mtext", "medals", "close"],
}
const FOCUS0 := {"login": "login", "loginquit": "no", "delete": "no", "newpilot": "edit", "roster": "close"}

# Rozmiar okna i prostokąty gadżetów (kolejność jak w pliku układu) z pliku albo z DEFAULT.
static func _lay(name: String) -> Array:
	var d: Array = DEFAULT[name]
	var L := OaUi.layout(name)
	var w := float(d[0])
	var h := float(d[1])
	var g: Array = []
	for r in d[2]:
		g.append(Rect2(r[0], r[1], r[2], r[3]))
	if not L.is_empty() and L["kids"].size() == d[2].size():
		w = L["xywh"][2]
		h = L["xywh"][3]
		g.clear()
		for k in L["kids"]:
			g.append(Rect2(k["xywh"][0], k["xywh"][1], k["rw"] if k["rw"] > 0 else k["xywh"][2], k["xywh"][3]))
	return [OaUi.af_centered(1, w, h), w, h, g]
const PHOTOS := "User/Save/Photos/"
const PR := "Graphics/Frontend/PilotRoster/"
const Roster := preload("res://scripts/roster.gd")

var host: Control
var stack: Array = []          # [{kind, ...stan okna}]
var hit := {}                  # klucz → Rect2 (przyciski okna aktywnego) / słowniki list
var pressed := ""              # przycisk wciśnięty myszą (zdarzenie przy puszczeniu na nim — GadButton) [kod]

func _init(h: Control) -> void:
	host = h

func T(id: int, fb: String) -> String:
	return host.T(id, fb)

func is_open() -> bool:
	return not stack.is_empty()

func top() -> Dictionary:
	return stack[-1] if not stack.is_empty() else {}

# ------------------------------------------------------------------ otwieranie

# MmLogin(nazwa, pusta_lista_do_nowego): przy pustej liście i fladze — od razu MmNewPilot (0x40a9a5…0x40a9dd) [kod].
func open_login(auto_new: bool, select := "") -> void:
	host._scan_pilots()
	var w := {"kind": "login", "sel": -1, "first": 0}
	if host.pilots.is_empty() and auto_new:
		open_newpilot()
		return
	if not host.pilots.is_empty():
		w["sel"] = 0
		var want: String = select if select != "" else String(host.pilot)   # SelectFileByText(playername)
		if host.pilots.has(want):
			w["sel"] = host.pilots.find(want)
	_push(w)
	_login_photo(w)

func _login_photo(w: Dictionary) -> void:
	w["photo"] = "unknown"
	if w["sel"] >= 0 and w["sel"] < host.pilots.size():
		var R = Roster.new()
		if R.load_file("user://Rosters/%s.roster" % host.pilots[w["sel"]]):
			w["photo"] = R.get_string("PICT", "unknown")

func _push(w: Dictionary) -> void:
	w["focus"] = FOCUS0.get(w["kind"], "")
	stack.append(w)

func open_newpilot() -> void:
	var names := []
	for f in OaHouseLevel._game_files("User\\Save\\Photos", ".tga"):
		names.append(String(f).get_basename())
	if names.is_empty():
		for i in range(1, 13):
			names.append("pilot%02d" % i)
	# Etap 254 [kod + pomiar Wine]: MmNewPilot (0x40aed2…0x40aefb) nie ustawia trybu dołączania listy, więc ListImages
	# (AfEngine 0x100702b0) wstawia każde zdjęcie na początek (Attach 0x1007135c…0x1007138b) i woła Select(wpis, false)
	# — lista w odwrotnej kolejności wyliczania, zaznaczone ostatnie wyliczone = pierwsze na liście (w Wine: pilot09,
	# ostatni w kolejności archiwum). Wcześniej port: kolejność wyliczania i pilot01.
	names.reverse()
	_push({"kind": "newpilot", "photos": names, "sel": 0, "first": 0})
	host.edit.clear()
	host.edit.max_length = 15
	host.edit.visible = true
	host.edit.position = Vector2(-1000, -1000)
	host.edit.grab_focus()

func open_roster(name: String) -> void:
	var R = Roster.new()
	if name == "" or not R.load_file("user://Rosters/%s.roster" % name):
		open_login(true)
		return
	var med: Array = R.medals()
	# Medale w kolejności chunków MEDA, zaznaczony ostatnio utworzony (0x41005b: Select(ostatni GadImage)) [kod].
	# Etap 164: zrzut z Wine (pilot precell: medal_rookie, medal_1b) — skrzydła po lewej, zaznaczony medal_1b po prawej,
	# znacznik paska na końcu [pomiar]; wcześniej port odwracał listę (Attach 0x10071320 wstawia na początek tylko bez
	# flagi +0x8f — lista medali ma ją ustawioną: 0x40fead, dopisywanie na końcu [kod, Etap 254]).
	var list := med.duplicate()
	var w := {"kind": "roster", "name": name, "R": R, "medals": list, "sel": maxi(list.size() - 1, 0), "first": 0, "tfirst": 0}
	_roster_medal(w)
	_push(w)

func _roster_medal(w: Dictionary) -> void:
	w["mtext"] = []
	if w["medals"].is_empty():
		return
	var data := OaUi.read("Game/Missions/Medals/%s.txt" % w["medals"][w["sel"]])   # 0x41011d [kod]
	w["mtext"] = OaUi.wrap_words(OaUi.BitmapFont._latin1(data), 252.0)
	w["tfirst"] = 0

func open_quit() -> void:
	_push({"kind": "loginquit"})

func open_delete() -> void:
	var lw := top()
	if lw.get("sel", -1) < 0:
		return
	_push({"kind": "delete", "name": host.pilots[lw["sel"]]})

func close_top() -> void:
	var k: String = top().get("kind", "")
	stack.pop_back()
	if k == "newpilot":
		host.edit.visible = false
		host.edit.release_focus()
	pressed = ""

# ------------------------------------------------------------------ rysowanie

func draw() -> void:
	hit.clear()
	if not stack.is_empty():
		host.draw_rect(Rect2(0, 0, 640, 480), OaUi.cc_color(0x7f000000))
	for i in stack.size():
		_draw_win(stack[i], i == stack.size() - 1)
	_edit_focus()

# klawiatura do ukrytego pola tylko przy fokusie na polu nazwy
func _edit_focus() -> void:
	var w := top()
	var want: bool = w.get("kind", "") == "newpilot" and w.get("focus", "") == "edit"
	if want and not host.edit.has_focus():
		host.edit.grab_focus()
	elif not want and host.edit.has_focus():
		host.edit.release_focus()

func _btn(w: Dictionary, key: String, pos: Vector2, wd: float, label: String, act: bool) -> void:
	var r := Rect2(pos, Vector2(wd, 32))
	var push := act and pressed == key and r.has_point(host.mouse) and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	r = OaUi.af_button(host, pos, wd, label, push, act and w.get("focus", "") == key)
	if act:
		hit[key] = r

func _draw_win(w: Dictionary, act: bool) -> void:
	match w["kind"]:
		"login": _draw_login(w, act)
		"loginquit": _draw_quit(w, act)
		"delete": _draw_delete(w, act)
		"newpilot": _draw_newpilot(w, act)
		"roster": _draw_roster(w, act)

func _draw_login(w: Dictionary, act: bool) -> void:
	var L := _lay("MmLogin")
	var g: Array = L[3]
	var C := OaUi.af_window(host, L[0], L[1], L[2], 1, T(461, "Pilot login"), act)
	OaUi.af_framed_image(host, C + g[7].position, g[7].size.x, g[7].size.y, _photo(w["photo"]), false)
	# kolejność tworzenia: zdjęcie, New, Delete, Info, Login, Quit game, napis, lista (0x40a544…0x40a88b) [kod]
	_btn(w, "new", C + g[6].position, g[6].size.x, T(15, "New"), act)
	_btn(w, "delete", C + g[5].position, g[5].size.x, T(16, "Delete"), act)
	_btn(w, "info", C + g[4].position, g[4].size.x, T(17, "Info"), act)
	_btn(w, "login", C + g[3].position, g[3].size.x, T(18, "Login"), act)
	_btn(w, "quit", C + g[2].position, g[2].size.x, T(19, "Quit game"), act)
	OaUi.af_text(host, C + g[1].position, T(462, "Select pilot:"), act)
	var lb := OaUi.af_listbox(host, C + g[0].position, g[0].size.x, g[0].size.y, host.pilots, w["sel"], w["first"],
		act and w["focus"] == "list")
	if act:
		hit["list"] = lb

func _draw_quit(w: Dictionary, act: bool) -> void:
	var L := _lay("MmLoginQuit")
	var g: Array = L[3]
	var C := OaUi.af_window(host, L[0], L[1], L[2], 1, T(19, "Quit game"), act)
	var q := T(460, "Do you want to quit Airfix Dogfighter?")
	# napis wyśrodkowany po ustawieniu szerokości okna (0x40a3cd…0x40a3fb) [kod]
	OaUi.af_text(host, C + Vector2(floorf((L[1] - OaUi.af_text_width(q)) * 0.5), 10), q, act)
	_btn(w, "yes", C + g[1].position, g[1].size.x, T(11, "Yes"), act)
	_btn(w, "no", C + g[0].position, g[0].size.x, T(12, "No"), act)

# Okno bez układu: szerokość = napis + 20, wysokość 75, środek ekranu; „Czy na pewno?” wyśrodkowane w (·, 25);
# Tak w (w/2 − 44, 35), Nie w (w/2 − 2, 35), szerokość przycisków domyślna (0x409d70…0x40a048) [kod].
func _draw_delete(w: Dictionary, act: bool) -> void:
	var t1 := "%s %s." % [w["name"], T(457, "will be permanently deleted")]
	var ww := OaUi.af_text_width(t1) + 20
	var C := OaUi.af_window(host, OaUi.af_centered(1, ww, 75), ww, 75, 1, T(456, "Delete pilot"), act)
	OaUi.af_text(host, C + Vector2(10, 10), t1, act)
	var t2 := T(458, "Are you sure?")
	OaUi.af_text(host, C + Vector2(floorf((ww - OaUi.af_text_width(t2)) * 0.5), 25), t2, act)
	var yes := T(11, "Yes")
	var no := T(12, "No")
	_btn(w, "yes", C + Vector2(ww * 0.5 - 44, 35), OaUi.af_button_width(yes), yes, act)
	_btn(w, "no", C + Vector2(ww * 0.5 - 2, 35), OaUi.af_button_width(no), no, act)

func _draw_newpilot(w: Dictionary, act: bool) -> void:
	var L := _lay("MmNewPilot")
	var g: Array = L[3]
	var C := OaUi.af_window(host, L[0], L[1], L[2], 1, T(463, "Enlist pilot"), act)
	OaUi.af_text(host, C + g[5].position, T(464, "Select photo:"), act)
	var texs := []
	var sizes := []
	for n in w["photos"]:
		var t := _photo(n)
		texs.append(t)
		sizes.append(t.get_size() if t else Vector2(128, 128))   # wpis ListImages — rozmiar obrazu (GadImage +0x98 = 1: GetWidth / GetHeight tekstury → +0x60 / +0x64, 0x10070836…) [kod]
	var hl := OaUi.af_hlist(host, C + g[4].position, g[4].size.x, g[4].size.y, texs, sizes, w["sel"], w["first"], false,
		act and w["focus"] == "photos")
	OaUi.af_text(host, C + g[3].position, T(465, "Enter callsign:"), act)
	OaUi.af_textedit(host, C + g[2].position, g[2].size.x, host.edit.text, act and w["focus"] == "edit")
	_btn(w, "enlist", C + g[1].position, g[1].size.x, T(20, "Enlist"), act)
	_btn(w, "cancel", C + g[0].position, g[0].size.x, T(14, "Cancel"), act)
	if act:
		hit["photos"] = hl
		hit["edit"] = Rect2(C + g[2].position, Vector2(g[2].size.x, 10))

func _draw_roster(w: Dictionary, act: bool) -> void:
	var L := _lay("MmPilotRoster")
	var g: Array = L[3]
	var C := OaUi.af_window(host, L[0], L[1], L[2], 1, T(423, "Pilot roster"), act)
	var R = w["R"]
	OaUi.af_framed_image(host, C + g[5].position, g[5].size.x, g[5].size.y, _photo(R.get_string("PICT", "unknown")), false)
	var tb := OaUi.af_window(host, C + g[4].position, g[4].size.x, g[4].size.y, 2, "", true, 0x7f101010)
	# opis pilota (0x40f4ba…0x40fd22); kolory ¤3 / ¤4 / ¤5 — OaUi.CC_TEXT [pomiar, Etap 87]
	var hp: Array = host.pilots
	var keep: int = host.pilot_i
	if hp.has(w["name"]):
		host.pilot_i = hp.find(w["name"])
	host._draw_wrapped(OaUi.font("typewriter"), Rect2(tb, g[4].size), host.pilot_info_lines(R), 13.0)
	host.pilot_i = keep
	var mt := OaUi.af_textbox(host, C + g[3].position, g[3].size.x, g[3].size.y, w["mtext"], w["tfirst"], true,
		act and w["focus"] == "mtext")
	var texs := []
	var sizes := []
	for m in w["medals"]:
		texs.append(OaUi.tex(PR + String(m)))
		sizes.append(Vector2(45, 64))   # wpis medalu 45×64, obraz wyśrodkowany (0x40ffcd…0x410030) [kod]
	var hl := OaUi.af_hlist(host, C + g[1].position, g[1].size.x, g[1].size.y, texs, sizes, w["sel"], w["first"], true,
		act and w["focus"] == "medals")
	var big: Texture2D = null
	if not w["medals"].is_empty():
		big = OaUi.tex(PR + "large" + String(w["medals"][w["sel"]]))
	OaUi.af_framed_image(host, C + g[2].position, g[2].size.x, g[2].size.y, big, true)
	_btn(w, "close", C + g[0].position, g[0].size.x, T(10, "Close"), act)
	if act:
		hit["medals"] = hl
		hit["mtext"] = mt

var _photos := {}
func _photo(name: String) -> Texture2D:
	if _photos.has(name):
		return _photos[name]
	var t: Texture2D = host._photo(name)
	if t == null:
		t = OaUi.tex(PHOTOS + name)
	if t == null:
		t = OaUi.tex(PHOTOS + "unknown")   # SetImage(„unknown”) przy braku zdjęcia [kod]
	_photos[name] = t
	return t

# ------------------------------------------------------------------ zdarzenia

# Zwraca "" albo polecenie dla menu: "quit" (wyjście z gry), "closed" (stos pusty).
var drag := ""   # przeciąganie znacznika listy (GadVertiDragbar +0x84)

func _list_set(w: Dictionary, lb: Dictionary, i: int) -> void:
	var n: int = host.pilots.size()
	if n == 0:
		return
	i = clampi(i, 0, n - 1)
	var vis := maxi(1, int(lb.get("visible", 1)))
	if i < int(w["first"]):
		w["first"] = i
	elif i >= int(w["first"]) + vis:
		w["first"] = i - vis + 1
	if i != int(w["sel"]):
		w["sel"] = i
		_login_photo(w)

# kółko nad listą pilotów: GadListbox::Input zdarzenie 9 (0x10070fe0) [kod, Etap 124] — bez zaznaczenia pierwszy
# wpis, inaczej następny (w dół) / poprzedni (w górę)
func wheel(p: Vector2, d: int) -> void:
	var w := top()
	if w.is_empty() or w["kind"] != "login":
		return
	var lb: Dictionary = hit.get("list", {})
	if lb.has("area") and Rect2(lb["area"]).has_point(p):
		_list_set(w, lb, 0 if int(w["sel"]) < 0 else int(w["sel"]) + d)

func motion(p: Vector2) -> void:
	var w := top()
	if drag == "list" and not w.is_empty() and w["kind"] == "login":
		var lb: Dictionary = hit.get("list", {})
		if not lb.is_empty() and host.pilots.size() > 0:
			_list_set(w, lb, OaUi.dragbar_index(lb, p.y, host.pilots.size()))

func click(p: Vector2, down: bool) -> String:
	var w := top()
	if w.is_empty():
		return ""
	if not down:
		drag = ""
		var k := pressed
		pressed = ""
		# Etap 236 (R64): GadButton::Input (0x1006bd60) puszczenie LPM → SetState(0) → zdarzenie 2 bez sprawdzania położenia
		# kursora [kod]; w Wine przycisk wykonuje się także po puszczeniu poza nim [pomiar, oa_test_mcp 0.5.0 przeciagnij]
		if k != "" and hit.has(k):
			return action(k)
		return ""
	for k in hit:
		var r = hit[k]
		var rr: Rect2 = r if r is Rect2 else Rect2(r.get("area", Rect2()))
		if rr.has_point(p) or (r is Dictionary and _in_dict(r, p)):
			if ORDER.get(w["kind"], []).has(k):
				# klik ustawia fokus [kod: AfWindow::PreprocessInput 0x10074bb1…0x10074c75 — wciśnięcie myszy nad widocznym dzieckiem: ReqDeactivate bieżącego, ReqActivate dziecka (domyślnie 1, 0x10028f00) → +0x24 = dziecko]
				w["focus"] = k
			if r is Rect2 and k != "edit":
				pressed = k
				return ""
			break
	match w["kind"]:
		"login":
			var lb: Dictionary = hit.get("list", {})
			for row in lb.get("rows", []):
				if Rect2(row[1]).has_point(p):
					w["sel"] = row[0]
					_login_photo(w)            # zdarzenie 7 listy → zdjęcie (0x40aad4…) [kod]
					return ""
			# GadVertiDragbar (Etap 122) [kod]: strzałki ∓ krok, tor → przeciąganie; wartość ↔ wpis = indeks / (n − 1)
			# (SetSteps = liczba wpisów); lista zaznacza wpis round(w·(n − 1)) (Etap 123: 0x10071250 → Select) [kod]
			var n: int = host.pilots.size()
			if lb.has("up") and Rect2(lb["up"]).has_point(p):
				_list_set(w, lb, w["sel"] - 1 if w["sel"] >= 0 else 0)
			elif lb.has("down") and Rect2(lb["down"]).has_point(p):
				_list_set(w, lb, w["sel"] + 1)
			elif lb.has("track") and Rect2(lb["track"]).has_point(p) and n > 0:
				drag = "list"
				_list_set(w, lb, OaUi.dragbar_index(lb, p.y, n))
		"newpilot":
			_hlist_click(w, hit.get("photos", {}), p, w["photos"].size())
		"roster":
			if _hlist_click(w, hit.get("medals", {}), p, w["medals"].size()):
				_roster_medal(w)
			var mt: Dictionary = hit.get("mtext", {})
			if mt.has("up") and Rect2(mt["up"]).has_point(p):
				w["tfirst"] = maxi(0, w["tfirst"] - 1)
			elif mt.has("down") and Rect2(mt["down"]).has_point(p):
				w["tfirst"] = clampi(w["tfirst"] + 1, 0, maxi(0, w["mtext"].size() - int(mt["visible"])))
	return ""

func _in_dict(d: Dictionary, p: Vector2) -> bool:
	for k in ["up", "down", "left", "right"]:
		if d.has(k) and Rect2(d[k]).has_point(p):
			return true
	return false

func _hlist_click(w: Dictionary, hl: Dictionary, p: Vector2, n: int) -> bool:
	for row in hl.get("rows", []):
		if Rect2(row[1]).has_point(p):
			w["sel"] = row[0]
			return true
	if hl.has("left") and Rect2(hl["left"]).has_point(p):
		w["first"] = maxi(0, w["first"] - 1)
	elif hl.has("right") and Rect2(hl["right"]).has_point(p):
		w["first"] = clampi(w["first"] + 1, 0, maxi(0, n - int(hl["visible"])))
	return false

func action(k: String) -> String:
	var w := top()
	match w.get("kind", ""):
		"login":
			match k:
				"new":                         # Destroy + MmNewPilot (0x40ad37) [kod]
					close_top()
					open_newpilot()
				"delete": open_delete()
				"info":                        # sets playername, okno logowania zostaje (0x40abf3) [kod]
					if w["sel"] >= 0:
						host._select_pilot(host.pilots[w["sel"]])
						host._save_cfg()
						open_roster(host.pilots[w["sel"]])
				"login":                       # sets playername, Destroy (0x40aca7) [kod]
					if w["sel"] >= 0:
						host._select_pilot(host.pilots[w["sel"]])
						host._save_cfg()
						close_top()
				"quit": open_quit()
		"loginquit":
			if k == "yes":
				return "quit"
			close_top()
		"delete":
			if k == "yes":
				# oryginał: remove(user\rosters\%s) (0x40a127); port przemianowuje plik [projekt własny: bez utraty danych]
				var name: String = w["name"]
				var d := DirAccess.open("user://Rosters")
				if d:
					d.rename(name + ".roster", name + ".roster.usuniety")
				if host.pilot == name:
					host.pilot = ""
					host._save_cfg()
				close_top()
				host._scan_pilots()
				var lw := top()
				if lw.get("kind", "") == "login":
					lw["sel"] = 0 if not host.pilots.is_empty() else -1
					lw["first"] = 0
					lw["photo"] = "unknown"   # ClearList, ListFiles, zdjęcie „unknown” (0x40a12d…0x40a17b) [kod]
			else:
				close_top()
		"newpilot":
			if k == "enlist":
				return enlist()
			if k == "cancel":                  # Destroy + MmLogin(0, 0) (0x40b1f5) [kod]
				close_top()
				open_login(false)
		"roster":
			if k == "close":
				close_top()
	return "closed" if stack.is_empty() else ""

# Enlist (0x40b22d…0x40b397) [kod]: nazwa bez spacji na początku, pusta albo istniejący plik — nic; zapis NAME,
# PICT (zaznaczone zdjęcie), medal „medal_rookie”; MmLogin z nowym pilotem zaznaczonym.
func enlist() -> String:
	var w := top()
	var name: String = host.edit.text.lstrip(" ")
	if name == "" or not name.is_valid_filename() or host.pilots.has(name):
		return ""
	var pict: String = w["photos"][w["sel"]] if w["sel"] >= 0 and w["sel"] < w["photos"].size() else "unknown"
	if not host._create_pilot(name, pict):
		return ""
	close_top()
	open_login(true, name)
	return ""

func key(e: InputEventKey) -> bool:
	var w := top()
	if w.is_empty():
		return false
	var k := e.keycode
	var f: String = w.get("focus", "")
	var order: Array = ORDER.get(w["kind"], [])
	if k == KEY_TAB:                           # następny gadżet, Shift — poprzedni [pomiar: Wine, MmNewPilot, Etap 257]
		var i := order.find(f)
		var n := order.size()
		w["focus"] = order[(i + (n - 1 if e.shift_pressed else 1)) % n] if i >= 0 else order[0]
		return true
	if k in [KEY_ENTER, KEY_KP_ENTER]:
		if w["kind"] == "newpilot" and f == "edit":
			# Enter w polu: GadTextEdit::Input (0x10073565) wysyła zdarzenie 0xa, a WindowEvent MmNewPilot (0x40b1d0)
			# obsługuje tylko typ 2 (przyciski Zaciągnij / Anuluj) — Enter w polu nic nie robi [kod, Etap 257;
			# wcześniej port zaciągał]
			pass
		elif f in ["new", "delete", "info", "login", "quit", "yes", "no", "enlist", "cancel", "close"]:
			return _ret(action(f))
		return true
	match f:
		"list":
			if k == KEY_UP and w["sel"] > 0:
				w["sel"] -= 1
				_login_photo(w)
			elif k == KEY_DOWN and w["sel"] < host.pilots.size() - 1:
				w["sel"] += 1
				_login_photo(w)
		"photos":
			if k == KEY_LEFT: w["sel"] = maxi(0, w["sel"] - 1); w["first"] = w["sel"]
			elif k == KEY_RIGHT: w["sel"] = mini(w["photos"].size() - 1, w["sel"] + 1); w["first"] = w["sel"]
		"medals":
			if k in [KEY_LEFT, KEY_RIGHT]:
				var n: int = w["medals"].size()
				var ns: int = clampi(w["sel"] + (1 if k == KEY_RIGHT else -1), 0, maxi(0, n - 1))
				if ns != w["sel"]:
					w["sel"] = ns
					_roster_medal(w)
		"mtext":
			if k == KEY_UP: w["tfirst"] = maxi(0, w["tfirst"] - 1)
			elif k == KEY_DOWN: w["tfirst"] = mini(maxi(0, w["mtext"].size() - 1), w["tfirst"] + 1)
	return true   # Esc i inne klawisze — bez działania (MmLogin w oryginale) [pomiar]

var quit_requested := false
func _ret(r: String) -> bool:
	if r == "quit":
		quit_requested = true
	return true


# --- test samodzielny (OA_PL_TEST=quit): pełny przepływ na pilocie testowym, sprzątanie na końcu ---
func _frame() -> void:
	host.queue_redraw()
	await host.get_tree().process_frame
	await host.get_tree().process_frame

func _press(k: String) -> String:
	if not hit.has(k):
		return "?brak " + k
	var c: Vector2 = Rect2(hit[k]).get_center()
	click(c, true)
	return click(c, false)

func self_test() -> Array:
	var res := []
	var ok := func(n: String, c: bool) -> void: res.append(("OK   " if c else "FAIL ") + n)
	var NM := "OaTest%d" % (Time.get_ticks_msec() % 100000)
	stack.clear()
	open_login(false)
	await _frame()
	ok.call("login: okno i 5 przycisków", top().get("kind", "") == "login" and hit.has("new") and hit.has("quit") and hit.has("info"))
	var tab := InputEventKey.new(); tab.keycode = KEY_TAB; tab.pressed = true
	var esc := InputEventKey.new(); esc.keycode = KEY_ESCAPE; esc.pressed = true
	ok.call("fokus początkowy: Logowanie", top()["focus"] == "login")
	key(tab); var f1: String = top()["focus"]; key(tab); var f2: String = top()["focus"]; key(tab); var f3: String = top()["focus"]
	ok.call("Tab: Wyjście z gry → lista → Nowy (jak w oryginale)", f1 == "quit" and f2 == "list" and f3 == "new")
	key(esc)
	ok.call("Esc w MmLogin bez działania", stack.size() == 1 and top()["kind"] == "login")
	ok.call("okno na środku: (150, 91) przy układzie Polski 315×250", OaUi.layout("MmLogin").is_empty() or
		_lay("MmLogin")[0] == OaUi.af_centered(1, _lay("MmLogin")[1], _lay("MmLogin")[2]))
	_press("new")
	await _frame()
	ok.call("Nowy → MmNewPilot (login zamknięty)", stack.size() == 1 and top()["kind"] == "newpilot")
	var enum_ph: Array = OaHouseLevel._game_files("User\\Save\\Photos", ".tga")
	ok.call("zdjęcia od końca wyliczania, zaznaczone pierwsze (ListImages, Etap 254)", enum_ph.is_empty()
		or (top()["sel"] == 0 and String(top()["photos"][0]) == String(enum_ph[-1]).get_basename()))
	var hl: Dictionary = hit.get("photos", {})
	ok.call("lista zdjęć: 1 widoczne zdjęcie 128 px", int(hl.get("visible", 0)) == 1)
	_hlist_click(top(), hl, Rect2(hl["right"]).get_center(), top()["photos"].size())
	await _frame()
	hl = hit.get("photos", {})
	_hlist_click(top(), hl, Rect2(hl["rows"][0][1]).get_center(), top()["photos"].size())
	var want_pict: String = top()["photos"][top()["sel"]]
	ok.call("strzałka i klik wybierają drugie zdjęcie", top()["sel"] == 1)
	host.edit.text = "   "
	enlist()
	ok.call("pusta nazwa — bez zmian", top()["kind"] == "newpilot")
	host.edit.text = "  " + NM
	await _frame()
	_press("enlist")
	await _frame()
	ok.call("Zaciągnij → MmLogin z nowym pilotem", top().get("kind", "") == "login" and host.pilots[top()["sel"]] == NM)
	var R = Roster.new()
	ok.call("roster: NAME, PICT, medal_rookie", R.load_file("user://Rosters/%s.roster" % NM) and R.get_string("NAME") == NM
		and R.get_string("PICT") == want_pict and R.medals().has("medal_rookie"))
	ok.call("zdjęcie w loginie", top()["photo"] == want_pict)
	# GadVertiDragbar (Etap 122): tor — przeciąganie, strzałki ∓ krok
	var keep_sel: int = top()["sel"]
	var keep_pilots: Array = host.pilots.duplicate()
	while host.pilots.size() < 4:
		host.pilots.append("__oa_dragbar_%d" % host.pilots.size())   # tylko na czas sprawdzenia, bez plików
	await _frame()
	var lbt: Dictionary = hit.get("list", {})
	var np: int = host.pilots.size()
	if lbt.has("track") and np >= 2:
		var tr: Rect2 = lbt["track"]
		click(Vector2(tr.get_center().x, tr.position.y + 1), true)
		var s_top: int = top()["sel"]
		motion(Vector2(tr.get_center().x, tr.end.y - 1))
		var s_bot: int = top()["sel"]
		var dragging := drag == "list"
		click(Vector2(tr.get_center().x, tr.end.y - 1), false)
		motion(Vector2(tr.get_center().x, tr.position.y + 1))
		var s_after: int = top()["sel"]
		click(Rect2(lbt["up"]).get_center(), true); click(Rect2(lbt["up"]).get_center(), false)
		var s_up: int = top()["sel"]
		ok.call("pasek listy: tor 0 → przeciągnięcie %d, puszczenie kończy, strzałka w górę %d" % [s_bot, s_up],
			s_top == 0 and s_bot == np - 1 and dragging and drag == "" and s_after == np - 1 and s_up == np - 2)
		# kółko (Etap 124): w dół → następny, w górę → poprzedni
		_list_set(top(), lbt, 1)
		wheel(Rect2(lbt["area"]).get_center(), 1)
		var s_wd: int = top()["sel"]
		wheel(Rect2(lbt["area"]).get_center(), -1)
		wheel(Rect2(lbt["area"]).get_center(), -1)
		wheel(Rect2(lbt["area"]).get_center(), -1)
		ok.call("kółko nad listą: w dół %d, trzy razy w górę %d" % [s_wd, top()["sel"]], s_wd == 2 and top()["sel"] == 0)
	else:
		ok.call("pasek listy: brak toru (track)", false)
	host.pilots = keep_pilots
	top()["sel"] = keep_sel
	top()["first"] = 0
	_login_photo(top())
	await _frame()
	_press("info")
	await _frame()
	ok.call("Informacje → MmPilotRoster nad loginem", stack.size() == 2 and top()["kind"] == "roster" and host.pilot == NM)
	ok.call("medal i opis", top()["medals"] == ["medal_rookie"] and not top()["mtext"].is_empty())
	_press("close")
	await _frame()
	ok.call("Zamknij → login", stack.size() == 1 and top()["kind"] == "login")
	# Etap 236 (R64): wciśnięcie na „Skasuj” i puszczenie poza przyciskiem też go wykonuje (GadButton 0x1006bd60) [kod + pomiar]
	click(Rect2(hit["delete"]).get_center(), true)
	click(Vector2(2, 2), false)
	await _frame()
	ok.call("Skasuj (puszczenie poza przyciskiem, R64) → pytanie", top()["kind"] == "delete" and top()["name"] == NM)
	_press("no")
	await _frame()
	ok.call("Nie → login, plik jest", top()["kind"] == "login" and FileAccess.file_exists("user://Rosters/%s.roster" % NM))
	top()["sel"] = host.pilots.find(NM)
	_press("delete")
	await _frame()
	_press("yes")
	await _frame()
	ok.call("Tak → plik przemianowany, pilot odznaczony", not FileAccess.file_exists("user://Rosters/%s.roster" % NM)
		and FileAccess.file_exists("user://Rosters/%s.roster.usuniety" % NM) and host.pilot != NM and not host.pilots.has(NM))
	DirAccess.remove_absolute("user://Rosters/%s.roster.usuniety" % NM)
	_press("quit")
	await _frame()
	ok.call("Wyjście z gry → pytanie", top()["kind"] == "loginquit")
	ok.call("Nie → login", _press("no") == "" and top()["kind"] == "login")
	await _frame()
	_press("quit")
	await _frame()
	ok.call("Tak → wyjście", _press("yes") == "quit")
	stack.clear()
	return res
