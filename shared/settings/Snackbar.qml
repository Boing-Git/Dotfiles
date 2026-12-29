import QtQuick

// M3's snackbar, to the token: inverse surface, 4 px corners, at least 48 px, 16 px in from
// the sides (8 on the button's side), body medium, at most 600 px wide. What just happened: it
// rises in, stays 4 s (an error stays until closed), and goes. show(text, kind) puts one up.
Item {
    id: bar
    property string text: ""
    property string kind: ""          // ok | busy | note | error
    readonly property bool sticky: kind === "error"

    function show(t, k) {
        if (!t) return
        text = t
        kind = k || "ok"
        shown = true
        if (sticky) life.stop(); else life.restart()
    }
    property bool shown: false

    width: Math.min(600, Math.max(280, row.implicitWidth + 16 + 8))
    height: Math.max(48, row.implicitHeight + 28)
    // (its words come once it has risen, and are gone before it goes)
    readonly property bool out: shown || row.opacity > 0.02
    opacity: out ? 1 : 0
    visible: opacity > 0
    // (its own shift, not `y`: the apps pin it to the window's bottom)
    property real rise: out ? 0 : 16
    transform: Translate { y: bar.rise }
    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    Behavior on rise { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
    Timer { id: life; interval: 4000; onTriggered: bar.shown = false }

    Rectangle {
        anchors.fill: parent
        radius: Look.cornerExtraSmall
        color: Colors.inverse_surface
    }
    Row {
        id: row
        x: 16
        opacity: bar.shown && bar.rise < 0.5 ? 1 : 0
        ContentFade on opacity {}
        anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            text: bar.kind === "error" ? "error" : bar.kind === "busy" ? "sync" : bar.kind === "note" ? "info" : "check_circle"
            size: 20
            color: bar.kind === "error" ? Colors.error_container : Colors.inverse_primary
        }
        Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 600 - 16 - 8 - 32 - 48)
            role: "bodyMedium"
            wrapMode: Text.Wrap
            text: bar.text
            color: Colors.inverse_on_surface
        }
        IconButton {
            visible: bar.sticky
            anchors.verticalCenter: parent.verticalCenter
            size: "xs"
            icon: "close"
            tint: Colors.inverse_on_surface
            onClicked: bar.shown = false
        }
    }
}
