# Obiekty interaktywne domu (AfEngine.dll)

Etap 64. Zachowanie klas Ia*, które nie mają własnej obsługi w `mission_game.gd`. Kod: `godot/scripts/interactives.gd`
(klasa OaInteractives). Drzwi, przełączniki, IaFlammable i IaBreakable opisują EFFECTS.md, WEAPONS.md i komentarze
w `mission_game.gd`.

Oznaczenia: [kod] — odczytane z kodu, [wniosek] — wywnioskowane (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), [uproszczenie] — świadome odstępstwo.

## Gdzie występują

| Klasa | Gdzie | Węzeł |
|---|---|---|
| IaBlind | AlliedMission1–10, AxisMission7 (IAOB) | RollCurtain01 |
| IaWindow | AM4, AM7, AM10, AxM5, AxM9, AxM10 (IAOB) | window0…, window_basement |
| IaHatch | AlliedMission4 (IAOB) | hatch01 |
| IaMailbox | świat allied_10 (INS3) | mailbox |
| IaElevator | świat axis_8 (INS3) | elevator_garage |
| IaBathtub | światy df_7 (A_Clean_Fight) i allied_5 (INS3, Etap 208) | bathtub_3 |
| IaIroningboard | świat axis_4 (INS3) — bez zachowania w porcie | ironingboard |

## Dane INS3 należą do węzła-właściciela

Silnik (0x1002b150) tworzy obiekt dla węzła CcNull, który ma dane INS3. Nazwą obiektu jest nazwa tego węzła [kod].
Napis +0x40 rekordu INS3 tej nazwy nie wyznacza: dla rolet jest pusty, a przy węźle „mailbox” brzmi „mailbox_3”
[dane CCF]. Prototyp szuka więc bloku węzła, w którym leży INS3 [dane CCF]:
- znacznik 0x4200 (u16) i rozmiar (u32);
- zaraz po nim 0xf010, a w nim 0xf020 z długością (u32) i nazwą.

Funkcja: `_ins3_owner` w `mission_game.gd`.

## GetByName

Cc.dll 0x1000fa80 przeszukuje całe poddrzewo [kod]. Porównanie nazwy (0x100014d0) zależy od flagi [kod]:
- flaga 1: `_stricmp`;
- flaga 0: `strncmp` z długością szukanego napisu, czyli dopasowanie przedrostka. Dlatego „smoke” znajduje węzły
  smoke0 i smoke4, a „normal” znajduje normal0.

## Hierarchia węzłów w Godocie

Dom w Godocie jest spłaszczony: wszystkie węzły są dziećmi korzenia domu. Godot zmienia też nazwy powtarzających
się dzieci, np. „hatch” → „hatch2”. Obiekty ruszają węzłami w układzie rodzica z CCF, więc hierarchię trzeba odtworzyć.
- `oa_mission.cpp` podaje dla każdego obiektu świata kolizji pole `chain`: pełny łańcuch przodków od najbliższego,
  „m:mesh” albo „n:CcNull”.
- Przykład: car_1 → `m:elevator/n:elevator_garage`. Samochód wisi pod meshem podnośnika i opada razem z nim.
- `interactives.gd` buduje z łańcuchów „rig” (położenia względne węzłów). Zmiany nakłada od rodzica do dziecka.
- Układ gry → Godot to odbicie z: przesunięcie wzdłuż z ma przeciwny znak.
- Kąty węzła (Etap 66, Cc.dll) [kod]:
  - SetAxisRotation (0x1000e910) przełącza węzeł na tryb kątów (+0x90 = 1);
  - macierz powstaje w 0x1000eae1 jako M = Rz·Rx·Ry (flaga +0xdc = 0) z obrotów wierszowych 0x10002390 (z),
    0x10002290 (x) i 0x10002310 (y), każdy mnożony z prawej;
  - obrót z działa więc pierwszy, w układzie węzła.
- Po transpozycji do bazy Godota i odbiciu z [kod + przekształcenie układu]:
  - kąt z gry θ daje obrót Godota wokół z o −θ;
  - kąt x gry φ daje obrót Godota wokół x o +φ.
