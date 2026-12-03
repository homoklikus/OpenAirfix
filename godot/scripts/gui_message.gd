# OpenAirfix — okno GuiMessage (AfEngine) — Etap 227 (R68).
#
# GuiMessage(podpis, tekst, przycisk) (AfEngine 0x10077900) [kod]: AfWindow styl 1 („GuiMessage”, +0x3e = 1), 400 × 140;
# SetCaption(podpis) (0x10074180); GadTextbox(tekst) w (10, 10) o rozmiarze (w − 20, h − 45) = 380 × 95 (0x10073750);
# przy przycisku — GadTextButton z tekstem 13 w (0.5·w − 50, h − 30) szer. 100 (WindowEvent 0x10077ad0: zdarzenie 2 —
# zamknięcie); na końcu ForceActiveWindow(this, 1) (0x10047520) i „invoke_update” przez NfConsole::Execute (0x1003e1a0),
# czyli wymuszona klatka. SetMessage(tekst) (0x10077aa0): GadTextbox::SetText (0x100737b0) i znów „invoke_update”.
# Bez pliku układu okno stoi na środku ekranu (jak GuiMultiplayer).
# Port: klatka nie jest wymuszana w środku wywołania — wywołujący czeka jedną klatkę po każdym SetMessage
# (gui_player_settings.gd) [uproszczenie]; przycisk nieużywany (jedyne użycie w grze — pojedynek, bez przycisku).
class_name OaGuiMessage
extends Control

const W := 400.0
const H := 140.0

var caption := ""
var text := ""

static func create(parent: Node, cap: String, msg: String) -> OaGuiMessage:
	var m := OaGuiMessage.new()
	m.caption = cap
	m.text = msg
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(m)
	return m

func set_message(msg: String) -> void:
	text = msg
	queue_redraw()

func _draw() -> void:
	var xf := OaDisplay.fit_xform(size)
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	OaUi.base_xform = xf
	draw_set_transform_matrix(xf)
	var C := OaUi.af_window(self, OaUi.af_centered(1, W, H), W, H, 1, caption)
	# GadTextbox bez suwaka — okno styl 2 z wierszami GadText (OaUi.af_textbox), wiersze z kodami ¤N (GtFont::Print)
	var bw := W - 20.0
	var bh := H - 45.0
	var c := OaUi.af_window(self, C + Vector2(10, 10), bw, bh, 2, "", true, 0x7f101010)
	var f := OaUi.font("typewriter")
	var y := 0.0
	for line in OaUi.wrap_words(text, bw):
		if y + f.height + 1 > bh:
			break
		var col := Color.WHITE
		var x := c.x
		var parts := String(line).split("¤")
		for i in parts.size():
			var seg: String = parts[i]
			if i > 0 and seg.length() > 0:
				col = OaUi.cc_text_color(seg.substr(0, 1))
				seg = seg.substr(1)
			if seg != "":
				f.draw_line(self, Vector2(x, c.y + y), seg, Vector2(1, 0), col)
				x += f.width(seg)
		y += f.height + 1
	OaUi.base_xform = Transform2D.IDENTITY
