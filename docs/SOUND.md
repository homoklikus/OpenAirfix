# Dźwięk i muzyka (Etap 56)

Opis systemu dźwięku Airfix Dogfighter odczytany z `AfEngine.dll`, `Dogfighter.exe` i bibliotek typów
`Game/Types/*.type`, oraz jego odtworzenie w OpenAirfix (`godot/scripts/sound.gd`, klasa `OaSound`).
Oznaczenia: **[kod]** — odczytane z kodu, **[wniosek]** — wywnioskowane (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]** — świadomie inaczej.

## Próbki

- 104 pliki WAV w `Resource.up` (`Sound\…`), PCM 16 bit mono 22050 Hz (jeden 11025, jeden 44100).
  OpenAirfix czyta je w locie z archiwum (`OaUi.read`) i tworzy `AudioStreamWAV`; nic nie jest kopiowane.
- `NfSampleBank::AddSample` szuka pliku kolejno w ścieżkach dodanych przez `AddSearchPath` **[kod]**. Typy
  pojazdów dodają najpierw `Sound\Ingame\Models\<typ>`, potem `Sound\Ingame\Models\Ac|Gu|Wu`, więc AcKomet,
  AcMe262 i GuFireTender mają własne odgłosy silnika.

## Model głośności **[kod]**

| Funkcja | Adres | Działanie |
|---|---|---|
| `NfSoundDevice::CalcVolume` | 0x100509b0 | mB = 1000·ln(v), obcięte do −10000…0 (−10000 = cisza) |
| `NfSound::Update` (tryb programowy) | 0x10051b30 | d ≤ rmin → mB(v); rmin < d ≤ rmax → liniowo w mB do −10000; d > rmax → cisza; panorama z log(1 − x²); częstotliwość = pitch·częstotliwość próbki, poniżej 100 Hz → pauza |
| `NfSound::SetVolume` | 0x10051f60 | obcięcie do 0…1 |
| `AfActorSound::Update` | 0x10025b70 | głośność = param0 · narastanie t/d1 (po starcie) albo wygaszanie 1 − t/d2 (po StopSound) · głośność próbki; wysokość = param1 · pitch próbki |
| `NfActor::PlaySound` | 0x10026cb0 | każde wywołanie tworzy nowy egzemplarz dźwięku aktora |
| `AfActorSound::Stop` | 0x10025d20 | t = 0, wygaszanie przez d2; d2 = 0 → koniec od razu |
| `AfActorSample::SetSoundParam` | 0x10025a90 | 0 = głośność, 1 = wysokość (dla istniejących egzemplarzy) |

OpenAirfix liczy głośność w ten sam sposób co klatkę. Słuchacz = kamera.

**Panorama (Etap 58)** — `NfSound::Update` 0x10051cd5…0x10051d84 **[kod]**: x = (kierunek do źródła)·(oś prawa
słuchacza); pan = −1000·log2(1 − x²) mB, najwyżej 10000, znak x; przy odległości ≤ 0.1 pan = 0. DirectSound
`SetPan` wycisza kanał przeciwny: amplituda = 10^(−pan/2000) = (1 − x²)^(½·log2 10). Prototyp gra głos 3D jako
`AudioStreamPlayer` na własnej szynie z `AudioEffectPanner` (pula 32 szyn `SfxPan*` → `SFX`), pan Godota
= ±(1 − amplituda) (paner liczy l = 1 − pan, r = 1 + pan), więc krzywa jest odtworzona dokładnie. Przy wyczerpaniu
puli głos gra na środku. Nagranie AxisMission10: stosunek kanałów R/L do 3.06 przy źródłach z boku.

## Próbki aktorów (`AfActorSample`, ctor 0x100258b0) **[kod]**

Argumenty: nazwa, id (ACTORSAMPLE), rmin, rmax, pętla, głośność, d1, d2, (flaga), pitch.

