# Okna i gadżety AfEngine — Etap 78

Pierwsza wersja: Etap 78 (2026-11-26); uzupełniany do Etapu 258 (sekcje „Etap N”). Prototyp: funkcje `OaUi.af_*` w `godot/scripts/ui_assets.gd`; używają ich okno
„Ustawienia gracza” (`gui_player_settings.gd`) i okno statusu pojedynku (`dogfight.gd`). Obrazy:
`Graphics\Frontend\Window\*.gti`, czcionki `Graphics\Fonts\aeroplane` (podpisy) i `typewriter` (gadżety).
Współrzędne w 640×480. Kolory CcColorInt 0xAARRGGBB.

Oznaczenia: **[kod]**, **[wniosek]** (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]**.

## AfWindow::RenderWindow (AfEngine 0x10074230) **[kod]**

Pola okna: +0x40/+0x44 położenie względem obszaru rodzica, +0x48/+0x4c położenie bezwzględne, +0x60/+0x64 obszar
(w, h), +0x50/+0x54 rozmiar z ramką, +0x58/+0x5c początek obszaru dla dzieci, +0x68 podpis, +0x70 tło
(domyślnie 0xef000010, konstruktor 0x10073b60), +0x8 styl. Dzieci rysowane po rodzicu w (+0x58 + rel, +0x5c + rel).

| Styl | Rozmiar | Tło (Fill, GT_ALPHA 3) | Ramka | Obszar |
|---|---|---|---|---|
| 0 | (w, h) | (X, Y, w, h), gdy kolor ≠ 0 | — | (X, Y) |
| 1 | (w + 24, h + 47) | (X + 10, Y + 28, W − 20, H − 41) | `frame_*` | (X + 12, Y + 32) |
| 2 | (w + 10, h + 10) | (X + 3, Y + 3, W − 6, H − 6) | `window_*` | (X + 5, Y + 5) |

Ramka (styl 1 i 2): Blit(topleft, X, Y); BlitStretch(top, X + cw, Y, W − 2cw, ch); Blit(topright, X + W − cw, Y);
BlitStretch(left, X, Y + ch, lw, H − 2ch); BlitStretch(right, X + W − lw, …); Blit(lowleft, X, Y + H − ch);
BlitStretch(low, X + cw, Y + H − lowh, W − 2cw, lowh); Blit(lowright, X + W − cw, Y + H − ch), gdzie cw, ch —
wymiary topleft, lw — szerokość left, lowh — wysokość low. GtScreen (Cc.dll, vtable 0x1004a240): +0x54 Blit(tex, x, y),
+0x64 BlitStretch(tex, x, y, w, h), +0x74 Fill(kolor, x, y, w, h, alpha) — (x, y, w, h) sprawdzone w Fill
0x10045580 (x + w). Podpis stylu 1: czcionka aeroplane, (X + lw, Y + 10), 0xffffffff aktywne / 0x7fffffff.
Suwaki listy (+0x78 pionowy, +0x74 poziomy) ustawiane w RenderWindow: pionowy w (w + 2, −5), wysokość h + 8,
rozmiar okna + szerokość suwaka + 2.

NfMain::ForceActiveWindow (0x10047520) dla okna bez pliku `Game\Layout\<nazwa>.txt` (AfWindow::LoadLayout
0x10075120) rysuje je raz i ustawia na środku: ((ekran − W)/2, (ekran − H)/2).

## Gadżety **[kod]**

- GadFolderGroup (0x1006f750, Render 0x1006f800): styl 0 w (0, 0), rozmiar rodzica; `flap_end_left`, przyciski od
  lewej (lista z dopisywaniem na początek — odwrotnie do tworzenia), `flap_end_right`.
- GadFolderButton (0x1006f9c0, Render 0x1006fa10): szerokość = lewa + napis + prawa, wysokość środka (16);
  aktywny `flap_left/middle/right` i napis 0xffffffff, nieaktywny `flap_disabled_*` i 0x9fffffff; napis typewriter
  w (x + lewa, y + 3). Zakładka (GadFolder 0x1006f8d0) w (0, wysokość przycisku), rozmiar rodzica − ta wysokość.
- GadTextButton (0x1006c130, Render 0x1006c2d0): `button_*` / `button_pushed_*` (16 + środek + 16, wysokość 32);
  GadText typewriter wyśrodkowany, y = 11, wciśnięty +1 (stała 0x1007cdf4); kolor 0xffffffff / 0xffafafaf
  (okno nieaktywne). SetWidth (vtable +0x40) zmienia szerokość i wyśrodkowanie.
- GadText (0x10072c90, SetText 0x10072f20, Render 0x10072e70): domyślnie typewriter, 0xffffffff; szerokość z
  napisu, wysokość „Mj”.
- GadListbox (0x10070d20): AfWindow ze stylem z argumentu, tło 0x7f101010; GadFileListbox (0x1006eb40) — styl 2.
  CalculateList (0x10070e20): wpisy pod sobą od pierwszego widocznego, widoczny, gdy dolna krawędź ≤ h; szerokość
  wpisu = szerokość listy. Attach (0x10071320): dopisanie na początek (bez flag sortowania). Zaznaczenie
  (GadListboxEntry::Render 0x10070a70): `listbox_bar`, końce 5 px, kolor 0xffffffff / 0xff9f9f9f.
  ListFiles (0x1006ebf0): wpis = nazwa pliku bez rozszerzenia albo tekst bloku (np. `NAME`) z pliku.
- GadVertiDragbar (0x1006dd90, Render 0x1006e000): `scroll_up`, `scroll_down`, `scrollbar_vert`,
  `scrollbarmarker_2`; położenie znacznika — z kodu (→ Etap 110, OQ 49).
- GadScene (0x10071930): AfWindow styl 2, własny CcWorld/CcRoom/CcCamera; Render — SetWindow/SetCentre na obszarze,
  SetClippingDist(0.02, 2000), ClearZ, bez SetFov (Cc: 90° poziomo).

## Gadżety — Etap 86 **[kod]**

- GadTextButton bez SetWidth: szerokość = `button_left` + napis + `button_right`, napis w (szer. lewej, 11)
  (0x1006c1af…0x1006c273).
- GadCheckbox (0x1006c570): obraz `checkbox_check` / `checkbox_uncheck`, napis w (szer. obrazu,
  (wys. obrazu − wys. napisu)/2) — `OaUi.af_checkbox`.
- GadImageListbox (0x10070200): GadListbox styl 2; przy +0x8d = 0 wpisy obok siebie (CalculateList 0x10070e20:
  x += szer. wpisu, widoczny, gdy prawa krawędź ≤ w; wysokość listy rośnie do wysokości wpisu). GadImage jako wpis
  (+0x7d) — najpierw pasek zaznaczenia GadListboxEntry; +0x99 — obraz wyśrodkowany, +0x98 — rozmiar z obrazu
  (Render 0x100706a0, SetImage 0x10070770) — `OaUi.af_hlist`, `OaUi.af_image`.
- GadHorizDragbar (Render 0x1006d950): `scroll_left`, `scroll_right`, `scrollbar_horiz`, `scrollbarmarker`; w liście
  w (−5, h + 2), szer. w + 8, ramka okna wyższa o wysokość suwaka + 2 (RenderWindow 0x10074467…0x100744f0).
- GadTextbox (0x10073750): GadListbox styl 2 z wierszami GadText; dzielenie tekstu — AppendText 0x100737e0 [kod,
  Etap 117]: wiersze po „\n” (z końca zdejmowane „\n” / „\r”, pusty wiersz → „ ”); przy zawijaniu (+0x98) wiersz
  szerszy od listy (+0x60, GtFont::GetStringWidth) łamany zachłannie po spacjach (strchr): poprzednia spacja zamieniana
  na „\n”, gdy początek wiersza do bieżącej spacji przekracza szerokość; potem rekurencja. Spacje (także podwójne)
  zostają, słowo dłuższe od listy nie jest dzielone. Bez zawijania szerokość listy rośnie do najszerszego wiersza
  (0x10073a6d) — w porcie wiersz obcięty [uproszczenie]. `OaUi.wrap_words`, `OaUi.af_textbox`.
  Etap 120: bez zawijania gra tworzy tylko podpowiedzi — GadTextbox 50 × 10 w (0, 0), +0x8c = 1 (wysokość = suma
  wierszy, 0x10073a95…0x10073ad7), tło +0x70 = 0xf0111120: menu główne 0x4097dc, pokój malowania 0x4192b1, edytor
  domu 0x424b05. Szerokość i wysokość tylko rosną, więc najmniej 50 × 10; położenie mysz + (28, 10), dół ≤ 470,
  prawa ≤ 630 (inaczej x −= 40 + w) [kod]. Port: `OaUi.af_tooltip` (wspólne dla trzech ekranów). Poszerzanie
  listy jest więc przeniesione tam, gdzie gra go używa; pola z zawijaniem (opis medalu) go nie potrzebują.
