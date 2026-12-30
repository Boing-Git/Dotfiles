#!/usr/bin/env bash
# Themes every app from a wallpaper through matugen: the one way all the shells do it.
#
#   theme-apply.sh <image> [scheme] [source]     (left out: as chosen in Settings → Theme)
#     scheme  a matugen type: scheme-tonal-spot (default), scheme-expressive, scheme-vibrant, ...,
#             or scheme-auto (auto_scheme_matugen.sh picks one that suits the image)
#     source  which of the image's colours: saturation (default), less-saturation, lightness,
#             darkness, value, or 0-3 (the most common colour first)
#
# The choices of Settings → Theme, one for every shell, kept in $XDG_STATE_HOME/theme-apply. `colour` is
# one of your own (#rrggbb): the theme is made from it, whatever the wallpaper; "" is the wallpaper's.
#   theme-apply.sh get                                           scheme, source and colour, a line each
#   theme-apply.sh set [scheme X] [source X] [colour X]          choose, for the next run
#   theme-apply.sh wear <image|""> <dark|light|""> [scheme X]…   choose, make the colours (""= the wallpaper
#                                                                on screen, the mode in use), and wear them
#   theme-apply.sh save NAME | remove NAME                       Material You as it is now as a theme of
#                                                                its own (~/.config/color-schemes), or gone
#
# Never prompts (matugen 4 stops to ask for a colour without --prefer or an index, and a
# shell has no terminal), never hangs (a timeout), one run at a time with the newest
# request winning (quick wallpaper changes collapse into the last one), uses the repo's
# config (~/.config/matugen can be a stale Nix store copy), and says so when it fails: a
# notification and the log in $XDG_STATE_HOME/theme-apply/log.
#   theme-apply.sh --preview <image|#rrggbb> <source> <scheme>...
#     nothing is applied: prints "<scheme> #primary #secondary #tertiary #surface" per scheme, in the
#     desktop's current mode, or $PREVIEW_MODE (Settings' dots, the presets' pictures)
set -u

# a file matugen reads: a HEIC / HEIF / WebP as scripts/wallpaper's PNG of it
readable() { "$(dirname "$(readlink -f "$0")")/wallpaper" readable "$1"; }

# matugen's flags for a source
pick_for() { case $1 in [0-3]) echo "--source-color-index $1" ;; *) echo "--prefer $1" ;; esac; }

