class_name OaNetEvent
extends RefCounted
# Zdarzenia gry sieciowej (NfEvent, AfEngine.dll) — Etap 190. Opis: docs/NETWORK.md „Etap 190”.
#
# [kod] Konstruktor bazowy 0x100570e0 (adresat, kod): +0x0 rozmiar (u32, baza 0x11), +0x4 „pewne” (bajt, 1),
# +0x5 kod zdarzenia (u32), +0x9 nadawca (u32; serwer wpisuje numer gracza połączenia << 24 przy odbiorze Client Data —
# PollRemote 0x1005b3f1), +0xd adresat (u32). Dalej pola klasy. Komunikat Client Data / Server Data niesie zapis
# zdarzenia bez zmian (NfEvent::Save 0x10057b50 — fwrite(ten, 1, rozmiar) przy nagrywaniu).
# Klasy użyte przy dołączaniu [kod: konstruktory]:
#   0x10057bd0 — rozmiar 0x1d: +0x11, +0x15, +0x19 (u32 ×3) — EVENT_PLAYER_CREATE (0xe)
#   0x10057b90 — rozmiar 0x55: napis[64] +0x11, u32 +0x51 — EVENT_PLAYER_TYPE_SET (0x11), EVENT_TYPE_SETID (0x2e)
#   0x10057d60 — rozmiar 0x51: napis[64] +0x11 — EVENT_TYPE_REQID (0x2d), EVENT_PLAYER_NAME_SET (0x13)
#   0x10057cf0 — rozmiar 0x15: u32 +0x11 — zdarzenie 0x15
# Adresaci: 0xfb000000 — baza typów serwera, 0xfd000000 — serwer / wszyscy, 0xf0000000 — gracz nadawcy (pola
# gracza), 0xfe000000, 0xff000000, 0xfc000000 — inne (do ustalenia).

const PLAYER_REQ := 0x0b
const PLAYER_REJECT := 0x0c      # NfMain 0x100478b1: +0x6d4 = 1 — klient ponawia EVENT_PLAYER_REQ
const PLAYER_ACCEPT := 0x0d      # NfMain 0x100478c5: +0x6d5 = 1 — koniec oczekiwania na gracza
const PLAYER_CREATE := 0x0e
const PLAYER_ACTIVATE := 0x0f
const PLAYER_TYPE_SET := 0x11
const PLAYER_NAME_SET := 0x13
const PLAYER_STAT := 0x15        # nazwa w GetTypeName „Unknown”; u32 z 0x1004a870 − 1
const TYPE_REQID := 0x2d
const TYPE_SETID := 0x2e
const JOIN := 0x51

const TO_TYPES := 0xfb000000
const TO_SERVER := 0xfd000000
const TO_SELF := 0xf0000000
const TO_CLIENT := 0xff000000    # NfMain klienta (0x10047880): 0x0d / 0x0c, EVENT_MISSION_*, EVENT_TIME_*

const HDR := 0x11

static func make(code: int, target: int, extra := PackedByteArray(), reliable := true, sender := 0) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(HDR)
	b.encode_u32(0, HDR + extra.size())
	b[4] = 1 if reliable else 0
	b.encode_u32(5, code)
	b.encode_u32(9, sender)
	b.encode_u32(0xd, target)
	return b + extra

# Napisy zdarzeń w kodowaniu gry: tablica znaków czcionek gry (ta sama co w tekstach pakietu Polski,
# mission_game.PL_TABLE, docs/FILE_FORMATS.md), nie Windows-1250. Etap 200 [pomiar]: klient oryginału przysłał
# komunikat 0x8 „precell przy[\xe5czy[ si\xe4 do gry.” (ł = 0x5b, ą = 0xe5, ę = 0xe4). Wcześniejsza wersja
# z Windows-1250 (opis „zosta  zg adzony” widziany przez klienta portu) była błędnym wnioskiem.
# polish = false (inny pakiet językowy) → bajty jak Latin-1.
static var polish := true
const _PL := {"ś": 0x24, "ć": 0x7b, "ł": 0x5b, "Ł": 0x5d, "Ś": 0xa7, "ń": 0xa8, "ę": 0xe4, "ą": 0xe5, "ó": 0xf6,
	"ź": 0xf8, "ż": 0xfc, "Ż": 0xdc, "Ó": 0xd6, "Ą": 0xc5, "Ć": 0x7d, "Ę": 0xc4}

static func encode_game(s: String) -> PackedByteArray:
	var b := PackedByteArray()
	for ch in s:
		var c := ch.unicode_at(0)
		if polish and _PL.has(ch):
			b.append(int(_PL[ch]))
		elif c < 0x100:
			b.append(c)
		else:
			b.append(0x3f)   # znak spoza czcionki [uproszczenie]
	return b

