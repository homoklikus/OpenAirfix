# Punktacja misji i statystyki pilota

Pierwsza wersja: Etap 50 (2026-11-24); późniejsze zmiany — AUDYT (R17, R38, R45). Źródła: `AfEngine.dll` (`NfPlayer::ProcessEvent`, śmierć pojazdu i bazy),
`Dogfighter.exe` (ekran wyniku). Oznaczenia: **[kod]**, **[pomiar]**, **[przybliżenie]** jak w innych dokumentach.
Prototyp: `godot/scripts/mission_game.gd`, „punktacja (Etap 50)”.

## Statystyki gracza — `NfPlayer::ProcessEvent` (0x100584b0) **[kod]**

| Zdarzenie | Pole | Znaczenie |
|---|---|---|
| 0x1e | `+0x38` ++ | frag (tylko gra wieloosobowa) |
| 0x1f | `+0x3c` ++ | zestrzelony samolot (`ackills`) |
| 0x20 | `+0x40` ++ | zniszczona jednostka naziemna (`gukills`) |
| 0x21 | `+0x44` ++ | zniszczona jednostka wodna (`wukills`) |
| 0x22 | `+0x48` ++ | inny aktor (nie liczy się do wyniku) |
| 0x23 | `+0x50` ++ | śmierć (wieloosobowa) |
| 0x24 | `+0x54` ++ | rozbicie / śmierć gracza (`crashes`) |
| 0x25 | `+0x4c` ++ | zabity sojusznik (`friendlykills`) |
| 0x26 / 0x27 | `+0x5c` / `+0x58` += v | gwiazdki / krzyże (`PuStar`, `PuCross`: 0.1 albo 1.0) |
| 0x28 / 0x29 | `+0x60` / `+0x64` ++ | klej / farba |
| 0x2a / 0x2b | `+0x68` / `+0x6c` ++ | plany i schematy / modele |

Kto dostaje zdarzenie przy śmierci pojazdu (AfVehicle 0x10020992…0x10020b8e, gra jednoosobowa):
- zabójca-gracz różny od gracza ofiary: ta sama drużyna → 0x25 i komunikat 121 (Etap 49); inaczej samolot
  (vtable +0xe4 / +0xe8) → 0x1f, pojazd naziemny (+0xec) → 0x20, wodny (+0xf0) → 0x21, reszta → 0x22;
- gracz-ofiara (z dowolnej przyczyny, także własną bombą) → 0x24.
- Baza (0x10001f96…): ta sama drużyna → 0x25 i komunikat 120, inaczej 0x20.

## Ekran wyniku (`Dogfighter.exe` 0x4060d1…0x406318) **[kod]**

Wiersz = liczba × wartość; wiersze z liczbą 0 nie są pokazywane **[pomiar]**.

| Ikona | Liczba | Wartość |
|---|---|---|
| `ackills` | `+0x3c` | 150 |
| `gukills` | `+0x40` | 50 |
| `wukills` | `+0x44` | 200 |
| `friendlykills` | `+0x4c` | −200 |
| `armor` | zdrowie / maks. · 100 (obcięte) — tylko gdy gracz ma pojazd | 5 |
| `fuel` | paliwo / maks. · 100 — j.w. | 5 |
| `tech_star` | `+0x5c` · 10 | 25 |
| `tech_cross` | `+0x58` · 10 | 25 |
| `paintglue` | `+0x60` + `+0x64` | 250 |
| `schematics` | `+0x68` | 500 |
| `modelkits` | `+0x6c` | 500 |
| `crashes` | `+0x54` | −1000 |

„Wynik misji” = suma wierszy; „Całkowity wynik” = suma po misjach zapisana w profilu pilota
(`User/Rosters/<pilot>.roster`, bloki `NAME`, `PICT`, `MEDA`, `ALMI`, `DEAT`, `THRD`, `GUKI`, `SCOR` — int32) **[pomiar]**.

## Pomiar (Etap 50) **[pomiar]**

