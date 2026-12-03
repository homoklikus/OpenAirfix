# Audyt: Airfix Dogfighter (oryginał) a OpenAirfix — stan 2026-12-02 (po Etapie 277)

Cel: pełna lista różnic między grą a portem, z priorytetami, i kolejność ich likwidowania. Dokument jest
żywy: zamknięte pozycje zostają przekreślone z numerem etapu, nowe dopisywane na końcu sekcji.

## Metoda

**Źródła oryginału:**
- kod Dogfighter.exe, AfEngine.dll, Cc.dll (adresy w dokumentach `docs/*.md`);
- dane z Resource.up i archiwów języków;
- `readme.txt` z instalacji (sterowanie edytora, pokoju malowania i gry);
- uruchomienie kopii roboczej `work/gra_kopia` w Wine (narzędzia `openairfix-test`: `gra_uruchom`, `gra_zrzut`,
  `obraz_porownaj`) — do porównań obrazów i zachowania.

**Źródła portu (stan Etapu 82):**
- 13 skryptów z 63 oznaczeniami `[uproszczenie]`;
- 31 otwartych pozycji `docs/OPEN_QUESTIONS.md`;
- ok. 80 oznaczeń `[wniosek]` w dokumentach;
- `claude/otwarte_problemy.md`.

**Stan oznaczeń po Etapie 267** (skrypty GDScript / C++ / dokumenty): uproszczenia 92 / 2 / 189 (Etap 259: −2 w
skryptach i −1 w dokumentach — R103; Etapy 260–262 bez zmian; Etap 263: +1 w skryptach i +2 w dokumentach — R101; Etap 264 bez zmian liczby — dwa uproszczenia edytora zawężone do trybu bez archiwum; Etap 265: −1 w skryptach — pętle broni wyładowczych), projekt własny 66 / 1 / 77 (+1: diagnostyka `OA_E259_KILL`,
+1: test `OA_E261_MSG`), wnioski 0 / 0 / 0
(w dokumentach zostały tylko legendy i liczniki), otwarte „do sprawdzenia” 0. OPEN_QUESTIONS: wszystkie zamknięte (66 — Etap 265). Otwarte pozycje R: brak do Etapu 267; Audyt 4 (Etap 268) — R107–R118; po Etapie 275 Audyt 4 zamknięty (R107–R119 ✅); po Etapie 276 tabela etapów bez 🟡; Audyt 5 (Etap 277) — R120–R125 zamknięte w tym samym etapie.

**Stan oznaczeń po Etapie 274:** uproszczenia w skryptach GDScript i rozszerzeniu 65 (Audyt 4: z 94 — nieaktualne poprawione, przeklasyfikowane na projekt własny / tryb bez archiwum, część usunięta poprawkami R107–R119). **Po Etapie 268:** uproszczenia w skryptach GDScript 84 (−8: oznaczenia historyczne przemianowane na „dawne uproszczenie”, nieaktualna uwaga o celowniku usunięta), w rozszerzeniu C++ 1.

**Audyt 2 (Etap 221) — przegląd oznaczeń portu:** skrypty `godot/scripts/*.gd`: 78 `[uproszczenie]`, 81 `[wniosek]`,
55 `[projekt własny]`; C++: 1 / 5 / 1; dokumenty `docs/*.md`: 119 / 124 / 55 oraz 25 `[do sprawdzenia]`; OPEN_QUESTIONS:
28 punktów bez przekreślenia, z czego 12 nieaktualnych (zamknięte w etapach R — oznaczone ✅ w Etapie 221). Większość
oznaczeń dotyczy trybu bez archiwum gry albo jest zamknięta w dalszej części tego samego komentarza; nowe pozycje
R62–R88 (sekcja „Audyt 2”) obejmują tylko różnice działające z archiwum gry. Nieaktualne komentarze poprawione od razu
(ui_assets.gd — AppendText, house_editor.gd — klapa, frontend.gd — paleta karty pilota i okno pojedynku, PAINTROOM.md —
okna, EFFECTS.md — klasy Ia*).

**Oznaczenia stanu:**
- ❌ brak;
- 🟠 projekt własny w miejscu oryginału;
- 🟡 uproszczenie;
- 🔵 wniosek do potwierdzenia w kodzie lub w grze;
- ⚪ pytanie otwarte — nie wiadomo jeszcze, czy port różni się od oryginału (nic nie odczytano ani nie zmierzono;
  używane od Etapu 248 dla pozycji przeniesionych z OPEN_QUESTIONS, do Etapu 260 bez wpisu w tej legendzie);
- ✅ zamknięte.

**Priorytet:**
- **P1** — widoczne dla gracza w kampanii, menu albo trybach z menu;
- **P2** — detal widoczny przy uważnej grze;
- **P3** — techniczne, formaty, dokumentacja.

## 1. Inwentarz oryginału i stan portu

