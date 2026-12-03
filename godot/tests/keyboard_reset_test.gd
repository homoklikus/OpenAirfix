extends SceneTree
# Etap 273 (R117): keyboard_reset — trzymany klawisz nie działa do puszczenia (Dogfighter.exe 0x41360c)
var fails := 0

func _key(kc: int, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = kc
	e.physical_keycode = kc
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _check(ok: bool, what: String) -> void:
	print(("OK    " if ok else "BŁĄD  ") + what)
	if not ok:
		fails += 1

func _initialize() -> void:
	Controls.load_all("")
	var keys: Array = Controls.keys_for("+pitchup")
	if keys.is_empty():
		print("brak wiązania +pitchup")
		quit(1)
		return
	var kc := Controls.keycode(String(keys[0]))
	_key(kc, true)
	_check(Controls.held("+pitchup"), "wciśnięty klawisz działa")
	Controls.keyboard_reset()
	_check(not Controls.held("+pitchup"), "po keyboard_reset trzymany klawisz nie działa")
	Controls.reset_tick()
	_check(not Controls.held("+pitchup"), "dalej trzymany — nadal nie działa")
	_key(kc, false)
	Controls.reset_tick()
	_key(kc, true)
	_check(Controls.held("+pitchup"), "po puszczeniu i ponownym wciśnięciu działa")
	_key(kc, false)
	print("WYNIK: %d błędów" % fails)
	quit(fails)
