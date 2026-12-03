# Launcher OpenAirfix

Natywna aplikacja **C++20 + SDL3 + Dear ImGui** (`apps/launcher`), niezależna od Godota. Wygląd według makiety
„OpenAirfix Launcher” (claude.ai, Design: ekran główny, Ustawienia, Narzędzia).
Stan: **wersja 0.1.0** — działające ekrany, ustawienia, wykrywanie gry, uruchamianie, konwersja zasobów z ekranu Narzędzia.

## Zasady

- Bez chronionych znaków w repozytorium: logo Airfix i napis „Dogfighter” nie są częścią projektu; domyślnie
  znak OpenAirfix (ogólny roundel). Opcja **Logo z instalacji gry** (Ustawienia, domyślnie włączona) wycina logo
  w czasie działania z kafli menu głównego gracza (`Graphics\Frontend\MainMenu\mainmenu1-3.gti`, przez `oaformats`)
  kluczem barwnym na żółtej tapecie (cień → półprzezroczysta czerń). Gra nie ma osobnej grafiki logo z przezroczystością
  (sprawdzone: MainMenu, LoadingScreen, CreditScreen, HouseEditor). Bez gry — znak OpenAirfix. Ilustracje (grafika użytkownika z ChatGPT, z usuniętym logo) są **lokalne**:
  `work/launcher_art/hero.png`, `hangar.jpg`; bez nich panel pokazuje informację o brakującym pliku.
- Oryginalna gra nie jest modyfikowana: ustawienia z `user.ini`/`system.ini` są tylko odczytywane jako wartości początkowe,
  a zapis trafia do `~/.config/openairfix/launcher.json`.

## Ekrany

| Ekran | Działanie |
|---|---|
| Graj | ilustracja, wybór gry (**Classic 1.0** albo **Rozszerzona** — od Etapu 278; zapisywany od razu), **wybór** strzałkami: „Kampania (menu gry)” albo jedna z 20 misji z `Resource.up` gracza, dziennik projektu; ponowne kliknięcie **Graj** uruchamia wybraną grę |
| Ustawienia | katalog gry (pole + okno wyboru katalogu SDL) z wykrywaniem `Dogfighter.exe`, `Resource.up` i pakietów językowych; język (z wykrytych pakietów), gra (Classic 1.0 / Rozszerzona), grafika (rozdzielczość, tryb okna, vsync, cienie, lightmapy, smugi, gamma, odległość widzenia); Zapisz / Przywróć (z plików gry) |
| Narzędzia | **Konwertuj**: kolejka 11 zadań w osobnym wątku — `ccf2gltf` (4 kategorie modeli, domy misji i map dogfight), `gti2png` (tekstury → `work/textures`), `text2json` (teksty i odprawy), `dialogue2json` (kwestie i scenariusz dubbingu), `level2godot` (misje, zapisy edytora); postęp i stan każdej karty, dziennik wyjścia, **Przerwij**; po zakończeniu liczniki z `godot/converted`. Otwórz folder wyników, Sprawdź pliki |
| Dubbing (w Ustawieniach) | wybór paczki głosowej z `godot/voice/<kod>` (niezależnie od języka tekstu) albo „Bez głosu”; napisy włącz/wyłącz — `docs/DUBBING.md` |
| O projekcie | licencje bibliotek i czcionek, ścieżka konfiguracji |
| Mody, Edytor misji | zapowiedź |

Okno bez ramki systemowej: przeciąganie za baner, własne przyciski minimalizuj/maksymalizuj/zamknij.

## Budowanie i uruchamianie

```bash
cmake -S . -B build -G Ninja            # SDL3 z systemu albo -DSDL3_DIR=<prefiks>/lib/cmake/SDL3
cmake --build build --target openairfix-launcher
build/apps/launcher/openairfix-launcher
build/apps/launcher/openairfix-launcher --screen ustawienia --screenshot ekran.png   # zrzut (testy)
build/apps/launcher/openairfix-launcher --convert          # konwersja bez okna (te same zadania co przycisk Konwertuj)
build/apps/launcher/openairfix-launcher --list-missions    # misje kampanii z Resource.up
build/apps/launcher/openairfix-launcher --play AlliedMission2   # uruchomienie gry bez okna launchera
```

Gotowa binarka (statyczne SDL3 3.4.20 z X11, libstdc++ statycznie, glibc ≥ 2.34): `work/bin/openairfix-launcher`, obok konwertery
(`ccf2gltf`, `gti2png`, `level2godot`). Konwertery są szukane obok launchera, w drzewie budowania, w `build/tools/*` i `work/bin`.
Czcionki są szukane w `third_party/fonts` (w drzewie projektu) albo `share/openairfix/fonts` (po instalacji).

## Walidacja (Etap 7)

- Zrzuty z `--screenshot` (Xvfb, renderer programowy) dla 4 ekranów zgodne z makietą: `work/shots/e7/`.
- Interakcja (xdotool): przejście do Ustawień, Zapisz → plik konfiguracji; przełącznik silnika zapisany; Graj bez Wine →
  komunikat „Nie udało się: nie znaleziono Wine” w pasku stanu.
