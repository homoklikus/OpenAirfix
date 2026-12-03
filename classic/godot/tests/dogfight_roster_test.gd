# Test (Etap 74): dogfight._roster_add — blok profilu PKIL/PDEA += 1 dla gracza lokalnego (NfPlayer 0x1005918e /
# 0x10059269). Użycie: godot --headless --path godot -s res://tests/dogfight_roster_test.gd
extends SceneTree

class FakeGame extends Node3D:
	var pilot_name := "_oa_test_roster"
	func _log(s: String) -> void:
		print(s)

func _init() -> void:
	var errors := 0
	var R = load("res://scripts/roster.gd").new()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://Rosters"))
	var path := "user://Rosters/_oa_test_roster.roster"
	R.set_string("NAME", "_oa_test_roster")
	R.set_int("PKIL", 2)
	R.save_file(path)
	var g := FakeGame.new()
	var df = load("res://scripts/dogfight.gd").new()
	df.game = g
	df._roster_add("PKIL")
	df._roster_add("PDEA")
	df._roster_add("PDEA")
	var R2 = load("res://scripts/roster.gd").new()
	R2.load_file(path)
	if R2.get_int("PKIL") != 3: errors += 1; print("BŁĄD PKIL ", R2.get_int("PKIL"))
	if R2.get_int("PDEA") != 2: errors += 1; print("BŁĄD PDEA ", R2.get_int("PDEA"))
	if R2.get_string("NAME") != "_oa_test_roster": errors += 1; print("BŁĄD NAME")
	# rangi (Dogfighter.exe 0x40f651…0x40fb38)
	var FE = load("res://scripts/frontend.gd")
	for pair in [[0, 442], [-1000, 442], [-1001, 441], [999, 442], [1000, 443], [-150001, 434], [549999, 455], [9999999, 455], [2500, 444]]:
		var got: int = FE.rank_text_id(pair[0])
		if got != pair[1]:
			errors += 1
			print("BŁĄD ranga ", pair, " → ", got)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	df.free()
	g.free()
	print("WYNIK: %d błędów" % errors)
	quit(errors)
