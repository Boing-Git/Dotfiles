pragma Singleton
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Widgets
import "theme/motion.js" as Motion
import "."
import "theme"   // Shared: the lock screen's time and date (Settings app → All shells)
import "desktop/Widgets" as Widgets
import "core/primitives" as Primitives
import "mascot" as Mascots

Item {
    id: root

    // (locking after 5 idle minutes is hypridle's: its lock_cmd asks the running shell. An
    // IdleMonitor in this singleton outlived Wayland at exit and crashed every stop of Puffy)
    property string activeUser: Quickshell.env("USER") || "boing"
    property string statusMessage: ""
    property bool authError: false

    Timer {
        id: errorResetTimer
        interval: 2000
        onTriggered: {
            root.authError = false;
            root.statusMessage = "";
        }
    }

    property string _bufferedPassword: ""

    PamContext {
        id: pamContext
        config: "system-auth" 
        user: root.activeUser

        onPamMessage: {
            if (pamContext.messageIsError) {
                // (says what PAM says; the shake is onCompleted's, once per wrong password)
                root.statusMessage = pamContext.message || "Authentication failed";
                root.authError = true;
                errorResetTimer.start();
            } else if (pamContext.responseRequired && root._bufferedPassword !== "") {
                pamContext.respond(root._bufferedPassword);
                root._bufferedPassword = "";
            }
        }
        
        onCompleted: (result) => {
            if (result === PamResult.Success) {
                root._bufferedPassword = "";
                root.authError = false;
                root.statusMessage = "Welcome back!";
                Sounds.play("on");
                root.successActive();
            } else {
                root.statusMessage = "Authentication failed";
                root.authError = true;
                root.shakeActive();
                Sounds.play("wrong");
                errorResetTimer.start();
                
                pamContext.abort();
            }
        }

        onError: (error) => {
            root.statusMessage = "PAM error: " + error;
            root.authError = true;
        }
    }

    signal shakeActive()
    signal successActive()

    // from hypridle and scripts/shell lock, as every shell answers:  qs ipc call lock lock
    IpcHandler {
        target: "lock"
        function lock(): void { root.lockScreen() }
        function isLocked(): bool { return sessionLock.locked }
    }

    function lockScreen() {
        blurrer.running = true;
        Sounds.play("off");
        sessionLock.locked = true;
    }

    // ── the wallpaper behind it ── the one on screen, blurred once with ImageMagick into a small
    // file per wallpaper (no live blur: Qt 6.12's effects crash), made at start and again as it
    // locks (a new wallpaper); the lock's own colour until it's there
    property string picture: ""
    Process {
        id: blurrer
        running: true
        command: ["sh", "-c",
            'img=$(awww query 2>/dev/null | sed -n "s/.*image: //p" | head -n1); [ -f "$img" ] || exit 1; ' +
            'out=${XDG_CACHE_HOME:-$HOME/.cache}/puffy-lock/$(printf %s "$img" | md5sum | cut -c1-16).jpg; ' +
            'test -s "$out" || { mkdir -p "${out%/*}" && magick "$img" -resize "1280x720^" -blur 0x16 -quality 92 "$out.part.jpg" && mv -f "$out.part.jpg" "$out"; } && printf %s "$out"']
        stdout: StdioCollector { onStreamFinished: if (text !== "") root.picture = "file://" + text.split("/").map(encodeURIComponent).join("/") }
    }
    SystemClock { id: lockClock; precision: SystemClock.Minutes }

    WlSessionLock {
        id: sessionLock
        locked: false 

        onLockedChanged: {

            // (not the last unlock's "Welcome back!")
            if (locked) {
                errorResetTimer.stop();
                root.authError = false;
                root.statusMessage = "";
            }
            if (locked && !pamContext.active) {
                pamContext.start();
            }
        }

        surface: Component {
            WlSessionLockSurface {
                color: {
                    var c = Vars.wallpaperMaskColor;
                    if (c === "background") return Theme.background;
                    if (c === "primary") return Theme.primary;
                    if (c === "secondary") return Theme.secondary;
                    if (c === "tertiary") return Theme.tertiary;
                    if (c === "surface_variant") return Theme.surface_variant;
                    if (c === "error") return Theme.error;
                    return Theme.surface_container_lowest;
                }

                Component.onCompleted: {
                    card.passwordInput.forceActiveFocus();
                }

                // the wallpaper, blurred, and a veil of the surface over it, so the clock and the
                // field read on any picture
                Image {
                    anchors.fill: parent
                    source: root.picture
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Motion.durations.base.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                }
                Rectangle {
                    anchors.fill: parent
                    color: Theme.surface
                    opacity: 0.45
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: card.passwordInput.forceActiveFocus()
                }

                Item {
                    id: card
                    anchors.centerIn: parent
                    width: 400
                    height: 680
                    
                    property alias passwordInput: passwordInput
                    property real entranceOpacity: 0
                    property real entranceScale: 0.95
                    property real shakeOffset: 0
                    
                    opacity: entranceOpacity
                    scale: entranceScale
                    
                    Component.onCompleted: entranceAnim.start()
                    
                    ParallelAnimation {
                        id: entranceAnim
                        NumberAnimation { target: card; property: "entranceOpacity"; to: 1; duration: Motion.durations.base.duration * 1.5; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curves.emphasizedDecelerate.bezier.concat([1, 1]) }
                        NumberAnimation { target: card; property: "entranceScale"; to: 1; duration: Motion.durations.base.duration * 1.5; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curves.emphasizedDecelerate.bezier.concat([1, 1]) }
                    }

                    ParallelAnimation {
                        id: exitAnim
                        NumberAnimation { target: card; property: "entranceOpacity"; to: 0; duration: Motion.durations.base.duration * 1.5; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curves.emphasizedAccelerate.bezier.concat([1, 1]) }
                        NumberAnimation { target: card; property: "entranceScale"; to: 0.95; duration: Motion.durations.base.duration * 1.5; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.curves.emphasizedAccelerate.bezier.concat([1, 1]) }
                        onFinished: sessionLock.locked = false;
                    }

                    Connections {
                        target: root
                        function onShakeActive() {
                            shakeAnim.start();
                            passwordInput.text = "";
                        }
                        function onSuccessActive() {
                            exitAnim.start();
                        }
                    }
                    
                    Primitives.Shake { id: shakeAnim; target: card; property: "shakeOffset" }

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 48
                        
                        Item { Layout.fillHeight: true }

                        Item {
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 300
                            Layout.preferredHeight: 300

                            Widgets.AnalogClock {
                                anchors.centerIn: parent
                                width: 300
                                height: 300
                            }

                            // ── Puffy itself ── (Settings → All shells → Mascot) by the clock: it puffs
                            // up a little with each letter and dozes while nothing is typed. Pick
                            // it up and put it anywhere (until the lock opens); poke, pet or fling it
                            Mascots.Mascot {
                                id: keeper
                                width: 60
                                height: 60
                                // where you put it, from its spot by the clock
                                property point moved: Qt.point(0, 0)
                                x: parent.width - width + 14 + moved.x
                                y: parent.height - height + 10 + moved.y
                                interactive: true
                                draggable: true
                                onDragTo: p => { moved = Qt.point(p.x - width / 2 - (parent.width - width + 14), p.y - height / 2 - (parent.height - height + 10)) }
                                onPressedChanged: if (pressed) { idle = false; idleClock.restart() } else passwordInput.forceActiveFocus()
                                kind: "puffy"
                                happyColor: Theme.tertiary_container
                                sadColor: Theme.secondary_container
                                angryColor: Theme.error_container
                                calm: Vars.reduceMotion
                                body: Theme.primary_container
                                ink: Theme.on_primary_container
                                eyeWhite: Theme.primary_fixed
                                pupil: Theme.on_primary_fixed
                                accent: Theme.primary
                                visible: Vars.mascots
                                // it looks at you; while the password is typed it looks away;
                                // 15 s with nothing typed, it dozes off
                                asleep: idle && passwordInput.text.length === 0 && !root.authError && mood === ""
                                look: Qt.point(0, -0.35)
                                shy: passwordInput.text.length > 0 && !root.authError
                                shySide: 1
                                property bool idle: false
                                Timer { id: idleClock; interval: 15000; running: keeper.visible; onTriggered: keeper.idle = true }
                                // a bob per letter (and a little more puff), a flinch per
                                // deletion; it cries at a wrong password (and goes flat)
                                property int lastLength: 0
                                Connections {
                                    target: passwordInput
                                    function onTextChanged() {
                                        const n = passwordInput.text.length
                                        keeper.idle = false
                                        idleClock.restart()
                                        if (!root.authError) keeper.react(n > keeper.lastLength ? "type" : "delete")
                                        keeper.lastLength = n
                                        keeper.puffTo(Math.min(1, n / 12))
                                    }
                                }
                                Connections {
                                    target: root
                                    function onAuthErrorChanged() { if (root.authError) keeper.react("wrong") }
                                }
                            }
                        }

                        // the time and the date in words (Settings app → All shells → Lock screen)
                        SmoothText {
                            Layout.alignment: Qt.AlignHCenter
                            readonly property string t: Shared.lockTimeText(lockClock.date)
                            readonly property string d: Shared.lockDateText(lockClock.date)
                            text: t !== "" && d !== "" ? t + "  ·  " + d : t + d
                            visible: text !== ""
                            font.pixelSize: 24
                            font.weight: 500
                            color: Theme.on_surface
                        }

                        Primitives.Squircle {
                            id: passwordBox
                            Layout.alignment: Qt.AlignHCenter
                            Layout.preferredWidth: 320
                            Layout.preferredHeight: 64
                            radius: 32
                            antialiasing: true
                            color: root.authError ? Theme.error_container : Theme.surface_container_highest
                            border.color: passwordInput.activeFocus ? Theme.primary : "transparent"
                            border.width: 2
                            clip: true
                            transform: Translate { x: card.shakeOffset }
                            scale: passwordInput.activeFocus ? 1.04 : 1.0

                            Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                            Behavior on border.color { ColorAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }

                            TextInput {
                                id: passwordInput
                                anchors.fill: parent
                                opacity: 0
                                focus: true
                                echoMode: TextInput.Normal
                                onTextChanged: {
                                    if (text.length > 0 && root.authError) {
                                        root.authError = false;
                                        if (root.statusMessage === "Authentication failed" || root.statusMessage.startsWith("PAM error")) {
                                            root.statusMessage = "";
                                        }
                                    }
                                    let len = text.length;
                                    while (shapeModel.count < len) {
                                        shapeModel.append({});
                                    }
                                    while (shapeModel.count > len) {
                                        shapeModel.remove(shapeModel.count - 1);
                                    }
                                }
                                onAccepted: {
                                    if (text.length > 0) {

                                        // (the last error's timer would clear this try's words)
                                        errorResetTimer.stop();
                                        root.authError = false;
                                        root.statusMessage = "Authenticating...";
                                        if (pamContext.active && pamContext.responseRequired) {
                                            pamContext.respond(text);
                                        } else {
                                            root._bufferedPassword = text;
                                            if (!pamContext.active) {
                                                pamContext.start();
                                            }
                                        }
                                        text = "";
                                    }
                                }
                            }

                            Primitives.M3Shapes { id: m3 }
                            
                            QsText {
                                text: "Enter password"
                                color: Theme.on_surface_variant
                                font.family: Vars.fontFamily
                                font.pixelSize: 16
                                anchors.centerIn: parent
                                // until something is typed (the field holds the keys from the start,
                                // so hiding it on focus left an empty pill with no hint)
                                visible: passwordInput.text.length === 0
                            }
                            
                            ListModel {
                                id: shapeModel
                            }
                            
                            ListView {
                                id: shapeList
                                anchors.fill: parent
                                anchors.margins: 20
                                orientation: ListView.Horizontal
                                spacing: 12
                                interactive: false
                                
                                onCountChanged: positionViewAtEnd()
                                
                                model: shapeModel
                                
                                add: Transition {
                                    ParallelAnimation {
                                        NumberAnimation { property: "scale"; from: 0; to: 1; duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast }
                                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
                                        NumberAnimation { property: "rotation"; from: -90; to: 0; duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast }
                                    }
                                }
                                remove: Transition {
                                    ParallelAnimation {
                                        NumberAnimation { property: "scale"; to: 0; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customEmphasizedAccelerate }
                                        NumberAnimation { property: "opacity"; to: 0; duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
                                    }
                                }
                                displaced: Transition {
                                    NumberAnimation { properties: "x,y"; duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast }
                                }
                                
                                delegate: Item {
                                    width: 24
                                    height: 24
                                    y: parent ? (parent.height - height) / 2 : 0   // a removed delegate has no parent
                                    
                                    property var keys: Object.keys(m3.m3AbstractPaths)
                                    property string shapeName: keys[Math.max(0, index) % keys.length]
                                    property color c: root.authError ? Theme.error : Theme.primary
                                    
                                    Image {
                                        id: shapeImage
                                        anchors.fill: parent
                                        sourceSize: Qt.size(48, 48)
                                        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='" + m3.getPath(parent.shapeName) + "' fill='" + parent.c + "'/></svg>"
                                    }
                                }
                            }
                        }

                        QsText {
                            Layout.alignment: Qt.AlignHCenter
                            text: root.statusMessage
                            font.family: Vars.fontFamily
                            font.pixelSize: 14
                            color: root.authError ? Theme.error : Theme.on_surface_variant
                            visible: root.statusMessage !== ""
                            opacity: visible ? 1.0 : 0.0
                            Behavior on opacity { NumberAnimation { duration: Motion.durations.base.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                        }
                        
                        Item { Layout.fillHeight: true }
                    }
                }
            }
        }
    }
}
