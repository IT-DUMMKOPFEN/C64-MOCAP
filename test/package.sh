#!/bin/bash
# Startet die fertige App und prüft, dass sie läuft, nichts ins Fehlerprotokoll schreibt und kein Selbsttest mehr darin steckt: test/package.sh <Programm>
A="$1"; D="com.none"; mkdir -p out/tauri
case "$(uname)" in Darwin) D="$HOME/Library/Application Support" ;; Linux) D="${XDG_DATA_HOME:-$HOME/.local/share}" ;; *) D="$(cygpath "$APPDATA")" ;; esac
E="$D/de.it-dummkopfen.c64mocap/error.log"; rm -f "$E"
if grep -a -q MOCAP_TESTJS "$A"; then echo "Selbsttest steckt noch in der App"; exit 1; fi
"$A" > out/tauri/package.log 2>&1 & P=$!; sleep 20
kill -0 $P 2>/dev/null || { echo "App hat sich beendet"; cat out/tauri/package.log; exit 1; }
command -v screencapture >/dev/null && screencapture -x out/tauri/fertig.png; command -v import >/dev/null && [ -n "$DISPLAY" ] && import -window root out/tauri/fertig.png
kill $P; wait $P 2>/dev/null
if [ -s "$E" ]; then echo "Fehlerprotokoll:"; cat "$E"; exit 1; fi
echo "fertige App läuft"; exit 0
