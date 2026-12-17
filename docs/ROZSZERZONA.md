# OpenAirfix — wersja rozszerzona (plan, od Etapu 278)

## Decyzje (2026-12-02)
- **Classic 1.0 jest zamrożona** w `Wydania/classic-1.0/` (AppImage, źródła, MANIFEST.md z sumami i bazą regresji).
- **Jeden launcher, dwie niezależne gry** (decyzja użytkownika, sprostowanie z Etapu 278): **Classic 1.0** w `classic/godot`
  (kod zamrożony, własna biblioteka GDExtension, piloci i zapisy pod nazwą „OpenAirfix”) i **Rozszerzona** w `godot`
  (rozwijana, nazwa „OpenAirfix Rozszerzona”, osobne dane). Bez wspólnego kodu i bez flag trybu — zmiany Rozszerzonej
  nie dotykają Classic. Wspólne są tylko zasoby skonwertowane z instalacji gracza (dowiązanie `classic/godot/converted`);
  gdy Rozszerzona zmieni format konwersji, dostanie własny katalog zasobów.
- **Bez Wine:** launcher nie uruchamia już oryginału przez Wine (Etap 278).
- **Zakres na start** (użytkownik nie wybrał — przyjęte założenie): obraz i rozdzielczość, bo pozostałe bloki na nich się opierają.

## Zasady
1. **Classic bez nowych funkcji.** Katalog `classic/` nie dostaje rozszerzeń; **wykryte błędy Classic poprawiamy zawsze**
   (decyzja użytkownika 2026-12-02: „zawsze wykryte błędy w wersji Classic poprawiaj”). Kontrola: regresja
   `work/pomiary/etap278/regc/par.sh` daje bazę z MANIFEST.md. Wydanie `Wydania/classic-1.0/` zostaje bez zmian (zamrożony
   stan 1.0); poprawki trafiają do `classic/godot` i do AppImage. Rozszerzona ma własną regresję i testy.
2. **Rozszerzenia oznaczone.** W kodzie oznaczenie `[rozszerzenie]`, w AUDYT osobna tabela E1, E2… (nie mieszać z pozycjami R).
3. **Zasoby.** Nowe zasoby tylko własne albo na wolnej licencji. Zasoby oryginału i ich konwersje zostają lokalnie.
4. **Testy na komputerze użytkownika** (decyzja użytkownika 2026-12-02: „na przyszłość testuj przez MCP na moim PC”):
   gotowe zmiany sprawdzane także w prawdziwym oknie przez narzędzia `openairfix-test` (`port_uruchom` z oknem,
   `gra_zrzut`, `gra_klik` / `gra_klawisze`, `port_zakoncz`) — pulpit KDE, karta graficzna gracza; Xvfb zostaje do szybkich
   testów automatycznych. Pierwsze sprawdzenie: Rozszerzona z `--okno=pelny` → tryb 4, 3440×1440 na ekranie 3440×1440
   (NVIDIA RTX 5090), zrzut `work/test_mcp/zrzuty/zrzut_20261202_210736.png`.
5. **GitHub** (decyzja użytkownika 2026-12-03: „Każdy udany test ląduje na githubie”): po każdej zmianie, której testy
   przeszły, commit i push do https://github.com/homoklikus/OpenAirfix (`main`). Paczka plików: `tools/github/pakiet.sh`
   (te same wykluczenia co `.gitignore`), commit w kopii roboczej w chmurze. Nieudane testy — bez publikacji.

## Kolejność bloków (propozycja)
| Blok | Zakres |
|---|---|
| E1 | ✅ Etap 278: dwie gry w launcherze (classic/godot, godot), Wine usunięty |
| E2 | ✅ Etap 279: 16:9 i 21:9 (cel 3440×1440) — obraz misji Hor+ (pionowy kąt z 4:3, było od Etapu 142), HUD w środkowym 16:9 albo na całą szerokość (opcja), skala interfejsu h/480; nowe: pasy boczne pokoju malowania, edytora domu i ekranów ładowania wypełnione przedłużeniem blatu (OaSideFill) zamiast czerni / kopii ekranu |
| E3 | ✅ Etap 280: ekran Opcje → Obraz: filtrowanie anizotropowe (wył. / 2–16×), rozdzielczość renderowania 3D 50–200% (powyżej 100% supersampling), wygładzanie krawędzi przezroczystych (alpha to coverage z MSAA); MSAA do 8× już było |
| E4 | ✅ Etap 281: ekran Opcje → Sterowanie…: lot myszą jako opcja (przechwytywanie kursora, martwa strefa, czułość, odwrócenie), pady (profil auto / joystick / pad — baza SDL Godota; spusty = gaz, Start = Esc, A / B / krzyżak w menu), przypisywanie i odwracanie osi, martwa strefa joysticka, podgląd osi |
| E5 | ✅ Etapy 282–284: oświetlenie obiektów w pikselach, cień pojazdu z sylwetki modelu, poświata, gęstość efektów ×1–3 (własne losowanie), miękkie cząstki, poprawka anizotropii, światła efektów na ścianach w pikselach |
| E6 | ✅ Etap 284: „Misja pojedyncza” (S w menu: wszystkie misje obu stron i wszystkie samoloty, bez zapisu profilu), boty u serwera gry sieciowej (rozsyłane jak samoloty bez gracza), maks. graczy serwera 2–16 w oknie pojedynku, tryb „Ostatni w powietrzu” (życia 1 / 3 / 5 / 10) |
| E7 | ✅ Etapy 285–288 (bez własnych zasobów — przełożone, decyzja użytkownika 2026-12-02): generator poziomów pojedynku z domów gry (285), generowane misje z celami i skryptem AFS, klawisz G (286), dom złożony z pokoi domów gry połączonych korytarzami przez drzwi (287), korytarze z komorą (288) |
| E8 | ✅ Etapy 289–293 (zamknięte na razie, decyzja użytkownika 2026-12-02). Etap 289: śmigłowiec Sikorsky R-4 Hoverfly — własny model z Blendera w stylu plastikowego modelu, tryb lotu śmigłowca w OaAircraft, rejestr maszyn Rozszerzonej, wybór w oknie gracza. Etap 290: pilot AI śmigłowca (boty pojedynku, wrogowie misji z generatora), własne dźwięki wirnika. Etap 291: śmigłowiec Osi Flettner Fl 282 Kolibri (dwa przeplatające się wirniki). Etap 292: kamuflaże, naklejki, pokój malowania i ikona HUD dla nowych maszyn. Etap 293: współczesny odrzutowiec General Dynamics F-16 Fighting Falcon (model, kamuflaże z polską szachownicą, dźwięk silnika odrzutowego). Na później: kolejne maszyny z epoki i współczesne |
| E9 | 🔶 Etap 294: hala basenu (własny pokój z Blendera, kolizja z wodą, światła, radar), generator: „basen” i „dom z basenem”. Etap 295: drugi basen — „basen tropikalny” wg grafiki użytkownika (bez lin torowych), poprawka sufitów i powłoka hal. Dalej: obiekty interaktywne, misja. — Kryty basen — nowe pomieszczenie do grania: własna geometria pokoju z portalami i BSP kolizji (woda w niecce — fizyka „w wodzie” jak w wannie / ogrodzie), oświetlenie pokoju, obiekty interaktywne (trampolina, zjeżdżalnia, piłki), poziom do pojedynku i misja; podstawa pod własne zasoby generatora E7 |

## Etap 279 — E2: ekrany panoramiczne
- Stan zastany (Etapy 59, 142, 162): obraz misji Hor+ — `KEEP_HEIGHT`, pionowy kąt 2·atan(0.75) = 73.74° (90° w poziomie
  przy 4:3, więcej przy 16:9 / 21:9); HUD w pikselach 640×480 skalowany h/480 (1440p → 3×) w środkowym 16:9 albo na całą
  szerokość (Opcje → „HUD na ekranach panoramicznych”); okna AfWindow i ekrany 640×480 dopasowane z zachowaniem proporcji.
- Nowe: `scripts/side_fill.gd` (`OaSideFill`) — shader na teksturze ekranu wypełnia pasy (boczne przy 16:9 / 21:9,
  górny i dolny przy 5:4) pasem 12 px krawędzi obrazu rozciągniętym na szerokość pasa, przyciemnionym ku krawędzi okna
  (0.62 → 0.30); rysowanie przez RenderingServer — działa też w trakcie wczytywania misji. Użyte w pokoju malowania,
  edytorze domu, ekranie ładowania frontendu (zamiast powiększonej kopii ekranu z tekstem) i `OaLoading`.
- Sprawdzone zrzutami 3440×1440, 1920×1080, 1280×1024 (`work/pomiary/etap279/`); regresja 4 misji = baza, edytor 0 błędów,
  piloci 24/24. Classic bez zmian.

## Etap 280 — E3: jakość obrazu
- `OaDisplay` (display.gd): ustawienia `anizotropia` (0, 2, 4, 8, 16; domyślnie 8), `skala_3d` (0.5–2.0, skalowanie
  dwuliniowe — jedyne w rendererze Compatibility), `krawedzie_alfa` (alpha to coverage); `apply_viewport` (okno gry:
  anizotropia + skala 3D; podglądy SubViewport: anizotropia + MSAA), `apply_mesh` (BaseMaterial3D: filtr z mipmapami
  i anizotropią, alpha to coverage dla progu alfy). Autoload `DisplayHub` stosuje je do każdego dodanego węzła
  (`node_added`) — także obiektów tworzonych w trakcie gry.
- Shadery własne (obiekty, pokój malowania, rzutniki, mapa światła): próbnik `filter_linear_mipmap_anisotropic`;
  przy „Anizotropia: wył.” shader obiektów dostaje zwykły filtr (od następnego wczytania).
- Ustawienie projektu Rozszerzonej: anizotropia 16× (górna granica).
- Ekran „Obraz” (frontend): przyciski Anizotropia, Rozdzielczość 3D, Krawędzie alfa; znak „×” zastąpiony „x” (brak w
  czcionce gry — wcześniej kwadrat).
- Weryfikacja: supersampling (200%) wygładza krawędzie (zrzuty `work/pomiary/etap280/`); filtrowania anizotropowego
  nie da się sprawdzić w tej maszynie — programowy llvmpipe daje obraz identyczny co do bajtu z filtrem i bez
  (`tests/aniso_probe.gd`); kod używa właściwego API Godota (Viewport.anisotropic_filtering_level, TEXTURE_FILTER_*
  _ANISOTROPIC). Do sprawdzenia na karcie graficznej użytkownika.
  **Sprostowanie (Etap 283):** w rendererze Compatibility poziom próbników bierze się z ustawienia projektu
  `rendering/textures/default_filters/anisotropic_filtering_level` (czytanego przy starcie), nie z Viewport — dlatego
  sonda nie widziała różnicy. Na programowym llvmpipe próbniki anizotropowe shaderów portu przy poziomie 8× / 16× dają spadek z ok. 9 do 1 klatki/s (Classic bez wskazówek anizotropii w shaderach — bez spadku); na karcie graficznej koszt pomijalny. Opcja zapisuje teraz poziom do pliku
  nadpisań projektu `user://ustawienia_startowe.cfg` (`application/config/project_settings_override`), działa od
  następnego uruchomienia (opis „po restarcie”); domyślnie 8× (poziom 3).
- `classic/godot/tests` — kopia testów z chwili zamrożenia (haki testowe OA_KEYS / OA_SHOTS wczytują `tests/key_feeder.gd`);
  nie trafia do AppImage.
- Regresja 4 misji = baza; edytor 0 błędów, opcje 18/18, ustawienia gracza 0 błędów.

## Etap 281 — E4: sterowanie
- Oryginał nie miał lotu myszą (tylko klawiatura i joystick DirectInput z osiami X / Y / Z, martwą strefą 20/255 —
  0x41207b — i przyciskami jbuttonN). Lot myszą z prototypu zostaje jako opcja (domyślnie wyłączony).
- `Controls` (controls.gd), cfg `[sterowanie]`: `profil` (auto / joystick / pad), `os_przechylenie`, `os_wysokosc`
  (−1 = z profilu, 0–7), `os_gaz` (−1 z profilu, −2 brak, 0–7), `odwroc_*`, `martwa_strefa` (0 / 10 / 20 / 30 / 50;
  20 = oryginał), `przechwyc_mysz`; MouseInvert dalej w user.ini. Martwa strefa „drążka” myszy 5% wychylenia.
- Profil „auto”: pad rozpoznany przez bazę SDL Godota (`Input.is_joy_known`) → układ pada, inaczej joystick jak
  w oryginale. W układzie pada: lewa gałka steruje, spusty zmieniają gaz jak +thrustinc / +thrustdec (prawy +, lewy −),
  oś bezwzględnego gazu tylko po przypisaniu.
- Przyciski pada w menu (`OaDisplay._pad_button`): Start = Esc zawsze; A = Enter, B = Esc, Back = Tab, krzyżak =
  strzałki, gdy scena zgłasza menu (`pad_menu_active`: misja — menu pauzy, wynik, okno informacji; frontend — zawsze,
  oprócz wiersza Opcji czekającego na przycisk). W locie przyciski zostają przy wiązaniach jbuttonN z user.ini.
- Lot myszą: kursor przechwycony (`MOUSE_MODE_CAPTURED`) w locie, zwalniany w menu pauzy, oknie informacji, konsoli,
  po wyniku i przy wyjściu ze sceny (diagnostyka `OA_E281_LOG`).
