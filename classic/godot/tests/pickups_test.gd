# Test znajdziek i paliwa (Etap 46) — test WEWNĘTRZNEJ poprawności prototypu na geometrii syntetycznej:
#   godot --headless --path godot res://tests/pickups_test.tscn
# Sprawdza wzory z docs/PICKUPS.md: ruch AfPickup (PhLine + SetPosAndTracePortals + PhSphere 0.3, odbicie
# ×(0.58, 0.64, 0.58), spoczynek przy |v|² < 0.1), działania OnPickedUp i spalanie paliwa AirCraft.
extends Node3D

const MissionGame := preload("res://scripts/mission_game.gd")
const Weapons := preload("res://scripts/weapons.gd")

var results: Array[String] = []
var failed := 0

func check(name: String, ok: bool, info: String) -> void:
	results.append(("OK    " if ok else "BŁĄD  ") + name + ": " + info)
	if not ok:
		failed += 1

func quad(c: Vector3, u: Vector3, v: Vector3, into: Vector3) -> PackedVector3Array:
	var a := c - u - v
	var b := c + u - v
	var cc := c + u + v
	var d := c - u + v
	var t := PackedVector3Array([a, b, cc, a, cc, d])
	if (b - a).cross(cc - a).dot(into) < 0.0:
		t = PackedVector3Array([a, cc, b, a, d, cc])
	return t

func room(name: String, tris: PackedVector3Array, portal_tris := PackedVector3Array(), portal_to := -1) -> int:
	var all := tris + portal_tris
	var s := PackedInt32Array()
	var p := PackedInt32Array()
	for i in all.size() / 3:
		s.append(21)
		p.append(-1 if i < tris.size() / 3 else portal_to)
	return OaAircraft.world_add_room(name, all, s, p)

func pk_new(pos: Vector3, rm: String, v := Vector3()) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	n.global_position = pos
	return {"node": n, "type": "PuStar", "room": rm, "v": v, "active": true, "age": 0.0, "acc": 0.0}