- Kierunek klapy strychu wynikający z kodu zgadza się z obrazem z Etapu 64.
- Etap 66 poprawił znaki dla klapki i chorągiewki skrzynki (były +θ) oraz dla dźwigni podnośnika (była −φ).
- Wałek rolety obraca się w układzie rodzica (0x1000bfc3: M·Rz), czyli w Godocie mnożeniem z lewej o −kąt.

## IaBlind — roleta (0x1000b6f0…0x1000c7f0)

Typ: 0x1000b6f0(db, "shade", "roll", 1.0, 0.4, 4.0, 4.0) [kod]. Pola:
- +0x88 = 1.0 — przyspieszenie podnoszenia;
- +0x8c = 0.4 — przyspieszenie opuszczania;
- +0x90 = 4.0 — obrót wałka;
- +0x94 = 4.0 — czas samoczynnego podniesienia.

Próbki: curtainup (8), curtaindown (7) [kod].

Instancja startuje zamknięta (+0x3ed = 1) [kod]. Zdarzenie 0x73 ustala dwie wysokości [kod]:
- zamknięcia: y węzła shade;
- otwarcia: y + atof(INS3 +0x84) = 4.5.

Zdarzenia [kod]:
- 0xbd — podnoszenie, próbka 8;
- 0xbe — opuszczanie, próbka 7;
- 0xc0 — blokada, 0xc2 — odblokowanie.

Ruch (0x76/0x78) [kod]:
- v += dt·przyspieszenie, potem y ± v na klatkę. Ruch zależy od liczby klatek, jak w oryginale.
- Wałek obraca się o ±4·v wokół osi z rodzica (M·Rz).
- Zamknięta roleta z +0x94 ≠ 0 liczy czas. Po 4 s wysyła 0xbd do siebie i do skryptów, czyli podnosi się sama.

Trafienie pociskiem (ProjectileCollision 0x1000baa0, tylko w spoczynku i bez blokady) [kod]:
- zamknięta: otwiera tylko przy +0x94 = 0;
- otwarta: zamyka.

Rolety mają +0x94 = 4, więc strzał tylko opuszcza podniesioną roletę.

## IaHatch — klapa strychu z drabinką (0x10011850…0x100124f0)

Próbka 9 hatchopen [kod]. INS3 +0x84 to długość wysuwu P; dla hatch01 P = 4 [kod].

Trafienie (0x10011ae0): gdy klapa jest zamknięta i drabinka się nie wysuwa, wysyła 0xbd do siebie i do skryptów [kod].

Zdarzenia [kod]:
- 0xbd (bez blokady): próbka 9, początek ruchu;
- 0xc0: blokada, tylko gdy klapa zamknięta;
- 0xc2: odblokowanie.

Ruch klapy (kąt z węzła, CcAxisRot +0xd8) [kod]:
- d = 0.27^dt;
- v = d·v − 1.36986·0.108·cos θ·(d − 1);
- θ −= 36·v·dt.

Klapa opada do −π/2 i waha się z tłumieniem. Kierunek obrotu sprawdziłem na zrzucie: przy +θ klapa unosiła się do
strychu [pomiar: zrzut; kolejność osi i znak +π/2 — Etap 257 [kod]].

Drabinka (t += 2·dt) [kod]:
- piece1 wysuwa się wzdłuż z rodzica: z0 − (t − 1) dla 1 < t < P + 1;
- piece2 tak samo dla 2 < t < P + 2, na końcu próbka 9.

Impuls od wybuchów (zdarzenie 0x7b, 0x1001207b) [kod, Etap 69]: bez blokady (+0x3f9 = 0) prędkość klapy
+0x3e0 += (punkt.y − węzeł.y)·wektor.x·(±4e-7, znak punkt.x > 0). Przy impulsie wybuchu (|wektor| ≤ ~50·k) zmiana
rzędu 1e-4 rad/s — niewidoczna, więc pominięta świadomie [uproszczenie bez wpływu]. Etap 92: zostaje — nie
ustalono też, czy pętla wybuchu wysyła 0x7b obiektom interaktywnym (port: tylko pojazdom) (OQ 63).

