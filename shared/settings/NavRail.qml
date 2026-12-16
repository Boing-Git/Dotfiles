import QtQuick

// M3E's navigation rail, to the token. Expanded (a wide window): 56 px items inset 12 px, the
// picked one in a full-round secondary-container indicator, icon 24 then the label (label
// large) 12 px after it, groups under their section headers (title small). Collapsed (a narrow
// window, or the menu button): 96 px wide, 80 px items, the icon in a 56 × 32 indicator and the
// label (label medium) under it. Picked: on-secondary-container; the rest on-surface-variant.
//   model: [{ header: "Shells" }, { id, label, icon }, ...]
Item {
    id: rail
    property var model: []
    property string current: ""
    property bool expanded: true
    signal picked(string id)
    signal menuClicked()

    implicitWidth: expanded ? 280 : 96
    // only the menu button animates it: the width the window opens at is taken as it is (sliding
    // from wide to narrow as the app opened pushed every page sideways)
    property bool moved: false
    Behavior on implicitWidth { enabled: rail.moved; NumberAnimation { duration: Look.defaultSpatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.defaultSpatial.bezier } }
    clip: true

    // the menu button: open or close the labels
    IconButton {
        id: menu
        x: rail.expanded ? 16 : (96 - width) / 2
        y: 20
        icon: rail.expanded ? "menu_open" : "menu"
        tip: rail.expanded ? "Narrow the menu" : "Widen the menu"
        onClicked: { rail.moved = true; rail.menuClicked() }
    }

    Flickable {
        anchors.top: menu.bottom
        anchors.topMargin: 8
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        contentHeight: col.implicitHeight + 16
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Column {
            id: col
            width: parent.width
            spacing: rail.expanded ? 0 : 4
            Repeater {
                model: rail.model
                Item {
                    id: item
                    required property var modelData
                    readonly property bool header: !!modelData.header
                    readonly property bool on: !header && rail.current === modelData.id
                    width: col.width
                    height: header ? (rail.expanded ? 48 : 12) : rail.expanded ? 56 : 56 + 4 + 16
                    // a section header: words when expanded, a hairline when not
                    Txt {
                        visible: item.header && rail.expanded
                        x: 28
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleSmall"
                        text: item.header ? item.modelData.header : ""
                        color: Colors.on_surface_variant
                    }
                    Rectangle {
                        visible: item.header && !rail.expanded
                        width: 40
                        height: 1
                        anchors.centerIn: parent
                        color: Colors.outline_variant
                    }

                    // the indicator: the whole row (expanded) or 56 × 32 round the icon
                    Rectangle {
                        id: pill
                        visible: !item.header
                        x: rail.expanded ? 12 : (parent.width - width) / 2
                        y: rail.expanded ? 0 : 0
                        width: rail.expanded ? parent.width - 24 : 56
                        height: rail.expanded ? 56 : 32
                        radius: height / 2
                        color: item.on ? Colors.secondary_container : "transparent"
                        Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: item.on ? Colors.on_secondary_container : Colors.on_surface
                            opacity: hit.pressed ? Look.pressed : hit.containsMouse ? Look.hover : 0
                        }
                    }
                    Icon {
                        visible: !item.header
                        x: rail.expanded ? 12 + 16 : (parent.width - width) / 2
                        y: rail.expanded ? (56 - height) / 2 : (32 - height) / 2
                        name: item.header ? "" : item.modelData.icon
                        size: 24
                        filled: item.on
                        color: item.on ? Colors.on_secondary_container : Colors.on_surface_variant
                    }
                    Txt {
                        visible: !item.header
                        x: rail.expanded ? 12 + 16 + 24 + 12 : (parent.width - width) / 2
                        y: rail.expanded ? (56 - height) / 2 : 32 + 4
                        width: rail.expanded ? parent.width - x - 24 - 12 : 80
                        horizontalAlignment: rail.expanded ? Text.AlignLeft : Text.AlignHCenter
                        elide: Text.ElideRight
                        role: rail.expanded ? "labelLarge" : "labelMedium"
                        emphasized: item.on && !rail.expanded
                        text: item.header ? "" : item.modelData.label
                        color: item.on ? (rail.expanded ? Colors.on_secondary_container : Colors.secondary) : Colors.on_surface_variant
                    }
                    MouseArea {
                        id: hit
                        enabled: !item.header
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: rail.picked(item.modelData.id)
                    }
                }
            }
        }
    }
}