static func decode_game(b: PackedByteArray) -> String:
	var rev := {}
	if polish:
		for k in _PL:
			rev[int(_PL[k])] = k
	var out := ""
	for c in b:
		out += String(rev[c]) if rev.has(c) else String.chr(c)
	return out

static func str64(s: String) -> PackedByteArray:
	return strn(s, 64)

# Etap 261: napis w buforze n B (NfEventString 64, NfEventString128 — 0x10057d90, rozmiar 0x91; NfEventString256 —
# 0x10057dc0, rozmiar 0x111) [kod]
static func strn(s: String, n: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(n)
	var a := encode_game(s)
	for i in mini(n - 1, a.size()):
		b[i] = a[i]
	return b

static func u32(v: int) -> PackedByteArray:
	var b := PackedByteArray()
	b.resize(4)
	b.encode_u32(0, v & 0xffffffff)
	return b

static func string_event(code: int, target: int, s: String) -> PackedByteArray:   # 0x10057d60
	return make(code, target, str64(s))

static func string_int_event(code: int, target: int, s: String, v: int) -> PackedByteArray:   # 0x10057b90
	return make(code, target, str64(s) + u32(v))

static func int_event(code: int, target: int, v: int) -> PackedByteArray:   # 0x10057cf0
	return make(code, target, u32(v))

# rozbiór zapisu zdarzenia; wynik: {size, reliable, code, sender, player (sender >> 24), target, data}
static func parse(b: PackedByteArray) -> Dictionary:
	if b.size() < HDR:
		return {}
	var n := mini(int(b.decode_u32(0)), b.size())
	return {"size": n, "reliable": b[4] != 0, "code": b.decode_u32(5), "sender": b.decode_u32(9),
		"player": b.decode_u32(9) >> 24, "target": b.decode_u32(0xd), "data": b.slice(HDR, n)}

# Etap 246: nazwa węzła / typu bez tablicy znaków czcionki („$unique0” — „$” to „ś” w tablicy polskiej czcionki)
static func data_ascii(d: PackedByteArray, off := 0) -> String:
	var e := off
	while e < d.size() and e < off + 64 and d[e] != 0:
		e += 1
	return d.slice(off, e).get_string_from_ascii()

static func data_string(d: PackedByteArray, off := 0, maxlen := 64) -> String:
	var e := off
	while e < d.size() and e < off + maxlen and d[e] != 0:
		e += 1
	return decode_game(d.slice(off, e))

# Sekwencja dołączenia klienta po PlayerID (NfMain 0x10045d30) [kod]:
# 1. EVENT_PLAYER_TYPE_SET (0x11 → 0xf0000000): `playertype` + identyfikator typu (gdy klient go nie zna — najpierw
#    EVENT_TYPE_REQID 0x2d → 0xfb000000 z nazwą; pomiar Etapu 189: „WuSubU995”), SendToServerOnly;
# 2. EVENT_PLAYER_NAME_SET (0x13 → 0xf0000000): `playername`;
# 3. zdarzenie 0x15 (→ 0xf0000000): u32;
# 4. EVENT_PLAYER_REQ (0x0b → 0xfd000000, sama głowa), potem PollRemote do odpowiedzi 0x0d (przyjęty) / 0x0c
#    (ponów) albo 5 s (0x1007dc6c) — wtedy ponowienie EVENT_PLAYER_REQ.
static func client_join(player_type: String, type_id: int, player_name: String, stat: int) -> Array:
	return [string_int_event(PLAYER_TYPE_SET, TO_SELF, player_type, type_id),
		string_event(PLAYER_NAME_SET, TO_SELF, player_name),
		int_event(PLAYER_STAT, TO_SELF, stat),
		make(PLAYER_REQ, TO_SERVER)]

# Odpowiedź serwera na EVENT_PLAYER_REQ (NfServer::ProcessEvent 0x1005a610) [kod + pomiar Etapu 191]: gdy żaden inny
# gracz nie dołącza (+0x14), zdarzenie 0x0d do 0xff000000 (SendToClient) i EVENT_PLAYER_CREATE (0x0e → 0xfd000000,
# 0x1d bajtów: +0x11 u32 0, +0x15 numer gracza, +0x19 u32 0) dla każdego istniejącego gracza; inaczej 0x0c (ponów).
# Pomiar: serwer oryginału (gracz 1) po prośbie gracza 2 wysłał 0x0d i PLAYER_CREATE gracza 1.
static func server_accept(existing_players: Array) -> Array:
	var out := [make(PLAYER_ACCEPT, TO_CLIENT)]
	for pid in existing_players:
		out.append(make(PLAYER_CREATE, TO_SERVER, u32(0) + u32(int(pid)) + u32(0)))
	return out

static func server_reject() -> PackedByteArray:
	return make(PLAYER_REJECT, TO_CLIENT)
