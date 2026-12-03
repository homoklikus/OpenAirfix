# Etap 285 (E7) [rozszerzenie]: generator poziomów — wszystkie światy df_1…9, ziarna 1–2; powtarzalność (to samo ziarno
# → te same bajty .level), poprawność pliku (parse_level), liczba miejsc startu i znajdziek, pokoje z listy świata.
#   godot --headless --path . --script res://tests/level_gen_test.gd   (OA_GEN_KEEP=1 — poziomy zostają w user://)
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
	for w in OaLevelGen.worlds():
		for sd in [1, 2]:
			var g := OaLevelGen.new()
			var r := g.generate(w, sd, 2)
			if r.is_empty():
				ok(false, "%s/%d: brak poziomu (%s)" % [w, sd, g.log_lines])
				continue
			var lv: Dictionary = r["lv"]
			var st := 0
			var pu := 0
			var other := 0
			var rooms := {}
			for o in lv["objects"]:
				var bn := String(o["path"]).get_file().get_basename()
				rooms[o["room"]] = true
				if bn == "HeYellow": st += 1
				elif bn.begins_with("Pu"): pu += 1
				else: other += 1
			var bytes := OaHouseLevel.write_level(lv)
			var back := OaHouseLevel.parse_level(bytes)
			var g2 := OaLevelGen.new()
			var r2 := g2.generate(w, sd, 2)
			var same: bool = not r2.is_empty() and OaHouseLevel.write_level(r2["lv"]) == bytes
			ok(st >= 2 and pu >= 4 and back["objects"].size() == lv["objects"].size() and same,
				"%s/%d: start %d, znajdźki %d, inne %d, pokoje %s, powtarzalny %s" % [w, sd, st, pu, other, rooms.keys(), same])
			if OS.has_environment("OA_GEN_KEEP"):
				OaHouseLevel.save(String(r["name"]), lv)
	print("czas %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("level_gen: %d błędów" % fails)
	quit(1 if fails else 0)
