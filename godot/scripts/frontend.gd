# Ekrany gry z grafiką oryginału (Etap 55) — odpowiednik menu Dogfighter.exe. Ekran 640×480 jak w grze
# („screen 640 480 0”), skalowany do okna z zachowaniem proporcji. Mysz (punkty aktywne jak w oryginale) i klawiatura.
#
# Menu główne (Dogfighter.exe 0x408e49…0x4093ac) [kod]:
#   tło mainmenu1…12 w siatce 256/256/128 × 256/128/64/32 (FUN_00404fe0, 12 kafli);
#   punkty aktywne = wartości bajtów mainmenu_mask.raw (640×480), działanie (pierwszy argument 0x408be0):
#   0 wyjście (maska 6), 1 kampania (2), 2 gra wieloosobowa (3), 3 lista pilotów (0), 4 opcje (4),
#   5 malowanie (5), 6 edytor domu (1), 7 autorzy (7); podświetlenia hi_* w pozycjach z 0x4082f0.
# Wybór misji (0x402210, 0x402bb0, 0x402910, 0x403290, 0x403530) [kod]:
#   tło mission_sel_01…16 (kolumny 64/256/256/64, wiersze 256/128/64/32); kafel (64, 0) = mission_sel_17,
#   gdy wybrani alianci (strona Osi: mission_sel_02); typewriter_small; lista „Mission %d” w (189 − i, 253 + 13.2·i),
#   skala 0.75, pochylenie 0.03, wybrana — kolor FFFF3F3F, ukończone — znacznik „  ¤”; tytuł NAME (373, 108) (1.5, 0.2),
#   szer. 210; OUTL od (371 − (h·0.1 − 2.4), 108 + h), (0.9908, 0.1356), szer. 210 (h = wysokość tytułu);
#   podświetlenia: powrót (23, 409), OK (567, 416), książka (64, 0), wiersze row01…10.
# Odprawa (0x403760, 0x403e80, 0x402ab0) [kod]: tło mission_brief_01…06 (256/256/128 × 256/224); NAME (89, 112)
#   (1.5, 0.0075); TEXT (89, 121 + h) (1, 0.01) szer. 220; PRIM (343, 232), SCND (343, 301) (1, 0.02);
#   samolot (342, 372); obrazek odnośnika <img 'x'> pod kursorem w (350, 65); podświetlenia: powrót (78, 416),
#   OK (460, 416), zmiana samolotu (217, 416) + (345, 416); punkty aktywne — czworokąty z 0x4025b0…
extends Control

const Roster := preload("res://scripts/roster.gd")
const CFG := "user://openairfix.cfg"
const FE := "Graphics/Frontend/"
# Napisy okien portu: typewriter (Etap 121; GadText bez czcionki bierze typewriter — 0x10072f81 [kod]; system*.fnt
# nie występuje w żadnym pliku gry, a pod bajtami polskich liter ma zwykłe znaki ASCII).
const UI_FONT := "typewriter"   # okna portu [projekt własny]; gra nie używa system*.fnt (Etap 121)

# punkty aktywne menu głównego: działanie → [wartość maski, [[obraz, x, y], …]]
const MM := {
	0: [6, [["hi_logout_1", 608, 43], ["hi_logout_2", 576, 171], ["hi_logout_3", 576, 299]]],
	1: [2, [["hi_campaign", 159, 255]]],
	2: [3, [["hi_multi", 352, 194]]],
	3: [0, [["hi_pilot", 136, 124]]],
	4: [4, [["hi_options", 418, 199]]],
	5: [5, [["hi_paint_1", 305, 274], ["hi_paint_2", 433, 274], ["hi_paint_3", 305, 402]]],
	6: [1, [["hi_houseedit_1", 264, 124], ["hi_houseedit_2", 392, 124]]],
	7: [7, [["hi_credits", 19, 266]]],
}
const MM_ORDER := [3, 1, 4, 7, 2, 5, 6, 0]
const SEL_BACK := [Vector2(24, 422), Vector2(83, 411), Vector2(86, 453), Vector2(26, 465)]
const SEL_OK := [Vector2(572, 421), Vector2(630, 434), Vector2(627, 476), Vector2(567, 462)]
const SEL_BOOK := [Vector2(59, 72), Vector2(266, 30), Vector2(300, 170), Vector2(77, 217)]
const BR_BACK := [Vector2(86, 424), Vector2(143, 430), Vector2(134, 472), Vector2(76, 463)]
const BR_OK := [Vector2(459, 431), Vector2(517, 421), Vector2(525, 461), Vector2(468, 471)]
const BR_CHANGE := [Vector2(220, 428), Vector2(404, 424), Vector2(406, 464), Vector2(219, 470)]
const ROW_X := [160, 158, 156, 154, 152, 150, 148, 146, 144, 142]
const ROW_Y := [241, 254, 267, 277, 293, 305, 319, 333, 346, 359]

var screen := "main"       # main | missel | brief | pilots | newpilot | options | video | message
var mouse := Vector2(-1, -1)
var hover := -1
var kb_focus := -1
var mask := PackedByteArray()
var texts := {}
var game_dir := ""
var language := "Polski"
var pilot := ""
var side := "allied"
var progress := {"allied": 0, "axis": 0}
var done := {"allied": false, "axis": false}
var selected := 1
var aircraft := ""
var brf_cache := {}
var pilots: Array = []
var pilot_i := 0
var links: Array = []      # [polygon, nazwa obrazka] z ostatniego rysowania odprawy / wyboru misji
# Podświetlenie odnośnika pod kursorem (Etap 263, R101) [kod]: `+0x4fc` — odnośnik (−1 przy wejściu na ekran,
# 0x402271 / 0x4024cb), `+0x508` — jasność (−1 przy wejściu), `+0x50c` — faza pulsowania; ostatni trafiony odnośnik
# w zmiennych globalnych 0x44516c (wybór misji, 0x402cc2) i 0x445170 (odprawa, 0x403879).
var hl_idx := -1
var hl_a := -1.0
var hl_ph := 0.0
var hl_prev := [-1, -1]
var _hl_screen := ""
# Krok ekranu (0x401f80) dostaje surową różnicę QueryPerformanceCounter (0x41134c…0x41135f — bez dzielenia przez
# częstotliwość, w misji dzielone 0x4112c6). Częstotliwość w Wine: 10 000 000 Hz (obiekt główny 0x445958 → +0x90,
# odczyt pamięci, Etap 263) [pomiar]; tempo zależy więc od zegara systemu (dawne Windows: 1.19 / 3.58 MHz).
const HL_QPF := 10000000.0
var hl_freeze := false   # test Etapu 263 — zatrzymanie pulsu do zrzutu
# Strona odprawy i opisu misji (Dogfighter.exe +0x4d4, 0/1) [kod, Etap 222]: zerowana przy wejściu na ekran
# (0x40223d — wspólne dla wyboru misji i odprawy) i przy zmianie misji; odnośnik next_page → strona + 1,
# prev_page → strona − 1 (0x401b7a…0x401b8e).
var page := 0
var _page_key := ""
var photo_link := ""   # wybrany odnośnik obrazka odprawy (+0x4f4), "" = pierwszy (Etap 254)
var message := ""
var message_until := 0.0
var edit: LineEdit
var note := ""
var dump := false
var menu_ext: OaMenuExt = null   # Etap 298 (E10): nowe menu główne Rozszerzonego [rozszerzenie]
var df_ext: OaDogfightExt = null   # Etap 299 (E10): ekran „Pojedynek” [rozszerzenie]
var camp_ext: OaCampaignExt = null   # Etap 300 (E10): ekran „Kampania” [rozszerzenie]
var hangar_ext: OaHangarExt = null   # Etap 301 (E10): ekran „Hangar” [rozszerzenie]
var set_ext: OaSettingsExt = null   # Etap 302 (E10): ekran „Ustawienia” [rozszerzenie]
var net_ext: OaNetExt = null   # Etap 304 (E10): ekran „Gra sieciowa” [rozszerzenie]
var pil_ext: OaPilotsExt = null   # Etap 305 (E10): ekran „Piloci” [rozszerzenie]
var ws_ext: OaWorkshopExt = null   # Etap 306 (E10): ekran „Warsztat” [rozszerzenie]
var kamp_from_ext := false         # odprawa otwarta z ekranu „Kampania” — powrót tam
var start_now := false

func _ready() -> void:
	# Etap 296b: stałe poziomy Rozszerzonej (baseny) na liście poziomów pojedynku [rozszerzenie]
	var made := OaLevelGen.ensure_builtin_levels()
	if not made.is_empty():
		print("poziomy Rozszerzonej złożone: ", made)
	# Etap 279 (E2): ekran ładowania — pasy boczne z przedłużenia blatu zamiast powiększonej kopii ekranu [rozszerzenie]
	var sf = preload("res://scripts/side_fill.gd").new()
	sf.active_fn = func() -> bool: return screen == "loading" and OS.has_environment("OA_OLD_MENU")   # Etap 312: E10 — bez pasów
	add_child(sf)
	if OS.has_environment("OA_DF_NETTEST"):   # test Etapu 193: okno pojedynku, wyszukanie serwerów, wypis i wyjście
		(func():
			_open_dogfight()
			await get_tree().create_timer(3.0).timeout
			print("DF_NETTEST serwery: %s" % str(df_servers.map(func(v): return [v["gamename"], v["level"], v["address"], v["port"], v["players"], v["maxplayers"]])))
			df["net"] = 2
			print("DF_NETTEST okno: wiersze %s" % str(df_buttons.keys()))
			get_tree().quit()).call_deferred()
	# test ekranów (Etap 164): OA_KEYS / OA_SHOTS jak w campaign.gd (tests/key_feeder.gd)
	if (OS.has_environment("OA_KEYS") or OS.has_environment("OA_SHOTS")) and not Engine.has_meta("oa_key_feeder"):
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
		elif a.begins_with("--screen="): screen = a.substr(9)
	var startup := screen == "main"
	if Engine.has_meta("oa_frontend_screen"):
		screen = String(Engine.get_meta("oa_frontend_screen"))
		Engine.remove_meta("oa_frontend_screen")
		startup = false
		if Engine.has_meta("oa_single"):   # powrót z misji pojedynczej (Etap 284)
			_single_back = Engine.get_meta("oa_single")
			Engine.remove_meta("oa_single")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--screen="):
			startup = false
	if screen == "loading":   # --screen=loading (test Etapu 172): OA_LOAD="tło,s,k,p", OA_FE_SHOT=zrzut.png
		var v := OS.get_environment("OA_LOAD").split(",")
		if v.size() == 4:
			loading_idx = int(v[0]); load_lo = int(v[1]); load_hi = int(v[2]); load_pos = int(v[3])
		if OS.has_environment("OA_FE_SHOT"):
			_fe_shot.call_deferred(OS.get_environment("OA_FE_SHOT"))
	if screen in ["missel", "brief"] and OS.has_environment("OA_FE_SHOT"):
		# test Etapu 222: OA_FE_PAGE="strona,strona_misji[,allied|axis]" — zrzut strony odprawy / opisu misji
		(func():
			var v := OS.get_environment("OA_FE_PAGE").split(",")
			if v.size() >= 3:
				side = v[2]
			if v.size() >= 2:
				selected = int(v[1])
				_pick_default_aircraft()
			_page_sync()
			page = int(v[0]) if v.size() >= 1 else 0
			mouse = Vector2(-100, -100)
			queue_redraw()
			if OS.has_environment("OA_E265_CHEAT"):
				# test Etapu 265 (R98): litery wpisane jak WM_CHAR, wypis stanu kodów
				var a0 := _airs().size()
				for ch in OS.get_environment("OA_E265_CHEAT"):
					cheat_input(ch)
				print("E265 postęp %s wybrana %d najwyżej %d samoloty %d → %d, wszystkie %s, bufor %d" % [str(progress),
					selected, _max_sel(), a0, _airs().size(), cheat_all_aircraft, cheat_buf.size()])
			if OS.has_environment("OA_E263_HL"):
				# test Etapu 263 (R101): kursor nad odnośnikiem nr OA_E263_HL, przebieg jasności, zrzut przy szczycie
				await get_tree().process_frame
				await get_tree().process_frame
				var k := int(OS.get_environment("OA_E263_HL"))
				var pl: Array = links[k][0]
				mouse = (pl[0] + pl[2]) * 0.5
				var best := 0.0
				for fr in 40:
					await get_tree().process_frame
					print("E263 klatka %d a=%.4f idx=%d" % [fr, hl_a, hl_idx])
					if fr > 4 and hl_a > 0.28 and hl_a > best - 0.001:
						break
					best = maxf(best, hl_a)
				hl_freeze = true
				print("E263 zrzut a=%.4f" % hl_a)
			_fe_shot(OS.get_environment("OA_FE_SHOT"))).call_deferred()
	if screen == "credits":   # --screen=credits (test)
		_open_credits(0)
	if OS.has_environment("OA_DL_TEST"):   # test Etapu 210: „adres:port:poziom” — pobranie poziomu, wypis i wyjście
		(func():
			var a := OS.get_environment("OA_DL_TEST").split(":")
			var r: bool = await _download_level(a[0], int(a[1]), a[2])
			var fp := OaHouseLevel.user_path(a[2], ".level")
			print("DL_TEST %s %d B" % [r, FileAccess.get_file_as_bytes(fp).size() if FileAccess.file_exists(fp) else -1])
			get_tree().quit()).call_deferred()
	if screen == "mmmulti":   # --screen=mmmulti (test, Etap 210); OA_MM_TAB — zakładka
		(func():
			_open_mmmulti()
			if OS.has_environment("OA_MM_TAB"):
				if OS.get_environment("OA_MM_TAB") == "s":
					mmmulti.open_setup()
				else:
					mmmulti.tab = int(OS.get_environment("OA_MM_TAB"))).call_deferred()
	if screen == "mmoptions":   # --screen=mmoptions (test, Etap 117: uruchamia OA_OPT_TEST bez klawisza O)
		_open_mmoptions.call_deferred()
		if OS.has_environment("OA_FE_SHOT"):   # test Etapu 223: zrzut okna; OA_OPT_WAIT=wiersz — wiersz czekający
			(func():
				await get_tree().process_frame
				if OS.has_environment("OA_OPT_WAIT") and mmopt:
					mmopt.sel = int(OS.get_environment("OA_OPT_WAIT"))
					mmopt.wait_key = true
				queue_redraw()
				_fe_shot(OS.get_environment("OA_FE_SHOT"))).call_deferred()
	if Engine.has_meta("oa_credits"):   # koniec kampanii: „set threadend 1|3” → „creds” (0x406c96…) [kod]
		_open_credits(int(Engine.get_meta("oa_credits")))
		Engine.remove_meta("oa_credits")
	if Engine.has_meta("oa_last_result"):
		note = String(Engine.get_meta("oa_last_result"))
		Engine.remove_meta("oa_last_result")
	OaUi.setup(game_dir, language)
	mask = OaUi.read(FE + "MainMenu/mainmenu_mask.raw")
	_load_texts()
	_save_cfg()
	_scan_pilots()
	if pilot != "":
		_select_pilot(pilot)
		if _single_back.size() == 3:
			single = true
			side = String(_single_back[0])
			selected = int(_single_back[1])
			aircraft = String(_single_back[2])
	elif screen in ["missel", "brief"]:
		screen = "main"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS
	var cur := OaUi.tex(FE + "Cursors/mousepek")
	if cur:
		Input.set_custom_mouse_cursor(cur, Input.CURSOR_ARROW, Vector2(2, 2))
		Engine.set_meta("oa_custom_cursor", true)   # zdejmowany w OaDisplay.quit (Etap 108, R6)
	snd = OaSound.new()
	add_child(snd)
	# Etap 298 (E10): nowe menu główne (scripts/menu_ext.gd) — rysowane pod oknami frontendu (show_behind_parent),
	# zamiast obrazkowego menu 640×480; okna (piloci, opcje, pojedynek, gra sieciowa) zostają na wierzchu [rozszerzenie]
	if not OS.has_environment("OA_OLD_MENU"):
		menu_ext = OaMenuExt.new(self)
		menu_ext.show_behind_parent = true
		menu_ext.test_no_net = OS.has_environment("OA_NO_NET")
		add_child(menu_ext)
		df_ext = OaDogfightExt.new(self)
		df_ext.show_behind_parent = true
		df_ext.visible = false
		add_child(df_ext)
		camp_ext = OaCampaignExt.new(self)
		camp_ext.show_behind_parent = true
		camp_ext.visible = false
		add_child(camp_ext)
		hangar_ext = OaHangarExt.new(self)
		hangar_ext.show_behind_parent = true
		hangar_ext.visible = false
		add_child(hangar_ext)
		set_ext = OaSettingsExt.new(self)
		set_ext.show_behind_parent = true
		set_ext.visible = false
		add_child(set_ext)
		net_ext = OaNetExt.new(self)
		net_ext.show_behind_parent = true
		net_ext.visible = false
		add_child(net_ext)
		pil_ext = OaPilotsExt.new(self)
		pil_ext.show_behind_parent = true
		pil_ext.visible = false
		add_child(pil_ext)
		ws_ext = OaWorkshopExt.new(self)
		ws_ext.show_behind_parent = true
		ws_ext.visible = false
		add_child(ws_ext)
		_menu_ext_sync()
		if screen == "warsztat":   # powrót z pokoju malowania (Etap 306)
			_open_workshop.call_deferred()
	edit = LineEdit.new()
	edit.visible = false
	edit.max_length = 15
	edit.text_submitted.connect(_on_edit)
	OaUi.gad_text_edit(edit)   # Etap 226 (R64): GadTextEdit::Input
	add_child(edit)
	if startup and not Engine.has_meta("oa_frontend_started"):
		# konstruktor menu głównego kończy się otwarciem MmLogin(0, 1) (0x409413…0x409433) [kod]
		Engine.set_meta("oa_frontend_started", true)
		OaDogfightExt.cleanup_temp()   # Etap 299: niezachowana mapa z generatora znika przy starcie gry (pkt 14)
		_open_pilots()
	elif screen == "pilots":   # --screen=pilots (test)
		_open_pilots()
	elif screen == "newpilot":
		screen = "pilots"
		_gp().open_newpilot()
	elif screen == "roster":
		screen = "pilots"
		_gp().open_roster(pilot)
	if note != "":
		_toast(note, 6.0)
	if OS.has_environment("OA_PL_TEST"):
		_pl_test.call_deferred()
	if OS.has_environment("OA_TIP_TEST"):
		_tip_test.call_deferred()
	if camp_ext and screen in ["missel", "brief"] and not single and pilot != "":
		_open_campaign_ext.call_deferred(side)   # Etap 300: powrót z misji kampanii — do ekranu „Kampania”
	if OS.has_environment("OA_MENU_SHOT"):   # test Etapu 298: zrzut nowego menu; OA_MENU_STATE=focus:N | about
		(func():
			screen = "main"
			if gp:
				gp.stack.clear()
			var st := OS.get_environment("OA_MENU_STATE")
			if st.begins_with("focus:") and menu_ext:
				menu_ext.focus = int(st.substr(6))
			elif st == "about" and menu_ext:
				menu_ext.about = true
			elif st.begins_with("warsztat"):
				_open_workshop()
				await get_tree().process_frame
				print("WARSZTAT maszyna=%s naklejki=%d model=%s" % [ws_ext._type(), ws_ext.stickers.size(), ws_ext.model != null])
			elif st.begins_with("pil"):
				_open_pilots()
				if st.ends_with(":new"):
					pil_ext._new()
				print("PILEXT piloci=%d wybrany=%s tryb=%s" % [pilots.size(), pil_ext._R_name, pil_ext.mode])
			elif st.begins_with("net"):
				_open_net_ext()
				net_ext.ntab = 1 if st.ends_with(":1") else 0
				print("NETEXT mapy=%d %s" % [net_ext.net_levels.size(), str(net_ext.net_levels)])
				if st.ends_with(":1"):
					await get_tree().create_timer(3.0).timeout
					print("NETEXT serwery=%d" % df_servers.size())
			elif st.begins_with("set"):
				_open_settings_ext()
				set_ext.tab = int(st.substr(4, 1)) if st.length() > 4 else 0
				if st.length() > 6:
					set_ext.ctab = int(st.substr(6, 1))
				print("SETEXT zakładka=%d wiersze=%d" % [set_ext.tab, set_ext._rows().size()])
			elif st.begins_with("hangar"):
				_open_hangar(st.substr(7) if st.length() > 7 else "")
				await get_tree().process_frame
				await get_tree().process_frame
				print("HANGAR maszyna=%s kamuflaże=%d model=%s" % [hangar_ext._type(), hangar_ext.skins.size(), hangar_ext.model != null])
			elif st.begins_with("kamp"):
				_open_campaign_ext("axis" if st.contains(":axis") else "allied")
				if st.ends_with(":3"):
					camp_ext.act("mission", 1)
				if st.contains(":full"):   # Etap 307: pełna odprawa
					camp_ext.act("mission", 1)
					camp_ext.act("fullbrief")
					if st.ends_with(":p2"):   # wybrany odnośnik „farby” (cel główny)
						camp_ext.act("photo", "pickup_paint")
				print("KAMPEXT strona=%s wybrana=%d maks=%d samolot=%s" % [side, camp_ext.sel, camp_ext._max(camp_ext.camp), aircraft])
			elif st.begins_with("dfext"):
				_open_dogfight_ext()
				if st.ends_with(":1"):
					df_ext.tab = 1
				if st.ends_with(":gen"):
					df_ext.tab = 1
					df_ext.kind = 4
					df_ext.seed_value = 4821
					df_ext.act("generate")
					print("DFEXT wygenerowano %s, tymczasowa=%s" % [df_ext.sel_gen, df_ext.maps_meta.get("tymczasowa", "")])
				print("DFEXT mapy=%d wybrana=%s" % [df_ext._levels().size(), df_ext._current()])
			print("MENU_EXT rozmiar=%s/%s widoczne=%s aktywne=%s dziennik=%d (%s) pozycje=%d" % [menu_ext.size if menu_ext else Vector2.ZERO, size, menu_ext.visible if menu_ext else false,
				menu_ext.active if menu_ext else false, menu_ext.log_entries.size() if menu_ext else 0,
				menu_ext.log_source if menu_ext else "", OaMenuExt.ITEMS.size()])
			_fe_shot(OS.get_environment("OA_MENU_SHOT"))).call_deferred()

