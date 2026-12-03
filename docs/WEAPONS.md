# Broń i pociski (z `Projectiles.type`)

Źródło: wtyczka `Game/Types/Projectiles.type` (2001-02-27) i `AfEngine.dll` — krok 3 planu z `docs/BINARIES.md`.
Opis zachowania do własnej implementacji. **[kod]** — odczytane z instrukcji; **[wniosek]** — interpretacja do sprawdzenia w grze (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]).

## Typy rejestrowane przez `typeCreate` **[kod]**

| Broń (`AfWeaponType`) | Amunicja (`AfAmmoType`) | Poziomy techniki |
|---|---|---|
| `WpMGun` — karabin maszynowy | `WpMGunAmmoTech0..4`, `WpGroundMGunAmmo` (działka naziemne) | 5 |
| `WpRocket` — rakiety | `WpRocketAmmoTech0..4` | 5 |
| `WpBomb` — bomby | `WpBombAmmoTech0..4` | 5 |
| `WpCannon` — działko | `WpCannonAmmoTech0..4`, `WpGroundCannonAmmo` | 5 |
| `WpMissile` — pocisk samonaprowadzający | `WpMissileAmmoTech0` | 1 |
| `WpParaMine` — mina na spadochronie | `WpParaMineAmmoTech0` | 1 |
| `WpABomb` — „bomba atomowa” | `WpABombAmmoTech0` | 1 |
| `WpParticleBeam` — działo cząsteczkowe | (efekt w kodzie broni) | 1 |
| `WpTeslacoil` — cewka Tesli | (efekt w kodzie broni) | 1 |

Poziom techniki broni (`AfWeapon::SetTechLevel`, `+0x9c`) wybiera typ amunicji `…AmmoTech<n>` i parametry strzału;
obcinany do `max_tech − 1`. Ulepszenia zbiera się w misjach (`tech_cross`, `tech_star` na ekranie wyniku).

## Obrażenia — pole `+0x48` typu amunicji **[kod]**

Trafienie wysyła zdarzenie `NfEventDamage` (typ 0x7d) z wartością = `+0x48` typu amunicji.
Wytrzymałość samolotów to 75–200 (`docs/FLIGHT_MODEL.md`).

| Amunicja | Tech 0 | 1 | 2 | 3 | 4 |
|---|---|---|---|---|---|
| MGun | 3 | 4 | 5 | 6 | 7 |
| Rocket | 9 | 11 | 13 | 16 | 19 |
| Bomb | 28 | 34 | 40 | 46 | 52 |
| Cannon | 9 | 11 | 13 | 15 | 18 |
| Missile / ParaMine / ABomb | 12 / 30 / 80 | | | | |

`WpGroundMGunAmmo` = obrażenia 3, `WpGroundCannonAmmo` = 9 (tech 0). Amunicja naziemna ma też pole `+0x8c` = r²
(MGun naziemny r = 0.07) **[kod]**. Etap 113: konstruktor 0x1000adb0 zapisuje r·r (MGun samolotu: r = 0, karabin
naziemny 0x100010cd: r = 0.07). Projectiles 0x1000b650…0x1000b8a1 — przy r² ≠ 0 co krok najbliższy aktor w pokoju
pocisku (vtable+0x68 = +0xd8), nie strzelający (+0x104), z rzutem środka (vtable+0x5c) na kierunek ruchu
0 < d < |ruch| i odległością od prostej² < r² zostaje trafiony — trafienie zbliżeniowe. Port: `fire_bullet(…, prox_r)`
(`ground_ai.gd`, klasa „aa”).
ABomb: wybuch `NfEventExplosion` z promieniem R = `0.03·80` = 2.4, obrażeniami D = 80 i gęstością efektu Q = 6
**[kod; nazwy pól z odbiorcy FxABombExplosion — Etap 129]**.
ParticleBeam / Teslacoil: ładunek `+0x314` rośnie 3 j./s, wyładowanie losowe; obrażenia = 4× (Beam) lub 5× (Tesla)
ładunku, odrzut 150 / 120 wzdłuż kierunku **[kod; mechanika sprawdzona instrukcja po instrukcji — Etap 130]**.

## Parametry strzału broni (`SetTechLevel`, poziomy 0→4) **[kod]**

| Broń | Odstęp strzałów `+0x8c` [s] | Prędkość pocisku | Inne |
|---|---|---|---|
| MGun | 0.12, 0.11, 0.10, 0.09, 0.08 | `+0x200`: 40, 55, 70, 85, 100 | |
| Cannon | 1.2, 1.0, 0.9, 0.8, 0.7 | `+0x124`: 14, 16, 18, 20, 24 | |
| Rocket | 0.9, 0.8, 0.7, 0.6, 0.5 | `+0x124`: 7, 9, 12, 15, 20 | `+0x128`: 0.4–0.8 — tylko zapis, bez odczytu (Etap 127) |
| Bomb | 1.8, 1.4, 1.0, 0.8, 0.6 | — (spadek) | |

Pojemność magazynka (`vtable+0x4c`) i porcja z znajdźki (`vtable+0x48`; Etap 113: Pickups 0x10001848 wysyła `AddAmmo`
0xdd z wartością z vtable+0x48) **[kod]**:

| Broń | MGun | Cannon | Rocket | Bomb | Missile | ParaMine | ABomb | Beam | Tesla |
|---|---|---|---|---|---|---|---|---|---|
| Maks. amunicji | 500 | 100 | 120 | 50 | 25 | 40 | 10 | 150 | 150 |
| Porcja | 250 | 25 | 30 | 20 | 10 | 20 | 5 | 50 | 50 |

## Mechanika strzału (MGun, Cannon — `Refresh` broni) **[kod]**

- Licznik czasu `+= dt`; strzał, gdy licznik ≥ odstęp. **MGun bez amunicji strzela dalej, ale 10× wolniej**;
  Cannon bez amunicji nie strzela.
- Lufy rotują (`+0x1e4`/`+0xa8` = liczba punktów `mgun_*`/`cannon_*` w modelu).
- **Wyprzedzenie celu**: przy namierzonym celu `t = odległość / prędkość_pocisku`, celowanie w
  `pozycja_celu + prędkość_celu·t`. Pocisk dostaje prędkość `kierunek·prędkość_pocisku`
  (Cannon: kierunek 0.8·wyprzedzenie + 0.2·oś samolotu, do prędkości pocisku dodane 0.2·prędkość samolotu —
  Projectiles 0x100093d5…0x100094fd **[kod]**, Etap 44; dawny opis „wniosek” był nieaktualny).

## Namierzanie (`AfWeapon::Refresh`, AfEngine 0x100228a0) **[kod]**

- Pętla ze **stałym krokiem 1/24 s** (akumulator `+0xfc`) — pierwsza potwierdzona stała częstotliwość w silniku.
- Szuka aktora wroga w stożku `cos ≥ 0.95` (≈18°) i zasięgu 16 j. (`+0xf0`, `+0xf4`), z testem widoczności
  odcinkiem `PhLine` przez BSP; drugi przebieg (cele inne niż aktorzy) — stożek `cos ≥ 0.99`.
- Kierunek celowania wygładzany (`+0xf8` = 0.3; uśrednienia 0.9/0.1 na krok).
- Etap 71 — szczegóły i port (`weapons.targeting_step`, `_refresh_target`; stan na broń „uid:broń”):
  - stary cel (+0xec) zostaje, gdy żyje, d² ≤ zasięg², cos(nos, kierunek) ≥ stożek, a dla lokalnego gracza
    odcinek do celu nie trafia BSP (albo w t ≥ 0.9, albo w obiekt celu);
  - inaczej **najbliższy** pojazd (vtable+0x94) innej drużyny (GetTeamId +0x8c — bez sojuszy; w kampanii
    TEAM_RAF nie występuje, więc to to samo co wrogowie) w stożku; dla gracza odcinek nie może trafić niczego poza
    celem;
  - bez pojazdu: obiekty interaktywne z CanLockTarget — w slocie 0x9c tablicy NfUID IaBlind (0x1000b94e),
    IaElevator (0x1000e634) i IaLightswitch (0x100131bf) mają NfActor::IsBsp (= true), pozostałe
    AfInteractive::CanLockTarget (0x10077af0, false); ten sam pokój, cos ≥ 0.99, położenie węzła, najbliższy;
  - test widoczności tylko dla lokalnego gracza (NfServer::GetLocalPlayer = gracz pojazdu);
  - z celu korzystają: wyprzedzenie MGun/rakiet/działka, pocisk samonaprowadzający (stan „Missile”: stożek 0.7,
    zasięg 40), celowniki HUD, pierwsze ogniwo cewki Tesli i wiązki.
