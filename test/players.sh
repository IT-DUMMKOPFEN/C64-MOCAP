#!/bin/sh
# Alle Player jede Pose zeichnen lassen (braucht gcc, Python 3 und ACME)
set -e
cd "$(dirname "$0")/.."
sh c64/build.sh >/dev/null; node test/core.js out/prg; gcc -O2 -w -o out/frames test/frames.c
for t in bones:bones bones3:bonesn poly:poly poly2:polyn box2:polyn rand:polyn bonesp:bones join1:bonesj join3:bonesnj joinp:polyj joinp2:polynj show1:bonesj show3:bonesnj showp:polyj showp2:polynj zeilen-bones0:bones zeilen-bones1mirror:bones zeilen-poly0:poly zeilen-poly2mirror:poly zeilen-poly3:poly zeilen-poly2h:poly zeilen-poly2hmirror:poly mix:polyjx; do out/frames out/prg/${t%%:*}.prg ${LABELS:-c64/build}/${t##*:}.txt 1800 out/prg/${t%%:*}.pose; done
# Low Poly: gezeichnete Bilder mit der Vorschau vergleichen, nur einzelne Randpunkte duerfen abweichen
node test/pixels.js out/pix; for l in $(cat out/pix/list); do n=${l%%:*}; out/frames out/pix/$n.prg ${LABELS:-c64/build}/${l##*:}.txt 480 out/pix/$n.pose out/pix/$n.pix; done
