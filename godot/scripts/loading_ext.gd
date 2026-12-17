# Etap 312 (E10): ekran ładowania OpenAirfix Rozszerzonego [rozszerzenie]
#
# Zamiast ekranu 640×480 z oryginału (kafle load<N>_1…12 i zielony pasek w (52, 427)): tło nowego menu, nazwa misji /
# poziomu, zdjęcie i porada wycięte z obrazu ładowania gry (load<N>) w ramkach oraz pasek postępu w stylu E10.
# Rysowane wprost poleceniami RenderingServer (OaLoading — w trakcie synchronicznego wczytywania działa tylko
# force_draw; frontend — w _draw). Plansza 1920×1080 skalowana do okna jak OaMenuExt. Classic — bez zmian.
class_name OaLoadingExt
extends RefCounted

const FONTS := "res://assets/rozszerzenie/czcionki/"
const BG := "res://assets/rozszerzenie/ui/menu_tlo.png"
const FE := "Graphics/Frontend/LoadingScreen/load%d_"

static var _f_title: Font = null
static var _f_text: Font = null
static var _f_bold: Font = null
static var _bg: Texture2D = null

static func _font(n: String) -> Font:
	var p := FONTS + n
	var f: Font = load(p) if ResourceLoader.exists(p) else null
	return f if f else ThemeDB.fallback_font

static func _init_res() -> void:
	if _f_title == null:
		_f_title = _font("Oswald-SemiBold.ttf")
		_f_text = _font("Barlow-Regular.ttf")
		_f_bold = _font("Barlow-SemiBold.ttf")
		if ResourceLoader.exists(BG):
			_bg = load(BG) as Texture2D

# tytuł do ekranu (frontend ustawia Engine.meta „oa_loading_title” przed startem misji)
static func title() -> String:
	return String(Engine.get_meta("oa_loading_title", ""))

static func draw(ci: RID, sz: Vector2, idx: int, frac: float, ttl: String, pl := true) -> void:
	_init_res()
	var s := minf(sz.x / 1920.0, sz.y / 1080.0)
	var o := ((sz - Vector2(1920, 1080) * s) * 0.5).floor()
	var P := func(x: float, y: float) -> Vector2: return o + Vector2(x, y) * s
	RenderingServer.canvas_item_add_rect(ci, Rect2(Vector2.ZERO, sz), Color("15180f"))
	if _bg:
		var ts := _bg.get_size()
		var k := maxf(sz.x / ts.x, sz.y / ts.y)
		RenderingServer.canvas_item_add_texture_rect(ci, Rect2((sz - ts * k) * 0.5, ts * k), _bg.get_rid())
	RenderingServer.canvas_item_add_rect(ci, Rect2(Vector2.ZERO, sz), Color(0.06, 0.07, 0.04, 0.78))
	# napis i tytuł
	_text(ci, _f_bold, P.call(150, 96), ("WCZYTYWANIE" if pl else "LOADING"), int(18 * s), Color("c8bf9f"))
	if ttl != "":
		_text(ci, _f_title, P.call(150, 166), ttl, int(60 * s), Color("f3e6bd"))
	# z obrazu ładowania gry (ten sam losowany load<N>, jak ProgressInit) brane są dwa wycinki telewizora „LoadVision”:
	# ekran ze zdjęciem z gry i panel z poradą (tekst w obrazie, w języku gry) — w ramkach nowego interfejsu
	var f := clampf(frac, 0.0, 1.0)
	var ph := Rect2(P.call(150, 215), Vector2(910, 757) * s)          # zdjęcie
	_frame(ci, ph, s)
	_region(ci, idx, Rect2(262, 60, 322, 268), ph)
	var tp := Rect2(P.call(1130, 215), Vector2(640, 757) * s)         # porada
	RenderingServer.canvas_item_add_rect(ci, Rect2(tp.position + Vector2(10, 14) * s, tp.size), Color(0, 0, 0, 0.45))
	RenderingServer.canvas_item_add_rect(ci, tp, Color("2b3122"))
	RenderingServer.canvas_item_add_rect(ci, tp.grow(-4 * s), Color("15180f"))
	_text(ci, _f_bold, tp.position + Vector2(34, 54) * s, ("PORADA" if pl else "TIP"), int(18 * s), Color("e3c97e"))
	var tsrc := Rect2(40, 68, 152, 258)
	var th := (tp.size.y - 110 * s)
	var tw := th * tsrc.size.x / tsrc.size.y
	_region(ci, idx, tsrc, Rect2(tp.position + Vector2((tp.size.x - tw) * 0.5, 82 * s), Vector2(tw, th)))
	# pasek postępu
	var br := Rect2(P.call(150, 1010), Vector2(1620, 22) * s)
	RenderingServer.canvas_item_add_rect(ci, br.grow(3 * s), Color("2b3122"))
	RenderingServer.canvas_item_add_rect(ci, br, Color("15180f"))
	if f > 0.0:
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position, Vector2(br.size.x * f, br.size.y)), Color("5e8a34"))
		RenderingServer.canvas_item_add_rect(ci, Rect2(br.position, Vector2(br.size.x * f, br.size.y * 0.4)), Color(1, 1, 1, 0.12))
	_text(ci, _f_bold, Vector2(br.end.x, br.position.y - 12 * s), "%d%%" % roundi(f * 100.0), int(22 * s), Color("e3c97e"), true)

static func _frame(ci: RID, r: Rect2, s: float) -> void:
	RenderingServer.canvas_item_add_rect(ci, Rect2(r.position + Vector2(12, 16) * s, r.size + Vector2(18, 18) * s), Color(0, 0, 0, 0.45))
	RenderingServer.canvas_item_add_rect(ci, r.grow(9 * s), Color("efe6cf"))
	RenderingServer.canvas_item_add_rect(ci, r, Color.BLACK)

# wycinek src (układ 640×480 obrazu z 12 kafli 256 / 128 / 64 / 32 w pionie) narysowany w dst
static func _region(ci: RID, idx: int, src: Rect2, dst: Rect2) -> void:
	var k := dst.size / src.size
	var i := 1
	var y := 0.0
	for h in [256, 128, 64, 32]:
		for x in [0, 256, 512]:
			var tx := OaUi.tex((FE % idx) + str(i))
			i += 1
			if tx == null:
				continue
			var tr := Rect2(Vector2(x, y), tx.get_size())
			var it := tr.intersection(src)
			if it.size.x <= 0.0 or it.size.y <= 0.0:
				continue
			RenderingServer.canvas_item_add_texture_rect_region(ci, Rect2(dst.position + (it.position - src.position) * k, it.size * k),
				tx.get_rid(), Rect2(it.position - tr.position, it.size))
		y += h

static func _text(ci: RID, f: Font, pos: Vector2, t: String, px: int, col: Color, right := false) -> void:
	if right:
		pos.x -= f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	f.draw_string(ci, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
