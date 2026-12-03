# Jednostki pływające — WaterUnit.type (Etap 57)

Źródło: `Game/Types/WaterUnit.type` (2001), dekompilacja Ghidra 55 funkcji (`work/re_wu/functions`, `all.c`),
uzupełniona deasemblacją objdump (`~/re/wu2.asm`) i adnotacjami stałych (`work/re_wu/phys.txt`, `misc1/3/4.txt`).
Implementacja: `godot/scripts/water_unit.gd`, podpięta w `mission_game.gd` (`create_actor`, `_update_ai`,
`_ai_of`, `AISetAggression`, `_update_sounds`).

Oznaczenia: **[kod]** — odczytane z kodu, **[wniosek]** — wywnioskowane (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]** — świadome odstępstwo.

## Klasy

`typeCreate` rejestruje trzy klasy [kod]. Skrypty misji piszą `WuHMSBelfast`, a typ nazywa się `WuHMSbelfast`, więc port wyszukuje klasę bez rozróżniania wielkości liter:

| Klasa | Konstruktor typu | Initialize | Konstruktor AI | Myślenie |
|---|---|---|---|---|
| `WuHMSbelfast` | 0x10002b60 | 0x10002e40 | 0x10003080 | 0x100038e0 |
| `WuEnterprise` | 0x10003bc0 | 0x10003e50 | 0x10004810 / 0x10004b70 | 0x10005140 |
| `WuSubU995` | 0x100055c0 | 0x10005700 | 0x10005810 / 0x100059c0 | 0x10005e90 |

Wspólny konstruktor typu 0x100010d0 [kod]:
- typ+0x70 = 100 (masa);
- typ+0x48 = 100 (zdrowie); WuEnterprise 500 (konstruktor typu 0x10003ca7; w Wine 500 [pomiar], Etap 259);
- typ+0x78 = 100, kopiowane do pojazdu jako +0x404 („prędkość”, mnożnik ciągu);
- typ+0xd4 = 20, kopiowane jako +0x524 (maksymalna głębokość i mnożnik wyporu);
- typ+0x6c = 100 — paliwo (`AfVehicle` +0x3f8/+0x400, `docs/BINARIES.md`); WaterUnit.type go nie czyta
  (odczyty +0x400 w 0x100034de/0x10004d9e/0x10005afa dotyczą obiektu AI) [kod, Etap 58];
- typ+0x74 = 6 — trafia do +0x274 pojazdu (Initialize 0x10001367) = +0x3c bryły CcRigidBody: współczynnik
  oporu momentu pędu w `CcRigidBody::Derive` (L̇ = τ − 6·L), patrz niżej [kod, Etap 58].

Konstruktor pojazdu 0x100011d0 ustawia masę +0x3fc = 250 i głębokość zanurzenia +0x520 = 0.

### Bryła i działa

`Initialize` wywołuje `AddMassiveBlock(półwymiary·2.5, m)` (0x100012a0). Półwymiary OBB są pod +0x340, środek pod +0x334 [kod].

| Klasa | Półwymiary | Środek | Działa: indeks — amunicja, odstęp, obrót |
|---|---|---|---|
| Belfast | (0.1, 0.15, 1.0) | (0, 0.05, 0) | 0 i 3 — CannonAmmoTech0, 1.0, 1.0<br>1 i 2 — MGunAmmoTech0, 0.12, 3.0 |
| Enterprise | (0.2, 0.1, 1.4) | (0, −0.05, 0) | 0–1 — CannonTech2, 1.0, 3.0<br>2 — MissileTech0, 5.0, 5.0<br>3–7 — MGunTech2, 1.0, 12.0 |
| U-995 | (0.1, 0.25, 1.0) | 0 | 0 — CannonTech2, 1.0, 1.0 |

- Każde działo to `AfCannon` z węzłami `tower<n>`/`cannon<n>`/`muzzle<n>` (jak w `docs/GROUND_UNITS.md`).
- Ograniczenie ruchu `Restrict(−π/2, 0, −2π, 2π)`: podniesienie lufy w zakresie [−π/2, 0], obrót wieży bez ograniczeń [kod].

