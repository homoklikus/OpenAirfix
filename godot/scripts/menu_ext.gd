# Etap 298 (E10): nowe menu główne OpenAirfix Rozszerzonego [rozszerzenie]
#
# Zastępuje w Rozszerzonym obrazkowe menu główne 640×480 oryginału (Graphics/Frontend/MainMenu, maska kliknięć).
# Układ wg makiety zatwierdzonej przez użytkownika (docs/E10_INTERFEJS_USTALENIA.md): plansza 1920×1080 skalowana
# do wysokości ekranu i wyśrodkowana w polu 16:9, pasy boczne z przedłużenia krawędzi tła (przyciemnione, jak
# OaSideFill z Etapu 279). Wszystko rysowane w pikselach ekranu (czcionki w rozmiarze docelowym) — ostre w 3440×1440.
#
# Zasoby własne (mogą trafić do repozytorium): tło menu wygenerowane na prośbę użytkownika (pkt 7), czcionki na
# licencji OFL (Oswald, Barlow, Special Elite — third_party/fonts), ikony wektorowe z tego pliku, miniatury dziennika
# z renderów własnych modeli (Etapy 289–295). Logo Airfix nie jest rysowane — własne skrzydełka z kokardą (pkt 3).
#
# Dziennik projektu (pkt 23): plik docs/dziennik_rozszerzony.json z GitHuba (tylko aktualizacje Rozszerzonego),
# pobierany w tle; kopia w user://, bez sieci ostatnia kopia albo plik dołączony do gry. Pobieranie można wyłączyć
# (openairfix.cfg [rozszerzony] dziennik_z_sieci=false).
extends Control
class_name OaMenuExt

const VW := 1920.0
const VH := 1080.0
const UI := "res://assets/rozszerzenie/ui/"
const FONTS := "res://assets/rozszerzenie/czcionki/"
const LOG_URL := "https://raw.githubusercontent.com/homoklikus/OpenAirfix/main/docs/dziennik_rozszerzony.json"
const LOG_CACHE := "user://dziennik_rozszerzony.json"
const LOG_BUNDLED := UI + "dziennik_rozszerzony.json"
const CFG := "user://openairfix.cfg"

# ikony (ścieżki SVG w siatce 24×24, kreska) — własne, jak w makiecie
const ICON := {
	"play": "M6 4l14 8-14 8z",
	"plane": "M2 13l9-2 3-7h2l-1 7 7 1v2l-7 1 1 7h-2l-3-7-9-2z",
	"target": "M12 3v4M12 17v4M3 12h4M17 12h4M12 8a4 4 0 100 8 4 4 0 000-8z",
	"duel": "M5 19L19 5M14 5h5v5M5 5l5 5M14 14l5 5",
	"net": "M12 3a9 9 0 100 18 9 9 0 000-18zM3 12h18M12 3c3 3 3 15 0 18M12 3c-3 3-3 15 0 18",
	"hangar": "M2 20V10c3-4 7-6 10-6s7 2 10 6v10M6 20v-7h12v7M6 16h12",
	"tools": "M14 6a4 4 0 005 5l-9 9-3-3 9-9a4 4 0 01-2-2zM4 4l5 5M3 7l4-4",
	"map": "M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2zM9 4v14M15 6v14",
	"gear": "M12 9a3 3 0 100 6 3 3 0 000-6zM12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2",
	"info": "M12 3a9 9 0 100 18 9 9 0 000-18zM12 11v6M12 7v1",
	"exit": "M10 4H5v16h5M14 8l4 4-4 4M18 12H9",
	"rooms": "M3 20V8l9-4 9 4v12zM9 20v-6h6v6",
	"people": "M8 11a3 3 0 100-6 3 3 0 000 6zM16 11a3 3 0 100-6 3 3 0 000 6zM2 20c0-4 3-6 6-6s6 2 6 6M12 15c1-1 2-1 4-1 3 0 6 2 6 6",
	"book": "M3 5c3-1 6-1 9 1 3-2 6-2 9-1v14c-3-1-6-1-9 1-3-2-6-2-9-1zM12 6v14",
	"check": "M4 12l5 5L20 6",
	"arrow": "M9 5l7 7-7 7",
	"pilot": "M12 12a4 4 0 100-8 4 4 0 000 8zM4 21c0-4 4-7 8-7s8 3 8 7",
}

# pozycje menu: [id, PL, EN, ikona]
const ITEMS := [
	["kampania", "Kampania", "Campaign", "plane"],
	["misje", "Pojedyncze misje", "Single missions", "target"],
	["pojedynek", "Pojedynek", "Dogfight", "duel"],
	["siec", "Gra sieciowa", "Multiplayer", "net"],
	["hangar", "Hangar", "Hangar", "hangar"],
	["warsztat", "Warsztat", "Workshop", "tools"],
	["edytor", "Edytor poziomów", "Level editor", "map"],
	["ustawienia", "Ustawienia", "Settings", "gear"],
	["oprojekcie", "O projekcie", "About", "info"],
	["wyjscie", "Wyjście", "Quit", "exit"],
]
const SOON := ["misje"]   # ekrany jeszcze niezrobione (E10 — kolejne makiety)

const C_CREAM := Color("efe6cf")
const C_INK := Color("2c2a1f")
const C_INK2 := Color("4a4532")
const C_RED := Color("8e1d16")
const C_GREEN := Color("3f6a2a")