| Scena | Oryginał | Prototyp |
|---|---|---|
| własna bomba zabija gracza (Etap 49), „Misja przegrana” | `crashes` 1 × −1000; wynik −1000 | to samo (`OA_SELFBOMB=2 OA_NOBOOST=1 --autopilot=selfbomb`) |
| wrogi Tiger zniszczony karabinem w bazie, skrypt kończy misję sukcesem | `gukills` 1 × 50, `armor` 100 × 5, `fuel` 100 × 5; wynik **1050** | ten sam wzór |

Kopia skryptu: `work/pomiary/etap50/gen_wynik.py`. Zrzut ekranu wyniku: `work/pomiary/etap50/po_akcji_20261124_222043.png`.

## Prototyp

`_score_kill(uid, killer)` w `_kill` liczy zdarzenia jak wyżej, liczniki znajdziek z Etapu 46 (`star`, `cross`,
`glue`, `paint`, `plans`, `kit`). `mission_score()` buduje wiersze i sumę; `_show_result` pokazuje je pod napisem
wyniku i loguje („punkty: …”). Przejście AlliedMission1 (`--autopilot=walkthrough`) daje 3175 pkt — liczba zabić
wynika ze skrótów testu, nie z gry.

## Osiągnięcia: medale, nowa broń, nowy samolot (Etap 51) **[kod]**

- Skrypty kończą misję poleceniami konsoli: `give_medal medal_Nx` (20 medali + `medal_rookie`), `set newweapon true`
  (misje 2 i 6), `set newaircraft true`, `set threadend N` (misje 10).
- Ekran wyniku (`Dogfighter.exe` 0x406336…0x40664e), tylko po sukcesie: „Osiągnięcia:” (tekst 533) i dla zmiennych
  konsoli `newmedal` / `newweapon` / `newaircraft` równych „true” — ikona `Graphics\frontend\missionsuccess\<zmienna>`
  i tekst 534 „Nowy medal.” / 535 „Nowa broń.” / 536 „Nowy samolot.”.
- Opis medalu: `Game\Missions\Medals\<medal>.txt` w katalogu języka (polski — tablica znaków gry jak w `.loc`).
- Prototyp: obsługa `give_medal` i `set`, `achievements()`; AlliedMission1 kończy się „Nowy medal., Nowy samolot.”
  (medal_1b „Pierwszy Medal Wprowadzenia”).

## Profil pilota — `User\Rosters\<pilot>.roster` **[pomiar + kod]**

Nagłówek `[u32 0][u32 długość]`, potem bloki `[4 znaki][u32 długość][dane]`: `NAME`, `PICT`, `MEDA` (napis z `\0`
+ i32 1, jeden blok na medal), `ALMI`/`AXMI`, `THRD`, `ACKI`, `GUKI`, `WUKI`, `FOOK`, `FRIK`, `DEAT`, `PKIL`, `PDEA`,
`SCOR` (i32).

Aktualizacja po każdej misji:
- `NfPlayer::RegisterStats` (AfEngine 0x10058220): `ACKI`/`GUKI`/`WUKI` += zestrzelenia, `FOOK` += „inne” (pole
  `+0x48`), `FRIK` += **`+0x48`** gdy zabito sojusznika — sprawdzane jest pole `+0x4c`, dodawane `+0x48` (błąd
  oryginału, odtworzony), `DEAT` += rozbicia. `PKIL`/`PDEA` — fragi i śmierci gry wieloosobowej (zdarzenia 0x1e/0x23).
- `Dogfighter.exe` 0x40665a: `SCOR` += wynik misji (także po porażce).
- 0x405be3…0x405cd9, tylko po sukcesie: `THRD` = 1 dla kampanii aliantów (zmienna `mission_thread` = „allied”),
  `ALMI`/`AXMI` = max(poprzednia, numer misji).

`PKIL`/`PDEA` zapisuje NfPlayer::ProcessEvent od razu przy zdarzeniu 0x1e / 0x23 gracza lokalnego (DOGFIGHT.md);
prototyp — `dogfight._roster_add`.

### Opis pilota w „Liście pilotów” (Dogfighter.exe 0x40f384…0x40fd22) **[kod, Etap 74]**

