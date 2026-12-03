extends Node
# diagnostyka Etapu 59: kamera po stronie +z węzła pojazdu (OA_GU_VIEW=<nazwa>)
func _ready():
	process_priority = 1000

func _process(_d):
	var g = get_parent()
	var nm := OS.get_environment("OA_GU_VIEW").to_lower()
	if not g.by_name.has(nm):
		return
	var n: Node3D = g.actors[g.by_name[nm]]["node"]
	var b := n.global_transform.basis
	g.camera.global_position = n.global_position + b.z.normalized() * 1.3 + b.x.normalized() * 0.5 + Vector3(0, 0.45, 0)
	g.camera.look_at(n.global_position + Vector3(0, 0.05, 0), Vector3.UP)