state="${XDG_STATE_HOME:-$HOME/.local/state}/theme-apply"
schemes=$HOME/.config/color-schemes
mode_now() { case $(readlink -f "$schemes/current/quickTheme.qml") in */light/*) echo light ;; *) echo dark ;; esac; }
die() { echo "theme-apply: $1" >&2; exit 1; }

# chosen scheme|source|colour: the one chosen, or its default
chosen() {
    local v; v=$(cat "$state/$1" 2>/dev/null)
    case $1 in scheme) echo "${v:-scheme-tonal-spot}" ;; source) echo "${v:-saturation}" ;; *) echo "$v" ;; esac
}
# choose KEY VALUE [KEY VALUE]…: all of them, or none when one can't be
choose() {
    local i a=("$@")
    [ $(($# % 2)) = 0 ] || die "a value is missing"
    for ((i = 0; i < $#; i += 2)); do
        case ${a[i]}=${a[i + 1]} in
            scheme=scheme-auto | scheme=scheme-content | scheme=scheme-expressive | scheme=scheme-fidelity | scheme=scheme-fruit-salad | \
                scheme=scheme-monochrome | scheme=scheme-neutral | scheme=scheme-rainbow | scheme=scheme-smart | scheme=scheme-tonal-spot | scheme=scheme-vibrant) ;;
            source=[0-3] | source=saturation | source=less-saturation | source=lightness | source=darkness | source=value | colour=) ;;
            colour=*) [[ ${a[i + 1]} =~ ^#[0-9a-fA-F]{6}$ ]] || die "'${a[i + 1]}' isn't a colour (#rrggbb)" ;;
            *) die "no ${a[i]} called '${a[i + 1]}'" ;;
        esac
    done
    mkdir -p "$state"
    for ((i = 0; i < $#; i += 2)); do printf '%s\n' "${a[i + 1]}" >"$state/${a[i]}"; done
}

case ${1:-} in
    get) chosen scheme; chosen source; chosen colour; exit 0 ;;
    set) shift; choose "$@"; exit 0 ;;
    wear)
        image=${2:-} mode=${3:-}
        shift 3 || die "usage: theme-apply.sh wear <image> <mode> [scheme X] [source X] [colour X]"
        choose "$@"
        [ -n "$image" ] || image=$("$(dirname "$(readlink -f "$0")")/wallpaper" query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)
        [ -f "$image" ] || [ -n "$(chosen colour)" ] || die "no wallpaper to take colours from"
        "$0" "${image:-none}" || exit 1
        exec bash "$schemes/set-theme.sh" material-you "${mode:-$(mode_now)}" >/dev/null ;;
    save | remove)
        name=$(printf %s "${2:-}" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]\+/-/g; s/^-//; s/-$//')
        [ -n "$name" ] || die "a theme needs a name (letters or numbers)"
        own=$schemes/$name
        if [ "$1" = save ]; then
            # ("current" holds the links to the scheme in use; a card called just "Theme" says nothing)
            case $name in current | theme) die "pick another name than $name" ;; esac
            [ -e "$own" ] && die "there is already a theme called $name"
            [ -f "$schemes/material-you/dark/quickTheme.qml" ] || die "there are no Material You colours to keep yet"
            rm -rf "$own.tmp" && cp -rL "$schemes/material-you" "$own.tmp" && touch "$own.tmp/.mine" && mv "$own.tmp" "$own"
        else
            # (only one made by `save`, and not the one everything wears)
            [ -f "$own/.mine" ] || die "$name isn't a theme you saved"
            case $(readlink "$schemes/current/quickTheme.qml") in */"$name"/*) die "$name is in use: pick another theme first" ;; esac
            rm -rf "$own"
        fi
        exit ;;
esac

if [ "${1:-}" = --preview ]; then
    seed=$2 source=$3 mode=${PREVIEW_MODE:-$(mode_now)} image=
    shift 3
    # the image is read once for its colour (a second), each scheme is made from that (nothing)
    if [[ $seed != "#"* ]]; then
        image=$(readable "$seed")
        peek() { timeout 10 matugen image "$image" --dry-run -j hex "$@" </dev/null 2>/dev/null; }
        # (an index past the image's colours falls back as theming does)
        seed=$({ peek $(pick_for "$source") || peek --prefer saturation; } | jq -r .colors.source_color.default.color)
    fi
    for t in "$@"; do
        # (smart picks by the image itself)
        if [ "$t" = scheme-smart ]; then [ -n "$image" ] && peek -t "$t" --prefer saturation
        else timeout 10 matugen color hex "$seed" --dry-run -j hex -t "$t" </dev/null 2>/dev/null; fi |
            jq -r --arg t "$t" --arg m "$mode" '"\($t) \(.colors.primary[$m].color) \(.colors.secondary[$m].color) \(.colors.tertiary[$m].color) \(.colors.surface_container_high[$m].color)"'
    done
    exit 0
fi

image=${1:?usage: theme-apply.sh <image> [scheme] [source]}
# one of scripts/wallpaper's drawings (`awww query` names the drawing on screen) means the picture
# it was drawn from: a black-and-white drawing would make a grey theme
w=${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper
# (and a HEIC's PNG, or a drawing of a HEIC, the HEIC)
o=
case $image in "${XDG_CACHE_HOME:-$HOME/.cache}/wallpaper-heic"/*) o=${image#"${XDG_CACHE_HOME:-$HOME/.cache}/wallpaper-heic"} ;; "$w"/*/*) o=/${image#"$w"/*/} ;; esac
case ${o,,} in *.heic.png | *.heif.png | *.webp.png) o=${o%.png} ;; esac
[ -n "$o" ] && [ -f "$o" ] && image=$o
scheme=${2:-$(chosen scheme)}
source=${3:-$(chosen source)}
config="$(dirname "$(readlink -f "$0")")/../matugen/config.toml"
# (an app's own repo has no templates, scripts/publish: your matugen's, or no colours to change)
[ -f "$config" ] || config=${XDG_CONFIG_HOME:-$HOME/.config}/matugen/config.toml
[ -f "$config" ] || exit 0
mkdir -p "$state"
log="$state/log"