# Test podpowiedzi menu głównego (Etap 120): OA_TIP_TEST=quit [OA_SHOT=plik.png]
func _tip_test() -> void:
	await get_tree().process_frame
	screen = "main"
	kb_focus = -1
	var errs := 0
	var found := {}
	for y in range(0, 480, 4):
		for x in range(0, 640, 4):
			var v := mask[y * 640 + x] if mask.size() == 640 * 480 else 255
			for k in MM:
				if MM[k][0] == v and not found.has(k):
					found[k] = Vector2(x, y)
	for k in MM:
		if not found.has(k):
			errs += 1
			print("[podp] FAIL brak punktu %d" % k)
			continue
		mouse = found[k]
		tip_time = 0.5
		var t0 := _main_tip()
		tip_time = 1.5
		var t1 := _main_tip()
		var ok := t0 == "" and t1 == T(MM_TIPS[k][0], MM_TIPS[k][1]) and t1 != ""
		errs += 0 if ok else 1
		print("[podp] %s punkt %d (%s): %s" % ["OK  " if ok else "FAIL", k, found[k], t1.replace("\n", " | ")])
	kb_focus = 0
	if _main_tip() != "":
		errs += 1
		print("[podp] FAIL podpowiedź przy klawiaturze")
	kb_focus = -1
	if OS.has_environment("OA_SHOT"):
		mouse = found.get(int(OS.get_environment("OA_TIP_K")) if OS.has_environment("OA_TIP_K") else 0, Vector2(600, 100))
		tip_time = 0.0
		set_process(false)
		tip_time = 1.5
		queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_SHOT"))
		set_process(true)
	print("[podp] wynik: %d błędów" % errs)
	if OS.get_environment("OA_TIP_TEST") == "quit":
		OaDisplay.quit(get_tree(), 1 if errs else 0)

func _pl_test() -> void:
	await get_tree().process_frame
	var keep := pilot
	screen = "pilots"
	var r: Array = await _gp().self_test()
	var fails := 0
	for l in r:
		print("[piloci] ", l)
		if String(l).begins_with("FAIL"):
			fails += 1
	print("[piloci] wynik: %d/%d OK" % [r.size() - fails, r.size()])
	if keep != "" and FileAccess.file_exists("user://Rosters/%s.roster" % keep):
		_select_pilot(keep)
		_save_cfg()
	if OS.get_environment("OA_PL_TEST") == "quit":
		OaDisplay.quit(get_tree(), 1 if fails else 0)   # Etap 117: sprzątanie (kursor, OaUi) jak przy zwykłym wyjściu

func _load_texts() -> void:
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	for p in ["res://converted/texts/loc_%s.json" % language, root.path_join("work/texts/loc_%s.json" % language)]:
		var path: String = ProjectSettings.globalize_path(p) if p.begins_with("res://") else p
		if FileAccess.file_exists(path):
			var t = JSON.parse_string(FileAccess.get_file_as_string(path))
			if t is Dictionary:
				texts = t.get("text", {})
				return

func T(id: int, fallback: String) -> String:
	return String(texts.get(str(id), fallback))

func _save_cfg() -> void:
	var cfg := ConfigFile.new()
	cfg.load(CFG)
	cfg.set_value("gra", "katalog", game_dir)
	cfg.set_value("gra", "jezyk", language)
	cfg.set_value("gra", "pilot", pilot)
	cfg.save(CFG)

# ------------------------------------------------------------------ układ 640×480

# Etap 59: ekran 640×480 dopasowany do okna (OaDisplay.fit_xform — proporcje zachowane, „ostre piksele” — skala
# całkowita); filtr tekstur liniowy przy skali ułamkowej, najbliższy przy całkowitej
func _xform() -> Transform2D:
	return OaDisplay.fit_xform(size)

# tło pasów bocznych (ekrany szersze niż 4:3): kafle tła ekranu powiększone do wypełnienia okna, przyciemnione
var _tile_mod := Color.WHITE
func _draw_backdrop() -> void:
	var fx := _xform()
	var used := Vector2(640, 480) * fx.get_scale().x
	if used.x >= size.x - 1.0 and used.y >= size.y - 1.0:
		return
	if screen == "loading":
		return   # Etap 279: pasy — OaSideFill (scripts/side_fill.gd) [rozszerzenie]
	var s: float = maxf(size.x / 640.0, size.y / 480.0)
	draw_set_transform_matrix(Transform2D(0.0, Vector2(s, s), 0.0, (size - Vector2(640, 480) * s) * 0.5))
	_tile_mod = Color(0.22, 0.22, 0.26)
	_bg12(FE + "MainMenu/mainmenu")
	_tile_mod = Color.WHITE
	# ciemne przejście przy krawędziach obrazu 4:3
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var o := fx.origin
	var g := 24.0
	if o.x > 0.0:
		draw_polygon(PackedVector2Array([Vector2(o.x - g, 0), Vector2(o.x, 0), Vector2(o.x, size.y), Vector2(o.x - g, size.y)]),
			PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.85), Color(0, 0, 0, 0.85), Color(0, 0, 0, 0)]))
		var r := o.x + used.x
		draw_polygon(PackedVector2Array([Vector2(r, 0), Vector2(r + g, 0), Vector2(r + g, size.y), Vector2(r, size.y)]),
			PackedColorArray([Color(0, 0, 0, 0.85), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.85)]))

var _cheat_screen := ""

func _process(_d: float) -> void:
	queue_redraw()
	_menu_ext_sync()
	# obiekt ekranu wyboru misji żyje od wejścia do wyjścia do menu (kody znikają z nim — RemoveCheat 0x4015e5,
	# postęp czytany z profilu przy tworzeniu) [kod]
	var cs := "m" if screen in ["missel", "brief", "loading"] else ""
	if cs != _cheat_screen:
		if _cheat_screen != "" and cs == "" and (cheat_all_aircraft or not cheat_buf.is_empty()):
			cheat.clear()
			if cheat_all_aircraft or progress != _progress_saved():
				cheat_all_aircraft = false
				var keep_side := side
				var keep_sel := selected
				_select_pilot(pilot)
				side = keep_side
				selected = mini(keep_sel, _max_sel())
				_pick_default_aircraft()
		_cheat_screen = cs
	_link_hl_step(_d)
	if screen == "dogfight" or screen == "mmmulti" or screen == "netext":
		_df_net_poll(_d)
	tip_time = tip_time + _d if screen == "main" else 0.0
	# dźwięki menu (Dogfighter.exe 0x4052f0: Sound\Frontend — 0 over, 1 selecting, 2 button_down, 3 selecting,
	# 4 hidden; odtwarzanie 0x405430 — Play2D) [kod]. Etap 96: 0x405430 wołają tylko ekran wyboru misji (obsługa
	# zdarzeń 0x4016f0, przełączenie strony 0x402130) i okno 0x404c10 („hidden”); menu główne (0x409560) i okna
	# AfEngine nie grają nic, a ruch myszy (zdarzenia 7/8 → 0x4019d5) nie daje dźwięku. Do Etapu 95 port grał
	# „over” przy najechaniu i dźwięk przy każdym kliknięciu / Enter (dawny wniosek) — usunięte, zob. _missel_sound.
	last_hover = hover
	# muzyka: menu główne — „cd_play 2” (ekran 0x409560), wybór misji i odprawa — „cd_play 4” (0x402000) [kod wywołań]
	if screen == "credits":
		_credits_update(_d)
		OaSound.music(get_tree(), 3)   # „cd_play 3” (0x4159fe) [kod]
	elif screen in ["missel", "brief", "loading"]:
		OaSound.music(get_tree(), 4)
	else:
		OaSound.music(get_tree(), 2)

var snd: OaSound
var last_hover := -1

# Podpowiedzi menu głównego (Etap 120): każdy punkt aktywny dostaje tekst (0x4083b0 w konstruktorze 0x408e49…0x4093ee):
# wyjście 780, kampania 782, gra wieloosobowa 781, pilot 784, opcje 783, malowanie 786, edytor domu 785, autorzy 787
# (teksty zapasowe z Dogfighter.exe). Pokazywana po 1 s bez zdarzenia wejścia, gdy nie ma aktywnego okna AfWindow
# (0x409950: licznik += dt przy GetActiveWindow() == 0; 0x40979a: licznik > +0x4ac = 1.0) nad punktem pod kursorem
# (0x409c60 → 0x423b30) [kod]; rysowanie — OaUi.af_tooltip. Warunek NfMain +0x6a8 (IsMouseCursorVisible) w menu
# zawsze spełniony — ShowMouseCursor przy wejściu w menu (0x409618), HideMouseCursor przy wyjściu (0x4096ec) [kod].
const MM_TIPS := {0: [780, "Log on as other pilot\nor quit"], 1: [782, "Play a mission campaign"],
	2: [781, "Start/Join a multiplayer game"], 3: [784, "View the record of your pilot"], 4: [783, "Options and settings"],
	5: [786, "Paint your own stickers"], 6: [785, "Redecorate the Airfix villa"], 7: [787, "Cast & Crew"]}
var tip_time := 0.0

func _main_tip() -> String:
	if screen != "main" or tip_time <= 1.0 or kb_focus >= 0 or mask.size() != 640 * 480:
		return ""
	if mouse.x < 0 or mouse.x >= 640 or mouse.y < 0 or mouse.y >= 480:
		return ""
	var v := mask[int(mouse.y) * 640 + int(mouse.x)]
	for k in MM:
		if MM[k][0] == v:
			return T(MM_TIPS[k][0], MM_TIPS[k][1])
	return ""

func _fe_sound(name: String) -> void:
	if snd:
		snd.play2d("Sound\\Frontend\\" + name)

