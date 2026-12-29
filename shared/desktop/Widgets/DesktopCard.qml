import QtQuick
import QtCore
import Quickshell
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives

// A desktop widget on a card, in DesktopCards.qml's window: its place, its surface (as every widget's) and what
// edit mode and a right-click do to it. `widget` is its name in Settings → Widgets.
Item {
    id: card
    required property string widget
    required property string key          // where its place is kept
    required property var panel
    required property point at            // where it starts
    default property alias content: inside.data
    readonly property real corner: Vars.corner(28)

    x: Math.min(places.posX, frame.maxX)
    y: Math.min(places.posY, frame.maxY)

    Settings {
        id: places
        category: "Desktop" + card.key + "_" + (card.panel.screen ? card.panel.screen.name : "")
        property int posX: card.at.x
        property int posY: card.at.y
        property real size: 1
    }
    Primitives.SquircleMask {
        anchors.fill: parent
        glass: true
        antialiasing: true
        color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true)
        radius: card.corner
    }
    Item { id: inside; anchors.fill: parent }
    WidgetFrame { id: frame; panel: card.panel; widget: card.widget; places: places }

    // its menu, at a page of it (a text to type needs a window that takes the keys)
    function ask(page) { DesktopEdit.asked(panel.screen, x + width * scale + 8, y, widget, page) }

    // the words on it: the big number, a title, a line, a small label
    component Big: RollText { font.weight: 1000; font.pixelSize: 72; font.variableAxes: ({ "wdth": 60, "ROND": 100 }); color: Theme.primary }
    component Title: Primitives.QsText { font.pixelSize: 16; setWeight: 700; color: Theme.on_surface; elide: Text.ElideRight }
    component Line: Primitives.QsText { font.pixelSize: 14; setWeight: 600; color: Theme.on_surface; elide: Text.ElideRight }
    component Label: Primitives.QsText { font.pixelSize: 12; setWeight: 600; color: Theme.on_surface_variant; elide: Text.ElideRight }
    // a button in it: a symbol, and words if it has any
    component Press: Primitives.Squircle {
        id: press
        property string icon: ""
        property string text: ""
        property bool main: false
        property string says: text
        signal used()
        readonly property color ink: main ? Theme.on_primary : Theme.on_secondary_container
        implicitWidth: text === "" ? 40 : row.width + 32
        height: 40
        radius: area.pressed ? 8 : height / 2
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        color: main ? Theme.primary : Theme.part(Theme.secondary_container, false, true)
        opacity: enabled ? 1 : 0.38
        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        Accessible.role: Accessible.Button
        Accessible.name: says
        Primitives.Squircle { anchors.fill: parent; radius: press.radius; color: Qt.alpha(press.ink, area.pressed ? 0.1 : area.containsMouse ? 0.08 : 0); Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
        Row {
            id: row
            anchors.centerIn: parent
            spacing: 8
            SymbolIcon { id: glyph; visible: press.icon !== ""; anchors.verticalCenter: parent.verticalCenter; text: press.icon; size: 20; color: press.ink }
            Primitives.QsText { visible: press.text !== ""; anchors.verticalCenter: parent.verticalCenter; text: press.text; font.pixelSize: 14; setWeight: 600; color: press.ink }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); glyph.pop(0.6); press.used() } }
    }
}
