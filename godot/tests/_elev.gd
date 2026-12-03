extends Node
# Diagnostyka Etapu 92 (OA_ELEV=1): zgniecenie przez IaElevator (0x1000f210) — samolot gracza ustawiony pod
# podnośnikiem i zatrzymany, po 1 s trafienie „trigger” (alarm 8.5 s, opadanie); wynik w logu („zgniecenie”).
var t := 0.0
var uid := 0
var spot := Vector3()
var started := false

func _process(dt: float) -> void:
	t += dt
	var g = get_parent()
	if uid == 0:
		for u in g.actors:
			if g.actors[u]["type"] == "IaElevator":
				uid = u
		if uid == 0:
			return
		var m: Dictionary = g.interactives._mesh_entry(uid, "elevator")
		var mi: MeshInstance3D = m["node"]
		var box: AABB = mi.global_transform * mi.get_aabb()
		spot = Vector3(box.get_center().x, box.position.y - 1.5, box.get_center().z)
		# podłoga pod podnośnikiem: promień w dół po statycznym BSP pokoju podnośnika
		var ri := OaAircraft.world_room_index(String(g.actors[uid].get("room", "")))
		var top := Vector3(box.get_center().x, box.position.y - 0.05, box.get_center().z)
		var fh: Dictionary = OaAircraft.trace_line_flags(top, top - Vector3(0, 20, 0), ri, null, true, false, false, true)
		if fh["hit"]:
			spot.y = top.y - 20.0 * float(fh["t"]) + 0.3
		print("OA_ELEV pokój ", g.actors[uid].get("room", ""), " podłoga ", fh)
		# punkt pod siatką podnośnika (promień w dół trafia jego ciało dynamiczne) — podnośnik ma szyny, środek jest pusty
		var found := false
		for ix in range(1, 16):
			for iz in range(1, 16):
				var q := Vector3(box.position.x + box.size.x * ix / 16.0, box.end.y + 1.0, box.position.z + box.size.z * iz / 16.0)
				var hh: Dictionary = OaAircraft.trace_line_flags(q, Vector3(q.x, spot.y, q.z), ri, null, false, true, false, true)
				if hh["hit"]:
					var bn = OaAircraft.world_body_node(int(hh["source"]))
					if bn is Node and (bn as Node).get_parent() == mi:
						spot.x = q.x
						spot.z = q.z
						found = true
						break
			if found:
				break
		print("OA_ELEV punkt pod siatką: ", found, " ", spot)
		print("OA_ELEV podnośnik ", g.actors[uid]["name"], " AABB ", box, " punkt gracza ", spot)
	var pu := 0
	for u in g.actors:
		if g.actors[u]["kind"] == "player":
			pu = u
	if pu == 0:
		return
	var pl = g.actors[pu]["node"]
	if pl is OaAircraft and g.actors[pu]["alive"]:
		(pl as OaAircraft).global_position = spot
		(pl as OaAircraft).reset_motion()
	if t >= 2.0 and not started:
		started = true
		g.interactives._elevator_shot(uid, "trigger")
		print("OA_ELEV trafienie trigger, t = ", t, " stan ", g.interactives.state[uid])
	if t >= 16.0:
		print("OA_ELEV koniec, gracz żyje: ", g.actors[pu]["alive"], " zdrowie ", g.actors[pu].get("health", "?"))
		get_tree().quit()
