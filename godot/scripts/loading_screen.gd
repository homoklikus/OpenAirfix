# Ekran ładowania z paskiem postępu w trakcie wczytywania (Etap 223, R67) — DownloadProgress AfEngine [kod]:
#   ProgressInit (0x1004dfd0): tło load<rand()%25+1>_1…12, zakres 0…100, pozycja 0;
#   ProgressRange(s, k) (0x1004e0a0): przyjęte tylko przy 0 ≤ s < k ≤ 100;
#   ProgressUpdate(p, tekst) (0x1004e110): przy zmianie pozycji albo tekstu od razu rysuje klatkę (0x1004d5d0), tekst
#   idzie tylko do konsoli („invoke_update”) — na ekranie go nie ma;
#   Render (0x1004df30): prostokąt czarny (52, 427) 394 × 9, zielony 0x41b428 o szerokości 3.94·(s + (k − s)·0.01·p),
#   na wierzchu 12 kafli tła; ProgressEnd (0x1004e210) — koniec.
# Port: warstwa nad sceną, klatka wymuszana przez RenderingServer.force_draw() w środku wczytywania (wczytywanie zostaje
# synchroniczne jak w grze). Bez okna (headless) nic nie rysuje.
class_name OaLoading
extends CanvasLayer

const FE := "Graphics/Frontend/LoadingScreen/load%d_"

var idx := 1
var lo := 0
var hi := 100
var pos := -1
var text := ""
var _view: Control

static func begin(parent: Node, background: int) -> OaLoading:
	if DisplayServer.get_name() == "headless":
		return null
	var l := OaLoading.new()
	l.idx = background
	l.layer = 100
	l._view = Control.new()
	l._view.set_anchors_preset(Control.PRESET_FULL_RECT)
	l._view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_child(l._view)
	if OS.has_environment("OA_OLD_MENU"):
		l.add_child(preload("res://scripts/side_fill.gd").new())   # Etap 279 (E2): pasy boczne ekranów szerszych niż 4:3 [rozszerzenie]
	parent.add_child(l)
	l.update(0, "")
	return l

func set_range(s: int, k: int) -> void:
	if s < k and s >= 0 and k <= 100:
		lo = s
		hi = k

func update(p: int, t: String) -> void:
	if p == pos and t == text:
		return
	pos = p
	text = t
	_draw_view()
	RenderingServer.force_draw()
	if OS.has_environment("OA_LOAD_SHOTS"):   # test Etapu 223: zrzut każdej klatki paska do katalogu
		var w := int(3.94 * (lo + (hi - lo) * 0.01 * pos))
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_LOAD_SHOTS").path_join("w%03d.png" % w))
		print("LOAD %d-%d %d (%d px) %s" % [lo, hi, pos, w, text])

func end() -> void:
	queue_free()

# Rysowanie wprost poleceniami RenderingServer: queue_redraw czeka na kolejkę komunikatów, której w środku
# wczytywania nikt nie opróżnia, a force_draw rysuje tylko to, co już jest w elemencie płótna.
func _draw_view() -> void:
	var ci := _view.get_canvas_item()
	var sz := get_viewport().get_visible_rect().size
	RenderingServer.canvas_item_clear(ci)
	if not OS.has_environment("OA_OLD_MENU"):   # Etap 312 (E10): ekran ładowania Rozszerzonego [rozszerzenie]
		OaLoadingExt.draw(ci, sz, idx, (lo + (hi - lo) * 0.01 * maxi(pos, 0)) / 100.0, OaLoadingExt.title(),
			String(Engine.get_meta("oa_language", "Polski")) != "English")
		return
	RenderingServer.canvas_item_add_rect(ci, Rect2(Vector2.ZERO, sz), Color.BLACK)
	RenderingServer.canvas_item_add_set_transform(ci, OaDisplay.fit_xform(sz))
	var w := 3.94 * (lo + (hi - lo) * 0.01 * maxi(pos, 0))
	RenderingServer.canvas_item_add_rect(ci, Rect2(52, 427, 394, 9), Color8(0, 0, 0))
	if w > 0.0:
		RenderingServer.canvas_item_add_rect(ci, Rect2(52, 427, w, 9), Color8(0x41, 0xb4, 0x28))
	var i := 1
	var y := 0.0
	for h in [256, 128, 64, 32]:
		for x in [0, 256, 512]:
			var tx := OaUi.tex((FE % idx) + str(i))
			if tx:
				RenderingServer.canvas_item_add_texture_rect(ci, Rect2(Vector2(x, y), tx.get_size()), tx.get_rid())
			i += 1
		y += h
