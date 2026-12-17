# Etap 300 (E10): ekran „Kampania” OpenAirfix Rozszerzonego [rozszerzenie]
#
# Wg makiety (docs/E10_INTERFEJS_USTALENIA.md, pkt 12–13): lista kampanii (Alianci, Oś; Pearl Harbor — wkrótce),
# misje wybranej kampanii 1–10 (ukończone z medalem — można powtórzyć, następna, zablokowane), odprawa wybranej misji
# (nazwa, tekst, cele, maszyny dozwolone w misji) i start. Dane misji z plików odpraw gry gracza (frontend.briefing,
# Game/Missions/Briefing/<strona><n>.brf) — w czasie gry, nic nie trafia do repozytorium. „Pełna odprawa” (Etap 307)
# to widok w stylu E10 zamiast starej książki odprawy: cały tekst (TEXT + TXT2), zdjęcia z odnośników <img 'nazwa'>
# (klik w podkreślony tekst zmienia zdjęcie, na start pierwszy odnośnik — jak w oryginale), cele i wybór maszyny. Postęp jak w oryginale (profil pilota:
# ALMI / AXMI), start przez frontend._start (te same argumenty misji co ekran wyboru misji).
extends OaMenuExt
class_name OaCampaignExt

const CAMPS := [
	["allied", "Alianci", "Allies", "RAF i USAAF", "RAF and USAAF", ["e9e2cc", "26407e", "b3202a"], ["4c5a3a", "2b3a4e"]],
	["axis", "Oś", "Axis", "Luftwaffe i Regia Aeronautica", "Luftwaffe and Regia Aeronautica", ["f1ecdc", "1d1d1d", "f1ecdc"], ["5a5a4a", "3a3a30"]],
	["pearl", "Pearl Harbor", "Pearl Harbor", "Strona japońska — w basenie tropikalnym", "Japanese side — in the tropical pool", ["f1ecdc", "f1ecdc", "b3202a"], ["2e6a7e", "3d5d4a"]],
]
const ICON3 := {
	"lock": "M6 11h12v10H6zM8 11V7a4 4 0 018 0v4",
	"medal": "M12 3a6 6 0 100 12 6 6 0 000-12zM8 14l-2 8 6-3 6 3-2-8",
	"bookb": "M3 5c3-1 6-1 9 1 3-2 6-2 9-1v14c-3-1-6-1-9 1-3-2-6-2-9-1zM12 6v14",
	"back": "M15 5l-7 7 7 7",
	"goal": "M12 3v4M12 17v4M3 12h4M17 12h4M12 8a4 4 0 100 8 4 4 0 000-8z",
	"goal2": "M12 3l2.5 5 5.5.8-4 3.9.9 5.5L12 15.6 7.1 18.2 8 12.7 4 8.8l5.5-.8z",
}

var camp := 0
var sel := 1
var brief_scroll := 0
var _zones: Array = []
var _hz := -1
var full := false          # Etap 307: pełna odprawa w stylu E10
var full_scroll := 0
var full_photo := ""
var _full_first := ""

var oa_dub := preload("res://scripts/dubbing.gd").new()

func _ready() -> void:
	add_child(oa_dub)
	oa_dub.changed.connect(queue_redraw)
	visibility_changed.connect(_dub_visibility)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_common()

func _icon_path(name: String) -> String:
	return String(ICON3.get(name, ICON.get(name, "")))

func open(side := "") -> void:
	if side == "":
		side = String(fe.get("side")) if fe else "allied"
	camp = 1 if side == "axis" else 0
	sel = _max(camp)
	brief_scroll = 0
	full = false
	queue_redraw()
	if OS.has_environment("OA_CAMP_FULL"):   # test Etapu 314: pełna odprawa od razu (odczyt dubbingu), OA_CAMP_SHOT=zrzut.png po 3 s
		(func():
			act("fullbrief")
			if OS.has_environment("OA_CAMP_SHOT"):
				await get_tree().create_timer(3.0).timeout
				get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_CAMP_SHOT"))
				OaDisplay.quit(get_tree())).call_deferred()

func _sd(c: int) -> String:
	return String(CAMPS[c][0])

func _prog(c: int) -> int:
	if c > 1 or fe == null:
		return 0
	return int((fe.get("progress") as Dictionary)[_sd(c)])

func _done_all(c: int) -> bool:
	return c <= 1 and fe != null and bool((fe.get("done") as Dictionary)[_sd(c)])

func _max(c: int) -> int:
	if c > 1:
		return 0
	return 10 if _done_all(c) else mini(_prog(c) + 1, 10)

