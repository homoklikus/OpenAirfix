# Last One Flying on a dedicated server, and server bots that die, score and fly again.
# godot --headless --path godot -s res://tests/lives_server_test.gd
extends SceneTree

class FakeGame extends Node3D:
	var language := "English"
	var autopilot := ""
	var texts := {}
	var result := ""
	var msgs: Array = []
	var actors := {}
	var time := 0.0
	func _log(s: String) -> void:
		print(s)
	func _push_msg(t: String, _d: float) -> void:
		msgs.append(t)

class FakeNet extends OaNetGame:
	var sent := 0
	var frags: Array = []
	func send(_ev: PackedByteArray, _reliable := true, _skip_conn := 0, _game := false) -> void:
		sent += 1
	func announce_frag(kpid: int) -> void:
		frags.append(kpid)
		df.net_frag(kpid)

var errors := 0

func check(what: String, ok: bool) -> void:
	if not ok:
		errors += 1
		print("BŁĄD ", what)

func make(lang: String, autopilot: String, server: bool) -> Array:
	var g := FakeGame.new()
	g.language = lang
	g.autopilot = autopilot
	var df = load("res://scripts/dogfight.gd").new()
	df.game = g
	var n := FakeNet.new()
	n.is_server = server
	df.net = n
	df.lives = 1
	n.df = df
	for nm in ["Host", "Ada", "Bo"]:
		df.players.append({"name": nm, "type": "AcSpitfire", "team": 0, "frags": 0, "deaths": 0, "uid": 0, "net": 0,
			"bot": false, "dead_t": -1.0})
	return [g, df, n]

func _init() -> void:
	# headless server, the host never flies: one pilot out of two -> the other wins
	var r := make("English", "", true)
	var g: FakeGame = r[0]
	var df = r[1]
	df.players[1]["deaths"] = 1
	df._check_lives()
	check("komunikat EN " + str(g.msgs), g.msgs.has("Ada is out of lives."))
	check("koniec rundy (serwer bez lotu) " + g.result, df.over and g.result == "Last one flying: Bo.")
	df.net.free(); df.free(); g.free()
	# a host that flies (autopilot) still counts
	r = make("English", "dogfight", true)
	g = r[0]; df = r[1]
	df.players[1]["deaths"] = 1
	df._check_lives()
	check("bez końca przy dwóch w powietrzu", not df.over)
	df.players[2]["deaths"] = 1
	df._check_lives()
	check("gospodarz latający wygrywa " + g.result, df.over and g.result == "Last one flying: Host.")
	df.net.free(); df.free(); g.free()
	# Polish game: Polish texts
	r = make("Polski", "", true)
	g = r[0]; df = r[1]
	df.players[2]["deaths"] = 1
	df._check_lives()
	check("komunikat PL " + str(g.msgs), g.msgs.has("Bo odpada."))
	check("koniec PL " + g.result, g.result == "Ostatni w powietrzu: Ada.")
	df.net.free(); df.free(); g.free()
	# client: the server's message ends its round; the client never counts itself
	for msg in ["Last one flying: Bo.", "Ostatni w powietrzu: Bo."]:
		r = make("English", "", false)
		g = r[0]; df = r[1]
		df.players[1]["deaths"] = 1
		df._check_lives()
		check("klient sam nie kończy", not df.over)
		df.net_message(msg)
		check("klient kończy na „%s”" % msg, df.over and g.result == msg)
		df.net.free(); df.free(); g.free()
	# server bots: Host (net 1), Ada a network player (net 2, plane 102), Bot 1 / Bot 2 (planes 201, 202)
	r = make("English", "", true)
	g = r[0]; df = r[1]
	var n: FakeNet = r[2]
	df.players[0]["net"] = 1
	df.players[1]["net"] = 2
	df.players[2]["name"] = "Bot 1"; df.players[2]["bot"] = true; df.players[2]["uid"] = 201; df.players[2]["dead_t"] = -1.0
	df.players.append({"name": "Bot 2", "type": "AcZero", "team": 0, "frags": 0, "deaths": 0, "uid": 202, "net": 0, "bot": true, "dead_t": -1.0})
	g.actors = {102: {"df_player": 1, "health": -1.0, "name": "Ada", "alive": false}, 201: {"df_player": 2, "health": -1.0,
		"name": "Bot 1", "alive": false}, 202: {"df_player": 3, "health": -1.0, "name": "Bot 2", "alive": false}}
	df.status_win = Control.new()
	g.time = 50.0
	df._net_bot_death(201, 102)   # Ada shoots Bot 1
	check("śmierć bota", df.players[2]["deaths"] == 1 and float(df.players[2]["dead_t"]) == 50.0)
	check("zestrzelenie gracza sieciowego (FRAG) " + str(n.frags), n.frags == [2] and df.players[1]["frags"] == 1)
	df._net_bot_death(201, 202)   # Bot 2 shoots Bot 1
	check("zestrzelenie bota przez bota", df.players[3]["frags"] == 1 and n.frags == [2])
	df._net_bot_death(102, 201)   # not a bot: nothing
	check("kukła gracza to nie bot", df.players[1]["deaths"] == 0)
	df.players[2]["dead_t"] = -1.0; df.players[3]["dead_t"] = -1.0
	g.time = 80.0
	df.over = true
	df._round_restart_server()
	check("boty po nowej rundzie", float(df.players[2]["dead_t"]) == 80.0 and float(df.players[3]["dead_t"]) == 80.0 and float(df.players[1]["dead_t"]) == -1.0)
	check("wyniki od nowa", df.players[1]["frags"] == 0 and df.players[2]["deaths"] == 0 and not df.over)
	df.status_win.free(); df.net.free(); df.free(); g.free()
	print("WYNIK: %d błędów" % errors)
	quit(errors)
