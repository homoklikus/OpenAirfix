# Pilot AI samolotu (z `AirCraft.type`)

Źródło: klasa pilota w `Game/Types/AirCraft.type` (konstruktor 0x10009440, vtable 0x1000d7c4, pochodna `AfAI`)
oraz `AfAI` w `AfEngine.dll`. Opis zachowania do własnej implementacji.
Oznaczenia: **[kod]** — odczytane z instrukcji; **[wniosek]** — interpretacja do sprawdzenia w grze (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]).

## Parametry (konstruktor) **[kod]**

- Myślenie co **0.1 s** (`+0x340`).
- Kontrolki `AIControls`:

  | Kontrolka | Zakres | Zdarzenie | Znaczenie |
  |---|---|---|---|
  | 0 | ±255 | 99 | gaz |
  | 1 | ±32 | 95 | ster wysokości |
  | 3 | ±32 | 101 | lotki |
  | 5 | 0…1 | — | broń główna |
  | 6 | 0…1 | — | broń dodatkowa |

  `SetValue` przyjmuje **procent** ±100; `GetRelative` mapuje go na zakres kontrolki (`docs/GROUND_UNITS.md`,
  „Kontrolki AI”). Do pola pojazdu trafia: gaz 100 % → 1.0, stery 100 % → ±32·0.043 = ±1.38.
- **Znak steru wysokości:** ujemny = nos w górę, bo wyjście znad podłogi daje wartości ujemne.
- Promień ukończenia zadania „leć do punktu”: **3.0** (`+0x358`).
- Próg prześwitu nad podłogą `+0x44c` = 0.8.
- Bronie dodatkowe ustawiane przez `AISetProperty(1, n)` (0x1000c680):

  | n | Broń |
  |---|---|
  | 2 | rakiety |
  | 3 | bomby |
  | 4 | cewka Tesli |
  | 5 | działo cząsteczkowe |
  | 6 | pocisk samonaprowadzający |
  | 7 | mina |
  | 8 | „bomba A” |
  | inna wartość | działko |

  `AISetProperty(0, b)` ustawia flagę `+0x7c4`: skan celów pomija wrogie samoloty (vtable+0xe4 = IsAirCraft) —
  używają jej tylko bombowce (Junkersy AM4, Bomber1/2 AxM5, jeden samolot AM9) [kod, Etap 216].
  Etap 43: prototyp odpala bronie „powietrzne” trybu 0 (działko, rakiety, pocisk samonaprowadzający) i „naziemne”
  (bomby, miny, bomba A) według reguł z 0x1000acd3…0x1000afdf (`docs/WEAPONS.md`), a od Etapu 44 także tryb 1
  (działo cząsteczkowe, cewka Tesli; licznik `+0x7bc`). Test: `--ai-weapon=N` (każdy samolot AI dostaje broń N z pełnym magazynkiem).
- Szyk: funkcje `Flock`/`Unflock` (0x1000c610/0x1000c650) przyjmują najwyżej 2 skrzydłowych.
  Etap 71 [kod]:
  - Flock: odmowa, gdy prowadzący sam ma prowadzącego (+0x3e4) albo 2 skrzydłowych (+0x3ec); miejsce 1 lub 2
    (+0x3f0/+0x3f1);
  - dołączenie w postrzeganiu (0x1000a19d…0x1000a2d9): aktor widoczny (PhLine; przy +0x308 ten sam pokój), ta sama
    drużyna, mój stopień 2 i jego 3 (`GetRankId` +0x94, ustawiany `SetRank`, zdarzenie 156), nie na ziemi, AI
    przyjmuje → +0x3e4, +0x3e8, licznik +0x7a8 = 10 s; prowadzący w innym pokoju — licznik −= dt, poniżej 0 Unflock;
  - lot (0x1000a5f5…0x1000a7a3), tylko bez zadania: punkt = pozycja prowadzącego − jego oś Z + k·jego oś X
    (k = −2 dla miejsca 1, +2 dla 2), pokój prowadzącego; przy odległości² < 40 i cos(nosy) > 0.8 gaz := GetThrottle
    prowadzącego podany jako procent (0…1 %), kolejne bloki nadpisują kontrolki;
  - AI mają wszystkie pojazdy (tworzone przy zdarzeniach czasu, AfEngine 0x1001b9be), więc skrzydłowi dołączają też do
    gracza — skrypty dają graczowi stopień 3 (`SetRank(GetActorByName(""), 3)`), a skrzydłowym 2.
  Port: `air_ai._perceive_flock`, `_flock`, `_unflock`, punkt w `_fly`; log „szyk: …”.

## Pola `AfAI` ustawiane ze skryptu **[kod]**

| Funkcja | Pole |
|---|---|
| `AISetAggression` | `+0x348` = v/100 |
| `AISetAttackPrio` | `+0x34c` = v/100; **0 = pilot sam nie szuka celów** |
| `AISetPickupPrio` | `+0x350` (AfAI::SetPickupPrio 0x10036880, `fild`/zapis float); **nikt go nie czyta** — poza kopiowaniem pola (0x10004b30, 0x10004ce5) brak odczytu w AfEngine, AirCraft.type i GroundUnit.type (Etap 73) [kod] |
| `AISetStayRoom` | `+0x308` (cele tylko w swoim pokoju) |
| `AISetTargetSquad` | `+0x31c` |
| `AISetWimpy` | `+0x360` |

## Pętla (`Think` 0x10009650)

Co myślenie: macierz pojazdu, potem co 5 myśleń (0.5 s) **postrzeganie** (0x100096c0), potem **lot** (0x1000a370),
na końcu wysłanie kontrolek zdarzeniami.

### Postrzeganie (co 0.5 s) **[kod]**

Postrzeganie (0x100096c0) wywołuje myślenie (0x10009650) z licznikiem `+0x430`: pierwsze w 6. myśleniu, potem co 5.
Gdy wszystkie składowe prędkości są < 0.01, postrzeganie ustawia podłogę 0 i sufit 1 i pomija promienie.
Etap 34 — pełna rekonstrukcja:

- **Podłoga:** odcinek 4 j. w dół, **co 3. postrzeganie** (licznik `+0x7cc`, czyli co 1.5 s); `+0x444` = ułamek do
  trafienia (1 = brak). **Na ziemi (`IsOnGround`) podłoga = 0** przy każdym postrzeganiu.
- **Sufit:** 2 j. w górę, co 3. postrzeganie (licznik `+0x7c8`); `+0x448`.
- **Przeszkody:** **jeden promień na postrzeganie** (co 0.5 s), indeks `i = (i + 21) mod 32` (`+0x450`).
  - Osie: S = oś X bryły (prawe skrzydło), F = oś Z (przód), obie bez składowej pionowej i znormalizowane.
  - Początek: `p + S·(16 − i)·0.7·w + (0, 0.6, 0)`, gdzie `w = +0x440 = 0.1·√(sx² + sz²)`.
  - Kierunek: F obrócony wokół osi Y o `(i − 16)·2π/1024` (`CcCoord3d::RotateByVector`, dla i < 16 w stronę S,
    więc wachlarz się rozchodzi). Długość `8·(1 − |przód.y|)²`.
  - Trafienie (`PhLine::GetBspCollision`, tylko przednie ściany) w wielokąt z `|n.y| < 0.8` jest zapamiętywane
    w slocie `+0x600 + 12·i` jako punkt względem samolotu; brak trafienia zeruje slot.
  - Przegródki (`+0x454`, 11) są liczone od nowa ze **wszystkich 32 slotów**. Sloty są najpierw przesuwane o ruch
    samolotu od poprzedniego postrzegania (`+0x794`), więc pamięć przeszkód zostaje w miejscu w świecie.
  - Slot liczy się, gdy `F·punkt > 0` i `|S·punkt| < 16w`. Przegródka = `⌊(S·punkt + 16w)/(32w)·10⌋`, wartość =
    najmniejsza odległość do przodu.
  - **Wcześniej (Etap 19–33)** prototyp liczył 11 równoległych promieni naraz przy każdym postrzeganiu, bez pamięci,
    a podłogę i sufit co 0.5 s. To było uproszczenie, a nie kod oryginału.
- **Cel** (gdy `+0x34c` > 0 i bez zadania ataku):
  - skan po 2 aktorów na raz;
  - kandydat: pojazd, aktywny, nie on sam, **w odległości < 8**, widoczny, przy `AISetStayRoom` w tym samym pokoju;
  - z drużyny wrogiej: wynik = odległość², eskadra z `AISetTargetSquad` ×0.04.

  Po pełnym obiegu najlepszy trafia do kolejki jako zadanie „atakuj aktora” (0x01100001):
  priorytet `+0x34c`; jako bieżące zadanie trwa 30 s, w kolejce czeka najwyżej 10 s (Etap 216 — wcześniej odwrotnie).
- **Skrzydłowy:** pilot o stopniu 2 dołącza do prowadzącego o stopniu 3 z tej samej drużyny (`Flock`).
  Odczepia się po 10 s w innym pokoju.

### Lot (0x1000a370) **[kod, pełny rozbiór w Etapie 35]**

Jedna funkcja na myślenie (0.1 s). Nie ma osobnych stanów („atak”, „ucieczka”, „wznoszenie”): każde myślenie liczy
stery od zera, kolejne bloki nadpisują kontrolki, a ostatni wygrywa. Pola: `+0x364` kontrolki AI (0 gaz,
1 ster wysokości, 3 lotki, 5 broń główna, 6 broń dodatkowa), `+0x304` tryb zadania, `+0x318` cel, `+0x320` punkt
celu, `+0x32c` jego pokój, `+0x438` odległość² do punktu, `+0x43c` jej część pozioma.

1. **Wartości domyślne** (0x1000a370…0x1000a4a0): stery 0, gaz 100, bronie −100. Liczniki maleją o dt: `+0x7b8`
   (seria), `+0x7b4`, `+0x7bc`, `+0x7c0` (bronie dodatkowe).
2. **Skrzydłowy** (`+0x3e4`, tylko bez zadania): punkt = pozycja prowadzącego + przesunięcie; gdy bliżej niż √40
   i lecą w tę samą stronę (cos > 0.8), gaz = gaz prowadzącego.
3. **Cel** (`+0x318`, 0x1000a5b0…0x1000b03f):
   - punkt celowania = pozycja celu + prędkość celu · (odległość · 0.1);
   - dalej tylko przy odległości² < 256: linia widzenia `PhLine` (zasłania wielokąt przy t ≤ 0.95, chyba że należy
     do celu); nie na ziemi;
   - ogień z broni głównej, gdy `cos(nos, punkt) > 0.96` i `+0x7b8 ≤ 0`; potem `+0x7b8 −= 1 − agresja`, a przy
     ≤ −2 zmiana znaku (przerwa);
   - bronie dodatkowe (mina z tyłu przy cos > 0.55 i odległości² < 36, bomba, rakieta) — poza zakresem prototypu;
   - `+0x434` = cel jest samolotem (vtable+0xe4 = IsAirCraft, AirCraft 0x10002b60 → 1; bez warunku „w locie”, Etap 216)
     i nadlatuje: cos(prędkość celu, p − punkt) > 0.4.
   - Cel zniknął → zadanie porzucone, punkt wyzerowany.
