class_name OaNetUdp
extends RefCounted
# Warstwa transportowa gry sieciowej — UdpServer / UdpClient (AfEngine.dll), Etap 188. Opis: docs/NETWORK.md.
#
# [kod] Gniazdo UDP (socket 2/2/0x11, SO_BROADCAST = 1), bufor 0x400 bajtów (+0xd4), port gry 0x4bc8 = 19400
# (NfServer::Connect 0x1005ae42 — ten sam dla IPX i TCP/IP). Datagram = ciąg komunikatów, nagłówek 9 bajtów:
#   +0 typ (dword), +4 numer (dword), +8 „pewny” (bajt), potem dane.
# Komunikat pewny (+8 = 1): +4 = numer kolejny połączenia (+0x10, od 1), dane do końca datagramu, odbiorca odsyła
# Verified (0x10000003) z tym numerem; nadawca ponawia po 1000 ms (Resend 0x10055f40, bez limitu prób).
# Komunikat zwykły (+8 = 0): +4 = długość danych, komunikaty zwykłe są pakowane do bufora połączenia (PutMessage
# 0x10055d10) i wysyłane przy przepełnieniu albo Flush; +4 = 0 — dane do końca datagramu (komunikaty sterujące).
# Połączenie bez odbioru przez 10000 ms → zerwane (Cleanup 0x10056180, klient 0x10056bab).
#
# Typy (nazwy z 0x10055a70 [kod]):
const SHUTDOWN := 0x10000002       # zamknięcie (serwer → wszyscy przy Close; klient → serwer przy Disconnect)
const VERIFIED := 0x10000003       # potwierdzenie komunikatu pewnego
const PING := 0x10000004
const PING_IDLE_MS := 1000
const LOG_SENT_MAX := 512        # tests keep the last datagrams; a long server used to keep every one
const PONG := 0x10000005
const CONNECT := 0x10000006        # lokalnie u serwera: nowe połączenie (dane: adres tekstem)
const DISCONNECT := 0x10000007     # lokalnie u serwera: połączenie zamknięte / zerwane
const CONNECTED := 0x10000008      # lokalnie u klienta
const DISCONNECTED := 0x10000009   # lokalnie u klienta
const CLIENT_DATA := 0x20000000
const CHALLENGE := 0x20000001      # klient → serwer: prośba o połączenie
const QUERY := 0x20000002          # klient → serwer (rozgłoszenie): pytanie o NetServerInfo
const SERVER_INFO := 0x30000001    # odpowiedź na QUERY: 0x9d bajtów NetServerInfo
const ACCEPTED := 0x30000002       # pewny
const DENIED := 0x30000003         # brak miejsc (+0xb4 ≥ +0xb8, domyślnie 256)
const PLAYER_ID := 0x30000004
const SERVER_DATA := 0x30000000

const PORT := 19400
const MAX_PACKET := 0x400
const HDR := 9
const RESEND_MS := 1000
const TIMEOUT_MS := 10000
const INFO_SIZE := 0x9d
const INFO_VERSION := 0x6e         # NfServer::NfServer 0x1005a507

static func header(type: int, num: int, reliable: bool) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(HDR)
	b.encode_u32(0, type)
	b.encode_u32(4, num)
	b[8] = 1 if reliable else 0
	return b

# rozbiór datagramu na komunikaty (pętla InputThread 0x10055655…0x10055a43)
static func split(pkt: PackedByteArray) -> Array:
	var out := []
	var off := 0
	while pkt.size() - off >= HDR:
		var type := pkt.decode_u32(off)
		var num := pkt.decode_u32(off + 4)
		var rel := pkt[off + 8] != 0
		var n := pkt.size() - off - HDR
		var last := true
		if not rel and num != 0:
			n = mini(num, n)
			last = false
		out.append({"type": type, "num": num, "reliable": rel, "data": pkt.slice(off + HDR, off + HDR + n)})
		if last:
			break
		off += HDR + n
	return out

