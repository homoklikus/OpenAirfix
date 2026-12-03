# Kamuflaże i naklejki samolotów (Etap 75)

Pierwsza wersja: Etap 75 (2026-11-26); uzupełniany do Etapu 258. Prototyp: `godot/scripts/skins.gd` (`OaSkins`), `mission_game.apply_player_look`,
zmienne `sets` w `Controls.vars`. Konwersja: `tools/convert_skins.sh`. Podgląd: `tests/skin_view.gd`.

Oznaczenia: **[kod]**, **[wniosek]** (od Etapu 258 nie występuje — wnioski rozstrzygnięte kodem, pomiarem, rachunkiem albo jako [uproszczenie]), **[uproszczenie]**, **[projekt własny]**.

## Kamuflaże (AfVehicleSkin) **[kod]**

- Dane: `Graphics\Models\<typ>\<katalog>\*.gti` — każdy podkatalog to kamuflaż. Katalog `Textures` jest domyślny,
  pozostałe po dwa na typ (np. AcSpitfire: BrownBlue, GreyGreen; AcBf109: BeigeGreen, Grey). Pliki mają te same
  nazwy co w `Textures`; różnią się tylko tekstury kadłuba i skrzydeł (kokpit, śmigło, cień, env — identyczne).
- `AfVehicleType::LoadSkins` (AfEngine 0x1001a1c0): `UpFileInfo::FindFirst("Graphics\Models\<typ>\*.*")`, każdy
  wpis (podkatalog, nazwa nie zaczyna się od „.”) → AfVehicleSkin (konstruktor 0x10019f30): grupa tekstur
  ze ścieżką `Graphics\Models\<typ>\<kamuflaż>`, `CcRoom::LoadScene("Graphics\Models\<typ>\<typ>.ccf")` z tą grupą,
  plany `thirdperson` / `damaged` / `destroyed` (+0x24/+0x28/+0x2c); lista +0xc8, nowy na początek (+0x34 — następny).
  SetSkin (0x1001b140) wstawia je jako `+0x3d0` / `+0x3d4` / `+0x3d8` pojazdu (położenie 0, obrót stały). Plan
  `destroyed` mają w danych tylko AuGrafZeppelin i WuEnterprise (pokazywany w drugiej fazie ginięcia — Etap 259; port:
  `converted/units/<typ>_destroyed.glb` z ccf2gltf 0.7.4 `--root destroyed`); `damaged` w danych nie występuje.
- `GetSkinByName` (0x1001a8d0): porównanie nazw (0x1007c508), NULL → pierwszy z listy.
- `AfVehicle::Initialize` (0x1001afb0): `SetSkin("textures")`.
- `AfVehicle::SetSkin` (0x1001b140, vtable+0x9c, zdarzenie 0x37 — 0x1001e62d): brak kamuflażu, brak modelu albo ten
  sam co teraz → nic; inaczej usuwa stare instancje (+0x3d0/+0x3d4/+0x3d8) i tworzy nowe z planów kamuflażu.
  AirCraft.type nadpisuje SetSkin: usuwa naklejki, woła bazową (0x100028d3) i nakłada od nowa trzy naklejki (0x100028d9…0x100029a6).
- Gracz lokalny przy objęciu pojazdu (NfPlayer::ProcessEvent, 0x10059436…0x10059680): zmienna konsoli `playerskin`
  (długość < 64) → zdarzenie 0x37; `playersticker1`, `playersticker2`, `playersticker3` → zdarzenia 0x38 z
  miejscem 0, 1, 2. Zmienne są w `user.ini` gry (`sets playerskin "Grey"`, `sets playersticker3 "Airfix"`).