var fe: Node = null          # frontend.gd (akcje menu, język, pilot)
var bg: Texture2D
var f_osw: Font
var f_osw_b: Font
var f_bar: Font
var f_bar_b: Font
var f_type: Font
var _icons := {}
var _thumbs := {}
var log_entries: Array = []
var log_source := ""         # "sieć" | "kopia" | "gra"
var hov := -1                # -1 brak, 0 = Kontynuuj, 1… = ITEMS
var focus := -1              # klawiatura / pad
var link_hov := ""
var about := false
var _rects: Array = []       # Rect2 w pikselach ekranu, indeks jak hov
var _links := {}             # nazwa → Rect2 (ekran)
var _s := 1.0
var _o := Vector2.ZERO
var _http: HTTPRequest
var test_no_net := false
var active := true         # false, gdy nad menu jest okno frontendu (piloci, opcje…)

func _init(frontend: Node = null) -> void:
	fe = frontend

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_load_common()
	_load_log()
	if not test_no_net and _net_allowed():
		_fetch_log()

func _load_common() -> void:
	bg = _tex(UI + "menu_tlo.png")
	f_osw = _font("Oswald-Medium.ttf")
	f_osw_b = _font("Oswald-SemiBold.ttf")
	f_bar = _font("Barlow-Regular.ttf")
	f_bar_b = _font("Barlow-SemiBold.ttf")
	f_type = _font("SpecialElite-Regular.ttf")

func _tex(p: String) -> Texture2D:
	if ResourceLoader.exists(p):
		return load(p) as Texture2D
	if FileAccess.file_exists(p):
		var im := Image.load_from_file(p)
		if im:
			return ImageTexture.create_from_image(im)
	return null

func _font(n: String) -> Font:
	var p := FONTS + n
	var f: Font = load(p) if ResourceLoader.exists(p) else null
	return f if f else ThemeDB.fallback_font

func pl() -> bool:
	return fe == null or String(fe.get("language")) != "English"

func L(p: String, e: String) -> String:
	return p if pl() else e

# ------------------------------------------------------------------ dziennik projektu (pkt 23)

func _net_allowed() -> bool:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		return bool(c.get_value("rozszerzony", "dziennik_z_sieci", true))
	return true

func _parse_log(txt: String) -> Array:
	var d = JSON.parse_string(txt)
	if d is Dictionary and d.get("wpisy") is Array:
		return d["wpisy"]
	return []

func _load_log() -> void:
	for p in [LOG_CACHE, LOG_BUNDLED]:
		if FileAccess.file_exists(p):
			var a := _parse_log(FileAccess.get_file_as_string(p))
			if not a.is_empty():
				log_entries = a
				log_source = "kopia" if p == LOG_CACHE else "gra"
				return

func _fetch_log() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 6.0
	add_child(_http)
	_http.request_completed.connect(_on_log)
	if _http.request(LOG_URL) != OK:
		_http.queue_free()

func _on_log(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	_http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		return
	var txt := body.get_string_from_utf8()
	var a := _parse_log(txt)
	if a.is_empty():
		return
	var f := FileAccess.open(LOG_CACHE, FileAccess.WRITE)
	if f:
		f.store_string(txt)
	log_entries = a
	log_source = "sieć"
	queue_redraw()

func _thumb(name: String) -> Texture2D:
	if name == "":
		return null
	if not _thumbs.has(name):
		_thumbs[name] = _tex(UI + "dziennik/" + name + ".png")
	return _thumbs[name]

# ------------------------------------------------------------------ geometria

func _layout() -> void:
	_s = minf(size.x / VW, size.y / VH)
	_o = ((size - Vector2(VW, VH) * _s) * 0.5).floor()

func P(x: float, y: float) -> Vector2:
	return _o + Vector2(x, y) * _s

func R(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(P(x, y), Vector2(w, h) * _s)

func fs(n: float) -> int:
	return maxi(6, int(round(n * _s)))

# ------------------------------------------------------------------ rysowanie

func _process(_d: float) -> void:
	var par := get_parent() as Control
	if par and size != par.size:   # rozmiar zawsze jak frontend (kotwice nie wystarczały przy dodaniu w _ready)
		position = Vector2.ZERO
		size = par.size
	if visible:
		queue_redraw()

func _draw() -> void:
	_layout()
	_rects.clear()
	_links.clear()
	_draw_bg()
	_draw_header()
	_draw_menu()
	_draw_card()
	_draw_log()
	_draw_footer()
	if about:
		_draw_about()

func _draw_bg() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("1d2016"))
	if bg == null:
		return
	var field := Rect2(_o, Vector2(VW, VH) * _s)
	var ts := bg.get_size()
	# tło 1672×941 (≈16:9) pokrywa pole 16:9
	var k := maxf(field.size.x / ts.x, field.size.y / ts.y)
	var src_sz := field.size / k
	var src := Rect2((ts - src_sz) * 0.5, src_sz)
	draw_texture_rect_region(bg, field, src)
	# pasy boczne: przedłużenie krawędzi tła, przyciemnione (jak OaSideFill)
	var dark := Color(0.38, 0.38, 0.38)
	if field.position.x > 0:
		draw_texture_rect_region(bg, Rect2(0, 0, field.position.x, size.y), Rect2(src.position, Vector2(2, src.size.y)), dark)
		var rx := field.end.x
		draw_texture_rect_region(bg, Rect2(rx, 0, size.x - rx, size.y), Rect2(src.end.x - 2, src.position.y, 2, src.size.y), dark)
	if field.position.y > 0:
		draw_texture_rect_region(bg, Rect2(0, 0, size.x, field.position.y), Rect2(src.position, Vector2(src.size.x, 2)), dark)
		var ry := field.end.y
		draw_texture_rect_region(bg, Rect2(0, ry, size.x, size.y - ry), Rect2(src.position.x, src.end.y - 2, src.size.x, 2), dark)

func _vgrad(pts: PackedVector2Array, top: Color, bot: Color) -> void:
	var y0 := INF
	var y1 := -INF
	for p in pts:
		y0 = minf(y0, p.y)
		y1 = maxf(y1, p.y)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top.lerp(bot, (p.y - y0) / maxf(1.0, y1 - y0)))
	draw_polygon(pts, cols)