# NetServerInfo (0x9d bajtów) [kod: NfServer::NfServer 0x1005a4e4, UpdateInfo 0x1005c0e0, klient 0x100569a6]:
# +0x00 wersja (0x6e), +0x04 GUID (UuidCreate), +0x14 nazwa hosta (wpisuje klient z gethostbyaddr nadawcy),
# +0x34 gamename, +0x54 nazwa misji albo „(Unknown)”, +0x74 userlevel / level albo „(Unknown)”, +0x94 liczba graczy,
# +0x98 maxplayers, +0x9c bajt z misji (vtable+0x28). Napisy po 32 bajty, ucinane strncpy(…, 0x20) z zerem na końcu.
# Pomiar Etapu 189 (lista serwerów oryginału w Wine): wersja 0x6e → „(v1.10)”; +0x9c = 0 → status „Loading” (dołączenie
# nie startuje), 1 → „Online”; +0x14 — gdy gethostbyaddr u klienta się nie uda (Wine), zostaje napis serwera i to pod
# ten adres klient wysyła Challenge (pusty → brak połączenia) — port wpisuje tu adres serwera [projekt własny wg pomiaru].
# Serwer oryginału na Connect: przy wolnym miejscu (+0x94 < +0x98) i +0x9c ≠ 0 AllocPlayer i PlayerID (0x30000004,
# pewny, 4 bajty numeru gracza), inaczej odmowa [kod NfServer::PollRemote 0x1005b229…0x1005b393].
# adres lokalny najlepiej pasujący do pytającego: on sam (ten sam komputer) albo najdłuższy wspólny przedrostek IPv4
static func reply_addr(peer: String, fallback: String) -> String:
	if peer.count(".") != 3:
		return fallback
	var pp := peer.split(".")
	var best := fallback
	var bl := -1
	for a in IP.get_local_addresses():
		if a.count(".") != 3 or a.begins_with("127."):
			continue
		if a == peer:
			return a
		var aa := a.split(".")
		var n := 0
		for i in 4:
			var x := int(aa[i]) ^ int(pp[i])
			if x == 0:
				n += 8
				continue
			var b := 7
			while b >= 0 and (x >> b) & 1 == 0:
				n += 1
				b -= 1
			break
		if n > bl:
			bl = n
			best = a
	return best if bl >= 8 else fallback

static func info_pack(info: Dictionary) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(INFO_SIZE)
	b.encode_u32(0, int(info.get("version", INFO_VERSION)))
	var guid: PackedByteArray = info.get("guid", PackedByteArray())
	for i in mini(16, guid.size()):
		b[4 + i] = guid[i]
	for f in [["host", 0x14], ["gamename", 0x34], ["mission", 0x54], ["level", 0x74]]:
		var s: PackedByteArray = String(info.get(f[0], "")).to_ascii_buffer()
		for i in mini(31, s.size()):
			b[int(f[1]) + i] = s[i]
	b.encode_u32(0x94, int(info.get("players", 0)))
	b.encode_u32(0x98, int(info.get("maxplayers", 0)))
	b[0x9c] = int(info.get("flag", 0)) & 0xff
	return b

static func _cstr(b: PackedByteArray, off: int) -> String:
	var e := off
	while e < off + 32 and e < b.size() and b[e] != 0:
		e += 1
	return b.slice(off, e).get_string_from_ascii()

static func info_unpack(b: PackedByteArray) -> Dictionary:
	if b.size() < INFO_SIZE:
		return {}
	return {"version": b.decode_u32(0), "guid": b.slice(4, 20), "host": _cstr(b, 0x14), "gamename": _cstr(b, 0x34),
		"mission": _cstr(b, 0x54), "level": _cstr(b, 0x74), "players": b.decode_u32(0x94),
		"maxplayers": b.decode_u32(0x98), "flag": b[0x9c]}


# ------------------------------------------------------------------ wspólne: połączenie i ponawianie
class Conn:
	var ip := ""
	var port := 0
	var id := 0
	var next_num := 1            # +0x10 połączenia
	var last_rx := 0             # +0x30 (czas ostatniego odbioru)
	var last_ping := 0           # Etap 199: czas ostatniego Ping (co 1 s)
	var last_tx := 0             # [projekt własny, Etap 194] czas ostatniej wysyłki — Ping tylko przy bezczynności
	var queue: Array = []        # [projekt własny, Etap 194] komunikaty pewne czekające na Verified poprzedniego
	var buf := PackedByteArray() # bufor komunikatów zwykłych (+0x2c, długość +0x28)
	var seen := {}               # numery odebranych komunikatów pewnych — powtórki (ponowienia) tylko potwierdzane
	                             # [projekt własny: bez tego ponowienie po utracie Verified dubluje zdarzenie]

	func first_time(num: int) -> bool:
		if seen.has(num):
			return false
		seen[num] = true
		if seen.size() > 4096:
			seen.erase(seen.keys()[0])
		return true