Prototyp: tekstury kamuflaży z gti2png (identyczne piksele jak tekstury ccf2gltf z `Textures`, sprawdzone na
`spit_bodyle1`) w `godot/converted/aircraft/skins/<typ>/<kamuflaż>/` z `.gdignore` (wczytywane w czasie gry jako
obraz). `OaSkins.apply_skin` podmienia teksturę każdego materiału `<typ>_<nazwa>.png` na plik kamuflażu
[uproszczenie: oryginał tworzy nowe instancje CCF z inną grupą tekstur — geometria ta sama]. Nazwa porównywana bez
wielkości liter (`textures` z Initialize trafia w katalog `Textures`) [kod: import AfEngine 0x1007c508 =
`_stricmp`, Etap 258]. Brak kamuflażu o tej nazwie dla typu (np. `Grey` dla Hurricane'a) — model domyślny, jak w kodzie.

## Naklejki **[kod]**

- AirCraft.type, SetSticker (vtable, 0x10002d00): miejsce 0 — węzły `stickertop_1` i `stickertop_2` (tryb 1),
  1 — `stickerbot_1`, `stickerbot_2` (tryb 0), 2 — `stickertail_1` (tryb 0) i `stickertail_2` (tryb 2). Rozmiar:
  właściwość 6 typu (+0xe8) dla góry i dołu, 7 (+0xec) dla ogona (`work/research/aircraft_types.md`).
- Obiekt naklejki (0x10008630, 0xdc bajtów): grupa tekstur ze ścieżką `User\Save\Stickers`, tekstura
  `<nazwa>` (pliki `User\Save\Stickers\*.tga`, 64×64 RGBA; w archiwum 30 gotowych). Nazwa `0` — brak pliku, brak naklejki.
- Nałożenie (0x10008740): węzeł z modelu po nazwie (`GetByName`), `GetWorldRelation`; projektor = położenie węzła
  (+0x84) i jego macierz (+0x58); oś Z zawsze odwrócona, tryb 0 — także X i Y, tryb 2 — Y. Półwymiary
  `+0xbc = +0xc0 = rozmiar·0.5`, głębokość `+0xc4 = 0.06`; `SetPartial` (tryb 3 — mieszanie), `SetRoom`,
  `PaintProjection(+0xd4, true)` na całym modelu.
- `CcProjector::PaintProjection` (Cc 0x10004190): `+0x10 = 1/sx`, `+0xc = 1/sy`, `+0x14 = 1/głębokość`,
  `+0x18 = √(sx² + sy²)` (promień do odrzucania obiektów).
- `CcProjector::PaintObject` (Cc 0x10004a10): wierzchołek p względem projektora w układzie obiektu:
  `u = p·X·(0.5/sx) + 0.5`, `v = p·Y·(0.5/sy) + 0.5`, `w = p·Z/głębokość`; trójkąt odrzucony, gdy wszystkie trzy
  wierzchołki leżą po jednej stronie `u ∉ [0, 1]`, `v ∉ [0, 1]` lub `w ∉ [−1, 1]` (stałe 0, 1, −1 —
  0x1004a0d4/0x1004a0d0/0x1004a0f0). Projekcja jest dwustronna (w od −1 do 1).

Węzły w modelach (AcSpitfire): `stickertop_*` ±0.156 nad skrzydłami z osią Z w dół, `stickerbot_*` pod skrzydłami
z osią Z w górę, `stickertail_*` ±0.028 przy bokach kadłuba za kokpitem z osią Z do środka.

Prototyp (`OaSkins.apply_sticker`): dla każdego węzła miejsca — kopia trójkątów wszystkich siatek modelu, które
nie odpadają w teście wyżej, z UV (u, v) i w (UV2), w osobnej siatce `_oa_sticker_<miejsce>_<n>` (dziecko modelu).
Etap 93 — rysowanie jak warstwa (CcCamera::RenderLayerPolys → 0x1001f8f0) [kod]: wierzchołki w układzie kamery
·0.998 (zamiast odsunięcia o 0.0004 wzdłuż normalnej), kolor warstwy biały bez oświetlenia (ResetMembers
0x10003b40: kolor 1, natężenie +0xc8 = 1), alfa wierzchołka (1 − w)·natężenie, część z alfą > 1 odcięta — naklejka
tylko po stronie w ≥ 0 projektora, z zanikiem do w = 1 (`OaProjector.layer_material`). Poprawiona oś Z: odwrócona
oś z gry to w Godocie +b.z (odbicie z), port brał −b.z — przy teście dwustronnym bez znaczenia, przy odcięciu w < 0
naklejki znikały. Na zrzucie `work/pomiary/etap93/spit_cmp.png` (lewo — Etap 75, prawo — Etap 93) zniknął
czerwony ślad naklejki po drugiej stronie skrzydła w widoku z boku. [uproszczenie] osobna siatka zamiast
CcTexLayerReference; poza u, v ∈ [0, 1] odrzucenie w shaderze (brzeg naklejek ma alfę 0).

Pomiar (`work/pomiary/etap75`): AcSpitfire BrownBlue/GreyGreen + Airfix — naklejka na górze skrzydeł czytelna od
strony ogona, pod spodem odbita (tryb 0 odwraca X i Y), na bokach kadłuba przy ogonie (`AcSpitfire*.png`);
w grze (`ingame.png`) GreyGreen z RAF_1 na skrzydłach.

## Gracz, boty

- Gracz lokalny (kampania i pojedynek): `mission_game.apply_player_look` po utworzeniu pojazdu — `playerskin`,
  `playersticker1..3` z `user.ini` gry i `user://user.ini` (`Controls.vars`, wiersze `sets` / `set`).
- Boty pojedynku: losowy kamuflaż typu, bez naklejek [projekt własny].
- Samoloty AI kampanii: domyślny kamuflaż (Initialize) — bez zmian.

## Otwarte

- ~~Pokój malowania~~ — Etap 76, `docs/PAINTROOM.md`. Własne naklejki w `user://Stickers` (szukane przed danymi gry).
- ~~Ustawienia gracza (GuiStickerSetup w AfEngine)~~ — Etap 78: okno „Ustawienia gracza” w pojedynku
  (`docs/DOGFIGHT.md`) zapisuje `playertype`, `playerskin`, `playersticker1..3` (`sets` → `user://user.ini`).
- Kamuflaże bombowców Au* i sterowców — nieskonwertowane (gracz nimi nie lata).

Etap 232 (R77) — naklejka to warstwa tekstury CcTexLayer wielokątów modelu, rysowana w RenderLayerPolys po wielokątach bez
mieszania, a na wielokątach z mieszaniem w drugim RenderLayerPolys po liście sortowanej [kod, EFFECTS.md „Etap 232”].
`OaSkins.apply_sticker_tex` dzieli trójkąty naklejki według mieszania materiału źródłowego (`_surface_blended`):
siatka `_oa_sticker_<miejsce>_<n>` z priorytetem −3 i `…a` z +1. Osobna siatka zamiast CcTexLayerReference zostaje jako
sposób przechowywania [projekt własny: struktura].

