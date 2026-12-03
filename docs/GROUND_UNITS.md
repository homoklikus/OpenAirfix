# Jednostki naziemne: czołgi, działa, pojazdy (z `GroundUnit.type`)

Źródło: wtyczka `Game/Types/GroundUnit.type` (2001-02-27) oraz klasy AI i działa w `AfEngine.dll` (`AfAI`, `AfCannonAI`,
`AfCannon`, `AfAIrouter`). Opis zachowania do własnej implementacji, a nie kod oryginału.
Oznaczenia: **[kod]** — odczytane z instrukcji; **[wniosek]** — interpretacja do sprawdzenia w grze (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]).

## Typy (`typeCreate` 0x10001000) **[kod]**

| Klasa (konstruktor typu) | Jednostki | Broń |
|---|---|---|
| czołg (0x10008ef0) | GuTiger, GuChurchill, GuShermanMkI | działo `WpGroundCannonAmmo` (obrażenia 9) |
| działko przeciwlotnicze (0x100090f0) | GuM20AA, GuSWS43 | AI czołgu z parametrami działka (Etap 53, `GroundAI` klasa `aa`) |
| stanowisko działa (0x10006580) | GuGunEmplacement | działko `WpCannonAmmoTech3` (obrażenia 15) |
| reflektor (0x100083e0) | GuSearchlight | — |
| pojazd zwykły (0x10001570) | GuTractor88mm, GuRefuellingset1/2, GuAmbulance, GuBoforsTractor, GuFireTender, GuKubelWagen, GuWillysJeep | — |
| inne | GuAirConTower, GuRadartower (0x10005450), GuCoastDefFort (0x10005340), IaSteamEngine (0x100055c0), GuPanzerwerfer (0x100092c0), AuBlimp, AuGrafZeppelin, GuRacerwagen | do rozebrania; AuGrafZeppelin (typ 0x1000abf0, instancja vtable 0x1000e318): zdrowie 500, własna śmierć — Etap 259 niżej; IaSteamEngine — zdrowie 160 (0x100055dc) |

Pojazd zwykły (baza wszystkich) ma na sztywno: masę 100, wytrzymałość 100, paliwo 100, prędkość 100% oraz pole
`+0x74` = 6.0. W przeciwieństwie do samolotów parametry nie różnią się między jednostkami. Bazy GuAllyBase i
GuAxisBase rejestruje sam silnik (`docs/AFS.md`).

## Bazy GuAllyBase / GuAxisBase (Etap 65) **[kod]**

- Rejestracja 0x10027034: typ 0x10001000(db, nazwa, drużyna, eskadra) — GuAllyBase (1, 1990), GuAxisBase (3, 1991).
- Aktor powstaje dla **każdego** węzła CcNull modelu z danymi INS3 tej klasy (0x1002b150) [kod + dane CCF]:

| Model | Aktorzy (węzły INS3) |
|---|---|
| GuAllyBase.ccf (`ally_base`) | tower, radar, hangar_1, firetruck |
| GuAxisBase.ccf (`axis_base`) | truck1, radar, hangar |

- Instancja 0x100010c0: zdrowie +0x98 = **20** (wcześniej w porcie założone 200 dla całej bazy).
- **Pokój aktora bazy (Etap 184)** [kod + pomiar]: klasa bazy dziedziczy po AfVehicle (konstruktor 0x1001a950, wtablica
  0x1007c6c4), ale podmienia GetRoom: 0x10001240 — węzeł `+0x568` (z GetNullByName, 0x73) → CcSrtNode::GetRoom (`+0xf4`),
  bez węzła NULL; pole `+0x204` (pokój węzła pojazdu, AfVehicle::GetRoom 0x10017300) zostaje 0. W AM1 (Wine) węzły
  części (`$uniqueN` — kopie z instancji poziomu, położenia świata) i korzeń instancji (`thirdperson`) mają pokój
  `kids_room` = pokój instancji bazy; szablony modelu (dwie kopie bez rodzica) mają `+0xf4` = 0
  [pomiar `work/pomiary/etap184/nulle.py`]. Port: pokój części = pokój węzła instancji bazy (`_level_room_of`).
- 0x73 (0x1000156d): węzeł aktora = GetNullByName(nazwa). Pierwsze i ∈ 0…9, dla którego w jego poddrzewie jest
  „normal%d” (GetByName dokładnie), wyznacza „broken%d”. Węzeł dymu = GetByName("smoke", przedrostek). W poddrzewie
  „normal%d” są światła „twinkler%d” (FxPersistentLight) i „rotator”. „broken%d” jest ukryty, bez zderzeń.
- 0x7d (0x10001d30): zdrowie −= v. Przy ≤ 0 Kill (vtable+0xdc = 0x10001e50):
  - 0xbb do siebie;
  - FxExplosionAnim w węźle aktora — zdarzenie 0xe3 (pola z 0x100066cc): R = 1.4, v = (0, −1, 0), D = 0 (bez
    obrażeń), fala uderzeniowa (+0x3d = 1), ślad na podłodze, dźwięk Xplo1;
  - komunikat 120 przy zniszczeniu przez swojego;
  - 0x93 (zabity) do skryptów.
  Bez FxMultiExplosion i znajdziek pojazdu.
