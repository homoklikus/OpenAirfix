# OpenAirfix — prototyp misji (Etap 17).
#
# Łączy: scenę poziomu (level2godot), skrypt misji AFS (OaMission, libs/oaafs),
# model lotu (OaAircraft, docs/FLIGHT_MODEL.md) i broń (docs/WEAPONS.md).
# Host funkcji AFS, wyzwalacze i drzwi działają według docs/AFS.md („Odpalanie wyzwalaczy”,
# „Obsługa zdarzeń po stronie aktorów”). AI jest uproszczone (oryginalne AfAI nie jest jeszcze rozebrane).
#
# Uruchomienie: godot --path godot res://scenes/mission.tscn [-- --mission=AlliedMission1 --game=<katalog gry>]
# (launcher: przycisk Graj). Bez --game skrypty są czytane z work/extracted/Resource.
# Sterowanie: W/S przepustnica, strzałki ster wysokości i lotki, spacja ogień, R restart, Esc wyjście.
extends Node3D

const Weapons := preload("res://scripts/weapons.gd")
const GroundAI := preload("res://scripts/ground_ai.gd")
const WaterUnit := preload("res://scripts/water_unit.gd")
const AirAI := preload("res://scripts/air_ai.gd")
const Skins := preload("res://scripts/skins.gd")

var mission_name := "AlliedMission1"
var resource_dir := ""
var game_dir := ""             # katalog gry gracza: skrypty wprost z Resource.up
var language := "Polski"
var aircraft_override := ""    # --aircraft=AcTyphoon (zamiast SELA z odprawy)
var autopilot := ""            # tryb testowy: "" | "takeoff"
var quit_after := 0.0          # tryb testowy: zakończ po N s
var shot_path := ""            # tryb testowy: zrzut ekranu przy wyjściu
var watch := ""                # tryb testowy: dziennik pozycji aktora co 2 s
var pilot_name := ""           # --pilot=<nazwa>: zapis profilu user://Rosters/<nazwa>.roster (Etap 51)
var fake_pickup := ""          # tryb testowy: "<typ>@<s>" — zdarzenie podniesienia znajdźki bez lotu
# tryb Pojedynek (Etap 72, scripts/dogfight.gd): --dogfight=<poziom użytkownika> --bots=N --fraglimit=N
# --timelimit=<min> --teamplay=0|1
var dogfight_level := ""
var df_bots := 3
var df_bots_set := false   # Etap 284: serwer ma boty tylko z jawnym --bots=N
var df_lives := 0   # Etap 284 (E6) [rozszerzenie]: życia w pojedynku (0 — bez limitu, jak oryginał)
var df_skip_settings := false   # Etap 299 (E10): maszyna wybrana na ekranie „Pojedynek” — bez okna „Ustawienia gracza” [rozszerzenie]
var df_fraglimit := 10
var df_timelimit := 0.0
var df_teamplay := false
var dogfight: Node = null
# Etap 193: gra sieciowa pojedynku (--net-host[=port] / --net-join=adres[:port], --net-name=, --net-max=)
var net_mode := ""
var net_addr := "127.0.0.1"
var net_port := 19400
var net_gamename := ""
var net_max := 8

var mission: OaMission
var pid := 0
var level_root: Node3D
var weapons: Node3D
var snd: OaSound
var hud: CanvasLayer
var lbl_msgs: Label
var lbl_status: Label
var lbl_result: Label
var camera: Camera3D

var aircraft_types := {}
var texts := {}
var actors := {}       # uid → Dictionary
var by_name := {}      # nazwa (małe litery) → uid
var next_uid := 1000
var triggers := {}     # uchwyt → Dictionary
var next_trigger := 1
var pickups := []      # Dictionary {node, type, room}
var start_positions := []
var rooms := {}        # nazwa → AABB (świat)
var player_uid := 0
var messages := []     # [{text, until}]
var result := ""
var time := 0.0
var ai_weapon := 0
var _takeoff_t := -1.0        # chwila rozpoczęcia wznoszenia (--autopilot=takeoff)
var _accel_dt := 1.0 / 60.0   # krok fizyki Godota (pomiar --autopilot=accel)
var _next_held := false        # Space „use next” — reakcja na wciśnięcie, nie przytrzymanie
var spawn_requested := false
var spawned_fired := false
var mission_log: Array[String] = []
var gctl: Array = []   # diagnostyka Etapu 156 (OA_GCTL)

# ------------------------------------------------------------------ start

var oa_dub := preload("res://scripts/dubbing.gd").new()

func _ready() -> void:
	add_child(oa_dub)
	var vrec := VisRecorder.new()   # Etap 312: zapis położeń po kroku fizyki (płynny obraz)
	vrec.game = self
	vrec.process_physics_priority = 1000
	add_child(vrec)
	OaLightMapLight.provider = self   # Etap 230 (R78): obiekty pokoju dla warstwy mapy światła
	OaLightMapLight._infos.clear()
	if OS.has_environment("OA_GU_VIEW"):   # diagnostyka pojazdów (Etap 59)
		add_child.call_deferred(load("res://tests/_gu_view.gd").new())
	if OS.has_environment("OA_GU_HEAD"):   # diagnostyka pojazdów (Etap 59)
		add_child.call_deferred(load("res://tests/_gu_head.gd").new())
	if OS.has_environment("OA_GU_TIP"):   # diagnostyka prostowania pojazdów (Etap 155)
		add_child.call_deferred(load("res://tests/_gu_tip.gd").new())
	if OS.has_environment("OA_GCTL"):   # diagnostyka Etapu 156 / 159: stery gracza od chwil t0, t1… („t,gaz,wys,lotki;…”)
		for seg in OS.get_environment("OA_GCTL").split(";"):
			gctl.append(Array(seg.split(",")).map(func(x): return float(x)))
	if OS.has_environment("OA_TEST_KILL"):   # test Etapu 166: zestrzelenie gracza po t s (okno wyniku) [projekt własny]
		get_tree().create_timer(float(OS.get_environment("OA_TEST_KILL"))).timeout.connect(
			func(): if player_uid: damage(player_uid, 1.0e6, 0))
	if OS.has_environment("OA_E259_KILL"):   # diagnostyka Etapu 259 (R103): „typ@t” — zabicie pierwszego aktora typu [projekt własny]
		var spec := OS.get_environment("OA_E259_KILL").split("@")
		get_tree().create_timer(float(spec[1]) if spec.size() > 1 else 5.0).timeout.connect(func():
			for u in actors:
				if String(actors[u]["type"]) == spec[0] and actors[u]["alive"]:
					_log("E259: zabicie %s (%s) zdrowie %.1f" % [actors[u]["name"], spec[0], float(actors[u]["health"])])
					damage(u, float(spec[2]) if spec.size() > 2 else 1.0e6, player_uid)   # Etap 260: „typ@t@obrażenia”
					break)
		var tm := Timer.new()
		tm.wait_time = 0.5
		tm.timeout.connect(func():
			for u in actors:
				var aa: Dictionary = actors[u]
				if aa.has("dying"):
					var bb: Basis = aa["node"].global_transform.basis
					_log("E259: %s zdrowie=%.2f żywy=%s poz=%s x=%s y=%s" % [aa["name"], float(aa["health"]), aa["alive"],
						aa["node"].global_position, bb.x, bb.y]))
		add_child.call_deferred(tm)
		tm.autostart = true
	if OS.has_environment("OA_E261_MSG"):   # test Etapu 261 (R100): „tekst@t” — okno ImMpMessage i wysłanie [projekt własny]
		var ms := OS.get_environment("OA_E261_MSG").split("@")
		get_tree().create_timer(float(ms[1]) if ms.size() > 1 else 5.0).timeout.connect(func():
			_command("msgwin")
			if OS.has_environment("OA_E261_SHOT"):   # zrzut otwartego okna z tekstem (bez wysyłania)
				mp_msg.edit.text = ms[0]
				mp_msg.edit.text_changed.emit(ms[0])
				get_tree().create_timer(0.5).timeout.connect(func(): OaDisplay.screenshot(get_tree()))
				return
			if mp_msg and mp_msg.visible:
				mp_msg.edit.text = ms[0]
				mp_msg.edit.text_changed.emit(ms[0])
				_log("E261: tekst pola „%s”" % mp_msg.edit.text)
				mp_msg._submit(mp_msg.edit.text))
	if OS.has_environment("OA_E224_ROOM"):   # diagnostyka Etapu 224: siatki obiektów poziomu w pokoju (R75)
		add_child.call_deferred(load("res://tests/_e224_geo.gd").new())
	if OS.has_environment("OA_DBG165"):   # diagnostyka Etapu 165: obiekty statyczne i ich ciała kolizji
		add_child.call_deferred(load("res://tests/_dbg165.gd").new())
	if OS.has_environment("OA_RADAR_DBG"):   # diagnostyka Etapu 162: aktorzy w zasięgu radaru
		add_child.call_deferred(load("res://tests/_radar_dbg.gd").new())
	if OS.has_environment("OA_AIR_LOG"):   # diagnostyka Etapu 159: zapis orientacji samolotu co klatkę
		add_child.call_deferred(load("res://tests/_air_log.gd").new())
	if OS.has_environment("OA_REPLAY"):   # diagnostyka Etapu 214: odcinek lotu z zapisu oryginału
		add_child.call_deferred(load("res://tests/_replay.gd").new())
	if OS.has_environment("OA_AIR_HEAD"):   # diagnostyka kierunku samolotów AI (Etap 156)
		add_child.call_deferred(load("res://tests/_air_head.gd").new())
	if OS.has_environment("OA_IA"):   # diagnostyka obiektów interaktywnych (Etap 64)
		add_child.call_deferred(load("res://tests/_ia.gd").new())
	if OS.has_environment("OA_IATREE"):   # diagnostyka poddrzew obiektów interaktywnych (Etap 64)
		add_child.call_deferred(load("res://tests/_ia_tree.gd").new())
	if OS.has_environment("OA_NULLS"):   # diagnostyka węzłów interaktywnych (Etap 60)
		add_child.call_deferred(load("res://tests/_nulls.gd").new())
	if OS.has_environment("OA_CNT"):   # diagnostyka: liczba efektów wg rodzaju
		add_child.call_deferred(load("res://tests/_fx_count.gd").new())
	if OS.has_environment("OA_TAIL"):   # diagnostyka ogonów samolotów (Etap 61)
		add_child.call_deferred(load("res://tests/_tail.gd").new())
	if OS.has_environment("OA_SURFN"):   # diagnostyka normalnych wody / bariery (Etap 95)
		add_child.call_deferred(load("res://tests/_surfn.gd").new())
	if OS.has_environment("OA_GROUND"):   # diagnostyka powierzchni pod graczem (Etap 101)
		add_child.call_deferred(load("res://tests/_ground.gd").new())
	if OS.has_environment("OA_ELEV"):   # diagnostyka zgniecenia IaElevator (Etap 92)
		add_child.call_deferred(load("res://tests/_elev.gd").new())
	if OS.has_environment("OA_LM_DBG"):   # diagnostyka warstwy mapy światła (Etap 230)
		add_child.call_deferred(load("res://tests/_lmdbg.gd").new())
	if OS.has_environment("OA_E270_LAWN"):   # test kosiarki IaLawnmower (Etap 270)
		add_child.call_deferred(load("res://tests/_e270_lawn.gd").new())
	if OS.has_environment("OA_FIRE"):   # diagnostyka IaFlammable / FxFire (Etap 60)
		add_child.call_deferred(load("res://tests/_fire.gd").new())
	if OS.has_environment("OA_DOOR_DUMP"):   # diagnostyka drzwi (Etap 58)
		add_child.call_deferred(load("res://tests/_door_dump.gd").new())
	if OS.has_environment("OA_KEYS") and not Engine.has_meta("oa_key_feeder"):   # testy przepływu (tests/key_feeder.gd)
		Engine.set_meta("oa_key_feeder", true)
		get_tree().root.add_child.call_deferred(load("res://tests/key_feeder.gd").new())
	_parse_args()
	Controls.load_all(game_dir)
	OaUi.setup(game_dir, language)
	OaEffects.load_detail(game_dir)
	_load_tables()
	_build_hud()
	snd = OaSound.new()
	add_child(snd)
	OaSound.music(get_tree(), 4)   # ścieżka wyboru misji gra dalej w misji (CdNotify powtarza bieżącą) [kod]
	weapons = Weapons.new()
	weapons.game = self
	add_child(weapons)
	effects = OaEffects.new()
	effects.game = self
	add_child(effects)
	interactives = OaInteractives.new()
	interactives.game = self
	add_child(interactives)
	camera = Camera3D.new()
	# Etap 142: NfEngine (konstruktor AfEngine 0x1003fa35) — CcCamera::SetFov(90): 90° w poziomie przy ekranie 4:3
	# (ogniskowa z połowy szerokości okna, Cc 0x1001a1ac) [kod]. Na ekranach szerszych zachowany kąt pionowy z 4:3:
	# 2·atan(tg 45° · 3/4) = 73.74° [projekt własny: obraz poszerzony w bok, oryginał działał w 640×480].
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.fov = rad_to_deg(2.0 * atan(0.75))
	# Etap 173: odcięcie z NfEngine — near +0x104 = 0.25 (konstruktor 0x1003f9cc), far = zmienna view_distance
	# (polecenie 0x1004a2e6: zakres 0…450 → „zclip_far %d.0”; user.ini gry: 250) [kod]; wcześniej 0.02 / 500
	# [projekt własny]
	camera.near = 0.25
	camera.far = clampf(float(Controls.get_var("view_distance", "250")), 1.0, 450.0)
	add_child(camera)
	camera.current = true
	var env := WorldEnvironment.new()
	var e := Environment.new()
	# Etap 173: tło czarne — gtDirect3D czyści ekran na czarno (Clear 0, Etap 126) [kod]; wcześniej szare [projekt własny]
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 1, 1)
	e.ambient_light_energy = 0.7
	OaDisplay.apply_glow(e)   # Etap 282 (E5) [rozszerzenie]
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.light_energy = 0.8
	add_child(sun)
	_start_mission()

func _parse_args() -> void:
	resource_dir = ProjectSettings.globalize_path("res://").path_join("../work/extracted/Resource").simplify_path()
	# argumenty z ekranu kampanii (scenes/campaign.tscn) mają pierwszeństwo przed wierszem poleceń
	var cmd := Array(OS.get_cmdline_user_args())
	# Etap 220: srand(timeGetTime()) przy starcie gry (Dogfighter.exe 0x41609e) [kod] — bez --seed ziarno z zegara
	OaAircraft.msvcrt_srand(int(Time.get_unix_time_from_system() * 1000.0) & 0xffffffff)
	if Engine.has_meta("oa_args"):
		cmd += Array(Engine.get_meta("oa_args"))
	for a in cmd:
		if a.begins_with("--mission="): mission_name = a.substr(10)
		elif a.begins_with("--resource="): resource_dir = a.substr(11)
		elif a.begins_with("--game="): game_dir = a.substr(7)
		elif a.begins_with("--language="): language = a.substr(11)
		elif a.begins_with("--aircraft="): aircraft_override = a.substr(11)
		elif a.begins_with("--autopilot="): autopilot = a.substr(12)
		elif a.begins_with("--quit-after="): quit_after = float(a.substr(13))
		elif a.begins_with("--shot="): shot_path = a.substr(7)
		elif a.begins_with("--watch="): watch = a.substr(8).to_lower()
		elif a.begins_with("--pickup="): fake_pickup = a.substr(9)
		elif a.begins_with("--pilot="): pilot_name = a.substr(8)
		elif a == "--single": single_mission = true   # Etap 284 (E6): misja pojedyncza bez zapisu profilu
		elif a.begins_with("--usermission="):   # Etap 286 (E7): misja z generatora (OaLevelGen) [rozszerzenie]
			user_mission = a.substr(14)
			single_mission = true
		# test: każdy samolot AI dostaje broń AISetProperty(uid, 1, N) z pełnym magazynkiem (Etap 43)
		elif a.begins_with("--ai-weapon="): ai_weapon = int(a.substr(12))
		elif a.begins_with("--dogfight="): dogfight_level = a.substr(11)
		elif a.begins_with("--bots="):
			df_bots = int(a.substr(7))
			df_bots_set = true
		elif a.begins_with("--fraglimit="): df_fraglimit = int(a.substr(12))
		elif a.begins_with("--timelimit="): df_timelimit = float(a.substr(12))
		elif a.begins_with("--teamplay="): df_teamplay = a.substr(11) in ["1", "true", "tak"]
		elif a.begins_with("--lives="): df_lives = maxi(0, int(a.substr(8)))   # Etap 284 (E6): tryb „Ostatni w powietrzu”
		elif a == "--no-player-settings": df_skip_settings = true
		# Ziarno losowania (Etap 111, test): oryginał losuje od srand(timeGetTime()) przy starcie (Dogfighter.exe
		# 0x41609e) [kod], więc bez ziarna przebiegi się różnią (jak w porcie: globalny generator Godota).
		# --seed=N ustala ciąg dla powtarzalnych przebiegów testowych [projekt własny].
		elif a.begins_with("--seed="):
			seed(int(a.substr(7)))
			OaAircraft.msvcrt_srand(int(a.substr(7)))   # Etap 220: też ciąg MSVCRT rand() (odbudowa ciągu +0x568) [test]
		elif a == "--net-host" or a.begins_with("--net-host="):
			net_mode = "host"
			if a.contains("="): net_port = int(a.get_slice("=", 1))
		elif a.begins_with("--net-join="):
			net_mode = "join"
			var hp: String = a.substr(11)
			net_addr = hp.get_slice(":", 0)
			if hp.contains(":"): net_port = int(hp.get_slice(":", 1))
		elif a.begins_with("--net-name="): net_gamename = a.substr(11)
		elif a.begins_with("--net-max="): net_max = clampi(int(a.substr(10)), 2, 16)
	if dogfight_level != "":
		mission_name = dogfight_level
	if user_mission != "":
		mission_name = user_mission

# Parametry samolotów z typeCreate w AirCraft.type (docs/BINARIES.md, krok 1):
# prędkość %, sterowność %, masa, wytrzymałość, skala; paliwo (pole typu +0x6c) — FUEL niżej (Etap 46).
const AIRCRAFT := {
	"AcMustang": [115, 115, 75, 100, 1], "AcHellcat": [115, 115, 100, 150, 1], "AcDauntless": [75, 90, 150, 100, 1],
	"AcZero": [75, 90, 100, 100, 1], "AcStuka": [90, 75, 150, 200, 1], "AcBf109": [115, 115, 75, 100, 1],
	"AcFw190": [90, 115, 75, 150, 1], "AcMe262": [165, 90, 150, 100, 1], "AcFiatG50": [90, 115, 75, 150, 1],
	"AcSpitfire": [115, 115, 100, 100, 1], "AcHurricane": [90, 90, 150, 75, 1], "AcTyphoon": [90, 90, 100, 150, 1],
	"AcBlackWidow": [75, 90, 150, 200, 1.4], "AcKomet": [165, 90, 150, 100, 1], "AuJunker86": [75, 90, 150, 150, 1],
	"AuLancaster": [75, 90, 150, 150, 1], "AuB17": [75, 90, 150, 150, 1],
}

# paliwo typu (+0x6c, work/research/aircraft_types.json — typeCreate AirCraft.type) [kod]
const FUEL := {"AcMustang": 75, "AcHellcat": 150, "AcDauntless": 150, "AcZero": 150, "AcStuka": 150, "AcBf109": 100,
	"AcFw190": 75, "AcMe262": 75, "AcFiatG50": 75, "AcSpitfire": 100, "AcHurricane": 100, "AcTyphoon": 100,
	"AcBlackWidow": 150, "AcKomet": 75, "AuJunker86": 100, "AuLancaster": 150, "AuB17": 100}

func _load_tables() -> void:
	for k in AIRCRAFT:
		var v: Array = AIRCRAFT[k]
		aircraft_types[k] = {"speed_pct": v[0], "control_pct": v[1], "mass_70": v[2], "health_48": v[3], "scale_e0": v[4],
			"fuel_6c": FUEL.get(k, 100)}
	for k in OaExtAircraft.types():   # Etap 289 (E8): maszyny Rozszerzonej [rozszerzenie]
		var e: Dictionary = OaExtAircraft.TYPES[k]
		var v2: Array = e["params"]
		aircraft_types[k] = {"speed_pct": v2[0], "control_pct": v2[1], "mass_70": v2[2], "health_48": v2[3],
			"scale_e0": v2[4], "fuel_6c": e.get("fuel", 100), "heli": e.get("heli", false)}
	# teksty komunikatów: z konwersji launchera (godot/converted/texts) albo z work/texts
	var root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	for p in ["res://converted/texts/loc_%s.json" % language, root.path_join("work/texts/loc_%s.json" % language)]:
		var t = _read_json(ProjectSettings.globalize_path(p) if p.begins_with("res://") else p)
		if t is Dictionary:
			texts = t.get("text", {})
			break

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))

func _start_mission() -> void:
	mission = OaMission.new()
	add_child(mission)
	mission.set_host(self)
	var dir := resource_dir.path_join("Game/Missions")
	if game_dir != "":
		if not mission.set_game_dir(game_dir, language):
			_show_result("Brak Resource.up w " + game_dir)
			return
		dir = "Game/Missions"   # ścieżki w archiwum
	var script_path := dir.path_join(mission_name + ".afs")
	var incs := PackedStringArray([dir])
	var predefs := {}
	if dogfight_level != "":
		# Pojedynek: Game\Missions\Multiplayer.afs z #include "@userlevel" → User\Save\Levels\<poziom>.afs
		# (Dogfight.mode / NfMain, Etap 72) [kod: treść Multiplayer.afs]
		script_path = dir.path_join("Multiplayer.afs")
		# zapisy edytora domu (Etap 79) przed plikami gry: katalog bezwzględny czytany z dysku (oa_mission.cpp)
		if FileAccess.file_exists(OaHouseLevel.user_path(dogfight_level, ".afs")):
			incs.append(ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR))
		incs.append("User/Save/Levels" if game_dir != "" else resource_dir.path_join("User/Save/Levels"))
		predefs = {"userlevel": dogfight_level + ".afs"}
		dogfight = preload("res://scripts/dogfight.gd").new()
		add_child(dogfight)
		dogfight.lives = df_lives
		if net_mode == "host" and not df_bots_set:
			df_bots = 0
		dogfight.setup(self, dogfight_level, df_bots, df_fraglimit, df_timelimit, df_teamplay,
			aircraft_override if aircraft_override != "" else "AcSpitfire", pilot_name if pilot_name != "" else "Gracz")
	if user_mission != "":
		# Etap 286 (E7): <nazwa>_misja.afs z user://Save/Levels — #include "<nazwa>.afs" jak *_setup.afs kampanii;
		# katalog bezwzględny czytany z dysku (oa_mission.cpp). Teksty komunikatów 99xx z <nazwa>_teksty.json.
		# (ścieżki jak OaLevelGen.mission_path / texts_path — bez odwołania do klasy: cykl wczytywania skryptów)
		var sd := ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR)
		script_path = ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR.path_join(user_mission + "_misja.afs"))
		incs = PackedStringArray([sd, dir])
		var tx = _read_json(ProjectSettings.globalize_path(OaHouseLevel.SAVE_DIR.path_join(user_mission + "_teksty.json")))
		if tx is Dictionary:
			var tl = tx.get(language, tx.get("English", {}))
			if tl is Dictionary:
				texts.merge(tl, true)
	var ok := mission.load_script(script_path, incs, predefs)
	for d in mission.get_diagnostics():
		_log("AFS: " + d)
	if not ok:
		_show_result("Błąd kompilacji skryptu " + mission_name)
		return
	# Kolejność jak w silniku: NewProcess("mission") → SetupLevelData → SetupServer → SetupClient.
	pid = mission.spawn(mission.get_main_object(), "mission")
	mission.fire_event(pid, "SetupLevelData")
	mission.fire_event(pid, "SetupServer")
	mission.fire_event(pid, "SetupClient")

static var _log_file: FileAccess = null   # OA_LOG_FILE: dziennik zapisywany na bieżąco (stdout do pliku jest buforowany) [diagnostyka]
func _log(s: String) -> void:
	mission_log.append("[%7.2f] %s" % [time, s])
	print("[%7.2f] %s" % [time, s])
	if OS.has_environment("OA_LOG_FILE"):
		if _log_file == null:   # dopisywanie (bez obcinania pliku przy ponownym otwarciu)
			var lf := OS.get_environment("OA_LOG_FILE")
			_log_file = FileAccess.open(lf, FileAccess.READ_WRITE if FileAccess.file_exists(lf) else FileAccess.WRITE)
			if _log_file:
				_log_file.seek_end()
		if _log_file:
			_log_file.store_line("[%7.2f] %s" % [time, s])
			_log_file.flush()

# ------------------------------------------------------------------ poziom

# Etap 223 (R67): wczytywanie poziomu z ekranem ładowania jak NfMission (AfEngine 0x1002d8ed…0x1002e884) [kod]:
#   ProgressInit; 0–30 — plik świata (postęp z czytnika, 0x1002e013 / 0x1002e021); 30–40 — plik tła (0x1002e145);
#   40–50 — pętla po chunkach OBJE pliku poziomu, pozycja = i·100 / liczba („Loading %s...”, 0x1002e3e0…0x1002e42b);
#   50–90 — „Building...” z pozycją 0 (0x1002e806 / 0x1002e814); 90–95 — „Painting rooms...” i „Creating
#   instances...” z pozycją 100 (0x1002e829…0x1002e87c); ProgressEnd (0x1002e884).
# Port [projekt własny — inny czytnik danych]: 0–30 = postęp wczytywania sceny Godota (nie czytnika Cc), pętla OBJE tylko odlicza obiekty
# (scena ma je już w sobie), „Building...” obejmuje budowę świata kolizji i aktorów poziomu. Tło ekranu to samo co
# na ekranie ładowania menu (jedno ProgressInit), bez menu — losowane osobnym generatorem [projekt własny].
func _load_level(name: String) -> void:
	if level_root:
		return
	var bg := int(Engine.get_meta("oa_loading_idx", 0))
	if bg <= 0:
		bg = RandomNumberGenerator.new().randi_range(1, 25)
	if not Engine.has_meta("oa_loading_title"):   # Etap 312: tytuł ekranu ładowania, gdy misja startuje bez menu
		Engine.set_meta("oa_loading_title", OaHouseLevel.display_name(dogfight_level, language) if dogfight_level != "" else mission_name)
		Engine.set_meta("oa_language", language)
	var ld := OaLoading.begin(self, bg)
	var vp := get_viewport()
	var d3 := vp.disable_3d
	if ld:
		vp.disable_3d = true   # pod pełnoekranowym tłem scena 3D nie musi się rysować w klatkach wymuszonych
	_load_level_body(name, ld)
	if ld:
		vp.disable_3d = d3
		ld.end()
	if Engine.has_meta("oa_loading_idx"):
		Engine.remove_meta("oa_loading_idx")
	if Engine.has_meta("oa_loading_title"):
		Engine.remove_meta("oa_loading_title")

func _load_scene_progress(path: String, ld: OaLoading) -> PackedScene:
	if ld == null or ResourceLoader.load_threaded_request(path) != OK:
		return load(path)
	var prog := []
	while true:
		var st := ResourceLoader.load_threaded_get_status(path, prog)
		if st != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			break
		ld.update(int(float(prog[0]) * 100.0) if prog.size() > 0 else 0, "")
		OS.delay_msec(10)
	return ResourceLoader.load_threaded_get(path) as PackedScene

func _load_level_body(name: String, ld: OaLoading) -> void:
	_lv_name = name
	if ld:
		ld.set_range(0, 30)
	var path := "res://converted/levels/%s.tscn" % name.to_lower()
	if not ResourceLoader.exists(path):
		path = "res://converted/levels_user/%s.tscn" % name
	# Etap 79: poziom zapisany w edytorze domu (user://Save/Levels) albo poziom z gry bez konwersji — scena
	# budowana z pliku .level (ta sama struktura węzłów co level2godot)
	if FileAccess.file_exists(OaHouseLevel.user_path(name, ".level")) or not ResourceLoader.exists(path):
		var lv := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(name))
		if not lv.is_empty():
			level_root = OaHouseLevel.build_scene(lv, name)
			level_world = lv["world"]
			path = ""
	if path != "":
		var ps: PackedScene = _load_scene_progress(path, ld)
		if ps == null:
			_log("brak sceny poziomu " + path)
			return
		level_root = ps.instantiate()
		var lj = _read_json(ProjectSettings.globalize_path(path.get_basename() + ".json"))
		if lj is Dictionary:
			level_world = lj.get("world", "")
	elif level_root == null:
		_log("brak poziomu " + name)
		return
	add_child(level_root)
	if ld:
		ld.update(100, "")
		ld.set_range(30, 40)
		ld.update(0, "")
	_load_backdrop()
	if ld:
		ld.update(100, "")
		ld.set_range(40, 50)
		var lb := OaHouseLevel.load_bytes(name)
		if lb.is_empty():
			lb = _game_file("Game\\Missions\\Levels\\%s.level" % name)
		var objs: Array = OaHouseLevel.parse_level(lb).get("objects", []).filter(
			func(o): return o.get("kind", "OBJE") == "OBJE")
		for i in objs.size():
			ld.update(int(i * 100.0 / objs.size()), "")
		ld.set_range(50, 90)
		ld.update(0, "Building...")
	var lods := OaLod.mark(level_root)   # Etap 101: niższe LOD — niewidoczne, kolizyjne
	_hide_ccf_hidden(level_root)
	var house0 := level_root.get_node_or_null("House")
	if house0:
		var ncov := _hide_covered_duplicates(house0)
		if ncov > 0:
			_log("przykryte duplikaty siatek domu (późniejszy obiekt wygrywa): %d" % ncov)
	if lods > 0:
		_log("siatki LOD (tylko kolizja): %d" % lods)
	# Znaczniki edytora (MODL: plrbase, *spawn) nie są widoczne w grze.
	for n in level_root.find_children("*", "Node3D", true, false):
		if n.has_meta("level_kind") and n.get_meta("level_kind") == "MODL":
			n.visible = false
	# Kolizje: siatki domu i mebli (w oryginale BSP); pokoje z extras.room.
	var house := level_root.get_node_or_null("House")
	var nfix := OaPrelit.fix(house)   # Etap 138: kolory narożników mnożą teksturę we wszystkich materiałach
	if nfix > 0:
		_log("materiały domu z włączonym kolorem wierzchołka: %d" % nfix)
	OaAircraft.clear_collision_bodies()
	# Etap 37: świat kolizji jak w Cc.dll (pokoje static_bsp, portale, rodzaje powierzchni, obiekty z własnym BSP)
	world_collision = _setup_world_collision(house)
	var matched := {}   # MeshInstance domu → indeks obiektu dynamicznego (ruchome drzwi itp.)
	if world_collision:
		matched = _match_dynamic_objects(house)
	dyn_objects = matched
	for mi in level_root.find_children("*", "MeshInstance3D", true, false):
		# Etap 174: przykryty duplikat (oa_covered) jest tylko niewidoczny — w Cc widoczność (+0x199) nie wpływa na
		# zderzenia, więc kolizja zostaje (bez tego AM5: 1025 → 1017 ciał i inny przebieg misji) [pomiar]
		if not mi.is_visible_in_tree() and not mi.has_meta("oa_covered") \
				and not (OaLod.is_lod(mi) and (mi.get_parent() as Node3D).is_visible_in_tree()):
			continue
		mi.create_trimesh_collision()
		var in_house: bool = house != null and house.is_ancestor_of(mi)
		if in_house:
			var ex = mi.get_meta("extras", null)
			if ex is Dictionary and ex.has("room"):
				var box: AABB = mi.global_transform * mi.get_aabb()
				rooms[ex["room"]] = rooms[ex["room"]].merge(box) if rooms.has(ex["room"]) else box
		if world_collision and in_house and not matched.has(mi):
			continue   # geometria domu pochodzi z danych BSP (niekolizyjne obiekty domu pominięte jak w oryginale)
		# trójkąty dla zderzeń samolotów jak w Cc.dll (OaAircraft.collide_obb_cc, Etap 36)
		var room_idx := -1
		var surf := PackedInt32Array()
		var uniform_surface := 0
		if world_collision:
			if matched.has(mi):
				var o: Dictionary = world_collision["objects"][matched[mi]]
				room_idx = int(o["room"])
				# Etap 57: rodzaj powierzchni obiektu z danych BSP; kolejność trójkątów siatki Godota jest inna niż
				# w danych, więc przenoszony tylko jednolity rodzaj (np. woda wanny Surface01…13 = 15) [kod: dane CCF]
				var osf := PackedInt32Array(o.get("surface", []))
				if osf.size() > 0 and osf.count(osf[0]) == osf.size() and osf[0] != 0:
					uniform_surface = osf[0]
			else:
				room_idx = OaAircraft.world_room_index(_level_room_of(mi))
		for body in mi.get_children():
			if body is StaticBody3D:
				for cs in body.get_children():
					if cs is CollisionShape3D and cs.shape is ConcavePolygonShape3D:
						var fc: PackedVector3Array = cs.shape.get_faces()
						if uniform_surface > 0:
							surf = PackedInt32Array()
							surf.resize(fc.size() / 3)
							surf.fill(uniform_surface)
						OaAircraft.register_collision_body(body, fc, room_idx, surf)
	_log("zderzenia samolotów: %d ciał z trójkątami (Cc.dll), pokoje BSP: %d" % [OaAircraft.collision_body_count(), OaAircraft.world_room_count()])
	_build_router(house)
	# Bazy (Etap 65): każdy węzeł z danymi INS3 GuAllyBase / GuAxisBase w modelu bazy jest osobnym aktorem
	# (budynek, radar, hangar, wóz strażacki…) — _setup_bases
	for n in level_root.find_children("*", "Node3D", true, false):
		var obj: String = String(n.get_meta("object", "")).to_lower()
		if obj.ends_with("ally_base.object") or obj.ends_with("axis_base.object"):
			_setup_base(n, obj.ends_with("ally_base.object"))
	# Obiekty interaktywne (IAOB) jako aktorzy — GetActorByName("door_kidsroom") itd.
	var inter := level_root.get_node_or_null("Interactive")
	if inter and house:
		for n in inter.get_children():
			var target: String = n.get_meta("target", "")
			var null_node: Node3D = house.find_child(target, true, false)
			if null_node == null:
				continue
			var mesh := _mesh_at(house, null_node.global_position)
			var uid := _new_actor(target, n.get_meta("class", "Ia"), null_node, "interactive")
			var a: Dictionary = actors[uid]
			# Etap 183 (R12): pokój jak AfInteractive::GetRoom (AfEngine 0x10017300: węzeł +0x110 → CcSrtNode +0xf4,
			# Cc 0x1000ecd0) — pokój węzła świata z pola room chunku 0x4200 (CcRoom::LoadSceneCcf 0x10028b98…) [kod];
			# wcześniej przybliżenie room_of z prostopadłościanów
			a["room"] = _level_room_of(null_node)
			if OS.has_environment("OA_ROOMDBG"):
				_log("pokój obiektu IAOB %s: %s, room_of=%s" % [target, a["room"], room_of(null_node.global_position)])
			a["mesh"] = mesh
			a["open"] = false
			a["locked"] = false
			a["anim"] = 0.0
	if house:
		_setup_world_interactives(house)
	# Etap 251 [kod + pomiar Wine]: flaga pokoju +0x4c = światło włączone — IaLightswitch 0xbb / 0xbd ustawia 1,
	# 0xbc / 0xbe zeruje (AfEngine 0x10013674 / 0x100137d5), CcRoom::ResetMembers zeruje (Cc 0x1001144a); wszystkie
	# przełączniki poziomów startują włączone (IAOB 01, w AlliedMission7 pokój kids_room ma 1 od startu [pomiar]).
	# Czyta ją reflektor GuSearchlight (ground_ai.gd).
	room_lit.clear()
	for su in actors:
		var sw: Dictionary = actors[su]
		if sw["kind"] == "interactive" and sw["type"] == "IaLightswitch":
			room_lit[String(sw.get("room", ""))] = not bool(sw["open"])
	_setup_breakables()
	if ld:
		ld.set_range(90, 95)
		ld.update(100, "Painting rooms...")
		ld.update(100, "Creating instances...")
	if house and interactives:
		interactives.setup(house)
		if OS.has_environment("OA_IA_LIST"):   # diagnostyka: obiekty interaktywne z położeniem w układzie gry (odbicie z)
			for iu in actors:
				var ia: Dictionary = actors[iu]
				if ia["kind"] == "interactive" and ia["node"] is Node3D:
					var gp: Vector3 = (ia["node"] as Node3D).global_position
					_log("ia %s %s gra (%.3f, %.3f, %.3f) pokój %s" % [ia["type"], ia["name"], gp.x, gp.y, -gp.z, ia.get("room", "")])
					if ia["type"] == "IaDoor":
						var dm: MeshInstance3D = ia.get("mesh")
						_log("  drzwi: INS3 %s°, odchylenie siatki %.4f rad" % [_door_angles().get(String(ia["name"]).to_lower(), "?"), dm.rotation.y if dm else 0.0])
					if ia["type"] == "IaBathtub" and world_collision is Dictionary:
						for wo in world_collision.get("objects", []):
							var ch := String(wo.get("chain", wo.get("null", "")))
							if ch.to_lower().contains("bathtub"):
								_log("  obiekt %s łańcuch %s" % [wo.get("name", ""), ch])
					if ia["type"] == "IaBathtub" and house:   # węzły modelu wanny (0x10009319…: surface%02d, handle, knob_*, strale0*)
						for hn in house.find_children("*", "Node3D", true, false):
							var hs := String(hn.name).to_lower()
							if hs.begins_with("surface") or hs.begins_with("strale") or hs.begins_with("knob") or hs.begins_with("handle") or hs.begins_with("faucet") or hs.begins_with("bathtub"):
								var hp: Vector3 = (hn as Node3D).global_position
								_log("  węzeł %s (%s) gra (%.3f, %.3f, %.3f) rodzic %s" % [hn.name, hn.get_class(), hp.x, hp.y, -hp.z, hn.get_parent().name])

# ------------------------------------------------------------------ bazy (Etap 65)
# Klasa bazy w AfEngine (typy GuAllyBase: drużyna 1, eskadra 1990; GuAxisBase: 3, 1991 — rejestracja 0x10027034,
# typ 0x10001000(db, nazwa, drużyna, eskadra)) [kod]. Silnik tworzy aktora dla KAŻDEGO węzła CcNull modelu z danymi
# INS3 tej klasy (0x1002b150) — w GuAllyBase.ccf: tower, radar, hangar_1, firetruck; w GuAxisBase.ccf: truck1, radar,
# hangar [dane CCF]. Instancja 0x100010c0: zdrowie +0x98 = 20 [kod]. Zdarzenie 0x73 (0x1000156d…): węzeł aktora
# = GetNullByName(nazwa); pierwszy i ∈ 0…9, dla którego w jego poddrzewie jest „normal%d” (GetByName dokładnie),
# wyznacza „broken%d”; węzeł dymu = GetByName("smoke", przedrostek); w poddrzewie „normal%d” światła „twinkler%d”
# (FxPersistentLight) i „rotator”; „broken%d” ukryty bez zderzeń [kod 0x10001653…0x100019c6].
# 0x7d (0x10001d30): zdrowie −= v, przy ≤ 0 Kill (vtable+0xdc = 0x10001e50): 0xbb do siebie, FxExplosionAnim
# w węźle aktora (zdarzenie 0xe3: rozmiar 1.4, kierunek (0, −1, 0)), komunikat 120 przy zniszczeniu przez swojego,
# 0x93 do skryptów [kod]. 0xbb (0x100019d8): 0x87 do świateł (tryb wybuchu), FxSmoke, „normal%d” ukryty bez
# zderzeń, „broken%d” widoczny [kod]. Hierarchię modelu (w Godocie spłaszczonego) dają extras węzłów z ccf2gltf
# 0.5.0 (ccf_parent, ins3_class), a bez nich OaMission.ccf_tree z archiwum gry.
func _object_ccf(obj: String) -> String:
	var d := _game_file(obj)
	var off := 8
	while off + 8 <= d.size():
		var id := d.slice(off, off + 4).get_string_from_ascii()
		var n := d.decode_u32(off + 4)
		if id == "CCFF":
			return d.slice(off + 8, off + 8 + n).get_string_from_ascii()
		off += 8 + n
	return ""

# węzły INS3 danej klasy w pliku CCF (nazwa węzła-właściciela — _ins3_owner)
func _ccf_ins3(ccf: String, cls: String) -> Array:
	var out: Array = []
	var d := _game_file(ccf)
	var i := d.find(73)
	while i >= 0 and i + 0x44 < d.size():
		if d.slice(i, i + 4).get_string_from_ascii() == "INS3" and d.slice(i + 4, i + 0x44).get_string_from_ascii().to_lower() == cls.to_lower():
			var nm := _ins3_owner(d, i)
			if nm != "" and not (nm in out):
				out.append(nm)
		i = d.find(73, i + 1)
	return out

# węzeł modelu spłaszczonego w Godocie: nazwa albo nazwa + liczba (Godot numeruje rodzeństwo o tej samej nazwie)
func _model_part(root: Node, nm: String, mesh: bool) -> Node3D:
	for c in root.find_children(nm + "*", "Node3D", true, false):
		if (c is MeshInstance3D) != mesh:
			continue
		var suf := String(c.name).substr(nm.length())
		if suf == "" or suf.is_valid_int():
			return c
	return null

func _setup_base(n: Node3D, is_ally: bool) -> void:
	var type := "GuAllyBase" if is_ally else "GuAxisBase"
	# hierarchia i węzły INS3: z extras modelu (ccf2gltf ≥ 0.5.0 zapisuje ccf_parent i ins3_class — działa bez
	# archiwum gry), a dla starszych konwersji z pliku CCF w archiwum (OaMission.ccf_tree)
	var tree: Array = []
	var names: Array = []
	for c in n.find_children("*", "Node3D", true, false):
		var ex = c.get_meta("extras") if c.has_meta("extras") else null
		if ex is Dictionary and ex.has("ccf_parent"):
			tree.append({"name": String(c.name), "kind": "m" if c is MeshInstance3D else "n", "parent": String(ex["ccf_parent"])})
			if String(ex.get("ins3_class", "")).to_lower() == type.to_lower():
				names.append(String(c.name))
	if tree.is_empty():
		var ccf := _object_ccf(String(n.get_meta("object", "")))
		tree = mission.ccf_tree(ccf) if ccf != "" and mission else []
		names = _ccf_ins3(ccf, type) if not tree.is_empty() else []
	if names.is_empty():
		# model bez danych hierarchii (konwersja < 0.5.0) i bez archiwum gry: jeden aktor na cały model [uproszczenie]
		OaUi.r87("jeden aktor na model: " + type)
		var bu := _new_actor("", type, n, "ground")
		actors[bu].merge({"team": 1 if is_ally else 3, "squad": 1990 if is_ally else 1991, "health": 20.0,
			"max_health": 20.0, "radius": _radius_of(n), "room": _level_room_of(n)}, true)
		return
	var kids := {}
	for e in tree:
		kids[String(e["parent"])] = kids.get(String(e["parent"]), []) + [e]
	for nm in names:
		var node := _model_part(n, nm, false)
		if node == null:
			continue
		var sub := _subtree(kids, nm)   # [nazwa, rodzaj] w kolejności DFS (bez węzła aktora)
		var idx := -1
		for i in 10:
			for e in sub:
				if e[1] == "n" and e[0] == "normal%d" % i:
					idx = i
					break
			if idx >= 0:
				break
		var bu := _new_actor(nm, type, node, "ground")
		var a: Dictionary = actors[bu]
		# Etap 184 (R12): pokój części = pokój węzła z GetNullByName (+0x568; GetRoom bazy AfEngine 0x10001240 → CcSrtNode
		# +0xf4) [kod]; w AM1 (Wine) węzły części ($uniqueN, kopie instancji) i korzeń instancji mają pokój instancji
		# bazy (kids_room) [pomiar] — wcześniej przybliżenie room_of
		a.merge({"team": 1 if is_ally else 3, "squad": 1990 if is_ally else 1991, "health": 20.0, "max_health": 20.0,
			"base_root": n, "room": _level_room_of(n)}, true)
		var normal: Array = []
		var broken: Array = []
		if idx >= 0:
			for e in _subtree(kids, "normal%d" % idx):
				var mi := _model_part(n, e[0], e[1] == "m")
				if mi:
					normal.append(mi)
			for e in _subtree(kids, "broken%d" % idx):
				var mi := _model_part(n, e[0], e[1] == "m")
				if mi:
					broken.append(mi)
		a["normal"] = normal
		a["broken"] = broken
		for e in sub:
			if String(e[0]).begins_with("smoke"):   # GetByName("smoke", 0) — strncmp, pierwszy w DFS [kod]
				a["smoke_node"] = _model_part(n, e[0], e[1] == "m")
				break
		# broken%d: ukryty, bez zderzeń [kod 0x10001991…]
		for b in broken:
			if b is MeshInstance3D:
				b.visible = false
				_set_part_collision(b, false)
		# ciało aktora z siatek normal%d: 0x73 przypisuje właściciela (uid) całemu poddrzewu węzła aktora —
		# vtable+0x50(uid, 1) w 0x100015f9 — więc trafiony wielokąt należy do aktora (zdarzenie 0x7d) [kod]; statyczne
		# ciała tych siatek wyłączone, żeby nie zasłaniały ciała aktora (to te same wielokąty)
		var inv := node.global_transform.affine_inverse()
		var faces := PackedVector3Array()
		var box := AABB()
		var have := false
		for mi in normal:
			if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null or (not mi.is_visible_in_tree() and not OaLod.is_lod(mi)):
				continue
			var t: Transform3D = inv * (mi as MeshInstance3D).global_transform
			for v in (mi as MeshInstance3D).mesh.get_faces():
				faces.append(t * v)
			var gb: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			box = gb if not have else box.merge(gb)
			have = true
			_set_part_collision(mi, false)
		if faces.size() >= 3:
			OaAircraft.register_actor_body(node, faces)
			a["bsp_body"] = true
		a["radius"] = box.size.length() * 0.5 if have else 0.3
		# światła twinkler%d i rotator w poddrzewie normal%d (AfEngine 0x100016ec…, 0x10001cfc) [kod]
		a["lights"] = []
		if effects and idx >= 0:
			var nsub := _subtree(kids, "normal%d" % idx)
			for ti in 10:
				for e in nsub:
					if e[1] == "n" and e[0] == "twinkler%d" % ti:
						var tw := _model_part(n, e[0], false)
						if tw:
							a["lights"].append(effects.persistent_light(tw.global_position, Color(0.8, 1.0, 0.3), 0.25 * ti, 1.0, 0.25))
			for e in nsub:
				if e[1] == "n" and e[0] == "rotator":
					var rot := _model_part(n, "rotator", false)
					if rot:
						var parts: Array = []
						for re in _subtree(kids, "rotator"):
							var rp := _model_part(n, re[0], re[1] == "m")
							if rp:
								parts.append(rp)
						a["rotator"] = effects.rotator(rot, parts)
		_log("baza %s: %s (normal%d, %d siatek, zniszczona: %d, dym: %s, światła: %d)" % [type, nm, idx,
			normal.size(), broken.size(), a.get("smoke_node").name if a.get("smoke_node") else "—", a["lights"].size()])

func _subtree(kids: Dictionary, nm: String) -> Array:
	var out: Array = []
	for e in kids.get(nm, []):
		out.append([String(e["name"]), String(e["kind"])])
		out.append_array(_subtree(kids, String(e["name"])))
	return out

func _set_part_collision(mi: Node, on: bool) -> void:
	for b in mi.find_children("*", "CollisionObject3D", true, false):
		OaAircraft.set_collision_body_enabled(b, on)

# zniszczenie aktora bazy: Kill 0x10001e50 + 0xbb 0x100019d8 [kod]
func _base_break(uid: int) -> void:
	var a: Dictionary = actors[uid]
	var node: Node3D = a["node"]
	for l in a.get("lights", []):
		l["boom"] = true   # 0x87 — tryb wybuchu FxPersistentLight
	if effects:
		# FxExplosionAnim w węźle aktora — zdarzenie 0xe3 (FxExplosionAnim 0x100066cc): +0x11 położenie, +0x1d v =
		# (0, −1, 0), +0x29 pokój, +0x31 R = 1.4, +0x35 → +0xc4 = 1, +0x39 D = 0 (bez obrażeń), +0x3d = 1 — fala
		# uderzeniowa [kod]. Ślad AfImpactMark::Feed(pos, −v, 0.5R) — na podłodze pod węzłem; dźwięk Xplo1
		# (2R…32R, wysokość 1.1 − 0.15R) ze startu efektu [kod 0x10006770…]
		var bp := node.global_position
		effects.explosion_anim(bp, 1.4, Vector3(0.0, -1.0, 0.0), false, Vector3.UP, -1, true,
			OaAircraft.world_room_index(actor_room(uid)))
		if snd:
			snd.explosion(bp, 1.4)
		var sm = a.get("smoke_node")
		if sm != null and is_instance_valid(sm):
			var g := OaRand.rand() % 255
			effects.smoke((sm as Node3D).global_position, 40.0, 0.9, 0xff000000 | (g * 0x10101), 1.0, 20.0)
	for mi in a.get("normal", []):
		if mi is MeshInstance3D:
			mi.visible = false
	for b in a.get("broken", []):
		if b is MeshInstance3D and not OaLod.is_lod(b):
			b.visible = true
	if a.has("rotator"):
		a["rotator"]["stop"] = true

# ------------------------------------------------------------------ świat kolizji (Etap 37)

var world_collision = null   # Dictionary z OaMission.world_collision albo converted/collision/<świat>.json
var room_geo: Array = []      # pokój (indeks świata) → {tris, surface, portal} w układzie Godota

func _setup_world_collision(house: Node3D) -> Variant:
	if house == null or level_world == "":
		return null
	var d: Dictionary = {}
	if OaCompositeWorld.is_composite(level_world):   # Etap 287: dom złożony — kolizja z pliku domu [rozszerzenie]
		var cj: Dictionary = OaCompositeWorld.load_data(level_world).get("collision", {})
		if cj.is_empty():
			_log("dom złożony: brak pliku %s" % OaCompositeWorld.data_path(level_world))
			return null
		d = _collision_from_json(cj)
	elif mission and mission.has_method("world_collision"):
		d = mission.world_collision(level_world)
	if d.is_empty() or d.has("error"):
		var name := level_world.replace("\\", "/").get_file().get_basename().to_lower()
		var j = _read_json(ProjectSettings.globalize_path("res://converted/collision/%s.json" % name))
		if not (j is Dictionary):
			_log("świat kolizji: brak danych BSP — zderzenia z siatek Godota (przybliżenie)")
			return null
		d = _collision_from_json(j)
	var xf: Transform3D = house.global_transform
	room_geo.clear()
	for i in d["rooms"].size():
		var st: Dictionary = d["static"][i]
		OaAircraft.world_add_room(d["rooms"][i], xf * PackedVector3Array(st["tris"]), PackedInt32Array(st["surface"]), PackedInt32Array(st["portal"]))
		# trójkąty pokoju dla rzutników CcProjector (effects.gd, Etap 90)
		room_geo.append({"tris": xf * PackedVector3Array(st["tris"]), "surface": PackedInt32Array(st["surface"]),
			"portal": PackedInt32Array(st["portal"])})
		var nw := 0
		for sv in PackedInt32Array(st["surface"]):
			if sv == 15:
				nw += 1
		if nw > 0:
			_log("świat kolizji: pokój %s ma %d trójkątów wody (powierzchnia 15)" % [d["rooms"][i], nw])
	for i in d["rooms"].size():
		var pb: Dictionary = d["portal_bsp"][i]
		OaAircraft.world_set_room_portals(i, xf * PackedVector3Array(pb["tris"]), PackedInt32Array(pb["portal"]))
	var nd := 0
	for o in d["objects"]:
		if o.has("tris"):
			nd += 1
	_log("świat kolizji (%s): pokoje %s, obiekty z własnym BSP %d" % ["dom złożony" if OaCompositeWorld.is_composite(level_world) else "BSP oryginału", d["rooms"], nd])
	_load_room_lights(xf)
	_load_radar_lines()
	return d

# ------------------------------------------------------------------ światła pokoi (Etap 132)
# CcLight poziomu (chunk 0x4300: nazwa, wskaźnik, pokój, …, położenie; 0x4310 / 0x4311: natężenie +0x148, kolor +0x13c,
# promień wewnętrzny +0x14c, zasięg +0x150, tekstura — zapis Cc 0x100270a0…0x1002717a) [kod]. Wpisy z pokojem 0 to
# wzorce (CcLight::MakeBlueprint / Clone), działają kopie w pokojach; w 406 światłach poziomów żadne nie ma tekstury
# mapy, więc wszystkie oświetlają wierzchołki obiektów (AddAffectingLights 0x10021150) [pomiar, Etap 132].
# Etap 162 — zarys pokoju na radarze (R59): plik .world, pary chunków LLST (nazwa pokoju) + LDAT (floaty x, z, x, z
# na odcinek); przy wczytaniu nieparzyste (z) × −1, liczba odcinków = floaty / 4 (NfMission 0x1002e284…0x1002e38c) [kod].
# Nazwa → CcWorld::GetRoomByName → GetRoomId; RenderRadar rysuje tylko wpis z id pokoju gracza (0x1003349a…) [kod].
var radar_lines := {}   # nazwa pokoju (małe litery) → PackedFloat32Array [x1, z1, x2, z2, …] w układzie gry
# progi pięter z chunku FLRY (NfMission +0x528/+0x52c/+0x530; bez chunku −3 / 12.5 / 25.5 — 0x1002e1ec) [kod]
var radar_floors := [-3.0, 12.5, 25.5]
func radar_floor(y: float) -> int:
	if y < radar_floors[0]:
		return 0
	if y < radar_floors[1]:
		return 1
	return 2 if y < radar_floors[2] else 3

# Etap 173 (R60): tło BCKD świata (NfMission 0x1002e068…0x1002e17d: LoadScene + węzeł „backdrop” → +0x7c) [kod];
# rysowanie i ruch — OaBackdrop (scripts/backdrop.gd). Bez archiwum gry pliku .world nie ma — bez tła.
var backdrop: Node3D = null

func _load_backdrop() -> void:
	if level_world == "" or not level_world.to_lower().ends_with(".world"):
		return
	var w := OaHouseLevel.parse_world(_game_file(level_world))
	if w.is_empty() or String(w.get("backdrop", "")) == "":
		return
	backdrop = OaBackdrop.create(String(w["backdrop"]))
	if backdrop:
		add_child(backdrop)
		_log("tło %s" % w["backdrop"])

# Etap 173: obiekty z bajtem widoczności 0 w CCF (CcObject +0x199, loader Cc 0x10028dcd; render 0x10020d46 je
# pomija) — ccf2gltf ≥ 0.6.7 `extras.ccf_hidden` (bariery podwórek, „strale” allied_5 / df_7). Kolizja z BSP zostaje.
static func _hide_ccf_hidden(root: Node) -> int:
	var n := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var ex = mi.get_meta("extras") if mi.has_meta("extras") else null
		if ex is Dictionary and bool(ex.get("ccf_hidden", false)):
			mi.visible = false
			n += 1
	return n

# Etap 174: obiekty współpłaszczyznowe — gtDirect3D rysuje z testem D3DCMP_LESSEQUAL (0x10003c17…0x10003c5a), więc przy
# równej głębi wygrywa obiekt rysowany później; CcObject::SetRoom dopisuje na początek listy pokoju (Cc 0x100152b0),
# lista rysowania powstaje przez ponowne dopisywanie na początek (0x10020f22) i jest rysowana od głowy — wygrywa obiekt
# późniejszy w pliku [kod]; potwierdzone zrzutem edytora z Wine (abażur kuchni df_1: wariant „on” po „off”) [pomiar].
# Port: z grup identycznych siatek (ta sama liczba wierzchołków, ten sam obrys, ten sam pokój) zostaje widoczna ta
# z największym `ccf_order` (ccf2gltf ≥ 0.6.8) — przy identycznej geometrii to dokładnie wynik rysowania gry.
static func _hide_covered_duplicates(root: Node) -> int:
	var groups := {}
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null or not m.visible:
			continue
		var ex = m.get_meta("extras") if m.has_meta("extras") else null
		if not (ex is Dictionary) or not ex.has("ccf_order"):
			continue
		var bb: AABB = m.global_transform * m.get_aabb() if m.is_inside_tree() else m.transform * m.get_aabb()
		var nv := 0
		for si in m.mesh.get_surface_count():
			nv += m.mesh.surface_get_array_len(si)
		var key := "%s|%d|%.3f,%.3f,%.3f|%.3f,%.3f,%.3f" % [String(ex.get("room", "")), nv, bb.position.x, bb.position.y,
			bb.position.z, bb.size.x, bb.size.y, bb.size.z]
		var g: Array = groups.get(key, [])
		g.append(m)
		groups[key] = g
	var n := 0
	for k in groups:
		var g: Array = groups[k]
		if g.size() < 2:
			continue
		g.sort_custom(func(a, b): return int(a.get_meta("extras")["ccf_order"]) < int(b.get_meta("extras")["ccf_order"]))
		for i in g.size() - 1:
			g[i].visible = false
			g[i].set_meta("oa_covered", true)
			n += 1
	return n

func _load_radar_lines() -> void:
	radar_lines.clear()
	radar_floors = [-3.0, 12.5, 25.5]
	if OaCompositeWorld.is_composite(level_world):
		# Etap 287: dom złożony — zarysy pokoi z plików .world źródłowych, przekształcone jak części domu; jedno piętro
		radar_floors = [-1000.0, 1000.0, 2000.0]
		var cd := OaCompositeWorld.load_data(level_world)
		for part in cd.get("parts", []):
			var ed := OaCompositeWorld.ext_data(String(part["world_file"]))
			if not ed.is_empty():   # Etap 294 (E9): pokój Rozszerzonej — zarys z jego pliku json (x, z gry)
				var pxf := OaCompositeWorld.arr_xf(part["xform"])
				for ri in (part["rooms"] as Array).size():
					var src: Array = ed.get("radar", {}).get(String(part["rooms"][ri]), [])
					var arr := PackedFloat32Array()
					for i in src.size() / 2:
						var g := pxf * Vector3(float(src[i * 2]), 0, -float(src[i * 2 + 1]))
						arr.append_array([g.x, -g.z])
					if not arr.is_empty():
						radar_lines[String(part["new"][ri]).to_lower()] = arr
				continue
			_load_radar_from(String(part["world_file"]), OaCompositeWorld.arr_xf(part["xform"]), part["rooms"], part["new"])
		for c in cd.get("corridors", []):   # korytarz: krawędzie podłogi (odcinki 3D → x, z gry)
			var e: Array = c.get("outline", [])
			var arr := PackedFloat32Array()
			for i in e.size() / 3:
				arr.append_array([e[i * 3], -e[i * 3 + 2]])
			radar_lines[String(c["name"]).to_lower()] = arr
		_log("radar (dom złożony): zarysy %d pokoi" % radar_lines.size())
		return
	_load_radar_from(level_world, Transform3D(), [], [])

func _load_radar_from(world: String, xf: Transform3D, only: Array, rename: Array) -> void:
	if world == "" or not world.to_lower().ends_with(".world"):
		return
	var d := _game_file(world)
	if d.size() < 8:
		return
	var o := 8
	var cur := ""
	var n_seg := 0
	while o + 8 <= d.size():
		var cid := d.slice(o, o + 4).get_string_from_ascii()
		var n := d.decode_u32(o + 4)
		if cid == "FLRY" and n >= 12 and only.is_empty():
			radar_floors = [d.decode_float(o + 8), d.decode_float(o + 12), d.decode_float(o + 16)]
		elif cid == "LLST":
			cur = d.slice(o + 8, o + 8 + n).get_string_from_ascii().to_lower()
		elif cid == "LDAT" and cur != "" and (only.is_empty() or cur in only):
			var k := n / 4
			var arr := PackedFloat32Array()
			arr.resize(k - k % 4)
			for i in arr.size():
				arr[i] = d.decode_float(o + 8 + i * 4) * (-1.0 if i % 2 == 1 else 1.0)
			if not only.is_empty():
				# układ gry (x, z) → Godot (x, −z) → część domu → gra
				for i in arr.size() / 2:
					var g := xf * Vector3(arr[i * 2], 0, -arr[i * 2 + 1])
					arr[i * 2] = g.x
					arr[i * 2 + 1] = -g.z
				radar_lines[String(rename[only.find(cur)]).to_lower()] = arr
			else:
				radar_lines[cur] = arr
			n_seg += arr.size() / 4
		o += 8 + n
	_log("radar: zarysy %d pokoi, %d odcinków" % [radar_lines.size(), n_seg])

var room_lights := {}   # nazwa pokoju → [{pos, col, inner, range, inten}]
var room_lights_all := {}   # Etap 144: wszystkie światła pokoju (też z teksturą mapy i natężeniem ≤ 0) — lista GetNextLight
                            # dla cienia pojazdu [kod: +0x155 domyślnie 1 (FILE_FORMATS „Etap 132”); kolory CCF = malowanie
                            # wszystkimi światłami, które PaintRoom bierze tylko z +0x155 — pomiar Etapu 134]

func _load_room_lights(xf: Transform3D) -> void:
	room_lights.clear()
	room_lights_all.clear()
	if OaCompositeWorld.is_composite(level_world):
		# Etap 287: dom złożony — światła pokoi z plików CCF domów źródłowych, położenie przez przekształcenie części
		for part in OaCompositeWorld.load_data(level_world).get("parts", []):
			var ed := OaCompositeWorld.ext_data(String(part["world_file"]))
			if not ed.is_empty():   # Etap 294 (E9): pokój Rozszerzonej — światła z jego pliku json (układ Godota)
				_load_room_lights_ext(ed, xf * OaCompositeWorld.arr_xf(part["xform"]), part["rooms"], part["new"])
				continue
			_load_room_lights_from(String(part["world_file"]), xf * OaCompositeWorld.arr_xf(part["xform"]),
				part["rooms"], part["new"])
		_log("światła pokoi (dom złożony): %d pokoi" % room_lights.size())
		_setup_runtime_lit()
		return
	_load_room_lights_from(level_world, xf, [], [])
	_setup_runtime_lit()

# Etap 294 (E9): światła pokoju Rozszerzonej (json: pokój → [{pos, col, inner, range, inten}]) w tej samej postaci co
# z CCF (ccf_light) — bez tekstury mapy, natężenie > 0, więc malują wierzchołki obiektów jak światła pokoi gry
func _load_room_lights_ext(ed: Dictionary, xf: Transform3D, only: Array, rename: Array) -> void:
	var lts: Dictionary = ed.get("lights", {})
	for ri in only.size():
		var rna := String(rename[ri])
		var k := 0
		for l in lts.get(String(only[ri]), []):
			var p: Array = l["pos"]
			var c: Array = l["col"]
			var lt := {"name": "%s_lampa%d" % [String(only[ri]), k], "pos": xf * Vector3(p[0], p[1], p[2]),
				"col": Vector3(c[0], c[1], c[2]), "inner": float(l["inner"]), "range": float(l["range"]),
				"inten": float(l["inten"]), "tex": false, "room_ptr": ri + 1}
			k += 1
			var la: Array = room_lights_all.get(rna, [])
			la.append(lt)
			room_lights_all[rna] = la
			var lst: Array = room_lights.get(rna, [])
			lst.append(lt)
			room_lights[rna] = lst
	_log("światła pokoi Rozszerzonej: %s" % str(rename))

# światła pokoi z pliku .world / CCF; only — tylko te pokoje (puste: wszystkie), rename — nowe nazwy (dom złożony)
func _load_room_lights_from(world: String, xf: Transform3D, only: Array, rename: Array) -> void:
	# plik .world wskazuje geometrię domu chunkiem CCFF (jak _object_ccf)
	var ccf := world
	if ccf.to_lower().ends_with(".world"):
		ccf = _object_ccf(world)
	var d := _game_file(ccf) if ccf != "" else PackedByteArray()
	if d.size() < 14 or d.decode_u16(8) != 0x0001:
		_log("światła pokoi: brak pliku CCF (%s)" % ccf)
		return
	var rooms := {}     # wskaźnik pokoju → nazwa
	var raw: Array = []  # [wskaźnik pokoju, światło]
	var root_end := 8 + d.decode_u32(10)
	for c in _ccf_children(d, 14, mini(root_end, d.size())):
		if c[0] == 0x1000:
			for r in _ccf_children(d, c[1], c[2]):
				if r[0] == 0x1100:
					var nm := _ccf_name(d, r[1])
					if nm[0] != "":
						rooms[d.decode_u32(r[1] + int(nm[1]))] = nm[0]
		elif c[0] == 0x4000:
			for o in _ccf_children(d, c[1], c[2]):
				if o[0] == 0x4300:
					var lt := _ccf_light(d, o[1], o[2], xf)
					if not lt.is_empty() and int(lt["room_ptr"]) != 0:
						raw.append(lt)
					elif not lt.is_empty() and not lt["tex"] and float(lt["inten"]) > 0.0 and only.is_empty():
						world_lights.append(lt)   # Etap 176: lista świateł świata (CcWorld +0x30) — maluje każdy pokój
	_log("światła świata (pokój 0): %d" % world_lights.size())
	var n := 0
	for lt in raw:
		var rna: String = rooms.get(int(lt["room_ptr"]), "")
		if not only.is_empty():
			if not (rna in only):
				continue
			rna = String(rename[only.find(rna)])
		var la: Array = room_lights_all.get(rna, [])
		la.append(lt)
		room_lights_all[rna] = la
		if lt["tex"] or float(lt["inten"]) <= 0.0:
			continue   # z teksturą mapy — rzutowanie (PaintObject), nie wierzchołki [kod]
		var lst: Array = room_lights.get(rna, [])
		lst.append(lt)
		room_lights[rna] = lst
		n += 1
	_log("światła pokoi: %d w %d pokojach (wzorce z pokojem 0 pominięte)" % [n, room_lights.size()])

# Obiekty domu niepomalowane przy wczytaniu (niestatyczne po CcRoom::Freeze — klamki, przełączniki, drzwi z danymi
# węzła; ccf2gltf 0.6.3 znaczy je `extras.ccf_runtime_lit`) gra oświetla w każdej klatce światłami pokoju od farby
# z pliku: render Cc 0x10017d63… (farba +0x18 jako podstawa), lista świateł +0x128 obiektu (AddAffectingLights; światła
# poziomu mają +0x154, ale ono pomija tylko obiekty statyczne) [kod]. Wielokąty z +0x3c = 0 bez światła (0x10017e95).
# Etap 272 (R113) [kod + pomiar danych]: tryb +0x3c = 2 (normalna ściany) — ccf2gltf ≥ 0.6.5 zapisuje normalne ścian;
# „farba płaska” (+0x0 = 0, render 0x10017de0…: jedna wartość na wielokąt) występuje w danych tylko z +0x3c = 0 (bez światła;
# 0 z 2540 siatek oświetlanych na bieżąco w domach, 0 materiałów modeli z +0x0 = 0 i +0x3c ≠ 0) — bez różnicy.
func _setup_runtime_lit() -> void:
	if level_root == null or room_lights.is_empty():
		return
	var n_obj := 0
	var n_surf := 0
	for mi in level_root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		var ex = m.get_meta("extras") if m.has_meta("extras") else null
		if not (ex is Dictionary and ex.get("ccf_runtime_lit", false)) or m.mesh == null:
			continue
		var k := _obj_light_convert_mesh(m, true)
		if k > 0:
			n_obj += 1
			n_surf += k
			_obj_light_set_mesh(m, room_lights.get(String(ex.get("room", "")), []))
	_log("obiekty oświetlane na bieżąco: %d (powierzchnie %d)" % [n_obj, n_surf])
	_setup_instance_lights()

# Etap 176 (R58): światła malujące pokój przy wczytaniu — własne i pokoi, które mają portal do niego (portal_room ≠ pokój)
var _lit_from_cache = null
var world_lights: Array = []
func _paint_lights(room: String) -> Array:
	if _lit_from_cache == null:
		_lit_from_cache = {}
		var data: Dictionary = mission.world_portals(level_world) if level_world != "" and mission and not OaCompositeWorld.is_composite(level_world) else {}
		if not data.has("portals") and level_world != "":
			var j = _world_json()
			if j is Dictionary and j.has("portals"):
				data = {"portals": j["portals"], "rooms": {}}
		var names: Dictionary = data.get("rooms", {})
		for pt in data.get("portals", []):
			var a: String = names.get(pt["room"], pt["room"] if pt["room"] is String else "")
			var b: String = names.get(pt["portal_room"], pt["portal_room"] if pt["portal_room"] is String else "")
			if a == "" or b == "" or a == b:
				continue
			var lf: Array = _lit_from_cache.get(b, [])
			lf.append(a)
			_lit_from_cache[b] = lf
	var out: Array = room_lights.get(room, []).duplicate()
	for src in _lit_from_cache.get(room, []):
		for lt in room_lights.get(src, []):
			var c: Dictionary = lt.duplicate()
			c["oa_via_room"] = src
			out.append(c)
	return out

# Etap 140: obiekty poziomu spoza domu (meble i bazy z level2godot pod Rooms/<pokój>/) — instancje tworzone po malowaniu
# pokoi; statyczne (0xF0B0) kolorem bazowym bez świateł, pozostałe światłami pokoju (opis przy _update_obj_lights).
func _setup_instance_lights() -> void:
	var house := level_root.get_node_or_null("House")
	var n_st := 0
	var n_dyn := 0
	var n_occ := 0
	var t0 := Time.get_ticks_msec()
	# Etap 165 (R58): trójkąty siatek obiektów statycznych jako zasłony przy masce — FreezeAll wstawia zamrożone obiekty
	# do statycznego BSP pokoju (0x10021720) przed malowaniem [kod]; tymczasowe ciała, wyłączane po policzeniu masek.
	# Etap 171: tylko obiekty z +0x19a i +0x19b (FreezeAll 0x1002175b…; 0xF0B1 → +0x19b, Cc 0x10028fac) [kod] —
	# ccf2gltf ≥ 0.6.6 zapisuje `extras.ccf_collide = false` dla statycznych bez 0xF0B1 (starsze konwersje: wszystkie).
	var occ_holders: Array = []
	if not OS.has_environment("OA_NO_STATIC_SHADOW"):
		for mi in level_root.find_children("*", "MeshInstance3D", true, false):
			var mm: MeshInstance3D = mi
			if (house and house.is_ancestor_of(mm)) or mm.mesh == null:
				continue
			var ex0 = mm.get_meta("extras") if mm.has_meta("extras") else null
			if not (ex0 is Dictionary and bool(ex0.get("ccf_static", false)) and bool(ex0.get("ccf_collide", true))):
				continue
			var faces := mm.mesh.get_faces()
			if faces.is_empty():
				continue
			var hold := Node3D.new()
			mm.add_child(hold)
			OaAircraft.register_collision_body(hold, faces, OaAircraft.world_room_index(_level_room_of(mm)), PackedInt32Array())
			occ_holders.append(hold)
	for mi in level_root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if house and house.is_ancestor_of(m):
			continue
		if _obj_light_convert_mesh(m, false) == 0:
			continue
		var ex = m.get_meta("extras") if m.has_meta("extras") else null
		var lts: Array = room_lights.get(_level_room_of(m), [])
		if ex is Dictionary and bool(ex.get("ccf_static", false)):
			n_st += 1
			# Etap 176 (R58): obiekt zamrożony malowany przy wczytaniu — PaintRoom (Cc 0x10007a1d…0x10007a43) maluje
			# światłem jego pokój i przez każdy portal tego pokoju pokój za portalem (dwa portale = dwa malowania) [kod;
			# jak oa::formats::ccf_vertex_paint]; zasłony liczone w pokoju światła
			lts = _paint_lights(_level_room_of(m))
			n_occ += _static_shadow_mask(m, lts, _level_room_of(m))
		else:
			n_dyn += 1
		_obj_light_set_mesh(m, lts)
		if OS.has_environment("OA_DUMP_PAINT"):
			for dn in OS.get_environment("OA_DUMP_PAINT").split(","):
				if String(m.get_path()).contains("/" + dn + "/"):
					_dump_paint(m, lts, dn)
	for hold in occ_holders:
		OaAircraft.set_collision_body_enabled(hold, false)
	_log("obiekty poziomu: statyczne %d (zasłonięte pary wierzchołek–światło %d, %d ms), oświetlane światłami pokoju %d" \
		% [n_st, n_occ, Time.get_ticks_msec() - t0, n_dyn])

# Etap 179 (R58, diagnostyka): jasność narożników obiektu tak, jak liczy ją shader obj_vertex_light (ta sama formuła,
# maska zasłon z UV2.x) — zapis JSON do porównania z farbą CcPolyPaintTriF odczytaną z pamięci gry.
func _dump_paint(m: MeshInstance3D, lights: Array, tag := "") -> void:
	var out := {"node": String(m.get_path()), "lights": [], "verts": []}
	for lt in lights:
		out["lights"].append({"pos": [lt["pos"].x, lt["pos"].y, lt["pos"].z], "col": [lt["col"].x, lt["col"].y, lt["col"].z],
			"inner": lt["inner"], "range": lt["range"], "inten": lt["inten"], "via": lt.get("oa_via_room", "")})
	var xf := m.global_transform
	for si in m.mesh.get_surface_count():
		var sm := m.get_surface_override_material(si) as ShaderMaterial
		var c1 := Vector3(0.25, 0.25, 0.25)
		var c2 := Vector3.ONE
		if sm:
			c1 = sm.get_shader_parameter("c1")
			c2 = sm.get_shader_parameter("c2")
		var arr := m.mesh.surface_get_arrays(si)
		var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv2 = arr[Mesh.ARRAY_TEX_UV2]
		for vi in vs.size():
			var wp := xf * vs[vi]
			var wn := (xf.basis.inverse().transposed() * ns[vi]).normalized()
			var mask := int(uv2[vi].x + 0.5) if uv2 is PackedVector2Array and uv2.size() > vi else 0
			var acc := Vector3.ONE
			for li in mini(lights.size(), 8):
				if (mask >> li) & 1:
					continue
				var lt: Dictionary = lights[li]
				var d: Vector3 = lt["pos"] - wp
				var dn := d.dot(wn)
				var rng: float = lt["range"]
				if dn >= 0.0 and d.length_squared() < rng * rng:
					var dist := d.length()
					var k := dn / maxf(dist, 1e-6)
					if dist > float(lt["inner"]):
						k *= (rng - dist) / (rng - float(lt["inner"]))
					k *= float(lt["inten"])
					acc *= Vector3.ONE - k * Vector3(lt["col"])
			var b := (Vector3.ONE - (Vector3.ONE - c1) * (Vector3.ONE - (Vector3.ONE - acc) * c2)).clamp(Vector3.ZERO, Vector3.ONE)
			out["verts"].append({"s": si, "p": [vs[vi].x, vs[vi].y, vs[vi].z], "n": [ns[vi].x, ns[vi].y, ns[vi].z], "mask": mask, "b": b.x,
				"wp": [wp.x, wp.y, wp.z]})
	var fn := OS.get_environment("OA_DUMP_PAINT_FILE") if OS.has_environment("OA_DUMP_PAINT_FILE") else "user://dump_paint.json"
	var f := FileAccess.open(fn.replace(".json", "_%s_%s.json" % [tag, m.name]), FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	_log("OA_DUMP_PAINT: %s — %d wierzchołków, %d świateł" % [out["node"], out["verts"].size(), lights.size()])

# Etap 164 (R58): obiekty statyczne (0xF0B0) gra maluje światłami pokoju z cieniami (PaintObject Cc 0x10007cb0: odcinek
# światło → wierzchołek, PhLine po statycznym BSP pokoju, zasłonięte światło pomijane w LitPoint) [kod]. Port: maska
# zasłoniętych świateł w UV2.x każdego wierzchołka (kolejność jak lista świateł podana shaderowi); trafienie w promieniu
# 0.1 od wierzchołka nie zasłania (0x100081f5); siatka kopiowana na instancję. Zwraca liczbę zasłoniętych par.
func _static_shadow_mask(m: MeshInstance3D, lights: Array, room: String) -> int:
	if OS.has_environment("OA_NO_STATIC_SHADOW") or lights.is_empty() or m.mesh == null or not (m.mesh is ArrayMesh):
		return 0
	var ri := OaAircraft.world_room_index(room)
	if ri < 0:
		return 0
	var xf := m.global_transform
	var src: ArrayMesh = m.mesh
	var dst := ArrayMesh.new()
	var occ := 0
	var nl := mini(lights.size(), 8)
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv2 := PackedVector2Array()
		uv2.resize(verts.size())
		var cache := {}
		for vi in verts.size():
			var wp := xf * verts[vi]
			var key := Vector3i(roundi(wp.x * 1000.0), roundi(wp.y * 1000.0), roundi(wp.z * 1000.0))
			var mask := 0
			if cache.has(key):
				mask = cache[key]
			else:
				for li in nl:
					var lp: Vector3 = lights[li]["pos"]
					if lp.distance_squared_to(wp) >= pow(float(lights[li]["range"]), 2.0):
						continue
					# PaintObject 0x100081f5: odcinek światło → narożnik; trafienie bliżej niż 0.1 od narożnika
					# (|(1 − t)·d|² < 0.01) nie zasłania [kod; jak oa::formats::ccf_vertex_paint]
					var tri := ri
					if lights[li].has("oa_via_room"):   # Etap 176: światło z pokoju za portalem — zasłony jego pokoju
						tri = OaAircraft.world_room_index(String(lights[li]["oa_via_room"]))
						if tri < 0:
							tri = ri
					var h: Dictionary = OaAircraft.trace_world(lp, wp, tri, false, true)
					if h["hit"]:
						var rr := 1.0 - float(h["t"])
						if rr * rr * lp.distance_squared_to(wp) < 0.01:
							h["hit"] = false
					if h["hit"]:
						mask |= 1 << li
				cache[key] = mask
			if mask != 0:
				occ += 1
			uv2[vi] = Vector2(float(mask), 0.0)
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		var fmt := src.surface_get_format(si) | Mesh.ARRAY_FORMAT_TEX_UV2
		dst.add_surface_from_arrays(src.surface_get_primitive_type(si), arr, [], {}, fmt & ~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		dst.surface_set_material(si, src.surface_get_material(si))
		dst.surface_set_name(si, src.surface_get_name(si))
	var mats: Array = []
	for si in m.get_surface_override_material_count():
		mats.append(m.get_surface_override_material(si))
	m.mesh = dst
	for si in mats.size():
		var sm = mats[si]
		m.set_surface_override_material(si, sm)
		if sm is ShaderMaterial:
			(sm as ShaderMaterial).set_shader_parameter("use_mask", true)
	return occ

# dzieci chunka: [[typ, początek danych, koniec], …]
static func _ccf_children(d: PackedByteArray, o: int, e: int) -> Array:
	return OaObjLight.ccf_children(d, o, e)

# CcLight 0x4300: nazwa, u4, u4 pokój, u4, położenie (0xF040), liczba, obrót, chunki (0x4310 / 0x4311 …)
static func _ccf_light(d: PackedByteArray, o: int, e: int, xf: Transform3D) -> Dictionary:
	return OaObjLight.ccf_light(d, o, e, xf)

# Oświetlenie aktorów dynamicznych (samoloty, pojazdy, łodzie) światłami ich pokoju (Etap 132) [kod; wzór
# w shaders/obj_vertex_light.gdshader]. Materiały cieniowane modelu → ShaderMaterial (kolor1 = extras „ccf_color1”,
# kolor2 = baseColorFactor); wypalone (unshaded / kolory wierzchołków) zostają. Co 0.2 s: nowe materiały (np. po
# zmianie skórki) i zestaw świateł przy zmianie pokoju. Bez świateł pokoi (brak archiwum) — oświetlenie Godota.
# Etap 140: wszyscy aktorzy (także obiekty interaktywne, znajdźki, bazy, meble z INS3) — obiekty tworzone przy
# „Creating instances…” (NfMission::LoadLevel AfEngine 0x1002e875, po malowaniu pokoi 0x1002e842) nie są malowane;
# oświetla je render na bieżąco. Siatki z chunkiem 0xF0B0 (CcObject +0x19a, loader Cc 0x10028e55…0x10028f8f;
# ccf2gltf ≥ 0.6.4 `extras.ccf_static`) są statyczne — AddAffectingLights (0x1002116f) pomija dla nich światła z +0x154,
# a takie są wszystkie światła poziomów — więc rysują się kolorem bazowym (color1 materiału) bez światła; to samo
# materiały z +0x3c = 0 (render 0x10017e95 / 0x1001977e) [kod].
var _obj_light_t := 0.0
var _obj_shaders := {}

func _update_obj_lights(delta: float) -> void:
	if room_lights.is_empty():
		return
	_update_fx_vertex_lights()
	_obj_light_t -= delta
	if _obj_light_t > 0.0:
		return
	_obj_light_t = 0.2
	for u in actors:
		var a: Dictionary = actors[u]
		if not a["alive"] or not is_instance_valid(a["node"]):
			continue
		var room := actor_room(u)
		var changed := _obj_light_convert(a["node"])
		if a.get("fx_lit", false):
			continue   # światła ustawia co klatkę _update_fx_vertex_lights
		if changed or String(a.get("light_room", "\u0001")) != room:
			a["light_room"] = room
			_obj_light_set(a["node"], room_lights.get(room, []))
	# Etap 271 (R111): znajdźki tak samo — AddAffectingLights zbiera światła pokoju obiektu przy każdym rysowaniu [kod];
	# spadająca znajdźka (AfPickup::Update, SetPosAndTracePortals) zmienia pokój
	for pk in pickups:
		var pn = pk.get("node")
		if not is_instance_valid(pn):
			continue
		var pr := String(pk.get("room", ""))
		if String(pk.get("light_room", "\u0001")) != pr:
			pk["light_room"] = pr
			_obj_light_set(pn, room_lights.get(pr, []))

# Etap 277: światła efektów bez mapy (drugie CcLight FxFire / FxExplosion / FxExplosionAnim / FxMultiExplosion) w liście
# +0x128 obiektu — co klatkę, bo ich natężenie i zasięg zmieniają się w każdym kroku efektu (AddAffectingLights przy
# każdym rysowaniu) [kod, opis przy effects.vertex_lights]. Promień obiektu (+0x148, GetCurrentRadius): połowa
# przekątnej prostopadłościanu siatek aktora w chwili pierwszego użycia.
func _update_fx_vertex_lights() -> void:
	if effects == null:
		return
	var any: bool = not (effects.vertex_lights as Array).is_empty()
	for u in actors:
		var a: Dictionary = actors[u]
		if not a["alive"] or not is_instance_valid(a["node"]):
			continue
		if not any and not a.get("fx_lit", false):
			continue
		var n: Node3D = a["node"]
		if not a.has("lit_radius"):
			var bb := AABB()
			var first := true
			for mi in n.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				if m.mesh == null:
					continue
				var wb: AABB = n.global_transform.affine_inverse() * m.global_transform * m.get_aabb()
				bb = wb if first else bb.merge(wb)
				first = false
			a["lit_radius"] = bb.size.length() * 0.5 if not first else 0.5
			a["lit_center"] = bb.get_center() if not first else Vector3()
		var room := actor_room(u)
		var ri := OaAircraft.world_room_index(room) if OaAircraft.world_room_count() > 0 else -1
		var fx: Array = effects.vertex_lights_for(n.global_transform * (a["lit_center"] as Vector3), float(a["lit_radius"]), ri) if any else []
		if fx.is_empty():
			if a.get("fx_lit", false):
				a["fx_lit"] = false
				a["light_room"] = room
				_obj_light_set(n, room_lights.get(room, []))
			continue
		a["fx_lit"] = true
		a["light_room"] = room
		_obj_light_set(n, (room_lights.get(room, []) as Array) + fx)

# Etap 145 → Etap 232 (R77): usunięte `_actor_alpha_after_layers` (render_priority 2 dla przezroczystych materiałów
# pojazdów, żeby rysowały się po warstwach z priorytetem 1). Z kodu CcCamera::Render warstwy idą przed listą sortowaną
# (wielokąty z mieszaniem, sprite'y), a wielokąty z mieszaniem zapisują głębię (Etap 151) — warstwy mają priorytety
# ujemne (OaProjector.PRI_*), materiały przezroczyste 0, cień pod pojazdem zasłania sam pojazd (test głębi) [kod].

# zamiana materiałów modelu; true, gdy powstały nowe
func _obj_light_convert(root: Node) -> bool:
	var any := false
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		if _obj_light_convert_mesh(mi, false) > 0:
			any = true
	return any

# Materiały cieniowane siatki → shader oświetlenia Cc (podstawa kolor1). house = obiekt domu (Etap 137): materiały
# z +0x3c = 0 (ccf_paint_mode 0) bez światła (render 0x10017e95) zostają; wypalone (bez cieniowania, z kolorem
# wierzchołka) → wariant OA_VCBASE (podstawa = farba z pliku). Zwraca liczbę zamienionych powierzchni.
func _obj_light_convert_mesh(m: MeshInstance3D, house: bool) -> int:
	return OaObjLight.convert_mesh(m, house)   # Etap 173: wspólne z edytorem (scripts/obj_light.gd)

func _obj_light_set_mesh(m: MeshInstance3D, lights: Array) -> void:
	_obj_light_set_list([m], lights)

func _obj_light_set(root: Node, lights: Array) -> void:
	_obj_light_set_list(root.find_children("*", "MeshInstance3D", true, false), lights)

func _obj_light_set_list(meshes: Array, lights: Array) -> void:
	OaObjLight.set_list(meshes, lights)

func _obj_shader(variant: String, no_cull: bool) -> Shader:
	return OaObjLight.shader(variant, no_cull)

# nazwa chunka 0xF010 (w nim 0xF020: u4 długość + napis) → [napis, rozmiar chunka]
static func _ccf_name(d: PackedByteArray, o: int) -> Array:
	return OaObjLight.ccf_name(d, o)

static func _collision_from_json(j: Dictionary) -> Dictionary:
	var d := {"rooms": j["rooms"], "static": [], "portal_bsp": [], "objects": []}
	for key in ["static", "portal_bsp"]:
		for r in j[key]:
			var f: Array = r["tris"]
			var tris := PackedVector3Array()
			tris.resize(f.size() / 3)
			for i in tris.size():
				tris[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
			d[key].append({"tris": tris, "surface": PackedInt32Array(r["surface"]), "portal": PackedInt32Array(r["portal"])})
	for o in j["objects"]:
		var e: Dictionary = o.duplicate()
		if e.has("tris"):
			var f: Array = e["tris"]
			var tris := PackedVector3Array()
			tris.resize(f.size() / 3)
			for i in tris.size():
				tris[i] = Vector3(f[i * 3], f[i * 3 + 1], f[i * 3 + 2])
			e["tris"] = tris
			e["surface"] = PackedInt32Array(e["surface"])
		e["room"] = int(e["room"])
		d["objects"].append(e)
	return d

# Obiekty domu z własnym BSP (CcObject +0x19a = 0, +0x19b = 1: drzwi, rolety, klapy…) dopasowane do siatek Godota
# po prostopadłościanie, żeby zderzenie szło za ruchem drzwi. Niedopasowane: trójkąty z danych na stałe.
func _match_dynamic_objects(house: Node3D) -> Dictionary:
	var out := {}
	var meshes := house.find_children("*", "MeshInstance3D", true, false)
	var xf: Transform3D = house.global_transform
	var objs: Array = world_collision["objects"]
	for k in objs.size():
		var o: Dictionary = objs[k]
		if not o.has("tris"):
			continue
		var tris: PackedVector3Array = xf * PackedVector3Array(o["tris"])
		if tris.is_empty():
			continue
		if o.has("surface") and 15 in PackedInt32Array(o["surface"]):
			_log("świat kolizji: obiekt %s ma wodę (powierzchnia 15)" % o.get("name", "?"))
		var box := AABB(tris[0], Vector3())
		for v in tris:
			box = box.expand(v)
		var found: MeshInstance3D = null
		for mi in meshes:
			if out.has(mi):
				continue
			var mb: AABB = mi.global_transform * mi.get_aabb()
			if mb.get_center().distance_to(box.get_center()) < 0.05 and (mb.size - box.size).length() < 0.05:
				found = mi
				break
		if found:
			out[found] = k
		else:
			var holder := StaticBody3D.new()
			holder.name = "coll_" + String(o["name"])
			house.add_child(holder)
			OaAircraft.register_collision_body(holder, house.global_transform.affine_inverse() * tris, int(o["room"]), PackedInt32Array(o["surface"]))
	_log("obiekty z własnym BSP: %d dopasowanych do siatek domu" % out.size())
	return out

# pokój obiektu poziomu: węzeł pod Rooms/<pokój>/… (level2godot), inaczej przybliżenie po położeniu
# Etap 119: węzeł poza gałęzią Rooms/ to globalny węzeł świata — CcNull::SetRoom(świat) (Cc 0x1000fed0: +0xf4 =
# CcWorld, lista +0x18 świata), więc GetRoom (+0xf4, Cc 0x1000ecd0; AfInteractive::GetRoom AfEngine 0x10017300)
# zwraca świat, nie CcRoom [kod]. Skutki w oryginale: porównania pokoi wskaźnikami nigdy się nie zgadzają
# (zgniecenie przez podnośnik 0x1000f298, pokój w wyzwalaczach), a AfAIrouter::GetNodeByName z nazwą świata
# nie znajduje węzła → brak łącza → AI leci wprost do celu (AirCraft 0x1000b2bf → 0x1000b572) [kod].
const WORLD_ROOM := "@world"

func _level_room_of(n: Node) -> String:
	var p: Node = n
	while p and p != level_root:
		if p.get_parent() and String(p.get_parent().name) == "Rooms":
			return String(p.name)
		# Etap 183 (R12): węzeł domu z polem room CcNull (ccf2gltf ≥ 0.7.3 `extras.ccf_room`) — CcRoom::LoadSceneCcf
		# szuka pokoju po kluczu (0x100222d0), a do świata dopina węzeł tylko bez trafienia (0x10028bba…) [kod].
		# Sprostowanie Etapu 119: węzły domu poza gałęzią Rooms portu mają w danych pokój (2408 / 2408 węzłów).
		# Etap 230: węzeł siatki ma pokój swojej instancji (ccf2gltf `extras.room`, pole room CcfInstance z pliku) —
		# wcześniej pomijany, więc siatki domu z plików misji (np. axis_5.ccf, 126 / 126) trafiały do @world [kod].
		if p.has_meta("extras"):
			var ex = p.get_meta("extras")
			if ex is Dictionary and String(ex.get("ccf_room", "")) != "":
				return String(ex["ccf_room"])
			if ex is Dictionary and p is MeshInstance3D and String(ex.get("room", "")) != "":
				return String(ex["room"])
		p = p.get_parent()
	# bez danych BSP pokoi (tryb bez archiwum gry) — dawne przybliżenie [uproszczenie]
	if OaAircraft.world_room_count() > 0 and n is Node3D:
		return WORLD_ROOM
	return room_of(n.global_position) if n is Node3D else ""

# Etap 230 (R78): obiekty pokoju dla warstwy mapy światła (OaLightMapLight). AddAffectingLights (Cc 0x10021150) daje
# obiektowi światła jego pokoju i świata (0x10020ebf / 0x10020ee8) [kod] — więc światło pokoju R oświetla obiekty
# pokoju R, a światło świata (pokój @world) wszystkie. Statyczne siatki poziomu (bez węzłów aktorów) z pamięcią;
# dynamiczne — siatki aktorów z pokojem z actor_room. Wynik: [statyczne siatki, [[środek kuli aktora, promień, siatki]]].
var _lm_static := {}      # nazwa pokoju → [MeshInstance3D]
var _lm_actor := {}       # uid → [środek kuli w układzie aktora, promień, siatki] (_lm_actor_sphere)
var _lm_ready := false
var _lm_frame := -1
var _lm_dyn := {}        # nazwa pokoju → [MeshInstance3D] aktorów (bieżąca klatka)
func lightmap_meshes(room: int) -> Array:
	if level_root == null or OaAircraft.world_room_count() == 0:
		return []
	var rn := OaAircraft.world_room_name(room)
	if not _lm_ready:
		_lm_ready = true
		var skip := {}
		for uid in actors:
			var an = actors[uid]["node"]
			if an is Node:
				skip[(an as Node).get_instance_id()] = true
		for mi in level_root.find_children("*", "MeshInstance3D", true, false):
			var q: Node = mi
			var own := false
			while q and q != level_root:
				if skip.has(q.get_instance_id()):
					own = true
					break
				q = q.get_parent()
			if own:
				continue
			var r := _level_room_of(mi)
			if not _lm_static.has(r):
				_lm_static[r] = []
			_lm_static[r].append(mi)
	var st: Array = []
	if rn == WORLD_ROOM:
		for r in _lm_static:
			st.append_array(_lm_static[r])
	else:
		st = _lm_static.get(rn, [])
	# siatki aktorów według pokoju — raz na klatkę dla wszystkich świateł
	var fr := Engine.get_process_frames()
	if fr != _lm_frame:
		_lm_frame = fr
		_lm_dyn = {}
		for uid in actors:
			var an = actors[uid]["node"]
			if not (an is Node3D) or not is_instance_valid(an):
				continue
			if not _lm_actor.has(uid):
				_lm_actor[uid] = _lm_actor_sphere(an as Node3D)
			var asph: Array = _lm_actor[uid]
			if (asph[2] as Array).is_empty():
				continue
			var ar := actor_room(uid)
			if not _lm_dyn.has(ar):
				_lm_dyn[ar] = []
			# [środek kuli aktora w świecie, promień, siatki] — test wstępny dla kuli siatek w OaLightMapLight
			_lm_dyn[ar].append([(an as Node3D).global_transform * (asph[0] as Vector3), asph[1], asph[2]])
	var dyn: Array = []
	if rn == WORLD_ROOM:
		for r in _lm_dyn:
			dyn.append_array(_lm_dyn[r])
	else:
		dyn = _lm_dyn.get(rn, [])
	return [st, dyn]

# Etap 231: kula obejmująca kule wszystkich siatek aktora (środek siatki = jej położenie, promień siatki · skala,
# jak CcObject::GetCurrentRadius 0x10021270) w układzie węzła aktora — liczona raz (części poruszają się wokół własnych
# początków: śmigła, wieżyczki), co klatkę tylko przekształcenie środka [projekt własny: test wstępny, wydajność].
func _lm_actor_sphere(an: Node3D) -> Array:
	var ms := []
	var inv := an.global_transform.affine_inverse()
	var pts := []
	for mi in an.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		var inf: Array = OaLightMapLight._info(m)
		if (inf[0] as Array).is_empty():
			continue
		var xf := inv * m.global_transform
		var sc := xf.basis.get_scale()
		pts.append([xf.origin, float(inf[1]) * maxf(absf(sc.x), maxf(absf(sc.y), absf(sc.z)))])
		ms.append(m)
	var c := Vector3.ZERO
	for q in pts:
		c += q[0]
	if not pts.is_empty():
		c /= pts.size()
	var r := 0.0
	for q in pts:
		r = maxf(r, (q[0] as Vector3).distance_to(c) + float(q[1]))
	var gs := an.global_transform.basis.get_scale()
	return [c, r * maxf(gs.x, maxf(gs.y, gs.z)), ms]

func aircraft_room_sync(ac: OaAircraft, room: String = "") -> void:
	if OaAircraft.world_room_count() == 0:
		return
	var r := OaAircraft.world_room_index(room) if room != "" else -1
	if r < 0:
		r = OaAircraft.world_room_index(room_of(ac.global_position))
	ac.set_room(r)

# Graf pokoi dla AI — AfAIrouter::BuildFromWorld (AfEngine 0x10037f20, docs/AIR_AI.md „Etap 228”) [kod]:
# węzły (AddNode 0x10037d40) = pokoje w kolejności CcWorld::GetFirstRoom / GetNextRoom (lista +0x78 dopisuje na
# początek — od ostatniego pokoju w pliku), identyfikator = kolejny numer, tablica nazw posortowana _stricmp do
# wyszukiwania; połączenia (AddLink 0x100379b0) z portali CcWorld::GetNextGlobalPortal (Cc 0x10011920: lista świata,
# potem pokoje od ostatniego, w każdym lista +0xc — CcObject::AttachToRoom 0x100152b0 dopisuje na początek) z
# GetPortalType = 0: jedno łącze (pozycja +0x70, oś +0x94) w obu kierunkach na początek listy pary, next[a][b] = b,
# next[b][a] = a, koszt 1; na końcu wiersz i kolumna frontyard / backyard (0x1009bc70 / 0x1009bc64) = 4 dla
# wszystkich 64 węzłów (0x10038007…0x10038076).
var room_links := {}   # pokój → {sąsiad: łącze z głowy listy {"pos", "dir", "cost"}} (room_of, diagnostyka)
var level_world := ""

# dane kolizji / portali świata w JSON: dom złożony (Etap 287) albo converted/collision/<świat>.json
func _world_json() -> Variant:
	if OaCompositeWorld.is_composite(level_world):
		var cj: Dictionary = OaCompositeWorld.load_data(level_world).get("collision", {})
		return cj if not cj.is_empty() else null
	return _read_json(ProjectSettings.globalize_path("res://converted/collision/%s.json" % level_world.replace("\\", "/").get_file().get_basename().to_lower()))

func _build_router(house: Node) -> void:
	room_links.clear()
	for r in rooms:
		room_links[r] = {}
	_rt_reset()
	var data: Dictionary = mission.world_portals(level_world) if level_world != "" and mission and not OaCompositeWorld.is_composite(level_world) else {}
	if not data.has("portals") and level_world != "":
		# Etap 167 (audyt R11): bez archiwum gry — portale z converted/collision/<świat>.json (eksport
		# tools/export_world_collision.gd z tych samych danych CCF); nazwy pokoi zamiast identyfikatorów
		OaUi.r87("portale z JSON")
		var j = _world_json()
		if j is Dictionary and j.has("portals"):
			var pl := []
			for pt in j["portals"]:
				var p3: Array = pt["position"]
				var a3: Array = pt["axis_z"]
				pl.append({"room": pt["room"], "portal_room": pt["portal_room"], "portal_type": int(pt["portal_type"]),
					"position": Vector3(p3[0], p3[1], p3[2]), "axis_z": Vector3(a3[0], a3[1], a3[2])})
			data = {"portals": pl, "rooms": {}}
	if data.has("portals"):
		var names: Dictionary = data["rooms"]
		# węzły: pokoje od ostatniego w pliku (bez archiwum — kolejność z JSON / pokoi portu [uproszczenie])
		var order: Array = names.values() if names.size() > 0 else rooms.keys()
		order.reverse()
		for r in order:
			_rt_add_node(String(r))
		# portale w kolejności GetNextGlobalPortal: bez pokoju (świat), potem pokoje od ostatniego, w pokoju od ostatniego
		var by_room := {}
		var world_list := []
		for pt in data["portals"]:
			var rn: String = names.get(pt["room"], pt["room"] if pt["room"] is String else "")
			if rn == "" or not order.has(rn):
				world_list.push_front(pt)
			else:
				if not by_room.has(rn):
					by_room[rn] = []
				by_room[rn].push_front(pt)
		var glob := world_list.duplicate()
		for r in order:
			glob.append_array(by_room.get(r, []))
		for pt in glob:
			if int(pt["portal_type"]) != 0 or not pt.has("position"):
				continue
			var a: String = names.get(pt["room"], pt["room"] if pt["room"] is String else "")
			var b: String = names.get(pt["portal_room"], pt["portal_room"] if pt["portal_room"] is String else "")
			if a == "" or b == "" or a == b:
				continue
			for r in [a, b]:
				if not room_links.has(r):
					room_links[r] = {}
			var pos := OaMission.game_position(pt["position"])
			var ax: Vector3 = pt["axis_z"]
			_rt_add_link(a, b, {"pos": pos, "dir": Vector3(ax.x, ax.y, -ax.z), "cost": 1.0})
		_rt_finish()
		_log("graf pokoi (portale CCF): %s" % [room_links.keys().map(func(r): return "%s→%s" % [r, room_links[r].keys()])])
		for r in room_links:
			for n in room_links[r]:
				_log("  przejście %s→%s: pos=%s oś=%s" % [r, n, room_links[r][n]["pos"], room_links[r][n]["dir"]])
		return
	# bez archiwum gry: przybliżenie z siatek doorway_* (patrz docs/AIR_AI.md)
	OaUi.r87("graf pokoi z doorway_*")
	var compact := {}
	for r in rooms:
		compact[String(r).replace("_", "")] = r
	if house:
		for mi in house.find_children("doorway_*", "MeshInstance3D", true, false):
			var ex = mi.get_meta("extras", {})
			var ra: String = ex.get("room", "") if ex is Dictionary else ""
			if not rooms.has(ra):
				continue
			var nm := String(mi.name).to_lower().trim_prefix("doorway_").replace("_", "")
			for cb in compact:
				var rb: String = compact[cb]
				if rb != ra and nm.contains(cb) and nm.contains(ra.replace("_", "")):
					var pos: Vector3 = (mi.global_transform * mi.get_aabb()).get_center()
					_rt_add_node(ra)
					_rt_add_node(rb)
					_rt_add_link(ra, rb, {"pos": pos, "dir": Vector3(), "cost": 1.0})
	_rt_finish()
	_log("graf pokoi (przybliżenie z doorway_*): %s" % [room_links.keys().map(func(r): return "%s→%s" % [r, room_links[r].keys()])])

# AfAIrouter (AfEngine 0x100378f0…0x100382c4) — Etap 228 (R80) [kod]. Tablice 64 × 64 (indeks a·64 + b):
# next (+0x0, 0xff = nieznane), state (+0x1000: 0 / 1 gotowe / 2 na bieżącej ścieżce), koszt float (+0x2000 — ta sama
# tablica trzyma koszt łącza i zapamiętany koszt drogi), listy łączy (+0x6000). Clear (0x10037ed0): next 0xff, state 0,
# koszt 0. GetNextLink(nazwa, nazwa) (0x10037bc0): węzły po nazwie (_stricmp), GetNextNodeID (0x10037c10) — przy
# next = 0xff zeruje state i woła BuildPaths(a, b, −1, 0, tryb 1, granica 0); 0xff → brak łącza (lot wprost);
# łącze = pierwsze włączone z listy (a, next) (0x10037b10; bajt +0x4 zawsze 1).
# BuildPaths(a, b, poprz, koszt, tryb, granica) (0x10038080): granica ≠ 0 i koszt > granica → 0; state = 2 → 0;
# najlepszy = granica; next znane: tryb 0 → koszt + C, inaczej najlepszy = koszt + C, gdy granica = 0 albo mniejszy
# — i przegląd idzie dalej; next nieznane i state ≠ 0 → 0. Potem state = 2 i sąsiedzi k (next[a][k] = k) w kolejności
# identyfikatorów z pominięciem a i poprz: przy koszcie 0 zerowanie state poza (a, b) przed każdym sąsiadem;
# k = b → najlepszy = koszt + C[a][b] i koniec pętli; inaczej r = BuildPaths(k, b, a, koszt + C[a][k], tryb, najlepszy),
# r ≠ 0 i (r < najlepszy albo najlepszy = 0) → najlepszy = r, a gdy r − koszt < C[a][b] albo C[a][b] = 0 —
# C[a][b] = r − koszt, next[a][b] = k. Na końcu state = 1, wynik = najlepszy. Pamięć zostaje na całą misję.
# EnableLink / DisableLink (0x10037e30 / 0x10037e80; AIEnablePath / AIDisablePath) ustawiają tylko next[a][b] i
# next[b][a] (= b / a albo 0xff) — reszta zapamiętanych dróg zostaje.
var _rt_names: Array = []          # identyfikator → nazwa
var _rt_ids := {}                  # nazwa małymi literami → identyfikator
var _rt_next := PackedByteArray()
var _rt_state := PackedByteArray()
var _rt_cost := PackedFloat32Array()
var _rt_links := {}                # a·64 + b → [łącza, głowa pierwsza]

func _rt_reset() -> void:
	_rt_names = []
	_rt_ids = {}
	_rt_next.resize(4096)
	_rt_next.fill(0xff)
	_rt_state.resize(4096)
	_rt_state.fill(0)
	_rt_cost.resize(4096)
	_rt_cost.fill(0.0)
	_rt_links = {}

func _rt_add_node(n: String) -> void:
	if _rt_ids.has(n.to_lower()) or _rt_names.size() >= 64:
		return
	_rt_ids[n.to_lower()] = _rt_names.size()
	_rt_names.append(n)

func _rt_add_link(a: String, b: String, l: Dictionary) -> void:
	if not _rt_ids.has(a.to_lower()) or not _rt_ids.has(b.to_lower()):
		return   # AddLink → −1 (węzeł nieznany)
	var ia: int = _rt_ids[a.to_lower()]
	var ib: int = _rt_ids[b.to_lower()]
	for k in [ia * 64 + ib, ib * 64 + ia]:
		if not _rt_links.has(k):
			_rt_links[k] = []
		_rt_links[k].push_front(l)
	_rt_next[ia * 64 + ib] = ib
	_rt_next[ib * 64 + ia] = ia
	_rt_cost[ia * 64 + ib] = 1.0
	_rt_cost[ib * 64 + ia] = 1.0
	room_links[a][b] = l
	room_links[b][a] = l

func _rt_finish() -> void:
	for yard in ["frontyard", "backyard"]:
		if _rt_ids.has(yard):
			var y: int = _rt_ids[yard]
			for k in 64:
				_rt_cost[y * 64 + k] = 4.0
				_rt_cost[k * 64 + y] = 4.0
	for a in room_links:
		for b in room_links[a]:
			room_links[a][b]["cost"] = _rt_cost[int(_rt_ids.get(String(a).to_lower(), 0)) * 64 + int(_rt_ids.get(String(b).to_lower(), 0))]

func _rt_build_paths(a: int, b: int, prev: int, cost: float, full: bool, limit: float) -> float:
	if limit != 0.0 and cost > limit:
		return 0.0
	var ab := a * 64 + b
	if _rt_state[ab] == 2:
		return 0.0
	var best := limit
	if _rt_next[ab] != 0xff:
		var v: float = cost + _rt_cost[ab]
		if not full:
			return v
		if limit > v or limit == 0.0:
			best = v
	elif _rt_state[ab] != 0:
		return 0.0
	_rt_state[ab] = 2
	for k in _rt_names.size():
		if k == a or k == prev or _rt_next[a * 64 + k] != k:
			continue
		if cost == 0.0:
			var keep := _rt_state[ab]
			_rt_state.fill(0)
			_rt_state[ab] = keep
		if k == b:
			best = cost + _rt_cost[ab]
			break
		var r := _rt_build_paths(k, b, a, cost + _rt_cost[a * 64 + k], full, best)
		if r != 0.0 and (r < best or best == 0.0):
			best = r
			var d: float = r - cost
			if d < _rt_cost[ab] or _rt_cost[ab] == 0.0:
				_rt_cost[ab] = d
				_rt_next[ab] = k
			if not full:
				break
	_rt_state[ab] = 1
	return best

func next_link(a: String, b: String):
	if a == b or not _rt_ids.has(a.to_lower()) or not _rt_ids.has(b.to_lower()):
		return null
	var ia: int = _rt_ids[a.to_lower()]
	var ib: int = _rt_ids[b.to_lower()]
	if _rt_next[ia * 64 + ib] == 0xff:
		_rt_state.fill(0)
		_rt_build_paths(ia, ib, -1, 0.0, true, 0.0)
	var n := int(_rt_next[ia * 64 + ib])
	if OS.has_environment("OA_RT_CMP"):   # diagnostyka Etapu 228: porównanie z najkrótszą drogą
		var dj := _rt_dijkstra_first(ia, ib)
		var key := "%s>%s" % [a, b]
		if dj != n and not _rt_cmp_seen.has(key):
			_rt_cmp_seen[key] = true
			_log("RT_CMP %s→%s: router %s, najkrótsza %s" % [a, b, _rt_names[n] if n != 0xff else "-", _rt_names[dj] if dj != 0xff else "-"])
	if n == 0xff:
		return null
	var lst: Array = _rt_links.get(ia * 64 + n, [])
	return lst[0] if lst.size() > 0 else null

var _rt_cmp_seen := {}
func _rt_dijkstra_first(ia: int, ib: int) -> int:
	var n := _rt_names.size()
	var dist := {ib: 0.0}
	var open := [ib]
	while open.size() > 0:
		open.sort_custom(func(x, y): return dist[x] < dist[y])
		var r: int = open.pop_front()
		for k in n:
			if k != r and _rt_next[k * 64 + r] == r:
				var d: float = dist[r] + _rt_cost[k * 64 + r]
				if d < float(dist.get(k, INF)):
					dist[k] = d
					open.append(k)
	var best := 0xff
	var bc := INF
	for k in n:
		if k != ia and _rt_next[ia * 64 + k] == k and dist.has(k):
			var c: float = _rt_cost[ia * 64 + k] + float(dist[k])
			if k == ib:
				c = _rt_cost[ia * 64 + k]
			if c < bc:
				bc = c
				best = k
	return best

func ai_path(a: String, b: String, on: bool) -> void:
	if _rt_ids.has(a.to_lower()) and _rt_ids.has(b.to_lower()):
		var ia: int = _rt_ids[a.to_lower()]
		var ib: int = _rt_ids[b.to_lower()]
		_rt_next[ia * 64 + ib] = ib if on else 0xff
		_rt_next[ib * 64 + ia] = ia if on else 0xff
	_log("AI%sPath(%s, %s)" % ["Enable" if on else "Disable", a, b])

func _mesh_at(house: Node, p: Vector3) -> MeshInstance3D:
	var best: MeshInstance3D = null
	var bd := 0.1
	for mi in house.find_children("*", "MeshInstance3D", true, false):
		var d: float = mi.global_position.distance_to(p)
		if d < bd:
			bd = d
			best = mi
	return best

# Pokój aktora jak CcPosition::GetRoom w oryginale (Etap 53): pojazd ze śledzeniem portali (BSP) — jego pokój,
# aktor ze skryptu — pokój z CreateActor, inaczej przybliżenie room_of. Wcześniej wyzwalacze używały tylko room_of,
# którego prostopadłościany podwórek nachodzą na dom (gracz w bazie AlliedMission7 był „w backyard”).
func actor_room(uid: int) -> String:
	var a: Dictionary = actors[uid]
	var n = a["node"]
	if n is OaAircraft and OaAircraft.world_room_count() > 0 and (n as OaAircraft).get_room() >= 0:
		return OaAircraft.world_room_name((n as OaAircraft).get_room())
	if String(a.get("room", "")) != "":
		return a["room"]
	if OS.has_environment("OA_ROOM_FALLBACK") and not _room_fb_seen.has(uid):
		_room_fb_seen[uid] = true
		_log("ROOM_FALLBACK %s %s (%s) %s" % [a["name"], a["type"], a["kind"], room_of(n.global_position)])
	return room_of(n.global_position)
var _room_fb_seen := {}
var room_lit := {}   # pokój → światło włączone (CcRoom +0x4c, Etap 251)

func is_room_lit(room: String) -> bool:
	return bool(room_lit.get(room, false))   # diagnostyka Etapu 183 (R12): aktorzy, których pokój pochodzi z prostopadłościanów

# Pokój punktu dla efektów bez pokoju zdarzenia (Etap 91): przejścia przez portale (BSP) od samolotu gracza do
# punktu; bez samolotu ze śledzeniem pokoju — room_of. Wynik: indeks pokoju świata [uproszczenie: oryginał zna
# pokój z pola zdarzenia, np. +0x72 / +0xa6].
func point_room(p: Vector3) -> int:
	if OaAircraft.world_room_count() > 0 and actors.has(player_uid):
		var n = actors[player_uid]["node"]
		if n is OaAircraft and (n as OaAircraft).get_room() >= 0:
			return OaAircraft.world_trace_portals((n as OaAircraft).global_position, p, (n as OaAircraft).get_room())
	return OaAircraft.world_room_index(room_of(p))

func room_of(p: Vector3) -> String:
	# Przybliżenie przynależności do pokoju (w oryginale BSP pokoi): najmniejszy prostopadłościan zawierający punkt.
	var best := ""
	var bv := -INF
	var cands := []
	for r in rooms:
		var box: AABB = rooms[r]
		if box.grow(0.05).has_point(p):
			cands.append(r)
			# wygrywa pokój z najwyżej położoną podłogą prostopadłościanu (piętro nad holem), przy remisie mniejszy
			var key := box.position.y * 1e6 - box.get_volume()
			if best == "" or key > bv:
				bv = key
				best = r
	# Prostopadłościany sąsiednich pokoi się nakładają (np. dwukondygnacyjny hol z dziurą klatki schodowej
	# w podłodze piętra). Gdy punkt leży w obu, rozstrzyga płaszczyzna łączącego je portalu: wygrywa pokój,
	# po którego stronie (wg środka jego prostopadłościanu) leży punkt. [uproszczenie — oryginał ma BSP pokoi]
	for c in cands:
		if c == best:
			continue
		var l = null
		if room_links.has(best) and room_links[best].has(c):
			l = room_links[best][c]
		elif room_links.has(c) and room_links[c].has(best):
			l = room_links[c][best]
		if l == null or l["dir"] == Vector3():
			continue
		var n: Vector3 = l["dir"]
		var sp := n.dot(p - l["pos"])
		var sc := n.dot(rooms[c].get_center() - l["pos"])
		if sp * sc > 0.0:
			best = c
			break
	return best

# ------------------------------------------------------------------ aktorzy

func _new_actor(name: String, type: String, node: Node3D, kind: String) -> int:
	next_uid += 1
	var uid := next_uid
	actors[uid] = {"uid": uid, "name": name, "type": type, "node": node, "kind": kind, "team": 0, "squad": 0,
		"rank": 0, "health": 100.0, "max_health": 100.0, "alive": true, "ai": false, "aggression": 50,
		"pickup_type": "", "target": 0, "fire_cd": 0.0}
	if name != "":
		by_name[name.to_lower()] = uid
	return uid

func _model_path(type: String) -> String:
	if OaExtAircraft.has(type):   # Etap 289 (E8): własne modele Rozszerzonej [rozszerzenie]
		return OaExtAircraft.model_path(type)
	for d in ["aircraft", "units", "dynamic", "static"]:
		var p := "res://converted/%s/%s.glb" % [d, type]
		if ResourceLoader.exists(p):
			return p
	return ""

func _spawn_model(type: String) -> Node3D:
	var p := _model_path(type)
	if p == "":
		var m := Marker3D.new()
		return m
	var inst := (load(p) as PackedScene).instantiate()
	OaLod.mark(inst)
	return inst

func create_actor(type: String, name: String, room: String, pos: Vector3, rot: Vector3) -> int:
	var model := _spawn_model(type)
	var root: Node3D
	var kind := "ground"
	# Au* (AuJunker86, AuLancaster, AuB17) to typy AirCraft.type z tym samym konstruktorem klasy co myśliwce
	# (0x100017f0, typeCreate 0x100016cc…0x100017cb) — samoloty z AI myśliwca [kod]. AuBlimp/AuGrafZeppelin
	# są w GroundUnit.type (bez AI) i zostają naziemne.
	if type.begins_with("Ac") or AIRCRAFT.has(type):
		kind = "air"
		var ac := OaAircraft.new()
		_apply_aircraft_type(ac, type)
		ac.add_child(model)
		root = ac
		if OaExtAircraft.is_jet(type) and model is Node3D:   # Etap 311: płomień i smuga z dyszy [rozszerzenie]
			OaJetFlame.attach(model as Node3D, ac)
	else:
		root = Node3D.new()
		root.add_child(model)
		# Etap 270: kosiarka — AfInteractive z Interactive.type (bez zdrowia i AI, ruch z path.dat) [kod]
		if type == "IaLawnmower":
			kind = "interactive"
	root.name = name if name != "" else type
	add_child(root)
	var basis := OaMission.game_basis(rot)
	if kind == "air":
		# Etap 156: samolot z AddStartPos i z CreateActor rusza wzdłuż R(rot)·(+Z) gry — pomiary w oryginale:
		# gracz (Etap 23, AddStartPos 1.642 → +X), Must1 (Etap 154, CreateActor (0, 3.055, 0) z nazwanego miejsca →
		# −Z), Fw190 AlliedMission1 (Etap 33, CreateActor PI + 1.09 → (−0.89, −0.46)) [pomiar]; AddStartPos buduje
		# macierz RotateByYAxis/X/Z, CreateActor — zdarzenie 111 z CcAxisRot, ta sama konwencja [kod, FLIGHT_MODEL.md].
		# Nos modeli w porcie to −Z gry, więc bryła jest obrócona o π wokół własnej osi pionowej. Do Etapu 155 π
		# dostawał tylko gracz (i pojedynek), a samoloty AI z CreateActor startowały tyłem.
		basis = basis * Basis(Vector3.UP, PI)
	root.global_transform = Transform3D(basis, OaMission.game_position(pos))
	var uid := _new_actor(name, type, root, kind)
	var a: Dictionary = actors[uid]
	a["room"] = room
	var h := 100.0
	if aircraft_types.has(type):
		h = aircraft_types[type]["health_48"]
	elif UNIT_HEALTH.has(type):
		h = UNIT_HEALTH[type]
	a["health"] = h
	a["max_health"] = h
	# Etap 311 [rozszerzenie]: maszyny Rozszerzonej — bryła zderzeń i promień z poprzednich, prostych modeli
	# (assets/rozszerzenie/modele/kolizja), a wygląd z nowych (Astra, ~60–140 tys. trójkątów): rozgrywka bez zmian
	var proxy: Node3D = OaExtAircraft.collision_proxy(type) if OaExtAircraft.has(type) else null
	a["radius"] = _radius_of(proxy if proxy else model)
	# Etap 259 (R103): sterowiec i lotniskowiec — plan „destroyed” (AfVehicle::SetSkin +0x3d8 ze skórki +0x2c,
	# ukryty do drugiej fazy ginięcia) z osobnego GLB (ccf2gltf --root destroyed) [kod]
	if DYING.has(type):
		a["model_node"] = model
		var dp := "res://converted/units/%s_destroyed.glb" % type
		if ResourceLoader.exists(dp):
			var dm := (load(dp) as PackedScene).instantiate() as Node3D
			OaLod.mark(dm)
			dm.visible = false
			root.add_child(dm)
			a["destroyed_model"] = dm
	# śmigła prop1 / prop2 w węzłach propeller… (AirCraft Initialize 0x10002a73…) — OaProps (Etap 94) [kod]
	if kind == "air":
		a["props"] = OaProps.setup(model)
	# AirCraft::Initialize (0x10002324…): trzy ogony — bąble, dym i ogień zależne od uszkodzeń [kod]
	if kind == "air" and effects:
		effects.aircraft_tails(root, uid)
	if kind == "ground" and GroundAI.classify(type) != "":
		var gai = GroundAI.new()
		gai.setup(self, uid, type, root, model)
		a["gai"] = gai
	if type == "IaLawnmower":
		var lm := OaLawnmower.new()   # docs/INTERACTIVES.md „Etap 270”
		lm.setup(self, uid, root, model)
		a["lawn"] = lm
	if kind == "ground" and WaterUnit.handles(type):
		var wai = WaterUnit.new()   # okręty i okręt podwodny: docs/WATER_UNITS.md (Etap 57)
		wai.setup(self, uid, type, root, model)
		a["wai"] = wai
	if kind == "air":
		# Etap 290 (E8): śmigłowiec — własny pilot AI (OaHeliAI) z tym samym interfejsem [rozszerzenie]
		var air = OaHeliAI.new() if OaExtAircraft.is_heli(type) else AirAI.new()
		air.setup(self, uid, root)
		a["airai"] = air
		# Etap 214: samolot AI nie ma gracza-właściciela (NfActor +0x84 = 0 — pomiar botów serwera oryginału), więc
		# zderzenia ze światem nie dają mu obrażeń ani spadku ciągu (AirCraft.type 0x10007b4e, 0x1000804b) [kod + pomiar]
		root.player_owned = false
		a["weapons"] = {"MGun": 500}
		if ai_weapon > 0:
			air.set_weapon_property(ai_weapon)
			var wn: String = air.weap_ground if ai_weapon in [3, 7, 8] else air.weap_air
			if weapons.WEAPONS.has(wn):
				a["weapons"][wn] = int(weapons.WEAPONS[wn]["max"])
	# AfVehicle::SetSkin tworzy dynamiczny BSP z siatki każdego pojazdu (AfEngine 0x1001b58e, Etap 38) [kod];
	# Etap 58: także dla pojazdów bez AI (reflektor, sterowce, działa nadbrzeżne…) — trafiają je pociski
	a["bsp_body"] = _register_vehicle_body(root, model, OaExtAircraft.collision_proxy(type) if OaExtAircraft.has(type) else null)
	if kind == "air":
		# pojazd z wyłączonym AI stoi (AIDeactivate w skryptach przed aktywacją)
		root.simulate = false
		# Etap 162: bez podniesienia o 0.06 j. [było: projekt własny] — oryginał stawia samolot dokładnie na y ze skryptu
		# (Must1: 0.2063 w zapisie Etapu 154), więc pierwsze myślenie trafia w gałąź „na ziemi” (IsOnGround) [pomiar]
		aircraft_room_sync(root, room)   # pokój z CreateActor (Etap 37)
	return uid

# Etap 38: pojazd jako przeszkoda dla zderzeń bryły innych samolotów. AfVehicle::SetSkin (AfEngine 0x1001b58e)
# tworzy dynamiczny BSP z siatki modelu (CcObject::CreateDynamicBsp(1), rekurencyjnie), NfActor::DetectCollisions
# pomija własny BSP, a AfVehicle::EnableBsp (0x10020550) włącza go tylko przy zdrowiu > 0 [kod].
func _register_vehicle_body(root: Node3D, model: Node, proxy: Node3D = null) -> bool:
	var inv := root.global_transform.affine_inverse()
	var faces := PackedVector3Array()
	var src: Node = proxy if proxy else model
	var base: Transform3D = inv * (model as Node3D).global_transform if proxy and model is Node3D else Transform3D.IDENTITY
	for mi in src.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var t: Transform3D = base * OaExtAircraft.rel_xf(mi, proxy) if proxy else inv * (mi as MeshInstance3D).global_transform
		for v in mi.mesh.get_faces():
			faces.append(t * v)
	if faces.size() >= 3:
		OaAircraft.register_actor_body(root, faces)
		return true
	return false

func _radius_of(n: Node) -> float:
	var r := 0.15
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var s: Vector3 = mi.get_aabb().size * mi.transform.basis.get_scale()
		r = max(r, s.length() * 0.5)
	return min(r, 1.5)

func _apply_aircraft_type(ac: OaAircraft, type: String) -> void:
	var t: Dictionary = aircraft_types.get(type, {})
	ac.speed_pct = t.get("speed_pct", 100.0)
	ac.control_pct = t.get("control_pct", 100.0)
	ac.mass = t.get("mass_70", 100.0)
	ac.type_scale = t.get("scale_e0", 1.0)
	ac.tick_rate = 1000.0 / 12.0  # stały krok 12 ms (AfVehicle, docs/FLIGHT_MODEL.md)
	# paliwo: stan = maksimum = pole typu +0x6c (AfVehicle 0x1001aad7) [kod]
	ac.fuel_max = float(t.get("fuel_6c", 100.0))
	ac.heli = bool(t.get("heli", false))   # Etap 289 (E8): tryb śmigłowca [rozszerzenie]
	ac.fuel = ac.fuel_max

# Samolot gracza: --aircraft=… albo blok SELA odprawy (Game/Missions/Briefing/<strona><nr>.brf).
# Dogfighter.exe przy wyborze misji (0x4043ae) ustawia zmienną konsoli playertype na SELA [kod];
# AIRS to samoloty do wyboru przyciskiem „Zmień model”.
func _player_aircraft() -> String:
	if aircraft_override != "":
		return aircraft_override
	var brf := _read_briefing()
	var sela := String(brf.get("SELA", ""))
	if AIRCRAFT.has(sela):
		return sela
	return "AcBf109" if mission_name.to_lower().begins_with("axis") else "AcSpitfire"

func _read_briefing() -> Dictionary:
	var m := mission_name.to_lower()
	var side := "axis" if m.begins_with("axis") else "allied"
	var num := m.trim_prefix(side + "mission")
	var rel := "Game/Missions/Briefing/%s%s.brf" % [side, num]
	var data := PackedByteArray()
	if game_dir != "":
		data = mission.read_game_file(rel)
	if data.is_empty():
		for d in [resource_dir.path_join("../" + language), resource_dir.path_join("../English"), resource_dir]:
			var f := FileAccess.open(d.simplify_path().path_join(rel), FileAccess.READ)
			if f:
				data = f.get_buffer(f.get_length())
				break
	var out := {}
	# AfChunkContainer: bloki [4 znaki][długość u32][dane]; zewnętrzny BRIF
	var off := 8 if data.size() >= 8 and data.slice(0, 4).get_string_from_ascii() == "BRIF" else 0
	while off + 8 <= data.size():
		var id := data.slice(off, off + 4).get_string_from_ascii()
		var n := data.decode_u32(off + 4)
		var v := data.slice(off + 8, off + 8 + n)
		if id in ["AIRS", "SELA", "NAME"]:
			out[id] = v.get_string_from_ascii().strip_edges()
		off += 8 + n
	return out

func spawn_player() -> void:
	if player_uid and actors[player_uid]["alive"]:
		return
	var sp: Array = start_positions[0] if start_positions.size() > 0 else ["", Vector3(), Vector3()]
	var ptype := _player_aircraft()
	# Pomiar w oryginale (Etap 23, `where`): z AddStartPos 1.642 rad samolot rusza w stronę +X gry (do drzwi).
	# Etap 156: obrót bryły o π dla wszystkich samolotów robi create_actor (wcześniej tutaj, tylko dla gracza).
	var start_rot: Vector3 = sp[2]
	var uid := create_actor(ptype, "", sp[0], sp[1], start_rot)
	by_name.erase("")
	player_uid = uid
	var a: Dictionary = actors[uid]
	a["kind"] = "player"
	a["spawn_basis"] = (a["node"] as Node3D).global_transform.basis   # przejście testowe: powrót do bazy w pozie startu
	a.erase("airai")
	if a["node"] is OaAircraft:
		a["node"].player_owned = true   # Etap 214: pojazd gracza ma właściciela (NfActor +0x84)
	# AirCraft Initialize (0x100022db): AddWeapon("WpMgun") → amunicja = porcja (SetAmmo z vtable+0x48 = 250) [kod]
	a["weapons"] = {"MGun": 250}
	a["node"].simulate = true
	if a["node"] is OaAircraft:
		a["node"].fuel_use = true   # spalanie tylko bez AI (AirCraft 0x10003bf5) [kod]
	_log("gracz: %s w %s" % [ptype, sp[0]])
	apply_player_look(uid)

# Kamuflaż i naklejki gracza lokalnego przy objęciu pojazdu (NfPlayer 0x10059436…, docs/SKINS.md) [kod]:
# zmienne `playerskin` (zdarzenie 0x37) i `playersticker1..3` (0x38, miejsca 0–2) z user.ini.
func apply_player_look(uid: int) -> void:
	if not actors.has(uid):
		return
	var a: Dictionary = actors[uid]
	var model = a["node"].get_child(0) if a["node"].get_child_count() > 0 else null
	if model == null:
		return
	var skin := Controls.get_var("playerskin", "default")
	if skin.length() < 64:
		var got := Skins.apply_skin(model, a["type"], skin)
		_log("kamuflaż gracza: %s → %s" % [skin, got if got != "" else "domyślny (Textures)"])
	for i in 3:
		var st := Controls.get_var("playersticker%d" % (i + 1), "")
		if st != "" and st.length() < 64:
			var n := Skins.apply_sticker(model, a["type"], i, st)
			_log("naklejka %d gracza: %s (%d trójkątów)" % [i + 1, st, n])

func damage(uid: int, amount: float, from_uid: int) -> void:
	if not actors.has(uid):
		return
	var a: Dictionary = actors[uid]
	var dnet = dogfight.net if dogfight else null
	if a.get("remote", false):
		if OS.has_environment("OA_DMG"): _log("dmg kukła %d %.2f od %d zdrowie %.1f żywa %s" % [uid, amount, from_uid, float(a["health"]), a["alive"]])
		# Etap 197: obrażenia liczy serwer (APPLYDAMAGE 0x1001edc2… tylko przy 0x10028a30 = serwer), zdrowie wysyła
		# właścicielowi 0x84 HEALTH_SET (0x1001efc2…) [kod]; u klienta kukła obrażeń nie bierze
		if dnet and dnet.is_server and a["alive"] and from_uid:   # zderzenia kukły liczy maszyna właściciela (IsLocalHeap, Etap 239) [kod]
			# APPLYDAMAGE (0x1001edc2…) [kod]: gdy zdrowie było już ≤ 0 — 0x84 i Destroy (liczenie); inaczej zdrowie −=,
			# sprawca +0x47c, 0x84 do właściciela. Zniszczenie liczy też 0x33 od właściciela (net_game, Etap 202).
			if float(a["health"]) <= 0.0:
				dnet.send_health(uid, float(a["health"]))
				dogfight.net_server_death(uid)
				return
			a["health"] -= amount
			a["last_hit_by"] = from_uid
			dnet.send_health(uid, float(a["health"]))
		return
	if dnet and not dnet.is_server and uid == player_uid and dnet.is_remote_bullet(from_uid):
		return   # trafienie cudzym pociskiem decyduje serwer (0x84)
	# Etap 210: u klienta APPLYDAMAGE własnego pojazdu nie działa (0x1001edc2: 0x10028a30 = serwer) — klient oryginału
	# wysyła 0x7d {obrażenia, sprawca} do serwera (pomiar Etapu 200: 100000 do własnego samolotu), a zdrowie wraca 0x84
	if dnet and not dnet.is_server and uid == player_uid and a["alive"]:
		dnet.send_damage(uid, amount, from_uid)
		return
	if a["kind"] == "interactive" and interactives and interactives.damage(uid, amount, from_uid):
		return
	# Etap 260 (R104): trafiony wrak samolotu (zdrowie ≤ 0, +0x460 = 0) — APPLYDAMAGE 0x1001ee04…0x1001ef56: 0x84,
	# wybuch typu +0x3e0 (w wodzie +0x3e4) R = 1.4, v = (0, −1, 0), D = 0, fala; +0x460 := 1, Kill(1), Destroy;
	# sprawca bez zmian (+0x47c nie jest ustawiany) [kod]
	if a.get("wreck_pending", false) and a["node"] is OaAircraft and (a["node"] as OaAircraft).visible:
		var wn: OaAircraft = a["node"]
		if effects:
			effects.explosion_anim(wn.global_position, 1.4, Vector3(0, -1, 0), wn.in_water, Vector3.ZERO, -1, true, wn.get_room())
		if snd:
			snd.explosion(wn.global_position, 1.4)
			snd.actor_stop_all(uid)
		wn.visible = false
		wn.simulate = false
		_log("trafiony wrak: %s" % a["name"])
		_aircraft_destroy(uid)
		return
	if not a["alive"] or a["kind"] == "interactive" or a["kind"] == "flammable":
		return
	if OS.has_environment("OA_DMG"): _log("dmg %s(%s) %.2f od %d %s" % [a["name"], a["type"], amount, from_uid, get_stack()])
	if a["kind"] == "breakable":
		# Etap 246: w grze sieciowej przedmioty IaBreakable rozbija tylko serwer — klient dostaje 0xbf (IaBreakable 0x1000d226,
		# Broadcast) [kod, jak szyby w Etapie 206]
		if dogfight and dogfight.net and not dogfight.net.is_server:
			return
		_breakable_damage(uid, amount)
		return
	# Etap 259 (R103): sterowiec AuGrafZeppelin (GroundUnit 0x1000b400) i lotniskowiec WuEnterprise (WaterUnit
	# 0x10004110) mają własną obsługę 0x7d: tylko serwer, przy zdrowiu ≤ 0 bez obrażeń, bez podwojenia dla AI;
	# zdrowie −= v, a przy ≤ 0: sprawca +0x47c (pole +0x15 albo dotychczasowy), zdrowie := 0, AI +0x208 := 0,
	# działa Fire(0) — bez Kill i bez wybuchu; ginięcie prowadzą zdarzenia czasu (_dying_tick) [kod]
	var dying_cls: bool = DYING.has(String(a["type"]))
	if dying_cls and float(a["health"]) <= 0.0:
		return
	var h0: float = a["health"]
	# AfVehicle::ProcessEvent(125): pojazd sterowany przez AI (+0x208) dostaje podwójne obrażenia [kod]
	a["health"] -= amount * (2.0 if a.get("ai", false) and not dying_cls else 1.0)
	# AfAI::RegisterDamage (0x100366a0): f = 1/maks.; (zdrowie − obrażenia)·f ≤ próg < zdrowie·f → 0xd5 [kod]
	if a.has("wimpy"):
		var f: float = 1.0 / float(a["max_health"]) if float(a["max_health"]) != 0.0 else 1.0
		if a["health"] * f <= float(a["wimpy"]) and h0 * f > float(a["wimpy"]):
			_trigger_event("wimpy", uid)
	_trigger_event("hit", uid)
	# baza (0x10001d4c): sprawca = pole +0x15 zdarzenia zadającego ostatnie obrażenia (+0x574 zapisywane tylko
	# tutaj, więc przy 0 zostaje 0) [kod] — zgodne z from_uid
	if a["health"] <= 0:
		if dying_cls:
			_dying_start(uid, from_uid)
			return
		_kill(uid, from_uid)

# Zrzut znajdźki przy śmierci (AfVehicle 0x10020db1…0x10020f86) [kod]: typ z SetPickupType, a gdy pusty (albo
# zaczyna się spacją) i gra jednoosobowa — tylko gdy ginie aktor innej drużyny niż gracz: rand()%7 = 0 → PuRepairs,
# 1 → PuFuel, inaczej PuStar (gracz w drużynie 1) lub PuCross. Pozycja, pokój i prędkość pojazdu (0x6d/0x72/0x6e).
func _drop_pickup(uid: int) -> void:
	var a: Dictionary = actors[uid]
	var n: Node3D = a["node"]
	var t: String = a.get("pickup_type", "")
	if t == "" or t.begins_with(" "):
		t = ""
		if dogfight == null and player_uid and uid != player_uid and int(a.get("team", 0)) != int(actors[player_uid].get("team", 0)):
			match OaRand.rand() % 7:
				0: t = "PuRepairs"
				1: t = "PuFuel"
				_: t = "PuStar" if int(actors[player_uid].get("team", 0)) == 1 else "PuCross"
	if t == "":
		return
	var vel := Vector3()
	if n is OaAircraft:
		vel = (n as OaAircraft).get_velocity()
	# pokój = pokój pojazdu (0x72: CcSrtNode::GetRoom) — samolot z BSP, jednostka naziemna z CreateActor
	var room: String = a.get("room", "")
	if n is OaAircraft and OaAircraft.world_room_count() > 0 and (n as OaAircraft).get_room() >= 0:
		room = OaAircraft.world_room_name((n as OaAircraft).get_room())
	if room == "":
		room = room_of(n.global_position)
	_create_pickup(t, room, n.global_position, false, vel)

# Etap 260 (R104): część AfVehicle::Destroy (0x10020840) wspólna dla wszystkich aktorów — wynik pojedynku
# (0x1c / 0x1e / 0x23), punktacja (0x20 / 0x25), komunikat 120 / 121 [kod]. Znajdźkę (0x10020db1…) i zdarzenie 147
# (TriggerKilled / TriggerSquadKilled, 0x10020b8e) wywołujący robi po swojej części.
func _destroy_scoring(uid: int, killer: int) -> void:
	var a: Dictionary = actors[uid]
	if dogfight:
		dogfight.on_kill(uid, killer)
	# zabicie aktora własnej drużyny przez gracza (AfVehicle 0x10020992…0x10020a35, baza 0x10001f96…0x1000201a) [kod]:
	# komunikat do zabójcy na 5 s — 121 „Zabijasz swoich!” (baza: 120 „Niszczysz swoją bazę!”) i zdarzenie 0x25
	# zamiast 0x20 (punktacja — nieodtworzona)
	_score_kill(uid, killer)
	if killer and killer == player_uid and uid != killer and actors.has(killer) \
			and int(a.get("team", 0)) == int(actors[killer].get("team", 0)) and a["kind"] in ["air", "ground"]:
		var base: bool = a["type"] in ["GuAllyBase", "GuAxisBase"]
		var id := 120 if base else 121
		var txt: String = texts.get(str(id), "Wake up pilot!! You are destroying your homebase!" if base else "Wake up pilot!! You are killing your own!")
		oa_dub.message(id, txt, 5.0, _push_msg)
		_log("Message(%d): %s" % [id, txt])

# Etap 260 (R104): Destroy zestrzelonego samolotu — przy rozbiciu wraku (AirCraft 0x10003b1b…: 0x33 {1} → AfVehicle
# 0x1001e5e5 → Destroy), przy trafieniu wraku (APPLYDAMAGE przy zdrowiu ≤ 0, 0x1001ee04…0x1001ef56) albo od razu
# poniżej −30 [kod]. Do Etapu 259 port robił to w chwili zestrzelenia.
func _aircraft_destroy(uid: int) -> void:
	var a: Dictionary = actors[uid]
	if not a.get("wreck_pending", false):
		return
	a["wreck_pending"] = false
	_destroy_scoring(uid, int(a.get("wreck_killer", 0)))
	_drop_pickup(uid)
	_log("zniszczony: %s (%s)" % [a["name"], a["type"]])
	_trigger_event("killed", uid)

func _kill(uid: int, killer := 0) -> void:
	var a: Dictionary = actors[uid]
	if not a["alive"]:
		return
	if not a["node"] is OaAircraft:
		_destroy_scoring(uid, killer)
	a["alive"] = false
	var n: Node3D = a["node"]
	OaAircraft.set_actor_body_enabled(n, false)   # EnableBsp: zdrowie ≤ 0 → DisableDynamicBsp [kod]
	if n is OaAircraft:
		n.shot_down = true
		# Etap 259 (R103): APPLYDAMAGE AfVehicle (0x1001f002…0x1001f151) przy zdrowiu ≤ 0 po trafieniu — samolot
		# (vtable +0xe4 IsAirCraft) przy zdrowiu ≥ −30 (0x1007dc3c) nie ginie: pęd +0x294…+0x29c := 0
		# (0x1001f03b…0x1001f047; +0x294 to pęd, FLIGHT_MODEL.md), poniżej −30 — Kill + Destroy od razu; w obu
		# przypadkach FxExplosionAnim (w wodzie FxUwExplosionAnim) zdarzeniem 0xe3: położenie +0x1a4, v = (0, −1, 0),
		# R = 2 (0x1001f0d3), D = 0, fala +0x3d = 1 [kod]
		_vehicle_death_fx(uid, n, n.in_water)
		a["wreck_pending"] = true
		a["wreck_killer"] = killer
		if float(a["health"]) < -30.0:
			n.visible = false
			n.simulate = false
			if snd:
				snd.actor_stop_all(uid)
			_log("zniszczony od razu (zdrowie %.1f < −30): %s" % [float(a["health"]), a["name"]])
			_aircraft_destroy(uid)
		else:
			n.set_momentum(Vector3.ZERO)
		# Etap 116 (audyt R23): wrak spada dalej (fizyka „zestrzelony”) aż do rozbicia — AirCraft 0x100039c4…0x10003b15
		# [kod]: przy zdrowiu ≤ 0 licznik +0x548 += dt; gdy pojazd na ziemi (IsOnGround) albo licznik > 15 s — wybuch
		# FxExplosionAnim (typ +0x3e0; w wodzie FxUwExplosionAnim +0x3e4) zdarzeniem 0xe3: położenie pojazdu, v = (0, −1, 0),
		# R = 1.4. To samo przy zderzeniu wraku (0x10007920…0x10007a90, zdrowie < 0). Do Etapu 115 wrak znikał po 2 s
		# (dawne uproszczenie). Zniknięcie wraku przy rozbiciu [kod, Etap 167]: klient woła NfActor::Kill(false) (0x10003b15,
		# gdy IsServer = fałsz), a każdy wysyła do serwera NfEventBoolean 0x33 (0x10003b1b…0x10003b40, SendToServer);
		# serwer: 0x33 {1} → AfVehicle 0x1001e5e5 → Destroy (0x10020840) — zniszczenie aktora z punktacją [kod, Etap 200;
		# dogfight.net_server_death].
			_wreck_watch(uid, n, 0.0)
		return
	elif a["type"] in ["GuAllyBase", "GuAxisBase"]:
		# baza: własne Kill (0x10001e50) — bez FxMultiExplosion i znajdziek pojazdu [kod]
		if snd:
			snd.actor_stop_all(uid)
		if a.has("normal"):
			_base_break(uid)
		else:
			n.visible = false
			if effects:
				_base_smoke(n)
		_log("zniszczony: %s (%s)" % [a["name"], a["type"]])
		_trigger_event("killed", uid)
		return
	else:
		n.visible = false
		if snd:
			snd.actor_stop_all(uid)
	# Etap 259 (R103) [kod]: pojazd AfVehicle (jednostki naziemne poza bazą i sterowcem, okręty poza Enterprise)
	# ginie w APPLYDAMAGE (0x1001f04f…0x1001f151): IsAirCraft = fałsz → Kill + Destroy od razu, potem zdarzenie
	# 0xe3 do instancji typu +0x3e0 = FxExplosionAnim (konstruktor AfVehicle 0x1001a9ef; w wodzie +0x3e4
	# FxUwExplosionAnim): położenie +0x1a4, v = (0, −1, 0), R = 2, D = 0 (bez obrażeń), fala +0x3d = 1. Typ
	# FxMultiExplosion (+0x3e0 nadpisany w 0x1000ad5d) ma tylko sterowiec, który ginie inaczej (_dying_tick) —
	# dawny wybuch FxMultiExplosion R = 0.4·rozmiar był błędnym przypisaniem bloku FxWaterSplash (Etap 258).
	if not n is OaAircraft and not a.get("dying_end", false):
		var uw: bool = a.has("wai") and a["wai"] != null and a["wai"].in_water
		_vehicle_death_fx(uid, n, uw)
	_drop_pickup(uid)
	_log("zniszczony: %s (%s)" % [a["name"], a["type"]])
	_trigger_event("killed", uid)

# Bez danych gry (jeden aktor na model bazy): dym we wszystkich węzłach smoke* modelu [uproszczenie]; parametry
# FxSmoke jak w _base_break (0xa2 = 40, 0x6e = 0.9, szarość rand()%255, 0xa0 = 1, 0xb5 = 20) [kod].
func _base_smoke(n: Node3D) -> void:
	for sm in n.find_children("smoke*", "Node3D", true, false):
		if sm is MeshInstance3D:
			continue
		var g := OaRand.rand() % 255
		effects.smoke((sm as Node3D).global_position, 40.0, 0.9, 0xff000000 | (g * 0x10101), 1.0, 20.0)
		_log("FxSmoke: %s" % sm.name)

# ------------------------------------------------------------------ IaBreakable (Etap 47)

# Przedmioty tłukące się (wazony, talerze, szklanki…): obiekty poziomu Game\Objects\Dynamic\Ia*.object, których
# węzeł `thirdperson` w CCF ma dane instancji „INS3IaBreakable” (CcNull +0x160). Klasa w AfEngine (typ 0x1000c7f0,
# instancja 0x1000ca70, ProcessEvent 0x1000cd00) [kod]:
# - zdrowie +0x3f0 = 20 (0x1000cb1f); flaga zrzutu +0x3e8 = 1 (argument z tworzenia 0x1000ca4f);
# - zdarzenie 125 (obrażenia, 0x1000d3cd): tylko serwer, nie rozbity: 0xb3 do wyzwalaczy (TriggerHit), zdrowie −= v,
#   najwyżej do 0; przy 0 — rozbicie (0xbf, 0xbd do siebie) i zrzut znajdziek (0x1000d507…0x1000d792):
#   typ z +0x3ec (HidePickup / SetPickupType) albo losowanie rand()%11: 0–1 PuRepairs, 2 PuFuel, 3–4 PuAmmo,
#   5–6 → 2 + rand()%4 sztuk PuStar/PuCross, 7–10 → PuStar (gracz w drużynie 1) albo PuCross;
#   każda znajdźka: pozycja węzła modelu + (0, 1, 0), prędkość (cos θ, 5, sin θ) w układzie gry,
#   θ = rand()%10000·0.0001·2π + i/n·2π, pokój modelu;
# - nie da się go namierzyć (CanLockTarget = AfInteractive 0x10077af0 → false, slot 39) [kod].
const BREAKABLE_HEALTH := 20.0
var _ia_class_cache := {}
var _ia_material_cache := {}
const BREAK_SOUND := {"glass": 22, "stone": 23, "pottery": 24, "porcelain": 25}

func _game_file(rel: String) -> PackedByteArray:
	rel = rel.replace("\\", "/")
	var data := PackedByteArray()
	if game_dir != "" and mission:
		data = mission.read_game_file(rel)
	if data.is_empty():
		var path := _ci_path(resource_dir, rel)
		var f := FileAccess.open(path, FileAccess.READ) if path != "" else null
		if f:
			data = f.get_buffer(f.get_length())
	return data

# ścieżki z danych gry są z Windows (bez rozróżniania wielkości liter): dopasowanie składnik po składniku
func _ci_path(root: String, rel: String) -> String:
	var cur := root
	for part in rel.split("/", false):
		var nxt := cur.path_join(part)
		if FileAccess.file_exists(nxt) or DirAccess.dir_exists_absolute(nxt):
			cur = nxt
			continue
		var found := ""
		var da := DirAccess.open(cur)
		if da == null:
			return ""
		for e in da.get_files() + da.get_directories():
			if e.to_lower() == part.to_lower():
				found = e
				break
		if found == "":
			return ""
		cur = cur.path_join(found)
	return cur

# klasa z danych instancji CCF obiektu (.object → CCFF → „INS3<klasa>”), "" gdy brak [format: Etap 47]
func _ia_class(obj: String) -> String:
	if _ia_class_cache.has(obj):
		return _ia_class_cache[obj]
	var cls := ""
	var od := _game_file(obj)
	var off := 8
	while off + 8 <= od.size():
		var id := od.slice(off, off + 4).get_string_from_ascii()
		var n := od.decode_u32(off + 4)
		if id == "CCFF":
			var ccf := _game_file(od.slice(off + 8, off + 8 + n).get_string_from_ascii())
			var i := ccf.find(73)   # 'I'
			while i >= 0 and i + 4 < ccf.size():
				if ccf.slice(i, i + 4).get_string_from_ascii() == "INS3":
					cls = ccf.slice(i + 4, min(ccf.size(), i + 68)).get_string_from_ascii()
					# materiał tłuczka: napis w danych instancji +0x84 (0x1000cde2…: glass/stone/pottery/porcelain
					# → próbka 22…25) [kod]; dane instancji zaczynają się za znacznikiem „INS3”, napis +0x80 od klasy
					_ia_material_cache[obj] = ccf.slice(i + 4 + 0x80, min(ccf.size(), i + 4 + 0xa0)).get_string_from_ascii().to_lower()
					break
				i = ccf.find(73, i + 1)
			break
		off += 8 + n
	_ia_class_cache[obj] = cls
	return cls

# ------------------------------------------------------------------ obiekty interaktywne świata (Etap 60)
# AfEngine 0x1002b150: dla każdego globalnego CcNull z danymi INS3 silnik szuka typu po nazwie klasy (+4),
# tworzy instancję i wysyła jej zdarzenie 0x73 z nazwą węzła („N correct and M ignored nulls”); INS0–INS2
# są pomijane [kod]. Prototyp tworzy dotąd tylko obiekty z IAOB poziomu — tu dochodzą pozostałe (bez
# powtórzeń po nazwie). Zachowanie: IaFlammable tutaj, IaBlind / IaHatch / IaMailbox / IaElevator / IaWindow
# w scripts/interactives.gd (Etap 64); IaBathtub i IaIroningboard nie występują w światach.
const IA_CLASSES := ["IaDoor", "IaHatch", "IaMailbox", "IaElevator", "IaWindow", "IaLightswitch", "IaBathtub",
	"IaIroningboard", "IaBlind", "IaFlammable"]
var effects: OaEffects = null
var interactives: OaInteractives = null
var dyn_objects := {}   # MeshInstance domu → indeks obiektu z własnym BSP (_match_dynamic_objects)

func _world_ins3() -> Array:
	var out: Array = []
	if level_world == "":
		return out
	var wd := _game_file(level_world)
	var off := 8
	var seen := {}
	while off + 8 <= wd.size():
		var id := wd.slice(off, off + 4).get_string_from_ascii()
		var n := wd.decode_u32(off + 4)
		if id == "CCFF":
			var ccf := _game_file(wd.slice(off + 8, off + 8 + n).get_string_from_ascii())
			var i := ccf.find(73)
			while i >= 0 and i + 0xa4 < ccf.size():
				if ccf.slice(i, i + 4).get_string_from_ascii() == "INS3":
					var cls := ccf.slice(i + 4, i + 0x44).get_string_from_ascii()
					var nm := _ins3_owner(ccf, i)
					if nm == "":
						nm = ccf.slice(i + 0x44, i + 0x84).get_string_from_ascii()
					var par := ccf.slice(i + 0x84, i + 0xa4).get_string_from_ascii()
					if cls != "" and nm != "" and not seen.has(nm.to_lower()):
						seen[nm.to_lower()] = true
						out.append([cls, nm, par])
				i = ccf.find(73, i + 1)
		off += 8 + n
	return out

# Etap 64: dane INS3 należą do węzła CcNull, w którego bloku leżą — silnik (0x1002b150) używa nazwy tego węzła,
# nie napisu +0x40 rekordu (pusty dla rolet, „mailbox_3” przy węźle „mailbox”) [kod + dane CCF]. Blok węzła:
# znacznik 0x4200 (u16) i rozmiar (u32), zaraz po nim 0xf010 → 0xf020 z długością (u32) i nazwą [dane CCF].
func _ins3_owner(ccf: PackedByteArray, i: int) -> String:
	var j := i - 6
	while j >= maxi(0, i - 0x1000):
		if ccf[j] == 0x00 and ccf[j + 1] == 0x42 and j + 26 < ccf.size() and ccf[j + 6] == 0x10 and ccf[j + 7] == 0xf0 \
				and ccf[j + 12] == 0x20 and ccf[j + 13] == 0xf0 and j + 6 + ccf.decode_u32(j + 2) > i:
			var n := ccf.decode_u32(j + 18)
			if n > 0 and n < 0x40:
				return ccf.slice(j + 22, j + 22 + n).get_string_from_ascii()
		j -= 1
	return ""

func _setup_world_interactives(house: Node3D) -> void:
	var made := {}
	for rec in _world_ins3():
		var nm: String = rec[1]
		if by_name.has(nm.to_lower()):
			var au: int = by_name[nm.to_lower()]
			if actors.has(au) and not actors[au].has("ins3"):
				actors[au]["ins3"] = rec[2]
			continue
		var null_node: Node3D = house.find_child(nm, true, false)
		if null_node == null:
			continue
		var cls: String = rec[0]
		for c in IA_CLASSES:
			if c.to_lower() == cls.to_lower():
				cls = c
		var uid := _new_actor(nm, cls, null_node, "interactive")
		var a: Dictionary = actors[uid]
		a["open"] = false
		a["locked"] = false
		a["anim"] = 0.0
		a["ins3"] = rec[2]
		a["room"] = _level_room_of(null_node)
		if OS.has_environment("OA_ROOMDBG"):
			_log("pokój obiektu %s (%s): %s, room_of=%s ścieżka=%s pos=%s" % [nm, cls, a["room"], room_of(null_node.global_position) if null_node is Node3D else "-", null_node.get_path() if null_node else "-", null_node.global_position if null_node is Node3D else Vector3.ZERO])
		if cls == "IaFlammable":
			# zdarzenie 0x73 (ProcessEvent 0x10011490): +0x3e0 = atof(INS3 +0x84)·(1/12) [kod]
			a["fire_r"] = String(rec[2]).to_float() / 12.0
			a["burning"] = false
		made[cls] = int(made.get(cls, 0)) + 1
	if not made.is_empty():
		_log("obiekty INS3 świata: %s" % [made])

# łańcuch przodków CcNull obiektu, do którego należy trafiony wielokąt statyczny (trace_* „source”/„index”)
func hit_nulls(th: Dictionary) -> String:
	if not (world_collision is Dictionary):
		return ""
	var src := int(th.get("source", -1))
	var idx := int(th.get("index", -1))
	var st: Array = world_collision.get("static", [])
	if src < 0 or idx < 0 or src >= st.size() or not st[src].has("object"):
		return ""
	var objs = st[src]["object"]
	if idx >= objs.size():
		return ""
	var oi := int(objs[idx])
	var ob: Array = world_collision.get("objects", [])
	if oi < 0 or oi >= ob.size():
		return ""
	return String(ob[oi].get("null", ""))

# IaFlammable: ProjectileCollision (slot 28, 0x100124f0) — na serwerze dla dowolnego strzelca wysyła sobie
# 0x8f; obsługa 0x8f / 0xbb (0x10012550) → Ignite (slot 47, 0x100115f0), tylko raz (+0x3e4) [kod]
func _flammable_hit(uid: int, _shooter: int) -> void:
	var a: Dictionary = actors[uid]
	if a.get("burning", false):
		return
	a["burning"] = true
	# Ignite: FxFire — 0x6d położenie węzła, 0x72 pokój, 0xb5 = 25, 0xa2 życie 100000, 0xa0 R, 0x6e 1.5,
	# 0xa5 start; dźwięk „Burning” w pętli, promienie R…3R [kod]
	var r: float = a.get("fire_r", 7.5)
	var pos: Vector3 = a["node"].global_position
	if effects:
		effects.fire(pos, r, 1.5, 100000.0)
	if snd:
		snd.play3d("Sound\\Ingame\\Effects\\Burning", pos, r, 3.0 * r, 1.0, 1.0, true)
	_log("IaFlammable %s: zapłon (R %.2f)" % [a["name"], r])

# Etap 58: dane instancji drzwi w CCF domu (.world → CCFF → „INS3iadoor”): nazwa węzła +0x40, kąt otwarcia
# w stopniach jako napis +0x80 od klasy — IaDoor 0x1000fd25…0x1000fd53: +0x40c = atof(+0x84)·(1/180)·π [kod]
var _door_data := {}
func _door_angles() -> Dictionary:
	if not _door_data.is_empty():
		return _door_data
	# Etap 167 (audyt R11): bez archiwum gry kąt z extras modelu poziomu — ccf2gltf zapisuje pole +0x80 instancji INS3
	# jako `ins3_param` węzła z `ins3_class` iadoor / iahatch (ten sam tekst, który czytamy niżej z CCF) [dane]
	if level_world == "" or _game_file(level_world).is_empty():
		if level_root:
			for c in level_root.find_children("*", "Node3D", true, false):
				var ex = c.get_meta("extras") if c.has_meta("extras") else null
				if ex is Dictionary and String(ex.get("ins3_class", "")).to_lower() in ["iadoor", "iahatch"] \
						and String(ex.get("ins3_param", "")) != "":
					_door_data[String(c.name).to_lower()] = String(ex["ins3_param"]).to_float()
		return _door_data
	var wd := _game_file(level_world)
	var off := 8
	while off + 8 <= wd.size():
		var id := wd.slice(off, off + 4).get_string_from_ascii()
		var n := wd.decode_u32(off + 4)
		if id == "CCFF":
			var ccf := _game_file(wd.slice(off + 8, off + 8 + n).get_string_from_ascii())
			var i := ccf.find(73)
			while i >= 0 and i + 0xa4 < ccf.size():
				if ccf.slice(i, i + 4).get_string_from_ascii() == "INS3":
					var cls := ccf.slice(i + 4, i + 0x44).get_string_from_ascii().to_lower()
					if cls in ["iadoor", "iahatch"]:
						var nm := ccf.slice(i + 4 + 0x40, i + 4 + 0x80).get_string_from_ascii().to_lower()
						var ang := ccf.slice(i + 4 + 0x80, i + 4 + 0xa0).get_string_from_ascii()
						if nm != "" and ang != "":
							_door_data[nm] = ang.to_float()
				i = ccf.find(73, i + 1)
			break
		off += 8 + n
	return _door_data

func _setup_breakables() -> void:
	var n_br := 0
	var n_fl := 0
	for n in level_root.find_children("*", "Node3D", true, false):
		var obj: String = String(n.get_meta("object", ""))
		if not obj.to_lower().contains("\\dynamic\\ia"):
			continue
		var cls := _ia_class(obj).to_lower()
		var parts0 := {}
		if cls == "":   # bez archiwum gry: klasa z extras modelu (ccf2gltf 0.5.0)
			OaUi.r87("klasa INS3 z extras")
			parts0 = _breakable_parts(n)
			cls = String(parts0.get("class", "")).to_lower()
		if cls == "iaflammable":
			_setup_dyn_flammable(n, obj, parts0 if not parts0.is_empty() else _breakable_parts(n))
			_unique_pending.append([int(n.get_meta("obje_index", 1 << 30)), next_uid])
			n_fl += 1
			continue
		if cls != "iabreakable":
			continue
		var uid := _new_actor("", "IaBreakable", n, "breakable")
		_unique_pending.append([int(n.get_meta("obje_index", 1 << 30)), uid])
		var a: Dictionary = actors[uid]
		a["health"] = BREAKABLE_HEALTH
		a["max_health"] = BREAKABLE_HEALTH
		a["radius"] = _radius_of(n)
		a["room"] = _level_room_of(n)
		a["model"] = obj.get_file().get_basename()
		a["material"] = String(_ia_material_cache.get(obj, ""))
		# Etap 69: części modelu wg extras ccf_parent (ccf2gltf 0.5.0); 0x73 (0x1000cec8…0x1000cfa1) [kod]:
		# „normal” widoczny i kolizyjny, „broken” i „shards” ukryte, bez zderzeń
		var parts := _breakable_parts(n)
		a["parts"] = parts
		if a["material"] == "" and parts.has("material"):
			a["material"] = parts["material"]
		for g in ["broken", "shards"]:
			for mi in parts.get(g, []):
				_mesh_off(mi)
		_ia_actor_body(uid, n, parts.get("normal", []))
		n_br += 1
	_set_unique_names()
	if n_br > 0:
		_log("IaBreakable: %d przedmiotów" % n_br)
	if n_fl > 0:
		_log("IaFlammable (przedmioty poziomu): %d" % n_fl)

# Etap 70: IaFlammable jako przedmiot poziomu (8 modeli: IaGrill, IaSpraycan1–3, IaToiletRoll, IaWoodcub1–3).
# Ta sama klasa co w INS3 świata (EFFECTS.md): 0x73 → R = atof(INS3 +0x84)/12 (+0x3e0), węzeł = właściciel INS3
# (np. „grillnull”, „spraycan1”, „thirdperson”); ProjectileCollision (slot 28, 0x100124f0) → 0x8f → Ignite raz [kod].
# Trafienie: wielokąty siatek przedmiotu (bryła BSP aktora, Etap 229 — _ia_actor_body) [kod].
# Etap 246 (R83): obiekty interaktywne z chunków OBJE poziomu dostają nazwy „$unique%d” (NfMission::SetUniqueName
# AfEngine 0x1002e990, wołane z pętli OBJE 0x1002e668 z licznikiem zwracanym dalej; obiekt z danymi Ia — `+0x160` i
# `+0x15c` — dostaje nazwę i licznik + 1, inaczej przegląd dzieci bez zmiany licznika) [kod]; licznik startuje od liczby
# chunków LLST pliku poziomu (0x1002e216…0x1002e26e) — 0 we wszystkich 31 plikach .level gry (pojedynki i misje)
# [pomiar Etapu 257; wcześniej A_Clean_Fight — $unique0…4].
# Serwer oryginału wysyła te nazwy w 0x73 — klient portu mapuje po nich obiekty (net_game._client_ia_event).
var _unique_pending := []
var _lv_name := ""

func _set_unique_names() -> void:
	# scena z konwersji (level2godot) nie zna kolejności chunków OBJE — indeks z pliku .level: ta sama ścieżka obiektu
	# i najbliższe położenie [projekt własny: dopasowanie]
	var need := false
	for e in _unique_pending:
		need = need or int(e[0]) >= (1 << 30)
	if need and _lv_name != "":
		var lb := OaHouseLevel.load_bytes(_lv_name)
		if lb.is_empty():
			lb = _game_file("Game\\Missions\\Levels\\%s.level" % _lv_name)
		var objs: Array = OaHouseLevel.parse_level(lb).get("objects", []).filter(func(o): return o.get("kind", "OBJE") == "OBJE")
		var taken := {}
		for e in _unique_pending:
			if int(e[0]) < (1 << 30) or not actors.has(int(e[1])):
				continue
			var nd: Node3D = actors[int(e[1])]["node"]
			var obj := String(nd.get_meta("object", "")).to_lower()
			var lp := level_root.to_local(nd.global_position) if level_root else nd.global_position
			var best := -1
			var bd := INF
			for i in objs.size():
				if taken.has(i) or String(objs[i]["path"]).to_lower() != obj:
					continue
				var dd := OaHouseLevel.object_transform(objs[i]).origin.distance_squared_to(lp)
				if dd < bd:
					bd = dd
					best = i
			if best >= 0:
				taken[best] = true
				e[0] = best
	_unique_pending.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	var k := 0
	for e in _unique_pending:
		if int(e[0]) >= (1 << 30) or not actors.has(int(e[1])):
			continue
		var nm := "$unique%d" % k
		k += 1
		actors[int(e[1])]["name"] = nm
		by_name[nm] = int(e[1])
	_unique_pending.clear()

func _setup_dyn_flammable(n: Node3D, obj: String, parts: Dictionary) -> void:
	var fn: Node3D = parts.get("ins3_node", n)
	var uid := _new_actor("", "IaFlammable", fn, "flammable")
	var a: Dictionary = actors[uid]
	a["radius"] = _radius_of(n)
	a["room"] = _level_room_of(n)
	if OS.has_environment("OA_ROOMDBG"):
		_log("pokój obiektu %s (%s): %s, room_of=%s ścieżka=%s pos=%s" % [fn.name, a["type"], a["room"], room_of(fn.global_position), fn.get_path(), fn.global_position])
	a["model"] = obj.get_file().get_basename()
	var prm := String(parts.get("param", _ia_material_cache.get(obj, "")))
	a["fire_r"] = prm.to_float() / 12.0
	_ia_actor_body(uid, fn, n.find_children("*", "MeshInstance3D", true, false))
	a["burning"] = false
	a["health"] = 1.0
	a["max_health"] = 1.0

# Etap 229 (R87) [kod]: trafienie przedmiotu przez wielokąty jego siatek — AfInteractive przypisuje właściciela (uid)
# poddrzewu modelu, IaBreakable 0x73 (0x1000cf3d…0x1000cf6c) zeruje go tylko dla „broken” (vtable+0x50(0, 1)), więc
# PhLine pocisku trafia wielokąt „normal” i daje ProjectileCollision aktora. Port: ciało aktora z widocznych siatek
# (i LOD) zamiast kuli promienia [dawne uproszczenie]; statyczne ciała tych siatek wyłączone (te same wielokąty).
func _ia_actor_body(uid: int, n: Node3D, meshes: Array) -> void:
	var inv := n.global_transform.affine_inverse()
	var faces := PackedVector3Array()
	for mi in meshes:
		if not (mi is MeshInstance3D) or (mi as MeshInstance3D).mesh == null or (not mi.is_visible_in_tree() and not OaLod.is_lod(mi)):
			continue
		var t: Transform3D = inv * (mi as MeshInstance3D).global_transform
		for v in (mi as MeshInstance3D).mesh.get_faces():
			faces.append(t * v)
		_set_part_collision(mi, false)
	if faces.size() >= 3:
		OaAircraft.register_actor_body(n, faces)
		actors[uid]["bsp_body"] = true

# części IaBreakable: siatki przypisane do „normal”, „broken”, „shards” przez łańcuch extras.ccf_parent (model
# spłaszczony w Godocie); GetByName szuka po przedrostku (Cc 0x100014d0, flaga 0) [kod]
func _breakable_parts(n: Node3D) -> Dictionary:
	var par := {}
	var meshes := []
	var out := {"normal": [], "broken": [], "shards": []}
	for c in n.find_children("*", "Node3D", true, false):
		var ex = c.get_meta("extras") if c.has_meta("extras") else null
		if not (ex is Dictionary):
			continue
		if ex.has("ins3_class"):
			out["class"] = String(ex["ins3_class"])
			out["param"] = String(ex.get("ins3_param", ""))
			out["ins3_node"] = c
		if ex.has("ins3_param") and String(ex.get("ins3_class", "")).to_lower() == "iabreakable":
			out["material"] = String(ex["ins3_param"]).to_lower()
		if ex.has("ccf_parent"):
			par[String(c.name).to_lower()] = String(ex["ccf_parent"]).to_lower()
		if c is MeshInstance3D and ex.has("ccf_parent"):
			meshes.append(c)
		var nm := String(c.name).to_lower()
		for g in ["normal", "broken", "shards"]:
			if nm == g:
				out[g + "_node"] = c
	for mi in meshes:
		var q := String(par[String(mi.name).to_lower()])
		var guard := 0
		while guard < 32:
			guard += 1
			var hitg := ""
			for g in ["normal", "broken", "shards"]:
				if q.begins_with(g):
					hitg = g
			if hitg != "":
				(out[hitg] as Array).append(mi)
				break
			if not par.has(q):
				break
			q = par[q]
	return out

func _mesh_off(mi: Node3D) -> void:
	mi.visible = false
	for b in mi.find_children("*", "CollisionObject3D", true, false):
		OaAircraft.set_collision_body_enabled(b, false)
		(b as CollisionObject3D).collision_layer = 0

# błysk trafienia (0xb3 → +0x3f4 = 1; zdarzenia czasu −6·dt; zdarzenie 5: SetColor(f, f, f, 0) całego modelu,
# CcObject::SetColor dodaje kolor do wierzchołków — Cc 0x100160f0/0x10019a25) [kod, Etap 69]
var _flashing := {}   # uid → true
var _flash_mat := {}  # uid → StandardMaterial3D (nakładka addytywna)

func _breakable_flash(uid: int, f: float) -> void:
	var a: Dictionary = actors[uid]
	var m: StandardMaterial3D = _flash_mat.get(uid)
	if m == null:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_flash_mat[uid] = m
	m.albedo_color = Color(f, f, f, 1.0)
	for mi in (a.get("parts", {}) as Dictionary).get("normal", []):
		(mi as MeshInstance3D).material_overlay = m if f > 0.0 else null

func _update_flashes(dt: float) -> void:
	for uid in _flashing.keys():
		if not actors.has(uid):
			_flashing.erase(uid)
			continue
		var a: Dictionary = actors[uid]
		var f: float = maxf(0.0, float(a.get("flash", 0.0)) - dt * 6.0)
		a["flash"] = f
		_breakable_flash(uid, f)
		if f <= 0.0:
			_flashing.erase(uid)

func _breakable_damage(uid: int, amount: float) -> void:
	var a: Dictionary = actors[uid]
	_trigger_event("hit", uid)   # 0xb3
	a["flash"] = 1.0
	_flashing[uid] = true
	a["health"] = max(0.0, float(a["health"]) - amount)
	if a["health"] > 0.0:
		return
	a["alive"] = false
	if dogfight and dogfight.net and dogfight.net.is_server:
		dogfight.net.ia_break(uid)   # Etap 246: 0xbf do klientów (Broadcast) [kod]
	_breakable_break_visual(uid)
	var n: Node3D = a["node"]
	_trigger_event("killed", uid)
	cleared_pos = n.global_position
	_trigger_event("cleared", uid)
	_breakable_drop(a, n)

# Etap 246: wygląd rozbicia (0xbb 0x1000d25b…) — wspólny dla serwera i klienta sieci (0xbf / INIT_REQ 0xbb) [kod]
func net_breakable_break(uid: int) -> void:
	if actors.has(uid) and actors[uid]["alive"]:
		actors[uid]["alive"] = false
		_breakable_break_visual(uid)

func _breakable_break_visual(uid: int) -> void:
	var a: Dictionary = actors[uid]
	var n: Node3D = a["node"]
	var parts: Dictionary = a.get("parts", {})
	# 0xbb (0x1000d25b…): normal ukryty bez zderzeń, broken widoczny (bez włączania zderzeń), shards ukryty [kod]
	var normal := n.find_child("normal", true, false)
	if normal:
		normal.visible = false
	for b in n.find_children("*", "CollisionObject3D", true, false):
		OaAircraft.set_collision_body_enabled(b, false)
		(b as CollisionObject3D).collision_layer = 0
	OaAircraft.set_actor_body_enabled(n, false)   # 0xbb: normal bez zderzeń [kod]
	for mi in parts.get("normal", []):
		mi.visible = false
		(mi as MeshInstance3D).material_overlay = null
	for mi in parts.get("broken", []):
		if not OaLod.is_lod(mi):
			mi.visible = true
	_flashing.erase(uid)
	_breakable_shatter(a, n, parts)
	_log("rozbity: %s (%s)" % [a["model"], a["room"]])
	if snd and BREAK_SOUND.has(a.get("material", "")):   # PlaySound(+0x3fc) przy rozbiciu [kod: wybór id]
		snd.actor_play(a, OaSound.IA_SAMPLES, ["Sound\\Ingame\\Breakables"], BREAK_SOUND[a["material"]])

func _breakable_drop(a: Dictionary, n: Node3D) -> void:
	# zrzut (0x1000d507…)
	var t: String = a.get("pickup_type", "")
	var cnt := 1
	if t == "":
		var r := OaRand.rand() % 11
		match r:
			0, 1: t = "PuRepairs"
			2: t = "PuFuel"
			3, 4: t = "PuAmmo"
			_:
				if r <= 6:
					cnt = 2 + OaRand.rand() % 4
				t = "PuStar" if player_uid and int(actors[player_uid].get("team", 0)) == 1 else "PuCross"
	var th0 := float(OaRand.rand() % 10000) * 0.0001 * TAU
	for i in cnt:
		var th := th0 + float(i) / float(cnt) * TAU
		var vg := Vector3(cos(th), 5.0, sin(th))   # układ gry
		_create_pickup(t, a["room"], n.global_position + Vector3(0, 1, 0), false, OaMission.game_position(vg))

# efekt rozbicia (vtable+0xc4, 0x1000d970) — opis w effects.breakable_shatter [kod, Etap 69]
func _breakable_shatter(a: Dictionary, n: Node3D, parts: Dictionary) -> void:
	var sh: Array = parts.get("shards", [])
	var sn: Node3D = parts.get("shards_node")
	if effects == null or sh.is_empty() or sn == null:
		return
	# D = detail·0.01·|półwymiary normal| (CalcBox w układzie modelu)
	var inv := n.global_transform.affine_inverse()
	var box := AABB()
	var first := true
	for mi in parts.get("normal", []):
		var bb: AABB = (inv * (mi as MeshInstance3D).global_transform) * (mi as MeshInstance3D).get_aabb()
		box = bb if first else box.merge(bb)
		first = false
	var d: float = OaEffects.detail * (box.size * 0.5).length() if not first else 0.0
	var pos := sn.global_position
	var tmpl := []
	for mi in sh:
		var gt: Transform3D = (mi as MeshInstance3D).global_transform
		tmpl.append([(mi as MeshInstance3D).mesh, gt, gt.origin - pos])
	var room := -1
	if OaAircraft.world_room_count() > 0:
		room = OaAircraft.world_room_index(room_of(pos))
	var e: Dictionary = effects.breakable_shatter(pos, tmpl, d, room)
	_log("rozbicie: %s D=%.2f odłamki=%d (wzorów %d) dym=%s" % [a.get("model", ""), d, (e["parts"] as Array).size(),
		sh.size(), e["cl"] != null])

# HidePickup(typ, pokój) (AfEngine 0x1002f9cf…0x1002fc2b) [kod]: tylko serwer; pierwsze ≤ 10 przedmiotów IaBreakable
# pokoju bez ukrytej znajdźki (+0x3ec puste); losowo rand()%n jeden z nich dostaje typ (vtable+0xc0 = SetPickupType).
func _hide_pickup(type: String, room: String) -> int:
	var cands := []
	for uid in actors:
		var a: Dictionary = actors[uid]
		if cands.size() >= 10:
			break
		if a["kind"] == "breakable" and a["alive"] and String(a.get("room", "")).to_lower() == room.to_lower() \
				and String(a.get("pickup_type", "")) == "":
			cands.append(uid)
	if cands.is_empty():
		_log("HidePickup: brak przedmiotów IaBreakable w pokoju %s" % room)
		return 1
	var u: int = cands[OaRand.rand() % cands.size()]
	actors[u]["pickup_type"] = type
	if OS.has_environment("OA_PKDBG"):
		_log("HidePickup %s → %s w %s" % [type, actors[u]["model"], room])
	return 1

# ------------------------------------------------------------------ znajdźki

# Znajdźki — AfPickup (AfEngine 0x10017b00…0x10018789) i Pickups.type (docs/PICKUPS.md, Etap 46) [kod]:
# - stan: pozycja +0x78, prędkość +0x8c, przyspieszenie +0x98 = (0, −9.82, 0) (konstruktory Pickups.type),
#   promień pobrania +0x88 = 0.8; aktualizacja co +0x28 = 50 ms (NfTimeDependant);
# - ruch, dopóki aktywna (+0x49, domyślnie 1 — także ze skryptu: CreatePickup wysyła tylko 109/114):
#   p += v·dt (PhLine), kula 0.3 (PhSphere) — przy styku v := (v − 2(v·n)n)·(0.58, 0.64, 0.58); co 10 ms
#   v += a·Δt, v ×= (0.9984, 0.9988, 0.9984); po styku z |v|² < 0.1 — spoczynek (+0x49 = 0, zdarzenie 0x87);
# - pobranie: tylko główny aktor gracza (NfServer::GetNextPlayer), ten sam pokój, d² < r² → OnPickedUp
#   (vtable+0x38); gdy zwróci true — zdarzenie 0x3c (TriggerPickedup) i usunięcie;
# - wygląd: obrót węzła 1 rad/s, kołysanie y + 0.1·sin(t).
const PICKUP_RADIUS := 0.8
const PICKUP_GRAVITY := -9.82
const PICKUP_SPHERE := 0.3
const PICKUP_TICK := 0.05
# PuAmmo (Pickups.type 0x10001a60): porcje dla posiadanych broni [kod]
const AMMO_PICKUP := {"Bomb": 10, "Cannon": 13, "MGun": 250, "Rocket": 15, "Teslacoil": 25, "ParticleBeam": 25,
	"ParaMine": 10, "Missile": 5, "ABomb": 2}
const WEAPON_PICKUP := {"PuRocket": "Rocket", "PuBomb": "Bomb", "PuCannon": "Cannon", "PuHMissile": "Missile",
	"PuHmissile": "Missile", "PuParamine": "ParaMine", "PuABomb": "ABomb", "PuAbomb": "ABomb",
	"PuParticlebeam": "ParticleBeam", "PuTeslacoil": "Teslacoil"}
const KEY_PICKUP := {"PuKeyGreen": 0, "PuKeyBlue": 1, "PuKeyBrown": 2, "PuKeyPink": 3, "PuKeyWhite": 4, "PuKeyYellow": 5}
# nazwy typów z Pickups.type; skrypty podają je dowolną wielkością liter (SetPickupType("pustar")), a baza typów
# porównuje bez niej (NfDatabase::GetType, _stricmp) [kod]
const PICKUP_TYPES := ["PuSpawn", "PuTeslacoil", "PuRocket", "PuParticlebeam", "PuParamine", "PuHMissile", "PuCannon",
	"PuBomb", "PuABomb", "PuSchem", "PuPlans", "PuGlue", "PuKit", "PuPaint", "PuKeyYellow", "PuKeyWhite", "PuKeyPink",
	"PuKeyBrown", "PuKeyGreen", "PuKeyBlue", "PuCross10", "PuCross", "PuStar10", "PuStar", "PuRepairZone", "PuFuel",
	"PuRepairs", "PuAmmo"]

static func pickup_type_name(t: String) -> String:
	for k in PICKUP_TYPES:
		if k.to_lower() == t.to_lower():
			return k
	return t

func _create_pickup(type: String, room: String, pos: Vector3, game_coords := true, vel := Vector3()) -> int:
	type = pickup_type_name(type)
	var model := _spawn_model(type)
	var root := Node3D.new()
	var bob := Node3D.new()
	root.add_child(bob)
	bob.add_child(model)
	add_child(root)
	root.global_position = OaMission.game_position(pos) if game_coords else pos
	if room == "" or room == WORLD_ROOM:
		room = room_of(root.global_position)
	pickups.append({"node": root, "bob": bob, "type": type, "room": room, "v": vel, "active": true, "age": 0.0,
		"acc": 0.0})
	if not room_lights.is_empty():   # Etap 140: znajdźka to instancja oświetlana światłami swojego pokoju
		_obj_light_convert(root)   # (Etap 271: zmiana pokoju — _update_obj_lights)
		_obj_light_set(root, room_lights.get(room, []))
		pickups[pickups.size() - 1]["light_room"] = room
	if OS.has_environment("OA_PKDBG"):
		var q := PhysicsRayQueryParameters3D.create(root.global_position, root.global_position + Vector3(0, -20, 0))
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		_log("znajdźka %s w %s: wysokość nad powierzchnią %s" % [type, root.global_position, ("%.3f" % (root.global_position.y - Vector3(h["position"]).y)) if not h.is_empty() else "—"])
	return pickups.size()

func _spawn_pickup_cycle(t: String, r: String, p: Vector3, delay: float) -> int:
	var i := _create_pickup(t, r, p)
	pickups[i - 1]["respawn"] = [t, r, p, delay]
	return i

# Pobranie (AfPickup 0x1001853c…0x10018680) [kod, Etap 73]: tylko serwer; pętla po graczach gry (0x1005bfa0) —
# główny aktor gracza (+0xd8) w pokoju znajdźki i bliżej niż promień (+0x88) → OnPickedUp (vtable+0x38); pierwszy
# gracz, dla którego zwróci true, zabiera znajdźkę (0x3c do wszystkich i do gracza, usunięcie aktora). Zwykłe AI
# (nie-gracze) nie podnosi. W prototypie graczami są gracz lokalny i boty pojedynku (dogfight.gd).
func _pickers() -> Array:
	var out := []
	var dnet = dogfight.net if dogfight else null
	if dnet and not dnet.is_server:
		return out   # Etap 201: w grze sieciowej znajdźki zabiera tylko serwer (AfPickup 0x1001853c…) [kod]
	if dnet:   # serwer: także główne samoloty graczy sieciowych (kukły) — pętla po graczach gry [kod]
		for p in dogfight.players:
			var pu := int(p.get("uid", 0))
			if int(p.get("net", 0)) != 0 and pu and actors.has(pu) and actors[pu]["alive"] and actors[pu].get("remote", false):
				out.append(pu)
	if player_uid and actors[player_uid]["alive"]:
		out.append(player_uid)
	if dogfight:
		for u in dogfight.bot_uids():
			if actors.has(u) and actors[u]["alive"]:
				out.append(u)
	return out

func _actor_room_name(uid: int) -> String:
	# pokój: BSP pojazdu (CcSrtNode::GetRoom, jak w oryginale), bez danych świata — przybliżenie room_of
	var pn = actors[uid]["node"]
	if pn is OaAircraft and OaAircraft.world_room_count() > 0 and pn.get_room() >= 0:
		return OaAircraft.world_room_name(pn.get_room())
	return room_of(pn.global_position)

func _update_pickups(delta: float) -> void:
	var space := get_world_3d().direct_space_state
	var sphere := SphereShape3D.new()
	sphere.radius = PICKUP_SPHERE
	var who := _pickers()
	var ppos := []
	var prooms := []
	for u in who:
		ppos.append(actors[u]["node"].global_position)
		prooms.append(_actor_room_name(u))
	for i in range(pickups.size() - 1, -1, -1):
		var pk: Dictionary = pickups[i]
		var n: Node3D = pk["node"]
		pk["age"] += delta
		n.rotate_y(delta * 1.0)
		pk["bob"].position.y = 0.1 * sin(pk["age"])
		if pk["active"]:
			_pickup_move(pk, delta, space, sphere)
		# aktualizacja AfPickup co 50 ms (pobranie, stanowiska naprawcze)
		pk["acc"] += delta
		if pk["acc"] < PICKUP_TICK:
			continue
		pk["acc"] -= PICKUP_TICK
		for k in who.size():
			var uid: int = who[k]
			var pp: Vector3 = ppos[k]
			var proom: String = prooms[k]
			if OS.has_environment("OA_PKDBG") and n.global_position.distance_to(pp) < 2.0:
				_log("znajdźka %s: d=%.3f pokój znajdźki %s, gracza %s, aktywna %s, v=%s" % [pk["type"], n.global_position.distance_to(pp), pk["room"], proom, pk["active"], pk["v"]])
			if n.global_position.distance_squared_to(pp) >= PICKUP_RADIUS * PICKUP_RADIUS:
				continue
			if pk["room"] != "" and proom != "" and pk["room"] != proom:
				continue
			var tech_before := int(float(actors[uid].get("tech", 0.0)))
			var dnet = dogfight.net if dogfight else null
			if dnet and actors[uid].get("remote", false):
				if not dnet.remote_pickup(uid, pk["type"]):   # Etap 201: OnPickedUp serwera → zdarzenia do właściciela
					continue
			elif not _on_picked_up(pk["type"], uid):
				continue
			if dnet:
				dnet.pickup_taken(pk)
			_log("podniesiono: " + pk["type"] + ("" if uid == player_uid else " (%s)" % actors[uid]["name"]))
			# AfPickup: Play2DSound(1, 1) próbki typu — „Ammo” dla PuAmmo (Pickups.type 0x100018c5), inaczej „Blipp”
			# (AfEngine 0x10017685, Sound\Ingame\Pickups); zmiana całkowitego poziomu techniki — Techlevel1
			# (AfVehicle 0x1001f595) [kod]; dźwięk 2D — tylko u gracza, który podniósł (tu: lokalnego)
			if snd and uid == player_uid:
				snd.play2d("Sound\\Ingame\\Pickups\\" + ("Ammo" if pk["type"] == "PuAmmo" else "Blipp"))
				if int(float(actors[uid].get("tech", 0.0))) != tech_before:
					snd.play2d("Sound\\Ingame\\Pickups\\Techlevel1")
			n.queue_free()
			pickups.remove_at(i)
			if pk.has("respawn"):
				var rs: Array = pk["respawn"]
				_after(float(rs[3]), func(): _spawn_pickup_cycle(rs[0], rs[1], rs[2], rs[3]))
			_trigger_event("pickedup", uid, pk["type"])
			break

func _pickup_move(pk: Dictionary, dt: float, space: PhysicsDirectSpaceState3D, sphere: SphereShape3D) -> void:
	var n: Node3D = pk["node"]
	var p0: Vector3 = n.global_position
	var v: Vector3 = pk["v"]
	var p1 := p0 + v * dt
	var collided := false
	var ri := OaAircraft.world_room_index(pk["room"]) if OaAircraft.world_room_count() > 0 and pk["room"] != "" else -1
	if ri >= 0:
		# świat BSP: PhLine + SetPosAndTracePortals + PhSphere 0.3 jak AfPickup::Update (OaAircraft.pickup_step)
		var st: Dictionary = OaAircraft.pickup_step(p0, v, dt, ri, PICKUP_SPHERE)
		p1 = st["pos"]
		v = st["v"]
		collided = st["collided"]
		if int(st["room"]) != ri and int(st["room"]) >= 0:
			pk["room"] = OaAircraft.world_room_name(int(st["room"]))
	else:
		_pickup_move_godot(pk, dt, space, sphere)
		return
	n.global_position = p1
	_pickup_integrate(pk, v, dt, collided)

func _pickup_move_godot(pk: Dictionary, dt: float, space: PhysicsDirectSpaceState3D, sphere: SphereShape3D) -> void:
	# bez świata BSP (testy, poziom bez danych BSP): kula Godot jako zastępstwo PhSphere
	var n: Node3D = pk["node"]
	var p0: Vector3 = n.global_position
	var v: Vector3 = pk["v"]
	var p1 := p0 + v * dt
	var collided := false
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis(), p0)
	q.motion = p1 - p0
	var frac := space.cast_motion(q)
	if frac.size() == 2 and frac[1] < 1.0:
		var mv: Vector3 = q.motion
		p1 = p0 + mv * frac[0]
		# normalna styku: get_rest_info w położeniu pierwszego nachodzenia (ułamek „niebezpieczny”)
		q.transform = Transform3D(Basis(), p0 + mv * frac[1])
		q.motion = Vector3()
		var info := space.get_rest_info(q)
		var nrm: Vector3 = Vector3(info["normal"]) if info.has("normal") else Vector3.UP
		v = (v - 2.0 * v.dot(nrm) * nrm) * Vector3(0.58, 0.64, 0.58)
		collided = true
	n.global_position = p1
	_pickup_integrate(pk, v, dt, collided)

func _pickup_integrate(pk: Dictionary, v: Vector3, dt: float, collided: bool) -> void:
	# całkowanie co 10 ms: liczba podkroków = 1 + floor(dt·100) (0x10018346…0x100183dd)
	var steps := 1 + int(dt * 100.0)
	var h := dt / steps
	for k in steps:
		v += Vector3(0, PICKUP_GRAVITY, 0) * h
		v *= Vector3(0.9984, 0.9988, 0.9984)
	pk["v"] = v
	if collided and v.length_squared() < 0.1:
		pk["active"] = false
		pk["v"] = Vector3()
		if OS.has_environment("OA_PKDBG"):
			_log("znajdźka %s spoczęła w %s (pokój %s)" % [pk["type"], (pk["node"] as Node3D).global_position, pk["room"]])

func _counter(key: String, v := 1.0, uid := 0) -> void:
	if uid == 0:
		uid = player_uid
	var c: Dictionary = actors[uid].get("counters", {})
	c[key] = float(c.get(key, 0.0)) + v
	actors[uid]["counters"] = c

# komunikat na ekranie (NfMission::AddMessage 0x1002d200 — tylko wpis NfMessage, bez dźwięku) [kod]. Etap 96:
# nazw Message_short / Message_multi nie ma w żadnym pliku kodu (Dogfighter.exe, AfEngine.dll, Cc.dll, typy) ani
# w funkcjach AFS — pliki w archiwum nie są używane; port do Etapu 95 grał Message_short (dawny wniosek) — usunięte.
func _push_msg(txt: String, dur: float) -> void:
	messages.append({"text": txt, "until": time + dur})

func _msg_loc(id: int, fallback: String) -> void:
	# NfMission::AddMessage(tekst z NfMain+0x610[id] albo domyślny angielski, 2, 7 s) [kod]
	var txt: String = texts.get(str(id), fallback)
	oa_dub.message(id, txt, 7.0, _push_msg)

func _heal(frac: float, uid := 0) -> bool:
	# SetHealth (132): min(zdrowie + frac·max, max), tylko gdy zdrowie < max [kod]
	var a: Dictionary = actors[uid if uid else player_uid]
	if a["health"] < a["max_health"]:
		a["health"] = min(a["health"] + frac * a["max_health"], a["max_health"])
		return true
	return false

# OnPickedUp poszczególnych klas Pickups.type (adresy w docs/PICKUPS.md); zwraca, czy znajdźka znika [kod]
# uid — główny aktor gracza, który podnosi (AfPickup 0x1001858d…: pętla po graczach, Etap 73); komunikaty 128–132
# idą do tego gracza — w prototypie pokazywane tylko dla gracza lokalnego
func _on_picked_up(type: String, uid := 0) -> bool:
	if uid == 0:
		uid = player_uid
	var a: Dictionary = actors[uid]
	var ac: OaAircraft = a["node"] if a["node"] is OaAircraft else null
	var w: Dictionary = a["weapons"]
	if WEAPON_PICKUP.has(type):
		# brak broni → AddWeapon (0x42; nowa broń dostaje porcję, SetAmmo 0xdc z vtable+0x48), jest → AddAmmo
		# (0xdd) o porcję, najwyżej maksimum [kod]
		var kind: String = WEAPON_PICKUP[type]
		# Etap 277 [kod]: broń istnieje także bez amunicji (usuwa ją tylko ~AfVehicle 0x1001afe0); nowa broń z 0x42
		# jest od razu wybierana (AddWeapon → zdarzenie 0x41, AfVehicle::ProcessEvent case 0x42)
		var had: bool = w.has(kind)
		weapons.add_ammo(uid, kind, int(weapons.WEAPONS[kind]["portion"]))
		if not had:
			a["secondary"] = kind
		if not had and dogfight and dogfight.net and uid == player_uid:
			dogfight.net.announce_weapon(uid, kind)   # Etap 201: nowa broń ogłaszana jak przy pojawieniu
		return true
	if KEY_PICKUP.has(type):
		var keys: Array = a.get("keys", [])
		if KEY_PICKUP[type] in keys:
			return false
		keys.append(KEY_PICKUP[type])
		a["keys"] = keys
		return true
	match type:
		"PuAmmo":
			for k in AMMO_PICKUP:
				if w.has(k):
					weapons.add_ammo(uid, k, AMMO_PICKUP[k])
			return true
		"PuCross", "PuCross10", "PuStar", "PuStar10":
			# 0xdb: poziom techniki każdej broni (z maks. > 1) += v, najwyżej maks. − 1 (AfVehicle 0x1001f4d4) [kod]
			var v := 1.0 if type.ends_with("10") else 0.1
			var before := int(float(a.get("tech", 0.0)))
			a["tech"] = min(float(a.get("tech", 0.0)) + v, 4.0)
			_counter("star" if type.begins_with("PuStar") else "cross", v, uid)
			if int(a["tech"]) != before:
				_log("poziom techniki: %.1f" % a["tech"])
			return true
		"PuFuel":
			# paliwo < max → +0.5·max (zdarzenie 127); inaczej zostaje [kod]
			if ac and ac.fuel < ac.fuel_max:
				ac.add_fuel(0.5 * ac.fuel_max)
				return true
			return false
		"PuRepairs":
			# stanowisko: nigdy nie znika; co 50 ms zdrowie +0.1 (2 /s), gdy zdrowie < 100; paliwo +5 % max [kod]
			# zdarzenie 126 (AfVehicle::ProcessEvent 0x1001f18c): zdrowie += v BEZ obcięcia do maksimum (+0x3f4),
			# warunek < 100 jest dosłowny — samolot o maks. 75 naprawia się do 100 [kod]
			if a["health"] < 100.0:
				a["health"] += 0.002 * 50.0
			if ac and ac.fuel < ac.fuel_max:
				ac.add_fuel(0.05 * ac.fuel_max)
			return false
		"PuRepairZone":
			return _heal(0.5, uid)
		"PuGlue":
			if uid == player_uid: _msg_loc(128, "You picked up some Glue!")
			_heal(0.1, uid)
			_counter("glue", 1.0, uid)
			return true
		"PuKit":
			if uid == player_uid: _msg_loc(129, "You picked up the Kit!")
			_counter("kit", 1.0, uid)
			return true
		"PuPaint":
			if uid == player_uid: _msg_loc(130, "You picked up some Paint!")
			_heal(0.1, uid)
			_counter("paint", 1.0, uid)
			return true
		"PuPlans":
			if uid == player_uid: _msg_loc(131, "You picked up the Plans!")
			_counter("plans", 1.0, uid)
			return true
		"PuSchem":
			if uid == player_uid: _msg_loc(132, "You picked up the Weapon Schematics!")
			_counter("plans", 1.0, uid)
			return true
	return true   # AfPickup::OnPickedUp (0x10050a00): true

# ------------------------------------------------------------------ wyzwalacze

const TRIGGER_KIND := {"TriggerPickedup": 0, "TriggerStaticSphere": 1, "TriggerSphere": 2, "TriggerRoom": 4,
	"TriggerKilled": 6, "TriggerSquadKilled": 7, "TriggerOpen": 8, "TriggerClosed": 9, "TriggerHit": 10,
	"TriggerCleared": 12, "TriggerIdle": 13, "TriggerWimpy": 14}

func _new_trigger(fn: String, args: Array) -> int:
	var t := {"kind": TRIGGER_KIND[fn], "state": false, "person": "", "target": "", "pos": Vector3(),
		"room": "", "radius": 0.0, "squad": 0, "team": 0, "count": 1}
	match fn:
		"TriggerPickedup": t["target"] = args[0]; t["person"] = args[1]
		"TriggerStaticSphere": t["pos"] = OaMission.game_position(args[0]); t["room"] = args[1]; t["person"] = args[2]; t["radius"] = args[3]
		"TriggerSphere": t["target"] = args[0]; t["person"] = args[1]; t["radius"] = args[2]
		"TriggerRoom": t["room"] = args[0]; t["person"] = args[1]
		"TriggerSquadKilled": t["squad"] = args[0]; t["team"] = args[1]
		"TriggerCleared":
			# konstruktor NfTrigger (0x10034036…0x10034109): licznik +0x34 = liczba obiektów świata klasy
			# „iabreakable” (CCF INS3) o środku ściśle w kuli; Event (0x10034e63) zmniejsza go przy każdym
			# rozbiciu w kuli, stan 1 przy ≤ 0 [kod]
			t["pos"] = OaMission.game_position(args[0]); t["radius"] = args[1]
			var left := 0
			for bu in actors:
				if actors[bu]["kind"] == "breakable" and actors[bu]["node"].global_position.distance_squared_to(t["pos"]) < float(args[1]) * float(args[1]):
					left += 1
			t["clear_left"] = left
		_: t["person"] = args[0] if args.size() > 0 else ""
	var h := next_trigger
	next_trigger += 1
	triggers[h] = t
	return h

func _person_uid(t: Dictionary) -> int:
	var p: String = t["person"]
	if p == "":
		return player_uid
	return by_name.get(p.to_lower(), 0)

func _update_triggers() -> void:
	for u in actors:
		var ai = _ai_of(u)
		if ai == null or not actors[u]["alive"]:
			continue
		var busy: bool = ai.goto_pos != null or ai.route.size() > 0
		if busy != bool(actors[u].get("ai_busy", false)):
			actors[u]["ai_busy"] = busy
			_trigger_event("idle", u, "0" if busy else "1")
	# Rodzaje 1, 2, 4: stan sprawdzany co odświeżenie (1 w środku, 0 poza).
	for h in triggers:
		var t: Dictionary = triggers[h]
		var k: int = t["kind"]
		if k != 1 and k != 2 and k != 4:
			continue
		var cands: Array = []
		if t["person"] == "*":
			for uid in actors:
				if actors[uid]["alive"] and not actors[uid]["kind"] in ["interactive", "breakable", "flammable"]:
					cands.append(uid)
		else:
			var u := _person_uid(t)
			if u and actors.has(u) and actors[u]["alive"]:
				cands.append(u)
		var center: Vector3 = t["pos"]
		var room: String = t["room"]
		if k == 2:
			var tu: int = by_name.get(String(t["target"]).to_lower(), 0)
			if not tu:
				continue
			center = actors[tu]["node"].global_position
			room = ""
		var inside := false
		for u in cands:
			var p: Vector3 = actors[u]["node"].global_position
			var ar := actor_room(u)
			if k == 4:
				inside = inside or ar.to_lower() == room.to_lower()
			else:
				var room_ok := room == "" or rooms.is_empty() or ar.to_lower() == room.to_lower() or ar == ""
				inside = inside or (room_ok and p.distance_to(center) < t["radius"])
		t["state"] = inside

var cleared_pos := Vector3()

func _trigger_event(what: String, uid: int, extra := "") -> void:
	for h in triggers:
		var t: Dictionary = triggers[h]
		match t["kind"]:
			0:
				if what == "pickedup" and uid == _person_uid(t) and extra.to_lower() == String(t["target"]).to_lower():
					t["state"] = true
			6:
				if what == "killed" and uid == _person_uid(t):
					t["state"] = true
			7:
				if what == "killed":
					var left := 0
					for u in actors:
						var a: Dictionary = actors[u]
						# NfTrigger::Event 0x10034b34…: aktorzy drużyny i eskadry (GetActorByIndexTeamAndSquad) poza
						# niszczonym, aktywni w stercie czasu — także spadający wrak przed Destroy (Etap 260) [kod]
						if u != uid and (a["alive"] or a.get("wreck_pending", false)) and a["team"] == t["team"] and a["squad"] == t["squad"]:
							left += 1
					if left == 0:
						t["state"] = true
			8, 9:
				if (what == "open" or what == "close") and uid == _person_uid(t):
					t["state"] = (what == "open") == (t["kind"] == 8)
			10:
				if what == "hit" and uid == _person_uid(t):
					t["state"] = true
			12:
				# TriggerCleared: zdarzenie 0xbf z pozycją (rozbicie IaBreakable, 0x1000d467) w kuli r (NfTrigger::Event
				# 0x10034e63): licznik −1, stan przy ≤ 0 [kod]
				if what == "cleared" and t["pos"].distance_squared_to(cleared_pos) < float(t["radius"]) * float(t["radius"]):
					t["clear_left"] = int(t.get("clear_left", 1)) - 1
					if t["clear_left"] <= 0:
						t["state"] = true
			13:
				# TriggerIdle: 0xd6 z AfAI::Refresh (0x10036578) — liczba zadań AI spadła do 0 (1) albo wzrosła od 0 (0) [kod]
				if what == "idle" and uid == _person_uid(t):
					t["state"] = extra == "1"
			14:
				# TriggerWimpy: 0xd5 z AfAI::RegisterDamage (0x10036721) — zdrowie spadło pod próg AISetWimpy [kod]
				if what == "wimpy" and uid == _person_uid(t):
					t["state"] = true

func afs_trigger(handle: int) -> bool:
	return triggers.has(handle) and triggers[handle]["state"]

# ------------------------------------------------------------------ drzwi

func _door(uid: int, ev: String) -> void:
	if not actors.has(uid):
		return
	if interactives and interactives.handles(uid):
		interactives.door_event(uid, ev)   # IaBlind / IaHatch (Etap 64)
		return
	var a: Dictionary = actors[uid]
	match ev:
		"lock": if a["anim"] == 0.0: a["locked"] = true
		"unlock": a["locked"] = false
		"open", "set_open": _set_door(a, true, ev == "set_open")
		"close", "set_closed": _set_door(a, false, ev == "set_closed")

var net_ia_applying := false   # Etap 203: zmiana stanu z sieci (0xbd / 0xbe od serwera) — bez ponownego rozesłania

func _set_door(a: Dictionary, open: bool, instant: bool) -> void:
	if a["open"] == open:
		return
	a["open"] = open
	if a["type"] == "IaLightswitch":
		room_lit[String(a.get("room", ""))] = not open   # flaga pokoju +0x4c (Etap 251) [kod]
	if dogfight and dogfight.net and not net_ia_applying:
		dogfight.net.ia_state(int(a["uid"]), open)
	var mesh: MeshInstance3D = a.get("mesh")
	if a["type"] == "IaDoor" and mesh:
		var base: float = a.get("base_yaw", mesh.rotation.y)
		a["base_yaw"] = base
		# kąt otwarcia z danych instancji (INS3iadoor +0x80, stopnie, ze znakiem); oś z odbita (gra → Godot), więc
		# obrót w Godocie ma przeciwny znak [kod: 0x1000fd25…; kierunek — zgodny z drzwiami pokoju dziecięcego AM1].
		# Bez archiwum gry — z extras ins3_param modelu poziomu (Etap 167); bez obu danych 95° [uproszczenie]
		var swing: float = float(_door_angles().get(String(a["name"]).to_lower(), 95.0))
		var goal := base + (deg_to_rad(-swing) if open else 0.0)
		# ruch: +0x414 += ±0.005 rad na krok stały 10 ms (konstruktor IaDoor 0x1000f63d/0x1000f6b0, ruch 0x100104ac) [kod]
		var move_t: float = absf(goal - mesh.rotation.y) / 0.5
		if instant:
			mesh.rotation.y = goal
		else:
			create_tween().tween_property(mesh, "rotation:y", goal, move_t)
			# w ruchu (+0x41a / +0x41b) zamek nie działa — LockDoor tylko w spoczynku [kod: Etap 47]
			a["anim"] = move_t
			var tok := Time.get_ticks_usec()
			a["anim_tok"] = tok
			_after(move_t, func():
				if a.get("anim_tok", 0) == tok:
					a["anim"] = 0.0)
			# IaDoor (AfEngine 0x10010b7d…): otwieranie — 5 dooropen + 4 door; zamykanie — 4 door;
			# koniec ruchu — stop 4, po zamknięciu 6 doorclose (0x100104f4) [kod]
			if snd:
				var D := OaSound.IA_SAMPLES
				var dirs := ["Sound\\Ingame\\Interactives"]
				if open:
					snd.actor_play(a, D, dirs, 5)
				snd.actor_play(a, D, dirs, 4)
				_after(move_t, func():
					if snd:
						snd.actor_stop(a, 4)
						if not open:
							snd.actor_play(a, D, dirs, 6))
	_trigger_event("open" if open else "close", a["uid"])

func toggle_switch(uid: int) -> void:
	var a: Dictionary = actors[uid]
	if a["locked"] or a["type"] != "IaLightswitch":
		return
	_set_door(a, not a["open"], true)
	if snd:   # IaLightswitch: próbka 1 lightswitch (AfEngine 0x1001312c) [kod]
		snd.actor_play(a, OaSound.IA_SAMPLES, ["Sound\\Ingame\\Interactives"], 1)
	_log("przełącznik %s: %s" % [a["name"], "wyłączony" if a["open"] else "włączony"])

func interactive_hit(p: Vector3, shooter := -1, nulls := "", dmg := 0.0, v := Vector3.ZERO) -> void:
	if dogfight and dogfight.net and not dogfight.net.is_server:
		return   # Etap 203: stan obiektów zmienia tylko serwer (0xbd / 0xbe) [pomiar Etapu 202 + kod]
	if interactives:
		interactives.hit(p, player_uid if shooter < 0 else shooter, dmg, v)
	# trafiony wielokąt należy do poddrzewa węzła obiektu interaktywnego: IaInteractive nadaje uid właściciela
	# całemu poddrzewu swojego węzła (vtable+0x50(uid, 1)), a ProjectileCollision (slot 28) dostaje obiekt,
	# do którego należy wielokąt [kod]. nulls — łańcuch przodków CcNull trafionego obiektu statycznego.
	if nulls != "":
		for nm in nulls.split("/"):
			var hu: int = int(by_name.get(nm.to_lower(), 0))
			if hu and actors.has(hu) and actors[hu]["type"] == "IaFlammable":
				_flammable_hit(hu, shooter)
				break
	for uid in actors:
		var a: Dictionary = actors[uid]
		if a["kind"] == "interactive" and a["type"] == "IaLightswitch" and a["node"].global_position.distance_to(p) < 0.6:
			toggle_switch(uid)
		elif a["kind"] == "interactive" and a["type"] == "IaDoor" and _door_hit_point(a, p):
			door_shot(uid, player_uid if shooter < 0 else shooter)

# Drzwi trafione pociskiem pojazdu gracza — ProjectileCollision IaDoor (AfEngine 0x1000f7b0…0x1000f8cf) [kod]:
# zamknięte na klucz (+0x41c): dla każdego wymaganego koloru (+0x41d…) HasKey gracza (vtable+0xac); brak klucza i →
# komunikat 122+i („Do otwarcia tych drzwi potrzebny jest … klucz”), inaczej 0xc2 (DoorUnlock); potem, gdy +0x419
# (domyślnie 1), 0xbd = 189 DoorOpen.
const KEY_NAMES := ["ZIELONY", "NIEBIESKI", "BRĄZOWY", "RÓŻOWY", "BIAŁY", "ŻÓŁTY"]

func door_shot(uid: int, shooter: int) -> void:
	if shooter != player_uid or not actors.has(shooter):
		return
	var a: Dictionary = actors[uid]
	if a["locked"]:
		var keys: Array = actors[shooter].get("keys", [])
		for i in a.get("lock_keys", []):
			if not (i in keys):
				var id := 122 + int(i)
				var txt: String = texts.get(str(id), "You need the %s key to open this door." % KEY_NAMES[i])
				if messages.is_empty() or messages[-1]["text"] != txt:
					oa_dub.message(id, txt, 5.0, _push_msg)
					_log("Message(%d): %s" % [id, txt])
				return
		_door(uid, "unlock")
	if not a["open"]:
		_log("drzwi %s otwarte strzałem" % a["name"])
		_door(uid, "open")

# zamknięte, niezamknięte zamkiem skrzydło stykające się z drzwiami du (drzwi dwuskrzydłowe), inaczej 0
func _door_wing_of(du: int) -> int:
	var m0: MeshInstance3D = actors[du].get("mesh")
	if m0 == null:
		return 0
	var b0: AABB = (m0.global_transform * m0.get_aabb()).grow(0.1)
	for uid in actors:
		var a: Dictionary = actors[uid]
		if uid == du or a["type"] != "IaDoor" or a["open"] or a["locked"] or a.get("wt", false) or a.get("mesh") == null:
			continue
		var m: MeshInstance3D = a["mesh"]
		if b0.intersects(m.global_transform * m.get_aabb()):
			return uid
	return 0

func _door_hit_point(a: Dictionary, p: Vector3) -> bool:
	var mesh: MeshInstance3D = a.get("mesh")
	if mesh:
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		return box.grow(0.3).has_point(p)
	return a["node"].global_position.distance_to(p) < 1.0

# ------------------------------------------------------------------ funkcje AFS

# Funkcje bez skutku w prototypie (w oryginale: ustawienia AI, ścieżki, światła; puste — docs/AFS.md).
const IGNORED := ["LoadType", "Log", "AISetPickupPrio",
	"AIDropTasks", "SetImportant", "TurnOnLight", "TurnOffLight", "KillProcess",
	"Restore"]


func afs_call(fn: String, args: Array, _caller: int) -> Variant:
	match fn:
		"AIDisablePath", "AIEnablePath":       # AfEngine 0x1002ff56 / 0x1002ff92 → DisableLink / EnableLink [kod]
			ai_path(String(args[0]), String(args[1]), fn == "AIEnablePath")
			return null
		"Console":
			var cmd: String = args[0]
			_log("Console(\"%s\")" % cmd)
			if cmd == "spawn":
				spawn_player()
			elif cmd == "kill" and player_uid:
				_kill(player_uid)
			elif cmd.begins_with("give_medal "):
				_give_medal(cmd.substr(11).strip_edges())
			elif cmd.begins_with("set "):
				# wartość w cudzysłowie może mieć spacje („set camera_rear "0.7 0 0.1 1.0"”, Etap 222)
				var rest := cmd.substr(4).strip_edges()
				var sp := rest.find(" ")
				if sp > 0:
					console_vars[rest.substr(0, sp).to_lower()] = rest.substr(sp + 1).strip_edges().trim_prefix("\"").trim_suffix("\"")
			return null
		"LoadUserLevel", "LoadLevel":
			_load_level(args[0])
			return null
		"AddStartPos":
			start_positions.append([args[0], args[1], args[2]])
			return null
		"CreateActor":
			return create_actor(args[0], args[1], args[2], args[3], args[4])
		"CreatePickup":
			return _create_pickup(args[0], args[1], args[2])
		"SpawnPickup":
			# PuSpawn (Pickups 0x10004df0): licznik +0xdc startuje od 0 — znajdźka od razu; po jej zniknięciu
			# pojawia się znowu po `delay` s (Etap 72) [kod]
			return _spawn_pickup_cycle(String(args[0]), String(args[1]), args[2], max(0.0, float(args[3])))
		"GetActorByName":
			var n: String = args[0]
			if n == "":
				return player_uid
			return by_name.get(n.to_lower(), 0)
		"SetTeam": _set_field(args[0], "team", args[1]); return null
		"SetSquad": _set_field(args[0], "squad", args[1]); return null
		"SetPickupType": _set_field(args[0], "pickup_type", args[1]); return null
		"AISetProperty":
			# id 1: broń poboczna AI (AirCraft 0x1000c680); id 0: flaga +0x7c4 (0x1000c73b) — skan celów pomija
			# wrogie samoloty (vtable+0xe4 IsAirCraft, 0x10009f19…0x10009f4b) [kod, Etap 216]
			if actors.has(args[0]) and int(args[1]) == 1 and actors[args[0]].has("airai"):
				actors[args[0]]["airai"].set_weapon_property(int(args[2]))
			elif int(args[1]) == 0:
				_set_field(args[0], "ai_no_air", int(args[2]) != 0)
			return null
		"AISetAggression":
			_set_field(args[0], "aggression", args[1])
			if actors.has(args[0]) and actors[args[0]].has("gai"):
				actors[args[0]]["gai"]._set_aggression(args[1])
			if actors.has(args[0]) and actors[args[0]].has("wai"):
				actors[args[0]]["wai"]._set_ai_params()
			return null
		"AISetWimpy": _set_field(args[0], "wimpy", float(args[1])); return null   # AfAI +0x360 (ułamek zdrowia)
		"AISetTargetSquad": _set_field(args[0], "target_squad", args[1]); return null
		"AISetAttackPrio": _set_field(args[0], "attack_prio", args[1]); return null
		"AISetStayRoom": _set_field(args[0], "stay_room", args[1] != 0); return null
		"AIAddRoutePoint":
			var ai1 = _ai_of(args[0])
			if ai1:
				ai1.set_route_point(args[1], OaMission.game_position(args[2]))
			return null
		"AIInitRoute":
			var ai2 = _ai_of(args[4])
			if ai2:
				ai2.init_route(args[5] != 0)
			return null
		"AIClearRoute":
			var ai3 = _ai_of(args[0])
			if ai3:
				ai3.route.clear()
			return null
		"AIActivate":
			_set_field(args[0], "ai", true)
			if actors.has(args[0]) and actors[args[0]]["node"] is OaAircraft:
				var ac0: OaAircraft = actors[args[0]]["node"]
				# Gaz ustawia dopiero pilot AI (air_ai.gd, ctl["thr"]) przy pierwszej aktualizacji. Wcześniej AIActivate
				# wstawiał gaz 1.0 — przy AIActivate w *_setup.afs i AIDeactivate zaraz potem (AlliedMission1) silnik
				# nieaktywnego Fw190 ruszał i samolot toczył się przez hol aż do ściany (obrażenia w 6.45 s, Etap 34).
				ac0.simulate = true
			return null
		"AIDeactivate": _set_field(args[0], "ai", false); return null
		"AISetTargetActor": _set_field(args[4], "target", args[5]); return null
		"AISetTargetPos":
			var ai4 = _ai_of(args[5])
			if ai4:
				ai4.goto_pos = OaMission.game_position(args[6])
			return null
		"SetHealth": _set_field(args[0], "health", float(args[1])); return null
		"BoostHealth":
			_set_field(args[0], "health", float(args[1]))
			_set_field(args[0], "max_health", float(args[1]))
			return null
		"GetHealth": return actors[args[0]]["health"] if actors.has(args[0]) else 0.0
		"IsOnGround":
			var n2 = actors[args[0]]["node"] if actors.has(args[0]) else null
			return 1 if (n2 is OaAircraft and n2.is_on_ground()) else 0
		"GetSpeed":
			var n3 = actors[args[0]]["node"] if actors.has(args[0]) else null
			return n3.get_speed() if n3 is OaAircraft else 0.0
		"GetSpeedVector":
			var n4 = actors[args[0]]["node"] if actors.has(args[0]) else null
			var v: Vector3 = n4.get_velocity() if n4 is OaAircraft else Vector3()
			return Vector3(v.x, v.y, -v.z)
		"AddWeapon":
			if actors.has(args[0]):
				var w: Dictionary = actors[args[0]].get("weapons", {})
				var wk := String(args[1]).trim_prefix("Wp")
				# nazwy ze skryptów bywają różnej wielkości liter (WpParamine); bronie spoza tabeli tylko w ekwipunku
				for k in weapons.WEAPONS:
					if k.to_lower() == wk.to_lower():
						wk = k
				# AfVehicle::AddWeapon (0x10020ff0…0x1002127a): nowa broń dostaje porcję — SetAmmo (0xdc) z vtable+0x48;
				# już posiadana — bez zmian (Etap 46; wcześniej prototyp dawał pełny magazynek) [kod]
				if not w.has(wk):
					w[wk] = int(weapons.WEAPONS[wk]["portion"]) if weapons.WEAPONS.has(wk) else 100
				actors[args[0]]["weapons"] = w
			return null
		"SetRank":
			# zdarzenie 156 (0x9c) → NfActor +0x94 (NfActor::ProcessEvent 0x10026433, GetRankId 0x100262b0) [kod];
			# używane przez szyk: skrzydłowy ma stopień 2, prowadzący 3 (AirCraft.type 0x1000a1e9…) [kod, Etap 71]
			if actors.has(args[0]):
				actors[args[0]]["rank"] = int(args[1])
			return null
		"SetTechLevel":
			# każda broń pojazdu dostaje poziom = min(wartość, max − 1) (docs/AFS.md, zdarzenie 218) [kod]
			if actors.has(args[0]):
				actors[args[0]]["tech"] = clamp(float(args[1]), 0.0, 4.0)
			return null
		"DoorOpen": _door(args[0], "open"); return null
		"DoorClose": _door(args[0], "close"); return null
		"DoorSetOpen": _door(args[0], "set_open"); return null
		"DoorSetClosed": _door(args[0], "set_closed"); return null
		"DoorLock":
			# 192 + seria 193 — wymagane kolory kluczy (green, blue, brown, pink, white, yellow) [kod]
			if actors.has(args[0]) and actors[args[0]]["anim"] == 0.0:
				actors[args[0]]["lock_keys"] = range(6).filter(func(i): return args.size() > i + 1 and bool(args[i + 1]))
			_door(args[0], "lock")
			return null
		"DoorUnlock": _door(args[0], "unlock"); return null
		"ResetTrigger":
			if triggers.has(args[0]):
				triggers[args[0]]["state"] = false
			return null
		"Message":
			var id := str(args[0])
			var txt: String = texts.get(id, args[1])
			oa_dub.message(int(id), txt, float(args[2]), _push_msg)
			_log("Message(%s): %s" % [id, txt])
			return null
		"Write":
			return null
		"Variable":
			return ""
		"MissionSuccess":
			_show_result("MISJA ZAKOŃCZONA SUKCESEM")
			return null
		"MissionFail":
			_show_result("MISJA NIEUDANA")
			return null
		"CreateFX":
			# CreateFX(typ, pokój, pos, siła, promień, złożoność, czas): 0xa0 promień, 0xb5, 0xa2 czas (docs/AFS.md)
			var fp := OaMission.game_position(args[2])
			var fr: float = float(args[4]) if args.size() > 4 else 0.4
			var fl: float = float(args[6]) if args.size() > 6 else 3.0
			match String(args[0]):
				"FxExplosionAnim": effects.explosion_anim(fp, fr)
				"FxExplosion": effects.explosion_fx(fp, fr, fl)
				"FxFire": effects.fire(fp, fr, 1.5, fl)
				_: weapons.explosion(fp, fr, fl)
			return 0
		"HidePickup":
			return _hide_pickup(String(args[0]), String(args[1]))
	if fn.begins_with("Trigger"):
		return _new_trigger(fn, args)
	if fn in IGNORED:
		return null
	_log("(nieobsłużona funkcja %s)" % fn)
	return null

func _ai_of(uid):
	if not actors.has(uid):
		return null
	return actors[uid].get("gai", actors[uid].get("airai", actors[uid].get("wai", null)))

func _set_field(uid, key: String, value) -> void:
	if actors.has(uid):
		actors[uid][key] = value

func _show_result(s: String) -> void:
	if result != "":
		return   # wygrywa pierwszy wynik (NfMission)
	result = s
	var sc := mission_score()
	end_score = sc
	lbl_result.text = s + "\n" + "\n".join(sc["lines"]) + "\nWynik misji: %d" % sc["total"] + "\n\n[Enter] — kampania   [R] — powtórz misję"
	_log("WYNIK: " + s)
	for l in sc["lines"]:
		_log("  punkty: " + l)
	_log("  wynik misji: %d" % sc["total"])
	_save_roster(sc, s.contains("SUKCES"))
	if s.contains("SUKCES"):
		var ach := achievements()
		if not ach.is_empty():
			lbl_result.text += "\n" + texts.get("533", "Achievements:") + " " + ", ".join(ach)
			_log("  osiągnięcia: " + ", ".join(ach) + (" (" + ", ".join(medals) + ")" if not medals.is_empty() else ""))

# ------------------------------------------------------------------ osiągnięcia (Etap 51)

# Skrypty misji kończą się poleceniami konsoli: „give_medal medal_Nx”, „set newweapon true”, „set newaircraft true”,
# „set threadend N”. Ekran wyniku (Dogfighter.exe 0x406336…0x40664e) [kod]: tylko po sukcesie, sekcja „Osiągnięcia:”
# (tekst 533) i — gdy zmienna konsoli jest prawdą — ikona z Graphics\frontend\missionsuccess\<zmienna> oraz tekst:
# newmedal → 534 „Nowy medal.”, newweapon → 535 „Nowa broń.”, newaircraft → 536 „Nowy samolot.”.
# Opis medalu: Game\Missions\Medals\<medal>.txt w katalogu języka (polski — tablica znaków gry, docs/FILE_FORMATS.md).
var console_vars := {}
var medals := []

const PL_TABLE := {0x24: "ś", 0x7b: "ć", 0x5b: "ł", 0x5d: "Ł", 0xa7: "Ś", 0xa8: "ń", 0xe4: "ę", 0xe5: "ą", 0xf6: "ó",
	0xf8: "ź", 0xfc: "ż", 0xdc: "Ż", 0xd6: "Ó", 0xc5: "Ą", 0x7d: "Ć", 0xc4: "Ę"}

static func decode_game_text(b: PackedByteArray, polish: bool) -> String:
	var out := ""
	for x in b:
		if x == 0:
			break
		if polish and PL_TABLE.has(x):
			out += PL_TABLE[x]
		elif x == 0x0d:
			continue
		else:
			out += String.chr(x)   # CP1252 ≈ Latin-1 dla liter używanych w tekstach
	return out

func _give_medal(name: String) -> void:
	console_vars["newmedal"] = "true"
	medals.append(name)
	var rel := "Game/Missions/Medals/%s.txt" % name
	var txt := ""
	for d in [resource_dir.path_join("../" + language), resource_dir.path_join("../English")]:
		var path := _ci_path(d.simplify_path(), rel)
		if path != "":
			var f := FileAccess.open(path, FileAccess.READ)
			if f:
				txt = decode_game_text(f.get_buffer(f.get_length()), d.ends_with("Polski"))
				break
	_log("medal %s: %s" % [name, txt.get_slice("\n", 0).strip_edges() if txt != "" else "(brak opisu)"])

var single_mission := false   # Etap 284 (E6) [rozszerzenie]
var kill_team_left := true     # test OA_KILL_TEAM (Etap 286)
var user_mission := ""         # Etap 286 (E7): nazwa misji z generatora [rozszerzenie]

func _save_roster(sc: Dictionary, success: bool) -> void:
	if pilot_name == "":
		return
	var R = load("res://scripts/roster.gd").new()
	var path := "user://Rosters/%s.roster" % pilot_name
	if single_mission:   # misja pojedyncza: wynik całkowity bez zmian, profil nietknięty [rozszerzenie]
		R.load_file(path)
		end_total_before = R.get_int("SCOR")
		end_total = end_total_before
		_log("misja pojedyncza: profil %s bez zmian" % pilot_name)
		return
	if not R.load_file(path):
		R.set_string("NAME", pilot_name)
		R.set_string("PICT", "pilot01")
		R.add_medal("medal_rookie")
	var m := mission_name.to_lower()
	var side := "axis" if m.begins_with("axis") else "allied"
	var num := int(m.trim_prefix(side + "mission"))
	var c: Dictionary = actors[player_uid].get("counters", {}) if actors.has(player_uid) else {}
	end_total_before = R.get_int("SCOR")
	R.register_mission(sc["counts"], int(c.get("otherkills", 0)), int(sc["total"]), success, side, num, medals)
	R.save_file(path)
	end_total = R.get_int("SCOR")
	_log("profil %s: SCOR %d, ALMI %d, AXMI %d, medale %s" % [pilot_name, R.get_int("SCOR"), R.get_int("ALMI"), R.get_int("AXMI"), R.medals()])

func achievements() -> Array:
	var out := []
	for pair in [["newmedal", 534, "New medal."], ["newweapon", 535, "New weapon."], ["newaircraft", 536, "New Aircraft."]]:
		if String(console_vars.get(pair[0], "")).to_lower() == "true":
			out.append(texts.get(str(pair[1]), pair[2]))
	return out

# ------------------------------------------------------------------ punktacja (Etap 50)

# Statystyki gracza — NfPlayer::ProcessEvent (AfEngine 0x100584b0, zdarzenia 0x1e…0x2b) [kod]:
#   0x1f ackills +0x3c, 0x20 gukills +0x40, 0x21 wukills +0x44, 0x22 inne +0x48, 0x25 friendlykills +0x4c,
#   0x24 crashes +0x54, 0x26 tech_star += v (+0x5c), 0x27 tech_cross += v (+0x58), 0x28 klej +0x60, 0x29 farba +0x64,
#   0x2a schematy +0x68, 0x2b modele +0x6c; 0x1e/0x23 — fragi/śmierci (tylko gra wieloosobowa).
# Zdarzenia przy śmierci pojazdu (AfVehicle 0x10020992…0x10020b8e), gra jednoosobowa: zabójca-gracz ≠ ofiara —
#   ta sama drużyna → 0x25; inaczej samolot (vtable +0xe4/+0xe8) → 0x1f, pojazd naziemny (+0xec) → 0x20,
#   wodny (+0xf0) → 0x21, reszta → 0x22; gracz-ofiara (z dowolnej przyczyny) → 0x24. Baza (0x10001f96…):
#   ta sama drużyna → 0x25, inaczej 0x20.
# Ekran wyniku (Dogfighter.exe 0x4060d1…0x406318) [kod]: wiersz = liczba × wartość:
#   ackills 150, gukills 50, wukills 200, friendlykills −200, kadłub % 5, paliwo % 5 (tylko gdy gracz ma pojazd),
#   tech_star (suma·10) 25, tech_cross (suma·10) 25, klej + farba 250, schematy 500, modele 500, crashes −1000.
const SCORE_ROWS := [["ackills", 150], ["gukills", 50], ["wukills", 200], ["friendlykills", -200], ["armor", 5],
	["fuel", 5], ["tech_star", 25], ["tech_cross", 25], ["paintglue", 250], ["schematics", 500], ["modelkits", 500],
	["crashes", -1000]]

func _score_kill(uid: int, killer: int) -> void:
	if not player_uid or not actors.has(player_uid):
		return
	var a: Dictionary = actors[uid]
	if uid == player_uid:
		_counter("crashes")
		return
	if killer != player_uid:
		return
	if int(a.get("team", 0)) == int(actors[player_uid].get("team", 0)):
		_counter("friendlykills")
	elif a["kind"] == "air":
		_counter("ackills")
	elif String(a["type"]).begins_with("Wu"):
		_counter("wukills")
	elif a["kind"] == "ground":
		_counter("gukills")
	else:
		_counter("otherkills")

func mission_score() -> Dictionary:
	var c: Dictionary = actors[player_uid].get("counters", {}) if actors.has(player_uid) else {}
	var counts := {"ackills": int(c.get("ackills", 0)), "gukills": int(c.get("gukills", 0)),
		"wukills": int(c.get("wukills", 0)), "friendlykills": int(c.get("friendlykills", 0)),
		"tech_star": int(float(c.get("star", 0.0)) * 10.0 + 1e-4), "tech_cross": int(float(c.get("cross", 0.0)) * 10.0 + 1e-4),
		"paintglue": int(c.get("glue", 0)) + int(c.get("paint", 0)), "schematics": int(c.get("plans", 0)),
		"modelkits": int(c.get("kit", 0)), "crashes": int(c.get("crashes", 0))}
	if actors.has(player_uid) and actors[player_uid]["alive"]:
		var a: Dictionary = actors[player_uid]
		counts["armor"] = int(float(a["health"]) * 100.0 / max(float(a["max_health"]), 1e-6))   # _ftol: obcięcie
		var n = a["node"]
		if n is OaAircraft and (n as OaAircraft).fuel_max > 0.0:
			counts["fuel"] = int((n as OaAircraft).fuel * 100.0 / (n as OaAircraft).fuel_max)
	var lines := []
	var total := 0
	for r in SCORE_ROWS:
		var k: int = counts.get(r[0], 0)
		if k == 0:
			continue
		total += k * int(r[1])
		lines.append("%s %d × %d = %d" % [r[0], k, r[1], k * int(r[1])])
	return {"lines": lines, "total": total, "counts": counts}

# ------------------------------------------------------------------ pętla

func _physics_process(delta: float) -> void:
	_vis_reset()   # Etap 312: modele z powrotem w położeniu fizyki, zanim policzy się krok (rozgrywka bez zmian)
	time += delta
	if pid == 0:
		return
	if player_uid and not spawned_fired and actors[player_uid]["alive"]:
		spawned_fired = true
		mission.fire_event(pid, "Spawned")
	if dogfight:
		dogfight.step(delta)
	_player_input(delta)
	_update_dying(delta)   # Etap 259 (R103): przed fizyką pojazdu, jak w ProcessEvent sterowca / lotniskowca
	_update_ai(delta)
	_update_triggers()
	_update_pickups(delta)
	_check_crashes()
	if OS.has_environment("OA_PROBE") and not has_meta("probed") and time > 1.0:
		set_meta("probed", true)
		var sp := get_world_3d().direct_space_state
		for q in OS.get_environment("OA_PROBE").split(";"):
			var c := q.split_floats(",")
			var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c[0], 12, c[1]), Vector3(c[0], -12, c[1])))
			var bs := []
			for k in OaAircraft.world_room_count():
				var w: Dictionary = OaAircraft.trace_world(Vector3(c[0], 12, c[1]), Vector3(c[0], -12, c[1]), k, true, false)
				if w["hit"]: bs.append("%s:%.2f" % [OaAircraft.world_room_name(k), 12 - 24 * float(w["t"])])
			var hn = hit.get("collider")
			_log("PROBE %s,%s godot=%s (%s) bsp=%s" % [c[0], c[1], hit.get("position", Vector3()).y if hit else "-", hn.get_parent().name if hn else "-", bs])
	if OS.has_environment("OA_TRACK") and int(time / float(OS.get_environment("OA_TRACK_DT") if OS.has_environment("OA_TRACK_DT") else "5")) != int((time - delta) / float(OS.get_environment("OA_TRACK_DT") if OS.has_environment("OA_TRACK_DT") else "5")):
		for u in actors:
			var a: Dictionary = actors[u]
			if a.get("alive", false) and a.has("node") and a["node"] is Node3D and (a.get("name", "").match(OS.get_environment("OA_TRACK")) or (u == player_uid and OS.get_environment("OA_TRACK") == "PLAYER")):
				var gai = a.get("gai")
				_log("TRACK %s %s room=%s%s route=%s" % [a["name"], str(a["node"].global_position), actor_room(u), (" v=%.2f ziemia=%s" % [a["node"].get_speed(), a["node"].is_on_ground()]) if a["node"] is OaAircraft else "", str(gai.route_i) + "/" + str(gai.route.size()) + " goal=" + str(gai.dbg_goal) + ((" v=%.2f ziemia=%s gaz=%.2f skręt=%.2f kontakty=%d" % [gai.body.speed(), gai.body.on_ground, gai.body.throttle, gai.body.steer, gai.body.hits]) + " kurs=%.0f" % rad_to_deg(atan2(-gai.root.global_transform.basis.z.x, -gai.root.global_transform.basis.z.z)) + " góra.y=%.2f" % gai.root.global_transform.basis.y.y + " bins=" + str(gai.bins.map(func(x): return snappedf(x, 0.01))) if gai.body else "") + (" " + str(gai.route.map(func(q): return "%s@%s" % [q, room_of(q)])) if OS.has_environment("OA_TRACK_ROUTE") else "") if gai else "-"])
	if fake_pickup != "" and player_uid and time >= float(fake_pickup.get_slice("@", 1)):
		for pk in fake_pickup.get_slice("@", 0).split(",", false):   # Etap 286: lista typów „A,B@s”
			_log("test: podniesienie " + pk)
			_trigger_event("pickedup", player_uid, pk)
		fake_pickup = ""
	# test Etapu 286 (generator misji): OA_KILL_TEAM="drużyna@s" — w chwili s gracz niszczy wszystkich aktorów drużyny
	if OS.has_environment("OA_KILL_TEAM") and player_uid and kill_team_left:
		var kt := OS.get_environment("OA_KILL_TEAM")
		if time >= float(kt.get_slice("@", 1)):
			kill_team_left = false
			for u in actors.keys():
				if u != player_uid and actors.has(u) and actors[u].get("alive", false) and int(actors[u].get("team", 0)) == int(kt.get_slice("@", 0)):
					_log("test: zniszczenie " + String(actors[u].get("name", "")))
					damage(u, 100000.0, player_uid)
	if watch != "" and by_name.has(watch) and int(time * 30) % 60 == 0:
		var w: Dictionary = actors[by_name[watch]]
		var info := ""
		if w.has("gai"):
			info = " punkt trasy %d/%d cel=%d wieża=%.0f°" % [w["gai"].route_i, w["gai"].route.size(), w["gai"].target, rad_to_deg(w["gai"].yaw)]
		_log("obserwacja %s: pos=%s żywy=%s ai=%s%s" % [watch, w["node"].global_position, w["alive"], w["ai"], info])
	if result == "":
		mission.refresh(delta)
	if quit_after > 0 and time >= quit_after:
		_finish_test()

func _player_input(delta: float) -> void:
	if not player_uid:
		return
	var a: Dictionary = actors[player_uid]
	var ac: OaAircraft = a["node"]
	if not a["alive"]:
		return
	var thr := 0.0
	var elev := 0.0
	var ail := 0.0
	var fire := false
	var fire2 := false
	if autopilot == "walkthrough":
		_walkthrough_step(delta)
		return
	if autopilot == "selfbomb":
		# Tryb testowy (Etap 49): gracz stoi w bazie i zrzuca bombę pod siebie (pomiar w oryginale: kadłub 100 % → 49 %).
		# OA_TEAMKILL: Tiger1 przestawiony do drużyny gracza i zniszczony przez gracza (komunikat 121)
		if OS.has_environment("OA_TEAMKILL") and time >= 0.6 and time < 0.6 + 1.0 / 60.0 and by_name.has("tiger1"):
			actors[by_name["tiger1"]]["team"] = a["team"]
			damage(by_name["tiger1"], 1000.0, player_uid)
		# OA_SELFBOMB=N: N bomb co 2.2 s przy zdrowiu 1000 (jak BoostHealth w pomiarze 49c)
		var nb := int(OS.get_environment("OA_SELFBOMB")) if OS.has_environment("OA_SELFBOMB") else 1
		if nb > 1 and not OS.has_environment("OA_NOBOOST") and time >= 0.5 and time < 0.5 + 1.0 / 60.0:
			a["health"] = 1000.0
			a["max_health"] = 1000.0
		for k in nb:
			var tk := 1.0 + 2.2 * k
			if time >= tk and time < tk + 1.0 / 60.0:
				a["weapons"]["Bomb"] = 20
				weapons.select(player_uid, "Bomb")
				weapons.try_fire_secondary(player_uid, 10.0)
				_log("test: bomba pod siebie, zdrowie %.1f / %.1f" % [a["health"], a["max_health"]])
				for u in actors:
					if actors[u]["type"] == "GuAllyBase":
						_log("test: baza %d zdrowie %.1f żywa=%s" % [u, actors[u]["health"], actors[u]["alive"]])
		if int(time * 30) % 15 == 0 and time > 1.0:
			_log("test: gracz zdrowie %.2f (%.0f %%)" % [a["health"], 100.0 * a["health"] / a["max_health"]])
		return
	if autopilot == "china":
		# Tryb testowy (Etap 47): IaBreakable. Gracz unieruchomiony 3 j. od pierwszego przedmiotu w pokoju dziecięcym,
		# nosem do niego, strzela z karabinu 1–3 s; log zdrowia przedmiotu i zrzuconych znajdziek (OA_PKDBG).
		var bu := 0
		for u in actors:
			if actors[u]["kind"] == (OS.get_environment("OA_CHINA_KIND") if OS.has_environment("OA_CHINA_KIND") else "breakable") and String(actors[u].get("room", "")) == "kids_room":
				bu = u
				break
		if not bu:
			return
		var bn: Node3D = actors[bu]["node"]
		var bc: Vector3 = bn.global_position + Vector3(0, 0.15, 0)
		if time > 0.9 and time < 0.92:
			ac.simulate = false
			var pp4: Vector3 = bc + Vector3(3.0, 0.0, 0.0)
			ac.global_transform = Transform3D(Basis.looking_at(-(bc - pp4).normalized(), Vector3.UP), pp4)
			aircraft_room_sync(ac, "kids_room")
			_log("test: przedmiot %s (%s) w %s, zdrowie %.1f, promień %.2f" % [actors[bu]["model"], actors[bu]["room"], bn.global_position,
				actors[bu]["health"], actors[bu]["radius"]])
		if time > 1.0 and time < 3.0:
			weapons.try_fire(player_uid, 1.0 / 60.0)
		if int(time * 30) % 15 == 0 and time > 1.0:
			_log("test: %s zdrowie %.1f żywy=%s" % [actors[bu]["model"], actors[bu]["health"], actors[bu]["alive"]])
		return
	if autopilot == "weapons":
		# Tryb testowy (Etap 43): bronie poboczne na prawdziwym poziomie. Gracz unieruchomiony 5 j. przed Tiger1,
		# nosem do niego, odpala dwie rakiety (1.1 i 2.1 s); potem 1.2 j. nad czołgiem zrzuca bombę (3.5 s).
		var t1w: int = by_name.get("tiger1", 0)
		if not t1w:
			return
		var tnw: Node3D = actors[t1w]["node"]
		if time > 1.0 and time < 1.02:
			ac.simulate = false
			a["weapons"]["Bomb"] = 20
			a["weapons"]["Rocket"] = 30
			var off: Vector3 = tnw.global_transform.basis.x.normalized() * 5.0 + Vector3(0, 0.6, 0)
			var pp: Vector3 = tnw.global_position + off
			ac.global_transform = Transform3D(Basis.looking_at(-(tnw.global_position - pp).normalized(), Vector3.UP), pp)
			weapons.select(player_uid, "Rocket")
			_log("test: gracz 5 j. przed Tiger1, zdrowie czołgu %.1f" % actors[t1w]["health"])
		if (time >= 1.1 and time < 1.1 + 1.0 / 60.0) or (time >= 2.1 and time < 2.1 + 1.0 / 60.0):
			weapons.try_fire_secondary(player_uid, 10.0)
			_log("test: rakieta")
		if time > 3.0 and time < 3.02:
			ac.global_transform = Transform3D(Basis(), tnw.global_position + Vector3(0, 1.2, 0))
			weapons.select(player_uid, "Bomb")
		if time > 3.5 and time < 3.52:
			weapons.try_fire_secondary(player_uid, 10.0)
			_log("test: bomba zrzucona")
		if int(time * 30) % 15 == 0 and time > 1.0:
			_log("test: Tiger1 zdrowie %.1f żywy=%s; gracz %.1f" % [actors[t1w]["health"], actors[t1w]["alive"], a["health"]])
		return
	if autopilot == "missile":
		# Tryb testowy (Etap 43): Missile i ParaMine na prawdziwym poziomie. Gracz unieruchomiony 10 j. od Tiger1, nos
		# odchylony o 15° (pocisk musi skręcić); 1.1 s — pocisk; 4.0 s — gracz 1.5 j. nad czołgiem zrzuca minę i odlatuje.
		var t1m: int = by_name.get("tiger1", 0)
		if not t1m:
			return
		var tnm: Node3D = actors[t1m]["node"]
		if time > 1.0 and time < 1.02:
			ac.simulate = false
			a["weapons"]["Missile"] = 25
			a["weapons"]["ParaMine"] = 40
			var off2: Vector3 = tnm.global_transform.basis.x.normalized() * 10.0 + Vector3(0, 1.0, 0)
			var pp2: Vector3 = tnm.global_position + off2
			var look: Vector3 = (tnm.global_position - pp2).normalized().rotated(Vector3.UP, deg_to_rad(15.0))
			ac.global_transform = Transform3D(Basis.looking_at(-look, Vector3.UP), pp2)
			weapons.select(player_uid, "Missile")
			_log("test: gracz 10 j. od Tiger1, zdrowie czołgu %.1f" % actors[t1m]["health"])
		if time >= 1.1 and time < 1.1 + 1.0 / 60.0:
			weapons.try_fire_secondary(player_uid, 10.0)
			_log("test: pocisk Missile")
		for bl in weapons.bullets:
			if bl["kind"] == "Missile" and int(time * 60) % 6 == 0:
				_log("test: Missile p=%s cel=%d a=%s" % [bl["p"], bl["target"], bl["accel"]])
		if time > 3.9 and time < 3.92:
			ac.global_transform = Transform3D(Basis(), tnm.global_position + Vector3(0, 1.5, 0))
			weapons.select(player_uid, "ParaMine")
		if time >= 4.0 and time < 4.0 + 1.0 / 60.0:
			weapons.try_fire_secondary(player_uid, 10.0)
			_log("test: mina zrzucona")
		if time > 4.1 and time < 4.12:
			ac.global_transform = Transform3D(Basis(), tnm.global_position + Vector3(0, 6.0, 0))
		for bl in weapons.bullets:
			if bl["kind"] == "ParaMine" and int(time * 30) % 15 == 0:
				_log("test: mina p=%s v=%s uzbrojona=%.2f" % [bl["p"], bl["v"], bl["armed"]])
		if int(time * 30) % 15 == 0 and time > 1.0:
			_log("test: Tiger1 zdrowie %.1f żywy=%s; gracz %.1f" % [actors[t1m]["health"], actors[t1m]["alive"], a["health"]])
		return
	if autopilot == "tesla":
		# Tryb testowy (Etap 44): cewka Tesli 1–3 s, potem działo cząsteczkowe 4–6 s; gracz unieruchomiony 6 j. od Tiger1
		# nosem do niego. Log OA_WLOG pokazuje łańcuch ogniw i obrażenia.
		var t1t: int = by_name.get("tiger1", 0)
		if not t1t:
			return
		var tnt: Node3D = actors[t1t]["node"]
		if time > 0.9 and time < 0.92:
			ac.simulate = false
			a["weapons"]["Teslacoil"] = 150
			a["weapons"]["ParticleBeam"] = 150
			var off3: Vector3 = tnt.global_transform.basis.x.normalized() * 6.0 + Vector3(0, 0.8, 0)
			var pp3: Vector3 = tnt.global_position + off3
			ac.global_transform = Transform3D(Basis.looking_at(-(tnt.global_position - pp3).normalized(), Vector3.UP), pp3)
			weapons.select(player_uid, "Teslacoil")
			var near := []
			for u in actors:
				if u != player_uid and actors[u]["alive"] and weapons.is_vehicle(actors[u]) \
						and actors[u]["node"].global_position.distance_to(tnt.global_position) < 10.0:
					near.append("%s %.1f" % [actors[u]["name"], actors[u]["node"].global_position.distance_to(tnt.global_position)])
			_log("test: gracz 6 j. od Tiger1; pojazdy w 10 j. od czołgu: %s" % [near])
		if time > 1.0 and time < 3.0:
			weapons.try_fire_secondary(player_uid, 1.0 / 60.0)
		if time > 3.9 and time < 3.92:
			weapons.select(player_uid, "ParticleBeam")
		if time > 4.0 and time < 6.0:
			weapons.try_fire_secondary(player_uid, 1.0 / 60.0)
		if int(time * 30) % 15 == 0 and time > 1.0:
			_log("test: Tiger1 zdrowie %.1f żywy=%s; amunicja %s" % [actors[t1t]["health"], actors[t1t]["alive"], a["weapons"]])
		return
	if autopilot == "tanks":
		# Tryb testowy: gracz zaparkowany 3 j. od Tiger1 (agresja 0 → wykrywanie do 4 j.) (w jego pokoju); czołg ma go wykryć i ostrzelać.
		var t1: int = by_name.get("tiger1", 0)
		if t1 and time > 1.0 and time < 1.02:
			var tn: Node3D = actors[t1]["node"]
			ac.simulate = false
			ac.global_position = tn.global_position + tn.global_transform.basis.x.normalized() * 3.0 + Vector3(0, 0.1, 0)
			_log("test: gracz obok Tiger1 (agresja %d)" % actors[t1]["aggression"])
		if t1 and int(time * 30) % 30 == 0 and time > 1.0:
			var g = actors[t1]["gai"]
			_log("test: Tiger1 wieża=%.0f° lufa=%.0f° cel=%d; gracz zdrowie=%.0f" % [rad_to_deg(g.yaw), rad_to_deg(g.pitch), g.target, a["health"]])
		if OS.has_environment("OA_DMG"):
			var fwd_uid: int = by_name.get("fw190", 0)
			if fwd_uid and actors[fwd_uid]["node"] is OaAircraft:
				var fn: OaAircraft = actors[fwd_uid]["node"]
				if fn.simulate and fn.get_speed() > 0.05:
					_log("diag Fw190 kind=%s thr=%.2f rpm=%.3f t=%.3f pos=%s v=%s ziemia=%s ai=%s góra=%s" % [actors[fwd_uid]["kind"], fn.throttle, fn.get_rpm(), time, fn.global_position, fn.get_velocity(), fn.is_on_ground(), actors[fwd_uid]["ai"], fn.global_transform.basis.y.normalized()])
		return
	if autopilot == "raydbg" and time > 0.5 and time < 0.52:
		for r in rooms: _log("pokój %s %s" % [r, rooms[r]])
		for q in [Vector3(6.4, 15.2, 27.3), Vector3(3.5, 15.1, 26.6), Vector3(-4.9, 13.2, -3.2)]: _log("room_of %s = %s" % [q, room_of(q)])
		var sp := get_world_3d().direct_space_state
		for seg in OS.get_environment("OA_RAYS").split(";"):
			var v := seg.split_floats(",")
			if v.size() < 6: continue
			var a0 := Vector3(v[0], v[1], v[2]); var b0 := Vector3(v[3], v[4], v[5])
			var from := a0
			for k in 6:
				var hit := sp.intersect_ray(PhysicsRayQueryParameters3D.create(from, b0))
				if hit.is_empty():
					_log("ray %s→%s: wolne od %s" % [a0, b0, from]); break
				var col: Object = hit["collider"]
				_log("ray %s→%s: traf %s n=%s w %s" % [a0, b0, hit["position"], hit["normal"], col.get_parent().name if col else "?"])
				from = hit["position"] + (b0 - a0).normalized() * 0.05
	if autopilot == "ai2":
		# Tryb testowy: jak w AlliedMission1 po aCannonPickedUp — Fw190 startuje z holu na parterze z celem = gracz
		# (zaparkowany w bazie w pokoju dziecięcym); sprawdza drogę przez portale (klatka schodowa, drzwi).
		var fw2: int = by_name.get("fw190", 0)
		if fw2 and not actors[fw2]["ai"] and time > 1.0:
			ac.simulate = false
			afs_call("BoostHealth", [fw2, 100], 0)
			afs_call("AIActivate", [fw2], 0)
			afs_call("AISetAggression", [fw2, 40], 0)
			afs_call("AISetTargetActor", [2, 1000, 1000, 0, fw2, player_uid], 0)
		if fw2 and OS.has_environment("OA_CONTACTS"):
			# diagnostyka zderzeń (Etap 34): każdy krok z kontaktem OBB w przedziale OA_CONTACTS="t0,t1"
			var win := OS.get_environment("OA_CONTACTS").split_floats(",")
			var fc: OaAircraft = actors[fw2]["node"]
			var cs: PackedVector3Array = fc.get_last_contacts()
			if win.size() >= 2 and time >= win[0] and time <= win[1] and cs.size() > 0:
				var bb := fc.global_transform.basis.orthonormalized()
				_log("kontakt t=%.3f pos=%s v=%s prawo=%s góra=%s przód=%s ziemia=%s %s" % [time, fc.global_position, fc.get_velocity(), bb.x, bb.y, bb.z, fc.is_on_ground(), cs])
		if fw2 and int(time * 30) % (15 if OS.has_environment("OA_TRACE") else 60) == 0:
			var f2: Dictionary = actors[fw2]
			var ai: RefCounted = f2["airai"]
			_log("test: Fw190 góra.y=%.2f ziemia=%s pos=%s pokój=%s%s prędkość=%.2f obroty=%.3f serie=%d nos.y=%.2f ster=%s podłoga=%.2f sufit=%.2f bins=%s; gracz zdrowie=%.0f" % [f2["node"].global_transform.basis.y.normalized().y, f2["node"].is_on_ground(), 
				f2["node"].global_position, room_of(f2["node"].global_position), ("" if f2["node"].get_room() < 0 else " bsp=" + OaAircraft.world_room_name(f2["node"].get_room())), f2["node"].get_speed(), f2["node"].get_rpm(), ai.bursts,
				f2["node"].global_transform.basis.z.normalized().y, ai.ctl, ai.floor_t, ai.ceil_t, ai.bins, a["health"]])
		return
	if autopilot == "ai":
		# Tryb testowy: gracz stoi w bazie, Fw190 dostaje AI i cel = gracz (jak aCannonPickedUp).
		var fw: int = by_name.get("fw190", 0)
		if fw and not actors[fw]["ai"] and time > 1.0:
			# Fw190 przeniesiony do pokoju dziecięcego (ten sam pokój co zaparkowany gracz), żeby sprawdzić atak
			# bez nawigacji między piętrami; start w powietrzu z prędkością 3
			ac.simulate = false
			var fwn: OaAircraft = actors[fw]["node"]
			fwn.global_transform = Transform3D(Basis.looking_at(Vector3(1, 0, 0), Vector3.UP), Vector3(-15.0, 16.0, -4.0))
			fwn.set_velocity(Vector3(-3, 0, 0))
			afs_call("AIActivate", [fw], 0)
			afs_call("AISetTargetActor", [2, 1000, 1000, 0, fw, player_uid], 0)
		if fw and int(time * 30) % 60 == 0:
			var f: Dictionary = actors[fw]
			_log("test: Fw190 pos=%s prędkość=%.2f żywy=%s serie=%d; gracz zdrowie=%.0f" % [f["node"].global_position,
				f["node"].get_speed(), f["alive"], f["airai"].bursts if f.has("airai") else -1, a["health"]])
		return
	if autopilot == "accel":
		# pomiar jak w oryginale (Etap 23): gaz (x) przez 3 s, potem puszczony; pozycja co 0.25 s
		# OA_ACCEL_WAIT=s (Etap 97): postój przed gazem — oryginał stoi przed pierwszym „x” (osiada i cofa się)
		var await_s: float = float(OS.get_environment("OA_ACCEL_WAIT")) if OS.has_environment("OA_ACCEL_WAIT") else 0.0
		thr = 1.0 if time >= await_s and time < await_s + 3.0 else 0.0
		# OA_ACCEL_DT=0.1 (Etap 97): log od t = 0 co zadany krok, z wysokością nosa — do porównania z path.dat oryginału
		var adt: float = float(OS.get_environment("OA_ACCEL_DT")) if OS.has_environment("OA_ACCEL_DT") else 0.25
		var t0: float = 0.0 if OS.has_environment("OA_ACCEL_DT") else 3.0
		if time >= t0 and int(time / adt) != int((time - _accel_dt) / adt):
			_log("accel: t=%.2f pos=%s v=%.2f thr=%.2f nos_y=%.3f" % [time, ac.global_position, ac.get_speed(), ac.throttle,
				ac.global_transform.basis.z.normalized().y])
	elif autopilot == "land":
		# Etap 54: start, krótki lot prosto, zdjęcie gazu i łagodne zniżanie do przyziemienia i zatrzymania —
		# sprawdza, czy model lotu pozwala wylądować z klawiatury (skrzydła poziomo, nos lekko w dół)
		var nose_y2: float = ac.global_transform.basis.z.normalized().y
		var bank2: float = ac.global_transform.basis.x.normalized().y
		if _takeoff_t < 0.0 and ac.get_speed() > 1.6:
			_takeoff_t = time
		var tt2: float = time - _takeoff_t if _takeoff_t >= 0.0 else -1.0
		ail = clamp(-bank2 * 3.0, -1.0, 1.0)
		if tt2 < 0.0:
			thr = 1.0
		elif tt2 < float(OS.get_environment("OA_LAND_T") if OS.has_environment("OA_LAND_T") else "1.2"):
			thr = 1.0
			elev = clamp((0.25 - nose_y2) * 4.0, -1.0, 1.0)
		else:
			thr = -1.0
			elev = 0.0 if ac.is_on_ground() else clamp((-0.05 - nose_y2) * 4.0, -1.0, 1.0)
		if int(time * 2.0) != int((time - _accel_dt) * 2.0):
			_log("land: t=%.1f v=%.2f wys=%.2f ziemia=%s gaz=%.2f zdrowie=%.0f" % [time, ac.get_speed(), ac.global_position.y,
				ac.is_on_ground(), ac.throttle, a["health"]])
	elif autopilot == "takeoff":
		thr = 1.0
		# rozbieg, oderwanie, potem utrzymanie lekkiego wznoszenia (nos ~6° w górę)
		var nose_y: float = ac.global_transform.basis.z.normalized().y
		# silnik rusza dopiero po ~4 s rozruchu; drzwi są ~8 j. przed pasem, więc wznoszenie od prędkości 1.6 j./s
		if _takeoff_t < 0.0 and ac.get_speed() > 1.6:
			_takeoff_t = time
		var tt: float = time - _takeoff_t if _takeoff_t >= 0.0 else -1.0
		elev = 0.0 if tt < 0.0 else clamp((0.3 - nose_y) * 4.0, -1.0, 1.0)
		ail = 0.0
		if tt > 0.3 and tt < 3.0:
			# skręt przed zamkniętymi drzwiami: przechył ~50° w prawo i ściąganie drążka
			var bank: float = ac.global_transform.basis.x.normalized().y   # >0 = lewe skrzydło (+X) w górę, przechył w prawo
			ail = clamp((0.75 - bank) * 2.0, -1.0, 1.0)
			elev = clamp(elev + 0.6, -1.0, 1.0)
		fire = tt > 3.0
	elif _want_pause():
		pass   # Etap 256: w pauzie (także przy zwalnianiu czasu) klawisze idą do okien, nie do pojazdu
	elif mp_msg and mp_msg.visible:
		pass   # Etap 261: aktywne okno ImMpMessage dostaje klawiaturę (ForceActiveWindow), pojazd bez sterów
	else:
		# Etap 55: wiązania z user.ini (scripts/controls.gd) + mysz i joystick; W/S zostają jako dodatkowy gaz
		# Etap 303 (E10, pkt 20): śmigłowiec gracza „jak dron” (ustawienie w Ustawieniach → Sterowanie → Śmigłowce) [rozszerzenie]
		var drone: bool = ac.heli and Controls.heli_drone
		ac.drone = drone
		if drone:
			var di := Controls.drone_inputs()
			ac.drone_climb = di.x
			ac.drone_yaw = di.y
			ac.drone_fwd = di.z
			ac.drone_side = di.w
			ac.throttle = 1.0   # wirnik zawsze na obrotach; moc reguluje wznoszenie
		if drone: pass
		elif Controls.held("+thrustinc") or Input.is_key_pressed(KEY_W): thr += 1.0
		if not drone and (Controls.held("+thrustdec") or Input.is_key_pressed(KEY_S)): thr -= 1.0
		if Controls.held("+pitchup"): elev -= 1.0
		if Controls.held("+pitchdown"): elev += 1.0
		if Controls.held("+bankleft"): ail -= 1.0
		if Controls.held("+bankright"): ail += 1.0
		var ax := Controls.axes(delta)
		ail = clamp(ail + ax.x, -1.0, 1.0)
		elev = clamp(elev + ax.y, -1.0, 1.0)
		thr = clamp(thr + ax.z, -1.0, 1.0)     # Etap 281: spusty pada jak +thrustinc / +thrustdec [rozszerzenie]
		var jt := Controls.joy_throttle()      # zdarzenie 0x63: gaz bezwzględny (Etap 88) [kod]
		if drone:
			elev = 0.0
			ail = 0.0
			thr = 0.0
			jt = -1.0
		if jt >= 0.0:
			ac.throttle = jt
		fire = Controls.held("+primattack") or (Controls.mouse_flight and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
		fire2 = Controls.held("+secattack") or (Controls.mouse_flight and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	var gseg: Array = []
	for seg in gctl:   # diagnostyka Etapu 156 / 159 (OA_GCTL="t0,gaz,ster_wys,lotki;t1,…") — ostatni odcinek z t ≤ czas
		if seg.size() == 4 and time >= seg[0]:
			gseg = seg
	if not gseg.is_empty():
		thr = 0.0
		ac.throttle = gseg[1]
		elev = gseg[2]
		ail = gseg[3]
	ac.throttle_input = thr * 0.02
	ac.elevator = elev
	ac.aileron = ail
	if dogfight and dogfight.net:
		# OA_NET_TEST_FIRE2: test — broń dodatkowa trzymana 0.5 s co 2 s, gdy samolot ją ma [test]
		if OS.has_environment("OA_NET_TEST_FIRE2") and fmod(time, 2.0) < 0.5 and weapons.secondary_of(player_uid) != "":
			fire2 = true
		dogfight.net.local_fire(fire, fire2)   # Etap 197: 0xb9 / 0xba przy zmianie przycisku
	if fire:
		weapons.try_fire(player_uid, delta)
	if fire2:
		weapons.try_fire_secondary(player_uid, delta)

# Tryb testowy: przejście misji skrótami (teleport do znajdziek, zniszczenie celów, lądowanie) —
# sprawdza łańcuch skrypt → host → wyzwalacze → skrypt, nie umiejętności pilota.
var _wt_next := 2.0

var _trace_next := 0.0

func _wt_tp(ac: OaAircraft, pos: Vector3, room := "", why := "") -> void:
	ac.global_transform = Transform3D(Basis(Vector3.UP, ac.rotation.y), pos)
	ac.reset_motion()
	aircraft_room_sync(ac, room)
	# pokój ustawiony wprost — wykrywanie teleportu w _check_crashes nie może go nadpisać przybliżeniem room_of
	if actors.has(player_uid) and actors[player_uid]["node"] == ac:
		actors[player_uid]["prev_pos"] = pos
		# teleport kończy się czasem tuż przy ścianie (znajdźka leżąca pod nią) — przez 1 s bez testu przejścia
		# przez ścianę, który dotyczy lotu, nie przeskoku testu (AxisMission10: PuFuel w holu)
		actors[player_uid]["tp_grace"] = time + 1.0
	_log("test: " + why)
	if OS.has_environment("OA_TPDBG"):
		_log("  tp: pokój %s → %s (BSP %d)" % [room, OaAircraft.world_room_name(ac.get_room()) if ac.get_room() >= 0 else "-", ac.get_room()])

# Przejście testowe dowolnej misji (Etap 53): skróty zamiast lotu — teleport do znajdziek, do kul i pokoi wyzwalaczy
# gracza, strzał w przełączniki, zniszczenie przeciwników, na końcu lądowanie w bazie. Sprawdza łańcuch
# skrypt → host → wyzwalacze → skrypt, nie umiejętności pilota.
func _walkthrough_step(_delta: float) -> void:
	# Diagnostyka (Etap 111): OA_WT_HOLD="pokój;x,y,z;t0;t1" — w oknie czasu gracz stoi w punkcie (jak gracz, który
	# wleciał do pokoju i krąży w nim), przejście testowe wstrzymane. OA_TRACE=nazwa — pozycja aktora co 0.5 s.
	if OS.has_environment("OA_TRACE") and time >= _trace_next:
		_trace_next = time + 0.5
		for u in actors:
			if actors[u]["name"] == OS.get_environment("OA_TRACE") and actors[u]["alive"] and is_instance_valid(actors[u]["node"]):
				var tn: Node3D = actors[u]["node"]
				var tv := Vector3.ZERO
				var tx := ""
				if tn is OaAircraft:
					var ta := tn as OaAircraft
					tv = ta.get_velocity()
					tx = " rpm=%.2f gaz=%.2f ziemia=%s silnik=%s/%s kontakty=%d" % [ta.get_rpm(), ta.get_hud_throttle(), ta.is_on_ground(), ta.is_engine_starting(), ta.is_engine_running(), ta.get_last_contacts().size()]
				_log("trace %s: pos=%s |v|=%.3f v=%s przód=%s%s" % [actors[u]["name"], tn.global_position, tv.length(), tv, tn.global_transform.basis.z, tx])
	if OS.has_environment("OA_WT_HOLD") and actors.has(player_uid) and actors[player_uid]["alive"]:
		var hp := OS.get_environment("OA_WT_HOLD").split(";")
		if hp.size() == 4 and time >= float(hp[2]) and time <= float(hp[3]):
			var hc := hp[1].split(",")
			var hpos := Vector3(float(hc[0]), float(hc[1]), float(hc[2]))
			var hac: OaAircraft = actors[player_uid]["node"]
			if hac.global_position.distance_to(hpos) > 0.01:
				_wt_tp(hac, hpos, hp[0], "postój diagnostyczny")
			else:
				hac.reset_motion()
			return
	if time < _wt_next or result != "" or not actors.has(player_uid) or not actors[player_uid]["alive"]:
		return
	# Etap 163 [projekt własny, test]: gdy skrypt ma kulę lądowania przy starcie, po powrocie do bazy kolejny krok
	# dopiero po przyziemieniu (najwyżej 4 s) —
	# skrypty sprawdzają lądowanie w bazie (AlliedMission9 aMissionSuccess: IsOnGround i GetSpeed ≤ 1, akcja co 0.25 s),
	# a samolot opada z wysokości teleportu dłużej niż 1 s; kryterium sukcesu misji bez zmian
	if not _wt_away and _wt_land and _wt_final and time - _wt_ret_t < 4.0 and actors[player_uid]["node"] is OaAircraft \
			and not (actors[player_uid]["node"] as OaAircraft).is_on_ground():
		return
	_wt_next = time + 1.0
	var pa: Dictionary = actors[player_uid]
	var ac: OaAircraft = pa["node"]
	var base := _wt_base()
	# między krokami powrót do bazy: skrypty karzą pozostawanie na wrogim terytorium (np. AlliedMission4,
	# aDHallEntered: 8 s + 7 s w holu → Console("kill"))
	if _wt_away:
		_wt_away = false
		_wt_ret_t = time
		_wt_home(ac, base, "powrót do bazy")
		return
	_wt_away = true
	# 0. aktywni napastnicy (wrogowie z celem od AISetTargetActor) — najpierw, bo niszczą gracza i chronione
	#    jednostki szybciej niż przejście dojdzie do kroku 4 (AxisMission8: odradzany Spitfire, AxisMission9: okręty)
	#    Najwyżej co 6 s — skrypty odradzają napastników bez końca (AxisMission10: Must1), reszta kroków musi iść dalej.
	for uid in actors if time - _wt_attack >= 6.0 else []:
		var a0: Dictionary = actors[uid]
		# cel ze skryptu (AISetTargetActor) albo cel wybrany przez działo jednostki naziemnej (skan, tryb 0)
		var tg := int(a0.get("target", 0))
		if tg == 0 and a0.has("gai"):
			tg = int(a0["gai"].target)
		if a0["alive"] and a0["kind"] in ["ground", "air"] and is_enemy(player_uid, uid) and tg != 0 \
				and actors.has(tg) and actors[tg]["alive"]:
			_wt_attack = time
			_log("test: zniszczenie napastnika %s (%s)" % [a0["name"], a0["type"]])
			damage(uid, 100000.0, player_uid)
			return
	# 0b. zdrowie gracza poniżej połowy: lot po PuRepairs, jak zrobiłby gracz. Bez naprawy w zasięgu — naprawa
	#     testowa (projekt własny — przejście testowe: sprawdza logikę misji, nie przeżywalność; AxisMission8 — odradzany
	#     Spitfire co kilkanaście sekund trafia gracza seriami po 5 pkt).
	if float(pa["health"]) < 0.5 * float(pa.get("max_health", 100.0)):
		for pk in pickups:
			if pk.get("active", true) and String(pk["type"]) == "PuRepairs" and is_instance_valid(pk["node"]):
				_wt_tp(ac, pk["node"].global_position + Vector3(0, 0.05, 0), pk["room"], "lot po naprawę PuRepairs")
				return
		pa["health"] = pa.get("max_health", 100.0)
		_log("test: naprawa testowa (brak PuRepairs)")
	# 1. znajdźki (te, które zostają — stanowiska, PuFuel przy pełnym baku, posiadany klucz — tylko raz)
	#    Do 3 podejść: znajdźka wyrzucona z rozbitego pojazdu leci jeszcze w górę i jedna wizyta może ją minąć
	#    (AxisMission6: PuKeyGreen z Shermana2).
	#    Tylko znajdźki leżące ≥ 2 s (świeżo wyrzucone jeszcze lecą; AxisMission10: PuRepairs z Mustanga w ścianie).
	var cand := pickups.filter(func(x): return int(x.get("visits", 0)) < 3 and float(x.get("age", 0.0)) >= 2.0)
	if cand.size() > 0:
		var pk: Dictionary = cand[0]
		pk["visits"] = int(pk.get("visits", 0)) + 1
		_wt_tp(ac, pk["node"].global_position + Vector3(0, 0.05, 0), pk["room"], "lot do znajdźki " + pk["type"])
		return
	# 2. wyzwalacze gracza: kula statyczna (poza kulą bazy), kula wokół aktora, pokój
	for h in triggers:
		var t: Dictionary = triggers[h]
		if t.get("wt", false) or t["state"] or _person_uid(t) != player_uid:
			continue
		match int(t["kind"]):
			1:
				if t["pos"].distance_to(base) < 2.0:
					continue
				t["wt"] = true
				_wt_tp(ac, t["pos"] + Vector3(0, 0.3, 0), t["room"], "kula wyzwalacza %d w %s" % [h, t["room"]])
				return
			2:
				var tu: int = by_name.get(String(t["target"]).to_lower(), 0)
				if tu and actors[tu]["alive"]:
					t["wt"] = true
					_wt_tp(ac, actors[tu]["node"].global_position + Vector3(0, 0.4, 0), "", "kula wokół %s" % t["target"])
					return
			4:
				if rooms.has(t["room"]):
					t["wt"] = true
					var box: AABB = rooms[t["room"]]
					_wt_tp(ac, Vector3(box.get_center().x, box.position.y + 1.0, box.get_center().z), t["room"], "pokój %s" % t["room"])
					return
	# 3. przełączniki światła (raz każdy)
	for uid in actors:
		var a: Dictionary = actors[uid]
		if a["kind"] == "interactive" and a["type"] == "IaLightswitch" and not a["locked"] and not a.get("wt", false):
			a["wt"] = true
			_log("test: strzał w przełącznik " + a["name"])
			interactive_hit(a["node"].global_position)
			return
	# 3a. drzwi zamknięte, na które czeka TriggerOpen — strzał (otwarcie wymaga kluczy jak u gracza)
	for h in triggers:
		var t: Dictionary = triggers[h]
		if int(t["kind"]) == 8 and not t["state"] and not t.get("wt", false):
			var du := _person_uid(t)
			if du and actors.has(du) and actors[du]["type"] == "IaDoor" and not actors[du]["open"]:
				# drugie skrzydło tego samego przejścia (zamknięte skrzydła stykają się prostopadłościanami) — najpierw ono:
				# skrypt może po otwarciu zamknąć zamkiem oba skrzydła (AxisMission8: aLockLiving), a zamek bez koloru
				# klucza blokuje strzał (IaDoor::ProjectileCollision 0x1000f83b) [projekt własny — przejście testowe]
				var wing := _door_wing_of(du)
				if wing:
					actors[wing]["wt"] = true
					_log("test: strzał w drugie skrzydło " + actors[wing]["name"])
					door_shot(wing, player_uid)
					return
				t["wt"] = true
				_log("test: strzał w drzwi " + actors[du]["name"])
				door_shot(du, player_uid)
				return
	# 3c. TriggerCleared — rozbicie przedmiotów w kuli wyzwalacza
	for h in triggers:
		var t: Dictionary = triggers[h]
		if int(t["kind"]) == 12 and not t["state"]:
			for uid in actors:
				var a: Dictionary = actors[uid]
				if a["kind"] == "breakable" and a["alive"] and a["node"].global_position.distance_to(t["pos"]) <= float(t["radius"]) + 1.0:
					_log("test: rozbicie %s przy wyzwalaczu %d" % [a["model"], h])
					damage(uid, 100.0, player_uid)
					return
	# 3b. przedmioty z ukrytą znajdźką (HidePickup) — rozbicie
	for uid in actors:
		var a: Dictionary = actors[uid]
		if a["kind"] == "breakable" and a["alive"] and String(a.get("pickup_type", "")) != "":
			_log("test: rozbicie %s z %s" % [a["model"], a["pickup_type"]])
			damage(uid, 100.0, player_uid)
			return
	# 4. przeciwnicy (inna drużyna niż gracz, pojazdy i bazy)
	for uid in actors:
		var a: Dictionary = actors[uid]
		if a["alive"] and int(a["team"]) != 0 and is_enemy(player_uid, uid) and a["kind"] in ["ground", "air"]:
			_log("test: zniszczenie %s (%s)" % [a["name"], a["type"]])
			damage(uid, 100000.0, player_uid)
			return
	# 4a. (od pierwszej powtórki) pozostałe zamknięte drzwi — strzał, jak gracz otwierający przejścia jednostkom AI
	#     (np. AxisMission7: jeep doktora jedzie do salonu przez door_livingroom_entrancehall)
	if _wt_reset >= 1:
		for uid in actors:
			var a: Dictionary = actors[uid]
			if a["type"] == "IaDoor" and not a["open"] and not a.get("wt", false):
				a["wt"] = true
				_log("test: strzał w drzwi " + a["name"])
				door_shot(uid, player_uid)
				return
	# 5. lądowanie w bazie
	_wt_away = false
	if ac.global_position.distance_to(_wt_home_pos(base)) > 1.0:
		_wt_home(ac, base, "lądowanie w bazie %s" % base)
		return
	# nic do zrobienia: wyzwalacze mogły zgasnąć — od nowa za 5 s
	if _wt_reset < 40:
		_wt_reset += 1
		for h in triggers:
			triggers[h].erase("wt")
		for uid in actors:
			actors[uid].erase("wt")
		_wt_next = time + 5.0
		_wt_final = true
		_log("test: brak dalszych kroków, powtórka wyzwalaczy")

var _wt_reset := 0
var _wt_attack := -100.0
var _wt_away := false
var _wt_ret_t := -100.0
var _wt_land := false   # skrypt ma kulę lądowania przy starcie — po powrocie czekać na przyziemienie
var _wt_final := false   # przejście bez dalszych kroków (powtórki) — dopiero wtedy czekać na przyziemienie w bazie

# Etap 163 [projekt własny, test]: powrót do bazy w pozie startu (AddStartPos), nie z kursem z poprzedniego kroku —
# przy innym kursie samolot po teleporcie zsuwał się na wóz strażacki bazy (AlliedMission9) i nie przyziemiał
# kula lądowania skryptu w pobliżu startu (TriggerStaticSphere, np. m_locPlrbase) — lądowanie w jej środku
func _wt_home_pos(base: Vector3) -> Vector3:
	for h in triggers:
		var t: Dictionary = triggers[h]
		if int(t["kind"]) == 1 and t["pos"].distance_to(base) < 2.0:
			_wt_land = true
			return t["pos"]
	return base

func _wt_home(ac: OaAircraft, base: Vector3, why: String) -> void:
	base = _wt_home_pos(base)
	_wt_tp(ac, base + Vector3(0, 0.08, 0), String(start_positions[0][0]) if start_positions.size() > 0 else "", why)
	var pa: Dictionary = actors.get(player_uid, {})
	if pa.has("spawn_basis") and pa["node"] == ac:
		ac.global_transform = Transform3D(pa["spawn_basis"], ac.global_position)
		ac.reset_motion()

func _wt_base() -> Vector3:
	if start_positions.size() > 0:
		return OaMission.game_position(start_positions[0][1])
	return mission_var("m_locPlrbase")

func mission_var(_name: String) -> Vector3:
	# m_locPlrbase z SetupLevelData — odczytane z pierwszego wywołania TriggerStaticSphere
	for h in triggers:
		if triggers[h]["kind"] == 1:
			return Vector3(triggers[h]["pos"].x, triggers[h]["pos"].y, -triggers[h]["pos"].z)
	return Vector3()

# Etap 107: opis ciała trafionego odcinkiem (diagnostyka „przejścia przez ścianę”)
func _body_desc(src: int) -> String:
	if src > -2:
		return ""
	var n = OaAircraft.world_body_node(src)
	if n == null or not (n is Node):
		return "(ciało ?)"
	var nd := n as Node
	var lod := " LOD" if OaLod.is_lod(nd) else ""
	return "(ciało %s%s, %s)" % [nd.name, lod, str(nd.get_path()).substr(maxi(0, str(nd.get_path()).length() - 90))]

# Etap 258 — rozprysk przy wejściu i wyjściu z wody (AfVehicle 0x1001c7f0…0x1001c9b3) [kod]: gdy IsInWater (+0x465)
# ≠ zapamiętanej +0x438 (konstruktor 0x1001ad6b: 0), +0x438 := IsInWater i zdarzenia do instancji typu FxWaterSplash
# (+0x43c, nazwa 0x1009a2b4): 0xa2 = 3, 0xb5 = 4L, 0xa0 = 0.4L, 0xa6 położenie (+0x1a4) + pokój (+0x110), gdzie
# L = |GetSpeed()| (vtable+0x54 = AfVehicle::GetSpeed 0x100204a0: +0x2f4, zero przy +0x455). Wrak też (krok pojazdu
# trwa do rozbicia). [uproszczenie] port porównuje flagę na początku następnej klatki (opóźnienie ≤ 1 klatki).
func _water_transition_splash(a: Dictionary, acn: OaAircraft) -> void:
	var iw: bool = acn.in_water
	if iw == bool(a.get("iw438", false)):
		return
	a["iw438"] = iw
	if effects:
		var l: float = acn.get_velocity().length()
		effects.water_splash(acn.global_position, 4.0 * l, 3.0, acn.get_room())

func _check_crashes() -> void:
	for uid in actors:
		var a: Dictionary = actors[uid]
		if a["node"] is OaAircraft and (a["node"] as Node3D).visible:
			_water_transition_splash(a, a["node"] as OaAircraft)
		if a["alive"] and a["node"] is OaAircraft:
			# obrażenia od zderzeń policzone w OaAircraft wzorem z oryginału (docs/FLIGHT_MODEL.md)
			var d: float = a["node"].take_crash_damage()
			if d != 0.0:   # 0x7d bez sprawdzenia znaku (Etap 277) [kod]; wartość zawsze +1 na krok [rachunek]
				damage(uid, d, 0)
			# AfVehicle::ProcessEvent (0x1001bfd3…0x1001c0ea) [kod]: odcinek od poprzedniej do nowej pozycji środka
			# przecina wielokąt świata (nie portal, materiał ≠ woda 15 i ≠ 8) → obrażenia 100000, czyli zniszczenie.
			# W oryginale tak ginie samolot, którego odpowiedź na zderzenie nie zatrzymała przed ścianą.
			var p: Vector3 = a["node"].global_position
			var acn := a["node"] as OaAircraft
			# +0x465 / +0x468 (0x1001bcac…0x1001bcc9) i flagi z odcinka A — w OaAircraft co krok (Etap 224, R70)
			# (przeskoki > 1 j. w klatce to teleporty testów i odrodzenia, nie lot)
			var mv: float = a["prev_pos"].distance_to(p) if a.has("prev_pos") else 0.0
			if mv >= 1.0:
				aircraft_room_sync(a["node"])   # teleport: pokój od nowa (Etap 37)
			if mv > 1e-4 and mv < 1.0 and time >= float(a.get("tp_grace", -1.0)):
				if OaAircraft.world_room_count() > 0 and a["node"].get_room() >= 0:
					# Etap 99: odcinek tylko z kroku z wykrywaniem zderzeń (licznik +0x414, AfEngine 0x1001bf0f) i tylko
					# ruch z tego kroku: początek kroku (0x1001baba) → pozycja po zderzeniu [kod]. Bez nowego odcinka — nic.
					var seq: int = acn.get_detect_seq()
					if seq == int(a.get("detect_seq", -1)):
						a["prev_pos"] = p
						a["prev_room"] = a["node"].get_room()
						continue
					a["detect_seq"] = seq
					var sa: Vector3 = acn.get_detect_seg_a()
					var sb: Vector3 = acn.get_detect_seg_b()
					if sa.distance_to(sb) <= 1e-6:
						a["prev_pos"] = p
						a["prev_room"] = a["node"].get_room()
						continue
					# Etap 37: PhLine pokoju (static + dynamiczne), bez portali (+0x34 = 0), dwustronnie (+0x37 = 1);
					# trafienie w obiekt-portal pomijane, woda (15) i bariera (8) ustawiają tylko flagi +0x465/+0x466
					# Pokój: odcinek liczony przed SetPosAndTracePortals, czyli w pokoju z poprzedniego kroku —
					# prototyp zmienia pokój w OaAircraft.tick, więc używa pokoju zapamiętanego w prev_room.
					var room: int = acn.get_detect_seg_room()
					var h: Dictionary = OaAircraft.trace_world(sa, sb, room, true, false)
					# Etap 95 — flagi (0x1001bdb3…0x1001be22) [kod]: woda (15) → +0x465 = trafienie od przodu, linia wody
					# +0x468 = bieżące y; bariera (8) → +0x466 („za wysoko”) = trafienie od przodu, czyli zwykłe trafienie
					# PhLine (kierunek·n ≥ 0, n w głąb bryły). Etap 99: n z danych (CcBspPoly +0x8) ma w porcie ten sam
					# zwrot (ładowanie zamienia v1↔v2 po odbiciu z) — opis z Etapu 95 („zwrot przeciwny”) był błędny,
					# reguła ruch·n > 0 zostaje. Bariery AxisMission5: n w górę (lot w górę = za wysoko), woda: n w dół.
					if h["hit"] and int(h["portal"]) < 0 and (int(h["surface"]) == 15 or int(h["surface"]) == 8):
						var front := (sb - sa).dot(h["normal"] as Vector3) > 0.0
						if int(h["surface"]) == 15:
							acn.in_water = front
							acn.water_y = p.y
						else:
							if acn.too_high != front:
								_log("za wysoko (+0x466): %s → %s" % [a["name"], front])
							acn.too_high = front
					if h["hit"] and int(h["portal"]) < 0 and int(h["surface"]) != 15 and int(h["surface"]) != 8:
						_log("przejście przez ścianę: %s (pokój %s, trójkąt %d, powierzchnia %d) odcinek %s → %s t=%.3f n=%s źródło=%d %s" % [a["name"], OaAircraft.world_room_name(room), h["index"], h["surface"], sa, sb, float(h["t"]), h["normal"], int(h["source"]), _body_desc(int(h["source"]))])
						damage(uid, 100000.0, 0)
				else:
					var q := PhysicsRayQueryParameters3D.create(a["prev_pos"], p)
					q.hit_back_faces = false
					if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
						_log("przejście przez ścianę: %s" % a["name"])
						damage(uid, 100000.0, 0)
			a["prev_pos"] = p
			a["prev_room"] = a["node"].get_room()

func _update_ai(delta: float) -> void:
	for uid in actors:
		var a: Dictionary = actors[uid]
		if a.has("lawn"):
			a["lawn"].update(delta)   # kosiarka IaLawnmower (Etap 270)
			continue
		if a.has("gai"):
			a["gai"].update(delta)   # czołgi i działa: docs/GROUND_UNITS.md
			continue
		if a.has("airai"):
			a["airai"].update(delta)   # pilot AI: docs/AIR_AI.md
			continue
		if a.has("wai"):
			a["wai"].update(delta)   # jednostki pływające: docs/WATER_UNITS.md
			continue
		if not a["alive"] or not a["ai"]:
			continue
		var tgt := _ai_target(a)
		if tgt == 0:
			continue
		var tn: Node3D = actors[tgt]["node"]
		var n: Node3D = a["node"]
		var to: Vector3 = tn.global_position - n.global_position
		var dist := to.length()
		var fwd: Vector3 = n.global_transform.basis.z.normalized()
		if n is OaAircraft:
			pass   # samoloty AI obsługuje air_ai.gd
		else:
			# jednostka naziemna: działko obraca się w stronę celu
			var flat := Vector3(to.x, 0, to.z)
			if flat.length() > 0.01:
				var want := atan2(flat.x, flat.z)
				n.rotation.y = lerp_angle(n.rotation.y, want, min(1.0, delta * 1.5))
			fwd = (n.global_transform.basis.z.normalized() + Vector3(0, to.normalized().y, 0)).normalized()
		a["fire_cd"] -= delta
		var aim := fwd.dot(to / max(dist, 0.001))
		if dist < 16.0 and aim > 0.95 and a["fire_cd"] <= 0.0 and weapons.line_clear(n.global_position, tn.global_position):
			a["fire_cd"] = 0.12 if n is OaAircraft else 1.2
			weapons.fire_bullet(uid, n.global_position + fwd * 0.3, to.normalized(), 40.0 if n is OaAircraft else 14.0, 3.0)

func _ai_target(a: Dictionary) -> int:
	if a["target"] and actors.has(a["target"]) and actors[a["target"]]["alive"]:
		return a["target"]
	if a["aggression"] <= 0:
		return 0
	# najbliższy wróg w zasięgu
	var best := 0
	var bd := 12.0
	for u in actors:
		var b: Dictionary = actors[u]
		if b["alive"] and not b["kind"] in ["interactive", "flammable"] and b["team"] != 0 and a["team"] != 0 and not _allied(a["team"], b["team"]):
			var d: float = b["node"].global_position.distance_to(a["node"].global_position)
			if d < bd:
				bd = d
				best = u
	return best

func _allied(t1: int, t2: int) -> bool:
	if dogfight:
		# Pojedynek: drużyny 1/3 (gra zespołowa) albo numer gracza + 10 (dogfight.gd) — sojusznik tylko w tej samej
		return t1 == t2
	# TEAM_USAF = 1 i TEAM_RAF = 2 to alianci, TEAM_LW = 3 to Oś (docs/AFS.md, „Otwarte”: dokładne relacje).
	return (t1 <= 2) == (t2 <= 2)

func is_enemy(uid_a: int, uid_b: int) -> bool:
	if not actors.has(uid_a) or not actors.has(uid_b):
		return true
	return not _allied(actors[uid_a]["team"], actors[uid_b]["team"])

# Etap 259 (R103): wybuch śmierci pojazdu AfVehicle — FxExplosionAnim / FxUwExplosionAnim, R = 2, v = (0, −1, 0),
# D = 0, fala; dźwięk Xplo1 ze startu efektu (2R…32R, wysokość 1.1 − 0.15R — SOUND.md) [kod]
func _vehicle_death_fx(uid: int, n: Node3D, uw: bool) -> void:
	var pos := n.global_position
	if effects:
		effects.explosion_anim(pos, 2.0, Vector3(0.0, -1.0, 0.0), uw, Vector3.UP, -1, true,
			OaAircraft.world_room_index(actor_room(uid)))
	if snd:
		snd.explosion(pos, 2.0)

# Etap 259 (R103) — ginięcie sterowca i lotniskowca [kod]. Własny ProcessEvent zdarzeń czasu 0x76–0x78 przy
# zdrowiu ≤ 0 (GroundUnit 0x1000b524…0x1000ba3b, WaterUnit 0x100041f9…0x100047e4), krok jak pojazdu (GroundUnit
# 25 ms, WaterUnit 33 ms — FLIGHT_MODEL.md „Krok czasu pojazdów”), potem AfVehicle::ProcessEvent (fizyka):
#  - zdrowie < koniec: +0x460 := 1, Kill(1), Destroy (vtable +0xdc: punktacja, znajdźka, zdarzenie „killed”);
#  - zdrowie < zamiana: model thirdperson (+0x3d0) Hide(1) (sterowiec także DisableDynamicBsp), destroyed (+0x3d8)
#    Unhide(1); macierz +0x1b0 obracana co krok o −dt·w wokół własnego wiersza 0 (Rodrigues, wiersze = osie
#    aktora — w Godocie obrót +dt·w wokół basis.x, bo odbicie Z odwraca zwrot), y (+0x1a8) −= dt·opadanie;
#    wybuchy w węzłach planu destroyed; inaczej w węzłach thirdperson;
#  - wybuchy: p = min((−0.09·zdrowie)², 1); dla i = 0…n−1: rand()%3000 ≤ p·k → węzeł „expl<i>” (GetByName z
#    porównaniem prefiksu strncmp, przeszukanie w głąb — Cc 0x1000fa80 / 0x100014d0), brak węzła kończy pętlę;
#    FxExplosionAnim zdarzeniem 0xe3 w położeniu węzła, v = 0, D = 0, bez fali, R = p (sterowiec) albo
#    (rand()·2.9e-39 + 0.45)·p (lotniskowiec; stała 0x100076e8 = 0x00200000 — składnik losowy praktycznie 0);
#    lotniskowiec: odcinek węzeł → węzeł + (0, 8, 0) trafiający wielokąt z materiałem 15 (woda nad węzłem) →
#    FxUwExplosionAnim;
#  - zdrowie −= dt (1 na sekundę).
# Etap 259: zdrowie typu +0x48 jednostek z innym niż domyślne 100 (konstruktor typu GroundUnit 0x10001585 /
# WaterUnit): AuGrafZeppelin 500 (0x1000ac67), IaSteamEngine 160 (0x100055dc), WuEnterprise 500 (0x10003ca7) [kod];
# sterowiec 500 potwierdzony w Wine (AlliedMission10, +0x98) [pomiar]. Wcześniej port dawał wszystkim 100.
const UNIT_HEALTH := {"AuGrafZeppelin": 500.0, "IaSteamEngine": 160.0, "WuEnterprise": 500.0}

const DYING := {
	"AuGrafZeppelin": {"swap": -15.0, "end": -30.0, "rot": 0.053, "sink": 0.1, "k": 45.0, "n": 10, "step": 0.025,
		"carrier": false},
	"WuEnterprise": {"swap": -25.0, "end": -40.0, "rot": 0.057, "sink": 0.3, "k": 70.0, "n": 20, "step": 0.033,
		"carrier": true},
}

func _dying_start(uid: int, from_uid: int) -> void:
	var a: Dictionary = actors[uid]
	if from_uid:
		a["last_hit_by"] = from_uid
	a["health"] = 0.0
	a["ai"] = false
	a["dying"] = {"acc": 0.0, "swapped": false}
	_log("ginie: %s (%s) od %d" % [a["name"], a["type"], int(a.get("last_hit_by", 0))])

func _update_dying(delta: float) -> void:
	for uid in actors.keys():
		var a: Dictionary = actors[uid]
		if not a.has("dying") or not a["alive"]:
			continue
		var d: Dictionary = a["dying"]
		var c: Dictionary = DYING[String(a["type"])]
		d["acc"] = float(d["acc"]) + delta
		var k := 0
		while float(d["acc"]) >= float(c["step"]) and k < 8 and a["alive"]:
			_dying_tick(uid, float(c["step"]))
			d["acc"] = float(d["acc"]) - float(c["step"])
			k += 1
		if k == 8:
			d["acc"] = 0.0

static func _find_prefix(n: Node, prefix: String) -> Node3D:
	if n is Node3D and String(n.name).begins_with(prefix):
		return n
	for ch in n.get_children():
		var f := _find_prefix(ch, prefix)
		if f:
			return f
	return null

func _dying_tick(uid: int, dt: float) -> void:
	var a: Dictionary = actors[uid]
	var c: Dictionary = DYING[String(a["type"])]
	var d: Dictionary = a["dying"]
	var n: Node3D = a["node"]
	var h: float = a["health"]
	if h < float(c["end"]):
		a["dying_end"] = true
		_kill(uid, int(a.get("last_hit_by", 0)))
		return
	var m: Node3D = a.get("model_node")
	if h < float(c["swap"]):
		if not d["swapped"]:
			d["swapped"] = true
			if m:
				m.visible = false
			var dm: Node3D = a.get("destroyed_model")
			if dm:
				dm.visible = true
			if not c["carrier"]:
				OaAircraft.set_actor_body_enabled(n, false)   # DisableDynamicBsp(1) planu thirdperson
			_log("ginie — model zniszczony: %s" % a["name"])
		var xf := n.global_transform
		var ax := xf.basis.x.normalized()
		xf.basis = Basis(ax, float(c["rot"]) * dt) * xf.basis
		xf.origin.y -= float(c["sink"]) * dt
		n.global_transform = xf
		m = a.get("destroyed_model")
	if m:
		var p := minf(0.0081 * h * h, 1.0)
		var thr := p * float(c["k"])
		var room := OaAircraft.world_room_index(actor_room(uid))
		for i in int(c["n"]):
			if float(OaRand.rand() % 3000) > thr:
				continue
			var en := _find_prefix(m, "expl%d" % i)
			if en == null:
				break
			var pos := en.global_position
			var uw := false
			var r := p
			if c["carrier"]:
				if a.has("wai") and a["wai"] != null:
					var wr: int = a["wai"]._room()
					if wr >= 0:
						var hh: Dictionary = a["wai"]._trace(pos, pos + Vector3(0.0, 8.0, 0.0), wr)
						uw = hh.get("hit", false) and int(hh.get("surface", -1)) == 15
				r = (float(OaRand.rand()) * 2.938736e-39 + 0.45) * p
			if effects:
				effects.explosion_anim(pos, r, Vector3.ZERO, uw, Vector3.ZERO, -1, false, room)
			if snd:
				snd.explosion(pos, r)
	a["health"] = h - dt

# Opóźnione działanie jako węzeł Timer misji — znika razem ze sceną i stoi w pauzie (create_timer drzewa
# odpalał po powrocie do kampanii na zwolnionych obiektach).
func _wreck_watch(uid: int, n: OaAircraft, t: float) -> void:
	if not is_instance_valid(n) or not n.visible:
		return
	var crash: bool = t > 15.0 or n.is_on_ground() or n.in_water or (t > 0.2 and n.get_last_contacts().size() > 0)
	if not crash:
		_after(0.05, func(): _wreck_watch(uid, n, t + 0.05))
		return
	if effects:
		# +0x3d = 1 — fala uderzeniowa (AirCraft 0x10003af9 / 0x10007a6d: bajt +0x3d zdarzenia 0xe3) [kod, Etap 258];
		# FxUwExplosionAnim jej nie ma (explosion_anim pomija falę przy uw)
		effects.explosion_anim(n.global_position, 1.4, Vector3(0, -1, 0), n.in_water, Vector3.ZERO, -1, true, n.get_room())
	# Etap 259: dźwięk Xplo1 ze startu FxExplosionAnim / FxUwExplosionAnim (0x10006c0c, 0x10007c25 — SOUND.md) [kod];
	# wcześniej rozbicie wraku było bez dźwięku
	if snd:
		snd.explosion(n.global_position, 1.4)
	n.visible = false
	n.simulate = false
	if snd:
		snd.actor_stop_all(uid)
	_log("rozbicie wraku: %s po %.2f s%s" % [actors[uid]["name"] if actors.has(uid) else str(uid), t,
		" (woda)" if n.in_water else ""])
	if actors.has(uid):
		_aircraft_destroy(uid)

func _after(t: float, f: Callable) -> void:
	var tm := Timer.new()
	tm.one_shot = true
	tm.wait_time = max(t, 0.001)
	add_child(tm)
	tm.timeout.connect(f)
	tm.timeout.connect(tm.queue_free)
	tm.start()

# Etap 312 [rozszerzenie]: płynny obraz przy odświeżaniu wyższym niż krok fizyki (60 Hz) — model samolotu (pierwsze
# dziecko węzła OaAircraft) rysowany w położeniu pośrednim między dwoma ostatnimi krokami fizyki
# (Engine.get_physics_interpolation_fraction), kamera też. Sam węzeł fizyki się nie zmienia, a na początku każdego kroku
# model wraca na miejsce (_vis_reset) — logika gry, broń i zderzenia widzą to samo co dotąd. Bez okna (testy,
# serwer) wyłączone; OA_NO_VIS_INTERP=1 — wyłączenie do porównań.
var _vis_on := DisplayServer.get_name() != "headless" and not OS.has_environment("OA_NO_VIS_INTERP")
var _vis := {}   # węzeł → [poprzedni, bieżący] global_transform po kroku fizyki
var _vis_moved: Array = []

class VisRecorder extends Node:
	var game
	func _physics_process(_d: float) -> void:
		game._vis_record()

func _vis_record() -> void:
	var seen := {}
	for u in actors:
		var a: Dictionary = actors[u]
		var n = a.get("node")
		if not (n is OaAircraft) or not is_instance_valid(n) or (n as Node).get_child_count() == 0:
			continue
		var cur: Transform3D = (n as Node3D).global_transform
		var v: Array = _vis.get(n, [cur, cur])
		# teleport (pojawienie, odrodzenie) — bez smużenia
		v = [cur if v[1].origin.distance_squared_to(cur.origin) > 1.0 else v[1], cur]
		_vis[n] = v
		seen[n] = true
	for k in _vis.keys():
		if not seen.has(k):
			_vis.erase(k)

func _vis_reset() -> void:
	for m in _vis_moved:
		if is_instance_valid(m[0]):
			(m[0] as Node3D).transform = m[1]
	_vis_moved.clear()

func _vis_interpolate() -> void:
	_vis_reset()
	if not _vis_on or get_tree().paused:
		return
	var f := Engine.get_physics_interpolation_fraction()
	for n in _vis:
		if not is_instance_valid(n):
			continue
		var v: Array = _vis[n]
		var model := (n as Node).get_child(0) as Node3D
		if model == null:
			continue
		var it: Transform3D = (v[0] as Transform3D).interpolate_with(v[1], f)
		var rest := model.transform
		_vis_moved.append([model, rest])
		model.transform = (n as Node3D).global_transform.affine_inverse() * it * rest

func _vis_xf(n: Node3D) -> Transform3D:
	if _vis_on and _vis.has(n):
		var v: Array = _vis[n]
		return (v[0] as Transform3D).interpolate_with(v[1], Engine.get_physics_interpolation_fraction())
	return n.global_transform

func _vis_pos(n: Node3D) -> Vector3:
	if _vis_on and _vis.has(n):
		var v: Array = _vis[n]
		return (v[0] as Transform3D).origin.lerp((v[1] as Transform3D).origin, Engine.get_physics_interpolation_fraction())
	return n.global_position

var _fps_t := 0.0
var _fps_max := 0.0
var _fps_n := 0
var _prof := [0, 0, 0, 0, 0, 0]
var _prof_n := 0

func _process(delta: float) -> void:
	if OS.has_environment("OA_FPS_LOG"):   # Etap 312: diagnostyka płynności (kl./s, najdłuższa klatka w sekundzie)
		_fps_t += delta
		_fps_n += 1
		_fps_max = maxf(_fps_max, delta)
		if _fps_t >= 1.0:
			var vrid := get_viewport().get_viewport_rid()
			RenderingServer.viewport_set_measure_render_time(vrid, true)
			print("[fps] węzły=%d sieroty=%d render_cpu=%.1f ms render_gpu=%.1f ms widoki=%d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
				Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), RenderingServer.viewport_get_measured_render_time_cpu(vrid),
				RenderingServer.viewport_get_measured_render_time_gpu(vrid), get_tree().root.find_children("*", "SubViewport", true, false).size()])
			print("[fps] t=%.1f kl./s=%d max_klatka=%.1f ms proces=%.1f ms fizyka=%.1f ms trójkąty=%d wywołania=%d obiekty=%d" % [time, _fps_n, _fps_max * 1000.0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
			_fps_t = 0.0
			_fps_n = 0
			_fps_max = 0.0
	Controls.reset_tick()
	var prof := OS.has_environment("OA_FPS_LOG")
	var t0 := Time.get_ticks_usec()
	_update_mouse_capture()
	_update_obj_lights(delta)
	var t1 := Time.get_ticks_usec()
	_update_props(delta)
	var t2 := Time.get_ticks_usec()
	_vis_interpolate()
	_update_camera(delta)
	if backdrop and camera:   # Etap 173 (R60): tło w położeniu kamery, chmury 0.05·dt (NfEngine 0x10040505…) [kod]
		OaBackdrop.update(backdrop, camera.global_position, 0.0 if get_tree().paused else delta)
	var t3 := Time.get_ticks_usec()
	_update_actor_shadows()
	var t4 := Time.get_ticks_usec()
	_update_hud()
	var t5 := Time.get_ticks_usec()
	_update_sounds(delta)
	if not _flashing.is_empty():
		_update_flashes(delta)
	if prof:
		var t6 := Time.get_ticks_usec()
		for i in 6:
			_prof[i] += [t1 - t0, t2 - t1, t3 - t2, t4 - t3, t5 - t4, t6 - t5][i]
		if _fps_n == 0:
			print("[fps] ms/kl.: światła %.1f śmigła %.1f kamera %.1f cienie %.1f hud %.1f dźwięk %.1f" % (_prof.map(func(x): return x / 1000.0 / maxf(1.0, _prof_n))))
			_prof = [0, 0, 0, 0, 0, 0]
			_prof_n = 0
		_prof_n += 1

# śmigła samolotów: obrót dt·rpm·120/(1 + 0.3·i) przy zdrowiu > 0 i przenikanie łopaty / tarcza (OaProps, Etap 94)
func _update_props(delta: float) -> void:
	if get_tree().paused:
		return
	for u in actors:
		var a: Dictionary = actors[u]
		if a.has("props") and a["node"] is OaAircraft:
			var n := a["node"] as OaAircraft
			if n.get_child_count() > 0:
				OaProps.step(n.get_child(0) as Node3D, a["props"], n.get_rpm(), delta, bool(a.get("alive", true)))
				if OS.has_environment("OA_PROPS") and (String(a["name"]) == OS.get_environment("OA_PROPS") or (OS.get_environment("OA_PROPS") == "*" and n.get_rpm() > 0.05)) and int(time * 2.0) != int((time - delta) * 2.0):
					var rp: Array = a["props"]
					print("OA_PROPS " + String(a["name"]) + " t %.1f rpm %.3f kąt %s widoczne %s" % [time, n.get_rpm(), rp[0]["ang"] if rp.size() else "—",
						[rp[0]["parts"][0]["node"].visible, rp[0]["parts"][1]["node"].visible] if rp.size() else []])

# dźwięki pojazdów z częstością oryginału (Etap 58): samolot co 4 kroki fizyki po 12 ms = 48 ms (AirCraft.type
# 0x10003626…, licznik kroków), pojazd naziemny co krok 25 ms, jednostka pływająca co krok 33 ms (0x10003ff0
# w funkcji fizyki) [kod: kroki z FLIGHT_MODEL.md „Krok czasu pojazdów”]
const SOUND_PERIOD := {"air": 0.048, "player": 0.048, "ground": 0.025, "water": 0.033}
func _update_sounds(delta := 1.0 / 60.0) -> void:
	if snd == null or get_tree().paused:
		return
	snd.listener = camera
	for u in actors:
		var a: Dictionary = actors[u]
		var per: float = SOUND_PERIOD.get("water" if a.has("wai") else String(a["kind"]), 0.0)
		if per > 0.0:
			a["snd_acc"] = float(a.get("snd_acc", per)) + delta
			if a["snd_acc"] < per:
				continue
			a["snd_acc"] = fmod(a["snd_acc"], per)
		match a["kind"]:
			"air", "player":
				if a["node"] is OaAircraft and a["node"].visible:
					snd.update_aircraft(a)
			"ground":
				if not a.get("alive", false):
					continue
				var water := String(a["type"]).begins_with("Wu")
				var gai = a.get("gai")
				# przepustnica +0x444 (GroundUnit 0x10001a5f…) — z kontrolek AI (AIControls::SetValue → GroundBody.throttle,
				# Etap 59); Etap 96: wcześniej port przyjmował 1.0 przy jeździe trasą [kod]
				var thr := 0.0
				if gai != null and gai.get("body") != null:
					thr = float(gai.body.throttle)
				elif gai != null and gai.route.size() > 0 and gai.route_i < gai.route.size():
					thr = 1.0
				if a.has("wai"):
					thr = absf(a["wai"].throttle)   # +0x444 (WaterUnit 0x10003ff0) [kod]
				if water or gai != null:
					snd.update_vehicle(a, thr, water)

# ------------------------------------------------------------------ pauza i koniec misji (Etap 54)
# Esc w locie — pauza (drzewo zatrzymane, węzeł menu działa dalej): Esc/Enter wznów, R od nowa, Q kampania.
# Po wyniku: Enter — kampania (profil zapisany w _show_result), R — powtórka. Bez kampanii (uruchomienie misji
# z wiersza poleceń) „kampania” otwiera ekran kampanii z profilem z ustawień.
var paused_menu := false
var frozen := false        # pauza bez menu („pause_toggle”, domyślnie P — Etap 88)

# polecenia jednorazowe z user.ini: „use <broń>”, „use next”, togglecamera, status, msgwin
const USE_WEAPON := {"cannon": "Cannon", "rocket": "Rocket", "bomb": "Bomb", "teslacoil": "Teslacoil",
	"particlebeam": "ParticleBeam", "missile": "Missile", "paramine": "ParaMine", "abomb": "ABomb"}
# Etap 222 (poprawka Etapu 142): kamera w AfEngine — polecenia konsoli rejestrowane w 0x1003faa4…0x1003fb29:
#   togglecamera (1), camera (2), camera_rear (3), firstperson (6), thirdperson (7), zclip_near (8); wcześniej
#   (0x1003fa4a…0x1003fa9c) silnik sam wykonuje „set camera0 "0.7 0 0.1 -0.75"”, „set camera1 "0.07 0 0.2 -0.85"”,
#   „set camera2 "0.7 0 1.8 -0.75"”, „set camera_rear "0.7 0 0.1 1.0"” — zmienne camera1 / camera2 ISTNIEJĄ
#   (Etap 142 przeoczył te wpisy) [kod].
#   „camera a b c d” (0x10042480…0x100424f1): a → +0x428 (współczynnik nadążania), (b, c, d) → +0x41c / +0x420 / +0x424
#   (przesunięcie: x, w górę, z); „camera N” (0x10042414…): tryb +0x124 = N, wykonuje „camera <camera%d>”.
#   togglecamera (0x100422c4…0x10042340): tryb + 1; jest zmienna „camera%d” → „camera %d”; nie ma → tryb −1
#   i ponownie togglecamera (→ 0).
#   camera_rear (0x10042501…0x10042566): „+camera_rear” z klawisza → „camera_rear 1” / „camera_rear 0” (Dogfighter.exe
#   0x4123b6…0x41247a); argument yes / true / 1 (0x1003d990) → „camera <camera_rear>”, inaczej „camera <tryb>” [kod].
const CAMERA_DEFAULTS := {"camera0": "0.7 0 0.1 -0.75", "camera1": "0.07 0 0.2 -0.85", "camera2": "0.7 0 1.8 -0.75",
	"camera_rear": "0.7 0 0.1 1.0"}
var camera_mode := 0
var cam_gain := 0.7
var cam_off := Vector3(0, 0.1, -0.75)   # układ gry: x, w górę, z (przód +z)
var _cam_rear_held := false

func _cam_var(n: String) -> String:
	return String(console_vars.get(n, CAMERA_DEFAULTS.get(n, "")))

func _camera_cmd(arg: String) -> void:
	var a := arg.strip_edges().split(" ", false)
	if a.size() == 1:
		camera_mode = int(a[0])
		var v := _cam_var("camera%d" % camera_mode)
		if v != "":
			_camera_cmd(v)
	elif a.size() == 4:
		cam_gain = a[0].to_float()
		cam_off = Vector3(a[1].to_float(), a[2].to_float(), a[3].to_float())
var show_status := false
var show_msgwin := false

# Konsola (Etap 267): polecenia portu dostępne z konsoli NfConsole (lista do uzupełniania Tab) [uproszczenie: tylko te,
# które port obsługuje; gra ma pełny zestaw poleceń AfEngine i Dogfighter.exe]
const CONSOLE_COMMANDS := ["use", "togglecamera", "camera", "status", "msgwin", "screenshot", "pause_toggle", "message"]

func console_command_names() -> Array:
	return CONSOLE_COMMANDS

func console_command(l: String) -> bool:
	var name := l.get_slice(" ", 0).get_slice("=", 0)
	if not name in CONSOLE_COMMANDS:
		return false
	if name == "message":
		console_message(l.substr(7).strip_edges().trim_prefix("\"").trim_suffix("\""))
	else:
		_command(l)
	return true

func _command(cmd: String) -> void:
	if cmd.begins_with("use "):
		var w := cmd.substr(4).strip_edges().to_lower()
		if player_uid:
			weapons.select(player_uid, "next" if w == "next" else USE_WEAPON.get(w, w))
	elif cmd == "togglecamera":
		var m := camera_mode + 1 if _cam_var("camera%d" % (camera_mode + 1)) != "" else 0
		_camera_cmd(str(m))
	elif cmd.begins_with("camera "):
		_camera_cmd(cmd.substr(7))
	elif cmd == "status":
		# Dogfighter.exe 0x4131e7 (polecenie 7) [kod]: w misji „keyboard_reset”, w grze sieciowej okno statusu trybu
		# (vtable+0x18 Dogfight.mode), w kampanii okno ImInfo „Mission info” (0x406e20) z „pause” — Etap 255:
		# scripts/gui_info.gd (wcześniej tekst celów)
		if dogfight:
			show_status = not show_status
		elif info_win and not info_win.visible and result == "" and not paused_menu:
			Controls.keyboard_reset()   # Etap 273 (R117): „keyboard_reset” przed oknem (0x4131fa) [kod]
			info_win.open()
			_log("okno ImInfo: otwarte (czas misji %.2f)" % time)
			_update_hud()
	elif cmd == "msgwin":
		# polecenie 8 (0x413186) [kod]: tylko w grze sieciowej (IsMultiplayerGame) — okno wiadomości ImMpMessage
		# (0x407af0) i ForceActiveWindow; w kampanii nic (Etap 254). Etap 261 (R100): scripts/gui_mp_message.gd
		if dogfight and mp_msg and not mp_msg.visible and not paused_menu and result == "":
			mp_msg.open()
			_log("okno ImMpMessage: otwarte")
	elif cmd == "screenshot":            # domyślnie F12 (controls_default 0x4125d0) [kod]
		OaDisplay.screenshot(get_tree())
	elif cmd == "pause_toggle" and result == "" and not paused_menu:
		# polecenie AfEngine 0x24 (0x10044562): NfMission::Pause bez menu, w konsoli „Game paused.” (0x100488c0) [kod]
		frozen = not frozen   # zatrzymanie przez NfMission::Pause — zwalnianie czasu (Etap 256, _pause_tick)
		_log("Game paused." if frozen else "Game resumed.")
		OaConsole.output(("Game paused." if frozen else "Game resumed.") + "\n")

func _menu_event(e: InputEvent) -> void:
	# okno ImInfo (Etap 255): klawisze do okna (Input 0x407150 — Esc / Enter zamyka, Tab — następna zakładka) [kod]
	if info_win and info_win.visible:
		if e is InputEventKey:
			info_win.key(e)
		return
	if e is InputEventMouseMotion and Controls.mouse_flight and not paused_menu:
		Controls.add_mouse_motion(e.relative)
		return
	# Etap 223: przycisk joysticka przy wierszu czekającym na klawisz w oknie Opcje nad grą (0x40d4a7) [kod]
	if e is InputEventJoypadButton and e.pressed and paused_menu and pause_win and pause_win.opt:
		if pause_win.opt.joy(e.button_index):
			pause_win.queue_redraw()
		return
	if (e is InputEventJoypadButton or e is InputEventMouseButton) and e.pressed and not paused_menu and result == "":
		var c := Controls.command_for_event(e)
		if c != "" and not c.begins_with("+"):
			_command(c)
		return
	# Etap 227: puszczenie Esc liczy się w menu w grze (licznik +0x98, ImStandard 0x405760) [kod]
	if e is InputEventKey and not e.pressed and e.keycode == KEY_ESCAPE and paused_menu and pause_win and not pause_win.opt:
		pause_win.esc_event()
		return
	if e is InputEventKey and e.pressed and not e.echo:
		if not paused_menu and result == "" and e.keycode != KEY_ESCAPE:
			var c := Controls.command_for_event(e)
			if c != "" and not c.begins_with("+"):
				_command(c)
				return
		_menu_key(e.keycode)

func _menu_key(k: int) -> void:
	if k == KEY_H and not paused_menu:
		_toggle_help()
		return
	if result != "":
		match k:
			KEY_ENTER, KEY_KP_ENTER: _end_choice(0)
			KEY_ESCAPE: _end_choice(1)
			KEY_R: _restart()
		return
	if not paused_menu:
		if k == KEY_ESCAPE:
			_set_paused(true)
		return
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	pause_win.key(ev)

# przyciski okna końca misji: 0 — kontynuacja kampanii (sukces) / powtórka (porażka), 1 — menu główne
func _end_choice(i: int) -> void:
	if i == 0 and not result.contains("SUKCES"):
		_restart()
	elif i == 0:
		_to_campaign()
	else:
		_to_campaign("main")

func _set_paused(on: bool) -> void:
	oa_dub.pause_voice(on)
	paused_menu = on
	frozen = false
	if on:
		Controls.keyboard_reset()   # Etap 273 (R117): Esc — „keyboard_reset”, potem „menu” (0x411d4c) [kod]
	if on and pause_win:
		pause_win.open()
	if not on:
		get_tree().paused = false   # dalej czas przyspiesza w _pause_tick (Etap 256)
	elif dogfight:
		get_tree().paused = true
	_log("pauza: %s (czas misji %.2f)" % ["tak" if on else "nie", time])
	_update_hud()

func _restart() -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()

func _to_campaign(screen := "missel") -> void:
	get_tree().paused = false
	Engine.time_scale = 1.0
	if Engine.has_meta("oa_args"):
		Engine.remove_meta("oa_args")
	if result != "":
		var sc := mission_score()
		Engine.set_meta("oa_last_result", "Ostatnia misja: %s — %s, wynik %d" % [mission_name, result, sc["total"]])
	# powrót do ekranu, z którego wystartowano misję (frontend — wybór misji; tekstowa kampania testów)
	var back := String(Engine.get_meta("oa_return_scene", "res://scenes/frontend.tscn"))
	if back.ends_with("frontend.tscn"):
		Engine.set_meta("oa_frontend_screen", screen)
		# ostatnia misja kampanii: „set threadend 1|3” → zamiast menu / odprawy napisy (0x406c96, 0x406d27) [kod]
		var te := int(String(console_vars.get("threadend", "0")))
		if result != "" and te != 0 and not single_mission:
			Engine.set_meta("oa_credits", te)
	get_tree().change_scene_to_file(back)

func _update_camera(delta: float) -> void:
	# tryb testowy (Etap 57): OA_CAM_ACTOR=<nazwa aktora> — kamera z góry i z boku na wskazanego aktora
	if OS.has_environment("OA_CAM_POS") and OS.has_environment("OA_CAM_LOOK"):
		var cp := OS.get_environment("OA_CAM_POS").split_floats(",")
		var cl := OS.get_environment("OA_CAM_LOOK").split_floats(",")
		camera.global_position = Vector3(cp[0], cp[1], cp[2])
		camera.look_at(Vector3(cl[0], cl[1], cl[2]), Vector3.UP)
		return
	var ca := OS.get_environment("OA_CAM_ACTOR").to_lower()
	var cuid: int = player_uid if ca == "gracz" else int(by_name.get(ca, 0))   # „gracz” — maszyna gracza (Etap 311)
	if ca != "" and cuid and actors.has(cuid):
		var tn: Node3D = actors[cuid]["node"]
		var off := Vector3(1.6, 1.1, 1.6) * float(OS.get_environment("OA_CAM_DIST")) if OS.has_environment("OA_CAM_DIST") else Vector3(1.6, 1.1, 1.6)
		camera.global_position = tn.global_position + off
		camera.look_at(tn.global_position, Vector3.UP)
		return
	if not player_uid:
		if level_root and start_positions.size() > 0:
			var p := OaMission.game_position(start_positions[0][1])
			camera.global_position = p + Vector3(0, 1.5, 2.5)
			camera.look_at(p)
		return
	if _orbit_active:
		return   # Etap 256: kamera pauzy (NfMission::RefreshCameraFx) — _pause_tick
	var n: Node3D = actors[player_uid]["node"]
	var b := _vis_xf(n).basis.orthonormalized()
	var rear := Controls.held("+camera_rear") or OS.get_environment("OA_CAM_REAR") == "1"   # test Etapu 222
	if rear != _cam_rear_held:   # zbocze klawisza → „camera_rear 1/0” (patrz _camera_cmd) [kod]
		_cam_rear_held = rear
		if rear:
			_camera_cmd(_cam_var("camera_rear"))
		else:
			_camera_cmd(str(camera_mode))
	# Etap 142: kamera zza pojazdu AfVehicle (AfEngine 0x1001c469…0x1001c7ea, w każdym kroku pojazdu = 12 ms) [kod]:
	#   O = R·(+0x41c, 0, +0x424) + (0, +0x420, 0) — przesunięcie w układzie pojazdu, w górę w świecie; konstruktor
	#   AfVehicle (0x1001aaef…0x1001ab1f): (0, 0.1, −0.75) — 0.75 j. za pojazdem, 0.1 wyżej;
	#   w = położenie + O − kamera; gdy |w|² < |O|²: w ·= (|w| + 0.001)·0.99 (stałe 0x1007dc60 / 0x1007dc5c);
	#   kamera += w · 0.7 (+0x428) · współczynnik osi (+0x42c…+0x434; AirCraft.type 0x10003dcf…: dla żywego samolotu
	#   rośnie o 0.25/s do 1, zwykle 1);
	#   potem PhLine od pojazdu (+0x1a4) do kamery (statyczne i dynamiczne BSP, portale): przy trafieniu kamera =
	#   pojazd + (kamera − pojazd)·t (0x1001cea2…0x1001cf99); obrót kamery z kierunku na pojazd (CcAxisRot::FromDirection,
	#   0x1001d016) — bez przechyłu.
	var pos := _vis_pos(n)
	# przód samolotu w porcie = +b.z (oś z gry po odbiciu); znak x — Etap 234 [rachunek z odbicia osi z portu]: węzeł ma obrót
	# o π (Etap 156), B = (M·R·M)·Ry(π) → B·x̂ = −prawo gry, więc +x gry = −b.x; przesunięcia x w grze są zerowe
	var o := b.z * cam_off.z - b.x * cam_off.x + Vector3(0, cam_off.y, 0)
	var l2 := o.length_squared()
	if not _cam_init or time <= 0.2:
		_cam_pos = pos + o
		_cam_prev = _cam_pos
		_cam_init = true
		_cam_acc = 0.0
	else:
		_cam_acc += delta
		while _cam_acc >= 0.012:
			_cam_acc -= 0.012
			_cam_prev = _cam_pos
			var w := pos + o - _cam_pos
			var w2 := w.length_squared()
			if w2 < l2:
				w *= (sqrt(w2) + 0.001) * 0.99
			_cam_pos += w * cam_gain
	var cam := _cam_pos
	if _vis_on:   # Etap 312: obraz między krokami kamery 12 ms (płynność przy wysokim odświeżaniu)
		cam = _cam_prev.lerp(_cam_pos, clampf(_cam_acc / 0.012, 0.0, 1.0))
	if OaAircraft.world_room_count() > 0 and n is OaAircraft:
		var h: Dictionary = OaAircraft.trace_line_flags(pos, cam, (n as OaAircraft).get_room(), n, true, true, true, false)
		if bool(h.get("hit", false)):
			cam = pos + (cam - pos) * float(h["t"])
			_cam_pos = cam   # wynik zapisany jako położenie kamery (0x1001cf7d)
	camera.global_position = cam
	if not cam.is_equal_approx(pos):
		camera.look_at(pos, Vector3.UP)

var _cam_pos := Vector3()
var _cam_prev := Vector3()
var _cam_acc := 0.0
var _cam_init := false

# Etap 256 (R102) — pauza z kodu NfMission::RefreshCameraFx (AfEngine 0x1002c190, krok co 9 ms czasu rzeczywistego):
# - pauza (+0x508; NfMission::Pause 0x1002d1a0 — nie w grze sieciowej): czas zwalnia: +0x504 −= 0.02 na krok do 0,
#   „time_scale %f”; po wznowieniu przyspiesza +0.01 na krok do 1 (0.45 s / 0.9 s);
# - w pauzie kamera odczepiona od pojazdu (SetThirdPerson 0x1001fe70) krąży wokół niego: przesunięcie +0x4e8
#   (start (0, 0.1, −2.0), 0x1002a7ca…, nie zerowane między pauzami) obracane wokół osi „góra” o 0.009 rad na krok,
#   O = x·prawo + z·przód pojazdu + (0, y, 0); d = pojazd + O − kamera; gdy |d|² < |O|²: d ·= (|d| + 0.001)·0.99;
#   kamera += znak(d)·0.03·f·d² w każdej osi (f = +0x4f8…+0x500, +0.00025 na krok do 1), położenie z przejściem
#   przez portale (bez kolizji — kamera wchodzi w ściany, w Wine widok z wnętrza hangaru) [kod + pomiar];
# - kamera patrzy na pojazd (zrzuty z Wine co 0.5–2 s w menu Esc: samolot zawsze na środku) [pomiar — kod obrotu
#   kamery poza tą funkcją, nieodczytany]; po wznowieniu SetCamera (0x1001ff70) — kamera pojazdu rusza z miejsca orbity.
# Etap 275 (R116) [kod]: NfMission::ProcessEvent, zdarzenie 5 przy pauzie (+0x508; AfEngine 0x1002b341…0x1002b6b5) —
# kamera (+0x94) jako PhSphere r = 0.4 z CcConstraint (OaAircraft.pause_camera_push): statyczne i dynamiczne BSP bez
# własnego ciała pojazdu, wielokąty z typem +0x5c = 0 albo 8 pomijane (stąd w Wine kamera wchodziła do hangaru);
# f −= |Δ| w każdej osi (do 0); potem kamera patrzy na pojazd (CcAxisRot::FromDirection). Pokój kamery: w porcie
# kamera nie ma pokoju — liczony co klatkę z pokoju pojazdu przez portale na odcinku pojazd → kamera (w kodzie
# SetPosAndTracePortals + poprawka PhLine kamera → pojazd, 0x1002b5c0…; wynik ten sam przy ciągłym ruchu kamery). Kierunek obrotu
# z porównania kolejności widoków z Wine (AlliedMission1: drzwi → komoda → wnętrze hangaru) [pomiar].
var _ts := 1.0
var _ts_acc := 0.0
var _orbit_off := Vector3(0, 0.1, -2.0)   # w osiach gry: x — prawo, y — góra, z — przód
var _orbit_f := Vector3.ONE
var _orbit_active := false

# Etap 281 (E4) [rozszerzenie]: lot myszą — kursor przechwycony w locie (ruch względny bez krawędzi ekranu),
# zwolniony w menu, oknach, konsoli i po wyniku misji
func _mouse_capture_wanted() -> bool:
	if not (Controls.mouse_flight and Controls.mouse_capture) or paused_menu or result != "":
		return false
	if (info_win != null and info_win.visible) or (OaConsole.instance != null and OaConsole.instance.active):
		return false
	if dogfight != null and dogfight.get("settings") != null and (dogfight.settings as Control).visible:
		return false   # Etap 309: okno wyboru maszyny pojedynku — kursor widoczny
	return DisplayServer.get_name() != "headless"

func _update_mouse_capture() -> void:
	var m := Input.MOUSE_MODE_CAPTURED if _mouse_capture_wanted() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != m:
		Input.mouse_mode = m
		if OS.has_environment("OA_E281_LOG"):   # diagnostyka Etapu 281
			print("[e281] t=%.2f kursor %s" % [time, "przechwycony" if m == Input.MOUSE_MODE_CAPTURED else "widoczny"])

func _exit_tree() -> void:
	OaExtAircraft.free_proxies()   # Etap 311: bryły zderzeń maszyn Rozszerzonej (sceny poza drzewem)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# Etap 281: przyciski pada jako klawisze menu (scripts/display.gd) — tylko w menu / oknach, nie w locie
func pad_menu_active() -> bool:
	if pause_win and pause_win.opt and bool(pause_win.opt.get("wait_key")):
		return false
	return paused_menu or result != "" or (info_win != null and info_win.visible)

func _want_pause() -> bool:
	return dogfight == null and (paused_menu or frozen or (info_win != null and info_win.visible))

func _pause_tick(real_dt: float) -> void:
	if dogfight != null:
		return
	_ts_acc += real_dt
	var want := _want_pause()
	while _ts_acc >= 0.009:
		_ts_acc -= 0.009
		if want:
			_ts = maxf(0.0, _ts - 0.02)
			_orbit_step()
		else:
			_ts = minf(1.0, _ts + 0.01)
	_orbit_active = want and player_uid != 0 and actors.has(player_uid)
	if _orbit_active:
		_pause_cam_push()
	if Engine.time_scale != _ts:
		Engine.time_scale = _ts
	var frz := want and _ts <= 0.0
	if get_tree().paused != frz:
		get_tree().paused = frz

func _pause_cam_push() -> void:
	var n: Node3D = actors[player_uid]["node"]
	if camera == null or OaAircraft.world_room_count() <= 0 or not (n is OaAircraft):
		return
	var pos := n.global_position
	var cr := OaAircraft.world_trace_portals(pos, _cam_pos, (n as OaAircraft).get_room())
	if cr < 0:
		return
	var r: Dictionary = OaAircraft.pause_camera_push(_cam_pos, cr, n)
	var np: Vector3 = r["pos"]
	var dd := (np - _cam_pos).abs()
	_orbit_f = Vector3(maxf(0.0, _orbit_f.x - dd.x), maxf(0.0, _orbit_f.y - dd.y), maxf(0.0, _orbit_f.z - dd.z))
	if OS.has_environment("OA_E275_LOG") and dd.length_squared() > 0.0:   # test R116: wypchnięcie kamery pauzy
		print("E275 push room=%d d=%s f=%s" % [cr, str(np - _cam_pos), str(_orbit_f)])
	_cam_pos = np
	camera.global_position = _cam_pos
	if not _cam_pos.is_equal_approx(pos):
		camera.look_at(pos, Vector3.UP)

func _orbit_step() -> void:
	if not player_uid or not actors.has(player_uid) or camera == null:
		return
	var n: Node3D = actors[player_uid]["node"]
	var c := cos(0.009)
	var sn := sin(0.009)
	_orbit_off = Vector3(_orbit_off.x * c - _orbit_off.z * sn, _orbit_off.y, _orbit_off.x * sn + _orbit_off.z * c)
	var b := n.global_transform.basis.orthonormalized()
	var pos := n.global_position
	var o := b.z * _orbit_off.z - b.x * _orbit_off.x + Vector3(0, _orbit_off.y, 0)
	var d := pos + o - _cam_pos
	var d2 := d.length_squared()
	if d2 < _orbit_off.length_squared():
		d *= (sqrt(d2) + 0.001) * 0.99
	_cam_pos += Vector3(signf(d.x) * _orbit_f.x * d.x * d.x, signf(d.y) * _orbit_f.y * d.y * d.y,
		signf(d.z) * _orbit_f.z * d.z * d.z) * 0.03
	_orbit_f = (_orbit_f + Vector3.ONE * 0.00025).clamp(Vector3.ZERO, Vector3.ONE)
	camera.global_position = _cam_pos
	if not _cam_pos.is_equal_approx(pos):
		camera.look_at(pos, Vector3.UP)

# Etap 144: cień pojazdu (R56) — CcProjector z teksturą typu „<typ>shadow” (konstruktor AfVehicle 0x1001ab7f…0x1001ac14:
# kolor (1, 1, 1), SetPartial, tekstura z grupy tekstur typu — „%sshadow” 0x1001a344, AddToRoom → +0x3c0) [kod].
# W każdym kroku pojazdu (0x1001d067…0x1001db4e), gdy włączone `option_actorshadows` (+0x134 NfMain) i pojazd nie
# jest w wodzie (+0x465):
#   D = Σ po światłach pokoju pojazdu (włączonych, |d| < zasięg) d·(zasięg − |d|)/|d|, d = pojazd − światło;
#   bez świateł — rzutnik wyłączony; D = 4·D/|D|; PhLine od pojazdu do pojazd + D (0x1007c238) — bez trafienia
#   wyłączony; przy trafieniu: osie FromDirection(D), obrót wokół D o atan2(…) + π tak, by tekstura szła za kursem
#   pojazdu (0x1001d5c4…0x1001d7xx), półwymiary sx / sy = rzut półwymiarów OBB pojazdu (+0x340…+0x348) na osie X / Y
#   rzutnika (0x1001d95f…0x1001dab3), początek = pojazd − Z·max(sx, sy), głębokość = 4·t + 0.5 + max(sx, sy).
# Port: nos pojazdu rzutowany na płaszczyznę ⟂ D = góra tekstury (v = 0) — orientacja sylwetki zgodna ze zrzutem z gry
# (AlliedMission1, `work/pomiary/etap144/cien_porownanie.png`) [pomiar Etapu 144]. Etap 271 (R110) [kod + rachunek]:
# AfVehicle::ProcessEvent 0x1001d35e…0x1001d959 — osie X0, Y0 z FromDirection(D), oś Z pojazdu (wiersz 2 macierzy +0x168)
# w układzie rzutnika (·Pᵀ, 0x10016d90), θ = atan2(f·X0, f·Y0) + π (fpatan 0x1001d62d), obrót X0, Y0 wokół D o −θ (Rodrigues
# v∥ + v⊥cosθ − (D × v)sinθ), FromMatrixRot — przy X0 × Y0 = D (OaProjector.axes_from_direction) daje Y = −f⊥/|f⊥|, czyli
# wzór portu. Pokój rzutnika = pokój pojazdu: SetRoom(GetRoom(węzeł pojazdu)) co krok (0x1001d321…0x1001d32e) [kod] —
# dawna uwaga „[uproszczenie: pokój rzutu = pokój pojazdu]” nieaktualna. Natężenie 1 (pomiar Etapu 151) i aktorzy
# niemalowani — rzutnik pokoju maluje tylko obiekty zamrożone przez FreezeAll (Etap 247, OQ 71) [kod]
# Etap 145: wszystkie pojazdy AfVehicle — samoloty, pojazdy naziemne (GroundBody.half) i okręty poza wodą.
var _shadow_nodes := {}
var _shadow_tex := {}

func _shadow_tex_path(type: String) -> String:
	if _shadow_tex.has(type):
		return _shadow_tex[type]
	var res := ""
	if OaUi.game_dir != "":
		# nazwa „%sshadow” (0x1001a344); pliki pojazdów naziemnych i sterowców mają „Shadow” — wyszukiwanie w archiwum
		# bez rozróżniania wielkości liter (UdsPack) [pomiar: GuTiger\textures\GuTigerShadow.gti]
		var cands := ["Graphics/Models/%s/Textures/%sshadow" % [type, type]]
		if type.begins_with("Au"):   # AuB17 / AuJunker86: plik „AcB17shadow” / „AcJunker86shadow” w katalogu Au*
			cands.append("Graphics/Models/%s/Textures/Ac%sshadow" % [type, type.substr(2)])
		for c in cands:
			if not OaUi.read(c + ".gti").is_empty():
				res = c
				break
	_shadow_tex[type] = res
	return res

func _update_actor_shadows() -> void:
	if OS.has_environment("OA_R75") and not _r75_done and time > 1.0:
		_r75_done = true
		_r75_diag()
	if effects == null or room_geo.is_empty() or OaAircraft.world_room_count() == 0:
		return
	# bez okna (testy headless) cienia nie widać — pomijane [projekt własny: wydajność, bez wpływu na rozgrywkę]
	var on := Controls.get_var("option_actorshadows", "true").to_lower() == "true" \
		and DisplayServer.get_name() != "headless"
	var keep := {}
	for u in actors:
		var a: Dictionary = actors[u]
		if not on or not a["alive"] or not is_instance_valid(a["node"]):
			continue
		# wydajność [projekt własny]: nakładki z poprzedniej klatki zostają, gdy pojazd, jego pokój i stan widoczności
		# poziomu się nie zmieniły; pojazd daleko poza kadrem (kula 4.5 j. — zasięg PhLine 4 + bryła) — bez cienia
		var nn: Node3D = a["node"]
		if camera and not camera.is_position_in_frustum(nn.global_position):
			var vis := false
			for pl in camera.get_frustum():
				vis = true
				if (pl as Plane).distance_to(nn.global_position) > 4.5:
					vis = false
					break
			if not vis:
				continue
		var rk := actor_room(u)
		var key := [nn.global_transform, rk, _shadow_vis_key(rk)]
		if _shadow_key.has(u) and _shadow_key[u] == key and _shadow_nodes.has(u):
			keep[u] = _shadow_nodes[u]
			continue
		_shadow_key[u] = key
		if _shadow_nodes.has(u):
			for mi in _shadow_nodes[u]:
				if is_instance_valid(mi):
					mi.queue_free()
			_shadow_nodes.erase(u)
		keep[u] = []
		_update_actor_shadow(u, a)
		if _shadow_nodes.has(u):
			keep[u] = _shadow_nodes[u]
	for u in _shadow_nodes.keys():
		if not keep.has(u):
			for mi in _shadow_nodes[u]:
				if is_instance_valid(mi):
					mi.queue_free()
			_shadow_key.erase(u)
	_shadow_nodes = keep
	for u in _sil.keys():   # Etap 282: widoki sylwetek tylko dla pojazdów z cieniem
		if not on or not OaDisplay.silhouette_shadow or not keep.has(u) or (keep[u] as Array).is_empty():
			_sil_free(u)

var _shadow_key := {}

# Etap 282 (E5) [rozszerzenie]: cień pojazdu z sylwetki modelu. Rzutnik pokoju z kodu AfVehicle (kierunek z sumy świateł,
# osie, półwymiary, głębokość — Etap 144) zostaje; zamiast stałej tekstury `<typ>shadow` (64×64, sylwetka z góry obracana
# tylko za kursem) tekstura z SubViewport: kamera ortogonalna wzdłuż osi Z rzutnika, obszar ±sx × ±sy, widzi tylko
# siatki pojazdów (warstwa SIL_LAYER) — cień przechyla się z samolotem. Kolor czarny, krycie z alfy obrazu.
const SIL_LAYER := 1 << 19
var _sil := {}

func _silhouette(u, n: Node3D, pos: Vector3, xax: Vector3, yax: Vector3, zax: Vector3, sx: float, sy: float, m: float) -> ShaderMaterial:
	var s: Dictionary = _sil.get(u, {})
	if s.is_empty():
		var vp := SubViewport.new()
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		vp.size = Vector2i(128, 128)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.cull_mask = SIL_LAYER
		var ce := Environment.new()
		ce.background_mode = Environment.BG_CLEAR_COLOR
		cam.environment = ce
		vp.add_child(cam)
		add_child(vp)
		cam.current = true
		for vi in n.find_children("*", "VisualInstance3D", true, false):
			(vi as VisualInstance3D).layers |= SIL_LAYER
		var mat := OaProjector.layer_material(vp.get_texture(), "cull_disabled", false, true)
		mat.render_priority = OaProjector.PRI_ROOM_PROJ
		s = {"vp": vp, "cam": cam, "mat": mat}
		_sil[u] = s
	var vp2: SubViewport = s["vp"]
	var cam2: Camera3D = s["cam"]
	vp2.size = Vector2i(clampi(roundi(128.0 * sx / maxf(sy, 1e-4)), 16, 256), 128)
	cam2.size = 2.0 * sy
	cam2.near = 0.01
	cam2.far = 2.0 * m + 0.2
	cam2.global_transform = Transform3D(Basis(xax, yax, -zax), pos - zax * (m + 0.1))
	return s["mat"]

func _sil_apply(nodes: Array, mat: ShaderMaterial) -> void:
	for mi in nodes:
		if mi is GeometryInstance3D:
			var g := mi as GeometryInstance3D
			var tv = g.get_instance_shader_parameter("tint")
			var a := (tv as Color).a if tv is Color else 1.0
			g.material_override = mat
			g.set_instance_shader_parameter("tint", Color(0, 0, 0, a))

func _sil_free(u) -> void:
	var s: Dictionary = _sil.get(u, {})
	if s.has("vp") and is_instance_valid(s["vp"]):
		(s["vp"] as Node).queue_free()
	_sil.erase(u)
var _r75_done := false

# Etap 247 (R75): diagnostyka — siatki poziomu (poza domem), które CcWorld::FreezeAll zamroziłby (brak przodka z danymi
# INS3: vtable+0x44 / +0x160 / +0x15c ≠ 0 — CcRoom::Freeze, OQ 71), a port pomija przy rzutniku pokoju (węzeł aktora),
# i odwrotnie [diagnostyka]
func _r75_diag() -> void:
	var house := level_root.get_node_or_null("House") if level_root else null
	var bodies := []
	for au in actors:
		if is_instance_valid(actors[au]["node"]):
			bodies.append(actors[au]["node"])
	var frozen_skip := {}
	var thawed_paint := {}
	var n_ok := 0
	for mi in level_root.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).mesh == null or (house and house.is_ancestor_of(mi)):
			continue
		var own := false
		for bn in bodies:
			if bn == mi or (bn as Node).is_ancestor_of(mi):
				own = true
				break
		var ins3 := false
		var p: Node = mi
		while p and p != level_root:
			var ex = p.get_meta("extras") if p.has_meta("extras") else null
			# dane Ia także dla obiektów OBJE z Game\Objects\Dynamic\Ia* — te same pola co SetUniqueName (Etap 246)
			if (ex is Dictionary and String(ex.get("ins3_class", "")) != "") or String(p.get_meta("object", "")).to_lower().contains("\\dynamic\\ia"):
				ins3 = true
				break
			p = p.get_parent()
		var key := String(mi.get_parent().name) + "/" + String(mi.name)
		var painted := not own and not _has_ia_data_ancestor(mi)   # jak _room_obj_geo
		if not painted and not ins3:
			frozen_skip[key] = true
		elif ins3 and painted:
			thawed_paint[key] = true
		else:
			n_ok += 1
	var nb := {}
	for au in actors:
		var aa: Dictionary = actors[au]
		if aa["alive"] and aa["kind"] != "interactive" and not aa.get("bsp_body", false):
			var kk := "%s/%s" % [aa["kind"], aa["type"]]
			nb[kk] = int(nb.get(kk, 0)) + 1
	_log("R75/kule: aktorzy bez bryły BSP %s" % [nb])
	_log("R75: zgodne %d, zamrożone a pomijane %d %s, niezamrożone a malowane %d %s" % [n_ok, frozen_skip.size(),
		frozen_skip.keys().slice(0, 8), thawed_paint.size(), thawed_paint.keys().slice(0, 8)])

# stan widoczności siatek obiektów pokoju (LOD przełączany kamerą) — zmiana wymusza ponowne malowanie
func _shadow_vis_key(room: String) -> PackedByteArray:
	var k := PackedByteArray()
	for it in _obj_geo.get(room, []):
		k.append(1 if is_instance_valid(it[0]) and (it[0] as MeshInstance3D).is_visible_in_tree() else 0)
	return k

func _update_actor_shadow(u, a: Dictionary) -> void:
	if true:
		# pojazd AfVehicle: samolot (OaAircraft), pojazd naziemny (GroundBody), okręt (WaterUnit); półwymiary +0x340 —
		# samolot z typu (0x10001edb…), pozostałe = półwymiary bryły modelu (vtable+0x38 modelu → +0x340 → +0x328,
		# AfVehicle 0x1001b5aa…0x1001b5e3) [kod]
		var n: Node3D = a["node"]
		var room := -1
		var e := Vector3()
		if n is OaAircraft:
			room = (n as OaAircraft).get_room()
			e = (n as OaAircraft).get_box_half()
		elif a.has("gai") and a["gai"] != null and a["gai"].body != null:
			room = a["gai"].body._room()
			e = a["gai"].body.half
		elif a.has("wai") and a["wai"] != null:
			if a["wai"].in_water:   # +0x465 — w wodzie bez cienia [kod]
				return
			room = a["wai"]._room()
			e = a["wai"].cls["half"]
		else:
			return
		var tex := _shadow_tex_path(String(a["type"]))
		if tex == "" or room < 0:
			return
		var pos := n.global_position
		var dsum := Vector3()
		var any := false
		for lt in room_lights_all.get(OaAircraft.world_room_name(room), []):
			var d: Vector3 = pos - (lt["pos"] as Vector3)
			var dl := d.length()
			if dl < float(lt["range"]) and dl > 1e-6:
				dsum += d * (float(lt["range"]) - dl) / dl
				any = true
		# światła efektów dodane do pokoju (CcLight::AddToRoom) też są na liście GetNextLight — np. FxPersistentLight
		# świateł pasa baz: zasięg 0.5 (AfFX 0x1000ac50 „start”) [kod]
		var rn := OaAircraft.world_room_name(room)
		for fx in effects.effects:
			if String(fx.get("kind", "")) != "plight" or String(fx.get("room", "")) != rn:
				continue
			var d2: Vector3 = pos - (fx["pos"] as Vector3)
			var dl2 := d2.length()
			if dl2 < 0.5 and dl2 > 1e-6:
				dsum += d2 * (0.5 - dl2) / dl2
				any = true
		if not any or dsum.length_squared() < 1e-12:
			return
		var dvec := dsum.normalized() * 4.0
		var h: Dictionary = OaAircraft.trace_line_flags(pos, pos + dvec, room, n, true, true, true, false)
		if not bool(h.get("hit", false)):
			return
		var t := float(h["t"])
		var zax := dvec.normalized()
		var b := n.global_transform.basis.orthonormalized()
		# nos pojazdu w osiach portu: samolot i okręt +z węzła, pojazd naziemny −z (GroundBody: fwd = −r.z)
		var nose := -b.z if (a.has("gai") and a["gai"] != null and not (n is OaAircraft)) else b.z
		var fwd := nose - zax * nose.dot(zax)
		if fwd.length_squared() < 1e-8:
			fwd = b.x - zax * b.x.dot(zax)
		var yax := -fwd.normalized()            # nos samolotu = góra tekstury (v = 0)
		var xax := zax.cross(yax).normalized()  # skrętność jak OaProjector.axes_from_direction (X = Z × Y w Godocie)
		var sx := absf(xax.dot(b.x)) * e.x + absf(xax.dot(b.y)) * e.y + absf(xax.dot(b.z)) * e.z
		var sy := absf(yax.dot(b.x)) * e.x + absf(yax.dot(b.y)) * e.y + absf(yax.dot(b.z)) * e.z
		var m := maxf(sx, sy)
		var origin := pos - zax * m
		var depth := 4.0 * t + 0.5 + m
		var nodes: Array = effects._proj_nodes(pos, origin, [xax, yax, zax], sx, sy, depth, {}, tex, room, true)
		var sil: ShaderMaterial = null
		if OaDisplay.silhouette_shadow:   # Etap 282 (E5): cień z sylwetki modelu [rozszerzenie]
			sil = _silhouette(u, n, pos, xax, yax, zax, sx, sy, m)
			_sil_apply(nodes, sil)
		# obiekty poziomu w pokoju (pas startowy bazy, meble) — rzutnik maluje też obiekty pokoju: obiekty zamrożone
		# pokoju (FreezeAll, Etap 247) z trójkątów ich siatek; samoloty i pojazdy nie są zamrożone, więc niemalowane [kod]
		var og := _room_obj_geo(OaAircraft.world_room_name(room))
		if not (og["tris"] as PackedVector3Array).is_empty():
			var res := OaProjector.paint(og["tris"], og["surface"], og["portal"], origin, [xax, yax, zax], sx, sy, depth, {}, tex)
			for tx in res:
				var mi := MeshInstance3D.new()
				mi.top_level = true
				mi.mesh = OaProjector.mesh(res[tx])
				mi.material_override = effects._proj_mat(tx, true)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				effects.add_child(mi)
				mi.global_transform = Transform3D.IDENTITY
				if sil:
					_sil_apply([mi], sil)
				nodes.append(mi)
		_shadow_nodes[u] = nodes

# trójkąty siatek obiektów poziomu spoza domu w danym pokoju (świat), wyliczane raz dla każdej siatki; składane w każdym
# kroku tylko z siatek widocznych w tej chwili (przełączanie LOD obiektów zależy od kamery — Etap 144)
var _obj_geo := {}

# Etap 247 (R75): rzutnik pokoju maluje tylko obiekty statyczne `+0x19a` (OQ 71) — przy wczytaniu CcWorld::FreezeAll
# zamraża każdy obiekt sceny poziomu bez przodka z danymi Ia (vtable+0x44, `+0x160`, `+0x15c` ≠ 0 — CcRoom::Freeze) [kod];
# aktory tworzone potem nie są zamrażane. Port: siatki poziomu bez węzłów aktorów i bez przodka z danymi INS3 / obiektu
# Game\Objects\Dynamic\Ia* (te same pola co NfMission::SetUniqueName, Etap 246) [kod]
func _has_ia_data_ancestor(m: Node) -> bool:
	var p: Node = m
	while p and p != level_root:
		var ex = p.get_meta("extras") if p.has_meta("extras") else null
		if (ex is Dictionary and String(ex.get("ins3_class", "")) != "") or String(p.get_meta("object", "")).to_lower().contains("\\dynamic\\ia"):
			return true
		p = p.get_parent()
	return false
func _room_obj_geo(room: String) -> Dictionary:
	if not _obj_geo.has(room):
		var lst: Array = []
		var house := level_root.get_node_or_null("House") if level_root else null
		var bodies := []   # węzły aktorów — niezamrożone, bez malowania (Etap 247) [kod]
		for au in actors:
			if is_instance_valid(actors[au]["node"]):
				bodies.append(actors[au]["node"])
		if level_root:
			for mi in level_root.find_children("*", "MeshInstance3D", true, false):
				var m: MeshInstance3D = mi
				if m.mesh == null or (house and house.is_ancestor_of(m)):
					continue
				var own := false
				for bn in bodies:
					if bn == m or (bn as Node).is_ancestor_of(m):
						own = true
						break
				if own or _has_ia_data_ancestor(m):
					continue
				if _level_room_of(m) != room:
					continue
				var xf := m.global_transform
				var tr := PackedVector3Array()
				for v in m.mesh.get_faces():
					tr.append(xf * v)
				lst.append([m, tr])
		_obj_geo[room] = lst
	var tris := PackedVector3Array()
	for it in _obj_geo[room]:
		if is_instance_valid(it[0]) and (it[0] as MeshInstance3D).is_visible_in_tree():
			tris.append_array(it[1])
	return {"tris": tris, "surface": PackedInt32Array(), "portal": PackedInt32Array()}

# ------------------------------------------------------------------ HUD

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.visible = not OS.has_environment("OA_NO_HUD")   # test: zrzut bez HUD (miniatury, Etap 299)
	add_child(hud)
	var keys := MenuKeys.new()
	keys.game = self
	keys.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(keys)
	lbl_msgs = Label.new()
	lbl_msgs.position = Vector2(20, 20)
	lbl_msgs.add_theme_font_size_override("font_size", 22)
	lbl_msgs.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_msgs.add_theme_constant_override("outline_size", 6)
	hud.add_child(lbl_msgs)
	lbl_status = Label.new()
	lbl_status.position = Vector2(20, 686)
	lbl_status.add_theme_font_size_override("font_size", 18)
	lbl_status.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_status.add_theme_constant_override("outline_size", 5)
	hud.add_child(lbl_status)
	panel_result = ColorRect.new()
	panel_result.color = Color(0, 0, 0, 0.6)
	panel_result.visible = false
	hud.add_child(panel_result)
	lbl_result = Label.new()
	lbl_result.position = Vector2(260, 110)
	lbl_result.add_theme_font_size_override("font_size", 21)
	lbl_result.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_result.add_theme_constant_override("outline_size", 8)
	hud.add_child(lbl_result)
	hud_draw = HudDraw.new()
	hud_draw.game = self
	hud_draw.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_draw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hud_draw)
	hud.move_child(hud_draw, 0)
	# Etap 310 (E10): menu pauzy w nowym stylu (scripts/pause_ext.gd); stare okno — OA_OLD_MENU [rozszerzenie]
	pause_win = PauseWindow.new() if OS.has_environment("OA_OLD_MENU") else OaPauseExt.new()
	pause_win.game = self
	pause_win.set_anchors_preset(Control.PRESET_FULL_RECT)
	pause_win.visible = false
	pause_win.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.add_child(pause_win)
	mp_msg = OaMpMessage.new()   # Etap 261 (R100): okno wiadomości gry sieciowej
	mp_msg.game = self
	mp_msg.set_anchors_preset(Control.PRESET_FULL_RECT)
	mp_msg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mp_msg.visible = false
	hud.add_child(mp_msg)
	info_win = OaInfoWindow.new()
	info_win.game = self
	info_win.set_anchors_preset(Control.PRESET_FULL_RECT)
	info_win.visible = false
	info_win.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.add_child(info_win)
	# Etap 311 (E10): podsumowanie misji w nowym stylu (scripts/end_ext.gd); stare okno — OA_OLD_MENU [rozszerzenie]
	end_win = EndWindow.new() if OS.has_environment("OA_OLD_MENU") else OaEndExt.new()
	end_win.game = self
	end_win.set_anchors_preset(Control.PRESET_FULL_RECT)
	end_win.visible = false
	end_win.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.add_child(end_win)

var hud_draw: Control
var end_score := {}
var end_total := 0          # SCOR profilu po zapisie (wynik całkowity)
var end_total_before := 0   # SCOR przed misją — początek licznika wyniku całkowitego (Etap 89)
var end_win: Control
var pause_win: Control
var info_win: OaInfoWindow   # okno „Mission info” (Etap 255)
var mp_msg: OaMpMessage      # okno „Multiplayer message” (Etap 261)

# Etap 261 (R100): polecenie konsoli „message” (AfEngine 0x10049e32…0x1004a0eb) [kod] — tylko z siecią (serwer i
# klient NfMain +0x648 / +0x650); przedrostek „%.30s : ” z nazwą gracza; bufor 64 / 128 / 256 B według długości,
# dłuższe — „Too long message!!”; Process lokalnie (komunikat u siebie) i SendToServerOnly.
func console_message(text: String) -> void:
	if dogfight == null or dogfight.net == null:
		return
	var prefix := "%s : " % String(dogfight.players[0].get("name", "")).left(30)
	var n := text.length()
	var p := prefix.length()
	var nbytes := 0
	if n < 63 - p:
		nbytes = 64
	elif n < 127 - p:
		nbytes = 128
	elif n < 255 - p:
		nbytes = 256
	else:
		_log("Too long message!!")
		return
	dogfight.net_message(prefix + text)
	dogfight.net.send_chat(prefix + text, nbytes)
	_log("message „%s” (%d B)" % [prefix + text, nbytes])
var panel_result: ColorRect
var show_help := false

func _help_text() -> String:
	var k := func(c: String) -> String: return "/".join(Controls.keys_for(c)).to_upper()
	return "STEROWANIE (user.ini)\n%s/%s — drążek    %s/%s — przechylenie\n%s — więcej gazu    %s — mniej gazu\n%s — broń główna    %s — broń poboczna    %s — następna broń\n%s — kamera    %s — widok do tyłu    %s — cele misji    %s — komunikaty\nEsc — pauza    H — ta pomoc%s\nLądowanie w bazie: mały gaz, łagodne zniżanie, zatrzymanie (prędkość < 1)." % [
		k.call("+pitchup"), k.call("+pitchdown"), k.call("+bankleft"), k.call("+bankright"), k.call("+thrustinc"),
		k.call("+thrustdec"), k.call("+primattack"), k.call("+secattack"), k.call("use next"), k.call("togglecamera"),
		k.call("+camera_rear"), k.call("status"), k.call("msgwin"),
		"\nMysz w locie: ruch — stery, LPM/PPM — broń" if Controls.mouse_flight else ""]

# Fragmenty pliku odprawy (zmienna „briefing” — Game\Missions\Briefing\<strona><nr>.brf) NAME / PRIM / SCND jako
# tekst gry (bez usuwania znaczników) — dla okna ImInfo (Etap 255); pusty słownik, gdy pliku nie ma.
var _brf := {}
func briefing_chunks() -> Dictionary:
	if not _brf.is_empty():
		return _brf
	var m := mission_name.to_lower()
	var sd := "axis" if m.begins_with("axis") else "allied"
	var data := OaUi.read("Game/Missions/Briefing/%s%s.brf" % [sd, m.trim_prefix(sd + "mission")])
	var off := 8
	while off + 8 <= data.size():
		var id := data.slice(off, off + 4).get_string_from_ascii()
		var n := data.decode_u32(off + 4)
		if id in ["NAME", "PRIM", "SCND"]:
			_brf[id] = decode_game_text(data.slice(off + 8, off + 8 + n), language == "Polski").replace("\r\n", "\n")
		off += 8 + n
	return _brf

# zamknięcie ImInfo: Destroy, „unpause”, HideMouseCursor (0x40721a / 0x407660) [kod]
func _info_closed() -> void:
	get_tree().paused = false
	_log("okno ImInfo: zamknięte")
	_update_hud()

var _objectives := ""
func _objectives_text() -> String:
	if _objectives != "":
		return _objectives
	var m := mission_name.to_lower()
	var sd := "axis" if m.begins_with("axis") else "allied"
	var data := OaUi.read("Game/Missions/Briefing/%s%s.brf" % [sd, m.trim_prefix(sd + "mission")])
	var off := 8
	var out := {}
	while off + 8 <= data.size():
		var id := data.slice(off, off + 4).get_string_from_ascii()
		var n := data.decode_u32(off + 4)
		if id in ["NAME", "PRIM", "SCND"]:
			var re := RegEx.new()
			re.compile("<[^>]*>")
			out[id] = re.sub(decode_game_text(data.slice(off + 8, off + 8 + n), language == "Polski").replace("<br>", "\n").replace("\r\n", " "), "", true).strip_edges()
		off += 8 + n
	_objectives = "%s\n\nCELE GŁÓWNE\n%s\n\nCELE DODATKOWE\n%s" % [out.get("NAME", mission_name), out.get("PRIM", ""), out.get("SCND", "")]
	return _objectives

func _update_hud() -> void:
	if dogfight:
		dogfight.update_status_window(false)
	var lines: Array[String] = []
	for m in messages:
		if m["until"] > time:
			lines.append(m["text"])
	# Etap 55: komunikaty i wskaźniki rysuje HudDraw grafiką oryginału; tekstowy HUD tylko z OA_TEXT_HUD
	var text_hud := OS.has_environment("OA_TEXT_HUD")
	lbl_msgs.text = "\n".join(lines.slice(max(0, lines.size() - 4))) if text_hud else ""
	if player_uid and actors.has(player_uid):
		var a: Dictionary = actors[player_uid]
		var ac: OaAircraft = a["node"]
		var w: Dictionary = a.get("weapons", {})
		# GŁÓWNA / POBOCZNA jak w HUD oryginału
		var sec: String = weapons.secondary_of(player_uid)
		var ws := ["Główna: karabin %d" % w.get("MGun", 0), ("Poboczna: %s %d" % [sec, w.get(sec, 0)]) if sec != "" else "Poboczna: —"]
		ac.health_ratio = float(a["health"]) / max(float(a["max_health"]), 1e-6)
		lbl_status.visible = text_hud
		lbl_status.text = "%s     %s     Technika %.0f     Prędkość %.1f     %s%s" % [ws[0], ws[1], float(a.get("tech", 0.0)),
			ac.get_speed(), "na ziemi" if ac.is_on_ground() else "w locie", ("     " + "PUSTY BAK!") if ac.fuel <= 0.0 else ""]
	if pause_win:
		pause_win.visible = paused_menu
		if paused_menu:
			pause_win.queue_redraw()
	if paused_menu:
		lbl_result.text = ""
	elif dogfight and (result != "" or show_status):
		if end_win:
			end_win.visible = false
		lbl_result.text = ""
		dogfight.update_status_window(true)
	elif result != "" and end_win != null:
		lbl_result.text = ""
		# okno końca misji: „cd_play 5” (wygrana, tekst 529) / „cd_play 6” (przegrana, 530) — Dogfighter.exe
		# 0x405b7c / 0x405d18 [kod]
		OaSound.music(get_tree(), 5 if result.contains("SUKCES") else 6)
		end_win.visible = true
		end_win.queue_redraw()
	elif show_help:
		lbl_result.text = _help_text()
	elif show_status:
		lbl_result.text = _objectives_text()
	elif show_msgwin:
		var hist: Array[String] = []
		for m in messages:
			hist.append(m["text"])
		lbl_result.text = "KOMUNIKATY\n\n" + "\n".join(hist.slice(max(0, hist.size() - 14)))
	else:
		lbl_result.text = ""
	panel_result.visible = lbl_result.text != ""
	if panel_result.visible:
		var sz := lbl_result.get_minimum_size()
		panel_result.position = lbl_result.position - Vector2(24, 18)
		panel_result.size = sz + Vector2(48, 36)
	if hud_draw:
		hud_draw.queue_redraw()

func _toggle_help() -> void:
	show_help = not show_help
	_update_hud()

# HUD z grafiką oryginału (Etap 55) [kod]. Źródła:
#  * AfVehicleType::LoadHUDGraphics (AfEngine 0x1001a440): clock1/clock2/digits/weapon1/weapon2/armour/armour_meter/
#    indicator/techstar/techcross z Graphics\Ingame\HUD (+ lokalizowane w Polski\…), listy Ac*.gti i weapon_*.gti;
#  * rysowanie HUD samolotu: AirCraft.type FUN_10006b00 (wpis +0xbc tablicy wirtualnej), wskaźnik zegarowy
#    FUN_10007330 (wpis +0xf8), licznik bębnowy FUN_10009280/FUN_100093a0;
#  * radar: NfMission::RenderRadar (AfEngine 0x10031930); komunikaty: NfMission::ProcessEvent, zdarzenie 6
#    (AfEngine 0x1002b310).
# Współrzędne są w pikselach ekranu oryginału (640×480 i więcej); Etap 59: ekran wirtualny = obszar HUD
# (OaDisplay.hud_rect — cały ekran albo środkowe 16:9) podzielony przez skalę interfejsu OaDisplay.ui_scale
# (auto = wysokość/540, ułamkowa z filtrem liniowym; „ostre piksele” — całkowita z filtrem najbliższym).
# Układ i odstępy jak w oryginale (od krawędzi ekranu wirtualnego) [kod]; skala — projekt własny.
# warstwa mnożąca HUD (GT_ALPHA 2: wynik = obraz · kolor) — prostokąty stanu broni [kod, Etap 69]
class MulLayer extends Control:
	var hud
	func _draw() -> void:
		if hud == null:
			return
		draw_set_transform_matrix(hud._cur_xf())
		for r in hud.mul_rects:
			var c: Color = r[1]
			draw_rect(r[0], Color(c.r, c.g, c.b, 1.0))

class HudDraw extends Control:
	var instruments = preload("res://scripts/hud_ext.gd").new() if not OS.has_environment("OA_CLASSIC_HUD") else null
	var game
	var counters := {}       # nazwa → [cyfra0..3] (bębny licznika, FUN_10009280)
	var last_t := -1.0
	var msg_scroll := 0.0
	const HUD := "Graphics/Ingame/HUD/"
	# kolory stanu broni (AirCraft.type 0x10006db8): ARGB 0xbf269a1a … 0xbfbd1700
	const WCOL := [Color8(0x26, 0x9a, 0x1a, 0xbf), Color8(0x94, 0xc6, 0x1c, 0xbf), Color8(0xed, 0xc6, 0x10, 0xbf),
		Color8(0xe2, 0x6d, 0x00, 0xbf), Color8(0xbd, 0x17, 0x00, 0xbf)]

	func _t(n: String) -> Texture2D:
		return OaUi.tex(HUD + n)

	func _draw() -> void:
		if game == null or not game.player_uid or not game.actors.has(game.player_uid):
			return
		var a: Dictionary = game.actors[game.player_uid]
		var ac: OaAircraft = a["node"]
		var vs := get_viewport_rect().size
		var s: float = OaDisplay.ui_scale(vs.y)
		var hr := OaDisplay.hud_rect(vs)
		texture_filter = OaDisplay.ui_filter(s)
		var W := hr.size.x / s
		var H := hr.size.y / s
		var now: float = Time.get_ticks_msec() * 0.001
		var dt: float = 0.0 if last_t < 0.0 else now - last_t
		last_t = now
		mul_rects.clear()
		# Etap 166: przy aktywnym oknie AfWindow (menu w grze, okno wyniku) gra nie rysuje HUD — radar
		# (0x1002bb4e…0x1002bb5c) i celownik (0x10024131) sprawdzają NfMain+0x67c (0x100475d0) [kod]; wskaźniki
		# i komunikaty też znikają (zrzuty z Wine: menu Esc, „Misja przegrana”) [pomiar]. Wcześniej port rysował HUD
		# pod oknami (chował tylko celownik w menu).
		# Etap 261: także okno ImMpMessage (zrzut z Wine: HUD znika po „msgwin”) [pomiar]
		if game.paused_menu or String(game.result) != "" or (game.info_win and game.info_win.visible) \
				or (game.mp_msg and game.mp_msg.visible):
			if mul_layer:
				mul_layer.queue_redraw()
			return
		_sights(a, ac, s, dt)
		if instruments != null:
			instruments.paint(self, game, a, ac, hr)
			return
		draw_set_transform_matrix(_cur_xf())
		OaUi.base_xform = _cur_xf()   # tekst (OaUi.Font.draw_line) składa przekształcenie z tym
		_messages(W, H, dt)
		_aircraft(a, ac, W, H, dt)
		_radar(a, ac, W, H)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		OaUi.base_xform = Transform2D.IDENTITY
		if mul_layer == null:
			mul_layer = MulLayer.new()
			mul_layer.hud = self
			mul_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
			mul_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
			mul_layer.material = m
			add_child(mul_layer)
		mul_layer.queue_redraw()

	# --- celowniki (Etap 69) [kod]: AfVehicle (AfEngine 0x1001dbc6…0x1001dbe1) po HUD woła RenderCrosshair
	# broni pobocznej (+0x494), potem karabinu (+0x490). Tekstura z Load typu broni (Projectiles.type):
	# MGsight — WpMgun (0x1000a655); ROsight — WpRocket (0x1000f6b5), WpParticlebeam (0x1000e4ed), WpTeslacoil
	# (0x10010d0d); BOsight — WpABomb (0x10006ab5); pozostałe bez celownika.
	# AfWeapon::RenderCrosshair (0x10024120):
	#  * z celem (+0xec): punkt = pozycja + odległość·kierunek celowania (+0xdc z Refresh), s = 1;
	#  * bez celu: odcinek pozycja → pozycja + zasięg(+0xf4 = 16)·nos (GetStandardAim 0x100235d0), PhLine z wyłączonymi
	#    obiektami dynamicznymi (+0x35 = 0); s = t trafienia BSP albo 1;
	#  * rozmiar docelowy = rozmiar tekstury·(2 − s); wyświetlany (+0x104/+0x108) dąży do niego 0.9/0.1 co 1/24 s
	#    (AfWeapon::Refresh 0x100228a0), w pierwszej klatce od razu (+0x118);
	#  * BlitStretch wyśrodkowany w rzucie punktu, kolor +0x114 (Refresh 0x100233ac…0x10023442, Etap 70): bez celu
	#    0x7fffffff; cel-pojazd (vtable+0x98 = 0) 0x7fffff00 i bajt G += ftol(−255·c); cel-obiekt interaktywny
	#    0x7fffffff i bajt B += ftol(−255·c); c = (kierunek_do_celu·celowanie − cos stożka)/(1 − cos stożka);
	#  * rysowane tylko dla pojazdu z kamerą (+0x22c) i bez +0x460 (Deactivate 0x1001ff90 / zniszczenie) [kod].
	# Kierunek celowania (Refresh, w układzie pojazdu): co 1/24 s 0.3·stary + 0.7·(kierunek do celu albo nos),
	# normalizacja (+0xf8 = 0.3, konstruktor 0x1002278f).
	# Wybór celu — weapons.targeting_step (AfWeapon::Refresh, Etap 71; pokoje z BSP — Etap 89) [kod].
	# (Dawna uwaga o ukrywaniu przy camera_mode ≠ 0 nieaktualna — Etap 114, niżej.)
	const SIGHT_TEX := {"MGun": "MGsight", "Rocket": "ROsight", "ParticleBeam": "ROsight", "Teslacoil": "ROsight",
		"ABomb": "BOsight"}
	var mul_rects := []   # [Rect2, Color] — rysowane w warstwie mnożącej (MulLayer)
	var mul_layer: Control
	var sights := {}   # broń → {aim (układ pojazdu), w, h, first, acc, target, dist}

	func _sights(a: Dictionary, ac: OaAircraft, s: float, dt: float) -> void:
		# AfWeapon::RenderCrosshair (AfEngine 0x10024120) [kod, Etap 114]: bez celownika, gdy aktywne jest okno AfWindow
		# (NfMain+0x67c — okno z fokusem, 0x1004700e), broń niewybrana (+0x119), bez właściciela (+0x84) albo kamery
		# (+0x120); rodzaj kamery nie jest sprawdzany — celownik rzutowany na bieżącą kamerę. Do Etapu 113 port chował
		# go poza kamerą 0 (dawne uproszczenie). Kto woła RenderCrosshair (vtable+0x74) — nieodczytane.
		var cam: Camera3D = game.camera
		if cam == null or game.paused_menu or (game.info_win and game.info_win.visible) or (game.mp_msg and game.mp_msg.visible) \
				or not a.get("alive", true):
			return
		var sec: String = game.weapons.secondary_of(game.player_uid)
		for kind in [sec, "MGun"]:
			if not SIGHT_TEX.has(kind):
				continue
			var t := _t(SIGHT_TEX[kind])
			if t == null:
				continue
			if not sights.has(kind):
				sights[kind] = {"aim": Vector3(0, 0, 1), "w": 0.0, "h": 0.0, "first": true, "acc": 0.0,
					"target": 0, "dist": 0.0}
			var st: Dictionary = sights[kind]
			var b := ac.global_transform.basis.orthonormalized()
			var pos := ac.global_position
			st["acc"] = float(st["acc"]) + dt
			while float(st["acc"]) >= 1.0 / 24.0:
				st["acc"] = float(st["acc"]) - 1.0 / 24.0
				st["w"] = float(st["w"]) * 0.9 + float(st.get("tw", 0.0)) * 0.1
				st["h"] = float(st["h"]) * 0.9 + float(st.get("th", 0.0)) * 0.1
				# cel i celowanie z AfWeapon::Refresh (weapons.targeting_step, Etap 71)
				var ws: Dictionary = game.weapons.target_state(game.player_uid, kind)
				var u: int = int(ws.get("t", 0))
				st["target"] = u
				st["dist"] = float(ws.get("dist", 0.0))
				st["aim"] = ws.get("aim", Vector3(0, 0, 1))
				var aw: Vector3 = b * (st["aim"] as Vector3)
				var d: Vector3 = ws.get("dir", b.z)
				var col := Color8(255, 255, 255, 127)
				if u != 0 and game.actors.has(u):
					var c: float = clampf((d.dot(aw) - game.weapons.AIM_COS) / (1.0 - game.weapons.AIM_COS), 0.0, 1.0)
					if game.actors[u]["kind"] == "interactive":
						col = Color8(255, 255, 255 - int(255.0 * c), 127)
					else:
						col = Color8(255, 255 - int(255.0 * c), 0, 127)
				st["col"] = col
			var p: Vector3
			var sf := 1.0
			if int(st["target"]) != 0 and game.actors.has(int(st["target"])):
				p = pos + (b * (st["aim"] as Vector3)) * float(st["dist"])
			else:
				var to2: Vector3 = pos + b.z * float(game.weapons.AIM_RANGE)
				var room := -1
				if OaAircraft.world_room_count() > 0:
					room = OaAircraft.world_room_index(game.room_of(pos))
				if room >= 0:
					var h: Dictionary = OaAircraft.trace_line_flags(pos, to2, room, ac, true, false, true, false)
					if h["hit"]:
						sf = float(h["t"])
				p = pos + (to2 - pos) * sf
			var sz := Vector2(t.get_width(), t.get_height()) * (2.0 - sf)
			st["tw"] = sz.x
			st["th"] = sz.y
			if st["first"]:
				st["w"] = sz.x
				st["h"] = sz.y
				st["first"] = false
			if cam.is_position_behind(p):
				continue
			var sp := cam.unproject_position(p)
			var ws := Vector2(float(st["w"]), float(st["h"])) * s
			if instruments != null:
				instruments.sight(self, sp, kind, float(st["w"]) / maxf(1, t.get_width()), st.get("col", Color.WHITE))
			else:
				draw_texture_rect(t, Rect2(sp - ws * 0.5, ws), false, st.get("col", Color8(255, 255, 255, 127)))

	# --- HUD samolotu (FUN_10006b00)
	func _aircraft(a: Dictionary, ac: OaAircraft, W: float, H: float, dt: float) -> void:
		var cx := W * 0.5
		var top := 6.0 if W < 640.0 else H - 136.0
		# zegary: clock1 „PALIWO” (cx−138, H−40) — wskazówka paliwo/pojemność; clock2 „PRĘDKOŚĆ” (cx+138, H−40)
		# kolor zegara i licznika paliwa: +0x550 (pusty bak → pulsujący, AirCraft 0x10003c09…) [kod, Etap 69]
		var fc := _argb(ac.get_fuel_color())
		_gauge(_t("clock1"), Vector2(cx - 138, H - 40), ac.fuel / max(ac.fuel_max, 1e-6), fc)
		# wskazówka „PRĘDKOŚĆ” = +0x540: przepustnica wygładzana 0.95/0.05 na krok (0x10003ba2) [kod, Etap 69]
		_gauge(_t("clock2"), Vector2(cx + 138, H - 40), ac.get_hud_throttle())
		_counter("speed", ac.get_speed() * 100.0, Vector2(cx + 123, H - 30), dt)        # |v|·100
		_counter("fuel", ac.fuel / max(ac.fuel_max, 1e-6) * 100.0 + 0.5, Vector2(cx - 153, H - 30), dt, fc)
		# panele broni: GŁÓWNA (cx−97, H−72), POBOCZNA (cx+33, H−72); ikona weapon_<nazwa> w (+6, +6),
		# prostokąt koloru stanu 52×30 w (+6, +6), licznik amunicji w (+16, +40)
		var w: Dictionary = a.get("weapons", {})
		var sec: String = game.weapons.secondary_of(game.player_uid)
		var panels := [[_t("weapon1"), Vector2(cx - 97, H - 72), "MGun"], [_t("weapon2"), Vector2(cx + 33, H - 72), sec]]
		for pn in panels:
			var p: Vector2 = pn[1]
			if pn[0]:
				draw_texture(pn[0], p)
			var kind: String = pn[2]
			if kind == "":
				continue
			_counter("ammo_" + str(p.x), float(w.get(kind, 0)), p + Vector2(16, 40), dt)
			var icon := _t("weapon_" + kind.to_lower())
			if icon:
				draw_texture(icon, p + Vector2(6, 6))
			# prostokąt 52×30: GtScreen::Fill(kolor[poziom], …, GT_ALPHA 2) — tryb 2 to w gtDirect3D źródło ZERO,
			# cel SRCCOLOR (0x10004520/0x10004550), czyli mnożenie obrazu pod spodem przez kolor; indeks =
			# AfWeapon::GetTechLevel (vtable +0x5c, 0x10023bb0: +0x9c), obcięty do 0…4 [kod, Etap 69]
			mul_rects.append([Rect2(p + Vector2(6, 6), Vector2(52, 30)), WCOL[clampi(_wtech(a, kind), 0, 4)]])
		# technika: techstar (sojusznicy, drużyna 1) / techcross (OŚ) w (cx−32, H−72), licznik (+16, +40)
		var tt := _t("techstar" if int(a.get("team", 1)) == 1 else "techcross")
		if tt:
			draw_texture(tt, Vector2(cx - 32, H - 72))
		_counter("tech", floor(float(a.get("tech", 0.0))), Vector2(cx - 16, H - 32), dt)
		# kadłub: armour_meter (8, top), czarne zasłony łuku (środek (72, top+64), promienie 44…62, od −π/4
		# o (1 − %/100)·π w krokach 0,1 rad), na wierzchu ramka armour, ikona Ac<typ> (50, top+11), licznik % (57, top+78)
		var am := _t("armour_meter")
		if am:
			draw_texture(am, Vector2(8, top))
		var pct: float = float(a["health"]) * 100.0 / max(float(a["max_health"]), 1e-6)
		var lost: float = (1.0 - pct * 0.01) * PI
		var c := Vector2(72, top + 64)
		var f := func(ang: float, r: float) -> Vector2: return c + Vector2(-cos(ang) * r, sin(ang) * r)
		var t0 := 0.0
		while t0 < lost:
			var t1: float = min(t0 + 0.1, lost)
			var q := PackedVector2Array([f.call(t0 - PI / 4, 62.5), f.call(t1 - PI / 4, 62.5), f.call(t1 - PI / 4, 43.5), f.call(t0 - PI / 4, 43.5)])
			draw_colored_polygon(q, Color.BLACK)
			t0 = t1
		var fr := _t("armour")
		if fr:
			draw_texture(fr, Vector2(8, top))
		# Etap 292: ikona maszyny Rozszerzonej z assets (w archiwum gry jej nie ma)
		var ic: Texture2D = OaExtAircraft.hud_icon(String(a.get("type", ""))) if OaExtAircraft.has(String(a.get("type", ""))) else _t(String(a.get("type", "")))
		if ic and String(a.get("type", "")).begins_with("Ac"):
			draw_texture(ic, Vector2(50, top + 11))
		_counter("armour", pct + 0.5, Vector2(57, top + 78), dt)

	# poziom techniki broni: SetTechLevel (0x10023b10) obcina poziom pojazdu do liczby typów amunicji − 1 [kod]
	func _wtech(a: Dictionary, kind: String) -> int:
		var spec: Dictionary = game.weapons.WEAPONS.get(kind, {})
		var t: int = game.weapons.tech_of(a)
		if spec.has("dmg"):
			t = mini(t, (spec["dmg"] as Array).size() - 1)
		return t

	static func _argb(c: int) -> Color:
		var u := c & 0xffffffff
		return Color8((u >> 16) & 0xff, (u >> 8) & 0xff, u & 0xff, (u >> 24) & 0xff)

	# wskaźnik zegarowy (FUN_10007330): tarcza 64×64 o środku (x, y); wskazówka indicator (16×32), oś w (7, 28)
	# tekstury, kąt (0,5 − v)·5π/4 od pionu (v = 0 → w lewo w dół, v = 1 → w prawo w dół)
	func _gauge(t: Texture2D, p: Vector2, v: float, col := Color.WHITE) -> void:
		if t:
			draw_texture(t, p - Vector2(32, 32), col)
		var nd := _t("indicator")
		if nd:
			var ang: float = (clamp(v, 0.0, 1.0) - 0.5) * 3.9269909
			draw_set_transform_matrix(get_canvas_transform().affine_inverse() * get_global_transform_with_canvas().affine_inverse().affine_inverse() if false else _cur_xf() * Transform2D(ang, p + Vector2(0.5, 0)))
			draw_texture(nd, Vector2(-7, -28), col)
			draw_set_transform_matrix(_cur_xf())

	func _cur_xf() -> Transform2D:
		var vs := get_viewport_rect().size
		var s: float = OaDisplay.ui_scale(vs.y)
		return Transform2D(0.0, Vector2(s, s), 0.0, OaDisplay.hud_rect(vs).position.floor())

	# licznik bębnowy 4 cyfr (%04d): każda cyfra dąży do docelowej z czynnikiem 0,0005^dt, przy różnicy > 5
	# obraca się „krótszą drogą”; cyfra i w (x + 8i, y + 1), wycinek digits.png (0, 11d + 1)–(7, 11d + 10)
	func _counter(key: String, value: float, p: Vector2, dt: float, col := Color.WHITE) -> void:
		var tgt := "%04d" % clamp(int(value), 0, 9999)
		if not counters.has(key):
			counters[key] = [float(tgt[0]), float(tgt[1]), float(tgt[2]), float(tgt[3])]
		var dr: Array = counters[key]
		var k := pow(0.0005, dt)
		var tex := _t("digits")
		for i in 4:
			var d := float(int(tgt[i]))
			if abs(dr[i] - d) > 5.0:
				d = d + 10.0 if d < 5.0 else d - 10.0
			var nv: float = k * dr[i] + (1.0 - k) * d
			if nv < 0.0:
				nv += 10.0
			elif nv >= 10.0:
				nv -= 10.0
			dr[i] = nv
			if tex:
				draw_texture_rect_region(tex, Rect2(p + Vector2(8 * i, 1), Vector2(7, 9)), Rect2(0, nv * 11.0 + 1.0, 7, 9), col)

	# komunikaty (NfMission::ProcessEvent, zdarzenie 6): linie co 12 px od H−100, wyśrodkowane, najnowsza biała,
	# starsze 0xffccbbaa; tło message_shade_left/middle/right; przewijanie w górę 0,128 px/ms; do y < H−50
	func _messages(W: float, H: float, dt: float) -> void:
		var lines: Array = []
		for m in game.messages:
			if m["until"] > game.time:
				lines.append(m["text"])
		if lines.is_empty():
			msg_scroll = 0.0
			return
		var n := lines.size()
		if float(n * 12) + msg_scroll < 12.0:
			msg_scroll = float(1 - n) * 12.0
		# czcionka NfMission +0x45c = typewriter (0x1002a8bd), rysowanie komunikatów 0x1002b88d… [kod, Etap 121]
		var f := OaUi.font("typewriter")
		var sl := _t("message_shade_left")
		var sm := _t("message_shade_middle")
		var sr := _t("message_shade_right")
		var y := msg_scroll
		for i in n:
			if y >= H - 50.0 - (H - 100.0):
				break
			var txt: String = lines[i]
			var tw: float = f.width(txt)
			var x := (W - tw) * 0.5
			var yy := H - 100.0 + y
			if sl and sm and sr:
				draw_texture(sl, Vector2(x - sl.get_width(), yy))
				draw_texture_rect(sm, Rect2(x, yy, tw, sm.get_height()), false)
				draw_texture(sr, Vector2(x + tw, yy))
			var col := Color.WHITE if i == n - 1 else Color8(0xcc, 0xbb, 0xaa)
			f.draw_line(self, Vector2(x, yy + 4), txt, Vector2(1, 0), col)
			y += 12.0
		if y > 12.0:
			msg_scroll -= dt * 1000.0 * 0.128
		if msg_scroll < 0.0 and float(n * 12) + msg_scroll < 12.0:
			msg_scroll = float(1 - n) * 12.0

	# radar (NfMission::RenderRadar): środek (W−72, H−72) (70 dla szerokości < 640), ramka radarframe 64×128
	# z lewej i lustrzanie z prawej; zasięg 24 j. (dist² ≤ 576) × 2,5 px/j., widok obrócony z kursem; plamki
	# ±0,6 px rysowane dwukrotnie (x i x+1), wrogowie (1, 0,247, 0,247), swoi (0,247, 1, 0,247); smuga
	# wiązki: 10 odcinków po 0,08 rad, promień 61, przezroczystość malejąca o 0,05; radarthing1/2 32×32 (Etap 58: kod).
	func _radar(a: Dictionary, ac: OaAircraft, W: float, H: float) -> void:
		var c := Vector2(W - 72, 70.0 if W < 640.0 else H - 72)
		var fr := _t("radarframe")
		if fr:
			draw_texture(fr, c - Vector2(64, 64))
			_flip(fr, c + Vector2(0, -64))
		# kąt wiązki NfMission+0x520: od 0 (0x1002a81e), co klatkę −= dt·2.5133 (0.8π rad/s), zawijany do [0, 2π)
		# (0x1002cab4…0x1002caf4); odcinek i: kąt +0x520 + i·0.08, punkt (sin, cos)·61, y ekranu w dół
		# (RenderRadar 0x10031e80…0x10031f10) [kod]
		var sweep: float = fposmod(-game.time * 2.5132741, TAU)
		# Etap 162: znacznik gracza — kwadrat ±2 px w środku, kolor (0.749, 0.749, 1) z alfą 0.6, przed wiązką
		# (RenderRadar 0x10031b93…0x10031d8f) [kod]
		draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), Color(0.749, 0.749, 1.0, 0.6))
		# Etap 162: wiązka (0x10031d92…0x10031f10) [kod] — kolor (0.1216, 0.5608, 0.1216); alfa wierzchołka przy kącie i
		# = 0.498 − 0.05·i, przy kącie i + 1 = 0.498 − 0.05·(i + 1), w środku średnia obu (wcześniej port: kolor znacznika
		# gracza i jedna alfa na odcinek)
		for i in 10:
			var a0 := sweep + i * 0.08
			var a1 := a0 + 0.08
			var al0 := 0.498 - 0.05 * i
			var al1 := al0 - 0.05
			var g := Color(0.1216, 0.5608, 0.1216)
			draw_polygon(PackedVector2Array([c, c + Vector2(sin(a0), cos(a0)) * 61.0, c + Vector2(sin(a1), cos(a1)) * 61.0]),
				PackedColorArray([Color(g, (al0 + al1) * 0.5), Color(g, al0), Color(g, al1)]))
		var b := ac.global_transform.basis.orthonormalized()
		var fwd := Vector3(b.z.x, 0, b.z.z).normalized()
		var right := Vector3(-fwd.z, 0, fwd.x)
		var me := ac.global_position
		# Etap 162: obiekty z innego pokoju tylko na tym samym piętrze (progi FLRY, wysokość y) — pętle aktorów i znajdziek
		# RenderRadar 0x10031f57…0x10031fa7, 0x1003203d…0x10032084, 0x10032db4…0x10032df8 [kod]
		var my_room: String = game.actor_room(game.player_uid)
		var my_floor: int = game.radar_floor(me.y)
		for u in game.actors:
			var o: Dictionary = game.actors[u]
			if u == game.player_uid or not o.get("alive", false) or not (o["kind"] in ["air", "ground"]) or not (o["node"] is Node3D):
				continue
			var q: Vector3 = o["node"].global_position
			if game.actor_room(u) != my_room and game.radar_floor(q.y) != my_floor:
				continue
			# Etap 162: zielona tylko przy tej samej drużynie (+0x8c, 0x100262c0) co gracz, inaczej czerwona — także
			# drużyna 0 (0x10032163…0x10032185) [kod]; wcześniej port: is_enemy (drużyna 0 jak alianci)
			var col := Color(0.247, 1, 0.247) if int(o.get("team", 0)) == int(a.get("team", 0)) else Color(1, 0.247, 0.247)
			_blip(c, me, fwd, right, q, col, sweep)
		# Etap 162: znajdźki (0x10032d65…0x10033393) [kod] — plamka w kolorze (1, 0.247, 0.247) i pulsujący pierścień:
		# promień NfMission+0x524 (1.5 na starcie, 0x1002a82a; += 4·dt, od 8 w górę −6.5 — 0x1002cafa…0x1002cb36),
		# 8 odcinków co π/4 jako paski 2.75 px, alfa (8 − r)·0.1538; pomijane „PuSpawn” (0x10032e66)
		var t_now: float = game.time
		ring_r += maxf(t_now - ring_t, 0.0) * 4.0
		ring_t = t_now
		while ring_r >= 8.0:
			ring_r -= 6.5
		for pk in game.pickups:
			# „active” w porcie = znajdźka jeszcze spada (fizyka), nie widoczność — pomijane tylko ukryte węzły
			if not is_instance_valid(pk["node"]) or not (pk["node"] as Node3D).is_visible_in_tree() or String(pk.get("type", "")).to_lower() == "puspawn":
				continue
			var q: Vector3 = pk["node"].global_position
			if String(pk.get("room", "")) != my_room and game.radar_floor(q.y) != my_floor:
				continue
			var pv := _blip(c, me, fwd, right, q, Color(1, 0.247, 0.247), sweep)
			if pv.x > -1e8:
				_ring(c + pv, Color(1, 0.247, 0.247, (8.0 - ring_r) * 0.1538))
		_radar_outline(c, me, fwd, right, game.actor_room(game.player_uid))
		var r1 := _t("radarthing1")
		var r2 := _t("radarthing2")
		# NfMission+0x518 radarthing1 w (cx−48, cy−49) i odbity w (cx+17, cy−49); +0x51c radarthing2 w (cx−48,
		# cy+28) i odbity w (cx+17, cy+28) (RenderRadar 0x100338c1…0x10033998) [kod]
		if r1 and r2:
			draw_texture(r1, c + Vector2(-48, -49))
			_flip(r1, c + Vector2(17, -49))
			draw_texture(r2, c + Vector2(-48, 28))
			_flip(r2, c + Vector2(17, 28))

	# Etap 162 — zarys pokoju (RenderRadar 0x100334ec…0x10033880) [kod]: odcinki pokoju gracza względem gracza, tym
	# samym obrotem co plamki, ×2.5 px; przycięte do koła r = 60 px (0x10033ac0); każdy jako czworokąt p1, p2,
	# p2 + n, p1 + n, n = (dy, −dx)·2.75/|d|; kolor (0.373, 1, 0.373) z alfą 0.498, mieszanie alfa (tryb 3);
	# rysowane po plamkach, przed radarthing.
	func _radar_outline(c: Vector2, me: Vector3, fwd: Vector3, right: Vector3, room: String) -> void:
		var arr: PackedFloat32Array = game.radar_lines.get(room.to_lower(), PackedFloat32Array())
		var col := Color(0.373, 1.0, 0.373, 0.498)
		var i := 0
		while i + 3 < arr.size():
			var a := _radar_pt(me, fwd, right, arr[i], arr[i + 1])
			var b := _radar_pt(me, fwd, right, arr[i + 2], arr[i + 3])
			i += 4
			var seg := _clip_circle(a, b, 60.0)
			if seg.is_empty():
				continue
			var p1: Vector2 = seg[0]
			var p2: Vector2 = seg[1]
			var dd := p2 - p1
			var l := dd.length()
			var nn := Vector2(dd.y, -dd.x) * (2.75 / l) if l > 0.0 else Vector2(0, 2.75)
			draw_colored_polygon(PackedVector2Array([c + p1, c + p2, c + p2 + nn, c + p1 + nn]), col)

	# punkt zarysu (x, z w układzie gry) → piksele radaru jak plamka
	func _radar_pt(me: Vector3, fwd: Vector3, right: Vector3, x: float, z: float) -> Vector2:
		var d := Vector3(x, me.y, -z) - me
		return Vector2(d.dot(right), -d.dot(fwd)) * 2.5

	# przycięcie odcinka do koła o środku 0 (0x10033ac0: oba końce w środku → bez zmian; inaczej przecięcie prostej
	# z okręgiem, brak — odcinek pominięty)
	func _clip_circle(a: Vector2, b: Vector2, r: float) -> Array:
		var ina := a.length_squared() <= r * r
		var inb := b.length_squared() <= r * r
		if ina and inb:
			return [a, b]
		var d := b - a
		var A := d.length_squared()
		if A <= 0.0:
			return []
		var B := 2.0 * a.dot(d)
		var C := a.length_squared() - r * r
		var disc := B * B - 4.0 * A * C
		if disc < 0.0:
			return []
		var sq := sqrt(disc)
		var t0 := maxf((-B - sq) / (2.0 * A), 0.0)
		var t1 := minf((-B + sq) / (2.0 * A), 1.0)
		if t0 >= t1:
			return []
		return [a + d * t0, a + d * t1]

	# tekstura odbita poziomo (lewy górny róg w p)
	func _flip(t: Texture2D, p: Vector2) -> void:
		draw_set_transform_matrix(_cur_xf() * Transform2D(0.0, Vector2(-1, 1), 0.0, p + Vector2(t.get_width(), 0)))
		draw_texture(t, Vector2.ZERO)
		draw_set_transform_matrix(_cur_xf())

	# plamka (0x100320da…0x100323e2) [kod]: zasięg² ≤ 576, położenie ×2.5; przezroczystość
	# wrap(+0x520 − θ − 2.5π, [0, 2π))/(4π) + 0.5 z θ = −atan2(y, x) — 1.0 tuż za wiązką, 0.5 przed nią;
	# kwadrat ±0.6 rysowany dwa razy (drugi o 1 px w prawo)
	func _blip(c: Vector2, me: Vector3, fwd: Vector3, right: Vector3, q: Vector3, col: Color, sweep: float) -> Vector2:
		var d := q - me
		if d.x * d.x + d.y * d.y + d.z * d.z > 576.0:
			return Vector2(-1e9, -1e9)
		var v := Vector2(d.dot(right), -d.dot(fwd)) * 2.5
		var th := -atan2(v.y, v.x)
		var x := sweep - th - 7.853982
		while x < 0.0:
			x += TAU
		col.a = x * 0.0795775 + 0.5
		# Etap 162: cztery kwadraty ±0.6 w (x, y), (x+1, y), (x+1, y+1), (x, y+1) (0x100321f9…0x100329c6) [kod]
		for off in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			draw_rect(Rect2(c + v + off - Vector2(0.6, 0.6), Vector2(1.2, 1.2)), col)
		return v

	# pierścień znajdźki: 8 odcinków (sin a, cos a)·r, a = 0, π/4, … (< 6.2518), każdy pasek p1, p2, p2 + n, p1 + n,
	# n = (dy, −dx)·2.75/|d| (0x1003310f…0x10033380) [kod]
	var ring_r := 1.5
	var ring_t := 0.0
	func _ring(p: Vector2, col: Color) -> void:
		var a := 0.0
		while a < 6.2517695:
			var p1 := p + Vector2(sin(a), cos(a)) * ring_r
			var p2 := p + Vector2(sin(a + 0.7853982), cos(a + 0.7853982)) * ring_r
			var dd := p2 - p1
			var l := dd.length()
			var nn := Vector2(dd.y, -dd.x) * (2.75 / l) if l > 0.0 else Vector2.ZERO
			draw_colored_polygon(PackedVector2Array([p1, p2, p2 + nn, p1 + nn]), col)
			a += 0.7853982

# ------------------------------------------------------------------ test

func _finish_test() -> void:
	quit_after = 0
	if shot_path != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot_path)
	var pa: Dictionary = actors.get(player_uid, {})
	if pa.size() > 0:
		var ac: OaAircraft = pa["node"]
		if OS.has_environment("OA_FWD"):
			var acf: Node3D = actors[player_uid]["node"]
			print("TEST: przód gracza (gra) = %s" % OaMission.game_position(-acf.global_transform.basis.z))
			for u in actors:
				if String(actors[u]["name"]).begins_with("door_kids") or String(actors[u]["name"]).begins_with("switch_kids"):
					print("TEST: %s w (gra) %s" % [actors[u]["name"], OaMission.game_position(actors[u]["node"].global_position)])
		if ac.get_room() >= 0:
			print("TEST: pokój BSP gracza %s" % OaAircraft.world_room_name(ac.get_room()))
		print("TEST: t=%.1f pos=%s speed=%.2f ground=%s health=%.0f room=%s result=%s triggers=%d actors=%d pickups=%d" % [
			time, ac.global_position, ac.get_speed(), ac.is_on_ground(), pa["health"], room_of(ac.global_position),
			result, triggers.size(), actors.size(), pickups.size()])
	print("TEST: vm=", mission.get_stats())
	OaDisplay.quit(get_tree())

# Klawisze menu działają także przy zatrzymanym drzewie (pauza).
class MenuKeys extends Node:
	var game
	func _unhandled_input(e: InputEvent) -> void:
		game._menu_event(e)
	var _last_us := 0
	func _process(_delta: float) -> void:
		# czas rzeczywisty (delta Godota skaluje time_scale): krok pauzy co 9 ms (Etap 256)
		var now := Time.get_ticks_usec()
		var dt := 0.0 if _last_us == 0 else minf(float(now - _last_us) * 1e-6, 0.25)
		_last_us = now
		game._pause_tick(dt)

# Okno końca misji ImMissionEnd (Dogfighter.exe 0x405a90) [kod]: 450×295 (wyśrodkowane w 640×480), tytuł
# 529 „Misja wygrana” / 530 „Misja przegrana”; lista wyników (10, 10, 180×230) z ikonami
# Graphics\frontend\missionsuccess\<nazwa> i punktami (ackills 150, gukills 50, wukills 200, friendlykills −200,
# armor 5, fuel 5, tech_star 25, tech_cross 25, paintglue 250, schematics 500, modelkits 500, crashes −1000);
# okno osiągnięć (230, 10, 200×150): 533 „Osiągnięcia:” (10, 10), ikony newmedal/newweapon/newaircraft (2, 30 + 32·k)
# z tekstami 534–536 (40, 41 + 32·k); okno wyników (230, 180, 200×60): 532 „Wynik misji:” (10, 3), licznik (18, 15),
# 531 „Wynik całkowity:” (10, 31), licznik (18, 43); przyciski (0, 255) i (218, 255), szerokość 232:
# sukces — 419 „Kontynuuj kampanię”, porażka — 422 „Powtórka misji”; drugi — 72 „Wyjście do głównego menu”.
# Liczniki GadCounter i wiersze listy z kodu (Etap 89, OaUi.Counter / af_counter).
# Menu w grze ImStandard (Dogfighter.exe: konstruktor 0x405500, Input 0x405760) [kod]: GadListbox w ramce stylu 1
# (+0x8 = 1), 300×100, podpis 2 „Airfix Dogfighter”, bez pliku układu — środek ekranu. Wpisy GadText tworzone
# w kolejności 526 „Wyjście do menu głównego”, 527 „Restartowanie misji” (tylko gra jednoosobowa), 487 „Opcje”,
# 528 „Wznowienie gry”; Attach dopisuje na początek, więc lista od góry: 528, 487, 527, 526. Zatwierdzenie
# (zdarzenie 6 albo Enter 0x1c) wykonuje zaznaczony wpis, bez zaznaczenia — wznowienie: „unpause”;
# 526 → „shutdown”, „menu true”; 527 → „missionrestart”; 487 → MmOptions (0x40cec0) nad grą.
# Etap 227 (R64): Input 0x405760 [kod] — po obsłudze okna (AfWindow::Input) zdarzenia 1 (klawisz wciśnięty),
# 3 (puszczony) i 6 (puszczenie przycisku myszy): zdarzenie 6 albo kod 0x1c (Enter) — wykonanie zaznaczonego wpisu
# (`+0x84`; bez zaznaczenia — „unpause”), także przy puszczeniu myszy poza wpisem; Esc (kod 1) przy wciśnięciu
# i puszczeniu — licznik `+0x98` (konstruktor 0x405542: 0), > 2 → zamknięcie i „unpause”. Menu otwiera wciśnięcie
# Esc w grze, więc jego puszczenie liczy się jako 1 — zamyka puszczenie drugiego Esc. Wciśnięcie lewym na wpisie
# zaznacza go (GadListboxEntry 0x10070ce0, zdarzenie 5). Strzałki — GadListbox::Input [kod, Etap 124].
# R / Q w menu — skróty portu [projekt własny].
class PauseWindow extends Control:
	var game
	var mouse := Vector2(-1, -1)
	var sel := -1
	var rows := []
	var opt: RefCounted = null      # MmOptions (scripts/gui_options.gd)
	func T(id: int, fb: String) -> String:
		return String(game.texts.get(str(id), fb))
	func _xf() -> Transform2D:
		texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
		return OaDisplay.fit_xform(size)   # ekran 640×480 dopasowany do okna (Etap 59)
	func entries() -> Array:
		var e := [["resume", T(528, "Resume game")], ["options", T(487, "Options")]]
		if game.dogfight == null:
			e.append(["restart", T(527, "Restart mission")])
		e.append(["exit", T(526, "Exit to mainmenu")])
		return e
	func open() -> void:
		# Etap 166: GadListbox::Attach woła Select(wpis, false) dla każdego dołączanego wpisu (0x10071386…0x1007138b),
		# a ImStandard dołącza 528 „Wznowienie gry” jako ostatni (na początek listy) — od otwarcia zaznaczony wpis 0
		# [kod]; zrzut menu Esc z Wine — „Wznowienie gry” podświetlone [pomiar]. Wcześniej port: bez zaznaczenia.
		sel = 0
		opt = null
		esc_count = 0
	var esc_count := 0   # +0x98
	func esc_event() -> void:   # wciśnięcie albo puszczenie Esc (0x40579f…0x4057e6)
		esc_count += 1
		if esc_count > 2:
			game._set_paused(false)
	func activate(i: int) -> void:
		var k: String = entries()[i][0] if i >= 0 else "resume"
		match k:
			"resume": game._set_paused(false)
			"restart": game._restart()
			"exit": game._to_campaign("main")
			"options":
				opt = preload("res://scripts/gui_options.gd").new(self)
				opt.reset()
		queue_redraw()
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouse:
			mouse = _xf().affine_inverse() * e.position
			queue_redraw()
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if opt:
				var r: String = opt.click(mouse, e.pressed)
				if r == "close":
					opt = null
				return
			if e.pressed:   # zaznaczenie wpisu pod kursorem (zdarzenie 5)
				for row in rows:
					if Rect2(row[1]).has_point(mouse):
						sel = row[0]
				return
			activate(sel)   # zdarzenie 6: wykonanie zaznaczonego (także poza wpisem) [kod]
	func key(e: InputEventKey) -> void:
		if opt:
			if not opt.key(e) and e.keycode == KEY_ESCAPE:
				opt = null
			queue_redraw()
			return
		var n := entries().size()
		match e.keycode:
			KEY_UP: sel = (n - 1) if sel <= 0 else sel - 1
			KEY_DOWN: sel = 0 if sel < 0 or sel >= n - 1 else sel + 1
			KEY_ENTER, KEY_KP_ENTER: activate(sel)
			KEY_ESCAPE: esc_event()
			KEY_R: game._restart()
			KEY_Q: game._to_campaign("main")
		queue_redraw()
	func _draw() -> void:
		var xf := _xf()
		OaUi.base_xform = xf
		draw_set_transform_matrix(xf)
		var C := OaUi.af_window(self, OaUi.af_centered(1, 300, 100), 300, 100, 1, T(2, "Airfix Dogfighter"), opt == null)
		var f := OaUi.font("typewriter")
		rows.clear()
		var y := 0.0
		var ents := entries()
		for i in ents.size():
			var r := Rect2(C + Vector2(0, y), Vector2(300, f.height + 1))
			if i == sel:
				OaUi._bar(self, r, opt == null)
			OaUi.af_text(self, r.position, ents[i][1], opt == null)
			rows.append([i, r])
			y += f.height + 1   # wysokość wpisu listy (Etap 87) [pomiar]
		if opt:
			opt.draw()
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		OaUi.base_xform = Transform2D.IDENTITY

class EndWindow extends Control:
	var game
	var mouse := Vector2(-1, -1)
	var down := ""
	# Etap 166: fokus na pierwszym przycisku od otwarcia — zrzut „Misja przegrana” z Wine („Powtórka misji” jasny,
	# drugi przyciemniony, kursor poza przyciskami) [pomiar]; konstruktor 0x405a90 nie ustawia fokusu wprost —
	# ForceActiveWindow (AfEngine 0x10047520) woła vtable +0x14 = AfWindow::LoadLayout(NULL, NULL) (0x10075120 — plik
	# układu okna) [kod]; port odtwarza zmierzony wynik (fokus na pierwszym przycisku) [pomiar]. Wcześniej port: oba
	# przyciemnione.
	var focus := "0"
	# liczniki GadCounter (Etap 89): wynik misji (+0x180, 7 cyfr w (18, 15), od 0) wpływa na wynik całkowity
	# (+0x184, 7 cyfr w (18, 43), od wyniku sprzed misji); wiersze listy (0x4069c0) dodawane po kolei, gdy licznik
	# poprzedniego wiersza dojdzie do celu, wiersze z liczbą 0 pomijane; wiersz 180×32: ikona (2, 0), liczba
	# (3 cyfry, (45, 11)), punkty za sztukę (4 cyfry, (88, 11)), razem (4 cyfry, (140, 11), od 0, Count(liczba·punkty),
	# wpływa na wynik misji, tło calcbar_pos / calcbar_neg w (−96, −1) względem licznika) [kod].
	var c_mission: OaUi.Counter = null
	var c_total: OaUi.Counter = null
	var rows: Array = []        # [nazwa, licznik liczby, licznik punktów, licznik razem]
	var row_i := 0
	func _xf() -> Transform2D:
		texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
		return OaDisplay.fit_xform(size)   # ekran 640×480 dopasowany do okna (Etap 59)
	func _C() -> Vector2:
		return OaUi.af_content(1, OaUi.af_centered(1, 450, 295))   # ramka AfWindow styl 1 (Etap 86)
	func _btn(i: int) -> Rect2:
		return Rect2(_C() + Vector2(0 if i == 0 else 218, 255), Vector2(232, 32))
	func _start() -> void:
		var sc: Dictionary = game.end_score
		var mission_total := int(sc.get("total", 0))
		c_total = OaUi.Counter.new(int(game.end_total_before), 7)   # wynik sprzed misji; Affect doda wynik misji
		c_mission = OaUi.Counter.new(0, 7)
		c_mission.affect = c_total
		rows.clear()
		row_i = 0
	func _process(delta: float) -> void:
		if not visible:
			c_mission = null
			return
		if c_mission == null:
			_start()
		var counts: Dictionary = game.end_score.get("counts", {})
		# następny wiersz, gdy licznik poprzedniego skończył (0x4069d6…0x4069ec) [kod]
		while row_i < game.SCORE_ROWS.size() and (rows.is_empty() or (rows[-1][3] as OaUi.Counter).done()):
			var r: Array = game.SCORE_ROWS[row_i]
			row_i += 1
			var k: int = counts.get(r[0], 0)
			if k == 0:
				continue
			var row_tot := OaUi.Counter.new(0, 4)
			row_tot.affect = c_mission
			row_tot.count(k * int(r[1]))
			rows.append([r[0], OaUi.Counter.new(k, 3), OaUi.Counter.new(int(r[1]), 4), row_tot])
			break
		for row in rows:
			for c in [row[1], row[2], row[3]]:
				(c as OaUi.Counter).step(delta)
		c_mission.step(delta)
		c_total.step(delta)
		queue_redraw()
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouse:
			mouse = _xf().affine_inverse() * e.position
			queue_redraw()
		# GadButton: zdarzenie przy puszczeniu LPM na przycisku wciśniętym wcześniej [kod]
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			for i in 2:
				if _btn(i).has_point(mouse):
					if e.pressed:
						down = str(i)
						focus = str(i)
					elif down == str(i):
						down = ""
						game._end_choice(i)
					return
			down = ""
	func _draw() -> void:
		if c_mission == null:
			return
		var xf := _xf()
		OaUi.base_xform = xf
		draw_set_transform_matrix(xf)
		var success: bool = String(game.result).contains("SUKCES")
		var T := func(id: int, fb: String) -> String: return String(game.texts.get(str(id), fb))
		OaUi.af_window(self, OaUi.af_centered(1, 450, 295), 450, 295, 1, T.call(529, "Misja wygrana") if success else T.call(530, "Misja przegrana"))
		var C := _C()
		# lista wyników: GadListbox (10, 10, 180×230), tło +0x70 = 0 (bez wypełnienia), wpisy 180×32 [kod];
		# Etap 166: z paskiem GadVertiDragbar (0x405e08, długość 100, lista +0x78) [kod] — ramka i pasek jak
		# af_listbox (zrzut „Misja przegrana” z Wine: pasek i podświetlony wiersz) [pomiar]
		# zaznaczenie: lista ma +0x8f = 1 (0x405e32), więc Attach dopisuje wiersz na końcu i woła Select(wiersz, true)
		# (0x10071332…0x1007144b) — zaznaczony ostatni dodany wiersz, lista przewinięta do niego [kod]
		var sel := rows.size() - 1
		var vis := int(230 / 32)
		var first := maxi(0, sel - vis + 1)
		OaUi.af_listbox(self, C + Vector2(10, 10), 180, 230, rows.map(func(_r): return ""), sel, first, true, 32.0, 0)
		var L: Vector2 = OaUi.af_content(2, C + Vector2(10, 10))
		var y := 0.0
		for row in rows.slice(first):
			if y + 32 > 230:
				break
			var R := L + Vector2(0, y)
			# kolejność rysowania (Etap 254) [kod]: wiersz tworzy ikonę, liczbę, punkty, razem (0x406a7e…0x406b8b);
			# konstruktor AfWindow dopisuje dziecko na początek listy (AfEngine 0x10073d35…0x10073d3f), RenderWindow
			# rysuje od głowy (0x10074b12…0x10074b3f) — razem (z tłem calcbar), punkty, liczba, ikona
			OaUi.af_counter(self, R + Vector2(140, 11), row[3], "calcbar_pos", "calcbar_neg", "", Vector2(-96, -1))
			OaUi.af_counter(self, R + Vector2(88, 11), row[2])
			OaUi.af_counter(self, R + Vector2(45, 11), row[1])
			var ic := OaUi.tex("Graphics/frontend/missionsuccess/" + String(row[0]))
			if ic:
				draw_texture(ic, R + Vector2(2, 0))
			y += 32
		var A := OaUi.af_window(self, C + Vector2(230, 10), 200, 150, 2, "", true, 0x7f101010)
		OaUi.af_text(self, A + Vector2(10, 10), T.call(533, "Osiągnięcia:"))
		if success:
			var yy := 30.0
			for pair in [["newmedal", 534, "Nowy medal."], ["newweapon", 535, "Nowa broń."], ["newaircraft", 536, "Nowy samolot."]]:
				if String(game.console_vars.get(pair[0], "")).to_lower() == "true" or (pair[0] == "newmedal" and not game.medals.is_empty()):
					var ic := OaUi.tex("Graphics/frontend/missionsuccess/" + String(pair[0]))
					if ic:
						draw_texture(ic, A + Vector2(2, yy))
					OaUi.af_text(self, A + Vector2(40, yy + 11), T.call(pair[1], pair[2]))
					yy += 32
		var B := OaUi.af_window(self, C + Vector2(230, 180), 200, 60, 2, "", true, 0x7f101010)
		OaUi.af_text(self, B + Vector2(10, 3), T.call(532, "Wynik misji:"))
		OaUi.af_counter(self, B + Vector2(18, 15), c_mission, "scorebar_pos", "scorebar_neg", "scorebar_end",
			Vector2(-9, -1), Vector2(55, -1))
		OaUi.af_text(self, B + Vector2(10, 31), T.call(531, "Wynik całkowity:"))
		OaUi.af_counter(self, B + Vector2(18, 43), c_total, "scorebar_pos", "scorebar_neg", "scorebar_end",
			Vector2(-9, -1), Vector2(55, -1))
		var push := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		OaUi.af_button(self, _btn(0).position, 232, T.call(419, "Kontynuuj kampanię") if success else T.call(422, "Powtórka misji"), push and down == "0" and _btn(0).has_point(mouse), focus == "0")
		OaUi.af_button(self, _btn(1).position, 232, T.call(72, "Wyjście do głównego menu"), push and down == "1" and _btn(1).has_point(mouse), focus == "1")
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		OaUi.base_xform = Transform2D.IDENTITY
