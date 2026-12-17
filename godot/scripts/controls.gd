# Sterowanie (Etap 55, z kodu — Etap 88): klawisze, przyciski i joystick jak w Dogfighter.exe.
# - Wiązania przy starcie (0x4110b1…0x4110bd) [kod]: NfMain::LoadUser wczytuje user.ini; gdy pliku nie ma —
#   „controls_default” (0x4125d0) z tabelą DEFAULT_BINDS niżej. Port: user://user.ini (zapis portu, plików gry nie
#   zmieniamy), inaczej user.ini z katalogu gry, inaczej DEFAULT_BINDS. Zmienne „sets …” czytane z obu plików.
#   Plik user.ini z instalacji to zapis gracza (lista serwerów, playername), nie konfiguracja domyślna — readme wersji
#   demo opisuje właśnie DEFAULT_BINDS (D/C gaz, Z broń dodatkowa, KP0 następna broń, LShift tył, P pauza) (R9).
# - Mysz w locie: w pętli wejścia gry (0x411c8b, tablica 0x41221c) zdarzenia ruchu myszy (7/8) trafiają tylko do
#   okien interfejsu — w locie działają wyłącznie przyciski (Etap 253) [kod]: zdarzenie 5 (wciśnięcie) / 6 (puszczenie)
#   → polecenie z tablicy NfMain+0x554 (wskaźnik gry +0x68) o indeksie = numer przycisku DirectInput (0 lewy,
#   1 prawy, 2 środkowy), wykonane jak klawisz (0x412380(cmd, 1/0)): „+polecenie” trzymane, inne przy wciśnięciu.
#   Wiązania w user.ini: „bind mbuttonN …”, N = 0…9 (0x4127ec: atoi z nazwy po 7 znakach, poza 0…9 pomijane),
#   zapis 0x412cc6. Port: przycisk Godot = N + 1. „mouseview” / „mouseinvert” (polecenia 0x10 / 0x11, obsługa
#   0x4136b3 / 0x4136f8, this = gra+0x18) zapisują bajty gra+0x38 / +0x39; domyślnie 1 (0x41277a), zapis do user.ini
#   0x412e33 / 0x412e5f — innych odczytów w exe nie ma (OQ 59 ✅). Sterowanie samolotem myszą to opcja portu
#   (domyślnie wyłączona) [projekt własny].
# - Joystick (DirectInput, 0x414e8d…0x415080: zakres osi 0…10000, martwa strefa 1 %, nasycenie 100 %) [kod]:
#   wartość v = (oś − 5000)·255/5000 (oś Y odwrócona: (5000 − Y)·255/5000), przepustnica — suwak albo oś Z
#   (0x4152df…0x4153bf). Zdarzenia (0x412077…0x4121ee): |v| < 20 → 0; wysyłane przy zmianie ≥ 10;
#   oś X → przechylenie (zdarzenie 0x65) = znak(v)·min(32, v²/200); oś Y → drążek (0x5f) = znak(v)·min(32, v²/150);
#   przepustnica → zdarzenie 0x63 = 255 − (v + 255)/2 (wartość bezwzględna, +0x444 = wartość/255). Klawisze dają
#   ±32 (0x413888…), więc pełne wychylenie joysticka = klawisz; drążek do przodu (v > 0) = „+pitchup” [kod].
extends RefCounted
class_name Controls

const USER_INI := "user://user.ini"
const DEFAULT_BINDS := {   # „controls_default” (0x4125d0): kody klawiszy DirectInput → nazwy z tabeli 0x4156e0 [kod]
	"p": "pause_toggle", "F1": "togglecamera", "LShift": "+camera_rear", "Tab": "status", "F2": "msgwin",
	"F12": "screenshot", "Up": "+pitchup", "Down": "+pitchdown", "Left": "+bankleft", "Right": "+bankright",
	"d": "+thrustinc", "c": "+thrustdec", "KP0": "use next", "1": "use cannon", "2": "use rocket", "3": "use bomb",
	"4": "use teslacoil", "5": "use particlebeam", "6": "use missile", "7": "use paramine", "8": "use abomb",
	"Space": "+primattack", "z": "+secattack",
	"jbutton1": "+primattack", "jbutton2": "+secattack", "jbutton3": "use next", "jbutton4": "+camera_rear",
	"jbutton5": "togglecamera",
}

