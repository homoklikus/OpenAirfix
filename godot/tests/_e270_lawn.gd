extends Node
# Etap 270 (OA_E270_LAWN=1): kosiarka IaLawnmower w AlliedMission10 — po 2 s trafienie (ProjectileCollision),
# po 20 s drugie (zatrzymanie); dziennik położenia, prędkości i skrętu co 1 s; kamera nad kosiarką (OA_E270_CAM=1).
var t := 0.0
var last := -1
var shots := 0
var cam: Camera3D = null

func _process(dt: float) -> void:
	t += dt
	var g = get_parent()
	var uid: int = int(g.by_name.get("watchyourfeet", 0))
	if uid == 0 or not g.actors.has(uid):
		return
	var a: Dictionary = g.actors[uid]
	var lm = a.get("lawn")
	if lm == null:
		return
	if shots == 0 and t >= 2.0:
		shots = 1
		lm.projectile_collision()
		print("E270 strzał 1 (start)")
	if shots == 1 and t >= 20.0:
		shots = 2
		lm.projectile_collision()
		print("E270 strzał 2 (stop)")
	if OS.has_environment("OA_E270_CAM"):
		if cam == null:
			cam = Camera3D.new()
			g.add_child(cam)
		var p: Vector3 = (a["node"] as Node3D).global_position
		cam.global_position = p + Vector3(4, 5, 4)
		cam.look_at(p)
		cam.current = true
	if int(t) != last:
		last = int(t)
		var b: Basis = (a["node"] as Node3D).global_transform.basis
		var p2: Vector3 = (a["node"] as Node3D).global_position
		if has_meta("pp"):
			var dv: Vector3 = p2 - (get_meta("pp") as Vector3)
			if dv.length() > 0.1:
				print("E270 kierunek: ruch·z=%.2f ruch·x=%.2f" % [dv.normalized().dot(b.z.normalized()), dv.normalized().dot(b.x.normalized())])
		set_meta("pp", p2)
		print("E270 t=%d pos=%s gra=%s v=%.2f jazda=%s skręt=%.4f wpis=%d kół=%d" % [last, str(a["node"].global_position),
			str(lm.pos), lm.speed, lm.running, lm.steer, lm.cur, lm.wheels.size()])
