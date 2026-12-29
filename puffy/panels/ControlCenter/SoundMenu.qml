import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

// Sound's page (shared/Sound.qml): where it plays, which microphone listens, and each app's own volume. A click on a
// speaker or a microphone picks it; on an app, it mutes it.
DetailPage {
    id: soundMenu
    title: "Sound"
    subtitle: !Sound.output ? "No speaker" : Sound.output.audio.muted ? "Muted" : Sound.nameOf(Sound.output)
    hasToggle: !!Sound.output
    toggleOn: !!Sound.output && !Sound.output.audio.muted
    onToggled: Sound.output.audio.muted = !Sound.output.audio.muted
    maxListHeight: 560

    component Heading: QsText {
        Layout.topMargin: 14
        Layout.bottomMargin: 4
        Layout.leftMargin: 12
        font.family: Vars.fontFamily
        font.pixelSize: 14
        setWeight: 600
        color: Theme.primary
    }

    Heading { text: "Plays on"; Layout.topMargin: 0 }
    Repeater {
        model: Sound.outputs
        delegate: DetailRow {
            required property var modelData
            required property int index
            isFirst: index === 0
            isLast: index === Sound.outputs.length - 1
            selected: modelData === Sound.output
            icon: Sound.iconOf(modelData)
            title: Sound.nameOf(modelData)
            onClicked: Sound.use(modelData)
        }
    }

    Heading { text: "Microphone"; visible: Sound.inputs.length > 0 }
    Repeater {
        model: Sound.inputs
        delegate: DetailRow {
            required property var modelData
            required property int index
            isFirst: index === 0
            isLast: index === Sound.inputs.length - 1
            selected: modelData === Sound.input
            icon: "mic"
            title: Sound.nameOf(modelData)
            onClicked: Sound.use(modelData)
        }
    }

    Heading { text: "Apps" }
    // (by name: a level that moves makes the list anew, and a slider being dragged must stay)
    readonly property var appNames: Sound.apps.map(a => a.name)
    property string _names: ""
    onAppNamesChanged: _names = JSON.stringify(appNames)
    Repeater {
        model: soundMenu._names === "" ? [] : JSON.parse(soundMenu._names)
        delegate: DetailRow {
            id: appRow
            required property string modelData
            required property int index
            readonly property var app: Sound.apps.find(a => a.name === modelData) || { name: modelData, streams: [] }
            readonly property bool quiet: Sound.mutedOf(app)
            isFirst: index === 0
            isLast: index === soundMenu.appNames.length - 1
            icon: quiet ? "volume_off" : "volume_up"
            title: modelData
            subtitle: quiet ? "Muted" : Math.round(Sound.volumeOf(app) * 100) + "%"
            onClicked: Sound.toggleMute(app)
            Primitives.Slider {
                width: 260
                trackHeight: 16
                value: appRow.quiet ? 0 : Sound.volumeOf(appRow.app)
                onMoved: Sound.setVolume(appRow.app, value)
                Accessible.name: appRow.modelData + " volume"
            }
        }
    }
    QsText {
        visible: soundMenu.appNames.length === 0
        Layout.leftMargin: 12
        Layout.bottomMargin: 8
        text: "Nothing plays now. An app shows here while it makes sound."
        font.family: Vars.fontFamily
        font.pixelSize: 14
        color: Theme.on_surface_variant
    }
}
