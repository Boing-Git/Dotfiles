//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "settings"

// Circle to search (scripts/lens opens it, Super + Shift + X), the same in every shell. The screen
// holds still; draw round something, or click a window, and the line turns into a frame you can
// drag and resize, with what to do with it on an M3E floating toolbar beside it. Draw again anywhere
// outside to start over.
//
// Keys: Enter searches · C copies the words · T translates them · Ctrl + C copies the picture · Esc closes
//
// M3E numbers: the toolbar 64 px, full round, 8 px inside, its buttons 40 px with the search filled
// (the one thing you came for); the frame's corners on expressive fast spatial.
ShellRoot {
    id: root
    readonly property string script: Quickshell.shellDir + "/../../scripts/lens"
    // on that screen, the front one first: [x, y, width, height]
    readonly property var windows: { try { return JSON.parse(Quickshell.env("LENS_WINDOWS") || "[]") } catch (e) { return [] } }

    property string doing: ""       // the button at work: "search", "text", "translate" or "copy"
    property string said: ""        // what the pill says instead of the hint
    property bool wrong: false      // …because it didn't work
    property bool leaving: false

    function leave() {
        if (leaving) return
        leaving = true
        Quickshell.execDetached([script, "clean"])
        bye.start()
    }
    Timer { id: bye; interval: Look.effects.duration; onTriggered: Qt.exit(0) }

    function act(what) {
        if (doing !== "" || !win.picked) return
        const f = still.implicitWidth / win.width, r = win.sel
        doing = what
        said = ""
        worker.exec([script, what, Math.max(1, Math.round(r.width * f)) + "x" + Math.max(1, Math.round(r.height * f)) + "+" + Math.round(r.x * f) + "+" + Math.round(r.y * f)])
    }
    Process {
        id: worker
        stdout: StdioCollector { id: words }
        stderr: StdioCollector { id: errors }
        onExited: code => {
            const did = root.doing
            root.doing = ""
            root.wrong = code !== 0
            if (code !== 0) { root.said = errors.text.trim().split("\n").pop() || "That didn't work"; Sounds.play("wrong"); return }
            Sounds.play(did === "copy" ? "shot" : "tap")
            if (did === "search" || did === "translate") { root.leave(); return }
            const line = words.text.replace(/\s+/g, " ").trim()
            root.said = did === "copy" ? "Picture copied" : "Copied “" + (line.length > 60 ? line.slice(0, 60) + "…" : line) + "”"
            read.start()
        }
    }
    // long enough to see what was copied
    Timer { id: read; interval: 1600; onTriggered: root.leave() }

    IpcHandler {
        target: "lens"
        function close(): void { root.leave() }
        // the frame without a mouse: for a script, or a test
        function pick(x: int, y: int, width: int, height: int): void { win.pick(Qt.rect(x, y, width, height)) }
        function act(what: string): void { root.act(what) }
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => s.name === Quickshell.env("LENS_SCREEN")) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "dotfiles-lens"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // the line being drawn, [Qt.point, …], and the frame it became
        property var line: []
        property rect sel: Qt.rect(0, 0, 0, 0)
        property bool picked: false
        readonly property real least: 24

        // r, on the screen and not smaller than a finger could hold
        function fit(r) {
            const w = Math.min(width, Math.max(least, r.width)), h = Math.min(height, Math.max(least, r.height))
            return Qt.rect(Math.max(0, Math.min(width - w, r.x)), Math.max(0, Math.min(height - h, r.y)), w, h)
        }
        function pick(r) {
            const to = fit(r)
            grow.stop()
            sel = Qt.rect(to.x + to.width * 0.04, to.y + to.height * 0.04, to.width * 0.92, to.height * 0.92)
            grow.to = to
            root.said = ""
            root.wrong = false
            picked = true
            grow.start()
            Sounds.play("open")
        }
        PropertyAnimation { id: grow; target: win; property: "sel"; duration: Look.pop.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.pop.bezier }

        // ── the screen, held still ──
        Image {
            id: still
            anchors.fill: parent
            source: "file://" + Quickshell.env("LENS_PICTURE")
            cache: false
            asynchronous: false
            onStatusChanged: if (status === Image.Error) Qt.exit(1)
        }

        // everything on top of it comes and goes together
        Item {
            id: over
            anchors.fill: parent
            opacity: 0
            Component.onCompleted: opacity = Qt.binding(() => root.leaving ? 0 : 1)
            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }

            // the rest of the screen, darker; the frame is a hole in it
            Shape {
                id: dark
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                readonly property color shade: Look.alpha(Colors.scrim, win.picked ? 0.5 : 0.32)
                ShapePath {
                    strokeWidth: -1
                    fillColor: dark.shade
                    fillRule: ShapePath.OddEvenFill
                    Behavior on fillColor { ColorAnimation { duration: Look.effects.duration } }
                    PathRectangle { width: dark.width; height: dark.height }
                    PathRectangle {
                        x: win.sel.x; y: win.sel.y
                        width: win.picked ? win.sel.width : 0; height: win.picked ? win.sel.height : 0
                        radius: frame.radius
                    }
                }
            }

            // the line, with a dark edge so it shows on anything
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                opacity: win.picked ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: Look.effects.duration } }
                ShapePath {
                    strokeWidth: 12; strokeColor: Look.alpha(Colors.scrim, 0.4); fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathPolyline { path: win.line }
                }
                ShapePath {
                    strokeWidth: 7; strokeColor: Colors.primary; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathPolyline { path: win.line }
                }
            }

            // ── drawing, and a click on a window ──
            MouseArea {
                id: pen
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                enabled: root.doing === "" && !read.running
                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) { root.leave(); return }
                    grow.stop()
                    win.picked = false
                    root.said = ""
                    win.line = [Qt.point(mouse.x, mouse.y)]
                }
                onPositionChanged: mouse => {
                    if (!(mouse.buttons & Qt.LeftButton) || win.line.length === 0) return
                    const last = win.line[win.line.length - 1]
                    if (Math.hypot(mouse.x - last.x, mouse.y - last.y) < 5) return
                    // (halfway to the pointer: the hand's small shakes stay out of the line)
                    win.line = win.line.concat([Qt.point((last.x + mouse.x * 2) / 3, (last.y + mouse.y * 2) / 3)])
                }
                onReleased: mouse => {
                    if (win.line.length === 0) return
                    const xs = win.line.map(p => p.x).concat([mouse.x]), ys = win.line.map(p => p.y).concat([mouse.y])
                    const l = Math.min(...xs), r = Math.max(...xs), t = Math.min(...ys), b = Math.max(...ys)
                    if (r - l < 12 && b - t < 12) {
                        // a click: the window under it, or the whole screen's
                        win.line = []
                        const w = root.windows.find(w => mouse.x >= w[0] && mouse.y >= w[1] && mouse.x < w[0] + w[2] && mouse.y < w[1] + w[3])
                        if (w) {
                            const x = Math.max(0, w[0]), y = Math.max(0, w[1])
                            win.pick(Qt.rect(x, y, Math.min(win.width, w[0] + w[2]) - x, Math.min(win.height, w[1] + w[3]) - y))
                        }
                        return
                    }
                    win.pick(Qt.rect(l - 8, t - 8, r - l + 16, b - t + 16))
                }
            }

            // ── the frame ── drag it, or one of its corners
            Rectangle {
                id: frame
                visible: win.picked
                x: win.sel.x; y: win.sel.y
                width: win.sel.width; height: win.sel.height
                radius: Math.min(Look.cornerExtraLarge, Math.min(width, height) / 4)
                color: "transparent"
                border.width: 3
                border.color: Colors.primary
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.SizeAllCursor
                    enabled: pen.enabled
                    property point from
                    onPressed: mouse => { grow.complete(); from = Qt.point(mouse.x, mouse.y) }
                    onPositionChanged: mouse => win.sel = win.fit(Qt.rect(win.sel.x + mouse.x - from.x, win.sel.y + mouse.y - from.y, win.sel.width, win.sel.height))
                }
            }
            Repeater {
                model: [[0, 0], [1, 0], [0, 1], [1, 1]]
                MouseArea {
                    id: corner
                    required property var modelData
                    visible: win.picked
                    enabled: pen.enabled
                    // the middle of the round corner
                    readonly property real into: frame.radius * (1 - Math.SQRT1_2)
                    width: 40; height: 40
                    x: win.sel.x + (modelData[0] ? win.sel.width - into : into) - 20
                    y: win.sel.y + (modelData[1] ? win.sel.height - into : into) - 20
                    hoverEnabled: true
                    cursorShape: modelData[0] === modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                    onPressed: grow.complete()
                    onPositionChanged: mouse => {
                        if (!pressed) return
                        const p = mapToItem(over, mouse.x, mouse.y), s = win.sel
                        const px = Math.max(0, Math.min(win.width, p.x)), py = Math.max(0, Math.min(win.height, p.y))
                        const l = modelData[0] ? s.x : Math.min(px, s.x + s.width - win.least), r = modelData[0] ? Math.max(px, s.x + win.least) : s.x + s.width
                        const t = modelData[1] ? s.y : Math.min(py, s.y + s.height - win.least), b = modelData[1] ? Math.max(py, s.y + win.least) : s.y + s.height
                        win.sel = Qt.rect(l, t, r - l, b - t)
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: corner.pressed || corner.containsMouse ? 20 : 14
                        height: width
                        radius: width / 2
                        color: Colors.primary
                        border.width: 2
                        border.color: Colors.on_primary
                        Behavior on width { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
                    }
                }
            }

            // ── what to do with it ── under the frame; above it, or inside, where there's no room
            Item {
                id: bar
                readonly property real gap: 16
                width: buttons.implicitWidth + 24
                height: 64
                visible: win.picked && !read.running
                x: Math.max(gap, Math.min(win.width - width - gap, win.sel.x + (win.sel.width - width) / 2))
                y: win.sel.y + win.sel.height + gap + height + gap <= win.height ? win.sel.y + win.sel.height + gap
                    : win.sel.y - gap - height >= gap ? win.sel.y - gap - height : win.height - height - gap * 2
                RectangularShadow { anchors.fill: parent; radius: height / 2; offset.y: 3; blur: 8; color: Qt.rgba(0, 0, 0, 0.3) }
                Rectangle { anchors.fill: parent; radius: height / 2; color: Colors.surface_container }
                // (a click between its buttons isn't a new circle)
                MouseArea { anchors.fill: parent }
                Row {
                    id: buttons
                    anchors.centerIn: parent
                    spacing: 4
                    enabled: root.doing === ""
                    Button { icon: "image_search"; text: root.doing === "search" ? "Opening…" : "Search"; onClicked: root.act("search") }
                    Button { variant: "text"; icon: "text_fields"; text: root.doing === "text" ? "Reading…" : "Copy text"; onClicked: root.act("text") }
                    Button { variant: "text"; icon: "translate"; text: root.doing === "translate" ? "Reading…" : "Translate"; onClicked: root.act("translate") }
                    Button { variant: "text"; icon: "content_copy"; text: "Copy picture"; onClicked: root.act("copy") }
                }
            }

            // ── the pill ── what to do, then what happened
            Rectangle {
                id: pill
                readonly property string text: root.said !== "" ? root.said : win.picked || win.line.length > 0 ? ""
                    : root.windows.length > 0 ? "Circle something, or click a window" : "Circle something"
                property string shown
                onTextChanged: if (text !== "") shown = text
                Component.onCompleted: shown = text
                anchors.horizontalCenter: parent.horizontalCenter
                // (at the top, unless the frame is there)
                y: win.picked && win.sel.y < 120 ? win.height - height - 48 : 48
                width: row.implicitWidth + 40
                height: 48
                radius: height / 2
                color: root.wrong ? Colors.error_container : Colors.inverse_surface
                opacity: text !== "" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Look.effects.duration } }
                Row {
                    id: row
                    anchors.centerIn: parent
                    spacing: 12
                    readonly property color ink: root.wrong ? Colors.on_error_container : Colors.inverse_on_surface
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: root.wrong ? "error" : root.said !== "" ? "check" : "gesture"; size: 24; color: row.ink }
                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; color: row.ink; text: pill.shown }
                }
            }
        }

        Item {
            focus: true
            Keys.onPressed: event => {
                event.accepted = true
                const ctrl = event.modifiers & Qt.ControlModifier
                if (event.key === Qt.Key_Escape) root.leave()
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.act("search")
                else if (event.key === Qt.Key_C) root.act(ctrl ? "copy" : "text")
                else if (event.key === Qt.Key_T) root.act("translate")
                else event.accepted = false
            }
        }
    }
}
