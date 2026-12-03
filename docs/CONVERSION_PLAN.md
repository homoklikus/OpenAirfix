# Strategia konwersji

Zasada: konwerter uruchamia gracz lokalnie na własnej kopii gry. Wynik trafia do katalogu użytkownika
(np. `godot/converted/`), nigdy do repozytorium. Każdy konwerter ma test zgodności z oryginałem.

## Architektura (od Etapu 1: C++20 + CMake)

```
tools/cc_formats/   specyfikacje .ksy (cc-tools, CC0) + wygenerowane parsery C++ (Kaitai 0.11)
libs/oaformats/     wspólna biblioteka C++: UpArchive/PackageSet (.up), gti_decode (.gti),
                    ccf_load (.ccf), af_parse (.object i inne chunki 4CC)
tools/ccf2gltf/     konwerter CCF → GLB (tinygltf)
tools/gti2png/      konwerter GTI → PNG (stb_image_write)
godot/              projekt Godot 4 + GDExtension (godot/extension, godot-cpp)
tools/prototypes/   prototypy referencyjne w Pythonie (udsp.py, gti2png.py) — nie są wymagane;
                    gti2png.py zastąpiony przez C++ (zgodność pikseli potwierdzona), udsp.py — przez UpArchive
third_party/        kaitai runtime, tinygltf (+json, stb) — kopie z licencjami
```

Python nie jest wymagany do zbudowania ani uruchomienia rdzenia (`oaformats`, `ccf2gltf`).
Wyjątek: opcjonalny moduł GDExtension. Jego zależność godot-cpp generuje bindingi skryptem
`binding_generator.py` (wymóg upstreamu).

## Zasoby i stan

| Zasób | Źródło | Cel | Stan |
|---|---|---|---|
| Archiwa | `.up` | wirtualny system plików (`PackageSet`) | ✅ C++ |
| Tekstury | `.gti` typ 7/8 | PNG (`gti2png`) / osadzone w GLB | ✅ C++ — 1833/1833 + pakiety językowe |
| Modele | `.ccf` (samoloty, meble, przedmioty, jednostki) | **GLB** | ✅ 215/215 obiektów z `Game\Objects` |
| Domy | `.world` + `.ccf` (pokoje, BSP, wypalone oświetlenie) | **GLB** (pokój w `extras`) + kolizje / portale w `converted/collision/*.json` | ✅ 29/29 (Etap 4; malowanie wierzchołków — Etap 134, ccf2gltf 0.7.3) |
| Rozstawienie obiektów | `.level` | scena Godota / JSON | ✅ `level2godot` (Etap 5: 31/31 poziomów) |
| Definicje obiektów | `.object` | JSON / `Resource` | ✅ chunki używane przez grę (`CCFF`/`TEXU`/`MESH`, `GRAV`, MODL / IAOB — edytor domu, R93) |
| Naklejki, dźwięki | `.tga`, `.wav` | bez zmian | ✅ formaty standardowe |
| Teksty | `.loc`, `.txt`, `.fnt` | JSON / `Translation` | ✅ `text2json` (Etap 8), układy i czcionki czytane w porcie (`OaUi`) |
| Misje | `.afs` + `.brf` + `.level` | interpreter / transpiler AFS | ✅ `oaafs` (kompilator i maszyna wirtualna), 20/20 misji kampanii |
| Logika | `.type`, `.mode` (DLL) | reimplementacja w C++ (GDExtension) i GDScript | ✅ z kodu (AUDYT.md; otwarte: R97, R98, R100, R101, R103) |

## Budowanie

Wymagania: kompilator C++20 (sprawdzone: GCC 11.4), CMake ≥ 3.20, opcjonalnie Ninja.

```bash
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build                       # → build/tools/ccf2gltf/ccf2gltf, build/tools/gti2png/gti2png
```

GDExtension (opcjonalnie):

```bash
git clone --depth 1 --branch godot-4.5-stable https://github.com/godotengine/godot-cpp third_party/godot-cpp
cmake -S . -B build -DOPENAIRFIX_BUILD_GDEXTENSION=ON
cmake --build build --target openairfix_gdext_install   # → godot/bin/libopenairfix.*.so
```

Profil klas (`godot/extension/build_profile.json`) ogranicza godot-cpp do używanych klas,
dzięki czemu kompilacja trwa około minuty zamiast kilkunastu.

## ccf2gltf — użycie

```bash
ccf2gltf --game "/ścieżka/Airfix Dogfighter" \
         --object 'Game\Objects\AirCrafts\AcSpitfire.object' \
         -o godot/converted/AcSpitfire.glb
```