class Pending:
	var conn: Conn
	var num := 0
	var pkt := PackedByteArray()
	var sent := 0


# ------------------------------------------------------------------ serwer (UdpServer)
# OA_NET_RAW = ścieżka pliku: surowe datagramy serwera (> odebrane, < wysłane) z czasem w ms [diagnostyka]
static var _raw_file: FileAccess = null
static func raw_log(line: String) -> void:
	if not OS.has_environment("OA_NET_RAW"):
		return
	if _raw_file == null:
		_raw_file = FileAccess.open(OS.get_environment("OA_NET_RAW"), FileAccess.WRITE)
	if _raw_file:
		_raw_file.store_line("%d %s" % [Time.get_ticks_msec(), line])
		_raw_file.flush()

class Server:
	var sock := PacketPeerUDP.new()
	var conns: Array = []
	var pending: Array = []
	var max_conns := 256         # SetMaxConnections 0x100551d0 (+0xb8, domyślnie 0x100)
	var info := {}
	var auto_player_id := false   # test zgodności z oryginałem: PlayerID zaraz po Accepted
	var _next_id := 1
	var log_sent: Array = []     # test: wysłane datagramy [ip, port, bajty]

	func open(port := PORT) -> bool:   # Open 0x100551e0: bind INADDR_ANY:port, SO_BROADCAST
		sock.set_broadcast_enabled(true)
		return sock.bind(port) == OK

	func _send(ip: String, port: int, pkt: PackedByteArray) -> void:
		sock.set_dest_address(ip, port)
		sock.put_packet(pkt)
		log_sent.append([ip, port, pkt])
		if log_sent.size() > OaNetUdp.LOG_SENT_MAX:
			log_sent.pop_front()
		OaNetUdp.raw_log("< %s:%d %s" % [ip, port, pkt.hex_encode()])

	func _find(ip: String, port: int) -> Conn:
		for c in conns:
			if c.ip == ip and c.port == port:
				return c
		return null

	func conn_by_id(id: int) -> Conn:
		for c in conns:
			if c.id == id:
				return c
		return null

	# odbiór i obsługa (InputThread 0x10055540) + Resend + Cleanup; wynik: komunikaty dla gry
	func poll(now: int) -> Array:
		var out := []
		while sock.get_available_packet_count() > 0:
			var pkt := sock.get_packet()
			var ip := sock.get_packet_ip()
			var port := sock.get_packet_port()
			OaNetUdp.raw_log("> %s:%d %s" % [ip, port, pkt.hex_encode()])
			var c := _find(ip, port)
			if c:
				c.last_rx = now
			var msgs := OaNetUdp.split(pkt)
			if msgs.is_empty():
				continue
			if int(msgs[0]["type"]) == OaNetUdp.PONG:   # 0x100555e7: Pong — tylko odświeżenie połączenia
				continue
			for m in msgs:
				var t := int(m["type"])
				if m["reliable"]:   # 0x10055610: potwierdzenie komunikatu pewnego
					_send(ip, port, OaNetUdp.header(OaNetUdp.VERIFIED, int(m["num"]), false))
					if c and t != OaNetUdp.CHALLENGE and not c.first_time(int(m["num"])):
						continue
				match t:
					OaNetUdp.VERIFIED:   # 0x1005567a: usuń z listy ponowień po numerze (bez sprawdzania połączenia)
						var keep := []
						for p in pending:
							if p.num != int(m["num"]):
								keep.append(p)
						pending = keep
						if c and not c.queue.is_empty() and not _busy(c):
							_send_pending(c.queue.pop_front(), now)
					OaNetUdp.SHUTDOWN:   # 0x100556d7: klient się rozłączył
						if c:
							out.append({"type": OaNetUdp.DISCONNECT, "conn": c.id, "data": "Shutdown".to_ascii_buffer()})
							_drop(c)
							c = null
					OaNetUdp.PING:   # 0x10055758: odpowiedź Pong (także bez połączenia)
						_send(ip, port, OaNetUdp.header(OaNetUdp.PONG, 0, false))
					OaNetUdp.QUERY:   # 0x10055846: NetServerInfo
						# Etap 208: adres w +0x14 dobierany do pytającego — przy kilku interfejsach (np. most 10.0.3.1) klient
						# oryginału wysyłał Challenge pod nieosiągalny adres [pomiar; projekt własny]
						var inf: Dictionary = info.duplicate()
						inf["host"] = OaNetUdp.reply_addr(ip, String(info.get("host", "")))
						_send(ip, port, OaNetUdp.header(OaNetUdp.SERVER_INFO, 0, false) + OaNetUdp.info_pack(inf))
					OaNetUdp.CHALLENGE:   # 0x1005588d: tylko z nieznanego adresu
						if c == null:
							if conns.size() >= max_conns:
								_send(ip, port, OaNetUdp.header(OaNetUdp.DENIED, 0, false))
							else:
								c = Conn.new()
								c.ip = ip
								c.port = port
								c.id = _next_id
								_next_id += 1
								c.last_rx = now
								conns.append(c)
								out.append({"type": OaNetUdp.CONNECT, "conn": c.id, "data": ip.to_ascii_buffer()})
								put(c.id, OaNetUdp.ACCEPTED, PackedByteArray(), true, now)
								if auto_player_id:   # warstwa gry (PollRemote 0x1005b2a0…): PlayerID = numer gracza
									var pid := PackedByteArray()
									pid.resize(4)
									pid.encode_u32(0, c.id)
									put(c.id, OaNetUdp.PLAYER_ID, pid, true, now)
					_:
						if c:   # 0x1005579c: dane od znanego połączenia
							out.append({"type": t, "conn": c.id, "data": m["data"], "reliable": m["reliable"]})
		_resend(now)
		_cleanup(now, out)
		return out

	# PutMessage 0x10055d10: pewny — osobny datagram i lista ponowień; zwykły — do bufora połączenia
	func put(conn_id: int, type: int, data: PackedByteArray, reliable: bool, now: int) -> bool:
		var c := conn_by_id(conn_id)
		if c == null or data.size() + OaNetUdp.HDR > OaNetUdp.MAX_PACKET:
			return false
		if reliable:
			# komunikaty pewne po jednym: następny dopiero po Verified poprzedniego — klient oryginału w Wine gubi komunikaty
			# pewne przychodzące rzutem (MISSION_SET po CONSOLE_VAR potwierdzony, ale nieprzetworzony) [pomiar Etapu 194]
			var p := Pending.new()
			p.conn = c
			p.num = c.next_num
			p.pkt = OaNetUdp.header(type, c.next_num, true) + data
			c.next_num += 1
			if _busy(c):
				c.queue.append(p)
			else:
				_send_pending(p, now)
		else:
			if c.buf.size() + data.size() + OaNetUdp.HDR > OaNetUdp.MAX_PACKET:
				_flush_conn(c)
			c.buf += OaNetUdp.header(type, data.size(), false) + data
		return true

	func _busy(c: Conn) -> bool:
		for p in pending:
			if p.conn == c:
				return true
		return false

	func _send_pending(p: Pending, now: int) -> void:
		p.sent = now
		pending.append(p)
		p.conn.last_tx = now
		_send(p.conn.ip, p.conn.port, p.pkt)

	func _flush_conn(c: Conn) -> void:   # Flush(UdpConnection) 0x100560c0
		if c.buf.size() > 0:
			c.last_tx = Time.get_ticks_msec()
			_send(c.ip, c.port, c.buf)
			c.buf = PackedByteArray()

	func flush() -> void:   # Flush 0x100560a0
		for c in conns:
			_flush_conn(c)

	func _resend(now: int) -> void:   # Resend 0x10055f40: po 1000 ms ponownie
		for p in pending:
			if now - p.sent > OaNetUdp.RESEND_MS and p.conn in conns:
				p.sent = now
				p.conn.last_tx = now
				_send(p.conn.ip, p.conn.port, p.pkt)

	# Ping do połączeń bezczynnych [projekt własny]: tylko do połączeń po Challenge (nigdy do adresu, który przysłał samo
	# QUERY z listy serwerów). Etap 196 [kod]: klient oryginału po dołączeniu ma DRUGI wątek odbioru 0x10056890 na tym
	# samym obiekcie NfClient (0x100563e0 nie zatrzymuje starego); Ping do gniazda listy budzi stary wątek, który potem
	# czyta nowe gniazdo [obj+0x24] do wspólnego bufora [obj+0x30] — to była przyczyna zgubionych SETID/MISSION_SET z Etapu
	# 194, nie sam Ping obok komunikatu pewnego. Warunki bezczynności (1 s / 300 ms / brak niepotwierdzonych) zostają.
	# Etap 199 [pomiar]: Ping co 1 s niezależnie od innej wysyłki, jak serwer oryginału (Etap 190). Przy warunku „bez
	# wysyłki od 1 s” serwer portu, wysyłając stan swojego samolotu, przestawał pingować; klient oryginału stojący na
	# ziemi nic wtedy nie wysyła (stan tylko przy odchyłce), więc po 10 s obie strony zrywały połączenie (Timeout).
	func ping_idle(now: int) -> void:
		for c in conns:
			if now - c.last_ping < OaNetUdp.PING_IDLE_MS:
				continue
			c.last_ping = now
			c.last_tx = now
			_send(c.ip, c.port, OaNetUdp.header(OaNetUdp.PING, 0, false))

	func _cleanup(now: int, out: Array) -> void:   # Cleanup 0x10056180: 10000 ms bez odbioru
		for c in conns.duplicate():
			if now - c.last_rx > OaNetUdp.TIMEOUT_MS:
				out.append({"type": OaNetUdp.DISCONNECT, "conn": c.id, "data": "Timeout".to_ascii_buffer()})
				_drop(c)

	func _drop(c: Conn) -> void:
		conns.erase(c)
		var keep := []
		for p in pending:
			if p.conn != c:
				keep.append(p)
		pending = keep

	func close() -> void:   # Close 0x10055360: Shutdown do każdego połączenia
		for c in conns:
			_send(c.ip, c.port, OaNetUdp.header(OaNetUdp.SHUTDOWN, 0, false))
		conns.clear()
		pending.clear()
		sock.close()


