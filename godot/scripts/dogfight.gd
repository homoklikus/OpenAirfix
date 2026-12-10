# OpenAirfix — tryb Pojedynek (Dogfight.mode) z botami (Etap 72) i grą sieciową (Etap 193, scripts/net_game.gd).
#
# Odtworzone z Game\Modes\Dogfight.mode (vtable 0x100042e0) [kod]:
# - poziom: Game\Missions\Multiplayer.afs (#include "@userlevel", obiekt Multiplayer dziedziczy LevelData
#   z User\Save\Levels\<poziom>.afs) — ładowanie w mission_game._start_mission;
# - Refresh 0x10001330: co sekundę limit czasu dogfight_timelimit (minuty·60·1000 ms) → tekst 152, koniec gry
#   (+0x568) i okno statusu (showInfo 0x10001050); bez pojazdu lokalnego gracza podpowiedzi 171 i 172;
#   lista modeli do wyboru (AIRCRAFT_LIST niżej, w kolejności z kodu);
# - dołączenie do gry: z dogfight_teamplay drużyna = właściwość 8 typu samolotu (1 alianci, 3 Oś), komunikat
#   157 z nazwą strony 155/154/156; bez gry zespołowej drużyna = numer gracza + 10 (0x10001cfc: add eax,0xa),
#   komunikat 158 [kod; import 0x100040cc = NfPlayer::GetID (+0x2c), ID = pierwsze wolne miejsce tablicy 240 graczy
#   serwera (AfEngine 0x1005c020) — gracz lokalny 0, kolejni po kolei; Etap 167, OQ 38 ✅];
# - ProcessPlayerEvent 0x10001ff0: pojawienie gracza lokalnego; GetStartPosition 0x10002360: losowa pozycja
#   z AddStartPos (bez nich — węzeł „<pokój>_import_cam” / „<pokój>_aim”, Etap 115: _fallback_start);
# - ProcessEvent 0x93 (zabity aktor): dogfight_fraglimit > 0 i liczba zestrzeleń gracza (+0x38) ≥ limit →
#   tekst 153, koniec gry i okno statusu;
# - AfVehicle 0x100208f3…: sprawca i ofiara są graczami i to różni gracze → zdarzenie 0x1e (zestrzelenie
#   +0x38) dla sprawcy; ofiara-gracz → 0x23 (śmierć +0x50); bez sprawdzania drużyny [kod].
# Projekt własny (oryginał nie ma botów w pojedynku — tylko gracze sieciowi) [uproszczenie]:
# - boty = samoloty z pilotem AI (air_ai.gd) i własnym wpisem gracza; odradzają się 3 s po zniszczeniu
#   z losowym modelem z listy w losowej pozycji startowej;
# - gracz lokalny może pojawić się ponownie po zniknięciu wraku (rozbicie: NfActor::Kill / zdarzenie 0x33,
#   AirCraft 0x10003b0a…0x10003b40) — Refresh pokazuje 171/172 dopiero bez pojazdu lokalnego gracza [kod, Etap 167].
# Etap 78: okno „Ustawienia gracza” (gui_player_settings.gd, GuiMultiplayer) w stanie 0, podpowiedzi 171/172
# w stanie 2; broń dodatkowa w stanie 2 otwiera okno ponownie (ProcessPlayerEvent 0x10001ff0) [kod].
extends Node

const Settings := preload("res://scripts/gui_player_settings.gd")

const AIRCRAFT_LIST := ["AcMustang", "AcHurricane", "AcSpitfire", "AcDauntless", "AcTyphoon", "AcHellcat",
	"AcBlackWidow", "AcStuka", "AcBf109", "AcFw190", "AcFiatG50", "AcZero", "AcKomet", "AcMe262"]
# właściwość 8 typu (typeCreate AirCraft.type, work/research/aircraft_types.md) [kod]
const TYPE_TEAM := {"AcMustang": 1, "AcHellcat": 1, "AcDauntless": 1, "AcZero": 3, "AcStuka": 3, "AcBf109": 3,
	"AcFw190": 3, "AcMe262": 3, "AcFiatG50": 3, "AcSpitfire": 1, "AcHurricane": 1, "AcTyphoon": 1,
	"AcBlackWidow": 1, "AcKomet": 3}
const BOT_RESPAWN := 3.0      # [projekt własny]

var game: Node3D
var level := ""
var teamplay := false
var fraglimit := 0
var timelimit := 0.0          # minuty
var players := []             # {name, type, team, frags, deaths, uid, bot, dead_t}
var model_i := 0
var player_list: Array = []   # modele gracza i botów: AIRCRAFT_LIST (+ maszyny Rozszerzonej bez sieci, Etap 289 / 290)
var over := false
var _sec_acc := 0.0
var _round_t0 := 0.0          # Etap 241: początek rundy — time_reset dla limitu czasu [uproszczenie: zegar gry płynie dalej]
var _fire_prev := true        # wymaga puszczenia przycisku po starcie
var _fire2_prev := true
var lbl_prompt: Label
var status_win: Control
var settings: Control         # GuiMultiplayer
var state := 0                # +0x560: 0 — okno ustawień, 2 — wybrano model [kod]
var net: OaNetGame = null     # Etap 193: gra sieciowa (serwer albo klient); players[i]["net"] = numer gracza sieciowego
var _net_applying := false
var _spawn_req_t := -100.0   # czas ostatniej prośby o pojawienie (0x17)

func setup(g: Node3D, lvl: String, bots: int, frag_lim: int, time_lim: float, team: bool, ptype: String,
		pname: String) -> void:
	game = g
	level = lvl
	teamplay = team
	fraglimit = frag_lim
	timelimit = time_lim
	player_list = AIRCRAFT_LIST.duplicate()
	if g.net_mode == "":   # Etap 289 (E8): maszyny Rozszerzonej tylko bez sieci [rozszerzenie]
		player_list.append_array(OaExtAircraft.types())
	model_i = max(0, player_list.find(ptype))
	players.append({"name": pname, "type": player_list[model_i], "team": 0, "frags": 0, "deaths": 0, "uid": 0,
		"bot": false, "dead_t": -1.0, "joined": false, "net": 0})
	if g.net_mode == "join":
		bots = 0   # klient bez botów; Etap 284 (E6) [rozszerzenie]: boty u serwera (oryginał: tylko gracze, Dogfight.mode)
		           # — rozsyłane klientom jak samoloty skryptu bez gracza (0x89 0xfe…, net_game._server_actors_scan)
	if g.net_mode != "":
		net = OaNetGame.new()
		net.df = self
		net.game = g
		OaNetEvent.polish = g.language == "Polski"   # napisy sieci w tablicy znaków pakietu językowego
		net.process_mode = Node.PROCESS_MODE_ALWAYS   # sieć działa też w pauzie (inaczej zerwanie po 10 s)
		net.log_events = OS.has_environment("OA_NET_LOG")
		add_child(net)
		var ok := false
		if g.net_mode == "host":
			ok = net.host(g.net_port, g.net_gamename if g.net_gamename != "" else pname, lvl, g.net_max)
			players[0]["net"] = 1
			if ok:
				_connected_msg.call_deferred()
		else:
			ok = net.join(g.net_addr, g.net_port)
		if not ok:
			g._push_msg(net.status, 10.0)
	for i in bots:
		var bt: String = player_list[OaRand.rand() % player_list.size()]
		if OS.has_environment("OA_DF_BOT_TYPE") and i % 2 == 0:   # test Etapu 290: co drugi bot tego typu
			bt = OS.get_environment("OA_DF_BOT_TYPE")
		players.append({"name": "Bot %d" % (i + 1), "type": bt, "team": 0,
			"frags": 0, "deaths": 0, "uid": 0, "bot": true, "dead_t": 0.0, "joined": false, "net": 0})
	game._log("pojedynek: poziom %s, botów %d, limit zestrzeleń %d, limit czasu %.1f min, gra zespołowa %s" % [
		lvl, bots, frag_lim, time_lim, team])
	lbl_prompt = Label.new()
	lbl_prompt.add_theme_font_size_override("font_size", 20)
	lbl_prompt.add_theme_color_override("font_outline_color", Color.BLACK)
	lbl_prompt.add_theme_constant_override("outline_size", 8)
	lbl_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	lbl_prompt.position = Vector2(0, -150)
	lbl_prompt.size = Vector2(0, 60)
	lbl_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	g.hud.add_child(lbl_prompt)
	status_win = StatusWindow.new()
	status_win.df = self
	status_win.set_anchors_preset(Control.PRESET_FULL_RECT)
	status_win.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_win.visible = false
	g.hud.add_child(status_win)
	if OS.has_environment("OA_DF_STATUSTEST"):
		_status_test.call_deferred()
	if g.autopilot == "dogfight" or OS.has_environment("OA_DF_SPAWN_IDLE"):   # OA_DF_SPAWN_IDLE: pojawienie bez lotu (test R13, Etap 210)
		state = 2                 # test bez okna (autopilot) [projekt własny]
	elif g.df_skip_settings:
		# Etap 299 (E10): maszyna wybrana przed startem na ekranie „Pojedynek” — od razu jak po „Graj!” [rozszerzenie]
		on_settings_closed.call_deferred(String(players[0]["type"]))
	else:
		settings = Settings.new()
		g.hud.add_child(settings)
		settings.setup(self, player_list)

