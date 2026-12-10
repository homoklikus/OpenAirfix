# Grafika interfejsu z oryginału (Etap 55): tekstury GtIm (*.gti) i czcionki bitmapowe (*.fnt) czytane w locie
# z instalacji gracza (OaMission.read_game_file: Resource.up + <Język>.up) albo z rozpakowanych plików
# work/extracted/<Język>|Resource. Nic nie jest zapisywane w repozytorium — zasoby zostają lokalne.
#
# Czcionki: plik tekstowy `'znak' = X Y szer wys tekstura` (docs/FILE_FORMATS.md), znaki to bajty tablicy gry
# (polska wersja: własna tablica, np. '$' = ś). Tekst Unicode zamieniamy z powrotem na bajty gry.
# Rysowanie jak GtTiltedFont::Printf (Dogfighter.exe): znaki od lewego górnego rogu, przesunięcie znaku
# (szer + HSpace) wzdłuż wektora (a, b), kolejny wiersz o wysokość czcionki wzdłuż (−b, a); (a, b) = skala·(cos, sin)
# kąta pochylenia — wartości z wywołań FUN_00404510 / Printf [kod]. Wysokość czcionki = największa wysokość znaku;
# GtFont::GetStringHeight (Cc 0x1003f0e0) = największa wysokość znaku napisu + 1 [kod, Etap 257] — `string_height`;
# GadText bierze GetStringHeight("Mj") (dla typewriter = height + 1 = 11, zgodne z wierszami list).
extends RefCounted
class_name OaUi

# Etap 229 (R87): diagnostyka `OA_R87=1` — raz na znacznik wypisuje, że zadziałała ścieżka trybu bez archiwum gry
# (do sprawdzenia, czy któraś działa także z archiwum) [projekt własny]
static func r87(tag: String) -> void:
	if not OS.has_environment("OA_R87"):
		return
	var seen: Dictionary = Engine.get_meta("oa_r87", {})
	if seen.has(tag):
		return
	seen[tag] = true
	Engine.set_meta("oa_r87", seen)
	print("R87 ścieżka bez archiwum: ", tag)

static var mission: OaMission
static var language := "Polski"
static var game_dir := ""
static var _tex := {}
static var _fonts := {}
static var _mg: GDScript
# Bieżące przekształcenie płótna (np. ekran 640×480 → okno); tekst składa je z własnym obrotem i skalą.
static var base_xform := Transform2D.IDENTITY

static var _released := false
static func setup(dir: String, lang: String) -> void:
	if dir == game_dir and lang == language and mission != null:
		return
	# Etap 115 (audyt R6, OQ 42): po release() (wyjście z gry, OaDisplay.quit) rysowanie okien w ostatnich klatkach
	# tworzyło nowy OaMission spoza drzewa — zostawał w ObjectDB („1 ObjectDB instance was leaked”). Po zwolnieniu
	# zasobów nie tworzymy go ponownie; odczyt idzie wtedy tylko z plików rozpakowanych.
	if _released:
		game_dir = dir
		language = lang
		return
	game_dir = dir
	language = lang
	_free_mission()
	mission = OaMission.new()
	if dir != "":
		mission.set_game_dir(dir, lang)
	_tex.clear()
	_fonts.clear()

# OaMission to węzeł (Node) spoza drzewa — trzeba go zwolnić ręcznie (wycieki ObjectDB, poprawka po Etapie 64)
static func _free_mission() -> void:
	if is_instance_valid(mission) and not mission.is_inside_tree():
		mission.free()
	mission = null

# zwolnienie statycznych zasobów przed wyjściem (OaDisplay.quit)
static func release() -> void:
	_released = true
	_free_mission()
	_tex.clear()
	_fonts.clear()
	_mg = null

static func read(path: String) -> PackedByteArray:
	if mission == null:
		setup(game_dir, language)
	var p := path.replace("/", "\\")
	var data := PackedByteArray()
	if game_dir != "" and mission != null:
		data = mission.read_game_file(p)
	if data.is_empty():
		var root := ProjectSettings.globalize_path("res://").path_join("../work/extracted").simplify_path()
		for d in [language, "English", "Resource"]:
			var full := root.path_join(d).path_join(path.replace("\\", "/"))
			var f := FileAccess.open(full, FileAccess.READ)
			if f == null:
				f = _open_ci(root.path_join(d), path.replace("\\", "/"))
			if f:
				data = f.get_buffer(f.get_length())
				break
	return data

# Ścieżki w grze nie rozróżniają wielkości liter (np. Graphics\frontend\missionsuccess).
static func _open_ci(base: String, rel: String) -> FileAccess:
	var cur := base
	for part in rel.split("/", false):
		var d := DirAccess.open(cur)
		if d == null:
			return null
		var found := ""
		for n in d.get_directories() + d.get_files():
			if n.to_lower() == part.to_lower():
				found = n
				break
		if found == "":
			return null
		cur = cur.path_join(found)
	return FileAccess.open(cur, FileAccess.READ)

static func tex(path: String) -> Texture2D:
	if not path.to_lower().ends_with(".gti"):
		path += ".gti"
	var key := path.to_lower()
	if _tex.has(key):
		return _tex[key]
	var img: Image = OaMission.gti_image(read(path))
	var t: Texture2D = ImageTexture.create_from_image(img) if img != null else null
	_tex[key] = t
	return t

static func font(name: String) -> BitmapFont:
	if _fonts.has(name):
		return _fonts[name]
	var f := BitmapFont.new()
	f.load("Graphics/Fonts/" + name)
	if name.begins_with("typewriter") and ResourceLoader.exists(HIRES_FONT) and OS.get_environment("OA_BITMAP_TEXT") != "1" \
			and DisplayServer.get_name() != "headless":
		f.hires = load(HIRES_FONT)
	_fonts[name] = f
	return f

# The windows of the original (Esc menu, options, messages, the classic frontend screens) are drawn on a
# 640×480 screen scaled to the window, so their bitmap typewriter font came out 2-4× blocky or blurred. Above 1.5×
# a typewriter line is drawn with Special Elite (the Extended menus' typewriter face, OFL) at the screen's own
# resolution, stretched to the bitmap line's width so every layout stays as it was. Slanted lines (briefing papers)
# stay bitmap. OA_BITMAP_TEXT=1 turns it off. Crisp pixels keeps the bitmap too.
const HIRES_FONT := "res://assets/rozszerzenie/czcionki/SpecialElite-Regular.ttf"

static func to_game_bytes(s: String) -> PackedByteArray:
	if _mg == null:
		_mg = load("res://scripts/mission_game.gd")
	var rev := {}
	if language == "Polski":
		var t: Dictionary = _mg.PL_TABLE
		for k in t:
			rev[t[k]] = k
	var out := PackedByteArray()
	for ch in s:
		if rev.has(ch):
			out.append(rev[ch])
		else:
			var c := ch.unicode_at(0)
			out.append(c if c < 256 else 0x3f)
	return out

# ------------------------------------------------------------------ okna (Graphics/Frontend/Window)
# Przybliżona ramka prototypu (Etap 55) usunięta w Etapie 86 (audyt R4) — wszystkie okna rysuje af_window niżej.

