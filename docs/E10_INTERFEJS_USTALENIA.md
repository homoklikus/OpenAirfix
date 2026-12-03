# E10 — nowy interfejs Rozszerzonego: ustalenia (stan 2026-12-03, 17:05)

Plik roboczy, spisany w chmurze, gdy PC użytkownika był wyłączony. Po powrocie: przenieść do `docs/ROZSZERZONA.md`
(blok E10), pliki z listy „Do przeniesienia” wgrać do projektu, przetestować i wysłać na GitHub (zasada 5).

## Decyzje użytkownika

1. **Nazwa:** „OpenAirfix Rozszerzony” (rodzaj męski, nie „Rozszerzona”). Na ekranie zależnie od języka gry.
2. **Logo (wg referencji z ChatGPT):** „OpenAirfix” + duży napis „EXTENDED” w obu językach; w wersji **polskiej**
   pod spodem dopisek **„ROZSZERZONY”**, w **angielskiej bez dopisku**.
3. **Logo Airfix** może być wczytywane z danych gry gracza (nie trafia do repozytorium). Bez danych gry — własne
   skrzydełka z kokardą.
4. **Przełącznik Classic / Rozszerzona — usunięty** (nowe menu jest tylko w Rozszerzonym; Classic zostaje osobną grą).
5. **Generator poziomów do przebudowy**; nowe mapy (np. baseny) wybierane **z listy poziomów** — zrobione w Etapie 296b
   („Basen”, „Basen tropikalny” na liście). Generator przebudować razem z nowym interfejsem.
6. **Planowana przebudowa całego interfejsu Rozszerzonego** — zaczynamy od **makiety** menu głównego, potem wdrożenie.
7. **Tło menu:** obraz wygenerowany przez ChatGPT na prośbę użytkownika („Wojenne skrzydła nad bazą lotniczą”:
   Spitfire, F-16, śmigłowiec, hangar, klify, farby modelarskie) — użytkownik dysponuje nim, może trafić do repozytorium.
   **Ustalone (10:02, użytkownik): bez szerszej wersji** — na ekranach szerszych niż 16:9 interfejs i tło **wyśrodkowane**
   w polu 16:9, pasy boczne wypełnione jak dziś (OaSideFill z Etapu 279: przedłużenie krawędzi obrazu, przyciemnione).
   Obraz 1672×941 skalowany do wysokości ekranu (na 1440 p ≈ 1.5×).
8. **Nie potrzeba drugiego Spitfire'a w grze.** Własny model Spitfire'a z Blendera (`AcSpitfireOA.glb`) zostaje tylko
   jako materiał do renderów/tła (obecnie zastąpiony tłem z ChatGPT).
