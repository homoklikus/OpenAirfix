# Pokój malowania (Paint Room) — Etap 76, poprawki Etap 77

Pierwsza wersja: Etapy 76–77 (2026-11-26); uzupełniany do Etapu 258 (sekcje „Etap N”). Prototyp: `godot/scenes/paintroom.tscn` + `godot/scripts/paintroom.gd`; wejście z menu
głównego (przycisk malowania, klawisz **M**). Test: `OA_PR_TEST=quit` (rysowanie, paleta, zapis/odczyt TGA,
nakładka na podglądzie), `OA_PR_WINDOW=<okno>` — okno otwarte od startu (zrzuty).

Oznaczenia: **[kod]**, **[wniosek]** (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]**, **[projekt własny]**.

## Budowa (Dogfighter.exe) **[kod]**

Pokój (0x418d3a…0x418f59): tło `Graphics\Frontend\PaintRoom\paintroom1…12` (12 kafli jak inne ekrany, kolumny
0/256/512, wiersze 256/128/64/32), panel naklejek (konstruktor 0x4206f0, vtable 0x4399a0), panel podglądu
(0x41ac20, vtable 0x439784), przycisk wyjścia (podpowiedź 771 „Exit Paint Room?”, 0x418f02) i okno `PrExit` (podpis 227, napis 228 „Are you sure?”,
przyciski 11 Tak / 12 Nie — Etap 86).

Przyciski (FUN_00418a80: id i prostokąt; FUN_00417ff0: obraz z `PaintRoom\pieces`, położenie i tryb — 2 = rysowany,
gdy wciśnięty, 4 = gdy wybrany; FUN_004180b0: podpowiedź z tabeli tekstów; FUN_00418070: dźwięki
`button_down`/`button_up`/`selecting`). Kafle tła mają już narysowane przyciski — obrazy z `pieces` to stany
wciśnięte (sprawdzone złożeniem, `work/pomiary/etap76/room_all.png`).

| Element | id | Prostokąt | Obraz (x, y) | Tekst |
|---|---|---|---|---|
| płótno | 0x12 | 188,35 256×256 | — | 769 |
| paleta | 0x13 | 508,184 80×64 | — | 770 |
| cofnij | 0x15 | 503,106 46×48 | pr_undo 485,98 | 750 |
| wyczyść | 0x14 | 549,106 46×48 | pr_clear 534,98 | 751 |
| pędzel / linia / wypełnianie | 0x18 / 0x19 / 0x1c | 501 / 534 / 567, 32, 33×33 | pr_tool_1…3, y 17 | 752–754 |
| gumka / okrąg / kwadrat | 0x17 / 0x1b / 0x1a | 501 / 534 / 567, 65, 33×33 | pr_tool_4_zoom, 5, 6, y 41 | 755–757 |
| umieść / weź | 0xb / 0xc | 38 / 84, 290, 46×32 | pr_place / pr_edit, y 276 | 758, 759 |
| usuń / pokaż miejsce | 0xd / 14 | 38 / 84, 322, 46×32 | pr_delete / pr_view, y 303 | 760, 761 |
| wczytaj / zapisz | 0xf / 0x10 | 503, 282 / 327, 94×45 | pr_load / pr_save | 762, 763 |
| miejsca 1–3 | 8 / 9 / 10 | 36 / 69 / 102, 124, 33×34 | pr_slot_1…3 + pr_light_1…3 | 764–766 |
| samolot / kamuflaż | 2 / 3 | 38 / 84, 419, 46×32 | pr_model / pr_camo, y 407 | 768, 767 |
| okno kamery | 1 | 186,335 260×114 | — | — |
| wyjście | — | 503,404 94×45 | pr_exit 483,401 | — |

Panel podglądu ma też klawisze PgUp, PgDn, Home, End (id 5, 4, 7, 6, kody DIK 0xc9/0xd1/0xc7/0xcf) i trzy światła
(kierunki (0.5, 0, 0), (−0.5, 0, 0), (0, 0.1, −0.5)).

### Płótno i paleta

- Naklejka 64×64 (tekstura w pamięci, „Unable to create paint texture”), rysowana 4× na płótnie na tle
  `misc\greysquares` i 1:1 w podglądzie (53, 31) (Render 0x421740).
