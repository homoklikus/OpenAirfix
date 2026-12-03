# Etap 229 (OQ 23): automatyczny test myszy OrbitCamera3D — kółko (przybliżenie / oddalenie z granicami),
# przeciąganie LPM / PPM (odchylenie i pochylenie z ograniczeniem ±89°), ruch bez przycisku bez zmian.
# Uruchomienie: godot --headless --path godot -s res://tests/orbit_camera_test.gd
extends SceneTree

var errors := 0

func check(name: String, ok: bool, info := "") -> void:
	print(("OK   " if ok else "BŁĄD ") + name + ("" if info == "" else " — " + info))
	if not ok:
		errors += 1

func _btn(idx: int, pressed: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = idx
	e.pressed = pressed
	root.push_input(e)

func _move(rel: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = rel
	root.push_input(e)

func _initialize() -> void:
	var cam = ClassDB.instantiate("OrbitCamera3D")
	root.add_child(cam)
	await process_frame
	cam.distance = 2.0
	cam.min_distance = 0.5
	cam.max_distance = 4.0
	cam.yaw_degrees = 0.0
	cam.pitch_degrees = 0.0
	_btn(MOUSE_BUTTON_WHEEL_UP, true)
	check("kółko w górę przybliża", cam.distance < 2.0, str(cam.distance))
	for i in 50:
		_btn(MOUSE_BUTTON_WHEEL_UP, true)
	check("najmniejsza odległość", is_equal_approx(cam.distance, 0.5), str(cam.distance))
	for i in 50:
		_btn(MOUSE_BUTTON_WHEEL_DOWN, true)
	check("największa odległość", is_equal_approx(cam.distance, 4.0), str(cam.distance))
	_move(Vector2(30, 0))
	check("ruch bez przycisku nie obraca", is_zero_approx(cam.yaw_degrees), str(cam.yaw_degrees))
	_btn(MOUSE_BUTTON_LEFT, true)
	_move(Vector2(30, 0))
	check("przeciąganie LPM zmienia odchylenie", cam.yaw_degrees < 0.0, str(cam.yaw_degrees))
	var y0: float = cam.yaw_degrees
	_move(Vector2(0, 10000))
	check("pochylenie ograniczone do 89°", is_equal_approx(cam.pitch_degrees, 89.0), str(cam.pitch_degrees))
	_btn(MOUSE_BUTTON_LEFT, false)
	_move(Vector2(30, 0))
	check("po puszczeniu bez obrotu", is_equal_approx(cam.yaw_degrees, y0), str(cam.yaw_degrees))
	_btn(MOUSE_BUTTON_RIGHT, true)
	_move(Vector2(0, -20000))
	check("przeciąganie PPM, pochylenie −89°", is_equal_approx(cam.pitch_degrees, -89.0), str(cam.pitch_degrees))
	_btn(MOUSE_BUTTON_RIGHT, false)
	cam.set_target(Vector3(1, 2, 3))
	cam.pitch_degrees = 30.0
	var d: float = cam.global_position.distance_to(Vector3(1, 2, 3))
	check("kamera w odległości od celu", absf(d - cam.distance) < 0.001, "%.3f / %.3f" % [d, cam.distance])
	var fwd: Vector3 = -cam.global_transform.basis.z
	check("kamera patrzy na cel", fwd.dot((Vector3(1, 2, 3) - cam.global_position).normalized()) > 0.999)
	print("WYNIK OrbitCamera3D: %d błędów" % errors)
	quit(1 if errors else 0)