func _open_mmoptions() -> void:
	if mmopt == null:
		mmopt = preload("res://scripts/gui_options.gd").new(self)
	mmopt.reset()
	screen = "mmoptions"
	if OS.has_environment("OA_OPT_TAB"):
		mmopt.tab = int(OS.get_environment("OA_OPT_TAB"))
	if OS.has_environment("OA_OPT_TEST"):
		_opt_test.call_deferred()

func _opt_test() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var saved_b: Dictionary = Controls.binds.duplicate()
	var saved_v: Dictionary = Controls.vars.duplicate()
	var r: Array = await mmopt.self_test()
	var fails := 0
	for l in r:
		print("[mmopt] ", l)
		if String(l).begins_with("FAIL"):
			fails += 1
	print("[mmopt] wynik: %d/%d OK" % [r.size() - fails, r.size()])
	Controls.binds = saved_b
	Controls.vars = saved_v
	Controls.set_bind("", "")
	if OS.get_environment("OA_OPT_TEST") == "quit":
		OaDisplay.quit(get_tree(), 1 if fails else 0)   # Etap 117: sprzątanie (kursor, OaUi) jak przy zwykłym wyjściu

func _mmopt_result(r: String) -> void:
	match r:
		"close": screen = "main"
		"port": screen = "options"

# Tab w oknach pilotów przechwytywany przed nawigacją fokusu Godota (ukryte pole nazwy)
const MENU_EXT_SCREENS := ["main", "pilots", "options", "video", "ctl", "message", "dogfight", "mmoptions", "mmmulti"]
func _menu_ext_sync() -> void:
	if menu_ext == null:
		return
	menu_ext.visible = screen in MENU_EXT_SCREENS
	menu_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "main" else Control.MOUSE_FILTER_IGNORE
	menu_ext.active = screen == "main"
	if df_ext:
		df_ext.visible = screen == "dfext"
		df_ext.active = screen == "dfext"
		df_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "dfext" else Control.MOUSE_FILTER_IGNORE
	if camp_ext:
		if screen == "missel" and kamp_from_ext:   # powrót z oryginalnej odprawy — do ekranu „Kampania”
			screen = "kampext"
		if screen != "brief" and screen != "missel":
			kamp_from_ext = false
		camp_ext.visible = screen == "kampext"
		camp_ext.active = screen == "kampext"
		camp_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "kampext" else Control.MOUSE_FILTER_IGNORE
	if hangar_ext:
		hangar_ext.visible = screen == "hangar"
		hangar_ext.active = screen == "hangar"
		hangar_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "hangar" else Control.MOUSE_FILTER_IGNORE
	if set_ext:
		set_ext.visible = screen == "setext"
		set_ext.active = screen == "setext"
		set_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "setext" else Control.MOUSE_FILTER_IGNORE
	if net_ext:
		net_ext.visible = screen == "netext"
		net_ext.active = screen == "netext"
		net_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "netext" else Control.MOUSE_FILTER_IGNORE
	if pil_ext:
		pil_ext.visible = screen == "pilext"
		pil_ext.active = screen == "pilext"
		pil_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "pilext" else Control.MOUSE_FILTER_IGNORE
	if ws_ext:
		ws_ext.visible = screen == "warsztat"
		ws_ext.active = screen == "warsztat"
		ws_ext.mouse_filter = Control.MOUSE_FILTER_STOP if screen == "warsztat" else Control.MOUSE_FILTER_IGNORE

# Etap 306 (E10): ekran „Warsztat” [rozszerzenie]
func _open_workshop() -> void:
	if ws_ext == null:
		_activate_main(5)
		return
	screen = "warsztat"
	ws_ext.open()
	_menu_ext_sync()

# Etap 304 (E10): ekran „Gra sieciowa” [rozszerzenie]
func _open_net_ext() -> void:
	if net_ext == null:
		_activate_main(2)
		return
	df_levels.clear()
	df_levels.assign(OaHouseLevel.all_levels())
	df_servers.clear()
	screen = "netext"
	net_ext.open()
	_menu_ext_sync()

# Etap 302 (E10): ekran „Ustawienia” [rozszerzenie]
func _open_settings_ext() -> void:
	if set_ext == null:
		_open_mmoptions()
		return
	screen = "setext"
	set_ext.open()
	_menu_ext_sync()

# Etap 301 (E10): ekran „Hangar” — przegląd maszyn [rozszerzenie]
func _open_hangar(t := "") -> void:
	if hangar_ext == null:
		return
	screen = "hangar"
	hangar_ext.open(t)
	_menu_ext_sync()

# Etap 300 (E10): nowy ekran „Kampania” [rozszerzenie]
func _open_campaign_ext(sd := "") -> void:
	if pilot == "":
		_open_pilots()
		return
	single = false
	if sd != "":
		side = sd
	screen = "kampext"
	camp_ext.open(side)
	_pick_default_aircraft()
	_menu_ext_sync()

# Etap 299 (E10): nowy ekran „Pojedynek” z menu Rozszerzonego (pojedynek z botami bez sieci) [rozszerzenie]
func _open_dogfight_ext() -> void:
	if df_ext == null:
		_open_dogfight()
		return
	df_levels.clear()
	df_levels.assign(OaHouseLevel.all_levels())
	df["net"] = 0
	df_from_mm = false
	screen = "dfext"
	df_ext.open()
	_menu_ext_sync()

func _input(e: InputEvent) -> void:
	# Etap 223: przycisk joysticka przy wierszu czekającym na klawisz w oknie Opcje (0x40d4a7) [kod]
	if screen == "setext" and set_ext and e is InputEventJoypadButton and e.pressed and set_ext.joy(e.button_index):
		get_viewport().set_input_as_handled()
		return
	if screen == "mmoptions" and mmopt and e is InputEventJoypadButton and e.pressed and mmopt.joy(e.button_index):
		get_viewport().set_input_as_handled()
		return
	if screen == "pilots" and gp and e is InputEventKey and e.pressed and e.keycode == KEY_TAB:
		gp.key(e)
		get_viewport().set_input_as_handled()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouse or e is InputEventKey:
		tip_time = 0.0   # 0x409751: zdarzenie zeruje licznik podpowiedzi
	# Etap 299: nowe ekrany są rysowane pod frontendem (show_behind_parent), więc mysz może trafić najpierw tutaj —
	# przekazanie do aktywnego ekranu Rozszerzonego (bez tego pierwsze kliknięcie po zamknięciu okna ginęło)
	if e is InputEventMouse:
		var target: Control = menu_ext if screen == "main" and menu_ext and menu_ext.visible else (df_ext if screen == "dfext" and df_ext else (camp_ext if screen == "kampext" and camp_ext else (hangar_ext if screen == "hangar" and hangar_ext else (set_ext if screen == "setext" and set_ext else (net_ext if screen == "netext" and net_ext else (pil_ext if screen == "pilext" and pil_ext else (ws_ext if screen == "warsztat" and ws_ext else null)))))))
		if target:
			if OS.has_environment("OA_MENU_LOG"):
				print("FRONTEND przekazuje %s → %s" % [e.get_class(), target.name])
			target._gui_input(e)
			accept_event()
			return
	if screen == "pilots" and gp and e is InputEventMouseMotion:
		gp.motion(_xform().affine_inverse() * e.position)
	if screen == "pilots" and gp and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = _xform().affine_inverse() * e.position
		_gp_result(gp.click(mouse, e.pressed))
		return
	if screen == "mmmulti" and mmmulti and e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = _xform().affine_inverse() * e.position
		_mmmulti_result(mmmulti.click(mouse, e.pressed))
		return
	if screen == "mmoptions" and mmopt and e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = _xform().affine_inverse() * e.position
		_mmopt_result(mmopt.click(mouse, false))
		return
	if e is InputEventMouseMotion:
		mouse = _xform().affine_inverse() * e.position
		kb_focus = -1
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		mouse = _xform().affine_inverse() * e.position
		if screen == "credits":   # LPM nie zamyka napisów (Etap 226, R68) [kod]
			return
		if screen == "mmoptions" and mmopt:
			_mmopt_result(mmopt.click(mouse, true))
			return
		_click()
	elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if screen == "mmoptions" and mmopt:   # kółko nad suwakiem (GadHorizDragbar, zdarzenie 9) [kod]
			mmopt.wheel(_xform().affine_inverse() * e.position, e.button_index == MOUSE_BUTTON_WHEEL_UP)
		elif screen == "missel":
			_move_sel(-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)
		elif screen == "pilots" and gp:
			gp.wheel(_xform().affine_inverse() * e.position, -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1)

static func _in_poly(p: Vector2, poly: Array) -> bool:
	return Geometry2D.is_point_in_polygon(p, PackedVector2Array(poly))

# ------------------------------------------------------------------ rysowanie

func _draw() -> void:
	var ext_bg := (menu_ext != null and menu_ext.visible) or screen in ["dfext", "kampext", "hangar", "setext", "netext", "pilext", "warsztat"]
	if not ext_bg:
		draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	elif not screen in ["main", "dfext", "kampext", "hangar", "setext", "netext", "pilext", "warsztat"]:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.45))   # okno nad nowym menu — przyciemnienie tła
	texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
	if not ext_bg:
		_draw_backdrop()
	if screen == "loading" and menu_ext != null:   # Etap 312 (E10): ekran ładowania Rozszerzonego [rozszerzenie]
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		OaLoadingExt.draw(get_canvas_item(), size, loading_idx, (load_lo + (load_hi - load_lo) * 0.01 * load_pos) / 100.0,
			OaLoadingExt.title(), language != "English")
		return
	OaUi.base_xform = _xform()
	draw_set_transform_matrix(_xform())
	match screen:
		"main", "pilots", "options", "video", "ctl", "message", "dogfight", "mmoptions", "mmmulti":
			if not ext_bg:
				_draw_main()
		"missel": _draw_missel()
		"brief": _draw_brief()
		"loading": _draw_loading()
		"credits": _draw_credits()
	if screen == "missel" or screen == "brief":
		_link_hl(screen == "brief")
	draw_set_transform_matrix(_xform())
	match screen:
		"pilots": _gp().draw()
		"options": _draw_options()
		"mmoptions":
			if mmopt == null:
				mmopt = preload("res://scripts/gui_options.gd").new(self)
			mmopt.draw()
		"video": _draw_video()
		"ctl": _draw_ctl()
		"dogfight": _draw_dogfight()
		"mmmulti":
			if mmmulti:
				mmmulti.draw()
	if message != "" and Time.get_ticks_msec() / 1000.0 < message_until:
		_window(Rect2(108, 370, 400, 56))
		var f := OaUi.font(UI_FONT)
		var lines := f.wrap_text(message, 380)
		var y := 404.0
		for l in lines:
			f.draw_line(self, Vector2(130, y), l, Vector2(1, 0), Color(1, 0.85, 0.5))
			y += f.height
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	OaUi.base_xform = Transform2D.IDENTITY

func _tile(x: float, y: float, name: String) -> void:
	var t := OaUi.tex(name)
	if t:
		draw_texture(t, Vector2(x, y), _tile_mod)

# FUN_00404fe0: 12 kafli — kolumny 0/256/512, wiersze 256/128/64/32
func _bg12(prefix: String) -> void:
	var i := 1
	var y := 0.0
	for h in [256, 128, 64, 32]:
		for x in [0, 256, 512]:
			_tile(x, y, prefix + str(i))
			i += 1
		y += h

func _draw_main() -> void:
	_bg12(FE + "MainMenu/mainmenu")
	hover = -1
	if screen == "main":
		if kb_focus >= 0:
			hover = MM_ORDER[kb_focus]
		elif mouse.x >= 0 and mouse.x < 640 and mouse.y >= 0 and mouse.y < 480 and mask.size() == 640 * 480:
			var v := mask[int(mouse.y) * 640 + int(mouse.x)]
			for k in MM:
				if MM[k][0] == v:
					hover = k
	if hover >= 0:
		for h in MM[hover][1]:
			_tile(h[1], h[2], FE + "MainMenu/" + h[0])
	# GadText „¤3(v%s)” ze zmienną konsoli version („set version "1.20"” w Dogfighter.exe) w (2, 2) menu głównego
	# (0x409628…0x409681) [kod]; widoczny na zrzucie z oryginału (Etap 87). Port nie pokazuje już własnego wiersza
	# z nazwą pilota u dołu ekranu (nie ma go w oryginale).
	OaUi.font("typewriter").draw_line(self, Vector2(2, 2), "(v%s)" % Controls.get_var("version", "1.20"), Vector2(1, 0),
		OaUi.cc_text_color("3"))
	if screen == "main":   # Etap 284 (E6): skróty trybów Rozszerzonej [rozszerzenie]
		OaUi.font("typewriter").draw_line(self, Vector2(2, 466), "S - misja pojedyncza    B - pojedynek z botami    G - misja z generatora", Vector2(1, 0),
			OaUi.cc_text_color("3"))
	var tip := _main_tip()
	if tip != "":
		OaUi.af_tooltip(self, mouse, tip)

func _draw_missel() -> void:
	# kafle 01…16; kafel (64, 0): mission_sel_17 dla aliantów (strona Osi — mission_sel_02)
	var i := 1
	var y := 0.0
	for h in [256, 128, 64, 32]:
		var x := 0.0
		for w in [64, 256, 256, 64]:
			var n := i
			if i == 2 and side == "allied":
				n = 17
			_tile(x, y, FE + "MissionSelection/mission_sel_%02d" % n)
			x += w
			i += 1
		y += h
	# strona 2: kafle paper2_1…6_s (pola +0xa4…+0xb8 z konstruktora 0x4012bd) w x 293 / 549, y 0 / 256 / 384,
	# rysowane zaraz po tle (0x402bf8…0x402cb7) [kod]
	_page_sync()
	if page > 0:
		_paper2(293, "MissionSelection/paper2_%d_s")
	hover = _sel_hover()
	match hover:
		0: _tile(23, 409, FE + "MissionSelection/back_hilight_s")
		1: _tile(567, 416, FE + "MissionSelection/OK_hilight_s")
		2: _tile(64, 0, FE + "MissionSelection/book_hilight_" + ("axis" if side == "allied" else "allies"))
	if hover >= 1000:
		var r := hover - 1000
		_tile(ROW_X[r], ROW_Y[r], FE + "MissionSelection/row%02d" % (r + 1))
	var f := OaUi.font("typewriter_small")
	for r in 10:
		var n := r + 1
		var st := _state(n)
		# Etap 164 [pomiar, zrzut z Wine — pilot precell, wybrana misja 2]: tekst wszystkich wierszy czarny (także
		# niedostępnych i wybranego, bez pogrubienia); znacznik ¤ przy ukończonych czarny, przy wybranej — czerwony
		# (także gdy nieukończona). Wcześniej port: wybrana czerwona i pogrubiona, niedostępne przyciemnione.
		var p := Vector2(189 - r, 253 + 13.2 * r)
		var ab := Vector2(0.75, 0.03)
		var txt := "Mission %d" % n
		f.draw_line(self, p, txt, ab, Color.BLACK)
		if n == selected or st == "ukończona":
			# kolumna znaczników jak na zrzucie (≈ 55 px od początku wiersza, także dla „Mission 10”) [pomiar]
			f.draw_line(self, p + Vector2(55, 55 * ab.y), "¤", ab, Color(1, 0.247, 0.247) if n == selected else Color.BLACK)
	if single:   # Etap 284 (E6): napis trybu [rozszerzenie]
		f.draw_line(self, Vector2(180, 228), "Misja pojedyncza", Vector2(0.75, 0.03), Color(0.6, 0.05, 0.05))
	var b := briefing(side, selected)
	_page_sync()
	links.clear()
	if page > 0:
		# strona 2 (0x403627 / 0x4036f2) [kod]: tylko OUT2 w (351, 98), skala (1, 0.03), szerokość 210; NAME i OUTL
		# mają stronę 0 — węzły odnośników z innej strony nie są rysowane ani trafiane (0x404dda)
		_rich(f, Vector2(351, 98), String(b.get("OUT2", "")), 210, Vector2(1, 0.03), Color(0.1, 0.08, 0.05))
		return
	# <br> w tytule (np. allied2.brf „Niebezpieczne<br>ziemie”) = nowy wiersz — zrzut z Wine [pomiar]
	var title := String(b.get("NAME", "")).replace("<br>", "\n")
	var ab_t := Vector2(1.5, 0.2)
	var end := f.draw_text(self, Vector2(373, 108), title, 210, ab_t, Color.BLACK)
	var h := end.y - 108.0
	# OUTL z odnośnikiem next_page (allied6/8, axis4/7/8/10) — odnośnik klikalny, reszta znaczników bez zmian [kod]
	_rich(f, Vector2(371 - (h * 0.1 - 2.4), 108 + h), String(b.get("OUTL", "")), 210, Vector2(0.9908, 0.1356), Color(0.1, 0.08, 0.05))

