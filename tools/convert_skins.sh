#!/bin/bash
# Etap 75: tekstury kamuflaży samolotów (Graphics\Models\<typ>\<kamuflaż>\*.gti) → PNG w
# godot/converted/aircraft/skins/<typ>/<kamuflaż>/ (lokalnie, nie do Git; katalog Textures = domyślny kamuflaż,
# jego tekstury ma już ccf2gltf). Użycie: tools/convert_skins.sh "<katalog gry>" [gti2png]
set -e
GAME="$1"; G2P="${2:-work/bin/gti2png}"
OUT=godot/converted/aircraft/skins
mkdir -p "$OUT"; touch "$OUT/.gdignore"
for t in AcMustang AcHurricane AcSpitfire AcDauntless AcTyphoon AcHellcat AcBlackWidow AcStuka AcBf109 AcFw190 \
         AcFiatG50 AcZero AcKomet AcMe262; do
  TMP=$(mktemp -d)
  "$G2P" --game "$GAME" --batch "Graphics\\Models\\$t" --recursive --out-dir "$TMP/" > /dev/null
  for d in "$TMP"/*/; do
    n=$(basename "$d"); [ "$n" = "Textures" ] && continue
    mkdir -p "$OUT/$t/$n"; cp "$d"/*.png "$OUT/$t/$n/"
  done
  echo "$t: $(ls "$OUT/$t" | tr '\n' ' ')"
done