## Lot pocisku (`NfProjectile::ProcessEvent`, AfEngine 0x10035bd0) **[kod]**

- Czas życia: `wiek += dt`, koniec przy `wiek ≥ +0x8c`.
- Ruch balistyczny z `dt` w sekundach: `p += v·dt + ½·a·dt²`, `v += a·dt`; przyspieszenie `+0x9c..+0xa4`.
- Wartości z konstruktorów instancji:

| Pocisk | Czas życia [s] | Przyspieszenie |
|---|---|---|
| MGun | 4 | (0, −1.1784, 0) |
| Cannon | (domyślny) | (0, −1.1784, 0) |
| Rocket | 4 | 0 (napęd w kodzie rakiety) |
| ParaMine | 30 | 0 |

Pociski spadają ~2× szybciej niż samolot (ciężar samolotu −0.5456·m → przyspieszenie 0.5456).

## Etap 43 — rakiety, bomby, działko, wybuch **[kod]**

### Strzał (Projectiles.type; `this` broni przesunięte o +0x18, stąd offsety −0x18 względem typu)
- **Rakieta** (Refresh 0x1000f940…0x1000fd5e, SetTechLevel 0x1000f7e0):
  - licznik `+= dt`; strzał, gdy licznik ≥ odstęp; zaczepy rotują (`+0x108` mod liczba `rocket%d`);
  - punkt startu = zaczep w układzie modelu (+0x58 węzła `+0x3d0`) + pozycja pojazdu;
  - kierunek do celu z wyprzedzeniem t = odległość / prędkość (cel `+0xd4`), bez celu — punkt celowania domyślnego;
  - prędkość = kierunek·speed (+0x124) + **0.2·prędkość pojazdu** (0x10013814 = 0.2);
  - zdarzenie 226 (0xe2) tworzy instancję amunicji.
- **Działko** (0x100093d5…0x100094fd): kierunek = 0.8·celowanie + 0.2·celowanie domyślne, +0.2·prędkość pojazdu.
- **Bomba** (Refresh 0x10007da0…0x10008013, SetTechLevel 0x10007cb0): punkt zaczepu `bomb%dnull`,
  prędkość = **prędkość pojazdu** (vtable +0x54), bez napędu.
- `+0x128` rakiety (0.4–0.8) nie jest używane przy strzale; Etap 127: nie jest czytane nigdzie (niżej).

### Instancje amunicji
| Pocisk | Konstruktor | Czas życia | Przyspieszenie |
|---|---|---|---|
| Rakieta | 0x100100f0 (vtable 0x10013e00) | 4 s | 0 — lot prosty, brak napędu w kodzie |
| Bomba | 0x100084d7…0x10008514 | 10 s | (0, −2.946, 0) |

- Trafienie aktora (rakieta 0x10010760, bomba 0x10008960 — bomba nie trafia właściciela): `NfEventDamage` (0x7d)
  z wartością +0x48 typu amunicji, potem wybuch (vtable +0x34).
- **Wybuch** (rakieta 0x100104b0, bomba 0x100085e0): `NfEventExplosion` (0xe3) do `FxExplosionAnim`
  (pod wodą `FxUwExplosionAnim`):
  - pola zdarzenia: +0x11 pozycja, +0x1d normalna, +0x29 pokój, +0x2d właściciel, **+0x31 promień = 0.05·D**,
    +0x35 = 1.0, **+0x39 obrażenia = D** (D = +0x48 typu);
  - odbiór `FxExplosionAnim`: AfFX.type 0x100066b0 → pola FX +0xac (R), +0xc0 (D), +0xc4 (+0x35).
- **Obrażenia obszarowe `FxExplosionAnim`** (0x10006770, pętla 0x10006c71…0x10007018) — **poprawione w drugiej
  partii**:
  - dla każdego aktywnego aktora z listy silnika **k = (R² − d²)·D/R** (dzielnik R, nie R²), d = odległość
    do środka; w środku k = R·D = 0.05·D² (rakieta tech 0: 4.05, bomba tech 0: 39.2, tech 4: 135.2);
  - gdy **k > 0** (0x10010390 = 0): impuls `NfEventImpulse` (0x7b) i `NfEventDamage` k od właściciela;
  - pętla nie pomija właściciela ani sojuszników.
  - Pierwsza partia przypisała do `FxExplosionAnim` pętlę 0x100057f9 (k = D·(1 − d²/R²), próg 1). Tabele wirtualne
    rozstrzygają: typ `FxExplosionAnim` (konstruktor 0x10005c10) tworzy instancję z vtable 0x100106a4 (odbiór
    0x100066b0, start 0x10006770); pętla 0x100057f9 należy do `FxABombExplosion` (instancja 0x10004420,
    vtable 0x1001060c: odbiór 0x10005260, start 0x10005320). Trzeci wariant, `FxExplosion` (vtable 0x10010500,
    0x10003150): k = (R² − d²)·D/R², próg 0 — żaden pocisk z `Projectiles.type` go nie wywołuje.
- **Bomby kasetowe** (0x100084a6, 0x10008704…0x100088f2): liczba z poziomu typu: tech 0–1 → 0, 2 → 1, 3 → 2,
  4 → 4. Bomby poziomu 0 startują z punktu uderzenia; prędkość = (−v + losowe ±5 w x i z), znormalizowana do 5.
- Uderzenie w wodę (materiał 15): `FxWaterSplash` (0x100107c0).

### Prototyp (`godot/scripts/weapons.gd`)
- Wszystkie cztery bronie gracza z poziomami 0–4, magazynki i porcje z tabel.
- Wybór: 1–3, Space = „use next” (`user.ini`); C = poboczna, V/P = główna.
- `SetTechLevel` ze skryptu ustawia poziom pojazdu. HUD: „Główna / Poboczna”.
- Wybuch obszarowy według wzoru wyżej (od drugiej partii — `FxExplosionAnim`). Do Etapu 43 sojusznicy nie dostawali
  obrażeń [założenie]; Etap 44 wykazał, że kod nie sprawdza drużyn — patrz niżej.
- Pominięte: impuls 0x7b, pociski wiszące pod skrzydłami, dźwięk i dym, dokładne punkty zaczepów
  (przybliżenie: ±0.15 pod skrzydłami, 0.08 pod kadłubem).
- Testy: `godot/tests/weapons_test.tscn` (12/12 w pierwszej partii) i `--autopilot=weapons` (rakiety i bomba na Tiger1 w AlliedMission1).

### Pocisk samonaprowadzający — Missile (Etap 43, druga partia) **[kod]**
- **Broń** `WpMissile` (konstruktor 0x1000bad0, nazwa 0x1000bac0): odstęp 1.0 s, prędkość `+0x124` = 10,
  stożek celowania `+0xf0` = 0.7 i zasięg `+0xf4` = 40 (szerszy niż 0.95 / 16 pozostałych broni); jeden poziom
  amunicji (`WpMissileAmmoTech0`), więc poziom techniki nie zmienia parametrów.
- **Strzał** (Refresh 0x1000bbd0…0x1000bee2): jak rakieta — zaczepy na przemian (`+0x108`), prędkość =
  kierunek_celowania·10 + **0.2·prędkość pojazdu**.
- **Instancja** (0x1000c177): czas życia 10 s, `+0x128` = 1 (włącza naprowadzanie), `+0x12c` = 10 (przyspieszenie
  boczne). Pola `+0x130` = 0.95 i `+0x134` = 16 zostają z konstruktora `AfAmmo` (0x10024680), który ustawia też
  `+0x138` = 0.3 [znaczenie `+0x138` nieustalone]. `ProcessEvent` pocisku (0x1000c460) pomija zdarzenia czasu,
  gdy `+0x13c` ≠ 0, w pozostałych przypadkach woła `AfAmmo::ProcessEvent`.