4. **Patrol** (tryb 3): następny punkt, gdy `0 < +0x43c < 9` albo punkt zasłonięty dłużej niż 3 s.
5. **Przejście do innego pokoju** (tryby 1 i 4 oraz skrzydłowy, 0x1000b2a0…0x1000b5a8): `AfAIrouter::GetNextLink`.
   D = oś przejścia·1.5 zwrócona ku samolotowi. Celem jest punkt **przed** przejściem (`lp + D`), a punkt **za** nim
   (`lp − D`) dopiero gdy samolot leży na osi (|cos(p − (lp − D), oś)| > 0.9) albo jest bliżej niż 4 j. od punktu
   przed przejściem. Znacznik „nawigacja” wyłącza dalej cięcie gazu przy przeszkodzie i (przy punkcie bliżej niż
   10 j.) ochronę podłogi i sufitu.
6. **Brak punktu:** gaz 50, stery 0 (`+0x438 = +0x43c = 0`).
7. **Na ziemi** (0x1000b664…0x1000b865): lotki = `bok·100`, a przy celu z tyłu i odległości² > 100 pełne ±100;
   ster +100 i gaz 100, gdy punkt jest wyżej albo niżej o ponad 0.5.
8. **W powietrzu** (0x1000b8a0…0x1000be2e). `bok` = prawe skrzydło · kierunek poziomy, `przód` = nos poziomy ·
   kierunek poziomy, `cos3` = nos · kierunek 3D. Próg „blisko z tyłu” = 36 przy ataku (tryb 1 bez nawigacji),
   inaczej 64.
   - Cel z przodu (`przód > 0` lub `cos3 > 0`): gdy `+0x43c ≤ (2·|bok|)²` (cel tuż obok/pod samolotem) i nie
     `+0x434` → `bok = −bok` (odwrócenie skrętu).
   - Cel z tyłu: `+0x43c` > próg lub `+0x434` → pełny skręt ±1 i gaz 100; inaczej `bok = −bok·|bok|`.
   - Lotki = `(1 − |nos.y|)·bok·130`.
   - **Ster wysokości** (gdy `przód > 0.2` lub `cos3 > 0.2`, 0x1000bab8…0x1000bb36):
     `|poziom(kier)·poziom(nos) + kier.y·nos.y| · 130`, ze znakiem minus (nos w górę), gdy `nos.y < kier.y`, i
     odwróconym przy `góra.y < 0`. Wartość to |cos różnicy pochyleń|, więc prawie zawsze ±130 → ±100 —
     **pełne wychylenie, a nie sterowanie proporcjonalne** (do Etapu 34 prototyp miał `−Δkąt·130`).
   - Gaz = `90 + 10·cos3` (przy `cos3 > 0`), inaczej 90; poza atakiem tylko, gdy gaz wciąż wynosi 100.
9. **Wyrównywanie:** gdy ster wysokości = 0 → `|nos.y|·nos.y·200`.
10. **Unik przed przeszkodą** (0x1000beb0…0x1000c31f), pomijany na ziemi przy |v|² ≤ 1:
    - grupa lewa (przegródki 0–4, wagi 3, 5, 7, 8, 9) i prawa (5–10, wagi −9, −8, −7, −5, −3, −3); w każdej najbliższa;
      odległość > 12 → waga 0;
    - `+0x7ac` zapamiętuje stronę: > 0 → tylko grupa lewa, < 0 → tylko prawa; po 1 s bez przeszkód (`+0x7a4`) zero;
    - `d` = bliższa z grup; **gaz = `d·4`, gdy brak zadania, cel dalej niż 4 j. w poziomie albo d < 1.5** (tylko bez
      nawigacji i przy |nos.y| < 0.5);
    - skręt `waga/(d + 1)` z bliższej grupy, gdy brak zadania, cel dalej niż 4 j. albo d < 3.5; lotki = skręt·120;
    - przy `|(d + 1)·skręt| ≤ 5` i d < 3 → `+0x7ac` = skręt. Liczniki `+0x780/+0x784` są ustawiane i zmniejszane,
      ale nie wpływają na stery (wcześniejszy prototyp odwracał nimi skręt — bez podstaw).
11. **Sufit i podłoga** (0x1000c325…0x1000c40c; pominięte przy nawigacji z punktem bliżej niż 10 j.):
    - sufit `t < 0.9` i `nos.y > −0.3` → ster `(0.9 − t)·150` (nos w dół);
    - podłoga: `t < 0.24` **albo (`t < 0.8` i nos.y > 0)**, oraz `nos.y < 0.45` → ster `−(0.8 − t)/0.8·180`.
      Do Etapu 34 prototyp miał tu `nos.y ≤ 0` (odwrotnie). Podłoga jest próbkowana co 1.5 s, więc stara wartość
      (np. 0.44) trzyma samolot we wznoszeniu przy nosie w górę, aż nos przekroczy 0.45 albo przyjdzie nowa próbka.

**Agresja** (`+0x348`) wpływa tylko na serie ognia (wyżej) i odstępy broni dodatkowych; toru nie zmienia.

**Etap 37 — geometria promieni [kod].** Promienie postrzegania (`PhLine`, 0x10009832/0x100098e2/0x10009c0c,
0x1000aa52, 0x1000b124) startują w pokoju samolotu z domyślnymi flagami (portale, obiekty dynamiczne, jednostronnie;
w jednym miejscu 0x10009a47 bez portali) i **nie filtrują materiałów** — bariera (8) i woda (15) zasłaniają widok,
choć samolot przez nie przelatuje. Prototyp w trybie danych BSP używa `OaAircraft.trace_world` (`air_ai.gd::_ray_hit`).

## Implementacja w prototypie (Etap 19)

`godot/scripts/air_ai.gd`: myślenie co 0.1 s, postrzeganie co 0.5 s (podłoga, sufit, wachlarz przeszkód, skan celów
w promieniu 8), atak z wyprzedzeniem, serie ognia zależne od agresji, wyrównywanie, unik przed przeszkodami,
podłoga i sufit, patrol, rozbieg.

Przeliczenie na `OaAircraft`:

- lotki = procent/100 · 32 · 0.043, obcięte do ±1;
- ster wysokości = −(to samo), bo u nas dodatni = nos w górę;
- gaz = procent/100.

**Graf pokoi** — patrz sekcja „Graf pokoi (`AfAIrouter`)” niżej.

Uproszczenia:

- ~~bez szyku~~ — szyk od Etapu 71;
- bez broni dodatkowych (prototyp ma tylko karabin);
- ~~przeszkody próbkowane 11 równoległymi promieniami~~ — od Etapu 34 wachlarz jak w oryginale (wyżej); półwymiary
  OBB w `w` to [hipoteza] (0.25·skala, jak w kolizji);
- zadania ze skryptu (`AISetTargetActor`) mają pierwszeństwo przed własnym wyborem celu;
- samolot, który utknie (prędkość < 0.2 przez 3 s), staje na kołach i startuje od nowa — tego nie ma w oryginale.
  **Od Etapu 34 tylko diagnostycznie: `OA_UNSTICK=1`, domyślnie wyłączone.**
- `AIActivate` nie ustawia już gazu 1.0 (Etap 34). Gaz ustawia pilot przy pierwszej aktualizacji. Wcześniej
  `AIActivate` w `AlliedMission1_setup.afs` i `AIDeactivate` zaraz potem zostawiały nieaktywnemu Fw190 włączony
  silnik: samolot toczył się przez hol do ściany i dostawał obrażenia (6.45 s w teście czołgów).

### Testy (2026-11-21)

| Test | Wynik |
|---|---|
| `--autopilot=ai` (Fw190 z celem = gracz, w tym samym pokoju) | wykrycie, pościg, przeloty nad celem; serie ognia (5 w 60 s przy agresji 0.5). Trafień w zaparkowany na ziemi cel brak: przy celu przy podłodze unik podłogi nie pozwala nurkować — zgodnie z regułą oryginału |
| Start Fw190 z ziemi (hol) | rozbieg, oderwanie po ok. 4 s, wznoszenie do ok. 12 j.; samolot krąży po holu w stronę przejścia na piętro, ale go nie trafia (środek części wspólnej to przybliżenie) |
| Regresja: AlliedMission1, czołgi, patrol, model lotu | bez zmian (sukces, trafienia, pętla, 6/6) |

## Pomiar w oryginale (Etap 25)

Kopia AlliedMission1 w `work/gra_kopia/Game/Missions` (pliki luzem mają pierwszeństwo przed `Resource.up`):
w `Spawned` po 3 s ta sama aktywacja Fw190 co w `aCannonPickedUp`, potem co 0,5 s `Log` prędkości, zdrowia,
`IsOnGround` i dwóch wyzwalaczy `TriggerRoom(…, "Fw190")`. Gracz stoi w bazie (zwycięstwo wyłączone w kopii).
Czas od aktywacji:

| Czas | Oryginał | Prototyp (`--autopilot=ai2`, Etap 25) |
|---|---|---|
| 0–4 s | prędkość 0 → 0.23 (rozruch silnika) | 0 → 0.30 |
| 5 s | 0.80 | 1.28 |
| 6 s | 1.85 | 1.72 |
| 7 s | 2.41 (start ~9–11 s) | 2.10 (start ~6.5 s) |
| 16.5 s | **wlot do upper_hall** | nadal w entrance_hall, lot na zachód holu |
| 17–30 s | przelot 2.8–4.4 j./s w upper_hall | wznoszenie z nosem 0.6 → przeciągnięcie (v 0.2) |
| ~31–33 s | zdrowie 0 (zniszczony w upper_hall) | rozbity w entrance_hall |

Etap 26 — przyczyny różnicy trasy w prototypie (sprawdzone promieniami `--autopilot=raydbg`, `OA_RAYS`):

- Przejście entrance_hall → upper_hall to **poziomy** portal (dziura klatki schodowej w podłodze piętra)
  w (−6.125, 13, 25.875), oś (0, −1, 0); cel AI = 1.5 j. nad nim. Prosta od startu Fw190 do celu jest wolna.
- Prostopadłościan holu obejmuje też przestrzeń nad dziurą, więc `room_of` zwracał entrance_hall nawet
  na wysokości piętra. Poprawka: przy nakładaniu pokoi rozstrzyga płaszczyzna łączącego je portalu.
- Prototyp odrywa się ~1.5 s wcześniej i wlatuje pod schody; reguła sufitu (2 j. w górę) spycha go wtedy
  w dół i samolot obija się o podłogę i ściany. Do pełnej zgodności brakuje m.in. zgodnego rozbiegu
  (dokładna postać czynnika sterów `f` i sond — `docs/FLIGHT_MODEL.md`, „Otwarte”).

Etap 27 — porównanie rozbiegu Fw190 (prototyp vs oryginał, czas od aktywacji):

| | +3 s | +4 s | +5 s | +6 s | +7 s | oderwanie |
|---|---|---|---|---|---|---|
| oryginał | 0.14 | 0.23 | 0.80 | 1.85 | 2.41 | +7…8 s |
| prototyp | 0.30 | 0.81 | 1.71 | 2.33 (w powietrzu) | | ~+5.8 s |

Krzywa prototypu przesunięta o ~1 s pokrywa się z oryginałem (0.30/0.81/1.71/2.33 ↔ 0.23/0.80/1.85/2.41), więc rozruch
4 s i przyspieszenie są zgodne; oryginał rusza z ~1 s opóźnieniem po `AIActivate` (przyczyna nieznana — AfAI::Refresh
myśli co `+0x340` od chwili 0). Tarcie podłoża (`g`) prawie nie wpływa na rozbieg (sprawdzone ×1/×2/×3).
Po starcie AI w prototypie przechylało się na plecy (unik z przegródek przy oderwaniu) i — bez stateczności bocznej —
tak zostawało; po dodaniu brakujących członów (docs/FLIGHT_MODEL.md) wraca do lotu normalnego, ale trasa do dziury
klatki schodowej nadal jest chaotyczna (zbyt szeroki skręt bez steru wysokości, gdy cel nie jest „z przodu”).

