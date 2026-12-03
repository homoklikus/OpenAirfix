extends SceneTree
# Etap 185: test przycinania portalu 2. poziomu do ostrosłupa kamera–portal 1. poziomu (house_editor._frustum_planes / _clip_poly)
func _init() -> void:
	var he = load("res://scripts/house_editor.gd").new()
	var cp := Vector3.ZERO
	var a := Vector3(-1, -1, -1); var b := Vector3(1, -1, -1); var c := Vector3(0, 1, -1)
	var planes: Array = he._frustum_planes(cp, a, b, c)
	var cases := {"wewnątrz": [Vector3(-0.2, -0.2, -2), Vector3(0.2, -0.2, -2), Vector3(0, 0.2, -2)],
		"przed portalem": [Vector3(-0.1, -0.1, -0.5), Vector3(0.1, -0.1, -0.5), Vector3(0, 0.1, -0.5)],
		"poza ostrosłupem": [Vector3(5, 5, -2), Vector3(6, 5, -2), Vector3(5, 6, -2)],
		"częściowo": [Vector3(0, -0.5, -2), Vector3(4, -0.5, -2), Vector3(0, 0.5, -2)]}
	for k in cases:
		var poly := PackedVector3Array(cases[k])
		for pl in planes:
			poly = he._clip_poly(poly, pl)
			if poly.size() < 3:
				break
		print("CLIP %s: %d wierzchołków" % [k, poly.size() if poly.size() >= 3 else 0])
	he.free()
	quit()
