pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The theme's colours (matugen's M3 roles, by the names every shell uses), read from the scheme
// set-theme.sh links in and read again when it changes: a wallpaper, a preset or a light / dark switch recolours
// what's on screen where it stands. Nothing is loaded again for it, so nothing closes, jumps or flashes.
// set-theme.sh also asks for it (`theme reload`, answered in each shell.qml). Dial-E's, Droplet's, Spotlight's
// and the Settings app's Colors.qml link here (Puffy's is theme/Theme.qml). The values below only show until the
// file is read.
Singleton {
    id: root

    function withAlpha(c, alpha) { const col = Qt.color(c); return Qt.rgba(col.r, col.g, col.b, alpha) }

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

    // the ink to write with on a colour: the scheme's own for it, unless it's too close to read (a fixed scheme's
    // containers can be); then the plainer of the two that stand out
    function light(c) { const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4); return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b) }
    function apart(a, b) { const x = light(a) + 0.05, y = light(b) + 0.05; return x > y ? x / y : y / x }
    function ink(on, back) { return apart(on, back) >= 4 ? on : apart(on_surface, back) > apart(surface, back) ? on_surface : surface }

    // which scheme, and light or dark: where the link points (<scheme>/<dark | light>/quickTheme.qml)
    property string scheme: "material-you"
    property string mode: "dark"
    // the other colours of this scheme, for the whole desktop
    function setMode(to) {
        mode = to   // (the switch answers at once; the link says so again when it's done)
        Quickshell.execDetached(["bash", "-c", 'exec bash "$HOME/.config/color-schemes/set-theme.sh" "$1" "$2"', "set-theme", scheme, to])
    }

    // the file again: a moment later, so one still being written isn't read half-done
    function reload() { settle.restart() }
    Timer { id: settle; interval: 150; onTriggered: { file.reload(); link.running = true } }

    function apply(text) {
        const found = {}, re = /property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"/g
        let m
        while ((m = re.exec(text)) !== null) found[m[1]] = m[2]
        // (caught mid-write it has fewer than a scheme's 50)
        if (Object.keys(found).length < 40) return false
        for (const name in found) if (name in root) root[name] = found[name]
        return true
    }
    Component.onCompleted: apply(file.text())

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/color-schemes/current/quickTheme.qml"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: root.reload()
        property int retries: 0
        onLoaded: {
            if (root.apply(text())) retries = 0
            else if (retries++ < 10) root.reload()
        }
    }
    // another scheme, or light and dark: set-theme.sh points the link elsewhere, which the file it led to doesn't
    // tell, and says so here
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-theme"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); root.reload() }
    }
    Process {
        id: link
        running: true
        command: ["readlink", "-f", file.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/([^\/]+)\/(dark|light)\/quickTheme\.qml$/)
                if (m) { root.scheme = m[1]; root.mode = m[2] }
            }
        }
    }
}
