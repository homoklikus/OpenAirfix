# Etap 302 (E10): ekran „Ustawienia” OpenAirfix Rozszerzonego [rozszerzenie]
#
# Jeden ekran zamiast okna Opcji 460×360 (gui_options.gd) i okien portu „Obraz” / „Sterowanie” (frontend.gd):
# zakładki Gra (język, katalog gry, dziennik z internetu — pkt 23, pilot), Obraz (OaDisplay + opcje gry: mapy światła,
# cienie, smugi, detale, zasięg widzenia, gamma, synchronizacja), Dźwięk, Sterowanie (klawisze lotu / broni / inne —
# ten sam model co okno Opcji: gui_options.gd, przypisanie „kliknij wiersz → naciśnij klawisz”, najwyżej dwa klawisze;
# pad, joystick i mysz — Controls). Zmiany zapisywane od razu (bez Zastosuj / Anuluj).
# Etap 303: zakładka Śmigłowce — sterowanie „jak dron” (pkt 20) i układ gałek pada.
extends OaMenuExt
class_name OaSettingsExt

const Opts := preload("res://scripts/gui_options.gd")
const TABS := [["Gra", "Game", "gear"], ["Obraz", "Graphics", "info"], ["Dźwięk", "Sound", "people"], ["Sterowanie", "Controls", "plane"]]
const CTABS := [["Samoloty", "Aircraft"], ["Bronie", "Weapons"], ["Inne", "Misc"], ["Pad, joystick i mysz", "Gamepad, joystick, mouse"], ["Śmigłowce", "Helicopters"]]

var tab := 0
var ctab := 0
var opts = null               # gui_options.gd (wiązania klawiszy i opcje gry z oryginału)
var wait_cmd := ""            # polecenie czekające na klawisz
var _zones: Array = []
var _hz := -1
var _msg := ""
var _msg_t := 0.0
var back_label := ""          # Etap 310: napis przycisku powrotu (w grze — „Wróć”)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_load_common()

func open() -> void:
	opts = Opts.new(fe)
	wait_cmd = ""
	queue_redraw()

func _icon_path(name: String) -> String:
	if name == "back":
		return "M15 5l-7 7 7 7"
	if name == "speaker":
		return "M4 9h4l5-4v14l-5-4H4zM16 9c1.5 1.5 1.5 4.5 0 6M19 6c3 3 3 9 0 12"
	if name == "screen":
		return "M3 5h18v12H3zM8 21h8M12 17v4"
	return String(ICON.get(name, ""))

# ------------------------------------------------------------------ wiersze ustawień

func _yn(b: bool) -> String:
	return L("tak", "yes") if b else L("nie", "no")

func _cfg_get(sec: String, k: String, d):
	var c := ConfigFile.new()
	c.load(CFG)
	return c.get_value(sec, k, d)

func _cfg_set(sec: String, k: String, v) -> void:
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value(sec, k, v)
	c.save(CFG)

