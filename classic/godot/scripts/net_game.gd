class_name OaNetGame
extends Node
# Gra sieciowa pojedynku (R2) — warstwa gry nad OaNetUdp (transport) i OaNetEvent (zdarzenia). Opis: docs/NETWORK.md
# „Gra sieciowa w porcie”.
#
# Zgodne z oryginałem [kod + pomiar Etapów 188–192]:
# - transport UDP, port 19400, nagłówek 9 bajtów, komunikaty pewne / zwykłe, Verified, ponawianie 1000 ms, zerwanie 10 s,
#   Query / NetServerInfo (wersja 0x6e, gamename, misja, poziom, gracze, `+0x9c` = 1 → „Online”), Challenge pewny nr 0,
#   Accepted, PlayerID (gracz serwera = 1, kolejni od 2), Ping serwera co ≈ 1 s;
# - dołączenie klienta: EVENT_PLAYER_TYPE_SET, EVENT_PLAYER_NAME_SET, 0x15, EVENT_PLAYER_REQ → 0x0d (przyjęty) / 0x0c,
#   EVENT_PLAYER_CREATE istniejących graczy; serwer wpisuje nadawcę zdarzenia (+0x9 = gracz << 24) i rozsyła je dalej;
# - zdarzenia jako Client Data (0x20000000) / Server Data (0x30000000).
# Etap 197 — zdarzenia rozgrywki w formatach oryginału [kod + pomiar klienta oryginału, Etapy 196–197]:
# - pojawienie: 0x17 prośba (NfPlayer::Spawn 0x1005a340) → serwer 0x18 (położenie, CcMatrixRot, id pokoju —
#   0x10058636…0x100588c1) → właściciel tworzy pojazd i wysyła 0x89 CREATETYPEINSTANCE (typ z bazy typów, uid
#   `gracz<<24|n`), broń 0x89 + 0xd8 / 0xd7 / 0xdc / 0xda, SETPOS 0x6d, SETMATRIXROT 0x70, SETROOM 0x72, kamuflaż 0x37,
#   SETPRIMARYACTOR 0x19, SET_TEAM 0x90, ACTOR_ACTIVATE 0x31, SPAWNED 0x92 (uid) do 0xfe;
# - stan pojazdu: zdarzenie klasy 0x1000000 (92 B, niepewne) na STATE_REQ co 133 ms (NfEngine 0x10041f10, okres
#   0x85), tylko przy odchyłce od ostatnio wysłanego (|Δpoz| > 4, zmiana sterów, |Δpęd| / |Δmoment| > 0.25·m —
#   AfVehicle 0x1001e99b…); odbiorca symuluje pojazd sam (kukła z fizyką i sterami z ostatniego stanu);
# - strzał: 0xb9 / 0xba PRIMARY / SECONDARY_ATTACK (u32 1 / 0) od pojazdu do niego samego; strzały odtwarza każdy komputer;
# - obrażenia liczy serwer (APPLYDAMAGE tylko z 0x10028a30 → serwer, 0x1001edc2…): zdrowie właścicielowi 0x84 HEALTH_SET
#   (f32);
# - plik naklejki (Etap 225, R82): właściciel po 0x38 wysyła 0x20000005; serwer z plikiem → 0x30000007, bez pliku →
#   0x30000008 i odbiór (0x20000006 / 0x30000009 / 0x20000007… / 0x20000008); klient bez pliku naklejki z 0x38 pobiera
#   go od serwera (0x20000003 → 0x30000005…7, AfVehicle 0x1001e6a1…) — opis przy `_upload_request`.
# Projekt własny: 0x93 zestrzelenie (ofiara, sprawca), 0x1d wynik, 0x1b wyjście, 0x9 ustawienia serwera
# (dogfight_timelimit / fraglimit / teamplay); serwer przekazuje zdarzenia klientów pozostałym (gwiazda), stan
# pojawionych samolotów dla nowego gracza — ta sama sekwencja tworzenia; obrażenia od zderzeń liczy właściciel.

const SPAWNED := 0x92
const SPAWN_REQ := 0x17
const INIT_REQ := 0x01
const SPAWN_AT := 0x18
const CREATE_INST := 0x89
const SETPOS := 0x6d
const SETMATRIXROT := 0x70
const SETROOM := 0x72
const SKIN := 0x37
const STICKER := 0x38         # {u32 miejsce 0–2, str64 obraz} → pojazd; polecenie „skin [slot] [image]” (AfEngine 0x10049af5) [kod Etapu 210]
const SETPRIMARYACTOR := 0x19
const SET_TEAM := 0x90
const ACTIVATE := 0x31
const W_SETOWNER := 0xd7
const W_ADDSLOTPOS := 0xd8
const W_SETTECH := 0xda
const W_SETAMMO := 0xdc
const AC_STATE := 0x1000000
const PRIMARY_ATTACK := 0xb9
const SECONDARY_ATTACK := 0xba
const HEALTH_SET := 0x84
const STATE_REQ_MS := 133      # NfEngine +0x128 = 0x85 (0x1003f900) [kod]
const STATE_POS_EPS := 4.0     # 0x1007dc40 [kod]
const STATE_MOM_K := 0.25      # 0x1007c7c8 × m (+0x3fc) [kod]
const FILE_PUSH := 0x20000005  # klient → serwer: plik naklejki (0x8c B jak prośba o plik)
const KILLED := 0x93          # EVENT_KILLED {u32 uid samolotu} → 0xfe (AfVehicle 0x10020b8e) [kod]
const SCORE_SET := 0x1d       # {u32 zestrzelenia, u32 śmierci} → gracz (NfPlayer 0x1005915a: +0x38 / +0x50) [kod]
const SCORE_ADD := 0x1c       # {u32 ±1} → gracz sprawcy (punkty +0x34, AfVehicle 0x100208ad) [kod]
const FRAG := 0x1e            # → gracz sprawcy: zestrzelenia +0x38 += 1 [kod]
const DEATH := 0x23           # → gracz ofiary: śmierci +0x50 += 1 [kod]
const DELUID := 0x00          # {u32 uid} od aktora do 0xfd: usunięcie aktora (pomiar Etapu 200: klient po 0x84 ≤ 0)
const DESTROYED := 0x33       # {u8 1} do własnego pojazdu przed usunięciem (pomiar Etapu 200)
const ADD_WEAPON := 0x42      # {str64 rodzaj broni bez „Wp”} → pojazd (Pickups OnPickedUp → AfVehicle 0x1001b853) [kod]
const ADD_AMMO := 0xdd        # {u32 porcja} → broń [kod Pickups 0x10001834]
const TECH_ADD := 0xdb        # {f32} → pojazd: poziom techniki (Pickups 0x10002318, AfVehicle 0x1001f4d4) [kod]
const FUEL_ADD := 0x7f        # {f32} → pojazd: paliwo (Pickups 0x10002722) [kod]
const PICKED_UP := 0x3c       # → znajdźka: zabrana (AfPickup 0x1001853c…) [kod + pomiar Etapu 200]
const SETVEL := 0x6e          # {coord3d} prędkość [pomiar: znajdźki serwera oryginału]
const AT_REST := 0x87         # znajdźka spoczywa (AfPickup, +0x49 = 0) [kod + pomiar]
const PROJ_INIT := 0xe2       # {coord3d p, coord3d v, u32 pokój, u32 pojazd strzelca, u32 cel} → pocisk (pomiar Etapu 201)
const BEAM_KINDS := ["Teslacoil", "ParticleBeam"]
const BEAM_CONNECT := 0xe0    # {u32 uid celu, u32 ogniwo łańcucha} od broni do broni (Projectiles 0x1000f021…) [kod; pomiar Etapu 210: Tesla — ogniwa 0 i 1]
const WEAPON_SETBEAM := 0xdf  # {u8 1 / 0} → broń ciągła: wiązka włączona / wyłączona [pomiar Etapu 205, nazwa z tablicy kodów]
# klasy obiektów interaktywnych (baza typów klienta oryginału, pomiar Etapu 202)
const IA_TYPES := ["IaLawnmower", "IaFootball", "IaSteamEngine", "IaIroningboard", "IaMailbox", "IaElevator", "IaHatch",
	"IaBathtub", "IaBreakable", "IaLightSwitch", "IaFlammable", "IaWindow", "IaBlind", "IaDoor"]
const IA_SETNAME := 0x73      # {str64 nazwa węzła} → obiekt (AfEngine 0x1002b150) [kod + pomiar]
const IA_LIGHT_ON := 0xbb     # przełącznik: światło włączone (INIT_REQ → do pytającego, 0x1001324a…) [kod]
const IA_SETCLOSED := 0xbc    # przełącznik: światło wyłączone (jw.); szyby: 0xbc na starcie [pomiar Etapu 202]
const IA_BREAK := 0xbf        # szyba rozbita (IaBreakable 0x1000d226: efekt, Broadcast) [kod]
const IA_OPEN := 0xbd
const IA_CLOSE := 0xbe
# klasy portu → nazwy typów oryginału (szyba portu IaWindow = IaBreakable gry, przełącznik IaLightswitch = IaLightSwitch)
const IA_CLASS := {"IaDoor": "IaDoor", "IaLightswitch": "IaLightSwitch", "IaBathtub": "IaBathtub", "IaWindow": "IaBreakable",
	"IaBlind": "IaBlind", "IaHatch": "IaHatch", "IaMailbox": "IaMailbox", "IaElevator": "IaElevator", "IaFlammable": "IaFlammable",
	"IaIroningboard": "IaIroningboard", "IaBreakable": "IaBreakable"}
const LEFT := 0x1b
const PLAYER_ACTIVATE := 0x0f   # {u32 id gracza} → 0xfd: gracz aktywny po wczytaniu misji (NfMain 0x10046614; klient
                                # oryginału po INIT_REQ — pomiar `siec`); serwer: NfPlayer +0x28 = 1 (0x1005a77e) [kod]
const PLAYER_DEACTIVATE := 0x10 # → 0xfd: gracz nieaktywny przy zwalnianiu misji (NfMission::Reset 0x1002cd05; +0x28 = 0) [kod]
const ROUND_OVER := 0x1000001   # tryb pojedynku (odbiorca 0xfe): nowa runda — klient: okno statusu, ResetStats, koniec gry
const ROUND_START := 0x1000002  # tryb pojedynku: nowa runda — klient: time_reset, cd_play 7…11, time_scale 1 (Etap 241) [kod]
const APPLY_DAMAGE := 0x7d    # {f32 obrażenia, u32 uid sprawcy} → pojazd; liczy tylko serwer (AfVehicle 0x1001edc2) [kod + pomiar Etapu 200]
const PLAYER_TYPE_CHANGE := 0x12   # {str64 typ, u32 id} → 0xf0000000 przy zmianie „playertype” (AfEngine 0x1004972b) [kod + pomiar]
const WEAPON_USE := 0x41      # {str64 rodzaj bez „Wp”} → własny pojazd, wybór broni pobocznej [pomiar Etapu 205: „Teslacoil”]
const SETCREATOR := 0x88      # ogony samolotu (AfFX 0x1000d130): właściciel
const PYRO_SETRADIUS := 0xa0
const PYRO_SETLIFETIME := 0xa2
const PYRO_TRIGGER := 0xa5
const PYRO_SETMAXDAMAGE := 0xa7
const PYRO_SETTHRESHOLD := 0xad   # próg zdrowia ogona DD (0x1000da20) [kod Etapu 68]
const PYRO_SETHEALTHRATIO := 0xae
const PYRO_SETCOMPLEXITY := 0xb5
const PYRO_SETCOLOR := 0xb8
const IA_EMPTY := 0xc5        # wanna: opróżnianie (IaBathtub 0x1000aac1) [kod Etapu 208]
const IA_FILL := 0xc6         # wanna: napełnianie (0x1000aa1c) [kod Etapu 208]
const CONSOLE_VAR := 0x09
const CHAT := 0x08           # wiadomość (→ 0xfe000000), np. „<pilot> połączył się.” od klienta oryginału [pomiar Etapu 194]
const MISSION_REQ := 0x46
const MISSION_SET := 0x47
# przesyłanie pliku (PollRemote 0x1005b0e0) [kod Etapu 194]
const FILE_REQ := 0x20000003
const FILE_ACK := 0x20000004
const FILE_INFO := 0x30000005
const FILE_DATA := 0x30000006
const FILE_END := 0x30000007
const FILE_CHUNK := 0x320
# wysyłanie pliku do serwera (UploadFile 0x1005c570, PollRemote 0x1005b42f / 0x1005b703 / 0x1005b8df) [kod Etapu 225]
const UPLOAD_INFO := 0x20000006   # klient → serwer: {id serwera, id serwera, tryb, rozmiar} 0x18 B (0x1005bc33…)
const UPLOAD_DATA := 0x20000007   # klient → serwer: {id serwera, ≤ 0x320 B}, wszystkie kawałki bez czekania (tryb 1)
const UPLOAD_END := 0x20000008    # klient → serwer: {id serwera} — koniec (0x1005bd31)
const UPLOAD_REQ := 0x30000008    # serwer → klient: prośba o plik {id klienta, id serwera, tryb 1, ścieżka} 0x8c B
const UPLOAD_ACK := 0x30000009    # serwer → klient: {id serwera} — gotowy do odbioru (0x1005b74f…)
const PING_DT := 1.0
const KINDS := ["MGun", "Cannon", "Rocket", "Bomb", "Missile", "ABomb", "ParaMine"]

var df                       # dogfight.gd
var game                     # mission_game.gd
var is_server := false
var server: OaNetUdp.Server
var client: OaNetUdp.Client
var my_id := 0               # numer gracza sieciowego (serwer: 1)
var joined := false          # klient: po 0x0d
var status := ""
var t0 := 0
var _state_acc := 0
var _ping_acc := 0.0
var _pending_join := {}      # serwer: id połączenia → {name, type}
var types_by_id := {}        # identyfikator typu → nazwa (serwer: z type_ids; klient: z EVENT_TYPE_SETID)
var my_type_ids := {}        # klient: nazwa → identyfikator (EVENT_TYPE_SETID)
var net_actor := {}          # uid sieciowy (gracz << 24 | n) → uid lokalny
var actor_net := {}          # uid lokalny → uid sieciowy
var _next_inst := 1          # n w uid sieciowym własnych instancji (pomiar: samolot 1, broń 2)
var _sent_by := {}           # uid → ostatnio wysłany stan pojazdu (AfVehicle +0x4d8…+0x51c)
var net_pickups := {}         # uid sieciowy znajdźki → słownik znajdźki portu (mission_game.pickups) [Etap 201]
var _puppet_weapons := {}     # uid broni kukły → {kind, owner}
var _own_weapons := {}
var _pending_proj := {}
var _beam_prev := false
var _beam_tgt := -1
var _beam_kind := ""
var ia_net := {}              # serwer: uid lokalny obiektu interaktywnego → uid sieciowy 0xfe… (Etap 203)
var _ia_pending := {}         # klient: uid sieciowy → typ (0x89 przed 0x73)
var net_ia := {}              # klient: uid sieciowy → uid lokalny (po nazwie 0x73)       # uid pocisku innej maszyny → {kind, tech} (0x89 przed 0xe2)        # rodzaj broni własnego samolotu → uid sieciowy broni
var srv_actors := {}         # serwer: uid → uid sieciowy samolotów bez gracza (0xfe…; Etap 200)
var _next_srv := 0x100       # numeracja samolotów serwera portu [projekt własny: oryginał — licznik świata]
var _seq := 0                # +0x14 stanu (numer)
var _fire_prev := [false, false]
var remote_fire := {}        # uid lokalny kukły → [primary, secondary]
var _state_seq := {}         # uid lokalny kukły → ostatni numer stanu
var log_events := false
var type_ids := {}           # serwer: nazwa typu → identyfikator (EVENT_TYPE_REQID → SETID, licznik jak 0x1002836c)
var _next_type_id := 1
var _files := {}             # serwer: id przesyłania → {conn, data, off}
var _uploads := {}           # serwer: id przesyłania → {conn, name, data, size} (odbiór pliku naklejki)
var _cpush := {}             # klient: wysyłane naklejki, klucz +0x10 rekordu (własny id, po 0x30000008 id serwera) → {name, data, size}
var _cget := {}              # klient: pobierane naklejki, klucz jak wyżej (po 0x30000005 id serwera) → {name, data, size, wait}
var _next_file_id := 1