- Podpowiedzi menu głównego (Etap 120) [kod]: teksty punktów aktywnych (0x4083b0 w konstruktorze 0x408e49…):
  wyjście 780, kampania 782, gra wieloosobowa 781, pilot 784, opcje 783, malowanie 786, edytor domu 785,
  autorzy 787; licznik +0x4b0 += dt bez aktywnego AfWindow (0x409950), zerowany przy zdarzeniu (0x409751), próg
  +0x4ac = 1.0 (0x409539). Polski tekst 780 ma w danych „\” zamiast znaku nowego wiersza — pokazywany jak
  w danych [pomiar]. Test `OA_TIP_TEST=quit` (8/8 punktów, bez podpowiedzi przy klawiaturze).
- GadTextEdit (0x100731b0, Initialize 0x10073270): wysokość 10, tło 0x7f000000; kursor — Fill przy aktywnym polu
  (Fill(kolor (A << 24) | 0xffffff, x + szerokość tekstu + 2, y, 1, wysokość +0x64), A = bajt +0xb8 += 8 co Render —
  0x10073401…0x10073450 **[kod, Etap 258]**) — `OaUi.af_textedit`.
- Okna Dogfighter.exe odtworzone w Etapie 86: MmLogin, MmLoginQuit, „Skasuj pilota”, MmNewPilot, MmPilotRoster
  (`scripts/gui_pilots.gd`), menu w grze ImStandard (GadListbox w ramce styl 1) i okno końca misji
  (`mission_game.gd`), okna pokoju malowania (`docs/PAINTROOM.md`). Przybliżona ramka `OaUi.window` usunięta.

## Porównanie z oryginałem w Wine — Etap 87

Zrzuty kopii roboczej w 640×480 (Polski) i portu w tej samej rozdzielczości (`work/pomiary/etap87/`):
menu główne (różnica 2,5/255), MmLogin (44,5 → 7,1), MmPilotRoster (→ 7,1; reszta to inne dane pilota).
Ustalenia:
- **Układy z pakietu języka** — `Polski\Game\Layout` nadpisuje MmLogin (315×250, gadżety +5…+10 w poziomie),
  MmOptions (pola i suwaki w x = 255) i MmMultiplayer. Port czyta układy przez `OaUi.layout(nazwa)` (OaUi.read
  z nakładką języka) zamiast wartości wpisanych na sztywno.
- **Środek ekranu** — NfMain::ForceActiveWindow(okno, 1) po RenderWindow ustawia okno na środku według rozmiaru
  ramki (0x10047555…0x100475c0) [kod]; wszystkie okna Dogfighter.exe są otwierane z argumentem 1, więc położenie
  z pliku układu nie ma znaczenia (MmLogin w (150, 91)) — `OaUi.af_layout_window`.
- **Przyciemnienie tła** — NfMain (0x10047624…0x1004764d): gdy aktywne okno ma +0x3e, Fill(0x7f000000) na całym
  ekranie przed oknami [kod]; +0x3e = 1 mają tylko okna pilotów; zrzut: tło × 0,5.
- **Fokus** — AfWindow::IsActive (0x10073fd0): okno/gadżet jest aktywny, gdy jest wybranym dzieckiem (+0x24) rodzica
  aż do aktywnego okna. GadGfxButton: obraz 0xffffffff / 0xff9f9f9f (0x1006c06d), napis 0xffffffff / 0xffafafaf —
  przycisk z fokusem jasny, pozostałe przyciemnione [kod + zrzut]. Fokus początkowy ustawiają konstruktory
  (MmLogin — Logowanie, pytania — Nie, MmNewPilot — pole, MmPilotRoster — Zamknij); konstruktor AfWindow
  (0x10073b60) go nie ustawia, więc okna pokoju malowania, MmOptions i okno końca misji startują bez fokusu.
  Tab — następny gadżet w kolejności tworzenia (zrzuty: Logowanie → Wyjście z gry → lista → Nowy), Enter —
  przycisk z fokusem, strzałki — lista z fokusem; Esc w MmLogin bez działania [pomiar].
- **Wysokość wpisu listy / wiersza** — wysokość czcionki + 1 (11 px typewriter) [pomiar]; pasek zaznaczenia
  rozciągnięty na wpis; znacznik suwaka według zaznaczonego wpisu [pomiar].
- **GadImage w ramce** — zdjęcie pilota i duży medal mają ramkę stylu 2 [zrzut] (`OaUi.af_framed_image`).
- **GadTextbox** — +0x98 = zawijanie (konstruktor 1); opis pilota ma 0 (0x40f4f3) — wiersze obcięte na krawędzi;
  SetText zaznacza pierwszy wiersz (pasek) [kod + zrzut].
- **Kody ¤N** — ¤3 0xffafafaf, ¤4 biały, ¤5 żółty (zrzut MmPilotRoster) [pomiar] — `OaUi.CC_TEXT`.
- **Menu główne** — Esc otwiera MmLogin (nie wychodzi z gry); w (2, 2) GadText „¤3(v1.20)” (0x409628) [kod + zrzut].

## Prototyp

- `OaUi.af_window(ci, pos, w, h, styl, podpis, aktywne, tło)` → początek obszaru; `af_size`, `af_centered`,
  `af_content`; `af_tabs`, `af_button`, `af_listbox` (zwraca prostokąty wierszy i strzałek do obsługi myszy).
- Obsługa myszy gadżetów (wciśnięcie i puszczenie na przycisku, klik w wiersz, strzałki, kółko) — prosta
  **[uproszczenie: Input gadżetów nierozebrany]**.
- Okna frontendu prototypu nadal używają `OaUi.window` (przybliżenie z Etapu 55) — OPEN_QUESTIONS 48.

## Etap 121 — czcionki i znaki spoza czcionki **[kod]**

- GadText bez własnej czcionki bierze `graphics\fonts\typewriter.fnt` (SetText 0x10072f20…0x10072f8f: GetFont(2, …)
  0x100740c0); NfMission +0x45c (czcionka komunikatów, rysowanych w 0x1002b88d… razem z message_shade_*) to też
  typewriter (0x1002a8bd). Pliki gry wymieniają tylko typewriter, typewriter_small, digital_small i aeroplane —
  `system*.fnt` nie jest używany nigdzie. Port rysował podpowiedzi, okienko trzymanego obiektu w edytorze domu
  i komunikaty misji czcionką system12 (dawne założenie, błędne) — teraz typewriter (z polską stroną `typewriter_2`).
- GtFont::Print (Cc 0x1003ee20 → 0x1003f150): każdy bajt rysowany znakiem czcionki; bajt bez znaku →
  GtScreen::Fill(kolor, x, y, 4, 4) (vtable+0x78, 0x1003f284) i przesunięcie o 4 + HSpace. Port: `BitmapFont.codes`
  bez zamiany na litery bez ogonków (było [uproszczenie]), brakujący znak — kwadrat 4 × 4 w kolorze tekstu.
  Zamiana na litery bez ogonków zostaje tylko dla tekstów portu przy języku innym niż polski [projekt własny].
- Okna portu (frontend `UI_FONT`, wiersz pojedynku) — typewriter [projekt własny].
- Zrzuty `work/pomiary/etap121/mm_tip*.png` („Rozegraj kampanię”).

## Etap 122 — GadVertiDragbar::Input **[kod]**

- Input 0x1006e270 (zdarzenia z tablicy 0x1006e41c): klawisze (1, 2) — DIK_UP (0xc8) wartość −= krok, DIK_DOWN
  (0xd0) += krok; LPM wciśnięty (5): IsInsideInc (dolna strzałka, 0x1006de60) += krok, IsInsideDec (górna,
  0x1006ddd0) −= krok, IsInsideRail (tor, 0x1006df00) → przeciąganie +0x84 = 1; LPM puszczony (6) → +0x84 = 0;
  kółko (9): parametr < 0 → += krok, inaczej −= krok.
