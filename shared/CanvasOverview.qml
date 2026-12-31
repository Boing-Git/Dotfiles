import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// The canvas overview (the Infinite layout's zoom out): the whole canvas at once in a panel,
// every window on the workspace drawn live and shrunk to fit, the screen's own spot outlined.
// Windows keep their real size: only this picture of them is small.
//
//   a window      click: the canvas pans to centre it (omniformis canvas show)
//                 drag: the real window moves there        × or middle click: closes it
//                 its edges and corners: drag to resize the real window
//                 (a tiled window floats first: only floating windows can be placed)
//   the background   drag: slides the picture (nothing real moves)   scroll: zooms the picture
//                    right-drag: moves the canvas, every real window together
//   the title bar    drag: moves the panel
//   the keys         arrows: the window that way   Tab: the next one   Enter: go to it   Delete: close it
//   Esc, a click outside the panel, or the bind again: closes it
//
//   qs ipc call canvas toggle     (Super + Tab, through scripts/shell ipc)
//
// Shared by the shells (shared/README.md). Styled in Material 3 Expressive from the shell's
// own colour roles (`roles`: Dial-E's Roles, Puffy's Theme, Droplet's Colors, all matugen's
// role names): surface-container steps for depth instead of lines, primary only on what the
// pointer is on, error only on close. Position and size move on springs that overshoot a
// little; colour and opacity fade fast and never bounce.
Scope {
    id: root

    // the shell's M3 colour roles (an object with surface_container, primary, ... as colours)
    property var roles: null
    // Reduce motion: the springs settle with no overshoot
    property bool calm: false
    // the shell's Sounds (none: it's silent)
    property var sounds: null
    onOpenChanged: { if (open) up = true; sounds?.play(open ? "open" : "close") }
    function role(name, fallback) { return roles && roles[name] !== undefined ? roles[name] : fallback }
    readonly property color cScrim: role("scrim", "#000000")
    readonly property color cPanel: role("surface_container", "#211f26")
    readonly property color cWell: role("surface_container_lowest", "#0f0d13")
    readonly property color cTile: role("surface_container_highest", "#36343b")
    readonly property color cChip: role("secondary_container", "#4a4458")
    readonly property color cOnChip: role("on_secondary_container", "#e8def8")
    readonly property color cOn: role("on_surface", "#e6e0e9")
    readonly property color cOnVariant: role("on_surface_variant", "#cac4d0")
    readonly property color cOutline: role("outline_variant", "#49454f")
    readonly property color cPrimary: role("primary", "#d0bcff")
    readonly property color cOnPrimary: role("on_primary", "#381e72")
    readonly property color cPrimaryContainer: role("primary_container", "#4f378b")
    readonly property color cOnPrimaryContainer: role("on_primary_container", "#eaddff")
    readonly property color cError: role("error", "#f2b8b5")
    readonly property color cOnError: role("on_error", "#601410")

    // M3 shape scale: extra-large for the panel, large for the windows, full for buttons
    readonly property real rPanel: 28
    readonly property real rWell: 20
    readonly property real rWindow: 16

    property bool open: false
    property bool up: false     // still to be seen: it closes the way it opened
    // the windows as drawn: { handle, address, x, y, w, h, ... } in canvas px, and the box
    // round them all (the screen included) they are fitted into
    property var wins: []
    property var box: ({ x: 0, y: 0, w: 1, h: 1 })
    // where the screen is on the canvas (the monitor's origin)
    property var screenRect: ({ x: 0, y: 0, w: 1, h: 1 })

    function toggle() { open ? close() : show() }
    function show() {
        if (!open) current = ""
        Hyprland.refreshToplevels()
        Hyprland.refreshMonitors()
        relist.restart()   // Hyprland answers a moment later
    }

    // (a list still being read again after a change would open it once more)
    function close() { relistLater.stop(); relist.stop(); open = false }

    // the real windows: one window moved or resized, or all of them moved together
    // A tiled window can't be put somewhere exactly (Hyprland only places floating ones), so
    // one moved or resized here floats first: it joins the canvas where it was dropped
    function floatFirst(w) {
        if (!w.floating) Hyprland.dispatch('hl.dsp.window.float({ action = "enable", window = "address:' + w.address + '" })')
    }
    function moveWindow(w, x, y) {
        floatFirst(w)
        Hyprland.dispatch('hl.dsp.window.move({ window = "address:' + w.address + '", x = ' + Math.round(x)
            + ', y = ' + Math.round(y) + ', relative = false })')
    }
    // a new size, and where its top-left corner goes (resizing from a left or top edge moves it)
    function placeWindow(w, x, y, width, height) {
        floatFirst(w)
        Hyprland.dispatch('hl.dsp.window.resize({ window = "address:' + w.address + '", x = ' + Math.round(width)
            + ', y = ' + Math.round(height) + ', relative = false })')
        Hyprland.dispatch('hl.dsp.window.move({ window = "address:' + w.address + '", x = ' + Math.round(x)
            + ', y = ' + Math.round(y) + ', relative = false })')
    }
    function goTo(w) {
        sounds?.play("tap")
        shower.exec([Quickshell.env("HOME") + "/.local/bin/omniformis", "canvas", "show", w.address])
        close()
    }

    // ── the keys ── the window they are on, by its address (the tiles are made anew after every
    // change); "" until a key is used, and again once the mouse moves
    property string current: ""
    property point mouseAt: Qt.point(-1, -1)
    function mouseMoved(p) {
        if (mouseAt.x >= 0 && Math.hypot(p.x - mouseAt.x, p.y - mouseAt.y) > 3) current = ""
        mouseAt = p
    }
    // the nearest window that way: the distance ahead plus twice the drift aside
    function neighbour(wins, from, dx, dy) {
        let best = null, least = Infinity
        for (const w of wins) {
            const x = w.x + w.w / 2 - from.x - from.w / 2, y = w.y + w.h / 2 - from.y - from.h / 2
            const ahead = x * dx + y * dy, far = ahead + 2 * Math.abs(x * dy + y * dx)
            if (ahead > 0 && far < least) { best = w; least = far }
        }
        return best
    }
    // (Tab goes through them all, the last used first: arrows can't reach one right under another)
    function press(key) {
        const byUse = wins.slice().sort((a, b) => a.focus - b.focus)
        const i = byUse.findIndex(w => w.address === current), at = byUse[Math.max(0, i)]
        const way = { [Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1] }[key]
        const next = d => byUse[(Math.max(0, i) + d + byUse.length) % byUse.length]
        if (key === Qt.Key_Escape) close()
        else if (!at) return false
        else if (way) current = (neighbour(wins, at, way[0], way[1]) || at).address
        else if (key === Qt.Key_Tab) current = next(1).address
        else if (key === Qt.Key_Backtab) current = next(-1).address
        else if (i < 0) return false
        else if (key === Qt.Key_Return || key === Qt.Key_Enter || key === Qt.Key_Space) goTo(at)
        else if (key === Qt.Key_Delete) { current = byUse.length > 1 ? next(1).address : ""; closeWindow(at) }
        else return false
        return true
    }
    function closeWindow(w) {
        sounds?.play("away")
        Hyprland.dispatch('hl.dsp.window.close({ window = "address:' + w.address + '" })')
        wins = wins.filter(o => o.address !== w.address)   // it leaves the overview as it goes
    }
    function moveCanvas(dx, dy) {
        for (const w of wins) moveWindow(w, w.x + dx, w.y + dy)
    }
    // after a change: read the windows again, as Hyprland made them
    function settle() { sounds?.play("drop"); relistLater.restart() }
    Timer { id: relistLater; interval: 60; onTriggered: root.show() }

    Timer {
        id: relist
        interval: 80
        onTriggered: {
            const m = Hyprland.focusedMonitor
            const mo = m ? (m.lastIpcObject || {}) : {}
            const ws = mo.activeWorkspace ? mo.activeWorkspace.id : (Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : -1)
            const scale = mo.scale || 1
            const sw = (mo.transform % 2 === 1 ? mo.height : mo.width) / scale || 1920
            const sh = (mo.transform % 2 === 1 ? mo.width : mo.height) / scale || 1080
            root.screenRect = { x: mo.x || 0, y: mo.y || 0, w: sw, h: sh }

            const list = []
            for (const t of Hyprland.toplevels.values) {
                const o = t.lastIpcObject
                if (!t.wayland || !o || !o.at || !o.size || o.size[0] <= 0 || o.size[1] <= 0 || o.hidden || o.mapped === false) continue
                if (!o.workspace || o.workspace.id !== ws) continue
                list.push({ handle: t.wayland, address: o.address, x: o.at[0], y: o.at[1], w: o.size[0], h: o.size[1],
                            floating: !!o.floating, focus: o.focusHistoryID ?? 0, cls: o.class || "", title: o.title || "" })
            }
            // tiled under floating, the most recently focused on top
            list.sort((a, b) => (a.floating - b.floating) || (b.focus - a.focus))

            let x0 = root.screenRect.x, y0 = root.screenRect.y
            let x1 = x0 + sw, y1 = y0 + sh
            for (const w of list) {
                x0 = Math.min(x0, w.x); y0 = Math.min(y0, w.y)
                x1 = Math.max(x1, w.x + w.w); y1 = Math.max(y1, w.y + w.h)
            }
            root.box = { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
            root.wins = list
            root.open = true
        }
    }

    IpcHandler {
        target: "canvas"
        function toggle(): void { root.toggle() }
        function open(): void { root.show() }
        function close(): void { root.close() }
    }

    Process { id: shower }

    // M3E motion: position, size and scale move on springs with a little overshoot
    // (SpringAnimation 4.5 / 0.32); colour and opacity are fast fades (150 ms) that never bounce

    LazyLoader {
        active: root.up

        PanelWindow {
            id: win
            screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) ?? Quickshell.screens[0] ?? null
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "canvas-overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { width: root.open ? win.width : 0; height: root.open ? win.height : 0 }

            // outside the panel: the scrim, a click closes
            Rectangle {
                id: scrim
                anchors.fill: parent
                color: root.cScrim
                opacity: panel.out ? 0.45 : 0
                focus: true
                Component.onCompleted: forceActiveFocus()
                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                Keys.onPressed: e => e.accepted = root.press(e.key)
                MouseArea { anchors.fill: parent; onClicked: root.close() }
            }

            // the panel: a surface container with extra-large corners, dragged by its title
            // bar; it springs up out of the screen's middle as it opens
            Rectangle {
                id: panel
                width: Math.round(win.width * 0.8)
                height: Math.round(win.height * 0.8)
                x: (win.width - width) / 2
                y: (win.height - height) / 2
                radius: root.rPanel
                color: root.cPanel
                // what it holds comes once it is there at its size, and is gone before it goes
                property bool ready: false
                property bool landed: false
                property real held: root.open && landed ? 1 : 0
                ContentFade on held {}
                readonly property bool out: ready && (root.open || held > 0.02)
                Component.onCompleted: ready = true
                onScaleChanged: if (scale > 0.99) landed = true
                onOpacityChanged: if (opacity === 0 && !root.open) Qt.callLater(() => { if (!root.open) root.up = false })
                scale: out ? 1 : 0.86
                opacity: out ? 1 : 0
                Behavior on scale { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }
                Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }

                // the title bar: title, a count chip, the hints, close
                Item {
                    id: bar
                    anchors { top: parent.top; left: parent.left; right: parent.right }
                    height: 64
                    opacity: panel.held
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        drag.target: panel
                        drag.threshold: 0
                    }
                    Row {
                        anchors { left: parent.left; leftMargin: 24; verticalCenter: parent.verticalCenter }
                        spacing: 12
                        SmoothText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Canvas"
                            color: root.cOn
                            font.pixelSize: 22      // M3 title large
                            font.weight: Font.Medium
                        }
                        // the count, as a tonal chip
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            height: 28
                            width: count.implicitWidth + 24
                            radius: 14
                            color: root.cChip
                            SmoothText {
                                id: count
                                anchors.centerIn: parent
                                text: root.wins.length + (root.wins.length === 1 ? " window" : " windows")
                                color: root.cOnChip
                                font.pixelSize: 14          // M3 labelLarge, a chip's label
                                font.weight: Font.Medium
                            }
                        }
                    }
                    Row {
                        anchors { right: shut.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        spacing: 16
                        visible: panel.width > 900
                        Repeater {
                            model: [["arrows", "keyboard", "pick a window"], ["drag", "pan_tool", "slide"], ["scroll", "zoom_in", "zoom"], ["right-drag", "open_with", "move the canvas"]]
                            Row {
                                required property var modelData
                                spacing: 6
                                SymbolIcon { text: modelData[1]; size: 16; color: root.cOnVariant; anchors.verticalCenter: parent.verticalCenter }
                                SmoothText { text: modelData[0] + ": " + modelData[2]; font.pixelSize: 12; color: root.cOnVariant; anchors.verticalCenter: parent.verticalCenter }
                            }
                        }
                    }
                    Rectangle {
                        id: shut
                        anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        readonly property real size: 40
                        readonly property bool hot: shutArea.containsMouse
                        width: size; height: size
                        // an M3 icon button: round, squaring off a little while held
                        radius: shutArea.pressed ? size * 0.3 : size / 2
                        color: "transparent"
                        Behavior on radius { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }
                        // the state layer: 8% hover, 10% pressed (M3E)
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: shut.hot ? root.cOn : root.cOnVariant
                            opacity: shutArea.pressed ? 0.10 : shutArea.containsMouse ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                        }
                        SymbolIcon {
                            anchors.centerIn: parent
                            text: "close"
                            size: shut.size * 0.5
                            color: shut.hot ? root.cOn : root.cOnVariant
                        }
                        MouseArea {
                            id: shutArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.close()
                        }
                    }
                }

                // the canvas, in a well one surface step down (containment, not a border)
                Rectangle {
                    id: well
                    anchors { top: bar.bottom; left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12; topMargin: 0 }
                    radius: root.rWell
                    color: root.cWell
                    clip: true
                    opacity: panel.held

                Item {
                    id: viewport
                    anchors.fill: parent

                    // canvas px → picture px: the whole box fitted in with a margin, never enlarged
                    readonly property real fit: Math.min(1, width * 0.88 / root.box.w, height * 0.88 / root.box.h)
                    readonly property real ox: (width - root.box.w * fit) / 2 - root.box.x * fit
                    readonly property real oy: (height - root.box.h * fit) / 2 - root.box.y * fit

                    // the background: drag slides the picture, right-drag moves the canvas
                    // (shown at once, done to the real windows when let go), scroll zooms
                    MouseArea {
                        id: bg
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.ArrowCursor
                        property point from
                        property bool moving: false
                        onPressed: m => {
                            moving = m.button === Qt.RightButton
                            from = Qt.point(m.x, m.y)
                        }
                        onPositionChanged: m => {
                            if (!pressed) return
                            if (moving) {
                                stage.shiftX = (m.x - from.x) / stage.scale
                                stage.shiftY = (m.y - from.y) / stage.scale
                            } else {
                                stage.x += m.x - from.x
                                stage.y += m.y - from.y
                                from = Qt.point(m.x, m.y)
                            }
                        }
                        onReleased: {
                            if (moving && (stage.shiftX !== 0 || stage.shiftY !== 0)) {
                                root.moveCanvas(stage.shiftX / viewport.fit, stage.shiftY / viewport.fit)
                                root.settle()
                            }
                            stage.shiftX = 0
                            stage.shiftY = 0
                            moving = false
                        }
                        // zoom round the pointer
                        onWheel: w => {
                            const z = Math.max(0.3, Math.min(4, stage.scale * (w.angleDelta.y > 0 ? 1.15 : 1 / 1.15)))
                            const k = z / stage.scale
                            stage.x = w.x - (w.x - stage.x) * k
                            stage.y = w.y - (w.y - stage.y) * k
                            stage.scale = z
                        }
                    }

                    Item {
                        id: stage
                        width: viewport.width
                        height: viewport.height
                        transformOrigin: Item.TopLeft
                        // the window the keys are on is brought into the picture (it may be zoomed in)
                        Connections {
                            target: root
                            function onCurrentChanged() {
                                const w = root.wins.find(w => w.address === root.current), z = stage.scale, m = 12
                                if (!w) return
                                const x = (viewport.ox + w.x * viewport.fit) * z, y = (viewport.oy + w.y * viewport.fit) * z
                                stage.x = Math.max(m - x, Math.min(viewport.width - m - x - w.w * viewport.fit * z, stage.x))
                                stage.y = Math.max(m - y, Math.min(viewport.height - m - y - w.h * viewport.fit * z, stage.y))
                            }
                        }
                        // the canvas being right-dragged: every window shown moved
                        property real shiftX: 0
                        property real shiftY: 0

                        // where the screen is now: an outline-variant frame with its label
                        Rectangle {
                            id: screenFrame
                            x: viewport.ox + root.screenRect.x * viewport.fit + stage.shiftX
                            y: viewport.oy + root.screenRect.y * viewport.fit + stage.shiftY
                            width: root.screenRect.w * viewport.fit
                            height: root.screenRect.h * viewport.fit
                            radius: root.rWindow
                            color: Qt.alpha(root.cOutline, 0.12)
                            border.color: root.cOutline
                            border.width: 2 / stage.scale
                            SmoothText {
                                anchors { left: parent.left; bottom: parent.top; leftMargin: 4 / stage.scale; bottomMargin: 6 / stage.scale }
                                text: "Screen"
                                color: root.cOnVariant
                                font.pixelSize: 12 / stage.scale
                                font.weight: Font.Medium
                            }
                        }

                        Repeater {
                            model: root.wins
                            delegate: Item {
                                id: thumb
                                required property var modelData
                                readonly property real homeX: viewport.ox + modelData.x * viewport.fit + stage.shiftX
                                readonly property real homeY: viewport.oy + modelData.y * viewport.fit + stage.shiftY
                                x: homeX
                                y: homeY
                                width: modelData.w * viewport.fit
                                height: modelData.h * viewport.fit
                                Accessible.role: Accessible.Button
                                Accessible.name: modelData.title || modelData.cls
                                Accessible.focused: keyed
                                Accessible.onPressAction: root.goTo(modelData)
                                readonly property bool held: hover.drag.active || sizing
                                // emphasis by size: hovered grows a little, held lifts more
                                scale: held ? 1.04 : hover.pressed ? 0.97 : hot ? 1.02 : 1
                                z: held ? 3 : hot ? 2 : 0
                                Behavior on scale { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }

                                // lifted while held: a soft scrim shadow under it
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -2 / stage.scale
                                    anchors.topMargin: 6 / stage.scale
                                    anchors.bottomMargin: -10 / stage.scale
                                    radius: root.rWindow + 4
                                    color: root.cScrim
                                    opacity: thumb.held ? 0.35 : 0
                                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                                }

                                // the window: its live picture, clipped to the large shape. A window
                                // off the screen isn't drawn by Hyprland, so it can't be captured:
                                // until it can, it's a tile with its app's icon and title. The capture
                                // is tried again now and then (it ends for good on a failure)
                                Rectangle {
                                    id: face
                                    anchors.fill: parent
                                    radius: Math.min(root.rWindow, width / 6)
                                    color: root.cTile
                                    clip: true
                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 16
                                        spacing: 8
                                        visible: !view.hasContent
                                        // the icon in a primary-container circle
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            width: Math.min(72, thumb.width * 0.4, thumb.height * 0.4)
                                            height: width
                                            radius: width / 2
                                            color: root.cPrimaryContainer
                                            Image {
                                                anchors.centerIn: parent
                                                readonly property var entry: DesktopEntries.heuristicLookup(thumb.modelData.cls)
                                                source: entry ? Quickshell.iconPath(entry.icon, true) : ""
                                                visible: source != ""
                                                width: parent.width * 0.62
                                                height: width
                                                sourceSize: Qt.size(128, 128)
                                                mipmap: true
                                            }
                                        }
                                        SmoothText {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            text: thumb.modelData.title || thumb.modelData.cls
                                            color: root.cOnVariant
                                            elide: Text.ElideRight
                                            font.pixelSize: Math.max(10, Math.min(14, thumb.height / 10))
                                            font.weight: Font.Medium
                                            visible: thumb.height > 48
                                        }
                                    }
                                    ScreencopyView {
                                        id: view
                                        anchors.fill: parent
                                        live: true
                                        property bool resting: false
                                        // shrunk from half the window's size with mipmaps, so its words don't crumble
                                        layer.enabled: hasContent
                                        layer.smooth: true
                                        layer.mipmap: true
                                        layer.textureSize: Qt.size(Math.max(width, sourceSize.width / 2), Math.max(height, sourceSize.height / 2))
                                        captureSource: resting ? null : thumb.modelData.handle
                                        Timer {
                                            interval: 1500
                                            repeat: true
                                            running: !view.hasContent
                                            onTriggered: { view.resting = true; Qt.callLater(() => view.resting = false) }
                                        }
                                    }
                                    // the state layer (M3E): primary at 8% on hover, 10% on the keys, 16% held
                                    Rectangle {
                                        anchors.fill: parent
                                        color: root.cPrimary
                                        opacity: thumb.held ? 0.16 : thumb.keyed ? 0.1 : thumb.hot ? 0.08 : 0
                                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                                    }
                                }
                                // the focus ring: primary, just outside the shape, only on what the
                                // pointer or the keys are on (primary stays rare)
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -4 / stage.scale
                                    radius: face.radius + 4 / stage.scale
                                    color: "transparent"
                                    border.color: root.cPrimary
                                    border.width: 3 / stage.scale
                                    opacity: thumb.hot || thumb.held ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                                }

                                // click: go to it; drag: the real window moves where it's let go
                                MouseArea {
                                    id: hover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                                    // the middle button closes it, as on a browser tab; only the left drags
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    drag.target: pressedButtons & Qt.MiddleButton ? null : thumb
                                    drag.threshold: 6
                                    onPositionChanged: m => root.mouseMoved(mapToItem(null, m.x, m.y))
                                    onReleased: {
                                        if (thumb.x === thumb.homeX && thumb.y === thumb.homeY) return
                                        root.moveWindow(thumb.modelData, (thumb.x - viewport.ox) / viewport.fit,
                                                        (thumb.y - viewport.oy) / viewport.fit)
                                        root.settle()
                                    }
                                    onClicked: m => {
                                        if (m.button === Qt.MiddleButton) { root.closeWindow(thumb.modelData); return }
                                        if (thumb.x !== thumb.homeX || thumb.y !== thumb.homeY) return
                                        root.goTo(thumb.modelData)
                                    }
                                }

                                // the controls show while the pointer is on the window (or on them), or the keys are
                                readonly property bool keyed: root.current === modelData.address
                                readonly property bool hot: root.current !== "" ? keyed : hover.containsMouse || closer.hot || edgeHot > 0 || sizing
                                property int edgeHot: 0

                                // close: a tonal button that turns error under the pointer
                                Rectangle {
                        id: closer
                        anchors { top: parent.top; right: parent.right; margins: 8 / stage.scale }
                        readonly property real size: 32 / stage.scale
                        readonly property bool hot: closerArea.containsMouse
                        width: size; height: size
                        // an M3 icon button: round, squaring off a little while held
                        radius: closerArea.pressed ? size * 0.3 : size / 2
                        color: hot ? root.cError : root.cTile
                        z: 3
                        opacity: thumb.hot && !hover.drag.active ? 1 : 0
                        scale: opacity
                        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                        Behavior on scale { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }
                        Behavior on radius { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                        // the state layer: 8% hover, 10% pressed (M3E)
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: closer.hot ? root.cOnError : root.cOnVariant
                            opacity: closerArea.pressed ? 0.10 : closerArea.containsMouse ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                        }
                        SymbolIcon {
                            anchors.centerIn: parent
                            text: "close"
                            size: closer.size * 0.5
                            color: closer.hot ? root.cOnError : root.cOnVariant
                        }
                        MouseArea {
                            id: closerArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.closeWindow(thumb.modelData)
                        }
                    }

                                // Resizing from any edge or corner: a band round the window's rim
                                // (the corners take both ways). Under the pointer an edge shows a
                                // primary pill handle (a corner, a primary dot). The picture follows
                                // the drag, the real window is resized (and moved, from a left or
                                // top edge) when let go
                                readonly property real rim: 12 / stage.scale
                                property bool sizing: false
                                Repeater {
                                    // [x side, y side]: -1 the left / top edge, 1 the right / bottom one, 0 neither
                                    model: [[-1, -1], [0, -1], [1, -1], [-1, 0], [1, 0], [-1, 1], [0, 1], [1, 1]]
                                    delegate: MouseArea {
                                        id: edge
                                        required property var modelData
                                        readonly property int sx: modelData[0]
                                        readonly property int sy: modelData[1]
                                        x: sx < 0 ? -thumb.rim / 2 : sx > 0 ? thumb.width - thumb.rim / 2 : thumb.rim / 2
                                        y: sy < 0 ? -thumb.rim / 2 : sy > 0 ? thumb.height - thumb.rim / 2 : thumb.rim / 2
                                        width: sx === 0 ? thumb.width - thumb.rim : thumb.rim
                                        height: sy === 0 ? thumb.height - thumb.rim : thumb.rim
                                        z: 2
                                        hoverEnabled: true
                                        cursorShape: sx === 0 ? Qt.SizeVerCursor : sy === 0 ? Qt.SizeHorCursor
                                                   : sx === sy ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                                        onContainsMouseChanged: thumb.edgeHot += containsMouse ? 1 : -1
                                        readonly property bool lit: containsMouse || pressed

                                        // the handle: a pill along an edge, a dot on a corner
                                        Rectangle {
                                            readonly property bool corner: edge.sx !== 0 && edge.sy !== 0
                                            readonly property real t: (edge.pressed ? 6 : 4) / stage.scale
                                            anchors.centerIn: parent
                                            width: corner ? 3 * t : edge.sx === 0 ? Math.min(48 / stage.scale, edge.width * 0.4) : t
                                            height: corner ? 3 * t : edge.sy === 0 ? Math.min(48 / stage.scale, edge.height * 0.4) : t
                                            radius: Math.min(width, height) / 2
                                            color: root.cPrimary
                                            opacity: edge.lit ? 1 : 0
                                            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                                            Behavior on width { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }
                                            Behavior on height { SpringAnimation { spring: 4.5; damping: root.calm ? 0.5 : 0.32; epsilon: 0.002 } }
                                        }

                                        property point from
                                        property rect start
                                        onPressed: m => {
                                            from = mapToItem(stage, m.x, m.y)
                                            start = Qt.rect(thumb.x, thumb.y, thumb.width, thumb.height)
                                            thumb.sizing = true
                                        }
                                        onPositionChanged: m => {
                                            if (!pressed) return
                                            const p = mapToItem(stage, m.x, m.y)
                                            const least = 100 * viewport.fit   // never smaller than 100 real px
                                            const dx = p.x - from.x, dy = p.y - from.y
                                            if (sx > 0) thumb.width = Math.max(least, start.width + dx)
                                            if (sy > 0) thumb.height = Math.max(least, start.height + dy)
                                            if (sx < 0) { const w = Math.max(least, start.width - dx); thumb.x = start.x + start.width - w; thumb.width = w }
                                            if (sy < 0) { const h = Math.max(least, start.height - dy); thumb.y = start.y + start.height - h; thumb.height = h }
                                        }
                                        onReleased: {
                                            thumb.sizing = false
                                            root.placeWindow(thumb.modelData, (thumb.x - viewport.ox - stage.shiftX) / viewport.fit,
                                                (thumb.y - viewport.oy - stage.shiftY) / viewport.fit,
                                                thumb.width / viewport.fit, thumb.height / viewport.fit)
                                            root.settle()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                }
            }
        }
    }
}
