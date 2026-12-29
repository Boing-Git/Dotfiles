import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "motion.js" as Motion

// The lock screen: the time, and under it the bar's three pieces. The left one takes the password, a small cookie
// for each letter, and grows with it; the middle one holds the lock on its cookie, which spins while the password is checked; the
// right one says how it stands (and is Enter for the mouse). Wrong: it shakes and the cookies drop out. Right: the
// lock opens and the pieces leave one after another, and there's your desktop.
//
// It locks from hypridle and Power → Lock (scripts/shell lock → `lock lock`), and again at once if Spotlight is
// started after a crash while this Hyprland session was locked (a note in ~/.local/state/spotlight/locked carries
// the session's signature). There is no unlock call: only the password opens it.
Scope {
    id: root

    property bool locked: false
    property string password: ""
    readonly property int count: Array.from(password).length
    property bool checking: false
    property bool wrong: false
    property bool opening: false
    property string note: ""

    // PAM's own files; SPOTLIGHT_PAM_DIR lets a test session use a test password
    readonly property string pamDir: Quickshell.env("SPOTLIGHT_PAM_DIR") || "/etc/pam.d"
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || ""
    readonly property string notePath: Settings.state + "/locked"

    function lock() {
        if (locked && !opening) return
        // (asked for again as it opens, by a suspend in that moment: it stays shut)
        go.stop()
        Sounds.play("off")
        password = ""; checking = false; wrong = false; opening = false; note = ""
        locked = true
        remember(true)
    }
    function key(event) {
        if (checking || opening) return
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { submit(); return }
        if (event.key === Qt.Key_Escape || (event.key === Qt.Key_U && (event.modifiers & Qt.ControlModifier))) { password = ""; return }
        if (event.key === Qt.Key_Backspace) { if (!wrong) password = Array.from(password).slice(0, -1).join(""); return }
        if (event.text === "" || event.text.charCodeAt(0) < 32) return
        // (typing again before the wrong ones have dropped: a new password)
        if (wrong) { password = ""; wrong = false; drop.stop() }
        note = ""
        password += event.text
    }

    property string _answer: ""
    function submit() {
        if (count === 0 || checking || wrong) return
        _answer = password
        checking = true
        pam.start()
    }
    PamContext {
        id: pam
        config: "system-auth"
        configDirectory: root.pamDir
        // the only question asked is the password
        onPamMessage: { if (pam.responseRequired) { pam.respond(root._answer); root._answer = "" } }
        onCompleted: result => {
            root.checking = false
            if (result === PamResult.Success) { Sounds.play("on"); root.opening = true; go.restart(); return }
            root.fail(result === PamResult.MaxTries ? "Wait a bit" : "Wrong")
        }
        onError: { root.checking = false; root.fail("Try again") }
    }
    function fail(why) { note = why; wrong = true; Sounds.play("wrong"); drop.restart() }
    Timer { id: drop; interval: 700; onTriggered: { root.password = ""; root.wrong = false } }
    // the pieces have left: open (a moment for the lock to be seen open, then the last piece's way out)
    Timer { id: go; interval: 260 + 2 * Ease.stagger + (Ease.calm ? Ease.fade : Ease.leave.duration); onTriggered: { root.locked = false; root.password = ""; root.opening = false; root.remember(false) } }

    // the note for a Spotlight started after a crash
    Process { id: noter }
    function remember(on) {
        if (on && session !== "") noter.exec(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"', "sh", notePath, session])
        else noter.exec(["rm", "-f", notePath])
    }
    FileView { path: root.notePath; printErrors: false; onLoaded: if (root.session !== "" && text().trim() === root.session) root.lock() }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock() }
        function isLocked(): bool { return root.locked }
    }

    WlSessionLock {
        locked: root.locked
        WlSessionLockSurface {
            id: surface
            color: Colors.surface

            // the pieces come once the surface is up
            property bool up: false
            Timer { interval: 120; running: true; onTriggered: surface.up = true }
            Timer { interval: 260; running: root.opening; onTriggered: surface.up = false }
            Connections { target: root; function onOpeningChanged() { if (!root.opening && root.locked) surface.up = true } }

            SystemClock { id: clock; precision: SystemClock.Minutes }
            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.24
                spacing: 4
                opacity: surface.up ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 300 } }
                SmoothText { anchors.horizontalCenter: parent.horizontalCenter; text: Shared.lockTimeText(clock.date); visible: text !== ""; font.pixelSize: Math.min(148, Math.round(surface.width * 0.17)); font.weight: 800; font.features: ({ tnum: 1 }); color: Colors.primary }
                SmoothText { anchors.horizontalCenter: parent.horizontalCenter; text: Shared.lockDateText(clock.date); visible: text !== ""; font.pixelSize: 22; font.weight: 600; color: Colors.on_surface_variant }
            }

            SpringValue { id: shaker; stiffness: Motion.springs.shake.stiffness; dampingRatio: Motion.springs.shake.dampingRatio; epsilon: 0.05 }
            Connections { target: root; function onWrongChanged() { if (root.wrong && !Ease.calm) shaker.kick(Ease.kick(14)) } }

            Item {
                id: row
                // (as wide as the password is long)
                readonly property real tell: Math.max(104, Math.ceil(word.implicitWidth) + 40)
                width: Math.min(parent.width - 24, Math.max(560, 28 + 26 * root.count + 24 + 106 + 2 + tell))
                Behavior on width { Move { ease: Ease.resize } }
                height: 96
                x: (parent.width - width) / 2 + shaker.value
                y: parent.height * 0.6
                readonly property real away: parent.height * 1.15 - y

                Piece {
                    id: left
                    slot: 0; here: surface.up; away: row.away
                    width: row.width - 108 - row.tell; height: row.height
                    radii: [48, 12, 12, 48]
                    color: root.wrong ? Colors.error_container : Colors.surface_container_high
                    SymbolIcon { x: 26; anchors.verticalCenter: parent.verticalCenter; text: "key"; size: 26; filled: true; color: Colors.on_surface_variant; opacity: root.count === 0 ? 1 : 0; Behavior on opacity { NumberAnimation { duration: Ease.fade } } }
                    SmoothText {
                        x: 64; width: parent.width - 80; elide: Text.ElideRight
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Password"
                        font.pixelSize: 19; font.weight: 500
                        color: Colors.on_surface_variant
                        opacity: root.count === 0 ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Ease.fade } }
                    }
                    // a cookie per letter. More than fit: the row slides on
                    Item {
                        anchors.fill: parent
                        anchors.leftMargin: 28
                        anchors.rightMargin: 16
                        clip: true
                        Repeater {
                            // (a number for a model would make them all again with each letter)
                            model: ScriptModel { values: Array.from({ length: root.count }, (_, i) => i) }
                            Cookie {
                                id: bead
                                required property int index
                                readonly property real pitch: 26
                                width: 20; height: 20
                                kind: ["App", "Setting", "Control", "Wallpaper"][Math.max(0, index) % 4]
                                color: root.wrong ? Colors.on_error_container : index % 2 ? Colors.tertiary : Colors.primary
                                turning: root.checking
                                lap: 1200
                                x: index * pitch - Math.max(0, root.count * pitch - parent.width)
                                Behavior on x { Move { ease: Ease.control } }
                                property real fall: root.wrong && !Ease.calm ? 90 : 0
                                Behavior on fall { SequentialAnimation { PauseAnimation { duration: 160 + bead.index * 24 } NumberAnimation { duration: 260; easing.type: Easing.InQuad } } }
                                y: (parent.height - height) / 2 + fall
                                scale: 0
                                Component.onCompleted: grow.start()
                                NumberAnimation { id: grow; target: bead; property: "scale"; from: 0; to: 1; duration: Ease.control.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Ease.control.bezier }
                            }
                        }
                    }
                }
                Piece {
                    slot: 1; here: surface.up; away: row.away
                    x: left.width + 2; width: 104; height: row.height
                    radii: [12, 12, 12, 12]
                    color: Colors.primary_container
                    Cookie { anchors.centerIn: parent; width: 60; height: 60; kind: root.opening ? "Setting" : root.checking ? "Control" : "App"; color: root.wrong ? Colors.error : Colors.primary; turning: true; lap: root.checking ? 1600 : 18000 }
                    SymbolIcon { anchors.centerIn: parent; text: root.opening ? "lock_open" : "lock"; size: 30; filled: true; color: root.wrong ? Colors.on_error : Colors.on_primary }
                }
                Piece {
                    slot: 2; here: surface.up; away: row.away
                    x: left.width + 108; width: row.tell; height: row.height
                    radii: enter.pressed ? [30, 30, 30, 30] : [12, 48, 48, 12]
                    color: root.count > 0 && !root.wrong ? Colors.primary : Colors.tertiary_container
                    readonly property color ink: root.count > 0 && !root.wrong ? Colors.on_primary : Colors.ink(Colors.on_tertiary_container, Colors.tertiary_container)
                    id: enterPiece
                    Column {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -3
                        spacing: 2
                        SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: root.opening ? "waving_hand" : root.checking ? "hourglass_top" : root.note !== "" ? "error" : root.count > 0 ? "arrow_forward" : "bedtime"; size: 30; filled: true; color: enterPiece.ink }
                        SmoothText {
                            id: word
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.opening ? "Hello" : root.checking ? "Checking" : root.note !== "" ? root.note : root.count > 0 ? "Unlock" : "Locked"
                            font.pixelSize: 14; font.weight: 800
                            color: enterPiece.ink
                        }
                    }
                    MouseArea { id: enter; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.submit() }
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onPressed: event => { root.key(event); event.accepted = true }
                Component.onCompleted: forceActiveFocus()
            }
        }
    }
}