func _draw_brief() -> void:
	var i := 1
	var y := 0.0
	for h in [256, 224]:
		for x in [0, 256, 512]:
			_tile(x, y, FE + "MissionBriefing/mission_brief_%02d" % i)
			i += 1
		y += h
	# strona 2: kafle paper2_1…6_b (pola +0x8c…+0xa0, 0x401298) w x 34 / 290, y 0 / 256 / 384 (0x40379b…0x40386e)
	# [kod]; paper2_5_b / paper2_6_b są w katalogach językowych
	_page_sync()
	if page > 0:
		_paper2(34, "MissionBriefing/paper2_%d_b")
	hover = _brief_hover()
	match hover:
		0: _tile(78, 416, FE + "MissionBriefing/back_hilight_b")
		1: _tile(460, 416, FE + "MissionBriefing/ok_hilight_b")
		3:
			_tile(217, 416, FE + "MissionBriefing/change_hilight_1")
			_tile(345, 416, FE + "MissionBriefing/change_hilight_2")
	var f := OaUi.font("typewriter_small")
	var b := briefing(side, selected)
	links.clear()
	if page > 0:
		# strona 2 (0x4041c0) [kod]: TXT2 w (96, 102), skala (1, 0.04), szerokość 220
		_rich(f, Vector2(96, 102), String(b.get("TXT2", "")), 220, Vector2(1, 0.04))
	else:
		var end := f.draw_text(self, Vector2(89, 112), String(b.get("NAME", "")).replace("<br>", "\n"), 220, Vector2(1.5, 0.0075), Color.BLACK)
		var h := end.y - 112.0
		_rich(f, Vector2(89, 121 + h), String(b.get("TEXT", "")), 220, Vector2(1, 0.01))
	# PRIM / SCND — węzły ze stroną −1 (wszystkie strony) [kod]
	_rich(f, Vector2(343, 232), String(b.get("PRIM", "")), 220, Vector2(1, 0.02))
	_rich(f, Vector2(343, 301), String(b.get("SCND", "")), 220, Vector2(1, 0.02))
	f.draw_line(self, Vector2(342, 372), _ac_name(aircraft), Vector2(1, 0.02), Color.BLACK)
	# zdjęcie (Etap 254) [kod]: wybrany odnośnik `+0x4f4` rysowany w (350, 65) (0x403a9a…0x403ac9); przy wejściu
	# `+0x4f4` = 0 — pierwszy odnośnik, gdy tekst ma odnośniki obrazków (`+0x5e0` > 0), inaczej −1 (0x40229b…0x4022ab);
	# zmienia go tylko kliknięcie w odnośnik obrazka (0x401c9a…0x401cbc), nie najechanie — najechanie (`+0x4fc`,
	# pulsowanie `+0x508`) rysuje tylko podświetlenie odnośnika (0x403acc…). Zrzut z Wine (Etap 165): pierwszy
	# odnośnik bez kursora nad tekstem [pomiar]. Wcześniej port: odnośnik pod kursorem.
	var shown := photo_link
	if shown == "":
		for l in links:
			if not _is_page_link(l[1]):
				shown = l[1]
				break
	if _is_page_link(shown):
		shown = ""
	if shown != "":
		var t := OaUi.tex(FE + "MissionBriefing/" + shown)
		if t:
			draw_texture(t, Vector2(350, 65))

# Tekst z odnośnikami: <br> — nowy wiersz, <img 'nazwa'>słowa</img> — słowa odnośnika (kolor czerwony),
# obrazek pokazywany po najechaniu; `next_page` / `prev_page` — odnośniki stronicowania (Etap 222).

# Krok podświetlenia (0x401f80, przed rysowaniem): `+0x508` > 0 maleje o t·2.5e-6 do 0 (0x401fff…0x402035),
# `+0x50c` rośnie o t·8e-6 (0x40203f…0x402051); t — takty zegara [kod]. W Wine: wygaszanie 25 / s, faza 80 rad / s.
func _link_hl_step(d: float) -> void:
	if screen != _hl_screen:
		_hl_screen = screen
		hl_idx = -1      # wejście na ekran (0x402271 / 0x4024cb) [kod]
		hl_a = -1.0
	if screen != "missel" and screen != "brief" or hl_freeze:
		return
	var t := d * HL_QPF
	if hl_a > 0.0:
		hl_a -= t * 2.5e-6
		if hl_a < 0.0:
			hl_a = 0.0
	hl_ph += t * 8e-6

# Najechanie i rysowanie (wybór misji 0x402cc2…0x402d52 i 0x402f83…; odprawa 0x403879…0x403913 i 0x403acc…) [kod]:
# trafiony odnośnik (pierwszy na liście, z bieżącej strony) → `+0x4fc`; gdy inny niż poprzednio trafiony — faza 0;
# jasność = (1 − cos faza)·0.2. W odprawie tylko przy jasności < 0.3 (0x4038a3), więc szczyty pulsu są przycięte.
# Zejście z odnośnika nie zmienia `+0x4fc` — jasność tylko gaśnie. Rysunek przy `+0x508` > 0 i bez aktywnego okna
# (NfMain::GetActiveWindow, 0x403af6): dolna krawędź wielokąta odnośnika (punkty 0 i 3 — 0x4045e4…, 0x40475a…)
# wydłużona o 1 px w obie strony, normalna długości 2.75; trójkąty (p0, p3, p0 − n) i (p0, p3 + n, p3), wierzchołki
# na krawędzi koloru (1, 1, 0.812, (a − a⁶)·1.43), zewnętrzne (0, 0, 0, 0), mieszanie tryb 3 (alfa) [kod].
func _link_hl(brief: bool) -> void:
	var slot := 1 if brief else 0
	var cur := -1
	for i in links.size():
		if _in_poly(mouse, links[i][0]):
			cur = i
			break
	var prev: int = hl_prev[slot]
	hl_prev[slot] = cur
	if cur >= 0 and (not brief or hl_a < 0.3) and not hl_freeze:
		hl_idx = cur
		if cur != prev:
			hl_ph = 0.0
		hl_a = (1.0 - cos(hl_ph)) * 0.2
	if hl_idx < 0 or hl_idx >= links.size() or hl_a <= 0.0:
		return
	if message != "" and Time.get_ticks_msec() / 1000.0 < message_until:
		return           # aktywne okno [kod: GetActiveWindow]; w porcie jedyne okno na tych ekranach to komunikat
	var poly: Array = links[hl_idx][0]
	var p0: Vector2 = poly[3] + Vector2(-1, 0)
	var p3: Vector2 = poly[2] + Vector2(1, 0)
	var e := p0.y - p3.y
	var dx := p3.x - p0.x
	var l2 := e * e + dx * dx
	var n := Vector2(e, dx) * 2.75
	if l2 != 1.0:
		n = Vector2(e, dx) * (2.75 / sqrt(l2))
	var a := hl_a
	var c := Color(1, 1, 0.8117, (a - pow(a, 6)) * 1.43)
	var z := Color(0, 0, 0, 0)
	draw_polygon(PackedVector2Array([p0, p3, p0 - n]), PackedColorArray([c, c, z]))
	draw_polygon(PackedVector2Array([p0, p3 + n, p3]), PackedColorArray([c, z, c]))

static func _is_page_link(n: String) -> bool:
	return n == "next_page" or n == "prev_page"

func _page_sync() -> void:
	var k := "%s|%s|%d" % [screen, side, selected]
	if k != _page_key:
		_page_key = k
		page = 0
		photo_link = ""   # wejście: `+0x4f4` od nowa (0x402271…0x4022ab) [kod]

func _paper2(x0: float, fmt: String) -> void:
	var k := 1
	for y in [0, 256, 384]:
		for x in [x0, x0 + 256]:
			_tile(x, y, FE + fmt % k)
			k += 1

# Klik w odnośnik stronicowania z ostatniego rysowania (0x401b34…0x401b8e) [kod]; true — strona zmieniona.
func _page_click() -> bool:
	for l in links:
		if _in_poly(mouse, l[0]):
			if _is_page_link(l[1]):
				page = clampi(page + (1 if l[1] == "next_page" else -1), 0, 1)
				# oryginał: `+0x4fc` := kliknięty odnośnik (0x401ba0) — leży na poprzedniej stronie, a jego jasność
				# po zejściu kursora gaśnie w ok. 16 ms; port trzyma odnośniki tylko bieżącej strony, więc −1 [uproszczenie]
				hl_idx = -1
			else:
				photo_link = l[1]   # klik w odnośnik obrazka → `+0x4f4` (0x401cbc) [kod]
				hl_a = 1.0          # błysk: `+0x508` := 1 (0x401cb2) [kod]
			return true
	return false

func _rich(f, p: Vector2, s: String, w: float, ab: Vector2, col := Color.BLACK) -> void:
	# Etap 166: układ z FUN_00404510 (`layout_rich`, znak po znaku; odnośnik łamany tylko w całości) [kod].
	# Etap 222: odnośniki next_page / prev_page zostają (układ jak każdy odnośnik, pola +0xdc / +0xd8 — 0x4045df…
	# 0x40467f) [kod]; opis misji (OUTL / OUT2) ma tylko odnośniki stronicowania [dane].
	var down: Vector2 = Vector2(-ab.y, ab.x) * f.string_height("Mj")
	var q := p
	for line in f.layout_rich(s, w):
		var x := 0.0
		var run_link := ""
		var run_x := 0.0
		var k := 0
		while k <= line.size():
			var e = line[k] if k < line.size() else ["", ""]
			# odcinek odnośnika: od pierwszego do ostatniego znaku (także spacje wewnątrz) — prostokąt z położenia
			# pióra przy <img> i </img> (0x40475a…, 0x4045d1…) [kod]; podkreślenie ≈ (115, 115, 190), 2 px pod linią
			# pisma — zrzut odprawy z Wine (Etap 165) [pomiar]
			if e[1] != run_link:
				if run_link != "":
					var o0 := q + ab * run_x
					var o1 := q + ab * x
					draw_line(o0 + down * 0.92, o1 + down * 0.92, Color(0.45, 0.45, 0.75), 2.0)
					links.append([[o0, o1, o1 + down, o0 + down], run_link])
				run_link = e[1]
				run_x = x
			if k < line.size():
				f.draw_line(self, q + ab * x, e[0], ab, col)
				x += f.char_w(f.codes(e[0])[0])
			k += 1
		q += down

# ------------------------------------------------------------------ okna (Graphics/Frontend/Window)
# Okna własne portu (ustawienia, obraz, pojedynek, komunikat) [projekt własny] rysowane jak AfWindow styl 1 z kodu
# (OaUi.af_window, Etap 78): r.position — lewy górny róg ramki, r.size — obszar okna; przyciski — GadTextButton
# (OaUi.af_button), wciśnięty przy przytrzymanym LPM nad przyciskiem (Etap 86, audyt R4).

func _window(r: Rect2, title := "") -> void:
	OaUi.af_window(self, r.position, r.size.x, r.size.y, 1, title)

