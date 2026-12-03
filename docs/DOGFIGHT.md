# Tryb Pojedynek (Dogfight.mode) — Etap 72

Pierwsza wersja: Etap 72 (2026-11-26); uzupełniany do Etapu 258 (sekcje „Etap N”). Prototyp: `godot/scripts/dogfight.gd` + gałąź `--dogfight` w `mission_game.gd`,
okno „Ustawienie pojedynku” w `frontend.gd`. Przeciwnikami są boty **[projekt własny]** albo — od Etapu 193 — gracze
sieciowi (serwer / dołączenie, `scripts/net_game.gd`, docs/NETWORK.md „Etap 193”).

Oznaczenia: **[kod]** — odczytane z kodu (adres), **[wniosek]** — wywnioskowane (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]** /
**[projekt własny]** — zachowanie prototypu bez odpowiednika w oryginale.

## Uruchomienie

```bash
godot --path godot res://scenes/mission.tscn -- --game="/ścieżka/Airfix Dogfighter" \
      --dogfight=Apocalypse_Now --bots=3 --fraglimit=10 --timelimit=10 --teamplay=0 --aircraft=AcSpitfire
```

W menu głównym: przycisk gry wieloosobowej (albo klawisz **D**) otwiera okno „Ustawienie pojedynku” (tekst 160):
poziom, liczba botów (0–7), limit czasu (162), limit zestrzeleń (163, w polskim tłumaczeniu „Limit uszkodzeń”),
gra zespołowa Oś kontra Alianci (164), model. Kliknięcie lewej połowy przycisku cofa wartość, prawej — zwiększa.
Poziomy: pliki `godot/converted/levels_user/*.tscn` (konwersja `User\Save\Levels`, lokalne — nie w Git).

Na starcie okno „Ustawienia gracza” (GuiMultiplayer, Etap 78 — niżej): samolot, kamuflaż, naklejki, „Graj!” albo
„Wyjście do głównego menu”. Po „Graj!” sterowanie przed pojawieniem: strzał — pojawienie (171), broń dodatkowa —
okno ustawień od nowa (172). `Tab` („status”) — okno statusu. Po końcu: Enter — od nowa, Esc — menu główne.

## Okno „Ustawienia gracza” (Etap 78) **[kod]**

Prototyp: `godot/scripts/gui_player_settings.gd`, ramki i gadżety `OaUi.af_*` (`docs/GUI_AFENGINE.md`).
Test: `xvfb-run godot --path godot -s res://tests/player_settings_test.gd -- --game=…` → „WYNIK ustawień gracza: 0
błędów”. Zrzuty: `work/pomiary/etap78/` (`OA_GPS_TAB=1`, `OA_GPS_TAB=2:0` — zakładka od startu; `OA_GPS_AUTOPLAY=N`
— „Graj!” po N s).

- Dogfight.mode Refresh (0x10001633…0x10001a1e): stan +0x560 = 0 i brak okna +0x564 → CloseAllWindows, kursor,
  `new GuiMultiplayer` (podklasa: vtable 0x10004378/0x10004370/0x10004368, nadpisany tylko destruktor), AddAircraft
  dla 14 modeli (lista z 0x10001821), SelectAircraft, ForceActiveWindow. Za pierwszym razem GuiMessage z postępem
  (teksty 168–170, 271) — od Etapu 227 jak w kodzie (niżej). Zamknięcie okna (0x10001a23…): komunikat do serwera z
  `playertype`, +0x560 = 2, ukrycie kursora. ProcessPlayerEvent (0x10001ff0) w stanie 2: 0xb9 (strzał) — polecenie
  pojawienia, 0xba (broń dodatkowa) — +0x560 = 0 (okno od nowa).
