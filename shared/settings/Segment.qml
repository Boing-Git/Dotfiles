import QtQuick

// A row's container in M3E's segmented list, to m3e-list's numbers: surface container, 2 px from
// the next row (its column's spacing), 16 px corners at the group's ends and 4 where another row
// follows, 12 under the pointer, 16 picked or focused. The state layer is mixed into its colour;
// the focus ring sits inside its edge (the next row would cover it outside). A row says it is one
// with `readonly property bool listRow: true`.
Rectangle {
    id: seg
    property MouseArea mouse: null      // what works the row; none: it only shows something
    property bool picked: false
    property Item row: parent           // the item among its neighbours, where the row is inside one
    readonly property bool live: !!mouse && mouse.enabled
    readonly property bool focused: parent.activeFocus
    readonly property real wash: !live ? 0 : mouse.pressed ? Look.pressed : focused ? Look.focus : mouse.containsMouse ? Look.hover : 0

    // is what shows right above (-1) or below (1) a row too? (it reads their y as well: a Repeater
    // moves a new row to its place without a signal, but then the rows round it move)
    function rowBeside(way) {
        if (row.listRow !== true) return false
        const all = Array.from(row.parent.children)   // (a QML list: indexOf only on a copy)
        for (let i = all.indexOf(row) + way; row.y >= 0 && i >= 0 && i < all.length; i += way)
            if (all[i].visible && all[i].height > 0) return all[i].y >= 0 && all[i].listRow === true
        return false
    }
    readonly property bool above: rowBeside(-1)
    readonly property bool below: rowBeside(1)
    property real inner: picked || focused ? Look.cornerLarge : live && mouse.containsMouse ? Look.cornerMedium : Look.cornerExtraSmall
    Behavior on inner { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }

    anchors.fill: parent
    topLeftRadius: above ? inner : Look.cornerLarge
    topRightRadius: topLeftRadius
    bottomLeftRadius: below ? inner : Look.cornerLarge
    bottomRightRadius: bottomLeftRadius
    color: Qt.tint(picked ? Colors.secondary_container : Look.pane(Colors.surface_container),
                   Look.alpha(picked ? Colors.on_secondary_container : Colors.on_surface, wash))
    Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }

    FocusRing { shown: seg.focused; anchors.margins: 0; radius: Look.cornerLarge }
}
