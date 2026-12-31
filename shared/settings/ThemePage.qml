import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// The theme every shell and app wears: a colour scheme (~/.config/color-schemes: Material You is
// made from the wallpaper) in light or dark, set through omniformis (theme set <name> <mode>).
// Each scheme is a card with its own colours, read from its quickTheme.qml. Material You's own choices,
// one for every shell (scripts/theme-apply.sh): the wallpaper's colours or one you make, matugen's kind
// of scheme, and keeping the result as a theme of your own. And the wallpaper's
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
    property var mine: []          // the schemes saved here: they can be deleted
    signal failed(string text)

    // ── Material You's choices ── as chosen (theme-apply.sh get), and the colour being made
    readonly property string applyScript: Quickshell.shellDir + "/../../scripts/theme-apply.sh"
    property string kind: "scheme-tonal-spot"
    property string source: "saturation"
    property string colour: ""      // worn now; "" is the wallpaper's
    property string wallpaper: ""
    property bool own: false        // the colour maker is open
    property real hue: 210
    property real vivid: 70
    property real light: 90
    readonly property string made: String(Qt.hsva(Math.min(hue, 359.9) / 360, vivid / 100, light / 100, 1))
    readonly property string seed: own ? made : wallpaper
    readonly property var kinds: [["scheme-tonal-spot", "Tonal spot"], ["scheme-rainbow", "Rainbow"], ["scheme-fruit-salad", "Fruit salad"], ["scheme-expressive", "Expressive"],
        ["scheme-vibrant", "Vibrant"], ["scheme-fidelity", "Fidelity"], ["scheme-content", "Content"], ["scheme-neutral", "Neutral"], ["scheme-monochrome", "Monochrome"]]
        .concat(own ? [] : [["scheme-smart", "Smart"], ["scheme-auto", "Auto"]])   // (these two pick by the image)
    readonly property var sources: [["saturation", "Most vivid"], ["less-saturation", "Most muted"], ["lightness", "Lightest"], ["darkness", "Darkest"],
        ["0", "Main colour"], ["1", "2nd colour"], ["2", "3rd colour"], ["3", "4th colour"]]
    property var dots: ({})         // { kind: [primary, secondary, tertiary, surface] } from `seed`

    function makeFrom(hex) {
        const c = Qt.color(hex)
        if (c.hsvHue >= 0) hue = c.hsvHue * 360
        vivid = c.hsvSaturation * 100
        light = c.hsvValue * 100
    }
    // choose these ("scheme", "scheme-rainbow", …), make the colours and wear them
    function wear(choices) {
        for (let i = 0; i < choices.length; i += 2) page[{ scheme: "kind", source: "source", colour: "colour" }[choices[i]]] = choices[i + 1]
        current = "material-you"
        if (dry) { console.info("settings (dry): theme-apply wear " + choices.join(" ")); return }
        // (detached from this app's pipes, as setScheme's)
        change("wear " + choices.filter((c, i) => i % 2 === 0).join(" "), ["sh", "-c", 'exec setsid "$0" wear "" "$@" </dev/null >/dev/null 2>&1', applyScript, mode].concat(choices))
    }
    function pickKind(k) { wear(["scheme", k, "colour", own ? made : ""]) }

    Process {
        running: true
        command: ["sh", "-c", '"$0" get; "$1" query | sed -n "s/.*image: //p" | head -n1', page.applyScript, page.wallpaperScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n")
                if (l.length < 4) return
                page.kind = l[0]; page.source = l[1]; page.colour = l[2]; page.wallpaper = l[3]
                page.makeFrom(l[2] || String(Colors.primary))
                page.own = l[2] !== ""
            }
        }
    }
    // the dots follow the colour being made once it rests
    onSeedChanged: soon.restart()
    onSourceChanged: soon.restart()
    onModeChanged: soon.restart()
    Timer {
        id: soon
        interval: 120
        onTriggered: if (page.seed !== "") preview.exec([page.applyScript, "--preview", page.seed, page.source].concat(page.kinds.map(k => k[0]).filter(k => k !== "scheme-auto")))
    }
    Process {
        id: preview
        stdout: StdioCollector {
            onStreamFinished: {
                const d = {}
                for (const line of text.trim().split("\n")) { const p = line.split(" "); if (p.length === 5) d[p[0]] = p.slice(1) }
                if (Object.keys(d).length) page.dots = d
            }
        }
    }
    // keep Material You as it is now under a name, or delete one kept
    function keep(what, name) {
        if (dry) { console.info("settings (dry): theme-apply " + what + " " + name); return }
        keeper.exec([applyScript, what, name])
    }
    Process {
        id: keeper
        stderr: StdioCollector { id: keepErr }
        onExited: code => {
            if (code !== 0) page.failed(keepErr.text.trim().replace(/^theme-apply: (.)/, (m, c) => c.toUpperCase()) || "That didn't take")
            else { nameField.clear(); lister.running = true }
        }
    }

    // changed from elsewhere (a shell, a preset, the wallpaper): the colours here have moved already
    Connections {
        target: Colors
        function onSchemeChanged() { page.current = Colors.scheme; lister.running = true }
        function onModeChanged() { page.mode = Colors.mode }
    }

    function setScheme(name, m) {
        current = name
        mode = m
        if (dry) { console.info("settings (dry): omniformis theme set " + name + " " + m); return }
        // no pipe of ours reaches set-theme.sh: once this Process is done, its next echo would die of SIGPIPE halfway through the switch
        change("theme", ["sh", "-c", 'bin="$HOME/.local/bin/omniformis"; [ -x "$bin" ] || bin=omniformis; exec setsid "$bin" theme set "$1" "$2" </dev/null >/dev/null 2>&1', "sh", name, m])
    }

    Process {
        id: lister
        running: true
        // the schemes (a folder with colours for the shells and for Hyprland; "+" before one saved here), then "@" and the one in use
        command: ["sh", "-c", 'cd "$1" || exit 1; for d in */; do d=${d%/}; [ "$d" = current ] && continue; [ -f "$d/dark/quickTheme.qml" ] && [ -f "$d/dark/hypr-colors.lua" ] || continue; [ -f "$d/.mine" ] && d="+$d"; echo "$d"; done; echo "@$(readlink current/quickTheme.qml)"', "sh", page.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                page.schemes = lines.filter(l => l && l[0] !== "@").map(l => l.replace(/^\+/, ""))
                page.mine = lines.filter(l => l[0] === "+").map(l => l.slice(1))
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
        change(kind, [wallpaperScript, kind, value])
    }

    // one change at a time (a theme cut off halfway leaves half of each); the newest of each kind waits its turn
    property var waiting: []
    function change(kind, args) {
        if (setter.running) { waiting = waiting.filter(w => w.kind !== kind).concat([{ kind: kind, args: args }]); return }
        setter.command = args
        setter.running = true
    }
    Process {
        id: setter
        stderr: StdioCollector { id: err }
        onExited: code => {
            if (code !== 0) page.failed(err.text.trim().split("\n")[0] || "The theme didn't change")
            if (!page.waiting.length) return
            const next = page.waiting[0]
            page.waiting = page.waiting.slice(1)
            page.change(next.kind, next.args)
        }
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
                    watchChanges: true
                    onFileChanged: reload()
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
                    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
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
                    SymbolIcon { visible: card.on; anchors.verticalCenter: parent.verticalCenter; text: "check_circle"; filled: true; size: 20; color: Colors.primary }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "titleSmall"; text: card.modelData === "material-you" ? "Material You" : Look.pretty(card.modelData.replace(/-/g, " ")) }
                        Txt { role: "bodySmall"; color: Colors.on_surface_variant; text: card.modelData === "material-you" ? page.colour !== "" ? "From your colour" : "From the wallpaper" : page.mine.indexOf(card.modelData) >= 0 ? "Saved by you" : card.on ? "In use" : "" }
                    }
                }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.pick() }
                IconButton {
                    visible: !card.on && page.mine.indexOf(card.modelData) >= 0
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 4
                    icon: "delete"
                    tip: "Delete it"
                    onClicked: page.keep("remove", card.modelData)
                }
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
        text: "Every shell, Hyprland's borders and the apps (WezTerm, cava, Starship, Spotify…) take the scheme."
    }

    Heading { text: "Material You" }
    ListRow {
        label: "Colours from"
        help: "The wallpaper on screen, or a colour you make: then every wallpaper keeps it"
        under: ButtonGroup {
            model: [{ id: "wallpaper", label: "Wallpaper", icon: "wallpaper" }, { id: "own", label: "My colour", icon: "colorize" }]
            current: page.own ? "own" : "wallpaper"
            onPicked: id => {
                page.own = id === "own"
                if (!page.own && page.colour !== "") page.wear(["colour", ""])
            }
        }
    }
    ListRow {
        visible: !page.own
        label: "Which of its colours"
        help: "The one the theme starts from"
        Button {
            id: sourceBtn
            variant: "text"
            text: (page.sources.find(s => s[0] === page.source) || ["", page.source])[1]
            onClicked: page.menu.open(sourceBtn, page.sources.map(s => s[0]), page.sources.map(s => s[1]), page.source, v => page.wear(["source", v, "colour", ""]))
        }
    }
    ListRow {
        visible: page.own
        label: "Your colour"
        help: "Pick one, adjust it, or type its code. The schemes below show what it makes"
        Rectangle { width: 40; height: 40; radius: 20; color: page.made; border.width: 1; border.color: Colors.outline_variant }
        under: [
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: 12
                    Rectangle {
                        id: dab
                        required property int index
                        function pick() { page.hue = index * 30; page.vivid = 70; page.light = 90 }
                        width: 32; height: 32; radius: 16
                        color: Qt.hsva(index / 12, 0.7, 0.9, 1)
                        activeFocusOnTab: visible
                        Keys.onReturnPressed: pick()
                        Keys.onEnterPressed: pick()
                        Keys.onSpacePressed: pick()
                        Accessible.role: Accessible.Button
                        Accessible.name: "Hue " + index * 30 + "°"
                        Accessible.onPressAction: pick()
                        FocusRing { corner: 16 }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: dab.pick() }
                    }
                }
            },
            Slide { Layout.fillWidth: true; label: "Hue"; from: 0; to: 360; step: 1; decimals: 0; unit: "°"; value: page.hue; onMoved: v => page.hue = v },
            Slide { Layout.fillWidth: true; label: "Vividness"; from: 0; to: 100; step: 1; decimals: 0; unit: "%"; value: page.vivid; onMoved: v => page.vivid = v },
            Slide { Layout.fillWidth: true; label: "Lightness"; from: 0; to: 100; step: 1; decimals: 0; unit: "%"; value: page.light; onMoved: v => page.light = v },
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 8
                spacing: 16
                TextField {
                    id: hex
                    Layout.preferredWidth: 180
                    label: "Code"
                    mono: true
                    text: page.made
                    error: typed !== "" && !/^#?[0-9a-fA-F]{6}$/.test(typed.trim())
                    onAccepted: t => { if (!error && t.trim() !== "") page.makeFrom("#" + t.trim().replace("#", "")); reset() }
                }
                Item { Layout.fillWidth: true }
                Button {
                    text: page.colour === page.made && page.current === "material-you" ? "In use" : "Use this colour"
                    icon: "format_paint"
                    enabled: !setter.running && !(page.colour === page.made && page.current === "material-you")
                    onClicked: page.wear(["colour", page.made])
                }
            }
        ]
    }
    ListRow {
        label: "Scheme"
        help: page.colours === "bw" && !page.own ? "Grey for now: Wallpaper colours below is on Black & white"
            : page.kind === "scheme-auto" && !page.own ? "Auto picks the one that suits each wallpaper" : "How that colour becomes a whole theme, in every shell and app"
        under: Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: page.kinds
                // a scheme's three accents on its own surface, over its name
                Rectangle {
                    id: tile
                    required property var modelData
                    readonly property bool on: page.kind === modelData[0] && page.current === "material-you"
                    readonly property var c: page.dots[modelData[0]] || []
                    function pick() { if (!tile.on || (page.own && page.colour !== page.made)) page.pickKind(tile.modelData[0]) }
                    width: 124
                    height: 84
                    radius: Look.cornerMedium
                    color: on ? Colors.secondary_container : Colors.surface_container_highest
                    border.width: on ? 2 : 0
                    border.color: Colors.primary
                    activeFocusOnTab: visible
                    Keys.onReturnPressed: pick()
                    Keys.onEnterPressed: pick()
                    Keys.onSpacePressed: pick()
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData[1]
                    Accessible.onPressAction: pick()
                    Accessible.checkable: true
                    Accessible.checked: on
                    FocusRing { corner: tile.radius }
                    Rectangle {
                        x: 8; y: 8
                        width: parent.width - 16
                        height: 40
                        radius: Look.cornerSmall
                        color: tile.c[3] || Colors.surface
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            visible: tile.c.length > 0
                            Repeater { model: 3; Rectangle { required property int index; width: 20; height: 20; radius: 10; color: tile.c[index] || "transparent" } }
                        }
                        SymbolIcon { anchors.centerIn: parent; visible: tile.modelData[0] === "scheme-auto"; text: "auto_awesome"; size: 20; color: Colors.on_surface_variant }
                    }
                    Txt { x: 8; y: 56; width: parent.width - 16; horizontalAlignment: Text.AlignHCenter; role: "labelLarge"; text: tile.modelData[1]; color: tile.on ? Colors.on_secondary_container : Colors.on_surface }
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: Colors.on_surface
                        opacity: over.pressed ? Look.pressed : over.containsMouse ? Look.hover : 0
                        Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                    }
                    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tile.pick() }
                }
            }
        }
    }
    ListRow {
        label: "Keep it as a theme"
        help: page.current === "material-you" ? "These colours as they are now, light and dark, as a card above" : "Pick Material You or a scheme first"
        under: RowLayout {
            Layout.fillWidth: true
            spacing: 16
            TextField { id: nameField; Layout.preferredWidth: 280; label: "Name"; onSubmitted: if (saveBtn.enabled) saveBtn.clicked() }
            Button {
                id: saveBtn
                text: "Save"
                icon: "bookmark_add"
                variant: "tonal"
                enabled: page.current === "material-you" && !setter.running && !keeper.running && /[a-z0-9]/i.test(nameField.typed)
                onClicked: page.keep("save", nameField.typed)
            }
        }
    }

    Heading { text: "Wallpaper fit" }
    ButtonGroup {
        model: [{ id: "whole", label: "Whole", icon: "fit_screen" }, { id: "crop", label: "Crop to fill", icon: "crop" }]
        current: Looks.fit
        onPicked: id => { if (page.dry) console.info("settings (dry): wallpaper fit " + id); else Looks.setFit(id) }
    }
    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.topMargin: 8
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "For a picture of another shape than your screen: all of it, with a blurred copy around it, or its middle, as big as the screen."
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
    Heading { text: "Wallpaper transition" }
    ButtonGroup {
        model: [{ id: "none", label: "None", icon: "block" }, { id: "fade", label: "Fade", icon: "gradient" }, { id: "wipe", label: "Wipe", icon: "swipe_right" },
            { id: "wave", label: "Wave", icon: "waves" }, { id: "grow", label: "Grow", icon: "open_in_full" }]
        current: Shared.wallpaperTransition
        onPicked: id => { if (page.dry) console.info("settings (dry): shared wallpaperTransition " + id); else Shared.set("wallpaperTransition", id) }
    }
    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.topMargin: 8
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "How a new wallpaper comes in when you pick it in the desktop's menu or in Puffy, or with a preset."
    }
}
