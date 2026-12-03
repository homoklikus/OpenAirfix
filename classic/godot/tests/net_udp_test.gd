extends SceneTree
# Etap 188: test warstwy transportowej OaNetUdp (UdpServer / UdpClient z kodu) na localhost.
var err := 0
func ok(c: bool, what: String) -> void:
	print(("OK    " if c else "BŁĄD  ") + what)
	if not c:
		err += 1

func pump(s, c, now: int, srv_out: Array, cli_out: Array) -> void:
	for i in 20:
		OS.delay_msec(5)
		srv_out.append_array(s.poll(now))
		cli_out.append_array(c.poll(now))

func types(a: Array) -> Array:
	return a.map(func(m): return "0x%x" % int(m["type"]))

func _init() -> void:
	# rozbiór datagramu: dwa komunikaty zwykłe spakowane + sterujący
	var pk := OaNetUdp.header(0x20000000, 3, false) + PackedByteArray([1, 2, 3]) + OaNetUdp.header(0x20000000, 0, false) + PackedByteArray([9, 9])
	var sp := OaNetUdp.split(pk)
	ok(sp.size() == 2 and sp[0]["data"] == PackedByteArray([1, 2, 3]) and sp[1]["data"] == PackedByteArray([9, 9]), "split: pakowanie komunikatów zwykłych")
	var info := {"guid": PackedByteArray(range(16)), "gamename": "Pojedynek", "mission": "Dogfight", "level": "df_1", "players": 2, "maxplayers": 8, "flag": 1}
	var ib := OaNetUdp.info_pack(info)
	var iu := OaNetUdp.info_unpack(ib)
	ok(ib.size() == 0x9d and iu["version"] == 0x6e and iu["gamename"] == "Pojedynek" and iu["level"] == "df_1" and iu["maxplayers"] == 8, "NetServerInfo: 0x9d bajtów, wersja 0x6e")
	var port := 19411
	var s := OaNetUdp.Server.new()
	ok(s.open(port), "serwer: bind %d" % port)
	s.info = info
	var c := OaNetUdp.Client.new()
	ok(c.open(), "klient: bind")
	var so := []; var co := []
	var now := 1000
	c.enum_servers(port, "127.0.0.1")
	pump(s, c, now, so, co)
	ok(co.size() == 1 and int(co[0]["type"]) == OaNetUdp.SERVER_INFO and co[0]["info"]["mission"] == "Dogfight", "Query → NetServerInfo (%s)" % str(types(co)))
	so.clear(); co.clear()
	c.connect_to("127.0.0.1", port, now)
	pump(s, c, now, so, co)
	ok(types(so) == ["0x10000006"] and types(co) == ["0x10000008"] and s.pending.is_empty() and c.pending.is_empty(), "Challenge (pewny, nr 0) → Connect / Accepted (pewny) → Connected, oba potwierdzone")
	ok(c.log_sent[1][2] == OaNetUdp.header(OaNetUdp.CHALLENGE, 0, true), "Challenge klienta jak w oryginale: 01000020 00000000 01 (pomiar Etapu 189)")
	var cid := int(so[0]["conn"])
	so.clear(); co.clear()
	c.put(OaNetUdp.CLIENT_DATA, "abc".to_ascii_buffer(), true, now)
	pump(s, c, now, so, co)
	ok(so.size() == 1 and so[0]["data"] == "abc".to_ascii_buffer() and c.pending.is_empty() and (c.log_sent.back()[2] as PackedByteArray).decode_u32(4) >= 1, "dane pewne klient → serwer (nr 1, jak Client Data oryginału), potwierdzone")
	so.clear(); co.clear()
	var n0 := s.log_sent.size()
	for i in 3:
		s.put(cid, OaNetUdp.SERVER_DATA, PackedByteArray([i, i]), false, now)
	s.flush()
	pump(s, c, now, so, co)
	ok(co.size() == 3 and s.log_sent.size() == n0 + 1, "3 komunikaty zwykłe w jednym datagramie (%d)" % co.size())
	so.clear(); co.clear()
	# ponowienie: komunikat pewny bez odbioru → ponowiony po > 1000 ms
	s.put(cid, OaNetUdp.SERVER_DATA, PackedByteArray([7]), true, now)
	OS.delay_msec(20)
	var n1 := s.log_sent.size()
	s.poll(now + 500)
	var a := s.log_sent.size()
	s.poll(now + 1200)
	ok(a == n1 and s.log_sent.size() == n1 + 1, "Resend: nie przed 1000 ms, ponowienie po 1200 ms")
	pump(s, c, now + 1200, so, co)
	ok(s.pending.is_empty() and co.size() == 1, "ponowiony komunikat potwierdzony, przetworzony raz (powtórka odrzucona)")
	so.clear(); co.clear()
	# rozłączenie klienta
	c.disconnect_from()
	pump(s, c, now + 1300, so, co)
	ok(types(so) == ["0x10000007"] and s.conns.is_empty(), "Disconnect klienta → Shutdown → Disconnect u serwera")
	# zerwanie po 10 s
	c.connect_to("127.0.0.1", port, now + 2000)
	so.clear(); co.clear()
	pump(s, c, now + 2000, so, co)
	so.clear()
	so.append_array(s.poll(now + 2000 + 10001))
	ok(types(so) == ["0x10000007"], "Cleanup: połączenie bez odbioru 10 s zerwane")
	co = c.poll(now + 2000 + 10001)
	ok(types(co) == ["0x10000009"], "klient: brak odbioru 10 s → Disconnected")
	s.max_conns = 0
	co.clear()
	c.connect_to("127.0.0.1", port, now + 20000)
	pump(s, c, now + 20000, so, co)
	# Etap 257 [kod]: klient oryginału nie obsługuje Denied — czeka na Accepted do 10000 ms (0x1005660a…); test z Etapu
	# 188 oczekiwał natychmiastowego Disconnected (poprawione w Etapie 261)
	ok(co.is_empty() and s.conns.is_empty(), "Denied przy braku miejsc: serwer nie przyjmuje, klient czeka")
	co.append_array(c.poll(now + 20000 + 10001))
	ok(types(co) == ["0x10000009"], "Denied: po 10 s bez Accepted klient → Disconnected")
	s.close(); c.close()
	print("WYNIK: %d błędów" % err)
	quit()
