# OpenAirfix — wersja przenośna dla Linuksa (AppImage)

Plik `OpenAirfix-x86_64.AppImage` zawiera:
- launcher;
- narzędzia konwersji (`ccf2gltf`, `gti2png`, `level2godot`, `text2json`, `dialogue2json`);
- silnik Godot 4.7.2;
- kod portu (skrypty, sceny, shadery, GDExtension).

Obraz **nie zawiera plików gry**. Potrzebna jest własna instalacja Airfix Dogfighter. Zasoby tworzy launcher z tej instalacji: Ustawienia → katalog gry, potem Narzędzia → **Konwertuj**.

## Uruchamianie
```bash
chmod +x OpenAirfix-x86_64.AppImage
./OpenAirfix-x86_64.AppImage                 # launcher
./OpenAirfix-x86_64.AppImage --convert       # konwersja bez okna
./OpenAirfix-x86_64.AppImage --play AlliedMission1
./OpenAirfix-x86_64.AppImage --katalog-danych   # pokaż katalog danych
./OpenAirfix-x86_64.AppImage --godot …       # Godot z obrazu (np. --path "<dane>/projekt/godot")
```

Wymagania:
- x86_64, glibc ≥ 2.34 (Ubuntu 22.04, Debian 12, Fedora 35 i nowsze);
- sterownik OpenGL 3.3;
- X11 albo XWayland.

FUSE nie jest potrzebny: środowisko uruchomieniowe AppImage typu 2 jest statyczne. Bez FUSE można też użyć `--appimage-extract-and-run`.

## Dane obok pliku (wersja przenośna)
Wszystko, co program zapisuje, trafia do katalogu **`OpenAirfix-dane/` obok pliku `.AppImage`**. Folder z obrazem i danymi można przenieść albo skopiować w całości, także na inny komputer.

| Katalog | Zawartość |
|---|---|
| `config/openairfix/launcher.json` | ustawienia launchera: katalog gry, język, grafika, wybrana gra |
| `config/godot/` | ustawienia Godota |
| `dane/godot/app_userdata/OpenAirfix/` | dane gry Classic 1.0 (`user://`): piloci, zapisy, zrzuty ekranu, dzienniki, muzyka |
| `dane/godot/app_userdata/OpenAirfix Rozszerzona/` | dane gry Rozszerzonej (osobni piloci i zapisy) |
| `cache/` | pamięć podręczna (shadery) |
| `projekt/` | projekty robocze: `classic/godot/` (Classic 1.0) i `godot/` (Rozszerzona) — kod z obrazu; zasoby skonwertowane z Twojej gry w `godot/converted` (wspólne) |

Uwagi:
- Inne miejsce na dane: zmienna `OA_DATA_DIR=/ścieżka`.
- Przy nowej wersji obrazu kod w `projekt/` jest podmieniany automatycznie (znacznik `projekt/WERSJA`). Skonwertowane zasoby, ustawienia i zapisy zostają.
- Launcher uruchamia jedną z dwóch niezależnych gier: **Classic 1.0** (wierna oryginałowi, zamrożona) albo **Rozszerzona**
  (rozwijana). Uruchamiania oryginalnej gry przez Wine nie ma (od Etapu 278).

## Budowanie
```bash
Linux/zbuduj.sh            # wszystkie etapy: narzedzia sdl cmake budowa appdir appimage
Linux/zbuduj.sh appdir appimage   # tylko nowy obraz (po zmianie skryptów)
```

Skąd biorą się składniki:
- **Narzędzia budowania** pobierane z oficjalnych wydań na GitHubie: CMake 3.31.6, Ninja 1.12.1, appimagetool, type2-runtime.
- **SDL 3.4.20** budowany statycznie (tylko wideo).
- **Godot** brany z `GODOT_BIN`. Domyślnie `../SpaceGame-Godot/Godot_v4.7.2-stable_linux.x86_64`.
- **GDExtension** brane z `godot/bin` (budowa: `tools/sync_build.sh`).

Gdzie trafiają pliki:
- pliki pośrednie: `Linux/.budowa/` albo katalog podany w `OA_BUILD_DIR`;
- wynik: `Linux/OpenAirfix-x86_64.AppImage`.

Wszystko to jest w `.gitignore`.

## Rozpowszechnianie
Obraz zbudowany lokalnie zawiera dwie rzeczy z `work/`:
- ilustracje launchera (`work/launcher_art`);
- tabelę `work/research/aircraft_types.json`.

Taki obraz jest do użytku własnego. Wersja do udostępnienia: zbuduj bez tych plików, np. w czystym klonie repozytorium.

Licencje składników: `LICENCJE.txt`, w obrazie `usr/share/licenses/openairfix/`.
