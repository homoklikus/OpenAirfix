# Pliki wykonywalne gry — analiza

Zgoda użytkownika (2026-11-21): analiza DLL/EXE dozwolona, **powoli i metodycznie**. Zasady:
tylko odczyt oryginałów, warstwami (inwentaryzacja → napisy i tablice → celowane funkcje), bez hurtowej
dekompilacji, każdy wniosek sprawdzany na danych albo w działającej grze. Narzędzia: `rea` (Ghidra 12.1.4),
własne skrypty w `tools/research/` (Python + Capstone — tylko badawcze, nie są zależnością budowania).

## Inwentaryzacja

| Plik | Data kompilacji | Rozmiar | Eksporty | Rola |
|---|---|---|---|---|
| `Dogfighter.exe` | 2001-02-27 | 290 KB | 0 | program startowy i menu (frontend: logowanie pilota, kampania, multiplayer, odprawy, ekran wyniku misji); wersja z łatki **bez SafeDisc** (zwykłe sekcje `.text/.rdata/.data/.rsrc`) |
| `Dogfighter.icd` | 2000-08-29 | 282 KB | — | stara, zaszyfrowana SafeDisc wersja programu — **nie analizujemy** |
| `AfEngine.dll` | 2001-02-27 | 696 KB | 2089 (nazwy C++ MSVC) | **logika gry**: 188 klas |
| `Cc.dll` | 2000-08-10 | 380 KB | 1220 | silnik UDS „CC”: 135 klas — scena, renderowanie, **fizyka** |
| `UdsPack.dll` | 2000-08-08 | 24 KB | 44 | archiwa `.up` |
| `gtDirect3D.dll`, `gt3DFX.dll` | 2000-08 | 36 KB | 3 | sterowniki grafiki (D3D, Glide) |

Listy eksportów i klas: `work/binaries/*.exports.txt`, `*.classes.txt` (lokalnie).

### Wtyczki: `Game/Types/*.type` i `Game/Modes/*.mode`

Najważniejsze odkrycie kroku 1: **logika konkretnych obiektów nie siedzi w AfEngine.dll, tylko we wtyczkach** —
zwykłych DLL z inną końcówką (kompilacja 2001-02-27, bez zabezpieczeń). `NfDatabase::AddTypes` (0x10027100)
przegląda `%typepath%\*.type` (domyślnie `game\types`), ładuje każdy plik `LoadLibrary`, sprawdza eksport
`nfVersion == 0x6d` (109) i woła `typeCreate(NfDatabase*, HMODULE, ścieżka)`, który rejestruje typy w bazie
(lista jednokierunkowa, wyszukiwanie po nazwie `_stricmp` w `NfDatabase::GetType`).

| Wtyczka | Rozmiar | Eksporty | Zawartość |
|---|---|---|---|
| `AirCraft.type` | 76 KB | `nfVersion`, `typeCreate` | 17 typów samolotów (`AcSpitfire`…`AuB17`) + ich pojazd (model lotu, dźwięki silnika, smugi, naklejki) |
| `GroundUnit.type` | 80 KB | j.w. | jednostki naziemne |
| `WaterUnit.type` | 48 KB | j.w. | jednostki pływające |
| `Projectiles.type` | 108 KB | j.w. | pociski i broń (`WpMgun`, `WpCannon`, `WpRocket`, `WpBomb`, …) |
| `Pickups.type` | 40 KB | j.w. | znajdźki |
| `Interactive.type` | 40 KB | j.w. | obiekty interaktywne |
| `AfFX.type` | 88 KB | j.w. | efekty (`FxDDFireTail`, `FxDDSmokeTail`, `FxBubbleTail`, …) |
| `Singleplayer.mode` | 20 KB | `nfVersion`, `missionCreate`, `missionName`, `bMultiplayer` | tryb kampanii |
| `Dogfight.mode` | 36 KB | j.w. + `setupServer`, `showInfo` | tryb sieciowy |

Typy wbudowane w samo AfEngine (konstruktor `NfDatabase`): `IaDoor`, `IaBlind`, `IaWindow`, `IaFlammable`,
`IaLightSwitch`, `IaBreakable`, `IaBathtub`, `IaHatch`, `IaElevator`, `IaMailbox`, `IaIroningboard` oraz dwie
bazy `GuAllyBase`/`GuAxisBase` (klasa pochodna `AfVehicleType`, drużyna 1/3, oddział 1990/1991 — te same
liczby co stałe `SQUAD_ALLYBASE`/`SQUAD_AXISBASE` w AFS).

### AfEngine.dll — warstwy (prefiksy klas)