| Opcja | Działanie |
|---|---|
| `--object <ścieżka>` | definicja obiektu; z niej brany jest model (`CCFF`) i katalog tekstur (`TEXU`) |
| `--ccf <ścieżka> --textures <katalog>` | alternatywnie: bezpośrednio model i katalog tekstur |
| `--skin <nazwa>` | wariant malowania: podkatalog obok katalogu tekstur (Spitfire: `BrownBlue`, `GreyGreen`) |
| `--all-lods` | także niższe LOD-y (w węźle `LODs`); domyślnie tylko najwyższy |
| `--frame actor\|scene` | `actor` (domyślnie): względem węzła `thirdperson`, nos zawsze w +Z glTF; `scene`: surowy układ pliku (diagnostyka) |
| `--keep-portals` | domy: zachowaj portale widoczności (domyślnie pominięte) |
| `--no-prelit` | domy: zwykłe oświetlenie zamiast wypalonych kolorów narożników |
| `--report <plik>` | raport JSON (domyślnie `<wynik>.report.json`) |
| `--batch <katalog> --out-dir <katalog>` | konwersja wszystkich `.object` i `.world` z katalogu archiwum + `summary.json` i `summary.md` |

Domy: `ccf2gltf --game "<gra>" --batch 'Game\Worlds' --out-dir godot/converted/worlds` (oraz `Game\Worlds\Dogfights`).

Kamuflaże samolotów (Etap 75): `tools/convert_skins.sh "<gra>"` — gti2png z podkatalogów `Graphics\Models\<typ>`
(oprócz `Textures`) do `godot/converted/aircraft/skins/<typ>/<kamuflaż>/`, 14 typów × 2 kamuflaże, 4.9 MB
(`docs/SKINS.md`).

```bash
ccf2gltf --game "/ścieżka/Airfix Dogfighter" --batch 'Game\Objects\AirCrafts' --out-dir godot/converted/aircraft
```

Czyta bezpośrednio z `Resource.up`, bez rozpakowywania. Konwersja (wersja 0.3.0):
- korzeń obiektu = węzeł z pola `MESH` w `.object` (CcNull `thirdperson` albo mesh mebla); eksportowane jest tylko
  jego poddrzewo (np. bez wersji zniszczonych); pusty `MESH` → `thirdperson` → jedyny węzeł najwyższego poziomu;
- układ aktora: transformacje wyrażone względem korzenia;
- LOD a części: reguła z `FILE_FORMATS.md` (nazwa `LOD<n≥2>` albo identyczna transformacja i mniej trójkątów);
  części eksportowane, niższe LOD-y tylko z `--all-lods`;
- odbicie osi Z (lewoskrętny → prawoskrętny); nos w +Z, lewe skrzydło po +X, zgodnie z konwencją glTF.
  Do wersji 0.1 było odbicie X w układzie sceny; dla Spitfire'a geometria wychodzi identyczna, a początek układu przesuwa się do `thirdperson`;
- macierze obrotu w konwencji wektorów wierszowych (D3D), potwierdzonej w Etapie 2;
- węzeł na mesh z transformacją z pliku (pozycja + obrót); `CcNull` jako puste węzły (punkty montażu broni, śmigło, naklejki, kamera);
- prymityw na materiał; wierzchołki rozdzielane według (indeks, UV);
- normalne z pliku, jeśli są skończone i niezerowe. W przeciwnym razie (brak, NaN) liczone z sąsiednich trójkątów
  (ważone polem), a gdy suma się znosi (ścianki dwustronne), brana jest normalna pierwszego sąsiedniego trójkąta;
- tekstury osadzone jako PNG w `bufferView`;
- tryb alfa (OPAQUE/MASK/BLEND) z tekseli pokrytych UV danego materiału;
- kolor bazowy = `color2` materiału (przeliczony z sRGB do wartości liniowych); dla tekstur ~biały, istotny dla materiałów bez tekstury;
- `TEXCOORD_0` tylko w prymitywach z teksturą; trójkąty zdegenerowane z danych źródłowych pomijane (liczone w raporcie);
- domy (wersja 0.4.0): układ sceny domu; portale (meshe wskazywane przez `portal_bsp`) pominięte; nazwa pokoju w `extras.room`
  węzła; materiały, których wszystkie trójkąty mają `cc_poly_paint`, dostają `COLOR_0` (liniowy) i `KHR_materials_unlit`;
