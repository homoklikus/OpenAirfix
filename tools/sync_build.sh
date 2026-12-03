#!/bin/bash
# Etap 45: build przyrostowy (build_inc.sh) zamiast pełnego build.sh, który na 2 rdzeniach przekraczał limit czasu
# wywołania i zostawiał niekompletne obiekty.
P=$HOME/mnt/OpenAirfix
# pliki tymczasowe kompilatora na / (wolumen /sessions bywa pełny)
export TMPDIR=/tmp
for f in $P/godot/extension/src/*.cpp $P/godot/extension/src/*.h; do cmp -s "$f" ~/gxb/pk/src/godot/extension/src/$(basename "$f") || cp "$f" ~/gxb/pk/src/godot/extension/src/; done
for f in $P/libs/oaformats/src/*.cpp; do cmp -s "$f" ~/gxb/pk/src/libs/oaformats/src/$(basename "$f") || cp "$f" ~/gxb/pk/src/libs/oaformats/src/; done
for f in $P/libs/oaformats/include/openairfix/formats/*.hpp; do cmp -s "$f" ~/gxb/pk/src/libs/oaformats/include/openairfix/formats/$(basename "$f") || cp "$f" ~/gxb/pk/src/libs/oaformats/include/openairfix/formats/; done
cd ~/gxb/pk && bash build_inc.sh > build.log 2>&1; tail -1 build.log; grep -m5 "error" build.log
cp ~/gxb/pk/libopenairfix.linux.template_debug.x86_64.so $P/godot/bin/
