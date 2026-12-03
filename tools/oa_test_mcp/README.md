# oa_test_mcp — serwer MCP do testowania oryginalnej gry

Serwer MCP (stdio, JSON-RPC 2.0) w C++20. Pozwala agentowi uruchomić **Airfix Dogfighter** w Wine,
robić zrzuty, klikać i naciskać klawisze, a następnie porównać obraz z konwersją OpenAirfix
renderowaną w Godocie z tą samą kamerą (w układzie współrzędnych gry).

Zasady:
- gra działa domyślnie na **kopii roboczej** `work/gra_kopia` (gra + prefiks Wine), więc oryginalna instalacja
  pozostaje nietknięta, a w kopii można zmieniać `system.ini` (rozdzielczość, język);
- testy czarnej skrzynki: obraz i wejście; od wersji 0.2.0 (Etap 150, za zgodą użytkownika) także odczyt i zapis pamięci
  DZIAŁAJĄCEGO procesu gry z kopii roboczej (`pamiec_*`, `/proc/<pid>/mem`) — do pomiarów wartości pól; pliki gry
  pozostają nietknięte, kod nie jest odszyfrowywany;
- wyniki (zrzuty, logi Wine, rendery, porównania) trafiają do `work/test_mcp/` (poza Gitem).

## Narzędzia

| Narzędzie | Działanie |
|---|---|
| `info` | konfiguracja, ścieżki, wykryte wine/xdotool/import/spectacle/Godot, zmienne sesji |
| `kopia_przygotuj` | tworzy/odświeża kopię roboczą; rozdzielczość i język w jej `system.ini` |
| `gra_uruchom` | `wine explorer /desktop=OpenAirfix,WxH Dogfighter.exe` (pulpit wirtualny), czeka na okno, zwraca zrzut; `tryb=lutris` = oryginał przez Lutris |
| `gra_stan` | proces, okno, okna awarii Wine, błędy z logu |
| `gra_zakoncz` | `wineserver -k` dla prefiksu kopii |
| `gra_zrzut` | zrzut okna (`import -window`, potem `spectacle`, odrzuca czarne obrazy) |
| `gra_zrzut_wewnetrzny` | klawisz Print → zrzut zapisany przez samą grę w `ScreenShots` |
| `gra_mysz` (0.5.0, Etap 235) | `przeciagnij=true` — przycisk wciśnięty przed ruchami względnymi i puszczony po nich (bez ruchów: samo wciśnięcie), `pusc=true` — samo puszczenie; do testu puszczenia przycisku gadżetu poza nim (R64). Binarka `work/bin/oa_test_mcp` (= `oa_test_mcp-0.5.0`) podmieniona przez rename — wczytana po restarcie aplikacji Claude. Budowa bez CMake: `TMPDIR=/tmp g++ -std=c++20 -O2 -isystem third_party/tinygltf tools/oa_test_mcp/main.cpp -static-libstdc++ -static-libgcc -o work/bin/oa_test_mcp-X` |
| `gra_klik` | klik w pikselach ostatniego zrzutu (`xdotool`); `tryb=wzgledny` dla Airfix Dogfighter: gra czyta mysz przez DirectInput i rysuje własny kursor, więc skok wskaźnika nie działa — kursor jest dociskany do rogu i przesuwany ruchami względnymi (`czulosc` = piksele X11 na piksel gry) |
| `gra_mysz` | dowolna sekwencja: skok do (x, y), ruchy względne `dx,dy …`, opcjonalny klik — kalibracja myszy gier z DirectInput |
| `gra_klawisze` / `gra_przytrzymaj` / `gra_pisz` | klawisze X11, przytrzymanie (sterowanie), tekst |
| `oa_render` | render poziomu (`level2godot`) lub domu w Godocie; kamera i cel w układzie gry |
| `obraz_porownaj` | zestawienie dwóch obrazów + średnia różnica |
| `pamiec_moduly` | pid procesu Dogfighter.exe, adresy bazowe modułów (AfEngine.dll, Cc.dll, *.type), test odczytu |
| `pamiec_czytaj` | odczyt: `adres` albo `sciezka` wskaźników [baza, +p1, …] (adres = u32[adres] + p); hex + słowa u32 / f32 |
| `pamiec_szukaj` | szukanie wzorca (bajty / u32 / f32) w obszarach zapisywalnych < 4 GB |
| `pamiec_zrzut` | (0.4.9, Etap 217: od 0.4.x indeks brał `["moduly"]` z wyniku `pamiec_moduly` opakowanego jako treść MCP — błąd json type_error.305; teraz `mem_modules_map`, wynik jako tekst; binarka `work/bin/oa_test_mcp-0.4.9`, podmiana przy restarcie aplikacji Claude) (0.3.7, Etap 179: poprawiony błąd indeksu JSON — w 0.3.6 plik .bin powstawał, indeks nie; 0.3.6, Etap 178) zrzut pamięci gry do pliku: `adres` + `dlugosc` (≤ 256 MB) albo wszystkie obszary zapisywalne < 4 GB; `work/test_mcp/pamiec/<nazwa>_<czas>.bin` i indeks `.json` (adres, rozmiar, przesunięcie w pliku, moduły) — do analizy skryptem |
| `pamiec_zapisz` | zapis do pamięci procesu (bajty albo f32), wymaga `potwierdz=true` |
| `lot_autopilot` | (0.3.5: `pola` — dodatkowe pola obiektu gracza w zapisie CSV, np. `"0x414"` (u32) albo `"0x2f4:f"` (f32); 0.3.4: `strzal_punkty` — strzał w trasie po zaliczeniu punktu; 0.3.3: antykolizja — `swiat` (geometria `godot/converted/collision/<świat>.json`), 9 promieni (przód, ±35° w bok, ±30° w pionie, góra, dół, boki), odbicie kursu i pochylenia od przeszkód, `pomin` dla otwartych drzwi; 0.3.2: tryb `walka` — pościg za najbliższym samolotem z wyprzedzeniem i strzał klawiszem P przy celu przed nosem; `wytrzymalosc`, zapis wszystkich samolotów `*_inne_*.csv`, `strzal` w harmonogramie, `min_y`; 0.3.0; 0.3.1: rozbieg tylko gazem do `v_start`, sprzężenie w przód lotek `ff_przechyl`, wyprowadzanie przy dużym przechyleniu) pętla co `okres_ms` przez `czas_s` ≤ 110: zapis stanu gracza do CSV (`work/test_mcp/logi/`), tryby `log`, `harmonogram` (stery od chwili t), `trasa` (punkty w układzie gry, regulator PD); stery przez pola AfVehicle `+0x444/+0x448/+0x44c` (AfEngine 0x1001e468…) |

