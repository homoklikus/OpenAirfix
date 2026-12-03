extends Node
# diagnostyka Etapu 60: obiekty świata pod węzłami interaktywnymi
func _ready():
	await get_tree().process_frame
	var g = get_parent()
	for o in g.world_collision["objects"]:
		var nl := String(o.get("null", ""))
		if OS.get_environment("OA_NULLS") in nl:
			print("NULL %s [%s] <- %s (mesh %s, tris %d)" % [nl, o.get("chain", ""), o["name"], o["mesh"], (o["tris"].size() / 3) if o.has("tris") else 0])
