import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets
import "music.js" as Music

// What's playing, in the search field's place: the whole cover in its own shape, on the bar's cookie
// (which stretches with the song; a click makes it the wallpaper), the song, the transport and the timeline.
Item {
    id: media
    readonly property var p: Items.player
    signal wore()
    // what it needs: the cover and the words beside each other, and the timeline under them
    readonly property real wide: p ? cover.wide + 2 * cover.edge + 14 + 220 + 8 : 0
    readonly property real high: p ? Math.max(cover.tall + 2 * cover.edge, song.implicitHeight) + (line.visible ? 48 : 0) : 120

    // ── nothing playing ──
    Column {
        anchors.centerIn: parent
        width: parent.width - 40
        spacing: 10
        visible: !media.p
        SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: "music_off"; size: 44; filled: true; color: Colors.on_surface_variant }
        SmoothText { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Nothing is playing"; font.pixelSize: 14; font.weight: 600; color: Colors.on_surface_variant }
    }

    Item {
        anchors.fill: parent
        visible: !!media.p

        Item {
            id: cover
            // the cover whole, in its own shape (a video's is wide): always about as much of it
            readonly property real ratio: picture.status === Image.Ready && picture.implicitHeight > 0 ? Math.max(0.5, Math.min(2.6, picture.implicitWidth / picture.implicitHeight)) : 1
            readonly property real wide: Math.round(Math.min(268, 156 * Math.sqrt(ratio)))
            readonly property real tall: Math.round(wide / ratio)
            readonly property real edge: 16
            width: wide + 2 * edge; height: tall + 2 * edge
            x: 0; y: Math.max(0, (media.high - 44 - height) / 2)
            Behavior on width { Move { ease: Ease.resize } }
            Behavior on height { Move { ease: Ease.resize } }
            scale: art.pressed ? 0.95 : 1
            Behavior on scale { Move { ease: Ease.control } }
            // the cookie looks out from behind it, and the music stretches that (music.js)
            readonly property int n: 48
            property real turned: 0
            NumberAnimation on turned { from: 0; to: 360; duration: 24000; loops: Animation.Infinite; paused: !Items.open || !media.p || !media.p.isPlaying || Shared.reduceMotion || !media.visible }
            readonly property var levels: Items.levels.length ? Items.levels : [0]
            Shape {
                width: 200; height: 200
                anchors.centerIn: parent
                transform: Scale { origin.x: 100; origin.y: 100; xScale: cover.width / 200 * 1.08; yScale: cover.height / 200 * 1.08 }
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: Colors.primary
                    PathSvg {
                        path: Music.blob(100, 100, 100 / (1 + Shared.musicStretch * (Items.hears ? 1 : 0) * 0.3), cover.levels, Shared.musicStretch, cover.n,
                            Array.from({ length: cover.n }, (_, i) => (1 + 0.07 * Math.cos(9 * (i / cover.n * 2 * Math.PI - cover.turned * Math.PI / 180))) / 1.07), 0)
                    }
                }
            }
            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: cover.edge
                radius: 24
                color: picture.status === Image.Ready ? "transparent" : Colors.primary
                Image { id: picture; anchors.fill: parent; source: media.p ? media.p.trackArtUrl : ""; asynchronous: true; sourceSize: Qt.size(560, 560); mipmap: true }
            }
            SymbolIcon { anchors.centerIn: parent; visible: picture.status !== Image.Ready; text: "music_note"; size: 64; filled: true; color: Colors.on_primary }
            MouseArea { id: art; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !!media.p && !!media.p.trackArtUrl; onClicked: { Sounds.play("drop"); Items.run([Items.script("wallpaper"), "art", media.p.trackArtUrl]); Items.wallpaper = ""; media.wore() } }
        }

        Column {
            id: song
            anchors.left: cover.right
            anchors.leftMargin: 14
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: cover.verticalCenter
            spacing: 2
            SmoothText { width: parent.width; elide: Text.ElideRight; maximumLineCount: 5; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: media.p ? media.p.trackTitle || media.p.identity : ""; font.pixelSize: 20; font.weight: 800; color: Colors.on_surface }
            SmoothText { width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 2; textFormat: Text.PlainText; text: media.p ? media.p.trackArtist || "" : ""; font.pixelSize: 14; font.weight: 500; color: Colors.on_surface_variant }
            Item { width: 1; height: 10 }
            Row {
                spacing: 4
                SmallButton { size: 44; anchors.verticalCenter: parent.verticalCenter; icon: "skip_previous"; label: "Previous"; enabled: !!media.p && media.p.canGoPrevious; onClicked: { Sounds.play("tap"); media.p.previous() } }
                SmallButton { size: 56; filled: true; icon: media.p && media.p.isPlaying ? "pause" : "play_arrow"; label: media.p && media.p.isPlaying ? "Pause" : "Play"; enabled: !!media.p && media.p.canTogglePlaying; onClicked: media.toggle() }
                SmallButton { size: 44; anchors.verticalCenter: parent.verticalCenter; icon: "skip_next"; label: "Next"; enabled: !!media.p && media.p.canGoNext; onClicked: { Sounds.play("tap"); media.p.next() } }
            }
        }

        // ── the timeline ── M3E's thin slider: a bar for a handle in a gap, press or drag to go there
        Item {
            id: line
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: 8
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 2
            height: 40
            visible: !!media.p && media.p.positionSupported && media.p.length > 0
            property real where: 0
            function read() { if (media.p && media.p.length > 0 && !seek.pressed) where = Math.max(0, Math.min(1, media.p.position / media.p.length)) }
            Timer { interval: 500; repeat: true; triggeredOnStart: true; running: line.visible && media.visible && Items.open; onTriggered: line.read() }
            Connections { target: media.p; ignoreUnknownSignals: true; function onPostTrackChanged() { line.read() } }
            function clock(s) { return Math.floor(s / 60) + ":" + String(Math.floor(s % 60)).padStart(2, "0") }
            Rectangle { y: 8; height: 4; radius: 2; width: Math.max(0, line.where * (parent.width - 4) - 6); color: Colors.primary }
            Rectangle { y: 8; height: 4; radius: 2; x: line.where * (parent.width - 4) + 10; width: Math.max(0, parent.width - x); color: Colors.secondary_container }
            Rectangle { x: line.where * (parent.width - 4); y: seek.pressed ? 0 : 2; width: 4; height: seek.pressed ? 20 : 16; radius: 2; color: Colors.primary; Behavior on height { Move { ease: Ease.control } } }
            SmoothText { y: 24; text: media.p ? line.clock(line.where * media.p.length) : ""; font.pixelSize: 12; font.weight: 600; font.features: ({ tnum: 1 }); color: Colors.on_surface_variant }
            SmoothText { y: 24; anchors.right: parent.right; text: media.p ? line.clock(media.p.length) : ""; font.pixelSize: 12; font.weight: 600; font.features: ({ tnum: 1 }); color: Colors.on_surface_variant }
            MouseArea {
                id: seek
                width: parent.width; height: 24
                enabled: !!media.p && media.p.canSeek
                cursorShape: Qt.PointingHandCursor
                preventStealing: true
                function to(x) { line.where = Math.max(0, Math.min(1, x / width)) }
                onPressed: mouse => to(mouse.x)
                onPositionChanged: mouse => to(mouse.x)
                onReleased: if (media.p) media.p.position = line.where * media.p.length
            }
        }
    }
    function toggle() { if (p && p.canTogglePlaying) { Sounds.play("tap"); p.togglePlaying() } }
    function skip(d) { if (p && p.canSeek && p.positionSupported) { p.seek(d * 10); line.read() } }
}