- Maski pędzla 16×16 z konstruktora: koło o promieniu < 2 i < 4. Ustawienia narzędzi (PPM, okna `PrPaint*Tool`):
  „Rozmiar pędzla” (241) — Mały / Średni / Duży (242–244); tytuły 245–249; wypełnianie — „No settings for this tool”.
- Paleta (0x422060): 8 kolorów bazowych — czerwony, zielony, niebieski, turkusowy, żółty, pomarańczowy (1, 0.502, 0),
  różowy (1, 0, 0.784), szary 0.498 — po 8 odcieni: wiersze 0–3 `bazowy·(wiersz + 1)·0.25` (szary: `·wiersz·0.25`),
  wiersze 4–7 rozjaśnienie `b + (1 − b)·t`, t = (wiersz − 3)·0.2 (szary: (wiersz − 4)·0.33); kanały `ftol(·255)`;
  pole 10×8 px (szerokość √64·10, wysokość √64·8).
- Okrąg (0x41fed0…0x420040): środek w punkcie wciśnięcia, półosie |dx|, |dy|; z Shiftem (klawisze 0x2a/0x36) koło
  o promieniu max; łamana od 0 do 2π+0.1 co 0.1 rad odcinkami pędzla. Kwadrat (0x41f6d0): cztery odcinki.

### Zapis i odczyt

- `User\Save\Stickers\%s.tga`; domyślna nazwa „MySticker”, dozwolone znaki `[A-Za-z0-9_ ]`; pusty obraz — tekst 250
  i brak zapisu; błędy — 252 / 254. Okna `PrLoadSticker` / `PrSaveSticker` (lista plików, pole nazwy).
- Format jak naklejki gry (`Airfix.tga`): TGA typ 2, 64×64, 32 bity, deskryptor 0x08 (początek u dołu), stopka TGA 2.0.

### Samolot i kamuflaż

- Lista samolotów: `Game\Objects\AirCrafts\*.object` (0x4388c…0x43880, MESH/CCFF/TEXU/NATY); kamuflaże:
  `Graphics\Models\<typ>\*.*` (jak AfVehicleType, `docs/SKINS.md`), domyślny `textures`.
- Pokój nie ustawia `playerskin` / `playersticker` (w Dogfighter.exe nie ma do nich odwołań). Wybór naklejek
  i kamuflażu gracza robi `GuiStickerSetup` w AfEngine (ustawienia gracza gry wieloosobowej, teksty 73–75).

## Narzędzia i podgląd — Etap 77 **[kod]**

- **Odcinek** (CcTexture-podobna klasa płótna, vtable 0x439828 +0x48 = 0x41d3a0; wywołanie
  `line(kolor, x0, y0, x1, y1, maska)`): współrzędne `(x − b0)·c8·(1/256) + c0`, dla płótna `(mysz − (188, 35))·0.25`
  z całkowitych pikseli myszy; obcinanie Cohena–Sutherlanda do [0, 64) (punkt poza prawą/dolną krawędzią trafia na
  63.0, druga współrzędna z proporcji); różnice `ftol(x1) − ftol(x0)`, `ftol(y1) − ftol(y0)` (obcięcie); gdy obie 0 —
  **jeden piksel bez maski** (+0x4c); inaczej krok 1.0 po osi o większym module różnicy (przy równych — po Y), od
  końca o mniejszej współrzędnej, druga oś rośnie o iloraz różnic, do `ftol(x) > ftol(końca)`; w każdym kroku maska
  16×16 (`m[(r+8)·16 + (c+8)]`, piksele poza płótnem pomijane) albo pojedynczy piksel. Punkt (0x41da90): `ftol`
  obu współrzędnych, zapis gdy < 64.
- **Maski** (0x421459): √(c² + r²) < 2 (średni) i < 4 (duży), c, r ∈ [−8, 8); mały = bez maski.
- **Pędzel / gumka**: wciśnięcie zapisuje cofanie (wspólne 0x41f240); co klatkę przy wciśniętym LPM, jeśli bieżący
  lub poprzedni punkt leży na płótnie — `line(bieżący, poprzedni)`; gumka rysuje kolorem 0 (przezroczysty).
