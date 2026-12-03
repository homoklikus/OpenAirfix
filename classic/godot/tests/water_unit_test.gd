# Test fizyki i AI jednostek pływających (Etap 57, docs/WATER_UNITS.md) — geometria syntetyczna, nie dane oryginału:
#   godot --headless --path godot -s res://tests/water_unit_test.gd
# Staw: lustro wody y = 0 (materiał 15) nad dnem y = −3; „sucho”: samo dno y = −3.
extends SceneTree

const WaterUnit := preload("res://scripts/water_unit.gd")
var fails := 0

class FakeGame:
	var actors := {}
	var weapons = null
	var snd = null
	var room_name := "staw"
	func room_of(_p: Vector3) -> String:
		return room_name
	func _log(_s: String) -> void:
		pass

func ok(name: String, cond: bool, info := "") -> void:
	print(("OK    " if cond else "FAIL  ") + name + (": " + info if info != "" else ""))
	if not cond:
		fails += 1

func quad(y: float, half: float) -> PackedVector3Array:
	var a := Vector3(-half, y, -half)
	var b := Vector3(half, y, -half)
	var c := Vector3(half, y, half)
	var d := Vector3(-half, y, half)
	return PackedVector3Array([a, b, c, a, c, d])

func add_room(name: String, parts: Array) -> void:
	var tris := PackedVector3Array()
	var s := PackedInt32Array()
	var p := PackedInt32Array()
	for part in parts:
		var t: PackedVector3Array = part[0]
		tris.append_array(t)
		for i in t.size() / 3:
			s.append(part[1])
			p.append(-1)
	OaAircraft.world_add_room(name, tris, s, p)

func unit(g: FakeGame, type: String, pos: Vector3, uid: int):
	var node := Node3D.new()
	var model := Node3D.new()
	node.add_child(model)
	root.add_child(node)
	node.global_position = pos
	g.actors[uid] = {"name": type, "alive": true, "ai": true, "aggression": 50, "team": 1, "squad": 0, "kind": "ground", "node": node}
	var w = WaterUnit.new()
	w.setup(g, uid, type, node, model)
	return w

func run(w, seconds: float, thr := 0.0, dive := 0.0) -> void:
	var n := int(seconds / WaterUnit.STEP)
	for i in n:
		w.throttle = thr
		w.dive = dive
		w._tick(WaterUnit.STEP)

func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)

