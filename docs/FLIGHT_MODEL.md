# Model lotu samolotów (z `AirCraft.type`)

Źródło: analiza wtyczki `Game/Types/AirCraft.type` (2001-02-27) i `AfEngine.dll`, krok 2 planu z `docs/BINARIES.md`.
Opis zachowania, nie kod oryginału — do własnej implementacji w silniku OpenAirfix (C++/Godot).
Oznaczenia pewności: **[kod]** — odczytane wprost z instrukcji; **[wniosek]** — interpretacja, do potwierdzenia w grze (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]).

## Skąd się bierze

- `AfVehicle::ProcessEvent` (AfEngine 0x1001b6c0), przy zdarzeniu czasu, dla żywego pojazdu wykonuje **[kod]**:
  1. `CcODE::EulerODE(dt)` na bryle sztywnej pojazdu (`+0x238`) — całkowanie jawną metodą Eulera
     (Etap 58, Cc 0x1002a420: stan += dt·`CcRigidBody::Derive`(stan), wpis 0 vtable 0x1004a0c8 = 0x1002a8a0;
     potem `PostODE` = normalizacja kwaternionu 0x1002c2c0). `Derive` [kod]:
     - ẋ = P/m ze starego pędu (stan +0x5c = pojazd **+0x294 — pęd**), q̇ = ½·ω⊗q z ω = I⁻¹·L (starym);
     - Ṗ = siła (+0xd4 bryły), **L̇ = moment siły (+0xe0) − c·L**, c = +0x3c bryły = pojazd **+0x274** =
       typ+0x74 = **6.0** (AirCraft.type 0x10002045; GroundUnit.type 0x1000192d; WaterUnit.type 0x10001367).
     Do Etapu 57 prototyp liczył półniejawnie (nowy pęd w ẋ), obracał o dokładny kąt i pomijał człon −6·L;
     od Etapu 58 `OaAircraft::tick` liczy jak wyżej (opór obrotu ×(1 − 0.072) na krok 12 ms ponad tłumienie
     z kroku 13).
  2. `CcRigidBody::ResetForceAndTorque()`, `CalcAuxiliary()`,
  3. wirtualną metodę pojazdu `vtable+0xb4` z tym samym `dt` — w profilerze silnika opisaną napisem **`Physics`**.
- W `AirCraft.type` tę metodę implementuje funkcja 0x10003f40 (~9,8 KB kodu x87). Liczy siły i momenty na
  **następny** krok — kolejność: całkuj → wyzeruj → policz siły.
- `dt` **[kod]**: `NfActor::Refresh(ms)` (AfEngine 0x10026300) wysyła zdarzenie czasu (typ 0x76/0x77) z upływem
  w milisekundach; `AfVehicle::ProcessEvent` liczy `dt = ms·0.001` [s]. Siły są całkowane z `dt` (fizycznie poprawnie),
  ale tłumienie (×0.93, ×0.994, ×0.91) działa **na wywołanie**, więc zależy od częstotliwości odświeżania.
  Częstotliwość wywołań jest **stała** — patrz „Krok czasu pojazdów” niżej. Dla porównania: namierzanie broni ma
  jawnie stały krok 1/24 s (`docs/WEAPONS.md`).

## Krok czasu pojazdów (Etap 22) **[kod]**

- `NfTimeDependant` (AfEngine, konstruktor 0x1004d880) ma pola: `+0x08` flaga „stały krok”, `+0x10` odstęp w ms
  (int64, domyślnie 1000), `+0x18` czas ostatniego wywołania. W `NfActor` ten podobiekt leży pod `+0x18`.
- `NfTimeHeap::RefreshDependants(now)` (0x1004d750):
  - obiekty ze stałym krokiem: dopóki `now − last − odstęp ≥ 0`, wybiera najbardziej spóźniony, woła
    `Refresh(odstęp)` i robi `last += odstęp` — klasyczna pętla doganiania, **niezależna od liczby klatek**;
  - pozostałe: jedno wywołanie `Refresh(now − last)`, potem `last = now`.
- Konstruktor `AfVehicle` (0x1001ab25…0x1001ab5e) włącza stały krok i ustawia odstęp według typu
  (sloty vtable `AfVehicleType`: `+0x30` IsAirCraftType, `+0x34` IsGroundUnitType, `+0x38` IsWaterUnitType —
  kolejność potwierdzona na vtable w AirCraft.type, GroundUnit.type i WaterUnit.type):

| Pojazd | Odstęp | Częstotliwość |
|---|---|---|
| Pojazd naziemny | 25 ms | 40 Hz |
| Jednostka pływająca | 33 ms | ≈ 30,3 Hz |
| Samolot (pozostałe) | **12 ms** | **≈ 83,3 Hz** |

Wniosek: tłumienie samolotu (×0.994 / ×0.93 / ×0.91 na wywołanie) działa 83,3 razy na sekundę, a siły są
całkowane z `dt = 0.012 s`.

## Bryła sztywna (konstruktor pojazdu 0x10001ea0) **[kod]**

Układ stanu jak w klasycznym modelu Baraffa: `+0x278` pozycja, `+0x284` kwaternion orientacji, `+0x294` pęd,
`+0x2a0` moment pędu, `+0x250` odwrócony tensor bezwładności, `+0x2f4` prędkość (pomocnicza).

Rozkład masy `m` (= pole „masa” typu, 75/100/150):

| Element | Masa | Rozmiar / położenie | Rola (nazwa opisowa) |
|---|---|---|---|
| blok | 0.375·m | 0.2 × 0.055 × 0.05 | skrzydła (rozpiętość w osi X) |
| blok | 0.375·m | 0.05 × 0.055 × 0.15 | kadłub (oś Z = przód) |
| punkt | 0.125·m | (0, 0, 0.1) | silnik w nosie |

Bryła kolizji (OBB): półwymiary `(0.25·s, 0.06, 0.25·s)`, gdzie `s` = pole skali typu (1.0; Black Widow 1.4).
Pole typu `+0x74` (6.0) trafia do `+0x274` pojazdu = `+0x3c` bryły: współczynnik oporu momentu pędu
w `CcRigidBody::Derive` (L̇ = τ − 6·L) [kod, Etap 58 — wyżej].

## Wejścia pojazdu (pola `AfVehicle`)

| Pole | Znaczenie |
|---|---|
| `+0x440` | zmiana przepustnicy na krok (wejście) **[kod]**: `+0x444 += +0x440`, obcięte do [0, 1] |
| `+0x444` | przepustnica 0..1 (`AfVehicle::GetThrottle`) **[kod]** |
| `+0x448` | ster wysokości (pochylenie) **[kod: krok 8]** — moment wokół osi poprzecznej |
| `+0x44c` | lotki (przechylenie) **[kod: kroki 9–10]**; na ziemi — skręt |
| `+0x464` | flaga „na ziemi” (kontakt kół) **[kod: ustawiana przez sondy podłoża]** |
| `+0x98` | bieżąca wytrzymałość; ≤ 0 = zestrzelony **[kod]** |

## Krok fizyki — kolejność obliczeń

1. **Spoczynek od ≥ 2000 ms** (licznik 64-bit `+0x458/+0x45c`) — nic nie rób **[kod]**. Etap 105: to licznik
   spoczynku AfVehicle (bez sterowania, na ziemi, |v|² < 0.03), nie „zestrzelony” — szczegóły w sekcji „Etap 105”.
2. Macierz orientacji z kwaternionu; prędkość przeniesiona do układu samolotu **[kod]**.
3. **Ciężar**: `F = (0, −0.5456·m, 0)` **[kod]**. Przy prędkości do przodu `v` < 2 punkt przyłożenia przesuwa się przed
   środek masy o `k = 0.01·(2 − v)` (oraz `0.1·k` w górę) — wolny samolot **opuszcza nos** (przeciągnięcie) **[kod, Etap 158:
   AirCraft.type 0x10004410…0x100044c1 — k = max(0, (2 − max(v_z, 0))·0.01), ramię R·(0, 0.1·k, k), ApplyForce]**.
   Zestrzelony: ciężar ×8; bez steru dodatkowo para sił ±0.01·m na ramionach (2, 0, 0)/(−4, 0, 0) — **korkociąg** (nazwa skutku; siły **[kod]**).
   Etap 259 **[kod]**: w chwili zestrzelenia (APPLYDAMAGE 0x1001f03b…0x1001f047, zdrowie ≥ −30) pęd `+0x294…+0x29c`
   := 0 i wybuch FxExplosionAnim R = 2 — wrak zaczyna spadać z zerową prędkością; poniżej −30 samolot znika od razu
   (Kill + Destroy). Port od Etapu 259 tak samo (`mission_game._kill`); pomiar trajektorii w Wine — nie robiony.
   Etap 260: Destroy (punktacja, znajdźka, TriggerKilled) dopiero przy rozbiciu albo trafieniu wraku (EFFECTS.md).
4. **Silnik** **[kod]**: obroty `rpm` (`+0x560`) gonią przepustnicę:
   `rpm += (throttle − rpm)·(rpm + 0.3)·0.02` (gdy flaga `+0x564` — silnik zgaszony/dławiony — zamiast tego `·0.0004`).
   **Rozruch** **[kod, AirCraft.type 0x100035b4…0x10003781]**: gdy obroty przekroczą 0.001, silnik wchodzi w stan
   „zapalania” (`+0x564` = 1) i przez **4 s** (`+0x55c` sumuje czas) obroty gonią przepustnicę wzorem `·0.0004`
   (50× wolniej). Potem `+0x565` = 1 (pracuje), `+0x564` = 0. Obroty < 0.001 = silnik zgaszony. Stan sprawdzany co
   4 kroki (licznik `+0x5e8`), przy okazji przełączane są dźwięki silnika (0x1a–0x1e).
5. **Siła nośna** **[kod; „góra” — nazwa opisowa lokalnej osi y]**: `L = min(0.7·v·m, 0.2·m)`, przykładana wzdłuż osi „góra” samolotu, gdy `L > 0.05·m`.
6. **Ciąg** **[kod]**: `T = 2·b·rpm·speed·m` wzdłuż osi podłużnej, `speed` = pole prędkości typu (0.75–1.65),
   `b` = `+0x568` (domyślnie 1.0, zmieniane osobną funkcją 0x10003d36 — prawdopodobnie premia/dopalanie).
   Zestrzelony: `T = 0.5·speed·m`.
7. **Śmigła** (węzły `propeller`, `propeller0..3`): obrót o `kąt = c·rpm·120/(1 + 0.3·i)` na krok **[kod]**.
   Etap 94 **[kod]**: c = dt; obrót tylko przy zdrowiu > 0 (0x100046ca); rekordy z Initialize (0x10002a73…):
   `propeller` z dziećmi `prop1` (łopaty) i `prop2` (tarcza rozmycia), inaczej `propeller%d` (0…3, do pierwszego
   brakującego) z `prop%d` 2i + 1 i 2i + 2. Wygląd (0x1000689b…): rpm ≤ 0.1 — łopaty widoczne, tarcza ukryta;
   inaczej f = min(1, (rpm − 0.1)·3), tarcza SetColor((0, 0, 0, f − 1)), łopaty SetColor((0, 0, 0, −f)) i ukryte
   przy f ≥ 1 — przenikanie (krycie tarczy f, łopat 1 − f). Port: `scripts/props.gd` (`OaProps`), test
   `tests/props_test.gd` (8/8), zrzut `work/pomiary/etap94/f_all.png` (Fiat G.50 AI: łopaty → tarcza);
   `OA_PROPS=<nazwa>|*` — wypis stanu. Kierunek obrotu: kąt z gry θ → −θ w Godocie [rachunek: obrót wokół z przy odbiciu S = diag(1, 1, −1),
   konwencja Etapu 257].
8. **Ster wysokości** **[kod]**: moment `= +0x448 · m · f · 0.008` (zestrzelony: `·0.0008`), `f = (1 + 0.5·max(v_z, 0))·sterowność`
   (pole typu `+0xdc`; AirCraft.type 0x100043d4…0x10004409, stałe 0.5 / 1.0 z 0x1000d4ac / 0x1000d4a0) **[kod, Etap 36;
   sprawdzone ponownie w Etapie 163]**.
9. **W powietrzu** (`+0x464` = 0) **[kod]**:
   - lotki: moment `= +0x44c · m · f · 0.014` (to samo `f`);
   - przechył `b` = składowa pionowa osi skrzydeł (wygładzana do `+0x558`, 5 % na krok): moment prostujący `b·m·f·0.024`
     wokół osi podłużnej, nos w górę `|b|·m·f·0.014`, siła `b·m·f·0.03` wzdłuż skrzydeł na ramieniu (0, 0, −0.75)
     — samolot skręca w stronę przechyłu **[kod, Etap 29: 0x100049b1…0x10004d31]**.
10. **Na ziemi z wychyleniem lotek**: siła boczna `−0.02·m·+0x44c` (kołowanie/skręt) **[kod]**.
11. **Sondy podłoża** **[kod]**: odcinki `PhLine` z punktów kadłuba (np. ±0.2 w X/Z, 0.2 w górę, −0.12 w dół)
    testowane z BSP. Trafienie w wielokąt o materiale ≠ 15 → siła odpychająca `(1 − t)·m` wzdłuż normalnej,
    `+0x464` = 1, zmniejszenie współczynników kamery `+0x42c..+0x434` (Etap 40: to nie pęd). Licznik `+0x5e4` przełącza sondy co 50 kroków.
12. **Za wysoko** (`AfVehicle::IsTooHigh`, flaga `+0x466`): `+0x5ec` rośnie, siła w dół `−5ec·m`; po zejściu maleje
    dwa razy szybciej **[kod]**. **W wodzie** (`IsInWater`): `+0x5f0` rośnie, siła `+5f0·m` w górę świata **[kod, Etap 95]**.
    Szczegóły i port — sekcja „Etap 95”.
13. **Tłumienie — serce modelu zręcznościowego** **[kod]**: pęd w układzie samolotu mnożony co krok:
    - oś podłużna: `×0.994` (na ziemi: `0.994 − 0.007·g`),
    - osie poprzeczne: `×(0.93 + 0.01·control)` (`control` = pole sterowności typu 0.75–1.15 → 0.9375–0.9415;
      na ziemi dodatkowo `− 0.2·g`),
    - moment pędu: `×0.91`.
    `g` — współczynnik kontaktu z sond: kolejne trafienia uśredniane po połowie, `g = (1 − t + g)·0.5`
    (`t` — miejsce trafienia na odcinku sondy) **[kod; postać — z dekompilacji x87]**. Samolot stojący na kołach ma
    `g` ≈ 0.2–0.3, nie 1.
    Ślizg boczny i opadanie gasną szybko, więc samolot leci tam, gdzie wskazuje nos. Lepsza sterowność = **słabsze**
    tłumienie poprzeczne, czyli większa bezwładność toru. `g` — współczynnik kontaktu z podłożem.

## Co z tego wynika dla OpenAirfix

- Model jest prosty i deterministyczny: 4 parametry typu (prędkość, sterowność, masa, skala) plus kilkanaście stałych.
  Da się go odtworzyć 1:1 jako `FlightModel` w C++ (GDExtension) z własnym integratorem Eulera i stałym krokiem.
- Pola `+0xe8`/`+0xec` typu **nie należą do fizyki** — to parametry naklejek (`stickertop_*`, `stickerbot_*`,
  `stickertail_*`), pobierane przez `GetVehicleStat(6/7)` przy `SetSkin` **[kod]**.
- Sterowanie AI: klasa pilota (0x10009440, pochodna `AfAI`, 0x7d0 bajtów, `AIControls`) tworzona przez pojazd **[kod]**.

## Implementacja w OpenAirfix (`OaAircraft`, Etap 17)

`godot/extension/src/oa_aircraft.cpp` odtwarza kroki 1–13 z przyjętymi założeniami:

- **Stały krok 12 ms** (akumulator; parametr `tick_rate` = 1000/12, jak w oryginale). Do Etapu 21 było 30/s (założenie).
- **Czynnik sterów `f = clamp(v/2, 0, 3)`.** *(Etap 36: zastąpiony wzorem z kodu, niżej.)*
- **Bloki masy jako pełne wymiary**, czyli tensor `m/12·(…)`.
- **Sondy podłoża**: 5 odcinków od 0.2 nad do 0.06 pod środkiem; siła `(1 − t)·m` ze wzmocnieniem ×4. *(Etap 36: zastąpione rekonstrukcją z kodu, niżej.)*
- **Zderzenia**: promień wzdłuż prędkości z odbiciem 0.3.