## IaMailbox — skrzynka na listy (0x10013cf0…0x10014a30)

Węzły: „hatch” (klapka) i „flag” (chorągiewka). INS3 +0x84 to kąt opuszczenia chorągiewki: 90° [kod].
Próbka 14 metalsqueek [kod].

Trafienie wielokąta hatch_1 albo hatch_2 (gdy skrzynka się nie rusza) wysyła 0xc7 [kod]. Wtedy:
- próbka 14;
- klapka zaczyna ruch z v = −0.0025;
- chorągiewka opada.

Ruch klapki [kod]:
- v = d·v − 1.36986·0.108·cos(θ + π/2)·(d − 1);
- θ −= 68·v·dt — klapka waha się wokół π;
- po pierwszym przekroczeniu π: 0xbd do skryptów;
- po 10 s zamykanie θ −= dt do kąta początkowego;
- po 11.5 s chorągiewka wraca w górę.

Chorągiewka porusza się z prędkością 1.5 rad/s [kod].

## IaElevator — podnośnik samochodowy (0x1000e380…0x1000f3e0)

Węzły: „elevator” (y), „lever” (kąt x, +0xd0), „trigger” [kod]. INS3 +0x84 „30\r\n-3.625” oznacza [kod]:
- cel dźwigni: kąt początkowy + 30°;
- dół: y0 − 3.625.

Próbki [kod]:
- 10 elevatoralarm (pętla);
- 11 elevatorfall;
- 12 elevatorsmash;
- 13 elevatoron.

Trafienie trigger albo lever (0x1000e740) działa tylko, gdy podnośnik się nie rusza i od ostatniego trafienia minęły
≥ 2 s [kod]:
- w alarmie: stop 10, 0xbe do skryptów, dźwignia wraca;
- poza alarmem: 0xc7. Wtedy próbka 10, 0xbd do skryptów, dźwignia do przodu (2.5 rad/s).

Ruch (0x1000ecac…) [kod]:
- alarm 8.5 s → próbka 11, opadanie;
- opadanie krokami 10 ms: v += 0.002, y −= v;
- poniżej dołu: odbicie y = 2·dół − y, v ·= −0.5;
- gdy v < 0.04 i y jest poniżej połowy: próbka 12 (raz);
- 10.5 s od początku alarmu: stop 10, próbka 13, podnoszenie 0.8/s, na górze stop 13;
- po powrocie dźwigni: 0xbe do skryptów.

Zgniecenie (0x1000f210) [kod]: dla pojazdów (vtable+0x94) w tym samym pokoju (vtable+0x68) odcinek PhLine od
położenia pojazdu (vtable+0x5c) w górę o długość opadnięcia w tej klatce: pokój podnośnika (+0x30), bez portali
(+0x34 = 0), z obiektami dynamicznymi (+0x35 = 1) i BSP statycznym, dwustronnie (+0x37 = 0), bez własnego BSP
pojazdu (vtable+0x3c / +0x38). Gdy obiekt najbliższego trafienia (0x1007c204) ma właściciela (+0x19c) = podnośnik,
pojazd dostaje 0x7d z 9999 (0x461c3c00) od podnośnika.
Etap 119: pokój podnośnika to AfInteractive::GetRoom (AfEngine 0x10017300 → węzeł +0x110, +0xf4) porównywany
wskaźnikiem z pokojem pojazdu (0x1000f298); `elevator_garage` (allied_9, axis_8) leży poza Rooms/, więc jego pokój
to świat i zgniecenie nigdy nie zachodzi [kod]; port: pokój `@world` — żaden pojazd nie ma tego pokoju.
Etap 92: port robi ten sam odcinek po BSP (`trace_line_flags(…, true, true, false, true)`, ciało trafione przez
`OaAircraft.world_body_node` porównane z węzłami obiektu); prostopadłościan siatki zostaje tylko bez danych BSP.
Sprawdzenie (`OA_ELEV=1`, `tests/_elev.gd`, AxisMission8): podnośnik ma szyny, środek jest pusty — samolot pod
szyną zgnieciony po 11 s (alarm 8.5 s + opadanie), zdrowie −9899; pod środkiem — bez zgniecenia, jak w kodzie.
**Sprostowanie (Etap 183) [kod + dane]:** węzeł `elevator_garage` ma w CCF klucz pokoju `garage` (pole room CcNull
w sekcji instancji); CcRoom::LoadSceneCcf szuka pokoju po kluczu (0x100222d0) i do świata dopina węzeł tylko bez
trafienia (0x10028bba…). Wszystkie 2408 węzłów CcNull 29 domów mają pokój — wniosek Etapu 119 („poza Rooms/ = świat”)
wynikał z drzewa węzłów portu, nie z danych. Port: `extras.ccf_room` (ccf2gltf 0.7.3) w `_level_room_of`; zgniecenie
podnośnikiem `elevator_garage` działa dla pojazdów w pokoju `garage`.

