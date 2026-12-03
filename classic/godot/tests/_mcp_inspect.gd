extends SceneTree
func _init():
	var ps = load("res://converted/worlds/allied_1.glb")
	var n = ps.instantiate()
	var rooms = {}
	var cnt = 0
	for c in n.find_children("*", "MeshInstance3D", true, false):
		cnt += 1
		var m = c.get_meta("extras", null)
		var r = m.get("room", "?") if m is Dictionary else "?"
		rooms[r] = rooms.get(r, 0) + 1
		var nm = String(c.name).to_lower()
		if nm.contains("door") or nm.contains("switch") or nm.contains("hatch"):
			print("NODE ", c.name, " parent=", c.get_parent().name, " room=", r, " aabb=", c.get_aabb(), " xf=", c.global_transform.origin if c.is_inside_tree() else c.transform.origin)
	print("meshes ", cnt, " rooms ", rooms)
	quit()
