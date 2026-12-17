#!/bin/bash
# OpenAirfix — budowanie przenośnego AppImage (Linux x86_64).
# Użycie: Linux/zbuduj.sh [etap…]   etapy: narzedzia sdl cmake budowa appdir appimage (domyślnie wszystkie po kolei)
# Każdy etap można powtórzyć (np. po przerwaniu budowy); wynik: Linux/OpenAirfix-x86_64.AppImage.
#
# Do obrazu trafia wyłącznie kod projektu, narzędzia i Godot — bez zasobów gry. Zasoby gracz konwertuje sam
# z własnej instalacji (launcher → Narzędzia → Konwertuj); trafiają one do katalogu danych obok pliku AppImage.
set -e
L="$(cd "$(dirname "$0")" && pwd)"
P="$(cd "$L/.." && pwd)"
B="${OA_BUILD_DIR:-$L/.budowa}"     # pliki pośrednie (nie do Git — .gitignore); OA_BUILD_DIR — inny katalog
T="$B/narzedzia"
GODOT_BIN="${GODOT_BIN:-$P/../SpaceGame-Godot/Godot_v4.8-stable_linux.x86_64}"
SDL_VER=3.4.20
export TMPDIR="${TMPDIR:-/tmp}"
export PATH="$T/cmake-3.31.6-linux-x86_64/bin:$T:$PATH"
mkdir -p "$B" "$T"

etap_narzedzia() {   # CMake, Ninja, appimagetool — oficjalne wydania z GitHuba (Kitware, ninja-build, AppImage)
  [ -x "$T/cmake-3.31.6-linux-x86_64/bin/cmake" ] || \
    curl -sSL https://github.com/Kitware/CMake/releases/download/v3.31.6/cmake-3.31.6-linux-x86_64.tar.gz | tar xz -C "$T"
  if [ ! -x "$T/ninja" ]; then
    curl -sSL -o "$TMPDIR/ninja.zip" https://github.com/ninja-build/ninja/releases/download/v1.12.1/ninja-linux.zip
    python3 -c "import zipfile,sys; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2])" "$TMPDIR/ninja.zip" "$T"
    chmod +x "$T/ninja"
  fi
  if [ ! -x "$T/appimagetool" ]; then
    curl -sSL -o "$T/appimagetool" https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage
    chmod +x "$T/appimagetool"
  fi
  if [ ! -f "$T/runtime-x86_64" ]; then   # środowisko uruchomieniowe AppImage typu 2 (statyczne, bez libfuse2 w systemie)
    curl -sSL -o "$T/runtime-x86_64" https://github.com/AppImage/type2-runtime/releases/download/continuous/runtime-x86_64
  fi
  cmake --version | head -1; ninja --version
}

etap_sdl() {   # SDL3 statycznie, tylko wideo (X11, Wayland gdy są nagłówki) — jak work/vm_setup.sh
  cd "$B"
  [ -d "SDL-release-$SDL_VER" ] || curl -sSL "https://github.com/libsdl-org/SDL/archive/refs/tags/release-$SDL_VER.tar.gz" | tar xz
  [ -f sdlb/build.ninja ] || cmake -S "SDL-release-$SDL_VER" -B sdlb -G Ninja -DCMAKE_BUILD_TYPE=Release -DSDL_SHARED=OFF \
    -DSDL_STATIC=ON -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_AUDIO=OFF -DSDL_CAMERA=OFF -DSDL_HAPTIC=OFF -DSDL_JOYSTICK=OFF \
    -DSDL_HIDAPI=OFF -DSDL_SENSOR=OFF -DSDL_GPU=OFF -DSDL_X11_XCURSOR=OFF -DSDL_X11_XDBE=OFF -DSDL_X11_XINPUT=OFF \
    -DSDL_X11_XFIXES=OFF -DSDL_X11_XRANDR=OFF -DSDL_X11_XSCRNSAVER=OFF -DSDL_X11_XSHAPE=OFF -DSDL_X11_XSYNC=OFF \
    -DSDL_X11_XTEST=OFF -DCMAKE_INSTALL_PREFIX="$B/sdl3" -DCMAKE_POSITION_INDEPENDENT_CODE=ON > "$B/sdl_cfg.log"
  ninja -C sdlb install > "$B/sdl_build.log"
  ls "$B/sdl3/lib/libSDL3.a"
}

etap_cmake() {
  cmake -S "$P" -B "$B/oa" -G Ninja -DCMAKE_BUILD_TYPE=Release -DSDL3_DIR="$B/sdl3/lib/cmake/SDL3" > "$B/oa_cfg.log"
  tail -1 "$B/oa_cfg.log"
}

etap_budowa() {   # launcher i konwertery (statyczne libstdc++)
  ninja -C "$B/oa" openairfix-launcher ccf2gltf gti2png level2godot text2json dialogue2json > "$B/oa_build.log"
  tail -1 "$B/oa_build.log"
}

