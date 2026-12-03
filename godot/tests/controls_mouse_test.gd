extends SceneTree
# Etap 253 (audyt R96): wiązania przycisków myszy „mbuttonN” (Dogfighter.exe 0x4127ec, zdarzenia 5/6 0x411e48 /
# 0x411ebf) i nagłówek zrzutu TGA (GtTga::Save, Cc.dll 0x10047630). Uruchomienie: --headless --script tests/controls_mouse_test.gd
func _initialize() -> void:
	var fails := [0]
	var ok := func(n: String, c: bool) -> void:
		print(("OK   " if c else "FAIL ") + n)
		if not c:
			fails[0] += 1
	Controls._loaded = true
	var keep: Dictionary = Controls.binds.duplicate()
	Controls.binds = {"mbutton0": "+primattack", "mbutton1": "use next", "mbutton9": "togglecamera", "mbutton10": "x", "mouse3": "status"}
	ok.call("mbutton0 → lewy (1)", Controls._mouse_button("mbutton0") == MOUSE_BUTTON_LEFT)
	ok.call("mbutton1 → prawy (2)", Controls._mouse_button("mbutton1") == MOUSE_BUTTON_RIGHT)
	ok.call("mbutton2 → środkowy (3)", Controls._mouse_button("mbutton2") == MOUSE_BUTTON_MIDDLE)
	ok.call("mbutton10 poza 0…9 pomijany", Controls._mouse_button("mbutton10") == 0)
	ok.call("dawne mouse3 → 3", Controls._mouse_button("mouse3") == 3)
	ok.call("klawisz m nie jest przyciskiem", Controls._mouse_button("m") == 0)
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_RIGHT
	e.pressed = true
	ok.call("prawy przycisk → „use next”", Controls.command_for_event(e) == "use next")
	e.button_index = MOUSE_BUTTON_LEFT
	ok.call("lewy przycisk → „+primattack”", Controls.command_for_event(e) == "+primattack")
	e.button_index = 10
	ok.call("przycisk 10 → mbutton9", Controls.command_for_event(e) == "togglecamera")
	e.button_index = MOUSE_BUTTON_MIDDLE
	ok.call("środkowy bez wiązania → \"\"", Controls.command_for_event(e) == "")
	var k := InputEventKey.new()
	k.keycode = KEY_M
	ok.call("klawisz M nie łapie wiązań myszy", Controls.command_for_event(k) == "")
	Controls.binds = keep
	# zrzut: nagłówek i kolejność wierszy (opis 0x20 → pierwszy wiersz pliku = górny wiersz obrazu)
	var img := Image.create(3, 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 1))
	img.set_pixel(0, 0, Color(1, 0, 0))
	var b := OaDisplay.tga_bytes(img)
	ok.call("TGA: typ 2, 24 bity, 3×2, opis 0x20", b[0] == 0 and b[1] == 0 and b[2] == 2 and b.decode_u16(12) == 3
		and b.decode_u16(14) == 2 and b[16] == 24 and b[17] == 0x20 and b.size() == 18 + 3 * 2 * 3)
	ok.call("TGA: pierwszy piksel = lewy górny, BGR", b[18] == 0 and b[19] == 0 and b[20] == 255 and b[21] == 255 and b[23] == 0)
	print("BŁĘDY: %d" % fails[0])
	quit(1 if fails[0] > 0 else 0)
