extends Node
# Etap 95 (diagnostyka): kierunek normalnych (e1 × e2) trójkątów wody (15) i bariery (8) w danych BSP pokoi
func _ready() -> void:
	await get_tree().process_frame
	var g = get_parent()
	for ri in g.room_geo.size():
		var d: Dictionary = g.room_geo[ri]
		var t: PackedVector3Array = d["tris"]
		var s: PackedInt32Array = d["surface"]
		var st := {}
		for i in s.size():
			if s[i] != 15 and s[i] != 8:
				continue
			var n := (t[i * 3 + 1] - t[i * 3]).cross(t[i * 3 + 2] - t[i * 3]).normalized()
			var k := "%d:%s" % [s[i], "up" if n.y > 0.7 else ("down" if n.y < -0.7 else "side")]
			st[k] = st.get(k, 0) + 1
		if not st.is_empty():
			print("OA_SURFN pokój ", OaAircraft.world_room_name(ri), " ", st)
	get_tree().quit()