- Poprawki po drodze: Dear ImGui 1.92.8 zamienił kolejność argumentów `thickness`/`flags` w `AddRect`/`PathStroke`/`AddPolyline`;
  renderer programowy SDL gubi duże teksturowane trójkąty → obrazy rysowane jako siatka kafli.

- Konwersja (`--convert` i przycisk w oknie) do pustego projektu tymczasowego: 9/9 zadań, 0 błędów, < 90 s;
  29 domów i 20 scen poziomów identycznych bajt w bajt z dotychczasowymi, 215 modeli różni się wyłącznie
  napisem wersji generatora (`ccf2gltf 0.3.0` → `0.4.0`, 1 bajt); `gti2png`: 1986 PNG (język Polski).

## Uruchamianie gry (Etap 19)

**Graj** z silnikiem OpenAirfix (Etap 55): przy pozycji wyboru **„Kampania (menu gry)”** (domyślna, pusta wartość
`mission` w konfiguracji) uruchamia całą grę — menu główne, pilotów, kampanię (`docs/PROTOTYPE.md`):

```
godot --path <projekt>/godot [--fullscreen | --resolution WxH] res://scenes/frontend.tscn -- \
      --language=<język> --game=<katalog gry>
```

Pozostałe pozycje strzałek (20 misji z `Resource.up`) uruchamiają pojedynczą misję jak dotąd. Zmiana w
`apps/launcher` wymaga przebudowania launchera na hoście (w maszynie roboczej nie ma SDL3/cmake; sprawdzono tylko
kompilację `launcher_core.cpp`).

Pojedyncza misja (Etap 19):

```
godot --path <projekt>/godot [--fullscreen | --resolution WxH] res://scenes/mission.tscn -- \
      --mission=<misja> --language=<język> --game=<katalog gry>
```

- Skrypt misji jest czytany **wprost z `Resource.up` gracza** (`OaMission.set_game_dir`, `oaformats::PackageSet`).
  Rozpakowywanie nie jest potrzebne.
- Tryb okna i rozdzielczość pochodzą z Ustawień: pełny ekran → `--fullscreen`, inaczej `--resolution`.
- Przed startem launcher sprawdza:
  - projekt Godota;
  - GDExtension w `godot/bin` (inaczej komunikat „zbuduj: docs/PROTOTYPE.md”);
  - skonwertowane poziomy (inaczej „uruchom Konwertuj w Narzędziach”).
- Teksty komunikatów pochodzą z konwersji (`godot/converted/texts/loc_<język>.json`).
- Parametry samolotów są wbudowane w skrypt gry (z `typeCreate` AirCraft.type).
- Samolot gracza w pojedynczej misji: Spitfire (alianci) / Bf109 (oś); w kampanii — wybór z odprawy.
- Sprawdzone `--play` z atrapą Godota (poprawne argumenty) oraz uruchomienie gry z tymi argumentami:
  AlliedMission1 kończy się sukcesem w trybie testowym, AlliedMission3 i AxisMission4 startują z komunikatami.

## Dalej

1. Wayland natywnie (SDL3 z nagłówkami Wayland), ikona aplikacji, pakiet.
2. ~~Konwersja z ekranu Narzędzia (11 zadań) nie tworzy jeszcze części danych, których port używa (stwierdzone w przeglądzie
   dokumentów po Etapie 258): tła `converted/backdrops` (Etap 172), wersji domów dla edytora `converted/worlds_editor`
   (`ccf2gltf --file-colors`, Etap 175), obiektów efektów `converted/effects` (Ricochet / Shards, Etap 60 / 257), kolizji
   i portali `converted/collision/*.json` (`godot/tools/export_world_collision.gd`) ani kamuflaży (`tools/convert_skins.sh`).
   Bez nich port działa w trybach awaryjnych (AUDYT R11, R87) — do dodania jako kolejne zadania.~~ ✅ Etap 262 (niżej).
   Etap 259: dodane zadania „Modele: AuGrafZeppelin / WuEnterprise (zniszczony)” (`ccf2gltf --root destroyed`,
   R103) — w źródle (`launcher_core.cpp`, sprawdzone kompilacją `-fsyntax-only`); binarka do przebudowania.

## Wersja przenośna AppImage (Etap 262)

- `Linux/zbuduj.sh` buduje `Linux/OpenAirfix-x86_64.AppImage` (≈ 80 MB): launcher, konwertery, Godot 4.7.2, szablon
  projektu (skrypty, sceny, shadery, GDExtension) — bez zasobów gry. Opis i katalogi danych: `Linux/README.md`.
- AppRun: dane w `OpenAirfix-dane/` obok pliku AppImage (`XDG_CONFIG_HOME`, `XDG_DATA_HOME`, `XDG_CACHE_HOME`; Godot
  `user://` → `dane/godot/app_userdata/OpenAirfix`), projekt roboczy `projekt/` uzupełniany kodem z obrazu przy nowej
  wersji (znacznik `WERSJA`; zasoby gracza zostają). Launcher czyta `OA_PROJECT_DIR` (pierwszeństwo przed zapisanym
  katalogiem projektu) i `OA_GODOT` (Godot obrazu, gdy w ustawieniach nie ma działającej ścieżki).