func _rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

func _metal(r: Rect2, border := Color("23281a"), bw := 2.0) -> void:
	_vgrad(_rect_pts(r), Color("56603f"), Color("363e27"))
	draw_line(r.position + Vector2(0, 1), Vector2(r.end.x, r.position.y + 1), Color(1, 1, 1, 0.18), maxf(1.0, _s))
	draw_rect(r, border, false, maxf(1.0, bw * _s))

func _paper(r: Rect2, border := Color("a8976a")) -> void:
	_vgrad(_rect_pts(r), Color("f1e7cd"), Color("d9c9a0"))
	draw_rect(r, border, false, maxf(1.0, 2.0 * _s))

func _shadow(r: Rect2, d := 10.0) -> void:
	for i in 4:
		var g := (i + 1) * d * 0.4 * _s
		draw_rect(Rect2(r.position + Vector2(-g * 0.3, g * 0.8), r.size + Vector2(g * 0.6, g * 0.2)), Color(0, 0, 0, 0.11))

func _rivet(c: Vector2) -> void:
	var r := 5.0 * _s
	draw_circle(c + Vector2(0, _s), r, Color(0, 0, 0, 0.6))
	draw_circle(c, r, Color("6f6a58"))
	draw_circle(c - Vector2(r, r) * 0.25, r * 0.55, Color("d9d4c2"))

func _text(f: Font, pos: Vector2, s: String, size_px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, shadow := Color(0, 0, 0, 0)) -> void:
	if shadow.a > 0:
		draw_string(f, pos + Vector2(0, maxf(1.0, 2.0 * _s)), s, align, width, size_px, shadow)
	draw_string(f, pos, s, align, width, size_px, col)

# tekst pochylony (kursywa): pochylenie wokół linii bazowej w punkcie pos
func _italic(f: Font, pos: Vector2, s: String, size_px: int, col: Color, align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0, outline := 0, ocol := Color.BLACK, skew := 0.22) -> void:
	var m := Transform2D(Vector2(1, 0), Vector2(-skew, 1), pos)
	draw_set_transform_matrix(m)
	if outline > 0:
		draw_string_outline(f, Vector2.ZERO, s, align, width, size_px, outline, ocol)
	draw_string(f, Vector2.ZERO, s, align, width, size_px, col)
	draw_set_transform_matrix(Transform2D.IDENTITY)

func _icon(name: String, px: int, col: Color, fill := false, stroke := 1.7) -> Texture2D:
	var key := "%s|%d|%s|%s|%.1f" % [name, px, col.to_html(), fill, stroke]
	if _icons.has(key):
		return _icons[key]
	var hexc := "#" + col.to_html(false)
	var attrs := ('fill="%s"' % hexc) if fill else ('fill="none" stroke="%s" stroke-width="%.1f" stroke-linecap="round" stroke-linejoin="round"' % [hexc, stroke])
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24"><path d="%s" %s/></svg>' % [_icon_path(name), attrs]
	var im := Image.new()
	var t: Texture2D = null
	if im.load_svg_from_string(svg, px / 24.0) == OK:
		t = ImageTexture.create_from_image(im)
	_icons[key] = t
	return t

func _icon_path(name: String) -> String:
	return String(ICON.get(name, ""))

func _draw_icon(name: String, center: Vector2, px: int, col: Color, fill := false, stroke := 1.7) -> void:
	var t := _icon(name, px, col, fill, stroke)
	if t:
		draw_texture(t, (center - t.get_size() * 0.5).round())

func _roundel(c: Vector2, r: float) -> void:
	draw_circle(c, r, Color("e9e2cc"))
	draw_circle(c, r * 0.935, Color("26407e"))
	draw_circle(c, r * 0.62, Color("f1ecdc"))
	draw_circle(c, r * 0.315, Color("b3202a"))

# Etap 315: logo oryginalnej gry (skrzydlate „Airfix Dogfighter” z górnego pasa menu, kafle mainmenu1…3.gti z instalacji
# gracza, wycinek i usunięcie żółtej tapety jak w launcherze — extract_game_logo) — wczytywane w locie, nie ma go
# w repozytorium. Gdy gra nie jest dostępna, zastępcze skrzydełka z kokardą (pkt 3).
static var _logo_tex: Texture2D = null
static var _logo_done := false