- `Nf*` (84) — rdzeń: `NfActor`, `NfEvent*` (zdarzenia: obrażenia, eksplozje, siły, impulsy, pociski), `NfTrigger`,
  `NfMission`, `NfConsole`/`NfConsoleVariable` (polecenia `set`/`sets` jak w `user.ini`), `NfParticle*`, `NfSound*`, `NfServer`.
- `Af*` (47) — gra: `AfVehicle` (71 metod: paliwo, przepustnica, broń, kamera, `IsAirCraft`/`IsGroundUnit`/`IsWaterUnit`),
  `AfVehicleType` (`Load`, `GetVehicleStat`), `AfWeapon`/`AfWeaponType`/`AfCannon`/`AfAmmo`, `AfPickup`, `AfInteractive`,
  `AfAI*` (zadania, router, punkty patrolowe), `AfFunctionCall` (funkcje skryptów), `AfCheat`.
- `Gad*`/`Gui*` — interfejs; `Net`/`Ipx`/`Udp` — sieć; `Video*` — filmy.

### Cc.dll — fizyka

`CcRigidBody` (siły, momenty, impulsy, całkowanie `Derive`/`PostODE`, bryły masowe) oraz kolizje `Ph*`:
`PhOBB`, `PhSphere`, `PhMesh`, `PhWorld`, testy z BSP i portalami pokoi (`GetBspCollision`, `GetPortalBspCollision`).

## Wyniki

1. **Funkcje skryptów AFS** — pełna tabela 74 funkcji z typami → `docs/AFS.md`.
2. **Lekser AFS** — słowa kluczowe, operatory i stałe (`TEAM_*`, `SQUAD_*`, `PI`) → `docs/AFS.md`.
3. **Parametry samolotów nie są w danych**: `.object` ma tylko model i tekstury, `.ccf` — punkty uzbrojenia
   (`mgun_*`, `cannon_*`, `rocket_*`, `bomb_*`, `*_muzzle`, `vapor_*`). Są wpisane na stałe w kodzie
   `AirCraft.type` (wynik 4).
8. **Maszyna wirtualna AFS (krok 5)** — 70 kodów operacji, wątki z `wait`, akcje sprawdzane co 0,25 s, `sync` co 0,5 s,
   `solitare` pomija zajęty blok → `docs/AFS.md`.
7. **Funkcje AFS (krok 4)** — wszystkie 74 w `NfMission::Call` (0x1002ec80); większość wysyła zdarzenie do aktora;
   6 funkcji jest pustych (m.in. `GetTeam`/`GetSquad`, `TurnOn/OffLight`) → `docs/AFS.md`.
6. **Broń (krok 3)** — 9 broni i 19 typów amunicji z `Projectiles.type`; obrażenia = `+0x48` typu amunicji,
   parametry strzału per poziom techniki, namierzanie ze stałym krokiem 1/24 s → `docs/WEAPONS.md`.
5. **Model lotu (krok 2)** — `AfVehicle::ProcessEvent` → `EulerODE(dt)` → `Physics(dt)` (`vtable+0xb4`);
   opis sił, momentów i tłumienia → `docs/FLIGHT_MODEL.md`. Pola `+0xe8/+0xec` typu to parametry naklejek, nie fizyka.
4. **Parametry samolotów (krok 1 — zamknięty)** → szczegóły niżej, tabela: `work/research/aircraft_types.md`
   (lokalnie; generuje `tools/research/aircraft_types.py`).

### Krok 1: `AfVehicleType` i parametry samolotów

Łańcuch wywołań:

- `AfVehicleType::AfVehicleType` (AfEngine 0x1001a0d0) — wartości domyślne: `+0x48`=100, `+0x6c`=100,
  `+0x70`=50, `+0x74`=0.5, ścieżka modelu `Graphics\Models\%s\%s.ccf`.
- `AfVehicleType::Load` (0x1001a1c0) — tylko zasoby: skórki, tekstury, cień, grafika HUD, dźwięki. Bez liczb.
- `AfVehicleType::GetVehicleStat` (0x1001a910) — wirtualna, w bazie zwraca 0. Nadpisuje ją dopiero
  `AirCraftType` z `AirCraft.type` (slot vtable `+0x2c`).
- `typeCreate` w `AirCraft.type` tworzy 17 obiektów `AirCraftType` (0xf4 bajty) konstruktorem 0x100017f0,
  każdy z 10 argumentami liczbowymi:

