import QtQuick
import QtQuick.Layouts
import "settings"

// M3's basic dialog, to the token (28 px corners, surface container high, 24 px in, headline
// small, body medium, text buttons at the end): what a job will do, asked before it runs. You
// type its phrase ("temporary rebuild") to say yes; a root job also asks for the password the
// first time (it stays in memory only while the window is open). A job with `run` is the app's
// own (taking a package out): no password.
Item {
    id: dlg
    readonly property var job: app.ask
    readonly property bool needPassword: !!job && !job.run && app.password === ""
    readonly property string phrase: job ? job.phrase || "" : ""
    readonly property bool said: phrase === "" || sayIt.typed.trim().toLowerCase() === phrase
    readonly property bool ready: said && (!needPassword || pwd.typed !== "")
    visible: opacity > 0
    opacity: job ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    onJobChanged: if (job) {
        pwd.clear()
        sayIt.clear()
        // a wrong password brings the dialog back: the phrase was said already
        if (app.wrongPassword) Qt.callLater(pwd.focusInput)
        else Qt.callLater(job.phrase ? sayIt.focusInput : pwd.focusInput)
    }

    function cancel() { app.ask = null; app.wrongPassword = false }
    function confirm() {
        if (!ready && !app.wrongPassword || needPassword && pwd.typed === "") return
        if (needPassword) app.password = pwd.typed
        const j = app.ask
        app.ask = null
        app.wrongPassword = false
        if (j.run) j.run()
        else app.go(j)
    }

    Rectangle { anchors.fill: parent; color: Colors.scrim; opacity: 0.32 }
    MouseArea { anchors.fill: parent; onClicked: dlg.cancel() }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(560, Math.max(312, parent.width - 96))
        height: col.implicitHeight + 48
        radius: Look.cornerExtraLarge
        color: Colors.surface_container_high
        scale: dlg.job ? 1 : 0.92
        Behavior on scale { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        MouseArea { anchors.fill: parent }   // a click on the card isn't a click outside

        ColumnLayout {
            id: col
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 16
            Icon { Layout.alignment: Qt.AlignHCenter; name: dlg.job && dlg.job.run ? "delete" : dlg.needPassword ? "lock" : "deployed_code_update"; size: 24; color: Colors.secondary }
            Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; role: "headlineSmall"; wrapMode: Text.Wrap; text: dlg.job ? dlg.job.title : "" }
            Txt {
                Layout.fillWidth: true
                role: "bodyMedium"
                wrapMode: Text.Wrap
                color: Colors.on_surface_variant
                text: (dlg.job ? dlg.job.body : "") + (dlg.needPassword ? "\n\nIt needs your password. It's kept only while this window is open." : "")
            }
            TextField {
                id: sayIt
                visible: dlg.phrase !== "" && !app.wrongPassword
                Layout.fillWidth: true
                label: "Type \u201c" + dlg.phrase + "\u201d to go on"
                supporting: typed !== "" && !dlg.said ? "Not yet: \u201c" + dlg.phrase + "\u201d" : ""
                onSubmitted: dlg.needPassword ? pwd.focusInput() : dlg.confirm()
            }
            TextField {
                id: pwd
                visible: dlg.needPassword
                Layout.fillWidth: true
                label: "Your password"
                echoMode: TextInput.Password
                error: app.wrongPassword
                supporting: app.wrongPassword ? "That isn't it" : ""
                onSubmitted: dlg.confirm()
            }
            Row {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                Button { variant: "text"; text: "Cancel"; onClicked: dlg.cancel() }
                Button { variant: "text"; text: dlg.job ? dlg.job.title : ""; enabled: (dlg.said || app.wrongPassword) && (!dlg.needPassword || pwd.typed !== ""); onClicked: dlg.confirm() }
            }
        }
        Keys.onEscapePressed: dlg.cancel()
    }
}