Tekst `sprintf` wzoru 0x442784 (kody `¤N` = bajt 0xa4 + znak — zmiana koloru; Cc.dll pomija je przy liczeniu
szerokości, 0x1003f096; paleta nieodczytana):

```
¤3Pseudonim(166): ¤5NAME
¤3Ranga(425): ¤4<ranga> ¤3(¤4SCOR¤3Punkty(426))

¤3Wygrane pojedynki(427): ¤4ACKI
¤3Zniszczone jednostki naziemne(428): ¤4GUKI
¤3Zatopione jednostki wodne(429): ¤4WUKI
¤3Porażki(430): ¤4DEAT

¤3Wygrane pojedynki w trybie wieloosobowym(431): ¤4PKIL
¤3Porażki w trybie wieloosobowym(432): ¤4PDEA
```

Pole opisu (160, 10) 270×130 (0x40f4ba).
Ranga: tablica par (tekst, próg) na stosie — teksty 434…455, progi −150000, −100000, −50000, −20000, −15000,
−10000, −5000, −1000, 1000, 2500, 5000, 10000, 20000, 40000, 65000, 105000, 135000, 200000, 270000, 350000,
425000, 550000; wynik = pierwsza para z `SCOR < próg`, za ostatnim progiem zostaje 455 „Skywalker”; 433 „Nieznane”
tylko gdy brak tekstu. Nowy pilot (SCOR 0) — 442 „Żółtodziób”. Prototyp: `frontend.pilot_info_lines`,
`rank_text_id` (test `tests/dogfight_roster_test.gd`); kolory ¤3/¤4/¤5, zawijanie i krok wiersza 13 px
— przyjęte [uproszczenie].

Prototyp: `godot/scripts/roster.gd`; zapis tylko z opcją `--pilot=<nazwa>` (`user://Rosters/<nazwa>.roster`), żeby
przebiegi testowe nie zmieniały profili. Nowy profil dostaje `medal_rookie` jak w oryginale.

## Odblokowanie misji i samolotów (Etap 52) **[kod]**

- Ekran kampanii (`Dogfighter.exe` 0x4013fc…0x4015b6): strona z `THRD` (1 = alianci), postęp p = `ALMI`/`AXMI`
  obcięty do 0…9; wybrana domyślnie misja p+1 (odprawa `%s%d.brf`), wybór możliwy tylko do indeksu p
  (0x401821: następna misja tylko gdy indeks < `+0x4c8` = min(p, 9); 0x401a45 — kliknięcie w liście tak samo).
  Dostępne są więc misje 1…p+1.
- Samoloty: lista `AIRS` odprawy danej misji (domyślny `SELA`) — każda kolejna odprawa dopisuje samolot
  (Hurricane → +Typhoon w misji 2 → +Dauntless w 4 → +Spitfire w 6 → +Black Widow w 8 → +Mustang w 10; po stronie
  Osi Fw190 → FiatG50 → Bf109 → Stuka → Me262 → Zero). „Nowy samolot.” / „Nowa broń.” na ekranie wyniku to tylko
  komunikat — zmienne konsoli `newaircraft`/`newweapon` nie są nigdzie indziej czytane w `Dogfighter.exe` (jedyne
  odwołania: 0x406582, 0x4065ca, 0x4064a7, 0x4064ef). Bronie zdobywa się znajdźkami w misjach.
- Prototyp: `scenes/campaign.tscn` + `scripts/campaign.gd` (Tab — strona, ↑/↓ — misja, ←/→ — samolot, Enter —
  start z `--pilot`, Esc w misji — powrót). Argumenty przekazywane przez `Engine.set_meta("oa_args")`.

## Otwarte

1. ~~`threadend` (misje 10) — znaczenie~~ — wybór wersji napisów końcowych po kampanii: 1 alianci, 3 Oś
   (0x406c96, AUDYT R1, Etap 84). Misje 11 (`allied11.brf`, `axis11.brf` z Hellcatem / Kometem) — czy są grywalne,
   nieustalone.
2. ~~Ekran profilu pilota~~ — karta pilota MmPilotRoster z kodu (AUDYT R38, Etap 86; porównanie z Wine — Etap 164).