- **Rozmiary domyślne**: wszystkie narzędzia 0 (mały) — konstruktory narzędzi (pędzel +0x24, okrąg +0x20…).
- **Kwadrat** (0x41f6d0) z Shiftem (0x2a/0x36): gdy |dx| < |dy| — `y = y0 + sgn(dy)·|dx|`, inaczej
  `x = x0 + sgn(dx)·|dy|`. **Okrąg** (0x41fed0): półosie dx, dy ze znakiem; z Shiftem obie równe składowej o
  mniejszym module; punkty od kąta 0 do 2π+0.1 co 0.1, odcinek do poprzedniego (od drugiego punktu).
- **Podpowiedź**: po 1.0 s bez wejścia (zerowana każdym zdarzeniem), tło 0xf0111120, w punkcie mysz + (28, 10);
  gdy dół > 470 — do 470, gdy prawa krawędź > 630 — przesunięcie w lewo o 40 + szerokość.
- **Klawisze podglądu** (0x41bb00): PgDn / PgUp — następny / poprzedni samolot (lista bez zawijania, 0x41c0d0 /
  0x41c0f0), End / Home — następny / poprzedni kamuflaż; id 14 przełącza widok miejsca (+0x130); podwójne
  kliknięcie w oknie kamery otwiera okno zmiany samolotu.
- **Nazwa modelu** (0x41b3c0): pole +0x1c modelu (ta sama nazwa, co na liście okna samolotu), czcionka
  `digital_small`, biała, wyśrodkowana w poziomie, dolna krawędź na dole okna kamery.
- **Zmiana modelu** (0x41c110): macierz modelu = obrót 0.3 rad wokół X (nos w dół), kamera w (0, 0.1, −1.2·|e|)
  (e — połowy wymiarów modelu), `PointAt(0, 0, 0)`, +0x130 = 0.
- **Kamera** (0x41b4c0, argument — czas klatki dt):
  - widok swobodny (+0x130 = 0): model obracany o dt rad wokół osi Y świata, przesunięty o −(R·środek); kamera
    zbliża się do (0, 0.1, −1.2·|e|): krok `dt·kierunek jednostkowy`, gdy odległość > 1, inaczej `dt·różnica`;
    kąty kamery (+0xd0, +0xd4) zbliżane liniowo o dt do kierunku na zero, przechył +0xd8 = 0;
  - widok miejsca (+0x130 = 1): węzeł `stickertop_1` / `stickerbot_1` / `stickertail_1`; cel „pozycja węzła
    (+0x84) + 0.1·wektor +0x70”, ruch i kąty jak wyżej, patrzy na węzeł; model się nie obraca;
  - w obu trybach węzły śmigieł (`propeller` albo `propeller0…3`, 0x41a3c1) obracane o 10·dt rad wokół lokalnej
    osi Z; w nich `prop1` widoczny, `prop2`, `prop3` ukryte.
- **Kamera Cc**: bez `SetFov` — domyślnie 90° (Cc.dll 0x1001a1ac), ogniskowa z połowy szerokości okna
  (0x1001bbfd) — kąt poziomy.

## Prototyp

- Układ, obrazy, teksty, paleta, maski, okrąg/kwadrat, zapis i odczyt — z kodu jak wyżej.
- Podgląd 3D: SubViewport (520×228) rysowany w oknie kamery pod kaflami tła (kafle mają tam alfę 0); model
  `converted/aircraft/<typ>.glb` z kamuflażem (`OaSkins.apply_skin`) i naklejkami miejsc (`apply_sticker_tex`).
  Kamera, obrót modelu, śmigła, klawisze i nazwa — jak wyżej (układ gry odbity w Z, `oa_mission.cpp`); FOV 90°
  poziomo (`KEEP_WIDTH`). Tło czarne [kod, Etap 126 — niżej]. Połowy wymiarów i środek modelu —
  z AABB siatek .glb; w grze pola +0x20 (połowy) / +0x2c (środek) wypełnia CcSrtNode::CalcBox(…, 1) (vtable+0x38,
  0x41a15d…0x41a167; Cc 0x10016150) [kod, Etap 258]. Kierunek kątów kamery po odbiciu Z [rachunek: cel i kąty liczone
  w tym samym odbitym układzie, więc tor kamery jest lustrem toru gry].
