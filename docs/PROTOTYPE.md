# Prototyp gry w Godocie (od Etapu 17)

Pierwsza grywalna misja powstała w Etapie 17 (**AlliedMission1**); od Etapu 54 cała kampania (20 misji) jest dostępna
z ekranów gry.
Skrypt misji wykonuje nasza maszyna wirtualna AFS, a samolot lata według modelu z `docs/FLIGHT_MODEL.md`.
Wszystko działa na zasobach z lokalnej instalacji gracza (`work/`, `godot/converted/`).

## Uruchomienie

Najpierw zbuduj GDExtension (wymaga godot-cpp `godot-4.5-stable`):

```bash
git clone --depth 1 --branch godot-4.5-stable https://github.com/godotengine/godot-cpp /tmp/godot-cpp
cmake -S . -B build-gd -G Ninja -DOPENAIRFIX_BUILD_GDEXTENSION=ON -DOPENAIRFIX_BUILD_TOOLS=OFF \
      -DOPENAIRFIX_BUILD_LAUNCHER=OFF -DOPENAIRFIX_GODOT_CPP_DIR=/tmp/godot-cpp -DCMAKE_POSITION_INDEPENDENT_CODE=ON
cmake --build build-gd --target openairfix_gdext_install
godot --path godot res://scenes/mission.tscn -- --game="/ścieżka/Airfix Dogfighter" --mission=AlliedMission1
```

Szybka przebudowa po zmianach w C++ (maszyna z wygenerowanym `cmds.txt`, Etap 45): `tools/build_inc.sh` kompiluje
tylko obiekty starsze od źródeł lub nagłówków, każdy do pliku tymczasowego przenoszonego dopiero po sukcesie, potem
linkuje; `tools/sync_build.sh` kopiuje zmienione źródła i woła go. Pełna kompilacja (94 pliki) na 2 rdzeniach
przekracza limit czasu jednego polecenia i — przerwana — zostawiała niekompletne obiekty.

Biblioteka musi być zbudowana na systemie z glibc nie nowszym niż ten, na którym działa Godot. Zbudowana na
nowszym (np. glibc 2.38+) nie wczyta się na Ubuntu 22.04 (`GLIBC_2.38 not found`: `__isoc23_strtol`, `fmodf`).

Samolot gracza: blok `SELA` odprawy misji (`Game/Missions/Briefing/allied1.brf` itd.) — tak samo ustawia go
`Dogfighter.exe` przy wyborze misji; `AIRS` to lista do wyboru. Inny samolot: `--aircraft=AcTyphoon`.

Najprościej uruchomić z launchera: **Graj**, z wyborem misji (`docs/LAUNCHER.md`). Z `--game` skrypty są czytane wprost
z `Resource.up` gracza; bez niego — z `work/extracted/Resource`.

Do działania potrzebne są:

- rozpakowane `Resource.up` w `work/extracted/Resource`, z którego czytane są skrypty `.afs`;
- poziom i modele z `level2godot` i `ccf2gltf` w `godot/converted/`;
- opcjonalnie `work/texts/loc_<język>.json` (`text2json`) z tekstami komunikatów oraz
  `work/research/aircraft_types.json` z parametrami samolotów.

Argumenty po `--`:

| Argument | Działanie |
|---|---|
| `--mission=<nazwa>` | misja dla `scenes/mission.tscn` (domyślnie `AlliedMission1`) |
| `--game=<katalog gry>` | skrypty wprost z `Resource.up` (używa launcher) |
| `--resource=<katalog>` | rozpakowane zasoby zamiast archiwum |
| `--language=<język>` | domyślnie `Polski` |

**Gra od menu głównego (Etap 55):** scena główna projektu to `scenes/frontend.tscn` — ekrany oryginału
(640×480, skalowane do okna) z grafiką czytaną w locie z gry (`Graphics/Frontend`, czcionki `Graphics/Fonts`,
teksty `<język>.loc`). `godot --path godot -- --game="/ścieżka/Airfix Dogfighter"` otwiera grę jak dla gracza,
launcher robi to samo przy pozycji „Kampania (menu gry)” (strzałki wyboru misji; dalsze pozycje — pojedyncza misja):

1. **Menu główne** — tło `mainmenu1…12`, podświetlenia `hi_*` w punktach aktywnych z `mainmenu_mask.raw`;
   mysz albo strzałki/Enter (P — pilot, K — kampania, O — opcje, Esc — okno logowania jak w oryginale). Po uruchomieniu okno logowania
   MmLogin (0x409413); „wyloguj” (drzwi) → MmLogin, „pilot” → MmPilotRoster bieżącego pilota (0x409a0a…0x409ab0). Gra wieloosobowa pokazuje
   komunikat „niedostępne”; napisy końcowe — Etap 84; malowanie — `scenes/paintroom.tscn` (Etap 76), edytor domu — `scenes/house_editor.tscn`
   (Etap 79, `docs/HOUSE_EDITOR.md`).
2. **Piloci** (Etap 86, `scripts/gui_pilots.gd`) — MmLogin (lista pilotów, zdjęcie, Nowy / Skasuj / Informacje /
   Logowanie / Wyjście z gry), MmNewPilot (pseudonim, wybór zdjęcia przewijaną listą), MmPilotRoster (zdjęcie, opis,
   medale z opisem z `Game\Missions\Medals\*.txt` i dużym obrazem), pytania o skasowanie i wyjście. Skasowanie —
   profil przemianowany na `.roster.usuniety` (oryginał usuwa plik) [projekt własny].
3. **Wybór misji** — książka z kartką `paper2_*`, przechylone wiersze „Misja N” czcionką maszynową, zakładka
   ALIANCI/OŚ, tytuł i zarys misji; Tab — strona, ↑/↓ — misja, Enter — odprawa.
4. **Odprawa** — tekst z łamaniem wierszy i odnośnikami (obrazek `<img>` po najechaniu), cele PRIM/SCND,
   ←/→ — samolot, Enter — start.
5. **Ładowanie** — losowe tło `LoadingScreen/load<1…25>_1…12` (ProgressInit: `rand() % 25 + 1`) [kod].
6. **Misja** — HUD z grafiką oryginału (niżej), Esc — okno pauzy (Wznowienie / Restartowanie / Wyjście do menu
   głównego, mysz lub Enter/R/Q), H — pomoc. Po wyniku okno ImMissionEnd (450×295: lista punktów z ikonami,
   osiągnięcia, wynik misji i całkowity) — Kontynuuj kampanię / Powtórka misji / Wyjście do menu.

Opcje: katalog gry, język, pełny ekran, sterowanie myszą (`user://openairfix.cfg`). Tekstowa kampania z Etapu 54
(`scenes/campaign.tscn`) zostaje dla testów (`work/pomiary/etap54/kampania.sh`).

**Sterowanie** — przypisania z `user.ini` gry (np. `bind x "+thrustinc"`), nadpisywane `user://user.ini`;
domyślnie jak w oryginale. Mysz (opcja „sterowanie myszą”: ruch — ster wysokości i lotki z samocentrowaniem,
przyciski — broń) i joystick/pad (lewa gałka, spusty — gaz, przycisk 1 — broń główna) działają równolegle z
klawiaturą. Polecenia: `+primattack`, `+secattack`, `+thrustinc/dec`, `+pitchup/down`, `+bankleft/right`,
`+camera_rear`, `use <broń>`, `use next`, `togglecamera` (F1), `status` (Tab), `msgwin` (F2). Dodatkowo W/S — gaz,
H — pomoc, Esc — pauza.

**Dźwięk i muzyka (Etap 56)** — szczegóły w `docs/SOUND.md`. Próbki WAV są czytane w locie z archiwum gry.
Model głośności jest jak w oryginale: mB = 1000·ln v, liniowe wygaszanie w mB między rmin a rmax, wysokość jako
mnożnik częstotliwości. Działają:
- silniki samolotów (rozruch 4 s, praca, bieg jałowy, skręt, wycie wraku) z parametrami z AirCraft.type,
  także własne odgłosy AcKomet i AcMe262;
- silniki pojazdów naziemnych i pływających;
- strzały i lot pocisków wszystkich broni, wybuchy, rykoszety, woda;
- znajdźki (`Blipp`, `Ammo`, `Techlevel1`), komunikaty;
- drzwi, przełączniki, tłuczki według materiału;
- dźwięki menu.

Muzyka to ścieżki CD z oryginału (menu 2, wybór misji i misja 4, wygrana 5, przegrana 6). Gracz podaje własne
zgrane pliki `trackNN.ogg|mp3|wav` w `Music/` gry albo `user://music`. Głośność efektów i muzyki ustawia się w
opcjach. Log odtwarzania: `OA_SOUND_LOG=1`.

**Obraz i interfejs na współczesnych ekranach (Etap 59, `godot/scripts/display.gd`)** [projekt własny — układ
elementów zostaje jak w oryginale, zmienia się tylko skalowanie]:
- tryb okna: okno, pełny ekran, pełny ekran bez ramki; rozdzielczość okna z listy (do rozdzielczości ekranu);
  Alt+Enter / F11 — pełny ekran; V-Sync, MSAA 2×/4×/8× (domyślnie 2×), limit klatek; filtrowanie anizotropowe 8×;
- skala interfejsu: „auto” = wysokość ekranu / 480 (Etap 162: przy 480 px HUD 1:1 jak w oryginale; 1080p → 2.25, 1440p → 3, 2160p → 4.5) albo stała 1–4;
  „ostre piksele” — tylko skale całkowite z filtrem najbliższym; przy skali ułamkowej filtr liniowy;
- HUD na ekranach szerszych niż 16:9 (21:9, 32:9) — w środkowym obszarze 16:9 (wyłączalne); obraz 3D poszerza się
  w poziomie (Hor+);
- menu i okna w misji (pauza, koniec misji): ekran 640×480 dopasowany z zachowaniem proporcji; pasy po bokach
  wypełnia przyciemnione, powiększone tło ekranu;
- ustawienia w Opcje → „Obraz…”, zapis w `user://openairfix.cfg` [obraz]; `--resolution` z wiersza poleceń ma
  pierwszeństwo przed zapisanym rozmiarem okna.
Zrzuty: `work/pomiary/etap59/menu_rozdzielczosci.png` (1920×1080, 2560×1080, 1280×1024), `hud_1920x1080.png`,
`hud_3440x1440.png`.

**HUD (Etap 55, grafika oryginału)** [kod, poza oznaczonymi]: układ z `AirCraft.type` FUN_10006b00 (wpis +0xbc
tablicy wirtualnej samolotu), tekstury z `AfVehicleType::LoadHUDGraphics` (AfEngine 0x1001a440):

| Element | Położenie (piksele ekranu, W×H) | Źródło wartości |
|---|---|---|
| zegar `clock1` „PALIWO” | środek (W/2 − 138, H − 40); licznik (−15, +10) | wskazówka paliwo/pojemność, licznik % |
| zegar `clock2` „PRĘDKOŚĆ” | środek (W/2 + 138, H − 40); licznik (−15, +10) | wskazówka +0x540 = przepustnica wygładzana 0.95/0.05 na krok (AirCraft 0x10003ba2, Etap 69), licznik \|v\|·100 |
| panel `weapon1` „GŁÓWNA” | (W/2 − 97, H − 72); ikona `weapon_<broń>` (+6, +6); licznik amunicji (+16, +40) | karabin |
| panel `weapon2` „POBOCZNA” | (W/2 + 33, H − 72) | broń poboczna |
| prostokąt stanu broni | (+6, +6) 52×30, kolory 0xbf269a1a…0xbfbd1700 (5 stopni) | indeks = `AfWeapon::GetTechLevel` (vtable +0x5c, 0x10023bb0), `GtScreen::Fill` z GT_ALPHA 2 = mnożenie (gtDirect3D: źródło ZERO, cel SRCCOLOR) [kod, Etap 69] |
| `techstar` (alianci) / `techcross` (oś) | (W/2 − 32, H − 72); licznik (+16, +40) | poziom techniki |
| kadłub `armour_meter` + `armour` | (8, H − 136) (6 przy szerokości < 640); łuk zasłaniany czernią od −π/4 o (1 − %/100)·π, promienie 44…62, środek (72, +64) | wytrzymałość |
| ikona `Ac<typ>` | (50, +11); licznik % (57, +78) | typ samolotu |
| radar `radarframe` (64×128 + odbicie) | środek (W − 72, H − 72) (y = 70 przy szerokości < 640); zasięg 24 j. × 2,5 px; plamki ±0,6 px: wrogowie (1; 0,247; 0,247), swoi (0,247; 1; 0,247); smuga wiązki 10 × 0,08 rad, promień 61, kolor (0,12; 0,56; 0,12); Etap 162: znacznik gracza ±2 px (0,75; 0,75; 1; 0,6), plamki 4 kwadraty, kolor wg drużyny (+0x8c), filtr pięter (FLRY) dla innych pokoi, znajdźki z pulsującym pierścieniem, zarys bieżącego pokoju z LLST/LDAT (0,37; 1; 0,37) przycięty do koła 60 px | `NfMission::RenderRadar` 0x10031930 |
| komunikaty | wyśrodkowane od H − 100 co 12 px, tło `message_shade_left/middle/right`, najnowszy biały, starsze 0xffccbbaa, przewijanie 0,128 px/ms | `NfMission::ProcessEvent`, zdarzenie 6 |