9. Podtytuł: nie „II wojna światowa” (mamy F-16) → „Symulator modelarski lotnictwa — od II wojny światowej po współczesność”.
10. **Każdy udany test ląduje na GitHubie** (https://github.com/homoklikus/OpenAirfix, `main`) — zasada 5 w ROZSZERZONA.md.
11. Testy gotowych zmian także na PC użytkownika przez MCP (zasada 4); błędy Classic poprawiać zawsze (zasada 1).

12. **Kolejne kampanie** (2026-12-03): na razie dwie oryginalne (Alianci, Oś), ale użytkownik nie wyklucza nowych —
    np. **kampania „Pearl Harbor”** (atak japoński) rozgrywana w **basenie tropikalnym** (wyspy z palmami i bunkrami,
    flaga z czerwonym kołem już jest; do dodania np. zabawkowe okręty w basenie jako cele). Maszyny z gry pasują:
    AcZero, AcHellcat, AcDauntless, AcBlackWidow. **Wniosek dla interfejsu:** ekran „Kampania” ma być **listą kampanii**
    (oryginalne + dodatkowe), nie stałym wyborem Alianci / Oś; każda kampania z własnym postępem, odprawami, medalami.
    **Ustalone (2026-12-03 08:49):** najpierw nowe menu, kampania potem; **gracz gra Japończykami**; liczba misji później.
    **Cele (2026-12-03 08:57, użytkownik):** okręty — jest już **lotniskowiec WuEnterprise** z gry (AxisMission10: patroluje
    staw, 8 dział z rakietami, zdrowie 500, tonie powoli — Etapy 57 i 259), do wykorzystania w basenie tropikalnym; do tego
    WuHMSbelfast i WuSubU995. Gracz w Zero (AcZero); przeciwnicy np. AcHellcat, AcBlackWidow. Otwarte: czy potrzebny
    własny japoński bombowiec (Val / Kate) — gra ma tylko niemiecką Stukę.
13. **„Pojedyncze misje”** (2026-12-03 09:12, użytkownik): zakładka z **samodzielnymi misjami z konkretnym scenariuszem**
    (osobne, pojedyncze historie — nie kampania i nie dzisiejszy ekran „S” z misjami kampanii). Propozycja do potwierdzenia:
    dzisiejsza „Misja pojedyncza” (powtórka dowolnej misji kampanii, Etap 284) przechodzi do ekranu „Kampania”.
    **Potwierdzone (09:27):** odblokowane misje kampanii zostają w kampaniach (wybór misji w ekranie kampanii).
14. **„Pojedynek”** (2026-12-03 09:19, użytkownik): ekran z **oddzielnymi zakładkami**: **„Gotowe mapy”** (lista
    poziomów: z gry, baseny, z edytora) i **„Generator poziomów”** (przebudowany generator; nazwa ustalona 09:27,
    zamiast „Wygeneruj mapę”). Tu trafiają też **misje
    z generatora** (dziś klawisz G w menu). Wspólne ustawienia (boty, limity, drużyny, życia, maszyna) obok zakładek.
    **Trwałość wygenerowanych map** (2026-12-03 09:21, użytkownik): „Wygenerowane mapy istnieją dopóki istnieje save
    z opcją zapisu do kolejnej rozgrywki”. Rozumienie robocze: mapa z generatora jest **tymczasowa** — żyje razem ze
    swoim zapisem rozgrywki; gracz może ją **zachować** („Zapisz mapę”) do kolejnych rozgrywek, inaczej znika razem
    z zapisem (dziś generator zostawia na stałe pliki Gen_* / Dom_* / Basen_* w user://Save/Levels — do zmiany).
    **Potwierdzone (09:27):** rozumienie poprawne; **zachowane mapy z generatora są w zakładce „Generator poziomów”**
    (nie w „Gotowe mapy”).
    **Nazwa przy zapisie (09:28, użytkownik):** przy zachowywaniu mapy z generatora gracz **może nadać jej własną
    nazwę** (pole tekstowe, podpowiedź z rodzaju i ziarna, np. „Basen tropikalny 4821”); polskie znaki i odstępy w nazwie
    wyświetlanej — nazwa pliku bezpieczna (bez znaków spoza ASCII), z odwzorowaniem nazwa wyświetlana → plik.
15. **„Gra sieciowa”** (2026-12-03 09:37, użytkownik): do wyboru **gotowe mapy**, ewentualnie **zachowane mapy
    z generatora**; reszta jak dotąd (serwer / dołącz, boty u serwera, limity, maks. graczy, życia — Etapy 193–284).
    Uwaga techniczna: dziś klient pobiera z serwera tylko `.level` + `.afs` (Etap 210), a domy złożone i baseny
    (`<nazwa>_dom.json`, świat `User\Gen\…cwld`) działają tylko bez sieci — do mapy z generatora w sieci trzeba
    przesyłać też plik domu (albo ziarno i parametry, by klient złożył ją sam). Gotowe baseny: klienci Rozszerzonego
    mają je lokalnie (składane przy starcie, Etap 296b) — wystarczy zdjąć blokadę sieci dla tych dwóch poziomów;
    klient oryginalnej gry ich nie wczyta.
16. **„Hangar”** (2026-12-03 09:43, użytkownik): **przegląd dostępnych maszyn, którymi można grać** (wszystkie maszyny
    gry + Rozszerzonego: obracany model 3D, nazwa i opis, paski statystyk jak w oknie gracza — prędkość, sterowność,
    paliwo, pancerz — uzbrojenie, dostępne kamuflaże).
17. **„Warsztat”** (2026-12-03 09:47, użytkownik): tu trafi **konstruktor** (przeniesiony z Hangaru) — w stylu budowania
    statków w Starfield, ale w wersji **plastikowych modeli do sklejania** (składanie maszyny z części: kadłub, skrzydła,
    silnik, usterzenie, uzbrojenie; części wpływają na parametry lotu — dziś typ maszyny ma params prędkość / sterowność /
    wytrzymałość / masa, które konstruktor mógłby liczyć z części) — osobny, późniejszy blok. W Warsztacie także
    dzisiejszy **pokój malowania** (kamuflaże, naklejki). Hangar = tylko przegląd maszyn.
18. **„Edytor poziomów”** (2026-12-03 09:49, użytkownik): zostaje dzisiejszy edytor (edytor domu: obiekty, starty,
    znajdźki w domach gry), ale z **bardziej przyjaznym sterowaniem** (do ustalenia, np. mysz: przeciąganie i obracanie
    obiektów uchwytami, kamera orbitująca, cofnij / ponów, paleta obiektów z miniaturami, podpowiedzi klawiszy).
19. **„O projekcie”** (2026-12-03 09:51, użytkownik): **autorzy** — **PrecellLab** (autor projektu; podpis ustalony 09:52), **Claude (Anthropic)** jako współtwórca kodu i zasobów, oraz **oryginalni twórcy
    Airfix Dogfighter** (Unique Development Studios, wydawca Paradox Entertainment, 2000). Pełną listę twórców oryginału
    najlepiej pokazać z danych gry gracza (oryginalny ekran „Autorzy” w menu), bez przepisywania do repozytorium.
    Do tego: licencja AGPL 3.0, link do GitHuba, biblioteki i czcionki z licencjami (`third_party/README.md`),
    informacja, że gra wymaga legalnej kopii oryginału i nie jest powiązana z marką Airfix.
20. **„Ustawienia” → Sterowanie** (2026-12-03 09:53, użytkownik): **oddzielne sterowanie samolotów i śmigłowców** —
    osobne przypisania klawiszy / osi pada i joysticka oraz opcje (lot myszą, odwrócenie, martwa strefa) dla każdej
    grupy, np. zakładki „Samoloty” / „Śmigłowce” w ekranie Sterowanie (dziś jeden zestaw z Etapu 281; śmigłowiec używa
    tych samych klawiszy: ster wysokości pochyla tarczę, lotki obracają wokół pionu z lekkim przechyłem, gaz = obroty
    wirnika — Etap 289). Gra wybiera zestaw wg maszyny gracza (`OaExtAircraft` heli). Otwarte: czy śmigłowiec dostaje
    pełne sterowanie (osobno odchylenie / pedały i przechył boczny — lot w bok), co wymaga rozszerzenia modelu lotu
    `OaAircraft.heli`; samoloty — sterowanie bez zmian (zgodne z oryginałem).
    **Wybór (09:58, użytkownik): sterowanie śmigłowca jak dronem na padzie** — pełne 4 osie (wymaga rozszerzenia modelu
    lotu: odchylenie i przechył boczny / lot w bok), przełożone też na klawiaturę i joystick. Propozycja układu (tryb 2,
    najczęstszy w dronach; tryb 1 jako opcja zamiany drążków):
    | Oś | Pad | Klawiatura | Joystick |
    |---|---|---|---|
    | Wznoszenie / opadanie | lewa gałka ↑↓ | W / S | przepustnica (albo przyciski) |
    | Obrót (odchylenie, pedały) | lewa gałka ←→ | A / D | skręt drążka (oś Z) albo pedały; bez nich — hat ←→ |
    | Lot w przód / w tył | prawa gałka ↑↓ | ↑ / ↓ | drążek ↑↓ |
    | Lot w bok (przechył) | prawa gałka ←→ | ← / → | drążek ←→ |
    Wznoszenie jak w dronie: gałka / klawisz w środku = **utrzymanie wysokości (zawis)**, wychylenie = prędkość
    wznoszenia / opadania (nie stały gaz jak w samolocie). Puszczenie drążków = maszyna się poziomuje i zwalnia.
    Strzelanie i bronie — jak dziś (przyciski / klawisze bez zmian). **Układ zaakceptowany (10:00, użytkownik).**
21. **E9 czeka na koniec interfejsu** (2026-12-03 10:05, użytkownik): trampolina, zjeżdżalnia, piłki, misja na basenie —
    po E10. **Pomysł:** piłki plażowe (i materace / koła?) **pękają po trafieniu** — jak przedmioty do rozbicia z gry
    (IaBreakable): jedno trafienie, dźwięk pęknięcia, strzępy plastiku, sflaczała powłoka zostaje na wodzie / posadzce.
22. **Wymiana wszystkich zasobów Rozszerzonego** (2026-12-03 10:30, użytkownik): „wymieniamy powoli, metodycznie
    wszystkie assety, bo teraz mamy pikselozę, a nie wersję rozszerzoną”. Kierunek: Rozszerzony dostaje **własne zasoby
    w wysokiej jakości** zamiast niskiej rozdzielczości z oryginału (tekstury 64–256 px, modele low-poly, interfejs
    640×480). Zasady robocze (**zatwierdzone 10:35, użytkownik**):
    - po kolei, **kategoria po kategorii**, każda z testami i porównaniem przed / po; oryginał zostaje jako zapas, gdy
      zasobu jeszcze nie ma (gra działa przez cały czas);
    - **rozgrywka bez zmian**: nowe siatki tylko do obrazu, kolizja (BSP), węzły broni / naklejek / świateł i parametry
      typów z oryginału — ta sama gra, lepszy wygląd;
    - styl: **plastikowe modele do sklejania** (jak nasze śmigłowce, F-16, baseny), spójny w całej grze;
    - zasoby własne (Blender / skrypty / generowane) albo na wolnej licencji — mogą trafić do repozytorium; z czasem
      Rozszerzony potrzebuje coraz mniej danych gry.
    Proponowana kolejność (wg tego, co najbardziej widać): 1) interfejs (E10, w toku), 2) samoloty gry (14 modeli +
    kamuflaże), 3) pokoje i domy (tekstury ścian, podłóg, mebli — potem siatki), 4) obiekty i pojazdy (Ia*, Gu*, Wu*,
    znajdźki), 5) efekty (dym, wybuchy, ogień), 6) dźwięki i muzyka, 7) HUD i czcionki. **Kolejność zatwierdzona (10:35).**