# ------------------------------------------------------------------ okna AfEngine (Etap 78)
# AfWindow::RenderWindow (AfEngine 0x10074230) [kod]: współrzędne w 640×480, (X, Y) — lewy górny róg ramki,
# (w, h) — obszar okna (+0x60, +0x64). Kolor CcColorInt 0xAARRGGBB; tło domyślne +0x70 = 0xef000010.
# - styl 0: bez ramki, Fill(kolor, X, Y, w, h), obszar od (X, Y);
# - styl 1 („frame_*”): rozmiar (w + 24, h + 47), Fill(X + 10, Y + 28, W − 20, H − 41), ramka z narożników
#   frame_topleft/…right (szer. i wys. narożnika lewego górnego dla wszystkich narożników), krawędzi frame_top
#   (wysokość narożnika), frame_left/right (szerokość frame_left), frame_low (wysokość frame_low); podpis
#   (+0x68) czcionką aeroplane w (X + szer. frame_left, Y + 10), kolor 0xffffffff aktywne / 0x7fffffff;
#   obszar od (X + 12, Y + 32);
# - styl 2 („window_*”): rozmiar (w + 10, h + 10), Fill(X + 3, Y + 3, W − 6, H − 6), ramka jak wyżej z window_*,
#   obszar od (X + 5, Y + 5).
# Okno nadrzędne bez pliku Game\Layout\<nazwa>.txt NfMain::ForceActiveWindow (0x10047520) ustawia na środku
# ekranu: ((640 − W)/2, (480 − H)/2) [kod].
static func cc_color(argb: int) -> Color:
	return Color8((argb >> 16) & 0xff, (argb >> 8) & 0xff, argb & 0xff, (argb >> 24) & 0xff)

static func af_size(style: int, w: float, h: float) -> Vector2:
	match style:
		1: return Vector2(int(w) + 24, int(h) + 47)
		2: return Vector2(int(w) + 10, int(h) + 10)
	return Vector2(int(w), int(h))

static func af_centered(style: int, w: float, h: float) -> Vector2:
	return ((Vector2(640, 480) - af_size(style, w, h)) * 0.5).floor()

static func af_content(style: int, pos: Vector2) -> Vector2:
	match style:
		1: return pos + Vector2(12, 32)
		2: return pos + Vector2(5, 5)
	return pos

static func af_window(ci: CanvasItem, pos: Vector2, w: float, h: float, style: int, caption := "",
		active := true, fill := 0xef000010) -> Vector2:
	var X := floorf(pos.x)
	var Y := floorf(pos.y)
	var S := af_size(style, w, h)
	if style == 0:
		if fill != 0:
			ci.draw_rect(Rect2(X, Y, S.x, S.y), cc_color(fill))
		return Vector2(X, Y)
	var Wd := "Graphics/Frontend/Window/"
	var pre := "frame_" if style == 1 else "window_"
	var tl := OaUi.tex(Wd + pre + "topleft")
	var tr := OaUi.tex(Wd + pre + "topright")
	var bl := OaUi.tex(Wd + pre + "lowleft")
	var br := OaUi.tex(Wd + pre + "lowright")
	var top := OaUi.tex(Wd + pre + "top")
	var low := OaUi.tex(Wd + pre + "low")
	var lft := OaUi.tex(Wd + pre + "left")
	var rgt := OaUi.tex(Wd + pre + "right")
	if tl == null or lft == null or low == null:
		return af_content(style, Vector2(X, Y))
	var cw := float(tl.get_width())
	var chh := float(tl.get_height())
	var lw := float(lft.get_width())
	var lowh := float(low.get_height())
	if style == 1:
		ci.draw_rect(Rect2(X + 10, Y + 28, S.x - 20, S.y - 13 - 28), cc_color(fill))
	else:
		ci.draw_rect(Rect2(X + 3, Y + 3, S.x - 6, S.y - 6), cc_color(fill))
	ci.draw_texture(tl, Vector2(X, Y))
	if top: ci.draw_texture_rect(top, Rect2(X + cw, Y, S.x - 2 * cw, chh), false)
	if tr: ci.draw_texture(tr, Vector2(X + S.x - cw, Y))
	ci.draw_texture_rect(lft, Rect2(X, Y + chh, lw, S.y - 2 * chh), false)
	if rgt: ci.draw_texture_rect(rgt, Rect2(X + S.x - lw, Y + chh, lw, S.y - 2 * chh), false)
	if bl: ci.draw_texture(bl, Vector2(X, Y + S.y - chh))
	ci.draw_texture_rect(low, Rect2(X + cw, Y + S.y - lowh, S.x - 2 * cw, lowh), false)
	if br: ci.draw_texture(br, Vector2(X + S.x - cw, Y + S.y - chh))
	if style == 1 and caption != "":
		OaUi.font("aeroplane").draw_line(ci, Vector2(X + lw, Y + 10), caption, Vector2(1, 0),
			cc_color(0xffffffff if active else 0x7fffffff))
	return af_content(style, Vector2(X, Y))

# Zakładki GadFolderGroup / GadFolderButton (0x1006f800, 0x1006fa10) [kod]: flap_end_left w (x, y), dalej
# przyciski od lewej w kolejności odwrotnej do tworzenia (lista z dopisywaniem na początek, 0x1006baa0); przycisk
# = lewa krawędź + środek rozciągnięty na szerokość napisu + prawa krawędź, wysokość obrazu środka (16); napis
# czcionką typewriter w (x + szer. lewej krawędzi, y + 3), aktywny flap_* i 0xffffffff, nieaktywny
# flap_disabled_* i 0x9fffffff; za ostatnim flap_end_right. Zawartość zakładki od (0, 16) [kod: 0x1006fc48].
static func af_tabs(ci: CanvasItem, pos: Vector2, labels: Array, active: int) -> Array:
	var Wd := "Graphics/Frontend/Window/"
	var f := OaUi.font("typewriter")
	var el := OaUi.tex(Wd + "flap_end_left")
	var er := OaUi.tex(Wd + "flap_end_right")
	var x := pos.x + (el.get_width() if el else 16)
	if el and ci: ci.draw_texture(el, pos)
	var rects := []
	for i in labels.size():
		var pre := "flap_" if i == active else "flap_disabled_"
		var l := OaUi.tex(Wd + pre + "left")
		var m := OaUi.tex(Wd + pre + "middle")
		var r := OaUi.tex(Wd + pre + "right")
		var lw := float(l.get_width()) if l else 16.0
		var rw := float(r.get_width()) if r else 16.0
		var hh := float(m.get_height()) if m else 16.0
		var tw := float(int(f.width(String(labels[i]))))
		if ci:
			if l: ci.draw_texture(l, Vector2(x, pos.y))
			if m: ci.draw_texture_rect(m, Rect2(x + lw, pos.y, tw, hh), false)
			if r: ci.draw_texture(r, Vector2(x + lw + tw, pos.y))
			f.draw_line(ci, Vector2(x + lw, pos.y + 3), String(labels[i]), Vector2(1, 0),
				cc_color(0xffffffff if i == active else 0x9fffffff))
		rects.append(Rect2(x, pos.y, lw + tw + rw, hh))
		x += lw + tw + rw
	if er and ci: ci.draw_texture(er, Vector2(x, pos.y))
	return rects