func now() -> int:
	return Time.get_ticks_msec()

# ------------------------------------------------------------------ start
func host(port: int, gamename: String, level: String, maxplayers: int) -> bool:
	is_server = true
	server = OaNetUdp.Server.new()
	if not server.open(port):
		status = "Nie można otworzyć portu %d" % port
		return false
	server._next_id = 2
	server.auto_player_id = true
	server.max_conns = maxplayers - 1
	my_id = 1
	joined = true
	server.info = {"guid": _guid(), "host": _local_ip(), "gamename": gamename, "mission": "Dogfight", "level": level,
		"players": 1, "maxplayers": maxplayers, "flag": 1}
	status = "Serwer %s:%d" % [_local_ip(), port]
	game._log("sieć: serwer na porcie %d (%s, poziom %s)" % [port, gamename, level])
	return true

func join(addr: String, port: int) -> bool:
	if OS.has_environment("OA_NET_TEST_STICKER"):   # test (Etap 245): naklejka wierzchu z pliku user://Stickers bez user.ini [test]
		Controls.set_var("playersticker1", OS.get_environment("OA_NET_TEST_STICKER"))
	is_server = false
	client = OaNetUdp.Client.new()
	if not client.open():
		status = "Nie można otworzyć gniazda"
		return false
	client.connect_to(addr, port, now())
	status = "Łączenie z %s:%d…" % [addr, port]
	game._log("sieć: łączenie z %s:%d" % [addr, port])
	return true

static func _guid() -> PackedByteArray:
	var b := PackedByteArray()
	for i in 16:
		b.append(randi() & 0xff)
	return b

# adres w NetServerInfo: najpierw sieci domowe 192.168.* / 10.*, potem inne (172.16–31.* to zwykle mosty Dockera —
# Etap 198: lista oryginału pokazywała 172.18.0.1) [projekt własny]
static func _local_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		if a.count(".") != 3 or a.begins_with("127.") or a.begins_with("169.254."):
			continue
		if a.begins_with("192.168.") or a.begins_with("10."):
			return a
		if best == "":
			best = a
	return best if best != "" else "127.0.0.1"

# ------------------------------------------------------------------ zapis pól
static func _f(v: float) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_float(0, v)
	return b

static func _v3(v: Vector3) -> PackedByteArray:
	return _f(v.x) + _f(v.y) + _f(v.z)

static func _rv3(d: PackedByteArray, o: int) -> Vector3:
	return Vector3(d.decode_float(o), d.decode_float(o + 4), d.decode_float(o + 8))

func _ev(code: int, target: int, extra: PackedByteArray, sender := 0) -> PackedByteArray:
	return OaNetEvent.make(code, target, extra, true, sender if sender else (my_id << 24))

# wysyłka zdarzenia: klient → serwer; serwer → wszyscy klienci (poza `skip_conn`)
# `game` — zdarzenie aktorów (tworzenie, stan, strzał): tylko do klientów po INIT_REQ (wczytany poziom). Etap 198:
# klient oryginału, który dostał 0x89 przed wczytaniem poziomu, padał w konstruktorze NfActor (0x10026086 — świat
# z 0x100477b0 pusty) [pomiar + kod]
var ready_conns := {}
var active_conns := {}   # Etap 241: gracze aktywni (0xf / 0x10) — NfPlayer +0x28 [kod]

func send(ev: PackedByteArray, reliable := true, skip_conn := 0, game := false) -> void:
	if is_server:
		for c in server.conns:
			if c.id != skip_conn and _conn_joined(c.id) and (not game or ready_conns.has(c.id)):
				server.put(c.id, OaNetUdp.SERVER_DATA, ev, reliable, now())
	elif client and client.state == 2:
		client.put(OaNetUdp.CLIENT_DATA, ev, reliable, now())

func _conn_joined(cid: int) -> bool:
	return df.net_index(cid) >= 0

# ------------------------------------------------------------------ pętla
func step(delta: float) -> void:
	var t := now()
	if (is_server and server == null) or (not is_server and client == null):
		return
	var msgs: Array = server.poll(t) if is_server else client.poll(t)
	for m in msgs:
		_on_msg(m)
	_ping_acc += delta
	if is_server:   # serwer oryginału pinguje klientów (≈ 1 s) [pomiar Etapu 190]; port — tylko bezczynnych (Etap 194)
		server.ping_idle(t)
		if _ping_acc >= PING_DT:
			_ping_acc = 0.0
			server.info["players"] = 1 + server.conns.size()
	_state_acc += int(delta * 1000.0)
	if joined and _state_acc >= STATE_REQ_MS:   # STATE_REQ co 133 ms, nadmiar przenoszony (0x10041f55…) [kod]
		_state_acc %= STATE_REQ_MS
		_state_check(int(df.players[0].get("uid", 0)))
		if is_server:
			_server_ia_scan()
			_server_pickups_scan()
			_server_actors_scan()
			for su in srv_actors.keys():
				_state_check(su)
			_bath_states()
		else:
			_hide_local_server_aircraft()
			_hide_local_pickups()
	if not is_server and joined and _team_sent != -1:
		_send_team()
	_update_puppets(delta)
	if OS.has_environment("OA_NET_TRACK"):   # diagnostyka R13 (Etap 211): położenia samolotów serwera co 0.5 s
		_track_acc += delta
		if _track_acc >= 0.5:
			_track_acc = 0.0
			for nu in net_actor:
				var lu: int = net_actor[nu]
				if (int(nu) >> 24) == 0xfe and game.actors.has(lu) and game.actors[lu]["node"] is Node3D:
					var gp := _gv((game.actors[lu]["node"] as Node3D).global_position)
					game._log("TRACK %x %s %.2f %.2f %.2f żywy %s" % [nu, game.actors[lu]["type"], gp.x, gp.y, gp.z, game.actors[lu]["alive"]])
	if is_server:
		server.flush()
	elif client:
		client.flush()

func _on_msg(m: Dictionary) -> void:
	var t := int(m["type"])
	if is_server:
		match t:
			OaNetUdp.CONNECT:
				game._log("sieć: połączenie %d z %s" % [int(m["conn"]), (m["data"] as PackedByteArray).get_string_from_ascii()])
				_pending_join[int(m["conn"])] = {"name": "Gracz %d" % int(m["conn"]), "type": "AcSpitfire"}
			OaNetUdp.DISCONNECT:
				_player_left(int(m["conn"]), (m["data"] as PackedByteArray).get_string_from_ascii())
			OaNetUdp.CLIENT_DATA:
				_server_event(int(m["conn"]), m["data"])
			FILE_REQ:
				_file_request(int(m["conn"]), m["data"])
			FILE_ACK:
				_file_send_next(int(m["conn"]), m["data"])
			FILE_PUSH:
				_upload_request(int(m["conn"]), m["data"])
			UPLOAD_INFO:
				_upload_info(int(m["conn"]), m["data"])
			UPLOAD_DATA:
				_upload_data(int(m["conn"]), m["data"])
			UPLOAD_END:
				_upload_end(int(m["conn"]), m["data"])
	else:
		match t:
			OaNetUdp.CONNECTED:
				status = "Połączono — dołączanie…"
			OaNetUdp.PLAYER_ID:
				my_id = (m["data"] as PackedByteArray).decode_u32(0)
				game._log("sieć: PlayerID = %d" % my_id)
				_send_join()
			OaNetUdp.DISCONNECTED:
				status = "Rozłączono (%s)" % (m["data"] as PackedByteArray).get_string_from_ascii()
				game._log("sieć: " + status)
				joined = false
				df.net_disconnected(status)
			OaNetUdp.SERVER_DATA:
				_client_event(m["data"])
			UPLOAD_REQ, UPLOAD_ACK, FILE_INFO, FILE_DATA, FILE_END:
				_client_file(t, m["data"])

# klient: sekwencja dołączenia NfMain 0x10045d30 [kod]
func _send_join() -> void:
	var p: Dictionary = df.players[0]
	for tn in df.AIRCRAFT_LIST + ["WpMGun"] + weapon_types() + Array(game.PICKUP_TYPES) + IA_TYPES + ["FxBubbleTail", "FxDDSmokeTail", "FxDDFireTail", "FxExplosionAnim", "FxUwExplosionAnim"]:
		client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.string_event(OaNetEvent.TYPE_REQID, OaNetEvent.TO_TYPES, String(tn)), true, now())
	var tid: int = df.AIRCRAFT_LIST.find(String(p["type"]))
	for ev in OaNetEvent.client_join(String(p["type"]), tid, String(p["name"]), 0):
		client.put(OaNetUdp.CLIENT_DATA, ev, true, now())

# ------------------------------------------------------------------ serwer: zdarzenia klientów
func _server_event(cid: int, raw: PackedByteArray) -> void:
	var ev := OaNetEvent.parse(raw)
	if ev.is_empty():
		return
	var code := int(ev["code"])
	var d: PackedByteArray = ev["data"]
	# nadawca = numer gracza połączenia << 24 (PollRemote 0x1005b3f1) [kod]
	var fwd := raw.slice(0, int(ev["size"]))
	fwd.encode_u32(9, cid << 24)
	if log_events:
		game._log("sieć: od %d zdarzenie 0x%x (%d B)" % [cid, code, fwd.size()])
	match code:
		OaNetEvent.PLAYER_TYPE_SET:
			var pj: Dictionary = _pending_join.get(cid, {})
			pj["type"] = OaNetEvent.data_string(d)
			_pending_join[cid] = pj
		OaNetEvent.PLAYER_NAME_SET:
			var pj2: Dictionary = _pending_join.get(cid, {})
			pj2["name"] = OaNetEvent.data_string(d)
			_pending_join[cid] = pj2
		OaNetEvent.PLAYER_REQ:
			_accept(cid)
		PLAYER_TYPE_CHANGE:   # 0x12: nowy typ gracza (wybór modelu); serwer stosuje i rozsyła z celem = gracz [kod 0x1004972b]
			if d.size() >= 64:
				if df.net_index(cid) >= 0:
					df.net_set_type(cid, OaNetEvent.data_string(d))
					fwd.encode_u32(0xd, cid << 24)
					send(fwd, true, cid)
				else:
					var pj3: Dictionary = _pending_join.get(cid, {})
					pj3["type"] = OaNetEvent.data_string(d)
					_pending_join[cid] = pj3
		APPLY_DAMAGE:   # 0x7d od klienta do pojazdu: APPLYDAMAGE liczy serwer (0x1001edc2 → 0x10028a30) [kod]
			var e7d := OaNetEvent.parse(fwd)
			if d.size() >= 8 and net_actor.has(int(e7d["target"])):
				var vu := int(net_actor[int(e7d["target"])])
				var su := int(net_actor.get(int(d.decode_u32(4)), vu))
				if log_events:
					game._log("sieć: obrażenia %.1f od klienta %d dla %d" % [d.decode_float(0), cid, vu])
				game.damage(vu, d.decode_float(0), su)
		WEAPON_USE:   # wybór broni pobocznej pojazdu klienta — dalej do pozostałych [pomiar]
			send(fwd, true, cid, true)
		OaNetEvent.PLAYER_STAT:   # 0x15 drużyna gracza (po przyjęciu); wcześniejsze 0x15 z sekwencji dołączenia pomijane
			if df.net_index(cid) >= 0 and d.size() >= 4:
				df.net_set_team(cid, int(d.decode_u32(0)))
				fwd.encode_u32(0xd, cid << 24)
				send(fwd, true, cid)
		OaNetEvent.TYPE_REQID:   # baza typów serwera (0x10027c9b): identyfikator dla nazwy, nowy z licznika
			var tn := OaNetEvent.data_string(d)
			server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.make(OaNetEvent.TYPE_SETID, OaNetEvent.TO_TYPES, OaNetEvent.str64(tn) + OaNetEvent.u32(type_id(tn))), true, now())
		MISSION_REQ:   # NfMain 0x100478d9…0x10047b0f: netlevel, nl_checksum, potem MISSION_SET z nazwą trybu
			_mission_reply(cid)
		CHAT:   # Etap 261: także NfEventString128 / 256 (wiadomości graczy, polecenie „message”) [kod]
			df.net_message(OaNetEvent.data_string(d, 0, d.size()))
			send(fwd, true, cid)
		PLAYER_ACTIVATE, PLAYER_DEACTIVATE:   # NfServer::ProcessEvent 0x1005a73f / 0x1005a79b: +0x28 i rozesłanie dalej [kod]
			if code == PLAYER_ACTIVATE:
				active_conns[cid] = true
			else:
				active_conns.erase(cid)
			send(fwd, true, cid)
		SPAWN_REQ:
			_spawn_reply(cid)
		INIT_REQ:   # klient po wczytaniu poziomu prosi wszystkich o stan (0x1 → 0xfe; AfVehicle INIT_REQ 0x1001e718) [kod]
			if int(ev["target"]) == 0xfe000000:
				ready_conns[cid] = true
				_send_existing(cid)
		CREATE_INST, SETPOS, SETMATRIXROT, SETROOM, SKIN, STICKER, SET_TEAM, ACTIVATE, SPAWNED, SETPRIMARYACTOR, \
				W_SETOWNER, W_ADDSLOTPOS, W_SETTECH, W_SETAMMO, PRIMARY_ATTACK, SECONDARY_ATTACK, PROJ_INIT, WEAPON_SETBEAM, BEAM_CONNECT:
			_apply_game_event(code, OaNetEvent.parse(fwd))
			send(fwd, true, cid, true)
		AC_STATE:
			_apply_game_event(code, OaNetEvent.parse(fwd))
			send(fwd, false, cid, true)
		SCORE_ADD, FRAG, DEATH:
			# Etap 202: wynik liczy serwer (Destroy po 0x33 / obrażeniach); klient oryginału tych zdarzeń nie wysyła, a serwer
			# oryginału, który je dostał od portu, liczył śmierć podwójnie [pomiar] — port je pomija [projekt własny]
			if log_events:
				game._log("sieć: pominięte zdarzenie wyniku 0x%x od klienta %d" % [code, cid])
		DESTROYED:   # 0x33 {1} do własnego pojazdu: serwer liczy zniszczenie (AfVehicle 0x1001e5e5 → Destroy) [kod]
			var e33 := OaNetEvent.parse(fwd)
			if d.size() >= 1 and d[0] != 0 and net_actor.has(int(e33["target"])):
				df.net_server_death(int(net_actor[int(e33["target"])]))
			send(fwd, true, cid, true)
		KILLED, DELUID:   # usunięcie pojazdu klienta — u serwera i pozostałych wrak
			_apply_death_event(code, OaNetEvent.parse(fwd))
			send(fwd, true, cid, true)
		_:
			pass

