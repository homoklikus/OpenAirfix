#!/bin/bash
# Build przyrostowy (Etap 45): kompiluje tylko obiekty starsze od źródła (lub od nagłówków rozszerzenia),
# do pliku tymczasowego, potem mv — przerwany build nie zostawia uszkodzonych .o. Na końcu linkowanie.
set -e
cd "$(dirname "$0")"; mkdir -p obj
HDR_NEWEST=$(find src/godot/extension/src src/libs/oaformats/include -name '*.h*' -printf '%T@\n' 2>/dev/null | sort -n | tail -1)
n=0
while IFS= read -r line; do
  o=$(echo "$line" | grep -o -- '-o [^ ]*' | cut -d' ' -f2)
  c=$(echo "$line" | grep -o -- '-c [^ ]*' | cut -d' ' -f2)
  need=0
  [ -f "$o" ] || need=1
  if [ $need = 0 ] && [ "$c" -nt "$o" ]; then need=1; fi
  if [ $need = 0 ] && case "$c" in src/godot/extension/*|src/libs/oaformats/*) true;; *) false;; esac; then
    ot=$(stat -c %Y "$o"); if [ "${HDR_NEWEST%.*}" -gt "$ot" ]; then need=1; fi
  fi
  if [ $need = 1 ]; then
    tmp="$o.tmp.o"
    sh -c "$(echo "$line" | sed "s# -o $o # -o $tmp #")"
    mv "$tmp" "$o"; n=$((n+1)); echo "skompilowano $c"
  fi
done < cmds.txt
L=$(grep '^g++ -fPIC -O3 -static' build.sh)
sh -c "$L"
echo "BUILD_OK ($n plików)"
