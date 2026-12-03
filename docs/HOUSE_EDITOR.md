# Edytor domu (HouseEditor) — Etapy 79–81 (części A, B, C)

Edytor poziomów pojedynku z menu głównego (pozycja 6 „hi_houseedit”). Scena `godot/scenes/house_editor.tscn`,
skrypt `godot/scripts/house_editor.gd`; formaty plików — `godot/scripts/house_level.gd` (`OaHouseLevel`).
Źródło: Dogfighter.exe (funkcje 0x424400–0x435c00; adresy niżej), Cc.dll (kamera, obrót), AfEngine (okna).

Oznaczenia: **[kod]** — odczytane z kodu; **[wniosek]** — wywnioskowane (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]); **[uproszczenie]**; **[projekt własny]**.

Część A (Etap 79): ekran, przyciski, kamera, pokoje, piętra i mapa, okna Nowy / Wczytaj / Zapisz / Wyjście,
wczytanie i zapis `.level` + `.afs`, użycie zapisów w pojedynku. Części B i C (wstawianie i edycja obiektów,
pozycje startowe — Etap 80, sekcja „Część B”); część C (obiekty interaktywne domu i okna ustawień — Etap 81,
sekcja „Część C”).

## Ekran **[kod]**

- HouseEditor (ctor 0x4244f0, Render 0x424a10): tło 12 kafli `Graphics\Frontend\HouseEditor\editor_0…11`
  (0x424e30: wiersze y 0 / 256 / 384 / 448, kolumny co 256), pod nimi okno kamery albo mapa; muzyka `cd_play 3`;
  przycisk wyjścia (id 0xf) i panel typów obiektów (0x431570, część B).
- Kolejność rysowania: mapa (0x42eb10) albo widok 3D z nazwą pokoju (0x42b450) → kafle → okna podrzędne → przyciski
  (obrazy, 0x424030) → podpowiedź.
- Okno kamery: CcCamera::SetWindow(35, 35, 555, 345), środek (295, 190) (0x42b8d0).

### Przyciski (FUN_00424270 / GadButton)

| id | funkcja | prostokąt | obraz (położenie) | klawisz DIK | podpowiedź |
|---|---|---|---|---|---|
| 0 | mapa | 581,186 31×37 | map_1 (576,183) | M | 708 |
| 1 / 2 | piętro wyżej / niżej | 581,133 31×52 / 581,224 31×48 | scroll_1 / scroll_2 | num+ / num− | 709 / 710 |
| 3 / 4 / 5 | mebel / akcesorium / zabawka (część B) | 293,418 / 340,418 / 388,418 | object_type_1…3 | — | 711 / 713 / 712 |
| 6 | okno kamery | 35,35 520×310 | — | — | — |
| 7 | kamera swobodna | 226,408 39×38 | cam_free (214,416) | spacja | 704 |
| 8 / 9 | obrót przeciwnie / zgodnie z zegarem | 151,405 23×42 / 175,405 25×42 | cam_rot_left (143,395) / cam_rot_right (176,395), cam_rot_off (144,416) | ← / → | 703 / 702 |
| 10 | zbliżenie | 98,406 36×45 | cam_zoom_1↔2, wyłączony 3/4 (84,352) | ↓ | 701 |
| 11 | pochylenie | 40,406 38×45 | cam_tilt_1↔2, wyłączony 3/4 (24,352) | ↑ | 700 |
| 12–14 | wczytaj / zapisz / nowy | 458,367 / 506,367 / 458,414 | housebuttons_1…3 (449,352) | L / S / N | 705 / 706 / 707 |
| 15 | wyjście | 506,414 49×50 | housebuttons_4 (449,352) | Esc | 714 |

- Obraz przycisku (0x423920): `(x, y, obraz, stan pokazania s1, stan ukrycia s2, obraz przycisku wyłączonego)`;
  SetState (0x423bc0): s1 == stan → widoczny, s2 == stan albo stan 4 i s2 ≠ 0 → ukryty; SetImage (0x4239a0) pokazuje
  tylko obraz o danej nazwie; rysowanie (0x423810): wyłączony przycisk (+0x30 = 0) z obrazem zastępczym rysuje ten
  obraz. Klawisz (0x4238b0): wciśnięcie → stan 1, puszczenie → stan 2. Dźwięki: button_down (stan 1), button_up
  (stan 2), freecam (kamera), switch (zbliżenie, pochylenie) z `Sound\Frontend`.
- Akcje (0x428d50): przyciski 0–11 przy wciśnięciu (zdarzenie 1), 12–14 przy puszczeniu (zdarzenie 2).
- Podpowiedź: jak w pokoju malowania — GadTextbox 0xf0111120 w mysz + (28, 10), dół ≤ 470, prawa ≤ 630
  (inaczej w lewo o 40 + szerokość) (0x424b05).

## Kamera **[kod]** (0x42ab80, 0x42b8d0, 0x42ba20)

- **Stała** (domyślna): cel T = `<pokój>_aim` (albo środek zaznaczonego obiektu — część B); przesunięcie
  `o = <pokój>_cam − aim`; pochylenie: `o.x, o.z × 0.5`, `o.y × 1.5`; obrót `o` wokół Y o `idx · π/4`
  (idx 0–7, przycisk 9: +1, przycisk 8: −1, z zawinięciem — 0x42b9d0); zbliżenie: `o × 0.5`; położenie
  `p += (T + o − p) · min(2dt, 1)`; kąty ku celowi z `min(10dt, 1)`: kurs `atan2(dx, dz)`, pochylenie
  `atan2(dy, √(dx² + dz²))`, przechył = różnica kursu × 0.2. FOV 50, odcięcie 8–500.
- **Obrót** CcCoord3d::RotateByVector (Cc.dll 0x1002b9c0, wzór Rodriguesa): dla osi Y `x' = x cos θ − z sin θ`
  w układzie gry, czyli po odbiciu Z ten sam kąt θ co `Vector3.rotated(UP, θ)` w Godocie.
- **Swobodna** (przycisk 7): FOV 90, odcięcie 0.1 (0.25 po przebiegu tła w 0x42b450 — przyjęte 0.25), dal 500;
  start w `<pokój>_import_aim` (albo aim); przyciski 8–11 wyłączone (obrazy wyłączone); ruch tylko przy
  wciśniętym LPM w oknie (+0x473, kursor ukryty): ↑/↓ ± oś przodu kamery, ←/→ ∓ oś prawa, prędkość +1 na klatkę,
  tłumienie `× max(0, 1 − dt) · 0.85` (też przechył), przesunięcie `× min(2dt, 1)` kulą 0.4 (0x42a4d0); mysz:
  kurs += dx · 0.004, pochylenie −= dy · 0.004 (zdarzenia 7/8 w 0x427a00).
- Światło za kamerą (+0x4e0, parametry 5 i 9 — zasięg) w pokojach z flagą +0x4c — OmniLight o zasięgu 9 [uproszczenie: CcLight punktowe z oświetleniem wierzchołków Cc].
- **Rysowanie** (0x42b450): CcCamera::SetRoom + Render — obraz od pokoju kamery, sąsiednie pokoje przez portale.
  W prototypie w trybie stałym rysowane są tylko siatki i obiekty bieżącego pokoju [uproszczenie: bez sąsiednich
  pokoi przez portale]; w swobodnym — cały dom. Kolizja kamery swobodnej: fizyka Godota (kula 0.4, ślizg)
  zamiast BSP domu, pokój kamery z prostopadłościanów siatek pokoju [uproszczenie].

## Pokoje, piętra, mapa **[kod]**

- Pokój dostępny (0x42b640 / 0x42b700), gdy świat ma węzły `<pokój>_aim` i `<pokój>_cam`; wtedy aim, cam,
  punkt startu kamery swobodnej (+0x480), CcCamera::SetRoom i 0x42e9e0: napis pokoju (ROOM, `@NNNN` → tekst) i piętro
  (gdy bieżące piętro ma mapę). Na start (0x429c80) — pierwszy dostępny pokój z listy ROOM. Dostępne pokoje 9 światów:
  df_1 kuchnia / jadalnia / salon, df_2 sypialnia rodziców / 3 strychy, df_3 hol / górny hol, df_4 pokój dziecięcy,
  df_5 piwnica, df_6 jadalnia / salon, df_7 pokój siostry / łazienka, df_8 pralnia / podwórko, df_9 garaż / ogród.
- Napis pokoju (0x42b450, 0x428cd0): po zmianie pokoju k = 1, co klatkę `k −= dt · k · 4`; tło Fill(0xd0000030,
  83, 323 + 30k, w + 4, h + 4) (GtScreen +0x78 = Fill z alfą 0, Cc.dll 0x10045550), napis aeroplane w
  (85 − (w + 50)k, 325).
- Piętro ± (0x42e840, piętro 0–5): pierwszy pokój z ROOM o tym piętrze, który jest dostępny; kamera w punkcie startu;
  gdy piętro ma mapę — przenikanie od 0 (+0x554, `+= 3dt`, 0x42ed70) z poprzedniego piętra (+0x54c).
- Mapa (0x42e730, 0x42eb10): przełącznik wyłącza przyciski 7–11; obrazy `MIMG _1` (256 px) i `_2` obok, w
  ((520 − 320)/2 + 35, (310 − 256)/2 + 35) = (135, 62), alfa nowej mapy `ftol(fade · 255)`;
  poprzednia rysowana po nowej (na wierzchu) z alfą 0xff − a, gdy fade < 1 [kod 0x42ec1f…0x42ec66]; szum: pola 32×32 na 640×384 z losową teksturą noise1…8, kolor szary 127 + (rand >> 10),
  pod kaflami — widać go tylko w oknie kamery.
