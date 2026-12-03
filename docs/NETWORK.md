# Gra sieciowa (R2, R32) — rozpoznanie z kodu i warstwa transportowa

Oryginał: AfEngine.dll (klasy `Net`, `NetServer` / `NetClient`, `UdpServer` / `UdpClient`, `IpxServer` /
`IpxClient`, `NfServer`, `NfEvent*`, okna `GuiMultiplayer`, `GadServerList`, `DownloadProgress`). Dogfighter.exe
nie importuje nic sieciowego — całość jest w silniku. Gniazda: WSOCK32 po numerach (socket, bind, setsockopt,
sendto, recvfrom, inet_addr, gethostbyname, gethostbyaddr, htons/ntohs, WSAStartup) [kod: importy AfEngine].

## Etap 188 — warstwy i transport UDP [kod]

**Warstwy:**
1. Transport — `UdpServer` / `UdpClient` (TCP/IP) i równoległe `IpxServer` / `IpxClient` (ten sam interfejs:
   Open, Close, Flush, GetMessage, PutMessage, Resend, wątki wejścia / wyjścia).
2. Gra — `NfServer`: gracze (AllocPlayer / ReservePlayer, identyfikatory, GetPlayerByNetId), zdarzenia
   (`SendPublicEvent` / `SendPrivateEvent`, `PollRemote`, `ProcessEvent`), przesyłanie plików poziomu
   (UploadFile / GetRemoteFile, zmienne `transfer_enabled`, `transfer_fast`), informacja o serwerze (UpdateInfo).
3. Zdarzenia — `NfEvent` (+0x0 rozmiar, +0x4 „pewne”, +0x5 kod zdarzenia) i 31 klas pochodnych
   (NfEventInteger, NfEventPosition, NfEventSpawn, NfEventDamage, NfEventProjectile, NfEventPlayerStats…).
   SendToServer / SendToClient / Broadcast ustawiają +0x4 i wołają `NfServer::SendPrivateEvent` /
   `SendPublicEvent` (0x10057aa0…0x10057b20). Nazwy 177 kodów zdarzeń (GetTypeName 0x10057110: EVENT_PLAYER_CREATE,
   EVENT_SETPOS, EVENT_APPLYDAMAGE, EVENT_KILLED, EVENT_IA_OPEN, EVENT_WEAPON_ATTACK…) — tabela
   `work/pomiary/etap188/nfevent_names.txt` [pomiar: tablica skoków 0x10057584].
4. Interfejs — okno `GuiMultiplayer` (zakładki „Uruchomienie serwera”, „Przyłącz się do gry”, „Książka adresowa”,
   lista `GadServerList`, „Odśwież listę”) [zrzut z Wine `work/test_mcp/zrzuty/po_akcji_20261129_163920.png`].

**Uruchomienie** (NfServer::Connect 0x1005ad90): serwer — gdy zmienna `network` ≠ 0: `IpxServer` (+0x1c)
i `UdpServer` (+0x24) na porcie **0x4bc8 = 19400** („IPX Server started.”, „TCP/IP Server started.”); klient — próba
IPX (+0x20), potem UDP (+0x28) na tym samym porcie („Attemping connect to '%s'”).

**UDP** (Open 0x100551e0, Startup 0x100563e0): socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP), SO_BROADCAST = 1, serwer
bind(INADDR_ANY, 19400), klient bind(INADDR_ANY, 0); bufory 0x400 bajtów — największy datagram.

**Datagram** = ciąg komunikatów z nagłówkiem 9 bajtów: +0 typ (u32 LE), +4 numer (u32), +8 „pewny” (bajt).
- pewny (+8 = 1): +4 = numer kolejny połączenia (od 1), dane do końca datagramu; odbiorca odsyła Verified z numerem
  (0x10055610); nadawca trzyma kopię i ponawia po 1000 ms bez limitu prób (Resend 0x10055f40);
- zwykły (+8 = 0, +4 ≠ 0): +4 = długość danych; zwykłe komunikaty są pakowane w buforze połączenia i wysyłane przy
  przepełnieniu albo Flush (PutMessage 0x10055d10, 0x100560c0);
- sterujący (+8 = 0, +4 = 0): dane do końca datagramu.

**Typy** (nazwy z 0x10055a70):

| typ | nazwa | znaczenie |
|---|---|---|
| 0x10000002 | Shutdown | zamknięcie: serwer → wszyscy (Close 0x10055360), klient → serwer (Disconnect) |
| 0x10000003 | Verified | potwierdzenie pewnego; serwer usuwa z listy ponowień po samym numerze (bez sprawdzenia połączenia) |
| 0x10000004 / 5 | Ping / Pong | Ping → Pong (także bez połączenia); Pong tylko odświeża połączenie |
| 0x10000006 / 7 | Connect / Disconnect | lokalnie u serwera (dane: adres inet_ntoa / „Shutdown”) |
| 0x10000008 / 9 | Connected / Disconnected | lokalnie u klienta |
| 0x20000000 | Client Data | dane gry klient → serwer |
| 0x20000001 | Challenge | prośba o połączenie (tylko z nieznanego adresu) |
| 0x20000002 | Query | pytanie o serwer (rozgłoszenie 255.255.255.255 albo host — EnumServers 0x10056300) |
| 0x30000000 | Server Data | dane gry serwer → klient |
| 0x30000001 | (odpowiedź na Query) | 0x9d bajtów NetServerInfo |
| 0x30000002 | Accepted | pewny; klient czeka na niego do 10000 ms (Connect 0x10056520) |
| 0x30000003 | Denied | brak miejsc (połączeń ≥ +0xb8, domyślnie 256 — SetMaxConnections); klient go nie obsługuje — Connect (0x1005660a…) czeka dalej na Accepted do 10000 ms [kod, Etap 257] |
| 0x30000004 | PlayerID | (warstwa gry) |

**Zerwanie:** połączenie bez odbioru przez 10000 ms (serwer Cleanup 0x10056180, klient 0x10056bab).

**NetServerInfo** (0x9d bajtów; NfServer::NfServer 0x1005a4e4, UpdateInfo 0x1005c0e0, SetServerInfo 0x10052a80):
+0x00 wersja 0x6e, +0x04 GUID (UuidCreate), +0x14 nazwa hosta (wpisuje klient: gethostbyaddr nadawcy, 0x100569a6),
+0x34 `gamename`, +0x54 nazwa misji albo „(Unknown)”, +0x74 `userlevel` / `level` albo „(Unknown)”, +0x94 liczba graczy,
+0x98 `maxplayers`, +0x9c bajt z misji (vtable+0x28). Napisy po 32 bajty (strncpy 0x20).

**Port** (`scripts/net_udp.gd`, `OaNetUdp`): Server / Client z tym samym formatem bajtów, pakowaniem, potwierdzeniami,
ponawianiem 1000 ms, zerwaniem 10000 ms, Query / NetServerInfo, Challenge / Accepted / Denied; jednowątkowo — `poll(now)`
co klatkę zamiast wątków wejścia / wyjścia [projekt własny: równoważne]. Obsługa Denied / Shutdown / Ping po stronie
klienta odczytana skrótowo — Denied ignorowane (Etap 257 [kod]); Shutdown / Ping [uproszczenie]. IPX — nieprzeniesione (Godot nie ma IPX; gra próbuje IPX przed UDP, więc
TCP/IP wystarcza do gry z oryginałem) [uproszczenie]. Test `tests/net_udp_test.gd` (localhost): 14 sprawdzeń, 0 błędów.

**Zgodność z oryginałem (Etap 188):** powłoka urządzenia (VM) nie ma sieci hosta — serwer portu nie odbierał rozgłoszeń
gry w Wine (pomiar nieudany, `tests/net_udp_serwer.gd`). Narzędzie `oa_test_mcp` 0.3.8 dostało `siec_udp` (datagramy
UDP na hoście: wysyłka hex, nasłuch, automatyczne odpowiedzi) — po restarcie aplikacji Claude: Query do serwera
oryginału („Uruchomienie serwera”) i odpowiedź NetServerInfo portu na Query z listy serwerów oryginału.

**Plan przeniesienia (bloki):**
1. zgodność transportu z oryginałem w Wine (`siec_udp`): Query / NetServerInfo w obie strony, Challenge / Accepted;
2. warstwa gry `NfServer`: dołączenie gracza (EVENT_JOIN, EVENT_PLAYER_REQ / CREATE / ACTIVATE, PlayerID),
   format zdarzeń (`NfEvent::Save` 0x10057b50, rozmiar +0x0) — z zapisem ruchu z oryginału;
3. okno `GuiMultiplayer` (MmMultiplayer: serwer / dołącz / książka adresowa) w miejsce ustawień pojedynku z botami;
4. zdarzenia rozgrywki pojedynku (ruch, strzały, trafienia, zestrzelenia, znajdźki, wynik) i przesyłanie poziomów;
5. R32 — GCCS (porównanie danych między graczami), potem R13 / R23 (porównania z graczami sieciowymi).

## Etap 189 — zgodność transportu z oryginałem w Wine [pomiar + kod]

Narzędzie `siec_udp` (oa_test_mcp 0.3.8) na hoście, port 19400, gra w Wine (okno „Tryb wieloosobowy”). Zapis datagramów:
`work/pomiary/etap189/oryginal_klient.txt`.

- **Lista serwerów:** „Odśwież listę” wysyła Query `02000020 00000000 00` (rozgłoszenie) — format jak z kodu. Odpowiedź
  w formacie portu (NetServerInfo 0x9d) pokazuje się w oryginale: „OpenAirfix (v1.10)” (wersja 0x6e = 110), protokół UDP,
  tryb „Dogfight” (+0x54), poziom „df_1” (+0x74), gracze „1 / 8” (+0x94 / +0x98) [pomiar `work/test_mcp/zrzuty/
  zrzut_20261129_200345.png`, `…200605.png`].
  - `+0x9c` = 0 → status „Loading”, dołączenie nie startuje; 1 → „Online”.
  - `+0x14`: klient wpisuje tu wynik gethostbyaddr nadawcy; w Wine się nie udaje, więc zostaje napis serwera — pusty daje
    pusty „Adres” i brak Challenge, adres IP serwera daje „Adres: 192.168.1.100” i połączenie. Port wpisuje swój adres
    [projekt własny wg pomiaru; oryginał zostawia tu niezainicjowaną pamięć].
  - Dołączenie wysyła najpierw ponownie Query — serwer bez odpowiedzi znika z listy.
- **Łączenie:** Challenge jest komunikatem **pewnym** z numerem 0 (`01000020 00000000 01`), ponawianym co ≈ 1000 ms do
  Verified(0) — PutMessage(…, 1) w Connect 0x100565d3, numeracja pewnych komunikatów klienta od 0 (`+0x3c` = 0,
  serwera od 1) [kod + pomiar]. Accepted (`02000030 01000000 01`) klient potwierdza Verified(1) [pomiar].
- **Warstwa gry po połączeniu:** serwer oryginału na Connect (PollRemote 0x1005b229…0x1005b393) — przy wolnym miejscu
  (`+0x94` < `+0x98`) i `+0x9c` ≠ 0: AllocPlayer, PlayerID (0x30000004, pewny, u32 numer gracza), zdarzenie
  EVENT_PLAYER_CREATE (kod 0xe, cel 0xfd000000) do pozostałych graczy; inaczej odmowa [kod]. Po PlayerID
  (`04000030 02000000 01 01000000`) klient potwierdza Verified(2) i wysyła pierwsze zdarzenie: Client Data, pewny nr 1,
  dane = zapis NfEvent (rozmiar 0x51, „pewne” 1, kod 0x2d EVENT_TYPE_REQID, dalej pola zdarzenia z napisem) [pomiar].
  Bez odpowiedzi warstwy gry klient po kilku sekundach wysyła Shutdown.
- **Port** (`net_udp.gd`): Challenge klienta pewny, nr 0, ponawiany w trakcie łączenia; numeracja klienta od 0;
  `Server.auto_player_id` — PlayerID zaraz po Accepted (test zgodności). Test `tests/net_udp_test.gd`: 15 sprawdzeń,
  0 błędów (nowe: bajty Challenge jak w oryginale).
- **Dalej:** odpowiedzi warstwy gry — EVENT_TYPE_REQID → EVENT_TYPE_SETID (identyfikatory typów), stan misji
  (EVENT_INIT_REQ / EVENT_STATE_REQ, EVENT_MISSION_*), dołączenie gracza (EVENT_JOIN, EVENT_PLAYER_*), format pól
  zdarzeń z `NfEvent::Save` / konstruktorów klas NfEvent*; serwer oryginału („Uruchomienie serwera”) jako źródło
  odpowiedzi do zapisu.

## Etap 190 — warstwa gry: zdarzenia i dołączenie [kod + pomiar]

**Serwer oryginału w Wine** („Uruchomienie serwera”: Dogfight, „A Clean Fight”), klient = `siec_udp`
(`work/pomiary/etap190/oryginal_serwer.txt`):
- NetServerInfo: `+0x14` to niezainicjowana pamięć (resztki napisów), `+0x34` „Dogfight_Server”, `+0x54` „Pojedynek” (nazwa
  trybu z pakietu języka), `+0x74` „A_Clean_Fight”, gracze 1 / 6, `+0x9c` = 1 — układ z Etapu 188 potwierdzony [pomiar];
- Challenge (pewny nr 0) → Verified(0), Accepted (nr 1), PlayerID (nr 2) = **gracz 2** (serwer jest graczem 1); serwer sam
  wysyła Ping (≈ 730 ms po połączeniu) [pomiar];
- powtórzone EVENT_TYPE_REQID zostało potwierdzone (Verified), ale bez odpowiedzi: przy Client Data serwer szuka gracza
  połączenia (GetPlayerByNetId, PollRemote 0x1005b3b6), a ten powstaje dopiero po prośbie o gracza [kod].

**NfEvent** (konstruktor bazowy 0x100570e0) [kod]: +0x0 rozmiar (baza 0x11), +0x4 „pewne” = 1, +0x5 kod, +0x9 nadawca
(serwer wpisuje numer gracza połączenia << 24 — 0x1005b3f1), +0xd adresat. Klasy dołączenia:
- 0x10057d60 — 0x51: napis[64] +0x11 (EVENT_TYPE_REQID 0x2d, EVENT_PLAYER_NAME_SET 0x13);
- 0x10057b90 — 0x55: napis[64] +0x11, u32 +0x51 (EVENT_PLAYER_TYPE_SET 0x11, EVENT_TYPE_SETID 0x2e);
- 0x10057cf0 — 0x15: u32 +0x11 (zdarzenie 0x15);
- 0x10057bd0 — 0x1d: 3 × u32 (EVENT_PLAYER_CREATE 0xe).
Adresaci: 0xfb000000 — baza typów serwera, 0xfd000000 — serwer, 0xf0000000 — gracz nadawcy. Przechwycone REQID
z Etapu 189 = napis „WuSubU995” (+0x11) do 0xfb000000.

**Dołączenie klienta** (NfMain 0x10045d30, po PlayerID) [kod]:
1. EVENT_PLAYER_TYPE_SET (0x11) z `playertype` i identyfikatorem typu — gdy klient go nie zna, najpierw REQID (0x2d) do
   bazy typów (wyszukiwanie typu 0x10027940 z prośbą); serwer odpowiada EVENT_TYPE_SETID (0x2e, nazwa + identyfikator,
   0xffffffff dla nieznanego — 0x10027ce7 / 0x10027d5e, SendToClient);
2. EVENT_PLAYER_NAME_SET (0x13) z `playername`;
3. zdarzenie 0x15 (u32);
4. EVENT_PLAYER_REQ (0x0b → 0xfd000000), potem PollRemote do odpowiedzi serwera **0x0d** (przyjęty: `+0x6d5` = 1,
   0x100478c5) albo **0x0c** (ponów: `+0x6d4` = 1, 0x100478b1); po 5 s (0x1007dc6c) — ponowienie prośby.
NfMain obsługuje też EVENT_MISSION_REQ / SET / CHANGE (0x46–0x48), EVENT_TIME_* (0x4a–0x4d), EVENT_SERVER (0x4f),
EVENT_JOIN (0x51), EVENT_MAP (0x52) (tablica skoków 0x10048288).

**Inne komunikaty warstwy gry** (PollRemote): 0x20000003…0x20000008 i 0x30000005…0x30000008 — przesyłanie plików
poziomu (UploadFile / GetRemoteFile; „File Request: %s (%d bytes)”, „Upload request accepted / rejected”; prośba
0x20000005 ma 0x8c bajtów) [kod, do odczytu].

**Port:** `scripts/net_event.gd` (`OaNetEvent`) — zapis / rozbiór NfEvent, klasy dołączenia, `client_join` (kolejność
z 0x10045d30). Test `tests/net_event_test.gd`: 5 sprawdzeń, 0 błędów — REQID z portu bajt w bajt równe przechwyconemu.

