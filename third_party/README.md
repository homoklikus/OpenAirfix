# Biblioteki zewnętrzne

Kopie plików źródłowych, bez zmian. Budowanie nie pobiera niczego z sieci.

| Katalog | Projekt | Wersja | Licencja | Pliki |
|---|---|---|---|---|
| `kaitai_runtime/` | https://github.com/kaitai-io/kaitai_struct_cpp_stl_runtime | 0.11 (`c700987`) | MIT (`kaitai_runtime/LICENSE`) | `kaitai/*.{h,cpp}` |
| `tinygltf/` | https://github.com/syoyo/tinygltf | v2.9.6 (`2642219`) | MIT (`tinygltf/LICENSE`) | `tiny_gltf.h` |
| `tinygltf/` | nlohmann/json (dołączony do tinygltf) | 3.10.4 | MIT (nagłówek pliku) | `json.hpp` |
| `tinygltf/` | stb (dołączony do tinygltf) | stb_image_write 1.16 | public domain / MIT (nagłówek pliku) | `stb_image.h`, `stb_image_write.h` |

Licencje są zgodne z otwartym projektem (MIT/PD) i nie nakładają obowiązku copyleft.
Wymagane jest zachowanie informacji o prawach autorskich — pliki `LICENSE` i nagłówki pozostają nietknięte.

## Launcher (Etap 7)

| Katalog | Projekt | Wersja | Licencja | Pliki |
|---|---|---|---|---|
| `imgui/` | https://github.com/ocornut/imgui | v1.92.9b | MIT (`imgui/LICENSE.txt`) | rdzeń + `backends/imgui_impl_sdl3.*`, `backends/imgui_impl_sdlrenderer3.*` |
| `fonts/` | Oswald (google/fonts) | statyczne odmiany 500/600/700 wyprowadzone z `Oswald[wght].ttf` (fontTools, bez nazw zastrzeżonych w OFL) | SIL OFL 1.1 (`fonts/OFL-Oswald.txt`) | `Oswald-*.ttf` |
| `fonts/` | Barlow (google/fonts) | Regular, SemiBold | SIL OFL 1.1 (`fonts/OFL-Barlow.txt`) | `Barlow-*.ttf` |
| `fonts/` | Special Elite (google/fonts) | Regular | Apache 2.0 (`fonts/LICENSE-SpecialElite.txt`) | `SpecialElite-Regular.ttf` |

Kopie czcionek (Oswald Medium/SemiBold, Barlow, Special Elite) z licencjami są też w `godot/assets/rozszerzenie/czcionki` — używa ich menu Rozszerzonego (Etap 298).

**SDL3** (3.4.x, licencja zlib) nie jest kopiowany: pochodzi z systemu (`find_package(SDL3)`, np. pakiet deweloperski
dystrybucji) albo z własnej kompilacji wskazanej przez `SDL3_DIR`. Bez SDL3 launcher jest pomijany przy budowaniu.