Zegar (FUN_10007330): tarcza 64×64 o środku w punkcie, wskazówka `indicator` z osią w (7, 28), kąt
(0,5 − v)·5π/4 od pionu. Licznik (FUN_10009280/93a0): 4 cyfry `%04d`, bębny z `digits` (cyfra d — wiersz
11d + 1, 7×9 px), każdy dąży do celu z czynnikiem 0,0005^dt i obraca się krótszą drogą. Ekran wirtualny ma
wysokość = ekran / skala interfejsu (Etap 59, wyżej). Celowniki (Etap 69, `AfWeapon::RenderCrosshair` 0x10024120)
**[kod]**: po HUD broń poboczna (+0x494), potem karabin (+0x490) (AfVehicle 0x1001dbc6); tekstury MGsight (WpMgun),
ROsight (WpRocket, WpParticlebeam, WpTeslacoil), BOsight (WpABomb); z celem punkt = pozycja + odległość·kierunek
celowania, bez celu — 16 j. wzdłuż nosa przycięte trafieniem BSP (t); rozmiar tekstura·(2 − t), wygładzany 0.9/0.1
co 1/24 s; kolor: bez celu 0x7fffffff, z celem-pojazdem żółty → czerwony wraz z dokładnością celowania
(Etap 70); tylko dla żywego gracza. Wskazówka paliwa i jej licznik pulsują przy pustym baku (+0x550: 0xffff0000 +
v·0x101, v = 159 + 95·sin(0.08·n)). [uproszczenie] wybór celu jak `weapons.aim_target`. Radar (Etap 58, `NfMission::RenderRadar` 0x10031930) **[kod]**: kąt wiązki +0x520 −= 2.5133·dt
(0x1002cab4), odcinki w (sin, cos)·61 od kąta + i·0.08; plamki z przezroczystością 0.5…1 zależną od kąta do wiązki;
`radarthing1` w (cx−48, cy−49), `radarthing2` w (cx−48, cy+28), oba z kopią odbitą w cx+17. Tekstowy HUD
z Etapu 54: zmienna środowiskowa `OA_TEXT_HUD=1`.

## Z czego się składa

| Część | Plik | Źródło zachowania |
|---|---|---|
| Maszyna wirtualna AFS jako węzeł | `godot/extension/src/oa_mission.*` (C++, `libs/oaafs`) | `docs/AFS.md` |
| Model lotu | `godot/extension/src/oa_aircraft.*` (C++) | `docs/FLIGHT_MODEL.md` |
| Host funkcji AFS, wyzwalacze, drzwi, znajdźki, HUD | `godot/scripts/mission_game.gd` | `docs/AFS.md`: „Semantyka funkcji”, „Odpalanie wyzwalaczy”, „Obsługa zdarzeń po stronie aktorów”; znajdźki i paliwo: `docs/PICKUPS.md` |
| Karabin maszynowy i pociski | `godot/scripts/weapons.gd` | `docs/WEAPONS.md` |
| Czołgi i stanowiska działa | `godot/scripts/ground_ai.gd` | `docs/GROUND_UNITS.md` |
| Pilot AI samolotu, graf pokoi | `godot/scripts/air_ai.gd`, `mission_game.gd` | `docs/AIR_AI.md` |
| Scena | `godot/scenes/mission.tscn` | — |

Kolejność startu jest taka jak w silniku: `NewProcess("mission")` → `SetupLevelData` (tu `LoadUserLevel` wczytuje
scenę poziomu) → `SetupServer` (tu `Console("spawn")` tworzy samolot gracza) → `SetupClient`.
Po pojawieniu się gracza wywoływane jest zdarzenie `Spawned`. Komunikaty `Message(id, …)` biorą tekst z `.loc` po id.

## Co jest wierne, a co uproszczone

**Wierne opisowi z analizy:**

- Harmonogram skryptu i konstrukcje AFS (`action` co 0,25 s, `sync` co 0,5 s).
- Wyzwalacze: kule i pokoje sprawdzane co klatkę, pozostałe zatrzaskowe ze zdarzeń.
  `TriggerSquadKilled` odpala, gdy w eskadrze nie zostanie nikt.
- Bazy GuAllyBase/GuAxisBase (drużyna 1/3, eskadra 1990/1991) — obiekty `ally_base`/`axis_base` z poziomu; od Etapu 65
  każdy węzeł INS3 modelu (budynek, radar, hangar, wóz) to osobny aktor ze zdrowiem 20 (`docs/GROUND_UNITS.md`).
- Drzwi: zamek działa tylko w spoczynku; przełącznik światła jest „drzwiami” dla `TriggerOpen`.
- Model lotu:
  - stałe ciężaru, nośnej, ciągu, sterów i tłumienia;
  - obroty silnika;
  - opadanie nosa przy małej prędkości;
  - sondy podłoża.
- Karabin maszynowy (tech 0):
  - odstęp 0,12 s, prędkość 40, obrażenia 3;
  - balistyka −1.1784, czas życia 4 s;
  - wyprzedzenie celu w stożku cos ≥ 0,95 i zasięgu 16;
  - bez amunicji strzela 10× wolniej.

**Założenia i uproszczenia (stan po Etapie 58 — historyczne; aktualny stan różnic: `docs/AUDYT.md`):**

- **Model lotu** według `docs/FLIGHT_MODEL.md`: krok stały 12 ms (samolot), czynnik sterów i sondy podłoża z kodu
  (Etap 36; dawne założenia `f = v/2` i sondy ×4 zastąpione). OBB z BSP przy zderzeniach ze ścianami (Etap 37).
  Etap 58: całkowanie jak `CcODE::EulerODE` + `CcRigidBody::Derive` — jawny Euler, kwaternion z normalizacją
  i opór momentu pędu L̇ = τ − 6·L (pole typu +0x74).
- **Kolizje świata:** z `--game` — BSP pokoi i portale z CCF domu (Etap 37); bez archiwum gry — siatki domu i mebli
  (`create_trimesh_collision`).
- **Przynależność do pokoju:** samoloty, znajdźki i (od Etapu 53) pojazdy naziemne śledzą pokój przez portale
  (`SetPosAndTracePortals`). Prostopadłościany pokoi (`room_of`) zostały tylko jako przybliżenie dla wyzwalaczy
  bez aktora z pokojem BSP, dla celów tras AI i bez archiwum gry.
- **AI samolotów** według `docs/AIR_AI.md`; od Etapu 53 także bombowce Au* (AuJunker86, AuLancaster, AuB17 — ta sama
  klasa AirCraft.type co myśliwce).
- **AI naziemne** (`docs/GROUND_UNITS.md`): czołgi, stanowiska działa, od Etapu 53 działka przeciwlotnicze (GuM20AA,
  GuSWS43 — AI czołgu, własne działo) i pojazdy zwykłe (jeep, ciężarówki, ambulans… — jazda bez działa).
  Etap 59: jazda bryłą z fizyką kół GroundUnit.type (`ground_body.gd`: cztery sondy, siły kół przednich i tylnych,
  Euler z −6·L, zderzenie OBB e = 0.01), postrzeganie wachlarzem 32 promieni z 11 przegródkami, omijanie i cofanie
  jak w kodzie, gałąź „poza ziemią” (pięć sond bryły, hamowanie −m·v punktu). GuPanzerwerfer, GuCoastDefFort i GuSearchlight
  nie mają AI w oryginale (CreateAI zwraca pustkę). Sterowce (AuBlimp, AuGrafZeppelin) stoją: skrypty nigdy nie
  włączają im AI.
- **Jednostki pływające (Etap 57, `docs/WATER_UNITS.md`)**: WuHMSbelfast, WuEnterprise, WuSubU995 według
  `WaterUnit.type`. Działają:
  - fizyka bryły co 33 ms: ciężar, wypór w środku i 4 narożnikach, ciąg na rufie, para sił steru, tłumienie w wodzie i w powietrzu;
  - poziom wody z BSP (materiał 15), także woda w obiektach domu, np. w wannie;
  - patrol okrętów: gaz ±100 %, ster ±50 %, odwrót przed przeszkodą;
  - wybór celu i działa AfCannon z celowniczymi AfCannonAI: Enterprise ma 8 dział, w tym rakiety;
  - cykliczne zanurzanie okrętu podwodnego (strzela tylko wynurzony).
  Od Etapu 58 także zderzenie OBB ze światem jak w 0x100025a0 (`CcConstraint`, odbicie 0.1 w wodzie, zerowanie pędu
  poza wodą), tłumienie pędu i momentu pędu we właściwych polach (okręty pływają do 2.34 j./s) i pokój przez portale.
- **Graf pokoi dla AI** pochodzi z portali CCF domu, jak w `AfAIrouter` (z `--game`; bez archiwum gry — z `portals` w `converted/collision/<świat>.json`, Etap 167; przybliżenie z siatek `doorway_*` tylko bez tych danych).
- **Broń** (`docs/WEAPONS.md`, Etapy 43–45): karabin, działko, rakiety, bomby (z bombami kasetowymi), pocisk
  samonaprowadzający, mina na spadochronie, bomba atomowa i działo cząsteczkowe według kodu `Projectiles.type`,
  poziomy techniki 0–4, wybuchy `FxExplosionAnim` / `FxABombExplosion`, bronie dodatkowe AI (tryby 0 i 1),
  cewka Tesli z łańcuchem, impulsy wybuchów i wyładowań, odbicia pocisków działka, ogień w sojuszników, woda
  (materiał 15), zaczepy z węzłów modeli, emiter `special0`. Wytrzymałość baz: 200.
  Etap 58: pociski trafiają bryły pojazdów (dynamiczny BSP wszystkich pojazdów) jednym odcinkiem jak
  `NfProjectile::DetectCollisions`; kule promienia tylko dla tłuczków i baz z poziomu; rykoszet tylko z karabinu.
- **Drzwi** otwierają się obrotem siatki o kąt z danych instancji `INS3iadoor` (stopnie ze znakiem, np. 136°,
  −129°; bez archiwum gry — z `ins3_param` modelu poziomu (Etap 167), bez danych 95°) z prędkością 0.5 rad/s (IaDoor: krok 10 ms, 0.005 rad na krok — Etap 58); strzał gracza otwiera je jak w `IaDoor::ProjectileCollision`
  (z kluczami, Etap 53). Zamknięte drzwi blokują linię widzenia i jazdę AI.
- **Znajdźki, punktacja, profil i ekran kampanii** — `docs/PICKUPS.md`, `docs/SCORING.md` (Etapy 46–52).
- **Pominięte:** ~~gra sieciowa~~ (przeniesiona — audyt R2, Etap 210; pojedynek z botami bez sieci zostaje jako projekt własny — `docs/DOGFIGHT.md`); IPX w sieci. Etap 107 (audyt R36): dawny opis
  „pominięte: dźwięk, radar, światła pokoju, efekty FX” był nieaktualny — dźwięk (`docs/SOUND.md`, R21), radar i HUD
  (Etap 89), światła pokoju z mapami światła (Etap 91) i efekty AfFX (`docs/EFFECTS.md`, R15) są przeniesione.

## Testy