notify() {
    busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications \
        org.freedesktop.Notifications Notify susssasa{sv}i \
        "Theme" 0 "palette" "$1" "$2" 0 0 6000 >/dev/null 2>&1 || true
}

# the last ~200 runs are plenty
[ -f "$log" ] && [ "$(wc -l <"$log")" -gt 2000 ] && tail -n 1000 "$log" >"$log.tmp" && mv "$log.tmp" "$log"

# a request that failed last time is tried again, even if it's the same one
[ -f "$state/failed" ] && rm -f "$state/done" "$state/failed"
# a black-and-white wallpaper (Settings → Theme, scripts/wallpaper colours bw) makes a grey
# scheme, so the shell is black and white with it; `wallpaper colours` runs this again on a change
colours=$(cat "${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper/colours" 2>/dev/null)
printf '%s\n%s\n%s\n%s\n%s\n' "$image" "$scheme" "$source" "$colours" "$(chosen colour)" >"$state/request"

# Checked outside the lock, then again inside it: a request written while another run holds
# the lock is picked up by that run after it lets go, so none is ever lost
while :; do
    [ "$(cat "$state/request")" = "$(cat "$state/done" 2>/dev/null)" ] && exit 0
    exec 9>"$state/lock"
    flock -n 9 || exit 0
    req=$(cat "$state/request")
    mapfile -t r <<<"$req"
    case ${r[2]} in
        [0-3]) pick=(--source-color-index "${r[2]}") ;;
        *) pick=(--prefer "${r[2]}") ;;
    esac

    echo "$(date -Is) ${r[0]} ${r[1]} ${r[2]} ${r[3]:-} ${r[4]:-}" >>"$log"
    type=${r[1]}
    if [ -n "${r[4]:-}" ]; then
        # (a colour of your own is no picture for these two to pick a scheme from)
        case $type in scheme-auto | scheme-smart) type=scheme-tonal-spot ;; esac
        run() { timeout 60 matugen color hex "${r[4]}" -c "$config" -t "$type" </dev/null >>"$log" 2>&1; }
    elif [ "$type" = scheme-auto ] && [ "${r[3]:-}" != bw ]; then
        run() { timeout 60 bash "$(dirname "$(readlink -f "$0")")/auto_scheme_matugen.sh" "$(readable "${r[0]}")" "$(mode_now)" </dev/null >>"$log" 2>&1; }
    else
        [ "${r[3]:-}" = bw ] && type=scheme-monochrome
        run() { timeout 60 matugen image "$(readable "${r[0]}")" -c "$config" -t "$type" "$@" </dev/null >>"$log" 2>&1; }
    fi

    # an index past the image's own colours fails ("Failed to get source color"): fall
    # back to the most vivid one instead of keeping the old colours
    if ! run "${pick[@]}" && { [ "${pick[0]}" != --source-color-index ] || ! run --prefer saturation; }; then
        echo "$(date -Is) FAILED" >>"$log"
        touch "$state/failed"
        notify "Colours not updated" "matugen failed for $(basename "${r[0]}"). Details: $log"
    fi
    printf '%s\n' "$req" >"$state/done"
    exec 9>&-
done
