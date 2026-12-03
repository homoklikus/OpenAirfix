# Efekty wizualne (AfFX.type) i obiekty INS3 świata — Etap 60

Oznaczenia: **[kod]** — odczytane z kodu (adres), **[wniosek]** — wywnioskowane (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]** — świadome odstępstwo.

## Sprite'y i światła (Cc.dll)

- `CcSprite::SetSize(w, h)` (0x10014690) zapisuje półwymiary `w·0.5`, `h·0.5` (+0x44, +0x48) i promień odcięcia
  `√((w/2)² + (h/2)²)` (+0x40). Rozmiar podany efektom to **pełna** szerokość/wysokość czworokąta [kod].
- Pola sprite'a używane przez efekty: +0x6c…+0x74 kolor RGB, +0x78 krycie, +0x7c obrót, +0x5d widoczność [kod: FxFire,
  FxExplosionAnim].
- `CcSpriteTemplate::SetAlphaMode`: tryb 1 — tekstury na czarnym tle z alfą 255 (`af_fire`, `af_lightmap_1`,
  `explN_M`); tryb 3 — tekstury z kanałem alfa (`af_smoke_white`: alfa 0…72). Mieszanie z kodu gtDirect3D (0x10004520 / 0x10004550,
  sekcja „CcProjector” niżej): tryb 1 = „screen” (s + d − s·d), tryb 3 = SRCALPHA / INVSRCALPHA [kod, Etap 257]. W porcie:
  1 → `blend_add` (s + d) — do Etapu 268 (dawne uproszczenie), 3 → zwykłe mieszanie alfa.
  Etap 269 (R108) [kod gtDirect3D]: w trybie 1 sterownik pakuje kolor wierzchołka jako (0xff, a·r, a·g, a·b) —
  krycie mnoży kolor (0x100033f5…0x1000342f; tryb 0: alfa 0xff, pozostałe ARGB bez zmian), mieszanie INVDESTCOLOR / ONE
  (0x10004520 → 0xa, 0x10004550 → 2). Port: sprite'y trybu 1 i warstwy map światła — `blend_add` z kolorem s·(1 − d),
  d z tekstury ekranu (obraz po przebiegu nieprzezroczystym), czyli s + d − s·d; nakładające się warstwy trybu 1 sumują
  s·(1 − d) zamiast składać się po kolei [uproszczenie: różnica rzędu s₁·s₂]. Zrzuty `work/pomiary/etap269/`
  (wybuch na jasnej podłodze: 255 → 240, ogień w kominku AxM5).
- `CcLight`: +0x13c…+0x144 kolor, +0x148 natężenie, +0x150 promień zewnętrzny, +0x155 włączone [kod: FxExplosionAnim
  0x10006900…]. Etap 91: warstwa mapy światła na wielokątach pokoju — sekcja „CcLight z mapą światła” niżej;
  `OmniLight3D` (zasięg = promień zewnętrzny, energia = natężenie) zostaje tylko bez danych BSP [uproszczenie].

Implementacja: `godot/scripts/effects.gd` (`OaEffects`, węzeł `effects` w `mission_game`). Sprite = `QuadMesh`
z shaderem zwracającym czworokąt do kamery; kolor, krycie, rozmiar i obrót jako `instance uniform`. Bez archiwum gry
tekstury zastępuje miękkie koło [uproszczenie].

## FxFire (AfFX 0x10008090)

Szablony: ogień `af_fire` (tryb 1), dym `af_smoke_white` (tryb 3); dźwięk `Burning` w pętli, promienie R…3R [kod].
Instancja 0x10008400: 31 sprite'ów (30 cząstek + blask), dwa CcLight [kod]. Zdarzenia (0x10008b60): 0xa2 życie,
0xa0 R, 0x6d położenie, 0x6e prędkość, 0x72 pokój, 0x7a dryf, 0xa5 start [kod].

- Start: cząstka i ma `y = (i + rand)·R/30`, przesunięcie x/z = `(rand − 0.5)·0.1R` [kod].
- Update 0x100085d0: natężenie rośnie o dt do 1; po końcu życia maleje o 0.5·dt, efekt znika poniżej 0.
  Migotanie `clamp(0.75 + 0.25·sin(faza) + 0.3·rand − 0.15, 0, 1)`, faza += rand·10·dt. Cząstka wznosi się o
  `prędkość·R·dt·0.3`, po R wraca na dół z nowym x/z. `t = (1 − y/R)·natężenie`: t ≥ 0.6 — ogień, krycie
  `(t − 0.6)·2.5`, rozmiar `a·0.2R + 0.05`; t < 0.6 — dym, krycie `t·1.6667·0.8 + 0.2`, rozmiar `a·0.3R`.
  Obrót ±2π·(y/R)² (znak wg parzystości). Blask: krycie 0.8·natężenie, rozmiar 0.16R + 0.05·natężenie [kod].
- Obrażenia (serwer, co 0.2 s): pojazdy z `d² < (0.2R)⁴` od `pos + (0, 0.2R, 0)` dostają 0x7d o wartości
  `5·(1 − d²/(0.2R)⁴)` [kod]. Porównanie d² z czwartą potęgą jest w kodzie dosłownie — nie poprawiamy.

## FxExplosionAnim (AfFX 0x10005c10)

- Typ: 3 animacje × 6 klatek `expl%d_%d` (Graphics\Effects\Explosions, 32×32, czarne tło), tryb 1; próbka `Xplo1`;
  dla fali uderzeniowej blueprint `shockwave` z `abomb.ccf` [kod 0x10005e42…0x10005fd2].
- Instancja 0x100060b0: czas +0xa0 = 5, animacja +0xdc = 0.8, R +0xac = 8, +0xc0 = 20; dwa CcLight [kod].
- Zdarzenie 0xe3 (0x100066b0): +0x11 położenie, +0x1d kierunek v, +0x29 pokój, +0x2d → +0x7c, +0x31 R, +0x35 → +0xc4,
  +0x39 D, +0x3d fala uderzeniowa; potem start (slot 14) [kod]. Rakieta (Projectiles 0x100104b0) wysyła: położenie
  +0xc0, v = pole +0xe8 pocisku, R = 0.05·D, D = obrażenia amunicji, +0x35 = 1 [kod]. v = normalna ostatniego trafienia BSP
  (PhLine +0x40, zwrócona do pocisku), zero bez trafienia — Etap 127, `docs/WEAPONS.md` [kod].
- Start 0x10006770: losowy wiersz `int(rand·3/32767)` (3 → 2); dwa sprite'y 2R × 2R, biały kolor, wspólny losowy
  obrót, położenie `pos − 0.3·2R·v`; światło 1 — promień 4R, biały; światło 2 — promień R; dźwięk: promienie 2R…32R,
  głośność 1, wysokość 1.1 − 0.15R [kod]. Na serwerze — obrażenia i impuls (już w `weapons.gd`, Etap 43/44).
- Update 0x10006300 (TimeDependant, pola −0x18): `f = 1 − wiek/0.8`; światło 1: natężenie f, promień `(1 − f²)·3R`;
  światło 2: natężenie f, promień `((1 − f²)·10 + 1)·R`; oba kolor `(1, (f² + 1)/2, f²)`. Klatka `x = wiek/0.8·6`:
  sprite 1 — klatka ⌊x⌋ z kryciem `1 − ułamek`, sprite 2 — klatka ⌊x⌋ + 1 z kryciem `ułamek`. Po 0.8 s sprite'y
  i światła są usuwane [kod].
- Ślad `AfImpactMark::Feed` — Etap 62 (`impact_mark`). Wariant podwodny i FxABombExplosion — Etapy 62/63.
- Fala uderzeniowa (flaga +0x3d → +0xd4; Etap 66) [kod]:
  - start (0x1000680a): instancja „shockwave” (abomb.ccf) w pos, ukryta;
  - update (0x10006300…0x10006443): k = min(wiek, 0.1·czas)/(0.1·czas), skala R·(0.2 + 20k), widoczna;
  - węzeł usuwany razem z efektem (czas 0xa2, domyślnie 5 s; destruktor 0x100062e1);
  - SetColor((0, 0, 0, −k)) (vtable+0x58 = CcObject::SetColor, Cc.dll 0x100160f0): kolor dodawany przy renderze do
    kolorów wierzchołków z obcięciem do [0, 1] (0x10019a25), więc krycie fali = 1 − k — fala znika, rosnąc.
  Wysyła ją baza (zdarzenie 0xe3 z +0x3d = 1). Funkcje: `explosion_anim(…, wave)`, `_shockwave_node`.

## Obiekty interaktywne z INS3 świata

AfEngine 0x1002b150: dla każdego globalnego CcNull z danymi INS3 silnik szuka typu po nazwie klasy (+4), tworzy
instancję i wysyła jej 0x73 z nazwą węzła; INS0–INS2 pomija [kod]. Port tworzył dotąd tylko obiekty z IAOB poziomu;
od Etapu 60 `_setup_world_interactives` dodaje brakujące rekordy INS3 ze wszystkich CCFF świata (bez powtórzeń po
nazwie). Zachowanie ma na razie tylko IaFlammable; pozostałe klasy są aktorami bez zachowania (GetActorByName)
[uproszczenie] — nieaktualne: zachowania klas Ia* z kodu w `interactives.gd` (INTERACTIVES.md, R16; audyt Etap 221).

### IaFlammable (AfEngine, vtable typu 0x1007d308, instancji 0x1007d33c)

- 0x73 (ProcessEvent 0x10011490): `R = atof(INS3 +0x84)/12` → +0x3e0 (np. `fire_livingroom`: "90" → 7.5) [kod].
- ProjectileCollision (slot 28, 0x100124f0): na serwerze dla dowolnego strzelca wysyła sobie 0x8f; 0x8f i 0xbb
  (0x10012550) → Ignite (slot 47, 0x100115f0), tylko raz (+0x3e4) [kod].
- Ignite: FxFire z 0x6d położenie węzła, 0x72 pokój, 0xb5 = 25, 0xa2 = 100000, 0xa0 = R, 0x6e = 1.5, 0xa5 [kod].
- Trafienie: IaInteractive nadaje uid właściciela całemu poddrzewu węzła (`vtable+0x50(uid, 1)`), więc pocisk
  trafiający wielokąt polan (`log`, `log_1`, `log_2` — statyczne BSP pod `fire_livingroom`) trafia obiekt [kod].
  W porcie: `trace_projectile` zwraca `source` (pokój) i `index` (trójkąt w kolejności `world_add_room`), a
  `world_collision` mapuje trójkąt → obiekt → łańcuch przodków CcNull (`hit_nulls`).

Sprawdzenie (`OA_FIRE=1`, `tests/_fire.gd`, AxisMission5): `obiekty INS3 świata: { "IaFlammable": 1 }`,
102 trójkąty polan w `living_room`, strzał trafia trójkąt 162 → `fire_livingroom` → zapłon; zrzuty
`work/pomiary/etap60/ogien_c.png`, `wybuch_a…c.png`.

## FxRicochet (AfFX 0x1000b790)

- Typ: `Ricochet.ccf` — obiekty `ricochet_1` (gwiazdka iskier, ~0.12 j.) i `splash_1` (słupek wody 0.24 j.),
  mapa `af_lightmap_1`, próbki Rico1…Rico5, ImpactWater, ImpactWater2 [kod 0x1000ba0d…].
- Wspólne zdarzenia efektów (ProcessEvent 0x100016a0): 0x6d położenie +0x80, 0x6e +0xb4, 0x72 pokój +0x8c,
  0xa0 rozmiar +0xac, 0xa1 +0xb0, 0xa2 życie +0xa0, 0xa3 +0xa4, 0xa5 start (slot 14), 0xa6 położenie + pokój,
  0xa7 +0xc0, 0xa8 +0xbc (+0xcc = 1), 0xb5 +0xc4, 0xb6 powierzchnia +0xc8, 0xb7 kierunek +0x90 [kod].
- Karabin (Projectiles 0x1000b44c): 0xa0 = 1, 0xa2 = 0.2, 0xb7 = pole +0xe8 pocisku, 0xb6 = materiał trafionego
  wielokąta, 0xa6 = położenie + pokój [kod].
- Start 0x1000bfe0: powierzchnia 15 → `splash_1`, próbka ImpactWater (ImpactWater2 tylko przy rand = 32767), bez
  światła; inaczej `ricochet_1`, próbka Rico1…Rico5 (indeks `0x18 − int(rand·(−4)/32767)`, Rico5 tylko przy
  rand = 32767) i CcLight kolor (1, 0.816, 0.502), promień 0.1·rozmiar. Obrót początkowy rand·π. Dźwięk tylko gdy
  rand > 0x4000, promienie rozmiar…10·rozmiar, wysokość 0.8 + 0.5·rand [kod].
- Update 0x1000bc80: `k = 1 − wiek/życie`, obrót += 10·dt; macierz: obrót wokół Y, 90° wokół X, kierunek
  (`CcAxisRot::FromDirection`); skala `2·rozmiar·k`; światło: natężenie 0.8·skala, promień 0.15·rozmiar·skala [kod].
- Port: obiekty z `converted/effects/Ricochet.glb` (`ccf2gltf --ccf 'Graphics\Effects\Objects\Ricochet\Ricochet.ccf'
  --textures 'Graphics\Effects\Textures' --frame scene`, lokalnie, poza Gitem). Lokalna oś Y obiektu wzdłuż
  −kierunku pocisku [kod, Etap 257: złożenie obrotów AfFX 0x1000bd71…0x1000bf52]; `ricochet_1` (mat4) tryb 0 —
  nieprzezroczysty, `splash_1` (mat5) tryb 3 — zwykła alfa [kod gtDirect3D 0x10003890 + dane CCF, Etap 257; dawne
  „ricochet addytywnie” było błędne]. Zrzut: `work/pomiary/etap60/rico_a.png`. Poprawka przy okazji: dźwięk Rico5 (wcześniej nigdy nie
  grany) — `sound.gd`.

## System cząstek NfParticle (AfEngine) — podstawa FxWaterSplash, FxMultiExplosion, FxDebrisBurst

Przeniesione do `effects.gd` (`cluster_new`, `cluster_trigger`, `cluster_refresh`; zderzenia cząstek +0x59 — tylko
odłamki IaBreakable, Etap 69, `_brk_step`) [kod]:

- `NfParticleGenerator`: +0x4 życie L, +0x8 ułamek — życie = `L − rand01·(1 − ułamek)·L` (0x1004c9e0), cząstka
  +0x40 życie, +0x48 = 1/życie; +0xc obrót S, +0x10 ułamek — obrót = `±(S − rand01·(1 − ułamek)·S)`, znak z
  najmłodszego bitu rand (0x1004ca50); +0x20…+0x28 przyspieszenie, +0x18 ułamek — przyspieszenie·`(1 − rand01·(1 − ułamek))`
  (0x1004caf0).
- `NfParticleSphereBurst::SetData(a1…a7)` (0x1004cd80): +0x4 = a1 (życie), +0x8 = a2, +0xc = a3 (obrót),
  +0x10 = a4, +0x1c = a5 (prędkość), +0x14 = a6 (ułamek prędkości), +0x18 = a7 (ułamek przyspieszenia).
  `Generate` (0x1004cc40): kierunek z sześcianu `(0.5 − rand01)` ×3, długość `V − rand01·(1 − ułamek)·V`,
  położenie = położenie gromady.
- `NfParticleCluster::InitSprites(ARGB, rozmiar, rośnie)` (0x1004c840): krycie A/255, kolor RGB, rozmiar +0x50,
  flaga +0x5c. `Trigger(rozrzut)` (0x1004c7b0): wiek cząstki i = −i/N·rozrzut. `Refresh` (0x1004c670): wiek < 0 —
  odliczanie; przy wieku 0 i indeksie ≤ aktywnych — Generate + Trigger; martwa cząstka — usunięcie albo (pętla
  +0x4) ponowny start.
