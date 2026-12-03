# Etap 306 (E10): ekran „Warsztat” OpenAirfix Rozszerzonego [rozszerzenie]
#
# Pkt 17 ustaleń: w Warsztacie przygotowujesz swoją maszynę — wybór maszyny, kamuflażu i trzech naklejek (wierzch
# skrzydła, spód skrzydła, ogon) z podglądem 3D, zapis jako ustawienia gracza (zmienne playertype / playerskin /
# playersticker1…3 — te same, które ustawia okno „Ustawienia gracza” pojedynku, GuiStickerSetup). „Edytor naklejek”
# otwiera pokój malowania z oryginału (rysowanie własnych naklejek). Miejsce na konstruktor z części (później).
# Podgląd, lista maszyn i kamuflaże — jak Hangar (OaHangarExt).
extends OaHangarExt
class_name OaWorkshopExt

const SLOT_NAMES := [["Wierzch skrzydła", "Wing top"], ["Spód skrzydła", "Wing bottom"], ["Ogon", "Tail"]]

var stickers: Array = []
var st_sel := ["", "", ""]
var stab := 0
var sscroll := 0
var _saved_msg := 0.0

func open(t := "") -> void:
	if stickers.is_empty():
		stickers = Skins.sticker_names(OaUi.game_dir)
	for k in 3:
		st_sel[k] = Controls.get_var("playersticker%d" % (k + 1), "")
	var pt := Controls.get_var("playertype", "AcSpitfire")
	super.open(t if t != "" else pt)
	var ps := Controls.get_var("playerskin", "")
	var i := skins.find(ps)
	if i >= 0 and i != skin_sel:
		skin_sel = i
		_show(true)

func _show(keep_skin := false) -> void:
	super._show(keep_skin)
	_apply_stickers()