- Przeciąganie (Render 0x1006e18d…0x1006e206): wartość = (mysz.y − y − wys. górnej strzałki) / (h − obie
  strzałki); SetValue (0x1006d650) przycina do 0…1 i przy zmianie zawiadamia okno (zdarzenie 3). Krok =
  1 / (kroki − 1) (SetSteps 0x1006d6a0); lista daje liczbę kroków = liczba wpisów (+0x94, 0x10070f6e).
- Port: `OaUi.dragbar_value`, lista pilotów w MmLogin (`gui_pilots`): strzałki ∓ 1 wpis, klik w tor ustawia
  wpis i zaczyna przeciąganie (`motion`), puszczenie kończy. Wartość ↔ wpis przyjęta jako zaznaczenie (jak znacznik
  na zrzucie z Etapu 87) — potwierdzone w Etapie 123. Test `OA_PL_TEST` 22/22.

## Etap 123 — lista a pasek **[kod]**

- GadListbox jako AfWindowCallback (vtable 0x1007ddac, Callback 0x10071250): zdarzenie 3 od paska → indeks =
  ftol(w·(n − 1)), +1 gdy reszta > 0.5 (0x1007d1f8 = 0.5), n = liczba wpisów (+0x94); wpis o tym indeksie →
  Select(wpis, false) (vtable+0x34 = GadListbox::Select 0x100714f0). Inne zdarzenia idą dalej do okna (0x10074210).
- Select: stary wpis vtable+0x3c, nowy +0x38, zaznaczenie +0x84; gdy wpis niewidoczny — pierwszy widoczny (+0x80)
  przesuwany o jeden wpis w przód aż do widoczności; gdy zaznaczony jest przed nim — pierwszy := zaznaczony; przy
  drugim argumencie true pasek dostaje wartość z indeksu (false z paska — bez pętli).
- Port: `OaUi.dragbar_index`, `OaUi.list_first_for`; pasek (strzałki, tor, przeciąganie) w liście pilotów MmLogin,
  liście poziomów edytora domu (wczytaj / zapisz) i trzech listach okna ustawień gracza (modele, kamuflaże,
  naklejki). Strzałki zmieniają zaznaczenie o 1 (wcześniej przewijały pierwszy wpis). Kółko — Etap 124.
  Testy: `OA_PL_TEST` 22/22, `OA_HE_TEST` 0 błędów (nowe: pasek listy poziomów).

## Etap 124 — kółko myszy w liście **[kod]**

- GadListbox::Input (0x10070fe0, tablica 0x10071158 / 0x10071168): zdarzenie 9 (kółko) obsługuje sama lista —
  parametr < 0 (w dół): bez zaznaczenia Select(pierwszy wpis +0x88, true), inaczej Select(następny, true);
  parametr ≥ 0 (w górę): poprzedni. Select z argumentem true uaktualnia pasek. Zdarzenie 5 (LPM) zeruje +0x84
  tylko w gałęzi 0x10071001 (klik poza wpisami) [kod]; klawisze (1, 2) — strzałki zmieniają zaznaczenie.
- Port: kółko nad listą zmienia zaznaczenie o 1 z przewinięciem — lista pilotów (`gui_pilots.wheel`), lista
  poziomów edytora, listy okna ustawień gracza (wcześniej przewijały pierwszy wpis o 1 albo o 3).
  Testy: `OA_PL_TEST` 23/23, `OA_HE_TEST` 0 błędów (nowe sprawdzenia kółka).

## Etap 125 — GadListboxEntry::Input **[kod]**

- 0x10070ce0: LPM (zdarzenie 5) na wpisie → lista (+0x80) Select(wpis, true); inne zdarzenia → lista vtable+0x20
  (Input). `OaUi.af_listbox` ma parametr `row_h` (wpis o własnej wysokości, np. 16 w oknie statusu pojedynku).


## Etap 164 — porównania z Wine (karta pilota, wybór misji) [pomiar]

- MmPilotRoster (pilot precell: medale `medal_rookie`, `medal_1b`): w grze medale w kolejności chunków MEDA
  (skrzydła po lewej), zaznaczony ostatni utworzony (Select 0x41005b), znacznik paska na końcu toru. Port odwracał
  listę i liczył znacznik z pierwszego widocznego wpisu — poprawione (`gui_pilots.open_roster`, `OaUi.af_hlist`:
  znacznik = zaznaczenie/(n − 1), sprzężenie GadListbox 0x10071250). Karta pilota poza tym zgodna (średnia różnica
  pikseli okna 8.7/255, 2 % pikseli > 40 — czcionka i obraz tła).
- Wybór misji: tytuł odprawy z `<br>` (allied2.brf „Niebezpieczne<br>ziemie”) — w grze nowy wiersz, port rysował
  znacznik; wiersze misji czarne także dla niedostępnych i wybranej (bez pogrubienia), znacznik ✓ przy ukończonych
  czarny, przy wybranej czerwony (także nieukończonej), w stałej kolumnie ≈ 55 px od początku wiersza. Port: wybrana
  czerwona i pogrubiona, niedostępne przyciemnione — poprawione (`frontend._draw_missel`, `_draw_brief`).
- Kontrolka tekstu karty (R5): wiersze, krok i pasek opisu medalu zgodne ze zrzutem.

## Etap 165 — pełna odprawa i pokój malowania (zrzuty z Wine) [pomiar + kod]

- Odprawa (AlliedMission1): słowa odnośników `<img '…'>` czarne z niebieskim podkreśleniem ≈ (115, 115, 190) pod linią
  pisma, ciągłym pod spacją między słowami jednego odnośnika (wcześniej port: czerwone bez podkreślenia); zdjęcie bez
  kursora nad odnośnikiem = pierwszy odnośnik tekstu (`unit_alliedairfield`; wcześniej tło z kafla); model — pełna nazwa
  z chunka NAME pliku `Game/Objects/AirCrafts/<typ>.object` („@3008” → tekst 3008 „Hawker Hurricane”; wcześniej
  „Hurricane”). Zostaje: zawijanie odnośnika jako całości i podwójna spacja po `</img>` (w grze „lotniska Avalon”
  przechodzi w całości do nowego wiersza) — do odczytu z 0x404510.
- Pokój malowania: napis pod modelem = nazwa typu (obiekt modelu +0x1c, 0x41b442; „HAWKER TYPHOON”); paleta (0x422370):
  pasek bieżącego koloru Fill(508, 168, 80, 184 − 2 − 168 = 14) nad polami, pola bez ramki zaznaczenia, kolor startowy
  = pole 0 (0.25·czerwony). Wartości pól zgodne z grą przy wyłączonej warstwie gamma (`OA_GAMMA_OFF=1`; zrzut gry nie
  zawiera rampy). Zostaje: model startowy (gra: Typhoon, port: pierwszy alfabetycznie — źródło wyboru nieodczytane).

## Etap 166 — układ tekstu odprawy, okno wyniku, menu w grze (kod + zrzuty z Wine)

- Układ tekstu FUN_00404510 (Dogfighter.exe) [kod], w porcie `OaUi.Font.layout_rich` (także `wrap_text`):
  - przejście znak po znaku z buforem; `<img '…'>` otwiera odnośnik (bajt 0x1e, flagi +0x13 / +0x1b), `</img>` zamyka
    (0x1f), `<br>` — nowy wiersz, a spacja albo CR tuż po nim jest zjadana; `\n` pomijany, `\r` → spacja; spacje nie
    są scalane;
  - miejscem złamania jest tylko spacja **poza** odnośnikiem (0x40488f), więc odnośnik przechodzi do nowego wiersza
    w całości (np. „sektor Parentage” w allied2.brf);
  - szerokość znaku z GtFont::GetStringWidth (0x4384b4); po przekroczeniu `w` spacja → `\n`, szerokość nowego wiersza =
    szerokość − (przed spacją + spacja); bez miejsca złamania kod nadpisuje poprzedni bajt i cofa indeks (0x404aa0 —
    znikają dwa znaki), odtworzone dosłownie;
  - krok wiersza = GtFont::GetStringHeight("Mj") (napis 0x441418) = najwyższy znak napisu + 1 (Cc 0x1003f0e0…0x1003f142);
    port brał najwyższy znak czcionki bez +1.
