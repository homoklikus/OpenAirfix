# Etap 289 (E8) [rozszerzenie]: tryb śmigłowca OaAircraft.heli — zawis, wznoszenie, lot w przód po pochyleniu tarczy,
# obrót wokół pionu, samopoziomowanie, zestrzelony spada; model AcHoverfly (węzły wirników, punkty broni, rejestr typów).
#   godot --headless --path . --script res://tests/heli_e8_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _init() -> void:
	_main.call_deferred()

func make(rpm: float) -> OaAircraft:
	var ac := OaAircraft.new()
	ac.speed_pct = 100
	ac.control_pct = 100
	ac.mass = 75
	ac.tick_rate = 1000.0 / 12.0
	ac.heli = true
	ac.fuel_use = false
	ac.collisions = false
	root.add_child(ac)
	ac.global_position = Vector3(0, 50, 0)
	ac.throttle = rpm
	ac.debug_set_engine(rpm, 1.0, false, true)
	return ac

func run(ac: OaAircraft, secs: float) -> void:
	for i in int(secs * 60):
		ac.step(1.0 / 60.0)

func _main() -> void:
	await physics_frame
	var a := make(0.5)
	run(a, 5.0)
	var vy := a.get_velocity().y
	ok(absf(vy) < 0.05 and absf(a.global_position.y - 50.0) < 1.0, "zawis przy obrotach 0.5: vy %.3f, y %.2f" % [vy, a.global_position.y])
	a.queue_free()
	var b := make(0.7)
	run(b, 3.0)
	ok(b.get_velocity().y > 0.1, "wznoszenie przy 0.7: vy %.3f" % b.get_velocity().y)
	b.queue_free()
	var c := make(0.55)
	c.elevator = -1.0   # nos w dół
	run(c, 4.0)
	var fwd := c.global_transform.basis.z
	var v := c.get_velocity()
	var tilt := rad_to_deg(acos(clampf(c.global_transform.basis.y.y, -1, 1)))
	ok(v.dot(fwd) > 0.3 and tilt > 15.0 and tilt < 60.0, "lot w przód: v·przód %.2f j./s, pochylenie %.1f°" % [v.dot(fwd), tilt])
	c.elevator = 0.0
	run(c, 4.0)
	ok(c.global_transform.basis.y.y > 0.97, "samopoziomowanie: góra.y %.3f" % c.global_transform.basis.y.y)
	c.queue_free()
	var d := make(0.5)
	var f0 := d.global_transform.basis.z
	d.aileron = 1.0
	run(d, 2.0)
	var f1 := d.global_transform.basis.z
	var yaw := rad_to_deg(atan2(f0.cross(f1).y, f0.dot(f1)))
	# lotki w prawo: nos w stronę prawej burty (−X modelu) — obrót wokół +Y ujemny
	ok(yaw < -20.0, "obrót w prawo: %.1f°" % yaw)
	d.queue_free()
	var e := make(0.5)
	e.shot_down = true
	run(e, 2.0)
	ok(e.get_velocity().y < -0.5, "zestrzelony spada: vy %.2f" % e.get_velocity().y)
	e.queue_free()
	# model i rejestr
	ok(OaExtAircraft.has("AcHoverfly") and OaExtAircraft.is_heli("AcHoverfly") and OaExtAircraft.model_path("AcHoverfly") != "",
		"rejestr: %s" % OaExtAircraft.model_path("AcHoverfly"))
	var m: Node3D = (load(OaExtAircraft.model_path("AcHoverfly")) as PackedScene).instantiate()
	var names := {}
	for n in m.find_children("*", "Node3D", true, false):
		names[String(n.name)] = true
	var need := ["rotor", "rotor1", "rotor2", "rotor_tail", "rotor_tail1", "rotor_tail2", "pilot", "canopyout", "mgun_left0", "mgun_right0", "rocket_left0", "bomb_right0", "special0"]
	var miss := need.filter(func(x): return not names.has(x))
	ok(miss.is_empty(), "węzły modelu (brak: %s)" % [miss])
	var recs := OaProps.setup(m)
	var r1: Node3D = m.find_child("rotor1", true, false)
	var t0 := r1.transform
	OaProps.step(m, recs, 1.0, 0.05, true)
	ok(recs.size() == 2 and not r1.transform.is_equal_approx(t0), "wirniki obracane (rekordy %d)" % recs.size())
	m.free()
	# Etap 290: własne dźwięki wirnika (assets/rozszerzenie/dzwieki) i pilot AI śmigłowca
	var dirs := OaSound.model_dirs("AcHoverfly", "Ac")
	var found := []
	for nm in ["engineon", "engineidle", "enginestart", "enginestop"]:
		var pth := OaSound.find(dirs, nm)
		if pth.begins_with("res://") and OaSound.stream(pth, true) != null:
			found.append(nm)
	ok(found.size() == 4, "dźwięki wirnika: %s" % [found])
	ok(OaExtAircraft.is_heli("AcHoverfly") and OaHeliAI.new() != null, "pilot AI śmigłowca (OaHeliAI)")
	# Etap 291: Flettner Fl 282 Kolibri — dwa przeplatające się wirniki (pochylone na zewnątrz, przeciwne obroty)
	ok(OaExtAircraft.is_heli("AcKolibri") and OaExtAircraft.model_path("AcKolibri") != "", "rejestr: %s" % OaExtAircraft.model_path("AcKolibri"))
	var mk: Node3D = (load(OaExtAircraft.model_path("AcKolibri")) as PackedScene).instantiate()
	var nk := {}
	for n in mk.find_children("*", "Node3D", true, false):
		nk[String(n.name)] = true
	var needk := ["rotor", "rotor1", "rotor2", "rotor_b", "rotor_b1", "rotor_b2", "pilot", "mgun_left0", "mgun_right0", "rocket_left0", "bomb_right0", "special0"]
	var missk := needk.filter(func(x): return not nk.has(x))
	ok(missk.is_empty() and not nk.has("rotor_tail"), "węzły Kolibri (brak: %s)" % [missk])
	var rk := OaProps.setup(mk)
	var ax_l: Vector3 = rk[0]["axis"] if rk.size() == 2 else Vector3.ZERO
	var ax_r: Vector3 = rk[1]["axis"] if rk.size() == 2 else Vector3.ZERO
	ok(rk.size() == 2 and ax_l.x > 0.15 and ax_r.x < -0.15 and ax_l.y > 0.95 and ax_r.y > 0.95
		and float(rk[0]["k"]) * float(rk[1]["k"]) < 0.0, "wirniki Kolibri: osie %s / %s, k %s / %s" % [ax_l, ax_r, rk[0].get("k") if rk.size() else 0, rk[1].get("k") if rk.size() > 1 else 0])
	var b1: Node3D = mk.find_child("rotor1", true, false)
	var t1 := b1.transform
	OaProps.step(mk, rk, 1.0, 0.05, true)
	ok(not b1.transform.is_equal_approx(t1), "wirniki Kolibri obracane")
	mk.free()
	var dk := OaSound.model_dirs("AcKolibri", "Ac")
	var fk := []
	for nm in ["engineon", "engineidle", "enginestart", "enginestop"]:
		var pth := OaSound.find(dk, nm)
		if pth.begins_with("res://") and OaSound.stream(pth, true) != null and "AcKolibri" in pth:
			fk.append(nm)
	ok(fk.size() == 4, "dźwięki Kolibri: %s" % [fk])
	# Etap 292: kamuflaże, naklejki (wszystkie trzy miejsca), ikona HUD
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 0, 1))
	var stex := ImageTexture.create_from_image(img)
	for t in ["AcHoverfly", "AcKolibri"]:
		var sk: Array = OaSkins.skins_for(t)
		var mm: Node3D = (load(OaExtAircraft.model_path(t)) as PackedScene).instantiate()
		root.add_child(mm)
		var got := [] as Array
		for s2 in sk.slice(1):   # jak okno gracza / pokój malowania: każdy kamuflaż na nowym egzemplarzu modelu
			var m2: Node3D = (load(OaExtAircraft.model_path(t)) as PackedScene).instantiate()
			got.append(OaSkins.apply_skin(m2, t, s2))
			m2.free()
		ok(sk.size() == 3 and got == sk.slice(1), "kamuflaże %s: %s → %s" % [t, sk, got])
		var tri := []
		for slot in 3:
			tri.append(OaSkins.apply_sticker_tex(mm, t, slot, stex))
		ok(tri[0] > 0 and tri[1] > 0 and tri[2] > 0, "naklejki %s (trójkąty góra / spód / ogon): %s" % [t, tri])
		var ic := OaExtAircraft.hud_icon(t)
		ok(ic != null and ic.get_size() == Vector2(64, 64), "ikona HUD %s" % t)
		mm.queue_free()
	await process_frame
	print("heli_e8: %d błędów" % fails)
	quit(1 if fails else 0)