## Krok czasu

Pojazd pływający ma stały krok **33 ms** (≈ 30,3 Hz) [kod: AfVehicle 0x1001ab25, `docs/FLIGHT_MODEL.md`, Etap 22]:
- tłumienie działa raz na krok;
- całkowanie `CcODE::EulerODE` (Cc 0x1002a420) = stan += dt · `CcRigidBody::Derive` (Cc 0x1002a8a0), potem
  normalizacja kwaternionu (`PostODE`) [kod, Etap 58]:
  - ẋ = P/m i q̇ = ½·ω⊗q ze **starego** stanu (jawny Euler);
  - Ṗ = siła, **L̇ = moment siły − 6·L** (+0x274).

Gdy sterowanie jest zerowe przez 2 s (licznik +0x458/+0x45c ≥ 2000 ms), fizyka zasypia [kod].
Etap 106 [kod, AfVehicle 0x1001c1cf…0x1001c337]: dla jednostki pływającej (vtable +0xf0) licznik rośnie przy
|v|² < 0.08 (0x1007dc64), inaczej 0; od 2000 ms pęd i moment pędu := 0; start 1999 ms. Port: `water_unit.gd`, `_rest`;
od Etapu 224 na krok 33 ms (jak GROUND_UNITS.md „Etap 224”, R69) [kod].

## Fizyka (vtable +0xb4 = 0x10001390…0x1000248a) [kod]

Kolejność w kroku jest jak w samolocie: całkowanie sił z poprzedniego kroku, potem obliczenie nowych sił.

1. **Wejścia sterowania:**
   - przepustnica: `+0x444 += +0x440`, obcięta do ±1;
   - głębokość: `+0x520 += 0.05·(+0x448)`. Powyżej `0.97·(+0x524)` głębokość jest mnożona przez 0.97, a poniżej 0 zerowana.
2. **Ciężar:** `(0, −2.18222·m, 0)` w środku masy.
3. **Punkty przyłożenia** (obrócone do układu świata):
   - rufa `(cx, cy, cz − hz)` i dziób `(cx, cy, cz + hz)`;
   - cztery narożniki wyporu `(cx ± hx, cy + 0.1·hy, cz ± hz)`.
4. **Poziom wody:**
   - odcinek od położenia bryły 8 jednostek w dół, potem 8 w górę; szukany jest wielokąt z materiałem 15;
   - poziom = startY ∓ 8·t (+0x528), flaga „jest woda” +0x52c;
   - bez wody następuje przerwa 100 kroków (+0x530).
5. **Wypór** z mnożnikiem `B = (+0x524 − +0x520)`, czyli 20 − głębokość; zanurzenie okrętu podwodnego zmniejsza wypór:
   - środek: `d = poziom − pos.y`; dla d > 0 siła `(0, 0.35·m·d·B, 0)`;
   - każdy narożnik: `e = d − narożnik.y`; dla e > 0 siła `(0, 0.5·m·e·B, 0)` w narożniku, z momentem;
   - każde zanurzenie ustawia flagę +0x465.
6. **W wodzie:**
   - ciąg `oś przodu · (+0x404 · gaz · m · 0.005)` na rufie;
   - ster: `k = |v_lokalna.z| · (+0x44c) · m · 0.52`, siła −k wzdłuż osi bocznej na rufie i +k na dziobie (para sił).
7. **Tłumienie** w układzie pojazdu (lokalne składowe: boczna, pionowa, wzdłużna). Pole +0x294 to **pęd**
   (stan +0x5c, ẋ = P/m w `Derive`), +0x2a0 to **moment pędu** — jak w samolocie (`docs/FLIGHT_MODEL.md`):

   | Ośrodek | Pęd +0x294 (x, y, z) | Moment pędu +0x2a0 (x, y, z) |
   |---|---|---|
   | woda | 0.96, 0.9, 0.993 | 0.9, 0.8, 0.9 |
   | powietrze | 0.96, 0.96, 0.993 | 0.95, 0.95, 0.95 |

   **Poprawka Etapu 58:** w Etapie 57 oba zestawy były zamienione miejscami (pęd tłumiony 0.9/0.8/0.9).