- **Naprowadzanie** — `AfAmmo::ProcessEvent` 0x100247a0, zdarzenia czasu 0x76–0x78 (tablica skoków 0x100257a4),
  po kroku balistycznym `NfProjectile` (0x10035bd0):
  1. Bez pojazdu właściciela (`+0x104`) — nic (0x10024822).
  2. Obecny cel `+0x124` jest ważny, gdy: nie jest właścicielem (inaczej zerowany), |cel − **właściciel**|² ≤ 16²,
     (kierunek właściciel→cel)·oś_lotu ≥ 0.95, gdzie oś lotu = trzeci wiersz macierzy z prędkości `+0x90`,
     oraz test linii właściciel→cel nie trafia przeszkody bliżej niż 0.9 odcinka (0x1007d910 = 0.9).
  3. Inaczej przegląd wszystkich aktorów (0x10024abe…0x10024cc3): pojazdy (vtable +0x94), nie właściciel, innej
     drużyny (0x100262c0), te same trzy warunki; wybierany najbliższy właścicielowi (próg odległości maleje).
  4. Sterowanie (0x10024ce9…0x10025003): d = cel − pocisk (`+0xc0`) w układzie osi lotu, składowa wzdłuż lotu
     zerowana (`+0xa4` = 0), reszta znormalizowana do `+0x12c` = 10 i obrócona z powrotem → przyspieszenie `+0x9c`;
     potem **dodana prędkość celu** (vtable +0x54 — ta sama funkcja daje prędkość pojazdu przy strzale)
     [kod; sens dodawania prędkości do przyspieszenia niejasny]. Bez celu przyspieszenie zostaje z poprzedniej klatki.
  - Skutek: stała siła boczna 10 bez względu na kąt — przy celu prawie na osi znak zmienia się co klatkę (drganie).
- **Trafienie aktora** (0x1000c740): `NfEventDamage` 12 (+0x48), potem wybuch (0x1000c490, `FxExplosionAnim`,
  R = 0.05·12 = 0.6). Uderzenie w świat (0x1000c7a0) — wybuch, jak rakieta.

### Mina na spadochronie — ParaMine (Etap 43, druga partia) **[kod]**
- **Broń** `WpParaMine` (konstruktor 0x1000ccc0, nazwa 0x1000ccb0): odstęp 0.6 s, jeden poziom amunicji.
- **Zrzut** (Refresh 0x1000ce10…0x1000d0f2): przy każdym strzale **po jednej minie z każdego punktu zaczepu**
  (pętla po `+0x90`, każda zużywa sztukę); prędkość = **0.4·prędkość pojazdu** (0x10013bc8).
- **Instancja** (0x1000d340): czas życia 30 s (`+0x8c`), przyspieszenie 0, `+0x120` = 0.2 (obrót modelu — Etap 122),
  `+0x1a4` = rand()/32767 (faza kołysania modelu).
- **Lot** (ProcessEvent 0x1000dbe0, zdarzenia czasu 0x76–0x78, **przed** krokiem balistycznym `AfAmmo`):
  a = −v, następnie a.y = −0.589 − 0.7·s·v.y (0xbf16d5cf, 0x10013384). s = pole `+0xc4` węzła `chutenull` = skala
  spadochronu, ustawiana przy zdarzeniu 5 (0x1000df73…) na 2·clamp(wiek − 1, 0.001, 2). Skutek: przez pierwszą
  sekundę swobodny spadek 0.589 j./s², potem hamowanie; prędkość graniczna przy pełnym spadochronie
  −0.589/2.8 = −0.21 j./s; prędkość pozioma maleje wykładniczo (τ = 1 s).
- **Zapalnik** (0x1000dc81…0x1000ddf4), stała 2.0 = 0x10013c64:
  - nieuzbrojona (`+0x194`) i czas_życia − wiek ≤ 2 → uzbrojenie z chwilą `+0x198` = wiek;
  - uzbrojona i wiek − chwila ≥ 2 → wybuch;
  - od wieku 2: najbliższy **aktywny pojazd dowolnej drużyny, także właściciel** (pętla 0x1000dd35 nie sprawdza
    ani drużyny, ani właściciela) w d² < R², R = 0.05·D = 1.5 (0x1001345c) → uzbrojenie; gdy d² < 0.5·R² — wybuch od razu.
- Zderzenie z aktorem (0x1000d7f0) — tylko wybuch, **bez obrażeń bezpośrednich**; wybuch 0x1000d560 jak rakiety (D = 30).
- AI zrzuca minę tą samą gałęzią co bombę (`+0x78c` czytane tylko w 0x1000af81).

### Bomba atomowa — ABomb (Etap 43, druga partia) **[kod]**
- **Broń** `WpABomb` (konstruktor 0x10006b00, nazwa 0x10006af0): odstęp 1.6 s, jeden poziom amunicji.
- **Zrzut** (Refresh 0x10006bd0…): prędkość = prędkość pojazdu (vtable +0x54, bez mnożnika).
- **Instancja** (0x100073ed…0x10007410): czas życia 10 s, przyspieszenie (0, −2.946, 0) — jak zwykła bomba; model
  `wpabomb.ccf` z punktem `abombnull`, efekt `abombfx`.
- Zderzenie z aktorem (0x100075e0): tylko wybuch (gdy aktor ≠ właściciel), **bez obrażeń bezpośrednich**.
- **Wybuch** (0x100074a0): `NfEventExplosion` do `FxABombExplosion` — R = **0.03·D = 2.4** (0x10013640), +0x35 = Q = 6.0
  (gęstość efektu), D = 80 (Etap 129). Obrażenia w pętli 0x100057f9: k = D·(1 − d²/R²), gdy k > 1.

### Działo cząsteczkowe — ParticleBeam (Etap 43, druga partia) **[kod]**
- **Broń** `WpParticlebeam` (konstruktor 0x1000e670, nazwa 0x1000e660): bez pocisków, odstęp 0.
- **Refresh** 0x1000eb30…0x1000ef23, przy wciśniętym spuście (`+0x7c`) i amunicji (`+0x80`):
  - ładunek `+0x314` w układzie Refresh (pole obiektu `+0x32c`, zerowane w konstruktorze) += 3·dt (0x10013d20);
  - wyładowanie, gdy rand()/32767·ładunek ≥ 0.5 — więc ładunek co najmniej 0.5;
  - obrażenia = **4·ładunek** (0x10013400) celowi namierzonemu przez `AfWeapon` (`+0x15c`); pojazd dostaje też impuls
    150·obrażenia wzdłuż kierunku strzelec → cel (0x10013d1c); bez celu nie ma obrażeń;
  - amunicja −= int(2·ładunek) (≥ 0); ładunek := ułamek(2·ładunek) (0x1000ee2a…0x1000ee43), więc reszta ładunku
    przechodzi na następne wyładowanie;
  - bez amunicji: zdarzenia 0xdf / 0xe0 / 0xdc (zmiana broni).

### Cewka Tesli — Teslacoil (Etap 43: częściowo; uzupełnienie w Etapie 44) **[kod]**
- **Broń** `WpTeslacoil` (konstruktor 0x10010ea0, nazwa 0x10010e90), Refresh 0x10011370…0x100117dc:
  - ładunek (pole obiektu `+0x2d0`, w Refresh `+0x2b8`) jak w ParticleBeam (3·dt, próg rand·ładunek ≥ 0.5);
  - obrażenia **5·ładunek** (0x10013448) zadawane **łańcuchowo** po liście celów `+0x244` (liczba `+0x2c0`);
  - każde kolejne ogniwo dostaje 0.3 obrażeń poprzedniego (0x10013f08);
  - impuls 120 (0x10013f0c) wzdłuż kierunku od poprzedniego ogniwa;
  - zużycie amunicji i reszta ładunku jak w ParticleBeam.
- Lista celów przychodzi zdarzeniem 0xe0 (`NfEvent2Integers`: uid, indeks), obsługa 0x100117e0 i 0x10011e44.
  Wybór ogniw — Etap 44, niżej.