- Widok miejsca (Etap 120, 0x41b4ff…0x41b72f) [kod]: węzeł `stickertop_1` / `stickerbot_1` / `stickertail_1`
  po CcSrtNode::GetWorldRelation (Cc 0x1000e440: macierz świata +0x58 — wiersze osi lokalnych, położenie +0x84);
  cel kamery = położenie + 0.1 (0x438894) · trzeci wiersz (+0x70, lokalna oś z węzła), kamera patrzy na położenie
  węzła. Port: `nd.global_position − basis.z · 0.1` (odbicie z). Wcześniej przybliżenie od środka modelu.
  Zrzuty `work/pomiary/etap120/pr_slot0…2.png`.
- Narzędzia, maski, rozmiary, Shift, podpowiedź — jak wyżej [kod]; cofnij — jeden krok (zamiana), wypełnianie —
  4-sąsiedztwo, ten sam kolor, paleta `wiersz + kolumna·8` — sprawdzone z kodem [kod]. Obramowanie podpowiedzi
  (dawny margines 2 px) — Etap 257 [kod]: bez marginesu, wiersze co 11 px; kolor tekstu — domyślny GadText 0xffffffff
  (GUI_AFENGINE.md) [kod]; najmniejszy rozmiar 50 × 10 z kodu (Etap 120, `OaUi.af_tooltip`). Zabezpieczenie punktu przed ujemnym indeksem
  [projekt własny].
- ~~Zaznaczenie koloru: ramka na polu palety [uproszczenie: wygląd nieodczytany]~~ — Etap 165: pasek bieżącego koloru
  Fill(kolor, 508, 168, 80, 14) nad paletą (0x4223ab), pola bez ramki; kolor startowy = pole 0 [kod + pomiar]. Napis pod
  modelem — nazwa typu z pliku .object (0x41b442).
- Kamuflaż End/Home bez zawijania jak lista samolotów [kod, Etap 258: 0x41bc55 / 0x41bc71 → 0x41aad0 / 0x41aaf0 —
  następny (+0x18) / poprzedni (+0x14) wpis bieżącego kamuflażu +0x3c, brak wpisu — nic].
- ~~Okna: ramka i przyciski prototypu [uproszczenie]~~ — od Etapu 86 (R26) AfWindow styl 1 z kodu (`OaUi.af_window`) w wymiarach
  z `Game\Layout\Pr*.txt` (audyt Etap 221: wpis nieaktualny).
- Zapis do `user://Stickers` (plików gry nie zmieniamy); `OaSkins.sticker_texture` szuka tam najpierw, więc
  własne naklejki działają w grze przez `playersticker1..3`.

## Otwarte

- ~~Ustawienia gracza (GuiStickerSetup, AfEngine 0x10079f70…)~~ — Etap 78 (DOGFIGHT.md, okno „Ustawienia gracza”).
- ~~Pole +0x70 węzła~~ (Etap 120), ~~kolor tła kamery~~ (Etap 126), ~~wygląd zaznaczenia koloru~~ (Etap 165),
  ~~światło otoczenia~~ (Etap 131; mnożnik kamery `+0x964` — Etap 258).

Testy (Etap 77, `OA_PR_TEST=quit`): rozmiary domyślne, pędzel (krok co klatkę), kwadrat, wypełnianie, cofnij,
okrąg, odcinek: ten sam piksel → 1 piksel mimo maski, maska r < 2, obcinanie (−10..80 → 0 i 63), kwadrat z
Shiftem, PgDn/PgUp, zapis/odczyt TGA, nakładka. Zrzuty: `work/pomiary/etap77/` (`OA_PR_MOUSE=x,y` —
podpowiedź, `OA_PR_SLOTVIEW=n` — widok miejsca).

## Klawisze przycisków — Etap 83 **[kod]**

