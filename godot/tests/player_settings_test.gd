# Test okna „Ustawienia gracza” (Etap 78, scripts/gui_player_settings.gd): układ AfWindow, kolejność list,
# zmienne sets player*, kliknięcia zakładek / list / przycisków.
# Uruchomienie: xvfb-run godot --path godot -s res://tests/player_settings_test.gd [-- --game=<katalog gry>]
extends SceneTree

const Settings := preload("res://scripts/gui_player_settings.gd")
const AIRCRAFT := ["AcMustang", "AcHurricane", "AcSpitfire", "AcDauntless", "AcTyphoon", "AcHellcat",
	"AcBlackWidow", "AcStuka", "AcBf109", "AcFw190", "AcFiatG50", "AcZero", "AcKomet", "AcMe262"]

class FakeGame extends Node:
	var texts := {}
	var menu := false
	func _to_campaign(_s := "main") -> void:
		menu = true

class FakeDf extends RefCounted:
	var game
	var closed := ""
	func on_settings_closed(t: String) -> void:
		closed = t

var errors := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		print("BŁĄD ", what)

func _init() -> void:
	var game_dir := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="):
			game_dir = a.substr(7)
	OaUi.setup(game_dir, "Polski")
	Controls.load_all(game_dir)
	var saved := {}
	for k in ["playertype", "playerskin", "playersticker1", "playersticker2", "playersticker3"]:
		saved[k] = Controls.get_var(k, "")
	Controls.set_var("playertype", "AcSpitfire")
	Controls.set_var("playerskin", "")
	for k in 3:
		Controls.set_var("playersticker%d" % (k + 1), "")
	var g := FakeGame.new()
	var root_dir := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var tj = JSON.parse_string(FileAccess.get_file_as_string(root_dir.path_join("work/texts/loc_Polski.json")))
	if tj is Dictionary:
		g.texts = tj.get("text", {})
	root.add_child(g)
	var df := FakeDf.new()
	df.game = g
	var w := Settings.new()
	root.add_child(w)
	w.setup(df, AIRCRAFT)
	# układ: AfWindow styl 1 360×295 na środku 640×480 → ramka (128, 69), obszar (140, 101) [kod]
	check(OaUi.af_centered(1, 360, 295) == Vector2(128, 69), "położenie okna %s" % OaUi.af_centered(1, 360, 295))
	check(OaUi.af_content(1, Vector2(128, 69)) == Vector2(140, 101), "obszar okna")
	check(OaUi.af_size(2, 150, 115) == Vector2(160, 125), "rozmiar okna stylu 2")
	# lista modeli odwrócona (Attach na początek) [kod]
	check(w.types[0] == "AcMe262" and w.types[13] == "AcMustang", "kolejność modeli %s" % [w.types])
	check(w.type() == "AcSpitfire", "SelectAircraft(playertype)")
	if game_dir != "" or FileAccess.file_exists(root_dir.path_join("work/extracted/Resource/Game/Objects/AirCrafts/AcBf109.object")):
		check(w.names[w.types.find("AcBf109")] == "Messerschmitt Bf109", "nazwa z bloku NAME: %s" % w.names[w.types.find("AcBf109")])
	# kamuflaże bez „textures”, wybór pierwszego → sets playerskin [kod]
	for c in w.camos:
		check(String(c).to_lower() != "textures", "textures na liście kamuflaży")
	if w.camos.size() > 0:
		check(Controls.get_var("playerskin") == String(w.camos[0]), "playerskin = pierwszy kamuflaż")
	check(int(w.stats.get("speed", 0)) == 3 and int(w.stats.get("fuel", 0)) == 2, "paski Spitfire %s" % [w.stats])
	# naklejki: bez playerstickerN — brak zaznaczenia [kod: SelectStickers]
	check(w.st_sel == [-1, -1, -1], "naklejki bez zaznaczenia")
	await process_frame
	await process_frame
	w.queue_redraw()
	await process_frame
	await process_frame
	# zakładki od lewej: Samolot, Kamuflaże, Kalkomanie
	check(w._hit.has("tab0") and Rect2(w._hit["tab0"]).position.x < Rect2(w._hit["tab2"]).position.x, "kolejność zakładek")
	check(Rect2(w._hit["tab0"]).position == Vector2(156, 101), "pierwsza zakładka w (156, 101): %s" % Rect2(w._hit["tab0"]).position)
	# klik w wiersz listy modeli
	var L: Dictionary = w._hit["models"]
	var row: Array = L["rows"][0]
	w.click(Rect2(row[1]).get_center())
	check(w.model_sel == int(row[0]) and Controls.get_var("playertype") == w.type(), "klik w model")
	# zakładka Kalkomanie, wybór naklejki → sets playersticker1 (Wierzch)
	w.click(Rect2(w._hit["tab2"]).get_center())
	check(w.tab == 2, "klik w zakładkę")
	w.queue_redraw()
	await process_frame
	await process_frame
	if w.stickers.size() > 0:
		var SL: Dictionary = w._hit["stickers"]
		var r2: Array = SL["rows"][0]
		w.click(Rect2(r2[1]).get_center())
		check(Controls.get_var("playersticker1") == String(w.stickers[int(r2[0])]), "playersticker1")
		var n := 0
		if w.vp_model:
			n = w.vp_model.find_children("_oa_sticker_0*", "MeshInstance3D", true, false).size()
		check(n > 0, "naklejka na podglądzie")
	# Graj! — wciśnięcie i puszczenie na przycisku
	var pr: Rect2 = w._hit["play"]
	w.click(pr.get_center())
	w.release(pr.get_center())
	check(df.closed == w.type() and not w.visible, "Graj!")
	w.open()
	w.queue_redraw()
	await process_frame
	await process_frame
	var er: Rect2 = w._hit["exit"]
	w.click(er.get_center() + Vector2(40, 0))
	w.release(er.get_center() + Vector2(40, 0))
	check(g.menu, "Wyjście do głównego menu")
	for k in saved:
		Controls.set_var(k, saved[k])
	print("WYNIK ustawień gracza: %d błędów" % errors)
	w.queue_free()
	g.queue_free()
	await process_frame
	load("res://scripts/skins.gd").clear_cache()
	OaDisplay.quit(self, 1 if errors else 0)