- Ekran „Sterowanie…” (frontend, z Opcji; klawisz K): stan urządzenia, ustawienia, podgląd osi na żywo z paskami,
  13 przycisków. Zrzut `work/pomiary/etap281/ctl.png`.
- `tests/controls_e4_test.gd`: 15 sprawdzeń (martwe strefy, odwrócenie, gaz „brak” / spusty, profile, zapis / odczyt,
  zamiana przycisków pada na klawisze) — 0 błędów. Bez fizycznego pada w tej maszynie: osie pada i baza SDL do
  sprawdzenia u użytkownika.
- Regresja 4 misji = baza; opcje 18/18, piloci 24/24. Classic bez zmian.

## Etap 282 — E5 (część 1): oświetlenie i cienie
- Plan uzupełniony (prośba użytkownika): E8 nowe samoloty (z epoki, współczesne, śmigłowce), E9 kryty basen jako nowe
  pomieszczenie, w E6 tryb „Misja pojedyncza” (oryginał ma tylko dwie kampanie z powtarzaniem odblokowanych misji
  i pojedynek sieciowy; pojedynek z botami bez sieci to projekt własny portu).
- **Oświetlenie w pikselach** (`OaDisplay.pixel_light`, cfg `oswietlenie_pikseli`, domyślnie tak): shader obiektów
  `obj_vertex_light` z wariantem OA_PIXEL — ten sam wzór CcLight::LitPoint i jasności Cc liczony w każdym pikselu
  (położenie i normalna interpolowane); oryginał liczy w wierzchołkach (Gouraud). Działa od następnego wczytania.
- **Cień z sylwetki** (`silhouette_shadow`, cfg `cien_sylwetki`, domyślnie tak): rzutnik pokoju z kodu AfVehicle
  (kierunek z sumy świateł, osie, półwymiary, głębokość — Etap 144) zostaje, zamiast stałej tekstury `<typ>shadow`
  (64×64, sylwetka z góry obracana tylko za kursem) tekstura z SubViewport — kamera ortogonalna wzdłuż osi rzutnika
  widzi tylko siatki pojazdów (warstwa 20); cień przechyla się z samolotem. Widoki tylko dla pojazdów z widocznym cieniem.
- **Poświata** (`glow`, cfg `poswiata`, domyślnie nie): glow Environment misji, próg 0.8 (obraz LDR).
- Ekran „Obraz”: przyciski Oświetlenie, Cienie, Poświata; okno 430 px.
- Zrzuty `work/pomiary/etap282/` (`por_cien.png` — cień oryginalny / z sylwetki, `por_glow.png`, `obraz.png`).
- Regresja 4 misji = baza (cienie bez okna pomijane jak dotąd — rozgrywka bez zmian), opcje 18/18. Classic bez zmian.

## Etap 283 — E5 (część 2): efekty
- **Gęstość efektów** (`OaDisplay.effects_density` 1 / 2 / 3, cfg `gestosc_efektow`, domyślnie 2): gromady cząstek
  NfParticle (`cluster_new`) dostają cząstki dodatkowe w osobnej liście `xparts`, losowane własnym generatorem
  (`_xrng`) — ciąg MSVCRT rand() rozgrywki (OaRand) i czas życia gromady bez zmian (cząstki dodatkowe znikają z końcem
  gromady). Tylko gromady ze sprite'ami (dym, ogony, odpryski); odłamki i wybuch wielokrotny bez zmian.
- **Miękkie cząstki** (`soft_particles`, cfg `miekkie_czastki`, domyślnie tak): sprite'y obu trybów mieszania zanikają
  przy wejściu w geometrię (głębia sceny z `hint_depth_texture`, NDC = 2·d − 1 w Compatibility, zakres 0.4·rozmiar).
- **Poprawka anizotropii** (sprostowanie Etapu 280, wyżej) — znaleziona przy testach z oknem: misje pod Xvfb szły
  1 klatkę/s.
- Ekran „Obraz”: przyciski Gęstość efektów, Miękkie cząstki; wiersze opisu co 20 px, przyciski co 36 px.
- `tests/effects_e5_test.gd` — 7/7 (liczba cząstek dodatkowych, ten sam ciąg OaRand i czas życia gromady przy ×1 i ×3,
  sprzątanie, kod shadera). Regresja 4 misji = baza przy gęstości ×3; opcje 18/18. Classic bez zmian.

## Etap 284 — koniec E5 i E6: rozgrywka
- **Światła efektów w pikselach** (`OaDisplay.pixel_fx_lights`, cfg `swiatla_efektow_pikseli`, domyślnie tak):
  `OaLightMapLight` z tą samą siatką warstwy (wielokąty pokoju w zasięgu, tylne ściany odrzucone), ale zamiast mapy
  af_lightmap (tarcza w płaszczyźnie wielokąta, alfa 1 − sin(d/R) stała na wielokącie) wzór CcLight::LitPoint w każdym
  pikselu: k = (d·N)/|d| · (R − |d|)/R, normalna z pochodnych położenia; mieszanie trybu 1 bez zmian. Zrzuty ognia
  w kominku AxM5 `work/pomiary/etap284/por_swiatla.png` (jasność paleniska 84.8 / 86.7 — zbliżona do mapy).
- **Misja pojedyncza** (klawisz S w menu głównym, napis na dole menu): ekran wyboru misji z wszystkimi misjami obu
  stron (Tab — strona, numer zostaje) i wszystkimi samolotami (AllAircrafts.brf jak kod „icarus”); misja z `--single`
  — wynik bez zapisu profilu (md5 profilu bez zmian po AM1), bez napisów końcowych; po misji powrót do tego samego
  wyboru. Oryginał ma tylko kampanie (misje 1…postęp + 1, kody „prometheus” / „icarus” tylko w pamięci) i pojedynek.
- **Boty u serwera gry sieciowej** (okno pojedynku: Gra sieciowa = serwer, Boty 0–7; `--bots=N` tylko jawnie — okno
  MmMultiplayer bez botów jak oryginał): boty serwera rozsyłane klientom jak samoloty bez gracza (0x89, uid 0xfe…,
  Etap 200), bez zdarzeń gracza (nazwa / typ) — test port↔port: klient widzi boty AcBlackWidow i AcSpitfire, 0 błędów.
- **Maks. graczy** serwera z okna pojedynku: 2 / 4 / 6 / 8 / 12 / 16 (`--net-max`; dotąd tylko z okna MmMultiplayer).
  Zgodność klienta oryginału powyżej 8 graczy niesprawdzona.
- **Tryb „Ostatni w powietrzu”** (`--lives=N`, okno pojedynku: Życia 1 / 3 / 5 / 10): po N zestrzeleniach gracz odpada
  („%s odpada.” — też do klientów), bot nie wraca, serwer nie odpowiada na 0x17; koniec, gdy w powietrzu został
  najwyżej jeden („Ostatni w powietrzu: …”, klient kończy grę na tym komunikacie); nowa runda serwera — życia od nowa.
  Testy: bez sieci (2 boty, życia 1 — „Bot 2 odpada”), sieć (życia 1 — koniec po pierwszym zestrzeleniu, nowe rundy).
- Regresja 4 misji = baza; test sieci Etapu 210 bez botów — 10 zestrzeleń, limit, nowa runda jak dotąd; opcje 18/18,
  piloci 24/24, testy E4 / E5 0 błędów. Classic bez zmian.

## Etap 285 — E7 (część 1): generator poziomów pojedynku
- `scripts/level_gen.gd` (`OaLevelGen`): poziom użytkownika jak z edytora domu (.level + .afs w user://Save/Levels,
  `OaHouseLevel.save`) — gra wczytuje go jak poziomy z User\Save\Levels (pojedynek z botami, serwer gry sieciowej,
  pobieranie przez klientów jak w Etapie 210). Świat losowy z domów pojedynku df_1…9.
- Miejsca na geometrii kolizji pokoi (`converted/collision/df_N.json` — statyczne BSP + obiekty z kolizją, układ
  Godota; w .level układ gry, z = −z). Promienie PhysicsServer3D w osobnej przestrzeni: punkt na poziomym trójkącie,
  wnętrze (sufit nad punktem, ≥ 6 z 8 promieni poziomych trafia ściany), wolne miejsce (prześwit w górę, promienie
  poziome na dwóch wysokościach), odstępy między miejscami.
- Rozstawienie z katalogu używanego przez poziomy z gry: HeYellow (4–6 miejsc startu), Pu* (8–14 znajdziek, 0.3–2.5 j.
  nad podłogą — znajdźki nie spadają), Ia* (3–8 przedmiotów do rozbicia), trudność średnia / trudna: działka Gu*
  (GuM20AA, GuGunEmplacement, GuSWS43), trudna: 1–2 samoloty AI. RandomNumberGenerator z ziarnem — ten sam dom i ziarno
  dają ten sam plik; ciąg rozgrywki nietknięty.
- Okno pojedynku (B): wiersz „Generator poziomów” — lewa połowa przycisku zmienia trudność (łatwy / średni / trudny),
  prawa generuje nowy poziom (dom i ziarno z zegara, nazwa Gen_df_N_ziarno) i od razu go wybiera. Okno 400 px.
- `tests/level_gen_test.gd`: 9 domów × 2 ziarna — co najmniej 2 miejsca startu i 4 znajdźki, plik czytelny, powtarzalny
  (0 błędów, 0.3 s). Pojedynek z 3 botami na 4 wygenerowanych poziomach (90 s): 0 błędów skryptu AFS i GDScript, boty
  się pojawiają, walczą i niszczą działka; zrzuty `work/pomiary/etap285/`.
- Regresja AM1 / AxM2 = baza, opcje 18/18. Classic bez zmian.

## Etap 286 — E7 (część 2): generowane misje z celami
- `OaLevelGen.generate_mission(świat, ziarno, trudność, nazwa, samolot gracza)`: poziom jak w części 1 (jedno miejsce
  startu HeYellow) i skrypt misji `<nazwa>_misja.afs` w user://Save/Levels, zbudowany jak misje kampanii:
  `#include "<nazwa>.afs"` (LevelData z SetupLevelData poziomu) + obiekt misji `inherit LevelData` z SetupServer,
  Spawned i akcjami. Tylko funkcje AFS używane przez misje z gry: Console("spawn"), SetTeam, TriggerKilled(""),
  TriggerSquadKilled, TriggerPickedup, LoadType, CreatePickup, Message, MissionSuccess / MissionFail.
- Cele (losowo 2 z 3, trudna — wszystkie): **stanowiska** Gu* (eskadra 10, drużyna Luftwaffe, `TriggerSquadKilled(10,
  TEAM_LW)`), **samoloty** Ac* AI (eskadra 20, inne niż samolot gracza, bez pozostawania w pokoju), **przedmioty**
  PuPlans / PuKit / PuPaint / PuGlue / PuSchem (2–4, każdy innego typu, `CreatePickup` w miejscach HeGreen Item1…N).
  Liczba i agresja wrogów rośnie z trudnością; wrogowie i przedmioty co najmniej 6 j. od startu. Do tego 3–6 znajdziek
  pomocniczych (naprawa, amunicja, paliwo, rakiety) i 3–6 przedmiotów do rozbicia. Sukces: wszystkie wybrane cele
  (komunikat 1003 „Misja wygrana.” z pakietu języka); porażka: zestrzelenie gracza (1004).
- Komunikaty celów mają numery 9901–9924 (nie ma ich w pakietach języka). Skrypt jest ASCII z tekstem angielskim (AFS
  czyta bajty jako cp1252 — bez polskich liter), tłumaczenia z polskimi znakami w `<nazwa>_teksty.json`
  ({"Polski": …, "English": …}); `mission_game.gd` dokłada je do tekstów pakietu wybranego języka.
- `mission_game.gd`: argument `--usermission=<nazwa>` — skrypt z user://Save/Levels (katalog bezwzględny czytany
  z dysku, jak poziomy edytora domu), tryb misji pojedynczej (profil pilota bez zmian, bez napisów końcowych).
  Test: `OA_KILL_TEAM="drużyna@s"` (gracz niszczy wszystkich aktorów drużyny), `--pickup=` przyjmuje listę „A,B@s”.
- Menu główne: klawisz **G** — misja z generatora (losowy dom, ziarno z zegara, trudność i samolot z okna pojedynku),
  start z ekranem ładowania; podpowiedź u dołu menu.
- `tests/mission_gen_test.gd`: 9 domów × 2 ziarna × 3 trudności = 54 misje — cele rozstawione (na trudnej wszystkie 3),
  powtarzalność skryptu i poziomu, zapis i kompilacja skryptu z #include kompilatorem AFS bez diagnostyk (0 błędów).
  Przejście bez okna: misja z 3 celami — zniszczenie wrogów i zebranie przedmiotów → „MISJA ZAKOŃCZONA SUKCESEM”;
  pod Xvfb z menu (G): start misji, komunikaty celów po polsku; zrzuty `work/pomiary/etap286/`.
- Poprawka: kopia zapasowa skryptów w `godot/tools/e286pre` podmieniła klasę `OaLevelGen` w pamięci podręcznej klas
  (dwa pliki z tym samym class_name) — kopie przeniesione do `tools/e286pre` poza projektem Godota; `mission_game.gd`
  nie odwołuje się do `OaLevelGen` (cykl wczytywania skryptów), ścieżki liczy z `OaHouseLevel.SAVE_DIR`.
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza, testy E4 / E5 / generatora, opcje 18/18, piloci 24/24, test sieci bez zmian.
  Classic bez zmian.

