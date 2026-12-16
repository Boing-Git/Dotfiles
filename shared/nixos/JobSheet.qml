import QtQuick
import QtQuick.Layouts
import "settings"

// What a job is doing: a sheet rising over the page with the job's output as it comes, the
// error lines in the error colour, and how it ended. Hide keeps it running; Close once it's done.
Item {
    id: sheet
    property var lines: []
    property int code: -1               // -1 while running
    property bool shown: false
    readonly property bool running: code < 0
    // the last line nix calls an error: what went wrong, in a sentence
    readonly property string problem: {
        for (let i = lines.length - 1; i >= 0; i--) if (/^error:|^\s*error:/.test(lines[i])) return lines[i].replace(/^\s*error:\s*/, "")
        return ""
    }
    function add(line) {
        const l = line.replace(/\x1B\[[0-9;]*[a-zA-Z]/g, "")
        lines = lines.length > 4000 ? lines.slice(-3000).concat([l]) : lines.concat([l])
    }
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }

    Rectangle {
        id: card
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.min(parent.height, Math.max(360, parent.height * 0.62))
        anchors.bottomMargin: sheet.shown ? 0 : -40
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        radius: Look.cornerExtraLarge
        color: Colors.surface_container_low
        border.width: 1
        border.color: Colors.outline_variant

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 24
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Icon {
                    name: sheet.running ? "progress_activity" : sheet.code === 0 ? "check_circle" : "error"
                    size: 24
                    filled: sheet.code > 0
                    color: sheet.running ? Colors.primary : sheet.code === 0 ? Colors.primary : Colors.error
                    RotationAnimation on rotation { running: sheet.running && sheet.visible; loops: Animation.Infinite; from: 0; to: 360; duration: 1000 }
                    onVisibleChanged: rotation = 0
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Txt { Layout.fillWidth: true; role: "titleMedium"; elide: Text.ElideRight; text: app.job ? app.job.title : "" }
                    Txt {
                        Layout.fillWidth: true
                        role: "bodyMedium"
                        elide: Text.ElideRight
                        color: sheet.code > 0 ? Colors.error : Colors.on_surface_variant
                        text: sheet.running ? (sheet.lines.length ? sheet.lines[sheet.lines.length - 1] : "Starting…")
                            : sheet.code === 0 ? "Done." : (sheet.problem || "It stopped with an error (code " + sheet.code + "): the output is below.")
                    }
                }
                Button { variant: "text"; text: sheet.running ? "Hide" : "Close"; onClicked: sheet.shown = false }
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Look.cornerLarge
                color: Colors.surface_container_highest
                ListView {
                    id: log
                    anchors.fill: parent
                    anchors.margins: 12
                    clip: true
                    model: sheet.lines
                    boundsBehavior: Flickable.StopAtBounds
                    onCountChanged: if (atYEnd || count < 3) Qt.callLater(positionViewAtEnd)
                    delegate: Text {
                        required property string modelData
                        width: log.width
                        wrapMode: Text.WrapAnywhere
                        font.family: Look.mono
                        font.pixelSize: 12
                        text: modelData
                        color: /error:/.test(modelData) ? Colors.error : modelData.startsWith("$ ") ? Colors.primary : Colors.on_surface_variant
                    }
                }
            }
        }
    }
}