- `NfParticle::Refresh` (0x1004bca0): wiek += dt, wiek względny += dt/życie, koniec po życiu; bez zderzeń:
  `p += v·dt + ½·a·dt²`, `v += a·dt`; ze zderzeniami (+0x59) — PhLine z odbiciem (`v·0.2`, woda — pływanie);
  sprite: rozmiar `+0x50` (·wiek względny, gdy rośnie), krycie `1 − wiek_wzgl²`, obrót += S·dt.

## FxMultiExplosion (AfFX 0x10009350) — dawniej „zniszczenie pojazdu” (Etap 259: tylko CreateFX; śmierć pojazdów — sekcja „Etap 259” niżej)

- Nadawca — poprawka Etapu 258 [kod]: blok AfVehicle 0x1001c81d…0x1001c989 (0xa2 = 3, 0xb5 = 4L, 0xa0 = 0.4L, 0xa6)
  NIE wysyła do FxMultiExplosion: odbiorca to instancja typu `+0x43c` = FxWaterSplash (nazwa 0x1009a2b4, konstruktor
  0x1001ad5e…0x1001ad7f), a blok wykonuje się, gdy IsInWater ≠ `+0x438` (0x1001c7f0…0x1001c80a) — rozprysk przy
  wejściu i wyjściu pojazdu z wody (sekcja „FxWaterSplash”). L = |vtable+0x54| = |AfVehicle::GetSpeed| (0x100204a0:
  `+0x2f4`, zero przy `+0x455`; wpis 0x54 tablicy 0x1007cbcc), nie półwymiary OBB (dawny wniosek błędny); FxMultiExplosion
  nie obsługuje też zdarzenia 0xb5.
- Śmierć pojazdu (AfVehicle 0x1001ee04…0x1001ef2f i 0x1001f06a…0x1001f151) [kod]: zdarzenie 0xe3 do instancji typu
  `+0x3e0` (w wodzie `+0x3e4`); AfVehicle ustawia `+0x3e0` = FxExplosionAnim (0x1001a9ef), GroundUnit nadpisuje go
  FxMultiExplosion (GroundUnit 0x1000ad5d…0x1000ad98), WaterUnit używa FxExplosionAnim / FxUwExplosionAnim. Pola:
  położenie `+0x1a4`, v = (0, −1, 0), R = 1.4 (0x1001eeac) albo 2 (0x1001f0d3), +0x35 = 1, D = 0, fala `+0x3d` = 1.
  FxMultiExplosion obsługuje tylko 0xa0…0xa7 (ProcessEvent 0x1000a290, tablica 0x1000ac18), więc 0xe3 trafia do
  NfTypeInstance::ProcessEvent (1, 0x4d, 0x73) i efekt nie startuje.
  **Etap 259 (R103 ✅) [kod + pomiar Wine]:** `+0x3e0` = FxMultiExplosion ustawia tylko klasa sterowca AuGrafZeppelin
  (vtable 0x1000e318), a jej śmierć w ogóle nie idzie przez tę ścieżkę AfVehicle — sterowiec ma własną obsługę zdarzeń
  0x7d i czasu (sekcja „Etap 259”). Wszystkie inne pojazdy (GroundUnit poza bazą, WuHMSbelfast, WuSubU995) mają
  FxExplosionAnim / FxUwExplosionAnim z konstruktora AfVehicle. Port: wybuch śmierci FxExplosionAnim R = 2 z falą,
  FxMultiExplosion zostaje tylko dla CreateFX.
- Zdarzenia (0x1000a290): 0xa0 R, 0xa2 czas (+0x78 i +0x7c), 0xa6 położenie i start, 0xa7 D (domyślnie 50) [kod].
- Start: światło 1 (1, 0.753, 0) promień R, światło 2 białe 2R; 3 sprite'y `af_smoke` (tryb 3, kolor 0.122),
  4 + 12 sprite'ów `af_explosion` (tryb 1, kolor 0.498) z losowym przesunięciem ±R/4 i ±0.15R; gromada 5 cząstek
  `SetData(czas, 0.25, 0, 0.5, 0.5, 0.2, 0.2)`, sprite'y cząstek 0.01 (niewidoczne — w porcie bez sprite'ów);
  Xplo1 20…200, wysokość 0.6 + rand; na serwerze obrażenia `k = (R² − d²)·D/R² > 1` i impuls ×50 [kod].
- Update 0x10009b60: błysk 0.2 s (e = wiek/0.2, g = (1 − e)², h = 1 − g): światło 1 natężenie 1 − e, promień 10hR;
  światło 2 natężenie g, promień (25h + 1)R, kolor (1, (g + 1)/2, g); sprite'y wybuchu: krycie g, obrót 2·(±1)·e² + i,
  4 — rozmiar iR/3, wysokość +iR·h/12; 12 — rozmiar 0.4R, wysokość +iR·h·0.35/12. Po błysku światła i sprite'y
  znikają, a gdy `5 − (0.7 + rand/65535)·n > 5T/(czas − 0.2)` i n < 5 — FxExplosion w położeniu n-tej cząstki
  (0xa0 = 0.75R, 0xa2 = 2, 0xa7 = 10). Dym: q = (T/czas)², u = 1 − q, krycie 0.5q, rozmiar s = (2u + 0.5h)R
  (pierwszy 1.5s), drugi/trzeci w pos ± d̂·uR/2 (d̂ do kamery), obrót u / −u [kod].
- Siła 0x7a dla graczy (0x1000a73a…0x1000a852): `NfEventForce` (0, (50R² − d²)/(49R²), 0) z flagą 1 do aktorów
  gracza, gdy 50R² − d² > 1. Żaden odbiorca jej nie obsługuje (AirCraft ProcessEvent 0x10008530 — tylko 0x7b
  i 0xc9; tablica AfVehicle 0x1001fa6c i NfActor 0x10026580 bez 0x7a; NfTypeInstance — 1, 0x4d, 0x73;
  NfEventForce bez własnego Process), więc w grze nie działa i port jej nie przenosi [kod, Etap 70].

## FxExplosion (AfFX 0x10002420)

- Instancja 0x10002790: czas 5, faza świateł 1 s, R 8; światła (1, 1, 0.667) i białe [kod].
- Start 0x10003150: liczby sprite'ów dymu/ognia i cząstek = `int(gęstość·detal·4 / 17 / 6)`, gęstość = 0xa8
  (+0xbc). FxMultiExplosion jej nie wysyła → zostają światła (1: 4R, (1, 0.941, 0.502); 2: R), dźwięk Xplo1
  (2R…32R, wysokość 1.1 − 0.15R), ślad AfImpactMark i obrażenia `k = (R² − d²)·D/R² > 0` z impulsem ×50 [kod].
  Wariant z gęstością > 0 — nieprzeniesiony.
- Update 0x10002ac0: przez 1 s (m = 1 − (1 − e)²): światło 1 natężenie 1 − e, promień 3mR, kolor
  (1, 0.9 − min(R,1)·0.15m, 0.9 − min(R,1)·0.8m); światło 2 natężenie 1 − e, promień (10m + 1)R, kolor
  (1, ((1 − e)² + 1)/2, (1 − e)²) [kod].
- Port: `weapons.explosion(p, R, czas)` → `effects.multi_explosion`; obrażenia `weapons.blast`. Zrzut błysku:
  `work/pomiary/etap60/multi_a.png`. `CreateFX` (AFS, nieużywane w misjach) tworzy efekt wg nazwy typu.

## Ogony samolotów — FxSmokeTail / FxFireTail / FxDDSmokeTail / FxDDFireTail / FxBubbleTail (Etap 61)

- Typy: FxSmokeTail 0x1000ca30 (af_smoke_white, tryb 3), FxFireTail 0x10009170 (af_fire, tryb 1), FxBubbleTail
  0x1000dfe0 (af_bubble, tryb 3); DD — te same typy z innymi instancjami (FxDDSmokeTail 0x1000cbc0, FxDDFireTail
  0x10009300). Światła +0x58/+0x59 nigdzie nie ustawiane — ogony nie świecą [kod].
- Instancja 0x1000ccd0: gromada (+0x78) + SphereBurst (+0xac), przyspieszenie (0, 2, 0) (bąble 0x1000e160:
  (0, 0.005, 0)), kolor 0x60c0c0c0, rozmiar 1, życie 1.5, prędkość 0.8, gęstość 1.5·detal [kod].
- Zdarzenia 0x1000d130: 0x6d pos, 0x6e prędkość, 0x72 pokój, 0x88 właściciel, 0xa0 rozmiar, 0xa2 życie, 0xb5 gęstość,
  0xb8 kolor ARGB, 0xa5 start. DD (0x1000da20): 0xad próg zdrowia, 0xa7 (+0x14c, bez wpływu na wygląd), 0xae
  zdrowie względne (synchronizacja), 0xa5 start [kod].
- Start: n = int(gęstość·10). Zwykły/bąble: SetData(życie, 0.05·życie, 1, 1, prędkość, 0.1·prędkość, 1),
  InitSprites(kolor, 0.5·rozmiar, rośnie); DD (0x1000dcff): SetData(życie, 0.05·życie, 1, 1, rozmiar, 0.5, 1),
  InitSprites(kolor, 0.5·rozmiar, nie rośnie). Pętla i zachowanie martwych włączone; zwykły ogon od razu
  Trigger(życie), bąble bez pętli [kod].
- Update 0x1000ce50: położenie aktora właściciela; emisja w krokach 10 ms wzdłuż drogi od poprzedniego położenia
  (gładki ślad przy szybkim locie); bez właściciela — koniec pętli i usunięcie po wygaśnięciu [kod].
- DD 0x1000d874: h = zdrowie/maks.; h ≤ próg i nie w wodzie → pętla, Trigger(życie), aktywne cząstki
  `int(n·(1 − h/próg))` (SetActiveParticles 0x1004c620); w wodzie → bez pętli, aktywne 0; h > próg → bez pętli [kod].
  Bąble 0x1000e1f0: pętla = w wodzie, Trigger przy zmianie [kod]. IsInWater — przybliżenie [uproszczenie].
- Samolot (AirCraft::Initialize 0x10002324…0x100027a7) tworzy trzy ogony [kod]: bąble (0x7fffffff, życie 1.5,
  prędkość 0.01, gęstość 0.6, rozmiar 0.4), dym DD (0x5f111111, życie 0.7, próg 0.8, gęstość 1, rozmiar 0.8),
  ogień DD (0x7fe07f7f, życie 0.2, próg 0.3, gęstość 1, rozmiar 0.5). Port: `effects.aircraft_tails` w
  `create_actor` dla samolotów (także gracza). Zrzut: `work/pomiary/etap61/ogon_a.png` (zdrowie 10%).
- NfParticleCluster uzupełniony o pętlę (+0x4), zachowanie martwych (+0x5), aktywne (+0x2c) i jednorazowy Trigger
  (+0x30) [kod: 0x1004c670, 0x1004c7b0].

## FxWaterSplash (AfFX 0x1000e3b0) (Etap 61)

- Nadawcy — wszystkie pociski tak samo (Projectiles 0x100076a2, 0x10008a72, 0x10009e00, 0x1000c80c, 0x1000d8b2,
  0x1001082c): 0xa2 = 3, 0xb5 = Q = |v|, 0xa0 = R = 0.1·|v|, 0xa6 położenie + pokój [kod]. Port: pierwsze trafienie
  wody przez pocisk inny niż karabin (karabin — FxRicochet z `splash_1`).
- Nadawca AfVehicle (Etap 258) [kod]: przy zmianie IsInWater względem `+0x438` (0x1001c7f0…0x1001c9b3) — 0xa2 = 3,
  0xb5 = 4L, 0xa0 = 0.4L, L = |GetSpeed()|, położenie `+0x1a4`, pokój. Port: `mission_game._water_transition_splash`
  (samoloty i wraki; porównanie na początku następnej klatki [uproszczenie]).
- Instancja 0x1000e5d0: czas 2, Q 12, R 1, dwie gromady, 3 rzutniki; obiekt `splash_1` (+0x194) nie jest tworzony [kod].
- Start 0x1000ea00: gromada 1 af_smoke_white — n = max(1, int(0.3Q)), przyspieszenie (0, −0.491, 0),
  SetData(czas, 0.05·czas, 1, 0.2, 0.4R, 0.04R, 1), InitSprites(0xafdfffef, 0.8R); gromada 2 af_bubble —
  n = max(1, int(0.7Q)), SetData(czas, 0.05·czas, 1, 0.2, 0.5R, 0.05R, 1), InitSprites(0xffffffff, 0.05R);
  rzutnik water_ripple w dół z pos + (0, 0.1, 0) [kod].
- Update 0x1000e7e0: k = wiek/czas; rzutnik: wymiary 2kR, +0xc4 = 0.8, +0xc8 = 1 − k [kod]. Port: poziomy
  czworokąt, krycie 1 − k. CcProjector (Cc.dll): +0xc4 to głębokość rzutu (0x100040e7, 0x1000434b), +0xc8 —
  natężenie warstwy tekstury (+0x44, 0x10004942) [kod, Etap 68].
- Etap 90: start 0x1000ec79…0x1000eef6 — AddToRoom(pokój zdarzenia), kierunek (0, −1, 0), SetRoom, SetColor(1, 1, 1),
  SetPartial, AddMaterial(15, water_ripple), bez SetTexture: tekstura tylko na wielokątach wody; update 0x1000e859…
  0x1000e90a co klatkę usuwa warstwę i woła PaintProjection [kod]. Port: rzutnik CcProjector (sekcja niżej) raz dla
  rozmiaru 2R, co klatkę skala UV 1/k wokół środka w shaderze (`projector.gd`: uv = (UV − 0.5)·uvs + 0.5) — rachunek: u′ = (s/k + 1)/2
  to rzut o boku 2kR, a trójkąty rzutu 2R obejmują każdy mniejszy (k ≤ 1) [kod + rachunek, Etap 258]. Bez danych BSP —
  poziomy czworokąt o boku 4kR (wcześniej 2kR — półwymiar wzięty za bok).

## FxDebrisBurst (AfFX 0x10001fb0) (Etap 61)

- Nadawcy: rakieta 0x100105e4 (czas 2, R = 0.025D, Q = 3D), Missile 0x1000c5c4 (1, 0.05D, D), ParaMine 0x1000d671
  (4, 0.05D, D) [kod].
- Typ: `debris.ccf` (debris_1, debris_2; lokalnie `converted/effects/Debris.glb`), af_smoke_white [kod].
- Start 0x10002230: SetData(czas, 0.05·czas, 3, 2, 2(R + 1), 0.1R, 1), przyspieszenie (0, −1.964, 0),
  n = int(detal·Q) cząstek-obiektów 0x10001dc0 (AfScaledObjectParticle): obiekt losowo debris_1/2, skala
  rand·R + 0.5, obrót wokół X o S·dt; każdy z dymem — gromada 14·detal (SetData(0.2, 0.09, 0.8, 0.1, 0.5, 0.1, 0.1),
  InitSprites(0x3f7f7f7f, 0.1·skala), pętla), rozmiar co klatkę 0.08·skala·(1 − wiek/życie) [kod]. Bez zderzeń.
  Zrzut: `work/pomiary/etap61/deb_a…c.png`.

## FxUwExplosionAnim (AfFX 0x10007030) (Etap 62)

