# Pytania otwarte

Stan: po Etapie 258 (2026-12-01). ~~Przekreślone~~ albo ✅ = rozstrzygnięte (szczegóły w dokumentach dziedzinowych).
Otwarte: brak — 52 i 54 zamknięte w Etapie 264 (R97), 66 w Etapie 265 (R98). Pozostałe punkty zamknięte.

## Formaty — CCF
1. ~~Transformacje i hierarchia~~ — absolutne, rodzic = `int_2` (Etap 1). ~~Materiał na wielokąt~~ — `material_reference`. ~~Czy wielokąty to trójkąty?~~ — tak (3 indeksy).
2. ~~Układ współrzędnych~~ — lewoskrętny (Etap 1). **Skala**: hipoteza 1 j. ≈ 0,21–0,27 m (meble; Spitfire ≈ zestaw 1:72) — ✅ bez znaczenia dla portu: jednostki gry
   przeniesione 1:1 (fizyka, kamera i poziomy liczą w jednostkach oryginału).
3. ~~Konwencja macierzy obrotu~~ — wektory wierszowe (D3D), rozstrzygnięte na AcKomet (Etap 2).
4. ~~Węzeł `thirdperson`~~ — definiuje układ aktora; w nim każdy z 14 samolotów ma nos w −Z (Etap 2). `ccf2gltf` eksportuje domyślnie w tym układzie.
5. ~~**`prop1` vs `prop2`**~~ — Etap 94: z kodu (AirCraft.type 0x1000689b…), FLIGHT_MODEL.md p. 7. Łopaty i tarcza rozmycia są wyświetlane jednocześnie; przełączanie zależy prawdopodobnie od obrotów silnika (logika gry). Niezgodne nawinięcie w łopatach i części kadłubów LOD — prawdopodobnie ścianki dwustronne (AcStuka: potwierdzone wspólne wierzchołki z normalnymi znoszącymi się). Czy oryginał renderuje je bez odrzucania tylnych ścianek?
6. ~~**`canopyin` / `canopyout`**~~ — Etap 94: napisu „canopy” nie ma w Dogfighter.exe, AfEngine.dll, Cc.dll ani
   w typach Game\Types — gra nie przełącza tych węzłów, obie owiewki są zawsze widoczne (jak w porcie) [kod].
7. ~~Pola materiału~~ — Etap 182 ✅: `0x2150` = (`+0x3c` rodzaj malowania, `+0x0` tryb cieniowania — D3DRS_SHADEMODE płaskie / Gouraud, `+0x4` **tryb mieszania** gtDirect3D: 0 bez mieszania, 1 rozjaśnianie, 2 mnożenie, 3 alfa SRCALPHA / INVSRCALPHA; przy `+0x4` = 4 render bierze z farby także alfę — w danych tylko 0 i 3), `float` (`+0x40`) = alfa wierzchołków wielokątów bez farby, `0x2151` / `0x2153` bez wpływu, `0x2152` rodzaj powierzchni (FILE_FORMATS.md „Etap 182”). Zostają: `vampire_mode`, lightmapy (`0x4310/0x4311`).
   Etap 170: `0x2151` (+0x1) zawsze 0, `0x2152` +0x60/+0x64 zawsze 0.5 (domyślne), `0x2153` pomijany przez loader [kod +
   pomiar, FILE_FORMATS.md]; zostaje czytający pola `+0x4` (0 / 3).
8. ~~`CcObject` w sekcji instancji powiela dane blueprintów — rola w modelach (instancjonowanie?).~~ ✅ Etap 228: tak — instancja (0x4100: identyfikator, blueprint siatki, pokój, flagi 0xF0B0 / 0xF0B1, widoczność +0x199) to kopia obiektu z własnym położeniem i pokojem (CcRoom::LoadSceneCcf, kopia 0x1000e875; FILE_FORMATS.md, Etapy 169–183) [kod].
8a. ~~Obroty niediagonalne meshy~~ ✅ Etap 170: FiatG50 `gun1/gun2` (±25° wokół Z), Zero `wing2_*` (~2,9° wokół X), Bf109 `muzzle4` (90° wokół Z) — konwencja wektorów wierszowych potwierdzona w kodzie (CcSRT::InheritParentSRT 0x1002bfd0: p·M) [kod]; porównanie obrazu w Wine — przy R37.
8b. ✅ Naklejki gracza (`sticker*` w `CcNull`, malarnia) — sposób nakładania na model (projekcja?) nieznany.
    **Etap 248 (audyt 3):** ✅ zamknięte — Etap 93 (R18): naklejki rysowane jak warstwy RenderLayerPolys z kodu (Cc 0x1001f8f0), projekcja z węzłów `sticker*`; gra sieciowa — Etapy 225, 245.
8c. ~~Punkt zaczepienia mebli~~ — korzeń z pola `MESH` (Etap 5: 88% stojących mebli na podłodze).
8d. ✅ Meshe poza poddrzewem obiektu: wersje zniszczone (`dest*` AuGrafZeppelin, WuEnterprise — rodzic spoza pliku), promień reflektora (`beam_LOD1`). Jak gra je wczytuje i przełącza?
    **Etap 248 (audyt 3):** otwarte → AUDYT **R91**.
    **Etap 250 (R91) ✅ [kod]:** SetParent tylko dla par z oboma kluczami w pliku (Cc 0x10028779…), jednostka z jednego planu (MakeInstance) — węzły `dest*` / `beam_LOD1` nie są tworzone ani przełączane (brak nazw w kodzie); port je pomija tak samo (FILE_FORMATS.md). Reflektor: mesh `beam` z kodu GroundUnit.type → nowa różnica R99 (GROUND_UNITS.md „Etap 250”).
8e. ~~`color1` materiału — kolor otoczenia?~~ — Etap 131: tak (CcMaterial +0x44, oświetlanie wierzchołków Cc 0x10016800…);
    światło mnoży teksturę w wartościach 0…1 ekranu (jak sRGB) — przyjęte w shaderze pokoju malowania [kod: gtDirect3D to DirectDraw 7 / Direct3D 7 (import DirectDrawCreateEx),
    bez konwersji sRGB — iloczyn liczony w wartościach ekranu].
8f. ✅ GTI z dwoma wariantami truecolor (9 plików `flap*`): który pokazuje gra? — Etap 168: pierwszy z listy formatów
    urządzenia (wyliczenie Direct3D, zależne od sterownika) [kod]; port bierze `argb8888` [uproszczenie].
    **Etap 248 (audyt 3):** ✅ zamknięte — Etap 168: wariant zależy od sterownika (lista formatów urządzenia) — nie da się go ustalić jednoznacznie; `argb8888` portu zostaje [uproszczenie].
8g. ✅ **Domy — wypalone oświetlenie**: czy gra mnoży teksturę przez kolor narożnika 1:1 (założenie konwertera)? Niektóre elementy (podpory, balustrada) są po stronie cienia prawie czarne — porównać ze zrzutem z gry.
    **Etap 248 (audyt 3):** ✅ zamknięte — Etap 139: zrzut z Wine = tekstura × kolor narożnika × 1.25 (rampa gamma `screen_gamma`), mnożenie 1:1 potwierdzone [kod + pomiar] (FILE_FORMATS.md).
8h. ✅ **Światła `CcLight`** (6 w `allied_1`, z `set_lightmap` i nazwą tekstury) — do czego gra ich używa (dynamiczne oświetlenie aktorów? lightmapy?). Pola `cc_object__some_bsp` w instancjach (46) — nieznane.
    **Etap 248 (audyt 3):** Etap 91: CcLight z `set_lightmap` = warstwa mapy światła na wielokątach pokoju (Cc 0x1001fdd0) ✅; Etap 230: obiekty dynamiczne ✅. Zostaje: `cc_object__some_bsp` instancji → AUDYT **R93**.
    **Etap 250 (R93) ✅ [kod]:** `cc_object__some_bsp` (0x4101) = dynamiczne BSP obiektu `+0x15c`; przy wczytaniu pomijane, gdy siatka ma już BSP (Cc 0x10028e8c) — FILE_FORMATS.md.
8i. ✅ **120 z 240 materiałów domu ma tryb BLEND** (tekstury z alfą: klamki, rygle, zasłony itp.); możliwe problemy z sortowaniem półprzezroczystości. Czy oryginał używał alfa-testu?
    **Etap 248 (audyt 3):** otwarte → AUDYT **R92**.
    **Etap 249 (R92) ✅ [kod]:** testu alfy brak (gtDirect3D ustawia tylko stany 7, 8, 9, 14, 19, 20, 22, 23, 26, 27, 47,
    0x88, 0x89 — Etap 182); wielokąty z mieszaniem (tryb ≠ 0) idą na listę sortowaną CcLinkSort i są rysowane w trybie
    głębi 3 (gtDirect3D 0x10003ccc: ZFUNC z testem, ZWRITEENABLE 0) — jak BLEND w Godocie; MASK portu dla alfy binarnej
    [uproszczenie] różni się tylko brzegiem tekseli (EFFECTS.md „Etap 249”).
