class_name OaHeliAI
extends RefCounted
# Etap 290 (E8) [rozszerzenie, projekt własny — gra nie ma śmigłowców]: pilot AI śmigłowca (OaAircraft.heli).
# Ten sam interfejs co AirAI dla skryptów AFS i pojedynku (goto_pos, route, set_route_point, init_route,
# set_weapon_property, update, ctl, bursts); cel z AISetTargetActor albo najbliższy widoczny wróg w promieniu 12 j.
# (bez takiego — najbliższy samolot wroga w ogóle, dolot przez pokoje).
# Myślenie co 0.1 s (jak AfAI::Refresh); sterowanie:
#   - przejścia między pokojami grafem pokoi (game.next_link — ten sam router co samoloty AI);
#   - wysokość: zadana = wysokość celu (broń strzela poziomo), co najmniej 0.7 j. (przy celu 0.3 j.) nad podłogą
#     i 0.5 j. pod sufitem (promienie);
#     gaz = 0.5 + 0.35·Δy − 0.4·v_y (0.5 = zawis);
#   - kurs: lotki z kąta do celu (obrót w miejscu, lotki w prawo = obrót w prawo);
#   - prędkość: zadana 0.4·odległość (najwyżej 0.9 j./s, 0 przy kącie > 35° albo przeszkodzie 2 j. przed nosem,
#     przy celu bliżej niż 3 j. — zawis); ster wysokości = 2.5·(v_przód − zadana) (ujemny = nos w dół = przyspieszanie);
#   - ogień: cel na wprost (cos ≥ 0.97 w poziomie, różnica wysokości < 0.6 j.), bliżej niż 10 j., linia wolna — seria
#     0.3 s karabinem (weapons.try_fire, jak AirAI).
const THINK := 0.1
const SCAN_RANGE := 12.0
const FIRE_RANGE := 10.0
const FIRE_COS := 0.97
const MAX_SPEED := 0.9

var game
var uid := 0
var ac: OaAircraft
var route: Array[Vector3] = []
var route_i := 0
var route_loop := false
var goto_pos = null
var ctl := {"thr": 0.0, "elev": 0.0, "ail": 0.0}
var bursts := 0
var firing_until := 0.0
var think_acc := 0.0
var scan_t := 0.0
var cur_target := 0
var blocked_t := 0.0   # czas z przeszkodą przed nosem
var weap := 0
var weap_air := "Rocket"     # jak AirAI (test --ai-weapon)
var weap_ground := "Bomb"

func setup(g, actor_uid: int, node: OaAircraft) -> void:
	game = g
	uid = actor_uid
	ac = node

func set_weapon_property(n: int) -> void:
	weap = n

func set_route_point(i: int, pos: Vector3) -> void:
	while route.size() <= i:
		route.append(pos)
	route[i] = pos

func init_route(loop: bool) -> void:
	route_loop = loop
	route_i = 0

func update(delta: float) -> void:
	var a: Dictionary = game.actors[uid]
	if not a["alive"] or not a["ai"]:
		return
	think_acc += delta
	if think_acc >= THINK:
		_think()
		think_acc = 0.0
	ac.throttle_input = 0.0
	ac.throttle = ctl["thr"]
	ac.elevator = ctl["elev"]
	ac.aileron = ctl["ail"]
	if game.time < firing_until:
		game.weapons.try_fire(uid, delta)

func _ray_t(a: Vector3, b: Vector3) -> float:
	if OaAircraft.world_room_count() > 0 and ac.get_room() >= 0:
		var h: Dictionary = OaAircraft.trace_world(a, b, ac.get_room(), false, true)
		return float(h["t"]) if h["hit"] else 1.0
	var q := PhysicsRayQueryParameters3D.create(a, b)
	q.hit_back_faces = false
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	return 1.0 if hit.is_empty() else a.distance_to(hit["position"]) / a.distance_to(b)

# najbliższy widoczny wróg w promieniu 12 j.; bez takiego — najbliższy wróg w ogóle (polowanie przez pokoje),
# gdy wolno opuszczać pokój (AISetStayRoom)
func _scan(p: Vector3) -> int:
	var a: Dictionary = game.actors[uid]
	var best := 0
	var bd := SCAN_RANGE * SCAN_RANGE
	var far := 0
	var fd := INF
	for u in game.actors:
		var o: Dictionary = game.actors[u]
		if u == uid or not o["alive"] or not game.weapons.is_vehicle(o) or int(o["team"]) == int(a["team"]):
			continue
		if not (o["node"] is OaAircraft):
			continue
		var d2: float = p.distance_squared_to(o["node"].global_position)
		if d2 < fd:
			fd = d2
			far = u
		if d2 < bd and game.weapons.line_clear(p + Vector3(0, 0.1, 0), o["node"].global_position + Vector3(0, 0.1, 0)):
			bd = d2
			best = u
	if best == 0 and not a.get("stay_room", false):
		best = far
	return best

