# Etap 79: test formatów edytora domu (OaHouseLevel) na poziomach z gry.
#   godot --headless --path godot -s res://tests/house_level_test.gd [-- --game=<katalog gry>]
# Dla każdego User\Save\Levels\*.level z gry:
#   1. skrypt .afs wygenerowany z .level == plik .afs z gry (bez różnicy CRLF/LF),
#   2. zapis .level po odczycie == plik z gry poza wartością chunku GCCS,
#   3. GCCS liczony algorytmem z kodu == wynik weryfikatora work/pomiary/etap79/gccs.py (podany w OA_GCCS_REF).
# Na końcu zapis/odczyt w user:// (katalog testowy) i budowa sceny poziomu.
extends SceneTree

func _init() -> void:
	var game := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="):
			game = a.substr(7)
	OaUi.setup(game, "Polski")
	var ref := {}
	if OS.has_environment("OA_GCCS_REF"):
		for line in FileAccess.get_file_as_string(OS.get_environment("OA_GCCS_REF")).split("\n", false):
			var p := line.split(" ")
			if p.size() >= 3:
				ref[p[0].get_basename()] = int(p[2])
	var errors := 0
	var names := OaHouseLevel._game_files("User\\Save\\Levels", ".level")
	names.sort()
	if names.is_empty():
		print("BŁĄD: brak poziomów z gry")
		errors += 1
	for f in names:
		var n: String = f.get_basename()
		var b := OaUi.read("User\\Save\\Levels\\" + f)
		var lv := OaHouseLevel.parse_level(b)
		var afs := OaUi.read("User\\Save\\Levels\\%s.afs" % n)
		var orig := ""
		for x in afs:
			orig += String.chr(x)
		orig = orig.replace("\r\n", "\n")
		var gen := OaHouseLevel.afs_text(n, lv)
		var ok_afs := gen == orig
		var ok_bytes := OaHouseLevel.afs_bytes(n, lv) == afs
		# zapis z zachowaniem oryginalnego GCCS: podmiana wartości w chunku
		var w := OaHouseLevel.write_level(lv)
		var w2 := w.duplicate()
		var ch_off := 8 + 8 + _chunk_len(w, 8)
		w2.encode_s32(ch_off + 8, int(lv["gccs"]))
		var ok_level := w2 == b
		var g := OaHouseLevel.gccs(lv)
		var ok_g: bool = (not ref.has(n)) or ref[n] == g
		print("%-22s afs %s  afs-bajty %s  level %s  gccs %d (plik %d)%s" % [n, "OK" if ok_afs else "RÓŻNE",
			"OK" if ok_bytes else "RÓŻNE", "OK" if ok_level else "RÓŻNE", g, lv["gccs"],
			"" if ok_g else "  ≠ wzorzec %d" % ref.get(n, 0)])
		if not ok_afs:
			var a := gen.split("\n")
			var o := orig.split("\n")
			for i in range(min(a.size(), o.size())):
				if a[i] != o[i]:
					print("   wiersz %d:\n   gen: %s\n   gra: %s" % [i + 1, a[i], o[i]])
					break
		if not (ok_afs and ok_bytes and ok_level and ok_g):
			errors += 1
	# zapis do user:// i odczyt
	if names.size() > 0:
		var lv := OaHouseLevel.parse_level(OaUi.read("User\\Save\\Levels\\" + names[0]))
		var tn := "__oa_test_level"
		if not OaHouseLevel.save(tn, lv):
			print("BŁĄD zapisu w user://")
			errors += 1
		else:
			var back := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(tn))
			if back.get("objects", []).size() != lv["objects"].size() or back["world"] != lv["world"]:
				print("BŁĄD odczytu zapisanego poziomu")
				errors += 1
			if not tn in OaHouseLevel.all_levels():
				print("BŁĄD: zapisany poziom nie na liście")
				errors += 1
			var sc := OaHouseLevel.build_scene(back, tn)
			var cnt := sc.get_node("Rooms").find_children("*", "Node3D", false, false).size()
			var objs := 0
			for r in sc.get_node("Rooms").get_children():
				objs += r.get_child_count()
			print("scena: House %s, pokoi %d, obiektów %d/%d, interaktywnych %d" % [sc.has_node("House"), cnt, objs,
				lv["objects"].size(), sc.get_node("Interactive").get_child_count() if sc.has_node("Interactive") else 0])
			if objs != lv["objects"].size() or not sc.has_node("House"):
				errors += 1
			sc.free()
			for e in [".level", ".afs"]:
				DirAccess.remove_absolute(OaHouseLevel.user_path(tn, e))
	# świat
	var wb := OaUi.read("Game\\Worlds\\Dogfights\\df_1.world")
	var wd := OaHouseLevel.parse_world(wb)
	print("df_1.world: %s, pięter %d, pokoi %d, światy dogfight: %d" % [wd.get("name", "?"), wd.get("floors", []).size(),
		wd.get("rooms", []).size(), OaHouseLevel.world_files().size()])
	if wd.get("floors", []).size() != 4 or wd.get("rooms", []).size() != 17:
		errors += 1
	OaHouseLevel.clear_cache()
	print("WYNIK: %d błędów" % errors)
	OaDisplay.quit(self, 1 if errors else 0)

func _chunk_len(b: PackedByteArray, o: int) -> int:
	return b.decode_u32(o + 4)