8k. ✅ **Znak kąta roll w `.level`** — przyjęto zanegowany (jak pitch), ale tylko jeden rozstrzygający przypadek. Potwierdzić zrzutem z gry (`allied8`, łóżko na boku w pokoju dziecięcym) lub punktowo w kodzie budującym macierz.
    **Etap 248 (audyt 3):** otwarte → AUDYT **R90**.
    **Etap 249 (R90) ✅ [kod]:** znak zanegowany potwierdzony w kodzie — NfMission → CcAxisRot::Set(a1, a2, a3), macierz
    Cc 0x1000eae1: Rz(−a3)·Rx(−a1)·Ry(a2) (FILE_FORMATS.md „Etap 249”); port bez zmian.
8l. ✅ **`MODL`**: znaczenie 18–31 bajtów parametrów i nazw logicznych (`model*`, `tiger*`, `plrbase*`, `convoypath*`) — prawdopodobnie powiązane ze skryptami AFS (`GetActorByName`). **`IAOB`**: parametry (np. stan początkowy drzwi/światła). **`GCCS`**: unikatowe u32 na poziom — suma kontrolna?
    **Etap 248 (audyt 3):** Etap 194: GCCS = suma kontrolna poziomu z kodu ✅; Etap 170: kolejność IAOB, parametr otwarcia drzwi (AFS.md) ✅. Zostaje: reszta parametrów `MODL` / `IAOB` → AUDYT **R93**.
    **Etap 250 (R93) ✅:** parametry MODL i IAOB rozpoznane w Etapie 79 (tabela w FILE_FORMATS.md: drużyna, eskadra, AI, znajdźka, pobyt w pokoju, agresja; stany drzwi / klapy / okna / światła / rolety), kolejność IAOB i parametr otwarcia drzwi — Etap 170, GCCS — Etap 194; nic nie zostaje.
8j. ✅ Mgła pokojów (`cc_fog`: dwa floaty 1,0 / 200,0) — czy to odległości bliska/daleka? W `allied_1` wyłączona; nie przenoszona do Godota.
    **Etap 248 (audyt 3):** otwarte → AUDYT **R93**.
    **Etap 250 (R93) ✅ [kod]:** mgła pokoju trafia do CcRoom::SetFog, ale ekran gtDirect3D ma puste SetFog i nie włącza D3DRS_FOGENABLE — w grze (Direct3D) mgły nie ma; port bez mgły zgodny.

## Formaty — inne
9. ~~**GTI typ 4**~~ — Etap 148: tak (`ap88`, indeks + alfa). **Typ 6** — tylko czcionki `system*.fnt`, których gra nie używa
   (Etap 168, R52) — bez znaczenia dla portu. 12 plików z nadmiarowymi danymi na końcu — loader czyta tylko chunki do
   końca rozmiaru z nagłówka (0x100402c4…0x1004032e) [kod].
10. ~~**GTI `CRC0`**~~ — Etap 168: wygrywa ostatni chunk; suma służy tylko ponownemu użyciu tekstury w GtTextureGroup
    (Cc 0x10046d27…), bez wpływu na obraz (FILE_FORMATS.md „Wczytywanie w grze”).
11. ~~`.level`~~ — struktura rozpoznana (Etap 5), parametry w 8l; **`.world`:** ~~`LLST/LDAT`~~ (zarys radaru, Etap 162), ~~`FLRY`~~ (progi pięter radaru, Etap 162), `MMSK`; **`path.dat`:** `PDAT`.
12. ~~**`.msk`** — maski map edytora (ASCII).~~ ✅ Etap 228: opis nieaktualny — maska binarna 320×256 B, bajt = id pokoju, wczytywana w edytorze (0x42e470) i używana przy kliku w mapę (0x4290eb) (HOUSE_EDITOR.md, FILE_FORMATS.md) [kod].
13. ~~Priorytet nakładania pakietów językowych na `Resource.up`~~ — Etap 107 (audyt R34): ostatni pakiet z `Packlist.ini` (język) jest przeszukiwany pierwszy [kod, AfEngine 0x100454b0, UdsPack 0x10002280]; szczegóły w FILE_FORMATS.md.

## Logika (punktowa analiza binarna — później)
14. ~~Parametry samolotów~~ — 10 liczb na maszynę w `typeCreate` wtyczki `AirCraft.type` (Etap 11, `docs/BINARIES.md`). Otwarta: fizyka lotu (jak model lotu używa prędkości, sterowności, masy i pól `+0xe0/+0xe8/+0xec`).
15. ✅ (Etap 221: rozpoznane — WEAPONS.md, R22) Broń i pociski (`Projectiles.type`), system „tech bonus”.
16. ✅ (Etap 221: rozpoznane — AIR_AI.md, R13) AI (`AfAI*` w `AfEngine.dll`).
17. ~~Funkcje wbudowane i zdarzenia języka AFS~~ — tabela 74 funkcji, lekser i stałe w `docs/AFS.md` (Etap 10). Otwarta semantyka poszczególnych funkcji i model wykonania `action`/`wait`/`sync`.
18. ✅ (Etap 221: R2, Etap 210 — NETWORK.md) Protokół sieciowy multiplayer. Etap 72: tryb Pojedynek (Dogfight.mode) przeniesiony bez sieci, z botami — `docs/DOGFIGHT.md`; sieć otwarta.
19. ~~`Dogfighter.icd` — rola~~ — stara wersja programu zaszyfrowana SafeDisc; łatka z 2001 r. dała niezabezpieczony `Dogfighter.exe`. Nie analizujemy `.icd`.

## Techniczne / organizacyjne
20. ~~Czy przenosić kod cc-tools~~ — przeniesiono specyfikacje `.ksy` (z dwiema poprawkami dla C++) i wygenerowano parsery C++ (Etap 1).
21. ~~**godot-cpp wymaga Pythona przy budowaniu**~~ ✅ Etap 229: stan przyjęty — bindingi generowane przy budowie (Python 3.10 systemowy + narzędzia w `work/narzedzia/pyt`, budowa CMake `openairfix_gdext_install`) [projekt własny]; dawny opis: (generator bindingów). Opcje: zaakceptować dla modułu GDExtension (stan obecny), wersjonować wygenerowane bindingi albo budować GDExtension w CI.
22. ~~Przy pierwszym imporcie w trybie headless~~ ✅ Etap 229: nie powtarza się — czysta kopia projektu bez `.godot` (9064 pliki importu, 0 błędów): pierwszy i drugi import kończą się kodem 0 [pomiar]. Dawny opis: Godot 4.7.2 zakończył się przerwaniem (kod 134) **po** udanym imporcie i wczytaniu edytora; ponowne uruchomienie kończy się kodem 0. Do sprawdzenia, czy ma to związek z GDExtension (`reloadable = false`).
23. ~~Interakcja myszą `OrbitCamera3D` nie była testowana automatycznie~~ ✅ Etap 229: test `tests/orbit_camera_test.gd` (kółko z granicami, przeciąganie LPM / PPM, ograniczenie ±89°, odległość i kierunek do celu) — 11/11 [pomiar]. Dawny opis: (sprawdzono tylko ustawienie kamery przez kod C++). Wymaga ręcznego sprawdzenia w edytorze.
24. ~~[Treść utracona w Etapie 68]~~ — Etap 107 (audyt R35): nie do odtworzenia — kopie dokumentów (`tools/e90pre…`,
    `~/re/docs_e69…e76`, `*.e77pre…`) powstały po Etapie 68, a raporty projektu nie przytaczają tego punktu. Wszystkie
    otwarte sprawy techniczne z raportów Etapów 1–6 mają osobne punkty (2, 4, 5, 8a, 21, 22, 23), więc luka nie
    obejmuje znanej sprawy. Punkt zamknięty bez treści.
## Odłożone (Etap 59)
20. ✅ (Etap 221: R10, Etap 155 — prostowanie z kodu) **Jeepy wywracają się — AxisMission7 nie kończy się** (odłożone 2026-11-25 na prośbę użytkownika). Fizyka jazdy jest zgodna z odczytanym kodem, ale jeep (półwymiary 0.097 × 0.103 × 0.228) przewraca się w ostrych skrętach przy ~1.1 j./s. Pomiar w oryginale (AxisMission5, Willys01 na podwórku) nieudany — nie wystartowałem samolotem przez xdotool. Opcje: pomiar użytkownika (pilot `oatest5`, klawisze F4/F7/F8 w `work/gra_kopia/user.ini`), stabilizator [uproszczenie] po zgodzie, albo zostawienie. Szczegóły: `docs/GROUND_UNITS.md`, raport `claude/otwarte_problemy.md` w projekcie.

## Etap 60
21. ~~Pole +0xe8 pocisku przekazywane jako kierunek v wybuchu~~ — Etap 127: PhLine +0x40 = normalna płaszczyzny
    węzła BSP trafionego wielokąta (Cc 0x1003975b), normowana w NfProjectile::DetectCollisions (0x100360e8),
    zero bez trafienia BSP [kod]; port: `bl["hn"]` (`docs/WEAPONS.md`).