# Graj! — okno zamknięte: playertype do serwera, stan 2 (0x10001a36…0x10001b27) [kod]
func on_settings_closed(ptype: String) -> void:
	var i := player_list.find(ptype)
	if i >= 0:
		model_i = i
		players[0]["type"] = ptype
		# Etap 209: „playertype” → 0x12 PLAYER_TYPE_CHANGE {typ, id} do 0xf0000000 przez SendToServer (AfEngine 0x1004972b);
		# klient oryginału wysyła je po „Graj!” [kod + pomiar Etapów 199 / 205]
		if net and not net.is_server and net.joined:
			net.send(OaNetEvent.string_int_event(0x12, 0xf0000000, ptype, int(net.my_type_ids.get(ptype, i))), true, 0)
	state = 2
	_fire_prev = true
	_fire2_prev = true
	game._log("pojedynek: ustawienia gracza zamknięte (Graj!) — %s, %s; stan 2" % [ptype, Controls.get_var("playerskin", "")])

func _t(id: int, fb: String) -> String:
	return String(game.texts.get(str(id), fb))

func _pl() -> bool:
	return game.language == "Polski"

# drużyna przy dołączeniu (0x10001b7d…0x10001d9b) [kod]
func team_for(p: Dictionary, idx: int) -> int:
	if teamplay:
		return int(TYPE_TEAM.get(p["type"], 0))
	# numer gracza + 10; w sieci numer gracza sieciowego (ten sam na wszystkich komputerach — jak NfPlayer::GetID)
	return (int(p["net"]) if net else idx) + 10

func _join(p: Dictionary, idx: int) -> void:
	p["team"] = team_for(p, idx)
	if p["joined"]:
		return
	p["joined"] = true
	# Etap 207 [kod Dogfight.mode 0x10001bfd…0x10001c88]: nazwa strony to stałe angielskie „Axis” / „Allied” /
	# „Neutral” (0x100070a8 / a0 / 98), nie teksty 154–156; komunikat 0x8 do 0xfe tworzy maszyna dołączającego gracza
	# (Process + wysyłka) — u pozostałych przychodzi z sieci (pomiar: klient oryginału wysłał „… do sił Allied.”)
	if net and idx != 0:
		return
	var msg: String
	if teamplay:
		var side := "Axis" if p["team"] == 3 else ("Allied" if p["team"] == 1 else "Neutral")
		msg = _t(157, "%s joined the %s forces.") % [p["name"], side]
	else:
		msg = _t(158, "%s joined the game.") % p["name"]
	game._push_msg(msg, 5.0)
	game._log("Message: " + msg)
	if net and net.joined:
		net.send(OaNetEvent.string_event(0x08, 0xfe000000, msg), true, 0, true)

func _start_pos() -> Array:
	var sp: Array = game.start_positions
	if sp.is_empty() or OS.has_environment("OA_DF_NOSTART"):   # OA_DF_NOSTART — test pozycji bez AddStartPos
		var fb := _fallback_start()
		if OS.has_environment("OA_DF_NOSTART"):
			game._log("pozycja startowa bez AddStartPos: %s" % [fb])
		return fb
	# GetStartPosition (0x10002360): losowa pozycja [kod]; pozycje zajęte przez inny żywy samolot (< 2 j.) pomijane,
	# bo w prototypie pojawia się kilka pojazdów naraz w tej samej klatce [projekt własny]
	var order := range(sp.size())
	order.shuffle()
	if OS.has_environment("OA_DF_START_ROOM"):   # test R13 (Etap 211): tylko pozycje startowe w podanym pokoju [test]
		order = order.filter(func(i): return String(sp[i][0]).to_lower() == OS.get_environment("OA_DF_START_ROOM").to_lower())
		if OS.has_environment("OA_DF_START_I") and not order.is_empty():
			order.sort()
			order = [order[int(OS.get_environment("OA_DF_START_I")) % order.size()]]
		for i in order:
			print("start pokój testu: %d %s" % [i, str(OaMission.game_position(sp[i][1]))])
	for i in order:
		var gp := OaMission.game_position(sp[i][1])
		var free := true
		for u in game.actors:
			var a: Dictionary = game.actors[u]
			if a["alive"] and a["node"] is OaAircraft and (a["node"] as Node3D).global_position.distance_to(gp) < 2.0:
				free = false
				break
		if free:
			return sp[i]
	return sp[order[0]]

# GetStartPosition bez AddStartPos (Dogfight.mode 0x10002377…0x10002546) [kod, Etap 115]: pokoje od GetFirstRoom
# (GetNextRoom), w każdym pierwszy węzeł CcNull o nazwie „<pokój>_import_cam” (_stricmp), a gdy go brak —
# „<pokój>_aim”; położenie węzła w świecie (+0x84), orientacja jednostkowa, pokój węzła. Bez takiego węzła —
# (0, 0, 0) i pokój +0x74. Kolejność pokoi listy CcWorld: CreateRoom → konstruktor CcRoom (Cc 0x100112e0…0x10011326)
# dopisuje pokój na początek (+0x78 świata), a LoadSceneCcf (0x10027aa5…0x10027ae0) tworzy pokoje w kolejności chunków
# 0x1100 — GetFirstRoom daje więc ostatni pokój pliku [kod, Etap 257]. Port: pokoje świata kolizji (kolejność pliku CCF)
# od końca; bez nich — drzewo poziomu.
func _fallback_start() -> Array:
	var lr: Node = game.level_root
	var wc = game.world_collision
	if lr and wc is Dictionary and wc.has("rooms"):
		var names: Array = (wc["rooms"] as Array).duplicate()
		names.reverse()
		for rn in names:
			for suffix in ["_import_cam", "_aim"]:
				var n := lr.find_child(String(rn) + suffix, true, false) as Node3D
				if n:
					var gp := n.global_position
					return [String(rn), Vector3(gp.x, gp.y, -gp.z), Vector3()]
		return ["", Vector3(), Vector3()]
	var rooms_node: Node = lr.get_node_or_null("Rooms") if lr else null
	if rooms_node:
		for r in rooms_node.get_children():
			for suffix in ["_import_cam", "_aim"]:
				var n := r.find_child(String(r.name) + suffix, true, false) as Node3D
				if n == null and lr:
					n = lr.find_child(String(r.name) + suffix, true, false) as Node3D
				if n:
					var gp := n.global_position
					return [String(r.name), Vector3(gp.x, gp.y, -gp.z), Vector3()]
	return ["", Vector3(), Vector3()]

