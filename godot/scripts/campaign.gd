# Ekran kampanii (Etap 52) — odpowiednik ekranu „Wybierz misję” Dogfighter.exe (0x4013fc…0x4015b6, 0x401821…):
# - profil pilota user://Rosters/<pilot>.roster (scripts/roster.gd); THRD wybiera stronę (1 = alianci);
# - postęp p = ALMI / AXMI (najwyższa ukończona misja), obcięty do 0…9; dostępne misje 1…p+1, domyślnie p+1;
#   ukończone (≤ p) oznaczone ✓ [kod: indeks wyboru ≤ +0x4c8 = min(p, 9)];
# - odprawa <strona><numer>.brf: tytuł NAME, samoloty AIRS (wybór), domyślny SELA. Samoloty przybywają
#   w kolejnych odprawach — „Nowy samolot.” po misji to tylko komunikat.
# Etap 54: ekrany jak w grze dla człowieka — wybór / założenie pilota, kampania, odprawa (OUTL, TEXT, PRIM, SCND),
# ustawienia (katalog gry w user://openairfix.cfg). Grafika własna, prosta (tekst); układ ekranów oryginału
# (książki, zdjęcia pilotów) nie jest odtworzony.
# Start misji: scena mission.tscn z argumentami w Engine.set_meta("oa_args", …); po misji powrót tutaj.
# Test bez okna: godot --headless --path godot res://scenes/campaign.tscn -- --pilot=<nazwa> --campaign-dump
extends Control

const Roster := preload("res://scripts/roster.gd")
const CFG := "user://openairfix.cfg"

var pilot := ""
var side := "allied"
var progress := {"allied": 0, "axis": 0}
var done := {"allied": false, "axis": false}   # ALMI/AXMI = 10 — kampania strony ukończona
var selected := 1
var aircraft := ""
var game_dir := ""
var language := "Polski"
var mission: OaMission
var brf_cache := {}
var lbl: Label
var foot: Label
var edit: LineEdit
var dump := false
var start_now := false   # test: od razu start wybranej misji (jak Enter)
var screen := "pilots"   # pilots | new_pilot | campaign | briefing | settings
var pilots: Array = []
var pilot_i := 0
var brief_scroll := 0
var note := ""           # jednorazowy komunikat na ekranie (np. wynik poprzedniej misji)

func _ready() -> void:
	if OS.has_environment("OA_KEYS") and not Engine.has_meta("oa_key_feeder"):
		Engine.set_meta("oa_key_feeder", true)
		get_tree().root.add_child.call_deferred(load("res://tests/key_feeder.gd").new())
	var cfg := ConfigFile.new()
	if cfg.load(CFG) == OK:
		game_dir = String(cfg.get_value("gra", "katalog", ""))
		language = String(cfg.get_value("gra", "jezyk", language))
		pilot = String(cfg.get_value("gra", "pilot", ""))
	for a in Array(OS.get_cmdline_user_args()) + Array(Engine.get_meta("oa_campaign_args", [])):
		if a.begins_with("--pilot="): pilot = a.substr(8)
		elif a.begins_with("--game="): game_dir = a.substr(7)
		elif a.begins_with("--language="): language = a.substr(11)
		elif a == "--campaign-dump": dump = true
		elif a == "--campaign-start": start_now = true
	if Engine.has_meta("oa_last_result"):
		note = String(Engine.get_meta("oa_last_result"))
		Engine.remove_meta("oa_last_result")
	mission = OaMission.new()
	add_child(mission)   # OaMission to węzeł — w drzewie zwalnia się razem z ekranem (wycieki ObjectDB)
	if game_dir != "":
		mission.set_game_dir(game_dir, language)
	_save_cfg()
	_scan_pilots()
	if pilot == "" and dump:
		pilot = "pilot"
	if pilot != "":
		_select_pilot(pilot)
	if dump:
		for sd in ["allied", "axis"]:
			for n in range(1, 11):
				var b := briefing(sd, n)
				print("%s %d %s „%s” samoloty %s domyślny %s" % [sd, n, _state(sd, n), b.get("NAME", ""), b.get("AIRS", []), b.get("SELA", "")])
		OaDisplay.quit(get_tree())
		return
	if start_now:
		_start.call_deferred()
		return
	var bg := ColorRect.new()
	bg.color = Color(0.12, 0.14, 0.18)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	lbl = Label.new()
	lbl.position = Vector2(48, 36)
	lbl.size = Vector2(1180, 620)
	lbl.clip_text = true
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.add_theme_font_size_override("font_size", 20)
	add_child(lbl)
	foot = Label.new()
	foot.position = Vector2(48, 676)
	foot.add_theme_font_size_override("font_size", 18)
	foot.add_theme_color_override("font_color", Color(0.75, 0.85, 1.0))
	add_child(foot)
	edit = LineEdit.new()
	edit.position = Vector2(48, 600)
	edit.size = Vector2(800, 40)
	edit.visible = false
	edit.text_submitted.connect(_on_edit_submitted)
	add_child(edit)
	screen = "campaign" if pilot != "" else "pilots"
	_refresh()