- GuiMultiplayer (AfEngine 0x10078370): AfWindow styl 1, 360×295, podpis 73, nazwa „GuiMultiplayer” (brak pliku
  Game\Layout → środek ekranu). GadFolderGroup (0, 0): zakładki Samolot (76), Kamuflaże (75), Kalkomanie (74) —
  od lewej, bo GadButtonGroup::AddReference (0x1006baa0) dopisuje na początek; aktywna Samolot (0x100793ca).
  GadScene (styl 2) w (10, 160) 330×90. „Graj!” (28) w (0, 260) szer. 160, „Wyjście do głównego menu” (72) w
  (150, 260) szer. 210 — WindowEvent 0x10079060: Graj! → Destroy; Wyjście → Destroy, `shutdown`, `menu true`.
- GuiPlaneSetup (0x10079140): Samolot — GadText 70 (15, 0), GadFileListbox (10, 10) 150×115 (AddAircraft
  0x10079610: ListFiles(`game\objects\aircrafts`, `<typ>.object`, blok `NAME`) — wpis = tekst `@NNNN` z tabeli,
  AfChunk::ReadString 0x10038850), GadText 71 (195, 0), AfWindow styl 2 (190, 10) 150×115: ikony
  `Graphics\frontend\modelinfo\{speed,control,fuel,armor}_16` w (5, 24i + 12), klocki `statsblock1…4` w
  (23 + 30j, 24i + 10) dla j < clamp(int(GetVehicleStat(0/1/4/3)·4), 1, 4). Kamuflaże — GadText 75 (15, 0), lista
  (10, 10) 310×115. Wybór modelu (zdarzenie 7, 0x100796ea): `sets playertype`, lista kamuflaży typu bez `textures`,
  zaznaczenie `playerskin` albo pierwszego z `sets playerskin`, statystyki, ShowAircraft. Wybór kamuflażu (5):
  `sets playerskin`, ShowAircraft.
- GuiStickerSetup (0x10079f70): GadText 74 (15, 10), AfWindow styl 2 (10, 20) 330×105 z GadFolderGroup —
  zakładki Wierzch (79), Spód (78), Ogon (77), aktywna Wierzch; w każdej GadImage (200, 5) i GadFileListbox (50, 5)
  100×70 (`user\save\stickers\*.tga`, wpis = nazwa bez rozszerzenia). Wybór (0x1007a590): SetSticker(miejsce,
  nazwa), obraz, `sets playersticker1/2/3` (Wierzch/Spód/Ogon). SelectStickers (0x1007a6c0): zaznaczenie wg zmiennej,
  bez niej — żadne.
- Podgląd: ShowAircraft (0x10078720) — typ, kamuflaż (GetSkinByName), śmigła (`propeller`/`propeller%d`: prop1
  widoczny, prop2/prop3 ukryte), naklejki ponownie (SetSticker 0x10078e00, rozmiar GetVehicleStat(6/7) jak w grze,
  `docs/SKINS.md`); Refresh (0x10078d00): kąt += dt (1 rad/s), śmigła 10·dt rad; Render (0x10078c80): obrót
  osi = (sin(0.7t)·0.3, t, cos(0.8t)·0.3); GadScene::AddObject (0x10071bb0): model w (0, 0, 0), kamera
  (0, 0, −1.05·|e|) − środek, ShowAircraft: y + 0.2 i kierunek na model; GadScene::Render (0x10071e80): okno =
  obszar gadżetu, odcięcie 0.02…2000, bez SetFov (90° poziomo), czyszczenie tylko Z.
- Dawne wnioski, rozstrzygnięte: kolejność osi CcAxisRot (Etap 228 [kod]); światło — CcLight punktowe w (0, 1, 0),
  natężenie 1, zasięg 2, wewn. 0, oświetlenie w wierzchołkach (Etap 258 [kod]: CcLight 0x1007890c…0x10078962,
  ResetMembers Cc 0x10006250; `gui_player_settings._pv_light_materials`); |e| i środek = CcSrtNode::CalcBox (Cc
  0x10016150, vtable+0x38, rekurencyjnie; GadScene::AddObject 0x10071bed) [kod, Etap 258] — port: AABB siatek;
  kolejność kamuflaży i naklejek — alfabetycznie bez odwrócenia (Etap 258 [pomiar Wine]: Hurricane GreenBlue, GreenBrown;
  naklejki 0, Ace_of_Spades, Aces_High, Airfix…); przewinięcie listy — GadListbox::Select 0x100714f0 (Etap 123 [kod]);
  znacznik suwaka — GadVertiDragbar z kodu (Etap 110).