| Id | Próbka | rmin–rmax | Pętla | Gł. | d1 / d2 | Źródło |
|---|---|---|---|---|---|---|
| 26 | engineon | 4–30 | tak | 0.5 | 0.5 / 0.5 | AirCraft.type 0x10001af8 |
| 27 | engineidle | 4–30 | tak | 0.5 | 0.5 / 0.5 | 0x10001b34 |
| 28 | engineturn | 4–30 | tak | 0.5 | — | 0x10001b6a |
| 29 | enginestart | 4–30 | nie | 0.5 | 0 / 0.8 | 0x10001a86 |
| 30 | enginestop | 4–30 | nie | 0.5 | — | 0x10001abc |
| 32 | enginedive | 4–30 | tak | 0.5 | — | 0x10001ba0 |
| 26 | engineon (Gu) | 1–15 | tak | 0.5 | 1 / 1 | GroundUnit.type 0x100016bd |
| 26 | engineon (Wu) | 0.5–15 | tak | 1 | — | WaterUnit.type 0x10002d38 |
| 1 | lightswitch | 15–25 | nie | 1 | — | AfEngine 0x1001312c |
| 3 | breakglass | 5–40 | nie | 1 | — | 0x10014b34 |
| 4, 5, 6 | door, dooropen, doorclose | 15–25 | nie | 1 | — | 0x1000f570… |
| 7, 8 | curtaindown, curtainup | 15–25 | nie | 1 | — | 0x1000b8c0… |
| 9 | hatchopen | 15–25 | nie | 1 | — | 0x10011980 |
| 10–13 | elevatoralarm (pętla), elevatorfall, elevatorsmash, elevatoron | 25–35 | | 1 | — | 0x1000e530… |
| 14 | metalsqueek | 15–30 | nie | 1 | — | 0x10013e00 |
| 15 | treethud | 20–30 | nie | 1 | — | 0x100127d0 |
| 16, 17 | waterin, waterout | 7–30 | tak | 0.7 | 2 / 4, 2 / 2 | 0x10008e96… |
| 18 | knobturn | 7–30 | nie | 1 | — | 0x10008f0e |
| 19–21 | lawnmoverstart, lawnmoveron (pętla), lawnmoverstop | 15–40 | | 1 | | Interactive.type 0x10002a37… |
| 22–25 | glass, stone, pottery, porcelain | 15–25 | nie | 1 | — | AfEngine 0x1000c94d… (`IaBreakable`) |

### Silnik samolotu (AirCraft.type 0x10003626…0x10003997, co 4 kroki fizyki) **[kod]**

Etap 58: aktualizacje dźwięku pojazdów z częstością oryginału — samolot co 48 ms (4 × 12 ms), pojazd naziemny co
25 ms, jednostka pływająca co 33 ms (krok fizyki; `mission_game.gd` `SOUND_PERIOD`).

- Zgaszenie (obroty < 0.001 przy pracy albo rozruchu): stop 29, 28, 26, 27, potem 30 `enginestop`.
- Ruszenie obrotów: 29 `enginestart`. Po 4 s rozruchu: stop 29, potem 27, 26, 28.
- Wrak (zdrowie ≤ 0): 32 `enginedive`, wysokość 1, głośność clamp(−0.15·vy − 0.2, 0, 1); inaczej stop 32.
- s = |v|·(0.2·rpm + 0.3) + rpm:
  - `engineon`: wysokość 0.2·s + 1, głośność min(s, 1);
  - `engineturn`: wysokość jak `engineon`, głośność |+0x558|·min(s, 1), gdzie +0x558 to wygładzony przechył;
  - `engineidle`: wysokość 0.5·s + 1, głośność max(1 − s, 0).

### Pojazdy naziemne i pływające **[kod]**

- GroundUnit.type 0x10001a5f…: s = (0.5·|v| + 0.6)·|przepustnica +0x444|. Przy s ≥ 0.001 `engineon` startuje raz,
  przy s < 0.001 stop. Głośność clamp(0.8·s, 0, 1), wysokość = głośność + 0.7.
