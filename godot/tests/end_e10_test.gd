# Etap 311 (E10) [rozszerzenie]: podsumowanie misji (OaEndExt) — wiersze punktacji jak SCORE_ROWS (bez zer), wynik
# misji i całkowity, osiągnięcia tylko po sukcesie, przyciski → _end_choice(0 / 1).
#   godot --headless --path . --script res://tests/end_e10_test.gd
extends SceneTree

class FakeGame extends Node:
	var language := "Polski"
	var texts := {}
	var result := "MISJA ZAKOŃCZONA SUKCESEM"
	var end_score := {"counts": {"ackills": 2, "gukills": 0, "paintglue": 1, "crashes": 1}, "total": 2 * 150 + 250 - 1000}
	var end_total_before := 5000
	var console_vars := {"newweapon": "true"}
	var medals := []
	var SCORE_ROWS := [["ackills", 150], ["gukills", 50], ["wukills", 200], ["friendlykills", -200], ["armor", 5],
		["fuel", 5], ["tech_star", 25], ["tech_cross", 25], ["paintglue", 250], ["schematics", 500], ["modelkits", 500],
		["crashes", -1000]]
	var choice := -1
	func _end_choice(i: int) -> void:
		choice = i

var fails := 0
func ok(c: bool, m: String) -> void:
	print(("OK   " if c else "BŁĄD ") + m)
	if not c:
		fails += 1

func _init() -> void:
	var g := FakeGame.new()
	root.add_child(g)
	var w := OaEndExt.new()
	w.game = g
	root.add_child(w)
	await process_frame
	w.build()
	var names: Array = w.rows.map(func(r): return r[0])
	ok(names == ["ackills", "paintglue", "crashes"], "wiersze bez zer, kolejność SCORE_ROWS: %s" % [names])
	ok(w.rows[0][3] == 300 and w.rows[2][3] == -1000, "razem = liczba × wartość")
	ok(w.mission_total() == -450, "wynik misji %d" % w.mission_total())
	var ach: Array = w.achievements()
	ok(ach.size() == 1, "osiągnięcia po sukcesie: %s" % [ach])
	g.result = "MISJA NIEUDANA"
	ok(w.achievements().is_empty(), "bez osiągnięć po porażce")
	w.size = Vector2(1920, 1080)
	w._t = 10.0
	w.queue_redraw()
	await process_frame
	var hit := -1
	for z in w._zones:
		if z[1] == "c1":
			var e := InputEventMouseButton.new()
			e.button_index = MOUSE_BUTTON_LEFT
			e.pressed = false
			e.position = (z[0] as Rect2).get_center()
			w._gui_input(e)
			hit = g.choice
	ok(hit == 1, "przycisk wyjścia → _end_choice(1)")
	print("wynik: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	quit(1 if fails else 0)
