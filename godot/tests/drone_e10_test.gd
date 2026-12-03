# Etap 303 (E10, pkt 20) [rozszerzenie]: śmigłowiec „jak dron” (OaAircraft.drone) — zawis przy puszczonych drążkach,
# wznoszenie / opadanie z zadaną prędkością, lot w przód i w bok po pochyleniu tarczy, obrót wokół pionu, hamowanie
# i poziomowanie po puszczeniu drążków.
#   godot --headless --path . --script res://tests/drone_e10_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _init() -> void:
	_main.call_deferred()

func make() -> OaAircraft:
	var ac := OaAircraft.new()
	ac.speed_pct = 100
	ac.control_pct = 100
	ac.mass = 75
	ac.tick_rate = 1000.0 / 12.0
	ac.heli = true
	ac.drone = true
	ac.fuel_use = false
	ac.collisions = false
	root.add_child(ac)
	ac.global_position = Vector3(0, 50, 0)
	ac.throttle = 1.0
	ac.debug_set_engine(1.0, 1.0, false, true)
	return ac

func inp(ac: OaAircraft, c: float, y: float, f: float, s: float) -> void:
	ac.drone_climb = c
	ac.drone_yaw = y
	ac.drone_fwd = f
	ac.drone_side = s

func run(ac: OaAircraft, secs: float) -> void:
	for i in int(secs * 60):
		ac.step(1.0 / 60.0)

func yaw_of(ac: OaAircraft) -> float:
	var z := ac.global_transform.basis.z
	return atan2(z.x, z.z)

func _main() -> void:
	await physics_frame
	var a := make()
	inp(a, 0, 0, 0, 0)
	run(a, 4.0)
	ok(absf(a.get_velocity().y) < 0.05 and absf(a.global_position.y - 50.0) < 0.5, "zawis po puszczeniu: vy %.3f, y %.2f" % [a.get_velocity().y, a.global_position.y])
	inp(a, 1, 0, 0, 0)
	run(a, 3.0)
	ok(a.get_velocity().y > 1.2, "wznoszenie: vy %.2f" % a.get_velocity().y)
	inp(a, -1, 0, 0, 0)
	run(a, 3.0)
	ok(a.get_velocity().y < -0.5, "opadanie (granica: opór pionowy jak w Etapie 289): vy %.2f" % a.get_velocity().y)
	inp(a, 0, 0, 0, 0)
	run(a, 3.0)
	ok(absf(a.get_velocity().y) < 0.1, "znów zawis: vy %.3f" % a.get_velocity().y)
	# przód: w kierunku nosa (+Z bryły)
	var fwd0 := a.global_transform.basis.z
	fwd0.y = 0
	fwd0 = fwd0.normalized()
	var y0 := a.global_position.y
	inp(a, 0, 0, 1, 0)
	run(a, 4.0)
	var v := a.get_velocity()
	var up := a.global_transform.basis.y.normalized()
	ok(v.dot(fwd0) > 1.8, "lot w przód: v·przód %.2f (pochylenie %.0f°)" % [v.dot(fwd0), rad_to_deg(acos(clampf(up.y, -1, 1)))])
	ok(absf(a.global_position.y - y0) < 1.5, "wysokość w locie w przód utrzymana: Δy %.2f" % (a.global_position.y - y0))
	inp(a, 0, 0, 0, 0)
	run(a, 5.0)
	v = a.get_velocity()
	up = a.global_transform.basis.y.normalized()
	ok(Vector2(v.x, v.z).length() < 0.3 and up.y > 0.98, "hamowanie i poziomowanie: v poziomo %.2f, up.y %.3f" % [Vector2(v.x, v.z).length(), up.y])
	# bok: w prawo = przód × góra
	var f2 := a.global_transform.basis.z
	f2.y = 0
	f2 = f2.normalized()
	var right := f2.cross(Vector3.UP) * -1.0
	inp(a, 0, 0, 0, 1)
	run(a, 3.0)
	v = a.get_velocity()
	ok(v.dot(right) > 1.5, "lot w bok w prawo: v·prawo %.2f, v·przód %.2f" % [v.dot(right), v.dot(f2)])
	inp(a, 0, 0, 0, 0)
	run(a, 5.0)
	# obrót w prawo: patrząc z góry nos idzie zgodnie z ruchem wskazówek, czyli od przodu ku prawej
	var fa := a.global_transform.basis.z
	fa.y = 0
	fa = fa.normalized()
	var ra := fa.cross(Vector3.UP) * -1.0
	inp(a, 0, 1, 0, 0)
	run(a, 0.5)
	var fb := a.global_transform.basis.z
	fb.y = 0
	fb = fb.normalized()
	ok(fb.dot(ra) > 0.2, "obrót w prawo: nos ku prawej %.2f" % fb.dot(ra))
	run(a, 1.5)
	inp(a, 0, 0, 0, 0)
	var t0 := yaw_of(a)
	run(a, 2.0)
	ok(absf(angle_difference(t0, yaw_of(a))) < 0.15, "po puszczeniu obrót staje: zmiana %.2f rad" % angle_difference(t0, yaw_of(a)))
	# zwykły śmigłowiec (drone = false) dalej jak w Etapie 289
	var b := make()
	b.drone = false
	b.throttle = 0.5
	b.debug_set_engine(0.5, 1.0, false, true)
	run(b, 5.0)
	ok(absf(b.get_velocity().y) < 0.05, "tryb Etapu 289 bez zmian (zawis przy 0.5): vy %.3f" % b.get_velocity().y)
	print("wynik: %s (%d błędów)" % ["OK" if fails == 0 else "BŁĄD", fails])
	quit(1 if fails else 0)
