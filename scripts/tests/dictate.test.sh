#!/usr/bin/env bash
# scripts/dictate: the first press listens (a notification that stays), the second stops it and
# types whisper's words as one line without its [BLANK_AUDIO] / (noise) notes; silence types
# nothing. Stubs stand in for the microphone, whisper, wtype and notifications:
#   bash scripts/tests/dictate.test.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap '[ -f "$t/dictate.pid" ] && kill "$(cat "$t/dictate.pid")" 2>/dev/null; rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/data/whisper"
touch "$t/data/whisper/ggml-base.en.bin"
stub() { printf '#!/bin/sh\n%s\n' "$2" >"$t/bin/$1"; chmod +x "$t/bin/$1"; }
stub pw-record 'trap "exit 0" TERM; for a; do f=$a; done; echo audio >"$f"; while :; do sleep 0.05; done'
stub whisper-cli 'cat "'"$t"'/said"'
stub wtype 'shift; printf "%s" "$*" >>"'"$t"'/typed"'
stub busctl 'echo "$@" >>"'"$t"'/notes"; echo "u 7"'
d() { PATH="$t/bin:$PATH" XDG_RUNTIME_DIR="$t" XDG_DATA_HOME="$t/data" "$here/../dictate"; }

printf ' [BLANK_AUDIO]\n Hello there, (wind blowing)\n how are you?\n' >"$t/said"
d
kill -0 "$(cat "$t/dictate.pid")"
grep -q "Listening" "$t/notes"
d
[ "$(cat "$t/typed")" = "Hello there, how are you?" ] || { echo "typed: $(cat "$t/typed")"; exit 1; }
[ ! -e "$t/dictate.pid" ] && [ ! -e "$t/dictate.wav" ]
grep "Typed" "$t/notes" | grep -q " 7 " || { echo "the listening note wasn't replaced"; exit 1; }

: >"$t/typed"
printf ' [BLANK_AUDIO]\n' >"$t/said"
d
d
[ ! -s "$t/typed" ] && grep -q "Didn't catch that" "$t/notes"
echo "dictate: ok"
