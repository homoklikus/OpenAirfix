# Konsola NfConsole (Etap 267, R106) [kod AfEngine.dll; pomiar Wine — work/pomiary/etap267/wine_konsola.png].
# - Otwarcie: NfMain::Open (0x10044b63…0x10044bd8) — czcionka Graphics\Fonts\System8.fnt, bez tekstury tła (Open 0x1003dbf0:
#   krok wiersza +0x44 = GetStringHeight znaków 1…255, przesunięcie +0x3c = 1024 — schowana). Kod „hacker” (NfMain::CheatCode
#   0x10048750): nieaktywna → Activate(0.9) (+0x34 = część wysokości ekranu, +0x3b = 1), aktywna → Deactivate (+0x3b = 0).
# - Render (0x1003e760): H = +0x34·wys. ekranu, wierszy n = int(H)/krok − 1 (≤ 255); przesunięcie < 1 → 0, > H − 1 → H
#   (nieaktywna — nic nie rysuje); tło Fill(0, −off, szer., H) czarne z alfą 0x7f − int(off) (tryb 3); wiersze dziennika
#   (ostatnie n) białe w (0, i·krok − off); wiersz wpisywania „> %s” kolorem 0xffccff00 w (0, n·krok − off), za nim
#   podpowiedź uzupełniania na czerwono (0xffff0000, gdy +0x3a); kursor — prostokąt szerokości „ ” biały z alfą
#   |sin t|·255, t += 0.1 na klatkę; potem przesunięcie: aktywna — off ·= 0.5, nieaktywna — off += (H − off)·0.5 (na klatkę).
# - Wejście: WM_CHAR → NfConsole::Input("%c") (Dogfighter.exe 0x410c92…0x410c9e, tylko gdy aktywna, 0x1003dd50):
#   8 Backspace (przyjmij podpowiedź, usuń znak), 9 Tab (uzupełnianie: jedno pasujące polecenie → nazwa + „ ”, kilka →
#   kolejna podpowiedź na czerwono), 0xd Enter (przyjmij podpowiedź, pomiń spacje na początku, Output("> %s\n"), Execute),
#   0x1b Esc (podpowiedź → zniesiona, inaczej wiersz wyczyszczony), reszta — dopisanie (do 1024 znaków).
#   Klawisze przy aktywnej konsoli idą tylko do niej (Dogfighter.exe 0x411d23…0x411d3e); NfConsole::Input(DIK, …)
#   (0x1003e190) zamyka ją klawiszem DIK 0x29 („`”).
# - Execute (0x1003e1a0): „#” — komentarz; nazwa do spacji albo „=”, argumenty po spacjach, „"…"” jako jeden, „'” = „"”;
#   polecenie z listy, inaczej „Error, no such command (%s).”.
# Port [uproszczenia]: rysowanie w układzie 640×480 skalowanym do okna (gra — w pikselach ekranu w rozdzielczości gry);
# polecenia — tylko te, które port obsługuje (lista niżej i `console_command` bieżącej sceny); dziennik — komunikaty portu
# wysyłane przez `OaConsole.output` (gra wypisuje dziennik silnika: pakiety, strefy tekstów, urządzenie…).
class_name OaConsole
extends Control

static var instance: OaConsole = null
static var lines: Array = []          # dziennik (najstarszy pierwszy), najwyżej 256
const COLOR_INPUT := Color8(0xcc, 0xff, 0x00)
const COLOR_HINT := Color8(0xff, 0x00, 0x00)

var active := false          # +0x3b
var frac := 0.9              # +0x34
var off := 1024.0            # +0x3c
var t := 0.0                 # +0x40
var input := ""              # +0x444
var hint := ""               # +0x448
var hint_on := false         # +0x3a
var font = null

static func output(s: String) -> void:
	for l in s.split("\n", true):
		lines.append(l)
	if s.ends_with("\n"):
		lines.pop_back()
	while lines.size() > 256:
		lines.pop_front()

static func toggle() -> void:
	if instance:
		instance.active = not instance.active

func _ready() -> void:
	instance = self
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS

func _process(_d: float) -> void:
	if active or off < 480.0 * frac - 1.0:
		queue_redraw()

func _font():
	if font == null:
		font = OaUi.font("system8")
	return font

func _line_h(f) -> float:
	var s := ""
	for c in range(1, 256):   # GetStringHeight znaków 1…255 (0x1003dc76…0x1003dc94) [kod]
		s += char(c)
	return maxf(1.0, f.string_height(s))