- **Krok 9 — przechył (Etap 29, zastępuje opisy z Etapów 17, 27 i 28)** **[kod: AirCraft.type 0x100049b1…0x10004e0d]**.
  Klucz do odczytu: funkcja 0x100065b0 to `v' = Mᵀ·v` z macierzą orientacji `M` na stosie (`esp+0x74`), wiersze
  `M` = osie bryły w świecie. Ciąg działa wzdłuż wiersza 2 (oś +Z bryły), więc w fizyce oryginału **+Z = przód,
  +X = prawe skrzydło** (węzeł `thirdperson` modelu ma nos w −Z — to inny układ). Pole, które wcześniej
  opisano jako „ślizg boczny” (`+0x558`), to wygładzone `m[1]` = składowa pionowa osi X, czyli **przechył**.
  Iloczyny wektorowe w tym fragmencie liczone są jako `oś × A` (sprawdzone na kolejności argumentów).
  Człony (bank = wysokość prawego skrzydła w osi X, `f` = czynnik prędkości):
  1. lotki: moment `m·f·lotki·0.014` (prawe lotki = przechył w prawo);
  2. prostowanie: moment jak lotki z wartością `bank·0.024`, czyli w stronę poziomu — przy pełnych lotkach
     (1.38·0.014) samolot utrzyma najwyżej ok. 50° przechyłu;
  3. `|bank|·m·f·0.014` wokół osi skrzydeł — w przechyle nos idzie w górę;
  4. siła `bank·m·f·0.03` wzdłuż osi X przyłożona na ogonie (0, 0, −0.75) — samolot skręca w stronę przechyłu;
  5. na ziemi: siła `−0.02·m·lotki` wzdłuż osi X na ogonie (0, 0, −0.75) — kołowanie.
  W prototypie +X to lewe skrzydło, więc znaki są odwrócone tam, gdzie wchodzi oś X. Nie ma osobnego „steru
  kierunku” ani członu ze ślizgu (Etap 17 błędnie wprowadził moment odchylenia `0.024·ślizg`).
  Skutek w testach: przechył 60° wraca do ~5° w 1 s (`tests/roll_stability_test.tscn`), przechylanie ≈ 65°/s;
  Fw190 w AlliedMission1 wlatuje na piętro po ~17.5 s (oryginał 16.5 s), a z graczem w holu powtarza tor oryginału
  (przelot nad graczem w 11 s, wylot poza hol, powrót nurkowaniem po ~22 s).

- **Ciężar przy małej prędkości (krok 3) sprawdzony w układzie +Z = przód (Etap 30)** **[kod: 0x10004410…0x100044c1]**:
  siła (0, −0.5456·m, 0) w świecie, punkt (0, 0.1·k, k) bryły, `k = 0.01·(2 − v_przód)` ≥ 0 — przed środkiem
  masy i lekko wyżej, czyli nos opada. Prototyp liczy to samo (`fwd·k + up·0.1k`), bez zmian.
- **Obrażenia od zderzeń (Etap 30, uściślone w Etapie 34)** **[kod: AirCraft.type 0x10007b20…0x10008481]**:
  `|v|` liczone raz przed pętlą kolizji (`+0x2f4` = prędkość). Dla każdego wielokąta w pętli `c = n·v` — składowa
  prędkości w głąb wielokąta w j./s, **nie cosinus**; wlicza się, gdy `c > 0.9` i `c·|v| > 2` (liczniki i sumy, pod
  `IsServer`). **Po pętli, raz na krok**: gdy średnie `c > 0.98`: `x = min(|v|·c̄·0.5, 1)`, obrażenia `(x − 0.98)·50`
  (`NfEventDamage`, zdarzenie 125) — najwyżej 1 pkt na krok. Oryginał nie sprawdza znaku (x < 0.98 daje ujemną
  wartość); prototyp ją pomija **[hipoteza: obsługa ujemnych obrażeń niezweryfikowana]**. Do Etapu 33 prototyp liczył
  obrażenia w każdej z 4 iteracji pętli (do 4 pkt na krok). Ta sama pętla odejmuje `średnie c⁴·0.5` od `+0x568`
  (współczynnik ciągu — od Etapu 211 w porcie, niżej „Etap 211”). Zderzenie samo z siebie prawie nie szkodzi; przy wyłączonej sile Fw190 ginął
  w oryginale po ~31 s z innej przyczyny (nieustalonej). Prototyp: `OaAircraft.take_crash_damage()` (wcześniej
  zgadywane `(uderzenie − 2.5)·10`). Paliwo: `−0.002·przepustnica` na wywołanie (0x10003c97), poniżej 30 %
  zdrowia dodatkowy wyciek — przy 100 jednostkach starcza na kilka minut, więc to nie paliwo zabija Fw190.
  Paliwo liczy się tylko dla pojazdu bez AI. Pełny opis (pusty bak, pojemności typów, znajdźki) od Etapu 46
  w `docs/PICKUPS.md`, „Paliwo”; prototyp: `OaAircraft.fuel*`.

- **Zniszczenie przy przejściu przez ścianę (Etap 31)** **[kod: AfEngine `AfVehicle::ProcessEvent` 0x1001bfd3…0x1001c0ea]**:
  co krok odcinek `PhLine` od poprzedniej do nowej pozycji środka pojazdu jest testowany z BSP. Trafienie
  w wielokąt, który nie jest portalem: materiał 15 → flaga „w wodzie” `+0x465`, materiał 8 → `+0x466`
  (strefa „za wysoko”), każdy inny → **obrażenia 100000** (zdarzenie 125 do siebie), czyli zniszczenie.
  Samolot ginie więc, gdy odpowiedź na zderzenie (OBB) nie zatrzyma go przed ścianą i środek przeleci przez
  wielokąt. Pojazd sterowany przez AI (`+0x208`) dostaje przy tym podwójne obrażenia (zdarzenie 125).
  Pomiar (Etap 31, `work/pomiary/etap31/`): Fw190 ginie z zdrowiem 100 → 0 w jednej próbce 0,25 s, także przy
  wyłączonych wszystkich jednostkach naziemnych (`AIDeactivate`), bez trafienia pociskiem (`TriggerHit` cisza):
  po 23,5 s (bez czołgów) i ~30 s (z czołgami) — to właśnie ta reguła. Prototyp: ten sam test w
  `mission_game.gd::_check_crashes` (promień od poprzedniej pozycji; przeskoki > 1 j. — teleporty — pomijane).
  Ponieważ odpowiedź na zderzenie w prototypie nie przepuszcza środka przez ścianę, reguła prawie nie działa —
  zgodnie z kodem, ale inaczej niż w grze, gdzie Fw190 przelatuje przez ścianę/mebel na piętrze.

- **Zderzenie bryły (Etap 32)** **[kod: AirCraft.type 0x10007920…0x10008503; Cc.dll `CcRigidBody::StaticCollision`
  0x1002b090]**: OBB samolotu ma półwymiary (0.25·skala, 0.06, 0.25·skala) bez przesunięcia (+0x328/+0x334,
  konstruktor 0x10001edb). Pętla: dopóki `PhCollidedPolyList::GetCollisionAndBestFree` znajduje wielokąty (pomijane
  materiały 15 i 8): przesunięcie OBB o głębokość wzdłuż normalnej z ograniczeniem płaszczyznami poprzednich kontaktów
  (`CcConstraint::AttemptMove/AddPlane`), licznik sond `+0x5e4` = 250, `+0x414` = −10, obrażenia (wyżej) i
  `StaticCollision(punkt, −normalna, 0.008)` — impuls Baraffa: `v_rel = (v + ω×r)·n`; przy `v_rel < 0`
  `j = −(1+e)·v_rel / (1/m + n·((I⁻¹(r×n))×r))`, impuls `j·n` w punkcie `r`. Prawie niesprężyste, bez tarcia,
  kontakt skrzydłem obraca samolot. Prototyp (`OaAircraft::collide_obb`): `BoxShape3D` +
  `PhysicsDirectSpaceState3D::collide_shape`, do 4 iteracji, najgłębsza para punktów; zastępuje dawny promień ze
  środka z odbiciem 0.3 i hamowaniem ×0.6 (zgadywane).
  Skutek: Fw190 przy graczu w holu po zderzeniu w 24.5 s wraca i krąży nad graczem (jak w oryginale), ale przy celu
  w pokoju dziecięcym zahacza skrzydłem o regał (9.9, 2.1, 18.6) i zawisa na nim — tor rozbiegu w tym wariancie
  trzeba porównać z oryginałem (siatka wyzwalaczy przygotowana: `work/pomiary/etap31/AlliedMission1_grid32.afs`).

## Etap 36 — czynnik sterów, sondy, zderzenie według Cc.dll **[kod]**

**Czynnik sterów** (AirCraft.type 0x100043d4…0x10004409): `f = (1 + 0.5·max(v_przód, 0))·sterowność`,
gdzie `sterowność` = pole typu `+0xdc` = drugi argument konstruktora typu · 0.01 (0x10001806: `+0x78` = prędkość·0.01,
`+0xdc` = sterowność·0.01), a `v_przód` = składowa prędkości `+0x2f4` w osi +Z bryły. Wcześniejsze
`f = clamp(v/2, 0, 3)` było założeniem: przy postoju stery nie działały, a przy 3 j./s były ~2× za słabe.
Ster wysokości działa także na ziemi (0x100047b5…: warunek tylko na `+0x98` i `+0x448 ≠ 0`).

**Sondy podłoża i ścian** (0x10004ea8…0x10005ee5). Licznik `+0x5e4` (1000 w konstruktorze 0x1000224d): gdy ≥ 50 —
odjęcie 50 i liczenie sond, inaczej +1 i bez sond; każde trafienie ustawia 50. Przy kontakcie sondy działają więc
co krok, w powietrzu co 51. kroków; flaga ziemi `+0x464` (zerowana na początku liczenia) zmienia się tylko wtedy.
Gałęzie zależne od flagi (krok 9 przechyłu 0x100049b1, siła boczna na ziemi 0x10004d3b) stoją w kodzie *przed*
sondami, więc używają wyniku poprzedniego liczenia. Odcinek `PhLine` (konstruktor, `GetBspCollision`), `t` =
ułamek odcinka do trafienia (`+0x38`); trafienia w materiał 15 są pomijane. `s = (1 − t)·m`, „góra” = wiersz 1
macierzy orientacji (oś Y bryły w świecie), punkty w układzie oryginału (+X = prawe skrzydło):

| # | Odcinek (układ bryły) | Skutek trafienia |
|---|---|---|
| 1 | (0,0,0) → (0,−0.12,0) | `ApplyForceOnly(s·góra)`; flaga ziemi; `g = (1−t)·0.5` |
| 2 | (0.2,0,0.2) → (0.2,−0.12,0.2) | `ApplyForce(s·góra, R·p)`; flaga; `g = (1−t+g)·0.5` |
| 3 | (−0.2,0,0.2) → (−0.2,−0.12,0.2) | jak 2 |
| 4 | (0,0,−0.2) → (0,−0.12,−0.2) | `ApplyForce(R·p, −s·góra)` — **argumenty zamienione**: siła = R·p (0.2 j.), moment = (−s·góra)×R·p = R·p×(s·góra), czyli podparcie ogona bez siły pionowej; flaga; `g` |
| 5 | (0,0,0) → (0.6,0,0.6) | `ApplyForce(R·p₂, −s·góra)` (zamiana jak w 4: moment unoszący prawy przód); współczynniki kamery `+0x42c…` × (1−|góra_i|)·t — **nie pęd** (Etap 40) |
| 6 | (0,0,0) → (−0.6,0,0.6) | `ApplyForce(s·góra, R·p₃)` (lewy przód w górę); to samo dla kamery |
| 7 | (0,0,0) → (0,0.75,0) (Etap 95; Etap 36–37: błędnie (0,0,0.75)), tylko gdy 5 i 6 nie trafiły i góra.y < 0 | k = 12·m·(1 − t)·(n·v); k > 0 → ApplyForce(−k·góra, 0.2·przód), ApplyTorqueOnly(0.5·k·przód) — Etap 95 niżej |

`CcRigidBody::ApplyForce(F, r, 0)` (Cc.dll 0x1002ace0): siła += F, moment += r × F; `ApplyForceOnly` (0x1002abe0)
dodaje tylko siłę. `g` trafia do tłumienia (`kDampLong − 0.007·g`, `0.93 + 0.01·sterowność − 0.2·g`).
Dawny model prototypu (5 punktów w krzyż, odcinek od 0.2 nad środkiem, siła wzdłuż normalnej ×4, moment ×0.25,
wygaszanie pędu 0.5) był założeniem i dawał zadarcie nosa na postoju (Fw190 opierał się o krawędź OBB, ogon
„przyklejony”) oraz pełzanie ~0.08 j./s. Odczyt zamiany argumentów: kolejność `push` przy 0x100056c9…0x100056e5
(pierwszy argument `[esp+0xa4]` = R·p, drugi `[esp+0x64]` = −s·góra), porównana z sondami 2, 3 i 6.

**Zderzenie OBB według Cc.dll** — `OaAircraft::collide_obb_cc` (zastępuje `collide_obb`, gdy zarejestrowano trójkąty
poziomu przez `OaAircraft.register_collision_body`):
`PhCollidedPolyList::GetCollision(PhOBB&, bool)` 0x10030260 (SAT trójkąt–OBB, 13 osi),
`GetCollisionAndBestFree` 0x10032e10 (dla trójkąta oś najmniejszego wnikania: normalna `n = e1×e2` jednostronnie,
osie OBB i 9 osi krawędzi dwustronnie; wybór trójkąta o największej z tych głębokości), `CcConstraint::AttemptMove`
0x10025f40 / `Overrides` 0x10026230 (rzut ruchu na płaszczyzny poprzednich kontaktów), `AddPlane` 0x10025ed0
(pomija płaszczyznę o cos > 0.999), pętla 0x10007ec1…0x10008177, `StaticCollision` 0x1002b090 (impuls Baraffa,
e = 0.008 — sprawdzony w Etapie 36). Materiały 15 i 8 są usuwane z listy przed pętlą (0x10007e49…) — prototyp
materiałów jeszcze nie rozróżniał (→ Etap 37, niżej: OBB samolotu bez 8 i 15).

## Etap 37 — powierzchnie kolizji, BSP, materiały, siódma sonda **[kod]**

**Skąd lista wielokątów.** `AfVehicle::ProcessEvent` → `NfActor::DetectCollisions` (AfEngine 0x10026640) →
odpowiedź `vtable+0x78` (AirCraft.type 0x10007920). Bryła z `AfVehicle::GetBody` (0x100201a0): OBB samolotu,
pokój węzła (`CcSrtNode::GetRoom`), flagi `PhOBB +0x6c..+0x6f` = 1, 1, 1, 0 (portale, obiekty dynamiczne, BSP
statyczne, „portale jako ściany”). Samolot ma bufor (`+0x9e` = 1, konstruktor 0x10002257): osiowy prostopadłościan
`+0xa0` o półwymiarach `|v_i|·0.75 + 2.5·r` (x, z) i `1.5·r + |v_y|·0.5` (y), `r` = półprzekątna OBB + 0.01,
przesunięty o `v` przeskalowane do długości przekątnej, zbierany od nowa, gdy OBB z niego wystaje (potem −0.005).
Z bufora: pusty → tylko obiekty dynamiczne; < 32 wielokąty → bufor bez materiałów 8 i 15 + obiekty dynamiczne
bryły; ≥ 32 → pełny `PhOBB::GetBspCollision` bryły.

**`PhOBB::GetBspCollision` (Cc.dll 0x100399e0, `TraceBspNode` 0x10039db0).** Start w pokoju bryły; `static_bsp`
pokoju przechodzony po drzewie (płaszczyzna węzła vs rzut OBB), dla wielokątów pełny SAT. Wielokąt obiektu-portalu
(`portal_type` 0) nie jest przeszkodą: jeśli OBB go nachodzi, dołącza się pokój docelowy (raz). Obiekty dynamiczne
pokoju (`+0x198`, BSP `+0x15c`): wstępny test kul, potem SAT w ich układzie. **Bez filtra materiałów** — filtr jest
w buforze (AfEngine 0x10026ad6…) i w odpowiedzi samolotu (AirCraft 0x10007e49…): usuwane są **8 (bariera) i 15
(woda)**. Pozostałe mechanizmy:

| Mechanizm | Geometria | Materiały | Pokoje |
|---|---|---|---|
| OBB samolotu | static_bsp + obiekty dynamiczne | bez 8 i 15 | pokój + portale nachodzone przez bufor/OBB |
| sondy 1–7 (`PhLine`, pokój samolotu) | j.w., jednostronnie, najbliższe trafienie | trafienie w 15 pomijane (dalej nic) | przez portale (`+0x34` = 1) |
| promienie AI (0x10009832, 0x1000aa52, 0x1000b124) | j.w., jednostronnie | bez filtra | przez portale (raz `+0x34` = 0) |
| odcinek „przez ścianę” (0x1001bfd3) | static + dynamiczne, **dwustronnie** (`+0x37`) | 15 → flaga +0x465, 8 → +0x466, reszta → śmierć; trafienie w obiekt-portal pomijane | bez portali (`+0x34` = 0) |
| pokój środka (`SetPosAndTracePortals` 0x1000d4e0, `TracePortals` 0x100216c0) | `portal_bsp` pokoju, jednostronnie | — | rekurencyjnie od punktu trafienia |

`PhLine::TraceBspNode` (0x100391d0): wielokąt brany, gdy `kierunek·n ≥ 0`, początek leży przed płaszczyzną
(`(a − v0)·n ≤ 1e-6`), koniec za nią (`(b − v0)·n ≥ −1e-6`); `t` z płaszczyzny węzła; zostaje najbliższe trafienie;
normalna wyniku = normalna węzła (w głąb bryły). Trafienie w portal → nowy odcinek od punktu trafienia w pokoju
docelowym, `t = t₁ + (1 − t₁)·t₂`.

**Siódma sonda** (0x10005ba3…0x10005edc): tylko gdy sondy skośne 5 i 6 nie trafiły (bajt `[esp+0x73]`) i
`góra.y < 0`. Odcinek ze środka do `(0, 0, 0.75)`. Trafienie (nie woda): `s' = (n·v)·(1 − t)·m·12` (`n` normalna
trafienia, `v` = `+0x2f4`). Przy `s' > 0`: `ApplyForce(−s'·góra, 0.2·przód)` (zwykła kolejność argumentów),
`ApplyTorqueOnly(0.5·s'·przód)` (w prototypie znak odwrócony przez odbicie osi Z świata), licznik `+0x5e4` = 50,
mnożenie `+0x42c…` × (1 − |góra_i|)·t — współczynniki kamery, nie pęd (Etap 40). Flaga ziemi bez zmian.

**Implementacja (Etap 37).** `OaMission::world_collision` czyta z archiwum fragmenty `static_bsp`/`portal_bsp`,
rodzaje powierzchni i flagi obiektów; bez archiwum — `godot/converted/collision/<świat>.json`
(`godot/tools/export_world_collision.gd`). `OaAircraft.world_add_room` / `world_set_room_portals` tworzą pokoje;
samolot ma `room` (z `CreateActor`, potem przez portale w każdym kroku). `collide_obb_cc` w tym trybie odtwarza bufor
i przejście pokoi; sondy, promienie AI (`air_ai.gd::_ray_hit`) i test „przez ścianę” (`_check_crashes`) używają
`OaAircraft.trace_world`. Obiekty z własnym BSP dopasowywane do siatek domu (drzwi ruszają się z węzłem), meble
z poziomu: pokój ze ścieżki `Rooms/<pokój>/…`, zawsze kolizyjne (`CcObject` +0x19b = 1 w konstruktorze 0x10014d64).
Bez danych BSP zostaje dawne przybliżenie z siatek Godota. Diagnostyka: `OA_COLLDBG="t0,t1[,x,y,z,r]"` (czas
symulacji samolotu) wypisuje dla każdego kontaktu: pozycję, osie, pokój samolotu, źródło (pokój/ciało) i indeks
trójkąta, rodzaj powierzchni, normalną, głębokość, oś, korektę AttemptMove, impuls i `v_rel`, a także pominięcia
8/15 i zmiany pokoju.

Pominięte do Etapu 94: siły „za wysoko” i „w wodzie” (flagi +0x465/+0x466 z odcinka „przez ścianę”) — Etap 95.

Test `godot/tests/flight_model_test.tscn` (bez kolizji):

| Wielkość | Wynik |
|---|---|
| Prędkość ustalona | 4.54 j./s (Etap 39, masa bryły 0.875·m; wcześniej 3.98, przy 30/s 10.66) |
| Opadanie w locie poziomym | −0.06 j./s |
| Przechylanie | ≈ 78°/s (Etap 36, `f` z kodu; wcześniej ≈ 65°/s) |
| Ster wysokości +1 | nos w górę |
| Lotki +1 | przechył w prawo |
| Bez ciągu | samolot opada |

Krok jest już ustalony z kodu; liczby warto jeszcze porównać z grą (`oa_test_mcp`): czas przelotu znanego odcinka.

## Etap 38 — rozbieg i wznoszenie sprawdzone z kodem, pojazdy jako przeszkody **[kod]**

### Łańcuch siła → pęd (bez zmian w prototypie, potwierdzony)

| Element | Kod `AirCraft.type` | Wniosek |
|---|---|---|
| `Physics` = jedna funkcja 0x10003f40…0x100065a0, wołana raz na krok 12 ms (Etap 12, 22) | ret 0x4 przy 0x100063d0 i 0x100065a0 | tłumienie działa raz na krok, jak w `OaAircraft::physics` |
| Tłumienie, wariant z kontaktem (0x100061e3…0x100063d0) i bez (0x100063d3…0x100065a0) | wybór `g == 0` przy 0x100061be | pęd lokalny: kolumna Z (oś ciągu) × (0.994 − 0.007·g), X i Y × (0.93 + 0.01·sterowność − 0.2·g); moment pędu × 0.91 |
| `g` w tłumieniu to ta sama zmienna co w sondach | zapisy 0x10005056, 0x10005291, 0x100054cc, 0x10005719 | jak w prototypie (`contact_`) |
| Obroty | 0x100043a4…0x100043ce | `rpm += (thr − rpm)·0.0004` przy rozruchu (+0x564), inaczej `(thr − rpm)(rpm + 0.3)·0.02`; `thr` (+0x444) przycięte do [0, 1] (0x10004368…0x1000438c) |
| Rozruch | 0x100035b4…0x10003781 | licznik +0x55c += dt co wywołanie; co 4 wywołania (+0x5e8) przejścia stanu; po 4.0 s „pracuje” |
| Ciąg | 0x100045d1…0x10004650 | `+0x568 · rpm · typ+0x78 · masa · 2` wzdłuż Z; przy zdrowiu `+0x98` ≤ 0 (zestrzelony) `typ+0x78 · masa · 0.5` (0x10004650). Uwaga (Etap 46): `+0x98` to zdrowie `NfActor` (zdarzenia 126/132 w `AfVehicle::ProcessEvent`), nie paliwo — paliwo to `+0x400`; wcześniejszy opis „bez paliwa” był błędny, prototyp od początku używał `shot_down` |
| `sqrt(|v|²)·(0.2·rpm + 0.3) + rpm` przy 0x1000387b | wynik tylko na stosie → `vtable+0x90` z próbkami 0x1a/0x1c | parametr dźwięku silnika, nie fizyka |

Pole +0x568 (spada przy zderzeniach, 0x100081dc, wraca losowo 0x10003d36) — od Etapu 211 w porcie; ono tylko zmniejsza ciąg,
więc nie tłumaczy szybszego oryginału. Wpływ `g` na rozbieg policzony z logu prototypu (`g` 0.06–0.17):
0.007·g·v·83 ≤ 0.05 j./s² — za mało.

### Pomiar w oryginale: siatka `grid38` w szybie `entrance_hall`

48 kul r = 2 (x −8…12 co 4, y 3/6/9/12, z 22/26 Godota), log co 0.25 s z prędkością ze skryptu.
Pliki: `work/pomiary/etap38/` (`gen_grid.py`, `grid38.json`, `oatest_grid38.log`, `runs/`). Czas od aktywacji;
prototyp = czas logu − 1.0.

| t [s] | 4.5 | 5.0 | 5.25 | 6.0 | 7.0 | 8.0 | 10.0 | 12.0 | 13.0 | 15.0 |
|---|---|---|---|---|---|---|---|---|---|---|
| oryginał v | 0.42 | 0.86 | 1.13 | 1.90 | 2.39 | 2.84 | 2.45 | 2.87 | 3.04 | 3.10 |
| prototyp v | 0.38 | 0.75 | 1.02 | 1.62 | 2.16 | 2.09 | 2.36 | 2.50 | 2.50 | 2.61 |

Tor w płaszczyźnie z ≈ 25 (x, y): oryginał (12, 1–5) w 8 s → (4, 6) w 11.5–12.5 s → (0, 9) w 13.25–14 s →
(−4, 10.5–12) w 14.5–15.75 s. Prototyp: (10.7, 1.3) w 8 s → (7.0, 3.7) w 10 s → (3.1, 6.1) w 12 s →
(1.0, 7.3) w 13 s → (−3.2, 9.9) w 15 s → (−3.0, 12.4) w 17 s. Do 12 s pozycje zgadzają się w granicach kul
(r = 2). Potem oryginał wznosi się szybciej: y 6 → 12 w ~3 s, prototyp w ~5 s. Prędkość oryginału jest wyższa
o 0.4–0.6 j./s od 8 s, więc ma więcej energii, nie tylko inny kąt.

Wniosek: rozbieżność powstaje na rozbiegu od 4.5 s (silnik „pracuje” w obu w ~4.25 s, wartości w 4.5 s zgodne).
Prototyp przyspiesza o ~15 % wolniej, choć każdy człon łańcucha zgadza się z kodem. **Rozwiązane w Etapie 39:** masa bryły 0.875·m. Test: rozbieg
gracza w oryginale z pełnym gazem (klawisze) i prędkością ze skryptu co 0.25 s, porównany z `--autopilot=accel`
tym samym typem. Etap 23 (Hurricane, pozycje) już wtedy pokazywał oryginał ~8 % szybszy w 7–8 s. Zgodny rozbieg
gracza wskaże AI (gaz lub ster na ziemi przed aktywacją), niezgodny — fizykę.

### Pojazdy jako przeszkody (zmiana)

- `AfVehicle::SetSkin` (AfEngine 0x1001b58e…0x1001b59f) woła na węźle modelu (+0x3d0) `vtable+0x24(1)` =
  `CcSrtNode/CcObject::CreateDynamicBsp(rekurencyjnie)` i `vtable+0x20(1)` = `Unhide`. Sloty z vtable `CcSrtNode`
  w Cc.dll (Hide +0x1c, Unhide +0x20, Create/Enable/DisableDynamicBsp +0x24/+0x28/+0x2c).
- `AfVehicle::EnableBsp` (0x10020550): zdrowie +0x98 > 0 → `EnableDynamicBsp(1)`, inaczej `Disable`;
  `DisableBsp` (0x100205a0) zapamiętuje stan w +0x218. `NfActor::DetectCollisions` otacza zbieranie wielokątów
  wyłączeniem i włączeniem **własnego** BSP (vtable +0x3c / +0x38 aktora) — inaczej bryła trafiałaby siebie.
- Więc każdy pojazd z modelem jest przeszkodą dla zderzeń brył innych pojazdów, wraki nie [kod — wynika z warunków wyżej].
  Odpowiedź na zderzenie jest ta sama co ze ścianą; impulsu dla drugiego pojazdu nie ma (`ActorCollision`,
  vtable +0x74, nie ma wywołania w kodzie).
- Prototyp: `OaAircraft.register_actor_body(węzeł, trójkąty)` — trójkąty wszystkich `MeshInstance3D` modelu
  w układzie węzła aktora (samoloty i jednostki naziemne z `GroundAI`), `set_actor_body_enabled(węzeł, false)`
  przy zniszczeniu. W `collide_obb_cc` własne ciało jest pomijane. Promienie (`trace_world`: sondy, AI, test
  „przez ścianę”) ciał aktorów **nie** widzą — czy oryginał je widzi, nie ustalono.
- Nie przeniesione: zderzenia czołgów z samolotami po stronie czołgu (ruch jednostek naziemnych ma osobny model).

### Portale i pierwszy pokój (bez zmian w prototypie)

- `CcObjPolygon::GetObjectVisible` czyta +0x199 obiektu-właściciela; zmieniają go tylko `Hide`/`Unhide` (vtable).
  W znalezionym kodzie żadna ścieżka nie ukrywa obiektów portali, a widoczność wpływa tylko na przechodzenie przez
  portal. Założenie „wszystkie portale widoczne” jest więc zgodne z kodem [kod — przeszukanie ścieżek ukrywania]. Test, gdyby było trzeba:
  `Hide` na obiekcie portalu ze skryptu misji w kopii i lot przez to przejście.
- `CreateActor` zawsze przekazuje pokój (zdarzenie 114), a gracz dostaje pokój z `AddStartPos`. Przybliżenie
  `room_of` działa tylko po teleportach testów prototypu (`--autopilot=ai`), nie w grze.

## Etap 39 — masa bryły 0.875·m (rozwiązuje wolniejszy rozbieg i wznoszenie) **[kod + pomiar]**

**Kod.** Konstruktor samolotu (AirCraft.type 0x10001f79…0x10002002) buduje bryłę sztywną (+0x238) z trzech części:
`AddMassiveBlock((0.2, 0.055, 0.05), 0.375·m)`, `AddMassiveBlock((0.05, 0.055, 0.15), 0.375·m)` i
`AddMassiveParticle(0, 0, 0.1, 0.125·m)`, gdzie m = +0x3fc. W Cc.dll obie funkcje (0x1002a750, 0x1002a7d0)
**dodają** masę do `CcRigidBody` +0x10 (double, zerowane w konstruktorze 0x1002a6a0 i w AirCraft przy 0x10001f6d).
Masa bryły wynosi więc 0.875·m.
- `CalcAuxiliary` (0x1002ab40): prędkość +0xbc = pęd +0x5c · (1 / +0x10). Tę prędkość czyta `AfVehicle::GetSpeed`
  (+0x2f4, 0x100204f9).
- `StaticCollision` (0x1002b1d1) w odpowiedzi na zderzenie dzieli impuls przez tę samą masę.
- Siły w `Physics` (ciężar, ciąg, stery, sondy) są skalowane pełnym m (+0x3fc).
- Skutek: przyspieszenie i prędkość ustalona są 1/0.875 = 1.143× większe, niż wynika z „siła / m”.
- `AddMassiveBlock` dodaje moment bezwładności m·(y² + z²)/12 (stała 0x1004a6e4 = 1/12) z wymiarami jak w wywołaniu.
  To potwierdza dotychczasowe „pełne wymiary” [kod].

**Prototyp.** `OaAircraft::body_mass() = 0.875·mass_` służy do prędkości (`momentum_ / body_mass()`,
`get/set_velocity`) i do mianownika impulsu w obu odpowiedziach na zderzenie. Siły zostają z `mass_`.

**Pomiar rozbiegu gracza** (Hurricane, sześć stuknięć `x` co 0.25 s; prędkość ze skryptu co 0.25 s;
`work/pomiary/etap39/`). Wyrównanie w chwili v = 1 j./s, bo rozruch i stukanie gazu różnią początek:

| t od v = 1 [s] | 0.39 | 0.64 | 1.14 | 1.39 | 1.89 | 2.14 | 2.39 | 2.64 | 2.89 |
|---|---|---|---|---|---|---|---|---|---|
| oryginał | 1.34 | 1.66 | 2.18 | 2.41 | 2.62 | 2.85 | 2.93 | 3.00 | 3.13 |
| prototyp E38 (masa m) | 1.36 | 1.57 | 2.01 | 2.19 | 2.35 | 2.48 | 2.59 | 2.68 | 2.76 |
| prototyp E39 (0.875·m) | 1.42 | 1.68 | 2.19 | 2.39 | 2.63 | 2.80 | 2.94 | 3.05 | 3.14 |