static func _sstep(e0: float, e1: float, x: float) -> float:
	var t := clampf((x - e0) / (e1 - e0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func game_logo() -> Texture2D:
	if _logo_done:
		return _logo_tex
	_logo_done = true
	var band := Image.create(640, 256, false, Image.FORMAT_RGBA8)
	var x0 := 0
	for i in range(1, 4):
		var raw := OaUi.read("Graphics/Frontend/MainMenu/mainmenu%d.gti" % i)
		var img: Image = OaMission.gti_image(raw) if not raw.is_empty() else null
		if img == null:
			return null
		img.convert(Image.FORMAT_RGBA8)
		band.blit_rect(img, Rect2i(0, 0, mini(img.get_width(), 640 - x0), mini(img.get_height(), 256)), Vector2i(x0, 0))
		x0 += img.get_width()
	var cx := 96
	var cy := 8
	var out := Image.create(452, 112, false, Image.FORMAT_RGBA8)
	for y in 112:
		for x in 452:
			var c := band.get_pixel(cx + x, cy + y)
			var r := c.r
			var g := c.g
			var b := c.b
			var mx := maxf(r, maxf(g, b))
			var mn := minf(r, minf(g, b))
			var d := mx - mn
			var hue := 0.0
			if d > 1e-5:
				if mx == r: hue = 60.0 * fposmod((g - b) / d, 6.0)
				elif mx == g: hue = 60.0 * ((b - r) / d + 2.0)
				else: hue = 60.0 * ((r - g) / d + 4.0)
			var sat := d / mx if mx > 0.0 else 0.0
			var hd := minf(absf(hue - 48.0), 360.0 - absf(hue - 48.0))
			var yellow := (1.0 - _sstep(14, 30, hd)) * _sstep(0.30, 0.50, sat)
			var wall := yellow * _sstep(0.25, 0.40, mx)
			var shadow := yellow * (1.0 - _sstep(0.25, 0.40, mx))
			var a := 1.0 - wall
			if shadow > 0.0:
				var k := 1.0 - shadow
				r *= k; g *= k; b *= k
				a = maxf(a * (1.0 - shadow), shadow * 0.55 * (1.0 - mx / 0.4))
			if wall > 0.0:
				var m := minf(r, g)
				r = m; g = m
			out.set_pixel(x, y, Color(r, g, b, clampf(a, 0.0, 1.0)))
	_logo_tex = ImageTexture.create_from_image(out)
	return _logo_tex

# logo gry wpisane w prostokąt o środku (cx, cy) i wysokości h (układ 1920×1080); false — brak gry
# src_h — wysokość wycinka od góry (72 — same skrzydła z kokardą Airfix, bez napisu DOGFIGHTER)
func _logo(cx: float, cy: float, h: float, src_h := 112.0) -> bool:
	var t := game_logo()
	if t == null:
		return false
	var sz := Vector2(t.get_width() * h / src_h, h) * _s
	draw_texture_rect_region(t, Rect2(P(cx, cy) - sz * 0.5, sz), Rect2(0, 0, t.get_width(), src_h))
	return true

# skrzydełka z kokardą (zastępcze, gdy brak logo gry — pkt 3)
func _wings(cx: float, cy: float, k: float, full := true) -> void:
	if _logo(cx, cy, 104.0 * k) if full else _logo(cx, cy, 74.0 * k, 72.0):
		return
	var lw := [Vector2(190, 30), Vector2(20, 14), Vector2(4, 22), Vector2(176, 40), Vector2(12, 34), Vector2(2, 44),
		Vector2(172, 50), Vector2(28, 54), Vector2(22, 62), Vector2(186, 58)]
	for side in [-1.0, 1.0]:
		var pts := PackedVector2Array()
		for v in lw:
			var x: float = v.x - 220.0
			pts.append(P(cx + (x if side < 0 else -x) * k, cy + (v.y - 40.0) * k))
		_vgrad(pts, Color("eef1f4"), Color("5b646c"))
		pts.append(pts[0])
		draw_polyline(pts, Color("2b3036"), maxf(1.0, 1.5 * _s))
	var c := P(cx, cy)
	draw_circle(c, 36 * k * _s, Color("2b3036"))
	draw_circle(c, 33 * k * _s, Color("b3202a"))
	draw_circle(c, 22 * k * _s, Color("f1ecdc"))
	draw_circle(c, 11 * k * _s, Color("26407e"))

func _draw_header() -> void:
	var pts := PackedVector2Array([P(0, 0), P(1060, 0), P(943, 248), P(0, 248)])
	_shadow(R(0, 0, 1000, 248), 8)
	_vgrad(pts, Color("56603f"), Color("363e27"))
	draw_line(P(0, 248), P(943, 248), Color("1f2416"), maxf(1.0, 3 * _s))
	draw_line(P(1060, 0), P(943, 248), Color("1f2416"), maxf(1.0, 3 * _s))
	for v in [Vector2(19, 19), Vector2(19, 229), Vector2(985, 19), Vector2(905, 229)]:
		_rivet(P(v.x, v.y))
	_roundel(P(124, 124), 92 * _s)
	_wings(478, 46, 1.0, false)   # w nagłówku same skrzydła — pod nimi napis „OpenAirfix”
	# „OpenAirfix” — kremowe z ciemnym konturem
	_italic(f_osw_b, P(248, 140), "OpenAirfix", fs(86), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_CENTER, 470 * _s, fs(9), Color("1b1f12"))
	# paski prędkości i belka „EXTENDED”
	for i in 3:
		var w := 92.0 - i * 18.0
		var y := 164.0 + i * 11.0
		for x0 in [292.0 - w, 674.0]:
			var q := PackedVector2Array([P(x0 + 4, y), P(x0 + w + 4, y), P(x0 + w, y + 6), P(x0, y + 6)])
			draw_colored_polygon(q, Color("b3202a"))
	var bar := PackedVector2Array([P(315, 152), P(681, 152), P(666, 214), P(300, 214)])
	_vgrad(bar, Color("2e3423"), Color("1b1f14"))
	bar.append(bar[0])
	draw_polyline(bar, Color("8e9478"), maxf(1.0, 2 * _s))
	_italic(f_osw_b, P(290, 205), "EXTENDED", fs(56), Color("e4e8ec"), HORIZONTAL_ALIGNMENT_CENTER, 386 * _s, fs(4), Color("0f1218"))
	if pl():
		_text(f_osw, P(248, 240), "R O Z S Z E R Z O N Y", fs(18), Color("e8dcc0"), HORIZONTAL_ALIGNMENT_CENTER, 470 * _s, Color("1b1f12"))
	# podtytuł maszynowy (pkt 9)
	draw_line(P(768, 46), P(736, 196), Color("9d9677"), maxf(1.0, 2 * _s))
	var lines := ["SYMULATOR", "MODELARSKI", "LOTNICTWA — OD", "II WOJNY ŚWIATOWEJ", "PO WSPÓŁCZESNOŚĆ"] if pl() \
		else ["MODEL AIRCRAFT", "SIMULATOR", "FROM WWII", "TO MODERN JETS"]
	var y0 := 74.0 if pl() else 86.0
	for i in lines.size():
		_italic(f_type, P(790 - i * 5.5, y0 + i * 25.5), lines[i], fs(17), Color("e3dabd"), HORIZONTAL_ALIGNMENT_LEFT, -1, 0, Color.BLACK, 0.2)

func _cont_label() -> Array:
	var last := _last()
	var sub := ""
	match String(last.get("tryb", "")):
		"kampania":
			var sd := String(last.get("strona", "allied"))
			sub = L("Ostatnio: Kampania — ", "Last played: Campaign — ") + (L("Alianci", "Allies") if sd == "allied" else L("Oś", "Axis"))
		"pojedynek":
			var lv := String(last.get("poziom", ""))
			sub = L("Ostatnio: Pojedynek", "Last played: Dogfight") + ((" — " + OaHouseLevel.display_name(lv, "Polski" if pl() else "English")) if lv != "" else "")
		"generator":
			sub = L("Ostatnio: misja z generatora", "Last played: generated mission")
		_:
			sub = L("Rozpocznij kampanię", "Start the campaign")
	return [L("Kontynuuj", "Continue"), sub]

func _draw_menu() -> void:
	var x := 22.0
	var y := 264.0
	var w := 452.0
	# Kontynuuj (czerwony)
	var r := R(x, y, w, 76)
	_rects.append(r)
	var hot := hov == 0 or focus == 0
	var dx := 5.0 * _s if hot else 0.0
	var rr := Rect2(r.position + Vector2(dx, 0), r.size)
	_shadow(rr, 5)
	_vgrad(_rect_pts(rr), Color("d14334") if hot else Color("c3362a"), Color("7c160f"))
	draw_line(rr.position + Vector2(0, 1), Vector2(rr.end.x, rr.position.y + 1), Color(1, 1, 1, 0.3), maxf(1.0, _s))
	draw_rect(rr, Color("f2d27a") if focus == 0 else Color("e1685b"), false, maxf(1.0, 2 * _s))
	_draw_icon("play", rr.position + Vector2(44, 38) * _s, fs(40), Color("fff3e0"), true)
	var cl := _cont_label()
	_text(f_osw_b, rr.position + Vector2(84, 38) * _s, cl[0], fs(31), Color("fff3e0"))
	_text(f_bar, rr.position + Vector2(84, 62) * _s, cl[1], fs(16), Color("ffd7c9"))
	y += 76 + 8
	for i in ITEMS.size():
		var it: Array = ITEMS[i]
		r = R(x, y, w, 54)
		_rects.append(r)
		hot = hov == i + 1 or focus == i + 1
		dx = 5.0 * _s if hot else 0.0
		rr = Rect2(r.position + Vector2(dx, 0), r.size)
		_shadow(rr, 4)
		var soon: bool = String(it[0]) in SOON
		var top := Color("6a7650") if hot else Color("56603f")
		_vgrad(_rect_pts(rr), top, Color("363e27"))
		draw_line(rr.position + Vector2(0, 1), Vector2(rr.end.x, rr.position.y + 1), Color(1, 1, 1, 0.18), maxf(1.0, _s))
		draw_rect(rr, Color("e3c97e") if hot else Color("6f7852"), false, maxf(1.0, 2 * _s))
		var tc := Color("f1e8cf") if not soon else Color("c4bc9f")
		_draw_icon(String(it[3]), rr.position + Vector2(39, 27) * _s, fs(34), Color("ece0bb"))
		_text(f_osw, rr.position + Vector2(78, 37) * _s, L(it[1], it[2]), fs(27), tc, HORIZONTAL_ALIGNMENT_LEFT, -1, Color(0, 0, 0, 0.45))
		if soon:
			var tag := L("WKRÓTCE", "SOON")
			var tw := f_bar_b.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(12)).x
			var tr := Rect2(rr.end - Vector2(52 * _s + tw + 12 * _s, 37 * _s), Vector2(tw + 12 * _s, 20 * _s))
			draw_rect(tr, Color("8a7a4a"))
			_text(f_bar_b, tr.position + Vector2(6 * _s, 15 * _s), tag, fs(12), Color("fff8e4"))
		_draw_icon("arrow", rr.position + Vector2(w - 32, 27) * _s, fs(20), Color("d7c99a"), false, 2.6)
		y += 54 + 8

func _draw_card() -> void:
	var r := R(512, 764, 700, 206)
	_shadow(r, 10)
	_paper(r)
	for v in [Vector2(13, 13), Vector2(687, 13), Vector2(13, 193), Vector2(687, 193)]:
		_rivet(P(512 + v.x, 764 + v.y))
	_draw_icon("plane", P(558, 803), fs(38), C_INK, true)
	_italic(f_osw_b, P(586, 816), L("Wersja rozszerzona", "Extended edition"), fs(34), C_RED)
	_text(f_bar_b, P(890, 812), L("Wszystko z gry oryginalnej plus:", "Everything from the original, plus:"), fs(15), C_INK2, HORIZONTAL_ALIGNMENT_RIGHT, 296 * _s)
	var checks := [
		L("Śmigłowce Hoverfly i Kolibri", "Hoverfly and Kolibri helicopters"),
		L("Odrzutowiec F-16", "F-16 jet fighter"),
		L("Dwa kryte baseny do walki", "Two indoor pools to fight in"),
		L("Generator poziomów i misji", "Level and mission generator"),
		L("Pojedynek z botami, do 16 graczy", "Dogfights with bots, up to 16 players"),
		L("Ekrany 21:9, pady, lot myszą", "21:9 screens, gamepads, mouse flight"),
	]
	for i in checks.size():
		var cx := 540.0 + (i % 2) * 336.0
		var cy := 860.0 + int(i / 2) * 32.0
		_draw_icon("check", P(cx + 9, cy - 6), fs(18), C_GREEN, false, 3.4)
		_text(f_bar_b, P(cx + 28, cy), checks[i], fs(16), C_INK)

func _draw_log() -> void:
	var r := R(1226, 586, 672, 384)
	_shadow(r, 10)
	_metal(r, Color("23281a"))
	# zakładka z tytułem
	var tab := PackedVector2Array([P(1234, 592), P(1234 + 300, 592), P(1234 + 326, 638), P(1234, 638)])
	_vgrad(tab, Color("3d4530"), Color("2b3122"))
	_draw_icon("book", P(1262, 615), fs(30), Color("ece0bb"), false, 1.6)
	_italic(f_osw_b, P(1286, 627), L("Dziennik projektu", "Project log"), fs(28), Color("f1e8cf"))
	var all := L("Aktualizacje i nowości", "Updates and news")
	var aw := f_bar_b.get_string_size(all, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x
	var ar := Rect2(P(1880, 600) - Vector2(aw + 28 * _s, 0), Vector2(aw + 28 * _s, 32 * _s))
	_links["log_all"] = ar
	var lc := Color("fff3d0") if link_hov == "log_all" else Color("e6dcbd")
	_italic(f_bar_b, ar.position + Vector2(0, 22 * _s), all, fs(15), lc)
	_text(f_bar_b, ar.position + Vector2(aw + 10 * _s, 24 * _s), "+", fs(24), lc)
	var body := R(1234, 640, 656, 322)
	_paper(body)
	var n := mini(4, log_entries.size())
	if n == 0:
		_text(f_bar, P(1254, 800), L("Brak wpisów dziennika.", "No log entries."), fs(16), C_INK2)
		return
	var rowh := 322.0 / 4.0
	for i in n:
		var e: Dictionary = log_entries[i]
		var y := 640.0 + i * rowh
		if i < n - 1:
			draw_line(P(1244, y + rowh), P(1880, y + rowh), Color("c9b98d"), maxf(1.0, _s))
		var th := _thumb(String(e.get("obraz", "")))
		var tr := R(1246, y + 10, 132, 60)
		draw_rect(tr.grow(2 * _s), Color("f6efdc"))
		if th:
			draw_texture_rect(th, tr, false)
		else:
			draw_rect(tr, Color("b9ab82"))
			_draw_icon("plane", tr.get_center(), fs(30), Color("6f6447"), true)
		var title := String(e.get("tytul" if pl() else "tytul_en", e.get("tytul", "")))
		var desc := String(e.get("opis" if pl() else "opis_en", e.get("opis", "")))
		var tx := 1392.0
		_text(f_bar_b, P(tx, y + 33), _clip(f_bar_b, title, fs(18), 330 * _s), fs(18), C_INK)
		if bool(e.get("nowe", false)):
			var tw := f_bar_b.get_string_size(_clip(f_bar_b, title, fs(18), 330 * _s), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x
			var tag := L("NOWE", "NEW")
			var gw := f_bar_b.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(12)).x + 16 * _s
			var gr := Rect2(P(tx, y + 18) + Vector2(tw + 10 * _s, 0), Vector2(gw, 19 * _s))
			draw_rect(gr, C_GREEN)
			_text(f_bar_b, gr.position + Vector2(8 * _s, 14 * _s), tag, fs(12), Color.WHITE)
		_text(f_bar, P(tx, y + 57), _clip(f_bar, desc, fs(14), 380 * _s), fs(14), C_INK2)
		var dt := String(e.get("data", ""))
		var dw := f_bar_b.get_string_size(dt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x
		_text(f_bar_b, P(1876, y + 33) - Vector2(dw, 0), dt, fs(15), Color("3a3626"))

func _clip(f: Font, s: String, px: int, w: float) -> String:
	if f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= w:
		return s
	while s.length() > 1 and f.get_string_size(s + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w:
		s = s.substr(0, s.length() - 1)
	return s.strip_edges() + "…"

func _stats() -> Array:
	var ac := 17
	var ext := 3
	var mx := 16
	if fe:
		ac = (fe.get("DF_AIRCRAFT") as Array).size()
		mx = (fe.get("DF_MAX") as Array).max()
	ext = OaExtAircraft.types().size()
	var pools := OaLevelGen.BUILTIN_LEVELS.size()
	var lv := OaHouseLevel.LEVEL_NAMES_PL.size() + pools
	return [
		[str(ac), L("maszyn", "aircraft"), "plane"], [str(20), L("misji kampanii", "campaign missions"), "target"],
		[str(lv), L("poziomów", "levels"), "map"],
		[str(pools), L("baseny", "pools"), "rooms"], [str(ext), L("nowe maszyny", "new aircraft"), "tools"],
		[str(mx), L("graczy w sieci", "network players"), "people"],
	]

func _draw_footer() -> void:
	# pasek na całą szerokość ekranu (także pasy boczne 21:9), treść w polu 16:9
	var r := Rect2(Vector2(0, P(0, 984).y), Vector2(size.x, size.y - P(0, 984).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	_italic(f_bar, P(30, 1022), L("OpenAirfix — wersja rozszerzona", "OpenAirfix — Extended"), fs(16), C_CREAM, HORIZONTAL_ALIGNMENT_LEFT, -1, 0, Color.BLACK, 0.18)
	var pilot := String(fe.get("pilot")) if fe else ""
	var pl_txt := (L("Pilot: ", "Pilot: ") + pilot) if pilot != "" else L("Zaloguj pilota", "Log in a pilot")
	var pr := Rect2(P(30, 1032), Vector2(f_bar_b.get_string_size(pl_txt + "  ▸", HORIZONTAL_ALIGNMENT_LEFT, -1, fs(16)).x, 24 * _s))
	_links["pilot"] = pr
	_text(f_bar_b, P(30, 1050), pl_txt + "  ▸", fs(16), Color("fff3d0") if link_hov == "pilot" else Color("c8bf9f"))
	draw_line(P(330, 1000), P(330, 1064), Color("6e7454"), maxf(1.0, 2 * _s))
	draw_line(P(1610, 1000), P(1610, 1064), Color("6e7454"), maxf(1.0, 2 * _s))
	var st := _stats()
	for i in 6:
		# trzy liczby po lewej (330…845) i trzy po prawej (1080…1610) od skrzydlatej kokardy
		var cx := 415.0 + i * 170.0 if i < 3 else 1170.0 + (i - 3) * 175.0
		_stat(st[i], cx)
	# skrzydlata kokarda pośrodku
	_wings(960 + 0.0, 1032, 0.5)

func _stat(s: Array, cx: float) -> void:
	_draw_icon(String(s[2]), P(cx - 50, 1032), fs(36), Color("ece0bb"), false, 1.6)
	_text(f_osw_b, P(cx - 22, 1036), String(s[0]), fs(32), Color("f3e5bd"))
	_text(f_bar_b, P(cx - 22, 1058), String(s[1]).to_upper(), fs(13), Color("d2c8a6"))

func _draw_about() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var r := R(520, 190, 880, 700)
	_shadow(r, 12)
	_paper(r)
	for v in [Vector2(13, 13), Vector2(867, 13), Vector2(13, 687), Vector2(867, 687)]:
		_rivet(P(520 + v.x, 190 + v.y))
	_italic(f_osw_b, P(560, 262), L("O projekcie", "About"), fs(44), C_RED)
	var y := 310.0
	var lines := [
		[f_bar_b, 20, C_INK, "OpenAirfix Rozszerzony" if pl() else "OpenAirfix Extended"],
		[f_bar, 17, C_INK2, L("Wolna reimplementacja gry Airfix Dogfighter (2000) na silniku Godot.", "A free reimplementation of Airfix Dogfighter (2000) on the Godot engine.")],
		[f_bar, 17, C_INK2, ""],
		[f_bar_b, 19, C_INK, L("Autorzy", "Authors")],
		[f_bar, 17, C_INK2, L("PrecellLab — autor projektu", "PrecellLab — project author")],
		[f_bar, 17, C_INK2, L("Claude (Anthropic) — współtwórca kodu i zasobów", "Claude (Anthropic) — co-author of code and assets")],
		[f_bar, 17, C_INK2, L("Oryginalna gra: Unique Development Studios, wydawca Paradox Entertainment (2000)", "Original game: Unique Development Studios, published by Paradox Entertainment (2000)")],
		[f_bar, 17, C_INK2, ""],
		[f_bar_b, 19, C_INK, L("Licencja", "License")],
		[f_bar, 17, C_INK2, L("Kod: GNU AGPL 3.0 — github.com/homoklikus/OpenAirfix", "Code: GNU AGPL 3.0 — github.com/homoklikus/OpenAirfix")],
		[f_bar, 17, C_INK2, L("Czcionki Oswald, Barlow (SIL OFL), Special Elite (Apache 2.0); biblioteki: third_party/README.md", "Fonts Oswald, Barlow (SIL OFL), Special Elite (Apache 2.0); libraries: third_party/README.md")],
		[f_bar, 17, C_INK2, L("Gra wymaga legalnej kopii oryginału. Projekt nie jest powiązany z marką Airfix.", "Requires a legal copy of the original game. Not affiliated with the Airfix brand.")],
	]
	for l in lines:
		if String(l[3]) != "":
			_text(l[0], P(562, y), _clip(l[0], l[3], fs(l[1]), 800 * _s), fs(l[1]), l[2])
		y += 34.0 if int(l[1]) >= 19 else 28.0
	var b1 := R(562, 806, 380, 52)
	var b2 := R(976, 806, 380, 52)
	_links["about_credits"] = b1
	_links["about_close"] = b2
	for pair in [[b1, L("Twórcy oryginału (z gry)", "Original credits (from the game)"), "about_credits"], [b2, L("Zamknij", "Close"), "about_close"]]:
		var br: Rect2 = pair[0]
		_vgrad(_rect_pts(br), Color("6a7650") if link_hov == pair[2] else Color("56603f"), Color("363e27"))
		draw_rect(br, Color("e3c97e") if link_hov == pair[2] else Color("23281a"), false, maxf(1.0, 2 * _s))
		_text(f_osw, br.position + Vector2(0, 35 * _s), pair[1], fs(22), C_CREAM, HORIZONTAL_ALIGNMENT_CENTER, br.size.x)

# ------------------------------------------------------------------ wejście

func _hit(p: Vector2) -> int:
	if about or not active:
		return -1
	for i in _rects.size():
		var r: Rect2 = _rects[i]
		if r.grow_individual(0, 0, 6 * _s, 0).has_point(p):
			return i
	return -1

func _link_at(p: Vector2) -> String:
	for k in _links:
		if (k.begins_with("about") == about) and (_links[k] as Rect2).has_point(p):
			return k
	return ""

func _gui_input(e: InputEvent) -> void:
	if OS.has_environment("OA_MENU_LOG") and e is InputEventMouseButton:
		print("MENU zdarzenie %s" % e)
	if e is InputEventMouseMotion:
		var h := _hit(e.position)
		var lh := _link_at(e.position)
		if h != hov or lh != link_hov:
			hov = h
			link_hov = lh
			focus = -1
			queue_redraw()
		accept_event()
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if OS.has_environment("OA_MENU_LOG"):
			print("MENU klik %s hit=%d aktywne=%s rects=%d" % [e.position, _hit(e.position), active, _rects.size()])
		var lk := _link_at(e.position)
		if lk != "":
			_link(lk)
			return
		if about:
			return
		var h := _hit(e.position)
		if h >= 0:
			activate(h)
	elif e is InputEventMouseButton:
		accept_event()

# klawiatura w tej samej fazie co frontend._unhandled_key_input (dziecko dostaje zdarzenie pierwsze), pad osobno
func _unhandled_key_input(e: InputEvent) -> void:
	_nav(e)

func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey):
		_nav(e)

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	var up := e.is_action_pressed("ui_up")
	var down := e.is_action_pressed("ui_down")
	var ok := e.is_action_pressed("ui_accept")
	var back := e.is_action_pressed("ui_cancel")
	if about:
		if ok or back:
			about = false
			get_viewport().set_input_as_handled()
		return
	var n := ITEMS.size() + 1
	if up or down:
		if focus < 0:
			focus = 0 if down else n - 1
		else:
			focus = (focus + (n - 1 if up else 1)) % n
		hov = -1
		get_viewport().set_input_as_handled()
	elif ok and not (e is InputEventKey and e.echo):
		get_viewport().set_input_as_handled()
		activate(maxi(focus, 0))

func _link(k: String) -> void:
	match k:
		"pilot":
			if fe:
				fe.call("_activate_main", 0 if String(fe.get("pilot")) == "" else 3)
		"log_all":
			OS.shell_open("https://github.com/homoklikus/OpenAirfix/blob/main/docs/dziennik_rozszerzony.json")
		"about_close":
			about = false
		"about_credits":
			about = false
			if fe:
				fe.call("_open_credits", 0)
	queue_redraw()

func _last() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(CFG) == OK:
		var v = c.get_value("rozszerzony", "ostatnio", {})
		if v is Dictionary:
			return v
	return {}

static func remember(d: Dictionary) -> void:
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("rozszerzony", "ostatnio", d)
	c.save(CFG)

# 0 = Kontynuuj, 1… = ITEMS
func activate(i: int) -> void:
	if fe == null:
		return
	if i == 0:
		var last := _last()
		match String(last.get("tryb", "")):
			"pojedynek":
				var lv := String(last.get("poziom", ""))
				var lvls: Array = OaHouseLevel.all_levels()
				if lv != "" and lvls.has(lv):
					fe.get("df")["level"] = lvls.find(lv)
				fe.call("_open_dogfight_ext")
				var dx = fe.get("df_ext")
				if dx and lv.begins_with("Gen_"):
					dx.tab = 1
					dx.sel_gen = lv
			"generator":
				fe.call("_start_generated")
			_:
				if last.has("strona"):
					fe.set("side", String(last["strona"]))
				fe.call("_activate_main", 1)
		return
	var id := String(ITEMS[i - 1][0])
	match id:
		"kampania": fe.call("_activate_main", 1)
		"misje": fe.call("_toast", L("Pojedyncze misje ze scenariuszem — wkrótce. Powtórka misji kampanii: klawisz S.",
			"Scenario missions — coming soon. Replay campaign missions: key S."))
		"pojedynek": fe.call("_open_dogfight_ext")
		"siec": fe.call("_open_net_ext")
		"hangar": fe.call("_open_hangar")
		"warsztat": fe.call("_open_workshop")
		"edytor": fe.call("_activate_main", 6)
		"ustawienia": fe.call("_open_settings_ext")
		"oprojekcie":
			about = true
			queue_redraw()
		"wyjscie": OaDisplay.quit(get_tree())