### AI — tryb 1 (Beam/Tesla) **[kod]**
- Licznik `+0x7bc` (0x1000a535…0x1000a596), a = agresja `+0x348`: gdy `+0x7bc` > −2a − 1, maleje o dt;
  po zejściu do −2a − 1 przyjmuje 20·(1 − a). Start = 0.
- Ogień (0x1000ad91…0x1000ae2c): tryb 1, cos(nos, punkt celowania) > 0.93 i `+0x7bc` ≤ 0 → „use <+0x788>” i
  kontrolka 6 = 100. Skutek: okno ognia (2a + 1) s, potem przerwa 20·(1 − a) s.
  Fw190 z AlliedMission1 (a = 0.08): okno 1.16 s co ~19.6 s.

### Prototyp — druga partia
- `WEAPONS` ma wpisy `Missile`, `ParaMine`, `ABomb`, `ParticleBeam`; poziom techniki obcinany do liczby typów
  amunicji (`_ti`).
- Klawisze 5–8 (`use particlebeam / missile / paramine / abomb`), znajdźki `PuParticlebeam`, `PuHmissile`, `PuParamine`,
  `PuAbomb` (porcje 50 / 10 / 20 / 5). Teslacoil trafia tylko do ekwipunku (nie strzela).
- `_homing_step`, `_mine_step`, `_beam_step` w `weapons.gd` według opisu wyżej; `detonate` z dwoma wzorami
  (`FxExplosionAnim` / `FxABombExplosion`). Impulsy (0x7b wybuchów, 150 / 120 wyładowań) — pominięte.
- AI: tryb 1 z licznikiem `+0x7bc` (`air_ai.gd`, `beam_t`).
- Założenia: jeden punkt zaczepu miny pod kadłubem; koniec życia miny = wybuch (mina i tak uzbraja się 2 s przed
  końcem, więc w kodzie wybuch wypada dokładnie przy końcu życia, ale kolejność względem usunięcia przez
  `NfProjectile` nie jest ustalona); zdarzenia czasu co klatkę fizyki.
- Testy: `weapons_test` 29/29 (nowe: wzór wybuchu `FxExplosionAnim` i `FxABombExplosion`; prędkość i odstęp
  pocisku, lot bez celu, skręt i trafienie, stożek, drużyna; opadanie miny, opóźnienie uzbrojenia, zapalnik
  zbliżeniowy, samozniszczenie, reakcja na właściciela; ABomb; ParticleBeam — próg wyładowania i zużycie);
  `--autopilot=missile` (AlliedMission1: pocisk z nosem odchylonym o 15° trafia Tiger1, mina z 1.5 j. niszczy go
  po 2 s); `--ai-weapon=N` daje każdemu samolotowi AI broń z `AISetProperty(uid, 1, N)` (test).

## Etap 44 — domknięcie broni **[kod]**

### Łańcuch cewki Tesli (0x10003f50, wywołanie 0x100118cb z zasięgiem 100)
- Lista liczona co klatkę przy wciśniętym spuście (0x100117e0); zmiany idą zdarzeniami 0xe0. Najwyżej 8 ogniw (`+0x1a0`).
- Pierwsze ogniwo: cel `AfWeapon` (`+0xec`), a bez niego pierwszy aktor na promieniu (`PhLine::GetBspCollision` →
  właściciel wielokąta → `+0x19c`) o długości 100 wzdłuż osi emitera. Może to być nie-pojazd — wtedy jest jedynym ogniwem.
- Kolejne: najbliższy **pojazd** (vtable +0x94) do bieżącego ogniwa, nie właściciel (`+0x54`), nie z listy, **bez
  sprawdzania drużyny**, w d² < zasięg². Test linii bieżące → kandydat: brak trafienia albo trafiony sam kandydat.
  Zasięg następnego kroku = **0.8·d** (0x1001344c); bez kandydata — koniec.
- Działo cząsteczkowe ma tę samą zasadę pierwszego celu (0x1000f003…0x1000f070): cel `AfWeapon`, inaczej promień
  **30** (0x10005860, stała −30 = 0x10013454).

### Impulsy (`NfEventImpulse`, 0x7b)
- Pojazd (AfVehicle 0x1001ecbf): zeruje `+0x458`/`+0x45c`; gdy `+0x460` = 0 i `+0x455` = 0:
  `CcRigidBody::ApplyImpulse(0.1·wektor, punkt, 0)`. Z flagą 0 (Cc 0x1002af8f) pęd += J, moment pędu += punkt × J,
  bez przeliczania układów. `+0x455` = 1 ustawiają konstruktory części jednostek naziemnych (GroundUnit.type
  0x10005270, 0x100084d4, 0x1000ad7d) — te nie reagują na impulsy.
- `FxExplosionAnim` (0x10006d0f…0x10006fb8), w tej samej pętli i przy tym samym progu co obrażenia:
  d = środek OBB pojazdu − środek wybuchu. Wektor = d̂·k·50 (0x10010558), więc J = 5·k·d̂. Punkt = współrzędne d
  w osiach OBB; składowa ≥ ⅔·półwymiar → +półwymiar, ≤ −⅔·półwymiar → −półwymiar (0x10010560/0x1001055c).
  Punkt jest użyty jako ramię w świecie, choć liczony w osiach OBB — tak jest w kodzie.
- Wyładowania: ParticleBeam — wektor 150·obrażenia·d̂ (d = cel − strzelec), Tesla — 120 na każde ogniwo
  (kierunek od poprzedniego ogniwa); punkt (0, 0, 0), więc bez momentu.
- `FxABombExplosion` (0x100058a5…) liczy impuls inaczej (wywołania vtable +0x58, stałe 0x10010574/0x10010674) —
  nie odtworzono.

### Koniec życia pocisku
- `NfProjectile::ProcessEvent` 0x10035c1a…0x10035c31: wiek += dt; gdy wiek > czas życia → **vtable+0x34**.
- Dla amunicji wybuchowej to funkcja wybuchu (sloty 13 vtable: rakieta 0x100104b0, bomba 0x100085e0, działko
  0x10009bd0, Missile 0x1000c490, ParaMine 0x1000d560, ABomb 0x100074a0). Rakiety, bomby, działka i pociski
  **wybuchają po upływie czasu życia**. Bomby kasetowe powstają w funkcji wybuchu bomby, więc przy każdym jej wybuchu.
- MGun (0x1000b2b0): usunięcie bez efektu.

### Pocisk działka (instancja 0x100098e0, vtable 0x10013860)
- Przyspieszenie (0, −1.1784, 0). Czas życia wg poziomu amunicji (`+0x4c` typu, 0x10009a8f…0x10009af9):
  **0.9 / 1.5 / 2.0 / 3.5 / 5.0 s**. Wcześniejsze założenie 4 s było błędne.
- **Odbicia** `+0x208` = 0 / 0 / 2 / 4 / 8. Przy uderzeniu w świat (0x10009da0…0x1000a0d9):
  - dopóki licznik `+0x20c` < `+0x208`: v := −`RotateByVector`(v, n, π)·0.75 = (v − 2(v·n)n)·0.75 (0x100138b4);
  - potem wybuch.
  - Woda (materiał 15): rozprysk i czas życia := wiek + 0.5.
- Trafienie aktora (0x10009d30): obrażenia +0x48, potem **wybuch** (`FxExplosionAnim`, R = 0.05·D).

### Drużyny — ogień w sojuszników
- `NfProjectile` (0x1003609e…0x100361de) wywołuje zderzenie z aktorem bez sprawdzania drużyny. Warunki to tylko flagi
  `+0x86` pocisku, `+0x89` i `+0x49` celu.
- Funkcje zderzeń amunicji pomijają co najwyżej właściciela (MGun 0x1000b2d7, bomba 0x10008977, działko 0x10009d47).
- Obsługa obrażeń w pojeździe (0x1001ef5b…) też nie patrzy na drużynę: AI ×2, powiadomienie AI o napastniku
  (`+0x3ec` vtable +8), zapamiętanie napastnika `+0x47c` przy śmierci.
- Wniosek: **ogień w sojuszników istnieje** — trafienia, wybuchy i wyładowania ranią każdego. Drużyny działają
  tylko przy wyborze celów (namiar `AfWeapon`, naprowadzanie pocisku, AI).