# odpowiedź na EVENT_PLAYER_REQ (NfServer::ProcessEvent 0x1005a610) [kod]; potem nazwy / typy graczy i ustawienia
func _accept(cid: int) -> void:
	if df.net_index(cid) >= 0:
		return
	var pj: Dictionary = _pending_join.get(cid, {"name": "Gracz %d" % cid, "type": "AcSpitfire"})
	var existing: Array = df.net_ids()
	for ev in OaNetEvent.server_accept(existing):
		server.put(cid, OaNetUdp.SERVER_DATA, ev, true, now())
	for e in df.players:   # [projekt własny] nazwy i typy istniejących graczy dla nowego klienta
		server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.make(OaNetEvent.PLAYER_NAME_SET, OaNetEvent.TO_SERVER, OaNetEvent.str64(String(e["name"])), true, int(e["net"]) << 24), true, now())
		server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.make(OaNetEvent.PLAYER_TYPE_SET, OaNetEvent.TO_SERVER, OaNetEvent.str64(String(e["type"])) + OaNetEvent.u32(0), true, int(e["net"]) << 24), true, now())
	for kv in [["dogfight_timelimit", str(df.timelimit)], ["dogfight_fraglimit", str(df.fraglimit)], ["dogfight_teamplay", "1" if df.teamplay else "0"]]:
		server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.string_event(CONSOLE_VAR, OaNetEvent.TO_CLIENT, "%s %s" % kv), true, now())
	# nowy gracz dla pozostałych: PLAYER_CREATE + nazwa + typ
	var create := OaNetEvent.make(OaNetEvent.PLAYER_CREATE, OaNetEvent.TO_SERVER, OaNetEvent.u32(0) + OaNetEvent.u32(cid) + OaNetEvent.u32(0), true, cid << 24)
	send(create, true, cid)
	send(OaNetEvent.make(OaNetEvent.PLAYER_NAME_SET, OaNetEvent.TO_SERVER, OaNetEvent.str64(String(pj["name"])), true, cid << 24), true, cid)
	send(OaNetEvent.make(OaNetEvent.PLAYER_TYPE_SET, OaNetEvent.TO_SERVER, OaNetEvent.str64(String(pj["type"])) + OaNetEvent.u32(0), true, cid << 24), true, cid)
	df.net_add_player(cid, String(pj["name"]), String(pj["type"]))
	# stan pojawionych już samolotów dla nowego gracza
	_send_score_to(cid)
	game._log("sieć: gracz %d „%s” (%s) przyjęty" % [cid, pj["name"], pj["type"]])

# pojawione samoloty dla nowego gracza — ta sama sekwencja tworzenia [projekt własny w miejscu odpowiedzi INIT_REQ]
func _send_existing(cid: int) -> void:
	for e in df.players:
		var eu := int(e.get("uid", 0))
		if int(e["net"]) != cid and eu and game.actors.has(eu) and game.actors[eu]["alive"] and actor_net.has(eu):
			for ev in creation_events(eu, int(e["net"]), int(actor_net[eu])):
				server.put(cid, OaNetUdp.SERVER_DATA, ev, true, now())
	for iu in ia_net:
		for ev in ia_events(int(iu)):
			server.put(cid, OaNetUdp.SERVER_DATA, ev, true, now())
	for pk in game.pickups:
		if pk.has("nu"):
			for ev in pickup_events(pk):
				server.put(cid, OaNetUdp.SERVER_DATA, ev, true, now())
	for su in srv_actors:
		if game.actors.has(su) and game.actors[su]["alive"]:
			for ev in creation_events(su, 0xfe, int(srv_actors[su])):
				server.put(cid, OaNetUdp.SERVER_DATA, ev, true, now())

func type_id(tname: String) -> int:
	if not type_ids.has(tname):
		type_ids[tname] = _next_type_id
		_next_type_id += 1
	return int(type_ids[tname])

func _mission_reply(cid: int) -> void:
	var level := String(server.info.get("level", ""))
	var lv := OaHouseLevel.parse_level(OaHouseLevel.load_bytes(level))
	for s in ["netlevel %s" % level, "nl_checksum %d" % int(lv.get("gccs", 0))]:
		server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.string_event(CONSOLE_VAR, OaNetEvent.TO_CLIENT, s), true, now())
	server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.string_event(MISSION_SET, OaNetEvent.TO_CLIENT, "Dogfight"), true, now())
	game._log("sieć: misja dla %d — poziom %s, GCCS %d" % [cid, level, int(lv.get("gccs", 0))])

# prośba o plik (0x1005bb48): 0x8c B — +4 id klienta, +8 tryb, +9 ścieżka (bez „..”, „:”, „\\”/„/” na początku);
# port wysyła poziomy (*.level) po nazwie pliku i naklejki (user\\save\\stickers\\*.tga) [uproszczenie: inne pliki puste]; tryb kawałek-na-potwierdzenie (`+0xd` = 0)
func _file_request(cid: int, d: PackedByteArray) -> void:
	if d.size() != 0x8c:
		return
	var path := OaNetEvent.data_string(d, 9)
	if path.contains("..") or path.contains(":") or path.begins_with("\\") or path.begins_with("/"):
		return
	var data := PackedByteArray()
	if path.get_extension().to_lower() == "level":
		data = OaHouseLevel.load_bytes(path.replace("\\", "/").get_file().get_basename())
	elif sticker_name_of(path) != "":   # Etap 225: plik naklejki dla klienta bez niego (GetRemoteFile z 0x38) [kod]
		data = sticker_bytes(sticker_name_of(path))
	var fid := _next_file_id
	_next_file_id += 1
	_files[fid] = {"conn": cid, "data": data, "off": 0}
	var r := OaNetEvent.u32(d.decode_u32(4)) + OaNetEvent.u32(fid) + OaNetEvent.u32(0) + OaNetEvent.u32(data.size())
	r.resize(0x18)
	server.put(cid, FILE_INFO, r, true, now())
	game._log("sieć: plik „%s” dla %d (%d B)" % [path, cid, data.size()])

func _file_send_next(cid: int, d: PackedByteArray) -> void:   # 0x1005ba4e…0x1005bae5
	if d.size() < 4 or not _files.has(int(d.decode_u32(0))):
		return
	var fid := int(d.decode_u32(0))
	var f: Dictionary = _files[fid]
	if int(f["conn"]) != cid:
		return
	var data: PackedByteArray = f["data"]
	var off := int(f["off"])
	var part := data.slice(off, off + FILE_CHUNK)
	if part.size() > 0:
		server.put(cid, FILE_DATA, OaNetEvent.u32(fid) + part, true, now())
	f["off"] = off + part.size()
	if part.size() < FILE_CHUNK:
		server.put(cid, FILE_END, OaNetEvent.u32(fid), true, now())
		_files.erase(fid)

# ------------------------------------------------------------------ pliki naklejek (Etap 225, R82)
# Kod AfEngine [kod]:
# - właściciel pojazdu przy 0x38 (AfVehicle 0x1001e664…): ścieżka „user\save\stickers\%s.tga”; własny pojazd →
#   UploadFile (0x1005c570: plik musi istnieć, rekord +0x10 = licznik +0x124, tryb +0xd = 1; 0x20000005 0x8c B:
#   +4 id, +8 tryb, +9 ścieżka; czeka do 5 s), cudzy u klienta bez pliku → GetRemoteFile (0x1005c290, czeka do końca),
#   potem tekstura (0x1005bfc0) — u serwera bez pliku naklejka nie powstaje;
# - serwer na 0x20000005 (0x1005b42f): plik jest (0x10027a40) → 0x30000007 {id klienta} („Upload request rejected”),
#   inaczej rekord odbioru (+0xe = 1, +0xd = 1, id = +0x124) i 0x30000008 {id klienta, id serwera, 1, ścieżka};
# - klient na 0x30000008 (0x1005bc33): rekord po id klienta, +0x10 := id serwera, 0x20000006 0x18 B {id serwera,
#   id serwera, tryb, rozmiar (0 przy transfer_enabled = false)}; serwer (0x1005b703): rozmiar, 0x30000009 {id serwera},
#   plik do zapisu; klient (0x1005b8df, tryb 1): wszystkie kawałki 0x20000007 {id serwera, ≤ 0x320 B} od razu, potem
#   0x20000008 {id serwera}; serwer zapisuje kawałki bez potwierdzeń (0x1005b82e) i zamyka plik na 0x20000008.
# Port: zapis w user://Stickers (plików gry nie zmieniamy), istnienie = user://Stickers albo dane gry; przesyłanie bez
# blokowania gry [uproszczenie: oryginał czeka w UploadFile / GetRemoteFile]; tylko ścieżki naklejek [projekt własny].
static func sticker_name_of(path: String) -> String:
	var p := path.replace("/", "\\")
	if not p.to_lower().begins_with("user\\save\\stickers\\") or not p.to_lower().ends_with(".tga") or p.get_slice_count("\\") != 4:
		return ""
	var n := p.get_slice("\\", 3).get_basename()
	return "" if n == "" or n.contains("\\") or n.contains("..") else n

static func sticker_path(name: String) -> String:
	return "user\\save\\stickers\\%s.tga" % name

static func sticker_bytes(name: String) -> PackedByteArray:
	if name == "" or name == "0":
		return PackedByteArray()
	var up := "user://Stickers/%s.tga" % name
	if FileAccess.file_exists(up):
		return FileAccess.get_file_as_bytes(up)
	return OaUi.read("User/Save/Stickers/%s.tga" % name)

