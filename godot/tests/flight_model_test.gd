# Test modelu lotu OaAircraft bez kolizji (sondy wyłączone):
#   godot --headless --path godot res://tests/flight_model_test.tscn
# Sprawdza znaki sterów i podstawowe wielkości (prędkość ustalona, opadanie bez ciągu).
extends Node3D

var results: Array[String] = []
var failed := 0

func check(name: String, ok: bool, info: String) -> void:
	results.append(("OK    " if ok else "BŁĄD  ") + name + ": " + info)
	if not ok:
		failed += 1

func make() -> OaAircraft:
	var ac := OaAircraft.new()
	ac.speed_pct = 100
	ac.control_pct = 100
	ac.mass = 100
	ac.tick_rate = 1000.0 / 12.0  # AfVehicle: samolot co 12 ms [kod]
	ac.collisions = false
	ac.simulate = false
	add_child(ac)
	ac.global_position = Vector3(0, 100, 0)
	ac.set_velocity(Vector3(0, 0, 4))
	ac.throttle = 1.0
	ac.start_engine()  # lot w powietrzu: bez 4-sekundowego rozruchu
	return ac

func run(ac: OaAircraft, seconds: float) -> void:
	for i in int(seconds * 60):
		ac.step(1.0 / 60.0)

func _ready() -> void:
	# 1. Prędkość ustalona przy pełnej przepustnicy (stery neutralne)
	var a := make()
	run(a, 20)
	var v := a.get_forward_speed()
	check("prędkość ustalona", v > 3.0 and v < 20.0, "%.2f j./s (krok 12 ms)" % v)
	var sink := a.get_velocity().y
	check("lot poziomy prawie bez opadania", abs(sink) < 1.0, "pionowo %.2f j./s" % sink)
	a.queue_free()
	# 2. Ster wysokości +1 = nos w górę
	a = make()
	run(a, 0.5)
	var p0 := a.global_transform.basis.z.y
	a.elevator = 1.0
	run(a, 0.5)
	var p1 := a.global_transform.basis.z.y
	check("ster wysokości +1 podnosi nos", p1 > p0 + 0.05, "nos.y %.2f → %.2f" % [p0, p1])
	a.queue_free()
	# 3. Lotki +1 = przechył w prawo (lewe skrzydło +X w górę)
	a = make()
	run(a, 0.5)
	a.aileron = 1.0
	run(a, 0.5)
	var lw := a.global_transform.basis.x.y
	check("lotki +1 przechylają w prawo", lw > 0.1, "lewe skrzydło.y %.2f" % lw)
	var rate := rad_to_deg(asin(clamp(lw, -1.0, 1.0))) / 0.5
	results.append("      prędkość przechylania ≈ %.0f°/s" % rate)
	a.queue_free()
	# 4. Przechył w prawo + ster wysokości = skręt w prawo (nos w stronę −X świata)
	a = make()
	run(a, 0.5)
	a.aileron = 1.0
	run(a, 0.4)
	# lotki zostają wychylone: od Etapu 36 czynnik sterów f = (1 + 0.5·v)·sterowność [kod], więc prostowanie
	# przechyłu (∝ f) po puszczeniu lotek wyrównuje samolot szybciej niż w starym założeniu f = v/2
	# krótko: przy f z kodu zakręt jest szybki (ok. 180°/s), po 1.5 s nos obiegłby pełny okrąg
	a.elevator = 1.0
	run(a, 0.3)
	var hdg := a.global_transform.basis.z
	check("skręt w prawo", hdg.x < -0.1, "kierunek %s" % hdg)
	a.queue_free()
	# 5. Bez ciągu samolot traci prędkość i opada
	a = make()
	a.throttle = 0.0
	a.start_engine()
	run(a, 10)
	check("bez ciągu opada", a.get_velocity().y < -0.05 or a.global_position.y < 99.0, "y %.2f, vy %.2f" % [a.global_position.y, a.get_velocity().y])
	a.queue_free()
	for r in results:
		print(r)
	print("WYNIK: %d błędów" % failed)
	OaDisplay.quit(get_tree(), 1 if failed else 0)