- GtFont rysuje znak blitem bez obrotu w punkcie całkowitym (Cc 0x1003f150…0x1003f225) [kod]; w grze tekst odprawy
  (kierunek ≈ (1, 0.01)) ma proste litery i linię pisma schodkami [pomiar]. Port: przy skali 1 znak bez obrotu,
  początek zaokrąglony w dół do piksela gry [uproszczenie: zamiana na piksel po stronie wołającego nieodczytana; zgodność z pomiarem niżej]; wcześniej obrót i ułamkowe położenie dawały
  pochylone litery w części wierszy. Po poprawce odprawa misji 2 pokrywa się ze zrzutem z gry wiersz w wiersz
  (`work/pomiary/etap166/p_brief3.png`).
- HUD przy oknach: radar (AfEngine 0x1002bb4e…0x1002bb5c) i celownik (0x10024131) nie są rysowane, gdy aktywne jest
  okno AfWindow (NfMain+0x67c, 0x100475d0) [kod]; na zrzutach z Wine (menu Esc, „Misja przegrana”) znikają też wskaźniki
  i komunikaty [pomiar] — port nie rysuje HUD przy menu w grze i oknie wyniku.
- GadListbox::Attach (0x10071320) woła Select(wpis, …) dla każdego dołączanego wpisu [kod]:
  - bez +0x8f: wpis na początek listy, Select(wpis, false) — menu w grze ImStandard ma od otwarcia zaznaczone 528
    „Wznowienie gry” (dołączane ostatnie); port wcześniej bez zaznaczenia;
  - z +0x8f = 1 (okno wyniku, 0x405e32): wpis na koniec, Select(wpis, true) — zaznaczony ostatni dodany wiersz, lista
    przewinięta do niego.
- Okno wyniku ImMissionEnd: lista ma pasek GadVertiDragbar (0x405e08) [kod] — w porcie ramka i pasek jak `af_listbox`
  (tło bez wypełnienia); fokus na pierwszym przycisku od otwarcia (zrzut z Wine) [pomiar] — konstruktor nie ustawia go
  wprost, ForceActiveWindow (0x10047520) woła tylko AfWindow::LoadLayout(0, 0) (vtable+0x14, 0x10075120 —
  0x1004754e…0x10047552) [kod, Etap 258]; źródło fokusu w kodzie nieodczytane, port odwzorowuje pomiar. Zrzut `work/pomiary/etap166/p_166_okna.png`.
- Ekran ładowania: układ zgodny ze zrzutem z gry (porada LoadVision losowa w obu); pasek postępu w porcie się nie
  wypełnia — misja wczytuje się jednym krokiem po zmianie sceny [uproszczenie].
- Oryginał po „Wyjściu do menu głównego” z menu Esc wraca do menu bez okna wyniku (Wine).

## Etap 172 — pasek postępu ładowania (DownloadProgress) [kod + pomiar]

- `ProgressInit` (AfEngine 0x1004dfd0): tło `load<rand()%25+1>_1…12` (ProgressLoadBackground 0x1004dc80), początek 0,
  koniec 100, pozycja 0; `ProgressRange(s, k)` (0x1004e0a0) przy 0 ≤ s < k ≤ 100; `ProgressUpdate(p, tekst)` (0x1004e110).
- Render (0x1004df30): prostokąt 0x000000 w (52, 427) 394 × 9, prostokąt 0x41b428 w (52, 427) o szerokości
  3.94·(s + (k − s)·0.01·p), wysokość 9; potem 12 kafli tła (okno paska w kaflach przezroczyste).
- Zakresy: misja (NfMission) 0–30, 30–40, 40–50, 50–90, 90–95, 100 (0x1002e013…0x1002e87c); edytor domu 0–50 / 50–100.
- Port: `frontend._draw_loading`; test `--screen=loading` z `OA_LOAD="tło,s,k,p"` i `OA_FE_SHOT`. Zrzut z Wine (edytor,
  95 %): koniec zielonego przy x = 425 (szerokość 374 = 3.94·95), port identyczny; tło 19 — średnia różnica 2.3
  (`work/pomiary/etap172/por_ladowanie.png`). ~~[uproszczenie] wczytywanie w jednej klatce — widać tylko pozycję 0~~ —
  misje od Etapu 223 z etapami paska (niżej); edytor domu dalej tylko pozycja 0 [uproszczenie].

## Etap 222 — stronicowanie odprawy i opisu misji [kod]

- Ekran wyboru misji i odprawa to jeden obiekt (Dogfighter.exe, konstruktor 0x401000…; tryb `+0xd8`: 0 — wybór
  misji, render 0x402bb0, 1 — odprawa, render 0x403760; przełącznik 0x401ef0). Strona `+0x4d4` (0 / 1) zerowana przy
  wejściu na ekran (0x40223d, oba tryby) i przy zmianie misji.
- Układ tekstu (0x404510) zapamiętuje numer odnośnika `next_page` w `+0x4dc` i `prev_page` w `+0x4d8`
  (0x4045df…0x40467f); węzły odnośników (lista `+0x518`, pole strony `+0x24`, −1 = wszystkie) trafiane tylko na bieżącej
  stronie (0x404dda). Klik: odnośnik = prev → strona − 1, = next → strona + 1 (0x401b7a…0x401b8e); każdy klik
  w odnośnik zapisuje go jako wybrany obrazek (`+0x4fc`, 0x401ba0).
- Wybór misji: strona 0 — NAME (373, 108) i OUTL; strona 1 — tylko OUT2 w (351, 98), skala (1, 0.03), szerokość 210
  (0x403627 / 0x4036f2). Przed tekstem na stronie 1 kafle `paper2_1…6_s` (pola `+0xa4…+0xb8`, 0x4012bd) w x 293 / 549,
  y 0 / 256 / 384 (0x402bf8…0x402cb7).
- Odprawa: strona 0 — NAME (89, 112) i TEXT; strona 1 — TXT2 w (96, 102), skala (1, 0.04), szerokość 220 (0x4041c0);
  PRIM / SCND na obu stronach (−1). Kafle `paper2_1…6_b` (pola `+0x8c…+0xa0`, 0x401298) w x 34 / 290, y 0 / 256 / 384
  (0x40379b…0x40386e); `paper2_5_b` / `paper2_6_b` są w katalogach językowych, 1–4 w Resource.
- Dane: odprawy z TXT2 — allied3, allied6, axis10; opisy z OUT2 — allied6, allied8, axis4, axis7, axis8, axis10.
  OUTL / OUT2 nie mają innych odnośników niż stronicowanie.
- Port (frontend.gd, Etap 222): `page`, `_page_sync`, `_paper2`, `_page_click`; `_rich` zostawia odnośniki stronicowania
  (podkreślone, klikalne), obrazek odprawy nie bierze ich pod uwagę. Test: `--screen=missel|brief --pilot=…`
  z `OA_FE_PAGE="strona,misja,strona_konfliktu"` i `OA_FE_SHOT` — zrzuty `work/pomiary/etap222/kontakt.png`.
- Kafel `paper2_2_b` / `paper2_4_b` (64 px, x 290) zasłania pierwsze litery nagłówków prawej kartki — w danych Resource
  są litery wersji angielskiej, więc na stronie 2 polskiej odprawy widać „PELE” / „SELE” [dane + kod; porównania w Wine
  nie wykonano — wymaga pilota z postępem ≥ 2 misji, a profili kopii gry nie zmieniamy].
- Domyślny obrazek odprawy: kod zaczyna od `+0x4fc` = −1 (0x402271 / 0x4024cb) i bez wybranego odnośnika nie rysuje
  zdjęcia (0x403acc), a zrzut z Wine (Etap 165) pokazuje pierwszy odnośnik — port zostawia pierwszy odnośnik [pomiar;
  → Etap 254 [kod]: zdjęcie to `+0x4f4`, przy wejściu 0 (pierwszy odnośnik obrazka), zmienia je tylko klik; OQ 73 ✅].

## Etap 223 — etapy ładowania, wiersze klawiszy w Opcjach, suwak poziomy [kod]

