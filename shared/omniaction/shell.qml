import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "settings"

// OmniAction (scripts/parts/omniaction.py opens it, Super + X): what to do with the file you copied,
// as a ring of M3E buttons round the pointer, in the Settings app's look (its Colors, Look, SymbolIcon,
// Txt), the same in every shell. The file sits in the hub; the pointer picks by direction (a pie
// menu: no need to land on a button), a pill under the ring names the one picked. A click does it
// (omniaction.py run, detached) and closes the ring; one with more (Open with, Share, Convert to)
// opens its own ring in its place, and the hub goes back. Keys: arrows / Tab go round, Enter,
// Backspace (back), Escape. A click outside or Super + X again closes it.
//
// M3E numbers: medium icon buttons, 56 px, round (28) and morphing to 16 when picked; the hub
// 72 px; buttons spring out of the hub on expressive fast spatial (800 / 0.6), 30 ms apart;
// colour on fast effects. Roles: buttons surface_container_high / on_surface_variant, the picked
// one primary / on_primary (the 10%), the hub secondary_container, the label
// surface_container_highest.
ShellRoot {
    id: root

    // what omniaction.py worked out: { files, title, note, items: [{ id, label, icon, image?, children? }] }
    readonly property var menu: { try { return JSON.parse(Quickshell.env("OMNI_MENU") || "{}") } catch (e) { return ({}) } }
    readonly property string script: Quickshell.shellDir + "/../../scripts/dotfiles"
    // the pointer when Super + X was pressed (-1: unknown, the middle of the screen)
    readonly property real px: Number(Quickshell.env("OMNI_X") || -1)
    readonly property real py: Number(Quickshell.env("OMNI_Y") || -1)

    // the item whose list is open (null: the first list), and the row the keys are on
    property var opened: null
    readonly property var items: opened ? opened.children : (menu.items || [])
    property int current: -1
    Component.onCompleted: Sounds.play("open")

    function act(item) {
        if (!item || leaving) return
        Sounds.play(item.children ? "open" : "tap")
        if (item.children) { opened = item; current = -1; return }
        Quickshell.execDetached(["python3", script, "omniaction", "run", item.id].concat(menu.files || []))
        go()
    }
    function back() {
        if (!opened) { leave(); return }
        Sounds.play("close")
        opened = null
        current = -1
    }
    // back the way it came: the buttons into the hub, the hub into the pointer
    property bool leaving: false
    property bool folding: false    // (once their icons are gone)
    function leave() { if (!leaving) { Sounds.play("close"); go() } }
    function go() { leaving = true; fold.start() }
    Timer { id: fold; interval: 70; onTriggered: { root.folding = true; bye.start() } }
    Timer { id: bye; interval: 180; onTriggered: Qt.exit(0) }

    IpcHandler {
        target: "omni"
        function quit(): void { root.leave() }
    }

    PanelWindow {
        id: win
        screen: Quickshell.screens.find(s => root.px >= s.x && root.px < s.x + s.width && root.py >= s.y && root.py < s.y + s.height) || Quickshell.screens[0]
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "omniaction"
        WlrLayershell.keyboardFocus: root.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        mask: Region { width: root.leaving ? 0 : win.width; height: root.leaving ? 0 : win.height }

        readonly property int n: root.items.length
        readonly property real button: 56
        readonly property real hub: 72
        // the ring: round enough that 56 px buttons keep a 16 px gap between them
        readonly property real ring: Math.max(96, n * (button + 16) / (2 * Math.PI))
        readonly property real reach: ring + button / 2

        // the hub at the pointer, moved in just enough for the ring and its label to fit
        readonly property real atX: root.px < 0 ? width / 2 : root.px - (screen ? screen.x : 0)
        readonly property real atY: root.py < 0 ? height / 2 : root.py - (screen ? screen.y : 0)
        readonly property real cx: Math.max(reach + 16, Math.min(width - reach - 16, atX))
        readonly property real cy: Math.max(reach + 16, Math.min(height - reach - 16 - 56, atY))

        function angle(i) { return -Math.PI / 2 + i * 2 * Math.PI / Math.max(1, n) }

        // the pointer picks by direction anywhere past the hub; a click outside the ring closes
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            function at(mouse) {
                const dx = mouse.x - win.cx, dy = mouse.y - win.cy, d = Math.hypot(dx, dy)
                if (d <= win.hub / 2) return { where: "hub" }
                if (d > win.reach + 120 || win.n === 0) return { where: "out" }
                const step = 2 * Math.PI / win.n
                const a = (Math.atan2(dy, dx) + Math.PI / 2 + 2 * Math.PI) % (2 * Math.PI)
                return { where: "ring", i: Math.round(a / step) % win.n }
            }
            onPositionChanged: mouse => { const h = at(mouse); root.current = h.where === "ring" ? h.i : -1 }
            onClicked: mouse => {
                const h = at(mouse)
                if (h.where === "hub") root.back()
                else if (h.where === "ring") root.act(root.items[h.i])
                else root.leave()
            }
        }

        Item {
            id: keys
            focus: true
            Keys.onPressed: event => {
                const k = event.key, n = win.n
                event.accepted = true
                if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Tab) root.current = (root.current + 1) % Math.max(1, n)
                else if (k === Qt.Key_Left || k === Qt.Key_Up || k === Qt.Key_Backtab) root.current = root.current < 1 ? n - 1 : root.current - 1
                else if ((k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) && root.current >= 0) root.act(root.items[root.current])
                else if (k === Qt.Key_Escape || k === Qt.Key_Backspace) root.back()
                else event.accepted = false
            }
        }

        // the hub: the file, or the way back out of a ring that opened from it
        Rectangle {
            id: hubItem
            width: win.hub
            height: win.hub
            radius: width / 2
            x: win.cx - width / 2
            y: win.cy - height / 2
            color: Colors.secondary_container
            scale: grow.value
            opacity: root.folding ? 0 : 1
            Behavior on opacity { SequentialAnimation { PauseAnimation { duration: 80 } NumberAnimation { duration: 90; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } } }
            // the icon once the hub is there
            property bool landed: false
            property SpringValue grow: SpringValue { onValueChanged: if (value > 0.99) hubItem.landed = true; value: 0.6; stiffness: Look.springs.expressiveFastSpatial.stiffness; dampingRatio: Look.springs.expressiveFastSpatial.dampingRatio }
            Component.onCompleted: grow.to = Qt.binding(() => root.folding ? 0.6 : 1)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Colors.on_secondary_container
                opacity: root.current < 0 && hubHover.hovered ? Look.hover : 0
                Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
            }
            // (over the hub the ring's own mouse area may hear nothing: the pick is let go here too)
            HoverHandler { id: hubHover; onHoveredChanged: if (hovered) root.current = -1 }
            SymbolIcon {
                anchors.centerIn: parent
                text: root.opened ? "arrow_back" : "draft"
                size: 28
                color: Colors.on_secondary_container
                opacity: hubItem.landed && !root.leaving ? 1 : 0
                ContentFade on opacity {}
            }
        }

        Repeater {
            model: root.items
            delegate: Item {
                id: btn
                required property var modelData
                required property int index
                readonly property bool on: root.current === index
                readonly property real a: win.angle(index)
                readonly property string appIcon: modelData.image ? Quickshell.iconPath(modelData.image, true) : ""
                width: win.button
                height: win.button
                // out of the hub along its spoke, one after another
                x: win.cx + Math.cos(a) * win.ring * out.value - width / 2
                y: win.cy + Math.sin(a) * win.ring * out.value - height / 2
                scale: 0.5 + 0.5 * Math.min(1, out.value)
                opacity: Math.min(1, out.value * 3)
                // its icon once it is in its place
                property bool landed: false
                property real held: landed && !root.leaving ? 1 : 0
                ContentFade on held {}
                property SpringValue out: SpringValue { onValueChanged: if (value > 0.99) btn.landed = true; stiffness: Look.springs.expressiveFastSpatial.stiffness; dampingRatio: Look.springs.expressiveFastSpatial.dampingRatio }
                Timer { running: true; interval: 30 * btn.index; onTriggered: btn.out.to = Qt.binding(() => root.folding ? 0 : 1) }

                RectangularShadow {
                    anchors.fill: face
                    radius: face.radius
                    offset.y: 2
                    blur: 6
                    color: Qt.rgba(0, 0, 0, 0.25)
                }
                Rectangle {
                    id: face
                    anchors.fill: parent
                    // shape carries the pick: round → 16 px corners (M3E's selected icon button)
                    radius: btn.on ? 16 : width / 2
                    color: btn.on ? Colors.primary : Colors.surface_container_high
                    Behavior on radius { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
                    Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                }
                Image {
                    anchors.centerIn: parent
                    visible: btn.appIcon !== ""
                    width: 28
                    height: 28
                    sourceSize: Qt.size(56, 56)
                    opacity: btn.held
                    source: btn.appIcon
                }
                SymbolIcon {
                    anchors.centerIn: parent
                    visible: btn.appIcon === ""
                    text: btn.modelData.icon || ""
                    size: 24
                    opacity: btn.held
                    color: btn.on ? Colors.on_primary : Colors.on_surface_variant
                }
                // more inside: a small dot at the outer edge, where its own ring will open
                Rectangle {
                    visible: !!btn.modelData.children
                    width: 6
                    height: 6
                    radius: 3
                    opacity: btn.held
                    x: btn.width / 2 + Math.cos(btn.a) * (btn.width / 2 - 8) - 3
                    y: btn.height / 2 + Math.sin(btn.a) * (btn.height / 2 - 8) - 3
                    color: btn.on ? Colors.on_primary : Colors.on_surface_variant
                }
            }
        }

        // the label: what the picked button does, or what the hub holds
        Rectangle {
            id: label
            readonly property bool wanted: hubItem.landed && !root.leaving
            readonly property var picked: root.current >= 0 ? root.items[root.current] : null
            width: Math.min(360, words.implicitWidth + 32)
            height: words.implicitHeight + 16
            radius: Math.min(height / 2, Look.cornerLarge)
            x: win.cx - width / 2
            y: win.cy + win.reach + 16
            color: Colors.surface_container_highest
            opacity: wanted || words.opacity > 0.02 ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
            Column {
                id: words
                opacity: label.wanted && label.opacity > 0.98 ? 1 : 0
                ContentFade on opacity {}
                anchors.centerIn: parent
                width: Math.min(328, Math.max(title.implicitWidth, note.visible ? note.implicitWidth : 0))
                Txt {
                    id: title
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "labelLarge"
                    elide: Text.ElideMiddle
                    text: parent.parent.picked ? parent.parent.picked.label + (parent.parent.picked.children ? "  ›" : "")
                        : root.opened ? root.opened.label : (root.menu.title || "")
                }
                Txt {
                    id: note
                    width: parent.width
                    visible: !parent.parent.picked && !root.opened && !!root.menu.note
                    horizontalAlignment: Text.AlignHCenter
                    role: "bodySmall"
                    elide: Text.ElideRight
                    color: Colors.on_surface_variant
                    text: root.menu.note || ""
                }
            }
        }
    }
}