- materiały matowe i niemetaliczne (silnik bez PBR); kolory CCF zapisywane w `extras`.
- wersja 0.5.0 (Etap 67): każdy węzeł ma w `extras.ccf_parent` nazwę rodzica z CCF (model w glTF jest
  spłaszczony), a węzeł CcNull z danymi instancji INS3 — `extras.ins3_class` i `extras.ins3_param`
  (rekord INS3 w bloku węzła 0x4200 → 0xf010/0xf020). Geometria, materiały i bufor binarny bez zmian względem 0.4.0
  (sprawdzone porównaniem plików baz). Zbudowany ręcznie przez g++ (`work/bin/ccf2gltf`; poprzednia wersja
  w `work/bin/_stare/e66/`).
- wersja 0.6.0 (Etap 134): domy — kolory narożników przeliczone tak jak gra przy wczytaniu poziomu
  (`CcWorld::VertexPaint(true)`, biblioteka `oa::formats::ccf_vertex_paint`; światła CcLight z sekcji instancji,
  tryby malowania z chunka 0x2150 materiału, cienie po statycznym BSP pokoju światła [uproszczenie]); raport
  `vertex_paint` (obiekty, trójkąty, narożniki w zasięgu / zasłonięte). `--no-vertex-paint` — kolory z pliku
  (= ten sam algorytm bez cieni). Poprzednia wersja w `work/bin/_stare/e133/`; domy przed zmianą
  w `work/pomiary/etap134/glb_przed/`.
- wersja 0.6.1 (Etap 135): przy malowaniu domu obiekty z dynamicznym BSP bez przodka CcNull z danymi węzła są
  zamrażane jak w `CcRoom::Freeze` (malowane, zasłaniają), pozostałe zasłaniają jako obiekty dynamiczne; raport
  `vertex_paint.frozen_objects` / `dynamic_objects`. Poprzednia wersja: `work/bin/_stare/e134/`, domy sprzed zmiany:
  `work/pomiary/etap135/glb_przed/`.
- wersja 0.6.2 (Etap 136): poprawiona reguła jednostronności zasłaniania (wielokąt BSP liczy się przy
  kierunek·normalna ≥ 0, Cc 0x10039398). Poprzednia wersja: `work/bin/_stare/e135/`, domy sprzed zmiany:
  `work/pomiary/etap136/glb_przed/`.
- wersja 0.6.3 (Etap 137): węzły obiektów niepomalowanych przy wczytaniu (niestatycznych w pokojach) mają
  `extras.ccf_runtime_lit`, materiały — `extras.ccf_paint_mode` / `ccf_paint_corners` (chunk 0x2150); geometria
  i kolory bez zmian względem 0.6.2 (bufor binarny identyczny). Poprzednia wersja: `work/bin/_stare/e136/`.
- wersja 0.6.4 (Etapy 139–140): COLOR_0 domów zapisywany wartościami silnika (przestrzeń ekranu), bez przeliczenia
  na liniowe — importer Godota nie przelicza COLOR_0, a renderer gl_compatibility liczy bez konwersji sRGB [pomiar
  `work/pomiary/etap139/godot_kolory.gd`] [projekt własny: odstępstwo od glTF]; węzły siatek z chunkiem 0xF0B0
  instancji (CcObject +0x19a, statyczny) mają `extras.ccf_static`. Domy 29/29 i modele `aircraft(s)`, `dynamic`,
  `units`, `static` (`--all-lods`) przekonwertowane ponownie — geometria modeli identyczna z poprzednimi wersjami
  (`work/pomiary/etap139/glb_diff.py`: 215/215 plików bez różnic węzłów, prymitywów, alfy i TRS). Poprzednia wersja:
  `work/bin/_stare/e139/`, domy sprzed zmiany: `work/pomiary/etap139/glb_przed/`.
- wersja 0.6.5 (Etap 141): trójkąty materiałów z `+0x3c` = 2 dostają normalną ściany N = (v2 − v0) × (v1 − v0)
  (render Cc 0x10019061…0x10019179) zamiast normalnych wierzchołków z pliku; wierzchołki takich ścian rozdzielone.
  Zgodność orientacji: 100 % normalnych ścian zgodnych z nawinięciem glTF, 0 % przeciwnych do starych normalnych
  [pomiar `work/pomiary/etap141/fn_cmp.py`]. Modele i domy przekonwertowane ponownie; zbiór trójkątów kolizji bez
  zmian, ale importer Godota układa je w innej kolejności w 7 z 85 siatek `ally_base` [pomiar] — patrz PROTOTYPE.md.
  Poprzednia wersja: `work/bin/_stare/e141/`.
- wersja 0.6.6 (Etap 171): węzły statyczne bez 0xF0B1 (CcObject +0x19b) mają `extras.ccf_collide = false` — FreezeAll
  bierze do statycznego BSP tylko obiekty z +0x19a i +0x19b. Modele `static/` (`--all-lods`) przekonwertowane ponownie,
  104/104 identyczne poza extras; poprzednie pliki `work/pomiary/etap171/glb_przed/`, poprzedni program
  `work/bin/_stare/e171/`.

