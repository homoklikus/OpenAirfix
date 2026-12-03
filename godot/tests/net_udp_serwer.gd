extends SceneTree
# Etap 188: serwer portu (OaNetUdp) na porcie gry — pomiar z oryginałem w Wine; zapis odebranych komunikatów.
var s: OaNetUdp.Server
var t0 := 0
func _init() -> void:
	s = OaNetUdp.Server.new()
	var port := int(OS.get_environment("OA_NET_PORT")) if OS.has_environment("OA_NET_PORT") else OaNetUdp.PORT
	print("bind ", port, " ", s.open(port))
	s.info = {"guid": PackedByteArray(range(16)), "gamename": "OpenAirfix", "mission": "Dogfight", "level": "df_1", "players": 1, "maxplayers": 8, "flag": 0}
	t0 = Time.get_ticks_msec()
func _process(_d: float) -> bool:
	var now := Time.get_ticks_msec()
	while s.sock.get_available_packet_count() > 0:
		break
	var n0 := s.log_sent.size()
	var out := s.poll(now)
	for m in out:
		print("%7d ODEBRANE typ 0x%x poł %s dane %s" % [now - t0, int(m["type"]), str(m.get("conn", "")), (m.get("data", PackedByteArray()) as PackedByteArray).hex_encode()])
	for i in range(n0, s.log_sent.size()):
		var e: Array = s.log_sent[i]
		print("%7d WYSŁANE do %s:%d %s" % [now - t0, e[0], e[1], (e[2] as PackedByteArray).slice(0, 12).hex_encode()])
	return now - t0 > int(OS.get_environment("OA_NET_S")) * 1000 if OS.has_environment("OA_NET_S") else now - t0 > 300000