Po poprawce prototyp zgadza się z oryginałem w granicach ±0.08 j./s. W obu wersjach samolot uderza w drzwi
w tej samej chwili (~2.9 s od v = 1). Oryginał w tym zderzeniu ginie (zdrowie 0), prototyp traci 1 pkt —
**otwarte** (obrażenia od zderzenia przy ~3.1 j./s).

**Fw190 (AI):**
- A (`grid38`, logi co 0.5 s): rozbieg zgodny do 6 s (0.86/0.86, 1.90/1.86). W szybie 13–15 s prędkość
  2.8–3.0 j./s (E38: 2.5–2.6, oryginał 3.0–3.1). Kule: (0, 9) w 14.0–14.5 s (E38 13.5–14.0, oryginał 13.25–14.0);
  (−4, 12) w 16.0–17.0 s, dalej w górę do y 14.4 (E38: 15.5–18 s, zatrzymanie na 12.4 przy 1.8–1.9 j./s;
  oryginał 15.0–15.75 s, potem upper_hall). Tor jest teraz o ~0.5–1 s późniejszy, ale z właściwą energią.
- Po oderwaniu (6.5–7 s) prototyp traci prędkość (2.20 → 2.00), a oryginał nie. To pozostała różnica (oderwanie,
  ster AI na ziemi).
- B (`grid35`): tor zgodny kula po kuli do 15 s, z hamowaniem w 12.5–13 s (oryginał 2.47/2.28, prototyp 2.35/1.93).
  Atak i nurkowanie w 12 s zniknęły.

Test `flight_model_test`: prędkość ustalona 4.54 j./s (dawniej 3.98). To wartość z kodu: 4/0.875 przy dt = 0.012
i 0.994; kryteria testu bez zmian.

## Etap 40 — pola +0x42c…+0x434 to kamera, nie pęd **[kod]**

Od Etapu 36 prototyp przy trafieniu sond 5–7 mnożył pęd przez (1 − |góra_i|)·t. W kodzie (AirCraft 0x10005b3d…,
0x10005916…) mnożone są pola +0x42c, +0x430 i +0x434 pojazdu, a pęd bryły (+0x294) nie jest tam ruszany.
- Konstruktor `AfVehicle` (AfEngine 0x1001aaf5…0x1001ab1f): +0x41c…+0x424 = przesunięcie kamery zza samolotu
  (0.1 w górę, −0.75 w tył), +0x428 = 0.7, +0x42c…+0x434 = 1.
- `AfVehicle::ProcessEvent` 0x1001c743…0x1001c7bf: pozycja kamery (+0x22c, `CcCamera::SetRoom`,
  `CcPosition::SetPosAndTracePortals`) = punkt + przesunięcie·0.7·współczynnik osi. 0x1001cc9d zmniejsza
  współczynnik, gdy kamera trafia w ścianę.
- AirCraft 0x10003dcf…0x10003f0d: współczynniki wracają do 1 o 0.25 na sekundę, a przy zdrowiu ≤ 0
  albo fladze +0x460 są zerowane.
- Odpowiedź na zderzenie (0x100083b3…0x100083df) też odejmuje od nich |Δ| — to także kamera.

Skutek błędu: samolot hamował przed ścianą, zanim dotknęła jej bryła (sondy skośne sięgają 0.85 j.). Rozbieg
gracza w AlliedMission1 kończył się na x = 3.29 zamiast przy drzwiach. Po poprawce: x = 3.489 w 8.5 s (oryginał,
Etap 23: 3.478 w 8.5 s). Uderzenie w drzwi przy 3.18 j./s daje teraz 8 pkt obrażeń w 0.1 s (1–2 na klatkę, wzór
z 0x100083fd). Gracz przeżywa, a w oryginale ginie (zdrowie 0 w ~0.5 s) — **otwarte**.

Prototyp tych współczynników nie odtwarza, bo kamera prototypu jest osobna. `wall_hit` ustawia już tylko licznik
sond +0x5e4 = 50. Test `world_collision_test` sprawdza dla sondy 7 siłę od ściany (prędkość pionowa ze ścianą
i bez niej), a nie gaszenie pędu. Dawne kryterium badało mechanizm, który okazał się kamerą.

## Etap 42 — odpowiedź na zderzenie sprawdzona do końca **[kod]**

Cały łańcuch odpowiedzi na zderzenie w oryginale zgadza się z `collide_obb_cc`:
- `GetCollisionAndBestFree` (Cc.dll 0x10032e10). Oś „normalna trójkąta”: oś = n/|n| (0x1003307b…), punkt kontaktu
  +0x74 = środek OBB + Σ sgn(u_i·n)·h_i·u_i, gdzie sgn(0) = −1 (case 0, 0x100350c5…0x1003529d, stała 0x1004a0d4 = 0).
  +0x68 = jednostkowa oś (0x1003606e).
- AirCraft 0x10007fbb…0x10008143: r = kontakt − środek OBB po przesunięciach (+ R·(+0x334) = 0), n = −(+0x68),
  e = 0.008.
- `StaticCollision` (0x1002b090): j = −(1 + e)·v_rel / (1/m_bryły + n·((I⁻¹(r × n)) × r)).
- `ApplyImpulse` (0x1002ae70, flaga 0): pęd += J, moment pędu += r × J.
- `Cc3Matrix::Invert` (0x1002b4f0) odwraca w miejscu, więc I⁻¹ jest prawdziwą odwrotnością.

Z bezwładności z kodu wynika, że uderzenie narożnikiem OBB jednym impulsem zabiera tylko 0.17–0.84 j./s z 3.2 j./s
(0°: 0.17, 40°: 0.84, 75°: 0.07). Samolot głównie się obraca, a hamuje przez kilka kroków. Tak samo jest
w oryginale, bo wzory są te same.

Pomiar (Etap 41) i Etap 39: ten sam rozbieg gracza kończy się raz śmiercią, raz utratą 1 pkt. Wynik zależy od kąta
podejścia, czyli od chwil stuknięć gazu i skrętu na pasie. Jedno porównanie przebiegów nie rozstrzyga więc
różnicy 8 pkt (prototyp) / 1 pkt (oryginał). Do porównania potrzebny jest ten sam kąt podejścia, np. start gracza
ustawiony skryptem tuż przed drzwiami z zadaną prędkością.

## Pomiar w oryginale (Etap 23)

Kopia robocza gry, `user.ini` kopii uzupełnione o `log oatest` (dziennik konsoli do pliku `oatest`) i
`bind F9 "where"` (polecenie konsoli wypisujące pozycję gracza). Klawisze wysyłane przez `oa_test_mcp` co 250 ms.
AlliedMission1, Hawker Hurricane. Jedna sekwencja xdotool (`--delay 250`, czyli 250 ms na klawisz): F9, sześć
stuknięć `x` (pełna przepustnica), potem F9 co 250 ms. Czas liczony od pierwszego `x`. Prototyp: `--autopilot=accel`
(gaz od t = 0), też Hurricane:

| Czas | Oryginał x | Prototyp x |
|---|---|---|
| 3.5 s | −4.798 | −4.673 |
| 4.5 s | −4.589 | −4.427 |
| 5.5 s | −3.832 | −3.700 |
| 6.0 s | −3.063 | −3.005 |
| 6.5 s | −2.066 | −2.075 |
| 7.0 s | −0.830 | −0.955 |
| 8.0 s | 1.999 | 1.668 |
| 8.5 s | 3.478 (drzwi) | 3.132 |

Wysokość na pasie: stojąc 13.196 / 13.198, w ruchu 13.11 / 13.117 (oryginał / prototyp; sondy od 0.2 nad do
0.12 pod środkiem jak `PhLine`). Pierwszy pomiar (osobne wywołania przytrzymania `x` i serii F9) był przesunięty
o ~0.9 s opóźnienia między wywołaniami narzędzia — do porównań tylko pojedyncza sekwencja.

- Pierwsze ~4 s samolot ledwo się toczy — to rozruch silnika (wyżej). Bez niego prototyp miał po 3 s już 2.2 j./s.
- Prędkość przy drzwiach: oryginał ≈ 2.8 j./s, prototyp ≈ 3.0 j./s.
- Kierunek: z `AddStartPos` o kącie a = 1.642 rad oryginał rusza w stronę (0.9975, 0, −0.071) gry, czyli nos =
  R_y(a)·(+Z) = R_y(a + π)·(−Z) (nos modeli to −Z gry). Odwrócenie znaku kąta dałoby z = +0.071 — pomiar pokazuje
  różnicę dokładnie o π. Skrypty z edytora zapisują `CreateActor(…, PI + a)`, a `AddStartPos(…, a)` bez PI —
  ta sama konwencja „kierunek a ⇒ macierz R_y(a + π)”. Prototyp dodaje więc π **tylko** do kąta pozycji startowej;
  aktorzy z `CreateActor` (czołgi, działka, Fw190) dostają kąt bez zmian.
  **Sprostowanie Etapu 156 [pomiar]:** dla samolotów z `CreateActor` to nie działa — Must1 (AxisMission10, nazwane
  miejsce `(0, 3.055, 0)`, Etap 154) rusza w oryginale wzdłuż R_y(3.055)·(+Z) = (0.09, 0, −1.00), a Fw190 z
  AlliedMission1 (`PI + 1.09`, Etap 33) wzdłuż (−0.89, 0, −0.46) = R_y(kąt)·(+Z); port jechał w obu przypadkach tyłem
  (Must1 wjeżdżał w `mainbox_col` i ginął, Fw190 zawracał na ziemi). Reguła dla samolotów jest wspólna:
  ruch = R_y(kąt)·(+Z) gry dla AddStartPos i CreateActor (zapis „PI + a” to tylko konwencja edytora). Port:
  `create_actor` obraca bryłę samolotu o π wokół jej osi pionowej (`game_basis(rot) · R_y(π)`), gracz i pojedynek
  już bez osobnego +π. Pojazdy naziemne miały to od Etapu 59 (przód = −z węzła). Tor gracza po poprawce zgadza się
  co do setnych (z = 2.597 w oryginale przy x = 3.478, 2.594 w prototypie przy x = 3.523).
- Budowa macierzy w AfEngine (`mission_call`, wbudowane funkcje AFS): `AddStartPos` (przypadek 10) obraca macierz
  jednostkową `RotateByYAxis/X/Z`; `CreateActor` (przypadek 11) wysyła aktorowi zdarzenie 111 z `CcAxisRot` **[kod]**.

## Etap 95 — siódma sonda, „za wysoko”, „w wodzie” **[kod]**

**Siódma sonda** (AirCraft.type 0x10005ba3…0x10005edc). Wektor sondy jest budowany jak w sondach 5 i 6: [esp+0x10],
[esp+0x14], [esp+0x18] = x, y, z, ale y zapisuje `mov [esp+0x18]` PO `push edx` (0x10005c16), czyli do [esp+0x14] sprzed
push. Sonda 5: (0.6, 0, 0.6) (zgodnie z dotychczasowym opisem); sonda 7: (0, 0.75, 0) — wzdłuż osi „góra” bryły. Przy
warunku góra.y < 0 ([esp+0x84]) odcinek idzie więc w stronę ziemi: to „grzbiet” samolotu lecącego na plecach, a nie
nos. Bajt [esp+0x73] = 1 w 0x10005774, zerowany przez trafienie sondy 5 (0x100058f4) i 6 (0x10005b2e).
Trafienie (materiał ≠ 15): k = 12·m·(1 − t)·(n·v) (n — normalna wielokąta, v — prędkość +0x2f4); przy k > 0
ApplyForce(−k·góra, 0.2·przód), ApplyTorqueOnly(0.5·k·przód), kamera `+0x42c…` × (1 − |góra_i|)·t, licznik 50.
Port: `probe_ground` — odcinek (0, 0.75, 0); test `world_collision_test` (podłoga 0.6 pod środkiem, lot na plecach,
opadanie): vy −0.857 z podłogą / −0.891 bez, w locie normalnym bez różnicy.

**Za wysoko / w wodzie** (0x10005ee5…0x100061b6), po sondach:
- IsTooHigh (+0x466): +0x5ec += dt, inaczej przy +0x5ec > 0: +0x5ec −= 2·dt; IsInWater (+0x465): +0x5f0 += dt, inaczej 0.
- +0x5ec > 0: ApplyForce((0, −5ec·m, 0), 0.1·(góra + przód)), pęd x i z := 0 (+0x294, +0x29c), kamera +0x430 = 0;
  inaczej +0x5ec = 0.
- +0x5f0 > 0: ApplyForce((0, +5f0·m, 0), 0.1·(góra + przód)) — wypór w górę świata.
- Flagi (AfEngine 0x1001bcac…0x1001be22): w wodzie i y > linii wody (+0x468) → poza wodą; odcinek od poprzedniego
  położenia: woda (15) → +0x465 = trafienie od przodu ([esp+0xc4] = 0), linia wody = y; bariera (8) → +0x466 =
  trafienie od przodu. Przód wielokąta Cc to strona normalnej; po odbiciu osi z normalna e1×e2 w Godocie ma zwrot
  przeciwny (AxisMission5 frontyard: 268 trójkątów bariery z normalną w górę w Godocie, czyli w dół w oryginale —
  do wnętrza), więc trafienie od przodu ⇔ ruch zgodny z normalną Godota.
- Port: `OaAircraft.in_water` / `too_high` (flagi z `mission_game._check_crashes`), siły w `tick` po `probe_ground`;
  `effects._in_water` czyta flagę samolotu. Test `world_collision_test` (3 nowe sprawdzenia). W przejściu AxisMission5
  samolot AI Hurricane1 przekroczył barierę (28.13 s) i wrócił pod nią po 0.2 s.

## Etap 97 — nagranie lotu w oryginale (`path.dat`) **[pomiar + kod]**

**Procedura w Wine (kopia robocza).** `user.ini` kopii: `log oatest`, `bind F9 "where"`, `bind F10 "missionrestart"`
oraz (Etap 97) `bind F2 "path_record"`, `bind F3 "path_stop_record"`; kopia zapasowa `work/pomiary/etap97/user.ini.przed`.
1. `gra_uruchom`, OK w oknie ustawień (522, 456), Enter w oknie logowania pilota.
2. Menu główne: kursor gry (DirectInput, przyrost kwadratowy) prowadzony przez `gra_mysz` — skok do (100, 100)
   zeruje kursor w rogu, potem cykle „+20, 4 × −5 px” (~30 px kursora na cykl; 7 cykli w X i 10 w Y → „Kampania”),
   klik `ruchy "0,0"`, `przycisk lewy`.
3. Wybór misji: klawiatura działa (tablica 0x401e30: Enter, strzałki) — 10 × Up, Enter (odprawa), Enter (start).
4. Jedna sekwencja `gra_klawisze` co 250 ms: `F2 F9 x×6 F9×40 F3`. Plik `Game\Missions\path.dat` kopii przenieść do
   `work/pomiary/…` (luźny plik przesłoniłby ten z archiwum), dekodować `tools/pathdat.py`.
Po rozbiciu misja kończy się ekranem „Misja przegrana” — Enter = „Powtórka misji”.

Nagranie ma znaczniki czasu gry (0.1 s), więc nie zależy od rozrzutu xdotool (seria F9 bez czasu przesuwała się
o ~0.25 s między przejazdami). Dwa przejazdy (B, C) zgodne do 0.01 j. na rozbiegu i do ~0.1 j. po zderzeniu.

**Porównanie z portem** (`OA_ACCEL_DT=0.1`, `--autopilot=accel`; czas od pierwszego `x`, z portu z odwróconym znakiem):

| t | oryginał x / y / z | port x / y / z |
|---|---|---|
| 0.0 | −4.950 / 13.196 / 3.197 | −4.914 / 13.222 / 3.194 (AddStartPos −4.914 / 13.164 / 3.194) |
| 4.0 | −4.735 / 13.203 / 3.181 | −4.547 / 13.184 / 3.168 |
| 6.0 | −3.059 / 13.213 / 3.062 | −2.885 / 13.190 / 3.049 |
| 7.0 | −0.806 / 13.085 / 2.904 | −0.633 / 13.105 / 2.888 |
| 8.5 | 3.460 / 13.120 / 2.597 (drzwi) | 3.492 / 13.110 / 2.582 (drzwi) |
| 9.5 | 3.495 / 13.258 / 2.590 | 3.620 / 13.877 / 2.544 |
| 11.0 | 2.550 / 13.759 / 2.733 | 3.471 / 15.451 / 2.516 |