# Etap 197: w grze sieciowej klient prosi serwer o pozycję (0x17 → 0x18, net_spawn_at); serwer pojawia się sam
func _spawn(idx: int, at := {}) -> void:
	var p: Dictionary = players[idx]
	if idx == 0 and net and not net.is_server and at.is_empty():
		if game.time - _spawn_req_t > 5.0:   # ponowienie prośby po 5 s bez odpowiedzi [projekt własny]
			_spawn_req_t = game.time
			net.request_spawn()
		return
	if teamplay or not p["joined"]:
		_join(p, idx)
	var sp: Array = [String(at["room"]), Vector3(), Vector3()] if not at.is_empty() else _start_pos()
	var uid: int = game.create_actor(p["type"], "" if not p["bot"] else p["name"], sp[0], sp[1], sp[2])   # Etap 156: obrót o π w create_actor
	game.by_name.erase("")
	if not at.is_empty():
		game.actors[uid]["node"].global_transform = Transform3D(at["basis"], at["pos"])
		if game.actors[uid]["node"] is OaAircraft:
			game.aircraft_room_sync(game.actors[uid]["node"], String(at["room"]))
	var a: Dictionary = game.actors[uid]
	a["team"] = p["team"]
	a["df_player"] = idx
	a["tp_grace"] = game.time + 0.5
	p["uid"] = uid
	p["dead_t"] = -1.0
	if p["bot"]:
		# jak działa w poziomach użytkownika (AISetAggression/AISetAttackPrio) [projekt własny]
		game.afs_call("AISetAggression", [uid, 100], 0)
		game.afs_call("AISetAttackPrio", [uid, 50], 0)
		game.afs_call("AIActivate", [uid], 0)
		# kamuflaż bota losowy (gracze sieciowi mieliby własne playerskin) [projekt własny]
		var sk: Array = game.Skins.skins_for(p["type"])
		game.Skins.apply_skin(a["node"].get_child(0), p["type"], sk[OaRand.rand() % sk.size()])
	else:
		if game.player_uid and game.actors.has(game.player_uid):
			game.actors[game.player_uid]["kind"] = "air"   # wrak poprzedniego pojazdu gracza
		game.player_uid = uid
		a["kind"] = "player"
		a.erase("airai")
		if a["node"] is OaAircraft:
			a["node"].player_owned = true   # Etap 214: pojazd gracza (NfActor +0x84)
		a["weapons"] = {"MGun": 250}   # AirCraft Initialize (0x100022db) [kod]
		a["node"].simulate = true
		a["node"].fuel_use = true
		game.spawned_fired = false
		game.apply_player_look(uid)
		if net:
			p["skin"] = Controls.get_var("playerskin", "default")
			if not net.is_server and game.effects:
				game.effects.remove_tails(uid)   # samolot klienta: ogony tylko od serwera (AirCraft 0x10002300) [kod]
			net.announce_spawn(uid)
			# OA_NET_TEST_GIVE=<broń>: test — samolot dostaje broń dodatkową przy pojawieniu i ogłasza ją jak po 0x42 [test]
			if OS.has_environment("OA_NET_TEST_GIVE") and game.weapons.WEAPONS.has(OS.get_environment("OA_NET_TEST_GIVE")):
				var gk := OS.get_environment("OA_NET_TEST_GIVE")
				game.weapons.add_ammo(uid, gk, int(game.weapons.WEAPONS[gk]["portion"]))
				game.actors[uid]["secondary"] = gk
				net.announce_weapon(uid, gk)
	game._log("pojedynek: %s pojawia się jako %s w %s (drużyna %d) poz=%s" % [p["name"], p["type"], sp[0], p["team"], str((a["node"] as Node3D).global_position)])

# zestrzelenie (AfVehicle 0x100208f3…) [kod]; wywoływane z mission_game._kill
func on_kill(uid: int, killer: int) -> void:
	if over or not game.actors.has(uid):
		return
	if net:
		# Etap 200: zniszczenie własnego samolotu — 0x33 i DELUID (zawsze, także po 0x84 od serwera) [pomiar]; zdarzenia
		# wyniku 0x1c / 0x1e / 0x23 rozsyła ta maszyna, która wykryła zniszczenie (AfVehicle 0x100208ad…) [kod] — po 0x84
		# zrobił to już serwer (_net_applying); serwer liczy też zniszczenia kukieł (mission_game.damage → net_kill)
		# Etap 202 [pomiar]: serwer oryginału liczy zniszczenie pojazdu klienta sam (Destroy po 0x33 albo po obrażeniach) —
		# gdy port wysyłał też 0x23, śmierci gracza w pamięci serwera rosły podwójnie (4 przy 2 zniszczeniach); klient
		# oryginału też wysyła tylko 0x33 + DELUID. Ofiara nie dostaje od serwera 0x23 — liczy u siebie (bez sieci).
		if uid == int(players[0]["uid"]):
			net.send_own_destroyed(uid)
			var ki0: int = game.actors[killer].get("df_player", -1) if killer and game.actors.has(killer) else -1
			if net.is_server:
				_net_death(0, ki0, uid)
			else:
				_net_death_local(0, ki0, uid)
		elif net.is_server:
			_net_bot_death(uid, killer)   # a server bot has no network player, so the branch above never counted it
		return
	var vi: int = game.actors[uid].get("df_player", -1)
	var ki: int = game.actors[killer].get("df_player", -1) if killer and game.actors.has(killer) else -1
	# 0x10020902…0x10020916: bez gracza-ofiary (0xfe000000) skok do 0x10020b8e — zniszczenie działa czy innego
	# pojazdu bez gracza nie liczy się jako zestrzelenie [kod]
	if ki >= 0 and vi >= 0 and ki != vi:
		players[ki]["frags"] += 1
		if ki == 0:
			_roster_add("PKIL")
	if vi >= 0:
		players[vi]["deaths"] += 1
		players[vi]["dead_t"] = game.time
		if vi == 0:
			_roster_add("PDEA")
	_kill_message(uid, vi, ki)
	_check_lives()
	if over:
		return
	game._log("pojedynek: zniszczony %s, sprawca %s; wynik %s" % [players[vi]["name"] if vi >= 0 else game.actors[uid]["name"],
		players[ki]["name"] if ki >= 0 else (String(game.actors[killer]["name"]) if killer and game.actors.has(killer) else "—"), _score_line()])
	# ProcessEvent 0x93: limit zestrzeleń (0x100021xx) [kod]
	if fraglimit > 0:
		for p in players:
			if int(p["frags"]) >= fraglimit:
				_end(153, "Fraglimit hit.")
				return

# Komunikat zestrzelenia (AfVehicle 0x10020bbe…0x10020da5) [kod]: gdy ofiara i sprawca są graczami (0x1005bf80
# z identyfikatora >> 24 ≠ 0); tekst wg zdrowia ofiary po trafieniu (+0x98): > −2 → 134, > −4 → 135, > −6 → 136,
# > −8 → 137, inaczej 138 (stałe 0x1007dc7c…0x1007dc70); sprintf(tekst, nazwa ofiary, nazwa sprawcy albo 133
# „siebie samego”, gdy to ten sam gracz); zdarzenie 8 (cel 0xfe000000 → tryb gry NfMain +0x654) do wszystkich.
# Dogfight.mode ProcessEvent 0x10002082…0x100020d9: zdarzenie 8 → AddMessage(tekst +0x11, 2, 5 s) [kod, Etap 257].
func _kill_message(uid: int, vi: int, ki: int) -> String:
	if vi < 0 or ki < 0:
		return ""
	var h := float(game.actors[uid]["health"])
	var id := 134 if h > -2.0 else (135 if h > -4.0 else (136 if h > -6.0 else (137 if h > -8.0 else 138)))
	var fb: String = ["%s was shot down by %s.", "%s was blasted out of the sky by %s.", "%s was destroyed by %s.",
		"%s was grounded by %s.", "%s was annihilated by %s."][id - 134]
	var killer_name: String = _t(133, "himself") if ki == vi else String(players[ki]["name"])
	var msg := _t(id, fb) % [players[vi]["name"], killer_name]
	game._push_msg(msg, 5.0)
	game._log("Message(%d): %s" % [id, msg])
	return msg

# NfPlayer::ProcessEvent (AfEngine 0x100584b0, tablica 0x1005a2a0/0x1005a220) [kod]: 0x1e — zestrzelenia +0x38 += 1
# (0x1005918e), 0x23 — śmierci +0x50 += 1 (0x10059269); dla gracza lokalnego (0x10038910 = ten gracz) od razu
# blok profilu PKIL / PDEA += 1 (profil NfMain +0x5f8: odczyt 0x10038830, usunięcie bloku, nowy blok 4 bajty).
# 0x1c — punkty +0x34 += wartość (±1, AfVehicle 0x100208ad), 0x1d — synchronizacja +0x38/+0x50 z serwera.
# Prototyp zapisuje profil od razu, tylko z --pilot= (jak zapis po misji, Etap 51).
func _roster_add(id: String) -> void:
	var pn: String = game.pilot_name
	if pn == "":
		return
	var R = load("res://scripts/roster.gd").new()
	var path := "user://Rosters/%s.roster" % pn
	if not R.load_file(path):
		return
	R.set_int(id, R.get_int(id) + 1)
	R.save_file(path)
	game._log("profil %s: %s = %d" % [pn, id, R.get_int(id)])

func bot_uids() -> Array:
	var out := []
	for p in players:
		if p["bot"] and p["uid"]:
			out.append(p["uid"])
	return out

func _score_line() -> String:
	return ", ".join(players.map(func(p): return "%s %d/%d" % [p["name"], p["frags"], p["deaths"]]))

func _end(id: int, fb: String) -> void:
	if over:
		return
	over = true
	if settings:
		settings.visible = false
	var t := _t(id, fb)
	game._push_msg(t, 7.0)
	game._log("Message(%d): %s" % [id, t])
	game.result = t
	game._log("WYNIK: pojedynek — " + _score_line())
	# Etap 202: serwer rozsyła komunikat końca 0x8 do 0xfe (Dogfight.mode 0x10002186…0x10002204: NfEventString →
	# Process + Broadcast) [kod]; klient kończy grę po tym komunikacie [projekt własny — klient sam limitu nie sprawdza]
	if net and net.is_server:
		net.send(OaNetEvent.string_event(0x08, 0xfe000000, t), true, 0, true)