| Test | Polecenie (w `godot/`) | Wynik (2026-11-21) |
|---|---|---|
| Model lotu: znaki sterów, prędkość ustalona, opadanie | `godot --headless --path . res://tests/flight_model_test.tscn` | 6/6 OK |
| Pełne przejście misji skrótami (teleport do znajdziek, zniszczenie celów, lądowanie) | `godot --headless --path . res://scenes/mission.tscn -- --autopilot=walkthrough --quit-after=30` | `MISJA ZAKOŃCZONA SUKCESEM` po 27,5 s gry (od Etapu 46 odwiedza też stanowiska naprawcze i zrzuty), wszystkie komunikaty 1100–1112 i 1000–1003 po polsku |
| Cała kampania przez ekrany (Etap 54): pilot, kampania, odprawa, misja przejściem testowym, wynik, powrót | `work/pomiary/etap54/kampania.sh <pilot> <n> [nowy\|tab]` (klawisze z `tests/key_feeder.gd`) | pilot `kampania54`: 20/20 misji, profil ALMI 10, AXMI 10, ekran „KAMPANIA OSI UKOŃCZONA” (2026-11-25) |
| Menu gry → wybór misji → odprawa → ekran ładowania → misja z HUD oryginału (Etap 55) | `OA_LOADING_HOLD=3 OA_KEYS="1:K;2:Enter;3:Enter" OA_SHOTS="4.5:a.png;9:b.png" OA_KEYS_QUIT=10 xvfb-run godot --rendering-driver opengl3 --path . -- --game=…` | zrzuty `work/pomiary/etap55/fe_loading.png`, `fe_misja.png` (LoadVision + HUD) (2026-11-25) |
| Okno pauzy (Etap 55) | `OA_KEYS="3:Escape" OA_SHOTS="4:pauza.png" … res://scenes/mission.tscn -- --mission=AlliedMission1` | `work/pomiary/etap55/pauza.png` |
| Model dźwięku (Etap 56): WAV z archiwum, ścieżki wyszukiwania, CalcVolume, tłumienie | `godot --headless --path . -s res://tests/sound_test.gd -- --game=…` | 16/16 OK (2026-11-25, z panoramą Etapu 58) |
| Jednostki pływające (Etap 57): pływanie, prędkość, ster, zanurzanie, AfCannonAI | `godot --headless --path . -s res://tests/water_unit_test.gd` | 25/25 OK (2026-11-25, ze zderzeniami Etapu 58) |
| Dźwięk w nagraniu (Etap 56) | `xvfb-run godot --rendering-driver opengl3 --write-movie m.avi … --mission=AxisMission1 --autopilot=land --quit-after=12` | `work/pomiary/etap56/dzwiek_start.mp4`, widmo `spec.png` |
| Pauza, pomoc, wyjście do kampanii | `OA_KEYS="…;10:Escape;14:Escape;16:F1;19:Escape;20:Q"` (z `xvfb-run` i `OA_SHOTS` — zrzuty) | czas misji stoi w pauzie (5.05 s przed i po), Q wraca do kampanii; zrzuty w `work/pomiary/etap54/` |
| Lądowanie z klawiatury (start, lot, zdjęcie gazu, przyziemienie) | `… -- "--game=…" --mission=AxisMission1 --autopilot=land --quit-after=16` | przyziemienie po ~3 s lotu, zatrzymanie do 0.04 j./s bez utraty wytrzymałości (AlliedMission2 — na pasie; AlliedMission1 — uderzenie w drzwi przed pasem, −5) |
| Przejście wszystkich 20 misji kampanii (Etap 53) | `work/pomiary/etap53/run_all.sh [misje…]` (wynik w `summary.txt` obok) | 20/20 `MISJA ZAKOŃCZONA SUKCESEM` (2026-11-24) |
| Bramka wykrywania zderzeń samolotu (Etap 99) | `… --autopilot=accel` z `OA_ACCEL_WAIT=10` | rozbieg do ściany zgodny z `path.dat` do 0.02 j.; `OaAircraft.detect_tick` / `get_detect_seq()` |
| Rozbieg do porównania z `path.dat` oryginału (Etap 97) | `OA_ACCEL_DT=0.1 [OA_ACCEL_WAIT=10] … -- "--game=…" --mission=AlliedMission1 --autopilot=accel --quit-after=13` | log `accel:` od t = 0 co 0.1 s z `nos_y`; `OA_ACCEL_WAIT` — postój przed gazem (oryginał stoi przed pierwszym „x”) |
| Start i lot | `… -- --autopilot=takeoff --quit-after=6 --shot=<plik.png>` (z ekranem, np. `xvfb-run`) | oderwanie po ok. 4 s, lot nad dywanem |
| AI samolotu | `… -- --autopilot=ai --quit-after=60` | Fw190 lata po holu, ale nie dociera do gracza na piętrze — zgodnie z uproszczeniem |
| Formaty edytora domu (Etap 79): `.afs`, `.level`, GCCS, świat, scena poziomu | `godot --headless --path . -s res://tests/house_level_test.gd -- --game=…` (`OA_GCCS_REF=work/pomiary/etap79/gccs_ref.txt`) | 11/11 poziomów, 0 błędów (2026-11-26) |
| Edytor domu (Etapy 79–81): kamera, mapa, piętra, okna, zapis, obiekty, ustawienia | `OA_HE_TEST=quit xvfb-run godot --path . res://scenes/house_editor.tscn` | 41/41 OK (2026-11-26) |
| Bronie (scena syntetyczna) | `godot --headless --path . res://tests/weapons_test.tscn` | 44/44 OK (2026-11-24) |
| Ekran kampanii (profil, odblokowane misje, samoloty z odprawy) | `godot --path . res://scenes/campaign.tscn -- --pilot=<nazwa> [--game=…]` (`--campaign-dump` — lista bez okna, `--campaign-start` — od razu misja) | dla profilu po AlliedMission1: misja 1 ✓, 2 dostępna (Hurricane/Typhoon), 3–10 zablokowane |
| Punktacja misji (`docs/SCORING.md`) | `… -- "--game=…" --autopilot=selfbomb --quit-after=12` (`OA_SELFBOMB=2 OA_NOBOOST=1`) | „crashes 1 × −1000”, wynik −1000 — jak w oryginale |
| Znajdźki i paliwo (scena syntetyczna) | `godot --headless --path . res://tests/pickups_test.tscn` | 22/22 OK (2026-11-24) |
| Przedmioty tłukące się (IaBreakable) | `… -- "--game=…" --autopilot=china --quit-after=6` (`OA_PKDBG=1`) | wazon rozbity karabinem po ok. 0.8 s ognia, zrzut spada z półki |
| Świat kolizji BSP (scena syntetyczna) | `godot --headless --path . res://tests/world_collision_test.tscn` | 14/14 OK (2026-11-24) |
| Rakiety i bomba na prawdziwym poziomie | `… -- "--game=…" --autopilot=weapons --quit-after=8` | dwie rakiety po 9 + 2.75, bomba niszczy Tiger1 |
| Pocisk samonaprowadzający i mina | `… -- "--game=…" --autopilot=missile --quit-after=8` | pocisk skręca o 15° i trafia Tiger1, mina wybucha 2 s po zrzucie i niszczy go |
| Cewka Tesli i działo cząsteczkowe | `… -- "--game=…" --autopilot=tesla --quit-after=7` (`OA_WLOG=1`) | cewka niszczy Tiger1 w ~1.4 s |
| Bronie dodatkowe AI | `… -- "--game=…" --autopilot=ai --ai-weapon=N` (`OA_WLOG=1` — log strzałów) | N = 6: pocisk Fw190 namierza Church1; N = 7: zrzut miny |

Tryby `--autopilot` służą tylko do testów i sprawdzają łańcuch skrypt → host → wyzwalacze → skrypt.

### Przejście testowe `--autopilot=walkthrough` (Etap 53)

Raz na sekundę jeden krok, między krokami powrót do bazy (skrypty karzą pobyt na wrogim terytorium):

0. aktywny napastnik (wróg z celem z `AISetTargetActor` albo z celem działa) — najwyżej co 6 s; przy zdrowiu
   poniżej połowy — lot po `PuRepairs`, a bez niej **naprawa testowa** (uproszczenie: test sprawdza logikę misji,
   nie przeżywalność);
1. znajdźki leżące ≥ 2 s, do 3 podejść każda;
2. wyzwalacze gracza: kula statyczna, kula wokół aktora, pokój;
3. przełączniki; drzwi z `TriggerOpen` (strzał, z kluczami; od Etapu 59 najpierw drugie skrzydło tego samego
   przejścia — zamknięte skrzydło, którego prostopadłościan styka się z drzwiami wyzwalacza, bo skrypt może po
   otwarciu zamknąć zamkiem oba, AxisMission8 `aLockLiving`); `TriggerCleared` (rozbicie przedmiotów w kuli);
   przedmioty z ukrytą znajdźką;
4. pozostali przeciwnicy; od pierwszej powtórki — pozostałe zamknięte drzwi (przejazd jednostek AI);
5. lądowanie w bazie; potem do 40 powtórek co 5 s.

Teleporty ustawiają pokój BSP gracza wprost i na 1 s wyłączają test przejścia przez ścianę (dotyczy lotu, nie
przeskoku). Etap 163: powrót do bazy w pozie startu (kurs z AddStartPos), a gdy skrypt ma kulę lądowania
(`TriggerStaticSphere`) w promieniu 2 j. od startu — do jej środka; po pierwszej powtórce przejście czeka po powrocie
do 4 s na przyziemienie (AlliedMission9: `IsOnGround` i prędkość ≤ 1 w `aMissionSuccess`). Pas bazy AM9 opada —
oryginał też zsuwa się ze startu (pomiar `work/pomiary/etap163/e163_am9_*.csv`), więc lądowanie przy starcie bywało
nieudane. Wszystko to są skróty testu — w zwykłej grze nie działają.

Test ekranów (Etap 54): `OA_KEYS="czas:Klawisz;…"` — wciśnięcia w sekundach od startu albo `Wn+s` (s sekund po
n-tym wyniku misji), `TEXT=napis` wpisuje tekst do pola; `OA_SHOTS="czas:plik.png;…"` — zrzuty;
`OA_CAMPAIGN_EXTRA="--autopilot=walkthrough"` — argumenty dla misji startowanych z kampanii.
Etap 164: `CLICK=x,y` w `OA_KEYS` — lewy przycisk myszy w punkcie okna; `tests/key_feeder.gd` uruchamia też
frontend (`OA_KEYS` / `OA_SHOTS`), np. `OA_KEYS="2:CLICK=320,323;4:CLICK=215,300" OA_SHOTS="5.5:menu.png"` —
logowanie, kampania, zrzut (porównania z Wine, `work/pomiary/etap164/`).
Etap 166: `OA_TEST_KILL=t` — zestrzelenie gracza po t s misji (okno „Misja przegrana” do zrzutu) [projekt własny,
test]; zrzuty frontendu w 640×480 — `--resolution 640x480`; w scenie misji `tests/key_feeder.gd` działa tylko z ustawionym
`OA_KEYS`.

