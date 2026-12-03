# Znajdźki (AfPickup, Pickups.type) i paliwo

Pierwsza wersja: Etap 46, przegląd Etap 47 (2026-11-24); późniejsze zmiany w AUDYT i dokumentach sieci (NETWORK.md). Źródła: `AfEngine.dll` (klasa `AfPickup`, `AfVehicle`), `Game/Types/Pickups.type`,
`Game/Types/AirCraft.type`. Oznaczenia jak w innych dokumentach: **[kod]** — odczytane z kodu pod podanym adresem,
**[wniosek]** — wynika z kodu pośrednio (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[przybliżenie]** — prototyp robi to inaczej niż oryginał.
Prototyp: `godot/scripts/mission_game.gd` (blok „znajdźki”), `OaAircraft::pickup_step` i paliwo w `OaAircraft::tick`.

## AfPickup — aktor znajdźki **[kod]**

| Element | Adres (AfEngine) | Ustalenie |
|---|---|---|
| Konstruktor | 0x10017b00 | przyspieszenie (0, −9.82, 0) z konstruktorów klas `Pickups.type`; promień pobrania `+0x88` = 0.8; okres aktualizacji `+0x28` = 50 ms |
| `Update` | 0x10017e70 | obrót 1 rad/s, kołysanie modelu `y + 0.1·sin(t)`; gdy aktywna (`+0x49`) — ruch (niżej) |
| `ProcessEvent` | 0x10018790 | 0x6d pozycja, 0x6e prędkość, 0x72 pokój, 0x87 spoczynek |
| `CreatePickup` (skrypt) | 0x1002f8ac | wysyła tylko 0x6d i 0x72, bez 0x87 — znajdźka ze skryptu jest aktywna i **spada** [kod + pomiar, Etap 47] |

### Ruch (0x10017f80…0x100182b6)

1. `PhLine` od pozycji do `pozycja + v·dt` w pokoju znajdźki (`+0x84`): obiekty statyczne i dynamiczne
   (`+0x34`/`+0x35` = 1), jednostronnie (`+0x37` = 0). Przy trafieniu koniec := `pozycja + (koniec − pozycja)·t`.
2. `CcPosition::SetPosAndTracePortals(koniec, 0.01)` (0x100180b8) — znajdźka zmienia pokój, gdy przetnie portal.
3. `PhSphere` o promieniu **0.3** (0x3e99999a) w nowym położeniu; `GetBspCollision` + `GetPolyList`. Dopóki
   `PhCollidedPolyList::GetCollisionAndBestFree(PhSphere)` (Cc 0x10036150) zwraca wielokąt:
   - korekta `−głębokość·oś` przez `CcConstraint::AttemptMove`, potem `AddPlane(−oś)`;
   - `v := RotateByVector(oś, π)·(−0.58, −0.64, −0.58)` (stałe 0x1007da90 = −0.58, 0x1007da8c = −0.64).
     Obrót o π wokół normalnej i zmiana znaku dają odbicie `v − 2(v·n)n` z tłumieniem 0.58 / 0.64 / 0.58;
   - `GetCollision(sphere, true)` — zostają tylko wielokąty wciąż nachodzące.
4. `SetPosAndTracePortals(środek kuli, 0.01)` (0x100182a7).
5. Całkowanie co 10 ms (liczba podkroków `1 + floor(dt·100)`, 0x10018346…0x100183dd): `v += g·h`,
   `v ×= (0.9984, 0.9988, 0.9984)`.
6. Spoczynek: był styk i `|v|² < 0.1` → `+0x49` = 0, zdarzenie 0x87.

Filtra materiałów nie ma — znajdźka leży także na wodzie (15) i barierze (8) **[kod: brak testu materiału w pętli]**.

### Kula a wielokąt — `PhCollidedPolyList::GetCollisionAndBestFree(PhSphere)` (Cc 0x10036150…0x10036d36) **[kod, Etap 47]**

- Wielokąt wchodzi, gdy `|d| ≤ r` (d — odległość środka od płaszczyzny).
- Rzut środka na płaszczyznę wewnątrz trójkąta (testy krawędzi 0x100365ca…0x100365fb): głębokość `r − |d|`,
  oś = `−normalna` wielokąta Cc (zwrot w głąb bryły) — także gdy środek leży za płaszczyzną.
- Poza trójkątem: najbliższy punkt krawędzi (0x1003672d…, 0x10036a91…) albo wierzchołka (0x10036b42…;
  `|v − c|² = |v − P|² + d²`) musi leżeć bliżej niż r. Głębokość `r − odległość`, oś = **punkt − środek bez
  normalizacji** (`CcCoord3d::operator−` 0x10010a50), więc ma długość `r − głębokość`.
- Wybór: największa głębokość (`+0x20`), oś `+0x28`, punkt styku `+0x74`.
- Skutki dla znajdźki: korekta `−oś·głębokość` przy krawędzi/wierzchołku jest `odległość` razy mniejsza niż przy
  ścianie (znajdźka „zsuwa się” z krawędzi kilka klatek); `AddPlane(−oś)` dostaje surowy wektor
  (`CcConstraint::AddPlane` 0x10025ed0 pomija płaszczyznę, gdy iloczyn z istniejącą > 0.999), a odbicie prędkości
  używa osi znormalizowanej (`CcCoord3d::RotateByVector` 0x1002b9c0 normalizuje).

**Prototyp:** `OaAircraft.pickup_step(pos, v, dt, pokój, 0.3)` robi kroki 1–4 na świecie BSP z Etapu 37
(te same `trace_line`, `trace_portals`, `collect_obb`, `attempt_move` co samolot) z kolizją kuli jak wyżej.
Podział na obszary (ściana / krawędź / wierzchołek) liczony najbliższym punktem trójkąta — ten sam wynik co testy
znaków w kodzie, inna kolejność działań. Bez świata BSP (scena testowa, poziom bez danych) — kula Godota (`cast_motion`).

Skutek widoczny w AlliedMission1: znajdźka z zestrzelonego Tiger3 spadała dawniej przez dziurę w siatce kolizji
Godota na parter (y 13.13 → 12.40), a jej pokój zostawał `upper_hall`, więc gracz (w BSP `entrance_hall`) nie
mógł jej podnieść. Z BSP spoczywa na podłodze piętra (y = 13.0 + 0.3).

### Pobranie (aktualizacja co 50 ms) **[kod]**

- Tylko główny aktor gracza, w tym samym pokoju co znajdźka, gdy `d² < 0.8²`.
- Wywołanie `OnPickedUp` (vtable+0x38). Gdy zwróci `true`: zdarzenie 0x3c (wyzwalacze `TriggerPickedup`)
  i usunięcie znajdźki. Bazowe `AfPickup::OnPickedUp` (0x10050a00) zwraca `true`.

### Zrzut przy zniszczeniu pojazdu (AfVehicle 0x10020db1…) **[kod]**

- Typ z `SetPickupType` skryptu.
- Gdy pusty albo zaczyna się spacją, a ginie aktor drużyny innej niż gracz: `rand() % 7` → 0 `PuRepairs`,
  1 `PuFuel`, inaczej `PuStar` (gracz w drużynie 1) albo `PuCross`.
- Znajdźka dostaje prędkość pojazdu (0x6e) i jego pokój (0x72).

## Klasy Pickups.type — `OnPickedUp` (vtable slot 14) **[kod]**

| Znajdźka | Adres | Działanie | Znika |
|---|---|---|---|
| bronie (`PuRocket`, `PuBomb`, `PuCannon`, …) | — | brak broni → 0x42 `AddWeapon` (nowa broń dostaje porcję: `SetAmmo` 0xdc z vtable+0x48); jest → 0xdd `AddAmmo` o porcję, obcięte do maksimum | tak |
| `PuAmmo` | 0x10001a60 | tylko posiadane bronie: Bomb 10, Cannon 13, MGun 250, Rocket 15, Tesla 25, Beam 25, ParaMine 10, Missile 5, ABomb 2 | tak |
| `PuCross`, `PuStar` (`…10`) | — | 0xdb +0.1 (wersje „10”: +1.0): poziom techniki każdej broni z maks. > 1 := min(+v, maks − 1) (AfVehicle 0x1001f4d4); liczniki gracza 0x27 (Cross) / 0x26 (Star) | tak |
| `PuFuel` | — | paliwo < max → zdarzenie 127 z `0.5·max` | tylko gdy bak niepełny |
| `PuGlue` | — | tekst 128 na 7 s; zdrowie `min(+0.1·max, max)` przez 0x84 `SetHealth`; licznik 0x28 | tak |
| `PuKit` | — | tekst 129; licznik 0x2b | tak |
| `PuPaint` | — | tekst 130; zdrowie +0.1·max; licznik 0x29 | tak |
| `PuPlans` / `PuSchem` | — | teksty 131 / 132; licznik 0x2a | tak |
| `PuRepairZone` | — | zdrowie +0.5·max, gdy niepełne | gdy leczy |
| `PuRepairs` | 0x100046f0 | stanowisko: co aktualizację (50 ms) zdarzenie 126 z `0.05·0.001·2 = 0.1`, gdy zdrowie **< 100**; zdarzenie 127 z `0.05·max` paliwa, gdy paliwo < max | nigdy |
| klucze (`PuKeyGreen` … `PuKeyYellow`) | — | tylko gdy gracz go nie ma (vtable+0xac); 0x54 z id: Green 0, Blue 1, Brown 2, Pink 3, White 4, Yellow 5 | gdy nowy |
| `PuSpawn` | 0x10004df0 | nic (bazowe); generator `SpawnPickup`: licznik +0xdc od 0 — znajdźka od razu, po zniknięciu znowu po `delay` s (Etap 72, `docs/DOGFIGHT.md`) | tak |

### Zdarzenia AfVehicle użyte przez znajdźki (`AfVehicle::ProcessEvent` 0x1001b6c0, tablica 0x1001fb4c) **[kod]**

| Zdarzenie | Adres | Działanie |
|---|---|---|
| 126 | 0x1001f18c | zdrowie `+0x98 += v` **bez obcięcia do maksimum**, potem rozgłoszenie 0x84 |
| 127 | 0x1001ed7f | paliwo `+0x400 += v`, najwyżej maksimum `+0x3f8` |
| 132 (0x84) | 0x1001f167 | zdrowie := v |
| 133 | 0x1001f175 | zdrowie := v i maksimum `+0x3f4` := v |

Skoro 126 nie obcina, a `PuRepairs` sprawdza dosłownie `< 100`, samolot o maksimum 75 (Hurricane) naprawia się
na stanowisku do 100. Prototyp robi to samo (walkthrough kończy z 79 pkt).

## Przedmioty tłukące się — IaBreakable i `HidePickup` **[kod, Etap 47]**

- Wazony, talerze, szklanki itd. to obiekty poziomu `Game\Objects\Dynamic\Ia*.object`. Klasę wyznaczają dane
  instancji węzła `thirdperson` w CCF: blok 0x4210 długości 0x184 zaczynający się od `INS3` i nazwy klasy
  (`IaBreakable` w 31 modelach, `IaFlammable` w 8; reszta bajtów to śmieci z pamięci edytora).
  W modelu są poddrzewa `normal` i `broken`.
- Klasa w AfEngine: typ 0x1000c7f0 (`IaBreakableType`), instancja 0x1000ca70, `ProcessEvent` 0x1000cd00.
  Zdrowie `+0x3f0` = 20, flaga zrzutu `+0x3e8` = 1, typ ukrytej znajdźki `+0x3ec` (`SetPickupType` 0x1000e040).
- Zdarzenie 125 (obrażenia, 0x1000d3cd): tylko serwer, nie rozbity; 0xb3 do wyzwalaczy (`TriggerHit`);
  zdrowie −= v (najwyżej do 0); przy 0 — rozbicie (0xbf, 0xbd) i zrzut (0x1000d507…0x1000d792):
  - typ `+0x3ec`, a gdy pusty: `rand() % 11` → 0–1 `PuRepairs`, 2 `PuFuel`, 3–4 `PuAmmo`,
    5–6 → **2 + rand()%4** sztuk gwiazdek, 7–10 → jedna gwiazdka (`PuStar` dla drużyny 1, inaczej `PuCross`);
  - każda znajdźka w położeniu modelu + (0, 1, 0), prędkość `(cos θ, 5, sin θ)` (układ gry),
    `θ = rand()%10000·0.0001·2π + i/n·2π`, pokój modelu.
- Nie da się ich namierzyć: slot 39 vtable to `AfInteractive::CanLockTarget` (0x10077af0) = false.
- `HidePickup(typ, pokój)` (0x1002f9cf…0x1002fc2b): tylko serwer; przegląda węzły `CcNull` pokoju
  (`CcRoom::GetNextNull`) z danymi `INS3iabreakable`, bierze aktora z dziecka `normal`; kandydaci to najwyżej 10
  przedmiotów bez ukrytej znajdźki; `rand() % n` wybiera jeden i wywołuje `SetPickupType(typ)` (vtable+0xc0).
  Błędy logowane: „No such room”, „No breakables in room”, „Not a breakable”, „'normal' node not found”.

Prototyp (`mission_game.gd`, „IaBreakable”): aktorzy rodzaju `breakable` (klasa z CCF przez `_ia_class`, pliki z
archiwum albo z `work/extracted` bez rozróżniania wielkości liter), obrażenia z pocisków i wybuchów, ukrycie
`normal` i wyłączenie ciał zderzeń po rozbiciu, zrzut jak wyżej, `HidePickup`. Kolejność węzłów w pokoju
(a więc wybór przy `HidePickup` przy tym samym ziarnie) **[przybliżenie]** — losowanie i tak zależy od `rand()`.
Test: `--autopilot=china` (gracz strzela z karabinu do przedmiotu w pokoju dziecięcym). W AlliedMission1 jest
18 przedmiotów, w AlliedMission6 46 (16 z ukrytymi znajdźkami ze skryptu).

## Amunicja startowa i AI **[kod]**

- `AirCraft::Initialize`: `AddWeapon("WpMgun")` — gracz startuje z porcją karabinu (250).
- AI: `SetAmmo(100)` co krok dla broni `+0x490` i `+0x494` (0x1000747b, 0x100075c7) — amunicja bez końca.
  Prototyp: AI nie zmniejsza amunicji (`weapons.gd`, warunek `not a.get("ai", false)`).

## Paliwo (AirCraft.type 0x10003bf5…0x10003d1d, tylko pojazd bez AI) **[kod]**

- Pusty bak (`+0x400` = 0) i przepustnica `+0x444 > 0.3` → przepustnica := `0.3 + rand()·c`, gdzie `c`
  (0x1000d5ec, bajty `00 00 20 00`) to liczba zdenormalizowana 2.9·10⁻³⁹ — w praktyce 0.3. Silnik pracuje na
  30 % mocy; mniejszej przepustnicy kod nie zmienia. Jednocześnie kolor dymu `+0x550` pulsuje z `sin(0.08·n)`.
- Co krok: paliwo −= przepustnica·0.002.
- Zdrowie/maks. < 0.3: dodatkowo −= `(1 − 3.333·zdrowie/maks)·0.002`.
- Paliwo < 0 → 0.
- Pojemność i stan początkowy: pole typu `+0x6c`. Mustang 75, Hellcat 150, Dauntless 150, Zero 150, Stuka 150,
  Bf109 100, Fw190 75, Me262 75, FiatG50 75, Spitfire 100, Hurricane 100, Typhoon 100, BlackWidow 150,
  Komet 75, Ju86 100, Lancaster 150, B17 100.
- Przy pełnej przepustnicy i 83.3 kroku/s: 0.167 jednostki/s, więc 100 jednostek starcza na 10 min.

Prototyp: `OaAircraft` (`fuel`, `fuel_max`, `fuel_use`, `health_ratio`, `add_fuel`), HUD „Paliwo N%”.
Do Etapu 46 (pierwsza wersja) warunek pustego baku był odwrócony (podnosił przepustnicę do 0.3) — poprawione.

## Testy

`godot --headless --path godot res://tests/pickups_test.tscn` — 22 sprawdzenia poprawności wewnętrznej
(geometria syntetyczna): lot bez świata, spadek na podłogę i spoczynek na wysokości 0.3, odbicie ×0.64,
styk z krawędzią (korekta o głębokość × odległość), styk ze ścianą, przejście przez portal, działania
`OnPickedUp` (amunicja, nowa broń, paliwo, klej, stanowisko, klucz dwa razy, gwiazdka, bazowe), spalanie paliwa
i pusty bak.

Na poziomie: `--autopilot=walkthrough` (AlliedMission1) zbiera wszystkie znajdźki ze skryptu i zrzuty,
`--autopilot=china` rozbija przedmiot; z `OA_PKDBG=1` log utworzenia, spoczynku, `HidePickup` i pobrania.

## Pomiar w oryginale (Etap 47) **[pomiar]**

Kopia AlliedMission1 w `work/gra_kopia` tworzy po 6 s `PuKit` 2.5 j. **nad** samolotem gracza stojącym w bazie.
Promień pobrania to 0.8, więc znajdźka wisząca w miejscu nigdy nie zostałaby zebrana. Na zrzucie 3 s po utworzeniu
widać już komunikat „Znalazłeś model!” (tekst 129 z `PuKit::OnPickedUp`) — znajdźka spadła na samolot
(1.7 j. spadku trwa ok. 0.6 s). Pliki: `work/pomiary/etap47/` (`gen_spadek_f.py`, `AlliedMission1_spadek47g_uzyty.afs`,
zrzuty `po_akcji_20261124_190800.png`, `zrzut_20261124_190804.png`).

Wersje z pętlą `Log`/`wait` w nowym miejscu skryptu psuły stan VM (śmieci w liczbach, pętla kończyła się po 4
obrotach, raz page fault) — szczegóły w `tools/oa_test_mcp/README.md`.

## Otwarte

1. ~~Animacja rozbicia (odłamki `shards`), dźwięk i efekt dymu IaBreakable~~ — Etap 69 (EFFECTS.md, „Rozbicie
   IaBreakable”). Przy okazji: do Etapu 68 części normal/broken/shards były widoczne naraz (spłaszczony model
   bez hierarchii) — teraz rozdzielone przez `extras.ccf_parent`. Zdarzenia 0xbf/0xbd do innych odbiorców — bez zmian.
2. ~~`IaFlammable` (8 modeli)~~ — Etap 70: IaGrill, IaSpraycan1–3, IaToiletRoll, IaWoodcub1–3 jako aktorzy
   „flammable”; trafienie pociskiem → Ignite (FxFire, R = atof(INS3 +0x84)/12) jak dla INS3 świata (EFFECTS.md).
   Wcześniejszy opis: Rozpoznane (Etap 48): typ 0x100113d0, vtable 0x1007d308,
   `ProcessEvent` 0x10011490 obsługuje tylko zdarzenia 1 i 115 (inicjalizacja: dane `INS3` węzła, `atof` z
   przesunięcia 0x84 · stała 0x1007d3fc → `+0x3e0`); reszta — klasa bazowa. Zachowanie palenia w `Update` — do zbadania.
3. ~~Zakres pobrania~~ — Etap 73: AfPickup 0x1001853c…0x10018680 [kod]: tylko serwer; pętla po graczach gry
   (0x1005bfa0 — następny gracz po podanym, od 0); główny aktor gracza (+0xd8) w pokoju znajdźki (porównanie
   węzła pokoju vtable+0x68) i bliżej niż promień +0x88 → OnPickedUp (vtable+0x38); pierwszy gracz, dla którego
   zwróci true, zabiera znajdźkę: zdarzenie 0x3c do wszystkich (aktor + znajdźka), 0x3c do gracza, usunięcie
   (+0x18 → 0x1004d8e0). Zwykłe AI (nie-gracze) znajdźek nie podnosi, a `AISetPickupPrio` nie jest nigdzie
   czytane (AIR_AI.md). Prototyp: `_pickers()` — gracz lokalny i boty pojedynku; `_on_picked_up(typ, uid)`.
