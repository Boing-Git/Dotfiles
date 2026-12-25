import QtQuick
import QtQuick.Layouts

// What the local AI answered: a card with the AI's glow, which lights once as it comes and leaves
// (docs/ai-glow.md). Whatever is put in it goes under the words.
//   AiAnswer { visible: page.shown; text: page.said.answer }
Rectangle {
    id: card
    property alias text: words.text
    default property alias more: column.data

    onVisibleChanged: if (visible) glow.greet()
    Layout.fillWidth: true
    Layout.topMargin: 12
    Layout.bottomMargin: 12
    implicitHeight: column.implicitHeight + 48
    radius: Look.cornerExtraLarge
    color: Look.pane(Colors.surface_container_high)

    AiGlow { id: glow; anchors.fill: parent; z: -1; radius: card.radius; theme: [Colors.primary, Colors.tertiary, Colors.secondary] }
    AiGlow { of: glow; strength: 0.4; anchors.fill: parent; radius: card.radius }
    ColumnLayout {
        id: column
        x: 24
        y: 24
        width: parent.width - 48
        spacing: 12
        RowLayout {
            spacing: 8
            Icon { name: "auto_awesome"; size: 20; color: Colors.primary }
            Txt { text: "The local AI"; role: "labelLarge"; color: Colors.primary }
        }
        Txt { id: words; Layout.fillWidth: true; role: "bodyLarge"; wrapMode: Text.Wrap; textFormat: Text.PlainText }
    }
}