# Tabela klawiszy Dogfighter.exe 0x442e90 (106 wpisów po 12 B: kod DIK, nazwa z user.ini, numer tekstu nazwy
# wyświetlanej — 0 = sama nazwa; 0x4156e0 / 0x415750) [kod, Etap 223]. Kolejność = kolejność wypełniania wierszy
# okna Opcje (0x40e7b0).
const KEY_TABLE := [
	["Escape", 544], ["1", 0], ["2", 0], ["3", 0], ["4", 0], ["5", 0], ["6", 0], ["7", 0], ["8", 0], ["9", 0], ["0", 0],
	["-", 0], ["=", 0], ["Backspace", 545], ["Tab", 546], ["q", 0], ["w", 0], ["e", 0], ["r", 0], ["t", 0], ["y", 0],
	["u", 0], ["i", 0], ["o", 0], ["p", 0], ["[", 0], ["]", 0], ["Return", 547], ["LCtrl", 548], ["a", 0], ["s", 0],
	["d", 0], ["f", 0], ["g", 0], ["h", 0], ["j", 0], ["k", 0], ["l", 0], [":", 0], ["´", 0], ["§", 0], ["LShift", 550],
	["\\", 0], ["z", 0], ["x", 0], ["c", 0], ["v", 0], ["b", 0], ["n", 0], ["m", 0], [",", 0], [".", 0], ["/", 0],
	["RShift", 551], ["KP*", 598], ["LAlt", 555], ["Space", 557], ["Caps", 0], ["F1", 569], ["F2", 570], ["F3", 571],
	["F4", 572], ["F5", 573], ["F6", 574], ["F7", 575], ["F8", 576], ["F9", 577], ["F10", 578], ["NumLock", 554],
	["Scroll Lock", 553], ["KP7", 591], ["KP8", 592], ["KP9", 593], ["KP-", 595], ["KP4", 588], ["KP5", 589],
	["KP6", 590], ["KP+", 596], ["KP1", 585], ["KP2", 586], ["KP3", 587], ["KP0", 584], ["KP,", 594], ["F11", 579],
	["F12", 580], ["F13", 581], ["F14", 582], ["F15", 583], ["Enter", 552], ["RCtrl", 549], ["KP/", 597],
	["SysReq", 558], ["RAlt", 556], ["Home", 559], ["Up", 560], ["PgUp", 565], ["Left", 561], ["Right", 562],
	["End", 564], ["Down", 563], ["PgDn", 566], ["Insert", 567], ["Delete", 568], ["LWin", 0], ["RWin", 0], ["App", 0]
]

static var binds := {}            # nazwa klawisza (małe litery) → polecenie
static var vars := {}             # zmienne konsoli z wierszy „sets <nazwa> "<wartość>"” (playerskin, playersticker1…, Etap 75)
static var mouse_invert := true
static var mouse_view := true
static var mouse_flight := false
static var heli_drone := true      # Etap 303 (E10, pkt 20): śmigłowiec gracza sterowany jak dron [rozszerzenie]
static var drone_mode2 := true     # tryb 2 (lewa gałka: wznoszenie + obrót); false — tryb 1 (zamiana gałek)
static var mouse_sens := 0.012
static var joystick := true
# Etap 281 (E4) [rozszerzenie]: profil urządzenia (auto — pad rozpoznany przez bazę SDL Godota → układ pada, inaczej
# joystick jak w oryginale), przypisanie i odwrócenie osi, martwa strefa (v 0…255; 20 = oryginał 0x41207b), mysz:
# przechwytywanie kursora w locie i martwa strefa „drążka” myszy
const PAD_PROFILES := ["auto", "joystick", "pad"]
const JOY_DEADS := [0, 10, 20, 30, 50]
const MOUSE_SENS := [0.006, 0.009, 0.012, 0.018, 0.024]
static var pad_profile := "auto"
static var axis_roll := -1        # −1 = z profilu (0)
static var axis_pitch := -1       # −1 = z profilu (1)
static var axis_throttle := -1    # −1 = z profilu (joystick: oś 2 bezwzględnie, pad: spusty), −2 = brak
static var axis_yaw := -1         # Etap 312: oś obrotu śmigłowca (−1 = wykryta: pierwsza ruszona oś poza drążkiem i gazem)
static var inv_yaw := false
static var _rest := {}             # położenie osi przy pierwszym odczycie (spoczynek)
static var _yaw_learned := -1
static var inv_roll := false
static var inv_pitch := false
static var inv_throttle := false
static var joy_dead := 20
static var mouse_capture := true
static var mouse_dead := 0.05
static var _loaded := false
static var _mouse_acc := Vector2.ZERO