| Obszar oryginału | Stan w OpenAirfix | Dokument |
|---|---|---|
| Menu główne (8 pozycji: piloci, kampania, opcje, napisy, gra wieloosobowa, pokój malowania, edytor domu, wyjście) | ✅ 8/8 (gra wieloosobowa — okno MmMultiplayer, R2 Etap 210; napisy — Etap 84) | PROTOTYPE.md |
| Piloci, profil, medale, zdjęcia | ✅ okna z kodu — Etap 86 (paleta ¤N z kodu — Etap 112; kontrolka tekstu — R5) | SCORING.md, PROTOTYPE.md |
| Kampania: 20 misji, odprawy, wybór samolotu, ekran ładowania, wynik | ✅ 20/20 (R10 zamknięte w Etapie 155) | PROTOTYPE.md, GROUND_UNITS.md |
| Opcje (MmOptions: grafika, dźwięk, klawisze, joystick) | ✅ okno z kodu, Etap 85 (R3) | PROTOTYPE.md |
| Okna (AfWindow: ramki, przyciski, listy, pola) | ✅ z kodu, Etap 86 (R4, R26, R38, R39) | GUI_AFENGINE.md |
| Model lotu, kolizje BSP, pokoje przez portale | ✅ z kodu (R20, Etap 95: siódma sonda, „za wysoko”, „w wodzie”; czynniki f — OQ 65) | FLIGHT_MODEL.md |
| Bronie (9 rodzajów, poziomy techniki 0–4) | ✅ (wybór celu z kodu — R14, Etap 89) | WEAPONS.md |
| AI samolotów, naziemne, okręty | ✅ (R13 — Etap 220: decyzje AI z kodu; statystyka trafień — R61); jeep — prostowanie ✅ (Etap 155) | AIR_AI.md, GROUND_UNITS.md, WATER_UNITS.md |
| Obiekty interaktywne (drzwi, okna, rolety, klapy, windy, tłuczki, palne) | ✅ (R16, Etap 92; impuls klapy bez wpływu — OQ 63) | INTERACTIVES.md |
| Znajdźki, paliwo, punktacja | ✅ | PICKUPS.md, SCORING.md |
| Efekty AfFX (wybuchy, dym, ogień, ślady, woda, odblaski) | ✅ (R15 — Etap 112; rzutniki — Etap 90, mapy światła — Etap 91; śmierć pojazdów, sterowca i lotniskowca — R103, Etap 259; trafiony wrak i chwila Destroy samolotu — R104, Etap 260) | EFFECTS.md |
| Dźwięk 2D/3D, muzyka CD | ✅ (R21, Etap 96: wnioski zamienione na kod); pętle wyładowań — R98, Etap 265 | SOUND.md |
| HUD, radar, komunikaty, okno wyniku, pauza, pomoc | ✅ (okno wyniku z licznikami — Etap 89; ImInfo — Etap 255; pauza — Etap 256; ImMpMessage — Etap 261); podświetlenie odnośnika odprawy — R101, Etap 263 | PROTOTYPE.md |
| Kamuflaże i naklejki | ✅ (R18, Etap 93) | SKINS.md |
| Pojedynek (Dogfight.mode) | ✅ gracze sieciowi jak oryginał (R2, R23 — Etap 210); 🟠 pojedynek z botami bez sieci (klawisz B) — projekt własny | DOGFIGHT.md |
| Pokój malowania | ✅ (klawisze — Etap 83, okna — Etap 86) | PAINTROOM.md |
| Edytor domu (części A–C) | ✅ (klawisze — Etap 83; rysowanie, kolizje i znacznik — R30, Etap 187); przybliżenia — R97, Etap 264 | HOUSE_EDITOR.md |
| Sterowanie z user.ini, mysz, joystick | ✅ wiązania i joystick z kodu — Etap 88 | PROTOTYPE.md (controls.gd) |
| Zrzut ekranu (PrintScreen → `Screenshots\`) | ✅ Etap 88 (R8) | PROTOTYPE.md |
| Gra sieciowa (IPX/TCP, NetServer, lista serwerów) | ✅ zgodna z oryginałem w obie strony (R2 — Etap 210; naklejki — R82, Etap 225); 🟡 bez IPX | DOGFIGHT.md, NETWORK.md |
| Formaty (CCF, GTI, .up, .loc, AFS, chunki) | ✅ konwersja (kolejność pakietów — R34 ✅; pola materiałów — R33 ✅ Etap 182) | FILE_FORMATS.md |

## 2. Lista różnic

### Menu i interfejs
- ~~**R1**~~ ✅ Etap 84 — napisy końcowe z kodu (0x415810 / 0x415a80 / 0x415b30): tła z przenikaniem, przewijane napisy w 9 drgających warstwach, szum, ramka; po ostatniej misji kampanii (threadend 1/3) wersja aliantów / osi (0x406c96). Wyjście: Esc / spacja (Etap 226, R68 [kod]).
- ~~**R2**~~ ✅ Etap 210 (blok 188–210) — gra sieciowa zgodna z oryginałem w obie strony (port jako serwer i klient,
  okno MmMultiplayer, pobieranie poziomu, zdarzenia rozgrywki i obiektów); zostają: IPX [uproszczenie — Godot bez IPX],
  ~~przesyłanie plików naklejek~~ (R82 ✅ Etap 225), pobieranie tylko brakującego poziomu (bez GCCS) — NETWORK.md „Etap 210”.
  Historia: P2 — Gra wieloosobowa przez sieć (IpxClient/IpxServer, NetServer, NetMessage, GadServerList,
  DownloadProgress) nie istnieje; zamiast niej pojedynek z botami. Duży zakres — decyzja użytkownika, czy
  przenosić sieć.
  Decyzja użytkownika (2026-11-28, Etap 158): grę sieciową odtwarzamy **na koniec**, po pozostałych pozycjach.
  Etap 188: rozpoznanie z kodu — warstwy (transport Udp/Ipx, NfServer, NfEvent — 177 kodów zdarzeń, GuiMultiplayer),
  port gry 19400, format datagramu (nagłówek 9 bajtów, pewne z Verified i ponawianiem 1000 ms, zwykłe pakowane, zerwanie
  10 s), typy komunikatów, NetServerInfo 0x9d bajtów [kod]; port: `OaNetUdp` (scripts/net_udp.gd) z tym samym formatem,
  test localhost 14/14; IPX pominięte [uproszczenie]. Zgodność z oryginałem w Wine — dalej: narzędzie `siec_udp`
  (oa_test_mcp 0.3.8, po restarcie aplikacji Claude), bo powłoka urządzenia nie ma sieci hosta (NETWORK.md).
  Etap 189: zgodność transportu z oryginałem w Wine [pomiar] — oryginał pokazuje serwer portu na liście („OpenAirfix
  (v1.10)”, UDP, Dogfight, df_1, 1 / 8; `+0x9c` = 1 → „Online”, adres z `+0x14`), łączy się (Challenge pewny nr 0, Accepted,
  PlayerID potwierdzone) i wysyła pierwsze zdarzenie gry (NfEvent 0x2d EVENT_TYPE_REQID); poprawka portu: Challenge
  pewny z ponawianiem, numeracja klienta od 0 [kod 0x100565d3]; test 15/15. Dalej warstwa gry (NETWORK.md „Etap 189”).
  Etap 190: serwer oryginału w Wine — NetServerInfo i PlayerID (gracz 2) zmierzone; nagłówek NfEvent i klasy dołączenia
  z konstruktorów, sekwencja dołączenia klienta (NfMain 0x10045d30: TYPE_SET / REQID, NAME_SET, 0x15, PLAYER_REQ →
  odpowiedź 0x0d przyjęty / 0x0c ponów, 5 s) [kod]; port `OaNetEvent` (REQID bajt w bajt jak oryginał, test 5/5);
  `siec_udp` 0.3.9 (potwierdzaj, pong, {NUM}) po restarcie aplikacji (NETWORK.md „Etap 190”).
  Etap 191: pełne dołączenie do serwera oryginału w Wine [pomiar] — TYPE_SET, NAME_SET, 0x15, PLAYER_REQ → odpowiedź 0x0d
  (przyjęty) i EVENT_PLAYER_CREATE gracza serwera; odmowa 0x10000009 przy wczytywaniu misji; port `server_accept` /
  `server_reject` bajt w bajt jak oryginał (test 7/7). Dalej przejście do misji (NETWORK.md „Etap 191”).
  Etap 192: z `siec_udp` 0.3.9 dołączenie automatycznie; serwer oryginału pokazuje „oatest przyłączył się do gry.” [pomiar];
  MISSION_REQ potwierdzony bez odpowiedzi, odpowiedź serwera (CONSOLE_VAR netlevel / nl_checksum / gamemode, MISSION_SET)
  z kodu; połączenie zamknięte po kilku sekundach — przyczyna dalej (NETWORK.md „Etap 192”).
  Etap 193: **gra sieciowa w porcie grywalna** — `OaNetGame` (scripts/net_game.gd): serwer / dołączenie z okna pojedynku
  (lista serwerów z Query), transport i dołączenie jak oryginał, rozgrywka (pojawienie, stan ≈ 20 Hz, wystrzały,
  trafienia u właściciela samolotu, zestrzelenia i wynik z serwera, wyjście, ustawienia serwera) [projekt własny: pola
  zdarzeń]; odrzucanie powtórzonych komunikatów pewnych; testy dwóch i trzech instancji (zestrzelenia, wynik po obu
  stronach), regresja 20/20 identyczna. Zostaje: zdarzenia rozgrywki zgodne z oryginałem (gra z klientem / serwerem
  oryginału), przesyłanie poziomów, IPX, okno GuiMultiplayer (NETWORK.md „Etap 193”).
  Etap 194: **klient oryginału w Wine dołącza do serwera narzędzia** (`oa_test_mcp` 0.4.x `siec_serwer`) aż do prośby
  o poziom: synchronizacja 138 typów (REQID → SETID, id serwerowe), TYPE_SET / NAME_SET / 0x15 / PLAYER_REQ → 0x0d +
  PLAYER_CREATE, MISSION_REQ → netlevel / nl_checksum / MISSION_SET „Dogfight”, prośba o `cache\<poziom>.level`
  [pomiar]; protokół przesyłania pliku (0x20000003 / 0x30000005…7) i suma GCCS z kodu; Ping obok komunikatu pewnego
  psuje odbiór klienta oryginału [pomiar]. Port (serwer): baza typów, odpowiedź na MISSION_REQ, przesyłanie poziomu,
  Ping tylko przy bezczynności — test z sekwencją klienta oryginału 11/11. Zostaje: wejście klienta oryginału do misji
  i zdarzenia rozgrywki (0x77 / 0x3f / 0x93). Dalsze próby (oa_test_mcp 0.4.3–0.4.4: po jednym, opóźnienie 20 ms):
  synchronizacja przechodzi, ale po dołączeniu klient nie przetwarza zdarzeń (MISSION_CHANGE bez odpowiedzi) —
  aktualizację sieci woła polecenie `time_set` (0x1004891f → 0x100485a0), wywołujący nieustalony; zapis rozgrywki
  oryginału w Wine na razie niemożliwy, formaty zdarzeń — z kodu (NETWORK.md „Etap 194”).
- ~~**R3**~~ ✅ Etap 85 — okno MmOptions z kodu (0x40cec0 tworzenie, 0x40e9f0 / 0x40dac0 / 0x40da60 / 0x40e7b0,
  `MmOptions.txt`): zakładki Sterowanie (podzakładki Samolot / Uzbrojenie / Różne z listą poleceń i klawiszy,
  „Domyślna konfiguracja klawiszy”, czułość myszy, joystick) i Opcje gry (4 przełączniki, 3 suwaki z przeliczeniami
  zmiennych konsoli); Zastosuj / Ok / Anuluj. Trzecia zakładka „OpenAirfix” → dawne ustawienia portu [projekt własny].
  `scripts/gui_options.gd`, test `OA_OPT_TEST=quit` 12/12. Przebindowanie: klik w wiersz + klawisz (dawny wniosek → Etap 223, R65: z kodu).
- ~~**R4**~~ ✅ Etap 86 — wszystkie okna przez `OaUi.af_window` / `af_button`; ramka prototypu usunięta. Przy okazji
  odtworzone z kodu okna, których port nie miał w tej postaci (pozycje R38, R39).
- ~~**R5**~~ ✅ Etap 164 — Kolory `¤N` w tekstach i kontrolka tekstu okna pilota (OQ 43). Etap 87: ¤3/¤4/¤5 i brak zawijania
  ze zrzutu — zostają inne kody ¤N (jeśli występują) i paleta z kodu Cc.dll.
  Etap 112: paleta z kodu — GtFont::Print (Cc 0x1003ee20): ¤1 0xffffef00, ¤2 0xff4f4f4f, ¤3 0xffafafaf, ¤5 0xffefef00,
  reszta biała; bajty 0x01…0x08 to osiem kolorów podstawowych. ¤5 w porcie poprawiony z 0xffffff00 (pomiar) na
  0xffefef00. Zostaje kontrolka tekstu okna pilota (przewijanie, krok wiersza).
  Etap 117: GadTextbox::AppendText (0x100737e0) odczytany — wiersze po „\n”, zawijanie zachłanne po spacjach z rekurencją,
  bez zawijania lista poszerzana do najszerszego wiersza; `OaUi.wrap_words` zachowuje teraz podwójne spacje i pusty
  wiersz jak oryginał. Zostaje poszerzanie listy bez zawijania [uproszczenie] (GUI_AFENGINE.md).
  Etap 120: listy bez zawijania gra tworzy tylko dla podpowiedzi (GadTextbox 50 × 10, +0x8c) — `OaUi.af_tooltip`
  z najmniejszym rozmiarem 50 × 10 i poszerzaniem do najszerszego wiersza [kod]. Zostaje: przewijanie i krok wiersza
  kontrolki okna pilota (sprawdzone na zrzucie w Etapie 87).
  Etap 164: karta pilota porównana ze zrzutem z Wine (precell) — opis medalu: wiersze, krok i pasek zgodne; poprawione
  kolejność medali i znacznik paska listy medali (GUI_AFENGINE.md „Etap 164”).
- ~~**R51**~~ ✅ Etap 120 (znalezione przy R5) — menu główne nie miało podpowiedzi: oryginał pokazuje po 1 s bez
  zdarzenia tekst punktu pod kursorem (780…787, 0x4083b0 / 0x409760…0x4098e9) [kod]. Port: `frontend._main_tip`,
  test `OA_TIP_TEST=quit` 0 błędów (zrzut `work/pomiary/etap120/mm_tip.png`).
- ~~**R52**~~ ✅ Etap 121 (znalezione przy R51) — czcionka system12 zamiast typewriter: GadText bez czcionki i komunikaty
  misji (NfMission +0x45c) używają typewriter (0x10072f81, 0x1002a8bd) [kod]; system*.fnt nie występuje w plikach gry.
  Polskie litery w podpowiedziach i komunikatach rysują się teraz z polskiej strony typewriter. Znak spoza czcionki —
  kwadrat 4 × 4 jak GtFont::Print (Cc 0x1003f25e) zamiast litery bez ogonka (GUI_AFENGINE.md „Etap 121”).
- ~~**R6**~~ ✅ Etap 115 — ~~Wyciek jednej tekstury GL przy wyjściu z menu~~ ✅ Etap 108 (kursor menu trzymany przez Input —
  zdejmowany w `OaDisplay.quit`). Zostaje: misje headless czasem zgłaszają 1 obiekt ObjectDB przy wyjściu (od Etapu
  ≤ 101, zależne od chwili wyjścia) (OQ 42). Etap 115: to OaMission tworzony na nowo przez rysowanie okien po
  `OaUi.release()` — po zwolnieniu zasobów już nie jest tworzony; 0 wycieków w misjach, pojedynku i menu.
  Etap 117: testy menu (`OA_PL_TEST`, `OA_OPT_TEST`) kończyły się `get_tree().quit` z pominięciem sprzątania (kursor, OaUi)
  — wyciek tekstury GL; teraz `OaDisplay.quit`. `--screen=mmoptions` uruchamia test opcji bez klawisza O.
- ~~**R38**~~ ✅ Etap 86 (znalezione przy R4) — piloci: port miał jedno okno „lista pilotów”; oryginał — MmLogin przy
  starcie i pod „wyloguj” (drzwi; port: wyjście z gry), MmLoginQuit, pytanie o skasowanie, MmNewPilot ze zdjęciem
  z przewijanej listy, MmPilotRoster pod „pilot” (zdjęcie 128×128, medale 45×64 z opisem i dużym obrazem).
  `scripts/gui_pilots.gd`, test `OA_PL_TEST=quit` 17/17. Klawisze okien (dawny wniosek → Etapy 254 / 257: kod + pomiar Wine) (OQ 57).
- ~~**R39**~~ ✅ Etap 86 (znalezione przy R4) — menu w grze: port miał 3 przyciski; oryginał ImStandard (0x405500,
  Input 0x405760) — lista w ramce: 528 „Wznowienie gry”, 487 „Opcje” (MmOptions nad grą), 527 „Restartowanie misji”
  (tylko gra jednoosobowa), 526 „Wyjście do menu głównego”. Okno końca misji — ramka i podokna styl 2.

- ~~**R40**~~ ✅ Etap 87 — układy okien z pakietu języka (Polski nadpisuje MmLogin, MmOptions, MmMultiplayer); port miał
  wartości z Resource na sztywno → `OaUi.layout`.
- ~~**R41**~~ ✅ Etap 87 — okna na środku ekranu (ForceActiveWindow(okno, 1)); port brał położenie z pliku układu
  (MmLogin 7 px za wysoko, MmNewPilot 3 px, okna pokoju malowania nawet 55 px obok).
- ~~**R42**~~ ✅ Etap 87 — przyciemnienie tła 0x7f000000 pod oknami pilotów (+0x3e).
- ~~**R43**~~ ✅ Etap 87 — fokus: przyciski bez fokusu przyciemnione, Tab / Enter, fokus początkowy z konstruktorów.
- ~~**R44**~~ ✅ Etap 87 — menu główne: Esc → MmLogin (port wychodził z gry), napis „(v1.20)”, bez własnego wiersza
  pilota u dołu.
- ~~**R45**~~ ✅ Etap 87 — karta pilota: zdjęcie i duży medal w ramkach, opis bez zawijania (obcięty), pierwszy wiersz
  opisu medalu zaznaczony, szerokość pola 252, kolory ¤3/¤4/¤5 (część R5).
- ~~**R46**~~ ✅ Etap 87 — wysokość wiersza listy 11 px, pasek na wysokość wpisu, znacznik suwaka według zaznaczenia.

### Sterowanie
- ~~**R7**~~ ✅ Etap 88 — joystick z kodu: zakres DirectInput 0…10000 → v ±255 (0x4152df), martwa strefa 20, próg
  zmiany 10, przechylenie znak·min(32, v²/200), drążek znak·min(32, v²/150), przepustnica bezwzględna
  255 − (v + 255)/2 (zdarzenia 0x65 / 0x5f / 0x63, 0x412077…0x4121ee). Myszy w locie oryginał nie ma (pętla wejścia
  0x411c8b — tylko przyciski) — opcja portu wyłączona domyślnie [projekt własny]; „mouse_sensitivity” to szybkość
  kursora menu (AfEngine 0x10046d13). `scripts/controls.gd`, test `tests/controls_test.gd`.
- ~~**R8**~~ ✅ Etap 88 — zrzut ekranu z kodu (0x412260): SysRq (DIK 0xb7, 0x411c5b) albo polecenie „screenshot”
  (F12) → `ScreenShots\Img%05d.tga` od pierwszego wolnego numeru, „Wrote %s.” — port: `user://ScreenShots`,
  TGA 24 bity (`OaDisplay.screenshot`).
- ~~**R9**~~ ✅ Etap 88 — wiązania domyślne z kodu („controls_default” 0x4125d0) = readme wersji demo; user.ini
  instalacji to zapis gracza. Przy starcie: user.ini, a gdy go brak — controls_default (0x4110b1); port tak samo
  (user://user.ini → user.ini gry → tabela). „Domyślna konfiguracja klawiszy” w opcjach stosuje tabelę z kodu.
  P = „pause_toggle” (AfEngine 0x24: pauza bez menu, „Game paused.”).

### Rozgrywka
- ~~**R10** P1 — AxisMission7: jeep doktora wywraca się, misja nie kończy się~~ ✅ Etap 155: pomiar w oryginale
  (Wine, pamięć co 20 ms) — jeep też przewraca się na bok (5 razy w ≈ 330 s), ale wraca na koła po 6.6–7.2 s;
  przyczyna: Update pojazdu 0x10001a40 (raz na sekundę, góra.y < 0.8, na ziemi, mały moment pędu → moment k·m·0.2
  wzdłuż osi Z albo X, k 9…50) [kod], kopnięcia ΔL = 0.5·k co 1.02 s zgodne z pomiarem. Port: `ground_body.gd::
  _righting`, test `OA_GU_TIP`. Misja w porcie kończy się sukcesem od Etapu 151 (247.48 s, jeep nie przewraca się).
  Zostaje różnica jazdy: w oryginale częstsze wywrotki i ≈ 75 s krążenia wokół `doctorpath7` (do porównania z AI
  pojazdu zwykłego, R10b).
- ~~**R11**~~ ✅ Etap 167 — Bez archiwum gry: kolizje z siatek, drzwi 95°, jeden aktor na model bazy (mission_game.gd 411,
  1094, 2008) — tryb awaryjny, z `--game` wierny.
  Etap 167: kolizje bez archiwum już z BSP oryginału (`converted/collision/<świat>.json`, od Etapu 37 — opis był
  nieaktualny); graf pokoi AI z portali CCF zapisanych w tym pliku (`portals`, eksport `export_world_collision.gd`)
  zamiast przybliżenia z `doorway_*`; kąt drzwi z `ins3_param` modelu poziomu (pole +0x80 INS3) zamiast 95°; aktorzy
  baz z hierarchii w extras modelu (ccf2gltf ≥ 0.5.0) — gałąź „jeden aktor” tylko dla starych konwersji. Pięć misji
  z bazami bez archiwum (AM4, AM9, AxM2, AxM7, AxM10) — czasy i dzienniki jak z archiwum
  (`work/pomiary/etap167/bez/`).
- ~~**R12**~~ ✅ Etap 184 — P2 — Pokój wyzwalaczy bez aktora z pokojem BSP z prostopadłościanów (mission_game.gd 770; OQ 22).
  Etap 111: pojazdy naziemne i pływające śledzą pokój przez portale (`world_trace_portals`), więc `actor_room` ma pokój
  BSP dla wszystkich pojazdów. Obiekty INS3 w oryginale biorą pokój z `CcSrtNode::GetRoom` (pole +0xf4, AfEngine
  0x1002b3e3) [kod]; port — z gałęzi Rooms/<pokój>. Różnica zostaje dla węzłów poza pokojami (axis_5: `mailbox1`,
  `fire_livingroom` → przybliżenie `frontyard`). Etap 112: węzły spoza pokoi należą do listy +0x18 świata — ich
  pokój to CcWorld, nie CcRoom (CcNull::SetRoom 0x1000fed0, CcWorld::GetNextGlobalNull 0x10011840) [kod; → Etap 119].
  Etap 119: węzły spoza pokoi mają w porcie pokój świata `@world` (29 węzłów w 20 misjach, m.in. `fire_livingroom`,
  `elevator_garage`, `mailbox1`) — porównania pokoi nie zachodzą jak w oryginale (zgniecenie podnośnikiem 0x1000f298),
  AI do celu w świecie leci wprost (GetNextLink = 0, AirCraft 0x1000b2bf) [kod]. Regresja 20/20 bez zmian czasów.
  Zostaje: pokój pocisków w salonie AM5 z `room_of` (OQ 22) i wyzwalacze z prostopadłościanów dla aktorów bez BSP.
  Etap 163: pokój pocisku przy wystrzale = pokój właściciela (Projectiles.type 0x10006ce1, 0x10007ea3, 0x100091c3,
  0x1000bcd3), podpociski kasetowe — pokój rodzica (0x1000877e) [kod]; OQ 22 dla pocisków ✅. Zostają wyzwalacze
  z prostopadłościanów dla aktorów bez BSP.
  Etap 183: pokój obiektów domu z pola room CcNull (CcRoom::LoadSceneCcf: szukanie po kluczu 0x100222d0, świat tylko bez
  trafienia) [kod] — ccf2gltf 0.7.3 `extras.ccf_room` (2408 / 2408 węzłów ma pokój); obiekty interaktywne z IAOB i świata
  dostają pokój jak AfInteractive::GetRoom (+0x110 → +0xf4). **Sprostowanie Etapu 119:** węzły „spoza Rooms/” (`mailbox1`,
  `fire_livingroom`, `elevator_garage`…) nie są węzłami świata — mają pokój; `@world` zostaje tylko dla klucza bez pokoju
  (w danych brak) i trybu bez archiwum. Ciała kolizji obiektów domu należą teraz do swoich pokoi (wcześniej indeks −1 —
  wszystkie pokoje); regresja 20/20: AM7 81.52 → 102.82 s (inne rozbicie wraków Junkersów, kolejność znajdziek przejścia
  testowego), AxM8 313.58 → 313.72 s (podnośnik `elevator_garage` w pokoju `garage`). Zostają części baz (GuAllyBase /
  GuAxisBase): pokój z `room_of` — pokój węzła części (+0xf4 po kopii szablonu) do pomiaru w Wine.
  Etap 184: części baz — GetRoom bazy (AfEngine 0x10001240) zwraca `+0xf4` węzła części (`+0x568`, GetNullByName) [kod];
  w AM1 (Wine) węzły części (`$uniqueN`) mają pokój instancji bazy (`kids_room`) [pomiar] — port: `_level_room_of`
  instancji. Diagnostyka `OA_ROOM_FALLBACK`: żaden aktor nie bierze już pokoju z prostopadłościanów (`room_of` zostaje
  dla punktów bez pokoju zdarzenia i trybu bez archiwum). Regresja 20/20 identyczna z Etapem 183 (GROUND_UNITS.md).
- ~~**R13**~~ ✅ Etap 220 (logika AI z kodu, decyzje 45/45; statystyka trafień → R61) — P1 — Etap 89: pokoje AI i celu z BSP (CcPosition::GetRoom zamiast prostopadłościanów), wybór
  przejścia z remisem po kolejności nazw (AfAIrouter), AIDisablePath / AIEnablePath (DisableLink / EnableLink —
  AxisMission3). Zostaje: pamięć wyników DFS BuildPaths (0x10038080) nierozebrana do końca, wolne miejsce
  prowadzącego (air_ai.gd 201), rozbicia botów (OQ 44).
  Etap 116: BuildPaths odczytany — leniwy pełny przegląd w głąb z granicą kosztu, pamięć `next`/`cost` 64×64, wynik
  zmieniany tylko przy mniejszym koszcie (remis: niższy indeks = wcześniejsza nazwa); port zgodny dla pełnego
  przeglądu, różnica możliwa tylko przez wyniki cząstkowe z pamięci (dawny wniosek → Etap 228, R80: BuildPaths z pamięcią z kodu) (AIR_AI.md „Etap 116”). Zostają: wolne
  miejsce prowadzącego, rozbicia botów (OQ 44).
  Etap 121: miejsca w szyku z kodu — Flock / Unflock (0x1000c610 / 0x1000c650) to bajty i licznik, zwalniane tylko
  przy rozłące pokojów; śmierć skrzydłowego miejsca nie zwalnia, utrata prowadzącego zeruje skrzydłowego bez Unflock
  (AIR_AI.md „Etap 121”). Zostają rozbicia botów (OQ 44).
  Etap 163: po trwałych sterach AI rozbicia botów 42 z 50 zniszczeń (wcześniej 26 z 33) — bez strojenia; porównanie
  z oryginałem możliwe dopiero przy grze sieciowej (R2), więc R13 czeka na blok R2.
  Etap 210 [pomiar przez sieć]: serwer oryginału — boty przez 234 s 4 zestrzelenia stojącego klienta, 0 rozbić; port
  w tym samym układzie — 168 s, 0 zestrzeleń, 2 rozbicia. Różnica potwierdzona; dalej przyczyna (celowanie / unikanie).
  Etap 211: (1) port trafia stojący cel — 3–5 trafień MGun po 3 pkt na przebieg (`OA_SHOTLOG`); „0 trafień” z Etapu
  210 to zła nazwa w filtrze logu. (2) Logika lotu AI sprawdzona z kodem jeszcze raz (sufit / podłoga 0x1000c325…,
  unik 0x1000beb0…, półszerokość wachlarza +0x440 = 0.1·√(hx² + hz²) z OBB GetOBB 0x10007670) — zgodna; pola
  +0x780/+0x784 tylko blokują się nawzajem (bez wpływu na stery). (3) Brakowało współczynnika ciągu +0x568 [kod]:
  zderzenie odejmuje (Σc⁴/n)·0.5 (0x100081dc), odbudowa rand()·dt/32767 do 1 (0x10003d36) — dodany do OaAircraft;
  Mustang w łazience ginie po 157 s zamiast 99 s, mediana prędkości (ścieżka TRACK port↔port) 1.93 j./s, oryginał
  1.67 (było 2.34). Zostaje: bot strzela rzadko (10 pocisków na przebieg, oryginał ok. 8 serii w 60 s) i dalej
  rozbija się o ściany łazienki — przyczyna nieustalona (do sprawdzenia: AI oryginału odczytem pamięci).
  Etap 212 [pomiar pamięci serwera oryginału]: pomiar Etapu 210 był skażony — klient portu na komputerze z joystickiem
  latał z gazem osi 0.57 i sam się rozbijał (`OA_NO_JOY` w teście). Oryginał też się rozbija (Mustang ginie „przez
  ścianę” po ok. 9 min, Bf109 po 52–73 s). Różnica z kodu: skan celów po 2 aktorów na postrzeganie i atak jako zadanie
  10 s (0x10009ea0…0x1000a346, AfAItask::Refresh 0x10037360) — port atakował bez przerwy; poprawione. Port w tym samym
  układzie: Mustang żyje 600 s (78 pkt z otarć), Bf109 ginie po 40 s. Zostaje: kolejność listy aktorów i pociski
  jako aktorzy listy [uproszczenie]; częstość otarć portu ok. 2× większa niż w oryginale ~~[do sprawdzenia]~~ (→ Etap 214: obrażenia ze zderzeń tylko z graczem-właścicielem).
  Etap 213 [pomiar]: prędkość i nurkowanie zgodne; zdarzeń obrażeń od otarć port ma ok. 10× więcej (9 epizodów / 157 s
  wobec ok. 2 / 383 s), przeszkody w przegródkach wykrywa bliżej (mediana 0.75 j. wobec 1.25 j.); wachlarz, ster
  wysokości, unik, sufit / podłoga ponownie zgodne z kodem — przyczyna poza logiką AI (odpowiedź samolotu na unik albo
  geometria kolizji) (dawny wniosek → Etap 214: obrażenia tylko z graczem-właścicielem [kod + pomiar]); diagnostyka `OA_AI_THINK` po wszystkich blokach sterów.
  Etap 214 [kod + pomiar, zapis 100 Hz]: uniki Mustanga odtworzone w porcie z tego samego stanu (`tests/_replay.gd`,
  stery z zapisu) — 14 odcinków po 2.4 s zgodnych do 0.02–0.21 j. i ≤ 10°, z uderzeniami w ścianę (licznik sond `+0x5e4`
  z zapisu); model lotu i zderzeń zgodny. Przyczyna różnicy otarć: obrażenia i spadek ciągu ze zderzeń ze światem tylko
  przy graczu-właścicielu `NfActor +0x84` (0x1000804b, 0x100083e5) — boty i samoloty skryptu mają 0 [pomiar], port
  liczył je wszystkim; poprawione (`player_owned`). Znak steru: pole portu = −`+0x448` — poprawiony stan sieciowy
  0x1000000. Zostaje: pętla zamknięta (pilot AI portu od tego samego stanu AfAI) i rzadki ogień.
  Etap 215 [kod + pomiar]: pilot AI portu od pełnego stanu AfAI z zapisu — postrzeganie 24/24, decyzje (liczby całkowite
  sterów) 24/24 identyczne z oryginałem; pętla zamknięta 19 × 3 s: mediana 0.095 j. po 3 s (wcześniej 0.53). Poprawione:
  myślenie co 9 kroków pojazdu (0.108 s, AfAI::Refresh 0x10036520 w kroku 0x1001c453) i stery jako liczby całkowite
  (AfVehicle 0x1001e478…, GetRelative 0x10037100, obcięcie). `+0x7c4` = tylko samoloty własnej drużyny (nie pokój).
  Zostaje: ogień bota z celem w zasięgu (w zapisie bez celu) i lista aktorów skanu (port 15, oryginał ok. 12).
  Etap 216 [kod + pomiar]: `+0x7c4` = pomijanie wrogich samolotów (vtable+0xe4 IsAirCraft; tylko bombowce AM4 / AxM5 /
  AM9) — sprostowanie Etapu 215; lista skanu = lista silnika od najnowszego (konstruktor NfActor 0x10025f70; w pamięci
  serwera: klient, samoloty, obiekty Ia — bez znajdziek, broni, ogonów); aktor w promieniu 8 j. kończy krok skanu,
  szyk w kroku skanu (port: osobna pętla — usunięta); atak ze skanu jako bieżące zadanie trwa 30 s (pomiar 30.0 s,
  AfAItask::Refresh 0x10037360 — port miał 10 s). Zostaje ~~[do sprawdzenia]~~ (→ Etap 217: Mustang): kto strzelał do klienta (Mustang czy
  Bf109) — zapis obu botów z jednym zegarem.
  Etap 217 [kod + pomiar]: AIControls z kodu (wartości ±100 od AfAI `+0x3a4`, ogień = kontrolka 5); w ataku Mustanga
  na stojącego klienta ogień przez jedno myślenie przy cos 0.971 (próg 0.96 zgodny), 2 trafienia MGun po 3 pkt; duże
  obrażenia klienta to zderzenia z Mustangiem (tylko pojazd z właścicielem `+0x84`) — sprostowanie Etapu 216; atak
  30.0 s potwierdzony, w porcie 29.9 s. Zostaje: zapis pełnego stanu AfAI w czasie ataku do porównania serii portu
  (do stojącego gracza ok. 9 myśleń) w pętli zamkniętej.
  Etap 218 [kod + pomiar]: test decyzji w ataku z celem (45 myśleń z zapisu pełnego stanu AfAI): ogień 45/45;
  stery 12/45 → po poprawce 38/45 w tolerancji ±1 — bok celu z poziomego, znormowanego „prawo” (AirCraft
  0x1000a379…, port miał pełny wektor 3D); testy Etapu 215 bez zmian (24/24, pętla identyczna); regresja 20/20, nowa
  baza czasów. Zostaje: faza myślenia oryginału (odstępy 0.108 / 0.120 s — dt AfAI::Refresh) ~~[do sprawdzenia]~~ (→ Etap 219: co 9 kroków).
  Etap 219 [kod + pomiar]: myślenie ściśle co 9 kroków (926 myśleń, średnio 0.1080 s; „0.120 s” to próbkowanie —
  próbka zapisu niesie 0–2 kroki gry); kolejka zadań w ms (ftol(+0x344·1000) = 108, 0x10036547 / 0x10037710 /
  0x10037360): zadanie ataku ze skanu bieżące dopiero w następnym myśleniu (zapis: 13.41 → 13.52 s, 278 myśleń);
  lotki i ster wysokości zerowane na początku każdego myślenia (AirCraft 0x1000a4a4…); kolejność kroku AfVehicle —
  Physics (siły, sondy, flaga ziemi `+0x464`) przed zderzeniami (0x1001bb49 / 0x1001befe), port miał odwrotnie; cel
  testu 218 stał 0.07 j. obok kukły z zapisu — poprawione. Test decyzji w ataku 45/45 (stery i ogień), testy 214 / 215
  bez zmian, pętla zamknięta w ataku: odcinek 22 s zgodny 6 s (Δ ≤ 0.22 j.); regresja 20/20, „przez ścianę” 6 (było 10).
  Etap 220 [pomiar + kod]: ocena przez sieć w tym samym układzie (A_Clean_Fight, samoloty skryptu jako boty, stojący
  klient portu). Oryginał: Bf109 „przez ścianę” ok. 110 s, Mustang ok. 375 s, klient trafiony raz (Etap 212: Bf109 52–73 s,
  Mustang ok. 560 s). Port (4 ziarna, 420 s): Bf109 zawsze 91.35 s, Mustang 148 s / 199 s / żyje ×2, trafienia 0 / 5 / 11 / 12.
  Rozbicia botów są też w oryginale (OQ 44 ✅); wynik po minutach chaotyczny w obu grach. Ziarno MSVCRT rand() z zegara /
  `--seed` jak srand(timeGetTime()) (0x41609e) — dla botów bez wpływu. R13 zamknięte co do logiki; częstość trafień → R61.
- ~~**R14**~~ ✅ Etap 89 — wybór celu był już z AfWindow::Refresh (Etap 71, weapons.targeting_step); poprawiony pokój
  strzelającego w teście widoczności (BSP zamiast prostopadłościanów); nieaktualny opis „uproszczenia” usunięty.
  Zostaje tylko ukrycie celownika przy innych kamerach [uproszczenie]. Etap 114: AfWeapon::RenderCrosshair (0x10024120)
  nie sprawdza rodzaju kamery — chowa celownik tylko przy aktywnym oknie AfWindow (NfMain+0x67c), niewybranej broni
  (+0x119), bez właściciela / kamery [kod]; port rysuje go teraz przy każdej kamerze, poza menu w grze. Wywołujący
  (vtable+0x74) nieodczytany.
- ~~**R15**~~ ✅ Etap 112 — Efekty (effects.gd). Etap 90:
  - ✅ rzutnik CcProjector z kodu (`projector.gd`): ślady AfImpactMark i zmarszczki FxWaterSplash na trójkątach pokoju
    (BSP oryginału) z teksturą według materiału; poprawiony rozmiar (półwymiar, ślady były o połowę za małe);
    pokój zdarzenia z pocisku (OQ 29, OQ 61);
  - ✅ (już wcześniej, opis był nieaktualny) fala bomby atomowej — Etap 63/66; rykoszet z obiektami Ricochet.ccf —
    Etap 60 (samo światło tylko bez archiwum gry);
  - ✅ Etap 91: CcLight z mapą af_lightmap_1 — warstwa na wielokątach pokoju z kodu (0x1001fdd0, 0x1001eb20),
    opcja `option_lightmaps` (OQ 62);
  - ✅ Etap 112: znaki obrotu kopii IaBreakable i odłamków szyby z wzorów kodu po odbiciu osi z (Rx(+a), Ry(−a),
    Rz(+0.66·dt·S); szyba — osie świata, Rx/Ry/Rz(+0.9/+1.1/+1.3·σ)); wcześniej odwrócone znaki y i z (EFFECTS.md).
- ~~**R16**~~ ✅ Etap 92 — zgniecenie przez podnośnik odcinkiem PhLine po BSP jak w kodzie (0x1000f210:
  bez portali, z obiektami dynamicznymi, właściciel trafionego obiektu = podnośnik); odłamki szyby w układzie węzła
  okna, szablon bez skalowania do szyby (0x10014f40). Impuls wybuchu dla klapy strychu (0x1001207b) zostaje
  pominięty — zmiana rzędu 1e-4 rad/s [uproszczenie bez wpływu] (OQ 63).
- ~~**R17**~~ ✅ Etap 89 — GadCounter z kodu (0x1006cb70…0x1006d15b): bębny cyfr z `digits` (11 px), krok co 10 ms
  (ftol(0.008·różnica) ± 3), sprężyna 0.97 / 0.1, tła scorebar_* / calcbar_*; okno wyniku: wiersze dodawane po kolei
  (0x4069c0, gdy licznik poprzedniego skończy), wiersz „liczba × punkty = razem” z Affect → wynik misji → wynik
  całkowity (od SCOR sprzed misji). `OaUi.Counter`, `OaUi.af_counter`.
- ~~**R18**~~ ✅ Etap 93 — naklejki i warstwy rzutnika rysowane jak RenderLayerPolys (Cc 0x1001f8f0): ·0.998
  w układzie kamery zamiast odsunięcia wzdłuż normalnej, alfa (1 − w)·natężenie z odcięciem strony w < 0, kolor
  warstwy bez oświetlenia; poprawiona oś Z projektora naklejki (odbicie z). Zostaje: osobna siatka zamiast
  CcTexLayerReference (OQ 64).
- ~~**R19**~~ ✅ Etap 94 — śmigła w locie z kodu (AirCraft.type: rekordy 0x10002a73…, obrót dt·rpm·120/(1 + 0.3·i)
  przy zdrowiu > 0, przenikanie łopaty / tarcza f = min(1, (rpm − 0.1)·3) — 0x1000689b…); wcześniej port nie
  obracał śmigieł w locie. Owiewki: brak odwołań w kodzie — obie zawsze widoczne (OQ 5, 6 zamknięte).
- ~~**R20**~~ ✅ Etap 163 — Model lotu. Etap 95: przegląd wniosków — większość to nazwy osi / ról (bez wpływu na obliczenia);
  poprawione z kodu: odcinek siódmej sondy (0, 0.75, 0) zamiast (0, 0, 0.75) (błąd odczytu push), dodane siły
  „za wysoko” (+0x466: −5ec·m, zerowanie pędu x/z) i „w wodzie” (+0x465: +5f0·m) z flagami z odcinka ruchu.
  Zostaje: postać czynników f w krokach 5, 8, 9 (bez dekompilatora, OQ 65).
  Etap 97: nagranie lotu w oryginale działa — `path_record` / `path_stop_record` zapisują `game\missions\path.dat`
  (pozycja i obrót co 0.1 s czasu gry, `tools/pathdat.py`), mysz Wine działa małymi krokami względnymi (OQ 58).
  Dwa przejazdy AlliedMission1 zgodne między sobą do 0.01 j. (rozbieg) / 0.1 j. (po zderzeniu). Rozbieg portu
  zgodny (drzwi przy 8.5 s, 2.18 vs 2.23 j./s), różnice → R47, R48.
  Etap 163: OQ 65 zamknięte — czynnik `f = (1 + 0.5·max(v_z, 0))·sterowność` (0x100043d4…0x10004409, Etap 36, sprawdzony
  ponownie) i krok 9 (0x100049b1…0x10004d31, Etap 29) są w porcie z kodu; opis kroków 8–9 w FLIGHT_MODEL.md poprawiony.
- ~~**R21**~~ ✅ Etap 96 — wnioski dźwięku sprawdzone z kodem: `%d` = poziom + 1 (0x10003200); próbki Tesli /
  działa cząsteczkowego z rolami eject / engine / impact (port miał zamienione role i promienie); dźwięk strzału
  jednostek naziemnych z typu amunicji (stanowisko działa → cannon4); przepustnica pojazdów z kontrolek AI;
  komunikaty bez dźwięku (Message_short / Message_multi nie występują w kodzie — usunięte z portu); frontend gra
  tylko na ekranie wyboru misji (bez dźwięku najechania, menu głównego i okien AfEngine); `cd_play 2` = menu główne.
  Zostaje: długość pętli wyładowań i dźwięki odprawy (OQ 66).
- ~~**R47**~~ ✅ Etap 160 — Zderzenie czołowe z drzwiami (Etap 97, pomiar `path.dat`): oryginał w 0.1 s po kontakcie obraca
  się w odchyleniu o +0.4 rad i przechyla, po czym odlatuje z przechyłem ~100°; port pcha drzwi ~0.35 s (kontakty
  OBB co krok), potem sondy skośne 5 i 6 trafiają drzwi i ich momenty stawiają samolot pionowo (nos_y = 1.0) —
  wspina się po drzwiach. Do ustalenia z kodu: punkt przyłożenia impulsu OBB / tensor bezwładności (OQ 67).
  Etap 98: łańcuch kątowy (tensor, impuls, całkowanie, ApplyForce) zgodny z portem; to ściana `walls_kid`, nie drzwi.
  Trop: zwrot normalnej w osi normalnej SAT (Cc: zapisana normalna do pokoju, port: przeciwna) — eksperyment
  `OA_CC_NORMAL=1` częściowo zgodny; do potwierdzenia pole +0x38 (`PhMesh::GetCollisionList`).
  Etap 99: trop normalnej obalony na danych; przeniesiona bramka wykrywania zderzeń samolotu z kodu (licznik +0x414 —
  wykrywanie i odcinek „przez ścianę” tylko co ~3 kroki przy 3 j./s) — rozbieg do ściany zgodny do 0.02 j. Zostaje
  wynik zderzenia (port 9/12 zniszczeń po postoju, oryginał 2/2 przeżył).
  Etap 100: sondy po kontakcie (+0x5e4 = 250, AirCraft 0x10008051) z kodu; oryginał deterministyczny (3 przejazdy —
  ta sama trajektoria), rozrzut portu to skutek R48. Zostaje: port po postoju wspina się, oryginał opuszcza nos —
  najpierw R48 (ten sam stan przed zderzeniem).
  Etap 101: po poprawce wysokości (R48) port przy ścianie ginie „przez ścianę”: w takcie wykrywania (co 4 kroki)
  głębokość 0.176 i SAT wybiera oś krawędziową — korekta w dół przez podłogę kids_room. Do sprawdzenia wybór osi przy
  dużej głębokości (`GetCollisionAndBestFree`).
  Etap 102: SAT (0x10032e10) sprawdzony do końca — wybór trójkąta o największej głębokości (+0x40), osie krawędziowe
  z normowaniem i zwrotem jak w porcie; korekta w dół jest zgodna z kodem dla stanu portu. Dodany brakujący blok A
  AfVehicle (0x1001bc7f…0x1001bed2: odcinek środka w każdym kroku → cofnięcie o połowę do trafienia i wykrywanie
  w tym kroku). Zostaje: stan bryły przed taktem uderzenia (obrót / wysokość po pierwszym kontakcie).
  Etap 103: przyczyna znaleziona w kodzie — OBB samolotu jest obrócony o 45° wokół osi „góra” (GetOBB 0x10007670,
  `CcMatrixRot::RotateByVector(góra, π/4)`); port miał bryłę bez obrotu. Po poprawce samolot przeżywa uderzenie
  i zostaje przy ścianie jak oryginał (x 3.4…3.6); zniszczenia przy różnych postojach 3/6 (wcześniej 9/12). Zostaje:
  kierunek obrotu po uderzeniu zależy od znaku pochylenia przed kontaktem (port +0.011, oryginał −0.015 rad) — rozbieg.
  Etap 148: pomiar powtórzony na obecnym porcie — po uderzeniu oba samoloty odbijają się w tył i wznoszą, ale oryginał
  opuszcza nos (−0.23…−0.47), port podnosi (+0.3…+0.65); przy kontakcie port ma nos −0.63, oryginał −0.13
  (FLIGHT_MODEL.md „Etap 148”).
  Etap 149: rozkład masy samolotu ponownie zgodny z kodem (bloki 0.375·m, cząstka 0.125·m w (0, 0, 0.1), 1/12);
  po uderzeniu port obraca się w kursie i przechyle 3–4× szybciej niż oryginał (oryginał zostaje przy ścianie, kurs
  +0.4 i przechył −1.0 w 1.5 s) — główna różnica R47; pierwszy kontakt portu: dolny narożnik, impuls 286, ω 24 rad/s.
  Etap 152: zapis 100 Hz z pamięci oryginału (rozbieg bez sterów, gaz 0 od 7 s): kontakt przy x 3.41, p_x 239 → 127
  w 30 ms, L_y 6.0, kurs +1.6 rad w 0.36 s (FLIGHT_MODEL.md „Etap 152”); porównanie z portem przy tym samym stanie — dalej.
  Etap 159: port z harmonogramem sterów zapisu oryginału — rozbieg i pierwszy styk zgodne (x 3.125 / 3.127); bramka
  `+0x414` ponownie z kodu (0x1001bc29…: +max(1, ftol(|v|²)), v na początku kroku, bez uśpienia) — port zgodny. Przy
  1.83 j./s wykrywanie co 7 kroków; faza naturalna portu o 3 kroki późniejsza (wejście w ścianę 3.509 zamiast 3.445).
  Przy fazie ustawionej jak w oryginale (`OA_AIR_LOG_GATE`) korekta i odpowiedź zgodne przez 0.57 s zapisu (kąty
  ≈ 0.1 rad, położenie 0.04 j.) [pomiar]; różnice z Etapu 149 to faza bramki i punkt styku (→ Etap 160 [pomiar]), nie fizyka
  uderzenia. Zostaje dłuższy zapis oryginału z licznikiem (`oa_test_mcp` 0.3.5 `pola`, po restarcie aplikacji) — czy
  późniejsze wznoszenie / zawisanie portu też jest zgodne; bez zmian w porcie (FLIGHT_MODEL.md „Etap 159”).
  Etap 160: dłuższy zapis oryginału z licznikiem `+0x414` (`oa_test_mcp` 0.3.5): licznik rośnie jak w kodzie i porcie;
  dwa przebiegi oryginału różnią się fazą (wykrycie przy x 3.526 zamiast 3.445) — rozbieg portu leży między nimi.
  Port z fazą dobraną do zapisu odtwarza 7 s po uderzeniu: wzniesienie do y 13.66 (oryginał 13.60), dryf w tył,
  przyziemienie po ≈ 6 s, kąty do ≈ 0.1 rad [pomiar]. Wznoszenie / zawisanie to zachowanie oryginału. Zostaje drobna
  różnica kursu (0.15–0.3 rad po 1 s) i ≈ 1 % prędkości po odcięciu gazu — bez zmian w porcie (FLIGHT_MODEL.md „Etap 160”).
- ~~**R48**~~ ✅ Etap 105 (wysokość — Etap 101, pełznięcie — Etap 105: uśpienie AfVehicle po 2000 ms spoczynku,
  licznik +0x458, AfEngine 0x1001c1cf…0x1001c337 / 0x1001ba9a; port `rest_ms_`); pojazdy naziemne / pływające — Etap 106 (warunek ruchu
  i kontaktu, zerowanie pędu, start 1999 ms). Postój na pasie (Etap 97): oryginał cofa się o 0.036 j. i staje (y 13.196); port toczy się
  0.027 j. do przodu, potem cofa bez końca ~0.04 j./s i stoi 2.1 cm niżej (y 13.175; sonda środka t = 0.777).
  Grawitacja i siły sond są z kodu — do ustalenia powierzchnia pod samolotem i tarcie spoczynkowe (OQ 68).
  Etap 101: wysokość ✅ — oryginał stoi na `strip_LOD2` (siatki LOD z własnymi kolizjami); port: static z `--all-lods`,
  `OaLod` (siatki LOD ukryte, kolizja zostaje), y 13.196. Zostaje pełznięcie ~0.03 j./s w tył.
  Etap 104: pełznięcie wyliczone z wzorów (ciężar wzdłuż kadłuba przy nosie +0.033 → 0.028 j./s); w kodzie sił, sond,
  tłumienia i bramek fizyki AfVehicle brak mechanizmu zatrzymania. Rozbieg zgodny do zjazdu z pasa; dalej oryginał
  traci kontakt sond na 51 kroków (0.61 s) po odbiciu (granica ~5 mm), port nie — skutek warunków początkowych.
- ~~**R53**~~ ✅ Etap 132 (znalezione przy R27) — oświetlenie obiektów w misjach: port oświetlał samoloty, pojazdy i łodzie
  otoczeniem 0.7 i stałym „słońcem” 0.8 [projekt własny]. Oryginał: CcLight pokoju obiektu (AddAffectingLights
  0x10021150; w poziomach bez tekstury mapy — oświetlanie wierzchołków), jasność clamp(1 − (1 − color1)(1 − color2·L)),
  L z LitPoint [kod]. Port: światła pokoi z CCF poziomu (chunk 0x4300, wzorce z pokojem 0 pominięte), shader
  `obj_vertex_light` dla materiałów cieniowanych aktorów `air` / `player` / `ground`, zestaw świateł przy zmianie pokoju;
  geometria domu (wypalone kolory) bez zmian. Regresja 20/20, czasy bez zmian; pojedynek ze skórkami bez błędów
  (skins.gd zna materiał shadera — meta `oa_src`). Zostaje: otoczenie 0.7 / słońce dla siatek poziomu bez wypalonych
  kolorów [projekt własny] i światła efektów (z teksturą mapy) na obiektach — rzutowanie PaintObject nieprzeniesione.
  Etap 137: obiekty domu niepomalowane przy wczytaniu (niestatyczne: klamki, przełączniki, drzwi / rolety z danymi
  węzła — 7–100 siatek na poziom) port oświetlał Godotem (otoczenie / słońce); gra — światłami pokoju od color1 (render
  Cc 0x10017d63…, światła poziomu mają 0xF0B0 → +0x154 i omijają tylko obiekty statyczne) [kod]. Teraz shader
  `obj_vertex_light` jak dla samolotów (`mission_game._setup_runtime_lit`, ccf2gltf 0.6.3 `extras.ccf_runtime_lit`).
  Regresja 20/20 — czasy jak w bazie.
  Etap 138: część materiałów domu (allied_1: 91 ze 140 powierzchni z kolorem — ściany, podłogi, drzwi) Godot importował
  bez `vertex_color_use_as_albedo`, więc rysowały pełną jasność tekstury bez wypalonego światła [pomiar]. Gra zawsze mnoży
  teksturę przez kolor wierzchołka (gtDirect3D COLOROP MODULATE 0x100042da) i nie ma gammy w D3D (SetGamma Cc 0x10006b10
  pusta) [kod]. `OaPrelit.fix` włącza flagę przy wczytaniu domu (misje, pojedynki, edytor). Regresja 20/20 — czasy jak w bazie.
  Etap 139: porównanie ze zrzutem z gry w Wine pokazało, że po Etapie 138 ściany są 2–3× za ciemne. Przyczyny:
  (1) gamma jednak jest — ekran gtDirect3D ma własną metodę +0x28 (0x10003d70: SetGammaRamp, jasność × (0.5 +
  0.015·screen_gamma), domyślnie ×1.25) [kod]; teza Etapu 138 o braku gammy była błędna (pusta metoda z Cc.dll);
  (2) port wyświetlał lin(kolor narożnika) — renderer gl_compatibility nie konwertuje sRGB [pomiar]. Poprawione:
  ccf2gltf 0.6.4, shadery `obj_vertex_light` / `pr_vertex_light`, warstwa gamma `OaDisplay.apply_gamma` (opcja
  „Gamma correction” działa). Ściany, drzwi i listwy zgodne ze zrzutem z gry co do kilku procent. Regresja 20/20.
  Etap 140: instancje (meble, bazy, Ia*, znajdźki) oświetlane jak w grze — statyczne (0xF0B0 → +0x19a) kolorem
  bazowym bez świateł, reszta światłami pokoju (wcześniej otoczenie 0.7 + słońce Godota) [kod]. Modele przekonwertowane
  0.6.4 (geometria identyczna). Podłoga i pas startowy bliżej zrzutu z gry (0.85–0.87 zamiast 1.14–1.22). Zostaje
  ~~[do sprawdzenia]~~ (→ Etapy 141 / 143: zgodny): hangar (ally_base, niestatyczny) i samolot gracza jaśniejsze niż na zrzucie z gry — przednia ściana
  hangaru w grze ciemna, w porcie jasna (kamera startu nie pokrywa się dokładnie, porównanie przybliżone); 3 prymitywy
  domów z `+0x3c` = 0 dalej z oświetleniem Godota [uproszczenie]. Regresja 20/20.
  Etap 141: przyczyna jasnego hangaru — materiały z `+0x3c` = 2 gra oświetla normalną ściany (Cc 0x10019061…), port
  wygładzonymi normalnymi wierzchołków [kod]. ccf2gltf 0.6.5: normalne ścian dla trybu 2; hangar ma teraz płaskie
  cieniowanie jak w grze (czoło ciemniejsze, dach jaśniejszy), obszar czoła 1.55× zrzutu z gry zamiast 2.12× (kamera
  przybliżona). Sprawdzone: baza nie ma flagi statycznej (0xF0B0: 0 z 85 instancji GuAllyBase.ccf), skala obiektów
  1.0 [pomiar]. Regresja 20/20; nowe czasy AM4 146.15, AM5 189.35, AxM7 247.48 — zbiór trójkątów kolizji modeli bez
  zmian, inna tylko ich kolejność po imporcie (potwierdzone podmianą `static/` na 0.6.4: AM4 znów 148.02) [pomiar].
- ~~**R54**~~ ✅ Etap 134 (znalezione przy R53, Etap 133) — kolory narożników siatek domu: gra przy każdym wczytaniu
  poziomu (bajt `NfMission +0x44c` zawsze 0) przelicza je `CcWorld::VertexPaint(true)` → `PaintRoom` → `PaintObject`
  z cieniami BSP [kod]. Odtworzone w `oa::formats::ccf_vertex_paint` (Cc 0x10011bb0 / 0x10007950 / 0x10007cb0 /
  0x10007760); bez cieni algorytm daje kolory zapisane w CCF (29 poziomów, 99.9–100 % narożników < 0.01) [pomiar].
  ccf2gltf 0.6.0 zapisuje domy z kolorami po malowaniu z cieniami; zasłonięcie [uproszczenie]: wszystkie wielokąty
  statycznego BSP pokoju światła z regułą jednostronności z kodu, bez BSP obiektów dynamicznych i przejść promienia
  przez portale. Zgodność cieni z grą nie sprawdzona zrzutem z Wine.
  Etap 135: zamrażanie przed malowaniem z kodu (`CcRoom::Freeze` 0x100218e0: obiekty z dynamicznym BSP bez przodka
  CcNull z danymi węzła stają się statyczne — malowane i w statycznym BSP; pozostałe zasłaniają przez PhLine +0x35);
  biblioteka czyta węzły CcNull z sekcji instancji i ich dane (0x4210); ccf2gltf 0.6.1, domy przekonwertowane ponownie.
  Zostaje uproszczenie przejścia drzewa / portali. Porównanie w Wine nieudane: w tej sesji kursor menu nie reagował na
  ruchy względne (procedura z Etapu 97 nie zadziałała) — do powtórzenia.
  Etap 136: reguła jednostronności PhLine odczytana błędnie w Etapie 134 — zasłania wielokąt trafiony od strony
  oświetlanej (kierunek·normalna BSP ≥ 0, 0x10039398), nie od tyłu; wcześniej niewidzialne bariery podwórek zasłaniały
  słońce (~70 % narożników `allied_7` / `axis_5`). Poprawione w bibliotece, ccf2gltf 0.6.2, domy ponownie; regresja
  20/20 — czasy jak w bazie. Druga próba w Wine: ruchy myszy nie docierają do gry (kursor w rogu, klawiatura działa).
- ~~**R55**~~ ✅ Etap 142 (znalezione przy porównaniu ze zrzutem z gry) — kamera w misji była projektem własnym (FOV 70°
  w pionie, 0.9 j. za samolotem, trzy tryby). Z kodu: FOV 90° w poziomie (NfEngine 0x1003fa35), sprężysta kamera AfVehicle
  (przesunięcie (0, 0.1, −0.75), krok 0.7 co 12 ms, łagodzenie blisko celu, PhLine przeciw ścianom, obrót na pojazd —
  AfEngine 0x1001c469…0x1001d016), `togglecamera` bez zmiennych camera%d zostaje w trybie 0 [kod — błędne, poprawione w Etapie 222 (R63): silnik
  ustawia camera0…2 sam]. Kadr startu
  AlliedMission1 zgodny ze zrzutem z gry [pomiar]. FLIGHT_MODEL.md „Kamera zza pojazdu”. Regresja 20/20 — czasy bez zmian.
  Przy zgodnym kadrze jasność obrazu (port / gra, ta sama gamma): ściany 0.97–0.99, drzwi 0.98, czoło hangaru 1.03,
  podłoga 1.02, kadłub samolotu 1.01, pas 0.92, dach hangaru 0.80 [pomiar `work/pomiary/etap142/wine_vs_142.png`] —
  oświetlenie R53/R54 potwierdzone zrzutem z gry poza dachem hangaru.
  Etap 143: „dach hangaru” to obszar przesunięty o kilka pikseli na granicy jasnego dachu i ciemnego łuku czoła —
  w powiększeniu (`work/pomiary/etap143/hangar_zoom.png`) hangar portu i gry wygląda tak samo [pomiar]; bez zmian w porcie.
- ~~**R56**~~ ✅ P2 (Etap 143–144, znalezione przy porównaniu ze zrzutem z gry) — cień pod samolotem: w grze pod samolotem
  na pasie leży ciemna sylwetka (opcja `option_actorshadows`, domyślnie true; „Dynamic shadows” w opcjach), w porcie
  jej nie było. Sprostowanie Etapu 143: `up_grep` szukał tylko w treści plików — pliki `*shadow.gti` istnieją (66 nazw,
  `Graphics\Models\<typ>\Textures\<typ>shadow.gti`, 64 × 64, czarne z sylwetką w alfie, nos u góry) [pomiar].
  Tekstura `shadowmap` z konstruktora (0x1001ae42…) i tryby `shadows` kamery nie biorą udziału w rysowaniu.
  Algorytm [kod, Etap 144]: konstruktor AfVehicle (0x1001ab7f…0x1001ac14) tworzy CcProjector z teksturą „%sshadow”
  typu → `+0x3c0`; w kroku pojazdu (0x1001d067…0x1001db4e), gdy włączona opcja (+0x134) i pojazd nie jest w wodzie
  (+0x465): D = Σ po światłach pokoju (włączonych +0x155, |d| ≤ zasięg +0x150) d·(zasięg − |d|)/|d|, d = pojazd −
  światło (FDIVRP DE F1 0x1001d192); bez świateł albo bez trafienia PhLine pojazd → pojazd + 4·D̂ — rzutnik wyłączony;
  osie FromDirection(D) obrócone za kursem, półwymiary = rzut OBB pojazdu, początek pojazd − Ẑ·max, głębokość
  4t + 0.5 + max. Port: `mission_game._update_actor_shadows` (BSP pokoju + obiekty poziomu widoczne w danej chwili —
  LOD), warstwa rzutnika z `render_priority = 1` (rysowana po przezroczystym pasie bazy). Zrzut AlliedMission1 zgodny
  ze zrzutem z gry: położenie, kształt i ciemność cienia [pomiar `work/pomiary/etap144/cien_porownanie.png`].
  Etap 145: cień wszystkich pojazdów AfVehicle — pojazdy naziemne i okręty (poza wodą) z półwymiarami bryły modelu
  (`+0x340` z vtable+0x38 modelu, 0x1001b5aa…) [kod], pliki `…Shadow.gti`; przezroczyste materiały pojazdów rysowane po
  warstwach rzutników; cienie pomijane bez okna i odświeżane tylko po ruchu pojazdu [projekt własny: wydajność].
  Etap 146: tryb SetPartial = zwykła alfa (gtDirect3D 0x10004520 / 0x10004550) [kod] — port zgodny; rzutnik pokoju
  maluje w grze tylko obiekty statyczne (`+0x19a`), port — wszystkie widoczne obiekty poziomu (OQ 71).
  Etap 147: położenie cienia na zrzucie potwierdza malowanie pasa w grze; cień w grze jaśniejszy (~2/3 przyciemnienia
  portu) — OQ 72 [pomiar].
  Etap 148: tekstura i wzory warstwy wykluczone; stały stosunek 0.67 — mnożnik całej warstwy (OQ 72).
  Etap 151: OQ 72 ✅ — pola rzutnika cienia odczytane z pamięci gry (tryb 3, kolor 1, natężenie 1, półwymiary,
  głębokość jak w porcie), alfa (1 − w)·natężenie potwierdzona eksperymentem z natężeniem 2 / 2.6 / 3.2 [pomiar];
  w porcie cień na skrzyni `mainbox` prześwitywał przez pas z alfą (bez zapisu głębi), gra zapisuje głębię przy
  obiektach (gtDirect3D tryby 2 / 1) [kod] — `OA_ALPHA` z `depth_draw_always`; jasność w cieniu gra / port 0.661 / 0.661.
- ~~**R49**~~ ✅ Etap 156 — AxisMission10 (Etap 106, regresja od Etapu 75): przejście testowe nie kończy się w 500 s (w Etapie 75
  sukces po 277 s). Od ~33 s AI ginie „przez ścianę” (Must1 w entrance_hall, trójkąty 0/1, powierzchnia 0 — 33.9,
  96.6, 169.1 s; Daunt w backyard 126.7 s), skrypt misji i autopilot testu tracą ~200 s (hangar_1 przy 187 s zamiast
  106 s). Nie zależy od Etapu 106 (to samo ze skryptami sprzed zmian). Podejrzenie: zmiany kolizji samolotów
  z Etapów 99–103 (bramka +0x414, odcinki A/B, OBB 45°) — do porównania z oryginałem (lot AI w entrance_hall).
  Etap 107: łańcuch ustalony — Must1 stoi na platformie bazy, AI na ziemi (z kodu) wjeżdża w ścianę hangaru, przy
  |v| < 1.41 bramka +0x414 wykrywa co 21 kroków, głębokość osi „góra” = 0.17 (stała), SAT spycha samolot przez
  platformę, odcinek B niszczy. Nie LOD (OA_NO_LOD_COL), nie OBB 45° (e103pre); z OA_NO_GATE misja kończy się
  (378 s). Bramka jest z kodu — potrzebny pomiar w Wine, czy oryginalne AI wjeżdża w hangar.
  Etap 109: przygotowany pilot testowy `work/gra_kopia/User/Rosters/oatest10.roster` (kopia oatest5, AXMI = 9 —
  odblokowana AxisMission10) do pomiaru; plan: logowanie oatest10, AxisMission10, przelot do entrance_hall, obserwacja
  Must1 od ~28 s (zrzuty / path.dat).
  Etap 110: logowanie oatest10 i start AxisMission10 w Wine działają (gracz w living_room, komunikat o wylocie
  przez piwnicę). Must1 w oryginale pojawia się dopiero po wlocie gracza do hali (`aInHall` → `m_tEnteredHall`,
  `m_locMustangspawn`, odradzanie do zniszczenia bazy), więc obserwacja bez lotu nic nie daje — potrzebny przelot
  gracza do entrance_hall.
  Etap 111: dwie próby przelotu w Wine (oatest10, god mode F8, nagrywanie F2/F3) — sterowanie klawiszami
  przytrzymywanymi z narzędzia jest za gwałtowne we wnętrzu (samolot staje dęba / na plecy w 1–2 s), do hali nie
  doleciałem; „path_playback” nie steruje graczem (0x1002caa4: wynik 0x10039ee0 trafia do zmiennych lokalnych).
  Port (diagnostyka `OA_WT_HOLD`, `OA_TRACE`): Must1 ginie zawsze 5.3 s po pojawieniu się, niezależnie od miejsca
  gracza w holu — przez ~4 s rozruchu silnika (rpm 0.03→0.14) obraca się w miejscu, po zapłonie (rpm 0.77)
  przyspiesza do |v| ≈ 1 i w 0.2 s przechodzi przez `mainbox_col` (x 7.76, z −3.18). Logika misji działa:
  przejście testowe kończy się (445 s; ziarno 3 — 397 s), a jego czas zależy od losowych znajdziek wyrzucanych
  przez kolejne Must1 (rand()%7, AfVehicle 0x10020db1) — patrz R50. Otwarte: czy w oryginale Must1 też ginie.
  Etap 148: AfEngine nie ma polecenia przeniesienia gracza (napisy: tylko „spawn”, god mode) — skrótu do hali nie ma;
  pomiar nadal wymaga przelotu w Wine (sterowanie klawiszami za gwałtowne, mysz nie dociera do gry).
  Etap 151: menu gry sterowane zapisem kursora NfMain `+0x6a0/+0x6a4` (NfMain 0x1c1328 w tej sesji) i kliknięciem bez
  ruchu — logowanie oatest10 i start AxisMission10 działają. Pokój pojazdu = CcSrtNode `+0x110` → GetRoom `+0xf4`,
  czyli `+0x204` obiektu (CcRoom w tablicy co 0x40, kolejność pokoi świata) [kod/pomiar]; położenie w trzech kopiach
  (`+0x194`, `+0x1a4`, bryła `+0x278`), masa `+0x274` = 6, pęd `+0x294`. Pojazd w spoczynku śpi (zapis pędu bez
  skutku). Przeniesienie do hali z przestawionym pokojem: komunikat „Wkraczasz na wrogie terytorium! Zawróć!”, po
  dodaniu gazu gracz ginie (misja przegrana mimo god mode) — kara za wrogie terytorium (mechanizm do ustalenia), Must1
  nie zaobserwowany.
  Etap 152: autopilot przez pamięć (`lot_autopilot`) lata w oryginale po punktach (pętla 10 punktów w AlliedMission1);
  zostaje trasa do hali w AxisMission10 (drzwi salon → hala zamknięte; droga przez piwnicę według komunikatu misji).
  Etap 153: sprostowanie Etapu 151 — „Wkraczasz na wrogie terytorium! Zawróć!” to akcja skryptu `aWrongPlace` przy wejściu
  do upper_hall, z „ostatnim ostrzeżeniem” i zestrzeleniem [kod AFS] (nie mechanizm silnika). door10 = drzwi hala → piwnica,
  zamknięte na brązowy klucz do zniszczenia bazy aliantów. Drzwi salonu otwiera strzał gracza (w kopii gry strzał = P z
  `user.ini`, spacja = następna broń); autopilot wleciał przez nie do hali, `aInHall` zadziałał (obrońca Spitfire atakuje
  gracza i go zestrzelił), ale w dwóch odczytach w hali był tylko jeden samolot AI — Must1 nie zaobserwowany (możliwe szybkie
  ginięcie i odradzanie). Potrzebny zapis wszystkich samolotów co krok i podtrzymanie wytrzymałości gracza.
  Etap 154: pomiar w oryginale rozstrzygnięty [pomiar `work/pomiary/etap154/e154_walka2_*`]: autopilot `oa_test_mcp` 0.3.4
  (strzał w trasie, antykolizja, walka, wytrzymałość podtrzymywana, zapis wszystkich samolotów) przeleciał salon → hala
  i walczył 100 s. Must1 zestrzelony przez gracza w 68.97 s; po 0.36 s skrypt (`aRespawnMust1`) tworzy go pod tym samym
  adresem w (7.19, 0.21, 2.33) [gra]. Oryginalny Must1: stoi ~1.5 s, od ~2 s toczy się w kierunku ≈ (−0.39, −0.92) (x/z),
  oderwanie po ~6 s przy z ≈ −0.3, wznoszenie do y 11 w 13 s, lot do upper_hall, żyje ≥ 30 s z wytrzymałością 100;
  to samo odrodzenie w poprzedniej walce (16.65 s, ≥ 83 s lotu). W porcie Must1 ginie 5.3 s po pojawieniu (obrót
  w miejscu podczas rozruchu, potem `mainbox_col`) — różnica jest w porcie; do sprawdzenia kierunek startu (obrót
  z `m_locMustangspawn_rot`), rozruch silnika AI i kolizja z platformą bazy.
  Etap 156: przyczyna — kierunek samolotów z `CreateActor`. Diagnostyka `OA_AIR_HEAD` pokazała, że Must1 w porcie stał
  przodem do +Z gry (oryginał rusza ku −Z), toczył się więc przy rozruchu tyłem do `mainbox_col`. Reguła z pomiarów
  (gracz — Etap 23, Must1 — Etap 154, Fw190 AlliedMission1 — Etap 33): ruch = R_y(kąt)·(+Z) gry także dla CreateActor;
  port dodawał π tylko graczowi. Teraz `create_actor` obraca każdy samolot o π (FLIGHT_MODEL.md, sprostowanie Etapu 23).
  Must1 w porcie: rozbieg ku −Z, oderwanie po ≈ 5.7 s przy z ≈ 0.3 (oryginał ≈ 6 s, z ≈ −0.3), wznoszenie, 0 przejść
  przez ścianę (wcześniej 13); AxisMission10 kończy się po 390.42 s (wcześniej 461.62). Zostają drobne różnice: oryginał
  stoi ≈ 1.5 s przed ruszeniem i skręca w lewo (−X), port toczy się od razu i skręca w prawo (zależne od celu AI);
  pojawienie się 0.06 j. wyżej niż w skrypcie [projekt własny] (oryginał: y = 0.205 ze skryptu).
- ~~**R57**~~ ✅ Etap 163 (Etap 156, znalezione przy R49) — po poprawce kierunku samolotów AI z `CreateActor` część startów
  z ziemi idzie inną drogą: w regresji nowe przejścia przez ścianę (AM4 Junk2 54 s / Junk3 15.7 s, AM7 Junk6, AM10
  Halebopp, AM3 Dipwit, AM5 Bf01, AxM4–AxM6, AxM9 — po jednym); czasy misji zmienione (np. AM8 296.55 → 358.95,
  AxM9 116.28 → 48.82). Do porównania w Wine start z ziemi Junkersów AM4 (`PI + 1.14`, hol) — czy oryginał też
  ginie / którędy leci.
  Etap 157: pomiar w oryginale (pilot oatest10 z dopisanym `ALMI` = 9 w kopii roboczej; zapis 20 ms Junk1 ze sterami
  i macierzą, pozostałe samoloty co 0.2 s — `work/pomiary/etap157/`): Junk1 toczy się wzdłuż (−0.91, −0.42) =
  R_y(PI + 1.14)·(+Z) (reguła Etapu 156 potwierdzona), gaz 0.498, ster wysokości −1.376 (pełny w górę, reguła podłogi
  na ziemi), uniki na ziemi (gaz 0, lotki ±1.376); **oderwanie przy v ≈ 0.87 j./s** w (3.6, −30.9): nos płynnie
  0.03 → 0.53 w 0.7 s bez uderzenia (pęd ciągły, L małe), potem ster wysokości +0.6…+0.73 (sufit) trzyma nos ≈ 0.45;
  wszystkie trzy Junkersy żyją ≥ 60 s. Port: Junk1 tą samą drogą (≈ 5 s później — opóźnienie startu zapisu oryginału
  nieznane), przy 1.0–1.34 j./s z pełnym sterem w górę **nie podnosi nosa**, dojeżdża do ściany holu (z = −33.5) w 20.7 s,
  uderzenie stawia go pionowo (nos.y 0.9) i wisi przy 0.3 j./s. Myśliwiec (gracz AM4, gaz 1, ster −1.376 od postoju):
  oryginał i port zgodnie — oderwanie ≈ 7.5 s przy ≈ 2.2 j./s, przyrost pochylenia ≈ 0.7 rad/s. Różnica dotyczy więc
  obrotu przy małej prędkości na ziemi (moment ciężaru „przed środkiem masy” k = 0.01·(2 − v) to dawny wniosek → Etap 158 [kod],
  FLIGHT_MODEL.md krok 5; sondy podłoża; pole ciągu +0x568 pominięte) — do ustalenia z kodu.
  Etap 158: siły na ziemi przy małej prędkości sprawdzone z kodem — port zgodny (ciężar z ramieniem 0x10004410…,
  ciąg bez ramienia 0x100045d1…, ster wysokości ·0.008 0x100047e9…, siła boczna 0x10004d60…). Oryginał też nie podnosi
  nosa przy 1.3–1.57 j./s z pełnym sterem; obrót w 12.32 s wywołuje skośna sonda 5/6, której koniec (x ≈ 3.16) sięga
  za ściankę progu x = 3.2 w holu — port przejeżdża ≈ 0.15 j. dalej (koniec sondy x ≈ 3.35), nie trafia i dojeżdża do
  ściany [kod + pomiar, FLIGHT_MODEL.md „Etap 158”]. Przyczyna: droga AI na ziemi (uniki, opóźnienie), nie fizyka obrotu;
  zawieszenie pionowe po uderzeniu → R47. Bez zmian w porcie (bez dostrajania drogi).
  Etap 161: Must1 w oryginale rusza do przodu po ≈ 1.05 s od pojawienia (zapis Etapu 154), port po ≈ 0.3 s
  (po 2 s: −0.02 / −0.13 j.) — to samo ≈ 1 s co dla Fw190 po `AIActivate` (Etap 27). AfAI::Refresh myśli co 0.1 s
  (`+0x340`, 0x10036520) [kod] — nie ono. Odczyt sterów / obrotów Junkersów AM4 od startu misji nieudany (już
  w locie); przyczyna otwarta (AIR_AI.md „Etap 161”).
  Etap 162: przyczyna główna z kodu — kontrolki AIControls są trwałe między myśleniami (konstruktor 0x10036fd0 zeruje,
  AirCraft.type nie zeruje na początku myślenia; na ziemi przy celu na tej samej wysokości gaz nie jest ustawiany,
  0x1000b7f5…0x1000b865), a port co myślenie dawał gaz 100; do tego port podnosił samoloty z `CreateActor` o 0.06 j.
  [projekt własny] i pierwsze myślenie trafiało w gałąź „w powietrzu”. Obie poprawione; Fw190 włączony w pamięci gry
  (`+0x208` = 1) — gaz 0.498, rozruch 4 s zgodne. Must1: postój z gazem 0 i cofnięcie jak w oryginale, ruch od ≈ 1.9 s
  (oryginał ≈ 1.05 s). Zostaje: ≈ 0.8 s różnicy (chwila wyboru celu) i AlliedMission9 w regresji (przejście testowe
  przeskakuje bazę ↔ PuFuel, gracz nie osiada; AIR_AI.md „Etap 162”).
  Etap 163: ≈ 0.8 s to różnica położenia celu (gracz w tym samym pokoju i na tej samej wysokości w przejściu testowym —
  gaz zostaje 0 z kodu; w zapisie oryginału gracz w innym pokoju — gaz od pierwszego myślenia) [kod 0x1000b7f5…0x1000b865 + pomiar zapisu, diagnostyka
  `OA_AI_THINK`]. AlliedMission9: pas bazy opada, oryginał też zsuwa się ze startu [pomiar w Wine]; przejście testowe
  ląduje teraz w kuli lądowania skryptu i czeka na przyziemienie [projekt własny, test] — regresja 20/20.
- ~~**R58**~~ ✅ Etap 181 — P2 (Etap 161, znalezione przy R54; Etap 162 — prawie zgodne) — meble przy tylnej ścianie AlliedMission7 w porcie ciemniejsze niż
  w grze na zrzucie startowym przy zgodnym kadrze (`work/pomiary/etap161/por_AlliedMission7.png`): regał 0.50–0.67,
  wazon 0.29, plakat 0.30 jasności gry; ściany, podłoga i pas zgodne (1.03–1.17). Trop [kod]: kopia obiektu Cc przenosi
  flagi `+0x198…+0x19b` (0x1000e875…), a FreezeAll zamraża też geometrię baz (OQ 71) — część instancji może być
  w grze statyczna i malowana przy wczytaniu, a port oświetla je na bieżąco światłami pokoju albo kolorem bazowym
  (Etap 140). Do ustalenia: które obiekty są zamrożone (odczyt `+0x19a` w pamięci) i skąd ich kolor.
  Etap 162 [pomiar + kod]: NOP skoku w AddAffectingLights (Cc 0x10021177) rozjaśnia meble AM7 (regał 30→60, plakat
  72→103) — zamrożone instancje są malowane przy wczytaniu; port oświetla instancje 0xF0B0 (bez `ccf_paint_mode = 0`)
  światłami pokoju: wazon 1.09, plakat 1.02, stół 0.91–0.98 jasności gry, regał 1.67–1.77 (brak cieni BSP przy
  malowaniu instancji — do zrobienia: malowanie instancji z cieniami jak VertexPaint domu).
  Etap 164: maska zasłonięcia świateł (odcinek światło → wierzchołek po BSP pokoju i ciałach kolizji) dla obiektów
  statycznych — tylko 27 zasłoniętych par w AM7, obraz prawie bez zmian; ciemne wnętrze regału w grze to nie cień
  BSP pokoju [pomiar]. Zostaje: geometria samego obiektu po FreezeAll / normalne malowania (EFFECTS.md „Etap 164”).
  Etap 165: zasłony z trójkątów siatek obiektów statycznych (FreezeAll → statyczne BSP, 0x10021720) i próg 0.1 od
  wierzchołka (0x100081f5) [kod] — ciemne wnętrza regału jak w grze. Pomiar bez gammy portu (wcześniejsze liczby były
  ×1.25 za wysokie): regał 1.51 → 0.73, wazon 1.01 → 0.88, blat 1.05 → 0.85, plakat 0.83, ściana 0.99. Zostaje
  ≈ 15–25 % niedoświetlenia mebli statycznych niezależnie od cieni i filtr flagi +0x19b (EFFECTS.md „Etap 165”).
  Etap 166: bez zmian — blok zajęły R37 (odprawa, okna, HUD); reszta R58 przechodzi do Etapu 169.
  Etap 169: +0x19b = chunk 0xF0B1 instancji (Cc 0x10028fac); FreezeAll bierze do statycznego BSP tylko obiekty
  z +0x19a i +0x19b (0x1002175b…) [kod] — port bierze zasłony ze wszystkich siatek `ccf_static` (w allied_7.ccf 22 z 72
  statycznych ma 0xF0B1 = 0). Do zrobienia: 0xF0B1 w extras ccf2gltf i filtr zasłon, potem ponowny pomiar (EFFECTS.md
  „Etap 169”).
  Etap 171: ccf2gltf 0.6.6 (`extras.ccf_collide = false` dla statycznych bez 0xF0B1; 30 z 235 siatek `static/`) i filtr
  zasłon w misji [kod]; AM7: 2440 → 2437 zasłoniętych par, jasności mebli bez zmian [pomiar] — niedoświetlenie
  ≈ 15–25 % ma inną przyczynę (otwarte; do porównania przy zgodnym kadrze kamery).
  Etap 176:
  - malowanie obiektów zamrożonych także światłami pokoi z portalem do ich pokoju (PaintRoom 0x10007a1d…) [kod];
  - AM7 bez zmian (meble ≈ 0.71 jasności gry);
  - świateł świata w allied_7 brak, skala obiektów 1 — oba tropy wykluczone; przyczyna dalej otwarta.
  Etap 177:
  - normalne wierzchołków liczone przez grę (`CcMesh::RecalcVertexNormals`, Cc 0x10012e90) są normowane: suma normalnych
    ścian w wierzchołku, na końcu ·1/√|n|² (0x10013623…0x1001366a) [kod] — trop „nienormowane normalne” wykluczony;
    meble i tak mają `ccf_paint_mode = 2` (normalna ściany, już w porcie) [pomiar];
  - farba w pamięci gry: AM7 uruchomione w Wine, układ ustalony z kodu (CcPolyPaintTriF vtable Cc+0x4a578, kolory
    float4 w +0x4 / +0x14 / +0x24; obiekt +0x120 siatka, siatka +0x120 / +0x12c wielokąty, wielokąt +0x18 farba) —
    regału nie udało się wskazać w pamięci (zamrożone obiekty nie mają położenia z poziomu; trójkąty statycznego BSP
    w innym układzie niż `position_game`) [pomiar, niedokończone]; do zrobienia narzędzie zrzutu dużych obszarów pamięci
    (odczyt 4 KB na wywołanie nie wystarcza).
  Etap 178: regał odnaleziony w pamięci gry przez dokładne bajty wierzchołka z pliku → tablica wierzchołków → siatka
  (131 wierzchołków, 126 wielokątów) → obiekt (`+0x19a` = 1) [pomiar]; farby wielokątów: oświetlone 0.650–0.660, bez
  światła 0.2 (= color1). Narzędzie `pamiec_zrzut` (oa_test_mcp 0.3.6) zbudowane — porównanie narożnik po narożniku
  z portem po ponownym uruchomieniu aplikacji Claude (EFFECTS.md „Etap 178”).
  Etap 179: porównanie narożnik po narożniku (zrzut sterty AM7 + `OA_DUMP_PAINT` w porcie): wzór PaintObject potwierdzony
  liczbowo (komoda: błąd 0.0000 z lampą z pliku; port / gra 0.98), a różnice regału (0.82) i biurka (0.75) wynikają
  z położenia lampy względem obiektu w chwili malowania — regał odtworzony z błędem 0.0003 przy lampie w (−6.02, 19, 5.50)
  zamiast (−8, 19, 4); efektywne położenie zależy od obiektu (szafka, plakat, gramofon — inne) [pomiar]; reguła — dalej.
  Etap 180: zrzut z Etapu 179 pochodził z AlliedMission2 (profil `precell` ma tylko misje 1–2) — „efektywne położenia
  lampy” były porównaniem gry AM2 z portem AM7, wnioski nieważne. Transformacja malowania z kodu (UpdateWorld 0x1000e440,
  PaintObject 0x10007d00) [kod]; port = gra w AM2 dla 7 mebli (|różnica| ≤ 0.0001) [pomiar]. Ciemniejszy regał w AM7
  (zrzut z Etapu 161 to prawdziwa AM7) zostaje — następny krok: zrzut farby z AM7 profilem `oatest10` (EFFECTS.md „Etap 180”).
  Etap 181: zrzut z prawdziwej AM7 (`oatest10`) — farba portu = gra dla wszystkich mebli pokoju dziecka (≤ 0.0001, regał 378
  narożników) [pomiar]; obraz startowy AM7 z gammą portu zgodny (średnia 56.0 / 56.7; regał 1.13–1.19, ściany 0.84–0.94 —
  przesunięcie kadru) [pomiar]. Ciemniejsze meble z Etapu 161 to stan portu sprzed Etapów 164–176 [pomiar: farba portu = gra w Etapie 181]. Zamknięte.
- ~~**R59**~~ ✅ Etap 162 — radar: w oryginale od startu misji pokazuje zarys pokoju (zielone linie; zrzuty AlliedMission1 /
  AlliedMission7), w porcie tylko plamki i smugę wiązki. Do odczytania z `NfMission::RenderRadar` (0x10031930).
  Etap 162 [kod]: zarys pokoju gracza z chunków `.world` LLST/LDAT (Cc 0x1002e284…), przycięty do koła 60 px, pasy
  2.75 px (0.37, 1, 0.37, 0.5); filtr pięter FLRY dla aktorów z innych pokoi; kolor plamki wg drużyny (+0x8c); znacznik
  gracza ±2 px; zielona smuga; znajdźki z pulsującym pierścieniem (+0x524); skala HUD h/480 (640×480 = 1:1). Zrzut
  AlliedMission1 zgodny z grą (`work/pomiary/etap162/radar_porownanie5.png`).
- ~~**R50**~~ ✅ Etap 111 (znalezione przy R49) — przebiegi testowe nie były powtarzalne: zrzut znajdźki przy śmierci
  losuje `randi() % 7` z globalnego generatora Godota, losowo zasianego (trzy równoległe przebiegi AxisMission5:
  78.7 / 107.2 / 127.8 s). Oryginał też sieje od czasu: `srand(timeGetTime())` (Dogfighter.exe 0x41609e) [kod], więc
  zachowanie gry zostaje; `--seed=N` [projekt własny, test] ustala ciąg — regresja (`par.sh`) biegnie z `--seed=1`
  (trzy przebiegi: 84.82 s każdy). Wcześniejsze „różnice czasu” (Etap 110: 93 → 101 s) to ten efekt.
- ~~**R22**~~ ✅ Etap 130 — Bronie: 8 wniosków (WEAPONS.md); pole +0xe8 pocisku (OQ 21), niestabilny test ParticleBeam (OQ 23).
  Etap 113: trzy wnioski zamienione na kod — porcja znajdźki (vtable+0x48 → AddAmmo 0xdd, Pickups 0x10001848),
  kierunek działka (opis był nieaktualny, Etap 44: 0x100093d5), `+0x8c` amunicji = r² trafienia zbliżeniowego
  (Projectiles 0x1000b650; karabin naziemny r = 0.07) — w porcie dodane trafienie zbliżeniowe dla działek „aa”.
  Zostają: `+0x128` rakiety, `+0x138` / `+0x120` amunicji, `+0x108` / `+0xe8` pocisku, nazwy pól wybuchu ABomb,
  mechanika wyładowań Beam / Tesla.
  Etap 122: `+0x120` amunicji = szybkość obracania modelu za prędkością (AfAmmo 0x10025189…; bomba, ABomb, ParaMine
  k = 0.2, reszta 1) — w porcie `_model_dir`; `+0x138` bez odczytu w kodzie amunicji [pomiar]. Zostają: `+0x128`
  rakiety, `+0x108` / `+0xe8` pocisku, nazwy pól wybuchu ABomb, wyładowania Beam / Tesla.
  Etap 127: `+0x128` rakiety — martwe (zapis tylko w SetTechLevel 0x1000f834…, brak odczytu w Projectiles, AfEngine,
  typach pojazdów i EXE) [pomiar]; `+0xe8` pocisku = PhLine +0x40 — normalna płaszczyzny węzła BSP trafienia (Cc
  0x1003975b, normowanie AfEngine 0x100360e8), zero bez trafienia BSP [kod]; port wysyłał kierunek lotu — teraz
  `bl["hn"]` (OQ 21 zamknięte). Zostają: `+0x108` pocisku, nazwy pól wybuchu ABomb, wyładowania Beam / Tesla.
  Etap 128: `+0x108` pocisku = „w wodzie” (NfProjectile::IsInWater 0x10003e50; ustawiane przez DetectCollisions
  0x100362b2 przy wielokącie materiału 15) [kod]; port zgodny poza bombami kasetowymi — oryginał nie tworzy ich po
  wpadnięciu bomby do wody (0x10008704), port tworzył — poprawione. Zostają: nazwy pól wybuchu ABomb, wyładowania
  Beam / Tesla.
  Etap 129: pola NfEventExplosion z odbiorcy FxABombExplosion (0x10005260): +0x11 położenie, +0x1d v, +0x29 pokój,
  +0x2d twórca (atakujący w NfEventDamage), +0x31 R, +0x35 Q (gęstość efektu), +0x39 D [kod]; port zgodny. Zostają
  wyładowania Beam / Tesla.
  Etap 130: wyładowania Beam / Tesla sprawdzone instrukcja po instrukcji — ładunek float32, próg z rand() 0…32767,
  zużycie ftol(2c), reszta f32(2c − ftol(2c)) [kod]; port poprawiony (`_f32`, `randi() % 32768`). OQ 23 ✅ (błąd
  odtworzenia w teście, nie w porcie). Wszystkie pozycje R22 zamknięte — zostaje weryfikacja w grze (R37).
- ~~**R61**~~ ✅ Etap 246 — 🔵 P3 (Etap 220, znalezione przy R13; Etap 225 — bez pomiaru, wymaga sesji Wine z serwerem oryginału) — trafienia stojącego klienta przez boty serwera w ok. 7 min: port 0 / 5 / 11 / 12
  (4 ziarna), oryginał 1 (jeden pomiar). Do zebrania 3–4 przebiegów oryginału (różne chwile dołączenia) i porównania
  rozkładu; Bf109 portu ginie zawsze w tym samym miejscu (91.35 s), oryginału w różnych (52–111 s) — źródło zmienności
  oryginału przed kontaktem z klientem nieustalone ~~[do sprawdzenia]~~.
  Etap 246 [pomiar]: serwer oryginału, 2 ważne biegi 430 s — 0 i 13 trafień (z Etapem 220: 0 / 1 / 13) wobec portu 0 / 5 / 11 / 12;
  rozkład tego samego rzędu, w obu grach zależny od chwili spotkania (NETWORK.md „Etap 246”).

### Pojedynek
- ~~**R23**~~ ✅ Etap 210 — w grze sieciowej przeciwnikami są gracze (Etap 193–210), pojedynek z botami bez sieci zostaje
  jako projekt własny (klawisz B). Historia: P2 — Boty zamiast graczy (projekt własny), wrak znika po 2 s, start bez AddStartPos (dogfight.gd 13, 18,
  35); import Dogfight.mode (OQ 38).
  Etap 115: start bez AddStartPos z kodu (GetStartPosition 0x10002377…: pierwszy pokój z węzłem „<pokój>_import_cam”,
  inaczej „<pokój>_aim”, orientacja jednostkowa) — `dogfight._fallback_start` (test `OA_DF_NOSTART`: garage).
  Zostaje: znikanie wraku po 2 s [uproszczenie, warunek usunięcia w AirCraft nieodczytany]. Etap 116: wrak spada do
  rozbicia — na ziemi / w wodzie / po zderzeniu albo po 15 s, wtedy FxExplosionAnim R = 1.4 skierowany w dół
  (AirCraft 0x100039c4…, 0x10007920…) [kod]; zniknięcie przy rozbiciu (dawny wniosek → Etap 167 [kod]) (FLIGHT_MODEL.md „Etap 116”).
  Zostają boty zamiast graczy sieciowych (R2) i import Dogfight.mode (OQ 38).
  Etap 167: OQ 38 ✅ — import = NfPlayer::GetID, ID = pierwsze wolne miejsce tablicy graczy serwera (0x1005c020), port
  zgodny; zniknięcie wraku przy rozbiciu z kodu (NfActor::Kill u klienta, zdarzenie 0x33 do serwera, 0x10003b0a…);
  gracz lokalny pojawia się ponownie po zniknięciu wraku (zamiast stałych 2 s) [kod]. Zostają boty zamiast graczy
  sieciowych — czeka na R2.
  Etap 193: w grze sieciowej przeciwnikami są gracze (R2); boty zostają w grze bez sieci [projekt własny].
- ~~**R24**~~ ✅ Etap 114 — Okno statusu: GadScrollPanel nierozebrany (OQ 49; dogfight.gd 336). Etap 114: „panel” to
  GadListbox (Dogfight.mode 0x10002df0, styl 2, 355 × 160) z GadVertiDragbar (0x10002e53), wiersze GadListboxEntry
  z GadText (x = 5 / 230 / 290), nagłówki 166 / 167 też GadText — w porcie `OaUi.af_listbox` i czcionka typewriter
  (zrzut `work/pomiary/etap114/df_status.png`).
  Etap 110: GadVertiDragbar odczytany z kodu (Render 0x1006e000, Input 0x1006e270) — długość toru znacznika w porcie
  poprawiona; klik w tor i przeciąganie znacznika nieobsłużone [uproszczenie]. GadScrollPanel i GadImage dalej nierozebrane.
  Etap 122: GadVertiDragbar::Input z kodu (0x1006e270: strzałki, tor → przeciąganie, kółko, DIK_UP / DOWN) —
  w porcie lista pilotów MmLogin; inne listy (okno statusu pojedynku, edytor) dalej tylko strzałki. Mapowanie
  wartości na wpis — zaznaczenie (dawny wniosek → Etap 123 [kod]) (GUI_AFENGINE.md „Etap 122”).
  Etap 123: mapowanie z kodu — GadListbox (callback 0x10071250) zaznacza wpis round(w·(n − 1)) przez Select
  (0x100714f0, przewinięcie do widoczności) [kod]; pasek w listach poziomów edytora i w oknie ustawień gracza.
  Zostaje: kółko myszy w listach portu przewija zamiast zmieniać zaznaczenie [uproszczenie].
  Etap 124: kółko z kodu — GadListbox::Input (0x10070fe0) zdarzenie 9: następny / poprzedni wpis przez Select (bez
  zaznaczenia — pierwszy) [kod]; w porcie w trzech listach (piloci, poziomy edytora, ustawienia gracza). Zostaje:
  okno statusu pojedynku (lista bez zaznaczania — tylko strzałki).
  Etap 125: okno statusu pojedynku też z kodu — wiersze GadListboxEntry zaznaczane kliknięciem (0x10070ce0 →
  Select), kółko, strzałki i tor paska; test `OA_DF_STATUSTEST` (DOGFIGHT.md „Etap 125”). Wszystkie listy portu
  z paskiem mają już obsługę GadListbox / GadVertiDragbar z kodu.
  Etap 126: zrzut okna statusu (`work/pomiary/etap126/df_status.png`) — zaznaczenie i znacznik paska widoczne.

### Pokój malowania
- ~~**R25**~~ ✅ Etap 83 — klawisze pokoju malowania z kodu (FUN_00417f80 przy przyciskach, 20 klawiszy; F4 to gumka — readme demo i nazwa obrazu mówią „zoom”), `docs/PAINTROOM.md`.
- ~~**R26**~~ ✅ Etap 86 — okna pokoju malowania z kodu (podpisy, teksty, położenia przycisków, przełączniki
  GadCheckbox, okno komunikatu 0x417780), `docs/PAINTROOM.md`.
- ~~**R27**~~ ✅ Etap 131 — ~~Światła podglądu jako kierunkowe~~ (Etap 118), ~~cel kamery widoku miejsca~~ (Etap 120), ~~kolor tła kamery~~ (Etap 126), ~~światło otoczenia~~ (Etap 131) (OQ 46;
  paintroom.gd 212, 314).
  Etap 110: Dogfighter.exe nie importuje żadnego ustawiacza tła CcCamera; flaga `Render(bool)` (Cc 0x1001bb20 →
  +0x91f) dotyczy łączenia pokoi (0x1001c722), nie czyszczenia. Pokój malowania woła Render(false) (0x42b502)
  i Render(true) (0x42b549). Kolor tła dalej nieodczytany; port zostaje przy czerni.
  Etap 118: światła podglądu z kodu — trzy CcLight punktowe (0x41acca…: położenia (±0.5, 0, 0), (0, 0.1, −0.5), natężenie 1,
  zasięg 2, spadek liniowy od 1 j. — CcLight::LitPoint Cc 0x10007760); w porcie OmniLight3D zamiast kierunkowych
  (PAINTROOM.md). Zostają: cel kamery widoku miejsca, kolor tła, światło otoczenia.
  Etap 120: cel kamery widoku miejsca z kodu — położenie węzła naklejki + 0.1 · lokalna oś z (wiersz +0x70 macierzy
  świata, 0x41b57b…), kamera patrzy na położenie węzła (zrzuty `work/pomiary/etap120/pr_slot0…2.png`). Zostają:
  kolor tła, światło otoczenia.
  Etap 126: kolor tła z kodu — ScreenClear Cc pusty, sterowniki gtDirect3D / gt3DFX czyszczą na czarno (Clear kolor 0 /
  0xff000000, grBufferClear(0, …)) — port zgodny [kod]. Zostaje światło otoczenia (CcCamera +0x964, domyślnie 1,
  SetAmbient nieimportowany; użycie pola nieodczytane).
  Etap 130: +0x964 to `fog_ambient` (polecenie konsoli 13 → SetAmbient w AfEngine, nieużywane przez pliki gry,
  domyślnie (1, 1, 1)) — mnożnik wyniku 1 − Π(1 − Lᵢ) przy oświetlaniu wierzchołków (Cc 0x10018b6d…) [kod]. Światło
  otoczenia to kolor startowy wierzchołka (+0x44 tablicy +0x14c), jego pochodzenia nie ustaliłem — port 0.5 zostaje.
  Etap 131: kolor startowy = color1 materiału (chunk 0x2140 → CcMaterial +0x44; samoloty 0.25), światło skalowane
  color2; jasność = clamp(1 − (1 − color1)(1 − color2·L)), L z LitPoint (Lambert, spadek liniowy, „1 − Π”) [kod];
  port: shader `pr_vertex_light` (Gouraud, przestrzeń ekranu) zamiast otoczenia 0.5 i OmniLight3D. R27 — wszystkie
  pozycje odczytane; zostaje porównanie obrazu z oryginałem (R37).

### Edytor domu
- ~~**R28**~~ ✅ Etap 83 — 1/2/3 (0x431570), D duplikat (0x4285fe), Esc cofnięcie ruchu / usunięcie nowego (0x428975, 0x425b70), `docs/HOUSE_EDITOR.md`.
- **R29** ✅ Etap 82 — Shift = krok obrotu 45° (0x42834c, readme). Etap 80 miał to odwrotnie.
- ~~**R30**~~ ✅ Etap 187 — P2 — Rysowanie tylko bieżącego pokoju (bez portali), kolizja kamery i obiektu fizyką Godota, opuszczanie
  zamiast spadania, płaski znacznik, wygląd klapy / okna / rolety (OQ 52, 54, 55).
  Etap 117: spadanie postawionego obiektu odczytane (0x428b04…0x428cdf, 0x42c6f1…: v += d·dt·3, pozycja += v·dt·8,
  |v|² > 45 → usunięcie, zablokowany przy |v|² < 0.001 → zapis) — wektor d (+0x28 węzła) nieustalony, port bez zmian
  (HOUSE_EDITOR.md). Etap 118: d to pole +0x28 obiektu +0x10 trzymanego obiektu (nie węzła +0x14), z flagą +0x4d
  (układ świata / układ węzła) — klasy tego obiektu nie ustaliłem, port bez zmian.
  Etap 119: obiekt +0x10 to szablon z katalogu; wektor d z chunku `GRAV` pliku `.object` (0x4311b8 / 0x431250; bez
  niego (0, −1, 0), 0x430f18) [kod]. 23 obiekty ścienne (obrazy, plakaty, półki) mają (0, 0, 1) — spadają do ściany,
  33 MODL (znajdźki, bazy) (0, 0, 0) — nie spadają. Port: kierunek z szablonu, ruch promieniem do przeszkody,
  usunięcie po 60 j. (z wzorów) [uproszczenie: bez klatek] (HOUSE_EDITOR.md „Etap 119”). „Opuszczanie zamiast
  spadania” zamienione na spadanie wzdłuż d; zostają rysowanie z portalami, kolizje BSP, znacznik, wygląd IA.
  Etap 168: kolizja kamery swobodnej odczytana (0x42a4d0: kula PhSphere r = 0.4, kroki t = min(1, 0.4/|ruch|), PhLine po
  pokoju) i powód rysowania tylko pokoju kamery (kamera stała poza pokojem — potrzebne przycinanie do portali);
  port bez zmian (HOUSE_EDITOR.md „Etap 168”).
  Etap 170: kamera swobodna po BSP domu z kodu (0x42a4d0: kroki 0.4, portale do pokoi z _aim/_cam, kula + CcConstraint,
  podłoga 8 / 28 j.) i ruch trzymanego obiektu (0x42ce10: OBB po BSP, ściany wypychają, portal i inne obiekty → znacznik
  czerwony) — `OaAircraft.editor_camera_move` / `editor_object_move`, fizyka Godota tylko bez danych BSP. Zostaje
  rysowanie przez portale (RenderRoom 0x1001c6a0 rekurencyjnie z CcScreenClip) → blok 171 (HOUSE_EDITOR.md „Etap 170”).
  Etap 171: portale w trybie stałym — jeden poziom przez bufor szablonu (pokoje docelowe tylko w obrysie portali pokoju
  kamery) [uproszczenie: bez głębszych pokoi i obiektów]; test 30 siatek za portalem kuchnia → jadalnia. Edytor nie
  mnożył tekstur domu przez kolory narożników (OaPrelit) — poprawione po porównaniu z Wine. Zostaje porównanie przejścia
  z Wine i oświetlenie mebli w edytorze (Godot zamiast świateł pokoju).
  Etap 173: oświetlenie w edytorze jak w misji — wspólny `OaObjLight` (kod przeniesiony z mission_game.gd bez zmian działania):
  obiekty domu `ccf_runtime_lit` i meble światłami pokoju z CCF, meble statyczne bez świateł poziomu (edytor nie maluje świata),
  światło kamery +0x4e0 w ciemnym pokoju (0x42b930…: 1, 1, 5…9) [kod]; ukryte obiekty (+0x199 = 0) niewidoczne. Zostaje:
  abażur kuchni df_1 — warianty on/off lampy oba widoczne w pliku, Dogfighter.exe ich nie przełącza; Wine pokazuje jasny,
  port ciemny (kolejność rysowania współpłaszczyznowych obiektów w Cc) [otwarte]; portale jednym poziomem [uproszczenie].
  Etap 174: kolejność jak RenderRoom (pokój kamery → maska z testem głębokości → pokoje za portalem), wariant szablonu
  dla shaderów `OaObjLight`, portal tylko gdy kamera stoi po stronie wnętrza pokoju [pomiar Wine; warunek RenderRoom nieodczytany do końca — uproszczenie] — start
  kuchni df_1 zgodny ze zrzutem z gry (`work/pomiary/etap174/por_portal_6.png`); przykryte duplikaty (`ccf_order`,
  ccf2gltf 0.6.8) ukryte, kolizja zostaje. Zostaje: 2 poziomy portali (Godot: zapis szablonu z porównaniem nie działa)
  [uproszczenie], pełny warunek pętli RenderRoom (portal_type +0x140 / portal_room +0x13c, 0x1001d9ce).
  Etap 175 — kolory domu w edytorze:
  - z pliku (`converted/worlds_editor`, ccf2gltf 0.6.9 `--file-colors`), bo edytor nie maluje świata [kod];
  - obiekty zamrożone bez farby → color1 materiału [pomiar Wine, zgodny z color1 = 0.2 w danych].
  Kuchnia df_1 zgodna z Wine w widoku stałym i swobodnym (0.98–1.11). RenderRoom: obiekty i portale w jednej pętli,
  przycinanie po teście kuli [kod]. Zostają: pokój z portalem od frontu (klik w mapę w Wine nie zadziałał), 2 poziomy
  portali [uproszczenie].
  Etap 176:
  - jadalnia df_1 z Wine zgodna (1.01–1.14);
  - warunek portalu [kod]: rekurencja tylko przy niepustym przycięciu, typ 1 = lustro z odwróceniem obiegu — reguła strony portalu wzmocniona kodem;
  - kamera swobodna rysuje przez portale od pokoju kamery (port: cały dom) [uproszczenie].
  Zostają 2 poziomy portali [uproszczenie].
  Etap 177: lustra (portal_type 1) w domach nie występują — 154 portale w 29 światach, wszystkie typu 0 (df_4 / df_5 bez
  portali) [pomiar `converted/collision/*.json`]; obsługa luster w porcie zbędna.
  Etap 185: 2 poziomy portali jak RenderRoom (głębokość + 1, CcCamera +0x9f0 = 2, przycięcie CcScreenClip) [kod] — port:
  portale 2. poziomu przycięte na procesorze do ostrosłupa portalu 1. poziomu, maska szablonu 2 [projekt własny zamiast
  zapisu szablonu z porównaniem]; z kamer stałych (odcięcie 8) 2. poziom w danych nie występuje, przy kamerze blisko
  portalu tak (df_1 kuchnia → jadalnia → ogród); self-test edytora 0 błędów. Zostają: obiekty w pokojach za portalami,
  kamera swobodna od pokoju kamery (HOUSE_EDITOR.md „Etap 185”).
  Etap 186: obiekty pokoi za portalami rysowane jak w pętli RenderRoom (0x1001d9c2 → 0x10020d30) z testem szablonu
  poziomu 1 / 2; kamera swobodna od pokoju kamery przez portale (0x42b48c), cały dom tylko poza BSP [kod]; self-test
  0 błędów (obiekt próbny w jadalni widoczny z kuchni, w piwnicy ukryty). Rysowanie przez portale zakończone.
  Zostaje: znacznik trzymanego obiektu (CcProjector 0x42c5d0, port: płaski prostokąt) [uproszczenie]
  (HOUSE_EDITOR.md „Etap 186”).
  Etap 187: znacznik z kodu — CcProjector `+0x4a8` (0x42a0a4…, 0x42c898…0x42caef): tryb rozjaśniania (SetLighten),
  kolor biały / czerwony z `+0x48c`, oś rzutu = GRAV szablonu obrócony z obiektem, początek = środek bryły szablonu,
  półwymiary z `+0x40` szablonu, głębokość 30, pokój obiektu [kod]; port: `OaProjector.paint` na statycznym BSP pokoju,
  warstwa s + d − s·d (tekstura ekranu); self-test 0 błędów, plama pod samolotem w kuchni df_1 [pomiar]. Zostaje
  ~~[do sprawdzenia w Wine]~~ (→ Etapy 244 / 246): wygląd znacznika, GRAV (0, 0, 0) (w oryginale półwymiary NaN — port bez znacznika
  — dawny wniosek → Etap 246 [kod]), meble za portalami (brak zapisanych poziomów). Wszystkie pozycje R30 zamknięte (HOUSE_EDITOR.md „Etap 187”).
- ~~**R31**~~ ✅ Etap 173 — Kolejność obiektów interaktywnych, znak osi przesuwania, ~~kierunek obrotu drzwi~~ (Etap 108: zgodny
  z kodem — −π w konstruktorze znosi `fchs` przy obrocie), wygląd suwaka (OQ 54, 55). Etap 108: oś przesuwania
  ustalona z kodu (kurs kamery, ×0.02), zostaje znak pola ruchu myszy. Etap 109: znak ✅ — zdarzenia 7/8 AfEngine
  (0x10046cd0) to x / y kursora (y w dół); edytor: 7 → oś „prawo”, 8 → −„przód”, port zgodny.
  Etap 170: kolejność obiektów interaktywnych z CcWorld::GetNextGlobalNull (odwrócone listy świata i pokoi, pole room
  0x4200) — zgodna z IAOB 10/11 poziomów (wcześniej 2/11) [kod + pomiar]; wygląd okna (normal / broken, 0x4350c0) i
  rolety (brak w kodzie), płynny kąt drzwi, GadHorizDragbar z kodu. Zostaje wygląd klapy w edytorze (0x4347c0) [uproszczenie].
  Etap 173: klapa z kodu — zamknięcie = kąt z węzła, otwarcie = z − π/2 (konstruktor 0x4346d0, 0x439fcc), wygładzanie
  z += (cel − z)·min(dt, 1) (0x4347c0) [kod]; obrót wokół lokalnej osi z (dawny wniosek → Etap 257 [kod]: kolejność Z, X, Y, znak +π/2); self-test allied_4.
- ~~**R32**~~ ✅ Etap 210 — GCCS w grze sieciowej czytany z pliku poziomu po obu stronach (0x1002d8dc…), plik przechodzi
  od serwera — algorytm edytora bez wpływu na zgodność; stała reszta (OQ 51) bez skutków. Historia: P3 — Reszta GCCS (OQ 51). Etap 170: GCCS porównują tylko gracze sieciowi — pozycja przechodzi do bloku R2.
  Etap 194: klient porównuje GCCS pobranego `cache\<poziom>.level` z `nl_checksum` serwera (0x1002d8dc…0x1002dab5,
  niezgodność → `remove` i ponowne pobranie); serwer portu wysyła GCCS z pliku poziomu [kod + test]. Wyliczenie GCCS
  przez edytor domów (OQ 51) bez zmian.

### Formaty, technika, dokumentacja
- ~~**R33**~~ ✅ Etap 182 — P3 — GTI typ 4 i 6, CRC0, pola materiałów, obroty niediagonalne (OQ 7–10, 8a).
  Etap 168: GTI z kodu (Cc 0x10040240 / 0x10046340) — typ 4 = `ap88` (Etap 148), typ 6 tylko w nieużywanych
  czcionkach systemowych, `CRC0` = suma do ponownego użycia tekstury (ostatni chunk wygrywa, bez wpływu na obraz),
  wariant pliku wybierany według listy formatów urządzenia Direct3D (OQ 8f, 9, 10 ✅). Zostają pola materiałów
  0x2150–0x2153 (OQ 7) i obroty niediagonalne (OQ 8a).
  Etap 170: OQ 8a ✅ — wektory wierszowe z kodu (CcSRT::InheritParentSRT 0x1002bfd0); materiał: `0x2151` zawsze 0,
  +0x60/+0x64 zawsze 0.5 (domyślne), `0x2153` pomijany przez loader [kod + pomiar]; zostaje czytający `+0x4` (OQ 7).
  Etap 173: `cc_object.some_bool` = CcObject +0x199 „widoczny” (loader 0x10028dcd, zapis 0x10026e97) [kod] — ccf2gltf 0.6.7
  `extras.ccf_hidden` (10 z 4911 instancji w światach: bariery podwórek, strumienie wanny); światy przekonwertowane ponownie.
  Etap 182: OQ 7 ✅ — `+0x4` materiału = tryb mieszania gtDirect3D (ALPHABLENDENABLE = tryb ≠ 0, 0x10003890; testu alfy
  sterownik nie włącza), `+0x0` = SHADEMODE, `float` = alfa wielokątów bez farby [kod]. Port nadawał przezroczystość każdej
  teksturze z alfą — 1619 materiałów z trybem 0 (np. `rockface01`, `wall_garden`, `doorknob_golden`) miało dziury; ccf2gltf
  0.7.2 (MASK / BLEND tylko przy trybie ≠ 0), 273 pliki ponownie, bufory identyczne; regresja 20/20 z czasami bazy.
  Wszystkie pozycje R33 zamknięte (FILE_FORMATS.md „Etap 182”).
- ~~**R34**~~ ✅ Etap 107 — pakiet językowy przeszukiwany pierwszy (AfEngine 0x100454b0: lista `UpPackage` z głową =
  ostatni wiersz `Packlist.ini`; UdsPack `UpFile` 0x10002280 szuka od głowy); port zgodny (OQ 13).
- ~~**R35**~~ ✅ Etap 107 — OQ 24 nie do odtworzenia (wszystkie kopie są po Etapie 68, raporty go nie przytaczają);
  otwarte sprawy techniczne Etapów 1–6 mają osobne punkty (2, 4, 5, 8a, 21–23) — punkt zamknięty bez treści.
- ~~**R36**~~ ✅ Etap 107 — PROTOTYPE.md: „Pominięte” poprawione (zostaje tylko gra sieciowa, R2).
- ~~**R37**~~ ✅ Etap 181 — P1 (metoda) — Etap 87: porównane menu główne, MmLogin i MmPilotRoster (zrzuty Wine 640×480);
  reszta czeka na sterowanie myszą w Wine (OQ 58 — rozwiązane w Etapie 97: kursor gry rusza się od małych
  kroków względnych, procedura w FLIGHT_MODEL.md „Etap 97”). Wynik — pozycje R40–R46 (zamknięte).
  Pierwotny opis: brak systematycznego porównania obrazów z oryginałem. Zrzuty z kopii w Wine i z portu w tej
  samej scenie:
  - menu, piloci, odprawa, ekran ładowania;
  - HUD w AlliedMission1;
  - pokój malowania;
  - edytor domu.
  Każda rozbieżność to nowa pozycja R.
  Etap 151: kursor menu gry sterowany zapisem pamięci (NfMain `+0x6a0/+0x6a4`) — porównania menu, odprawy, pokoju
  malowania i edytora w Wine nie zależą już od ruchów myszy.
  Etap 161: porównania w Wine — cień na pasie (OQ 71 ✅), zrzut startowy AlliedMission7 (ściany / podłoga zgodne,
  meble ciemniejsze → R58, radar bez zarysu pokoju → R59), szybkostrzelność karabinu zgodna (26 naboi w 3 s).
  Etap 164: karta pilota i wybór misji (kampania aliantów, misja 2) — poprawione: kolejność medali i znacznik paska,
  `<br>` w tytule odprawy, kolory wierszy misji i znacznik wybranej; zrzuty frontendu portu przez `OA_KEYS` z `CLICK`.
  Do porównania dalej: ekran ładowania, pokój malowania, edytor domu, odprawa pełna, wynik misji.
  Etap 165: pełna odprawa (odnośniki czarne z niebieskim podkreśleniem, zdjęcie pierwszego odnośnika, pełna nazwa
  modelu z .object) i pokój malowania (nazwa typu pod modelem, pasek bieżącego koloru, kolor startowy, pola bez ramki)
  poprawione według zrzutów z Wine; zrzuty portu porównywać z `OA_GAMMA_OFF=1` (zrzut gry nie zawiera rampy gamma).
  Zostają: zawijanie odnośników jako całości (0x404510), model startowy pokoju malowania, ekran ładowania, edytor,
  okno wyniku (kliknięcia w Wine po pierwszym ekranie nie docierają bez ruchu kursora — do poprawy w narzędziu).
  Etap 166: układ tekstu odprawy z FUN_00404510 (odnośnik łamany tylko w całości, spacje bez scalania, krok wiersza
  GetStringHeight("Mj")) i znaki GtFont bez obrotu w punkcie całkowitym — odprawa misji 2 zgodna ze zrzutem z gry wiersz
  w wiersz; HUD niewidoczny przy menu Esc i oknie wyniku (radar i celownik przy NfMain+0x67c z kodu, wskaźniki —
  pomiar); zaznaczenie z GadListbox::Attach (menu Esc — „Wznowienie gry”, okno wyniku — ostatni wiersz), pasek listy
  i fokus pierwszego przycisku w oknie wyniku; ekran ładowania zgodny poza paskiem postępu [uproszczenie]. Kliknięcia
  w Wine: zapis kursora + ruch „1,0 -1,0” + klik (tools/oa_test_mcp/README.md). Zostają: edytor domu (gra zamknęła się
  przy wyjściu z okna wyniku — do powtórzenia), model startowy pokoju malowania, pasek postępu ładowania.
  Etap 169: model startowy pokoju malowania z kodu — lista z UpFileInfo w kolejności archiwum, start = ostatni plik
  (Typhoon, jak na zrzucie z Wine); pokój nie czyta `playertype` (tylko odprawa, 0x403de7…) — poprawione
  (PAINTROOM.md „Etap 169”). Zostają: edytor domu w Wine, pasek postępu ładowania.
  Etap 171: edytor domu w Wine (df_1, kuchnia) — ściany / podłoga po poprawce OaPrelit zgodne; różnice: tło nieba
  (R60) i oświetlenie mebli (R30). Pasek postępu ładowania — nie zrobione (monitor zajęty).
  Etap 172: pasek postępu z kodu (DownloadProgress Render 0x1004df30: prostokąt czarny (52, 427) 394 × 9, zielony
  0x41b428 o szerokości 3.94·(s + (k − s)·0.01·p), na wierzchu 12 kafli tła; ProgressInit / Range / Update 0x1004dfd0 /
  0x1004e0a0 / 0x1004e110) — klatka z Wine przy 95 % zgodna co do piksela (koniec przy x 425, tło load19 — średnia
  różnica 2.3) [pomiar `work/pomiary/etap172/por_ladowanie.png`]; ekran ładowania także przed edytorem domu (ProgressInit
  0x429a95, zakresy 0–50 dom / 50–100 katalog) [kod]. Etapy pośrednie niewidoczne — port wczytuje w jednej klatce
  [uproszczenie]. Edytor: tło poza domem czarne jak w Wine (wcześniej szare), kadr swobodny zgodny ze zrzutem z gry.
  Zostaje: przejście przez otwarty portal w edytorze (df_1: kuchnia ma tylko drzwi do jadalni, zamknięte).
  Etap 174: edytor df_1 w Wine — portal kuchnia → jadalnia z kamery startowej niewidoczny (ściana), port poprawiony;
  zieleń w narożnikach przy starcie edytora to stara zawartość bufora (po przełączeniu kamery swobodnej czarne) — tło
  tylko w kamerze swobodnej potwierdzone. Zostaje: niebo misji w Wine, abażur w Wine, pokój z portalem od frontu.
  Etap 175 — abażur w Wine zgodny (0.96).
  Kamera swobodna edytora sterowana z pamięci (kąty w węźle kamery +0xd0 / +0xd4); port `OA_HE_FREE`.
  Zostają: niebo misji w Wine (w df_1 okna zasłonięte roletami — potrzebny inny dom albo misja) i pokój z portalem od frontu.
  Etap 176:
  - klik w mapę działa (wcześniej klikany był bieżący pokój);
  - pokój z portalem od frontu (jadalnia) zgodny;
  - niebo: tekstury tła z grupy tekstur świata (`Graphics\Textures` przed `Backdrops\textures`, Cc 0x10046c30) — po poprawce (ccf2gltf 0.7.0) niebo i wzgórza zgodne z Wine (edytor; misje — ten sam `OaBackdrop`).
  Zostaje niebo w misji porównane w samej misji w Wine (lot na podwórko).
  Etap 177: nie zrobione — czas zajęło R58 (AM7 w Wine startuje we wnętrzu, przelot na podwórko wymaga lotu).
  Etap 178: próba przelotu AM7 przez zachodnie okno (−20.5, 18.5, 4.0) autopilotem `lot_autopilot` nieudana — samolot
  po rozbiegu skręcał w stronę +x / +z i nie zaliczył pierwszego punktu (`work/test_mcp/logi/e178_okno_*.csv`); do
  powtórzenia z innym punktem startu trasy (najpierw wznoszenie na wprost) albo w misji startującej na podwórku.
  Etap 180: AM7 w Wine tylko profilem `oatest10` (profil `precell` ma misje 1–2 — wcześniejsze „AM7” w Etapach 178–179
  to AM2); AM7 = misja nocna „Nocny wypad”. Okno kids_room → backyard: x = −20.5, y 16–21, z 2–6 (portal BSP `allied_7`).
  Ustawienie samolotu w pamięci (`+0x194` / `+0x1a4` położenie, `+0x1b0` macierz) trafiło w samolot AI — gracza
  rozpoznawać po `+0x98` = wytrzymałość z HUD; niebo — Etap 181.
  Etap 181: niebo w misji zgodne — AM7 w Wine po wylocie przez okno na podwórko (położenie w trzech kopiach: `+0x194`,
  `+0x1a4`, bryła `+0x278`), port z `OA_CAM_POS` w tym samym miejscu: `sky.ccf`, błękit (208, 227, 255) / (202, 226, 255),
  chmury zgodne [pomiar]. Wszystkie obszary z listy porównane (menu, piloci, odprawa, ładowanie, HUD, pokój malowania,
  edytor, niebo, meble) — R37 zamknięte; zrzuty misji porównywać z gammą portu (EFFECTS.md „Etap 181”).
- ~~**R60**~~ ✅ Etap 173 (Etap 171, znalezione przy R37) — tło `BCKD` świata (`Graphics\Backdrops\sky|night|sunset|apocalypse.ccf`,
  17 z 29 światów): NfMission ładuje plik do świata i bierze węzeł `backdrop` (+0x7c, AfEngine 0x1002e068…0x1002e17d,
  tekstury z `Graphics\Backdrops\textures`); siatki z flagą tła (+0x111, CcMesh::SetBackdrop 0x10012a20; typ 1 z
  0x10012a30) trafiają do osobnej listy rysowania (+0x4, Cc 0x10020f22) [kod]. Port nie rysuje tła w misjach ani
  w edytorze (szare tło za domem). Do odczytania: rysowanie listy +0x4 (położenie względem kamery, głębia).
  Etap 172 — edytor z kodu Dogfighter.exe: BCKD → LoadScene + węzeł „backdrop” (+0x4f0, 0x429f59…0x429fbb); co klatkę
  węzeł w położeniu kamery, siatki `clouds%d` przesuwają drugą współrzędną mapowania o 0.05·dt (0x42b2ca…0x42b433);
  tło rysowane tylko w trybie swobodnym (+0x472), osobnym przebiegiem 0.25…10000 przed domem (0x42b470…0x42b549) [kod].
  Port: `converted/backdrops/*.glb` (ccf2gltf --ccf, 4 sceny), `house_editor._load_backdrop` / `_update_backdrop`
  (scena ×2.5 w położeniu kamery zamiast osobnego przebiegu [projekt własny]); self-test edytora 2 nowe sprawdzenia.
  Zielone tło w pierwszym kadrze z Wine to nie BCKD (fineday = wzgórza) i nie ogród `gablegarden` — po obrocie kamery
  czerń [pomiar]. Zostają: misje (rysowanie NfMission +0x7c / listy +0x4) i obraz nieba w edytorze z Wine (w df_1
  z pokoi edytora nieba nie widać — sufity, roleta).
  Etap 173 — misje z kodu AfEngine: NfEngine co klatkę przenosi węzeł do kamery i przewija chmury dt·0.05 (0x10040505…
  0x1004062c), rysuje pokój tła z odcięciem near…10000 przed domem (0x10040777…0x10040848) [kod]. Port: wspólny
  `OaBackdrop` (scripts/backdrop.gd) dla misji i edytora — shader głębi w paśmie przy dalszej płaszczyźnie (konwencja
  gl_compatibility ustalona doświadczalnie) [projekt własny + pomiar]; zrzut podwórka AxM10 — zachód za domem i drzewami.
  Przy okazji z kodu: odcięcie misji 0.25 / `view_distance` (250 z user.ini; było 0.02 / 500) i czarne tło. Porównanie nieba
  z Wine — R37.

### Audyt 2 (Etap 221) — różnice z oznaczeń portu
Priorytety jak wyżej (P1 widoczne w kampanii / menu, P2 detal, P3 technika). Źródło każdej pozycji — miejsce oznaczenia.

**Menu, okna, sterowanie**
- ~~**R62**~~ ✅ Etap 222 — stronicowanie odprawy i opisu misji z kodu Dogfighter.exe: strona `+0x4d4`, odnośniki
  next_page / prev_page (0x401b7a…), OUT2 (351, 98) i TXT2 (96, 102), kafle paper2_*_s / _b, trafianie odnośników tylko
  na bieżącej stronie [kod]; zrzuty portu `work/pomiary/etap222/kontakt.png`. Porównanie w Wine nie zrobione (pilot
  bez postępu ≥ 2 misji, a kopii gry nie zmieniamy) — OQ 73 (także domyślny obrazek odprawy). GUI_AFENGINE.md „Etap 222”.
- ~~**R63**~~ ✅ Etap 222 — `+camera_rear` z kodu: „camera_rear 1/0” z klawisza (Dogfighter.exe 0x4123b6…), polecenie
  AfEngine 0x10042501… → „camera <camera_rear>” = "0.7 0 0.1 1.0" (kamera 1.0 j. przed pojazdem, obrót na pojazd),
  po puszczeniu powrót do trybu [kod]. Przy okazji poprawka Etapu 142: silnik ustawia camera0…2 sam (0x1003fa4a…),
  więc togglecamera ma trzy kamery. FLIGHT_MODEL.md; zrzut `work/pomiary/etap222/kamera.png`.
- ~~**R64**~~ ✅ Etap 236 — 🟡 P2 (Etap 226: GadTextEdit ✅ — `OaUi.gad_text_edit` z kodu 0x10073540; Etap 227: licznik Esc i LPM menu w grze ✅) — obsługa myszy gadżetów (przyciski, pola, suwak poziomy) prosta [uproszczenie: Input gadżetów nierozebrany]
  (GUI_AFENGINE.md; listy z kodu od Etapów 122–125); OQ 57 (klawisze okien, licznik Esc menu w grze +0x98, zdarzenie 6 listy).
  Etap 223: GadHorizDragbar::Input z kodu (strzałki ± 0.05, tor = przeciąganie, kółko) w oknie Opcje; GadButton::Input
  odczytany — puszczenie poza przyciskiem też wysyła „puszczony” (port: nie wykonuje) — do sprawdzenia w Wine; zostają
  ~~GadTextEdit~~ (Etap 226), klawisze strzałek suwaka przy fokusie, ~~licznik Esc menu w grze~~ (Etap 227: ImStandard::Input
  0x405760 — `+0x98` na wciśnięcie i puszczenie Esc, zamknięcie przy > 2; LPM: zdarzenie 6 wykonuje zaznaczony [kod];
  GUI_AFENGINE.md „Etap 227”).
  Etap 236: GadButton puszczony poza przyciskiem wykonuje go — pomiar w Wine (`oa_test_mcp` 0.5.0, MmLogin „Informacje”),
  port bez testu położenia przy puszczeniu we wszystkich oknach AfWindow; strzałki suwaka poziomego po kliknięciu
  (GadHorizDragbar::Input 0x1006dbc0) [kod]; testy pilotów 23/23, opcji 18/18, ustawień gracza i edytora 0 błędów.
- ~~**R65**~~ ✅ Etap 223 — wiersze klawiszy okna Opcje z kodu (0x40d240 / 0x40d480 / 0x40d750 / 0x40e7b0): dwa klawisze
  w x 160 / 300 z „&” w 280, czekanie po kliku albo Enterze w zaznaczonym wierszu, przycisk joysticka, Zastosuj =
  `controls_reset` + wiersze (0x40e6b0), Anuluj nie cofa zastosowanych; poprawiony wiersz `pause_toggle` [kod]; test 17/17.
- ~~**R66**~~ ✅ Etap 223 — oś przepustnicy z kodu: Z (DIJOFS_Z), gdy jest, inaczej suwak 0 (0x414fce…0x41500c,
  0x415368…); Godot oś 2 = Z; zastępczy suwak przy braku Z pominięty [uproszczenie]. Flagi mouseview / mouseinvert —
  polecenia exe 0x10 / 0x11 (0x41054b / 0x410561), użycia w locie dalej nie znaleziono (OQ 59).
- ~~**R67**~~ ✅ Etap 223 — pasek postępu w trakcie wczytywania misji z etapami NfMission (0x1002d8ed…0x1002e884: 0–30
  świat, 30–40 tło, 40–50 obiekty OBJE, 50 „Building...”, 95 „Painting rooms...”) [kod]; port `OaLoading`, klatki
  wymuszone w trakcie wczytywania (`work/pomiary/etap223/ladowanie.png`); edytor domu dalej tylko pozycja 0
  [uproszczenie] (frontend.gd, GUI_AFENGINE.md „Etap 223”).
- ~~**R68**~~ ✅ Etap 227 — ~~wyjście z napisów końcowych (klawisz / LPM) [wniosek]~~ ✅ Etap 226 (tylko Esc / spacja, pętla wejścia
  Dogfighter.exe 0x411c26…0x411c48 [kod]; GUI_AFENGINE.md „Etap 226”); ~~okno GuiMessage z postępem przy pierwszym
  wejściu do pojedynku~~ ✅ Etap 227 (AfEngine 0x10077900, Dogfight.mode 0x10001751…0x10001a0d [kod]; klatka po każdym
  SetMessage, okno ustawień ukryte w trakcie [uproszczenie]; DOGFIGHT.md „Etap 227”) — R68 zamknięte.

**Fizyka i obiekty**
- ~~**R69**~~ ✅ Etap 224 — licznik spoczynku pojazdów naziemnych i pływających na krok (25 / 33 ms), kroki po uśpieniu
  bez fizyki (AfEngine 0x1001ba9a…0x1001bab4) [kod] (ground_body.gd, water_unit.gd; GROUND_UNITS.md „Etap 224”).
- ~~**R70**~~ ✅ Etap 224 — flagi wody / bariery i linia wody `+0x468` także z odcinka bloku A w każdym kroku, wyjście
  z wody na krok w C++ (0x1001bcac…0x1001bed2) [kod] (oa_aircraft.cpp `water_y`; FLIGHT_MODEL.md „Etap 224”).
- ~~**R71**~~ ✅ Etap 224 — przechył bieżącej klatki powierzchni w osiach rodzica z podstawą Ry(π/2) z CCF (0x1000978a…)
  [kod]; woda kolizji podąża za poziomem — dawny opis nieaktualny [pomiar] (INTERACTIVES.md „Etap 224”).
- ~~**R72**~~ ✅ Etap 226 (ustalone z kodu) — pętla wybuchu wysyła 0x7b wszystkim aktywnym aktorom (AfFX 0x10006c94…),
  AfInteractive (0x10015930) przykłada 0.1·impuls do bryły przy `+0x3b8` = 0, klapa ±4e-7 [kod]; port bez bryły sztywnej
  dla obiektów interaktywnych [uproszczenie], klasy z `+0x3b8` = 0 → R87 / OQ 63 (INTERACTIVES.md „Etap 226”).

**Efekty i obraz**
- ~~**R73**~~ ✅ Etap 224 — FxExplosion karmi AfImpactMark (pos, −v̂, 0.5R) jak FxExplosionAnim (AfFX 0x100031d0) [kod]
  (effects.gd `explosion_fx`; EFFECTS.md „Etap 224”).
- ~~**R74**~~ ✅ Etap 224 — FxUwExplosionAnim karmi ślad (0x100078c6) [kod]; FxABombExplosion był już z kodu (Etapy 62–63).
- ~~**R75**~~ ✅ Etap 247 — 🔵 P2 — rzutnik cienia pokoju maluje wszystkie widoczne obiekty poziomu, oryginał tylko statyczne `+0x19a`.
  Etap 224 [pomiar]: siatki bazy bez `ccf_static`, a cień na pasie bazy potwierdzony zrzutem z gry — filtr bez
  warunku CcWorld::FreezeAll dla instancji poziomu zepsułby zgodny obraz; zostaje [uproszczenie], przeniesione do OQ 71.
  Etap 247 [kod]: warunek FreezeAll (OQ 71, Etap 161) przeniesiony — malowane są siatki poziomu bez węzłów aktorów i bez
  przodka z danymi Ia (INS3 / obiekt Dynamic\\Ia*); diagnostyka `OA_R75` w 5 misjach: 0 różnic (wcześniej AM7 `IaSpraycan1`).
- ~~**R76**~~ ✅ Etap 224 (sprawdzone) — ścieżka obiektów oświetlanych na bieżąco i instancji statycznych działa po R58
  (22…81 obiektów na misję) [pomiar]; normalne z glTF dla trybu `+0x3c` = 2 i farby płaskiej — znane [uproszczenie]
  (EFFECTS.md „Etap 224”).
- ~~**R77** 🟡 P3 — kolejność warstw (naklejki, ślady, cienie) przez priorytet Godota zamiast RenderLayerPolys; naklejki
  jako osobna siatka zamiast CcTexLayerReference (skins.gd, EFFECTS.md, OQ 64)~~ ✅ Etap 232: kolejność z kodu
  CcCamera::Render (wielokąty bez mieszania → RenderLayerPolys: warstwy tekstury, mapy światła, rzutniki pokoju →
  lista sortowana → RenderLayerPolys dla wielokątów z mieszaniem) odwzorowana priorytetami `OaProjector.PRI_*`;
  osobna siatka zamiast CcTexLayerReference to tylko sposób przechowywania [projekt własny] (EFFECTS.md „Etap 232”).
- ~~**R78** 🟡 P3 — mapa światła af_lightmap_1: kolor materiału wielokąta = 1, wszystkie materiały, bez pokoi za portalami
  i obiektów dynamicznych (lightmap_light.gd, OQ 62)~~ ✅ Etap 230: z kodu AddAffectingLights (0x10021150) — światła
  pokoju obiektu i świata (pokoje za portalami nie należą do zbioru), color2, tryb +0x3c, aktorzy; warstwa na siatkach
  rysowanych. Etap 231: kula obiektu z GetCurrentRadius, +0x154 / +0x112 i tylne ściany z kodu. Zostaje: rzutnik
  bez obiektów dynamicznych i portali (OQ 61), jasność do porównania w Wine (OQ 62).
- ~~**R79** 🔵 P3 — wariant GTI zawsze `argb8888` (oryginał: wg listy formatów sterownika, FILE_FORMATS.md)~~ ✅ Etap 233:
  lista formatów gtDirect3D w Wine odczytana z pamięci (0xa, 0xb, 0x6, 0x5, 0x8) — `flap*` jako `argb8888` jak w porcie;
  typ 7 tylko dla tekstur 24-bitowych (mapowanie 0x100024de…) [kod + pomiar] (FILE_FORMATS.md „Etap 233”).

**AI**
- ~~**R80**~~ ✅ Etap 228 — AfAIrouter z kodu (0x100378f0…0x100382c4): BuildPaths instrukcja po instrukcji z pamięcią na całą
  misję, identyfikatory węzłów = kolejność dodania (pokoje od ostatniego w pliku — sprostowanie Etapu 116), łącza
  z GetNextGlobalPortal w obu kierunkach, koszt podwórek 4 dla wszystkich węzłów, EnableLink / DisableLink tylko dla
  pary [kod]; skutek: brak drogi z / do podwórka przez pokoje niesąsiednie (lot wprost) — AM10 i AxM10 nowe czasy
  (AIR_AI.md „Etap 228”). Przejście bez osi zostaje tylko w trybie bez archiwum [uproszczenie].

**Gra sieciowa**
- ~~**R81**~~ ✅ Etap 225 — wszystkie losowania rozgrywki z jednego ciągu MSVCRT rand() (`OaRand` → `OaAircraft.msvcrt_rand`,
  ziarno z zegara / `--seed`) [kod]; kolejność wywołań inna niż w oryginale, ziarno przy każdej misji [uproszczenie]
  (FLIGHT_MODEL.md „Etap 220”).
- ~~**R82**~~ ✅ Etap 225 — pliki naklejek z kodu PollRemote / UploadFile / GetRemoteFile: 0x20000005 → 0x30000007 albo
  0x30000008 → 0x20000006 → 0x30000009 → 0x20000007… → 0x20000008, pobieranie przez 0x20000003 przy 0x38 [kod]; test
  trzech instancji — pliki identyczne [pomiar]; z oryginałem w Wine ~~nie sprawdzone [do sprawdzenia]~~ ✅ Etap 245: klient oryginału → serwer portu
  i klient portu → serwer oryginału, plik identyczny (md5) [pomiar] (NETWORK.md „Etap 225”, „Etap 245”).
- ~~**R83**~~ ✅ Etap 246 — 🔵 P3 — sieć: ~~aktor efektu (0x89 typ 0x74)~~ ✅ Etap 225 (FxExplosionAnim / FxUwExplosionAnim 0x89 przy
  zniszczeniu, DELUID po 5 s; AfVehicle 0x1001f06a…) [kod + pomiar]; zostają: bronie tworzy kukła u portu, obiekty poziomu
  serwera z własnego wczytania (oba z mapowaniem sieciowym) [uproszczenie]; ~~zderzenia kukły u serwera oryginału~~
  ✅ Etap 239: liczy tylko maszyna właściciela (warunek `+0x84` i NfUIDHeap::IsLocalHeap, sterta gracza zdalnego
  nielokalna — AfEngine 0x1005cf60 / 0x1005a819) [kod]; port poprawiony (kukła bez obrażeń ze zderzeń).
  Etap 246: obiekty poziomu serwera — nazwy $uniqueN z kodu (SetUniqueName 0x1002e990), poprawione dekodowanie nazw
  0x73, przedmioty IaBreakable w sieci jak szyby; klient portu mapuje wszystkie obiekty serwera oryginału [pomiar]; bronie kukieł
  działają z oryginałem (0xb9 / 0x84) [pomiar] — uproszczenia bez skutku widocznego (NETWORK.md „Etap 246”).

**Formaty, technika, dokumentacja**
- ~~**R84**~~ ✅ Etap 226 — `Packlist.ini` czytany jak AfEngine 0x100454b0 (`;`, `@language`, końcówka `.up`, białe znaki
  usuwane) [kod]; bez pliku Resource.up + język zamiast wszystkich `*.up` [uproszczenie] (FILE_FORMATS.md).
- ~~**R85**~~ ✅ Etap 228 — OQ 8 ✅ (instancja = kopia obiektu z własnym położeniem / pokojem — już opisane, Etapy 169–183),
  OQ 12 ✅ (opis nieaktualny: `.msk` binarna 320×256, odczyt w edytorze z kodu), OQ 50 ✅ (kolejność Z → X → Y i znaki
  obrotów z Cc 0x1000eaec — poprawione znaki x / z podglądu GuiMultiplayer) [kod].
- ~~**R86**~~ ✅ Etap 229 — OQ 21 (stan przyjęty: bindingi przy budowie z Pythonem), OQ 22 (nie powtarza się na czystej kopii —
  import 2 × kod 0) [pomiar], OQ 23 (test `tests/orbit_camera_test.gd` 11/11) [pomiar].
- ~~**R87**~~ ✅ Etap 229 — przegląd z diagnostyką `OA_R87=1` (ścieżki: kule promienia, jeden aktor na model, graf z doorway_*,
  portale z JSON, klasa INS3 z extras, tekstura efektu): z archiwum działały tylko kule promienia dla IaBreakable /
  IaFlammable — zastąpione ciałem z wielokątów jak w kodzie (IaBreakable 0x73 / 0xbb) [kod]; pozostałe ścieżki tylko bez
  archiwum (świadomy tryb awaryjny). EFFECTS.md „Etap 229”.
- ~~**R88**~~ ✅ Etap 246 — 🔵 P3 — 25 oznaczeń `[do sprawdzenia]` w dokumentach (AIR_AI.md, NETWORK.md, HOUSE_EDITOR.md) — przegląd
  i zamknięcie albo przeniesienie do pozycji R. Etap 226: 12 nieaktualnych zamkniętych z numerem etapu (AIR_AI 3,
  FLIGHT_MODEL 1, NETWORK 8); zostają głównie pomiary z oryginałem w Wine (NETWORK, HOUSE_EDITOR, GUI_AFENGINE).
  Etap 228: 2 kolejne zamknięte z kodu (EFFECTS — FromDirection dla zera, NETWORK — źródło STATE_REQ); zostaje 10,
  wszystkie wymagają pomiaru w Wine.
  Etap 234: 5 kolejnych zamkniętych — NETWORK 4 nieaktualne (time_set → Etap 195, gubienie komunikatów → 196, broń ze
  znajdźki → 201, obraz drzwi / światła u klienta → 204), FLIGHT_MODEL znak x kamery (dawny wniosek → Etap 257: rachunek z odbicia z);
  4 wpisy historii w AUDYT oznaczone odsyłaczami (Etapy 214 / 217 / 219 / 141–143); zderzenia kukły u serwera (NETWORK)
  zawężone z kodu (AirCraft.type 0x10007a86…: `+0x84` i bajt `[+0x4]+0x4`, IsServer tylko dla prędkości). Zostaje 8
  (R61, R82, R83, NfPlayer klienta, edytor: znacznik i meble za portalem) — wszystkie wymagają pomiaru w Wine.
  Etap 239: zderzenia kukły (R83) zamknięte z kodu — zostaje 7.
  Etap 240: klasa 0x1000001 pojazdu zamknięta z kodu (sterowanie, nie wysyłana); dopisane jedno nowe (zwłoka nowej rundy
  pojedynku w Wine, R89) — zostaje 7.
  Etap 242: nowa runda zmierzona z klientem oryginału w Wine — zostaje 6.
  Etap 243: liczniki NfPlayer klienta oryginału odczytane z pamięci (zgodne z regułą rozsyłania wyniku) — zostaje 5.
  Etap 244: znacznik edytora z pamięci gry (łóżko df_1) zgodny z portem do 0.7 % — wygląd zamknięty, GRAV (0, 0, 0) zostaje (5).
  Etap 245: naklejki z oryginałem w Wine w obie strony — zostaje 4 (R61, GRAV 0 w edytorze, meble za portalem, uproszczenia R83).
  Etap 246: wszystkie 4 zamknięte (R61 i meble za portalem — pomiar Wine, GRAV 0 — kod, R83 — pomiar + poprawki) — zostaje 0.

- ~~**R89**~~ ✅ Etap 241 — 🟡 P2 (Etap 240, znalezione przy R88) — gra sieciowa: po końcu gry serwer oryginału zaczyna **nową rundę**
  (Dogfight.mode 0x10001dd8…: 0x1000001 do wszystkich, NfMission::Reset + Start, 0xf gracza lokalnego, 0x1000002 do każdego
  gracza; klient: ResetStats, `time_reset`, `cd_play` 7…11, `time_scale 1`) [kod]; port stoi z oknem statusu i „[Enter] od
  nowa” [projekt własny]. Do przeniesienia; zwłoka przed nową rundą do pomiaru w Wine (NETWORK.md „Etap 240”).
  Etap 241: port — serwer zaczyna nową rundę jak w kodzie (0x1000001, pojazdy usunięte, wyniki zerowane, 0x1000002), klient
  obsługuje oba zdarzenia; klient wysyła 0xf po INIT_REQ jak klient oryginału [pomiar]; bez ponownego skryptu misji
  [uproszczenie]; zwłoka i zachowanie klienta oryginału — pomiar w Wine ~~[do sprawdzenia]~~ (→ Etap 242) (NETWORK.md „Etap 241”).
  Etap 242 [pomiar Wine]: klient oryginału na serwerze portu przyjmuje nową rundę od razu — FreeUIDs (DELUID efektu wybuchu),
  INIT_REQ ×2 i 0xf, wyniki 0 / 0, pojawienie w drugiej rundzie; port jako klient robi to samo (DELUID, INIT_REQ, 0xf).

### Audyt 3 (Etap 248) — przegląd końcowy
Stan wejściowy: wszystkie pozycje R1–R89 zamknięte. Przegląd: oznaczenia w kodzie i dokumentach, nieaktualne komentarze,
otwarte punkty OPEN_QUESTIONS.

**Liczniki oznaczeń** (skrypty GDScript / C++ / dokumenty): [uproszczenie] 71 / 0 / 149, [wniosek] 78 / 2 / 136,
[projekt własny] 61 / 1 / 67; otwarte [do sprawdzenia]: 0 (ostatnie trzy w AUDYT.md i NETWORK.md przekreślone —
rozstrzygnięte w Etapach 242–246).

**Nieaktualne komentarze poprawione** (bez zmiany zachowania; regresja 4 misji identyczna): mission_game.gd (kukła
sieciowa — Etap 239, IaFlammable — Etap 229, cień — reguła FreezeAll Etapu 247), dogfight.gd (FILE_PUSH), weapons.gd
(kule trafienia tylko bez archiwum), net_game.gd (obiekty poziomu — Etap 246).

**OPEN_QUESTIONS:** zamknięte bez znacznika — 8b (R18), 8f (Etap 168), 8g (Etap 139), 44 (Etap 220), 62 (Etapy 230–237);
częściowo — 8h, 8l, 54, 61, 64. Reszta przeniesiona do nowych pozycji (wszystkie P2 / P3 — detal i technika; żadna nie
zmienia przebiegu misji):

- ~~**R90**~~ ✅ Etap 249 — 🟡 P2 — znak kąta roll w `.level` (OQ 8k): przyjęty zanegowany na jednym przypadku (łóżko `allied8`);
  rozstrzygnąć w kodzie budującym macierz obiektu poziomu albo zrzutem z Wine (FILE_FORMATS.md).
  Etap 249 [kod]: NfMission → CcAxisRot::Set(a1, a2, a3), macierz Cc 0x1000eae1 = Rz(−a3)·Rx(−a1)·Ry(a2) w konwencji D3D —
  wzór portu potwierdzony w całości; port bez zmian (FILE_FORMATS.md „Etap 249”).
- ~~**R91**~~ ✅ Etap 250 — 🟡 P2 — siatki poza poddrzewem obiektu (OQ 8d): wersje zniszczone `dest*` (AuGrafZeppelin, WuEnterprise)
  i promień reflektora `beam_LOD1` (GuSearchlight) — sposób wczytania i przełączania z kodu typów.
  Etap 250 [kod]: węzły z rodzicem spoza pliku zostają osobnymi korzeniami (SetParent tylko dla znanych kluczy), jednostka
  powstaje z jednego planu — gra ich nie tworzy, port pomija tak samo. Przy okazji: reflektor z kodu → R99.
- ~~**R92**~~ ✅ Etap 249 — 🟡 P2 — stany renderera (OQ 8i, 64): alfa-test czy mieszanie dla 120 materiałów BLEND domu; tryb
  adresowania warstw tekstury poza [0, 1] (gtDirect3D, stany D3D).
  Etap 249 [kod + pomiar Wine]: testu alfy brak; wielokąty z mieszaniem sortowane i rysowane z testem głębi bez zapisu
  (tryb 3, gtDirect3D 0x10003ccc) — jak BLEND portu; adresowanie domyślne (WRAP), ale warstwy przycinane do u, v ∈ [0, 1]
  (0x1001ee00), a cień rzutnika pokoju w Wine nie powtarza się przy zmniejszonych półwymiarach — port zgodny, bez zmian
  (EFFECTS.md „Etap 249”).
- ~~**R93**~~ ✅ Etap 250 — ⚪ P3 — formaty (OQ 8h, 8j, 8l): `cc_object__some_bsp` instancji, mgła `cc_fog` (czy gra jej używa),
  reszta parametrów `MODL` / `IAOB`.
  Etap 250 [kod]: 0x4101 = dynamiczne BSP obiektu (`+0x15c`, pomijane, gdy siatka ma BSP); mgła bez skutku w Direct3D
  (puste SetFog gtDirect3D, bez FOGENABLE); MODL / IAOB rozpoznane w Etapie 79 — port bez zmian (FILE_FORMATS.md).
- ~~**R94**~~ ✅ Etap 250 — ⚪ P3 — CcProjector (OQ 61): argument bool PaintProjection, rzut przez portale do sąsiednich pokoi.
  Etap 250 [kod]: bool = tylko wielokąty zwrócone do rzutnika (naklejki true, ślady false) — port: naklejki bez trójkątów
  n·Z > 0 (znika prześwitująca odwrócona naklejka); PhOBB przechodzi przez portale — ślady i zmarszczki malowane także
  w pokojach za portalami; obiekty z dynamicznym BSP bez śladów [uproszczenie] (EFFECTS.md „Etap 250”).
- ~~**R95**~~ ✅ Etap 254 — 🟡 P2 — interfejs (OQ 49, 57, 60, 73): GadImage, klik w tor suwaka pionowego, zdarzenie 6 listy, MmLogin
  przy każdym menu głównym, dzielenie tekstu GadTextbox, GadCounter (wartość ujemna, przewijanie > 7 wierszy),
  domyślny obrazek odprawy (`+0x4fc`).
  Etap 254 [kod + pomiar Wine]: GadImage, tor suwaka, GadTextbox, przewijanie wyników — już z kodu; zdarzenie 6 listy
  bez obsługi i MmLogin tylko przy starcie / Esc — port zgodny; poprawione: bęben GadCounter przy wartości ujemnej
  (tekstura zawijana), kolejność dzieci okna (ostatni pod spodem) w wierszu wyniku, zaznaczenie po ListImages
  (MmNewPilot: lista odwrócona, pilot09 jak w Wine), kursor i przewijanie GadTextEdit, zdjęcie odprawy z kliku
  (`+0x4f4`), msgwin w kampanii bez działania. Nowe: R100 (okna ImInfo / ImMpMessage), R101 (podświetlenie odnośnika).
- ~~**R100**~~ ✅ Etap 261 — 🟠 P1 (Etap 254, znalezione przy R95) — okno **ImInfo** „Mission info” pod poleceniem `status` (Tab) w kampanii
  (Dogfighter.exe 0x406e20, polecenie 7 0x4131e7: najpierw „keyboard_reset”; zakładki, cele główny / dodatkowy,
  historia, mapy z `Graphics\Ingame\Maps\*.gti` w GadImageListbox z flagą sorted) — port pokazuje tekst celów
  [uproszczenie]; okno wiadomości **ImMpMessage** (0x407af0) pod `msgwin` w grze sieciowej — w porcie brak.
  Etap 255 [kod + pomiar Wine]: ImInfo ✅ — `scripts/gui_info.gd`: trzy zakładki (Cele, Historia, Mapy), układ, teksty,
  kolejność wierszy (AppendText na początek listy), historia od najnowszego, mapy w odwróconej kolejności wyliczania
  (GadImage bez klucza sortowania), Esc / Enter / Close zamyka, Tab przełącza; zrzuty zgodne z Wine. Zostaje
  ImMpMessage w grze sieciowej.
  Etap 261 [kod + pomiar Wine]: ImMpMessage ✅ — `scripts/gui_mp_message.gd`: AfWindow styl 1 408 × 18 z GadTextEdit
  (255 znaków, szer. 400, walidator 0x4418c8), podpis 543, Esc zamyka, Enter wysyła `message "%s"`; polecenie
  `message` z kodu AfEngine (przedrostek „%.30s : ”, bufor 64 / 128 / 256 B, zdarzenie 0x08, lokalnie i do serwera);
  HUD ukryty przy oknie [pomiar]; zrzut portu zgodny z Wine; test dwóch instancji — wiadomości w obie strony.
- ~~**R102**~~ ✅ Etap 256 — 🟡 P2 (Etap 255) — kamera w pauzie (menu Esc, okno ImInfo): gra obraca widok wokół gracza (NfMission +0x508,
  AfEngine 0x1002c1f6…, obrót 0.009 rad na krok) — w porcie kamera stoi.
  Etap 256 [kod + pomiar Wine]: NfMission::RefreshCameraFx (0x1002c190) — w pauzie czas zwalnia (time_scale −0.02 na
  krok 9 ms, po wznowieniu +0.01), kamera odczepiona krąży wokół pojazdu (przesunięcie (0, 0.1, −2) obracane o
  0.009 rad, przyrost znak(d)·0.03·d²) i patrzy na niego; port `_pause_tick` / `_orbit_step` — zrzuty zgodne z Wine
  (FLIGHT_MODEL.md „Etap 256”); zdarzenie zmniejszające f pominięte [uproszczenie].
- ~~**R101**~~ ✅ Etap 263 — 🟡 P2 (Etap 254) — odprawa: pulsujące podświetlenie odnośnika pod kursorem (`+0x4fc`, `+0x508` =
  (1 − cos `+0x50c`)·0.2, wygaszanie, wielokąt 0x403acc…) — w porcie brak. Zrobione na obu ekranach (wybór misji
  0x402bb0, odprawa 0x403760) z kodu; tempo z surowych taktów QueryPerformanceCounter, częstotliwość 10 MHz zmierzona
  w Wine (GUI_AFENGINE.md, Etap 263).
- ~~**R103**~~ ✅ Etap 259 — 🟠 P1 (Etap 258) — śmierć pojazdów innych niż samolot i baza. Kod: AfVehicle przy zdrowiu ≤ progu wysyła
  0xe3 (R 2 albo 1.4, v (0, −1, 0), D 0, fala +0x3d = 1) do instancji typu `+0x3e0` (w wodzie `+0x3e4`); GroundUnit
  ustawia `+0x3e0` = FxMultiExplosion (0x1000ad5d), a ten obsługuje tylko 0xa0…0xa7 — według kodu efekt nie startuje.
  Port pokazuje FxMultiExplosion z R = 0.4·rozmiar (wartości pochodziły z bloku FxWaterSplash). Do zmierzenia w Wine:
  zniszczenie pojazdu naziemnego (i WaterUnit) — obraz, dźwięk, obrażenia obszarowe; potem port wg pomiaru.
  Etap 259 [kod + pomiar Wine]: FxMultiExplosion jako typ śmierci ma tylko sterowiec (klasa vtable 0x1000e318), który
  ginie własną sekwencją (ProcessEvent 0x1000b400: 0x7d → zdrowie 0, AI i działa wyłączone; zdarzenia czasu: wybuchy
  FxExplosionAnim w węzłach `expl%d`, od −15 plan „destroyed”, obrót 0.053 rad/s i opadanie 0.1 j./s, poniżej −30
  Kill + Destroy); tak samo WuEnterprise (0x10004110: −25 / −40, 0.057 rad/s, 0.3 j./s, wybuchy też pod wodą). Pozostałe
  pojazdy — Kill + Destroy od razu i FxExplosionAnim R = 2 z falą, D = 0; samolot przy zestrzeleniu: wybuch R = 2 i
  pęd := 0, poniżej −30 zniknięcie od razu. Zdrowie typu: sterowiec i lotniskowiec 500, IaSteamEngine 160 (port: 100).
  Pomiar w Wine (oatest10, AlliedMission10 / AxisMission10, zapis zdrowia 0 w pamięci): zdrowie 500, −1/s, progi
  −15.04 / −25.15, opadanie 0.1 / 0.3 j./s, obrót 0.80 / 0.86 rad, koniec przy −30 / −40 z `+0x460` = 1 — port
  zgodny (lotniskowiec: położenie i orientacja końcowa jak w grze, < 1e-5). Port: `_kill` / `_vehicle_death_fx` /
  `_dying_tick`, plany destroyed z ccf2gltf 0.7.4 `--root destroyed`; brakujący dźwięk Xplo1 przy rozbiciu wraku
  dodany. Zwykły pojazd naziemny w Wine niezmierzony (bez sposobu trafienia z narzędzia) — zgodność z kodu.
- ~~**R104**~~ ✅ Etap 260 — 🟡 P2 (Etap 259) — samolot po zestrzeleniu w APPLYDAMAGE AfVehicle: (a) Destroy (punktacja, komunikaty,
  znajdźka) przychodzi dopiero przy rozbiciu wraku (0x33 → 0x1001e5e5) albo trafieniu wraku — port robi to w chwili
  zestrzelenia; do sprawdzenia, czy zdarzenie skryptu „killed” idzie z Kill czy z Destroy; (b) trafiony wrak (zdrowie
  ≤ 0, `+0x460` = 0): wybuch R = 1.4 + Kill + Destroy (0x1001ee04…0x1001ef56) — port ignoruje obrażenia wraku.
  Etap 260 [kod]: zdarzenie 147 (TriggerKilled / TriggerSquadKilled) wysyła AfVehicle::Destroy (0x10020b8e), więc
  „killed” idzie z Destroy; TriggerSquadKilled liczy aktorów drużyny i eskadry aktywnych w stercie czasu poza niszczonym
  (0x10034b34…, GetActorByIndexTeamAndSquad) — spadający wrak się liczy. Port: `_destroy_scoring` / `_aircraft_destroy`
  przy rozbiciu wraku (`_wreck_watch`) albo trafieniu wraku (`damage`, także wybuchy obszarowe — `weapons.detonate` /
  `blast` dopuszczają wrak), poniżej −30 od razu; wrak w liczeniu eskadry. Test: Hurricane1 w AxM5 zestrzelony
  obrażeniami 80 — wybuch, rozbicie po 1.3 s, dopiero wtedy „zniszczony”; pojedynek z botami 120 s i testy
  broni / rosteru bez błędów; regresja 4 misji identyczna z Etapem 259 (przejście testowe zabija obrażeniami < −30).
- ~~**R96**~~ ✅ Etap 253 — 🟡 P2 — sterowanie (OQ 59): „mouseview” / „mouseinvert”, przyciski myszy w locie (wiązania mbutton),
  szybkość kursora menu (`mouse_sensitivity`), format zrzutu GtImage::Convert(7).
  Etap 253 [kod + pomiar Wine]: flagi = bajty gra+0x38 / +0x39 (obsługa 0x4136b3 / 0x4136f8, this = gra+0x18), domyślnie 1,
  czytane tylko przy zapisie user.ini — bez wpływu na grę; przyciski myszy w locie: zdarzenia 5 / 6 → tablica
  NfMain+0x554 o indeksie przycisku DirectInput (0 lewy), wiązania „bind mbuttonN”, N = 0…9 — port czytał nazwy
  „mouseN” (numer Godot) i nie wykonywał poleceń wciskanych przyciskiem: poprawione (controls.gd, mission_game.gd);
  kursor menu: pos += s·0.001·d·|d| tylko przy widocznym kursorze, obcięcie do ekranu (AfEngine 0x10046d13 / 0x10046e9c),
  domyślnie „set mouse_sensitivity 100” (0x10044653), zmierzone w Wine: krok 1 → 0.1, krok 5 → 2.5, krok 20 → 40 —
  port: domyślna wartość suwaka 50 → 100; kursor systemowy bez przyspieszenia gry zostaje [uproszczenie];
  zrzut: GtTga::Save (Cc 0x10047630) sam konwertuje do 0x14 (24 bity) albo 8 (32 bity), opis 0x20 — port zapisuje
  wiersze od góry z opisem 0x20 jak gra; test `tests/controls_mouse_test.gd` 13/13; regresja 4 misji identyczna.
- ~~**R97**~~ ✅ Etap 264 — 🟡 P3 (do Etapu 260 błędnie ⚪ — to znane przybliżenia, nie pytanie) — edytor domu (OQ 52, 54): rysowanie sąsiednich pokoi w trybie stałym, przenikanie map, przechył
  kamery, światło za kamerą, spadanie stawianego obiektu, ~~aktywna zakładka okna wyboru~~ (✅ Etap 258 [kod]).
  Etap 264: przegląd — sąsiednie pokoje (Etapy 171 / 185 / 186), przenikanie map (0x42ec1f…), przechył kamery (rachunek
  z CcAxisRot) i światło za kamerą (OaObjLight, Etap 173; Godot oświetla 0 z 378 powierzchni) były już z kodu, a przycisk
  „mebel” 46 × 170 obcięty do ekranu działa jak w porcie; przeniesione z kodu: spadanie klatka po klatce (0x428b04…,
  0x42c5d0, ruch 0x42ce10 w trybie spadania; C++ bez kontroli końcowej przy spadaniu) i ukryty kursor przy trzymanym
  obiekcie (HideMouseCursor 0x42c3a2, ShowMouseCursor przy postawieniu / Esc / Delete / kamerze stałej; LMB bez testu
  położenia — 0x4284b7) (HOUSE_EDITOR.md „Etap 264”).
- ~~**R99**~~ ✅ Etap 251 — 🟡 P2 (Etap 250, znalezione przy R91) — reflektor GuSearchlight (AlliedMission7, AlliedMission9): w grze
  działo bez amunicji kołysze promieniem (co 125 ms pochylenie 0.5·sin(0.00054·t), obrót 0.41·cos(0.000031·t)), śledzi
  wroga w swoim pokoju (zasięg 9.8, sterowanie 4·…), a promień `beam` jest widoczny tylko w ciemnym pokoju (flaga +0x4c —
  wyłączony przełącznik) [kod, GroundUnit.type 0x10008950]; port: reflektor nieruchomy, promień zawsze widoczny, pokoje
  bez flagi ciemności. Znaki osi działa do potwierdzenia w Wine (GROUND_UNITS.md „Etap 250”).
  Etap 251 [kod + pomiar Wine]: flaga +0x4c = światło włączone (sprostowanie); pochylenie startowe = środek Restrict,
  kąty działa zawijane do [−π, π]; AfCannon zastępuje obrót spoczynkowy tower0 / cannon0, dzieci zostają względem niego
  (pomiar macierzy „beam” w pamięci). Port: reflektor z kodu (`ground_ai._searchlight`, `mission_game.room_lit`) oraz
  poprawka wszystkich jednostek naziemnych — siatki wież i luf obracają się z działem (wcześniej stały), położenie działa
  z węzła; regresja 20/20, nowe czasy AM4 / AM8 / AxM8 (GROUND_UNITS.md „Etap 251”).
- ~~**R98**~~ ✅ Etap 265 — ⚪ P3 — dźwięk (OQ 66): czas życia pętli wyładowań Tesli / działa cząsteczkowego, okno 0x404c10 „hidden”.
  Etap 265 [kod Projectiles.type + Dogfighter.exe / AfEngine]: pętle trwają, dopóki wiązka jest włączona (Refresh broni
  0x100117e0 / 0x1000ef40 woła co klatkę Start efektu, bez wiązki Stop) — „eject” raz na włączenie, „impact” działa
  cząsteczkowego tylko przy trafionym aktorze i w jego położeniu; port poprawiony (wcześniej „eject” przy każdym
  wyładowaniu, pętle do 0.25 s po wyładowaniu). 0x404c10 to nie okno, lecz AfCheatCallback ekranu wyboru misji — kody
  „prometheus” (wszystkie misje) i „icarus” (wszystkie samoloty z AllAircrafts.brf), `hidden` = dźwięk przyjęcia kodu;
  przeniesione z AfCheat::Input (litery z WM_CHAR, bufor 32, strstr). Pozostałe kody → R105 (SOUND.md „Etap 265”).
- ~~**R105**~~ ✅ Etap 266 — 🟡 P3 (Etap 265, znalezione przy R98) — kody AfCheat poza ekranem wyboru misji: silnika „hacker”
  (konsola NfMain +0x644: pokaż 0.9 / ukryj, NfMain::CheatCode 0x10048750) i „gogates” (napis do konsoli), edytora domu
  „extra” (0x42472d — w porcie tylko flaga `--extra`) i „freerotate” (0x424828) — wpisywanie kodów nieprzeniesione.
  Etap 266 [kod]: wspólna klasa `OaCheat` (AfCheat::Input); „gogates” to nie napis, lecz NfConsole::Execute("quit") —
  wyjście z gry, z dźwiękiem Sound\Ingame\hidden (oba kody silnika, na każdym ekranie — autoload `display.gd`);
  edytor: „extra” i „freerotate” (flagi +0x4bc / +0x4bd, CheatCode 0x425060), „freerotate” — Z / X + ruch myszy w pionie
  obraca trzymany obiekt wokół jego osi „przód” / „prawo” o dy·0.02 (0x427acc…, Rodrigues), kąty poziomu z macierzy
  [rachunek, test odwrotności 2000 przypadków]. Zostaje: „hacker” bez konsoli → R106; wywołanie vtable[0](−1) w CheatCode
  edytora nieodczytane (HOUSE_EDITOR.md „Etap 266”).
- ~~**R106**~~ ✅ Etap 267 — 🟡 P3 (Etap 266) — konsola NfConsole (AfEngine: Activate(0.9) / Deactivate, Input, Execute, zmienne
  i polecenia, Render) — w porcie brak; otwiera ją kod „hacker” (i ewentualnie klawisz — do sprawdzenia w wiązaniach).
  Etap 267 [kod + pomiar Wine]: `scripts/console.gd` — wysuwanie (off ·0.5 na klatkę), tło czarne z alfą 0x7f − off,
  dziennik biały, wiersz „> %s” 0xffccff00, podpowiedź czerwona, migający kursor |sin t|, czcionka System8.fnt (jest w danych —
  sprostowanie Etapu 121), WM_CHAR (Backspace, Tab — uzupełnianie, Enter — Execute, Esc), klawisze gry zablokowane przy
  otwartej, „`” zamyka; Execute: „Error, no such command (%s).”; otwiera tylko kod „hacker” (wiązań brak). Uproszczenia:
  układ 640×480, zestaw poleceń portu, dziennik — komunikaty portu (GUI_AFENGINE.md „Etap 267”).

### Audyt 4 (Etap 268) — przegląd oznaczeń [uproszczenie]
Stan wejściowy: wszystkie pozycje R1–R106 zamknięte (gra sieciowa R2 / R32 — Etap 210). Przegląd wszystkich 94 oznaczeń
`[uproszczenie` w skryptach i rozszerzeniu (kontekst: `work/pomiary/etap268/uproszczenia_kontekst.txt`).

**Nieaktualne komentarze poprawione** (bez zmiany zachowania): 11 oznaczeń opisywało stan sprzed poprawki — przemianowane
na „dawne uproszczenie” (paintroom.gd — światła kierunkowe sprzed Etapu 117, cieniowanie Godota sprzed Etapu 131, ramka pola
sprzed Etapu 165; weapons.gd — „eject” sprzed Etapu 265; ui_assets.gd — AppendText, polskie litery; air_ai.gd — miejsca
skrzydłowych; dogfight.gd — stałe 2 s sprzed Etapu 167; interactives.gd — szablon szyby sprzed Etapu 92; mission_game.gd —
celownik przy kamerze ≠ 0: uwaga sprzeczna z kodem od Etapu 114, usunięta). paintroom.gd: opis świateł panelu
zaktualizowany (shader pr_vertex_light od Etapu 131; OmniLight3D oświetlają już tylko naklejki).

**Podział pozostałych** (GDScript 84, rozszerzenie C++ 1; narzędzia i biblioteki 3):
- **tryb bez archiwum / bez danych BSP** (zachowanie awaryjne, z archiwum gry nieużywane — bez działań): lightmap_light.gd 25,
  105; mission_game.gd 627, 1343, 1484, 1733, 1758, 2215, 3262; weapons.gd 499, 780; interactives.gd 615; effects.gd 11, 72,
  263, 405, 604, 984, 1169; house_editor.gd 364, 500, 668, 1226, 2126, 2255, 2414; testy (water_unit_test.gd 116);
- **projekt własny / wynik równoważny** (bez działań): oa_rand.gd 8, dogfight.gd 19, 47, 1038, net_game.gd (5 — zgodność
  z oryginałem zmierzona w Etapach 188–210), net_event.gd 64, frontend.gd 1489, mission_game.gd 4760 (polecenia konsoli),
  air_ai.gd 422 („zgodne z wynikiem”), skins.gd 15, ccf_vertex_paint.cpp 42 (wszystkie wielokąty zamiast drzewa — ten sam
  wynik), up_archive.cpp 111;
- **widoczne z archiwum gry** — nowe pozycje R107–R118 niżej.

- ~~**R107**~~ ✅ Etap 269 — 🟡 P2 — pokój malowania i podgląd w ustawieniach gracza: naklejki (osobne siatki) oświetlane światłami Godota,
  model wzorem LitPoint (paintroom.gd 260, gui_player_settings.gd 322).
  Etap 269: nieaktualne — naklejki rysuje `OaProjector.layer_material` (unshaded, kolor warstwy bez oświetlenia jak
  RenderLayerPolys, Etap 93 [kod]); OmniLight3D pokoju malowania są niewidoczne (tylko położenia). Komentarze poprawione.
- ~~**R108**~~ ✅ Etap 269 — 🟡 P2 — efekty: tryb alfy 1 CcSpriteTemplate (INVDESTCOLOR / ONE, „screen”) rysowany addytywnie — jaśniej na
  jasnym tle (effects.gd 9, EFFECTS.md).
  Etap 269 [kod gtDirect3D 0x100033f5, 0x10004520 / 0x10004550]: kolor wierzchołka w trybie 1 = kolor·krycie, alfa poza
  mieszaniem; port — sprite'y trybu 1 i warstwy map światła: s·(1 − d) addytywnie z tekstury ekranu = s + d − s·d;
  nakładanie się warstw trybu 1 sumą [uproszczenie]; zrzuty `work/pomiary/etap269/`.
- ~~**R109**~~ ✅ Etap 270 — 🟡 P2 — klapy / drabinki (interactives.gd 397): impuls od wybuchów (zdarzenie 0x7b) pominięty.
  Etap 270 [kod]: bryłę sztywną z impulsem mają tylko obiekty z `+0x3b8` = 0 — wszystkie klasy Ia* w AfEngine
  i IaLawnmower ustawiają 1, a jedyna klasa bez zmiany (IaFootball) nie występuje w danych; zostaje mikroimpuls klapy
  (±4e-7 rad/s) [uproszczenie bez wpływu]. Brak różnicy widocznej (INTERACTIVES.md „Etap 270”).
- ~~**R119**~~ ✅ Etap 270 — 🟠 P1 (znalezione przy R109) — kosiarka IaLawnmower w AlliedMission10 (Interactive.type) była
  w porcie zwykłym aktorem naziemnym bez zachowania (i ze zdrowiem 100). Z kodu: po trafieniu pociskiem rusza z dźwiękiem
  (rozruch 2 s) i jeździ w pętli trasą z `Game\Missions\path.dat` (AfPathRecord::Playback), skręca przednimi kołami,
  kręci kołami; kolejne trafienie ją zatrzymuje. Port: `scripts/lawnmower.gd`, test `OA_E270_LAWN`.
- ~~**R110**~~ ✅ Etap 271 — 🟡 P2 — cień pojazdu (mission_game.gd 5050, 5245): pokój rzutu = pokój pojazdu, obiekty poziomu z siatek zamiast
  list obiektów CcRoom (bez samolotów i pojazdów).
  Etap 271 [kod]: nieaktualne — SetRoom(GetRoom(węzeł pojazdu)) co krok (AfVehicle::ProcessEvent 0x1001d321…0x1001d32e),
  maluje obiekty zamrożone pokoju (Etap 247), samoloty i pojazdy nie są zamrożone. Przy okazji orientacja tekstury z kodu
  (θ = atan2(f·X0, f·Y0) + π, obrót osi wokół D o −θ, 0x1001d35e…0x1001d959) — równoważna wzorowi portu (Y = −f⊥) [rachunek].
- ~~**R111**~~ ✅ Etap 271 — 🟡 P2 — obiekty statyczne (0xF0B0) malowane światłami pokoju bez cieni BSP (obj_light.gd 115); znajdźki ze
  światłami pokoju z chwili utworzenia (mission_game.gd 2833).
  Etap 271: cienie obiektów statycznych są od Etapów 164–181 (R58, farba = gra) — komentarz nieaktualny; znajdźki zmieniające
  pokój (spadające, SetPosAndTracePortals) dostają światła nowego pokoju jak aktorzy (_update_obj_lights co 0.2 s) —
  AddAffectingLights zbiera światła pokoju obiektu przy każdym rysowaniu [kod].
- ~~**R112**~~ ✅ Etap 271 — 🟡 P2 — edytor domu: OBB z siatek obiektu zamiast półwymiarów szablonu +0x40 (house_editor.gd 2125, 2413).
  Etap 271 [kod]: bryła szablonu = CcObject::CalcBox(+0x40, +0x34, true) po instancji bez „broken”, „shards” i „beam”
  (0x4312f5…0x4313fb; Cc 0x10016150 / 0x10016210) — port: dokładne min / max wierzchołków (wcześniej AABB przekształcone
  macierzą siatki) z tymi wyłączeniami, środek szablonu w świecie; self-test edytora 66 OK. Zostaje „else if” w CalcBox
  (wierzchołek podnoszący maksimum nie trafia do minimum) zależny od kolejności wierzchołków CCF — łóżko: 0.027 j. w z
  [uproszczenie].
- ~~**R113**~~ ✅ Etap 272 — 🟡 P3 — mapa światła: kanały obcinane do [0, 1] (lightmap_light.gd 14); normalne z glTF dla trybu 2 i farby płaskiej
  (mission_game.gd 970).
  Etap 272 [kod gtDirect3D 0x100040d6… / 0x10004120…, _ftol]: kolor wierzchołka warstwy w trybie 1 = ftol(255·a·c) na kanał,
  złożone (R | 0xffffff00) << 16 | G << 8 | B — R się zawija, nadmiar G / B przechodzi do sąsiedniego kanału; port: to samo
  w shaderze wierzchołków (lightmap_light.gd). Tryb 2 — normalne ścian z ccf2gltf ≥ 0.6.5; farba płaska (+0x0 = 0) w danych
  tylko z +0x3c = 0 (bez światła) [pomiar danych] — bez różnicy.
- ~~**R114**~~ ✅ Etap 272 — 🟡 P3 — rzutniki (projector.gd 110, 178; effects.gd 983, 1146, 1234; weapons.gd 806): test wierzchołków zamiast
  zderzenia bryły z wielokątem, odrzucenie poza [0, 1], nakładka zamiast warstwy tekstury, przeciwne wielokąty w węźle.
  Etap 272: portale rzutnika — pełny test rozdzielający bryły i trójkąta (normalna + 9 iloczynów krawędzi; projector_test
  0 błędów); odrzucenie poza [0, 1] = przycinanie warstw gry (R92) [kod]; nakładka zamiast warstwy — [projekt własny] (R77);
  czworokąt śladu tylko bez danych BSP. Zostają [uproszczenie]: stan drzwi przy portalu (GetObjectVisible), normalna węzła
  BSP przy przeciwnych wielokątach (port ma trójkąty bez drzewa).
- ~~**R115**~~ ✅ Etap 272 — 🟡 P3 — ekran wczytywania: postęp 0–30 ze sceny Godota (mission_game.gd 352), wczytanie misji i edytora w jednej
  klatce (frontend.gd 1716); okno ustawień gracza ukryte do końca listy (gui_player_settings.gd 13).
  Etap 272 [kod 0x429a95…0x429c48]: edytor domu — ProgressInit, zakres 0–50 dom, 50–100 katalog z ProgressUpdatef(i·100 / n,
  „Furnishing %s”) po każdym obiekcie, ProgressExit — port: OaLoading w house_editor._ready (dom przed katalogiem jak
  w grze); misja od Etapu 223; 0–30 ze sceny Godota — [projekt własny: inny czytnik danych]. Zostaje okno ustawień
  gracza ukryte do końca listy [uproszczenie].
- **R116** ✅ P3 — pauza: zmniejszanie f przez zdarzenie NfMission::ProcessEvent pominięte (mission_game.gd 4988); plusk
  wody z opóźnieniem ≤ 1 klatki (4348).
  Etap 272 [kod, część]: gałąź 0x1002b3ab…0x1002b6b5 — kamera jako PhSphere 0.4 z CcConstraint (statyczny BSP, ciała
  obiektów tylko typu 8), f −= |Δ| w każdej osi; wywołujące zdarzenie nieustalone — do sprawdzenia w Wine (kamera pauzy
  przy ścianie); plusk ≤ 1 klatki — bez wpływu.
  Etap 275 ✅ [kod]: zdarzenie ustalone — NfMission::ProcessEvent case 5 tylko przy pauzie (+0x508); wielokąty z typem
  +0x5c = 0 albo 8 pomijane (stąd hangar przepuszcza kamerę, jak w Wine), BSP własnego pojazdu wyłączony na czas testu,
  potem kamera patrzy na pojazd. Port: `OaAircraft.pause_camera_push` + `mission_game._pause_cam_push` (co klatkę pauzy).
- ~~**R117**~~ ✅ Etap 273 — 🟡 P3 — wejście i ekran: okno informacji czyta klawisze na bieżąco (gui_info.gd 23), zastępczy suwak przepustnicy
  bez osi Z (controls.gd 289), pole tekstowe na LineEdit (ui_assets.gd 546), gamma w zrzucie ekranu (display.gd 217).
  Etap 273 [kod]: „keyboard_reset” (Dogfighter.exe id 0xf, 0x41360c — „puszczenie” wszystkich wiązań klawiszy, myszy
  i joysticka) przed oknem ImInfo (0x4131fa) i przed menu Esc (0x411d4c) — port: Controls.keyboard_reset, trzymane
  klawisze nie działają do puszczenia (test keyboard_reset_test 4/4); zrzut ekranu bez warstwy gamma jak bufor gry
  (AM1: zrzut z gammą i bez — identyczny). Zostają [uproszczenie]: suwak przepustnicy bez osi Z (Godot nie podaje rodzaju
  osi), walidator pól GadTextEdit jako filtry pól.
- ~~**R118**~~ ✅ Etap 274 — 🟡 P3 — drobne pozostałe: drzwi — drugie skrzydło (mission_game.gd 4234), wrak (2179), wybuch bez R = 0.4
  (weapons.gd 1223), odnośniki tylko bieżącej strony (frontend.gd 777), graf prototypu (air_ai.gd 563), warstwa kamuflażu
  (skins.gd 31), kolejność CCF (house_level.gd 564), przycisk okna wiadomości (gui_message.gd 10), obrót kopii efektu
  (effects.gd 1653), edytor domu (house_editor.gd 697, 1898, 2465, 2633, 2642, 2730), rand() wspólny (oa_aircraft.cpp 1864),
  kolejność rysowania MASK (ccf2gltf main.cpp 748). Każdy punkt do sprawdzenia z kodu przed poprawką — część może okazać się
  bez różnicy widocznej.
  Etap 274: nieaktualne i przeklasyfikowane — przejście testowe (mission_game, drzwi i naprawa — [projekt własny]), wrak
  po 2 s (dawne), dwa poziomy portali i obiekty pokoi docelowych w edytorze (Etapy 185–186), warunek portalu (Etap 176),
  znacznik przy GRAV 0 (NaN odrzuca wielokąty, Etap 246 — port zgodny), graf bez osi tylko bez archiwum (R80), warstwa
  kamuflażu i naklejek ([projekt własny], R77), obrót kopii IaBreakable ze znakami z kodu (R15), impuls wybuchu dla klapy
  (R109). Zostają [uproszczenie] bez widocznego wpływu, opisane przy kodzie: wspólny ciąg rand() w innej kolejności
  wywołań (R81), kolejność rysowania MASK w ccf2gltf, hierarchia spłaszczona w glb (nazwy węzłów „broken”), wygaszanie
  odnośnika poprzedniej strony (16 ms), domyślny R = 0.4 przy CreateFX bez promienia (w skryptach zawsze podany),
  aktywna zakładka okna wyboru po usunięciu obiektu, trafienie obiektu w edytorze prostopadłościanem, włącznik bez siatki
  (kula 0.5), klatka okna GuiMessage czekana zamiast wymuszonej.

### Audyt 5 (Etap 277) — przegląd przed zamrożeniem wersji classic
Zakres: wszystkie oznaczenia w skryptach, shaderach, rozszerzeniu C++, bibliotekach i ccf2gltf (także rzadkie: [hipoteza],
[założenie]), wszystkie testy (18 testów jednostkowych, self-testy edytora, pilotów, opcji, ustawień gracza, poziomów,
dźwięku, sterowania), regresja 20 misji kampanii, porównanie obrazu z oryginałem w Wine, AppImage.

**Znalezione i zamknięte w tym etapie** (każda pozycja z kodu, opis przy kodzie):
- ~~**R120**~~ ✅ Etap 277 — 🟡 P2 — korkociąg zestrzelonego samolotu oznaczony [wniosek] w C++ (Etap 258 szukał tylko
  w `libs/*/src`): AirCraft.type 0x100041c5…0x1000434e — przy sterze wysokości +0x448 = 0 para sił ±0.01·m wzdłuż osi
  „góra” w (2, 0, 0) / (−4, 0, 0), moment −0.06·m wokół „przód”, niezależnie od ziemi; port liczył go tylko w powietrzu,
  bez warunku steru i z dodatkowym 0.02·m·up — poprawione (FLIGHT_MODEL.md).
- ~~**R121**~~ ✅ Etap 277 — 🟡 P2 — wybór broni pobocznej ([założenie] w weapons.gd): „use next” = zdarzenie 0x43
  (Dogfighter.exe 0x413f96) — AfVehicle::ProcessEvent idzie po liście broni od najnowszej (AttachWeapon 0x10021290
  dopisuje na początek), bez sprawdzania amunicji; nowa broń ze znajdźki jest od razu wybierana (0x42 → AddWeapon →
  0x41); broń bez amunicji zostaje wybrana (brak samoczynnego przełączania, SelectSecondary 0x10007600) — port poprawiony,
  test broni przepisany według kodu (WEAPONS.md).
- ~~**R122**~~ ✅ Etap 277 — 🟡 P2 — zaczepy broni ([założenie]): AddWeapon (0x10020ff0) szuka tylko „%s0”, „%s_left0”,
  „%s_right0”, AfWeapon (0xd8, 0x10023650) przyjmuje najwyżej 2 — port brał też left1 / right1 (Typhoon strzelał z 4 luf).
- ~~**R123**~~ ✅ Etap 277 — 🟡 P2 — światła efektów (effects.gd, [uproszczenie] widoczne z archiwum): drugie CcLight
  wybuchów i ognia (bez mapy) oświetlają wierzchołki obiektów niestatycznych w pokoju (CcObject::AddAffectingLights
  Cc 0x10021150, CcLight::ResetMembers 0x10006250) — port: `effects.vertex_lights`, co klatkę do świateł pokoju aktorów.
- ~~**R124**~~ ✅ Etap 277 — 🟡 P2 — kolejność pilotów w MmLogin (znalezione porównaniem z Wine): GadFileListbox::ListFiles
  (AfEngine 0x1006ebf0) + dopisywanie na początek — lista odwrócona (precell, oatest5, oatest10); port sortował rosnąco.
- ~~**R125**~~ ✅ Etap 277 — 🔵 P3 — pozostałe znaczniki rozstrzygnięte bez zmiany działania: ujemne obrażenia ze zderzeń
  ([hipoteza]) — 0x7d bez warunku znaku, ale wartość zawsze +1 [rachunek]; półszerokość wachlarza AI ([hipoteza]) —
  0.1·√(h0² + h2²) z GetOBB (0x1000951e…0x1000960c) [kod]; +0x450 w fizyce samolotu ([wniosek]) — nieczytane [kod];
  flagi 0xF0B0 / 0xF0B1 w ccf_scene.hpp ([wniosek z danych]) — z kodu Etapu 169.

**Wynik:**
- znaczniki: [wniosek] 0, [hipoteza] 0, [założenie] 0 (jedno historyczne „dawne założenie”), [do sprawdzenia] 0;
  [uproszczenie] 81 we wszystkich źródłach — wszystkie w kategoriach Audytu 4 (tryb bez archiwum, wynik równoważny,
  opisane bez widocznego wpływu); usunięta zapomniana kopia `scripts/house_editor.gd.tmp` (→ `_to_delete/`);
- testy: wszystkie 0 błędów (edytor 66 OK, piloci 24/24, opcje 18/18, bronie 51 OK, sterowanie 6/6 z oknem);
- regresja 20/20 sukcesów, 0 błędów; nowa baza chwil wyniku (`work/pomiary/etap277/reg/`). Zmiany Etapu 277 nie zmieniają
  żadnej chwili wyniku (przebieg porównawczy wersji sprzed etapu, 10 misji); różnice względem bazy Etapu 252 pochodzą
  z Etapów 253–276 (śmierć pojazdów, Destroy, kosiarka). Uwaga: `t=` w summary.txt to ostatni wpis dziennika (po wyniku
  symulacja biegnie do --quit-after) — chwila wyniku jest w wierszu przed „WYNIK”;
- Wine: MmLogin (2.75 / 255) i menu główne (2.12 / 255) zgodne z oryginałem;
- AppImage przebudowany.
Otwartych pozycji R nie ma. Świadome różnice: 🟠 pojedynek z botami bez sieci, 🟡 brak IPX.
Wersja classic 1.0 zamrożona: `Wydania/classic-1.0/` (AppImage, źródła bez zasobów gry, MANIFEST.md z sumami SHA-256).

## 3. Kolejność likwidowania

Od Etapu 163 etapy są dłuższe: jeden etap = blok kilku pozycji z tego samego obszaru (AI i lot, obraz i Wine,
pojedynek, edytor i formaty), wykonywanych po kolei w jednym etapie, z jedną regresją i jednym raportem na końcu bloku.
Etap nie kończy się po pierwszej zamkniętej pozycji; pozycja niedokończona (np. czekająca na pomiar w Wine) zostaje
opisana i blok idzie dalej, a jej reszta przechodzi do następnego bloku tego obszaru.

Etap 276: wiersze dawniej oznaczone 🟡 (etap nie zamknął wtedy swojej pozycji) odhaczone — wszystkie wymienione w nich
pozycje R i OQ zostały zamknięte w późniejszych etapach (sprawdzone skryptem na tym dokumencie: 0 otwartych). Zostają
tylko świadome różnice opisane w inwentarzu: 🟠 pojedynek z botami bez sieci i 🟡 brak IPX.

| Etap | Zakres | Pozycje |
|---|---|---|
| ~~82~~ ✅ | audyt; Shift w edytorze | R29 |
| ~~83~~ ✅ | klawisze edytora i pokoju malowania z kodu (1/2/3, D, Esc; F1–F6, Backspace, 1/2/3, D/E/P/V, C, M, L, S) | R28, R25 |
| ~~84–86~~ ✅ | napisy końcowe; okno opcji MmOptions; okna AfWindow w menu, misji i pokoju malowania (+ okna pilotów, menu w grze) | R1, R3, R4, R26, R38, R39 |
| 87 ✅ | porównanie z oryginałem w Wine: menu, logowanie, karta pilota → R40–R46 ✅; reszta po rozwiązaniu myszy w Wine (OQ 58) | R37 |
| ~~88~~ ✅ | sterowanie joystickiem z kodu, brak myszy w locie, zrzut ekranu, wiązania domyślne | R7, R8, R9 |
| ~~89~~ ✅ | AI: pokoje z BSP, przejścia, ścieżki ze skryptu; celownik; liczniki i okno wyniku | R13 (część), R14, R17 |
| 90–96 ✅ | efekty, obiekty interaktywne, naklejki, śmigła i owiewka, wnioski modelu lotu, dźwięku i broni | R15, R16, R18–R22 |
| 97 ✅ | nagranie lotu w oryginale (`path.dat`), mysz w Wine, porównanie rozbiegu → R47, R48 | R20 |
| 98 ✅ | zderzenie czołowe: łańcuch kątowy zgodny, trop zwrotu normalnej (OQ 67) | R47 |
| 99 ✅ | normalna obalona; bramka wykrywania zderzeń samolotu (+0x414) z kodu; rozbieg zgodny | R47 |
| 100 ✅ | sondy po kontakcie (250) z kodu; oryginał deterministyczny; rozrzut portu = R48 | R47 |
| 101 ✅ | wysokość postoju: kolizja na siatkach LOD (`strip_LOD2`), static z `--all-lods`, `OaLod`; pełznięcie zostaje | R48 |
| 102 ✅ | SAT zgodny z kodem; dodany odcinek ruchu przed wykrywaniem (blok A AfVehicle) | R47 |
| 103 ✅ | OBB samolotu obrócony o 45° (GetOBB) — samolot przeżywa uderzenie jak w oryginale | R47 |
| 104 ✅ | rozbieg w funkcji x: zgodny do zjazdu z pasa, potem próg 5 mm (sondy co 51 kroków); kod sond / tłumienia / bramek zgodny | R48, R47 |
| 105 ✅ | uśpienie pojazdu w spoczynku (+0x458 ≥ 2000 ms) — pełznięcie usunięte, przejazdy deterministyczne | R48 |
| 106 ✅ | licznik spoczynku pojazdów naziemnych i pływających z warunkiem AfVehicle; znaleziona regresja AxisMission10 | R48, R49 |
| 107 ✅ | R49: łańcuch przyczyn ustalony (bramka przy małej prędkości + oś „góra” przy platformie), pomiar w Wine potrzebny; R34 ✅, R35 ✅, R36 ✅ | R49, R34–R36 |
| 108 ✅ | R6: wyciek tekstury menu ✅; R31: kierunek drzwi w edytorze ✅, oś przesuwania zawężona do znaku zdarzenia myszy | R6, R31 |
| 109 ✅ | R31: znak przesuwania w edytorze ✅ (port zgodny); R49: pilot testowy do pomiaru | R31, R49 |
| 110 ✅ | R24/OQ 49: GadVertiDragbar z kodu (tor znacznika poprawiony); R27/OQ 46: brak ustawiacza tła kamery w imporcie, flaga Render to łączenie pokoi; R49: pomiar w Wine — Must1 pojawia się po wlocie gracza do hali | R24, R27, R49 |
| 111 ✅ | R49: próby lotu w Wine nieudane (sterowanie), w porcie Must1 ginie 5.3 s po pojawieniu niezależnie od gracza, logika misji działa; R50 ✅: losowanie jak w oryginale (srand od czasu), `--seed` dla regresji; R12: pokój obiektów INS3 z GetRoom | R49, R50, R12 |
| 112 ✅ | R15 ✅: znaki obrotu odłamków IaBreakable i szyby z wzorów kodu (odbicie osi z); R5: paleta ¤N z GtFont::Print; R12: pokój węzłów spoza pokoi = świat | R15, R5, R12 |
| 113 ✅ | R22: porcja znajdźki, kierunek działka i promień trafienia zbliżeniowego amunicji naziemnej z kodu (nowe trafienie zbliżeniowe działek „aa”) | R22 |
| 114 ✅ | R14: celownik przy każdej kamerze (RenderCrosshair bez warunku kamery); R24 ✅: okno statusu pojedynku z GadListbox | R14, R24 |
| 115 ✅ | R6 ✅: wyciek ObjectDB przy wyjściu z misji (OaMission tworzony po release); R23: pozycja startowa pojedynku bez AddStartPos z kodu | R6, R23 |
| 116 ✅ | R23: wrak spada do rozbicia (ziemia / woda / zderzenie / 15 s) z FxExplosionAnim z kodu; R13: BuildPaths AfAIrouter odczytany (port zgodny dla pełnego przeglądu) | R23, R13 |
| 117 ✅ | R5: AppendText GadTextbox z kodu (zawijanie jak oryginał); R30: spadanie obiektu w edytorze odczytane (wektor d nieustalony); R6: wyjście z testów menu bez wycieku | R5, R30, R6 |
| 118 ✅ | R27: światła podglądu pokoju malowania punktowe z kodu (CcLight::LitPoint); R30: wektor spadania d dalej nieustalony | R27, R30 |
| 119 ✅ | R30: wektor spadania d = chunk GRAV szablonu (obiekty ścienne spadają do ściany, znajdźki nie spadają) — port z kodu; R12: pokój świata `@world` dla węzłów spoza pokoi (zgniecenie, router AI) | R30, R12 |
| 120 ✅ | R27: cel kamery widoku miejsca z kodu (lokalna oś z węzła · 0.1); R5: poszerzanie listy = podpowiedzi (`OaUi.af_tooltip`, najmniej 50 × 10); R51 ✅: podpowiedzi menu głównego | R27, R5, R51 |
| 121 ✅ | R52 ✅: czcionka typewriter zamiast system12 (podpowiedzi, komunikaty misji), znak spoza czcionki jak GtFont::Print; R13: miejsca w szyku z kodu | R52, R13 |
| 122 ✅ | R22: `+0x120` amunicji (obrót modelu za prędkością) z kodu, `+0x138` bez odczytu; R24: GadVertiDragbar::Input (tor, przeciąganie) w liście pilotów | R22, R24 |
| 123 ✅ | R24: GadListbox zaznacza wpis z paska (Select, zaokrąglenie) — z kodu; pasek w liście poziomów edytora i oknie ustawień gracza | R24 |
| 124 ✅ | R24: kółko myszy w listach z kodu (GadListbox::Input, zdarzenie 9 → Select następny / poprzedni) | R24 |
| 125 ✅ | R24: lista okna statusu pojedynku — zaznaczanie kliknięciem, kółko, pasek (GadListboxEntry::Input) z kodu | R24 |
| 126 ✅ | R27: kolor tła kamery = czerń z kodu sterowników (gtDirect3D / gt3DFX); R24: zrzut okna statusu | R27, R24 |
| 127 ✅ | R22: `+0x128` rakiety martwe; `+0xe8` pocisku = normalna trafienia BSP (v wybuchu, OQ 21) — poprawka portu | R22 |
| 128 ✅ | R22: `+0x108` pocisku = „w wodzie”; bomby kasetowe tylko poza wodą — poprawka portu | R22 |
| 129 ✅ | R22: pola zdarzenia wybuchu (NfEventExplosion) nazwane z odbiorcy FxABombExplosion — port zgodny | R22 |
| 130 ✅ | R22 ✅: wyładowania Beam / Tesla z kodu (float32, rand 0…32767), OQ 23 ✅; R27: +0x964 = fog_ambient (bez wpływu), otoczenie = kolor wierzchołka (nieustalony); regresja 20/20 | R22, R27 |
| 131 ✅ | R27 ✅: oświetlenie podglądu pokoju malowania z kodu (color1 materiału = otoczenie, LitPoint, „1 − Π”), shader wierzchołkowy | R27 |
| 132 ✅ | R53 ✅: oświetlenie samolotów / pojazdów w misjach światłami pokoju wzorem Cc (shader wierzchołkowy, światła z CCF) | R53 |
| 133 ✅ | R54: kolory narożników przeliczane przez grę przy wczytaniu (VertexPaint / PaintObject z cieniami BSP) — ustalone z kodu, pomiar różnicy; port bez zmian | R54 |
| 134 ✅ | R54 ✅: malowanie wierzchołków domu przy wczytaniu (VertexPaint / PaintRoom / PaintObject) w bibliotece i ccf2gltf 0.6.0; kolory z pliku = wynik bez cieni (pomiar 29 poziomów); domy przekonwertowane ponownie, regresja bez zmian | R54 |
| 135 ✅ | R54: zamrażanie obiektów z dynamicznym BSP przed malowaniem (CcRoom::Freeze) i zasłanianie przez obiekty dynamiczne — z kodu, ccf2gltf 0.6.1; próba zrzutu w Wine nieudana (kursor menu) | R54 |
| 136 ✅ | R54: poprawiona reguła jednostronności zasłaniania (od strony oświetlanej) — bariery podwórek nie gaszą już słońca; ccf2gltf 0.6.2; regresja 20/20; Wine — mysz nie dociera do gry | R54 |
| 137 ✅ | R53 (dopełnienie): obiekty niestatyczne domu oświetlane na bieżąco światłami pokoju od color1 jak w grze (+0x154 = 0xF0B0 świateł); ccf2gltf 0.6.3; regresja 20/20 | R53 |
| 138 ✅ | R53/R54 (dopełnienie): wypalone kolory narożników mnożą teksturę we wszystkich materiałach domu (MODULATE 1×, bez gammy w D3D — z kodu); `OaPrelit`; regresja 20/20 | R53, R54 |
| 139 ✅ | R53/R54: gamma gtDirect3D (SetGammaRamp ×1.25) i przestrzeń barw portu (kolory narożników bez przeliczenia na liniowe) — ściany zgodne ze zrzutem z gry; poprawiony błąd Etapu 138; ccf2gltf 0.6.4 | R53, R54 |
| 140 ✅ | R53: instancje (meble, bazy, Ia*, znajdźki) — statyczne (0xF0B0) bez świateł, reszta światłami pokoju; modele 0.6.4; hangar i samolot do sprawdzenia | R53 |
| 141 ✅ | R53: normalne ścian dla materiałów z +0x3c = 2 (render 0x10019061), ccf2gltf 0.6.5 — hangar cieniowany jak w grze; nowe czasy regresji AM4 / AM5 / AxM7 (kolejność trójkątów kolizji) | R53 |
| 142 ✅ | R55 ✅: kamera misji z kodu (FOV 90° poziomo, sprężyna AfVehicle (0, 0.1, −0.75)·0.7, PhLine, jeden tryb) — kadr zgodny ze zrzutem z gry | R55 |
| 143 ✅ | R53: hangar zgodny ze zrzutem z gry (pomiar w powiększeniu); R56 (nowe): brak cienia pod samolotem — tekstura `shadowmap` i tryby `shadows` z kodu, algorytm nieustalony | R53, R56 |
| 144 ✅ | R56 ✅: cień aktora z kodu AfVehicle (CcProjector z teksturą `<typ>shadow`, kierunek z sumy świateł pokoju, PhLine) — zrzut zgodny z grą; sprostowanie Etapu 143 (pliki `*shadow.gti` istnieją); warstwy rzutników po przezroczystych obiektach | R56 |
| 145 ✅ | R56: cień pojazdów naziemnych i okrętów (półwymiary bryły modelu `+0x340`, pliki `…Shadow.gti`), przezroczyste materiały pojazdów po warstwach rzutników, cienie tylko z oknem i po ruchu pojazdu | R56 |
| 146 ✅ | OQ 61 / 64: pola i tryby CcProjector z kodu (`+0x71` włączony, tryby 1 rozjaśnianie / 2 mnożenie / 3 alfa w gtDirect3D; ślady i cienie w trybie 3 — port zgodny); rzutnik pokoju (AddToRoom) maluje przy rysowaniu tylko obiekty statyczne `+0x19a` — sprzeczność ze zrzutem (cień na pasie bazy) zapisana jako OQ 71; bez zmian w porcie | R56, R15, R18 |
| 147 ✅ | OQ 71: pas bazy bez flagi statycznej i bez zamrożenia (pomiar pliku), tryby głębi gtDirect3D z kodu — a zrzut z gry pokazuje cień na pasie (pomiar położenia); OQ 72 (nowe): cień w grze ~2/3 tak ciemny jak w porcie; bez zmian w porcie | R56 |
| 148 ✅ | OQ 72: wariant GTI `ap88` odczytany (paleta + pary indeks / alfa, alfa = `argb8888`), pliki cienia kamuflaży identyczne, alfa wierzchołka warstw z kodu — różnica ciemności to stały mnożnik ×0.67 całej warstwy (źródło otwarte); R47: ponowny pomiar zderzenia (oryginał opuszcza nos, port podnosi; nos −0.63 przy kontakcie); R49: brak polecenia przeniesienia gracza w AfEngine — pomiar dalej wymaga przelotu w Wine; bez zmian w porcie | R56, R47, R49 |
| 149 ✅ | R47: rozkład masy i bezwładność samolotu z konstruktora AirCraft ponownie zgodne; pomiar obrotu po uderzeniu — port obraca się 3–4× szybciej (kurs, przechył) niż oryginał; wzniesienie wtórne; bez zmian w porcie | R47 |
| 150 ✅ | narzędzia (zgoda użytkownika): oa_test_mcp 0.2.0 — odczyt / zapis pamięci działającej gry pod Wine (`pamiec_moduly`, `pamiec_czytaj` ze ścieżką wskaźników, `pamiec_szukaj`, `pamiec_zapisz`) przez `/proc/<pid>/mem`; wymaga restartu aplikacji Claude; plan pomiarów OQ 72 (rzutnik cienia `+0x3c0`) i R49 (przeniesienie gracza zapisem położenia) | OQ 72, R49, R47 |
| 151 ✅ | OQ 72 ✅: pola rzutnika cienia z pamięci gry = port, eksperyment z natężeniem; przyczyna w porcie — brak zapisu głębi materiałów z alfą (cień na skrzyni pod pasem) → `depth_draw_always` [kod gtDirect3D]; menu gry przez zapis kursora; R49: pokój pojazdu `+0x204`, przeniesienie do hali kończy się karą za wrogie terytorium; nowa baza czasów regresji (przebudowa importu 27.11) | R56, R49, R37 |
| 152 ✅ | narzędzia: `oa_test_mcp` 0.3.1 `lot_autopilot` — stery gracza przez pola AfVehicle `+0x444/+0x448/+0x44c` (kod 0x1001e468), regulator po punktach, zapis CSV 100 Hz; znaki i działanie sterów zmierzone (lotki ustawiają kąt przechylenia), pętla 10 punktów w AlliedMission1; zapis uderzenia w ścianę do R47 | R47, R49, R37 |
| 153 ✅ | R49: AxisMission10 autopilotem — strzał (P) otwiera drzwi salonu, przelot do hali, `aInHall` działa (obrońca zestrzelił gracza); Must1 nie zaobserwowany w dwóch odczytach; sprostowanie: „wrogie terytorium” = skrypt `aWrongPlace` (upper_hall); door10 = drzwi do piwnicy (brązowy klucz) | R49 |
| 154 ✅ | narzędzie 0.3.2–0.3.4: tryb walki, antykolizja (geometria kolizji portu, 9 promieni), strzał w trasie, podtrzymanie wytrzymałości, zapis wszystkich samolotów; R49: w oryginale Must1 po odrodzeniu w (7.19, 0.21, 2.33) startuje i lata ≥ 30 s — błąd w porcie (ginie po 5.3 s) | R49, R37 |
| 155 ✅ | R10 ✅: jeep doktora AxisMission7 zmierzony w oryginale (zabicie czołgów, klucz, urny przez zapis pamięci i strzał; zapis 20 ms przez całą trasę do salonu); prostowanie wywróconych pojazdów z kodu (GroundUnit 0x10001a40) dodane do portu, test `OA_GU_TIP`; regresja bez zmian | R10 |
| 156 ✅ | R49 ✅: samoloty AI z `CreateActor` startowały tyłem (port dodawał π tylko graczowi) — obrót bryły o π w `create_actor`; Must1 startuje jak w oryginale, AxisMission10 bez przejść przez ścianę (390 s); diagnostyka `OA_AIR_HEAD`, `OA_GCTL`; regresja 20/20 z nowymi czasami → R57 | R49, R57 |
| 157 ✅ | R57: Junkersy AM4 zmierzone w oryginale (oderwanie przy 0.87 j./s płynnym obrotem, ster wysokości z reguł podłogi i sufitu); port nie obraca przy 1–1.34 j./s i wjeżdża w ścianę holu; obrót myśliwca przy 2.2 j./s zgodny; diagnoza w toku, bez zmian w porcie | R57 |
| 158 ✅ | R57: siły na ziemi zgodne z kodem (ciężar z ramieniem — krok 3 teraz [kod], ciąg, ster wysokości, siła boczna); obrót Junkersa w oryginale = sonda skośna przy progu x = 3.2, port mija próg o 0.15 j. — różnica drogi AI, skutek uderzenia → R47; R2: decyzja — sieć na koniec | R57, R2 |
| 159 ✅ | R47: odpowiedź na uderzenie zgodna z oryginałem przy tej samej fazie bramki `+0x414` (kod bramki zgodny; faza zależy od historii prędkości) i tym samym punkcie styku; diagnostyka `OA_GCTL` (harmonogram), `OA_AIR_LOG`; `oa_test_mcp` 0.3.5 (`pola`); bez zmian w porcie | R47 |
| 160 ✅ | R47 ✅: zapis oryginału 16 s z licznikiem `+0x414` — licznik jak w kodzie, faza zmienna między przebiegami oryginału; port przy tej samej fazie odtwarza wzniesienie, dryf i przyziemienie po uderzeniu (7 s, kąty ≈ 0.1 rad); bez zmian w porcie | R47 |
| 161 ✅ | OQ 71 ✅: cień na pasie przez `+0x19a` — pas i dom zamrażane przez FreezeAll (eksperymenty w pamięci gry); R54: zrzut AlliedMission7 — ściany i podłoga zgodne, meble ciemniejsze → R58; radar bez zarysu pokoju → R59; bronie: szybkostrzelność karabinu zgodna; R57: opóźnienie ruszenia AI ≈ 1 s w oryginale potwierdzone, myślenie AI co 0.1 s — przyczyna otwarta; bez zmian w porcie | R54, R37, R22, R57, R58, R59 |
| 162 ✅ | R59 ✅: radar z kodu (zarys pokoju LLST/LDAT, piętra FLRY, kolory drużyn, znajdźki z pierścieniem, skala HUD h/480); R58: zamrożone meble malowane przy wczytaniu (eksperyment NOP 0x10021177) — port oświetla statyczne instancje (regał za jasny, brak cieni); R57: trwałe kontrolki AIControls i start bez podniesienia o 0.06 j. — postój AI na starcie jak w oryginale; regresja 19/20 (AlliedMission9: faza przejścia testowego) | R59, R58, R57 |
| 163 ✅ | **blok AI i lot:** R57 ✅ (≈ 0.8 s = położenie celu; AlliedMission9 — pas opada też w oryginale, przejście testowe ląduje w kuli lądowania), R12: pokój pocisku = pokój właściciela z kodu (OQ 22 ✅ dla pocisków), R20 ✅ (OQ 65 — czynniki f z kodu), R13: rozbicia botów 42/50 zmierzone — czeka na R2; regresja 20/20 | R57, R12, R20, R13 |
| 164 ✅ | **blok obraz i Wine:** R58: maska zasłonięcia świateł obiektów statycznych (prawie bez zmian — przyczyna ciemnego regału inna); R37: karta pilota (kolejność medali, znacznik paska) i wybór misji (`<br>` w tytule, kolory wierszy, czerwony znacznik wybranej) z Wine; R5 ✅; `CLICK=` w teście ekranów; regresja 20/20 | R58, R37, R5 |
| 165 ✅ | **blok obraz i Wine (dalej, dawne 164b):** R58: zasłony z siatek obiektów statycznych (FreezeAll) i próg 0.1 z kodu — regał z ciemnymi wnętrzami jak w grze; R37: pełna odprawa (odnośniki, zdjęcie, nazwa modelu) i pokój malowania (nazwa, pasek koloru, paleta) z Wine; regresja 20/20 | R58, R37 |
| 166 ✅ | **blok obraz i Wine (reszta):** R37 — układ tekstu odprawy z FUN_00404510 (odnośniki w całości, krok GetStringHeight("Mj")), znaki GtFont bez obrotu, HUD ukryty przy oknach, zaznaczenie z GadListbox::Attach (menu Esc, okno wyniku), pasek i fokus okna wyniku, ekran ładowania porównany; klik w Wine z ruchem kursora; R58 bez zmian; regresja 20/20 | R37, R58 |
| 167 ✅ | **blok pojedynek i tryb bez archiwum:** R23 — OQ 38 ✅ (NfPlayer::GetID), wrak znika przy rozbiciu z kodu, ponowne pojawienie gracza po zniknięciu wraku; boty czekają na R2; R11 ✅ — graf pokoi AI z portali CCF w JSON, kąt drzwi z `ins3_param`, tryb bez archiwum = z archiwum (5 misji); regresja 20/20 | R23, R11 |
| 168 ✅ | **blok edytor i formaty:** R33 — GTI z kodu (wybór wariantu wg listy formatów urządzenia, `CRC0` = suma do ponownego użycia tekstury, typ 6 nieużywany; OQ 8f, 9, 10 ✅); R30 — kolizja kamery swobodnej (PhSphere 0.4) i rysowanie przez portale odczytane, port bez zmian; R31, R32 bez zmian; kod portu bez zmian (bez regresji) | R30–R33 |
| 169 ✅ | **blok obraz i Wine (reszta 2):** R37 — model startowy pokoju malowania z kodu (kolejność archiwum, bez `playertype`); R58 — `+0x19b` = 0xF0B1, filtr zasłon FreezeAll ustalony z kodu (wdrożenie w ccf2gltf — dalej); edytor w Wine i pasek ładowania — dalej | R37, R58 |
| 170 ✅ | **blok edytor i formaty (dalej):** R30 — kamera swobodna (kula PhSphere po BSP) i trzymany obiekt (OBB po BSP) z kodu, natywnie; R31 — kolejność IA z GetNextGlobalNull (IAOB 10/11), okno normal / broken, roleta, płynne drzwi, GadHorizDragbar z kodu; R32 → blok R2; R33 — OQ 8a ✅, pola materiału zawężone; regresja 20/20 | R30–R33 |
| 171 ✅ | **blok obraz i Wine (reszta 3):** R58 — 0xF0B1 w ccf2gltf 0.6.6 i filtr zasłon (bez wpływu na jasność AM7); R37 — edytor w Wine (kuchnia df_1): OaPrelit w edytorze poprawione, R60 (nowe): tło BCKD; R30 — portale w edytorze jednym poziomem przez bufor szablonu; narzędzia budowy w `work/narzedzia`; pasek ładowania i klapa — dalej (monitor zajęty przez inną pracę); regresja 20/20 | R37, R58, R30, R60 |
| 172 ✅ | **blok obraz i Wine (reszta 4):** R37 — pasek postępu ładowania z kodu (zgodny z Wine co do piksela), ekran ładowania przed edytorem; R60 — tło BCKD w edytorze z kodu (tryb swobodny, chmury 0.05·dt), czarne tło edytora; misje — dalej; R30 / R31 / R58 — dalej; regresja 20/20 | R37, R60 |
| 173 ✅ | **blok obraz i Wine (reszta 5):** R60 ✅ — tło w misjach z kodu NfEngine (kamera, chmury, osobny przebieg) przez wspólny `OaBackdrop`; odcięcie misji 0.25 / `view_distance` i czarne tło z kodu; R30 — oświetlenie mebli w edytorze jak w misji (`OaObjLight`), abażur otwarty (kolejność rysowania); R31 ✅ — klapa edytora z kodu; ccf2gltf 0.6.7 (bajt widoczności +0x199, światy ponownie); R58, R37 — dalej; regresja 20/20 | R60, R30, R31, R33 |
| 174 ✅ | **blok obraz i Wine (reszta 6):** R30 — kolejność maski portalu jak RenderRoom, strona portalu względem kamery (zrzut kuchni df_1 zgodny z Wine), szablon dla shaderów świateł; ccf2gltf 0.6.8 (`ccf_order`, przykryte duplikaty — abażur), kolizja duplikatów zachowana (AM5); R37 — tło edytora: zieleń z Wine to stary bufor; 2 poziomy portali [uproszczenie]; regresja 20/20 identyczna z 173 | R30, R37 |
| 175 ✅ | **blok obraz i Wine (reszta 7):** R30 — kolory domu w edytorze z pliku (ccf2gltf 0.6.9 `--file-colors`, `converted/worlds_editor`), obiekty zamrożone bez farby kolorem color1; kuchnia df_1 zgodna z Wine (widok stały i swobodny); RenderRoom — pętla obiektów i portali [kod]; R37 — abażur zgodny, kamera swobodna z pamięci; niebo misji i pokój z portalem od frontu — dalej; R58 bez zmian; regresja 20/20 identyczna | R30, R37 |
| 176 ✅ | **blok obraz i Wine (reszta 8):** R37 — niebo: `fineday` / `fineclouds` z `Graphics\Textures` (kolejność katalogów GtTextureGroup, Cc 0x10046c30) — ccf2gltf 0.7.0, tła ponownie, zgodne z Wine; jadalnia df_1 (pokój z portalem od frontu) zgodna; R30 — warunek portalu w RenderRoom (przycięcie, lustro typu 1) [kod]; R58 — malowanie przez portale (PaintRoom) [kod], AM7 bez zmian; regresja 20/20 identyczna (AxM10 powtórzona osobno — przekroczenie czasu przy obciążeniu) | R37, R30, R58 |
| 177 ✅ | **blok obraz i Wine (reszta 9):** R58 — normalne gry normowane (RecalcVertexNormals 0x10012e90) [kod], trop wykluczony; farba w pamięci gry (AM7 w Wine): układ CcPolyPaintTriF / wielokątów z kodu, regał nieodnaleziony — potrzebne narzędzie zrzutu pamięci; R30 — lustra typu 1 w domach nie występują (154 portale, wszystkie typu 0) [pomiar]; R37 niebo w misji — dalej; ccf2gltf 0.7.1 (raport `normal_len`); kod portu bez zmian (bez regresji) | R58, R30 |
| 178 ✅ | **blok obraz i Wine (reszta 10):** R58 — regał AM7 odnaleziony w pamięci gry (siatka 131 / 126, obiekt zamrożony, farby 0.65–0.66 / 0.2), układ CcMesh i wielokąta potwierdzony [pomiar]; oa_test_mcp 0.3.6 `pamiec_zrzut` (wymaga restartu aplikacji Claude); R37 — przelot przez okno autopilotem nieudany; kod portu bez zmian (bez regresji) | R58, R37 |
| 179 ✅ | **blok obraz i Wine (reszta 11):** R58 — farba z pamięci gry narożnik po narożniku: wzór PaintObject potwierdzony (komoda 0.98, błąd 0.0000), regał / biurko — inne efektywne położenie lampy względem obiektu w chwili malowania (regał: błąd 0.0003 przy przesuniętej lampie) [pomiar]; diagnostyka `OA_DUMP_PAINT`; oa_test_mcp 0.3.7 (indeks `pamiec_zrzut`, wymaga restartu); R37 — dalej; zachowanie portu bez zmian (bez regresji) | R58 |
| 180 ✅ | **blok obraz i Wine (reszta 12):** R58 — zrzut z Etapu 179 to AM2 (w pamięci `allied2.level`, meble w położeniach AM2); port = gra w AM2 narożnik po narożniku dla 7 mebli (≤ 0.0001), transformacja malowania z kodu (UpdateWorld 0x1000e440); ciemniejszy regał AM7 zostaje (Etap 161 to prawdziwa AM7); R37 — AM7 w Wine dostępna profilem `oatest10`, okno pokoju na podwórko x = −20.5 (y 16–21, z 2–6); ustawienie samolotu w pamięci trafiło w samolot AI — niebo dalej; zachowanie portu bez zmian (bez regresji) | R58, R37 |
| 181 ✅ | **blok obraz i Wine (reszta 13):** R58 ✅ — zrzut z prawdziwej AM7 (`oatest10`): farba portu = gra dla wszystkich mebli pokoju dziecka (≤ 0.0001), obraz startowy z gammą zgodny (56.0 / 56.7); siatki wyszukiwane po strukturze (przesunięcie węzła w glb); R37 ✅ — niebo w misji z podwórka AM7 zgodne (`sky.ccf`, błękit i chmury), trzy kopie położenia pojazdu (`+0x278` bryła); naprawiony `docs/AUDYT.md` nadpisany w Etapie 180 starą kopią (odtworzony z `tools/e180pre/` + zmiany Etapu 180); zachowanie portu bez zmian (bez regresji) | R58, R37 |
| 182 ✅ | **blok edytor i formaty (dalej):** R33 ✅ — OQ 7: `+0x4` materiału = tryb mieszania gtDirect3D (ALPHABLENDENABLE = tryb ≠ 0, bez testu alfy), `+0x0` = SHADEMODE, `float` = alfa wielokątów bez farby [kod]; ccf2gltf 0.7.2 — przezroczystość tylko przy trybie ≠ 0 (1619 materiałów z dziurami w porcie, m.in. skarpy ogrodu `rockface01`), 273 pliki ponownie, bufory identyczne; regresja 20/20 z czasami bazy; R30, R12 — dalej | R33 |
| 183 ✅ | **blok edytor i formaty (reszta):** R12 — pokój węzłów domu z pola room CcNull (ccf2gltf 0.7.3 `ccf_room`, 2408 / 2408 węzłów) w `_level_room_of`, obiekty interaktywne z IAOB z pokojem jak AfInteractive::GetRoom; sprostowanie Etapu 119 (węzły „świata” mają pokój); ciała kolizji obiektów domu w swoich pokojach; regresja 20/20 (AM7 102.82, AxM8 313.72 — reszta bez zmian); części baz i R30 — dalej | R12 |
| 184 ✅ | **blok edytor i formaty (reszta 2):** R12 ✅ — pokój części baz z GetRoom bazy (0x10001240: węzeł `+0x568` → `+0xf4`) [kod], w AM1 węzły części w pokoju instancji bazy [pomiar]; żaden aktor bez pokoju z danych; regresja 20/20 identyczna z 183; R30 — dalej | R12 |
| 185 ✅ | **blok edytor i formaty (reszta 3):** R30 — 2 poziomy portali w edytorze (RenderRoom głębokość + 1, +0x9f0 = 2, CcScreenClip) [kod]: przycięcie portali 2. poziomu na procesorze i maska szablonu 2 [projekt własny]; z kamer stałych 2. poziom w danych nie występuje (odcięcie 8), przy kamerze blisko portalu tak; test przycinania i self-test 0 błędów; kod misji bez zmian (bez regresji) | R30 |
| 186 ✅ | **blok edytor i formaty (reszta 4):** R30 — obiekty pokoi za portalami (pętla RenderRoom 0x1001d9c2 → 0x10020d30, szablon poziomu 1 / 2) i kamera swobodna od pokoju kamery przez portale (0x42b48c) [kod]; zrzuty kamery swobodnej stary / nowy port prawie identyczne; self-test 0 błędów; kod misji bez zmian (bez regresji); R30 — dalej znacznik | R30 |
| 187 ✅ | **blok edytor i formaty (reszta 5):** R30 ✅ — znacznik trzymanego obiektu z kodu (CcProjector `+0x4a8`: SetLighten, kolor z `+0x48c`, oś = GRAV szablonu, półwymiary `+0x40`, głębokość 30, pokój obiektu); port: rzut na statyczne BSP pokoju, warstwa s + d − s·d; self-test 0 błędów; kod misji bez zmian (bez regresji) | R30 |
| 188 ✅ | **blok gra sieciowa:** R2 — rozpoznanie z kodu (warstwy, port 19400, datagram 9 bajtów, typy komunikatów, NetServerInfo, 177 zdarzeń NfEvent, okno GuiMultiplayer), port `OaNetUdp` (transport UDP z tym samym formatem) i test localhost 14/14; pomiar z oryginałem w Wine nieudany (powłoka bez sieci hosta) → narzędzie `siec_udp` (oa_test_mcp 0.3.8, wymaga restartu); plan bloków w NETWORK.md; kod misji bez zmian (bez regresji) | R2 |
| 189 ✅ | **blok gra sieciowa (dalej):** R2 — zgodność transportu z oryginałem w Wine (`siec_udp`): Query / NetServerInfo — serwer portu na liście oryginału („v1.10”, Online, adres, tryb, poziom, gracze), Challenge (pewny nr 0) / Accepted / PlayerID / Verified, pierwsze zdarzenie klienta (NfEvent EVENT_TYPE_REQID) [pomiar]; port: Challenge pewny z ponawianiem, numeracja klienta od 0, PlayerID po Accepted (test), test 15/15; kod misji bez zmian (bez regresji) | R2 |
| 190 ✅ | **blok gra sieciowa (dalej):** R2 — serwer oryginału w Wine jako źródło (NetServerInfo, PlayerID = gracz 2, Ping serwera) [pomiar]; nagłówek NfEvent, klasy zdarzeń dołączenia, sekwencja dołączenia klienta i odpowiedzi 0x0d / 0x0c [kod]; port `OaNetEvent` (test 5/5, REQID identyczne z oryginałem); `siec_udp` 0.3.9 (wymaga restartu); kod misji bez zmian (bez regresji) | R2 |
| 191 ✅ | **blok gra sieciowa (dalej):** R2 — pełne dołączenie do serwera oryginału w Wine: TYPE_SET / NAME_SET / 0x15 / PLAYER_REQ → 0x0d (przyjęty) i PLAYER_CREATE gracza serwera; odmowa przy wczytywaniu (0x10000009) [pomiar]; obsługa PLAYER_REQ z kodu (0x1005a610); port `server_accept` / `server_reject` (test 7/7, bajty jak oryginał); kod misji bez zmian (bez regresji) | R2 |
| 192 ✅ | **blok gra sieciowa (dalej):** R2 — dołączenie z `siec_udp` 0.3.9 automatycznie, serwer oryginału ogłasza gracza („oatest przyłączył się do gry.”) [pomiar]; MISSION_REQ bez odpowiedzi, odpowiedź serwera z kodu (CONSOLE_VAR, MISSION_SET); serwer zamyka połączenie po kilku sekundach — przyczyna dalej; kod portu bez zmian (bez regresji) | R2 |
| 193 ✅ | **gra sieciowa (jeden blok, prośba użytkownika):** R2 — grywalna w porcie: `OaNetGame` (serwer / klient, dołączenie jak oryginał, pojawienie, stan, wystrzały, trafienia, zestrzelenia, wynik, wyjście, ustawienia serwera), okno pojedynku z listą serwerów, odrzucanie powtórek w transporcie; testy 2 i 3 instancji, regresja 20/20 identyczna; R23 — gracze sieciowi zamiast botów w grze sieciowej | R2, R23 |
| 194 ✅ | **gra sieciowa (zgodność rozgrywki, część 1):** R2 — klient oryginału na `siec_serwer` (oa_test_mcp 0.4.0–0.4.4, serwer w tle z regułami) dołącza aż do prośby o poziom: baza typów (138 × REQID → SETID), MISSION_REQ → MISSION_SET „Dogfight”, protokół przesyłania pliku i GCCS z kodu, Ping obok komunikatu pewnego psuje odbiór klienta oryginału [pomiar]; port: serwer zgodny z tą sekwencją (baza typów, netlevel / nl_checksum / MISSION_SET, przesyłanie poziomu, Ping przy bezczynności) — test 11/11, port↔port bez zmian; R32 — GCCS w grze sieciowej (kod + port); kod misji bez zmian (bez regresji) | R2, R32 |
| 195 ✅ | **gra sieciowa (zgodność rozgrywki, część 2):** R2 — odpytywanie sieci = `NfMain::SetTime` (0x100485a0) z pętli exe tylko przy aktywnym oknie (0x410ded / 0x410caf); utrata potwierdzonego komunikatu zatrzymuje kolejkę Receive (0x10056b90) na zawsze — przyczyna niestabilności klienta w Wine; mapa 0xe1 kodów zdarzeń; sekwencja pojawienia gracza (SPAWNED, SETPOS, SETMATRIXROT, SETROOM, SETSECONDARYACTOR) z kodu; port bez zmian (bez regresji) | R2 |
| 196 ✅ | **gra sieciowa (zgodność rozgrywki, część 3):** R2 — przyczyna gubienia komunikatów klienta oryginału: drugi wątek odbioru 0x10056890 na tym samym NfClient (0x100563e0 nie zatrzymuje starego), budzony Pingiem narzędzia do gniazda listy serwerów; oa_test_mcp 0.4.5 (Ping tylko po Connect, test 8/8); pełne dołączenie i pojawienie samolotu oryginału pod Wine; nagrane i opisane z kodu: prośba 0x17 → odpowiedź serwera 0x18 (pozycja, macierz, id pokoju), sekwencja tworzenia pojazdu (0x89, 0xd7–0xdc, 0x6d/0x70/0x72, 0x37/0x38, plik naklejki 0x20000005, 0x19, 0x90, 0x31, 0x92), stan lotu 0x1000000 (92 B) wysyłany wg odchyłki (4.0 / sterowanie / 0.25); port bez zmian zachowania (komentarz w net_udp.gd) | R2 |
| 197 ✅ | **gra sieciowa (zgodność rozgrywki, część 4):** R2 — id pokoju = licznik CcWorld (świat 0, pokoje 1… w kolejności CCF) [kod + pomiar 0x18 → łazienka]; strzał 0xb9 (u32 1/0) i plik naklejki 0x20000005 → 0x30000007 [pomiar]; obrażenia tylko u serwera (APPLYDAMAGE → HEALTH_SET 0x84), STATE_REQ co 133 ms [kod]; port: pojawienie 0x17/0x18, sekwencja tworzenia 0x89…0x92, stan 0x1000000 wg odchyłki z kukłami symulującymi lot, strzał 0xb9/0xba, obrażenia serwera z 0x84, baza typów u klienta, odpowiedź na naklejkę; rozszerzenie: pęd / moment pędu; test 2 instancji (zestrzelenia i wynik po obu stronach), testy sieci 0 błędów, pojedynek z botami bez zmian; oa_test_mcp 0.4.6 (`port_uruchom`) | R2 |
| 198 ✅ | **gra sieciowa (zgodność rozgrywki, część 5):** R2 — klient oryginału widzi serwer portu na liście i łączy się (port uruchomiony narzędziem na komputerze z grą) [pomiar]; dalszy przebieg przerwany przez osierocony proces portu (podmiana binarki narzędzia w trakcie testu); oa_test_mcp 0.4.7 / 0.4.8 (`port_zakoncz sieroty`, wymaga restartu); port: `OA_LOG_FILE`, adres NetServerInfo z sieci domowej | R2 |
| 199 ✅ | **gra sieciowa (zgodność rozgrywki, część 6):** R2 — **klient oryginału gra na serwerze portu**: dołączenie, baza typów, plik poziomu z portu, pojawienie 0x17 / 0x18, kukła z sekwencji klienta, stan 0x1000000, strzał 0xb9, samolot portu na radarze klienta [pomiar]; poprawione: zdarzenia aktorów tylko po INIT_REQ (klient padał w NfActor 0x10026086), Ping serwera co 1 s (zerwanie po 10 s); `OA_NET_RAW`; obrażenia 0x84 wobec klienta oryginału i zestrzelenia — dalej | R2 |
| 200 ✅ | **gra sieciowa (zgodność rozgrywki, część 7):** R2 — zestrzelenia w formacie oryginału: siecią tylko 0x1c / 0x1e / 0x23, 0x93 i 0x8 lokalnie (0x10057910) [kod]; 0x93 dla usuniętego aktora wywracał klienta oryginału (0x10017af0) [pomiar]; własne zniszczenie 0x33 + DELUID [pomiar]; **klient oryginału ginie od 0x84 serwera portu bez awarii, odradza się, port liczy wynik** [pomiar]; napisy zdarzeń w tablicy znaków gry, nie CP1250 [pomiar]; **port jako klient serwera oryginału**: 0x17 z numerem 0 (0x1005a340; −1 dawało 0x18 w (0,0,0)), boty serwera (uid 0xfe…) jako kukły bez gracza, lokalne samoloty skryptu ukryte; serwer portu rozsyła własne samoloty skryptu jak boty oryginału [pomiar]; brak 0x1c / 0x23 od serwera oryginału przy zestrzeleniu przez bota, liczniki klienta oryginału, broń dodatkowa ze znajdźki — dalej | R2 |
| 201 ✅ | **gra sieciowa (zgodność rozgrywki, część 8):** R2 — znajdźki tylko u serwera (0x89 Pu… / 0x6d / 0x72 / 0x6e / 0x87, zabranie 0x3c) i OnPickedUp jako zdarzenia do właściciela (0x42 rodzaj bez „Wp”, 0xdd, 0xdb, 0x7f) [kod + pomiar]; broń ogłaszana przez właściciela (0x89 / 0xd8 / 0xd7 / 0xdc / 0xda) — klient oryginału dostał rakiety z serwera portu [pomiar]; pociski broni dodatkowej jako aktory 0x89 „Wp…AmmoTech…” + 0xe2 [pomiar] — w obie strony z oryginałem bez awarii; Destroy samolotu = AfVehicle 0x10020840 (vtable AirCraft) [kod], brak 0x23 od serwera oryginału dalej niewyjaśniony; liczniki NfPlayer klienta oryginału, obiekty poziomu serwera — dalej | R2 |
| 202 ✅ | **gra sieciowa (zgodność rozgrywki, część 9):** R2 — **zniszczenie pojazdu klienta liczy serwer** (Destroy po 0x33 / obrażeniach) [kod + pomiar w pamięci serwera oryginału: port wysyłający też 0x23 dawał podwójne śmierci, po zmianie 1 = 1]; klient wysyła tylko 0x33 + DELUID i liczy swoją śmierć u siebie; serwer portu liczy z 0x33 / kolejnego trafienia, sprawca = ostatnie obrażenia, bez 0x23 do ofiary [pomiar]; koniec gry komunikatem 0x8 od serwera (Dogfight.mode) [kod]; obiekty poziomu serwera zmierzone (0x89 Ia… + 0x73 nazwa + 0xbc / 0x1000000; zdarzenia 0xbd / 0xbe / 0xc0 / 0xc1) — synchronizacja dalej | R2 |
| 203 ✅ | **gra sieciowa (zgodność rozgrywki, część 10):** R2 — obiekty poziomu w sieci: serwer portu tworzy je klientom jak serwer oryginału (0x89 Ia… / 0x73 nazwa / 0xbc) i rozsyła zmiany 0xbd / 0xbe; klient mapuje po nazwie i stanu sam nie zmienia; klient oryginału tworzy te obiekty i przyjmuje zdarzenia bez awarii [pomiar]; pomiar zmian stanu na serwerze oryginału nieudany (lot w łazience, obrót samolotu w pamięci) — skutek wizualny u klienta oryginału i dane zdarzeń szyb / wanny — dalej | R2 |
| 204 ✅ | **gra sieciowa (zgodność rozgrywki, część 11):** R2 — **klient oryginału na serwerze portu gasi / zapala światło i otwiera drzwi wg 0xbd / 0xbe portu** [pomiar, zrzuty]; IaLightswitch z kodu (trafienie u serwera → 0xbd/0xbe pewnie do wszystkich, INIT_REQ → 0xbb/0xbc stan światła) — port poprawiony (0xbb/0xbc przy dołączeniu, znaczenie 0xbd = włącz); obrót samolotu w pamięci przez kwaternion bryły `+0x284` [pomiar]; trafienie przełącznika na serwerze oryginału nieudane; zdarzenia drzwi / szyb oryginału — dalej | R2 |
| 205 ✅ | **gra sieciowa (zgodność rozgrywki, część 12):** R2 — IaDoor z kodu (stan 0x1000000 przy dołączeniu: kąt, krok, flagi otwarte / zamknięte; 0xbd / 0xbe ignorowane w stanie docelowym) — klient portu przyjmuje stan drzwi; **broń ciągła = 0xdf EVENT_WEAPON_SETBEAM {u8} do broni** (pomiar klienta oryginału z cewką Tesli) — port wysyła i odbiera 0xdf, 0xba usunięte; 0xe0 (cel wiązki), szyby IaBreakable, wanna — dalej | R2 |
| 206 ✅ | **gra sieciowa (zgodność rozgrywki, część 13):** R2 — 0xe0 cel wiązki z kodu (Projectiles: {uid celu, 0} przy zmianie, 0 przy wyłączeniu) — port wysyła i stosuje; szyby IaBreakable z kodu (obrażenia u serwera, 0xbf rozbicie z Broadcastem, INIT_REQ 0xbb rozbita / 0xbc cała) — port: rozbija serwer, klient z sieci, test na Chaos_And_Disorder [pomiar]; wanna, stan drzwi od serwera portu, gra zespołowa — dalej | R2 |
| 207 ✅ | **gra sieciowa (zgodność rozgrywki, część 14):** R2 — gra zespołowa z kodu Dogfight.mode: 0x15 {drużyna} od gracza (właściwość 8 typu / numer + 10), komunikat dołączenia 0x8 z maszyny gracza ze stałą nazwą strony „Axis” / „Allied” / „Neutral” [kod + pomiar klienta oryginału: 0x15 {1}, „… do sił Allied.”]; port wysyła i stosuje 0x15, komunikat tylko od dołączającego; wanna, stan drzwi od serwera portu, 0xe0 z oryginałem — dalej | R2 |
| 208 ✅ | **gra sieciowa (zgodność rozgrywki, część 15):** R2 — wanna (IaBathtub) z kodu: zachowanie (poziom, korek, kurki, strumień, klatki), 0xc5 / 0xc6 tylko od serwera, stan 0x1000000 23 B z numerem kolejnym (INIT_REQ / STATE_REQ co 133 ms) [kod]; klient oryginału przeszedł cykl wysłany przez serwer portu [pomiar pamięci]; komunikat 159 „połączył się” z konstruktora Dogfight.mode [kod + pomiar]; wyjście gracza 0x1b / 0x33 {0} zgodne, napis „opuścił grę” to projekt własny; adres w NetServerInfo dobierany do pytającego (most 10.0.3.1 blokował dołączenie) [pomiar]; stan drzwi od serwera portu, 0xe0 z oryginałem — dalej | R2 |
| 209 ✅ | **gra sieciowa (zgodność rozgrywki, część 16):** R2 — przegląd 54 kodów zdarzeń z nagrań oryginału; dodane 0x12 PLAYER_TYPE_CHANGE (serwer i klient), 0x7d APPLYDAMAGE od klienta (serwer liczy obrażenia kukły), 0x41 WEAPON_USE (wysyłka właściciela), ogony samolotu jako aktory serwera (0x89 Fx… / 0x88 / 0xa0–0xb8, tylko na serwerze — AirCraft 0x10002300 IsServer) [kod + pomiar]; klient oryginału stabilny z ogonami i 0x12; obraz wanny w ruchu w porcie; stan drzwi od serwera portu, 0xe0 z oryginałem, pola 0x38 — dalej | R2 |
| 210 ✅ | **blok zamykający grę sieciową (Etapy 210–214 w jednym):** R2 ✅ — stan drzwi 0x1000000 z kodu, 0x38 = naklejki, 0xe0 = ogniwa łańcucha [pomiar Tesli z oryginałem], ogony z sieci u klienta, 0x7d od klienta portu; okno MmMultiplayer i DogfightSetup z kodu (zakładki, książka adresowa, ustawienia) [kod + zrzut oryginału]; pobieranie brakującego poziomu z paskiem DownloadProgress; limit czasu tylko u serwera; R23 ✅; R32 ✅ (GCCS z pliku); R13 — różnica AI zmierzona przez sieć (oryginał 4 zestrzelenia / 0 rozbić w 234 s, port 0 / 2 w 168 s) — przyczyna dalej | R2, R13, R23, R32 |
| 211 ✅ | **AI (R13):** współczynnik ciągu +0x568 z kodu (spadek po zderzeniach 0x100081dc, odbudowa 0x10003d36) w OaAircraft; logika lotu AI ponownie zgodna z kodem; port trafia stojący cel (pomiar Etapu 210 błędny w tym punkcie); regresja 20/20, nowa baza czasów (8 misji zmienionych); zostaje rzadki ogień i rozbicia bota w łazience | R13 |
| 212 ✅ | **AI (R13):** stan AfAI oryginału z pamięci serwera w Wine (stery, gaz, zadanie, podłoga / sufit, przegródki, seria); błąd metody Etapu 210 (gaz joysticka klienta testowego) — `OA_NO_JOY`; oryginał też się rozbija; skan celów po 2 aktorów i atak 10 s z kodu (port atakował bez przerwy); Mustang portu żyje 600 s jak w oryginale (≈ 9 min); regresja 20/20, nowa baza czasów | R13 |
| 213 ✅ | **AI (R13):** otarcia bota — pomiar portu i oryginału (prędkość, nurkowanie zgodne; obrażenia od otarć ok. 10× częściej, przeszkody wykrywane bliżej); wachlarz, ster wysokości, unik, sufit / podłoga zgodne z kodem; `OA_AI_THINK` po wszystkich sterach; zachowanie portu bez zmian (bez regresji) | R13 |
| 214 ✅ | **AI (R13):** zapis 100 Hz Mustanga w oryginale (2 × 100 s, oryginał deterministyczny), odtworzenie odcinków w porcie (`tests/_replay.gd`): lot, uniki i uderzenia zgodne do 0.2 j. / 10° po 2.4 s; obrażenia i spadek ciągu ze zderzeń tylko z graczem-właścicielem `+0x84` (boty 0) — `player_owned`; znak steru w stanie sieciowym 0x1000000; regresja 20/20, nowa baza czasów | R13, R2 |
| 215 ✅ | **AI (R13):** zapis 140 pól AfAI; pętla zamknięta (`tests/_replay.gd` tryb `ai`): postrzeganie 24/24, decyzje 24/24, 19 odcinków 3 s — mediana 0.095 j. (było 0.53); myślenie co 9 kroków pojazdu (0.108 s) i stery jako liczby całkowite z kodu; regresja 20/20, nowa baza czasów | R13 |
| 216 ✅ | **AI (R13):** `+0x7c4` = pomijanie wrogich samolotów (IsAirCraft; bombowce); lista skanu = lista silnika od najnowszego, bez znajdziek / broni (pomiar pamięci serwera); aktor w promieniu 8 j. kończy krok, szyk w kroku skanu; atak 30 s (kod + pomiar, port miał 10 s); `+0x434` bez warunku „w locie”; regresja 20/20, nowa baza czasów | R13 |
| 217 ✅ | **AI (R13):** AIControls z kodu (wartości `+0x3a4`, ogień = kontrolka 5); ogień Mustanga do stojącego klienta — 1 myślenie przy cos 0.971, 2 trafienia MGun; duże obrażenia = zderzenia z pojazdem właściciela (sprostowanie 216); atak 30.0 s / port 29.9 s; `oa_test_mcp` 0.4.9 (`pamiec_zrzut` poprawiony, po restarcie); zachowanie portu bez zmian (bez regresji) | R13 |
| 218 ✅ | **AI (R13):** zapis pełnego stanu AfAI w ataku na stojącego klienta (`OA_NET_SPAWN_POS`); test decyzji z celem (`OA_REPLAY_TARGET`): ogień 45/45, stery 38/45 (±1) po poprawce boku celu z poziomego „prawo” (0x1000a379); pętla zamknięta w ataku zgodna 2–4 s; regresja 20/20, nowa baza czasów | R13 |
| 219 ✅ | **AI (R13):** myślenie co 9 kroków potwierdzone (0.120 s = próbkowanie), kolejka zadań AfAItaskScheduler w ms (atak bieżący od następnego myślenia), zerowanie lotek / steru wysokości w każdym myśleniu (0x1000a4a4), kolejność kroku AfVehicle (Physics przed zderzeniami, 0x1001bb49); test decyzji w ataku 45/45, testy 214 / 215 bez zmian; regresja 20/20, nowa baza czasów | R13 |
| 220 ✅ | **AI (R13, ocena):** pomiar przez sieć — oryginał (Wine, zapis pamięci 3 × 105 s) i port↔port (4 ziarna, 420 s) w tym samym układzie: rozbicia botów w obu, wynik minutowy chaotyczny; ziarno MSVCRT rand() z zegara / `--seed` (srand(timeGetTime()) 0x41609e); R13 ✅, OQ 44 ✅, R61 (nowe) — statystyka trafień; regresja z `--seed=1` bez zmian | R13, R61 |
| 221 ✅ | **audyt 2:** przegląd oznaczeń portu (skrypty, C++, dokumenty) i OPEN_QUESTIONS — 12 punktów OQ zamkniętych jako nieaktualne, 6 nieaktualnych komentarzy / wpisów poprawionych, inwentarz odświeżony, nowe pozycje R62–R88; kod portu bez zmian działania (bez regresji) | R62–R88 |
| 222 ✅ | **blok menu i obraz (część 1):** R62 stronicowanie odprawy i opisu misji z kodu (bez porównania w Wine — OQ 73), R63 `+camera_rear` i kamery camera0…2 z AfEngine (poprawka Etapu 142); zmiany tylko w menu i widoku, bez regresji | R62, R63 |
| 223 ✅ | **blok menu (część 2):** R67 ✅ pasek ładowania misji z etapami NfMission (`OaLoading`), R65 ✅ wiersze klawiszy Opcji z kodu (+ poprawka `pause_toggle`), R66 ✅ oś przepustnicy z kodu, R64 częściowo (suwak poziomy z kodu, GadButton odczytany); regresja 4 misji identyczna | R64–R67 |
| 224 ✅ | **blok fizyka i efekty:** R69 ✅ licznik spoczynku na krok, R70 ✅ flagi wody z bloku A, R71 ✅ klatki wanny (woda kolizji już ruchoma), R73 / R74 ✅ ślady wybuchów FxExplosion i podwodnych, R75 zostawało wtedy otwarte (OQ 71; zamknięte w Etapie 247), R76 ✅ sprawdzone; regresja 20/20 — nowa baza (AxM8, AxM10 kończą się sukcesem) | R69–R76 |
| 225 ✅ | **blok sieć i statystyka:** R82 ✅ pliki naklejek w sieci z kodu (test trzech instancji), R83 częściowo (aktor wybuchu 0x89 + DELUID po 5 s), R81 ✅ wspólny ciąg MSVCRT rand() (`OaRand`), R61 bez pomiaru (wymaga Wine) — przechodzi dalej; regresja 20/20 — nowa baza | R61, R81–R83 |
| 226 ✅ | **reszta P3 (część 1):** R84 ✅ Packlist.ini z kodu, R64 częściowo (GadTextEdit z kodu), R68 częściowo (napisy: Esc / spacja), R72 ✅ ustalone z kodu, R88 — 12 oznaczeń zamkniętych; regresja 4 misji identyczna, testy menu bez błędów | R64, R68, R72, R84, R88 |
| 227 ✅ | **reszta P3 (część 2):** R64 — licznik Esc menu w grze i LPM menu z kodu ImStandard::Input (0x405760), R68 ✅ okno GuiMessage z postępem w pojedynku (`OaGuiMessage`); test pauzy `OA_KEYS` (3 przypadki), ustawienia gracza 0 błędów, pojedynek z oknem i bez; regresja 4 misji identyczna | R64, R68 |
| 228 ✅ | **reszta P3 (część 3):** R80 ✅ AfAIrouter z kodu (BuildPaths z pamięcią, kolejność węzłów i portali, koszt podwórek), R85 ✅ (OQ 8 / 12 / 50; znaki obrotu podglądu GuiMultiplayer), R88 — 2 oznaczenia zamknięte; regresja 20/20: 18 bez zmian, AM10 176.55, AxM10 371.82 — nowa baza | R80, R85, R88 |
| 229 ✅ | **reszta P3 (część 4):** R86 ✅ (OQ 21–23; test OrbitCamera3D), R87 ✅ (diagnostyka `OA_R87`, trafienia IaBreakable / IaFlammable przez wielokąty z kodu); regresja 20/20: WYNIK zmieniony w AxM5 (84.28 → 92.55) i AxM10 (368.28 → 353.88), reszta tylko po zakończeniu misji — nowa baza | R86, R87 |
| 230 ✅ | **reszta P3 (część 5):** R78 ✅ mapa światła na siatkach rysowanych pokoju (color2, tryb +0x3c, aktorzy; `OaAircraft.light_polys_tris`), poprawka pokoju siatek (`extras.room`); test rzutnika 15/15, zrzut ognia w kominku; regresja 20/20 — bez zmian | R78 |
| 231 ✅ | **R78 (dopełnienie):** uproszczenia mapy światła z kodu — kula obiektu (GetCurrentRadius 0x10021270, promień siatki AddVertex), +0x154 świateł efektów = 0 (konstruktor), portale +0x112 (SetPortal) bez warstwy, tylne ściany odrzucane (0x10020058), widoczność siatek co klatkę; regresja 20/20 identyczna | R78 |
| 232 ✅ | **reszta P3 (część 6):** R77 ✅ kolejność warstw z kodu CcCamera::Render / RenderLayerPolys (listy +0x20, rzutniki pokoju, CcLinkSort), naklejki dzielone według mieszania wielokątów; usunięty priorytet 2 przezroczystych materiałów pojazdów; regresja 4 misji identyczna | R77 |
| 233 ✅ | **w Wine (część 1):** R79 ✅ lista formatów tekstur gtDirect3D z pamięci gry (wariant `flap*` = `argb8888`, jak port) i mapowanie DDPIXELFORMAT → GT z kodu; menu w Wine nie przyjmowało kliknięć (OPCJE) — R64 dalej; bez zmian w kodzie portu | R79 |
| 234 ✅ | **R88 (przegląd):** 5 oznaczeń `[do sprawdzenia]` zamkniętych (4 nieaktualne w NETWORK, znak x kamery), 4 odsyłacze w historii AUDYT, zderzenia kukły zawężone z kodu AirCraft.type; zostaje 8, wszystkie w Wine; bez zmian działania portu (komentarz w mission_game.gd) | R88 |
| 235 ✅ | **narzędzia do Wine:** `oa_test_mcp` 0.5.0 — przeciągnięcie myszą (wciśnięcie, ruchy, puszczenie) dla testu R64; binarka podmieniona, działa po restarcie aplikacji Claude; R83: `+0x4` instancji = kontener listy (AfEngine 0x1005cbe0) [kod], bajt `+0x4` kontenera otwarty; bez zmian w porcie | R64, R83 |
| 236 ✅ | **w Wine (część 2):** R64 ✅ — GadButton wykonuje się po puszczeniu poza nim [pomiar Wine], port poprawiony we wszystkich oknach; strzałki suwaka poziomego z kodu; testy menu bez błędów; zmiany tylko w menu (bez regresji misji) | R64 |
| 237 ✅ | **w Wine (część 3):** OQ 62 ✅ — ogień w kominku AxisMission5 w Wine (przeniesienie samolotu zapisem pamięci, zapłon strzałem) a port: mapę światła ma tylko pierwsze światło efektu (AfFX, SetLightMap), drugie światła bez mapy — port poprawiony (ściany paleniska jak w grze); menu gry obsługiwane osobnym wciśnięciem / puszczeniem (`oa_test_mcp` 0.5.0); regresja 4 misji identyczna | R78 |
| 238 ✅ | **światła ogonów:** dwa CcLight ogona ognia (AfFX 0x1000d497 / DD 0x1000dda9) zależą od bajtów typu +0x58/+0x59, które zeruje tylko konstruktor bazowy 0x1000cc50 i nic ich nie ustawia [kod]; w działającej grze oba typy ogonów ognia mają 0 [pomiar Wine] — martwy kod, port bez świateł ogonów zgodny | — |
| 239 ✅ | **R83 / R88:** bajt `[+0x4]+0x4` = NfUIDHeap::IsLocalHeap (konstruktor 0x1005cf60, 0x10002470); sterta gracza lokalna tylko na jego maszynie (Connect `push 1`, EVENT_PLAYER_CREATE `push 0`) — obrażenia ze zderzeń kukły liczy maszyna właściciela, nie serwer [kod]; port: kukła sieciowa bez obrażeń ze zderzeń; test sieci port↔port bez zmian (10 zestrzeleń), misje kampanii bez zmian | R83, R88 |
| 240 ✅ | **R88:** klasa 0x1000001 pojazdu = sterowanie, odbierana, nigdy nie wysyłana [kod]; przy okazji zdarzenia trybu pojedynku 0x1000001 / 0x1000002 — nowa runda po końcu gry (Reset + Start misji, ResetStats, muzyka) [kod] → R89 (nowe); bez zmian w porcie | R88, R89 |
| 241 ✅ | **R89 ✅:** nowa runda gry sieciowej z kodu Dogfight.mode (serwer: 0x1000001, pojazdy i wyniki od nowa, 0x1000002; klient: ResetStats, cd_play 7…11, time_scale 1); 0xf PLAYER_ACTIVATE po INIT_REQ jak klient oryginału [pomiar]; bez ponownego skryptu misji [uproszczenie]; test port↔port: dwie rundy po 10 zestrzeleń; misje kampanii bez zmian | R89 |
| 242 ✅ | **w Wine (część 4):** nowa runda z klientem oryginału na serwerze portu [pomiar]: 0xf po wczytaniu, przy nowej rundzie FreeUIDs (DELUID efektu od razu), INIT_REQ ×2 i 0xf, wyniki 0 / 0, druga runda działa; sprostowanie Etapu 240 (0x1000001 → FreeUIDs, nie GetSnapshot); port jako klient i serwer odtwarza tę sekwencję; test port↔port dwie rundy | R89, R88 |
| 243 ✅ | **w Wine (część 5):** liczniki NfPlayer klienta oryginału na serwerze portu z pamięci — gracz serwera 0 / 1, klient 0 / 0 wobec serwera 1 / 1 i 0 / 1: ofiara nie dostaje 0x1e / 0x23 (reguła Etapu 202), klient sam wyniku nie liczy [pomiar + kod]; bez zmian w porcie; `port_zakoncz sieroty` przed uruchomieniem | R88 |
| 244 ✅ | **w Wine (część 6):** znacznik trzymanego obiektu edytora — parametry CcProjector z pamięci gry (łóżko z baldachimem, df_1) = port (tryb, kolor, osie, głębokość 30; środek / półwymiar z o 0.027 j. — bryła szablonu AABB w porcie); GRAV (0, 0, 0) niesprawdzone (panel nie reagował); bez zmian w porcie | R88 |
| 245 ✅ | **w Wine (część 7, zgoda na zapis naklejki):** R82 — plik naklejki klient oryginału → serwer portu (0x30000008, zapis 16402 B) i klient portu → serwer oryginału (plik w kopii, md5 jak wzór) [pomiar]; zmienna testowa `OA_NET_TEST_STICKER` | R82, R88 |
| 246 ✅ | **w Wine (część 8, wszystkie 4):** R61 ✅ (serwer oryginału: 0 i 13 trafień, port 0–12), GRAV (0, 0, 0) ✅ z kodu (NaN odrzuca wielokąty — znacznik niewidoczny), meble za portalem ✅ (łóżko w kuchni widoczne z jadalni), R83 ✅ (nazwy $uniqueN z SetUniqueName, dekodowanie nazw 0x73, IaBreakable w sieci, bronie kukieł z oryginałem); regresja 4 misji identyczna, test sieci 0 błędów | R61, R83, R88 |
| 247 ✅ | **R75 ✅:** rzutnik cienia pokoju według warunku CcWorld::FreezeAll (bez aktorów i obiektów z danymi Ia) [kod]; diagnostyka `OA_R75` — 5 misji bez różnic (AM7 `IaSpraycan1` usunięty z malowania); regresja 4 misji identyczna | R75 |
| 248 ✅ | **audyt 3 (przegląd końcowy):** liczniki oznaczeń, 0 otwartych [do sprawdzenia], nieaktualne komentarze w 4 skryptach poprawione (regresja identyczna), OPEN_QUESTIONS przejrzane — 5 zamkniętych bez znacznika, reszta → R90–R98 | R90–R98 |
| 249 ✅ | **R90, R92 (formaty i renderer, część 1):** R90 ✅ znak roll `.level` z kodu (CcAxisRot::Set, macierz Cc 0x1000eae1 — wzór portu potwierdzony); R92 ✅ brak testu alfy, tryb głębi 3 dla wielokątów z mieszaniem, adresowanie WRAP z przycinaniem warstw [kod] i brak powtórzeń cienia przy zmniejszonym rzutniku [pomiar Wine]; zmiany tylko w komentarzach i dokumentach (bez regresji) | R90, R92 |
| 250 ✅ | **R91, R93, R94 (formaty i renderer, część 2):** R91 ✅ siatki spoza poddrzewa nie są tworzone (SetParent, MakeInstance) [kod]; R93 ✅ 0x4101 = dynamiczne BSP obiektu, mgła bez skutku w Direct3D, MODL / IAOB rozpoznane [kod]; R94 ✅ PaintProjection: naklejki tylko na stronie zwróconej do rzutnika, ślady przez portale [kod] — port poprawiony (skins.gd, effects.gd, projector.gd, test 16/16); R99 (nowe) reflektor z kodu; regresja 4 misji identyczna | R91, R93, R94, R99 |
| 251 ✅ | **R99 ✅ reflektor (w Wine):** pomiar AfCannon i macierzy węzłów w AlliedMission7, flaga pokoju +0x4c = światło włączone; reflektor przeniesiony z kodu; przy okazji siatki wież i luf jednostek naziemnych przepięte pod węzły działa (wcześniej nie obracały się), obrót spoczynkowy węzłów jak AfCannon, położenie działa z węzła; regresja 20/20 — nowe czasy AM4 152.78, AM8 314.30, AxM8 314.32 | R99 |
| 252 ✅ | **dopełnienie R99:** wieże okrętów (water_unit.gd) jak AfCannon — siatki pod węzłami działa, obrót spoczynkowy zastąpiony, położenie działa z węzła; pochylenie startowe wszystkich dział = środek Restrict (czołg −0.314, plot. −0.707, stanowisko i okręty −π/4) [kod]; regresja 20/20 — nowe czasy AM4, AM7, AM8, AxM2, AxM8, AxM9, AxM10 | R99 |
| 253 ✅ | **R96 ✅ sterowanie:** mouseview / mouseinvert bez użycia poza zapisem user.ini (gra+0x38 / +0x39) [kod]; przyciski myszy w locie „bind mbuttonN” (indeks DirectInput) — port poprawiony (wcześniej „mouseN” i bez poleceń z wciśnięcia); kursor menu z przyspieszeniem s·0.001·d·|d|, domyślnie 100 [kod + pomiar Wine] — domyślny suwak 50 → 100, kursor systemowy [uproszczenie]; zrzut TGA z opisem 0x20 jak GtTga::Save; test 13/13, regresja 4 misji identyczna | R96 |
| 254 ✅ | **R95 ✅ interfejs:** GadImage, zdarzenie 6 listy, MmLogin, GadTextbox, przewijanie wyników — z kodu, port zgodny; poprawione: bęben GadCounter przy wartości ujemnej (WRAP), kolejność dzieci okna, zaznaczenie po ListImages (MmNewPilot — pilot09 jak w Wine), kursor GadTextEdit, zdjęcie odprawy z kliku, msgwin w kampanii; nowe R100 (ImInfo / ImMpMessage) i R101 (podświetlenie odnośnika); testy pilotów 24/24, opcji 18/18, regresja 4 misji identyczna | R95, R100, R101 |
| 255 ✅ | **R100 (ImInfo):** okno „Mission info” pod Tab w kampanii z kodu 0x406e20 (zakładki Cele / Historia / Mapy, Esc / Enter / Close, Tab) — zrzuty portu zgodne z Wine; poprawki z pomiaru: kolejność map (GadImage bez klucza sortowania → odwrócone wyliczanie); potwierdzone w Wine: zdjęcie odprawy zmienia klik, nie najechanie (Etap 254); nowe R102 (kamera w pauzie); regresja 4 misji identyczna | R100 |
| 256 ✅ | **R102 ✅ pauza:** zwalnianie / przyspieszanie czasu i krążąca kamera z kodu NfMission::RefreshCameraFx (0x1002c190), kierunek i kadry zgodne z Wine; klawisze w pauzie nie sterują pojazdem; regresja 4 misji identyczna | R102 |
| 257 ✅ | punkty 🔵 (wnioski) — decyzja użytkownika 2026-12-01: w kodzie 73 z 79 rozstrzygnięte (kod / pomiar Wine / rachunek, 15 poprawek portu), w dokumentach 142 → 126; zostaje 6 w kodzie (niżej) — dokończone w Etapie 258 | ✅ |
| 258 ✅ | **wnioski dokończone:** w kodzie 0 (było 6 + 15 ukrytych w innych oznaczeniach), w dokumentach 0 poza legendami i licznikami (było 126). Poprawki portu: podgląd ustawień gracza oświetlany CcLight w wierzchołkach, kolejność kamuflaży / naklejek bez odwrócenia [pomiar Wine], zakładka okna wyboru w edytorze, obrót podglądu −dt, krycie cząstek 1 − w² (bez A), fala uderzeniowa przy rozbiciu samolotu, rozprysk FxWaterSplash przy wejściu / wyjściu z wody; błędne przypisanie AfVehicle 0x1001c81d (to FxWaterSplash, nie FxMultiExplosion) → nowe R103 | ✅ |
| 259 ✅ | **R103 ✅ śmierć pojazdów [kod + pomiar Wine]:** sterowiec i lotniskowiec — własne sekwencje ginięcia (wybuchy w węzłach `expl%d`, plan destroyed, obrót, opadanie, koniec po 30 / 40 s) zmierzone w Wine i przeniesione (port zgodny co do położenia i orientacji); zwykłe pojazdy — FxExplosionAnim R = 2 z falą bez obrażeń obszarowych zamiast FxMultiExplosion; samolot przy zestrzeleniu — wybuch R = 2 i pęd := 0 (poniżej −30 znika od razu); zdrowie typu 500 / 500 / 160 (sterowiec, lotniskowiec, IaSteamEngine); dźwięk rozbicia wraku; ccf2gltf 0.7.4 `--root`, 2 nowe GLB, zadania launchera; nowe R104; weapons_test 0 błędów, regresja 4 misji: sukces, czasy zmienione zgodnie z kodem (AxM2 96.55, AxM5 106.68, AM3 sukces w 126.15) | R103, R104 |
| 260 ✅ | **R104 ✅ Destroy zestrzelonego samolotu [kod]:** punktacja, znajdźka, wynik pojedynku i TriggerKilled / TriggerSquadKilled przy rozbiciu albo trafieniu wraku (wybuch R = 1.4), wrak liczy się w eskadrze do Destroy; legenda: dopisany ⚪ (pytanie otwarte), R97 poprawione na 🟡; testy bez błędów, regresja 4 misji identyczna z Etapem 259 | R104 |
| 261 ✅ | **R100 ✅ ImMpMessage [kod + pomiar Wine]:** okno „Multiplayer message” pod `msgwin` w grze sieciowej (GadTextEdit 255 znaków, walidator, Esc / Enter), polecenie `message` (przedrostek nazwy, zdarzenie 0x08 w buforze 64 / 128 / 256 B), HUD ukryty przy oknie; odbiór długich wiadomości; zrzut zgodny z Wine; test dwóch instancji; poprawiony nieaktualny przypadek Denied w `net_udp_test` (0 błędów); regresja 4 misji identyczna | R100 |
| 262 ✅ | **wersja przenośna Linux (prośba użytkownika, poza pozycjami R):** AppImage z launcherem, konwerterami, Godotem i szablonem projektu, dane obok pliku (`OpenAirfix-dane/`); konwersja uzupełniona o domy edytora, tła, efekty, kamuflaże, import i kolizje (LAUNCHER.md „Dalej” 2 ✅); test w czystym katalogu — 0 błędów konwersji, AM1 / AxM5 jak w regresji | — |
| 262b–c ✅ | **poprawki wersji przenośnej po zgłoszeniach użytkownika:** katalog `converted/aircraft/` dla skryptów obok `aircrafts/` dla poziomów, mapy dogfight w `worlds_editor`; pierwszy odczyt osi joysticka bez zdarzenia (zmienne w `.data` zerowane — 0x445948…) — wcześniej gaz 50% od startu przy przepustnicy w środku | — |
| 263 ✅ | **R101 ✅ podświetlenie odnośnika [kod + pomiar Wine]:** wybór misji i odprawa — trafiony odnośnik, faza od 0 przy zmianie, jasność (1 − cos faza)·0.2 (w odprawie aktualizowana tylko poniżej 0.3), wygaszanie, błysk 1.0 po kliknięciu odnośnika obrazka; rysunek — dolna krawędź odnośnika, dwa trójkąty z normalną 2.75, kolor (1, 1, 0.812, (a − a⁶)·1.43); krok ekranu dostaje surowe takty QPC, w Wine 10 MHz (odczyt pamięci) → faza 80 rad / s, wygaszanie 25 / s | R101 |
| 264 ✅ | **R97 ✅ edytor domu [kod]:** spadanie stawianego obiektu klatka po klatce (v += d·dt·3, ruch v·dt·8 z kontrolą OBB w trybie spadania, |v|² > 45 → usunięcie, lądowanie przy kolizji albo |d|² < 0.001, znacznik czerwony → usunięcie), wejście ignorowane przy spadaniu; kursor ukryty przy trzymanym obiekcie; GDExtension: bez kontroli końcowej z obiektami dynamicznymi przy spadaniu (przebudowana, regresja 4 misji identyczna 44.82 / 96.55 / 467.03 / 106.68); pozostałe punkty R97 już z kodu (przegląd); self-test edytora 62 OK, 0 błędów — kryterium wysokości obrazu złagodzone do 0.01 (korekta styku OBB) | R97 |
| 265 ✅ | **R98 ✅ dźwięk i kody [kod]:** pętle broni wyładowczych przez czas włączonej wiązki (Start / Stop efektu co klatkę Refresh broni), „eject” raz na włączenie, „impact” działa przy trafionym aktorze; 0x404c10 = AfCheatCallback — kody „prometheus” / „icarus” z dźwiękiem `hidden` (AfCheat::Input: litery WM_CHAR, bufor 32, strstr); weapons_test 0 błędów (3 nowe przypadki), piloci 24/24, opcje 18/18, regresja 4 misji identyczna; nowe R105 (pozostałe kody) | R98, R105 |
| 266 ✅ | **R105 ✅ kody AfCheat [kod]:** `OaCheat` wspólny (frontend, edytor, autoload), „gogates” = wyjście z gry (Execute quit) z dźwiękiem `hidden` Sound\Ingame, „hacker” — tylko dźwięk (konsola → R106), edytor „extra” / „freerotate” (obrót Z / X wokół osi obiektu, kąty z macierzy); self-test edytora 66 OK, test odwrotności kątów, „gogates” kończy grę (3 s, kontrola bez skutku), piloci 24/24, regresja 4 misji identyczna; nowe R106 (konsola) | R105, R106 |
| 267 ✅ | **R106 ✅ konsola NfConsole [kod + pomiar Wine]:** wysuwanie, tło, kolory, kursor, czcionka System8, edycja wiersza (Backspace / Tab / Enter / Esc), Execute z komunikatem błędu, blokada klawiszy gry, „`” zamyka, „hacker” przełącza; polecenia portu w misji (use, camera, togglecamera, status, msgwin, screenshot, pause_toggle, message) i quit; zrzuty: menu i misja (tło 50 %), uzupełnianie „togg” → „togglecamera”; piloci 24/24, regresja 4 misji identyczna | R106 |
| 268 ✅ | **Audyt 4:** przegląd 94 oznaczeń [uproszczenie] — 11 nieaktualnych poprawionych, podział na tryb bez archiwum / projekt własny / widoczne z archiwum; nowe R107–R118 | R107–R118 |
| 269 ✅ | **R107 ✅** (nieaktualne — naklejki już bez oświetlenia jak RenderLayerPolys), **R108 ✅** tryb 1 sprite'ów i map światła jako „screen” s + d − s·d [kod gtDirect3D: kolor·krycie, INVDESTCOLOR / ONE]; zrzuty wybuchu i ognia, regresja 4 misji identyczna | R107, R108 |
| 270 ✅ | **R109 ✅** (impuls wybuchu nie dotyczy żadnej klasy używanej w danych — bez zmian), **R119 ✅ (nowe) kosiarka IaLawnmower** z Interactive.type: trasa path.dat w pętli, rozruch / zatrzymanie po trafieniu, dźwięki, koła; regresja 4 misji identyczna, AlliedMission10 bez zmian czasu (189.88) | R109, R119 |
| 271 ✅ | **R110 ✅** (pokój i obiekty cienia jak w kodzie, orientacja tekstury równoważna — rachunek), **R111 ✅** (światła znajdziek po zmianie pokoju; cienie statycznych już z R58), **R112 ✅** (bryła szablonu z wierzchołków, bez broken / shards / beam); edytor 66 OK, regresja 4 misji identyczna | R110–R112 |
| 272 ✅ | **R113 ✅** kolor warstwy mapy światła jak gtDirect3D (ftol, zawijanie, przeniesienie bitów), **R114 ✅** test bryły rzutnika z trójkątem portalu (SAT), **R115 ✅** pasek ładowania edytora domu (0–50 dom, 50–100 katalog); R116 — gałąź zderzenia kamery odczytana, zdarzenie do Wine; edytor 66 OK, projector_test 0 błędów, regresja 4 misji identyczna | R113–R116 |
| 273 ✅ | **R117 ✅** keyboard_reset przed ImInfo i menu Esc, zrzut ekranu bez gammy; testy sterowania 0 błędów (zrzut — z oknem), regresja 4 misji identyczna | R117 |
| 274 ✅ | **R118 ✅** drobne punkty: 10 nieaktualnych / przeklasyfikowanych oznaczeń, reszta opisana jako uproszczenia bez wpływu; kod bez zmian działania | R118 |
| 275 ✅ | **R116 ✅** kamera pauzy jako kula 0.4 z CcConstraint (NfMission::ProcessEvent, zdarzenie 5 przy pauzie): pomijanie typów 0 / 8, f −= \|Δ\|, patrzenie na pojazd; test pauzy AlliedMission1 (483 wypchnięć od podłogi, kamera wchodzi do hangaru jak w Wine, 0 błędów), regresja 4 misji identyczna | R116 |
| 276 ✅ | **porządek audytu:** 106 wierszy tabeli etapów z 🟡 odhaczonych (wszystkie ich pozycje R / OQ zamknięte później — sprawdzone skryptem), inwentarz: R97 / R98 / R101 z numerami etapów zamknięcia; zostają świadome różnice: 🟠 boty w pojedynku bez sieci, 🟡 brak IPX; kod bez zmian | — |
| 277 ✅ | **Audyt 5:** znaczniki w C++ / bibliotekach i rzadkie ([hipoteza], [założenie]) rozstrzygnięte; poprawki z kodu: korkociąg zestrzelonego (R120), „use next” i wybór broni ze znajdźki (R121), zaczepy broni (R122), światła efektów na obiektach (R123), kolejność pilotów MmLogin (R124, Wine); wszystkie testy 0 błędów, regresja 20/20, Wine: MmLogin i menu zgodne, AppImage | R120–R125 |
| 278 ✅ | **E1 (wersja rozszerzona):** jeden launcher, dwie niezależne gry — Classic 1.0 w `classic/godot` (zamrożona, dane „OpenAirfix”) i Rozszerzona w `godot` (dane „OpenAirfix Rozszerzona”), zasoby wspólne; uruchamianie oryginału przez Wine usunięte z launchera; AppImage z obiema grami; regresja obu gier = baza | — |
| 279 ✅ | **E2 (Rozszerzona):** ekrany 16:9 / 21:9 (3440×1440) — przegląd (Hor+, HUD 16:9 / pełna szerokość, skala h/480 już były), nowe wypełnienie pasów pokoju malowania, edytora i ekranów ładowania (OaSideFill); regresja 4 misji = baza, edytor 0 błędów, piloci 24/24 | E2 |
| 280 ✅ | **E3 (Rozszerzona):** jakość obrazu — anizotropia, rozdzielczość renderowania 3D (supersampling), alpha to coverage, ekran Obraz; plan: E7 generator proceduralnych poziomów; regresja 4 misji = baza, testy 0 błędów | E3 |
| 281 ✅ | **E4 (Rozszerzona):** sterowanie — ekran Sterowanie…, lot myszą jako opcja (przechwytywanie kursora, martwa strefa), profile pada / joysticka, spusty jako gaz, przyciski pada w menu, przypisywanie i odwracanie osi, martwa strefa; test 15/15, regresja 4 misji = baza, opcje 18/18, piloci 24/24 | E4 |
| 282 ✅ | **E5 część 1 (Rozszerzona):** oświetlenie obiektów w pikselach (wzór LitPoint w shaderze fragmentów), cień pojazdu z sylwetki modelu (SubViewport z kierunku rzutnika), poświata; plan: E8 nowe samoloty, E9 kryty basen, misja pojedyncza w E6; regresja 4 misji = baza, opcje 18/18 | E5 |
| 283 ✅ | **E5 część 2 (Rozszerzona):** gęstość efektów ×1–3 (cząstki dodatkowe z własnym losowaniem — ciąg rozgrywki bez zmian), miękkie cząstki (głębia sceny), poprawka anizotropii z Etapu 280 (ustawienie projektu przez plik nadpisań, od restartu); test 7/7, regresja 4 misji = baza przy ×3, opcje 18/18 | E5 |
| 284 ✅ | **E5 koniec + E6 (Rozszerzona):** światła efektów na ścianach w pikselach; misja pojedyncza (bez zapisu profilu), boty u serwera gry sieciowej, maks. graczy 2–16 w oknie pojedynku, tryb „Ostatni w powietrzu” (życia); regresja 4 misji = baza, test sieci bez zmian, testy 0 błędów | E5, E6 |
| 285 ✅ | **E7 część 1 (Rozszerzona):** generator poziomów pojedynku (`OaLevelGen`) — domy df_1…9, miejsca na geometrii kolizji (promienie PhysicsServer3D), start / znajdźki / przedmioty / działka / samoloty AI wg trudności, zapis jak edytor domu, przycisk w oknie pojedynku; test 18/18 poziomów, pojedynek na 4 poziomach bez błędów, regresja = baza | E7 |
| 286 ✅ | **E7 część 2 (Rozszerzona):** generowane misje z celami (`OaLevelGen.generate_mission`) — skrypt AFS jak misje kampanii (#include poziomu, TriggerSquadKilled / TriggerPickedup / CreatePickup), cele: stanowiska, samoloty, przedmioty; teksty 99xx po polsku z JSON; `--usermission`, klawisz G w menu; test 54/54 misji kompiluje się, przejście do sukcesu, regresja = baza | E7 |
| 287 ✅ | **E7 część 3 (Rozszerzona):** dom złożony (`OaCompositeWorld`) — pokoje domów gry (z pokojami za poziomymi portalami) połączone wygenerowanymi korytarzami przez drzwi, zamknięte portale i okna, kolizja / router / światła / radar z danych domów źródłowych; generator poziomów i misji na domu złożonym (okno pojedynku, klawisz G); test 11/11, regresja = baza | E7 |
| 288 ✅ | **E7 koniec (Rozszerzona):** korytarze domu złożonego z komorą (szyjki przy drzwiach, lejki, komora ≥ 9 j.), test komory z trójkątami pokoi; własne zasoby przełożone (decyzja użytkownika); test 11/11, regresja = baza | E7 |
| 289 ✅ | **E8 część 1 (Rozszerzona):** śmigłowiec AcHoverfly — własny model (Blender `bpy`, skrypty tools/modele), tryb lotu `OaAircraft.heli` (C++), rejestr maszyn `OaExtAircraft`, wirniki, okno gracza i pojedynek bez sieci; test 9/9, regresja = baza | E8 |
| 290 ✅ | **E8 część 2 (Rozszerzona):** pilot AI śmigłowca `OaHeliAI` (boty pojedynku bez sieci, wrogowie misji z generatora), własne syntezowane dźwięki wirnika (`tools/modele/wirnik.py`); test 11/11, regresja = baza | E8 |
| 291 ✅ | **E8 część 3 (Rozszerzona):** śmigłowiec Osi Flettner Fl 282 Kolibri (`AcKolibri`, model Blender `tools/modele/kolibri.py` + `modele_lib.py`), dwa przeplatające się wirniki (`OaProps`: oś z węzła, `rotor_b` z przeciwnym obrotem), dźwięki profilu kolibri; test 15/15, regresja = baza | E8 |
| 292 ✅ | **E8 część 4 (Rozszerzona):** kamuflaże śmigłowców (`tools/modele/kamuflaze.py`, po dwa na maszynę), węzły naklejek w modelach (osie jak w modelach gry), maszyny Rozszerzonej w pokoju malowania, ikona wskaźnika kadłuba HUD (`tools/modele/ikona.py`); test 22/22, regresja = baza | E8 |
| 293 ✅ | **E8 koniec (Rozszerzona):** współczesny odrzutowiec F-16 (`AcF16`, model Blender `tools/modele/f16.py`, kamuflaże PolishAF / Aggressor, syntezowany dźwięk silnika odrzutowego `odrzutowiec.py`, ikona HUD); test 9/9, regresja = baza; E8 zamknięte na razie (decyzja użytkownika) | E8 |
| 293b ✅ | **poprawki po zgłoszeniu (Rozszerzona, AppImage):** `AppRun` kopiuje `assets` do projektu roboczego (modele nowych maszyn były niewidoczne); launcher przekazuje tryb okna i rozdzielczość skryptom gry (`--okno=`, `--rozdzielczosc=`), gra stawia je przed zapisanym ustawieniem (dotąd pełny ekran dopiero po F11); Classic — ten sam błąd, poprawiony tak samo (zgoda użytkownika: błędy Classic poprawiamy zawsze), regresja Classic = baza | E8 |
| 294 ✅ | **E9 część 1 (Rozszerzona):** kryty basen — własny pokój `assets/rozszerzenie/swiaty/basen.glb` + `.json` (Blender `tools/modele/basen.py`; kolizja z wodą 15, portale drzwi, światła, radar), `OaCompositeWorld` (`EXT_ROOMS`, `compose_single`, `with_rooms`), światła / radar części z json w `mission_game`, generator: tryby basen / dom z basenem, miejsca nie w wodzie; test `basen_e9_test.gd` 11/11; regresja = baza; test na PC użytkownika (MCP) | ROZSZERZONA „Etap 294” |
| 295 ✅ | **E9 część 2 (Rozszerzona):** drugi basen „tropikalny” wg grafiki użytkownika (`basen2.glb` + `.json`, `tools/modele/basen2.py`; bez lin torowych; wieża, brodzik, wyspy z palmami i bunkrami, materace, dach ze świetlikami), generator: basen tropikalny / dom z nim; powierzchnia 11 = konstrukcja (nie podłoga generatora); poprawki obu basenów: sufit 0 → 2, powłoka zewnętrzna (czarne pola przy kamerze pod dachem); test basenów 0 błędów; regresja = baza; test na PC (MCP) | ROZSZERZONA „Etap 295” |
| 295b ✅ | **basen tropikalny bliżej grafiki (Rozszerzona):** kaustyki na dnie i wodzie, kafle do okapu, drugi pas, obrzeże i kratki, nowe palmy, wyspy, materace, plamy słońca ze świetlików; test basenów 0 błędów, regresja = baza, test na PC | ROZSZERZONA „Etap 295” |
| 296 ✅ | **polskie nazwy poziomów (Rozszerzona, zgłoszenie użytkownika):** `OaHouseLevel.display_name` / `LEVEL_NAMES_PL` — tylko wyświetlanie (okno pojedynku, MmMultiplayer); pliki i sieć bez zmian; Classic wierna oryginałowi (nazwy plików także w polskiej wersji) | ROZSZERZONA „Etap 296” |
| 296b ✅ | **baseny na liście poziomów (Rozszerzona, decyzja użytkownika):** `OaLevelGen.ensure_builtin_levels` — „Basen”, „Basen tropikalny” jako stałe poziomy; generator bez miejsc tuż nad wodą; test na PC (MCP) | ROZSZERZONA „Etap 296” |
| 297 ✅ | **publikacja na GitHubie:** homoklikus/OpenAirfix, commit `6d39dea` (878 plików), `.gitignore` uzupełniony — bez zasobów gry | ROZSZERZONA „Etap 297” |
| ~~na koniec~~ | gra sieciowa (z GCCS — R32) — zamknięta w Etapie 210 (bloki 188–210) | R2, R32 ✅ |

## Etap 257 — wnioski do potwierdzenia (decyzja użytkownika 2026-12-01)

Poprawki portu z kodu (każda opisana przy kodzie i w dokumencie dziedziny):
- Ricochet: `ricochet_1` (mat4) ma tryb mieszania 0 — nieprzezroczysty, nie addytywny; Ricochet.glb i Shards.glb
  przekonwertowane ccf2gltf 0.7.3 (BLEND tylko przy trybie ≠ 0) — `effects.gd`, EFFECTS.md.
- Stożek odłamków NfParticleConeBurst — wektory boczne jak w kodzie (a nieprostopadłe do d przy dx·dy ≠ 0).
- Pojedynek bez AddStartPos — pokoje od końca pliku (CreateRoom dopisuje na początek listy) — `dogfight.gd`.
- Dźwięki wyboru misji i odprawy (wyjście bez dźwięku, wstecz z odprawy `selecting`, start bez dźwięku) — SOUND.md.
- Książka adresowa: pole opisu 190 px (było 205).
- Wanna: znak kołysania wokół z; klapa edytora: otwarcie +π/2 w Godocie (było −π/2).
- Zamki drzwi w edytorze: ponowny klik nie odznacza (GadButtonGroup); mapa piętra: poprzednia na wierzchu.
- IAOB w edytorze: kolejność świata, wpisy spoza świata pomijane; lista poziomów sortowana _stricmp.
- MmNewPilot: Enter w polu nazwy nic nie robi; klient UDP ignoruje Denied i czeka 10 s.
- Prowadzący klucz AI „znika” przy rozbiciu wraku, nie przy zestrzeleniu (GetActorByUID).
- AFS `sync(warunek, limit)`: kolejność sprawdzeń jak w kompilatorze gry (t ≤ 0 przed wait).
- Domyślny color1 bez chunka 0x2140 = 1 (ResetMembers), nieużywany w danych.
Rozstrzygnięte bez zmiany działania: tryb 1 sprite'ów = „screen” (port addytywnie — uproszczenie), szablon chmury ABomb,
gwiazda FxPersistentLight, oś rotatora, właściciel wybuchu pojazdu (0), komunikat zestrzelenia 5 s (Dogfight.mode),
podpowiedzi menu (+0x6a8 = kursor widoczny), GCCS tylko w sieci, CRLF w .afs, DELUID przy FreeUIDs, stan drzwi w sieci,
fokus po kliknięciu (PreprocessInput), Shift+Tab [pomiar], okno ustawień nad MmMultiplayer [pomiar], LLST 0 w 31/31
poziomach [pomiar], konwencje osi (rachunek z odbicia z), lightmapa bez obcięcia koloru w oryginale (uproszczenie).
Zostaje (Etap 258): `gui_player_settings.gd` 34 / 36 / 166, `house_editor.gd` 1125 / 1855, `mission_game.gd` 4758 oraz
126 wniosków w dokumentach. Testy: piloci 24/24, opcje 18/18, mysz 13/13, edytor 0 błędów, bronie 47 OK, rzutnik 0 błędów,
regresja 4 misji bez zmian (44.82 / 310.98 / 88.55 / 92.55).

## Etap 258 — dokończenie wniosków (decyzja użytkownika 2026-12-01)

Wnioski w kodzie (`godot/scripts`, `godot/shaders`, `libs/*/src`): 0 — 6 oznaczeń `[wniosek` z Etapu 257 i 15 wniosków
zapisanych wewnątrz innych oznaczeń (np. „[kod; … — wniosek]”). W dokumentach: 0 poza legendami oznaczeń, licznikami
i odnośnikami „dawny wniosek → Etap N” (było 126). Każdy rozstrzygnięty kodem (adres), pomiarem, rachunkiem albo
przeniesiony na [uproszczenie] z opisem, czego nie odczytano.

Poprawki portu:
- Podgląd modelu w ustawieniach gracza: oświetlenie w wierzchołkach shaderem Cc (CcLight 0x1007890c…0x10078962:
  punkt (0, 1, 0), natężenie 1, zasięg 2, wewn. 0) — `gui_player_settings._pv_light_materials`; kolejność kamuflaży
  i naklejek alfabetyczna bez odwrócenia [pomiar Wine].
- Edytor domu: aktywna zakładka okna wyboru = rodzaj ostatnio wybranego obiektu z jego wpisem (0x432a35…0x432b52);
  podgląd obraca się o −dt (GadScene +0x34 = 0x4321e0).
- Cząstki NfParticle: krycie sprite'a 1 − w² co klatkę (Refresh 0x1004c41f…0x1004c42f) — dawne mnożenie przez A z
  InitSprites usunięte.
- Rozbicie samolotu: FxExplosionAnim z falą uderzeniową (bajt +0x3d = 1 w AirCraft 0x10003af9 / 0x10007a6d).
- Rozprysk FxWaterSplash przy wejściu i wyjściu pojazdu z wody (AfVehicle 0x1001c7f0…0x1001c9b3, Q = 4|v|,
  R = 0.4|v|) — `mission_game._water_transition_splash`.
Poprawki opisu: blok AfVehicle 0x1001c81d… to FxWaterSplash (typ `+0x43c`), nie FxMultiExplosion, a L = |GetSpeed()|,
nie półwymiary OBB — EFFECTS.md, WEAPONS.md; śmierć pojazdu z kodu → **R103**. Drobne potwierdzenia z kodu: Set* drzwi
natychmiast (IaDoor 0xbb 0x1000fd90), kursor GadTextEdit, okno statusu pojedynku na środku (ForceActiveWindow 1),
End/Home kamuflażu bez zawijania (0x41aad0), `_stricmp` nazw kamuflaży, CalcBox podglądów, F0B0 → `+0x19a`,
srand(timeGetTime()) (EXE 0x416097), bajty ruchu drzwi w sieci (0xbd → +0x41a), cel Enterprise (0x100051fc…).
Testy: piloci 24/24, opcje 18/18, mysz 13/13, edytor 0 błędów, ustawienia gracza 0 błędów, bronie 0 błędów, rzutnik
0 błędów; regresja 4 misji bez zmian (44.82 / 310.98 / 88.55 / 92.55).

## Przegląd dokumentów po Etapie 258 (2026-12-01, prośba użytkownika)

Sprawdzone wszystkie 27 dokumentów `docs/*.md` i `README.md`; kopie sprzed zmian w `tools/docs_review_pre/`. Kod portu bez
zmian. Poprawione:
- nieaktualne nagłówki „Stan: Etap N” (DOGFIGHT, GUI_AFENGINE, PAINTROOM, PICKUPS, SCORING, SKINS, OPEN_QUESTIONS) i legendy
  `[wniosek]` (oznaczenie historyczne); w AUDYT — liczniki oznaczeń po Etapie 258 i otwarte pozycje w inwentarzu;
- sekcje „Otwarte” (AFS, DOGFIGHT, FLIGHT_MODEL, PAINTROOM, SCORING, SOUND, WEAPONS) — punkty rozstrzygnięte później
  przekreślone z odsyłaczem; OPEN_QUESTIONS — otwarte tylko 52, 54 (→ R97) i 66 (→ R98);
- zdania „w porcie brak / port nie ma / do sprawdzenia” rozstrzygnięte w późniejszych etapach — dopisane odsyłacze
  (EFFECTS, GUI_AFENGINE, HOUSE_EDITOR, FLIGHT_MODEL, AIR_AI, DOGFIGHT, PROTOTYPE);
- błędne fakty: DUBBING (było: komunikaty z dźwiękiem `Message_short`; w grze są bez dźwięku — Etap 96), ścieżka `tools/udsp.py`
  → `tools/prototypes/udsp.py`, FILE_FORMATS (tabela podsumowania, liczba skryptów `.afs` 52) i CONVERSION_PLAN (tabela
  stanu zasobów);
- FILE_FORMATS — „12 plików GTI z niestandardowym zakończeniem” sprawdzone na danych: ostatni chunk `Imag` deklaruje
  rozmiar większy od pliku, dane obrazu są kompletne [pomiar];
- PROTOTYPE — dziennik Etapów 211–258 w jednym miejscu, rosnąco (brakujące wpisy 213, 217, 221, 238–252 z tabeli AUDYT);
- LAUNCHER — brak w konwersji launchera: tła, domy dla edytora, obiekty efektów, kolizje, kamuflaże (do zrobienia);
- README — stan projektu po Etapie 258 (był na Etapie 20).