**Narzędzie:** `oa_test_mcp` 0.3.9 — `siec_udp` z `potwierdzaj` (Verified na komunikaty pewne), `pong`, `{NUM}` (numer
pewny narzędzia) i `raz` (odpowiedź na pierwszy taki datagram) — do prowadzenia wymiany krok po kroku; wymaga restartu
aplikacji Claude.

## Etap 191 — pełne dołączenie do serwera oryginału [pomiar + kod]

`siec_udp` (wersja 0.3.8 — aplikacja nie przeładowała 0.3.9, więc potwierdzenia ręcznie w kolejnych wywołaniach) jako
klient serwera oryginału w Wine; zapis `work/pomiary/etap191/dolaczenie_do_serwera_oryginalu.txt`.

- **Odmowa przy wczytywaniu:** połączenie zaraz po „Uruchomieniu serwera” dostało zamiast PlayerID komunikat 0x10000009
  (pewny, bez danych) — gałąź odmowy PollRemote 0x1005b37b (`+0x9c` = 0 albo brak miejsc) [pomiar + kod].
- **Dołączenie:** po PlayerID (gracz 2) klient wysyła jako Client Data (pewne nr 1–4): EVENT_PLAYER_TYPE_SET („AcHurricane”
  z `user.ini` kopii, identyfikator 0xffffffff), EVENT_PLAYER_NAME_SET, 0x15 (0), EVENT_PLAYER_REQ. Serwer potwierdza
  i odpowiada Server Data:
  - nr 3: zdarzenie **0x0d** (przyjęty) do 0xff000000 (`11000000 01 0d000000 00000000 000000ff`);
  - nr 4: **EVENT_PLAYER_CREATE** (0x0e → 0xfd000000, 0x1d bajtów) gracza **1** (serwer): +0x11 = 0, +0x15 = 1, +0x19 = 0.
  Kod: NfServer::ProcessEvent 0x1005a610 — przy PLAYER_REQ, gdy nikt inny nie dołącza (`+0x14`), 0x0d i zapamiętanie
  gracza w `+0x14`, inaczej 0x0c (ponów) [kod].
- Osobne REQID przed prośbą o gracza zostaje potwierdzone, ale bez SETID.
- **Po przyjęciu:** serwer już tylko pinguje (≈ 1–2 s) i czeka na następny krok klienta. JoinServer (0x10046030):
  Connect → synchronizacja bazy typów (0x10027640) → „set ingame true” → wyszukanie typu `playertype` z prośbą
  (0x10027940) → sekwencja 0x10045d30. Przejście do misji (EVENT_MISSION_REQ / SET 0x46–0x47, EVENT_JOIN 0x51 — obsługa
  w NfMain 0x10047880) — następny etap.
- **Port:** `OaNetEvent.server_accept` / `server_reject` (odpowiedź na PLAYER_REQ) i stała `TO_CLIENT` (0xff000000).
  Test `tests/net_event_test.gd`: 7 sprawdzeń, 0 błędów — TYPE_SET / PLAYER_REQ portu i odpowiedź serwera portu bajt
  w bajt jak w wymianie z oryginałem.

## Etap 192 — po dołączeniu: prośba o misję [pomiar + kod]

`siec_udp` 0.3.9 (po restarcie aplikacji: `potwierdzaj`, `pong`, `{NUM}`, `raz`) — wymiana bez ręcznych potwierdzeń;
zapis `work/pomiary/etap192/misja_po_dolaczeniu.txt`.

- Dołączenie z Etapu 191 powtórzone automatycznie (0x0d, PLAYER_CREATE gracza 1). Po „Graj!” na serwerze jego ekran
  pokazuje komunikat **„oatest przyłączył się do gry.”** — nazwa z EVENT_PLAYER_NAME_SET narzędzia [pomiar].
- **EVENT_MISSION_REQ** (0x46 → 0xff000000, sama głowa 0x11) — potwierdzony (Verified), bez odpowiedzi (przed i po „Graj!”).
  Kod serwera (NfMain 0x100478d9…0x10047b0f): GetPlayerByID(nadawca >> 24), log „Mission request from player %d.”,
  zdarzenia EVENT_CONSOLE_VAR (0x9, napis 0x51) do 0xff000000: „netuserlevel %s” albo „netlevel %s”, „nl_checksum %d”,
  zmienne `gamemode` („%s %s”), potem EVENT_MISSION_SET (0x47) z nazwą misji (SendToClient) [kod]. Klient: MISSION_SET →
  StartMission (0x10047b49), MISSION_CHANGE (0x48) → StopMission i MISSION_REQ („Requesting new mission.”) [kod].
- Po kilku sekundach serwer zamknął połączenie klienta (cisza bez Ping, NetServerInfo znów z 1 graczem) — przyczyna
  do ustalenia (przypuszczenie: klient po przyjęciu musi wejść do misji / wysyłać stan, inaczej serwer go usuwa) — dalej → Etap 199 (przegląd R88, niżej).
- Wniosek o kolejności: klient zna poziom z NetServerInfo (`+0x74`), więc wczytuje misję sam, a MISSION_REQ służy zmianie
  misji (MISSION_CHANGE) [kod]; [✅ Etap 199 — przegląd R88] co klient oryginału wysyła po 0x0d (serwer
  portu z `server_accept` i `siec_udp` 0.3.9 jako serwer dla klienta oryginału).

## Etap 193 — gra sieciowa w porcie (grywalna)

**Pliki:** `scripts/net_udp.gd` (transport), `scripts/net_event.gd` (zdarzenia), `scripts/net_game.gd` (`OaNetGame` —
warstwa gry), `scripts/dogfight.gd` (gracze sieciowi), `scripts/mission_game.gd` / `scripts/weapons.gd` (zaczepy),
`scripts/frontend.gd` (okno pojedynku).

**Uruchomienie:**
- menu → Gra wieloosobowa (okno „Ustawienie pojedynku”): wiersz **„Gra sieciowa”** — „nie (boty)” / „serwer” / „dołącz”;
  przy „dołącz” wiersz **„Serwer”** z listą znalezionych serwerów (rozgłoszenie Query co 2 s na 255.255.255.255:19400
  i 127.0.0.1) — poziom i ustawienia bierze z serwera; okno własne zamiast GuiMultiplayer oryginału [uproszczenie];
- wiersz poleceń misji: `--dogfight=<poziom> --net-host[=port] [--net-name=…] [--net-max=N]` albo
  `--net-join=adres[:port]` (domyślnie port 19400).

**Zgodne z oryginałem** [kod + pomiar Etapów 188–192]: transport (datagram, komunikaty pewne / zwykłe, Verified,
ponawianie, zerwanie), Query / NetServerInfo, Challenge / Accepted / PlayerID (serwer = gracz 1, klienci od 2), Ping
serwera co 1 s, dołączenie klienta (TYPE_SET, NAME_SET, 0x15, PLAYER_REQ → 0x0d, PLAYER_CREATE), nadawca zdarzeń
(+0x9 = gracz << 24) wpisywany przez serwer, drużyna = numer gracza + 10 (Dogfight.mode 0x10001cfc), komunikaty
dołączenia (157 / 158) i zestrzelenia (134–138), limity czasu i zestrzeleń.

**Projekt własny** (zawartość zdarzeń rozgrywki oryginału nieodczytana; kody z tabeli GetTypeName):
- 0x92 pojawienie (typ, kamuflaż), 0x77 stan samolotu (położenie, kwaternion, prędkość, przepustnica, zdrowie) ≈ 20 Hz
  jako komunikat zwykły, 0x3f wystrzał (broń, poziom techniki, punkt, prędkość; MGun zwykły, reszta pewny), 0x93
  zestrzelenie, 0x1d wynik, 0x1b wyjście, 0x9 ustawienia serwera (dogfight_timelimit / fraglimit / teamplay), nazwy
  i typy istniejących graczy (NAME_SET / TYPE_SET z nadawcą) dla nowego klienta;
- serwer przekazuje zdarzenia klientów pozostałym (gwiazda), sam też gra;
- samoloty innych graczy to kukły (aktor bez fizyki i AI, `remote`), położenie z ostatniego stanu + ekstrapolacja
  prędkością (do 0.25 s) i wygładzanie, pokój co 0.2 s; bryła trafień zostaje;
- trafienia: wystrzał odtwarzany u wszystkich, obrażenia liczy tylko właściciel trafionego samolotu (kukły nie biorą
  obrażeń), śmierć własnego samolotu → zgłoszenie do serwera, serwer liczy zestrzelenia / śmierci, komunikat i limit,
  rozsyła zestrzelenie i wynik;
- powtórzone komunikaty pewne (ponowienie po utracie Verified) tylko potwierdzane, bez ponownego przetworzenia;
- sieć działa w pauzie (węzeł `PROCESS_MODE_ALWAYS`); w grze sieciowej bez botów.
[uproszczenie]: limit czasu liczy każdy komputer od swojego startu misji; znajdźki lokalne; brak IPX i przesyłania
poziomów (klient musi mieć poziom); okno ustawień własne.

**Testy:**
- `tests/net_udp_test.gd` 15/15 (z odrzucaniem powtórek), `tests/net_event_test.gd` 7/7;
- dwie instancje na localhost (`work/pomiary/etap193/test_sieci.sh`): dołączenie, pojawienie po obu stronach, stan
  w obie strony (≈ 450 zdarzeń / 20 s), serwer strzela do kukły klienta (`OA_NET_TEST_SHOOT`) → u klienta trafienia
  (100 → −2), śmierć, zgłoszenie, wynik serwer 1/0 – klient 0/1 po obu stronach, komunikat zestrzelenia, ponowne
  pojawienie; trzy instancje — klient B widzi zestrzelenia i pojawienia klienta A, wyjście gracza u pozostałych;
- frontend: lista serwerów znajduje serwer portu (`OA_DF_NETTEST`);
- zrzut widoku klienta (`work/pomiary/etap193/klient_widok.png`); regresja kampanii 20/20 identyczna, pojedynek z botami
  bez zmian.
**Zgodność rozgrywki z oryginałem** (klient oryginału na serwerze portu i odwrotnie): transport i dołączenie
sprawdzone (Etapy 189–192); zdarzenia rozgrywki oryginału — do odczytu (następny krok: zapis zdarzeń ruchu i strzałów
klienta oryginału po przyjęciu, wtedy podmiana kodów / pól 0x77 / 0x3f / 0x93 na oryginalne).

## Etap 194 — klient oryginału na serwerze narzędzia [pomiar + kod] (w toku)

Narzędzie: `oa_test_mcp` 0.4.0 — `siec_serwer` (serwer UDP w wątku tła, reguły odpowiedzi z szablonami `{NUM}`,
`{R:od:dł}`, `{ID:od:dł}`, `{GRACZ}`); reguły `work/pomiary/etap194/reguly*.json`, zapisy `proba1…3_surowy.txt`
(dekoder `dek.py`, zdarzenia `proba*_zdarzenia.txt`).

- **NetServerInfo bez pola długości:** `01000030 00000000 00` + 0x9d bajtów (z polem długości klient czyta wersję z
  bajtu 0x9d → „v1.57”, „Version mismatch”) [pomiar].
- **Synchronizacja bazy typów** (JoinServer 0x10046030 → 0x10027640 → 0x10028350, „Syncronizing database.”): dla każdego
  typu bez identyfikatora EVENT_TYPE_REQID (0x2d, nazwa[64] → 0xfb000000), czekanie ≤ 5 s (0x1007dc6c) na EVENT_TYPE_SETID
  (0x2e, nazwa[64] + u32 id → 0xfb000000), ustawienie `+0x1c` typu (0x10027dbf); bez odpowiedzi „Failed.” i okno
  „Failed to verify '%s'.” [kod + pomiar]. Klient wersji 1.20 pyta o **138 typów** (Wu*, Wp*, Pu*, Ia*, Gu*, Au*, Ac*,
  Fx*) w stałej kolejności; serwer nadaje identyfikatory z własnego licznika (0x1002836c), więc **identyfikatory typów
  w zdarzeniach rozgrywki są serwerowe** (TYPE_SET „AcHurricane” niesie id nadane przez serwer) [pomiar].
- Po synchronizacji: TYPE_SET (adresat = numer gracza << 24, nie 0xf0), NAME_SET (nazwa pilota), 0x15, PLAYER_REQ →
  0x0d + PLAYER_CREATE → **MISSION_REQ (0x46)** z polecenia konsoli `join` (0x10048ac8: lokalne EVENT_JOIN 0x51, potem
  0x46 do serwera) [kod + pomiar].
- **MISSION_SET (0x47)** niesie nazwę trybu (`Game\Modes\<nazwa>.mode`, tu „Dogfight”; StartMission 0x10046120).
  Odpowiedź musi przyjść od razu: wysłana po ~70 s nie została przetworzona (pętla gry nie wywołuje już PollRemote
  0x100485a0 — polecenie aktualizacji sieci) [pomiar + kod].
- Po MISSION_SET klient rozsyła wiadomość 0x8 (→ 0xfe000000, „<pilot> połączył się.”) i prosi o **plik poziomu**:
  0x20000003 (pewny, 0x8c bajtów: „nbn ”, u32 1, ścieżka `Game\Missions\Levels\A_Clean_Fight.level`) [pomiar].
  Kod (0x1002d8dc…0x1002dab5): poziom sieciowy czytany z `cache\<poziom>.level`; suma = fragment **GCCS** (0x53434347,
  0x10038c30 / 0x10038830) porównywana z `nl_checksum` od serwera; niezgodność → `remove` pliku i pobranie od nowa
  (0x20000003 → 0x30000005… — GetRemoteFile 0x1005c290) [kod]. Bez obsługi przesyłania plików klient nie wejdzie do misji.
- **Transport klienta** (Receive 0x10056b90): komunikaty pewne oddawane w kolejności numerów (`+0x40`), starsze usuwane,
  późniejsze czekają [kod]. W jednej próbie potwierdzony SETID nie dotarł do gry („Failed to verify 'FxDebrisBurst'”) —
  wątek odbioru (0x10055540, muteks `+0xf8`) i Receive (muteks `+0x58`) (przyczyna ustalona niżej, „Co budziło stary wątek”: dwa wątki nadpisują bufor [kod + pomiar]). Po
  nieudanym dołączeniu klient trzeba uruchomić od nowa (kolejne połączenie milczy po PlayerID) [pomiar].
- **Przesyłanie pliku** (PollRemote, serwer: typy 0x3000000x, klient: 0x2000000x) [kod, sprawdzone lokalnie narzędziem]:
  1. prośba 0x20000003 (0x8c B): +4 u32 identyfikator klienta, +8 bajt, +9 ścieżka (bez „..”, „:”, „\\”/„/” na początku —
     0x1005bb5d…0x1005bb98);
  2. odpowiedź 0x30000005 (0x18 B): u32 id klienta, u32 id serwera (licznik `+0x124`), bajt tryb (`+0xd`), +0xc u32
     rozmiar pliku (0x1005bc58…0x1005bd07);
  3. klient: 0x20000004 {id serwera} (0x1005b70e…0x1005b7b3); serwer: jeden kawałek 0x30000006 {id serwera, ≤ 0x320 B}
     na każde potwierdzenie (0x1005ba4e…0x1005bad9); po krótszym kawałku 0x30000007 {id serwera} i koniec (0x1005bae5);
  4. klient zapisuje kawałki (0x1005cae0) i po każdym odsyła 0x20000004; 0x30000007 zamyka plik (0x1005bd31).
  Suma GCCS poziomu „A_Clean_Fight” = 9735966 (fragment GCCS, 4 B) → `nl_checksum 9735966` [pomiar pliku].
- **Ping a komunikaty pewne** [pomiar]: dwa razy Ping serwera narzędzia zbiegł się z komunikatem pewnym — raz SETID
  „FxDebrisBurst” nie dotarł do gry mimo Verified, raz klient padł (page fault odczytu 0x0000000D pod 0x10057913 —
  `mov edx,[esi+0xd]` w rozsyłaniu zdarzenia z pustym wskaźnikiem; podwójne Verified(8) tuż przed). Od `oa_test_mcp`
  0.4.2 i w porcie Ping idzie tylko do połączenia bezczynnego [projekt własny wg pomiaru].

**Port (serwer) — zgodność z klientem oryginału** (`net_game.gd`, `net_udp.gd`) [kod + test]:
- `OaNetUdp.Server.ping_idle` — Ping tylko gdy połączenie od 1 s nic nie dostało, od 300 ms nic nie przysłało i nie
  ma niepotwierdzonych komunikatów pewnych (zamiast Ping co 1 s); w grze serwer i tak wysyła stan 20 razy na sekundę;
- baza typów: EVENT_TYPE_REQID → EVENT_TYPE_SETID (`type_id`, licznik od 1, stały id dla nazwy);
- MISSION_REQ → `netlevel <poziom>`, `nl_checksum <GCCS poziomu>` (OaHouseLevel.parse_level), MISSION_SET „Dogfight”;
- przesyłanie pliku: 0x20000003 → 0x30000005 → kawałki 0x30000006 na potwierdzenia 0x20000004 → 0x30000007 (port
  wysyła tylko poziomy, po nazwie pliku z `OaHouseLevel.load_bytes`) [uproszczenie];
