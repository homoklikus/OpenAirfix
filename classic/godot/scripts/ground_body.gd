# OpenAirfix — fizyka jazdy pojazdów naziemnych (Etap 59, docs/GROUND_UNITS.md „Fizyka jazdy”).
#
# Odtwarza metodę Physics GroundUnit.type (vtable +0xb4 = 0x10001f30…0x100037d3) i zderzenie pojazdu
# (0x10003a90…0x10003ff0) [kod]:
#  * bryła CcRigidBody: masa 100, AddMassiveBlock(2.5·półwymiary, m), stały krok 25 ms, CcODE::EulerODE + Derive
#    (jawny Euler, L̇ = τ − 6·L, typ+0x74 = 6 — docs/FLIGHT_MODEL.md), ciężar −1.09111·m;
#  * cztery sondy kół: punkt = położenie + R·(środek + (±hx, −0.98·hy, ±hz)), odcinek 0.02 j. wzdłuż −osi pionowej;
#    trafienie dowolnej → „na ziemi” (+0x464);
#  * na ziemi — koła przednie (przód-lewo, przód-prawo): skręt prawo·0.15·|v_z|·skręt·m, gdy skręt ≠ 0, i siła
#    0.3·m·(−0.5·pv_z·przód + c·pv_y·góra + (2k − 2.75)·pv_x·prawo), k = 0.15·|v_z|·skręt, c = −(|2k| + 1.5);
#    koła tylne: napęd przód·(+0x404 = 100)·m·gaz·0.0034, gdy gaz ≠ 0, i 0.3·m·(−(1.5 − gaz)·pv_z·przód
#    − 1.5·pv_y·góra − 12.75·pv_x·prawo); pv — prędkość punktu koła w układzie pojazdu (GetPointVel);
#  * zderzenie OBB jak u okrętu, ale bez materiałów 15 i 8 i zawsze ze StaticCollision e = 0.01;
#  * bez sterowania przez 2 s (licznik +0x458 ≥ 2000 ms) fizyka zasypia (0x10001f47…0x10001f61).
#  * poza ziemią (0x10003256…0x100037cd) — pięć sond bryły i hamowanie −m·v punktu przy dotyku (_airborne).
#  * prostowanie wywróconego pojazdu raz na sekundę (Update vtable+0xb0 = 0x10001a40, Etap 155, _righting).
extends RefCounted

const STEP := 0.025                 # stały krok pojazdu naziemnego (AfVehicle 0x1001ab25) [kod]
const MASS := 100.0                 # +0x3fc [kod]
const SPEED := 100.0                # +0x404 [kod]
const GRAVITY := 1.09111            # −1.09111·m (0x100021c6) [kod]
const ANGULAR_DRAG := 6.0           # +0x274 = typ+0x74 (GroundUnit 0x1000192d) [kod]
const STEER_RANGE := 90.0 * 0.043   # SetRange(3, ±90), zdarzenie 101: +0x44c = wartość·0.043 [kod]

var game
var uid := 0
var root: Node3D
var half := Vector3(0.2, 0.1, 0.3)  # +0x328
var center := Vector3()             # +0x334
var inv_i := Vector3()
var p := Vector3()                  # pęd (+0x294)
var L := Vector3()                  # moment pędu (+0x2a0)
var force := Vector3()
var torque := Vector3()
var acc := 0.0
var idle := 1999                   # licznik spoczynku +0x458 [ms, int64]; konstruktor AfVehicle 0x1001aa5b: 1999 ms
var throttle := 0.0                 # +0x444
var steer := 0.0                    # +0x44c
var on_ground := false              # +0x464
var room_i := -2
var hits := 0
# Etap 155 — prostowanie (GroundUnit 0x10001a40) [kod]: licznik +0x524 (s), siła +0x520 (konstruktor 0x100017eb: 9),
# poprzednia góra.y +0x528 (pamięć obiektu zerowana → pierwsza różnica > 0.5 ustawia 9)
var right_acc := 0.0
var right_k := 9.0
var right_prev_up := 0.0

