extends Node
var t := 0.0
var done := false
func _process(dt):
	t += dt
	if done or t < 2.0: return
	done = true
	var g = get_parent()
	var n := 0
	var ident := 0
	for mi in g.level_root.find_children("*", "MeshInstance3D", true, false):
		n += 1
		if (mi as Node3D).global_transform.origin.length() < 1e-4: ident += 1
		if n < 8 or String(mi.name).begins_with("firescreen"):
			print("LMDBG ", mi.get_path(), " poz ", mi.global_position, " aabb ", mi.get_aabb(), " skala ", mi.global_transform.basis.get_scale())
	print("LMDBG siatek ", n, " w początku układu ", ident)
