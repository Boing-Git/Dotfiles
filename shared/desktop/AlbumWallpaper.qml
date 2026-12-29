import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import ".."
import "../theme"

// The song's cover as one screen's wallpaper (daemons/AlbumWall.qml says when): itself blurred and dimmed
// over the whole screen, and the cover in the middle. On its way between the player and there it is drawn
// in a window over everything that the mouse goes through; it lands exactly on the one below.
Scope {
    id: root
    required property var modelData
    readonly property real side: Math.round(modelData.height * 0.55)
    // it flies on this screen
    readonly property bool flies: !!AlbumWall.home && AlbumWall.home.screen === modelData.name

    // the covers, the newest last: it fades in over the one before
    property var faces: []
    property int count: 0
    function take() {
        const url = AlbumWall.url
        faces = url === "" ? [] : faces.slice(-1).concat([{ key: ++count, url: url }])
    }
    function settle() { if (faces.length > 1) faces = faces.slice(-1) }
    Component.onCompleted: take()
    Connections { target: AlbumWall; function onUrlChanged() { root.take() } }

    PanelWindow {
        id: wall
        screen: root.modelData
        visible: AlbumWall.shown || back.opacity > 0
        WlrLayershell.namespace: "quickshell-wallpaper"
        WlrLayershell.layer: WlrLayer.Background
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region {}

        Item {
            id: back
            anchors.fill: parent
            opacity: AlbumWall.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

            Repeater {
                model: ScriptModel { objectProp: "key"; values: root.faces }
                Item {
                    id: face
                    required property var modelData
                    anchors.fill: parent
                    opacity: cover.ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    // (the one it covers can go; and the glass wants a picture of it)
                    onOpacityChanged: if (opacity === 1) { Qt.callLater(root.settle); shot.restart() }

                    // blurred at a quarter of the size: the eye can't tell, and it costs a sixteenth
                    Item {
                        x: -80; y: -80
                        width: (parent.width + 160) / 4
                        height: (parent.height + 160) / 4
                        scale: 4
                        transformOrigin: Item.TopLeft
                        layer.enabled: true
                        layer.smooth: true
                        layer.effect: Vars.lowSpec ? null : blur
                        Image {
                            anchors.fill: parent
                            source: face.modelData.url
                            sourceSize: Vars.lowSpec ? Qt.size(24, 24) : Qt.size(384, 384)
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                        }
                    }
                    Rectangle { anchors.fill: parent; color: "black"; opacity: 0.3 }
                    AlbumCover {
                        id: cover
                        anchors.centerIn: parent
                        width: root.side
                        height: root.side
                        source: face.modelData.url
                        opacity: root.flies && AlbumWall.go !== 1 ? 0 : 1
                    }
                }
            }
        }
        Component { id: blur; MultiEffect { blurEnabled: true; blurMax: 48; blur: 1; autoPaddingEnabled: false } }

        // liquid glass that draws the wallpaper itself gets a picture of this one
        readonly property bool wanted: AlbumWall.shown && AlbumWall.phase === "" && (Vars.glass || Vars.widgetGlass || DesktopEdit.wanted)
        onWantedChanged: if (wanted) shot.restart(); else AlbumWall.picture = ""
        Timer {
            id: shot
            interval: 100
            onTriggered: if (wall.wanted && root.modelData === Quickshell.screens[0]) back.grabToImage(r => {
                const path = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/dotfiles-album-" + root.count % 2 + ".jpg"
                if (AlbumWall.shown && r.saveToFile(path)) { AlbumWall.picture = ""; AlbumWall.picture = path }
            })
        }
    }

    PanelWindow {
        screen: root.modelData
        visible: root.flies && (AlbumWall.phase !== "" || flying.opacity > 0)
        WlrLayershell.namespace: "quickshell-wallpaper"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        mask: Region {}

        AlbumCover {
            id: flying
            readonly property var home: AlbumWall.home
            readonly property real go: AlbumWall.go
            readonly property bool landed: AlbumWall.phase === ""
            function mix(a, b) { return a + (b - a) * go }
            // (the player's cover may turn on: this one turns along with it)
            readonly property real turn: home && home.item ? (home.item.rotation - home.turned + 540) % 360 - 180 : 0

            source: root.flies ? AlbumWall.url : ""
            from: home ? home.path : ""
            t: Math.max(0, Math.min(1, go))
            // (as the player draws it when it is there: it says so itself)
            zoom: 1 + ((home && home.item && home.item.coverZoom || 1) - 1) * (1 - t)
            upright: !!(home && home.item && home.item.coverUpright)
            onReadyChanged: if (ready) AlbumWall.ready()
            Connections { target: AlbumWall; function onPhaseChanged() { if (AlbumWall.phase === "wait" && root.flies && flying.ready) AlbumWall.ready() } }

            width: home ? mix(home.size, root.side) : root.side
            height: width
            x: (home ? mix(home.x, root.modelData.width / 2) : root.modelData.width / 2) - width / 2
            y: (home ? mix(home.y, root.modelData.height / 2) : root.modelData.height / 2) - height / 2
            rotation: home ? (home.angle + turn) * (1 - go) : 0

            // landed, it dissolves into the one on the wallpaper: over a window, that is where it goes
            opacity: landed ? 0 : 1
            Behavior on opacity { enabled: flying.landed && AlbumWall.shown; NumberAnimation { duration: 260; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        }
    }
}
