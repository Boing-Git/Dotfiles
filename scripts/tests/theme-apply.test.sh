#!/usr/bin/env bash
# theme-apply.sh: quick requests collapse into the newest, none is lost, a failure is retried.
# Runs against a stub matugen (no real theming): bash scripts/tests/theme-apply.test.sh
set -u
here=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
cat >"$tmp/bin/matugen" <<'STUB'
#!/usr/bin/env bash
sleep 0.3
[ -f "$FAIL_FLAG" ] && exit 1
echo "$2" >>"$RUNS"; echo "$*" >"$ARGS"
STUB
printf '#!/bin/sh\n' >"$tmp/bin/busctl"   # no real notifications from a test
chmod +x "$tmp/bin/matugen" "$tmp/bin/busctl"
export PATH="$tmp/bin:$PATH" XDG_STATE_HOME="$tmp/state" RUNS="$tmp/runs" FAIL_FLAG="$tmp/fail" ARGS="$tmp/args" HOME="$tmp/home"

# each request is written down before the next starts: on a busy computer 5 could overtake 4
for i in 1 2 3 4 5; do
    "$here/../theme-apply.sh" "/w/$i.png" &
    for _ in $(seq 500); do grep -qsx "/w/$i.png" "$tmp/state/theme-apply/request" && break; sleep 0.01; done
done
wait
last=$(tail -n1 "$RUNS")
[ "$last" = /w/5.png ] || { echo "FAIL: newest request not applied last (got $last)"; exit 1; }
[ "$(wc -l <"$RUNS")" -lt 5 ] || { echo "FAIL: requests did not collapse ($(wc -l <"$RUNS") runs)"; exit 1; }

touch "$FAIL_FLAG"; "$here/../theme-apply.sh" /w/6.png; rm "$FAIL_FLAG"
"$here/../theme-apply.sh" /w/6.png
[ "$(tail -n1 "$RUNS")" = /w/6.png ] || { echo "FAIL: a failed request was not retried"; exit 1; }

# the choices of Settings → Theme: used when a shell names none, all or none taken, your own colour wins
t="$here/../theme-apply.sh"
fail() { echo "FAIL: $1"; exit 1; }
"$t" set scheme scheme-rainbow source 1
"$t" /w/7.png; grep -q "image /w/7.png .*-t scheme-rainbow --source-color-index 1" "$ARGS" || fail "the chosen scheme wasn't used: $(cat "$ARGS")"
"$t" set scheme scheme-neutral colour red 2>/dev/null && fail "'red' was taken for a colour"
[ "$("$t" get | head -n1)" = scheme-rainbow ] || fail "half of a refused choice was kept"
"$t" set colour "#3366ff"
"$t" /w/8.png; grep -q "color hex #3366ff .*-t scheme-rainbow" "$ARGS" || fail "your own colour wasn't used: $(cat "$ARGS")"
"$t" set colour ""
"$t" /w/8.png; grep -q "image /w/8.png" "$ARGS" || fail "back to the wallpaper's colours didn't take"

# a theme kept, not kept twice, and gone; never one that isn't yours or is in use
c="$HOME/.config/color-schemes"
mkdir -p "$c/material-you/dark" "$c/gruvbox/dark" "$c/current"; echo x >"$c/material-you/dark/quickTheme.qml"
"$t" save "My Sea!" && [ -f "$c/my-sea/dark/quickTheme.qml" ] || fail "the theme wasn't kept"
"$t" save "my sea" 2>/dev/null && fail "a theme was written over"
"$t" save "../.." 2>/dev/null && fail "a name with no letters was taken"
"$t" remove gruvbox 2>/dev/null && fail "a theme that isn't yours was removed"
ln -s "$c/my-sea/dark/quickTheme.qml" "$c/current/quickTheme.qml"
"$t" remove my-sea 2>/dev/null && fail "the theme in use was removed"
rm "$c/current/quickTheme.qml"; "$t" remove my-sea && [ ! -e "$c/my-sea" ] || fail "the theme wasn't removed"

echo "ok: $(wc -l <"$RUNS") runs for 7 requests, newest last, failure retried"