func _store_sticker(name: String, data: PackedByteArray) -> bool:
	if name == "" or data.is_empty() or not sticker_bytes(name).is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://Stickers"))
	var f := FileAccess.open("user://Stickers/%s.tga" % name, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(data)
	f.close()
	game.Skins.forget_sticker(name)
	return true

func _upload_request(cid: int, d: PackedByteArray) -> void:   # 0x1005b42f
	if d.size() != 0x8c:
		return
	var path := OaNetEvent.data_string(d, 9)
	if path.contains("..") or path.contains(":") or path.begins_with("\\") or path.begins_with("/"):
		return
	var name := sticker_name_of(path)
	if name == "" or not sticker_bytes(name).is_empty():
		server.put(cid, FILE_END, OaNetEvent.u32(d.decode_u32(4)), true, now())
		game._log("sieć: naklejka „%s” od %d — serwer już ma (0x30000007)" % [path, cid])
		return
	var sid := _next_file_id
	_next_file_id += 1
	_uploads[sid] = {"conn": cid, "name": name, "data": PackedByteArray(), "size": -1}
	var r := OaNetEvent.u32(d.decode_u32(4)) + OaNetEvent.u32(sid) + PackedByteArray([1]) + path.to_ascii_buffer()
	r.resize(0x8c)
	server.put(cid, UPLOAD_REQ, r, true, now())
	game._log("sieć: naklejka „%s” od %d — prośba o plik (0x30000008, id %d)" % [path, cid, sid])

func _upload_info(cid: int, d: PackedByteArray) -> void:   # 0x1005b703
	if d.size() != 0x18 or not _uploads.has(int(d.decode_u32(0))):
		return
	var sid := int(d.decode_u32(0))
	var u: Dictionary = _uploads[sid]
	if int(u["conn"]) != cid:
		return
	u["size"] = int(d.decode_u32(0xc))
	server.put(cid, UPLOAD_ACK, OaNetEvent.u32(d.decode_u32(4)), true, now())

func _upload_data(cid: int, d: PackedByteArray) -> void:   # 0x1005b82e
	if d.size() <= 4 or not _uploads.has(int(d.decode_u32(0))) or int(_uploads[int(d.decode_u32(0))]["conn"]) != cid:
		return
	var u: Dictionary = _uploads[int(d.decode_u32(0))]
	u["data"] = (u["data"] as PackedByteArray) + d.slice(4)   # PackedByteArray to wartość — przypisanie

func _upload_end(cid: int, d: PackedByteArray) -> void:   # 0x1005bd31
	if d.size() != 4 or not _uploads.has(int(d.decode_u32(0))):
		return
	var u: Dictionary = _uploads[int(d.decode_u32(0))]
	if int(u["conn"]) != cid:
		return
	_uploads.erase(int(d.decode_u32(0)))
	var data: PackedByteArray = u["data"]
	var ok := int(u["size"]) > 0 and data.size() == int(u["size"]) and _store_sticker(String(u["name"]), data)
	game._log("sieć: naklejka „%s” od %d — %s (%d B)" % [u["name"], cid, "zapisana" if ok else "odrzucona", data.size()])

# klient: wysłanie własnych naklejek po sekwencji tworzenia (0x38 ×3 → UploadFile dla każdej istniejącej)
func _push_stickers() -> void:
	if is_server or client == null:
		return
	for k in 3:
		var n := Controls.get_var("playersticker%d" % (k + 1), "")
		if n == "" or n == "0" or sticker_bytes(n).is_empty():
			continue
		var dup := false
		for key in _cpush:
			if String(_cpush[key]["name"]) == n:
				dup = true   # „File transfer: Waiting for file” (0x1005c6d8) [kod]
		if dup:
			continue
		var fid := _next_file_id
		_next_file_id += 1
		_cpush[fid] = {"name": n, "data": sticker_bytes(n), "size": sticker_bytes(n).size(), "seq": fid}
		var r := OaNetEvent.u32(0) + OaNetEvent.u32(fid) + PackedByteArray([1]) + sticker_path(n).to_ascii_buffer()
		r.resize(0x8c)
		client.put(FILE_PUSH, r, true, now())
		game._log("sieć: wysyłanie naklejki „%s” (0x20000005, id %d)" % [n, fid])

# klient: naklejka cudzego pojazdu bez pliku — pobranie od serwera (GetRemoteFile, tryb kawałek-na-potwierdzenie)
func _get_remote_sticker(name: String, uid: int, slot: int) -> void:
	for key in _cget:
		var x: Dictionary = _cget[key]
		if String(x["name"]) == name:
			(x["wait"] as Array).append([uid, slot])
			return
	var fid := _next_file_id
	_next_file_id += 1
	_cget[fid] = {"name": name, "data": PackedByteArray(), "size": -1, "wait": [[uid, slot]], "seq": fid}
	var r := OaNetEvent.u32(0) + OaNetEvent.u32(fid) + PackedByteArray([0]) + sticker_path(name).to_ascii_buffer()
	r.resize(0x8c)
	client.put(FILE_REQ, r, true, now())
	game._log("sieć: pobieranie naklejki „%s” (0x20000003, id %d)" % [name, fid])

# Rekordy oryginału są na jednej liście z wyszukiwaniem po +0x10 (0x1005c250); port trzyma wysyłane i pobierane
# osobno (typ komunikatu wskazuje rodzaj; 0x30000007 kończy oba — przy kolizji numerów nowszy rekord, jak głowa listy).
func _client_file(t: int, d: PackedByteArray) -> void:
	if d.size() < 4:
		return
	var key := int(d.decode_u32(0))
	match t:
		UPLOAD_REQ:   # 0x1005bc33: +0x10 := id serwera, 0x20000006
			if d.size() != 0x8c or not _cpush.has(key):
				return
			var x: Dictionary = _cpush[key]
			var sid := int(d.decode_u32(4))
			_cpush.erase(key)
			_cpush[sid] = x
			var r := OaNetEvent.u32(sid) + OaNetEvent.u32(sid) + PackedByteArray([d[8], 0, 0, 0]) + OaNetEvent.u32(int(x["size"]))
			r.resize(0x18)
			client.put(UPLOAD_INFO, r, true, now())
		UPLOAD_ACK:   # 0x1005b8df, tryb 1: wszystkie kawałki, potem 0x20000008
			if not _cpush.has(key):
				return
			var x2: Dictionary = _cpush[key]
			_cpush.erase(key)
			var data: PackedByteArray = x2["data"]
			var off := 0
			while true:
				var part := data.slice(off, off + FILE_CHUNK)
				if part.size() > 0:
					client.put(UPLOAD_DATA, OaNetEvent.u32(key) + part, true, now())
				off += part.size()
				if part.size() < FILE_CHUNK:
					break
			client.put(UPLOAD_END, OaNetEvent.u32(key), true, now())
			game._log("sieć: naklejka „%s” wysłana (%d B)" % [x2["name"], data.size()])
		FILE_INFO:    # 0x1005b703 po stronie klienta: +0x10 := id serwera, potwierdzenie
			if d.size() < 0x10 or not _cget.has(key):
				return
			var x3: Dictionary = _cget[key]
			var sid2 := int(d.decode_u32(4))
			x3["size"] = int(d.decode_u32(0xc))
			_cget.erase(key)
			_cget[sid2] = x3
			client.put(FILE_ACK, OaNetEvent.u32(sid2), true, now())
		FILE_DATA:    # 0x1005b82e, tryb 0: kawałek i potwierdzenie
			if not _cget.has(key):
				return
			var x4: Dictionary = _cget[key]
			x4["data"] = (x4["data"] as PackedByteArray) + d.slice(4)   # PackedByteArray to wartość — przypisanie
			client.put(FILE_ACK, OaNetEvent.u32(key), true, now())
		FILE_END:     # 0x1005bd31: koniec pobierania albo „serwer już ma” przy wysyłaniu
			# przy tym samym numerze wygrywa nowszy rekord (głowa listy +0x128 — 0x1005c849 / 0x1005c250) [kod]
			if _cget.has(key) and not (_cpush.has(key) and int(_cpush[key]["seq"]) > int(_cget[key]["seq"])):
				var x5: Dictionary = _cget[key]
				_cget.erase(key)
				var data2: PackedByteArray = x5["data"]
				var ok := int(x5["size"]) > 0 and data2.size() == int(x5["size"]) and _store_sticker(String(x5["name"]), data2)
				game._log("sieć: naklejka „%s” pobrana — %s (%d B)" % [x5["name"], "zapisana" if ok else "błąd", data2.size()])
				if ok:
					for w in x5["wait"]:
						df.net_puppet_sticker(int(w[0]), int(w[1]), String(x5["name"]))
			elif _cpush.has(key):
				game._log("sieć: naklejka „%s” — serwer już ma" % _cpush[key]["name"])
				_cpush.erase(key)

func _player_left(cid: int, why: String) -> void:
	ready_conns.erase(cid)
	active_conns.erase(cid)
	_pending_join.erase(cid)
	if df.net_index(cid) < 0:
		return
	send(_ev(LEFT, OaNetEvent.TO_SERVER, PackedByteArray(), cid << 24), true, cid)
	df.net_remove_player(cid, why)

# ------------------------------------------------------------------ klient: zdarzenia serwera
func _client_event(raw: PackedByteArray) -> void:
	var ev := OaNetEvent.parse(raw)
	if ev.is_empty():
		return
	var code := int(ev["code"])
	var pid := int(ev["player"])
	var d: PackedByteArray = ev["data"]
	if log_events:
		game._log("sieć: zdarzenie 0x%x od gracza %d (%d B)" % [code, pid, int(ev["size"])])
	if _net_tails.has(int(ev["target"])) and code in [SETCREATOR, PYRO_SETCOLOR, PYRO_SETLIFETIME, PYRO_SETCOMPLEXITY, PYRO_SETRADIUS, SETVEL, PYRO_SETHEALTHRATIO, PYRO_SETTHRESHOLD, PYRO_SETMAXDAMAGE, PYRO_TRIGGER]:
		_tail_event(code, int(ev["target"]), d)
		return
	match code:
		OaNetEvent.PLAYER_ACCEPT:
			joined = true
			status = ""
			game._log("sieć: przyjęty jako gracz %d" % my_id)
			df.net_joined(my_id)
			client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(INIT_REQ, 0xfe000000), true, now())   # jak klient oryginału po wczytaniu
			# Etap 241: klient oryginału zaraz po INIT_REQ wysyła 0xf {id gracza} → 0xfd (pomiar `siec`, NfMain 0x10046614) —
			# bez tego serwer oryginału nie zaczyna nowej rundy (Dogfight.mode 0x10001e1c: wszyscy gracze z +0x28) [kod + pomiar]
			client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(PLAYER_ACTIVATE, 0xfd000000, OaNetEvent.u32(my_id)), true, now())
		OaNetEvent.PLAYER_REJECT:
			get_tree().create_timer(1.0).timeout.connect(func(): client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(OaNetEvent.PLAYER_REQ, OaNetEvent.TO_SERVER), true, now()))
		OaNetEvent.PLAYER_CREATE:
			var np := int(d.decode_u32(4))
			if np != my_id:
				df.net_add_player(np, "Gracz %d" % np, "AcSpitfire")
		OaNetEvent.PLAYER_STAT:
			if pid != my_id and d.size() >= 4:
				df.net_set_team(int(ev["target"]) >> 24, int(d.decode_u32(0)))
		OaNetEvent.PLAYER_NAME_SET:
			if pid != my_id:
				df.net_set_name(pid, OaNetEvent.data_string(d))
		OaNetEvent.PLAYER_TYPE_SET:
			if pid != my_id:
				df.net_set_type(pid, OaNetEvent.data_string(d))
		PLAYER_TYPE_CHANGE:
			if pid != my_id and d.size() >= 64:
				df.net_set_type(pid, OaNetEvent.data_string(d))
		CONSOLE_VAR:
			df.net_console_var(OaNetEvent.data_string(d))
		OaNetEvent.TYPE_SETID:   # baza typów (0x10027c9b…): nazwa + identyfikator serwera
			var tn := OaNetEvent.data_string(d)
			my_type_ids[tn] = int(d.decode_u32(64))
			types_by_id[int(d.decode_u32(64))] = tn
		SPAWN_AT:
			if d.size() >= 0x4d - 0x11:
				df.net_spawn_at(_gv(_rv3(d, 0)), basis_from_rows(_read_rows(d, 12)), room_of_id(int(d.decode_u32(0x38))))
		CREATE_INST, SETPOS, SETMATRIXROT, SETROOM, SKIN, STICKER, SET_TEAM, ACTIVATE, SPAWNED, AC_STATE, PRIMARY_ATTACK, \
				SECONDARY_ATTACK, HEALTH_SET, W_SETOWNER, W_SETAMMO, PROJ_INIT, WEAPON_SETBEAM, BEAM_CONNECT:
			_apply_game_event(code, ev)
		SCORE_ADD, FRAG, DEATH, KILLED, DELUID:
			if code == DELUID and d.size() >= 4 and net_pickups.has(int(d.decode_u32(0))):
				_remove_net_pickup(int(d.decode_u32(0)))
				return
			_apply_death_event(code, ev)
		ADD_WEAPON, ADD_AMMO, TECH_ADD, FUEL_ADD:
			_owner_pickup_event(code, ev)
		PICKED_UP:
			_remove_net_pickup(int(ev["target"]))
		IA_SETNAME, IA_LIGHT_ON, IA_SETCLOSED, IA_OPEN, IA_CLOSE, IA_BREAK, IA_EMPTY, IA_FILL:
			_client_ia_event(code, ev)
		SETVEL, AT_REST:
			_pickup_event(code, ev)
		SCORE_SET:
			if d.size() >= 8:
				df.net_score(int(ev["target"]) >> 24, int(d.decode_u32(0)), int(d.decode_u32(4)))
		CHAT:
			df.net_message(OaNetEvent.data_string(d, 0, d.size()))
		ROUND_OVER:
			if int(ev["target"]) == 0xfe000000:
				df.net_round_over()
		ROUND_START:
			if int(ev["target"]) == 0xfe000000:
				df.net_round_start()
		LEFT:
			df.net_remove_player(pid, "wyszedł")

# ------------------------------------------------------------------ rozgrywka (Etap 197 — formaty oryginału)
# układ gry → Godot: odbicie z (OaMission.game_position); macierz CcMatrixRot = wiersze macierzy wierszowej (R = Mᵀ);
# bryła samolotu w porcie obrócona o π wokół pionu (mission_game.create_actor, Etap 156)
const _S := Basis(Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))
static func _rpi() -> Basis:
	return Basis(Vector3.UP, PI)

static func _gv(v: Vector3) -> Vector3:          # wektor gry ↔ Godot (odbicie z)
	return Vector3(v.x, v.y, -v.z)

static func _gl(v: Vector3) -> Vector3:          # pseudowektor (moment pędu) przy odbiciu: −S·L
	return Vector3(-v.x, -v.y, v.z)

static func basis_from_rows(r: Array) -> Basis:  # 9 × f32 (wiersze M) → bryła samolotu w Godot
	var rr := Basis(Vector3(r[0], r[1], r[2]), Vector3(r[3], r[4], r[5]), Vector3(r[6], r[7], r[8]))
	return _S * rr * _S * _rpi()

static func rows_from_basis(b: Basis) -> Array:  # odwrotnie
	var rr := _S * b.orthonormalized() * _rpi().inverse() * _S
	return [rr.x.x, rr.x.y, rr.x.z, rr.y.x, rr.y.y, rr.y.z, rr.z.x, rr.z.y, rr.z.z]

static func rows_from_angles(rot: Vector3) -> Array:   # kąty AddStartPos (gra) → wiersze M (bez obrotu bryły)
	return rows_from_basis(OaMission.game_basis(rot) * _rpi())

static func _rows_bytes(r: Array) -> PackedByteArray:   # CcMatrixRot: 9 × f32 + 1.0, 1.0 (0x10058887…) [kod]
	var b := PackedByteArray()
	for x in r:
		b += _f(float(x))
	return b + _f(1.0) + _f(1.0)

static func _read_rows(d: PackedByteArray, o: int) -> Array:
	var r := []
	for i in 9:
		r.append(d.decode_float(o + i * 4))
	return r

func type_id_of(tname: String) -> int:
	return type_id(tname) if is_server else int(my_type_ids.get(tname, 0))

func type_name_of(tid: int) -> String:
	if is_server:
		for k in type_ids:
			if int(type_ids[k]) == tid:
				return k
		return ""
	return String(types_by_id.get(tid, ""))

static func room_id_of(room: String) -> int:     # CcRoom::GetRoomId = licznik CcWorld +0x8c (świat 0, pokoje od 1
	var i := OaAircraft.world_room_index(room)  # w kolejności tworzenia — Cc 0x10011323 / 0x100115d3) [kod + pomiar]
	return i + 1 if i >= 0 else 0

static func room_of_id(rid: int) -> String:
	return OaAircraft.world_room_name(rid - 1) if rid > 0 and rid - 1 < OaAircraft.world_room_count() else ""

# klient: prośba o pojawienie (0x17, 41 B: +0x11 numer pozycji albo −1, +0x15 coord3d, +0x21 u32, +0x25 kąt)
# 0x17 jak NfPlayer::Spawn (0x1005a340) [kod + pomiar]: bez nazwanego punktu startowego numer zostaje 0 z wyzerowanego
# zdarzenia (sscanf 0x1005a370 nie powiódł się, obiekt 0x1002d0a0 nie znaleziony), nadawca 0; serwer przy numerze ≠ −1
# bierze pozycję startową świata. Do Etapu 200 port wysyłał −1 z zerowym coord3d — serwer oryginału odpowiadał 0x18
# z (0, 0, 0) i pokojem 0 (pomiar: samolot portu spadał poza poziomem). +0x21 = 0x01000000 jak u klienta oryginału
# (2 pomiary; przy numerze ≠ −1 serwer tego pola nie czyta) [pomiar].
# Etap 207 [kod Dogfight.mode 0x10001b7d…0x10001bbc]: gracz dołączający do gry wysyła 0x15 {u32 drużyna} do 0xf0000000
# (własny gracz; Broadcast zamienia 0xf0 na numer gracza, 0x1005ab2f) — przetworzenie lokalne + do serwera; drużyna =
# właściwość 8 typu samolotu w grze zespołowej, inaczej numer gracza + 10 (pomiar Etapu 196: klient gracz 3 wysłał 0x0d)
# Port wysyła 0x15 przy prośbie o pojawienie i ponownie, gdy drużyna się zmieni (ustawienia serwera — gra zespołowa —
# przychodzą po przyjęciu) [projekt własny: moment wysłania]
var _team_sent := -1
func _send_team() -> void:
	var t: int = df.team_for(df.players[0], 0)
	if t != _team_sent and client:
		_team_sent = t
		client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(OaNetEvent.PLAYER_STAT, 0xf0000000, OaNetEvent.u32(t), true, my_id << 24), true, now())

func request_spawn() -> void:
	_send_team()
	var d := OaNetEvent.u32(0) + _v3(Vector3()) + OaNetEvent.u32(0x01000000) + _f(0.0)
	client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(SPAWN_REQ, my_id << 24, d, true, 0), true, now())

# serwer: odpowiedź 0x18 — pozycja startowa trybu (losowa wolna, Dogfight GetStartPosition) [kod / projekt własny]
func _spawn_reply(cid: int) -> void:
	var sp: Array = df.start_pos_for_net()
	var d := _v3(sp[1]) + _rows_bytes(rows_from_angles(sp[2])) + OaNetEvent.u32(room_id_of(String(sp[0])))
	server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.make(SPAWN_AT, cid << 24, d), true, now())

# właściciel po utworzeniu pojazdu: sekwencja jak klient oryginału (pomiar Etapu 196) — do serwera / od serwera do wszystkich
func announce_spawn(uid: int) -> void:
	_own_weapons.clear()   # nowy pojazd — nowe bronie
	var nu := (my_id << 24) | _next_inst
	_next_inst += 2
	net_actor[nu] = uid
	actor_net[uid] = nu
	for ev in creation_events(uid, my_id, nu):
		send(ev, true, 0, true)
	_push_stickers()   # Etap 225: UploadFile przy 0x38 własnego pojazdu (AfVehicle 0x1001e688) [kod]
	_sent_by.erase(uid)
	_send_state_now(uid)

# Etap 200 — samoloty bez gracza (CreateActor skryptu poziomu, np. Model8 AcMustang / Model9 AcBf109 w A_Clean_Fight).
# Pomiar z serwerem oryginału: serwer wysyła je klientom jako 0x89 typ + uid 0xfe…, broń, 0x6d / 0x72 / 0x90 / 0x37
# i stan 0x1000000 w locie — klient ich sam nie tworzy, tylko symuluje kukły [pomiar]. Port: serwer rozsyła własne
# (stan jak własny samolot, DELUID po zniszczeniu), klient chowa lokalne kopie ze skryptu (inaczej boty podwójne).
func _server_actors_scan() -> void:
	for uid in game.actors:
		var a: Dictionary = game.actors[uid]
		if a["kind"] != "air" or not a["alive"] or a.get("remote", false) or int(a.get("df_player", -1)) >= 0 \
				or actor_net.has(uid) or not (a["node"] is OaAircraft):
			continue
		var nu := 0xfe000000 | _next_srv
		_next_srv += 2
		net_actor[nu] = uid
		actor_net[uid] = nu
		srv_actors[uid] = nu
		for cid in ready_conns:
			for ev in creation_events(uid, 0xfe, nu):
				server.put(int(cid), OaNetUdp.SERVER_DATA, ev, true, now())
	for uid in srv_actors.keys():
		if not game.actors.has(uid) or not game.actors[uid]["alive"]:
			var nu2: int = srv_actors[uid]
			for u in [nu2, nu2 + 1]:   # jak usunięcie własnego pojazdu (snd = uid, cel 0xfd) [pomiar klienta oryginału]
				send(OaNetEvent.make(DELUID, 0xfd000000, OaNetEvent.u32(u), true, u), true, 0, true)
			srv_actors.erase(uid)
			net_actor.erase(nu2)
			actor_net.erase(uid)
			_sent_by.erase(uid)