# GadTextButton (0x1006c130, Render 0x1006c2d0 / GadGfxButton 0x1006bf80) [kod]: wysokość obrazu
# button_middle (32), lewa i prawa krawędź (16), wciśnięty — button_pushed_*; napis GadText typewriter
# wyśrodkowany w poziomie, y + 11, przy wciśnięciu przesunięty o (1, 1); kolor 0xffffffff, okno nieaktywne
# 0xffafafaf (ColorDepend). „Aktywny” = AfWindow::IsActive (0x10073fd0): gadżet jest wybranym dzieckiem (+0x24)
# rodzica, aż do aktywnego okna NfMain — czyli przycisk z fokusem; zrzut z oryginału (Etap 87): przycisk z fokusem
# jasny, pozostałe przyciemnione.
static func af_button(ci: CanvasItem, pos: Vector2, width: float, label: String, pushed: bool, active := true) -> Rect2:
	var Wd := "Graphics/Frontend/Window/"
	var pre := "button_pushed_" if pushed else "button_"
	var l := OaUi.tex(Wd + pre + "left")
	var m := OaUi.tex(Wd + pre + "middle")
	var r := OaUi.tex(Wd + pre + "right")
	var hh := float(m.get_height()) if m else 32.0
	var lw := float(l.get_width()) if l else 16.0
	var rw := float(r.get_width()) if r else 16.0
	# obraz: gadżet aktywny 0xffffffff, inaczej 0xff9f9f9f (GadGfxButton::Render 0x1006c06d…0x1006c07d) [kod]
	var mod := cc_color(0xffffffff if active else 0xff9f9f9f)
	if m: ci.draw_texture_rect(m, Rect2(pos.x + lw, pos.y, width - lw - rw, hh), false, mod)
	if l: ci.draw_texture(l, pos, mod)
	if r: ci.draw_texture(r, Vector2(pos.x + width - rw, pos.y), mod)
	var f := OaUi.font("typewriter")
	var tp := Vector2(pos.x + float(int((width - f.width(label)) * 0.5)), pos.y + 11)
	if pushed:
		tp += Vector2(1, 1)
	f.draw_line(ci, tp, label, Vector2(1, 0), cc_color(0xffffffff if active else 0xffafafaf))
	return Rect2(pos, Vector2(width, hh))

# GadFileListbox / GadListbox (0x1006eb40 → 0x10070d20, styl 2, tło 0x7f101010) z GadVertiDragbar [kod]:
# wpisy (GadText, typewriter, biały) jeden pod drugim od pierwszego widocznego (+0x80), widoczny, gdy jego dolna
# krawędź ≤ wysokość listy (CalculateList 0x10070e20); szerokość wpisu = szerokość listy (+0x8d); zaznaczony —
# pasek listbox_bar (GadListboxEntry::Render 0x10070a70: końce po 5 px, środek rozciągnięty, kolor 0xffffffff
# lista aktywna / 0xff9f9f9f). Suwak w (w + 2, −5) obszaru listy, wysokość h + 8, szerokość obrazu
# scroll_up (RenderWindow 0x100743d8); scroll_up u góry, scroll_down u dołu, scrollbar_vert pomiędzy,
# znacznik scrollbarmarker_2 [kod: obrazy 0x1006e00c…; położenie i stała wysokość znacznika — Etap 110, 0x1006e219…].
static func af_listbox(ci: CanvasItem, pos: Vector2, w: float, h: float, items: Array, sel: int, first: int,
		active := true, row_h := -1.0, fill := 0x7f101010) -> Dictionary:
	var c := af_window(ci, pos, w + 18, h, 2, "", true, fill)
	var f := OaUi.font("typewriter")
	# wysokość wpisu = wysokość czcionki + 1 (11 px dla typewriter: odstęp wierszy na zrzutach z oryginału, Etap 87)
	# [pomiar]; pasek zaznaczenia rozciągnięty na wysokość wpisu; row_h — wpis o własnej wysokości (np. 16 w oknie
	# statusu pojedynku, 0x10003140)
	var eh := float(f.height + 1) if row_h <= 0.0 else row_h
	var rows := []
	var y := 0.0
	var i := maxi(0, first)
	while i < items.size() and y + eh <= h:
		var r := Rect2(c.x, c.y + y, w, eh)
		if i == sel and ci:
			_bar(ci, r, active)
		if ci:
			f.draw_line(ci, r.position, String(items[i]), Vector2(1, 0), Color.WHITE)
		rows.append([i, r])
		y += eh
		i += 1
	var Wd := "Graphics/Frontend/Window/"
	var up := OaUi.tex(Wd + "scroll_up")
	var dn := OaUi.tex(Wd + "scroll_down")
	var tr := OaUi.tex(Wd + "scrollbar_vert")
	var mk := OaUi.tex(Wd + "scrollbarmarker_2")
	var sw := float(up.get_width()) if up else 16.0
	var sx := c.x + w + 2
	var sy := c.y - 5
	var sh := h + 8
	var visible := rows.size()
	if ci:
		if tr: ci.draw_texture_rect(tr, Rect2(sx, sy + sw, sw, sh - 2 * sw), true)
		if up: ci.draw_texture(up, Vector2(sx, sy))
		if dn: ci.draw_texture(dn, Vector2(sx, sy + sh - sw))
		if mk:
			# GadVertiDragbar::Render (0x1006e000…0x1006e25e) [kod, Etap 110]: znacznik o stałej wysokości obrazu,
			# y = początek toru + (tor − wys. znacznika) · wartość (+0x7c); tor = h − wys. scroll_up − wys. scroll_down
			var span := (sh - 2 * sw) - float(mk.get_height())
			# znacznik według zaznaczonego wpisu (zrzut z oryginału, Etap 87: 2 wpisy, zaznaczony drugi — znacznik
			# na dole) [pomiar]; bez zaznaczenia — według pierwszego widocznego
			var t := 0.0
			if sel >= 0 and items.size() > 1:
				t = clampf(float(sel) / float(items.size() - 1), 0.0, 1.0)
			elif items.size() > visible:
				t = clampf(float(first) / maxi(1, items.size() - visible), 0.0, 1.0)
			ci.draw_texture(mk, Vector2(sx, sy + sw + floorf(span * t)))
	return {"rows": rows, "visible": visible, "up": Rect2(sx, sy, sw, sw), "down": Rect2(sx, sy + sh - sw, sw, sw),
		"track": Rect2(sx, sy + sw, sw, sh - 2 * sw), "area": Rect2(c, Vector2(w, h))}

# GadVertiDragbar::Input (0x1006e270) [kod, Etap 122]: LPM w IsInsideInc (dolna strzałka, 0x1006de60) → wartość
# += krok, w IsInsideDec (górna, 0x1006ddd0) → −= krok, w IsInsideRail (tor, 0x1006df00) → przeciąganie (+0x84 = 1)
# aż do puszczenia LPM (zdarzenie 6); kółko (zdarzenie 9): < 0 → += krok, inaczej −= krok; DIK_UP / DIK_DOWN ∓ krok.
# Przy przeciąganiu Render (0x1006e18d…0x1006e206): wartość = (mysz.y − y − wys. strzałki górnej) /
# (h − obie strzałki); SetValue (0x1006d650) przycina do 0…1 i zawiadamia okno (zdarzenie 3) przy zmianie.
# Krok = 1 / (liczba kroków − 1) (SetSteps 0x1006d6a0); lista ustawia liczbę kroków = liczba wpisów (+0x94,
# 0x10070f6e). Zwraca wartość 0…1 dla położenia myszy w torze z af_listbox.
# Etap 123: zawiadomienie paska w liście — GadListbox (callback 0x10071250, zdarzenie 3): indeks = ftol(w·(n − 1)),
# +1 gdy reszta > 0.5 (zaokrąglenie), potem Select(wpis, false) (vtable+0x34 = GadListbox::Select 0x100714f0) [kod].
# Select: zaznaczenie (+0x84), a gdy wpis niewidoczny — pierwszy widoczny (+0x80) przesuwany w przód do widoczności,
# a gdy zaznaczony jest przed nim — pierwszy := zaznaczony; przy argumencie true uaktualnia też pasek.
static func dragbar_index(lb: Dictionary, mouse_y: float, n: int) -> int:
	if n <= 0:
		return -1
	var x := dragbar_value(lb, mouse_y) * float(n - 1)
	var i := int(x)
	return i + 1 if x - float(i) > 0.5 else i