Etap 28 — tor Fw190 w oryginale z siatki wyzwalaczy (gracz w holu w (12, 0.15, −5) gry, `work/pomiary/etap28/`):
pozycji aktora nie da się odczytać ze skryptu, więc kopia misji zakłada 53 kule `TriggerStaticSphere(…, "Fw190", 3.6)`
(siatka co 5 j. na wysokości 3 j. plus 4 nad klatką schodową) i co 0,5 s loguje, które są aktywne.
Uwaga: 216 kul (3 poziomy) **wywala grę** (page fault przy ładowaniu skryptu) — silnik ma limit.

| Czas od aktywacji | Oryginał (środek trafionych kul, x/z Godota) | Prototyp (Etap 28) |
|---|---|---|
| 0–6 s | start (15, 22), rozbieg | (15.3, 22.7) → (15.0, 19.6) |
| 7.5 s | (15, 17) w powietrzu, 2.7 j./s | (14.6, 17.4), 2.45 j./s |
| 8–10 s | (12.5, 17) → (12.5, 12) | (14.1, 15.1) → (13.1, 9.3) |
| 11 s | (10, 7) | (12.5, 6.2) |
| 12–23 s | poza siatką (wyżej niż 6.6 albo poza holem) | przelot nisko wzdłuż z ≈ 2, zderzenie przy x ≈ 3 |
| 23.5–30 s | powrót nurkowaniem (10, 7), 4.3 j./s, krąży nad graczem (12.5–15, 7) | |
| 31 s | prędkość 0 — Fw190 zniszczony obok gracza (kadłub gracza −3) | |

Przebiegi oryginału są **deterministyczne** (dwa uruchomienia z graczem w holu: identyczne prędkości co do 0.01).
W obu ustawieniach (gracz w holu / w pokoju dziecięcym) Fw190 ginie po ~31 s.
Poprawka prototypu: kołowanie — siła boczna na ziemi przyłożona 0.75 j. przed środkiem masy (z kodu), zamiast
0.1 j. ×4 (`docs/FLIGHT_MODEL.md`). Bez tego Fw190 nie skręcał na rozbiegu i zaraz po oderwaniu trafiał w skośny
narożnik ściany holu (15.9, 18.7) — „przeszkoda 0.05 j.” w przegródkach, gaz `d·4` ≈ 0, przeciągnięcie.
Teraz pierwsze 11 s toru zgadza się z oryginałem z dokładnością ~2 j.; dalszy lot (wznoszenie nad graczem,
powrót) i cel w innym pokoju (klatka schodowa) — jeszcze nie (dalej Etapy 156–220: logika AI z kodu, AUDYT R13 ✅).

Etap 29 — po poprawce kroku 9 fizyki (przechył, `docs/FLIGHT_MODEL.md`), ta sama siatka wyzwalaczy:

| Czas | Oryginał | Prototyp |
|---|---|---|
| 7.5 s | (15, 17) | (14.6, 17.4) |
| 11 s | (10, 7) | (12.0, 6.3) |
| 12–23 s | poza siatką | wylot poza siatkę (z < −1.6, y do 6.7) |
| 23.5 s | powrót nurkowaniem (10, 7), 4.0–4.3 j./s | (10.2, 2.2, 5.8) przy 22.5 s, 3.7 j./s |
| 24–31 s | krąży przy (12.5–15, 7), ginie po 31 s | zderzenie przy (15.6, 1.4, 6.6) po 24.5 s, dalej leci |

Z celem w pokoju dziecięcym Fw190 wlatuje do upper_hall po ~17.5 s (oryginał 16.5 s).
Etap 156: sprostowanie — po zmianach z kolejnych etapów port startował Fw190 tyłem (obrót z `CreateActor` bez π)
i zawracał na ziemi (`OA_AIR_HEAD=Fw190`, `--autopilot=ai2`); od Etapu 156 samoloty z `CreateActor` są obrócone
o π jak gracz (FLIGHT_MODEL.md, sprostowanie Etapu 23).

Etap 33 — tor oryginału przy celu w pokoju dziecięcym (gracz w bazie, siatka 56 kul r = 1.5 nad parterem holu,
`work/pomiary/etap31/oatest_grid32.log`): jedyne trafienie to kula (12, 1.5, 24) w 6.5–7 s; potem żadnej kuli
(x 8–16, z 12–24) — Fw190 leci na północ (z > 25.5) albo wyżej; wlot do upper_hall w 16 s.
Poprawki prototypu wynikające z porównania i kodu:
- **unik przed przeszkodą działa też na ziemi przy |v| > 1** (0x1000c0ad: `!IsOnGround || |v|² > 1`) — przed
  Fw190 na parterze leży stos książek (x ≈ 11, z ≈ 22.75);
- **kierunek przegródek**: w oryginale wg osi X bryły, a +X = prawe skrzydło (Etap 29), więc indeks rośnie
  w prawo. Z odwrotnym kierunkiem Fw190 skręcał przed książkami na południe i trafiał kule, których oryginał
  nie dotknął; teraz w 7 s jest w (12.2, 0.4, 23.4), dalej z > 25.5 — zgodnie z pomiarem;
- stery AI bez obcinania do ±1 (pole pojazdu dostaje ±1.376 jak w oryginale).
Wynik: wlot na piętro po 25 s (oryginał 16 s) — tor jakościowo zgodny, ale prototyp robi pętlę nad północną
częścią holu przed wznoszeniem. Z graczem w holu tor do 12.5 s zgodny (14.1/16.1 → 11.6/13.4 → 11.5/8.1),
potem zderzenie i utknięcie przy ścianie (prototypowe „odklejanie” działa dopiero poniżej 0.2 j./s).

Wnioski: rozruch i rozbieg zgadzają się; prędkość przelotowa też (~3 j./s). Różni się trasa — oryginał leci
klatką schodową na piętro w 16 s, prototyp kieruje się w złą stronę holu i przeciąga przy wznoszeniu.
Śmierć Fw190 po ~30 s w oryginale kończy podgrupę `TriggerSquadKilled(20, TEAM_LW)` — stąd szybkie
„MISJA WYGRANA” przy graczu stojącym w bazie (w kopii z aktywacją od startu).

## Graf pokoi (`AfAIrouter`, AfEngine 0x100378f0–0x10038c20) **[kod]**

`AfAIrouter::BuildFromWorld` (0x10037f20) przy wczytaniu poziomu:

- **Węzły:** pokoje domu (`CcWorld::GetFirstRoom`/`GetNextRoom`), najwyżej 64, posortowane po nazwie.
- **Połączenia:** wszystkie globalne portale świata (`CcWorld::GetNextGlobalPortal`) rodzaju 0
  (`CcObject::GetPortalType`). Każde łączy pokój portalu z pokojem docelowym jego wielokąta
  (`CcObjPolygon::GetPortalRoom`).
  - Położenie połączenia = pozycja portalu w świecie, kierunek = oś portalu.
  - `AddLink` tworzy łącza w obie strony, z kosztem 1.0.
- **Kara:** węzły `frontyard` i `backyard` mają koszt 4.0 do każdego pokoju (teren zewnętrzny jest omijany).
- `BuildPaths` liczy tablicę następnych węzłów (64×64). `GetNextLink(pokój, pokój_celu)` zwraca łącze do pierwszego
  pokoju na drodze.
- AI leci do punktu `pozycja_łącza + kierunek·1.5`, z kierunkiem zwróconym w stronę dalszą od siebie, czyli przelatuje
  przez portal. Skrypty mogą wyłączać i włączać łącza (`AIDisablePath`/`AIEnablePath`).

Portale to instancje `portal_<przejście>` i `portal_<przejście>-invert` z CCF domu. Przykład `allied_1`:

| Portal | Pokoje | Pozycja (gra) | Oś |
|---|---|---|---|
| `portal_door_upperhall_kidsroom` | upper_hall ↔ kids_room | (4.25, 16.75, 0) | (−1, 0, 0) |
| `portal_stairs_apperhall_entrancehall_1_1_1` | upper_hall ↔ entrance_hall | (−6.125, 13, −25.875) | (0, −1, 0) — otwór klatki schodowej w podłodze piętra |

### Implementacja (Etap 20)

- **Odczyt portali:** `OaMission.world_portals(.world)` czyta `.world` → CCF wprost z `Resource.up`
  (`oaformats::ccf_load`) i zwraca pokoje i instancje portali z rodzajem, pokojem docelowym, pozycją i osią.
- **Graf** (`mission_game.gd`): połączenia z portali rodzaju 0, koszty jak wyżej, `next_link` metodą Dijkstry.
  Bez archiwum gry zostaje przybliżenie z siatek `doorway_*`.
- **Użycie:** pilot AI (punkt za portalem) i czołg (punkt portalu).
- **Wynik na `allied1`:** kids_room ↔ upper_hall ↔ entrance_hall. Na `allied2` dochodzi parents_room.
- **Test `--autopilot=ai2`** (Fw190 z holu na parterze, gracz w pokoju dziecięcym):
  - Fw190 kieruje się do otworu klatki schodowej i wznosi do ok. 12 j.;
  - w 100 s nie przeleciał przez otwór: manewr w ciasnej klatce przy prędkości 2–3 j./s się nie udaje.

  Czy oryginalny Fw190 w tej misji dociera do gracza, trzeba sprawdzić w grze.
- **Poprawka unikania:** przeszkody liczą się tylko w korytarzu ±0.5 j. przed nosem, jak w oryginale.
  Wcześniejszy wachlarz ±35° łapał ściany z boku i bez przerwy przechylał samolot.

## Etap 38 — scenariusz B po 12 s (atak i nurkowanie) [kod + rachunek]

Pytanie z Etapu 37: dlaczego Fw190 prototypu w B (gracz w holu w (12, 0.15, 5) Godota) po ~11 s atakuje i nurkuje
do podłogi, a oryginał leci do (8, 6.5, 0) i wznosi się do 10.5.

- Reguła steru wysokości w ataku (0x1000bab8…0x1000bb36) jest w `air_ai.gd` przepisana wprost: wartość
  `|poziom(kier)·poziom(nos) + kier.y·nos.y|·130`, czyli |cos(różnicy pochyleń)|, ze znakiem w stronę celu,
  gdy cel jest z przodu (`przód > 0.2` lub `cos3 > 0.2`). Reguł nie zmieniano.
- Obliczenie tej reguły dla stanów z pomiaru (`work/pomiary/etap38`, `ai_ster_b.py`):

  | Stan | Kąt celu pod poziomem | Ster (+ = nos w dół) |
  |---|---|---|
  | prototyp, 11 s: (12.9, 4.6, 9.5), nos.y 0.25 | 44° | +69 (log: +65, potem +103, +130) |
  | oryginał, 11–12.5 s, kula (14, 6.5, 6) r 3.6, nos.y 0 / 0.2 / 0.4 | 71° | +43 / +18 / +6 |
  | oryginał, kula (14, 6.5, 9), nos.y 0 / 0.2 / 0.4 | 55° | +75 / +53 / +30 |

  Decyzja „nurkuj” jest bardzo czuła na wysokość i pochylenie w tej chwili. Wyżej i z nosem w górę (więcej
  energii, jak w oryginale według pomiaru wznoszenia w A) ster słabnie kilkukrotnie i nos nie opada.
  Nurkowanie prototypu to najpewniej skutek niższej energii lotu (otwarte wznoszenie, `docs/FLIGHT_MODEL.md`,
  Etap 38), a nie inna reguła ataku [rachunek: tabela wyżej — reguła z kodu przy stanie oryginału daje ster
  kilkukrotnie słabszy].