Budowa narzędzi i rozszerzenia (od Etapu 171): cmake 3.31.6 i ninja z PyPI w `work/narzedzia/pyt`, godot-cpp
`godot-4.5-stable` w `work/narzedzia/godot-cpp` (kopia bez `.git`); katalog budowania w `/tmp` (w podłączonym folderze
CMake nie może usuwać plików):
`PATH=work/narzedzia/pyt/bin:$PATH PYTHONPATH=work/narzedzia/pyt cmake -S . -B /tmp/bgd -G Ninja
-DCMAKE_MAKE_PROGRAM=work/narzedzia/pyt/bin/ninja -DOPENAIRFIX_BUILD_GDEXTENSION=ON -DOPENAIRFIX_BUILD_TOOLS=ON
-DOPENAIRFIX_BUILD_LAUNCHER=OFF -DOPENAIRFIX_GODOT_CPP_DIR=work/narzedzia/godot-cpp -DCMAKE_POSITION_INDEPENDENT_CODE=ON`.

## gti2png — użycie

```bash
gti2png plik.gti wynik.png [--prefer-opaque]
gti2png --info plik.gti
gti2png --game "/ścieżka/Airfix Dogfighter" --gti 'Graphics\Textures\FOTYG2.gti' -o fotyg2.png
gti2png --game "/ścieżka/Airfix Dogfighter" --batch . --recursive --out-dir png/ [--language Polski]
```

Zapisuje poziom 0 wariantu truecolor, przy obu wariantach domyślnie `argb8888`. Nazwy plików (Windows-1252
w archiwach) zapisuje w UTF-8. W trybie wsadowym tworzy raport `gti2png_summary.json` z formatami źródłowymi,
listą plików z dwoma wariantami i niepowodzeniami. Całe `Resource.up` (1833 tekstur) przetwarza w ok. 3 s.

Raport zawiera, osobno dla każdego meshu: liczby źródłowe i zapisane, poziom LOD, rodzica, transformację,
zakres UV, indeksy poza zakresem, trójkąty zdegenerowane, normalne uzupełnione, a także statystykę
nawinięcia, materiały, tekstury, obwiednię i ostrzeżenia.

## Walidacja Etapu 1 (Spitfire)

| Kontrola | Wynik |
|---|---|
| Geometria, wszystkie LOD-y (`--all-lods`) | 475 wierzchołków / **663 trójkąty** — jak w źródle; zapisano 663 trójkąty (812 wierzchołków po rozdzieleniu UV) |
| Geometria, najwyższy LOD | 12 meshy, 285 wierzchołków / 406 trójkątów → zapisano 406 trójkątów, 484 wierzchołki |
| Indeksy poza zakresem / trójkąty zdegenerowane | 0 / 0 |
| Nawinięcie (zgodność z zapisanymi normalnymi) | 627/635 = 98,7%; niezgodne: 4 w `prop1` i 4 w `prop1LOD2` (łopaty śmigła) |
| UV | wszystkie w [0,1]; brak trójkątów bez UV |
| Materiały / tekstury | 18 materiałów, 7/7 tekstur znalezionych, 0 brakujących odwołań |
| Wymiary (glTF) | rozpiętość 0,610, wysokość 0,180, długość 0,533; stosunek rozpiętości do długości 1,15 (Spitfire Mk IX: 1,19) |
| Khronos glTF-Validator 2.0.0-dev.3.10 | 0 błędów, 0 ostrzeżeń, 0 uwag (4 warianty pliku) |
| Godot 4.7.2 | import bez błędów (scena + 7 tekstur); render w 7 widokach; GDExtension `OrbitCamera3D` ładuje się |

Sceny kontrolne: `godot/tests/verify_*.tscn` (stałe kamery: przód, tył, boki, góra, dół, 3/4).
Zrzut ekranu bez okna (Xvfb):

```bash
xvfb-run godot --path godot --rendering-driver opengl3 --write-movie out.png --fixed-fps 2 --quit-after 2 res://tests/verify_top.tscn
```

## Walidacja Etapu 2 (14 samolotów)

`ccf2gltf 0.2.0 --batch 'Game\Objects\AirCrafts'` — 14/14 modeli, 0 błędów, 0 brakujących tekstur.