static func list_first_for(sel: int, first: int, visible: int) -> int:
	if sel < 0:
		return first
	if sel < first:
		return sel
	if sel >= first + maxi(1, visible):
		return sel - maxi(1, visible) + 1
	return first

static func dragbar_value(lb: Dictionary, mouse_y: float) -> float:
	var up: Rect2 = lb.get("up", Rect2())
	var dn: Rect2 = lb.get("down", Rect2())
	var span := dn.position.y - up.end.y
	if span <= 0.0:
		return 0.0
	return clampf((mouse_y - up.end.y) / span, 0.0, 1.0)

# GadText (0x10072c90, Render 0x10072e70) [kod]: typewriter, szerokość z napisu, wysokość GetStringHeight("Mj")
# (SetText 0x10072fbe; typewriter: 11 = wysokość czcionki + 1). Kolor (Etap 257) [kod]: Render bierze +0xa0 / +0xa4
# (aktywne / nieaktywne okno) tylko przy ColorDepend (+0xa8); robi to konstruktor z oknem (0x10072d10: 0xffffffff /
# 0xffafafaf — napisy GadTextButton), a Dogfighter.exe używa tylko konstruktorów bez okna (importy 0x438154 /
# 0x438234) i nie woła ColorDepend — napisy okien są zawsze 0xffffffff (+0x8c). Wcześniej port przyciemniał je
# w nieaktywnym oknie [dawny wniosek, błędny]; parametr `active` zostaje bez skutku.
static func af_text(ci: CanvasItem, pos: Vector2, s: String, _active := true) -> float:
	var f := OaUi.font("typewriter")
	if ci:
		f.draw_line(ci, pos, s, Vector2(1, 0), Color.WHITE)
	return f.width(s)

static func af_text_width(s: String) -> float:
	return float(int(OaUi.font("typewriter").width(s)))

# Domyślna szerokość GadTextButton bez SetWidth (0x1006c1af…0x1006c236) [kod]: szer. button_left + napis + button_right.
static func af_button_width(label: String) -> float:
	var Wd := "Graphics/Frontend/Window/"
	var l := OaUi.tex(Wd + "button_left")
	var r := OaUi.tex(Wd + "button_right")
	return (float(l.get_width()) if l else 16.0) + af_text_width(label) + (float(r.get_width()) if r else 16.0)

# GadCheckbox (AfEngine 0x1006c570): checkbox_check / checkbox_uncheck w (x, y), napis typewriter w
# (x + szer. obrazu, y + (wys. obrazu − wys. napisu) / 2) [kod]; zwraca prostokąt obrazu i napisu.
static func af_checkbox(ci: CanvasItem, pos: Vector2, label: String, on: bool, active := true) -> Rect2:
	var t := OaUi.tex("Graphics/Frontend/Window/" + ("checkbox_check" if on else "checkbox_uncheck"))
	var f := OaUi.font("typewriter")
	var w := float(t.get_width()) if t else 16.0
	var h := float(t.get_height()) if t else 16.0
	if ci:
		if t: ci.draw_texture(t, pos)
		f.draw_line(ci, pos + Vector2(w, int((h - f.height) / 2)), label, Vector2(1, 0), cc_color(0xffffffff if active else 0xffafafaf))
	return Rect2(pos, Vector2(w + f.width(label), h))

# GadImage::Render (0x100706a0) [kod]: wpis listy (+0x7d) — najpierw pasek zaznaczenia GadListboxEntry; flaga +0x99 —
# obraz wyśrodkowany w prostokącie gadżetu ((w − szer.)·0.5, (h − wys.)·0.5), inaczej w lewym górnym rogu.
static func af_image(ci: CanvasItem, t: Texture2D, r: Rect2, centred: bool) -> void:
	if t == null or ci == null:
		return
	var p := r.position
	if centred:
		p += ((r.size - t.get_size()) * 0.5)
	ci.draw_texture(t, p)

static func _bar(ci: CanvasItem, r: Rect2, active: bool) -> void:
	var bar := OaUi.tex("Graphics/Frontend/Window/listbox_bar")
	if bar == null or ci == null:
		return
	var col := cc_color(0xffffffff if active else 0xff9f9f9f)
	var bw := float(bar.get_width())
	var bh := float(bar.get_height())
	ci.draw_texture_rect_region(bar, Rect2(r.position.x, r.position.y, 5, r.size.y), Rect2(0, 0, 5, bh), col)
	ci.draw_texture_rect_region(bar, Rect2(r.position.x + 5, r.position.y, r.size.x - 10, r.size.y), Rect2(5, 0, bw - 10, bh), col)
	ci.draw_texture_rect_region(bar, Rect2(r.end.x - 5, r.position.y, 5, r.size.y), Rect2(bw - 5, 0, 5, bh), col)

# GadImageListbox (0x10070200: GadListbox styl 2) z GadHorizDragbar [kod]: wpisy obok siebie od pierwszego widocznego
# (CalculateList 0x10070e20 przy +0x8d = 0: x += szer. wpisu, widoczny, gdy prawa krawędź ≤ w); suwak poziomy
# (Render 0x1006d950: scroll_left, scroll_right, scrollbar_horiz, scrollbarmarker) w (−5, h + 2) obszaru, szer.
# w + 8 (RenderWindow 0x10074467…), ramka okna powiększona o wysokość suwaka + 2. sizes — rozmiar każdego wpisu;
# centred — flaga +0x99 wpisów. Znacznik: x + szer. lewej strzałki + (tor − szer. znacznika)·wartość (Render
# 0x1006db59…0x1006dbae) [kod, Etap 257].
static func af_hlist(ci: CanvasItem, pos: Vector2, w: float, h: float, texs: Array, sizes: Array, sel: int, first: int,
		centred: bool, active := true) -> Dictionary:
	var Wd := "Graphics/Frontend/Window/"
	var lt := OaUi.tex(Wd + "scroll_left")
	var rt := OaUi.tex(Wd + "scroll_right")
	var tr := OaUi.tex(Wd + "scrollbar_horiz")
	var mk := OaUi.tex(Wd + "scrollbarmarker")
	var dbh := float(lt.get_height()) if lt else 16.0
	var c := af_window(ci, pos, w, h + dbh + 2, 2, "", true, 0x7f101010) if ci else af_content(2, pos)
	var rows := []
	var x := 0.0
	var i := maxi(0, first)
	while i < texs.size():
		var sz: Vector2 = sizes[i]
		if x + sz.x > w:
			break
		var r := Rect2(c.x + x, c.y, sz.x, sz.y)
		if i == sel:
			_bar(ci, r, active)
		af_image(ci, texs[i], r, centred)
		rows.append([i, r])
		x += sz.x
		i += 1
	var sx := c.x - 5
	var sy := c.y + h + 2
	var sw := w + 8
	var bw := float(lt.get_width()) if lt else 16.0
	if ci:
		if tr: ci.draw_texture_rect(tr, Rect2(sx + bw, sy, sw - 2 * bw, dbh), true)
		if lt: ci.draw_texture(lt, Vector2(sx, sy))
		if rt: ci.draw_texture(rt, Vector2(sx + sw - bw, sy))
		if mk:
			var span := sw - 2 * bw - float(mk.get_width())
			# Etap 164: znacznik według zaznaczenia — pasek i lista są sprzężone (GadListbox callback 0x10071250: wpis
			# round(w·(n − 1)), Etap 123) [kod]; zrzut z Wine (lista medali, 2 wpisy bez przewijania, zaznaczony drugi):
			# znacznik na końcu toru [pomiar]. Wcześniej port liczył go z pierwszego widocznego wpisu.
			var t := clampf(float(sel) / float(texs.size() - 1), 0.0, 1.0) if texs.size() > 1 and sel >= 0 else 0.0
			ci.draw_texture(mk, Vector2(sx + bw + floorf(span * t), sy))
	return {"rows": rows, "visible": rows.size(), "left": Rect2(sx, sy, bw, dbh), "right": Rect2(sx + sw - bw, sy, bw, dbh),
		"area": Rect2(c, Vector2(w, h))}

