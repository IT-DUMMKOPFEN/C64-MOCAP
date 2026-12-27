#!/bin/sh
# Alle Player jede Pose zeichnen lassen (braucht gcc, Python 3 und ACME)
set -e
cd "$(dirname "$0")/.."
sh c64/build.sh >/dev/null; node test/core.js out/prg; gcc -O2 -w -o out/frames test/frames.c
for t in bones:bones bones3:bonesn poly:poly poly2:polyn box2:polyn rand:polyn bonesp:bones join1:bonesj join3:bonesnj joinp:polyj joinp2:polynj show1:bonesj show3:bonesnj showp:polyj showp2:polynj zeilen-bones0:bones zeilen-bones1mirror:bones zeilen-poly0:poly zeilen-poly2mirror:poly; do out/frames out/prg/${t%%:*}.prg ${LABELS:-c64/build}/${t##*:}.txt 1800 out/prg/${t%%:*}.pose; done
