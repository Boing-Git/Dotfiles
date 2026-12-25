import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import "settings"
import "facts.js" as Facts

// A feature as an M3 outlined card (surface, 1 px outline variant, 12 px corners; hover 8 %, focus
// and press 10 %): its picture, or its icon on an M3E shape, its name and its sentence. The whole
// card is the button.
Rectangle {
    id: card
    required property var modelData
    readonly property var f: modelData
    property bool showShells: false
    function open() { Sounds.play("tap"); app.open({ feature: f.id }) }

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.preferredWidth: 1            // equal columns
    Layout.alignment: Qt.AlignTop
    implicitHeight: body.implicitHeight + 16
    radius: Look.cornerMedium
    color: Look.pane(Colors.surface)
    border.width: 1
    border.color: Colors.outline_variant
    activeFocusOnTab: true
    Keys.onSpacePressed: open()
    Keys.onReturnPressed: open()
    Keys.onEnterPressed: open()
    Accessible.role: Accessible.Button
    Accessible.name: f.name
    Accessible.description: f.say
    Accessible.onPressAction: open()
    FocusRing { corner: Look.cornerMedium }

    ColumnLayout {
        id: body
        x: 1
        y: 1
        width: parent.width - 2
        spacing: 0
        Picture {
            Layout.fillWidth: true
            Layout.preferredHeight: width * 0.56
            f: card.f
            topRadius: Look.cornerMedium - 1
        }
        Txt { Layout.fillWidth: true; Layout.margins: 16; Layout.bottomMargin: 0; role: "titleMedium"; wrapMode: Text.Wrap; text: card.f.name }
        Txt {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 4
            role: "bodyMedium"
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
            color: Colors.on_surface_variant
            text: card.f.say
        }
        Txt {
            visible: card.showShells
            Layout.fillWidth: true
            Layout.leftMargin: 16
            Layout.rightMargin: 16
            Layout.topMargin: 8
            role: "labelMedium"
            color: Colors.on_surface_variant
            text: Facts.sentence(Facts.where(app.index, card.f.shells))
        }
    }
    // the state layer, over the picture too
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Colors.on_surface
        opacity: hit.pressed ? Look.pressed : card.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0
        Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    }
    MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.open() }
}
