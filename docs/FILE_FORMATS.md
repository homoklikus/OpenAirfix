# Formaty plików

Legenda: ✅ potwierdzone (zweryfikowane na pełnym zbiorze danych) · 🟡 częściowo · ❓ hipoteza

## Podsumowanie

| Rozszerzenie | Ile | Typ | Standard? | Stan | Czytnik |
|---|---|---|---|---|---|
| `.up` | 6 archiwów | archiwum UDSP + RLE | własny | ✅ | `oaformats` (C++), prototyp `tools/prototypes/udsp.py` |
| `.gti` | 1833 (+języki) | obraz GtIm (paleta + truecolor, mipmapy) | własny | ✅ | `oaformats` + `gti2png` (C++); prototyp `tools/prototypes/gti2png.py` |
| `.ccf` | 285 | scena/model CcFf (chunki u16) | własny | ✅ modele (Etap 1), domy (malowanie wierzchołków, materiały — Etapy 134, 182) | `oaformats` (C++, Kaitai), `ccf2gltf` |
| `.object` `.level` `.world` `.brf` `.roster` `path.dat` | ~320 | kontener chunków 4CC (AfChunkContainer) | własny, prosty | ✅ struktura i chunki używane przez grę (MODL / IAOB — Etap 79, R93) | `oaformats` (`af_chunks`, `level`), `level2godot`; dawniej cc-tools |
| `.afs` | 52 | skrypty misji (41) i poziomów użytkownika (11), **tekst źródłowy** (język C-podobny) | własny | ✅ czytelne | `oaafs` (kompilator i maszyna wirtualna portu) |
| `.txt` (Layout) | 24 | układ GUI (`xywh`, `#`, `!`) | własny, tekst | ✅ czytelne | — |
| `.fnt` | 8 | opis znaków czcionki (tekst) + `.gti` | własny, tekst | ✅ czytelne | — |
| `.msk` | 4 | maski map edytora: 320×256 B, bajt = id pokoju (Etap 228 — opis poprawiony) | własny, binarny | ✅ | — |
| `.loc` | 5 | `id "tekst"`, komentarze `#` | własny, tekst; polski — własna tablica znaków gry | ✅ | `text2json` |
| `.wav` | 104 | PCM 16-bit mono, 22050 Hz (1× 11025, 1× 44100) | **standard** | ✅ | dowolny |
| `.tga` | 42 | TGA typ 2, 32 bpp, 64² / 128² (naklejki) | **standard** | ✅ | dowolny |
| `.type` `.mode` | 9 | **kod** (Win32 DLL) — logika typów aktorów i trybów | — | ✅ zachowanie odczytane punktowo (FLIGHT_MODEL, WEAPONS, AIR_AI, GROUND_UNITS, WATER_UNITS, EFFECTS, DOGFIGHT) | analiza binarna (punktowo) |

Czy da się czytać dane bez analizy EXE? **Tak** — wszystkie zasoby (archiwa, tekstury, modele, poziomy,
skrypty, dźwięki) są czytelne bez dekompilacji. Analiza binarna będzie potrzebna dopiero dla
*zachowania* (fizyka lotu, parametry broni/AI, funkcje wbudowane skryptów AFS), które siedzi w DLL-ach.

---

## UDSP — archiwum `.up` ✅

Little-endian. Zgodne z `ksy/up_package.ksy` z cc-tools i z własną, niezależną analizą.

```
0x00  char[4] "UDSP"
0x04  u32     wersja (0x101)
0x08  u32 size, u32 offset   — tabela katalogów (wpisy 24 B)
0x10  u32 size, u32 offset   — blok nazw (stringi zakończone \0)
0x18  u32 size, u32 offset   — tabela plików (wpisy 24 B)
```
Wpis (katalogu i pliku, ten sam układ `UpHashEntry`):
`u32 hash_nazwy, u32 offset_nazwy, u32 skompresowany, u32 rozmiar, u32 rozmiar_spak, u32 offset`.
Dla katalogu: `rozmiar_spak` = liczba plików, `offset` = pozycja w tabeli plików (bajty).
Hash: algorytm z `UdsPack.dll` (implementacja w cc-tools `extract.py`).

Kompresja (flaga = 1; dotyczy tylko części `.gti`, 1473 plików):
```
0x66 N  <N bajtów>   literały
0x67 N  <N bajtów>   literały, ostatni blok
0x65 N  <4 bajty>    powtórz 4-bajtowy wzorzec (N bajtów)
```
Weryfikacja: 1473/1473 plików rozpakowuje się do dokładnego rozmiaru z tabeli.

Kolejność pakietów: `packlist.ini` → `Resource.up`, potem pakiet językowy; język nadpisuje pliki
Resource o tej samej ścieżce ✅ [kod, Etap 107]: AfEngine 0x100454b0 czyta `Packlist.ini` (0x1009cf28) wierszami
(`;` — komentarz, `@` — nazwa bieżącego języka) i dla każdego tworzy `UpPackage(nazwa, poprzednia głowa)` (import
0x1007c5f4), a nowy pakiet staje się głową listy `+0x614` (0x10045649). `UpFile::UpFile` (UdsPack 0x10002280…0x10002381)
szuka od głowy: Attach → `UpPackage::Open` → przy braku Detach i następny. Ostatni wczytany (język) wygrywa. Port:
`PackageSet::read` od ostatnio dodanego archiwum — zgodnie. Etap 226 (R84): `PackageSet::open_game_dir` czyta
`Packlist.ini` jak gra — w wierszu usuwane wszystkie białe znaki, `;` / pusty pominięty, `@language` → nazwa języka,
nazwa bez `.up` dostaje końcówkę (0x100455c9…0x10045611), kolejność wierszy = kolejność pakietów; brak pliku → oryginał
bierze wszystkie `*.up` z katalogu (0x10045673…), port Resource.up + język [uproszczenie]; pliki bez rozróżniania wielkości
liter [projekt własny]. Instalacja gracza: `Resource.up`, `@language` — wynik jak dawna stała lista (regresja identyczna).

## GtIm — tekstura `.gti` ✅

```
"GtIm" u32(4) ; następnie chunki 4CC + u32 rozmiar:
  CRC0  (4 B)         — suma kontrolna; przy kilku chunkach wygrywa ostatni (Etap 168, kod niżej)
  Imag  u32 typ, u32 w, u32 h, u32 liczba_kolorów_palety, u32 liczba_mipmap, dane…
```
Jeden plik zawiera **tę samą grafikę w kilku formatach**:

| typ | format | potwierdzenie |
|---|---|---|
| 3 | 8 bpp indeks + paleta 256×4 B | rozmiary zgodne z w·h·mipy |
| 4 (`ap88`) | paleta 256×4 B **na początku**, potem pary bajtów (indeks, alfa) na piksel | ✅ Etap 148 — alfa identyczna z `argb8888` tego pliku (cienie AcHurricane, GuTiger: średnia różnica 0.00) |
| 7 (`rgb888`) | 24 bpp, bajty **R,G,B** | ✅ Etap 1 — patrz korekta niżej |
| 8 (`argb8888`) | 32 bpp, bajty **B,G,R,A** (upakowany u32 ARGB) | ✅ Etap 1 |
| 6 | tylko czcionki systemowe | ❓ |

**Korekta Etapu 0 → Etap 1.** W Etapie 0 przyjęto kolejność BGR dla obu typów na podstawie wariantu
„BrownBlue”. Ten test był nierozstrzygający, bo zamiana brąz↔niebieski daje wiarygodny obraz w obie strony.
Poprawna reguła (zgodna z `convert.py` z cc-tools) została potwierdzona trzema niezależnymi testami:
1. `spit_bodyle1` (`rgb888`) i `spit_bodyri1` (`argb8888`) to ta sama grafika kadłuba w dwóch formatach;
   kolory zgadzają się wyłącznie przy tej regule;
2. ogień i eksplozje (`af_fire`, `expl1_*`, `rgb888`) wychodzą pomarańczowe, a nie niebieskie;
3. oznaczenia RAF na Spitfirze mają poprawne barwy: znak typu B na górze skrzydeł (czerwony środek),
   typ C1 na kadłubie, żółte krawędzie natarcia.

Zwykle plik ma jedną parę: `p8`+`rgb888` albo `ap88`+`argb8888`. **9 plików interfejsu** (`Graphics/Frontend/Window/flap*`)
ma oba warianty truecolor. Różnią się treścią (do 74 poziomów w widocznych pikselach), a `rgb888` nie jest
spłaszczeniem `argb8888` na czarne tło. Który wariant pokazuje gra — zależy od sterownika (Etap 168, niżej).