- Podłoga nie ratuje prototypu, bo jest sprawdzana co 3. postrzeganie (1.5 s) [kod, Etap 34]. Odczyty 1.00 w 12 s
  i 0.82 w 13.5 s; nurkowanie z 4.7 j. trwa ~1.5 s. Oryginał też by się rozbił, gdyby zanurkował tak samo.
- Od Etapu 38 samolot gracza jest przeszkodą (dynamiczny BSP pojazdu). Nurkujący Fw190 ląduje na nim w (12.0, 0.34, 5.0)
  i stoi tam do końca testu, zamiast zsunąć się na podłogę.
- Test rozstrzygający: siatka kul r ≈ 1.5 w oryginale w obszarze x 10…15, y 3…9, z 4…12 Godota, w 10–13 s. Da stan
  w chwili decyzji i pozwoli porównać ster z regułą.

### Etap 39 — po poprawce masy bryły

Hipoteza z Etapu 38 się potwierdziła. Po poprawce masy bryły (0.875·m, `docs/FLIGHT_MODEL.md`, Etap 39) Fw190 w B
jest szybszy i wyżej. Nie nurkuje już w 12 s, lecz jak oryginał przelatuje nad graczem: hamuje w 12.5–13 s
i wchodzi w kulę (8, 6.5, 0) w 13.5–15 s (oryginał 13.5–15 s). Reguł AI nie zmieniano.

Nowa rozbieżność pojawia się w 14–16 s. Oryginał wznosi się do kul y = 10.5 ((8, 10.5, 0), potem (2, 10.5, 0)
i (2, 10.5, 6)) i krąży tam do ~22 s. Prototyp zostaje na y ≈ 7.5 i w 16.5 s zaczyna nurkowanie na gracza.
Porównanie: `work/pomiary/etap39/porownanie_B_grid35.txt`.

## Bombowce Au* (Etap 53) **[kod]**

`AirCraft.type` tworzy AuJunker86, AuLancaster i AuB17 tym samym konstruktorem klasy co myśliwce (0x100017f0,
`typeCreate` 0x100016cc…0x100017cb, różnią się tylko parametrami typu), więc mają to samo AI. Prototyp tworzy je jako
samoloty (`OaAircraft` + `AirAI`), nie jako jednostki naziemne. AuBlimp i AuGrafZeppelin należą do `GroundUnit.type`
(`docs/GROUND_UNITS.md`).


## Etap 89 — pokoje z BSP, remisy, ścieżki ze skryptu **[kod]**

- AI (samolot) i cel liczą pokój jak CcPosition::GetRoom: samolot — pokój śledzony przez portale (OaAircraft.get_room),
  aktor ze skryptu — pokój z CreateActor (`mission_game.actor_room`); wcześniej prostopadłościany `room_of`.
- `next_link`: najkrótsza droga po kosztach łączy, przy remisie pierwszy sąsiad w kolejności nazw (węzły AfAIrouter
  posortowane po nazwie, BuildPaths 0x10038080 zmienia wynik tylko przy mniejszym koszcie) **[uproszczenie: pamięć
  wyników przeszukiwania w głąb nierozebrana do końca]**.
- `AIDisablePath(a, b)` / `AIEnablePath(a, b)` (AfEngine 0x1002ff56 / 0x1002ff92 → DisableLink 0x10037e80 /
  EnableLink 0x10037e30): wyłączenie / włączenie łącza w obie strony; używa AxisMission3 (entrance_hall ↔ kitchen).

## Etap 116 — AfAIrouter::BuildPaths (0x10038080) odczytany **[kod]**

- Tablice routera (this = AfAIrouter): `next[a][b]` bajty od +0x0 (0xff = jeszcze nie liczone), stan odwiedzin
  `state[a][b]` od +0x1000 (2 = węzeł na bieżącej ścieżce), koszty `cost[a][b]` (float) od +0x2000, liczba węzłów +0xa100;
  indeksy węzłów = kolejność nazw pokoi (BuildFromWorld).
- Liczenie leniwe: GetNextLink (0x10037c27…0x10037c47), gdy `next[a][b] = 0xff`, zeruje `state` i woła
  BuildPaths(a, b, −1, koszt 0, tryb 1 = pełny, granica 0).
- BuildPaths(a, b, …, koszt, tryb, granica): przerywa, gdy koszt przekroczy granicę (granica ≠ 0) albo węzeł jest na
  ścieżce (stan 2); wynik z pamięci, gdy `next[a][b]` ≠ 0xff; inaczej oznacza (a, b) stanem 2 i przegląda sąsiadów
  bezpośrednich (`next[a][k] = k`) w kolejności indeksów, z rekurencją dla k ≠ b. Wynik zapisuje się do `cost[a][b]`
  i `next[a][b] = k` tylko przy koszcie **mniejszym** (albo pierwszym) — przy remisie wygrywa sąsiad o niższym indeksie,
  czyli wcześniejszy po nazwie. W trybie 0 przegląd kończy się na pierwszym znalezionym sąsiedzie (nieużywany — jedyne
  wywołanie z zewnątrz ma tryb 1).
- Port (`mission_game.next_link`: najkrótsza droga, remis — pierwszy sąsiad po nazwie) daje ten sam wynik dla pełnego
  przeglądu. Różnica możliwa tylko przez pamięć: wyniki cząstkowe zapisane w czasie przeglądu z węzłami „na ścieżce”
  wyłączonymi mogą być potem użyte jako gotowe dla innych zapytań [uproszczenie: port bez pamięci cząstkowej; bez
  wpływu w regresji 20/20 — pomiar].

## Etap 119 — cel w „pokoju” świata **[kod]**

- AirCraft (0x1000b23d…0x1000b2c1): pokój AI (+0x32c) i pokój celu (vtable+0x68 celu) — równe → lot wprost do
  celu (+0x320); różne → `GetNextLink(nazwa pokoju AI, nazwa pokoju celu)` (import 0x1000d1f0, AfEngine 0x10037bc0).
  Węzeł szukany po nazwie (`GetNodeByName` 0x10037ca0); brak węzła albo brak drogi (0xff) → łącze 0 → lot wprost
  do celu (0x1000b572).
- Węzeł INS3 spoza gałęzi Rooms/ ma GetRoom = CcWorld (CcNull::SetRoom 0x1000fed0), nazwa świata nie jest węzłem
  routera — AI leci do takiego celu wprost. Port: pokój `@world` (`mission_game.WORLD_ROOM`), `next_link` zwraca
  null jak oryginał. Przykład: AxisMission8, `AISetTargetActor(2, …, GetActorByName("elevator_garage"))`.

## Etap 121 — miejsca w szyku **[kod]**

- Flock (0x1000c610): odmowa, gdy prowadzący ma własnego prowadzącego (+0x3e4) albo licznik +0x3ec = 2; inaczej
  pierwszy wolny bajt +0x3f0/+0x3f1 := 1, licznik += 1, wynik = indeks + 1. Unflock (0x1000c650, przez tablicę
  metod +0x18): licznik −= 1, bajt := 0.
- Unflock woła tylko skrzydłowy po 10 s w innym pokoju niż prowadzący (0x1000a2b9…0x1000a2cf). Gdy prowadzący znika
  (GetActorByUID(+0x3e4) = 0, 0x1000a618…0x1000a62c), skrzydłowy zeruje +0x3e4/+0x3e8 bez Unflock. Śmierć
  skrzydłowego nie zwalnia miejsca u prowadzącego.
- Port: `_flock` bez zwalniania miejsc martwych skrzydłowych (było [uproszczenie]); utrata prowadzącego — zerowanie
  bez Unflock. „Zniknięcie” aktora — dawny wniosek → Etap 257 [kod]: GetActorByUID
  = 0 dopiero po usunięciu wraku (`air_ai._actor_present`). Regresja 20/20 — czasy jak w Etapie 119.

## Etap 161 — opóźnienie ruszenia AI z ziemi (R57) [kod + pomiar]

- AfAI::Refresh (AfEngine 0x10036520): akumulator `+0x344` += dt, myślenie gdy ≥ `+0x340` = 0.1 s (konstruktor
  0x1003649f), pierwsze po 0.1 s [kod] — to nie tłumaczy opóźnienia.
- Must1 (AxisMission10, zapis 10 ms z Etapu 154, odrodzenie 69.33 s w (7.19, 0.21, 2.33)): przez ≈ 1.05 s osiada
  (y 0.205 → 0.178) i lekko cofa się w +z, ruch do przodu (−z) od ≈ 70.4 s; po 2 s od pojawienia −0.02 j., po 3 s
  ≈ −0.13 j. Port (`head_po.log`, Etap 156): od 0.5 s pełne stery (gaz 0.95), po 1 s −0.035 j., po 2 s −0.13 j., po 3 s
  −0.29 j. — port rusza ≈ 0.7–1 s wcześniej. To samo opóźnienie ≈ 1 s po `AIActivate` dla Fw190 (Etap 27).
- Próba odczytu sterów i obrotów (`+0x560`, `+0x564`) Junkersów AM4 od startu misji się nie udała — w chwili startu
  zapisu (≈ 15 s po wczytaniu) były już w powietrzu (`work/pomiary/etap161/e161_am4_junk_*.csv`). Przyczyna
  opóźnienia otwarta; do zmierzenia stery / obroty AI w chwili `AIActivate` (np. Fw190 AlliedMission1).

## Etap 162 — stery AI przy aktywacji (R57) [kod + pomiar]

- AIControls (AfEngine): konstruktor 0x10036fd0 zeruje wartości `+0x40…`; SetValue 0x10037020 przycina procent do
  ±100 i zapisuje tylko wskazaną kontrolkę; HasChanged 0x100370b0: wartość = min + (p + 100)·0.01·0.5·|max − min|
  (stałe 100 / 0.01 / 0.5 z 0x1007df14 / 0x1007d0e4 / 0x1007df88) — gaz ±255, więc 50 % → 127/255 = 0.498 [kod].
- Myślenie (AirCraft.type) **nie zeruje** kontrolek na początku — każda gałąź ustawia tylko część z nich [kod]:
  bez celu gaz 50 i kontrolki 1, 3 := 0 (0x1000b5fd…0x1000b619); na ziemi lotki zawsze, a gaz 100 i ster 100 tylko gdy
  cel jest wyżej albo niżej o ponad 0.5 — inaczej wyłącznie ster wysokości := 0, gaz zostaje (0x1000b7f5…0x1000b865);
  w powietrzu lotki / ster tylko przy niezerowej wartości (0x1000bb3a…0x1000bba4). Port zerował kontrolki co myślenie
  (gaz 100) — teraz trwałe między myśleniami, na starcie 0 (`air_ai.gd`).
- Pomiar w Wine: Fw190 AlliedMission1 włączony zapisem `+0x208` = 1 (flaga AI, zdarzenie 201 `AIActivate`): gaz 0.498,
  ster −1.376 (bez celu), obroty: rozruch `·0.0004` przez 4 s (+0x564), potem szybki wzrost — zgodne z portem
  (`work/pomiary/etap162/e162_am1_fw190_aktyw_*.csv`).
