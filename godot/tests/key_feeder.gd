# Test przepływu ekranów (Etap 54): OA_KEYS="czas:KLAWISZ;czas:KLAWISZ;…" — wciśnięcia klawiszy w zadanych sekundach
# czasu rzeczywistego od startu, niezależnie od zmian scen (węzeł w korzeniu drzewa, działa też w pauzie).
# Klawisz: nazwa Godota (Enter, Escape, Down, R, Q, N…) albo „TEXT=napis” (wpisanie napisu do pola z fokusem),
# albo „CLICK=x,y” (Etap 164: lewy przycisk myszy w punkcie okna), albo „CHARS=tekst” (Etap 266: znaki z unicode),
# albo „DOWN=klawisz” / „UP=klawisz” (Etap 289: przytrzymanie i puszczenie).
# Czas „W+s” — s sekund po pojawieniu się wyniku misji (pole result bieżącej sceny); „Wn+s” — po n-tym wyniku
# od startu (n od 1); kolejne zdarzenia czekają.
# OA_SHOTS="czas:plik.png;…" — zrzuty ekranu (z oknem, np. xvfb-run); czas jak wyżej. OA_KEYS_QUIT=czas — wyjście.
# OA_SHOT_GAMETIME=1 — zrzuty i wyjście liczone czasem gry sceny misji (Etap 69).
extends Node

var events: Array = []
var shots: Array = []
var t0 := 0
var quit_at := -1.0
var result_t := -1.0
var result_times: Array = []   # czasy kolejnych wyników

func _parse(env: String, out: Array) -> void:
	for part in OS.get_environment(env).split(";", false):
		var ts := part.get_slice(":", 0)
		var when: Variant = ts
		if not ts.begins_with("W"):
			when = float(ts)
		out.append([when, part.substr(part.find(":") + 1)])

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	t0 = Time.get_ticks_msec()
	_parse("OA_KEYS", events)
	_parse("OA_SHOTS", shots)
	if OS.has_environment("OA_KEYS_QUIT"):
		quit_at = float(OS.get_environment("OA_KEYS_QUIT"))

func _due(when: Variant, t: float) -> bool:
	if typeof(when) == TYPE_STRING:
		var w := String(when)
		var plus := w.find("+")
		var n := int(w.substr(1, plus - 1)) if plus > 1 else 0
		if n > 0:
			return result_times.size() >= n and t >= result_times[n - 1] + float(w.substr(plus + 1))
		return result_t >= 0.0 and t >= result_t + float(w.substr(plus + 1))
	return t >= float(when)

func _process(_d: float) -> void:
	var t := (Time.get_ticks_msec() - t0) / 1000.0
	var sc = get_tree().current_scene
	if sc != null and "result" in sc:
		if String(sc.result) != "" and result_t < 0.0:
			result_t = t
			result_times.append(t)
			print("WYNIK WIDOCZNY t=%.1f %s" % [t, sc.result])
		elif String(sc.result) == "":
			result_t = -1.0
	while events.size() > 0 and _due(events[0][0], t):
		var k: String = events.pop_front()[1]
		print("KLAWISZ t=%.1f %s (scena %s)" % [t, k, sc.name if sc else "-"])
		if k.begins_with("CLICK="):   # Etap 164: CLICK=x,y — ruch i lewy przycisk w pikselach okna
			var xy := k.substr(6).split(",")
			var at := Vector2(float(xy[0]), float(xy[1]))
			var mm := InputEventMouseMotion.new()
			mm.position = at
			mm.global_position = at
			Input.parse_input_event(mm)
			for pr in [true, false]:
				var mb := InputEventMouseButton.new()
				mb.button_index = MOUSE_BUTTON_LEFT
				mb.position = at
				mb.global_position = at
				mb.pressed = pr
				Input.parse_input_event(mb)
			continue
		if k.begins_with("CHARS="):   # Etap 266: znaki jak WM_CHAR (kody AfCheat) — wciśnięcia z polem unicode
			for ch in k.substr(6):
				for pressed in [true, false]:
					var ce := InputEventKey.new()
					ce.keycode = OS.find_keycode_from_string(ch.to_upper())
					ce.unicode = ch.unicode_at(0)
					ce.pressed = pressed
					Input.parse_input_event(ce)
			continue
		if k.begins_with("TEXT="):
			var f := get_viewport().gui_get_focus_owner()
			if f is LineEdit:
				(f as LineEdit).text = k.substr(5)
			continue
		# Etap 289: „DOWN=klawisz” — tylko wciśnięcie (przytrzymanie), „UP=klawisz” — puszczenie
		var states := [true, false]
		if k.begins_with("DOWN="):
			states = [true]
			k = k.substr(5)
		elif k.begins_with("UP="):
			states = [false]
			k = k.substr(3)
		var code := OS.find_keycode_from_string(k)
		for pressed in states:
			var e := InputEventKey.new()
			e.keycode = code
			e.physical_keycode = code
			e.pressed = pressed
			Input.parse_input_event(e)
	# OA_SHOT_GAMETIME=1 (Etap 69): czas zrzutów i wyjścia = czas gry bieżącej sceny (pole time), nie zegar
	if OS.has_environment("OA_SHOT_GAMETIME") and sc != null and "time" in sc:
		t = float(sc.time)
	while shots.size() > 0 and _due(shots[0][0], t):
		var p: String = shots.pop_front()[1]
		get_viewport().get_texture().get_image().save_png(p)
		print("ZRZUT t=%.1f %s" % [t, p])
	if quit_at >= 0.0 and t >= quit_at:
		OaDisplay.quit(get_tree())
