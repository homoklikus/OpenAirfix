extends Node
var done := false
func _process(_d):
	var g = get_parent()
	if done or g.time < 0.3: return
	done = true
	for mi in g.level_root.find_children("*", "MeshInstance3D", true, false):
		var ex = mi.get_meta("extras") if mi.has_meta("extras") else null
		if not (ex is Dictionary and bool(ex.get("ccf_static", false))): continue
		var sb := 0
		for c in mi.get_children():
			if c is StaticBody3D: sb += 1
		var p := str(mi.get_path())
		if p.contains("kids_room"):
			print("ST ", p.get_slice("/", 6), " ciało=", sb, " v=", mi.mesh.get_faces().size()/3)
