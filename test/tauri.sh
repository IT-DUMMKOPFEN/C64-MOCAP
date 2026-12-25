#!/bin/bash
# Selbsttest der App: test/tauri.sh <Programm, gebaut mit --features selftest>, Ergebnis in out/tauri
R="$(cd "$(dirname "$0")/.." && pwd)"; command -v cygpath >/dev/null && R="$(cygpath -m "$R")"; export MOCAP_OUT="$R/out/tauri"; rm -rf "$MOCAP_OUT"; mkdir -p "$MOCAP_OUT"
{ echo "window.MOCAP_TESTROOT='$R';window.MOCAP_TESTOUT='$MOCAP_OUT';"; cat "$R/test/tauri.js"; } > "$MOCAP_OUT/run.js"; export MOCAP_TESTJS="$MOCAP_OUT/run.js"
"$1" > "$MOCAP_OUT/test.log" 2>&1 & P=$!; seen=""
for i in $(seq 1500); do kill -0 $P 2>/dev/null || break; for n in haupt join; do if grep -q "BILD $n" "$MOCAP_OUT/test.log" && [[ "$seen" != *$n* ]]; then seen="$seen $n"; sleep 1; if command -v screencapture >/dev/null; then screencapture -x "$MOCAP_OUT/$n.png"; elif command -v import >/dev/null; then import -window root "$MOCAP_OUT/$n.png"; fi; fi; done; sleep 1; done
kill -0 $P 2>/dev/null && { echo "Zeit überschritten"; kill $P; cat "$MOCAP_OUT/test.log"; tail -n 4 "$MOCAP_OUT/test.log" | sed "s/^/::error::/"; exit 1; }
wait $P; C=$?; cat "$MOCAP_OUT/test.log"; [ -n "$CI" ] && { [ $C = 0 ] || echo "::error::Ende $C"; grep "^FEHLER\|^Meldung" "$MOCAP_OUT/test.log" | head -8 | sed "s/^/::error::/"; }; [ $C = 0 ] && ! grep -q "^FEHLER" "$MOCAP_OUT/test.log"