- **Ładowanie misji (R67).** NfMission (AfEngine 0x1002d8ed…0x1002e884): ProgressInit; 0–30 plik świata z postępem
  czytnika (wywołanie zwrotne ProgressUpdate 0x1004e110, 0x1002e021); 30–40 plik tła (0x1002e153); 40–50 pętla po
  chunkach OBJE pliku poziomu, pozycja = i·100 / liczba („Loading %s...”, 0x1002e3e0…0x1002e42b); 50–90
  „Building...” z pozycją 0; 90–95 „Painting rooms...” i „Creating instances...” z pozycją 100; ProgressEnd. ProgressUpdate
  rysuje klatkę od razu przy zmianie pozycji albo tekstu; tekst idzie tylko do konsoli (`invoke_update`), na ekranie
  go nie ma. ProgressRange przyjmuje tylko 0 ≤ s < k ≤ 100.
  Port: `OaLoading` (scripts/loading_screen.gd) — warstwa nad sceną rysowana poleceniami RenderingServer
  i `RenderingServer.force_draw()` w środku synchronicznego wczytywania (`mission_game._load_level`), 3D wyłączone na
  czas klatek wymuszonych; tło to samo co na ekranie ładowania menu (meta `oa_loading_idx`). [uproszczenie] 0–30 = postęp
  wczytywania sceny Godota, pętla OBJE tylko odlicza obiekty, „Building...” obejmuje budowę kolizji i aktorów.
  Bez okna (headless) nic nie rysuje — regresja bez zmian. Test `OA_LOAD_SHOTS=<katalog>` (zrzut każdej klatki paska):
  AlliedMission1 — 0 → 24…57 → 118 → 157 → 157…197 (obiekty) → 197 → 374 px; `work/pomiary/etap223/ladowanie.png`.
- **Wiersze klawiszy w oknie Opcje (R65).** Wpis GadListboxEntry 405 × 10 (0x40d240, vtable 0x43923c): nazwa „¤5%s”,
  pierwszy klawisz x = 160, „¤5&” x = 280, drugi klawisz x = 300 (0x40d750); najwyżej dwa klawisze, nowy na pierwsze
  miejsce, dawny drugi wypada; przed przypisaniem klawisz znika z innych wierszy (0x40e990 → 0x40d5b0). Wypełnianie
  (0x40e7b0): klawisze w kolejności tabeli 0x442e90 (106 × {DIK, nazwa, tekst}), potem przyciski joysticka 0…31
  („Joystick%d”, tekst 599). Zmiana (Input 0x40d480): klik / Enter w zaznaczony już wiersz → czekanie (prostokąt
  0x7f0000ff); klawisz z tabeli (także Esc) albo przycisk joysticka przypisuje, klik kończy bez zmiany, Select / Deselect
  też (0x40d3c0 / 0x40d3e0). Zastosuj (0x40e6b0): `controls_reset`, potem klawisze wierszy (0x40e870) — polecenia spoza
  listy (np. screenshot) tracą klawisz, jak w grze. Lista Różne ma `pause_toggle` (port miał „pause toggle” — wiersz
  bez klawisza). Zrzut `work/pomiary/etap223/opcje.png`, test `OA_OPT_TEST=quit` 17/17.
- **GadHorizDragbar::Input (0x1006dbc0, R64 częściowo).** Wciśnięcie lewym w gadżecie: strzałka prawa (IsInsideInc
  0x1006d7b0) + krok, lewa (IsInsideDec 0x1006d720) − krok, tor (IsInsideRail 0x1006d850) — przeciąganie do puszczenia
  (+0x84); krok 0.05 (0x1006d600; SetSteps 0x1006d6a0 — krok 1/(n − 1) — Dogfighter.exe nie importuje); SetValue
  (0x1006d650) przycina do 0…1; kółko: dodatnie − krok, ujemne + krok; DIK_LEFT / DIK_RIGHT ∓ krok. Przeciąganie
  w Render: wartość = (kursor.x − x − lewa strzałka) / (tor − znacznik). Port: suwaki okna Opcje (`gui_options.gd`);
  klawisze strzałek bez fokusu suwaka [uproszczenie].
- **GadButton::Input (0x1006bd60)** [kod]: Enter (zdarzenie 1, kod 0x1c) / wciśnięcie lewym w gadżecie — w grupie
  Select, przełącznik (+0x8d) zmienia stan, zwykły SetState(1); puszczenie Entera (3) albo lewego przycisku (6) —
  SetState(0) **bez sprawdzania położenia kursora**; SetState (0x1006bd30) przy zmianie wysyła zdarzenie 1 (wciśnięty) /
  2 (puszczony). Port wykonywał przycisk tylko przy puszczeniu nad nim — czy okna reagują na zdarzenie 2 bez położenia,
  sprawdzone w Wine w Etapie 236 (niżej; OQ 57 ✅).
  **Etap 236 [pomiar Wine, `oa_test_mcp` 0.5.0 `przeciagnij`]:** w MmLogin wciśnięcie na „Informacje” bez puszczenia — nic
  (przycisk narysowany jako wciśnięty, po zjechaniu kursora — zwykły); puszczenie ~80 px nad przyciskiem — otwiera się
  karta pilota (MmPilotRoster); to samo przy wciśnięciu, ruchu i puszczeniu jednym ruchem. Okna wykonują więc przycisk
  na zdarzenie 2 niezależnie od położenia kursora. Port: puszczenie LPM wykonuje wciśnięty przycisk bez testu położenia
  (gui_pilots, gui_options, gui_player_settings, gui_multiplayer, okna house_editor i paintroom); przycisk rysowany jako
  wciśnięty tylko pod kursorem jak dotąd [pomiar]. Test pilotów 23/23 (nowy: „Skasuj” puszczone poza przyciskiem).
  Suwak poziomy (GadHorizDragbar::Input 0x1006dbc0): DIK_LEFT / DIK_RIGHT ∓ 0.05 dla suwaka klikniętego jako ostatni
  gadżet (aktywne dziecko okna — AfWindow::PreprocessInput 0x10074bb1…0x10074c75: klik nad dzieckiem → ReqActivate → +0x24 [kod, Etap 257]) — port `gui_options.slider_focus`, test opcji 18/18.
- **Oś przepustnicy (R66)** — controls.gd: Z (DIJOFS_Z), gdy urządzenie ją ma, inaczej suwak 0 (0x414fce…0x41500c,
  0x415368…) [kod]; w Godot oś 2.

## Etap 226 — GadTextEdit, wyjście z napisów (R64, R68) [kod]
- **GadTextEdit::Input** (0x10073540, tablica skoków 0x10073670): zdarzenie 4 (znak) dopisuje znak na końcu, gdy długość
  < `+0xac` i walidator `+0xbc` (0x1007b630) go przepuszcza; przy zakresie liczbowym (`+0x1cc`, SetInputValidator(min, max)
  0x10073710) wartość poza `+0x1d0…+0x1d4` cofa znak. Zdarzenia 1 / 2 (klawisz): DIK_BACK (0x0e) usuwa ostatni znak,
  DIK_RETURN (0x1c) — powiadomienie 0xa; zdarzenie 3 z kodem 1 — powiadomienie 9; potem (lista `+0x80`) wejście wpisu
  listy 0x10070ce0. Brak kursora poza końcem, strzałek, Home / End, Delete, zaznaczania i schowka. SetText (0x10073680)
  ucina do `+0xac`. Port: `OaUi.gad_text_edit` na ukrytych polach (piloci / okna menu, pokój malowania, edytor domu) —
  klawisze ruchu kursora, Delete i usuwanie słowa odfiltrowane, kursor zawsze na końcu, menu kontekstowe i schowek wyłączone
  [uproszczenie: walidatory — filtry pól portu]. Testy: piloci 23/23, Opcje 17/17, pokój malowania i edytor 0 błędów.
- **Napisy końcowe** (R68): obiekt napisów (0x415810) to NfRenderObject (vtable 0x4394e4: Render 0x415b30, Refresh
  0x415a80) bez obsługi wejścia. Pętla wejścia Dogfighter.exe przy napisach (`+0x60`): zdarzenie 1 z DIK 1 (Esc) albo
  0x39 (spacja) zeruje `+0x210` (0x411c26…0x411c48), a pętla klatki (0x411172…0x4111e9) usuwa napisy i wznawia menu
  (`+0x4c`, vtable+8); to samo dla filmu wstępu (`+0x50` → 0x4155f0). Port: tylko Esc / spacja, LPM nie zamyka napisów
  (wcześniej dowolny klawisz albo LPM — dawne założenie).