# okno statusu widoczne po końcu gry (showInfo) i pod poleceniem „status” (Tab) [projekt własny: w oryginale
# showInfo wołają tylko limity 0x100014e7 / 0x1000220a / 0x100022e9]
func update_status_window(show: bool) -> void:
	status_win.visible = show
	# okno przyjmuje mysz tylko gdy widoczne (lista z zaznaczaniem, Etap 125)
	status_win.mouse_filter = Control.MOUSE_FILTER_STOP if show else Control.MOUSE_FILTER_IGNORE
	if show:
		status_win.queue_redraw()

# test listy okna statusu (Etap 125): OA_DF_STATUSTEST=1 — po pojawieniu się botów klik w wiersz, kółko, strzałka
func _status_test() -> void:
	for i in 30:
		await get_tree().process_frame
	game.show_status = true            # jak polecenie „status” — HUD co klatkę pokazuje okno
	update_status_window(true)
	await get_tree().process_frame
	await get_tree().process_frame
	var sw = status_win
	var lb: Dictionary = sw.lb
	var n: int = sorted_rows().size()
	var ok := lb.has("rows") and n >= 2 and (lb["rows"] as Array).size() >= 2
	if ok:
		sw.click(Rect2(lb["rows"][1][1]).get_center())
		var s_click: int = sw.sel
		var wv := InputEventMouseButton.new(); wv.button_index = MOUSE_BUTTON_WHEEL_UP; wv.pressed = true
		wv.position = OaDisplay.fit_xform(sw.size) * Rect2(lb["area"]).get_center()
		sw._gui_input(wv)
		var s_wheel: int = sw.sel
		sw.click(Rect2(lb["down"]).get_center())
		ok = s_click == 1 and s_wheel == 0 and sw.sel == 1
		game._log("TEST okna statusu: wiersze %d, klik → %d, kółko w górę → %d, strzałka w dół → %d" % [n, s_click, s_wheel, sw.sel])
	game._log("TEST okna statusu: %s" % ("OK" if ok else "BŁĄD"))
	if OS.has_environment("OA_SHOT"):
		if settings:
			settings.visible = false   # okno ustawień gracza (stan 0) zasłania okno statusu — tylko do zrzutu
		sw.queue_redraw()
		await get_tree().process_frame
		await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("OA_SHOT"))
	game.show_status = false
	update_status_window(false)

# wiersze okna w kolejności klucza „%04d%04d” (zestrzelenia, 9999 − śmierci) malejąco (0x10003271…) [kod]
func sorted_rows() -> Array:
	var rows := players.duplicate()
	rows.sort_custom(func(a, b): return "%04d%04d" % [a["frags"], 9999 - int(a["deaths"])] > "%04d%04d" % [b["frags"], 9999 - int(b["deaths"])])
	return rows

# okno statusu (showInfo 0x10001050): Pseudonim / Wygrane / Porażki (165–167) — tekstowo (log, testy)
func status_text() -> String:
	var rows := players.duplicate()
	rows.sort_custom(func(a, b): return a["frags"] > b["frags"] or (a["frags"] == b["frags"] and a["deaths"] < b["deaths"]))
	var s := _t(165, "Dogfight Status") + "\n\n" + "%-18s %s\n" % [_t(166, "Nickname"), _t(167, "Kills / Deaths")]
	for p in rows:
		var side := ""
		if teamplay:
			side = "  (%s)" % (_t(154, "Axis") if p["team"] == 3 else _t(155, "Allies"))
		s += "%-18s %d / %d%s\n" % [p["name"], p["frags"], p["deaths"], side]
	if over:
		s += "\n" + String(game.result) + "\n\n[Enter] — od nowa   [Esc] — menu główne"
	return s

func step(delta: float) -> void:
	if over:
		lbl_prompt.text = ""
		# Etap 241: nowa runda u serwera (Refresh Dogfight.mode 0x10001dd8…, tylko NfServer::IsLocal) — gdy wszyscy
		# gracze aktywni (+0x28) [kod]
		if net and net.is_server and net.all_players_active():
			_round_restart_server()
		return
	# limit czasu co sekundę (Refresh 0x10001330…) [kod]; Etap 210: tylko u serwera — warunek NfServer::IsLocal
	# (import 0x10004130, 0x10001373); klient kończy grę po komunikacie 152 od serwera (net_message)
	_sec_acc += delta
	if _sec_acc >= 1.0:
		_sec_acc -= 1.0
		if timelimit > 0.0 and (net == null or net.is_server) and (game.time - _round_t0) * 1000.0 >= timelimit * 60.0 * 1000.0:
			_end(152, "Timelimit hit.")
			return
	for i in range(1, players.size()):
		var p: Dictionary = players[i]
		if not p["bot"]:
			continue   # gracze sieciowi pojawiają się sami (EVENT_SPAWNED)
		if float(p["dead_t"]) >= 0.0 and game.time - float(p["dead_t"]) >= (BOT_RESPAWN if p["uid"] else 0.0) and not is_out(p):
			if p["uid"]:
				p["type"] = player_list[OaRand.rand() % player_list.size()]
			_spawn(i)
	var me: Dictionary = players[0]
	if net and not net.joined:
		lbl_prompt.text = net.status
		return
	var alive: bool = me["uid"] != 0 and game.actors.has(me["uid"]) and game.actors[me["uid"]]["alive"]
	if net and alive and OS.has_environment("OA_NET_TEST_SHOOT"):
		_net_test_shoot(delta)
	if net and net.is_server and OS.has_environment("OA_NET_TEST_PICKUP"):
		_net_test_pickup()
	if net and net.is_server and OS.has_environment("OA_NET_TEST_IA"):
		# test: serwer przełącza obiekty z listy co 5 s (przełącznik / drzwi) — 0xbd / 0xbe do klientów [test]
		var k5 := int(game.time / 5.0)
		if k5 != int(get_meta("ia_k", -1)):
			set_meta("ia_k", k5)
			for nm in OS.get_environment("OA_NET_TEST_IA").split(",", false):
				var iu := int(game.by_name.get(String(nm).to_lower(), 0))
				if iu and game.actors.has(iu) and String(game.actors[iu]["type"]) == "IaWindow":
					if game.interactives:
						game.interactives._window_damage(iu, 1e9, 0)   # szyba: rozbicie u serwera [test]
				elif iu and game.actors.has(iu):
					game._set_door(game.actors[iu], not game.actors[iu]["open"], false)
					game._log("test: obiekt %s → %s" % [nm, "otwarty" if game.actors[iu]["open"] else "zamknięty"])
	if net and not net.is_server and alive and OS.has_environment("OA_NET_TEST_SELFDMG") and not has_meta("selfdmg"):
		set_meta("selfdmg", true)   # test Etapu 210: obrażenia własnego samolotu klienta → 0x7d do serwera [test]
		game.damage(game.player_uid, OS.get_environment("OA_NET_TEST_SELFDMG").to_float(), 0)
	if net and net.is_server and alive and OS.has_environment("OA_NET_TEST_PARK"):
		_net_test_park(OS.get_environment("OA_NET_TEST_PARK").to_float())
	if net and alive and OS.has_environment("OA_NET_TEST_AIM"):
		_net_test_aim(OS.get_environment("OA_NET_TEST_AIM"))
	var fire := Controls.held("+primattack") or (Controls.mouse_flight and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))
	var fire2 := Controls.held("+secattack") or (Controls.mouse_flight and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	if (game.autopilot == "dogfight" or OS.has_environment("OA_DF_SPAWN_IDLE")) and not alive:
		fire = true   # test: pojawienie bez klawiatury
		_fire_prev = false
	if state == 0:
		lbl_prompt.text = ""
		if settings and not settings.visible and not settings.loading:
			settings.open()
	elif alive:
		lbl_prompt.text = ""
	else:
		# Etap 167: gotowość, gdy pojazd gracza zniknął (wrak rozbity — mission_game._wreck_watch chowa węzeł); wcześniej
		# stałe 2 s od zestrzelenia (dawne uproszczenie)
		var ready: bool = me["uid"] == 0 or not game.actors.has(me["uid"]) or not (game.actors[me["uid"]]["node"] as Node3D).visible
		lbl_prompt.text = (_t(171, "Press fire to spawn.") + "\n" + _t(172, "Press secondary fire to change model.")) if ready else ""
		if is_out(me):   # Etap 284: odpadł — bez pojawienia
			ready = false
			lbl_prompt.text = "Odpadłeś — brak żyć." if _pl() else "Out of lives. You fly again next round."
		if ready and fire2 and not _fire2_prev and settings:
			state = 0                 # 0xba → +0x560 = 0: okno od nowa [kod]
			settings.open()
			game._log("pojedynek: broń dodatkowa — ustawienia gracza; stan 0")
		elif ready and fire and not _fire_prev:
			_spawn(0)
	_fire_prev = fire
	_fire2_prev = fire2

# test (OA_NET_TEST_SHOOT): własny samolot 2.5 j. za pierwszą żywą kukłą, nosem do niej, ogień z karabinu
# OA_NET_TEST_PICKUP: serwer kładzie znajdźkę rakiet przy kukle każdego gracza sieciowego 2 s po jej pojawieniu (raz na
# życie kukły), a co 6 s gwiazdę — sprawdza ścieżkę 0x89 Pu… / pobranie / 0x42 / 0xdd / 0xdb [test]
func _net_test_pickup() -> void:
	for i in range(1, players.size()):
		var u := int(players[i].get("uid", 0))
		if not (u and game.actors.has(u) and game.actors[u]["alive"] and game.actors[u].get("remote", false)):
			continue
		var a: Dictionary = game.actors[u]
		if not a.has("pk_t0"):
			a["pk_t0"] = game.time
			a["pk_n"] = 0
		var k := int((game.time - float(a["pk_t0"]) - 2.0) / 6.0)
		if game.time - float(a["pk_t0"]) > 2.0 and k >= int(a["pk_n"]):
			a["pk_n"] = k + 1
			var n: Node3D = a["node"]
			var room: String = game._actor_room_name(u)
			var pt := "PuRocket" if k % 2 == 0 else "PuStar"
			if OS.get_environment("OA_NET_TEST_PICKUP").begins_with("Pu"):
				pt = OS.get_environment("OA_NET_TEST_PICKUP")   # wybrany typ znajdźki [test]
			game._create_pickup(pt, room, n.global_position, false)
			game._log("test: znajdźka %s przy %s" % [pt, players[i]["name"]])

# OA_NET_TEST_AIM=<węzeł[,węzeł…]>: test — własny samolot stoi 1.2 j. przed obiektem poziomu (po stronie bez przeszkody)
# i strzela; co 8 s następny obiekt z listy — wywołuje zmiany stanu obiektów u serwera (pomiar zdarzeń) [test]
func _net_test_aim(names: String) -> void:
	var list := names.split(",", false)
	var k := int(game.time / 8.0) % list.size()
	var key := String(list[k]).to_lower()
	if not game.by_name.has(key):
		return
	var tu: int = game.by_name[key]
	var tn: Node3D = game.actors[tu]["node"] if game.actors[tu]["node"] is Node3D else null
	if tn == null:
		return
	var me: Node3D = game.actors[int(players[0]["uid"])]["node"]
	var c := tn.global_position
	var pos := c + Vector3(0, 0, 1.2)
	for off in [Vector3(0, 0, 1.2), Vector3(0, 0, -1.2), Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0)]:
		var tr: Dictionary = OaAircraft.trace_line_flags(c + off, c, -1, null, true, true, true, false)
		if not tr.get("hit", false) or Vector3(tr.get("position", c)).distance_to(c) < 0.3:
			pos = c + off
			break
	me.simulate = false
	me.global_transform = Transform3D(Basis.looking_at(-(c - pos).normalized(), Vector3.UP), pos)
	game.aircraft_room_sync(me)
	net.test_fire = true
	net.local_fire(true, false)

