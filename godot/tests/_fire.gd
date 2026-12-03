extends Node
# Diagnostyka Etapu 60 (OA_FIRE=1): strzał w IaFlammable przez pełny łańcuch trafienia
# (trace_projectile → source/index → obiekt statyczny → przodkowie CcNull → interactive_hit) i kamera na ogień.
var t := 0.0
var done := false
var cam: Camera3D
var focus := Vector3()

func _ready() -> void:
	process_priority = 1000

func _process(dt: float) -> void:
	t += dt
	var g = get_parent()
	if cam:
		cam.current = true
		# OA_FIRE_MARK=1 — po wybuchu na podłodze kamera patrzy na ślad (Etap 90, rzutnik AfImpactMark)
		if OS.has_environment("OA_FIRE_MARK") and has_meta("mp2") and t >= 6.0:
			cam.look_at(get_meta("mp2"))
		if OS.has_environment("OA_FIRE_ONLY"):   # Etap 237: sam ogień (bez wybuchów, rykoszetów i odłamków testu)
			return
		if t >= 2.0 and not get_meta("expl", false):
			set_meta("expl", true)
			var p: Vector3 = cam.global_position + (-cam.global_transform.basis.z) * 5.0 + cam.global_transform.basis.x * 2.0
			g.weapons.detonate(p, 28.0, 0, 0.05, false, -cam.global_transform.basis.z)
		if t >= 4.2 and not get_meta("multi", false):
			set_meta("multi", true)
			var mp: Vector3 = cam.global_position + (-cam.global_transform.basis.z) * 2.5
			g.weapons.explosion(mp, 0.2, 3.0)
			print("OA_FIRE multi w ", mp)
		if t >= 5.5 and not get_meta("deb", false):
			set_meta("deb", true)
			var f: Vector3 = -cam.global_transform.basis.z
			var dp: Vector3 = cam.global_position + f * 3.0 - cam.global_transform.basis.x * 0.8
			g.effects.debris_burst(dp, 0.025 * 19.0, 3.0 * 19.0, 2.0)
			var wp: Vector3 = cam.global_position + f * 3.0 + cam.global_transform.basis.x * 0.8 + Vector3(0, -0.6, 0)
			g.effects.water_splash(wp, 10.0, 3.0, _room(g))
			print("OA_FIRE odłamki i rozprysk")
			var mp2: Vector3 = cam.global_position + f * 2.5 + Vector3(0, -cam.global_position.y + 0.005, 0)
			# Etap 90: punkt na rzeczywistej podłodze — promień w dół po statycznym BSP pokoju gracza
			var top: Vector3 = cam.global_position + f * 2.5
			var fh: Dictionary = OaAircraft.trace_line_flags(top, top - Vector3(0, 10, 0), _room(g), null, true, false, true, true)
			if fh["hit"]:
				mp2 = top + (Vector3(0, -10, 0)) * float(fh["t"]) + Vector3(0, 0.005, 0)
				print("OA_FIRE podłoga ", mp2, " powierzchnia ", fh["surface"])
			g.weapons.detonate(mp2, 19.0, 0, 0.05, false, f, false, Vector3.UP, 1, _room(g))
			set_meta("mp2", mp2)
			g.effects.explosion_anim(cam.global_position + f * 3.5 + cam.global_transform.basis.x * 1.5, 0.8, f, true)
		if t >= 8.0 and not get_meta("ab", false):
			set_meta("ab", true)
			var f2: Vector3 = -cam.global_transform.basis.z
			var ap: Vector3 = cam.global_position + f2 * 6.0
			ap.y = cam.global_position.y - 2.5
			g.weapons.detonate(ap, 80.0, 0, 0.03, true)
			print("OA_FIRE abomb w ", ap)
		if t >= 2.9 and t < 4.0 and t - float(get_meta("rico_t", 0.0)) > 0.1:
			set_meta("rico_t", t)
			# rykoszety: kilka punktów na podłodze przed kamerą, pocisk leci od kamery
			for j in 5:
				var q: Vector3 = cam.global_position + (-cam.global_transform.basis.z) * 4.0 + cam.global_transform.basis.x * (j - 2) * 0.6
				q.y = cam.global_position.y - 0.5
				g.weapons.spark(q, false, true, q - cam.global_position, 0)
			var last: Dictionary = g.effects.effects[-1]
			print("OA_FIRE rico: efekty ", g.effects.effects.size(), " mesh ", last.has("mesh"), " światło ", last.has("light"), " poz ", last["pos"])
	if done or t < 1.0:
		return
	done = true
	for uid in g.actors:
		var a: Dictionary = g.actors[uid]
		if a["type"] != "IaFlammable":
			continue
		var nn: Node3D = a["node"]
		print("OA_FIRE ", a["name"], " poz ", nn.global_position, " R ", a.get("fire_r"), " pokój ", a.get("room"))
		var target := nn.global_position
		# trójkąty statyczne należące do poddrzewa węzła (z world_collision)
		var wc: Dictionary = g.world_collision
		var xf: Transform3D = g.level_root.get_node("House").global_transform if g.level_root.has_node("House") else Transform3D()
		var box := AABB()
		var nb := 0
		var troom := ""
		for ri in wc["rooms"].size():
			var st: Dictionary = wc["static"][ri]
			var objs = st["object"]
			var tris = st["tris"]
			for ti in objs.size():
				var oi := int(objs[ti])
				if oi < 0:
					continue
				var nl := String(wc["objects"][oi].get("null", ""))
				if nl.to_lower().contains(String(a["name"]).to_lower()):
					for q in 3:
						var v: Vector3 = tris[ti * 3 + q]
						box = AABB(v, Vector3.ZERO) if nb == 0 else box.expand(v)
						nb += 1
					if nb == 3:
						troom = wc["rooms"][ri]
						print("OA_FIRE pierwszy trójkąt pokój ", wc["rooms"][ri], " obiekt ", wc["objects"][oi].get("name", oi), " null ", nl)
		print("OA_FIRE trójkątów pod węzłem: ", nb / 3, " AABB (lokalnie) ", box)
		if nb > 0:
			target = xf * box.get_center()
			print("OA_FIRE cel (świat) ", target)
		var room := OaAircraft.world_room_index(g.room_of(target))
		var ok := false
		for k in 24:
			var ang := TAU * k / 24.0
			var from := target + Vector3(cos(ang) * 2.0, 0.3, sin(ang) * 2.0)
			var fr := OaAircraft.world_room_index(troom if troom != "" else g.room_of(from))
			if fr < 0:
				continue
			var th: Dictionary = OaAircraft.trace_projectile(from, target + (target - from) * 0.2, fr, null)
			var nulls: String = g.hit_nulls(th) if th["hit"] else ""
			print("OA_FIRE kier %d [%s→%s]: hit %s źródło %s indeks %s nulls '%s'" % [k, g.room_of(from), g.room_of(target), th["hit"], th.get("source"), th.get("index"), nulls])
			if nulls.to_lower().contains(String(a["name"]).to_lower()):
				g.interactive_hit(from + (target - from) * float(th["t"]), g.player_uid, nulls)
				cam = Camera3D.new()
				g.add_child(cam)
				var dir: Vector3 = (g.rooms[troom].get_center() - target) if g.rooms.has(troom) else (from - target)
				print("OA_FIRE pokój ", troom, " ", g.rooms.get(troom))
				dir.y = 0.0
				cam.global_position = target + dir.normalized() * 9.0 + Vector3(0, 3.0, 0)
				cam.look_at(target + Vector3(0, 2.5, 0))
				# Etap 237: OA_FIRE_CAM="px,py,pz;lx,ly,lz" (układ Godota) — kadr jak w zrzucie z gry w Wine
				if OS.has_environment("OA_FIRE_CAM"):
					var pp := OS.get_environment("OA_FIRE_CAM").split(";")
					var cp := pp[0].split_floats(",")
					var cl := pp[1].split_floats(",")
					cam.global_position = Vector3(cp[0], cp[1], cp[2])
					cam.fov = rad_to_deg(2.0 * atan(0.75))   # jak kamera misji (FOV 90° w poziomie przy 4:3)
					cam.look_at(Vector3(cl[0], cl[1], cl[2]), Vector3.FORWARD if absf(cp[0] - cl[0]) + absf(cp[2] - cl[2]) < 1e-3 else Vector3.UP)
				ok = true
				break
		print("OA_FIRE wynik: ", "zapłon" if ok else "brak trafienia", " burning=", a.get("burning"))
		break

# pokój gracza (BSP) — pokój zdarzeń wybuchu w teście (Etap 90)
func _room(g) -> int:
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if a["kind"] == "player" and a["node"] is OaAircraft:
			return (a["node"] as OaAircraft).get_room()
	return -1
