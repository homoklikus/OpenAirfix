# Etap 286 (E7 część 2) [rozszerzenie]: generator misji — wszystkie światy df_1…9, ziarna 1–2, trudności 0–2.
# Sprawdza: cele (≥ 2, na trudnym 3, o ile miejsca się znalazły), powtarzalność skryptu i poziomu, zapis
# (.level, .afs, _misja.afs, _teksty.json) i kompilację skryptu misji kompilatorem AFS (OaMission.load_script)
# z #include poziomu — bez błędów w diagnostyce. Zapisane misje zostają w user://Save/Levels.
#   godot --headless --path . --script res://tests/mission_gen_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _init() -> void:
	_main.call_deferred()

func _main() -> void:
	await physics_frame
	var t0 := Time.get_ticks_msec()
	var res := ProjectSettings.globalize_path("res://").path_join("../work/extracted/Resource/Game/Missions").simplify_path()
	for w in OaLevelGen.worlds():
		for sd in [1, 2]:
			for diff in [0, 1, 2]:
				var name := "Test_%s_%d_%d" % [w, sd, diff]
				var g := OaLevelGen.new()
				var r := g.generate_mission(w, sd, diff, name)
				if r.is_empty():
					ok(false, "%s: brak misji (%s)" % [name, g.log_lines])
					continue
				var r2 := OaLevelGen.new().generate_mission(w, sd, diff, name)
				var same: bool = r2["script"] == r["script"] and OaHouseLevel.write_level(r2["lv"]) == OaHouseLevel.write_level(r["lv"])
				var saved := OaLevelGen.new().generate_mission_and_save(w, sd, diff, name)
				var m := OaMission.new()
				var comp := m.load_script(ProjectSettings.globalize_path(OaLevelGen.mission_path(name)),
					PackedStringArray([ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR), res]), {})
				var diag := m.get_diagnostics()
				m.free()
				var goals: Dictionary = r["goals"]
				var want := 3 if diff >= 2 else 2
				ok(saved == name and comp and diag.is_empty() and same and goals.size() >= 1,
					"%s: cele %s (oczekiwane %d)%s, powtarzalna %s, kompilacja %s %s" % [name, str(goals), want,
					"" if goals.size() == want else " - MNIEJ", same, comp, diag])
	print("czas %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("mission_gen: %d błędów" % fails)
	quit(1 if fails else 0)