# OA_NET_TEST_PARK=<odległość>: test — samolot serwera stoi przed kukłą pierwszego gracza sieciowego (cel broni ciągłej
# klienta; pomiar 0xe0, Etap 210) [test]
func _net_test_park(dist: float) -> void:
	for i in range(1, players.size()):
		var u := int(players[i].get("uid", 0))
		if players[i].get("remote", false) and u and game.actors.has(u) and game.actors[u]["alive"]:
			var tn: Node3D = game.actors[u]["node"]
			var me: Node3D = game.actors[int(players[0]["uid"])]["node"]
			var pos := tn.global_position + tn.global_transform.basis.z.normalized() * maxf(dist, 1.0)
			me.simulate = false
			me.global_transform = Transform3D(Basis.looking_at(-(tn.global_position - pos).normalized(), Vector3.UP), pos)
			game.aircraft_room_sync(me)
			return

func _net_test_shoot(delta: float) -> void:
	for i in range(1, players.size()):
		var u := int(players[i].get("uid", 0))
		if players[i].get("remote", false) and u and game.actors.has(u) and game.actors[u]["alive"]:
			var tgt: Node3D = game.actors[u]["node"]
			var me: Node3D = game.actors[int(players[0]["uid"])]["node"]
			# OA_NET_TEST_KILL: po 3 s od pojawienia kukły serwer zadaje jej obrażenia śmiertelne — sprawdza ścieżkę
			# obrażenia serwera → 0x84 → zdarzenia zniszczenia niezależnie od celności strzelca testu [test]
			if OS.has_environment("OA_NET_TEST_KILL") and net.is_server:
				if not game.actors[u].has("test_t0"):
					game.actors[u]["test_t0"] = game.time
				elif game.time - float(game.actors[u]["test_t0"]) > 3.0:
					game.damage(u, 1000.0, int(players[0]["uid"]))
					return
			me.simulate = false
			# Etap 200: kukła z fizyką leży na podłodze w różnych miejscach — strzelec 1.2 j. od niej po stronie bez
			# przeszkody (odcinek po świecie kolizji); wcześniej zawsze od +z i w części pozycji startowych za ścianą
			var pos := tgt.global_position + Vector3(0, 0.03, 1.2)
			for off in [Vector3(0, 0.03, 1.2), Vector3(0, 0.03, -1.2), Vector3(1.2, 0.03, 0), Vector3(-1.2, 0.03, 0)]:
				var tr: Dictionary = OaAircraft.trace_line_flags(tgt.global_position + off, tgt.global_position + Vector3(0, 0.03, 0), (tgt as OaAircraft).get_room() if tgt is OaAircraft else -1, null, true, true, true, false)
				if not tr.get("hit", false):
					pos = tgt.global_position + off
					break
			var dir := (tgt.global_position - pos).normalized()
			me.global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), pos)
			if me is OaAircraft and tgt is OaAircraft and (tgt as OaAircraft).get_room() >= 0:
				(me as OaAircraft).set_room((tgt as OaAircraft).get_room())   # pokój kukły (przybliżenie room_of mylił pokój przy granicy)
			else:
				game.aircraft_room_sync(me)
			net.test_fire = true
			net.local_fire(true, false)
			game.weapons.try_fire(int(players[0]["uid"]), delta)
			return

# ------------------------------------------------------------------ gra sieciowa (Etap 193, net_game.gd)
func net_index(pid: int) -> int:
	for i in players.size():
		if int(players[i]["net"]) == pid and pid != 0:
			return i
	return -1

func net_ids() -> Array:
	var out := []
	for p in players:
		if int(p["net"]) != 0:
			out.append(int(p["net"]))
	return out

func net_uid(pid: int) -> int:
	var i := net_index(pid)
	if i < 0:
		return 0
	var uid := int(players[i].get("uid", 0))
	return uid if uid and game.actors.has(uid) and game.actors[uid]["alive"] else 0

func net_joined(my_id: int) -> void:
	players[0]["net"] = my_id
	game._push_msg("Połączono z serwerem (gracz %d)." % my_id, 5.0)
	_connected_msg()

# Etap 208 [kod Dogfight.mode 0x10001159…0x100011e7, konstruktor trybu]: gdy serwer ma gracza lokalnego
# (NfServer::GetLocalPlayer), 0x8 do 0xfe z tekstem 159 („%s has connected.”, nazwa gracza +0x20) przez
# SendToServer — u serwera także przy starcie trybu. Port: klient po przyjęciu, serwer po uruchomieniu; własny
# komunikat pokazuje też u siebie (jak w _join) [projekt własny: czy serwer oryginału odsyła go nadawcy — do sprawdzenia].
func _connected_msg() -> void:
	var msg: String = _t(159, "%s has connected.") % players[0]["name"]
	game._push_msg(msg, 5.0)
	game._log("Message: " + msg)
	if net:
		net.send(OaNetEvent.string_event(0x08, 0xfe000000, msg), true, 0, true)

func net_disconnected(why: String) -> void:
	game._push_msg(why, 10.0)
	for i in range(players.size() - 1, 0, -1):
		net_remove_player(int(players[i]["net"]), "")

func net_add_player(pid: int, pname: String, ptype: String) -> void:
	if net_index(pid) >= 0:
		return
	players.append({"name": pname, "type": ptype, "team": 0, "frags": 0, "deaths": 0, "uid": 0, "bot": false,
		"dead_t": -1.0, "joined": false, "net": pid, "remote": true})
	var idx := players.size() - 1
	if net and net.is_server:
		_join(players[idx], idx)
	game._log("pojedynek: gracz sieciowy %d „%s” (%s)" % [pid, pname, ptype])