- 0xbb (0x100019d8):
  - 0x87 do świateł (tryb wybuchu, EFFECTS.md);
  - FxSmoke w węźle dymu;
  - „normal%d” ukryty bez zderzeń, „broken%d” widoczny.
- Skrypty: `TriggerSquadKilled(SQUAD_ALLYBASE, …)` odpala dopiero po zniszczeniu wszystkich aktorów bazy (np.
  AlliedMission2, 3, 7, AxisMission4, 10).
- Port (`mission_game._setup_base`, `_base_break`):
  - hierarchia modelu i węzły INS3 z `extras` modelu (`ccf_parent`, `ins3_class` — ccf2gltf 0.5.0, Etap 67), więc
    działa także bez archiwum gry. Dla starszych konwersji: `OaMission.ccf_tree` i `_ccf_ins3` z archiwum;
  - ciało aktora (register_actor_body) z siatek „normal%d” — 0x73 przypisuje uid całemu poddrzewu węzła aktora
    (vtable+0x50(uid, 1), 0x100015f9), więc trafione wielokąty należą do aktora [kod]; ich statyczne ciała są
    wyłączone;
  - punktacja: zniszczenie przez gracza liczy się jako jednostka naziemna (0x20 → `gukills`), przez swojego — 0x25
    i komunikat 120 (0x10001f96…) [kod; port: `_score_kill`] — każdy aktor bazy osobno.
  - Jeden aktor na cały model tylko wtedy, gdy model nie ma `extras` hierarchii, a archiwum gry jest niedostępne
    [uproszczenie].
- Zrzuty: `work/pomiary/etap65/base_a…c.png` (AxisMission1: radar przed i po zniszczeniu, dym).

## Fizyka jazdy (metoda `Physics`, vtable+0xb4 = 0x10001f30, wspólna dla wszystkich) **[kod]**

Krok stały **25 ms (40 Hz)**, jednostki pływające 33 ms (`docs/FLIGHT_MODEL.md`, „Krok czasu pojazdów”).

**Bryła i siły:**

- Bryła: jeden blok `AddMassiveBlock(2.5·półwymiary modelu, masa)` (`Initialize` 0x10001860).
- Ciężar: `−1.0911·m`, czyli dwa razy więcej niż u samolotu.
- Koła: cztery sondy `PhLine` w narożnikach spodu bryły (±x, −0.98·y, ±z) testowane z BSP.
  Kontakt ustawia flagę „na ziemi”.

**Wejścia:**

| Pole | Znaczenie |
|---|---|
| `+0x444` | gaz −1..1 (ujemny = wstecz), obcięty po dodaniu `+0x440` |
| `+0x44c` | skręt |

**Siły na kołach (Etap 59 — odczyt pełny, poprawia wcześniejszą tabelę)** [kod: 0x10002999…0x1000324d]:

- Sondy: cztery punkty `położenie + (środek + (±hx, −0.98·hy, ±hz))·R`, odcinek 0.02 j. wzdłuż −osi Y bryły
  (0x10002214…0x1000297a); trafienie dowolnej → `+0x464` = na ziemi. Bez kontaktu siły kół nie działają.
- Koła przednie (przód-lewo, przód-prawo), z `v_z` = prędkość wzdłużna środka bryły, `pv` = `GetPointVel` w kole
  w układzie bryły, `k = 0.15·|v_z|·skręt`:
  - skręt (gdy `+0x44c ≠ 0`): `X·k·m` w kole;
  - siła `0.3·m·(−0.5·pv_z·Z + c·pv_y·Y + (2k − 2.75)·pv_x·X)`, `c = −(|2k| + 1.5)` — tarcie boczne zależy
    od znaku skrętu (osłabione przy skręcie w stronę +X), tak jest w kodzie.
- Koła tylne: napęd (gdy gaz ≠ 0) `Z·(+0x404)·m·gaz·0.0034`; siła `0.3·m·(−(1.5 − gaz)·pv_z·Z − 1.5·pv_y·Y
  − 12.75·pv_x·X)` — tarcie boczne −12.75, pionowe −1.5 (wcześniejsza tabela miała je zamienione).
- Całkowanie: `CcODE::EulerODE` z oporem L̇ = τ − 6·L (typ+0x74 = 6, 0x1000192d) — `docs/FLIGHT_MODEL.md`.
- Zderzenie (0x10003a90…0x10003ff0): pętla OBB jak u okrętu (`docs/WATER_UNITS.md`), bez materiałów 15 i 8,
  zawsze `StaticCollision` z e = 0.01.
- Gałąź „poza ziemią” (0x10003256…0x100037cd), wołana, gdy żadna sonda koła nie trafiła **[kod, od Etapu 59]**:
  pięć odcinków `PhLine` po 0.02 j. na zewnątrz bryły — góra `(0, hy, 0)` wzdłuż +Y, boki `(∓hx, 0, 0)` wzdłuż ∓X,
  przód i tył wzdłuż ±Z (punkty `(0, 0, ±hz)`; kierunki = 0.02·wiersze macierzy obrotu: Y → `[esp+0xa0]`, X →
  `+0x16c`, Z → `+0x178` (0x1000253a…0x10002636), sondy kolejno +Y, −X, +X, +Z, −Z — **[kod, Etap 257]**); punkt =
  położenie + R·(wektor + środek `+0x334`), kierunek = `0.02·oś` z macierzy obrotu (`[esp+0xa0]`, `+0x16c`, `+0x178`).
  Trafienie → siła `−m·(prędkość punktu)` w tym punkcie (`ApplyForce`); gdy koniec odcinka leży niżej niż początek
  (`(start − koniec).y > 0`, 0x10003316) — także „na ziemi” `+0x464`. Port: `ground_body.gd::_airborne`.