# AppDir i obraz tymczasowy w katalogu budowy; gotowy plik kopiowany do Linux/
etap_appdir() {
  local A="$B/AppDir" S
  rm -rf "$A"; mkdir -p "$A/usr/bin" "$A/usr/share/openairfix/tools"
  S="$A/usr/share/openairfix"
  for t in openairfix-launcher; do cp "$B/oa/apps/launcher/$t" "$A/usr/bin/"; done
  for t in ccf2gltf gti2png level2godot text2json dialogue2json; do cp "$B/oa/tools/$t/$t" "$A/usr/bin/"; done
  cp "$GODOT_BIN" "$A/usr/bin/godot"
  cp "$P/tools/convert_skins.sh" "$S/tools/"
  cp -r "$P/third_party/fonts" "$S/fonts"
  # szablon projektu Godota (kod, sceny, shadery, GDExtension) — bez zasobów gry, bez testów i źródeł C++
  mkdir -p "$S/szablon/godot" "$S/szablon/work/research"
  (cd "$P/godot" && cp -r project.godot scripts scenes shaders tools bin assets "$S/szablon/godot/")   # Etap 289: + assets (własne modele)
  for f in icon.svg icon.png default_bus_layout.tres; do [ -f "$P/godot/$f" ] && cp "$P/godot/$f" "$S/szablon/godot/"; done
  # Etap 278: druga, niezależna gra — Classic 1.0 (zamrożona, classic/godot); zasoby wspólne (converted — dowiązanie w AppRun)
  mkdir -p "$S/szablon/classic/godot"
  (cd "$P/classic/godot" && cp -r project.godot scripts scenes shaders tools bin "$S/szablon/classic/godot/")
  for f in icon.svg icon.png default_bus_layout.tres; do [ -f "$P/classic/godot/$f" ] && cp "$P/classic/godot/$f" "$S/szablon/classic/godot/"; done
  # dane wyprowadzone z kodu gry (paski statystyk samolotów) i lokalne ilustracje launchera — tylko w obrazie lokalnym
  [ -f "$P/work/research/aircraft_types.json" ] && cp "$P/work/research/aircraft_types.json" "$S/szablon/work/research/"
  [ -d "$P/work/launcher_art" ] && cp -r "$P/work/launcher_art" "$S/szablon/work/"
  [ -d "$P/godot/voice" ] && cp -r "$P/godot/voice" "$S/szablon/godot/"   # Etap 314: dubbing (lokalnie, poza Git)
  date -u +%Y%m%d%H%M%S > "$S/szablon/WERSJA"
  cp "$L/AppRun" "$A/AppRun"; chmod +x "$A/AppRun"
  cp "$L/openairfix.desktop" "$A/"
  cp "$L/openairfix.png" "$A/openairfix.png"
  mkdir -p "$A/usr/share/licenses/openairfix"
  for f in LICENSE LICENSE.md COPYING; do [ -f "$P/$f" ] && cp "$P/$f" "$A/usr/share/licenses/openairfix/"; done
  cp "$L/LICENCJE.txt" "$A/usr/share/licenses/openairfix/"
  cp "$P/third_party/tinygltf/LICENSE" "$A/usr/share/licenses/openairfix/tinygltf-LICENSE"
  cp "$P/third_party/kaitai_runtime/LICENSE" "$A/usr/share/licenses/openairfix/kaitai-LICENSE"
  cp "$P/third_party/imgui/LICENSE.txt" "$A/usr/share/licenses/openairfix/imgui-LICENSE.txt"
  cp "$B/SDL-release-$SDL_VER/LICENSE.txt" "$A/usr/share/licenses/openairfix/SDL3-LICENSE.txt"
  cp "$P"/third_party/fonts/{OFL-*.txt,LICENSE-*.txt} "$A/usr/share/licenses/openairfix/"
  chmod -R a+rX "$A"; chmod a+x "$A/AppRun" "$A"/usr/bin/*   # obraz squashfs zachowuje uprawnienia plików
  du -sh "$A"
}

etap_appimage() {
  # appimagetool rozpakowany raz do $T/squashfs-root (bez FUSE i bez --appimage-extract-and-run w katalogu domowym)
  [ -x "$T/squashfs-root/AppRun" ] || (cd "$T" && ./appimagetool --appimage-extract > /dev/null)
  ARCH=x86_64 "$T/squashfs-root/AppRun" --runtime-file "$T/runtime-x86_64" --no-appstream \
    "$B/AppDir" "$B/OpenAirfix-x86_64.AppImage" > "$B/appimage.log" 2>&1 || { tail -20 "$B/appimage.log"; exit 1; }
  cp -f "$B/OpenAirfix-x86_64.AppImage" "$L/OpenAirfix-x86_64.AppImage"
  ls -la "$L/OpenAirfix-x86_64.AppImage"
}

etapy=("$@"); [ ${#etapy[@]} -eq 0 ] && etapy=(narzedzia sdl cmake budowa appdir appimage)
for e in "${etapy[@]}"; do echo "== $e"; "etap_$e"; done