func net_set_name(pid: int, pname: String) -> void:
	var i := net_index(pid)
	if i < 0:
		net_add_player(pid, pname, "AcSpitfire")
		i = net_index(pid)
	players[i]["name"] = pname
	if not players[i]["joined"]:
		_join(players[i], i)

func net_set_type(pid: int, ptype: String) -> void:
	var i := net_index(pid)
	if i >= 0 and AIRCRAFT_LIST.has(ptype):
		players[i]["type"] = ptype

func net_console_var(line: String) -> void:
	var k := line.get_slice(" ", 0)
	var v := line.get_slice(" ", 1)
	match k:
		"dogfight_timelimit": timelimit = float(v)
		"dogfight_fraglimit": fraglimit = int(v)
		"dogfight_teamplay": teamplay = v == "1"
	game._log("sieć: zmienna serwera %s" % line)

func _hide_actor(uid: int) -> void:
	if uid and game.actors.has(uid) and game.actors[uid]["alive"]:
		var a: Dictionary = game.actors[uid]
		a["alive"] = false
		OaAircraft.set_actor_body_enabled(a["node"], false)
		(a["node"] as Node3D).visible = false

# Etap 197 — odpowiedź serwera 0x18: własny samolot w podanym miejscu (pozycja, macierz, pokój)
func net_spawn_at(pos: Vector3, basis: Basis, room: String) -> void:
	var me: Dictionary = players[0]
	var alive: bool = me["uid"] != 0 and game.actors.has(me["uid"]) and game.actors[me["uid"]]["alive"]
	if alive or over:
		return
	var ov := OS.get_environment("OA_NET_SPAWN_POS")   # test (Etap 218): "x,y,z;pokój" zamiast pozycji z 0x18 [projekt własny]
	if ov != "":
		var sp := ov.split(";")
		var c := sp[0].split(",")
		pos = Vector3(float(c[0]), float(c[1]), float(c[2]))
		if sp.size() > 1:
			room = sp[1]
	_spawn(0, {"pos": pos, "basis": basis, "room": room})
	_spawn_req_t = -100.0

# serwer: pozycja startowa dla prośby 0x17 (Dogfight GetStartPosition — losowa wolna) [kod]
func start_pos_for_net() -> Array:
	return _start_pos()

# 0x89 CREATETYPEINSTANCE samolotu innego gracza: kukła z fizyką (stery i stan z sieci, bez AI i paliwa) — położenie
# z 0x6d / 0x70 / 0x72 i ze stanu 0x1000000 [kod: odbiorca symuluje pojazd sam]
func net_create_puppet(pid: int, ptype: String) -> int:
	var i := net_index(pid)
	if i < 0:
		net_add_player(pid, "Gracz %d" % pid, ptype)
		i = net_index(pid)
	var p: Dictionary = players[i]
	_hide_actor(int(p.get("uid", 0)))
	if AIRCRAFT_LIST.has(ptype):
		p["type"] = ptype
	if teamplay or not p["joined"]:
		_join(p, i)
	var uid: int = game.create_actor(ptype, "", "", Vector3(), Vector3())
	game.by_name.erase("")
	if game.effects:
		game.effects.remove_tails(uid)   # kukła gracza: ogonów nie ma u nikogo (serwer oryginału ich nie tworzy) [pomiar Etapu 209]
	var a: Dictionary = game.actors[uid]
	a["team"] = p["team"]
	a["df_player"] = i
	a["remote"] = true
	a.erase("airai")
	if a["node"] is OaAircraft:
		# Etap 239 [kod]: obrażenia ze zderzeń wymagają właściciela (+0x84) ORAZ lokalnej sterty UID pojazdu
		# (NfUIDHeap::IsLocalHeap, bajt +0x4; AirCraft 0x10007b4e…0x10007b62). Sterta gracza sieciowego jest nielokalna
		# (NfPlayer z EVENT_PLAYER_CREATE 0xe, AfEngine 0x1005a819: IsLocal = 0) — zderzenia kukły liczy tylko jej maszyna.
		a["node"].player_owned = false
	a["weapons"] = {"MGun": 250}
	a["tp_grace"] = game.time + 1e9
	if a["node"] is OaAircraft:
		a["node"].simulate = true
		a["node"].fuel_use = false
	p["uid"] = uid
	p["dead_t"] = -1.0
	game._log("pojedynek: %s (gracz %d) — samolot %s (0x89)" % [p["name"], pid, ptype])
	return uid

# Etap 200: samolot serwera bez gracza (uid 0xfe……: boty trybu na serwerze oryginału — pomiar: 0x89 AcBf109 fe000019
# i AcMustang fe000011 z bronią, stan 0x1000000 w locie). Kukła bez rekordu gracza (df_player −1) — jak pojazd bez
# NfPlayer w oryginale: jego zniszczenie nie liczy się do zestrzeleń (0x10020902…0x10020916) [kod].
func net_create_server_puppet(ptype: String) -> int:
	var uid: int = game.create_actor(ptype, "", "", Vector3(), Vector3())
	game.by_name.erase("")
	if game.effects:
		game.effects.remove_tails(uid)   # ogony z sieci (Etap 210)
	var a: Dictionary = game.actors[uid]
	a["df_player"] = -1
	a["remote"] = true
	a.erase("airai")
	a["weapons"] = {"MGun": 250}
	a["tp_grace"] = game.time + 1e9
	if a["node"] is OaAircraft:
		a["node"].simulate = true
		a["node"].fuel_use = false
	game._log("pojedynek: samolot serwera %s (0x89)" % ptype)
	return uid

func net_puppet_skin(uid: int, skin: String) -> void:
	if skin != "" and game.actors.has(uid):
		var a: Dictionary = game.actors[uid]
		game.Skins.apply_skin(a["node"].get_child(0), String(a["type"]), skin)
		var i := int(a.get("df_player", -1))
		if i >= 0:
			players[i]["skin"] = skin

# Etap 210: naklejka kukły (0x38) — obraz z user\save\stickers, gdy jest lokalnie; „0” / brak = bez naklejki.
# Plik naklejki przesyła net_game (0x20000005… — Etap 225; z oryginałem w obie strony — Etap 245) [kod + pomiar].
func net_puppet_sticker(uid: int, slot: int, sname: String) -> void:
	if not game.actors.has(uid) or slot < 0 or slot > 2:
		return
	var a: Dictionary = game.actors[uid]
	var i := int(a.get("df_player", -1))
	if i >= 0:
		var sts: Array = players[i].get("stickers", ["", "", ""])
		sts[slot] = sname
		players[i]["stickers"] = sts
	game.Skins.apply_sticker(a["node"].get_child(0), String(a["type"]), slot, "" if sname == "0" else sname)

func net_puppet_spawned(uid: int) -> void:
	if game.actors.has(uid):
		var i := int(game.actors[uid].get("df_player", -1))
		if game.actors[uid]["node"] is OaAircraft:
			game.aircraft_room_sync(game.actors[uid]["node"])
		game._log("pojedynek: %s pojawia się (0x92) w %s" % [players[i]["name"] if i >= 0 else "?", game.actors[uid]["node"].global_position])

# klient: zdrowie własnego samolotu od serwera (0x84); zero → zniszczenie bez zgłaszania (serwer już policzył)
func net_health(uid: int, h: float) -> void:
	if not game.actors.has(uid) or not game.actors[uid]["alive"]:
		return
	game.actors[uid]["health"] = h
	if h <= 0.0:
		_net_applying = true
		game._kill(uid, 0)
		_net_applying = false

# Etap 200 — zniszczenie w grze sieciowej (AfVehicle 0x100208ad…0x10020da5) [kod]: liczniki u siebie, komunikat
# i zdarzenia do wszystkich (net_game.announce_death); vi / ki — indeksy graczy, uid — samolot ofiary
func _net_death(vi: int, ki: int, uid: int) -> void:
	if vi < 0:
		return
	var msg := _kill_message(uid, vi, ki) if ki >= 0 else ""
	net.announce_death(int(players[vi]["net"]), int(players[ki]["net"]) if ki >= 0 else 0, uid, msg)
	game._log("pojedynek (sieć): zniszczony %s, sprawca %s; wynik %s" % [players[vi]["name"], players[ki]["name"] if ki >= 0 else "—", _score_line()])
	_check_fraglimit()