**Wczytywanie w grze (Etap 168) [kod, Cc.dll]:**
- `GtImage::LoadAs(nazwa, GT_FMT, …)` (0x10040240) sprawdza nagłówek `GtIm` / 4 i przegląda chunki. Bierze pierwszy
  `Imag`, którego typ równa się żądanemu formatowi. Z kilku `CRC0` zostaje wartość ostatniego, zapisana w obrazie
  pod `+0x20` (0x100402ea…0x10040317, 0x100403fe).
- `GtTexture::Load` (0x10046340) pyta urządzenie o listę obsługiwanych formatów (vtable +0x20, do 16) i próbuje
  `LoadAs` z każdym po kolei. Gdy żaden wariant nie pasuje, wczytuje typ 8 (`argb8888`), a gdy go brak — typ 7
  (`rgb888`), i przelicza na format urządzenia (0x10041e70).
- W gtDirect3D lista formatów to lista z wyliczenia formatów tekstur Direct3D (0x10001b20: pole `+0x2c` węzłów),
  zależna od sterownika. Dlatego dla plików z oboma wariantami (`flap*`) wariant zależy od karty / sterownika.
  Port bierze `argb8888` (Etap 233: zgodnie z grą w Wine — niżej).
- **Etap 233 (R79) [kod + pomiar Wine]:** gtDirect3D zamienia DDPIXELFORMAT z wyliczenia na kod GT (0x100024de…0x100025aa):
  typ 7 (`rgb888`) tylko dla tekstur **24-bitowych** R8G8B8 (maski 0xff0000 / 0xff00 / 0xff), typ 8 (`argb8888`) tylko
  dla 32 bitów z flagą alfy (DDPF_ALPHAPIXELS) i maską alfy 0xff000000; 32-bitowe X8R8G8B8 nie daje typu 7. Lista jest
  sortowana rosnąco po liczbie bitów (wstawianie 0x100015d0…). W Wine (wine-ge 8-26) lista urządzenia, odczytana
  z pamięci (obiekt gtDirect3D z vtable 0x100050d0, lista `+0x2c` → `+0x34`, węzeł: DDPIXELFORMAT `+0xc`, kod `+0x2c`):
  0xa (X1R5G5B5), 0xb (A1R5G5B5), 0x6 (A4R4G4B4), 0x5 (R5G6B5), 0x8 (A8R8G8B8) — pliki `flap*` wczytują się więc
  jako `argb8888`, tak jak w porcie. `rgb888` wybrałby tylko sterownik z teksturami 24-bitowymi (lista rosnąca:
  24 przed 32 bitami). Port: `argb8888` = zachowanie gry w Wine i na sterownikach bez tekstur 24-bitowych [pomiar];
  uproszczenie zamknięte.
- `CRC0` służy tylko do ponownego użycia tekstury o tej samej sumie w `GtTextureGroup` (0x10046d27…0x10046d4e,
  `GtImage::GetChecksum` 0x10040bb0 = `+0x20`). Bez chunka `GtImage::LoadChecksum` (0x10040050) liczy sumę z danych
  (0x1003ff80). Algorytm nie wpływa na obraz; port go nie potrzebuje.
- Typ 6 występuje tylko w czcionkach systemowych `system*.fnt`, których gra nie używa (Etap 121, R52).

Dane obejmują pełny łańcuch mipmap (poziom 0 pierwszy). Wymiary nie zawsze są kwadratowe (np. 48×64).

Nazwy plików w archiwach są w **Windows-1252**: `Geschütz` (DE), `Engin_Autoguidé` (FR). Polska nazwa
`Pocisk_Samonaprowadzajåcy` ma bajt 0xE5 — to nie błąd, tylko **polska tablica gry** (`å` = ą, patrz „Teksty gry”).
12 plików (czcionki, `door.gti`) ma niestandardowe zakończenie — sprawdzone w przeglądzie dokumentów (2026-12-01)
[pomiar `work/extracted`]: ostatni chunk `Imag` (wariant truecolor, typ 7 albo 8) deklaruje rozmiar większy od reszty
pliku o 0.4–3 KB, ale dane obrazu z pełnym łańcuchem mipmap mieszczą się w obecnych bajtach co do bajtu (np. `door.gti`
typ 7, 128×256, 7 mipmap: potrzeba 131064 B, jest 131064 B). Pliki: `door`, `wl_green`, `bedcurtain`, `bedcurtainside`,
`moonlight`, `moonlight_window`, `armchair_upperhall`, `table_upperhall`, `wl_kid_list`, `curtain` oraz czcionki
`system` / `system12` (nieużywane; w `system12` brakuje 2 B ostatniej mipmapy 1×1). Czytnik nie może więc ufać
polu rozmiaru ostatniego chunka — liczy dane z wymiarów.

## Teksty gry — `<Język>.loc` i odprawy `.brf` ✅ (Etap 8)

Kod: `libs/oaformats/.../game_text.hpp` (`game_text_to_utf8`, `loc_parse`, `briefing_parse`), narzędzie `tools/text2json`.

**`<Język>.loc`** (w katalogu gry, nie w archiwum): wiersze `id "tekst"`, komentarze `#…` (np. `#Allied 1`),
`\n` = nowa linia, `%s` = parametr. 890–892 wpisy na język. Jedna literówka w plikach gry: id 2000 ma `"…".`
(kropka za cudzysłowem) w wersji polskiej, angielskiej i włoskiej — parser bierze tekst do ostatniego cudzysłowu.

**Kodowanie.** English/German/French/Italian — CP1252. **Polski — własna tablica gry** (czcionka bitmapowa),
ustalona statystycznie na Polski.loc i 21 odprawach i **potwierdzona glifami polskich czcionek gry**
(`Polski.up: Graphics/Fonts/*.fnt` — format tekstowy `'znak' = X Y szer wys tekstura`; strona `*_2.gti` z polskimi literami):

| bajt | `$` | `{` | `[` | `]` | `§` | `¨` | `ä` | `å` | `ö` | `ø` | `ü` | `Ü` | `Ö` | `Å` | `}` | `Ä` |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| znak | ś | ć | ł | Ł | Ś | ń | ę | ą | ó | ź | ż | Ż | Ó | Ą | Ć | Ę |

`}`=Ć i `Ä`=Ę mają glify tylko w czcionce wersalikowej `aeroplane.fnt` (w tekstach nie występują). Ń i Ź nie mają
glifów w żadnej czcionce (`;'Ø' =` w `aeroplane.fnt` jest zakomentowane) — niezdefiniowane. Wyjątek: napisy okien systemowych Windows
(id 3 „Włóż dysk CD…”, 280–293 konfiguracja sterownika) są w prawdziwym CP1250 — ich bajty (`³ ¿ ¹ æ ê ó \x9c \x9f`)
nie kolidują z tablicą gry, więc jedna tablica dekoduje cały plik. Kontrola `text2json`: 0 znaków podejrzanych
(pozostałości `$ [ ] { ä å ö ø ü`, U+FFFD) we wszystkich 5 językach.

**Odprawy `.brf`** (`Game\Missions\Briefing`, 21 plików + `AllAircrafts.brf`): chunk `BRIF` z dziećmi
`NAME` (tytuł), `TEXT`/`TXT2` (strony odprawy), `OUTL`/`OUT2` (zarys), `PRIM`/`SCND` (cele główne/dodatkowe),
`SELA` (samolot domyślny), `AIRS` (każdy chunk = jeden dozwolony samolot). Znaczniki: `<br>`,
`<img 'ikona'>tekst</img>` (ikony z `Graphics\Frontend\MissionBriefing`, np. `pickup_paint`), `<img 'prev_page'>`.
W odprawach nie ma odwołań `@NNNN`.
`Dogfighter.exe` (0x4042da, 0x4043ae) przy wyborze misji przepisuje `SELA` do zmiennej konsoli `playertype` **[kod]** — to samolot,
którym gracz startuje, dopóki nie zmieni go przyciskiem „Zmień model”.

## CcFf — scena/model `.ccf` 🟡

Nagłówek `"CcFf" 01 29 09 98`, potem drzewo chunków: `u16 tag, u32 rozmiar` (rozmiar **wlicza**
6-bajtowy nagłówek). Część kontenerów ma pola surowe (np. 4-bajtowe wskaźniki z czasu zapisu)
wplecione między chunki — dlatego potrzebny jest opis per typ (cc-tools `cc_loaded_scene.ksy`).

Główne grupy (wg cc-tools, zgodne z nazwami klas eksportowanych z `Cc.dll`):
`0x1000` pokoje/BSP/mgła · `0x2000` materiały (tekstura, env-map, kolory) ·
`0x3000` blueprinty: `CcMesh` (wierzchołki `0x3110`, wielokąty `0x3120` + UV `0xF060`) ·
`0x4000` instancje: obiekty, światła, lightmapy, flary · `0xF0xx` typy proste (nazwa, kolor, wektor…).

