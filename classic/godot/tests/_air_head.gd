extends Node
# diagnostyka Etapu 156: kierunek nosa samolotów po pojawieniu (OA_AIR_HEAD=<wzorzec nazwy> albo PLAYER),
# OA_AIR_HEAD_T=<s> — czas zapisu (7), OA_AIR_HEAD_DT=<s> — odstęp (0.25)
var pat := ""
var t := 0.0
var next := {}
var born := {}
var dur := 7.0
var step := 0.25
func _ready():
	pat = OS.get_environment("OA_AIR_HEAD")
	if OS.has_environment("OA_AIR_HEAD_T"):
		dur = float(OS.get_environment("OA_AIR_HEAD_T"))
	if OS.has_environment("OA_AIR_HEAD_DT"):
		step = float(OS.get_environment("OA_AIR_HEAD_DT"))
func _process(delta):
	t += delta
	var g = get_parent()
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if not a.get("alive", false) or not a.has("node") or not (a["node"] is OaAircraft):
			continue
		if not (String(a["name"]).match(pat) or (pat == "PLAYER" and u == g.player_uid)):
			continue
		if not born.has(u):
			born[u] = t
			next[u] = t
		var age: float = t - born[u]
		if age > dur or t < next[u]:
			continue
		next[u] = t + step
		var n: OaAircraft = a["node"]
		var b := n.global_transform.basis
		var gm := func(v: Vector3): return Vector3(v.x, v.y, -v.z)   # Godot → gra
		print("AIRHEAD %s wiek=%.2f ster=(%.2f,%.3f,%.3f) poz_gry=%s -z_gry=%s v_gry=%s rpm=%.2f ziemia=%s" % [a["name"], age, n.throttle, n.elevator, n.aileron, str(gm.call(n.global_position)), str(gm.call(-b.z).snapped(Vector3.ONE * 0.001)), str(gm.call(n.get_velocity()).snapped(Vector3.ONE * 0.001)), n.get_rpm(), n.is_on_ground()])