# [klucz, etykieta, wartość, rodzaj („cyc” — ‹ ›, „act” — przycisk)]
func _rows() -> Array:
	match tab:
		0:
			var gd := String(fe.get("game_dir")) if fe else ""
			return [
				["lang", L("Język", "Language"), "Polski" if pl() else "English", "cyc"],
				["log", L("Pobieraj dziennik projektu z internetu", "Download the project log from the internet"), _yn(bool(_cfg_get("rozszerzony", "dziennik_z_sieci", true))), "cyc"],
				["pilot", L("Pilot", "Pilot"), String(fe.get("pilot")) if fe and String(fe.get("pilot")) != "" else "—", "act"],
				["dir", L("Katalog gry", "Game folder"), gd if gd != "" else L("(wykryty automatycznie)", "(detected automatically)"), "info"],
			]
		1:
			var v: Dictionary = opts.vals
			var sc := "auto" if String(OaDisplay.ui_scale_setting) == "auto" else "%.1fx" % float(OaDisplay.ui_scale_setting)
			return [
				["mode", L("Tryb", "Mode"), String(OaDisplay.MODE_NAMES.get(OaDisplay.mode, OaDisplay.mode)) if pl() else {"okno": "window", "pelny": "fullscreen", "bez_ramki": "borderless"}.get(OaDisplay.mode, OaDisplay.mode), "cyc"],
				["res", L("Rozmiar okna", "Window size"), "%d × %d" % [OaDisplay.window_size.x, OaDisplay.window_size.y], "cyc"],
				["vsync", "V-Sync", _yn(OaDisplay.vsync), "cyc"],
				["fps", L("Limit klatek", "Frame limit"), str(OaDisplay.fps_limit) if OaDisplay.fps_limit > 0 else L("brak", "none"), "cyc"],
				["msaa", L("Wygładzanie (MSAA)", "Anti-aliasing (MSAA)"), ("%dx" % OaDisplay.msaa) if OaDisplay.msaa > 0 else L("wył.", "off"), "cyc"],
				["r3d", L("Rozdzielczość 3D", "3D resolution"), "%d%%" % roundi(OaDisplay.render_scale * 100.0), "cyc"],
				["aniso", L("Filtrowanie anizotropowe", "Anisotropic filtering"), ("%dx" % OaDisplay.aniso) if OaDisplay.aniso > 0 else L("wył.", "off"), "cyc"],
				["scale", L("Skala interfejsu w grze", "In-game UI scale"), sc, "cyc"],
				["hud", L("HUD na ekranach panoramicznych", "HUD on ultrawide screens"), L("środkowe 16:9", "center 16:9") if OaDisplay.hud_16_9 else L("cała szerokość", "full width"), "cyc"],
				["pixl", L("Oświetlenie w pikselach", "Per-pixel lighting"), _yn(OaDisplay.pixel_light), "cyc"],
				["silh", L("Cienie z sylwetki", "Silhouette shadows"), _yn(OaDisplay.silhouette_shadow), "cyc"],
				["glow", L("Poświata", "Glow"), _yn(OaDisplay.glow), "cyc"],
				["dens", L("Gęstość efektów", "Effects density"), "%dx" % OaDisplay.effects_density, "cyc"],
				["o:option_lightmaps", L("Mapy światła", "Lightmaps"), _yn(bool(v["option_lightmaps"])), "cyc"],
				["o:option_actorshadows", L("Cienie maszyn", "Aircraft shadows"), _yn(bool(v["option_actorshadows"])), "cyc"],
				["o:option_vaportrail", L("Smugi kondensacyjne", "Vapour trails"), _yn(bool(v["option_vaportrail"])), "cyc"],
				["o:view_distance", L("Zasięg widzenia", "View distance"), str(int(v["view_distance"])), "cyc"],
				["o:screen_gamma", L("Jasność (gamma)", "Brightness (gamma)"), str(int(v["screen_gamma"])), "cyc"],
			]
		2:
			return [
				["sfx", L("Efekty dźwiękowe", "Sound effects"), "%d%%" % roundi(OaSound.sfx_volume * 100.0), "cyc"],
				["mus", L("Muzyka", "Music"), "%d%%" % roundi(OaSound.music_volume * 100.0), "cyc"],
			]
		3:
			if ctab <= 2:
				var out := []
				for r in [Opts.AIRCRAFT, Opts.WEAPONS, Opts.MISC][ctab]:
					var keys: String = opts._keys(String(r[0]))
					out.append(["k:" + String(r[0]), String(fe.call("T", int(r[1]), String(r[2]))), L("— naciśnij klawisz —", "— press a key —") if wait_cmd == r[0] else (keys if keys != "" else "—"), "key"])
				out.append(["defaults", L("Przywróć domyślne klawisze", "Restore default keys"), "", "act"])
				return out
			if ctab == 3:
				var pv := Controls.preview()
				return [
					["dev", L("Urządzenie", "Device"), Controls.device_name(), "info"],
					["joy", L("Pad / joystick", "Gamepad / joystick"), _yn(Controls.joystick), "cyc"],
					["profile", L("Profil pada", "Gamepad profile"), String(Controls.pad_profile), "cyc"],
					["dead", L("Martwa strefa", "Dead zone"), "%d / 255" % Controls.joy_dead, "cyc"],
					["aroll", L("Oś przechylenia", "Roll axis"), Controls.axis_label(Controls.axis_roll) + (L(" (odwr.)", " (inv.)") if Controls.inv_roll else ""), "cyc"],
					["apitch", L("Oś wysokości", "Pitch axis"), Controls.axis_label(Controls.axis_pitch) + (L(" (odwr.)", " (inv.)") if Controls.inv_pitch else ""), "cyc"],
					["athr", L("Oś gazu", "Throttle axis"), Controls.axis_label(Controls.axis_throttle) + (L(" (odwr.)", " (inv.)") if Controls.inv_throttle else ""), "cyc"],
					["iroll", L("Odwróć przechylenie", "Invert roll"), _yn(Controls.inv_roll), "cyc"],
					["ipitch", L("Odwróć wysokość", "Invert pitch"), _yn(Controls.inv_pitch), "cyc"],
					["mouse", L("Lot myszą", "Mouse flight"), _yn(Controls.mouse_flight), "cyc"],
					["msens", L("Czułość myszy", "Mouse sensitivity"), "%.3f" % Controls.mouse_sens, "cyc"],
					["minv", L("Odwróć mysz", "Invert mouse"), _yn(Controls.mouse_invert), "cyc"],
					["preview", L("Podgląd osi", "Axis preview"), "%+.2f   %+.2f   %s" % [pv.x, pv.y, "-" if is_nan(pv.z) else "%+.2f" % pv.z], "info"],
				]
			var m2 := Controls.drone_mode2
			return [
				["hdrone", L("Sterowanie śmigłowca", "Helicopter controls"), L("jak dron", "like a drone") if Controls.heli_drone else L("jak samolot (Etap 289)", "like an aircraft (stage 289)"), "cyc"],
				["hmode", L("Układ gałek pada", "Gamepad stick layout"), (L("tryb 2 — lewa: wznoszenie i obrót", "mode 2 — left: climb and yaw") if m2 else L("tryb 1 — lewa: przód i obrót", "mode 1 — left: forward and yaw")), "cyc"],
				["ayaw", L("Joystick: oś obrotu", "Joystick: yaw axis"), (L("wykryta (skręć drążek)", "detected (twist the stick)") + (" — " + L("oś %d", "axis %d") % Controls._yaw_learned if Controls._yaw_learned >= 0 else "")) if Controls.axis_yaw < 0 else L("oś %d", "axis %d") % Controls.axis_yaw, "cyc"],
				["iyaw", L("Joystick: odwróć obrót", "Joystick: invert yaw"), _yn(Controls.inv_yaw), "cyc"],
				["i1", L("Wznoszenie / opadanie", "Climb / descend"), L("W / S · pad: ", "W / S · pad: ") + (L("lewa gałka ↑↓", "left stick ↑↓") if m2 else L("prawa gałka ↑↓", "right stick ↑↓")) + L(" · joystick: przepustnica (środek — zawis)", " · joystick: throttle (centre — hover)"), "info"],
				["i2", L("Obrót (odchylenie)", "Yaw"), L("A / D · pad: lewa gałka ←→ · joystick: skręt drążka", "A / D · pad: left stick ←→ · joystick: stick twist"), "info"],
				["i3", L("Lot w przód / w tył", "Forward / back"), L("↑ / ↓ (klawisze nosa) · pad: ", "↑ / ↓ (pitch keys) · pad: ") + (L("prawa gałka ↑↓", "right stick ↑↓") if m2 else L("lewa gałka ↑↓", "left stick ↑↓")) + L(" · joystick: drążek ↑↓", " · joystick: stick ↑↓"), "info"],
				["i4", L("Lot w bok", "Sideways"), L("← / → (klawisze zwrotu) · pad: prawa gałka ←→ · joystick: drążek ←→", "← / → (bank keys) · pad: right stick ←→ · joystick: stick ←→"), "info"],
				["i5", L("Puszczone drążki", "Sticks released"), L("zawis, maszyna się poziomuje i hamuje", "hover, levels out and brakes"), "info"],
			]
	return []

