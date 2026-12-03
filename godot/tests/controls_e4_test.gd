# Etap 281 (E4) [rozszerzenie]: ustawienia sterowania — martwa strefa myszy i joysticka, odwrócenie myszy,
# oś gazu „brak”, profil pada, zapis i odczyt cfg. Uruchomienie:
#   godot --headless --path . --script res://tests/controls_e4_test.gd
extends SceneTree

var fails := 0

func ok(c: bool, what: String) -> void:
	print(("OK   " if c else "BŁĄD ") + what)
	if not c:
		fails += 1

func _init() -> void:
	Controls.load_all("")
	# mysz: wychylenie w martwej strefie (5%) nic nie daje, większe — przeskalowane
	Controls.mouse_flight = true
	Controls.mouse_sens = 0.01
	Controls.mouse_dead = 0.05
	Controls._mouse_acc = Vector2(3, 0)          # 0.03 < 0.05
	ok(Controls.axes(0.0).x == 0.0, "mysz: martwa strefa")
	Controls._mouse_acc = Vector2(52.5, 0)       # 0.525 → (0.525−0.05)/0.95 = 0.5
	ok(is_equal_approx(Controls.axes(0.0).x, 0.5), "mysz: skala po martwej strefie")
	Controls._mouse_acc = Vector2(0, 52.5)
	Controls.mouse_invert = true
	var a := Controls.axes(0.0).y
	Controls._mouse_acc = Vector2(0, 52.5)
	Controls.mouse_invert = false
	ok(is_equal_approx(a, 0.5) and is_equal_approx(Controls.axes(0.0).y, -0.5), "mysz: odwrócenie Y")
	Controls._mouse_acc = Vector2.ZERO
	Controls.mouse_flight = false
	# joystick: martwa strefa 20 (oryginał) i własna
	Controls.joy_dead = 20
	ok(Controls.joy_value("x", 19) == 0.0 and Controls.joy_value("x", 20) > 0.0, "joystick: martwa strefa 20")
	Controls.joy_dead = 50
	ok(Controls.joy_value("x", 49) == 0.0 and Controls.joy_value("y", -50) < 0.0, "joystick: martwa strefa 50")
	ok(Controls.joy_value("x", 255) == 32.0, "joystick: wartość pełna bez zmian (32)")
	Controls.joy_dead = 20
	# gaz: „brak” i profil pada bez osi
	Controls.axis_throttle = -2
	ok(Controls.joy_throttle() == -1.0, "oś gazu brak → −1")
	Controls.axis_throttle = -1
	Controls.pad_profile = "pad"
	ok(Controls.pad_mode() and Controls.joy_throttle() == -1.0, "profil pad: gaz ze spustów, nie z osi")
	Controls.pad_profile = "joystick"
	ok(not Controls.pad_mode(), "profil joystick")
	Controls.pad_profile = "auto"
	ok(Controls.pad_mode() == (Input.get_connected_joypads().size() > 0 and Input.is_joy_known(0)), "profil auto")
	ok(Controls.axis_label(-1) == "profil" and Controls.axis_label(-2) == "brak" and Controls.axis_label(3) == "oś 3", "etykiety osi")
	# zapis i odczyt
	Controls.pad_profile = "pad"; Controls.axis_roll = 3; Controls.axis_pitch = 4; Controls.axis_throttle = -2
	Controls.inv_roll = true; Controls.inv_pitch = false; Controls.inv_throttle = true; Controls.joy_dead = 30
	Controls.mouse_capture = false
	Controls.save()
	Controls.pad_profile = "auto"; Controls.axis_roll = -1; Controls.axis_pitch = -1; Controls.axis_throttle = -1
	Controls.inv_roll = false; Controls.inv_throttle = false; Controls.joy_dead = 20; Controls.mouse_capture = true
	Controls._loaded = false
	Controls.load_all("")
	ok(Controls.pad_profile == "pad" and Controls.axis_roll == 3 and Controls.axis_pitch == 4 and Controls.axis_throttle == -2
		and Controls.inv_roll and not Controls.inv_pitch and Controls.inv_throttle and Controls.joy_dead == 30
		and not Controls.mouse_capture, "zapis / odczyt [sterowanie]")
	# przywrócenie domyślnych
	Controls.pad_profile = "auto"; Controls.axis_roll = -1; Controls.axis_pitch = -1; Controls.axis_throttle = -1
	Controls.inv_roll = false; Controls.inv_throttle = false; Controls.joy_dead = 20; Controls.mouse_capture = true
	Controls.mouse_invert = true
	Controls.save()
	_pad_test.call_deferred()

# przyciski pada → klawisze (scripts/display.gd): Start zawsze Esc, A = Enter tylko w menu sceny
class Catcher extends Node:
	var keys: Array = []
	var menu := false
	func pad_menu_active() -> bool:
		return menu
	func _input(e: InputEvent) -> void:
		if e is InputEventKey:
			keys.append([e.keycode, e.pressed])

func _pad(d: Node, b: int, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = pressed
	d._pad_button(e)

func _pad_test() -> void:
	var c := Catcher.new()
	root.add_child(c)
	current_scene = c
	var d: Node = load("res://scripts/display.gd").new()
	root.add_child(d)
	Controls.pad_profile = "pad"
	_pad(d, JOY_BUTTON_A, true)
	_pad(d, JOY_BUTTON_START, true)
	_pad(d, JOY_BUTTON_START, false)
	await process_frame
	await process_frame
	ok(c.keys == [[KEY_ESCAPE, true], [KEY_ESCAPE, false]], "pad w locie: Start = Esc, A bez klawisza  %s" % [c.keys])
	c.keys.clear()
	c.menu = true
	_pad(d, JOY_BUTTON_A, true)
	_pad(d, JOY_BUTTON_DPAD_DOWN, true)
	await process_frame
	await process_frame
	ok(c.keys == [[KEY_ENTER, true], [KEY_DOWN, true]], "pad w menu: A = Enter, krzyżak = strzałka  %s" % [c.keys])
	c.keys.clear()
	Controls.pad_profile = "joystick"
	_pad(d, JOY_BUTTON_START, true)
	await process_frame
	await process_frame
	ok(c.keys.is_empty(), "profil joystick: bez zamiany przycisków")
	Controls.pad_profile = "auto"
	print("controls_e4: %d błędów" % fails)
	quit(1 if fails else 0)
