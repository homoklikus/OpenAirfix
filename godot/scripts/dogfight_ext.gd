# Etap 299 (E10): ekran „Pojedynek” OpenAirfix Rozszerzonego [rozszerzenie]
#
# Wg makiety zatwierdzonej przez użytkownika (docs/E10_INTERFEJS_USTALENIA.md, pkt 14): zakładki „Gotowe mapy”
# (poziomy z gry, Rozszerzonego i z edytora) i „Generator poziomów” (rodzaj, trudność, ziarno, podgląd, zapis mapy
# pod własną nazwą, zachowane mapy, misja z celami), obok wspólne ustawienia pojedynku i Start. Rysowanie jak w menu
# głównym (OaMenuExt): plansza 1920×1080 w pikselach ekranu, wyśrodkowana w polu 16:9.
#
# Trwałość map z generatora (pkt 14): nowa mapa jest tymczasowa — żyje do wygenerowania następnej albo do ponownego
# uruchomienia gry; „Zapisz mapę…” zachowuje ją pod nazwą nadaną przez gracza (user://Save/Levels/zachowane_mapy.json:
# plik → nazwa, rodzaj, trudność, ziarno, data). Pliki poziomu zostają pod nazwą z generatora (Gen_…), bo świat domu
# złożonego wskazuje je po nazwie; wyświetlana jest nazwa gracza.
extends OaMenuExt
class_name OaDogfightExt

const MAPS_FILE := "user://Save/Levels/zachowane_mapy.json"
const KINDS := [
	["Dom z gry", "Game house", "pokoje z gry", "rooms from the game", "house"],
	["Dom złożony", "Composite house", "pokoje + korytarze", "rooms + corridors", "rooms2"],
	["Basen", "Indoor pool", "tory, słupki startowe", "lanes, starting blocks", "pool"],
	["Dom z basenem", "House with pool", "dom + hala basenu", "house + pool hall", "hp"],
	["Basen tropikalny", "Tropical pool", "wyspy, wieża, brodzik", "islands, tower, paddling pool", "palm"],
	["Dom z basenem tropik.", "House + tropical pool", "dom + hala tropikalna", "house + tropical hall", "hp2"],
]
const DIFFS := [["Łatwy", "Easy"], ["Średni", "Medium"], ["Trudny", "Hard"]]
const KIND_THUMB := ["", "", "kryty_basen", "kryty_basen", "basen_tropikalny", "basen_tropikalny"]
const BUILTIN_THUMB := {"Basen": "kryty_basen", "Basen_tropikalny": "basen_tropikalny"}
const AC_NAMES := {"AcMustang": "North American P-51 Mustang", "AcHurricane": "Hawker Hurricane",
	"AcSpitfire": "Supermarine Spitfire", "AcDauntless": "Douglas Dauntless", "AcTyphoon": "Hawker Typhoon",
	"AcHellcat": "Grumman F6F Hellcat", "AcBlackWidow": "Northrop P-61 Black Widow", "AcStuka": "Junkers Ju 87 Stuka",
	"AcBf109": "Messerschmitt Bf 109", "AcFw190": "Focke-Wulf Fw 190", "AcFiatG50": "Fiat G.50",
	"AcZero": "Mitsubishi A6M Zero", "AcKomet": "Messerschmitt Me 163 Komet", "AcMe262": "Messerschmitt Me 262"}
const ICON2 := {
	"maps": "M3 6l6-2 6 2 6-2v14l-6 2-6-2-6 2zM9 4v14M15 6v14",
	"gen": "M4 4h16v16H4zM8.5 8.5h.01M15.5 15.5h.01M15.5 8.5h.01M8.5 15.5h.01M12 12h.01",
	"house": "M3 20V9l9-6 9 6v11zM9 20v-6h6v6",
	"rooms2": "M3 20V8h8v12M11 20V4h10v16M6 12h2M15 8h2M15 12h2",
	"pool": "M2 16c2 1.5 4 1.5 6 0s4-1.5 6 0 4 1.5 6 0M2 20c2 1.5 4 1.5 6 0s4-1.5 6 0 4 1.5 6 0M7 13V5a2 2 0 014 0M15 13V5a2 2 0 014 0M7 8h8",
	"palm": "M12 21c0-6 1-10 3-13M15 8c-2-3-6-3-8-1M15 8c1-3 5-4 7-2M15 8c3-1 6 1 6 4M15 8c-3 0-5 2-5 5M3 21h18",
	"hp": "M3 20V9l7-5 7 5v11M3 20h18M17 14c1.3 1 2.7 1 4 0",
	"hp2": "M3 20V9l7-5 7 5M3 20h18M14 20c0-3 .6-5 2-7M16 13c-1-2-3-2-4-1M16 13c1-2 3-2 4-1",
	"back": "M15 5l-7 7 7 7",
	"save": "M5 3h11l3 3v15H5zM8 3v6h8V3M8 21v-7h8v7",
	"trash": "M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13",
	"regen": "M4 12a8 8 0 0114-5l2-2v6h-6l2.5-2.5A6 6 0 106 12",
	"flag": "M5 21V4M5 4h12l-2 4 2 4H5",
	"bigplane": "M22 2h4l1 13 19 4v4l-19 2-1 9 6 3v2l-8-1-8 1v-2l6-3-1-9-19-2v-4l19-4z",
}

