# OpenAirfix

Otwarta, niezależna implementacja gry **Airfix Dogfighter** (UDS/Paradox, 2000) na silniku **Godot 4**,
w **C++20**.

Podejście jak w OpenMW: oryginalne zasoby gracza są konwertowane do współczesnych formatów
(glTF, PNG, WAV/OGG, JSON), a rozgrywka jest odtwarzana we własnym kodzie (GDExtension).
Najpierw wierne odtworzenie oryginału, potem rozszerzenia.

W repozytorium są dwie gry: **OpenAirfix Classic 1.0** (`classic/godot`, wierne odtworzenie oryginału, zamrożone)
i **OpenAirfix Rozszerzona** (`godot`, rozwijana — plan i dziennik w `docs/ROZSZERZONA.md`).

Licencja: **GNU AGPL 3.0** (`LICENSE`). Biblioteki zewnętrzne i czcionki — własne licencje (`third_party/README.md`).

## Zasady

- Do działania wymagana jest legalna kopia gry. Repozytorium **nie zawiera** żadnych zasobów gry
  ani danych z nich wyprowadzonych (patrz `.gitignore`).
- Oryginalna instalacja jest tylko czytana. Wyniki trafiają do `work/` lub `godot/converted/` (poza Gitem).
- Analiza binarna EXE/DLL tylko punktowo, gdy jest konieczna.
- Python nie jest wymagany do zbudowania ani uruchomienia rdzenia.
- Dokumentacja po polsku, aktualizowana na podstawie faktycznych odkryć.

## Struktura

| Ścieżka | Zawartość |
|---|---|
| `libs/oaformats/` | wspólna biblioteka C++ do odczytu formatów gry (`.up`, `.gti`, `.ccf`, chunki 4CC, `.level`) |
| `tools/cc_formats/` | specyfikacje Kaitai (`.ksy`, z cc-tools, CC0) + wygenerowane parsery C++; `PROVENANCE.md` |
| `tools/ccf2gltf/` | konwerter modeli CCF → GLB (pojedynczo i wsadowo) |
| `tools/gti2png/` | konwerter tekstur GTI → PNG (pojedynczo i wsadowo) |
| `tools/level2godot/` | rozstawienie obiektów poziomu `.level` → scena Godota `.tscn` + JSON |
| `tools/dialogue2json/` | kwestie do dubbingu (komunikaty misji z AFS, odprawy) → `dialogue.json` + scenariusze CSV — `docs/DUBBING.md` |
| `libs/oaafs/` | kompilator i maszyna wirtualna skryptów misji AFS (C++20) — `docs/AFS.md` |
| `tools/afsc/` | kompilacja, zrzut kodu i uruchamianie skryptów AFS z atrapą hosta |
| `tools/text2json/` | teksty gry (`.loc`, odprawy `.brf`) → JSON w UTF-8, wszystkie języki |
| `apps/launcher/` | launcher gry (SDL3 + Dear ImGui), niezależny od Godota — `docs/LAUNCHER.md` |
| `tools/oa_test_mcp/` | serwer MCP do testów oryginalnej gry w Wine (zrzuty, wejście) i porównań z renderem konwersji |
| `tools/research/` | jednorazowe skrypty badawcze do analizy EXE/DLL (Python) — `tools/research/README.md` |
| `tools/prototypes/` | prototypy referencyjne w Pythonie (`udsp.py`, `gti2png.py`) — zastąpione przez C++ |
| `godot/` | projekt Godot 4: przeglądarki modeli i poziomów, **prototyp misji** (`scenes/mission.tscn`, `scripts/`) + `extension/` (GDExtension C++: `OaMission`, `OaAircraft`) — `docs/PROTOTYPE.md` |
| `third_party/` | kaitai runtime, tinygltf — patrz `third_party/README.md` |
| `docs/` | dokumentacja techniczna |

## Szybki start

```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release && cmake --build build
build/tools/ccf2gltf/ccf2gltf --game "/ścieżka/Airfix Dogfighter" \
    --object 'Game\Objects\AirCrafts\AcSpitfire.object' -o godot/converted/AcSpitfire.glb
```

Prototyp misji: `godot --path godot res://scenes/mission.tscn` (budowanie i sterowanie: `docs/PROTOTYPE.md`).

Wersja przenośna dla Linuksa (AppImage, dane obok pliku): `Linux/zbuduj.sh` → `Linux/OpenAirfix-x86_64.AppImage`
— opis w `Linux/README.md`.

Przeglądarka: zbuduj GDExtension (`docs/CONVERSION_PLAN.md`, sekcja Budowanie) i otwórz `godot/`
w Godot 4.8 (od Etapu 308; wcześniej 4.7.2). Sceny `scenes/model_viewer.tscn` (samolot), `scenes/world_viewer.tscn` (dom) i `scenes/level_viewer.tscn` (misja z meblami, po uruchomieniu `level2godot`): przeciąganie myszą obraca kamerę, kółko przybliża.

## Stan