func _draw() -> void:
	var f = _font()
	if f == null:
		return
	var xf := OaDisplay.fit_xform(get_viewport_rect().size)
	var keep_xf := OaUi.base_xform
	OaUi.base_xform = xf          # czcionka GtFont portu rysuje w układzie base_xform (jak ekrany menu)
	draw_set_transform_matrix(xf)
	var H := frac * 480.0
	var lh := _line_h(f)
	var n := mini(int(H) / int(lh) - 1, 255)
	if off < 1.0:
		off = 0.0
	elif H - 1.0 < off:
		off = H
		if not active:
			OaUi.base_xform = keep_xf
			draw_set_transform_matrix(Transform2D.IDENTITY)
			return
	var a := maxi(0, 0x7f - int(off))
	if OS.has_environment("OA_E267_DBG"):
		print("E267 off %.2f a %d H %.1f lh %.1f n %d size %s" % [off, a, H, lh, n, str(size)])
	draw_rect(Rect2(0, -off, 640, H), Color(0, 0, 0, a / 255.0))
	for i in n:
		var k := lines.size() - n + i
		if k >= 0:
			f.draw_line(self, Vector2(0, i * lh - off), String(lines[k]), Vector2(1, 0), Color.WHITE)
	var y := n * lh - off
	var s := "> " + input
	f.draw_line(self, Vector2(0, y), s, Vector2(1, 0), COLOR_INPUT)
	var x: float = f.width(s)
	if hint_on:
		f.draw_line(self, Vector2(x, y), hint, Vector2(1, 0), COLOR_HINT)
		x += f.width(hint)
	t += 0.1
	var ca := absi(int(sin(t) * 255.0)) & 0xff
	draw_rect(Rect2(x, y, f.width(" "), f.string_height(" ")), Color8(255, 255, 255, ca))
	draw_set_transform_matrix(Transform2D.IDENTITY)
	OaUi.base_xform = keep_xf
	if active:
		if off > 0.0:
			off *= 0.5
	elif H > off:
		off += (H - off) * 0.5

# znak WM_CHAR (0x1003dd50)
func char_input(c: int) -> void:
	if not active:
		return
	match c:
		8:
			_accept_hint()
			if input.length() > 0:
				input = input.substr(0, input.length() - 1)
		9:
			_complete()
		13:
			_accept_hint()
			var l := input.lstrip(" ")
			if l.length() > 0:
				output("> %s\n" % l)
				execute(l)
			input = ""
		27:
			if hint_on:
				hint_on = false
			else:
				input = ""
		_:
			_accept_hint()
			if input.length() < 1024:
				input += char(c)
	queue_redraw()

func _accept_hint() -> void:
	if hint_on:
		input += hint
	hint_on = false

# Tab (0x1003def0…0x1003e0d9): polecenia z prefiksem = wiersz; jedno → wiersz := nazwa + „ ”; kilka → podpowiedź =
# reszta nazwy następnego pasującego polecenia, którego reszta jest „większa” od bieżącej podpowiedzi (strcmp) + „ ”.
func _complete() -> void:
	var names := command_names()
	var m: Array = names.filter(func(nm): return String(nm).begins_with(input))
	if m.size() == 1:
		input = String(m[0]) + " "
		hint_on = false
	elif m.size() > 1:
		for nm in m:
			var rest := String(nm).substr(input.length())
			if not hint_on or rest + " " > hint:
				hint = rest + " "
				hint_on = true
				return
		hint = String(m[0]).substr(input.length()) + " "
		hint_on = true

func command_names() -> Array:
	var out: Array = ["quit"]
	var sc := get_tree().current_scene if is_inside_tree() else null
	if sc and sc.has_method("console_command_names"):
		out.append_array(sc.console_command_names())
	out.sort()
	return out

# Execute (0x1003e1a0)
func execute(l: String) -> void:
	l = l.strip_edges()
	if l == "" or l.begins_with("#"):
		return
	var name := l
	for i in l.length():
		if l[i] == " " or l[i] == "=":
			name = l.substr(0, i)
			break
	if name == "quit":
		OaDisplay.quit(get_tree())
		return
	var sc := get_tree().current_scene
	if sc and sc.has_method("console_command") and sc.console_command(l):
		return
	output("Error, no such command (%s).\n" % name)
