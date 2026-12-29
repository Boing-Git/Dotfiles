pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The theme's colours (matugen's M3 roles, by the names every shell uses), read from the scheme
// set-theme.sh links in and read again when it changes: a wallpaper or light / dark switch recolours
// Spotlight where it stands, so the bar stays open while you try wallpapers. set-theme.sh also asks for it
// (`theme reload`, answered in shell.qml). The values below only show until the file is read.
Singleton {
    id: root

    property color error: "#ffb4ab"
    property color error_container: "#93000a"
    property color on_error: "#690005"
    property color on_error_container: "#ffdad6"
    property color primary: "#d0bcff"
    property color on_primary: "#381e72"
    property color primary_container: "#4f378b"
    property color on_primary_container: "#eaddff"
    property color secondary: "#ccc2dc"
    property color secondary_container: "#4a4458"
    property color on_secondary_container: "#e8def8"
    property color tertiary: "#efb8c8"
    property color on_tertiary: "#492532"
    property color tertiary_container: "#633b48"
    property color on_tertiary_container: "#ffd8e4"
    property color surface: "#141218"
    property color surface_container_lowest: "#0f0d13"
    property color surface_container: "#211f26"
    property color surface_container_high: "#2b2930"
    property color surface_container_highest: "#36343b"
    property color on_surface: "#e6e0e9"
    property color on_surface_variant: "#cac4d0"
    property color outline: "#938f99"
    property color outline_variant: "#49454f"
    property color scrim: "#000000"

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