Weryfikacja: parser cc-tools przechodzi bez błędu przez **285/285** plików `.ccf`
(w tym geometrię domów). Przykład: `acspitfire.ccf` — 25 meshy, 475 wierzchołków, 663 wielokąty
(to suma **wszystkich poziomów LOD**; najwyższy LOD: 12 meshy, 285 wierzchołków, 406 trójkątów).

### Struktury potwierdzone podczas konwersji Spitfire'a (Etap 1)

Potwierdzone = wynik konwersji sprawdzony renderem w Godocie i/lub spójnością danych.
Etap 1: Spitfire; Etap 2: wszystkie 14 samolotów. Geometria domów nie była jeszcze konwertowana.

| Element | Pole w ksy | Znaczenie | Dowód |
|---|---|---|---|
| `cc_string` (`0xF020`) | `len` + `value` | u32 długość z `\0`, potem napis | spójne rozmiary we wszystkich plikach |
| `cc_name` (`0xF010`) | `prefix` / `name` | **nazwa obiektu** (np. `r_wing2LOD3`) / nazwa sceny (`build3`) | nazwy meshy, materiałów, punktów montażu |
| `CcMaterial` (`0x2100`) | `some_int` | identyfikator materiału (adres z chwili zapisu) | `material_reference` wielokątów wskazuje te wartości (0 brakujących) |
| `…set_texture` (`0x2110`) | `name` | nazwa tekstury bez rozszerzenia; plik `<TEXU>/<nazwa>.gti` | 7/7 tekstur znalezionych |
| `CcMesh` (`0x3100`) | `int_v` | identyfikator meshu | — |
| | `int_2` | **identyfikator rodzica**: mesh wyższego LOD albo `CcNull` | łańcuchy `xLOD3 → xLOD2 → xLOD1 → thirdperson` |
| | `coord` + `something` (3×`coord_3d`) | pozycja i macierz obrotu 3×3 — **transformacja absolutna** w przestrzeni modelu | patrz niżej |
| `CcVertex` (`0x3110`) | `chunk` + pierwszy `coord_3d` w `chunks` | pozycja (przestrzeń lokalna meshu) + **normalna** (nie zawsze obecna; bywa NaN) | 97,6–100% zgodności normalnych z geometrią (14 samolotów) |
| `CcPolygon` (`0x3120`) | `unknwon_int_1..3` | indeksy wierzchołków **trójkąta** | 0 indeksów poza zakresem, 0 zdegenerowanych |
| | `material_reference` | identyfikator materiału | — |
| | `mapping_coord` (`0xF060`) | UV dla 3 narożników (u,v); początek w lewym górnym rogu, jak glTF | render: tekstury i napisy poprawne |
| `CcNull` (`0x4200`) | `world_maybe` / `some_address` | identyfikator / rodzic | `thirdperson` (rodzic 0) jest korzeniem |

**Transformacje są absolutne, nie względem rodzica.** Wszystkie poziomy LOD jednego meshu mają identyczną
transformację. Gdyby była względna, śmigło (`prop1`, pozycja z=0,245, rodzic `propeller` też z=0,245)
wylądowałoby przed nosem (z≈0,49). Prawe skrzydło to kopia lewego z obrotem 180° wokół Y (`diag(-1,1,-1)`).

**Konwencja macierzy: wektory wierszowe (D3D), `świat = v·M + t`** — wiersze macierzy z pliku to obrazy
osi lokalnych. Rozstrzygnięte w Etapie 2 na AcKomet: korpus, kabina i owiewka są obrócone o 90° wokół Y.
Przy tej konwencji obrócona owiewka obejmuje nieobróconego pilota (z −0,13…−0,12), a koniec kadłuba
(z=0,216) pokrywa się z punktem `flame` (0,215). Przy konwencji kolumnowej owiewka wypada 25 cm za
pilotem, a statecznik ląduje z przodu.

**Układ aktora = węzeł wskazany przez `MESH` w `.object` (zawsze `thirdperson`).** Samoloty są zamodelowane
w różnych orientacjach sceny: 10 nosem w +Z (thirdperson obrócony o 180° wokół Y), 3 nosem w −Z
(Komet, FiatG50, Zero; thirdperson bez obrotu), a BlackWidow bokiem (thirdperson obrócony o 90°).
Po wyrażeniu współrzędnych względem `thirdperson` (`x_aktor = (x_scena − t_tp)·M_tpᵀ`) **wszystkie 14**
mają nos w −Z, lewą stronę w +X i górę w +Y. Dowód: punkty montażu broni (`mgun*`, `cannon*`) z przodu,
`stickertail*`/`flame` z tyłu, węzły `*left*` po +X — w każdym z 14 modeli.

**Układ współrzędnych gry: lewoskrętny.** Dowody: po konwersji z odbiciem jednej osi napisy („JE-J” na
Spitfirze) są czytelne, a amerykańska gwiazda na Hellcacie i Dauntlessie jest tylko na lewym górnym
skrzydle, jak w oryginale. Przód wielokątów: zgodnie z ruchem wskazówek zegara (domyślne D3D).

**Błędy w danych oryginalnych:** AcStuka `prop1`/`prop1LOD2` mają po 2 normalne zapisane jako NaN.
Te wierzchołki leżą na dwustronnej łopacie (przednia i tylna ścianka dzielą wierzchołki), więc ich
normalnej nie da się też uśrednić z sąsiednich trójkątów (suma = 0).

**LOD i części (Etap 3; wcześniejsza reguła „każdy mesh pod meshem to LOD” była błędna).** Mesh podrzędny
wobec meshu jest niższym LOD-em rodzica, gdy:
(a) jego nazwa kończy się na `LOD<n>` z n ≥ 2 albo na samo `LOD`, po odcięciu sufiksu kopii `_<cyfry>`
(np. `shell3LOD2_1`), albo
(b) ma transformację identyczną z rodzicem i mniej trójkątów (np. literówka `rocket2OD2`, Bf109 `canopyout1`).
Pozostałe meshe podrzędne to **części** obiektu, np. 8 części `bed_parents` (słupki, materace, baldachim).
Weryfikacja: w samolotach reguła daje wynik identyczny z Etapem 2 (0 zgubionych części), w meblach odzyskuje
39 części. Sama transformacja nie wystarcza do rozpoznania LOD-u, bo LOD-y kół i łopat mają przesunięte
punkty obrotu (np. `tire_r3_LOD2`).

**Korzeń obiektu = pole `MESH` w `.object`.** Samoloty, jednostki i przedmioty dynamiczne: `thirdperson` (CcNull).
Meble: nazwa meshu (90 ze 104) albo węzła pustego. Plik `.ccf` może zawierać obiekty spoza poddrzewa
korzenia — w 3 jednostkach jest to 40 meshy: wersje zniszczone (`dest*` w AuGrafZeppelin i WuEnterprise,
podpięte pod węzeł spoza pliku) i promień reflektora (`beam_LOD1` w GuSearchlight, bez rodzica).
**Etap 250 [kod]:** po wczytaniu CcRoom::LoadSceneCcf łączy pary (dziecko, rodzic) z listy 0x10059bb0 i woła
`CcSrtNode::SetParent` tylko, gdy oba klucze istnieją w pliku (0x10028779…0x100287cd, obiekty 0x1002900b…0x10029043) —
węzeł z rodzicem spoza pliku zostaje osobnym korzeniem. Jednostka powstaje z jednego planu (`MakeInstance` planu typu,
np. GroundUnit.type 0x10008577), więc takie korzenie nie są tworzone; nazwy `dest*` / `beam_LOD1` nie występują
w żadnym pliku wykonywalnym ani typie. Gra ich więc nie pokazuje — tak samo ccf2gltf, który je pomija. Promień reflektora
w grze to mesh `beam` (rodzic `cannon0`) — zob. GROUND_UNITS.md „Etap 250”.
Obroty korzeni mebli to wyłącznie obroty wokół osi pionowej (53/53 przypadków).

**Skala (hipoteza): 1 jednostka ≈ 0,21–0,27 m.** Wysokość krzesła 4,48 j., stołu 3,12 j., długość łóżka dziecięcego 7,5 j.
Wszystkie meble, pojazdy i samoloty są w tej samej skali domu. Spitfire (rozpiętość 0,61 j.) miałby ok. 15 cm,
czyli tyle co zestaw Airfix w skali 1:72 (15,6 cm).

**Materiały — kolor rozproszenia = `color2` (Etap 3).** W 2049 materiałach z teksturą `color2` jest biały
lub prawie biały (≥ 0,97). W 11 materiałach bez tekstury przyjmuje wartości takie jak czarny (karabiny AuJunker86)
czy 0,1 (lina AuBlimp). `color1` (0–0,25) to kolor otoczenia — potwierdzone w Etapie 131 (niżej).