Odczyt `/proc/<pid>/mem` wymaga, by proces gry był potomkiem serwera (uruchomienie przez `gra_uruchom`) przy Yama
`ptrace_scope` = 1; przy 2–3 odczyt nie zadziała (komunikat błędu `open … Permission denied`).

## Instalacja (komputer z grą)

Wymagane w systemie: `wine` (lub runner Lutrisa — wykrywany w `~/.local/share/lutris/runners/wine`),
`xdotool`, `import` (ImageMagick) lub `spectacle`; opcjonalnie `rsync` i Godot 4.

```bash
cmake -S . -B build -G Ninja && cmake --build build --target oa_test_mcp
cp tools/oa_test_mcp/config.example.json work/test_mcp/config.json   # opcjonalnie
```

Wpis w konfiguracji klienta MCP (np. `~/.config/Claude/claude_desktop_config.json`, sekcja `mcpServers`):

```json
"openairfix-test": {
  "command": "/ścieżka/OpenAirfix/work/bin/oa_test_mcp",
  "args": ["--project", "/ścieżka/OpenAirfix"]
}
```

Konfiguracja (`work/test_mcp/config.json`) jest czytana przy każdym wywołaniu narzędzia — zmiana nie wymaga restartu
klienta (od wersji z Etapu 21; nowa binarka wymaga jednorazowego restartu aplikacji Claude).

