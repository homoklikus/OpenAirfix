# Dorobek społeczności

Stan na 2026-11-20. Ocena przydatności: ★★★ kluczowe · ★★ pomocne · ★ marginalne.

## 1. cc-tools (RonnyReverse) ★★★

- **Źródło:** https://github.com/RonnyReverse/cc-tools (commit `e34efcd`, ostatnia zmiana 2025-05-17, 15 commitów)
- **Licencja:** **CC0 1.0** (domena publiczna) — kod i specyfikacje można bez ograniczeń wykorzystać w OpenAirfix. ✅ sprawdzone w pliku `LICENSE`.
- **Zakres:** specyfikacje Kaitai Struct (`.ksy`) + skrypty Python dla silnika UDS „CC”:
  `UpPackage` (.up), `GtImage` (.gti), `CcLoadedScene` (.ccf — „głównie kształt danych bez znaczenia”),
  `CcAnim` (.cca), `AfChunkContainer` (.object/.level/.world/.brf/.roster/path.dat), oraz formaty
  Mulle Meck 3 (ten sam silnik). Skrypty: `extract.py`, `convert.py` (GTI→PNG), `chunks.py` (→JSON),
  `extract_mesh.py` (CCF→OBJ, tylko pozycje i trójkąty, bez UV/materiałów).
- **Nieobsługiwane:** chunki `MODL`, `IAOB` (.level), `PDAT` (path.dat), `GRAV` (.object).
- **Weryfikacja na naszej instalacji (potwierdzone):**
  - parser przechodzi bez wyjątku: 285/285 `.ccf`, 2148/2148 `.gti`, 215 `.object`, 31 `.level`, 29 `.world`, 44 `.brf`;
  - algorytm dekompresji `.up` identyczny z niezależnie ustalonym przez nas (`tools/prototypes/udsp.py`);
  - brak wywołań sieciowych/systemowych w kodzie (przejrzane).
  - Uwaga: „parsuje się” ≠ „poprawna semantyka”. Znaczenie wielu pól `.ccf` jest nieznane.
- Autor zaznacza, że `Cc.dll` z Airfix Dogfighter jest mniej zoptymalizowany i lepszy do RE niż z Mulle Meck.
- Kopia robocza: `work/third_party/cc-tools/` (zależność: `kaitaistruct==0.9`, MIT).
- **Etap 1:** specyfikacje `.ksy` przeniesione do `tools/cc_formats/` (pochodzenie i dwie poprawki dla C++:
  `PROVENANCE.md`), parsery C++ wygenerowane kompilatorem Kaitai 0.11. Kod `convert.py` z cc-tools
  poprawnie rozróżniał kolejność kanałów `rgb888` (R,G,B) i `argb8888` (B,G,R,A). Nasz wniosek z Etapu 0
  (BGR dla obu) był błędny i został poprawiony (`FILE_FORMATS.md`).

## 2. „Airfix DogFighter Programming Manual” ★★

- **Źródło:** https://airfixdogfighter.x10host.com/Programming%20Manual/ (copyright 2011–2022, autor anonimowy; podziękowania dla „Rayvtirx”)
- **Stan:** online, ale **niekompletny** — strona CCF to „under construction”; samouczek zaczyna się od wstępu.
  Zawiera opis zasady bloków `NAME LENGTH VALUE`, strony o plikach Level/Briefing/World/Object/Roster,
  stronę o UpExtract i „Game Structure”.
- **Licencja:** nie podano — traktujemy jako źródło wiedzy, nie kopiujemy treści.
- **Przydatność:** opisy znaczeń pól plików poziomów/odpraw (z perspektywy moddera) — warto przejrzeć przy implementacji czytników `.level`/`.brf`. Nie przejrzano jeszcze wszystkich podstron.

## 3. Strona „Editing the game” (airfixdogfighter.ddns.net) ★

- **Źródło:** http://airfixdogfighter.ddns.net/editing.php
- Opis tworzenia map multiplayer w edytorze domu + skrypt AFS (punkty ścieżek AI przez kod „EXTRA”, limit 16 punktów startu).
- Wspomina **UpExtract** (autor: Jaystonian) — program DOS do rozpakowania `.up`. Binarka bez źródeł, licencja nieznana → **nie używamy** (mamy własny i cc-tools).

## 4. ModDB / fandom ★

- https://www.moddb.com/games/airfix-dogfighter — dodatki społeczności: głównie naklejki (decale), dźwięki, poprawki GUI. Brak narzędzi technicznych.
- https://airfixdogfighter.fandom.com — wiki rozgrywki (jednostki, zestawy) — przydatne jako referencja zachowań, nie formatów.
- Wzmianka o grupie na Facebooku (niezweryfikowana, niedostępna bez logowania).

## 5. Inne

- **MobyGames:** silnik pierwotnie powstał dla nieukończonej gry „Enforce” (informacja społeczności, niezweryfikowana).
- **The Collection Chamber:** instalator z dgVoodoo; wspomina ścieżkę dźwiękową MP3 (zrip CD-Audio) — potwierdza, że muzyka to ścieżki CD.
- Brak znalezionych: oficjalnego SDK, eksportera glTF, edytora misji poza wbudowanym House Editorem, dokumentacji API skryptów AFS, projektów reimplementacji.

## Wnioski

- Formaty kontenerów i tekstur są w pełni rozpracowane (przez społeczność i niezależnie przez nas).
- `.ccf` ma działający parser strukturalny (CC0) — to fundament konwertera do glTF, ale semantykę trzeba dopracować samemu.
- Nikt publicznie nie opisał: listy funkcji AFS, fizyki lotu, parametrów broni (wszystko w DLL-ach).