## IaWindow — szyba (0x10014a30…0x10015280)

Szyba to IaBreakable z flagą zrzutu 0, więc nie zostawia znajdziek [kod].
- Zdrowie 20, próbka 3 breakglass [kod].
- Zdarzenie 0xbb [kod]: węzły „normal…” ukryte z wyłączonymi zderzeniami, „broken…” widoczne. Na starcie (0xbc)
  „broken…” są ukryte.
- ProjectileCollision (0x10014d80): kierunek odłamków to ± oś z węzła, zgodnie z kierunkiem pocisku [kod].
- Rozbicie (slot 0xc4, 0x10014f40): szablon „shards” z `Graphics\Effects\Objects\Shards\Shards.ccf` (12 odłamków
  „shard%d”) [kod]. Szczegóły odłamków: EFFECTS.md.
- Etap 92 [kod]: gromada w położeniu węzła okna (+0x84); położenie każdego odłamka z szablonu obrócone macierzą
  węzła (+0x58, bez skali, 0x100150bf…), macierz odłamka = macierz węzła · skala węzła (+0x80). Szablon nie jest
  dopasowywany do wymiarów szyby — port wcześniej skalował go do prostopadłościanu szyby (odłamki rozciągnięte
  na całe okno). Zrzuty przed / po: `work/pomiary/etap92/win_cmp.png`.

Obrażenia zadaje trafienie pociskiem w siatkę szyby oraz wybuch (`damage`).

## Diagnostyka

- `OA_IA="czas:Typ:część;…"` (`tests/_ia.gd`): strzały w części obiektów i stan co 0.5 s. `OA_IA_POS=1` dodaje
  położenia siatek. Typ „BASE” niszczy pierwszą bazę.
- `OA_IATREE` (`tests/_ia_tree.gd`): poddrzewa i metadane węzłów.
- `tests/_ins3ctx.gd`, `tests/_strfind.gd`: kontekst bajtów INS3 i napisy w plikach gry.
- Zrzuty: `work/pomiary/etap64/` (blind_*, hatch_*, mail_*, elev_*, smoke_*).

## IaBathtub (Etap 208)

Adresy AfEngine: typ 0x10008cf0 (próbki waterin 0x10, waterout 0x11, knobturn 0x12), instancja 0x10008f20
(0x450 B, pełna), ProcessEvent 0x100092e0, trafienie pociskiem 0x10009060 (slot 28) [kod].
- Węzły (0x73, 0x10009319…): surface01…surface13 (13 klatek powierzchni wody; wszystkie ukryte, od drugiej bez BSP),
  handle (korek, kąt z), knob_left / knob_right (kurki), strale01…03 (strumień z kranu), faucet (kran — tylko trafienie).