func _brief(c: int, n: int) -> Dictionary:
	if c > 1 or fe == null:
		return {}
	return fe.call("briefing", _sd(c), n)

static func clean(s: String) -> String:
	var re := RegEx.new()
	re.compile("<img\\s*'(next_page|prev_page)'>.*?</img>")
	s = re.sub(s, "", true)
	re.compile("</?img[^>]*>")
	s = re.sub(s, "", true)
	return s.replace("<br>", "\n").replace("\r", "").strip_edges()

func _title(n: int) -> String:
	var t := clean(String(_brief(camp, n).get("NAME", ""))).replace("\n", " ")
	return t if t != "" else L("Misja %d", "Mission %d") % n

# ------------------------------------------------------------------ rysowanie

func _z(r: Rect2, act: String, arg = null) -> void:
	_zones.append([r, act, arg])

func _hot(act: String, arg = null) -> bool:
	return _hz >= 0 and _hz < _zones.size() and _zones[_hz][1] == act and _zones[_hz][2] == arg

func _btn(r: Rect2, label: String, act: String, red := false, px := 24, icon := "") -> void:
	_z(r, act)
	var hot := _hot(act)
	if red:
		_vgrad(_rect_pts(r), Color("d14334") if hot else Color("c3362a"), Color("7c160f"))
		draw_rect(r, Color("e1685b"), false, maxf(1.0, 2 * _s))
	else:
		_vgrad(_rect_pts(r), Color("6a7650") if hot else Color("2b3122"), Color("2b3122"))
		draw_rect(r, Color("e3c97e") if hot else Color("6f7852"), false, maxf(1.0, 2 * _s))
	var f := f_osw_b if red else f_osw
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(px)).x
	var iw := (fs(px) + 10 * _s) if icon != "" else 0.0
	var x0 := r.position.x + (r.size.x - tw - iw) * 0.5
	if icon != "":
		_draw_icon(icon, Vector2(x0 + fs(px) * 0.5, r.get_center().y), fs(px), Color("fff3e0") if red else Color("ece0bb"), icon == "play")
	_text(f, Vector2(x0 + iw, r.get_center().y + fs(px) * 0.36), label, fs(px), Color("fff3e0") if red else Color("ece0bb"))

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.66))
	_draw_top()
	if full and camp <= 1:
		_draw_full()
	else:
		_draw_camps()
		_draw_missions()
		_draw_brief()
	_draw_keys()

func _draw_top() -> void:
	var r := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.end.y), Vector2(size.x, r.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	_btn(R(36, 26, 236, 52), L("Menu główne", "Main menu"), "back", false, 22, "back")
	_draw_icon("plane", P(326, 52), fs(58), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(372, 66), L("Kampania", "Campaign"), fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(650, 64), L("Kampanie oryginalne i nowe z Rozszerzonego", "Original campaigns and new ones from Extended"), fs(18), Color("d2c8a6"))
	var pilot := String(fe.get("pilot")) if fe else ""
	if pilot != "":
		var t := "Pilot: " + pilot
		var w := f_bar_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x
		_draw_icon("pilot", P(1880, 52) - Vector2(w + 22 * _s, 0), fs(26), Color("ece0bb"))
		_text(f_bar_b, P(1880, 59) - Vector2(w, 0), t, fs(18), Color("e3dabd"))

func _draw_camps() -> void:
	_italic(f_osw_b, P(40, 166), L("Kampanie", "Campaigns"), fs(32), Color("f1e8cf"))
	for i in CAMPS.size():
		var c: Array = CAMPS[i]
		var r := R(40, 184 + i * 212, 470, 196)
		_z(r, "camp", i)
		var on := camp == i
		_shadow(r, 8)
		var g := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		draw_polygon(g, PackedColorArray([Color(c[6][0]), Color(c[6][1]), Color(c[6][1]), Color(c[6][0])]))
		var dark := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
		draw_polygon(dark, PackedColorArray([Color(0.06, 0.07, 0.04, 0.88), Color(0.06, 0.07, 0.04, 0.25), Color(0.06, 0.07, 0.04, 0.25), Color(0.06, 0.07, 0.04, 0.88)]))
		var rc := r.position + Vector2(r.size.x - 66 * _s, 66 * _s)
		draw_circle(rc, 46 * _s, Color(c[5][0]))
		draw_circle(rc, 31 * _s, Color(c[5][1]))
		draw_circle(rc, 16 * _s, Color(c[5][2]))
		var soon := i > 1
		_text(f_bar_b, r.position + Vector2(22, 34) * _s, L("KAMPANIA ROZSZERZONA", "EXTENDED CAMPAIGN") if soon else L("KAMPANIA ORYGINALNA", "ORIGINAL CAMPAIGN"), fs(13), Color("d2c8a6"))
		_italic(f_osw_b, r.position + Vector2(22, 78) * _s, L(c[1], c[2]), fs(38), Color("f3e5bd"))
		_text(f_bar, r.position + Vector2(22, 106) * _s, _clip(f_bar, L(c[3], c[4]) + ("" if soon else L(" — 10 misji", " — 10 missions")), fs(15), 320 * _s), fs(15), Color("e2d7b8"))
		var p := _prog(i)
		var ptxt := L("liczba misji do ustalenia", "missions to be decided") if soon else ("%d / 10" % (10 if _done_all(i) else p))
		_text(f_bar_b, r.position + Vector2(22, 152) * _s, L("Postęp", "Progress"), fs(14), Color("f3e5bd"))
		var pw := f_bar_b.get_string_size(ptxt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(14)).x
		_text(f_bar_b, Vector2(r.end.x - 22 * _s - pw, r.position.y + 152 * _s), ptxt, fs(14), Color("f3e5bd"))
		var bar := Rect2(r.position + Vector2(22, 162) * _s, Vector2(r.size.x - 44 * _s, 10 * _s))
		draw_rect(bar, Color(0, 0, 0, 0.45))
		var frac := 0.0 if soon else (1.0 if _done_all(i) else p / 10.0)
		if frac > 0:
			_vgrad(_rect_pts(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y))), Color("f2d27a"), Color("c99a2e"))
		if soon:
			var tag := L("WKRÓTCE", "SOON")
			var tw := f_bar_b.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(13)).x
			var tr := Rect2(Vector2(r.end.x - tw - 36 * _s, r.position.y + 118 * _s), Vector2(tw + 20 * _s, 22 * _s))
			draw_rect(tr, Color("8a7a4a"))
			_text(f_bar_b, tr.position + Vector2(10, 16) * _s, tag, fs(13), Color("fff8e4"))
		draw_rect(r, Color("e3c97e") if on else (Color("8e9478") if _hot("camp", i) else Color("23281a")), false, maxf(1.0, 3 * _s))