**Wine a prefiks gry.** Katalog gry jest prefiksem Wine **32-bitowym** (`#arch=win32` w `system.reg`). Wine w nowym
układzie WoW64 (np. `wine-staging-11.2` z Lutrisa) odmawia: „is a 32-bit installation, it cannot support 64-bit
applications”. Serwer wybiera więc automatycznie runner Lutrisa w starym układzie (z `bin/wine64`, np. `wine-ge-8-26`);
można też wskazać go polem `wine` w konfiguracji.

Serwer startujący bez `DISPLAY` przejmuje zmienne sesji graficznej (DISPLAY, WAYLAND_DISPLAY, XDG_RUNTIME_DIR…)
z procesu sesji użytkownika (kwin/plasmashell/gnome-shell/Xwayland).

## Walidacja (Etap 6)

W maszynie testowej bez Wine: Xvfb + atrapa okna X11 o nazwie okna gry. Sprawdzono protokół (initialize,
tools/list, tools/call, błędy), zrzut `import`, klik (pozycja i przycisk zgodne z logiem atrapy), sekwencje klawiszy,
przytrzymanie (kolejność keydown/keyup), odrzucenie punktu poza oknem, `kopia_przygotuj` (oryginał bez zmian),
`oa_render` (rozmiar 800×600 przez tymczasowy `override.cfg`) i `obraz_porownaj`. Uruchomienie samej gry
w Wine wymaga komputera użytkownika.

## Pierwsze uruchomienie na komputerze z grą (Etap 21)

- Wine: `wine-ge-8-26` z Lutrisa (prefiks gry 32-bitowy). Gra startuje, pokazuje okno ustawień
  (sterownik Direct3D, język Polski), potem ekran pilota i menu główne w 640×480.
- Klawiatura działa (Return na ekranie pilota = Logowanie). Klik `xdotool` w trybie absolutnym nie trafia:
  kursor gry nie podąża za wskaźnikiem (DirectInput) — stąd tryb względny.
- Zrzuty: `import`, okno gry 640×480.
- Tryb względny w pierwszej wersji nie przesunął kursora gry (wskaźnik X11 po dociśnięciu do rogu ekranu wychodził
  poza okno gry, a Wine bez przechwycenia myszy nie dostarcza wtedy ruchów). Do kalibracji służy `gra_mysz`.
- Liczby i flagi w argumentach są przyjmowane także jako napisy (klient potrafi je tak przysyłać).

### Nawigacja po menu (sprawdzone 2026-11-21)

- Okno ustawień przy starcie: klik `gra_klik` w OK (522, 456) — to zwykłe okno Windows, tryb absolutny działa.
- **Return** działa na ekranie pilota (Logowanie), na ekranie kampanii (OK) i na odprawie (start misji).
- Menu główne wymaga myszy. Zasady dla `gra_mysz`:
  - kursor gry podąża tylko za **ruchami względnymi**, skok wskaźnika jest ignorowany;
  - wskaźnik X11 musi zostać nad oknem gry, inaczej ruchy giną;
  - przełożenie zależy od wielkości kroku (przyspieszenie wskaźnika): krok 5 px ≈ 0.47 px gry, 10 px ≈ 1.0,
    17 px ≈ 1.6. Najpewniej przesuwać krokami 5 px i sprawdzać zrzutem;
  - po naciśnięciu klawisza kursor gry wraca do lewego górnego rogu;
  - klik bez ruchu tuż przed nim bywa pomijany; skuteczne było `ruchy="1,0"` z kliknięciem.
- Droga do AlliedMission1: OK → Return (pilot) → mysz na „Kampania” (ok. 215, 300 w 640×480), klik → Return → Return.

### Powtarzalna droga do AlliedMission1 (sprawdzone 2026-11-24, Etap 47, trzy razy z rzędu)

1. `gra_uruchom`, `gra_zrzut` (ustala skalę), `gra_klik` (522, 456) — okno ustawień.
2. `gra_klawisze` Return (pilot), odczekać 3 s.
3. `gra_mysz` z **x = 630, y = 470** (wskaźnik X11 wchodzi do okna w prawym dolnym rogu, więc ma zapas na ruchy),
   `ruchy`: 30 × `-20,-15` (kursor gry dociśnięty do lewego górnego rogu), potem 22 × `10,10` i 9 × `0,10`,
   `krok_ms` 15 → kursor gry na „Kampania” (podświetlona).