- Poziom: maks. = y surface01, min. = maks. − INS3 wiersz 1 (df_7: −2.0 … −4.4); strumień: góra = y strale01,
  długość = INS3 wiersz 2 + (maks. − min.) (4.34) [kod + pomiar pamięci klienta oryginału].
- Trafienie (tylko serwer, nie w ruchu): handle przy pełnej → opróżnianie (0xc5), faucet / kurki przy pustej →
  napełnianie (0xc6).
- Ruch (0x100096ee…): opróżnianie — korek −1.6 rad/s do −1, poziom −0.2 j/s, przy min. koniec próbki 0x11 i powrót
  korka; napełnianie — poziom +0.2 j/s, kurki obracają się w pasmach 0.75 od dna i od góry (sin(Δ·4π/3)·3·dt), przy
  górnym paśmie raz knobturn i koniec waterin; strumień skracany wzorami 0x1000a7b2…; klatki powierzchni co 0.09 s,
  strumienia co 0.15 s (strumień widoczny tylko, gdy woda leci); bieżąca klatka powierzchni przechylona o 0.02 rad.
- Uproszczenia portu: kierunek obrotu kurków z założenia. Etap 224 (R71): klatki i woda kolizji — patrz niżej.

## Etap 224 — wanna: klatki powierzchni i woda kolizji (R71) [kod + pomiar]
- Klatki powierzchni (0x1000978a…): bieżąca klatka co tik — jednostkowa → Ry(π/2) → Rx(0.02·cos t) → Rz(0.02·sin t),
  mnożenia wierszowe (osie układu rodzica). Ry(π/2) to podstawa z CCF (w Godocie już Ry(−90°) w bazie węzła), więc
  port składa przechył w osiach rodzica: `b0⁻¹ · Rz · Rx · b0` dla bieżącej klatki, pozostałe klatki bez obrotu
  (interactives.gd `_bath_place`) [kod]. Wcześniej przechył w osiach lokalnych bez uwzględnienia podstawy.
- Etap 257 — znaki [kod 0x1000987d…0x1000999c + rachunek]: obrót wierszowy z prawej (y' = c·y + s·z, x' = c·x + s·y)
  to w kolumnach Rx(−a) i Rz(−b); odbicie osi z portu zmienia znak tylko obrotu wokół x, więc w Godocie Rz(−b)·Rx(a)
  (port do Etapu 256: Rz(+b) — kołysanie po okręgu w przeciwną stronę).
- Woda w świecie kolizji: pomiar (AlliedMission5, `OA_TEST_BATH=2`) — trafienie wody kolizji podąża za wysokością
  węzła powierzchni (15.507 → 13.510 → 14.907 przy opróżnianiu / napełnianiu) [pomiar]; dawna uwaga „stała wysokość”
  była nieaktualna.

## Etap 226 — impuls wybuchu 0x7b dla obiektów interaktywnych (R72) [kod]
Pętla wybuchu wysyła 0x7b wszystkim aktywnym aktorom w promieniu (AfFX 0x10006c94…, tylko IsActive), więc także obiektom
interaktywnym. Wspólna obsługa AfInteractive (AfEngine 0x10015930 → 0x10016b49): przy `+0x3b8` = 0 zeruje `+0x3c0/+0x3c4`
i przykłada CcRigidBody::ApplyImpulse(0.1·impuls) do bryły `+0x220`; klapa strychu ma własną gałąź (0x1001207b: ±4e-7
zależnie od znaku `+0x11`, · Δy · `+0x1d` do `+0x3e0`). Port nie przykłada impulsu obiektom interaktywnym (nie mają bryły
sztywnej) [uproszczenie]; klasy z `+0x3b8` = 0 — OQ 63 / R87.