func _draw_missions() -> void:
	var pr := R(540, 136, 640, 838)
	_shadow(pr, 12)
	_paper(pr)
	for v in [Vector2(10, 10), Vector2(625, 10), Vector2(10, 823), Vector2(625, 823)]:
		_rivet(P(545 + v.x, 141 + v.y))
	_italic(f_osw_b, P(566, 186), L("Misje", "Missions") if camp <= 1 else L("Misje — wkrótce", "Missions — soon"), fs(34), C_RED)
	_text(f_bar, P(700 if camp <= 1 else 830, 184), L("Ukończone misje można powtórzyć", "Completed missions can be replayed"), fs(15), Color("5a5440"))
	if camp > 1:
		_text(f_bar, P(566, 240), L("Kampania w przygotowaniu: gracz po stronie japońskiej, cele w basenie", "Campaign in preparation: Japanese side, targets in the tropical pool"), fs(16), C_INK2)
		_text(f_bar, P(566, 266), L("tropikalnym (m.in. lotniskowiec). Liczba misji — do ustalenia.", "pool (including the aircraft carrier). Number of missions to be decided."), fs(16), C_INK2)
		return
	var mx := _max(camp)
	for n in range(1, 11):
		var r := R(566, 204 + (n - 1) * 74, 588, 66)
		var done := n < mx or _done_all(camp)
		var avail := n == mx and not _done_all(camp)
		var locked := n > mx
		if not locked:
			_z(r, "mission", n)
		var s := sel == n
		var bgc := Color("f8eccb") if s else (Color(1, 0.98, 0.93, 0.35) if locked else (Color(1, 0.98, 0.93, 0.95) if _hot("mission", n) else Color(1, 0.98, 0.93, 0.7)))
		draw_rect(r, bgc)
		draw_rect(r, Color("c99a2e") if s else (C_GREEN if avail else Color("c9b98d")), false, maxf(1.0, 2 * _s))
		var cc := r.position + Vector2(36, 33) * _s
		draw_circle(cc, 22 * _s, Color("5a5440") if done else (C_GREEN if avail else Color("b3a57c")))
		_text(f_osw, cc + Vector2(-30, 8) * _s, str(n), fs(22), Color("fff8e4"), HORIZONTAL_ALIGNMENT_CENTER, 60 * _s)
		var fg := Color("8a8066") if locked else C_INK
		_text(f_osw, r.position + Vector2(72, 30) * _s, _clip(f_osw, _title(n), fs(21), 450 * _s), fs(21), fg)
		var st := L("Ukończona · medal", "Completed · medal") if done else (L("Następna misja", "Next mission") if avail else L("Zablokowana", "Locked"))
		_text(f_bar, r.position + Vector2(72, 52) * _s, st, fs(13), C_GREEN if avail else Color("6a6248"))
		if done:
			_draw_icon("medal", r.position + Vector2(r.size.x / _s - 30, 33) * _s, fs(30), Color("c99a2e"), false, 1.8)
		elif locked:
			_draw_icon("lock", r.position + Vector2(r.size.x / _s - 30, 33) * _s, fs(24), Color("8f825f"), false, 2.0)