22. ✅ (Etap 221: R12, Etapy 163 / 183 / 184) Pokój węzła INS3 z `_level_room_of` bywa błędny (`fire_livingroom` → `frontyard`), a `room_of()` w salonie AM5
    zwraca `frontyard` (przybliżenie prostopadłościanami). Na efekty nie wpływa; do sprawdzenia przy pociskach
    wystrzelonych w salonie.
    Etap 111: oryginał bierze pokój obiektu INS3 z `CcSrtNode::GetRoom` (+0xf4; AfEngine 0x1002b3e3, Cc 0x1000ecd0)
    [kod]. W axis_5 węzły `fire_livingroom` i `mailbox1` leżą poza Rooms/ — port daje im przybliżenie room_of
    (`frontyard`); w axis_10 `fire_livingroom` jest w living_room. Do odczytania: kto w Cc.dll ustawia +0xf4 dla
    węzłów globalnych (SetRoom CcNull 0x1000ffd0 wołane wirtualnie).
    Etap 112: CcNull::SetRoom (0x1000fed0) ustawia +0xf4 i dopina węzeł do listy +0x18 pojemnika;
    CcWorld::GetNextGlobalNull (0x10011840) przechodzi najpierw listę +0x18 samego świata (węzły z GetRoom == świat),
    potem listy pokoi [kod]. Węzły spoza pokoi należą więc do świata — ich „pokój” to CcWorld, nie żaden CcRoom
    (→ Etap 119, niżej). Port daje im przybliżenie room_of (`frontyard` dla `fire_livingroom` w axis_5) [uproszczenie].
    Etap 119: ✅ dla węzłów spoza pokoi — `_level_room_of` zwraca znacznik świata `@world` (przy danych BSP).
    Pomiar (OA_ROOMDBG, 20 misji): 29 takich węzłów — `fire_livingroom` (13 światów), `elevator_garage` (allied_9,
    axis_8), `bathtub_3` (allied_5), `ironingboard` (axis_4), `mailbox` (allied_10), `mailbox1` (axis_5). Skutki
    z kodu: zgniecenie porównuje GetRoom pojazdu z GetRoom podnośnika (0x1000f298) — dla `elevator_garage` nigdy
    równe; AISetTargetActor(…, `elevator_garage`) w AxisMission8 — GetNodeByName(nazwa świata) nie znajduje węzła,
    GetNextLink = 0 → AI leci wprost do celu (AirCraft 0x1000b2bf → 0x1000b572) [kod]. Zostaje: pokój pocisków
    w salonie AM5 (`room_of`), opis z początku punktu.
    Etap 163: ✅ pokój pocisków — przy wystrzale pokój właściciela (Projectiles.type 0x10006ce1…, WEAPONS.md) [kod];
    `room_of` zostaje tylko dla punktów bez aktora (efekty, cel drogi AI bez aktora).
23. ~~`weapons_test` — test ParticleBeam bywa niestabilny~~ — Etap 130: błąd odtworzenia w teście („+1e-9” przy 2c tuż
    pod liczbą całkowitą); port ma teraz ładunek float32 i próg z rand() 0…32767 jak kod (`docs/WEAPONS.md`).

## Etap 61
24. ~~`AfVehicle::IsInWater`~~ — Etap 68: flaga +0x465 z odcinka ruchu przecinającego wielokąt wody (0x1001bcac…).
25. ~~Detal efektów `NfMain+0x13c`~~ — Etap 68: 0.01·`detail_effects` (1…100, AfEngine 0x1004a26d), z user.ini gracza.
26. ~~Pole krycia rzutnika FxWaterSplash~~ — Etap 68: +0xc4 to głębokość rzutu, +0xc8 natężenie warstwy (Cc.dll); krycie 1 − k.
27. ~~Trzy pozostałe wywołania FxDebrisBurst~~ — Etap 68: to tylko LoadType w konstruktorach typów (wstępne wczytanie), nie wysyłki.
## Etap 62
28. ~~FxABombExplosion — reszta update~~ — odczytana w Etapie 63. Otwarte: szablon chmury (+0x68). Kolor fali (vtable+0x58 = CcObject::SetColor, dodawany do wierzchołków) — Etap 66.
29. ~~AfImpactMark — czworokąt zamiast rzutnika~~ — Etap 90: rzutnik CcProjector na trójkątach pokoju (OQ 61). (brak Decal w gl_compatibility). Ślad przy trafieniu aktora — Etap 71
    (odcinek wzdłuż v w zasięgu rzutnika 0.8).

## Etap 63
30. ~~Rozmiar gwiazdy CcLensFlare~~ — Etap 70: RenderLensStar odczytany i przeniesiony; flara 15 elementów w grze
    nie występuje (EFFECTS.md, FxPersistentLight). Wcześniej: Etap 68: CcLensEffect::RenderLensFlare
    (Cc.dll 0x1000a470) rysuje w przestrzeni ekranu 15 elementów odblasku z atlasu 4×4 (tablice położeń 0x100590d0
    i rozmiarów 0x10059094) — odblaski ekranowe nieprzeniesione; rozmiar gwiazdy nadal do odczytania.
## Etap 64
31. ~~Kąty Eulera CcAxisRot — kolejność składania~~ — odczytane w Etapie 66 (Cc.dll 0x1000eae1: M = Rz·Rx·Ry, obroty
    wierszowe); poprawione znaki skrzynki i dźwigni (`docs/INTERACTIVES.md`).
32. ~~Generator odłamków szyby~~ — Etap 70: `NfParticleConeBurst` (0x1004cfb0), przeniesiony. Etap 69 wskazał
    błędnie generator walcowy.
33. ~~Baza jako kilku aktorów, tryb wybuchu świateł (0x87)~~ — Etap 65. Otwarte: pola zdarzenia 0xe3 FxExplosionAnim
    (rozmiar 1.4 i kierunek przyjęte z kolejności pól) oraz punktacja zniszczenia bazy (zdarzenia 0x20 / 0x25).
34. ~~Mnożnik liczby cząstek FxSmoke~~ — Etap 68: `detail_effects` (zob. 25).
35. ~~Wycieki ObjectDB przy wyjściu~~ — naprawione po Etapie 64: odtwarzania dźwięku (AudioStreamPlaybackWAV) i strumienie
    w statycznej pamięci podręcznej OaSound oraz węzeł OaMission w OaUi.mission (spoza drzewa). Wyjście przez
    `OaDisplay.quit` (patrz PROTOTYPE.md).

## Etap 69
36. ~~Kolor celownika~~ — Etap 70: cel-pojazd 0x7fffff00 z G −= 255·c, obiekt interaktywny biały z B −= 255·c
    (Refresh 0x100233ac…). Zostaje: wybór celu przybliżony. Wcześniej: Refresh ustawia +0x114 na 0x7fffff00 (żółty) dla celów, których vtable+0x98 = 0, i dodaje
    ftol(?) do bajtu koloru — nieodczytane; port rysuje zawsze biały 0x7fffffff. Podtrzymanie starego celu i test
    widoczności (PhLine) w wyborze celu — w porcie przybliżone `weapons.aim_target`.
37. ~~Warunek +0x460~~ — Etap 70: +0x460 = pojazd wyłączony (Deactivate 0x1001ff90 ustawia, Activate 0x1001ff80
    zeruje; też przy zniszczeniu 0x1001ef33, 0x1001f053). Port: celowniki tylko dla żywego gracza; ukrycie przy
    kamerze innej niż zza samolotu zostaje [uproszczenie].

## Etap 72
38. ~~Import Dogfight.mode 0x100040cc~~ — Etap 167: `NfPlayer::GetID` (+0x2c), ID = pierwsze wolne miejsce tablicy graczy
    serwera (AfEngine 0x1005c020); drużyna bez gry zespołowej = ID + 10, port zgodny (DOGFIGHT.md „Etap 167”).
39. ~~Zdarzenie 0x1c~~ — Etap 74: punkty gracza NfPlayer +0x34 += ±1 (0x10059142); w prototypie niewyświetlane.
    ~~Komunikat zestrzelenia i okno statusu~~ — Etap 73 (DOGFIGHT.md: teksty 133–138 wg zdrowia, okno 0x10002d30).
40. ~~Mapy `Game\Worlds\Dogfights`~~ — Etap 74: to światy 11 poziomów użytkownika (df_1…df_9); dane BSP w `converted/collision`.
41. ~~Zbieranie znajdźek przez AI~~ — Etap 73: AfPickup sprawdza wszystkich graczy; `AISetPickupPrio` (+0x350) nie jest nigdzie czytane — zwykłe AI nie podnosi i nie szuka znajdźek [kod].
42. ~~Wyciek 1 tekstury GL (ID 23, 5460 B) przy wyjściu z ekranu menu~~ — Etap 108 (audyt R6): kursor menu
    (`Input.set_custom_mouse_cursor`, frontend.gd) trzymał teksturę do końca procesu; `OaDisplay.quit` zdejmuje go
    przed zwolnieniem zasobów (tylko gdy ustawiony — znacznik `oa_custom_cursor`). Menu w OpenGL i headless: 0 wycieków.
    Otwarte: misje headless przy wyjściu czasem zgłaszają „1 ObjectDB instance was leaked” (bez nazwy klasy) — od
    co najmniej Etapu 101, w części przebiegów (zależne od chwili wyjścia).
    Etap 115: ✅ — po `OaUi.release()` w `OaDisplay.quit` rysowanie okien w ostatnich klatkach (np. okno wyniku,
    `mission_game._draw` → `OaUi.tex` → `read` → `setup`) tworzyło nowy OaMission spoza drzewa, którego nikt nie
    zwalniał (klasa z rozszerzenia, stąd pusta nazwa w `--verbose`). Po `release()` `setup` już go nie tworzy
    (`_released`), odczyt idzie z plików rozpakowanych. Misje (6 w regresji), pojedynek i menu: 0 wycieków.