# A bot on a network server is the server's own plane and has no network player. on_kill used to return for
# every plane but the host's, so a bot that died never came back, a player who shot one got no frag, and
# Last One Flying never saw it go. The server counts the death and respawns it; a network player who shot
# it gets SCORE_ADD + FRAG, the same events as for a shot-down player.
func _net_bot_death(uid: int, killer: int) -> void:
	var vi: int = game.actors[uid].get("df_player", -1)
	if vi < 0 or not players[vi]["bot"]:
		return
	var ki: int = game.actors[killer].get("df_player", -1) if killer and game.actors.has(killer) else -1
	players[vi]["deaths"] += 1
	players[vi]["dead_t"] = game.time
	if ki >= 0 and ki != vi:
		if players[ki]["bot"] or int(players[ki]["net"]) <= 0:
			players[ki]["frags"] += 1
		else:
			net.announce_frag(int(players[ki]["net"]))
	_kill_message(uid, vi, ki)
	game._log("pojedynek (sieć): zniszczony %s, sprawca %s; wynik %s" % [players[vi]["name"], players[ki]["name"] if ki >= 0 else "—", _score_line()])
	_check_fraglimit()

# serwer: zniszczenie kukły gracza sieciowego — po 0x33 {1} od właściciela albo po obrażeniach przy zdrowiu ≤ 0
# (AfVehicle 0x1001e5e5 / 0x1001ededf → Destroy 0x10020840) [kod]; sprawca = ostatnie obrażenia (+0x47c); zdarzenia
# wyniku do wszystkich poza połączeniem ofiary [pomiar Etapu 202: ofiara nie dostała 0x23 od serwera oryginału]
func net_server_death(uid: int) -> void:
	if not game.actors.has(uid) or game.actors[uid].get("death_counted", false):
		return
	var a: Dictionary = game.actors[uid]
	a["death_counted"] = true
	var vi := int(a.get("df_player", -1))
	if vi < 0:
		return
	var kb := int(a.get("last_hit_by", 0))
	var ki: int = int(game.actors[kb].get("df_player", -1)) if kb and game.actors.has(kb) else -1
	var msg := _kill_message(uid, vi, ki) if ki >= 0 else ""
	net.announce_death(int(players[vi]["net"]), int(players[ki]["net"]) if ki >= 0 else 0, uid, msg, int(players[vi]["net"]))
	if ki >= 0 and ki != vi and players[ki]["bot"]:
		players[ki]["frags"] += 1   # a server bot has no network id, so its frag stays on the server
	game._log("pojedynek (sieć): zniszczony %s, sprawca %s; wynik %s" % [players[vi]["name"], players[ki]["name"] if ki >= 0 else "—", _score_line()])
	_check_fraglimit()

# klient: własne zniszczenie liczone tylko u siebie (serwer liczy osobno i ofierze 0x23 nie wysyła) [pomiar]
func _net_death_local(vi: int, ki: int, uid: int) -> void:
	if ki >= 0:
		_kill_message(uid, vi, ki)
	if ki >= 0 and ki != vi:
		players[ki]["frags"] += 1
	players[vi]["deaths"] += 1
	players[vi]["dead_t"] = game.time
	if vi == 0:
		_roster_add("PDEA")
	game._log("pojedynek (sieć, u siebie): zniszczony %s, sprawca %s; wynik %s" % [players[vi]["name"], players[ki]["name"] if ki >= 0 else "—", _score_line()])
	_check_fraglimit()

# zdarzenia zniszczenia od innej maszyny: 0x1e zestrzelenie +1, 0x23 śmierć +1 (NfPlayer 0x1005918e / 0x10059269)
func net_frag(pid: int) -> void:
	var i := net_index(pid)
	if i >= 0:
		players[i]["frags"] += 1
		if i == 0:
			_roster_add("PKIL")
		_check_fraglimit()

func net_death(pid: int) -> void:
	var i := net_index(pid)
	if i >= 0:
		players[i]["deaths"] += 1
		players[i]["dead_t"] = game.time
		if i == 0:
			_roster_add("PDEA")

# 0x93 {uid}: zniszczony samolot innego gracza — kukła ginie (wrak), komunikat przychodzi zdarzeniem 0x8
func net_killed(uid: int) -> void:
	if not game.actors.has(uid) or not game.actors[uid]["alive"] or not game.actors[uid].get("remote", false):
		return
	_net_applying = true
	game.actors[uid]["remote"] = false
	game._kill(uid, 0)
	game.actors[uid]["remote"] = true
	_net_applying = false

# 0x15 od gracza sieciowego: jego drużyna (NfPlayer) — także dla jego pojazdu [kod Dogfight.mode 0x10001b7d]
func net_set_team(pid: int, team: int) -> void:
	var i := net_index(pid)
	if i < 0:
		return
	players[i]["team"] = team
	var u := int(players[i].get("uid", 0))
	if u and game.actors.has(u):
		game.actors[u]["team"] = team
	game._log("pojedynek: %s — drużyna %d (0x15)" % [players[i]["name"], team])

func net_message(text: String) -> void:
	if net and not net.is_server and (text == _t(153, "Fraglimit hit.") or text == _t(152, "Timelimit hit.")):
		_end(153 if text == _t(153, "Fraglimit hit.") else 152, text)
		return
	if net and not net.is_server and (text.begins_with("Ostatni w powietrzu:") or text.begins_with("Last one flying:")):   # Etap 284
		_end(-1, text)
		return
	if text != "":
		game._push_msg(text, 5.0)
		game._log("sieć: komunikat „%s”" % text)

# ProcessEvent 0x93 trybu Dogfight: limit zestrzeleń (Dogfight.mode 0x100020f8…) [kod]
func _check_fraglimit() -> void:
	_check_lives()
	if fraglimit > 0 and not over:
		for p in players:
			if int(p["frags"]) >= fraglimit:
				_end(153, "Fraglimit hit.")
				return

# Etap 284 (E6) [rozszerzenie]: tryb „Ostatni w powietrzu” (--lives=N): gracz po N zestrzeleniach odpada (bez
# ponownego pojawienia; serwer nie odpowiada na 0x17), koniec gry, gdy w powietrzu został najwyżej jeden gracz;
# liczy gospodarz (gra bez sieci albo serwer), klient kończy grę na komunikacie serwera
var lives := 0

func is_out(p: Dictionary) -> bool:
	return lives > 0 and int(p["deaths"]) >= lives

func is_out_net(pid: int) -> bool:
	var i := net_index(pid)
	return i >= 0 and is_out(players[i])

func _check_lives() -> void:
	if lives <= 0 or over or (net and not net.is_server):
		return
	var left: Array = []
	var n := 0
	# A dedicated server never takes off, so its own seat would always still be "left". Only the pilots count.
	var sits_out: bool = net != null and net.is_server and DisplayServer.get_name() == "headless" \
		and game.autopilot != "dogfight" and not OS.has_environment("OA_DF_SPAWN_IDLE")
	for i in players.size():
		var p: Dictionary = players[i]
		if not (sits_out and i == 0):
			n += 1
			if not is_out(p):
				left.append(p)
			elif not p.get("out_msg", false):
				p["out_msg"] = true
				var t := ("%s odpada." if _pl() else "%s is out of lives.") % p["name"]
				game._push_msg(t, 4.0)
				game._log("pojedynek: " + t)
				if net and net.is_server:
					net.send(OaNetEvent.string_event(0x08, 0xfe000000, t), true, 0, true)
	if n >= 2 and left.size() <= 1:
		_end(-1, ("Ostatni w powietrzu: %s." if _pl() else "Last one flying: %s.") % (left[0]["name"] if left.size() == 1 else ("nikt" if _pl() else "nobody")))

func _net_visual_kill(vi: int, ki: int) -> void:
	var uid := int(players[vi].get("uid", 0))
	if vi != 0 and uid and game.actors.has(uid) and game.actors[uid]["alive"]:
		_net_applying = true
		var kuid := int(players[ki].get("uid", 0)) if ki >= 0 else 0
		game.actors[uid]["remote"] = false
		game._kill(uid, kuid)
		game.actors[uid]["remote"] = true
		_net_applying = false

func net_score(pid: int, frags: int, deaths: int) -> void:
	var i := net_index(pid)
	if i >= 0:
		players[i]["frags"] = frags
		players[i]["deaths"] = deaths
		if fraglimit > 0 and frags >= fraglimit and not over:
			_end(153, "Fraglimit hit.")

func net_remove_player(pid: int, why: String) -> void:
	var i := net_index(pid)
	if i <= 0:
		return
	_hide_actor(int(players[i].get("uid", 0)))
	if why != "":
		game._push_msg("%s opuścił grę." % players[i]["name"], 5.0)
	game._log("pojedynek: gracz sieciowy %d wyszedł (%s)" % [pid, why])
	players.remove_at(i)
	for u in game.actors:
		var di: int = game.actors[u].get("df_player", -1)
		if di > i:
			game.actors[u]["df_player"] = di - 1
		elif di == i:
			game.actors[u]["df_player"] = -1