- Klik w mapę (0x4290eb): bajt maski `.msk` (320×256 = 0x14000 bajtów, wczytany w 0x42e470) pod kursorem = id
  pokoju (pierwszy znak ROOM); dostępny pokój → kamera w punkcie startu, mapa zamknięta; niedostępny — okno
  komunikatu 216 „That room is not available in this house scene.” (229 „Message”, okno 0x423160).
- Pliki map: maski w `Graphics\Frontend\HouseEditor\Maps\*.msk` (Resource), obrazy w tym katalogu w archiwum
  języka (napisy na mapach) — grupa tekstur „…\HouseEditor\Maps” (0x426ced).

## Okna **[kod]** (układy `Game\Layout\He*.txt` — położenie ramki i wymiary, AfWindow::LoadLayout)

Styl 1 (ramka `frame_*`, podpis aeroplane). Gadżety w pliku układu w kolejności odwrotnej do tworzenia.

| Okno | Układ | Zawartość |
|---|---|---|
| HeExit (0x4250a0) | 175,180 255×70 | tytuł 227, tekst 228 (30,10), Tak (20,25 w 115) / Nie (125,25); Tak → menu główne |
| HeNewLevel (0x430900) | 175,101 265×270 | tytuł 226, lista 10,10 220×180 z napisami chunku NAME światów `Game\Worlds\Dogfights\*.world` (z kodem „extra” także `Game\Worlds\*.world`), Wybierz (0,200 w 265) / Anuluj (0,225); wybór → 0x429c80 |
| HeLoadLevel (0x42f770) | 70,99 475×230 | tytuł 217, lista `User\Save\Levels\*.level` 10,10 255×200, opis 305,10 150×80 (tło 0x4f202060): „218\n %s\n\n219\n %d\n” (nazwa domu z NAME świata, liczba OBJE + MODL), Ładuj (295,170 w 175) / Anuluj (295,190); „Add objects only” (30) tylko z kodem „extra” |
| HeSaveLevel (0x42ff00) | 110,101 445×230 | tytuł 221, lista 10,10 240×180, pole nazwy 10,200 260 (znaki `[A-Za-z0-9_ åäöÅÄÖøæØÆ]`), Zapisz (280,170 w 165) / Anuluj (280,190); zaznaczenie wpisuje nazwę w pole; spacje → `_`, plik `User\Save\Levels\%s.level` (0x430670) |
| HePlrStartPos | 158,181 360×85 | gdy brak obiektu HeYellow (0x42a480): teksty 223–225, Tak (65,40 w 125) / Nie (180,40); Tak → wstawienie pozycji startowej (0x42d7b0 — część B) |

## Część B — obiekty (Etap 80) **[kod]**

- **Katalog** (panel 0x431570, 0x431cc0): `Game\Objects\{Static,Dynamic,Units,AirCrafts}\*.object`; TYPE
  `furniture` / `accessory` / `toy` → przycisk 3 / 4 / 5; CATG → zakładka (brak → tekst 491 „Misc.”), NAME (brak →
  „Unknown name”), HIDE → tylko z kodem „extra” (10 szablonów: butelki z modelami, HeBlue/HeGreen/HeRed, zeppelin,
  kosiarka); chunk główny `MODL` → aktor (0x431090). W grze 215 szablonów.
- **HeSelectObject** (0x432910): okno 500×330 (bez pliku układu — wyśrodkowane), tytuł 213 / 214 / 215, zakładki
  kategorii (GadFolderGroup — kolejność odwrotna do tworzenia), lista nazw 10,5 240×295 w zakładce (0x432680),
  podgląd GadScene 285,20 200×260 z obracanym modelem (0x432dd0, kamera PointAt z odległości 2·promień; obrót: GadScene vtable 0x439e94, +0x34 =
  0x4321e0 — RotateByVector((0, 1, 0), dt) kamery i PointAt, w porcie model `rotate_y(−dt)` [kod, Etap 258]), Wybierz
  (275,290) / Anuluj (385,290). Aktywna zakładka na start — dawny wniosek „ostatnio utworzona” → Etap 258 [kod]:
  zakładka z ostatnio wybranym obiektem danego rodzaju (+0x474[+0x480] → +0xc, 0x431fc0; 0x432a35…0x432b52) z tym
  wpisem zaznaczonym, inaczej ostatnia na liście +0xcc (dopisywanie na początek 0x432801…0x432812); `house_editor.sel_last`
  [uproszczenie: bez zerowania po usunięciu obiektu].
- **Nowy obiekt** (0x42c430): w punkcie startu kamery swobodnej (+0x480), pokój kamery, na początku listy; aktor
  (0x425c10): nazwa `model%d` (licznik = największy numer `modelN` + 1, 0x42c303), eskadra i znajdźka puste,
  drużyna 0, ranga 0, AI 1, pobyt w pokoju 1, agresja / umiejętność / priorytety 50. Od razu trzymany.
- **Trzymanie** (0x42c360, +0x4f8): przyciski 12–15, 0–2 i panel wyłączone (0x4298c0), kursor ukryty; kamera celuje
  w środek obiektu (0x42ab80); podpowiedź 715 (swobodna) / 716 (stała) w GadTextbox 0xf0111120 w (180, 390)
  (0x42d960).
- **Mysz z trzymanym obiektem** (0x427a00, zdarzenia 7/8): bez PPM — przesunięcie w poziomie wzdłuż osi kamery
  × 0.02 na piksel [kod: oś −(+0x70) = −przód kamery, ruch myszy w dół przysuwa obiekt — OPEN_QUESTIONS 51]; z PPM — x: obrót +dx·0.005 (z Shiftem krok π/4: `ftol(kąt·1.27324
  + 0.5) · 0.785398`, 0x42834c; readme „SHIFT — Snap object rotation 45 degrees”; poprawione w Etapie 82), y: wysokość −dy·0.02. Co klatkę (0x42c5d0) przesunięcie × odległość kamery
  od obiektu × 0.1.
- **Kontrola ruchu** (0x42ce10): podłoga najwyżej 8, potem 25 jednostek pod środkiem — inaczej ruch cofnięty;
  prostopadłościan obiektu (wymiary ≥ 0.005) nachodzący na geometrię domu → +0x48c = 0 (znacznik czerwony);
  przejście do innego pokoju zmienia pokój kamery stałej. **[uproszczenie]**: fizyka Godota (prostopadłościan
  5 % mniejszy, promienie) zamiast OBB i linii z BSP.
- **Znacznik** he_marker (CcProjector, 0x42c5d0): biały — można postawić, czerwony — nie. Etap 187: rzut na
  wielokąty pokoju z kodu (sekcja „Etap 187”); płaski prostokąt tylko bez danych BSP [uproszczenie].
- **Postawienie** (LMB w oknie, 0x4284b7 → +0x48d): tylko przy białym znaczniku; w oryginale obiekt spada aż
  do zderzenia (spadek z prędkością² > 45 usuwa obiekt), potem pozycja zapisana (0x425b20). **[uproszczenie]**:
  opuszczenie na podłogę pod obiektem bez symulacji spadania.
  Etap 117 — spadanie z kodu [kod]: kliknięcie (0x4284f3) zeruje prędkość +0x49c…+0x4a4 i ustawia +0x48d = 1; co klatkę
  (0x428b04…0x428cdf) v += d · dt · 3 (0x4399dc), gdzie d = wektor +0x28 węzła trzymanego obiektu (+0x4f8 → +0x10;
  w układzie świata albo przekształcony macierzą +0x58 — 0x41baa0, zależnie od flagi pokoju 0x425080 / +0x4d),
  potem położenie +0x490 += v · dt · 8 (0x438dac). W 0x42c5d0: |v|² > 45 (0x439d10) — obiekt usunięty (0x429970);
  ruch zablokowany (kontrola 0x42ce10) przy |v obiektu|² < 0.001 — obiekt postawiony i zapisany. Znaczenie wektora
  +0x28 (kierunek / długość „grawitacji”) nieustalone, więc port zostaje przy natychmiastowym opuszczeniu [uproszczenie].
  Etap 118: wektor czytany jest z obiektu +0x10 trzymanego obiektu (+0x4f8; węzeł to +0x14), pole +0x28, z flagą +0x4d
  tego obiektu [kod]; klasa obiektu +0x10 nieustalona.
  Etap 119: obiekt +0x10 to szablon z katalogu (0x42c190…0x42c1ae: wpis listy 0x431f90 o nazwie szablonu, przekazany do
  konstruktora 0x4254e0 jako +0x10). Konstruktor szablonu (0x430f18) ustawia +0x28 = (0, −1, 0), +0x4d = 0; chunk
  `GRAV` pliku `.object` (0x4311b8 / 0x431250, FourCC 0x56415247) — trzy liczby do +0x28 i +0x4d = 1 [kod].
  Wybór układu (0x428b3b…): wektor w układzie świata tylko przy fladze 0 aplikacji (+0x4bc, 0x425080(0)) ≠ 0
  i +0x4d = 0; w każdym innym razie mnożony przez macierz węzła +0x58 (0x41baa0: v·M, wiersze = osie lokalne
  w świecie) [kod; poprawka opisu z Etapu 118]. Dane: 56 szablonów z `GRAV` — 23 OBJE (obrazy, plakaty, półki,
  zegar ścienny, koszyk z kwiatami) z (0, 0, 1), czyli w stronę tyłu obiektu, do ściany; 33 MODL (znajdźki, bazy
  He*) z (0, 0, 0) — nie spadają [pomiar danych]. Port: `drop_dir` z szablonu (GRAV w układzie obiektu z odbiciem
  z, inaczej (0, −1, 0) świata), obiekt przesuwany promieniem wzdłuż d do pierwszej przeszkody; bez przeszkody
  w 60 j. — usunięty (|v|² > 45 przy |d| = 1 po t = √5 s i drodze 12·t² = 60 j.) [rachunek z wzorów]. Spadanie
  klatka po klatce zastąpione jednym promieniem [uproszczenie]; znaczenie flagi 0 aplikacji (ustawiana przez
  0x425060 z drugiej tablicy metod) nieustalone — przy obrocie tylko wokół pionu oba układy dają ten sam kierunek.