- **[projekt własny]**: naklejki z `user://Stickers` i z gry razem; w trybie testu `--autopilot=dogfight` okno
  pomijane (stan 2 od startu).


## Dogfight.mode **[kod]**

Biblioteka `Game\Modes\Dogfight.mode`, vtable trybu 0x100042e0. Nadpisane metody:

| Metoda | Adres | Działanie |
|---|---|---|
| konstruktor | — | czyta zmienną konsoli `dogfight_teamplay` |
| GetName | 0x100012d0 | nazwa trybu |
| Refresh | 0x10001330 | co sekundę `dogfight_timelimit` (minuty → ·60·1000 ms) → tekst 152, koniec gry (+0x568), okno statusu (`showInfo` 0x10001050); podpowiedzi 171/172; lista modeli; dołączanie graczy (niżej) |
| ProcessPlayerEvent | 0x10001ff0 | pojawienie gracza lokalnego |
| ProcessEvent | 0x10002050 | 0x93 (zabity aktor): `dogfight_fraglimit` > 0 i zestrzelenia któregoś gracza (+0x38) ≥ limit → tekst 153, koniec gry, okno statusu (0x1000220a / 0x100022e9); zdarzenia > 0x93 — restart (`time_reset`, `cd_play rand`, `time_scale 1`, ResetStats) |
| GetStartPosition | 0x10002360 | losowa spośród `AddStartPos`; bez nich — pierwszy węzeł pierwszego pokoju innego niż `<pokój>_import_cam` / `<pokój>_aim` |
| AllowConnections | 0x100025a0 | gra sieciowa (przeniesiona — R2, Etap 210) |

Lista modeli (kolejność z kodu): AcMustang, AcHurricane, AcSpitfire, AcDauntless, AcTyphoon, AcHellcat,
AcBlackWidow, AcStuka, AcBf109, AcFw190, AcFiatG50, AcZero, AcKomet, AcMe262.

### Drużyny (0x10001b7d…0x10001d9b) **[kod]**

- `dogfight_teamplay` ≠ 0: drużyna = właściwość 8 typu samolotu (`typeCreate` AirCraft.type: alianci 1, Oś 3 —
  kolumna `team` w `work/research/aircraft_types.md`); komunikat 157 „%s przyłączył się do sił %s.” z nazwą
  strony: 3 → 154 „Osi”, 1 → 155 „Aliantów”, inaczej 156 „Neutralnych”.
- bez gry zespołowej: drużyna = wynik importu 0x100040cc + 10 (`add eax,0xa` pod 0x10001cfc), komunikat 158
  „%s przyłączył się do gry.”. Import = `NfPlayer::GetID` (→ Etap 167 [kod], niżej); w prototypie numer gracza (0 —
  gracz lokalny, 1… — boty), więc każdy ma własną drużynę i wszyscy walczą ze wszystkimi.
- `_allied` w trybie pojedynku: sojusznik tylko w tej samej drużynie (w kampanii 1–2 alianci, 3 Oś).
  Działa i stanowiska z poziomów użytkownika mają drużynę 0 (`SetTeam(…, 0)` w `.afs`), więc strzelają do wszystkich.

### Zestrzelenia i śmierci (AfVehicle 0x100208f3…0x10020992) **[kod]**

`edi` — gracz sprawcy, `ebp` — gracz ofiary, 0xfe000000 = brak gracza:

- ofiara bez gracza → skok do 0x10020b8e: nic się nie liczy (zniszczenie działa nie daje punktu);
- sprawca i ofiara to różni gracze → zdarzenie 0x1e do sprawcy (zestrzelenie, licznik +0x38);
- ofiara-gracz → zdarzenie 0x23 (śmierć, licznik +0x50) — także przy rozbiciu się bez sprawcy;
- drużyna nie jest sprawdzana: zestrzelenie kolegi w grze zespołowej też liczy się jako zestrzelenie;
- przed tym (0x100208ad) zdarzenie 0x1c do sprawcy z +1 (inny gracz) albo −1 (sam siebie).

### NfPlayer::ProcessEvent (AfEngine 0x100584b0) **[kod, Etap 74]**

Tablica bajtów 0x1005a2a0 / skoków 0x1005a220 (zdarzenie − 1, do 0x91):

| Zdarzenie | Adres | Działanie |
|---|---|---|
| 0x1c | 0x10059142 | punkty gracza `+0x34 += wartość` (±1 z AfVehicle) |
| 0x1d | 0x1005915a | synchronizacja `+0x38` (zestrzelenia) i `+0x50` (śmierci) — pomijana dla gracza lokalnego |
| 0x1e | 0x1005918e | `+0x38 += 1`; gracz lokalny (0x10038910) — blok profilu **PKIL** += 1 od razu (profil NfMain +0x5f8) |
| 0x1f…0x22, 0x25 | 0x10059205… | liczniki `+0x3c`…`+0x4c` += 1 (kampania: zestrzelenia wg rodzaju itd.) |
| 0x23 | 0x10059269 | `+0x50 += 1`; gracz lokalny — blok **PDEA** += 1 |

Prototyp: `dogfight._roster_add` (z `--pilot=`) zapisuje profil od razu; okno pilota pokazuje PKIL / PDEA
(`frontend.pilot_info_lines`, `docs/SCORING.md`).

### Komunikat zestrzelenia (AfVehicle 0x10020b8e…0x10020da5) **[kod, Etap 73]**

Po rozgłoszeniu 0x93: gdy ofiara i sprawca są graczami (0x1005bf80 z identyfikatora >> 24), tekst wybierany według
zdrowia ofiary po trafieniu (+0x98, może być ujemne): > −2 → 134 „%s został zestrzelony przez %s.”, > −4 → 135
„…strącony z nieba…”, > −6 → 136 „…zniszczony…”, > −8 → 137 „…uziemiony…”, inaczej 138 „…zgładzony…” (stałe
0x1007dc7c / 78 / 74 / 70 = −2 / −4 / −6 / −8). `sprintf(tekst, nazwa ofiary (+0x20), nazwa sprawcy)`, a gdy
sprawca = ofiara — 133 „siebie samego”; zdarzenie 8 (komunikat) do wszystkich. Rozbicie bez sprawcy — bez
komunikatu. Odbiór: cel 0xfe000000 → tryb gry (NfMain +0x654, AfEngine 0x10057a52); Dogfight.mode ProcessEvent
(0x10002082…0x100020d9) — zdarzenie 8 → `AddMessage(tekst +0x11, 2, 5 s)` [kod, Etap 257]. Prototyp:
`dogfight._kill_message`, 5 s.

W trybie sieciowym nie ma losowego zrzutu znajdźki przy śmierci (AfVehicle 0x10020db1: tylko gra jednoosobowa) —
prototyp zrzuca w pojedynku tylko typ z `SetPickupType`.

### Okno statusu (`showInfo` 0x10001050, klasa 0x10002d30) **[kod, Etap 73]**

`showInfo` zamyka poprzednie okno (globalna 0x10007434) i tworzy nowe (0x84 bajty):

- okno 400×200 (+0x60 = 400.0, +0x64 = 200.0), tytuł 165 „Status pojedynku” (zapas „Dogfight status”), nazwa
  „DogfightStatus”;