var tab := 0                 # 0 gotowe mapy, 1 generator
var filt := 0                # 0 wszystkie, 1 z gry, 2 Rozszerzony, 3 z edytora
var sel_map := ""            # wybrany poziom w zakładce „Gotowe mapy”
var sel_gen := ""            # wybrana mapa z generatora (tymczasowa albo zachowana)
var kind := 4
var diff := 1
var seed_value := 0
var scroll := 0              # pierwszy widoczny wiersz siatki map
var _zones: Array = []       # [Rect2, akcja, argument]
var _hz := -1
var maps_meta := {}          # zachowane_mapy.json
var _edit: LineEdit = null
var _naming := false
var _confirm_del := ""

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_common()
	_edit = LineEdit.new()
	_edit.visible = false
	_edit.max_length = 32
	_edit.text_submitted.connect(func(_t): _save_name())
	add_child(_edit)

func _icon_path(name: String) -> String:
	return String(ICON2.get(name, ICON.get(name, "")))

# ------------------------------------------------------------------ dane

static func load_meta() -> Dictionary:
	var d = JSON.parse_string(FileAccess.get_file_as_string(MAPS_FILE)) if FileAccess.file_exists(MAPS_FILE) else null
	if d is Dictionary:
		if not (d.get("mapy") is Dictionary):
			d["mapy"] = {}
		return d
	# pierwsze uruchomienie: dawne mapy z generatora (Gen_*, dotąd zapisywane na stałe) przechodzą do zachowanych
	var m := {"mapy": {}, "tymczasowa": ""}
	for lv in OaHouseLevel.user_levels():
		if lv.begins_with("Gen_"):
			m["mapy"][lv] = {"nazwa": lv.substr(4).replace("_", " "), "rodzaj": -1, "trudnosc": -1, "data": ""}
	_store(m)
	return m

static func _store(m: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(OaHouseLevel.SAVE_DIR)
	var f := FileAccess.open(MAPS_FILE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(m, "\t"))

static func delete_level(lv: String) -> void:
	if lv == "" or not lv.begins_with("Gen_"):
		return   # usuwamy tylko mapy z generatora
	var b := OaHouseLevel.load_bytes(lv)
	var world := String(OaHouseLevel.parse_level(b).get("world", "")) if b.size() > 0 else ""
	for ext in [".level", ".afs", "_misja.afs", "_teksty.json"]:
		var p := OaHouseLevel.user_path(lv, ext)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
	if world != "" and OaCompositeWorld.is_composite(world):
		var dp := OaCompositeWorld.data_path(world)
		if FileAccess.file_exists(dp):
			DirAccess.remove_absolute(dp)

# przy starcie gry: niezachowana mapa tymczasowa znika (pkt 14)
static func cleanup_temp() -> void:
	var m := load_meta()
	var t := String(m.get("tymczasowa", ""))
	if t != "" and not (m["mapy"] as Dictionary).has(t):
		delete_level(t)
	m["tymczasowa"] = ""
	_store(m)

func open() -> void:
	maps_meta = load_meta()
	if seed_value == 0:
		seed_value = randi() % 9000 + 1000
	var lv := _levels()
	if fe:
		var cur: Array = fe.get("df_levels")
		var i := int(fe.get("df")["level"])
		if i >= 0 and i < cur.size() and lv.has(cur[i]):
			sel_map = cur[i]
	if sel_map == "" or not lv.has(sel_map):
		sel_map = lv[0] if not lv.is_empty() else ""
	if sel_gen == "" or not _gen_exists(sel_gen):
		sel_gen = String(maps_meta.get("tymczasowa", ""))
		if not _gen_exists(sel_gen):
			sel_gen = ""
	_naming = false
	_edit.visible = false
	queue_redraw()

func _gen_exists(lv: String) -> bool:
	return lv != "" and FileAccess.file_exists(OaHouseLevel.user_path(lv, ".level"))

func _all() -> Array:
	return (fe.get("df_levels") as Array) if fe else []

func _cat(lv: String) -> int:
	if OaHouseLevel.LEVEL_NAMES_PL.has(lv):
		return 1
	for b in OaLevelGen.BUILTIN_LEVELS:
		if String(b["name"]) == lv:
			return 2
	if lv.begins_with("Gen_"):
		return 4
	return 3

func _levels(f := 0) -> Array:
	var out := []
	for lv in _all():
		var c := _cat(String(lv))
		if c != 4 and (f == 0 or c == f):
			out.append(String(lv))
	# kolejność: z gry, Rozszerzony, z edytora
	out.sort_custom(func(a, b): return _cat(a) < _cat(b) if _cat(a) != _cat(b) else a.to_lower() < b.to_lower())
	return out

func _lname(lv: String) -> String:
	var m: Dictionary = maps_meta.get("mapy", {})
	if m.has(lv):
		return String(m[lv]["nazwa"])
	if lv.begins_with("Gen_") and lv == String(maps_meta.get("tymczasowa", "")):
		return _default_name()
	return OaHouseLevel.display_name(lv, "Polski" if pl() else "English")

func _default_name() -> String:
	var info: Dictionary = maps_meta.get("tymczasowa_info", {})
	var k := int(info.get("rodzaj", kind))
	return "%s %d" % [L(KINDS[k][0], KINDS[k][1]), int(info.get("ziarno", seed_value))]

func _current() -> String:
	return sel_map if tab == 0 else sel_gen

# ------------------------------------------------------------------ rysowanie

func _z(r: Rect2, act: String, arg = null) -> void:
	_zones.append([r, act, arg])

func _hot(act: String, arg = null) -> bool:
	if _hz < 0 or _hz >= _zones.size():
		return false
	return _zones[_hz][1] == act and _zones[_hz][2] == arg

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.62))
	_draw_top()
	_draw_tabs()
	var pr := R(40, 184, 1150, 790)
	_shadow(pr, 12)
	_paper(pr)
	for v in [Vector2(10, 10), Vector2(1135, 10), Vector2(10, 775), Vector2(1135, 775)]:
		_rivet(P(45 + v.x, 189 + v.y))
	if tab == 0:
		_draw_maps()
	else:
		_draw_gen()
	_draw_settings()
	_draw_keys()
	if _naming:
		_draw_naming()
	elif _confirm_del != "":
		_draw_confirm()