# GadTextbox (0x10073750: GadListbox styl 2, wiersze GadText) [kod]; dzielenie tekstu na wiersze — po słowach do
# szerokości pola (AppendText — niżej, Etap 117; dawne uproszczenie nieaktualne, audyt Etap 221). Bez suwaka: zwykłe okno styl 2.
# GadTextbox::AppendText (AfEngine 0x100737e0…0x10073a95) [kod, Etap 117]: tekst dzielony na wiersze po „\n”, z końca
# wiersza zdejmowane „\n” i „\r” (wiersz z samego „\n” → „ ”); przy zawijaniu (+0x98) wiersz szerszy od listy (+0x60,
# GtFont::GetStringWidth) łamany zachłannie po spacjach (strchr ' '): przy każdej spacji mierzony początek wiersza do
# niej, a gdy przekracza szerokość — poprzednia spacja zamieniana na „\n”; wynik dzielony ponownie (rekurencja), więc
# kolejne spacje (także podwójne) zostają w tekście, a słowo dłuższe niż lista nie jest dzielone. Bez zawijania
# szerokość listy rośnie do najszerszego wiersza (0x10073a6d…) [kod] — w grze dotyczy podpowiedzi (af_tooltip); pola
# z zawijaniem tego nie robią.
static func wrap_words(s: String, width: float) -> Array:
	var f := OaUi.font("typewriter")
	var out := []
	for para in s.replace("\r\n", "\n").replace("\r", "\n").split("\n"):
		var line := ""
		var started := false
		for word in para.split(" ", true):
			var t := word if not started else line + " " + word
			if started and line != "" and f.width(t) > width:
				out.append(line)
				line = word
			else:
				line = t
			started = true
		out.append(line if line != "" else " ")
	return out

# Podpowiedź (Dogfighter.exe: menu główne 0x4097dc…0x4098e9, pokój malowania 0x4192b1…, edytor domu 0x424b05…) [kod]:
# GadTextbox 50 × 10 w (0, 0) bez zawijania z +0x8c = 1, SetText, tło +0x70 = 0xf0111120; AppendText (0x10073a6d)
# poszerza listę do najszerszego wiersza, a przy +0x8c wysokość do sumy wysokości wierszy — oba tylko w górę, więc
# najmniej 50 × 10 [kod, Etap 120]. Położenie: mysz + (28, 10); dół > 470 → y = 470 − h; prawa > 630 → x −= 40 + w.
# Pojawia się po 1 s bez wejścia (+0x4ac = 1.0, 0x409539; licznik +0x4b0 += dt, zerowany przy zdarzeniu 0x409751).
# Czcionka (Etap 121): wiersze GadTextbox to GadText, które bez własnej czcionki biorą typewriter (SetText
# 0x10072f81: GetFont(2, "graphics\\fonts\\typewriter.fnt")) [kod]; system*.fnt nie występuje w żadnym pliku gry.
# Etap 257 [kod]: tło okna stylu 0 to Fill(+0x70, x, y, w, h) dokładnie na prostokącie gadżetu (RenderWindow
# 0x10074aeb…0x10074b01), wiersze GadText od (0, 0) co GetStringHeight("Mj") = 11 px, wysokość = suma wysokości wierszy
# (0x10073aa1…) — bez marginesu (wcześniej port: margines 2 × 1 px i wiersze co 10 px — dawny wniosek).
static func af_tooltip(ci: CanvasItem, mouse: Vector2, text: String) -> void:
	var f := OaUi.font("typewriter")
	var lines := text.split("\n")
	var w := 50.0
	for l in lines:
		w = maxf(w, f.width(l))
	var lh := f.string_height("Mj")
	var h := maxf(10.0, lh * lines.size())
	var pos := mouse.floor() + Vector2(28, 10)
	if pos.y + h > 470:
		pos.y = 470 - h
	if pos.x + w > 630:
		pos.x -= 40 + w
	ci.draw_rect(Rect2(pos, Vector2(w, h)), cc_color(0xf0111120))
	var yy := pos.y
	for l in lines:
		f.draw_line(ci, Vector2(pos.x, yy), l, Vector2(1, 0), Color.WHITE)
		yy += lh

static func af_textbox(ci: CanvasItem, pos: Vector2, w: float, h: float, lines: Array, first: int, dragbar: bool,
		active := true) -> Dictionary:
	# SetText (0x100737b0) wybiera pierwszy wiersz ([+0x34](1, 0)) — pasek zaznaczenia na pierwszym wierszu [kod],
	# widoczny w oryginale (Etap 87); pole bez fokusu — pasek 0xff9f9f9f
	if dragbar:
		return af_listbox(ci, pos, w, h, lines, 0, first, active)
	var c := af_window(ci, pos, w, h, 2, "", true, 0x7f101010)
	var f := OaUi.font("typewriter")
	var y := 0.0
	var i := maxi(0, first)
	while i < lines.size() and y + f.height + 1 <= h:
		f.draw_line(ci, c + Vector2(0, y), String(lines[i]), Vector2(1, 0), Color.WHITE)
		y += f.height + 1
		i += 1
	return {"area": Rect2(c, Vector2(w, h))}

# Etap 226 (R64): edycja jak GadTextEdit::Input (0x10073540) [kod] — zdarzenie 4 (znak): dopisanie na końcu, gdy długość
# < +0xac i walidator +0xbc przepuszcza (zakres liczbowy +0x1d0…+0x1d4 przy +0x1cc); zdarzenia 1 / 2 (klawisz):
# DIK_BACK (0x0e) usuwa ostatni znak, DIK_RETURN (0x1c) — powiadomienie 0xa (zatwierdzenie); zdarzenie 3 kod 1 —
# powiadomienie 9. Kursor zawsze na końcu, bez strzałek, Home / End, Delete, zaznaczania, schowka i usuwania słowa.
# Port: ukryty LineEdit Godota z odfiltrowanymi klawiszami i kursorem na końcu [uproszczenie: walidator — filtry pól].
static func gad_text_edit(e: LineEdit) -> void:
	e.context_menu_enabled = false
	e.shortcut_keys_enabled = false
	e.selecting_enabled = false
	e.middle_mouse_paste_enabled = false
	e.drag_and_drop_selection_enabled = false
	e.virtual_keyboard_enabled = false
	e.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventKey and ev.pressed:
			var k: int = (ev as InputEventKey).keycode
			if k in [KEY_LEFT, KEY_RIGHT, KEY_HOME, KEY_END, KEY_DELETE, KEY_UP, KEY_DOWN, KEY_PAGEUP, KEY_PAGEDOWN] \
					or (k == KEY_BACKSPACE and ((ev as InputEventKey).ctrl_pressed or (ev as InputEventKey).alt_pressed)):
				e.accept_event()
			e.caret_column = e.text.length())
	e.text_changed.connect(func(_s): e.caret_column = e.text.length())