- wiadomość 0x8 od klienta rozsyłana dalej.
Test: `work/pomiary/etap194/test_serwer_portu.sh` — serwer portu headless wobec `tools/net_klient_oryginalu.py`
(sekwencja klienta oryginału z zapisu `proba3`): **11 sprawdzeń, 0 błędów** (NetServerInfo, Accepted / PlayerID, SETID
dla 4 typów i powtórki, 0x0d + PLAYER_CREATE bajt w bajt jak serwer oryginału, netlevel / nl_checksum 9735966,
MISSION_SET, plik poziomu 3514 B bajt w bajt, brak Ping w trakcie przesyłania). Port↔port (`etap193/test_sieci.sh`)
bez zmian: zestrzelenie i wynik.
- **Dalej:** klient oryginału na `siec_serwer` 0.4.2 z przesłaniem poziomu (reguły `reguly3.json`) — wejście do misji
  i zapis zdarzeń rozgrywki (ruch, strzały, zestrzelenia), potem podmiana 0x77 / 0x3f / 0x93 w porcie.
- **Próby 4–7 (oa_test_mcp 0.4.2, `reguly3.json`)** [pomiar, `work/pomiary/etap194/serwer_20261129_22*.txt`]:
  - Ping przy bezczynności: dwa razy klient padł w synchronizacji (page fault 0x10057913, przy typie 98 i 80), oba razy
    z podwójnym Verified tuż przed — Ping nie był przyczyną;
  - Ping co 1 s (`ping: zawsze`): synchronizacja 138/138 w obu próbach, ale **MISSION_SET nie przetworzony** (w konsoli
    gry brak „Mission set:”), gdy odpowiedź na MISSION_REQ szła rzutem trzech komunikatów pewnych (2 × CONSOLE_VAR +
    MISSION_SET); w próbie 3 rzut dwóch przeszedł, w próbie 1 (wysłany po 70 s) — nie.
  - Stan na ten etap (przyczyna — „Co budziło stary wątek”, niżej [kod + pomiar]): klient oryginału w Wine gubi albo psuje komunikaty pewne przychodzące tuż po sobie (wyścig wątku
    odbioru i Receive); pojedyncze odpowiedzi (SETID na każdy REQID) przechodzą zwykle bez błędu.
- **Komunikaty pewne po jednym** [projekt własny wg pomiaru]: `oa_test_mcp` 0.4.3 (`po_jednym`, domyślnie tak) i port
  (`OaNetUdp.Server.put` → `Conn.queue`): następny komunikat pewny do połączenia dopiero po Verified poprzedniego.
  Testy: narzędzie 7/7 (rzut MISSION_REQ wychodzi po jednym), serwer portu wobec sekwencji klienta oryginału 11/11,
  `net_udp_test` / `net_event_test` 0 błędów, port↔port bez zmian.
- **Próba 8 (0.4.3, Ping co 1 s, po jednym)**: awaria przy 44. typie, znów z podwójnym Verified (w tej samej milisekundzie
  co odpowiedź SETID i Pong) [pomiar]. Wspólne dla wszystkich awarii: odpowiedź narzędzia przychodzi w tej samej
  milisekundzie co prośba klienta (< 1 ms); serwer oryginału odpowiada w kolejnej klatce gry, serwer portu — z pętli gry
  (≈ 16 ms) — hipoteza zastąpiona ustaloną przyczyną niżej („Co budziło stary wątek”). `oa_test_mcp` 0.4.4: `opoznienie_ms` (domyślnie 20) — odpowiedzi z reguł
  z opóźnieniem; test narzędzia 7/7.
- **Próby 9–10 (0.4.4: opóźnienie 20 ms, po jednym, Ping co 1 s)**: synchronizacja 138/138 bez awarii w obu; MISSION_SET
  (z `nl_checksum` i bez) potwierdzony, ale nieprzetworzony [pomiar]. Test: ręczne MISSION_CHANGE (0x48 → klient
  odpowiada nowym MISSION_REQ, 0x10047b5b…0x10047bb7) — brak odpowiedzi, więc **po dołączeniu klient w ogóle nie
  przetwarza zdarzeń z sieci** (komunikaty odbiera i potwierdza wątek transportu, ale PollRemote nie jest wołane) [pomiar].
- **Aktualizacja sieci** [kod]: PollRemote klienta woła polecenie konsoli `time_set` (id 32, rejestracja 0x100444e9,
  wykonanie 0x1004891f → 0x100485a0: PollRemote + EVENT 0x4d do 0xfc000000). `Dogfighter.exe` nie zawiera napisu
  `time_set`; kto wykonuje to polecenie po dołączeniu (pętla silnika, skrypt, zdarzenie serwera) — do ustalenia
  ~~[do sprawdzenia]~~ (Etap 234: ustalone w Etapie 195 — `NfMain::SetTime` 0x100485a0 z pętli exe przy aktywnym oknie). W próbie 3 MISSION_SET przyszedł, zanim klient przestał odpytywać sieć (< 1 ms po MISSION_REQ).
- Wniosek dla bloku: zapis rozgrywki klienta oryginału w Wine na razie niemożliwy (niestabilny odbiór, brak odpytywania
  po dołączeniu); formaty zdarzeń rozgrywki (0x92 / 0x77 / 0x3f / 0x93 i pokrewne) — z kodu (konstruktory NfEvent*,
  odbiorcy w AirCraft / NfPlayer), a `time_set` — z kodu silnika.

## Etap 195 — dlaczego klient oryginału staje po dołączeniu; zdarzenia rozgrywki z kodu (część 1)

**Odpytywanie sieci** [kod]:
- `NfMain::SetTime(__int64)` (eksport, 0x100485a0) = PollRemote + EVENT 0x4d do 0xfc000000; to samo robi polecenie
  konsoli `time_set` (id 32, 0x1004891f). `Dogfighter.exe` woła SetTime / SetRealTime co klatkę z 0x410de0
  (0x410e73 / 0x410f45), ale tylko przy `[aplikacja+0x21]` ≠ 0 (skok 0x410ded);
- `[aplikacja+0x21]` = wParam komunikatu aktywacji okna (0x410caf) — **gra nie tyka i nie odpytuje sieci, gdy okno nie
  ma fokusu**. Okno Wine w testach było zasłonięte (zrzuty spectacle pokazywały okno użytkownika) [pomiar];
- test: NOP skoku 0x410ded w pamięci procesu (`0f 84 9f 01 00 00` → 6 × `90`) — synchronizacja i MISSION_SET dalej bez
  przetworzenia, MISSION_CHANGE bez odpowiedzi [pomiar, próby 11–12, `work/pomiary/etap195/`].

**Utrata komunikatów pewnych** [kod + pomiar]:
- Receive (0x10056b90) oddaje komunikaty pewne ściśle po kolei (licznik `+0x40`): numer mniejszy — usunięty, większy —
  czeka. Komunikat potwierdzony przez wątek odbioru (0x10055540), ale zgubiony przed Receive, **zatrzymuje kolejkę na
  zawsze** — każdy następny czeka na brakujący numer. To wyjaśnia: SETID „Failed”, MISSION_SET potwierdzony bez skutku,
  MISSION_CHANGE bez odpowiedzi. Klient gubi też nasze Verified (ponowione przez klienta 0x15 w próbie 12) [pomiar];
- przyczyna gubienia w Wine nieustalona (podwójne Verified przed awariami) ~~[do sprawdzenia]~~ (Etap 234: ustalona
  w Etapie 196 — drugi wątek odbioru 0x10056890 na tym samym NfClient, budzony Pingiem narzędzia); serwer nie może tego
  naprawić — klient zgubionego komunikatu nie zgłasza.

**Kody zdarzeń** (GetTypeName 0x10057110 → tablica 0x10057584; pełna lista `work/pomiary/etap195/kody_zdarzen.txt`):
0x19 / 0x1a PLAYER_SETPRIMARY / SECONDARYACTOR, 0x31 ACTOR_ACTIVATE, 0x3f WEAPON_ATTACK, 0x59…0x68 sterowanie
(MOVE / STRAFE / TURN / PITCH / THROTTLE / THRUST / BANK / YAW SET i APPLY), 0x6b / 0x6c ENTER / EXIT, 0x6d SETPOS,
0x6e SETSPEED, 0x6f SETAXISROT, 0x70 SETMATRIXROT, 0x72 SETROOM, 0x76 / 0x77 / 0x78 REFRESH_LOCAL / REMOTE / SERVER,
0x7a / 0x7b APPLYFORCE / IMPULSE, 0x7d APPLYDAMAGE, 0x84 HEALTH_SET, 0x87 DEACTIVATE, 0x89 CREATETYPEINSTANCE,
0x90 SET_TEAM, 0x92 SPAWNED, 0x93 KILLED, 0xb3 PROJECTILE_IMPACT, 0xb9 / 0xba PRIMARY / SECONDARY_ATTACK.

**Wysyłka** [kod]: 0x1005ac00(zdarzenie, 0, pewny) — do serwera; 0x10057aa0 — zawsze, 0x10057ac0 — tylko w trybie
sieciowym (`+9` = 0), 0x10057af0 — do klienta.

**Pojawienie gracza** (NfPlayer 0x1005893b, do serwera, pewne) [kod]: EVENT_SPAWNED 0x92 (0x10058bc7, klasa 0x10057ca0);
lokalnie ACTOR_ACTIVATE 0x31 (klasa 0x10057cf0); EVENT_SETPOS 0x6d (klasa 0x10057df0: 3 × float od +0x11);
EVENT_SETMATRIXROT 0x70 (klasa 0x10057ef0: 11 słów = 44 B z pojazdu `+0x1b0`); EVENT_SETROOM 0x72 (u32 z 0x1007c1b8);
EVENT_PLAYER_SETSECONDARYACTOR 0x1a (cel = gracz << 24, +0x11 = 0).
- Refresh aktora (0x10026300): kod 0x76 lokalnie, inaczej 0x77 (klient) / 0x78 (`+9`), czas 8 B, dostarczany lokalnie
  (0x10057910) — to takt czasu aktora, nie stan sieciowy [kod].
- **Dalej:** strumień ruchu w locie — kto wysyła stan / sterowanie samolotu po pojawieniu (AfVehicle 0x1001b9d5 /
  0x1001cb7d, zdarzenia 0x5f / 0x63 / 0x65 z pętli wejścia exe — R7), trafienia (APPLYDAMAGE), zestrzelenia (KILLED).

## Etap 196 — model replikacji oryginału (część 1) [kod]

- **Trasa zdarzeń:** identyfikator aktora = `gracz << 24 | indeks`; 0x1005ac00 kieruje zdarzenie do maszyny-właściciela
  aktora (0x1005bfc0 → 0x1005d070), adresy 0xf0… / 0xfb… / 0xfd… / 0xff… jak wcześniej. Serwer po Client Data wpisuje
  nadawcę i rozsyła zdarzenie lokalnie (0x1005b3f1…0x1005b40b) — bez automatycznego przekazania do innych klientów.
- **Rozsyłanie do wszystkich klientów:** 0x10057b10 (32 wywołania) / 0x10057b30 (67) — wołane z procedur obsługi
  zdarzeń aktorów (AfVehicle, NfPlayer, obiekty interaktywne…), które przekazują dalej przyjęte zdarzenie.
- **NfServer::ProcessEvent** (0x1005a610) obsługuje tylko DELUID, PLAYER_REQ / CREATE / ACTIVATE / 0x10 / DESTROY
  i CREATETYPEINSTANCE.
- **NfPlayer::ProcessEvent** (0x100584b0): PLAYER_TYPE / NAME SET / CHANGE (rozsyłane), 0x2c (5 słów → `+0xac`,
  rozsyłane — prawdopodobnie statystyki gracza), 0x15…0x2b, SETPRIMARY / SECONDARYACTOR, ENTER / EXIT, CALL_TEAM;
  pozostałe (m.in. sterowanie) → aktor gracza lokalnie (0x1005a1a5).
- **Sterowanie z exe:** NfEventInteger do 0xf0000000 (własny gracz), np. 0x65 BANK_SET ±32 (0x4120a2), dalej
  NfEvent::Process (lokalnie).
- **AfVehicle::ProcessEvent** (tablica 0x1001fad4 / 0x1001fa6c): INIT_REQ (0x1001e718 — stan dla nowego klienta przez
  0x10057af0: SET_TEAM 0x90, 0x37, HEALTH_SET 0x84…), STATE_REQ, TURN / PITCH / THRUST / BANK SET (u32 `+0x11` ×
  stała → `+0x450` / `+0x448` / `+0x440`,`+0x444` / `+0x44c`), SETPOS / SETAXISROT / SETMATRIXROT / SETQUATROT / SETROOM,
  REFRESH_LOCAL / REMOTE / SERVER → krok symulacji 0x1001b9be; w kroku brak okresowej wysyłki położenia / obrotu
  (wysyłane tylko zdarzenia efektów PYRO 0xa0 / 0xa2 / 0xb5 i APPLYDAMAGE 0x7d) [kod].
- ~~**Wniosek**: oryginał nie strumieniuje położenia…~~ — poprawione w części 2: stan samolotu idzie zdarzeniem
  klasy 0x1000000 (92 B) wg odchyłki od przewidywania, nie co klatkę.

## Etap 196 — klient oryginału pod Wine naprawiony; nagranie rozgrywki (część 2) [pomiar + kod]

- **Przyczyna gubienia komunikatów (Etapy 194–196)** [kod + pomiar winsock]: klient używa JEDNEGO obiektu NfClient do
  listy serwerów i do gry. Przy dołączaniu 0x100564f0 → 0x100563e0 tworzy nowe gniazdo (`+0x24`), nowe bufory
  (`+0x30/+0x34/+0x38`) i NOWY wątek odbioru (CreateThread 0x100564bc → 0x10056890), nie zatrzymując starego (stop z
  czekaniem na wątek jest tylko w 0x100567d9…0x10056814). Stary wątek śpi w recvfrom na gnieździe listy. Wątek odbioru
  czyta gniazdo `[obj+0x24]` i bufor `[obj+0x30]` w każdym obiegu (0x100568a7…0x100568c7), więc gdy coś przyjdzie na
  gniazdo listy, stary wątek budzi się i od następnego obiegu czyta NOWE gniazdo do WSPÓLNEGO bufora. Ślad winsock:
  wątek 0194 (start na 0x114) po dołączeniu odbiera z 0x154 razem z wątkiem 01c0 (`work/pomiary/etap196/winsock_dwa_watki.txt`).
  Skutek: dwa wątki nadpisują sobie bufor → podwójne Verified, zgubione komunikaty pewne, zatrzymana kolejka 0x10056b90.
- **Co budziło stary wątek:** serwer narzędzia wysyłał Ping co 1 s także do adresu, który przysłał tylko QUERY z listy
  serwerów (port gniazda listy). To nie błąd Wine [kod: mechanizm dwóch wątków gry opisany wyżej nie zależy od Wine].
- **Poprawka narzędzia:** oa_test_mcp 0.4.5 — Ping tylko do połączeń po Connect 0x20000001 (test 8/8, stara binarka
  oblewa nowy punkt). **Port:** serwer `net_udp.gd` pinguje tylko połączenia po Challenge — zachowanie bez zmian,
  poprawiony komentarz (dawna hipoteza „Ping obok komunikatu pewnego” była błędna).
- **Wynik:** pełne dołączenie klienta oryginału pod Wine: 138 typów, PLAYER_REQ/CREATE, MISSION_SET, plik poziomu,
  ekran ustawień gracza, „Graj!” → widz w poziomie. Logi: `work/pomiary/etap196/` (`rozgrywka_dek.txt`).
- **Po „Graj!” klient wysyła** [pomiar]: PLAYER_TYPE_CHANGE 0x12 (typ), 0x15 (0x0d), **0x17 = prośba o pojawienie**
  (NfPlayer::Spawn 0x1005a340: do `gracz<<24`, 41 B: `+0x11` u32 numer pozycji startowej z sscanf albo −1, `+0x15`
  coord3d, `+0x21` u32, `+0x25` f32 kąt), czat „… dołączył do gry.” Klawisz strzału tylko pokazuje komunikat — gracz
  czeka na odpowiedź serwera.
- **Serwer na 0x17** [kod, NfPlayer::ProcessEvent 0x10058636…0x100588c1, tylko serwer — 0x1005c0d0]: niszczy
  poprzedni aktor (0x32 / 0x1a / 0x33), wylicza pozycję: numer ≠ −1 → pozycja startowa świata (vtable+0x1c), inaczej
  coord3d `+0x15`, pokój `+0x21`, macierz z kąta `+0x25`; wysyła do właściciela (0x10057af0) **0x18** (77 B): `+0x11`
  coord3d, `+0x1d` CcMatrixRot 11 × f32 (9 elementów + 1.0, 1.0), `+0x49` u32 `CcRoom::GetRoomId` (`+0x48` pokoju; Cc
  0x10011580 / GetRoomById 0x10011810).
