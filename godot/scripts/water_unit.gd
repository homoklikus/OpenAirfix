# OpenAirfix — jednostki pływające WuHMSbelfast, WuEnterprise, WuSubU995 (Etap 57, docs/WATER_UNITS.md).
#
# Odtwarza WaterUnit.type (2001):
#  * fizykę bryły (wpis +0xb4 tablicy wirtualnej, 0x10001390…0x10002481) — ciężar, wypór w środku i 4 narożnikach,
#    ciąg i ster, tłumienie w wodzie i w powietrzu, poziom wody z BSP (materiał 15) [kod];
#  * działa AfCannon (tower<n>/cannon<n>/muzzle<n>) z celowniczymi AfCannonAI (Initialize 0x10002e40, 0x10003e50,
#    0x10005700; konstruktory AI 0x10003080, 0x10004810, 0x10005810) [kod];
#  * AI: patrol okrętów (0x100038e0 / 0x10005140), wybór celu (0x10003470 / 0x10004d30 / 0x10005a90),
#    zanurzanie okrętu podwodnego (0x10005e90) [kod].
#  * zderzenie OBB ze światem (PhOBB + CcConstraint + StaticCollision e = 0.1 w wodzie, zerowanie pędu poza wodą,
#    0x100025a0) — OaAircraft.water_unit_collide w C++ [kod].
extends RefCounted
const GroundAIRef := preload("res://scripts/ground_ai.gd")   # wspólne przepinanie części działa (Etap 252)

const STEP := 0.033                 # stały krok jednostki pływającej 33 ms (AfVehicle 0x1001ab25, FLIGHT_MODEL.md) [kod]
const THINK := 0.1                  # AfAI+0x340 domyślnie (AfAI::AfAI 0x1003649f) [kod]
const MASS := 250.0                 # +0x3fc (0x100011d0) [kod]
const SPEED := 100.0                # +0x404 = typ+0x78 (konstruktor typu 0x100010d0) [kod]
const MAX_DEPTH := 20.0             # +0x524 = typ+0xd4 [kod]
const ANGULAR_DRAG := 6.0          # +0x274 = typ+0x74 = 6 (konstruktor typu 0x100010d0, Initialize 0x10001367) [kod]
const GRAVITY := 2.18222            # ApplyForceOnly(0, −2.18222·m, 0) (0x1000166d) [kod]
const CTRL_PITCH := 32.0 * 0.043    # SetRange(1, ±32) → zdarzenie 95: +0x448 = wartość·0.043 [kod]
const CTRL_TURN := 32.0 * 0.043     # SetRange(3, ±32) → zdarzenie 101: +0x44c = wartość·0.043 [kod]
const SHELL_SPEED := 10.0           # AfCannon: kierunek wylotu × 10 (docs/GROUND_UNITS.md) [kod]
const CTRL_RANGE := 3.0             # celowniczy: SetRange(±3) → 0.03·procent rad/s [kod]

# klasy [kod]: półwymiary OBB (+0x340) i środek (+0x334), działa: [amunicja, poziom, odstęp działa, obrót rad/s]
# klucze małymi literami: skrypty piszą „WuHMSBelfast”, typeCreate rejestruje „WuHMSbelfast” [kod]
const CLASSES := {
	"wuhmsbelfast": {"half": Vector3(0.1, 0.15, 1.0), "center": Vector3(0, 0.05, 0), "kind": "belfast",
		"cannons": [["Cannon", 0, 1.0, 1.0], ["MGun", 0, 0.12, 3.0], ["MGun", 0, 0.12, 3.0], ["Cannon", 0, 1.0, 1.0]]},
	"wuenterprise": {"half": Vector3(0.2, 0.1, 1.4), "center": Vector3(0, -0.05, 0), "kind": "enterprise",
		"cannons": [["Cannon", 2, 1.0, 3.0], ["Cannon", 2, 1.0, 3.0], ["Missile", 0, 5.0, 5.0], ["MGun", 2, 1.0, 12.0],
			["MGun", 2, 1.0, 12.0], ["MGun", 2, 1.0, 12.0], ["MGun", 2, 1.0, 12.0], ["MGun", 2, 1.0, 12.0]]},
	"wusubu995": {"half": Vector3(0.1, 0.25, 1.0), "center": Vector3(), "kind": "sub",
		"cannons": [["Cannon", 2, 1.0, 1.0]]},
}