**Błędy w danych oryginalnych (liczby dla wszystkich 215 obiektów):** 28 normalnych NaN (Stuka, meble, jednostki);
36 trójkątów zdegenerowanych (powtórzony indeks / zerowe pole; m.in. `armchair_kid`, HMS Belfast).

**Atlasy tekstur z alfą**: `spit_bodyri1` zawiera kadłub (alfa 255) i owiewkę kabiny (alfa 83–254).
Przezroczystość należy więc ustalać dla materiału, z tekseli pokrytych jego UV, a nie dla całej tekstury.

### Domy (`Graphics\Worlds\*\*.ccf`) — potwierdzone w Etapie 4

Geometria domu to zwykłe `CcMesh` (np. `allied_1`: 164 meshe, 3844 wielokąty), a do tego:

| Element | Pole | Znaczenie | Dowód |
|---|---|---|---|
| `CcRoom` (`0x1100`) | `name`, `room_pointer` | pokój (`kids_room`, `upper_hall`…); `room_pointer` = identyfikator | `CcObject.room` wskazuje te wartości |
| `static_bsp` (`0x1200`) | drzewo `cc_bsp_node` → `cc_bsp_node_poly` | BSP widocznej geometrii pokoju | — |
| `portal_bsp` (`0x1201`) | j.w. | BSP **portali widoczności** pokoju | każdy pokój wskazuje dokładnie swoje `portal_*` |
| `cc_bsp_node_poly` | `int_2` / `int_1` | **instancja (`CcObject`) / indeks wielokąta** w jej meshu | 4891/4891 wielokątów BSP `allied_1`: `int_2` = istniejąca instancja, `int_1` < liczba wielokątów meshu |
| `CcObject` (`0x4100`) | `world_maybe`, `mesh`, `room` | identyfikator instancji, blueprint meshu, **pokój** | — |
| `cc_poly_paint` (`0xF0C0`, w wielokącie) | `color_type` 1/3/4 + kolory | **wypalone oświetlenie** — kolor na narożnik (typ 3), płaski (1) | jasność 0–0,99 (mediana 0,41), 60% kolorów zabarwionych (światło lamp); render zgodny z klimatem gry |
| `cc_fog` (`0x1000`) | `fog_bool`, 2 floaty, kolor | mgła pokoju (w `allied_1` wyłączona, 1,0 / 200,0); Etap 250 [kod]: CcRoom::SetFog / GetFog (Cc 0x100114b0 / 0x10011470), ale ekran gtDirect3D ma trzy metody SetFog puste (tablica 0x1000510c, +0x1c…+0x24 = `ret 4`) i nie ustawia D3DRS_FOGENABLE — w Direct3D mgły nie widać | — |
| `CcLight` (`0x4300`) | nazwa (`0xF010`), wskaźnik, **pokój**, liczba, położenie (`0xF040`), liczba, obrót; `0x4310` / `0x4311` (bajt + to samo): natężenie `+0x148`, kolor `+0x13c`, promień wewnętrzny `+0x14c`, zasięg `+0x150`, opcjonalnie tekstura mapy `+0x138` (zapis Cc 0x100270a0…0x1002717a) | światła pokoi; wpisy z pokojem 0 to wzorce (`MakeBlueprint`), działają kopie w pokojach (`allied_1`: kids_room 1, upper_hall 2, entrance_hall 3); 406 świateł w poziomach, żadne z teksturą, najwięcej 6 w pokoju (Etap 132) | konwerter ich nie eksportuje — misja czyta z CCF (`mission_game._load_room_lights`) |

Portale mają postać par `portal_<przejście>` / `portal_<przejście>-invert` (po 2 trójkąty, materiał bez tekstury):
jedna strona należy do każdego z łączonych pokoi. W 29 domach jest 106 pokoi i 154 portale.
Zewnętrzne ściany domu mają zerowe wypalone oświetlenie (poza domem nie ma świateł).
Domy zawierają też tereny zewnętrzne: `frontyard`, `backyard`, `gablegarden`.

**Kolizje domu (Etap 37)** — potwierdzone kodem Cc.dll/AfEngine i spójnością danych `allied_1`:

| Element | Pole | Znaczenie | Dowód |
|---|---|---|---|
| `0x2152` w `CcMaterial` | pierwsza liczba | **rodzaj powierzchni** = `CcMaterial +0x5c` | zapis w Cc.dll 0x10026643 (`+0x5c`, `+0x60`, `+0x64`); w 285 plikach: 15 tylko przy teksturze `water` (39/39), 8 tylko przy `barrier` (6/6), 13 = `lawn01`, 21 = podłogi, 24 = ściany, 20 = sufity; modele obiektów nie mają chunka (0) |
| `0xF0B0` w `CcObject` | `bool_v` | obiekt należy do `static_bsp` pokoju (`CcObject +0x19a`) [kod: zapis +0x19a Cc 0x10028f81…0x10028f8f; to samo pole ustawia FreezeAll (EXE 0x429e9f)] | 57 obiektów (1,1) ma wielokąty w `static_bsp`, żaden inny |
| `0xF0B1` w `CcObject` | `bool_v` | obiekt kolizyjny (`+0x19b`; `CcObject::CreateDynamicBsp` 0x10015e80 buduje BSP tylko przy `+0x19b`) | 46 obiektów (0,1) ma własne BSP `0x4101`; 61 obiektów (x,0) — klamki, kontakty, ozdoby bramy — nie ma żadnego BSP. Etap 250 [kod]: `0x4101` (`cc_object__some_bsp`) = dynamiczne BSP obiektu `+0x15c` — zapis 0x10026f6d (gdy `+0x15c` ≠ 0), odczyt 0x10028e8c: gdy siatka obiektu (`+0x120`) ma już BSP `+0x13c`, obiekt bierze to BSP i pomija chunk, inaczej buduje je z podchunków 0xF0C0 |
| `cc_bsp_node_poly.coords[0..4]` | 5 wektorów | `n = e1×e2` (nieznormalizowana), `n/|n|`, `v0`, `e1`, `e2 − e1` = `CcBspPoly +0x8/+0x14/+0x20/+0x2c/+0x38` | 4883/4883 fragmentów `allied_1` leży w płaszczyźnie swojego trójkąta meshu (`v·R·skala + t`), normalne zgodne (cos > 0,999) |
| `CcObject.portal_type` / `portal_room` | — | −1 = zwykły obiekt, 0 = **portal** do `portal_room` (`CcObjPolygon::GetPortalType`) | 4 obiekty-portale `allied_1` (`allied_1`, `halls`) z pokojem docelowym |

`static_bsp` pokoju zawiera wyłącznie wielokąty obiektów tego pokoju (527/1972/2384 w `allied_1`), w tym fragmenty
obiektów-portali; `portal_bsp` — tylko portale (2/4/2). Eksport: `OaMission::world_collision` →
`godot/converted/collision/<świat>.json` (`godot/tools/export_world_collision.gd`, lokalnie). Etap 167: plik ma też
`portals` (portale CCF: pokój, pokój docelowy, rodzaj, położenie, oś z — z `OaMission::world_portals`) dla grafu pokoi
AI w trybie bez archiwum gry.