## Etap 74
43. ~~Paleta kodów koloru `¤N` (0xa4 + znak) w tekstach interfejsu — renderer nieodnaleziony~~ — Etap 112: GtFont::Print
    (Cc 0x1003ee20) [kod]: ¤1 0xffffef00, ¤2 0xff4f4f4f, ¤3 0xffafafaf, ¤5 0xffefef00, inne (¤4, ¤0…) białe; bajty
    0x01…0x08 — czerwony, zielony, niebieski, żółty, purpurowy, turkusowy, biały, 0xffafafaf (`OaUi.CC_TEXT`,
    `CC_CTRL`). Zostaje: kontrolka tekstu okna pilota (przewijanie, krok wiersza) nierozebrana.
44. ✅ Rozbicia botów pojedynku (pilot AI kampanii) także z danymi BSP — 26 z 33 zniszczeń; przyczyna w zachowaniu AI
    nieustalona (nie stroić).
    Etap 163 (po trwałych sterach AI z Etapu 162; te same 4 poziomy, 5 botów, 160 s, `--seed=1`): 42 z 50 zniszczeń bez
    sprawcy (Dark_Jungle 7/11, Chimney_Sweep 13/15, A_Clean_Fight 12/14, Furnace_Party 10/10), część „przez ścianę”
    w piwnicy df_5. Bez zmian w porcie (nie stroić); do porównania z oryginałem dopiero przy grze sieciowej (R2).
    Etap 220: porównanie przez sieć — oryginał też rozbija boty „przez ścianę” (Bf109 52–111 s, Mustang 375–560 s),
    port w tym samym układzie: Bf109 91 s, Mustang 148 s – ponad 420 s zależnie od przebiegu (AIR_AI.md „Etap 220”).
    Rozbicia nie są różnicą portu ✅; statystyka trafień — AUDYT R61.
    **Etap 248 (audyt 3):** ✅ zamknięte — Etap 220: oryginał też rozbija boty „przez ścianę” — nie jest to różnica portu.

## Etap 75
45. ~~Pokój malowania~~ — Etap 76 (`docs/PAINTROOM.md`); kamuflaże i naklejki w grze działają
    (`docs/SKINS.md`). Porównanie nazw kamuflaży bez wielkości liter — [kod: import AfEngine 0x1007c508 = `_stricmp`, Etap 258].

## Etap 76
46. ~~Pokój malowania: pędzel/gumka, klawisze, kamera, rozmiary~~ — Etap 77 z kodu (odcinek 0x41d3a0, kamera
    0x41b4c0, klawisze 0x41bb00, `docs/PAINTROOM.md`). Zostaje: wektor +0x70 węzła naklejki (cel kamery widoku
    miejsca — przybliżony), kolor tła kamery.
    Etap 110: CcCamera w imporcie Dogfighter.exe nie ma ustawiacza tła (SetClippingDist, SetFov, SetRoom, SetCentre,
    SetWindow, SetScreen, PointAt, GetCameraData, Render). Argument `Render(bool)` (Cc 0x1001bb20) trafia do +0x91f
    i steruje łączeniem pokoi (0x1001c722), nie czyszczeniem. Kolor tła — otwarte (może pole CcCameraData albo
    domyślne czyszczenie renderera); port: czerń.
    Etap 120: ✅ wektor +0x70 — trzeci wiersz macierzy świata węzła (lokalna oś z), cel = położenie + 0.1·oś
    (0x41b57b…) [kod]. Zostaje kolor tła.
    Etap 126: ✅ kolor tła — czerń: ScreenClear Cc pusty, sterowniki czyszczą na czarno (gtDirect3D Clear kolor 0 /
    0xff000000, gt3DFX grBufferClear(0, …)) [kod] (PAINTROOM.md „Etap 126”).
47. ~~GuiStickerSetup~~ — Etap 78: GuiMultiplayer / GuiPlaneSetup / GuiStickerSetup w pojedynku
    (`docs/DOGFIGHT.md`), rysowanie AfWindow i gadżetów z kodu (`docs/GUI_AFENGINE.md`).

## Etap 78
48. ✅ (Etap 221: R4, Etap 86 — okna z `OaUi.af_window`) Okna menu prototypu (`OaUi.window` / `OaUi.button` w frontend.gd, okna misji) nadal rysowane przybliżoną ramką —
    do przeniesienia na `OaUi.af_window` tam, gdzie okno jest AfWindow z AfEngine (ekrany Dogfighter.exe mają
    własne kafle).
49. ✅ GadVertiDragbar — położenie i rozmiar znacznika oraz przewijanie kliknięciem w tor nieodczytane (dawniej
    przyjęte proporcjonalnie — z kodu od Etapu 110, niżej); GadImage, GadScrollPanel (okno statusu) — nierozebrane.
    Etap 110: GadVertiDragbar z kodu. Render 0x1006e000: obrazy 0x1f (góra), 0x20 (dół), 0x21 (tor, rozciągany),
    0x1e (znacznik, stała wysokość); y znacznika = góra + H(0x1f) + (tor − H(znacznika))·wartość (+0x7c). Input
    0x1006e270 (tablica 0x1006e41c): klawisze 0xc8 / 0xd0 → ∓krok (+0x80); naciśnięcie (5) na strzałkach ± krok,
    na torze → przeciąganie (+0x84 = 1); zwolnienie (6) kończy przeciąganie; kółko (9): wartość < 0 → +krok,
    inaczej −krok. Port: długość toru poprawiona (`ui_assets.gd`); klik w tor / przeciąganie — [uproszczenie].
    Zostają GadImage i GadScrollPanel.
    Etap 114: „GadScrollPanel” okna statusu pojedynku to GadListbox + GadVertiDragbar (Dogfight.mode 0x10002df0 /
    0x10002e53) — nazwa klasy w porcie była zgadnięta; zostaje GadImage oraz klik w tor / przeciąganie suwaka.
    **Etap 248 (audyt 3):** otwarte → AUDYT **R95**.
    ✅ **Etap 254:** GadImage z kodu (Render 0x100706a0: obraz w lewym górnym rogu albo wyśrodkowany przy +0x99, wpis
    listy z paskiem; SetImage 0x10070770: przy +0x98 rozmiar gadżetu = rozmiar obrazu) — port już zgodny (`af_image`);
    klik w tor i przeciąganie — Etapy 122–125.
50. ~~Kolejność osi CcAxisRot (Render GuiMultiplayer +0xd0/+0xd4/+0xd8)~~ ✅ Etap 228: macierz węzła (Cc 0x1000eaec…) przy trybie +0xdc = 0 — Z, X, Y mnożone z prawej, RotX / RotZ w kierunku −kąt (DOGFIGHT.md „Etap 228”) [kod]; światło GadScene — Etap 258 [kod]: CcLight punktowe (0, 1, 0), natężenie 1, zasięg 2, oświetlenie w wierzchołkach (DOGFIGHT.md).

## Etap 79
51. ✅ (Etap 221: R32, Etap 210 — GCCS z pliku, różnica algorytmu bez skutków) GCCS w `.level` (`docs/HOUSE_EDITOR.md`): algorytm z kodu zapisu daje wartości różne od plików z gry o stałą
    resztę (+691 na plik, +19700 na drzwi, +30 z roletą, Dark_Jungle +16) — przyczyna nieustalona (np. inna wersja programu
    przy tworzeniu poziomów), bez wpływu [uproszczenie]; port nie sprawdza GCCS (w grze tylko porównanie między graczami sieciowymi).
52. Edytor domu: rysowanie w trybie stałym tylko pokoju kamery (bez sąsiednich pokoi przez portale — RenderRoom
    0x1001c6a0 rekurencyjnie z przycinaniem CcScreenClip, Etap 170; Etap 171: jeden poziom przez bufor szablonu,
    porównanie z Wine przez otwarte przejście — zostaje), ~~kolizja kamery
    swobodnej fizyką Godota~~ (Etap 170: kula po BSP z kodu 0x42a4d0), alfa poprzedniej mapy przy przenikaniu (255 − a), przechył kamery w Godocie ze znakiem
    odwróconym przez odbicie Z, flaga NfMain +0x6a8 przy przechwyceniu myszy, światło za kamerą (+0x4e0, flaga
    pokoju +0x4c) — przybliżenia; rozmiar 46×170 przycisku „mebel” (0x431570) — obcięty do ekranu.
    **Etap 248 (audyt 3):** otwarte → AUDYT **R97**.
    ✅ **Etap 264:** portale (Etapy 171 / 185 / 186), przenikanie (0x42ec1f…), przechył (rachunek CcAxisRot) i światło za
    kamerą (OaObjLight) już z kodu; +0x6a8 — kursor ukryty przy trzymanym obiekcie (0x42c3a2) przeniesiony; przycisk
    46 × 170 obcięty do ekranu = prostokąt portu.