- panel przewijany w (10, 20), rozmiar (400 − 45) × (200 − 40) (stałe 0x100044e0 = 45, 0x100044dc = 40);
- nagłówki: 166 „Pseudonim” w (12, 10), 167 „Wygrane / Porażki” w (232, 10) — GadText (0x10002f02 / 0x10002f6a);
- lista: GadListbox (0x10002df0, styl 2) o wymiarach (400 − 45) × (200 − 40) z GadVertiDragbar (0x10002e53), wiersze
  GadListboxEntry (0x10003175) z GadText w x = 5 / 230 / 290 [kod, Etap 114];
- wiersz na gracza (0x10003140, pętla po graczach 0x100040c8), wysokość 16: nazwa w x = 5, `"%d / %d"`
  (zestrzelenia +0x38, śmierci +0x50) w x = 230, pusty napis w x = 290 (zapewne ping sieci); kolejność — klucz
  `"%04d%04d"` (zestrzelenia, 9999 − śmierci);
- klawisze (0x100030d0): wciśnięcie Esc (1) albo Enter (0x1c) zaznacza, puszczenie zamyka okno.

Wołają go tylko limity (0x100014e7, 0x1000220a, 0x100022e9). Prototyp (`dogfight.StatusWindow`): układ z kodu,
okno na środku ekranu 640×480 [kod: ForceActiveWindow(okno, 1), Dogfight.mode 0x10003010…0x1000301b — środek
według rozmiaru 400 × 200 (+0x60/+0x64, 0x10002d6f)], ramka i czcionka jak inne okna prototypu, pasek tytułu nad obszarem
okna [uproszczenie]; pokazywane także pod „status” (Tab) [projekt własny]; po końcu Enter — od nowa, Esc — menu
[projekt własny].

## Poziom — Multiplayer.afs **[kod: treść skryptu]**

`Game\Missions\Multiplayer.afs` to tylko `#include "@userlevel"` i obiekt `Multiplayer` dziedziczący `LevelData`.
Prototyp ładuje go z predefinicją `userlevel` = `<poziom>.afs` i katalogami dołączania `Game/Missions` oraz
`User/Save/Levels` (archiwum `Resource.up` albo `work/extracted/Resource`). Poziom użytkownika w `SetupLevelData`:
`LoadUserLevel`, `CreateActor` działek/stanowisk (drużyna 0, AI), `SpawnPickup(typ, pokój, pos, 30)`, `AddStartPos`
(4–8 na poziom).

### SpawnPickup / PuSpawn (Pickups 0x10004df0) **[kod]**

Licznik +0xdc startuje od 0, więc znajdźka pojawia się od razu; po jej zniknięciu (podniesieniu) — znowu po
`delay` sekundach. Prototyp do Etapu 71 tworzył ją raz, po `delay` (kampania nie używa `SpawnPickup`). Pomiar:
Apocalypse_Now — PuRocket podniesiony w 0.6 s, po 60 s znowu 21 znajdźek.

## Prototyp — boty i odradzanie **[projekt własny]**

- Bot = samolot z pilotem AI (`air_ai.gd`), `AISetAggression 100`, `AISetAttackPrio 50` (jak działa w poziomach
  użytkownika), losowy model z listy przy każdym pojawieniu; odradza się 3 s po zniszczeniu.
- Gracz lokalny może się pojawić 2 s po zniszczeniu (po zniknięciu wraku).
- Etap 260 (R104): „zniszczenie” samolotu (wynik, 0x33 / DELUID w sieci, odliczanie odrodzenia) liczy się od rozbicia
  albo trafienia wraku, nie od zestrzelenia — jak AfVehicle::Destroy w oryginale [kod]; sieciowej sekwencji z klientem
  oryginału po tej zmianie nie mierzono.
- Etap 261 (R100): wiadomości graczy — okno „Multiplayer message” pod `msgwin` (domyślnie F2) i polecenie `message`
  (GUI_AFENGINE.md / NETWORK.md „Etap 261”); w pojedynku z botami bez sieci okno się otwiera, ale wiadomość nie
  wychodzi (jak w oryginale bez serwera i klienta sieci).