Pola chunka `0x2140` (Etap 131, zapis CcMaterial Cc 0x100265a7…0x100265c3) **[kod]**: `color1` → `CcMaterial +0x44`,
`color2` → `+0x50`, `float` → `+0x40`. Oświetlanie wierzchołków (Cc 0x10016800…): jasność =
clamp(1 − (1 − color1)·(1 − color2·L)), L — światło zebrane w wierzchołku (1 − Π(1 − kᵢ), CcLight::LitPoint) — czyli
`color1` to kolor otoczenia, `color2` skaluje światło. W 285 plikach CCF [pomiar, `work/pomiary/etap131/mat_colors.py`]:
color1 najczęściej 0,2 / 0,25 / 0,1 / 0,3 / 0 (samoloty 0,25, części 0 lub 1), color2 ≈ 1, float 1. Chunk `0x2150`:
bajt → `+0x3c`, bajt → `+0x0`, liczba → `+0x4` (0 albo 3; wartość 4 wybiera inną ścieżkę w kodzie oświetlania —
w danych nie występuje). Port: pokój malowania (`shaders/pr_vertex_light.gdshader`); misje — bez zmian.
Pola `0x2151`–`0x2153` (poza `0x2152` = rodzaj powierzchni) dalej nierozpoznane.
Etap 170 [kod + pomiar]: loader materiału (CcRoom::LoadSceneCcf, skok 0x10027582: typy 0x2110…0x2152) — `0x2151` → bajt
`+0x1` (bool), `0x2152` → `+0x5c`, liczby zmiennoprzecinkowe `+0x60`, `+0x64`; `0x2153` poza tablicą skoków — pomijany
przez grę. Domyślne wartości (ResetMembers 0x1000bf10): `+0x0`/`+0x1`/`+0x4`/`+0x3c`/`+0x5c` = 0, `+0x60` = `+0x64` = 0.5.
W światach gry (1266 materiałów z chunkami) `0x2151` zawsze 0, `+0x60`/`+0x64` zawsze 0.5 (wartości domyślne — bez
wpływu na obraz), `+0x4` = 0 (878) albo 3 (388); czytający `+0x4` nieustalony (OQ 7).
Etap 182 [kod]: **`+0x4` = tryb mieszania materiału**, `+0x0` = tryb cieniowania. gtDirect3D, wybór materiału
(0x10003890): D3DRS_ALPHABLENDENABLE (27) = (`+0x4` ≠ 0), SRCBLEND / DESTBLEND (19 / 20) z trybu (0x10004520 / 0x10004550:
1 INVDESTCOLOR / ONE, 2 ZERO / SRCCOLOR, 3 SRCALPHA / INVSRCALPHA); D3DRS_SHADEMODE (9) = 1 + (`+0x0` ≠ 0) (płaskie /
Gouraud). Sterownik ustawia tylko stany 7, 8, 9, 14, 19, 20, 22, 23, 26, 27, 47 — testu alfy (15) ani klucza koloru (41)
nie włącza nigdzie, więc **przy trybie 0 alfa tekstury nie wpływa na obraz** (powierzchnia nieprzezroczysta). Render
wielokąta (Cc 0x10017dbd…0x10017ddc i 0x1001d4aa…0x1001d4d6): gałąź z farbą ustawia alfę narożników na 1.0 i kopiuje
z farby RGB (CcPolyPaintTriF vtable `+0` = 0x10014180), a przy `+0x4` = 4 — RGBA (vtable `+4` = 0x100141d0); gałąź bez
farby bierze RGBA z materiału (`+0x44…+0x4c` color1, alfa `+0x40` = `float` chunka 0x2140). Alfa `float` < 1 występuje
tylko w 10 z 10 382 materiałów (bariery podwórek — ukryte i malowane, `particleobj` znajdźki działa cząsteczkowego,
0.647, tryb 3). Tryby w modelach i domach: 0 — 5838 materiałów, 3 — 2654 [pomiar `work/pomiary/etap182/tryb_alfa.py`].
Wniosek dla portu: ccf2gltf ≥ 0.7.2 nadaje MASK / BLEND tylko materiałom z trybem ≠ 0 (wcześniej każdemu z alfą tekstury —
1165 materiałów z trybem 0, np. `rockface01`, `wall_garden`, `doorknob_golden`, miało w porcie dziury / prześwity).

**Pokój węzłów domu (Etap 183) [kod + pomiar]:** wszystkie 2408 węzłów CcNull w sekcjach instancji 29 domów mają klucz
istniejącego pokoju (także `mailbox1`, `fire_livingroom`, `elevator_garage`, uznane w Etapie 119 za węzły świata); ccf2gltf
0.7.3 zapisuje go jako `extras.ccf_room`.

**CcNull w sekcji instancji (0x4200), Etap 170 [kod]:** pole `room` (klucz pokoju, po `world_maybe`) — CcRoom::LoadSceneCcf
(0x10028b98…0x10028bc8) szuka pokoju po kluczu, a bez trafienia dopina węzeł do świata; węzeł trafia na początek listy
pokoju / świata (CcNull::AttachToRoom 0x1000fed0). Biblioteka czyta teraz `room` i dane `0x4210` (`CcfNull::room`, `data`).