Zmienne diagnostyczne (Etap 53): `OA_TRACK=<wzorzec nazwy>` (albo `PLAYER`) — położenie, pokój i trasa aktorów co
`OA_TRACK_DT` s (domyślnie 5), `OA_TRACK_ROUTE=1` — z punktami trasy; `OA_TPDBG=1` — pokój po teleporcie testu;
`OA_PROBE="x,z;…"` — podłoże Godota i BSP pod podanymi punktami.
Etap 58: `OA_DOOR_DUMP=1` — kąty drzwi z danych i obrót siatek (`tests/_door_dump.gd`), z `OA_OPEN_DOORS=1` —
otwarcie wszystkich drzwi; `OA_CAM_POS="x,y,z"` + `OA_CAM_LOOK="x,y,z"` — kamera w punkcie.
Etap 59: `OA_GU_RAYS=<nazwa>` — trafienia promieni wachlarza pojazdu (punkt, normalna, powierzchnia, aktor);
`OA_DOOR_TRACK=1` (z `OA_DOOR_DUMP`) — stan i prostopadłościany drzwi salonu co 3 s; `OA_GAP_RAY=1` — promienie przez
przejście salon–hol; `OA_RAY_PROBE` (z `OA_DOOR_DUMP`, `OA_RAY_PROBE_ROOM`) — promienie poziome dookoła punktu x,y,z;
`OA_ROUTE_DIR=1` — kierunek pojazdu do pierwszego punktu trasy; `OA_GU_HEAD`, `OA_GU_VIEW` — kierunek i widok pojazdu
(`tests/_gu_head.gd`, `tests/_gu_view.gd`). Linia `OA_TRACK` ma dla pojazdów prędkość, „na ziemi”, gaz, skręt,
kontakty, kurs, `góra.y` i przegródki. `OA_GU_DRIVE=<nazwa>` + `OA_GU_DRIVE_T=<s>` — decyzje jazdy pojazdu
zwykłego przez ±1 s. `OA_GU_AROUND=<nazwa>` + `OA_GU_AROUND_T=<s>` — jednorazowo promienie dookoła pojazdu
(statyczne / dynamiczne); `OA_SEG`, `OA_SCAN` (z `OA_DOOR_DUMP`, `OA_RAY_PROBE_ROOM`) — odcinek z przesunięciami
bocznymi i skan promieni równoległych.
Etap 60: `OA_FIRE=1` — strzał w pierwszy IaFlammable przez pełny łańcuch trafienia (trace_projectile → źródło/indeks →
obiekt statyczny → przodkowie CcNull) i kamera na ogień, po 2 s wybuch rakiety przed kamerą (`tests/_fire.gd`);
efekty AfFX — `docs/EFFECTS.md`.
Przejście wszystkich 20 misji po Etapie 60 (`work/pomiary/etap60/reg/par.sh`, 2 misje naraz, z obiektami INS3 świata
i efektami FxFire/FxExplosionAnim): 19/20 sukces, 0 błędów; AxisMission7 — bez wyniku jak po Etapie 59 (odłożone).
Obiekty INS3 dodane ponad IAOB: IaFlammable w 12 misjach, IaElevator w 2.
Etap 118: światła podglądu pokoju malowania punktowe (OmniLight3D) z kodu; `OA_PR_TEST=quit` 0 błędów; zrzut
`tests/_pr_shot.gd`.
Etap 119: edytor domu — obiekty spadają wzdłuż wektora z chunku GRAV szablonu (obrazy i półki do ściany, znajdźki
zostają w miejscu, bez przeszkody w 60 j. — usunięcie); misje — węzły spoza Rooms/ w pokoju świata `@world`. Testy:
`OA_HE_TEST=quit` 0 błędów (nowe: GRAV, spadek obrazu do ściany), piloci 21/21, opcje 12/12, pokój malowania 0 błędów,
regresja 20/20 misji (czasy jak przed zmianą).
Etap 120: podpowiedzi menu głównego (780…787) i wspólne `OaUi.af_tooltip` (najmniej 50 × 10, jak GadTextbox z kodu);
kamera widoku miejsca pokoju malowania z kodu. Testy: `OA_TIP_TEST` 0 błędów, piloci 21/21, opcje 12/12, edytor i pokój
malowania 0 błędów; AlliedMission1/2, AxisMission1/5 — sukces (czasy jak w Etapie 119).
Etap 121: czcionka typewriter (z polską stroną) w podpowiedziach, okienku edytora i komunikatach misji zamiast system12;
znak spoza czcionki — kwadrat 4 × 4 jak w GtFont::Print; miejsca w szyku AI z kodu. Testy: podpowiedzi 0 błędów, piloci 21/21,
opcje 12/12, edytor i pokój malowania 0 błędów; regresja 20/20 misji (czasy jak w Etapie 119).
Etap 122: model bomby, ABomb i ParaMine obraca się za torem z opóźnieniem (k = 0.2, AfAmmo +0x120); lista pilotów — klik
w tor i przeciąganie znacznika (GadVertiDragbar). Testy: piloci 22/22, opcje 12/12, podpowiedzi, edytor, pokój malowania
i weapons_test 0 błędów; 6 misji — chwile sukcesu jak w Etapie 119.
Etap 123: pasek list (strzałki ∓ 1 wpis zaznaczenia, klik w tor, przeciąganie) jak GadListbox::Select z kodu — lista pilotów,
lista poziomów edytora domu, okno ustawień gracza. Testy: piloci 22/22, edytor 0 błędów, opcje 12/12; AlliedMission1, AxisMission1 — sukces.
Etap 124: kółko myszy nad listą zmienia zaznaczenie o 1 (GadListbox::Input z kodu) w liście pilotów, poziomów edytora
i oknie ustawień gracza. Testy: piloci 23/23, edytor 0 błędów, opcje 12/12.
Etap 125: okno statusu pojedynku — wiersze zaznaczane kliknięciem, kółko, strzałki i pasek (GadListboxEntry z kodu). Testy:
`OA_DF_STATUSTEST` OK, piloci 23/23, edytor 0 błędów; AlliedMission1, AxisMission1 — sukces.
Etap 156: samoloty z `CreateActor` obrócone o π jak gracz (ruch = R_y(kąt)·(+Z) gry — pomiary Etapów 23, 33, 154);
Must1 w AxisMission10 startuje jak w oryginale. Diagnostyka: `OA_AIR_HEAD=<nazwa>|PLAYER` (`OA_AIR_HEAD_T`,
`OA_AIR_HEAD_DT`; `tests/_air_head.gd`: nos, prędkość, stery, obroty), `OA_GCTL="t0,gaz,ster_wys,lotki"` — stałe stery
gracza od t0. weapons_test 0 błędów, `OA_DF_STATUSTEST` OK, regresja 20/20 — nowa baza czasów (`--seed=1`): AM1 44.82,
AM2 19.48, AM3 144.02, AM4 138.15, AM5 195.22, AM6 201.35, AM7 71.22, AM8 358.95, AM9 112.28, AM10 166.15, AxM1 28.55,
AxM2 100.82, AxM3 96.82, AxM4 50.68, AxM5 93.08, AxM6 164.82, AxM7 244.82, AxM8 313.08, AxM9 48.82, AxM10 390.42
(czas wiersza „WYNIK”).
Etap 155: prostowanie wywróconych pojazdów naziemnych (GroundUnit 0x10001a40, `ground_body.gd::_righting`) —
raz na sekundę moment k·m·0.2 wzdłuż osi Z (albo X), k 9…50; pomiar jeepa doktora w oryginale (AxisMission7, Wine)
i test `OA_GU_TIP="<nazwa>,<t>[,z|-z|x|-x]"` (`tests/_gu_tip.gd`: pojazd położony na bok wraca na koła po ≈ 7 s).
weapons_test 0 błędów, regresja 20/20, czasy wyników bez zmian (AM3 i AM9: inne zdarzenia już po zakończeniu misji).
Etap 151: obiekty misji z mieszaniem alfy (wariant `OA_ALPHA` shadera `obj_vertex_light`) zapisują głębię jak w grze
(gtDirect3D: obiekty trybami 2 / 1) — cień na pasie bazy nie przyciemnia już drugi raz przez skrzynię pod pasem (OQ 72).
weapons_test 47/47, pojedynek, pokój malowania i opcje (12/12) bez błędów, regresja 20/20; nowa baza czasów po
przebudowie importu Godota 27.11 (te same czasy ze skryptem sprzed zmiany): AM3 294.17, AM4 148.52, AM7 84.52,
AM8 318.83, AM9 142.92, AxM1 48.28, AxM5 461.40, AxM8 313.42, AxM9 230.98, AxM10 463.82 (reszta bez zmian).
Etap 145: cień pojazdów naziemnych i okrętów (półwymiary bryły modelu, pliki `…Shadow.gti`); przezroczyste materiały
pojazdów rysowane po cieniach; cienie pomijane bez okna i odświeżane po ruchu pojazdu (AxisMission7: 5.4 ms na klatkę).
weapons_test 47/47, pojedynek, pokój malowania i opcje (12/12) bez błędów, regresja 20/20 — czasy bez zmian.
Etap 144: cień samolotu (R56) z kodu AfVehicle — rzutnik z teksturą `<typ>shadow`, kierunek z sumy świateł pokoju,
malowany na BSP pokoju i widoczne obiekty poziomu; warstwy rzutników rysowane po przezroczystych obiektach
(`render_priority = 1`). Zrzut AlliedMission1 zgodny z grą. weapons_test 47/47, pojedynek, pokój malowania i opcje
(12/12) bez błędów, regresja 20/20 — czasy bez zmian.
Etap 142: kamera misji z kodu gry (FOV 90° poziomo — w porcie 73.74° pionowo, sprężysta kamera AfVehicle 0.75 j. za
i 0.1 j. nad samolotem, krok 0.7 co 12 ms, zasłanianie PhLine, `togglecamera` jak w grze); kadr zgodny ze zrzutem z gry.
weapons_test 47/47, pojedynek 0 błędów, regresja 20/20 — czasy bez zmian.
Etap 141: normalne ścian dla materiałów z `+0x3c` = 2 (ccf2gltf 0.6.5; render Cc 0x10019061). weapons_test 47/47,
pojedynek i pokój malowania 0 błędów, regresja 20/20. Nowa baza czasów: AlliedMission4 146.15 s (było 148.02),
AlliedMission5 189.35 s (191.22), AxisMission7 247.48 s (244.82); pozostałe bez zmian. Przyczyna [pomiar]: ten sam
zbiór trójkątów kolizji modeli (`create_trimesh_collision`), ale w innej kolejności po imporcie siatek z rozdzielonymi
wierzchołkami — wynik SAT zależy od kolejności trójkątów; podmiana `static/` na wersję 0.6.4 przywraca 148.02 s.
Etap 140: meble, bazy, przedmioty Ia* i znajdźki oświetlane jak w grze (statyczne 0xF0B0 kolorem bazowym, reszta
światłami pokoju, `mission_game._setup_instance_lights`); modele z ccf2gltf 0.6.4. weapons_test 47/47, pojedynek
i pokój malowania 0 błędów, regresja 20/20 — czasy jak w bazie.
Etap 139: korekcja gamma jak w gtDirect3D (`OaDisplay.apply_gamma`, ×(0.5 + 0.015·screen_gamma)) i kolory narożników
domów bez przeliczenia na liniowe (ccf2gltf 0.6.4, shadery) — ściany zgodne ze zrzutem z gry. Opcje 12/12, regresja 20/20.
Etap 138: wypalone kolory narożników mnożą teksturę we wszystkich materiałach domu (`OaPrelit.fix`, prelit.gd; importer
Godota włączał to tylko w części — allied_1 91 materiałów poprawionych). weapons_test 47/47, pojedynek i pokój malowania
0 błędów, regresja 20/20 — czasy jak w bazie.
Etap 137: niestatyczne obiekty domu (klamki, przełączniki, drzwi z danymi węzła) oświetlane światłami pokoju shaderem
`obj_vertex_light` (`mission_game._setup_runtime_lit`); ccf2gltf 0.6.3. weapons_test 47/47, pojedynek 0 błędów, regresja 20/20.
Etap 136: poprawiona reguła zasłaniania przy malowaniu domu (wielokąt trafiony od strony oświetlanej); ccf2gltf 0.6.2,
29 domów ponownie; regresja 20/20 — czasy jak w bazie.
Etap 135: malowanie domu z zamrażaniem obiektów z dynamicznym BSP (CcRoom::Freeze) i ich zasłanianiem; ccf2gltf 0.6.1,
29 domów ponownie. weapons_test 47/47, regresja 5 misji — czasy bez zmian.
Etap 134: domy z kolorami narożników po malowaniu jak przy wczytaniu w grze (`oa::formats::ccf_vertex_paint`, cienie BSP
[uproszczone]); ccf2gltf 0.6.0, 29 domów przekonwertowanych ponownie. weapons_test 47/47, pokój malowania 0 błędów,
regresja 5 misji — czasy bez zmian.
Etap 133: ustalone z kodu, że kampania przelicza kolory narożników przy wczytaniu (VertexPaint / PaintObject
z cieniami BSP) — port pokazuje kolory z pliku (R54, bez zmian w kodzie).
Etap 132: samoloty, pojazdy i łodzie w misjach oświetlane światłami swojego pokoju wzorem Cc (`shaders/obj_vertex_light.gdshader`,
`mission_game._update_obj_lights`); światła z CCF poziomu. Regresja 20/20 — czasy bez zmian.
Etap 131: podgląd pokoju malowania oświetlany jak w Cc.dll (`shaders/pr_vertex_light.gdshader`: kolor1 materiału
jako otoczenie, LitPoint, Gouraud). `OA_PR_TEST` 0 błędów.
Etap 130: ładunek działa / cewki jako float32 i próg z rand() 0…32767 (kod); test ParticleBeam stabilny (OQ 23).
`weapons_test` 47/47, regresja 20/20 (AxisMission9 116.28 s — inne losowanie).
Etap 129: pola zdarzenia wybuchu ABomb ustalone z kodu odbiorcy — port zgodny, bez zmian w kodzie.
Etap 128: bomby kasetowe tylko poza wodą (`+0x108` pocisku = „w wodzie” z kodu). Testy: `weapons_test` 46/46,
regresja AlliedMission1/5, AxisMission1/5 — czasy bez zmian.
Etap 127: v zdarzenia wybuchu pocisku = normalna ostatniego trafienia BSP (`bl["hn"]`, zero bez trafienia) zamiast
kierunku lotu; pole `+0x128` rakiety martwe. Testy: `weapons_test` 45/45, regresja AlliedMission1/5, AxisMission1/5
— czasy bez zmian.
Etap 126: tło kamery pokoju malowania (czerń) potwierdzone kodem sterowników; zrzut okna statusu pojedynku. Testy:
`OA_DF_STATUSTEST` OK, pokój malowania 0 błędów.
Etap 117: zawijanie GadTextbox jak AppendText (podwójne spacje, pusty wiersz); testy menu kończą się przez
`OaDisplay.quit` (bez wycieku); `--screen=mmoptions`. `OA_PL_TEST` 21/21, `OA_OPT_TEST` 12/12, `OA_HE_TEST` i
`OA_PR_TEST` 0 błędów; AlliedMission1/2, AxisMission1/5 — sukces.
Etap 116: wrak samolotu spada do rozbicia (FxExplosionAnim R 1.4) zamiast znikać po 2 s; regresja (`--seed=1`)
AlliedMission1/2/3/6, AxisMission1/5 — sukces (czasy AM3 / AM6 / AxM5 inne niż w Etapie 115 — przebieg zależy od chwili zniknięcia wraków).
Etap 115: brak wycieku ObjectDB przy wyjściu (OaMission po `OaUi.release`); pozycja startowa pojedynku bez
AddStartPos z kodu; regresja (`--seed=1`) AlliedMission1/2/3/6, AxisMission1/5 — sukces, 0 wycieków.
Etap 114: celownik przy każdej kamerze (poza menu w grze); okno statusu pojedynku z GadListbox i GadText; regresja
(`--seed=1`) AlliedMission1/2/3/6, AxisMission1/5 — sukces; pojedynek Apocalypse_Now — bez błędów.
Etap 113: trafienie zbliżeniowe karabinu naziemnego (r = 0.07, Projectiles 0x1000b650); `weapons_test` 0 błędów;
regresja (`--seed=1`) AlliedMission1–6, AlliedMission9, AxisMission1/5 — sukces, 0 błędów.
Etap 112: obrót odłamków IaBreakable i szyby z wzorów kodu; paleta ¤N z GtFont::Print; regresja (`--seed=1`)
AlliedMission1–3, AlliedMission6, AxisMission1/5 — sukces, 0 błędów.
Etap 111: `--seed=N` (powtarzalne przebiegi testowe; bez niego losowanie jak w oryginale, od czasu); diagnostyka
`OA_WT_HOLD`, `OA_TRACE`, `OA_ROOMDBG` (domyślnie wyłączone); regresja z `--seed=1`: AlliedMission1–3, AxisMission1/5 —
sukces, 0 błędów.
Etap 110: znacznik listy (GadVertiDragbar) przesuwa się po torze bez strzałek, jak w kodzie; AlliedMission1–3,
AxisMission1/5 — sukces; testy 0 błędów.
Etap 108: wyjście z menu bez wycieku tekstury (kursor zdejmowany w `OaDisplay.quit`); AlliedMission1/2, AxisMission1/5 —
sukces.
Etap 107: diagnostyka „przejścia przez ścianę” (odcinek, normalna, ciało), `tests/_ground.gd` (`OA_GROUND_BODIES`,
`OA_GROUND_TREE`), przełączniki diagnostyczne `OA_NO_GATE` / `OA_NO_LOD_COL` (domyślnie wyłączone); AlliedMission1–3,
AxisMission1/5 — sukces; testy 0 błędów.
Etap 106: licznik spoczynku pojazdów naziemnych i pływających jak AfVehicle (ruch i kontakt w warunku, zerowanie pędu,
start 1999 ms); `water_unit_test` 0 błędów; AlliedMission3/5, AxisMission5/8 — sukces; AxisMission10 — przejście
testowe > 500 s (R49, regresja sprzed Etapu 106).
Etap 105 (audyt R48): uśpienie pojazdu w spoczynku jak AfVehicle (licznik +0x458 ≥ 2000 ms bez sterowania, na ziemi,
|v|² < 0.03 → bez fizyki, budzi niezerowa kontrolka) — `OaAircraft.is_resting()`; testy 0 błędów, przejścia — sukces.
Etap 103 (audyt R47): OBB samolotu obrócony o 45° wokół osi „góra” jak w GetOBB (AirCraft.type 0x10007670) —
uderzenie czołowe hamuje zamiast obracać; testy 0 błędów, przejścia AlliedMission1–3, AxisMission1/5 — sukces.
Etap 102 (audyt R47): odcinek ruchu przed wykrywaniem zderzeń (AfVehicle 0x1001bc7f…0x1001bed2) w `OaAircraft.tick`
— trafienie wielokąta cofa środek o połowę drogi do trafienia i wymusza wykrywanie w tym kroku. Testy 0 błędów;
przejścia AlliedMission1–3, AxisMission1/5 — sukces (`work/pomiary/etap102/reg`).
Etap 101 (audyt R48): siatki niższych LOD-ów (modele `static/` z `--all-lods`) ukryte, ale z kolizją (`OaLod`,
`scripts/lod.gd`) — samolot stoi na `strip_LOD2` jak w oryginale (y 13.196). `world_collision_test`,
`flight_model_test` 0 błędów; przejścia AlliedMission1–3, AxisMission1/5 — sukces (`work/pomiary/etap101/reg`).
Etap 96 (audyt R21): dźwięki z kodu — role i promienie próbek Tesli / działa cząsteczkowego (eject raz, engine
i impact w pętli), dźwięk strzału jednostek naziemnych z typu amunicji (stanowisko działa — cannon4), przepustnica
pojazdów do dźwięku z kontrolek AI, brak dźwięku komunikatów (Message_short nieużywany), dźwięki frontendu tylko
na ekranie wyboru misji. `sound_test` 0 błędów; przejścia AlliedMission1/2, AxisMission1/5 — sukces.
Etap 95 (audyt R20): siódma sonda z odcinkiem (0, 0.75, 0) (wzdłuż „góra”, nie nos), siły „za wysoko” (bariera 8:
w dół i zerowanie pędu poziomego) i „w wodzie” (wypór) z flag +0x465/+0x466 ustawianych odcinkiem ruchu
(`OaAircraft.in_water/too_high`). `world_collision_test` 0 błędów; przejścia AlliedMission1–3, AxisMission1/3/5 —
sukces (`work/pomiary/etap95/reg`).
Etap 94 (audyt R19): śmigła w locie z kodu — obrót dt·rpm·120/(1 + 0.3·i), przenikanie łopaty (prop1) / tarcza
(prop2) od rpm 0.1 (`scripts/props.gd`); owiewki canopyin/canopyout bez przełączania (brak odwołań w kodzie).
Test `tests/props_test.gd` 8/8; przejścia AlliedMission1/2, AxisMission1/5 — sukces (`work/pomiary/etap94/reg`).
Etap 93 (audyt R18): warstwy rzutnika i naklejki rysowane jak RenderLayerPolys (·0.998 w układzie kamery, alfa
(1 − w)·natężenie z odcięciem strony w < 0, bez oświetlenia) — `OaProjector.layer_material`; poprawiona oś Z naklejek.
Zrzut `work/pomiary/etap93/spit_cmp.png`; test projektora 13/13; przejścia AlliedMission1/2, AxisMission1/5 — sukces.
Etap 92 (audyt R16): zgniecenie przez podnośnik odcinkiem po BSP jak w kodzie (`OaAircraft.world_body_node`),
odłamki szyby w układzie węzła okna bez skalowania szablonu do szyby. `OA_ELEV=1` — samolot gracza pod szyną
podnośnika i trafienie dźwigni (`tests/_elev.gd`, AxisMission8: zgniecenie po 11 s). Przejścia AxisMission5/8,
AlliedMission1/9 — sukces (`work/pomiary/etap92/reg`).
Etap 91 (audyt R15): światła efektów jak CcLight z mapą światła — warstwa af_lightmap_1 na wielokątach pokoju
(`OaAircraft.world_light_polys`, `scripts/lightmap_light.gd`), opcja Lightmaps (`option_lightmaps`); pokój punktu
przez portale od samolotu gracza (`mission_game.point_room`). Test `tests/projector_test.gd` 13/13; przejścia
AlliedMission1–3, AxisMission1/5 — sukces (`work/pomiary/etap91/reg`).
Etap 90 (audyt R15): rzutnik CcProjector (`scripts/projector.gd`) — ślady wybuchów i zmarszczki wody na trójkątach
pokoju z BSP oryginału, tekstura według materiału, rozmiar z półwymiaru; pokój wybuchu z pocisku. `OA_PROJ_DEBUG=1`
— wypis rzutników; `OA_FIRE_MARK=1` (z `OA_FIRE`) — kamera na ślad. Test `tests/projector_test.gd` 9/9;
`weapons_test` 0 błędów; przejścia AlliedMission1–3, AxisMission1/5 — sukces (`work/pomiary/etap90/reg`).
Etap 89 (audyt R13, R14, R17): AI i celownik — pokoje z BSP, wybór przejścia jak AfAIrouter, AIDisablePath /
AIEnablePath; okno wyniku z licznikami GadCounter (bębny cyfr, wiersze dodawane po kolei, wynik misji → wynik
całkowity). Zrzuty `work/pomiary/etap89/end_pair2.png`; przejścia AlliedMission1–3, AxisMission1/3/5 — sukces.
Etap 88 (audyt R7–R9): sterowanie z kodu — wiązania domyślne „controls_default” (D/C gaz, Space/Z broń, KP0
następna, LShift widok do tyłu, P pauza bez menu, F12 zrzut), kolejność wczytywania user.ini, joystick (krzywa v²,
martwa strefa, przepustnica bezwzględna); SysRq / F12 — zrzut `user://ScreenShots/Img%05d.tga`. Mysz w locie —
opcja portu. Test `tests/controls_test.gd` (6/6).
Etap 87 (audyt R37, część): porównanie z oryginałem w Wine (menu, logowanie, karta pilota) i poprawki — układy
z pakietu języka, okna na środku ekranu, przyciemnienie tła, fokus przycisków (Tab / Enter), Esc w menu → logowanie,
napis wersji, kolory ¤N, ramki zdjęć, wysokość wiersza 11 px (`docs/GUI_AFENGINE.md`). Testy: `OA_PL_TEST=quit` 21/21,
`OA_OPT_TEST` 12/12, `OA_PR_TEST` i `OA_HE_TEST` 0 błędów, AlliedMission1 — sukces.
Etap 86 (audyt R4, R26): okna z kodu zamiast ramek prototypu — piloci (MmLogin, MmLoginQuit, kasowanie,
MmNewPilot, MmPilotRoster), menu w grze ImStandard (lista z „Opcje” → MmOptions), okno końca misji, okna pokoju
malowania; okna własne portu (ustawienia, obraz, pojedynek, komunikat) w ramce AfWindow. Testy: `OA_PL_TEST=quit`
17/17, `OA_OPT_TEST=quit` 12/12, `OA_PR_TEST=1` 0 błędów, `OA_HE_TEST=quit` 0 błędów; przejście AlliedMission1
i AxisMission1 — sukces, 0 błędów. Uwaga do testów z `OA_KEYS` od menu: najpierw okno logowania (Enter =
Logowanie) albo `--screen=main`. Zrzuty `work/pomiary/etap86/`.
Etap 85 (audyt R3): okno Opcje (MmOptions) z kodu — `scripts/gui_options.gd`; menu główne 4 / klawisz O; trzecia
zakładka OpenAirfix otwiera dawne ustawienia portu (katalog gry, język, obraz, głośność). Test: `OA_OPT_TEST=quit`
(12/12: zakładki, przebindowanie, Zastosuj/Anuluj); `OA_OPT_TAB=<0..2>` — zakładka startowa do zrzutów.
Etap 84 (audyt R1): napisy końcowe z kodu (CreditScreen: tła, napisy, szum, ramka; wersje aliantów / osi po
ostatniej misji kampanii — threadend).
Etap 83 (audyt R25, R28): klawisze przycisków pokoju malowania z kodu (20, FUN_00417f80) i edytora domu (1/2/3,
D — duplikat, Esc — cofnięcie ruchu); testy 0 błędów.
Etap 82: audyt różnic oryginał ↔ port (`docs/AUDYT.md`, pozycje R1–R37 z priorytetami i kolejnością); edytor:
Shift = krok obrotu 45° (0x42834c, readme).
Etap 81: edytor domu, część C — obiekty interaktywne domu (INS3 świata + IAOB), klik: okna Door / Hatch / Window
Settings z kodu, włącznik i ciemny pokój, podpowiedzi 718/719, okno „Settings” aktora (kod „extra”); test 41/41.
Etap 80: edytor domu, część B (`docs/HOUSE_EDITOR.md`) — katalog 215 szablonów, okno HeSelectObject z podglądem,
nowy obiekt / aktor (`model%d`, pola domyślne z 0x425c10), przesuwanie i obrót myszą, kontrola podłogi i nachodzenia
(znacznik), postawienie, podniesienie, Delete, pozycja startowa; test `OA_HE_TEST=quit` 33/33.
Etap 79: edytor domu, część A (`scenes/house_editor.tscn`, `docs/HOUSE_EDITOR.md`) — ekran, przyciski, kamera stała
i swobodna, pokoje, piętra i mapa, okna Nowy/Wczytaj/Zapisz/Wyjście, zapis `.level` + `.afs` (generator `.afs`
identyczny z 11 plikami gry) w user://Save/Levels i pojedynek na zapisanych poziomach (scena z `.level` w locie);
testy `tests/house_level_test.gd` i `OA_HE_TEST=quit` — 0 błędów; pozostałe testy — 0 błędów; 3 misje kontrolnie 3/3.
Etap 78: okno „Ustawienia gracza” w pojedynku (GuiMultiplayer: samolot, kamuflaż, naklejki, podgląd 3D,
Graj!/Wyjście; `docs/DOGFIGHT.md`), ramki i gadżety AfEngine z kodu (`docs/GUI_AFENGINE.md`); testy 0 błędów.
Etap 77: pokój malowania bez uproszczeń narzędzi i podglądu — odcinek 0x41d3a0, pędzel co klatkę, rozmiary 0,
Shift, podpowiedź po 1 s, PgDn/PgUp/End/Home, kamera 0x41b4c0 (FOV 90° poziomo), śmigła, nazwa modelu; test 0 błędów.
Etap 76: pokój malowania (`scenes/paintroom.tscn`, `docs/PAINTROOM.md`) — układ, paleta, narzędzia, zapis TGA
w user://Stickers, podgląd 3D z kamuflażem i naklejkami; test `OA_PR_TEST=quit` — 0 błędów; 5 misji kontrolnie 5/5.
Etap 75: kamuflaże (`playerskin`) i naklejki (`playersticker1..3`) samolotu gracza z user.ini, projekcja naklejek
jak CcProjector (`docs/SKINS.md`); przejście 20 misji (`work/pomiary/etap75/reg`): 19/20 (AxisMission7 — jeep),
0 błędów, 0 wycieków; testy — 0 błędów.
Etap 74: dane BSP dla 9 światów pojedynku (`tools/export_world_collision.gd` z `levels_user`), PKIL/PDEA
w profilu, opis pilota z rangą jak w Dogfighter.exe; 5 misji bez archiwum (BSP z JSON) i 11 poziomów pojedynku
bez błędów; testy (w tym `tests/dogfight_roster_test.gd`) — 0 błędów.
Etap 73: pobranie znajdźek przez wszystkich graczy (boty pojedynku), komunikaty zestrzelenia 133–138, okno statusu
pojedynku z kodu; przejście 20 misji (`work/pomiary/etap73/reg`): 19/20 (AxisMission7 — jeep), 0 błędów, 0 wycieków;
testy — 0 błędów.
Etap 72: tryb Pojedynek z botami (`--dogfight=<poziom>`, okno w menu, `docs/DOGFIGHT.md`), SpawnPickup jak PuSpawn
(od razu i ponownie po `delay`); przejście 20 misji (`work/pomiary/etap72/reg`): 19/20 (AxisMission7 — jeep), 0 błędów,
0 wycieków; 11/11 poziomów pojedynku bez błędów; testy — 0 błędów.
Etap 71: namierzanie AfWeapon::Refresh (podtrzymanie celu, najbliższy, widoczność, przełączniki/rolety/podnośnik),
ślad wybuchu przy trafieniu aktora, szyk skrzydłowych i SetRank; przejście 20 misji (`work/pomiary/etap71/reg`):
19/20 (AxisMission7 — jeep), 0 błędów, 0 wycieków; testy — 0 błędów.
Etap 70: generator odłamków szyby (ConeBurst), IaFlammable jako przedmioty poziomu, kolor celownika, gwiazda
świateł (RenderLensStar z widocznością); przejście 20 misji (`work/pomiary/etap70/reg`): 19/20 (AxisMission7 —
jeep, odłożone), 0 błędów, 0 wycieków; testy weapons/flight_model/pickups — 0 błędów.
Etap 69: HUD z kodu (celowniki RenderCrosshair, wskazówka prędkości, kolor paliwa, kolory poziomu broni), rozbicie
IaBreakable (odłamki ze zderzeniami, dym, błysk trafienia), modele `dynamic/` z ccf2gltf 0.5.0; przejście 8 misji
(`work/pomiary/etap69/reg`): 8/8; testy weapons/flight_model/pickups — 0 błędów.
Etap 68: detal efektów z user.ini, IsInWater z kodu, krycie zmarszczek wody; przejście 6 misji
(`work/pomiary/etap68/reg`): 6/6.
Etap 67: ccf2gltf 0.5.0 zapisuje hierarchię CCF i dane INS3 w `extras`; modele baz przekonwertowane ponownie —
bazy jako kilku aktorów działają też bez archiwum gry. Przejście 4 misji z bazami (`work/pomiary/etap67/reg`): 4/4.
Etap 66 (poprawki niepewności): kolejność kątów CcSrtNode (Cc.dll) — znaki skrzynki i dźwigni; fala uderzeniowa
FxExplosionAnim (wybuch bazy) z zanikaniem przez CcObject::SetColor; pola zdarzenia 0xe3 i właściciel trafień bazy
potwierdzone w kodzie. Przejście 8 misji z bazami i obiektami interaktywnymi (`work/pomiary/etap66/reg`): 8/8, 0 błędów.
Etap 65: bazy jako kilku aktorów (OaMission.ccf_tree), tryb wybuchu świateł, obrotnica z dziećmi. `OA_IA="t:BASE"` niszczy
kolejnego aktora bazy. Przejście 20 misji (`work/pomiary/etap65/reg`): 19/20, 0 błędów; AxisMission10 w pierwszym
przebiegu zabrakło czasu gry (500 s — zniszczenie czterech aktorów bazy trwa dłużej), ponownie z QA=800: sukces po 322 s.
Etap 64: obiekty interaktywne IaBlind, IaHatch, IaMailbox, IaElevator, IaWindow (`scripts/interactives.gd`,
`docs/INTERACTIVES.md`) i FxSmoke zniszczonej bazy. `OA_IA="czas:Typ:część;…"` — strzały w części obiektów
i stan co 0.5 s (`tests/_ia.gd`), `OA_IATREE` — poddrzewa węzłów. Przejście 20 misji po Etapie 64
(`work/pomiary/etap64/reg`): 19/20, 0 błędów; AxisMission7 — jak wcześniej. `tests/weapons_test.tscn`: 0 błędów.
Wycieki pamięci (po Etapie 64): każde wyjście z programu idzie przez `OaDisplay.quit(tree, kod)` (`scripts/display.gd`;
także zamknięcie okna — `auto_accept_quit` wyłączone): zatrzymanie i odłączenie wszystkich AudioStreamPlayer
(`OaSound.shutdown`), wyczyszczenie statycznych strumieni, drzewo zatrzymane na 0.2 s czasu zegarowego (wątek dźwięku
zwalnia AudioStreamPlayback), potem `OaUi.release()` (węzeł OaMission spoza drzewa, tekstury, czcionki) i
`SceneTree.quit`. `campaign.gd` dodaje swój OaMission do drzewa. Sprawdzenie: `tests/_quit_test.gd`
(`-s`, `OA_QUIT_SCENE` — domyślnie menu) i przejście 20 misji (`work/pomiary/etap64b/reg`): 19/20, 0 błędów,
0 ostrzeżeń „ObjectDB instances were leaked”.
Etap 63: `OA_FIRE` dodatkowo po 8 s bomba atomowa; `OA_CNT=1` — liczba efektów wg rodzaju po 2 s
(`tests/_fx_count.gd`). Przejście 20 misji po Etapie 63 (`work/pomiary/etap63/reg`): 19/20, 0 błędów.
Etap 62: `OA_FIRE` dodatkowo wybuch podwodny i wybuch rakiety na podłodze (ślad). Przejście 20 misji po Etapie 62
(`work/pomiary/etap62/reg`): 19/20 sukces, 0 błędów; AxisMission7 — jak wcześniej.
Etap 61: `OA_TAIL=<ułamek>` — po 1 s zdrowie gracza = ułamek·maks. (ogony dymu/ognia, `tests/_tail.gd`); `OA_FIRE`
dodatkowo po 5.5 s odłamki rakiety i rozprysk wody. Przejście 20 misji po Etapie 61 (`work/pomiary/etap61/reg`):
18/20 w pierwszym przebiegu — AlliedMission8 zabrakło czasu gry (500 s; postęp eskorty czołgów zależy od losowości,
w Etapie 60 przeszła po 429 s), ponownie z QA=800: sukces po 281 s; AxisMission7 — jak wcześniej. 0 błędów skryptów.
Przejście 20 misji po dodaniu FxRicochet, NfParticle, FxMultiExplosion/FxExplosion z obrażeniami obszarowymi
(`work/pomiary/etap60/reg2`): 19/20 sukces, 0 błędów; AxisMission7 — jak wyżej.
Przejście wszystkich 20 misji po Etapie 59 (`work/pomiary/etap59/reg/par.sh`, 2 misje naraz, po zmianie flag
`PhLine` i z AI pojazdu zwykłego): 19/20 sukces, 0 błędów; AxisMission7 — bez wyniku (jeep doktora wywraca się
w holu górnym, `docs/GROUND_UNITS.md`).
Przejście wszystkich 20 misji po Etapie 58 (`work/pomiary/etap58/reg`): 20/20 sukces, 0 błędów.
Etap 57: `OA_WU_LOG=1` — stan jednostek pływających co 2 s (woda, głębokość, gaz, strzały, cele);
`OA_CAM_ACTOR=<nazwa>` (`OA_CAM_DIST`) — kamera z góry na wskazanego aktora do zrzutów.
Przejście wszystkich 20 misji po Etapie 57 (`work/pomiary/etap57/reg/par.sh`, 4 misje naraz): 20/20 sukces, 0 błędów.
Nie mierzą umiejętności pilota.