- **Usunięcie**: Delete (DIK 0xd3) usuwa trzymany obiekt (0x428595).
- **Podniesienie** postawionego obiektu kliknięciem (0x42933c: promień przez kursor, obiekt z listy → trzymanie).
  **[uproszczenie]**: trafienie w prostopadłościan obiektu w jego układzie zamiast w wielokąty.
- **Pozycja startowa**: „Tak” w HePlrStartPos (0x42d7b0) zamyka mapę i tworzy trzymany obiekt HeYellow.
- **Ustawienia aktora** — część C.
- **Klawisze 1 / 2 / 3** (DIK 0x02–0x04) — przyciski mebel / akcesorium / zabawka (FUN_004238b0 w 0x431570) [kod].
- **D** (DIK 0x20, 0x4285fe) bez trzymanego obiektu i mapy: duplikat obiektu pod kursorem — nowy obiekt z tego samego
  szablonu (0x42c430) w położeniu, pokoju i z obrotem oryginału, od razu trzymany [kod; readme „Duplicate appointed
  object”]. Aktor-duplikat dostaje nową nazwę i pola domyślne.
- **Esc** z trzymanym obiektem (zdarzenie 3, klawisz 1 — 0x428975): przywrócenie zapamiętanego położenia (0x425b70,
  zapisywanego przy postawieniu i wczytaniu — 0x425b20), a obiekt nowy (bez zapisu) jest usuwany [kod; readme
  „Undo object movement”]. Bez trzymanego obiektu Esc to przycisk wyjścia.

## Część C — obiekty interaktywne i ustawienia (Etap 81) **[kod]**

- **Obiekty interaktywne domu** (0x42df50): dla każdego globalnego węzła CcNull z INS3 klasy IaDoor / IaHatch /
  IaBlind / IaWindow / IaLightswitch obiekt w liście +0x500; konstruktory: drzwi 8 × 0 (0x433680), klapa
  (0x434690), roleta, okno 2 × 0, włącznik `+0x18 = 1` (0x435760). Zapis IAOB wszystkich (0x433b50, 0x434a40,
  0x435130, 0x435850). `OaHouseLevel.world_interactives` czyta INS3 z CCF świata (jak mission_game, Etap 60/64);
  zbiory zgodne z IAOB poziomów z gry. Wczytanie (Etap 257, 0x42e373…0x42e440) [kod]: dla każdego obiektu listy
  +0x500 przegląd wszystkich chunków IAOB, przy zgodnej klasie i nazwie węzła (_stricmp) vtable[1] czyta wartości;
  lista zostaje w kolejności świata, a wpisy IAOB bez obiektu (Chaos_And_Disorder: `door_coalshaft_*`) są pomijane
  i przy zapisie znikają (`OaHouseLevel.apply_ias`; wcześniej port: kolejność IAOB i dopisane wpisy spoza świata).
- **Klik** w obiekt interaktywny (0x42933c → vtable[2] z flagą „extra”): drzwi — okno ustawień zawsze (0x433770);
  klapa — przełączenie otwarcia, z „extra” okno (0x434740); okno — okno tylko z „extra” (0x435060); roleta — nic;
  włącznik — przełączenie `+0x18` (0x4357a0). Jeden promień przez kursor wybiera najbliższy obiekt z listy albo
  obiekt interaktywny.
- **Podpowiedź** pod kursorem w oknie kamery (0x42dae0, vtable[6]): 718 drzwi i klapa, 719 włącznik.
- **Wygląd stanu** (vtable[3]): drzwi otwarte obrócone o kąt z INS3 (`atof(+0x84) · (1/180) · (−π)`, 0x433680;
  Etap 108: obrót o −(+0x28) w 0x433831, czyli wypadkowo +π·deg/180 jak w grze; +0x28 dochodzi do celu płynnie);
  włącznik wyłączony → pokój ciemny (+0x4c, 0x4357c0), w ciemnym pokoju świeci światło za kamerą (0x42ab80).
  [uproszczenie]: klapa, okno i roleta bez zmiany wyglądu; węzły on/off włącznika nie mają siatek w konwersji.
- **Door Settings** (0x433dd0, tekst 200): 200×210, „Open” 201 (30,10), grupa wyłączna GadButtonGroup(30, 35,
  krok 10×15, GetPos AfEngine 0x1006bb30): 202 „Locked” (+0x1c), 203–208 klucze niebieski / zielony / brązowy /
  różowy / biały / żółty (+0x58…+0x6c), Ok (0,170) / Cancel (95,170) szer. 105. Ponowny klik — dawny wniosek „odznacza” → Etap 257 [kod]:
  GadButtonGroup::SetState (0x1006bb70) zostawia kliknięty przycisk wciśnięty — nie odznacza.
- **Hatch Settings** (0x434c80, 209): 210×80, Open / Locked (30,10 / 30,30), Ok (45,45), Cancel (95,45).
- **Window Settings** (0x435320, 210): 230×80, Broken 211 / Bullet proof 212, Ok (55,45), Cancel (105,45).
- **GadCheckbox** (AfEngine 0x1006c570): `checkbox_check` / `checkbox_uncheck` w (x, y), napis typewriter w
  (x + szer. obrazu, y + (wys. obrazu − wys. napisu)/2).
- **Ustawienia aktora** — okno „Settings” (0x426100, 310×320, bez tekstów z `.loc`): suwaki Agressive (+0x78),
  Skill (+0x7c), Attack (+0x80), Pickup (+0x84), Patrol prio (+0x88) w (90, 10 + 20i) szer. 200; Ai state (10,120),
  Stay in Room (10,140); pola Team / Squad / Name / Pickup w (90, 160…220) szer. 100; Ok (80,270) / Cancel
  (150,270). Ok (0x426a30): suwaki `ftol(wartość · 100)` (priorytet ataku trafia do +0x88 i jest nadpisywany przez
  patrol — błąd oryginału zachowany), drużyna `atoi`. Okno otwiera się po postawieniu aktora **tylko z kodem
  „extra”** (0x42c5d0). W `.level` zapisywane są nazwa, drużyna, eskadra, AI, znajdźka, pobyt w pokoju i agresja.
  Wygląd suwaka (scrollbar_horiz, scrollbarmarker) — z kodu GadHorizDragbar (Render 0x1006d950, niżej) [kod].

## Poziom `.level` i skrypt `.afs` **[kod]**

- Zapis (0x42a1b0): kontener `FHOU` — `HOUS` (ścieżka świata), `GCCS`, obiekty w kolejności listy, `IAOB` wszystkich
  obiektów interaktywnych; potem skrypt `.afs` (0x42edd0). Pola OBJE / MODL / IAOB — `docs/FILE_FORMATS.md`.
- **Kolejność**: lista obiektów z dopisywaniem na początek (0x4254e0), wczytanie najpierw wszystkich OBJE, potem MODL
  (0x429a20) — dlatego pliki z gry zaczynają się od MODL, a wczytanie i zapis odwraca kolejność w grupach.
- **GCCS**: algorytm z kodu w `OaHouseLevel.gccs` (`h(s) = len + Σ tolower(s[i]) · T[len − i]` po ostatnich 15
  znakach, składniki pozycji i kątów `ftol`, MODL, drzwi ×100, klapy ×1000, okna ×10000, światło ×10; wynik
  `|109 + Σ + 7·obiekty + 3·interaktywne|`). Pliki z gry różnią się stałą resztą (OPEN_QUESTIONS 51); gra porównuje
  GCCS tylko między graczami sieciowymi — port go nie sprawdza.
- **Skrypt `.afs`** (`OaHouseLevel.afs_text`): odtworzony bajt w bajt (z CRLF) na 11 poziomach z gry
  (`tests/house_level_test.gd`, weryfikator `work/pomiary/etap79/afsgen.py`): deklaracje (HeBlue → `coord3d m_ai`,
  HeGreen → 3 pola, nazwane aktory → `int m_uid`), `LoadUserLevel`, Pu* → `SpawnPickup(…, 30.000000)`, HeYellow →
  `AddStartPos`, aktory → CreateActor (`PI+a2`), SetPickupType, SetSquad (atoi), SetTeam, SetRank 0, AIActivate,
  AISetStayRoom, AISetAggression, AISetPickupPrio 50, AISetAttackPrio 50; drzwi / okna / światła → DoorSetOpen /
  DoorLock.
- **Zapis w porcie** [projekt własny]: `user://Save/Levels/<nazwa>.level` i `.afs` (pliki gry bez zmian). Lista
  poziomów: pliki gry (archiwum — `OaMission.list_game_files`, albo `work/extracted`) i zapisy z user://; kolejność
  wielkimi literami jak w systemie plików Windows [projekt własny].