func _apply_stickers() -> void:
	if model == null:
		return
	for k in 3:
		Skins.apply_sticker(model, _type(), k, String(st_sel[k]))

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.6))
	var r := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.end.y), Vector2(size.x, r.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	_btn(R(36, 26, 236, 52), L("Menu główne", "Main menu"), "back", false, 22, "back")
	_draw_icon("tools", P(326, 52), fs(58), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(372, 66), L("Warsztat", "Workshop"), fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(620, 64), L("Pomaluj swoją maszynę i nałóż naklejki", "Paint your aircraft and apply stickers"), fs(18), Color("d2c8a6"))
	_draw_list()
	_draw_stage()
	_draw_stickers()
	_draw_keys6()

func _draw_stickers() -> void:
	var r := R(1388, 136, 492, 838)
	_shadow(r, 10)
	_paper(r)
	_text(f_bar_b, P(1416, 176), L("NAKLEJKI", "STICKERS"), fs(14), Color("6a6248"))
	# miejsca
	for k in 3:
		var sr := R(1410 + k * 152, 190, 144, 160)
		_z(sr, "stab", k)
		var on := stab == k
		draw_rect(sr, Color("f8eccb") if on else (Color(1, 0.98, 0.93, 0.8) if _hot("stab", k) else Color(1, 0.98, 0.93, 0.45)))
		draw_rect(sr, Color("c99a2e") if on else Color("b3a57c"), false, maxf(1.0, (3 if on else 2) * _s))
		var t := Skins.sticker_texture(String(st_sel[k]))
		var ir := Rect2(sr.position + Vector2(24, 12) * _s, Vector2(96, 96) * _s)
		_checker(ir)
		if t:
			draw_texture_rect(t, ir, false)
		_text(f_bar_b, sr.position + Vector2(0, 128) * _s, L(SLOT_NAMES[k][0], SLOT_NAMES[k][1]), fs(14), C_INK, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
		_text(f_bar, sr.position + Vector2(0, 148) * _s, _clip(f_bar, String(st_sel[k]) if String(st_sel[k]) != "" else L("brak", "none"), fs(13), sr.size.x - 8 * _s), fs(13), C_INK2, HORIZONTAL_ALIGNMENT_CENTER, sr.size.x)
	# siatka naklejek dla wybranego miejsca
	_text(f_bar_b, P(1416, 384), L("Wybierz naklejkę: ", "Pick a sticker: ") + L(SLOT_NAMES[stab][0], SLOT_NAMES[stab][1]).to_lower(), fs(15), C_INK)
	var items := [""] + stickers
	var rows := int(ceil(items.size() / 5.0))
	sscroll = clampi(sscroll, 0, maxi(0, rows - 4))
	for i in items.size():
		var row := int(i / 5) - sscroll
		if row < 0 or row > 3:
			continue
		var cr := R(1410 + (i % 5) * 90, 398 + row * 90, 82, 82)
		_z(cr, "sticker", items[i])
		_checker(cr)
		var t := Skins.sticker_texture(String(items[i]))
		if t:
			draw_texture_rect(t, cr.grow(-4 * _s), false)
		elif String(items[i]) == "":
			_text(f_bar_b, cr.position + Vector2(0, 47) * _s, L("brak", "none"), fs(15), C_INK2, HORIZONTAL_ALIGNMENT_CENTER, cr.size.x)
		var on := String(items[i]) == String(st_sel[stab])
		draw_rect(cr, Color("c99a2e") if on else (Color("8e9478") if _hot("sticker", items[i]) else Color("d8cba5")), false, maxf(1.0, (3 if on else 1) * _s))
	if rows > 4:
		_text(f_bar, P(1416, 776), L("kółko myszy — więcej (%d naklejek)", "mouse wheel — more (%d stickers)") % stickers.size(), fs(13), Color("6a6248"))
	_btn(R(1416, 794, 436, 56), L("Edytor naklejek (pokój malowania)", "Sticker editor (paint room)"), "paint", false, 18)
	if _saved_msg > 0.0:
		_text(f_bar_b, P(1416, 866), L("Zapisano jako Twoja maszyna.", "Saved as your aircraft."), fs(15), C_GREEN)
	_btn(R(1416, 874, 436, 76), L("Zapisz jako moją maszynę", "Save as my aircraft"), "save", true, 26, "check")

func _checker(r: Rect2) -> void:
	var n := 4
	var cs := r.size / n
	for y in n:
		for x in n:
			draw_rect(Rect2(r.position + Vector2(x, y) * cs, cs), Color("e8e2d0") if (x + y) % 2 == 0 else Color("cfc7b2"))

func _draw_keys6() -> void:
	var r := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(r, Color("1f2416"), 0)
	draw_line(Vector2(0, r.position.y), Vector2(size.x, r.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	var tip := L("Konstruktor maszyn z części — w przygotowaniu", "Build-your-own aircraft from parts — in preparation")
	for k in [["↑ ↓", L("maszyna", "aircraft")], ["← →", L("kamuflaż", "camouflage")], ["Tab", L("miejsce naklejki", "sticker slot")], ["Enter", L("zapisz", "save")], ["Esc", L("powrót do menu", "back to menu")]]:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40
	_text(f_bar, P(1880, 1049) - Vector2(f_bar.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x, 0), tip, fs(15), Color("a89f80"))

func _process(dt: float) -> void:
	_saved_msg = maxf(0.0, _saved_msg - dt)
	super._process(dt)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] \
			and R(1388, 380, 492, 400).has_point(e.position):
		accept_event()
		sscroll += -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
		queue_redraw()
		return
	super._gui_input(e)

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		act("stab", (stab + 1) % 3)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("ui_accept"):
		act("save")
		get_viewport().set_input_as_handled()
		return
	super._nav(e)

func act(a: String, arg = null) -> void:
	match a:
		"stab":
			stab = int(arg)
		"sticker":
			st_sel[stab] = String(arg)
			_apply_stickers()
		"paint":
			if fe:
				fe.call("_activate_main", 5)   # pokój malowania z oryginału
			return
		"save":
			Controls.set_var("playertype", _type())
			Controls.set_var("playerskin", String(skins[skin_sel]) if skin_sel < skins.size() else "")
			for k in 3:
				Controls.set_var("playersticker%d" % (k + 1), String(st_sel[k]))
			Controls.save()
			if fe:
				var acs: Array = fe.get("DF_AIRCRAFT")
				var i := acs.find(_type())
				if i >= 0:
					fe.get("df")["ac"] = i
			_saved_msg = 3.0
		"fly":
			return
		_:
			super.act(a, arg)
			return
	queue_redraw()