## Etap 287 — E7 (część 3): dom złożony z pokoi
- `scripts/composite_world.gd` (`OaCompositeWorld`): nowy układ domu z pokoi domów gry. Jednostka = pokój ze swojego
  domu (13 pokoi wewnętrznych; źródło — dom, w którym pokój ma najwięcej drzwi), razem z pokojami połączonymi
  poziomymi portalami (klatka schodowa hol ↔ piętro, strych), żeby otwory schodów nie wymagały zaślepek.
- Drzwi = pionowy portal z podłogą pokoju najwyżej 1 j. pod dolną krawędzią (sprawdzenie trójkątami poziomymi 1 j.
  w głąb pokoju) i wysokością ≥ 3 j.; okna zostają zamknięte. Jednostki dokładane drzewem: wolne drzwi postawionej
  jednostki + drzwi nowej, obrót wokół Y tak, żeby portale patrzyły na siebie, dolne krawędzie na jednej wysokości,
  odstęp 5–10 j. (dłuższy, gdy się nie mieści); prostopadłościany pokoi i korytarzy nie mogą zachodzić. Najpierw
  jednostki z ≥ 2 drzwiami (hol, salon, jadalnia, strych), na końcu pokoje z jednymi drzwiami.
- Korytarz = nowy pokój kolizji: 4 ściany od prostokąta portalu A do prostokąta portalu B (iloczyn krawędzi na zewnątrz
  jak w danych gry — sprawdzone na podłodze i suficie kuchni df_1) i wielokąty obu portali z indeksami pokoi.
  Obraz: tapeta, podłoga i sufit z siatek „wall* / floor* / ceiling*” pokoju A, UV wzdłuż korytarza (pasy tapety
  pionowo), kolor wierzchołków 0.5.
- Zamknięte portale: w kolizji wielokąt portalu staje się ścianą (tylko kopia z normalną na zewnątrz pokoju), w obrazie
  zaślepka z tapetą pokoju. Obiekty z własnym BSP (okna, rolety, drzwi, klamki) w domu złożonym są stałymi ścianami bez
  działania (brak INS3 / IAOB); drzwi i klamki przy połączonych portalach oraz warianty „dark” lamp — pominięte.
- Zapis `user://Save/Levels/<nazwa>_dom.json` (kolizja jak converted/collision, części z przekształceniami, korytarze,
  zaślepki); świat poziomu „User\Gen\<nazwa>.cwld”. Gra: `OaHouseLevel.build_scene` buduje dom z części (siatki
  domów źródłowych z `extras.room` → nowe nazwy pokoi r<N>_<pokój>), `mission_game.gd` — kolizja, portale routera AI
  i malowania (z danych domu, przekształcone; korytarz — oś = normalna portalu), światła pokoi z plików CCF domów
  źródłowych, zarysy radaru z plików .world (+ krawędzie korytarzy, jedno piętro). Generator poziomów i misji
  (`OaLevelGen.compose_world`, `_load` z danych domu złożonego).
- Okno pojedynku: wiersz „Generator (dom z gry / dom złożony)” — lewa połowa przełącza łatwy / średni / trudny, potem
  to samo z domem złożonym (2 / 3 / 4 jednostki); misja z klawisza G używa tego samego ustawienia. Dom złożony tylko bez
  sieci (plik domu nie jest przesyłany — komunikat przy serwerze); edytor domu go nie otwiera.
- `tests/composite_world_test.gd`: 8 domów (spójność portali — indeksy, symetria, korytarz z dwoma portalami;
  powtarzalność; siatki wszystkich pokoi) + 3 poziomy i misje na domach złożonych (kompilacja skryptu AFS) — 0 błędów.
  Misja na domu złożonym przechodzi do „MISJA ZAKOŃCZONA SUKCESEM”; pojedynek z 3 botami 150 s: boty przelatują
  korytarzami między pokojami, zniszczenia działek; przejścia przez ścianę 2–6 na 150 s (domy pojedynku: 1–2) — część
  w wąskich korytarzach (szerokość drzwi), do poprawy szerszymi korytarzami. Zrzuty `work/pomiary/etap287/`
  (`kor_wnetrze.png`, `pokoj_wejscie.png`, `okno_b.png`).
- Poprawki po drodze: okna jako przejścia (szyba z własnym BSP zamykała korytarz) → tylko drzwi; obiekty z własnym BSP
  nie były w kolizji (bot wyleciał przez okno łazienki); oś portali routera była pionowa.
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza (światła i radar z refaktoryzacji identyczne), testy E4 / E5 / generatorów,
  opcje 18/18, piloci 24/24, test sieci bez zmian. Classic bez zmian.

## Etap 288 — koniec E7: korytarze z komorą
- Decyzja użytkownika (2026-12-02): własne zasoby później; po zakończeniu etapu przechodzimy do następnego bloku.
- Korytarz domu złożonego ma przekroje: drzwi A, drzwi A + 0.8 j. (szyjka), komora od 2.5 j. do L − 2.5 j. (szerokość
  ≥ 9 j. i ≥ szersze drzwi + 4 j., wysokość wyższych drzwi + 3 j., podłoga na poziomie drzwi), szyjka B, drzwi B; między
  przekrojami cztery ściany (lejek). Odstęp pokoi 8–14 j. (wcześniej 5–10 j.).
- Komora nie może przecinać geometrii pokoi A i B — test trójkątów statycznych (prostopadłościan trójkąta i strony
  płaszczyzny względem narożników komory) zamiast prostopadłościanów pokoi, które dla holi z piętrem obejmowały
  przestrzeń przed drzwiami (domy z holem się nie składały).
- Radar: krawędzie podłogi korytarza po odcinkach; obraz — materiały jak w Etapie 287 (podłoga / ściany / sufit).
- Test `composite_world_test` 11/11; pojedynek 3 boty / 150 s na dwóch domach: 3 + 3 przejścia przez ścianę, w korytarzach
  po jednym (szyjka przy krawędzi drzwi) — wcześniej 2–6, w korytarzach 1–2; zrzut komory `work/pomiary/etap288/komora.png`.
- Regresja AM1 / AxM2 = baza, testy generatorów 0 błędów. Classic bez zmian.

## Etap 289 — E8 (część 1): pierwszy śmigłowiec
- Decyzja użytkownika (2026-12-02): w E8 własne modele w Blenderze, zaczynamy od śmigłowców, w stylu plastikowych
  modeli jak oryginalne samoloty.
- Narzędzie: Blender 5.3 jako moduł Pythona `bpy` (PyPI, wydawca Blender Foundation, GPL-3.0) w środowisku chmurowym —
  serwer download.blender.org jest poza listą dozwolonych hostów w obu środowiskach. Modele budowane skryptami
  `tools/modele/` (`hoverfly.py` — geometria, `tekstury.py` — tekstury PIL, `podglad.py` — podgląd Cycles), wynik
  `godot/assets/rozszerzenie/modele/AcHoverfly.glb` (zasób własny, w repozytorium; AppImage kopiuje `assets`).
- Model AcHoverfly (wzór: Sikorsky R-4 „Hoverfly”, 1943): skala samolotów gry (wirnik ⌀ 0.52 j., długość 0.46 j.),
  kabina z oszkleniem i pilotem, belka ogonowa z płótna, żaluzje silnika, trójłopatowy wirnik z żółtymi końcówkami
  i tarczą rozmycia, wirnik ogonowy, podwozie na zastrzałach, kalkomanie gwiazdy z belkami; farba oliwkowa z liniami
  paneli i nitami, materiały z `ccf_color1` = 0.25 jak samoloty gry. Węzły: „rotor” (rotor1 / rotor2), „rotor_tail”,
  „pilot”, „canopyout”, punkty broni jak w modelach gry (mgun / cannon / rocket / bomb _left0 / _right0, special0).
  Podgląd `work/pomiary/etap289/podglad_blender*.png`.
- Tryb lotu `OaAircraft.heli` (C++, [rozszerzenie]): wirnik ciągnie wzdłuż osi „góra” (2·g·m·rpm·prędkość typu —
  zawis przy obrotach 0.5, rozruch i obroty jak silnik samolotu), ster wysokości pochyla tarczę (lot w przód / tył),
  lotki obracają wokół pionu z lekkim przechyłem, moment prostujący jak wahadło (równowaga ≈ 33–37° pochylenia),
  tłumienie w układzie świata (poziomo 0.995, pionowo 0.99 na krok), na ziemi hamowanie obrotu. Zderzenia, sondy
  podłoża, woda, paliwo, zestrzelenie — wspólne z samolotem. Model samolotu bez zmian (gałąź `else`).
- `scripts/ext_aircraft.gd` (`OaExtAircraft`): rejestr maszyn Rozszerzonej (nazwa, parametry jak typeCreate,
  paliwo, tryb śmigłowca, paski statystyk); `mission_game` — model z `assets`, typ z rejestru; `OaProps` — wirniki
  (oś pionowa 40 rad/s, ogonowy oś x 160 rad/s, łopaty / tarcza jak śmigła); okno ustawień gracza — nazwa, paski,
  podgląd (łopaty bez tarczy); pojedynek — maszyny Rozszerzonej na liście gracza tylko bez sieci, boty bez zmian;
  okno pojedynku (wiersz Model) i misja z generatora — AcHoverfly do wyboru.
- `tests/key_feeder.gd`: „DOWN=klawisz” / „UP=klawisz” (przytrzymanie).
- Testy: `tests/heli_e8_test.gd` 9/9 (zawis, wznoszenie 0.27 j./s przy 0.7, lot w przód 0.5 j./s przy pochyleniu 33°,
  samopoziomowanie, obrót 45° / 2 s, zestrzelony spada, rejestr, węzły modelu, obrót wirników). W grze (pojedynek,
  salon df_1): start silnika, oderwanie po rozruchu, wznoszenie i lot w przód klawiszami; zrzuty
  `work/pomiary/etap289/` (`okno.png` — wybór w oknie gracza, `zawis.png` — start z tarczą wirnika).
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza, testy E4 / E5 / generatorów, opcje 18/18, piloci 24/24. Classic bez zmian.
- Dalej: AI śmigłowca (boty), dźwięk wirnika (własny), drugi śmigłowiec (oś: Flettner Fl 282 / Focke-Achgelis),
  kamuflaże i naklejki dla nowych maszyn.

## Etap 290 — E8 (część 2): AI śmigłowca i dźwięk wirnika
- `scripts/heli_ai.gd` (`OaHeliAI`, projekt własny): pilot AI śmigłowca z interfejsem AirAI (goto_pos, trasy z AFS,
  set_weapon_property, ctl, bursts) — `create_actor` daje go maszynom z `heli`. Myślenie co 0.1 s: cel ze skryptu,
  inaczej najbliższy widoczny wróg w 12 j., bez takiego — najbliższy samolot wroga (dolot przez pokoje routerem
  samolotów AI, chyba że AISetStayRoom); wysokość celu (broń strzela poziomo), co najmniej 0.7 j. (przy celu 0.3 j.)
  nad podłogą i 0.5 j. pod sufitem; gaz 0.5 + 0.35·Δy − 0.4·v_y; obrót lotkami do celu; prędkość zadana
  0.4·odległość ≤ 0.9 j./s, zawis bliżej niż 3 j. od celu; przeszkoda 2 j. przed nosem — wznoszenie, po 2 s obrót;
  ogień serią 0.3 s przy celu na wprost (cos ≥ 0.97, różnica wysokości < 0.6 j., ≤ 10 j., linia wolna).
  Diagnostyka `OA_HELI_DBG`.
- Pojedynek bez sieci: boty losują także maszyny Rozszerzonej (`player_list`); serwer gry sieciowej — tylko samoloty
  gry. Test `OA_DF_BOT_TYPE=<typ>` (co drugi bot). Generator poziomów i misji: AcHoverfly wśród samolotów AI.
- Dźwięki wirnika (zasób własny, syntezowany: `tools/modele/wirnik.py`, numpy): engineon / engineidle (pętle —
  uderzenia łopat 18 / 9 na s, buczenie silnika 95 / 60 Hz), enginestart / enginestop (4 s, narastanie / wygaszanie)
  w `godot/assets/rozszerzenie/dzwieki/AcHoverfly/`; `OaSound.model_dirs` dla maszyn Rozszerzonej najpierw własny
  katalog, potem wspólne próbki samolotów gry (engineturn, enginedive); `stream` czyta `res://` z pliku projektu.
- Testy: `heli_e8_test` 11/11 (+ dźwięki, pilot AI). Pojedynek 4 boty (2 śmigłowce) 120 s, 3 ziarna: śmigłowce
  latają przez pokoje i zestrzeliwują (Bot 1: 2, Bot 3: 2 i 5 zestrzeleń), przejścia przez ścianę 0–1; misja
  z generatora z wrogim śmigłowcem AI — 0 błędów.
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza, testy E4 / E5 / generatorów, opcje 18/18, piloci 24/24, test sieci bez
  zmian. Classic bez zmian.

