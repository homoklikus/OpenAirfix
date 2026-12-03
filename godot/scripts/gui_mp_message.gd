# Okno ImMpMessage „Multiplayer message” (Etap 261, audyt R100) — Dogfighter.exe [kod]:
# - polecenie „msgwin” (8, obsługa 0x413186): tylko gdy NfMission::IsMultiplayerGame — nowe ImMpMessage (0x407af0,
#   0x84 B) i NfMain::ForceActiveWindow(okno, 1); w kampanii nic;
# - konstruktor 0x407af0: AfWindow styl 1 z własnym AfWindowCallback (+0x7c); GadTextEdit(255 znaków, szer. 400,
#   (0, 0), callback) (+0x80) — wysokość pola 10 (Initialize 0x10073270), tło 0x7f000000; walidator
#   „[A-Za-z0-9_ åäöÅÄÖøæ]” (0x4418c8); obszar okna = rozmiar pola + 8 → 408 × 18; podpis — tekst 543
#   („Multiplayer message”); pole aktywne (+0x24). Bez pliku układu — okno na środku ekranu (jak GuiMessage);
# - callback 0x407c70: powiadomienie 9 (Esc w GadTextEdit::Input) — Destroy; 10 (Enter) od pola — Destroy i
#   NfConsole::Execute(„message "%s"”) z tekstem pola (także pustym);
# - polecenie konsoli „message” (AfEngine 0x2e, 0x10049e32…0x1004a0eb): tylko przy serwerze i kliencie sieci
#   (NfMain +0x648 / +0x650) i jednym argumencie; przedrostek sprintf(„%.30s : ”, nazwa gracza); długość tekstu
#   < 63 − przedrostek → NfEventString (64 B), < 127 − p → NfEventString128, < 255 − p → NfEventString256, inaczej
#   „Too long message!!” w konsoli; zdarzenie 0x08 do 0xfe000000: Process lokalnie (komunikat u siebie) i
#   SendToServerOnly (serwer rozsyła dalej).
# Port: ukryty LineEdit (OaUi.gad_text_edit), walidator jako filtr znaków (w kodowaniu gry); okno nie zatrzymuje gry, klawisze lotu
# w tym czasie nie działają (aktywne okno dostaje wejście).
class_name OaMpMessage
extends Control

const W := 408.0
const H := 18.0
const ASCII_OK := "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_ "
# bajty walidatora poza ASCII (0x4418c8: e5 e4 f6 c5 c4 d6 f8 e6) — porównywane w kodowaniu gry, więc w pakiecie
# Polski to „ąęóĄĘÓź” i „æ” (tablica czcionki, net_event.gd), w innych — „åäöÅÄÖøæ” [kod]
const VALID_BYTES := [0xe5, 0xe4, 0xf6, 0xc5, 0xc4, 0xd6, 0xf8, 0xe6]

static func valid_char(c: String) -> bool:
	if ASCII_OK.contains(c):
		return true
	var b := OaNetEvent.encode_game(c)
	return b.size() == 1 and int(b[0]) in VALID_BYTES

var game
var edit: LineEdit

func T(id: int, fb: String) -> String:
	return String(game.texts.get(str(id), fb)) if game else fb

func _ready() -> void:
	edit = LineEdit.new()
	edit.max_length = 255
	edit.modulate = Color(1, 1, 1, 0)   # niewidoczny — tylko wejście
	edit.size = Vector2(1, 1)
	OaUi.gad_text_edit(edit)
	edit.text_changed.connect(func(s: String):
		var f := ""
		for c in s:
			if valid_char(c):
				f += OaNetEvent.decode_game(OaNetEvent.encode_game(c))   # znak tak, jak go zobaczy odbiorca
		if f != s:
			edit.text = f
			edit.caret_column = f.length()
		queue_redraw())
	edit.text_submitted.connect(func(s: String): _submit(s))
	edit.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed and (ev as InputEventKey).keycode == KEY_ESCAPE:
			edit.accept_event()
			close())
	add_child(edit)

func open() -> void:
	edit.text = ""
	visible = true
	edit.grab_focus()
	queue_redraw()

func close() -> void:
	visible = false
	edit.release_focus()

func _submit(s: String) -> void:
	close()
	if game:
		game.console_message(s)

func _process(_dt: float) -> void:
	if visible:
		queue_redraw()   # migający kursor (alfa +8 na klatkę)

func _draw() -> void:
	var xf := OaDisplay.fit_xform(size)
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	OaUi.base_xform = xf
	draw_set_transform_matrix(xf)
	var C := OaUi.af_window(self, OaUi.af_centered(1, W, H), W, H, 1, T(543, "Multiplayer message"))
	OaUi.af_textedit(self, C, 400.0, edit.text if edit else "", true)
	OaUi.base_xform = Transform2D.IDENTITY
