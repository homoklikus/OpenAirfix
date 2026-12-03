extends SceneTree
func _init():
	var m = OaMission.new()
	m.set_game_dir(OS.get_environment("HOME") + "/mnt/Airfix Dogfighter", "Polski")
	var d = m.world_portals("Game\\Worlds\\allied_1.world")
	print("rooms ", d.get("rooms"), " err ", d.get("error", ""))
	for p in d.get("portals", []):
		print("P %s room=%s type=%d proom=%s pos=%s c=%s z=%s" % [p["name"], d["rooms"].get(p["room"], p["room"]), p["portal_type"], d["rooms"].get(p["portal_room"], p["portal_room"]), p.get("position"), p.get("center"), p.get("axis_z")])
	m.free()
	quit()