- Etap 0: rozpoznanie — zakończony.
- Etap 1: Spitfire CCF → GLB z teksturami, oglądany w Godot 4.7.2 — zakończony.
- Etap 2: wszystkie 14 samolotów (tryb wsadowy, układ aktora, raport zbiorczy) — zakończony.
- Etap 3: `gti2png` w C++ (zgodny z prototypem) + 201 mebli, przedmiotów i jednostek — zakończony.
- Etap 4: wszystkie 29 domów (pokoje, portale, wypalone oświetlenie) — zakończony.
- Etap 5: rozstawienie obiektów ze wszystkich 31 poziomów (`level2godot`, zweryfikowane obroty) — zakończony (`docs/CONVERSION_PLAN.md`).
- Etap 6: serwer MCP `oa_test_mcp` do testowania gry (`tools/oa_test_mcp/README.md`) — zbudowany i sprawdzony na atrapie; od Etapu 87 używany z grą w Wine (wcześniej czekał na rejestrację w kliencie MCP).
- Etap 7: launcher `apps/launcher` (SDL3 + Dear ImGui) według makiety — ekrany Graj, Ustawienia, Narzędzia z konwersją zasobów, logo z instalacji gracza (`docs/LAUNCHER.md`).
- Etap 8: teksty gry — `text2json`, polska tablica znaków gry rozszyfrowana (`docs/FILE_FORMATS.md`).
- Etap 9: dubbing — 330 kwestii, 21 postaci, scenariusze dla 5 języków, ustawienia głosu i napisów w launcherze (`docs/DUBBING.md`).
- Etap 10: analiza plików wykonywalnych (za zgodą, metodycznie) — inwentaryzacja klas, pełna tabela funkcji skryptów AFS (`docs/BINARIES.md`, `docs/AFS.md`).
- Etap 11: parametry samolotów z `AirCraft.type` (`docs/FLIGHT_MODEL.md`).
- Etap 12: model lotu — krok fizyki, siły, tłumienie (`docs/FLIGHT_MODEL.md`).
- Etap 13: broń i pociski — obrażenia, kadencja, balistyka (`docs/WEAPONS.md`).
- Etap 14: semantyka 74 funkcji wbudowanych AFS (`docs/AFS.md`).
- Etap 15: maszyna wirtualna AFS w oryginale — wątki, `action`/`sync`, harmonogram (`docs/AFS.md`).
- Etap 16: własny kompilator i VM AFS (`libs/oaafs`, `tools/afsc`) — 52/52 skrypty kompilują się, 20/20 misji wykonuje się (`docs/AFS.md`).

- Etap 17: obsługa zdarzeń po stronie aktorów i odpalanie wyzwalaczy (`docs/AFS.md`); pierwsza grywalna misja w Godocie — AlliedMission1 z naszą VM AFS, modelem lotu i karabinem (`docs/PROTOTYPE.md`).
- Etap 18: jednostki naziemne z `GroundUnit.type` — typy, fizyka jazdy, działo, celowniczy i AI czołgu; wdrożone w prototypie (`docs/GROUND_UNITS.md`).
- Etap 19: gra w launcherze (wybór misji, skrypty wprost z `Resource.up`) i pilot AI samolotów z `AirCraft.type` (`docs/AIR_AI.md`); poprawka kontrolek AI (procenty).
- Etap 20: graf pokoi AI (`AfAIrouter`) z portali CCF domu, czytanych wprost z `Resource.up` (`docs/AIR_AI.md`).
- Etapy 21–258 (skrót; szczegóły etap po etapie w `docs/PROTOTYPE.md`, różnice z oryginałem w `docs/AUDYT.md`):
  - cała kampania (20/20 misji) od menu gry: piloci, opcje, odprawy, ekran ładowania, wynik misji, napisy końcowe —
    okna i gadżety odtworzone z kodu AfEngine / Dogfighter.exe i porównane z grą w Wine;
  - model lotu, kolizje BSP, AI samolotów, jednostek naziemnych i okrętów, bronie, znajdźki, obiekty interaktywne,
    efekty AfFX, oświetlenie i cienie, dźwięk — z kodu, z pomiarami w działającej grze (`tools/oa_test_mcp`);
  - pojedynek z botami [projekt własny] i gra sieciowa zgodna z oryginałem w obie strony (UDP, bez IPX);
  - pokój malowania i edytor domu z kodu;
  - Etapy 257–258: wszystkie wnioski w kodzie i dokumentach rozstrzygnięte (kod, pomiar, rachunek albo jawne uproszczenie).
- Otwarte (AUDYT): R103 — śmierć pojazdów naziemnych (pomiar w Wine), R100 — okno ImMpMessage w grze sieciowej,
  R101 — podświetlenie odnośnika odprawy, R97 / R98 — drobne przybliżenia edytora domu i dźwięku; launcher nie tworzy
  jeszcze części danych (tła, kolizje, efekty — `docs/LAUNCHER.md`).

Osobno: audyt uruchomienia RTX Remix na Debianie 13 — `work/rtx-remix-audit/AUDYT_ETAP0.md` (poza Gitem).