## Etap 291 — E8 (część 3): śmigłowiec Osi Flettner Fl 282 Kolibri
- Model `godot/assets/rozszerzenie/modele/AcKolibri.glb` (zasób własny, Blender bpy: `tools/modele/kolibri.py`;
  wspólne funkcje skryptów modeli wydzielone do `tools/modele/modele_lib.py`; tekstury `tools/modele/tekstury.py` —
  kamuflaż RLM 70/71 w plamy „splinter”, spód RLM 65, wnętrze kabiny, krzyż belkowy jako kalkomania z przezroczystością;
  swastyki na stateczniku pominięte). Skala jak AcHoverfly (≈0.045 j./m): gondola z otwartą kabiną i pilotem, osłona
  silnika gwiazdowego z żebrami cylindrów, belka ogonowa, duży statecznik pionowy i poziomy, podwozie trójkołowe,
  dwa maszty z wirnikami 2-łopatowymi pochylonymi 12° na zewnątrz i 6° do przodu, łopaty prawego przesunięte o 90°.
  Węzły: `rotor` (rotor1 łopaty, rotor2 tarcza), `rotor_b` (rotor_b1 / rotor_b2), `pilot`, `canopyout` (owiewka),
  punkty broni jak w modelach gry; bez śmigła ogonowego. Podgląd: `work/pomiary/etap291/kolibri_podglad.png`.
- `OaProps.setup`: oś wirnika nośnego = oś y węzła `rotor` (dotąd stała pionowa — dla Hoverfly bez zmian, węzeł bez
  obrotu); nowy węzeł `rotor_b` — drugi wirnik nośny, oś z węzła, obrót w przeciwną stronę (k = −40).
- Rejestr `OaExtAircraft`: „AcKolibri” (Flettner Fl 282 Kolibri, heli, params [100, 120, 70, 60, 1], paliwo 80; paski:
  prędkość 1, sterowność 4, paliwo 1, pancerz 1) — lżejszy i zwrotniejszy od Hoverfly, mniej paliwa i wytrzymałości;
  lot tym samym trybem `OaAircraft.heli` (fizyka bez zmian), AI `OaHeliAI`. Lista maszyn okna gracza (dogfight),
  frontend `DF_AIRCRAFT`, generator `OaLevelGen.AIRCRAFT`. Okno ustawień chowa w podglądzie także tarczę `rotor_b2`.
- Dźwięki: `tools/modele/wirnik.py <katalog> [hoverfly|kolibri]` — profil kolibri: 23 / 11 uderzeń na s (2 wirniki ×
  2 łopaty), silnik 110 / 70 Hz, „łomot” 70 Hz → `godot/assets/rozszerzenie/dzwieki/AcKolibri/`. Profil hoverfly daje
  próbki identyczne z Etapem 290 (porównanie PCM: różnica 0; pliki AcHoverfly bez zmian).
- Testy: `heli_e8_test` 15/15 (+ rejestr Kolibri, węzły, osie wirników (±0.21, 0.97, 0.10) i przeciwne obroty,
  obrót łopat, dźwięki). Pojedynek (Xvfb, `XDG_DATA_HOME` z playertype AcKolibri, `OA_DF_BOT_TYPE=AcKolibri`): okno
  gracza z Kolibri i podglądem, gracz i bot pojawiają się jako AcKolibri, start z gazem, dwie tarcze wirników widoczne
  (`work/pomiary/etap291/`). Znane: ikona maszyny na wskaźniku kadłuba HUD pusta dla maszyn Rozszerzonej — do
  etapu kamuflaży i kalkomanii.
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza (44.82 / 96.55 / 106.68 / 467.03), testy E4 / E5 / generatorów / domu
  złożonego, opcje 18/18, piloci 24/24, test sieci bez zmian (wynik jak w Etapie 290). AppImage przebudowany. Classic
  bez zmian.

## Etap 292 — E8 (część 4): kamuflaże, naklejki i ikona HUD nowych maszyn
- Kamuflaże (zasób własny, `tools/modele/kamuflaze.py`): katalogi jak `Graphics\Models\<typ>\<kamuflaż>` gry —
  `godot/assets/rozszerzenie/kamuflaze/<typ>/<kamuflaż>/<tekstura>.png` (nazwy tekstur modelu bez przedrostka typu,
  `.gdignore` — czytane jako obrazy jak `converted/aircraft/skins`). AcHoverfly: NavyBlue (całość w błękicie morskim),
  RafCamo (dark green / dark earth, spód sky); AcKolibri: GreyRLM74 (splinter RLM 74/75, spód RLM 76), Winter (biała
  farba zmywalna na splinterze). Domyślny „Textures” — tekstury modelu. `OaSkins.skins_for` / `apply_skin` biorą
  katalog z `OaExtAircraft.SKIN_DIR` dla maszyn Rozszerzonej; okno gracza, pokój malowania, boty pojedynku (losowy
  kamuflaż) działają bez zmian.
- Naklejki: modele mają węzły `stickertop_1/_2` (góra belki ogonowej), `stickerbot_1/_2` (spód kadłuba),
  `stickertail_1/_2` (Hoverfly — boki belki, Kolibri — statecznik pionowy) z osiami jak w modelach gry (zmierzone na
  AcSpitfire / AcBf109: oś Z = kierunek rzutu; `modele_lib.sticker`, macierz Blendera C⁻¹·B·C). Rozmiary jak
  właściwości 6 / 7 typów gry — `OaExtAircraft.sticker_size` (Hoverfly 0.03 / 0.022, Kolibri 0.02 / 0.026).
- Pokój malowania: maszyny Rozszerzonej na końcu listy modeli (PgDn / PgUp), nazwa z rejestru, tarcze rozmycia
  wirników ukryte; haki testowe `OA_PR_TYPE` (model od startu) i `OA_KEYS` / `OA_SHOTS` (key_feeder jak we frontendzie).
  Samotest pokoju zakładał, że model startowy nie jest ostatni (PgDn bez zawijania) — sprawdza teraz także ostatni.
- Ikona wskaźnika kadłuba HUD (zasób własny, `tools/modele/ikona.py`): sylwetka modelu z góry (Blender, rzut prostokątny,
  maska alfa) w złotej farbie z cieniowaniem jak ikony Ac<typ> gry, 64×64 → `godot/assets/rozszerzenie/hud/<typ>.png`;
  `OaExtAircraft.hud_icon` (ImageTexture z obrazu — tekstura z importu Godota rysowała się w HUD jako biały kwadrat,
  przyczyna niezbadana).
  Poprawka po uwadze użytkownika („śmigło ucieka na prawo”): pierwsza wersja miała łopaty w położeniu z modelu
  (niesymetrycznie, a ikona była wyśrodkowana na całej sylwetce z łopatami); teraz oś kadłuba na środku ikony,
  a wirniki obrócone do położenia symetrycznego jak skrzydła na ikonach gry (Hoverfly — łopata do tyłu, dwie skośnie
  do przodu; Kolibri — oba wirniki o 45°, lustrzane „X”); zrzut `hud_AcKolibri.png`, `hud_AcHoverfly.png`.
- Testy: `heli_e8_test` 22/22 (+ po dwa kamuflaże, naklejki we wszystkich trzech miejscach, ikona 64×64), samotest
  pokoju malowania 0 błędów (start z AcKolibri i z modelu gry). Zrzuty `work/pomiary/etap292/` (`pr_*.png` — pokój
  malowania: Kolibri w trzech kamuflażach i Hoverfly, `okno.png` — Kolibri Winter w oknie gracza, `start.png` —
  naklejka Airfix na stateczniku, `start2.png` — ikona w HUD).
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza, testy E4 / E5 / generatorów / domu złożonego, opcje 18/18, piloci 24/24.
  Test sieci: zestrzelenie w 20.95 s jak dotąd w trzecim przebiegu — w dwóch pierwszych klient pojawił się dalej od
  serwera i nie został trafiony w 50 s (miejsca startu losowane bez stałego ziarna w tym teście, zmiany etapu nie
  dotyczą gry sieciowej). AppImage przebudowany. Classic bez zmian.

## Etap 293 — koniec E8: współczesny odrzutowiec F-16
- Decyzja użytkownika (2026-12-02): „Zróbmy teraz współczesny odrzutowiec, i na razie kończymy E8”.
- Model `godot/assets/rozszerzenie/modele/AcF16.glb` (zasób własny, Blender bpy: `tools/modele/f16.py`, tekstury
  `tools/modele/tekstury_f16.py`; wzór: General Dynamics F-16 Fighting Falcon, 1978) w stylu plastikowego modelu:
  budowany w metrach i przeskalowany K = 0.042 j./m (długość ≈ 0.63 j., rozpiętość z pociskami ≈ 0.40 j. — jak Me262
  portu 0.58 / 0.68 j.). Kadłub zlany ze skrzydłem z napływami, wlot pod kadłubem z ciemnym wnętrzem, złocista owiewka
  kroplowa z pilotem, skrzydła, usterzenie poziome, statecznik pionowy, płetwy brzuszne, dysza, pociski na końcówkach
  skrzydeł, podwozie wypuszczone; dwa odcienie szarości (góra / spód po normalnej ściany), insygnia na bokach kadłuba.
  Węzły jak w modelach odrzutowców gry (AcMe262): punkty broni, naklejki (skrzydła góra / spód, statecznik),
  `vapor_left1/2`, `vapor_right1/2` (smug port nie rysuje — opcja `option_vaportrail` bez efektu, jak dotąd), bez śmigła.
- Rejestr: „AcF16” — tryb samolotu (bez `heli`), params [165, 115, 100, 100, 1]: prędkość jak odrzutowce gry
  (AcMe262 / AcKomet 165 %), sterowność i wytrzymałość jak myśliwce gry, paliwo 100; paski: prędkość 4, sterowność 3,
  paliwo 2, pancerz 2; naklejki 0.06 / 0.045 (Me262: 0.0566 / 0.0421). Pilot AI — AirAI samolotów gry. Okno gracza,
  okno pojedynku (`DF_AIRCRAFT`), generator poziomów i misji (`OaLevelGen.AIRCRAFT`), pokój malowania.
- Kamuflaże (`tools/modele/kamuflaze.py`): PolishAF — szare malowanie z polską szachownicą zamiast insygniów USAF
  (kalkomania o tej samej nazwie tekstury), Aggressor — niebieskie plamy (jednostki szkolące walkę powietrzną).
- Dźwięki (`tools/modele/odrzutowiec.py`, syntezowane): szum strumienia i gwizd turbiny (engineon 1250 Hz, engineidle
  620 Hz, rozruch i wybieg 4 s) → `godot/assets/rozszerzenie/dzwieki/AcF16/`. Ikona HUD (`ikona.py`).