func _button(r: Rect2, label: String, hot: bool) -> void:
	OaUi.af_button(self, r.position, r.size.x, label, hot and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

# Okna pilotów (MmLogin, MmNewPilot, MmPilotRoster, pytania) — scripts/gui_pilots.gd (Etap 86); tu zostają opis
# pilota i zdjęcia.
var pilot_buttons := {}

# Opis pilota (Dogfighter.exe 0x40f384…0x40fd22, okno „Lista pilotów”) [kod]: sprintf wzoru 0x442784
#   "¤3%s: ¤5%s\n¤3%s: ¤4%s ¤3(¤4%d¤3%s)\n\n¤3%s: ¤4%d\n…" z: 166 Pseudonim — NAME; 425 Ranga — ranga
#   (SCOR punkty 426); 427 ACKI, 428 GUKI, 429 WUKI, 430 DEAT; 431 PKIL, 432 PDEA (bloki profilu, 0 gdy brak).
# Ranga: tablica par (tekst 434 + k, próg) — pierwsza para z SCOR < próg, za ostatnim progiem 455; brak tekstu — 433.
# Kody ¤N (0xa4 + znak) przełączają kolor; Cc.dll pomija je przy liczeniu szerokości (0x1003f096), paleta
# z GtFont::Print (Etap 112, OaUi.CC_TEXT) [kod; audyt Etap 221 — dawne „przyjęte” nieaktualne].
const RANK_THRESHOLDS := [-150000, -100000, -50000, -20000, -15000, -10000, -5000, -1000, 1000, 2500, 5000, 10000,
	20000, 40000, 65000, 105000, 135000, 200000, 270000, 350000, 425000, 550000]

static func rank_text_id(score: int) -> int:
	for k in RANK_THRESHOLDS.size():
		if score < RANK_THRESHOLDS[k]:
			return 434 + k
	return 434 + RANK_THRESHOLDS.size() - 1

# Pole opisu pilota: GadTextbox z +0x98 = 0 (0x40f4f3) — bez zawijania wierszy [kod]; wiersz dłuższy od pola jest
# obcięty na krawędzi (zrzut z oryginału, Etap 87) [pomiar: obcinamy całe znaki], krok wiersza = wysokość czcionki
# + 1 (11 px typewriter, zrzut) [pomiar]. wrap = true — zawijanie po słowach (pole medalu, +0x98 = 1).
func _draw_wrapped(f, box: Rect2, lines: Array, step: float, wrap := false) -> void:
	step = float(f.height + 1) if not wrap else step
	var re := RegEx.new()
	re.compile("\\S+| +")
	var y := box.position.y
	for l in lines:
		var toks := []   # [tekst, kolor]
		for seg in l:
			for m in re.search_all(String(seg[0])):
				toks.append([m.get_string(), seg[1]])
		var x := 0.0
		for t in toks:
			var sp: bool = String(t[0]).begins_with(" ")
			var ww: float = f.width(t[0])
			if sp:
				x += ww
				continue
			if wrap and x > 0.0 and x + ww > box.size.x:
				y += step
				x = 0.0
			if y + f.height > box.end.y:
				return
			var txt: String = t[0]
			if not wrap and x + ww > box.size.x:
				while txt != "" and x + f.width(txt) > box.size.x:
					txt = txt.left(-1)
			f.draw_line(self, Vector2(box.position.x + x, y), txt, Vector2(1, 0), t[1])
			x += ww
		y += step

func pilot_info_lines(R) -> Array:
	var c3 := OaUi.cc_text_color("3")   # ¤3 — etykiety [pomiar, Etap 87]
	var c4 := OaUi.cc_text_color("4")   # ¤4 — wartości [pomiar]
	var c5 := OaUi.cc_text_color("5")   # ¤5 — pseudonim [pomiar]
	var sc: int = R.get_int("SCOR")
	var L := func(id: int, fb: String, v) -> Array:
		return [[T(id, fb) + ": ", c3], [str(v), c4]]
	return [
		[[T(166, "Callsign") + ": ", c3], [R.get_string("NAME", pilots[pilot_i]), c5]],
		[[T(425, "Rank") + ": ", c3], [T(rank_text_id(sc), "Unknown") + " ", c4], ["(", c3], [str(sc), c4], [T(426, "pts") + ")", c3]],
		[],
		L.call(427, "Dogfights won", R.get_int("ACKI")),
		L.call(428, "Ground units destroyed", R.get_int("GUKI")),
		L.call(429, "Water units sunk", R.get_int("WUKI")),
		L.call(430, "Crashes", R.get_int("DEAT")),
		[],
		L.call(431, "Multiplayer dogfights won", R.get_int("PKIL")),
		L.call(432, "Multiplayer crashes", R.get_int("PDEA")),
	]

var _photos := {}
func _photo(name: String) -> Texture2D:
	if _photos.has(name):
		return _photos[name]
	var img := Image.new()
	var t: Texture2D = null
	var data := OaUi.read("User/Save/Photos/%s.tga" % name)
	if not data.is_empty() and img.load_tga_from_buffer(data) == OK:
		t = ImageTexture.create_from_image(img)
	_photos[name] = t
	return t

# Opcje — okno jak MmOptions (78,36 460×360): katalog gry, język, sterowanie (zakładki oryginału: grafika,
# dźwięk, klawisze — tu tylko to, co prototyp obsługuje; klawisze: scripts/controls.gd).
var opt_buttons := {}
var mmopt: RefCounted = null   # okno MmOptions (scripts/gui_options.gd, Etap 85)
func _draw_options() -> void:
	var o := Vector2(78, 36)
	_window(Rect2(o, Vector2(460, 360)), T(487, "Opcje"))
	var f := OaUi.font(UI_FONT)
	var lines := [
		"Katalog gry: " + (game_dir if game_dir != "" else "(dane rozpakowane lokalnie)"),
		"Język tekstów: " + language,
		"Obraz: " + OaDisplay.describe()[0] + "  (Alt+Enter / F11 — pełny ekran)",
		"Mysz w locie: " + ("tak" if Controls.mouse_flight else "nie") + "    Pad / joystick: " + Controls.device_name(),
		"Klawisze: plik user://keys.cfg (składnia „bind klawisz polecenie” jak user.ini)",
		"Efekty: %d%%    Muzyka: %d%%    (ścieżki CD: %s)" % [roundi(OaSound.sfx_volume * 100), roundi(OaSound.music_volume * 100),
			"pliki trackNN w Music/ gry albo user://music"],
	]
	var yy := o.y + 30
	for l in lines:
		f.draw_line(self, Vector2(o.x + 14, yy), l, Vector2(1, 0), Color(0.95, 0.9, 0.8))
		yy += 22
	opt_buttons.clear()
	var b := [["dir", "Katalog gry"], ["lang", "Język"], ["video", "Obraz…"], ["ctl", "Sterowanie…"],
		["sfx", "Głośność efektów"], ["mus", "Głośność muzyki"], ["close", T(13, "Ok")]]
	for k in b.size():
		var r := Rect2(o + Vector2(14 + (k % 3) * 150, 230 + int(k / 3) * 40), Vector2(140, 32))
		opt_buttons[b[k][0]] = r
		_button(r, b[k][1], r.has_point(mouse))
	if edit.visible:
		draw_rect(Rect2(o + Vector2(14, 160), Vector2(430, 18)), Color(0, 0, 0, 0.7))
		f.draw_line(self, o + Vector2(18, 162), edit.text + "_", Vector2(1, 0), Color(1, 1, 0.85))

# Etap 59: obraz — tryb okna, rozdzielczość, V-Sync, MSAA, limit klatek, skala interfejsu, ostre piksele, HUD 16:9
# (OaDisplay; projekt własny — oryginał miał tylko tryby karty graficznej)
var video_buttons := {}
func _draw_video() -> void:
	var o := Vector2(78, 36)
	_window(Rect2(o, Vector2(460, 430)), "Obraz")
	var f := OaUi.font(UI_FONT)
	var yy := o.y + 30
	var vs := DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i(1920, 1080)
	for l in OaDisplay.describe() + ["Okno teraz: %dx%d" % [vs.x, vs.y]]:   # „×” nie ma w czcionce gry (Etap 280)
		f.draw_line(self, Vector2(o.x + 14, yy), l, Vector2(1, 0), Color(0.95, 0.9, 0.8))
		yy += 20
	video_buttons.clear()
	var b := [["mode", "Tryb okna"], ["res", "Rozdzielczość"], ["vsync", "V-Sync"], ["msaa", "Wygładzanie"],
		["fps", "Limit klatek"], ["scale", "Skala interfejsu"], ["crisp", "Ostre piksele"], ["hud", "HUD 16:9"],
		["aniso", "Anizotropia"], ["r3d", "Rozdzielczość 3D"], ["alphaaa", "Krawędzie alfa"],
		["pixl", "Oświetlenie"], ["silh", "Cienie"], ["glow", "Poświata"],
		["dens", "Gęstość efektów"], ["soft", "Miękkie cząstki"], ["fxl", "Światła efektów"], ["back", T(13, "Ok")]]
	for k in b.size():
		var r := Rect2(o + Vector2(14 + (k % 3) * 150, 214 + int(k / 3) * 36), Vector2(140, 32))
		video_buttons[b[k][0]] = r
		_button(r, b[k][1], r.has_point(mouse))

func _video(k: String) -> void:
	match k:
		"mode": OaDisplay.mode = OaDisplay.cycle(OaDisplay.MODES, OaDisplay.mode)
		"res":
			var rs := OaDisplay.resolutions()
			OaDisplay.window_size = rs[(rs.find(OaDisplay.window_size) + 1) % rs.size()]
			OaDisplay.mode = "okno"
		"vsync": OaDisplay.vsync = not OaDisplay.vsync
		"msaa": OaDisplay.msaa = OaDisplay.cycle(OaDisplay.MSAA, OaDisplay.msaa)
		"fps": OaDisplay.fps_limit = OaDisplay.cycle(OaDisplay.FPS, OaDisplay.fps_limit)
		"scale": OaDisplay.ui_scale_setting = OaDisplay.cycle(OaDisplay.UI_SCALES, OaDisplay.ui_scale_setting)
		"crisp": OaDisplay.crisp = not OaDisplay.crisp
		"hud": OaDisplay.hud_16_9 = not OaDisplay.hud_16_9
		"aniso": OaDisplay.aniso = OaDisplay.cycle(OaDisplay.ANISO, OaDisplay.aniso)   # Etap 280 (E3) [rozszerzenie]
		"r3d": OaDisplay.render_scale = OaDisplay.cycle(OaDisplay.RENDER_SCALES, OaDisplay.render_scale)
		"alphaaa": OaDisplay.alpha_aa = not OaDisplay.alpha_aa
		"pixl": OaDisplay.pixel_light = not OaDisplay.pixel_light   # Etap 282 (E5) [rozszerzenie]
		"silh": OaDisplay.silhouette_shadow = not OaDisplay.silhouette_shadow
		"glow": OaDisplay.glow = not OaDisplay.glow
		"dens": OaDisplay.effects_density = OaDisplay.cycle(OaDisplay.DENSITIES, OaDisplay.effects_density)   # Etap 283
		"soft": OaDisplay.soft_particles = not OaDisplay.soft_particles
		"fxl": OaDisplay.pixel_fx_lights = not OaDisplay.pixel_fx_lights   # Etap 284
		"back":
			screen = "options"
			return
	OaDisplay.save_settings()
	OaDisplay.apply(get_tree())

# Etap 281 (E4): okno „Sterowanie…” — lot myszą (opcja; oryginał nie miał lotu myszą), profil pada / joysticka,
# przypisanie i odwrócenie osi, martwa strefa, podgląd osi na żywo [rozszerzenie]
var ctl_buttons := {}
func _draw_ctl() -> void:
	var o := Vector2(78, 26)
	_window(Rect2(o, Vector2(460, 400)), "Sterowanie")
	var f := OaUi.font(UI_FONT)
	var yn := func(b: bool) -> String: return "tak" if b else "nie"
	var pv := Controls.preview()
	var lines := [
		"Urządzenie: %s%s" % [Controls.device_name(), "  (układ pada)" if Controls.pad_mode() else ""],
		"Profil: %s    Martwa strefa: %d / 255" % [Controls.pad_profile, Controls.joy_dead],
		"Mysz w locie: %s   czułość %.3f   odwrócona: %s   przechwyt: %s" % [yn.call(Controls.mouse_flight),
			Controls.mouse_sens, yn.call(Controls.mouse_invert), yn.call(Controls.mouse_capture)],
		"Osie: przechylenie %s%s, wysokość %s%s, gaz %s%s" % [Controls.axis_label(Controls.axis_roll),
			" (odwr.)" if Controls.inv_roll else "", Controls.axis_label(Controls.axis_pitch),
			" (odwr.)" if Controls.inv_pitch else "", Controls.axis_label(Controls.axis_throttle),
			" (odwr.)" if Controls.inv_throttle else ""],
		"Podgląd: przechylenie %+.2f   wysokość %+.2f   gaz %s" % [pv.x, pv.y, "-" if is_nan(pv.z) else "%+.2f" % pv.z],
	]
	var yy := o.y + 30
	for l in lines:
		f.draw_line(self, Vector2(o.x + 14, yy), l, Vector2(1, 0), Color(0.95, 0.9, 0.8))
		yy += 22
	# paski podglądu
	var bars := [pv.x, pv.y, 0.0 if is_nan(pv.z) else pv.z]
	for i in 3:
		var r := Rect2(o + Vector2(14 + i * 150, 146), Vector2(140, 10))
		draw_rect(r, Color(0, 0, 0, 0.6))
		var c := r.position.x + r.size.x * 0.5
		var w := clampf(bars[i], -1.0, 1.0) * r.size.x * 0.5
		draw_rect(Rect2(minf(c, c + w), r.position.y + 1, absf(w), 8), Color(0.9, 0.8, 0.3))
	ctl_buttons.clear()
	var b := [["mouse", "Mysz w locie"], ["msens", "Czułość myszy"], ["minv", "Odwróć mysz"],
		["mcap", "Przechwyć kursor"], ["profile", "Profil"], ["dead", "Martwa strefa"],
		["aroll", "Oś przechylenia"], ["apitch", "Oś wysokości"], ["athr", "Oś gazu"],
		["iroll", "Odwr. przechyl."], ["ipitch", "Odwr. wysokość"], ["ithr", "Odwr. gaz"], ["back", T(13, "Ok")]]
	for k in b.size():
		var r := Rect2(o + Vector2(14 + (k % 3) * 150, 170 + int(k / 3) * 40), Vector2(140, 32))
		ctl_buttons[b[k][0]] = r
		_button(r, b[k][1], r.has_point(mouse))

func _ctl(k: String) -> void:
	var cyc := func(list: Array, v): return list[(list.find(v) + 1) % list.size()]
	match k:
		"mouse": Controls.mouse_flight = not Controls.mouse_flight
		"msens":
			var i := 0
			while i < Controls.MOUSE_SENS.size() and Controls.MOUSE_SENS[i] <= Controls.mouse_sens + 0.0001:
				i += 1
			Controls.mouse_sens = Controls.MOUSE_SENS[i % Controls.MOUSE_SENS.size()]
		"minv": Controls.mouse_invert = not Controls.mouse_invert
		"mcap": Controls.mouse_capture = not Controls.mouse_capture
		"profile": Controls.pad_profile = cyc.call(Controls.PAD_PROFILES, Controls.pad_profile)
		"dead": Controls.joy_dead = cyc.call(Controls.JOY_DEADS, Controls.joy_dead)
		"aroll": Controls.axis_roll = cyc.call([-1, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_roll)
		"apitch": Controls.axis_pitch = cyc.call([-1, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_pitch)
		"athr": Controls.axis_throttle = cyc.call([-1, -2, 0, 1, 2, 3, 4, 5, 6, 7], Controls.axis_throttle)
		"iroll": Controls.inv_roll = not Controls.inv_roll
		"ipitch": Controls.inv_pitch = not Controls.inv_pitch
		"ithr": Controls.inv_throttle = not Controls.inv_throttle
		"back":
			screen = "options"
			return
	Controls.save()

# Etap 281: przyciski pada jako klawisze menu (scripts/display.gd); nie przy wierszu Opcji czekającym na przycisk
func pad_menu_active() -> bool:
	return not (screen == "mmoptions" and mmopt != null and bool(mmopt.get("wait_key")))

# ------------------------------------------------------------------ hover i klik

func _sel_hover() -> int:
	if kb_focus >= 0:
		return kb_focus
	if _in_poly(mouse, SEL_BACK): return 0
	if _in_poly(mouse, SEL_OK): return 1
	if _in_poly(mouse, SEL_BOOK): return 2
	for r in 10:
		var p := Vector2(189 - r, 249 + 13.2 * r)
		if Rect2(p.x - 30, p.y, 120, 13).has_point(mouse) and r + 1 <= _max_sel():
			return 1000 + r
	return -1

func _brief_hover() -> int:
	if kb_focus >= 0:
		return kb_focus
	if _in_poly(mouse, BR_BACK): return 0
	if _in_poly(mouse, BR_OK): return 1
	if _in_poly(mouse, BR_CHANGE): return 3
	return -1

# ekran wyboru misji i odprawa (jeden obiekt, Dogfighter.exe 0x4016f0, tryb +0xd8) [kod, Etap 257]:
#   wybór misji (tryb 0): znacznik innej misji (zdarzenie 5, 0x401a03 → 0x401a59), strzałki (0x4017de / 0x401842)
#   i odnośniki ≥ 6 (0x401b9b) — over; przycisk 1 / Enter (dalej, 0x401c02 / 0x4018bd) — selecting; przycisk 2
#   (Allied / Axis, 0x402130 → 0x4021ce) — button_down; przycisk 0 / Esc (wyjście, 0x401768) — bez dźwięku;
#   odprawa (tryb 1): przycisk 0 / Esc (wstecz, 0x401dd7 / 0x40173f) — selecting; przycisk 3 (0x401ccf → okno
#   0x404b50) — selecting; przycisk 1 / Enter (start) — bez dźwięku; odnośniki ≥ 6 — over.
# Wcześniej port: wyjście — over, wstecz z odprawy — over, start — selecting (dawny wniosek).
func _missel_sound(what: String) -> void:
	match what:
		"mission": _fe_sound("over")
		"next", "brief_back", "brief_change": _fe_sound("selecting")
		"side": _fe_sound("button_down")

func _click() -> void:
	match screen:
		"main":
			_draw_main_hover_only()
			if hover >= 0:
				_activate_main(hover)
		"missel":
			if _page_click():
				return
			var h := _sel_hover()
			if h == 0:
				screen = "main"
			elif h == 1:
				_missel_sound("next")
				screen = "brief"
			elif h == 2: _switch_side()
			elif h >= 1000:
				if selected != h - 999:
					_missel_sound("mission")
				selected = h - 999
				_pick_default_aircraft()
		"brief":
			if _page_click():
				return
			var h := _brief_hover()
			if h == 0:
				_missel_sound("brief_back")
				screen = "missel"
			elif h == 1:
				_start()
			elif h == 3:
				_missel_sound("brief_change")
				_cycle_aircraft(mouse.x > 312)
		"options":
			for k in opt_buttons:
				if opt_buttons[k].has_point(mouse):
					_option(k)
					return
		"video":
			for k in video_buttons:
				if video_buttons[k].has_point(mouse):
					_video(k)
					return
		"ctl":
			for k in ctl_buttons:
				if ctl_buttons[k].has_point(mouse):
					_ctl(k)
					return
		"dogfight":
			for k in df_buttons:
				if df_buttons[k].has_point(mouse):
					_df_action(k)
					return

func _draw_main_hover_only() -> void:
	hover = -1
	if mask.size() == 640 * 480 and mouse.x >= 0 and mouse.x < 640 and mouse.y >= 0 and mouse.y < 480:
		var v := mask[int(mouse.y) * 640 + int(mouse.x)]
		for k in MM:
			if MM[k][0] == v:
				hover = k

func _activate_main(a: int) -> void:
	match a:
		0: _open_pilots()   # „wyloguj” → MmLogin(0, 1) (0x409a0a…0x409a37) [kod]
		1:
			if pilot == "":
				_open_pilots()
			elif camp_ext:
				OaMenuExt.remember({"tryb": "kampania", "strona": side})
				_open_campaign_ext(side)   # Etap 300: nowy ekran „Kampania”
			else:
				single = false
				selected = _max_sel()
				_pick_default_aircraft()
				OaMenuExt.remember({"tryb": "kampania", "strona": side})   # Etap 298: „Kontynuuj”
				screen = "missel"
				kb_focus = -1
		3:   # pilot → MmPilotRoster bieżącego pilota (0x409a8b…0x409ab0) [kod]
			if pil_ext:
				_open_pilots()   # Etap 305: karta pilota w nowym ekranie
				return
			screen = "pilots"
			_gp().open_roster(pilot)
		4: _open_mmoptions()
		2: _open_mmmulti()   # Etap 210: MmMultiplayer (Dogfighter.exe 0x40b430) zamiast okna pojedynku
		5:
			if screen == "warsztat":
				Engine.set_meta("oa_paint_from_workshop", true)   # Etap 306: powrót do Warsztatu
			get_tree().change_scene_to_file("res://scenes/paintroom.tscn")   # pokój malowania (Etap 76)
		6:   # edytor domu (Etap 79); Etap 172: przed edytorem ekran ładowania — ProgressInit / ProgressRange(0, 50) /
			# ProgressRange(50, 100) / ProgressExit przy wczytaniu domu i katalogu (Dogfighter.exe 0x429a95…0x429c48) [kod]
			loading_idx = randi() % 25 + 1
			load_lo = 0
			load_hi = 50
			load_pos = 0
			screen = "loading"
			queue_redraw()
			await get_tree().process_frame
			await get_tree().process_frame
			get_tree().change_scene_to_file("res://scenes/house_editor.tscn")
		7: _open_credits(0)
		_: _toast("Ta część gry (gra sieciowa) nie jest jeszcze przeniesiona.")

var gp: RefCounted = null   # okna pilotów (scripts/gui_pilots.gd, Etap 86)
func _gp() -> RefCounted:
	if gp == null:
		gp = preload("res://scripts/gui_pilots.gd").new(self)
	return gp

func _open_pilots() -> void:
	# Etap 305 (E10): nowy ekran „Piloci” zamiast okien MmLogin / MmNewPilot / MmPilotRoster [rozszerzenie]
	# (stare okna zostają dla testu OA_PL_TEST i OA_OLD_MENU)
	if pil_ext and not OS.has_environment("OA_PL_TEST"):
		screen = "pilext"
		pil_ext.open()
		_menu_ext_sync()
		return
	screen = "pilots"
	_gp().stack.clear()
	gp.open_login(true)

func _gp_result(r: String) -> void:
	if r == "quit":
		OaDisplay.quit(get_tree())
	elif r == "closed" or not gp.is_open():
		screen = "main"

func _option(k: String) -> void:
	match k:
		"dir":
			edit.text = game_dir
			edit.visible = true
			edit.position = Vector2(-1000, -1000)
			edit.max_length = 400
			edit.grab_focus()
		"lang":
			language = "English" if language == "Polski" else "Polski"
			_apply_lang()
		"video":
			screen = "video"
		"full":
			OaDisplay.toggle_fullscreen(get_tree())
		"mouse":
			Controls.mouse_flight = not Controls.mouse_flight
			Controls.save()
		"ctl":
			screen = "ctl"
		"sfx", "mus":
			# głośność w krokach 25% (oryginał: mikser Windows; tu własne ustawienie) [projekt własny]
			if k == "sfx":
				OaSound.sfx_volume = fmod(snappedf(OaSound.sfx_volume, 0.25) + 0.25, 1.25)
			else:
				OaSound.music_volume = fmod(snappedf(OaSound.music_volume, 0.25) + 0.25, 1.25)
			OaSound.save_settings()
		"close":
			edit.visible = false
			# ustawienia portu otwierane z zakładki OpenAirfix okna Opcje — powrót do niej (Etap 85)
			screen = "mmoptions" if mmopt != null else "main"

func _apply_lang() -> void:
	OaUi.setup(game_dir, language)
	OaUi._tex.clear()
	OaUi._fonts.clear()
	brf_cache.clear()
	mask = OaUi.read(FE + "MainMenu/mainmenu_mask.raw")
	_load_texts()
	_save_cfg()

func _on_edit(s: String) -> void:
	if screen == "pilots" and gp:
		gp.enlist()
	elif screen == "options":
		var p := s.strip_edges()
		if p == "" or DirAccess.dir_exists_absolute(p):
			game_dir = p
			OaUi.game_dir = "_"   # wymusza ponowne otwarcie archiwów
			_apply_lang()
			edit.visible = false
			edit.max_length = 15
			edit.release_focus()
		else:
			_toast("Katalog nie istnieje: " + p)

func _close_edit(next: String) -> void:
	edit.visible = false
	edit.release_focus()
	screen = next

func _toast(s: String, t := 3.0) -> void:
	message = s
	message_until = Time.get_ticks_msec() / 1000.0 + t

# ------------------------------------------------------------------ klawiatura

func _unhandled_key_input(e: InputEvent) -> void:
	if e is InputEventKey:
		tip_time = 0.0
	if not (e is InputEventKey) or not e.pressed or e.echo:
		return
	if screen in ["missel", "brief"] and e.unicode > 0:
		cheat_input(char(e.unicode))
	var k: int = e.keycode
	if screen == "pilots" and gp:
		if gp.key(e):
			if gp.quit_requested:
				OaDisplay.quit(get_tree())
			elif not gp.is_open():
				screen = "main"
		return
	if edit.visible:
		if k == KEY_ESCAPE:
			_close_edit(screen)
		return
	if screen == "mmmulti" and mmmulti:
		if not mmmulti.key(e) and k == KEY_ESCAPE:
			_mmmulti_result("close")
		return
	if screen == "mmoptions" and mmopt:
		if not mmopt.key(e) and k == KEY_ESCAPE:
			mmopt.reset()
			screen = "main"
		return
	# Etap 226 (R68): wyjście z napisów tylko Esc albo spacją — pętla wejścia Dogfighter.exe 0x411c26…0x411c48: przy
	# napisach (+0x60) zdarzenie 1 (klawisz) z DIK 1 (Esc) albo 0x39 (spacja) zeruje +0x210, a 0x411172 usuwa napisy
	# i wznawia menu (+0x4c, vtable+8); obiekt napisów (NfRenderObject, vtable 0x4394e4) nie ma obsługi wejścia,
	# mysz go nie zamyka [kod]. To samo dla filmu wstępu (+0x50 → 0x4155f0).
	if screen == "credits":
		if k == KEY_ESCAPE or k == KEY_SPACE:
			screen = "main"
		return
	match screen:
		"main":
			if k in [KEY_LEFT, KEY_UP]: kb_focus = (max(kb_focus, 0) - 1 + MM_ORDER.size()) % MM_ORDER.size()
			elif k in [KEY_RIGHT, KEY_DOWN, KEY_TAB]: kb_focus = (kb_focus + 1) % MM_ORDER.size()
			elif k in [KEY_ENTER, KEY_KP_ENTER]: _activate_main(MM_ORDER[max(kb_focus, 1 if pilot != "" else 0)])
			elif k == KEY_P: _activate_main(3)
			elif k == KEY_K: _activate_main(1)
			elif k == KEY_O: _open_mmoptions()
			elif k == KEY_S: _open_single()   # Etap 284 (E6): misja pojedyncza [rozszerzenie]
			elif k == KEY_B: _open_dogfight_ext()   # pojedynek z botami bez sieci [projekt własny; oryginał go nie ma]; Etap 299: nowy ekran
			elif k == KEY_G: _start_generated()   # Etap 286 (E7): misja z generatora [rozszerzenie]
			elif k == KEY_D: _activate_main(2)
			elif k == KEY_M: _activate_main(5)
			elif k == KEY_ESCAPE: _open_pilots()   # Esc w menu → MmLogin (zrzut z oryginału, Etap 87) [pomiar]
		"missel":
			kb_focus = -1
			if k == KEY_UP: _move_sel(-1)
			elif k == KEY_DOWN: _move_sel(1)
			elif k == KEY_TAB: _switch_side()
			elif k in [KEY_LEFT, KEY_RIGHT]: _cycle_aircraft(k == KEY_RIGHT)
			elif k in [KEY_ENTER, KEY_KP_ENTER]:
				_missel_sound("next")
				screen = "brief"
			elif k == KEY_ESCAPE:
				screen = "main"
		"brief":
			kb_focus = -1
			if k in [KEY_LEFT, KEY_RIGHT]: _cycle_aircraft(k == KEY_RIGHT)
			elif k in [KEY_ENTER, KEY_KP_ENTER]:
				_start()
			elif k == KEY_ESCAPE:
				_missel_sound("brief_back")
				screen = "missel"
		"video":
			if k == KEY_ESCAPE or k in [KEY_ENTER, KEY_KP_ENTER]: _video("back")
		"ctl":
			if k == KEY_ESCAPE or k in [KEY_ENTER, KEY_KP_ENTER]: _ctl("back")
			elif k == KEY_M: _ctl("mouse")
		"dogfight":
			if k == KEY_ESCAPE: _df_action("back")
			elif k in [KEY_ENTER, KEY_KP_ENTER]: _df_action("start")
		"options":
			if k == KEY_ESCAPE or k in [KEY_ENTER, KEY_KP_ENTER]: _option("close")
			elif k == KEY_V: _option("video")
			elif k == KEY_F: _option("full")
			elif k == KEY_L: _option("lang")
			elif k == KEY_M: _option("mouse")
			elif k == KEY_K: _option("ctl")

# ------------------------------------------------------------------ Pojedynek (Etap 72)
# Okno „Ustawienie pojedynku” (teksty 160–164 z ustawień serwera oryginału: limit graczy, czasu, uszkodzeń, gra
# zespołowa). Bez sieci — boty (scripts/dogfight.gd) [projekt własny]; Etap 193: gra sieciowa — serwer albo dołączenie
# do serwera z listy (Query / NetServerInfo jak oryginał, scripts/net_game.gd); od Etapu 210 z menu głównego okno
# MmMultiplayer z kodu (scripts/gui_multiplayer.gd); to okno zostaje dla pojedynku z botami (klawisz B) [projekt własny].
# Poziomy: User\Save\Levels z gry i zapisy edytora domu (Etap 79).
const DF_TIMES := [0, 5, 10, 15, 20, 30]
const DF_FRAGS := [0, 5, 10, 15, 20, 30]
const DF_AIRCRAFT := ["AcMustang", "AcHurricane", "AcSpitfire", "AcDauntless", "AcTyphoon", "AcHellcat",
	"AcBlackWidow", "AcStuka", "AcBf109", "AcFw190", "AcFiatG50", "AcZero", "AcKomet", "AcMe262", "AcHoverfly", "AcKolibri", "AcF16"]   # Etap 289: + maszyny Rozszerzonej
var df_levels: Array[String] = []
var df := {"level": 0, "bots": 3, "time": 2, "frags": 2, "team": false, "ac": 2, "net": 0, "srv": 0, "lives": 0, "max": 3, "gdiff": 1}
# Etap 284 (E6) [rozszerzenie]: życia (tryb „Ostatni w powietrzu”), boty także u serwera, liczba graczy serwera
const DF_LIVES := [0, 1, 3, 5, 10]
const DF_MAX := [2, 4, 6, 8, 12, 16]
const DF_GEN := ["łatwy", "średni", "trudny", "łatwy", "średni", "trudny", "łatwy", "średni", "trudny",
	"łatwy", "średni", "trudny", "łatwy", "średni", "trudny", "łatwy", "średni", "trudny"]   # Etap 287: 3–5 — dom złożony (OaCompositeWorld); Etap 294: 6–8 basen, 9–11 dom z basenem; Etap 295: 12–14 basen tropikalny, 15–17 dom z basenem tropikalnym
const DF_GEN_KIND := ["Generator (dom z gry)", "Generator (dom złożony)", "Generator (basen)", "Generator (dom z basenem)",
	"Generator (basen tropikalny)", "Generator (dom z bas. tropik.)"]
var df_buttons := {}
# Etap 193: gra sieciowa — 0 bez sieci (boty), 1 serwer, 2 dołącz; lista serwerów z rozgłoszenia Query (port 19400)
const DF_NET := ["nie (boty)", "serwer", "dołącz"]
var df_servers: Array = []
var df_disc: OaNetUdp.Client = null
var df_disc_t := 0.0

func _df_discover() -> void:
	if df_disc == null:
		df_disc = OaNetUdp.Client.new()
		if not df_disc.open():
			df_disc = null
			return
	df_disc.enum_servers(OaNetUdp.PORT)                 # rozgłoszenie 255.255.255.255 (EnumServers 0x10056300) [kod]
	df_disc.enum_servers(OaNetUdp.PORT, "127.0.0.1")    # ten sam komputer (rozgłoszenie nie zawsze wraca do nadawcy)

func _df_net_poll(d: float) -> void:
	if df_disc == null:
		return
	for m in df_disc.poll(Time.get_ticks_msec()):
		if int(m["type"]) == OaNetUdp.SERVER_INFO:
			var inf: Dictionary = m["info"]
			var key := "%s:%d" % [inf["address"], inf["port"]]
			var found := false
			for i in df_servers.size():
				if df_servers[i]["key"] == key:
					inf["key"] = key
					df_servers[i] = inf
					found = true
			if not found:
				inf["key"] = key
				df_servers.append(inf)
	df_disc_t += d
	if df_disc_t > 2.0:
		df_disc_t = 0.0
		_df_discover()

# Etap 210 — okno MmMultiplayer (scripts/gui_multiplayer.gd); Ustawienia → okno ustawień pojedynku (teksty 160–164)
var mmmulti: RefCounted = null
var df_from_mm := false
func _open_mmmulti() -> void:
	df_levels.clear()
	df_levels.assign(OaHouseLevel.all_levels())
	mmmulti = preload("res://scripts/gui_multiplayer.gd").new(self)
	screen = "mmmulti"
	df_servers.clear()
	_df_discover()
	_mm_query_book()

func _mm_query_book() -> void:
	if df_disc and mmmulti:
		for a in mmmulti.addresses():
			df_disc.enum_servers(OaNetUdp.PORT, String(a[1]))

func _mmmulti_result(r: String) -> void:
	if r == "close":
		df_from_mm = false
		if df_disc:
			df_disc.close()
			df_disc = null
		screen = "main"
	elif r == "settings":
		df_from_mm = true
		df["net"] = 1
		screen = "dogfight"
	elif r == "refresh":
		df_servers.clear()
		_df_discover()
		_mm_query_book()
	elif r.begins_with("start:"):
		df["level"] = int(r.substr(6))
		df["net"] = 1
		df_from_mm = true   # limity ze zmiennych okna DogfightSetup (maxplayers / dogfight_timelimit / dogfight_fraglimit)
		_start_dogfight()
	elif r.begins_with("join:"):
		df["srv"] = int(r.substr(5))
		df["net"] = 2
		df_from_mm = false
		_start_dogfight()

func _open_dogfight() -> void:
	# poziomy z gry (User\Save\Levels) i zapisane w edytorze domu (user://Save/Levels, Etap 79); scena poziomu
	# z converted/levels_user albo budowana w locie z pliku .level (OaHouseLevel.build_scene)
	df_levels.clear()
	df_levels.assign(OaHouseLevel.all_levels())
	if df_levels.is_empty():
		_toast("Brak poziomów użytkownika (User\\Save\\Levels) — sprawdź katalog gry.")
		return
	df["level"] = clampi(int(df["level"]), 0, df_levels.size() - 1)
	screen = "dogfight"
	df_servers.clear()
	_df_discover()

# Etap 285 (E7): nowy poziom z generatora (losowy dom pojedynku df_1…9 i ziarno z zegara), zapis jak w edytorze domu,
# od razu wybrany na liście poziomów [rozszerzenie]
func _df_generate() -> void:
	var ws := OaLevelGen.worlds()
	if ws.is_empty():
		_toast("Brak danych kolizji domów (converted/collision).")
		return
	var sd := int(Time.get_unix_time_from_system()) % 100000
	var w := _gen_world(ws, sd)
	if w == "":
		_toast("Generator: nie udało się złożyć domu.")
		return
	var nm := OaLevelGen.new().generate_and_save(w, sd, int(df["gdiff"]) % 3)
	if nm == "":
		_toast("Generator: nie udało się zbudować poziomu (%s)." % w)
		return
	df_levels.assign(OaHouseLevel.all_levels())
	df["level"] = maxi(0, df_levels.find(nm))
	_toast("Nowy poziom: %s" % OaHouseLevel.display_name(nm, language))

func _draw_dogfight() -> void:
	var o := Vector2(78, 36)
	_window(Rect2(o, Vector2(460, 400)), T(160, "Dogfight Setup"))
	var f := OaUi.font(UI_FONT)
	var srv_txt := "szukam serwerów…"
	if not df_servers.is_empty():
		var sv: Dictionary = df_servers[int(df["srv"]) % df_servers.size()]
		srv_txt = "%s (%s, %d/%d)" % [sv["gamename"], OaHouseLevel.display_name(String(sv["level"]), language), sv["players"], sv["maxplayers"]]
	var rows := [
		["net", "Gra sieciowa", DF_NET[df["net"]]],
	]
	if int(df["net"]) == 2:
		rows.append(["srv", "Serwer", srv_txt])
	rows += [
		["level", "Poziom", OaHouseLevel.display_name(df_levels[df["level"]], language)],
		["bots", "Boty" if int(df["net"]) == 1 else "Boty (zamiast graczy)", str(df["bots"]) if int(df["net"]) != 2 else "—"],
		["time", T(162, "Time limit (minutes)"), str(DF_TIMES[df["time"]]) if DF_TIMES[df["time"]] > 0 else "—"],
		["frags", T(163, "Frag limit"), str(DF_FRAGS[df["frags"]]) if DF_FRAGS[df["frags"]] > 0 else "—"],
		["team", T(164, "Axis vs. Allies teamplay"), "tak" if df["team"] else "nie"],
		["lives", "Życia (ostatni w powietrzu)", str(DF_LIVES[df["lives"]]) if DF_LIVES[df["lives"]] > 0 and int(df["net"]) != 2 else "bez limitu"],
	]
	if int(df["net"]) == 1:
		rows.append(["max", "Maks. graczy", str(DF_MAX[df["max"]])])
	rows.append(["ac", "Model", DF_AIRCRAFT[df["ac"]]])
	if int(df["net"]) != 2:   # Etap 285 (E7): generator poziomów — lewa połowa: trudność, prawa: nowy poziom [rozszerzenie]
		rows.append(["gen", DF_GEN_KIND[int(df["gdiff"]) / 3], "%s / Generuj" % DF_GEN[df["gdiff"]]])
	df_buttons.clear()
	var yy := o.y + 34
	for r in rows:
		f.draw_line(self, Vector2(o.x + 14, yy + 6), r[1], Vector2(1, 0), Color(0.95, 0.9, 0.8))
		var br := Rect2(Vector2(o.x + 260, yy), Vector2(180, 24))
		df_buttons[r[0]] = br
		_button(br, r[2], br.has_point(mouse))
		yy += 28
	if int(df["net"]) == 1:
		f.draw_line(self, Vector2(o.x + 14, yy + 6), "Serwer: %s, port %d (UDP)" % [OaNetGame._local_ip(), OaNetUdp.PORT], Vector2(1, 0), Color(0.8, 0.75, 0.65))
	elif int(df["net"]) == 2:
		f.draw_line(self, Vector2(o.x + 14, yy + 6), "Poziom i ustawienia — z serwera.", Vector2(1, 0), Color(0.8, 0.75, 0.65))
	for k in 2:
		var r := Rect2(o + Vector2(14 + k * 300, 352), Vector2(130, 32))
		df_buttons[["back", "start"][k]] = r
		_button(r, [T(14, "Anuluj"), "Start"][k], r.has_point(mouse))

func _df_action(k: String) -> void:
	var back := mouse.x < 78 + 260 + 90   # lewa połowa przycisku — wstecz
	var step := -1 if back else 1
	match k:
		"back": screen = "mmmulti" if df_from_mm else "main"
		"start":
			if df_from_mm:
				screen = "mmmulti"   # ustawienia trybu z okna MmMultiplayer — powrót, start przyciskiem okna
			else:
				_start_dogfight()
		"level": df["level"] = posmod(int(df["level"]) + step, df_levels.size())
		"bots": df["bots"] = posmod(int(df["bots"]) + step, 8)
		"time": df["time"] = posmod(int(df["time"]) + step, DF_TIMES.size())
		"frags": df["frags"] = posmod(int(df["frags"]) + step, DF_FRAGS.size())
		"team": df["team"] = not df["team"]
		"lives": df["lives"] = posmod(int(df["lives"]) + step, DF_LIVES.size())
		"max": df["max"] = posmod(int(df["max"]) + step, DF_MAX.size())
		"gen":
			if back:
				df["gdiff"] = posmod(int(df["gdiff"]) + 1, DF_GEN.size())
			else:
				_df_generate()
		"net":
			df["net"] = posmod(int(df["net"]) + step, DF_NET.size())
			_df_discover()
		"srv":
			df["srv"] = posmod(int(df["srv"]) + step, max(1, df_servers.size()))
			_df_discover()
		"ac": df["ac"] = posmod(int(df["ac"]) + step, DF_AIRCRAFT.size())
	queue_redraw()

func _start_dogfight() -> void:
	var lvl: String = df_levels[df["level"]]
	OaMenuExt.remember({"tryb": "pojedynek", "poziom": lvl})   # Etap 298: „Kontynuuj”
	var net_args := []
	# Etap 304: stałe poziomy Rozszerzonego (baseny) w sieci — klienci Rozszerzonego składają je lokalnie (Etap 296b)
	var builtin := OaLevelGen.BUILTIN_LEVELS.any(func(b): return String(b["name"]) == lvl)
	if int(df["net"]) == 1 and not builtin and OaCompositeWorld.is_composite(String(OaHouseLevel.parse_level(OaHouseLevel.load_bytes(lvl)).get("world", ""))):
		_toast("Poziom z domem złożonym - tylko bez sieci.")   # Etap 287: plik domu nie jest przesyłany klientom
		return
	if int(df["net"]) == 1:
		var gname := Controls.get_var("gamename", "")
		net_args = ["--net-host", "--net-name=" + (gname if gname != "" else (pilot if pilot != "" else "OpenAirfix"))]
	elif int(df["net"]) == 2:
		if df_servers.is_empty():
			_toast("Nie znaleziono serwera w sieci lokalnej.")
			return
		var sv: Dictionary = df_servers[int(df["srv"]) % df_servers.size()]
		lvl = String(sv["level"])
		if not df_levels.has(lvl):
			# Etap 210: brakujący poziom — pobranie od serwera jak klient oryginału (0x20000003 → 0x30000005…7,
			# GetRemoteFile 0x1005c290) z paskiem DownloadProgress, zapis do User\Save\Levels portu
			if not await _download_level(String(sv["address"]), int(sv["port"]), lvl):
				_toast("Nie udało się pobrać poziomu %s." % lvl)
				screen = "netext" if net_ext and screen == "netext" else ("mmmulti" if mmmulti else "main")
				return
			df_levels.assign(OaHouseLevel.all_levels())
		net_args = ["--net-join=%s:%d" % [sv["address"], sv["port"]]]
	if df_disc:
		df_disc.close()
		df_disc = null
	var args := ["--dogfight=" + lvl, "--bots=%d" % (df["bots"] if int(df["net"]) == 0 or (int(df["net"]) == 1 and not df_from_mm) else 0),
		"--timelimit=%d" % DF_TIMES[df["time"]], "--fraglimit=%d" % DF_FRAGS[df["frags"]],
		"--teamplay=%d" % (1 if df["team"] else 0), "--aircraft=" + DF_AIRCRAFT[df["ac"]],
		"--language=" + language]
	if screen == "dfext" or screen == "netext":
		args.append("--no-player-settings")   # Etap 299: maszyna wybrana na ekranie „Pojedynek”
	if df_from_mm and int(df["net"]) == 1:   # Etap 210: serwer z okna MmMultiplayer — zmienne DogfightSetup [kod]
		args[2] = "--timelimit=%d" % int(Controls.get_var("dogfight_timelimit", "0"))
		args[3] = "--fraglimit=%d" % int(Controls.get_var("dogfight_fraglimit", "0"))
		args[4] = "--teamplay=%d" % (1 if Controls.get_var("dogfight_teamplay", "0") in ["1", "true"] else 0)
		args.append("--net-max=%d" % clampi(int(Controls.get_var("maxplayers", "4")), 2, 16))
		df_from_mm = false
	elif int(df["net"]) == 1:
		args.append("--net-max=%d" % DF_MAX[df["max"]])
	if int(df["net"]) != 2 and DF_LIVES[df["lives"]] > 0:
		args.append("--lives=%d" % DF_LIVES[df["lives"]])
	if pilot != "":
		args.append("--pilot=" + pilot)
	if game_dir != "":
		args.append("--game=" + game_dir)
	args += net_args
	print("pojedynek: start %s" % [args])
	Engine.set_meta("oa_args", args)
	Engine.set_meta("oa_return_scene", "res://scenes/frontend.tscn")
	loading_idx = randi() % 25 + 1
	load_lo = 0
	load_hi = 30
	load_pos = 0
	Engine.set_meta("oa_loading_idx", loading_idx)   # to samo tło dla paska w misji (Etap 223)
	_loading_title(OaHouseLevel.display_name(lvl, language))
	screen = "loading"
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/mission.tscn")

# Etap 312: tytuł ekranu ładowania Rozszerzonego (OaLoadingExt)
func _loading_title(t: String) -> void:
	Engine.set_meta("oa_loading_title", t)
	Engine.set_meta("oa_language", language)

# Etap 210 — pobranie poziomu przed wejściem do gry [kod NfServer::PollRemote 0x1005b0e0 / GetRemoteFile 0x1005c290]:
# połączenie (Challenge → Accepted), prośba 0x20000003 (0x8c B: „nbn ”, u32 1, bajt 0, ścieżka
# `Game\Missions\Levels\<poziom>.level` — pomiar Etapu 194), 0x30000005 {id klienta, id serwera, tryb, rozmiar},
# potwierdzenia 0x20000004 {id serwera} po informacji i po każdym kawałku 0x30000006, koniec 0x30000007; pasek
# postępu jak DownloadProgress (zakres 0–100, pozycja = pobrane / rozmiar). Port pobiera plik osobnym połączeniem przed
# misją, oryginał — w trakcie dołączenia [uproszczenie: kolejność]; GCCS nie jest porównywany (brak w NetServerInfo).
func _download_level(addr: String, port: int, lvl: String) -> bool:
	var c := OaNetUdp.Client.new()
	if not c.open():
		return false
	loading_idx = randi() % 25 + 1
	load_lo = 0
	load_hi = 100
	load_pos = 0
	screen = "loading"
	var t0 := Time.get_ticks_msec()
	c.connect_to(addr, port, t0)
	var data := PackedByteArray()
	var size := -1
	var ok := false
	while Time.get_ticks_msec() - t0 < 30000:
		await get_tree().process_frame
		var now := Time.get_ticks_msec()
		for m in c.poll(now):
			match int(m["type"]):
				OaNetUdp.CONNECTED:
					var rq := "nbn ".to_ascii_buffer() + OaNetEvent.u32(1) + PackedByteArray([0]) \
						+ ("Game\\Missions\\Levels\\%s.level" % lvl).to_ascii_buffer()
					rq.resize(0x8c)
					c.put(OaNetGame.FILE_REQ, rq, true, now)
				OaNetGame.FILE_INFO:
					var d: PackedByteArray = m["data"]
					if d.size() >= 0x10:
						size = int(d.decode_u32(0xc))
						c.put(OaNetGame.FILE_ACK, OaNetEvent.u32(d.decode_u32(4)), true, now)
						if size == 0:
							break
				OaNetGame.FILE_DATA:
					var d2: PackedByteArray = m["data"]
					data.append_array(d2.slice(4))
					c.put(OaNetGame.FILE_ACK, OaNetEvent.u32(d2.decode_u32(0)), true, now)
					if size > 0:
						load_pos = mini(100, int(100.0 * data.size() / size))
				OaNetGame.FILE_END:
					ok = size > 0 and data.size() == size
				OaNetUdp.DISCONNECTED:
					c.close()
					return false
		c.flush()
		queue_redraw()
		if ok or size == 0:
			break
	c.close()
	if not ok:
		return false
	DirAccess.make_dir_recursive_absolute(OaHouseLevel.SAVE_DIR)
	var f := FileAccess.open(OaHouseLevel.user_path(lvl, ".level"), FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	print("pojedynek: pobrano poziom %s (%d B) od %s:%d" % [lvl, data.size(), addr, port])
	return true

func _move_sel(d: int) -> void:
	var prev := selected
	selected = clampi(selected + d, 1, _max_sel())
	if selected != prev:
		_missel_sound("mission")
	_pick_default_aircraft()

func _max_sel() -> int:
	if single:
		return 10
	return 10 if done[side] else min(progress[side] + 1, 10)

# Kody ekranu wyboru misji (Etap 265, R98) [kod]: obiekt ekranu (konstruktor 0x401000) dziedziczy AfCheatCallback
# i rejestruje AfCheat::AddCheat „prometheus” (0) i „icarus” (1) (0x401043 / 0x401059; destruktor RemoveCheat 0x4015e5);
# CheatCode (0x404c10) — oba grają `hidden` (Sound\Frontend, indeks 4, 0x405430):
#   0 „prometheus”: pola postępu obu stron := 9, wybrana := 10 (+0x4c8 / +0x4e4 / +0x4e8 / +0x504 = 9, +0x4cc / +0x4ec /
#     +0x4f0 = 10), odprawa „%s%d.brf” z 10, strona 0 — tylko w pamięci, bez zapisu profilu;
#   1 „icarus”: +0x4d0 := 1 i lista samolotów +0x100 := chunk AIRS z Game\Missions\Briefing\AllAircrafts.brf;
#     wejście do odprawy (0x4024f6) bierze wtedy tę listę zamiast AIRS misji.
# AfCheat::Input (AfEngine 0x100383e0) z WM_CHAR (Dogfighter.exe 0x410c4a, bez „§” 0xa7): tylko litery a–z / A–Z
# (inne znaki pomijane bez zerowania), bufor 32 ostatnich liter (podwójna tablica +0x4 / +0x24), dopasowanie strstr
# z rozróżnieniem wielkości liter (0x1003842e) dla każdego kodu, pierwsza litera dopasowania := 0xff (bez ponownego
# wyzwolenia), potem Execute → CheatCode(id). Kody silnika („hacker”, „gogates” — konsola) i edytora („extra”,
# „freerotate”) — poza tym ekranem [nieprzeniesione].
var cheat := _new_cheat()        # OaCheat (scripts/cheat.gd)
var cheat_buf: Array:
	get: return cheat.buf
var cheat_all_aircraft := false
# Etap 284 (E6) [rozszerzenie]: „Misja pojedyncza” — ekran wyboru misji z wszystkimi misjami obu stron i wszystkimi
# samolotami (AllAircrafts.brf jak kod „icarus”), wynik bez zapisu do profilu (mission_game --single); oryginał ma tylko
# kampanie (misje 1…postęp + 1) i pojedynek sieciowy
var single := false
var _single_back: Array = []

func _open_single() -> void:
	if pilot == "":
		_open_pilots()
		return
	single = true
	selected = clampi(selected, 1, 10)
	_pick_default_aircraft()
	screen = "missel"
	kb_focus = -1

static func _new_cheat() -> OaCheat:
	var c := OaCheat.new()
	c.add("prometheus", 0)
	c.add("icarus", 1)
	return c

func cheat_input(c: String) -> void:
	for id in cheat.input(c):
		_cheat_code(id)

func _progress_saved() -> Dictionary:
	var R = Roster.new()
	if pilot != "" and R.load_file("user://Rosters/%s.roster" % pilot):
		return {"allied": clampi(R.get_int("ALMI"), 0, 9), "axis": clampi(R.get_int("AXMI"), 0, 9)}
	return progress

func _cheat_code(id: int) -> void:
	_fe_sound("hidden")
	if id == 0:
		for sd in ["allied", "axis"]:
			progress[sd] = maxi(progress[sd], 9)
		selected = 10
		page = 0
		_pick_default_aircraft()
	else:
		cheat_all_aircraft = true

func _airs() -> Array:
	if cheat_all_aircraft or single:
		return briefing("", -1).get("AIRS", [])
	return briefing(side, selected).get("AIRS", [])

func _switch_side() -> void:
	_missel_sound("side")
	side = "axis" if side == "allied" else "allied"
	if not single:   # misja pojedyncza: numer zostaje (Etap 284)
		selected = _max_sel()
	_pick_default_aircraft()

# ------------------------------------------------------------------ dane kampanii (jak scripts/campaign.gd)

func _scan_pilots() -> void:
	pilots.clear()
	var d := DirAccess.open("user://Rosters")
	if d:
		for f in d.get_files():
			if f.to_lower().ends_with(".roster"):
				pilots.append(f.get_basename())
	# Etap 277 [kod + pomiar Wine]: GadFileListbox::ListFiles (AfEngine 0x1006ebf0) dodaje pliki w kolejności
	# FindFirst / FindNext (NTFS: alfabetycznie bez wielkości liter), a GadFileEntry dopisuje na początek listy (Attach
	# bez flag) — lista odwrócona: precell, oatest5, oatest10 (zrzut z Wine); zaznaczony pierwszy (ostatnio dołączony)
	pilots.sort_custom(func(a, b): return String(a).to_upper() > String(b).to_upper())

func _select_pilot(name: String) -> void:
	pilot = name
	progress = {"allied": 0, "axis": 0}
	done = {"allied": false, "axis": false}
	side = "allied"
	var R = Roster.new()
	if R.load_file("user://Rosters/%s.roster" % pilot):
		progress["allied"] = clampi(R.get_int("ALMI"), 0, 9)
		progress["axis"] = clampi(R.get_int("AXMI"), 0, 9)
		done = {"allied": R.get_int("ALMI") >= 10, "axis": R.get_int("AXMI") >= 10}
		side = "allied" if R.get_int("THRD", 1) == 1 else "axis"
	selected = _max_sel()
	_pick_default_aircraft()
	_save_cfg()

func _create_pilot(name: String, pict := "pilot01") -> bool:
	name = name.strip_edges()
	if name == "" or not name.is_valid_filename() or pilots.has(name):
		return false
	var R = Roster.new()
	R.set_string("NAME", name)
	R.set_string("PICT", pict)
	R.add_medal("medal_rookie")
	R.set_int("THRD", 1)
	R.save_file("user://Rosters/%s.roster" % name)
	_scan_pilots()
	_select_pilot(name)
	return true

func _state(n: int) -> String:
	if single:
		return "dostępna"
	if n <= progress[side] or done[side]:
		return "ukończona"
	return "dostępna" if n == progress[side] + 1 else "zablokowana"

func briefing(sd: String, n: int) -> Dictionary:
	var key := "AllAircrafts" if n < 0 else "%s%d" % [sd, n]   # n < 0: AllAircrafts.brf (kod „icarus”)
	if brf_cache.has(key):
		return brf_cache[key]
	var data := OaUi.read("Game/Missions/Briefing/%s.brf" % key)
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
		elif id == "SELA":
			out[id] = v.get_string_from_ascii().strip_edges()
		elif id in ["NAME", "OUTL", "TEXT", "PRIM", "SCND", "OUT2", "TXT2"]:
			out[id] = mg.decode_game_text(v, pl).strip_edges()
		off += 8 + n2
	brf_cache[key] = out
	return out

func _pick_default_aircraft() -> void:
	aircraft = String(briefing(side, selected).get("SELA", ""))

func _cycle_aircraft(fwd: bool) -> void:
	var airs: Array = _airs()
	if not airs.is_empty():
		var i := airs.find(aircraft)
		i = (i + (1 if fwd else -1) + airs.size()) % airs.size()
		aircraft = airs[i]

# Nazwa modelu: chunk NAME pliku Game/Objects/AirCrafts/<typ>.object („@3008” → tekst 3008 pakietu języka, „Hawker
# Hurricane”) — zrzut odprawy z Wine pokazuje pełną nazwę [pomiar + dane]; bez pliku — typ bez „Ac”.
func _ac_name(t: String) -> String:
	var d := OaUi.read("Game/Objects/AirCrafts/%s.object" % t)
	var o := 8
	while o + 8 <= d.size():
		var tag := d.slice(o, o + 4).get_string_from_ascii()
		var n := d.decode_u32(o + 4)
		if tag == "NAME":
			var v := d.slice(o + 8, o + 8 + n).get_string_from_ascii()
			if v.begins_with("@") and v.substr(1).is_valid_int():
				return T(int(v.substr(1)), t.trim_prefix("Ac"))
			return v if v != "" else t.trim_prefix("Ac")
		o += 8 + n
	return t.trim_prefix("Ac")

var loading_idx := 1
# Pasek postępu ładowania (Etap 172) — DownloadProgress / Progress* w AfEngine [kod]:
# - ProgressInit (0x1004dfd0): tło load<rand()%25+1>_1…12, start 0, koniec 100, pozycja 0;
#   ProgressRange(s, k) (0x1004e0a0) ustawia zakres przy 0 ≤ s < k ≤ 100; ProgressUpdate(p, tekst) (0x1004e110) pozycję;
# - Render (0x1004df30): prostokąt 0x000000 w (52, 427) 394 × 9, na nim 0x41b428 o szerokości
#   3.94·(s + (k − s)·0.01·p), dopiero potem 12 kafli tła (okno paska w kaflach jest przezroczyste);
# - zakresy misji (NfMission 0x1002e013…0x1002e87c): 0–30, 30–40, 40–50, 50–90, 90–95, 100.
# Misja (Etap 223, R67) i edytor domu (Etap 272, R115) rysują pasek w trakcie wczytywania (OaLoading) — tutaj tylko pierwsza klatka.
var load_lo := 0
var load_hi := 100
var load_pos := 0

func _fe_shot(path: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	OaDisplay.quit(get_tree())

func _draw_loading() -> void:
	var w := 3.94 * (load_lo + (load_hi - load_lo) * 0.01 * load_pos)
	draw_rect(Rect2(52, 427, 394, 9), Color8(0, 0, 0))
	if w > 0.0:
		draw_rect(Rect2(52, 427, w, 9), Color8(0x41, 0xb4, 0x28))
	_bg12(FE + "LoadingScreen/load%d_" % loading_idx)

# Etap 287 (E7): świat generatora — dom pojedynku albo dom złożony z pokoi domów gry (DF_GEN 3–5)
func _gen_world(ws: Array, sd: int) -> String:
	var kind := int(df["gdiff"]) / 3
	if kind == 0:
		return ws[sd % ws.size()]
	var mode: int = [OaLevelGen.MODE_HOUSE, OaLevelGen.MODE_POOL, OaLevelGen.MODE_HOUSE_POOL, OaLevelGen.MODE_POOL2,
		OaLevelGen.MODE_HOUSE_POOL2][kind - 1]
	return OaLevelGen.new().compose_world(sd, int(df["gdiff"]) % 3, ["Dom_%d", "Basen_%d", "DomBasen_%d", "Tropik_%d",
		"DomTropik_%d"][kind - 1] % sd, mode)

# Etap 286 (E7) [rozszerzenie]: misja z generatora (OaLevelGen.generate_mission) — losowy dom pojedynku, trudność
# i samolot z okna pojedynku (wiersze „Generator poziomów” i „Samolot”), start jak misja pojedyncza (bez zapisu profilu).
func _start_generated() -> void:
	OaMenuExt.remember({"tryb": "generator"})   # Etap 298: „Kontynuuj”
	var ws := OaLevelGen.worlds()
	if ws.is_empty():
		_toast("Brak danych kolizji domów (converted/collision).")
		return
	var sd := int(Time.get_unix_time_from_system()) % 100000
	var ac: String = DF_AIRCRAFT[df["ac"]]
	var w := _gen_world(ws, sd)
	if w == "":
		_toast("Generator: nie udało się złożyć domu.")
		return
	var nm: String = OaLevelGen.new().generate_mission_and_save(w, sd, int(df["gdiff"]) % 3, "", ac)
	if nm == "":
		_toast("Generator: nie udało się zbudować misji.")
		return
	var args := ["--usermission=" + nm, "--pilot=" + pilot, "--language=" + language, "--aircraft=" + ac]
	if game_dir != "":
		args.append("--game=" + game_dir)
	print("generator: start %s (%s)" % [nm, ac])
	Engine.set_meta("oa_args", args)
	Engine.set_meta("oa_return_scene", "res://scenes/frontend.tscn")
	Engine.set_meta("oa_campaign_args", ["--pilot=" + pilot, "--game=" + game_dir, "--language=" + language])
	loading_idx = randi() % 25 + 1
	load_lo = 0
	load_hi = 30
	load_pos = 0
	_loading_title("Misja z generatora" if language != "English" else "Generated mission")
	Engine.set_meta("oa_loading_idx", loading_idx)
	screen = "loading"
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().change_scene_to_file("res://scenes/mission.tscn")

func _start() -> void:
	var m := "%sMission%d" % ["Allied" if side == "allied" else "Axis", selected]
	var args := ["--mission=" + m, "--pilot=" + pilot, "--language=" + language, "--aircraft=" + aircraft]
	if single:
		args.append("--single")
		Engine.set_meta("oa_single", [side, selected, aircraft])
	if game_dir != "":
		args.append("--game=" + game_dir)
	if OS.has_environment("OA_CAMPAIGN_EXTRA"):
		args.append_array(OS.get_environment("OA_CAMPAIGN_EXTRA").split(" ", false))
	print("kampania: start %s (%s)" % [m, aircraft])
	var bt := OaCampaignExt.clean(String(briefing(side, selected).get("NAME", ""))).replace("\n", " ")
	_loading_title(("%s · %s" % [("Alianci" if side == "allied" else "Oś") if language != "English" else ("Allies" if side == "allied" else "Axis"), bt]) if bt != "" else m)
	Engine.set_meta("oa_args", args)
	Engine.set_meta("oa_return_scene", "res://scenes/frontend.tscn")
	Engine.set_meta("oa_campaign_args", ["--pilot=" + pilot, "--game=" + game_dir, "--language=" + language])
	# ekran ładowania: ProgressInit (AfEngine 0x1004dfd0) wybiera tło rand() % 25 + 1, ProgressLoadBackground
	# (0x1004dc80) wczytuje graphics\frontend\loadingscreen\load<N>_1…12 w siatce 12 kafli [kod]
	loading_idx = randi() % 25 + 1
	load_lo = 0
	load_hi = 30
	load_pos = 0
	Engine.set_meta("oa_loading_idx", loading_idx)   # to samo tło dla paska w misji (Etap 223)
	screen = "loading"
	queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	if OS.has_environment("OA_LOADING_HOLD"):   # test: przytrzymanie ekranu ładowania do zrzutu
		await get_tree().create_timer(float(OS.get_environment("OA_LOADING_HOLD"))).timeout
	get_tree().change_scene_to_file("res://scenes/mission.tscn")

# ------------------------------------------------------------------ napisy końcowe (Etap 84)
# Ekran napisów (NfRenderObject 0x415810, Update 0x415a80, Render 0x415b30; menu główne pozycja 7, a po ostatniej
# misji kampanii — polecenie „creds”, gdy zmienna threadend ≠ 0, 0x406c96) [kod]:
# - grupa tekstur graphics\frontend\creditscreen; ramka creds_<s>1…12 (s = „al” dla threadend 1, „ax” dla 3,
#   inaczej „”) w 12 kaflach jak inne ekrany; napisy creds_text_1…N (N ≤ 50), tła backgr_1…M, szum noise1…8;
#   po wczytaniu „set threadend 0”; muzyka „cd_play 3”;
# - Update(dt): t += 0.2·dt; y −= 15·dt; gdy y ≤ 53 — y += 256 i następny napis, po ostatnim y = 335 od pierwszego;
#   tło = ftol(t) mod M;
# - Render: tło bieżące i następne rozciągnięte w (247, 53) 344×282 z przenikaniem a = ftol(f³·255), f = część
#   ułamkowa t (następne alfa a, bieżące 255 − a); napisy poprzedni / bieżący / następny w (291, ftol(y) ∓ 256)
#   jako 9 warstw i = 9…1: alfa (1 − 0.1·i)·255, drganie x i y = rand·(10i + 20)/2¹⁹; szum 32×32 na x 247…607,
#   y 53…351 w szarości 127 + rand>>10; na wierzchu ramka.
var cr_side := ""
var cr_y := 335.0
var cr_idx := 0
var cr_t := 0.0
var cr_n := 0
var cr_bg := 0
const CR := "Graphics/Frontend/CreditScreen/"

func _open_credits(threadend: int) -> void:
	cr_side = "al" if threadend == 1 else ("ax" if threadend == 3 else "")
	cr_y = 335.0
	cr_idx = 0
	cr_t = 0.0
	cr_n = 0
	while cr_n < 50 and OaUi.tex(CR + "creds_text_%d" % (cr_n + 1)) != null:
		cr_n += 1
	cr_bg = 0
	while cr_bg < 50 and OaUi.tex(CR + "backgr_%d" % (cr_bg + 1)) != null:
		cr_bg += 1
	screen = "credits"

func _credits_update(dt: float) -> void:
	cr_t += dt * 0.2
	cr_y -= dt * 15.0
	if cr_y <= 53.0:
		cr_y += 256.0
		if cr_n > 0:
			cr_idx += 1
			if cr_idx > cr_n:
				cr_y = 335.0
				cr_idx = 0

func _credits_text(i: int) -> Texture2D:
	return OaUi.tex(CR + "creds_text_%d" % (i + 1)) if i >= 0 and i < cr_n else null

func _draw_credits() -> void:
	var tv := Rect2(247, 53, 344, 282)
	if cr_bg > 0:
		var cur := int(cr_t) % cr_bg
		var t0 := OaUi.tex(CR + "backgr_%d" % (cur + 1))
		var t1 := OaUi.tex(CR + "backgr_%d" % ((cur + 1) % cr_bg + 1))
		var f := cr_t - floorf(cr_t)
		var a := int(f * f * f * 255.0)
		if t1: draw_texture_rect_region(t1, tv, Rect2(0, 0, 255, 255), Color8(255, 255, 255, a))
		if t0: draw_texture_rect_region(t0, tv, Rect2(0, 0, 255, 255), Color8(255, 255, 255, 255 - a))
	if cr_n > 0:
		var i := 9
		var amp := 90
		while amp > 0:
			var col := Color8(255, 255, 255, int((1.0 - i * 0.1) * 255.0))
			var jx := float(randi() % 32768) * float(amp + 20) / 524288.0
			var jy := float(randi() % 32768) * float(amp + 20) / 524288.0
			for d in [-1, 0, 1]:
				var t := _credits_text(cr_idx + d)
				if t:
					draw_texture_rect_region(t, Rect2(291 + jx, int(cr_y) + 256 * d + jy, 254.5, 254.5),
						Rect2(0, 0, 254.5, 254.5), col)
			i -= 1
			amp -= 10
	var g := 127 + ((randi() % 32768) >> 10)
	var nc := Color8(g, g, g, 255)
	var x := 247.0
	while x < 608.0:
		var y := 53.0
		while y < 352.0:
			var nt := OaUi.tex(CR + "noise%d" % (randi() % 8 + 1))
			if nt:
				draw_texture(nt, Vector2(x, y), nc)
			y += 32.0
		x += 32.0
	_bg12(CR + "creds_" + cr_side)