func _btn(r: Rect2, label: String, act: String, arg = null, red := false, px := 24, icon := "") -> void:
	_z(r, act, arg)
	var hot := _hot(act, arg)
	if red:
		_vgrad(_rect_pts(r), Color("d14334") if hot else Color("c3362a"), Color("7c160f"))
		draw_rect(r, Color("e1685b"), false, maxf(1.0, 2 * _s))
	else:
		_vgrad(_rect_pts(r), Color("6a7650") if hot else Color("56603f"), Color("363e27"))
		draw_rect(r, Color("e3c97e") if hot else Color("23281a"), false, maxf(1.0, 2 * _s))
	var f := f_osw_b if red else f_osw
	var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(px)).x
	var iw := (fs(px) + 10 * _s) if icon != "" else 0.0
	var x0 := r.position.x + (r.size.x - tw - iw) * 0.5
	if icon != "":
		_draw_icon(icon, Vector2(x0 + fs(px) * 0.5, r.get_center().y), fs(px), Color("fff3e0"), icon == "play")
	_text(f, Vector2(x0 + iw, r.get_center().y + fs(px) * 0.36), label, fs(px), Color("fff3e0") if red else C_CREAM)

func _draw_top() -> void:
	var r := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.end.y), Vector2(size.x, r.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	_btn(R(36, 26, 236, 52), L("Menu główne", "Main menu"), "back", null, false, 22, "back")
	_draw_icon("duel", P(326, 52), fs(60), Color("ece0bb"), false, 1.6)
	_italic(f_osw_b, P(372, 66), L("Pojedynek", "Dogfight"), fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(640, 64), L("Walka z botami na gotowej mapie albo świeżo wygenerowanej", "Fight bots on a ready map or a freshly generated one"), fs(18), Color("d2c8a6"))
	var pilot := String(fe.get("pilot")) if fe else ""
	if pilot != "":
		var t := "Pilot: " + pilot
		var w := f_bar_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(18)).x
		_draw_icon("pilot", P(1880, 52) - Vector2(w + 22 * _s, 0), fs(26), Color("ece0bb"))
		_text(f_bar_b, P(1880, 59) - Vector2(w, 0), t, fs(18), Color("e3dabd"))

func _draw_tabs() -> void:
	var x := 40.0
	for i in 2:
		var label := L("Gotowe mapy", "Ready maps") if i == 0 else L("Generator poziomów", "Level generator")
		var w := f_osw.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(25)).x / _s + 100
		var r := R(x, 128, w, 58)
		_z(r, "tab", i)
		var on := tab == i
		if on:
			_vgrad(_rect_pts(r), Color("f1e7cd"), Color("eadfc2"))
		else:
			_vgrad(_rect_pts(r), Color("6a7650") if _hot("tab", i) else Color("56603f"), Color("363e27"))
		draw_rect(r, Color("a8976a") if on else Color("23281a"), false, maxf(1.0, 2 * _s))
		var col := C_INK if on else Color("ece0bb")
		_draw_icon("maps" if i == 0 else "gen", r.position + Vector2(36, 29) * _s, fs(26), col)
		_text(f_osw, r.position + Vector2(64, 38) * _s, label, fs(25), col)
		x += w + 6

func _thumb_or_icon(r: Rect2, thumb: String, icon: String, tint: Color) -> void:
	var t := _thumb(thumb)
	if t:
		draw_texture_rect(t, r, false)
	else:
		draw_rect(r, tint)
		_draw_icon(icon, r.get_center(), fs(minf(r.size.y / _s * 0.62, 72)), Color(1, 0.97, 0.89, 0.85), false, 1.4)

func _tint(lv: String) -> Color:
	var h := float(hash(lv) % 1000) / 1000.0
	return Color.from_hsv(h, 0.32, 0.55)