23. **„Dziennik projektu” z GitHuba** (2026-12-03 11:45, użytkownik): dziennik w menu może być **pobierany z GitHuba**,
    ale **tylko aktualizacje wersji rozszerzonej** (bez wpisów o Classic). Rozwiązanie (**zatwierdzone 11:48, użytkownik**):
    - źródło: osobny plik w repozytorium, np. `docs/dziennik_rozszerzony.json` (data, wersja / etap, tytuł PL i EN,
      2–3 zdania), dopisywany przy każdym udanym etapie Rozszerzonego przed wysyłką na GitHub (zasada 5) — zamiast
      filtrowania historii commitów, w której Classic i Rozszerzony są przemieszane, a opisy są techniczne;
    - gra pobiera go zwykłym `HTTPRequest` z `raw.githubusercontent.com/homoklikus/OpenAirfix/main/...` w tle przy
      starcie menu (krótki limit czasu, bez blokowania ekranu), zapisuje kopię w `user://` i pokazuje ostatnią
      pobraną; bez internetu — kopia z `user://`, a przy pierwszym uruchomieniu plik dołączony do wydania;
    - karta w menu pokazuje **4 ostatnie aktualizacje** (jak na grafice referencyjnej: data + tytuł + krótki opis),
      po języku gry (PL / EN); „Aktualizacje i nowości +” otwiera pełną listę; wpisy nowsze niż wersja gry oznaczone
      „nowsza wersja dostępna”;
    - w Ustawieniach opcja „Pobieraj dziennik z internetu” (domyślnie włączona), żeby dało się to wyłączyć.

