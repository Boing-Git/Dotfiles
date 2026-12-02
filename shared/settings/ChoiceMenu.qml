import QtQuick
import QtQuick.Effects

// M3E's vertical menu, to the spec: surface container, 16 px corners, elevation 2, 4 px around
// its items; each item 44 px, inset 4 px with its own 12 px corners (concentric with the
// menu's), label large; the picked one a tertiary-container pill with a check in front, every
// label lined up after the check's place. 112 to 280 px wide. open(item, options, labels,
// current, pick) shows it under the item (above it when there's no room); a click outside, or
// Escape, closes it.
Item {
    id: menu
    visible: false
    z: 100

    property var options: []
    property var labels: []
    property var current
    property var _pick: null
    property real _x: 0
    property real _y: 0
    property real _h: 0

    function open(item, opts, labs, cur, pick) {
        const p = item.mapToItem(menu, item.width, 0)
        options = opts
        labels = labs || []
        current = cur
        _pick = pick
        _x = p.x
        _y = p.y
        _h = item.height
        visible = true
        list.positionViewAtIndex(Math.max(0, opts.indexOf(cur)), ListView.Center)
        list.forceActiveFocus()
    }
    function close() { visible = false }
    function labelOf(i) { return labels && labels[i] !== undefined ? labels[i] : String(options[i]) }

    MouseArea { anchors.fill: parent; onClicked: menu.close(); onWheel: wheel => wheel.accepted = true }

    RectangularShadow {
        anchors.fill: box
        radius: box.radius
        offset.y: 2
        blur: 8
        spread: 1
        color: Qt.rgba(0, 0, 0, 0.3)
    }
    Rectangle {
        id: box
        width: Math.max(112, Math.min(280, measure.implicitWidth + 4 + 12 + 20 + 12 + 16 + 4))
        height: Math.min(list.contentHeight + 8, 44 * 8 + 8)
        x: Math.max(8, Math.min(menu.width - width - 8, menu._x - width))
        y: menu._y + menu._h + 4 + height <= menu.height - 8 ? menu._y + menu._h + 4 : Math.max(8, menu._y - height - 4)
        radius: Look.cornerLarge
        color: Colors.surface_container
        clip: true
        ListView {
            id: list
            anchors.fill: parent
            anchors.margins: 4
            model: menu.options
            boundsBehavior: Flickable.StopAtBounds
            keyNavigationEnabled: true
            highlightFollowsCurrentItem: false
            Keys.onEscapePressed: menu.close()
            delegate: Item {
                id: item
                required property var modelData
                required property int index
                readonly property bool on: menu.current === modelData
                width: ListView.view.width
                height: 44
                Rectangle {
                    anchors.fill: parent
                    radius: Look.cornerMedium
                    color: item.on ? Colors.tertiary_container : "transparent"
                    Rectangle {
                        anchors.fill: parent
                        radius: parent.radius
                        color: item.on ? Colors.on_tertiary_container : Colors.on_surface
                        opacity: hit.pressed ? Look.pressed : hit.containsMouse ? Look.hover : 0
                    }
                }
                Icon {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    visible: item.on
                    name: "check"
                    size: 20
                    color: Colors.on_tertiary_container
                }
                Txt {
                    x: 12 + 20 + 12
                    width: parent.width - x - 16
                    anchors.verticalCenter: parent.verticalCenter
                    role: "labelLarge"
                    elide: Text.ElideRight
                    text: menu.labelOf(item.index)
                    color: item.on ? Colors.on_tertiary_container : Colors.on_surface
                }
                MouseArea {
                    id: hit
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { const f = menu._pick; menu.close(); if (f) f(item.modelData) }
                }
            }
        }
    }
    // the widest label, for the menu's width
    Txt {
        id: measure
        visible: false
        role: "labelLarge"
        text: { let w = ""; for (let i = 0; i < menu.options.length; i++) { const l = menu.labelOf(i); if (l.length > w.length) w = l } return w }
    }
}