- WaterUnit.type 0x1000404b…: dźwięk gra stale, wysokość clamp(0.8·s, 0, 1) + 0.7.
- Przepustnica +0x444 pochodzi z kontrolek AI (AIControls::SetValue → `GroundBody.throttle`, Etap 59); port od
  Etapu 96 bierze ją wprost (wcześniej 1.0 przy jeździe trasą) **[kod]**.

### Drzwi, przełącznik, tłuczki **[kod]**

- IaDoor:
  - otwieranie — 5 `dooropen` i 4 `door` (0x10010b7d…);
  - zamykanie — 4 `door`;
  - koniec ruchu — stop 4, a po zamknięciu 6 `doorclose` (0x100104f4).

  Ruch drzwi (Etap 58) **[kod]**: krok stały 10 ms (konstruktor IaDoor 0x1000f63d), kąt +0x414 ± 0.005 rad na krok
  (0.5 rad/s, +0x400 z 0x1000f6b0) do kąta otwarcia z danych instancji `INS3iadoor` (+0x80 od klasy, stopnie,
  ze znakiem — 0x1000fd25…0x1000fd53); czas ruchu = kąt / 0.5 rad/s (np. 136° → 4.75 s), koniec ruchu →
  stop 4 i 6 `doorclose`.
- IaBreakable: materiał to napis w danych instancji CCF (`INS3IaBreakable`, +0x80 od nazwy klasy). Wartości
  `glass`, `stone`, `pottery`, `porcelain` dają próbki 22–25 (0x1000cde2…). Przy rozbiciu gra próbka materiału.

## Broń i efekty

### Strzały i pociski (Projectiles.type; CreateSound → SetPosition → SetRadius → SetVolume → Play) **[kod]**

| Broń | Próbka | rmin–rmax | Gł. | Pętla | Adres |
|---|---|---|---|---|---|
| karabin | `machinegun%d` / `machinegunground` | 4–14 | 0.8 | nie | 0x100033db |
| działko | `cannon%d` / `cannonground` | 17–28 | 0.8 | nie | 0x10002640 |
| lot pocisku działka | `cannontravel` | 3–10 | 0.5 | tak | 0x100026ab |
| rakieta | `rocket%d` | 6–20 | 0.7 | nie | 0x1000204d |
| lot rakiety | `rockettravel` | 3–10 | 0.5 | tak | 0x100020be |
| bomba | `bombdetach` | 3–10 | 0.8 | nie | 0x10003884 |
| spadanie bomby | `bombfall` | 0.2–1.5 | 0.6 | tak | 0x100038f3 |
| mina | `bombdetach`, `minetrigger` | 3–10, 6–10 | 0.8 | nie | 0x10006920, 0x10006987 |
| cewka Tesli | `TeslaDischarge` („eject”), `teslafire` („engine”) | 3–10, 2–8 | 1 | nie, tak | 0x10004f3f, 0x10004fa9 |
| działo cząsteczkowe | `particledischarge` („eject”), `particlefire` („engine”), `particlehit` („impact”) | 3–10, 10–15, 3–10 | 1 | nie, tak, tak | 0x10006615, 0x10006685, 0x10005f35 |

- `%d` = poziom techniki + 1 **[kod, Etap 96]**: konstruktor dźwięku amunicji 0x10003200 (karabin) zapisuje +0x20 =
  poziom + 1 dla poziomu 0…4 (inaczej 1), +0x1c = flaga amunicji naziemnej; tworzenie typów 0x10001000:
  `WpMGunAmmoTech%d` (poziom i, naziemna 0) i `WpGroundMGunAmmo` (poziom 0, naziemna 1). Napis: naziemna →
  `machinegunground`, inaczej `machinegun%d` (0x100032a9…); działko tak samo (0x10002278…).
