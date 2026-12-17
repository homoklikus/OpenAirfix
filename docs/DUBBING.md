# Dubbing w OpenAirfix

Oryginalna gra **nie ma głosów**: komunikaty misji są tekstem na ekranie bez dźwięku (`Message_short.wav` nie jest używany — SOUND.md, Etap 96),
a odprawy — tekstem na ekranie odprawy. Dubbing to nowa warstwa silnika OpenAirfix, oparta na danych z oryginału.

## Skąd są kwestie

| Źródło | Klucz kwestii | Liczba |
|---|---|---|
| `Message( id, "tekst EN", czas )` w skryptach misji AFS (52 skrypty, 428 wywołań) | `msg:<id>` (id z `<Język>.loc`) | 230 |
| Odprawy `*.brf` — tytuł, tekst (strony scalone), zarys, cele główne, cele dodatkowe | `brief:<misja>:<sekcja>` | 100 |

- Wywołania `Message("tekst", czas)` bez id występują tylko w zakomentowanych blokach `/* */`, więc każda aktywna kwestia
  ma tłumaczenie we wszystkich 5 językach gry.
- Postać wynika z tekstu: `Trapped yankee: -Hello!?…` → postać „Trapped yankee”, kwestia „Hello!?…”.
- Znalezione postacie: Wingman, Doctor, Trapped yankee, Black Widow, Base, German fireman, Sukiyaki Matamotu, „…fried”
  (Manfried, Ottfried…), Bomber(s), Tank i inne (21 ról). Pozostałe komunikaty to `radio` (187), odprawy to `narrator` (100).

## Dane

`tools/dialogue2json` (także 11. zadanie konwersji w launcherze) tworzy:

- `godot/converted/texts/dialogue.json` — dla silnika. Na każdą kwestię:
  - `key`, `kind` (`message`/`briefing`), `loc_id`, `mission`, `speaker`;
  - `text` (pełny tekst w 5 językach), `voice_text` (do wypowiedzenia, bez prefiksu postaci);
  - `duration` (czas wyświetlania ze skryptu), `occurrences` (skrypt i wiersz);
  - `speech_estimate_s` (szacunek długości nagrania), `audio` (nagrany plik albo `null`).
- `work/dubbing/scenariusz_dubbingu_<kod>.csv` — scenariusz dla aktorów (UTF-8 z BOM, separator `;`), w kolejności misji:
  `lp; misja; klucz; rodzaj; postać; tekst; tekst_en; limit_s; szacunek_s; plik; nagrane`.

## Nagrania

- Układ: `godot/voice/<kod języka>/<plik>.ogg` (dozwolone też `.opus`, `.wav`). Plik = klucz z „:” zamienionym na „_”:
  `msg:1303` → `voice/pl/msg_1303.ogg`, `brief:allied1:text` → `voice/pl/brief_allied1_text.ogg`.
- Zalecenie: Ogg Vorbis, 48 kHz, mono, głośność ok. −16 LUFS, cisza na początku i końcu ≤ 0,2 s.
- Nagrania **czyste**: efekt radia nakłada silnik (patrz niżej), więc ta sama kwestia działa np. w filmiku.
- Komunikat powinien zmieścić się w `limit_s` (czas wyświetlania z oryginału). Wg szacunku wszystkie kwestie
  mieszczą się we wszystkich językach; dłuższe nagranie wydłuża czas wyświetlania (reguła niżej).
- Po nagraniu: ponowne `dialogue2json --voice-dir godot/voice` uzupełnia `audio` i statystykę `recorded`.

## Działanie w silniku (do implementacji po stronie Godota)

- **Wybór języków niezależny:** język tekstu (napisy, interfejs) i język dubbingu (paczka głosowa) ustawia się osobno
  w launcherze (`voice_language`, `subtitles` w `~/.config/openairfix/launcher.json`).
  Brak paczki albo brak danego nagrania → zachowanie oryginału (sam napis, bez dźwięku).