func setup(g, actor_uid: int, node: Node3D, model: Node3D) -> void:
	game = g
	uid = actor_uid
	root = node
	var box := AABB()
	var first := true
	var inv := root.global_transform.affine_inverse()
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var b: AABB = (inv * (mi as MeshInstance3D).global_transform) * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if not first:
		half = box.size * 0.5
		center = box.get_center()
	var d := half * 2.5
	inv_i = Vector3(12.0 / (MASS * (d.y * d.y + d.z * d.z)), 12.0 / (MASS * (d.x * d.x + d.z * d.z)),
		12.0 / (MASS * (d.x * d.x + d.y * d.y)))

# sterowanie AI w procentach kontrolek (AIControls): gaz ±100 % → ±1, skręt ±100 % → ±90·0.043 [kod]
func set_controls(throttle_pct: float, steer_pct: float) -> void:
	throttle = clampf(throttle_pct, -100.0, 100.0) / 100.0
	steer = clampf(steer_pct, -100.0, 100.0) / 100.0 * STEER_RANGE

func speed() -> float:
	return (p / MASS).length()

func update(delta: float) -> void:
	_righting(delta)
	# niezerowa kontrolka budzi pojazd (AfVehicle 0x1001e514…0x1001e52b) [kod]
	if throttle != 0.0 or steer != 0.0:
		idle = 0
	if idle >= 2000:   # +0x458 ≥ 2000 ms — Physics nie jest wołana (0x10001f57, AfVehicle 0x1001ba9a) [kod]
		acc = 0.0
		return
	acc += delta
	var n := 0
	while acc >= STEP and n < 6:
		if idle >= 2000:   # uśpiony w poprzednim kroku — dalsze kroki bez fizyki (0x1001bab4) [kod]
			acc = 0.0
			break
		_tick(STEP)
		_rest(int(round(STEP * 1000.0)))
		acc -= STEP
		n += 1
	if n == 6:
		acc = 0.0

# Etap 106 — licznik spoczynku AfVehicle (AfEngine 0x1001c1cf…0x1001c337) [kod]: bez sterowania, na ziemi (+0x464)
# i |v|² < 0.03 → +0x458 += dt, inaczej 0; od 2000 ms pęd i moment pędu := 0 (ResetForceAndTorque). Do Etapu 105 port
# usypiał po 2 s bez sterowania niezależnie od ruchu i kontaktu. Etap 224 (R69): licznik w każdym kroku pojazdu o dt kroku w ms (0x1001c2c5…0x1001c2e3, int64), w bloku
# fizyki pomijanym przy +0x458 ≥ 2000 (0x1001ba9a…0x1001bab4) [kod]; wcześniej raz na klatkę.
func _rest(dt_ms: int) -> void:
	if throttle == 0.0 and steer == 0.0 and on_ground and (p / MASS).length_squared() < 0.03:
		idle += dt_ms
	else:
		idle = 0
	if idle >= 2000:
		p = Vector3()
		L = Vector3()
		force = Vector3()
		torque = Vector3()

