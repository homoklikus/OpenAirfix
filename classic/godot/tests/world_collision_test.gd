# Test świata kolizji z danych BSP (Etap 37) i siódmej sondy — test WEWNĘTRZNEJ poprawności prototypu
# (geometria syntetyczna, nie dane oryginału):
#   godot --headless --path godot res://tests/world_collision_test.tscn
extends Node3D

var results: Array[String] = []
var failed := 0

func check(name: String, ok: bool, info: String) -> void:
	results.append(("OK    " if ok else "BŁĄD  ") + name + ": " + info)
	if not ok:
		failed += 1

# prostokąt dwóch trójkątów; kolejność wierzchołków tak, by n = e1×e2 = kierunek `into` (w głąb bryły)
func quad(c: Vector3, u: Vector3, v: Vector3, into: Vector3) -> PackedVector3Array:
	var a := c - u - v
	var b := c + u - v
	var cc := c + u + v
	var d := c - u + v
	var t := PackedVector3Array([a, b, cc, a, cc, d])
	if (b - a).cross(cc - a).dot(into) < 0.0:
		t = PackedVector3Array([a, cc, b, a, d, cc])
	return t

func room(name: String, tris: PackedVector3Array, surface: int, portal: int = -1) -> int:
	var s := PackedInt32Array()
	var p := PackedInt32Array()
	for i in tris.size() / 3:
		s.append(surface)
		p.append(portal)
	return OaAircraft.world_add_room(name, tris, s, p)

func make(pos: Vector3, basis: Basis, vel: Vector3) -> OaAircraft:
	var ac := OaAircraft.new()
	ac.speed_pct = 100
	ac.control_pct = 100
	ac.mass = 100
	ac.tick_rate = 1000.0 / 12.0
	ac.collisions = true
	ac.simulate = false
	add_child(ac)
	ac.global_transform = Transform3D(basis, pos)
	ac.set_velocity(vel)
	ac.set_room(0)
	return ac