- **Klient na 0x18** [kod 0x100588df… + pomiar]: tworzy pojazd (0x100284c0, log „Spawning player …”) i wysyła:
  CREATETYPEINSTANCE 0x89 (id typu z SETID + uid: samolot `gracz<<24|1`, broń `|2`), WEAPON_ADDSLOTPOS 0xd8 ×2,
  SETOWNER 0xd7, SETAMMO 0xdc (250), SETTECHLEVEL 0xda, SETPOS 0x6d / SETMATRIXROT 0x70 / SETROOM 0x72 (tylko sieć,
  0x10057ac0), 0x37 (kamuflaż „GreenBlue”), 0x38 ×3 (naklejki), **wysyłka pliku naklejki do serwera 0x20000005**
  (`user\save\stickers\Airfix.tga`; bez odpowiedzi klient czeka 5 s), SETPRIMARYACTOR 0x19, SET_TEAM 0x90 (13 =
  gracz + 10), ACTOR_ACTIVATE 0x31, SPAWNED 0x92 do 0xfe (uid). Pomiar: 0x18 z narzędzia (pokój 0) → samolot w grze.
- **Stan samolotu w locie** [kod + pomiar]: zdarzenie klasy **0x1000000** (92 B, niepewne, konstruktor 0x10019ed0,
  pole pojazdu `+0x4c4`): `+0x14` u32 numer (0x10028960 odrzuca starsze), `+0x18` coord3d, `+0x24` kwaternion,
  `+0x34` / `+0x40` 2 × coord3d (prędkość, prędkość kątowa), `+0x4c` id pokoju, `+0x50/+0x54/+0x58` sterowanie
  (`+0x444` / `+0x44c` / `+0x448`). Wysyła AfVehicle na STATE_REQ (0x2; 0x1001e99b…0x1001ec02) tylko gdy przewidywanie
  odbiega: |Δx|,|Δy|,|Δz| > 4.0 (0x1007dc40), zmiana sterowania, |Δv| lub |Δω| > 0.25 × `+0x3fc`; wysyłka 0x10057ac0
  (sieć) + 0x10057b30 (rozgłoszenie). Odbiór (0x1001f7c7) kopiuje pola i rozsyła dalej. Pomiar: przy stałym locie co
  ≈3,59 s. ~~Źródło okresowego STATE_REQ [do sprawdzenia].~~ Źródło: NfMain co 133 ms do aktorów z flagą +0x64 (niżej, Etap 208) [kod]. Klasa 0x1000001 (32 B) — drugie zdarzenie pojazdu ~~[do sprawdzenia]~~ → Etap 240: samo sterowanie, AfVehicle go nie wysyła (niżej).
- **Port** [uproszczenie]: własne SPAWNED / 0x77 co 50 ms zostają do następnego etapu (podmiana na 0x17 / 0x18 /
  0x89… / 0x1000000 / 0x20000005).


## Etap 197 — zdarzenia rozgrywki portu w formatach oryginału [kod + pomiar]

- **Id pokoju** [kod + pomiar]: `CcRoom::GetRoomId` = `+0x48` z licznika świata `+0x8c` przy tworzeniu pokoju (Cc
  0x10011323; świat ma 0, licznik startuje od 1 — 0x100115d3). Kolejność pokoi = kolejność w CCF, jak lista pokoi portu
  (`converted/collision/<świat>.json`, `OaAircraft.world_room_index`): id = indeks + 1. Pomiar: 0x18 z pokojem 3
  (df_7: gablegarden 1, sisters_room 2, bathroom 3) → samolot klienta oryginału na podłodze łazienki; pokój 0 = świat.
- **Strzał** [pomiar]: klawisz strzału (P w `user.ini` kopii) → `0xb9 EVENT_PRIMARY_ATTACK` od pojazdu do niego samego,
  u32 1 przy naciśnięciu i 0 przy puszczeniu; wystrzały odtwarza każdy komputer (pocisków przez sieć brak).
- **Plik naklejki** 0x20000005 (0x8c B: `+4` id klienta, `+9` ścieżka): serwer z plikiem odpowiada 0x30000007 (u32 id
  klienta — 0x1005b4cd), bez pliku zakłada pobieranie i prosi 0x30000008 (0x8c B) [kod]. Narzędzie odpowiedziało
  0x30000007 — klient nie czekał 5 s (pomiar).
- **Obrażenia** [kod]: APPLYDAMAGE 0x7d (`+0x11` f32 obrażenia, ×2 dla AI `+0x208`; `+0x15` u32 sprawca → `+0x47c`)
  obsługuje tylko serwer (0x10028a30 → NfMain `+0x64c` → 0x1005c0d0); zdrowie `+0x98` −= obrażenia, 0x84 HEALTH_SET
  (f32 zdrowie) do właściciela (0x10057af0), przy ≤ 0 zniszczenie (0x10026250) i wybuch 0xe3 lokalnie (0x1001ef2f…).
- **STATE_REQ** [kod]: NfEngine co klatkę dodaje czas do `+0x130`; przy ≥ `+0x128` = 0x85 ms (0x1003f900) wysyła 0x2
  do aktorów z `+0x64` (0x10041f10…0x10041f97) i odejmuje okres — sprawdzenie odchyłki stanu co 133 ms.
  Próg pędu 0.25 × `+0x3fc` = 0.25 × masa (FLIGHT_MODEL.md).
- **Port** (`net_game.gd`, `dogfight.gd`, `mission_game.gd`, `weapons.gd`):
  - pojawienie: klient wysyła 0x17 (numer 0 — poprawka Etapu 200; wcześniej −1), serwer odpowiada 0x18 z losowej wolnej pozycji startowej
    (`_start_pos`), id pokoju jak wyżej; właściciel wysyła sekwencję tworzenia jak klient oryginału (0x89 samolot /
    WpMGun, 0xd8 ×2, 0xd7, 0xdc, 0xda, 0x6d, 0x70, 0x72, 0x37, 0x19, 0x90, 0x31, 0x92); serwer sam pojawia się lokalnie
    i rozsyła tę samą sekwencję; nowemu graczowi — sekwencje istniejących samolotów (po przyjęciu i na INIT_REQ do 0xfe)
    [projekt własny w miejscu odpowiedzi INIT_REQ aktorów];
  - baza typów u klienta portu: EVENT_TYPE_REQID dla typów samolotów i WpMGun przy dołączaniu (identyfikatory serwera);
  - stan: 0x1000000 (92 B) co 133 ms przy odchyłce (|Δpoz| > 4, zmiana sterów, |Δpęd| / |ΔL| > 0.25·m); kukły
    symulują lot same (fizyka `OaAircraft`, stery ze stanu, bez paliwa i AI); układ: odbicie z, macierz CcMatrixRot =
    wiersze macierzy wierszowej, kwaternion (w, x, y, z), moment pędu jako pseudowektor (−S·L), bryła portu obrócona o π;
  - rozszerzenie: `OaAircraft.get/set_momentum`, `get/set_ang_momentum` (pęd `+0x294`, moment `+0x2a0`);
  - strzał: 0xb9 / 0xba przy zmianie przycisku; kukły strzelają same (`try_fire`); zdarzenie 0x3f portu usunięte;
  - obrażenia: serwer liczy trafienia kukieł i wysyła 0x84 właścicielowi; u klienta kukły obrażeń nie biorą,
    własny samolot pomija trafienia cudzych pocisków (decyduje serwer), zderzenia liczy właściciel [uproszczenie];
  - plik naklejki od klienta oryginału → 0x30000007 [uproszczenie: port nie przechowuje naklejek];
  - zostaje projektem własnym: 0x93 zestrzelenie, 0x1d wynik, 0x1b wyjście, 0x9 ustawienia serwera.
- **Testy**: `tests/net_udp_test.gd`, `tests/net_event_test.gd` 0 błędów; dwie instancje (`work/pomiary/etap197/
  test_sieci.sh`): 0x17 / 0x18, sekwencja tworzenia, stan, 0xb9, 0x84 (36–104 na przebieg), zestrzelenia i wynik po obu
  stronach (1–3 na przebieg — liczba zależy od miejsca, w którym kukła osiada na podłodze; strzelec testu celuje
  poziomo); pojedynek z botami bez zmian. Diagnostyka `OA_DMG` (obrażenia kukieł, położenia kukieł co 1 s).
- **Narzędzie** oa_test_mcp 0.4.6: `port_uruchom` / `port_zakoncz` — port na komputerze z grą (serwer portu dla klienta
  oryginału w Wine; powłoka urządzenia nie ma sieci hosta). Test klienta oryginału na serwerze portu — po restarcie
  aplikacji Claude.
- [✅ Etapy 199–205 — przegląd R88: 0x93 tylko lokalnie, 0xba → 0xdf dla broni ciągłej, INIT_REQ z odpowiedziami obiektów]: format 0x93 / wyniku oryginału, broń dodatkowa 0xba (wybór broni), odpowiedź oryginału na INIT_REQ.

## Etap 198 — klient oryginału na serwerze portu (część 1) [pomiar]

- **Uruchomienie portu na komputerze z grą** (oa_test_mcp `port_uruchom`): klient oryginału w Wine widzi serwer portu
  na liście („OAport (v1.10)”, Online, UDP, tryb Dogfight, A_Clean_Fight, gracze 1 / 8) i łączy się (dziennik portu:
  „połączenie 2 z 192.168.1.100”) [pomiar].
- **Przerwane:** przy podmianie binarki narzędzia serwer MCP uruchomił się ponownie i stracił numer procesu portu —
  pierwszy proces portu został w tle z zajętym portem 19400; kolejne uruchomienia nie mogły otworzyć portu (brak wiersza
  „sieć: serwer na porcie”), a klient łączył się z osieroconym procesem, który już nie przetwarzał gry. Dalszy przebieg
  dołączenia — do powtórzenia po zatrzymaniu sieroty.
- **Narzędzie:** 0.4.7 — wyniki `port_uruchom` / `port_zakoncz` jako tekst (0.4.6 zwracało obiekt — błąd protokołu);
  0.4.8 — znacznik `--oa-port-mcp` w procesach portu i `port_zakoncz akcja=sieroty` (zatrzymuje procesy portu
  uruchomione przez narzędzie, także przez poprzedni proces serwera; wyszukiwanie po /proc, nie `pkill -f`). Wymaga
  restartu aplikacji Claude. Wniosek: binarki narzędzia nie podmieniać w trakcie testu z portem.
- **Port:** `OA_LOG_FILE` — dziennik misji dopisywany na bieżąco (stdout Godota do pliku jest buforowany) [diagnostyka];
  adres w NetServerInfo — najpierw sieci 192.168.* / 10.* (lista oryginału pokazywała most Dockera 172.18.0.1)
  [projekt własny].
- **Test dwóch instancji** (`work/pomiary/etap197/test_sieci.sh`) — zestrzelenia zależą od pozycji startowej kukły: przy
  pozycji w sisters_room (34.8, 13.1, −11.8) strzelec testu (1.2 j. za kukłą) stoi za ścianą i nie trafia, przy
  (17.3, 13.1, 4.4) — zestrzelenie [pomiar]; ścieżka zdarzeń (0x17 / 0x18 / 0x89… / 0x84) działa w każdym przebiegu.

## Etap 199 — klient oryginału gra na serwerze portu [pomiar]

- **Przebieg** (port uruchomiony `port_uruchom` na komputerze z grą, klient oryginału w Wine, dzienniki
  `work/pomiary/etap199/`): lista serwerów → dołączenie → baza typów (138 × REQID) → TYPE_SET / NAME_SET / 0x15 /
  PLAYER_REQ → przyjęcie → MISSION_REQ → plik poziomu `A_Clean_Fight.level` z serwera portu (3514 B) → ustawienia gracza
  → „Graj!” → INIT_REQ → 0x17 → 0x18 z portu → samolot klienta w łazience / pokoju siostry; port tworzy kukłę z sekwencji
  klienta (0x89 AcHurricane, broń, 0x6d / 0x70 / 0x72, 0x37, 0x38 ×3, 0x19, 0x90, 0x31, 0x92) i dostaje stan 0x1000000;
  klient widzi samolot portu na radarze (czerwony punkt); strzał klienta 0xb9 dochodzi do portu; połączenie trwa.
- **Błąd 1 (poprawiony):** port wysyłał sekwencje tworzenia istniejących samolotów zaraz po przyjęciu, gdy klient nie
  miał jeszcze poziomu — klient padał w konstruktorze NfActor (page fault 0x10026086: świat z 0x100477b0 pusty) [pomiar +
  kod]. Teraz zdarzenia aktorów (tworzenie, stan, strzał) idą tylko do klientów po INIT_REQ (0x1 → 0xfe) — `ready_conns`;
  klient portu wysyła INIT_REQ po przyjęciu jak klient oryginału po wczytaniu poziomu.
- **Błąd 2 (poprawiony):** po pojawieniu obie strony zrywały połączenie po 10 s (Timeout). Serwer portu pingował tylko
  przy bezczynności (brak wysyłki od 1 s), a wysyłając stan swojego samolotu przestawał; klient oryginału stojący na ziemi
  nic nie wysyła (stan tylko przy odchyłce) [pomiar, surowe datagramy]. Teraz Ping co 1 s niezależnie od innej wysyłki,
  jak serwer oryginału (Etap 190) — `OaNetUdp.Server.ping_idle`, pole `last_ping`.
