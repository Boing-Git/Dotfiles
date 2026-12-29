import QtQuick
import QtQuick.Layouts
import "settings"

// A row that opens what's under it, made only once it's open: the settings map's places and groups.
// One with nothing under it (no `count`) is a plain link: follow().
ColumnLayout {
    id: branch
    property string icon: ""
    property string label
    property int count: 0
    property bool open: false
    property int depth: 0
    property alias inside: under.sourceComponent
    signal follow()
    // a closed one joins the rows round it, an open one stands apart with what's under it (Segment.qml)
    readonly property bool listRow: !open
    Layout.fillWidth: true
    spacing: 2
    ListRow {
        segmentOf: branch
        Layout.leftMargin: branch.depth * 24
        icon: branch.icon
        label: branch.label
        clickable: true
        Accessible.description: branch.count ? branch.count + (branch.count === 1 ? " setting, " : " settings, ") + (branch.open ? "open" : "closed") : "Opens in Settings"
        onClicked: if (branch.count) branch.open = !branch.open; else branch.follow()
        Txt { visible: branch.count > 0; anchors.verticalCenter: parent.verticalCenter; role: "labelMedium"; text: branch.count; color: Colors.on_surface_variant }
        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            text: branch.count ? "expand_more" : "open_in_new"
            size: branch.count ? 24 : 20
            color: Colors.on_surface_variant
            rotation: branch.open ? 180 : 0
            Behavior on rotation { enabled: !Shared.reduceMotion; NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        }
    }
    Loader { id: under; Layout.fillWidth: true; Layout.bottomMargin: 6; active: branch.open; visible: active }
}