Skutek przy stałym kroku 33 ms: prędkość ustalona okrętu przy pełnym gazie wynosi
`P = 0.993·(P + F·dt)` → `v = 100·0.005·0.033·0.993/0.007 ≈ 2.34` j./s (Etap 57 z zamienionym tłumieniem:
0.15). Pomiar w AxisMission10: okręty pływają po całym stawie, prędkość chwilowa do ~1.9 j./s (ciągłe skręty
i zawracanie) [kod + pomiar].

### Zderzenia

Procedura 0x100025a0…0x10002b25 dostaje listę wielokątów z `NfActor::DetectCollisions` [kod]. Od Etapu 58 port
odtwarza ją w C++ (`OaAircraft.water_unit_collide`):
1. PhOBB z kwaternionu, środek = położenie + R·przesunięcie (+0x334), półwymiary +0x340;
2. usunięte wielokąty o materiale 15 (tylko 15 — samolot usuwa też 8);
3. dopóki `GetCollisionAndBestFree` daje wielokąt: `AttemptMove(−głębokość·oś)`, `AddPlane(−oś)`;
4. w wodzie (+0x465): `StaticCollision(punkt styku − położenie, −normalna, e = 0.1)`; poza wodą
   `ResetForceAndTorque` i zerowanie pędu oraz momentu pędu;
5. +0x414 := −5; `GetCollision(OBB, true)` zostawia wciąż nachodzące;
6. położenie := środek − R·przesunięcie.
Punkt styku dla osi bryły to wierzchołek trójkąta skrajny wzdłuż tej osi (Cc, jak w samolocie) — przy dużych
trójkątach leży daleko od kadłuba, tak jak w oryginale. Pokój pojazdu śledzony przez portale po każdym ruchu
(`SetPosAndTracePortals`).

## Sterowanie AI [kod]

- Myślenie co 0.1 s (AfAI+0x340). Agresja `a = AISetAggression/100` (domyślnie 0.5).
- Zakresy sterowania: kanał 0 = ±255 (gaz), kanał 1 = ±32 (głębokość), kanał 3 = ±32 (ster).
- Mapowanie zdarzeń: `+0x444 = wartość/255`, `+0x448 = wartość·0.043` (zdarzenie 95), `+0x44c = wartość·0.043` (zdarzenie 101).
- `SetValue` przyjmuje procent zakresu.

### Patrol okrętów (Belfast 0x100038e0, Enterprise 0x10005140)

- Gaz ±100% według flagi kierunku; ster stale ±50%, więc okręty krążą.
- Sonda przeszkód: odcinek z `pos + (0, 0.1, 0)` o `±5·oś przodu`. Trafienie w BSP odwraca kierunek i losuje znak steru.
- Trasa (AIAddRoutePoint) i AISetTargetPos nie mają skutku [kod, Etap 58]: zadania idą do `AfAI::DoTask`, które
  woła wirtualne `GotoPos`/`GotoUID`; okręty używają bazowych, a te (AfEngine 0x10004a10) to `xor al,al; ret`.

### Wybór celu

- Co myślenie skanowane są 2 aktory: wróg (inna drużyna), aktywny, w linii widzenia.
- **Belfast:** odległość < 8a + 4. Cel z eskadry `AISetTargetSquad` ma odległość ×0.2. Najlepszy cel z pełnego przebiegu trafia zadaniem 0x1100001 do wszystkich dział.
- **Enterprise:** kwadrat odległości < (12a + 8)², cel z eskadry ×0.04. Cel trafia od razu do wolnych dział.
- **U-995:** jak Belfast (8a + 4, ×0.2).

### Punkt celowania

- Belfast i U-995: `położenie + prędkość`, `y += 0.07·odległość`.
- Enterprise: `położenie + 0.1·prędkość`. Składowe [kod: WaterUnit 0x100051fc…0x10005255 —
  GetSpeed·0.1 (stała 0x10007404) + położenie celu, Etap 258].