Każdy przycisk pokoju po utworzeniu (0x418a80) dostaje klawisz DIK przez FUN_00417f80(klawisz, 1, 2): wciśnięcie →
stan 1 (obraz wciśnięcia), puszczenie → stan 2 i akcja. Zgodne z `readme.txt` 1.2 (readme z wersji demo nazywa
narzędzie 4 „Zoom tool” i tak brzmi nazwa obrazu `pr_tool_4_zoom`, ale podpowiedź 755 i kod to gumka).

| Klawisz | Przycisk | Klawisz | Przycisk |
|---|---|---|---|
| Esc (0x01) | wyjście (0x418eb8) | F1–F6 (0x3b–0x40) | pędzel, odcinek, wypełnianie, gumka, okrąg, kwadrat |
| V (0x2f) | widok miejsca | Z (0x2c) | cofnięcie |
| M (0x32) | samolot | Backspace (0x0e) | czyszczenie |
| C (0x2e) | kamuflaż | P / E / D (0x19 / 0x12 / 0x20) | połóż / pobierz / usuń naklejkę |
| PgUp / PgDn (0xc9 / 0xd1) | poprzedni / następny samolot | L / S (0x26 / 0x1f) | wczytaj / zapisz |
| Home / End (0xc7 / 0xcf) | poprzedni / następny kamuflaż | 1 / 2 / 3 (0x02–0x04) | miejsca naklejek |

Ctrl+Z z prototypu usunięte (oryginał: Z).

## Okna — Etap 86 (audyt R26) **[kod]**

Wszystkie okna pokoju rysowane jak AfWindow styl 1 (`OaUi.af_window`), gadżety względem obszaru okna, przyciski
GadTextButton z akcją przy puszczeniu LPM:

| okno | kod | podpis | zawartość |
|---|---|---|---|
| PrExit 240,190 245×75 | 0x4195b4…0x4197da | 227 | napis 228 (30, 10); 11 Tak (20, 30), 12 Nie (115, 30), szer. 110 |
| PrPaint*Tool 115,135 340×85 (gumka 140,174 380×85) | 0x41f160, 0x41ec60, 0x41f650, 0x41fc40, 0x420410 | 246 / 245 / 247 / 248 / 249 | napis 241 (10, 10); GadCheckbox 242–244 w (40/125/210, 25); 13 Ok (135 \| 175, 45), 14 Anuluj (230 \| 270, 45), szer. 110 |
| PrChangePlane / PrChangeCamo 300×225 | 0x41c681 / 0x41cb46 | 255 / 256 | lista (10, 10) 255×150; 33 Zmień (0, 165), 14 Anuluj (0, 185), szer. 300 |
| PrLoadSticker 118,126 385×180 | 0x422766 | 251 | lista plików (10, 10) 210×150; 31 Wczytaj (245, 120), Anuluj (245, 140), szer. 140 |
| PrSaveSticker 128,116 365×200 | 0x422d38 | 253 | pole (10, 170) 210×10, lista (10, 10) 195×150; 32 Zapisz (230, 135), Anuluj (230, 155), szer. 135 |
| komunikat (0x417780) | — | 229 | napis (10, 5); okno: szer. napisu + 20 × wys. napisu + 40, środek ekranu; „Ok” (stały napis) o szerokości domyślnej w ((w − szer.)/2, h − 30) |

„To narzędzie nie ma ustawień” — tekst 240 (0x41e75d). Wcześniej port miał przyciski Anuluj w złych miejscach
(195 / 152 / 167) i napisy „Quit” / „Load” w miejscu tekstów 11 / 31.

## Etap 118 — światła podglądu z kodu [kod]