func _draw_maps() -> void:
	var fl := [[L("Wszystkie", "All"), 0], [L("Z gry", "From the game"), 1], [L("Rozszerzony", "Extended"), 2], [L("Z edytora", "From the editor"), 3]]
	var x := 70.0
	_text(f_bar_b, P(x, 232), L("Pokaż:", "Show:"), fs(16), C_INK2)
	x += 64
	for f in fl:
		var n := _levels(int(f[1])).size()
		var t := "%s  %d" % [f[0], n]
		var w := f_bar_b.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 32
		var r := R(x, 208, w, 34)
		_z(r, "filt", f[1])
		var on := filt == int(f[1])
		draw_rect(r, Color("4a5436") if on else (Color(0.29, 0.33, 0.21, 0.12) if _hot("filt", f[1]) else Color(0, 0, 0, 0)))
		draw_rect(r, Color("4a5436") if on else Color("a8976a"), false, maxf(1.0, 2 * _s))
		_text(f_bar_b, r.position + Vector2(16, 23) * _s, t, fs(15), Color("f3e5bd") if on else C_INK2)
		x += w + 10
	_text(f_bar, P(1160, 232) - Vector2(f_bar.get_string_size(L("Zachowane mapy z generatora — w zakładce „Generator poziomów”", "Saved generator maps are in the Level generator tab"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(14)).x, 0),
		L("Zachowane mapy z generatora — w zakładce „Generator poziomów”", "Saved generator maps are in the Level generator tab"), fs(14), Color("6a6248"))
	var lv := _levels(filt)
	var cols := 4
	var cw := (1090.0 - 3 * 16) / 4.0
	var rows := int(ceil(lv.size() / float(cols)))
	scroll = clampi(scroll, 0, maxi(0, rows - 4))
	for i in lv.size():
		var row := int(i / cols) - scroll
		if row < 0 or row > 3:
			continue
		var name: String = lv[i]
		var r := R(70 + (i % cols) * (cw + 16), 262 + row * 172, cw, 156)
		_z(r, "map", name)
		var sel := name == sel_map
		var hot := _hot("map", name)
		var rr := Rect2(r.position - Vector2(0, 3 * _s if hot else 0.0), r.size)
		draw_rect(Rect2(rr.position + Vector2(0, 3) * _s, rr.size), Color(0.24, 0.18, 0.08, 0.3))
		draw_rect(rr, Color("f8f1df"))
		var c := _cat(name)
		_thumb_or_icon(Rect2(rr.position, Vector2(rr.size.x, 108 * _s)), String(BUILTIN_THUMB.get(name, "")), "house", _tint(name))
		var tag: Array = [[""], [L("Z GRY", "GAME"), "5a5440"], [L("ROZSZERZONY", "EXTENDED"), "3f6a2a"], [L("EDYTOR", "EDITOR"), "8a6a2a"]][c]
		var tw := f_bar_b.get_string_size(tag[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(12)).x
		draw_rect(Rect2(rr.position + Vector2(8, 8) * _s, Vector2(tw + 16 * _s, 20 * _s)), Color(tag[1]))
		_text(f_bar_b, rr.position + Vector2(16, 23) * _s, tag[0], fs(12), Color.WHITE)
		if sel:
			var cc := rr.position + Vector2(rr.size.x - 22 * _s, 22 * _s)
			draw_circle(cc, 14 * _s, Color("c99a2e"))
			_draw_icon("check", cc, fs(18), Color.WHITE, false, 3.4)
		_text(f_osw, rr.position + Vector2(12, 140) * _s, _clip(f_osw, _lname(name), fs(20), rr.size.x - 24 * _s), fs(20), C_INK)
		draw_rect(rr, Color("c99a2e") if sel else Color("d8cba5"), false, maxf(1.0, 3 * _s))
	if rows > 4:
		_text(f_bar, P(70, 962), L("Kółko myszy — przewijanie (wiersz %d z %d)", "Mouse wheel — scroll (row %d of %d)") % [scroll + 1, rows - 3], fs(14), Color("6a6248"))

func _draw_gen() -> void:
	_italic(f_osw_b, P(70, 238), L("Rodzaj mapy", "Map type"), fs(30), C_RED)
	for i in KINDS.size():
		var r := R(70 + (i % 2) * 265, 254 + int(i / 2) * 72, 255, 62)
		_z(r, "kind", i)
		var on := kind == i
		draw_rect(r, Color("f8eccb") if on else (Color(1, 0.98, 0.93, 0.85) if _hot("kind", i) else Color(1, 0.98, 0.93, 0.55)))
		draw_rect(r, Color("c99a2e") if on else Color("b3a57c"), false, maxf(1.0, 2 * _s))
		_draw_icon(String(KINDS[i][4]), r.position + Vector2(30, 31) * _s, fs(34), C_INK)
		_text(f_bar_b, r.position + Vector2(58, 28) * _s, _clip(f_bar_b, L(KINDS[i][0], KINDS[i][1]), fs(17), 190 * _s), fs(17), C_INK)
		_text(f_bar, r.position + Vector2(58, 48) * _s, L(KINDS[i][2], KINDS[i][3]), fs(13), Color("5a5440"))
	_italic(f_osw_b, P(70, 506), L("Trudność", "Difficulty"), fs(30), C_RED)
	for i in 3:
		var r := R(70 + i * 175, 522, 175, 48)
		_z(r, "diff", i)
		var on := diff == i
		draw_rect(r, Color("4a5436") if on else (Color(1, 0.98, 0.93, 0.8) if _hot("diff", i) else Color(1, 0.98, 0.93, 0.5)))
		draw_rect(r, Color("8f825f"), false, maxf(1.0, 2 * _s))
		_text(f_osw, r.position + Vector2(0, 33) * _s, L(DIFFS[i][0], DIFFS[i][1]), fs(21), Color("f3e5bd") if on else C_INK, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
	_text(f_bar_b, P(70, 620), L("Ziarno", "Seed"), fs(17), C_INK)
	var sr := R(140, 594, 120, 42)
	draw_rect(sr, Color("fffaf0"))
	draw_rect(sr, Color("8f825f"), false, maxf(1.0, 2 * _s))
	_text(f_type, sr.position + Vector2(14, 29) * _s, str(seed_value), fs(20), C_INK)
	var dr := R(268, 594, 42, 42)
	_z(dr, "dice")
	draw_rect(dr, Color("6a7650") if _hot("dice") else Color("4a5436"))
	_draw_icon("gen", dr.get_center(), fs(24), Color("ece0bb"), false, 1.8)
	_btn(R(326, 590, 264, 50), L("Generuj", "Generate"), "generate", null, false, 22, "regen")
	_btn(R(70, 660, 520, 50), L("Misja z celami (z generatora)", "Mission with goals (generated)"), "mission", null, false, 20, "flag")
	_text(f_bar, P(70, 736), L("Misja: losowy dom tego rodzaju, cele do wykonania, maszyna z ustawień.", "Mission: a random house of this type, goals to complete, aircraft from the settings."), fs(14), Color("5a5440"))
	# podgląd mapy
	var pv := R(620, 210, 540, 296)
	draw_rect(pv.grow(3 * _s), Color("f6efdc"))
	if sel_gen != "":
		var info: Dictionary = (maps_meta.get("mapy", {}) as Dictionary).get(sel_gen, maps_meta.get("tymczasowa_info", {}) if sel_gen == String(maps_meta.get("tymczasowa", "")) else {})
		var k := int(info.get("rodzaj", -1))
		_thumb_or_icon(pv, KIND_THUMB[k] if k >= 0 else "", KINDS[k][4] if k >= 0 else "house", Color("5b6b55"))
		var g := Rect2(pv.position + Vector2(0, pv.size.y - 72 * _s), Vector2(pv.size.x, 72 * _s))
		_vgrad(_rect_pts(g), Color(0.08, 0.09, 0.05, 0.0), Color(0.08, 0.09, 0.05, 0.88))
		_text(f_osw, g.position + Vector2(14, 34) * _s, _lname(sel_gen), fs(24), Color("fff3d8"))
		var sub := ""
		if k >= 0:
			sub = "%s · %s · %s %d" % [L(KINDS[k][0], KINDS[k][1]), L(DIFFS[int(info.get("trudnosc", 1))][0], DIFFS[int(info.get("trudnosc", 1))][1]).to_lower(), L("ziarno", "seed"), int(info.get("ziarno", 0))]
		_text(f_bar, g.position + Vector2(14, 58) * _s, sub, fs(14), Color("e2d7b8"))
		var temp := not (maps_meta.get("mapy", {}) as Dictionary).has(sel_gen)
		var tag := L("TYMCZASOWA", "TEMPORARY") if temp else L("ZACHOWANA", "SAVED")
		var tw := f_bar_b.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(13)).x
		var tr := Rect2(Vector2(pv.end.x - tw - 30 * _s, pv.position.y + 10 * _s), Vector2(tw + 20 * _s, 24 * _s))
		draw_rect(tr, Color("c99a2e") if temp else C_GREEN)
		_text(f_bar_b, tr.position + Vector2(10, 17) * _s, tag, fs(13), Color.WHITE)
	else:
		draw_rect(pv, Color("8a9a86"))
		_draw_icon("gen", pv.get_center() - Vector2(0, 20 * _s), fs(64), Color(1, 0.97, 0.89, 0.85), false, 1.4)
		_text(f_bar_b, pv.position + Vector2(0, pv.size.y * 0.5 + 50 * _s), L("Wybierz rodzaj i trudność, potem „Generuj”", "Pick a type and difficulty, then Generate"), fs(17), Color("fff8e4"), HORIZONTAL_ALIGNMENT_CENTER, pv.size.x)
	var can_save := sel_gen != "" and not (maps_meta.get("mapy", {}) as Dictionary).has(sel_gen)
	_text(f_bar, P(620, 540), L("Nowa mapa żyje do następnego generowania", "A new map lives until the next generation") if can_save else "", fs(14), Color("5a5440"))
	_text(f_bar, P(620, 558), L("albo ponownego uruchomienia gry.", "or until the game is restarted.") if can_save else "", fs(14), Color("5a5440"))
	if can_save:
		_z(R(930, 524, 230, 46), "save")
		var r := R(930, 524, 230, 46)
		draw_rect(r, Color("4f8436") if _hot("save") else C_GREEN)
		draw_rect(r, Color("2b4a1c"), false, maxf(1.0, 2 * _s))
		_draw_icon("save", r.position + Vector2(28, 23) * _s, fs(20), Color.WHITE, false, 2.0)
		_text(f_bar_b, r.position + Vector2(48, 30) * _s, L("Zapisz mapę…", "Save map…"), fs(17), Color.WHITE)
	_italic(f_osw_b, P(620, 618), L("Zachowane mapy", "Saved maps"), fs(26), C_RED)
	var lst := R(620, 630, 540, 312)
	draw_rect(lst, Color(1, 0.98, 0.93, 0.6))
	draw_rect(lst, Color("b3a57c"), false, maxf(1.0, 2 * _s))
	var saved := (maps_meta.get("mapy", {}) as Dictionary).keys()
	saved = saved.filter(func(k): return _gen_exists(String(k)))
	saved.sort_custom(func(a, b): return String(maps_meta["mapy"][a].get("data", "")) > String(maps_meta["mapy"][b].get("data", "")))
	if saved.is_empty():
		_text(f_bar, lst.position + Vector2(16, 34) * _s, L("Brak — zapisz wygenerowaną mapę, żeby tu była.", "None yet — save a generated map to keep it here."), fs(15), Color("6a6248"))
	for i in mini(saved.size(), 6):
		var lv := String(saved[i])
		var info: Dictionary = maps_meta["mapy"][lv]
		var r := Rect2(lst.position + Vector2(0, i * 52 * _s), Vector2(lst.size.x, 52 * _s))
		_z(Rect2(r.position, r.size - Vector2(44 * _s, 0)), "pick_gen", lv)
		if lv == sel_gen:
			draw_rect(r, Color(0.79, 0.6, 0.18, 0.25))
		elif _hot("pick_gen", lv):
			draw_rect(r, Color(0.56, 0.11, 0.08, 0.06))
		draw_line(r.position + Vector2(0, r.size.y), r.end, Color("d2c49b"), maxf(1.0, _s))
		_draw_icon("maps", r.position + Vector2(24, 26) * _s, fs(24), C_INK2)
		_text(f_bar_b, r.position + Vector2(48, 33) * _s, _clip(f_bar_b, String(info.get("nazwa", lv)), fs(17), 210 * _s), fs(17), C_INK)
		var k := int(info.get("rodzaj", -1))
		var kd := (L(KINDS[k][0], KINDS[k][1]) + " · " + L(DIFFS[int(info.get("trudnosc", 1))][0], DIFFS[int(info.get("trudnosc", 1))][1]).to_lower()) if k >= 0 else L("z generatora", "generated")
		_text(f_bar, r.position + Vector2(270, 33) * _s, _clip(f_bar, kd, fs(13), 150 * _s), fs(13), Color("6a6248"))
		_text(f_bar, r.position + Vector2(424, 33) * _s, String(info.get("data", "")), fs(13), Color("6a6248"))
		var dz := Rect2(r.end - Vector2(44, 52) * _s, Vector2(44, 52) * _s)
		_z(dz, "del", lv)
		_draw_icon("trash", dz.get_center(), fs(20), Color("c0392b") if _hot("del", lv) else C_RED, false, 1.8)

func _ac_name(t: String) -> String:
	if OaExtAircraft.has(t):
		return OaExtAircraft.display_name(t)
	return String(AC_NAMES.get(t, t.trim_prefix("Ac")))

func _stepper(y: float, label: String, val: String, key: String) -> void:
	_text(f_bar, P(1244, y + 27), label, fs(18), C_CREAM)
	var r := R(1610, y, 240, 40)
	draw_rect(r, Color("2b3122"))
	draw_rect(r, Color("1c2015"), false, maxf(1.0, _s))
	for side in [-1, 1]:
		var b := R(1614 if side < 0 else 1812, y + 5, 30, 30)
		_z(b, "step", [key, side])
		draw_rect(b, Color("6a7650") if _hot("step", [key, side]) else Color("4a5436"))
		_text(f_bar_b, b.position + Vector2(0, 22) * _s, "‹" if side < 0 else "›", fs(20), Color("ece0bb"), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
	_text(f_bar_b, r.position + Vector2(0, 27) * _s, _clip(f_bar_b, val, fs(17), 160 * _s), fs(17), Color("f1e8cf"), HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw_settings() -> void:
	var r := R(1214, 184, 666, 790)
	_shadow(r, 12)
	_metal(r)
	for v in [Vector2(10, 10), Vector2(651, 10), Vector2(10, 775), Vector2(651, 775)]:
		_rivet(P(1219 + v.x, 189 + v.y))
	_italic(f_osw_b, P(1242, 236), L("Ustawienia pojedynku", "Dogfight settings"), fs(34), Color("f1e8cf"))
	var mb := R(1242, 256, 610, 66)
	draw_rect(mb, Color(0, 0, 0, 0.22))
	_draw_icon("maps", mb.position + Vector2(28, 33) * _s, fs(26), Color("e3c97e"))
	_text(f_bar_b, mb.position + Vector2(56, 24) * _s, L("MAPA", "MAP"), fs(13), Color("c8bf9f"))
	var cur := _current()
	_text(f_osw, mb.position + Vector2(56, 52) * _s, _clip(f_osw, _lname(cur) if cur != "" else L("— wybierz mapę —", "— pick a map —"), fs(22), 540 * _s), fs(22), Color("f3e5bd"))
	if fe == null:
		return
	var df: Dictionary = fe.get("df")
	var acs: Array = fe.get("DF_AIRCRAFT")
	var ac := String(acs[int(df["ac"])])
	var hud := OaExtAircraft.hud_icon(ac) if OaExtAircraft.has(ac) else null
	var ar := R(1242, 346, 150, 84)
	draw_rect(ar, Color(0, 0, 0, 0.25))
	draw_rect(ar, Color("8e9478"), false, maxf(1.0, 2 * _s))
	if hud:
		var hs := hud.get_size()
		var k := minf(ar.size.x / hs.x, ar.size.y / hs.y) * 0.9
		draw_texture_rect(hud, Rect2(ar.get_center() - hs * k * 0.5, hs * k), false)
	else:
		_draw_icon("plane", ar.get_center(), fs(56), Color("ece0bb"), true)
	_text(f_bar_b, P(1410, 368), L("MASZYNA", "AIRCRAFT"), fs(13), Color("c8bf9f"))
	var axr := R(1410, 380, 440, 44)
	draw_rect(axr, Color("2b3122"))
	for side in [-1, 1]:
		var b := R(1414 if side < 0 else 1816, 386, 30, 32)
		_z(b, "step", ["ac", side])
		draw_rect(b, Color("6a7650") if _hot("step", ["ac", side]) else Color("4a5436"))
		_text(f_bar_b, b.position + Vector2(0, 23) * _s, "‹" if side < 0 else "›", fs(20), Color("ece0bb"), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
	_text(f_bar_b, axr.position + Vector2(0, 29) * _s, _clip(f_bar_b, _ac_name(ac), fs(18), 360 * _s), fs(18), Color("f1e8cf"), HORIZONTAL_ALIGNMENT_CENTER, axr.size.x)
	var times: Array = fe.get("DF_TIMES")
	var frags: Array = fe.get("DF_FRAGS")
	var lives: Array = fe.get("DF_LIVES")
	var t := int(times[int(df["time"])])
	var f := int(frags[int(df["frags"])])
	var lv := int(lives[int(df["lives"])])
	var none := L("bez limitu", "unlimited")
	var y := 462.0
	for row in [
		[L("Boty (zamiast graczy)", "Bots (instead of players)"), str(int(df["bots"])), "bots"],
		[L("Limit czasu", "Time limit"), (("%d min" % t) if t > 0 else none), "time"],
		[L("Limit zestrzeleń", "Kill limit"), (str(f) if f > 0 else none), "frags"],
		[L("Gra zespołowa (Oś kontra Alianci)", "Team game (Axis vs Allies)"), (L("tak", "yes") if bool(df["team"]) else L("nie", "no")), "team"],
		[L("Życia (ostatni w powietrzu)", "Lives (last one flying)"), (str(lv) if lv > 0 else none), "lives"],
	]:
		_stepper(y, row[0], row[1], row[2])
		y += 58
	_btn(R(1242, 874, 196, 76), L("Wstecz", "Back"), "back", null, false, 26)
	_btn(R(1452, 874, 400, 76), "Start", "start", null, true, 34, "play")

func _draw_keys() -> void:
	var r := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	for k in [["Tab", L("zmiana zakładki", "switch tab")], ["← → ↑ ↓", L("wybór mapy", "pick a map")], ["Enter", "Start"], ["Esc", L("powrót do menu", "back to menu")]]:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

func _modal(w: float, h: float) -> Rect2:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	var r := R(960 - w * 0.5, 540 - h * 0.5, w, h)
	_shadow(r, 12)
	_paper(r)
	return r

func _draw_naming() -> void:
	var r := _modal(700, 250)
	_italic(f_osw_b, r.position + Vector2(30, 56) * _s, L("Zapisz mapę", "Save map"), fs(34), C_RED)
	_text(f_bar, r.position + Vector2(30, 88) * _s, L("Nazwa mapy (widoczna na liście zachowanych map):", "Map name (shown in the saved maps list):"), fs(16), C_INK2)
	_edit.position = r.position + Vector2(30, 102) * _s
	_edit.size = Vector2(640, 50) * _s
	_edit.add_theme_font_override("font", f_bar_b)
	_edit.add_theme_font_size_override("font_size", fs(22))
	_btn(Rect2(r.position + Vector2(30, 176) * _s, Vector2(300, 52) * _s), L("Anuluj", "Cancel"), "name_cancel", null, false, 22)
	_btn(Rect2(r.position + Vector2(370, 176) * _s, Vector2(300, 52) * _s), L("Zapisz", "Save"), "name_ok", null, true, 24)

func _draw_confirm() -> void:
	var r := _modal(700, 220)
	_italic(f_osw_b, r.position + Vector2(30, 56) * _s, L("Usunąć mapę?", "Delete map?"), fs(34), C_RED)
	_text(f_bar_b, r.position + Vector2(30, 96) * _s, _clip(f_bar_b, _lname(_confirm_del), fs(20), 640 * _s), fs(20), C_INK)
	_text(f_bar, r.position + Vector2(30, 124) * _s, L("Pliki mapy zostaną usunięte — nie da się tego cofnąć.", "The map files will be deleted — this cannot be undone."), fs(15), C_INK2)
	_btn(Rect2(r.position + Vector2(30, 146) * _s, Vector2(300, 52) * _s), L("Anuluj", "Cancel"), "del_cancel", null, false, 22)
	_btn(Rect2(r.position + Vector2(370, 146) * _s, Vector2(300, 52) * _s), L("Usuń", "Delete"), "del_ok", null, true, 24)

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	var modal := _naming or _confirm_del != ""
	for i in range(_zones.size() - 1, -1, -1):
		var a := String(_zones[i][1])
		if modal and not (a.begins_with("name_") or a.begins_with("del_")):
			continue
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
		if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and tab == 0:
			scroll += -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		elif e.button_index == MOUSE_BUTTON_LEFT:
			var h := _zone_at(e.position)
			if h >= 0:
				act(String(_zones[h][1]), _zones[h][2])
		queue_redraw()

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	if _naming:
		if e.is_action_pressed("ui_cancel"):
			act("name_cancel")
			get_viewport().set_input_as_handled()
		return
	if _confirm_del != "":
		if e.is_action_pressed("ui_cancel"):
			act("del_cancel")
		elif e.is_action_pressed("ui_accept"):
			act("del_ok")
		get_viewport().set_input_as_handled()
		return
	var handled := true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		act("tab", 1 - tab)
	elif e.is_action_pressed("ui_cancel"):
		act("back")
	elif e.is_action_pressed("ui_accept"):
		act("start")
	elif tab == 0 and (e.is_action_pressed("ui_left") or e.is_action_pressed("ui_right") or e.is_action_pressed("ui_up") or e.is_action_pressed("ui_down")):
		var lv := _levels(filt)
		if not lv.is_empty():
			var i := maxi(0, lv.find(sel_map))
			if e.is_action_pressed("ui_left"): i -= 1
			elif e.is_action_pressed("ui_right"): i += 1
			elif e.is_action_pressed("ui_up"): i -= 4
			else: i += 4
			i = clampi(i, 0, lv.size() - 1)
			sel_map = lv[i]
			var row := int(i / 4)
			if row < scroll: scroll = row
			elif row > scroll + 3: scroll = row - 3
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()
		queue_redraw()

func act(a: String, arg = null) -> void:
	if fe == null:
		return
	var df: Dictionary = fe.get("df")
	match a:
		"back":
			fe.set("screen", "main")
		"tab":
			tab = int(arg)
		"filt":
			filt = int(arg)
			scroll = 0
		"map":
			sel_map = String(arg)
		"kind":
			kind = int(arg)
		"diff":
			diff = int(arg)
		"dice":
			seed_value = randi() % 9000 + 1000
		"generate":
			_generate()
		"mission":
			df["gdiff"] = kind * 3 + diff
			fe.call("_start_generated")
		"pick_gen":
			sel_gen = String(arg)
		"save":
			_naming = true
			_edit.text = _default_name()
			_edit.visible = true
			_edit.grab_focus()
			_edit.select_all()
		"name_ok":
			_save_name()
		"name_cancel":
			_naming = false
			_edit.visible = false
		"del":
			_confirm_del = String(arg)
		"del_cancel":
			_confirm_del = ""
		"del_ok":
			_delete(_confirm_del)
			_confirm_del = ""
		"step":
			var k := String(arg[0])
			var d := int(arg[1])
			match k:
				"ac": df["ac"] = posmod(int(df["ac"]) + d, (fe.get("DF_AIRCRAFT") as Array).size())
				"bots": df["bots"] = posmod(int(df["bots"]) + d, 8)
				"time": df["time"] = posmod(int(df["time"]) + d, (fe.get("DF_TIMES") as Array).size())
				"frags": df["frags"] = posmod(int(df["frags"]) + d, (fe.get("DF_FRAGS") as Array).size())
				"team": df["team"] = not bool(df["team"])
				"lives": df["lives"] = posmod(int(df["lives"]) + d, (fe.get("DF_LIVES") as Array).size())
		"start":
			var cur := _current()
			if cur == "":
				fe.call("_toast", L("Najpierw wybierz albo wygeneruj mapę.", "Pick or generate a map first."))
				return
			var lvls: Array = fe.get("df_levels")
			if not lvls.has(cur):
				(fe.get("df_levels") as Array).assign(OaHouseLevel.all_levels())
				lvls = fe.get("df_levels")
			df["level"] = maxi(0, lvls.find(cur))
			df["net"] = 0
			fe.call("_start_dogfight")
	queue_redraw()

func _generate() -> void:
	var ws := OaLevelGen.worlds()
	if ws.is_empty():
		fe.call("_toast", L("Brak danych kolizji domów (converted/collision).", "No house collision data (converted/collision)."))
		return
	var df: Dictionary = fe.get("df")
	df["gdiff"] = kind * 3 + diff
	var w := String(fe.call("_gen_world", ws, seed_value))
	if w == "":
		fe.call("_toast", L("Generator: nie udało się złożyć domu.", "Generator: could not assemble the house."))
		return
	var nm := OaLevelGen.new().generate_and_save(w, seed_value, diff)
	if nm == "":
		fe.call("_toast", L("Generator: nie udało się zbudować poziomu.", "Generator: could not build the level."))
		return
	var old := String(maps_meta.get("tymczasowa", ""))
	if old != "" and old != nm and not (maps_meta["mapy"] as Dictionary).has(old):
		delete_level(old)
	maps_meta["tymczasowa"] = nm
	maps_meta["tymczasowa_info"] = {"rodzaj": kind, "trudnosc": diff, "ziarno": seed_value}
	_store(maps_meta)
	(fe.get("df_levels") as Array).assign(OaHouseLevel.all_levels())
	sel_gen = nm
	seed_value = randi() % 9000 + 1000   # następne generowanie — nowe ziarno (to zostaje w nazwie i opisie mapy)

func _save_name() -> void:
	var n := _edit.text.strip_edges()
	if n == "" or sel_gen == "":
		return
	var info: Dictionary = maps_meta.get("tymczasowa_info", {}) if sel_gen == String(maps_meta.get("tymczasowa", "")) else {}
	maps_meta["mapy"][sel_gen] = {"nazwa": n, "rodzaj": int(info.get("rodzaj", -1)), "trudnosc": int(info.get("trudnosc", -1)),
		"ziarno": int(info.get("ziarno", 0)), "data": Time.get_date_string_from_system()}
	if sel_gen == String(maps_meta.get("tymczasowa", "")):
		maps_meta["tymczasowa"] = ""
	_store(maps_meta)
	_naming = false
	_edit.visible = false
	fe.call("_toast", L("Zapisano mapę: ", "Map saved: ") + n)
	queue_redraw()

func _delete(lv: String) -> void:
	delete_level(lv)
	(maps_meta["mapy"] as Dictionary).erase(lv)
	if String(maps_meta.get("tymczasowa", "")) == lv:
		maps_meta["tymczasowa"] = ""
	_store(maps_meta)
	(fe.get("df_levels") as Array).assign(OaHouseLevel.all_levels())
	if sel_gen == lv:
		sel_gen = ""