func _save_cfg() -> void:
	if dump:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("gra", "katalog", game_dir)
	cfg.set_value("gra", "jezyk", language)
	cfg.set_value("gra", "pilot", pilot)
	cfg.save(CFG)

# ------------------------------------------------------------------ piloci

func _scan_pilots() -> void:
	pilots.clear()
	var d := DirAccess.open("user://Rosters")
	if d:
		for f in d.get_files():
			if f.to_lower().ends_with(".roster"):
				pilots.append(f.get_basename())
	pilots.sort()

func _select_pilot(name: String) -> void:
	pilot = name
	progress = {"allied": 0, "axis": 0}
	side = "allied"
	var R = Roster.new()
	if R.load_file("user://Rosters/%s.roster" % pilot):
		progress["allied"] = clampi(R.get_int("ALMI"), 0, 9)
		progress["axis"] = clampi(R.get_int("AXMI"), 0, 9)
		done = {"allied": R.get_int("ALMI") >= 10, "axis": R.get_int("AXMI") >= 10}
		side = "allied" if R.get_int("THRD", 1) == 1 else "axis"
	selected = progress[side] + 1
	_pick_default_aircraft()
	_save_cfg()

func _create_pilot(name: String) -> bool:
	name = name.strip_edges()
	if name == "" or not name.is_valid_filename() or pilots.has(name):
		return false
	# nowy profil jak przy pierwszym zapisie w misji (mission_game._save_roster): NAME, PICT, medal_rookie
	var R = Roster.new()
	R.set_string("NAME", name)
	R.set_string("PICT", "pilot01")
	R.add_medal("medal_rookie")
	R.set_int("THRD", 1)
	R.save_file("user://Rosters/%s.roster" % name)
	_scan_pilots()
	_select_pilot(name)
	return true

func _pilot_line(name: String) -> String:
	var R = Roster.new()
	if not R.load_file("user://Rosters/%s.roster" % name):
		return name
	return "%s — alianci %d/10, Oś %d/10, punkty %d, medale %d" % [name, R.get_int("ALMI"), R.get_int("AXMI"),
		R.get_int("SCOR"), R.medals().size()]

# ------------------------------------------------------------------ odprawy

func _state(sd: String, n: int) -> String:
	if n <= progress[sd] or done[sd]:
		return "ukończona"
	return "dostępna" if n == progress[sd] + 1 else "zablokowana"

func briefing(sd: String, n: int) -> Dictionary:
	var key := "%s%d" % [sd, n]
	if brf_cache.has(key):
		return brf_cache[key]
	var rel := "Game/Missions/Briefing/%s.brf" % key
	var data := PackedByteArray()
	if game_dir != "":
		data = mission.read_game_file(rel)
	if data.is_empty():
		var root := ProjectSettings.globalize_path("res://").path_join("../work/extracted").simplify_path()
		for d in [root.path_join(language), root.path_join("English"), root.path_join("Resource")]:
			var f := FileAccess.open(d.path_join(rel), FileAccess.READ)
			if f:
				data = f.get_buffer(f.get_length())
				break
	var out := {"AIRS": []}
	var off := 8 if data.size() >= 8 and data.slice(0, 4).get_string_from_ascii() == "BRIF" else 0
	var pl := language == "Polski"
	var mg := load("res://scripts/mission_game.gd") as GDScript
	while off + 8 <= data.size():
		var id := data.slice(off, off + 4).get_string_from_ascii()
		var n2 := data.decode_u32(off + 4)
		var v := data.slice(off + 8, off + 8 + n2)
		if id == "AIRS":
			for s in v.get_string_from_ascii().split("\n", false):
				if s.strip_edges() != "":
					out["AIRS"].append(s.strip_edges())
		elif id in ["SELA", "NAME"]:
			out[id] = mg.decode_game_text(v, pl and id == "NAME").strip_edges().replace("<br>", " ")
		elif id in ["OUTL", "TEXT", "PRIM", "SCND"]:
			out[id] = _plain(mg.decode_game_text(v, pl))
		off += 8 + n2
	brf_cache[key] = out
	return out