# Okno „Status pojedynku” (klasa okna 0x10002d30, vtable 0x10004560) [kod]: okno 400×200 z tytułem 165, panel
# przewijany w (10, 20) o wymiarach (400 − 45) × (200 − 40) (0x10002e6c…0x10002ea0, stałe 0x100044e0 = 45,
# 0x100044dc = 40); nagłówki 166 w (12, 10) i 167 w (232, 10); wiersz na gracza (0x10003140) wysokości 16:
# nazwa w x = 5, „%d / %d” (zestrzelenia +0x38, śmierci +0x50) w x = 230, pusty napis w x = 290; Esc / Enter
# zamyka (zdarzenie klawisza 0x100030d0: kody 1 i 0x1c). Okno AfWindow styl 1 (0x10002d56: push 1), położenie
# na środku ekranu (ForceActiveWindow 0x10047520), ramka OaUi.af_window (Etap 78) [kod];
# w prototypie Enter po końcu gry zaczyna od nowa, Esc wraca do menu [projekt własny]; czcionka wierszy
# panel to GadListbox, nagłówki i wiersze GadText (typewriter) — Etap 114.
class StatusWindow extends Control:
	var df
	var sel := -1
	var first := 0
	var lb := {}
	var drag := false

	func _count() -> int:
		return df.sorted_rows().size() if df else 0

	func set_sel(i: int) -> void:
		var n := _count()
		if n <= 0 or lb.is_empty():
			return
		sel = clampi(i, 0, n - 1)
		first = OaUi.list_first_for(sel, first, int(lb.get("visible", 1)))
		queue_redraw()

	func _gui_input(e: InputEvent) -> void:
		if not (e is InputEventMouse) or lb.is_empty():
			return
		var m: Vector2 = OaDisplay.fit_xform(size).affine_inverse() * e.position
		if e is InputEventMouseMotion and drag:
			set_sel(OaUi.dragbar_index(lb, m.y, _count()))
		elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			if not e.pressed:
				drag = false
				return
			click(m)
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if Rect2(lb["area"]).has_point(m):
				set_sel(0 if sel < 0 else sel + (-1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1))

	func click(m: Vector2) -> void:
		for row in lb.get("rows", []):
			if Rect2(row[1]).has_point(m):
				set_sel(row[0])
				return
		if Rect2(lb["up"]).has_point(m):
			set_sel(sel - 1 if sel >= 0 else 0)
		elif Rect2(lb["down"]).has_point(m):
			set_sel(sel + 1)
		elif Rect2(lb["track"]).has_point(m) and _count() > 0:
			drag = true
			set_sel(OaUi.dragbar_index(lb, m.y, _count()))
	func _draw() -> void:
		var xf := OaDisplay.fit_xform(size)
		texture_filter = OaDisplay.ui_filter(OaDisplay.fit_scale(size))
		OaUi.base_xform = xf
		draw_set_transform_matrix(xf)
		var O := OaUi.af_window(self, OaUi.af_centered(1, 400, 200), 400, 200, 1, df._t(165, "Dogfight status"))
		var f := OaUi.font("typewriter")
		var hc := Color(1, 0.8, 0.45)
		var tc := Color(0.95, 0.9, 0.8)
		# nagłówki 166 / 167 to też GadText (0x10002e…) — typewriter, biały, jak wpisy [kod, Etap 114]
		var hf := OaUi.font("typewriter")
		hf.draw_line(self, O + Vector2(12, 10), df._t(166, "Callsign"), Vector2(1, 0), Color.WHITE)
		hf.draw_line(self, O + Vector2(232, 10), df._t(167, "Kills / Deaths"), Vector2(1, 0), Color.WHITE)
		# Etap 114: „panel przewijany” to GadListbox (Dogfight.mode 0x10002df0: GadListbox(10, 20, 100, 100, …, styl 2),
		# potem +0x60 / +0x64 = 400 − 45 / 200 − 40) z GadVertiDragbar (0x10002e53); wiersze to GadListboxEntry
		# (0x10003175) z GadText (0x100031d3…: x = 5, 230, 290) — czcionka i kolor GadText jak we wpisach list
		# (typewriter, biały) [kod]. Ramka, tło i suwak — OaUi.af_listbox.
		# Etap 125: wiersze to GadListboxEntry — klik zaznacza (GadListboxEntry::Input 0x10070ce0 → Select(wpis, true)),
		# kółko / strzałki / tor paska jak w innych listach (GadListbox::Input 0x10070fe0, callback 0x10071250) [kod]
		var P := O + Vector2(10, 20)
		var rows: Array = df.sorted_rows()
		var names := rows.map(func(p): return String(p["name"]))
		sel = clampi(sel, -1, names.size() - 1)
		lb = OaUi.af_listbox(self, P, 400 - 45, 200 - 40, names, sel, first, true, 16.0)
		for row in lb["rows"]:
			var p: Dictionary = rows[row[0]]
			var r: Rect2 = row[1]
			f.draw_line(self, Vector2(r.position.x + 230, r.position.y), "%d / %d" % [p["frags"], p["deaths"]], Vector2(1, 0), Color.WHITE)
		if df.over:
			f.draw_line(self, O + Vector2(12, 184), "[Enter] - od nowa   [Esc] - menu", Vector2(1, 0), tc)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ------------------------------------------------------------------ Etap 241: nowa runda gry sieciowej (R89)
# Serwer (Dogfight.mode 0x10001e38…0x10001f7f) [kod]: zerowanie liczników czasu +0x550…+0x55c; NfEvent(0xfe, 0x1000001)
# Broadcast; NfMission::Reset (0x1002cb90: FreeUIDs i ResetStats każdego gracza, 0x10 gracza lokalnego) + NfMission::Start
# (0x1002cda0: time_reset, skrypt misji SetupLevelData / SetupServer); 0xf gracza lokalnego (Process); NfEvent(0xfe,
# 0x1000002) do każdego gracza (SendToClient); +0x568 = 0; UpdateInfo.
# Port [uproszczenie]: zamiast Reset + Start misji — usunięcie pojazdów graczy (FreeUIDs: bez zdarzeń sieciowych) i
# zerowanie wyników; obiekty poziomu i samoloty skryptu zostają (bez ponownego SetupLevelData / SetupServer).
func _round_restart_server() -> void:
	_round_t0 = game.time
	_sec_acc = 0.0
	net.send(OaNetEvent.make(net.ROUND_OVER, 0xfe000000), true, 0, true)
	net.free_own_uids(int(players[0].get("uid", 0)))   # FreeUIDs sterty serwera: DELUID własnych aktorów (Etap 242)
	for p in players:
		_hide_actor(int(p.get("uid", 0)))
		p["frags"] = 0
		p["deaths"] = 0
		p.erase("out_msg")   # Etap 284: nowa runda — życia od nowa
		if p["bot"]:
			p["dead_t"] = game.time   # the bots fly again; the network players respawn themselves
	net.send(OaNetEvent.make(net.ROUND_START, 0xfe000000), true, 0, true)
	over = false
	game.result = ""
	_fire_prev = true
	update_status_window(false)
	game._log("pojedynek (sieć): nowa runda — " + _score_line())

# Klient, 0x1000001 (ProcessEvent 0x100022d2…, bez IsLocal) [kod]: okno statusu (showInfo), ResetStats każdego gracza,
# FreeUIDs gracza lokalnego (sprostowanie Etapu 240: nie GetSnapshot), +0x568 = 1
func net_round_over() -> void:
	for p in players:
		p["frags"] = 0
		p["deaths"] = 0
		p.erase("out_msg")   # Etap 284: nowa runda — życia od nowa
	# Etap 242: FreeUIDs sterty gracza lokalnego (0x10002323…0x10002332) [kod] — własny pojazd usunięty, DELUID [pomiar]
	net.free_own_uids(int(players[0].get("uid", 0)))
	_hide_actor(int(players[0].get("uid", 0)))
	over = true
	update_status_window(true)
	game._log("pojedynek (sieć): 0x1000001 — koniec rundy, wyniki wyzerowane")

# Klient, 0x1000002 (0x10002259…) [kod]: „time_reset”, „cd_play” rand()%5 + 7, „time_scale 1”, GetSnapshot, +0x568 = 0.
# Pojazd klienta usunięty już przy 0x1000001 (FreeUIDs); GetSnapshot → INIT_REQ i 0xf [pomiar, Etap 242]
func net_round_start() -> void:
	net.send_snapshot()
	_round_t0 = game.time
	var track := OaRand.rand() % 5 + 7
	OaSound.music(get_tree(), track)
	Engine.time_scale = 1.0
	over = false
	game.result = ""
	_fire_prev = true
	update_status_window(false)
	game._log("pojedynek (sieć): 0x1000002 — nowa runda, cd_play %d" % track)