**Wejścia AI (Etap 59)**: kontrolki AI czołgu i pojazdu (0x10009400 / 0x10004020) — `SetRange(0, ±255)`,
`SetRange(1, ±32)`, `SetRange(3, ±90)`; skręt 100 % → `+0x44c` = 90·0.043 = 3.87 (zdarzenie 101).

**Osie w porcie [kod + rachunek, Etap 59 / 257]**: przód bryły z kodu (Z gry — napęd kół wzdłuż Z) to **−z węzła
w Godot**: port odbija oś z (M = diag(1, 1, −1)), więc R' = M·R·M i kolumna z R' = −M·(oś Z gry). Pomiar: pojazdy z trasą (`AIInitRoute`) w AxisMission7/8 i AlliedMission6/8 stoją do pierwszego punktu
trasy z cos = −1.00 względem +z, a z kamery po stronie +z widać tył Tigera. Oś X bryły = +x węzła.

**Prędkość [pomiar]**: przy pełnym gazie na wprost konwój Tigerów w AxisMission8 jedzie 1.1–1.15 j./s (wynik sił kół
wyżej; wcześniejsze kinematyczne 2.3 j./s było wnioskiem z niepełnego odczytu).

### Szczegóły jazdy (Etap 53) **[kod]**

- **Widoczność punktu trasy** (0x1000a1eb…0x1000a281): `PhLine` z pozycji pojazdu `+0.5` w górę do punktu na tej
  samej wysokości, w pokoju pojazdu (`GetRoom`, vtable+0x68), obiekty statyczne i dynamiczne (`+0x8c`, `+0x8d` = 1).
  Czas zasłonięcia `+0x778` rośnie o `dt`, odsłonięcie zeruje.
- **Zmiana punktu**: gdy odległość `+0x428` jest w (0, 4) (czyli < 2 j.) albo zasłonięcie > 5 s — następny punkt
  (`AIPatrolPoint::GetNext`), a przy zasłonięciu > 5 s — poprzedni (`GetPrev`). Koniec trasy bez pętli →
  `DiscardTask`.
- **Między pokojami**: tylko w trybach 1 i 4 (`+0x304`) i gdy pokój celu różni się od pokoju pojazdu —
  `GetNextLink(pokój, pokój_celu)`.

Jednostki pływające: `docs/WATER_UNITS.md` (Etap 57). Reflektor czeka.

### Flagi odcinków `PhLine` (Etap 59) **[kod]**

Konstruktor `PhLine` (Cc.dll 0x10038bb0) ustawia `+0x34` = 1 (przejście przez portale), `+0x35` = 1 (obiekty
dynamiczne), `+0x36` = 1 (BSP statyczne), `+0x37` = 0 (dwustronnie); `GetBspCollision` 0x10038bd0 sprawdza je
w tej kolejności. W GroundUnit.type:

| Odcinek | Flagi | Port |
|---|---|---|
| sondy kół i sondy „poza ziemią” (`PhLine` 0x100021fa) | `+0x35` = 0 — tylko BSP statyczne, jednostronnie, bez filtra materiałów | `trace_line_flags(…, true, false, true, false)` |
| wachlarz postrzegania (0x10009760) | `+0x34` = !(`+0x308`), `+0x35` = 1, jednostronnie, bez filtra | `trace_line_flags(…, true, true, true, false)` |
| widoczność punktu trasy (0x1000a1eb) | statyczne i dynamiczne, jednostronnie | `trace_world(…, false, true)` |

Do Etapu 59 port używał dla sond i wachlarza odcinków dwustronnych, a wachlarz pomijał materiał 8 (filtr pocisków).
`OaAircraft.trace_line_flags(od, do, pokój, własny węzeł, statyczne, dynamiczne, portale, dwustronnie)` obejmuje
ciała aktorów (dynamiczny BSP pojazdów) z pominięciem własnego.

### AI pojazdu zwykłego (konstruktor 0x10004020) — omijanie i cofanie (Etap 59) **[kod]**

Pojazdy bez działa (klasa `vehicle`: jeep, ciężarówki, ambulans…) mają własną klasę AI. Postrzeganie (0x10004200…
0x10004710) ma te same stałe co czołg (wachlarz 32 promieni po 4 j., w = 0.125·√(hx² + hz²), 11 przegródek od
`+0x42c`). Jazda (0x10004b95…0x10004e50) też jest taka sama: cos ≥ 0.5 → bok·220, inaczej przy odległości 3D
`+0x414` > 2 → ±100 %, a przy ≤ 2 skręt się **nie zmienia**; gaz 100/50. Różni się omijanie (0x10004f48…0x10005133):
- flaga `+0x770` (z poprzedniego myślenia) → gaz −80 %;
- brak przeszkód w obu grupach → flaga 0;
- kandydat c = waga/(d + 1) bliższej grupy; |c| < 5 → flaga 0; inaczej najbliższa d < 0.8 → flaga 1, d > 1.2 →
  flaga 0 (histereza; czołg: przegródka 6 < 0.8 → licznik 1 s);
