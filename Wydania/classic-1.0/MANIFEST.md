# OpenAirfix classic 1.0 — wersja zamrożona (Etap 277, 2026-12-02)

Wierne odtworzenie Airfix Dogfighter. Stan po Audycie 5: brak otwartych pozycji R. Świadome różnice:
- pojedynek z botami bez sieci (klawisz B) — projekt własny;
- brak IPX (Godot) — gra sieciowa przez UDP zgodna z oryginałem w obie strony.

## Pliki

| Plik | SHA-256 |
|---|---|
| `OpenAirfix-classic-1.0-x86_64.AppImage` | `610651b30215bf9d82a07b5f595e18640e5e5a0290639a08cd48d32f538b1bbe` |
| `OpenAirfix-classic-1.0-zrodla.tar.gz` | `4c8f4e48f24ca588cf9d0c3de354dbe60df57108d96d4403198d6a7299e8cd49` |

Archiwum źródeł (438 plików) obejmuje:
- skrypty i sceny Godota, shadery, testy;
- GDExtension (C++) i bibliotekę `.so`;
- biblioteki `oaformats` / `oaafs`, narzędzia (ccf2gltf, gti2png, level2godot, text2json, dialogue2json, afsc, oa_test_mcp);
- launcher, skrypty budowy Linux i dokumentację.

Archiwum **nie zawiera** zasobów gry ani ich konwersji: `godot/converted`, `Linux/OpenAirfix-dane`, `work/`. Nie ma w nim też kopii roboczych etapów (`tools/e*pre`) ani katalogów budowy. Zasoby powstają lokalnie z oryginalnej instalacji gry (launcher → konwersja).

## Stan sprawdzony przy zamrożeniu

- **Testy:** wszystkie bez błędów:
  - edytor domu 66 OK;
  - piloci 24/24, opcje 18/18;
  - bronie 51 OK, sterowanie 6/6;
  - fizyka, znajdźki, kolizje, rzutnik, sieć (UDP, zdarzenia), dźwięk, poziomy domu, ustawienia gracza.
- **Regresja kampanii:** 20/20 misji kończy się sukcesem (`--autopilot=walkthrough --seed=1`), 0 błędów skryptu. Chwile wyniku [s]:

| Misja | AM | AxM |
|---|---|---|
| 1 | 44.82 | 28.55 |
| 2 | 19.22 | 96.55 |
| 3 | 126.15 | 101.62 |
| 4 | 144.02 | 54.95 |
| 5 | 191.22 | 106.68 |
| 6 | 173.35 | 174.15 |
| 7 | 87.48 | 246.15 |
| 8 | 297.08 | 310.95 |
| 9 | 107.48 | 77.35 |
| 10 | 189.88 | 453.62 |

- **Porównanie z oryginałem w Wine:** MmLogin 2.75/255, menu główne 2.12/255 (średnia różnica pikseli).

## Uruchomienie

AppImage z katalogiem danych `OpenAirfix-dane/` obok pliku. Przy pierwszym starcie launcher prosi o katalog oryginalnej gry i konwertuje zasoby (LAUNCHER.md).
