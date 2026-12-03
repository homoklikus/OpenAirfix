# Etap 224 (R75): siatki obiektów poziomu spoza domu w pokoju gracza — extras (statyczność, pochodzenie)
extends Node
var done := false
func _process(_d):
	var g = get_parent()
	if done or g.time < 0.3: return
	done = true
	var house: Node = g.level_root.get_node_or_null("House")
	for mi in g.level_root.find_children("*", "MeshInstance3D", true, false):
		if house and house.is_ancestor_of(mi): continue
		if g._level_room_of(mi) != OS.get_environment("OA_E224_ROOM"): continue
		var ex = mi.get_meta("extras") if mi.has_meta("extras") else {}
		var keys := []
		if ex is Dictionary:
			for k in ex: if str(k).begins_with("ccf_") or k in ["room"]: keys.append("%s=%s" % [k, str(ex[k]).left(30)])
		print("GEO ", str(mi.get_path()).replace(str(g.level_root.get_path()), ""), " vis=", mi.is_visible_in_tree(), " ", " ".join(keys))