# ------------------------------------------------------------------ znajdźki i broń dodatkowa (Etap 201)
# Oryginał [kod + pomiar]: znajdźki tworzy i obsługuje tylko serwer (AfPickup 0x1001853c… — pobranie w pętli po graczach),
# klient dostaje 0x89 Pu… (uid 0xfe…), 0x6d / 0x72 / 0x6e i 0x87 przy spoczynku; zabranie = 0x3c do znajdźki dla
# wszystkich. OnPickedUp (Pickups.type) wysyła zdarzenia do pojazdu gracza: broń — 0x42 {nazwa}, gdy jej brak, inaczej
# 0xdd {porcja} do broni (nazwa w 0x42 bez „Wp”, np. „ABomb”); gwiazdy / krzyże 0xdb {f32}; paliwo 0x7f {f32}. Pojazd na serwerze rozsyła 0x42 dalej
# (0x1001b89f), właściciel tworzy broń (0x10020ff0 — tylko pojazd lokalny) i ogłasza ją jak przy pojawieniu:
# 0x89 broni, 0xd8 zaczepy, 0xd7 właściciel, 0xdc amunicja, 0xda poziom.
const _WP_SLOT := {"Bomb": "bomb", "Rocket": "rocket", "Cannon": "cannon", "ABomb": "special", "Missile": "special",
	"ParaMine": "special", "Teslacoil": "special", "ParticleBeam": "special"}

# ------------------------------------------------------------------ obiekty interaktywne (Etap 203)
# Serwer oryginału [pomiar Etapu 202]: obiekty poziomu jako aktory 0x89 Ia… (0xfe…), nazwa węzła 0x73, przełączniki
# i szyby 0xbc; zmiany stanu 0xbd IA_OPEN / 0xbe IA_CLOSE (nazwy z tablicy kodów) — tylko serwer zmienia stan.
func _server_ia_scan() -> void:
	if not ia_net.is_empty() or game.actors.is_empty():
		return
	for uid in game.actors:
		var a: Dictionary = game.actors[uid]
		# Etap 246: także przedmioty IaBreakable z nazwą $uniqueN (serwer oryginału tworzy je klientom — pomiar Etapu 202)
		if a["kind"] in ["interactive", "breakable"] and String(a["name"]) != "" and IA_CLASS.has(String(a["type"])):
			ia_net[uid] = 0xfe000000 | _next_srv
			_next_srv += 2
	for cid in ready_conns:
		for iu in ia_net:
			for ev in ia_events(int(iu)):
				server.put(int(cid), OaNetUdp.SERVER_DATA, ev, true, now())

func ia_events(uid: int) -> Array:
	var a: Dictionary = game.actors[uid]
	var nu: int = ia_net[uid]
	var out := [OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of(String(IA_CLASS[String(a["type"])]))) + OaNetEvent.u32(nu), true, 0),
		OaNetEvent.make(IA_SETNAME, nu, OaNetEvent.str64(String(a["name"])), true, 0)]
	if String(a["type"]) == "IaLightswitch":
		# Etap 204 [kod 0x1001324a…]: stan światła przełącznika — 0xbb włączone / 0xbc wyłączone (port: open = wyłączony)
		out.append(OaNetEvent.make(IA_SETCLOSED if a.get("open", false) else IA_LIGHT_ON, nu, PackedByteArray(), true, 0))
	elif String(a["type"]) == "IaBreakable":   # 0xbb rozbity / 0xbc cały (IaBreakable INIT_REQ 0x1000cd2e) [kod]
		out.append(OaNetEvent.make(IA_SETCLOSED if a.get("alive", true) else IA_LIGHT_ON, nu, PackedByteArray(), true, 0))
	elif String(a["type"]) == "IaWindow":   # 0xbb rozbita / 0xbc cała (IaBreakable INIT_REQ 0x1000cd2e) [kod]
		var brk: bool = game.interactives != null and game.interactives.state.has(uid) and game.interactives.state[uid].get("broken", false)
		out.append(OaNetEvent.make(IA_LIGHT_ON if brk else IA_SETCLOSED, nu, PackedByteArray(), true, 0))
	elif String(a["type"]) == "IaDoor":   # INIT_REQ → stan 0x1000000 z numerem 0 (0x1000fb1c) [kod Etapu 210]
		out.append(OaNetEvent.make(AC_STATE, nu, door_state_bytes(uid, 0), true, 0))
	elif String(a["type"]) == "IaBathtub":   # INIT_REQ → stan 0x1000000 z numerem 0 (0x1000964b) [kod]
		if game.interactives != null and game.interactives.state.has(uid):
			out.append(OaNetEvent.make(AC_STATE, nu, game.interactives.bath_state_bytes(uid, 0), true, 0))
	elif a.get("open", false):
		out.append(OaNetEvent.make(IA_OPEN, nu, PackedByteArray(), true, 0))   # drzwi i inne [projekt własny]
	return out

# Etap 210 — stan drzwi 0x1000000 (19 B od +0x11) [kod IaDoor 0x1000fb1c / 0x1000fbb5]: +0x14 u32 numer, +0x18 f32 kąt
# (+0x414, kąt y węzła w układzie gry: spoczynek +0x410 z macierzy, otwarcie = INS3 · π/180 bezwzględnie — 0x1000fd25…),
# +0x1c f32 krok (+0x400: ±0.005 rad na 10 ms), +0x20 / +0x21 w ruchu (+0x41a / +0x41b), +0x22 otwarte, +0x23 zamknięte.
# Pomiar (serwer oryginału, drzwi łazienki otwarte): kąt 3.0369 = 174° = INS3, krok +0.005 [pomiar Etapu 202].
# Port: kąt gry = −odchylenie siatki w Godocie [kod + rachunek: +0xd4 → RotateByYAxis (x' = c·x + s·z, z prawej) to
# w kolumnach Ry(+θ), odbicie z daje Ry(−θ)]; krok ±0.005 ze znakiem kierunku ruchu (+0x400) [kod].
func door_state_bytes(uid: int, seq: int) -> PackedByteArray:
	var a: Dictionary = game.actors[uid]
	var m: MeshInstance3D = a.get("mesh")
	var ang := -m.rotation.y if m else 0.0
	var open: bool = a.get("open", false)
	var moving := float(a.get("anim", 0.0)) > 0.0
	var b := PackedByteArray()
	b.resize(19)
	b.encode_u32(3, seq)
	b.encode_float(7, ang)
	b.encode_float(11, 0.005 if open else -0.005)
	b[15] = 1 if moving and open else 0
	b[16] = 1 if moving and not open else 0
	b[17] = 1 if open and not moving else 0
	b[18] = 1 if not open and not moving else 0
	return b

# serwer: 0xc5 / 0xc6 wanny — Broadcast pewny przy przetworzeniu (0x1000aacb / 0x1000aa2a) [kod]
func ia_bath(uid: int, code: int) -> void:
	if is_server and ia_net.has(uid):
		send(OaNetEvent.make(code, int(ia_net[uid]), PackedByteArray(), true, 0), true, 0, true)

# serwer: wanna w ruchu (+0x64) — NfMain co 133 ms przetwarza STATE_REQ (0x2) dla aktorów z +0x64 (0x10041f10…0x10041f53,
# ta sama pętla co STATE_REQ_MS); wanna: numer +0x68 + 1, stan bez potwierdzeń, +0x64 = 0 (0x100095ae) [kod]
var _bath_seq := {}
var _track_acc := 0.0
func _bath_states() -> void:
	for uid in ia_net:   # drzwi w ruchu: STATE_REQ jak wanna (0x1000fbb5: +0x64, numer +0x68) [kod Etapu 210]
		var da: Dictionary = game.actors[uid]
		if String(da["type"]) == "IaDoor" and (float(da.get("anim", 0.0)) > 0.0 or da.get("net_dirty", false)):
			da["net_dirty"] = float(da.get("anim", 0.0)) > 0.0
			var dq := int(_bath_seq.get(uid, 0)) + 1
			_bath_seq[uid] = dq
			send(OaNetEvent.make(AC_STATE, int(ia_net[uid]), door_state_bytes(uid, dq), false, 0), false, 0, true)
	if game.interactives == null:
		return
	for uid in ia_net:
		var st: Dictionary = game.interactives.state.get(uid, {})
		if st.get("dirty", false) and String(game.actors[uid]["type"]) == "IaBathtub":
			st["dirty"] = false
			var q := int(_bath_seq.get(uid, 0)) + 1
			_bath_seq[uid] = q
			send(OaNetEvent.make(AC_STATE, int(ia_net[uid]), game.interactives.bath_state_bytes(uid, q), false, 0), false, 0, true)

func ia_break(uid: int) -> void:
	if is_server and ia_net.has(uid):
		send(OaNetEvent.make(IA_BREAK, int(ia_net[uid]), PackedByteArray(), true, 0), true, 0, true)

# serwer: zmiana stanu obiektu (mission_game._set_door) — 0xbd / 0xbe do wszystkich
# Przełącznik [kod IaLightswitch 0x10013a20]: trafienie u serwera (co najmniej 1000 ms przerwy), światło wyłączone →
# 0xbd do przełącznika, włączone → 0xbe; Broadcast pewny + lokalnie, potem to samo zdarzenie do skryptów (0xfe, lokalnie).
# Odbiorca 0xbd / 0xbb włącza światło, 0xbe / 0xbc wyłącza (0x1001360c / 0x1001376d). Port: open = światło wyłączone,
# więc dla przełącznika open → 0xbe. Drzwi i reszta: 0xbd = otwarte [projekt własny, do sprawdzenia].
func ia_state(uid: int, open: bool) -> void:
	if is_server and ia_net.has(uid):
		var on := open
		if String(game.actors[uid]["type"]) == "IaLightswitch":
			on = not open
		send(OaNetEvent.make(IA_OPEN if on else IA_CLOSE, int(ia_net[uid]), PackedByteArray(), true, 0), true, 0, true)

func _client_ia_event(code: int, ev: Dictionary) -> void:
	var nu := int(ev["target"])
	if code == IA_SETNAME:
		if _ia_pending.has(nu):
			var key := OaNetEvent.data_ascii(ev["data"]).to_lower()   # nazwa węzła bez tablicy czcionki (Etap 246)
			if game.by_name.has(key):
				net_ia[nu] = int(game.by_name[key])
				if log_events:
					game._log("sieć: obiekt serwera %s „%s” %x" % [_ia_pending[nu], key, nu])
			elif log_events:   # Etap 246: diagnostyka — obiekt serwera bez odpowiednika po nazwie (R83)
				game._log("sieć: obiekt serwera %s „%s” %x — brak u klienta" % [_ia_pending[nu], key, nu])
			_ia_pending.erase(nu)
		return
	if not net_ia.has(nu) or not game.actors.has(net_ia[nu]):
		return
	var a: Dictionary = game.actors[net_ia[nu]]
	if String(a["type"]) == "IaBathtub":
		if (code == IA_EMPTY or code == IA_FILL) and game.interactives:
			game.interactives.bath_event(int(net_ia[nu]), "empty" if code == IA_EMPTY else "fill")
		return
	if String(a["type"]) == "IaWindow":
		if (code == IA_BREAK or code == IA_LIGHT_ON) and game.interactives:
			game.interactives.net_window_break(int(net_ia[nu]))
		return
	if String(a["type"]) == "IaBreakable":   # Etap 246: 0xbf / 0xbb od serwera — rozbicie bez zrzutu (zrzut tworzy serwer)
		if code == IA_BREAK or code == IA_LIGHT_ON:
			game.net_breakable_break(int(net_ia[nu]))
		return
	var sw := String(a["type"]) == "IaLightswitch"
	if code == IA_OPEN or code == IA_CLOSE or (sw and (code == IA_LIGHT_ON or code == IA_SETCLOSED)):
		var on := code == IA_OPEN or code == IA_LIGHT_ON
		game.net_ia_applying = true
		game._set_door(a, (not on) if sw else on, false)
		game.net_ia_applying = false
		if log_events:
			game._log("sieć: obiekt %s %s" % [a["name"], "otwarty" if code == IA_OPEN else "zamknięty"])

func weapon_types() -> Array:
	var out := []
	for k in _WP_SLOT:
		out.append("Wp" + k)
		if not k in BEAM_KINDS:
			for t in int(_AMMO_TECHS.get(k, 0)) + 1:
				out.append("Wp%sAmmoTech%d" % [k, t])
	return out

func _server_pickups_scan() -> void:
	for pk in game.pickups:
		if pk.has("nu"):
			continue
		var nu := 0xfe000000 | _next_srv
		_next_srv += 2
		pk["nu"] = nu
		net_pickups[nu] = pk
		for cid in ready_conns:
			for ev in pickup_events(pk):
				server.put(int(cid), OaNetUdp.SERVER_DATA, ev, true, now())
	for nu in net_pickups.keys():
		var pk2: Dictionary = net_pickups[nu]
		if not is_instance_valid(pk2["node"]) or not game.pickups.has(pk2):
			net_pickups.erase(nu)
		elif not pk2["active"] and not pk2.get("rest_sent", false):   # spoczynek: położenie i 0x87 [kod AfPickup]
			pk2["rest_sent"] = true
			send(OaNetEvent.make(SETPOS, nu, _v3(_gv((pk2["node"] as Node3D).global_position)), true, 0), true, 0, true)
			send(OaNetEvent.make(AT_REST, nu, PackedByteArray(), true, 0), true, 0, true)

func pickup_events(pk: Dictionary) -> Array:
	var nu: int = pk["nu"]
	var n: Node3D = pk["node"]
	var out := [OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of(String(pk["type"]))) + OaNetEvent.u32(nu), true, 0),
		OaNetEvent.make(SETPOS, nu, _v3(_gv(n.global_position)), true, 0),
		OaNetEvent.make(SETROOM, nu, OaNetEvent.u32(room_id_of(String(pk["room"]))), true, 0)]
	if pk["active"]:
		out.append(OaNetEvent.make(SETVEL, nu, _v3(_gv(Vector3(pk["v"]))), true, 0))
	else:
		out.append(OaNetEvent.make(AT_REST, nu, PackedByteArray(), true, 0))
	return out

# serwer: znajdźka zabrana (przez kogokolwiek) — 0x3c do znajdźki dla wszystkich [kod]
func pickup_taken(pk: Dictionary) -> void:
	if not is_server or not pk.has("nu"):
		return
	net_pickups.erase(int(pk["nu"]))
	send(OaNetEvent.make(PICKED_UP, int(pk["nu"]), PackedByteArray(), true, 0), true, 0, true)

# serwer: kukła gracza sieciowego w zasięgu znajdźki — OnPickedUp po stronie serwera: zdarzenia do pojazdu właściciela
# (broń, amunicja, technika, paliwo); naprawa — zdrowie u serwera + 0x84; reszta — jak bazowe OnPickedUp (true)
func remote_pickup(uid: int, type: String) -> bool:
	if not actor_net.has(uid):
		return false
	var nu: int = actor_net[uid]
	var a: Dictionary = game.actors[uid]
	if game.WEAPON_PICKUP.has(type):
		var kind: String = game.WEAPON_PICKUP[type]
		var wu := _puppet_weapon_uid(nu, kind)
		if wu == 0:
			send(OaNetEvent.make(ADD_WEAPON, nu, OaNetEvent.str64(kind), true, 0), true, 0, true)   # nazwa bez „Wp” — odbiorca robi sprintf("Wp%s") (0x1001b86c) [kod + pomiar]
		else:
			send(OaNetEvent.make(ADD_AMMO, wu, OaNetEvent.u32(int(game.weapons.WEAPONS[kind]["portion"])), true, 0), true, 0, true)
		return true
	match type:
		"PuCross", "PuCross10", "PuStar", "PuStar10":
			send(OaNetEvent.make(TECH_ADD, nu, _f(1.0 if type.ends_with("10") else 0.1), true, 0), true, 0, true)
			return true
		"PuFuel":
			send(OaNetEvent.make(FUEL_ADD, nu, _f(0.5), true, 0), true, 0, true)   # właściciel dolicza 0.5·max
			return true
		"PuRepairs", "PuRepairZone", "PuGlue", "PuPaint":
			var h0 := float(a["health"])
			var took: bool = game._on_picked_up(type, uid)
			if float(a["health"]) != h0:
				send_health(uid, float(a["health"]))
			return took
	return game.KEY_PICKUP.has(type) or true