- Rozbieg zgodny: drzwi przy 8.5 s w obu, średnio 2.23 (oryginał) i 2.18 j./s (port) między 5.0 a 8.5 s;
  podskoki na pasie (pochylenie ±0.07 rad w 6.5–8.5 s) w obu.
- Stan początkowy różny (R48): przed pierwszym `x` oryginał stał kilka sekund i cofnął się o 0.036 j. od
  AddStartPos (siła sondy 4 ku ogonowi), osiadł na y = 13.196 i stanął; port na postoju (`OA_ACCEL_WAIT=10`) toczy się
  0.027 j. do przodu, potem cofa się ~0.04 j./s bez zatrzymania, y = 13.175 (sonda środka t = 0.777, grawitacja
  0.5456·m równoważona siłami sond). Pochylenie na postoju zgodne (0.033).
- Zderzenie z drzwiami (R47): w oryginale w ciągu 0.1 s odchylenie (`CcAxisRot` y) 1.642 → 2.043 i przechył
  0 → 0.24, potem samolot obraca się (odchylenie 3.08, przechył −1.75 po 3 s), cofa i wolno wznosi. Port (log
  `OA_COLLDBG`): kontakty OBB z drzwiami co krok przez ~0.35 s (prędkość 3.2 → 0.5 j./s, odchylenie drga ±0.04),
  od 8.76 s trafiają sondy 5 i 6 — oba momenty unoszą nos (zamiana argumentów w 5, zwykłe w 6), ciąg pcha samolot
  w górę po drzwiach (nos_y = 1.0 od ~9.5 s).

Pliki: `work/pomiary/etap97/` — `path_b.dat`, `path_c.dat`, `oatest_*.log`, `port_accel*.log`, `port_colldbg.log`,
`porownanie_b.txt`.

## Etap 98 — zderzenie czołowe (R47): łańcuch kątowy sprawdzony, trop normalnej wielokąta **[kod + pomiar]**

**Odczyt obrotu z `path.dat`.** `CcAxisRot` to kąty, nie wektor obrotu: `FromMatrixRot` (Cc 0x1002bb50) przy fladze
+0xc = 0 liczy x, y z wiersza „przód” macierzy przez `FromDirection` (0x1002bb10: x = wzniesienie, y = kurs), z = przechył.
Macierz z kwaternionu (0x1002c310) to Rᵀ — wiersze to osie bryły. W nagraniu: x = wzniesienie nosa (+0.033 na
postoju, jak `nos_y` portu), y = kurs, z = przechył.

**Sprawdzone z kodem — zgodne z portem:**
- `AddMassiveBlock` (0x1002a750): m·(y² + z²)·(1/12) z wymiarami z wywołania; `Invert` (0x1002b4f0, Gauss-Jordan,
  w miejscu, wołany raz w konstruktorze 0x10002013) — I⁻¹ jest prawdziwą odwrotnością;
- `CalcAuxiliary` (0x1002ab20): tensor w świecie Mᵀ·I⁻¹·M = R·I⁻¹·Rᵀ (0x1002b230: wynik = B·A), ω = I⁻¹_świat·L;
- `Derive` (0x1002a8a0): q̇ = ½·(ω ⊗ q) (ω w świecie); `ApplyForce` (0x1002ace0): siła += arg1, moment += arg2 × arg1;
- `StaticCollision` (0x1002b090): v_rel = (v + ω×r)·n, impuls Baraffa jak w porcie; sondy 5/6 — argumenty jak w porcie.

**Pomiar w porcie** (`OA_COLLDBG`, nowe pola `r_bryły`, `ω_bryły`): pierwszy kontakt to narożnik (+x, +y, +z) OBB,
impuls 26.3, ω_y = 12.1 rad/s — zgodnie ze wzorami (dla tego narożnika ω_y ≈ 11 rad/s niezależnie od masy). W kroku
12 ms to 8°, więcej niż kąt podejścia 4°, więc następny kontakt trafia w drugi narożnik — kurs oscyluje. Wynik jest
systematyczny: 8 przesunięć startu gazu (`OA_ACCEL_WAIT` 0–0.6 s) → 8 × pionowa wspinaczka (nos_y ≈ 1).
Oryginał (2 przejazdy): nos w dół (−0.13 → −0.47 rad), kurs +0.4 rad w 0.1 s, potem skręt o ~83°, przechył ~100°.
Przed kontaktem oba mają nos lekko w dół (−0.015 / −0.016) — to nie faza podskoków.

**Uderzana powierzchnia** to ściana `walls_kid` (static_bsp kids_room, trójkąt 480, x = 3.75, materiał 24), nie drzwi
`door_wooden_right_1_3` (osobny obiekt, z ∈ ±1.75). Oryginał wjeżdża dalej (środek x 3.46 → 3.59, czyli OBB poza
płaszczyzną ściany) i w 0.2 s podnosi się o 0.14 j.; port zatrzymuje środek na 3.49.

**Trop (OQ 67).** `GetCollisionAndBestFree` (0x10032e10…0x10033090) w osi normalnej używa **zapisanej normalnej**
wpisu listy (+0x38; wierzchołek +0x14, krawędzie +0x20 / +0x2c): p = n·(v0 − c), test |p| ≤ r, głębokość (r − p)/|n|.
W danych n = e1×e2 w układzie Cc, zgodna z normalnymi siatki (do pokoju), a po odbiciu z w porcie e1×e2 ma zwrot
przeciwny (reguła z Etapu 95). Port liczy więc oś normalnej z przeciwną normalną niż Cc. Przy normalnej Cc oś normalnej
od przodu ściany prawie nie wygrywa (głębokość r + |p|), wygrywa oś bryły, a punkt kontaktu to wierzchołek trójkąta
(daleko od samolotu) — mogłoby to tłumaczyć skręt, podniesienie i przelatywanie Fw190 przez ściany w oryginale.
Eksperyment `OA_CC_NORMAL=1` (odwrócona normalna tylko w `tri_best_axis`): pierwsza reakcja jak w oryginale (nos w dół
−0.27, ~1 s przy ścianie), ale od 9.6 s znów wspinaczka, a rozbieg się rozjeżdża (x przy 8.0 s: 2.28 vs 2.03 oryginał,
2.18 port). Do potwierdzenia: co `PhMesh::GetCollisionList` (0x1002eba0) zapisuje w +0x38 wpisu. Do tego czasu
przełącznik zostaje eksperymentalny (domyślnie wyłączony).

Pliki: `work/pomiary/etap97/port_accel_ccn.log`, `pochylenie_przed_drzwiami.txt`, `path_b.json`.

## Etap 99 — wykrywanie zderzeń samolotu co kilka kroków (licznik +0x414) **[kod + pomiar]**

**Normalna wielokąta — hipoteza z Etapu 98 obalona.** Wpis `PhCollidedPoly` dla wielokąta BSP (Cc 0x1003ac20…0x1003acdb):
+0x14 = v0 (CcBspPoly +0x20), +0x20 / +0x2c = krawędzie, **+0x38 = CcBspPoly +0x8 (n = e1×e2 z danych)**, +0x44 = −n̂.
Odczyt `allied_1.ccf` (`work/pomiary/etap99/bspn.cpp`): ściana kids_room #480 ma n = (+16, 0, 0) — w głąb ściany;
podłogi n w dół. Ładowanie portu (oa_mission.cpp 285–287 i 355–357) zamienia v1↔v2 po odbiciu z, więc n portu ma
zwrot Cc. Przełącznik `OA_CC_NORMAL` usunięty. Opis z Etapu 95 („normalna Godota przeciwna”) był błędny, reguła flag
(ruch·n > 0 = trafienie od przodu = zwykłe trafienie PhLine) jest dobra — poprawiony komentarz w `_check_crashes`.

**Bramka wykrywania (AfEngine `AfVehicle::ProcessEvent`).** W każdym kroku 12 ms (0x1001bc29…0x1001bc79):
licznik +0x414 (uint32) ≠ 0 → += max(1, ftol(|v|²)) (v = `GetSpeed`, vtable+0x54, +0x2f4); = 0 → := 1.
Pojazd naziemny / pływający (vtable +0xec / +0xf0) wykrywa zderzenia co krok; **samolot tylko gdy licznik > 20**
(0x1001bf0f), potem licznik := 0 (0x1001bf2d). W tej samej gałęzi jest odcinek „przez ścianę” (0x1001bfd3) — od pozycji
z początku kroku (kopia +0x278 w 0x1001baba) do pozycji po zderzeniu, czyli tylko ruch z jednego kroku i tylko w krokach
z wykrywaniem. Wpis −10 do +0x414 w odpowiedzi AirCraft (0x1000805b) i tak kasuje zerowanie po wykrywaniu.
Przy 3.2 j./s wykrywanie co 3 kroki (36 ms, ~0.12 j. ruchu), przy 1 j./s co 21 kroków.

**Port.** `OaAircraft::tick`: licznik i bramka przed `collide_obb_cc`; właściwości `detect_counter`, `detect_tick`,
metody `get_detect_seg_a/b/room/seq`. `mission_game._check_crashes` sprawdza „przez ścianę” i flagi wody / bariery tylko
dla nowego odcinka z kroku z wykrywaniem (dawniej co klatkę od poprzedniej klatki). Bez archiwum gry (zderzenia
z fizyki Godota) — bez zmian.

**Pomiar (AlliedMission1, postój 10 s jak w oryginale, `OA_ACCEL_WAIT=10`):**

| t | oryginał x | port bez bramki | port z bramką |
|---|---|---|---|
| 7.5 | 0.56 | 0.42 | 0.50 |
| 8.0 | 2.03 | 1.93 | 2.01 |
| 8.4 | 3.26 | 3.16 | 3.25 |

Zderzenie ze ścianą: pierwsze wykrycie przy wnikaniu 0.07 (oś normalnej, impuls w narożniku — prędkość postępowa
spada tylko 3.26 → 3.03 j./s, samolot się obraca), następne po 4 krokach przy 0.14 — wygrywa oś „góra” bryły (dpos =
h − mn, oś +u, przesunięcie −oś·głębokość: AirCraft 0x10007ee4…0x10007fb5 i Cc 0x10033298… — tak samo jak w porcie),
czyli wypchnięcie w dół przez podłogę → odcinek przecina podłogę → zniszczenie. Przegląd 12 przesunięć startu gazu po
postoju: 9 × zniszczenie przy ścianie, 3 × wspinaczka (`work/pomiary/etap99/przeglad_wait10.txt`). Oryginał: 2/2 przeżył
z nosem w dół (Etap 97); Etap 41 notował w oryginale raz śmierć, raz utratę 1 pkt przy podobnym rozbiegu.
Sprawdzone też: osie OBB z `GetBody` (0x100201a0) to wiersze macierzy kwaternionu (osie bryły), jak w porcie.

Regresja (walkthrough): AlliedMission1/2/3, AxisMission1/5 — sukces, 0 błędów; w AxisMission5 dwa samoloty AI giną
„przez ścianę” w living_room (zgodne z obserwacją, że w oryginale AI przelatuje przez ściany i meble).

## Etap 100 — sondy po kontakcie (+0x5e4 = 250), determinizm oryginału **[kod + pomiar]**

**Licznik sond po kontakcie OBB.** AirCraft.type 0x10008051 — w pętli kontaktów (po `AddPlane` 0x10007fb5
i `CalcAuxiliary` 0x10008045, przed powrotem 0x10008171): `+0x5e4 := 250` (0xfa). Sondy działają, gdy licznik ≥ 50
(−50 i liczenie), więc po każdym kontakcie przez ~5 kolejnych kroków — także skośne sondy ścian 5 i 6, choć samolot jest
w powietrzu. Port miał 250 tylko w komentarzu jako „zabezpieczenie pętli”; teraz `collide_obb_cc` ustawia
`probe_counter_ = 250` przy każdym kontakcie. Obok `+0x414 := −10` (0x1000805b) — bez skutku, bo AfVehicle zeruje
licznik po `DetectCollisions` (0x1001bf2d).

**Lista kontaktów po przesunięciu.** Bufor przy ścianie kids_room ma 28 trójkątów (< 32), więc lista to cały bufor
(z podłogą `floor_kid`, y = 13.0). Wypchnięcie osią „góra” o 0.142 stawia jednak całe OBB pod podłogą (góra ~13.0),
więc podłoga już nie nachodzi — to wynik SAT, nie braku podłogi na liście.

**Oryginał jest deterministyczny.** Przejazd D (gaz 0.5 s później względem F2, `work/pomiary/etap100/path_d.dat`)
pokrywa się z B co do tysięcznych, tylko przesunięty o 0.5 s: po osiadaniu samolot stoi, więc chwila startu nie zmienia
wyniku. Wynik zderzenia w oryginale to jedna trajektoria (przeżycie, nos w dół). Rozrzut portu z Etapu 99 bierze się
z pełznięcia na postoju (R48) — położenie przy starcie gazu zależy od chwili. Port po postoju 10 s (z bramką i sondami):
rozbieg zgodny (x 1.97 / 3.22 przy 8.0 / 8.4 s; oryginał 2.03 / 3.26), po zderzeniu wspinaczka (wzniesienie +1.35 przy
8.8 s; oryginał −0.23). Różnica w chwili kontaktu: port z 0.04 j. mniejszym z (2.58 vs 2.62) — skutek R48.

Regresja: AlliedMission1/2/3, AxisMission1/5 — sukces (AlliedMission1 po 44.82 s jak dotąd); testy kolizji
i modelu lotu — 0 błędów.

## Etap 101 — samolot stoi na `strip_LOD2` (siatki LOD z własnymi kolizjami) **[pomiar + kod]**

**Powierzchnia pod samolotem.** W oryginale każdy poziom LOD to osobny CcObject z własną siatką fizyczną; pas
bazy ma `strip_LOD1` i `strip_LOD2`, a LOD2 leży 0.021 j. wyżej. Wysokość postoju oryginału (13.196) to wysokość
na `strip_LOD2` — także przy `detail_objects 100` (pomiar w Wine), więc kolizja nie zależy od rysowanego LOD-u.
Port konwertował tylko najwyższy LOD i stał na `strip_LOD1` (13.175).

**Zmiana w porcie** [kod/pomiar → projekt własny w realizacji]: modele `static/` konwertowane z `--all-lods`
(104 modele, 2 z niższymi LOD-ami — obie bazy, 37 siatek LOD); nowa klasa `OaLod` (`godot/scripts/lod.gd`) ukrywa
siatki pod węzłem `LODs` i oznacza je metą `lod_col`; zbieranie kolizji świata, ciała aktorów i części zniszczalne
(mission_game, interactives, house_editor) przyjmują ukryte siatki LOD, jeśli ich rodzic jest widoczny. Bez wyjątków
dla misji czy współrzędnych.

**Wynik.** Postój portu: y = 13.197 → 13.196 (oryginał 13.196) ✅. Pełznięcie zostaje: x −4.917 → −5.193 od 1 do 9.9 s
(~0.03 j./s w tył; oryginał stoi) — tarcie spoczynkowe / próg prędkości nadal do ustalenia (OQ 68). Rozbieg po postoju
10 s zgodny (x 1.87 / 3.12 przy 8.0 / 8.4 s; oryginał 2.03 / 3.26 — przesunięcie z pełznięcia, z 2.72 vs 2.71).

**Zderzenie ze ścianą zmieniło wynik** (R47): przy 18.504 s kontakt ze ścianą kids_room (trójkąt 480, normalna +x,
głębokość 0.109); przy następnym takcie wykrywania (18.552 s, bramka +0x414 co 4 kroki) głębokość 0.176 i SAT wybiera
oś krawędziową (u×e, oś ≈ (0.08, 0.997, 0)) zamiast normalnej — korekta −0.175 w y wpycha OBB w podłogę (trójkąty
420/421), a odcinek wykrywania przecina trójkąt 420 → „przejście przez ścianę”, zniszczenie. Wcześniej (Etap 100,
2.1 cm niżej) samolot wspinał się. Oryginał przy tej samej ścianie dochodzi do x 3.59 i odbija nosem w dół bez
zniszczenia. Kolejność osi SAT jest z kodu; znak/wybór osi krawędziowej przy dużej głębokości i kolejność kontaktów
w jednym takcie (0x1003…, `GetCollisionAndBestFree`) — ✅ Etap 102 (SAT 0x10032e10 sprawdzony do końca; przegląd R88, Etap 226).