func _ready() -> void:
	var m = MissionGame.new()
	var dt := 1.0 / 60.0
	# --- 1. bez świata: lot swobodny
	OaAircraft.clear_collision_bodies()
	var st: Dictionary = OaAircraft.pickup_step(Vector3(0, 5, 0), Vector3(1, 0, 0), 0.5, -1, 0.3)
	check("bez świata: pozycja + v·dt", (st["pos"] as Vector3).distance_to(Vector3(0.5, 5, 0)) < 1e-6 and not st["collided"], str(st["pos"]))
	# --- 2. podłoga y = 0: spadek, odbicie, spoczynek na wysokości promienia kuli
	OaAircraft.clear_collision_bodies()
	room("floor", quad(Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)))
	var pk := pk_new(Vector3(0, 1, 0), "floor")
	var vmax_up := 0.0
	var v_hit := 0.0
	var t := 0.0
	while pk["active"] and t < 10.0:
		var vb: Vector3 = pk["v"]
		m._pickup_move(pk, dt, null, null)
		var va: Vector3 = pk["v"]
		if vb.y < -1.0 and va.y > 0.0 and v_hit == 0.0:
			v_hit = vb.y
			vmax_up = va.y
		t += dt
	var y: float = (pk["node"] as Node3D).global_position.y
	check("podłoga: spoczynek", not pk["active"], "t=%.2f s" % t)
	check("podłoga: środek kuli 0.3 nad podłogą", abs(y - 0.3) < 0.02, "y=%.4f" % y)
	# po odbiciu: v_y' = −0.64·v_y przed całkowaniem kroku (grawitacja −9.82·dt i tłumienie 0.9988 na 10 ms)
	var ratio := (vmax_up + 9.82 * dt) / -v_hit
	check("odbicie: składowa normalna ×0.64", abs(ratio - 0.64) < 0.03, "v przed=%.3f po=%.3f stosunek≈%.3f" % [v_hit, vmax_up, ratio])
	check("spadek z 0.7 m: v przed styku ≈ √(2·9.82·0.7)", abs(-v_hit - sqrt(2.0 * 9.82 * 0.7)) < 0.25, "%.3f" % v_hit)
	# --- 2b. styk z krawędzią (Cc 0x10036150): oś = punkt − środek bez normalizacji, więc korekta = głębokość·odległość
	OaAircraft.clear_collision_bodies()
	var tri := PackedVector3Array([Vector3(0, 0, -5), Vector3(-10, 0, 0), Vector3(0, 0, 5)])
	if (tri[1] - tri[0]).cross(tri[2] - tri[0]).dot(Vector3(0, -1, 0)) < 0.0:
		tri = PackedVector3Array([tri[0], tri[2], tri[1]])
	room("edge", tri)
	var c0 := Vector3(0.2, 0.1, 0)
	st = OaAircraft.pickup_step(c0, Vector3(), 1e-6, 0, 0.3)
	var dist := c0.length()
	var exp_c := c0 + c0 * (0.3 - dist)   # −oś·głębokość, oś = (0,0,0) − c0
	check("krawędź: korekta o głębokość × odległość (oś bez normalizacji)", (st["pos"] as Vector3).distance_to(exp_c) < 1e-4,
		"poz=%s oczek.=%s" % [st["pos"], exp_c])
	st = OaAircraft.pickup_step(Vector3(-3, 0.1, 0), Vector3(), 1e-6, 0, 0.3)
	check("ściana: korekta pełna do r nad płaszczyzną", abs((st["pos"] as Vector3).y - 0.3) < 1e-4, str(st["pos"]))
	# --- 3. portal: przejście znajdźki do sąsiedniego pokoju (SetPosAndTracePortals)
	OaAircraft.clear_collision_bodies()
	var pq := quad(Vector3(0, 1, 0), Vector3(0, 0, 10), Vector3(0, 5, 0), Vector3(1, 0, 0))
	var ra := room("ra", quad(Vector3(-5, 0, 0), Vector3(5, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)), pq, 1)
	var rb := room("rb", quad(Vector3(5, 0, 0), Vector3(5, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)), quad(Vector3(0, 1, 0), Vector3(0, 0, 10), Vector3(0, 5, 0), Vector3(-1, 0, 0)), 0)
	OaAircraft.world_set_room_portals(ra, pq, PackedInt32Array([rb, rb]))
	pk = pk_new(Vector3(-0.5, 0.5, 0), "ra", Vector3(3, 0, 0))
	t = 0.0
	while t < 1.0:
		m._pickup_move(pk, dt, null, null)
		t += dt
	check("portal: znajdźka w pokoju rb", pk["room"] == "rb", "pokój=%s x=%.2f" % [pk["room"], (pk["node"] as Node3D).global_position.x])
	# --- 4. OnPickedUp
	var ac := OaAircraft.new()
	add_child(ac)
	ac.fuel_max = 100.0
	ac.fuel = 20.0
	m.weapons = Weapons.new()
	m.weapons.game = m
	m.player_uid = 1
	m.actors = {1: {"node": ac, "weapons": {"MGun": 100}, "health": 50.0, "max_health": 100.0, "tech": 0.0, "secondary": ""}}
	var a: Dictionary = m.actors[1]
	check("PuAmmo: MGun +250 do maks.", m._on_picked_up("PuAmmo") and int(a["weapons"]["MGun"]) == min(350, int(Weapons.WEAPONS["MGun"]["max"])), str(a["weapons"]))
	check("PuRocket: nowa broń z porcją", m._on_picked_up("PuRocket") and int(a["weapons"].get("Rocket", 0)) == int(Weapons.WEAPONS["Rocket"]["portion"]) and a["secondary"] == "Rocket", str(a["weapons"]))
	check("PuFuel: +0.5·max przy niepełnym baku", m._on_picked_up("PuFuel") and abs(ac.fuel - 70.0) < 1e-6, "%.1f" % ac.fuel)
	ac.fuel = 100.0
	check("PuFuel: pełny bak → zostaje", not m._on_picked_up("PuFuel") and ac.fuel == 100.0, "")
	check("PuGlue: zdrowie +10 % max", m._on_picked_up("PuGlue") and abs(float(a["health"]) - 60.0) < 1e-6, str(a["health"]))
	ac.fuel = 50.0
	check("PuRepairs: stanowisko nie znika, +0.1 zdrowia i +5 % paliwa", not m._on_picked_up("PuRepairs") and abs(float(a["health"]) - 60.1) < 1e-6 and abs(ac.fuel - 55.0) < 1e-6, "%.2f %.1f" % [a["health"], ac.fuel])
	check("PuKeyBlue: pierwszy raz", m._on_picked_up("PuKeyBlue") and 1 in a["keys"], str(a.get("keys")))
	check("PuKeyBlue: drugi raz zostaje", not m._on_picked_up("PuKeyBlue"), "")
	check("PuStar: technika +0.1", m._on_picked_up("PuStar") and abs(float(a["tech"]) - 0.1) < 1e-6, str(a["tech"]))
	check("PuSpawn: bazowe OnPickedUp → true", m._on_picked_up("PuSpawn"), "")
	# --- 5. paliwo: −przepustnica·0.002 na krok, dodatek przy zdrowiu < 30 %, pusty bak → przepustnica ≥ 0.3
	OaAircraft.clear_collision_bodies()
	var f := OaAircraft.new()
	f.simulate = false
	f.collisions = false
	f.tick_rate = 1000.0 / 12.0
	add_child(f)
	f.global_position = Vector3(0, 50, 0)
	f.fuel_max = 75.0
	f.fuel = 75.0
	f.fuel_use = true
	f.health_ratio = 1.0
	f.throttle = 1.0
	f.throttle_input = 0.0
	for i in 100:
		f.step(1.0 / 83.3333)
	check("paliwo: 100 kroków przy pełnej przepustnicy −0.2", abs(f.fuel - 74.8) < 0.003, "%.4f (przepustnica %.2f)" % [f.fuel, f.throttle])
	var f0: float = f.fuel
	f.health_ratio = 0.15
	for i in 100:
		f.step(1.0 / 83.3333)
	var exp := 100 * (f.throttle * 0.002 + (1.0 - 3.33333 * 0.15) * 0.002)
	check("paliwo: zdrowie 15 % → dodatkowe spalanie", abs((f0 - f.fuel) - exp) < 0.003, "%.4f (oczek. %.4f)" % [f0 - f.fuel, exp])
	f.fuel = 0.0
	f.throttle = 1.0
	f.step(1.0 / 83.3333)
	check("paliwo: pusty bak → przepustnica obcięta do 0.3", abs(f.throttle - 0.3) < 1e-6 and f.fuel == 0.0, "%.2f" % f.throttle)
	f.throttle = 0.1
	f.step(1.0 / 83.3333)
	check("paliwo: pusty bak, przepustnica 0.1 bez zmian", abs(f.throttle - 0.1) < 1e-6, "%.2f" % f.throttle)
	m.weapons.free()
	m.free()
	for r in results:
		print(r)
	print("WYNIK: %d błędów" % failed)
	OaDisplay.quit(get_tree(), 1 if failed > 0 else 0)