- Pozycja startowa: losowa jak w GetStartPosition, ale z pominięciem zajętych przez żywy samolot (< 2 j.), bo kilka
  pojazdów pojawia się w tej samej klatce i nakładały się (gracz ginął „przejściem przez ścianę”).
- `--autopilot=dogfight` — test: gracz pojawia się bez klawiatury.

## Pomiary (Etap 72, `work/pomiary/etap72/`)

- 11/11 poziomów użytkownika, 4 boty, 150–170 s (`df_summary.txt`): 0 błędów skryptu, 0 wycieków; boty
  zestrzeliwują się nawzajem; Furnace_Party zakończony limitem zestrzeleń 2 (tekst 153); gra zespołowa
  (Mana_From_Heaven…Tunnel_Of_Love) — komunikaty 157 ze stronami.
- limit czasu: Chaos_And_Disorder `--timelimit=1` → 152 w 61.0 s (sprawdzenie co sekundę).
- zrzuty: `prompt.png` (podpowiedzi 171/172), `status.png` (okno statusu po limicie czasu), `fe.png` (okno
  ustawień), `fe_game.png` (start z menu).

## Otwarte

- ~~okno GuiMessage z postępem ładowania modeli (pierwsze otwarcie) — pominięte~~ (Etap 227);

- ~~gra sieciowa (AllowConnections, setupServer, łączenie, komunikat 159)~~ — przeniesiona (R2, Etapy 188–210,
  docs/NETWORK.md);
- punkty gracza (+0x34, zdarzenie 0x1c) — nigdzie niewyświetlane w prototypie;
- ~~duża część zniszczeń botów to rozbicia~~ — w oryginale też (pomiar przez sieć, Etap 220; OQ 44 ✅); pilot AI
  kampanii nie jest strojony pod pojedynek (zakaz strojenia).

## Światy pojedynku — Game\Worlds\Dogfights (Etap 74) **[dane]**

Poziomy użytkownika stoją na 9 domach `df_1`…`df_9` (pole `world` w `converted/levels_user/*.json`):
Trench_War df_1, Chimney_Sweep df_2, The_Flood df_3, Mana_From_Heaven i Narrow_Experience df_4, Furnace_Party df_5,
Dark_Jungle i Tunnel_Of_Love df_6, A_Clean_Fight df_7, Chaos_And_Disorder df_8, Apocalypse_Now df_9.
`tools/export_world_collision.gd` zbiera teraz światy także z `levels_user` — 29 plików `converted/collision`
(df_1: 4 pokoje / 3707 wielokątów … df_4: 1 / 525). Wcześniej bez `--game` pojedynek działał na zderzeniach
z siatek Godota (dziennik „brak danych BSP”); pomiary Etapu 73 bez `--game` były na tym przybliżeniu. Z BSP
(Etap 74, 4 poziomy, 5 botów, 160 s) rozbicia nadal przeważają: 26 z 33 zniszczeń (sprawca 0). Etap 163 (trwałe stery
AI): 42 z 50 (`work/pomiary/etap163/df_*.log`).

## Znajdźki w pojedynku (Etap 73)

Pobranie sprawdza wszystkich graczy (PICKUPS.md, „Otwarte” 3) — w prototypie gracz lokalny i boty. Komunikaty
128–132 i dźwięk pobrania tylko u gracza lokalnego. Pomiar: boty podnoszą PuAmmo, PuABomb, PuParticlebeam
(`work/pomiary/etap73/df_*.log`). `AISetPickupPrio` nie jest czytane przez żadne AI [kod], więc boty nie szukają
znajdźek celowo — podnoszą je przelatując.

## Etap 115 — start bez AddStartPos [kod]

