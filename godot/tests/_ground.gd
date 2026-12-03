extends Node
# Diagnostyka Etapu 101 (OA_GROUND=1): powierzchnia pod samolotem gracza na postoju — ciało, węzeł, wysokość.
var t := 0.0
var done := false

func _process(dt: float) -> void:
	t += dt
	if done or t < 3.0:
		return
	done = true
	var g = get_parent()
	var ac: OaAircraft = g.actors[g.player_uid]["node"]
	var p := ac.global_position
	var h: Dictionary = OaAircraft.trace_world(p, p - Vector3(0, 1, 0), ac.get_room(), true, true)
	print("OA_GROUND gracz ", p, " trafienie ", h)
	var src := int(h.get("source", h.get("src", 0)))
	var extra := []
	for e in OS.get_environment("OA_GROUND_BODIES").split(",", false):
		extra.append(int(e))
	for s in [src, -57] + extra:
		var n = OaAircraft.world_body_node(s)
		if n:
			print("OA_GROUND ciało ", s, " ", n.get_path(), " początek ", n.global_position, " skala ", n.global_transform.basis.get_scale())
			var par = n.get_parent()
			while par and par != g:
				print("OA_GROUND   rodzic ", par.name, " ", par.position, " ", par.rotation)
				par = par.get_parent()

	var base = g.get_node_or_null("allied1/Rooms/kids_room/ally_base/GuAllyBase")
	if base:
		_dump(base, 0)

func _dump(n: Node, d: int) -> void:
	var extra := ""
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		var mi := n as MeshInstance3D
		var bb: AABB = mi.global_transform * mi.get_aabb()
		extra = " y %.4f..%.4f x %.2f..%.2f widoczny %s" % [bb.position.y, bb.end.y, bb.position.x, bb.end.x, mi.is_visible_in_tree()]
	if d <= 2 or extra != "":
		print("OA_GROUND ", "  ".repeat(d), n.name, extra)
	for c in n.get_children():
		_dump(c, d + 1)

# Etap 107: OA_GROUND_TREE=<ścieżka względna od GuAllyBase> — drzewo węzła z flagą LOD
func _ready() -> void:
	var p := OS.get_environment("OA_GROUND_TREE")
	if p == "":
		return
	await get_tree().create_timer(2.0).timeout
	var root := get_tree().root.find_child("GuAllyBase", true, false)
	if root == null:
		print("OA_GROUND_TREE brak GuAllyBase")
		return
	_dump2(root, 0)

func _dump2(n: Node, d: int) -> void:
	if d > 4:
		return
	var info := ""
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		info = " mesh trójkąty=%d widoczny=%s LOD=%s" % [mi.mesh.get_faces().size() / 3 if mi.mesh else 0, mi.visible, OaLod.is_lod(mi)]
	print("OA_GROUND_TREE ", "  ".repeat(d), n.name, info)
	for c in n.get_children():
		_dump2(c, d + 1)