- d < 2 i c ≠ 0 → skręt c·30 **bez porównania** z bieżącym (czołg: tylko gdy większy co do modułu);
- liczniki `+0x75c`/`+0x758` blokują skręt w jedną stronę, ale w GroundUnit.type nic nie ustawia im wartości > 0.

Port: `ground_ai.gd::_drive`, gałąź `cls.unarmed`.

### AxisMission7: jeep doktora (Etap 59, otwarte)

Trasa doktora (`aDoctorEscapePart2`, 13 punktów) krąży po holu górnym, potem biegnie prosto z `m_aiDoctorpath4`
(12.16, −0.11) do `m_aiDoctorpath5` (−8.35, 14.96) przez stos książek (obiekt z własnym BSP, x 5.5–6.5, z 3.5–4.7).

Pomiar (`OA_TRACK=Doctor`, linia z kursem i `góra.y`; `OA_GU_DRIVE`):
- w ostrych skrętach przy ~1.1 j./s jeep przechyla się do 28° (`góra.y` 0.88–0.96), aż w końcu wywraca się na bok
  (`góra.y` = 0, ok. 180–184 s);
- na boku oś X jest prawie pionowa, więc znak boku do celu losowo skacze, skręt przeskakuje ±100 %, a jeep pełznie
  0.1–0.2 j./s; trasa cofa się o punkt przy zasłonięciu > 5 s i jeep utyka przy ścianie;
- `+0x460` w GroundUnit to flaga „zniszczony” (0x1000b55f, `NfActor::Kill`), nie podnoszenie. Sprostowanie Etapu 155:
  wywrotka nie jest trwała — prostuje ją Update 0x10001a40 (niżej).

Sprawdzone z kodem: przekrój bryły z `CcObject::CalcBox` (Cc 0x10016210: wierzchołki obiektu i dzieci w układzie
modelu, `AfVehicle` 0x1001b5aa…0x1001b5e3 kopiuje półwymiary `+0x340` → `+0x328`, środek `+0x334`), bezwładność
`AddMassiveBlock` m·(y² + z²)/12 z wymiarami 2.5·półwymiary, siły kół, flagi `PhLine`, AI pojazdu zwykłego.
Port daje jeepowi półwymiary 0.097 × 0.103 × 0.228 (rozstaw węższy od wysokości), więc przy bocznym przyspieszeniu
v²/r ≈ 1.2 > 1.09·0.097/0.103 jeep się przewraca. Rozbieżności z kodem nie znalazłem. Wcześniejsze przebiegi (przed
poprawkami flag i AI pojazdu) kończyły się utknięciem przy schodach albo przy stosie książek.
Do sprawdzenia: przekrój jeepa liczony przez `CalcBox` na modelu oryginału (porównanie z AABB konwersji)
i pomiar w oryginale.

**Etap 155 — pomiar w oryginale i prostowanie [kod + pomiar].** Jeep doktora zmierzony w AxisMission7 pod Wine
(odczyt pamięci co 20 ms, `work/pomiary/etap155/e155_jeep*.csv`; czołgi zabite przez zapis zdrowia 1 i strzał,
klucz podniesiony, wytrzymałość jeepa podtrzymywana — skróty pomiaru, nie zmiany gry):
- prędkość jazdy ≈ 1.1–1.3 j./s, na zakrętach 0.5 j./s; przy urnach jeep stoi pod `escapepath4` (−3.76, 0.10), aż
  urny zostaną rozbite; bez ochrony ginie od ostrzału po ≈ 30 s (175 → 0);
- w ≈ 330 s jazdy jeep **pięć razy przewraca się na bok** (góra.y ≈ 0: hol górny przy drzwiach pokoju dzieci
  (9.3, −2.5), (2.4, −2.6), (4.1, −0.1), zjazd po schodach (−8.5, −25.5), hol wejściowy (7.1, −29.4)) i za każdym
  razem **wraca na koła po 6.6–7.2 s**;
- w holu wejściowym jeep ≈ 75 s krąży wokół `doctorpath7` i ≈ 50 s drga pod ścianą (3.65, −33.1), potem dojeżdża do
  `doctorpath8` (27.69, −20.46) w salonie i staje;
- na boku moment pędu dostaje kopnięcie co 1.02 s, |ΔL| = 5.6, 6.5, 7.5, 8.5, 9.5 (rośnie o 1 na sekundę).

Kod: Update pojazdu (vtable+0xb0) = **0x10001a40** — dla pojazdu zwykłego wprost (vtable 0x1000d39c), dla czołgu,
działka i Panzerwerfera przez 0x100092b0 (vtable 0x1000deec, 0x1000e028, 0x1000e164), reflektor przez 0x10008950;
klasy z `+0x455` = 1 (0x10005270, 0x100084d4, 0x1000ad7d) pomijają prostowanie. Po części dźwięku silnika:
- `+0x524` += dt; dalej dopiero od 1 s (potem `+0x524` = 0);
- góra.y = R_yy z kwaternionu `+0x284…+0x290`; |`+0x528` − góra.y| > 0.5 → siła k (`+0x520`) = 9 (konstruktor
  0x100017eb też 9);
