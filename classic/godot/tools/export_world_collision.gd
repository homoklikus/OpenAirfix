# Eksport geometrii kolizji światów (Etap 37) z archiwum gry do res://converted/collision/<świat>.json.
# Dane pochodzą z oryginalnych plików, więc wynik zostaje lokalnie (converted/ jest w .gitignore).
# Użycie: godot --headless --path . -s res://tools/export_world_collision.gd -- --game=<katalog gry> [--world=allied_1]
extends SceneTree

func _init() -> void:
	var game := ""
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game="): game = a.substr(7)
		elif a.begins_with("--world="): only = a.substr(8).to_lower()
	var m := OaMission.new()
	if game == "" or not m.set_game_dir(game, "English"):
		push_error("brak archiwum gry (--game=)")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://converted/collision"))
	var worlds := {}
	# Etap 74: także poziomy użytkownika (pojedynek) — ich światy to Game\Worlds\Dogfights\df_*.world
	for dir in ["res://converted/levels", "res://converted/levels_user"]:
		var lv := DirAccess.open(dir)
		if lv == null:
			continue
		for f in lv.get_files():
			if f.ends_with(".json"):
				var j = JSON.parse_string(FileAccess.get_file_as_string(dir + "/" + f))
				if j is Dictionary and j.get("world", "") != "":
					worlds[j["world"]] = true
	var n := 0
	for w in worlds:
		var name: String = String(w).get_file().get_basename().to_lower()
		if only != "" and name != only: continue
		var d: Dictionary = m.world_collision(w)
		if d.is_empty() or d.has("error"):
			print("pominięty ", w, " ", d.get("error", "brak danych"))
			continue
		var out := {"world": w, "rooms": d["rooms"], "static": [], "portal_bsp": [], "objects": []}
		for key in ["static", "portal_bsp"]:
			for r in d[key]:
				var tris := []
				for v in r["tris"]: tris.append_array([v.x, v.y, v.z])
				out[key].append({"tris": tris, "surface": Array(r["surface"]), "portal": Array(r["portal"]), "object": Array(r["object"])})
		for o in d["objects"]:
			var e: Dictionary = o.duplicate()
			if e.has("tris"):
				var tris := []
				for v in e["tris"]: tris.append_array([v.x, v.y, v.z])
				e["tris"] = tris
				e["surface"] = Array(e["surface"])
			out["objects"].append(e)
		# Etap 167 (audyt R11): portale CCF dla grafu pokoi AI (AfAIrouter) — z nimi tryb bez archiwum gry buduje graf
		# jak z archiwum (mission_game._build_router), bez przybliżenia z siatek doorway_*
		var wp: Dictionary = m.world_portals(w)
		if wp.has("portals"):
			var pl := []
			for pt in wp["portals"]:
				if not pt.has("position"):
					continue
				var ps: Vector3 = pt["position"]
				var az: Vector3 = pt["axis_z"]
				pl.append({"room": String(wp["rooms"].get(pt["room"], "")), "portal_room": String(wp["rooms"].get(pt["portal_room"], "")),
					"portal_type": int(pt["portal_type"]), "position": [ps.x, ps.y, ps.z], "axis_z": [az.x, az.y, az.z]})
			out["portals"] = pl
		var f := FileAccess.open("res://converted/collision/%s.json" % name, FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
		f.close()
		var ns := 0
		for r in out["static"]: ns += r["surface"].size()
		print("%s: pokoje %d, wielokąty static_bsp %d" % [name, out["rooms"].size(), ns])
		n += 1
	print("zapisano %d światów" % n)
	m.free()
	quit(0)