## Etap 227 — licznik Esc menu w grze, okno GuiMessage (R64, R68) [kod]
- **ImStandard::Input** (Dogfighter.exe 0x405760): po AfWindow::Input przechodzą zdarzenia 1 / 3 / 6. Zdarzenie 6 (puszczenie
  LPM) albo klawisz 0x1c (Enter) → 0x4057f0: wykonanie zaznaczonej pozycji `+0x84`, a bez zaznaczenia — zamknięcie
  i „unpause”. Klawisz 1 (Esc) przy zdarzeniu 1 (wciśnięcie) i 3 (puszczenie) zwiększa licznik `+0x98` (konstruktor 0x405542
  zeruje), a po przekroczeniu 2 okno się zamyka (0x438170) i idzie „unpause” (0x4415bc) (0x40579f…0x4057e6). Okno otwiera
  wciśnięcie Esc w grze, więc liczą się puszczenie pierwszego Esc (1), wciśnięcie (2) i puszczenie (3) drugiego —
  menu znika przy puszczeniu drugiego Esc. Port (`mission_game.gd` PauseWindow): `esc_count` / `esc_event()` na wciśnięcie
  w oknie i na puszczenie (`_menu_event`), zerowany przy otwarciu; LPM — wciśnięcie zaznacza wiersz pod kursorem, puszczenie
  wykonuje zaznaczony (także poza wpisem). R / Q to dalej skróty portu [projekt własny]. Test `OA_KEYS` (AlliedMission1):
  Esc, Esc → pauza i wznowienie; Esc, Enter → wznowienie; Esc × 3 → wznowienie i ponowna pauza (czas misji w pauzie stoi).
- **GuiMessage** (AfEngine 0x10077900): AfWindow styl 1 „GuiMessage” 400 × 140, podpis = 1. argument (SetCaption 0x10074180),
  GadTextbox z 2. argumentem w (10, 10) o rozmiarze 380 × 95, przy 3. argumencie przycisk tekst 13 w (150, 110) szer. 100
  (WindowEvent 0x10077ad0: zdarzenie 2 → zamknięcie), ForceActiveWindow(this, 1) i „invoke_update” (wymuszona klatka).
  SetMessage (0x10077aa0) = GadTextbox::SetText + „invoke_update”. Jedyne użycie w grze — Dogfight.mode przy pierwszym
  otwarciu okna ustawień gracza (DOGFIGHT.md „Etap 227”). Port: `scripts/gui_message.gd` (`OaGuiMessage`), wiersze z kodami ¤N;
  klatka po każdym SetMessage przez `await process_frame` zamiast wymuszonej w środku wywołania [uproszczenie]; zrzut
  `work/pomiary/etap227/guimessage.png`.

## Etap 253 — kursor menu i mysz (R96) [kod + pomiar]
- NfMain::Input (AfEngine 0x10046cd0), typ zdarzenia +0xc: 5 / 6 — wciśnięcie / puszczenie przycisku myszy (+0x10:
  0 = lewy → flaga +0x14f, inny → +0x150), 7 / 8 — ruch w osi X / Y (+0x10 = przesunięcie DirectInput).
- Kursor (NfMain+0x6a0 / +0x6a4, GetMousePos 0x10047770) przesuwa się tylko, gdy jest widoczny (+0x6a8:
  ShowMouseCursor 0x100477a0 / HideMouseCursor 0x10047790): pos += s·0.001·d·|d|, s = zmienna `mouse_sensitivity`,
  potem obcięcie do [0, szerokość − 1] (wysokości dla Y) urządzenia. Przy starcie „set mouse_sensitivity 100”
  (0x10044653); suwak w Opcjach: (v − 20)·0.00333.
- Pomiar Wine (Etap 253, 640×480, NfMain pod 0x1c1328): 10 kroków po 1 → +1.0, 4 kroki po 5 → +10, krok 20 → +40 —
  zgodne z s = 100.
- Port: kursor systemowy (OS, z kursorem `mousepek`) bez przyspieszenia gry [uproszczenie] — testy portu
  i przewijanie okna systemowego przesuwają kursor bezwzględnie; domyślna wartość suwaka jak w grze (100).

## Etap 254 — R95: GadImage, GadCounter, listy, odprawa, GadTextEdit [kod + pomiar]
- **GadImage** (wpis listy, konstruktor 0x100704b0 / 0x100705d0): Render 0x100706a0 — przy wpisie listy najpierw pasek
  zaznaczenia, obraz DrawImage w (x, y) albo wyśrodkowany ((w − szer.)·0.5, (h − wys.)·0.5) przy +0x99 (SetAutoCenter);
  +0x98 (SetDynamicScale, domyślnie 1) — SetImage ustawia rozmiar gadżetu na rozmiar obrazu. Port zgodny (`af_image`).
- **Kolejność dzieci okna:** konstruktor AfWindow (0x10073c90) dopisuje dziecko na początek listy rodzica (+0x1c, łącze
  +0x20; 0x10073d35…0x10073d3f), RenderWindow rysuje dzieci od głowy (0x10074b12…0x10074b3f) — ostatnio utworzony
  pod wcześniejszymi. Wiersz wyniku (0x4069c0): ikona, liczba (3 cyfry), punkty (4), razem (4, tło calcbar) →
  rysowanie: razem, punkty, liczba, ikona (port poprawiony).
- **GadCounter:** Render 0x1006cfe0 — tło pos (wartość ≥ 0) / neg, back, cyfry DrawImageRegion(digits, x + 8k, y,
  0, bęben·11, 7, bęben·11 + 10); bęben z fmod (C, zachowuje znak) bywa ujemny, a tekstura się zawija (WRAP) — y < 0
  czyta dół obrazu 16×128 (wiersze 121–127 puste, „0” powtórzone w 112–118). Port: wycinek z zawinięciem (2 części).
- **GadListbox::Input** (0x10070fe0): 1 / 2 — Enter (0x1c) przenosi aktywne dziecko na zaznaczony wpis, strzałki
  (0xc8 / 0xd0 / 0xcb / 0xcd zależnie od +0x8d), 5 — +0x84 = 0, 9 — kółko; 6 bez obsługi. GadListboxEntry::Input
  (0x10070ce0): 5 → Select(wpis, true), reszta do listy. Attach (0x10071320): bez flag — na początek listy, +0x8f
  (postal) — na koniec, +0x90 (sorted) — według GetSortString; zawsze Select(wpis, false).
- **ListImages** (0x100702b0): pliki z UdsPack w kolejności wyliczania, każdy GadImage przez Attach — MmNewPilot
  (0x40aed2, bez flag): lista odwrócona, zaznaczone ostatnie wyliczone = pierwsze; w Wine pilot09 (archiwum:
  pilot01, 10, 02, 11, 03, 12, 04…09) [pomiar]. Lista medali karty pilota ma +0x8f (0x40fead) — kolejność pliku.
- **MmLogin** (0x40a4b0): konstruktor menu głównego (0x408e00, wołany raz przy starcie 0x4110d9) i Esc w menu
  (0x409a37); MmNewPilot / pytania wracają do niego (0x40b21b, 0x40b397). Po misji menu bez logowania — port zgodny.
- **Odprawa — zdjęcie:** `+0x4f4` (0x403a9a…: link[+0x4f4].+0x28 w (350, 65)); wejście (0x402210 / 0x402492): `+0x4f4`
  = 0, gdy `+0x5e0` (liczba odnośników obrazków) > 0, inaczej −1; klik w odnośnik obrazka (0x401c9a…0x401cbc) zmienia
  zdjęcie (`+0x4f8` = poprzednie). Najechanie: hit-test kursora 0x404d90 → `+0x4fc` i pulsowanie `+0x508` =
  (1 − cos `+0x50c`)·0.2, wygaszanie w czasie (0x401fff…) — wielokąt podświetlenia nad odnośnikiem (0x403acc…) —
  w porcie brak (R101 → ✅ Etap 263, niżej). Port: zdjęcie z kliku (wcześniej z najechania).
- **GadTextEdit::Render** (0x10073330): aktywne — przewijanie (pomijanie pierwszych znaków, aż szer. < w − 4), napis
  biały, kursor Fill(x + szer. + 2, y, 1, h, tryb 3) koloru 0x00ffffff + alfa +0xb8 (+8 na klatkę, bajt); nieaktywne —
  obcięcie od końca do szer. ≤ w, kolor 0x7fffffff. Port poprawiony (`af_textedit`).
