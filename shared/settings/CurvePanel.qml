import QtQuick
import QtQuick.Layouts
import "curves.js" as C

// The curve the picked leaf runs on (or the one picked in its chips): its name, its shape and
// what it does. A bezier is shaped by its handles (or typed); a spring by stiffness, damping
// and mass. The dashed ghost is the curve as it was when you picked it.
Rectangle {
    id: panel
    radius: Look.panel
    color: Look.pane(Colors.surface_container_low)
    // inline (a narrow page): as tall as what it holds, inside the page's own scroll
    property bool inline: false
    implicitHeight: col.implicitHeight + 36

    readonly property string name: Hypr.curve
    readonly property var curve: { Hypr.revision; return Hypr.curveOf(name) }
    readonly property bool builtin: { Hypr.revision; return !!C.BUILTIN_CURVES[name] && !Hypr.doc.curves[name] }
    readonly property bool spring: !!curve && curve.type === "spring"
    readonly property var run: curve ? C.run(curve, spring ? 1 : Math.max(0.01, speedForGraph)) : null
    readonly property var users: { Hypr.revision; return C.usersOf(Hypr.doc, name) }
    // a bezier is drawn over the picked leaf's length when it uses it, else over 400 ms
    readonly property real speedForGraph: { Hypr.revision; const e = Hypr.effective(Hypr.leaf); return e.curve === name ? e.speed : 4 }

    // read straight from Hypr: in a change handler `curve` can still be the previous one
    property var ghost: null
    function pickGhost() { const c = Hypr.curveOf(Hypr.curve); ghost = c ? JSON.parse(JSON.stringify(c)) : null }
    onNameChanged: pickGhost()
    Connections { target: Hypr; function onReadyChanged() { panel.pickGhost() } }

    function setP(p) { Hypr.setCurve(name, { type: "bezier", p: p }) }
    function setSpring(field, v) {
        const c = { type: "spring", mass: curve.mass, stiffness: curve.stiffness, damping: curve.damping }
        c[field] = v
        Hypr.setCurve(name, c)
    }

    Flickable {
        id: scroll
        anchors.fill: parent
        anchors.margins: 18
        contentHeight: col.implicitHeight
        interactive: !panel.inline
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: col
            width: scroll.width
            spacing: 12

            Txt { role: "titleSmall"; text: "Curve"; color: Colors.on_surface_variant }

            // the name: type over it to rename (letters, digits, - and _)
            TextField {
                id: nameField
                Layout.fillWidth: true
                label: "Name"
                mono: true
                text: panel.name
                readOnly: panel.builtin
                suffix: panel.spring ? "spring" : "bezier"
                property bool nameOk: true
                error: !nameOk
                supporting: nameOk ? "" : "Letters, digits, - and _, starting with a letter, and not taken"
                onEdited: t => nameOk = C.validName(t)
                onAccepted: t => {
                    nameOk = t === panel.name || Hypr.renameCurve(panel.name, t)
                    if (nameOk) reset()
                }
            }
            // another curve picked: its name, and no complaint left from this one
            Connections { target: panel; function onNameChanged() { nameField.nameOk = true; nameField.reset() } }

            // a built-in curve can't change: a copy can
            RowLayout {
                visible: panel.builtin
                Layout.fillWidth: true
                spacing: 10
                Txt {
                    role: "bodyMedium"
                    Layout.fillWidth: true
                    text: "Built into Hyprland, so it stays as it is."
                    wrapMode: Text.Wrap
                    color: Colors.on_surface_variant
                }
                Button { variant: "tonal"; size: "xs"; icon: "content_copy"; text: "Copy to change"; onClicked: Hypr.newCurve("bezier", Hypr.own(Hypr.leaf) ? Hypr.leaf : "") }
            }

            // ── a bezier: its handles ──
            Rectangle {
                visible: !panel.spring && !!panel.curve
                Layout.fillWidth: true
                Layout.preferredHeight: width
                radius: Look.card
                color: Colors.surface_container
                BezierPad {
                    anchors.fill: parent
                    anchors.margins: 6
                    p: panel.curve && panel.curve.p ? panel.curve.p : [0, 0, 1, 1]
                    ghost: panel.ghost && panel.ghost.p && JSON.stringify(panel.ghost.p) !== JSON.stringify(p) ? panel.ghost.p : null
                    readOnly: panel.builtin
                    onMoved: p => panel.setP(p)
                }
            }
            RowLayout {
                visible: !panel.spring && !!panel.curve
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: ["x1", "y1", "x2", "y2"]
                    Rectangle {
                        id: numBox
                        required property string modelData
                        required property int index
                        Layout.fillWidth: true
                        implicitHeight: 48
                        radius: 12
                        color: num.activeFocus ? Colors.surface_container_highest : Colors.surface_container
                        border.width: num.activeFocus ? 2 : 0
                        border.color: Colors.primary
                        Txt {
                            role: "labelSmall"
                            font.family: Look.mono
                            x: 10; y: 6
                            text: numBox.modelData
                            color: Colors.on_surface_variant
                        }
                        TextInput {
                            id: num
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 8
                            text: panel.curve && panel.curve.p ? C.num(panel.curve.p[numBox.index]) : ""
                            readOnly: panel.builtin
                            color: Colors.on_surface
                            font.family: Look.mono
                            font.pixelSize: 14
                            selectByMouse: true
                            onEditingFinished: {
                                const v = parseFloat(text)
                                if (isFinite(v) && panel.curve) {
                                    const p = panel.curve.p.slice()
                                    // x is time (0 … 1); y may overshoot within Hyprland's -1 … 2
                                    p[numBox.index] = numBox.index % 2 === 0 ? Math.max(0, Math.min(1, v)) : Math.max(-1, Math.min(2, v))
                                    panel.setP(p)
                                }
                                text = Qt.binding(() => panel.curve && panel.curve.p ? C.num(panel.curve.p[numBox.index]) : "")
                            }
                        }
                    }
                }
            }

            // ── a spring: its motion and its three numbers ──
            Graph {
                visible: panel.spring
                Layout.fillWidth: true
                Layout.preferredHeight: 170
                run: panel.spring ? panel.run : null
                ghost: panel.spring && panel.ghost && panel.ghost.type === "spring" && JSON.stringify(panel.ghost) !== JSON.stringify(panel.curve) ? C.run(panel.ghost, 1) : null
            }
            Slide {
                visible: panel.spring
                Layout.fillWidth: true
                label: "Stiffness"
                hint: "higher = faster"
                value: panel.spring ? panel.curve.stiffness : 100
                from: 10; to: 2000; min: 0.51; max: 100000
                log: true; step: 1; decimals: 1
                onMoved: v => panel.setSpring("stiffness", v)
            }
            Slide {
                visible: panel.spring
                Layout.fillWidth: true
                readonly property real ratio: panel.spring ? C.dampingRatio(panel.curve) : 1
                label: "Damping"
                hint: "ratio " + ratio.toFixed(2) + (ratio >= 1 ? ": no bounce" : ": bounces")
                value: panel.spring ? panel.curve.damping : 10
                from: 1; to: 200; min: 0.51; max: 10000
                log: true; step: 0.1; decimals: 2
                onMoved: v => panel.setSpring("damping", v)
            }
            Slide {
                visible: panel.spring
                Layout.fillWidth: true
                label: "Mass"
                hint: "1 is usual: change the other two"
                value: panel.spring ? panel.curve.mass : 1
                from: 0.6; to: 10; min: 0.51; max: 100
                step: 0.1; decimals: 2
                onMoved: v => panel.setSpring("mass", v)
            }

            // ── what it does ──
            GridLayout {
                visible: !!panel.run
                Layout.fillWidth: true
                columns: 2
                columnSpacing: 8
                rowSpacing: 8
                Repeater {
                    model: panel.run ? [
                        { k: panel.spring ? "Settles in" : "Lasts", v: Look.ms(panel.spring ? panel.run.settle : panel.run.duration) },
                        { k: "Overshoot", v: (panel.run.overshoot * 100).toFixed(1) + " %" },
                        { k: "Bounces", v: String(panel.run.bounces) },
                        { k: panel.spring ? "Bounce period" : "Dips below", v: panel.spring ? (C.springPeriod(panel.curve) ? Look.ms(C.springPeriod(panel.curve)) : "none") : (panel.run.undershoot * 100).toFixed(1) + " %" }
                    ] : []
                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: 58
                        radius: Look.card
                        color: Colors.surface_container
                        Column {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Txt { role: "bodySmall"; text: modelData.k; color: Colors.on_surface_variant }
                            Txt { role: "titleLarge"; font.family: Look.mono; text: modelData.v; color: Colors.on_surface }
                        }
                    }
                }
            }
            Txt {
                role: "bodySmall"
                visible: !panel.spring && !!panel.curve
                Layout.fillWidth: true
                text: "Drawn over " + Look.ms(panel.speedForGraph / 10) + (Hypr.effective(Hypr.leaf).curve === panel.name ? ", the picked leaf's speed." : ".")
                color: Colors.on_surface_variant
            }

            // ── who uses it ──
            Txt { role: "titleSmall"; text: "Used by"; color: Colors.on_surface }
            Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: panel.users
                    Chip {
                        required property string modelData
                        mono: true
                        text: modelData
                        selected: Hypr.leaf === modelData
                        onClicked: Hypr.select(modelData)
                    }
                }
                Txt {
                    role: "bodyMedium"
                    visible: panel.users.length === 0
                    text: panel.builtin ? "Any leaf without its own curve ends up here through Everything." : "Nothing yet: pick it in a leaf's curves."
                    color: Colors.on_surface_variant
                }
            }
            Button {
                visible: !panel.builtin && panel.users.length === 0 && !!panel.curve
                variant: "outlined"
                size: "xs"
                icon: "delete"
                text: "Delete this curve"
                onClicked: Hypr.deleteCurve(panel.name)
            }
            Item { implicitHeight: 4 }
        }
    }
}