# Etap 155 — prostowanie, Update GroundUnit 0x10001a40 (vtable+0xb0 pojazdu zwykłego 0x1000d39c; czołg i działko
# przez 0x100092b0, flaga +0x455 = 0) [kod]; pomiar w oryginale: jeep doktora AxisMission7 przewraca się na bok
# i wraca na koła po 2–8 s, z kopnięciami momentu pędu co 1.0 s (ΔL ≈ 4.5–5 przy k = 9, m = 100) [pomiar].
#  * +0x524 += dt; dopiero od 1 s dalej (potem +0x524 = 0);
#  * góra.y = R_yy z kwaternionu (+0x284…+0x290); |+0x528 − góra.y| > 0.5 → k = 9 (+0x520);
#  * góra.y < 0.8: na ziemi (IsOnGround) i |L_x|, |L_y|, |L_z| < 0.01·m → moment k·m·0.2 wzdłuż osi Z bryły
#    (znak przeciwny do X.y), a gdy |Z.y| > 0.9 — wzdłuż osi X (bez zmiany znaku); ApplyTorqueOnly (Cc 0x1002aca0)
#    dodaje go do momentu zbieranego na następny krok EulerODE; liczniki spoczynku +0x458/+0x45c := 0.
#    Potem zawsze k < 50 → k += 2, inaczej k = rand()·0.0012207404 + 9 (9…49);
#  * góra.y ≥ 0.8 i na ziemi: k > 9 → k −= 2 (nie mniej niż 9);
#  * +0x528 = góra.y.
# Moment z układu gry do Godota: τ' = −M·τ dla odbicia M = diag(1, 1, −1) (pseudowektor), oś Z gry = −r.z,
# oś X gry = r.x — stąd τ' = −znak(X.y)·c·r.z oraz τ' = −c·r.x [kod + odbicie z portu: R' = M·R·M, pseudowektor
# τ' = det(M)·M·τ — rachunek, nie założenie].
func _righting(delta: float) -> void:
	right_acc += delta
	if right_acc < 1.0:
		return
	right_acc = 0.0
	var r := root.global_transform.basis.orthonormalized()
	var up_y := r.y.y
	if absf(right_prev_up - up_y) > 0.5:
		right_k = 9.0
	if up_y < 0.8:
		if on_ground and absf(L.x) < 0.01 * MASS and absf(L.y) < 0.01 * MASS and absf(L.z) < 0.01 * MASS:
			var c := right_k * MASS * 0.2
			var z_game := -r.z
			if absf(z_game.y) > 0.9:
				torque += -c * r.x
			else:
				var s := -1.0 if r.x.y > 0.0 else 1.0
				torque += s * c * r.z
			idle = 0
		if right_k < 50.0:
			right_k += 2.0
		else:
			right_k = float(OaRand.rand()) * 0.0012207404 + 9.0
	elif on_ground and right_k > 9.0:
		right_k -= 2.0
		if right_k < 9.0:
			right_k = 9.0
	right_prev_up = up_y

func _omega(r: Basis) -> Vector3:
	var lb := Vector3(r.x.dot(L), r.y.dot(L), r.z.dot(L))
	return r * Vector3(lb.x * inv_i.x, lb.y * inv_i.y, lb.z * inv_i.z)

func _room() -> int:
	if room_i == -2:
		room_i = -1
		if OaAircraft.world_room_count() > 0:
			var rn := String(game.actors[uid].get("room", ""))
			if rn == "" or OaAircraft.world_room_index(rn) < 0:
				rn = game.room_of(root.global_position)
			room_i = OaAircraft.world_room_index(rn) if rn != "" else -1
	return room_i

func _point_vel(r: Basis, rr: Vector3) -> Vector3:
	return p / MASS + _omega(r).cross(rr)