var game
var uid := 0
var cls := {}
var root: Node3D
var model: Node3D
# stan bryły (CcRigidBody +0x238): pęd +0x294, moment pędu +0x2a0 (Etap 259: poprawiony komentarz — FLIGHT_MODEL.md)
var p := Vector3()
var L := Vector3()
var force := Vector3()
var torque := Vector3()
var inv_i := Vector3()
var acc := 0.0
var idle := 1999                   # licznik spoczynku +0x458 [ms, int64]; konstruktor AfVehicle 0x1001aa5b: 1999 ms
# sterowanie pojazdu
var throttle := 0.0                 # +0x444
var dive := 0.0                     # +0x448
var steer := 0.0                    # +0x44c
var depth := 0.0                    # +0x520
var water_y := 0.0                  # +0x528
var on_water := false               # +0x52c
var water_retry := 0                # +0x530
var in_water := false               # +0x465
# AI
var think_acc := 0.0
var forward := true                 # +0x460 / +0x4a0
var steer_pct := 50.0               # +0x464 / +0x4a4
var best := 0
var best_d := 0.0
var scan_i := 0
var sub_t := 0.0                    # +0x430
var cannons: Array = []
# interfejs AI skryptu (AIAddRoutePoint/AISetTargetPos): zadania trafiają do AfAI::DoTask, które woła wirtualne
# GotoPos/GotoUID; okręty nie nadpisują ich (import bazowych), a bazowe AfAI::GotoPos = AfAI::GotoUID (AfEngine
# 0x10004a10) to „xor al,al; ret” — trasy i punkt celu nie mają skutku [kod]; pola tylko dla zgodności
var goto_pos = null
var route: Array = []
func set_route_point(_i, _p) -> void:
	pass
func init_route(_loop) -> void:
	pass

static func handles(type: String) -> bool:
	return CLASSES.has(type.to_lower())

func setup(g, actor_uid: int, type: String, node: Node3D, m: Node3D) -> void:
	game = g
	uid = actor_uid
	cls = CLASSES[type.to_lower()]
	root = node
	model = m
	# CcRigidBody::AddMassiveBlock(półwymiary·2.5, m) (0x100012a0) — wymiary podane wprost [kod, jak Etap 39]
	var d: Vector3 = cls["half"] * 2.5
	var ix := MASS / 12.0 * (d.y * d.y + d.z * d.z)
	var iy := MASS / 12.0 * (d.x * d.x + d.z * d.z)
	var iz := MASS / 12.0 * (d.x * d.x + d.y * d.y)
	inv_i = Vector3(1.0 / ix, 1.0 / iy, 1.0 / iz)
	var i := 0
	for c in cls["cannons"]:
		cannons.append(_make_cannon(i, c))
		i += 1
	_set_ai_params()
	if cls["kind"] == "sub":
		sub_t = -15.0 * OaRand.randf()     # rand()·(−15)/32767 (0x10005810) [kod]

func _make_cannon(i: int, c: Array) -> Dictionary:
	var k := {"kind": c[0], "tech": c[1], "interval": c[2], "turn": c[3], "yaw": 0.0, "pitch": 0.0,
		"cool": 0.0, "ai_cool": 0.0, "target": 0, "tpos": null, "ai_interval": 1.0, "thr": 0.98, "range": 10.0,
		"tower": model.find_child("tower%d" % i, true, false), "cannon": model.find_child("cannon%d" % i, true, false),
		"muzzles": [], "rest": {}}
	for mz in model.find_children("muzzle%d*" % i, "", true, false):
		if String(mz.name) == "muzzle%d" % i or String(mz.name).begins_with("muzzle%d_" % i):
			k["muzzles"].append(mz)
	for n in [k["tower"], k["cannon"]] + k["muzzles"]:
		if n:
			k["rest"][n] = n.transform
	# Etap 252 [kod]: jak w ground_ai.gd — siatki wieży i lufy pod swoimi węzłami (konwersja płaska; wcześniej stały),
	# węzły z samym obrotem działa (AfCannon::UpdateCcObjects 0x10021c80 zastępuje obrót spoczynkowy: WuEnterprise ±90°,
	# WuHMSBelfast 180° dla wież 2–3), Restrict(−π/2, 0, −2π, 2π) → pochylenie startowe −π/4 (0x10021ce0)
	GroundAIRef.attach_parts(k["tower"], k["cannon"], k["muzzles"], model)
	k["tower_pivot"] = k["tower"].transform.origin if k["tower"] else Vector3()
	k["cannon_pivot"] = k["cannon"].transform.origin if k["cannon"] else Vector3(0, 0.1, 0)
	k["pitch"] = -PI * 0.25
	return k