- Podniesienie samolotu z `CreateActor` o 0.06 j. [było: projekt własny] usunięte — oryginał stawia go na y ze skryptu
  (Must1 0.2063, Etap 154), więc pierwsze myślenie trafia w gałąź „na ziemi”. Must1 w porcie (`head_r57b.log`): gaz 0
  do ≈ 1.07 s, osiadanie 0.206 → 0.177 i lekkie cofnięcie w +z jak w oryginale, ruch do przodu od ≈ 1.9 s (oryginał
  ≈ 1.05 s); po 3 s −0.03 j. (oryginał −0.13). Zostaje różnica ≈ 0.8 s — do ustalenia (chwila wyboru celu).
- Regresja 19/20: AlliedMission9 przekracza 500 s — przejście testowe przeskakuje co 1 s między bazą a nieosiągalnym
  PuFuel i gracz nie zdąży osiąść (warunek `IsOnGround` i prędkość ≤ 1 w skrypcie); zmiana czasów zabicia AI przesunęła
  fazę kroków (→ Etap 163 [pomiar]: pas bazy AM9 opada także w oryginale). Kryteria testu bez zmian.

## Etap 163 — reszta R57 [pomiar]

- Diagnostyka `OA_AI_THINK=<nazwa>` (air_ai.gd): pokój własny / celu, cel, zadanie, ziemia, punkt celu, kontrolki co myślenie.
- Must1 (AxisMission10, przejście testowe): cel = gracz w tym samym pokoju, ≈ 0.15 j. niżej → gałąź „na ziemi” bez
  gazu (różnica wysokości < 0.5, kod 0x1000b7f5…); gaz 100 dopiero przy 30.17 s, gdy przejście testowe przeniosło
  gracza do living_room (cel = przejście na wysokości 3.5). W zapisie oryginału z Etapu 154 gracz był wtedy
  na y ≈ 21 (inny pokój) — gaz od pierwszego myślenia. Różnica ≈ 0.8 s z Etapu 162 to więc różnica położenia celu
  w obu scenariuszach, nie kodu [pomiar: zapisy Etapu 154 i przebieg `OA_AI_THINK`].
- Regresja AlliedMission9 z Etapu 162: pas bazy AM9 opada i samolot zsuwa się ze startu — w oryginale też (pomiar
  w Wine: gracz po starcie ≈ 10 j. dalej, `work/pomiary/etap163/e163_am9_*.csv`). Poprawione przejście testowe
  (powrót w pozie startu, do środka kuli lądowania, czekanie na przyziemienie po pierwszej powtórce) — PROTOTYPE.md.

## Etap 211 — R13: pomiar przez sieć, dalej

Układ: pojedynek A_Clean_Fight, gracz stoi w łazience (start 0: 52.35, 18.71, 3.58 — w oryginale ten sam, bo tor
Model8 obejmuje x 46–55, z 3–12), Model8 (AcMustang) atakuje.

- **Trafienia [pomiar]:** `OA_SHOTLOG=1` (weapons.gd) wypisuje koniec każdego pocisku AI: 10 pocisków, 3–5 w gracza
  (po 3 pkt). Port trafia stojący cel; „0 trafień” z Etapu 210 to zły filtr logu.
- **Ogień rzadki:** pierwsza seria dopiero po ok. 24 s ataku (oryginał po ok. 13 s), potem co kilka sekund w oryginale,
  w porcie pojedynczo. `cos(nos, punkt) > 0.96` osiągane rzadko — bot nurkuje z pełnym sterem (±130 → ±100).
- **Kod sprawdzony ponownie:** sufit / podłoga (0x1000c325…0x1000c40c: 0.9, −0.3, 150, 0.3, 0.45, −180), unik
  (0x1000beb0…0x1000c31f: 12, 16, 1.5, 3.5, 3.0, 5.0, 120, 4, 0.5), półszerokość wachlarza `+0x440` =
  0.1·√(hx² + hz²) z OBB GetOBB (0x10007670, półwymiary +0x39c) — wszystko zgodne z portem. Pola +0x780 / +0x784
  (ustawiane na 1 w uniku, maleją o dt) tylko blokują się nawzajem — bez wpływu na stery.
- **Poprawka [kod]:** współczynnik ciągu +0x568 (FLIGHT_MODEL.md „Etap 211”). Mustang ginie po 157 s zamiast 99 s.
- **Prędkość [pomiar, ta sama ścieżka TRACK]:** Mustang mediana / p95 cięciw 0.5 s — oryginał 1.67 / 2.63, port przed
  1.88–2.34 / 3.99, po 1.93 / 3.85; Bf109 — oryginał 2.14 / 2.44, port 1.72 / 2.43.
- **Zostaje:** bot w łazience dalej ociera się o ściany i sufit (50 × 1 pkt) i strzela rzadko. Logika z kodu jest
  zgodna, więc kolejny krok to odczyt stanu AfAI oryginału z pamięci serwera w Wine (stery, +0x7b8, +0x444/+0x448).
- Diagnostyka: `OA_AI_THINK=<nazwa>` (teraz też serie, przeszkoda, podłoga, sufit, przegródki), `OA_SHOTLOG=1`,
  `OA_DF_START_ROOM=<pokój>` + `OA_DF_START_I=<n>` (stała pozycja startowa gracza w teście).
- Pliki: `work/pomiary/etap211/`.

## Etap 212 — R13: stan AfAI oryginału z pamięci serwera w Wine

Serwer oryginału w Wine (A_Clean_Fight), klient portu (`port_uruchom`), zapis pól pojazdu i AfAI Model8 co 20–50 ms
narzędziem `lot_autopilot` (tryb log, `pola` względem wskaźnika pojazdu z AfAI `+0x330`; AfAI = pojazd + 0xC26D8 /
0xC07A8 w danej sesji, wyszukiwane po tablicy wirtualnej AfAI AirCraft.type `0x1000d7c4`). Pliki: `work/pomiary/etap212/`.

- **Błąd metody Etapów 210–211 [pomiar]:** „stojący” klient portu uruchomiony na komputerze gracza brał gaz z osi
  joysticka (`Controls.joy_throttle`, 0.5686) — serwer oryginału miał jego samolot w locie (`+0x444` = 0.5686), który
  sam rozbijał się o ściany; „4 zestrzelenia w 234 s” z Etapu 210 to w dużej części rozbicia klienta. Kukły serwera po
  stronie klienta portu symulują lot bez stanu, więc ślad `OA_NET_TRACK` nie dowodzi, że bot żyje. Test: `OA_NO_JOY=1`.
- **Oryginał też się rozbija [pomiar]:** Mustang traci zdrowie w zderzeniach (pojedyncze zdarzenia 3.8 i 33.5 — kilka
  kroków po (x − 0.98)·50, podwojone dla AI) i ginie „przez ścianę” (zdrowie − 2·100000) po ok. 9 min 20 s;
  Bf109 w pokoju siostry ginie tak po 52–73 s.
- **Cel ze skanu [kod + pomiar]:** przy kliencie stojącym w łazience Mustang przez 100 s miał zadanie 0 (bez celu),
  choć podlatywał na 6.2 j. Skan AirCraft 0x10009ea0…0x1000a346 sprawdza po 2 aktorów listy silnika na postrzeganie
  (kursor `+0x424`), a najlepszego kandydata (`+0x428` / `+0x42c`) wstawia jako zadanie ataku 0x01100001
  (AfAItaskScheduler — AfAItask::Refresh 0x10037360; czas trwania poprawiony w Etapie 216 na 30 s) dopiero na końcu
  listy; w trakcie ataku skan stoi.
  Port sprawdzał wszystkich aktorów co postrzeganie i atakował bez końca — poprawione w `air_ai.gd` (`scan_cursor`,
  `scan_best`, `attack_t`); kolejność listy = kolejność tworzenia aktorów [uproszczenie], pociski nie są aktorami listy
  [uproszczenie].
- **Pozostałe pola zgodne z portem [pomiar]:** `+0x440` (w) = 0.03536, gaz bez zadania 0.498 (50 %), gaz uniku d·4
  przy przeszkodzie, przegródki niezerowe w 17–28 % próbek (port 19 %), `+0x7bc` maleje do −2a − 1.
- **Skutek:** port z tym samym układem (klient stoi w łazience, start 0) przez 600 s: Mustang żyje (39 otarć ·2 = 78),
  gracz trafiony 2 razy, Bf109 ginie „przez ścianę” po 40 s; wcześniej Mustang ginął po 99–157 s.
- Uwaga: współrzędne `lot_autopilot` są w układzie gry (z przeciwne niż w porcie).

## Etap 213 — R13: otarcia bota w łazience (pomiar, bez zmian zachowania)

Dane: zapisy pamięci oryginału z Etapu 212 (383 s lotu Mustanga) i przebiegi portu w tym samym układzie
(`work/pomiary/etap213/`, `OA_AI_THINK` drukowane teraz **po** wszystkich blokach sterów — wcześniej przed unikiem,
podłogą i sufitem, więc pokazywało stery sprzed nadpisania; pola `nos`, `v`).

- **Zgodne [pomiar]:** prędkość (mediana / p90 cięciw 0.5 s: oryginał 1.86 / 3.22, port 1.76 / 2.61), udział stromego
  nurkowania (nos.y < −0.8: oryginał 1.0 %, port 1.9 %, epizody do ok. 1.3 s w obu).
- **Różnica [pomiar]:** zdarzenia obrażeń od otarć — oryginał ok. 2 na 383 s (jedno to zderzenie z samolotem klienta,
  33.4 pkt u obu), port 9 epizodów (21 kroków) na 157 s, w połowie bez celu (zadanie 0, gaz 50). Najbliższa przeszkoda
  w przegródkach: oryginał mediana 1.25 j. (p25 0.43, p75 3.29), port 0.75 j. (0.17 / 1.78) — port „widzi” ścianę bliżej.
- **Kod sprawdzony ponownie [kod]:** wachlarz (0x100099e6…0x10009c2e: indeks +0x450 + 21 mod 32, początek
  p + S·(16 − i)·0.7·w + (0, 0.5 + 0.1, 0), kierunek F poziomy obrócony o (i − 16)·0.0061359, długość 8·(1 − |nos.y|)²,
  |n.y| < 0.8 — 0x1000d7f8), ster wysokości (0x1000bab8…0x1000bb36), sufit / podłoga, unik — zgodne z portem.
  Różnica tylko we flagach PhLine wachlarza: portale (+0x34) tylko przy zadaniu 3 / 4 albo `+0x308` = 0 (0x10009a09…)
  [kod]; w porcie zawsze — znaczenie `+0x308` niepewne (dwie flagi pokoju: +0x308 i +0x7c4), bez zmian.
- Pojedyncze zdarzenie 3.8 pkt w oryginale = dwa kroki po (x − 0.98)·50 ≤ 1, podwojone dla AI — wzór portu zgodny.
- Stan po Etapie 213 (rozstrzygnięty w następnym punkcie [kod + pomiar]: obrażenia od otarć tylko dla pojazdu
  gracza, `+0x84`): logika AI jest zgodna; różnica częstości otarć leży w odpowiedzi samolotu (skręt / hamowanie po
  wykryciu przeszkody) albo w geometrii kolizji pokoju — do porównania zapisem 100 Hz jednego uniku w oryginale i porcie.

## Etap 214 — R13: unik przed ścianą łazienki odtworzony w porcie z zapisu 100 Hz oryginału [kod + pomiar]