- Testy: `tests/jet_e8_test.gd` 9/9 (rejestr, węzły, brak śmigieł, 2 kamuflaże, naklejki w trzech miejscach, ikona,
  dźwięki, lot: po 8 s pełnego gazu 7.48 j./s wobec 5.31 j./s przy parametrach Spitfire'a, te same warunki),
  `heli_e8_test` 22/22, samotest pokoju malowania z AcF16 0 błędów. Pojedynek pod Xvfb: okno gracza (F-16 PolishAF),
  start, lot, bot F-16 w powietrzu (`work/pomiary/etap293/`); pojedynek 4 boty / 120 s (2 F-16): 0 błędów skryptu,
  1 zestrzelenie, przejścia przez ścianę 2 (Bot 3 — F-16, Bot 4 — Me262).
- Regresja AM1 / AxM2 / AxM5 / AM3 = baza, testy E4 / E5 / generatorów / domu złożonego, opcje 18/18, piloci 24/24,
  test sieci — zestrzelenie w 20.78 s. AppImage zbudowany, ale `Linux/OpenAirfix-x86_64.AppImage` był uruchomiony
  (Text file busy) — nowa wersja zapisana obok jako `Linux/OpenAirfix-x86_64-nowy.AppImage`. Classic bez zmian.
- E8 zamknięte na razie: 3 maszyny (2 śmigłowce, odrzutowiec) z modelami, kamuflażami, naklejkami, dźwiękami, ikoną HUD.

## Poprawki po Etapie 293 (zgłoszenie użytkownika, 2026-12-02)
- **Modele nowych maszyn niewidoczne w wersji AppImage** (Hoverfly, Kolibri, F-16 na liście, bez modelu): `Linux/AppRun`
  kopiował do projektu roboczego (`OpenAirfix-dane/projekt/godot`) tylko `scripts scenes shaders tools bin` — katalog
  `assets` (Etap 289: dodany do obrazu w `zbuduj.sh`) nie trafiał do projektu. Teraz kopiowany jak reszta kodu (przy
  zmianie wersji obrazu, potem import). Sprawdzone: AppRun z obrazu na pustym katalogu danych → `projekt/godot/assets`
  z trzema modelami, import, wszystkie trzy modele, kamuflaże i ikony wczytują się w projekcie roboczym.
- **Ustawienia ekranu z launchera pomijane** (pełny ekran dopiero po F11): launcher przekazywał `--fullscreen` albo
  `--resolution`, a gra po starcie stosowała tryb zapisany we własnych ustawieniach (`openairfix.cfg`, domyślnie
  „okno”); tryb „Okno bez ramki” launcher przekazywał jak zwykłe okno. Teraz launcher podaje też skryptom gry
  `--okno=pelny|okno|bez_ramki` i `--rozdzielczosc=SZERxWYS` (`launcher_core.cpp`), a `OaDisplay._launcher_overrides`
  stawia je przed zapisanym ustawieniem — w tej sesji, bez zapisu (F11 i ekran Obraz działają jak dotąd). Diagnostyka
  `OA_DISP_LOG`. Pomiar pod Xvfb przy zapisanym „okno 1024×600”: dawny sposób (`--fullscreen`) → okno 1024×600 (błąd
  odtworzony); nowy: pełny ekran → tryb 4 (wyłączny) 1280×720, okno → 800×600, okno bez ramki → tryb 3 (pełny ekran
  bez ramki; rozmiaru pod Xvfb bez menedżera okien nie da się sprawdzić), misja z pełnym ekranem → tryb 4; zapisany
  plik ustawień bez zmian.
- Classic: ten sam błąd — poprawiony tak samo (`classic/godot/scripts/display.gd`: `_launcher_overrides`, `OA_DISP_LOG`)
  po zgodzie użytkownika (zasada 1). Pomiar pod Xvfb jak wyżej: dawny sposób → okno 1024×600 (błąd), nowy: pełny ekran
  tryb 4, okno 800×600, okno bez ramki tryb 3, misja pełny ekran tryb 4, zapisany plik bez zmian; regresja Classic AM1 /
  AxM2 / AxM5 / AM3 = baza (44.82 / 96.55 / 106.68 / 467.03), opcje 18/18, piloci 24/24.
- Launcher przebudowany, AppImage przebudowany (`Linux/OpenAirfix-x86_64.AppImage`, z poprawioną Classic), opcje 18/18,
  regresja AM1 / AxM5 = baza.

## Etap 294 — E9 część 1: kryty basen (pokój, woda, generator)
- **Zasób własny** (`tools/modele/basen.py`, tekstury `tekstury_basen.py`, Blender 5.3 w chmurze; podgląd
  `podglad_basen.py`): `godot/assets/rozszerzenie/swiaty/basen.glb` + `basen.json`. Hala 64 × 44 × 18 j. (salon df_1 ma
  ok. 36 × 32 × 12), niecka 40 × 20 j., lustro wody y = −0.6, dno −4.6; posadzka z płytek, pas kafli na ścianach, pas okien
  (y 10–15), sufit z kasetonami, 6 lamp, słupki startowe, trampolina, ławki, drabinki i liny torowe. Trzy drzwi 8 × 7 j.
  (zachód, wschód, północ).
- **Format jak domy gry:** siatki z `extras.room = pool_hall`, materiały bez cieniowania (KHR_materials_unlit dopisane do GLB)
  z kolorami wierzchołków wypalonymi wzorem LitPoint (światło pokoju) i koloru podstawowego 0.32 — OaPrelit mnoży je z teksturą
  jak w domach gry. Kolizja w formacie `converted/collision/<świat>.json` (Godot, iloczyn krawędzi na zewnątrz pokoju — odwrotna
  kolejność niż siatka obrazu): 240 trójkątów, woda = powierzchnia 15 z normalną w dół (ta sama reguła flagi „w wodzie”
  co wanny i stawy gry: trafienie od przodu przy ruchu w dół), szyby okien = 5, słupki / trampolina / ławki = 9; drzwi to
  portale do pokoju-zaślepki `na_zewnatrz` (oba zwroty w statycznym BSP, jeden w `portal_bsp`, jak w danych gry). Plik
  ma też `lights` (pokój → światła jak CcLight: pos, col, inner 14, range 26, inten 1) i `radar` (zarys hali i niecki, x, z gry),
  bo pokój nie ma pliku CCF ani .world.
- **OaCompositeWorld:** `EXT_ROOMS = {pool_hall: basen}` — świat z `assets/rozszerzenie/swiaty` (`_json_path`, `_glb_path`,
  `ext_data`), poza losowaniem `ROOMS` (domy złożone z dawnych ziaren bez zmian — sprawdzone). `compose_single(pokój)` — jeden
  pokój, drzwi zamknięte zaślepkami; `compose(…, with_rooms)` — wskazany pokój stawiany jako pierwszy, reszta losowana i łączona
  korytarzami jak dotąd. `mission_game`: światła (`_load_room_lights_ext`) i radar części z pliku json.
- **Generator (`OaLevelGen`):** `compose_world(…, mode)` — `MODE_HOUSE` / `MODE_POOL` / `MODE_HOUSE_POOL`; trójkąty wody nie są
  podłogą, a miejsca nad podłogą pod lustrem wody (dno niecki) odrzucane (`_under_water`) — nic nie startuje ani nie leży w wodzie.
  Okno pojedynku: wiersz generatora ma teraz 12 pozycji (4 rodzaje × 3 trudności): dom z gry, dom złożony, **basen**, **dom
  z basenem**; poziom „Gen_Basen_<ziarno>” / „Gen_DomBasen_<ziarno>”, misja z generatora tak samo.
- **Testy:** nowy `tests/basen_e9_test.gd` 11/11 — dane pokoju (3 drzwi, 0 okien-portali, woda 2 trójkąty w dół, 6 świateł,
  radar), szczelność samego basenu (320 promieni z 5 punktów, 0 bez trafienia), obraz (39 siatek, wszystkie z kolorami
  wierzchołków i bez cieniowania, woda przezroczysta), woda w `OaAircraft.trace_world` (w dół: 15 od przodu, w górę: wyjście,
  dno: 3), dom z basenem dla ziaren 1–4 (portale symetryczne, basen połączony, powtarzalny, zwykły dom bez basenu), poziom
  i misja na basenie (ziarna 21–23: 0 obiektów na / pod wodą, skrypt misji kompiluje się). composite_world, level_gen,
  mission_gen, heli_e8, jet_e8, controls_e4, effects_e5 — 0 błędów; regresja AM1 / AxM2 / AxM5 / AM3 = baza (44.82 / 96.55 /
  106.68 / 467.03). Pojedynek pod Xvfb (`work/pomiary/etap294`) i **na komputerze użytkownika przez MCP** (RTX 5090): okno
  pojedynku → „Generator (basen)” → Generuj → Start → lot po hali (niecka z liniami torów i linami, okna, lampy, słupki,
  trampolina, radar z zarysem hali i niecki), boty walczą, 0 błędów skryptu, 0 „przejść przez ścianę”.
- Classic bez zmian. AppImage przebudowany.
- **Dalej (E9):** obiekty interaktywne (trampolina sprężynująca, zjeżdżalnia, piłki), misja na basenie, ewentualnie drzwi basenu
  jako obiekty (dziś otwory z zaślepką / korytarzem).

## Etap 295 — E9 część 2: drugi basen według grafiki referencyjnej
- Prośba użytkownika (2026-12-02, z grafiką referencyjną): „Zachowaj poprzedni basen i stwórz drugi według grafiki
  referencyjnej. Nie umieszczaj w tym basenie lin oddzielających tory”. Pierwszy basen (`basen`, `pool_hall`) zostaje.
- **Basen tropikalny** (`godot/assets/rozszerzenie/swiaty/basen2.glb` + `.json`, pokój `pool_hall2`; skrypty
  `tools/modele/basen2.py`, `tekstury_basen2.py`, `podglad_basen2.py`; zasób własny — z grafiki wzięty tylko układ i nastrój,
  wszystkie tekstury generowane skryptem): hala 72 × 48 j., dach dwuspadowy (okap 12 j., kalenica 20 j.) z deskowaniem,
  świetlikami w każdym przęśle, stalowymi kratownicami i płatwią, pilastrami; pas okien w ścianach bocznych, kafle
  z niebieskim pasem, ciepła farba, chorągiewki czerwono-biało-niebieskie, 12 lamp wiszących z kloszami + 6 świateł
  od świetlików (18 świateł), kinkiety, zegar, kratki wentylacji, trzy drzwi (wschód 10 j., północ i południe 8 j.).
  Duży basen 44 × 28 j. z **liniami torów tylko na dnie — bez lin torowych na wodzie** (sprawdzone: 0 węzłów „rope”/„lina”
  w GLB), brodzik 11 × 16 j. (woda −0.3, dno −1.3) z gumową kaczką i piłką, wieża do skoków (dwa pomosty 3.8 i 7.4 j.,
  drabina, poręcze, koło ratunkowe), dwie wyspy na wodzie (dmuchana obręcz, trawa, bunkier, palmy, flaga — brytyjska
  i biało-czerwona z kołem), sześć materacy dmuchanych, koła ratunkowe, piłki plażowe, słupki startowe, ławki,
  palmy w donicach, drabinki. Kolizja: 2064 trójkąty (woda 4 — basen i brodzik, szyby świetlików i okien 5, wyposażenie 9,
  konstrukcje 11). Podgląd Blendera `work/pomiary/etap295/podglad_basen2_*.png`.
- **Powierzchnia 11 = konstrukcja** (kratownice, pilastry, klosze lamp, pnie palm): zwykła przeszkoda dla lotu, ale
  `OaLevelGen` nie traktuje jej jak podłogi (`NO_FLOOR_SURFACE`) — przy pierwszym teście na PC użytkownika generator postawił
  gracza na kratownicy pod dachem (y 13.8). W danych kolizji gry wartość 11 nie występuje (pomiar wszystkich
  `converted/collision`: 0–5, 7–9, 13, 15–24).
- **Poprawka (oba baseny): sufit miał powierzchnię 0** (w Etapie 294 przyjęte jako „bez śladów”), a domy gry mają na
  sufitach 2 i 20 (pomiar df_1, axis_3, allied_2) — teraz 2. Śledzenie kamery tego nie pomija (sprawdzone: 3000 odcinków
  z wnętrza, 0 bez trafienia w obu halach), ale wypchnięcie kamery w pauzie pomija 0 i 8 (Etap 275).
- **Powłoka zewnętrzna hal (tylko obraz, oba baseny):** kamera pościgowa staje w punkcie trafienia ściany / sufitu (jak
  oryginał), a płaszczyzna bliska 0.25 j. sięga wtedy za nią — w domach gry widać tam sąsiednie pokoje lub ogród,
  w samodzielnej hali była pustka (czarne trójkąty przy locie pod dachem, zrzut `mcp_czarne_przed.png`). Powłoka 1 j.
  za ścianami, dachem i pod niecką, widoczna od środka, z otworami przy drzwiach (korytarze domu złożonego); po zmianie
  lot pod dachem bez czarnych pól (`mcp_dach_po.png`). Kolizja pierwszego basenu poza sufitem bez zmian.
- `OaCompositeWorld.EXT_ROOMS` + `pool_hall2`; `OaLevelGen.MODE_POOL2` / `MODE_HOUSE_POOL2`; okno pojedynku: generator ma
  6 rodzajów × 3 trudności (dodane „basen tropikalny” i „dom z bas. tropik.”), poziomy `Gen_Tropik_<ziarno>`.
- **Testy:** `basen_e9_test` dla obu basenów 0 błędów (dane, szczelność — basen 2: 448 promieni z 7 punktów, w tym brodzik
  i kalenica — 0 bez trafienia; obraz 182 siatki; woda; dom z basenem dla ziaren 1–4; poziomy i misje dla 4 ziaren, w tym
  48531 z testu na PC: 0 obiektów na / pod wodą i 0 wyżej niż 10.5 j.; dom z basenem z generatora). composite_world,
  level_gen, mission_gen 0 błędów; regresja AM1 / AxM2 / AxM5 / AM3 = baza (44.82 / 96.55 / 106.68 / 467.03).
  **Na PC użytkownika (MCP):** okno pojedynku → „Generator (basen tropikalny)” → Generuj → Start; start na plaży przy
  brodziku, lot obok wieży, nad wyspami i pod dachem między kratownicami, boty w powietrzu; 0 błędów skryptu, 0 przejść
  przez ścianę (zrzuty `work/pomiary/etap295/mcp_*.png`).
- AppImage przebudowany. Classic bez zmian.
- **Poprawka wyglądu (prośba użytkownika: „postaraj się bardziej zbliżyć do grafiki referencyjnej”, Etap 295b):**
  refleksy świetlne (kaustyki — sieć jasnych linii z komórek Woronoja) na dnie niecki i brodzika i na powierzchni wody,
  woda bardziej turkusowa; ściany do okapu w kremowych kaflach z drugim niebieskim pasem pod oknami; niebieskie obrzeże
  niecek i kratki odpływowe na plaży; palmy z wygiętym pniem z trzech odcinków, 10 łukowatymi liśćmi i orzechami, wyższe
  na wyspach; wyspy z kopułą trawy i grubszą obręczą; materace z pięciu rurek z poduszką; cieplejsze światło i **plamy
  słońca** wpadającego przez świetliki i okna (wypalone w kolorach wierzchołków — promień od punktu do słońca, trafienie
  w szybę świetlika / okna; podłoga w słońcu ≈ 44 %). Światła dla aktorów w json bez zmian natężenia (1.0 / 0.5).
  Podgląd `work/pomiary/etap295/podglad_basen2b_*.png`, na PC użytkownika `mcp_b_plaza.png`, `mcp_b_woda.png`; test basenów
  0 błędów (315 siatek), regresja AM1 / AxM2 = baza, lot bez błędów i przejść przez ścianę. AppImage przebudowany.

## Etap 296 — polskie nazwy poziomów pojedynku (zgłoszenie użytkownika, 2026-12-03)
- Zgłoszenie: „Nazwy poziomów są po angielsku na polskiej wersji” (okno pojedynku: „Mana From Heaven”).
- Stan oryginału: nazwa poziomu to nazwa pliku (`User\Save\Levels\<nazwa>.level`) z „_” zamienionym na odstęp — także
  w polskiej wersji; pakiet Polski nie zawiera tłumaczeń nazw poziomów (pomiar: brak tych napisów w `work/extracted/Polski`).
  Classic odtwarza to wiernie, więc zostaje bez zmian (to nie błąd względem oryginału).
- Rozszerzona: `OaHouseLevel.display_name(poziom, język)` i `LEVEL_NAMES_PL` — własne tłumaczenia 11 poziomów z gry (Czysta
  walka, Czas apokalipsy, Chaos i nieład, Kominiarz, Ciemna dżungla, Impreza w kotłowni, Manna z nieba, Ciasne przeżycie,
  Potop, Wojna okopowa, Tunel miłości) — tylko do wyświetlania: okno pojedynku (wiersz Poziom, serwer na liście, komunikat
  generatora), okno MmMultiplayer (lista dostępnych poziomów, sortowana po nazwie wyświetlanej; informacja o serwerze).
  Pliki, nazwa wysyłana w grze sieciowej i skrypty bez zmian (zgodność z oryginałem); przy języku English — jak dotąd.
  Poziomy użytkownika i generatora — nazwa pliku jak dotąd.
- Testy: opcje 18/18, piloci 24/24; okno pojedynku pod Xvfb — „Czysta walka” (`work/pomiary/etap296/df_okno2.png`).
  AppImage zbudowany, ale `Linux/OpenAirfix-x86_64.AppImage` był uruchomiony (gra otwarta u użytkownika) — nowa wersja
  obok jako `Linux/OpenAirfix-x86_64-nowy.AppImage`.
- **Etap 296b — baseny na liście poziomów** (decyzja użytkownika 2026-12-03: „Ten generator jest do przebudowy. A nowe
  mapy (poziomy) np. nasze baseny powinny być wybierane z listy. Generalnie planuję przebudować cały interfejs w wersji
  rozszerzonej”): `OaLevelGen.BUILTIN_LEVELS` / `ensure_builtin_levels()` (wywołanie na starcie frontendu) — poziomy
  **„Basen”** i **„Basen tropikalny”** (EN: Indoor Pool / Tropical Pool) składane raz ze stałym ziarnem do
  `user://Save/Levels` (trudność 0: znajdźki i przedmioty, bez działek) i składane ponownie tylko przy zmianie pliku
  pokoju (md5 json) albo `BUILTIN_VERSION` (znacznik `<nazwa>.rozsz`). Wybór jak poziomów z gry — wiersz „Poziom”
  w oknie pojedynku (bez sieci, jak inne domy złożone). Generator zostaje bez zmian do przebudowy interfejsu.
- Poprawka generatora: miejsca tuż nad wodą (≤ 0.6 j. nad lustrem — materace, koła ratunkowe) traktowane jak woda
  (bot startował na materacu).
- Testy: test basenów 0 błędów, level_gen 0, opcje 18/18, piloci 24/24, drugi start bez ponownego składania; pojedynek
  bez okna na obu poziomach z 3 botami; **na PC użytkownika (MCP)**: okno pojedynku → Poziom „Basen” → „Basen tropikalny”
  → Start, start w hali (`work/pomiary/etap296/mcp_*.png`). AppImage przebudowany (`Linux/OpenAirfix-x86_64.AppImage`).
- **Plan (użytkownik):** przebudowa całego interfejsu Rozszerzonej i generatora — do ustalenia jako osobny blok.

## Etap 297 — publikacja na GitHubie (2026-12-03)
- Prośba użytkownika: „Czas najwyższy repozytorium github wrzucić”. Repozytorium https://github.com/homoklikus/OpenAirfix
  (publiczne, licencja GNU AGPL 3.0 z pierwszego commita użytkownika). Commit `6d39dea` na `main`: 878 plików, stan po Etapie 296.
- `.gitignore` uzupełniony: `_to_delete/`, `classic/godot/converted` (dowiązanie), `classic/godot/.godot/`, `*.so`, `*.dll`,
  pliki AppImage i archiwa w `Wydania/`, kopie zapasowe `tools/eNNNpre*`, `tools/docs_review_pre/`, `__pycache__`, pliki
  tymczasowe testów. Zasoby gry i dane wyprowadzone (`godot/converted`, `work/`) — jak dotąd poza Gitem. Sprawdzone pliki
  binarne w commicie: wyłącznie własne zasoby Rozszerzonej, czcionki OFL / Apache, ikona (kokarda RAF).
- Katalog projektu na dysku użytkownika nie jest repozytorium Gita; commit przygotowany w kopii roboczej w chmurze.
- Zasada 5 (decyzja użytkownika): każdy udany test trafia na GitHub; skrypt paczki `tools/github/pakiet.sh`.


## Etap 298 — E10 (część 1): nowe menu główne (2026-12-03)

Ustalenia całego bloku E10 (nowy interfejs, 23 decyzje użytkownika, makieta): `docs/E10_INTERFEJS_USTALENIA.md`.

- `godot/scripts/menu_ext.gd` (`OaMenuExt`) — menu główne według zatwierdzonej makiety, zamiast obrazkowego menu 640×480
  oryginału. Plansza 1920×1080 skalowana do wysokości ekranu, wyśrodkowana w polu 16:9; pasy boczne z przedłużenia
  krawędzi tła (przyciemnione), dolny pasek na całą szerokość. Rysowane w pikselach ekranu (czcionki w rozmiarze
  docelowym, ikony SVG renderowane w rozmiarze docelowym) — ostre w 3440×1440.
- Nagłówek: kokarda, własne skrzydełka z kokardą (logo Airfix nie jest rysowane — pkt 3), „OpenAirfix” + „EXTENDED”,
  dopisek „ROZSZERZONY” tylko po polsku, podtytuł maszynowy. Menu: Kontynuuj (ostatnia rozgrywka z `openairfix.cfg`
  [rozszerzony] ostatnio — kampania / pojedynek z poziomem / misja z generatora), Kampania, Pojedyncze misje (wkrótce),
  Pojedynek, Gra sieciowa, Hangar (wkrótce), Warsztat (pokój malowania), Edytor poziomów, Ustawienia, O projekcie
  (autorzy, licencje, przycisk do napisów oryginału z danych gry), Wyjście. Mysz, strzałki / Enter, pad (ui_*); stare
  skróty klawiszowe (S, B, G, K, O, D, M, P, Esc) działają dalej.
- Karta „Wersja rozszerzona”, „Dziennik projektu” (pkt 23): 4 ostatnie wpisy z `docs/dziennik_rozszerzony.json`
  pobieranego w tle z GitHuba (`raw.githubusercontent.com`, limit 6 s), kopia w `user://dziennik_rozszerzony.json`,
  bez sieci — kopia albo plik dołączony do gry (`godot/assets/rozszerzenie/ui/dziennik_rozszerzony.json`). Wyłączenie
  pobierania: `openairfix.cfg` [rozszerzony] `dziennik_z_sieci=false` (przełącznik w Ustawieniach — z nowym ekranem
  ustawień). Pasek u dołu: pilot (klik → karta pilota / logowanie) i liczby z danych (maszyny, poziomy, baseny, nowe
  maszyny, gracze w sieci).
- Okna frontendu (piloci, opcje, pojedynek, gra sieciowa) zostają na razie w starym stylu nad nowym tłem
  (przyciemnionym) — kolejne ekrany według makiet. `OA_OLD_MENU=1` — dawne menu (porównania).
- Zasoby (do repozytorium): tło menu od użytkownika (`ui/menu_tlo.png`), czcionki OFL / Apache skopiowane do
  `godot/assets/rozszerzenie/czcionki` z licencjami, miniatury dziennika z renderów własnych modeli (`ui/dziennik/`).
- **Dziennik — zasada:** przy każdym udanym etapie Rozszerzonego dopisać wpis na górze `docs/dziennik_rozszerzony.json`
  (i tę samą treść w `godot/assets/rozszerzenie/ui/`), przed wysyłką na GitHub.
- Testy: zrzuty `OA_MENU_SHOT` (PL / EN 1920×1080, 3440×1440, okno „O projekcie”, fokus klawiatury) w
  `work/pomiary/etap298/test`; `OA_OPT_TEST` 18/18, `OA_PL_TEST` 24/24; na PC przez MCP: logowanie → nowe menu →
  Pojedynek otwiera okno pojedynku.

## Etap 299 — E10 (część 2): ekran „Pojedynek” (2026-12-03)

- `godot/scripts/dogfight_ext.gd` (`OaDogfightExt`, dziedziczy rysowanie po `OaMenuExt`) — ekran wg makiety (pkt 14
  ustaleń): zakładki **„Gotowe mapy”** (filtry Wszystkie / Z gry / Rozszerzony / Z edytora, siatka kart, przewijanie
  kółkiem, strzałki) i **„Generator poziomów”** (6 rodzajów, trudność, ziarno z losowaniem, „Generuj”, podgląd,
  „Zapisz mapę…” z nazwą gracza, lista „Zachowane mapy” z usuwaniem po potwierdzeniu, „Misja z celami” — dawny klawisz G);
  wspólny panel ustawień (mapa, maszyna, boty, limit czasu, limit zestrzeleń, gra zespołowa, życia), „Wstecz”, „Start”.
- Otwierany z menu („Pojedynek”, „Kontynuuj” po pojedynku) i klawiszem B. Okno „Ustawienie pojedynku” 640×480 zostaje
  dla ustawień trybu z okna gry sieciowej.
- Trwałość map z generatora: nowa mapa jest tymczasowa (do następnego generowania albo ponownego uruchomienia gry —
  `OaDogfightExt.cleanup_temp()` przy starcie frontendu); zachowane w `user://Save/Levels/zachowane_mapy.json`
  (plik → nazwa gracza, rodzaj, trudność, ziarno, data). Pliki zostają pod nazwą z generatora (`Gen_…`), bo świat domu
  złożonego wskazuje je po nazwie. Przy pierwszym uruchomieniu dawne mapy `Gen_*` przechodzą do zachowanych (nic nie
  znika). Usuwane są tylko pliki map `Gen_*` w katalogu użytkownika (`.level`, `.afs`, `_misja.afs`, `_teksty.json`,
  `_dom.json`).
- Miniatury: baseny — rendery własne; poziomy z gry — na razie rysunek domu w kolorze (podglądy z danych gry później,
  tylko lokalnie).
- Testy: zrzuty `OA_MENU_STATE=dfext` / `dfext:gen` (generuje „Basen tropikalny 4821”) w `work/pomiary/etap299/test`;
  na PC przez MCP: menu → Pojedynek → Basen tropikalny, zmiana maszyny → Start → okno gracza w basenie tropikalnym.
- **Poprawki po Etapie 299 (uwagi użytkownika, 2026-12-03):** (1) start z nowego ekranu „Pojedynek” pomija okno
  „Ustawienia gracza” — maszyna jest wybrana przed startem (`--no-player-settings` → `mission_game.df_skip_settings`,
  `dogfight.gd` od razu jak po „Graj!”; kamuflaż z ostatnich ustawień). (2) Miniatury basenów w dzienniku i na kartach
  map to teraz zrzuty z gry (aktualny wygląd), nie stare podglądy z Blendera: `OA_NO_HUD=1` (nowy przełącznik testowy —
  zrzut bez HUD), `OA_CAM_POS` / `OA_CAM_LOOK`, `--bots=0`; źródła w `work/pomiary/etap299/min`. (3) Frontend przekazuje
  mysz do nowych ekranów, gdy trafia najpierw do niego (ekrany rysowane pod frontendem).

## Etap 300 — E10 (część 3): ekran „Kampania” (2026-12-03)

- `godot/scripts/campaign_ext.gd` (`OaCampaignExt`, rysowanie po `OaMenuExt`) — wg makiety (pkt 12–13): lista kampanii
  (Alianci, Oś z postępem z profilu pilota; Pearl Harbor — „wkrótce”), misje 1–10 z tytułami z odpraw gry gracza
  (ukończone z medalem — można powtórzyć, następna, zablokowane z kłódką), odprawa wybranej misji (tekst
  maszynopisem z przewijaniem kółkiem, pieczątka, cel główny i dodatkowy, maszyna z listy AIRS odprawy ‹ ›),
  „Pełna odprawa” — oryginalna książka odprawy (Esc z niej wraca do nowego ekranu), „Start misji”.
- Start przez `frontend._start` (te same argumenty co dotąd, postęp zapisuje misja jak w oryginale). Powrót z misji
  kampanii (ekran wyboru misji) — do nowego ekranu. Klawisz K / przycisk „Kampania” / „Kontynuuj” po kampanii.
  Dawny ekran wyboru misji zostaje dla „Misji pojedynczej” (klawisz S) do czasu ekranu „Pojedyncze misje”.
- Teksty misji tylko z danych gry gracza w czasie gry (nic nie trafia do repozytorium).
- Testy: zrzut `OA_MENU_STATE=kamp` (`work/pomiary/etap300/test`); na PC przez MCP: logowanie → Kampania → Pełna
  odprawa → Esc wraca do ekranu kampanii → Start misji → misja 1 Aliantów wystartowała (Hawker Hurricane).

## Etap 301 — E10 (część 4): ekran „Hangar” (2026-12-03)

- `godot/scripts/hangar_ext.gd` (`OaHangarExt`) — przegląd maszyn (pkt 16): lista 17 maszyn w grupach Alianci / Oś /
  Rozszerzony, model 3D w osobnym SubViewport (obraca się sam; przeciąganie — obrót, kółko — przybliżenie; śmigła się
  kręcą; światło podglądu jak w oknie gracza), strona i kraj (NATY z pliku .object gry), krótki opis (tekst własny),
  paski osiągów (prędkość, sterowność, paliwo, pancerz — jak w oknie gracza), kamuflaże (klik / ← → — model składany
  od nowa, bo kamuflaż może podmieniać tylko część tekstur), „Leć w pojedynku” — ekran Pojedynek z tą maszyną
  i kamuflażem.
- Przycisk „Hangar” w menu bez znaczka „wkrótce”.
- Testy: zrzuty `OA_MENU_STATE=hangar:<typ>` (`work/pomiary/etap301/test`); na PC przez MCP: menu → Hangar → F-16 →
  kamuflaż PolishAF → Leć w pojedynku → ekran Pojedynek z F-16.

## Etap 302 — E10 (część 5): ekran „Ustawienia” (2026-12-03)

- `godot/scripts/settings_ext.gd` (`OaSettingsExt`) — jeden ekran zamiast okna Opcji 460×360 i okien portu „Obraz”
  / „Sterowanie”: zakładki **Gra** (język, „Pobieraj dziennik projektu z internetu” — pkt 23, pilot, katalog gry),
  **Obraz** (tryb, rozmiar okna, V-Sync, limit klatek, MSAA, rozdzielczość 3D, anizotropia, skala interfejsu, HUD 16:9,
  oświetlenie, cienie, poświata, gęstość efektów + opcje gry z oryginału: mapy światła, cienie maszyn, smugi, zasięg
  widzenia, gamma), **Dźwięk** (efekty, muzyka, krok 5 %), **Sterowanie** (Samoloty / Bronie / Inne — przypisanie
  klawisza lub przycisku pada: klik w wiersz → klawisz, najwyżej dwa, Esc — anuluj, „Przywróć domyślne klawisze”;
  Pad, joystick i mysz; Śmigłowce — opis ustalonego sterowania „jak dron”, osobny zestaw po rozszerzeniu modelu lotu).
- Zmiany zapisywane od razu; wiązania i opcje gry przez ten sam model co okno Opcji (`gui_options.gd`: `_assign`,
  `apply`, `Controls.default_binds`), więc zgodne z `user.ini` gry. Okno Opcji 460×360 zostaje pod klawiszem O.
- Testy: zrzuty `OA_MENU_STATE=set:<zakładka>[:<podzakładka>]` (`work/pomiary/etap302/test`); na PC przez MCP: menu →
  Ustawienia → Dźwięk → muzyka 80 → 75 → 80 %. `OA_OPT_TEST` 18/18, `OA_PL_TEST` 24/24.

## Etap 303 — E10 (część 6): śmigłowiec „jak dron” (2026-12-03)

- Pkt 20 ustaleń. `OaAircraft` (C++): tryb `drone` (tylko przy `heli`) z wejściami `drone_climb / drone_yaw / drone_fwd /
  drone_side` (−1…1). Wirnik liczy siłę tak, by utrzymać zadaną prędkość pionową (puszczone = zawis, wznoszenie do
  1.6 j./s × prędkość typu), regulator prędkości poziomej (do 2.4 j./s × prędkość typu; puszczone — hamowanie do zera)
  z pochyleniem tarczy do ok. 25° (wygląd), obrót wokół pionu z zadaną prędkością kątową, poziomowanie. Moc ograniczona
  obrotami silnika (rozruch jak dotąd); zestrzelony spada jak w Etapie 289. Opadanie ograniczone oporem pionowym
  z Etapu 289 (≈ 0.6 j./s). Boty i tryb bez `drone` — bez zmian.
- `Controls.drone_inputs()`: klawiatura W / S wznoszenie, A / D obrót, klawisze nosa (↑ ↓) przód / tył, klawisze zwrotu
  (← →) bok; pad tryb 2 (lewa gałka wznoszenie + obrót, prawa przód + bok) albo tryb 1 (zamiana w pionie); joystick:
  drążek przód / bok, skręt drążka obrót, przepustnica wznoszenie. Ustawienia `openairfix.cfg` [sterowanie]
  `smiglowiec_dron` (domyślnie tak), `dron_tryb2`; zakładka Ustawienia → Sterowanie → Śmigłowce.
- `mission_game.gd`: śmigłowiec gracza z włączonym trybem dostaje wejścia drona, gaz na stałe 1 (silnik na obrotach).
- Testy: `tests/drone_e10_test.gd` 11/11 (zawis, wznoszenie, opadanie, lot w przód 2.2 j./s przy stałej wysokości,
  hamowanie i poziomowanie, lot w bok, obrót w prawo i zatrzymanie, tryb Etapu 289 bez zmian), `heli_e8` i `jet_e8`
  bez błędów, regresja AM1 44.82 / AxM2 96.55 / AxM5 106.68 / AM3 467.03 = baza; na PC przez MCP: Hoverfly w basenie
  tropikalnym — W wznosi i trzyma zawis, ↑ leci w przód.

## Etap 304 — E10 (część 7): ekran „Gra sieciowa” (2026-12-03)

- `godot/scripts/net_ext.gd` (`OaNetExt`, dziedziczy po `OaDogfightExt`) — pkt 15: zakładki **„Załóż grę”** (siatka map:
  gotowe mapy i zachowane mapy z generatora możliwe w sieci; maszyna, maks. graczy, boty u serwera, limity, gra
  zespołowa, życia; „Uruchom serwer”) i **„Dołącz do gry”** (lista serwerów z sieci lokalnej: nazwa, mapa, gracze,
  adres; odświeżanie co 2 s i przyciskiem; „Dołącz”, brakująca mapa pobierana od serwera jak dotąd). Start przez
  `frontend._start_dogfight` bez okna „Ustawienia gracza”. Maszyny Rozszerzonego pomijane (w sieci tylko maszyny gry).
- **Baseny w sieci:** stałe poziomy Rozszerzonego (`OaLevelGen.BUILTIN_LEVELS`) nie są już blokowane przy zakładaniu
  serwera — klienci Rozszerzonego składają je lokalnie (Etap 296b); dom złożony z generatora dalej tylko bez sieci.
  Tymczasowe mapy z generatora nie są pokazywane (tylko zachowane).
- Okno MmMultiplayer oryginału zostaje pod klawiszem D (nazwa serwera, ustawienia trybu).
- Testy: zrzuty `OA_MENU_STATE=net` / `net:1`; serwer pojedynku „Basen” (headless) widoczny na liście klienta
  (TestBasen, Basen, 1/8); klient `--net-join` dołączył do serwera w basenie i pojawił się (0x92), serwer: „Gracz
  przyłączył się do gry”; na PC przez MCP: menu → Gra sieciowa.

## Etap 305 — E10 (część 8): ekran „Piloci” (2026-12-03)

- `godot/scripts/pilots_ext.gd` (`OaPilotsExt`) — jeden ekran zamiast okien MmLogin / MmNewPilot / MmPilotRoster /
  „Skasuj pilota” / MmLoginQuit: lista pilotów (zdjęcie, stopień, znacznik zalogowanego), karta wybranego (zdjęcie,
  pseudonim, stopień i punkty, postęp kampanii, 6 statystyk z tekstami pakietu języka, medale z dużym obrazem i opisem
  — tekst przez `mission_game.decode_game_text`, polskie litery), „Zaloguj”, „Nowy pilot” (pseudonim do 15 znaków,
  siatka zdjęć z danych gry, komunikaty przy złej / zajętej nazwie), „Usuń” z potwierdzeniem (plik przemianowany na
  `.roster.usuniety` jak dotąd), „Wyjście z gry” z potwierdzeniem (gdy nikt nie jest zalogowany). Zapis przez
  `frontend._create_pilot` / `_select_pilot` (format profilu oryginału).
- Otwierany przy starcie gry, z menu (pilot na dolnym pasku), Esc w menu. Stare okna zostają dla `OA_PL_TEST`
  i `OA_OLD_MENU`.
- Testy: na PC przez MCP — start gry → ekran Piloci (Test), Nowy pilot → „Proba2” + zdjęcie → Zaciągnij → karta,
  Usuń → Tak → lista z Test, Enter → menu główne; `OA_PL_TEST` 24/24, `OA_OPT_TEST` 18/18.

## Etap 306 — E10 (część 9): ekran „Warsztat” (2026-12-03)

- `godot/scripts/workshop_ext.gd` (`OaWorkshopExt`, dziedziczy po `OaHangarExt`) — pkt 17: lista maszyn i podgląd 3D jak
  Hangar, kamuflaże, trzy naklejki (wierzch skrzydła, spód skrzydła, ogon) z siatki naklejek gry i własnych
  (`Skins.sticker_names`, przewijanie kółkiem), nakładane na model na żywo; „Zapisz jako moją maszynę” — zmienne
  `playertype` / `playerskin` / `playersticker1…3` (te same co okno „Ustawienia gracza” pojedynku) i maszyna na ekranie
  Pojedynek; „Edytor naklejek” otwiera pokój malowania oryginału, wyjście z niego wraca do Warsztatu
  (`oa_paint_from_workshop`). Na pasku: konstruktor maszyn z części — w przygotowaniu.
- Testy: na PC przez MCP — menu → Warsztat → Spitfire, naklejki Airfix (wierzch) i kokarda (ogon) widoczne na modelu →
  Zapisz → Edytor naklejek → pokój malowania → Wyjście → Tak → z powrotem w Warsztacie z zapisanymi naklejkami.
- **Etap 306b:** pole „Nazwa serwera” w zakładce „Załóż grę” (zmienna `gamename` jak w oknie MmMultiplayer, do 31 znaków;
  puste — pseudonim pilota); test na PC przez MCP: wpisanie nazwy, potem wyczyszczenie.

## Etap 307 — pełna odprawa kampanii w stylu E10 (2026-12-03)
- Przycisk „Pełna odprawa” na ekranie „Kampania” nie otwiera już starej książki odprawy (640×480, ekran `brief`),
  tylko widok E10 w `campaign_ext.gd` (`full`, `_draw_full`): kartka z całym tekstem (TEXT + TXT2, przewijanie kółkiem
  i ↑↓; odnośniki stronicowania usunięte), zdjęcie w ramce, karta maszyny (‹ ›), cele główne i poboczne, Wróć / Start misji.
- Odnośniki `<img 'nazwa'>…</img>` są podkreślone i klikalne w opisie i w celach; klik zmienia zdjęcie, na start pierwszy
  odnośnik (jak w oryginale). Obrazek odprawy 256×128 to wycinek starej kartki — rysowany tylko obszar zdjęcia
  (40, 7) 174×115 [pomiar: jasność kolumn/wierszy 4 obrazków], przycięty do proporcji ramki.
- Powrót z misji kampanii trafiał już wcześniej do ekranu „Kampania” (Etap 300) — bez zmian.
- Test: `OA_MENU_STATE=kamp:full`, `kamp:axis:full`, `kamp:full:p2` (wybrany odnośnik „farby”), zrzuty `work/pomiary/etap307/`.
- Stara książka odprawy zostaje tylko w Classic i przy `OA_OLD_MENU`.

## Etap 308 — przejście na Godot 4.8 (2026-12-16)
- Silnik: Godot 4.8 stable (6b1d9928d, wydany 10.12.2026), plik `Godot_v4.8-stable_linux.x86_64` z oficjalnego wydania
  na GitHubie (godotengine/godot, tag 4.8-stable), suma SHA-512 zgodna z `SHA512-SUMS.txt` wydania. 4.7.2 zostaje obok.
- Zmienione ścieżki: `Linux/zbuduj.sh` (GODOT_BIN), `Linux/README.md`, `apps/launcher/launcher_core.cpp` (znana ścieżka),
  `tools/oa_test_mcp/main.cpp` i `config.example.json`, `work/test_mcp/config.json`; kopie w `tools/e308pre/`.
- GDExtension bez przebudowy: zbudowany na API 4.5 (`compatibility_minimum = "4.5"`), wczytywany przez 4.8.
  `project.godot` obu gier bez zmian (import 4.8 niczego w nich nie przepisał).
- Testy 4.8 (Rozszerzony): import bez błędów (też Classic); 11 zrzutów menu E10 vs 4.7.2 — śr. różnica ≤ 0.03/255
  (antyaliasing pisma), logi identyczne; opcje 18/18, piloci 24/24, dron 11/11, śmigłowce 22/22, odrzutowce 8/8
  (błąd „material is null” w teście odrzutowca jest też w 4.7.2 — atrapa renderera w trybie headless); regresja
  AlliedMission1 / AxisMission2 / AxisMission5 / AlliedMission3 = 44.82 / 96.55 / 106.68 / 467.03 (jak baza);
  pojedynek Basen 4 boty 90 s, ziarno 3 — log identyczny z 4.7.2 (poza czasem wczytywania); Classic AlliedMission1 44.82.
- Na PC (RTX 5090, prawdziwe okno): AlliedMission1 i pojedynek Basen bez błędów, zrzuty `work/pomiary/etap308/pc48_*.png`.
- AppImage przebudowany z 4.8; test z obrazu: kopia projektu do katalogu danych, AlliedMission1 sukces 44.82.

## Etap 309 — wybór maszyny w pojedynku w stylu E10 (2026-12-16)
- Okno „Ustawienia gracza” z oryginału (gui_player_settings.gd) w Rozszerzonym zastąpione oknem `OaPlaneSelectExt`
  (`scripts/plane_select_ext.gd`, dziedziczy po Hangarze): lista maszyn dozwolonych w pojedynku, obracany podgląd 3D
  z naklejkami z Warsztatu, paski osiągów, kamuflaże, „Leć!” i „Wyjście do menu”; ↑↓ maszyna, ←→ kamuflaż, Enter — leć.
  Ten sam interfejs dla `dogfight.gd` (setup / open / loading / play / exit_to_menu).
- Okno pokazuje się przy starcie pojedynku bez wcześniejszego wyboru (np. uruchomienie z argumentów) oraz po
  zestrzeleniu, gdy gracz naciśnie broń dodatkową („zmień model”). Wcześniej przy starcie z nowego menu
  (`--no-player-settings`) zmiana maszyny po zestrzeleniu nie działała (okna nie było) — teraz działa.
- Kursor przy otwartym oknie zawsze widoczny (mission_game._mouse_capture_wanted).
- Stare okno: Classic oraz `OA_OLD_MENU`.
- Testy: `tests/plane_select_e10_test.gd` 9/9; pojedynek Basen bez flagi — log identyczny jak przed zmianą; z
  `--no-player-settings` okno od razu zamknięte (stan 2); regresja misji bez zmian; zrzut z PC
  `work/pomiary/etap309/pse_basen.png`. Test OA_PSE_SHOT=plik.png — zrzut okna po 2 s.

## Etap 310 — woda basenów i menu pauzy w stylu E10 (2026-12-17)
- Woda basenów Rozszerzonego (kryty basen i basen tropikalny): zamiast płaskiej, półprzezroczystej tekstury `woda.png`
  z jasną siatką refleksów (wyglądała jak tafla lodu) — shader `shaders/ext_woda.gdshader`: falowanie (kilka fal
  kierunkowych), przejrzystość z góry (widać dno), lustro pod kątem (Fresnel) z odbiciem stropu i świetlików, błyski.
  Na kaflach niecki i brodzika pod lustrem wody drugi przebieg `shaders/ext_kaustyki.gdshader` — ruchome kaustyki
  (granice komórek Woronoja), słabnące z głębokością. Podpięcie: `OaCompositeWorld._ext_water_fx` po nazwach siatek
  z `tools/modele/basen*.py` (`*water`, `basin_*`, `kids_*`). Kolizja i woda w grze (powierzchnia 15) bez zmian.
  Stara woda: `OA_OLD_WATER=1`. Zrzuty z PC: `work/pomiary/etap309/woda_trop_b.png`, `woda_kryty.png`.
- Menu pauzy (Esc) w Rozszerzonym: `OaPauseExt` (`scripts/pause_ext.gd`) zamiast okna „Airfix Dogfighter”
  (mission_game.PauseWindow — Classic i `OA_OLD_MENU`): Wznów grę, Opcje, Restartuj misję (bez pojedynku), Wyjście
  do menu głównego; ↑↓ / Enter / Esc (wznowienie), mysz, skróty R / Q. „Opcje” — ekran Ustawień Rozszerzonego nad grą
  (bez języka, pilota i katalogu gry; przycisk „Wróć”). Test: `tests/pause_e10_test.gd` 8/8; `OA_PAUSE_SHOT=plik.png`
  (`…:opcje`) — zrzut menu po 3 s. Zrzuty: `work/pomiary/etap309/pauza.png`, `pauza_opcje.png`.
- Testy: opcje 18/18, piloci 24/24, wybór maszyny 9/9, regresja misji bez zmian, pojedynek Basen — przebieg jak wcześniej.

## Etap 311 — nowe modele Astry (Hoverfly, Kolibri, F-16), płomień dopalacza, podsumowanie misji E10 (2026-12-17)
- Decyzja użytkownika: modele od Astry z `Referencje/` (Hoverfly_V2, Kolibri, F16C_4040) zastępują poprzednie. Katalog
  `Referencje/` (pliki .blend, rendery, plansze) zostaje lokalnie (`.gitignore`); do gry trafiają tylko GLB.
- Śmigłowce: GLB z `Referencje/*/OpenAirfix/` (skala i węzły gry od Astry) + `tools/modele/heli_astra.py` (bpy):
  figurka „pilot” z poprzedniego modelu w fotelu (nowe miały pusty fotel; kontrakt węzłów jak w modelach gry) oraz
  w Hoverfly zamiana stron punktów naklejek ogona (stickertail_1 rzutuje na lewą burtę, _2 na prawą — konwencja
  projektora naklejek; bez tego naklejka ogona miała 0 trójkątów). Kamuflaże (`tools/modele/kamuflaze_v2.py`): wzór
  kolorów poprzednich kamuflaży bez linii paneli × faktura nowych tekstur 512×512.
- F-16C „Jastrząb 4040”: `tools/modele/f16_astra.py` (bpy) — obrót (nos +Z gry), skala do długości poprzedniego
  AcF16 (0.04331 j./m), środek jak poprzedni kadłub, owiewka jako węzeł „canopyout”, węzły gry z poprzedniego modelu
  (broń, smugi, special0, znacznik fotela „pilot”), naklejki rzutowane na nową powierzchnię. Model ma kolory
  wierzchołków zamiast tekstur, więc kamuflaże F-16 to mnożnik koloru materiału (`kolory.json` w katalogu kamuflażu,
  `OaSkins._apply_color_skin`): Aggressor (niebieskawy), Pustynny. Dawne Aggressor / PolishAF (tekstury starego UV)
  w `tools/e311pre/AcF16_kamuflaze_wylaczone` — nowy model domyślnie ma polskie oznaczenia.
- Rozgrywka bez zmian: bryła zderzeń pojazdu i promień trafień maszyn Rozszerzonej z poprzednich, prostych modeli
  (`assets/rozszerzenie/modele/kolizja/<typ>.glb`, katalog z `.gdignore`, `OaExtAircraft.collision_proxy`); nowe modele
  mają 60–140 tys. trójkątów. Pojedynek Basen 4 boty / 90 s / ziarno 3 — log identyczny jak przed podmianą.
- Płomień i smuga z dyszy F-16 (`scripts/jet_flame.gd`, `shaders/ext_dysza.gdshader`; rejestr `"jet": true`): stożek
  addytywny (rdzeń, pomarańcz, „diamenty”, migotanie) o długości i jasności z obrotów silnika (`get_rpm`), smuga dymu
  z cząstek CPU przy mocy > 30 %; wyłączone przy zgaszonym silniku i po zniknięciu maszyny. Test wyglądu:
  `OA_FLAME_TEST=1` (stała moc), `OA_FLAME_LOG=1`. `OA_CAM_ACTOR=gracz` — kamera testowa na maszynę gracza.
- Podsumowanie misji w stylu E10 (`scripts/end_ext.gd`, `OaEndExt`) zamiast okna ImMissionEnd (Classic i `OA_OLD_MENU`
  bez zmian): punktacja wierszami (ikony z gry, liczba × punkty, odliczanie), osiągnięcia, wynik misji i całkowity,
  „Kontynuacja kampanii” / „Powtórka misji” i „Wyjście do głównego menu” (`_end_choice`), klawisze jak dotąd.
  Test `tests/end_e10_test.gd` 6/6; `OA_END_SHOT=plik.png` — zrzut po 4 s.
- Testy: heli_e8 22/22, jet_e8 9/9, dron 11/11, wybór maszyny 9/9, pauza 8/8, podsumowanie 6/6, regresja misji bez
  zmian. Zrzuty z PC: `work/pomiary/etap311/` (hangar, widoki, gra_f16, gra_kolibri, koniec_misji, płomień).

## Etap 312 — joystick śmigłowców, kolizje, płynny obraz, ekran ładowania E10, płomień F-16 (2026-12-17)
- Joystick w śmigłowcach (tryb „jak dron”): oś 2 joysticka PXN-2113 Pro to przepustnica bezwzględna (w spoczynku +1,
  pomiar `work/pomiary/etap312/joy.txt`), a sterowanie dronem brało ją za obrót — śmigłowiec sam się kręcił. Teraz
  (`scripts/controls.gd`): przepustnica = ta sama oś co gaz samolotu (środek — zawis), działa dopiero po ruszeniu
  (> 10/255 od położenia startowego); obrót z osi ustawionej w Ustawieniach (Śmigłowce → „Joystick: oś obrotu”,
  „Joystick: odwróć obrót”, cfg `os_obrotu` / `odwroc_obrot`) albo wykrytej — pierwsza centrowana oś 2–7 poza drążkiem
  i gazem wychylona > 0.35 — oraz z grzybka (lewo / prawo).
- Kolizje: śmigłowiec wykrywa zderzenia z otoczeniem w każdym kroku fizyki (`oa_aircraft.cpp`, `detect_tick_`);
  wcześniej co ~20 kroków przy wolnym locie, więc wolno lecący śmigłowiec wchodził w ścianę / pod teksturę
  i ginął „przez ścianę”. Samoloty bez zmian (regresja misji 44.82 / 96.55 / 106.68 — jak baza).
- Płynny obraz: fizyka 60 Hz, ekran ~144 Hz — model maszyny i kamera były przesuwane skokowo. Interpolacja wizualna
  (`mission_game.gd`: `VisRecorder`, `_vis_interpolate`, `_vis_xf`): model rysowany między dwoma ostatnimi stanami
  fizyki (`Engine.get_physics_interpolation_fraction`), teleport > 1 j. bez smużenia; logika gry bez zmian. Wyłączenie:
  `OA_NO_VIS_INTERP=1`; diagnostyka `OA_FPS_LOG=1`. Ukryte okno wyboru maszyny (podgląd 3D) nie renderuje się
  w tle (`hangar_ext.gd`: SubViewport `UPDATE_DISABLED`, gdy niewidoczne).
- Ekran ładowania E10 (`scripts/loading_ext.gd`, `OaLoadingExt`; Classic i `OA_OLD_MENU` bez zmian): tło menu,
  „WCZYTYWANIE”, nazwa poziomu / misji (meta `oa_loading_title`: pojedynek, kampania „Alianci/Oś · nazwa”, generator,
  start misji bez menu), zdjęcie i porada wycięte z losowanego obrazu ładowania gry `load<N>` (kafle 640×480, tekst
  porady w obrazie, w języku gry) w ramkach oraz pasek postępu z procentami. Bez bocznych pasów OaSideFill.
- Płomień F-16: błąd — `CPUParticles3D` nie ma `amount_ratio` (563 błędy skryptu w locie, płomień nie skalował się);
  gęstość smugi teraz przez `color.a`. Shader `ext_dysza` z mieszaniem przezroczystym zamiast dodawania (na jasnym tle
  płomień był biały i niewidoczny), dłuższy (0.34), szerszy (r = 0.36 × wylot), żar wylotu (billboard), płomień od
  rozruchu silnika, smuga zaczyna się za płomieniem. Zrzuty: `work/pomiary/etap312/f16_*.png`.
- Testy: menu 18/18, piloci 24/24, dron, heli_e8, jet_e8, wybór maszyny, pauza, podsumowanie, controls_e4 — 0 błędów;
  regresja misji bez zmian.

## Etap 313 — nowy HUD w locie (2026-12-17)
- Projekt i prototyp od użytkownika w `Referencje/HUD/` (podgląd HTML, rendery, `Godot/hud_ext.gd`, `Godot/hud.patch`);
  katalog zostaje lokalnie. Wdrożenie: `godot/scripts/hud_ext.gd` + łatka w trzech miejscach `OaMissionGame.HudDraw`
  (`mission_game.gd`; kopia przed zmianą `tools/e313pre/`). Stary HUD: `OA_CLASSIC_HUD=1`. Classic bez zmian.
- Elementy: tabliczka trybu i nazwy mapy / misji ze znakiem frakcji (gwiazda — alianci, krzyż belkowy — Oś;
  Hoverfly i F-16 alianci, Kolibri Oś — tylko grafika), kompas kursu, wynik pojedynku i zegar (odliczanie przy limicie
  czasu), prędkościomierz z łukiem gazu, kadłub i paliwo z ostrzeżeniami, amunicja / technika, do 3 aktywnych
  komunikatów, obracany radar (zasięg 24 j. jak oryginał), nowe celowniki i celownik bombowy (Bomb / ABomb —
  przewidywany punkt upadku z `trace_projectile`, strzałka poza polem celowania).
- Sprawdzone w Godocie 4.8 na PC: pojedynek F-16 (PL), Kolibri (EN), AlliedMission1 z bombami — 0 błędów skryptu;
  zrzuty `work/pomiary/etap313/`. Regresja misji 44.82 / 96.55 / 106.68 bez zmian; pauza, podsumowanie, heli_e8,
  jet_e8 — 0 błędów.

## Etap 315 — logo oryginalnej gry w menu głównym (2026-12-17)
- Decyzja użytkownika: zamiast zastępczych skrzydełek z kokardą (pkt 3 ustaleń E10) logo oryginalnej gry — w nagłówku
  (same skrzydła z kokardą Airfix nad napisem „OpenAirfix”) i pośrodku dolnego paska (pełne logo z napisem DOGFIGHTER).
- `menu_ext.gd`: `OaMenuExt.game_logo()` składa górny pas menu z `Graphics/Frontend/MainMenu/mainmenu1…3.gti`
  instalacji gracza, wycina logo (96, 8, 452×112) i usuwa żółtą tapetę jak launcher (`extract_game_logo`). Logo
  powstaje w locie i nie trafia do repozytorium; bez gry — dawne skrzydełka.
