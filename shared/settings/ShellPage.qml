import QtQuick
import QtQuick.Layouts
import "curves.js" as C

// One shell's own motion, the same way for every shell: its motion.js read through Shells
// (the groups, the names and what each one moves, all from the file), shaped here, played in
// that shell's own example next to its graph, then Apply writes the numbers back and the
// shell reloads with them.
Item {
    id: page
    property string shell: "dial-e"

    readonly property var info: C.shellInfo(shell)
    readonly property var tokens: {
        Shells.revision
        return Shells.tokens(shell).map(t => Object.assign({ label: C.labelOf(t.id, t.group) }, t))
    }
    readonly property string error: { Shells.revision; return Shells.error(shell) }
    readonly property bool ready: { Shells.revision; return Shells.ready(shell) }
    readonly property bool dirty: { Shells.revision; return Shells.dirty(shell) }
    // a fresh object each change, so the example's springs follow every edit
    readonly property var values: { Shells.revision; return Object.assign({}, Shells.valuesOf(shell)) }

    property string picked: ""
    // M3's adaptive layout: narrower, the list narrows; narrower still, it folds into a menu
    // on the value's name
    readonly property bool compact: width < 720
    readonly property var token: tokens.find(t => t.id === picked) || tokens[0] || null
    onTokensChanged: if (!tokens.find(t => t.id === picked) && tokens.length) picked = tokens[0].id

    function val(id, which) { Shells.revision; return Shells.value(shell, id, which) }
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }

    // a curve runs over the shell's length; a length is shown as the shell's first curve over it
    readonly property var lengthToken: tokens.find(t => t.kind === "duration") || null
    readonly property var firstCurve: tokens.find(t => t.kind === "curve") || null
    readonly property real baseMs: { Shells.revision; return lengthToken ? Shells.value(shell, lengthToken.id) : 300 }
    function runOf(kind, v) {
        if (v === null || v === undefined) return null
        if (kind === "spring") return C.m3eRun(v)
        if (kind === "curve") return C.easingRun(v, baseMs)
        return firstCurve ? C.easingRun(val(firstCurve.id), v) : null
    }
    readonly property var cur: token ? val(token.id) : null
    readonly property var orig: token ? val(token.id, "orig") : null
    readonly property var curRun: token ? runOf(token.kind, cur) : null
    readonly property var origRun: token && orig !== null && !same(orig, cur) ? runOf(token.kind, orig) : null

    // ── playing: the example shows the value being edited once per change (no endless loop),
    // and the graph's dot rides along the same 0 → 1 move ──
    property real clock: -1
    FrameAnimation {
        running: page.clock >= 0 && page.visible
        onTriggered: {
            page.clock += Math.min(frameTime, 0.1)
            if (!page.curRun || page.clock > page.curRun.duration + 0.2) page.clock = -1
        }
    }
    function play() { if (scene.item) scene.item.play(); clock = 0 }
    Timer { id: playSoon; interval: 240; onTriggered: page.play() }
    Connections { target: Shells; function onRevisionChanged() { if (page.visible && page.ready) playSoon.restart() } }
    onPickedChanged: playSoon.restart()

    function setSpring(field, v) { const s = Object.assign({}, page.cur); s[field] = v; Shells.set(page.shell, page.token.id, s) }

    RowLayout {
        anchors.fill: parent
        spacing: Look.gap

        // ── the tray: every value of the shell, in the file's groups ──
        Rectangle {
            visible: !page.compact
            Layout.preferredWidth: page.width < 1000 ? 240 : 300
            Layout.fillHeight: true
            radius: Look.panel
            color: Colors.surface_container_low
            ListView {
                keyNavigationEnabled: false     // (the window's arrows go from row to row: keynav.js)
                anchors.fill: parent
                anchors.margins: 8
                clip: true
                spacing: 2
                model: page.tokens
                boundsBehavior: Flickable.StopAtBounds
                section.property: "group"
                section.delegate: Txt {
                    role: "titleSmall"
                    required property string section
                    text: section
                    leftPadding: 16
                    topPadding: 12
                    bottomPadding: 4
                    color: Colors.primary
                }
                // an M3 two-line list item: 72 px, the headline in body large, the value under it in
                // body medium; picked, the full-round secondary-container indicator
                delegate: Item {
                    id: trow
                    required property var modelData
                    readonly property bool isPicked: !!page.token && page.token.id === modelData.id
                    readonly property var v: page.val(modelData.id)
                    readonly property bool unapplied: !page.same(v, page.val(modelData.id, "saved"))
                    readonly property bool fromOrig: !page.same(v, page.val(modelData.id, "orig"))
                    width: ListView.view.width
                    height: 72
                    activeFocusOnTab: visible
                    Keys.onReturnPressed: page.picked = trow.modelData.id
                    Keys.onEnterPressed: page.picked = trow.modelData.id
                    Keys.onSpacePressed: page.picked = trow.modelData.id
                    Accessible.role: Accessible.ListItem
                    Accessible.name: trow.modelData.label
                    Accessible.onPressAction: page.picked = trow.modelData.id
                    Accessible.selected: trow.isPicked
                    FocusRing { corner: 36 }
                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: trow.isPicked ? Colors.secondary_container : "transparent"
                        Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: trow.isPicked ? Colors.on_secondary_container : Colors.on_surface
                            opacity: tm.pressed ? Look.pressed : trow.activeFocus ? Look.focus : tm.containsMouse ? Look.hover : 0
                            Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        }
                    }
                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: tspark.left
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        Row {
                            spacing: 6
                            Txt {
                                role: "bodyLarge"
                                text: trow.modelData.label
                                color: trow.isPicked ? Colors.on_secondary_container : Colors.on_surface
                            }
                            // an M3 small badge: changed here, not applied yet
                            Rectangle { visible: trow.unapplied; width: 6; height: 6; radius: 3; color: Colors.error; anchors.verticalCenter: parent.verticalCenter }
                        }
                        Txt {
                            role: "bodyMedium"
                            font.family: Look.mono
                            text: C.valueText(trow.modelData.kind, trow.v)
                            color: trow.isPicked ? Colors.on_secondary_container : Colors.on_surface_variant
                        }
                    }
                    Spark {
                        id: tspark
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: 56
                        height: 24
                        run: page.runOf(trow.modelData.kind, trow.v)
                        muted: !trow.fromOrig
                    }
                    MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.picked = trow.modelData.id }
                }
            }
        }

        // ── the bench ──
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Look.panel
            color: Colors.surface_container
            Txt {
                role: "bodyLarge"
                visible: page.error !== "" || !page.ready
                anchors.centerIn: parent
                width: parent.width * 0.7
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: page.error || "Reading " + page.info.name + "'s motion…"
                color: page.error ? Colors.error : Colors.on_surface_variant
            }
            Flickable {
                id: bscroll
                visible: page.error === "" && page.ready && !!page.token
                anchors.fill: parent
                anchors.margins: 20
                contentHeight: bcol.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ColumnLayout {
                    id: bcol
                    width: bscroll.width
                    spacing: 14

                    // what it is, and where it lives
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Column {
                            Txt {
                                role: "labelMedium"
                                text: page.token ? page.token.group : ""
                                visible: text !== ""
                                color: Colors.on_surface_variant
                            }
                            Txt {
                                visible: !page.compact
                                role: "headlineSmall"
                                text: page.token ? page.token.label : ""
                                color: Colors.on_surface
                            }
                            // compact: the value's name opens all of them in a menu
                            Item {
                                id: tokenPick
                                visible: page.compact
                                implicitWidth: tokenRow.implicitWidth + 24
                                implicitHeight: 40
                                function openMenu() { tokenMenu.open(tokenPick, page.tokens.map(t => t.id), page.tokens.map(t => t.group + " · " + t.label), page.token ? page.token.id : "", id => page.picked = id) }
                                activeFocusOnTab: visible
                                Keys.onReturnPressed: tokenPick.openMenu()
                                Keys.onEnterPressed: tokenPick.openMenu()
                                Keys.onSpacePressed: tokenPick.openMenu()
                                Accessible.role: Accessible.ComboBox
                                Accessible.name: page.token ? page.token.label : ""
                                Accessible.onPressAction: tokenPick.openMenu()
                                FocusRing { corner: 20 }
                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: Colors.on_surface
                                    opacity: tokenHit.pressed ? Look.pressed : tokenPick.activeFocus ? Look.focus : tokenHit.containsMouse ? Look.hover : 0
                                    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                                }
                                Row {
                                    id: tokenRow
                                    anchors.centerIn: parent
                                    spacing: 4
                                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; text: page.token ? page.token.label : "" }
                                    SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: "arrow_drop_down"; size: 24; color: Colors.on_surface_variant }
                                }
                                MouseArea {
                                    id: tokenHit
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: tokenPick.openMenu()
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Txt {
                            role: "bodySmall"
                            font.family: Look.mono
                            Layout.alignment: Qt.AlignBottom
                            text: page.token ? page.info.file + "  ·  " + page.token.section + "." + page.token.id : ""
                            color: Colors.on_surface_variant
                            elide: Text.ElideLeft
                            Layout.maximumWidth: bcol.width * 0.55
                        }
                    }
                    Txt {
                        role: "bodyMedium"
                        visible: text !== ""
                        Layout.fillWidth: true
                        text: page.token ? page.token.help : ""
                        wrapMode: Text.Wrap
                        color: Colors.on_surface_variant
                    }

                    // its numbers: a spring's two, a curve's handles, a length
                    RowLayout {
                        visible: !!page.token && page.token.kind === "spring"
                        Layout.fillWidth: true
                        spacing: 24
                        Slide {
                            Layout.fillWidth: true
                            label: "Stiffness"
                            hint: "higher = faster"
                            value: page.cur && page.cur.stiffness !== undefined ? page.cur.stiffness : 100
                            from: 20; to: 8000; min: 1; max: 20000
                            log: true; step: 5; decimals: 0
                            onMoved: v => page.setSpring("stiffness", v)
                        }
                        Slide {
                            Layout.fillWidth: true
                            label: "Damping ratio"
                            hint: "1 = no bounce"
                            value: page.cur && page.cur.dampingRatio !== undefined ? page.cur.dampingRatio : 1
                            from: 0.05; to: 1.5; min: 0.01; max: 3
                            step: 0.01; decimals: 2
                            onMoved: v => page.setSpring("dampingRatio", v)
                        }
                    }
                    RowLayout {
                        visible: !!page.token && page.token.kind === "curve"
                        Layout.fillWidth: true
                        spacing: 16
                        Rectangle {
                            Layout.preferredWidth: 260
                            Layout.preferredHeight: 260
                            radius: Look.card
                            color: Colors.surface_container_highest
                            BezierPad {
                                anchors.fill: parent
                                anchors.margins: 6
                                p: page.token && page.token.kind === "curve" && page.cur ? page.cur : [0, 0, 1, 1]
                                ghost: page.token && page.token.kind === "curve" && page.origRun ? page.orig : null
                                onMoved: p => Shells.set(page.shell, page.token.id, p.map(n => C.round(n, 3)))
                            }
                        }
                        Txt {
                            role: "bodyMedium"
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignTop
                            text: "Drag the two handles. Every " + page.info.name + " move on this curve takes "
                                + (page.lengthToken ? "its " + page.lengthToken.label.toLowerCase() + " length (" + Math.round(page.baseMs) + " ms, on the left)" : Math.round(page.baseMs) + " ms")
                                + "; the dashed curve is " + page.info.origin + "'s own."
                            wrapMode: Text.Wrap
                            color: Colors.on_surface_variant
                        }
                    }
                    Slide {
                        visible: !!page.token && page.token.kind === "duration"
                        Layout.fillWidth: true
                        label: "Length"
                        hint: page.firstCurve ? "shown on the " + page.firstCurve.label.toLowerCase() + " curve" : ""
                        value: page.token && page.token.kind === "duration" && typeof page.cur === "number" ? page.cur : 240
                        from: 60; to: 1000; min: 10; max: 3000
                        step: 5; decimals: 0; unit: "ms"
                        onMoved: v => Shells.set(page.shell, page.token.id, Math.round(v))
                    }

                    // what it does
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Repeater {
                            model: {
                                const r = page.curRun, o = page.origRun, spring = page.token && page.token.kind === "spring"
                                if (!r) return []
                                const pct = x => (x * 100).toFixed(1) + " %"
                                return [
                                    { k: spring ? "Settles in" : "Lasts", v: Look.ms(spring ? r.settle : r.duration), was: o ? "was " + Look.ms(spring ? o.settle : o.duration) : "the original" },
                                    { k: "Overshoot", v: pct(r.overshoot), was: o ? "was " + pct(o.overshoot) : "of the move" },
                                    { k: "Bounces", v: String(r.bounces), was: "past 1 % of the move" },
                                    spring ? { k: "Bounce period", v: C.m3ePeriod(page.cur) ? Look.ms(C.m3ePeriod(page.cur)) : "none", was: "2π / ωd" }
                                           : { k: "Dips below", v: pct(r.undershoot), was: "the start" }
                                ]
                            }
                            Rectangle {
                                required property var modelData
                                Layout.fillWidth: true
                                implicitHeight: 76
                                radius: Look.card
                                color: Colors.surface_container_highest
                                Column {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 16
                                    anchors.right: parent.right
                                    anchors.rightMargin: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 1
                                    Txt { width: parent.width; elide: Text.ElideRight; role: "bodySmall"; text: modelData.k; color: Colors.on_surface_variant }
                                    Txt { width: parent.width; elide: Text.ElideRight; role: "titleLarge"; font.family: Look.mono; text: modelData.v; color: Colors.on_surface }
                                    Txt { width: parent.width; elide: Text.ElideRight; role: "labelSmall"; font.family: Look.mono; text: modelData.was; color: Colors.on_surface_variant }
                                }
                            }
                        }
                    }

                    // the shell's own example next to the graph, side by side when there's room
                    GridLayout {
                        Layout.fillWidth: true
                        columns: width > 780 ? 2 : 1
                        columnSpacing: 12
                        rowSpacing: 12
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 270
                            radius: Look.card
                            color: Colors.surface_container_highest
                            clip: true
                            Loader {
                                id: scene
                                anchors.fill: parent
                                anchors.bottomMargin: hintText.implicitHeight + 16
                                sourceComponent: page.shell === "dial-e" ? dialScene : page.shell === "puffy" ? puffyScene : page.shell === "droplet" ? dropletScene : spotlightScene
                                onLoaded: {
                                    item.values = Qt.binding(() => page.values)
                                    item.picked = Qt.binding(() => page.token ? page.token.id : "")
                                }
                            }
                            Txt {
                                id: hintText
                                role: "bodySmall"
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 10
                                anchors.bottomMargin: 8
                                text: scene.item ? scene.item.hint : ""
                                wrapMode: Text.Wrap      // (the scene ends above it)
                                color: Colors.on_surface_variant
                            }
                        }
                        Graph {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 270
                            run: page.curRun
                            ghost: page.origRun
                            showSettle: !!page.token && page.token.kind === "spring"
                            playhead: page.clock
                        }
                    }

                    // who reads it, found in the shell's files
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Txt { role: "titleSmall"; text: "Used by"; color: Colors.on_surface }
                        Txt {
                            Layout.fillWidth: true
                            readonly property var files: { Shells.revision; return page.token ? Shells.users(page.shell, page.token.id) : [] }
                            role: "bodyMedium"
                            wrapMode: Text.Wrap
                            font.family: files && files.length ? Look.mono : Look.font
                            text: !files ? "looking…" : files.length ? files.join("  ·  ") : "nothing in " + page.info.name + " reads this one yet"
                            color: Colors.on_surface_variant
                        }
                    }

                    // back to the original, and the one step that reaches the shell
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Flow {
                            Layout.fillWidth: true
                            spacing: 8
                            Button { variant: "text"; icon: "restart_alt"; text: "Back to the original"; enabled: !!page.origRun; onClicked: Shells.reset(page.shell, page.token.id) }
                            Button { variant: "text"; icon: "settings_backup_restore"; text: "All back to the originals"; onClicked: Shells.resetAll(page.shell) }
                            Button { variant: "text"; icon: "undo"; text: "Back to the file"; enabled: page.dirty; onClicked: Shells.revert(page.shell) }
                        }
                        Txt {
                            visible: page.dirty
                            role: "bodyMedium"
                            text: page.info.name + " reloads to use them"
                            color: Colors.on_surface_variant
                        }
                        Button { icon: "check"; text: "Apply to " + page.info.name; enabled: page.dirty; onClicked: Shells.apply(page.shell) }
                    }
                    Txt {
                        role: "bodySmall"
                        Layout.fillWidth: true
                        text: "The originals are " + (page.info.origin === "how it shipped" ? page.info.name + "'s numbers as it shipped" : page.info.origin + "'s own") + ": the dashed lines, and what “Back to the original” puts back."
                        wrapMode: Text.Wrap
                        color: Colors.on_surface_variant
                    }
                    Item { implicitHeight: 4 }
                }
            }
        }
    }

    ChoiceMenu { id: tokenMenu; anchors.fill: parent }
    Component { id: dialScene; DialScene {} }
    Component { id: puffyScene; PuffyScene {} }
    Component { id: dropletScene; DropletScene {} }
    Component { id: spotlightScene; SpotlightScene {} }
}