- Jak FxExplosionAnim, ale jeden wiersz klatek `uwexpl1_1…6` (wybór int(rand/32767), 1 → 0), bez śladu i fali;
  światło 1 białe (1, 1, 1), światło 2 jak w FxExplosionAnim; czas animacji 0.8 [kod 0x10007197…0x10007238,
  0x100079c4, 0x100076d4]. Port: `explosion_anim(..., uw = true)` po rozprysku pocisku (+0x108 = „w wodzie”, Etap 128).

## AfImpactMark — ślady wybuchów (AfEngine 0x10039150) (Etap 62)

- Rzutnik CcProjector z teksturą `af_scorchmark`; materiały 0 i 15 (woda) bez tekstury, materiał 5 (szkło) —
  `af_glasshole_big` [kod 0x100391bd…0x10039235].
- Feed(pos, pokój, kierunek, rozmiar) 0x10039290: początek pos + 0.1·kierunek, rzut ku −kierunkowi, wymiary
  rozmiar × rozmiar, +0xc4 = 0.8, +0xc8 = 1 [kod]. FxExplosionAnim karmi go (pos, −v, 0.5R) [kod 0x10006804]; tak samo FxExplosion (0x100031d0, ślad +0x68)
  i FxUwExplosionAnim (0x100078c6) — Etap 224.
- Refresh 0x10039460: wiek += dt; po 30 s usunięcie; krycie warstwy (30 − wiek)/30 [kod].
- Konstruktor 0x10039150: SetTexture(af_scorchmark), AddMaterial(0, NULL), AddMaterial(15, NULL),
  AddMaterial(5, af_glasshole_big) — tekstura według materiału każdego wielokąta; Feed: SetRoom(pokój),
  PaintProjection(+0xc, false) [kod, importy Cc.dll].
- Port (Etap 90): `effects.impact_feed` — rzutnik CcProjector (sekcja niżej) na trójkątach pokoju zdarzenia; pokój
  z pocisku (śledzony przez portale, `bl["room"]`, także w chwili trafienia), dla wybuchu bazy — pokój aktora;
  bez pokoju — przybliżenie `room_of` [uproszczenie]. Ślad zawsze z −v, także przy v = 0 (rzut wzdłuż osi z gry),
  jak w kodzie. Szerokość śladu 2·rozmiar = R (wcześniej port rysował bok = rozmiar — o połowę za mało).
  Bez danych BSP zostaje dawny czworokąt na trafionej powierzchni / `_impact_project` (Etap 71) [uproszczenie].
  Zrzut: `work/pomiary/etap90/mark_ab.png` (wybuch na palenisku — ślad na kilku wielokątach, rozciągnięty przy
  rzucie prawie równoległym do podłogi).

## CcProjector — rzut tekstury na wielokąty pokoju (Cc.dll, Etap 90) [kod]

- PaintProjection (0x10004190): `+0x10 = 1/sx`, `+0xc = 1/sy`, `+0x14 = 1/głębokość` (sx, sy — półwymiary +0xbc,
  +0xc0; głębokość +0xc4), promień `√(sx² + sy²)`; prostopadłościan o środku początek + 0.5·głębokość·Z (0x1000434b);
  pętla po wielokątach pokoju (lista 0x10013940) z testem jak PaintObject (0x10004a10, `SKINS.md`): u = p·X·(0.5/sx)
  + 0.5, v = p·Y·(0.5/sy) + 0.5, w = p·Z/głębokość; trójkąt odrzucony, gdy trzy wierzchołki leżą po jednej stronie
  u ∉ [0, 1], v ∉ [0, 1] lub w ∉ [−1, 1] (testy `test ah,0x41 / 0x1` 0x1000458a…0x10004859).
- CcAxisRot::FromDirection (0x1002bb10): kąt x = atan2(d.y, √(d.x² + d.z²)), kąt y = atan2(d.x, d.z), kąt z = 0.
  Macierz (0x1002bb50, flaga +0xc = 0): obroty wierszowe z, x (0x10002290: y' = c·y + s·z, z' = c·z − s·y),
  y (0x10002310: x' = c·x + s·z, z' = c·z − s·x). Wiersze: X = (cos y, 0, −sin y), Y = (−sin x·sin y, cos x,
  −sin x·cos y), Z = d̂.
- AddMaterial(materiał, tekstura) — tekstura dla wielokątów danego materiału, NULL — pomijane; SetTexture (+0x58 →
  domyślny materiał +0x68) — pozostałe materiały: PaintProjection (Cc 0x1000486a…0x100048bf) zaczyna od +0x68, przechodzi
  listę +0x6c (CcProjectorMaterial: materiał, tekstura, następny) i bierze wpis z materiałem wielokąta; brak tekstury —
  wielokąt pominięty [kod, Etap 258].
- Port: `scripts/projector.gd` (`OaProjector.axes_from_direction`, `OaProjector.paint`), trójkąty pokoju
  z BSP oryginału (`mission_game.room_geo`, bez trójkątów portali), nakładka (osobna siatka) uniesiona o 0.002 ku
  rzutnikowi zamiast warstwy tekstury CcTexLayerReference; poza u, v ∈ [0, 1] odrzucenie w shaderze — brzegi
  af_scorchmark, af_glasshole_big i water_ripple mają alfę ≤ 0.04 [pomiar], więc to samo co tekstura ucięta na
  brzegu [uproszczenie]. Kolejność osi v: uv = (s + 1)/2 bez odwrócenia (RenderLayerPolys, Etap 93 [kod]), v = 0 to pierwszy wiersz tekstury
  w D3D i w Godot; orientacja sylwetki cienia zgodna ze zrzutem gry (Etap 144 [pomiar]). Test: `tests/projector_test.gd` (9/9).
- Etap 93 — rysowanie warstw (RenderLayerPolys 0x1001eb20 → 0x1001f8f0) [kod]: wierzchołki w układzie kamery ·0.998,
  uv = (s + 1)/2, kolor = kolor warstwy (materiał +0x44, bez oświetlenia), alfa wierzchołka = (1 − w)·natężenie
  (+0x50), część trójkąta z alfą > 1 odcinana (0x1001f660). Rzutnik widoczny więc tylko po stronie w ≥ 1 − 1/natężenie,
  z zanikiem do w = 1. Domyślnie (ResetMembers 0x10003b40) natężenie 1, kolor (1, 1, 1). Port:
  `OaProjector.LAYER_SHADER` / `layer_material`, w w UV2.x; zniknęło uniesienie nakładki o 0.002. Ślad
  AfImpactMark ma wtedy alfę 0.875 na trafionej powierzchni (w = 0.1/0.8), znika na wielokątach przed nią
  (`work/pomiary/etap93/mark_cmp.png` — pas na przedniej ścianie paleniska z Etapu 90 nie powstaje).

- Etap 146 — pola i tryby CcProjector (Cc.dll) [kod]:
  - ResetMembers (0x10003b40): `+0x70` = 1 (przelicz macierz osi w GetCameraRelation 0x10003e90), `+0x71` = 1
    (rzutnik włączony), `+0x54` = 1 (tryb mieszania), `+0x58` tekstura, `+0x5c…+0x64` kolor (1, 1, 1),
    `+0xbc…+0xc8` = 1 (półwymiary, głębokość, natężenie), `+0x68` materiał, `+0x6c` lista CcProjectorMaterial.
  - SetLighten / SetDarken / SetPartial (0x10003bf0 / 0x10003c30 / 0x10003c10) ustawiają `+0x54` = 1 / 2 / 3
    (i tryb materiału `+0x68`→`+0x4`); AddMaterial (0x10004120) kopiuje do nowego materiału bieżący tryb i kolor.
  - gtDirect3D, wybór materiału (0x10003890): tryb 0 — bez mieszania (D3DRS_ALPHABLENDENABLE 0); źródło / cel
    (0x10004520 / 0x10004550): tryb 1 INVDESTCOLOR / ONE (rozjaśnianie „screen”: s + d − s·d), tryb 2 ZERO /
    SRCCOLOR (mnożenie d·s), tryb 3 SRCALPHA / INVSRCALPHA (zwykła alfa).
  - SetPartial wołają: AfEngine 0x10015835, 0x1001abda (cień pojazdu), 0x100391a7 (AfImpactMark), 0x10079f27; także
    AfFX.type i AirCraft.type. Ślady, cienie i zmarszczki to więc tryb 3 — port (alfa) zgodny. Tekstury af_scorchmark /
    `<typ>shadow` są czarne z sylwetką w alfie [pomiar] — w trybie 1 byłyby niewidoczne.
  - AddToRoom (0x10003cb0): tworzy kopię rzutnika (0xcc bajtów), zeruje oryginał (ResetMembers), kopię wiąże z pokojem
    (AttachToRoom 0x10003d10: lista pokoju `+0x38`, materiał 0x1000c230 z trybem, teksturą i kolorem → `+0x68`)
    i ją zwraca. Taki rzutnik nie maluje przez PaintProjection, tylko przy rysowaniu: obiekt dodawany do listy
    rysowania (CcRoom::AddVisibleObjectsToRenderList 0x10020d30) dostaje AddAffectingProjectors (0x10021080) — gdy
    `+0x71` ≠ 0 i kula obiektu (środek `+0x4c`, promień `+0x148`) przecina kulę rzutnika (`+0x1c`, `+0x18`) —
    **tylko obiekty z `+0x19a`** (statyczne: chunk wczytany w LoadSceneCcf 0x10028f8f albo CcRoom::Freeze
    0x1002197d). Warstwy zebrane w klatce (`+0x4c` rzutnika) są rysowane z materiałem `+0x68` w pętli po liście
    `+0x38` pokoju (0x1001ed3f…0x1001ed8e). AfVehicle wyłącza cień przez `+0x71` = 0 (0x1001db5f, 0x1001db7d).
  - Port [uproszczenie]: cień maluje BSP pokoju i wszystkie widoczne obiekty poziomu (także niestatyczne, np. pas bazy
    — zrzut z gry pokazuje cień na pasie, choć GuAllyBase nie ma flagi statycznej w pliku; sprzeczność — OQ 71).
    Mieszanie map świateł i sprite'ów (tryb 1): od Etapu 269 „screen” s + d − s·d z tekstury ekranu (R108; wcześniej
    addytywnie — dawne uproszczenie).

- Etap 147 — głębia przy rysowaniu (gtDirect3D 0x10003bf0, vtable `+0x18` urządzenia) [kod]: tryb 1 — test ≤
  (≥ przy odwróconej głębi `+0x4a`) i zapis, 2 — zawsze i zapis, 3 — test bez zapisu, 4 — zawsze bez zapisu. CcCamera
  (0x1001e284…0x1001e492): tryb 2, potem 1 (obiekty), na koniec 3 i RenderLayerPolys — warstwy rzutników i map
  świateł nie zapisują głębi. Pomiar: cień samolotu w grze leży na pasie bazy (wiersz 441 / port 444), ale jest
  jaśniejszy niż w porcie (OQ 71, OQ 72).
- Etap 151 — ciemność cienia (OQ 72 ✅) [pomiar pamięci gry + kod]: pola rzutnika cienia w grze (tryb 3, kolor
  (1, 1, 1), natężenie 1, półwymiary i głębokość) = port; alfa wierzchołka (1 − w)·natężenie potwierdzona
  eksperymentem (natężenie 2 / 2.6 / 3.2 — odcięcie części z alfą > 1 zgodnie z 0x1001f660); sterownik pakuje
  A = trunc(a·255) (gtDirect3D 0x100033a5…). Różnica portu: warstwa na skrzyni `mainbox` pod pasem prześwitywała
  przez pas z alfą (Godot: przezroczyste bez zapisu głębi). Gra zapisuje głębię przy każdym obiekcie (tryby 2 / 1),
  więc port: `OA_ALPHA` z `depth_draw_always` (`mission_game._obj_shader`). Cień zgodny ze zrzutem z gry co do średniej
  jasności (0.661 / 0.661).
- Etap 161 — OQ 71 ✅ [pomiar]: cień na pasie bazy rysuje się przez AddAffectingProjectors (warunek `+0x19a`);
  pas, hangar i dom są w czasie gry statyczne, bo zamraża je CcRoom::Freeze przy wczytaniu (eksperyment: bez zapisu
  `+0x19a` w Freeze — 0x1002197d — obraz czarny). Port maluje cień na pasie zgodnie z grą (OPEN_QUESTIONS.md 71).
- Etap 162 — R58 [pomiar + kod]: AddAffectingLights (Cc 0x10021177, `jnz` 0f 85 da 00 00 00) pomija światła `+0x154`
  dla obiektów statycznych; eksperyment w pamięci (NOP) rozjaśnia w AlliedMission7 regał 30→60, ścianę 95→150, plakat
  72→103 — zamrożone meble są więc malowane przy wczytaniu jak dom. Port: instancje 0xF0B0 bez `ccf_paint_mode = 0`
  oświetlane światłami pokoju (`_obj_light_convert_mesh`) [uproszczenie: bez cieni BSP przy malowaniu instancji].
  Wynik (jasność port/gra): wazon 1.09, plakat 1.02, stół 0.91–0.98, regał 1.67–1.77 (za jasny — brak cieni).
- Etap 164 — R58: maska zasłonięcia świateł dla obiektów statycznych (PaintObject z cieniami, Cc 0x10007cb0 [kod]):
  `mission_game._static_shadow_mask` — odcinek światło → wierzchołek (skrócony do 0.995) po statycznym BSP pokoju
  i ciałach kolizji (`OaAircraft.trace_world`), bit w UV2.x, shader `obj_vertex_light` (`use_mask`) pomija zasłonięte
  światło. AlliedMission7: 166 obiektów statycznych, 27 zasłoniętych par wierzchołek–światło, 15 ms — prawie bez
  zmiany obrazu [pomiar]. Ciemne wnętrze regału w grze (zrzut z Wine) nie wynika więc z zasłonięcia BSP pokoju;
  hipotezy do sprawdzenia: zasłanianie przez geometrię samego obiektu po FreezeAll (w porcie ciało kolizji regału
  to uproszczona bryła), inne normalne wierzchołków przy malowaniu (→ Etap 165 [kod]: zasłony z siatek obiektów
  statycznych; normalne — Etap 177; sprawa zamknięta w Etapie 181). `OA_NO_STATIC_SHADOW=1` wyłącza maskę.
- Etap 165 — R58 [kod + pomiar]: zasłony = trójkąty siatek wszystkich obiektów statycznych pokoju (FreezeAll wstawia
  zamrożone obiekty do statycznego BSP przed malowaniem, 0x10021720), tymczasowe ciała wyłączane po policzeniu masek;
  pełny odcinek światło → wierzchołek, trafienie bliżej niż 0.1 od wierzchołka nie zasłania (0x100081f5, jak
  `ccf_vertex_paint`) — wcześniej skrócenie do 0.995 [uproszczenie]. AlliedMission7: 2440 zasłoniętych par, 58 ms.
  Pomiar bez warstwy gamma (`OA_GAMMA_OFF=1` — zrzut gry nie zawiera rampy SetGammaRamp, zrzut portu tak; liczby
  Etapów 162–164 dla mebli były z gammą portu, czyli ×1.25 za wysokie): ściana 0.99; regał 1.51 → 0.73, wazon
  1.01 → 0.88, blat biurka 1.05 → 0.85, spód biurka 0.74 → 0.71, plakat 0.83 (bez zmian). Ciemne wnętrza regału jak
  w grze; zostaje ≈ 15–25 % niedoświetlenia mebli statycznych niezależnie od cieni (plakat) [uproszczenie: zasłaniają
  wszystkie obiekty statyczne — w grze tylko z flagą +0x19b, w modelach instancji nieodczytaną].