- **Pojedynek**: lista poziomów w menu z `OaHouseLevel.all_levels()`; `mission_game.gd` buduje scenę poziomu z pliku
  `.level` (`OaHouseLevel.build_scene` — ta sama struktura węzłów co `level2godot`), gdy poziom jest w user:// albo
  nie ma sceny w `converted/levels_user`; katalog user:// jest dopisany do katalogów `#include` (`@userlevel`), a
  `oa_mission.cpp` czyta pliki spoza archiwum z dysku.

## Testy

- `godot --headless --path godot -s res://tests/house_level_test.gd -- --game=…` (`OA_GCCS_REF` — wzorzec z
  `work/pomiary/etap79/gccs.py`): 11/11 poziomów — `.afs` identyczny (tekst i bajty), `.level` po odczycie i zapisie
  identyczny poza GCCS, GCCS zgodny z weryfikatorem; zapis/odczyt w user://, scena poziomu; `df_1.world`: 4 piętra, 17 pokoi.
- `OA_HE_TEST=quit xvfb-run godot --path godot res://scenes/house_editor.tscn`: kamera stała, obrót, zbliżenie,
  swobodna, mapa, klik w mapę, piętra (df_3), wczytanie / zapis (kolejność jak w oryginale), okna; część B:
  katalog (215), okno wyboru, nowy aktor (`model21`, pola domyślne), przesunięcie, obrót z krokiem π/4,
  postawienie, podniesienie kliknięciem, Delete, pozycja startowa; część C: obiekty interaktywne poziomu i świata, okno
  drzwi (grupa wyłączna, zapis, obrót drzwi, `.afs`), włącznik i ciemny pokój, okno Settings aktora — 41/41 OK.
- Zmienne testowe: `OA_HE_LEVEL` (poziom od startu), `OA_HE_WORLD`, `OA_HE_WINDOW`, `OA_HE_MOUSE` (x,y w 640×480),
  `OA_HE_SELECT` (okno wyboru 0/1/2), `OA_HE_CREATE` (trzymany obiekt z szablonu), `OA_HE_IACLICK` (klik w obiekt
  interaktywny nr n), `OA_HE_ACTOR` (okno ustawień aktora);
  argument `--extra` — kod „extra”.
- Zrzuty: `work/pomiary/etap79/he_*.png`. Pojedynek na zapisie edytora (`Etap79_Test` = kopia Narrow_Experience):
  bez archiwum i z archiwum — poziom, pozycje startowe, znajdźki i interaktywne z `.afs` w user://.

## Etap 168 — kolizja kamery swobodnej (0x42a4d0) [kod]

- Ruch kamery to przesunięcie kuli `PhSphere` o promieniu 0.4 (0x42a56c) w krokach t = min(1, 0.4/|ruch|)
  (0x42a57a…0x42a5ac). W każdym kroku: punkt docelowy = kamera + ruch·t, pokój z `CcSrtNode::GetRoom`, `PhLine`
  od poprzedniego punktu do bieżącego (0x42a5d5…). Kula ma flagi +0x5d = 1, +0x5c / +0x5e = 0.
- Port przesuwał kamerę fizyką Godota [uproszczenie] — od Etapu 170 kula po BSP z kodu (`OaAircraft.editor_camera_move`).
- Rysowanie przez portale: w trybie stałym kamera stoi zwykle poza pokojem (odcięcie 8), więc sąsiednie pokoje widać
  tylko przez wielokąty portali (CcCamera::Render). Port rysował tylko pokój kamery [uproszczenie] — od Etapów 171–186
  przez portale (2 poziomy, bufor szablonu; AUDYT R30 ✅).

## Etap 170 — kula kamery, OBB trzymanego obiektu, kolejność i wygląd obiektów interaktywnych

- **Kamera swobodna po BSP domu (0x42a4d0) [kod]:** kroki s = min(1, 0.4/|m|) od położenia startowego (P = kamera + m·t,
  nie od wyniku poprzedniego kroku); pokój kuli zmienia PhLine::GetPortalBspCollision (poprzedni punkt → P), gdy wynik
  ≠ pokój kamery i ma `_aim`/`_cam` (0x42b640). Kula PhSphere r = 0.4 tylko po statycznym BSP (+0x3a = 0 wyłącza obiekty
  dynamiczne — Cc 0x10037a08); z listy usuwane materiały 15 i 8 oraz wielokąty portali (typ 0, Cc +0x120 / +0x13c) do
  pokoi z `_aim`/`_cam` — portal do pokoju bez nich jest ścianą. Pętla GetCollisionAndBestFree → AttemptMove(−głębokość·oś),
  AddPlane(−oś), GetCollision (CcConstraint 0x10025ed0 / 0x10025f40: próg 0.999, krawędź z iloczynu wektorowego, < 1e-4 →
  zero). Potem odcinek w dół 8 j. (statyczne BSP, dwustronnie, bez portali): trafienie od przodu → ruch dalej; inaczej
  28 j. (8 + 20): trafienie od przodu → koniec w P; brak podłogi albo trafienie od tyłu (PhLine +0x50, Cc 0x10039417) →
  powrót do poprzedniego punktu. Zderzenie kuli też kończy ruch. Na końcu SetRoom pokoju kuli (0x42b700).
  Port: `OaAircraft.editor_camera_move` (natywnie), BSP domu z `OaMission.world_collision` albo
  `converted/collision/<świat>.json`; `_track_room` (prostopadłościany) tylko bez danych BSP.
- **Trzymany obiekt (0x42ce10…0x42d7a6) [kod]:** OBB z półwymiarami szablonu (+0x40, ≥ 0.005), kroki min(półwymiar)/|m|;
  odcinek poprzedni → P trafiający portal (typ 0 z pokojem) zmienia pokój OBB i — przy kamerze stałej i pokoju z
  `_aim`/`_cam` — pokój kamery; podłoga P − 8, potem P − 25 (z portalami), brak → powrót; OBB po statycznym BSP:
  wielokąty portali → znacznik czerwony (+0x48c = 0), materiały 15 / 8 pomijane, reszta (ściany, podłogi) wypycha obiekt
  przez CcConstraint po powiększeniu półwymiarów o 0.007 (narastająco); obiekty dynamiczne tylko przy spadaniu (+0x48d).
  Na końcu OBB z półwymiarami szablonu z samymi obiektami dynamicznymi (+0x49 = 1, +0x4a = 0) — nachodzenie na inny
  obiekt → znacznik czerwony. Port: `OaAircraft.editor_object_move`, obiekty poziomu jako ciała kolizji
  (`_register_bodies`); OBB = prostopadłościan siatek obiektu zamiast pól szablonu +0x34 / +0x40 [uproszczenie; różnica dla łóżka
  0.7 % — pomiar niżej].
  Sprostowanie: dawny opis „nachodzenie na geometrię domu → znacznik czerwony” był błędny — ściany wypychają, czerwony
  znacznik dają portale i inne obiekty.
- **Kolejność obiektów interaktywnych [kod + pomiar]:** CcWorld::GetNextGlobalNull (Cc 0x10011840) — węzły świata, potem
  pokoje od listy +0x78 świata, w każdym lista +0x18; wszystkie listy dopisują na początek (AttachToRoom 0x1000fed0,
  konstruktor CcRoom 0x10011306), więc kolejność to odwrotność wczytania. Pokój węzła = pole `room` chunku 0x4200.
  `OaMission.world_global_nulls` + `OaHouseLevel.world_interactives`: zgodne z IAOB 10 z 11 poziomów gry (przegląd pliku:
  2 z 11). Chaos_And_Disorder ma w IAOB dwoje drzwi `door_coalshaft_*`, których świat df_8 nie ma jako INS3 (węzły 0x4200
  bez danych 0x4210) [pomiar].
- **Wygląd w edytorze [kod]:** okno (vtable[3] 0x4350c0) — węzły `normal` / `broken` (GetByName), Broken (+0x18) →
  normal Hide, broken Unhide (CcSrtNode vtable +0x1c / +0x20), inaczej odwrotnie; port po extras `ccf_parent` (nazwy
  węzłów „broken” powtarzają się — wybierany najbliższy) [uproszczenie]. Roleta: vtable[1–3] = pusta funkcja 0x407260 — w
  edytorze bez wyglądu i ruchu. Drzwi: kąt dochodzi płynnie (+0x28 += (+0x24 − +0x28)·dt, `_ia_tick`). Klapa (0x4347c0):
  kąt z CcAxisRot węzła (zamknięta = z, otwarta = z − π/2, konstruktor 0x434690) dochodzi z krokiem min(1, dt) —
  w porcie bez wyglądu [uproszczenie: kolejność osi przy składaniu macierzy niepotwierdzona]; wartości klapy
  +0x18…+0x34 czyta vtable[1] (0x4349f0) z IAOB poziomu.
- **GadHorizDragbar::Render (AfEngine 0x1006d950) [kod]:** scroll_left w (x, y), scroll_right w x + w − szer., tor
  scrollbar_horiz między nimi, znacznik w x + lewy + (w − lewy − prawy − znacznik)·wartość (+0x7c); wszystkie obrazy
  16 × 16 — port (`_slider` edytora i opcji) zgodny.
- **Rysowanie przez portale (zostaje):** CcCamera::RenderRoom (0x1001c6a0) jest rekurencyjny — dla portalu woła się dla
  pokoju docelowego (+0x13c) z nowym kształtem przycinania (CcScreenClip, vtable +0x10) i głębokością + 1. Port rysuje
  tylko pokój kamery [uproszczenie] — przycinanie do portali przechodzi do bloku 171 (razem z porównaniem edytora w Wine).