- **Komunikat:** `Message(id, …, czas)` → kwestia `msg:<id>`.
  - Czas wyświetlania = max(`czas`, długość nagrania + 0,5 s).
  - Napis w formie „Postać: tekst”; zawsze widoczny, gdy brak nagrania, inaczej wg ustawienia „Napisy”.
- **Kanał radiowy:** jedna kwestia naraz, kolejka FIFO. Komunikaty systemowe 1000–1007 (cele wykonane, sukces, porażka,
  ostrzeżenia o terytorium wroga) przerywają bieżącą kwestię.
- **Efekty:** role radiowe (`radio`, piloci, baza) przez szynę z filtrem pasmowym ok. 300–3400 Hz i lekkim przesterem;
  `narrator` bez efektu. Wyciszanie muzyki i efektów o ok. 8 dB w czasie kwestii.
- **Odprawa:** ekran odprawy odtwarza `brief:<misja>:text` (jedno nagranie dla wszystkich stron). Pozostałe sekcje
  (zarys, cele) — na żądanie (przycisk przy sekcji).

## Otwarte

- Prawa: teksty kwestii pochodzą z oryginału, więc paczki głosowe są utworami zależnymi. Na razie traktujemy je jak
  skonwertowane zasoby: lokalnie, poza repozytorium, do czasu wyjaśnienia.
- Obsada ról, reżyseria, ewentualny głos syntetyczny do prototypowania — do decyzji.

## Etap 314 — pierwsza paczka: „Słuszna sprawa” (allied1), PL, wersja próbna 2 (2026-12-17)
- Źródło: `Referencje/OpenAirfix_Misja1_PL_v2/` (lokalnie) — 39 kwestii (5 odprawy, 21 meldunków 1100–1112 i 1000–1007,
  13 wspólnych 120–132), głos syntetyczny; 39 czystych OGG + 34 warianty `radio/` z gotowym filtrem. Zainstalowane
  instalatorem paczki (`instaluj.py` — sumy SHA256, `git apply` w katalogu tymczasowym, kopia w
  `work/kopia_dubbing_*`); kopie skryptów sprzed zmiany także w `tools/e314pre/`.
- Silnik: `godot/scripts/dubbing.gd` (węzeł `oa_dub` w misji i na ekranie Kampania): `voice_language` / `subtitles`
  z `launcher.json` (albo `OA_VOICE`, `OA_SUBTITLES`), kolejka kanału radiowego, przerwanie przez 1000–1007, 120, 121,
  152, 153, wyciszanie Music/SFX o 8 dB, pauza głosu w menu. Odprawa: automatyczny odczyt treści, V — start/stop,
  1–4 — tytuł, zarys, cele główne, poboczne. `OA_LIVE_RADIO=1` — filtr silnika zamiast wariantów `radio/`.
- Poprawka po teście na PC: przy kilku komunikatach naraz napisy czekały w kolejce na głos (do ~8 s spóźnienia
  w przejściu testowym), a komunikat systemowy (np. 1000) czyścił kolejkę razem z napisami — część tekstów misji nie
  pojawiała się wcale. Teraz kwestia czekająca > 4 s (zegar stoi w pauzie) i kwestie przerwane pokazują sam napis.
- Rozpowszechnianie: `godot/voice/` poza repozytorium (`.gitignore` w katalogu + wykluczenie w `tools/github/pakiet.sh`);
  w lokalnym AppImage kopiowany do szablonu i projektu roboczego (`Linux/zbuduj.sh`, `Linux/AppRun`).
- Test: AlliedMission1 (przejście, `OA_VOICE=pl`) — wszystkie meldunki rozpoznane, 0 błędów; pełna odprawa (`OA_CAMP_FULL=1`,
  `OA_CAMP_SHOT=plik.png`) — odczyt `brief_allied1_text`, przyciski „[1] Tytuł”, „[2] Zarys”, „[3]/[4] Odsłuch”, „Stop”.
  Regresja misji bez zmian (bez paczki głosowej zachowanie jak dotąd).
