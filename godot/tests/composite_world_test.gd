# Etap 287 (E7 część 3) [rozszerzenie]: dom złożony — ziarna 1–8, 2–4 pokoje: spójność kolizji (indeksy portali
# w zakresie, każdy korytarz ma portale do obu pokoi i one do niego, portale symetryczne), brak nachodzenia pokoi,
# powtarzalność, siatki domu (pokoje po zmianie nazwy, korytarze, zaślepki).
#   godot --headless --path . --script res://tests/composite_world_test.gd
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
	for sd in range(1, 9):
		var n := 2 + sd % 3
		var cw := OaCompositeWorld.new()
		var d := cw.compose(sd, n, "Dom_test_%d" % sd)
		if d.is_empty():
			ok(false, "ziarno %d: brak domu %s" % [sd, cw.log_lines])
			continue
		var col: Dictionary = d["collision"]
		var nr: int = col["rooms"].size()
		var bad := 0
		var links := {}
		for i in nr:
			for k in col["static"][i]["portal"].size():
				var p := int(col["static"][i]["portal"][k])
				if p >= nr or p == i:
					bad += 1
				elif p >= 0:
					links["%d>%d" % [i, p]] = true
		var asym := 0
		for key in links:
			var ab: PackedStringArray = String(key).split(">")
			if not links.has("%s>%s" % [ab[1], ab[0]]):
				asym += 1
		var corr_ok := true
		for c in d["corridors"]:
			var ci: int = col["rooms"].find(c["name"])
			var outs := 0
			for key in links:
				if String(key).begins_with("%d>" % ci):
					outs += 1
			corr_ok = corr_ok and outs == 2
		var d2 := OaCompositeWorld.new().compose(sd, n, "Dom_test_%d" % sd)
		var same := JSON.stringify(d2) == JSON.stringify(d)
		OaCompositeWorld.save(d)
		var house := OaCompositeWorld.build_house(OaCompositeWorld.world_path("Dom_test_%d" % sd))
		var nm := house.get_child_count()
		var rooms_seen := {}
		for ch in house.get_children():
			rooms_seen[String(ch.get_meta("extras", {}).get("room", ""))] = true
		house.free()
		ok(bad == 0 and asym == 0 and corr_ok and same and nm > 10 and rooms_seen.size() == nr,
			"ziarno %d: pokoje %s, korytarze %d, zaślepki %d, siatki %d, złe portale %d, niesymetryczne %d, korytarze z 2 portalami %s, powtarzalny %s" % [
			sd, col["rooms"], d["corridors"].size(), d["caps"].size(), nm, bad, asym, corr_ok, same])
	# poziom pojedynku i misja z generatora na domu złożonym; skrypt misji kompiluje się kompilatorem AFS
	var res := ProjectSettings.globalize_path("res://").path_join("../work/extracted/Resource/Game/Missions").simplify_path()
	for sd in [11, 12, 13]:
		var lg := OaLevelGen.new()
		var w := lg.compose_world(sd, 2, "Dom_test_%d" % sd)
		var lvl := OaLevelGen.new().generate_and_save(w, sd, 2, "Gen_Dom_test_%d" % sd)
		var g := OaLevelGen.new()
		var mis := g.generate_mission_and_save(w, sd, 2, "Misja_Dom_test_%d" % sd)
		var m := OaMission.new()
		var comp := mis != "" and m.load_script(ProjectSettings.globalize_path(OaLevelGen.mission_path(mis)),
			PackedStringArray([ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR), res]), {})
		var diag := m.get_diagnostics()
		m.free()
		var lv := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(lvl)) if lvl != "" else {}
		ok(w != "" and lvl != "" and comp and diag.is_empty() and OaCompositeWorld.is_composite(String(lv.get("world", ""))),
			"ziarno %d: świat %s, poziom %s, misja %s %s, kompilacja %s %s" % [sd, w, lvl, mis, g.log_lines, comp, diag])
	print("czas %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	print("composite_world: %d błędów" % fails)
	quit(1 if fails else 0)
