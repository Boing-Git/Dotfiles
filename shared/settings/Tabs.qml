import QtQuick

// M3 primary tabs, to the token: fixed tabs sharing the width, 48 px, the labels in title small
// (primary when picked, on-surface-variant otherwise), under the picked one a 3 px primary
// indicator as wide as its label with 3 px top corners, a 1 px surface-variant divider beneath.
// The indicator slides between tabs on the fast spatial spring.
//   model: [{ id, label }]
Item {
    id: tabs
    property var model: []
    property string current: ""
    signal picked(string id)
    onPicked: Sounds.play("tap")

    implicitHeight: 48
    readonly property int index: Math.max(0, model.findIndex(t => t.id === current))
    // the indicator slides only to a tab you pick: a new window width (the app opening) just puts it there
    property bool snap: false
    onTabWChanged: { snap = true; Qt.callLater(() => snap = false) }
    readonly property real tabW: model.length ? width / model.length : width

    Row {
        anchors.fill: parent
        Repeater {
            id: all
            model: tabs.model
            Item {
                id: tab
                required property var modelData
                required property int index
                readonly property bool on: tabs.current === modelData.id
                activeFocusOnTab: true
                Keys.onReturnPressed: tabs.picked(modelData.id)
                Keys.onEnterPressed: tabs.picked(modelData.id)
                Keys.onSpacePressed: tabs.picked(modelData.id)
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.label
                Accessible.selected: on
                Accessible.onPressAction: tabs.picked(modelData.id)
                width: tabs.tabW
                height: tabs.height
                Rectangle {
                    anchors.fill: parent
                    color: tab.on ? Colors.primary : Colors.on_surface
                    opacity: hit.pressed ? Look.pressed : tab.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0
                    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                }
                Txt {
                    id: label
                    anchors.centerIn: parent
                    role: "titleSmall"
                    text: tab.modelData.label
                    color: tab.on ? Colors.primary : Colors.on_surface_variant
                    Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: {
                    // (the keyboard's focus may still sit on another tab, which would stay lit)
                    for (let i = 0; i < all.count; i++) all.itemAt(i).focus = false
                    tabs.picked(tab.modelData.id)
                } }
                FocusRing { corner: Look.cornerSmall }
            }
        }
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Colors.surface_variant
    }
    Rectangle {
        readonly property real labelW: Math.max(24, (rep.itemAt(tabs.index) ? rep.itemAt(tabs.index).width : 24))
        anchors.bottom: parent.bottom
        width: labelW
        height: 3
        x: tabs.index * tabs.tabW + (tabs.tabW - width) / 2
        topLeftRadius: 3
        topRightRadius: 3
        color: Colors.primary
        Behavior on x { enabled: !tabs.snap; NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        Behavior on width { enabled: !tabs.snap; NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
    }
    // the labels' widths, for the indicator
    Repeater {
        id: rep
        model: tabs.model
        Txt { required property var modelData; visible: false; role: "titleSmall"; text: modelData.label }
    }
}