0x41acca…0x41add7: trzy CcLight dodane do pokoju podglądu (AddToRoom), w punktach +0x94 = (0.5, 0, 0), (−0.5, 0, 0)
i (0, 0.1, −0.5) układu gry; natężenie +0x148 = 1, promień wewnętrzny +0x14c = 1, zasięg +0x150 = 2, +0x155 = +0x156 = 1,
potem NotifyChange. CcLight::LitPoint (Cc 0x10007760) liczy światło punktowe: wektor do światła z położenia +0x4c,
tylko powierzchnie zwrócone do światła, poza zasięgiem nic, między 1 a 2 jednostkami spadek liniowy
(zasięg − d)·+0x118 (GetAttenuationAtDist 0x10006530), mnożone przez natężenie i kolor. Port: OmniLight3D (energia 1,
zasięg 2, spadek liniowy od środka [uproszczenie: bez pełnej jasności do 1 j.]), położenia po odbiciu z.
Zrzuty: `work/pomiary/etap118/pr_przed.png`, `pr_po.png` (test `tests/_pr_shot.gd`, OA_SHOT=<plik>).
Światło otoczenia podglądu (0.5) — nieodczytane [uproszczenie] (Etap 130: pole +0x964 kamery to nie ono; Etap 131:
kolor1 materiału, shader — niżej).

## Etap 126 — kolor tła kamery **[kod]**

- GtScreen::ScreenClear w Cc.dll jest pusty (0x10006340, wirtualny); czyszczą sterowniki. gtDirect3D.dll:
  IDirect3DDevice7::Clear (vtable+0x28) z kolorem 0 i flagami 3 (cel + bufor Z) (0x10003020…0x10003036) oraz
  ClearZ(x, y, w, h) → Clear(1, prostokąt, 3, 0xff000000, …) (0x100046b6…0x100046d1); gt3DFX.dll: grBufferClear(0,
  0xff, 0xffff) (0x1000276d…0x10002779). Tło jest więc czarne w obu sterownikach — port (czerń) zgodny; wniosek
  zamieniony na kod. Dogfighter.exe nie importuje CcCamera::SetAmbient (Cc 0x1001bb00, pole +0x964, domyślnie
  (1, 1, 1) w konstruktorze 0x1001a245); wynik oświetlenia wierzchołka mnoży się przez to pole (Cc 0x10018cd0…0x10018cfe i
  0x10018e79…0x10018ea7) [kod, Etap 258] — przy (1, 1, 1) bez zmian, więc shader bez mnożnika jest zgodny. Otoczenie
  środowiska 0.5 w `paintroom.gd` działa tylko na siatki bez shadera Cc [uproszczenie].

## Etap 130 — pole +0x964 kamery i składanie świateł **[kod]**

- `CcCamera +0x964…+0x96c` to kolor RGB `fog_ambient`: polecenie konsoli nr 13 (rejestracja „fog_ambient”
  AfEngine 0x1003fbba, obsługa `NfEngine::ConsoleCommand` 0x100429b3…0x10042a06: `SetAmbient(atof(r)/255,
  atof(g)/255, atof(b)/255)`, stała 0x1007dc4c = 1/255). SetAmbient importuje tylko AfEngine (Dogfighter.exe nie);
  obok są „fog_color” (12) i „fog_density” (11). Żaden plik gry (skrypty, `.ini`) tych poleceń nie wywołuje —
  zostaje domyślne (1, 1, 1) z konstruktora (0x1001a160 / 0x1001a245).
- Użycie (Cc 0x10016800…, oświetlanie wierzchołków wielokąta): wartość startowa = kolor wierzchołka (+0x44…+0x4c
  struktury z tablicy obiektu +0x14c; alfa +0x40) albo wynik obiektu oświetlenia (`[ebp+0x18]`, vtable +0 / +4);
  potem dla każdego światła c := c·(1 − Lᵢ), na końcu wynik = clamp(1 − c, 0, 1)·fog_ambient (0x10018b6d…0x10018cfe).
  Czyli światła składają się „1 − Π(1 − L)”, a fog_ambient jest mnożnikiem całości — przy (1, 1, 1) bez wpływu.
- Światło otoczenia podglądu w oryginale to więc wartość startowa wierzchołka, nie pole kamery. Skąd pochodzi kolor
  wierzchołka (+0x44), nie ustaliłem (plik CCF nie zapisuje koloru wierzchołka; konstruktor CcVertex 0x10013760 ma
  0x1c bajtów) — port zostaje przy 0.5 [uproszczenie]. Następny krok: zapisujący +0x40…+0x4c tablicy +0x14c albo
  pomiar jasności strony nieoświetlonej w Wine.

## Etap 131 — oświetlenie podglądu z kodu **[kod]**