func _aggr() -> float:
	return float(game.actors[uid]["aggression"]) * 0.01

# odstęp, próg i zasięg celowniczych [kod]
func _set_ai_params() -> void:
	var a := _aggr()
	var am: float = min(a, 1.0)
	for i in cannons.size():
		var k: Dictionary = cannons[i]
		match cls["kind"]:
			"belfast":   # 0x10003080: i·0.2 + (1 − min(a,1)) + 0.6, próg 0.98, zasięg 14a + 6
				k["ai_interval"] = i * 0.2 + (1.0 - am) + 0.6
				k["range"] = a * 14.0 + 6.0
			"enterprise":   # 0x10004b70
				if i < 2:
					k["ai_interval"] = (1.0 - am) * 8.0 + 1.2
					k["range"] = a * 12.0 + 8.0
				elif i == 2:
					k["ai_interval"] = (1.0 - am) * 8.0 + 5.0
					k["thr"] = 0.7
					k["range"] = (a + 1.0) * 12.0
				else:
					k["ai_interval"] = (1.0 - am) * 8.0 + 0.3
					k["range"] = a * 12.0 + 8.0
			"sub":   # 0x100059c0: 2·(1 − min(a,1)) + 0.2, zasięg 8a + 4
				k["ai_interval"] = 2.0 * (1.0 - am) + 0.2
				k["range"] = a * 8.0 + 4.0
		k["ai_cool"] = OaRand.randf() * k["ai_interval"]   # SetFireInterval losuje pierwszy odstęp [kod]

# ------------------------------------------------------------------ pętla

func update(delta: float) -> void:
	var a: Dictionary = game.actors[uid]
	if not a["alive"]:
		return
	if a["ai"]:
		think_acc += delta
		if think_acc >= THINK:
			_think(think_acc)
			think_acc = 0.0
	else:
		throttle = 0.0
		steer = 0.0
		dive = 0.0
	for k in cannons:
		_cannon_refresh(k, delta)
	# niezerowa kontrolka budzi pojazd (AfVehicle 0x1001e514…0x1001e52b); licznik ≥ 2000 ms — bez fizyki
	# (0x1001ba9a) [kod]
	if throttle != 0.0 or steer != 0.0 or dive != 0.0:
		idle = 0
	if idle >= 2000:
		acc = 0.0
		return
	acc += delta
	var n := 0
	while acc >= STEP and n < 4:
		if idle >= 2000:   # uśpiony w poprzednim kroku — dalsze kroki bez fizyki (0x1001bab4) [kod]
			acc = 0.0
			break
		_tick(STEP)
		_rest(int(round(STEP * 1000.0)))
		acc -= STEP
		n += 1
	if n == 4:
		acc = 0.0

# Etap 106 — licznik spoczynku AfVehicle (AfEngine 0x1001c1cf…0x1001c337) [kod]: bez sterowania i — jednostka pływająca
# (vtable +0xf0) — |v|² < 0.08 (0x1007dc64) → +0x458 += dt, inaczej 0; od 2000 ms pęd i moment pędu := 0.
# Etap 224 (R69): licznik w każdym kroku pojazdu o dt kroku w ms (0x1001c2c5…0x1001c2e3, int64), w bloku
# fizyki pomijanym przy +0x458 ≥ 2000 (0x1001ba9a…0x1001bab4) [kod]; wcześniej raz na klatkę.
func _rest(dt_ms: int) -> void:
	if throttle == 0.0 and steer == 0.0 and dive == 0.0 and (p / MASS).length_squared() < 0.08:
		idle += dt_ms
	else:
		idle = 0
	if idle >= 2000:
		p = Vector3()
		L = Vector3()
		force = Vector3()
		torque = Vector3()