- góra.y < 0.8: gdy `IsOnGround` i |L_x|, |L_y|, |L_z| < 0.01·m (`+0x3fc`), moment k·m·0.2 wzdłuż osi Z bryły ze
  znakiem przeciwnym do X.y, a przy |Z.y| > 0.9 wzdłuż osi X; `CcRigidBody::ApplyTorqueOnly` (Cc 0x1002aca0) dodaje
  go do momentu następnego kroku (25 ms) → ΔL = 0.5·k przy m = 100 — zgodne z kopnięciami z pomiaru; liczniki
  spoczynku `+0x458/+0x45c` = 0. Potem k < 50 → k += 2, inaczej k = rand()·0.0012207404 + 9;
- góra.y ≥ 0.8 na ziemi: k > 9 → k −= 2 (nie mniej niż 9); `+0x528` = góra.y.

Port: `ground_body.gd::_righting` (dla czołgu, działka i pojazdu zwykłego — wszystkie bryły z `drives`). Moment do
układu Godota: τ' = −M·τ dla odbicia M = diag(1, 1, −1) [rachunek: moment siły to pseudowektor, τ' = det(M)·M·τ]; test `OA_GU_TIP="Doctor,3,z"` (`tests/_gu_tip.gd`):
jeep położony na bok wraca na koła po ≈ 7 s (oba boki), na przód/tył — przez bok, jak w kodzie (oś X bez znaku).
Port po Etapie 151 nie przewraca jeepa w AxisMission7 (`--seed=1`: najmniejsze góra.y 0.86, dojazd do salonu po
≈ 256 s), więc wynik misji bez zmian; częstsze wywrotki i krążenie w oryginale to różnica jazdy, nie prostowania
(do porównania osobno).

### Przejście przez drzwi dwuskrzydłowe (Etap 59)

AxisMission8: trasa konwoju (`m_aiConvoypath1`) przecina drzwi salonu dokładnie w miejscu styku skrzydeł. Po otwarciu
prawego skrzydła (`TriggerOpen("door_livingroom_entrancehall")`) skrypt wykonuje `aLockLiving`: `DoorLock` bez kolorów
kluczy na **obu** skrzydłach. Zamek działa tylko na drzwiach w spoczynku, więc zamknięte lewe skrzydło zostaje
zamknięte na stałe — `IaDoor::ProjectileCollision` (0x1000f83b…0x1000f864) przy zamku bez wymaganego koloru nic
nie robi **[kod]**. Pomiar z promieniami wachlarza (`OA_GU_RAYS`): wszystkie 32 promienie trafiają lewe skrzydło,
najbliżej przy jego końcu, więc omijanie (bliższa grupa po lewej) skręca w prawo, w zawias — konwój klinuje się przy
ścianie salonu. Promienie przez otwartą połowę przejścia przechodzą (`OA_GAP_RAY`). Omijanie i postrzeganie są tu
zgodne z kodem; w oryginale konwój przejedzie, gdy gracz otworzy oba skrzydła przed prawym. Przejście testowe robi
to samo (`docs/PROTOTYPE.md`).

### Postrzeganie i omijanie (Etap 59) **[kod]**

- Postrzeganie (0x10009750): przegródki zerowane co myślenie; na postoju (|v| ≤ 0.01 w każdej osi) bez promieni.
  Sloty 32 punktów (`+0x5e4`) przesuwane o ruch pojazdu od poprzedniego postrzegania (`+0x76c`). Dwa promienie na
  myślenie: `i = (i + 13) mod 32`, początek `położenie + (i − 16)·w·X + (0, 0.02, 0)`, koniec `+ 4·Z`,
  `w = 0.125·√(hx² + hz²)` (0x100095dc; hx, hz z `PhOBB +0x50/+0x58` pojazdu, czyli półwymiary `+0x340` jak
  w zderzeniu 0x10003c14). Przegródka = `trunc((X·p + 16w)/(32w)·10)` dla `Z·p > 0`, `|X·p| < 16w`,
  wartość = najmniejsze `Z·p`.
- Omijanie (0x1000a6d1…0x1000aa16): grupy przegródek 0–4 (wagi 3, 5, 7, 8, 9) i 5–10 (−9, −8, −7, −5, −3, −3);
  w grupie największe |waga/d|; grupa z d > 8 — waga 0; bliższa grupa daje `waga/(d + 1)`; gdy najbliższa
  przeszkoda < 2, skręt `waga/(d + 1)·30` zastępuje skręt jazdy, jeśli jest większy co do modułu.
- Cofanie: przegródka 6 (`+0x450`) bliżej niż 0.8 → licznik `+0x780` = 1 s; przy liczniku i gazie ≠ 0 gaz = −100
  (czołg, 0x1000a7f2; pojazd zwykły −80).

Etap 58: każdy pojazd z `CreateActor` (także bez AI: GuSearchlight, GuPanzerwerfer, GuCoastDefFort, sterowce) ma
dynamiczny BSP z siatki (`AfVehicle::SetSkin`, AfEngine 0x1001b58e) — trafiają go pociski (`docs/WEAPONS.md`)
i zderza się z nim bryła samolotu.


## Kontrolki AI (`AIControls`, AfEngine 0x10037000–0x10037160) **[kod]**