func _puppet_weapon_uid(owner_nu: int, kind: String) -> int:
	for wu in _puppet_weapons:
		var w: Dictionary = _puppet_weapons[wu]
		if int(w["owner"]) == owner_nu and String(w["kind"]) == kind:
			return int(wu)
	return 0

func _puppet_weapon_event(code: int, wu: int, d: PackedByteArray) -> void:
	if not _puppet_weapons.has(wu) or d.size() < 4:
		return
	var w: Dictionary = _puppet_weapons[wu]
	if code == W_SETOWNER:
		w["owner"] = int(d.decode_u32(0))
	elif net_actor.has(int(w["owner"])) and game.actors.has(net_actor[int(w["owner"])]):
		var a: Dictionary = game.actors[net_actor[int(w["owner"])]]
		var kind: String = w["kind"]
		if game.weapons.WEAPONS.has(kind):
			var ws: Dictionary = a.get("weapons", {})
			ws[kind] = int(d.decode_u32(0))
			a["weapons"] = ws
			if kind != "MGun":
				a["secondary"] = kind

# właściciel: zdarzenia znajdźki dla własnego samolotu (od serwera)
func _owner_pickup_event(code: int, ev: Dictionary) -> void:
	var d: PackedByteArray = ev["data"]
	var tgt := int(ev["target"])
	var uid := int(df.players[0].get("uid", 0))
	if not uid or not game.actors.has(uid) or not actor_net.has(uid):
		return
	var a: Dictionary = game.actors[uid]
	var nu: int = actor_net[uid]
	match code:
		ADD_WEAPON:
			if tgt != nu:
				return
			var kind := OaNetEvent.data_string(d)   # rodzaj bez „Wp” (Pickups: „ABomb”, AfVehicle: sprintf("Wp%s")) [kod]
			for k in game.weapons.WEAPONS:   # nazwy typów bez rozróżniania wielkości liter (WpParamine) [kod]
				if String(k).to_lower() == kind.to_lower():
					kind = k
			if not game.weapons.WEAPONS.has(kind) or _own_weapons.has(kind):
				return
			game.weapons.add_ammo(uid, kind, int(game.weapons.WEAPONS[kind]["portion"]))
			if a.get("secondary", "") == "":
				a["secondary"] = kind
			announce_weapon(uid, kind)
			game._log("sieć: nowa broń %s (0x42)" % kind)
		ADD_AMMO:
			for k in _own_weapons:
				if int(_own_weapons[k]) == tgt and d.size() >= 4:
					game.weapons.add_ammo(uid, k, int(d.decode_u32(0)))
		TECH_ADD:
			if tgt == nu and d.size() >= 4:
				a["tech"] = min(float(a.get("tech", 0.0)) + d.decode_float(0), 4.0)
		FUEL_ADD:
			if tgt == nu and d.size() >= 4 and a["node"] is OaAircraft:
				var ac: OaAircraft = a["node"]
				if ac.fuel < ac.fuel_max:
					ac.add_fuel(d.decode_float(0) * ac.fuel_max)

# właściciel: nowa broń własnego samolotu — ta sama sekwencja co broń przy pojawieniu (pomiar Etapu 196)
func announce_weapon(uid: int, kind: String) -> void:
	if not actor_net.has(uid) or _own_weapons.has(kind):
		return
	var nu: int = actor_net[uid]
	var wu := (my_id << 24) | _next_inst
	_next_inst += 1
	_own_weapons[kind] = wu
	var n: Node3D = game.actors[uid]["node"]
	var a: Dictionary = game.actors[uid]
	send(OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of("Wp" + kind)) + OaNetEvent.u32(wu), true, 0), true, 0, true)
	for m in game.weapons.mounts(n, String(_WP_SLOT.get(kind, "special"))):
		send(OaNetEvent.make(W_ADDSLOTPOS, wu, _v3(_gv(n.global_transform.affine_inverse() * m)), true, 0), true, 0, true)
	send(OaNetEvent.make(W_SETOWNER, wu, OaNetEvent.u32(nu), true, 0), true, 0, true)
	send(OaNetEvent.make(W_SETAMMO, wu, OaNetEvent.u32(int(a.get("weapons", {}).get(kind, 0))), true, 0), true, 0, true)
	send(OaNetEvent.make(W_SETTECH, wu, OaNetEvent.u32(int(float(a.get("tech", 0.0)))), true, 0), true, 0, true)

# Pocisk broni dodatkowej własnego samolotu (pomiar Etapu 201, klient oryginału z rakietami): aktor pocisku 0x89
# {typ „Wp<broń>AmmoTech<poziom>”, uid gracz|n} do 0xfd, potem 0xe2 do pocisku {położenie, prędkość, id pokoju, uid
# pojazdu strzelca, 0}; przy rakietach klient oryginału nie wysyła 0xba. Odbiorca tworzy ten sam pocisk u siebie,
# obrażenia liczy serwer (jak przy karabinie).
const _AMMO_TECHS := {"Bomb": 4, "Cannon": 4, "Rocket": 4, "MGun": 4}

func announce_projectile(owner_uid: int, kind: String, tech: int, p: Vector3, v: Vector3, room_idx: int) -> void:
	if not actor_net.has(owner_uid):
		return
	var pu := (my_id << 24) | _next_inst
	_next_inst += 1
	var tn := "Wp%sAmmoTech%d" % [kind, clampi(tech, 0, int(_AMMO_TECHS.get(kind, 0)))]
	send(OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of(tn)) + OaNetEvent.u32(pu), true, 0), true, 0, true)
	var rid := room_idx + 1 if room_idx >= 0 else 0
	send(OaNetEvent.make(PROJ_INIT, pu, _v3(_gv(p)) + _v3(_gv(v)) + OaNetEvent.u32(rid) + OaNetEvent.u32(int(actor_net[owner_uid])) + OaNetEvent.u32(0), true, 0), true, 0, true)

# klient: znajdźki serwera (0x89 Pu… 0xfe…) — model portu, położenie i pokój z 0x6d / 0x72, ruch 0x6e, spoczynek 0x87
func _create_net_pickup(nu: int, tname: String) -> void:
	if net_pickups.has(nu):
		return
	var i: int = game._create_pickup(tname, "", Vector3(), false)
	var pk: Dictionary = game.pickups[i - 1]
	pk["nu"] = nu
	pk["net"] = true
	pk["active"] = false
	net_pickups[nu] = pk
	if log_events:
		game._log("sieć: znajdźka serwera %s %x" % [tname, nu])

func _pickup_event(code: int, ev: Dictionary) -> void:
	var nu := int(ev["target"])
	if not net_pickups.has(nu):
		return
	var pk: Dictionary = net_pickups[nu]
	var d: PackedByteArray = ev["data"]
	match code:
		SETPOS:
			if d.size() >= 12:
				(pk["node"] as Node3D).global_position = _gv(_rv3(d, 0))
		SETROOM:
			if d.size() >= 4:
				pk["room"] = room_of_id(int(d.decode_u32(0)))
		SETVEL:
			if d.size() >= 12:
				pk["v"] = _gv(_rv3(d, 0))
				pk["active"] = true
		AT_REST:
			pk["active"] = false
			pk["v"] = Vector3()

func _remove_net_pickup(nu: int) -> void:
	if not net_pickups.has(nu):
		return
	var pk: Dictionary = net_pickups[nu]
	net_pickups.erase(nu)
	if is_instance_valid(pk["node"]):
		(pk["node"] as Node3D).queue_free()
	game.pickups.erase(pk)

func _hide_local_pickups() -> void:
	for i in range(game.pickups.size() - 1, -1, -1):
		var pk: Dictionary = game.pickups[i]
		if not pk.get("net", false):
			if is_instance_valid(pk["node"]):
				(pk["node"] as Node3D).queue_free()
			game.pickups.remove_at(i)

func _hide_local_server_aircraft() -> void:
	for uid in game.actors:
		var a: Dictionary = game.actors[uid]
		if a["kind"] == "air" and a["alive"] and not a.get("remote", false) and int(a.get("df_player", -1)) < 0:
			df._hide_actor(uid)
			game._log("sieć: lokalny samolot skryptu %s (%s) ukryty — tworzy go serwer (0x89 0xfe…)" % [a["name"], a["type"]])

func creation_events(uid: int, pid: int, nu: int) -> Array:
	var a: Dictionary = game.actors[uid]
	var n: Node3D = a["node"]
	var p: Dictionary = df.players[df.net_index(pid)] if df.net_index(pid) >= 0 else df.players[0]
	var me := pid << 24
	var wu := nu + 1
	var out := []
	out.append(OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of(String(a["type"]))) + OaNetEvent.u32(nu), true, 0))
	out.append(OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of("WpMGun")) + OaNetEvent.u32(wu), true, 0))
	for m in game.weapons.mounts(n, "mgun").slice(0, 2):   # położenia luf w układzie pojazdu (gra)
		out.append(OaNetEvent.make(W_ADDSLOTPOS, wu, _v3(_gv(n.global_transform.affine_inverse() * m)), true, 0))
	out.append(OaNetEvent.make(W_SETOWNER, wu, OaNetEvent.u32(nu), true, 0))
	out.append(OaNetEvent.make(W_SETAMMO, wu, OaNetEvent.u32(int(a.get("weapons", {}).get("MGun", 250))), true, 0))
	out.append(OaNetEvent.make(W_SETTECH, wu, OaNetEvent.u32(0), true, 0))
	out.append(OaNetEvent.make(SETPOS, nu, _v3(_gv(n.global_position)), true, 0))
	out.append(OaNetEvent.make(SETMATRIXROT, nu, _rows_bytes(rows_from_basis(n.global_transform.basis)), true, 0))
	var rid := 0
	if n is OaAircraft and (n as OaAircraft).get_room() >= 0:
		rid = (n as OaAircraft).get_room() + 1
	out.append(OaNetEvent.make(SETROOM, nu, OaNetEvent.u32(rid), true, 0))
	if pid == 0xfe:   # samolot serwera bez gracza: 0x90 drużyna, 0x37 „Textures” od 0 (pomiar: fe000019) [pomiar]
		out.append(OaNetEvent.make(SET_TEAM, nu, OaNetEvent.u32(int(a.get("team", 0))), true, 0))
		out.append(OaNetEvent.make(SKIN, nu, OaNetEvent.str64("Textures"), true, 0))
		out.append_array(tail_events(uid, nu))
		return out
	if is_server and pid == my_id:
		out.append_array(tail_events(uid, nu))
	out.append(OaNetEvent.make(SKIN, nu, OaNetEvent.str64(String(p.get("skin", ""))), true, me))
	# Etap 210: naklejki 0x38 ×3 po kamuflażu (pomiar Etapu 199: miejsca 0, 1, 2 — „0”, „0”, „Airfix”) [pomiar]
	var sts: Array = p.get("stickers", [])
	for k in 3:
		var sn := String(sts[k]) if k < sts.size() else ""
		if pid == my_id:
			sn = Controls.get_var("playersticker%d" % (k + 1), "")
		out.append(OaNetEvent.make(STICKER, nu, OaNetEvent.u32(k) + OaNetEvent.str64(sn if sn != "" else "0"), true, me))
	out.append(OaNetEvent.make(SETPRIMARYACTOR, me, OaNetEvent.u32(nu), true, 0))
	out.append(OaNetEvent.make(SET_TEAM, nu, OaNetEvent.u32(int(a.get("team", 0))), true, 0))
	out.append(OaNetEvent.make(ACTIVATE, nu, OaNetEvent.u32(pid), true, 0))
	out.append(OaNetEvent.make(SPAWNED, 0xfe000000, OaNetEvent.u32(nu), true, 0))
	return out

# klient: ogony od serwera — parametry do startu 0xa5, potem effects.net_tail na samolocie właściciela (0x88)
var _net_tails := {}
func _tail_event(code: int, tu: int, d: PackedByteArray) -> void:
	var t: Dictionary = _net_tails[tu]
	if code == SETCREATOR and d.size() >= 4:
		t["owner"] = int(d.decode_u32(0))
	elif code == PYRO_SETCOLOR and d.size() >= 4:
		t["p"][code] = int(d.decode_u32(0))
	elif code == PYRO_TRIGGER:
		_net_tails.erase(tu)
		var ou := int(net_actor.get(int(t.get("owner", 0)), 0))
		if ou == 0 and int(t.get("owner", 0)) == int(actor_net.get(game.player_uid, -1)):
			ou = game.player_uid
		if ou and game.actors.has(ou) and game.effects:
			game.effects.net_tail(game.actors[ou]["node"], ou, String(t["type"]), t["p"])
			if log_events:
				game._log("sieć: ogon %s na %d" % [t["type"], ou])
	elif d.size() >= 4:
		t["p"][code] = d.decode_float(0)

# Etap 209 — ogony samolotu [kod AirCraft 0x10002300…0x1000263c + pomiar]: AirCraft::Initialize tworzy bąble, dym DD
# i ogień DD tylko na serwerze (NfTypeInstance::IsServer = 0x10028a30) jako instancje publiczne (CreatePublicInstance) —
# klienci dostają je siecią z uid 0xfe…: 0x89, 0x88 właściciel, 0xb8 kolor, 0xa2 życie, 0xb5 gęstość, 0xa0 rozmiar,
# bąble 0x6e {f32 0.01}, DD 0xae 1.0 / 0xad próg / 0xa7 obrażenia, na końcu 0xa5 (pomiar: fe00001d / 1c / 1b bota
# fe000019, bąble fe000036 gracza serwera 01000001). Port wysyła je dla samolotów serwera (własny i boty); od Etapu 210
# klient tworzy ogony z sieci (`_tail_event`), a kukły i własny samolot klienta ogonów lokalnych nie mają.
const _TAILS := [["FxBubbleTail", 0x7fffffff, 1.5, 0.6, 0.4, -1.0, 0.0],
	["FxDDSmokeTail", 0x5f111111, 0.7, 1.0, 0.8, 0.8, 0.0], ["FxDDFireTail", 0x7fe07f7f, 0.2, 1.0, 0.5, 0.3, 2.0]]
var _tails := {}   # uid samolotu → [uid sieciowe ogonów]
func tail_events(uid: int, nu: int) -> Array:
	if not _tails.has(uid):
		var us := []
		for i in 3:
			us.append(0xfe000000 | _next_srv)
			_next_srv += 2
		_tails[uid] = us
	var out := []
	for i in 3:
		var t: Array = _TAILS[i]
		var tu: int = _tails[uid][i]
		out.append(OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of(String(t[0]))) + OaNetEvent.u32(tu), true, 0))
		out.append(OaNetEvent.make(SETCREATOR, tu, OaNetEvent.u32(nu), true, 0))
		out.append(OaNetEvent.make(PYRO_SETCOLOR, tu, OaNetEvent.u32(int(t[1])), true, 0))
		out.append(OaNetEvent.make(PYRO_SETLIFETIME, tu, _f(float(t[2])), true, 0))
		out.append(OaNetEvent.make(PYRO_SETCOMPLEXITY, tu, _f(float(t[3])), true, 0))
		out.append(OaNetEvent.make(PYRO_SETRADIUS, tu, _f(float(t[4])), true, 0))
		if float(t[5]) < 0.0:
			out.append(OaNetEvent.make(SETVEL, tu, _f(0.01), true, 0))
		else:
			out.append(OaNetEvent.make(PYRO_SETHEALTHRATIO, tu, _f(1.0), true, 0))
			out.append(OaNetEvent.make(PYRO_SETTHRESHOLD, tu, _f(float(t[5])), true, 0))
			out.append(OaNetEvent.make(PYRO_SETMAXDAMAGE, tu, _f(float(t[6])), true, 0))
		out.append(OaNetEvent.make(PYRO_TRIGGER, tu, PackedByteArray(), true, 0))
	return out