Dane: dwa zapisy pamięci serwera oryginału w Wine (A_Clean_Fight, klient portu stojący, `OA_NO_JOY`), Mustang
(uid 0xfe000011 — Model8) co 10 ms przez 100 s: położenie, macierz, pęd, moment pędu, stery, obroty `+0x560`, flagi
`+0x564`, ciąg `+0x568`, zdrowie, licznik bramki `+0x414`, licznik sond `+0x5e4`, `+0x84`, zadanie, unik
(`work/pomiary/etap214/oryginal/e214_a_*.csv`, `e214_b_*.csv`). Oryginał jest deterministyczny: oba zapisy mają te same
7 uników w tych samych miejscach (przesunięte o 4.48 s).

Narzędzie portu: `tests/_replay.gd` (`OA_REPLAY="plik.csv;t0;czas;Model8[;stery|ai]"`) — samolot portu dostaje stan
z wiersza t0 (także obroty, ciąg, flagi silnika, bramkę, flagę ziemi `+0x464` i licznik sond — `debug_set_engine`,
`debug_set_ground`), pilot AI wyłączony, stery z zapisu, kroki 12 ms wołane ręcznie; porównanie
`work/pomiary/etap214/por.py` (położenie, nos), `ciala.py` (moment pędu w układzie samolotu).

- **Obrażenia od otarć — przyczyna różnicy z Etapu 213 [kod + pomiar]:** w AirCraft.type zliczanie kontaktów do
  obrażeń i spadku ciągu `+0x568` (0x1000804b…0x100080f5) oraz obrażenia po pętli (0x100083e5…) działają tylko przy
  `NfActor +0x84 ≠ 0`; to gracz-właściciel pojazdu — w pamięci serwera: kukła klienta `+0x84` = wskaźnik (drużyna 12
  w `+0x8c`), oba boty `+0x84` = 0 przez cały zapis; zdrowie Mustanga 100 i ciąg 1.000 mimo uderzeń w ścianę (np. |p|
  126 → 66). Jedyny spadek zdrowia bota w danych Etapu 212 (100 → 96.2) to zderzenie z samolotem klienta (0.34 j.).
  Port odejmował ciąg i zdrowie każdemu samolotowi — po poprawce (`OaAircraft.player_owned`, false dla samolotów
  z pilotem AI, true dla gracza i kukieł graczy sieciowych) brak obrażeń bota od ścian jak w oryginale. Bloki
  0x10007b5a…0x10007d12 i 0x10008218…0x100083e0 (też tylko z `+0x84`) liczą przesunięcie punktu `+0x41c` w `+0x42c…+0x434`
  — współczynniki kamery, bez wpływu na fizykę [kod: FLIGHT_MODEL.md, Etap 40 — AfVehicle 0x1001c743…0x1001c7bf].
- **Znak steru wysokości [pomiar]:** pole portu `elevator` = −(`+0x448` oryginału) (port: dodatnie = nos w górę,
  oryginał: ujemne). AI i klawisze portu są z tym spójne (air_ai.gd odwraca, „+pitchup” = drążek do przodu); stery
  z zapisu trzeba odwrócić — z odwróceniem moment pędu w osi poprzecznej zgadza się z oryginałem w 3 odcinkach
  (np. 0.123 / 0.044 / 0.013 / 0.003 wobec 0.133 / 0.040 / 0.016 / 0.005), bez — rozbieżny od pierwszych 50 ms.
  Ten sam błąd był w stanie sieciowym 0x1000000 (+0x58) — poprawiony w net_game.gd.
- **Wynik odtworzenia [pomiar]:** 14 odcinków po 2.4 s (7 uników × 2 zapisy), stery z zapisu, stan z oryginału:
  lot swobodny i uniki zgodne do 0.03 j. i ≤ 2° przez ok. 1 s; po zapisie licznika sond `+0x5e4` (zapis B) wszystkie
  7 odcinków z uderzeniami w ścianę włącznie zgodne do 0.02–0.21 j. i ≤ 10° po 2.4 s. Bez licznika sond (zapis A) wynik po
  styku zależy od fazy sond (np. odcinek 12.45: fazy 10 / 25 zgodne do 0.04 j., faza 49 — rozbieżny o 100°).
  Model lotu, odpowiedź na stery i zderzenia samolotu AI są więc zgodne z oryginałem przy tym samym stanie.
- Regresja 20/20 z nową bazą czasów (PROTOTYPE.md, Etap 214); liczba zniszczonych samolotów i przejść „przez ścianę”
  w 20 misjach bez zmian (216 / 13).
- Zostaje (R13): zgodność w pętli zamkniętej (pilot AI portu od tego samego stanu — potrzebny stan AfAI: zadanie, unik,
  indeks wachlarza, przegródki, faza myślenia), rzadki ogień bota.

## Etap 215 — R13: pętla zamknięta, rytm myślenia i liczby całkowite sterów [kod + pomiar]

Dane: trzeci zapis pamięci serwera oryginału (A_Clean_Fight, Mustang, 100 s co 10 ms, 140 pól): pojazd oraz AfAI —
zadanie `+0x304`, okres `+0x340`, licznik myśleń `+0x430`, podłoga / sufit `+0x444/+0x448`, indeks wachlarza `+0x450`,
przegródki `+0x454…`, 32 punkty wachlarza `+0x600…`, `+0x794` (pozycja przy postrzeganiu), `+0x7a4`, `+0x7ac`, `+0x7b8`,
`+0x7bc`, liczniki `+0x7c8/+0x7cc`, skan `+0x424…+0x42c` (`work/pomiary/etap215/oryginal/e215_c_*.csv`).

- **Rytm myślenia [kod + pomiar]:** AfAI::Refresh (AfEngine 0x10036520) jest wołane w kroku pojazdu (0x1001c453, co
  12 ms): `+0x344 += dt`; przy `+0x344 ≥ +0x340` (0.1) myślenie z dt = `+0x344`, potem `+0x344 = 0` — bez odejmowania.
  Myślenie wypada więc co 9 kroków = 0.108 s (w zapisie średnio 0.1080 s przez 100 s). Port myślał co 0.1 s (klatki
  60 Hz) — teraz `air_ai.update` liczy kroki pojazdu z `get_sim_time()` (stała `TICK`).
- **Liczby całkowite sterów [kod + pomiar]:** AfVehicle::ProcessEvent przyjmuje stery jako liczbę całkowitą zdarzenia
  (fild): `+0x444 = n/255`, `+0x448 / +0x44c = n·0.043` (0x1001e478…0x1001e50e). AIControls::GetRelative (0x10037100)
  daje min + |max − min|·0.5·(v + 100)·0.01 (zakresy ±255 / ±32), SetValue (0x10037020) obcina v do ±100. W zapisie
  wszystkie wartości pól są wielokrotnościami 1/255 i 0.043; obcięcie w stronę zera zgadza się w 150 z 213 zmian steru
  wysokości (zaokrąglenie: 65). Port: `_ctl_int` (gaz 50 % → 127/255 = 0.498 jak w oryginale, wcześniej 0.5).
- **Test postrzegania [pomiar]:** stan z zapisu tuż przed postrzeganiem → przegródki, podłoga i sufit portu po
  postrzeganiu = oryginał w 24 z 24 przypadków (`runp.sh`). Wzór przegródek sprawdzony też wprost na danych (39 / 39)
  i geometria nowego punktu wachlarza: punkt zapisany jako trafienie − p − Δp (przesunięcie także nowego punktu), znaki
  przesunięcia i kąta jak w porcie (mediana odległości od promienia 0.013 j.).
- **Test decyzji [pomiar]:** 24 losowe myślenia — liczby całkowite gazu, steru i lotek portu = oryginał w 24 z 24
  (`decyzje.py`).
- **Pętla zamknięta [pomiar]:** pilot AI portu od pełnego stanu AfAI (`tests/_replay.gd` tryb `ai`, `OA_REPLAY_AI`),
  19 odcinków po 3 s co 5 s zapisu: Δ położenia po 1 / 2 / 3 s — mediana 0.015 / 0.047 / 0.095 j., nos ≤ 5° w 18 / 15 /
  13 z 19. Przed zmianami tego etapu (myślenie co 0.1 s, stery bez liczb całkowitych): 0.024 / 0.149 / 0.530 j.,
  ≤ 5° w 17 / 7 / 4. Pozostałe rozbieżności zaczynają się od styków na granicy (np. sonda ogona trafia ścianę przy
  t = 0.99 odcinka) — czułość na milimetry, nie różnica modelu.
- **Wybór celu w zapisie:** zadanie 0 i `+0x428/+0x42c` = 0 przez 100 s — Mustang nie miał kandydata; klient stał
  w łazience, w promieniu 8 j. tylko 5.6 % czasu. Kod skanu (0x10009ea0…0x1000a346) ponownie: `+0x7c4` (AISetProperty 0,
  w A_Clean_Fight nieużywane) dopuszcza tylko samoloty w locie z **tej samej drużyny** (GetTeamId), nie „ten sam pokój”
  — opis w porcie poprawiony do zrobienia; kursor `+0x424` obiega w oryginale ok. 12 aktorów (uid 0xfe0000xx) w ok. 3.2 s,
  port 15 aktorów [pomiar]. Ogień bota bez celu w tym układzie niezmierzalny — do zrobienia z celem w zasięgu.
- Regresja 20/20 z nową bazą czasów (PROTOTYPE.md, Etap 215).

## Etap 216 — R13: skan celów — `+0x7c4`, lista silnika, czas ataku [kod + pomiar]

- **`+0x7c4` (AISetProperty 0) [kod]:** jedyny odczyt w AirCraft.type to skan (0x10009f19…0x10009f4b): przy fladze ≠ 0
  aktor z vtable+0xe4 ≠ 0 i innej drużyny (GetTeamId) jest pomijany. vtable+0xe4 AirCraft (0x1000d4d0 + 0xe4 →
  0x10002b60 `mov al, 1; ret`, reszta z AfVehicle) = IsAirCraft — samolot. Bot z flagą nie wybiera wrogich samolotów,
  wybiera pojazdy naziemne / pływające. W skryptach: Junkersy AM4, Bomber1/2 AxM5, `uidTmp` AM9 — tylko bombowce.
  Port: `AISetProperty(uid, 0, v)` → `ai_no_air`, filtr w `_scan_step`. Sprostowanie Etapu 215 („tylko samoloty tej
  samej drużyny”) — ta sama gałąź, czytana od strony pominięcia.
- **`+0x434`:** vtable+0xe4 = IsAirCraft, bez warunku „w locie” (0x1000afe1…) — port nie sprawdza już `is_on_ground`.
- **Lista skanu [kod + pomiar]:** kursor idzie po liście silnika (NfEngine `+0x1c`, NfActor `+0x78`; GetActorByUID
  0x10040000 po tej samej liście). Konstruktor NfActor (AfEngine 0x10025f70) dopisuje aktora na **początek**.
  W pamięci serwera A_Clean_Fight (Wine): klient 0x02000001 (właściciel `+0x84` ≠ 0) → 0xfe000019 (Bf109) →
  0xfe000011 (Mustang) → 0xfe000009 … 0xfe000001 (obiekty Ia). Znajdźki (0xfe000028…35), bronie i ogony serwera
  w liście nie występują — zgodnie z kursorem `+0x424` z zapisu C (11 uid, cykl 19 → 11 → 9 → … → 1 → 0 → 19).
  Port: klucze `game.actors` w odwrotnej kolejności (od najnowszego), kursor jako uid (`scan_uid`); usunięty aktor =
  koniec listy jak w GetActorByUID. Znajdźki portu nie są aktorami — skład zgodny.
