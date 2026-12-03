# Etap 293 (E8) [rozszerzenie]: odrzutowiec AcF16 — rejestr (model lotu samolotu), węzły modelu, brak śmigła,
# kamuflaże, naklejki, ikona HUD, dźwięki; lot: z pełnym gazem szybszy od myśliwca o parametrach Spitfire'a
# (prędkość typu 165 % wobec 115 %), oba z tymi samymi warunkami początkowymi.
#   godot --headless --path . --script res://tests/jet_e8_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _init() -> void:
	_main.call_deferred()

func make(p: Array) -> OaAircraft:
	var ac := OaAircraft.new()
	ac.speed_pct = p[0]
	ac.control_pct = p[1]
	ac.mass = p[2]
	ac.tick_rate = 1000.0 / 12.0
	ac.fuel_use = false
	ac.collisions = false
	root.add_child(ac)
	ac.global_position = Vector3(0, 50, 0)
	ac.throttle = 1.0
	ac.debug_set_engine(1.0, 1.0, false, true)
	return ac

func _main() -> void:
	await physics_frame
	var t := "AcF16"
	ok(OaExtAircraft.has(t) and not OaExtAircraft.is_heli(t) and OaExtAircraft.model_path(t) != "",
		"rejestr: %s, %s" % [OaExtAircraft.display_name(t), OaExtAircraft.model_path(t)])
	var m: Node3D = (load(OaExtAircraft.model_path(t)) as PackedScene).instantiate()
	root.add_child(m)
	var names := {}
	for n in m.find_children("*", "Node3D", true, false):
		names[String(n.name)] = true
	var need := ["pilot", "canopyout", "mgun_left0", "mgun_right0", "cannon_left0", "rocket_right0", "bomb_left0",
		"special0", "vapor_left1", "vapor_right2", "stickertop_1", "stickerbot_2", "stickertail_1", "stickertail_2"]
	var miss := need.filter(func(x): return not names.has(x))
	ok(miss.is_empty(), "węzły modelu (brak: %s)" % [miss])
	ok(OaProps.setup(m).is_empty(), "bez śmigieł i wirników")
	var sk: Array = OaSkins.skins_for(t)
	var got := []
	for s2 in sk.slice(1):
		var m2: Node3D = (load(OaExtAircraft.model_path(t)) as PackedScene).instantiate()
		got.append(OaSkins.apply_skin(m2, t, s2))
		m2.free()
	ok(sk.size() == 3 and got == sk.slice(1), "kamuflaże: %s → %s" % [sk, got])
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 0, 0, 1))
	var stex := ImageTexture.create_from_image(img)
	var tri := []
	for slot in 3:
		tri.append(OaSkins.apply_sticker_tex(m, t, slot, stex))
	ok(tri[0] > 0 and tri[1] > 0 and tri[2] > 0, "naklejki (trójkąty góra / spód / ogon): %s" % [tri])
	var ic := OaExtAircraft.hud_icon(t)
	ok(ic != null and ic.get_size() == Vector2(64, 64), "ikona HUD")
	m.queue_free()
	var dirs := OaSound.model_dirs(t, "Ac")
	var found := []
	for nm in ["engineon", "engineidle", "enginestart", "enginestop"]:
		var pth := OaSound.find(dirs, nm)
		if pth.begins_with("res://") and OaSound.stream(pth, true) != null and t in pth:
			found.append(nm)
	ok(found.size() == 4, "dźwięki silnika: %s" % [found])
	var e: Dictionary = OaExtAircraft.TYPES[t]
	var a := make(e["params"])
	var b := make([115, 115, 100, 100, 1])
	for i in 8 * 60:
		a.step(1.0 / 60.0)
		b.step(1.0 / 60.0)
	# prędkość wzdłuż kadłuba (nos +Z modelu) — bez składowej spadania
	var va := a.get_velocity().dot(a.global_transform.basis.z)
	var vb := b.get_velocity().dot(b.global_transform.basis.z)
	ok(va > vb and va > 1.0, "lot z pełnym gazem 8 s: F-16 %.2f j./s, parametry Spitfire'a %.2f j./s" % [va, vb])
	a.queue_free()
	b.queue_free()
	await process_frame
	print("jet_e8: %d błędów" % fails)
	quit(1 if fails else 0)