static func load_all(game_dir: String) -> void:
	binds.clear()
	vars.clear()
	var files := []
	if game_dir != "":
		files.append(game_dir.path_join("user.ini"))
	files.append(USER_INI)
	for path in files:            # zmienne z obu plików (port nadpisuje)
		var save := binds.duplicate()
		_parse(path)
		binds = save
	# wiązania z jednego pliku: user://user.ini → user.ini gry → controls_default [kod: 0x4110b1…0x4110bd]
	var src := ""
	for path in [USER_INI, game_dir.path_join("user.ini") if game_dir != "" else ""]:
		if path != "" and FileAccess.file_exists(path):
			src = path
			break
	if src != "":
		var keep := vars.duplicate()
		_parse(src)
		vars = keep
	if binds.is_empty():
		for k in DEFAULT_BINDS:
			binds[String(k).to_lower()] = DEFAULT_BINDS[k]
	var cfg := ConfigFile.new()
	if cfg.load("user://openairfix.cfg") == OK:
		mouse_flight = bool(cfg.get_value("sterowanie", "mysz_w_locie", mouse_flight))
		mouse_sens = float(cfg.get_value("sterowanie", "czulosc_myszy", mouse_sens))
		pad_profile = String(cfg.get_value("sterowanie", "profil", pad_profile))
		heli_drone = bool(cfg.get_value("sterowanie", "smiglowiec_dron", heli_drone))
		drone_mode2 = bool(cfg.get_value("sterowanie", "dron_tryb2", drone_mode2))
		axis_roll = int(cfg.get_value("sterowanie", "os_przechylenie", axis_roll))
		axis_pitch = int(cfg.get_value("sterowanie", "os_wysokosc", axis_pitch))
		axis_throttle = int(cfg.get_value("sterowanie", "os_gaz", axis_throttle))
		inv_roll = bool(cfg.get_value("sterowanie", "odwroc_przechylenie", inv_roll))
		inv_pitch = bool(cfg.get_value("sterowanie", "odwroc_wysokosc", inv_pitch))
		inv_throttle = bool(cfg.get_value("sterowanie", "odwroc_gaz", inv_throttle))
		joy_dead = int(cfg.get_value("sterowanie", "martwa_strefa", joy_dead))
		axis_yaw = int(cfg.get_value("sterowanie", "os_obrotu", axis_yaw))
		inv_yaw = bool(cfg.get_value("sterowanie", "odwroc_obrot", inv_yaw))
		mouse_capture = bool(cfg.get_value("sterowanie", "przechwyc_mysz", mouse_capture))
	_loaded = true
	for j in Input.get_connected_joypads():   # diagnostyka: które urządzenie Godot widzi jako joystick (Etap 262c)
		print("sterowanie: joystick %d „%s” (%s), użycie: %s" % [j, Input.get_joy_name(j), Input.get_joy_guid(j),
			"tak" if joystick and j == 0 else "nie"])
	OaDisplay.apply_gamma(Engine.get_main_loop() as SceneTree)   # Etap 139: screen_gamma z user.ini

static func default_binds() -> Dictionary:
	var d := {}
	for k in DEFAULT_BINDS:
		d[String(k).to_lower()] = DEFAULT_BINDS[k]
	return d