func _draw_brief() -> void:
	var r := R(1214, 136, 666, 838)
	_shadow(r, 12)
	_metal(r)
	for v in [Vector2(10, 10), Vector2(651, 10), Vector2(10, 823), Vector2(651, 823)]:
		_rivet(P(1219 + v.x, 141 + v.y))
	if camp > 1:
		_italic(f_osw_b, P(1242, 200), "Pearl Harbor", fs(38), Color("f3e5bd"))
		_text(f_bar, P(1242, 240), L("Wkrótce.", "Coming soon."), fs(18), C_CREAM)
		_btn(R(1242, 874, 610, 76), L("Wstecz", "Back"), "back", false, 26)
		return
	var b := _brief(camp, sel)
	var done := sel < _max(camp) or _done_all(camp)
	_text(f_bar_b, P(1242, 172), "%s %d · %s" % [L("MISJA", "MISSION"), sel, L(CAMPS[camp][1], CAMPS[camp][2]).to_upper()], fs(13), Color("c8bf9f"))
	_italic(f_osw_b, P(1242, 214), _clip(f_osw_b, _title(sel), fs(34), 600 * _s), fs(34), Color("f3e5bd"))
	# teczka odprawy
	var pr := R(1242, 232, 610, 336)
	draw_rect(Rect2(pr.position + Vector2(4, 6) * _s, pr.size), Color(0, 0, 0, 0.35))
	_paper(pr)
	var stamp := L("UKOŃCZONA", "COMPLETED") if done else L("ŚCIŚLE TAJNE", "TOP SECRET")
	var sw := f_type.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(16)).x
	var sr := Rect2(Vector2(pr.end.x - sw - 40 * _s, pr.position.y + 14 * _s), Vector2(sw + 20 * _s, 28 * _s))
	draw_rect(sr, C_RED, false, maxf(1.0, 2 * _s))
	_text(f_type, sr.position + Vector2(10, 20) * _s, stamp, fs(16), C_RED)
	var txt := clean(String(b.get("TEXT", "")))
	var t2 := clean(String(b.get("TXT2", "")))
	if t2 != "":
		txt += "\n\n" + t2
	if txt == "":
		txt = L("Brak odprawy w danych gry.", "No briefing in the game data.")
	var lines := _wrap(f_type, txt, fs(16), pr.size.x - 44 * _s)
	var per := int((pr.size.y - 64 * _s) / (24 * _s))
	brief_scroll = clampi(brief_scroll, 0, maxi(0, lines.size() - per))
	_z(pr, "brief_area")
	for i in mini(per, lines.size() - brief_scroll):
		_text(f_type, pr.position + Vector2(22, 66 + i * 24) * _s, lines[brief_scroll + i], fs(16), C_INK)
	if lines.size() > per:
		_text(f_bar, Vector2(pr.end.x - 230 * _s, pr.end.y - 10 * _s), L("kółko myszy — dalej (%d/%d)", "mouse wheel — more (%d/%d)") % [brief_scroll + per, lines.size()], fs(12), Color("6a6248"))
	# cele (PRIM / SCND)
	var y := 600.0
	for g in [["goal", L("Cel główny", "Primary goal"), String(b.get("PRIM", ""))], ["goal2", L("Cel dodatkowy", "Secondary goal"), String(b.get("SCND", ""))]]:
		var gt := clean(String(g[2])).replace("\n", " ")
		if gt == "":
			continue
		var gr := R(1242, y, 610, 62)
		draw_rect(gr, Color(0, 0, 0, 0.25))
		_draw_icon(String(g[0]), gr.position + Vector2(26, 31) * _s, fs(24), Color("e3c97e"), false, 1.8)
		_text(f_bar_b, gr.position + Vector2(52, 22) * _s, g[1], fs(13), Color("c8bf9f"))
		var gl := _wrap(f_bar, gt, fs(15), 540 * _s)
		for k in mini(2, gl.size()):
			_text(f_bar, gr.position + Vector2(52, 40 + k * 17) * _s, gl[k] + ("…" if k == 1 and gl.size() > 2 else ""), fs(15), C_CREAM)
		y += 70
	# maszyna
	var airs: Array = b.get("AIRS", [])
	var ac := String(fe.get("aircraft")) if fe else ""
	if not airs.has(ac) and not airs.is_empty():
		ac = String(b.get("SELA", airs[0]))
		fe.set("aircraft", ac)
	_text(f_bar_b, P(1242, 760), L("MASZYNA", "AIRCRAFT") + ("  (%d %s)" % [airs.size(), L("do wyboru", "available")] if airs.size() > 1 else ""), fs(13), Color("c8bf9f"))
	var axr := R(1242, 772, 610, 46)
	draw_rect(axr, Color("2b3122"))
	draw_rect(axr, Color("1c2015"), false, maxf(1.0, _s))
	if airs.size() > 1:
		for side in [-1, 1]:
			var bb := R(1248 if side < 0 else 1814, 779, 32, 32)
			_z(bb, "ac", side)
			draw_rect(bb, Color("6a7650") if _hot("ac", side) else Color("4a5436"))
			_text(f_bar_b, bb.position + Vector2(0, 23) * _s, "‹" if side < 0 else "›", fs(20), Color("ece0bb"), HORIZONTAL_ALIGNMENT_CENTER, bb.size.x)
	var an := String(fe.call("_ac_name", ac)) if fe and ac != "" else "—"
	_text(f_bar_b, axr.position + Vector2(0, 31) * _s, _clip(f_bar_b, an, fs(19), 520 * _s), fs(19), Color("f1e8cf"), HORIZONTAL_ALIGNMENT_CENTER, axr.size.x)
	_btn(R(1242, 874, 236, 76), L("Pełna odprawa", "Full briefing"), "fullbrief", false, 22, "bookb")
	_btn(R(1492, 874, 360, 76), L("Start misji", "Start mission"), "start", true, 32, "play")

