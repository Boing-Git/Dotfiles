import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import "music.js" as Music

// What's playing, in the search field's place: the cover cut to the bar's own cookie (it stretches with the
// song; a click makes it the wallpaper), the song, the transport and the timeline.
Item {
    id: media
    readonly property var p: Items.player
    signal wore()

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
            width: 176; height: 176
            x: 8; y: 6
            scale: art.pressed ? 0.95 : 1
            Behavior on scale { Move { ease: Ease.control } }
            // the cookie's distance from its middle, for the music to stretch (music.js)
            readonly property int n: 48
            readonly property var base: Array.from({ length: n }, (_, i) => (1 + 0.07 * Math.cos(9 * i / n * 2 * Math.PI)) / 1.07)
            property real turned: 0
            NumberAnimation on turned { from: 0; to: 360; duration: 24000; loops: Animation.Infinite; paused: !Items.open || !media.p || !media.p.isPlaying || Shared.reduceMotion || !media.visible }
            readonly property var levels: Items.levels.length ? Items.levels : [0]
            // (the picture holds still in it: only its edge turns)
            Image { id: picture; width: 176; height: 176; visible: false; source: media.p ? media.p.trackArtUrl : ""; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize: Qt.size(352, 352) }
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: picture.status === Image.Ready ? "white" : Colors.primary
                    fillItem: picture.status === Image.Ready ? picture : null
                    PathSvg {
                        path: Music.blob(88, 88, 88 / (1 + Shared.musicStretch * (Items.hears ? 1 : 0) * 0.4), cover.levels, Shared.musicStretch, cover.n,
                            cover.base.map((_, i) => (1 + 0.07 * Math.cos(9 * (i / cover.n * 2 * Math.PI - cover.turned * Math.PI / 180))) / 1.07), 0)
                    }
                }
            }
            SymbolIcon { anchors.centerIn: parent; visible: picture.status !== Image.Ready; text: "music_note"; size: 64; filled: true; color: Colors.on_primary }
            MouseArea { id: art; anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: !!media.p && !!media.p.trackArtUrl; onClicked: { Sounds.play("drop"); Items.run([Items.script("wallpaper"), "art", media.p.trackArtUrl]); Items.wallpaper = ""; media.wore() } }
        }

        Column {
            anchors.left: cover.right
            anchors.leftMargin: 20
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: cover.verticalCenter
            spacing: 2
            SmoothText { width: parent.width; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: media.p ? media.p.trackTitle || media.p.identity : ""; font.pixelSize: 20; font.weight: 800; color: Colors.on_surface }
            SmoothText { width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: media.p ? media.p.trackArtist || "" : ""; font.pixelSize: 14; font.weight: 500; color: Colors.on_surface_variant }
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