## CcLight z mapą światła (Cc.dll, Etap 91) [kod]

- Wszystkie światła efektów AfFX dostają mapę: `SetLightMap(af_lightmap_1, 1)` (10 wywołań, tryb alfa 1);
  SetLightMap (0x10006b30) tworzy materiał „LightMap” (+0x138).
- AddAffectingLights (0x10021150): światła pokoju z +0x155 (włączone), natężeniem +0x148 > 0 i odległością obiektu
  < promień obiektu + R (+0x150) trafiają do listy obiektu: bez mapy +0x128 (cieniowanie płaskie wielokąta,
  wzór jak LitPoint), z mapą +0x12c.
- AddVisiblePolygonsToRenderList (0x1001fdd0), lista +0x12c, gdy kamera +0x9ee i materiał wielokąta +0x3c ≠ 0:
  n̂ — normalna wielokąta, d = |(v0 − L)·n̂|; gdy d < R: r = √(R² − d²), T = (v1 − v0)/|v1 − v0|/r, B = T × n̂,
  u_i = ((v_i − L)·T + 1)/2, v_i = ((v_i − L)·B + 1)/2; pomijane, gdy wszystkie u < 0 albo > 1 (tak samo v);
  kolor = kolor światła (+0x13c…) · kolor materiału (+0x50…) · natężenie, trzecia współrzędna sin(d/R).
- RenderLayerPolys (0x1001eb20): materiał LightMap, wierzchołki w układzie kamery ·0.998, alfa = (1 − sin(d/R))·1.
- Kamera +0x9ee = zmienna `option_lightmaps` (AfEngine 0x10043f58: rejestracja zmiennej typu 3 z numerem 0,
  obsługa 0x1004a1c7; domyślnie „sets option_lightmaps true”) — opcja „Lightmaps” w MmOptions.
- CcLight::PaintRoom / PaintObject / LitPoint (0x10007950, 0x10007cb0, 0x10007760) — malowanie kolorów
  wierzchołków (płaskie lub Gouraud, z testem cienia PhLine); w efektach nieużywane [kod: AfFX importuje z Cc.dll tylko CcProjector::PaintProjection (0x100102c4), bez PaintRoom /
  PaintObject / LitPoint].
- Port: `OaAircraft.world_light_polys(pokój, L, R)` (C++, siatka komórek pokoju) i `scripts/lightmap_light.gd`
  (`OaLightMapLight` dziedziczy OmniLight3D, światło Godota z `light_cull_mask = 0`, warstwa przeliczana, gdy
  zmieni się położenie, promień, natężenie lub kolor). Mieszanie trybu 1 jak sprite'y („screen” od Etapu 269, R108), kolor obcięty
  do [0, 1]. Pokój światła: z pocisku (wybuch) albo `mission_game.point_room` — przejścia przez portale od samolotu
  gracza do punktu (room_of wskazywał podwórko zamiast salonu przy ogniu w kominku) [uproszczenie].
  [uproszczenie] kolor materiału = 1, wszystkie materiały, tylko pokój światła, bez obiektów dynamicznych, obie
  strony wielokąta. Test: `tests/projector_test.gd` (13/13). Zrzuty: `work/pomiary/etap91/l_abcd.png` (wybuch
  rakiety, ogień w kominku, bomba atomowa).

## FxABombExplosion (AfFX 0x10003fb0) (Etap 62–63)

- Nadawca ABomb (Projectiles 0x100074c0): zdarzenie 0xe3, R = 0.03·D, D, gęstość Q = 6 [kod]. Odbiór 0x10005260: +0x2d → +0x7c
  (atakujący), +0x31 → +0xac (R), +0x35 → +0xc4 (Q), +0x39 → +0xc0 (D), +0x1d → +0x90 (v, nieużywane), +0x29 → pokój
  +0x8c [kod, Etap 129; tabela w WEAPONS.md].
- Typ: `abomb.ccf` (blueprint `shockwave`, tekstura af_shockwave; lokalnie `converted/effects/Abomb.glb`), szablony
  af_abomb_ground, af_smoke_black ×2, af_explosion; próbka Abomb. Instancja: czas 10, R 2, Q 6, +0xc0 80 [kod].
- Start 0x10005320: dźwięk 2R…32R, wysokość 1.2 − 0.2R; światło białe (0.5R); `shockwave` w pos; pierścień
  n1 = int((R + 1)·Q + 10) sprite'ów dymu (0.067, krycie 0.623); chmura n2 = int((R + 1)·Q) białych sprite'ów
  rozmiaru R w pos + ((0.5 − r)·0.7R, (0.3 + (0.5 − r)·0.7)R, (0.5 − r)·0.7R) [kod].
- Update 0x100045f3 (kod bez optymalizacji), k = wiek/czas, T4 = czas/4 [kod]:
  - światło: a = min(3k, 1), natężenie 1 − a, promień R + (1 − a)R;
  - fala do T4: pos + (0, 0.1, 0), skala R·(wiek/T4 + 10.2), potem usunięta; kolor węzła (0, 0, 0) przez vtable+0x58
    = CcObject::SetColor (Cc 0x100160f0): kolor dodawany do kolorów wierzchołków z obcięciem (0x10019a25, sekcja
    „FxExplosionAnim”), więc (0, 0, 0) nic nie zmienia — port rysuje teksturę bez zmian [kod, Etap 66];
  - pierścień: u = 1 − (1 − k)², E = 1 − (1 − u)², środek pos + (0, E, 0); faza = fmod(S, 2π), b = fmod(0.01S, 2π),
    krok 2π/n1; w = 0.5·cos(faza) + 0.5k²; krycie clamp((w + 0.2)·0.6(1 − k⁴)); kolor ((255 − ⌊255w⌋),
    ⌊0.7(255 − ⌊255w⌋)⌋ ×2)/255; rozmiar (0.5w + 0.3)·R/2; położenie środek + (cos(4.89b)·0.1R·w·E,
    sin(−faza)·0.05R·w·(1 − E/2), sin(4.89b)·0.1R·w·E); obrót += 0.7·dt·(1 − k²); faza, b += krok;
    po pętli S += (1 − k²)·dt;
  - chmura: q = min(4k, 1); rozmiar (1 − 0.7q)·0.7R; położenie += (pos − położenie)·0.02 na klatkę; obrót
    += (±1)·dt·(1 − q)·3; krycie 1 − q.
- Szablon chmury (+0x68) = af_explosion, SetAlphaMode(1); +0x60 i +0x64 — af_smoke_black, tryb 3 (komunikat błędu
  przy +0x64 mówi o af_abomb_cloud) [kod 0x10004248…0x1000435d, Etap 257]. Zrzuty: `work/pomiary/etap63/ab_a…d.png`.

## FxPersistentLight i obrotnica baz (Etap 63)

- Klasa baz w AfEngine (wywołanie 0x10001600; węzły normal%d, twinkler%d, rotator, broken%d, smoke) tworzy dla
  `twinkler0…9` FxPersistentLight: 0x6d położenie, 0x7a kolor (0.8, 1, 0.3), 0x72 pokój, 0xb5 opóźnienie 0.25·i,
  0xa2 zanik 1, 0xa0 okres 0.25 [kod 0x100016ec…0x100018c8]. „rotator”: SetAxisRotation i kąt += 1.25664·dt
  (0x10001cfc) [kod; +0xd4 CcSrtNode = kąt osi Y — GetRotation Cc 0x1000eb23…0x1000eb43, Etap 257].
- FxPersistentLight (0x1000ac50): zdarzenia 0x1000b490 (0x6d, 0x72, 0x7a kolor, 0xa0 okres, 0xa2 zanik, 0xb5
  następny błysk, 0x87 tryb wybuchu, 0xa5 start); start: CcLight natężenie 1, promień 0.5, CcLensFlare z gwiazdą
  af_lightmap_1 (+0x15c 0.1, jasność +0x160 1, +0x164 0.3); update 0x1000afd0: od chwili „następny” jasność 1 maleje
  o zanik·dt, po zgaśnięciu następny = czas + okres; natężenie światła 0.7·jasność [kod]. W bazach daje to
  „biegnące” światła pasa (opóźnienie 0.25·i, cykl 1.25 s).
- Gwiazda (Etap 70, `CcLensEffect::RenderLensStar` Cc 0x1000acd0, rzut 0x10020b00, widoczność 0x1000a280) [kod]:
  - I = jasność +0x160 · zanik +0x24, zanik = cos((z − near)/(far − near)·π/2);
  - kwadrat B: półwymiar S = +0x15c·f·(near/z), czyli 0.1 j. w świecie, kolor (I, I, I) — tekstura gwiazdy
    (af_lightmap_1);
  - kwadrat A: kolor światła·I, półwymiar 0.3·(near/z)·c²·S (c — cosinus kąta do osi widoku); przy near/z ≪ 1
    (near domyślnie 0.001, Cc 0x1001dac1) niewidoczny — pominięty;
  - rysowana tylko, gdy kamera i światło są w tym samym pokoju, a odcinek kamera → światło nie trafia w BSP;
  - flara 15 elementów (RenderLensFlare) nigdy nie występuje: wymaga +0x168 > 0.001 (żaden typ go nie ustawia)
    i tekstury flary (AfFX ustawia tylko SetStarTexture).
- Tryb wybuchu (0x87, +0x8d; Etap 65, update 0x1000b090…0x1000b44c) [kod]:
  - po najbliższym zgaśnięciu FxExplosion: 0x88 = 0, 0xa2 = 10, 0xb5 = 1, 0xa0 = 0.2, 0xa7 = 0 (bez obrażeń),
    0xb7 (0, −1, 0), 0xa6 położenie i pokój;
  - z prawdopodobieństwem 50% FxFire: 0xb5 = 25, 0xa2 = 2 + 0.1·(rand()%100), 0xa0 = 0.01·(rand()%100),
    0x6e = 1 + 0.002·(rand()%100);
  - potem światło przestaje się odświeżać.
  Funkcja: `effects._plight_boom`.
- Obrotnica (Etap 65): dzieci węzła „rotator” z CCF (pręty, antena radaru) obracają się razem z nim. Wcześniej
  w spłaszczonym modelu obracał się pusty węzeł.
- Zrzut: `work/pomiary/etap63/baza_a.png` (AxisMission1, 8 świateł pasa).

## Detal efektów i woda (Etap 68)

- `detail_effects` (1…100) → NfMain+0x13c = 0.01·wartość (AfEngine 0x1004a26d…0x1004a293) [kod]. Port: `OaEffects.detail`
  z user.ini gracza (`sets detail_effects "100"`; domyślnie 100 jak w Cc.dll). Mnoży liczbę odłamków FxDebrisBurst,
  cząstek ich dymu (14) i FxSmoke.
- `AfVehicle::IsInWater` (0x10020fd0) = flaga +0x465 z kroku pojazdu (0x1001bcac…0x1001bdd6) [kod]:
  - pojazd niebędący jednostką pływającą: w wodzie i y > linii wody (+0x468) → poza wodą;
  - odcinek od poprzedniego do bieżącego położenia, trafiony wielokąt o powierzchni 15: flaga = wejście z góry,
    linia wody = bieżące y.
  Port: `effects._in_water` (stan w meta węzła); stronę ustala znak ruchu względem normalnej wielokąta zwróconej w górę — dla poziomej wody to ta sama reguła co
  PhLine „ruch·n > 0” z normalną danych skierowaną w dół (Etap 99 [kod], `mission_game._check_crashes`).
  Wcześniej było przybliżenie „woda do 3 j. nad pojazdem”.
- Trzy wpisy FxDebrisBurst w Projectiles (0x1000c3c9, 0x1000d4d1, 0x10010419) to LoadType w konstruktorach typów
  (wstępne wczytanie typu), nie wysyłki — parametry odłamków są kompletne [kod].

## FxSmoke — dym zniszczonej bazy (Etap 64)

- Typ AfFX 0x1000c570, szablon af_smoke_white w trybie 3 [kod].
- Instancja 0x1000c690 [kod]:
  - gromada NfParticleCluster (+0xd0) z NfParticleSphereBurst (+0x104);
  - wartości domyślne: 0x6e = 1, 0xb5 = 10, kolor biały.
- Zdarzenie 0xb8 (0x1000c950): kolor ARGB z u32 [kod].
- Start (0x1000c800) [kod]:
  - SetData(3, 0.3, 1.5, 0.5, 0.05, 0.005, 0.1·v);
  - przyspieszenie (0, v, 0), gdzie v = 0x6e;
  - pętla i zachowanie martwych cząstek;
  - liczba cząstek int(k·0xb5), gdzie k to pole +0x13c obiektu NfMain [kod]; k = 0.01·`detail_effects` (sekcja wyżej, Etap 68 [kod]; port `OaEffects.detail`);
  - InitSprites(kolor, 0xa0, rośnie), Trigger(3).
- Odświeżanie (0x1000c780): działa, dopóki wiek ≤ życie. W ostatnich 3 s gromada przestaje odnawiać cząstki [kod].
- Nadawca: klasa bazy, zdarzenie 0xbb (AfEngine 0x100019d8…) [kod]:
  - 0x87 do 10 świateł twinkler;
  - FxSmoke w węźle GetByName("smoke", przedrostek), czyli smoke0 / smoke4, z parametrami 0xa2 = 40, 0x6e = 0.9,
    0xb8 = szarość rand()%255, 0xa0 = 1, 0xb5 = 20;
  - potem normal0 ukryty, broken0 widoczny.
- Każdy węzeł INS3 GuAllyBase / GuAxisBase modelu bazy to osobny aktor z własnym dymem (Etap 65, GROUND_UNITS.md).
  Bez danych gry (jeden aktor na model) dym startuje we wszystkich węzłach smoke* [uproszczenie].
- Funkcje: `effects.smoke()`, `mission_game._base_break()`, `_base_smoke()`.
- Zrzut: `work/pomiary/etap64/smoke_a.png`.

## Rozbicie IaBreakable (Etap 69) [kod]

- Części modelu: siatki pod „normal”, „broken”, „shards” (GetByName z przedrostkiem). Model w Godocie jest spłaszczony,
  więc przynależność daje łańcuch `extras.ccf_parent` (ccf2gltf 0.5.0; modele `dynamic/` przekonwertowane ponownie).
  Inicjalizacja 0x73 (0x1000cec8…0x1000cfa1): normal widoczny i kolizyjny, broken i shards ukryte, bez zderzeń.
  Materiał dźwięku z nazwy tekstury modelu: glass 0x16, stone 0x17, pottery 0x18, porcelain 0x19
  (`Sound\Ingame\Breakables`).
- D (+0x400) = detail_effects·0.01·|półwymiary „normal”| (`CcSrtNode::CalcBox` 0x10016150: 1. argument —
  półwymiary, 2. — środek). Odłamków (+0x404) = int((3D + 1)·n), n = liczba dzieci „shards”; odłamek i — kopia
  dziecka i % n, przesunięcie = położenie dziecka względem „shards” w świecie.
- Trafienie (0xb3): błysk +0x3f4 = 1, maleje o 6·dt; zdarzenie 5: `SetColor(f, f, f, 0)` modelu — kolor dodawany do
  wierzchołków. Port: nakładka addytywna na siatkach normal.
- Rozbicie 0xbf → vtable+0xc4 (0x1000d970), potem 0xbb (normal ukryty bez zderzeń, broken widoczny, shards ukryty):
  - dźwięk +0x3fc;
  - odłamki: `NfParticleSphereBurst::SetData(20, 1, 5, 1, 4, 0.3, 1)`, przyspieszenie (0, −4.91, 0), Trigger(0),
    cząstki ze zderzeniami (+0x59 = 1) i przesunięciem +0x2c;
  - dym (gdy jest af_smoke_white): `SetData(1, 0.2, 1, 0.1, 0.2D, 0.05D, 0.1)`, int(4D) sprite'ów,
    `InitSprites(0x6fe0e0e0, 2D, bez wzrostu)`, Trigger(0).