| model | trójkąty źr./zap. | nawinięcie | niezgodne (gdzie) | obroty niediag. | normalne uzup. / NaN | wymiary x·y·z | malowania |
|---|---|---|---|---|---|---|---|
| AcBf109 | 348/348 | 98,7% | 7 (śmigło, kadłub) | 1 | 8 / 0 | 0,548·0,160·0,493 | BeigeGreen, Grey |
| AcBlackWidow | 452/452 | 98,4% | 12 (śmigła) | 0 | 37 / 0 | 1,100·0,225·0,810 | Black, Blue |
| AcDauntless | 350/350 | 100% | 0 | 0 | 60 / 0 | 0,700·0,196·0,546 | LightBlue, Turquoise |
| AcFiatG50 | 278/278 | 98,0% | 8 (śmigło, kadłub) | 2 | 16 / 0 | 0,620·0,170·0,442 | GreenBrown, YellowRed |
| AcFw190 | 366/366 | 98,2% | 11 (kadłub, śmigło) | 0 | 8 / 0 | 0,588·0,197·0,562 | BeigeGrey, GreenRed |
| AcHellcat | 322/322 | 99,4% | 3 (śmigło) | 0 | 8 / 0 | 0,720·0,214·0,536 | Blue, WhiteBlue |
| AcHurricane | 384/384 | 98,3% | 10 (kadłub, śmigło) | 0 | 16 / 0 | 0,674·0,240·0,521 | GreenBlue, GreenBrown |
| AcKomet | 225/225 | 97,6% | 10 (kadłub LOD3) | 3 | 8 / 0 | 0,642·0,191·0,465 | Brown, White |
| AcMe262 | 348/348 | 99,1% | 6 (kadłub LOD3) | 0 | 0 / 0 | 0,682·0,171·0,577 | Green, GreyBrown |
| AcMustang | 360/360 | 99,5% | 3 (śmigło) | 0 | 8 / 0 | 0,638·0,178·0,550 | BlueGrey, GreenGrey |
| AcSpitfire | 406/406 | 98,7% | 8 (śmigło) | 0 | 24 / 0 | 0,610·0,180·0,533 | BrownBlue, GreyGreen |
| AcStuka | 503/503 | 98,8% | 9 (śmigło, kadłub) | 0 | 32 / **2** | 0,770·0,219·0,590 | BrownGreen, Green |
| AcTyphoon | 412/412 | 99,4% | 4 (śmigło, kadłub) | 0 | 8 / 0 | 0,718·0,240·0,542 | GreyGreen, WhiteYellow |
| AcZero | 295/295 | 99,0% | 5 (śmigło) | 2 | 8 / 0 | 0,610·0,152·0,404 | BlackWhite, GreenYellow |

„Niezgodne” liczy wszystkie LOD-y (także nieeksportowane). Pełne dane: `summary.json` i raporty per model.

- glTF-Validator: 14/14 bez błędów, ostrzeżeń i uwag. Pierwszy przebieg wykrył NaN w normalnych AcStuka,
  pochodzące z pliku oryginalnego; po poprawce konwertera plik jest czysty.
- Godot 4.7.2: import 14 modeli bez błędów i ostrzeżeń. Arkusz renderów (widok z góry i 3/4) potwierdza:
  nos w +Z we wszystkich modelach, poprawne barwy oznaczeń narodowych, brak zmirrorowania
  (gwiazda USA tylko na lewym górnym skrzydle Hellcata i Dauntlessa, jak w oryginale).
- Gotowe modele: `godot/converted/aircraft/*.glb` (lokalnie, poza Gitem).

## Walidacja Etapu 3

### gti2png (C++) a prototyp Python — porównanie pikseli RGBA (nie bajtów PNG)

| Zbiór | Wynik |
|---|---|
| `Resource.up`, `--prefer-opaque` (zachowanie prototypu) | **1833/1833 identycznych** |
| `Resource.up`, domyślnie | 1825 identycznych; 8 różnic wyłącznie w plikach z dwoma wariantami (celowo `argb8888`) |
| Pakiety Polski / English (pliki pakietu vs nakładka C++) | 163/163 i 152/152 identycznych |
| Niepowodzenia (Resource + 5 języków) | 0 |

### ccf2gltf 0.3.0 — wszystkie obiekty z `Game\Objects`

Etap 101: wszystkie modele `static/` konwertowane z `--all-lods` (2 z niższymi LOD-ami — bazy, 37 siatek). W grze siatki
LOD są ukryte, ale mają kolizję (`OaLod`, `godot/scripts/lod.gd`) — jak w oryginale, gdzie każdy LOD to osobny CcObject
z siatką fizyczną (samolot stoi na `strip_LOD2`).