- **Diagnostyka portu:** `OA_NET_RAW=<plik>` — surowe datagramy serwera (> / <) z czasem w ms, zapisywane na bieżąco.
- **Nie sprawdzone:** obrażenia klienta oryginału od serwera portu (0x84) — strzelec testu (`OA_NET_TEST_SHOOT`, 1.2 j.
  za kukłą) nie trafił (zdrowie kukły 75 = zdrowie Hurricane'a, brak trafień w dzienniku); zestrzelenie i wynik
  (0x93 / 0x1d portu — projekt własny) wobec klienta oryginału [✅ Etap 200 — 0x93 nie idzie siecią; przegląd R88].
- Test dwóch instancji portu po zmianach: zestrzelenia i wynik po obu stronach, 0 błędów; `net_udp_test` 0 błędów.

## Etap 200 — zestrzelenia z klientem oryginału, port jako klient serwera oryginału [pomiar + kod]

- **Zniszczenie po stronie serwera** [kod, AfVehicle 0x10020840 — tylko serwer (0x10028a30), wywoływane z vtable +0xdc
  po zdrowiu ≤ 0 (0x1001ededf…0x1001ef44, najpierw 0x84 do właściciela)]: ofiara = gracz z uid pojazdu (`+0x10` &
  0xff000000), sprawca = `+0x47c` & 0xff000000. Gra wieloosobowa: 0x1c {+1 / −1 przy samobójstwie} do sprawcy (pomijane,
  gdy sprawca lub ofiara to 0xfe), 0x1e do sprawcy (gdy nie 0xfe i nie ofiara), 0x23 do ofiary (gdy nie 0xfe) — każde
  lokalnie (0x10057910) i siecią (0x10057b30 → 0x1005aae0 przez obiekt sieci świata `+0x64c`). 0x93 {uid} i komunikat
  0x8 idą tylko lokalnie (0x10057910 — rozdział wg celu, bez sieci).
- **Port:** sieć niesie tylko 0x1c / 0x1e / 0x23 (`net_game.announce_death`); 0x93 i 0x8 każda maszyna robi u siebie.
  Wysłanie 0x93 dla usuniętego już aktora wywracało klienta oryginału (0x10017af0 czyta `[NULL+0x84]`) — dowód bisekcją
  na `siec_serwer` [pomiar]. Zniszczenie własnego samolotu: 0x33 {1} do pojazdu + DELUID 0x0 {uid} dla samolotu i broni
  (nadawca = uid, cel 0xfd), jak klient oryginału po 0x84 ≤ 0 [pomiar]; odbiorca traktuje DELUID jako wrak kukły.
  Nowy gracz dostaje 0x1d {zestrzelenia, śmierci} każdego gracza (NfPlayer 0x1005915a).
- **Klient oryginału na serwerze portu** (Wine, `OA_NET_TEST_KILL`, dziennik `work/pomiary/etap200/wine_klient_port_serwer*.log`):
  serwer portu zabija klienta przez 0x84 — klient pokazuje wrak, wysyła 0x89 (efekt), 0x33, 2 × DELUID, po 5 s DELUID
  efektu, bez awarii; po wciśnięciu strzału pojawia się ponownie (0x17 → 0x18) i ginie drugi raz; port liczy wynik
  (Gracz 2/0, precell 0/2) i wysyła klientowi 0x1c / 0x1e / 0x23 / 0x1d [pomiar]. Czy liczniki klienta oryginału
  (NfPlayer +0x38 / +0x50) się zgadzają — nie odczytano z pamięci ~~[do sprawdzenia]~~ (→ Etap 243: odczytane).
- **Napisy w zdarzeniach** [pomiar]: klient oryginału wysłał 0x8 „precell przy[\xe5czy[ si\xe4 do gry.” — kodowanie to
  tablica znaków czcionek gry (ł = 0x5b, ą = 0xe5, ę = 0xe4; ta sama co `mission_game.PL_TABLE`, docs/FILE_FORMATS.md),
  nie Windows-1250. Wcześniejsza zmiana z tego etapu (CP1250) była błędnym wnioskiem i została cofnięta:
  `OaNetEvent.encode_game` / `decode_game`, `OaNetEvent.polish` z języka gry.
- **Port jako klient serwera oryginału** (serwer oryginału w Wine, port `port_uruchom --net-join=127.0.0.1:19400`,
  dzienniki `port_klient_serwer_oryg_*.log`):
  - **Błąd 1 (poprawiony):** port prosił o pojawienie 0x17 z numerem −1 i zerowym coord3d — serwer oryginału przy −1
    bierze coord3d / pokój z prośby, więc odpowiadał 0x18 z (0, 0, 0) i pokojem 0, a samolot portu spadał poza poziomem
    [pomiar]. NfPlayer::Spawn (0x1005a340) [kod]: bez nazwanego punktu startowego numer zostaje 0 z wyzerowanego
    zdarzenia, nadawca 0; klient oryginału wysyła tak samo (2 pomiary, `+0x21` = 0x01000000). Port wysyła teraz to samo
    → 0x18 z pozycją startową świata (łazienka / pokój siostry).
  - **Błąd 2 (poprawiony):** serwer oryginału tworzy klientom samoloty skryptu poziomu (A_Clean_Fight: AcBf109
    fe000019, AcMustang fe000011 — boty z AI, z bronią, 0x90 drużyna, 0x37 „Textures” od 0, stan 0x1000000 w locie) oraz
    obiekty poziomu (0x89 typów spoza Ac/Au, uid fe000001…) [pomiar]. Port traktował każde 0x89 z samolotem jako
    gracza `uid >> 24` (gracz „254”, drugi bot zastępował pierwszego) i dodatkowo uruchamiał te same samoloty u siebie ze
    skryptu (boty podwójne). Teraz: 0x89 samolotu z uid 0xfe… → kukła bez gracza (`dogfight.net_create_server_puppet`,
    df_player −1 — jej zniszczenie nie liczy się do zestrzeleń, 0x10020902…); lokalne samoloty skryptu klient chowa
    (`net_game._hide_local_server_aircraft`). Obiekty poziomu (drzwi, przełączniki itd.) port nadal ma z własnego
    wczytania, bez synchronizacji [uproszczenie].
  - Wynik: port w poziomie serwera oryginału, boty serwera latają u portu (stan 0x1000000), serwer zadaje portowi
    obrażenia (39 × 0x84 w 2 min, zdrowie 100 → 48), zniszczenie po 0x84 ≤ 0, ponowne pojawienie; host oryginału widzi
    samolot portu [pomiar].
  - Zniszczenie samolotu portu przez bota serwera oryginału: serwer nie przysłał 0x1c / 0x23 (wg 0x10020840 powinien
    wysłać 0x23 do ofiary), klient oryginału też ich nie wysyła po 0x84 — możliwe, że vtable +0xdc samolotu (moduł
    samolotów) zastępuje AfVehicle 0x10020840 [✅ Etap 201 — kod; przegląd R88].
- **Serwer portu — samoloty bez gracza** [projekt własny w formacie oryginału]: samoloty skryptu poziomu dostają uid
  0xfe000100… (numeracja własna — oryginał bierze licznik świata), sekwencja tworzenia jak boty serwera oryginału
  (0x89 samolot + broń, 0xd8 / 0xd7 / 0xdc / 0xda, 0x6d / 0x70 / 0x72, 0x90, 0x37 „Textures”), stan 0x1000000 tymi samymi
  regułami co własny samolot (`_sent_by` na pojazd), po zniszczeniu DELUID samolotu i broni. Klient oryginału przyjął
  2 boty, 508 stanów i DELUID rozbitego Model9 bez awarii [pomiar].
- **Broń dodatkowa:** 0xba {1/0} port wysyła i odbiera (zmiana przycisku); w pojedynku samolot ma na starcie tylko
  karabiny — broń dodatkowa pochodzi ze znajdźki, której tworzenie u serwera i przekazanie właścicielowi nie jest jeszcze
  zsynchronizowane ~~[do sprawdzenia, Etap 201]~~ (Etap 234: zrobione w Etapie 201 — znajdźki tylko u serwera, OnPickedUp
  jako zdarzenia do właściciela, broń ogłaszana przez właściciela).
- **Diagnostyka:** `OA_NET_RAW` zapisuje też datagramy klienta (`OaNetUdp.Client`).
- Testy: dwie instancje portu (`work/pomiary/etap197/test_sieci.sh`) — zestrzelenia co ~3 s, limit 10 → komunikat 153 po
  obu stronach, boty serwera u klienta jako kukły, 0 błędów; `net_event_test` 0 błędów.

## Etap 201 — znajdźki, broń dodatkowa i pociski w sieci; zestrzelenie przez bota [kod + pomiar]

- **Zniszczenie pojazdu** [kod]: vtable AirCraft (0x1000d4d0, konstruktor 0x10001ec0) w slocie +0xdc ma przejście do
  `AfVehicle::Destroy` (0x10020840) — moduł samolotów jej nie zastępuje. Destroy woła serwer: w APPLYDAMAGE (0x7d,
  0x1001edc2), gdy zdrowie było już ≤ 0 przed kolejnym trafieniem (najpierw 0x84), i w obsłudze 0x33 {1} (0x1001e5e5).
  Broadcast (0x1005aae0) wysyła do wszystkich graczy poza graczem serwera i nadawcą zdarzenia. Mimo to serwer oryginału
  nie przysłał 0x23 po 0x33 portu (format 0x33 portu = klienta oryginału, pomiar) — przyczyna dalej — ✅ Etap 202: zniszczenie liczy serwer, 0x23 do ofiary nie idzie (przegląd R88).
- **Znajdźki** [kod Pickups.type / AfPickup + pomiar]: tworzy i obsługuje tylko serwer. Klient dostaje 0x89 Pu…
  (uid 0xfe…), 0x6d, 0x72, 0x6e (prędkość) i 0x87 przy spoczynku; zabranie = 0x3c do znajdźki dla wszystkich.
  OnPickedUp wysyła do pojazdu gracza (SendToServer — u serwera lokalnie): broń 0x42 {rodzaj **bez „Wp”**, np. „Rocket”;
  odbiorca robi `sprintf("Wp%s")`, 0x1001b86c}, gdy jej brak, inaczej 0xdd {porcja} do broni; gwiazdy / krzyże 0xdb {f32};
  paliwo 0x7f {f32}. Pojazd u serwera rozsyła 0x42 (0x1001b89f); broń tworzy tylko właściciel (0x10020ff0) i ogłasza ją:
  0x89 broni, 0xd8 ×2, 0xd7, 0xdc, 0xda — pomiar: klient oryginału po 0x42 „Rocket” z portu wysłał 0x89 WpRocket,
  zaczepy, właściciela, amunicję 30 i pokazał rakiety na skrzydłach i licznik broni pobocznej.
- **Pociski broni dodatkowej** [pomiar, klient oryginału strzela rakietami]: właściciel tworzy aktor pocisku 0x89
  {„Wp<broń>AmmoTech<poziom>”, uid gracz|n} do 0xfd i wysyła 0xe2 do pocisku {coord3d położenie, coord3d prędkość, u32 id
  pokoju, u32 uid pojazdu strzelca, u32 0}; przy rakietach 0xba nie wysłał.
- **Port** (net_game.gd, mission_game.gd, weapons.gd, dogfight.gd):
  - serwer: znajdźki z uid 0xfe…, rozsyłane jak w oryginale (także nowemu graczowi), 0x87 po spoczynku, 0x3c przy
    zabraniu; kukły graczy sieciowych zabierają znajdźki (`_pickers`), a ich OnPickedUp to zdarzenia do właściciela
    (`remote_pickup`: 0x42 / 0xdd / 0xdb / 0x7f; naprawa — zdrowie u serwera i 0x84);
  - klient: lokalnych znajdźek nie zabiera i nie trzyma (chowa), znajdźki serwera z 0x89 / 0x6d / 0x72 / 0x6e / 0x87,
    usuwa po 0x3c / DELUID; 0x42 → broń + ogłoszenie (`announce_weapon`), 0xdd / 0xdb / 0x7f u siebie;
  - bronie kukieł z 0x89 Wp… / 0xd7 / 0xdc; pociski broni dodatkowej własnego samolotu — 0x89 + 0xe2
    (`announce_projectile`), odbiorca tworzy ten sam pocisk (`weapons.remote_spawn`), obrażenia liczy serwer;
  - 0xba tylko dla broni ciągłych (Teslacoil, ParticleBeam) [uproszczenie: gra wysyła 0xb9 / 0xba do broni przy
    zmianie kontrolek 5 / 6 (AirCraft 0x1000c54c…0x1000c5cb) niezależnie od rodzaju broni; odbiór w broniach
    nieciągłych nieodczytany]; port jako klient prosi o id typów znajdźek
    i pocisków (REQID).
- **Testy** [pomiar]:
  - dwie instancje portu (`work/pomiary/etap201/test_znajdzki.sh`, `OA_NET_TEST_PICKUP` / `OA_NET_TEST_FIRE2`):
    0x42 → broń, 0xdd, 0xdb, 0x3c, 8 strzałów → 8 × 0xe2 u serwera;
  - klient oryginału na serwerze portu: widzi znajdźki portu, zabiera je, poziom techniki rośnie (0xdb), dostaje rakiety
    (0x42), strzela nimi — port tworzy pociski z 0xe2; bez awarii;
  - port na serwerze oryginału: 29 znajdźek serwera (PuRocket, PuStar10, PuRepairs…), broń portu (`OA_NET_TEST_GIVE`)
    i 12 pocisków 0x89 + 0xe2 przyjęte przez serwer oryginału bez awarii;
  - regresja `test_sieci.sh`: limit 10 po obu stronach, 0 błędów.

## Etap 202 — kto liczy zniszczenia; koniec gry; obiekty poziomu serwera [pomiar + kod]

- **Pomiar w pamięci serwera oryginału** (Wine; NfMain 0x1c1328 → `+0x64c` NfServer 0x186ce50: `+0x9` serwer,
  `+0xc` lista graczy, `+0x10` gracz serwera; NfPlayer: vtable 0x1007d0f4, `+0x2c` numer, `+0x38` zestrzelenia,
  `+0x50` śmierci, `+0xc4` następny): port (gracz 2) zniszczony 6 razy, wysyłając 0x33 + DELUID **oraz** 0x1c / 0x23 —
  śmierci gracza 2 w serwerze = 11 (podwójnie). Po zmianie portu (tylko 0x33 + DELUID, jak klient oryginału):
  1 zniszczenie → śmierci = 1.
- Wniosek [pomiar + kod]: zniszczenie pojazdu klienta liczy serwer — Destroy (0x10020840) po 0x33 {1} (0x1001e5e5)
  albo przy obrażeniach, gdy zdrowie już ≤ 0 (0x1001ededf), sprawca z `+0x47c`. Zdarzenia 0x1c / 0x1e / 0x23 serwer
  stosuje u siebie i rozsyła, ale ofiara 0x23 od serwera nie dostała (w żadnym z pomiarów Etapów 200–202).
- **Port:**
  - klient: własne zniszczenie → tylko 0x33 + DELUID; śmierć (i sprawcę, jeśli znany) liczy u siebie bez sieci;
  - serwer: kukła przy zdrowiu ≤ 0 dostaje tylko 0x84; zniszczenie liczy po 0x33 od właściciela albo przy kolejnym
    trafieniu (`dogfight.net_server_death`, sprawca = ostatnie obrażenia `last_hit_by`), zdarzenia wyniku do wszystkich
    poza połączeniem ofiary; 0x1c / 0x1e / 0x23 od klientów pomija [projekt własny — oryginał je stosuje, stąd podwójne
    liczenie z wcześniejszym portem].
- **Koniec gry** [kod Dogfight.mode 0x10002186…0x10002220]: przy limicie zestrzeleń serwer tworzy komunikat 0x8
  (tekst 153) do 0xfe, przetwarza go u siebie i rozsyła (Broadcast), ustawia `+0x568` i UpdateInfo. Port: serwer
  rozsyła komunikat końca, klient kończy grę po tym komunikacie [projekt własny — klient sam limitu już nie zna, bo
  zestrzeleń sprawcy jako ofiara nie dostaje].
- **Obiekty poziomu serwera** [pomiar, A_Clean_Fight]: serwer oryginału tworzy klientom obiekty interaktywne jako
  aktory 0x89 Ia… (uid 0xfe…): IaBathtub `bathtub_3`, IaDoor `door_bathroom_sistersroom` (oba z jednym stanem
  0x1000000 — 23 B i 19 B), IaLightSwitch `switch_bathroom` / `switch_sistersroom`, IaBreakable `$unique0…4`; każdy
  dostaje nazwę 0x73 EVENT_SETNAME, przełączniki i szyby 0xbc EVENT_IA_SETCLOSED (bez danych). Nazwy zdarzeń stanu
  z tablicy kodów: 0xbd IA_OPEN, 0xbe IA_CLOSE, 0xc0 IA_LOCK, 0xc1 IA_KEY. Do numerów typów serwera: identyfikator =
  pozycja w bazie typów klienta oryginału (138 nazw, `work/pomiary/etap202/dekoder_ia.py`) [pomiar]. Zmian stanu nie
  udało się wywołać (strzał portu jako klienta — test `OA_NET_TEST_AIM` — nie trafił; serwer symuluje pociski z kukły)
  — synchronizacja obiektów poziomu w następnym bloku, z pomiarem strzału gracza serwera w Wine (autopilot narzędzia).
- Port jako klient prosi też o id typów Ia… (REQID).
- Testy: regresja `test_sieci.sh` (limit 10, komunikat końca u klienta z sieci), `test_znajdzki.sh`, 0 błędów.

## Etap 203 — obiekty poziomu w sieci [pomiar + kod]

- **Pomiar zmian stanu na serwerze oryginału — nieudany.** Autopilot narzędzia (`lot_autopilot`, tryb trasy
  z antykolizją `df_7`) nie utrzymał lotu w łazience przy małej prędkości. Zapis położenia gracza serwera w pamięci
  (`+0x194` / `+0x1a4` / `+0x278`) przenosi samolot, ale macierz `+0x1b0` nie obraca go (orientacja z bryły). Strzał
  w ścianę obok drzwi stanu nie zmienił. Gracz serwera to obiekt z wytrzymałością `+0x98` w skali typu (Hurricane 75 —
  HUD pokazuje procent); narzędzie bez adresu wybrało bota. Zapisy: `work/pomiary/etap203/e203_*.csv`.
- **Port** (projekt w formacie oryginału — zdarzenia z tablicy kodów, kształt tworzenia z pomiaru Etapu 202):
  - serwer: obiekty interaktywne z nazwą jako aktory 0xfe… (`net_game._server_ia_scan`): 0x89 {typ oryginału —
    IaLightswitch portu → IaLightSwitch, IaWindow → IaBreakable…}, 0x73 nazwa, 0xbc dla przełączników i szyb, 0xbd
    gdy otwarte; także nowemu graczowi. Zmiana stanu (`mission_game._set_door`) → 0xbd / 0xbe do wszystkich;
  - klient: 0x89 Ia… + 0x73 → obiekt lokalny po nazwie; 0xbd / 0xbe → `_set_door`; strzały u klienta nie zmieniają
    stanu obiektów (`interactive_hit` tylko u serwera) [kod: ProjectileCollision obiektów działa u serwera];
  - port jako klient serwera oryginału mapuje jego obiekty po tych samych nazwach (`switch_bathroom`…).
- **Test z klientem oryginału** (Wine, port serwerem, `OA_NET_TEST_IA` przełącza drzwi i przełącznik co 5 s): klient
  tworzy z 0x89 obiekty portu — w pamięci klienta aktor przełącznika z uid 0xfe000102 w `+0x10` (vtable 0x1007d73c)
  [pomiar] — i przyjmuje 0xbd / 0xbe przez 3 minuty bez awarii. Czy klient zmienia przy tym obraz (drzwi, światło)
  — nie sprawdzone (kamera klienta nie dała się skierować na drzwi) ~~[do sprawdzenia]~~ (Etap 234: sprawdzone
  w Etapie 204 — klient oryginału gasi / zapala światło i otwiera drzwi według 0xbd / 0xbe portu, zrzuty).
- Dwie instancje portu (`test_znajdzki.sh` z `OA_NET_TEST_IA`): klient mapuje drzwi, 2 przełączniki i wannę po nazwie
  i odtwarza zmiany stanu serwera. Regresja `test_sieci.sh`: 0 błędów.
- Diagnostyka: `OA_IA_LIST` — obiekty interaktywne poziomu z położeniem w układzie gry.

## Etap 204 — przełącznik światła z kodu; skutek u klienta oryginału [kod + pomiar]

- **Klient oryginału na serwerze portu** (Wine, `OA_NET_TEST_IA`, zrzuty `work/pomiary/etap204/zrzut_*091534…091544.png`):
  po 0xbd / 0xbe przełącznika łazienki światło u klienta oryginału gaśnie i zapala się co 5 s (łazienka jasna ↔ ciemna),
  drzwi łazienka → pokój siostry otwierają się i zamykają [pomiar]. Synchronizacja z Etapu 203 działa w obie strony.
- **IaLightswitch z kodu** (AfEngine, vtable 0x1007d708, ProcessEvent 0x10013220):
  - trafienie (0x10013a20): tylko serwer, przerwa ≥ 1000 ms (`+0x3d8`), światło przełącznika (`+0x3cc`, flaga `+0x4c`)
    wyłączone → 0xbd do przełącznika, włączone → 0xbe; Broadcast pewny + przetworzenie lokalne; potem to samo zdarzenie
    z uid do skryptów (0xfe, lokalnie);
  - 0xbd / 0xbb → włącza światło (zamiana węzłów), 0xbe / 0xbc → wyłącza; obsługa rozsyła otrzymane zdarzenie dalej
    (Broadcast działa tylko u serwera);
  - INIT_REQ (0x1001324a): do pytającego gracza 0xbb (światło włączone) albo 0xbc (wyłączone) — stąd 0xbc obu przełączników
    w pomiarze Etapu 202.
- **Poprawka portu:** przełączniki przy dołączeniu dostają 0xbb / 0xbc wg stanu światła (wcześniej zawsze 0xbc), zmiana:
  włączenie → 0xbd, wyłączenie → 0xbe (port trzyma „open” = wyłączony); klient przyjmuje 0xbb / 0xbc / 0xbd / 0xbe.
  Drzwi i pozostałe obiekty: 0xbd = otwarte [projekt własny — drzwi oryginału przy dołączeniu mają stan 0x1000000, kod
  zdarzeń drzwi do odczytania].
- Próba trafienia przełącznika graczem serwera oryginału: samolot ustawiony zapisem pamięci (położenie `+0x194` / `+0x1a4` /
  `+0x278` i kwaternion bryły `+0x284` — obrót działa), celownik na przełączniku, 3 serie — bez zmiany stanu i bez zdarzeń
  u portu [pomiar]; przyczyna (trafienie w poddrzewo węzła przełącznika) nieustalona.
- Testy: `test_znajdzki.sh` (stan przełączników po dołączeniu z 0xbb), `test_sieci.sh` — 0 błędów.

## Etap 205 — drzwi z kodu; broń ciągła 0xdf [kod + pomiar]

- **IaDoor** (AfEngine, ProcessEvent 0x1000fae0) [kod]:
  - INIT_REQ (0x1000fb1c) → do pytającego stan 0x1000000 (19 B): `+0x14` u32 0, `+0x18` f32 kąt (`+0x414`), `+0x1c` f32
    krok (`+0x400`), `+0x20` / `+0x21` w ruchu (`+0x41a` / `+0x41b`), `+0x22` otwarte (`+0x418`), `+0x23` zamknięte
    (`+0x419`); odbiór 0x10010c79 kopiuje pola i ustawia węzeł;
  - 0xbd (0x10010b33) ignorowane przy `+0x418`, 0xbe (0x10010bb5) przy `+0x419`; inaczej Broadcast pewny i zdarzenie do
    skryptów — znaczenie 0xbd = otwórz w porcie potwierdzone kodem;
  - pomiar Etapu 202 (drzwi łazienki: `+0x418` = 1) = otwarte na starcie, jak w porcie.
- **Port:** klient przyjmuje stan drzwi 0x1000000 (`+0x22` → `_set_door`); serwer portu przy dołączeniu wysyła drzwiom
  nadal 0xbd zamiast stanu [projekt własny — przeliczenie kąta `+0x414` na układ portu niepotwierdzone].
- **Broń ciągła** [pomiar, Wine]: klient oryginału z cewką Tesli (znajdźka od serwera portu, `OA_NET_TEST_PICKUP=PuTeslacoil`)
  przy strzale wysyła **0xdf EVENT_WEAPON_SETBEAM {u8 1}** do broni, po puszczeniu {u8 0}; 0xba nie wysyła. 0xe0
  SETBEAMCONNECTION (cel wiązki) się nie pojawiło (brak celu) — ✅ Etap 206 / 210 (0xe0 = ogniwa łańcucha; przegląd R88). Port: 0xdf zamiast 0xba dla Tesli i działa
  cząsteczkowego, odbiór 0xdf na broni kukły → strzał bronią dodatkową kukły, serwer przekazuje 0xdf; 0xba port już
  nie wysyła. Test dwóch instancji (`test_znajdzki.sh`, `OA_NET_TEST_GIVE=Teslacoil`): 20 × 0xdf u serwera, 0 błędów.
- `OA_NET_TEST_PICKUP=<Pu…>` — typ znajdźki testowej. Regresja `test_sieci.sh`: 0 błędów.

## Etap 206 — cel wiązki 0xe0; szyby IaBreakable [kod]

- **0xe0 EVENT_WEAPON_SETBEAMCONNECTION** [kod Projectiles.type 0x1000f003…0x1000f0b3 (działo cząsteczkowe), 0x10011748
  (Tesla)]: od broni do broni, dane {u32 uid celu, u32 0}; wysyłane przy zmianie celu (`+0x174`), z celem 0 przy
  wyłączeniu wiązki (0x1000ee9d, razem z 0xdf {0} i 0xdc amunicją). Port: właściciel wysyła 0xe0 przy zmianie pierwszego
  celu wiązki (`net_game.beam_target`), kukła innej maszyny strzela w cel z sieci (`net_beam_target`); obrażenia liczy
  serwer. Test dwóch instancji z Teslą: 20 × 0xdf i 0xe0 u serwera, 0 błędów; pomiar 0xe0 z oryginałem — brak (nie było celu).
- **Szyba = IaBreakable** (AfEngine, ProcessEvent 0x1000cd00) [kod]:
  - obrażenia 0x7d tylko u serwera: 0xb3 do skryptów, zdrowie `+0x3f0` −= v; przy 0 — 0xbf do szyby i zdarzenia do
    skryptów (0xbf z położeniem, 0xbd);
  - 0xbf (0x1000d226): efekt (vtable+0xc4), dalej jak 0xbb; 0xbb (0x1000d230): Broadcast, `+0x3e0` = 1 (rozbita), zamiana
    węzłów; 0xbc (0x1000d2cd): `+0x3e0` = 0 (cała);
  - INIT_REQ (0x1000cd2e): do pytającego 0xbb (rozbita) / 0xbc (cała) — stąd 0xbc szyb w pomiarze Etapu 202.
- **Port:** szybę rozbija tylko serwer (`interactives._window_damage` u klienta sieciowego pominięte), rozbicie → 0xbf do
  wszystkich, przy dołączeniu 0xbb / 0xbc; klient: 0xbf / 0xbb → rozbicie (`net_window_break`). Test dwóch instancji
  na poziomie Chaos_And_Disorder (`OA_NET_TEST_IA=window05`): szyba rozbita u serwera, klient po dołączeniu dostał 0xbb
  i rozbił ją u siebie [pomiar]. (A_Clean_Fight nie ma w porcie szyb jako obiektów interaktywnych.)
- Wanna (stan 23 B), stan drzwi 0x1000000 wysyłany przez serwer portu, gra zespołowa — nie zrobione (wanna i gra zespołowa: Etapy 207–208).
- Regresja `test_sieci.sh`: 0 błędów.

## Etap 207 — gra zespołowa: drużyna 0x15 i komunikat dołączenia [kod + pomiar]

- **Kod** (Dogfight.mode 0x10001b7d…0x10001c88): przy dołączeniu do gry maszyna gracza wysyła 0x15 {u32 drużyna} do
  0xf0000000 (własny gracz; Broadcast zamienia 0xf0 na numer gracza) — w grze zespołowej drużyna = właściwość 8 typu
  samolotu (1 alianci, 3 Oś), bez niej numer gracza + 10 (pomiar Etapu 196: 0x0d u gracza 3). Potem komunikat 0x8 do 0xfe:
  tekst 157 z nazwą gracza i **stałą angielską nazwą strony „Axis” / „Allied” / „Neutral”** (0x100070a8 / a0 / 98) albo
  tekst 158 — tworzy go maszyna dołączającego, pozostali dostają go z sieci.
- **Pomiar** (Wine, klient oryginału na serwerze portu z `--teamplay=1`): klient (Hurricane) wysłał 0x15 {1} (w sekwencji
  dołączenia i ponownie po „Graj!”), 0x8 „precell połączył się.”, 0x8 „precell przyłączył się do sił Allied.” i 0x90 {1}
  przy pojawieniu; HUD klienta pokazuje gwiazdę strony [pomiar, zrzut].
- **Port:**
  - klient wysyła 0x15 z drużyną przy prośbie o pojawienie i ponownie po zmianie (ustawienie gry zespołowej przychodzi po
    przyjęciu) [projekt własny: moment]; serwer stosuje 0x15 (`dogfight.net_set_team`) i przekazuje dalej;
  - komunikat dołączenia tworzy tylko maszyna gracza i wysyła go 0x8; nazwa strony jak w oryginale (stałe angielskie,
    wcześniej port brał teksty 154 / 155);
  - test dwóch instancji z `--teamplay=1`: serwer Allied (Spitfire), klient Axis (Bf109) — 0x15 {3}, komunikat
    „… do sił Axis.” u serwera z sieci; zestrzelenia bez sprawdzania drużyny jak w AfVehicle [kod].
- Regresja `test_sieci.sh`: 0 błędów.


## Etap 208 — wanna, komunikat „połączył się”, wyjście gracza, adres w NetServerInfo [kod + pomiar]

- **Komunikat „połączył się”** (Dogfight.mode 0x10001159…0x100011e7, konstruktor trybu): gdy `NfServer::GetLocalPlayer`
  zwraca gracza, 0x8 do 0xfe z tekstem 159 („%s has connected.”, nazwa +0x20) przez `NfEvent::SendToServer`
  (0x10057aa0 → NfServer 0x1005ac00) — także u serwera przy starcie trybu [kod]. Port: klient po przyjęciu
  (`dogfight._connected_msg` z `net_joined`), serwer po uruchomieniu; własny komunikat pokazuje też u siebie
  [projekt własny; czy serwer oryginału odsyła go nadawcy — do sprawdzenia]. Pomiar: serwer portu dostał od klienta
  oryginału „precell połączył się.”, a klient portu — od serwera portu.
- **Wyjście gracza** [kod]: rozłączenie 0x10000007 (NfServer 0x1005b1a7…: „Client %d disconnected (%s)..”) → 0x1b
  do 0xfd000000 z nadawcą = numer gracza << 24, lokalnie i siecią; odbiór 0x1b (0x1005a854): „Player removed %d”
  i NfServer 0x1005aa30 — pojazd gracza dostaje 0x33 {0} (usunięcie bez zestrzelenia, tylko lokalnie), obiekt gracza
  zwolniony. Tekstu „opuścił grę” gra nie ma (English.loc: tylko 157–159) — napis portu przy wyjściu jest
  [projekt własny]; format 0x1b portu był już zgodny (nadawca = gracz, cel 0xfd).
- **Wanna (IaBathtub)** — typ 0x10008cf0, instancja 0x10008f20, ProcessEvent 0x100092e0, trafienie 0x10009060
  (szczegóły i ruch: INTERACTIVES.md „IaBathtub”) [kod]:
  - trafienie pociskiem tylko u serwera: „handle” przy pełnej → 0xc5 EMPTY, „faucet” / „knob_*” przy pustej → 0xc6 FILL;
    przetworzenie lokalne + do skryptów (0xfe); odbiór 0xc5 / 0xc6: Broadcast pewny (0x1000aacb / 0x1000aa2a);
  - stan 0x1000000 (23 B od +0x11): +0x14 u32 numer kolejny (+0x68), +0x18 f32 poziom, +0x1c f32 kąt korka, +0x20 pełna,
    +0x21 pusta, +0x22 napełnianie, +0x23 opróżnianie, +0x24 korek wraca; INIT_REQ → stan z numerem 0 do pytającego
    (0x1000964b), STATE_REQ (0x2) → numer + 1, SendToServerOnly + Broadcast bez potwierdzeń (0x100095ae); odbiór
    (0x1000a988) tylko nowszego numeru (0x10028960);
  - STATE_REQ wysyła NfMain co 133 ms do aktorów z flagą zmiany +0x64 (0x10041f10…0x10041f53; flaga ustawiana przy
    ruchu wody, zerowana przy STATE_REQ) [kod];
  - pomiar Etapu 202 (stan od serwera oryginału): poziom −2.0, korek −0, pełna — port liczy maks. z węzła surface01
    również −2.0, min. −4.4 [pomiar].
- **Port:** wanna z zachowaniem (`interactives.gd`), serwer: 0xc5 / 0xc6 do wszystkich (`net_game.ia_bath`), stan
  przy dołączeniu (`ia_events`) i co 133 ms w ruchu (`_bath_states`); klient: 0xc5 / 0xc6 → `bath_event`, stan →
  `bath_state` (także od serwera oryginału).
- **Adres w NetServerInfo (+0x14):** serwer portu wpisywał pierwszy adres 192.168.* / 10.* — na komputerze z mostem
  10.0.3.1 klient oryginału wysyłał Challenge pod nieosiągalny adres i „Przyłącz się do gry” nie działało [pomiar].
  Teraz odpowiedź na Query niesie adres lokalny pasujący do pytającego (ten sam komputer → jego adres, inaczej
  najdłuższy wspólny przedrostek; `OaNetUdp.reply_addr`) [projekt własny].
- **Testy:**
  - dwie instancje portu (`work/pomiary/etap208/test_wanna.sh`): klient dostał stan w trakcie opróżniania, potem 0xc6;
    poziom, korek i flagi u klienta jak u serwera, na końcu pełna;
  - klient oryginału (Wine) na serwerze portu: dołączenie, „precell połączył się.” / „… przyłączył się do gry.”;
    po cyklu wanny obiekt IaBathtub klienta (vtable 0x1007ccf8): min. −4.4, maks. −2.0, długość strumienia 4.34 jak
    w porcie, góra = dół strumienia −1.986 (po konstruktorze −0.046) — klient przeszedł opróżnianie i napełnianie
    [pomiar pamięci, `wanna_klient_oryg_pamiec.txt`];
  - regresja `test_sieci.sh`, `net_udp_test`, `net_event_test`: 0 błędów.
- Zostaje: stan drzwi 0x1000000 od serwera portu (port wysyła 0xbd — klient oryginału go stosuje), pomiar 0xe0
  z oryginałem, przegląd pozostałych kodów zdarzeń, obraz wanny w ruchu — ✅ Etap 209 (przegląd R88).

## Etap 209 — przegląd zdarzeń z nagrań; 0x12, 0x7d, 0x41, ogony samolotu [kod + pomiar]

- **Przegląd** (`work/pomiary/etap209/kody.py`: wszystkie datagramy odebrane od oryginału w nagraniach Etapów 199–207):
  54 kody. Bez obsługi w porcie były: 0x12, 0x38, 0x41, 0x7d, 0x88 i zdarzenia ogonów 0xa0 / 0xa2 / 0xa5 / 0xa7 / 0xad /
  0xae / 0xb5 / 0xb8. Stan po etapie:

  | Kod | Znaczenie | Port |
  |---|---|---|
  | 0x12 PLAYER_TYPE_CHANGE | {str64 typ, u32 id} do 0xf0000000 przy zmianie „playertype” (AfEngine 0x1004972b, SendToServer) — klient oryginału po „Graj!” | serwer stosuje (`net_set_type`) i rozsyła z celem = gracz; klient portu wysyła po „Graj!” i stosuje od innych |
  | 0x7d APPLYDAMAGE | {f32, u32 uid sprawcy} do pojazdu; liczy tylko serwer (0x1001edc2) — klient oryginału wysłał 100000 do własnego pojazdu (Etap 200) | serwer → `game.damage` kukły (0x84 / zniszczenie jak przy trafieniu) |
  | 0x41 WEAPON_USE | {str64 rodzaj bez „Wp”} do własnego pojazdu, nadawca = pojazd (pomiar „Teslacoil”) | właściciel wysyła przy wyborze broni pobocznej; serwer przekazuje dalej |
  | 0x38 | 68 B ×3 po 0x37 przy pojawieniu (kalkomanie — puste nazwy w pomiarach) | naklejki — ✅ Etap 210 (znaczenie), Etap 225 (pliki; przegląd R88) |
  | 0x88, 0xa0–0xb8 | ogony samolotu (niżej) | serwer wysyła, klient pomija |

- **Ogony samolotu** (AirCraft 0x10002300…0x1000263c) [kod]: `AirCraft::Initialize` tworzy FxBubbleTail, FxDDSmokeTail
  i FxDDFireTail tylko na maszynie serwera (`NfTypeInstance::IsServer` = 0x10028a30) przez `CreatePublicInstance` —
  klienci dostają je siecią (uid 0xfe…) w kolejności 0x89, 0x88 właściciel, 0xb8 kolor, 0xa2 życie, 0xb5 gęstość,
  0xa0 rozmiar, (bąble) 0x6e {f32 0.01}, (DD) 0xae 1.0 / 0xad próg / 0xa7 obrażenia, 0xa5 [pomiar: ogony botów
  fe000019 / fe000011 i bąble samolotu gracza serwera 01000001]. Samolot klienta (02…) ogonów od serwera oryginału
  w nagraniach nie dostał [pomiar]. Port: serwer wysyła trzy ogony dla własnego samolotu i botów (`tail_events`,
  także nowym graczom); u klienta portu każda kukła ma ogony lokalne, a odebrane pomija [projekt własny].
- **Pomiar** (Wine, klient oryginału na serwerze portu z autopilotem i botami skryptu): 0x12 od klienta po zmianie
  modelu na Bf109; klient przyjął boty i samolot serwera z ogonami, połączenie stabilne ok. 2 min, bez awarii.
- **Wanna — obraz** (port, `--shot`, kamera nad wanną): w trakcie opróżniania woda w połowie wanny, w trakcie
  napełniania widoczny strumień z kranu do lustra wody (`work/pomiary/etap209/wanna_*.png`).
- Regresja `test_sieci.sh`: 0 błędów (klient dostał zdarzenia ogonów).
- Zostaje: stan drzwi 0x1000000 od serwera portu (kąt), 0xe0 z oryginałem, pola 0x38.

## Etap 210 — blok zamykający: protokół, okno MmMultiplayer, pobieranie poziomu, limity u serwera, R13 / R32 [kod + pomiar]

**Protokół:**
- **Stan drzwi 0x1000000 od serwera portu** [kod IaDoor 0x1000fb1c / 0x1000fbb5 / 0x1000fd25…]: +0x18 kąt = kąt y węzła
  w układzie gry (spoczynek z macierzy +0x410, otwarcie = INS3 · π/180 bezwzględnie — drzwi łazienki 174° = 3.0369, jak
  w pomiarze Etapu 202), +0x1c krok ±0.005, +0x20 / +0x21 w ruchu, +0x22 otwarte, +0x23 zamknięte; INIT_REQ → stan
  z numerem 0, w ruchu STATE_REQ co 133 ms (+0x64). Port: `door_state_bytes` (kąt gry = −odchylenie siatki — odbicie z)
  [kod, Etap 258: IaDoor 0xbd (otwórz) ustawia w obiekcie +0x41a = 1, +0x41b = 0 (0x10010b81…0x10010b88), więc
  pierwszy bajt ruchu = otwieranie, drugi = zamykanie].
- **0x38 = naklejka** [kod AfEngine 0x10049af5, polecenie „skin [slot] [image]”]: {u32 miejsce 0–2, str64 obraz} do
  pojazdu, ×3 po 0x37 (pomiar: „0”, „0”, „Airfix”). Port wysyła playersticker1…3 („0” bez naklejki) i nakłada naklejki
  kukłom (`dogfight.net_puppet_sticker`); pliku naklejki nie przesyła [uproszczenie].
- **0xe0 = ogniwo łańcucha** [pomiar, klient oryginału z Teslą przed samolotem serwera portu, `OA_NET_TEST_PARK`]:
  {u32 cel, u32 numer ogniwa} — {fe00012c, 0} (bot serwera) i {01000001, 1} (samolot serwera), {0, n} przy utracie
  celu, 0xdf {1}/{0} na początku i końcu; oba boty zniszczone wiązką u serwera portu. Port wysyła i przyjmuje ogniwa
  osobno (`beam_target(uid, kind, chain)`, `net_beam_chain`).
- **Ogony z sieci u klienta** (AirCraft 0x10002300, IsServer): kukły i samolot klienta nie mają ogonów lokalnych; klient
  tworzy ogony z 0x89 Fx…Tail + 0x88 / 0xa0–0xb8, start 0xa5 (`effects.net_tail`); serwer — lokalne dla siebie i botów.
- **0x7d od klienta portu** [kod 0x1001edc2 + pomiar Etapu 200]: obrażenia własnego samolotu klient wysyła do serwera
  (`net_game.send_damage`), zdrowie wraca 0x84 — jak klient oryginału (test `OA_NET_TEST_SELFDMG`: serwer zastosował 30).

**Okno MmMultiplayer** (`scripts/gui_multiplayer.gd`, Dogfighter.exe 0x40b430 / 0x40b660 / 0x40bf50 / 0x40c800, obsługa
0x40bd10 / 0x40c330, układ Game\Layout\MmMultiplayer.txt) — menu „Tryb wieloosobowy” otwiera je zamiast okna
pojedynku: zakładki Uruchomienie serwera (tryby, poziomy z odstępami w nazwach i alfabetycznie, nazwa serwera
gamename, Ustawienia, Uruchom), Przyłącz (lista serwerów z kolumnami, informacja ¤3/¤4, Odśwież, Przyłącz), Książka
adresowa (zmienne address_*, Dodaj / Usuń; Odśwież pyta też te adresy). Ustawienia = okno „DogfightSetup” trybu
(Dogfight.mode 0x100025d0…: 355×190, pola maxplayers / dogfight_timelimit / dogfight_fraglimit, Ok / Cancel, stopka) —
bez pola gry zespołowej (tylko zmienna konsoli) [kod]. Zrzut serwera oryginału (Etap 210) zgodny co do układu
(`work/pomiary/etap210/mm_*.png`). Pojedynek z botami bez sieci — klawisz B w menu [projekt własny].

**Pobieranie poziomu przez klienta portu** (`frontend._download_level`): brakujący poziom pobierany od serwera przed
misją — Challenge → Accepted, 0x20000003 („nbn ”, u32 1, `Game\Missions\Levels\<poziom>.level`), 0x30000005, potwierdzenia
0x20000004, kawałki 0x30000006, koniec 0x30000007, pasek jak DownloadProgress; zapis do User\Save\Levels portu.
Test `OA_DL_TEST`: 3514 B od serwera portu. Oryginał pobiera w trakcie dołączenia i porównuje GCCS [uproszczenie].

**Limit czasu tylko u serwera** [kod Dogfight.mode 0x10001373: Refresh sprawdza limit przy NfServer::IsLocal]; klient
kończy grę po komunikacie 152 od serwera.

**R13 przez sieć** [pomiar]: serwer oryginału (Wine, A_Clean_Fight, gracz serwera stoi na ziemi) i klient portu stojący na
ziemi (`OA_DF_SPAWN_IDLE`): przez 234 s boty serwera zestrzeliły klienta 4 razy i nie rozbiły się ani razu. Ten sam
układ w porcie (serwer i klient portu stoją): przez 168 s boty nie zestrzeliły nikogo, a oba rozbiły się (69.6 s,
153.3 s). Różnica zachowania AI potwierdzona pomiarem — przyczyna dalej (R13).

**R32** [kod]: klient i serwer porównują GCCS **odczytany z pliku** poziomu (0x1002d8dc…), a plik przechodzi
od serwera; algorytm liczenia przez edytor nie wpływa więc na zgodność gry sieciowej. Stała reszta względem plików gry
(OQ 51) zostaje niewyjaśniona, bez skutków.

- Regresja `test_sieci.sh`, `net_udp_test`, `net_event_test`: 0 błędów; test frontendu (D / Esc / B / Esc) bez błędów.

## Etap 214 — znak steru wysokości w stanie 0x1000000 [pomiar]

Pole `+0x58` stanu (ster `+0x448`) ma znak przeciwny do pola `elevator` portu (oryginał: dodatni = nos w dół). Port
wysyłał i przyjmował wartość bez odwrócenia — kukły po obu stronach (serwer oryginału z klientem portu i odwrotnie)
między stanami pochylały się w złą stronę. Poprawione w `net_game.gd` (`_state_bytes`, `_apply_state`); port↔port bez zmian.
Kukła gracza sieciowego ma `player_owned` (obrażenia ze zderzeń jak pojazd z `+0x84`), kukła bota serwera — nie.

## Etap 218 — zmienna testowa `OA_NET_SPAWN_POS`

Klient portu w grze sieciowej: `OA_NET_SPAWN_POS="x,y,z;pokój"` (układ portu) zastępuje pozycję z odpowiedzi 0x18
serwera (`dogfight.net_spawn_at`) [projekt własny, test] — do ustawienia stojącego klienta w wybranym miejscu przy
pomiarach AI serwera oryginału (AIR_AI.md „Etap 218”). Serwer dostaje położenie ze stanu 0x1000000 klienta.

## Etap 225 — pliki naklejek (R82) i aktor wybuchu (R83) [kod + test]

**Naklejki** [kod AfEngine]:
- Właściciel przy 0x38 własnego pojazdu (AfVehicle 0x1001e664…, ścieżka `user\save\stickers\%s.tga`) woła UploadFile
  (0x1005c570): plik musi istnieć, rekord przesyłania (+0x10 = licznik +0x124, tryb +0xd = 1) na głowę listy +0x128,
  0x20000005 (0x8c B: +4 id, +8 tryb, +9 ścieżka), czekanie do 5 s; ta sama ścieżka w toku → „Waiting for file”.
- Serwer (PollRemote 0x1005b42f): plik jest (0x10027a40) → 0x30000007 {id klienta} („Upload request rejected”); inaczej
  rekord odbioru (+0xe = 1, +0xd = 1) i **0x30000008** {id klienta, id serwera, tryb 1, ścieżka} (0x8c B).
- Klient na 0x30000008 (0x1005bc33 — ten sam kod co serwer na 0x20000003, typ odpowiedzi zależny od IsServer):
  rekord po id klienta, +0x10 := id serwera, **0x20000006** (0x18 B) {id serwera, id serwera, tryb, rozmiar; rozmiar 0
  przy `transfer_enabled` = false}.
- Serwer (0x1005b703): rozmiar, **0x30000009** {id serwera}, plik do zapisu. Klient (0x1005b8df, tryb 1 — „szybki”):
  wszystkie kawałki **0x20000007** {id serwera, ≤ 0x320 B} od razu, potem **0x20000008** {id serwera}; serwer zapisuje
  kawałki bez potwierdzeń (0x1005b82e) i zamyka plik (0x1005bd31). Tryb 0 (kawałek na potwierdzenie) tylko przy
  pobieraniu; `transfer_fast` decyduje o trybie przy 0x20000003 (0x1005bbcd).
- Cudzy pojazd u klienta bez pliku naklejki → GetRemoteFile (0x1005c290, czeka do końca) i tekstura (0x1005bfc0);
  u serwera bez pliku (0x10028a30) pobierania nie ma — naklejka z 0x38 przychodzącego przed plikiem nie powstaje.
- Rekordy szukane po +0x10 (0x1005c250) na jednej liście, od głowy (najnowszy wygrywa).

**Port** (`net_game.gd`): klient po sekwencji tworzenia wysyła 0x20000005 dla każdej istniejącej naklejki
`playersticker1…3` i obsługuje 0x30000007 / 0x30000008 / 0x30000009; serwer odbiera do `user://Stickers` (tylko gdy
pliku nie ma — jak oryginał) i wydaje naklejki na 0x20000003; klient bez pliku z 0x38 pobiera go i nakłada po
pobraniu. Przesyłanie bez blokowania gry [uproszczenie]; rekordy wysyłane / pobierane osobno, przy tym samym numerze
wygrywa nowszy (jak głowa listy). Tylko ścieżki naklejek [projekt własny: plików gry nie zmieniamy].
Test `work/pomiary/etap225/test_naklejki.sh` (trzy instancje z osobnymi `user://`): klient A wysłał `OaTest225`
(16402 B, wzór testowy), serwer zapisał, klient B pobrał przy 0x38 — trzy pliki identyczne (md5), `Airfix` (dane gry)
→ „serwer już ma”; 0 błędów skryptów. Test port↔port (`etap225/sieci/test_sieci.sh`) bez zmian (10 zestrzeleń, limit).
Z klientem / serwerem oryginału w Wine nie sprawdzone ~~[do sprawdzenia]~~ (→ Etap 245: obie strony zgodne).

**Aktor wybuchu** [kod AfVehicle 0x1001f06a…0x1001f148 + pomiar Etapu 200]: przy zniszczeniu (0x84 ≤ 0) pojazd tworzy
CreateTypeInstance typu `+0x3e0` (FxExplosionAnim; w wodzie `+0x3e4`, 0x10020fd0) — siecią idzie tylko 0x89 {typ, uid}
do 0xfd, zdarzenie wybuchu 0xe3 (pozycja `+0x1a4`, v (0, −1, 0), R 2) tylko lokalnie (0x10057910); po 5 s DELUID od
aktora. Port: `send_own_destroyed` wysyła 0x89 i DELUID po 5 s (typy w bazie przy dołączeniu); odbiorca portu pomija
aktora (bez wybuchu jak w oryginale). Test port↔port: 0x89 przy zniszczeniu, DELUID po 5.00 s.
Zostają (R83): bronie kukły tworzy samolot u portu (z mapowaniem 0x89 Wp… / 0xd7 / 0xdc od Etapu 201), obiekty poziomu
serwera z własnego wczytania (mapowanie po nazwie, Etap 203) [uproszczenie]; kto liczy zderzenia kukły u serwera
oryginału ~~[do sprawdzenia]~~ (→ Etap 239: tylko maszyna właściciela). Etap 234 [kod, AirCraft.type 0x10007a86…0x10007b62]: obrażenia ze zderzenia liczy maszyna,
na której pojazd ma gracza-właściciela (`+0x84` ≠ 0) i ustawiony bajt `+0x4` obiektu `+0x4` pojazdu; IsServer
(0x10028a30) decyduje tylko o liczeniu prędkości zderzenia przed tym warunkiem. Znaczenie bajtu `[+0x4]+0x4`
(obiekt sieciowy pojazdu — lokalny?) nieustalone, więc odpowiedź dalej otwarta. Etap 235 [kod]: `+0x4` instancji to
kontener podany konstruktorowi bazy (AfEngine 0x1005cbe0: instancja wpina się na początek jego listy `+0xc`, wywołanie
z konstruktora NfTypeInstance 0x10028750 ← NfActor 0x10025f70); znaczenie bajtu `+0x4` kontenera — Etap 239.
Etap 239 [kod AfEngine]: kontener to sterta UID NfUIDHeap — konstruktor (NfServer*, id, bool) 0x1005cf60 zapisuje bool do
`+0x4`, a NfUIDHeap::IsLocalHeap (0x10002470) zwraca właśnie ten bajt. NfPlayer jest stertą UID (konstruktor 0x10058060
woła 0x1005cf60 z własnym bool): lokalna tylko dla gracza tej maszyny — NfServer::Connect 0x1005ad90 (serwer: id z
GetID 0x1005c020, 0x1005aeb4; klient: id od serwera, 0x1005b01b, oba `push 1`); gracz zdalny z EVENT_PLAYER_CREATE (0xe,
NfServer::ProcessEvent 0x1005a7e0 → 0x1005a819, `push 0`) — nielokalna. Sterta misji 0xfe (0x1002a653) jest lokalna
tylko przy NfServer::IsLocal (`+0x9`, serwer). Pojazdy gracza powstają w jego stercie (bajt starszy uid = id sterty).
Warunek obrażeń ze zderzenia w AirCraft.type (0x10007b4e…0x10007b62): `+0x84` ≠ 0 **i** IsLocalHeap — więc zderzenia
kukły klienta u serwera oryginału **nie** są liczone; liczy je maszyna klienta (jego sterta lokalna) [kod]. Port liczył
je wszędzie (kukła z `player_owned = true`, Etap 214) — poprawione w `dogfight.gd` (kukła: `player_owned = false`).
Test port↔port (`work/pomiary/etap239/sieci/test_sieci.sh`): 10 zestrzeleń i limit jak w Etapie 225, 0 błędów skryptów.

## Etap 240 — klasa 0x1000001 pojazdu; zdarzenia trybu 0x1000001 / 0x1000002 (nowa runda) [kod]

- **Pojazd, klasa 0x1000001** (NfEvent 32 B, konstruktor AfEngine 0x10019ef0, pole AfVehicle `+0x4a0`, kopiowane
  w konstruktorze kopiującym 0x100082f8): pola `+0x14` / `+0x18` / `+0x1c` = sterowanie `+0x444` / `+0x44c` / `+0x448`.
  Odbiór (AfVehicle 0x1001f8f1…0x1001f936): rozesłanie dalej (0x10057b30), wpisanie trzech sterów, zerowanie licznika
  spoczynku `+0x458` / `+0x45c`. Wysyłki nie ma: pole `+0x4a0` jest tylko budowane, kopiowane i niszczone, pola
  zdarzenia wpisuje tylko inicjalizacja pojazdu (0x1001ac5f…); w EXE, trybach i typach brak odwołań do tej klasy
  pojazdu [kod]. Port tej klasy nie wysyła — zgodnie; odbiór pominięty [kod — wynika z braku wysyłki wyżej].
- **Tryb pojedynku, klasy 0x1000001 / 0x1000002** (Dogfight.mode; klasy liczone osobno dla każdego odbiorcy — to nie
  klasa pojazdu): po końcu gry (`+0x568`) Refresh serwera (NfServer::IsLocal, 0x10001dd8…0x10001f7f) sprawdza, czy
  każdy gracz ma `+0x28` ≠ 0 (aktywny: 0xf ACTIVATE ustawia, 0x10 zeruje — NfServer::ProcessEvent 0x1005a77e / 0x1005a7da;
  0xf wysyła NfMain po wczytaniu misji 0x10046614, 0x10 przy jej zwalnianiu 0x1002cd05). Jeśli tak — **nowa runda**:
  zerowanie liczników czasu `+0x550…+0x55c`, NfEvent(0xfe000000, 0x1000001) przez Broadcast, NfMission::Reset +
  NfMission::Start (vtable +0x2c / +0x30), NfEventInteger(0xfd000000, 0xf) z id gracza lokalnego przez Process,
  NfEvent(0xfe000000, 0x1000002) do każdego gracza (SendToClient), `+0x568` = 0, UpdateInfo [kod].
  Klient (bez IsLocal, ProcessEvent 0x1000223d…): 0x1000001 → showInfo, ResetStats wszystkich graczy, FreeUIDs
  gracza lokalnego (0x10004140 — sprostowanie w Etapie 242; wcześniej błędnie „GetSnapshot”), `+0x568` = 1; 0x1000002 → `time_reset`, `cd_play` rand()%5 + 7, `time_scale 1`, GetSnapshot, `+0x568` = 0 [kod].
  Odczyt kodu nie pokazuje żadnej zwłoki między końcem gry a nową rundą (wszyscy gracze zostają aktywni) — w Wine
  nie zmierzone ~~[do sprawdzenia]~~ (→ Etap 242: nowa runda od razu). Port: po końcu gry stoi z oknem statusu i „[Enter] od nowa” [projekt własny] —
  nowa runda z kodu do przeniesienia → R89 (✅ Etap 241, niżej).

## Etap 241 — nowa runda w porcie; 0xf gracza aktywnego (R89) [kod + pomiar]

- **0xf PLAYER_ACTIVATE** [pomiar `work/test_mcp/siec/serwer_20261129_234041.txt`]: klient oryginału zaraz po INIT_REQ
  (0x1 → 0xfe i 0x1 → 0x1000000) wysyła 0xf → 0xfd000000 {u32 id gracza} (NfMain 0x10046614). Serwer ustawia NfPlayer
  `+0x28` = 1 i rozsyła dalej (0x1005a73f…); 0x10 → `+0x28` = 0 (NfMission::Reset 0x1002cd05) [kod]. Port jako klient tego
  nie wysyłał — serwer oryginału nie zacząłby z nim nowej rundy. Teraz wysyła 0xf po INIT_REQ; serwer portu trzyma
  `active_conns` (0xf / 0x10, wyjście gracza) i rozsyła dalej. Drugiego INIT_REQ (→ 0x1000000) port dalej nie wysyła
  [uproszczenie]; 0x10 przy wyjściu z misji też nie (rozłączenie usuwa gracza) [uproszczenie].
- **NfMission::Reset / Start** [kod]: Reset (0x1002cb90) — FreeUIDs (0x1005d020: wirtualne usunięcie każdego UID sterty,
  bez zdarzeń w tej funkcji) i ResetStats (0x100581f0) każdego gracza, 0x10 gracza lokalnego, `set newmedal / newaircraft /
  newweapon false`; Start (0x1002cda0) — `time_reset`, skrypt `Game\Missions\%s.afs` (SetupLevelData, SetupServer).
- **Port** (`dogfight.gd`, `net_game.gd`): serwer po końcu gry, gdy wszyscy gracze aktywni — 0x1000001 do wszystkich,
  usunięcie pojazdów graczy i zerowanie wyników, 0x1000002, koniec gry wyłączony, licznik limitu czasu od nowa
  (`_round_t0`); klient — 0x1000001: wyniki zerowane, okno statusu, koniec gry; 0x1000002: `cd_play` OaRand.rand()%5 + 7,
  `time_scale` 1, gra dalej, własny pojazd zostaje (klient nie woła Reset) [kod — błędne, poprawione w Etapie 242: FreeUIDs przy 0x1000001]. [uproszczenie]: bez ponownego skryptu
  misji (obiekty poziomu i samoloty skryptu zostają), `time_reset` tylko dla limitu czasu, kukły u serwera chowane jak
  FreeUIDs bez zdarzeń do klientów — co klient oryginału robi wtedy ze swoim pojazdem i czy nowa runda zaczyna się od razu
  — do pomiaru w Wine ~~[do sprawdzenia]~~ (→ Etap 242).
- Test port↔port (`work/pomiary/etap241/sieci/test_sieci.sh`, limit 10, 80 s): dwie rundy po 10 zestrzeleń (41.8 s
  i 72.4 s), klient dostał 0x1000001 / 0x1000002 (17 B) po każdej, `cd_play` 11 / 10; 0 błędów skryptów (2 ostrzeżenia
  renderera headless jak w Etapach 225 / 239).

## Etap 242 — nowa runda z klientem oryginału w Wine [pomiar]

- **Układ:** serwer portu (`port_uruchom`, A_Clean_Fight, `--fraglimit=2`, `OA_NET_TEST_SHOOT` + `OA_NET_TEST_KILL` —
  kukła zabijana 3 s po pojawieniu), klient oryginału w Wine (pilot precell, AcHurricane, pojawienie klawiszem P);
  dziennik `work/test_mcp/logi/port_20261201_121137.log`, zrzuty `work/test_mcp/zrzuty/*20261201_1212*.png`.
- **Pomiar:**
  - klient oryginału po wczytaniu misji wysłał 0xf (21 B) — serwer portu oznaczył go jako aktywnego;
  - drugie zestrzelenie (limit 2) w 66.88 s → nowa runda serwera portu w 66.90 s (0x1000001 / 0x1000002); zwłoki
    w oryginale nie ma w kodzie, a klient oryginału przyjął nową rundę od razu;
  - klient oryginału po 0x1000001 / 0x1000002: **DELUID efektu wybuchu** od razu (66.90 s — zwykle po 5 s; FreeUIDs
    sterty gracza lokalnego), potem **INIT_REQ → 0xfe, INIT_REQ → 0x1000000 i 0xf** (GetSnapshot) — jak po wczytaniu
    misji; okno „Status pojedynku” z wynikami 0 / 0 (ResetStats); po Esc napis „Wciśnij przycisk strzału, by się
    pojawić” — pojawienie, zestrzelenie i wynik w drugiej rundzie działają (112.10 s: „Gracz 1/0, precell 0/1”).
- **Kod [sprostowanie Etapu 240]:** ProcessEvent klienta przy 0x1000001 woła FreeUIDs (import 0x10004140) sterty gracza
  lokalnego (GetLocalPlayer 0x10004054), nie GetSnapshot; GetSnapshot (0x10004148) jest przy 0x1000002.
- **Port (`net_game.free_own_uids`, `send_snapshot`; `dogfight.net_round_over` / `net_round_start` / serwer):**
  przy 0x1000001 klient — i serwer przy Reset — wysyła DELUID oczekujących efektów wybuchu i żywego pojazdu z bronią
  [pomiar dla efektu; dla pojazdu ta sama reguła — uproszczenie], chowa własny pojazd; przy 0x1000002 klient wysyła INIT_REQ → 0xfe i 0xf
  [uproszczenie: bez INIT_REQ → 0x1000000]. Test port↔port (`work/pomiary/etap242/sieci/test_sieci.sh`): dwie rundy,
  klient po nowej rundzie: DELUID, INIT_REQ, 0xf jak klient oryginału; 0 błędów skryptów.

## Etap 243 — liczniki NfPlayer klienta oryginału na serwerze portu [pomiar]

- **Układ** jak w Etapie 242 (serwer portu, `OA_NET_TEST_SHOOT` + `OA_NET_TEST_KILL`, klient oryginału precell);
  dziennik `work/pomiary/etap243/port_serwer_klient_oryg.log`. Pamięć klienta: NfMain 0x1c1328 (obiekt, nie wskaźnik),
  `+0x64c` → NfServer 0x186ce50 (`+0x9` IsLocal = 0, `+0xc` lista graczy, `+0x10` gracz lokalny); NfPlayer: `+0x2c` numer,
  `+0x38` zestrzelenia, `+0x50` śmierci, `+0xc4` następny.
- **Pomiar** (po nowej rundzie w 453.23 s: rozbicie samolotu serwera bez sprawcy w 467.68 s, zestrzelenie klienta przez
  serwer w 487.30 s): serwer portu — Gracz 1 / 1, precell 0 / 1; klient oryginału — gracz 1 (serwer) 0 / 1, gracz 3
  (precell, lokalny) 0 / 0.
- **Wniosek:** klient dostał tylko zdarzenia, których nie dotyczy jego własna śmierć (0x23 śmierci serwera po rozbiciu);
  zestrzelenia sprawcy (0x1e) i własnej śmierci (0x23) — wysyłanych przez serwer portu do wszystkich poza połączeniem ofiary
  (Etap 202, wg pomiaru serwera oryginału: ofiara 0x23 nie dostaje) — klient oryginału nie liczy sam: jego Destroy po 0x84
  wysyła tylko 0x33 + DELUID (Etap 200), a zdarzenia wyniku tworzy gałąź serwera (IsServer 0x1002d1d0, AfVehicle
  0x100208f5…0x1002098d: Process + 0x10057b30) [kod]. Liczniki klienta oryginału są więc takie, jakie daje reguła
  rozsyłania portu (zgodna z pomiarem Etapu 202 dla 0x23) [pomiar]; czy serwer oryginału wysyła ofierze 0x1e sprawcy —
  nie zmierzone (do porównania potrzebny serwer i klient oryginału jednocześnie) [kod: ta sama ścieżka
  Broadcast co 0x23].
- **Narzędzie:** `port_zakoncz` (stop) po zmianie procesu zgłosił „dziala: false”, a port z Etapu 242 dalej działał
  (klient połączył się z nim, nowy port nie otworzył 19400) — przed każdym `port_uruchom` wołać `port_zakoncz sieroty`.

## Etap 245 — pliki naklejek z oryginałem w Wine (R82) [pomiar]

Zgoda użytkownika na zapis pliku naklejki w kopii roboczej (2026-12-01). Wzór testowy `OaTest244.tga` (własny wzór
szachownicy 64 × 64, 32 bity, 16402 B — `work/pomiary/etap225/tga.py`, kopia `work/pomiary/etap245/OaTest244_wzor.tga`,
md5 de7e2032…).
- **Klient oryginału → serwer portu:** wzór w `work/gra_kopia/User/Save/Stickers`, w oknie „Ustawienia gracza” zakładka
  Kalkomanie → Wierzch „OaTest244” (zrzut `wine_kalkomanie.png`; lista bierze też plik `0.tga` jako pozycję „0”), „Graj!”.
  Serwer portu: „user\save\stickers\OaTest244.tga od 2 — prośba o plik (0x30000008)”, „zapisana (16402 B)”, Airfix —
  „serwer już ma (0x30000007)” [pomiar, `port_serwer_klient_oryg.log`].
- **Klient portu → serwer oryginału:** wzór przeniesiony z kopii do `_to_delete/e245/` (serwer go nie ma), serwer
  oryginału w Wine („Uruchomienie serwera”, A Clean Fight), port `--net-join=127.0.0.1:19400` z `OA_NET_TEST_STICKER=OaTest244`
  [test: `playersticker1` bez user.ini]: port wysłał 0x20000005 dla OaTest244 i Airfix — Airfix „serwer już ma”,
  OaTest244 „wysłana (16402 B)”; serwer oryginału zapisał `User\Save\Stickers\OaTest244.tga` — md5 identyczne ze wzorem
  [pomiar, `port_klient_serwer_oryg.log`].
- `0.tga` (0 B) w katalogu naklejek kopii zapisała gra (pusta nazwa „0” z 0x38 dla wolnych miejsc — tak samo wysyła
  klient oryginału, pomiar `siec`); w porcie bez zmian.

## Etap 246 — R61 z serwerem oryginału; R83: nazwy $uniqueN i przedmioty IaBreakable w sieci [pomiar + kod]

- **R61** [pomiar, `work/pomiary/etap246/r61_bieg*.log`]: serwer oryginału w Wine (A_Clean_Fight, gracz serwera stoi),
  klient portu stoi (`OA_DF_SPAWN_IDLE`, `OA_NO_JOY`), 430 s. Bieg 1 (świeży serwer): Bf109 ginie po ≈ 106 s, Mustang żyje,
  0 trafień. Bieg 2 (ten sam serwer, oba boty już martwe — samoloty skryptu nie odradzają się): 0 — bieg nieważny.
  Bieg 3 (świeży serwer): 13 zdarzeń 0x84 (1 w 398.8 s, 12 w serii 410.0–411.4 s), zdrowie 100 → 55.8. Z Etapem 220
  (1 trafienie) oryginał: 0 / 1 / 13 — port (4 ziarna): 0 / 5 / 11 / 12. Rozkład tego samego rzędu, w obu grach zależny
  od chwili spotkania bota z klientem — R61 zamknięte; źródło zmienności oryginału (czas gry od uruchomienia serwera,
  srand(timeGetTime())) — jak w Etapie 220 [kod: EXE 0x416097…0x41609e].
- **Nazwy obiektów poziomu** [kod AfEngine]: NfMission::SetUniqueName (0x1002e990), wołana z pętli chunków OBJE
  (0x1002e668) z licznikiem przenoszonym między obiektami: obiekt z danymi Ia (`+0x160` i `+0x15c`) dostaje nazwę
  „$unique%d” i licznik + 1, inaczej przegląd dzieci (bez zwiększania licznika); licznik startuje od liczby chunków LLST
  pliku poziomu (0x1002e216…0x1002e26e; w poziomach pojedynku 0 [pomiar]). Serwer oryginału wysyła je w 0x73.
- **Błędy portu (poprawione):** (1) nazwa węzła z 0x73 dekodowana tablicą polskiej czcionki — „$” → „ś”
  (`OaNetEvent.data_ascii` dla nazw); (2) przedmioty IaBreakable z OBJE nie miały nazw — klient portu nie mapował 5 obiektów
  serwera oryginału („brak u klienta”, diagnostyka w `_client_ia_event`). Teraz `mission_game._set_unique_names` nadaje
  „$unique%d” w kolejności OBJE (scena z konwersji: indeks z pliku `.level` po ścieżce i najbliższym położeniu
  [projekt własny: dopasowanie]); klient portu z serwerem oryginału mapuje wszystkie 5 (`r83_klient_serwer_oryg.log`);
  kolejność numerów obiektów serwera portu (0, 1, 4, 2, 3) = serwera oryginału [pomiar].
- **IaBreakable w sieci** (jak szyby, Etap 206) [kod]: serwer portu tworzy klientom przedmioty (0x89 / 0x73 / 0xbb rozbity —
  0xbc cały), przy rozbiciu wysyła 0xbf; klient nie liczy obrażeń przedmiotów, 0xbf / 0xbb → rozbicie bez zrzutu
  (zrzut tworzy serwer). Test port↔port: klient mapuje „$unique0…4”, 44 zniszczenia samolotów, 0 błędów; regresja
  4 misji identyczna.
- **Bronie kukieł** [pomiar]: w biegu 3 klient portu przyjął 87 zdarzeń strzału 0xb9 botów serwera oryginału i 13
  trafień 0x84 — bronie kukieł tworzone u portu działają z oryginałem; uproszczenie bez skutku widocznego.

## Etap 261 — wiadomości graczy (polecenie `message`, R100) **[kod]**

- Zdarzenie 0x08 do 0xfe000000 z napisem „<nazwa gracza, ≤ 30 znaków> : <tekst>” w buforze NfEventString (64 B),
  NfEventString128 (128 B) albo NfEventString256 (256 B) — wybór według długości (AfEngine 0x10049e32…0x1004a0eb);
  nadawca: Process lokalnie i SendToServerOnly, serwer rozsyła dalej jak każde 0x08. Port: `net_game.send_chat`,
  `OaNetEvent.strn`; odbiór 0x08 czyta napis do końca bufora (`data_string(d, 0, d.size())`). Okno wpisywania —
  GUI_AFENGINE.md „Etap 261”.
- Test `tests/net_udp_test.gd`: przypadek Denied poprawiony do zachowania z Etapu 257 (klient czeka 10 s, potem
  Disconnected) — wcześniej test oczekiwał natychmiastowego rozłączenia i od Etapu 257 dawał 1 błąd.