- `SetValue(k, v)` przyjmuje **procent** obcięty do ±100.
- `GetRelative(k)` mapuje go na zakres kontrolki: `min + (max − min)·(v + 100)/200`.
  Przykład: gaz 100 → +255 → zdarzenie 99 → pole `+0x444` = 1.0.
- Celowniczy ma własne kontrolki (`AfCannonAI+0x8c`), konstruktor 0x10036a52…0x10036a8a: `SetRange(1, −3, 3)`
  (pochylenie), `SetRange(3, −3, 3)` (obrót), `SetRange(5, 0, 1)` (ogień). `GetRelative` daje więc `0.03·procent`:
  obrót = `clamp(dot·140, ±100)·0.03` rad/s (wzmocnienie 4.2 rad/s na jednostkę błędu), potem `AfCannon::SetTurn`
  (0x10021e80) obcina do prędkości działa. Kontrolki trafiają do działa na początku następnego `Refresh`
  (0x10036f40), tylko gdy się zmieniły. **[kod, Etap 34]**
- **Poprawka (Etap 34):** do Etapu 33 prototyp mapował 100 % na 90 rad/s (obrót) i 32 (pochylenie) — zgadnięte.
  Przy myśleniu co 0.07 s wieża przeskakiwała cel o ±5° (cykl graniczny) i trafiała 2–3 razy na 8 strzałów.
  Z zakresem ±3 wieża zbiega do celu (błąd 2.8° od paralaksy wylotu) i trafia 6 razy na 8, jak w Etapie 18.

> **Poprawka (Etap 19):** wcześniejsza wersja tego opisu brała wartości kontrolek za surowe liczby
> (gaz 100/255 ≈ 0.4, prędkość czołgu ≈ 0.4 j./s). Prawidłowo to procenty zakresu.

## Sterowanie przez zdarzenia (`AfVehicle::ProcessEvent`) **[kod]**

| Zdarzenie | Pole | Przeliczenie |
|---|---|---|
| 99 | `+0x444` gaz | wartość/255 |
| 100 | `+0x440` zmiana gazu | wartość·0.02/255 |
| 95 | `+0x448` | wartość·0.043 |
| 101 | `+0x44c` | wartość·0.043 |
| 93 | `+0x450` | wartość·0.043 |

Każde niezerowe sterowanie zeruje `+0x458`/`+0x45c`.
Etap 106 [kod, AfVehicle 0x1001c1cf…0x1001c337]: licznik rośnie tylko na ziemi (+0x464) przy |v|² < 0.03 i bez
sterowania; od 2000 ms pęd i moment pędu := 0; start 1999 ms (konstruktor 0x1001aa5b). Port (`ground_body.gd`,
`_rest`) do Etapu 105 usypiał po 2 s bez sterowania niezależnie od ruchu i kontaktu; od Etapu 224 licznik na krok
(patrz „Etap 224”).

## Implementacja w prototypie (Etap 18)

`godot/scripts/ground_ai.gd` odtwarza dla czołgów i stanowiska działa:

- myślenie co 0.07 s;
- wybór celu (promień `8a + 4`, widoczność, preferencja eskadry, skan po 6);
- celowniczego (sterowanie proporcjonalne, obrót do 2 i 3 rad/s, ograniczenia lufy, próg 0.98, zasięg i odstępy
  jak wyżej);
- strzał pociskiem 10 j./s z rozrzutem ±0.5, obrażenia 9 i 15;
- patrol i jazdę do punktu — od Etapu 59 bryłą z fizyką kół (`godot/scripts/ground_body.gd`), AI daje tylko gaz
  i skręt w procentach kontrolek.

Uproszczenia: graf pokoi przybliżony (patrz `docs/AIR_AI.md`), brak pełnej dynamiki kół i ognia ze wszystkich wylotów jednocześnie.

### Etap 53

- **Klasy** (`GroundAI.classify`): `tank`, `emplacement`, `aa` (GuM20AA, GuSWS43 — AI czołgu, działo 0.2 s / 12 rad/s /
  −1.4137, `WpGroundMGunAmmo` obrażenia 3), `vehicle` (pojazdy zwykłe, GuRadartower, IaSteamEngine — jazda bez
  działa). GuPanzerwerfer, GuCoastDefFort, GuSearchlight — bez AI, jak w oryginale.
- **Linia widzenia** (patrol, wybór celu, wachlarz przeszkód): `PhLine` w świecie BSP z pokoju pojazdu, z portalami
  (`OaAircraft.trace_world`); bez archiwum gry — promień Godota.
- **Router** tylko przy jeździe do punktu (`AISetTargetPos`, tryb 4); patrol jedzie wprost do punktów — jak w kodzie.
- **Pokój pojazdu** śledzony przez portale po każdym kroku bryły (`SetPosAndTracePortals`) — Etap 59.
- ~~Podłoże i ściany — kinematyka~~ — od Etapu 59 bryła CcRigidBody, koła i zderzenie OBB (wyżej).
- Przejście testowe wszystkich 20 misji (`docs/PROTOTYPE.md`) wymagało m.in. jazdy czołgów AM8 po schodach,
  jeepa doktora w AxisMission7 i konwojów do garażu w AxisMission8.

### Testy (2026-11-21)

