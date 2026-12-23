import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// The theme every shell and app wears: a colour scheme (~/.config/color-schemes: Material You is
// made from the wallpaper) in light or dark, set through omniformis (theme set <name> <mode>).
// Each scheme is a card with its own colours, read from its quickTheme.qml. And the wallpaper's
// effect and colours (scripts/wallpaper effect | colours: a drawing of the picture, in its own
// colours or in black and white, which turns the theme grey too).
Page {
    id: page
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string dir: Quickshell.env("HOME") + "/.config/color-schemes"
    property var schemes: []
    property string current: ""
    property string mode: "dark"
    property string effect: "none"
    property string colours: "picture"
    signal failed(string text)

    function setScheme(name, m) {
        current = name
        mode = m
        if (dry) { console.info("settings (dry): omniformis theme set " + name + " " + m); return }
        // no pipe of ours reaches set-theme.sh: once this Process is done (or the app reloads with the
        // new colours), its next echo would die of SIGPIPE halfway through the switch
        setter.command = ["sh", "-c", 'bin="$HOME/.local/bin/omniformis"; [ -x "$bin" ] || bin=omniformis; exec setsid "$bin" theme set "$1" "$2" </dev/null >/dev/null 2>&1', "sh", name, m]
        setter.running = true
    }

    Process {
        running: true
        // the schemes (a folder with a dark or light quickTheme.qml), then "@" and the one in use
        command: ["sh", "-c", 'cd "$1" || exit 1; for d in */; do d=${d%/}; [ "$d" = current ] && continue; [ -f "$d/dark/quickTheme.qml" ] || [ -f "$d/light/quickTheme.qml" ] || continue; echo "$d"; done; echo "@$(readlink current/quickTheme.qml)"', "sh", page.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                page.schemes = lines.filter(l => l && l[0] !== "@")
                const cur = (lines.find(l => l[0] === "@") || "").slice(1).split("/")
                if (cur.length >= 3) { page.current = cur[cur.length - 3]; page.mode = cur[cur.length - 2] }
            }
        }
    }
    readonly property string wallpaperScript: Quickshell.shellDir + "/../../scripts/wallpaper"
    Process {
        running: true
        // the effect, then the colours
        command: ["sh", "-c", '"$0" effect && "$0" colours', page.wallpaperScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n")
                if (l.length === 2) { page.effect = l[0]; page.colours = l[1] }
            }
        }
    }
    // kind: "effect" or "colours"
    function setWallpaper(kind, value) {
        page[kind] = value
        if (dry) { console.info("settings (dry): wallpaper " + kind + " " + value); return }
        setter.command = [wallpaperScript, kind, value]
        setter.running = true
    }
    Process {
        id: setter
        stderr: StdioCollector { id: err }
        onExited: code => { if (code !== 0) page.failed(err.text.trim().split("\n")[0] || "The theme didn't change") }
    }

    Heading { text: "Mode" }
    ButtonGroup {
        model: [{ id: "light", label: "Light", icon: "light_mode" }, { id: "dark", label: "Dark", icon: "dark_mode" }]
        current: page.mode
        onPicked: id => { if (id !== page.mode && page.current) page.setScheme(page.current, id) }
    }

    Heading { text: "Colour scheme" }
    Flow {
        Layout.fillWidth: true
        spacing: 12
        Repeater {
            model: page.schemes
            // a filled card: the scheme's name and its colours; the one in use outlined in primary
            Rectangle {
                id: card
                required property string modelData
                readonly property bool on: page.current === modelData
                property var colours: ({})
                width: 200
                height: 132
                radius: Look.card
                color: Colors.surface_container_highest
                border.width: on ? 2 : 0
                border.color: Colors.primary
                function pick() { if (!card.on) page.setScheme(card.modelData, page.mode) }
                activeFocusOnTab: visible
                Keys.onReturnPressed: card.pick()
                Keys.onEnterPressed: card.pick()
                Keys.onSpacePressed: card.pick()
                Accessible.role: Accessible.RadioButton
                Accessible.name: card.modelData === "material-you" ? "Material You" : Look.pretty(card.modelData.replace(/-/g, " "))
                Accessible.onPressAction: card.pick()
                Accessible.checkable: true
                Accessible.checked: card.on
                FocusRing { corner: Look.card }
                FileView {
                    path: page.dir + "/" + card.modelData + "/" + page.mode + "/quickTheme.qml"
                    printErrors: false
                    onLoaded: {
                        const c = {}, re = /property color (\w+):\s*"(#[0-9a-fA-F]{6,8})"/g
                        let m
                        while ((m = re.exec(text()))) c[m[1]] = m[2]
                        card.colours = c
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Colors.on_surface
                    opacity: hit.pressed ? Look.pressed : card.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0
                }
                // its surface, with its three accents on it
                Rectangle {
                    x: 12; y: 12
                    width: parent.width - 24
                    height: 64
                    radius: Look.cornerSmall
                    color: card.colours.surface || Colors.surface
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Repeater {
                            model: ["primary", "secondary", "tertiary", "primary_container"]
                            Rectangle { required property string modelData; width: 28; height: 28; radius: 14; color: card.colours[modelData] || "transparent" }
                        }
                    }
                }
                Row {
                    x: 16
                    y: 12 + 64 + 12
                    spacing: 8
                    Icon { visible: card.on; anchors.verticalCenter: parent.verticalCenter; name: "check_circle"; filled: true; size: 20; color: Colors.primary }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "titleSmall"; text: card.modelData === "material-you" ? "Material You" : Look.pretty(card.modelData.replace(/-/g, " ")) }
                        Txt { role: "bodySmall"; color: Colors.on_surface_variant; text: card.modelData === "material-you" ? "From the wallpaper" : card.on ? "In use" : "" }
                    }
                }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.pick() }
            }
        }
    }
    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.topMargin: 8
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Every shell, Hyprland's borders and the apps (WezTerm, cava, Starship, Spotify…) take the scheme; the shells reload to wear it."
    }

    Heading { text: "Wallpaper effect" }
    ButtonGroup {
        model: [{ id: "none", label: "None", icon: "image" }, { id: "sketch", label: "Sketch", icon: "draw" },
            { id: "lines", label: "Lines", icon: "density_medium" }, { id: "hatch", label: "Cross-hatch", icon: "texture" },
            { id: "dots", label: "Dots", icon: "blur_on" }]
        current: page.effect
        onPicked: id => { if (id !== page.effect) page.setWallpaper("effect", id) }
    }
    Heading { text: "Wallpaper colours" }
    ButtonGroup {
        model: [{ id: "picture", label: "The picture's", icon: "palette" }, { id: "bw", label: "Black & white", icon: "filter_b_and_w" }]
        current: page.colours
        onPicked: id => { if (id !== page.colours) page.setWallpaper("colours", id) }
    }
    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.topMargin: 8
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "The wallpaper drawn in the effect, in its own colours or in black and white (each drawing is made once, in a second or so). In black and white the whole theme turns grey with it."
    }
}
