extends SceneTree
func _init():
	for w in ["allied_1", "allied_2"]:
		var n = load("res://converted/worlds/%s.glb" % w).instantiate()
		var out = []
		for c in n.find_children("*", "MeshInstance3D", true, false):
			var s = String(c.name).to_lower()
			if s.begins_with("doorway") or s.contains("stair") or s.contains("portal"):
				var m = c.get_meta("extras", {})
				out.append("%s[%s]@%s" % [s, m.get("room","?"), (c.transform * c.get_aabb()).get_center()])
		print(w, ": ", out)
	quit()
