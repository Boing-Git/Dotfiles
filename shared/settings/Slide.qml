import QtQuick

// A setting with a slider: its name and a hint above, M3E's extra small slider, and the value in
// a compact outlined field beside it (type a value, Enter takes it; it may go past the slider's
// ends, up to min / max). The slider is to the token: a 16 px track, fully round at its ends and
// 2 px round beside the handle, a 4 × 44 handle bar (2 px wide while held), 6 px gaps either side
// of it and a stop dot at the end. The value shows in the field as you drag (a bubble over the handle
// would cover the setting's own words).
// `log` spreads wide ranges evenly (stiffness 10 … 2000); left and right nudge it by one step. The wheel scrolls
// the page: it never changes what happens to pass under the pointer.
Item {
    id: root
    property string label
    property string hint
    property real value: 0
    property real from: 0
    property real to: 1
    property real min: from
    property real max: to
    property real step: 0.01
    property bool log: false
    property int decimals: 2
    property string unit: ""
    // (1 line, 2 lines)
    readonly property string unitShown: unit === "lines" || unit === "characters" ? (+field.text === 1 ? unit.slice(0, -1) : unit) : unit
    // M3E has two sliders: a value with a few steps is discrete (a tick at every step, it snaps
    // to them), anything finer continuous (one stop dot at the end)
    readonly property int steps: log || step <= 0 ? 0 : Math.round((to - from) / step)
    readonly property bool discrete: steps > 0 && steps <= 20
    signal moved(real value)
    onMoved: v => { if (v !== value) Sounds.tick() }

    implicitWidth: 320
    // (no label: just the slider and its field, under a list item's own headline)
    implicitHeight: (label !== "" ? head.height + 4 : 0) + 44
    opacity: enabled ? 1 : Look.disabled

    function pos(v) {
        const c = Math.max(from, Math.min(to, v))
        return log ? Math.log(c / from) / Math.log(to / from) : (c - from) / (to - from)
    }
    function at(p) {
        p = Math.max(0, Math.min(1, p))
        return log ? from * Math.pow(to / from, p) : from + p * (to - from)
    }
    function snap(v) {
        // on a log slider a step is relative, so small values keep their resolution
        const s = log ? Math.max(step, Math.pow(10, Math.floor(Math.log(Math.max(v, 1e-6)) / Math.LN10) - 2)) : step
        const r = Math.round(v / s) * s
        return Math.max(min, Math.min(max, +r.toFixed(decimals)))
    }
    function nudge(dir) { moved(snap(log ? value * Math.pow(1.03, dir) : value + dir * step)) }
    function show(v) { const s = (+v).toFixed(decimals); return s.indexOf(".") >= 0 ? s.replace(/\.?0+$/, "") : s }

    Row {
        id: head
        visible: root.label !== ""
        spacing: 8
        height: 20
        Txt { id: labelText; role: "labelLarge"; text: root.label }
        Txt { role: "bodySmall"; text: root.hint; color: Colors.on_surface_variant; anchors.baseline: labelText.baseline }
    }

    // the value: an outlined text field, compact (40 px), 4 px corners
    Rectangle {
        id: box
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        width: Math.max(84, field.contentWidth + unitText.contentWidth + 32)
        height: 40
        radius: Look.cornerExtraSmall
        color: "transparent"
        border.width: field.activeFocus ? 2 : 1
        border.color: field.activeFocus ? Colors.primary : boxMouse.containsMouse ? Colors.on_surface : Colors.outline
        SmoothInput {
            id: field
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: unitText.left
            anchors.rightMargin: root.unit ? 4 : 0
            text: root.show(root.value)
            color: Colors.on_surface
            font.family: Look.mono
            font.pixelSize: 14
            selectByMouse: true
            selectionColor: Colors.primary
            selectedTextColor: Colors.on_primary
            horizontalAlignment: TextInput.AlignRight
            onEditingFinished: {
                const v = parseFloat(text)

                // (left as it was: nothing to send, or every click in and out would write the setting again)
                if (isFinite(v) && text !== root.show(root.value)) root.moved(Math.max(root.min, Math.min(root.max, +v.toFixed(root.decimals))))
                text = Qt.binding(() => root.show(root.value))
            }
        }
        Txt {
            id: unitText
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyMedium"
            text: root.unitShown
            color: Colors.on_surface_variant
        }
        MouseArea { id: boxMouse; anchors.fill: parent; z: -1; hoverEnabled: true; cursorShape: Qt.IBeamCursor; onClicked: field.forceActiveFocus() }
    }

    Item {
        id: track
        anchors.left: parent.left
        anchors.right: box.left
        anchors.rightMargin: 16
        anchors.bottom: parent.bottom
        height: 44
        activeFocusOnTab: true
        Keys.onLeftPressed: root.nudge(-1)
        Keys.onRightPressed: root.nudge(1)
        FocusRing { corner: 8 }
        Accessible.role: Accessible.Slider
        Accessible.name: root.label
        Accessible.onIncreaseAction: root.nudge(1)
        Accessible.onDecreaseAction: root.nudge(-1)
        readonly property real hw: drag.pressed ? 2 : 4
        readonly property real hx: root.pos(root.value) * (width - 4) + 2      // the handle's middle
        readonly property real gap: 6

        // the active part, up to the gap before the handle
        Rectangle {
            x: 0
            width: Math.max(0, track.hx - track.hw / 2 - track.gap)
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.primary
            topLeftRadius: 8; bottomLeftRadius: 8
            topRightRadius: 2; bottomRightRadius: 2
        }
        // the rest, from the gap after it
        Rectangle {
            x: Math.min(track.width, track.hx + track.hw / 2 + track.gap)
            width: Math.max(0, track.width - x)
            height: 16
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.secondary_container
            topLeftRadius: 2; bottomLeftRadius: 2
            topRightRadius: 8; bottomRightRadius: 8
            // the stop dot at its end (a continuous slider's; a discrete one has its ticks)
            Rectangle {
                visible: !root.discrete && parent.width > 12
                width: 4
                height: 4
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                anchors.rightMargin: 6
                color: Colors.on_secondary_container
            }
        }
        // a discrete slider's ticks: one 4 px dot per step, on-primary on the active part,
        // on-secondary-container on the rest, none in the gaps round the handle
        Repeater {
            model: root.discrete ? root.steps + 1 : 0
            Rectangle {
                required property int index
                readonly property real cx: index / root.steps * (track.width - 4) + 2
                readonly property real inset: index === 0 ? 4 : index === root.steps ? -4 : 0
                visible: Math.abs(cx - track.hx) > track.hw / 2 + track.gap + 2 && (track.width - 4) / root.steps >= 8
                width: 4
                height: 4
                radius: 2
                x: cx + inset - 2
                anchors.verticalCenter: parent.verticalCenter
                color: cx < track.hx ? Colors.on_primary : Colors.on_secondary_container
            }
        }
        Rectangle {
            x: track.hx - width / 2
            width: track.hw
            height: 44
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            color: Colors.primary
            Behavior on width { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        }
        MouseArea {
            id: drag
            anchors.fill: parent
            preventStealing: true           // (or the page takes the drag over and scrolls)
            cursorShape: Qt.PointingHandCursor
            function set(mx) { root.moved(root.snap(root.at((mx - 2) / Math.max(1, width - 4)))) }
            onPressed: mouse => { field.focus = false; set(mouse.x) }
            onPositionChanged: mouse => { if (pressed) set(mouse.x) }
        }
    }
}