### Prototyp (Etap 44)
- `weapons.gd`:
  - działko: czasy życia i odbicia z tabel, wybuch przy trafieniu i na końcu życia;
  - wszystkie pociski wybuchowe wybuchają na końcu życia (`_explode`);
  - impuls wybuchu (`_explosion_impulse`) i wyładowań na `OaAircraft`;
  - cewka Tesli (`_tesla_chain`); pierwszy cel działa przez `ray_actor` (aktorzy jako kule promienia trafienia
    [uproszczenie]);
  - usunięty filtr drużyn przy obrażeniach;
  - `is_vehicle` (rodzaje air / ground / player) w naprowadzaniu, minie i łańcuchu.
- `OaAircraft`: `apply_impulse(J, r)`, `get_box_half()`.
- `mission_game.gd`: klawisz 4 (`use teslacoil`), znajdźka `PuTeslacoil`, tryb testowy `--autopilot=tesla`.
- Testy: `weapons_test` 38/38. Nowe:
  - wybuch rakiety na końcu życia;
  - czasy życia działka, odbicie ×0.75, tech 0 bez odbić;
  - działo cząsteczkowe — cel z promienia 30;
  - łańcuch Tesli A→B→C bez D i obrażenia ×0.3;
  - impuls na prawdziwym `OaAircraft` (Δv = 2.194);
  - ogień w sojusznika.

## Etap 45 — woda, zaczepy, emiter, impuls ABomb **[kod]**

### Woda (materiał 15)
- Funkcje zderzeń ze światem sprawdzają materiał trafionego wielokąta (`CcObjPolygon` → `+0x14` → `+0x5c`):
  rakieta 0x10010801, bomba 0x10008a47, działko 0x10009dd5, Missile 0x1000c7e1, ParaMine 0x1000d887,
  ABomb 0x10007677, MGun 0x1000b399.
- Pierwsze trafienie wody (gdy `+0x108` pocisku ≠ 0 — „w wodzie”, Etap 128 — i znacznik rozprysku jeszcze nie ustawiony):
  - `FxWaterSplash` i zdarzenia 0xa2 / 0xb5 / 0xa0 / 0xa6;
  - **czas życia := wiek + 0.5** (rakieta 0x10010a19, działko 0x10009feb, Missile 0x1000ca09, ParaMine 0x1000daaf,
    ABomb 0x1000789f); bomba czasu nie zmienia;
  - pocisk leci dalej i na końcu życia wybucha pod wodą (`FxUwExplosionAnim`).
- Kolejne trafienia wody są pomijane. Trafienie innego materiału oznacza wybuch.
- MGun: pozycja := punkt trafienia, `FxRicochet`, usunięcie.
- Woda w poziomach: obiekty z własnym BSP `Surface10…13` w AlliedMission5 i 12 trójkątów pokoju `backyard`
  w AlliedMission7; w AlliedMission1–3 brak.

### Punkty zaczepu i emiter
- `AfVehicle` (0x10021051…0x100210d1) szuka w modelu węzłów `%s0`, `%s_left0`, `%s_right0` dla nazwy slotu z typu
  broni (vtable+0x2c typu); bez żadnego — „No slots found”.
- Nazwy slotów: `bomb`, `cannon`, `mgun`, `rocket`; Missile, ParaMine, ABomb, ParticleBeam, Teslacoil — `special`.
- Modele mają `<slot>_left0` / `_right0` (Typhoon także `mgun_left1` / `_right1`, Stuka `mgun_rear0`) oraz jeden
  `special0` pod kadłubem. Mina na spadochronie zrzucana jest więc pojedynczo.
- Emiter działa i cewki to `special0` (Tesla: obiekt efektu `teslafx`, 0x10011a49). Kod obraca macierz węzła o π
  wokół jego osi Y (0x10011b15…) i strzela wzdłuż −Z emitera. W każdym modelu `special0` jest obrócony o 180°
  wokół Y, a nos w grze to −Z, więc promień idzie do przodu samolotu.

### Impuls `FxABombExplosion` (0x100058a5…0x10005b85)
- Punkt jak w `FxExplosionAnim`. Wektor = d̂·k·(6·1000·hx·hy·hz / GetMass)·10 (0x10010574, 0x10010674, 0x10010410).
- `GetMass` = AfVehicle vtable+0x58 = `+0x3fc` = m. Półwymiary z `GetBody` (`+0x340` = (0.25·s, 0.06, 0.25·s)
  z AirCraft 0x10001ef1…).
- J = 0.1·wektor = **d̂·k·6000·hx·hy·hz/m**. Dla Spitfire'a (m = 100) to 0.225·k.

### Pole `+0x128` broni rakietowej
- Brak odczytu w `Projectiles.type` i w `AfWeapon` (AfEngine 0x100226b0…0x10024620) — Etap 127: pole martwe (niżej).

### Prototyp (Etap 45)
- `weapons.gd`:
  - woda z BSP (`OaAircraft.trace_world`); pocisk śledzi swój pokój przez portale (pole `room`);
  - Etap 163 [kod]: pokój startowy pocisku = pokój właściciela (Projectiles.type 0x10006ce1, 0x10007ea3, 0x100091c3,
    0x1000bcd3: `+0x6c` → vtable+0x68 → GetRoomId w zdarzeniu położenia), podpociski bomby kasetowej — pokój rodzica
    (`+0xd8`, 0x1000877e); wcześniej port brał `room_of(punkt wylotu)` z prostopadłościanów (OQ 22);
  - `mounts` / `mount_next` — zaczepy z węzłów modelu, rotacja;
  - `emitter_pos` (`special0`);
  - impuls ABomb.
- `mission_game.gd`: log liczby trójkątów wody przy wczytaniu świata.
- `tools/build_inc.sh` i `tools/sync_build.sh` — build przyrostowy.
- Testy: `weapons_test` 44/44. Nowe:
  - woda: rakieta, bomba, karabin;
  - impuls ABomb (Δv = 0.2043);
  - zaczepy left0 / right0 na przemian i mina z `special0`.

## Etap 46 — amunicja z AddWeapon i AI **[kod]**

- `AirCraft::Initialize` dodaje `WpMgun` przez `AddWeapon` — nowa broń dostaje **porcję** (`SetAmmo` 0xdc
  z vtable+0x48), więc gracz startuje z 250 pociskami karabinu (dawniej prototyp dawał 500).
- Znajdźka broni: brak broni → `AddWeapon` z porcją; broń jest → `AddAmmo` (0xdd) o porcję, najwyżej maksimum.
  `PuAmmo` dokłada stałe ilości tylko do posiadanych broni. Szczegóły: `docs/PICKUPS.md`.
- AI: `SetAmmo(100)` co krok dla obu slotów (0x1000747b, 0x100075c7) — AI nigdy nie kończy się amunicja.
  Prototyp: `weapons.gd` nie zmniejsza amunicji aktorom z `ai = true` (karabin, broń dodatkowa, wiązka).

## Etap 48 — pomiar obrażeń w oryginale **[pomiar]**

Kopia AlliedMission1 (`work/pomiary/etap48/`): po 8 s skrypt tworzy Tiger (AI wyłączone) na osi samolotu gracza
stojącego w bazie, daje graczowi `WpRocket` i co 0.5 s loguje `GetHealth` czołgu (bez pętli — 40 rozwiniętych
odczytów). Strzały klawiszami (`v` karabin, `2` + `c` rakieta).

| Scena | Strzał | Zdrowie czołgu |
|---|---|---|
| czołg wroga (`TEAM_LW`) 2.75 j. przed graczem | seria MGun 13 pocisków | 100 → 91 → 79 → 67 → 61: **3 na pocisk** (tech 0) |
| ten sam czołg wroga | 1 rakieta | 100 → **87.5** |
| czołg sojuszniczy (`TEAM_USAF`) w tym samym miejscu | seria MGun 13 pocisków | 100 (bez zmian) |
| ten sam sojusznik | 1 rakieta | 100 (bez zmian; brak widocznego wybuchu) |
| sojusznik 2.75 j., wróg 4.75 j. za nim na tej samej linii | seria MGun | oba 100 |