**Konwencja macierzy obrotu (Etap 170) [kod]:** CcSRT::InheritParentSRT (Cc 0x1002bfd0) liczy położenie dziecka jako
p·M (x' = M₀₀·x + M₁₀·y + M₂₀·z — wiersze macierzy to obrazy osi), czyli wektory wierszowe jak w ccf2gltf; obroty
niediagonalne (OQ 8a) są więc przenoszone zgodnie z kodem.

Animacje: cc-tools obsługuje `CcAnim` (`.cca`), ale w Airfix Dogfighter **nie ma plików `.cca`**.

## AfChunkContainer — `.object` `.level` `.world` `.brf` `.roster` `path.dat` ✅/🟡

Klasyczne chunki: `char[4] tag, u32 rozmiar (bez nagłówka), dane`. Plik = jeden chunk główny z dziećmi.
Stringi zakończone `\0`. Napisy `@NNNN` to odwołania do `<Język>.loc`.
Weryfikacja: 320/320 plików ma spójne rozmiary; cc-tools parsuje wszystkie.

| Plik | Chunk główny | Dzieci (przykłady) |
|---|---|---|
| `.object` | `OBJE` / `MODL` | `TYPE` (toy/furniture…), `CATG`, `NAME`, `NATY` (nacja), `TEXU` (katalog tekstur), `CCFF` (ścieżka modelu), `MESH`, `GRAV` (3 × f32: kierunek spadania w edytorze, układ obiektu — Etap 119), `HIDE` |
| `.world` | `HOUS` | `NAME`, `TEXU`, `CCFF` (geometria domu), `ROOM`, `FLRY` (piętra: 3 progi y, NfMission +0x528…+0x530, domyślnie −3 / 12.5 / 25.5 — filtr pięter radaru), `MMSK`/`MIMG` (mapa), `LLST`/`LDAT` (zarys pokoju na radarze: LLST = nazwa pokoju, LDAT = odcinki x, z, x, z — nieparzyste ×(−1) przy wczytaniu, Cc 0x1002e284…0x1002e38c; Etap 162 [kod]), `BCKD` (tło) |
| `.level` | `FHOU` | `HOUS`, `GCCS`, `OBJE`, `MODL`, `IAOB` — szczegóły w sekcji „Poziom `.level`” ✅ |
| `.brf` | `BRIF` | `NAME`, `TEXT`/`TXT2`, `OUTL`/`OUT2`, `PRIM`/`SCND` (cele), `SELA`, `AIRS` — sekcja „Teksty gry” ✅ |
| `.roster` | — | `NAME`, `PICT`, `MEDA` |
| `path.dat` | `PATH` | `PPOS` (6 float), `PDAT` (przyrosty int16) — sekcja „Nagranie ścieżki” ✅ |

Nierozpoznane w cc-tools: ~~`GRAV`~~ (Etap 119: kierunek spadania w edytorze domu, HOUSE_EDITOR.md) (`PDAT` — Etap 97, niżej).

### Nagranie ścieżki `path.dat` — Etap 97 ✅ **[kod + pomiar]**

AfEngine `AfPathRecord` (`Save` 0x10039cf0, `Record` 0x10039dc0), nagrywanie `NfMission::PathRecord` 0x10031730
(`AfPathRecord(0.1)`), zapis `PathStopRecord` 0x10031830 do `game\missions\path.dat`. Polecenia konsoli
`path_record`, `path_stop_record`, `path_playback`, `path_stop_playback` (AfEngine 0x100445b9…).

- `PPOS` (24 B): pozycja początkowa x, y, z i obrót `CcAxisRot` x, y, z (float).
- `PDAT`: wpisy po 12 B = 6 × int16 — przyrost pozycji · 32768 (0x1007dfb4) i obrotu · 65536 (0x1007dfb0),
  jeden wpis na 0.1 s czasu gry (kilka wpisów w jednej długiej klatce: pierwszy z całym przyrostem, reszta zerowa).
  Przyrost liczony od dokładnej poprzedniej pozycji, więc błąd zaokrągleń się sumuje (±1/65536 j. na krok).
- `Save` zapisuje **pojemność** bufora (+0x24, rośnie o zapis + 16 B), nie liczbę użytych bajtów — ogon może
  zawierać niezainicjowane bajty.
- Plik w archiwum (`Game\Missions\path.dat`, 833 wpisy = 83.3 s) dekoduje się jako gładki lot (krok ≤ 0.44 j.);
  żaden skrypt misji go nie czyta — to trasa kosiarki IaLawnmower (Interactive.type 0x100031b0, Etap 270). Dekoder: `tools/pathdat.py [--n wpisów] [--json]`. `MODL` i `IAOB` opisane poniżej (Etap 5).

### Poziom `.level` — potwierdzone w Etapie 5

Parser: `libs/oaformats/.../level.hpp` (`level_parse`, `level_rotation`). Wszystkie 31 plików (20 misji
`Game\Missions\Levels`, 11 zapisów edytora `User\Save\Levels`) parsują się bez nadmiarowych bajtów i bez nieznanych chunków.

| Chunk | Zawartość |
|---|---|
| `HOUS` | ścieżka `.world` (dom) |
| `GCCS` | i32 — suma kontrolna dla gry sieciowej; algorytm z kodu zapisu (Etap 79, `docs/HOUSE_EDITOR.md`), pliki z gry różnią się stałą resztą 🟡 |
| `OBJE` | 6 × f32: pozycja x, y, z, kąty a1, a2, a3 (radiany); string pokoju; ścieżka `.object` |
| `MODL` | jak `OBJE` + nazwa logiczna (np. `model12`, `tiger3`, `plrbase1`, `convoypath2`) + i32 drużyna + string eskadra + i32 AI + string znajdźka + i32 pobyt w pokoju + i32 agresja ✅ (Etap 79) |
| `IAOB` | klasa zachowania (`IaLightswitch` 85, `IaDoor` 63, `IaBlind` 13, `IaWindow` 10, `IaHatch` 1), nazwa meshu domu, i32: drzwi 8 (otwarte, zamknięte, 6 kluczy), klapa 8, okno 2, światło 1, roleta 2 ✅ (Etap 79) |

Razem: 3620 obiektów (1176 `MODL`), 98 przypisań do pokoi, 172 obiekty interaktywne.

Etap 79: zapis edytora (0x42a1b0) — `HOUS`, `GCCS`, obiekty w kolejności listy (dopisywanie na początek), `IAOB`;
skrypt `.afs` obok (0x42edd0) — generator w `godot/scripts/house_level.gd` odtwarza 11 plików z gry bajt w bajt.
Świat `.world` (kontener `HOUS`): `MMSK` = ścieżka maski piętra (`.msk`, 320×256 bajtów, bajt = id pokoju) i po nim
dwa `MIMG` (obrazy mapy `_1` / `_2`), do 5 pięter; `ROOM` = char id, nazwa, napis `@NNNN`, char piętro
(`docs/HOUSE_EDITOR.md`).

**Układ:** pozycje są w układzie gry (lewoskrętnym) — tym samym co CCF domu. W Godot/glTF: `p' = (x, y, −z)`,
`A' = S·Mᵀ·S`, `S = diag(1, 1, −1)` (jak w `ccf2gltf`).

**Punkt zaczepienia** = korzeń z pola `MESH` w `.object` (nie węzeł nad nim). 88% z 295 stojących mebli ma
spód w odległości < 0,05 j. od podłogi (mediana 0,007); odstające to przedmioty ścienne i piwnica (y = −13).

**Obrót** — wektory wierszowe, `świat = v · M + p`, `M = Rz(−a3) · Rx(−a1) · Ry(a2)` (kolejność jak
`D3DXMatrixRotationYawPitchRoll`, czyli roll → pitch → yaw; znaki pitch i roll zanegowane względem D3DX):
- **yaw (a2)**, znak `+` — meble z yaw 0 / π / ±π/2 stoją tyłem do ścian +z / −z / ±x (pokój dziecięcy `allied1`, render);
- **kolejność** — z 12 kombinacji (6 kolejności × znak) tylko Z·X·Y kładzie przewrócone meble (`axis7`, `Tunnel_Of_Love`) na podłodze;
- **pitch (a1)**, znak `−` — przewrócone meble `axis7`: spód 13,01–13,08 przy podłodze 13 (dla `+`: 12,73–12,93);
  obrazy oparte o ścianę (`allied6`, `axis8`) opierają się górą o ścianę, a nie leżą twarzą do podłogi;
- **roll (a3)**, znak `−` — ~~słabe dowody: jedyny rozstrzygający przypadek (łóżko na boku w `allied8`) daje 13,08 zamiast 12,77 (zagłębienie)~~ ✅ Etap 249.

**Etap 249 [kod] — wzór potwierdzony w całości:** NfMission czyta OBJE / MODL (AfEngine 0x1002e43a…0x1002e487: 6 × f32),
ustawia położenie węzła (+0x94…+0x9c), woła `CcSrtNode::SetAxisRotation` (Cc 0x1000e910: tryb +0x90 = 1, kąty 0),
`CcAxisRot::Set(a1, a2, a3)` na +0xd0 (Cc 0x1002baf0: +0xd0 = a1, +0xd4 = a2, +0xd8 = a3) i `NotifyChange`
(0x1002e605…0x1002e65a). Macierz (Cc 0x1000eae1, tryb +0xdc = 0 — konstruktor zeruje, nic nie zmienia): od jednostkowej
obroty Z(+0xd8), X(+0xd0), Y(+0xd4) mnożone z prawej (wektory wierszowe); RotZ 0x10002390 i RotX 0x10002290 liczą
x' = c·x + s·y (y' = c·y − s·x) — to D3D Rz(−a), Rx(−a); RotY 0x10002310 — D3D Ry(+a). Stąd M = Rz(−a3)·Rx(−a1)·Ry(a2),
dokładnie jak `oa::formats::level_rotation` (libs/oaformats/src/level.cpp) i `OaMission.game_basis`; port bez zmian.

## AFS — skrypty misji ✅ (tekst)

Komunikaty: `Message( id, "tekst EN", czas )` — id z `<Język>.loc`; 428 aktywnych wywołań, wszystkie z id (wersje bez id
są tylko w zakomentowanych blokach). Postać w tekście: `Kto: -kwestia`. Parser: `afs_messages.hpp` (pomija komentarze
i napisy). Szczegóły i wykorzystanie do dubbingu: `docs/DUBBING.md`.

Plain-text, składnia C-podobna: `#include`, `object X { inherit LevelData; … }`, typy `trigger`, `int`,
zdarzenia `event SetupServer { … }`, wywołania funkcji silnika (`TriggerPickedup`, `SetTeam`,
`GetActorByName`, `Console`…). Każda misja = `XxxMissionN.afs` + `XxxMissionN_setup.afs`;
dodatkowo `Multiplayer.afs` i zapisane poziomy edytora w `User/Save/Levels/*.afs`.
Lista funkcji wbudowanych i semantyka zdarzeń — w `AfEngine.dll` (❓, do ustalenia).

## Oświetlenie obiektów (Etap 132) **[kod]**

- `CcObject::AddAffectingLights` (Cc 0x10021150), wołane dla listy świateł pokoju obiektu (`+0x30`) i pokoju `+0x2c`
  (0x10020eb8…0x10020ee8): światło trafia do obiektu, gdy włączone (`+0x155`, domyślnie 1), natężenie > 0, zasięg +
  promień obiektu sięga obiektu; z flagą `+0x154` (domyślnie 0) pomija obiekty statyczne (`+0x19a`). Światła z teksturą
  mapy → lista `+0x12c` (rzutowanie, PaintObject), bez → `+0x128` (oświetlanie wierzchołków).
- Wierzchołek: clamp(1 − (1 − color1)·(1 − color2·L)), L = 1 − Π(1 − kᵢ·kolorᵢ), kᵢ z `CcLight::LitPoint` — szczegóły
  w `docs/PAINTROOM.md` („Etap 131”). Pomiar: `work/pomiary/etap132/lights.py`, `rooms_lights.py`.
- **Etap 137** [kod]: `+0x154` światła = chunk 0xF0B0 w CcLight (CcRoom::LoadSceneCcf 0x10027fde / 0x10028b42) — światło
  „statyczne”: tylko takie maluje przy VertexPaint (PaintRoom wymaga `+0x154` i `+0x155`) i takie nie trafia na bieżąco
  do obiektów statycznych. Wszystkie 203 światła 29 poziomów mają 0xF0B0 = 1 [pomiar `work/pomiary/etap136/lights_dump.cpp`],
  więc obiekty statyczne (pomalowane) gra rysuje samą farbą, a obiekty niestatyczne w pokojach — klamki, przełączniki,
  drzwi / rolety pod węzłami z danymi (po `CcRoom::Freeze`) — oświetla w każdej klatce wszystkimi światłami pokoju.
- **Etap 138** [kod]: gtDirect3D mnoży teksturę przez kolor wierzchołka 1× — `SetTextureStageState(0, COLOROP, MODULATE=4)`
  przy teksturze (0x100042bc…0x100042da), `COLOROP = DISABLE=1` bez tekstury (0x10003ba6…0x10003bb9, sam kolor
  wierzchołka). ~~Korekcji gamma w D3D brak~~ — błąd Etapu 138, poprawiony w Etapie 139 (niżej). Port: importer
  glTF Godota włączał `vertex_color_use_as_albedo` tylko w części materiałów unlit z COLOR_0 (allied_1: 49 ze 140) —
  `OaPrelit.fix` (godot/scripts/prelit.gd) włącza flagę we wszystkich takich materiałach domu przy wczytaniu.
