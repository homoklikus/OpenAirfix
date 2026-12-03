extends Node
# diagnostyka Etapu 159: zapis samolotu co klatkę (OA_AIR_LOG=PLAYER albo wzorzec nazwy, OA_AIR_LOG_T0 / _T1 —
# przedział czasu misji). Wiersz: AIRLOG t x y z nx ny nz ux uy uz vx vy vz ziemia — współrzędne gry (z odbite),
# n = nos, u = góra bryły.
var pat := ""
var t0 := 0.0
var t1 := 1e9
var gate_t := -1.0   # OA_AIR_LOG_GATE="t,n": w chwili t licznik bramki +0x414 := n (faza wykrywania zderzeń)
var gate_n := 0
func _ready():
	pat = OS.get_environment("OA_AIR_LOG")
	if OS.has_environment("OA_AIR_LOG_T0"):
		t0 = float(OS.get_environment("OA_AIR_LOG_T0"))
	if OS.has_environment("OA_AIR_LOG_T1"):
		t1 = float(OS.get_environment("OA_AIR_LOG_T1"))
	if OS.has_environment("OA_AIR_LOG_GATE"):
		var gs := OS.get_environment("OA_AIR_LOG_GATE").split(",")
		gate_t = float(gs[0])
		gate_n = int(gs[1])
func _physics_process(_d):
	var g = get_parent()
	var t: float = g.time
	if t < t0 or t > t1:
		return
	for u in g.actors:
		var a: Dictionary = g.actors[u]
		if not a.get("alive", false) or not a.has("node") or not (a["node"] is OaAircraft):
			continue
		if not (String(a["name"]).match(pat) or (pat == "PLAYER" and u == g.player_uid)):
			continue
		var n: OaAircraft = a["node"]
		if gate_t >= 0.0 and t >= gate_t:
			n.detect_counter = gate_n
			gate_t = -1.0
		var b := n.global_transform.basis
		var p := n.global_position
		var f := b.z   # nos bryły portu = +Z Godota (model obrócony o π, Etap 156)
		var up := b.y
		var v := n.get_velocity()
		print("AIRLOG %.4f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %.5f %d %d %d" % [t, p.x, p.y, -p.z, f.x, f.y, -f.z, up.x, up.y, -up.z, v.x, v.y, -v.z, int(n.is_on_ground()), n.detect_counter, n.get_detect_seq()])