func _tick(dt: float) -> void:
	# 1. EulerODE (stary stan), zderzenie, pokój przez portale
	var xf := root.global_transform
	var r := xf.basis.orthonormalized()
	var v0 := p / MASS
	var w := _omega(r)
	p += force * dt
	L += (torque - L * ANGULAR_DRAG) * dt
	var pos := xf.origin + v0 * dt
	var q := r.get_rotation_quaternion()
	var dq := (Quaternion(w.x, w.y, w.z, 0.0) * q) * (0.5 * dt)
	r = Basis(Quaternion(q.x + dq.x, q.y + dq.y, q.z + dq.z, q.w + dq.w).normalized())
	var room := _room()
	if room >= 0 or OaAircraft.collision_body_count() > 0:
		var c: Dictionary = OaAircraft.vehicle_collide(root, pos, r, center, half, room, p, L, inv_i, MASS, true, 0.01)
		pos = c["pos"]
		p = c["momentum"]
		L = c["ang_momentum"]
		hits += int(c["hits"])
	if room_i >= 0 and pos != xf.origin:
		var nr := OaAircraft.world_trace_portals(xf.origin, pos, room_i)
		if nr >= 0 and nr != room_i:
			room_i = nr
			game.actors[uid]["room"] = OaAircraft.world_room_name(nr)
	root.global_transform = Transform3D(r, pos)
	# 2. siły na następny krok (Physics 0x10001f30)
	force = Vector3(0, -GRAVITY * MASS, 0)
	torque = Vector3()
	# osie bryły z kodu: X = r.x, Y = r.y, przód Z gry = −r.z (odbicie osi z przy konwersji; dane tras: pojazdy
	# z CreateActor stoją przodem do pierwszego punktu trasy przy −z — Etap 59, pomiar cos = −1.00) [kod: napęd kół
	# wzdłuż Z bryły; R' = M·R·M ⇒ oś Z gry w Godocie = −r.z — rachunek z odbicia osi z portu]
	var right := r.x
	var up := r.y
	var fwd := -r.z
	var v := p / MASS
	var vz := fwd.dot(v)
	# sondy kół: (±hx, −0.98·hy, ±hz) + środek; kolejność przód-lewo, przód-prawo, tył-lewo, tył-prawo (przód = −z)
	var y := center.y - 0.98 * half.y
	var wl := [Vector3(center.x - half.x, y, center.z - half.z), Vector3(center.x + half.x, y, center.z - half.z),
		Vector3(center.x - half.x, y, center.z + half.z), Vector3(center.x + half.x, y, center.z + half.z)]
	var wr: Array = []
	on_ground = false
	for k in wl:
		var rr: Vector3 = r * k
		wr.append(rr)
		if not on_ground and room >= 0:
			var a: Vector3 = pos + rr
			# PhLine 0x100021fa: +0x35 = 0 (bez obiektów dynamicznych), jednostronnie, bez filtra materiałów [kod]
			var h: Dictionary = OaAircraft.trace_line_flags(a, a - up * 0.02, room, root, true, false, true, false)
			if h["hit"]:
				on_ground = true
	if not on_ground:
		_airborne(r, pos, room, right, up, fwd)
		return
	var m := MASS
	# koła przednie
	var kst := absf(vz) * steer * 0.15
	for i in [1, 0]:
		var rr: Vector3 = wr[i]
		if steer != 0.0:
			_apply(right * (kst * m), rr)
		var pv := _point_vel(r, rr)
		var pl := Vector3(right.dot(pv), up.dot(pv), fwd.dot(pv))
		var c := -(absf(2.0 * kst) + 1.5)
		var f := fwd * (-0.5 * pl.z) + up * (c * pl.y) + right * ((2.0 * kst - 2.75) * pl.x)
		_apply(f * (0.3 * m), rr)
	# koła tylne
	for i in [3, 2]:
		var rr: Vector3 = wr[i]
		if throttle != 0.0:
			_apply(fwd * (SPEED * m * throttle * 0.0034), rr)
		var pv := _point_vel(r, rr)
		var pl := Vector3(right.dot(pv), up.dot(pv), fwd.dot(pv))
		var f := fwd * (-(1.5 - throttle) * pl.z) + up * (-1.5 * pl.y) + right * (-12.75 * pl.x)
		_apply(f * (0.3 * m), rr)

# Gałąź „poza ziemią” (0x10003256…0x100037cd) [kod]: pięć sond bryły po 0.02 j. na zewnątrz — góra (0, hy, 0)
# wzdłuż +Y, boki (∓hx, 0, 0) wzdłuż ∓X, przód i tył wzdłuż ±Z (punkty (0, 0, ±hz))
# [kod: kierunki = 0.02·wiersze macierzy obrotu — Y [esp+0xa0], X +0x16c, Z +0x178 (0x1000253a…0x10002636); sondy
# kolejno +Y, −X, +X, +Z, −Z (0x100032a0…0x10003704)]; punkt = położenie + R·(wektor + środek +0x334). Trafienie: gdy koniec odcinka leży niżej niż początek
# (różnica .y > 0, 0x10003316) — „na ziemi” (+0x464); zawsze siła −m·(prędkość punktu) w tym punkcie (ApplyForce).
func _airborne(r: Basis, pos: Vector3, room: int, right: Vector3, up: Vector3, fwd: Vector3) -> void:
	if room < 0:
		return
	var probes := [[Vector3(0, half.y, 0), up], [Vector3(-half.x, 0, 0), -right], [Vector3(half.x, 0, 0), right],
		[Vector3(0, 0, -half.z), fwd], [Vector3(0, 0, half.z), -fwd]]
	for pr in probes:
		var rr: Vector3 = r * (pr[0] + center)
		var a: Vector3 = pos + rr
		var e: Vector3 = a + pr[1] * 0.02
		var h: Dictionary = OaAircraft.trace_line_flags(a, e, room, root, true, false, true, false)   # ten sam PhLine [kod]
		if not h["hit"]:
			continue
		if a.y - e.y > 0.0:
			on_ground = true
		_apply(-_point_vel(r, rr) * MASS, rr)

func _apply(f: Vector3, rr: Vector3) -> void:
	force += f
	torque += rr.cross(f)