- MGun 3 na trafienie zgadza się z tabelą (`+0x48` amunicji tech 0). Rakieta 12.5 = 9 bezpośrednio + 3.5 z wybuchu
  (`(R² − d²)·D/R` przy D = 9, R = 0.45 daje 3.5 dla d ≈ 0.17) — zgodne ze wzorami z Etapu 43.
- **Ogień w sojuszników — nierozstrzygnięty w tym etapie; rozstrzygnięty w Etapie 49 (niżej).** Sojusznik nie oberwał, ale namierzanie (`AfWeapon +0x15c`) wybiera tylko
  wrogów, a celowanie z wyprzedzeniem zmienia kierunek strzału — bez wroga pociski lecą wzdłuż nosa i mogły przejść
  nad niskim czołgiem (rakieta nie wybuchła). W scenie z wrogiem za sojusznikiem nie oberwał żaden — pociski albo
  zatrzymał sojusznik bez obrażeń, albo namierzanie nie widziało wroga. W kodzie nadal brak testu drużyny w
  `NfProjectile::DetectCollisions` (0x10035ef0), `ActorCollision` rakiety (0x10010760), `PhLine::GetBspCollision`
  i zdarzeniu 125 (`AfVehicle::ProcessEvent` 0x1001edc2). Drużyna jest porównywana przy śmierci (0x10001fb6,
  0x100209b4: zabicie sojusznika daje komunikat 0x78/0x79 i zdarzenie 0x25 zamiast 0x20 — punkty), więc oryginał
  przewiduje zabicie sojusznika. Porównania drużyn w broni są tylko przy wyborze celu: `AfWeapon::Refresh`
  (0x10022c3f — namierzanie) i `AfAmmo::ProcessEvent` (0x10024aff — cel pocisku samonaprowadzającego); prototyp robi
  to samo (`aim_target`, `_homing_step` z `is_enemy`). Prototyp zostaje bez filtra obrażeń. Test rozstrzygający: sojusznik w powietrzu na osi
  nosa albo wróg poza stożkiem namierzania obok sojusznika.
- Czołg utworzony 1.5 j. przed graczem miał od razu zdrowie 0 (zniszczony przy pojawieniu) — prawdopodobnie
  nachodził na samolot; nie badane.
- Pętla skryptu z `wait` nie jest potrzebna: rozwinięte wywołania działają; ale `missionrestart` (F10) w trakcie
  długiej serii odczytów raz wywalił grę (page fault).

## Etap 49 — ogień w sojuszników rozstrzygnięty; bomba pod siebie **[pomiar + kod]**

Pomiary w `work/pomiary/etap49/` (kopia AlliedMission1, gracz w bazie, `AddWeapon(gracz, "WpBomb")`, zrzut klawiszem
`3` + `c`; bomba spada pod samolot, więc nie ma celowania).

| Pomiar | Oryginał | Prototyp (`--autopilot=selfbomb`) |
|---|---|---|
| 1 bomba pod siebie, Hurricane 75 pkt | 75 → **36.24** (`GetHealth`), kadłub 49 % | 75 → **36.24**, 48 % |
| 6 bomb co 2.2 s przy zdrowiu 1000 (`BoostHealth`) | kadłub 1333 % → 1024 % = **768** | **775** (`OA_SELFBOMB=6`) |
| druga bomba przy 36 pkt | śmierć gracza, „Misja przegrana”, −1000 | — |
| baza obok (GuAllyBase) po 6 bombach | nie zniszczona (brak „Niszczysz swoją bazę”, misja trwa) | 200 → 72.7, nie zniszczona |

- **Ogień w sojuszników jest w oryginale**: wybuch własnej bomby rani gracza dokładnie tyle, ile przewiduje wzór
  `(R² − d²)·D/R` bez filtra drużyny. Dodatkowo w kodzie śmierci pojazdu (AfVehicle 0x10020992…0x10020a35) i bazy
  (0x10001f96…0x1000201a) zabójca z tej samej drużyny dostaje komunikat na 5 s: tekst 121 „Pilocie, obudź się!!
  Zabijasz swoich!” albo 120 „…Niszczysz swoją bazę!” oraz zdarzenie 0x25 zamiast 0x20 (punktacja). Gra więc
  przewiduje zabijanie sojuszników. Wynik z Etapu 48 (czołg sojusznika nietknięty) wynikał z celowania, nie z filtra.
- Prototyp: bez zmian w obrażeniach (już bez filtra); nowy komunikat 120/121 w `_kill` (zabójca = gracz, ta sama
  drużyna; test `OA_TEAMKILL=1 --autopilot=selfbomb`). Punktacja nieodtworzona.
- Uwaga metodyczna: `Console("god")` ze skryptu wyłącza nieśmiertelność, jeśli była włączona (przełącznik), a odczyty
  `Log` w `Spawned` biegną od końca ładowania — pauza w trakcie ładowania przesuwa ich początek.

## Etap 58 — trafienia aktorów przez BSP, rykoszet **[kod]**

- `NfProjectile::DetectCollisions` (AfEngine 0x10035ef0…0x100361de):
  - `PhLine::GetBspCollision` (pocisk +0xa8) trafia wielokąty pokoju, obiektów i **dynamiczne BSP aktorów**;
  - właściciel trafionego wielokąta (`CcObjPolygon::GetOwnerObject`, `CcObject +0x19c` = UID aktora ≠ 0)
    → zderzenie z aktorem (0x1003609e…: flagi +0x86 pocisku, +0x89 i +0x49 celu);
  - własny BSP strzelającego wyłączony na czas testu (vtable +0x3c / +0x38 aktora, 0x10035f2f / 0x10036097);
  - wielokąty o materiale 8 pomijane (0x10035f77 — pętla `GetBspCollision` dalej);
  - portal rodzaju 0 → odcinek przechodzi do pokoju za portalem (`GetPortalRoom`, +0xd8 := pokój).
- Prototyp: `OaAircraft.trace_projectile(od, do, pokój, strzelający)` — jeden odcinek w C++ (świat, obiekty,
  bryły aktorów), wynik `actor` = węzeł trafionego pojazdu. Bryły (`register_actor_body`) mają od Etapu 58
  **wszystkie pojazdy** z `CreateActor` (`AfVehicle::SetSkin` tworzy dynamiczny BSP każdego pojazdu, AfEngine
  0x1001b58e), także bez AI (reflektor, sterowce, działa nadbrzeżne). `ray_actor` (cewka Tesli, działo cząsteczkowe)
  używa tego samego odcinka.
- Kule promienia trafienia zostały tylko dla aktorów bez bryły (tłuczki, bazy z poziomu) i bez archiwum gry
  **[uproszczenie]**.
- Pomiar (`--autopilot=weapons|missile|tesla` na prawdziwym poziomie): rakiety, pocisk samonaprowadzający
  i cewka niszczą Tiger1 (zdrowie −6.7 / −20.1 / −2.0 po 7–8 s).
- **Rykoszet** (`FxRicochet`) tworzy wyłącznie pocisk karabinu trafiający świat (Projectiles 0x1000b44c; inne
  odwołania do „FxRicochet” to `LoadType`/`GetType`): zdarzenia 0xa0 = 1.0 (promień +0xac, AfFX 0x1000183d),
  0xa2 = 0.2 (+0xa0), 0xb6 = materiał wielokąta (+0xc8, 0x10001806). Dźwięk i próbki — `docs/SOUND.md`.

## Otwarte

- ~~Bryły aktorów dla promieni (działo, Tesla) — dziś kule promienia trafienia; w oryginale BSP pojazdów.~~ Etap 229: z archiwum gry
  wszystkie trafiane aktory mają ciało z wielokątów (pojazdy, części baz, IaBreakable, IaFlammable); kule tylko bez archiwum.
- Kolejność rotacji zaczepów (left/right) — przyjęta left0, right0, left1, right1.
- (`+0x128` rakiety — martwe, `+0x120` / `+0x138` amunicji — Etap 122, `+0xe8` pocisku — Etap 127, `+0x108` pocisku —
  Etap 128.)
  (`+0x8c` amunicji naziemnej — Etap 113: promień trafienia zbliżeniowego, wyżej.)
