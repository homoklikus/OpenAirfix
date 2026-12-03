# Struktura instalacji

Stan: Etap 0, 2026-11-20. Instalacja: `/media/precell/Gry_Programy/Games/Airfix Dogfighter/` (494 MB, wersja z readme: **v1.01**).

## Uwaga: katalog gry = prefiks Wine (Lutris)

Katalog zawiera jednocześnie pliki gry i prefiks Wine (`drive_c/`, `dosdevices/`, `system.reg`, `user.reg`,
`userdef.reg`, `lutris.json`, `.update-timestamp`). Te elementy **nie należą do gry** i są pomijane w analizie.
Także `GLCache/` (cache sterownika OpenGL) i `cache/` nie są danymi gry.

## Pliki gry (potwierdzone)

| Plik / katalog | Rozmiar | Rola |
|---|---|---|
| `Dogfighter.exe` | 284 KB | program startowy (PE32) |
| `AfEngine.dll` | 680 KB | logika gry „Af*”/„Nf*” (AI, aktorzy, broń, UI, sieć, skrypty) |
| `Cc.dll` | 372 KB | silnik 3D UDS „CC” (sceny, meshe, BSP, światła, animacje) |
| `UdsPack.dll` | 24 KB | obsługa archiwów `.up` (UpPackage) |
| `gtDirect3D.dll`, `gt3DFX.dll` | 36 KB | renderery (Direct3D / Glide) |
| `Dogfighter.icd` | 276 KB | PE32 — prawdopodobnie zabezpieczenie CD/loader (niezbadane) |
| `Game/Types/*.type` (7 szt.) | 40–108 KB | **DLL-e** typów aktorów: AirCraft, GroundUnit, WaterUnit, Projectiles, Pickups, Interactive, AfFX. Eksportują `typeCreate`, `nfVersion` |
| `Game/Modes/*.mode` (2 szt.) | 20–36 KB | **DLL-e** trybów gry: Singleplayer, Dogfight. Eksportują `missionCreate`, `setupServer`, `bMultiplayer`… |
| `Resource.up` | 163 MB | główne archiwum zasobów (2628 plików) |
| `<Język>.up` ×5 | 21–23 MB | archiwa językowe (English/French/German/Italian: 218 plików, Polski: 240) |
| `<Język>.loc` ×5 | 26–30 KB | tekst: `numer "napis"` (CP1250 dla polskiego) |
| `packlist.ini` | — | kolejność pakietów: `Resource.up`, potem `@language` |
| `system.ini` | — | ustawienia grafiki, wybrany język i renderer |
| `user.ini` | — | konsola: `bind …`, `sets zmienna "wartość"` (sterowanie, opcje, gracz, serwery) |
| `User/Rosters/*.roster` | — | profil pilota (format chunkowy) |
| `User/Save/` | — | zapisy użytkownika (tu pusty poza rosterem) |
| `readme.txt` | — | sterowanie edytora domu, malarni, w grze |
| `Video1/` | — | tylko `Thumbs.db` — brak plików wideo |

## Zawartość `Resource.up` (wg katalogów)

| Katalog | Pliki | Zawartość |
|---|---|---|
| `Game/Missions` | 148 | skrypty misji `.afs` (tekst!), poziomy `.level`, odprawy `.brf`, `path.dat` |
| `Game/Objects/{AirCrafts,Units,Dynamic,Static}` | 215 | definicje obiektów `.object` |
| `Game/Worlds` (+`Dogfights`) | 29 | definicje domów `.world` |
| `Game/Layout` | 24 | układy menu `.txt` (tekst) |
| `Graphics/Models` | 825 | modele `.ccf` + tekstury `.gti` (samoloty, jednostki) |
| `Graphics/Worlds` | 29 | geometria domów `.ccf` |
| `Graphics/Furniture` | 111 | meble `.ccf` |
| `Graphics/Textures` | 447 | wspólne tekstury `.gti` |
| `Graphics/Frontend` | 919 | grafiki menu `.gti` |
| `Graphics/Effects`, `Ingame`, `Backdrops`, `Fonts` | 170 | efekty, HUD, tła, czcionki `.fnt`+`.gti` |
| `Sound/{Frontend,Ingame}` | 104 | `.wav` |
| `User/Save` | 65 | domyślne poziomy edytora, naklejki `.tga`, zdjęcia |

Archiwa językowe zawierają odprawy, medale, ekrany menu z napisami, teksty historii samolotów i broni,
mapy HUD. Wersja polska dodatkowo podmienia czcionki i 3 układy menu (polskie znaki).

## Muzyka

Brak w instalacji — readme wskazuje, że muzyka to **ścieżki CD-Audio** z płyty.

Pełne listy plików: `work/inventory/*.tsv` (generowane `tools/prototypes/udsp.py list`).