# ciała aktorów (także własny dynamiczny BSP) są pomijane w odcinkach trace_line (oa_aircraft.cpp, Etap 38)
func _trace(a: Vector3, b: Vector3, room: int) -> Dictionary:
	return OaAircraft.trace_world(a, b, room, true, true)

func _tick(dt: float) -> void:
	# 1. CcODE::EulerODE: ẋ = P/m i q̇ = ½·ω⊗q ze starego stanu, Ṗ = F, L̇ = τ − 6·L (+0x274 = typ+0x74,
	#    0x10001367; CcRigidBody::Derive Cc 0x1002a8a0), potem normalizacja kwaternionu (PostODE) [kod]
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
	var v := p / MASS
	# zderzenie ze światem po ruchu (NfActor::DetectCollisions → 0x100025a0); flaga „w wodzie” z poprzedniego
	# wywołania fizyki (+0x465) [kod]
	var room := _room()
	if room >= 0 or OaAircraft.collision_body_count() > 0:
		var c: Dictionary = OaAircraft.water_unit_collide(root, pos, r, cls["center"], cls["half"], room, p, L, inv_i, MASS, in_water)
		pos = c["pos"]
		p = c["momentum"]
		L = c["ang_momentum"]
		hits += int(c["hits"])
	_trace_room(xf.origin, pos)
	root.global_transform = Transform3D(r, pos)
	# 2. siły na następny krok (0x10001390)
	force = Vector3()
	torque = Vector3()
	var right := r.x
	var up := r.y
	var fwd := r.z
	var vl := Vector3(right.dot(v), up.dot(v), fwd.dot(v))
	throttle = clamp(throttle, -1.0, 1.0)
	# głębokość zanurzenia okrętu podwodnego: += 0.05·ster głębokości, w [0, 0.97·max] (0x10001619) [kod]
	depth += dive * 0.05
	if depth > MAX_DEPTH * 0.97:
		depth *= 0.97
	elif depth < 0.0:
		depth = 0.0
	force += Vector3(0, -GRAVITY * MASS, 0)
	var half: Vector3 = cls["half"]
	var c: Vector3 = cls["center"]
	var rear := r * Vector3(c.x, c.y, c.z - half.z)
	var front := r * Vector3(c.x, c.y, c.z + half.z)
	var cy := c.y + 0.1 * half.y
	var corners := [r * Vector3(c.x - half.x, cy, c.z + half.z), r * Vector3(c.x - half.x, cy, c.z - half.z),
		r * Vector3(c.x + half.x, cy, c.z - half.z), r * Vector3(c.x + half.x, cy, c.z + half.z)]
	var buoy := MAX_DEPTH - depth      # mnożnik wyporu (+0x524 − +0x520, 0x10001a12) [kod]
	_probe_water(pos)
	in_water = false
	if on_water:
		var dd := water_y - pos.y
		if dd > 0.0:   # środek: 0.35·m·d·(max − głębokość) w górę (0x10001ccb…) [kod]
			in_water = true
			force += Vector3(0, 0.35 * MASS * dd * buoy, 0)
		for k in corners:   # narożniki: 0.5·m·e·(max − głębokość) w punkcie narożnika [kod]
			var e: float = dd - k.y
			if e > 0.0:
				in_water = true
				var f := Vector3(0, 0.5 * MASS * e * buoy, 0)
				force += f
				torque += k.cross(f)
	if in_water:
		# ciąg wzdłuż osi przodu: prędkość·gaz·m·0.005 na rufie (0x100020cb) [kod]
		if throttle != 0.0:
			var ft := fwd * (SPEED * throttle * MASS * 0.005)
			force += ft
			torque += rear.cross(ft)
		# ster: |v_przód|·ster·m·0.52 wzdłuż osi bocznej, −na rufie, +na dziobie (0x10002145…) [kod]
		if steer != 0.0:
			var k2: float = absf(vl.z) * steer * MASS * 0.52
			var f1 := right * (-k2)
			var f2 := right * k2
			force += f1 + f2
			torque += rear.cross(f1) + front.cross(f2)
	# tłumienie w układzie pojazdu (0x1000220d…0x1000246e) [kod]: +0x294 = pęd (stan +0x5c, ẋ = P/m w Derive),
	# +0x2a0 = moment pędu. Woda: pęd (0.96, 0.9, 0.993), moment (0.9, 0.8, 0.9); powietrze: pęd (0.96, 0.96,
	# 0.993), moment 0.95. Etap 57 miał oba zestawy zamienione miejscami (poprawka Etapu 58).
	var Ll := Vector3(right.dot(L), up.dot(L), fwd.dot(L))
	var pl := Vector3(right.dot(p), up.dot(p), fwd.dot(p))
	if in_water:
		pl *= Vector3(0.96, 0.9, 0.993)
		Ll *= Vector3(0.9, 0.8, 0.9)
	else:
		pl *= Vector3(0.96, 0.96, 0.993)
		Ll *= 0.95
	L = right * Ll.x + up * Ll.y + fwd * Ll.z
	p = right * pl.x + up * pl.y + fwd * pl.z