- Weryfikacja w grze:
  - obrażenia wybuchu rakiety (wzór daje ~4 w środku);
  - tor pocisku samonaprowadzającego;
  - ~~szybkostrzelność MGun~~ — zgodna (Etap 161: 26 naboi w 3 s w Wine);
  - ogień w sojuszników;
  - odbicia pocisku działka;
  - pocisk w wodzie (AlliedMission5 / 7).

## Efekt wybuchu (Etap 60)

`detonate()` tworzy teraz FxExplosionAnim (animacja klatek `explN_M`, dwa światła) zamiast kuli błysku — opis
i adresy w `docs/EFFECTS.md`. Kierunek v zdarzenia 0xe3 to pole +0xe8 pocisku (Projectiles 0x10010564…) [kod] —
Etap 127: normalna ostatniego trafienia BSP, nie kierunek lotu (niżej). Po rozprysku (+0x108) oryginał tworzy FxUwExplosionAnim, a ABomb —
FxABombExplosion; te dwa warianty mają jeszcze dawny błysk [uproszczenie].

## Wybuch pojazdu (Etap 60)

Zniszczenie pojazdu tworzy FxMultiExplosion (R = 0.4·|półwymiary OBB|, czas 3, D = 50), a ta do 5 × FxExplosion
(R' = 0.75R, D = 10). Oba efekty na serwerze zadają obrażenia obszarowe `k = (R² − d²)·D/R²` (próg 1 i 0) z impulsem
jak FxExplosionAnim — `weapons.blast` [kod; szczegóły w `docs/EFFECTS.md`]. Wcześniej port nie miał tych obrażeń.

**Poprawka Etapu 258 [kod]:** wartości „R = 0.4·L, czas 3” pochodzą z bloku AfVehicle 0x1001c81d…, który wysyła
FxWaterSplash przy zmianie IsInWater (L = |GetSpeed()|). Śmierć pojazdu wysyła 0xe3 do typu `+0x3e0` (samolot:
FxExplosionAnim R = 1.4 z falą; GroundUnit: FxMultiExplosion, który 0xe3 nie obsługuje). ~~Port dla pojazdów innych niż
samolot zostaje przy FxMultiExplosion [uproszczenie] do pomiaru w Wine (R103)~~ — Etap 259 (R103 ✅): FxMultiExplosion
ma tylko sterowiec, który ginie własną sekwencją; zwykły pojazd — FxExplosionAnim R = 2 z falą i D = 0 (bez obrażeń
obszarowych), samolot przy zestrzeleniu — to samo plus pęd := 0 [kod + pomiar Wine] — `docs/EFFECTS.md` „Etap 259”.

## Etap 122 — pola `+0x120` i `+0x138` amunicji **[kod]**

- `+0x120` (konstruktor AfAmmo 0x100246eb: 1.0) — szybkość obracania modelu za prędkością. AfAmmo::ProcessEvent
  (0x10025189…0x10025293): przy 1.0 oś z węzła modelu = kierunek prędkości; inaczej d = z + (v̂ − z)·k
  (z — obecna oś z węzła, +0x70), potem CcAxisRot::FromDirection(d). k = 0.2 ustawiają bomba (0x100084e1),
  ABomb (0x100073e3) i ParaMine (0x1000d393) — ich model skręca za torem z opóźnieniem. Wartości 0 w Projectiles
  (0x10007c3a, 0x10009077, 0x1000bb16, 0x1000f8ed) leżą w konstruktorach broni, nie amunicji (inne pole).
  Port: `"turn": 0.2` w WEAPONS, `weapons._model_dir` (krok przy każdym kroku pocisku).
- `+0x138` (AfAmmo 0x1002470b: 0.3) — brak odczytu w AfAmmo (0x10024600…0x10026000), NfProjectile
  (0x10035000…0x10037000) i Projectiles.type; port go nie używa [pomiar: przeszukanie odczytów].
- `+0x128` broni rakietowej — dalej bez odczytu (Etap 43).

## Etap 127 — pole `+0x128` rakiety i `+0xe8` pocisku **[kod]**

- `+0x128` broni rakietowej (SetTechLevel 0x1000f834…0x1000f8b4: 0.5, 0.6, 0.7, 0.8, 0.4) — przeszukane odczyty:
  metody klasy rakiety w Projectiles (vtable 0x10013d54…; lokalne 0x1000f720…0x10010ba0) — także z `this` +0x18
  (pole +0x110), AfWeapon w AfEngine (konstruktor 0x10022755… zeruje +0x104…+0x119, dalej pola klasy pochodnej),
  AirCraft, GroundUnit, WaterUnit, Interactive, Pickups, Dogfighter.exe — brak odczytu [pomiar: przeszukanie].
  Pole jest martwe; port go nie ma (bez zmian).
- `+0xe8` pocisku = pole `PhLine +0x40` (PhLine pocisku od +0xa8, 0x54 bajtów: +0xc0 start, +0xcc koniec,
  +0xe0 = t, +0xf4 wielokąt, +0xf8 tył) [kod]:
  - zapis w `PhLine::GetBspCollision` (Cc 0x10038bd0 → węzeł 0x100391d0): przy najbliższym trafieniu
    `+0x38` = t, `+0x40` = normalna płaszczyzny **węzła** BSP (węzeł +0xc; Cc 0x1003975b…0x1003976b), `+0x4c` = wielokąt,
    `+0x50` = trafienie od tyłu;
  - `NfProjectile::DetectCollisions` (AfEngine 0x100360e8…0x1003614d, 0x100361e6…) normuje +0xe8 (gdy |n|² ≠ 1);
  - konstruktor NfProjectile (0x10035aae) zeruje; `PhOBB::GetCollision` (0x1003af10) i `PhSphere::GetCollision`
    (0x10038160) zapisują tylko t — trafienie bryły aktora normalnej nie zmienia;
  - wysyłają ją zdarzenia 0xe3 wybuchu: rakieta 0x10010564, bomba 0x10008670, działko 0x10009c60, Missile
    0x1000c544 (także 0x10007520, 0x100087f3, 0x1000b4e7, 0x1000d603).
- Kierunek normalnej węzła [pomiar, `work/pomiary/etap127/bsp_normals.py`]: węzeł `cc_bsp_node.coord_1` (jednostkowy)
  jest równy normalnej wielokątów węzła w 5392/5411 (`allied_1`) i 8676/8795 (`allied_10`) przypadków, reszta —
  przeciwna (wielokąty plecami w tej samej płaszczyźnie); `coord_2` to punkt płaszczyzny (wszystkie v0 na niej).
  Trafienie od przodu (iloczyn kierunku i normalnej wielokąta < 0, Cc 0x1003937b…) daje więc normalną zwróconą
  do pocisku.
- Port: `weapons.gd` zapisuje `bl["hn"]` przy każdym trafieniu BSP (także wody i bryły BSP aktora), wybuch dostaje
  v = `bl["hn"]` albo zero. Wcześniej v = kierunek lotu (dawny wniosek z Etapu 60, obalony). Uproszczenia: normalna
  wielokąta zamiast węzła (przeciwne wielokąty w węźle pominięte); kule trafienia aktorów bez bryły nie zmieniają v
  (jak PhSphere); bez archiwum gry normalna z fizyki Godota [projekt własny].
- Skutek widoczny: sprite'y wybuchu przy ścianie leżą w `pos − 0.6R·n` (za płaszczyzną od strony pocisku — jak
  w kodzie), ślad `AfImpactMark::Feed(pos, −n)` rzutuje wzdłuż n; wybuch po trafieniu aktora / na końcu życia bez
  trafienia ma v = 0 (sprite'y w punkcie wybuchu). Test: `weapons_test` 45/45 (nowy: woda → (0, 1, 0), lot bez
  trafienia → 0).

## Etap 128 — pole `+0x108` pocisku **[kod]**

- `+0x108` (bajt) = „pocisk w wodzie”: `NfProjectile::IsInWater` (AfEngine 0x10003e50) zwraca je wprost; konstruktor
  zeruje (0x10035a64), nikt go nie zeruje później.