# Znaczniki odpraw: <br> — nowa linia, <img 'nazwa'>tekst</img> — ikonka przy tekście (u nas sam tekst).
static func _plain(s: String) -> String:
	s = s.replace("\r\n", " ").replace("\n", " ").replace("<br>", "\n")
	# odnośnik „Następna strona” — w oryginale przycisk stronicowania odprawy; u nas cała odprawa na jednym ekranie
	var nx := RegEx.new()
	nx.compile("<img 'next_page'>.*?</img>")
	s = nx.sub(s, "", true)
	var re := RegEx.new()
	re.compile("<[^>]*>")
	s = re.sub(s, "", true)
	while s.contains("  "):
		s = s.replace("  ", " ")
	return s.strip_edges()

func _pick_default_aircraft() -> void:
	aircraft = String(briefing(side, selected).get("SELA", ""))

# ------------------------------------------------------------------ ekrany

static func _ac_name(t: String) -> String:
	return t.trim_prefix("Ac")

func _refresh() -> void:
	edit.visible = screen in ["new_pilot", "settings"]
	foot.text = "[Enter] zatwierdź   [Esc] powrót" + ("   [F3] język" if screen == "settings" else "")
	match screen:
		"pilots": lbl.text = _text_pilots()
		"new_pilot": lbl.text = "NOWY PILOT\n\nWpisz nazwę pilota i naciśnij Enter (Esc — powrót)."
		"settings":
			lbl.text = "USTAWIENIA\n\nKatalog gry Airfix Dogfighter (oryginalne dane; puste = dane skonwertowane lokalnie):\n\n" \
				+ "Bieżący: %s\nJęzyk tekstów: %s   [F3] zmiana\n\nWpisz ścieżkę i naciśnij Enter (Esc — powrót)." % [
				game_dir if game_dir != "" else "(brak)", language]
		"campaign": lbl.text = _text_campaign()
		"briefing": lbl.text = _text_briefing()
	if note != "" and screen == "campaign":
		lbl.text = note + "\n\n" + lbl.text

func _text_pilots() -> String:
	var t := "OPENAIRFIX — WYBÓR PILOTA\n\n"
	if pilots.is_empty():
		t += "(brak profili)\n"
	for i in pilots.size():
		t += "%s %s\n" % ["▶" if i == pilot_i else "  ", _pilot_line(pilots[i])]
	foot.text = "[↑/↓] wybór   [Enter] dalej   [N] nowy pilot   [F2] ustawienia   [Esc] wyjście"
	return t

func _text_campaign() -> String:
	var t := "KAMPANIA — pilot %s\n" % pilot
	if done[side]:
		t += "KAMPANIA %s UKOŃCZONA — wszystkie misje można powtarzać.\n" % ("ALIANTÓW" if side == "allied" else "OSI")
	t += "Strona: %s   [Tab] zmiana\n\n" % ("Alianci" if side == "allied" else "Oś")
	for n in range(1, 11):
		var st := _state(side, n)
		var mark := "✓" if st == "ukończona" else ("  " if st == "dostępna" else "×")
		t += "%s %s Misja %d  %s%s\n" % ["▶" if n == selected else "  ", mark, n, briefing(side, n).get("NAME", ""),
			"   (zablokowana)" if st == "zablokowana" else ""]
	var airs: Array = briefing(side, selected).get("AIRS", [])
	t += "\nSamolot: %s   (do wyboru: %s)" % [_ac_name(aircraft), ", ".join(airs.map(_ac_name))]
	foot.text = "[↑/↓] misja   [←/→] samolot   [Tab] strona   [Enter] odprawa   [P] pilot   [F2] ustawienia   [Esc] wyjście"
	return t

func _text_briefing() -> String:
	var b := briefing(side, selected)
	var t := "ODPRAWA — %s, misja %d: %s\n\n" % ["Alianci" if side == "allied" else "Oś", selected, b.get("NAME", "")]
	for k in [["OUTL", ""], ["TEXT", ""], ["PRIM", "CELE GŁÓWNE"], ["SCND", "CELE DODATKOWE"]]:
		var s := String(b.get(k[0], ""))
		if s == "":
			continue
		if k[1] != "":
			t += k[1] + "\n"
		t += s + "\n\n"
	t += "Samolot: %s" % _ac_name(aircraft)
	var lines := t.split("\n")
	brief_scroll = clampi(brief_scroll, 0, max(0, lines.size() - 4))
	foot.text = "[↑/↓] przewijanie   [←/→] samolot   [Enter] start misji   [Esc] powrót"
	return "\n".join(lines.slice(brief_scroll))