GetStartPosition (0x10002360): bez pozycji AddStartPos (+0x80 = 0) przechodzi pokoje od GetFirstRoom (GetNextRoom)
i w każdym szuka węzła CcNull o nazwie „<pokój>_import_cam” (`sprintf` 0x100072c0, `_stricmp` z nazwą +0xf8),
a gdy go nie ma — „<pokój>_aim” (0x100072b8). Pierwszy znaleziony daje położenie (węzeł +0x84), orientację
jednostkową i pokój. Bez takiego węzła — (0, 0, 0) i pokój +0x74. Port: `dogfight._fallback_start`; wszystkie
poziomy z gry mają AddStartPos, więc dotyczy to poziomów z edytora. Test: `OA_DF_NOSTART=1` (Apocalypse_Now → garage).

## Etap 125 — lista okna statusu **[kod]**

- Wiersze to GadListboxEntry (0x10003175, bez callbacku, flagi 0); GadListboxEntry::Input (AfEngine 0x10070ce0):
  LPM (zdarzenie 5) → GadListbox::Select(wiersz, true), inne zdarzenia do listy (kółko, klawisze); pasek jak
  w innych listach (callback 0x10071250). Lista ma +0x90 = 1, +0x8c = 0 (0x10002e16, 0x10002ea9).
- Port: `StatusWindow` — zaznaczanie kliknięciem, kółko (następny / poprzedni), strzałki, tor paska; wiersze 16 px
  (`OaUi.af_listbox(…, row_h = 16)`), kolumna „%d / %d” w x = 230 obok nazwy; okno przyjmuje mysz tylko gdy
  widoczne. Test `OA_DF_STATUSTEST=1` (4 wiersze: klik → 1, kółko w górę → 0, strzałka w dół → 1). Zrzut
  `work/pomiary/etap125/df_status.png` pokazuje okno ustawień gracza na wierzchu (stan 0) — samego okna statusu
  nie widać [pomiar].
- Etap 126: zrzut okna statusu `work/pomiary/etap126/df_status.png` (test z `--autopilot=dogfight`, bez okna ustawień,
  `show_status` jak polecenie „status”): 4 wiersze 16 px, zaznaczony „Bot 1” z paskiem listbox_bar, znacznik paska na 1/3.

## Etap 167 — drużyna z NfPlayer::GetID, zniknięcie wraku [kod]

- OQ 38 ✅: import Dogfight.mode 0x100040cc = `NfPlayer::GetID` (pole +0x2c, AfEngine 0x1004a870). ID nadaje serwer
  przy tworzeniu gracza: pierwsze wolne miejsce tablicy 240 bajtów (+0x34, 0x1005c020 → konstruktor NfPlayer
  0x10058060, zapis +0x2c 0x10058110). Gracz lokalny dostaje 0, kolejni po kolei; drużyna bez gry zespołowej = ID + 10.
  Port (indeks na liście graczy + 10, gracz lokalny pierwszy) jest zgodny.
- Wrak: przy rozbiciu (ziemia / woda / zderzenie / 15 s) AirCraft u klienta woła `NfActor::Kill(false)` (0x10003b15,
  gdy `IsServer` = fałsz) i wysyła do serwera `NfEventBoolean` 0x33 (`SendToServer`, 0x10003b1b…0x10003b40) — wrak
  znika przy rozbiciu; obsługa 0x33 u serwera — dawny wniosek → Etap 200 [kod]: 0x33 {1} → AfVehicle 0x1001e5e5 → Destroy
  (0x10020840), usunięcie aktora z punktacją.
- Gracz lokalny może pojawić się ponownie dopiero po zniknięciu wraku (Refresh pokazuje 171/172 bez pojazdu lokalnego
  gracza) — w porcie zamiast stałych 2 s od zestrzelenia; test `OA_TEST_KILL=8 … --autopilot=dogfight`
  (`work/pomiary/etap167/df.log`). Boty odradzają się po 3 s [projekt własny — w oryginale gracze sieciowi, R2].