## Makieta menu głównego

Artefakt (canvas Design): https://claude.ai/artifact/MB62QwRKUTNdFgjUL824nB — „OpenAirfix Rozszerzony — menu główne
(makieta)”, plansza 1920×1080, przełącznik języka w ustawieniach makiety.

Układ (wersja z 2026-12-03 08:27):
- **Nagłówek** (metalowa tabliczka z nitami, ukośna prawa krawędź): kokarda RAF, miejsce na logo Airfix (z gry),
  „OpenAirfix” kremowe z konturem, „EXTENDED” srebrne na ciemnej belce z czerwonymi paskami prędkości, dopisek PL
  „ROZSZERZONY”, z prawej tekst maszynowy (podtytuł, pkt 9).
- **Menu po lewej** (przyciski z metalu, ikony, strzałka): **Kontynuuj** (czerwony, z podpisem ostatniej rozgrywki),
  Kampania, Pojedyncze misje, **Pojedynek**, **Gra sieciowa** (dodane względem referencji), Hangar, Warsztat,
  Edytor poziomów, Ustawienia, O projekcie, Wyjście.
- **Karta „Wersja rozszerzona”** (papier, nity) — na dole przy hangarze: lista nowości (śmigłowce, F-16, baseny,
  generator, boty do 16 graczy, ekrany 21:9 / pady / mysz).