# ------------------------------------------------------------------ pełna odprawa (Etap 307)

# Tekst odprawy → słowa [tekst, odnośnik, sklejone z poprzednim]; "\n" — nowy wiersz. Odnośniki stronicowania
# (next_page / prev_page) usuwane razem z treścią — w nowym widoku tekst jest przewijany, nie stronicowany.
func _rich_tokens(s: String) -> Array:
	var re := RegEx.new()
	re.compile("<img\\s*'(next_page|prev_page)'>.*?</img>")
	s = re.sub(s, "", true).replace("\r", "").replace("<br>", "\n")
	var out := []
	var link := ""
	var glue := false
	re.compile("<img\\s*'([^']*)'>|</img>|\\n|[^<\\n]+|<")
	for m in re.search_all(s):
		var t := m.get_string()
		if t.begins_with("<img"):
			link = m.get_string(1)
		elif t == "</img>":
			link = ""
		elif t == "\n":
			out.append(["\n", "", false])
			glue = false
		else:
			var g := glue and not t.begins_with(" ")
			for w in t.split(" ", false):
				out.append([w, link, g])
				g = false
				if link != "" and _full_first == "":
					_full_first = link
			glue = not t.ends_with(" ")
	return out

func _rich_lines(tokens: Array, f: Font, px: int, w: float) -> Array:
	var lines: Array = [[]]
	var x := 0.0
	var sp := f.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	for t in tokens:
		if t[0] == "\n":
			lines.append([])
			x = 0.0
			continue
		var tw := f.get_string_size(String(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var cur: Array = lines[-1]
		var gap := 0.0 if (t[2] or cur.is_empty()) else sp
		if not cur.is_empty() and not t[2] and x + gap + tw > w:
			lines.append([])
			cur = lines[-1]
			x = 0.0
			gap = 0.0
		cur.append([x + gap, String(t[0]), String(t[1]), tw])
		x += gap + tw
	while lines.size() > 1 and (lines[-1] as Array).is_empty():
		lines.pop_back()
	return lines

func _rich_draw_line(line: Array, pos: Vector2, f: Font, px: int, col: Color, lcol: Color) -> void:
	var prev_link := ""
	var prev_end := 0.0
	for it in line:
		var x0: float = it[0]
		var tw: float = it[3]
		var link: String = it[2]
		if link != "":
			var ux := prev_end if prev_link == link else x0
			var r := Rect2(pos + Vector2(ux, -px * 0.95), Vector2(x0 + tw - ux, px * 1.3))
			_z(r, "photo", link)
			if link == _cur_photo():
				draw_rect(r, Color(1.0, 0.86, 0.35, 0.28))
			elif _hot("photo", link):
				draw_rect(r, Color(1.0, 0.95, 0.7, 0.18))
			draw_line(pos + Vector2(ux, px * 0.22), pos + Vector2(x0 + tw, px * 0.22), lcol, maxf(1.0, 2 * _s))
		_text(f, pos + Vector2(x0, 0), String(it[1]), px, col)
		prev_link = link
		prev_end = x0 + tw

func _cur_photo() -> String:
	return full_photo if full_photo != "" else _full_first

func _dub_visibility() -> void:
	if not is_visible_in_tree():
		oa_dub.stop()

func _dub_key(section: String) -> String:
	return "brief_%s%d_%s" % [_sd(camp), sel, section]

func _dub_link(section: String, x: float, y: float, label: String, ink: Color) -> void:
	if oa_dub.available(_dub_key(section)):
		_z(R(x, y - 19, 146, 28), "section", section)
		var col := C_RED if _hot("section", section) or oa_dub.current == _dub_key(section) else ink
		_text(f_bar_b, P(x, y), label, fs(15), col)

func _draw_full() -> void:
	var b := _brief(camp, sel)
	_full_first = ""
	var body := _rich_tokens(String(b.get("TEXT", "")))
	var t2 := String(b.get("TXT2", ""))
	if t2.strip_edges() != "":
		body.append(["\n", "", false])
		body.append(["\n", "", false])
		body.append_array(_rich_tokens(t2))
	var prim := _rich_tokens(String(b.get("PRIM", "")))
	var scnd := _rich_tokens(String(b.get("SCND", "")))
	var done := sel < _max(camp) or _done_all(camp)
	# kartka z opisem misji
	var pr := R(60, 136, 900, 814)
	_shadow(pr, 12)
	_paper(pr)
	_text(f_type, pr.position + Vector2(36, 46) * _s, "%s %d · %s" % [L("MISJA", "MISSION"), sel, L(CAMPS[camp][1], CAMPS[camp][2]).to_upper()], fs(16), Color("6a6248"))
	_dub_link("name", 425, 182, L("[1] Tytuł", "[1] Title"), C_INK)
	_dub_link("outline", 562, 182, L("[2] Zarys", "[2] Outline"), C_INK)
	var stamp := L("UKOŃCZONA", "COMPLETED") if done else L("ŚCIŚLE TAJNE", "TOP SECRET")
	var sw := f_type.get_string_size(stamp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x
	var sr := Rect2(Vector2(pr.end.x - sw - 56 * _s, pr.position.y + 22 * _s), Vector2(sw + 24 * _s, 32 * _s))
	draw_rect(sr, C_RED, false, maxf(1.0, 2 * _s))
	_text(f_type, sr.position + Vector2(12, 23) * _s, stamp, fs(18), C_RED)
	_text(f_type, pr.position + Vector2(36, 100) * _s, _clip(f_type, _title(sel), fs(34), 820 * _s), fs(34), C_INK)
	draw_line(pr.position + Vector2(36, 118) * _s, pr.position + Vector2(864, 118) * _s, Color("a8976a"), maxf(1.0, 2 * _s))
	var lines := _rich_lines(body, f_type, fs(20), 828 * _s)
	if lines.size() == 1 and (lines[0] as Array).is_empty():
		lines = [[[0.0, L("Brak odprawy w danych gry.", "No briefing in the game data."), "", 0.0]]]
	var per := int(640 / 31)
	full_scroll = clampi(full_scroll, 0, maxi(0, lines.size() - per))
	for i in mini(per, lines.size() - full_scroll):
		_rich_draw_line(lines[full_scroll + i], pr.position + Vector2(36, 160 + i * 31) * _s, f_type, fs(20), C_INK, Color("7373be"))
	if lines.size() > per:
		_text(f_bar, Vector2(pr.end.x - 300 * _s, pr.end.y - 16 * _s), L("kółko myszy — dalej (%d/%d)", "mouse wheel — more (%d/%d)") % [mini(full_scroll + per, lines.size()), lines.size()], fs(14), Color("6a6248"))
	# zdjęcie (pierwszy odnośnik albo kliknięty)
	var ph := _cur_photo()
	var fr := R(1000, 160, 600, 420)
	var tex: Texture2D = OaUi.tex("Graphics/Frontend/MissionBriefing/" + ph) if ph != "" else null
	draw_set_transform(fr.get_center(), -0.03, Vector2.ONE)
	var lr := Rect2(-fr.size * 0.5, fr.size)
	draw_rect(Rect2(lr.position + Vector2(8, 10) * _s, lr.size), Color(0, 0, 0, 0.4))
	draw_rect(lr, Color("efeadb"))
	var ir := lr.grow(-16 * _s)
	draw_rect(ir, Color("2a2a26"))
	if tex:
		# obrazek odprawy 256×128 to wycinek starej kartki: zdjęcie w (40, 7) 174×115, obok brzegi papieru i biurka
		# [pomiar: jasność kolumn i wierszy 4 obrazków] — rysowany tylko środek, przycięty do proporcji ramki
		var ts := tex.get_size() / Vector2(256, 128)
		var src := Rect2(Vector2(40, 7) * ts, Vector2(174, 115) * ts)
		var want := ir.size.x / ir.size.y
		if src.size.x / src.size.y > want:
			var nw := src.size.y * want
			src = Rect2(src.position + Vector2((src.size.x - nw) * 0.5, 0), Vector2(nw, src.size.y))
		else:
			var nh := src.size.x / want
			src = Rect2(src.position + Vector2(0, (src.size.y - nh) * 0.5), Vector2(src.size.x, nh))
		draw_texture_rect_region(tex, ir, src)
	else:
		_text(f_type, Vector2(ir.position.x, ir.get_center().y), L("brak zdjęcia", "no photo"), fs(20), Color("c8bf9f"), HORIZONTAL_ALIGNMENT_CENTER, ir.size.x)
	# spinacz
	var cp := lr.position + Vector2(60, -14) * _s
	draw_rect(Rect2(cp, Vector2(22, 70) * _s), Color("8fa0a8"), false, maxf(1.0, 3 * _s))
	draw_rect(Rect2(cp + Vector2(5, 6) * _s, Vector2(12, 50) * _s), Color("8fa0a8"), false, maxf(1.0, 2.5 * _s))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_text(f_bar, P(1000, 624), L("Kliknij podkreślony tekst, aby zobaczyć inne zdjęcie.", "Click underlined text to see another photo."), fs(14), Color("c8bf9f"))
	# maszyna
	var mr := R(1630, 146, 250, 450)
	_shadow(mr, 10)
	_metal(mr)
	var airs: Array = b.get("AIRS", [])
	var ac := String(fe.get("aircraft")) if fe else ""
	if not airs.has(ac) and not airs.is_empty():
		ac = String(b.get("SELA", airs[0]))
		fe.set("aircraft", ac)
	_text(f_bar_b, P(1652, 186), L("MASZYNA", "AIRCRAFT"), fs(14), Color("c8bf9f"))
	_draw_icon("plane", P(1755, 290), fs(110), Color("ece0bb"), false, 1.4)
	var an := String(fe.call("_ac_name", ac)) if fe and ac != "" else "—"
	var al := _wrap(f_osw_b, an, fs(26), 210 * _s)
	for k in mini(3, al.size()):
		_text(f_osw_b, P(1640, 420 + k * 34), al[k], fs(26), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, 230 * _s)
	if airs.size() > 1:
		_text(f_bar, P(1640, 530), "%d %s" % [airs.size(), L("do wyboru", "available")], fs(14), Color("c8bf9f"), HORIZONTAL_ALIGNMENT_CENTER, 230 * _s)
		for side in [-1, 1]:
			var bb := R(1652 if side < 0 else 1820, 548, 38, 34)
			_z(bb, "ac", side)
			draw_rect(bb, Color("6a7650") if _hot("ac", side) else Color("4a5436"))
			_text(f_bar_b, bb.position + Vector2(0, 25) * _s, "‹" if side < 0 else "›", fs(22), Color("ece0bb"), HORIZONTAL_ALIGNMENT_CENTER, bb.size.x)
	# cele
	var gr := R(1000, 646, 880, 210)
	_shadow(gr, 10)
	_metal(gr)
	var y := 680.0
	for g in [["goal", L("CELE GŁÓWNE", "PRIMARY GOALS"), prim], ["goal2", L("CELE POBOCZNE", "SECONDARY GOALS"), scnd]]:
		var gl := _rich_lines(g[2], f_bar, fs(17), 790 * _s)
		if gl.size() == 1 and (gl[0] as Array).is_empty():
			continue
		_draw_icon(String(g[0]), P(1030, y - 6), fs(24), Color("e3c97e"), false, 1.8)
		_text(f_bar_b, P(1056, y), g[1], fs(14), Color("c8bf9f"))
		var main_goal: bool = g[0] == "goal"
		_dub_link("primary" if main_goal else "secondary", 1280, y, ("[3] " if main_goal else "[4] ") + L("Odsłuch", "Listen"), Color("e3c97e"))
		for k in mini(3, gl.size()):
			_rich_draw_line(gl[k], P(1056, y + 26 + k * 23), f_bar, fs(17), C_CREAM, Color("9fb0e8"))
		y += 40 + 23 * mini(3, gl.size()) + 8
	_btn(R(1000, 874, 300, 76), L("Wróć", "Back"), "fullback", false, 24, "back")
	if oa_dub.available(_dub_key("text")) or oa_dub.current != "":
		_btn(R(1310, 874, 200, 76), L("Odsłuch", "Listen") if oa_dub.current == "" else L("Stop", "Stop"), "listen", false, 21)
	_btn(R(1520, 874, 360, 76), L("Start misji", "Start mission"), "start", true, 32, "play")

func _wrap(f: Font, s: String, px: int, w: float) -> Array:
	var out := []
	for para in s.split("\n"):
		var line := ""
		for word in para.split(" ", false):
			var t := word if line == "" else line + " " + word
			if f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w and line != "":
				out.append(line)
				line = word
			else:
				line = t
		out.append(line)
	return out

func _draw_keys() -> void:
	var r := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	var keys := [["↑ ↓", L("misja", "mission")], ["Tab", L("kampania", "campaign")], ["← →", L("maszyna", "aircraft")], ["Enter", "Start"], ["Esc", L("powrót do menu", "back to menu")]]
	if full:
		keys = [["↑ ↓", L("przewijanie", "scroll")], ["← →", L("maszyna", "aircraft")], ["Enter", "Start"], ["Esc", L("powrót do kampanii", "back to campaign")]]
	for k in keys:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	for i in range(_zones.size() - 1, -1, -1):
		if (_zones[i][0] as Rect2).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := _zone_at(e.position)
		if h != _hz:
			_hz = h
			queue_redraw()
		accept_event()
	elif e is InputEventMouseButton and e.pressed:
		accept_event()
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if full:
				full_scroll += -2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 2
			else:
				brief_scroll += -2 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 2
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var h := _zone_at(e.position)
			if h >= 0:
				act(String(_zones[h][1]), _zones[h][2])
		queue_redraw()

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	var handled := true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		act("camp", (camp + 1) % 2)
	elif full and e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_1, KEY_2, KEY_3, KEY_4, KEY_V]:
		if e.keycode == KEY_V:
			act("listen")
		else:
			act("section", ["name", "outline", "primary", "secondary"][e.keycode - KEY_1])
	elif e.is_action_pressed("ui_cancel"):
		act("fullback" if full else "back")
	elif e.is_action_pressed("ui_accept"):
		act("start")
	elif full and (e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down")):
		full_scroll += -2 if e.is_action_pressed("ui_up") else 2
	elif e.is_action_pressed("ui_up"):
		act("mission", maxi(1, sel - 1))
	elif e.is_action_pressed("ui_down"):
		act("mission", mini(_max(camp), sel + 1))
	elif e.is_action_pressed("ui_left"):
		act("ac", -1)
	elif e.is_action_pressed("ui_right"):
		act("ac", 1)
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		queue_redraw()

func _sync_fe() -> void:
	if fe == null or camp > 1:
		return
	fe.set("single", false)
	fe.set("side", _sd(camp))
	fe.set("selected", sel)

func act(a: String, arg = null) -> void:
	if fe == null:
		return
	if OS.has_environment("OA_MENU_LOG"):
		print("KAMPEXT akcja %s %s" % [a, str(arg)])
	if a in ["back", "fullback", "start", "mission", "camp"]:
		oa_dub.stop()
	match a:
		"listen":
			if oa_dub.current != "":
				oa_dub.stop()
			elif full:
				oa_dub.brief(_dub_key("text"))
		"section":
			if full and oa_dub.available(_dub_key(str(arg))):
				oa_dub.brief(_dub_key(str(arg)))
		"back":
			fe.set("screen", "main")
		"camp":
			camp = int(arg)
			if camp <= 1:
				sel = _max(camp)
				_sync_fe()
				fe.call("_pick_default_aircraft")
			brief_scroll = 0
		"mission":
			if camp > 1:
				return
			var n := int(arg)
			if n >= 1 and n <= _max(camp) and n != sel:
				sel = n
				brief_scroll = 0
				_sync_fe()
				fe.call("_pick_default_aircraft")
		"ac":
			if camp <= 1:
				_sync_fe()
				fe.call("_cycle_aircraft", int(arg) > 0)
		"fullbrief":
			if camp <= 1:
				_sync_fe()
				full = true
				full_scroll = 0
				full_photo = ""
				oa_dub.brief(_dub_key("text"))
		"fullback":
			full = false
		"photo":
			full_photo = String(arg)
		"start":
			if camp > 1:
				return
			_sync_fe()
			OaMenuExt.remember({"tryb": "kampania", "strona": _sd(camp)})
			fe.call("_start")
	queue_redraw()