- **Etap 139 — gamma i przestrzeń barw** [kod + pomiar]: zmienna `screen_gamma` (0…100, domyślnie 50) → AfEngine
  0x1002afd2…0x1002aff8: g = 0.5 + 0.015·v (stałe 0x1007df0c = 0.015, 0x1007d1f8 = 0.5) → wirtualna +0x28 ekranu.
  W Cc.dll to pusta `GtScreen::SetGamma` (0x10006b10), ale ekran gtDirect3D ma własną tablicę metod (0x1000510c):
  +0x28 = 0x10003d70 — rampa `IDirectDrawGammaControl::SetGammaRamp` (+0x10), wpis i = min(0xffff, ftol(i·256·g))
  dla R, G, B: liniowe mnożenie jasności ekranu przez g z obcięciem (domyślnie ×1.25); +0x30 = 0x10003d60 zwraca g.
  Pomiar na zrzucie z gry w Wine (AlliedMission1, start, `work/test_mcp/zrzuty/po_akcji_20261121_163942.png`):
  ściany = tekstura × kolor narożnika × 1.25 (stosunek 1.09–1.34 do koloru z pliku), więc zrzut zawiera rampę.
  Port miał dwa błędy: kolory narożników zapisane w glTF jako liniowe były wyświetlane bez przeliczenia (renderer
  gl_compatibility Godota 4.7.2 nie konwertuje sRGB: tekstura `source_color`, ALBEDO i COLOR idą na ekran wprost —
  `work/pomiary/etap139/godot_kolory.gd`), co dawało lin(c), oraz brak rampy. Po poprawce (ccf2gltf 0.6.4: COLOR_0 =
  wartości silnika; shadery bez to_lin / to_srgb; `OaDisplay.apply_gamma`) ściany, drzwi i listwy pokoju dziecka różnią
  się od zrzutu z gry o −3…+12 % (wcześniej 2–3× za ciemne) [pomiar `work/pomiary/etap139/wine_vs_139.png`].
- **Etap 140 — instancje** [kod]: obiekty z INS3 i meble poziomu powstają przy „Creating instances…” (NfMission::LoadLevel
  0x1002e875), już po „Painting rooms…” (0x1002e842) — nie są malowane. Chunk 0xF0B0 w CcObject → `+0x19a`
  (CcRoom::LoadSceneCcf 0x10028e55…0x10028f8f: `setne`), kopiowany przy klonowaniu (0x1000e893); statycznych
  obiektów AddAffectingLights nie oświetla światłami z `+0x154` (0x10021165…0x10021177), czyli żadnymi światłami
  poziomów — rysują się kolorem bazowym (color1, farby nie mają). Statyczne są np. meble `static/` (235 z 341 siatek),
  przedmioty Ia* (442 z 452), części jednostek (91 z 502) [pomiar ccf2gltf 0.6.4 `extras.ccf_static`]. Port: shader
  `obj_vertex_light` dla wszystkich aktorów, obiektów poziomu spoza domu i znajdziek; statyczne i materiały z
  `+0x3c` = 0 bez świateł (meta `oa_nolight`).
- **Etap 141 — normalne przy oświetlaniu na bieżąco** [kod]: `+0x3c` = 1 — normalne wierzchołków obrócone macierzą
  obiektu i przemnożone przez skalę `+0x44·+0x48`, bez normalizacji (0x10017f1f…0x10017f81); `+0x3c` = 2 — normalna
  ściany z trzech wierzchołków wielokąta, N = (v2 − v0) × (v1 − v0), znormalizowana, odwracana przy `+0x91c`
  kamery (0x10019061…0x10019179). Port do Etapu 140 używał normalnych wierzchołków także dla trybu 2 — wygładzone
  normalne krzywizn (np. czoło hangaru `ally_base`) patrzyły w górę ku światłu i ściany były za jasne. ccf2gltf 0.6.5
  zapisuje dla trybu 2 normalne ścian (shader bez zmian).
- Render wielokąta (Cc 0x10017d63…0x10018c98): podstawa = farba wielokąta (`+0x18`, wirtualna `+0`/`+4`), gdy istnieje
  i nie jest to obiekt statyczny w ciemnym pokoju (`CcRoom +0x4c`), inaczej color1 materiału (`+0x40`…`+0x4c`);
  materiał `+0x0` = 0 → ścieżka płaska (0x10019779), `+0x3c` = 0 → bez światła (0x10019972); potem wynik =
  clamp(1 − (1 − podstawa)·(1 − color2·L)), L = 1 − Π(1 − kᵢ·kolorᵢ·natężenieᵢ) ze świateł listy `+0x128` obiektu.
  Obiekty niestatyczne domu nie mają w pliku farby (0 trójkątów z farbą w `allied_1`, `axis_5`, `df_1`), więc ich
  podstawą jest color1 — jak dla samolotów (R53). ccf2gltf 0.6.3 znaczy je `extras.ccf_runtime_lit`, materiały —
  `ccf_paint_mode` / `ccf_paint_corners`; port oświetla je shaderem `obj_vertex_light` (wariant `OA_VCBASE` — podstawa
  z koloru wierzchołka — dla obiektów z farbą, w obecnych danych nieużywany).

## Kolory narożników przeliczane przy wczytaniu (Etap 133, odtworzone w Etapie 134) **[kod]**

- `NfMission::LoadLevel` (AfEngine 0x1002e7f6…0x1002e842): gdy `NfMission +0x44c` jest 0, po „Building…” woła
  `CcWorld::FreezeAll`, potem przy „Painting rooms…” `CcWorld::VertexPaint(true)`. Bajt `+0x44c` (zwracany przez
  wirtualną `AllowConnections`) zapisuje tylko konstruktor NfMission (0x1002a71c, 0) i kopiujące; żaden moduł gry nie
  ustawia go na 1 [kod, przeszukanie zapisów bajtu w AfEngine, Df, EXE, Ac, Gu, Wu, In, Pk] — przeliczanie zachodzi
  przy każdym wczytaniu poziomu, także na mapach dogfight [kod — wynika z przeszukania wyżej, obejmującego Dogfight.mode].
- `CcWorld::VertexPaint(bool cienie)` (Cc 0x10011bb0): gdy świat ma własne światła (`+0x30`) — `ClearPaint` obiektów
  świata; dla każdego światła świata `PaintRoom(świat)`; potem dla każdego pokoju (`+0x78`, następny `+0x24`): każde
  światło świata i każde światło pokoju (`+0x30`, następne `+0x110`) → `PaintRoom(pokój, cienie, 0)`. `ClearPaint`
  obiektów pokoju tylko wtedy, gdy pokój ma własne światła. W danych gry świat nie ma świateł, każdy pokój ma
  (poza jednym pokojem `df_6`) [pomiar].
- `CcLight::ClearPaint` (0x10007b80): obiekty z `+0x19a`, wielokąty materiału z `+0x3c` ≠ 0 — zwalnia farbę (`+0x18`).
- `CcLight::PaintRoom(pokój, cienie, przez_portal)` (0x10007950): wymaga `+0x154` i `+0x155`; ustawia położenie
  światła w świecie (`+0x4c` = kopia `+0x84`), obcina natężenie `+0x148` do 1, liczy `+0x118` = 1/(zasięg − wewn.);
  `PaintObject` dla obiektów list `+0x4` i `+0xc` pokoju; dla każdego portalu z listy `+0xc`, gdy pokój = pokój
  światła i `przez_portal` = 0 → `PaintRoom(portal +0x13c, cienie, 1)`. Dwa portale do tego samego pokoju = dwa
  malowania tym samym światłem (potwierdzone na `df_8`) [kod + pomiar].
- `CcLight::PaintObject(obiekt, cienie, przez_portal)` (0x10007cb0): tylko obiekty z `+0x19a`; wierzchołki do świata
  (v.x·wiersz0 + v.y·wiersz1 + v.z·wiersz2 + położenie); dla każdego wielokąta z materiałem `+0x3c` ≠ 0:
  - normalna ściany N = (v2 − v0) × (v1 − v0), znormalizowana (0x10007e9e);
  - podstawa: istniejąca farba (wirtualna `+4`) albo `color1` materiału (`+0x44`), alfa `+0x40`;
  - `+0x0` materiału = 0 (drugi bajt chunka 0x2150): jeden kolor — LitPoint w środku trójkąta (×0.33333334) z N,
    bez cieni → `CcPolyPaintFlat` (0x100092bf, 0x10013a20);
  - `+0x0` ≠ 0: trzy narożniki; `+0x3c` = 1 — normalne wierzchołków (obrót obiektu × skala `+0x7c·+0x80`, bez
    normalizacji), `+0x3c` = 2 — N, inna wartość — bez światła; przy `cienie`: narożnik w zasięgu, gdy
    `przez_portal` = 0 a pokój obiektu ≠ pokój światła — `GetPortalBspCollision` musi dojść do pokoju obiektu; potem
    `PhLine::GetBspCollision` od światła do narożnika — trafienie zasłania, chyba że |(1 − t)·d|² < 0.01 (trafienie
    w odległości < 0.1 od narożnika, 0x100081f5) → `CcPolyPaintTriF` (0x10014110);
  - kolor = 1 − (1 − podstawa)·(1 − color2·(1 − acc)), obcięty do [0, 1] (0x10008d0f…0x1000927e), gdzie acc = 1 dla
    każdego narożnika, a LitPoint mnoży acc przez (1 − k·kolor światła).
