extends Node
func _ready():
	if not OS.has_environment("OA_RADAR_DBG_T"):
		OS.set_environment("OA_RADAR_DBG_T", "1")
# diagnostyka Etapu 162: aktorzy w zasięgu radaru (24 j.) — nazwa, rodzaj, pokój, y, piętro, wróg;
# OA_RADAR_DBG_T=<s> — chwila zapisu (domyślnie 1)
var done := false
func _process(_d):
	var g = get_parent()
	if done or g.time < float(OS.get_environment("OA_RADAR_DBG_T")) or not g.actors.has(g.player_uid):
		return
	done = true
	var me: Vector3 = g.actors[g.player_uid]["node"].global_position
	print("RADARDBG gracz pokój=%s y=%.2f piętro=%d progi=%s drużyna=%s" % [g.actor_room(g.player_uid), me.y, g.radar_floor(me.y), str(g.radar_floors), str(g.actors[g.player_uid].get("team"))])
	var sp: PhysicsDirectSpaceState3D = g.get_world_3d().direct_space_state
	var q0 := PhysicsRayQueryParameters3D.create(me + Vector3(0, 0.02, 0), me - Vector3(0, 1.0, 0))
	q0.exclude = [g.actors[g.player_uid]["node"].get_rid()] if g.actors[g.player_uid]["node"] is CollisionObject3D else []
	var h := sp.intersect_ray(q0)
	if not h.is_empty():
		print("RADARDBG pod graczem: %s y=%.3f" % [str(h["collider"].get_path()) if h["collider"] is Node else str(h["collider"]), h["position"].y])
	for u in g.actors:
		var o: Dictionary = g.actors[u]
		if not (o["node"] is Node3D) or u == g.player_uid:
			continue
		var q: Vector3 = o["node"].global_position
		if q.distance_to(me) > 24.0:
			continue
		print("RADARDBG %s typ=%s rodzaj=%s żywy=%s pokój=%s y=%.2f piętro=%d wróg=%s drużyna=%s d=%.1f" % [o["name"], o.get("type",""), o["kind"], str(o.get("alive", false)), g.actor_room(u), q.y, g.radar_floor(q.y), str(g.is_enemy(g.player_uid, u)), str(o.get("team")), q.distance_to(me)])
	for pk in g.pickups:
		var q: Vector3 = pk["node"].global_position
		print("RADARDBG znajdźka %s pokój=%s y=%.2f aktywna=%s d=%.1f" % [pk.get("type",""), pk.get("room",""), q.y, str(pk.get("active", true)), q.distance_to(me)])