func _omega(r: Basis) -> Vector3:
	var lb := Vector3(r.x.dot(L), r.y.dot(L), r.z.dot(L))
	return r * Vector3(lb.x * inv_i.x, lb.y * inv_i.y, lb.z * inv_i.z)

# pokój BSP: z CreateActor, potem przez portale po każdym ruchu (CcPosition::SetPosAndTracePortals, jak samolot
# i pojazdy naziemne) [kod]; bez archiwum gry — prostopadłościany pokoi
var room_i := -2
func _room() -> int:
	if room_i == -2:
		room_i = -1
		if OaAircraft.world_room_count() > 0:
			var rn := String(game.actors[uid].get("room", ""))
			if rn == "" or OaAircraft.world_room_index(rn) < 0:
				rn = game.room_of(root.global_position)
			room_i = OaAircraft.world_room_index(rn) if rn != "" else -1
	return room_i

func _trace_room(old: Vector3, pos: Vector3) -> void:
	if room_i >= 0 and old != pos:
		var nr := OaAircraft.world_trace_portals(old, pos, room_i)
		if nr != room_i and nr >= 0:
			room_i = nr
			game.actors[uid]["room"] = OaAircraft.world_room_name(nr)

# poziom wody: odcinek 8 j. w dół, potem w górę; wielokąt z materiałem 15; bez wody — 100 kroków przerwy
# (0x10001a35…0x10001cac) [kod]
func _probe_water(pos: Vector3) -> void:
	if water_retry > 0 and not on_water:
		water_retry -= 1
		return
	on_water = false
	var room := _room()
	if room < 0:
		water_retry = 100
		return
	for dy in [-8.0, 8.0]:
		var h: Dictionary = _trace(pos, pos + Vector3(0, dy, 0), room)
		if h.get("hit", false) and int(h.get("surface", -1)) == 15:
			on_water = true
			water_y = pos.y + dy * float(h["t"])
			return
	water_retry = 100

# ------------------------------------------------------------------ AI

var _dbg_t := 0.0
var shots := 0
var hits := 0                       # liczba kontaktów (diagnostyka)
static var _dbg := OS.has_environment("OA_WU_LOG")
func _think(dt: float) -> void:
	if _dbg:
		_dbg_t += dt
		if _dbg_t >= 2.0:
			_dbg_t = 0.0
			game._log("WU %s pokój=%s pos=%s woda=%s y=%.3f zanurz=%s gł=%.2f gaz=%.2f ster=%.2f v=%.2f ai=%s strzały=%d cele=%s" % [game.actors[uid]["name"], game.actors[uid].get("room", "?"),
				str(root.global_position), on_water, water_y, in_water, depth, throttle, steer, (p / MASS).length(),
				game.actors[uid]["ai"], shots, str(cannons.map(func(c): return c["target"]))])
	var n: Node3D = root
	var pos := n.global_position
	var fwd := n.global_transform.basis.z.normalized()
	if cls["kind"] == "sub":
		_scan(8.0 * _aggr() + 4.0, 0.2, false)
		_sub_control(dt)
		return
	# przeszkoda: odcinek z (0, 0.1, 0) o 5·przód (do przodu albo do tyłu) → zmiana kierunku i losowy ster ±50
	# (0x10003470 / 0x10004d30) [kod]
	var from := pos + Vector3(0, 0.1, 0)
	var to := from + fwd * (5.0 if forward else -5.0)
	if not _clear(from, to):
		steer_pct = 50.0 if OaRand.rand() % 2 == 0 else -50.0
		forward = not forward
	if cls["kind"] == "belfast":
		_scan(8.0 * _aggr() + 4.0, 0.2, false)
	else:
		_scan(12.0 * _aggr() + 8.0, 0.04, true)
	# sterowanie (0x100038e0 / 0x10005140): gaz ±100 %, ster ±50 % (stale) [kod]
	steer = steer_pct * 0.01 * CTRL_TURN
	throttle = 1.0 if forward else -1.0
	_aim_all()