- Próbki broni wyładowczych **[kod, Etap 96]**: konstruktory typów TeslaCoilAmmoFx (0x10003b4d…) i ParticleAmmoFx
  (0x1000527d…) wczytują +0xc = TeslaFire / ParticleFire, +0x8 = TeslaDischarge / ParticleDischarge, +0x1c =
  ParticleHit; komunikaty błędów nazywają je „engine”, „eject”, „impact”. Wywołania: +0x8 raz (Play(0)), +0xc
  i +0x1c w pętli (Play(1)). Do Etapu 95 port miał zamienione role i promienie (np. teslafire jako strzał 3–10).
  Pętle trwają przez czas włączonej wiązki — szczegóły w „Etap 265” (do Etapu 264 port: pętla do 0.25 s po
  ostatnim wyładowaniu, „eject” przy każdym wyładowaniu).
- Jednostki naziemne **[kod, Etap 96]**: dźwięk z typu amunicji, nie z obrażeń — czołg `WpGroundCannonAmmo` →
  `cannonground`, działko przeciwlotnicze `WpGroundMGunAmmo` → `machinegunground`, stanowisko działa
  `WpCannonAmmoTech3` → `cannon4` (port do Etapu 95 dawał mu `cannonground` z reguły „obrażenia ≥ 9”).

### Wybuchy (AfFX.type) **[kod]**

R to promień efektu (+0xac).

- `FxExplosion`, `FxExplosionAnim`, `FxUwExplosionAnim` (0x100035ff, 0x10006c0c, 0x10007c25): `Xplo1`,
  rmin = 2R, rmax = 32R, głośność 1, wysokość 1.1 − 0.15R.
- `FxABombExplosion` (0x10005367): `Abomb`, wysokość 1.2 − 0.2R.
- `FxMultiExplosion` (0x1000a6c8; Etap 259: w porcie tylko CreateFX — śmierć pojazdu to FxExplosionAnim R = 2):
  `Xplo1`, rmin–rmax 20–200, wysokość 0.6 + rand(0…1).
- Etap 259: wybuch rozbicia wraku samolotu (FxExplosionAnim / FxUwExplosionAnim R = 1.4) grał w porcie bez dźwięku —
  dodane Xplo1 (2R…32R) jak przy każdym starcie tych efektów.
- `FxRicochet` (Etap 58) **[kod]**: tworzy go tylko pocisk karabinu trafiający świat (`docs/WEAPONS.md`), promień
  R = 1 (zdarzenie 0xa0). Start (0x1000bfe0): materiał 15 → `ImpactWater` (`ImpactWater2` tylko przy rand() = 32767),
  inny → `Rico1…Rico4` z równym prawdopodobieństwem (indeks 0x18 − trunc(−4·rand/32767); `Rico5` nieosiągalny).
  Dźwięk tylko gdy rand() > 0x4000 (≈ 50 %), rmin = R, rmax = 10·R, głośność 1, wysokość 0.8 + 0.5·rand
  (0x1000c48d…0x1000c52b). Trafienie aktora i odbicia działka nie dają rykoszetu.

### Znajdźki i komunikaty

- AfPickup gra `Play2DSound(1, 1)` (AfEngine 0x100187e2) **[kod]**. Próbka typu to `Ammo` dla PuAmmo
  (Pickups.type 0x100018c5), a dla pozostałych domyślna `Blipp` (AfEngine 0x10017685).
- Zmiana całkowitego poziomu techniki gra `Techlevel1` (2D, AfVehicle 0x1001f595) **[kod]**.
- Komunikat misji **nie** gra dźwięku **[kod, Etap 96]**: NfMission::AddMessage (0x1002d200) tworzy tylko wpis
  NfMessage, a nazw `Message_short` / `Message_multi` nie ma w żadnym pliku kodu (Dogfighter.exe, AfEngine.dll,
  Cc.dll, typy Game\Types) ani w funkcjach AFS — pliki z archiwum są nieużywane. Port do Etapu 95 grał
  `Message_short` — usunięte.

## Frontend **[kod]**

- Dogfighter.exe 0x4052f0 ładuje z `Sound\Frontend` kolejno: 0 `over`, 1 `selecting`, 2 `button_down`,
  3 `selecting`, 4 `hidden`. Funkcja 0x405430 gra próbkę o danym indeksie (Play, bez pętli).