### Dziennik etapów od 211 (rosnąco; streszczenia brakujących wpisów z tabeli AUDYT)

Etap 211: współczynnik ciągu +0x568 (spadek po zderzeniach, odbudowa losowa) z kodu w OaAircraft. Regresja 20/20,
0 błędów, nowa baza czasów (`--seed=1`): AM3 134.15 (było 113.88), AM4 152.02 (146.15), AM5 165.88 (171.75),
AxM3 98.68 (89.35), AxM6 169.08 (173.08), AxM7 244.28 (262.42), AxM9 102.68 (113.88), AxM10 372.28 (421.08);
pozostałe bez zmian (`work/pomiary/etap211/reg/`).

Etap 212: skan celów AI z kodu (2 aktorów na postrzeganie, atak 10 s). Regresja 20/20, 0 błędów, nowa baza czasów
(`--seed=1`): AM3 146.15 (było 134.15), AM5 175.75 (165.88), AxM3 102.95 (98.68), AxM6 172.02 (169.08),
AxM7 245.62 (244.28), AxM8 310.95 (313.08), AxM10 427.22 (372.28); pozostałe bez zmian (`work/pomiary/etap212/reg/`).
Test: `OA_NO_JOY=1` wyłącza joystick (klient testowy na komputerze z joystickiem).