- **Krok skanu [kod]:** aktor w promieniu 8 j. (po filtrach pojazdu, `+0x7c4`, IsActive, „nie ja”) kończy krok
  postrzegania (0x10009fcd → 0x1000a0cc → 0x1000a34c): zasłonięty, z innego pokoju (`+0x308`), z tej samej drużyny
  (szyk) albo kandydat. Szyk (Flock / licznik `+0x7a8`) jest częścią tego kroku — port sprawdzał szyk osobną pętlą po
  wszystkich aktorach co postrzeganie [uproszczenie, usunięte]. Licznik odczepienia maleje o dt myślenia (argument
  postrzegania z 0x10009650, ok. 0.108 s), nie o 5 myśleń. Sprawdzenie zniknięcia prowadzącego (0x1000a5f5) jest
  w locie (0x1000a370) — co myślenie.
- **Czas ataku [kod + pomiar]:** zapis E (100 Hz, 100 s, klient w łazience w promieniu 8 j.): kandydat 0x02000001
  w 29.26 s, zadanie 1 od 32.61 s (koniec listy + jedno myślenie) do 62.64 s — **30.0 s**; drugi raz 62.74 → 66.09 s.
  AfAItask::Refresh (0x10037360) odlicza pole danych `+0x28` (30000 ms ze skanu) dla zadania bieżącego, a `+0x20`
  (10000 ms) dla zadania w kolejce — flaga „bieżące” z AfAItaskScheduler (0x1003773d `sete`); ≥ 999000 = bez końca.
  Port miał 10 s → `ATTACK_ACTIVE = 30`.
- **Ogień** (✅ Etap 217 — Mustang strzela przez jedno myślenie przy cos 0.971, 2 trafienia MGun; reszta obrażeń to
  zderzenia; przegląd R88 w Etapie 226): klient dostał 11 komunikatów 0x84 (HEALTH_SET) w czasie zadań ataku Mustanga, ale przy
  przybliżonym zegarze (nazwy plików) nos Mustanga nie wskazywał klienta (cos 0.04–0.57), a Bf109 też ma AI —
  przypisanie strzałów wymaga zapisu obu botów z jednym zegarem. `+0x7b8` = 0 przez cały zapis (przy agresji 100
  seria nie maleje: −(1 − a) = 0).
- **Sesja z grą gospodarza:** gdy gospodarz serwera wszedł do gry, Mustang stał z `+0x46d` = 0 — krok pojazdu
  (0x1001ba7e) pomija wtedy AI; `+0x46d` ustawiają tylko zdarzenia umieszczenia w ProcessEvent (0x1001e3eb,
  0x1001f8c5) [kod + pomiar]. Pomiar z tej sesji odrzucony.
- Pętla zamknięta (19 odcinków, zapis C) po zmianach skanu — identyczna jak w Etapie 215 (w zapisie C brak aktora
  w promieniu 8 j.). Regresja 20/20 z nową bazą czasów (PROTOTYPE.md, Etap 216).

## Etap 217 — R13: ogień i obrażenia w ataku na stojącego klienta [kod + pomiar]

- **AIControls [kod]** (AfEngine 0x10036fd0…0x10037150): 8 kontrolek, min `+0x00 + 4i`, max `+0x20 + 4i`, wartość ±100
  `+0x40 + 4i` (SetValue 0x10037020), wynik `+0x60 + 4i` (GetRelative 0x10037100). AfAI trzyma je od `+0x364`:
  wartości od `+0x3a4`, wyniki od `+0x3c4`. Zakresy z pamięci serwera: 0 gaz ±255, 1 / 3 stery ±32, 5 ogień 0…1,
  6 broń dodatkowa 0…1.
- **Zapis F** (serwer w Wine, klient portu stoi w łazience, Mustang 100 Hz przez 100 s, położenie i wytrzymałość
  kukły klienta z pamięci serwera):
  - zadanie ataku 51.65 → 81.67 s — znów **30.0 s**;
  - ogień (kontrolka 5 = +100) przez **jedno myślenie**: 63.73–63.85 s, przy cos(nos, klient) 0.971; w następnym
    myśleniu cos 0.949 i ogień wyłączony — próg 0.96 jak w kodzie i porcie;
  - dwa trafienia po −3.0 (MGun) w tej serii;
  - dwa duże spadki (−28.6 przy 60.02 s, −38.4 przy 71.88 s) przy minięciu w 1.5–2 j., bez ognia i bez 0x7d od
    klienta — obrażenia ze zderzenia Mustanga z kukłą klienta, liczone na serwerze tylko pojazdowi z właścicielem
    (`+0x84`; reguła z Etapu 214, Mustang bez obrażeń). Kukła przesunęła się o ok. 0.1 j.
  - Sprostowanie Etapu 216: obrażenia klienta w zapisie E to w większości zderzenia, a nie strzały.
- **Port (lokalny pojedynek, gracz stoi, `OA_AI_SCAN`):** ataki ze skanu trwają 29.9 s; serie do stojącego gracza
  po ok. 9 myśleń (1 s) — przelot innej geometrii, porównanie z oryginałem wymaga zapisu pełnego stanu AfAI w czasie
  ataku (zapis G — w promieniu 8 j. się nie znalazł) — ✅ Etap 218 (zapis pełnego stanu w ataku, test decyzji 45/45).
- `oa_test_mcp` 0.4.9: `pamiec_zrzut` poprawiony (indeks modułów); działa po restarcie aplikacji Claude.
- Zachowanie portu bez zmian (tylko diagnostyka `OA_AI_SCAN`) — bez regresji.

## Etap 218 — R13: decyzje w ataku na stojący cel, bok celu z poziomego „prawo” [kod + pomiar]

- **Zapis I** (serwer w Wine, Mustang AI `+0xc07a8`, 146 pól: pełny stan AfAI z Etapu 215 + położenie / wytrzymałość
  kukły klienta, kontrolka ognia `+0x3b8`, cel zadania `+0x318`; klient portu postawiony w łazience zmienną testową
  `OA_NET_SPAWN_POS`): zadanie ataku 13.52 → 43.55 s (**30.0 s**), ogień w dwóch myśleniach 27.01 / 27.12 s przy
  cos 0.972 → 0.949 (próg 0.96).
- **Test decyzji z celem** (`tests/_replay.gd`: `OA_REPLAY_TARGET` — gracz portu w miejscu klienta, zatrzymany jak
  uśpiony pojazd; przy zadaniu 1 atak z czasem 30 − (t0 − `OA_REPLAY_TASK_T0`); stan AfAI tuż przed myśleniem,
  45 myśleń z okna ataku, w tym oba strzały): pierwotnie stery 12/45, lotki portu systematycznie słabsze (23 → 10,
  15 → 7, 8 → 4).
- **Przyczyna [kod]:** funkcja lotu AirCraft (0x1000a370) normuje na początku w poziomie zarówno przód `+0x40c`
  (0x1000a40f…0x1000a4a0), jak i **prawo `+0x3f4`** (0x1000a379…0x1000a40b): (x, 0, z)/|…|; bok celu =
  `rh·dh` (0x1000b9c7: iloczyn poziomego kierunku do celu z poziomym prawem), przód = `fh·dh`, cos3 z pełnym
  kierunkiem (0x1000b984). Port brał pełny wektor prawo 3D — w przechyle |bok| mniejszy o cos(przechyłu).
  Poprawione w powietrzu i na ziemi (`rh`). Próg „cel z tyłu” 36 (0x1000d850) i odbicie / pełny skręt zgodne.
- Po poprawce: stery 24/45 dokładnie, **38/45 w tolerancji ±1**, ogień **45/45**. Pozostałe przypadki graniczne:
  h² = 35.7 przy progu 36, cel prawie pod samolotem (h² ≈ 0.2), cel dokładnie z tyłu (znak boku) — czułe na
  położenie celu (przybliżone z kukły klienta, ok. 0.1 j.).
- Artefakt testu wyjaśniony: gracz portu przeniesiony w miejsce klienta miał resztkową prędkość (nie spał), więc
  `+0x434` (cel nadlatuje: c·|c| > 0.16·v²) zachodził przy v ≠ 0; kukła w zapisie stoi z v = 0 — w teście cel
  `simulate = false`.
- Testy Etapu 215 po poprawce: decyzje bez celu 24/24, pętla zamknięta 19 × 3 s identyczna (mediana 0.095 j.).
- Pętla zamknięta w ataku (4 odcinki × 6 s, faza myślenia z pierwszej zmiany sterów): zgodna 2–4 s w 3 z 4
  odcinków (Δ 0.02–0.17 j., nos ≤ 6°), potem rozbieżność. Odstępy myśleń oryginału w zapisie I: 0.108 i 0.120 s —
  faza nie jest ściśle co 9 kroków (dt przekazywane AfAI::Refresh do sprawdzenia w kodzie) — ✅ Etap 219: myślenie
  ściśle co 9 kroków, 0.120 s to próbkowanie zapisu.
- Regresja 20/20 z nową bazą czasów (PROTOTYPE.md, Etap 218).

## Etap 219 — R13: rytm myślenia, kolejka zadań, zerowanie sterów, kolejność kroku pojazdu [kod + pomiar]

Dane: zapis I Etapu 218 (atak Mustanga na stojącego klienta, 146 pól co 10 ms), testy `work/pomiary/etap219/`
(`runp.sh`, `batch.sh`, `decyzje.py`, `ster.py`, `por.py`, `run214.sh`, `t215/`).

- **Rytm myślenia [kod + pomiar]:** AfAI::Refresh (AfEngine 0x10036520): `+0x344 += dt`, przy `≥ +0x340` (0.1, konstruktor
  0x1003649f) myślenie z dt = `+0x344` i `+0x344 = 0`. Zmiany licznika `+0x430` w zapisach H / I: 926 myśleń, średnio
  0.10789 / 0.10800 s — co 9 kroków. „Odstępy 0.120 s” z Etapu 218 to próbkowanie: zapis idzie co 10 ms czasu ściennego,
  a gra wykonuje kroki partiami w klatce — próbka niesie 0, 1 albo 2 kroki (|Δpoz| ≈ 0 / 0.013 / 0.026 j.) [pomiar].
- **Kolejka zadań [kod + pomiar]:** czas myślenia w ms = ftol(`+0x344`·1000) (0x10036547; float32 9·0.012 → 108),
  AfAItaskScheduler::Refresh (0x10037710) przed myśleniem odejmuje go od liczników zadań (AfAItask::Refresh 0x10037360,
  int64: bieżące `+0x28`, w kolejce `+0x20`, opóźnienie `+0x18`; licznik > 999 000 ms = bez końca; ≤ 0 → usunięcie), potem
  najlepsze zadanie staje się bieżące (vtable+0x24). Zadanie ataku ze skanu trafia do kolejki w myśleniu z postrzeganiem,
  bieżące (zadanie `+0x304` = 1, cel `+0x318`) jest dopiero w następnym: zapis I — postrzeganie 13.41 s, zadanie i cel od
  13.52 s, koniec 43.55 s, 278 myśleń z zadaniem 1 = 30 000 / 108 zaokr. w górę. Port ustawiał cel w tym samym myśleniu
  i odejmował sekundy w locie — teraz `_task_refresh` (`pending_target` 10 000 ms → `scan_target` 30 000 ms, liczniki
  w ms, na początku `_think`).
- **Zerowanie sterów [kod]:** funkcja lotu AirCraft 0x1000a370 na początku zawsze wywołuje SetValue(3, 0) i SetValue(1, 0)
  (0x1000a4a4…0x1000a4c1) — lotki i ster wysokości są zerowane w każdym myśleniu; gaz zostaje. Port zerował je tylko
  w gałęzi bez celu, więc w gałęzi „cel tuż za plecami” (bez steru wysokości) zostawał stary ster zamiast wyrównywania
  |nos.y|·nos.y·200 (np. myślenie 23.57 s: oryginał −24, port −31).
