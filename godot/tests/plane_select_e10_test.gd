# Etap 309 (E10) [rozszerzenie]: okno wyboru maszyny w pojedynku (OaPlaneSelectExt) — lista tylko dozwolonych maszyn,
# wybór z playertype, kamuflaż z playerskin, „Leć!” → on_settings_closed(typ) i zapis playertype / playerskin,
# klawisze ↑↓ nie wychodzą poza listę dozwolonych, „Wyjście do menu” → _to_campaign("main").
#   godot --headless --path . --script res://tests/plane_select_e10_test.gd
extends SceneTree

class FakeGame extends Node:
	var language := "Polski"
	var texts := {}
	var exited := ""
	func _to_campaign(s := "missel") -> void:
		exited = s

class FakeDf extends Node:
	var game
	var closed := ""
	func on_settings_closed(t: String) -> void:
		closed = t

var fails := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "BŁĄD ") + m)
	if not c:
		fails += 1

func _init() -> void:
	var g := FakeGame.new()
	var d := FakeDf.new()
	d.game = g
	root.add_child(g)
	root.add_child(d)
	Controls.set_var("playertype", "AcFw190")
	Controls.set_var("playerskin", "")
	var w := OaPlaneSelectExt.new()
	root.add_child(w)
	await process_frame
	w.setup(d, ["AcSpitfire", "AcFw190", "AcF16"])
	ok(w.allowed.size() == 3, "lista tylko dozwolonych: %d" % w.allowed.size())
	ok(w._type() == "AcFw190", "wybór z playertype: %s" % w._type())
	ok(w.visible, "okno widoczne po setup")
	w.act("pick", 0)   # AcSpitfire
	ok(w._type() == "AcSpitfire", "klik w liście: %s" % w._type())
	var not_allowed := -1
	for i in w.AC.size():
		if w.AC[i][0] == "AcStuka":
			not_allowed = i
	w.act("pick", not_allowed)
	ok(w._type() == "AcSpitfire", "maszyna spoza listy ignorowana")
	if w.skins.size() > 1:
		w.act("skin", 1)
	var sk := String(w.skins[w.skin_sel]) if w.skin_sel < w.skins.size() else "Textures"
	w.act("fly")
	ok(d.closed == "AcSpitfire" and not w.visible, "Leć! → on_settings_closed(%s), okno ukryte" % d.closed)
	ok(Controls.get_var("playertype", "") == "AcSpitfire" and Controls.get_var("playerskin", "") == sk, "zapis playertype / playerskin (%s)" % sk)
	w.open()
	ok(w.visible and w._type() == "AcSpitfire", "ponowne otwarcie (po zestrzeleniu) z ostatnią maszyną")
	w.act("exit")
	ok(g.exited == "main", "Wyjście do menu → _to_campaign(main)")
	print("wynik: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	quit(1 if fails else 0)