Etap 213 (z tabeli AUDYT): AI (R13): otarcia bota — pomiar portu i oryginału (prędkość, nurkowanie zgodne; obrażenia od otarć ok. 10× częściej, przeszkody wykrywane bliżej); wachlarz, ster wysokości, unik, sufit / podłoga zgodne z kodem; `OA_AI_THINK` po wszystkich sterach; zachowanie portu bez zmian (bez regresji)

Etap 214: samoloty AI bez obrażeń i spadku ciągu ze zderzeń ze światem (`+0x84` = 0, `player_owned`), znak steru w stanie
sieciowym. Regresja 20/20, 0 błędów, nowa baza czasów (`--seed=1`, `work/pomiary/etap214/reg/`): AM3 440.73 (było 275.70),
AM4 149.32 (153.52), AM5 320.02 (475.00), AM7 87.15 (88.28), AM8 316.48 (313.48), AM9 107.48 (196.05), AxM3 96.55 (118.92),
AxM4 51.75 (325.07), AxM5 196.32 (417.18), AxM6 173.08 (172.02), AxM7 448.02 (245.62), AxM8 315.12 (312.42),
AxM9 449.77 (123.12), AxM10 440.45 (428.58); pozostałe bez zmian. Liczba zniszczonych samolotów (216) i przejść „przez
ścianę” (13) bez zmian — czasy przejść testowych zależą od dróg AI.