53. ~~Edytor domu, część B~~ — Etap 80 (wstawianie, przesuwanie, obrót, postawienie, podniesienie, usuwanie,
    pozycja startowa; `docs/HOUSE_EDITOR.md`); część C — Etap 81.

## Etap 80
54. Edytor domu: znak osi przód/tył przy przesuwaniu myszą (wiersz macierzy w 0x428442 / 0x42819e) — Etap 108:
    0x4283ef…0x4284b2: oś = trzeci wiersz macierzy z samego kursu kamery (`CcAxisRot::FromDirection(+0x58)`, x i z := 0,
    `RotateByAxisRot`), przesunięcie `+0x490 += oś · v · 0.02` (0x438f08), v = pole +0x10 zdarzenia myszy. Etap 109 ✅:
    AfEngine 0x10046cd0 — zdarzenie 7 przesuwa kursor w x (+0x6a0), 8 w y (+0x6a4, y w dół), więc v > 0 = ruch w prawo /
    w dół [kod]; edytor (0x427a1d, tablica 0x4289e8): zdarzenie 7 → 0x428285 (oś z wiersza +0x58 macierzy kamery =
    „prawo”), 8 → 0x427a24 / 0x42819e (oś z −(+0x70) = −„przód”) — ruch myszy w dół przysuwa obiekt [kod; wiersze
    +0x58 / +0x70 = osie lokalne — CcSrtNode::GetWorldRelation Cc 0x1000e440, Etap 120]; port (`b.x·rel.x`, `b.z·rel.y`) zgodny; spadanie
    stawianego obiektu (+0x48d, prędkość² > 45 usuwa) — zastąpione opuszczeniem na podłogę, ~~kolizja OBB obiektu z BSP —
    fizyką Godota~~ (Etap 170: 0x42ce10 z kodu), aktywna zakładka okna wyboru.
    **Etap 248 (audyt 3):** Etap 109: znak osi ✅; Etap 170: kolizja OBB z kodu ✅. Zostaje: spadanie stawianego obiektu (opuszczenie na podłogę) → AUDYT **R97**; aktywna zakładka okna wyboru ✅ Etap 258
    [kod 0x432a35…0x432b52]. ✅ **Etap 264:** spadanie klatka po klatce z kodu (0x428b04…, 0x42c5d0, 0x42ce10).

## Etap 81
55. Edytor domu: ~~kolejność listy obiektów interaktywnych (CcWorld::GetNextGlobalNull)~~ ✅ Etap 170 (kolejność z kodu,
    zgodna z IAOB 10/11 poziomów; Chaos_And_Disorder — drzwi coalshaft nie są INS3 w df_8); wygląd klapy, ~~okna~~
    (Etap 170: normal / broken), ~~rolety~~ (Etap 170: brak wyglądu w kodzie) i węzłów on/off włącznika w edytorze; wartości +0x20…+0x34 klapy; ~~kierunek obrotu drzwi w edytorze (znak −π
    w 0x433680 wobec +π w grze)~~ — Etap 108 [kod]: cel +0x24 = deg·(1/180)·(−π), ale wygląd (vtable[3] 0x4337d0) obraca
    o −(+0x28) (`fchs` 0x433831), więc wypadkowo +π·deg/180 jak w grze — port (`deg_to_rad(−swing)` w edytorze i w grze)
    zgodny; ~~edytor dochodzi do kąta płynnie (+0x28 += (+0x24 − +0x28)·dt), port od razu~~ (Etap 170: płynnie);
    ~~wygląd GadHorizDragbar~~ (Etap 170: Render 0x1006d950 z kodu); odznaczanie zamka w grupie wyłącznej.

## Etap 85
56. ✅ (Etap 223 — wiersz z kodu: dwa klawisze w x 160 / 300, czekanie po kliku w zaznaczony wiersz, Zastosuj =
    controls_reset + wiersze; GUI_AFENGINE.md „Etap 223”) Okno Opcje: sposób przebindowania klawisza w liście (nie odczytano go z kodu; port: klik w wiersz + klawisz, Esc anuluje); układ kolumny klawiszy w liście
    (port: od x = 200 px); czy Anuluj po Zastosuj cofa zastosowane zmiany (port: nie); długa polska etykieta
    „Oczekiwanie na pusty sygnał pionowy” nachodzi na przełącznik przy x 245 — do porównania w Wine (R37).

## Etap 86
57. ✅ Okna pilotów i menu w grze: klawisze (Enter / Esc / strzałki — port przyjmuje), ~~licznik Esc menu w grze (+0x98,
    wznowienie po > 2 zdarzeniach — port wznawia od razu)~~ (Etap 227: z kodu 0x405760, zamknięcie przy puszczeniu drugiego Esc), zdarzenie 6 listy (port: klik w wpis zatwierdza), czy
    MmLogin pojawia się przy każdym utworzeniu menu głównego (port: tylko przy uruchomieniu; po misji, malowaniu
    i edytorze — menu), kolejność rysowania nakładających się przycisków, dzielenie tekstu GadTextbox, zaznaczenie
    zdjęcia po ListImages (port: pierwsze), kursor GadTextEdit, ~~znacznik suwaka poziomego~~ (Etap 223: Input
    GadHorizDragbar z kodu); ~~GadButton puszczony poza gadżetem też wysyła „puszczony” (0x1006beeb) — czy okna to
    wykonują (port: nie) — do sprawdzenia w Wine~~ (Etap 236: tak — w Wine „Informacje” w MmLogin otwiera kartę pilota
    po wciśnięciu na przycisku i puszczeniu ~80 px wyżej; samo wciśnięcie nic nie robi [pomiar]; port poprawiony).
    **Etap 248 (audyt 3):** otwarte → AUDYT **R95**.
    ✅ **Etap 254 [kod]:** zdarzenie 6 listy — GadListbox::Input (0x10070fe0) go nie obsługuje, wpis (0x10070ce0) przy 5
    tylko zaznacza — klik w wpis niczego nie zatwierdza (port zgodny; zatwierdza tylko ImStandard, Etap 227); MmLogin
    tworzy tylko konstruktor menu głównego (0x409433, jedyne wywołanie 0x4110d9 przy starcie) i Esc w menu (0x409a37) —
    po misji, malowaniu i edytorze menu bez logowania (port zgodny); kolejność rysowania dzieci: konstruktor dopisuje
    na początek listy (0x10073d3c), RenderWindow rysuje od głowy (0x10074b12) — ostatnio utworzony pod pozostałymi;
    dzielenie tekstu GadTextbox — Etap 117; zaznaczenie po ListImages: wpisy na początek listy, Select każdego —
    zaznaczone ostatnie wyliczone = pierwsze na liście (MmNewPilot: pilot09 w Wine) — port poprawiony; kursor
    GadTextEdit z Render 0x10073330 (x + szer. + 2, 1 × wys., alfa +8 na klatkę; tekst aktywny przewijany, nieaktywny
    obcięty i półprzezroczysty) — port poprawiony.

## Etap 87
58. ✅ (Etap 221: Etapy 97 / 151 — mysz względna i zapis kursora) Porównanie w Wine: kursor gry (DirectInput) nie reaguje na mysz z narzędzia testowego (xdotool, tryb absolutny
    i względny) — klawiatura działa. Bez myszy nie porównano: MmOptions, MmNewPilot, okien pytań, menu w grze,
    okna końca misji, pokoju malowania i edytora. Do sprawdzenia: Shift+Tab, kolor napisu GadCheckbox przy fokusie,
    klawisze w innych oknach, czy klik ustawia fokus, wygląd zaznaczenia na liście zdjęć.
    **Etap 97 — rozwiązane:** kursor menu (0x408d60: zdarzenia DirectInput 5/6, przyrost kwadratowy) rusza się od
    ruchów względnych narzędzia (`gra_mysz`), także od skoku wskaźnika X11; zatrzymuje się, gdy wskaźnik X11 dojdzie do
    krawędzi. Sposób: cykl „+20 px, 4 × −5 px” w jednej osi daje ~30 px kursora przy stałym położeniu wskaźnika.