- **„Dziennik projektu”** — karta w prawym dolnym rogu, **4 ostatnie wpisy** + „Aktualizacje i nowości +” (pełna lista) (w grze: pobierany
  z GitHuba, tylko wpisy Rozszerzonego; bez internetu — ostatnia kopia / plik dołączony do wydania; pkt 23;
  makieta 11:53 wg referencji — szeroka karta 672×384 obok „Wersji rozszerzonej”: metalowa rama, zakładka z tytułem,
  po prawej „Aktualizacje i nowości +”, papierowa lista: miniatura, tytuł + NOWE, opis, data po prawej; PL / EN).
- **Pasek u dołu** (metal, skrzydlata kokarda w środku): prawdziwe liczby — 17 maszyn, 20 misji kampanii, 13 poziomów,
  2 baseny, 3 nowe maszyny, 16 graczy w sieci.
- Czcionki: Oswald, Barlow / Barlow Condensed, Special Elite (wolne licencje, częściowo już w `third_party/fonts`).

Proponowane mapowanie przycisków (do potwierdzenia): Kampania — lista kampanii (pkt 12); Pojedyncze misje — misje
ze scenariuszem (pkt 13);
Hangar — przegląd dostępnych maszyn (pkt 16); Warsztat — pokój malowania, później konstruktor (pkt 17); Edytor poziomów — dzisiejszy edytor z przyjaźniejszym sterowaniem (pkt 18); Pojedynek — zakładki „Gotowe mapy” / „Generator poziomów” (z zachowanymi mapami) + misje z generatora (pkt 14); Kontynuuj — wymaga zapamiętywania ostatniej rozgrywki (nowe); O projekcie — autorzy i licencje (pkt 19).

Technicznie (propozycja): nowe menu na zwykłym interfejsie Godota (Control), ostre w 3440×1440, układ dla 16:9 i 21:9,
zamiast dzisiejszych ekranów 640×480 skalowanych w górę.

## Makieta ekranu „Pojedynek” (2026-12-03 16:20)

