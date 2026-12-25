pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The theme's colours (matugen's M3 roles), read from the scheme set-theme.sh links in
// (~/.config/color-schemes/current/quickTheme.qml) and read again whenever it changes, so a theme
// or light / dark switch recolours Puffy where it stands: no restart, nothing closes.
// set-theme.sh also asks for it (scripts/shell ipc call theme reload); the values below are only
// what shows until the file is read.
Singleton {
    id: theme

    function withAlpha(hexString, alpha) {
        let col = Qt.color(hexString);
        return Qt.rgba(col.r, col.g, col.b, alpha);
    }

    // the scheme's file again (it's re-linked or rewritten): after a moment, so a file still
    // being written isn't read half-done
    function reload() { settle.restart() }

    // which scheme and mode are in use: where the link points (<scheme>/<dark | light>/...), the
    // one place that knows, so Settings' Light / Dark and the switchers never disagree with it
    property string scheme: "material-you"
    property string mode: "dark"
    // the other colours in this scheme, with Puffy recoloured in place (set-theme.sh asks it to)
    function setMode(mode_) {
        Quickshell.execDetached(["bash", "-c", 'exec bash "$HOME/.config/color-schemes/set-theme.sh" "$1" "$2"', "set-theme", theme.scheme, mode_]);
    }

    property color background: "#1a110f"
    property color error: "#ffb4ab"
    property color error_container: "#93000a"
    property color inverse_on_surface: "#392e2c"
    property color inverse_primary: "#904b3b"
    property color inverse_surface: "#f1dfdb"
    property color on_background: "#f1dfdb"
    property color on_error: "#690005"
    property color on_error_container: "#ffdad6"
    property color on_primary: "#561f12"
    property color on_primary_container: "#ffdad2"
    property color on_primary_fixed: "#3a0a02"
    property color on_primary_fixed_variant: "#723425"
    property color on_secondary: "#442a23"
    property color on_secondary_container: "#ffdad2"
    property color on_secondary_fixed: "#2c1510"
    property color on_secondary_fixed_variant: "#5d3f38"
    property color on_surface: "#f1dfdb"
    property color on_surface_variant: "#d8c2bd"
    property color on_tertiary: "#3c2f04"
    property color on_tertiary_container: "#f8e1a6"
    property color on_tertiary_fixed: "#241a00"
    property color on_tertiary_fixed_variant: "#544519"
    property color outline: "#a08c88"
    property color outline_variant: "#534340"
    property color primary: "#ffb4a3"
    property color primary_container: "#723425"
    property color primary_fixed: "#ffdad2"
    property color primary_fixed_dim: "#ffb4a3"
    property color scrim: "#000000"
    property color secondary: "#e7bdb3"
    property color secondary_container: "#5d3f38"
    property color secondary_fixed: "#ffdad2"
    property color secondary_fixed_dim: "#e7bdb3"
    property color shadow: "#000000"
    property color source_color: "#db775f"
    property color surface: "#1a110f"
    property color surface_bright: "#423734"
    property color surface_container: "#271d1b"
    property color surface_container_high: "#322825"
    property color surface_container_highest: "#3d3230"
    property color surface_container_low: "#231917"
    property color surface_container_lowest: "#140c0a"
    property color surface_dim: "#1a110f"
    property color surface_tint: "#ffb4a3"
    property color surface_variant: "#534340"
    property color tertiary: "#dac58c"
    property color tertiary_container: "#544519"
    property color tertiary_fixed: "#f8e1a6"
    property color tertiary_fixed_dim: "#dac58c"

    // ── the parts inside the panels ── one of them (a tile, a track, a search bar: see-through as Inner component
    // opacity has it, or `solid`), a picked one (the current card, a tile that's on), and the words on a picked one. In black
    // and white (Settings app → Puffy → Theme → Inner component colours) all are one ink, as Dial-E's Glass tiles:
    // washes of it, and what's picked in solid ink. The panels themselves, and red, keep the scheme's colours
    readonly property bool mono: Vars.componentColors === "mono"
    onMonoChanged: paint()
    function part(color, solid) {
        if (!mono)
            return solid ? color : Vars.tColor(color, Vars.componentOpacity);
        // as much ink as is in the part's grey (0.55: what the opacity starts at)
        const much = (color.r - on_primary.r) / ((primary.r - on_primary.r) || 1);
        return Qt.rgba(primary.r, primary.g, primary.b, Math.max(0, Math.min(1, much * (Vars.isTranslucent() ? Vars.componentOpacity / 0.55 : 1))));
    }
    function picked(color) { return Vars.tColorSelected(mono ? primary : color); }
    function onPicked(color) { return mono ? on_primary : color; }

    // the scheme's roles, or with its greys over them: how much ink is in each, white where its words are light
    // and near-black where they're dark, on the opposite
    property var _roles: ({})
    readonly property var _ink: ({
        primary: 1, secondary: 1, tertiary: 1, on_primary: 0, on_secondary: 0, on_tertiary: 0,
        primary_container: 0.2, secondary_container: 0.2, tertiary_container: 0.2,
        on_primary_container: 1, on_secondary_container: 1, on_tertiary_container: 1,
        surface_container_low: 0.08, surface_container: 0.12, surface_container_high: 0.12, surface_container_highest: 0.2, surface_variant: 0.2,
        on_surface: 1, on_background: 1, on_surface_variant: 0.8, outline: 0.6, outline_variant: 0.28
    })
    function paint() {
        for (const name in _roles)
            if (name in theme)
                theme[name] = _roles[name];
        if (!mono)
            return;
        const back = on_surface.hslLightness > 0.5 ? 0 : 1, ink = back ? [0.08, 0.08, 0.09] : [1, 1, 1];
        for (const name in _ink) {
            const c = ink.map(v => back + (v - back) * _ink[name]);
            theme[name] = Qt.rgba(c[0], c[1], c[2], 1);
        }
        // (the mascots' eyes stay eyes)
        primary_fixed = "white";
        on_primary_fixed = "black";
    }

    // the roles found in a scheme's file; false (nothing changed) for a file caught mid-write,
    // which has fewer than a scheme's 50
    function apply(text) {
        const found = {};
        const re = /property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"/g;
        let m;
        while ((m = re.exec(text)) !== null)
            found[m[1]] = m[2];
        if (Object.keys(found).length < 40)
            return false;
        _roles = found;
        paint();
        return true;
    }

    // read before the first frame (blockLoading), so Puffy never shows other colours first
    Component.onCompleted: apply(file.text())

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/color-schemes/current/quickTheme.qml"
        blockLoading: true
        watchChanges: true
        onFileChanged: theme.reload()
        // (a file still caught mid-write is read again, up to ten times)
        property int retries: 0
        onLoaded: {
            if (theme.apply(text()))
                retries = 0;
            else if (retries++ < 10)
                theme.reload();
        }
    }

    // A wallpaper's colours (matugen; "scheme-auto" picks the scheme from the picture), then linked
    // in for a mode (set-theme.sh, which has Puffy read them). image "" is the wallpaper on screen
    // (the picture, not its effect's drawing: scripts/wallpaper query). A newer request replaces one still running
    readonly property bool generating: generator.running
    function fromWallpaper(image, scheme, mode_) {
        generator.running = false;
        generator.command = ["bash", "-c",
            'img=$("$HOME/Dotfiles/scripts/wallpaper" query 2>/dev/null | sed -n "s/.*image: //p" | head -n1); [ -n "$1" ] && img=$1; ' +
            '[ -f "$img" ] || { echo "no wallpaper to take colours from" >&2; exit 1; }; ' +
            'case $2 in scheme-auto|auto) bash "$HOME/Dotfiles/scripts/auto_scheme_matugen.sh" "$("$HOME/Dotfiles/scripts/wallpaper" readable "$img")" "$3" >/dev/null ;; ' +
            '*) bash "$HOME/Dotfiles/scripts/theme-apply.sh" "$img" "$2" saturation ;; esac && ' +
            'exec bash "$HOME/.config/color-schemes/set-theme.sh" material-you "$3" >/dev/null',
            "theme", String(image || "").replace(/^file:\/\//, ""), scheme || "scheme-tonal-spot", mode_ || theme.mode];
        generator.running = true;
    }

    Process {
        id: generator
        stderr: StdioCollector {
            onStreamFinished: if (text.trim() !== "") console.warn("Theme.fromWallpaper: " + text.trim())
        }
    }

    Timer {
        id: settle
        interval: 150
        onTriggered: {
            file.reload();
            linkProc.running = true;
        }
    }

    Process {
        id: linkProc
        running: true
        command: ["readlink", "-f", file.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/([^\/]+)\/(dark|light)\/quickTheme\.qml$/);
                if (m) {
                    theme.scheme = m[1];
                    theme.mode = m[2];
                }
            }
        }
    }

    IpcHandler {
        target: "theme"
        function reload(): void { theme.reload() }
    }
}