- **Polecenia status / msgwin** (Dogfighter.exe, obsługa 0x412ea0, polecenia 7 / 8): status — „keyboard_reset”, w grze
  sieciowej okno statusu trybu, w kampanii okno **ImInfo** „Mission info” (0x406e20: zakładki, cele, historia, mapy
  `Graphics\Ingame\Maps\*.gti`); msgwin — tylko w grze sieciowej okno **ImMpMessage** (0x407af0). Port: tekst celów
  i (do Etapu 253) historia komunikatów — msgwin w kampanii teraz bez działania; okna → R100.

## Etap 255 — okno ImInfo „Mission info” (R100) [kod + pomiar Wine]
- Polecenie `status` (7, Dogfighter.exe 0x4131e7): w misji „keyboard_reset”; gra sieciowa — NfMissionInfo::ShowInfo
  (okno statusu trybu); kampania — nowe ImInfo (0x406e20) i ForceActiveWindow(okno, 1).
- Konstruktor: AfWindow styl 1, obszar 330 × 330 (środek ekranu), podpis 537; GadFolderGroup (0, 0); zakładki
  tworzone Mapy 538 (panel 0x4076c0), Historia 51 (0x407910), Cele 540 (0x407290) — na ekranie Cele, Historia, Mapy;
  aktywna Cele; „pause”, ShowMouseCursor. W każdej zakładce GadTextButton „Close” (10) w (268, 280).
- Cele: GadTextbox (10, 10) 303 × 256; bez zmiennej `briefing` — „\nTop secret\n”. Z pliku odprawy AppendText kolejno
  SCND, „%s:\n” (541), „\n”, PRIM, „%s:\n” (542), „\n”, NAME; znaczniki <…> usuwane (w NAME zamieniane na spację).
  AppendText wstawia wiersze na początek listy, więc na ekranie od NAME do SCND (zrzut z Wine: nazwa, 2 puste,
  „Cel główny:”, pusty, cele główne, 2 puste, „Cel drugorzędny:”, pusty, cele poboczne).
- Historia: GadTextbox (10, 10) 286 × 256 z GadVertiDragbar, „- %.1000s” dla każdego komunikatu misji (NfMission+0x458)
  — na ekranie od najnowszego, pierwszy wiersz zaznaczony [pomiar].
- Mapy: GadImageListbox (10, 10) 286 × 256, flaga sorted, ListImages(`Graphics\Ingame\Maps`, `*.gti`), bez
  zaznaczenia, GadVertiDragbar. GadImage nie ma klucza sortowania (GetSortString 0x10029270 → NULL) — Attach wstawia
  na początek: odwrócona kolejność wyliczania; w Wine pierwsza allies1_6 „Strych” [kod + pomiar].
- Input (0x407150), wciśnięcie klawisza: Esc / Enter — Destroy, „unpause”, HideMouseCursor; Tab — Cele → Historia →
  Mapy → Cele (klawisz zjada okno — drugie okno się nie otwiera). Close — jak Esc (0x407660).
- W czasie okna (i menu Esc) gra obraca kamerę wokół gracza (NfMission +0x508, 0x1002c1f6…: obrót 0.009 rad na krok)
  — w porcie brak (R102 → Etap 256: krążąca kamera i zwalnianie czasu z kodu). HUD ukryty (aktywne okno AfWindow).
- Port: `scripts/gui_info.gd` (OaInfoWindow) nad zatrzymaną grą; zrzuty `work/pomiary/etap255/` zgodne z Wine
  (układ, teksty, zakładki, pierwsza mapa); bez „keyboard_reset” [uproszczenie]. Okno ImMpMessage (`msgwin` w grze
  sieciowej, 0x407af0) — dalej (R100) → Etap 261 niżej.

## Etap 261 — okno ImMpMessage „Multiplayer message” (R100 ✅) **[kod + pomiar Wine]**

- `msgwin` (polecenie 8, 0x413186): tylko przy NfMission::IsMultiplayerGame — `new ImMpMessage` (0x407af0) i
  ForceActiveWindow(okno, 1) (okno na środku ekranu, R41); w kampanii nic.
- Konstruktor 0x407af0: AfWindow styl 1 z własnym AfWindowCallback (+0x7c); GadTextEdit(255 znaków, szer. 400, (0, 0))
  (+0x80, wysokość 10 — Initialize 0x10073270); walidator „[A-Za-z0-9_ åäöÅÄÖøæ]” (0x4418c8, bajty poza ASCII
  e5 e4 f6 c5 c4 d6 f8 e6 — w pakiecie Polski czcionka pokazuje je jako ą ę ó Ą Ę Ó ź i æ); obszar = pole + 8 →
  408 × 18; podpis — tekst 543 (Polski: „Wiadomość”); pole aktywne (+0x24).
- Callback 0x407c70: powiadomienie 9 (Esc) — Destroy; 10 (Enter) od pola — Destroy i NfConsole::Execute
  („message "%s"”, 0x441900) z tekstem pola (także pustym).
- Polecenie konsoli `message` (AfEngine 0x2e, 0x10049e32…0x1004a0eb): wymaga serwera i klienta sieci (NfMain
  +0x648 / +0x650) i jednego argumentu; przedrostek sprintf(„%.30s : ”, nazwa gracza) (0x1009d580); tekst krótszy
  niż 63 / 127 / 255 − długość przedrostka → NfEventString / String128 / String256 (rozmiary 0x51 / 0x91 / 0x111),
  dłuższy — „Too long message!!” w konsoli; zdarzenie 0x08 do 0xfe000000: Process lokalnie, SendToServerOnly.
- Pomiar (Wine, serwer „A Clean Fight”, klawisz `m` dopisany na czas pomiaru do `user.ini` kopii roboczej — F2 ma
  tam „path_record” z Etapu 97): okno 432 × 62 w (105, 208), podpis „WIADOMOŚĆ”, puste pole; HUD (wskaźniki, radar)
  znika przy otwartym oknie (Etap 166: aktywne okno AfWindow). Znaki z xdotool do pola nie dochodziły — wygląd
  tekstu z kodu GadTextEdit::Render (Etap 254).
- Port: `scripts/gui_mp_message.gd` (OaMpMessage) — ukryty LineEdit, filtr znaków w kodowaniu gry, Esc / Enter;
  `mission_game.console_message` (przedrostek, rozmiar bufora, lokalny komunikat i `net_game.send_chat`); klawisze
  lotu i HUD wyłączone przy oknie; odbiór CHAT czyta cały bufor 128 / 256 B (wcześniej 64). Zrzuty
  `work/pomiary/etap261/` (wine_immpmessage.png, port_immpmessage.png) — położenie i wygląd okna zgodne. Test dwóch
  instancji (localhost): wiadomości 64 i 128 B dochodzą w obie strony, polskie znaki jak u odbiorcy.


## Etap 263 — R101: podświetlenie odnośnika pod kursorem [kod + pomiar]

- **Stan** (obiekt ekranu wyboru misji i odprawy): `+0x4fc` odnośnik, `+0x508` jasność, `+0x50c` faza. Przy wejściu na
  ekran `+0x4fc` = −1, `+0x508` = −1.0 (0x402271 / 0x4024cb). Ostatnio trafiony odnośnik — zmienne globalne 0x44516c
  (wybór misji) i 0x445170 (odprawa).
- **Krok** (0x401f80, przed rysowaniem): `+0x508` > 0 maleje o t·2.5e-6 do 0, `+0x50c` rośnie o t·8e-6.
  - t to surowa różnica QueryPerformanceCounter (0x41134c…0x41135f) — bez dzielenia przez częstotliwość; w misji ten sam
    licznik jest dzielony przez `+0x90` obiektu głównego (0x4112c6).
  - [pomiar] Częstotliwość w Wine: 10 000 000 Hz (obiekt główny 0x445958 → `+0x90` = 0x989680). Daje to fazę 80 rad / s
    (okres pulsu ok. 79 ms) i wygaszanie 25 / s. Na dawnych Windows (zegar 1.19 / 3.58 MHz) puls był wolniejszy.
