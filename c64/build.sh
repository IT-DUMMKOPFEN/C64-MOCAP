#!/bin/sh
# Alle Player erzeugen und mit ACME uebersetzen. Quelle ist bones.asm, der Rest entsteht daraus.
# Build all players with ACME. The source is bones.asm, the others are derived from it.
set -e
cd "$(dirname "$0")"
mkdir -p build ../src/c64
cp bones.asm build/
python3 genpoly.py; python3 genmulti.py; python3 gensid.py; python3 gendbl.py; python3 genjoin.py; python3 genmix.py; python3 english.py --streng; python3 doc.py
for n in bones poly bonesn polyn bonesj polyj bonesnj polynj polyjx polynjx; do
  acme -f cbm -o ../src/c64/$n.bin -l build/$n.txt ../src/c64/$n.asm
  acme -f cbm -o build/$n.en.bin ../src/c64/$n.en.asm
  cmp ../src/c64/$n.bin build/$n.en.bin
done
ls -l ../src/c64/*.bin