Etap 67: modele baz `static/ally_base.glb` i `static/axis_base.glb` przekonwertowane ponownie wersją 0.5.0
(`--object 'Game\Objects\Static\<model>.object'`). Węzły, siatki i bufor binarny identyczne z 0.3.0, różnią się tylko
`asset.generator` i nowe `extras`. Poprzednie pliki: `work/pomiary/etap67/glb_stare/`.

Etap 69: wszystkie 38 modeli `dynamic/` (przedmioty Ia*) przekonwertowane ponownie wersją 0.5.0
(`--object 'Game\Objects\Dynamic\<model>.object'`); porównanie każdego pliku: węzły (bez extras) i bufor binarny
identyczne, różnią się tylko `asset.generator` i `extras` (ccf_parent, ins3_class/ins3_param). Poprzednie pliki:
`work/pomiary/etap69/glb_stare/`. Gra potrzebuje `extras.ccf_parent`, żeby rozdzielić części normal/broken/shards.

| Katalog | Obiekty | Trójkąty zapisane / źródło | Zdegen. pominięte | Normalne NaN | Meshe poza obiektem | Tekstury (brak) |
|---|---|---|---|---|---|---|
| AirCrafts | 14 | 5049 / 5049 | 0 | 2 | 0 | 79 (0) |
| Static (meble) | 104 | 8501 / 8529 | 28 | 16 | 0 | 277 (0) |
| Dynamic (przedmioty) | 38 | 8346 / 8346 | 0 | 0 | 0 | 79 (0) |
| Units (jednostki, znajdźki) | 59 | 10962 / 10970 | 8 | 10 | 40 (wersje zniszczone, promień reflektora) | 132 (0) |

- Samoloty: geometria identyczna z Etapem 2. Bf109 `canopyout1` jest rozpoznany jako LOD bez nazwy.
- Rozpoznane jako LOD wg danych (bez nazwy `LOD`): `canopyout1` (Bf109), `rocket2OD2` (PuRocket). Jako część z transformacją
  rodzica: `cube1_3_1` (`posters_kids_1`; tyle samo trójkątów co rodzic). Wszystkie trzy przypadki sprawdzone na renderach.
- glTF-Validator (215 plików): 0 błędów, 0 ostrzeżeń; 4 uwagi o teksturach o wymiarach niebędących potęgą dwójki (tak jest w oryginale).
- Godot 4.7.2: import 215 modeli bez błędów i ostrzeżeń; 11 arkuszy renderów (siatki po 20 modeli) bez widocznych usterek.
- Gotowe modele: `godot/converted/{aircrafts,static,dynamic,units}/` (lokalnie, poza Gitem).

## Walidacja Etapu 4 (domy)

`ccf2gltf 0.4.0 --batch 'Game\Worlds'` i `'Game\Worlds\Dogfights'`: 29/29 domów (20 misji, 9 map dogfight), 0 błędów, 0 ostrzeżeń, ok. 10 s.

| Kontrola | Wynik |
|---|---|
| Geometria | 122 371 trójkątów (np. `allied_1`: 3835 z 3836; pominięty 1 zdegenerowany), 0 brakujących tekstur |
| Pokoje / portale | 106 pokoi; 154 portale rozpoznane przez `portal_bsp` i pominięte |
| Wypalone oświetlenie | 65–94% trójkątów na dom; 0 materiałów mieszanych |
| Wymiary | dom 53·26·49 j. (`allied_1`) ≈ 13·6,5·12 m przy 0,25 m/j.; mapy z ogrodem do 284·108·273 j. |
| glTF-Validator | 29/29: 0 błędów, 0 ostrzeżeń (8 uwag o teksturach o wymiarach niebędących potęgą dwójki) |
| Godot 4.7.2 | import bez błędów i ostrzeżeń; rendery wnętrz `allied_1` i przegląd 29 domów; scena `scenes/world_viewer.tscn` |

## level2godot — użycie

Wymaga modeli skonwertowanych wcześniej przez `ccf2gltf` w `godot/converted/{worlds,static,dynamic,units,aircrafts}`.

```bash
B=build/tools/level2godot/level2godot
$B --game "$GAME" --godot godot --level 'Game\Missions\Levels\allied1.level' -o godot/converted/levels/allied1.tscn
$B --game "$GAME" --godot godot --batch 'Game\Missions\Levels' --out-dir godot/converted/levels
$B --game "$GAME" --godot godot --batch 'User\Save\Levels'     --out-dir godot/converted/levels_user
```