func _think() -> void:
	var a: Dictionary = game.actors[uid]
	var p := ac.global_position
	var target := int(a.get("target", 0))
	if target == 0 or not game.actors.has(target) or not game.actors[target]["alive"]:
		scan_t -= THINK
		if scan_t <= 0.0:
			scan_t = 1.0
			cur_target = _scan(p)
		target = cur_target if game.actors.has(cur_target) and game.actors[cur_target]["alive"] else 0
	var goal = null
	if target:
		goal = game.actors[target]["node"].global_position + Vector3(0, 0.05, 0)   # na wysokości celu (broń strzela poziomo)
	elif goto_pos != null:
		goal = goto_pos
		if p.distance_to(goal) < 1.0:
			goto_pos = null
	elif route.size() > 0:
		if p.distance_to(route[route_i]) < 1.0:
			route_i += 1
			if route_i >= route.size():
				if route_loop:
					route_i = 0
				else:
					route.clear()
					route_i = 0
		if route.size() > 0:
			goal = route[route_i]
	var final_goal = goal
	if goal != null:
		var groom: String = game.actor_room(target) if target else game.room_of(goal)
		var link = game.next_link(game.actor_room(uid), groom)
		if link != null:
			goal = link["pos"]
	# wysokość: nad podłogą i pod sufitem
	var floor_t := _ray_t(p, p + Vector3(0, -4.0, 0))
	var ceil_t := _ray_t(p, p + Vector3(0, 2.0, 0))
	var want_y: float = goal.y if goal != null else p.y
	if floor_t < 1.0:
		want_y = maxf(want_y, p.y - floor_t * 4.0 + (0.3 if target else 0.7))
	if ceil_t < 1.0:
		want_y = minf(want_y, p.y + ceil_t * 2.0 - 0.5)
	var vy := ac.get_velocity().y
	ctl["thr"] = clampf(0.5 + 0.35 * clampf(want_y - p.y, -1.0, 1.0) - 0.4 * vy, 0.15, 1.0)
	var fwd := ac.global_transform.basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var want_v := 0.0
	ctl["ail"] = 0.0
	if goal != null:
		var to: Vector3 = goal - p
		to.y = 0.0
		var dist := to.length()
		if dist > 0.05:
			var tn := to / dist
			var ang := atan2(fwd.cross(tn).y, fwd.dot(tn))   # > 0: cel po lewej (obrót wokół +Y)
			ctl["ail"] = clampf(-ang * 2.0, -1.0, 1.0)
			if absf(ang) < 0.6:
				want_v = minf(MAX_SPEED, 0.4 * dist)
			if target and final_goal == goal and dist < 3.0:
				want_v = 0.0
		# przeszkoda przed nosem: stop i wznoszenie (przelot nad meblami); po 2 s — obrót w bok i znów w przód
		if _ray_t(p + Vector3(0, 0.05, 0), p + Vector3(0, 0.05, 0) + fwd * 2.0) < 1.0:
			blocked_t += THINK
			want_v = 0.0
			ctl["thr"] = clampf(ctl["thr"] + 0.15, 0.15, 1.0)
			if blocked_t > 2.0:
				ctl["ail"] = 1.0
		else:
			blocked_t = maxf(0.0, blocked_t - THINK)
		# ogień
		if target and final_goal == goal:
			var tp: Vector3 = game.actors[target]["node"].global_position
			var th := tp - p
			var dh := Vector3(th.x, 0, th.z)
			if dh.length() < FIRE_RANGE and dh.normalized().dot(fwd) >= FIRE_COS and absf(th.y) < 0.6 \
					and game.weapons.line_clear(p, tp + Vector3(0, 0.1, 0)):
				if game.time >= firing_until:
					bursts += 1
				firing_until = game.time + 0.3
	var vf := ac.get_velocity().dot(fwd)
	ctl["elev"] = clampf((vf - want_v) * 2.5, -1.0, 1.0)
	if OS.has_environment("OA_HELI_DBG") and int(game.time * 10) % 50 == 0:   # diagnostyka
		game._log("HELI %s cel=%d cel_poz=%s pokoje=%s/%s ctl=%s v=%.2f" % [a["name"], target, str(goal), game.actor_room(uid),
			game.actor_room(target) if target else "-", str(ctl), want_v])