| Arg | Pole typu | Znaczenie (potwierdzone kodem) |
|---|---|---|
| 3 | `+0xe0` | skala (1.0; tylko Black Widow 1.4): półwymiary bryły kolizji `0.25·s × 0.06 × 0.25·s` |
| 4 | `+0x78` = arg·0.01 | **prędkość** w % (75/90/115/165); `AfVehicle` kopiuje do `+0x404` |
| 5 | `+0xdc` = arg·0.01 | **sterowność** w % (75/90/115) |
| 6 | `+0x70` | **masa** (75/100/150) — `AfVehicle` kopiuje do `+0x3fc`, czyta `AfVehicle::GetMass` |
| 7 | `+0x48` | **wytrzymałość** (75–200) — `NfActorType::GetHealth`, `NfActor::GetMaxHealth`; pasek „Armour” |
| 8 | `+0x6c` | **paliwo** (75/100/150) — `AfVehicle` `+0x3f8` (`GetFuelMax`) i `+0x400` (stan początkowy) |
| 9 | — | **nieużywany** — konstruktor go pomija; zamiast tego mnoży niezainicjowane `+0xd8` przez 0.01 (błąd oryginału) |
| 10 | `+0xe4` | strona: 1 = alianci (`ALLIES`), 3 = Oś (`AXIS`) — również Spitfire/Lancaster mają 1, nie `TEAM_RAF`=2 |
| 11, 12 | `+0xe8`, `+0xec` | parametry naklejek (`GetVehicleStat(6/7)` przy `SetSkin` → `stickertop_*`, `stickerbot_*`, `stickertail_*`) |

Ponadto stałe: `+0x74` = 6.0, `+0xd4` = 0.

`AirCraftType::GetVehicleStat(stat)` (0x10001cb0, `switch` 0–8) zamienia surowe liczby na 0.25/0.5/0.75/1.0
progami „≤”: stat 0 prędkość (75/90/115), 1 sterowność (75/90/115), 3 wytrzymałość (75/100/150),
4 paliwo (75/100/150), 5 pole `+0xd8` (75/100/150 — przez błąd z arg 9 praktycznie bez znaczenia),
2 porównuje już przeskalowane `+0xdc` (≈0.75–1.15) z progami 75/100, więc zawsze daje 1/3 (nieużywany w GUI); 6 i 7 zwracają `+0xe8`/`+0xec`, 8 — drużynę.

`GuiPlaneInfo::ShowAircraft` (AfEngine 0x10076a20) rysuje 4 paski: `clamp(int(stat·4), 1, 4)` klocków
(`statsblock1`…`4`) dla statów 0 (Speed), 1 (Control), 4 (Fuel), 3 (Armour); podpisy z tabeli tekstów
(indeksy 54–57 w `NfMain+0x610`), domyślnie angielskie.

Przykład: `AcSpitfire` = (1.0, 115, 115, masa 100, wytrzymałość 100, paliwo 100, —, drużyna 1, 0.0722, 0.0474)
→ paski Speed 3, Control 3, Fuel 2, Armour 2.

Do weryfikacji w grze (`oa_test_mcp`): paski na ekranie informacji o samolocie dla kilku maszyn.

## Kolejne kroki (w tej kolejności)

1. ~~`AfVehicleType::Load` i `GetVehicleStat`~~ — zamknięte (wynik 4).
2. ~~Model lotu~~ — rdzeń opisany w `docs/FLIGHT_MODEL.md` (metoda `Physics`, 0x10003f40 w `AirCraft.type`).
   Otwarte: krok czasu, czynniki zależne od prędkości, mapowanie klawiszy na wejścia.
3. ~~Broń~~ — `docs/WEAPONS.md` (obrażenia, szybkostrzelność, prędkości, magazynki, namierzanie, balistyka).
   Otwarte: bomby, napęd rakiet i pocisku samonaprowadzającego, mina.
4. ~~Semantyka funkcji AFS~~ — `NfMission::Call` → tabela funkcja → zdarzenie silnika w `docs/AFS.md`.
   Otwarte: obsługa tych zdarzeń w klasach aktorów.
5. ~~Model wykonania AFS~~ — maszyna stosowa, harmonogram, `action`/`timer`/`sync`/`solitare` → `docs/AFS.md`.
Każdy wynik — weryfikacja w grze przez `oa_test_mcp`.

## Krok 6: jednostki naziemne (Etap 18)

`GroundUnit.type`: typy, fizyka jazdy (0x10001f30), działo `AfCannon`, celowniczy `AfCannonAI` i AI czołgu
(0x100096c0, 0x10009750, 0x10009f30) — `docs/GROUND_UNITS.md`. Do rozebrania: AI pojazdów zwykłych,
przeciwlotniczych, reflektora; graf pokoi `AfAIrouter`.
