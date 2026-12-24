#!/bin/bash
# Startet die fertig gepackte App und prüft, dass sie läuft und kein Fehlerprotokoll schreibt
set -e
case "$1" in
  macOS_Apple-Silicon) A="dist/mac-arm64/C64-MOCAP.app/Contents/MacOS/C64-MOCAP" ;;
  macOS_Intel) A="dist/mac/C64-MOCAP.app/Contents/MacOS/C64-MOCAP"; file "$A" | grep x86_64; arch -x86_64 true 2>/dev/null || { echo "Rosetta fehlt, nur Signatur geprüft"; codesign --verify --deep --strict dist/mac/C64-MOCAP.app; exit 0; } ;;
  Windows) A="dist/win-unpacked/C64-MOCAP.exe" ;;
  Linux) A="xvfb-run -a dist/linux-unpacked/c64-mocap" ;;
esac
U="$PWD/out/userdata"; rm -rf "$U"; mkdir -p "$U"
[ "$1" = Windows ] && UD="$(cygpath -w "$U")" || UD="$U"
$A --user-data-dir="$UD" > out/package.txt 2>&1 & P=$!
sleep 25
if ! kill -0 $P 2>/dev/null; then echo "App ist nicht gestartet"; cat out/package.txt; exit 1; fi
kill $P 2>/dev/null || true
ls "$U" | head -30
[ -n "$(ls "$U")" ] || { echo "App hat kein Profil angelegt"; exit 1; }
if [ -f "$U/error.log" ]; then echo "Fehlerprotokoll:"; cat "$U/error.log"; exit 1; fi
echo "gepackte App läuft"