# właściciel: wybór broni pobocznej (0x41 do własnego pojazdu, nadawca = pojazd) [pomiar Etapu 205]
func weapon_use(uid: int, kind: String) -> void:
	if actor_net.has(uid) and not game.actors[uid].get("remote", false):
		var nu: int = actor_net[uid]
		send(OaNetEvent.make(WEAPON_USE, nu, OaNetEvent.str64(kind), true, nu), true, 0, true)

# zdarzenia tworzenia / stanu / strzału od innego gracza (u serwera od klienta, u klienta od serwera)
func _apply_game_event(code: int, ev: Dictionary) -> void:
	var d: PackedByteArray = ev["data"]
	var tgt := int(ev["target"])
	var pid := tgt >> 24
	match code:
		CREATE_INST:
			if d.size() < 8:
				return
			var tname := type_name_of(int(d.decode_u32(0)))
			if tname.ends_with("Tail") and tname.begins_with("Fx"):   # ogon z sieci (Etap 210)
				_net_tails[int(d.decode_u32(4))] = {"type": tname, "p": {}}
				return
			var nu := int(d.decode_u32(4))
			if tname.begins_with("Ia"):
				if not is_server and (nu >> 24) == 0xfe:
					_ia_pending[nu] = tname
				return
			if tname.begins_with("Pu"):
				if not is_server and (nu >> 24) == 0xfe:
					_create_net_pickup(nu, tname)
				return
			if tname.contains("AmmoTech") and (nu >> 24) != my_id:   # pocisk innej maszyny — czeka na 0xe2
				var kk := tname.substr(2, tname.find("Ammo") - 2)
				for k in game.weapons.WEAPONS:
					if String(k).to_lower() == kk.to_lower():
						kk = k
				_pending_proj[nu] = {"kind": kk, "tech": int(tname.substr(tname.length() - 1))}
				return
			if tname.begins_with("Wp") and (nu >> 24) != my_id:
				_puppet_weapons[nu] = {"kind": tname.substr(2), "owner": 0}
				return
			if (nu >> 24) == my_id or not (tname.begins_with("Ac") or tname.begins_with("Au")):
				return   # bronie — tworzy je samolot kukły po stronie portu [uproszczenie]; obiekty poziomu
				         # serwera (0xfe…, typy spoza Ac/Au) port ma z własnego wczytania poziomu, mapowanie po nazwie
				         # (także $uniqueN) — z serwerem oryginału wszystkie obiekty zmapowane (Etap 246) [uproszczenie, pomiar]
			if net_actor.has(nu):
				return
			var uid: int = df.net_create_server_puppet(tname) if (nu >> 24) == 0xfe else df.net_create_puppet(nu >> 24, tname)
			if uid:
				net_actor[nu] = uid
				actor_net[uid] = nu
				_state_seq.erase(uid)
				remote_fire.erase(uid)
		W_SETOWNER, W_SETAMMO:
			_puppet_weapon_event(code, tgt, d)
		BEAM_CONNECT:   # cel wiązki broni kukły (uid sieciowy → lokalny)
			if _puppet_weapons.has(tgt) and d.size() >= 4:
				var ow2 := int(_puppet_weapons[tgt]["owner"])
				if net_actor.has(ow2) and game.actors.has(net_actor[ow2]):
					var tn := int(d.decode_u32(0))
					var slot := int(d.decode_u32(4)) if d.size() >= 8 else 0
					var pa: Dictionary = game.actors[net_actor[ow2]]
					var ch: Array = pa.get("net_beam_chain", [])
					while ch.size() <= slot:
						ch.append(0)
					ch[slot] = int(net_actor.get(tn, net_ia.get(tn, 0)))
					pa["net_beam_chain"] = ch
					pa["net_beam_target"] = int(ch[0])
		WEAPON_SETBEAM:   # wiązka broni kukły → strzał bronią dodatkową kukły (Refresh u każdego) [pomiar + kod]
			if _puppet_weapons.has(tgt) and d.size() >= 1:
				var ow := int(_puppet_weapons[tgt]["owner"])
				if net_actor.has(ow):
					var f: Array = remote_fire.get(net_actor[ow], [false, false])
					f[1] = d[0] != 0
					remote_fire[net_actor[ow]] = f
		PROJ_INIT:
			if _pending_proj.has(tgt) and d.size() >= 32:
				var pj: Dictionary = _pending_proj[tgt]
				_pending_proj.erase(tgt)
				var on := int(d.decode_u32(28))
				if net_actor.has(on) and game.actors.has(net_actor[on]) and game.weapons.WEAPONS.has(String(pj["kind"])):
					game.weapons.remote_spawn(String(pj["kind"]), net_actor[on], int(pj["tech"]), _gv(_rv3(d, 0)), _gv(_rv3(d, 12)))
		SETPOS, SETMATRIXROT, SETROOM, SKIN, STICKER, SET_TEAM, SPAWNED, ACTIVATE:
			if net_pickups.has(tgt):
				_pickup_event(code, ev)
				return
			var nu2 := int(d.decode_u32(0)) if code == SPAWNED and d.size() >= 4 else tgt
			if not net_actor.has(nu2) or (nu2 >> 24) == my_id:
				return
			var uid2: int = net_actor[nu2]
			if not game.actors.has(uid2):
				return
			var n: Node3D = game.actors[uid2]["node"]
			match code:
				SETPOS:
					n.global_position = _gv(_rv3(d, 0))
					n.reset_physics_interpolation()   # placed, not flown there
					_vis_clear(uid2)
				SETMATRIXROT:
					n.global_transform.basis = basis_from_rows(_read_rows(d, 0))
					n.reset_physics_interpolation()
				SETROOM:
					if n is OaAircraft and int(d.decode_u32(0)) > 0:
						(n as OaAircraft).set_room(int(d.decode_u32(0)) - 1)
				SKIN:
					df.net_puppet_skin(uid2, OaNetEvent.data_string(d))
				STICKER:
					if d.size() >= 5:
						var sn := OaNetEvent.data_string(d, 4)
						df.net_puppet_sticker(uid2, int(d.decode_u32(0)), sn)
						# Etap 225: klient bez pliku pobiera go od serwera (0x1001e6a1…0x1001e6da) [kod]
						if not is_server and sn != "0" and sn != "" and sticker_bytes(sn).is_empty():
							_get_remote_sticker(sn, uid2, int(d.decode_u32(0)))
				SET_TEAM:
					game.actors[uid2]["team"] = int(d.decode_u32(0))
				SPAWNED:
					df.net_puppet_spawned(uid2)
		AC_STATE:
			if net_ia.has(tgt):
				# Etap 205: stan drzwi 0x1000000 (19 B; IaDoor INIT_REQ 0x1000fb1c / odbiór 0x10010c79) [kod]: +0x14 u32 0,
				# +0x18 f32 kąt (+0x414), +0x1c f32 krok (+0x400), +0x20 / +0x21 w ruchu (+0x41a / +0x41b), +0x22 otwarte
				# (+0x418 — 0xbd ignorowane), +0x23 zamknięte (+0x419 — 0xbe ignorowane)
				if d.size() >= 0x24 - 0x11 and game.actors.has(net_ia[tgt]):
					var da: Dictionary = game.actors[net_ia[tgt]]
					if String(da["type"]) == "IaBathtub" and game.interactives:
						game.interactives.bath_state(int(net_ia[tgt]), d)
						if log_events:
							game._log("sieć: stan wanny %s: poziom %.3f, korek %.3f, flagi %s" % [da["name"], d.decode_float(7), d.decode_float(11), d.slice(15, 20).hex_encode()])
					if String(da["type"]) == "IaDoor":
						game.net_ia_applying = true
						# otwarte albo w ruchu ku otwarciu: odbiór (0x10010c9e…0x10010cd6) kopiuje +0x20 → +0x41a, a +0x41a = 1 ustawia
						# otwieranie (zdarzenie 0xbd, 0x10010b88; zamykanie 0xbe → +0x41b) [kod, Etap 257]
						game._set_door(da, d[0x22 - 0x11] != 0 or d[0x20 - 0x11] != 0, true)
						game.net_ia_applying = false
						if log_events:
							game._log("sieć: stan drzwi %s: otwarte %d, kąt %.3f" % [da["name"], d[0x22 - 0x11], d.decode_float(0x18 - 0x11)])
				return
			if not net_actor.has(tgt) or pid == my_id or d.size() < 0x5c - 0x11:
				return
			_apply_state(net_actor[tgt], d)
		PRIMARY_ATTACK, SECONDARY_ATTACK:
			if not net_actor.has(tgt) or pid == my_id or d.size() < 4:
				return
			var f: Array = remote_fire.get(net_actor[tgt], [false, false])
			f[0 if code == PRIMARY_ATTACK else 1] = d.decode_u32(0) != 0
			remote_fire[net_actor[tgt]] = f
		HEALTH_SET:   # serwer → właściciel: zdrowie własnego pojazdu (0x1001efc2…) [kod]
			if net_actor.has(tgt) and pid == my_id and d.size() >= 4:
				df.net_health(net_actor[tgt], d.decode_float(0))

# stan 0x1000000 (92 B): +0x11..0x13 zero, +0x14 numer, +0x18 położenie, +0x24 kwaternion (w, x, y, z), +0x34 pęd,
# +0x40 moment pędu, +0x4c id pokoju, +0x50 przepustnica (+0x444), +0x54 lotki (+0x44c), +0x58 ster wysokości (+0x448;
# Etap 214: znak przeciwny niż pole `elevator` portu — dodatni = nos w dół)
func _state_bytes(n: OaAircraft) -> PackedByteArray:
	var r := _S * n.global_transform.basis.orthonormalized() * _rpi().inverse() * _S
	var q := r.get_rotation_quaternion()
	var d := PackedByteArray([0, 0, 0]) + OaNetEvent.u32(_seq) + _v3(_gv(n.global_position))
	d += _f(q.w) + _f(q.x) + _f(q.y) + _f(q.z) + _v3(_gv(n.get_momentum())) + _v3(_gl(n.get_ang_momentum()))
	d += OaNetEvent.u32(n.get_room() + 1 if n.get_room() >= 0 else 0) + _f(n.throttle) + _f(n.aileron) + _f(-n.elevator)
	return d

func _apply_state(uid: int, d: PackedByteArray) -> void:
	if not game.actors.has(uid) or not game.actors[uid]["alive"] or not (game.actors[uid]["node"] is OaAircraft):
		return
	var seq := int(d.decode_u32(3))
	if seq <= int(_state_seq.get(uid, -1)):
		return   # 0x10028960: starszy numer odrzucony [kod]
	_state_seq[uid] = seq
	if not is_server and OaDisplay.smooth():
		_pending[uid] = d   # applied in the next physics step (correct_step)
		return
	_set_state(uid, d)

func _set_state(uid: int, d: PackedByteArray) -> void:
	var n: OaAircraft = game.actors[uid]["node"]
	var q := Quaternion(d.decode_float(0x13 + 4), d.decode_float(0x13 + 8), d.decode_float(0x13 + 12), d.decode_float(0x13))
	n.global_transform = Transform3D(_S * Basis(q.normalized()) * _S * _rpi(), _gv(_rv3(d, 7)))
	n.set_momentum(_gv(_rv3(d, 0x23)))
	n.set_ang_momentum(_gl(_rv3(d, 0x2f)))
	var rid := int(d.decode_u32(0x3b))
	if rid > 0:
		n.set_room(rid - 1)
	n.throttle = d.decode_float(0x3f)
	n.aileron = d.decode_float(0x43)
	n.elevator = -d.decode_float(0x47)   # Etap 214: +0x448 oryginału = −(ster portu) [pomiar]

# smooth corrections of the other planes (players' PCs). A state (133 ms) puts a
# plane where its owner had it, from where this PC had flown it on since the last one (dead reckoning): typically
# 1.5-3.5 frames of flight away, so it jumped several times a second, more the faster it flew. The simulation still
# takes the state exactly (so the plane flies on correctly), but only in the next physics step, and the drawn model
# keeps its place: it gets the difference (place and attitude) as an offset that fades over ~0.1 s. Over BLEND_MAX
# (a respawn, a teleport) it still jumps. Not on the server: its copies of the players' planes stay exact for hits.
const BLEND_TAU := 0.1
const BLEND_MAX := 1.5
var _pending := {}   # uid → the newest state not applied yet
var _vis := {}       # uid → {"p": offset of place, "q": offset of attitude, "m": model node, "m0": its own transform}

func correct_step(delta: float) -> void:
	for uid in _pending.keys():
		var d: PackedByteArray = _pending[uid]
		_pending.erase(uid)
		if not game.actors.has(uid) or not game.actors[uid]["alive"] or not (game.actors[uid]["node"] is OaAircraft):
			continue
		var n: OaAircraft = game.actors[uid]["node"]
		var was: Transform3D = n.global_transform
		_set_state(uid, d)
		var cur: Transform3D = n.global_transform
		var dp: Vector3 = was.origin - cur.origin
		if dp.length() > BLEND_MAX or n.get_child_count() == 0:
			_vis_clear(uid)
			n.reset_physics_interpolation()
			continue
		var dq: Quaternion = was.basis.orthonormalized().get_rotation_quaternion() * cur.basis.orthonormalized().get_rotation_quaternion().inverse()
		var v: Dictionary = _vis.get(uid, {})
		if v.is_empty() or not is_instance_valid(v["m"]):
			var m: Node3D = n.get_child(0)
			v = {"p": Vector3(), "q": Quaternion.IDENTITY, "m": m, "m0": m.transform}
		v["p"] = Vector3(v["p"]) + dp
		v["q"] = (Quaternion(v["q"]) * dq).normalized()
		_vis[uid] = v
		if OS.has_environment("OA_BLEND_LOG"):
			game._log("BLEND %d %d off=%s ang=%.4f" % [Time.get_ticks_usec(), uid, v["p"], Quaternion(v["q"]).get_angle()])
	if _vis.is_empty():
		return
	var k: float = 1.0 - exp(-delta / BLEND_TAU)
	for uid in _vis.keys():
		var v: Dictionary = _vis[uid]
		if not game.actors.has(uid) or not game.actors[uid]["alive"] or not is_instance_valid(v["m"]):
			_vis_clear(uid)
			continue
		var n: Node3D = game.actors[uid]["node"]
		v["p"] = Vector3(v["p"]) * (1.0 - k)
		v["q"] = Quaternion.IDENTITY.slerp(Quaternion(v["q"]), 1.0 - k)
		if Vector3(v["p"]).length() < 0.0005 and Quaternion(v["q"]).get_angle() < 0.001:
			_vis_clear(uid)
			continue
		# drawn = (attitude offset · attitude, place + offset), model's own transform after it
		var g: Transform3D = n.global_transform
		var want := Transform3D(Basis(Quaternion(v["q"])) * g.basis, g.origin + Vector3(v["p"]))
		(v["m"] as Node3D).transform = g.affine_inverse() * want * Transform3D(v["m0"])

func _vis_clear(uid: int) -> void:
	var v: Dictionary = _vis.get(uid, {})
	if not v.is_empty() and is_instance_valid(v["m"]):
		(v["m"] as Node3D).transform = v["m0"]
	_vis.erase(uid)
	_pending.erase(uid)

