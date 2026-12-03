extends SceneTree
# Etap 190: kodek NfEvent (OaNetEvent) wobec bajtów przechwyconych z klienta oryginału (Etap 189).
var err := 0
func ok(c: bool, what: String) -> void:
	print(("OK    " if c else "BŁĄD  ") + what)
	if not c:
		err += 1
func _init() -> void:
	var cap := "51000000012d00000000000000000000fb57755375625539393500000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000".hex_decode()
	var mine := OaNetEvent.string_event(OaNetEvent.TYPE_REQID, OaNetEvent.TO_TYPES, "WuSubU995")
	ok(mine == cap, "EVENT_TYPE_REQID „WuSubU995” → 0xfb000000: bajty identyczne z przechwyconymi (%d B)" % mine.size())
	var p := OaNetEvent.parse(cap)
	ok(p["size"] == 0x51 and p["code"] == 0x2d and p["target"] == 0xfb000000 and OaNetEvent.data_string(p["data"]) == "WuSubU995", "parse: rozmiar 0x51, kod 0x2d, adresat 0xfb000000, napis")
	var j := OaNetEvent.client_join("WuSubU995", 7, "Pilot", 3)
	ok(j.size() == 4 and (j[0] as PackedByteArray).size() == 0x55 and (j[1] as PackedByteArray).size() == 0x51 and (j[2] as PackedByteArray).size() == 0x15 and (j[3] as PackedByteArray).size() == 0x11, "sekwencja dołączenia: rozmiary 0x55 / 0x51 / 0x15 / 0x11 jak konstruktory")
	ok(OaNetEvent.parse(j[3])["target"] == 0xfd000000 and OaNetEvent.parse(j[0])["data"].decode_u32(0x40) == 7, "EVENT_PLAYER_REQ → 0xfd000000, identyfikator typu w +0x51")
	var srv := cap.duplicate()
	srv.encode_u32(9, 2 << 24)
	ok(OaNetEvent.parse(srv)["player"] == 2, "nadawca +0x9 = gracz << 24 (PollRemote 0x1005b3f1)")
	# Etap 191: zdarzenia klienta i odpowiedź serwera — bajty z pełnego dołączenia do serwera oryginału
	var ts := "55000000011100000000000000000000f04163487572726963616e650000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000ffffffff".hex_decode()
	var j2 := OaNetEvent.client_join("AcHurricane", 0xffffffff, "oatest", 0)
	ok(j2[0] == ts and (j2[3] as PackedByteArray) == "11000000010b00000000000000000000fd".hex_decode(), "TYPE_SET i PLAYER_REQ jak wysłane do serwera oryginału")
	# Etap 200: napisy w tablicy znaków gry (pomiar: komunikat 0x8 klienta oryginału)
	var pl := "Gracz został zgładzony przez Żbika - ąćęłńóśźż ĄĆĘŁÓŚŻ"
	var e8 := OaNetEvent.string_event(0x08, 0xfe000000, pl)
	ok(OaNetEvent.data_string(OaNetEvent.parse(e8)["data"]) == pl and e8[0x11 + 11] == 0x5b, "napis zdarzenia w tablicy gry (ł = 0x5b) i z powrotem")
	var acc := OaNetEvent.server_accept([1])
	ok(acc[0] == "11000000010d00000000000000000000ff".hex_decode() and acc[1] == "1d000000010e00000000000000000000fd000000000100000000000000".hex_decode(), "odpowiedź serwera na PLAYER_REQ bajt w bajt jak serwer oryginału (0x0d, PLAYER_CREATE gracza 1)")
	print("WYNIK: %d błędów" % err)
	quit()