| Test | Polecenie (w `godot/`) | Wynik |
|---|---|---|
| Wykrycie i ostrzał | `… res://scenes/mission.tscn -- --autopilot=tanks --quit-after=25` | gracz zaparkowany 3 j. od Tiger1 (agresja 0 → wykrywanie do 4 j.): wieża obraca się o ok. 90° w niecałe 2 s, trafienia po 9 pkt co ok. 3 s (odstęp `3·(1−0)+0.05`); przy 5 j. czołg gracza nie widzi |
| Patrol | `… -- --mission=AlliedMission2 --pickup=PuKeyBlue@2 --watch=tiger1 --quit-after=30` | po aktywacji ze skryptu Tiger1 jedzie po 5 punktach trasy w pętli; po poprawce kontrolek ok. 2 j./s, pełna pętla w ok. 16 s |
| Regresja AlliedMission1 | `… -- --autopilot=walkthrough --quit-after=30` | `MISJA ZAKOŃCZONA SUKCESEM` |

Ciekawostka zgodna ze skryptem: zaparkowany w holu gracz zostaje po ostrzeżeniach zniszczony poleceniem `Console("kill")`
z akcji `aDHallEntered` AlliedMission1.

## Etap 224 — licznik spoczynku na krok (R69) [kod]
- AfEngine 0x1001ba9a…0x1001bab4 / 0x1001c2c5…: licznik `+0x458` (int64, ms) rośnie o długość kroku wewnątrz bloku
  fizyki; krok jest pomijany w całości, gdy licznik ≥ 2000 (uśpienie trwa do niezerowego sterowania albo zderzenia).
- Port (`ground_body.gd`): `idle` jako liczba całkowita ms (start 1999), `_rest(dt_ms)` po każdym kroku 25 ms, pętla
  kroków przerywa się, gdy poprzedni krok uśpił ciało (dalsze kroki w tej klatce bez fizyki, akumulator zerowany).
  Wcześniej licznik raz na klatkę [uproszczenie usunięte].

## Etap 250 — reflektor GuSearchlight z kodu (R91 → R99) [kod]

Typ GroundUnit.type (konstruktor instancji 0x10008480, tworzenie 0x10008530, krok 0x10008950):
- działo AfCannon bez amunicji: odstęp 1.0, obrót 2 rad/s, Restrict(pochylenie −2.8274…−0.6283, obrót ±2π)
  (0x100088fb…0x1000893a); AI nie ma (CreateAI 0x10008da0);
- węzeł `beam` (GetByName z pierwszej instancji modelu, 0x100086a9) — gdy to CcObject, `+0x19b` = 0 (bez kolizji);
- czas `+0x540` (int64, ms) startuje od rand(), co krok += ftol(dt·1000), licznik `+0x548` tak samo;
- widoczność promienia: pokój reflektora z flagą `+0x4c` (ciemny — przełącznik IaLightswitch wyłączony, AfEngine
  0x10013674 / 0x100137d5) → `beam` Unhide, inaczej Hide;
- bez celu (`+0x53c` = 0), co ≥ 125 ms: pochylenie = 0.5·sin(0.00054·t), obrót = 0.41·cos(0.000031·t)
  (AfCannon::SetPitch / SetTurn — prędkości) i przegląd aktorów silnika: aktywny, z pojazdem (vtable+0x94), w tym
  samym pokoju, innej drużyny, inny gracz (`+0x10`); p = (położenie reflektora − celu)·Z (Z — trzeci wiersz macierzy
  działa), warunek 0 < p < 9.8 i |d|² − p² < (50·(0.0525 + 0.0803571·p))² → cel `+0x53c` = uid;
- z celem, co krok: d = cel − reflektor; |d|² ≥ 96.04 (9.8²) albo cel martwy → cel porzucony; inaczej d̂,
  pochylenie = 4·(Z.y + d̂.y), obrót = 4·(X·d̂) (X — pierwszy wiersz macierzy działa) — promień świeci wzdłuż −Z.
Port: reflektor bez AI i bez ruchu, promień zawsze widoczny — różnica R99 (AUDYT); znaki osi działa w porcie
(model z odbiciem z) ~~do ustalenia porównaniem w Wine przed przeniesieniem [do sprawdzenia]~~ (→ Etap 251).
**Sprostowanie (Etap 251):** flaga pokoju `+0x4c` = światło **włączone** — IaLightswitch 0xbb / 0xbd ustawia 1
(AfEngine 0x10013618…0x10013674), 0xbc / 0xbe zeruje; reflektor pracuje i świeci tylko w oświetlonym pokoju.

## Etap 251 — reflektor przeniesiony; obrót spoczynkowy węzłów działa (R99) [kod + pomiar Wine]

- Pomiar w Wine (AlliedMission7, `work/pomiary/etap251/wine_reflektor.txt`): przed startem pochylenie −1.72788 = środek
  Restrict (AfCannon::Restrict 0x10021ce0 ustawia SetRotX / SetRotY na (min + max)/2) [kod + pomiar]; pokój kids_room ma
  `+0x4c` = 1 przy włączonym przełączniku; reflektor śledził samolot (`+0x53c`), pochylenie na granicy −2.8274,
  prędkość pochylenia −2 (obcięta) — zgodnie z wzorami Etapu 250.