Scena: `House` (instancja GLB domu) + `Rooms/<pokój>/<obiekt>` (instancje GLB z transformacją) + `Interactive/` (węzły
z metadanymi `IAOB`). Każdy obiekt ma metadane `object`, `level_kind`, a `MODL` dodatkowo `level_name` i `params`.
Obok powstaje `<poziom>.json` (pozycje w układzie gry i Godota), a w trybie wsadowym `levels_summary.json`.
Brakujący model → `Marker3D` i wpis w `missing`. Sceny są lokalne (pochodne danych gry, poza Gitem).
Przeglądarka: `scenes/level_viewer.tscn` (misja `allied1`).

## Walidacja Etapu 5 (rozstawienie obiektów)

`level2godot 0.2.0`: 31/31 poziomów, 0 błędów, 3620/3620 obiektów rozstawionych, 0 brakujących modeli, ok. 2 s.

| Kontrola | Wynik |
|---|---|
| Parser | 31/31 plików bez nadmiarowych bajtów i nieznanych chunków |
| Punkt zaczepienia | 88% z 295 stojących mebli ze spodem < 0,05 j. od podłogi → korzeń `MESH` |
| Yaw | render pokoju dziecięcego `allied1`: regały, biurko, komoda, półka, plakaty tyłem do ścian |
| Kolejność / pitch | test geometryczny 12 wariantów na przewróconych meblach (`axis7`, `Tunnel_Of_Love`) + rendery obrazów opartych o ścianę |
| Roll | znak przyjęty na podstawie jednego przypadku (`allied8`) — pytanie 8k |
| Spójność | wynik narzędzia = niezależne przeliczenie w Pythonie (test), 0 różnic w `axis7` |
| Godot 4.7.2 | import i render scen bez błędów (`work/shots/e5/`) |

## Testy z oryginalną grą (Etap 6)

Serwer MCP `tools/oa_test_mcp` (C++20, binarka w `work/bin/oa_test_mcp`, opis w `tools/oa_test_mcp/README.md`).
Gra działa na kopii roboczej `work/gra_kopia` w pulpicie wirtualnym Wine; `oa_render` renderuje konwersję
z kamerą podaną w układzie gry, a `obraz_porownaj` zestawia oba obrazy. Sprawdzony w maszynie bez Wine na atrapie okna.

## Kolejne kroki

1. ~~Porównanie renderu wnętrza ze zrzutem z oryginalnej gry przez `oa_test_mcp` — wypalone oświetlenie (8g) i znak roll (8k)~~
   — 8g: Etapy 138–142 (zgodne ze zrzutem z gry), 8k: Etap 249 (z kodu, AUDYT R90).
2. ~~Odczyt `.loc` i `.brf` do JSON~~ — `text2json` (Etap 8); polski w tablicy gry, nie CP1250.

### Tła BCKD (Etap 172)

`for b in sky night sunset apocalypse; do ccf2gltf --game "<gra>" --ccf "Graphics\Backdrops\$b.ccf" --textures "Graphics\Backdrops\textures" --frame scene -o godot/converted/backdrops/$b.glb; done`
— 4 sceny: kopuła `layer0` (promień ≈ 168), w `sky` także `clouds0` / `clouds1`; węzeł `backdrop` jako korzeń. Potem `godot --headless --import`.

### ccf2gltf 0.7.0 (Etap 176)

- `--texture-path-before "<k1;k2>"`: katalogi tekstur szukane przed `--textures`, jak lista ścieżek GtTextureGroup (Cc 0x10046c30 / 0x10046e00). Raport materiału: `texture_file`.
- Tła: `for b in sky night sunset apocalypse; do ccf2gltf --game "<gra>" --ccf "Graphics\Backdrops\$b.ccf" --textures "Graphics\Backdrops\textures" --texture-path-before "Graphics\Textures" --frame scene -o godot/converted/backdrops/$b.glb; done`.
  W `sky` `fineday` / `fineclouds` pochodzą teraz z `Graphics\Textures`; poprzednie: `work/pomiary/etap176/backdrops_przed/`.

### ccf2gltf 0.6.9 (Etap 175)

- `--file-colors`: domy dla edytora. Kolory narożników zostają z pliku (edytor nie woła VertexPaint, tylko FreezeAll
  0x429e9f). Zbiór `ccf_runtime_lit` jest liczony na kopii pomalowanej jak w misji. Raport: `vertex_paint.file_colors`.
- Polecenie: `ccf2gltf --game "<gra>" --batch 'Game\Worlds' --out-dir godot/converted/worlds_editor --file-colors`
  (oraz `'Game\Worlds\Dogfights'`). 29/29 modeli, 0 błędów. Misje dalej używają `converted/worlds/`.

### ccf2gltf 0.6.8 (Etap 174)