Etap 215: AI myśli co 9 kroków pojazdu (0.108 s, AfAI::Refresh w kroku pojazdu) i wysyła stery jako liczby całkowite
(n/255, n·0.043). Regresja 20/20, 0 błędów, nowa baza czasów (`--seed=1`, `work/pomiary/etap215/reg/`): AM3 485.13,
AM4 140.78, AM5 193.62, AM6 193.35, AM7 85.35, AM8 311.73, AM9 111.48, AxM3 123.67, AxM4 136.62, AxM5 175.42, AxM6 165.08,
AxM7 482.08, AxM8 313.52, AxM9 448.98, AxM10 322.68; AM1, AM2, AM10, AxM1, AxM2 bez zmian. Zniszczone samoloty 204
(było 216), przejścia „przez ścianę” 12 (13).

Etap 216: skan celów jak w oryginale — lista od najnowszego aktora, kursor po uid, krok kończony przez aktora
w promieniu 8 j., szyk w kroku skanu, `AISetProperty(0)` pomija wrogie samoloty, atak 30 s (AIR_AI.md „Etap 216”).
Regresja 20/20 (`--seed=1`): AM3 305.47, AM5 185.88, AM7 80.85, AxM8 312.35, AxM9 450.80, AxM10 358.95 s; pozostałe
bez zmian (AM1 44.82, AM2 19.22, AM4 140.78, AM6 193.35, AM8 311.73, AM9 111.48, AM10 156.55, AxM1 48.28,
AxM2 100.55, AxM3 123.67, AxM4 136.62, AxM5 175.42, AxM6 165.08, AxM7 482.08); „przez ścianę” 11 (było 12).

Etap 217 (z tabeli AUDYT): AI (R13): AIControls z kodu (wartości `+0x3a4`, ogień = kontrolka 5); ogień Mustanga do stojącego klienta — 1 myślenie przy cos 0.971, 2 trafienia MGun; duże obrażenia = zderzenia z pojazdem właściciela (sprostowanie 216); atak 30.0 s / port 29.9 s; `oa_test_mcp` 0.4.9 (`pamiec_zrzut` poprawiony, po restarcie); zachowanie portu bez zmian (bez regresji)

Etap 218: bok celu AI z poziomego, znormowanego „prawo” (AirCraft 0x1000a379…) zamiast pełnego wektora 3D (AIR_AI.md
„Etap 218”). Regresja 20/20 (`--seed=1`): AM3 342.37, AM4 152.78, AM5 193.62, AM7 91.65, AM8 297.97, AM9 115.48,
AM10 162.15, AxM3 291.55, AxM5 175.47, AxM7 381.17, AxM8 313.02, AxM9 285.78, AxM10 370.88 s; bez zmian AM1 44.82,
AM2 19.22, AM6 193.35, AxM1 48.28, AxM2 100.55, AxM4 136.62, AxM6 165.08; „przez ścianę” 10 (było 11).

Etap 219: kolejka zadań AI w ms (zadanie ataku bieżące od następnego myślenia), zerowanie lotek i steru wysokości na
początku każdego myślenia, kolejność kroku pojazdu jak AfVehicle::ProcessEvent (Physics przed zderzeniami) (AIR_AI.md,
FLIGHT_MODEL.md „Etap 219”). Regresja 20/20 (`--seed=1`, `work/pomiary/etap219/reg/`, AxM8 / AxM10 w `reg2/` osobno —
przekroczenie czasu ściennego przy 4 misjach naraz): AM3 442.58, AM4 144.78, AM5 255.28, AM6 211.48, AM7 80.98,
AM8 297.37, AM9 107.48, AxM3 97.62, AxM4 50.68, AxM5 92.55, AxM6 169.08, AxM7 246.15, AxM8 314.42, AxM9 181.15,
AxM10 445.02 s; bez zmian AM1 44.82, AM2 19.22, AM10 162.15, AxM1 48.28, AxM2 100.55; „przez ścianę” 6 (było 10).

Etap 220: ziarno ciągu MSVCRT rand() w `OaAircraft` z zegara albo z `--seed` (FLIGHT_MODEL.md „Etap 220”); regresja
z `--seed=1` bez zmian (AM1 44.82, AM4 144.78, AM7 80.98, AxM4 50.68 — `work/pomiary/etap220/reg/`), baza Etapu 219 obowiązuje.

Etap 221 (z tabeli AUDYT): audyt 2: przegląd oznaczeń portu (skrypty, C++, dokumenty) i OPEN_QUESTIONS — 12 punktów OQ zamkniętych jako nieaktualne, 6 nieaktualnych komentarzy / wpisów poprawionych, inwentarz odświeżony, nowe pozycje R62–R88; kod portu bez zmian działania (bez regresji)

Etap 222: stronicowanie odprawy i opisu misji z kodu (odnośniki next_page / prev_page, OUT2 / TXT2, kafle paper2_*;
GUI_AFENGINE.md „Etap 222”); kamery z AfEngine — camera0…2 i camera_rear z wartości domyślnych silnika, polecenia
camera / togglecamera / camera_rear (FLIGHT_MODEL.md). Zmiany tylko w menu i widoku — symulacja bez zmian, bez regresji.

Etap 223: pasek postępu w trakcie wczytywania misji z etapami NfMission (`OaLoading`), wiersze klawiszy okna Opcje
z kodu (dwa klawisze, czekanie, Zastosuj = controls_reset), suwak poziomy z Input GadHorizDragbar, oś przepustnicy
z kodu (GUI_AFENGINE.md „Etap 223”). Regresja 4 misji (`--seed=1`) identyczna z bazą Etapu 220.

Etap 224: licznik spoczynku pojazdów naziemnych i pływających na krok (R69), flagi wody / bariery samolotu z odcinka
bloku A w każdym kroku (R70, `OaAircraft.water_y`), przechył klatki wanny w osiach rodzica (R71), ślady AfImpactMark
po FxExplosion i wybuchach podwodnych (R73 / R74); R75 zostaje (OQ 71), R76 sprawdzone. Regresja 20/20 (`--seed=1`,
QA=500), err=0 — nowa baza: AM1 44.82, AM2 19.22, AM3 471.38, AM4 144.78, AM5 183.48, AM6 211.48, AM7 80.98,
AM8 301.88, AM9 107.48, AM10 162.15, AxM1 48.28, AxM2 96.55, AxM3 97.62, AxM4 50.68, AxM5 122.27, AxM6 169.08,
AxM7 250.95, AxM8 314.42, AxM9 181.15, AxM10 435.05 (AxM8 i AxM10 wcześniej bez wyniku w limicie). Różnice zaczynają
się od zdarzeń samolotów AI (przejścia przez ścianę, zestrzelenia), nie od zmiany kryteriów [pomiar].

Etap 225: pliki naklejek w grze sieciowej z kodu (R82: 0x20000005 / 0x30000008 / 0x20000006 / 0x30000009 /
0x20000007 / 0x20000008, pobieranie przez 0x20000003 przy 0x38), aktor wybuchu 0x89 przy zniszczeniu i DELUID po 5 s
(R83), jeden ciąg MSVCRT rand() dla losowań rozgrywki (R81, `OaRand`). Regresja 20/20 (`--seed=1`, QA=500), err=0 —
nowa baza (inny ciąg losowy): AM1 44.82, AM2 19.22, AM3 292.23, AM4 148.58, AM5 259.70, AM6 209.35, AM7 87.42,
AM8 308.47, AM9 107.48, AM10 146.15, AxM1 48.28, AxM2 84.28, AxM3 97.62, AxM4 50.68, AxM5 97.22, AxM6 174.15,
AxM7 246.15, AxM8 313.62, AxM9 276.43, AxM10 321.18. Testy sieci: `net_udp_test`, `net_event_test` 0 błędów,
port↔port bez zmian, naklejki trzema instancjami (NETWORK.md „Etap 225”).

Etap 226: `Packlist.ini` czytany jak w grze (R84, PackageSet), edycja pól jak GadTextEdit (R64, `OaUi.gad_text_edit`),
wyjście z napisów tylko Esc / spacja (R68), impuls wybuchu dla obiektów interaktywnych ustalony z kodu (R72 — port bez
zmian), przegląd oznaczeń `[do sprawdzenia]` (R88: 12 zamkniętych). Regresja 4 misji identyczna z bazą Etapu 225;
testy menu: piloci 23/23, Opcje 17/17, pokój malowania i edytor domu 0 błędów.

Etap 227: licznik Esc menu w grze z kodu ImStandard::Input (0x405760 — menu znika przy puszczeniu drugiego Esc; LPM:
wciśnięcie zaznacza, puszczenie wykonuje) (R64), okno GuiMessage z postępem przy pierwszym otwarciu ustawień gracza
w pojedynku (`OaGuiMessage`, R68). Test `OA_KEYS` pauzy (3 przypadki), test ustawień gracza 0 błędów, pojedynek
z oknem (xvfb, zrzut `work/pomiary/etap227/guimessage.png`) i bez okna (headless) bez błędów; regresja 4 misji
identyczna z bazą Etapu 225.

Etap 228: AfAIrouter z kodu (BuildPaths z pamięcią, kolejność węzłów i portali, koszt podwórek 4, EnableLink /
DisableLink tylko dla pary; R80), kolejność osi podglądu GuiMultiplayer z kodu Cc (OQ 50), OQ 8 / 12 zamknięte (R85).
Regresja 20/20 z sukcesem; nowa baza: AlliedMission10 176.55, AxisMission10 371.82 (reszta bez zmian) — routing
z / do podwórka przez pokoje niesąsiednie nie istnieje w oryginale (lot wprost). Diagnostyka `OA_RT_CMP=1`.

Etap 229: R86 — OQ 21 (stan przyjęty), OQ 22 (import na czystej kopii 2 × kod 0), OQ 23 (`tests/orbit_camera_test.gd`
11/11); R87 — diagnostyka `OA_R87=1` (`work/pomiary/etap229/r87.sh`): z archiwum działała tylko kula promienia dla
IaBreakable / IaFlammable — teraz ciało z wielokątów (`_ia_actor_body`) jak w kodzie. Regresja 20/20 z sukcesem; nowa
baza (czas ostatniego wpisu dziennika): AM3 310.98, AM5 404.22, AM8 305.03, AxM3 144.57, AxM4 464.72, AxM5 92.55,
AxM9 245.33, AxM10 357.72, reszta bez zmian; WYNIK zmieniony tylko w AxM5 i AxM10.

Etap 230: R78 — warstwa mapy światła na siatkach rysowanych pokoju z kolorem materiału color2 i trybem +0x3c (kod
AddAffectingLights 0x10021150), aktorzy w pokoju światła, rdzeń `OaAircraft.light_polys_tris`; poprawka
`_level_room_of` (pokój instancji `extras.room` siatek). Regresja 20/20 z sukcesem, WYNIK i czasy jak w Etapie 229.

Etap 231: R78 — uproszczenia mapy światła z Etapu 230 zastąpione kodem (kula obiektu z promienia siatki, +0x154, portale
+0x112, odrzucanie tylnych ścian, widoczność co klatkę). Regresja 20/20 identyczna z Etapem 230.

