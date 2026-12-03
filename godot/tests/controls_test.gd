extends SceneTree
# Etap 88 (audyt R7–R9): wiązania domyślne z kodu (controls_default 0x4125d0), przeliczenia osi joysticka
# (0x412077…0x4121ee, 0x4152df…0x4153bf) i zrzut ekranu (0x412260). Uruchomienie z oknem (xvfb-run).
func _initialize() -> void:
	var fails := 0
	var ok := func(n: String, c: bool) -> void:
		print(("OK   " if c else "FAIL ") + n)
	var d: Dictionary = Controls.default_binds()
	var c1: bool = d.get("d") == "+thrustinc" and d.get("c") == "+thrustdec" and d.get("z") == "+secattack" and d.get("kp0") == "use next" and d.get("lshift") == "+camera_rear" and d.get("p") == "pause_toggle" and d.get("space") == "+primattack" and d.get("f12") == "screenshot" and d.get("jbutton1") == "+primattack" and d.get("jbutton5") == "togglecamera"
	ok.call("controls_default: D/C gaz, Z, KP0, LShift, P, Space, F12, jbutton1–5 (readme demo)", c1)
	ok.call("klawisz KP0 → KEY_KP_0", Controls.keycode("KP0") == KEY_KP_0)
	var c2: bool = Controls.joy_value("x", 19) == 0.0 and Controls.joy_value("x", 60) == 18.0 and Controls.joy_value("x", 255) == 32.0 and Controls.joy_value("x", -100) == -32.0
	ok.call("oś X: martwa strefa 20, v²/200, nasycenie 32", c2)
	var c3: bool = Controls.joy_value("y", 60) == 24.0 and Controls.joy_value("y", -69) == -31.74
	ok.call("oś Y: v²/150", Controls.joy_value("y", 60) == 24.0 and absf(Controls.joy_value("y", -69) + 31.74) < 0.01)
	ok.call("przepustnica: 255 − (v + 255)/2", Controls.joy_throttle_value(-255) == 1.0 and Controls.joy_throttle_value(255) == 0.0 and absf(Controls.joy_throttle_value(0) - 128.0 / 255.0) < 0.001)
	await process_frame
	await process_frame
	var path := OaDisplay.screenshot(self)
	var good := false
	if path != "" and FileAccess.file_exists(path):
		var b := FileAccess.get_file_as_bytes(path)
		good = b.size() > 18 and b[2] == 2 and b[16] == 24 and b.size() == 18 + b.decode_u16(12) * b.decode_u16(14) * 3
		DirAccess.remove_absolute(path)
	ok.call("zrzut: ScreenShots/Img%05d.tga, TGA 24 bity", good and path.ends_with(".tga") and path.contains("ScreenShots/Img"))
	quit(0)