- Test `OA_HE_TEST=quit`: kula zatrzymana w 5/5 kierunkach, zmiana pokoju przez portal (kuchnia → jadalnia), obiekt
  zatrzymany przez ściany 4/4, drzwi dochodzą płynnie, okna df_8 normal / broken 2/2 — 0 błędów.

## Etap 171 — porównanie z Wine, kolory narożników, portale

- Zrzut edytora w grze (Wine, df_1, kuchnia: `work/pomiary/etap171/wine_edytor_kuchnia.png`) a port: ściany, podłoga
  i drzwi w porcie miały pełną jasność tekstury — edytor nie wołał `OaPrelit.fix` (kolory narożników mnożą teksturę,
  gtDirect3D MODULATE 0x100042da) [kod]. Poprawione; po poprawce ściany i podłoga jak w grze
  (`por_edytor2.png`). Zostają: abażur i meble oświetlane w porcie Godotem (otoczenie + słońce), w grze światłami pokoju
  (jak w misji, Etap 140) [uproszczenie]; tło za domem — w grze model nieba BCKD (R60), w porcie szare.
- **Portale (RenderRoom 0x1001c6a0, jeden poziom) [uproszczenie]:** w trybie stałym trójkąty portali pokoju kamery
  (portal_bsp) zapisują bufor szablonu 1 (materiał przezroczysty bez koloru, priorytet 100, bez zapisu głębi), siatki
  pokoi docelowych są widoczne z kopiami materiałów „przezroczysty + test szablonu = 1 + zapis głębi” (priorytet 0, po
  masce). Bez głębszych pokoi, bez obiektów w pokojach docelowych. Test `OA_HE_TEST`: kuchnia → jadalnia, 30 siatek za
  portalem. Obraz przez otwarte przejście — do porównania z Wine.
- Zmienne testowe: `OA_HE_SHOT=<png>` (zrzut po 2 s i wyjście), `OA_HE_ROOM=<pokój>` (pokój startowy kamery).

## Etap 172 — tło BCKD, czarne tło, ekran ładowania [kod + pomiar]

- Tło domu (Dogfighter.exe): chunk `BCKD` pliku `.world` → `CcRoom::LoadScene` z tekstur `Graphics\Backdrops\textures`,
  węzeł „backdrop” → +0x4f0 (0x429f59…0x429fbb). Co klatkę (0x42b2ca…0x42b433) węzeł dostaje położenie kamery (+0x84 →
  +0x94), a siatki `clouds0`, `clouds1`, … — drugą współrzędną mapowania każdego narożnika (+0x4/+0xc/+0x14 struktury
  CcMappingCoords, kolejność z `SetMappingCoords` Cc 0x100139c0) zwiększoną o 0.05·dt, zawijaną o 1. Rysowanie
  (0x42b470…0x42b549) tylko przy +0x472 (kamera swobodna): pokój sceny tła, odcięcie 0.25…10000, Render(false), potem dom
  0.25…500, Render(true).
- Port: sceny `godot/converted/backdrops/{sky,night,sunset,apocalypse}.glb` (ccf2gltf `--ccf … --frame scene`),
  `_load_backdrop` / `_update_backdrop`: scena w położeniu kamery ×2.5 (kula wokół kamery wygląda tak samo w każdej skali;
  promień ≈ 421 < dal 500), materiały bez oświetlenia, chmury — `uv1_offset.y` [projekt własny: zamiast osobnego przebiegu].
- Tło widoku: czarne (sterownik czyści na czarno — Etap 126; w Wine poza domem (0, 0, 0)); zielone pole w pierwszym kadrze
  z Wine nie jest ani tłem BCKD, ani ogrodem `gablegarden` i znika po obrocie kamery [pomiar].
- Ekran ładowania przed edytorem: ProgressInit (0x429a95), ProgressRange(0, 50) przy wczytaniu domu (0x429c80),
  ProgressRange(50, 100) z ProgressUpdatef(i/n·100) dla katalogu, ProgressExit (0x429c48) [kod]; port pokazuje ekran
  z paskiem w stanie początkowym (frontend.gd).
- Testy: `OA_HE_TEST` — tło widoczne w trybie swobodnym z Δv chmur 0.025 po 0.5 s, ukryte w trybie stałym;
  `OA_HE_PITCH` / `OA_HE_YAW` (pochylenie / kurs kamery swobodnej do zrzutów), `OA_HE_ROOMS` (dodatkowe pokoje widoczne).
- Zrzuty: `work/pomiary/etap172/por_edytor_172.png` (tryb stały i swobodny, Wine / port).

## Etap 173 — oświetlenie mebli, klapa, ukryte obiekty [kod + pomiar]

- Oświetlenie (R30): wspólny `scripts/obj_light.gd` (OaObjLight — kod przeniesiony z misji bez zmian działania). Obiekty
  domu niepomalowane przy wczytaniu (`ccf_runtime_lit`) i meble oświetlane światłami pokoju z pliku CCF domu (chunki
  0x4300). Edytor nie maluje świata (VertexPaint woła tylko NfMission), więc meble statyczne (0xF0B0 → +0x19a) zostają
  przy kolorze bazowym bez świateł poziomu [kod Etapu 140 + pomiar Etapu 137: wszystkie światła mają 0xF0B0 = 1]. Światło kamery +0x4e0 (0x42b930…0x42b980: kolor 1,
  natężenie 1, promień 5…9) dokładane w ciemnym pokoju.
- Abażur kuchni df_1: obiekt lampy ma warianty `on` → `bright`/`bright1` i `off` → `dark`/`dark1` w tym samym miejscu;
  bajt widoczności obu = 1, a Dogfighter.exe nie zna nazw „bright” / „dark” (przełącza je tylko AfEngine w misji,
  0x10013405…). W Wine widać wariant jasny, w porcie ciemny — rozstrzyga kolejność rysowania współpłaszczyznowych
  obiektów w Cc [otwarte].
- Klapa (R31): konstruktor 0x4346d0…0x43470a — zamknięcie +0x38 = składowa z kątów węzła (+0x58), otwarcie +0x3c = z − π/2
  (0x439fcc); wygląd vtable[3] 0x4347c0: z += (cel − z)·min(dt, 1) [kod]. Port: obrót wokół lokalnej osi z węzła
  [kod: CcAxisRot z +0xc = 0 obraca najpierw wokół z]; Etap 257: znak — RotateByZAxis z prawej to w kolumnach Rz(−z),
  odbicie z go nie zmienia, więc otwarcie (gra z − π/2) to w Godocie +π/2 (do Etapu 256 port −π/2, czyli w złą stronę;
  klapa misji z tą samą konwencją potwierdzona obrazem w Etapie 64); self-test na allied_4 (hatch01: +π/2 i powrót).
- Obiekty z bajtem widoczności 0 (`extras.ccf_hidden`, ccf2gltf 0.6.7) ukryte także w edytorze (`_room_visibility`).
- Tło BCKD przez wspólny OaBackdrop (shader głębi zamiast powiększenia ×2.5).

## Etap 174 — portale w trybie stałym, kolejność maski, szablon dla shaderów świateł [kod + pomiar Wine]

- **Kolejność rysowania** jak RenderRoom: pokój kamery → maska portalu (zapis szablonu, test głębokości, bez zapisu
  głębokości; `render_priority` 100) → siatki pokoi za portalem (wariant z testem szablonu, `render_priority` 101).
  Wyższy priorytet rysuje się później [pomiar, scena testowa gl_compatibility]. Priorytet −100 (maska przed pokojem
  kamery) odsłaniał przez ścianę kuchni drzwi jadalni.
- **Strona portalu** [pomiar; reguła zgodna z przycinaniem zależnym od obiegu — kod niżej]: kamera stała stoi poza pokojem (odcięcie 8, 0x42b4da / 0x42b534). Portal
  liczy się tylko wtedy, gdy kamera stoi po tej samej stronie jego płaszczyzny co wnętrze pokoju kamery (środek
  trójkątów statycznych pokoju z BSP) — `_portal_front()`. Zestaw liczony ponownie, gdy się zmieni (ruch kamery).
  Zrzut z Wine (df_1, kuchnia, start): ściana kuchni w miejscu, gdzie port pokazywał drzwi `door_wooden_right_13`
  jadalni — `work/pomiary/etap174/por_portal_4.png`, po poprawce zgodne (`por_portal_6.png`).
  Pełny warunek RenderRoom nie odczytany: pętla 0x1001d9c2… idzie po obiektach pokoju (+0xc, następny +0x10c);
  pomija obiekt z `portal_type` (+0x140) = 0 i `portal_room` (+0x13c) = bieżący pokój (0x1001d9ce) [kod]; test
  +0x161 / +0x164 / +0x168 to zakres odległości z siatki (+0x148 / +0x14c / +0x150, kopiowany w 0x100156bb…) [kod].
- **Szablon dla ShaderMaterial** (`OaObjLight`): siatki za portalem dostają wariant shadera z
  `stencil_mode read, compare_equal, 1;`; wyłączenie przywraca poprzednie nadpisania (`oa_orig_mats`).
- **Głębiej niż jeden poziom:** CcCamera +0x9ec = 1, +0x9f0 = 2 (0x1001a25e…) — pokój kamery i 2 poziomy portali.
  W Godocie 4.7 (gl_compatibility) zapis szablonu działa tylko z ALWAYS; zapis z porównaniem nie zapisał [pomiar] —
  zostaje jeden poziom [uproszczenie].