- Etap 96 **[kod]**: 0x405430 wołają tylko obsługa ekranu wyboru misji 0x4016f0 (12 wywołań), przełączenie
  Allied/Axis 0x402130 i okno 0x404c10 (`hidden`). Menu główne (0x409560) i okna AfEngine nie grają nic; ruch myszy
  (zdarzenia 7/8 → 0x4019d5) też nie. Wybór misji: wciśnięcie na znaczniku innej misji (zdarzenie 5, 0x401a59) —
  `over`; przycisk 1 „dalej” (0x401bcb → 0x401c02) — `selecting`; zmiana strony (0x4021ce) — `button_down`.
- Etap 257 **[kod]** — pełny podział 0x4016f0 (tryb `+0xd8`: 0 wybór misji, 1 odprawa):
  - wybór misji: znacznik (0x401a59), strzałki (0x4017de / 0x401842), odnośniki ≥ 6 (0x401b9b) — `over`;
    przycisk 1 / Enter (0x401c02 / 0x4018bd) — `selecting`; przycisk 2 (0x402130) — `button_down`; przycisk 0
    / Esc (0x401768, wyjście) — bez dźwięku (Etap 96 przypisywał mu `over` przez skok 0x401768 → 0x4017de, którego
    nie ma: 0x401768 kończy się `ret`);
  - odprawa: przycisk 0 / Esc (wstecz, 0x401dd7 / 0x40173f) — `selecting`; przycisk 3 (0x401ccf, okno 0x404b50) —
    `selecting`; przycisk 1 / Enter (start) — bez dźwięku; odnośniki ≥ 6 — `over`.
- Port (`frontend.gd`, `_missel_sound`) — jak wyżej (do Etapu 256: wyjście i wstecz `over`, start `selecting`).
  Usunięte wcześniej: `over` przy najechaniu, dźwięk każdego kliknięcia i Enter w menu głównym i oknach.

## Muzyka (CD Audio) **[kod wywołań]**

- Oryginał gra ścieżki z płyty (`mciSendCommand`, `NfMain::CdPlay` 0x100483f0). `CdNotify` (0x10048570) po końcu
  ścieżki gra ją od nowa. Dogfighter.exe wydaje polecenia konsoli:

| Polecenie | Miejsce | Ekran |
|---|---|---|
| `cd_play 2` | 0x4095ca (funkcja 0x409560) | menu główne [kod: ta funkcja rysuje „(v%s)” i wykonuje „set ingame false” po powrocie z gry] |
| `cd_play 4` | 0x4020bb | wybór misji; ścieżka gra dalej w misji |
| `cd_play 5` | 0x405b7c | okno wygranej (tekst 529) |
| `cd_play 6` | 0x405d18 | okno przegranej (tekst 530) |
| `cd_play 3` | 0x4159fe, 0x418d62, 0x424583 | edytor domu i inne ekrany |

- Instalacja nie zawiera ścieżek CD. OpenAirfix szuka zgranych plików `trackNN.ogg|mp3|wav` (także `TrackNN`,
  `NN`) w katalogach:
  - `$OA_MUSIC`;
  - `user://music`;
  - `<projekt>/work/music`;
  - `<gra>/Music`.

  Pliki pozostają lokalne. Bez nich muzyki nie ma, a log mówi „brak pliku”.

## Ustawienia

- Szyny `SFX` i `Music`. Głośność w krokach 25% w opcjach menu, zapisywana w `user://openairfix.cfg`, sekcja
  `[dzwiek]` (`efekty`, `muzyka`). Oryginał nie ma własnej regulacji (mikser Windows).
- `OA_SOUND_LOG=1` wypisuje każde odtworzenie (`DŹWIĘK: …`).

## Testy

- `tests/sound_test.gd` (`godot --headless --path godot -s res://tests/sound_test.gd`) sprawdza:
  - odczyt WAV i pętlę;
  - ścieżki wyszukiwania (AcKomet, GuFireTender);
  - CalcVolume i tłumienie odległością (11/11).
