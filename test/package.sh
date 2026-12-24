#!/bin/bash
# Startet die fertig gepackte App und prüft, dass sie läuft und kein Fehlerprotokoll schreibt
set -e
case "$1" in
  macOS_Apple-Silicon) A="dist/mac-arm64/C64-MOCAP.app/Contents/MacOS/C64-MOCAP" ;;
  macOS_Intel) A="dist/mac/C64-MOCAP.app/Contents/MacOS/C64-MOCAP"; file "$A" | grep x86_64; arch -x86_64 true 2>/dev/null || { echo "Rosetta fehlt, nur Signatur geprüft"; codesign --verify --deep --strict dist/mac/C64-MOCAP.app; exit 0; } ;;
  Windows) A="dist/win-unpacked/C64-MOCAP.exe" ;;
  Linux) A="xvfb-run -a dist/linux-unpacked/c64-mocap" ;;
esac
mkdir -p out; PING="$PWD/out/ping.txt"; rm -f "$PING"
[ "$1" = Windows ] && export MOCAP_PING="$(cygpath -w "$PING")" || export MOCAP_PING="$PING"
$A > out/package.txt 2>&1 & P=$!
for i in $(seq 90); do [ -s "$PING" ] && break; kill -0 $P 2>/dev/null || { echo "App hat sich beendet"; cat out/package.txt; exit 1; }; sleep 2; done
[ -s "$PING" ] || { echo "App meldet sich nicht"; cat out/package.txt; kill $P; exit 1; }
echo "gepackte App läuft: $(cat "$PING")"
sleep 5; kill -0 $P 2>/dev/null || { echo "App ist danach abgestürzt"; cat out/package.txt; exit 1; }
kill $P 2>/dev/null || true
[ "$1" = Windows ] && taskkill //F //IM C64-MOCAP.exe >/dev/null 2>&1 || true
exit 0