## Etap 88
59. ✅ Sterowanie: flagi „mouseview” / „mouseinvert” (polecenia 0x10 / 0x11 → +0x20 / +0x21 obiektu poleceń) — nie
    znaleziono użycia w locie; ~~przypisanie osi przepustnicy~~ (Etap 223: oś Z, gdy jest, inaczej suwak — z kodu); format
    GtImage::Convert(7) zrzutu (port: 24 bity); szybkość kursora menu (`mouse_sensitivity`: pos += s·0.001·dx·|dx|)
    — port używa kursora systemowego; obsługa przycisków myszy w locie (zdarzenia 5/6/10/11 → wiązania mbutton).
    **Etap 248 (audyt 3):** otwarte → AUDYT **R96**.
    ✅ **Etap 253:** flagi = bajty gra+0x38 / +0x39 (0x4136b3 / 0x4136f8; this = gra+0x18), domyślnie 1 (0x41277a),
    odczyt tylko w zapisie user.ini (0x412e33 / 0x412e5f) — w locie bez skutku [kod]; przyciski myszy: zdarzenia 5 / 6
    (AfEngine NfMain::Input: 5 wciśnięcie, 6 puszczenie, 7 / 8 ruch X / Y) → tablica NfMain+0x554, indeks = przycisk
    DirectInput, „bind mbuttonN” N = 0…9 (0x4127ec), 10 / 11 = joystick (+0x578) [kod]; kursor menu: tylko gdy widoczny
    (+0x6a8), pos += s·0.001·d·|d|, obcięcie [0, szer.−1], domyślnie „set mouse_sensitivity 100” (0x10044653) [kod],
    w Wine krok 1 → 0.1 px, 5 → 2.5, 20 → 40 [pomiar]; zrzut: GtTga::Save (Cc 0x10047630) konwertuje do 0x14 (24 bity)
    albo 8 (32 bity), nagłówek typ 2, opis 0x20 [kod].

## Etap 89
60. ✅ Licznik GadCounter: rysowanie bębna o wartości ujemnej (port: zawinięcie do końca obrazu `digits`), kolejność
    rysowania liczników wiersza (port: „razem” z tłem pod pozostałymi), przewijanie listy wyników przy > 7 wierszach,
    styl ramki listy (+0x70 = 0 — bez wypełnienia). ~~AfAIrouter: pełny odpowiednik BuildPaths z pamięcią wyników.~~ (Etap 228 — z kodu, AIR_AI.md)
    **Etap 248 (audyt 3):** otwarte → AUDYT **R95**.
    ✅ **Etap 254 [kod + obraz]:** bęben ujemny — wycinek bęben·11 z teksturą zawijaną (gtDirect3D bez ADDRESS = WRAP):
    y < 0 czyta dół obrazu `digits` 16×128 (wiersze 121–127 puste) — port poprawiony (wcześniej fposmod → dół „9”);
    kolejność liczników wiersza z kodu (razem, punkty, liczba, ikona — 0x406a7e…, dzieci od głowy); przewijanie
    > 7 wierszy i ramka +0x70 = 0 — już z kodu (Etap 166).

## Etap 90
61. ✅ CcProjector: znaczenie bajtu +0x71 (zerowany przed PaintProjection w AfImpactMark i FxWaterSplash), argumentu
    bool PaintProjection (port: tylko wielokąty pokoju, bez obiektów dynamicznych), czy rzut przechodzi przez portale
    do sąsiednich pokoi (port: nie), mieszanie warstwy bez SetPartial (port: alfa).
    Etap 146: ✅ `+0x71` = rzutnik włączony (AddAffectingProjectors pomija rzutnik z 0; AfVehicle chowa nim cień;
    AfImpactMark / FxWaterSplash zerują go, bo malują jednorazowo przez PaintProjection, nie jako rzutnik pokoju);
    ✅ tryby mieszania: 1 rozjaśnianie (domyślny), 2 mnożenie, 3 alfa (SetPartial) — EFFECTS.md „Etap 146”. Ślady
    i cienie są w trybie 3 — port zgodny. Otwarte: argument bool PaintProjection, portale. CcLight z af_lightmap_1 —
    rzut mapy światła (port: OmniLight3D). Limit 4096 zmiennych instancji shaderów w trybie Compatibility (xvfb /
    llvmpipe) przekraczany przy wielu sprite'ach naraz (np. OA_FIRE) — błąd istniał przed Etapem 90.
    **Etap 248 (audyt 3):** Etap 146: +0x71 i tryby mieszania ✅. Zostaje: argument bool PaintProjection, rzut przez portale → AUDYT **R94**.
    **Etap 250 (R94) ✅ [kod]:** bool PaintProjection = malowanie tylko strony zwróconej do rzutnika (true — naklejki, false — ślady, zmarszczki), PhOBB przechodzi przez portale — oba przeniesione do portu (EFFECTS.md „Etap 250”); obiekty z dynamicznym BSP bez śladów [uproszczenie].

## Etap 91
62. ✅ Warstwy mapy światła: kolor materiału wielokąta (+0x50…; port 1), tryb oświetlenia materiału +0x3c (port:
    wszystkie), flaga siatki +0x112 / obiektu +0x140, czy światło obejmuje pokoje za portalami (port: nie), obiekty
    dynamiczne (samoloty, pojazdy — port: nie). Jasność ognia w kominku (FxFire: drugie światło 1.5R, warstwa na
    całym palenisku) — do porównania z oryginałem w Wine. Promień drugiego światła FxFire nie odczytany w tym etapie
    (port: 1.5R z wcześniejszych etapów).
    **Etap 230 (częściowo z kodu):** kolor materiału = color2 (+0x50), tryb +0x3c ≠ 0, światła pokoju obiektu i świata
    (bez pokoi za portalami), obiekty dynamiczne — tak (AddAffectingLights 0x10021150); port odwzorowuje to na siatkach
    rysowanych. ~~Otwarte: flagi +0x112 / +0x140 i +0x154 dla świateł efektów~~ (Etap 231: +0x154 efektów = 0 z konstruktora,
    +0x112 = SetPortal — portale typu 0 bez warstwy, kula obiektu z GetCurrentRadius, tylne ściany odrzucane) [kod];
    ~~otwarte: porównanie jasności z oryginałem w Wine~~ (Etap 237: porównane — ogień w kominku AxisMission5; drugie światła
    efektów są bez mapy, port poprawiony, jasność ścian i polan zgodna z grą co do ~10–20 % [pomiar + kod]).
    **Etap 248 (audyt 3):** ✅ zamknięte — Etapy 230, 231, 237: wszystkie części zamknięte (kod AddAffectingLights, SetPortal, pomiar kominka w Wine).

## Etap 92
63. ✅ (Etap 226 — kod; klasy z `+0x3b8` = 0 i ciała z wielokątów → R72 / R87, Etapy 226 / 229) Etap 226 (część 1 ✅ [kod]): pętla wybuchu (AfFX 0x10006c94…0x10006d29) przegląda listę aktorów silnika (NfEngine
    `+0x1c`) z jedynym warunkiem IsActive i wysyła NfEventImpulse 0x7b każdemu w promieniu — także obiektom
    interaktywnym; AfInteractive::HandleEvent (AfEngine 0x10015930, „IntAct”) przy `+0x3b8` = 0 zeruje `+0x3c0/+0x3c4`
    i woła CcRigidBody::ApplyImpulse(0.1·impuls) bryły `+0x220` (0x10016b49…); klapa (0x1001207b) dodaje ±4e-7·Δy·…
    do prędkości kątowej `+0x3e0`. Port pomija impuls dla obiektów interaktywnych (bez bryły sztywnej) [uproszczenie];
    które klasy mają `+0x3b8` = 0 (konstruktory 0x10007fcb…0x100119e7) — do ustalenia przy R87.
    Pytanie pierwotne: czy pętla wybuchu (FxExplosionAnim 0x10006c71…) wysyła impuls 0x7b także obiektom interaktywnym (port: tylko
    pojazdom; klapa strychu ma obsługę 0x7b, ale efekt jest rzędu 1e-4 rad/s). Początkowa wartość licznika trafień
    podnośnika +0x3f4 (port: 1 s — pierwsze trafienie działa po 1 s od startu). Pole +0x7c macierzy odłamka szyby
    (0x100151ec: stała / (x·skala)²) — nieużywane w porcie.

## Etap 93
64. ✅ Warstwy tekstury: tryb adresowania tekstury poza u, v ∈ [0, 1] (port: odrzucenie), znaczenie SetPartial
    (port: mieszanie alfa jak dotąd), czy lista warstw materiału zawiera tylko wielokąty zwrócone do kamery (port:
    naklejki z cull_back, ślady i zmarszczki bez odrzucania tylnych ścian).
    Etap 146: ✅ SetPartial = tryb mieszania 3 (SRCALPHA / INVSRCALPHA, gtDirect3D 0x10004520 / 0x10004550) — to,
    co port robi; domyślny tryb 1 to rozjaśnianie „screen”.
    Etap 232: kolejność warstw z kodu CcCamera::Render — warstwy tekstury i map światła w RenderLayerPolys po wielokątach
    bez mieszania, przed listą sortowaną; warstwy tekstury wielokątów z mieszaniem w drugim RenderLayerPolys [kod].
    Wielokąty tylnych ścian nie trafiają do list (0x10020058, Etap 231) — także ich warstwy.
    **Etap 248 (audyt 3):** Etap 146: SetPartial ✅; Etapy 231–232: tylne ściany i kolejność warstw ✅. Zostaje: tryb adresowania poza u, v ∈ [0, 1] → AUDYT **R92**.
    **Etap 249 (R92) ✅ [kod + pomiar Wine]:** sterownik nie ustawia D3DTSS_ADDRESS* (stany etapu tekstury tylko 1–6, 0xb,
    0x10–0x12), więc obowiązuje domyślne zawijanie D3D; warstwy z listy +0x20 (naklejki, ślady, mapy światła) są przycinane
    do u, v ∈ [0, 1] i alfy (Cc 0x1001ee00 — 6 płaszczyzn). Rzutniki pokoju (0x1001f8f0) przycinają tylko alfę, ale pomiar
    w Wine (półwymiary rzutnika cienia zmniejszone w pamięci do 0.06 / 0.15 na pasie i na dywanie) nie pokazuje powtórzeń
    cienia — wynik jak odrzucenie poza [0, 1] w porcie (EFFECTS.md „Etap 249”).