4. `gra_mysz` `ruchy` `1,0`, `przycisk` lewy → ekran kampanii. Kursor stoi na liście misji (Mission 5).
5. `gra_mysz` 3 × `-10,-10` i 3 × `0,-10`, potem `10,3` z klikiem → zaznaczona Mission 1.
6. Return (odprawa), Return (start). Ładowanie ok. 10 s.

Przyczyna wcześniejszych porażek: skok wskaźnika X11 w pobliże lewego górnego rogu okna nie zostawiał miejsca
na ruchy ujemne — wskaźnik wychodził z okna i ruchy przepadały, a kursor gry stał w miejscu.

### Uwaga o pomiarach skryptem (Etap 47)

Pętla `while` z `Log` i `wait(0.05)` dopisana w nowym miejscu (przed `wait(3.0)` w `Spawned`, z `CreatePickup`
w środku) psuła stan VM: kolejne liczby w logu były śmieciami (np. −4·10³⁷), pętla kończyła się po 4 obrotach,
a jedna wersja wywaliła grę (page fault). Działa tylko skrypt E38/E41 (`work/pomiary/etap41`). Pomiary bez pętli
(pojedyncze `CreatePickup` i zrzuty ekranu) są pewne.


### Kliknięcia w menu gry (Etap 166)

Kursor menu: zapis dwóch f32 pod `0x1c19c8` (NfMain `+0x6a0/+0x6a4` w tej kopii; sprawdź odczytem — w menu leży
tam bieżące położenie kursora). Po zmianie ekranu samo kliknięcie bez ruchu nie działa — gra uaktualnia wskazany
przycisk dopiero przy zdarzeniu ruchu. Działa: `pamiec_zapisz` (x, y) → `gra_mysz` z `ruchy: "1,0 -1,0"` bez kliku
(kursor wraca w to samo miejsce, przycisk się podświetla) → `gra_mysz` z kliknięciem bez ruchów. Gdy przycisk
podświetli się bez wykonania, drugie kliknięcie. Obiekt gracza dla `lot_autopilot`: wyszukiwanie wybiera pierwszy
samolot z `+0x460 = 0` — przy kilku takich podaj `adres` (gracz stoi na pasie, np. y ≈ 13.2 w AlliedMission2).

### Pozycja gracza w oryginale (sprawdzone 2026-11-21)

Do `user.ini` **kopii roboczej** dopisz:

```
log oatest
bind F9 "where"
bind F10 "missionrestart"
```

`log` zapisuje dziennik konsoli do pliku `oatest` w katalogu kopii. Każde F9 dopisuje linię
`You are in <pokój> (x,y,z) and your camera is in <pokój>.` Seria `gra_klawisze` z `F9` i `odstep_ms` daje
pomiar pozycji w równych odstępach (xdotool `--delay`). Inne polecenia konsoli z AfEngine: `god`, `give`,
`give_techlevel`, `ai`, `time_set`, `pause_toggle`, `spawn`, `kill`.

### Własny skrypt misji w kopii (sprawdzone 2026-11-21)

Plik luzem `work/gra_kopia/Game/Missions/AlliedMission1.afs` ma pierwszeństwo przed tym z `Resource.up`.
`Log("…")` w skrypcie trafia do dziennika konsoli (`log oatest`). Uwaga: napis + liczba daje w AFS **liczbę**
(`docs/AFS.md`), więc każdą wartość trzeba logować osobnym `Log("" + x)`. Po pomiarze **przenieś** pliki
z `Game/Missions` kopii (np. do `work/pomiary/`), bo zmieniają grę. Pomiar Fw190: `work/pomiary/etap25/`.

Pozycja aktora AI: siatka `TriggerStaticSphere(pos, pokój, "Nazwa", r)` w kopii skryptu i `Log` aktywnych kul
(`work/pomiary/etap28/`). Ponad ~200 wyzwalaczy w skrypcie wywala grę przy ładowaniu.