- **Tło w Wine przy starcie edytora:** zieleń w narożnikach to stara zawartość bufora (po przełączeniu kamery
  swobodnej i z powrotem narożniki są czarne). Tło rysowane tylko przy +0x472 (kamera swobodna) — potwierdzone.
- **Duplikaty siatek** (`ccf_order`): przykryty duplikat (`oa_covered`) jest tylko niewidoczny; w misji kolizja
  zostaje (widoczność +0x199 nie wpływa na zderzenia) — bez tego AlliedMission5 traciła 8 ciał i inny przebieg.
- Self-test: kuchnia z kamery startowej bez jadalni (jak w Wine); z kamery we wnętrzu pokoju — jadalnia za portalem
  (28 siatek). Diagnostyka: `OA_HE_PICK="x,y"` wypisuje też zestaw portali (`PORTAL …`).

## Etap 175 — kolory domu w edytorze, kamera swobodna z Wine [kod + pomiar Wine]

- **Edytor nie maluje świata:** VertexPaint woła tylko NfMission. Edytor wczytuje dom i woła FreezeAll (0x429e9f) [kod]. Kolory narożników zostają więc z pliku, a nie z malowania przy wczytaniu misji.
  - Port: `converted/worlds_editor/` (ccf2gltf 0.6.9 `--file-colors`, flagi `ccf_runtime_lit` jak w misji). Edytor bierze tę wersję, gdy istnieje; bez niej — wersję misji [uproszczenie].
- **Obiekt zamrożony bez farby w pliku** (drzwi kuchni df_1, `door_kitchen_backyard` / `door_kichen_entrancehall`): gra rysuje go kolorem podstawowym materiału (color1 = 0.2). W Wine drzwi mają ≈ 0.2 jasności tekstury [pomiar, zgodny z color1 = 0.2 w danych]. Port: `_unpainted_base` — tekstura × color1, bez świateł.
- **Kamera swobodna w Wine z pamięci:**
  - obiekt edytora: vtable 0x439c40 (konstruktor 0x426be0), +0x472 tryb swobodny, +0x473 LPM, +0x4dc kamera;
  - kąty kamery w węźle: +0xd0 pochylenie, +0xd4 kurs (mysz 0x427a38…, tylko przy LPM).
  - Port: `OA_HE_FREE=1` z `OA_HE_PITCH` / `OA_HE_YAW` daje ten sam kadr co Wine (zgodność kątów potwierdzona).
- **Porównanie kuchni df_1 (port / Wine):**
  - widok stały: ściany 1.02, podłoga 1.01, lodówka 1.08, drzwi 1.05, okno 1.04, abażur 0.98;
  - widok swobodny: ściany 1.00, podłoga 1.02, drzwi 1.10, roleta 1.06, blat 1.11.
  - Wcześniej, z kolorami misji: podłoga 0.72–0.86, góra ściany 0.83 [pomiar `work/pomiary/etap175/`].
- **Klik w mapę w Wine** (zapis kursora + ruch + klik) nie zmienił pokoju. Porównanie pokoju z portalem od frontu zostaje otwarte.
- **RenderRoom** [kod]: pętla 0x1001d9c2 obsługuje razem obiekty i portale pokoju.
  - Obiekt rysuje 0x10020d30: widoczność +0x199, typ +0x144 względem kamery +0x91e, zakres odległości, kula w ostrosłupie.
  - Gdy obiekt jest widoczny (wynik w esp+0x90), dalej idzie przycinanie portalu (0x1001fdd0) i rekurencja.
  - Pełny warunek strony portalu dalej nieodczytany.

## Etap 176 — pokój z portalem od frontu, niebo, warunek portalu [kod + pomiar Wine]

- **Klik w mapę w Wine działa.** W Etapie 175 kliknąłem kuchnię, w której kamera już była (SetRoom do tego samego pokoju nic nie zmienia, 0x4290c9).
  - `OA_HE_MAPDUMP=1` wypisuje środek każdego pokoju na mapie (df_1: jadalnia (395, 150)).
  - backyard / frontyard są niedostępne — komunikat 216 jak w porcie.
- **Jadalnia df_1, widok stały, port / Wine:** 1.01–1.14 (ściany 1.02–1.11, podłoga 1.04, drzwi 1.02–1.04, roleta 1.01) [pomiar `work/pomiary/etap176/por_jadalnia.png`]. Pokoje za portalami (kuchnia, salon) są za zamkniętymi drzwiami, więc przez portal nic więcej nie widać — tak jak w Wine.
- **Niebo w Wine:** kamera swobodna przestawiona zapisem położenia węzła kamery (+0x84 świat, +0x94 lokalnie) poza dom. W Wine tło sky to zielone wzgórza, w porcie było pomarańczowe.
  - Przyczyna [kod]: GtTextureGroup::Load (Cc 0x10046c30) szuka `%s\%s.gti` w katalogach grupy po kolei; nowy katalog trafia na koniec (0x10046e00). Edytor (0x429f7a) i NfMission (AfEngine 0x1002e08a) dopisują `Graphics\Backdrops\textures` do grupy tekstur świata, w której jest już `Graphics\Textures`. Dlatego `fineday` / `fineclouds` biorą się z `Graphics\Textures` (naturalne kolory), a nie z `Backdrops\textures` (wersja pomarańczowa).
  - Port: ccf2gltf 0.7.0 `--texture-path-before "Graphics\Textures"`, tła przekonwertowane ponownie. Niebo port / Wine: (211, 221, 243) / (215, 224, 249), wzgórza (54, 80, 36) / (49, 76, 30) [pomiar `por_niebo1.png`].
  - Poprawka dotyczy też misji (wspólny `OaBackdrop`).
- **Kamera swobodna w Cc rysuje od pokoju kamery przez portale** (0x42b48c GetRoom → SetRoom). Z kamery poza domem Wine pokazuje sam pokój kamery, port — cały dom [uproszczenie, bez wpływu przy kamerze w domu].
- `OA_HE_CAMPOS="x,y,z"` (układ gry) — położenie kamery swobodnej do zrzutów.
- **Warunek portalu w RenderRoom** [kod]:
  - recursion do pokoju `portal_room` (+0x13c) tylko gdy +0x13c ≠ 0 i przycięty wielokąt portalu (dwa wywołania obiektu przycinania ekranu, wynik esp+0x2c8 > 0) nie jest pusty (0x1001dd29…0x1001dd7d);
  - `portal_type` (+0x140) = 1 to lustro: kamera odbita względem płaszczyzny, bajt +0x91c odwraca kierunek obiegu, rekurencja z +0x91e = 1 (0x1001de1d…0x1001e18a);
  - inny typ — zwykła rekurencja (0x1001ddda…0x1001de13).
  - Odwracanie obiegu przy lustrze wskazuje, że przycinanie zależy od kierunku obiegu wielokąta. Portal widziany od tyłu daje więc pusty wynik — to zgodne z regułą `_portal_front` z Etapu 174 [kod: przycinanie RenderRoom zależy od obiegu wielokąta (0x1001ddda…)].

## Etap 177 — lustra (portal_type 1) [pomiar]

W 29 światach jest 154 portali, wszystkie mają `portal_type` = 0 (`df_4`, `df_5` — bez portali; dane
`converted/collision/*.json`). Ścieżka lustra z RenderRoom (0x1001de1d…0x1001e18a) nie jest używana przez dane gry —
port jej nie odtwarza.

## Etap 185 — drugi poziom portali [kod + projekt własny]

- **RenderRoom** rekurencyjnie wchodzi do pokoju za portalem z głębokością + 1 (0x1001de13), najwyżej 2 poziomy za
  pokojem kamery (CcCamera `+0x9f0` = 2, 0x1001a25e…). Portal pokoju docelowego jest przycinany do kształtu portalu
  poprzedniego poziomu na ekranie (CcScreenClip, dwa wywołania przycinania; pusty wynik — brak rekurencji,
  0x1001dd29…0x1001dd7d). Pętla pomija portal prowadzący z powrotem do bieżącego pokoju (`portal_type` 0,
  `portal_room` = bieżący pokój, 0x1001d9ce) [kod].
- **Port** (`house_editor._portal_levels`): portale pokoju docelowego (z warunkiem strony jak w Etapie 174, bez powrotu
  do pokoju kamery i do pokoju 1. poziomu) przycięte na procesorze do ostrosłupa kamera–trójkąt portalu 1. poziomu
  (3 płaszczyzny przez kamerę i krawędzie + płaszczyzna portalu, Sutherland–Hodgman). Przycięty kształt zapisuje
  szablon 2 (maska `portal_mask2`, `render_priority` 102, z testem głębokości, po pokojach 1. poziomu — 101); pokoje
  2. poziomu rysowane z testem „szablon = 2” (`render_priority` 103; `OaObjLight.shader(…, stencil)` przyjmuje numer
  szablonu). Przycięcie na procesorze zastępuje zapis szablonu z porównaniem, który w gl_compatibility nie działa
  (Etap 174) [projekt własny: równoważne przycięciu na ekranie]. Maska 2 odświeżana co klatkę, gdy niepusta.