# GadTextEdit (0x100731b0, Initialize 0x10073270: wysokość 10, tło 0x7f000000; Render 0x10073330) [kod]: tło
# Fill w obszarze, napis typewriter. Etap 254 — Render z kodu:
# - pole aktywne: gdy szerokość napisu ≥ w − 4, pomijane są pierwsze znaki, aż reszta będzie węższa (0x100733c1…
#   0x100733ff — widać koniec tekstu); napis 0xffffffff; kursor Fill(x + szer. napisu + 2, y, 1, wys. pola) w trybie
#   alfa, kolor 0x00ffffff z alfą +0xb8, która rośnie o 8 w każdej klatce rysowania (bajt, zawija się) (0x10073401…);
# - pole nieaktywne: napis szerszy od pola obcinany od końca, aż się zmieści (0x10073458…0x100734d0); kolor
#   0x7fffffff (0x100734e0).
# Wcześniej port: cały napis biały, kursor miga co 400 ms w x + szer. + 1 (dawny wniosek).
static func af_textedit(ci: CanvasItem, pos: Vector2, w: float, text: String, focused: bool) -> Rect2:
	var r := Rect2(pos, Vector2(w, 10))
	ci.draw_rect(r, cc_color(0x7f000000))
	var f := OaUi.font("typewriter")
	var shown := text
	if focused:
		while shown != "" and f.width(shown) >= w - 4.0:
			shown = shown.substr(1)
		f.draw_line(ci, pos, shown, Vector2(1, 0), Color.WHITE)
		var a := float((Engine.get_frames_drawn() * 8) % 256) / 255.0
		ci.draw_rect(Rect2(pos.x + f.width(shown) + 2, pos.y, 1, 10), Color(1, 1, 1, a))
	else:
		while shown != "" and f.width(shown) > w:
			shown = shown.substr(0, shown.length() - 1)
		f.draw_line(ci, pos, shown, Vector2(1, 0), cc_color(0x7fffffff))
	return r

# Pliki układu Game\Layout\<nazwa>.txt (AfWindow::LoadLayout 0x10075120) [kod]: „# Klasa”, „xywh x y w h”, „rw w”, „!”
# kończy opis węzła; wcięcie = zagnieżdżenie. Czytane przez OaUi.read — pakiet języka nadpisuje plik z Resource
# (Polski: MmLogin, MmOptions, MmMultiplayer — Etap 87). Wynik: {"cls", "xywh": [x, y, w, h], "rw", "kids": [...]}.
static var _layouts := {}
static func layout(name: String) -> Dictionary:
	if _layouts.has(name):
		return _layouts[name]
	var root := {}
	var data := OaUi.read("Game/Layout/%s.txt" % name)
	if not data.is_empty():
		var stack: Array = []   # [wcięcie, węzeł]
		var cur: Dictionary = {}
		for raw in data.get_string_from_ascii().replace("\r", "").split("\n"):
			var t := raw.strip_edges()
			if t.begins_with("#"):
				var depth := raw.length() - raw.lstrip(" \t").length()
				var node := {"cls": t.substr(1).strip_edges(), "xywh": [0, 0, 0, 0], "rw": 0, "kids": []}
				while not stack.is_empty() and int(stack[-1][0]) >= depth:
					stack.pop_back()
				if stack.is_empty():
					if root.is_empty():
						root = node
				else:
					stack[-1][1]["kids"].append(node)
				stack.append([depth, node])
				cur = node
			elif t.begins_with("xywh") and not cur.is_empty():
				var v := t.substr(4).split(" ", false)
				if v.size() >= 4:
					cur["xywh"] = [int(v[0]), int(v[1]), int(v[2]), int(v[3])]
			elif t.begins_with("rw") and not cur.is_empty():
				cur["rw"] = int(t.substr(2).strip_edges())
	_layouts[name] = root
	return root

# Okno otwarte przez NfMain::ForceActiveWindow(okno, 1) jest zawsze ustawiane na środku ekranu według rozmiaru ramki
# z RenderWindow (0x10047555…0x100475c0) [kod] — położenie z pliku układu nie ma znaczenia, liczy się rozmiar
# (zrzut z oryginału, Etap 87: MmLogin w (150, 91) przy układzie Polski 315×250).
static func af_layout_window(name: String, w: float, h: float) -> Array:
	var L := layout(name)
	if not L.is_empty():
		w = L["xywh"][2]
		h = L["xywh"][3]
	return [af_centered(1, w, h), w, h]

# Kody kolorów tekstu ¤N — GtFont::Print (Cc.dll 0x1003ee20, tablice 0x1003ef84 / 0x1003f008) [kod, Etap 112]:
# 0xa4 + znak → SetColor (ARGB): '1' 0xffffef00, '2' 0xff4f4f4f, '3' 0xffafafaf, '5' 0xffefef00, każdy inny (także '4'
# i '0') biały; 0xa4 na końcu napisu nic nie rysuje. Bajty 0x01…0x08 też ustawiają kolor: czerwony, zielony,
# niebieski, żółty, purpurowy, turkusowy, biały, 0xffafafaf. GetStringWidth (0x1003f040) pomija 0xa4 z następnym
# znakiem. Zgodne z pomiarem Etapu 87 (¤3 szary, ¤4 biały, ¤5 żółty).
const CC_TEXT := {"1": 0xffffef00, "2": 0xff4f4f4f, "3": 0xffafafaf, "5": 0xffefef00}
const CC_CTRL := [0xffff0000, 0xff00ff00, 0xff0000ff, 0xffffff00, 0xffff00ff, 0xff00ffff, 0xffffffff, 0xffafafaf]
static func cc_text_color(code: String) -> Color:
	return cc_color(CC_TEXT.get(code, 0xffffffff))

# GadImage jako okno (konstruktor z ostatnim argumentem 1 — zdjęcie pilota 0x40f41a, duży medal 0x40fdde) ma ramkę
# stylu 2 (zrzut z oryginału, Etap 87); obraz w obszarze okna, wyśrodkowany przy +0x99.
static func af_framed_image(ci: CanvasItem, pos: Vector2, w: float, h: float, t: Texture2D, centred: bool) -> Vector2:
	var c := af_window(ci, pos, w, h, 2)
	af_image(ci, t, Rect2(c, Vector2(w, h)), centred)
	return c

