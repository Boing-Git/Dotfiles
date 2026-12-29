//@ pragma AppId dotfiles.wallmaker
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"
import "settings/keynav.js" as Nav
import "recipes.js" as Recipes

// Wallpaper Maker: layered hills under a sky, drawn live (shaders/hills.frag) from a recipe of
// settings (recipes.js). Pick colours, shuffle, drag the sun, tell the AI what you'd like, then keep
// the picture among your wallpapers at any size, or show it at once with the theme following.
//
//   scripts/wallmaker
//
// Ctrl+Z / Ctrl+Shift+Z go back and forth; what's on screen is there again the next time.
ShellRoot {
    id: app
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/wallmaker\/?$/, "")
    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-wallmaker"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/dotfiles-wallmaker"

    IpcHandler {
        target: "wallmaker"
        function open(): void { win.visible = true }
        function shuffle(): void { app.become(Recipes.surprise(app.recipe, Math.random)) }
        function set(id: string, value: string): void { app.set(id, isNaN(+value) ? value : +value) }
        function save(show: bool): void { app.save(show) }
        function close(): void { Qt.exit(0) }
    }

    // ── the recipe ── every change goes through `become`, which can be undone
    property var recipe: Recipes.clean({})
    // (kept across a reload: a new wallpaper brings a new theme, which reloads the app)
    PersistentProperties { id: kept; reloadableId: "wallmaker"; property string past: "[]"; property string future: "[]" }
    readonly property var past: JSON.parse(kept.past)
    readonly property var future: JSON.parse(kept.future)
    function remember(p, f) { kept.past = JSON.stringify(p); kept.future = JSON.stringify(f) }
    property string lastWhat: ""
    property real lastAt: 0
    // `what`: a slider being dragged is one change, not a hundred
    function become(next, what) {
        next = Recipes.clean(next)
        if (JSON.stringify(next) === JSON.stringify(recipe)) return
        const now = Date.now()
        remember(!what || what !== lastWhat || now - lastAt > 900 ? past.slice(-99).concat([recipe]) : past, [])
        lastWhat = what || ""
        lastAt = now
        recipe = next
        keep.restart()
    }
    function undo() {
        if (!past.length) return
        const to = past[past.length - 1]
        remember(past.slice(0, -1), [recipe].concat(future))
        recipe = to
        lastWhat = ""
        keep.restart()
    }
    function redo() {
        if (!future.length) return
        const to = future[0]
        remember(past.concat([recipe]), future.slice(1))
        recipe = to
        lastWhat = ""
        keep.restart()
    }
    FileView {
        id: file
        path: app.stateDir + "/recipe.json"
        atomicWrites: true
        printErrors: false
        blockLoading: true
        onLoaded: { try { app.recipe = Recipes.clean(JSON.parse(text())) } catch (e) {} }
    }
    Timer { id: keep; interval: 400; onTriggered: file.setText(JSON.stringify(app.recipe, null, 2) + "\n") }

    // ── the theme's colours as a sixth sky ──
    function hexOf(c) { return "#" + [c.r, c.g, c.b].map(v => Math.round(v * 255).toString(16).padStart(2, "0")).join("") }
    function between(a, b, t) { return hexOf(Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1)) }
    readonly property bool dark: Colors.surface.hslLightness < 0.5
    readonly property var themed: dark
        ? [between(Colors.primary_container, Colors.surface, 0.25), between(Colors.primary, Colors.tertiary, 0.35), between(Colors.primary_container, Colors.primary, 0.4), hexOf(Colors.surface_container_lowest), hexOf(Colors.on_surface)]
        : [hexOf(Colors.primary_container), hexOf(Colors.surface_container_lowest), between(Colors.primary_container, Colors.primary, 0.45), hexOf(Colors.on_primary_container), "#ffffff"]
    readonly property var palettes: Recipes.PALETTES.concat([{ id: "theme", name: "Your theme", colours: themed }])

    // ── the settings ──
    readonly property var r: recipe
    readonly property var items: [
        { id: "kind", group: "Hills", label: "Shape", type: "choice", value: r.kind, default: "rolling", options: Recipes.KINDS, optionLabels: ["Rolling", "Peaks", "Dunes"] },
        num("hills", "Hills", "How many", ""),
        num("level", "Hills", "Where they start", "The furthest hill, down from the top.", "%"),
        num("rough", "Hills", "Height", ""),
        num("detail", "Hills", "Detail", "Small shapes on the big ones.", "%"),
        num("mist", "Hills", "Mist", "Lies between the hills, thickest far away.", "%"),
        { id: "disc", group: "Sky", label: "In the sky", help: "Drag it on the picture to move it.", type: "choice", value: r.disc, default: "sun", options: Recipes.DISCS, optionLabels: ["Nothing", "Sun", "Moon"] },
        num("discSize", "Sky", "Its size", "", "", "disc"),
        num("glow", "Sky", "Its glow", "", "%", "disc"),
        num("x", "Sky", "Across", "", "%", "disc"),
        num("y", "Sky", "Down", "", "%", "disc"),
        num("stars", "Sky", "Stars", "", "%"),
        num("grain", "Picture", "Grain", "Like film. A little is always there, so the sky has no bands.", "%"),
        { id: "size", group: "Picture", label: "Size", help: outSize.width + " × " + outSize.height + " px. The picture is as sharp at every size.", type: "choice", value: r.size, default: "screen",
          options: ["screen", "1080p", "1440p", "4k", "ultrawide", "phone"], optionLabels: ["This screen", "1920 × 1080", "2560 × 1440", "4K", "Ultrawide", "Phone"] },
        { id: "seed", group: "Picture", label: "Number", help: "The same number and settings always make the same hills.", type: "number", value: r.seed }
    ].concat([["skyTop", "Top of the sky"], ["horizon", "Horizon"], ["farHill", "Furthest hill"], ["nearHill", "Nearest hill"], ["light", "Sun, moon"]].map(c => (
        { id: c[0], group: "Colours, as #rrggbb", label: c[1], type: "text", value: r[c[0]] })))
    function num(id, group, label, help, unit, needs) {
        const m = Recipes.RANGES[id]
        return { id: id, group: group, label: label, help: help, type: "number", value: r[id], default: Recipes.DEFAULTS[id], min: m[0], max: m[1], step: 1, unit: unit || "" }
    }
    function set(id, value) {
        const n = Object.assign({}, recipe)
        if (Recipes.COLOURS.indexOf(id) >= 0) {
            const h = Recipes.hex(value)
            if (!h) { snack.show("A colour looks like #1c2c54", "note"); return }
            value = h
            n.palette = "custom"
        }
        n[id] = value
        become(n, id)
    }

    readonly property size outSize: {
        const s = win.screen, w = s ? Math.round(s.width * s.devicePixelRatio) : 1920, h = s ? Math.round(s.height * s.devicePixelRatio) : 1080
        const o = Recipes.sizeOf(recipe, [w, h])
        return Qt.size(o[0], o[1])
    }

    // ── keeping it ── drawn once more at its full size, then handed to the helper
    property string busy: ""            // "save", "set" or "ask"
    function save(show) {
        if (busy) return
        busy = show ? "set" : "save"
        paper.recipe = recipe
        paper.pixels = outSize
        paper.width = outSize.width / 8
        paper.height = outSize.height / 8
        paper.visible = true
        const name = Recipes.nameOf(recipe)
        const ok = paper.grabToImage(got => {
            paper.visible = false
            const tmp = cacheDir + "/picture.png"
            if (!got.saveToFile(tmp)) { done("Couldn't write " + tmp); return }
            call(["save", tmp, name].concat(show ? ["--set"] : []), j => {
                if (j.error) { done(j.error); return }
                busy = ""
                Sounds.play("drop")
                snack.show((show ? "Your wallpaper now: " : "Saved: ") + j.path.replace(Quickshell.env("HOME"), "~"), "ok")
            })
        }, outSize)
        if (!ok) { paper.visible = false; done("Couldn't draw the picture") }
    }
    function done(error) { busy = ""; if (error) { Sounds.play("wrong"); snack.show(error, "error") } }

    function askAI(words) {
        if (busy || words.trim() === "") return
        busy = "ask"
        call(["ask", words.trim()], j => {
            done(j.error)
            if (!j.error) { become(Object.assign({}, recipe, j, { palette: "custom", seed: 1 + Math.floor(Math.random() * 9999) })); Sounds.play("drop") }
        })
    }

    property var _then: null
    function call(args, then) {
        _then = then
        helper.command = [dotfiles + "/scripts/dotfiles", "wallmaker"].concat(args)
        helper.running = true
    }
    Process {
        id: helper
        stdout: StdioCollector { id: said }
        stderr: StdioCollector { id: complained }
        onExited: {
            let j
            try { j = JSON.parse(said.text) } catch (e) { j = { error: complained.text.trim().split("\n").pop() || "The helper gave no answer" } }
            app._then(j)
        }
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", cacheDir, stateDir])

    FloatingWindow {
        id: win
        title: "Wallpaper Maker"
        visible: true
        implicitWidth: 1200
        implicitHeight: 780
        minimumSize: Qt.size(420, 560)
        color: Colors.surface
        onClosed: Qt.exit(0)
        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit]; onActivated: Qt.exit(0) }
        Shortcut { sequences: [StandardKey.Undo]; onActivated: app.undo() }
        Shortcut { sequences: ["Ctrl+Shift+Z", "Ctrl+Y"]; onActivated: app.redo() }
        Shortcut { sequences: ["Ctrl+R"]; onActivated: app.become(Recipes.surprise(app.recipe, Math.random)) }
        Shortcut { sequences: [StandardKey.Save]; onActivated: app.save(false) }

        // the picture being kept, under everything
        Hills { id: paper; visible: false }
        Rectangle { anchors.fill: parent; color: Colors.surface }

        readonly property bool wide: width >= 900

        ColumnLayout {
            // the arrows, Page Up / Page Down, Home and End (keynav.js); Tab, Enter and Space are the controls' own
            id: keysIn
            focus: true
            Keys.onPressed: e => e.accepted = Nav.keys(e, keysIn, Window.activeFocusItem)
            Window.onActiveFocusItemChanged: Nav.follow(keysIn, Window)
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 0

            // the top app bar, as in the other apps
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 72
                spacing: 4
                Txt { Layout.fillWidth: true; Layout.leftMargin: 4; role: "titleLarge"; text: "Wallpaper Maker"; elide: Text.ElideRight }
                IconButton { icon: "undo"; tip: "Undo (Ctrl+Z)"; enabled: app.past.length > 0; onClicked: app.undo() }
                IconButton { icon: "redo"; tip: "Redo (Ctrl+Shift+Z)"; enabled: app.future.length > 0; onClicked: app.redo() }
                IconButton { icon: "close"; tip: "Close (Ctrl+W)"; onClicked: Qt.exit(0) }
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: win.wide ? 2 : 1
                columnSpacing: 24
                rowSpacing: 16

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: win.wide
                    Layout.preferredHeight: win.wide ? -1 : win.height * 0.5
                    Layout.bottomMargin: win.wide ? 24 : 0
                    spacing: 16

                    // ── the picture ──
                    Item {
                        id: stage
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.minimumHeight: 120
                        readonly property real ratio: app.outSize.width / app.outSize.height
                        // (room round it for the AI's light)
                        readonly property real room: 12

                        AiGlow { id: aiGlow; anchors.fill: picture; radius: picture.corner; thinking: app.busy === "ask"; theme: [Colors.primary, Colors.tertiary, Colors.secondary] }
                        Hills {
                            id: picture
                            anchors.centerIn: parent
                            width: Math.min(stage.width - 2 * stage.room, (stage.height - 2 * stage.room) * stage.ratio)
                            height: width / stage.ratio
                            corner: Look.cornerExtraLarge
                            recipe: app.recipe
                            Accessible.role: Accessible.Graphic
                            Accessible.name: "The wallpaper, as it will be"

                            // drag the sun or the moon
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                readonly property real toDisc: Math.hypot(mouseX - app.r.x / 100 * width, mouseY - app.r.y / 100 * height)
                                readonly property bool over: app.r.disc !== "none" && containsMouse && toDisc < Math.max(24, app.r.discSize / 100 * height)
                                property bool holding: false
                                cursorShape: holding ? Qt.ClosedHandCursor : over ? Qt.OpenHandCursor : Qt.ArrowCursor
                                onPressed: holding = over
                                onReleased: holding = false
                                onPositionChanged: if (holding) app.become(Object.assign({}, app.recipe, { x: mouseX / width * 100, y: mouseY / height * 100 }), "drag")
                            }
                        }
                    }

                    // ── the colours ── the same hills in each
                    Flickable {
                        id: strip
                        Layout.fillWidth: true
                        implicitHeight: 88
                        contentWidth: swatches.implicitWidth
                        boundsBehavior: Flickable.StopAtBounds
                        clip: true
                        // the wheel turns it sideways
                        WheelHandler {
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: e => strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, strip.contentX - (e.angleDelta.x || e.angleDelta.y) / 2))
                        }
                        Row {
                            id: swatches
                            spacing: 4
                            Repeater {
                                model: app.palettes
                                Item {
                                    id: sw
                                    required property var modelData
                                    readonly property bool picked: app.recipe.palette === modelData.id
                                    function pick() { Sounds.play("tap"); app.become(Recipes.put(app.recipe, modelData.id, modelData.colours)) }
                                    width: 92
                                    height: 88
                                    activeFocusOnTab: true
                                    onActiveFocusChanged: if (activeFocus) strip.contentX = Math.max(0, Math.min(strip.contentWidth - strip.width, x - strip.width / 2 + width / 2))
                                    Keys.onReturnPressed: pick()
                                    Keys.onEnterPressed: pick()
                                    Keys.onSpacePressed: pick()
                                    Accessible.role: Accessible.RadioButton
                                    Accessible.name: modelData.name
                                    Accessible.checked: picked
                                    Accessible.onPressAction: pick()
                                    Rectangle {
                                        x: 2
                                        y: 2
                                        width: 88
                                        height: 58
                                        radius: Look.cornerLarge
                                        color: "transparent"
                                        border.width: sw.picked ? 3 : swHit.containsMouse || sw.activeFocus ? 1 : 0
                                        border.color: sw.picked || sw.activeFocus ? Colors.primary : Colors.outline
                                        Hills {
                                            anchors.fill: parent
                                            anchors.margins: sw.picked ? 6 : 3
                                            Behavior on anchors.margins { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
                                            corner: Look.cornerMedium
                                            recipe: Recipes.put(app.recipe, sw.modelData.id, sw.modelData.colours)
                                        }
                                    }
                                    Txt { y: 66; width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; text: sw.modelData.name; elide: Text.ElideRight; color: sw.picked ? Colors.on_surface : Colors.on_surface_variant }
                                    MouseArea { id: swHit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sw.pick() }
                                }
                            }
                        }
                    }

                    // ── what to do with it ──
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Button { variant: "tonal"; icon: "casino"; text: "Surprise me"; onClicked: app.become(Recipes.surprise(app.recipe, Math.random)) }
                        Button { variant: "outlined"; icon: "landscape"; text: "New hills"; onClicked: app.become(Recipes.newHills(app.recipe, Math.random)) }
                        Button { variant: "outlined"; icon: "palette"; text: "New colours"; onClicked: app.become(Recipes.newColours(app.recipe, Math.random)) }
                        Button { variant: "outlined"; icon: "download"; text: app.busy === "save" ? "Saving…" : "Save"; enabled: app.busy === ""; onClicked: app.save(false) }
                        Button { icon: "wallpaper"; text: app.busy === "set" ? "Setting…" : "Set as wallpaper"; enabled: app.busy === ""; onClicked: app.save(true) }
                    }
                }

                // ── the settings ──
                ColumnLayout {
                    Layout.fillWidth: !win.wide
                    Layout.preferredWidth: win.wide ? 400 : -1
                    Layout.fillHeight: true
                    spacing: 8
                    TextField {
                        id: words
                        visible: Shared.assistant
                        Layout.fillWidth: true
                        label: app.busy === "ask" ? "The local AI is on it…" : "Describe it to the local AI"
                        readOnly: app.busy === "ask"
                        behind: AiGlow { of: aiGlow; anchors.fill: parent; radius: Look.cornerExtraSmall }
                        onSubmitted: t => app.askAI(t)
                    }
                    SettingsList {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        items: app.items
                        onChanged: (id, value) => app.set(id, value)
                    }
                }
            }
        }
        Snackbar { id: snack; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 24 }
    }
}