## Etap 95
65. ~~Model lotu: dokładna postać czynników `f`~~ — Etap 163: zamknięte — `f` odczytane w Etapie 36
    (0x100043d4…0x10004409, sprawdzone ponownie objdump), krok 9 w Etapie 29 (0x100049b1…0x10004d31); opis kroków 8–9
    w FLIGHT_MODEL.md był nieaktualny. Pierwotnie: dokładna postać czynników `f` i składowych prędkości w krokach 5, 8, 9 (Ghidra nie tworzy funkcji
    0x10003f40, dekompilacja niedostępna — odczyt ręczny); nawigacja menu oryginału w Wine bez myszy (klik nie
    dociera, OQ 58) — nowe nagranie lotu niemożliwe; porównania z Etapów 23, 38, 39 pozostają odniesieniem.
    Etap 97: nagranie możliwe (`path.dat`, mysz — OQ 58); rozbieg AlliedMission1 zgodny, różnice → OQ 67, 68.

## Etap 96
66. Dźwięki: czas życia efektów wyładowania Tesli / działa cząsteczkowego (pętle „engine”/„impact” — port 0.25 s
    po ostatnim wyładowaniu); dźwięki odprawy w porcie (osobny ekran, w oryginale ten sam obiekt co wybór misji);
    znaczenie okna 0x404c10 z próbką „hidden”. Wskazówka do pomiarów w Wine: Dogfighter.exe przy wyborze misji
    wykonuje `set mission %sMission%d`, `set briefing …`, `set force_mission true` (0x401700…) — może pozwolić
    uruchomić misję z `user.ini` kopii roboczej bez myszy (do sprawdzenia).
    Etap 97: sprawdzone — po zamknięciu wyboru misji exe wykonuje `server` i `mode Singleplayer` (0x411416…0x41142c);
    te polecenia w `user.ini` (z `set mission …`, `set playerairforce …`) uruchamiają misję, ale pod oknem logowania
    pilota (frontend zawsze się otwiera, klawisze idą do okna). Wystarcza mysz (OQ 58).
    **Etap 248 (audyt 3):** otwarte → AUDYT **R98**.
    ✅ **Etap 265 [kod]:** pętle „engine” / „impact” trwają przez czas włączonej wiązki (Projectiles 0x100117e0 / 0x1000ef40 →
    Start 0x10004ee0 / 0x100065b0, Stop 0x10004fe0 / 0x100066c0; „impact” przy trafionym aktorze 0x10005960); dźwięki odprawy —
    ten sam obiekt i podział z Etapu 257; 0x404c10 = AfCheatCallback (kody „prometheus” / „icarus”, `hidden` = przyjęcie kodu).

## Etap 97
67. ✅ (Etap 221: R47, Etap 160) Zderzenie czołowe ze ścianą (R47): co w oryginale daje obrót +0.4 rad w odchyleniu w 0.1 s po kontakcie z
    drzwiami (kąt podejścia 4°) — punkt przyłożenia impulsu `StaticCollision`, tensor bezwładności, kolejność
    kontaktów OBB — i dlaczego sondy 5/6 nie stawiają oryginału dęba (port: pionowo po ~0.4 s).
    Etap 98: tensor, impuls, `Derive`, `ApplyForce` zgodne z portem; uderzana jest ściana `walls_kid` (x = 3.75).
    Trop: oś normalnej w `GetCollisionAndBestFree` używa zapisanej normalnej (+0x38) — w danych Cc zwrot do pokoju,
    w porcie przeciwny. Do sprawdzenia: pole +0x38 wpisu z `PhMesh::GetCollisionList` (0x1002eba0); eksperyment
    `OA_CC_NORMAL=1` zgodny tylko w pierwszej sekundzie po kontakcie.
    Etap 99: trop obalony na danych (n w głąb bryły w Cc i w porcie). Znaleziona bramka wykrywania zderzeń samolotu
    (licznik +0x414, co ~3 kroki przy 3 j./s) — przeniesiona; rozbieg zgodny do 0.02 j. Zostaje rozkład wyniku zderzenia:
    port 9/12 zniszczeń (wypchnięcie osią „góra” przez podłogę), oryginał 2/2 przeżył — potrzeba więcej przejazdów
    oryginału (różne chwile startu) i sprawdzenia, czy podłoga trafia na listę kontaktów po pierwszym przesunięciu.
    Etap 103: główna przyczyna z kodu — OBB samolotu obrócony o 45° wokół osi „góra” (GetOBB 0x10007670); port: bez
    obrotu. Po poprawce samolot przeżywa i zostaje przy ścianie; zniszczenia 3/6 postojów. Otwarte: znak pochylenia
    tuż przed uderzeniem (górny / dolny narożnik nosa jako punkt kontaktu) — z rozbiegu (R20, R48).
    Etap 100: oryginał deterministyczny (przejazd D = B przesunięty o 0.5 s); podłoga jest na liście, ale SAT stawia OBB
    pod nią; dodany licznik sond 250 po kontakcie (0x10008051). Port po postoju nadal się wspina — następny krok: ten sam
    stan początkowy co oryginał (R48: pełznięcie i wysokość), potem porównanie kontaktów krok po kroku.
68. ✅ (Etap 221: R48, Etapy 101 / 105 / 106; licznik raz na klatkę u pojazdów naziemnych — AUDYT R71) Postój (R48): ~~oryginał stoi 2.1 cm wyżej~~ — Etap 101: samolot stoi na `strip_LOD2` (siatki LOD mają własne
    kolizje, niezależnie od `detail_objects`); port 13.196 = oryginał. Otwarte: pełznięcie portu ~0.03 j./s w tył
    (oryginał stoi) — tarcie spoczynkowe / próg prędkości.
    Etap 104: w kodzie sił, sond, tłumienia i bramek AfVehicle nie ma progu ani uśpienia; pełznięcie wynika z ciężaru
    wzdłuż kadłuba przy nosie +0.033 (≈ 0.028 j./s z wzorów). Do sprawdzenia: geometria pasa pod sondami (próg),
    stan silnika przy starcie misji.
    Etap 105: ✅ przyczyna z kodu — uśpienie AfVehicle (licznik spoczynku +0x458 ≥ 2000 ms, 0x1001c1cf…, start 1999);
    port: `rest_ms_`. Pełznięcie usunięte, różnica miejsca spoczynku 0.015 j. Otwarte: licznik dla pojazdów
    naziemnych / pływających portu.
    Ogon `path.dat` z oryginału: Save zapisuje pojemność bufora (+0x24), więc ostatnie bajty PDAT bywają śmieciami.

## Etap 133
70. ✅ (Etap 221: R54 / R58, Etapy 134 / 181 — farba portu = gra) Kolory narożników po `CcWorld::VertexPaint(true)` przy wczytaniu kampanii (PaintObject z cieniami BSP) a kolory
    zapisane w CCF: wzór bez cieni różni się średnio o 0.24 — co dokładnie liczy PaintObject (tryby 1 / 2 bajtu +0x3c
    materiału, zasłonięcie, warstwy) i jak wygląda wynik w grze (R54).
    Etap 134: ✅ co liczy PaintObject — odczytane (FILE_FORMATS „Kolory narożników przeliczane przy wczytaniu”); kolory
    z pliku = ten sam algorytm bez cieni (światła pokoju i pokoi połączonych portalem, każdy portal osobno; 29 poziomów,
    99.9–100 % narożników). Otwarte: wygląd cieni w grze (zrzut z Wine) — zasłonięcie w porcie uproszczone.
    Etap 135: dodane zamrażanie (CcRoom::Freeze) i zasłanianie przez obiekty z dynamicznym BSP; próba zrzutu w Wine
    nieudana — kursor gry w menu nie reagował na ruchy względne (xdotool) w tej sesji. Otwarte jak wyżej.
    Etap 136: reguła jednostronności poprawiona (zasłania wielokąt trafiony od strony oświetlanej); druga próba w Wine —
    ruchy myszy nie docierają do gry. Otwarte: obraz z gry.

