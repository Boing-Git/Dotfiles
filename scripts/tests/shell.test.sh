#!/usr/bin/env bash
# scripts/shell leaves one shell running: when what asked for the switch is closed halfway, when two
# switches come at once, and when the old one hangs. Nothing real is touched: a stand-in for qs keeps
# its "shells" (sleeps) in a temporary folder. Run: bash scripts/tests/shell.test.sh
set -u
repo=$(cd "$(dirname "$0")/../.." && pwd)
d=$(mktemp -d)
trap 'for p in "$d"/up/*; do [ -e "$p" ] && kill -9 "$(basename "$p")" 2>/dev/null; done; rm -rf "$d"' EXIT
mkdir -p "$d/bin" "$d/up" "$d/state"
cat > "$d/bin/qs" <<'QS'
#!/usr/bin/env bash
frozen() { grep -q "/${HANGS:-none}\$" "$UP/$1" 2>/dev/null && exec sleep 60; }
case "$1" in
    -d) [ -z "${DOTFILES_SHELL_OWN:-}" ] || touch "$UP/../leaked"; sleep 300 >/dev/null 2>&1 & echo "$3" > "$UP/$!"; sleep 0.3 ;;
    list) for p in "$UP"/*; do [ -e "$p" ] || continue; n=$(basename "$p"); kill -0 "$n" 2>/dev/null || { rm -f "$p"; continue; }
              printf 'Instance x%s:\n  Process ID: %s\n  Config path: %s/shell.qml\n' "$n" "$n" "$(cat "$p")"; done ;;
    # (a frozen shell: qs waits for its answer, for ever)
    kill) frozen "${3#x}"; kill "${3#x}" ;;
    ipc) frozen "${3#x}"; [ "$4" = show ] ;;
esac
QS
for c in busctl hyprctl; do printf '#!/bin/sh\n' > "$d/bin/$c"; done
chmod +x "$d/bin/"*
export UP=$d/up PATH=$d/bin:$PATH XDG_STATE_HOME=$d/state XDG_RUNTIME_DIR=$d
unset HYPRLAND_INSTANCE_SIGNATURE DOTFILES_SHELL_OWN
shell=$repo/scripts/shell
only() { # WHAT NAME: only NAME runs, and it is the chosen one
    local up; up=$("$shell" list | grep -F ' *' | cut -d' ' -f1 | tr '\n' ' ')
    [ "$up" = "$2 " ] && [ "$(cat "$d/state/dotfiles-shell")" = "$2" ] && [ "$(qs list --all | grep -c '^Instance')" = 1 ] && return
    echo "FAIL $1: running: $up, chosen: $(cat "$d/state/dotfiles-shell")"; exit 1
}
"$shell" switch puffy; only "a switch" puffy

# the Settings window closed as soon as the new one is up
"$shell" switch spotlight & asked=$!
for _ in $(seq 50); do grep -qs "/spotlight$" "$d"/up/* && break; sleep 0.05; done
kill "$asked"; wait "$asked" 2>/dev/null
flock "$d/dotfiles-shell.lock" true; only "closed halfway" spotlight

# two at once: the last one asked for stays
"$shell" switch droplet & sleep 0.4; "$shell" switch dial-e & wait; only "two at once" dial-e

# the old one frozen: Dial-E, then Puffy (which is also asked whether it is locked)
HANGS=quickshell "$shell" switch puffy; only "a frozen Dial-E" puffy
HANGS=puffy "$shell" switch droplet; only "a frozen Puffy" droplet

# a second copy of the same one
qs -d -p "$repo/droplet"; "$shell" start; only "two copies" droplet
[ ! -e "$d/leaked" ] || { echo "FAIL: the new shell carries the switch's own mark"; exit 1; }
echo "ok: one shell, whatever happens to the switch"