## Etap 270 — komu wybuch przykłada impuls (R109) i kosiarka IaLawnmower (R119) [kod]
**Impuls 0x7b.** `+0x3b8` = 0 ustawia tylko konstruktor bazowy AfInteractive (AfEngine 0x100155a0 → 0x10015616), a funkcja
przygotowania obiektu bez modelu `+0x3b0` zmienia go na 1 (0x100157d6). Wszystkie klasy pochodne w AfEngine (konstruktory
wołające 0x100155a0: 0x10008f34, 0x1000b945, 0x1000e604, 0x1000f636, 0x100119a4, 0x10012465, 0x100127f4, 0x10013e34 i cztery
pośrednie) ustawiają `+0x3b8` = 1, podobnie IaLawnmower w Interactive.type (0x10002ba8). Bez zmiany zostaje tylko IaFootball
(Interactive.type: PhSphere, CcRigidBody, CcConstraint) — tej klasy nie używa żaden obiekt, poziom ani skrypt w danych
(brak `.object`, INS3 i CreateActor; `Graphics\Furniture\Football\Football.ccf` to zwykły mebel) [pomiar danych]. Impuls bryły
sztywnej nie dotyczy więc żadnego obiektu w grze; zostaje gałąź klapy (±4e-7 rad/s, OQ 63) [uproszczenie bez wpływu].
Wniosek R109: brak różnicy widocznej, port bez zmian.

**IaLawnmower (Game\Types\Interactive.type, biblioteka z nazwanymi importami).** Jedyne użycie: AlliedMission10_setup.afs —
CreateActor „IaLawnmower”, „Watchyourfeet”, frontyard (kurs jak początek trasy). Do Etapu 269 port tworzył zwykłego
aktora naziemnego bez zachowania (zdrowie 100 — mógł zginąć od pocisków). Z kodu:
- typ (0x10002890, Load 0x100029e0): próbki lawnmoverstart 0x13, lawnmoveron 0x14 (pętla), lawnmoverstop 0x15, promienie
  15 / 40;
- instancja (0x10002b70): AfInteractive (bez zdrowia), `+0x3b8` = 1, węzły WheelFL / FR / BL / BR przełączone na kąty;
- Refresh (vtable+0xa4, 0x10002da0) przy aktywnym obiekcie: przy pierwszym wywołaniu AfPathRecord(0.1) z
  `game\missions\path.dat` (0x100031b0) i przeniesienie obiektu na początek nagrania; rozruch / zatrzymanie prędkości
  odtwarzania ±dt·0.5 (do 1 → pętla 0x14; do 0 → koniec jazdy); jazda: AfPathRecord::Playback(położenie, kąty, dt·v);
  koła: skręt s = s·0.5^dt + (1 − 0.5^dt)·Δkurs·0.0003 (Δkurs = 5. liczba bieżącego wpisu), kąt z każdego koła
  −= |Δpoz|·dt·v·0.0006, przednie koła — kąt y = s + y startowe;
- ProjectileCollision (vtable+0x70, 0x10003130; wołane przy trafieniu pociskiem — NfProjectile 0x100361d6): gdy nie trwa
  rozruch ani zatrzymanie — stojąca rusza (0x13, rozruch), jadąca staje (stop 0x14, 0x15, zatrzymanie).
- AfPathRecord::Playback (AfEngine 0x10039ee0): odcinki 0.1 s z prędkościami Δ·10/32768 (położenie) i Δ·10/65536 (kąty);
  po ostatnim wpisie powrót na początek w jednym odcinku (kąty zawinięte do (−π, π]) i od nowa — trasa w pętli (83.3 s).
Port: `scripts/lawnmower.gd` (`OaLawnmower`), aktor rodzaju „interactive” (bez obrażeń, poza wyborem celu), koła przepięte
pod węzły obrotu (siatki z `ccf_parent` WheelXX), trafienie bezpośrednie pociskiem → `projectile_collision` (weapons.gd).
[uproszczenie] GetCurrentData tuż po zawinięciu nagrania czyta w grze 12 B sprzed bufora — port bierze zero.
Test `OA_E270_LAWN=1` (AlliedMission10): położenia zgodne z `tools/pathdat.py`, rozruch i zatrzymanie po 2 s, ruch wzdłuż
osi +Z gry obiektu (ta sama konwencja kątów co CreateActor); zrzuty `work/pomiary/etap270/`. Porównania z Wine nie robiłem.