func _run() -> void:
	# ściana z = −30 (pionowa) — przeszkoda dla sondy patrolu
	var wall := PackedVector3Array([Vector3(-100, -3, -30), Vector3(0, -3, -30), Vector3(0, 3, -30),
		Vector3(-100, -3, -30), Vector3(0, 3, -30), Vector3(-100, 3, -30)])
	# mała ściana przy x = 60 (trójkąty 0.6 j.): punkt styku dla osi bryły to wierzchołek trójkąta (Cc) [kod],
	# więc małe trójkąty dają styk tuż przy dziobie, jak w podzielonej geometrii domu
	wall.append_array(PackedVector3Array([Vector3(59.7, -0.3, -30), Vector3(60.3, -0.3, -30), Vector3(60.3, 0.3, -30),
		Vector3(59.7, -0.3, -30), Vector3(60.3, 0.3, -30), Vector3(59.7, 0.3, -30)]))
	add_room("staw", [[quad(0.0, 100.0), 15], [quad(-3.0, 100.0), 1], [wall, 1]])
	add_room("sucho", [[quad(-3.0, 100.0), 1]])
	var g := FakeGame.new()

	# 1. pływanie: równowaga 0.35·d·20 + 4·0.5·e·20 = 2.18222 (d — środek, e — narożnik) [kod]
	var e = unit(g, "WuEnterprise", Vector3(0, 0.3, 0), 1)
	run(e, 20.0)
	var y: float = e.root.global_position.y
	var vy: float = e.p.y / WaterUnit.MASS
	ok("Enterprise pływa: spoczynek tuż pod lustrem", e.on_water and e.in_water and y < 0.0 and y > -0.1 and absf(vy) < 0.01, "y=%.4f vy=%.4f" % [y, vy])
	# narożniki na cy + 0.1·hy = −0.05 + 0.01 = −0.04 → e = d + 0.04: 7d + 40(d + 0.04) = 2.18222
	var d_eq := (2.18222 - 40.0 * 0.04) / 47.0
	ok("Enterprise: zanurzenie zgodne z bilansem sił (±0.001)", absf(-y - d_eq) < 0.001, "−y=%.5f d=%.5f" % [-y, d_eq])

	# 2. prędkość ustalona przy pełnym gazie: pęd wzdłużny ×0.993 na krok 33 ms (+0x294 — pęd) [kod]:
	#    P = 0.993·(P + F·dt) → v = 100·0.005·0.033·0.993/0.007 ≈ 2.341 j./s
	run(e, 40.0, 1.0)
	var v: float = (e.p / WaterUnit.MASS).length()
	var v_eq := 100.0 * 0.005 * WaterUnit.STEP * 0.993 / 0.007
	ok("Enterprise: prędkość ustalona z tłumienia pędu 0.993 (%.3f j./s)" % v_eq, absf(v - v_eq) < 0.01, "v=%.4f" % v)
	var fwd: Vector3 = e.root.global_transform.basis.z
	ok("Enterprise: płynie do przodu (oś +Z)", (e.p / WaterUnit.MASS).dot(fwd) > 0.1, str(fwd))

	# 3. ster: obrót wokół osi pionowej przy ruchu
	var yaw0: float = e.root.global_transform.basis.get_euler().y
	for i in int(5.0 / WaterUnit.STEP):
		e.throttle = 1.0
		e.steer = 0.5 * WaterUnit.CTRL_TURN
		e._tick(WaterUnit.STEP)
	var yaw1: float = e.root.global_transform.basis.get_euler().y
	ok("Enterprise: ster skręca przy ruchu", absf(wrapf(yaw1 - yaw0, -PI, PI)) > 0.05, "Δyaw=%.3f" % wrapf(yaw1 - yaw0, -PI, PI))
	e.steer = 0.0

	# 4. okręt podwodny: głębokość zmniejsza wypór → tonie głębiej [kod]
	var s = unit(g, "WuSubU995", Vector3(10, 0.0, 10), 2)
	run(s, 15.0)
	var y_up: float = s.root.global_position.y
	run(s, 20.0, 0.0, 1.0 * WaterUnit.CTRL_PITCH)
	var y_dn: float = s.root.global_position.y
	ok("U-995: głębokość rośnie do 0.97·20 i nie przekracza", s.depth > 18.0 and s.depth <= 20.0 * 0.97 + 0.01, "gł=%.2f" % s.depth)
	ok("U-995: zanurzony leży niżej niż wynurzony", y_dn < y_up - 0.05, "wynurzony %.3f, zanurzony %.3f" % [y_up, y_dn])
	run(s, 30.0, 0.0, -0.5 * WaterUnit.CTRL_PITCH)
	ok("U-995: wynurza się po zmniejszeniu głębokości", s.depth == 0.0 and s.root.global_position.y > y_dn + 0.05, "gł=%.2f y=%.3f" % [s.depth, s.root.global_position.y])

	# 5. bez wody: ciężar i podparcie dnem [uproszczenie zderzeń]
	g.room_name = "sucho"
	var b = unit(g, "WuHMSbelfast", Vector3(-20, 1.0, -20), 3)
	run(b, 10.0)
	ok("Belfast bez wody: spada na dno i leży", not b.on_water and absf(b.root.global_position.y - (-3.0 + 0.15)) < 0.05, "y=%.3f" % b.root.global_position.y)
	g.room_name = "staw"

	# 6. parametry AfCannonAI przy agresji 0.5 [kod]
	ok("Belfast działo 0: odstęp 1.1, zasięg 13", is_equal_approx(b.cannons[0]["ai_interval"], 1.1) and is_equal_approx(b.cannons[0]["range"], 13.0))
	ok("Belfast działo 3: odstęp 1.7", is_equal_approx(b.cannons[3]["ai_interval"], 1.7))
	ok("Enterprise działo 2 (rakiety): odstęp 9, próg 0.7, zasięg 18", is_equal_approx(e.cannons[2]["ai_interval"], 9.0) and is_equal_approx(e.cannons[2]["thr"], 0.7) and is_equal_approx(e.cannons[2]["range"], 18.0))
	ok("Enterprise: 8 dział (2 Cannon, 1 Missile, 5 MGun)", e.cannons.size() == 8 and e.cannons[2]["kind"] == "Missile" and e.cannons[7]["kind"] == "MGun")
	ok("U-995: odstęp 1.2, zasięg 8", is_equal_approx(s.cannons[0]["ai_interval"], 1.2) and is_equal_approx(s.cannons[0]["range"], 8.0))

	# 7. cykl zanurzania (0x10005e90): wynurzony 10 s → zanurzony; od −10 s ster +50 %; poniżej −10 → wynurzony
	s.sub_t = 9.95
	s._sub_control(0.1)
	ok("U-995: wynurzony — ster głębokości −50 %", is_equal_approx(s.dive, -0.5 * WaterUnit.CTRL_PITCH) and s.sub_t > 10.0)
	s._sub_control(0.1)
	ok("U-995: po 10 s zanurza się (+100 %)", is_equal_approx(s.dive, 1.0 * WaterUnit.CTRL_PITCH) and s.sub_t < 0.0, "t=%.2f" % s.sub_t)
	s.sub_t = -9.95
	s._sub_control(0.1)
	ok("U-995: przy −9.95 s nadal +100 %, licznik −10.05", is_equal_approx(s.dive, 1.0 * WaterUnit.CTRL_PITCH) and s.sub_t < -10.0, "t=%.2f" % s.sub_t)
	s._sub_control(0.1)
	ok("U-995: poniżej −10 s licznik wraca do 0 (wynurzanie, −50 %)", s.sub_t >= 0.0 and is_equal_approx(s.dive, -0.5 * WaterUnit.CTRL_PITCH), "t=%.2f" % s.sub_t)
	s.sub_t = -10.0
	s._sub_control(0.1)
	ok("U-995: +50 % tylko dokładnie przy −10 s (zerowanie poniżej −10 jest wcześniej) [kod]", is_equal_approx(s.dive, 0.5 * WaterUnit.CTRL_PITCH), "t=%.2f" % s.sub_t)

	# 8. patrol Belfast (0x100038e0) z pełnym update(): sonda 5 j. przed dziobem trafia w ścianę → wstecz [kod]
	var pb = unit(g, "WuHMSBelfast", Vector3(-60, 0.0, -27.0), 4)
	pb.root.rotate_y(PI)   # dziób ku ścianie (−Z)
	g.actors[4]["team"] = 2
	for i in 15:
		pb.update(0.1)
	ok("Belfast (pisownia skryptu WuHMSBelfast): sonda trafia w ścianę → gaz −100 %", WaterUnit.handles("WuHMSBelfast") and not pb.forward and is_equal_approx(pb.throttle, -1.0), "gaz=%.2f" % pb.throttle)
	ok("Belfast: ster ±50 % (±0.688)", is_equal_approx(absf(pb.steer), 0.5 * WaterUnit.CTRL_TURN), "ster=%.3f" % pb.steer)
	var yb0: float = pb.root.global_transform.basis.get_euler().y
	for i in 300:
		pb.update(0.1)
	var yb1: float = pb.root.global_transform.basis.get_euler().y
	ok("Belfast: krąży (stały ster) i nie przechodzi przez ścianę", absf(wrapf(yb1 - yb0, -PI, PI)) > 0.1 and pb.root.global_position.z > -30.0, "Δyaw=%.2f z=%.2f" % [wrapf(yb1 - yb0, -PI, PI), pb.root.global_position.z])

	# 9. zderzenie OBB w wodzie (0x100025a0): dziób uderza w ścianę z = −30 → wypchnięcie do styku i odbicie
	#    e = 0.1 (StaticCollision); prędkość wzdłuż normalnej po uderzeniu ≈ −0.1 · przed [kod]
	var cw = unit(g, "WuEnterprise", Vector3(60, 0.0, -28.45), 5)   # dziób 0.15 przed ścianą; tłumienie 0.9/krok → droga ≈ 0.33
	cw.root.rotate_y(PI)
	run(cw, 3.0)                         # osiada na wodzie
	cw.p = Vector3(0, 0, -1.0) * WaterUnit.MASS   # 1 j./s ku ścianie
	var vz_max := 0.0
	var minz := 1e9
	for i in int(2.0 / WaterUnit.STEP):
		cw._tick(WaterUnit.STEP)
		minz = minf(minz, cw.root.global_position.z)
		vz_max = maxf(vz_max, cw.p.z / WaterUnit.MASS)
	ok("Enterprise: kadłub nie wchodzi w ścianę (dziób 1.4 j. przed środkiem)", minz >= -30.0 + 1.4 - 0.02 and cw.hits > 0, "min z=%.3f kontakty=%d" % [minz, cw.hits])
	ok("Enterprise: odbicie od ściany słabe (e = 0.1), w stronę od ściany", vz_max > 0.01 and vz_max < 0.2, "v_z max po uderzeniu=%.3f" % vz_max)
	# poza wodą zderzenie zeruje pęd (0x10002a5f): spoczynek na dnie — pęd co krok najwyżej g·dt (0.072),
	# położenie stałe
	var by0: float = b.root.global_position.y
	var bvmax := 0.0
	for i in 30:
		b._tick(WaterUnit.STEP)
		bvmax = maxf(bvmax, (b.p / WaterUnit.MASS).length())
	ok("Belfast poza wodą: kontakt z dnem zeruje pęd, spoczywa", b.hits > 0 and bvmax <= WaterUnit.GRAVITY * WaterUnit.STEP * 1.01 and absf(b.root.global_position.y - by0) < 0.005, "kontakty=%d v_max=%.3f Δy=%.4f" % [b.hits, bvmax, b.root.global_position.y - by0])

	print("WYNIK: %d błędów" % fails)
	quit(1 if fails else 0)