static func _parse(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	while not f.eof_reached():
		var l := f.get_line().strip_edges()
		if l.begins_with("bind "):
			var rest := l.substr(5).strip_edges()
			var key := rest.get_slice(" ", 0)
			var cmd := rest.substr(key.length()).strip_edges().trim_prefix("\"").trim_suffix("\"")
			binds[key.to_lower()] = cmd
		elif l.begins_with("MouseInvert"):
			mouse_invert = l.to_lower().ends_with("true")
		elif l.begins_with("MouseView"):
			mouse_view = l.to_lower().ends_with("true")
		elif l.begins_with("sets option_joystick"):
			joystick = l.to_lower().contains("true")
		if l.begins_with("sets ") or l.begins_with("set "):
			var rest2 := l.substr(l.find(" ") + 1).strip_edges()
			var vn := rest2.get_slice(" ", 0)
			vars[vn.to_lower()] = rest2.substr(vn.length()).strip_edges().trim_prefix("\"").trim_suffix("\"")

static func save() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://openairfix.cfg")
	cfg.set_value("sterowanie", "mysz_w_locie", mouse_flight)
	cfg.set_value("sterowanie", "czulosc_myszy", mouse_sens)
	cfg.set_value("sterowanie", "profil", pad_profile)
	cfg.set_value("sterowanie", "smiglowiec_dron", heli_drone)
	cfg.set_value("sterowanie", "dron_tryb2", drone_mode2)
	cfg.set_value("sterowanie", "os_przechylenie", axis_roll)
	cfg.set_value("sterowanie", "os_wysokosc", axis_pitch)
	cfg.set_value("sterowanie", "os_gaz", axis_throttle)
	cfg.set_value("sterowanie", "odwroc_przechylenie", inv_roll)
	cfg.set_value("sterowanie", "odwroc_wysokosc", inv_pitch)
	cfg.set_value("sterowanie", "odwroc_gaz", inv_throttle)
	cfg.set_value("sterowanie", "martwa_strefa", joy_dead)
	cfg.set_value("sterowanie", "os_obrotu", axis_yaw)
	cfg.set_value("sterowanie", "odwroc_obrot", inv_yaw)
	cfg.set_value("sterowanie", "przechwyc_mysz", mouse_capture)
	cfg.save("user://openairfix.cfg")
	set_bind("", "")   # MouseInvert w user://user.ini

# Etap 281 (E4): układ pada (Xbox / PlayStation itp. z bazy SDL) — przy profilu „auto” tylko dla rozpoznanego urządzenia
static func pad_mode() -> bool:
	if not _loaded:
		load_all("")
	if pad_profile == "pad":
		return true
	if pad_profile == "joystick" or not joystick or Input.get_connected_joypads().size() == 0:
		return false
	return Input.is_joy_known(0)

# podgląd osi dla ekranu „Sterowanie…” (bez stanu zdarzeń 0x5f / 0x63): x / y −1…1 po martwej strefie, z gaz 0…1
# (oś bezwzględna) albo −1…1 (spusty pada), NAN — brak osi gazu [rozszerzenie]
static func preview() -> Vector3:
	if not joystick or Input.get_connected_joypads().size() == 0:
		return Vector3(0, 0, NAN)
	var dz := func(raw: float) -> float:
		return 0.0 if absf(raw * 255.0) < joy_dead else raw
	var ar := axis_roll if axis_roll >= 0 else JOY_AXIS_LEFT_X
	var ap := axis_pitch if axis_pitch >= 0 else JOY_AXIS_LEFT_Y
	var z := NAN
	if axis_throttle == -1 and pad_mode():
		z = Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	elif axis_throttle != -2:
		var at := axis_throttle if axis_throttle >= 0 else JOY_AXIS_RIGHT_X
		z = absf(Input.get_joy_axis(0, at))
	return Vector3(dz.call(Input.get_joy_axis(0, ar) * (-1.0 if inv_roll else 1.0)),
		dz.call(Input.get_joy_axis(0, ap) * (-1.0 if inv_pitch else 1.0)), z)

static func axis_label(a: int) -> String:
	return "profil" if a == -1 else ("brak" if a == -2 else "oś %d" % a)

static func device_name() -> String:
	if Input.get_connected_joypads().size() == 0:
		return "brak"
	return Input.get_joy_name(0)

static func set_bind(key: String, cmd: String) -> void:
	if key != "":
		binds[key.to_lower()] = cmd
	var lines := PackedStringArray()
	for k in binds:
		lines.append("bind %s \"%s\"" % [k, binds[k]])
	for k in vars:
		lines.append("sets %s \"%s\"" % [k, vars[k]])
	lines.append("MouseInvert %s" % ("true" if mouse_invert else "false"))
	lines.append("MouseView %s" % ("true" if mouse_view else "false"))
	var f := FileAccess.open(USER_INI, FileAccess.WRITE)
	f.store_string("\n".join(lines) + "\n")

static func get_var(name: String, def := "") -> String:
	return String(vars.get(name.to_lower(), def))

# zapis zmiennej do user://user.ini (jak set_bind — wszystkie wiązania i zmienne) [projekt własny: oryginał
# zapisuje user.ini przy wyjściu z gry]
static func set_var(name: String, value: String) -> void:
	vars[name.to_lower()] = value
	set_bind("", "")

# nazwa klawisza z user.ini → kod Godota
static func keycode(name: String) -> int:
	match name.to_lower():
		"lctrl", "rctrl", "ctrl": return KEY_CTRL
		"lshift", "rshift", "shift": return KEY_SHIFT
		"lalt", "ralt", "alt": return KEY_ALT
		"enter", "return": return KEY_ENTER
		"esc", "escape": return KEY_ESCAPE
		"kp0": return KEY_KP_0
		"kp1": return KEY_KP_1
		"kp2": return KEY_KP_2
		"kp3": return KEY_KP_3
		"kp4": return KEY_KP_4
		"kp5": return KEY_KP_5
		"kp6": return KEY_KP_6
		"kp7": return KEY_KP_7
		"kp8": return KEY_KP_8
		"kp9": return KEY_KP_9
		"kp+": return KEY_KP_ADD
		"kp-": return KEY_KP_SUBTRACT
		"kp*": return KEY_KP_MULTIPLY
		"kp/": return KEY_KP_DIVIDE
		"kp,": return KEY_KP_PERIOD
		"sysrq", "printscreen": return KEY_PRINT
	return OS.find_keycode_from_string(name.capitalize() if name.length() > 1 else name.to_upper())

static func keys_for(cmd: String) -> Array:
	var out := []
	for k in binds:
		if binds[k] == cmd:
			out.append(k)
	return out

# Etap 273 (R117): polecenie „keyboard_reset” (Dogfighter.exe, id 0xf, obsługa 0x41360c) [kod] — dla wszystkich wiązań
# klawiszy (+0x4c, 256), przycisków myszy (+0x50, 9) i joysticka wysyła „puszczenie” (0x412380(wiązanie, 0)). Wejście gry
# przychodzi zdarzeniami DirectInput, więc trzymany klawisz nie wysyła ponownego wciśnięcia — polecenie zostaje wyłączone,
# aż klawisz zostanie puszczony i wciśnięty. Woła je „status” (0x4131fa, przed oknem ImInfo) i Esc przed „menu”
# (0x411d4c). Port czyta stan klawiszy na bieżąco, więc trzymane w chwili resetu są pomijane do puszczenia.
static var _reset_keys := {}

static func keyboard_reset() -> void:
	_reset_keys.clear()
	for k in binds:
		if _bind_down(k):
			_reset_keys[k] = true

static func _bind_down(k: String) -> bool:
	if k.begins_with("jbutton"):
		return joystick and Input.get_connected_joypads().size() > 0 and Input.is_joy_button_pressed(0, int(k.substr(7)) - 1)
	if _mouse_button(k) > 0:
		return Input.is_mouse_button_pressed(_mouse_button(k))
	var kc := keycode(k)
	return kc != 0 and Input.is_key_pressed(kc)

# co klatkę: puszczone klawisze wracają do działania
static func reset_tick() -> void:
	for k in _reset_keys.keys():
		if not _bind_down(k):
			_reset_keys.erase(k)

# Stan polecenia „+…” (przytrzymanie): klawisz albo przycisk joysticka.
static func held(cmd: String) -> bool:
	if not _loaded:
		load_all("")
	for k in binds:
		if binds[k] != cmd or _reset_keys.has(k):
			continue
		if k.begins_with("jbutton"):
			if joystick and Input.get_connected_joypads().size() > 0 and Input.is_joy_button_pressed(0, int(k.substr(7)) - 1):
				return true
		elif _mouse_button(k) > 0:
			if Input.is_mouse_button_pressed(_mouse_button(k)):
				return true
		else:
			var kc := keycode(k)
			if kc != 0 and Input.is_key_pressed(kc):
				return true
	return false

# Polecenie wywołane wciśnięciem (nie przytrzymaniem) dla zdarzenia klawisza / przycisku.
static func command_for_event(e: InputEvent) -> String:
	if not _loaded:
		load_all("")
	if e is InputEventKey:
		for k in binds:
			if not k.begins_with("jbutton") and _mouse_button(k) == 0 and keycode(k) == e.keycode:
				return binds[k]
	elif e is InputEventMouseButton:
		# zdarzenie 5 → tablica wiązań myszy NfMain+0x554, indeks = przycisk DirectInput (0x411e9e) [kod]
		return binds.get("mbutton%d" % (e.button_index - 1), "") if e.button_index >= 1 and e.button_index <= 10 else ""
	elif e is InputEventJoypadButton and joystick:
		var key := "jbutton%d" % (e.button_index + 1)
		return binds.get(key, "+primattack" if e.button_index == 0 else "")
	return ""

# Nazwa wiązania przycisku myszy → numer przycisku Godot (0 = to nie przycisk myszy). Gra: „mbuttonN”, N = 0…9
# (0x4127ec) [kod]; „mouseN” (N = numer Godot) — dawny zapis portu sprzed Etapu 253, czytany dla zgodności.
static func _mouse_button(k: String) -> int:
	if k.begins_with("mbutton") and k.length() > 7 and k.substr(7).is_valid_int():
		var n := int(k.substr(7))
		return n + 1 if n >= 0 and n <= 9 else 0
	if k.begins_with("mouse") and k.length() > 5 and k.substr(5).is_valid_int():
		return int(k.substr(5))
	return 0

static func add_mouse_motion(rel: Vector2) -> void:
	_mouse_acc += rel

# Osie w jednostkach portu (klawisz = ±1): [przechylenie, ster wysokości (dodatni = nos w dół, jak elev
# w mission_game), zmiana gazu z myszy]. Joystick według kodu (nagłówek pliku).
static var _joy_last := {}     # oś → ostatnia wysłana wartość v (zdarzenie tylko przy zmianie ≥ 10) [kod]
static var _joy_event := {}    # oś → wartość ostatniego zdarzenia

static func _joy_v(axis: String, raw: float) -> int:
	# raw: oś Godota −1…1 → v = (oś DirectInput − 5000)·255/5000, oś DI = (raw + 1)·5000
	var v := int(raw * 255.0)
	if absi(v) < joy_dead:
		v = 0                                  # martwa strefa (0x41207b…0x412089: 20) [kod]; Etap 281: do wyboru [rozszerzenie]
	return v

static func _joy_changed(axis: String, v: int) -> bool:
	# Ostatnie wartości osi w oryginale to zmienne globalne w .data, zerowane przy starcie (0x445948 x, 0x44594c y, …);
	# pierwszy odczyt osi w spoczynku (0) nie daje zdarzenia. Wcześniej port wysyłał zdarzenie zawsze przy pierwszym
	# odczycie — przepustnica v = 0 dawała 50% gazu na starcie przy każdym podłączonym joypadzie (Etap 262c) [kod]
	if absi(int(_joy_last.get(axis, 0)) - v) < 10:
		return false                           # próg zmiany 10 (0x412092…0x41209c) [kod]
	_joy_last[axis] = v
	return true

# Wartość zdarzenia osi dla v (−255…255): x — przechylenie (0x65), y — drążek (0x5f) [kod]
static func joy_value(axis: String, v: int) -> float:
	if absi(v) < joy_dead:
		return 0.0
	return signf(v) * minf(32.0, float(v * v) / (200.0 if axis == "x" else 150.0))

static func joy_throttle_value(v: int) -> float:
	return float(255 - (v + 255) / 2) / 255.0

static func axes(delta: float) -> Vector3:
	var out := Vector3.ZERO
	if mouse_flight:                           # [projekt własny]
		var m := _mouse_acc * mouse_sens
		# Etap 281: martwa strefa „drążka” myszy (część wychylenia) [rozszerzenie]
		var dz := func(x: float) -> float: return signf(x) * maxf(absf(x) - mouse_dead, 0.0) / (1.0 - mouse_dead)
		out.x += clamp(dz.call(m.x), -1.0, 1.0)
		out.y += clamp(dz.call(m.y) * (1.0 if mouse_invert else -1.0), -1.0, 1.0)
		_mouse_acc = _mouse_acc * pow(0.02, delta)   # samocentrowanie „drążka” myszy
	if joystick and Input.get_connected_joypads().size() > 0 and not OS.has_environment("OA_NO_JOY"):
		# Etap 281: osie z przypisania (domyślnie X / Y jak oryginał), odwracanie [rozszerzenie]
		var ar := axis_roll if axis_roll >= 0 else JOY_AXIS_LEFT_X
		var ap := axis_pitch if axis_pitch >= 0 else JOY_AXIS_LEFT_Y
		var vx := _joy_v("x", Input.get_joy_axis(0, ar) * (-1.0 if inv_roll else 1.0))
		if _joy_changed("x", vx):
			_joy_event["x"] = joy_value("x", vx)
		var vy := _joy_v("y", -Input.get_joy_axis(0, ap) * (-1.0 if inv_pitch else 1.0))   # Y odwrócona: do przodu = v > 0
		if _joy_changed("y", vy):
			_joy_event["y"] = joy_value("y", vy)
		out.x += float(_joy_event.get("x", 0.0)) / 32.0
		out.y -= float(_joy_event.get("y", 0.0)) / 32.0   # 0x5f > 0 = „+pitchup” = elev ujemny
		# Etap 281: pad bez przypisanej osi gazu — spusty zmieniają gaz jak klawisze (prawy +, lewy −) [rozszerzenie]
		if pad_mode() and axis_throttle == -1:
			out.z += Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	return out

# Przepustnica joysticka (zdarzenie 0x63): wartość bezwzględna 0…1 przy zmianie osi o ≥ 10, inaczej −1.
# Oś przepustnicy (Etap 223, R66) [kod]: przy otwarciu joysticka (0x414fce…0x41500c) SetProperty(DIPROP_RANGE)
# najpierw na DIJOFS_Z (8); gdy oś Z istnieje, przepustnica = lZ (+0x2c stanu), a suwak rglSlider[0] (DIJOFS_SLIDER(0)
# = 0x18, flaga +0x94) tylko przy braku osi Z (0x415368…0x4153bf). Pozostałe osie dają zdarzenia 0xd / 0xf / 0x11
# (lRx / lRy / lRz) bez wiązań w grze. W Godot surowe osie urządzenia bez mapowania idą w kolejności X, Y, Z…, więc oś 2
# = Z; brak osi Z (sam suwak) Godot nie zgłasza — zastępczy suwak pominięty [uproszczenie].
static func joy_throttle() -> float:
	# OA_NO_JOY: test bez joysticka (Etap 212 — gaz osi joysticka hosta unosił „stojącego” klienta testu R13) [test]
	if not joystick or Input.get_connected_joypads().size() == 0 or OS.has_environment("OA_NO_JOY"):
		return -1.0
	# Etap 281: oś gazu z przypisania; pad bez przypisania — spusty (axes().z), „brak” (−2) — bez osi [rozszerzenie]
	if axis_throttle == -2 or (axis_throttle == -1 and pad_mode()):
		return -1.0
	var at := axis_throttle if axis_throttle >= 0 else JOY_AXIS_RIGHT_X
	var v := int(Input.get_joy_axis(0, at) * (-255.0 if inv_throttle else 255.0))
	if not _joy_changed("t", v):
		return -1.0
	return joy_throttle_value(v)


# Etap 303 (E10, pkt 20) [rozszerzenie]: wejścia śmigłowca „jak dron” — Vector4(wznoszenie, obrót, przód, bok), −1…1
# (wznoszenie + = w górę, obrót + = w prawo, przód + = do przodu, bok + = w prawo).
# Klawiatura: W / S (i klawisze gazu) — wznoszenie, A / D — obrót, klawisze „nos w górę / w dół” (strzałki ↑ ↓) — przód /
# tył, „zwrot w lewo / w prawo” (← →) — bok. Pad: tryb 2 — lewa gałka wznoszenie (↑↓) i obrót (←→), prawa przód (↑↓)
# i bok (←→); tryb 1 — gałki zamienione w pionie (lewa ↑↓ przód, prawa ↑↓ wznoszenie). Joystick: drążek ↑↓ przód,
# ←→ bok, skręt drążka (oś 2) obrót, przepustnica (oś gazu) wznoszenie (środek = zawis).
# oś ruszona od położenia przy pierwszym odczycie (o więcej niż 10/255 — próg zmiany oryginału, 0x412092)
static func _axis_moved(a: int) -> bool:
	var v := Input.get_joy_axis(0, a)
	var k := "m%d" % a
	if not _rest.has(a):
		_rest[a] = v
	if _rest.get(k, false):
		return true
	if absf(v - float(_rest[a])) > 10.0 / 255.0:
		_rest[k] = true
		return true
	return false

static func _learned_yaw(skip: Array) -> int:
	if _yaw_learned >= 0:
		return _yaw_learned
	for a in range(2, 8):
		if a in skip:
			continue
		var v := Input.get_joy_axis(0, a)
		if not _rest.has(a):
			_rest[a] = v
		elif absf(float(_rest[a])) < 0.2 and absf(v - float(_rest[a])) > 0.35:   # oś centrowana, wyraźnie wychylona
			_yaw_learned = a
			print("sterowanie: oś obrotu śmigłowca wykryta — oś %d" % a)
			return a
	return -1

static func drone_inputs() -> Vector4:
	# test (Etap 312): OA_DRONE_IN="do_s:c,y,f,s|do_s:…" — wejścia drona według czasu od startu programu
	if OS.has_environment("OA_DRONE_IN"):
		var ts := float(Engine.get_physics_frames()) / Engine.physics_ticks_per_second   # czas gry (kroki fizyki)
		for part in OS.get_environment("OA_DRONE_IN").split("|"):
			if ts < float(part.get_slice(":", 0)):
				var v := part.get_slice(":", 1).split_floats(",")
				return Vector4(v[0], v[1], v[2], v[3])
		return Vector4.ZERO
	var c := 0.0
	var y := 0.0
	var f := 0.0
	var sd := 0.0
	if held("+thrustinc") or Input.is_key_pressed(KEY_W): c += 1.0
	if held("+thrustdec") or Input.is_key_pressed(KEY_S): c -= 1.0
	if Input.is_key_pressed(KEY_A): y -= 1.0
	if Input.is_key_pressed(KEY_D): y += 1.0
	if held("+pitchup"): f += 1.0
	if held("+pitchdown"): f -= 1.0
	if held("+bankleft"): sd -= 1.0
	if held("+bankright"): sd += 1.0
	if joystick and Input.get_connected_joypads().size() > 0 and not OS.has_environment("OA_NO_JOY"):
		var dz := func(raw: float) -> float:
			var d := joy_dead / 255.0
			return 0.0 if absf(raw) < d else signf(raw) * (absf(raw) - d) / (1.0 - d)
		if pad_mode():
			var lx: float = dz.call(Input.get_joy_axis(0, JOY_AXIS_LEFT_X))
			var ly: float = -dz.call(Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
			var rx: float = dz.call(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X))
			var ry: float = -dz.call(Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
			y += lx
			sd += rx
			if drone_mode2:
				c += ly
				f += ry
			else:
				f += ly
				c += ry
		else:
			# Etap 312: joystick (HOTAS) — ta sama przyczyna co dawniej w samolotach (Etap 262c): oś przepustnicy jest
			# bezwzględna i w spoczynku stoi na końcu zakresu (PXN-2113 Pro: oś 2 = +1). Wcześniej oś 2 szła tu na obrót,
			# więc śmigłowiec kręcił się sam, a przepustnica nie działała bez ręcznego przypisania.
			var ar := axis_roll if axis_roll >= 0 else JOY_AXIS_LEFT_X
			var ap := axis_pitch if axis_pitch >= 0 else JOY_AXIS_LEFT_Y
			sd += dz.call(Input.get_joy_axis(0, ar) * (-1.0 if inv_roll else 1.0))
			f += -dz.call(Input.get_joy_axis(0, ap) * (-1.0 if inv_pitch else 1.0))
			# wznoszenie z przepustnicy (oś gazu jak w samolocie): położenie dźwigni = prędkość wznoszenia, środek = zawis;
			# dopóki dźwignia nie drgnie od położenia przy starcie, nic nie robi (jak oryginał: zdarzenie dopiero po zmianie)
			var at := axis_throttle if axis_throttle >= 0 else (JOY_AXIS_RIGHT_X if axis_throttle == -1 else -1)
			if at >= 0 and _axis_moved(at):
				c += -dz.call(Input.get_joy_axis(0, at) * (-1.0 if inv_throttle else 1.0))
			# obrót: przypisana oś odchylenia (skręt drążka / pedały); bez przypisania — pierwsza oś poza drążkiem
			# i przepustnicą, która ruszy się z położenia spoczynku (skręt drążka), albo hat ←→
			var ay := axis_yaw if axis_yaw >= 0 else _learned_yaw([ar, ap, at])
			if ay >= 0:
				y += dz.call(Input.get_joy_axis(0, ay) * (-1.0 if inv_yaw else 1.0))
			if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_LEFT): y -= 1.0
			if Input.is_joy_button_pressed(0, JOY_BUTTON_DPAD_RIGHT): y += 1.0
	return Vector4(clampf(c, -1, 1), clampf(y, -1, 1), clampf(f, -1, 1), clampf(sd, -1, 1))
