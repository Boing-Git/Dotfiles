pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The look of the whole desktop, the same in every shell: the wallpapers there are, putting one on, and
// the presets of it all (scripts/parts/presets.py keeps them and puts them back). For the desktop's menu
// and edit mode (desktop/) and the Settings app (All shells → Presets).
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")
    readonly property string scripts: home + "/Dotfiles/scripts/"

    // ── the wallpapers ── read when something shows them
    property var wallpapers: []
    property bool listed: false     // looked for once: none is then none, not "not yet"
    function load() { lister.running = true }
    Process {
        id: lister
        command: ["sh", "-c", 'list=$(find -L "$HOME/Pictures/Wallpapers" -maxdepth 4 -type f | grep -iE "\\.(jpe?g|png|webp|hei[cf])$" | sort -f); '
            + 'printf "%s\\n" "$list" | grep -iE "\\.(hei[cf]|webp)$" | xargs -r -d "\\n" "$1/wallpaper" readable >/dev/null; printf "%s\\n" "$list"', "sh", root.scripts]
        stdout: StdioCollector { onStreamFinished: { const l = text.split("\n").filter(p => p !== ""); if (l.join() !== root.wallpapers.join()) root.wallpapers = l; root.listed = true } }
    }
    // the picture a file scripts/wallpaper drew was made from (as `wallpaper query` says it)
    function original(path) { return String(path || "").replace(/^.*\/wallpaper\/[a-z]+-[a-z]+[a-z0-9-]*\//, "/").replace(/^.*\/wallpaper-heic\//, "/").replace(/\.(heic|heif|webp)\.png$/i, ".$1") }
    function source(path) { return path ? "file://" + Shared.picture(path).split("/").map(encodeURIComponent).join("/") : "" }

    // small copies of them for the pickers, made once (reading a 4K picture for each took them seconds): `thumb` is a
    // picture's, or itself until there is one
    property var thumbs: ({})
    function thumb(path) { return thumbs[path] ? "file://" + thumbs[path] : source(path) }
    // (a moment later: its command has the new list only then)
    onWallpapersChanged: if (wallpapers.length) Qt.callLater(() => { if (shrinker.running) shrinker.again = true; else shrinker.running = true })
    Process {
        id: shrinker

        // (the list changed while it was at the one before: once more, for the new ones)
        property bool again: false
        onExited: if (again) { again = false; running = true }

        // two passes: those there are, then all of them (a line each: the copy, a tab, the picture)
        command: ["sh", "-c", 'cd "$1" 2>/dev/null || { mkdir -p "$1" && cd "$1"; }; shift; '
            + 'for all in "" yes; do for p in "$@"; do t=$(printf "%s" "$p" | md5sum | cut -c1-32).jpg; src=$p; case $p in *.[hH][eE][iI][cCfF]|*.[wW][eE][bB][pP]) src=$HEIC$p.png;; esac; '
            + '[ -n "$all" ] && ! [ "$t" -nt "$src" ] && [ -f "$src" ] && nice -n 15 magick "$src[0]" -auto-orient -resize "400x250^" -quality 85 "$t.new.jpg" 2>/dev/null && mv "$t.new.jpg" "$t"; '
            + '[ "$t" -nt "$src" ] && printf "%s/%s\t%s\n" "$PWD" "$t" "$p"; done; echo; done', "sh",
            (Quickshell.env("XDG_CACHE_HOME") || root.home + "/.cache") + "/dotfiles-wallpapers/small"].concat(root.wallpapers)
        environment: ({ HEIC: Shared.heicDir })
        stdout: SplitParser {
            property var found: ({})
            onRead: line => {
                const at = line.indexOf("\t")
                if (at > 0) { found[line.slice(at + 1)] = line.slice(0, at); return }
                root.thumbs = found
                found = {}
            }
        }
    }

    // ── how it lies on a screen of another shape ── "whole" (all of it, on itself blurred) or "crop" (it fills the
    // screen), kept by scripts/wallpaper, which shows the one that's up that way at once
    property string fit: "whole"
    function setFit(to) { if (to === fit) return; fit = to; Quickshell.execDetached([scripts + "wallpaper", "fit", to]) }
    FileView {
        id: fitFile
        path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/wallpaper/fit"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.fit = text().trim() === "crop" ? "crop" : "whole"
    }

    // puts one on, with the transition chosen in Settings → Theme, and makes its colours. A newer one
    // takes over from colours still being made (`making`)
    readonly property alias making: colours.running
    function wear(path) {
        const file = String(path).replace(/^file:\/\//, "")
        colours.running = false
        // (the picture first, and the colours made gently: they come after it, and it comes in smoothly)
        colours.command = ["sh", "-c", '"$1/wallpaper" "$2" --transition-type "$3" --transition-angle 30 --transition-step 90; exec nice -n 10 "$1/theme-apply.sh" wear "$2" ""', "sh", scripts, file, Shared.wallpaperTransition]
        colours.running = true
    }
    Process {
        id: colours
        stderr: StdioCollector { onStreamFinished: if (text.trim() !== "") console.warn("Looks.wear: " + text.trim()) }
    }

    // ── the presets ── [{ id, name, timestamp, wallpaper, … }], the newest last
    property var presets: []
    property bool before: false         // there is a look from before the last one to go back to (undo)
    readonly property bool busy: runner.running
    function save(name) { run("save", name || "") }
    function apply(p) { run("apply", p.id) }
    function remove(p) { run("remove", p.id) }
    function undo() { run("undo", "") }
    signal failed(string text)

    // one at a time, the last one asked for waiting: one cut short would leave half a look
    property var _next: null
    function run(verb, name) {
        if (runner.running) { _next = [verb, name]; return }
        runner.command = [scripts + "dotfiles", "preset", verb].concat(name === "" ? [] : [name])
        runner.running = true
    }
    Process {
        id: runner
        // (listing them first also takes in the ones Puffy and Dial-E once kept of their own)
        running: true
        command: [root.scripts + "dotfiles", "preset", "list"]
        stderr: StdioCollector { id: wrong }
        onExited: code => {
            if (code !== 0) root.failed(wrong.text.trim().split("\n").pop() || "That didn't take")
            file.reload()
            const n = root._next
            root._next = null
            if (n) root.run(n[0], n[1])
        }
    }
    FileView {
        id: file
        path: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/dotfiles-presets.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { try { const d = JSON.parse(text()); root.presets = d.presets || []; root.before = !!d.before } catch (e) {} }
    }
}