Etap 232: R77 — kolejność warstw z kodu CcCamera::Render (warstwy tekstury −3, mapy światła −2, rzutniki pokoju −1,
przezroczyste i sprite'y 0, naklejki na wielokątach z mieszaniem +1); usunięty priorytet 2 przezroczystych materiałów
pojazdów. Regresja 4 misji identyczna.

Etap 233: R79 — wariant GTI `flap*` zgodny z grą w Wine (lista formatów gtDirect3D z pamięci: argb8888); bez zmian w kodzie.

Etap 234: R88 — 5 oznaczeń `[do sprawdzenia]` zamkniętych (nieaktualne w NETWORK, znak x kamery), zostaje 8 (Wine); bez zmian działania.

Etap 235: narzędzie `oa_test_mcp` 0.5.0 (przeciągnięcie myszą — test R64 po restarcie aplikacji Claude); bez zmian w porcie.

Etap 236: R64 — przycisk okna wykonuje się po puszczeniu LPM poza nim (pomiar w Wine), strzałki suwaka poziomego po kliknięciu; testy menu bez błędów.

Etap 237: OQ 62 — porównanie ognia w kominku z grą w Wine; drugie światła efektów bez mapy światła (kod AfFX); regresja 4 misji identyczna.

Etap 238 (z tabeli AUDYT): światła ogonów: dwa CcLight ogona ognia (AfFX 0x1000d497 / DD 0x1000dda9) zależą od bajtów typu +0x58/+0x59, które zeruje tylko konstruktor bazowy 0x1000cc50 i nic ich nie ustawia [kod]; w działającej grze oba typy ogonów ognia mają 0 [pomiar Wine] — martwy kod, port bez świateł ogonów zgodny

Etap 239 (z tabeli AUDYT): R83 / R88: bajt `[+0x4]+0x4` = NfUIDHeap::IsLocalHeap (konstruktor 0x1005cf60, 0x10002470); sterta gracza lokalna tylko na jego maszynie (Connect `push 1`, EVENT_PLAYER_CREATE `push 0`) — obrażenia ze zderzeń kukły liczy maszyna właściciela, nie serwer [kod]; port: kukła sieciowa bez obrażeń ze zderzeń; test sieci port↔port bez zmian (10 zestrzeleń), misje kampanii bez zmian

Etap 240 (z tabeli AUDYT): R88: klasa 0x1000001 pojazdu = sterowanie, odbierana, nigdy nie wysyłana [kod]; przy okazji zdarzenia trybu pojedynku 0x1000001 / 0x1000002 — nowa runda po końcu gry (Reset + Start misji, ResetStats, muzyka) [kod] → R89 (nowe); bez zmian w porcie

Etap 241 (z tabeli AUDYT): R89 ✅: nowa runda gry sieciowej z kodu Dogfight.mode (serwer: 0x1000001, pojazdy i wyniki od nowa, 0x1000002; klient: ResetStats, cd_play 7…11, time_scale 1); 0xf PLAYER_ACTIVATE po INIT_REQ jak klient oryginału [pomiar]; bez ponownego skryptu misji [uproszczenie]; test port↔port: dwie rundy po 10 zestrzeleń; misje kampanii bez zmian

Etap 242 (z tabeli AUDYT): w Wine (część 4): nowa runda z klientem oryginału na serwerze portu [pomiar]: 0xf po wczytaniu, przy nowej rundzie FreeUIDs (DELUID efektu od razu), INIT_REQ ×2 i 0xf, wyniki 0 / 0, druga runda działa; sprostowanie Etapu 240 (0x1000001 → FreeUIDs, nie GetSnapshot); port jako klient i serwer odtwarza tę sekwencję; test port↔port dwie rundy

Etap 243 (z tabeli AUDYT): w Wine (część 5): liczniki NfPlayer klienta oryginału na serwerze portu z pamięci — gracz serwera 0 / 1, klient 0 / 0 wobec serwera 1 / 1 i 0 / 1: ofiara nie dostaje 0x1e / 0x23 (reguła Etapu 202), klient sam wyniku nie liczy [pomiar + kod]; bez zmian w porcie; `port_zakoncz sieroty` przed uruchomieniem

Etap 244 (z tabeli AUDYT): w Wine (część 6): znacznik trzymanego obiektu edytora — parametry CcProjector z pamięci gry (łóżko z baldachimem, df_1) = port (tryb, kolor, osie, głębokość 30; środek / półwymiar z o 0.027 j. — bryła szablonu AABB w porcie); GRAV (0, 0, 0) niesprawdzone (panel nie reagował); bez zmian w porcie

Etap 245 (z tabeli AUDYT): w Wine (część 7, zgoda na zapis naklejki): R82 — plik naklejki klient oryginału → serwer portu (0x30000008, zapis 16402 B) i klient portu → serwer oryginału (plik w kopii, md5 jak wzór) [pomiar]; zmienna testowa `OA_NET_TEST_STICKER`

Etap 246 (z tabeli AUDYT): w Wine (część 8, wszystkie 4): R61 ✅ (serwer oryginału: 0 i 13 trafień, port 0–12), GRAV (0, 0, 0) ✅ z kodu (NaN odrzuca wielokąty — znacznik niewidoczny), meble za portalem ✅ (łóżko w kuchni widoczne z jadalni), R83 ✅ (nazwy $uniqueN z SetUniqueName, dekodowanie nazw 0x73, IaBreakable w sieci, bronie kukieł z oryginałem); regresja 4 misji identyczna, test sieci 0 błędów

Etap 247 (z tabeli AUDYT): R75 ✅: rzutnik cienia pokoju według warunku CcWorld::FreezeAll (bez aktorów i obiektów z danymi Ia) [kod]; diagnostyka `OA_R75` — 5 misji bez różnic (AM7 `IaSpraycan1` usunięty z malowania); regresja 4 misji identyczna

Etap 248 (z tabeli AUDYT): audyt 3 (przegląd końcowy): liczniki oznaczeń, 0 otwartych [do sprawdzenia], nieaktualne komentarze w 4 skryptach poprawione (regresja identyczna), OPEN_QUESTIONS przejrzane — 5 zamkniętych bez znacznika, reszta → R90–R98

Etap 249 (z tabeli AUDYT): R90, R92 (formaty i renderer, część 1): R90 ✅ znak roll `.level` z kodu (CcAxisRot::Set, macierz Cc 0x1000eae1 — wzór portu potwierdzony); R92 ✅ brak testu alfy, tryb głębi 3 dla wielokątów z mieszaniem, adresowanie WRAP z przycinaniem warstw [kod] i brak powtórzeń cienia przy zmniejszonym rzutniku [pomiar Wine]; zmiany tylko w komentarzach i dokumentach (bez regresji)

Etap 250 (z tabeli AUDYT): R91, R93, R94 (formaty i renderer, część 2): R91 ✅ siatki spoza poddrzewa nie są tworzone (SetParent, MakeInstance) [kod]; R93 ✅ 0x4101 = dynamiczne BSP obiektu, mgła bez skutku w Direct3D, MODL / IAOB rozpoznane [kod]; R94 ✅ PaintProjection: naklejki tylko na stronie zwróconej do rzutnika, ślady przez portale [kod] — port poprawiony (skins.gd, effects.gd, projector.gd, test 16/16); R99 (nowe) reflektor z kodu; regresja 4 misji identyczna

Etap 251 (z tabeli AUDYT): R99 ✅ reflektor (w Wine): pomiar AfCannon i macierzy węzłów w AlliedMission7, flaga pokoju +0x4c = światło włączone; reflektor przeniesiony z kodu; przy okazji siatki wież i luf jednostek naziemnych przepięte pod węzły działa (wcześniej nie obracały się), obrót spoczynkowy węzłów jak AfCannon, położenie działa z węzła; regresja 20/20 — nowe czasy AM4 152.78, AM8 314.30, AxM8 314.32

Etap 252 (z tabeli AUDYT): dopełnienie R99: wieże okrętów (water_unit.gd) jak AfCannon — siatki pod węzłami działa, obrót spoczynkowy zastąpiony, położenie działa z węzła; pochylenie startowe wszystkich dział = środek Restrict (czołg −0.314, plot. −0.707, stanowisko i okręty −π/4) [kod]; regresja 20/20 — nowe czasy AM4, AM7, AM8, AxM2, AxM8, AxM9, AxM10

Etap 253 (audyt R96): przyciski myszy w locie jak w grze — wiązania `bind mbuttonN "…"` (N = 0…9, numer przycisku
DirectInput: 0 lewy, 1 prawy, 2 środkowy; dawne `mouseN` portu czytane dla zgodności), „+polecenie” trzymane, inne
wykonywane przy wciśnięciu; domyślna czułość kursora menu 100 (jak w grze, kursor systemowy bez przyspieszenia gry);
zrzut TGA z opisem 0x20 (wiersze od góry) jak GtTga::Save. Test `tests/controls_mouse_test.gd` (13/13).

Etap 254 (audyt R95): `msgwin` (F2) w kampanii nic nie robi (w grze tylko okno wiadomości w grze sieciowej — R100);
`status` (Tab) — tekst celów zamiast okna ImInfo [uproszczenie, R100]; zdjęcie odprawy zmienia klik w odnośnik.

Etap 255 (R100): `status` (Tab) otwiera okno „Mission info” jak w grze (zakładki Cele / Historia / Mapy, Tab —
następna zakładka, Esc / Enter / Zamknij — powrót do gry; gra zatrzymana) — `scripts/gui_info.gd`.

Etap 256 (R102): pauza jak w grze — czas zwalnia przez ≈ 0.45 s (po wznowieniu rusza przez ≈ 0.9 s), kamera krąży
wokół samolotu i patrzy na niego; klawisze w pauzie nie sterują samolotem.

Etap 257 (wnioski): 73 z 79 wniosków w kodzie rozstrzygniętych; poprawki: rykoszet nieprzezroczysty (glb na nowo),
stożek odłamków, start pojedynku bez AddStartPos, dźwięki wyboru misji, klapa edytora +π/2, wanna, zamki drzwi, IAOB i lista
poziomów edytora, Enter w MmNewPilot, Denied w UDP, prowadzący klucza do rozbicia wraku, AFS sync z limitem (AUDYT, Etap 257).

Etap 258 (wnioski dokończone): 0 wniosków w kodzie i dokumentach; poprawki: oświetlenie podglądu ustawień gracza (CcLight
w wierzchołkach), kolejność kamuflaży / naklejek, zakładka i obrót podglądu w edytorze, krycie cząstek 1 − w², fala przy
rozbiciu samolotu, rozprysk przy wejściu / wyjściu z wody; nowe R103 (śmierć pojazdów naziemnych). Regresja 4 misji identyczna.

Etap 259 (R103 ✅ śmierć pojazdów, kod + pomiar Wine): sterowiec AuGrafZeppelin i lotniskowiec WuEnterprise giną
własną sekwencją (wybuchy w węzłach `expl%d`, po 15 / 25 s plan destroyed z obrotem i opadaniem, koniec po 30 / 40 s)
— zmierzone w Wine i przeniesione; zwykłe pojazdy — FxExplosionAnim R = 2 z falą bez obrażeń; samolot przy zestrzeleniu
— wybuch R = 2 i pęd := 0; zdrowie typu 500 / 500 / 160; dźwięk rozbicia wraku; ccf2gltf 0.7.4 `--root destroyed`.
Nowe R104. weapons_test 0 błędów; regresja 4 misji — sukces, czasy zmienione zgodnie z kodem.

Etap 260 (R104 ✅): zestrzelony samolot przechodzi Destroy (punktacja, znajdźka, wynik pojedynku, TriggerKilled /
TriggerSquadKilled) dopiero przy rozbiciu wraku albo trafieniu wraku (wybuch R = 1.4); wrak przed Destroy liczy się w
eskadrze. Legenda AUDYT: dopisany ⚪ (pytanie otwarte), R97 → 🟡. Regresja 4 misji identyczna z Etapem 259.

Etap 261 (R100 ✅): okno „Multiplayer message” (ImMpMessage) pod `msgwin` w grze sieciowej i polecenie `message`
(wiadomość „<pilot> : tekst” do wszystkich graczy, bufor 64 / 128 / 256 B) z kodu, zrzut zgodny z Wine; HUD ukryty przy
oknie. Poprawiony test UDP (Denied). Regresja 4 misji identyczna.

Etap 262 (prośba użytkownika): wersja przenośna dla Linuksa — `Linux/OpenAirfix-x86_64.AppImage` (`Linux/zbuduj.sh`,
`Linux/README.md`): wszystkie dane obok pliku w `OpenAirfix-dane/`; konwersja launchera uzupełniona o brakujące dane
(domy edytora, tła, efekty, kamuflaże, import, kolizje). Misje z tej konwersji jak w regresji.