- Kolor startowy wierzchołka (Etap 130: „+0x44 tablicy +0x14c”) to w rzeczywistości **materiał wielokąta**:
  `[esp+0x68]` = `[[this+0x10]+0x14]` (zapis 0x10016814 przed trzema push), a wielokąt → +0x14 to CcMaterial
  (ten sam łańcuch co sprawdzanie wody +0x5c). +0x44…+0x4c = `color1` chunka 0x2140 (zapis 0x100265a7), +0x50…+0x58 =
  `color2`, +0x40 = liczba. Obiekt `[ebp+0x18]` (vtable +0 / +4 przy materiale +0x4 = 4) daje inny kolor startowy;
  w danych +0x4 ∈ {0, 3} [pomiar].
- Jasność wierzchołka: c = (1 − color1)·(1 − L·color2), wynik clamp(1 − c, 0, 1)·fog_ambient (= 1)
  (0x10017e0a, 0x10018d07…0x10018cfe). Światła: CcLight::LitPoint (0x10007760) — d = światło − punkt, gdy d·N ≥ 0
  i |d| < zasięg: k = (d·N)/|d| (Lambert), powyżej promienia wewnętrznego ·(zasięg − |d|)·+0x118, +0x118 =
  1/(zasięg − wewn.) = 1 (0x100079a8…0x100079ba), ·natężenie; akumulator ·= (1 − k·kolor) — „1 − Π(1 − k)”.
  L = 1 − akumulator [kod: ten sam wzorzec po LitPoint w CcLight 0x10008d0f…0x10008d7e; wierzchołek obiektu bierze X
  z +0x1c i liczy c = (1 − c1)·(1 − X·c2), 0x10018d1a…0x10018d9e — miejsce zapisu X nieodczytane, uproszczenie].
- Samoloty: color1 = 0.25, color2 = 1 → bez światła 25 % jasności tekstury, w pełnym świetle 100 %.
- Port: `shaders/pr_vertex_light.gdshader` — oświetlenie w wierzchołkach (Gouraud) trzema światłami panelu,
  tekstura mnożona w przestrzeni ekranu (sRGB); `paintroom._pr_light_materials` zamienia materiały modelu
  (bez nakładek `_oa_sticker` — te w oryginale są bez oświetlenia), color1 z extras `ccf_color1`, color2 =
  baseColorFactor; OmniLight3D zostają jako położenia (ukryte), otoczenie 0.5 nie działa na model.
  Warianty shadera: przezroczysty, przycinany, bez odrzucania tylnych ścian.
- Przy wyjściu: materiały trzymane w `_pr_mats` do `_exit_tree` (bez tego test kończył się komunikatami gles3
  „material is null” — materiały zwalniane, gdy instancje jeszcze ich używały); stary model zdejmowany z drzewa
  przed `queue_free`.
- Zrzut: `work/pomiary/etap131/porownanie.png` (góra — przed, otoczenie 0.5; dół — po: strona zwrócona do świateł
  jasna, spód skrzydeł przy 25 %). `OA_PR_TEST` 0 błędów, bez komunikatów.

## Etap 169 — model startowy [kod + pomiar]

- Lista modeli powstaje z `UpFileInfo::FindFirst / FindNext` po `Game\Objects\AirCrafts\*.object` (0x41bdb1…0x41c050),
  w kolejności plików archiwum: Bf109, Me262, Fw190, Zero, Komet, Stuka, FiatG50, Hellcat, BlackWidow, Mustang,
  Hurricane, Dauntless, Spitfire, Typhoon [kod + dane].
- Pokój malowania nie czyta `playertype`; zmienna występuje tylko w odprawie (0x403de7…0x404425) [kod]. Zrzut z Wine:
  przy `sets playertype "AcHurricane"` w user.ini pokój otwiera się z Typhoonem, czyli ostatnim plikiem archiwum [pomiar].
- Port: lista w odwrotnej kolejności archiwum (ostatni plik na czele), start = czoło listy; bez archiwum —
  alfabetycznie [projekt własny]. Wcześniej port brał `playertype` albo pierwszy model alfabetycznie.
  Zrzut `work/pomiary/etap169/p_paint2.png` — Hawker Typhoon.
