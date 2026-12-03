extends SceneTree
func _init():
	var n = load("res://converted/worlds/allied_1.glb").instantiate()
	for c in n.find_children("*", "", true, false):
		var nm = String(c.name).to_lower()
		if nm.contains("kidsroom") or nm.contains("switch") or nm.contains("door_k"):
			print("N ", c.name, " ", c.get_class(), " parent=", c.get_parent().name, " o=", c.transform.origin, " meta=", c.get_meta("extras", null))
	quit()