Regresja: AlliedMission1/2/3, AxisMission1/5 — sukces, 0 błędów skryptu (AxisMission5: 3× „przez ścianę” AI, jak
w Etapie 100); testy kolizji świata i modelu lotu — 0 błędów.

## Etap 102 — wybór osi SAT sprawdzony; odcinek ruchu przed wykrywaniem (blok A) **[kod]**

**Wybór osi i trójkąta (Cc.dll 0x10032e10…0x100360ff).** Funkcja trzyma dwa wyniki: najmniejszą głębokość
(+0x24, start 0x7f7fffff, oś +0x34, wielokąt +0x44 — 0x10036079) i największą (+0x20, oś +0x28, wielokąt +0x40 —
0x10036094). AirCraft (0x10007ed9…0x10007fbb) czyta +0x40 / +0x20 / +0x28, czyli trójkąt o **największej** głębokości —
port tak samo. W trójkącie: oś normalnej, osie bryły u0…u2 (zwrot: r − mn < mx + r → +u, inaczej −u = u·(−1),
stała 0x1004a0f0) i 9 osi krawędziowych L = u_a × e_q z normowaniem 1/|L| (10 × fsqrt) i zwrotem jak dla osi bryły
(dla e1 drugi rzut przez p0 + u_a·n, bo (u×e1)·e2 = u·n). Ten sam porządek i te same reguły co `tri_best_axis`.
Wniosek: korekta osią krawędziową w dół przy ścianie kids_room (Etap 101) jest geometrycznie zgodna z kodem dla
stanu portu w tym takcie — różnica tkwi w stanie przed taktem (położenie / obrót bryły), nie w SAT.

**Blok A (AfVehicle::ProcessEvent 0x1001bc7f…0x1001bed2) — brakował w porcie.** W każdym kroku, po liczniku +0x414
i przed `DetectCollisions` (0x1001bf0f), PhLine od początku kroku (`[esp+0x20]` = kopia +0x278 z 0x1001bad6, przed
EulerODE 0x1001baf5) do +0x278 po całkowaniu, w pokoju sprzed SetPosAndTracePortals, bez portali, z obiektami
dynamicznymi, dwustronnie, bez własnego BSP. Trafienie zwykłego wielokąta (nie obiekt-portal, materiał ≠ 15, ≠ 8):
- +0x414 := 0xfffffff6 (0x1001be27) — bez znaku > 20, więc wykrywanie zderzeń w tym samym kroku;
- +0x278 := start + (+0x278 − start)·t·0.5 (stała 0x1007d1f8 = 0.5).

Woda i bariera ustawiają w tym bloku te same flagi co w bloku B (+0x465 / +0x468, +0x466). Blok B (0x1001bf37…
0x1001c0fb, tylko w kroku z wykrywaniem, po DetectCollisions) daje 100000 obrażeń (0x1001c0cb, 0x47c35000).
Port: `OaAircraft::tick` liczy blok A (cofnięcie + wymuszone wykrywanie); flagi wody / bariery od Etapu 224 także
z odcinka bloku A w każdym kroku (patrz „Etap 224”).

**Wynik.** W zderzeniu AlliedMission1 (postój 10 s) środek samolotu nie przecina ściany — blok A nie działa, wynik
bez zmian (zniszczenie przy 18.58 s, oryginał przeżywa). Blok A zmienia natomiast loty AI: AxisMission5 — Hurricane1
nie ginie już „przez ścianę” po 10 s. Regresja AlliedMission1/2/3, AxisMission1/5 — sukces (czasy sukcesu bez zmian
poza AxisMission5: 91.22 → 101.35 s); testy kolizji świata i modelu lotu — 0 błędów.

## Etap 103 — OBB samolotu obrócony o 45° wokół osi „góra” **[kod + pomiar]**

**GetOBB AirCraft** (vtable +0x50 = 0x10007670; tablica AirCraft 0x1000d4d0 z konstruktora 0x10001ec0): kopia
PhOBB z +0x34c — środek +0x3a8 := +0x278, pokój +0x3b4, półwymiary +0x39c := +0x340, osie +0x370 := macierz
z kwaternionu +0x284…+0x290, a potem `CcMatrixRot::RotateByVector(oś „góra” = wiersz +0x37c, π/4)` (push
0x3f490fdb, import 0x1000d298). Półwymiary: konstruktor 0x10001edb…0x10001f45 — +0x328 = (typ+0xe0·k, 0.06, to samo),
przesunięcie +0x334 = 0, +0x340 = +0x334 + +0x328. Bryła jest więc kwadratem 0.5 × 0.5 (· skala) obróconym o 45°:
narożniki na nosie i ogonie (0.354 od środka) oraz na końcówkach skrzydeł. Port do Etapu 102 miał osie samolotu
bez obrotu — przy czołowym uderzeniu pierwszy trafiał narożnik przy końcówce skrzydła (ramię ~0.35 w bok), więc
impuls głównie obracał samolot (26.5, Δv ≈ 0.23 j./s), a środek wjeżdżał dalej w ścianę. Teraz `collide_obb_cc`
obraca u0 / u2 o 45° wokół u1.

Sprawdzone przy okazji [kod]: pętla kontaktów AirCraft (0x10007920) to slot +0x78 wywoływany z NfActor::DetectCollisions
(0x10026b96…), więc +0x414 := −10 (0x1000805b) i tak zeruje AfVehicle (0x1001bf2d); GetSpeed (0x100204a0) = prędkość
bryły +0x2f4 (zero przy +0x455) — bramka z Etapu 99 bez zmian.

**Wynik (AlliedMission1, postój 10 s).** Samolot przeżywa i zostaje przy ścianie: x 3.41 / 3.51 / 3.58 / 3.54 przy
8.5 / 8.6 / 8.7 / 8.8 s (oryginał 3.46 / 3.59 / 3.47 / 3.53). Dalej różnica: port opuszcza nos do −0.73 rad
(8.6 s), potem podnosi do +0.76 i wznosi się szybciej (y 16.2 przy 12 s; oryginał 14.2, nos −0.2…−0.47).
Przejazdy z postojem 0 / 2 / 4 / 6 / 8 / 12 s: 3 z 6 kończą się zniszczeniem (Etap 99: 9 z 12). Przy postoju 0 s
pierwszy kontakt hamuje do ~1.25 j./s, bramka wykrywa następny kontakt dopiero po 9 krokach (k = ftol(v²) małe),
nos zdąży opaść, a kontakty z podłogą (0.24) i ścianą (0.22) przepychają środek przez ścianę.

**Rachunek ze wzoru z kodu (Etap 42).** Przy osi normalnej punkt kontaktu to c + Σ sgn(u_i·n)·h_i·u_i z sgn(0) = −1 (Etap 42): po
obrocie bryły to nos, górny albo dolny według znaku up·n, czyli pochylenia tuż przed uderzeniem. Port ma przy
8.4 s +0.011 rad, oryginał −0.015 — różnica z rozbiegu (pełznięcie R48 i pochylenie w rozbiegu), a od niej zależy,
czy impuls podnosi, czy opuszcza nos. Następny krok: pochylenie w rozbiegu (8.0 s: oryginał 0.067, port 0.014)
i wysokość w rozbiegu (8.0 s: 13.086 vs 13.113 — po obrocie OBB port jedzie 2.7 cm wyżej).

Regresja AlliedMission1/2/3, AxisMission1/5 — sukces, 0 błędów; testy kolizji świata i modelu lotu — 0 błędów.

## Etap 104 — rozbieg w funkcji x; sondy co 51 kroków po chybieniu; pełznięcie bez mechanizmu zatrzymania **[pomiar + kod]**

**Rozbieg (AlliedMission1, postój 10 s, porównanie przy tym samym x).** Do zjazdu z pasa (x ≈ −3) wysokość ±0.002
i pochylenie ±0.004 zgodne z oryginałem; zjazd z krawędzi pasa (x −3 … −1.25) — port ~0.007 wyżej, potem odbicie
przy x ≈ −1. Różnica powstaje dalej:
- oryginał po odbiciu wznosi się do y 13.122 — koniec sondy środka (13.002) mija podłogę `floor_kid` (13.0);
  bez trafienia licznik +0x5e4 nie jest ustawiany na 50 (0x1000502e), więc sondy liczą się znowu dopiero po
  51 krokach (0.61 s). Samolot opada bez podparcia (13.122 → 13.086 przy stałym pochyleniu −0.006, x 0.25 → 1.75),
  a po 0.59 s (7.40 → 7.99 s) sondy trafiają z t ≈ 0.72 i odbijają go (pochylenie +0.06…0.07);
- port wznosi się po odbiciu tylko do 13.117 — sondy trafiają (t ≈ 0.97), jedzie płasko na 13.113.
Granica to ~5 mm wysokości odbicia; port jest w rozbiegu ~2–5 % szybszy (start 0.03 j. dalej w tył przez pełznięcie,
x +0.09 przy 7.6 s względem startu) i zjeżdża z pasa nieco wyżej. To ten stan decyduje o znaku pochylenia przy
uderzeniu w ścianę (Etap 103). Kod sond, tłumienia i sił jest zgodny — różnica to warunki początkowe (R48).

**Sprawdzone w kodzie [kod].**
- Sondy (AirCraft.type 0x10004ea8…0x10005e75): siła (1 − t)·m (+0x3fc) wzdłuż wiersza 1 macierzy z kwaternionu
  (oś „góra” samolotu, 0x10003f69…0x10004076); sonda środka — `CcRigidBody::ApplyForceOnly` (0x10005028, bez momentu,
  punkt i tak 0), sondy 2–6 — `ApplyForce(siła, punkt, 0)` (import 0x1000d284), siódma — `ApplyTorqueOnly`; każde
  trafienie +0x5e4 := 50 — zgodnie z portem.
- Tłumienie (0x100061be…0x100063d0): na ziemi poprzecznie 0.93 − 0.2·g + 0.01·sterowność, wzdłużnie 0.994 − 0.007·g;
  w powietrzu (g = 0) 0.93 + 0.01·sterowność i 0.994; moment pędu ×0.91 (stałe 0x1000d610…0x1000d61c) — bez progu
  zatrzymania.
- Bramki fizyki AfVehicle (0x1001ba5f…0x1001bab4): +0x49, +0x46c, +0x46d (ustawiane przy pojawieniu się,
  0x1001f8c5 / 0x1001f8cc), +0x455 (cecha klasy — konstruktor 0x100010eb; GetSpeed zwraca wtedy 0), zestrzelony
  > 2000 ms — żadna nie usypia stojącego samolotu.

**Pełznięcie (R48) [rachunek].** Z wzorów portu: nos na postoju +0.033 rad, składowa ciężaru wzdłuż kadłuba
0.5456·sin(0.033) ≈ 0.018·m do tyłu, tłumienie wzdłużne 0.994 − 0.007·g (g ≈ 0.25) → prędkość ustalona
≈ 0.018·0.012 / 0.0078 ≈ 0.028 j./s — dokładnie pełznięcie portu. Oryginał przy tym samym pochyleniu stoi; w kodzie
sił, sond, tłumienia i bramek AfVehicle nie ma mechanizmu, który by to zatrzymał. Do sprawdzenia: kształt pasa
`strip_LOD1/2` pod tylnymi sondami (próg przy x ≈ −4.95), siły silnika na biegu jałowym przy starcie misji.

## Etap 105 — uśpienie pojazdu w spoczynku (licznik +0x458) **[kod + pomiar]**

**Pomiar.** Oryginał na postoju stoi co do 0.0001 j. (x −4.9504 przez 0.6 s), a po pierwszym wciśnięciu gazu najpierw
cofa się z przyspieszeniem ≈ 0.018 j./s² (0.0055 w 0.9 s) — dokładnie tak, jak przewiduje ciężar wzdłuż kadłuba
(Etap 104). Fizyka przed gazem nie działała.

**Kod (AfVehicle::ProcessEvent, AfEngine).**
- Warunek (0x1001c1cf…0x1001c2c3, po Physics vtable +0xb0 i tłumieniu): +0x444 (przepustnica) = 0, +0x440 (jej zmiana)
  = 0, +0x450 = 0, +0x44c (lotki) = 0, +0x448 (ster) = 0 i (na ziemi +0x464 i |+0x2f4|² < 0.03 (0x1007dc68) albo
  jednostka pływająca (vtable +0xf0) i |v|² < 0.08 (0x1007dc64)) → +0x458/+0x45c += dt [ms]; inaczej := 0 (0x1001c2eb).
- Od 2000 ms (0x7d0): `ResetForceAndTorque`, pęd +0x294 i moment pędu +0x2a0 := 0 (0x1001c30d…0x1001c337).
- Na początku kroku (0x1001ba9a…0x1001bab4): licznik ≥ 2000 → skok do 0x1001c3bc — bez całkowania, odcinków, wykrywania
  zderzeń i sił. Ten sam test na początku kroku sił AirCraft (0x10003f49) — wcześniej opisany jako „zestrzelony
  od 2000 ms”.
- Budzenie: obsługa komunikatów kontrolek (0x1001e478…0x1001e531) zapisuje +0x440 / +0x444 / +0x450 / +0x44c / +0x448
  i przy wartości ≠ 0 zeruje licznik; inny komunikat (0x1001e536…0x1001e558) zeruje go zawsze.
- Konstruktor AfVehicle (0x1001aa5b): licznik := 1999 — pojazd zasypia po pierwszym kroku spoczynku.

**Port.** `OaAircraft`: `rest_ms_` (start 1999, także w `reset_motion`), pominięcie kroku przy ≥ 2000, warunek
i zerowanie na końcu kroku (prędkość sprzed tłumienia = +0x2f4 z CalcAuxiliary), budzenie w `set_throttle`,
`set_throttle_input`, `set_elevator`, `set_aileron` przy wartości ≠ 0; `is_resting()`. +0x450 samolot nie używa
[kod: w AirCraft.type przesunięcie +0x450 występuje tylko w kodzie AI (0x100094e2…0x10009d02, indeks wachlarza obiektu
AI), fizyka samolotu go nie czyta]. Pojazdy naziemne / pływające — Etap 106 (`ground_body.gd`, `water_unit.gd`: `_rest`).

**Wynik.** Postój: port cofa się o 0.021 j. i po ~2 s staje (x −4.9353; oryginał 0.036 j., x −4.9504) — pełznięcie
(R48) usunięte. Przejazdy z postojem 4 / 6 / 8 / 12 s są prawie identyczne (9 s po gazie x 3.664 ± 0.001) — jak
deterministyczny oryginał; wszystkie przeżywają uderzenie w ścianę. Postój 0 s (gaz przed uśpieniem) kończy się
zniszczeniem. Po uderzeniu nadal różnica (port: nos −0.69 przy 8.5 s, potem w górę; oryginał w dół) — R47.

Regresja AlliedMission1/2/3, AxisMission1/5 — sukces, 0 błędów; testy kolizji świata i modelu lotu — 0 błędów.

## Etap 148 — ponowny pomiar zderzenia ze ścianą (R47) **[pomiar]**

Port po Etapach 106–147 (`OA_ACCEL_DT=0.1`, `OA_ACCEL_WAIT=10`) a `path_b` z oryginału
(`work/pomiary/etap148/rozbieg_porownanie.txt`): do ściany (x ≈ 3.5) przebieg podobny — zjazd z pasa, odbicie,
lot nad podłogą 13.08…13.12; po uderzeniu oba samoloty odbijają się w tył i wznoszą (oryginał y 14.09, port 14.56
po 2.8 s), ale oryginał opuszcza nos (−0.23 … −0.47 rad), a port go podnosi (+0.3 … +0.65) — różnica R47 bez zmian.
Port w chwili kontaktu ma nos −0.63 (oryginał −0.13) — skok przy pierwszym kontakcie OBB. Czas od gazu porównywalny
tylko przybliżenie (oryginał liczony od pierwszego ruchu).

## Etap 149 — zderzenie ze ścianą: obrót po uderzeniu (R47) **[kod + pomiar]**