func _on_edit_submitted(s: String) -> void:
	if screen == "new_pilot":
		if _create_pilot(s):
			screen = "campaign"
		else:
			lbl.text = "Nieprawidłowa albo zajęta nazwa: „%s”. Spróbuj ponownie." % s
			edit.clear()
			return
	elif screen == "settings":
		var p := s.strip_edges()
		if p == "" or DirAccess.dir_exists_absolute(p):
			game_dir = p
			if is_instance_valid(mission):
				mission.queue_free()
			mission = OaMission.new()
			add_child(mission)
			if game_dir != "":
				mission.set_game_dir(game_dir, language)
			brf_cache.clear()
			_save_cfg()
			_pick_default_aircraft()
			screen = "campaign" if pilot != "" else "pilots"
		else:
			lbl.text = "Katalog nie istnieje: %s" % p
			return
	edit.clear()
	edit.release_focus()
	_refresh()

func _open_edit(sc: String) -> void:
	screen = sc
	_refresh()
	edit.clear()
	if sc == "settings":
		edit.text = game_dir
	edit.grab_focus()

func _unhandled_key_input(e: InputEvent) -> void:
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if screen in ["new_pilot", "settings"]:
		if e.keycode == KEY_ESCAPE:
			screen = "campaign" if pilot != "" else "pilots"
			edit.release_focus()
			_refresh()
		elif e.keycode == KEY_F3 and screen == "settings":
			language = "English" if language == "Polski" else "Polski"
			brf_cache.clear()
			_save_cfg()
			_refresh()
		return
	if e.keycode == KEY_F2:
		_open_edit("settings")
		return
	note = ""
	match screen:
		"pilots": _keys_pilots(e.keycode)
		"campaign": _keys_campaign(e.keycode)
		"briefing": _keys_briefing(e.keycode)
	_refresh()

func _keys_pilots(k: int) -> void:
	match k:
		KEY_UP: pilot_i = max(0, pilot_i - 1)
		KEY_DOWN: pilot_i = min(pilots.size() - 1, pilot_i + 1)
		KEY_N: _open_edit("new_pilot")
		KEY_ENTER, KEY_KP_ENTER:
			if pilots.size() > 0:
				_select_pilot(pilots[pilot_i])
				screen = "campaign"
		KEY_ESCAPE: OaDisplay.quit(get_tree())

func _keys_campaign(k: int) -> void:
	match k:
		KEY_UP:
			selected = max(1, selected - 1)
			_pick_default_aircraft()
		KEY_DOWN:
			selected = min(progress[side] + 1, selected + 1, 10)
			_pick_default_aircraft()
		KEY_TAB:
			side = "axis" if side == "allied" else "allied"
			selected = min(progress[side] + 1, 10)
			_pick_default_aircraft()
		KEY_LEFT, KEY_RIGHT: _cycle_aircraft(k == KEY_RIGHT)
		KEY_ENTER, KEY_KP_ENTER:
			brief_scroll = 0
			screen = "briefing"
		KEY_P:
			_scan_pilots()
			pilot_i = max(0, pilots.find(pilot))
			screen = "pilots"
		KEY_ESCAPE: OaDisplay.quit(get_tree())

func _keys_briefing(k: int) -> void:
	match k:
		KEY_UP: brief_scroll = max(0, brief_scroll - 3)
		KEY_DOWN: brief_scroll += 3
		KEY_LEFT, KEY_RIGHT: _cycle_aircraft(k == KEY_RIGHT)
		KEY_ENTER, KEY_KP_ENTER: _start()
		KEY_ESCAPE: screen = "campaign"

func _cycle_aircraft(fwd: bool) -> void:
	var airs: Array = briefing(side, selected).get("AIRS", [])
	if not airs.is_empty():
		var i := airs.find(aircraft)
		i = (i + (1 if fwd else -1) + airs.size()) % airs.size()
		aircraft = airs[i]

func _start() -> void:
	var m := "%sMission%d" % ["Allied" if side == "allied" else "Axis", selected]
	var args := ["--mission=" + m, "--pilot=" + pilot, "--language=" + language, "--aircraft=" + aircraft]
	if game_dir != "":
		args.append("--game=" + game_dir)
	if OS.has_environment("OA_CAMPAIGN_EXTRA"):   # testy: np. --autopilot=walkthrough
		args.append_array(OS.get_environment("OA_CAMPAIGN_EXTRA").split(" ", false))
	print("kampania: start %s (%s)" % [m, aircraft])
	Engine.set_meta("oa_args", args)
	Engine.set_meta("oa_return_scene", "res://scenes/campaign.tscn")
	Engine.set_meta("oa_campaign_args", ["--pilot=" + pilot, "--game=" + game_dir, "--language=" + language])
	get_tree().change_scene_to_file("res://scenes/mission.tscn")
