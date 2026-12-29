import QtQuick
import QtQuick.Layouts
import "curves.js" as C

// Hyprland's animations: the tree of leaves (left), the picked leaf with its preview (middle)
// and the curve it runs on (right). Everything changes live and saves itself (Hypr.qml).
Item {
    id: page

    // ── runs, cached: lists redraw on every change ──
    property var _cache: ({})
    function runOf(curve, speed) {
        if (!curve) return C.run(null, 1)
        const key = JSON.stringify(curve) + "@" + (curve.type === "spring" ? "" : speed)
        let r = _cache[key]
        if (!r) {
            if (Object.keys(_cache).length > 300) _cache = ({})
            r = C.run(curve, speed)
            _cache[key] = r
        }
        return r
    }
    // what a leaf plays: its curve at its speed; a switched-off leaf jumps (no motion)
    function leafRun(name) {
        Hypr.revision
        const e = Hypr.effective(name)
        if (!e.enabled) return { pts: [[0, 1], [0.001, 1]], duration: 0.001, overshoot: 0, undershoot: 0, bounces: 0, settle: 0 }
        return runOf(Hypr.curveOf(e.curve), e.speed)
    }

    // the leaf whose motion the preview plays with the picked one (an open's fade, the
    // workspace leaving while the next arrives)
    function partners(l) {
        if (/^(global|windows|windowsIn|fade|fadeIn)$/.test(l)) return { a: "windowsIn", b: "fadeIn", closing: false }
        if (/^(windowsOut|fadeOut)$/.test(l)) return { a: "windowsOut", b: "fadeOut", closing: true }
        if (/^(layers|layersIn|fadeLayers|fadeLayersIn)$/.test(l)) return { a: "layersIn", b: "fadeLayersIn", closing: false }
        if (/^(layersOut|fadeLayersOut)$/.test(l)) return { a: "layersOut", b: "fadeLayersOut", closing: true }
        if (/^(workspaces|workspacesIn|workspacesOut)$/.test(l)) return { a: "workspacesIn", b: "workspacesOut", closing: false }
        if (/^(specialWorkspace|specialWorkspaceIn)$/.test(l)) return { a: "specialWorkspaceIn", b: "specialWorkspaceIn", closing: false }
        if (l === "specialWorkspaceOut") return { a: "specialWorkspaceOut", b: "specialWorkspaceOut", closing: true }
        if (/^(fadePopups|fadePopupsIn)$/.test(l)) return { a: "fadePopupsIn", b: "fadePopupsIn", closing: false }
        if (l === "fadePopupsOut") return { a: "fadePopupsOut", b: "fadePopupsOut", closing: true }
        return { a: l, b: l, closing: false }
    }

    readonly property var info: C.LEAF[Hypr.leaf]
    readonly property var eff: { Hypr.revision; return Hypr.effective(Hypr.leaf) }
    readonly property bool isOwn: { Hypr.revision; return Hypr.own(Hypr.leaf) }
    readonly property var pair: partners(Hypr.leaf)
    readonly property var heroRun: leafRun(Hypr.leaf)
    readonly property var runA: leafRun(pair.a)
    readonly property var runB: leafRun(pair.b)
    readonly property real total: Math.max(heroRun.duration, runA.duration, runB.duration)

    // the leaf as it was when picked, as the graph's ghost
    property var ghostRun: null
    function pickGhost() { ghostRun = leafRun(Hypr.leaf) }

    // ── the preview plays once per change (no endless loop: the 500th look stays calm);
    // click it to play again ──
    property real t: 0
    property bool playing: false
    function replay() { t = 0; playing = true }
    FrameAnimation {
        running: page.playing && page.visible
        onTriggered: { page.t += frameTime; if (page.t > page.total + 0.7) page.playing = false }
    }
    Timer { id: replaySoon; interval: 260; onTriggered: page.replay() }
    Connections {
        target: Hypr
        function onRevisionChanged() { replaySoon.restart() }
        function onLeafChanged() { page.pickGhost(); page.replay() }
        function onReadyChanged() { page.pickGhost(); page.replay() }
    }
    // at rest an open shows its end, a close its start
    readonly property real shownT: playing ? t : (pair.closing ? 0 : total)

    // ── M3's adaptive layout: narrower, the curve goes under the graph; narrower still, the
    // tree folds into a menu on the leaf's name ──
    readonly property bool narrow: width < 1000
    readonly property bool compact: width < 720

    // ── layout ──
    ColumnLayout {
        anchors.fill: parent
        spacing: Look.gap

        // what is being edited, and where to start from
        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            // (it gives way to the chips: elided, never wider than the page)
            ColumnLayout {
                spacing: 2
                Layout.fillWidth: true
                Layout.minimumWidth: 120
                Txt {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    role: "titleLarge"
                    text: Hypr.custom ? "Your Custom style" : Look.pretty(Hypr.startedFrom || Hypr.activeModule || "…")
                    color: Colors.on_surface
                }
                Txt {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    role: "bodyMedium"
                    text: Hypr.custom
                        ? (Hypr.startedFrom ? "Started from " + Look.pretty(Hypr.startedFrom) + ". " : "") + "Saved in hypr/modules/animations/Custom.lua"
                        : "Change anything and it becomes your Custom style"
                    color: Colors.on_surface_variant
                }
            }
            Txt {
                visible: !page.compact
                role: "bodyMedium"
                text: "Start from"
                color: Colors.on_surface_variant
            }
            Flickable {
                Layout.preferredWidth: Math.min(presetRow.implicitWidth, page.width * (page.compact ? 0.5 : 0.55))
                Layout.preferredHeight: 32
                contentWidth: presetRow.implicitWidth
                clip: true
                flickableDirection: Flickable.HorizontalFlick
                Row {
                    id: presetRow
                    spacing: 6
                    Repeater {
                        model: Hypr.styles
                        Chip {
                            required property string modelData
                            text: Look.pretty(modelData)
                            selected: Hypr.startedFrom === modelData
                            onClicked: Hypr.startFrom(modelData)
                        }
                    }
                }
                WheelHandler { onWheel: e => parent.contentX = Math.max(0, Math.min(parent.contentWidth - parent.width, parent.contentX - e.angleDelta.y)) }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Look.gap

            // ── the tree ──
            Rectangle {
                visible: !page.compact
                Layout.preferredWidth: page.width < 1150 ? 236 : 268
                Layout.fillHeight: true
                radius: Look.panel
                color: Colors.surface_container_low
                ListView {
                    id: tree
                    anchors.fill: parent
                    anchors.margins: 8
                    clip: true
                    spacing: 2
                    model: C.LEAVES
                    boundsBehavior: Flickable.StopAtBounds
                    currentIndex: C.LEAVES.findIndex(l => l.name === Hypr.leaf)
                    highlightFollowsCurrentItem: false
                    keyNavigationEnabled: true
                    delegate: Rectangle {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property string name: modelData.name
                        readonly property var e: { Hypr.revision; return Hypr.effective(name) }
                        readonly property bool own: { Hypr.revision; return Hypr.own(name) }
                        readonly property bool picked: Hypr.leaf === name
                        // an M3 two-line list item at dense density (56 px), the picked one in the
                        // full-round secondary-container indicator
                        width: ListView.view.width
                        height: 56
                        radius: height / 2
                        color: picked ? Colors.secondary_container : "transparent"
                        Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: row.picked ? Colors.on_secondary_container : Colors.on_surface
                            opacity: rowMouse.pressed ? Look.pressed : rowMouse.containsMouse ? Look.hover : 0
                            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        }
                        Item {
                            anchors.fill: parent
                            anchors.leftMargin: 16 + C.depth(row.name) * 14
                            anchors.rightMargin: 16
                            // own values: a filled dot; inherited: a ring
                            Rectangle {
                                id: dot
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8; height: 8; radius: 4
                                color: row.own ? Colors.primary : "transparent"
                                border.width: row.own ? 0 : 1.5
                                border.color: Colors.outline
                            }
                            // the name gets the whole width (deep rows had too little beside the
                            // curve); the curve goes beside its own line, the curve · time
                            Column {
                                id: words
                                anchors.left: dot.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                Txt {
                                    role: "bodyLarge"
                                    width: parent.width
                                    elide: Text.ElideRight
                                    text: row.modelData.label
                                    color: row.picked ? Colors.on_secondary_container : row.own ? Colors.on_surface : Colors.on_surface_variant
                                }
                                Txt {
                                    id: meta
                                    role: "bodySmall"
                                    font.family: Look.mono
                                    width: parent.width - (row.e.enabled ? spark.width + 6 : 0)   // (off: no curve beside it)
                                    elide: Text.ElideRight
                                    text: !row.e.enabled ? "off" + (row.own ? "" : " · from " + (row.e.from || "Hyprland"))
                                        : row.own ? row.e.curve + (Hypr.curveOf(row.e.curve) && Hypr.curveOf(row.e.curve).type === "spring" ? "" : " · " + Look.ms(row.e.speed / 10))
                                        : "from " + (C.LEAF[row.e.from] ? C.LEAF[row.e.from].label : "Hyprland")
                                    color: Colors.on_surface_variant
                                }
                            }
                            Spark {
                                id: spark
                                anchors.right: parent.right
                                y: words.y + meta.y + (meta.height - height) / 2
                                run: row.e.enabled ? page.leafRun(row.name) : null
                                muted: !row.own
                                width: 50; height: 22
                            }
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { Hypr.select(row.name); tree.forceActiveFocus() }
                        }
                    }
                    Keys.onUpPressed: if (currentIndex > 0) Hypr.select(C.LEAVES[currentIndex - 1].name)
                    Keys.onDownPressed: if (currentIndex < C.LEAVES.length - 1) Hypr.select(C.LEAVES[currentIndex + 1].name)
                }
            }

            // ── the picked leaf ──
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Look.panel
                color: Colors.surface_container
                Flickable {
                    id: benchScroll
                    anchors.fill: parent
                    anchors.margins: 20
                    contentHeight: bench.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    ColumnLayout {
                        id: bench
                        width: benchScroll.width
                        spacing: 14

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Txt {
                                visible: !page.compact
                                role: "titleLarge"
                                text: page.info ? page.info.label : ""
                                color: Colors.on_surface
                            }
                            // compact: the leaf's name opens every leaf in a menu
                            Item {
                                id: leafPick
                                visible: page.compact
                                implicitWidth: pickRow.implicitWidth + 24
                                implicitHeight: 40
                                function openMenu() { leafMenu.open(leafPick, C.LEAVES.map(l => l.name), C.LEAVES.map(l => "\u2003".repeat(C.depth(l.name)) + l.label), Hypr.leaf, n => Hypr.select(n)) }
                                activeFocusOnTab: visible
                                Keys.onReturnPressed: leafPick.openMenu()
                                Keys.onEnterPressed: leafPick.openMenu()
                                Keys.onSpacePressed: leafPick.openMenu()
                                Accessible.role: Accessible.ComboBox
                                Accessible.name: page.info ? page.info.label : ""
                                Accessible.onPressAction: leafPick.openMenu()
                                FocusRing { corner: 20 }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: Colors.on_surface
                                    opacity: pickHit.pressed ? Look.pressed : leafPick.activeFocus ? Look.focus : pickHit.containsMouse ? Look.hover : 0
                                    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                                }
                                Row {
                                    id: pickRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: page.info ? page.info.label : "" }
                                    SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: "arrow_drop_down"; size: 24; color: Colors.on_surface_variant }
                                }
                                MouseArea {
                                    id: pickHit
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: leafPick.openMenu()
                                }
                            }
                            Rectangle {
                                implicitWidth: leafName.implicitWidth + 16
                                implicitHeight: 24
                                radius: 8
                                color: Colors.surface_container_high
                                Txt {
                                    role: "bodySmall"
                                    font.family: Look.mono
                                    id: leafName
                                    anchors.centerIn: parent
                                    text: Hypr.leaf
                                    color: Colors.on_surface_variant
                                }
                            }
                            Item { Layout.fillWidth: true }
                        }
                        Txt {
                            role: "bodyMedium"
                            Layout.fillWidth: true
                            text: page.info ? page.info.help : ""
                            visible: text !== ""
                            wrapMode: Text.Wrap
                            color: Colors.on_surface_variant
                        }

                        // own values or the parent's: one choice
                        ButtonGroup {
                            readonly property string parentName: page.info && page.info.parent ? C.LEAF[page.info.parent].label : "Hyprland's default"
                            model: [{ id: "own", label: "Own values", icon: "tune" }, { id: "same", label: "Same as " + parentName, icon: "subdirectory_arrow_right" }]
                            current: page.isOwn ? "own" : "same"
                            onPicked: id => { if ((id === "own") !== page.isOwn) Hypr.setOwn(Hypr.leaf, id === "own") }
                        }

                        // ── its values (dimmed while inherited: "Own values" makes them editable) ──
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            enabled: page.isOwn
                            opacity: page.isOwn ? 1 : 0.55

                            RowLayout {
                                spacing: 12
                                Toggle { checked: page.eff.enabled; onToggled: v => Hypr.setLeaf(Hypr.leaf, "enabled", v) }
                                Txt {
                                    role: "bodyMedium"
                                    text: page.eff.enabled ? "Animated" : "Off: it happens at once"
                                    color: Colors.on_surface
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                visible: page.eff.enabled
                                Txt { role: "titleSmall"; text: "Curve"; color: Colors.on_surface }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 6
                                    Repeater {
                                        model: { Hypr.revision; return Hypr.curveNames() }
                                        Chip {
                                            required property string modelData
                                            mono: true
                                            text: modelData
                                            icon: { const c = Hypr.curveOf(modelData); return c && c.type === "spring" ? "airwave" : "conversion_path" }
                                            selected: page.eff.curve === modelData
                                            onClicked: Hypr.setLeaf(Hypr.leaf, "curve", modelData)
                                        }
                                    }
                                    Button { variant: "tonal"; size: "xs"; icon: "add"; text: "Bezier"; onClicked: Hypr.newCurve("bezier", Hypr.leaf) }
                                    Button { variant: "tonal"; size: "xs"; icon: "add"; text: "Spring"; onClicked: Hypr.newCurve("spring", Hypr.leaf) }
                                }
                            }

                            // speed: a bezier's length; a spring keeps its own time
                            Slide {
                                Layout.fillWidth: true
                                readonly property var cv: Hypr.curveOf(page.eff.curve)
                                visible: page.eff.enabled && !!cv && cv.type !== "spring"
                                label: "Length"      // (Hyprland calls it speed, but more is slower)
                                hint: "in tenths of a second: " + Look.ms(page.eff.speed / 10)
                                value: page.eff.speed
                                from: 0.5; to: 20; min: 0.01; max: 100
                                step: 0.05; decimals: 2
                                unit: "ds"
                                onMoved: v => Hypr.setLeaf(Hypr.leaf, "speed", v)
                            }
                            Txt {
                                role: "bodyMedium"
                                Layout.fillWidth: true
                                readonly property var cv: Hypr.curveOf(page.eff.curve)
                                visible: page.eff.enabled && !!cv && cv.type === "spring"
                                text: "A spring keeps its own time (the length doesn't apply): this one settles in " + Look.ms(page.heroRun.settle) + "."
                                wrapMode: Text.Wrap
                                color: Colors.on_surface_variant
                            }

                            // style, and its one extra
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                readonly property string kind: page.info ? page.info.kind : ""
                                readonly property var st: C.parseStyle(page.eff.style)
                                readonly property string extra: C.styleExtra(kind, st.base)
                                visible: page.eff.enabled && kind !== ""
                                Txt { role: "titleSmall"; text: "Style"; color: Colors.on_surface }
                                ButtonGroup {
                                    readonly property var owner: parent
                                    model: (owner.kind ? C.STYLES[owner.kind] : []).map(s => ({ id: s, label: s }))
                                    current: owner.st.base || (owner.kind === "angle" ? "once" : "")
                                    onPicked: id => Hypr.setLeaf(Hypr.leaf, "style", C.formatStyle(owner.kind, id, owner.st.side,
                                        C.styleExtra(owner.kind, id) === "percent" ? (owner.st.percent >= 0 ? owner.st.percent : C.defaultPercent(id)) : -1))
                                }
                                Slide {
                                    Layout.fillWidth: true
                                    visible: parent.extra === "percent"
                                    label: C.percentLabel(parent.st.base)
                                    hint: parent.st.base === "popin" ? "of its size" : "of the screen"
                                    value: parent.st.percent >= 0 ? parent.st.percent : C.defaultPercent(parent.st.base)
                                    from: 0; to: parent.st.base === "popin" ? 100 : 200; max: parent.st.base === "popin" ? 100 : 400
                                    step: 1; decimals: 0; unit: "%"
                                    onMoved: v => Hypr.setLeaf(Hypr.leaf, "style", C.formatStyle(parent.kind, parent.st.base, "", v))
                                }
                                ButtonGroup {
                                    readonly property var owner: parent
                                    visible: owner.extra === "side"
                                    model: C.SIDES.map(s => ({ id: s || "nearest", label: s || "nearest" }))
                                    current: owner.st.side || "nearest"
                                    onPicked: id => Hypr.setLeaf(Hypr.leaf, "style", C.formatStyle(owner.kind, "slide", id === "nearest" ? "" : id, -1))
                                }
                                Txt {
                                    role: "bodyMedium"
                                    Layout.fillWidth: true
                                    visible: parent.st.base === "loop"
                                    text: "Loop keeps Hyprland drawing every frame, even when nothing else moves: it costs power."
                                    wrapMode: Text.Wrap
                                    color: Colors.error
                                }
                            }
                        }

                        // the options that belong to this leaf (Hyprland's animation options)
                        RowLayout {
                            visible: Hypr.leaf === "workspaces" || Hypr.leaf === "workspacesIn" || Hypr.leaf === "workspacesOut"
                            spacing: 12
                            Toggle { checked: Hypr.option("workspace_wraparound"); onToggled: v => Hypr.setOption("workspace_wraparound", v) }
                            Txt { role: "bodyMedium"; text: "Wrap around: going past the last workspace comes back to the first"; color: Colors.on_surface }
                        }
                        RowLayout {
                            visible: Hypr.leaf === "windowsMove"
                            spacing: 12
                            Toggle { checked: Hypr.option("animate_manual_resizes"); onToggled: v => Hypr.setOption("animate_manual_resizes", v) }
                            Txt { role: "bodyMedium"; text: "Animate resizing with the mouse"; color: Colors.on_surface }
                        }
                        RowLayout {
                            visible: Hypr.leaf === "windowsMove"
                            spacing: 12
                            Toggle { checked: Hypr.option("animate_mouse_windowdragging"); onToggled: v => Hypr.setOption("animate_mouse_windowdragging", v) }
                            Txt { role: "bodyMedium"; text: "Animate dragging a window with the mouse"; color: Colors.on_surface }
                        }

                        // ── the preview: the desktop acting it out, and the curve with a dot ──
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 214
                            radius: Look.card
                            color: Colors.surface_container_high
                            Stage {
                                anchors.fill: parent
                                anchors.margins: 6
                                leaf: Hypr.leaf
                                a: C.valueAt(page.runA, page.shownT)
                                b: C.valueAt(page.runB, page.shownT)
                                closing: page.pair.closing
                                style: { Hypr.revision; return Hypr.effective(page.pair.a).style }
                                style2: { Hypr.revision; return Hypr.effective(page.pair.b).style }
                                loopTurn: (page.shownT / Math.max(0.05, page.heroRun.duration)) % 1
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.replay() }
                            Button {
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 12
                                variant: "tonal"
                                size: "xs"
                                icon: "replay"
                                text: "Play"
                                onClicked: page.replay()
                            }
                        }
                        Graph {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 190
                            run: page.heroRun
                            ghost: page.ghostRun && JSON.stringify(page.ghostRun.pts.slice(-1)) + page.ghostRun.duration !== JSON.stringify(page.heroRun.pts.slice(-1)) + page.heroRun.duration ? page.ghostRun : null
                            playhead: page.playing ? page.t : -1
                            // a bezier lasts exactly its speed; a spring is shown to where it settles
                            showSettle: { const c = Hypr.curveOf(page.eff.curve); return page.eff.enabled && !!c && c.type === "spring" }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Button {
                                readonly property string kind: Hypr.tryKind(Hypr.leaf)
                                enabled: kind !== "" && !Hypr.gameMode
                                icon: "play_arrow"
                                text: "Try it on the desktop"
                                onClicked: Hypr.tryOn(Hypr.leaf)
                            }
                            Txt {
                                role: "bodyMedium"
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: Hypr.gameMode ? "Game mode is on, so Hyprland isn't animating."
                                    : Hypr.tryKind(Hypr.leaf) === "workspace" ? "Goes to an empty workspace and back."
                                    : Hypr.tryKind(Hypr.leaf) === "zoom" ? "Zooms in and back out."
                                    : Hypr.tryKind(Hypr.leaf) === "" ? "This one can't be tried from here (a monitor plugged in, the screen going off, a popup)."
                                    : "Opens a test window" + (Hypr.tryKind(Hypr.leaf) === "layer" ? " layer" : "") + " for a moment."
                                color: Colors.on_surface_variant
                            }
                        }
                        // narrow: the curve, under the graph
                        CurvePanel {
                            visible: page.narrow
                            inline: true
                            Layout.fillWidth: true
                            Layout.preferredHeight: implicitHeight
                        }
                        Item { implicitHeight: 4 }
                    }
                }
            }

            // ── the curve ──
            CurvePanel {
                visible: !page.narrow
                Layout.preferredWidth: page.width < 1150 ? 320 : 360
                Layout.fillHeight: true
            }
        }
    }

    ChoiceMenu { id: leafMenu; anchors.fill: parent }
}