- Zapis jedyny — `NfProjectile::DetectCollisions` (0x10036270…0x100362b9): trafienie wielokąta bez właściciela albo
  obiektu z rodzajem portalu −1 / 1 (ścieżka 0x100361e6) o materiale 15 → `+0x108 = 1`, odcinek kończy pełny ruch
  (początek := koniec), potem obsługa zderzenia ze światem (vtable+0x48). Inny materiał — przesunięcie do punktu
  trafienia i ta sama obsługa (0x100362c1…0x1003634b).
- Obsługi typów (np. rakieta 0x10010801…0x10010831) przy materiale 15 robią rozprysk tylko raz — przy `+0x108` ≠ 0
  i bez własnego znacznika (rakieta `+0x270` := 1). `+0x108` jest w tym miejscu zawsze ustawione, więc dawne
  „przyjęta 1” było poprawne. Port: jedna flaga `splashed` (oba pola razem).
- Odczyty: wybór FxUwExplosionAnim / FxExplosionAnim przy wybuchu (rakieta 0x100104f1, bomba 0x10008603, działko
  0x10009beb, Missile 0x1000c4d1, ParaMine 0x1000d580, ABomb 0x10007681 — port już tak robił) oraz **bomby kasetowe**:
  powstają tylko przy pokoju `+0xd8` ≠ 0, liczniku `+0x20c` > 0 i `+0x108` = 0 (0x100086e8…0x1000870c). Port
  tworzył je także pod wodą — poprawione (`_explode`: bez `splashed`).
- Test `weapons_test` 46/46 (nowy: 4 bomby kasetowe poza wodą, 0 po wpadnięciu do wody); regresja AlliedMission1/5,
  AxisMission1/5 — czasy bez zmian.

## Etap 129 — pola zdarzenia wybuchu (NfEventExplosion, 0xe3) **[kod]**

`NfEventExplosion` (AfEngine 0x10058030) nie ma akcesorów; znaczenie pól wynika z nadawców (ABomb 0x100074a0…0x10007582,
rakieta 0x100104b0…) i odbiorców (FxABombExplosion 0x10005260…0x1000530e, FxExplosionAnim 0x100066b0):

| Pole | Nadawca ABomb | FxABombExplosion | Użycie w odbiorcy |
|---|---|---|---|
| +0x11 | położenie (+0xc0 pocisku) | +0x80 | środek efektu i pętli obrażeń (0x1000584d…) |
| +0x1d | v (+0xe8, Etap 127) | +0x90 | FxExplosionAnim — przesunięcie sprite'ów i ślad; FxABombExplosion nie czyta [pomiar] |
| +0x29 | `CcRoom::GetRoomId` pokoju pocisku (+0xd8) | +0x8c (pokój z identyfikatora) | pokój efektu |
| +0x2d | UID twórcy (+0x104) | +0x7c | atakujący w `NfEventDamage` 0x7d (pole +0x19, 0x10005bb4) |
| +0x31 | R = 0.03·D | +0xac | promień: pętla obrażeń, światło, fala, rozmiary |
| +0x35 | Q = 6.0 (0x10007570) | +0xc4 | gęstość: liczba sprite'ów pierścienia i chmury (0x10005513, 0x10005646) |
| +0x39 | D = obrażenia typu (+0x48) | +0xc0 | pętla obrażeń: k = D·(1 − d²/R²), wysyłane gdy k > 1 (0x1000580c…) |

- Przed wysłaniem nadawca sprawdza pokój pocisku (+0xd8 ≠ 0); bez pokoju wybuchu nie ma (0x100074ae). Po wybuchu
  serwer rozgłasza 0xb3 (usunięcie pocisku, 0x1000759f) i zdejmuje go z listy czasu.
- Port: `detonate(…, abomb = true)` → `effects.abomb(p, R, 10, 6)` i obrażenia z właścicielem jako atakującym — zgodny;
  zmian w kodzie brak.

## Etap 130 — wyładowania ParticleBeam / Tesla **[kod]**

Refresh działa (0x1000eb30…0x1000ef23) i cewki (0x10011370…0x100117dc) liczą ładunek tak samo — przeczytane
instrukcja po instrukcji:

- Warunki: cel broni (+0x6c), spust (+0x7c), amunicja (+0x80) i flaga serwera (`[this−0x14]+4`); dt = f32(ms·0.001)
  (0x1000eb47…).
- Ładunek (`+0x314`, Tesla `+0x2b8`) jest **float32**: c := f32(c + 3·dt) (0x1000eba7…0x1000ebb7).
- Próg: `rand()`·(1/32767)·c ≥ 0.5 — `rand` z MSVC (0…32767), stała 0x1001346c = 3.0518509e-05, porównanie z 0.5
  (0x10013388), 0x1000ebbd…0x1000ebe2.
- Obrażenia 4c (Tesla 5c) jako `NfEventDamage` 0x7d z atakującym = UID właściciela (`+0x6c`→+0x10); impuls
  `NfEventImpulse` 0x7b tylko gdy cel jest pojazdem (vtable+0x94): 150·obrażenia·d̂ (Tesla 120), punkt (0, 0, 0).
- Amunicja += ftol(−2c) z obcięciem do 0 (0x1000edf8…0x1000ee24); c := f32(2c − ftol(2c)) (0x1000ee2a…0x1000ee43).
  Bez amunicji: 0xdf / 0xe0 / 0xdc (zmiana broni).
- Port (`weapons._beam_step`): ładunek zaokrąglany do float32 (`_f32`), próg z `randi() % 32768`·1/32767 zamiast
  ciągłego `randf()`. Wcześniej ładunek był w double — liczba amunicji przy 2c tuż pod liczbą całkowitą mogła się
  różnić od oryginału.
- OQ 23 (niestabilny test): przyczyną było odtworzenie zużycia w teście z „+1e-9” — przy ładunku z sumy kroków 0.05
  (2c = 2 − ε) port poprawnie obcinał do 1, a test liczył 2 (1 błąd na 60 uruchomień: „zużyto 17, oczekiwane 18”).
  Mnożenie przez 2 i 4 jest dokładne, więc test odtwarza teraz `int(2c)` bez poprawki; dodany test „ładunek jako
  float32”. 120 uruchomień bez błędu.
- Regresja `--seed=1` 20/20; AxisMission9 (misja z działem i cewką) kończy się po 116.28 s zamiast 126.42 s — inny
  wynik losowania progu przy tym samym ciągu (z kodem sprzed etapu nadal 126.42 s); reszta czasów bez zmian.

## Etap 161 — szybkostrzelność karabinu w oryginale [pomiar]

AlliedMission7, Spitfire, poziom techniki 0, strzał (P) przytrzymany 3 s w Wine: licznik GŁÓWNA 250 → 224 (26 naboi).
Port: odstęp 0.12 s (tech 0) → 25 strzałów + pierwszy natychmiast = 26 — zgodne (`work/pomiary/etap161/wine_AM7_strzal_3s.png`).

## Etap 277 — wybór broni pobocznej i zaczepy [kod]
- „use next” = zdarzenie 0x43 do pojazdu (Dogfighter.exe 0x413f96); „use X” = 0x41 z nazwą. AfVehicle::ProcessEvent
  case 0x43 (AfEngine): od bieżącej broni `+0x494` po liście `+0x48c` (następna `+0x7c`), pomija broń główną `+0x490`
  i nazwy ≤ 2 znaków, **bez sprawdzania amunicji**, z zawijaniem; AttachWeapon (0x10021290) dopisuje na początek — lista
  od najnowszej broni.
- Znajdźka z bronią (0x42): brak broni → AddWeapon + 0x41 (nowa broń od razu wybrana); jest (także z 0 amunicji) → tylko
  AddAmmo (0xdd). Broń usuwa tylko ~AfVehicle (0x1001afe0) — wybrana broń bez amunicji zostaje wybrana.
- Zaczepy: AddWeapon (0x10020ff0) szuka węzłów „%s0”, „%s_left0”, „%s_right0” i wysyła je zdarzeniami 0xd8 w tej
  kolejności; AfWeapon::ProcessEvent (0x10023650) przyjmuje najwyżej 2 (`+0xa8`). `_left1` / `_right1` (Typhoon) i
  `mgun_rear0` (Stuka) nie są używane.