### `siec_serwer` (0.4.0, Etap 194)

Serwer UDP gry sieciowej w wątku tła — działa między wywołaniami, aż do `akcja: "stop"`. Warstwa UdpServer: Verified na
komunikaty pewne (reguły tylko na pierwszą kopię numeru), Pong na Ping, Ping co 1 s, ponawianie własnych komunikatów
pewnych co 1 s do Verified. Reguły `{nazwa, wzor, od, odpowiedzi, raz}`: `wzor` w hex (`??` = dowolny bajt) od
przesunięcia `od`; pierwsza pasująca reguła wysyła swoje `odpowiedzi` — szablony hex z `{NUM}` (kolejny numer pewny
połączenia), `{R:od:dł}` (bajty prośby), `{ID:od:dł}` (u32 — stały identyfikator dla tych bajtów, od `id_start`),
`{GRACZ}` / `{GRACZ8}` (numer gracza połączenia, od `gracz_start` = 2). `akcja: "stan"` zwraca nowe wpisy dziennika;
`reguly` i `wyslij` (`[{hex, do}]`) działają w każdym wywołaniu. Pełny dziennik: `work/test_mcp/siec/serwer_*.txt`.
Od 0.4.1: `reguly_plik` — reguły z pliku JSON (ścieżka względem projektu), szablon `{PLIK:ścieżka:od:dł}` — bajty pliku
(np. przesyłanie poziomu klientowi oryginału: 0x30000005 / 0x30000006 / 0x30000007; reguły z `raz` dopasowują się po
kolei, więc kolejne potwierdzenia 0x20000004 dostają kolejne kawałki).
Od 0.4.2: `ping` — `bezczynny` (domyślnie: Ping tylko do połączenia, które od 1 s nic nie dostało, od 300 ms nic nie
przysłało i nie ma niepotwierdzonych komunikatów pewnych), `zawsze` (co 1 s), `wylacz`. Ping tuż obok komunikatu pewnego
psuje odbiór klienta oryginału (zgubiony SETID, page fault 0x10057913). Test: `test_siec_serwer.py <binarka> <projekt>`.
Od 0.4.3: `po_jednym` (domyślnie true) — komunikaty pewne do połączenia po jednym, następny po Verified poprzedniego
(klient oryginału w Wine gubi rzuty komunikatów pewnych). Test `test_siec_serwer.py`: 7 sprawdzeń.
Od 0.4.4: `opoznienie_ms` (domyślnie 20) — odpowiedzi z reguł wysyłane z opóźnieniem (jak serwer gry w kolejnej klatce).

Od 0.4.5 (Etap 196): Ping (tryby `zawsze` i `bezczynny`) tylko do połączeń, które przysłały Connect 0x20000001 — nigdy do
adresu, który przysłał samo zapytanie 0x20000002 z listy serwerów. Ping do gniazda listy budził stary wątek odbioru klienta
oryginału (0x10056890 na tym samym obiekcie NfClient), który potem czytał gniazdo gry do wspólnego bufora — stąd zgubione
komunikaty pewne w Etapach 194–196. Test `test_siec_serwer.py`: 8 punktów (nowy: brak Ping do gniazda listy).


Od 0.4.6 (Etap 197): `port_uruchom` (argumenty portu po `--`, `--game` z konfiguracji; `headless`, `srodowisko` — tylko
zmienne `OA_*`; log `work/test_mcp/logi/port_*.log`) i `port_zakoncz` (`akcja` stop | stan, koniec logu) — port OpenAirfix
na komputerze z grą, np. serwer gry sieciowej (`["--dogfight=A_Clean_Fight", "--net-host"]`) dla klienta oryginału w Wine.

Od 0.4.7: wyniki `port_uruchom` / `port_zakoncz` jako tekst. Od 0.4.8 (Etap 198): procesy portu dostają znacznik
`--oa-port-mcp`; `port_zakoncz` z `akcja: "sieroty"` zatrzymuje wszystkie takie procesy (także po ponownym uruchomieniu
serwera MCP). Binarki narzędzia nie podmieniać w trakcie testu z portem — serwer MCP traci wtedy numer procesu.