- **Kolejność kroku pojazdu [kod + pomiar]:** AfVehicle::ProcessEvent: EulerODE (0x1001baf5) → ResetForceAndTorque /
  CalcAuxiliary → Physics typu (vtable +0xb4 = AirCraft 0x10003f40: siły, sondy, flaga ziemi `+0x464`, tłumienie;
  0x1001bb49) → odcinek A → DetectCollisions (0x1001befe) → SetPosAndTracePortals (0x1001c115) → vtable +0xb0 → licznik
  spoczynku → AfAI::Refresh (0x1001c453). IsOnGround (0x10020fc0) = bajt `+0x464`. Port liczył siły i sondy po zderzeniach
  — po kroku ze stykiem AI widziało flagę ziemi, której oryginał jeszcze nie ustawił (zapis I, 24.32 s: `+0x5e4` = 250,
  `+0x464` = 0; port: gałąź „na ziemi”, lotki −4 zamiast 0). `OaAircraft::tick` ma teraz kolejność oryginału
  (FLIGHT_MODEL.md „Etap 219”); odtworzenia Etapu 214 (7 odcinków zapisu B, stery z zapisu) bez zmian (Δ ≤ 0.074 j.).
- **Cel testu [pomiar]:** Etap 218 stawiał cel w (37.26, 13.09, 1.98) — położenie kukły klienta w zapisie I to
  (37.2862, 13.0931, 2.05249) przez cały zapis; przy odległości ok. 4 j. to ≈ 1° kierunku (gaz ±3). Poprawione w `runp.sh`.
- **Faza myślenia w odtworzeniu [test]:** `OA_REPLAY_THINK=auto` — akumulator z liczby kroków od ostatniego myślenia,
  kroki z |Δpoz| próbek, krok myślenia rozstrzygnięty okresem 9 kroków; `OA_REPLAY_TASK_T0=auto` — licznik zadania
  30 000 − 108·(myślenia od myślenia, w którym zadanie stało się bieżące).
- **Wynik [pomiar]:** test decyzji w ataku (45 myśleń): stery 24/45 (Etap 218) → **45/45**, ogień 45/45; testy Etapu 215 bez
  zmian (decyzje 24/24, pętla zamknięta 19 × 3 s — mediana 0.095 j.). Pętla zamknięta w ataku (4 × 6 s): odcinek 22.0 s
  zgodny przez 6 s (Δ ≤ 0.22 j., było 5.7 j.), 30.0 s przez 3.5 s (Δ ≤ 0.15 j.), 14.0 s ≤ 0.8 j., 36.0 s — rozbieżność od
  3 s (znak steru wysokości przy celu na wysokości nosa, `fwd.y < dir.y`, przełącza się co myślenie — granica).
- Regresja 20/20, 0 błędów, „przez ścianę” 6 (było 10), nowa baza czasów (PROTOTYPE.md, Etap 219).

## Etap 220 — R13: ocena przez sieć (serwer oryginału i serwer portu) [pomiar + kod]

Układ jak w Etapach 212–219: A_Clean_Fight, samoloty skryptu (Mustang Model8 `fe000011`, Bf109 Model9 `fe000019`) jako
boty serwera, serwer bez własnego samolotu (okno ustawień gracza), stojący klient portu w łazience
(`OA_NET_SPAWN_POS`, `OA_DF_SPAWN_IDLE`, `OA_NO_JOY`), klient dołącza ok. 35 s po starcie serwera.

- **Oryginał (Wine, zapis pamięci serwera 3 × 105 s co 50 ms, `work/test_mcp/logi/e220_o1…o3_*.csv`) [pomiar]:** Bf109 ginie
  „przez ścianę” (zdrowie −199 900) ok. 110 s od startu serwera w (28.07, 21.30, 13.20); Mustang — ok. 375 s
  w (36.40, 16.92, 0.15); klient trafiony raz (100 → 97, ok. 180 s od startu), zero zestrzeleń. Etap 212 (ten sam
  poziom): Bf109 52–73 s, Mustang ok. 560 s.
- **Port↔port (`work/pomiary/etap220/pp2.sh`, oba procesy `--fixed-fps 60`, 420 s czasu serwera, `OA_DMG` / `OA_NET_TRACK`)
  [pomiar]:**

  | `--seed` | Bf109 ginie | Mustang ginie | trafienia klienta (po 3 pkt) |
  |---|---|---|---|
  | 1 | 91.35 s | żyje 420 s | 11 (od 219 s; seria 7 w 1 s przy 338 s) |
  | 2 | 91.35 s | 148.45 s „przez ścianę” | 0 |
  | 3 | 91.35 s | żyje 420 s | 12 |
  | 4 | 91.35 s | 198.53 s | 5 |

  Bf109 w porcie ginie zawsze w tym samym miejscu (55.05, 18.57, port z 2.25) niezależnie od ziarna i chwili dołączenia
  (35.0–37.0 s); oryginał — w innym miejscu i w różnym czasie (52–111 s w trzech przebiegach).
- **Ziarno rand() [kod]:** Dogfighter.exe woła `srand(timeGetTime())` przy starcie (0x41609e), a AirCraft.type, AfEngine.dll
  i exe biorą `rand` z tego samego MSVCRT.dll. Port miał w `OaAircraft` własny ciąg MSVCRT z ziarnem 1 — teraz
  `OaAircraft.msvcrt_srand` z zegara przy starcie, a przy `--seed=N` z N (N = 1 → dotychczasowe zachowanie, regresja bez
  zmian). AirCraft.type woła `rand` tylko w dwóch miejscach (0x10003c2f — gałąź nieaktywnego samolotu `+0x208` = 0,
  0x100084b8 — zdarzenie 0x7d przy zderzeniu); odbudowa ciągu `+0x568` działa tylko przy właścicielu `+0x84` — dla botów
  ziarno nie zmienia lotu [kod + pomiar: przebiegi z ziarnem 2 przed i po zmianie identyczne]. Wspólny ciąg dla wszystkich
  wywołań rand() portu (znajdźki, wyładowania, dźwięki — dziś generator Godota) [uproszczenie].
- **Ocena:** decyzje pilota AI z tego samego stanu są zgodne z oryginałem (Etapy 215 / 219: 24/24, 45/45), lot i zderzenia
  z tego samego stanu też (Etap 214); wynik po kilku minutach zależy od drobnych różnic stanu (pętla zamknięta rozjeżdża
  się po 3–6 s, Etap 219) i w obu grach zmienia się między przebiegami (oryginał: Mustang 375–560 s, Bf109 52–111 s;
  port: Mustang 148 s – ponad 420 s, trafienia 0–12). Zakresy czasu życia się pokrywają; trafień klienta port ma
  w 2 z 4 przebiegów wyraźnie więcej niż jedyny pomiar oryginału (1) — do potwierdzenia większą liczbą przebiegów
  oryginału (R61). R13 zamknięte co do logiki (kod + test decyzji).

## Etap 228 — AfAIrouter z kodu: pamięć BuildPaths, identyfikatory węzłów, łącza (R80) [kod]
- **Sprostowanie Etapu 116:** identyfikator węzła to **kolejny numer dodania** (konstruktor węzła 0x100378c0: nazwa
  _strdup, `+0x4` = liczba węzłów), nie kolejność nazw. AddNode (0x10037d40) wstawia wpis do tablicy `+0xa000`
  posortowanej _stricmp (malejąco) tylko do wyszukiwania (GetNodeByName 0x10037ca0 — przeszukiwanie połówkowe).
  BuildFromWorld (0x10037f20) dodaje pokoje w kolejności CcWorld::GetFirstRoom / GetNextRoom (lista +0x78 dopisuje na
  początek — od ostatniego pokoju w pliku), więc remis w BuildPaths rozstrzyga ten porządek.
- Łącza: CcWorld::GetNextGlobalPortal (Cc 0x10011920 — lista świata, potem pokoje od ostatniego, w każdym lista +0xc,
  do której CcObject::AttachToRoom 0x100152b0 dopisuje portale na początek), tylko GetPortalType = 0. AddLink
  (0x100379b0) tworzy łącze (pozycja +0x70, oś +0x94) na początku listy (a, b) i (b, a) — to samo łącze w obu
  kierunkach — oraz next[a][b] = b, next[b][a] = a, koszt[a][b] = koszt[b][a] = 1. Potem wiersz i kolumna
  `frontyard` / `backyard` = 4 dla wszystkich 64 węzłów (0x10038007…0x10038076), także niesąsiednich.
- Tablice (indeks a·64 + b): next (+0x0), state (+0x1000), koszt float (+0x2000 — wspólna dla kosztu łącza i zapamiętanej
  drogi), listy łączy (+0x6000), węzły (+0xa000), liczba (+0xa100). GetNextLink (0x10037bc0) zwraca pierwsze włączone
  łącze listy (a, next) (0x10037b10).
- BuildPaths(a, b, poprz, koszt, tryb, granica) (0x10038080…0x100382c4) instrukcja po instrukcji: granica ≠ 0 i koszt >
  granica → 0; state = 2 → 0; najlepszy = granica; next znane — tryb 0 zwraca koszt + C, tryb 1 bierze najlepszy =
  koszt + C (gdy granica = 0 albo mniejszy) i **przegląda dalej**; next nieznane i state ≠ 0 → 0 (zapamiętane „brak
  drogi”). Sąsiedzi k (next[a][k] = k) w kolejności identyfikatorów, bez a i poprz; przy koszcie 0 przed każdym
  sąsiadem zerowanie state poza (a, b); k = b → najlepszy = koszt + C[a][b] i koniec; inaczej rekurencja z granicą =
  najlepszy, a przy r < najlepszy (albo najlepszy = 0) zapis C[a][b] = r − koszt i next[a][b] = k **tylko**, gdy
  r − koszt < C[a][b] albo C[a][b] = 0. Koniec: state = 1.
- Skutek: koszt 4 ustawiony z góry dla podwórek blokuje zapis dróg z podwórka do pokoi niesąsiednich i do podwórka
  z pokoi niesąsiednich (droga ≥ 5 nie jest mniejsza niż 4) — GetNextLink zwraca 0 i samolot leci wprost do celu.
  EnableLink / DisableLink (0x10037e30 / 0x10037e80) zmieniają tylko next[a][b] i next[b][a] (b / a albo 0xff),
  bez czyszczenia reszty pamięci.
- Port (`mission_game.gd`: `_rt_*`, `next_link`, `ai_path`): te same tablice, kolejność węzłów i portali, pamięć na całą
  misję. Diagnostyka `OA_RT_CMP=1` — wypisuje zapytania, w których pierwszy krok różni się od najkrótszej drogi
  [projekt własny]. Regresja: 18/20 bez zmian; AlliedMission10 146.15 → 176.55 s (frontyard → kids_room /
  entrance_hall: brak drogi), AxisMission10 321.18 → 371.82 s (entrance_hall → backyard) — obie kończą się sukcesem.
  Bez archiwum: węzły z kolejności pokoi JSON / portu [uproszczenie].

## Etap 277 — półszerokość wachlarza [kod]
`+0x440` = 0.1·√(h0² + h2²) z półwymiarów OBB (GetOBB vtable+0x50, pola +0x50 / +0x58) w konstruktorze AI
(AirCraft.type 0x1000951e…0x1000960c, 0x1000d7c0 = 0.1) — wzór portu potwierdzony (dawna [hipoteza]).