- `CcLight::LitPoint` (0x10007760): d = położenie − punkt; d·N < 0 (także NaN) — nic; |d|² ≥ zasięg² — nic;
  k = d·N/|d|; gdy zasięg ≠ FLT_MAX i |d| > wewn.: k ·= (zasięg − |d|)·`+0x118`; k ·= natężenie.
- `PhLine` (0x10038bb0: `+0x34` = `+0x35` = `+0x36` = 1, `+0x37` = 0; PaintObject ustawia `+0x34` = !przez_portal,
  `+0x37` = przez_portal, `+0x130` = pokój światła): `+0x36` — statyczne BSP pokoju (`+0x40`), `+0x35` — BSP obiektów
  dynamicznych pokoju (`+0x198`, `+0x15c`). Wielokąt BSP liczy się, gdy kierunek·normalna (`CcBspPoly +0x14`) ≥ 0
  (0x1003938d…0x10039398: `je` przy C0 = 0 prowadzi do zwykłej ścieżki 0x1003941e); przy < 0 — tylko z `+0x37`,
  z odwróconym kierunkiem (fchs); trafienie bez filtra materiału (0x1003974a), także `AddToBspList` (0x10022f50)
  nie filtruje materiałów. Normalna wielokąta BSP jest przeciwna do N tego samego wielokąta meshu (4883/4883
  `allied_1`, 4596/4596 `axis_5`) [pomiar] — zasłaniają więc ściany trafione od strony oświetlanej, a od tyłu promień
  przechodzi (np. słońce podwórka przez niewidzialną barierę od zewnątrz). Etapy 134–135 miały tę regułę odwrotnie
  (bariery zasłaniały ~70 % narożników podwórek) — poprawione w Etapie 136 [pomiar `work/pomiary/etap136/shadow_diag.cpp`].
- **Zamrażanie przed malowaniem (Etap 135)** [kod]: `CcWorld::FreezeAll` (0x10011cf0) → `CcRoom::Freeze`
  (0x100218e0) dla każdego obiektu listy `+0x4` pokoju z dynamicznym BSP (`+0x198`): gdy ani on, ani żaden przodek
  (`+0x4`) nie jest CcNull (`IsNull`, vtable `+0x44` — CcObject 0x100070d0 → 0, CcNull 0x1000db20 → 1) z danymi
  węzła (`+0x15c` rozmiar, `+0x160` dane; chunk 0x4210 `cc_null_2__data`, loader 0x1002812a), obiekt wypada z listy
  dynamicznej (`+0x0`, następny `+0x114`), traci BSP (`+0x15c`), `+0x198` = 0 i **`+0x19a` = 1**; potem
  0x10021720 buduje statyczne BSP pokoju od nowa z obiektów `+0x19a` i `+0x19b` (`AddToBspList`, `CreateBspTree`).
  Zamrożony obiekt jest więc malowany i zasłania jak statyczny. Obiekty pod węzłem z danymi (przełączniki, drzwi
  i rolety z danymi węzła) zostają dynamiczne: nie są malowane, ale zasłaniają przez PhLine `+0x35`. W danych: 5–69
  obiektów z dynamicznym BSP na poziom, z tego 2–38 zamrożonych [pomiar `work/pomiary/etap134/dyn_bsp.cpp`]; ich
  kolory w pliku też odpowiadają algorytmowi bez cieni. Dynamiczne BSP z chunka 0x4101 włączone
  (`+0x198` = 1) [pomiar: inaczej zamrożone obiekty nie byłyby malowane, a ich kolory w pliku są malowaniem]; wielokąty zasłaniające tych obiektów biorę z trójkątów meshu z normalną (v1 − v0) ×
  (v2 − v0), jak w statycznym BSP.
- `+0x3c` materiału = pierwszy bajt chunka 0x2150 (`cc_material__a_char_a_bool_and_an_int.char_v`), `+0x0` = drugi
  (`bool_char`); w bibliotece `CcfMaterial::paint_mode` / `paint_corners` (Etap 134). Światła CcLight (0x4300 w sekcji
  instancji) — `CcfScene::lights`.
- `CcRoom::IsDark` / `SetDarkness` (`+0x4c`) — nikt ich nie wywołuje ani nie importuje.
- **Kolory zapisane w CCF = ten sam algorytm bez cieni** [pomiar `work/pomiary/etap134/vpaint_lib.cpp`,
  `oa::formats::ccf_vertex_paint(scena, false)`]: 20 misji i 9 map dogfight — 99.91–100 % narożników różni się
  o < 0.01; wyjątki to 2–4 trójkąty na poziom (zdegenerowane: gra liczy dla nich color1, plik ma inny kolor).
  Pomiar z Etapu 133 (0.24) używał błędnego wzoru (jedna suma świateł, bez trybów, bez świateł przez portale).
- Z cieniami (`ccf_vertex_paint(scena, true)`, stan Etapu 136): zasłoniętych jest 19–65 % narożników w zasięgu świateł
  (liczone także narożniki odwrócone od światła, którym światło i tak nic nie daje), średnio ciemniej o 0.03–0.16
  (najwięcej `axis_5`, `axis_9`, `allied_7`) [pomiar; uproszczenie: wszystkie wielokąty statycznego BSP pokoju światła
  i obiektów z dynamicznym BSP zamiast przejścia drzewa, bez przejść promienia przez portale]. ccf2gltf zapisuje domy
  z tymi kolorami (`--no-vertex-paint` — kolory z pliku): 0.6.0 (Etap 134), 0.6.1 (Etap 135: zamrażanie), 0.6.2
  (Etap 136: poprawiona reguła jednostronności).

## Etap 173 — bajt widoczności CcObject [kod]

`cc_object.some_bool` (u1 po `some_address`, przed `portal_type`) = CcObject +0x199 „widoczny”: loader Cc 0x10028dc3…0x10028dcd,
zapis 0x10026e8a…0x10026ea0 (kolejno +0x4, +0x199, +0x140, +0x13c), Hide/Unhide 0x100151e0 / 0x10015220. Biblioteka:
`CcfInstance::visible`.

## Etap 174 — portal_type / portal_room w CcObject [kod]

Z kolejności zapisu 0x10026e8a…0x10026ea0: `portal_type` → CcObject +0x140, `portal_room` → +0x13c. RenderRoom
(0x1001d9ce) pomija w pętli obiektów pokoju obiekt z `portal_type` = 0 i `portal_room` = bieżący pokój. Zakres
odległości obiektu: CcMesh +0x148 (bajt), +0x14c, +0x150 → CcObject +0x161, +0x164, +0x168 (0x100156bb…0x100156da;
domyślnie 0 / FLT_MIN / FLT_MAX, 0x10014cfa…). Kolejność obiektów w pliku → `extras.ccf_order` (ccf2gltf 0.6.8).


## Etap 177 — normalne wierzchołków i farba wielokąta w pamięci [kod]

- Siatki bez normalnych w pliku (meble `static/`: `missing_normals_computed` w raporcie ccf2gltf) dostają normalne
  z `CcMesh::RecalcVertexNormals` (Cc 0x10012e90): suma normowanych normalnych ścian, potem normowanie — wektory
  jednostkowe.
- CcPolyPaintTriF (0x10014110): vtable, trzy kolory float4 (r, g, b, a) w +0x4 / +0x14 / +0x24; wskaźnik w wielokącie
  siatki +0x18.

## Etap 178 — CcMesh w pamięci [pomiar]

`+0x114` liczba wierzchołków (×2: +0x118), `+0x11c` promień, `+0x120` liczba wielokątów, `+0x12c` tablica wielokątów,
`+0x130` tablica wskaźników wierzchołków (wierzchołek 0x30 B: położenie lokalne f32×3, `+0xc` wskaźnik, `+0x10`
normalna). Wielokąt 0x30 B: `+0x0` następny, `+0x8/+0xc/+0x10` indeksy, `+0x14` materiał, `+0x18` farba.
