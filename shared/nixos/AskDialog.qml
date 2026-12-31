import QtQuick
import QtQuick.Layouts
import "settings"

// M3's basic dialog, to the token (28 px corners, surface container high, 24 px in, headline
// small, body medium, text buttons at the end): what a job will do, asked before it runs. A job
// with a phrase ("temporary rebuild") is said yes to by typing it; a root job (`what`) also asks
// for the password the first time (it stays in memory only while the window is open). A job with
// `run` is the app's own (taking a package out, a Discover card): no password, and with no phrase
// its button is the yes. `verb` names that button, `icon` / `image` head the dialog, and a job
// with neither `run` nor `what` only tells you something (Close).
Item {
    id: dlg
    readonly property var ask: app.ask
    readonly property bool open: !!ask
    // (what it asks, kept while it closes: its words don't fall out from under it)
    property var job: null
    readonly property bool canDo: !!job && (!!job.run || !!job.what)
    property bool needPassword: false
    property bool wrong: false      // the password was, the last time
    readonly property string phrase: job ? job.phrase || "" : ""
    readonly property bool said: phrase === "" || sayIt.typed.trim().toLowerCase() === phrase.toLowerCase()
    readonly property bool ready: said && (!needPassword || pwd.typed !== "")
    visible: opacity > 0
    // (what it says comes once the card is there, and is gone before the card goes)
    readonly property bool out: open || col.opacity > 0.02
    opacity: out ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
    onAskChanged: if (ask) {
        job = ask
        needPassword = !!job.what && app.password === ""
        wrong = app.wrongPassword
        pwd.clear()
        sayIt.clear()
        if (visible) Qt.callLater(focusFirst)
    }
    // (what isn't shown yet can't take the focus)
    onVisibleChanged: if (visible) Qt.callLater(focusFirst)
    function focusFirst() {
        if (!ask) return
        // a wrong password brings the dialog back: the phrase was said already
        if (wrong) pwd.focusInput()
        else if (job.phrase) sayIt.focusInput()
        else if (needPassword) pwd.focusInput()
        else card.forceActiveFocus()    // Enter says yes, Escape no
    }

    function cancel() { app.ask = null; app.wrongPassword = false }
    function confirm() {
        if (!open || !canDo || !ready && !wrong || needPassword && pwd.typed === "") return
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
        scale: dlg.out ? 1 : 0.92
        Behavior on scale { NumberAnimation { duration: Look.spatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.spatial.bezier } }
        MouseArea { anchors.fill: parent }   // a click on the card isn't a click outside

        ColumnLayout {
            id: col
            opacity: dlg.open && card.scale > 0.995 ? 1 : 0
            ContentFade on opacity {}
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 16
            SymbolIcon {
                visible: !(dlg.job && dlg.job.image)
                Layout.alignment: Qt.AlignHCenter
                text: !dlg.job ? "" : dlg.job.icon || (dlg.job.run ? "delete" : dlg.needPassword ? "lock" : "deployed_code_update")
                size: 24
                color: Colors.secondary
            }
            // an app's own icon, at the icon's 24 px (M3's dialog icon)
            Image {
                visible: !!(dlg.job && dlg.job.image)
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                source: dlg.job && dlg.job.image ? dlg.job.image : ""
                sourceSize: Qt.size(48, 48)
                smooth: true
            }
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
                visible: dlg.phrase !== "" && !dlg.wrong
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
                error: dlg.wrong
                supporting: dlg.wrong ? "That isn't it" : ""
                onSubmitted: dlg.confirm()
            }
            Row {
                Layout.alignment: Qt.AlignRight
                spacing: 8
                Button { variant: "text"; text: dlg.canDo ? "Cancel" : "Close"; onClicked: dlg.cancel() }
                Button { visible: dlg.canDo; variant: "text"; text: dlg.job ? dlg.job.verb || dlg.job.title : ""; enabled: (dlg.said || dlg.wrong) && (!dlg.needPassword || pwd.typed !== ""); onClicked: dlg.confirm() }
            }
        }
        Keys.onEscapePressed: dlg.cancel()
        Keys.onReturnPressed: dlg.canDo ? dlg.confirm() : dlg.cancel()
        Keys.onEnterPressed: dlg.canDo ? dlg.confirm() : dlg.cancel()
    }
}
