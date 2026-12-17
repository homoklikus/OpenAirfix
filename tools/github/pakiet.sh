#!/bin/bash
# Etap 297: paczka plików do repozytorium GitHub (homoklikus/OpenAirfix) — to samo, co wyklucza .gitignore:
# bez zasobów gry i danych z nich wyprowadzonych, bez plików budowania, kopii zapasowych i AppImage.
# Wynik: work/github/oa_repo.tgz (work/ jest poza Gitem). Użycie: bash tools/github/pakiet.sh
set -e
R=$(cd "$(dirname "$0")/../.." && pwd)
mkdir -p "$R/work/github"
T=$(mktemp)
cd "$R"
tar --exclude='./work' --exclude='_to_delete' --exclude='./build' --exclude='./build-*' \
    --exclude='OpenAirfix-dane' --exclude='./Referencje' --exclude='./Linux/.budowa' --exclude='*.AppImage' \
    --exclude='./Wydania/*/*.tar.gz' --exclude='./godot/converted' --exclude='./classic/godot/converted' \
    --exclude='./godot/.godot' --exclude='./classic/godot/.godot' --exclude='*.so' --exclude='*.dll' \
    --exclude='./third_party/godot-cpp' --exclude='./tools/e[0-9]*' --exclude='./tools/docs_review_pre' \
    --exclude='__pycache__' --exclude='*.pyc' --exclude='./godot/tests/_mcp_*' --exclude='./godot/tests/_e29*' \
    --exclude='./godot/override.cfg' --exclude='./godot/voice' --exclude='*.orig' --exclude='*.rej' -czf "$T" .
cp "$T" "$R/work/github/oa_repo.tgz"
rm -f "$T"
ls -la "$R/work/github/oa_repo.tgz"
