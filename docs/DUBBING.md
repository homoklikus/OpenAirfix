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