# GadCounter (AfEngine 0x1006cb70…0x1006d15b) [kod]: licznik z cyframi na „bębnach”.
# - konstruktor (wartość, cyfr, x, y): szerokość 8·cyfr, wysokość 10, wyświetlana = docelowa = wartość;
# - Count(v) (0x1006cdd0): nowa wartość docelowa; licznik powiązany Affect(inny, flaga) dostaje tę samą zmianę;
# - Refresh co 10 ms (NfTimeDependant, +0x90 = 10): gdy wyświetlana ≠ docelowa — wyświetlana += ftol(0.008·różnica)
#   ± 3 (bez przeskoczenia celu), bęben cyfry k = fmod(|wyświetlana|/10^k, 10), prędkość bębna = (k nieparzyste ? k : −k)·0.5;
#   po dojściu do celu — sprężyna: v += (cyfra − bęben), v·0.97, bęben += 0.1·v (mod 10);
# - Render (0x1006cfe0): tło „pos” (wartość ≥ 0) albo „neg” w (x, y) + przesunięcie, „back” zawsze, cyfry z obrazu
#   `digits` (16×128): cyfra k w (x + 8k, y), wycinek x 0…7, y bęben·11 … bęben·11 + 10.
class Counter extends RefCounted:
	var shown := 0
	var target := 0
	var digits := 4
	var drum: Array = []
	var vel: Array = []
	var affect: Counter = null
	var acc := 0.0
	func _init(value: int, n: int) -> void:
		shown = value
		target = value
		digits = maxi(1, n)
		var v := absi(value)
		drum.resize(digits)
		vel.resize(digits)
		for k in range(digits - 1, -1, -1):
			drum[k] = float(v % 10)
			vel[k] = 0.0
			v /= 10
	func count(v: int) -> void:
		if affect:
			affect.count(affect.target + (v - target))
		target = v
	func done() -> bool:
		return shown == target
	func step(dt: float) -> void:
		acc += dt
		while acc >= 0.01:
			acc -= 0.01
			_tick()
	func _tick() -> void:
		if shown != target:
			var nv := shown + int((target - shown) * 0.008)
			if target > shown:
				nv = mini(nv + 3, target)
			else:
				nv = maxi(nv - 3, target)
			shown = nv
			var x := absf(float(shown))
			for k in range(digits - 1, -1, -1):
				drum[k] = fmod(x, 10.0)
				vel[k] = (float(k) if k % 2 == 1 else -float(k)) * 0.5
				x *= 0.1
		else:
			var v := absi(shown)
			for k in range(digits - 1, -1, -1):
				vel[k] = (float(vel[k]) + float(v % 10) - float(drum[k])) * 0.97
				drum[k] = fmod(float(drum[k]) + float(vel[k]) * 0.1, 10.0)   # fmod z C zachowuje znak [kod: 0x1007baf0]
				v /= 10

static func af_counter(ci: CanvasItem, pos: Vector2, c: Counter, pos_tex := "", neg_tex := "", back_tex := "",
		pn_off := Vector2.ZERO, back_off := Vector2.ZERO) -> void:
	var Wd := "Graphics/Frontend/Window/"
	var bg := pos_tex if c.shown >= 0 else neg_tex
	if bg != "":
		var t := OaUi.tex(Wd + bg)
		if t: ci.draw_texture(t, pos + pn_off)
	if back_tex != "":
		var tb := OaUi.tex(Wd + back_tex)
		if tb: ci.draw_texture(tb, pos + back_off)
	var dt := OaUi.tex(Wd + "digits")
	if dt == null:
		return
	# Wycinek y = bęben·11 … bęben·11 + 10 (0x1006d0ee…0x1006d10d). Bęben bywa ujemny (fmod z C po odbiciu sprężyny),
	# a gtDirect3D nie ustawia ADDRESS — tekstura się zawija (WRAP): y < 0 czyta dół obrazu 16×128, gdzie wiersze
	# 121–127 są puste (Etap 254) [kod + pomiar obrazu]; wcześniej port brał fposmod(bęben, 10) i pokazywał dół „9”.
	var th := float(dt.get_height())
	for k in c.digits:
		var y0 := fposmod(float(c.drum[k]) * 11.0, th)
		var dst := pos + Vector2(8 * k, 0)
		var h1 := minf(10.0, th - y0)
		ci.draw_texture_rect_region(dt, Rect2(dst, Vector2(7, h1)), Rect2(0, y0, 7, h1))
		if h1 < 10.0:
			ci.draw_texture_rect_region(dt, Rect2(dst + Vector2(0, h1), Vector2(7, 10.0 - h1)), Rect2(0, 0, 7, 10.0 - h1))