- Konwersja (Narzędzia / `--convert`) dostała zadania, bez których port działał w trybach awaryjnych: modele
  zniszczone (Etap 259), domy dla edytora (`--file-colors`), tła (4 sceny), obiekty efektów (Abomb, Debris, Ricochet,
  Shards), kamuflaże samolotów (`tools/convert_skins.sh`), import zasobów Godota (`--headless --import` — zapisuje też
  `extension_list.cfg`, potrzebny skryptom z klasami GDExtension) i kolizje / portale światów
  (`tools/export_world_collision.gd`). Sprawdzone w czystym katalogu danych: 33 zadania, 0 błędów, < 170 s;
  AlliedMission1 i AxisMission5 z tej konwersji — wyniki jak w regresji projektu (44.82 / 106.68).
- Zrzuty launchera z obrazu (Xvfb): `work/pomiary/etap262/`.


### Etap 262b — poprawka wersji przenośnej

- [kod] Konwersja tworzyła tylko `converted/aircrafts/` (z tego katalogu korzystają poziomy z level2godot), a skrypty (mission_game, paintroom, gui_player_settings, skins) wczytują modele z `converted/aircraft/`. Projekt deweloperski miał oba katalogi, więc nikt tego nie zauważył; w wersji przenośnej samolotów nie było. Doszło zadanie „Modele: samoloty (dla skryptów)”.
- [kod] `worlds_editor` nie miał map dogfight (`df_*`). Doszło zadanie `Game\Worlds\Dogfights --file-colors` → `worlds_editor`.
- [pomiar] Dane użytkownika uzupełnione bez pełnej ponownej konwersji (dwa wsady ccf2gltf + `--import`). Render AM1 z danych przenośnych: samolot widoczny, w logu 0 błędów (`work/pomiary/etap262/portable_am1.png`).

### Etap 262c — samolot rusza sam, brak sterowania (zgłoszenie użytkownika)

- [kod] `Controls._joy_changed`: zmienne ostatnich wartości osi w Dogfighter.exe są globalne w `.data`, zerowane przy starcie (0x445948, 0x44594c; sprawdzone w pliku EXE). Pierwszy odczyt osi w spoczynku nie daje tam zdarzenia. Port wysyłał zdarzenie przy każdym pierwszym odczycie — przy podłączonym urządzeniu, które Godot uznaje za joystick, przepustnica v = 0 dawała 50% gazu od startu misji.
- Diagnostyka: `godot.log` wypisuje teraz urządzenia uznane za joystick („sterowanie: joystick …”).
- [pomiar] Wyjaśnione przez użytkownika: przepustnica HOTAS stała w środku zakresu („zero” w Everspace 2, który ma ciąg wsteczny). W Dogfighterze oś przepustnicy daje gaz bezwzględny 0…1 (środek = 50%), więc gaz po ruszeniu osią jest zachowaniem oryginału, a nie błędem portu. Poprawka `_joy_changed` zostaje, bo odpowiada kodowi (zerowane zmienne w `.data`).

### Etap 266 — aktualizacja projektu z obrazu

- [kod] `AppRun` po skopiowaniu kodu z szablonu uruchamia `godot --headless --import` — nowe klasy skryptów (`class_name`,
  np. `OaCheat`) trafiają do pamięci podręcznej Godota dopiero po imporcie; bez tego skrypty ich używające nie parsowały się.
- [kod] Kopiowanie zawartości katalogów (`cp -rf …/. …/`), nie katalogów — gdy `rm -rf` się nie uda, `cp -r` tworzył
  `scripts/scripts` i zostawiał stare pliki (wykryte w maszynie roboczej, gdzie usuwanie jest zablokowane; dane w
  `Linux/OpenAirfix-dane` naprawione, zagnieżdżone katalogi w `_to_delete/e266`).

## Etap 278 — dwie niezależne gry, bez Wine
- Launcher uruchamia jedną z dwóch niezależnych gier: **OpenAirfix Classic 1.0** (`<projekt>/classic/godot`, kod zamrożony
  w Etapie 277, nazwa projektu „OpenAirfix” — dotychczasowi piloci i zapisy) i **OpenAirfix Rozszerzona** (`<projekt>/godot`,
  rozwijana, nazwa „OpenAirfix Rozszerzona” — osobne `user://`). Wspólne są tylko zasoby skonwertowane z instalacji gracza
  (`classic/godot/converted` → dowiązanie do `godot/converted`).
- Uruchamianie oryginalnej gry przez Wine usunięte (ustawienia `wine`, `virtual_desktop`, `detect_wine`, gałąź w `launch`,
  sekcja „Oryginał w Wine”); dawna wartość `engine` („openairfix” / „oryginal”) jest czytana jako „classic”.
- Wiersz poleceń: `--play [misja] [--gra classic|rozszerzona]`.
- AppImage: szablon `szablon/godot` + `szablon/classic/godot`; AppRun kopiuje oba, tworzy dowiązanie zasobów i importuje
  oba projekty.