- **Najechanie** (wybór misji 0x402cc2…, odprawa 0x403879…): hit-test 0x404d90 (lista odnośników `+0x518`, strona
  −1 albo bieżąca), identyfikator ≥ 6 (wybór misji także < 1000) i odnośnik na bieżącej stronie → `+0x4fc`. Gdy trafiony
  odnośnik różni się od poprzednio trafionego — faza 0. Jasność = (1 − cos faza)·0.2.
  - W odprawie cały blok tylko przy jasności < 0.3 (0x4038a3), więc szczyty pulsu są nierówne.
  - Zejście z odnośnika nie zmienia `+0x4fc` — jasność tylko gaśnie.
- **Kliknięcia:** odnośnik obrazka → `+0x508` = 1.0 (0x401cb2) — błysk, bo kolor zależy od a − a⁶. Odnośnik stronicowania
  → `+0x4fc` = kliknięty (0x401ba0); port daje −1, bo trzyma odnośniki tylko bieżącej strony [uproszczenie].
- **Rysunek** (wybór misji 0x402f83…, odprawa 0x403acc…, na końcu ekranu), gdy `+0x4fc` ≠ −1, `+0x508` > 0, a w odprawie
  także bez aktywnego okna (NfMain::GetActiveWindow):
  - wielokąt odnośnika (0x40475a przy `<img>`, 0x4045e4 przy `</img>`): P0 — dół początku, P1 — góra początku, P2 — góra
    końca, P3 — dół końca;
  - p0 = P0 − (1, 0), p3 = P3 + (1, 0); n = (p0.y − p3.y, p3.x − p0.x)·2.75 / |p3 − p0|;
  - trójkąty (p0, p3, p0 − n) i (p0, p3 + n, p3), mieszanie tryb 3 (alfa), bez tekstury;
  - wierzchołki p0, p3 koloru (1, 1, 0.812, (a − a⁶)·1.43), zewnętrzne (0, 0, 0, 0).
- **Port:** `frontend.gd` — `_link_hl_step`, `_link_hl`; wielokąt z układu portu (`_rich`: dolna krawędź = punkty 3 i 2)
  [uproszczenie: położenie z układu tekstu portu]. Aktywne okno na tych ekranach w porcie — tylko komunikat.
- **Test:** `--screen=brief|missel` z `OA_FE_PAGE`, `OA_FE_SHOT` i `OA_E263_HL=<nr odnośnika>` (kursor nad odnośnikiem,
  wypis jasności, zrzut przy zatrzymanym pulsie) — `work/pomiary/etap263/` (odprawa: 310 zmienionych pikseli wokół
  podkreślenia „lotniska Avalon”).

## Etapy 265–266 — kody AfCheat [kod]

- **AfCheat** (AfEngine): AddCheat (0x10038480, lista w kolejności dopisywania), RemoveCheat (0x100384f0), Input
  (0x100383e0) — z WM_CHAR (Dogfighter.exe 0x410c4a, bez „§” 0xa7): tylko litery a–z / A–Z (inne pomijane bez zerowania),
  bufor 32 ostatnich liter, strstr z rozróżnieniem wielkości liter, pierwsza litera trafienia := 0xff, Execute →
  AfCheatCallback::CheatCode(id). Port: `scripts/cheat.gd` (`OaCheat`).
- **Kody:**

| Kod | Gdzie | Skutek | Port |
|---|---|---|---|
| prometheus | ekran wyboru misji / odprawy (0x404c10) | postęp 9 / 9, misja 10, `hidden` (Frontend) | `frontend.gd` (Etap 265) |
| icarus | jw. | wszystkie samoloty (AIRS z AllAircrafts.brf), `hidden` | `frontend.gd` (Etap 265) |
| extra | edytor domu (0x425060) | flaga +0x4bc | `house_editor.gd` (Etap 266) |
| freerotate | edytor domu | flaga +0x4bd — obrót Z / X | `house_editor.gd` (Etap 266) |
| hacker | NfMain, każdy ekran (0x10048750) | konsola pokaż (0.9) / ukryj, `hidden` (Ingame) | tylko dźwięk — konsola → R106 |
| gogates | NfMain, każdy ekran | NfConsole::Execute("quit") — wyjście z gry, `hidden` | `display.gd` (Etap 266) |

- Test: `tests/key_feeder.gd` — `OA_KEYS="czas:CHARS=tekst"` (znaki z polem unicode).

## Etap 267 — R106: konsola NfConsole [kod + pomiar Wine]

- **Otwarcie** (NfMain 0x10044b63…0x10044bd8 → NfConsole::Open 0x1003dbf0): czcionka `Graphics\Fonts\System8.fnt`, bez tekstury
  tła; krok wiersza = GetStringHeight znaków 1…255; przesunięcie `+0x3c` = 1024. Plik System8.fnt **jest** w danych (3036 B;
  w archiwum także system.fnt, system12.fnt) — sprostowanie Etapu 121 (R52: „system*.fnt nie występuje”).
- **Włączanie:** tylko kod „hacker” (NfMain::CheatCode 0x10048750: Activate(0.9) / Deactivate); klawisz DIK 0x29 („`”) przy
  otwartej konsoli zamyka (NfConsole::Input(int, bool) 0x1003e190). Klawisze przy otwartej konsoli nie idą do gry
  (Dogfighter.exe 0x411d23…0x411d3e); znaki WM_CHAR — do AfCheat, zdarzenia 4 NfMain i NfConsole::Input("%c") (0x410c4a…).
- **Render** (0x1003e760) i **wejście** (0x1003dd50), **Execute** (0x1003e1a0) — opis w nagłówku `scripts/console.gd`.
  Pomiar Wine (`work/pomiary/etap267/wine_konsola.png`, 640×480): panel do y ≈ 432, dziennik silnika białą czcionką,
  wiersz „> r” zielonożółty z kursorem-prostokątem; ostatnia litera kodu („r”) trafia do wiersza.
- **Port:** `OaConsole` (warstwa 127 autoloadu `display.gd`), zrzuty `port_konsola.png` (menu), `port_misja.png` (misja —
  tło o połowę ciemniejsze: 141 → 71). [uproszczenia] układ 640×480 zamiast pikseli ekranu w rozdzielczości gry; polecenia —
  tylko obsługiwane przez port (`quit`, w misji `CONSOLE_COMMANDS`), inne → „Error, no such command (%s).”; dziennik —
  komunikaty portu (`OaConsole.output`: „Game paused.”, „Wrote %s.”), nie dziennik silnika; znak wpisany przy otwartej
  konsoli nie trafia już do pól tekstowych GUI (w grze zdarzenie 4 idzie też do GUI).

## Etap 273 — keyboard_reset i zrzut ekranu (R117) [kod]
- Polecenie „keyboard_reset” rejestruje Dogfighter.exe (id 0xf, napis 0x4417ac); obsługa 0x41360c przechodzi wszystkie
  wiązania — 256 klawiszy (+0x4c), 9 przycisków myszy (+0x50) i przyciski joysticka — i woła 0x412380(wiązanie, 0),
  czyli „puszczenie” polecenia. Wołają je: „status” w misji przed oknem ImInfo (0x4131fa) i Esc przed „menu” (0x411d4c).
  Wejście DirectInput przychodzi zdarzeniami, więc trzymany klawisz po resecie nie działa, dopóki nie zostanie puszczony
  i wciśnięty. Port: `Controls.keyboard_reset()` zapamiętuje trzymane wiązania, `held()` je pomija, `reset_tick()` (co
  klatkę misji) zwalnia puszczone; test `tests/keyboard_reset_test.gd` 4/4.
- Zrzut ekranu: GtTga::Save zapisuje bufor, a rampa gamma (SetGammaRamp) działa tylko przy wyświetlaniu — port rysuje
  klatkę zrzutu bez warstwy gamma (`OaDisplay.screenshot`); AlliedMission1: zrzut z gammą 1.25 i bez — identyczne.

## Etap 277 — kolejność pilotów w MmLogin [kod + pomiar Wine]
GadFileListbox::ListFiles (AfEngine 0x1006ebf0) dodaje pliki `user\rosters\*.roster` w kolejności FindFirst / FindNext,
a GadFileEntry dopisuje na początek listy — lista odwrócona względem wyliczania (NTFS: alfabetycznie). W Wine: precell,
oatest5, oatest10; port sortował rosnąco — teraz malejąco bez wielkości liter. Zrzut portu = Wine (2.75 / 255, kursor).
