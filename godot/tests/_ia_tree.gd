extends Node
# diagnostyka Etapu 64: poddrzewa węzłów obiektów interaktywnych (OA_IATREE = nazwy po przecinku)
func _ready():
	await get_tree().process_frame
	var g = get_parent()
	for nm in OS.get_environment("OA_IATREE").split(","):
		var n: Node = g.find_child(nm, true, false)
		if n == null:
			print("IATREE %s: brak" % nm)
			continue
		_dump(n, 0)
	for uid in g.actors:
		var a: Dictionary = g.actors[uid]
		if a["kind"] == "interactive":
			print("IAACT %s %s" % [a["type"], a["name"]])
func _dump(n: Node, d: int):
	var s := "  ".repeat(d) + n.name + " [" + n.get_class() + "]" + ((" <" + str(n.get_parent().get_path()).get_file() + ">") if d == 0 else "")
	if n is Node3D:
		s += " pos " + str((n as Node3D).position) + " rot " + str((n as Node3D).rotation) + " g " + str((n as Node3D).global_position)
	if n is MeshInstance3D:
		s += " aabb " + str((n as MeshInstance3D).get_aabb())
	if n.get_meta_list().size() > 0:
		s += " meta " + str(n.get_meta("extras", null))
	print("IATREE " + s)
	if d < 4:
		for c in n.get_children():
			_dump(c, d + 1)