# skan 2 aktorów na myślenie, wróg (inna drużyna), aktywny, widoczny; odległość (eskadra celu · 0.2) [kod];
# Enterprise porównuje kwadraty i od razu przydziela cel wolnym działom
func _scan(rng: float, squad_k: float, squared: bool) -> void:
	var a: Dictionary = game.actors[uid]
	var ids: Array = game.actors.keys()
	if ids.is_empty():
		return
	var pos := root.global_position
	for k in 2:
		if scan_i >= ids.size():
			scan_i = 0
			if best != 0 and not squared:
				for c in cannons:   # zadanie 0x1100001 → DoTask: cel dla dział (0x10003af0 / 0x10006180) [kod]
					if c["target"] == 0:
						c["target"] = best
			best = 0
			best_d = rng
		var u: int = ids[scan_i]
		scan_i += 1
		if u == uid:
			continue
		var b: Dictionary = game.actors[u]
		if not b["alive"] or b["kind"] in ["interactive", "breakable", "flammable"] or int(b["team"]) == int(a["team"]):
			continue
		var q: Vector3 = b["node"].global_position
		if not _clear(pos + Vector3(0, 0.1, 0), q + Vector3(0, 0.1, 0)):
			continue
		var d := pos.distance_to(q)
		if squared:
			var d2 := d * d * (squad_k if int(b["squad"]) == int(a.get("target_squad", -1)) else 1.0)
			if d2 < rng * rng:
				for c in cannons:
					if c["target"] == 0:
						c["target"] = u
		else:
			if int(b["squad"]) == int(a.get("target_squad", -1)):
				d *= squad_k
			if best_d <= 0.0:
				best_d = rng
			if d < best_d:
				best_d = d
				best = u

# punkt celowania: Belfast/okręt podwodny — położenie + prędkość, y + 0.07·odległość (0x100038e0, 0x10005e90);
# Enterprise — położenie + 0.1·prędkość (0x10005140) [kod: 0x100051fc…0x10005255 — GetSpeed (vtable+0x54)·0.1 (stała 0x10007404) + położenie celu (vtable+0x5c), składowa po składowej]
func _aim_all() -> void:
	var pos := root.global_position
	for c in cannons:
		var t: int = c["target"]
		if t == 0:
			continue
		if not game.actors.has(t) or not game.actors[t]["alive"]:
			c["target"] = 0
			c["tpos"] = null
			continue
		var tn: Node3D = game.actors[t]["node"]
		var tv := Vector3()
		if tn is OaAircraft:
			tv = tn.get_velocity()
		var tp: Vector3
		if cls["kind"] == "enterprise":
			tp = tn.global_position + tv * 0.1
		else:
			tp = tn.global_position + tv
			tp.y += pos.distance_to(tp) * 0.07
		c["tpos"] = tp
		if _cannon_pos(c).distance_squared_to(tp) > float(c["range"]) * float(c["range"]):   # TargetOutOfRange [kod]
			c["target"] = 0
			c["tpos"] = null

# okręt podwodny (0x10005e90): licznik +0x430 — wynurzony (≥ 0): ster głębokości −50 %, licznik += dt, po 10 s
# → −0.1; zanurzony (< 0): +100 %, licznik −= dt, poniżej −10 → 0; strzela tylko wynurzony. Gałąź +50 % (licznik
# ≤ −10) działa tylko przy dokładnie −10, bo zerowanie poniżej −10 jest wcześniej — tak jest w oryginale [kod]
func _sub_control(dt: float) -> void:
	throttle = 0.0
	steer = 0.0
	if sub_t > 10.0:
		sub_t = -0.1
	if sub_t < -10.0:
		sub_t = 0.0
	var pct := 0.0
	if sub_t >= 0.0:
		pct = -50.0
		sub_t += dt
	if sub_t < 0.0:
		pct = 50.0 if sub_t <= -10.0 else 100.0
		sub_t -= dt
	dive = pct * 0.01 * CTRL_PITCH
	if sub_t < 0.0:
		for c in cannons:
			c["tpos"] = null
		return
	_aim_all()