- **Pomiar na danych** (`OA_HE_PORTAL2=1`: kamera stała pokoju, środek pokoju i punkty na drodze do portali): z kamer
  stałych (odcięcie 8, 0x42b4da) 2. poziom nie występuje w df_1, allied_1, allied_7, axis_5, axis_10 — portale dalszych
  pokoi leżą poza otworem portalu 1. poziomu; pojawia się przy kamerze blisko portalu (axis_10: piwnica → hol → górny
  hol; df_1: kuchnia → jadalnia → ogród `gablegarden`). Test przycinania `tests/_clip_test.gd` (4 przypadki) i self-test
  edytora: „portale 2. poziomu z kuchni” (0 błędów). Zmienne testowe: `OA_HE_FIXCAM="x,y,z,tx,ty,tz"` (kamera stała,
  układ Godota), `OA_HE_NEAR` (odcięcie kamery stałej).
- Zostaje [uproszczenie]: obiekty (meble) w pokojach za portalami nie są rysowane (RenderRoom rysuje obiekty każdego
  pokoju w pętli 0x1001d9c2); kamera swobodna rysuje cały dom zamiast od pokoju kamery.
  → zrobione w Etapie 186.

## Etap 186 — obiekty za portalami, kamera swobodna przez portale [kod]

- **Obiekty pokoi za portalami.** RenderRoom rysuje obiekty każdego odwiedzanego pokoju w tej samej pętli co portale
  (0x1001d9c2 → 0x10020d30), więc meble pokoju za portalem są widoczne w obrysie portalu jak geometria tego pokoju [kod].
  Port (`_room_visibility`): obiekt poziomu (`obj_root`) jest widoczny, gdy leży w pokoju kamery, jest trzymany albo
  jego pokój jest w zbiorze pokoi za portalami (`_portal_levels`); siatki obiektu dostają materiały z testem szablonu
  poziomu 1 lub 2 (`_stencil_materials(…, poziom)`), a w pokoju kamery i przy trzymaniu — zwykłe (poziom 0).
- **Kamera swobodna** rysuje od pokoju kamery przez portale (0x42b48c: RenderRoom z pokoju kamery swobodnej) [kod] —
  port liczy portale także w trybie swobodnym (usunięte `free or` w `_portal_levels` i warunek `not free` przy
  przeliczaniu w `_process`); cały dom tylko gdy kamera jest poza pokojami BSP (`bsp_room < 0`). Zrzuty porównawcze
  kuchni df_1 z kamery swobodnej (stary / nowy port, 3 kierunki): 2 identyczne, w jednym 582 piksele różnicy
  (drzwi zamknięte — za portalem prawie nic) [pomiar `work/pomiary/etap186/por_*.png`].
- **Test.** Self-test edytora: „obiekt w pokoju za portalem (dining_room)” — obiekt próbny w jadalni widoczny z wnętrza
  kuchni z szablonem poziomu 1, obiekt w piwnicy (pokój niewidoczny) ukryty; 0 błędów
  (`work/pomiary/etap186/selftest2.log`). Zapisanych poziomów użytkownika brak (`User/Save/Levels` puste), więc
  porównania z Wine z meblami za portalem nie robiłem ~~[do sprawdzenia]~~ (→ Etap 246: w Wine widoczne). Diagnostyka: `OA_HE_OBJDBG=1` (liczba
  widocznych obiektów wg pokoju i poziomu).
- `_portal_rooms()` (używane w self-teście) dalej zwraca cały dom w trybie swobodnym — tylko test, bez wpływu na obraz.

## Etap 187 — znacznik trzymanego obiektu (CcProjector) [kod]

- **Tworzenie** (edytor, 0x42a0a4…0x42a124): CcProjector `+0x4a8` — SetColor(0, 0, 0), SetPartial, AddToRoom(pokój
  startowy `+0x4ec`), tekstura `he_marker` (`+0x4ac`, 64 × 64, jednolita szarość ≈ 0.45, alfa 0 [pomiar]), `+0x71` = 0,
  na końcu SetLighten — tryb `+0x54` = 1: rozjaśnianie INVDESTCOLOR / ONE (s + d − s·d, Etap 146).
- **Każda klatka z trzymanym obiektem** (0x42c898…0x42caef):
  - kolor (1, 1, 1), gdy obiekt można postawić (`+0x48c` ≠ 0), inaczej (1, 0, 0); `+0x71` = 1;
  - osie: macierz `+0x80` = jednostkowa obrócona o `CcAxisRot::FromDirection(d)` (d = GRAV szablonu `+0x28`,
    układ obiektu; `RotateByAxisRot`), potem wiersze × obrót węzła obiektu — oś rzutu Z = kierunek spadania w świecie;
  - początek `+0x74` = środek bryły szablonu (`+0x34`) w świecie (0x425a10); `SetRoom(GetRoom węzła)`;
  - głębokość `+0xc4` = 30; półwymiary z d̂ (normowane, gdy |d|² ≠ 1) i h = półwymiary bryły szablonu `+0x40`
    (vtable+0x38 modelu, 0x4313fb): `+0xbc` = (d̂z + d̂y)·h.x + d̂x·h.y, `+0xc0` = (d̂x + d̂y)·h.z + d̂z·h.y —
    dla d = (0, −1, 0) półwymiary h.x, h.z (ze znakiem minus), dla obrazu (0, 0, 1) h.x, h.y;
  - bez trzymanego obiektu `+0x71` = 0 (0x42cb01).
- Rzutnik dodany AddToRoom maluje przy rysowaniu tylko obiekty statyczne (`+0x19a`, Etap 146) — w edytorze geometrię
  domu pokoju obiektu, nie meble.
- **Port** (`house_editor._update_marker_proj` / `marker_params`): `OaProjector.paint` na statycznym BSP pokoju obiektu
  (`bsp_geo` z danych kolizji świata), przemalowanie tylko po zmianie położenia, obrotu, pokoju albo koloru; warstwa
  `OaProjector.layer_material(…, lighten = true)` — wzór s + d − s·d w shaderze z kolorem tła z tekstury ekranu
  (gamma portu po mieszaniu, jak rampa gtDirect3D). Ujemny półwymiar = odwrócona oś. Bryła szablonu = AABB siatek
  obiektu w jego układzie [uproszczenie, jak OBB z Etapu 170]. GRAV (0, 0, 0) (znajdźki, bazy): normowanie w oryginale dzieli
  przez 0 (półwymiary NaN) [rachunek: 0/0] — port nie rysuje znacznika [uproszczenie]. Bez BSP — dawny prostokąt.
- **Pomiar:** kuchnia df_1, trzymany Spitfire — jasna plama na podłodze pod samolotem (piksel (173, 126, 63) → (238, 213,
  178), zgodnie z wzorem po gammie ×1.25) [pomiar `work/pomiary/etap187/podloga_*.png`]; self-test: znacznik samolotu
  (43 trójkąty, biały) i obrazu (oś rzutu pozioma, 34 trójkąty), 0 błędów. Porównanie z Wine — nie robione
  ~~[do sprawdzenia]~~ (→ Etap 244: parametry rzutnika z pamięci gry). Diagnostyka: `OA_HE_MKDBG` (parametry rzutnika), `OA_HE_NOMK` (zrzut bez znacznika),
  `OA_HE_MKTEST` (siatka znacznika na wierzchu).

## Etap 244 — znacznik trzymanego obiektu w Wine [pomiar]

- **Układ:** edytor w Wine (df_1, kuchnia), panel „mebel” → okno „Wybierz meble” → „Łóżko z baldachimem”
  (`bed_sister.object`, kolejność listy) → trzymany obiekt; zrzut `work/pomiary/etap244/wine_lozko_trzymane.png`.
  Obiekt edytora (vtable 0x439c40) w 0x27d6738, rzutnik `+0x4a8` → 0x2f08888 [pomiar].
- **Rzutnik w pamięci gry:** `+0x54` tryb 1 (rozjaśnianie), kolor (1, 1, 1), `+0x71` = 1, początek `+0x74`
  (30.1, 4.528, 4.026), osie `+0x80`: X (1, 0, 0), Y (0, −4.4e−8, 1), Z (0, −1, −4.4e−8) — rzut w dół, półwymiary
  `+0xbc` / `+0xc0` = −3.8 / −2.826, głębokość `+0xc4` = 30.
- **Port** (`OA_HE_CREATE=Game\\Objects\\Static\\bed_sister.object`, `OA_HE_MKDBG`): pokój 3 (kuchnia), środek (30.1, 4.528,
  4.000 w układzie gry), półwymiary 3.800 / 2.853, rzut w dół, kolor biały, rozjaśnianie, głębokość 30 —
  zgodne z grą poza osią z: środek o 0.026 j. i półwymiar o 0.027 j. (0.7 %) — bryła szablonu w porcie to AABB siatek
  obiektu, w grze półwymiary modelu `+0x40` (vtable+0x38) [przyczyna różnicy nieustalona — uproszczenie]; widocznej
  różnicy na podłodze brak [pomiar].
- **GRAV (0, 0, 0)** (zabawki / znajdźki): okno „zabawka” w Wine nie otworzyło się po Esc trzymanego łóżka (przyciski
  panelu bez reakcji) — sprawdzenie zostaje ~~[do sprawdzenia]~~ (→ Etap 246: z kodu).

## Etap 246 — GRAV (0, 0, 0) z kodu, meble za portalem w Wine