- Refresh 0x1000db90: kopia = położenie cząstki + przesunięcie; skala 1 − wiek_wzgl (życie 20 s); w locie obrót ±dt·S
  wokół x i y (+ dla nieparzystego indeksu) i −0.66·dt·S wokół z; po spoczynku bez obrotu.
- `NfParticle::Refresh` ze zderzeniami (0x1004bca0): odcinek (p + przesunięcie) → (p + v·dt + ½a·dt² + przesunięcie),
  PhLine z obiektami dynamicznymi. Trafienie: p w punkcie trafienia, v = e·odbicie(v), e = +0x54 = 0.4 (konstruktor
  0x1004badc). Woda (15): p przy t + 0.1, v·0.2, a = (v.x, −1, v.z), S·0.5. Bez trafienia przyspieszenie obracane
  wokół y o 2dt. |v| < 0.3 → S·max(0, 5|v| − 0.5); |v|² ≤ 0.005 dłużej niż 1 s → spoczynek. Potem v += a·dt.
- Port: `effects.breakable_shatter`, `mission_game._breakable_parts/_breakable_shatter`. Zrzuty: `work/pomiary/etap69/brk0…4.png`.
- Etap 112 — znaki obrotu z kodu (0x1000dd33…0x1000df9e) [kod]: wiersze macierzy +0xa0 to osie lokalne w układzie
  świata (CcSRT::InheritParentSRT, Cc 0x1002bfd0: świat = x·w0 + y·w1 + z·w2 + p), a M·R obraca każdą oś wokół osi
  świata, kolejno x, y, z. Wzory: x — (y, z) → (c·y + s·z, c·z − s·y); y — (x, z) → (c·x + s·z, c·z − s·x);
  z (kąt −0.66·dt·S) — (x, y) → (c·x + s·y, c·y − s·x). W układzie gry (lewoskrętnym) to Rx(−a), Ry(+a),
  Rz(+0.66·dt·S); po odbiciu z do Godota (p' = (x, y, −z)): Rx(+a), Ry(−a), Rz(+0.66·dt·S). Port miał odwrócone
  znaki y i z (stałe z kodu bez uwzględnienia wzoru i odbicia) — poprawione.
  Przyspieszenie cząstki bez trafienia (CcCoord3d::RotateByVector((0,1,0), 2dt), Cc 0x1002b9c0 — Rodrigues ze znakiem
  −s·(n×v), czyli R(−kąt)) po odbiciu daje Ry(+2dt) — port zgodny. Odłamek FxDebrisBurst (0x10039590, wzór Rx(−S·dt)
  na wierszach) po odbiciu: Rx(+S·dt) — port zgodny.

## Generator odłamków szyby — NfParticleConeBurst (Etap 70) [kod]

- Etap 69 błędnie przypisał szybie generator walcowy. Konstruktor w IaWindow (0x10014cdd) to `NfParticleConeBurst`
  (0x1004cf70, vtable 0x1007caa8, Generate 0x1004cfb0). `NfParticleCylinderBurst` (0x1004d2e0) używa ktoś inny.
- `SetData` (0x1004d260): +0x4 życie, +0x8 ułamek, +0xc obrót, +0x10 ułamek, +0x38 kąt stożka, +0x28 prędkość,
  +0x14 ułamek prędkości, +0x18 ułamek przyspieszenia; przyspieszenie z wektora +0x2c…+0x34; oś stożka +0x1c…+0x24.
- Generate: azymut φ = rand·2π, odchylenie θ = rand·+0x38; v = prędkość·(cos θ·d + sin θ·(cos φ·e1 + sin φ·e2)),
  położenie = położenie gromady.
- Szyba: SetData(3, 0.5, 0.2, 0.05, 0.1, 4, 2, 1), +0x30 = −6 → życie 1.5…3 s, obrót ±(0.01…0.2), stożek 0.1 rad,
  prędkość 4…8 (ułamek 2 powiększa), grawitacja 6; oś d = ± oś Z węzła szyby po stronie lotu pocisku
  (ProjectileCollision 0x10014d80 zapisuje +0x538 = generator +0x1c). Port: `effects.shards` z `_cone_dir`.
  Etap 257 [kod 0x1004d034…0x1004d1f0]: wektory boczne w układzie gry a = (dy, dx, 0)/L, b = (dx·dz, −dy·dz,
  dy² − dx²)/L (L = √(dx² + dy²); przy dx = dy = 0: a = (1, 0, 0)), v = cos θ·d + sin θ·(cos φ·a + sin φ·b) bez
  normowania — a nie jest prostopadłe do d przy dx·dy ≠ 0; port liczy tak samo (`_cone_dir`, wcześniej (dy, −dx, 0)
  i iloczyn wektorowy).

## Odłamki szyby (IaWindow, Etap 64)

- Rozbicie (0x10014f40) tworzy instancję „shards” z Shards.ccf i ustawia odłamki „shard%d” w układzie węzła okna [kod].
  Plik Shards.glb powstaje z ccf2gltf.
- Gromada z generatorem 0x1007cab0 [kod]:
  - SetData(3, 0.5, 0.2, 0.05, 0.1, 4, 2, 1);
  - pole +0x30 = −6;
  - Trigger(0.04).
- Cząstka odłamka (0x10014840): położenie cząstki + przesunięcie odłamka, obrót S·dt·(0.9, −1.1, −1.3) wokół osi x, y, z
  [kod]. Etap 112: obrót wokół osi świata jak przy IaBreakable (x i y — wzory na wierszach +0xa0, z — RotateByZAxis,
  Cc 0x10002390: (x, y) → (c·x + s·y, c·y − s·x)); w układzie gry Rx(−0.9σ), Ry(−1.1σ), Rz(+1.3σ), w Godocie
  Rx(+0.9σ), Ry(+1.1σ), Rz(+1.3σ), σ = S·dt. Port obracał wokół osi lokalnych ze znakami (+, −, −) — poprawione.
- Generator: NfParticleConeBurst — sekcja wyżej (Etap 70). Szablon skalowany do wymiarów szyby.
- Funkcja: `effects.shards()`. Opis klasy: `docs/INTERACTIVES.md`.

## Cień pojazdu — CcProjector `<typ>shadow` (Etap 144) [kod]

- Konstruktor AfVehicle (AfEngine 0x1001ab7f…0x1001ac14): CcProjector, kolor (1, 1, 1), SetPartial, tekstura z grupy
  tekstur typu o nazwie „%sshadow” (0x1001a344) — pliki `Graphics\Models\<typ>\Textures\<typ>shadow.gti` (64 × 64,
  czarne, sylwetka w alfie, nos u góry obrazu; AuB17 / AuJunker86 mają pliki `AcB17shadow` / `AcJunker86shadow`
  [pomiar]); AddToRoom; wskaźnik `+0x3c0`. Tekstura `shadowmap` (`+0x3bc`) i tryby `shadows` kamery nie są używane.
- Krok pojazdu (0x1001d067…0x1001db4e), gdy `option_actorshadows` (NfMain +0x134) i pojazd nie w wodzie (+0x465):
  - D = Σ po liście świateł pokoju (GetNextLight; włączone +0x155, |d|² ≤ zasięg² +0x150) d·(zasięg − |d|)/|d|,
    d = pojazd (+0x194) − światło (+0x84); FDIVRP (DE F1, 0x1001d192): (zasięg − |d|)/|d|. Na liście są też
    światła efektów (FxPersistentLight pasa baz: zasięg 0.5, 0x1000b521, włączane 0x1000b56a);
  - brak świateł → rzutnik wyłączony (+0x71 = 0); D = 4·D/|D| (0x1001d250); PhLine pojazd → pojazd + D, bez trafienia —
    wyłączony;
  - osie FromDirection(D) obrócone wokół D tak, by nos na teksturze szedł za kursem; półwymiary sx / sy = rzut
    półwymiarów OBB pojazdu (+0x340…+0x348) na osie X / Y; początek = pojazd − Ẑ·max(sx, sy); głębokość =
    4·t + 0.5 + max(sx, sy); natężenie 1 — widoczna strona w ≥ 0 z zanikiem (1 − w) jak każdy rzutnik.
- Port: `mission_game._update_actor_shadows` — co klatkę nowe nakładki na BSP pokoju (`effects._proj_nodes`) i na
  trójkątach obiektów poziomu w pokoju, z siatek widocznych w danej chwili (LOD przełączany kamerą) [uproszczenie:
  trójkąty siatek zamiast list obiektów CcRoom; tylko samoloty]. Warstwy rzutników (`effects._proj_mat`) mają
  `render_priority = 1`, żeby rysowały się po przezroczystych materiałach (pas bazy GuAllyBase ma alfę) — w grze
  warstwy idą po wielokątach (RenderLayerPolys) [uproszczenie: kolejność przez priorytet].
- Pomiar: `work/pomiary/etap144/cien_porownanie.png` (z lewej gra pod Wine, z prawej port) — cień w tym samym
  miejscu, tego samego kształtu i ciemności.
- Etap 145 — wszystkie pojazdy AfVehicle: półwymiary `+0x340` pojazdów naziemnych i okrętów to półwymiary bryły
  modelu (vtable+0x38 modelu → `+0x340`, kopia do `+0x328`, AfVehicle 0x1001b5aa…0x1001b5e3) [kod] — w porcie
  `GroundBody.half` / `WaterUnit.cls.half`; okręt w wodzie (`+0x465`) bez cienia. Pliki pojazdów naziemnych i sterowców
  mają nazwę `…Shadow.gti` (archiwum bez rozróżniania wielkości liter; GuTiger w katalogu `textures`) — miękkie
  prostokątne plamy z alfą 3…254 [pomiar `work/pomiary/etap145/alfa_gu.png`]. Nos w osiach portu: samolot i okręt
  +z węzła, pojazd naziemny −z (GroundBody). Rzutnik nie maluje modeli aktorów [uproszczenie].
  Przezroczyste materiały aktorów (OA_ALPHA, bez zapisu głębi) mają `render_priority = 2`, żeby cień na podłodze nie
  przebijał przez pojazd (`mission_game._actor_alpha_after_layers`) [uproszczenie: kolejność przez priorytet].
  Wydajność [projekt własny, bez wpływu na rozgrywkę]: bez okna (headless) cienie pomijane; nakładki zostają, dopóki
  pojazd, jego pokój i widoczność siatek pokoju się nie zmienią; pojazd dalej niż 4.5 j. poza kadrem — bez cienia.
  Koszt w AxisMission7 (14 pojazdów) średnio 5.4 ms na klatkę, AlliedMission3 2.7 ms [pomiar].

## Nieosiągalne w grze (nieprzeniesione)

Nieosiągalne w grze (Etap 69, [kod]): FxExplosion z gęstością > 0 — żaden nadawca nie wysyła zdarzenia 0xa8
(sprawdzone `push 0xa8` w AfEngine, AfFX, Projectiles, AirCraft, GroundUnit, Interactive, Pickups); FxLargeExplosion
i FxBlackSmokeTail — nazwa występuje tylko w rejestracji AfFX, a skrypty misji (52 pliki AFS) nie używają `CreateFX`
(jedyne odwołania to `LoadType("FxExplosion")`).

## Etap 169 — flaga +0x19b (R58) [kod]

- Przy wczytywaniu instancji chunk 0xF0B0 (u32 ≠ 0) ustawia `+0x19a` (statyczny), a 0xF0B1 ustawia `+0x19b`
  (Cc 0x10028f81…0x10028fac).
- FreezeAll (0x1002175b…0x1002179f) dodaje do statycznego BSP pokoju tylko obiekty z `+0x19a` **i** `+0x19b`
  (0x10022f50). `+0x19b` nie dotyczy więc oświetlenia. Wyznacza, które obiekty statyczne zasłaniają światło przy
  malowaniu.
- W `allied_7.ccf` 22 z 72 statycznych obiektów ma 0xF0B1 = 0: włączniki, `plot_building*` i 11 części domu
  `allied_7`. Port od Etapu 165 bierze jako zasłony ściany wszystkich siatek `ccf_static`, więc może zasłaniać więcej
  niż gra.
- Do zrobienia: zapis 0xF0B1 w extras (ccf2gltf), żeby zasłony brały tylko obiekty z obiema flagami. Potem pomiar
  jasności mebli AM7 ponownie.

## Etap 171 — R58: filtr zasłon 0xF0B1

- ccf2gltf 0.6.6: węzły statyczne (`ccf_static`) bez chunka 0xF0B1 w żadnej instancji dostają `extras.ccf_collide = false`
  (0xF0B1 → CcObject +0x19b, Cc 0x10028fac; FreezeAll wstawia do statycznego BSP tylko obiekty z +0x19a i +0x19b,
  0x1002175b…) [kod]. Modele `static/` (104) przekonwertowane ponownie — geometria i JSON bez extras identyczne; 30 z 235
  siatek statycznych bez 0xF0B1 (plakaty, notesy, kostki, tablica ogłoszeń, kufry, gramofon…).
- `mission_game` bierze zasłony tylko z siatek `ccf_static` z `ccf_collide` ≠ false.
- AlliedMission7: zasłonięte pary 2440 → 2437, jasności mebli bez zmian względem Etapu 165 [pomiar
  `work/pomiary/etap171/am7_f0b1.png`] — filtr nie jest przyczyną niedoświetlenia ≈ 15–25 %; przyczyna otwarta.
- Błyski przy pasie na zrzucie z gry to światła migające bazy (FxPersistentLight `twinkler%d`) — w porcie widoczne po
  ≈ 3 s od startu; na zrzucie z pierwszej klatki jeszcze nie świecą (opóźnienia 0.25·i) [pomiar].

## Etap 173 — tło BCKD w misjach (R60) [kod + pomiar]

- NfMission wczytuje scenę z chunku `BCKD` pliku `.world` i bierze węzeł „backdrop” (+0x7c, AfEngine 0x1002e068…0x1002e17d).
- NfEngine co klatkę (0x10040505…0x10040525) przenosi węzeł do położenia kamery (+0x84 → +0x94), a w siatkach `clouds0`,
  `clouds1`, … dodaje dt·0.05 do drugiej współrzędnej mapowania (dt = czas klatki w ms · 0.001, prędkość +0x10c = 0.05 z
  konstruktora 0x1003f9e0; 0x10040529…0x1004062c).
- Rysowanie (0x10040777…0x10040848): pokój sceny tła z odcięciem near…10000 i `Render(false)`, potem pokój kamery
  z odcięciem near…far i `Render(true)` — dom zawsze przykrywa tło.
- Port: `scripts/backdrop.gd` (OaBackdrop) — sceny `converted/backdrops/*.glb`, shader przesuwa głębię w pasmo z/w
  −0.9996…−0.9998 tuż przy dalszej płaszczyźnie z zachowaniem kolejności odległości (chmury przed kopułą) [projekt własny:
  zamiast drugiego przebiegu]. Konwencja głębi renderera gl_compatibility (odwrócona, NDC −1…1, dal = −1) ustalona
  doświadczalnie [pomiar `work/pomiary/etap173/am5_band.png`]. Zrzut podwórka AxisMission10: tło zachodu za domem
  i drzewami (`work/pomiary/etap173/axm10_podworko.png`).
- Przy okazji z kodu NfEngine: odcięcie bliskie +0x104 = 0.25 (0x1003f9cc), dalekie = zmienna `view_distance`
  (0x1004a2e6: zakres 0…450 → `zclip_far N.0`; user.ini gry: 250) — port miał 0.02 / 500 [projekt własny]; tło widoku
  czarne (sterownik czyści na czarno) zamiast szarego.

## Etap 176 — tekstury tła z grupy tekstur świata; R58: malowanie przez portale [kod + pomiar]

- **Tło `sky`:** `fineday` / `fineclouds` są w dwóch katalogach. GtTextureGroup::Load (Cc 0x10046c30) bierze pierwszy plik według kolejności katalogów grupy (nowy na końcu, 0x10046e00). NfMission dopisuje `Graphics\Backdrops\textures` do grupy świata (AfEngine 0x1002e08a), więc wygrywa `Graphics\Textures` [kod]. ccf2gltf 0.7.0 `--texture-path-before`, tła ponownie; zgodność z Wine w edytorze df_1 [pomiar].
- **R58:** obiekty zamrożone (statyczne) są malowane także światłami pokoi, które mają portal do ich pokoju — PaintRoom 0x10007a1d…, dwa portale = dwa malowania; zasłony liczone w pokoju światła [kod]. Port: `mission_game._paint_lights`.
  - AlliedMission7: wynik bez zmian (meble ≈ 0.71 jasności gry). Światło `backyard` nie sięga mebli albo jest zasłonięte.
  - Świateł świata (pokój 0) w allied_7 nie ma, więc ta hipoteza odpada. Skala obiektów w CCF = 1 (normalne nie są skalowane).
  - Przyczyna niedoświetlenia dalej otwarta.

## Etap 177 — R58: normalne gry i farba w pamięci [kod + pomiar]

- `CcMesh::RecalcVertexNormals` (Cc 0x10012e90, eksport 1041): dla każdego wielokąta normalna ściany (normowana,
  0x10013549), dodawana do normalnej każdego z trzech wierzchołków (+0x10 wierzchołka, przydział 12 B przy pierwszym
  użyciu, 0x10013581); na końcu każda normalna wierzchołka ·1/√|n|² (0x10013623…0x1001366a) [kod]. Normalne liczone
  przez grę są więc jednostkowe — PaintObject (`+0x3c` = 1) nie dostaje dłuższych normalnych. Meble AM7 mają zresztą
  `+0x3c` = 2 (normalna ściany; port od ccf2gltf 0.6.5) [pomiar raportu]. Trop wykluczony.
- Układ farby w pamięci [kod]: CcPolyPaintTriF (konstruktor 0x10014110, vtable Cc+0x4a578) — trzy kolory float4 w
  +0x4, +0x14, +0x24 (narożniki 0, 1, 2); obiekt `+0x120` → siatka, siatka `+0x120` liczba wielokątów, `+0x12c` tablica,
  wielokąt `+0x8/+0xc/+0x10` indeksy wierzchołków, `+0x14` materiał, `+0x18` farba; obiekt `+0x14c` wierzchołki w świecie.
  CcObject: vtable Cc+0x4a5f0, `+0x4c` położenie w świecie, `+0x84` lokalne.
- Pomiar w Wine (AM7, `work/pomiary/etap177/wine_am7_start.png`): farby regału nie udało się wskazać — położenie
  poziomu (`position_game`) nie występuje w pamięci (obiekty zamrożone), trójkąty statycznego BSP leżą w innym układzie;
  przeszukiwanie po 4 KB na wywołanie za wolne. Do zrobienia: zrzut obszaru pamięci do pliku i dopasowanie wielokątów
  regału po geometrii.
- Shader: natężenie światła nieobcinane do 1 (PaintRoom obcina, 0x10007950) — mogłoby tylko rozjaśnić port, nie
  tłumaczy niedoświetlenia; bez zmian do czasu pomiaru farby.

## Etap 178 — R58: farba regału odnaleziona w pamięci gry [pomiar + kod]

- Droga do obiektu (AM7 w Wine): dokładne bajty lokalnego wierzchołka siatki z pliku (`bookshelf_kid`, (−0.0800, −2.2400,
  0.6000)) → struktura wierzchołka (0x30 B: położenie, wskaźnik) → tablica wskaźników wierzchołków → siatka (`+0x130`)
  → obiekt (`+0x120`). Siatka: `+0x114` = 131 wierzchołków, `+0x11c` promień 5.69, `+0x120` = 126 wielokątów,
  `+0x12c` tablica wielokątów, `+0x130` tablica wierzchołków [pomiar; liczby zgodne z plikiem].
- Obiekt (vtable CcObject): `+0x199…+0x19b` = 1 (widoczny, zamrożony, w statycznym BSP), `+0x14c` wierzchołki w świecie;
  węzeł siatki ma położenie lokalne (−5.616, 17.007, −5.143) i kąt y = −π względem instancji.
- Wielokąt (0x30 B): `+0x8/+0xc/+0x10` indeksy, `+0x14` materiał, `+0x18` farba CcPolyPaintTriF; farby kolejnych
  wielokątów leżą po sobie co 0x40 B. Przykład: ściany oświetlone 0.650–0.660 (szare, r = g = b), ściany bez światła 0.2
  (= color1 materiału) [pomiar].
- Porównanie narożnik po narożniku z portem wymaga odczytu ok. 20 KB (wielokąty, farby, wierzchołki) — narzędzie
  `pamiec_zrzut` (oa_test_mcp 0.3.6) zbudowane; działa po ponownym uruchomieniu aplikacji Claude.

## Etap 179 — R58: farba z pamięci gry narożnik po narożniku [pomiar]

- Zrzut sterty AM7 (0x2700000…0x5A00000, `pamiec_zrzut` z adresem) i diagnostyka portu `OA_DUMP_PAINT=<nazwy>`
  (`mission_game._dump_paint`: jasność narożników wzorem shadera `obj_vertex_light` z maską zasłon; zapis JSON) —
  skrypty `work/pomiary/etap179/` (`mem.py`, `porownaj.py`, `dopasuj.py`, `wszystkie.py`).
- Dopasowanie narożników po współrzędnych lokalnych (dokładne) i normalnej ściany. Wyniki port / gra (narożniki
  oświetlone): regał 0.82, biurko 0.75, komoda 0.98 [pomiar].
- **Wzór PaintObject potwierdzony liczbowo:** farba gry = 1 − (1 − 0.2)·(1 − k) z jedną lampą pokoju (natężenie 1, wewn. 8,
  zasięg 18 — pola CcLight z pamięci zgodne z plikiem), światło podwórka przez okno zasłonięte jak w porcie. Komoda:
  zgodność z lampą w położeniu z pliku (−8, 19, 4) — błąd średni 0.0000.
- **Różnica = położenie lampy względem obiektu w chwili malowania.** Regał: farba gry odtworzona z błędem 0.0003, gdy lampę
  przesunąć do (−6.02, 19, 5.50) (geometria regału z portu, zgodna z obrazem gry); szafka nocna — (−4.81, 19, −4.17),
  plakat — (−17.45, 19.4, 4.55), gramofon — (−18.31, 19.3, 7.8) (błędy 0.0002–0.0004); biurko i lampka nie pasują do
  jednej lampy (cienie / inne zasłony). Efektywne położenie lampy zależy od obiektu — reguły (np. położenie instancji
  albo przesunięcie węzła MESH w scenie CCF w chwili VertexPaint) jeszcze nie ustaliłem [pomiar; sprawa zamknięta w Etapie 181 — farba i obraz AM7 zgodne z grą].
- Pola `+0x14c` (wierzchołki „w świecie”) i `+0x4c` obiektów oraz świateł są w chwili odczytu w różnych układach
  (bufor roboczy) — nie nadają się do odtwarzania geometrii malowania; tylko komoda miała `+0x14c` = świat portu.

## Etap 180 — R58: zrzut z Etapu 179 pochodził z AlliedMission2 [pomiar + kod]

- **Zrzut sterty z Etapu 179 to AM2, nie AM7:** w pamięci `AlliedMission2` / `Levels\allied2.level` / `allied_2.world`,
  a obiekty regału, biurka, komody i półki stoją dokładnie w położeniach z `allied2.json` (regał (−5.616, 17.007, −5.143),
  obrót −π; w AM7 (3.134, 17.007, 7.877), π/2). Profil `precell` ma odblokowane tylko misje 1–2, więc klik w wiersz
  Mission 7 zostawiał wybraną misję 2. Profil `oatest10` ma odblokowane wszystkie misje (wybór AM7 potwierdzony
  odprawą „Nocny wypad”). „Efektywne położenia lampy” z Etapu 179 to skutek porównania gry AM2 z portem AM7 —
  wnioski o przesuniętej lampie są nieważne [pomiar].
- Transformacja malowania z kodu: `PaintObject` (Cc 0x10007ceb) woła `CcObject::UpdateWorld` (0x1000e440 — świat =
  rodzic · lokalne (0x1002bfd0), bez rodzica świat = lokalne `+0x94` / `+0xa0`; ważność przez skrót macierzy `+0x1c`
  (0x1000dd90) i skrót rodzica `+0x18`), potem v_świat = x·`+0x58` + y·`+0x64` + z·`+0x70` + `+0x84`
  (0x10007d00…0x10007d69) [kod]. Z tą transformacją z pamięci farba regału AM2 = wzór z lampą z pliku (−8, 19, 4):
  136 oświetlonych narożników, błąd 0.00000 [pomiar `work/pomiary/etap179/swiat_obiektu.py`].
- **Port = gra w AM2 narożnik po narożniku** (`OA_DUMP_PAINT` w AM2, `work/pomiary/etap180/porownaj_am2.py`): regał
  378 narożników, komoda 132, biurko 183, szafka nocna 336, plakat 12 + 12, gramofon `obj18` 66, półka 3 — |port − gra|
  ≤ 0.0001. Gramofon `cube8`: 4 narożniki wspólnego wierzchołka ostrosłupa przestawione przy dopasowaniu (te same
  wartości 0.911 / 0.323 / 0.200 / 0.218 w obu zbiorach) — artefakt dopasowania [pomiar].
- Zrzut gry z Etapu 161 (`work/pomiary/etap161/por_AlliedMission7.png`) to prawdziwa AM7 (ten sam układ co AM7
  z `oatest10`), więc ciemniejszy regał portu w AM7 pozostaje. Przyczyna jest specyficzna dla AM7 (misja nocna, inny
  układ mebli) — potrzebny zrzut farby z AM7 (profil `oatest10`) (→ Etap 181 [pomiar]: farba i obraz AM7 zgodne z grą).
- Zachowanie portu bez zmian (bez regresji).

## Etap 181 — R58 zamknięte: farba i obraz AM7 zgodne z grą; R37 — niebo w misji [pomiar]

- Zrzut sterty z prawdziwej AM7 (profil `oatest10`; w pamięci `Levels\allied7.level`) i porównanie z `OA_DUMP_PAINT` portu
  AM7 (`work/pomiary/etap181/porownaj_am7*.py`): |port − gra| ≤ 0.0001 dla wszystkich odnalezionych siatek pokoju dziecka —
  regał 378 narożników, komoda 132, biurko 213, szafka nocna 336, lampka 150, tablica (8 siatek), roślina (4), plakietka,
  plakaty, serpentyny, gramofon (3 siatki; `obj18` — 2 narożniki wspólnego wierzchołka przestawione przy dopasowaniu),
  notes. Siatki wyszukiwane po strukturze (liczba wierzchołków `+0x114`) i kształcie: lokalne wierzchołki gry są
  przesunięte względem siatek glb o stały wektor (np. regał (0, 4, 0) — przesunięcie węzła wliczone przez ccf2gltf), więc
  wyszukiwanie po bajtach wierzchołka z glb ich nie znajduje [pomiar].
- Obraz startowy AM7 (Wine vs port, kadr zgodny): średnia jasność 56.7 / 56.0; obszary port / gra: regał 1.13–1.19, blat
  1.04, pas 1.01, drzwi 0.96, ściany 0.84–0.94, podłoga 0.92, wazon 0.91 (różnice ± kilkanaście % to przesunięcie kadru
  o kilka pikseli). **Zrzuty misji porównywać z gammą portu** (`OA_GAMMA_OFF=1` daje całość ×0.75) — zrzut misji z Wine
  zawiera mnożnik gammy; uwaga z Etapu 165 dotyczy ekranów frontendu [pomiar]. Ciemniejsze meble z Etapu 161 to stan portu
  sprzed Etapów 164–176 (zasłony, malowanie przez portale) przy porównaniu bez gammy [pomiar: po Etapach 164–176 z gammą jasności zgodne — liczby wyżej].
- **R37 — niebo w misji:** AM7 w Wine, wylot przez okno pokoju dziecka na podwórko (położenie gracza zapisane w trzech
  kopiach: `+0x194`, `+0x1a4`, bryła `+0x278` — bez kopii bryły pojazd wraca po wybudzeniu; obrót samolotu klawiszem na
  ziemi, potem przesunięcie). Port z kamerą testową `OA_CAM_POS` / `OA_CAM_LOOK` w tym samym miejscu: tło `sky.ccf` w obu,
  błękit (208, 227, 255) gra / (202, 226, 255) port, chmury (250, 255, 255) / (249, 254, 255) [pomiar
  `work/pomiary/etap181/wine_AM7_niebo.png`, `port_AM7_niebo.png`]. AM7 („Nocny wypad”) ma w grze dzienne niebo — port tak samo.
- Ster wysokości gracza w `lot_autopilot`: dodatni opuszcza nos (−1.376 = pełny w górę) [pomiar].
- Zachowanie portu bez zmian (bez regresji).

## Etap 224 — ślady i efekty wybuchów (R73, R74); cień pokoju (R75); obiekty na bieżąco (R76)
- R73 [kod]: FxExplosion (AfFX 0x100031d0) tworzy AfImpactMark (+0x68) i woła Feed(pos, pokój, −v̂, 0.5R) jak
  FxExplosionAnim. Port: `effects.explosion_fx(pos, r, life, dmg, v, room)` karmi ślad, gdy pokój ma geometrię;
  przy v = 0 kierunek zerowy, jak −v w oryginale (OaProjector.axes_from_direction: atan2(0, 0) = 0 →
  oś Z gry, bez NaN; Cc CcAxisRot::FromDirection (0x1002bb10): x = atan2(y, √(x² + z²)), y = atan2(x, z), z = 0 przez
  fpatan — dla zera atan2(+0, +0) = 0 jak w porcie (Etap 228) [kod]; znak zera w −v̂ oryginału nieustalony; port przyjmuje +0 (kąty 0) [uproszczenie — przy −0 atan2 dałoby obrót
  o −π wokół y, czyli odbicie tekstury śladu; dotyczy tylko v = 0].
  Błysk z `_plight_boom` przekazuje v = (0, −1, 0) [projekt własny: ślad pod błyskiem].
- R74 [kod]: FxUwExplosionAnim (0x100078c6) również karmi ślad (ten sam konstruktor — materiały 0 i 15 bez tekstury,
  więc na wodzie niewidoczny, na dnie widoczny). Port: usunięty warunek `not uw`. FxABombExplosion był już z kodu
  (Etapy 62–63, WEAPONS.md) — bez zmian.
- R75 [pomiar; → Etap 247 [kod]: warunek FreezeAll, R75 ✅]: diagnostyka `OA_E224_ROOM` (tests/_e224_geo.gd) w AlliedMission1 / kids_room —
  siatki bazy (opony, LOD, „thingy”) mają tylko `extras.ccf_parent`, bez `ccf_static`; znaczniki (HeGreen / HeYellow)
  mają `ccf_static = true`. Filtr „tylko `+0x19a`” zgasiłby cień na pasie bazy potwierdzony zrzutem z gry (OQ 71,
  Etap 144), więc port dalej maluje wszystkie widoczne obiekty poziomu [uproszczenie]; potrzebny dokładny warunek
  zamrażania instancji poziomu przez CcWorld::FreezeAll (moduł Cc, poza zdeasemblowanymi plikami) — OQ 71.
- R76 [pomiar]: ścieżka obiektów oświetlanych na bieżąco nadal działa po R58 — w regresji 22…81 obiektów na misję
  (`obiekty oświetlane na bieżąco`, logi work/pomiary/etap224/reg); instancje statyczne światłami pokoju
  (`_setup_instance_lights`) również. Normalne z glTF dla trybu `+0x3c` = 2 i farby płaskiej pozostają
  [uproszczenie] — zgodność obrazu sprawdzona w Etapach 177–181 (R58).

## Etap 229 — trafienie IaBreakable / IaFlammable przez wielokąty (R87) [kod + pomiar]
- AfInteractive przypisuje właściciela (uid) poddrzewu modelu; IaBreakable 0x73 (0x1000cf3d…0x1000cf6c) zeruje go tylko
  dla „broken” (vtable+0x50(0, 1)) — pocisk (PhLine) trafia wielokąt „normal” i daje ProjectileCollision aktora; 0xbb
  wyłącza zderzenia „normal”. Port trafiał te przedmioty kulą promienia (ścieżka trybu bez archiwum działała także
  z archiwum — wykryta diagnostyką `OA_R87=1`). Teraz `mission_game._ia_actor_body`: ciało aktora z widocznych siatek
  „normal” (IaBreakable) albo całego modelu (IaFlammable) i statyczne ciała tych siatek wyłączone; po rozbiciu ciało
  wyłączone. Sondy samolotu pomijają ciała aktorów (Etap 38), więc wrak w AxisMission5 rozbija się 0.75 s później.

## Etap 230 — mapa światła na siatkach rysowanych pokoju (R78) [kod + pomiar]

- [kod] Warunki warstwy (Cc 0x1001fdd0 / 0x1002039d…): opcja `option_lightmaps` (kamera +0x9ee), tryb materiału
  +0x3c ≠ 0, niepusta lista świateł z mapą +0x12c obiektu; siatka z flagą +0x112 wymaga +0x140 obiektu.
- [kod] AddAffectingLights (0x10021150): obiekt dostaje światła swojego pokoju (+0x30) i świata (CcRoom +0x2c → +0x30;
  wywołania 0x10020ebf / 0x10020ee8) — bez pokoi za portalami. Światło: włączone (+0x155), natężenie +0x148 > 0, kula
  obiektu (+0x148) przecina zasięg; z mapą (+0x138) → lista +0x12c, bez → +0x128 (oświetlenie wierzchołków); flaga
  +0x154 pomija obiekty statyczne (+0x19a). Kolor warstwy = kolor światła × color2 materiału (+0x50) × natężenie.
- Port (`lightmap_light.gd`, `mission_game.lightmap_meshes`): trójkąty siatek rysowanych pokoju światła (statyczne
  z pamięcią, aktorzy z `actor_room` co klatkę, z prostopadłościanem aktora), tylko powierzchnie z
  `extras.ccf_paint_mode` ≠ 0, color2 z baseColorFactor (z powrotem do gammy) w kolorze wierzchołka; rdzeń w C++
  `OaAircraft.light_polys_tris` (te same wzory co `world_light_polys`). Światło pokoju @world — wszystkie obiekty.
  Bez dostawcy (np. testy) — dawne trójkąty BSP z kolorem 1; `OA_LM_BSP=1` wymusza je do porównania.
- [kod] Przy okazji: węzły siatek mają pokój swojej instancji (ccf2gltf `extras.room`, CcfInstance.room z pliku);
  `_level_room_of` brał tylko `ccf_room` węzłów CcNull, więc siatki domu z plików misji trafiały do @world
  (AxisMission5: 126 / 126 siatek `House`, teraz wszystkie z pokojem). Dotyczy też świateł malowania (`room_lights`)
  i masek cieni statycznych — w AxisMission5 roślina w salonie ma teraz światła salonu.
- [pomiar] Ogień w kominku (AxisMission5, `OA_FIRE=1`, `work/pomiary/etap230/fire_ab.jpg`): dawniej świeciły wielokąty
  kolizji (płaszczyzna przed paleniskiem, ukośne trójkąty), teraz osłona, polana, wnętrze paleniska i ściany salonu.
  `tests/projector_test.gd` 15/15 (siatka = BSP dla tej samej podłogi, kolor materiału w kolorze wierzchołka).
- [uproszczenie] Prostopadłościan siatki zamiast kuli obiektu; widoczność LOD siatek statycznych zapamiętana przy
  przeliczeniu (zmiana położenia / zasięgu / pokoju światła); flaga +0x112 / +0x140 i +0x154 nieodwzorowane (światła
  efektów bez +0x154 — potwierdzone kodem w Etapie 231, niżej); obie strony wielokąta jak dotąd. Koszt: walkthrough AxisMission10 (200 s gry,
  headless) 36 s zamiast 31 s.

## Etap 231 — mapa światła: uproszczenia z Etapu 230 usunięte (R78) [kod + pomiar]

- [kod] Kula obiektu: środek = położenie obiektu (+0x4c), promień +0x148 = promień siatki (+0x11c) · skala (+0x7c)
  (CcObject::GetCurrentRadius 0x10021270); promień siatki = największa odległość wierzchołka od jej początku
  (CcMesh::AddVertex 0x10012d92…0x10012dc7); warunek (r + R)² > |obiekt − światło|² (0x100211b6…0x100211f7).
  Port: `OaLightMapLight._info` / `_mesh_polys` (węzły siatek mają położenie obiektu — 607 / 607 w AxisMission5
  poza początkiem układu [pomiar]) zamiast prostopadłościanu siatki.
- [kod] +0x154 światła: konstruktor CcLight zeruje (0x1000631e), kopiują je 0x100067a3 / 0x10006e8d, ustawia tylko
  wczytanie poziomu (0x10027fde) — światła efektów mają 0, więc warstwa jest też na obiektach statycznych (dawne
  przypuszczenie potwierdzone); `skip_static` odwzorowuje flagę dla świateł z poziomu (`extras.ccf_static` = +0x19a).
- [kod] +0x112 siatki = CcMesh::SetPortal (0x10012a10; SetBackdrop 0x10012a20 zeruje); siatka portalu dostaje warstwę
  tylko przy +0x140 obiektu ≠ 0 (typ portalu — lustro); w danych wszystkie portale mają typ 0 (Etap 177), więc
  siatki z `extras.portal` są pomijane.
- [kod] Strony wielokąta: AddVisiblePolygonsToRenderList odrzuca wielokąt z n·v0 > 0 (0x10020058…0x1002007f) razem
  z warstwami (skok do następnego wielokąta 0x10020ab3) — tylne ściany bez warstwy; odległość d bierze |…|
  (0x100204b4…0x100204cd). Port: warstwa siatek z `cull_back` w tej samej kolejności wierzchołków co siatka
  (trójkąty BSP bez dostawcy — obie strony [uproszczenie trybu bez dostawcy]). [kod 0x1001ff26…0x1001ff45: v0 z tablicy wierzchołków kamery
  +0x14c — test tylnej ściany względem kamery; pomija też sam wielokąt bazowy].
- Widoczność siatek statycznych (warianty, części) sprawdzana co klatkę na liście kandydatów światła; zmiana
  widoczności składa warstwę ponownie bez przeliczania wielokątów.
- Test wstępny aktorów: kula obejmująca kule siatek aktora w jego układzie (`mission_game._lm_actor_sphere`)
  [projekt własny: wydajność, warunek właściwy liczony dla każdej siatki].
- [pomiar] Zrzut ognia w kominku `work/pomiary/etap231/fire_ab.jpg` (góra Etap 230, dół 231): osłona bez dodanej
  tylnej strony (ciemniejsza), reszta bez zmian. Koszt (AxisMission10, 200 s, headless): 37 s, ścieżka BSP 31 s.
  `tests/projector_test.gd` 15/15; regresja 20/20 identyczna z Etapem 230.

## Etap 232 — kolejność warstw z kodu CcCamera::Render (R77) [kod + pomiar]

- [kod] CcCamera::Render (Cc 0x1001e284…0x1001e4c6):
  1. wielokąty bez mieszania (tryb materiału +0x4 = 0) — listy według materiału, przebieg głębi 1;
  2. RenderLayerPolys (0x1001eb20, tryb głębi 3 — test bez zapisu): najpierw lista +0x20 listy rysowania, potem
     rzutniki pokoju kamery (+0x38) i świata (0x1001ed3f…0x1001ede2);
  3. lista sortowana CcLinkSort (Sort 0x10019fa0 / PostSort 0x1001a0b0) — wielokąty z mieszaniem (+0x4 ≠ 0 albo
     wymuszone sortowanie; AddVisiblePolygonsToRenderList 0x100209c9…0x10020aae, klucz z głębi) i sprite'y;
  4. RenderLayerPolys ponownie.
- [kod] Lista +0x20: warstwy map światła dopisywane przy zbieraniu wielokątów (0x1002097c, dla wszystkich wielokątów,
  także z mieszaniem) i warstwy tekstury CcTexLayer dopisywane przy rysowaniu wielokąta (0x10016ee2…0x10016fd4: lista
  +0x18 wielokąta → obiekt warstwy 0x68 B → +0x20, na początek). CcTexLayer powstaje w PaintProjection (0x100048d9,
  0x100051e0) i wisi na wielokącie (+0x18, konstruktor 0x10019ef0) — to naklejki i ślady. RenderLayerPolys opróżnia
  listę +0x20 (0x1001ed30…0x1001ed3c), więc krok 4 rysuje tylko warstwy tekstury wielokątów z mieszaniem z kroku 3.
- Port (`OaProjector.PRI_*`, przebieg przezroczysty Godota sortuje po render_priority, potem po odległości):
  warstwy tekstury (naklejki na powierzchniach bez mieszania, ślady, zmarszczki) −3, mapy światła −2, rzutniki pokoju
  (cienie pojazdów) −1, materiały przezroczyste i sprite'y 0, naklejki na powierzchniach z mieszaniem +1. Wcześniej
  warstwy miały +1 (rysowane po przezroczystych obiektach i dymie), a przezroczyste materiały pojazdów +2
  (`_actor_alpha_after_layers` — usunięte; od Etapu 151 zapisują głębię, więc cień pod pojazdem zasłania sam pojazd).
- [projekt własny: struktura] Naklejka i ślad to osobna siatka z tymi samymi trójkątami co wielokąty modelu / pokoju
  zamiast CcTexLayerReference na wielokącie — rysowanie (wierzchołki ·0.998, alfa (1 − w)·natężenie, kolejność) jak
  w kodzie; różnica tylko w przechowywaniu.
- [pomiar] Start AlliedMission1 (`work/pomiary/etap232/am1_ab.jpg`, góra Etap 144, dół 232): cień samolotu na pasie
  bazy jak dotąd; test ustawień gracza (naklejki) 0 błędów, `tests/projector_test.gd` 15/15; regresja 4 misji
  (AM1, AM7, AxM5, AxM7) identyczna.

## Etap 237 — mapa światła tylko w pierwszym świetle efektu (OQ 62) [kod + pomiar Wine]

- [pomiar] Ogień w kominku AxisMission5 w Wine: pilot `oatest10`, samolot gracza przeniesiony zapisem pamięci (trzy
  kopie położenia `+0x194` / `+0x1a4` / `+0x278`, macierz `+0x1b0`, kwaternion bryły `+0x284` w kolejności w, x, y, z)
  nad polana nosem w dół, strzał P — zapłon. Zrzut `work/pomiary/etap237/wine_ogien.png`: polana jasne, ściany paleniska
  prawie nieoświetlone. Port z tym samym kadrem (`OA_FIRE=1 OA_FIRE_ONLY=1 OA_FIRE_CAM=…`, `OA_GAMMA_OFF=1`) miał
  ściany przepalone (lewa ściana 212/112/20 wobec 61/45/28 w grze).
- [kod] AfFX: SetLightMap (af_lightmap_1) dostaje tylko pierwsze światło efektu — FxExplosion `+0x134` (0x100028fd),
  FxABombExplosion (0x10005466), FxExplosionAnim `+0xec` (0x10006196), FxUwExplosionAnim `+0xe8` (0x10007440), FxFire
  `+0x29c` (promień 0.35R; 0x10008e55), FxMultiExplosion `+0xec` (0x10009830), FxPersistentLight (0x1000af10),
  FxRicochet (0x1000c415), ogony (`+0x120`, 0x1000d5ca / 0x1000ded2). Drugie światła (0x1000293c, 0x100061d5, 0x1000747f,
  0x10008e70 — FxFire 1.5R, 0x1000986f; ogony `+0x11c`) to zwykłe CcLight bez mapy: lista `+0x128` obiektu
  (oświetlenie wierzchołków obiektów niestatycznych), bez warstwy na wielokątach.
- Port: `effects._omni(pokój, lightmap)` / `_light(…, lightmap)` — drugie światła FxFire, FxExplosionAnim / Uw,
  FxExplosion i FxMultiExplosion bez mapy (OmniLight3D bez wpływu) [uproszczenie: oświetlenie wierzchołków obiektów
  niestatycznych światłami efektów nieprzeniesione, R53]. Po poprawce (`work/pomiary/etap237/ogien_wine_port_przed_po.jpg`:
  gra / port przed / port po): lewa ściana 67/34/16 (gra 61/45/28), polana 220/97/27 (gra 205/96/37) [pomiar].
  Ogony portu nie mają świateł — zgodnie z grą (Etap 238: światła ogonów to martwy kod).
- Regresja 4 misji identyczna.


## Etap 238 — światła ogonów ognia: martwy kod w grze [kod + pomiar Wine]

- [kod] Instancja ogona (AfFX 0x1000d497…0x1000d5ca; wariant DD 0x1000dda9/0x1000de41) tworzy dwa CcLight tylko
  wtedy, gdy typ ma ustawione bajty +0x58 (światło 1 w +0x11c: żółte, 10 / 8 j., bez mapy) i +0x59 (światło 2
  w +0x120: (1, 1, 0), 0,2 / 2 j., SetLightMap z af_lightmap_1 z typu +0x50). Aktualizacja (0x1000ce58, 0x1000d0ab)
  też sprawdza te bajty.
- [kod] Bajty +0x58/+0x59 typu zeruje tylko konstruktor bazowy 0x1000cc50; konstruktory i inicjalizacje FxFireTail
  (0x10009170 / 0x10009230) i FxDDFireTail (0x10009300) ustawiają +0x44…+0x54 i +0x5a, ale nie +0x58/+0x59.
  W całym AfFX nie ma innego zapisu bajtu na tych przesunięciach (typeCreate 0x10001000 tworzy typy tylko
  konstruktorami); w AirCraft też nie. NfType (AfEngine) nie zna tych pól.
- [pomiar] W działającej grze (Wine): obiekt typu FxFireTail (vtable 0x100107d4 → 0x21e07d4) i FxDDFireTail
  (0x100107f4 → 0x21e07f4, już zainicjowany: +0x44…+0x50 ustawione, +0x5a = 1) mają +0x58 = +0x59 = 0.
- [kod + pomiar — z dwóch punktów wyżej] Światła ogonów nigdy nie powstają — port (ogony bez świateł) jest zgodny; nic nie dodano.

## Etap 249 — adresowanie tekstur i głębia wielokątów z mieszaniem (R92) [kod + pomiar Wine]

- [kod] gtDirect3D (IDirect3DDevice7): SetTextureStageState (vtable +0x94) tylko dla stanów 1–6 (COLOROP / ARG, ALPHAOP /
  ARG), 0xb (TEXCOORDINDEX), 0x10–0x12 (filtry) — D3DTSS_ADDRESS / ADDRESSU / ADDRESSV (12–14) nie są ustawiane nigdzie,
  więc tekstury mają domyślne zawijanie (WRAP). SetRenderState (+0x50): 7, 8, 9, 0xe, 0x13, 0x14, 0x16, 0x17, 0x1a,
  0x1b, 0x2f, 0x88, 0x89 — bez testu alfy (0xf).
- [kod] Tryby głębi GtScreen (gtDirect3D 0x10003bf0, tablica 0x10003d34): 1 — test (LESSEQUAL / GREATEREQUAL według
  +0x4a) i zapis; 2 — ALWAYS i zapis; 3 — test bez zapisu; 4 — ALWAYS bez zapisu. CcCamera::Render (Cc 0x1001e284…):
  2 → 1 dla wielokątów bez mieszania i obiektów, 3 dla RenderLayerPolys, listy sortowanej (wielokąty z mieszaniem,
  sprite'y) i drugiego RenderLayerPolys. Materiały BLEND portu (sortowane, bez zapisu głębi) odpowiadają trybowi 3;
  MASK dla alfy binarnej [uproszczenie] — te same piksele poza brzegiem tekseli.
- [kod] Przycinanie warstw: lista +0x20 (warstwy tekstury i map światła) przez Cc 0x1001ee00 — 6 płaszczyzn (alfa 1 / 0,
  u 1 / 0, v 1 / 0; interpolacja 0x1001f660); rzutniki pokoju (+0x38, RenderLayerPolys 0x1001f8f0) tylko płaszczyzną
  alfy 1.
- [pomiar Wine] AlliedMission1, rzutnik cienia gracza (`AfVehicle +0x3c0`): zapis półwymiarów w kroku pojazdu
  (AfEngine 0x1001daa7 / 0x1001dab3) wyłączony w pamięci procesu, półwymiary 0.06 / 0.6 / 0.15 — na pasie bazy i na
  dywanie pokoju (wielokąt BSP) widać jeden cień odpowiedniej wielkości, bez powtórzeń wzdłuż dużych trójkątów
  (`work/pomiary/etap249/cien_*.png`). Wynik zgodny z portem (odrzucenie poza u, v ∈ [0, 1] w shaderze warstwy);
  przyczyna braku powtórzeń w ścieżce 0x1001f8f0 nieustalona, bez wpływu na obraz.

## Etap 250 — PaintProjection: argument bool i portale (R94) [kod]

- Argument bool (Cc 0x10004558…0x1000458d): przy true wielokąt z normalną płaszczyzny n·Z > 0 (Z = trzeci wiersz macierzy
  rzutnika +0x98) jest pomijany — maluje się tylko strona zwrócona do rzutnika. Wywołania: naklejki — true (AirCraft.type
  0x10008919, AfEngine 0x10079f4b, pokój malowania Dogfighter.exe 0x419e22), AfImpactMark (AfEngine 0x1003939a)
  i FxWaterSplash (AfFX 0x1000e90a) — false. Port: `skins.gd` pomija przy naklejkach trójkąty z n·Z > 0 (wcześniej
  na górze skrzydła prześwitywała odwrócona naklejka spodu); zrzuty `work/pomiary/etap250/przed_* / po_*`.
- Portale: PaintProjection zbiera wielokąty bryłą PhOBB (Cc 0x100398f0 / GetBspCollision 0x100399e0) z polami
  pokój = pokój rzutnika, +0x6c = 1 (przez portale), +0x6e = 1 (obiekty z dynamicznym BSP), +0x6f = 0 (portal
  niemalowany); TraceBspNode (0x1003a12e…0x1003a16e) dopisuje pokój za dotkniętym portalem do kolejki PhCollidedRoom.
  Port: `effects._proj_nodes` maluje kolejne pokoje za portalami w zasięgu (`OaProjector.portal_rooms`, test
  `tests/projector_test.gd`); w AxisMission3 jeden ślad przechodzi do sąsiedniego pokoju (`work/pomiary/etap250/
  proj_AxisMission3.txt`). Zostaje: obiekty z dynamicznym BSP (drzwi, meble niezamrożone) bez śladów [uproszczenie].

## Etap 259 — śmierć pojazdów (R103) **[kod + pomiar Wine]**

**Zwykły pojazd AfVehicle** — APPLYDAMAGE (AfVehicle::ProcessEvent 0x7d, 0x1001edc2…0x1001f162), tylko serwer,
`+0x460` = 0, `+0x46e` = 0:
- zdrowie już ≤ 0 (trafiony wrak): 0x84 do właściciela, wybuch typu `+0x3e0` (w wodzie `+0x3e4`) z **R = 1.4**
  (0x1001eeac), `+0x460` := 1, Kill(1), Destroy;
- inaczej obrażenia (×2 przy `+0x208`), sprawca `+0x47c`, 0x84; gdy zdrowie ≤ 0: samolot (vtable +0xe4 IsAirCraft)
  przy zdrowiu ≥ −30 (0x1007dc3c) **nie ginie** — pęd `+0x294…+0x29c` := 0 (spada pionowo); poniżej −30 i każdy inny
  pojazd — `+0x460` := 1, Kill(1), Destroy (vtable +0xdc = AfVehicle::Destroy 0x10020840: punktacja, komunikaty,
  znajdźka); potem wybuch typu `+0x3e0` / `+0x3e4` z **R = 2** (0x1001f0d3).
- Zdarzenie 0xe3 (NfEventExplosion): położenie `+0x1a4`, v = (0, −1, 0), pokój, R, `+0x35` = 1, D = 0 (bez obrażeń),
  fala `+0x3d` = 1. Typ `+0x3e0` = FxExplosionAnim (konstruktor AfVehicle 0x1001a9ef), `+0x3e4` = FxUwExplosionAnim;
  dźwięk Xplo1 ze startu efektu (SOUND.md).
- Port (mission_game `_kill` / `_vehicle_death_fx`): jednostki naziemne i okręty — Kill od razu i FxExplosionAnim R = 2
  z falą, bez obrażeń obszarowych (dawny FxMultiExplosion z D = 50 ranił sąsiadów — regresja AxM2: drugi Churchill ginie
  później); samolot — przy zestrzeleniu wybuch R = 2 i pęd := 0, poniżej −30 zniknięcie od razu. Rozbicie wraku
  (R = 1.4, Etap 116) dostało brakujący dźwięk Xplo1.
- **Etap 260 (R104 ✅) [kod]:** samolot zestrzelony przy zdrowiu ≥ −30 nie przechodzi Destroy — punktacja, komunikat 121,
  wynik pojedynku, znajdźka i zdarzenie 147 (TriggerKilled / TriggerSquadKilled) przychodzą dopiero przy rozbiciu wraku
  (0x33 → 0x1001e5e5 → Destroy) albo przy trafieniu wraku (obrażenia przy zdrowiu ≤ 0: wybuch R = 1.4, Kill, Destroy —
  także od wybuchów obszarowych). Port: `_aircraft_destroy` (z `_wreck_watch` i z `damage`), stan `wreck_pending`;
  wrak przed Destroy liczy się w TriggerSquadKilled (NfTrigger::Event 0x10034b34: aktorzy drużyny i eskadry w stercie
  czasu poza niszczonym). Pociski karabinu wraku nie trafiają — jego dynamiczne BSP jest wyłączone (EnableBsp).

**Sterowiec AuGrafZeppelin** (GroundUnit, klasa vtable 0x1000e318, ProcessEvent 0x1000b400) i **lotniskowiec
WuEnterprise** (WaterUnit, vtable 0x100075ec, ProcessEvent 0x10004110):
- 0x7d: tylko serwer, nie przy zdrowiu ≤ 0, bez podwojenia dla AI, AfAI::RegisterDamage przy `+0x208`; przy zdrowiu
  ≤ 0: sprawca `+0x47c`, zdrowie := 0, `+0x208` := 0 (AI wyłączone), sterowiec — wszystkie działa Fire(0). Bez Kill,
  bez wybuchu, bez wywołania AfVehicle::ProcessEvent.
- Zdarzenia czasu 0x76–0x78 przy zdrowiu ≤ 0 (dt = ms·0.001; krok pojazdu: 25 ms / 33 ms):

| | AuGrafZeppelin | WuEnterprise |
|---|---|---|
| koniec (Kill + Destroy) | zdrowie < −30 (0x1000e424) | < −40 (0x10007700) |
| zamiana na plan „destroyed” | < −15 (0x1000e420) | < −25 (0x100076fc) |
| ukrycie thirdperson | DisableDynamicBsp(1) + Hide(1) | Hide(1) |
| obrót wokół wiersza 0 macierzy | −dt·0.053 rad (0x1000e41c) | −dt·0.057 (0x100076f8) |
| opadanie y (`+0x1a8`) | dt·0.1 (0x1000d514) | dt·0.3 (0x100076f4) |
| próg wybuchu na węzeł | rand()%3000 ≤ 45·p | ≤ 70·p |
| węzły `expl%d` | i = 0…9 | i = 0…19 (w modelu 0…6) |
| R wybuchu | p | (rand()·2.9e−39 + 0.45)·p ≈ 0.45·p |
| typ | FxExplosionAnim | FxExplosionAnim albo FxUwExplosionAnim (odcinek węzeł → +8 j. w górę trafia wodę) |

  p = min((−0.09·zdrowie)², 1); zdarzenie 0xe3: położenie węzła, v = 0, D = 0, bez fali, `+0x35` = 1, pokój pojazdu.
  Węzeł szuka CcNamedSrtNode::GetByName(nazwa, false) — porównanie prefiksu strncmp (Cc 0x100014d0), przeszukanie w
  głąb (0x1000fa80): „expl0” znajduje `expl0_1` w planie thirdperson albo `expl0_2` w planie destroyed; brak węzła
  kończy pętlę. Na końcu każdego zdarzenia zdrowie −= dt, potem AfVehicle::ProcessEvent (fizyka). Wiersze macierzy
  CcSrtNode to osie aktora (ccf2gltf `to_column_matrix`); obrót −θ wokół osi X gry = +θ wokół `basis.x` w Godocie
  (odbicie Z odwraca zwrot). Stała 0x100076e8 = 0x00200000 (liczba zdenormalizowana) — składnik losowy R praktycznie 0.
- Zdrowie typu `+0x48`: sterowiec i lotniskowiec 500 (0x1000ac67, 0x10003ca7), IaSteamEngine 160 (0x100055dc), reszta
  100 (konstruktor GroundUnitType 0x10001585) — port dawał wszystkim 100.
- **Pomiar w Wine** (profil oatest10, AlliedMission10 / AxisMission10; zapis zdrowia 0 i `+0x208` = 0 w pamięci,
  zapis 100 ms `lot_autopilot` — `work/pomiary/etap259/e259_zep_*.csv`, `e259_ent_*.csv`): zdrowie typu 500 (oba);
  zdrowie −1/s; do progu zamiany pojazd stoi; sterowiec od −15.04: y −0.1/s (2.00 → 0.50), obrót do 0.80 rad, wiersz 0
  stały; lotniskowiec od −25.15: y −0.3/s (−0.42 → −4.93), 0.86 rad; koniec przy −30.01 / −40.06, `+0x460` = 1.
  Wiersz 1 macierzy na końcu zgodny ze wzorem Rodriguesa z −θ (sterowiec (−0.592, 0.6998, 0.3997)). Port: lotniskowiec
  kończy w y = −4.9269 (gra −4.92692) z wierszem 1 (−0.7223, 0.6556, 0.2202) = gra po odbiciu Z; sterowiec 15 s
  zamiany i 0.795 rad. Wybuchów nie widać w zrzucie (pojazdy poza kadrem) — ich parametry z kodu.
- Port: `mission_game._dying_start` / `_update_dying` / `_dying_tick`; plan destroyed z GLB `<typ>_destroyed.glb`
  (ccf2gltf 0.7.4 `--root destroyed`), ukryty do zamiany.

## Etap 271 — cień pojazdu: pokój i orientacja tekstury (R110) [kod + rachunek]
- Pokój rzutnika: AfVehicle::ProcessEvent po trafieniu PhLine ustawia `+0x71` = 1 i SetRoom(GetRoom(węzeł pojazdu))
  (0x1001d315…0x1001d32e) w każdym kroku — jak port (dawne oznaczenie „pokój rzutu = pokój pojazdu” było uproszczeniem
  tylko z nazwy).
- Orientacja: osie X0, Y0, Z0 z CcAxisRot::FromDirection(D) (0x1001d35e, RotateByAxisRot 0x1001d410); oś Z pojazdu
  (wiersz 2 macierzy `+0x168`) w układzie rzutnika (mnożenie przez macierz odwrotną — 0x10016d90); θ = atan2(f·X0, f·Y0) + π
  (fpatan 0x1001d62d, ST1 = f·X0); osie obrócone wokół D̂ o −θ (v∥ + v⊥·cosθ − (D̂ × v)·sinθ) i z powrotem FromMatrixRot
  (0x1001d959). Przy X0 × Y0 = D (OaProjector.axes_from_direction) daje to Y = −f⊥/|f⊥| — wzór portu z Etapu 144 (dotąd
  [pomiar]) jest równoważny kodowi.

## Etap 272 — kolor warstwy mapy światła (R113) i portale rzutnika (R114) [kod]
- gtDirect3D w trybie mieszania 1 (0x100040d6…0x10004118 i 0x10004120…0x10004157) składa kolor wierzchołka jako
  `(ftol(a·255·r) | 0xffffff00) << 16 | ftol(a·255·g) << 8 | ftol(a·255·b)` (_ftol — obcięcie): kanał R powyżej 255 się
  zawija, nadmiar G i B przechodzi do sąsiedniego kanału, alfa zawsze 0xff. Port (lightmap_light.gd): ten sam rachunek
  w shaderze wierzchołków na liczbach całkowitych (wcześniej obcięcie do [0, 1] na fragment). Na ogniu w kominku AxM5
  obraz bez zmian (wartości ≤ 1) — `work/pomiary/etap272/kom3.jpg`.
- Portale rzutnika (OaProjector.portal_rooms): poza testem płaszczyzn bryły — normalna trójkąta i 9 iloczynów krawędzi
  z osiami bryły (pełny test rozdzielający, jak PhOBB::GetCollision); stan drzwi przy portalu nadal pominięty.

## Etap 277 — światła efektów na obiektach [kod]
CcObject::AddAffectingLights (Cc 0x10021150): światło dołączone do obiektu, gdy (`+0x154` = 0 albo obiekt niestatyczny)
i włączone (`+0x155`) i natężenie `+0x148` > 0 i (zasięg `+0x150` = FLT_MAX albo |środek − światło| < promień obiektu
`+0x148` + zasięg); bez mapy (`+0x138` = 0) → `+0x128` (oświetlenie wierzchołków), z mapą → `+0x12c` (warstwa).
CcLight::ResetMembers (0x10006250): wewn. 0, zasięg FLT_MAX, `+0x154` = 0, `+0x155` = 1. Drugie światła FxFire,
FxExplosion, FxExplosionAnim / FxUwExplosionAnim i FxMultiExplosion oświetlają więc samoloty, pojazdy i obiekty
niestatyczne w swoim pokoju. Port: `effects.vertex_lights` / `vertex_lights_for`, `mission_game._update_fx_vertex_lights`
(co klatkę; promień obiektu z prostopadłościanu siatek).