# ------------------------------------------------------------------ klient (UdpClient)
class Client:
	var sock := PacketPeerUDP.new()
	var server: Conn = null
	var state := 0               # 0 brak, 1 łączenie (Challenge wysłany), 2 połączony
	var pending: Array = []
	var connect_start := 0
	var servers: Array = []      # odpowiedzi SERVER_INFO z EnumServers
	var log_sent: Array = []

	func open() -> bool:   # Startup 0x100563e0: bind INADDR_ANY:0, SO_BROADCAST
		sock.set_broadcast_enabled(true)
		return sock.bind(0) == OK

	func _send(ip: String, port: int, pkt: PackedByteArray) -> void:
		sock.set_dest_address(ip, port)
		sock.put_packet(pkt)
		log_sent.append([ip, port, pkt])
		if log_sent.size() > OaNetUdp.LOG_SENT_MAX:
			log_sent.pop_front()
		OaNetUdp.raw_log("< %s:%d %s" % [ip, port, pkt.hex_encode()])

	# EnumServers 0x10056300: Query na port, host = NULL → 255.255.255.255
	func enum_servers(port := PORT, host := "") -> void:
		_send(host if host != "" else "255.255.255.255", port, OaNetUdp.header(OaNetUdp.QUERY, 0, false))

	# Connect 0x10056520: Challenge jako komunikat PEWNY (PutMessage(…, 1) 0x100565d3) z numerem 0 — numeracja pewnych
	# komunikatów klienta od 0 (+0x3c = 0), serwera od 1; ponawiany co 1000 ms do Verified(0) [kod + pomiar Etapu 189:
	# oryginał wysyła 01000020 00000000 01 co ≈ 1000 ms]; oczekiwanie do 10000 ms na Accepted (tu: nieblokująco w poll)
	func connect_to(host: String, port: int, now: int) -> void:
		server = Conn.new()
		server.ip = host
		server.port = port
		server.last_rx = now
		server.next_num = 0
		state = 1
		connect_start = now
		pending.clear()
		_put_reliable(OaNetUdp.CHALLENGE, PackedByteArray(), now)

	func _put_reliable(type: int, data: PackedByteArray, now: int) -> void:
		var pkt := OaNetUdp.header(type, server.next_num, true) + data
		var p := Pending.new()
		p.conn = server
		p.num = server.next_num
		p.pkt = pkt
		p.sent = now
		pending.append(p)
		server.next_num += 1
		_send(server.ip, server.port, pkt)

	func poll(now: int) -> Array:
		var out := []
		while sock.get_available_packet_count() > 0:
			var pkt := sock.get_packet()
			var ip := sock.get_packet_ip()
			var port := sock.get_packet_port()
			OaNetUdp.raw_log("> %s:%d %s" % [ip, port, pkt.hex_encode()])   # klient też (Etap 200) [diagnostyka]
			var msgs := OaNetUdp.split(pkt)
			if msgs.is_empty():
				continue
			if int(msgs[0]["type"]) == OaNetUdp.SERVER_INFO:   # 0x10056992: nazwa hosta nadawcy w +0x14
				var inf := OaNetUdp.info_unpack(msgs[0]["data"])
				if not inf.is_empty():
					inf["host"] = ip
					inf["address"] = ip
					inf["port"] = port
					servers.append(inf)
					out.append({"type": OaNetUdp.SERVER_INFO, "info": inf})
				continue
			if server == null or ip != server.ip or port != server.port:
				continue
			server.last_rx = now
			for m in msgs:
				var t := int(m["type"])
				if m["reliable"]:
					_send(ip, port, OaNetUdp.header(OaNetUdp.VERIFIED, int(m["num"]), false))
					if not server.first_time(int(m["num"])):
						continue
				match t:
					OaNetUdp.VERIFIED:
						var keep := []
						for p in pending:
							if p.num != int(m["num"]):
								keep.append(p)
						pending = keep
					OaNetUdp.ACCEPTED:
						if state == 1:
							state = 2
							out.append({"type": OaNetUdp.CONNECTED})
					OaNetUdp.DENIED:
						# Connect (0x1005660a…0x1005663b): pętla odbioru do 10000 ms kończy się sukcesem tylko przy Accepted,
						# każdy inny komunikat (także Denied) jest pomijany — klient czeka do limitu czasu [kod, Etap 257;
						# wcześniej port zrywał od razu]
						pass
					OaNetUdp.SHUTDOWN:
						state = 0
						out.append({"type": OaNetUdp.DISCONNECTED, "data": "Shutdown".to_ascii_buffer()})
					OaNetUdp.PING:
						_send(ip, port, OaNetUdp.header(OaNetUdp.PONG, 0, false))
					OaNetUdp.PONG:
						pass
					_:
						out.append({"type": t, "data": m["data"], "reliable": m["reliable"]})
		if state == 1 and now - connect_start > OaNetUdp.TIMEOUT_MS:   # 0x10056603: brak Accepted w 10 s
			state = 0
			out.append({"type": OaNetUdp.DISCONNECTED, "data": "Timeout".to_ascii_buffer()})
		if state != 0:
			for p in pending:   # Resend 0x10056f40 (także Challenge w trakcie łączenia)
				if now - p.sent > OaNetUdp.RESEND_MS:
					p.sent = now
					_send(server.ip, server.port, p.pkt)
		if state == 2:
			if now - server.last_rx > OaNetUdp.TIMEOUT_MS:   # 0x10056bab
				state = 0
				out.append({"type": OaNetUdp.DISCONNECTED, "data": "Timeout".to_ascii_buffer()})
		return out

	func put(type: int, data: PackedByteArray, reliable: bool, now: int) -> bool:   # PutMessage 0x10056cf0
		if state != 2 or data.size() + OaNetUdp.HDR > OaNetUdp.MAX_PACKET:
			return false
		if reliable:
			_put_reliable(type, data, now)
		else:
			if server.buf.size() + data.size() + OaNetUdp.HDR > OaNetUdp.MAX_PACKET:
				flush()
			server.buf += OaNetUdp.header(type, data.size(), false) + data
		return true

	func flush() -> void:
		if server and server.buf.size() > 0:
			_send(server.ip, server.port, server.buf)
			server.buf = PackedByteArray()

	func disconnect_from() -> void:   # Disconnect 0x100566c0: Shutdown do serwera
		if server and state != 0:
			_send(server.ip, server.port, OaNetUdp.header(OaNetUdp.SHUTDOWN, 0, false))
		state = 0
		pending.clear()

	func close() -> void:
		disconnect_from()
		sock.close()