- `extras.ccf_order` — kolejność obiektu w pliku. Przy nakładających się kopiach (ta sama siatka, ten sam pokój
  i obrys) w grze wygrywa późniejsza: ZFUNC LESSEQUAL (gtDirect3D 0x10003c17…0x10003c5a), SetRoom i lista rysowania
  dopisują na początek (0x100152b0, 0x10020f22) [kod + pomiar Wine: abażur]. Port ukrywa wcześniejsze kopie
  (`_hide_covered_duplicates`, kolizja zostaje).
- Raport: `instances_mesh_order`, `meshes_order`. Światy przekonwertowane ponownie; stare: `work/pomiary/etap174/worlds_przed/`.

### ccf2gltf 0.6.7 (Etap 173)

- `extras.ccf_hidden` — bajt widoczności obiektu (pole `some_bool` w `cc_object` po `some_address` → CcObject +0x199;
  zapis Cc 0x10026e97, odczyt 0x10028dcd; Hide 0x100151e0; render 0x10020d46 pomija niewidoczne). W 29 światach
  10 z 4911 instancji ukrytych: bariery podwórek (`barrier_*`) i strumienie wanny `strale02/03` (allied_5, df_7).
- Raport: `instances_total`, `instances_hidden`.
- Światy przekonwertowane ponownie (`--batch 'Game\Worlds'` i `'Game\Worlds\Dogfights'`, bez `--all-lods`); bufory
  binarne identyczne z 0.6.5, w JSON dochodzą `ccf_collide` (0.6.6) i `ccf_hidden`. Stare: `work/pomiary/etap173/worlds_przed/`.

### ccf2gltf 0.7.4 (Etap 259)

- `--root <węzeł>` — korzeń eksportu zamiast MESH z `.object` (układ aktora względem tego węzła). Użycie: plan
  zniszczonego modelu `--root destroyed` dla AuGrafZeppelin i WuEnterprise → `converted/units/<typ>_destroyed.glb`
  (R103). Bez opcji wynik identyczny z 0.7.3 (JSON bez `generator` i bufor binarny porównane dla obu jednostek).
- Zbudowany z `work/bin/build259/` (main.cpp + ccf_vertex_paint.cpp + obiekty oaformats z budowania rozszerzenia);
  poprzedni program `work/bin/_stare/e258/`. Launcher (ekran Narzędzia) ma dwa nowe zadania z `--root destroyed`
  — źródło zmienione, binarka launchera nie przebudowana (brak SDL3 w środowisku).

### ccf2gltf 0.7.3 (Etap 183)

- Węzły CcNull: `extras.ccf_room` — pokój z pola room węzła w sekcji instancji (CcRoom::LoadSceneCcf 0x10028b98…0x10028bc8,
  szukanie po kluczu 0x100222d0, bez trafienia → świat) [kod]; raport: `nulls[].room`, `nulls_with_room`. W 29 domach
  2408 / 2408 węzłów ma pokój.
- Przekonwertowane ponownie `worlds` i `worlds_editor` (58 plików): bufory identyczne, w JSON dochodzi tylko `ccf_room`
  [pomiar]. Stare pliki: `work/pomiary/etap183/glb_przed/`, stary program `work/bin/_stare/e183/`.

### ccf2gltf 0.7.2 (Etap 182)

- Tryb alfa materiału z trybu mieszania gry: MASK / BLEND (z alfy tekseli pokrytych UV) tylko przy CcMaterial `+0x4`
  (liczba chunka 0x2150) ≠ 0; tryb 0 → OPAQUE, bo gtDirect3D włącza mieszanie tylko przy trybie ≠ 0 i nie używa testu
  alfy (FILE_FORMATS.md „Etap 182”). Raport materiału: `blend_mode`.
- Przekonwertowane ponownie: `aircraft` / `aircrafts` (Game\Objects\AirCrafts), `dynamic`, `static` (`--all-lods`),
  `units`, `worlds`, `worlds_editor` (`--file-colors`) — 273 pliki; bufory binarne identyczne, w JSON zmienia się tylko
  `alphaMode` 1619 materiałów (BLEND / MASK → OPAQUE; w `worlds_editor` kolejne 1164) i `extras` dopisane w wersjach 0.6.6–0.6.8
  [pomiar `work/pomiary/etap182/glb_diff.py`]. Stare pliki: `work/pomiary/etap182/glb_przed/`, stary program
  `work/bin/_stare/e182/`. Po konwersji `godot --headless --import`.

### ccf2gltf 0.7.1 (Etap 177)

- Raport: `normal_len` {avg, min, max} dla siatek z normalnymi w pliku (diagnostyka R58). Pliki .glb bez zmian, modeli
  nie konwertowano ponownie. Binarka w `work/bin/` (poprzednia: `work/bin/_stare/e177/`).