func _ready() -> void:
	# --- 1. odcinki: jednostronność, dwustronność
	OaAircraft.clear_collision_bodies()
	var wall := quad(Vector3(0, 1, 5), Vector3(10, 0, 0), Vector3(0, 10, 0), Vector3(0, 0, 1))
	room("a", wall, 2)
	var h: Dictionary = OaAircraft.trace_world(Vector3(0, 1, 0), Vector3(0, 1, 10), 0, false, true)
	check("odcinek trafia ścianę od przodu", h["hit"] and abs(float(h["t"]) - 0.5) < 1e-4, "t=%.4f n=%s" % [h["t"], h["normal"]])
	h = OaAircraft.trace_world(Vector3(0, 1, 10), Vector3(0, 1, 0), 0, false, true)
	check("jednostronnie: od tyłu brak trafienia", not h["hit"], str(h["hit"]))
	h = OaAircraft.trace_world(Vector3(0, 1, 10), Vector3(0, 1, 0), 0, true, true)
	check("dwustronnie (+0x37): od tyłu trafia", h["hit"] and abs(float(h["t"]) - 0.5) < 1e-4, "t=%.4f" % h["t"])
	# --- 2. portal: dalszy odcinek w pokoju docelowym, t = t1 + (1 − t1)·t2; zmiana pokoju środka
	OaAircraft.clear_collision_bodies()
	var r0 := room("r0", quad(Vector3(0, 1, 2), Vector3(10, 0, 0), Vector3(0, 10, 0), Vector3(0, 0, 1)), 0, 1)
	var r1 := room("r1", wall, 2)
	OaAircraft.world_set_room_portals(r0, quad(Vector3(0, 1, 2), Vector3(10, 0, 0), Vector3(0, 10, 0), Vector3(0, 0, 1)), PackedInt32Array([1, 1]))
	h = OaAircraft.trace_world(Vector3(0, 1, 0), Vector3(0, 1, 10), r0, false, true)
	check("odcinek przez portal do ściany pokoju r1", h["hit"] and abs(float(h["t"]) - 0.5) < 1e-4 and int(h["room"]) == r1, "t=%.4f pokój=%d" % [h["t"], h["room"]])
	h = OaAircraft.trace_world(Vector3(0, 1, 0), Vector3(0, 1, 10), r0, false, false)
	check("bez śledzenia portali trafienie w portal", h["hit"] and int(h["portal"]) == r1, "portal=%d" % h["portal"])
	check("zmiana pokoju po przecięciu portalu", OaAircraft.world_trace_portals(Vector3(0, 1, 0), Vector3(0, 1, 3), r0) == r1, "")
	# --- 3. OBB: podłoga z wodą (15) nie podpiera, zwykła (21) podpiera
	for surf in [21, 15]:
		OaAircraft.clear_collision_bodies()
		room("f", quad(Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)), surf)
		var ac := make(Vector3(0, 0.3, 0), Basis(), Vector3(0, -1.5, 0))
		for i in 60: ac.step(1.0 / 60.0)
		var y := ac.global_position.y
		if surf == 21:
			check("OBB stoi na podłodze (powierzchnia 21)", y > 0.0, "y=%.3f" % y)
		else:
			check("OBB przelatuje przez wodę (15 pomijane, 0x10007e78): środek pod płaszczyzną", y < 0.0, "y=%.3f" % y)
		ac.queue_free()
	# --- 4. siódma sonda (Etap 95): odcinek ze środka do (0, 0.75, 0) bryły — wzdłuż osi „góra”, więc w locie
	# odwróconym w stronę ziemi. Podłoga 0.6 pod środkiem (sondy 1–4 idą wtedy w górę świata, 5–6 poziomo), samolot
	# opada (v = (0, −1, 0)). Trafienie daje siłę −s'·góra (0x10005ba3…) — w locie odwróconym w górę świata;
	# porównanie prędkości pionowej z podłogą i bez niej (2 kroki).
	for inv in [true, false]:
		var vy := {}
		for has_floor in [true, false]:
			OaAircraft.clear_collision_bodies()
			var fy := 0.4 if has_floor else -50.0
			room("w", quad(Vector3(0, fy, 0), Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)), 2)
			var b := Basis(Vector3(0, 0, 1), PI) if inv else Basis()
			var ac := make(Vector3(0, 1, 0), b, Vector3(0, -1, 0))
			ac.step(1.0 / 83.3333)
			ac.step(1.0 / 83.3333)
			vy[has_floor] = ac.get_velocity().y
			ac.queue_free()
		if inv:
			check("sonda 7 aktywna w locie odwróconym: siła od podłogi w górę", vy[true] > vy[false] + 1e-4, "vy z podłogą %.5f, bez %.5f" % [vy[true], vy[false]])
		else:
			check("sonda 7 nieaktywna w locie normalnym", abs(vy[true] - vy[false]) < 1e-9, "vy z podłogą %.5f, bez %.5f" % [vy[true], vy[false]])
	# --- 5. pojazd jako przeszkoda (Etap 38): dynamiczny BSP innego aktora podpiera OBB; własny BSP pominięty
	#        (NfActor::DetectCollisions), wyłączony BSP (zdrowie ≤ 0, AfVehicle::EnableBsp) nie; promienie go nie widzą
	for mode in ["inny", "wyłączony", "własny"]:
		OaAircraft.clear_collision_bodies()
		room("f", quad(Vector3(0, 0, 0), Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)), 21)
		var ac := make(Vector3(0, 0.9, 0), Basis(), Vector3(0, -1.5, 0))
		var deck := quad(Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
		if mode == "własny":
			# trójkąty w układzie samolotu, 0.04 pod środkiem (wewnątrz OBB) — jadą razem z nim
			OaAircraft.register_actor_body(ac, quad(Vector3(0, -0.04, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0)))
		else:
			var other := Node3D.new()
			add_child(other)
			other.global_position = Vector3(0, 0.5, 0)
			OaAircraft.register_actor_body(other, deck)
			if mode == "wyłączony":
				OaAircraft.set_actor_body_enabled(other, false)
		for i in 90: ac.step(1.0 / 60.0)
		var y := ac.global_position.y
		match mode:
			"inny":
				check("OBB opiera się na BSP innego pojazdu", y > 0.5, "y=%.3f" % y)
				var hr: Dictionary = OaAircraft.trace_world(Vector3(0, 2, 0), Vector3(0, -1, 0), 0, true, true)
				check("promień trace_world pomija BSP pojazdów (nieustalone w oryginale)", hr["hit"] and float(hr["t"]) > 0.6, "t=%.3f" % hr["t"])
			"wyłączony":
				check("wyłączony BSP pojazdu nie podpiera (środek pod pokładem 0.5)", y < 0.5, "y=%.3f" % y)
			"własny":
				check("własny BSP pominięty w zderzeniu (środek pod 0.5)", y < 0.5, "y=%.3f" % y)
		ac.queue_free()
	# --- 6. Etap 95: „za wysoko” (+0x466) i „w wodzie” (+0x465) — siły w kroku fizyki (AirCraft 0x10005ee5…0x100061b6)
	OaAircraft.clear_collision_bodies()
	room("pusty", quad(Vector3(0, -50, 0), Vector3(10, 0, 0), Vector3(0, 0, 10), Vector3(0, -1, 0)), 2)
	var res := {}
	for mode in ["zwykły", "wysoko", "woda"]:
		var ac := make(Vector3(0, 5, 0), Basis(), Vector3(1, 0, 2))
		ac.too_high = mode == "wysoko"
		ac.in_water = mode == "woda"
		for i in 30:
			ac.step(1.0 / 83.3333)
		res[mode] = ac.get_velocity()
		ac.queue_free()
	# pęd x, z zerowany w kroku sił; całkowanie następnego kroku dodaje F·dt (ciąg), więc zostaje mała reszta
	check("za wysoko: pęd x, z wyzerowany (reszta z całkowania sił)", absf(res["wysoko"].x) < 0.01 and absf(res["wysoko"].z) < 0.01 and absf(res["zwykły"].z) > 1.0, "v=%s / zwykły %s" % [res["wysoko"], res["zwykły"]])
	check("za wysoko: siła w dół (−5ec·m)", res["wysoko"].y < res["zwykły"].y, "vy %.4f / zwykły %.4f" % [res["wysoko"].y, res["zwykły"].y])
	check("w wodzie: wypór w górę (+5f0·m)", res["woda"].y > res["zwykły"].y, "vy %.4f / zwykły %.4f" % [res["woda"].y, res["zwykły"].y])
	OaAircraft.clear_collision_bodies()
	for r in results: print(r)
	print("WYNIK: %d błędów" % failed)
	OaDisplay.quit(get_tree(), failed)