- AfCannon::Refresh (0x10021770): obrót / pochylenie += dt·prędkość przez SetRotY / SetRotX — kąt zawijany do [−π, π],
  potem obcięty do Restrict (0x10021de0 / 0x10021d40) [kod]; UpdateCcObjects (0x10021c80): cannon0 ← CcAxisRot
  (pochylenie, 0, 0), tower0 ← (0, obrót, 0) — obrót spoczynkowy tych węzłów z CCF znika, dzieci zachowują macierze
  względem niego [kod]; w pamięci macierz świata „beam” = macierz cannon0, lokalna jednostkowa, lampa lokalnie
  = Rb⁻¹·Rl z obrotów CCF [pomiar]. Promień świeci wzdłuż −Z działa (gra), +Z węzła w porcie.
- Port (`ground_ai.gd`):
  - części modelu przepinane pod swój węzeł tower0 / cannon0 według `extras.ccf_parent` (`_attach_parts`), cannon0
    pod tower0, wyloty pod cannon0 — **wcześniej siatki wież i luf wszystkich jednostek naziemnych stały w miejscu**
    (konwersja płaska, obracane były same węzły CcNull);
  - węzły dostają sam obrót działa (bez obrotu spoczynkowego) — GuGunEmplacement (90° w CCF) i GuSearchlight (180°);
  - położenie działa = położenie świata węzła cannon0 (AfCannon::GetPos 0x10021fc0), wcześniej punkt spoczynkowy;
  - reflektor: klasa `searchlight` (obrót 2 rad/s, Restrict, start na środku zakresu, czas od rand()), model obrócony
    o π (0x10008530), krok jak 0x10008950 (`_searchlight`), promień widoczny tylko w oświetlonym pokoju;
  - `mission_game.room_lit` / `is_room_lit` — flaga `+0x4c`: przełączniki poziomu startują włączone (IAOB 01 we
    wszystkich 69), `_set_door` przełącznika ją zmienia.
- Wynik (diagnostyka `OA_SL_DIAG`): promień ku górze (przy pochyleniu −2.8274 wznosi się o 18° jak w grze), kołysanie
  z wzorów; w przejściu testowym AM7 przełącznik kids_room wyłączony w 42.5 s → promienie zgaszone i nieruchome;
  przy postoju Junkersy zostają ≥ 13.9 j. od reflektorów (zasięg 9.8) — bez celu.
- Regresja 20/20 z sukcesem; zmienione czasy: AM4 148.58 → 152.78, AM8 305.03 → 314.30, AxM8 313.62 → 314.32
  (położenie działa i wylotów z obrotem wieży, działa GuGunEmplacement z kodu); reszta identyczna (AxM10 357.72 —
  w paczce czterech misji przekroczony czas rzeczywisty, osobno identyczny).

## Etap 252 — pochylenie startowe działa z Restrict [kod]

- AfCannon::Restrict (0x10021ce0) ustawia pochylenie na środek zakresu: czołg (−0.6283, 0) → −0.314 (GroundUnit.type
  0x10008ed0), działko plot. (−1.4137, 0) → −0.707 (0x100090a0), stanowisko (−π/2, 0) → −π/4 (0x100066bb), obrót 0
  [kod; pomiar dla reflektora w Etapie 251]. Port startował z pochyleniem 0 — `ground_ai.setup`.
- Okręty: zob. WATER_UNITS.md „Etap 252” (siatki wież, obrót spoczynkowy, pochylenie −π/4).
- Regresja 20/20 z sukcesem; nowe czasy: AM4 148.78, AM7 79.88, AM8 293.35, AxM2 88.55, AxM8 313.82, AxM9 412.47,
  AxM10 371.82 (pozostałe bez zmian).

## Etap 259 — śmierć jednostek (R103) **[kod + pomiar Wine]**

- Wszystkie klasy jednostek z GroundUnit.type poza bazą i sterowcem mają w vtable AfVehicle::ProcessEvent i
  AfVehicle::IsAirCraft (sprawdzone wpisy 1 i 0xe4 wszystkich vtable instancji), więc giną w APPLYDAMAGE AfVehicle:
  Kill + Destroy od razu i FxExplosionAnim R = 2 z falą, D = 0 (szczegóły: `docs/EFFECTS.md` „Etap 259”). Port do
  Etapu 258 pokazywał FxMultiExplosion R = 0.4·rozmiar z obrażeniami obszarowymi D = 50.
- Zdrowie typu `+0x48`: domyślnie 100 (GroundUnitType 0x10001585); wyjątki — AuGrafZeppelin 500 (0x1000ac67, w Wine
  500 [pomiar]), IaSteamEngine 160 (0x100055dc). Port: `mission_game.UNIT_HEALTH`.
- **AuGrafZeppelin** ginie własną sekwencją (ProcessEvent 0x1000b400): po 0x7d do zdrowia ≤ 0 — zdrowie 0, AI i działa
  wyłączone; co krok zdrowie −= dt, wybuchy FxExplosionAnim w węzłach `expl0…9` z prawdopodobieństwem rosnącym z
  (0.09·zdrowie)²; od −15 plan „destroyed” zamiast thirdperson (bez kolizji), obrót 0.053 rad/s wokół osi X aktora i
  opadanie 0.1 j./s; poniżej −30 Kill + Destroy (punktacja, znajdźka, „killed” — 30 s po zestrzeleniu). Pomiar w Wine
  (AlliedMission10) zgodny z kodem; port: `_dying_tick`, plan destroyed z `AuGrafZeppelin_destroyed.glb`.
