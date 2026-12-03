extends SceneTree
func _init():
	for t in ["GuTiger", "GuChurchill", "GuGunEmplacement", "GuM20AA"]:
		var n = load("res://converted/units/%s.glb" % t).instantiate()
		var names = []
		for c in n.find_children("*", "", true, false):
			var s = String(c.name)
			if s.contains("tower") or s.contains("cannon") or s.contains("muzzle") or s.contains("mgun") or s.contains("thirdperson"):
				names.append("%s@%s" % [s, c.get_parent().name])
		print(t, ": ", names)
	quit()