## Etap 227 — okno postępu przy pierwszym otwarciu ustawień (R68) [kod]
- Bajt `+0x56a` = 1 w konstruktorze (0x10001115), zerowany po pierwszym otwarciu okna (0x10001a0d). Gdy jest ustawiony:
  HideMouseCursor (0x10001774), `new GuiMessage(tekst 169, tekst 168, false)` (0x100017f9, podklasa vtable 0x10004334);
  w pętli AddAircraft po 14 modelach (i od 0) przed każdym dodaniem SetMessage z sprintf(0x100070c0) — wiersz 1:
  ¤3 tekst 168 (¤4 100·i / n % ¤3), wiersz 2: ¤3 tekst 170 i nazwa typu, pusty wiersz, ¤4 tekst 271 (dzielenie
  całkowite; teksty zastępcze w kodzie, gdy tabeli brak). Po SelectAircraft i ForceActiveWindow(GuiMultiplayer) —
  ShowMouseCursor i usunięcie okna ([vtbl+0x10](1)).
- Port: `gui_player_settings.gd` `setup` — `OaGuiMessage` nad sceną, po każdym SetMessage jedna klatka, okno ustawień
  ukryte do końca listy (w grze stoi pod spodem) i bez chowania kursora [uproszczenie]; poza drzewem sceny (test
  `player_settings_test.gd`) i bez okna (headless) lista od razu. Zrzut: `work/pomiary/etap227/guimessage.png`
  (`OA_MSG_SHOT=<plik>` — zrzut przy 8. modelu, 50 %).

## Etap 228 — kolejność osi podglądu modelu (OQ 50) [kod]
- Macierz CcSrtNode z kątów +0xd0 (x) / +0xd4 (y) / +0xd8 (z) (Cc 0x1000eaec…0x1000ebfb): tożsamość, potem przy trybie
  +0xdc ≠ 0 kolejno Y, X, Z, a przy +0xdc = 0 (konstruktor 0x1002a720 zeruje, nic go nie zmienia) Z, X, Y; każdy obrót
  mnoży macierz z prawej (wektory wierszowe). RotX (0x10002290) i RotZ (0x10002390) obracają w kierunku −kąt, RotY
  (0x10002310) +kąt (względem zwykłej rotacji osi). Render GuiMultiplayer (0x10078c80): +0xd8 = cos(0.8·+0xd4)·0.3,
  +0xd0 = sin(0.7·+0xd4)·0.3, NotifyChange; Refresh (0x10078d00): +0xd4 += 0.001·ms, śmigła — obrót 10·dt wokół osi z
  rodzica.
- Port (`gui_player_settings.gd`): po odbiciu osi Z gry Basis.from_euler(x, −y, −z) w kolejności YXZ Godota (= Z → X → Y);
  wcześniej znaki x i z były odwrotne [rachunek: S·R·S z S = diag(1, 1, −1) odwraca znak obrotów wokół x i y; RotX / RotZ
  Cc to −kąt, RotY +kąt — konwencja Etapu 257]. Test ustawień gracza 0 błędów.

## Etap 240 — nowa runda po końcu gry sieciowej [kod]

„Restart” z wiersza ProcessEvent to zdarzenia trybu 0x1000001 / 0x1000002 (klasy odbiorcy 0xfe, nie pojazdu):
serwer w Refresh (0x10001dd8…, tylko NfServer::IsLocal) po końcu gry (`+0x568`), gdy wszyscy gracze są aktywni
(NfPlayer `+0x28`), zeruje liczniki czasu, rozsyła 0x1000001, robi NfMission::Reset + Start, przetwarza 0xf dla gracza
lokalnego, wysyła 0x1000002 każdemu graczowi i zeruje `+0x568`. Klient: 0x1000001 → okno statusu, ResetStats, FreeUIDs gracza lokalnego (pojazd usunięty), `+0x568` = 1;
0x1000002 → `time_reset`, `cd_play` 7…11, `time_scale 1`, `+0x568` = 0. Szczegóły i adresy: NETWORK.md „Etap 240”;
w porcie od Etapu 241 (R89 ✅, NETWORK.md „Etap 241”); Etap 242 — zmierzone z klientem oryginału w Wine.