- Nagranie Movie Maker (`--write-movie`, xvfb) w AxisMission1 z autopilotem `land`: rozruch, praca silnika ze
  zmienną wysokością i sygnały komunikatów. Pliki `work/pomiary/etap56/dzwiek_start.mp4`, widmo `spec.png`.
- Muzyka: plik testowy `track04.ogg` (sinus 330 Hz) słychać w nagraniu misji (Goertzel 330 Hz).
  - panoramę Etapu 58: środek na wprost, x = 0.5 → kanał przeciwny 0.620, symetria, wyciszenie z boku, środek przy d ≤ 0.1 (16/16 OK).

## Otwarte

1. Krzywa panoramy i efekt Dopplera (`SetSpeed`) oryginału.
2. ~~Rozmiary rykoszetów i wybór `Rico1…5`~~ — z kodu (wyżej; FxRicochet — EFFECTS.md, Etap 60). Dźwięki uderzeń
   materiałów (`LoadMaterialSamples`, `Sound\Ingame\Impact`) — nieodczytane.
3. ~~Przepustnica pojazdów naziemnych (+0x444) w AI~~ — Etap 96 (z kontrolek AI). ~~Windy, zasłony~~ — obiekty
   interaktywne są w porcie (INTERACTIVES.md, `interactives.gd`) z próbkami z tabeli; woda i kosiarka — bez zmian.
4. Muzyka zależy od zgranych ścieżek CD gracza.

## Etap 265 — R98: pętle broni wyładowczych, dźwięk `hidden` [kod]

- **Broń** (Projectiles.type): Refresh cewki Tesli 0x100117e0 i działa cząsteczkowego 0x1000ef40 — przy zmianie `+0x94`
  zdarzenie 0xdf SETBEAM; gdy wiązka włączona (`+0x94`) i `+0x98` ≠ 0 — co klatkę Start efektu (`+0x120`), inaczej Stop.
- **Start** (Tesla 0x10004ee0, działo 0x100065b0): przy pierwszym wywołaniu (flaga `+0x1ac` / `+0x200`) „eject” — Play(0)
  TeslaDischarge 3…10 / ParticleDischarge, i pętla „engine” — Play(1) TeslaFire 2…8 / ParticleFire 10…15; kolejne wywołania
  nic nie grają. **Stop** (0x10004fe0 / 0x100066c0): Stop pętli, flagi := 0; także przy wyłączeniu broni (0x10010fc5)
  i w destruktorze (0x10010f8f).
- **„impact”** (działo, aktualizacja efektu 0x10005960 co klatkę): trafiony aktor (vtable+0x94 ≠ 0) → pętla ParticleHit
  3…10 w jego położeniu (SetPosition co klatkę), bez trafienia — Stop (0x10005f7b…).
- **Port:** `weapons._beam_sound` co klatkę `_beam_step` (wiązka = trzymany spust broni wyładowczej), Stop w pierwszej
  klatce fizyki bez wywołania (`_beam_loops_step`, licznik `_pf`). Test `weapons_test` 16b: jedno „eject” i jedna pętla
  przez 1.5 s wiązki, Stop w następnej klatce, nowe „eject” przy ponownym włączeniu.
- **`hidden`** (Sound\Frontend, indeks 4): gra tylko AfCheatCallback ekranu wyboru misji (0x404c10) przy przyjęciu kodu
  „prometheus” albo „icarus” (GUI w PROTOTYPE / frontend.gd `cheat_input`). Kody silnika „hacker” / „gogates” grają próbkę
  1 banku NfMain (`+0x6b0`, 0x100487a1…) — R105.

- **Etap 266:** kody silnika „hacker” / „gogates” (NfMain::CheatCode 0x10048750) grają próbkę banku NfMain `+0x6b0` —
  `hidden` z **Sound\Ingame** (0x10045282…0x100452a1), nie z Sound\Frontend. Port: `display.gd` (autoload).