Cel poza zasięgiem działa (`TargetOutOfRange`) jest zwalniany.

### AfCannonAI — odstęp strzałów, próg celowania, zasięg [kod]

| Działo | Odstęp | Próg | Zasięg |
|---|---|---|---|
| Belfast, działo i | i·0.2 + (1 − min(a,1)) + 0.6 | 0.98 | 14a + 6 |
| Enterprise 0, 1 | (1 − a)·8 + 1.2 | 0.98 | 12a + 8 |
| Enterprise 2 (rakiety) | (1 − a)·8 + 5 | 0.7 | (a + 1)·12 |
| Enterprise 3–7 | (1 − a)·8 + 0.3 | 0.98 | 12a + 8 |
| U-995 | (1 − a)·2 + 0.2 | 0.98 | 8a + 4 |

- Pierwszy odstęp jest losowany z [0, odstęp] (`SetFireInterval`).
- Celowniczy ma zakres ±3 rad/s, sterowany proporcjonalnie jak w `docs/GROUND_UNITS.md`.
- Strzał: kierunek wylotu × 10, ze wszystkich wylotów działa naraz. Pocisk jest pociskiem danej amunicji (`weapons._spawn`), z jej obrażeniami i dźwiękiem.

### Okręt podwodny (0x10005e90) [kod]

- Gaz i ster są stale 0; licznik +0x430 startuje z losowej wartości `−15·rand()`.
- Licznik ≥ 0 (wynurzony): głębokość −50%, licznik += dt. Po przekroczeniu 10 s licznik przechodzi na −0.1.
- Licznik < 0 (zanurzony): +100%, licznik −= dt. Poniżej −10 licznik wraca do 0.
- Gałąź +50% (licznik ≤ −10) działa tylko przy dokładnie −10, bo zerowanie poniżej −10 jest sprawdzane wcześniej. Tak jest w oryginale [kod].
- Strzela tylko wynurzony.

## Dźwięk

Silnik okrętów (0x10003ff0, bez okrętu podwodnego): `s = (0.5·|v| + 0.6)·|gaz|`, `pitch = clamp(0.8·s, 0, 1) + 0.7`. Przepustnica pochodzi z `water_unit.throttle` (`docs/SOUND.md`).

## Woda w obiektach domu (poprawka świata kolizji)

Woda w wannie łazienki (AlliedMission5) to 13 klatek animowanej powierzchni `Surface01…13` z własnym BSP. Ich wielokąty mają w danych CCF rodzaj powierzchni 15.

Do Etapu 56 obiekty dopasowane do siatek Godota były rejestrowane bez rodzaju powierzchni (0), więc okręt podwodny leżał na wodzie jak na podłodze. Od Etapu 57 obiekt o jednolitym rodzaju powierzchni przekazuje go wszystkim trójkątom siatki [kod: dane CCF]. Obiekty o mieszanych rodzajach zostają bez zmian: kolejność trójkątów siatki Godota różni się od kolejności w danych.

## Test

`godot --headless --path godot -s res://tests/water_unit_test.gd` — 25/25 OK. Test używa geometrii syntetycznej: staw z lustrem y = 0 nad dnem.
- Spoczynek Enterprise 0.01239 pod lustrem, zgodny z bilansem `7d + 40(d + 0.04) = 2.18222`.
- Prędkość ustalona 2.341 j./s (tłumienie pędu 0.993).
- Zderzenie OBB: kadłub nie wchodzi w ścianę, odbicie e = 0.1 w wodzie, zerowanie pędu na dnie poza wodą.
- Ster skręca przy ruchu.
- U-995: głębokość do 0.97·20, tonie i wynurza się.
- Belfast bez wody spada na dno.
- Parametry AfCannonAI i cykl zanurzania.
- Patrol Belfast z pełnym `update()`: sonda trafia w ścianę i okręt cofa, stały ster, krążenie bez przejścia przez ścianę.