## Etap 146
71. ✅ (Etap 161) Rzutnik dodany do pokoju (CcProjector::AddToRoom — cień pojazdu) maluje przy rysowaniu tylko obiekty z `+0x19a`
    (statyczne: flaga z pliku albo CcRoom::Freeze; CcRoom::AddVisibleObjectsToRenderList 0x10020ec4 / 0x10020eed).
    Zrzut z gry (AlliedMission1) pokazuje cień na pasie GuAllyBase, który w pliku nie ma flagi statycznej
    (0 z 85 instancji, Etap 141), a jego oświetlenie zgadza się z liczeniem na bieżąco (Etap 141 — to samo dałoby
    jednak malowanie przy wczytaniu). Do ustalenia: czy obiekty baz są zamrażane / statyczne w czasie gry (kolejność
    tworzenia aktorów i Freeze), czy pas trafia do statycznego BSP pokoju. Port: maluje wszystkie widoczne obiekty
    poziomu [uproszczenie], zgodnie ze zrzutem. Kolejność wczytania misji (NfMission 0x1002e7f6…): „Building…” →
    CcWorld::FreezeAll (0x1002e81f) → „Painting rooms…” → VertexPaint (0x1002e842) → „Creating instances…” [kod];
    geometria bazy jest w scenie poziomu przed FreezeAll, ale pod węzłem `ally_base` z danymi węzła, który według
    Etapu 135 chroni przed zamrożeniem — do sprawdzenia warunek FreezeAll dla tej gałęzi.
    Etap 224 (R75): w kids_room siatki bazy bez `ccf_static`, znaczniki z `ccf_static` [pomiar]; port bez zmian.
    Etap 147: GuAllyBase.ccf — 85 chunków 0xF0B0, wszystkie z wartością 0, żadnego dynamicznego BSP (Freeze go nie
    dotyczy) [pomiar]; poza CcRoom::Freeze i LoadSceneCcf nikt nie zapisuje `+0x19a` (przegląd AfEngine, typów, EXE).
    Głębia (gtDirect3D 0x10003bf0, vtable +0x18): tryb 1 — test ≤ i zapis (obiekty), 3 — test bez zapisu (warstwy
    0x1001e485 → RenderLayerPolys), więc cień na podłodze pod pasem byłby zasłonięty. Pomiar zrzutu: pas skrzydeł cienia
    w grze w wierszu 441, w porcie (cień na pasie) 444; cień na podłodze (0.08 j. niżej) leżałby ~56 px niżej
    [pomiar `work/pomiary/etap147/cien_zoom_gra_port_tekstura.png`] — w grze cień leży na pasie. Sprzeczność z kodem
    zostaje; port bez zmian.

## Etap 147
    Etap 161 ✅ [pomiar w pamięci gry]: (1) w AlliedMission1 podmiana skoku `je` po teście `+0x19a` (Cc 0x10020ecc /
    0x10020ef5, w procesie Cc pod 0x710000) na `jmp` usuwa cień samolotu z pasa — cień na pasie idzie więc ścieżką
    AddAffectingProjectors i pas ma w czasie gry `+0x19a` ≠ 0; (2) podmiana zapisu `+0x19a := 1` w CcRoom::Freeze
    (0x1002197d) na 0 przed startem misji daje czarny obraz bez domu, hangaru i pasa — wszystkie te obiekty są
    zamrażane przy wczytaniu (Freeze czyści `+0x198`, więc bez `+0x19a` obiekt nie jest rysowany wcale). Warunek
    Freeze: `+0x198` ≠ 0 (ResetMembers 0x10014d52 ustawia 1) i brak przodka z vtable+0x44, `+0x160`, `+0x15c` ≠ 0
    [kod]. Wniosek: pas jest statyczny przez FreezeAll; port (cień na wszystkich widocznych obiektach poziomu) zgodny dla
    pasa. Zapisy `+0x198…+0x19b` w Cc poza Freeze i loaderem to kopie (0x1000e875…, 0x1000efa5…, 0x10015a05…,
    0x10015bf0…) i ResetMembers — kopia obiektu przenosi flagi zamrożenia (np. instancja z wzorca) [kod]; które
    instancje misji są przez to statyczne — R58.
    Etap 247 (R75): reguła FreezeAll w porcie — rzutnik pokoju (cień pojazdu) maluje siatki poziomu bez węzłów aktorów
    i bez przodka z danymi Ia (INS3 albo obiekt Game\\Objects\\Dynamic\\Ia* — pola `+0x160` / `+0x15c`, te same co
    NfMission::SetUniqueName) [kod]. Diagnostyka `OA_R75=1` (5 misji): jedyna różnica przed zmianą — AM7 `IaSpraycan1`
    (3 siatki: obiekt Ia bez aktora w porcie, malowany cieniem; w grze niezamrożony) — usunięta; teraz 0 różnic.
72. ✅ (Etap 221: Etap 151) Ciemność cienia pojazdu: w grze cień samolotu na pasie (AlliedMission1) przyciemnia o ~2/3 tego, co w porcie
    (skrzydło P: gra 0.66, port 0.49 jasności tła; skrzydło L 0.80 / 0.70; ogon 0.53 / 0.31) przy tym samym położeniu
    i kształcie; tło pasa zgodne (54.5 / 51.3) [pomiar]. Wzory głębokości (4t + 0.5 + max, 0x1001d364…, 0x1001db37),
    początku, natężenia (1) i koloru (1, 1, 1; konstruktor 0x1001aba3…) są w porcie jak w kodzie. Możliwe przyczyny
    do sprawdzenia: wariant tekstury wybierany przez sterownik (plik ma `ap88` z paletą i `argb8888`), alfa wierzchołka
    w RenderLayerPolys przy trybie 3, powierzchnia malowana (strip_LOD2 / LOD1). Bez dostrajania w porcie.
    Etap 148: wariant `ap88` (typ 4: paleta na początku, pary indeks / alfa) ma alfę identyczną z `argb8888`, a pliki
    cienia w katalogach kamuflaży (GreenBlue, GreenBrown, Textures) są identyczne (MD5) [pomiar] — tekstura odpada.
    Alfa wierzchołka w RenderLayerPolys (0x1001faa6…0x1001fae3) = (1 − w)·`+0x50`, uv = (s + 1)·0.5 — jak w porcie
    [kod]; osie i półwymiary cienia (0x1001d95f…0x1001dab3) — jak w porcie. Stosunek przyciemnienia gra / port jest
    stały w trzech miejscach cienia (0.67 / 0.67 / 0.68), więc różnica jest mnożnikiem całej warstwy: albo inne w
    na pasie (gra ≈ 0.64 zamiast ≈ 0.47), albo natężenie `+0x50` ≈ 0.67. Otwarte: skąd (pomiar wartości w grze
    wymagałby debugera pod Wine).
    ✅ Etap 151 (odczyt pamięci gry, oa_test_mcp 0.2.0): rzutnik cienia gracza `+0x3c0` ma w grze tryb 3, kolor
    (1, 1, 1), natężenie `+0xc8` = 1, półwymiary 0.2545 / 0.2612, głębokość 0.867, materiał rzutnika tryb 3 z kolorem
    (1, 1, 1, 1) [pomiar] — tyle samo co w porcie (port: 0.2547 / 0.2611 / 0.874, w trafienia 0.43, gra 0.42).
    Eksperyment w grze: natężenie 2 — połowa cienia odcięta (alfa > 1), reszta ~2× ciemniejsza; 2.6 i 3.2 — cień
    znika: na pasie w ≈ 0.42…0.6, gra liczy (1 − w)·natężenie dokładnie jak kod [pomiar]. Sterownik gtDirect3D składa
    kolor wierzchołka jako A = trunc(a·255) (0x100033a5…) [kod]. Przyczyna różnicy była w porcie: cień malowany
    także na skrzyni bazy `mainbox` 1 cm pod pasem prześwitywał przez pas, bo materiał pasa z alfą nie zapisywał
    głębi (Godot), a gra rysuje obiekty z zapisem głębi (tryby 2 / 1, 0x10003bf0) i warstwy na końcu trybem 3 [kod].
    Port: wariant `OA_ALPHA` shadera obiektów z `depth_draw_always`; jasność w cieniu gra / port 0.661 / 0.661
    (5. percentyl 0.483 / 0.478; wcześniej port 0.530 / 0.250) [pomiar `work/pomiary/etap151/`].

73. ✅ Obrazek odprawy bez najechania: kod odprawy zeruje wybrany odnośnik `+0x4fc` = −1 przy wejściu (Dogfighter.exe
    0x402271 / 0x4024cb) i bez niego nie rysuje zdjęcia (0x403acc), a zrzut z Wine (Etap 165, AlliedMission1) pokazuje
    pierwszy odnośnik. Do znalezienia miejsce, które ustawia `+0x4fc` przed pierwszym najechaniem (np. kursor nad
    tekstem przy wejściu), i sprawdzenie w Wine strony 2 odprawy (kafle paper2_*_b z literami wersji angielskiej) —
    GUI_AFENGINE.md „Etap 222”.
    **Etap 248 (audyt 3):** otwarte → AUDYT **R95**.
    ✅ **Etap 254 [kod]:** zdjęcie to `+0x4f4` (rysowane w (350, 65), 0x403a9a), nie `+0x4fc`; przy wejściu `+0x4f4` = 0
    (pierwszy odnośnik), gdy są odnośniki obrazków (`+0x5e0` > 0), inaczej −1 (0x40229b…); zmienia je tylko klik
    w odnośnik (0x401cbc). `+0x4fc` / `+0x508` / `+0x50c` to pulsujące podświetlenie odnośnika pod kursorem
    (0x403acc…, (1 − cos)·0.2) — w porcie brak → AUDYT R101 (✅ Etap 263). Port: zdjęcie z kliku, nie z najechania (poprawione).
