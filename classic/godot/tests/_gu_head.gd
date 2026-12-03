extends Node
# diagnostyka Etapu 59: kierunek przodu pojazdów naziemnych i model
func _ready():
	await get_tree().create_timer(0.5).timeout
	var g = get_parent()
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if a.has("gai") and a["gai"].body:
			var b: Basis = a["node"].global_transform.basis
			print("GU %s typ=%s przód(b.z)=%s pół=%s środek=%s" % [a["name"], a["type"], str(b.z), str(a["gai"].body.half), str(a["gai"].body.center)])
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if a.has("gai") and a["gai"].muzzles.size() > 0:
			var n: Node3D = a["node"]
			var mz: Node3D = a["gai"].muzzles[0]
			var loc: Vector3 = n.global_transform.affine_inverse() * mz.global_position
			print("LUFA %s wylot lokalnie=%s (z>0 → przód +z)" % [a["name"], str(loc)])