- **GRAV (0, 0, 0)** [kod]: okno zabawek / akcesoriów w Wine nie otwiera się (dwie sesje — przyciski strzałek przy
  zabawce i akcesorium bez reakcji; okno mebli działa), więc rozstrzygnięcie z kodu. Edytor (0x42ca47…0x42caa4): |d|² = 0
  ≠ 1 → fsqrt(0) = 0, 1/0 = +∞, d̂ = 0·∞ = NaN, półwymiary `+0xbc` / `+0xc0` = NaN. CcProjector::PaintProjection (Cc
  0x10004190): odwrotności półwymiarów i promień NaN; odrzucanie wielokąta (0x10004715…0x10004746): fcomp współrzędnych
  rzutu z NaN daje wynik nieuporządkowany (C0 = C2 = C3 = 1), `test ah, 1` traktuje go jak „mniejsze” — wszystkie trzy
  wierzchołki „poza” → wielokąt odrzucony. Znacznik niewidoczny — port (bez znacznika) zgodny [kod].
- **Meble za portalem** [pomiar Wine, `work/pomiary/etap246/wine_lozko_za_portalem.png`]: df_1, łóżko z baldachimem
  postawione w kuchni, drzwi jadalnia ↔ kuchnia otwarte w oknie ustawień drzwi, kamera swobodna w jadalni ustawiona
  zapisem węzła (`+0x84` / `+0x94` położenie (39.5, 5, 12), `+0xd0` / `+0xd4` −0.3 / −1.9 rad): łóżko widoczne przez
  przejście, przycięte krawędzią portalu — jak w porcie (obiekty pokoju za portalem z szablonem, Etap 186).

## Etap 264 — R97: spadanie stawianego obiektu, kursor przy trzymanym obiekcie [kod]

- **Spadanie** (LMB przy znaczniku białym → `+0x48d` = 1, prędkość `+0x49c` = 0, 0x4284f3):
  - krok edytora (0x428b04…0x428cdf): v += d·dt·3, przesunięcie `+0x490` += v·dt·8; d = GRAV szablonu (`+0x28`)
    w układzie obiektu, bez GRAV (0, −1, 0);
  - klatka (0x42c5d0): |v|² > 45 → obiekt usunięty (0x42c71d…); inaczej ruch 0x42ce10 z flagą spadania — obiekty
    dynamiczne w liście kolizji, kontrola końcowa pominięta (0x42d700 → 0x42d767);
  - lądowanie, gdy ruch trafił na przeszkodę (wynik 0x42ce10 = bajt [esp+0x13], 0x42d423) albo |d|² < 0.001 (0x42c7da):
    znacznik biały (`+0x48c`) → obiekt postawiony (0x425b20), czerwony → usunięty;
  - przy spadaniu ruch myszy, LMB, Esc, Delete i D nic nie robią (0x427a66, 0x4282c7, 0x4284c9, 0x4285ae, 0x42898b).
  - Port: `drop_held` / `fall_step` (`_update_held_bsp(m, true)`); C++ `editor_object_move` bez kontroli końcowej przy
    `falling`. Bez danych BSP — dawny lot promieniem [uproszczenie tylko bez archiwum].
- **Kursor:** podniesienie obiektu (0x42c360 → 0x42c3a2) ukrywa kursor; postawienie / usunięcie (0x42c761, 0x42c803),
  Delete (0x4285f3), Esc (0x4289d5) i kamera stała bez obiektu (0x42bb5c) pokazują go. Ruch myszy przesuwa obiekt bez
  ruchu kursora (AfEngine rusza kursor tylko widoczny, Etap 253); LMB stawia obiekt bez testu położenia kursora (0x4284b7).
  Port: `Input.MOUSE_MODE_CAPTURED` przy trzymanym obiekcie (poza self-testem).
- **Przegląd reszty R97:** sąsiednie pokoje (Etapy 171 / 185 / 186), przenikanie map (0x42ec1f…), przechył kamery
  (rachunek CcAxisRot) — już z kodu; światło za kamerą działa przez OaObjLight (Etap 173) — oświetlenie Godota (otoczenie,
  słońce, OmniLight3D) nie trafia z archiwum w żadną powierzchnię (0 z 378, diagnostyka `OA_E264_LIT`) [pomiar];
  przycisk „mebel” 46 × 170 obcięty do ekranu = prostokąt portu 46 × 62.
- **Testy:** self-test `OA_HE_TEST=quit` 62 OK, 0 błędów: Spitfire spada 37 klatek (3.51 j.), obraz 31 klatek do ściany
  (2.56 j.). Kryterium wysokości obrazu zmienione z 1e-4 na 0.01 — przy styku ze ścianą SAT wypycha obiekt wzdłuż osi
  najmniejszej głębokości (półwymiary +0.007), tu o 0.0077 w dół; wcześniejsze kryterium opisywało lot promieniem.
  Regresja 4 misji z przebudowaną GDExtension identyczna (44.82 / 96.55 / 467.03 / 106.68). Kopie: `tools/e264pre/`.

## Etap 266 — R105: kody „extra” i „freerotate” [kod]

- **Rejestracja:** konstruktor edytora (0x4244f0) — AfCheat::AddCheat „extra” (0) i „freerotate” (1) z podobiektem
  `+0x470` (AfCheatCallback, vtable 0x439b28); destruktor RemoveCheat (0x42481b / 0x424828).
- **CheatCode** (0x425060): bajt `+0x4bc + id` := 1 (odczyt 0x425080), potem vtable[0](−1) obiektu przekazanego do
  konstruktora (z 0x414162, pole +0x18) — skutku nie odczytałem [nieodczytane]. Kod działa do wyjścia z edytora.
- **„extra”** — jak dotąd flaga `cheat_extra` (New: także Game\Worlds\*.world, Load: „Add objects only”, okno aktora
  po postawieniu); teraz także z klawiatury (wcześniej tylko `--extra` [projekt własny — zostaje jako skrót testowy]).
- **„freerotate”** (zdarzenie 8 — ruch myszy w pionie, z trzymanym obiektem, bez PPM): Z (DIK 0x2c) — obrót wokół
  osi „przód” obiektu (wiersz `+0x70` macierzy świata, 0x427acc…0x427e30), X (0x2d) — wokół osi „prawo” (`+0x58`,
  0x427e35…); kąt dy·0.02 (0x438f08); wzór Rodriguesa na wierszach macierzy węzła `+0xa0`, potem 0x42cb20 z kątami 0.
  Bez Z / X — ruch obiektu jak dotąd.
- **Port:** `_free_rotate` (w Godocie: oś przód → B.z z kątem θ, oś prawo → B.x z kątem −θ — odbicie z) i `_game_angles`
  (odwrotność level_rotation M = Rz(−a3)·Rx(−a1)·Ry(a2): a1 = asin(m21), a2 = atan2(m20, m22), a3 = −atan2(m01, m11))
  [rachunek; test `tests/_e266_angles.gd`: 2000 losowych kątów, różnica bazy ≤ 3.6e-7]. Gra zamienia macierz na kąty
  przy zapisie przez CcAxisRot::FromMatrixRot (Cc 0x1002bb50) — gałąź rozkładu może dać inne kąty tej samej macierzy.
- **Test** (self-test): „Extra” / „freerotat” bez skutku, bufor ciągły (cyfra pominięta) wyzwala oba kody, obrót 0.3 wokół
  osi „przód” i 0.2 wokół „prawo” (osie obrotu stałe, kąty poziomu dają tę samą bazę) — 66 OK, 0 błędów.

## Etap 271 — bryła szablonu (R112) [kod]
Szablon obiektu (0x4312f5…0x4313fb): MakeInstance modelu, usunięcie poddrzew „broken” (wszystkie), „shards” i „beam”
(„beam” zostaje tylko przy nazwie szablonu „Search Light” — _stricmp z polem +0x14, czyli surowym napisem NAME, np. „@3040”;
w danych nigdy), macierz jednostkowa i położenie 0, NotifyChange, potem CcObject::CalcBox(+0x40, +0x34, true)
(Cc 0x10016150 → 0x10016210): maksimum i minimum po wszystkich wierzchołkach siatek (+0x120 → +0x130, także ukrytych i LOD),
rekurencyjnie po dzieciach; +0x34 = środek, +0x40 = półwymiary. Pętla ma „else if”: wierzchołek, który podnosi maksimum,
nie jest porównywany z minimum — bryła zależy od kolejności wierzchołków CCF (łóżko z baldachimem: w grze z ∈ [−2.800, 2.853],
pomiar Etapu 244).
Port (`_node_aabb`): dokładne min / max wierzchołków siatek w układzie obiektu (wcześniej AABB siatek przekształcone ich
macierzą — powiększone przy obrotach), te same wyłączenia (hierarchia z extras ccf_parent), wynik pamiętany na węzeł; środek
trzymanego obiektu = środek szablonu w świecie (0x425a10). [uproszczenie] „else if” CalcBox nieodtworzone — glb nie
zachowuje kolejności wierzchołków CCF (łóżko: 0.027 j. w z, bez różnicy widocznej). Self-test edytora 66 OK.

## Etap 272 — pasek ładowania edytora (R115) [kod]
0x429a95…0x429c48: ProgressInit, ProgressRange(0, 50), wczytanie domu (0x429c80, bez aktualizacji), ProgressRange(50, 100),
katalog obiektów z ProgressUpdatef(ftol(i / n · 100), „Furnishing %s”) po każdym, ProgressExit. Port: `OaLoading`
w `_ready` (tło z menu — Engine meta `oa_loading_idx`), dom przed katalogiem; przy poziomie z pliku katalog wczytywany
wcześniej bez paska (szablony do budowy obiektów). Zrzut klatek paska: `OA_LOAD_SHOTS` (work/pomiary/etap272/ladowanie).
