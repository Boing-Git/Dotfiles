import QtQuick
import QtQuick.Layouts
import "settings"

// What a job is doing: a sheet rising over the page with the job's output as it comes, the
// error lines in the error colour, and how it ended. Hide keeps it running and shrinks the sheet
// into a pill where it stood (the bottom edge): the job's state in a line, a click grows it back.
// Close (once it's done) puts it away.
Item {
    id: sheet
    property var lines: []
    property int code: -1               // -1 while running
    property bool shown: false
    property bool docked: false         // hidden, not closed: the pill
    readonly property bool running: code < 0
    // the last line nix calls an error: what went wrong, in a sentence
    readonly property string problem: {
        if (running) return ""
        for (let i = lines.length - 1; i >= 0; i--) if (/^error:|^\s*error:/.test(lines[i])) return lines[i].replace(/^\s*error:\s*/, "")
        return ""
    }
    // the evaluation warnings a finished job printed, once each: the sheet offers to do what they say
    readonly property int warnings: {
        if (running) return 0
        const seen = {}
        for (const l of lines) { const m = /^(?:evaluation warning|trace: warning): (.*)/.exec(l); if (m) seen[m[1]] = true }
        return Object.keys(seen).length
    }
    // how a job ended, in words: what happened and what comes next (a bare "Done." says neither)
    function doneText(j) {
        if (j && j.what === "fix") return lines.length ? lines[lines.length - 1] : "Done."    // its own summary
        const said = !j ? "" : ({ switch: "Your config is running now.", boot: "Built. The computer starts with it from the next start.",
            test: "Running now. Restarting brings back what you had.", rollback: "Generation " + j.arg + " is running now, and starts by default.",
            update: "Updated. Rebuild to install the new versions.", clean: "Cleaned up: the newest " + j.arg + " are left." })[j.what]
        return said || "Done."
    }
    function add(line) {
        const l = line.replace(/\x1B\[[0-9;]*[a-zA-Z]/g, "")
        waiting.push(l)
        if (!gather.running) gather.start()
    }

    // a build says hundreds of lines a second, and each new `lines` makes the list again: they go in together
    readonly property var waiting: []
    function flush() {
        gather.stop()
        if (!waiting.length) return
        const more = waiting.splice(0)
        lines = lines.length > 4000 ? lines.slice(-3000).concat(more) : lines.concat(more)
    }
    Timer { id: gather; interval: 60; onTriggered: sheet.flush() }

    // (the job has ended: its last lines are read right away)
    onCodeChanged: if (code >= 0) flush()
    // the job's state as one icon, in the pill and on the sheet: it turns while the job runs (the
    // wait is time itself), and when it ends it stands upright (a stopped turn left the tick at any
    // angle) and pops (done) or shakes once (failed), so the end registers from the corner of an eye
    component StatusIcon: SymbolIcon {
        id: st
        required property int code          // -1 while running
        required property bool spin         // running, and the sheet is on screen
        property real shakeT: 1
        text: code < 0 ? "progress_activity" : code === 0 ? "check_circle" : "error"
        size: 24
        filled: code > 0
        color: code > 0 ? Colors.error : Colors.primary
        RotationAnimation on rotation { running: st.spin; loops: Animation.Infinite; from: 0; to: 360; duration: 1000 }
        onCodeChanged: if (code >= 0) { rotation = 0; code === 0 ? pop.restart() : shake.restart() }
        NumberAnimation { id: pop; target: st; property: "scale"; from: 0.5; to: 1; duration: Look.pop.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.pop.bezier }
        // the form-error shake, sized to an icon: a 4 px swing that dies away over 1.5 swings in 360 ms
        transform: Translate { x: -4 * Math.sin(st.shakeT * Math.PI * 3) * (1 - st.shakeT) }
        NumberAnimation { id: shake; target: st; property: "shakeT"; from: 0; to: 1; duration: 360 }
    }
    visible: opacity > 0
    opacity: shown || docked || page.opacity > 0.02 ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }

    // one surface that is the sheet or the pill: it grows and shrinks between the two in place
    Rectangle {
        id: card
        readonly property bool pill: !sheet.shown
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: pill ? 16 : 0
        readonly property real tall: pill ? 56 : Math.min(parent.height, Math.max(360, parent.height * 0.62))
        width: pill ? Math.min(parent.width, pillRow.implicitWidth + 40) : parent.width
        height: tall
        // it is the one or the other: only then what that one holds
        readonly property bool there: Math.abs(height - tall) < 2
        radius: pill ? 28 : Look.cornerExtraLarge
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        Behavior on width { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        Behavior on height { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        Behavior on radius { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        clip: true
        color: pill ? Colors.surface_container_high : Colors.surface_container_low
        Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
        border.width: 1
        border.color: Colors.outline_variant

        // ── the pill: click (or Enter) to bring the sheet back ──
        Item {
            anchors.fill: parent
            visible: opacity > 0
            opacity: card.pill && card.there ? 1 : 0
            ContentFade on opacity {}
            activeFocusOnTab: card.pill
            Keys.onReturnPressed: sheet.shown = true
            Keys.onEnterPressed: sheet.shown = true
            Keys.onSpacePressed: sheet.shown = true
            Accessible.role: Accessible.Button
            Accessible.name: (app.job ? app.job.title : "Job") + ": show its output"
            FocusRing { corner: 28 }
            Rectangle {
                anchors.fill: parent
                radius: card.radius
                color: Colors.on_surface
                opacity: back.pressed ? Look.pressed : back.containsMouse ? Look.hover : 0
                Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
            }
            MouseArea { id: back; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: sheet.shown = true }
            RowLayout {
                id: pillRow
                anchors.left: parent.left
                anchors.leftMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                StatusIcon { code: sheet.code; spin: sheet.running && sheet.visible }
                Txt {
                    Layout.maximumWidth: 420
                    role: "labelLarge"
                    elide: Text.ElideRight
                    color: sheet.code > 0 ? Colors.error : Colors.on_surface
                    text: (app.job ? app.job.title : "") + "  ·  " + (sheet.running ? "running" : sheet.code === 0 ? "done" : "failed")
                }
                SymbolIcon { size: 20; text: "expand_less"; color: Colors.on_surface_variant }
                // finished: put it away from here too
                IconButton { visible: !sheet.running; icon: "close"; tip: "Close"; onClicked: sheet.docked = false }
            }
        }

        ColumnLayout {
            id: page
            visible: opacity > 0
            opacity: !card.pill && card.there ? 1 : 0
            ContentFade on opacity {}
            // laid out at the sheet's full size always: shrinking clips it, never squeezes it
            x: 24
            y: 24
            width: sheet.width - 48
            height: Math.min(sheet.height, Math.max(360, sheet.height * 0.62)) - 48
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                StatusIcon { code: sheet.code; spin: sheet.running && sheet.visible }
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
                            // a fix ends on its own sentence, failed or not: what it did to your files
                            : sheet.code === 0 || (app.job && app.job.what === "fix") ? sheet.doneText(app.job) : (sheet.problem || "It stopped with an error (code " + sheet.code + "): the output is below.")
                    }
                }
                // the build said what to change: do it (the fix's own output lists every edit)
                Button {
                    visible: sheet.warnings > 0 && !!app.job && app.job.what !== "fix"
                    // it arrives as the job ends: a quiet fade, so the icon's pop stays the one move
                    onVisibleChanged: if (visible) appear.restart()
                    NumberAnimation on opacity { id: appear; running: false; from: 0; to: 1; duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier }
                    variant: "tonal"
                    text: "Fix " + sheet.warnings + (sheet.warnings === 1 ? " warning" : " warnings")
                    onClicked: app.start("fix", "", "Evaluation warnings", "")
                }
                Button { variant: "text"; text: sheet.running ? "Hide" : "Close"; onClicked: { sheet.docked = sheet.running; sheet.shown = false } }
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
                    delegate: SmoothText {
                        required property string modelData
                        width: log.width
                        wrapMode: Text.WrapAnywhere
                        font.family: Look.mono
                        font.pixelSize: Look.type.bodySmall[0]      // body small, in mono
                        text: modelData
                        // each line by its first word: what went wrong, the warnings (and those a fix left,
                        // so "Fix N warnings" points at something you can see), the command, what a fix did
                        color: /error:/.test(modelData) ? Colors.error
                            : /^(?:evaluation warning|trace: warning|left|still warned):/.test(modelData) ? Colors.tertiary
                            : modelData.startsWith("$ ") ? Colors.primary
                            : modelData.startsWith("fixed: ") ? Colors.on_surface
                            : Colors.on_surface_variant
                    }
                }
            }
        }
    }
}