func _clear(a: Vector3, b: Vector3) -> bool:
	var room := _room()
	if room >= 0:
		var h: Dictionary = _trace(a, b, room)
		return not h.get("hit", false) or int(h.get("surface", -1)) == 15
	return game.weapons.line_clear(a, b)

# ------------------------------------------------------------------ działa (AfCannon + AfCannonAI)

func _cannon_refresh(k: Dictionary, dt: float) -> void:
	k["cool"] -= dt
	k["ai_cool"] -= dt
	var turn := 0.0
	var pitch_rate := 0.0
	var tp = k["tpos"]
	if tp != null and game.actors[uid]["ai"]:
		var cp := _cannon_pos(k)
		var dir: Vector3 = (tp - cp).normalized()
		var aim := _aim_dir(k)
		var right := _aim_right(k)
		var tr: float = k["turn"]
		turn = clamp(clamp(right.dot(dir) * 140.0, -100.0, 100.0) * 0.01 * CTRL_RANGE, -tr, tr)
		pitch_rate = clamp(clamp(-(dir.y - aim.y) * 0.5 * 140.0, -100.0, 100.0) * 0.01 * CTRL_RANGE, -tr, tr)
		if k["ai_cool"] <= 0.0 and aim.dot(dir) > float(k["thr"]) and k["cool"] <= 0.0:
			k["ai_cool"] = k["ai_interval"]
			k["cool"] = k["interval"]
			_fire(k)
	k["yaw"] = wrapf(float(k["yaw"]) + turn * dt, -PI, PI)
	k["pitch"] = clamp(float(k["pitch"]) + pitch_rate * dt, -PI * 0.5, 0.0)   # Restrict(−π/2, 0, …) [kod]
	_apply_pose(k)

func _apply_pose(k: Dictionary) -> void:
	var tw: Node3D = k["tower"]
	var cn: Node3D = k["cannon"]
	if tw:
		tw.transform = Transform3D(Basis(Vector3.UP, k["yaw"]), k["tower_pivot"])
	if cn:
		if tw and cn.get_parent() == tw:
			cn.transform = Transform3D(Basis(Vector3.RIGHT, k["pitch"]), k["cannon_pivot"])
		else:
			cn.transform = Transform3D(Basis(Vector3.UP, k["yaw"]) * Basis(Vector3.RIGHT, k["pitch"]), k["cannon_pivot"])

func _aim_dir(k: Dictionary) -> Vector3:
	var local := Basis(Vector3.UP, k["yaw"]) * Basis(Vector3.RIGHT, k["pitch"]) * Vector3(0, 0, 1)
	return (root.global_transform.basis * local).normalized()

func _aim_right(k: Dictionary) -> Vector3:
	return (root.global_transform.basis * (Basis(Vector3.UP, k["yaw"]) * Vector3(1, 0, 0))).normalized()

func _cannon_pos(k: Dictionary) -> Vector3:
	# AfCannon::GetPos (0x10021fc0) = położenie świata węzła działa [kod, Etap 252]
	return (k["cannon"] as Node3D).global_position if k["cannon"] else root.global_transform * Vector3(0, 0.1, 0)

func _fire(k: Dictionary) -> void:
	shots += 1
	var dir := _aim_dir(k)
	var origins: Array = []
	for m in k["muzzles"]:
		origins.append(m.global_position)
	if origins.is_empty():
		origins.append(_cannon_pos(k) + dir * 0.15)
	var kind: String = k["kind"]
	for o in origins:   # strzał ze wszystkich wylotów naraz [kod: AfCannon]
		game.weapons._spawn(kind, uid, int(k["tech"]), o, dir * SHELL_SPEED)   # dźwięk działa/rakiety w _spawn
		if kind == "MGun" and game.snd:
			game.snd.weapon(kind, o, int(k["tech"]))