func _send_state_now(uid: int) -> void:
	if not game.actors.has(uid) or not (game.actors[uid]["node"] is OaAircraft) or not actor_net.has(uid):
		return
	var n: OaAircraft = game.actors[uid]["node"]
	_seq += 1
	_sent_by[uid] = {"p": n.global_position, "m": n.get_momentum(), "l": n.get_ang_momentum(), "c": [n.throttle, n.aileron, n.elevator]}
	send(OaNetEvent.make(AC_STATE, actor_net[uid], _state_bytes(n), false, 0), false, 0, true)

# STATE_REQ co 133 ms: wysyłka tylko przy odchyłce (AfVehicle 0x1001e99b…0x1001ec02) [kod]
func _state_check(uid: int) -> void:
	if not game.actors.has(uid) or not game.actors[uid]["alive"] or not (game.actors[uid]["node"] is OaAircraft):
		return
	var n: OaAircraft = game.actors[uid]["node"]
	var _sent: Dictionary = _sent_by.get(uid, {})
	if _sent.is_empty():
		_send_state_now(uid)
		return
	var dp: Vector3 = (n.global_position - _sent["p"]).abs()
	var lim: float = STATE_MOM_K * n.mass
	var dm: Vector3 = (n.get_momentum() - _sent["m"]).abs()
	var dl: Vector3 = (n.get_ang_momentum() - _sent["l"]).abs()
	var c: Array = _sent["c"]
	if dp.x > STATE_POS_EPS or dp.y > STATE_POS_EPS or dp.z > STATE_POS_EPS \
			or c[0] != n.throttle or c[1] != n.aileron or c[2] != n.elevator \
			or dm.x > lim or dm.y > lim or dm.z > lim or dl.x > lim or dl.y > lim or dl.z > lim:
		_send_state_now(uid)

# strzał własnego samolotu: zmiana stanu przycisku → 0xb9 / 0xba (u32 1 / 0) od pojazdu do niego samego [pomiar]
var test_fire := false        # OA_NET_TEST_SHOOT: przycisk trzymany przez test (dogfight._net_test_shoot)

func local_fire(primary: bool, secondary: bool) -> void:
	primary = primary or test_fire
	var uid := int(df.players[0].get("uid", 0))
	if not joined or not actor_net.has(uid):
		return
	var nu: int = actor_net[uid]
	# Etap 201: pociski broni dodatkowej idą jako aktory 0x89 + 0xe2 (klient oryginału z rakietami nie wysłał 0xba).
	# Etap 205 [pomiar]: broń ciągła — klient oryginału z cewką Tesli wysyła 0xdf EVENT_WEAPON_SETBEAM {u8 1 / 0} do broni,
	# też bez 0xba. Port nie wysyła więc 0xba wcale.
	var sk := String(game.weapons.secondary_of(uid))
	var beam_on := secondary and sk in BEAM_KINDS and _own_weapons.has(sk)
	if beam_on != _beam_prev:
		_beam_prev = beam_on
		var bw: int = int(_own_weapons.get(sk if beam_on else _beam_kind, 0))
		if bw:
			send(OaNetEvent.make(WEAPON_SETBEAM, bw, PackedByteArray([1 if beam_on else 0]), true, 0), true, 0, true)
		if beam_on:
			_beam_kind = sk
	secondary = false
	for k in 2:
		var on: bool = primary if k == 0 else secondary
		if on != _fire_prev[k]:
			_fire_prev[k] = on
			send(OaNetEvent.make(PRIMARY_ATTACK if k == 0 else SECONDARY_ATTACK, nu, OaNetEvent.u32(1 if on else 0), true, nu), true, 0, true)

# właściciel: cel wiązki własnej broni ciągłej — 0xe0 przy zmianie (0 = brak celu) [kod Projectiles 0x1000f068…]
# Etap 210 [pomiar, klient oryginału z Teslą przed samolotem serwera portu]: drugie pole to numer ogniwa łańcucha —
# {fe00012c, 0} i {01000001, 1}, przy utracie celu {0, n}; każde ogniwo wysyłane osobno przy zmianie.
var _beam_chain: Array = []
func beam_target(uid: int, kind: String, chain: Array) -> void:
	if not _own_weapons.has(kind):
		return
	var wu: int = _own_weapons[kind]
	var n := maxi(chain.size(), _beam_chain.size())
	for k in n:
		var t: int = int(chain[k]) if k < chain.size() else 0
		var tn := int(actor_net.get(t, ia_net.get(t, 0))) if t else 0
		var old: int = int(_beam_chain[k]) if k < _beam_chain.size() else 0
		if tn != old:
			send(OaNetEvent.make(BEAM_CONNECT, wu, OaNetEvent.u32(tn) + OaNetEvent.u32(k), true, wu), true, 0, true)
	_beam_chain = []
	for k in chain.size():
		var t2: int = int(chain[k])
		_beam_chain.append(int(actor_net.get(t2, ia_net.get(t2, 0))))

# klient: obrażenia własnego pojazdu do serwera — 0x7d {f32, u32 uid sprawcy} (Etap 210) [kod + pomiar]
func send_damage(uid: int, amount: float, from_uid: int) -> void:
	if is_server or not actor_net.has(uid):
		return
	var src := int(actor_net.get(from_uid, actor_net[uid])) if from_uid else int(actor_net[uid])
	send(OaNetEvent.make(APPLY_DAMAGE, int(actor_net[uid]), _f(amount) + OaNetEvent.u32(src), true, 0), true, 0, true)

# serwer: obrażenia kukły (APPLYDAMAGE tylko u serwera) → zdrowie do właściciela 0x84 [kod]
func send_health(uid: int, health: float) -> void:
	if not is_server or not actor_net.has(uid):
		return
	var nu: int = actor_net[uid]
	var cid := nu >> 24
	server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.make(HEALTH_SET, nu, _f(health), true, 0), true, now())

func is_remote_bullet(owner_uid: int) -> bool:
	return owner_uid and game.actors.has(owner_uid) and game.actors[owner_uid].get("remote", false)

# Etap 200 — zniszczenie samolotu: zdarzenia jak AfVehicle (0x100208ad…0x10020da5) [kod]: 0x1c {±1} i 0x1e do gracza
# sprawcy (gdy jest i to nie ofiara; samobójstwo — 0x1c {−1}), 0x23 do gracza ofiary, 0x93 {uid samolotu} i komunikat 0x8
# do 0xfe. Maszyna, która wykryła zniszczenie, stosuje je u siebie i wysyła (klient → serwer → pozostali).
func announce_death(vpid: int, kpid: int, uid: int, msg: String, skip_conn := 0) -> void:
	var evs := []
	if kpid and kpid != vpid:
		evs.append(OaNetEvent.make(SCORE_ADD, kpid << 24, OaNetEvent.u32(1), true, 0))
		evs.append(OaNetEvent.make(FRAG, kpid << 24, PackedByteArray(), true, 0))
	elif kpid == vpid:
		evs.append(OaNetEvent.make(SCORE_ADD, kpid << 24, OaNetEvent.u32(0xffffffff), true, 0))
	evs.append(OaNetEvent.make(DEATH, vpid << 24, PackedByteArray(), true, 0))
	# 0x93 {uid} i komunikat 0x8 idą do 0xfe przez 0x10057910 — wyłącznie lokalnie (rozdział po adresacie, bez sieci,
	# 0x10057910…0x10057a7b) [kod]; komunikat pokazuje ta maszyna (dogfight._kill_message). Etap 200 [pomiar]: klient
	# oryginału, który dostał 0x93 dla usuniętego już własnego samolotu, padał (0x10017af0, aktor = NULL).
	for ev in evs:
		var e := OaNetEvent.parse(ev)
		if int(e["code"]) == FRAG or int(e["code"]) == DEATH:
			_apply_death_event(int(e["code"]), e)
		send(ev, true, skip_conn, true)

# własny samolot zniszczony: 0x33 {1} do pojazdu i DELUID pojazdu i broni (od nich do 0xfd) — jak klient oryginału po
# 0x84 ≤ 0 [pomiar Etapu 200]. Etap 225 (R83): przed nimi aktor wybuchu — CreateTypeInstance typu `+0x3e0`
# (FxExplosionAnim; w wodzie `+0x3e4` FxUwExplosionAnim, 0x10020fd0) idzie siecią jako 0x89 {typ, uid} do 0xfd, a zdarzenie
# wybuchu 0xe3 (pozycja `+0x1a4`, v (0, −1, 0), R 2) tylko lokalnie (0x10057910) — u innych maszyn aktor bez wybuchu,
# usuwany po 5 s (DELUID od niego) [kod AfVehicle 0x1001f06a…0x1001f148 + pomiar Etapu 200: 0x89 typ 0x74
# FxExplosionAnim uid 0x200001b, DELUID po 5.0 s]. Port odbiorca też go pomija (CREATE_INST: typy Fx bez ogonów).
var _own_fx := {}   # Etap 242: własne aktory wybuchu czekające na DELUID po 5 s

# Etap 242: FreeUIDs sterty gracza lokalnego przy nowej rundzie (Dogfight.mode: klient 0x1000001 → 0x10004140, serwer
# NfMission::Reset 0x1005d020) — usunięte aktory wysyłają DELUID od razu [pomiar: klient oryginału wysłał DELUID efektu
# wybuchu 0.02 s po 0x1000001 zamiast po 5 s]; żywy pojazd i broń — DELUID tak samo [kod: FreeUIDs 0x1005d020 usuwa
# wirtualnie każdy obiekt sterty, a wspólny destruktor UID (0x1005cc20…0x1005cc97, wołany z ~NfTypeInstance 0x100288a2)
# wysyła zdarzenie 0 (DELUID) do 0xfd000000]
func free_own_uids(uid: int) -> void:
	for eu in _own_fx.keys():
		send(OaNetEvent.make(DELUID, 0xfd000000, OaNetEvent.u32(int(eu)), true, int(eu)), true, 0, true)
	_own_fx.clear()
	if uid and actor_net.has(uid):
		var nu: int = actor_net[uid]
		for u in [nu, nu + 1]:
			send(OaNetEvent.make(DELUID, 0xfd000000, OaNetEvent.u32(u), true, u), true, 0, true)
		net_actor.erase(nu)
		actor_net.erase(uid)

# Etap 242: GetSnapshot klienta po 0x1000002 (Dogfight.mode 0x100022c3) — klient oryginału wysyła wtedy INIT_REQ
# (→ 0xfe i → 0x1000000) i 0xf jak po wczytaniu misji [pomiar]; port: INIT_REQ → 0xfe i 0xf [uproszczenie: bez drugiego INIT_REQ]
func send_snapshot() -> void:
	if client and not is_server:
		client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(INIT_REQ, 0xfe000000), true, now())
		client.put(OaNetUdp.CLIENT_DATA, OaNetEvent.make(PLAYER_ACTIVATE, 0xfd000000, OaNetEvent.u32(my_id)), true, now())

func send_own_destroyed(uid: int) -> void:
	if not actor_net.has(uid):
		return
	var nu: int = actor_net[uid]
	var n0 = game.actors[uid]["node"] if game.actors.has(uid) else null
	var fx := "FxUwExplosionAnim" if n0 is OaAircraft and (n0 as OaAircraft).in_water else "FxExplosionAnim"
	if type_id_of(fx) > 0:
		var eu := (my_id << 24) | _next_inst
		_next_inst += 1
		send(OaNetEvent.make(CREATE_INST, OaNetEvent.TO_SERVER, OaNetEvent.u32(type_id_of(fx)) + OaNetEvent.u32(eu), true, 0), true, 0, true)
		_own_fx[eu] = true
		get_tree().create_timer(5.0).timeout.connect(func():
			if _own_fx.has(eu) and ((is_server and server) or (not is_server and client)):
				_own_fx.erase(eu)
				send(OaNetEvent.make(DELUID, 0xfd000000, OaNetEvent.u32(eu), true, eu), true, 0, true))
	send(OaNetEvent.make(DESTROYED, nu, PackedByteArray([1]), true, 0), true, 0, true)
	for u in [nu, nu + 1]:
		send(OaNetEvent.make(DELUID, 0xfd000000, OaNetEvent.u32(u), true, u), true, 0, true)
	net_actor.erase(nu)
	actor_net.erase(uid)

func _apply_death_event(code: int, ev: Dictionary) -> void:
	var d: PackedByteArray = ev["data"]
	var pid := int(ev["target"]) >> 24
	match code:
		FRAG:
			df.net_frag(pid)
		DEATH:
			df.net_death(pid)
		KILLED, DELUID:   # usunięcie samolotu innego gracza — u nas wrak
			if d.size() >= 4 and net_actor.has(int(d.decode_u32(0))):
				var lu: int = net_actor[int(d.decode_u32(0))]
				if code == DELUID:
					net_actor.erase(int(d.decode_u32(0)))
					actor_net.erase(lu)
				df.net_killed(lu)

# wynik dla nowego gracza: 0x1d {zestrzelenia, śmierci} każdego gracza (NfPlayer 0x1005915a) [kod]
func _send_score_to(cid: int) -> void:
	for p in df.players:
		var d := OaNetEvent.u32(int(p["frags"])) + OaNetEvent.u32(int(p["deaths"]))
		server.put(cid, OaNetUdp.SERVER_DATA, OaNetEvent.make(SCORE_SET, int(p["net"]) << 24, d, true, 0), true, now())

# kukły: symulacja z ostatnim stanem (fizyka i stery); strzały wg 0xb9 / 0xba
func _update_puppets(delta: float) -> void:
	if OS.has_environment("OA_DMG") and int(now() / 1000) != int(get_meta("dbg_t", 0)):
		set_meta("dbg_t", int(now() / 1000))
		var mu := int(df.players[0].get("uid", 0))
		for nu in net_actor:
			var u: int = net_actor[nu]
			if game.actors.has(u) and game.actors[u]["alive"]:
				var pn: Node3D = game.actors[u]["node"]
				game._log("kukła %x: %s v=%s zdrowie %.1f; mój %s" % [nu, pn.global_position, (pn as OaAircraft).get_velocity() if pn is OaAircraft else Vector3(), float(game.actors[u]["health"]), game.actors[mu]["node"].global_position if mu and game.actors.has(mu) else "—"])
	for uid in remote_fire.keys():
		if not game.actors.has(uid) or not game.actors[uid]["alive"]:
			remote_fire.erase(uid)
			continue
		var f: Array = remote_fire[uid]
		if f[0]:
			game.weapons.try_fire(uid, delta)
		if f[1] and String(game.weapons.secondary_of(uid)) in BEAM_KINDS:
			game.weapons.try_fire_secondary(uid, delta)

func _process(delta: float) -> void:
	step(delta)

func _exit_tree() -> void:
	shutdown()

func shutdown() -> void:
	if is_server and server:
		server.close()
		server = null
	elif client:
		client.close()
		client = null

# Etap 241: warunek nowej rundy u serwera (Dogfight.mode 0x10001e04…0x10001e36): każdy gracz aktywny (+0x28) [kod];
# gracz serwera aktywny zawsze (0xf z NfMain po wczytaniu)
func all_players_active() -> bool:
	for c in server.conns:
		if _conn_joined(c.id) and not active_conns.has(c.id):
			return false
	return true

# Etap 261 (R100): polecenie konsoli „message” — zdarzenie 0x08 do 0xfe000000 w buforze 64 / 128 / 256 B,
# SendToServerOnly (klient → serwer; serwer rozsyła dalej — obsługa CHAT wyżej) [kod 0x10049eb2…0x1004a0c2]
func send_chat(s: String, nbytes: int) -> void:
	send(OaNetEvent.make(CHAT, 0xfe000000, OaNetEvent.strn(s, nbytes)), true, 0, true)