**Kod sprawdzony ponownie [kod].** Konstruktor AirCraft (0x10001f79…0x10002013): AddMassiveBlock((0.2, 0.055, 0.05),
0.375·m), AddMassiveBlock((0.05, 0.055, 0.15), 0.375·m) — bez członu Steinera, czynnik 1/12 (Cc 0x1002a750, stała
0x1004a6e4 = 0.08333); AddMassiveParticle(0, 0, 0.1, 0.125·m) (0x1002a7d0); masa bryły 0.875·m; Invert raz — jak
`OaAircraft::set_mass` / `body_mass`.

**Pomiar portu** (`OA_COLLDBG=18.2,19.4`, `work/pomiary/etap149/colldbg*.log`): przed ścianą sondy skośne trafiają ścianę
(t 0.99 → 0.87) i nos rośnie 0.003 → 0.079; pierwszy kontakt OBB (18.372 s) — dolny przedni narożnik
(r = (0.005, −0.066, 0.421)), głębokość 0.068, impuls 286, v_rel −3.34, ω_bryły = (23.8, −14.0, −4.6) rad/s; nos spada
do −0.67 w 0.08 s i wraca do 0 po 0.22 s.

**Porównanie po uderzeniu (kąty z FromDirection jak w `path.dat`; z portu odbity):**

| po kontakcie | oryginał: kurs / przechył / wzniesienie | port |
|---|---|---|
| ~0.25 s | 2.04 / +0.24 / −0.13 | 2.42 / ±0.13 / 0.22 |
| ~0.5 s | 1.95 / −0.38 / −0.27 | 2.96 / ±1.48 / 0.74 |
| ~0.75 s | 1.89 / −0.56 / −0.25 | 3.66 / ±2.01 / 0.67 |

Oryginał zostaje przy ścianie (x 3.5, y 13.22–13.27 przez 1.5 s), obraca się powoli (kurs +0.4, przechył −1.0 w 1.5 s);
port obraca się 3–4× szybciej w kursie i przechyle. Różnica „nos w górę / w dół” z Etapu 148 jest wtórna wobec
szybkości obrotu. Pierwsza oscylacja pochylenia w porcie trwa ~0.22 s — próbkowanie `path.dat` co 0.1 s nie pozwala
porównać samego pierwszego skoku. Do sprawdzenia: wielkość impulsu (oryginał wjeżdża dalej — środek x 3.46 → 3.59,
port zatrzymuje się na 3.49), kolejne kontakty z podłogą w tym samym kroku (18.624 s: ściana i podłoga).

## Etap 107 — AI ginie przy ścianie hangaru (audyt R49) **[kod + pomiar]**

AxisMission10: Must1 (AcMustang) ginie „przez ścianę” 5.28 s po każdym pojawieniu się. Łańcuch (diagnostyka
`przejście przez ścianę` w `mission_game.gd` z odcinkiem, normalną i ciałem; `tests/_ground.gd` z `OA_GROUND_BODIES`
i `OA_GROUND_TREE`):
- samolot stoi na platformie bazy (`GuAllyBase/mainbox/mainbox_col`, góra y ≈ 0.071) i — AI na ziemi
  (0x1000b664…): lotki = bok·100, gaz 100, bez omijania — wjeżdża w ścianę hangaru (`hangar_1`, `hangar_LOD1`);
- przy |v| < 1.41 bramka +0x414 wykrywa zderzenia co 21 kroków, więc samolot wchodzi w ścianę;
- dla ściany wyrastającej z platformy głębokość wzdłuż osi „góra” jest stała: 0.24 − 0.071 = 0.17; gdy wnikanie
  wzdłuż normalnej przekroczy 0.17 (tu 0.16998 przeciw ~0.17), SAT wybiera oś „góra” i spycha samolot przez platformę;
- odcinek B (0x1001bfd3) przecina górę platformy → 100000 obrażeń.

Doświadczenia: `OA_NO_LOD_COL=1` (bez kolizji LOD) — bez zmian (to nie Etap 101); kopia sprzed OBB 45° (`tools/e103pre`)
— bez zmian; `OA_NO_GATE=1` (wykrywanie co krok) — Must1 nie ginie, misja kończy się po 378 s (Etap 75: 277 s).
Sprawdzone [kod]: kontakt AirCraft (vtable +0x78) wołany na samym aktorze wewnątrz DetectCollisions (0x10026b96,
ecx = esi), więc +0x414 := −10 i tak zeruje AfVehicle — bramka portu jest zgodna z kodem. Każdy krok łańcucha jest
z kodu; nie wiadomo, czy w oryginale AI w ogóle wjeżdża w tę ścianę — potrzebny pomiar w Wine (AxisMission10,
wejście do entrance_hall). Bramki nie zmieniam [zasada: bez dostrajania]. `OA_NO_GATE` i `OA_NO_LOD_COL` to
wyłącznie przełączniki diagnostyczne (domyślnie wyłączone).

## Otwarte

Stan po przeglądzie dokumentów (Etap 258):
- ~~Dokładna postać czynników `f`~~ — Etap 163 (OQ 65 ✅, AUDYT R20).
- ~~Kto zapisuje `+0x440/+0x448/+0x44c`~~ — obsługa komunikatów kontrolek AfVehicle 0x1001e478…0x1001e531 (liczby
  całkowite, budzenie — Etapy 105 / 215); joystick — AUDYT R7.
- Weryfikacja w grze: zderzenie czołowe ✅ (R47, Etap 160), postój ✅ (R48, Etap 105), opadanie nosa przy małej
  prędkości ✅ (Etap 158); korkociąg zestrzelonego samolotu — niezmierzony w Wine.

## Etap 116 — rozbicie wraku **[kod]**

AirCraft 0x100039c4…0x10003b15: przy zdrowiu (+0x98) ≤ 0 licznik +0x548 += dt; gdy pojazd jest na ziemi
(`AfVehicle::IsOnGround`) albo licznik przekroczy 15 s (0x1000d5f8) — zdarzenie 0xe3 z instancją FxExplosionAnim
(AfVehicle +0x3e0, konstruktor 0x1001a9ef; w wodzie FxUwExplosionAnim +0x3e4): położenie pojazdu (+0x1a4),
v = (0, −1, 0), R = 1.4. To samo w obsłudze zderzenia 0x10007920…0x10007a90 (zdrowie < 0, +0x460 = 0).
NfActor::Kill (0x10003b15 / 0x10007a90) woła tylko klient (IsServer fałsz) — zniknięcie wraku u serwera idzie inną,
drogą — dawny wniosek → Etap 200 [kod]: NfEventBoolean 0x33 → AfVehicle 0x1001e5e5 → Destroy (0x10020840). Port: `mission_game._wreck_watch` (wcześniej wrak znikał po 2 s).

## Kamera zza pojazdu (Etap 142) [kod]

- NfEngine (konstruktor AfEngine 0x1003fa35): `CcCamera::SetFov(90)` — 90° w poziomie (ogniskowa z połowy szerokości
  okna); odcięcie z pól `+0x104` / `+0x108`. Port: kąt pionowy z ekranu 4:3, 2·atan(3/4) = 73.74°, przy szerszym
  oknie obraz poszerzony w bok [projekt własny: oryginał działał w 640×480].
- `AfVehicle::SetThirdPerson` (0x1001fec0): kamera bez rodzica, w pokoju pojazdu, na położeniu pojazdu + 4 w górę
  (stan początkowy; zaraz nadpisywany).
- W każdym kroku pojazdu (12 ms) (0x1001c469…0x1001c7ea): O = R·(`+0x41c`, 0, `+0x424`) + (0, `+0x420`, 0), w = położenie
  (`+0x278`) + O − kamera; gdy |w|² < |O|² (O lokalne): w ·= (|w| + 0.001)·0.99 (0x1007dc60, 0x1007dc5c);
  kamera += w·`+0x428`·(`+0x42c`, `+0x430`, `+0x434`). Konstruktor AfVehicle (0x1001aaef…0x1001ab1f): `+0x41c` = 0,
  `+0x420` = 0.1, `+0x424` = −0.75, `+0x428` = 0.7, współczynniki osi = 1; AirCraft.type (0x10003dcf…0x10003f0d):
  żywy samolot podnosi je o 0.25·dt do 1, martwy (zdrowie `+0x98` ≤ 0) albo z `+0x460` — 0 (kamera stoi).
- Zasłonięcie (0x1001cd6d…0x1001cf99): PhLine od pojazdu (`+0x1a4`) do kamery — przy trafieniu kamera = pojazd +
  (kamera − pojazd)·t (`+0x3c` PhLine), SetPosAndTracePortals(…, 0.1) i zapis jako nowe położenie kamery.
- Obrót: `CcAxisRot::FromDirection(pojazd − kamera)` (0x1001d016) — bez przechyłu.
- ~~`togglecamera` … pliki gry nie mają takich zmiennych, więc w grze jest jedna kamera~~ — poprawione w Etapie 222:
  silnik sam ustawia zmienne kamer przy starcie NfEngine (0x1003fa4a…0x1003fa9c, wykonanie „set …” w konsoli) [kod]:
  `camera0` = "0.7 0 0.1 -0.75", `camera1` = "0.07 0 0.2 -0.85", `camera2` = "0.7 0 1.8 -0.75",
  `camera_rear` = "0.7 0 0.1 1.0". Polecenia konsoli (rejestracja 0x1003faa4…0x1003fb29): togglecamera (1), camera (2),
  camera_rear (3), firstperson (6), thirdperson (7), zclip_near (8).
  - `camera a b c d` (0x10042480…0x100424f1): a → `+0x428` (krok nadążania), (b, c, d) → `+0x41c` / `+0x420` /
    `+0x424` kamery pojazdu; `camera N` (0x10042414…): tryb `+0x124` = N i wykonanie „camera <camera%d>”; bez argumentu
    — wypis „Camera: speed(…) offset(…)”.
  - `togglecamera` (0x100422c4…0x10042340): tryb + 1; jest „camera%d” → „camera %d”, nie ma → tryb −1 i ponownie
    togglecamera (→ 0). W grze są więc trzy kamery: zwykła, wolna (krok 0.07, 0.2 w górę, 0.85 za) i wysoka (1.8 w górę).
  - `+camera_rear`: klawisz z „+” wykonuje „<polecenie> 1” przy wciśnięciu i „<polecenie> 0” przy puszczeniu
    (Dogfighter.exe 0x4123b6…0x41247a); camera_rear (0x10042501…0x10042566) z argumentem yes / true / 1 (0x1003d990)
    wykonuje „camera <camera_rear>” — kamera 1.0 j. PRZED pojazdem, obrót na pojazd (widok do tyłu); inaczej
    „camera <tryb>” — powrót do bieżącego trybu.
  - Port (mission_game.gd `_camera_cmd`, Etap 222): te same polecenia i wartości domyślne, zmienne z „set” mają
    pierwszeństwo; znak przesunięcia x ~~[do sprawdzenia]~~ — Etap 234 [rachunek z konwencji osi]: węzeł samolotu w porcie
    ma obrót o π (Etap 156), więc B = (M·R·M)·Ry(π): B·ẑ = przód gry (po odbiciu z), B·x̂ = −prawo gry — przesunięcie +x gry
    to −b.x, jak w porcie; i tak wszystkie wartości x w grze = 0 (bez wpływu). Dawny własny widok do tyłu
    (0.9 j. przed samolotem, 0.28 wyżej) usunięty. Zrzut: `work/pomiary/etap222/kamera.png`.
- Pomiar: zrzut z gry w Wine (AlliedMission1, start) a port po zmianie — wielkość i położenie samolotu, drzwi
  i hangaru zgodne (`work/pomiary/etap142/wine_vs_142.png`, kadr 4:3 portu).


Etap 173: odcięcie kamery misji z NfEngine — bliskie +0x104 = 0.25 (konstruktor 0x1003f9cc), dalekie = `view_distance`
(0x1004a2e6 → `zclip_far`; user.ini gry 250, zakres 0…450) [kod]; wcześniej 0.02 / 500 [projekt własny].

## Etap 152 — sterowanie samolotem gracza w oryginale przez pamięć **[kod + pomiar]**
- Wejścia z komunikatów sterowania (AfEngine 0x1001e468…0x1001e531, gdy `+0x460` = 0): `+0x440` = v·0.02/255,
  `+0x444` = v/255, `+0x450` / `+0x44c` / `+0x448` = v·0.043 (v ±32 → ±1.376); wartość zostaje do następnego
  komunikatu, niezerowa zeruje licznik spoczynku `+0x458/+0x45c` [kod]. Zapis tych pól z zewnątrz steruje samolotem.
- `+0x460` = 0 mają też inne samoloty misji (AlliedMission1: drugi AirCraft na podłodze) — gracza trzeba wskazać.
- AlliedMission1, Hurricane, pełny gaz [pomiar `work/pomiary/etap152/`]:
  - oderwanie od pasa samo przy ok. 2 j./s (5.9 s), prędkość w locie do ok. 3.9 j./s;
  - ster wysokości ujemny podnosi nos; na ziemi bez wpływu;
  - lotki ustawiają kąt przechylenia (≈ −0.63 rad na jednostkę w ustalonym stanie, nie prędkość obrotu); na ziemi
    skręcają; przy przechyleniu 0.39 rad kurs zmienia się o 0.48 rad/s (promień ≈ 7.7 j. przy 3.7 j./s).
- Autopilot `oa_test_mcp lot_autopilot` (0.3.1: rozbieg tylko gazem do 2 j./s, lotki = przechylenie_zadane/0.63 + PD,
  prędkość 2.6 j./s przepustnicą): pętla 10 punktów nad pokojem dziecięcym w 40 s (y 14.5–16.5) [pomiar].
- Uderzenie w ścianę z zapisu 100 Hz (rozbieg bez sterów, gaz 0 od 7 s; `e152_znaki_gracz_*.csv`): kontakt przy
  x 3.41 w 8.61 s, p_x 239 → 127 w 30 ms, L_y skok do 6.0, kurs +1.6 rad w 0.36 s, przechylenie −1.17, pochylenie +0.55
  (inne warunki niż przejazd `path.dat` z Etapu 97 — porównanie z portem przy tym samym stanie przed kontaktem: R47).

## Etap 157 — obrót przy małej prędkości na ziemi (R57) **[pomiar]**

- Oryginał, AuJunker86 (AlliedMission4, Junk1, masa 150, prędkość 0.75, sterowność 0.9 — pola `+0x3fc` / `+0x404`
  odczytane z pamięci): przy pełnym sterze w górę (pole `+0x448` = −1.376) i v ≈ 0.87 j./s nos rośnie płynnie
  0.03 → 0.53 rad w ≈ 0.7 s (12.32–13.04 s zapisu), bez skoku pędu i momentu pędu; obrót zaczyna się podczas uniku
  (gaz 0, lotki −1.376) i trwa po powrocie gazu 0.5.
- Port, te same stery: przy 1.0–1.34 j./s nos zostaje na ≈ 0.03 aż do zderzenia ze ścianą.
- Gracz (myśliwiec AM4), gaz 1 i pełny ster w górę od postoju: oryginał i port zgodne (oderwanie ≈ 7.5 s, ≈ 2.2 j./s,
  ≈ 0.7 rad/s).
- Wniosek: brakuje zgodności równowagi momentów na ziemi przy małej prędkości (ciężar przed środkiem masy, sondy, ewentualnie ciąg) — dawny wniosek → Etap 158 [kod]: punkt przyłożenia
  ciężaru przed środkiem masy (krok 3, AirCraft 0x10004410…0x100044c1). Pliki: `work/pomiary/etap157/`.

## Etap 158 — R57 wyjaśnione: obrót Junkersa w holu to sonda skośna przy progu **[kod + pomiar]**

Siły przy małej prędkości na ziemi sprawdzone instrukcja po instrukcji — port zgodny z kodem:
- ciężar z ramieniem (0x10004410…0x100044c1, wyżej krok 3 — teraz [kod]);
- ciąg bez ramienia (0x100045d1…0x1000464e: ApplyForce z punktem (0, 0, 0));
- moment steru wysokości `+0x448·m·f·0.008` (0x100047e9…0x100049af, zestrzelony 0.0008);
- siła boczna na ziemi `m·lotki·c` w punkcie (0, 0, −0.75) (0x10004d60…0x10004e0d).