func _step(k: String, d: int) -> void:
	var cyc := func(list: Array, v): return list[posmod(list.find(v) + d, list.size())]
	if k.begins_with("o:"):
		var ok := k.substr(2)
		if ok in ["view_distance", "screen_gamma"]:
			var s: float = opts._slider_value(ok) + 0.05 * d
			opts.vals[ok] = opts._from_slider(ok, s)
		else:
			opts.vals[ok] = not bool(opts.vals[ok])
		opts.apply()
		Controls.save()
		return
	match k:
		"lang":
			fe.call("_option", "lang")
		"log":
			_cfg_set("rozszerzony", "dziennik_z_sieci", not bool(_cfg_get("rozszerzony", "dziennik_z_sieci", true)))
		"mode": OaDisplay.mode = cyc.call(OaDisplay.MODES, OaDisplay.mode)
		"res":
			var rs: Array = OaDisplay.resolutions()
			OaDisplay.window_size = rs[posmod(rs.find(OaDisplay.window_size) + d, rs.size())]
		"vsync": OaDisplay.vsync = not OaDisplay.vsync
		"fps": OaDisplay.fps_limit = cyc.call(OaDisplay.FPS, OaDisplay.fps_limit)
		"msaa": OaDisplay.msaa = cyc.call(OaDisplay.MSAA, OaDisplay.msaa)
		"r3d": OaDisplay.render_scale = cyc.call(OaDisplay.RENDER_SCALES, OaDisplay.render_scale)
		"aniso": OaDisplay.aniso = cyc.call(OaDisplay.ANISO, OaDisplay.aniso)
		"scale": OaDisplay.ui_scale_setting = cyc.call(OaDisplay.UI_SCALES, OaDisplay.ui_scale_setting)
		"hud": OaDisplay.hud_16_9 = not OaDisplay.hud_16_9
		"pixl": OaDisplay.pixel_light = not OaDisplay.pixel_light
		"silh": OaDisplay.silhouette_shadow = not OaDisplay.silhouette_shadow
		"glow": OaDisplay.glow = not OaDisplay.glow
		"dens": OaDisplay.effects_density = cyc.call(OaDisplay.DENSITIES, OaDisplay.effects_density)
		"sfx", "mus":
			var vol := OaSound.sfx_volume if k == "sfx" else OaSound.music_volume
			vol = clampf(snappedf(vol, 0.05) + 0.05 * d, 0.0, 1.0)
			if k == "sfx":
				OaSound.sfx_volume = vol
			else:
				OaSound.music_volume = vol
			OaSound.save_settings()
			return
		"joy":
			opts.vals["option_joystick"] = not bool(opts.vals["option_joystick"])
			opts.apply()
			Controls.save()
			return
		"profile": Controls.pad_profile = cyc.call(Controls.PAD_PROFILES, Controls.pad_profile)
		"dead": Controls.joy_dead = cyc.call(Controls.JOY_DEADS, Controls.joy_dead)
		"aroll": Controls.axis_roll = cyc.call([-1, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_roll)
		"apitch": Controls.axis_pitch = cyc.call([-1, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_pitch)
		"athr": Controls.axis_throttle = cyc.call([-1, -2, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_throttle)
		"iroll": Controls.inv_roll = not Controls.inv_roll
		"ipitch": Controls.inv_pitch = not Controls.inv_pitch
		"mouse": Controls.mouse_flight = not Controls.mouse_flight
		"msens": Controls.mouse_sens = cyc.call(Controls.MOUSE_SENS, _near(Controls.MOUSE_SENS, Controls.mouse_sens))
		"minv": Controls.mouse_invert = not Controls.mouse_invert
		"hdrone": Controls.heli_drone = not Controls.heli_drone
		"hmode": Controls.drone_mode2 = not Controls.drone_mode2
		"ayaw": Controls.axis_yaw = cyc.call([-1, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_yaw)
		"iyaw": Controls.inv_yaw = not Controls.inv_yaw
		_:
			return
	if k in ["mode", "res", "vsync", "fps", "msaa", "r3d", "aniso", "scale", "hud", "pixl", "silh", "glow", "dens"]:
		OaDisplay.save_settings()
		OaDisplay.apply(get_tree())
	elif k in ["profile", "dead", "aroll", "apitch", "athr", "iroll", "ipitch", "mouse", "msens", "minv", "hdrone", "hmode", "ayaw", "iyaw"]:
		Controls.save()

func _near(list: Array, v: float):
	var best = list[0]
	for x in list:
		if absf(float(x) - v) < absf(float(best) - v):
			best = x
	return best

# ------------------------------------------------------------------ rysowanie

func _z(r: Rect2, act: String, arg = null) -> void:
	_zones.append([r, act, arg])

func _hot(act: String, arg = null) -> bool:
	return _hz >= 0 and _hz < _zones.size() and _zones[_hz][1] == act and _zones[_hz][2] == arg

func _process(dt: float) -> void:
	var par := get_parent() as Control
	if par and size != par.size:
		position = Vector2.ZERO
		size = par.size
	if visible:
		_msg_t = maxf(0.0, _msg_t - dt)
		queue_redraw()

func _draw() -> void:
	_layout()
	_zones.clear()
	_draw_bg()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.09, 0.05, 0.66))
	# górna belka
	var tr := Rect2(Vector2(0, P(0, 0).y), Vector2(size.x, 104 * _s))
	_metal(tr, Color("1f2416"), 0)
	draw_line(Vector2(0, tr.end.y), Vector2(size.x, tr.end.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var br := R(36, 26, 236, 52)
	_z(br, "back")
	_vgrad(_rect_pts(br), Color("6a7650") if _hot("back") else Color("2b3122"), Color("2b3122"))
	draw_rect(br, Color("e3c97e") if _hot("back") else Color("6f7852"), false, maxf(1.0, 2 * _s))
	_draw_icon("back", br.position + Vector2(36, 26) * _s, fs(22), Color("ece0bb"), false, 2.6)
	_text(f_osw, br.position + Vector2(62, 34) * _s, back_label if back_label != "" else L("Menu główne", "Main menu"), fs(22), Color("ece0bb"))
	_draw_icon("gear", P(326, 52), fs(58), Color("ece0bb"), false, 1.5)
	_italic(f_osw_b, P(372, 66), L("Ustawienia", "Settings"), fs(52), Color("f3e6bd"), HORIZONTAL_ALIGNMENT_LEFT, -1, fs(4), Color("1b1f12"))
	_text(f_bar, P(680, 64), L("Zmiany zapisują się od razu", "Changes are saved immediately"), fs(18), Color("d2c8a6"))
	# zakładki (pionowo po lewej)
	for i in TABS.size():
		var r := R(40, 136 + i * 72, 330, 62)
		_z(r, "tab", i)
		var on := tab == i
		if on:
			_vgrad(_rect_pts(r), Color("f1e7cd"), Color("eadfc2"))
		else:
			_vgrad(_rect_pts(r), Color("6a7650") if _hot("tab", i) else Color("56603f"), Color("363e27"))
		draw_rect(r, Color("a8976a") if on else Color("23281a"), false, maxf(1.0, 2 * _s))
		var ic: String = ["gear", "screen", "speaker", "plane"][i]
		_draw_icon(ic, r.position + Vector2(36, 31) * _s, fs(30), C_INK if on else Color("ece0bb"), false, 1.6)
		_text(f_osw, r.position + Vector2(70, 41) * _s, L(TABS[i][0], TABS[i][1]), fs(26), C_INK if on else Color("ece0bb"))
	# panel
	var pr := R(394, 136, 1486, 838)
	_shadow(pr, 12)
	_paper(pr)
	var y := 170.0
	if tab == 3:
		var x := 420.0
		for i in CTABS.size():
			var lab := L(CTABS[i][0], CTABS[i][1])
			var w := f_bar_b.get_string_size(lab, HORIZONTAL_ALIGNMENT_LEFT, -1, fs(16)).x / _s + 34
			var cr := R(x, 156, w, 38)
			_z(cr, "ctab", i)
			var on := ctab == i
			draw_rect(cr, Color("4a5436") if on else (Color(0.29, 0.33, 0.21, 0.12) if _hot("ctab", i) else Color(0, 0, 0, 0)))
			draw_rect(cr, Color("4a5436") if on else Color("a8976a"), false, maxf(1.0, 2 * _s))
			_text(f_bar_b, cr.position + Vector2(17, 26) * _s, lab, fs(16), Color("f3e5bd") if on else C_INK2)
			x += w + 10
		y = 216.0
		if ctab <= 2:
			_text(f_bar, P(420, y + 4), L("Kliknij wiersz i naciśnij klawisz albo przycisk pada (najwyżej dwa na czynność). Esc — anuluj.", "Click a row and press a key or gamepad button (up to two per action). Esc cancels."), fs(15), Color("5a5440"))
			y += 22
		elif ctab == 4:
			_text(f_bar, P(420, y + 4), L("Śmigłowiec gracza (Hoverfly, Kolibri) — samoloty bez zmian. Boty latają po staremu.", "Player helicopter (Hoverfly, Kolibri) — aircraft unchanged. Bots fly as before."), fs(15), Color("5a5440"))
			y += 22
	var rows := _rows()
	var rh := 46.0 if rows.size() <= 13 else 40.0
	for i in rows.size():
		var row: Array = rows[i]
		var r := R(420, y + 10 + i * rh, 1434, rh - 6)
		if i % 2 == 0:
			draw_rect(r, Color(0.55, 0.47, 0.3, 0.08))
		var kind := String(row[3])
		_text(f_bar_b, r.position + Vector2(16, rh * 0.5 + 3) * _s, String(row[1]), fs(18), C_INK)
		var vr := R(1360, y + 10 + i * rh + 2, 480, rh - 10)
		match kind:
			"cyc":
				draw_rect(vr, Color("2b3122"))
				for side in [-1, 1]:
					var b := Rect2(vr.position + Vector2(4 * _s if side < 0 else vr.size.x - 34 * _s, 3 * _s), Vector2(30, vr.size.y / _s - 6) * _s)
					_z(b, "step", [row[0], side])
					draw_rect(b, Color("6a7650") if _hot("step", [row[0], side]) else Color("4a5436"))
					_text(f_bar_b, b.position + Vector2(0, b.size.y * 0.5 + 7 * _s), "‹" if side < 0 else "›", fs(20), Color("ece0bb"), HORIZONTAL_ALIGNMENT_CENTER, b.size.x)
				_z(Rect2(vr.position + Vector2(36, 0) * _s, vr.size - Vector2(72, 0) * _s), "step", [row[0], 1])
				_text(f_bar_b, vr.position + Vector2(0, vr.size.y * 0.5 + 6 * _s), _clip(f_bar_b, String(row[2]), fs(17), vr.size.x - 80 * _s), fs(17), Color("f1e8cf"), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x)
			"key":
				_z(vr, "bind", String(row[0]).substr(2))
				var waiting := wait_cmd == String(row[0]).substr(2)
				draw_rect(vr, Color("8e1d16") if waiting else (Color("4a5436") if _hot("bind", String(row[0]).substr(2)) else Color("2b3122")))
				_text(f_bar_b, vr.position + Vector2(0, vr.size.y * 0.5 + 6 * _s), String(row[2]), fs(17), Color("fff3d0") if waiting else Color("f1e8cf"), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x)
			"act":
				_z(vr, "do", row[0])
				_vgrad(_rect_pts(vr), Color("6a7650") if _hot("do", row[0]) else Color("56603f"), Color("363e27"))
				var lab := String(row[2]) if String(row[2]) != "" else L("Wykonaj", "Do it")
				if row[0] == "pilot":
					lab = String(row[2]) + "  ·  " + L("zmień", "change")
				_text(f_bar_b, vr.position + Vector2(0, vr.size.y * 0.5 + 6 * _s), lab, fs(17), Color("f1e8cf"), HORIZONTAL_ALIGNMENT_CENTER, vr.size.x)
			"info":
				var w := 900.0 if row[0] == "dir" or String(row[0]).begins_with("i") else 480.0
				var ir := R(1840 - w, y + 10 + i * rh + 2, w, rh - 10)
				_text(f_bar, ir.position + Vector2(0, ir.size.y * 0.5 + 6 * _s), _clip(f_bar, String(row[2]), fs(16), ir.size.x), fs(16), C_INK2, HORIZONTAL_ALIGNMENT_RIGHT, ir.size.x)
	if tab == 1:
		_text(f_bar, P(420, 960), L("Tryb, rozmiar okna i skala działają od razu; filtrowanie anizotropowe może wymagać ponownego uruchomienia.", "Mode, window size and scale apply immediately; anisotropic filtering may need a restart."), fs(14), Color("6a6248"))
	if tab == 0:
		_text(f_bar, P(420, 960), L("Katalog gry zmienisz w launcherze OpenAirfix (wybór gry przy starcie).", "Change the game folder in the OpenAirfix launcher (game selection at start)."), fs(14), Color("6a6248"))
	# pasek klawiszy
	var kr0 := Rect2(Vector2(0, P(0, 1006).y), Vector2(size.x, size.y - P(0, 1006).y))
	_metal(kr0, Color("1f2416"), 0)
	draw_line(Vector2(0, kr0.position.y), Vector2(size.x, kr0.position.y), Color("1f2416"), maxf(1.0, 3 * _s))
	var x := 40.0
	for k in [["Tab", L("zakładka", "tab")], ["← →", L("zmiana wartości", "change value")], ["Esc", (L("powrót do gry", "back to game") if back_label != "" else L("powrót do menu", "back to menu"))]]:
		var kw := f_bar_b.get_string_size(k[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(15)).x / _s + 18
		var kr := R(x, 1028, kw, 30)
		draw_rect(kr, Color("2b3122"))
		draw_rect(kr, Color("8e9478"), false, maxf(1.0, _s))
		_text(f_bar_b, kr.position + Vector2(0, 21) * _s, k[0], fs(15), Color("f3e5bd"), HORIZONTAL_ALIGNMENT_CENTER, kr.size.x)
		_text(f_bar, P(x + kw + 10, 1049), k[1], fs(17), Color("d2c8a6"))
		x += kw + 10 + f_bar.get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, fs(17)).x / _s + 40

# ------------------------------------------------------------------ wejście

func _zone_at(p: Vector2) -> int:
	for i in range(_zones.size() - 1, -1, -1):
		if (_zones[i][0] as Rect2).has_point(p):
			return i
	return -1

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var h := _zone_at(e.position)
		if h != _hz:
			_hz = h
			queue_redraw()
		accept_event()
	elif e is InputEventMouseButton and e.pressed:
		accept_event()
		if wait_cmd != "":
			wait_cmd = ""   # klik kończy czekanie bez zmiany (jak okno Opcji)
			return
		if e.button_index == MOUSE_BUTTON_LEFT:
			var h := _zone_at(e.position)
			if h >= 0:
				act(String(_zones[h][1]), _zones[h][2])
		queue_redraw()

func joy(button: int) -> bool:
	if wait_cmd == "" or button < 0 or button >= 32:
		return false
	opts._assign(wait_cmd, "jbutton%d" % (button + 1))
	wait_cmd = ""
	opts.apply()
	Controls.save()
	return true

func _nav(e: InputEvent) -> void:
	if not visible or not active:
		return
	if wait_cmd != "" and e is InputEventKey and e.pressed and not e.echo:
		get_viewport().set_input_as_handled()
		if e.keycode == KEY_ESCAPE:
			wait_cmd = ""
			return
		var k: String = opts._table_key(e)
		if k != "":
			opts._assign(wait_cmd, k)
			wait_cmd = ""
			opts.apply()
			Controls.save()
		return
	var handled := true
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_TAB:
		act("tab", (tab + 1) % TABS.size())
	elif e.is_action_pressed("ui_cancel"):
		act("back")
	else:
		handled = false
	if handled:
		get_viewport().set_input_as_handled()

func act(a: String, arg = null) -> void:
	if fe == null:
		return
	match a:
		"back":
			wait_cmd = ""
			fe.set("screen", "main")
		"tab":
			tab = int(arg)
			wait_cmd = ""
		"ctab":
			ctab = int(arg)
			wait_cmd = ""
		"step":
			_step(String(arg[0]), int(arg[1]))
		"bind":
			wait_cmd = String(arg)
		"do":
			match String(arg):
				"pilot":
					fe.call("_activate_main", 0)
				"defaults":
					# „controls_reset” + „controls_default” jak przycisk okna Opcji (gui_options.gd)
					opts.binds = Controls.default_binds()
					opts._build_slots()
					opts.apply()
					Controls.save()
	queue_redraw()