Druga plansza w tym samym artefakcie (`Pojedynek.dc.html`, 1920×1080, ustawienia: język, zakładka). Układ:
- belka u góry: „◂ Menu główne”, tytuł „Pojedynek” z podtytułem, pilot;
- zakładki **„Gotowe mapy”** / **„Generator poziomów”** (pkt 14) nad papierowym panelem;
- „Gotowe mapy”: filtry Wszystkie / Z gry / Rozszerzony / Z edytora (z liczbą), siatka kart 4 × n: miniatura, znacznik
  pochodzenia, nazwa, zaznaczenie złotą ramką; poziomy z gry w makiecie mają zastępczy rysunek domu (w grze: podgląd
  renderowany lokalnie z danych gry — nie do repozytorium), baseny — rendery własne;
- „Generator poziomów”: rodzaj mapy (6 kafli: dom z gry, dom złożony, basen, dom z basenem, basen tropikalny, dom
  z basenem tropikalnym), trudność (łatwy / średni / trudny), ziarno z losowaniem, „Generuj”; podgląd wygenerowanej
  mapy ze znacznikiem „TYMCZASOWA” i notką o trwałości, „Zapisz mapę…” (nazwa nadawana przez gracza, pkt 14), lista
  „Zachowane mapy” (nazwa, rodzaj · trudność, data, usuń);
- prawy panel „Ustawienia pojedynku” (wspólny dla obu zakładek): wybrana mapa, maszyna z podglądem, boty, limit czasu,
  limit zestrzeleń, drużyny, życia, poziom botów; „Wstecz” i duży czerwony „Start”;
- pasek podpowiedzi klawiszy u dołu (Tab, ← →, Enter, Esc).

## Makieta ekranu „Kampania” (2026-12-03 17:05)

Trzecia plansza (`Kampania.dc.html`). Ekran „Pojedynek” wdrożony w Etapie 299 (start bez okna „Ustawienia gracza”).
- lewa kolumna: **lista kampanii** (pkt 12) — karty z kokardą, opisem i paskiem postępu: Alianci, Oś (oryginalne),
  Pearl Harbor (Rozszerzony, „WKRÓTCE”, liczba misji do ustalenia);
- środek (papier): **misje wybranej kampanii** 1–10 — ukończone (medal, można powtórzyć — dawna „Misja pojedyncza”,
  pkt 13), następna (zielona), zablokowane (kłódka); tytuły i odprawy w grze z danych gry gracza;
- prawa kolumna: **odprawa** wybranej misji — „teczka” z tekstem odprawy (maszynopis, pieczątka), cele / czas / medal,
  maszyna dozwolona w misji (z odprawy), „Pełna odprawa” (oryginalna książka odprawy ze zdjęciami) i „Start misji”;
- pasek klawiszy (↑ ↓ misja, Tab kampania, Enter, Esc).

## Stan wdrożenia (2026-12-03 21:15)

Wdrożone w grze: menu główne (298), Pojedynek (299), Kampania (300), Hangar (301), Ustawienia (302), śmigłowiec jak
dron (303), Gra sieciowa (304, nazwa serwera 306b), Piloci (305), Warsztat (306). Odłożone: „Pojedyncze misje” —
scenariusze kiedy indziej (decyzja użytkownika 21:11); konstruktor maszyn z części; kampania Pearl Harbor.

## Otwarte sprawy

- Menu główne (Etap 298) i „Pojedynek” (Etap 299) wdrożone. Makieta „Kampania” — czeka na uwagi użytkownika.
- Kampania „Pearl Harbor”: liczba misji — do ustalenia później.

## Przeniesione na dysk

2026-12-03 15:58: skrypty (`tools/modele/menu_tlo2.py`, `niebo.py`, `spitfire.py`, `tekstury_spit.py`), rendery
(`work/pomiary/etap298/`) i ten plik (`docs/E10_INTERFEJS_USTALENIA.md`). Etap 298 (nowe menu główne w grze) —
`docs/ROZSZERZONA.md`, commit bfc6038 na GitHubie.