W zapisie oryginału (Etap 157) Junk1 przez 5–12 s jedzie 1.3–1.57 j./s z pełnym sterem w górę i **nie podnosi nosa**
(nos.y stale 0.029) — tak jak port. Obrót zaczyna się w 12.32 s w (4.01, −30.35) przy kursie (−0.72, −0.70): koniec
skośnej sondy (środek → R·(±0.6, 0, 0.6), sondy 5/6, moment jak od siły s·góra w (±0.2, 0, 0.2)) wypada w x ≈ 3.16,
czyli za pionową ścianką progu x = 3.2 (wys. 0–0.8, z −33.5…−26.8, powierzchnia 2) — siła (1 − t)·m rośnie płynnie
w miarę zbliżania, stąd gładki obrót bez skoku pędu. Port w tym miejscu jedzie ≈ 0.15 j. dalej od progu (koniec sondy
x ≈ 3.35 przy 19–20 s), sonda nie trafia, samolot dojeżdża do ściany z = −33.5. Różnica to więc droga AI na ziemi
(chwile uników, opóźnienie startu), nie fizyka obrotu; skutek uderzenia (pionowe zawieszenie) należy do R47.

## Etap 159 — R47: odpowiedź na uderzenie w ścianę przy tej samej fazie bramki **[kod + pomiar]**

- Przebieg portu z harmonogramem sterów zapisu oryginału `e152_znaki_gracz_*` (AlliedMission1: gaz 1 od 0.01 s,
  ster wysokości 0.7 od 4.01 s, lotki 0.5 od 5.51 s, bez sterów od 6.51 s, gaz 0 od 7.01 s; diagnostyka
  `OA_GCTL="t,gaz,wys,lotki;…"`, zapis co klatkę `OA_AIR_LOG=PLAYER` — `tests/_air_log.gd`, porównanie
  `work/pomiary/etap159/por.py`). Rozbieg do ściany zgodny: pierwszy styk (wzrost pochylenia i przechylenia od sond)
  przy x 3.125 / 3.127 [pomiar].
- Bramka wykrywania `+0x414` ponownie z kodu (AfVehicle 0x1001bc29…0x1001bc79): przy liczniku 0 → 1, inaczej
  += max(1, ftol(|v|²)), v z vtable+0x54 na początku kroku (przed całkowaniem), pomijane w uśpieniu (skok
  0x1001ba9a → 0x1001c3bc) — port zgodny [kod]. Przy ≈ 1.83 j./s wykrywanie co 7 kroków, więc głębokość wejścia
  w ścianę zależy od fazy licznika, czyli od całej historii prędkości od przebudzenia.
- Faza naturalna portu: wykrycie 3 kroki później niż w oryginale (wejście do x 3.509 zamiast 3.445), inna odpowiedź
  (kurs wolniej, wzniesienie wyżej). Faza ustawiona (`OA_AIR_LOG_GATE=8.3,19`): korekta 3.445 → 3.397, y 13.144 —
  jak w oryginale — i przez 0.57 s zapisu oryginału kurs / pochylenie / przechylenie zgodne do ≈ 0.1 rad, położenie
  do 0.04 j. (`work/pomiary/etap159/por_n19.txt`) [pomiar]. Impuls OBB, korekta SAT i sondy po kontakcie dają więc
  tę samą odpowiedź; „obrót 3–4× szybszy” z Etapu 149 to inna faza bramki i inny punkt styku [pomiar: przebiegi Etapu 159].
- Wrażliwość na punkt styku: przebieg z rozbiegiem po 4 s postoju (port cofa się przy postoju o 0.015 j. mniej niż
  oryginał) trafia ścianę 0.04 j. dalej w z — odpowiedź inna (pochylenie 1.07 zamiast 0.55) [pomiar,
  `por_s4.txt`].
- Zostaje: zapis oryginału kończy się 0.57 s po styku; dłuższy zapis z licznikiem `+0x414` — `oa_test_mcp` 0.3.5
  (`pola: ["0x414"]`, wymaga restartu aplikacji Claude).

## Etap 160 — R47 zamknięte: pełny przebieg po uderzeniu przy tej samej fazie bramki **[pomiar]**

- Oryginał (Wine, AlliedMission1, Hurricane, gracz `0x5aa88c0` podany jawnie — autowybór trafił w samolot stojący na
  podłodze), harmonogram sterów jak w Etapie 152, zapis 10 ms przez 16 s z polami `+0x414`, `+0x2f4`, `+0x458`
  (`oa_test_mcp` 0.3.5, `work/pomiary/etap160/e160_uderzenie_*.csv`).
- Licznik `+0x414` w oryginale rośnie co krok o ftol(|v|²) (przy ≈ 1.99 j./s o 3), po przekroczeniu 20 → 0, potem 1 —
  zgodnie z kodem i portem (Etap 159) [pomiar]. `+0x2f4` ≈ 0.98·|p|/m (nie |v| z pędu; znaczenie pola otwarte).
- Dwa przebiegi oryginału z tym samym harmonogramem różnią się: e160 jest ≈ 0.1 j. za e152 (inny moment startu
  silnika względem kroków), wykrycie uderzenia przy x 3.526 zamiast 3.445 — faza bramki w samym oryginale zmienia się
  między przebiegami. Rozbieg portu leży między nimi (do e152: położenie 0.02 j., prędkość 1–2 %).
- Port z fazą dobraną do e160 (`OA_AIR_LOG_GATE=8.3,7`: korekta 3.530 → 3.433, y 13.187, z 1.771; oryginał 3.526 →
  3.441, 13.188, 1.759) przez 7 s po uderzeniu (`por_e160_n7.txt`): wzniesienie do y 13.66 (oryginał 13.60), dryf
  w tył, opadanie i przyziemienie po ≈ 6 s jak w oryginale; pochylenie i przechylenie do ≈ 0.1 rad, x do 0.08 j.; kurs
  po 1 s różni się o 0.15–0.3 rad (z rozchodzi się do 0.29 j. po 7 s).
- Wniosek: wznoszenie i „zawisanie” po uderzeniu to zachowanie oryginału; różnice wcześniejszych etapów wynikały
  z fazy bramki i punktu styku. Zostaje drobna różnica kursu po uderzeniu i ≈ 1 % prędkości po odcięciu gazu
  [pomiar] — bez zmian w porcie.

## Etap 211 — współczynnik ciągu +0x568 **[kod]**

- Ciąg `T = 2·b·rpm·speed·m`, `b` = `+0x568` (konstruktor 0x100021fe: 1.0).
- Spadek (pętla zderzeń 0x10008067…0x100080d6, po pętli 0x100081dc…0x100081fe): dla kontaktów z `c = n·v > 0.9`
  i `c·|v| > 2` (te same co przy obrażeniach, ale poza IsServer) `n++`, `Σ += c⁴`; po pętli `b −= Σ/n · 0.5`.
- Odbudowa w kroku fizyki (0x10003d36…0x10003da5): gdy `b < 1`, `b += rand()·dt·3.0518e-5` (rand MSVCRT 0…32767),
  potem obcięcie do [0, 1]. Średnio +0.5/s, więc po mocnym uderzeniu samolot przez ok. 2 s leci bez ciągu.
- Port: `OaAircraft::thrust_k_` (oba warianty zderzeń), `get_thrust_k()`; rand jako LCG MSVCRT z ziarnem 1, wspólny
  dla wszystkich samolotów [uproszczenie: kolejność wywołań rand inna niż w oryginale]. Wcześniejsze zdanie „prototyp
  pomija +0x568” jest nieaktualne.
- Skutek: regresja 20/20 z nową bazą czasów (PROTOTYPE.md, Etap 211); bot Mustang w łazience A_Clean_Fight wolniejszy
  po otarciach (mediana 1.93 j./s, oryginał 1.67).

## Etap 214 — odcinki lotu oryginału odtworzone w porcie; `+0x84` i znak steru [kod + pomiar]

- `tests/_replay.gd` (`OA_REPLAY`) wstawia do samolotu portu stan z zapisu pamięci oryginału 100 Hz (położenie, macierz,
  pęd, moment pędu, obroty `+0x560`, flagi `+0x564/+0x565`, ciąg `+0x568`, bramka `+0x414`, flaga ziemi `+0x464`, licznik
  sond `+0x5e4`) i prowadzi go sterami z zapisu krokami 12 ms. 14 odcinków po 2.4 s z bota Mustang w łazience: zgodność
  do 0.02–0.21 j. i ≤ 10°, łącznie z uderzeniami w ścianę (AIR_AI.md „Etap 214”).
- Pole `elevator` portu = −`+0x448` (dodatnie = nos w górę); przy danych z oryginału (zapis pamięci, stan sieciowy)
  znak trzeba odwrócić [pomiar].
- Zderzenia ze światem dają obrażenia i spadek ciągu `+0x568` tylko pojazdowi z graczem-właścicielem `NfActor +0x84`
  (0x10007b4e, 0x1000804b, 0x100081e0) [kod]; samoloty AI (boty, samoloty skryptu) mają `+0x84` = 0 [pomiar] —
  port: `OaAircraft.player_owned`. Diagnostyka `OA_COLLDBG`: wiersz „moment” (moment w układzie bryły, vf, f, przechył).

## Etap 219 — kolejność kroku AfVehicle [kod]

AfVehicle::ProcessEvent (AfEngine) w jednym kroku 12 ms: EulerODE (0x1001baf5) → ResetForceAndTorque (0x1001bafd) →
CalcAuxiliary (0x1001bb05) → Physics typu (vtable +0xb4, AirCraft.type 0x10003f40: siły na następny krok, sondy podłoża
z flagą `+0x464`, „za wysoko” / „w wodzie”, tłumienie; wywołanie 0x1001bb49) → odcinek A (0x1001bc7f…) → bramka `+0x414`
i DetectCollisions (0x1001befe / 0x1001bf1e) → SetPosAndTracePortals (0x1001c115) → vtable +0xb0 (AirCraft 0x10002f60)
→ licznik spoczynku (0x1001c1cf…) → AfAI::Refresh (0x1001c453). Physics działa więc na położeniu po całkowaniu, przed
zderzeniem i przed zmianą pokoju; odpowiedź na zderzenie (licznik sond 250, pęd) wpływa na siły dopiero w następnym
kroku. `OaAircraft::tick` liczył siły, sondy i tłumienie po zderzeniu i po `trace_portals` — od Etapu 219 w kolejności
oryginału (prędkość do licznika spoczynku: z CalcAuxiliary po całkowaniu, po zderzeniu przeliczana). Odtworzenia Etapu 214
(zapis B, 7 odcinków po 2.4 s) bez zmian; AI widzi teraz flagę ziemi z chwili jak oryginał (AIR_AI.md „Etap 219”).

## Etap 220 — ziarno MSVCRT rand() [kod]

`OaAircraft` liczy rand() jak MSVCRT (x·214013 + 2531011, (x >> 16) & 0x7fff). Oryginał sieje go raz przy starcie
`srand(timeGetTime())` (Dogfighter.exe 0x41609e), wspólnie dla exe, AfEngine.dll i typów (import `rand` z MSVCRT.dll).
Port: `OaAircraft.msvcrt_srand` — przy starcie misji z zegara, przy `--seed=N` z N (testy, regresja z N = 1 bez zmian);
ziarno przy każdej misji zamiast raz na uruchomienie gry [uproszczenie].
Etap 225 (R81): wszystkie losowania rozgrywki (efekty, dźwięki, znajdźki, AI naziemne / wodne, bronie, pojedynek) biorą
liczby z tego samego ciągu (`OaRand.rand()` / `randf()` = rand()/32767 → `OaAircraft.msvcrt_rand`) zamiast generatora
Godota; poza ciągiem zostają menu, GUID serwera i tło ekranu ładowania. Kolejność wywołań inna niż w oryginale
[uproszczenie]. Regresja 20/20 — nowa baza (PROTOTYPE.md „Etap 225”).

## Etap 224 — flagi wody i bariery z bloku A (R70) [kod]
- AfEngine 0x1001bcac: przed odcinkiem bloku A — w wodzie i y > linia wody (+0x468) → +0x465 = 0. Odcinek
  0x1001bc7f…0x1001bed2: trafienie powierzchni 15 → +0x465 = trafienie od przodu, +0x468 = y; powierzchnia 8 →
  +0x466 = trafienie od przodu. Wykonywane w każdym kroku fizyki, nie tylko w kroku z wykrywaniem.
- Port: `OaAircraft::tick` (oa_aircraft.cpp) robi to samo w odcinku bloku A; nowa właściwość `water_y` (linia wody,
  +0x468). `mission_game._check_crashes` (blok B) ustawia `water_y` przy trafieniu wody; usunięte sprawdzenie
  „wyjścia z wody” raz na klatkę w GDScript (teraz na krok w C++).
- Regresja: patrz PROTOTYPE.md „Etap 224”.

## Etap 256 — pauza: zwalnianie czasu i kamera krążąca (R102) [kod + pomiar Wine]
- NfMission::Pause (AfEngine 0x1002d1a0) ustawia +0x508 (nie w grze sieciowej). NfMission::RefreshCameraFx
  (0x1002c190) w krokach co 9 ms: w pauzie `time_scale` (+0x504) −0.02 na krok do 0, po wznowieniu +0.01 na krok do 1
  („time_scale %f”) — gra zwalnia przez ≈ 0.45 s i rusza przez ≈ 0.9 s.
- W pauzie kamera odczepiona (AfVehicle::SetThirdPerson 0x1001fe70) krąży: przesunięcie +0x4e8 (start (0, 0.1, −2.0),
  0x1002a7ca, nie zerowane) obracane o 0.009 rad na krok wokół osi „góra”, O = x·prawo + z·przód + (0, y, 0) pojazdu,
  d = pojazd + O − kamera, przy |d|² < |O|² d ·= (|d| + 0.001)·0.99, kamera += znak(d)·0.03·f·d² w każdej osi (f
  +0x4f8…+0x500 rośnie o 0.00025 do 1), położenie przez portale bez kolizji; po wznowieniu SetCamera (0x1001ff70).
- Wine (AlliedMission1, menu Esc, zrzuty co 0.5–2 s): kamera patrzy na samolot, widoki drzwi → komoda → wnętrze
  hangaru → ciężarówka [pomiar]. Port: `mission_game._pause_tick` / `_orbit_step` (czas rzeczywisty z zegara, bo delta
  Godota skaluje `time_scale`), w pauzie klawisze nie sterują pojazdem; kolejność widoków zgodna z Wine.
- [uproszczenie] zdarzenie zmniejszające f (NfMission::ProcessEvent 0x1002b646) pominięte; obrót kamery „patrzy na
  pojazd” — z pomiaru (kod obrotu poza RefreshCameraFx).


- Etap 275 (R116) [kod]: w każdej klatce pauzy NfMission::ProcessEvent (zdarzenie 5, AfEngine 0x1002b341…0x1002b6b5)
  traktuje kamerę jako PhSphere r = 0.4 (statyczne i dynamiczne BSP, bez ciała własnego pojazdu; wielokąty z typem
  +0x5c = 0 albo 8 pomijane) i rozwiązuje ją CcConstraint (GetCollisionAndBestFree → AttemptMove → AddPlane);
  współczynniki f (+0x4f8…+0x500) maleją o |Δ| w każdej osi (do 0), potem SetPosAndTracePortals i obrót kamery
  na pojazd. Port: `OaAircraft.pause_camera_push`, `mission_game._pause_cam_push`; pokój kamery liczony z pokoju
  pojazdu przez portale. Test `OA_E275_LOG=1` + Esc (AlliedMission1): kamera utrzymywana nad podłogą, wchodzi do hangaru.

## Etap 277 — korkociąg zestrzelonego samolotu [kod]
AirCraft.type 0x100041c5…0x1000434e (przed gałęzią ziemi): przy zdrowiu ≤ 0 ciężar ×8 (0x1000d660), a gdy ster wysokości
`+0x448` = 0 — ApplyForce(−0.01·m·góra, R·(2, 0, 0)) i ApplyForce(+0.01·m·góra, R·(−4, 0, 0)) (0x1000d65c / 0x1000d658);
siła wypadkowa 0, moment −0.06·m wokół osi „przód” gry (w osiach portu +0.06·m·fwd). Do Etapu 276 port liczył moment tylko
w powietrzu, bez warunku steru, z dodatkowym 0.02·m·up. Zderzenia: 0x7d z (x − 0.98)·50 bez warunku znaku (0x10008441…),
ale kontakty liczone tylko przy c·|v| > 2, więc x = 1 — zawsze 1 pkt na krok [rachunek].
