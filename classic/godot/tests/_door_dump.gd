extends Node
# diagnostyka Etapu 58: obrót siatek drzwi i kąt z INS3
func _ready():
	await get_tree().process_frame
	await get_tree().process_frame
	var g = get_parent()
	var dd: Dictionary = g._door_angles()
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if a["type"] != "IaDoor" or a.get("mesh") == null:
			continue
		var m: MeshInstance3D = a["mesh"]
		var q := m.global_transform.basis.get_rotation_quaternion()
		print("DRZWI %s yaw=%.1f° oś=%s kąt=%.1f° dane=%s" % [a["name"], rad_to_deg(m.rotation.y), str(q.get_axis()), rad_to_deg(q.get_angle()), str(dd.get(String(a["name"]).to_lower(), "?"))])
	if OS.has_environment("OA_OPEN_DOORS"):
		for u in g.actors:
			if g.actors[u]["type"] == "IaDoor":
				g._door(u, "open")
	for k in g.by_name:
		if String(k).begins_with("door"):
			print("BYNAME ", k, " ", g.actors[g.by_name[k]]["node"].global_position)
	print("DANE ", dd)
	for u in g.actors:
		var a2: Dictionary = g.actors[u]
		if a2["type"] == "IaDoor" and a2.get("mesh") != null:
			var m2: MeshInstance3D = a2["mesh"]
			print("SKALA %s scale=%s det=%.2f nazwa_siatki=%s" % [a2["name"], str(m2.scale), m2.global_transform.basis.determinant(), m2.name])
	if OS.has_environment("OA_DOOR_TRACK"):
		while true:
			await get_tree().create_timer(3.0).timeout
			for u in g.actors:
				var a2: Dictionary = g.actors[u]
				if a2["type"] == "IaDoor" and String(a2["name"]).begins_with("door_livingroom") and a2.get("mesh"):
					var m3: MeshInstance3D = a2["mesh"]
					var bb: AABB = m3.global_transform * m3.get_aabb()
					print("[%.1f] DRZWI %s otwarte=%s yaw=%.0f box=%s" % [g.time, a2["name"], a2["open"], rad_to_deg(m3.rotation.y), str(bb)])
	if OS.has_environment("OA_GAP_RAY"):
		var lr := OaAircraft.world_room_index("living_room")
		var nrm := Vector3(-0.73, 0, 0.68)
		var c0 := Vector3(22.07, 0.1, 23.95); var c1 := Vector3(23.94, 0.1, 25.56)
		while true:
			await get_tree().create_timer(5.0).timeout
			var s := ""
			for i in 9:
				var c := c0.lerp(c1, (i + 0.5) / 9.0)
				var h: Dictionary = OaAircraft.trace_projectile(c - nrm * 1.5, c + nrm * 1.5, lr, g)
				s += " %.2f:%s" % [(i + 0.5) / 9.0, ("t=%.2f n=%s" % [h["t"], str(h.get("actor", ""))]) if h["hit"] else "-"]
			print("[%.1f] SZCZELINA%s" % [g.time, s])
	if OS.has_environment("OA_RAY_PROBE"):
		await get_tree().create_timer(1.0).timeout
		var f := OS.get_environment("OA_RAY_PROBE").split_floats(",")
		var o := Vector3(f[0], f[1], f[2])
		var rm := OaAircraft.world_room_index(OS.get_environment("OA_RAY_PROBE_ROOM"))
		for dy in [0.003, 0.01, 0.02, 0.05, 0.1, 0.2]:
			var s := ""
			for ang in range(0, 360, 30):
				var d := Vector3(sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang)))
				var a := o + Vector3(0, dy, 0)
				var h: Dictionary = OaAircraft.trace_world(a, a + d * 2.0, rm, true, true)
				s += " %d:%s" % [ang, ("%.2f/%d" % [h["t"] * 2.0, h.get("surface", -1)]) if h["hit"] else "-"]
			print("SONDA y+%.3f%s" % [dy, s])
		var hd: Dictionary = OaAircraft.trace_world(o + Vector3(0, 1, 0), o - Vector3(0, 1, 0), rm, true, true)
		print("SONDA podłoga t=%s y=%.3f" % [str(hd["t"]), (o + Vector3(0, 1, 0)).y - 2.0 * float(hd["t"])])
	if OS.has_environment("OA_SEG"):
		await get_tree().create_timer(1.0).timeout
		var f := OS.get_environment("OA_SEG").split_floats(",")
		var rm := OaAircraft.world_room_index(OS.get_environment("OA_RAY_PROBE_ROOM"))
		var a0 := Vector3(f[0], f[1], f[2]); var b0 := Vector3(f[3], f[1], f[4])
		var side := (b0 - a0).normalized().cross(Vector3.UP)
		for off in [-0.6, -0.3, 0.0, 0.3, 0.6]:
			for dy in [0.0, 0.05, 0.15, 0.3]:
				var a: Vector3 = a0 + side * off + Vector3(0, dy, 0); var b: Vector3 = b0 + side * off + Vector3(0, dy, 0)
				var h: Dictionary = OaAircraft.trace_world(a, b, rm, true, true)
				var hp: Vector3 = a + (b - a) * float(h["t"])
				print("ODCINEK off=%.1f dy=%.2f %s" % [off, dy, ("trafienie (%.2f, %.2f, %.2f) n=%s pow=%d" % [hp.x, hp.y, hp.z, str(h["normal"]), h.get("surface", -1)]) if h["hit"] else "wolny"])
	if OS.has_environment("OA_SCAN"):
		await get_tree().create_timer(1.0).timeout
		var f := OS.get_environment("OA_SCAN").split_floats(",")
		var rm := OaAircraft.world_room_index(OS.get_environment("OA_RAY_PROBE_ROOM"))
		var z: float = f[3]
		while z <= f[4] + 1e-6:
			var a := Vector3(f[0], f[2], z); var b := Vector3(f[1], f[2], z)
			var h1: Dictionary = OaAircraft.trace_line_flags(a, b, rm, null, true, true, true, false)
			var h2: Dictionary = OaAircraft.trace_line_flags(a, b, rm, null, true, true, true, true)
			print("SKAN z=%.2f jedno=%s dwu=%s" % [z, ("x=%.2f" % lerpf(a.x, b.x, h1["t"])) if h1["hit"] else "-", ("x=%.2f n=%s" % [lerpf(a.x, b.x, h2["t"]), str(h2["normal"])]) if h2["hit"] else "-"])
			z += f[5]