class BitmapFont extends RefCounted:
	var glyphs := {}       # bajt → [Rect2, Texture2D]
	var hspace := 1
	var height := 8
	var polish := false    # czcionka ma stronę z polskimi literami (*_2.gti: typewriter, typewriter_small, aeroplane)
	var hires: Font = null # OaUi.HIRES_FONT

	func load(path_no_ext: String) -> void:
		var txt := OaUi.read(path_no_ext + ".fnt")
		var lines := txt.get_string_from_ascii().split("\n") if false else _latin1(txt).split("\n")
		for raw in lines:
			var l := raw.strip_edges()
			if l.begins_with(";") or l == "":
				continue
			if l.begins_with("HSpace"):
				hspace = int(l.get_slice("=", 1))
				continue
			if l.length() < 4 or l[0] != "'" or l[2] != "'":
				continue
			var parts := l.substr(3).replace("=", " ").split(" ", false)
			if parts.size() < 5:
				continue
			var code := l.unicode_at(1)
			if parts[4].ends_with("_2"):
				polish = true
			var t := OaUi.tex("Graphics/Fonts/" + parts[4])
			glyphs[code] = [Rect2(float(parts[0]), float(parts[1]), float(parts[2]), float(parts[3])), t]
			height = max(height, int(parts[3]))

	static func _latin1(b: PackedByteArray) -> String:
		var s := ""
		for x in b:
			s += char(x)
		return s

	# Bajty gry dla napisu w tej czcionce (Etap 120: jak GtFont::Print, Cc 0x1003ee20 → 0x1003f150) [kod]: polska
	# litera to bajt tablicy języka (PL_TABLE); czcionka bez strony polskiej (system*.fnt, digital_*) rysuje pod tym
	# bajtem swój znak ASCII („ś” → „$”, „ć” → „{”, „ł” → „[”, „ż” → „ü”), a dla bajtu bez znaku — Fill(kolor, x, y,
	# 4, 4) (GtScreen vtable+0x78) i przesunięcie o 4 + HSpace (0x1003f25e…0x1003f291). Do Etapu 120 port zamieniał
	# polskie litery na litery bez ogonków (dawne uproszczenie, usunięte).
	const FOLD := {"ą": "a", "ć": "c", "ę": "e", "ł": "l", "ń": "n", "ó": "o", "ś": "s", "ź": "z", "ż": "z",
		"Ą": "A", "Ć": "C", "Ę": "E", "Ł": "L", "Ń": "N", "Ó": "O", "Ś": "S", "Ź": "Z", "Ż": "Z"}
	func codes(s: String) -> PackedByteArray:
		var out := PackedByteArray()
		for ch in s:
			# polska litera spoza tablicy języka (tylko teksty portu przy innym języku) — bez ogonka [projekt własny]
			if FOLD.has(ch) and OaUi.language != "Polski":
				ch = FOLD[ch]
			var b := OaUi.to_game_bytes(ch)
			out.append(b[0] if b.size() > 0 else 32)
		return out

	func char_w(code: int) -> float:
		var g = glyphs.get(code)
		return (g[0].size.x if g else 4.0) + hspace

	# GtFont::GetStringHeight (Cc 0x1003f0e0): największa wysokość znaku napisu + 1 (0x1003f142) [kod]; odprawa
	# (FUN_00404510, 0x40451d…0x40454c) bierze krok wiersza = GetStringHeight("Mj") (napis 0x441418) [kod].
	func string_height(s: String) -> float:
		var h := 0.0
		for c in codes(s):
			var g = glyphs.get(c)
			if g:
				h = maxf(h, g[0].size.y)
		return h + 1.0

	func width(s: String) -> float:
		var w := 0.0
		for c in codes(s):
			w += char_w(c)
		return w

	# The line in the vector font at screen resolution (OaUi.HIRES_FONT); false: draw the bitmap.
	func _draw_hires(ci: CanvasItem, p: Vector2, s: String, ab: Vector2, col: Color) -> bool:
		var bx: Transform2D = OaUi.base_xform
		var sc := ab.length()
		var screen := bx.get_scale().x * sc   # screen pixels per game pixel
		if screen < 1.5 or absf(ab.y) > 0.0005 or OaDisplay.crisp:
			return false
		var w := width(s) * screen            # the bitmap line's width on screen
		var h := float(height) * screen
		if w <= 0.0:
			return true
		var px := maxi(6, int(round(h * 1.05)))
		var tw := hires.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if tw <= 0.0:
			return false
		var asc := hires.get_ascent(px)
		var desc := hires.get_descent(px)
		var o: Vector2 = bx * (p.floor() if absf(sc - 1.0) < 0.001 else p)
		ci.draw_set_transform_matrix(Transform2D(0.0, Vector2(w / tw, 1.0), 0.0, o.round()))
		ci.draw_string(hires, Vector2(0.0, round((h - asc - desc) * 0.5 + asc)), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		ci.draw_set_transform_matrix(OaUi.base_xform)
		return true

	# Jeden wiersz: początek p (lewy górny róg), wektor (a, b) = skala·(cos, sin).
	func draw_line(ci: CanvasItem, p: Vector2, s: String, ab := Vector2(1, 0), col := Color.BLACK) -> void:
		if hires and _draw_hires(ci, p, s, ab, col):
			return
		var adv := 0.0
		var sc := ab.length()
		var ang := atan2(ab.y, ab.x)
		# Etap 166: GtFont rysuje znak blitem bez obrotu w punkcie całkowitym (x, y to int — fild, Cc 0x1003f150…
		# 0x1003f225) [kod]; tekst pochylony (odprawa, ab ≈ (1, 0.01)) ma w grze proste litery i linię pisma
		# schodkami (zrzut z Wine) [pomiar]. Port: przy skali 1 znak bez obrotu, początek zaokrąglony w dół do
		# piksela gry (ftol obcina ku zeru, współrzędne ekranu dodatnie — jak floor [kod, Cc 0x1003f150…]); wcześniej obrót i ułamkowe położenie dawały przy
		# próbkowaniu „najbliższy” pochylone litery w części wierszy.
		var snap := absf(sc - 1.0) < 0.001
		for c in codes(s):
			var g = glyphs.get(c)
			var o := p + ab * adv
			var a := ang
			if snap:
				o = o.floor()
				a = 0.0
			if g and g[1]:
				ci.draw_set_transform_matrix(OaUi.base_xform * Transform2D(a, Vector2(sc, sc), 0.0, o))
				ci.draw_texture_rect_region(g[1], Rect2(Vector2.ZERO, g[0].size), g[0], col)
			elif g == null:
				# brak znaku w czcionce: kwadrat 4 × 4 w kolorze tekstu (GtScreen::Fill, Cc 0x1003f284) [kod]
				ci.draw_set_transform_matrix(OaUi.base_xform * Transform2D(a, Vector2(sc, sc), 0.0, o))
				ci.draw_rect(Rect2(0, 0, 4, 4), col)
			adv += char_w(c)
		ci.draw_set_transform_matrix(OaUi.base_xform)

	# Etap 166: układ tekstu jak FUN_00404510 (Dogfighter.exe) [kod] — przejście znak po znaku z buforem wyjścia:
	#  - '<' … '>' — znacznik: „img” bez '/' przed nim otwiera odnośnik (nazwa w apostrofach, bajt 0x1e w buforze,
	#    flagi +0x13 / +0x1b = 1, 0x404727…), „/img” zamyka (bajt 0x1f, +0x13 = 0, 0x4045c7…), „br” — nowy wiersz,
	#    szerokość 0, brak miejsca złamania; spacja albo CR tuż po '>' jest zjadana (0x4047f9…0x404853);
	#  - '\n' pomijany, '\r' → spacja (0x404869…0x404881); spacje nie są scalane;
	#  - spacja poza odnośnikiem (+0x13 = 0) to miejsce złamania: pozycja i szerokość przed nią (0x40488f…);
	#  - szerokość wiersza += szerokość znaku (0x4384b4); gdy > w: przy zapamiętanym miejscu — spacja → '\n',
	#    szerokość = szerokość − (szerokość przed spacją + szerokość spacji), miejsce = −1 (0x4048ee…0x404949);
	#    bez miejsca — poprzedni bajt bufora nadpisany '\n', indeks cofnięty (0x404aa0: następny znak go nadpisuje —
	#    bieżący i poprzedni znak znikają, szerokość nie maleje) — zachowanie kodu, przy zwykłych odprawach nieużywane.
	# Słowa jednego odnośnika nie łamią się więc między wierszami — odnośnik przechodzi w całości.
	# Wynik: wiersze, każdy to tablica [znak, nazwa odnośnika] (bajty 0x1e / 0x1f pominięte — nie mają szerokości).
	# nl_break — '\n' w tekście portu (zamiana <br> w tytułach) jako nowy wiersz [projekt własny: wejście portu].
	func layout_rich(s: String, w: float, nl_break := false) -> Array:
		var buf: Array = []
		var cur := 0.0
		var brk := -1
		var w_brk := 0.0
		var in_link := false
		var link := ""
		var eat_next := false
		var sp := char_w(32)
		var i := 0
		var n := s.length()
		while i < n:
			var c := s[i]
			if eat_next:
				eat_next = false
				if c == " " or c == "\r":
					i += 1
					continue
			if c == "<":
				var j := s.find(">", i)
				if j < 0:
					j = n
				var tag := s.substr(i + 1, j - i - 1)
				var tl := tag.to_lower()
				var k := tl.find("img")
				if k >= 0:
					if k > 0 and tl[k - 1] == "/":
						in_link = false
						buf.append(["\u001f", ""])
					else:
						var a := tag.find("'")
						var b := tag.find("'", a + 1) if a >= 0 else -1
						link = tag.substr(a + 1, b - a - 1) if b > a else ""
						in_link = true
						buf.append(["\u001e", ""])
				if tl.find("br") >= 0:
					buf.append(["\n", ""])
					cur = 0.0
					brk = -1
					eat_next = true
				i = j + 1
				continue
			if c == "\n":
				if nl_break:
					buf.append(["\n", ""])
					cur = 0.0
					brk = -1
				i += 1
				continue
			if c == "\r":
				c = " "
			buf.append([c, link if in_link else ""])
			if c == " " and not in_link:
				brk = buf.size() - 1
				w_brk = cur
			cur += char_w(codes(c)[0])
			if cur > w:
				if brk >= 0:
					buf[brk] = ["\n", ""]
					cur = cur - (w_brk + sp)
					brk = -1
				else:
					buf.resize(max(buf.size() - 2, 0))
			i += 1
		var lines: Array = [[]]
		for e in buf:
			if e[0] == "\n":
				lines.append([])
			elif e[0] != "\u001e" and e[0] != "\u001f":
				lines[-1].append(e)
		return lines

	func wrap_text(s: String, w: float) -> PackedStringArray:
		var out := PackedStringArray()
		for l in layout_rich(s, w, true):
			var t := ""
			for e in l:
				t += e[0]
			out.append(t)
		return out

	func draw_text(ci: CanvasItem, p: Vector2, s: String, w: float, ab := Vector2(1, 0), col := Color.BLACK) -> Vector2:
		# Etap 166: krok wiersza jak FUN_00404510 — GetStringHeight("Mj") [kod] (wcześniej: najwyższy znak czcionki)
		var down := Vector2(-ab.y, ab.x) * string_height("Mj")
		var q := p
		for line in wrap_text(s, w):
			draw_line(ci, q, line, ab, col)
			q += down
		return q