## Pomiary (Etapy 57–58, `work/pomiary/etap57`, `etap58`)

- **Etap 58:** przejście 20 misji 20/20 (`etap58/reg/summary.txt`). Belfast01 w AxisMission10 krąży po stawie
  i strzela (11–23 strzały), okręty zawracają przy brzegach.

- **Przejście wszystkich 20 misji** (`reg/summary.txt`, walkthrough, QA=500): 20/20 sukces, 0 błędów skryptu.
- **AxisMission10:** Enterprise patroluje staw na podwórku (0.15 j./s), odwraca kierunek przy brzegu i strzela do gracza (175 strzałów w 50 s). U-995 cyklicznie się zanurza (głębokość 0 → 19.4, środek do 0.7 poniżej lustra).
- **AxisMission9:** trzy U-995 w piwnicy zanurzają się i strzelają (12 i 20 strzałów w 400 s).
- **AlliedMission5:** U-995 pływa w wannie (lustro wody 15.466), zanurza się i strzela.
- Zrzut ekranu: `enterprise_30.png`.
- Dziennik testowy: zmienna `OA_WU_LOG=1`. Kamera testowa: `OA_CAM_ACTOR=<nazwa>` (opcjonalnie `OA_CAM_DIST`).

## Otwarte

- Wszystkie luki z Etapu 57 zamknięte w Etapie 58 (zderzenia, pola +0x6c/+0x74, trasy, Belfast w misji).
- Pole +0x414 := −5 przy zderzeniu — znaczenie nieustalone (nieużywane w WaterUnit.type).

## Etap 252 — wieże okrętów jak AfCannon (dopełnienie R99) [kod]

- Ten sam błąd co w jednostkach naziemnych (Etap 251): konwersja płaska, obracane były same węzły tower<n> / cannon<n>,
  a siatki wież i luf stały. Teraz części przepinane pod swój węzeł (`GroundAI.attach_parts`, według `extras.ccf_parent`),
  cannon<n> pod tower<n>, wyloty pod cannon<n>.
- Węzły dostają sam obrót działa — AfCannon::UpdateCcObjects (AfEngine 0x10021c80) zastępuje obrót spoczynkowy z CCF
  (WuEnterprise ±90°, WuHMSBelfast 180° dla wież 2–3) [kod]; położenie działa = węzeł cannon<n> (GetPos 0x10021fc0).
- Restrict(−π/2, 0, −2π, 2π) ustawia pochylenie startowe −π/4 (środek zakresu, 0x10021ce0) [kod] — port startował z 0.

## Etap 259 — śmierć okrętów (R103) **[kod + pomiar Wine]**

- WuHMSbelfast (instancja vtable 0x10007450) i WuSubU995 (0x10007788) mają AfVehicle::ProcessEvent — giną w APPLYDAMAGE
  AfVehicle: Kill + Destroy od razu i wybuch R = 2 z falą typu `+0x3e0` (w wodzie `+0x3e4` FxUwExplosionAnim)
  (`docs/EFFECTS.md` „Etap 259”).
- WuEnterprise (vtable 0x100075ec, ProcessEvent 0x10004110) ginie jak sterowiec: zdrowie 0 i AI wyłączone przy 0x7d;
  co krok (33 ms) zdrowie −= dt, wybuchy w węzłach `expl0…6` (próg 70·p, R ≈ 0.45·p, pod wodą FxUwExplosionAnim —
  odcinek 8 j. w górę trafia wielokąt z materiałem 15); od −25 plan „destroyed” (thirdperson tylko ukryty, kolizje
  zostają), obrót 0.057 rad/s, opadanie 0.3 j./s; poniżej −40 Kill + Destroy. Fizyka AfVehicle działa dalej po
  kroku ginięcia — w Wine okręt stał (AI wyłączone, uśpienie po 2 s) i opadał dokładnie 0.3 j./s (AxisMission10,
  `work/pomiary/etap259/e259_ent_*.csv`); port kończy w tym samym położeniu i orientacji (różnica < 1e-5).
