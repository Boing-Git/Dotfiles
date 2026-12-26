import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import ".."
import "../theme"
import "../core/primitives" as Primitives
import "../mascot"
import "../core/primitives/m3shapes.js" as M3
import "music.js" as MusicPath

// What's playing, popping out of the clock pill: when a song starts or changes the pill grows
// into this for a few seconds, and while there's a player a rest on the pill brings it back.
// The cover sits in the media shape (Settings: Media player shape) and stretches with the music,
// each way round by its own pitch (treble at 12 o'clock, bass at 6); the song's name stays hidden
// until the cover is clicked (it turns over; the "i" on it, and its tilt under the pointer, say
// so). A thin M3E slider bent round the cover is the timeline, its played part waving while the
// song plays (drag along it to seek).
// Previous / play / next stand in an M3E connected group: the pressed one grows and pushes
// the others. The island is the pill grown: a click on it opens the control centre, a right
// click the launcher, the wheel switches workspaces, as on the pill.
Item {
    id: root

    property bool isVisible: false
    property bool preventShow: false
    property bool gameMode: false
    // the pointer rests on the pill
    property bool pillHovered: false
    // the pill's size: the island grows out of it and shrinks back into it
    property real pillWidth: 48
    property real pillHeight: 100
    property alias panel: island
    property alias panelMask: panelMask

    signal pillClicked()
    signal pillRightClicked()
    signal scrolled(int delta)

    // the cover against the screen edge, the buttons on the inner side
    readonly property bool coverFirst: Vars.pillPosition === "Left"
    readonly property real pad: 16
    readonly property real coverSize: 168
    readonly property real groupWidth: 56
    readonly property real openWidth: pad * 2 + groupWidth + 12 + coverSize
    readonly property real openHeight: pad * 2 + coverSize

    width: island.width
    height: island.height

    // the player: the one playing, else the first
    readonly property var player: NowPlaying.player
    readonly property bool playing: NowPlaying.playing
    readonly property string track: player ? (player.trackTitle || "") + "\u0001" + (player.trackArtist || "") : ""
    onTrackChanged: if (playing && !gameMode) popOut(4000)
    onPlayingChanged: if (playing && !gameMode) popOut(4000)

    // a song already playing when the shell starts isn't news
    property bool armed: false
    Timer { running: true; interval: 2500; onTriggered: root.armed = true }

    function popOut(ms) {
        if (!armed || preventShow || !player)
            return;
        if (!isVisible)
            showInfo = false;
        isVisible = true;
        hideTimer.interval = ms;
        if (!hover.hovered)
            hideTimer.restart();
    }

    onPreventShowChanged: if (preventShow) { isVisible = false; hideTimer.stop(); }
    // a rest on the pill opens it while there's a player (playing or paused)
    onPillHoveredChanged: pillHovered && player ? restOnPill.restart() : restOnPill.stop()
    Timer { id: restOnPill; interval: 350; onTriggered: if (root.pillHovered && root.player) root.popOut(700) }
    Timer {
        id: hideTimer
        onTriggered: if (!hover.hovered && !root.held) root.isVisible = false
    }
    readonly property bool held: prev.down || play.down || next.down || coverArea.pressed || seekArea.pressed

    // the song's name instead of the cover (a click on the cover)
    property bool showInfo: false

    Item {
        id: panelMask
        anchors.centerIn: island
        width: root.isVisible ? island.width + 40 : 0
        height: root.isVisible ? island.height + 40 : 0
    }

    Primitives.SquircleMask {
        id: island
        docked: true
        anchors.centerIn: parent
        width: root.isVisible ? root.openWidth : root.pillWidth
        height: root.isVisible ? root.openHeight : root.pillHeight
        property real targetRad: root.isVisible ? Vars.radiusLarge : Math.min(width, height) / 2
        topLeftRadius: Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        topRightRadius: Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomLeftRadius: Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomRightRadius: Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        color: Vars.tColor(Theme.surface, Vars.panelOpacity)
        opacity: root.isVisible ? 1 : 0
        visible: opacity > 0
        layer.enabled: false

        Behavior on width { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        Behavior on height { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        Behavior on opacity { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.getFadeCurve(root.isVisible) } }

        HoverHandler {
            id: hover
            onHoveredChanged: {
                if (hovered)
                    hideTimer.stop();
                else if (root.isVisible) {
                    hideTimer.interval = 700;
                    hideTimer.restart();
                }
            }
        }

        // the island itself is the pill: click, right click and wheel do what they do there
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => mouse.button === Qt.RightButton ? root.pillRightClicked() : root.pillClicked()
            onWheel: wheel => root.scrolled(wheel.angleDelta.y)
        }

        Item {
            id: content
            anchors.centerIn: parent
            width: root.openWidth - root.pad * 2
            height: root.coverSize
            opacity: root.isVisible ? 1 : 0
            Behavior on opacity { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.getFadeCurve(root.isVisible) } }

            // ── previous / play / next: M3E's connected group, stood up ──
            Item {
                id: group
                x: root.coverFirst ? content.width - width : 0
                width: root.groupWidth
                height: content.height


                readonly property real gap: 2
                readonly property real grow: 12
                readonly property var base: [48, height - 2 * 48 - 2 * gap, 48]
                readonly property real total: base[0] + base[1] + base[2]
                // the pressed one grows by `grow`, the others give it up in proportion to their size
                function size(i) {
                    const p = [prev.push, play.push, next.push];
                    let h = base[i] + grow * p[i];
                    for (let j = 0; j < 3; j++)
                        if (j !== i)
                            h -= grow * p[j] * base[i] / (total - base[j]);
                    return h;
                }

                Repeater {
                    id: buttons
                    model: 3
                    delegate: Primitives.Squircle {
                        id: btn
                        required property int index
                        readonly property var ctl: [prev, play, next][index]
                        y: index === 0 ? 0 : index === 1 ? group.size(0) + group.gap : group.size(0) + group.size(1) + group.gap * 2
                        width: group.width
                        height: group.size(index)
                        // full outside, small inside (smaller still while pressed)
                        readonly property real inner: Vars.corner(8 - 4 * ctl.push)
                        readonly property real outer: Math.min(width / 2, Vars.corner(width / 2))
                        topLeftRadius: index === 0 ? outer : inner
                        topRightRadius: index === 0 ? outer : inner
                        bottomLeftRadius: index === 2 ? outer : inner
                        bottomRightRadius: index === 2 ? outer : inner
                        antialiasing: true
                        color: index === 1 ? Theme.primary : Theme.part(Theme.secondary_container, true)
                        opacity: ctl.enabled ? 1 : 0.38

                        Primitives.Squircle {
                            anchors.fill: parent
                            topLeftRadius: parent.topLeftRadius
                            topRightRadius: parent.topRightRadius
                            bottomLeftRadius: parent.bottomLeftRadius
                            bottomRightRadius: parent.bottomRightRadius
                            color: index === 1 ? Theme.on_primary : Theme.on_secondary_container
                            opacity: btn.ctl.down ? 0.10 : btn.ctl.hovered ? 0.08 : 0
                            Behavior on opacity { NumberAnimation { duration: 120 } }
                        }
                        SymbolIcon {
                            filled: true
                            anchors.centerIn: parent
                            text: btn.ctl.icon
                            size: index === 1 ? 30 : 24
                            color: index === 1 ? Theme.on_primary : Theme.on_secondary_container
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: btn.ctl.enabled
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onContainsMouseChanged: btn.ctl.hovered = containsMouse
                            onPressedChanged: btn.ctl.down = pressed
                            onClicked: btn.ctl.act()
                        }
                    }
                }
                // what each button does, and how far it's pressed in (a spring: it overshoots
                // on the way back, and the others with it)
                QtObject {
                    id: prev
                    readonly property string icon: "skip_previous"
                    readonly property bool enabled: root.player ? root.player.canGoPrevious : false
                    property bool hovered: false
                    property bool down: false
                    readonly property real push: prevS.value
                    function act() { root.player.previous(); }
                }
                QtObject {
                    id: play
                    readonly property string icon: root.playing ? "pause" : "play_arrow"
                    readonly property bool enabled: root.player ? root.player.canTogglePlaying : false
                    property bool hovered: false
                    property bool down: false
                    readonly property real push: playS.value
                    function act() { root.player.togglePlaying(); }
                }
                QtObject {
                    id: next
                    readonly property string icon: "skip_next"
                    readonly property bool enabled: root.player ? root.player.canGoNext : false
                    property bool hovered: false
                    property bool down: false
                    readonly property real push: nextS.value
                    function act() { root.player.next(); }
                }
                SpringValue { id: prevS; to: prev.down ? 1 : 0; stiffness: 800; dampingRatio: Vars.reduceMotion ? 1 : 0.5; epsilon: 0.002 }
                SpringValue { id: playS; to: play.down ? 1 : 0; stiffness: 800; dampingRatio: Vars.reduceMotion ? 1 : 0.5; epsilon: 0.002 }
                SpringValue { id: nextS; to: next.down ? 1 : 0; stiffness: 800; dampingRatio: Vars.reduceMotion ? 1 : 0.5; epsilon: 0.002 }
            }

            // ── the cover ──
            Item {
                id: cover
                x: root.coverFirst ? 0 : content.width - width
                width: root.coverSize
                height: root.coverSize

                // what's playing, as cava hears it (only while it shows and plays; Cava.qml smooths
                // it, so the shape breathes instead of twitching)
                Cava { id: cava; running: root.isVisible && root.playing && !Vars.reduceMotion }
                readonly property var levels: cava.levels

                Image {
                    id: art
                    source: root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""
                    visible: false
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 384
                    sourceSize.height: 384
                    mipmap: true
                }

                readonly property string basePath: M3.paths[Vars.mediaPlayerShape] || M3.paths["12SidedCookie"]
                readonly property var baseRadii: M3.radii(basePath, 48)

                // turning over (a click), peeking a little under the pointer to say it turns
                SpringValue {
                    id: turn
                    to: root.showInfo ? 180 : (coverArea.containsMouse && !Vars.reduceMotion ? 16 : 0)
                    stiffness: 380
                    dampingRatio: Vars.reduceMotion ? 1 : 0.6
                    epsilon: 0.05
                }
                readonly property bool backShown: Vars.reduceMotion ? root.showInfo : turn.value > 90

                Item {
                    id: card
                    anchors.fill: parent
                    transform: Rotation {
                        origin.x: card.width / 2
                        origin.y: card.height / 2
                        axis { x: 0; y: 1; z: 0 }
                        angle: Vars.reduceMotion ? 0 : turn.value
                    }

                    Shape {
                        id: artShape
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        // stays under the back while turned over, showing through it
                        opacity: cover.backShown && Vars.reduceMotion ? 0 : 1
                        Behavior on opacity { enabled: Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration } }

                        // turns slowly while playing, like a record, and holds its angle while paused
                        RotationAnimation on rotation {
                            from: 0
                            to: 360
                            duration: 12000
                            loops: Animation.Infinite
                            running: root.isVisible && !Vars.reduceMotion
                            paused: running && !root.playing
                        }

                        readonly property string path: cover.levels.length > 0
                            ? MusicPath.blob(50, 50, 1, cover.levels, Vars.mediaArtStretch, 48, cover.baseRadii, rotation) : cover.basePath

                        // shown while there's no cover
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: Theme.primary_container
                            scale: Qt.size(artShape.width / 100, artShape.height / 100)
                            PathSvg { path: artShape.path }
                        }
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: "transparent"
                            fillItem: art.status === Image.Ready ? art : null
                            // the cover at its own pixel size, top-left on the shape's corner: fit it
                            // (covering, centred, as far as the music stretches the shape)
                            readonly property real tw: Math.max(1, art.implicitWidth)
                            readonly property real th: Math.max(1, art.implicitHeight)
                            readonly property real fit: Math.max(artShape.width / tw, artShape.height / th) * (1 + Vars.mediaArtStretch)
                            fillTransform: PlanarTransform.fromAffineMatrix(fit, 0, 0, fit, artShape.width / 2 - tw * fit / 2, artShape.height / 2 - th * fit / 2)
                            scale: Qt.size(artShape.width / 100, artShape.height / 100)
                            PathSvg { path: artShape.path }
                        }
                    }
                    SymbolIcon {
                        filled: true
                        anchors.centerIn: parent
                        visible: art.status !== Image.Ready && !cover.backShown
                        text: "music_note"
                        size: 56
                        color: Theme.on_primary_container
                    }

                    // the back: the song, in the shape's still outline
                    Shape {
                        id: back
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        opacity: cover.backShown ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { enabled: Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration } }
                        transform: Rotation {
                            origin.x: back.width / 2
                            origin.y: back.height / 2
                            axis { x: 0; y: 1; z: 0 }
                            angle: Vars.reduceMotion ? 0 : 180
                        }
                        ShapePath {
                            strokeColor: "transparent"
                            fillColor: Qt.alpha(Theme.primary_container, Vars.backOpacity)
                            scale: Qt.size(back.width / 100, back.height / 100)
                            PathSvg { path: cover.basePath }
                        }
                        Column {
                            anchors.centerIn: parent
                            width: parent.width * 0.68
                            spacing: 4
                            QsText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: root.player ? (root.player.trackTitle || root.player.identity || "") : ""
                                font.pixelSize: 14
                                setWeight: 650
                                color: Theme.on_primary_container
                                wrapMode: Text.WordWrap
                                maximumLineCount: 3
                                elide: Text.ElideRight
                            }
                            QsText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: root.player ? (root.player.trackArtist || "") : ""
                                visible: text !== ""
                                font.pixelSize: 12
                                color: Theme.on_primary_container
                                opacity: 0.8
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }
                }

                MouseArea {
                    id: coverArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.showInfo = !root.showInfo
                }

                // ── the timeline ── M3E's thin slider bent round the cover, from bottom-left over the
                // top to bottom-right (the "i" sits in the gap at the bottom): the played part
                // primary, a gap either side of the handle. Press or drag along it to seek
                Item {
                    id: timeline
                    anchors.fill: parent
                    readonly property real r: root.coverSize / 2 + 8
                    // degrees, clockwise from 3 o'clock
                    readonly property real a0: 120
                    readonly property real sweep: 300
                    readonly property real len: root.player && root.player.lengthSupported ? root.player.length : 0
                    readonly property bool canSeek: !!root.player && root.player.canSeek && root.player.positionSupported && len > 0
                    // 0..1 while held, else where the song is
                    property real held: -1
                    readonly property real value: held >= 0 ? held : len > 0 && root.player.positionSupported ? Math.max(0, Math.min(1, root.player.position / len)) : 0
                    readonly property real at: a0 + sweep * value
                    // the gap either side of the handle, in degrees (6 px)
                    readonly property real gap: 6 / r * 180 / Math.PI
                    // the wave's and the rest's thickness (Settings: Media player wave thickness), as the
                    // control centre's card
                    readonly property real thick: Vars.mediaPlayerWaveThickness > 0 ? Vars.mediaPlayerWaveThickness : 4
                    // the played part waves while the song plays (M3E's wavy progress), travelling
                    // along it, and lies flat when it's paused
                    property real amp: root.playing && !Vars.reduceMotion ? 3 : 0
                    Behavior on amp { NumberAnimation { duration: 400; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    property real phase: 0
                    NumberAnimation on phase {
                        from: 0; to: 2 * Math.PI
                        duration: 1400
                        loops: Animation.Infinite
                        running: root.isVisible && timeline.amp > 0.05
                    }
                    // points along the ring from angle a to b (degrees), waved by amp every 26 px
                    function wavy(a, b) {
                        const n = Math.max(2, Math.ceil(Math.abs(b - a) / 1.5)), pts = []
                        for (let i = 0; i <= n; i++) {
                            const d = a + (b - a) * i / n, u = (d - a0) * Math.PI / 180 * r
                            const rr = r + amp * Math.sin(2 * Math.PI * u / 26 - phase), t = d * Math.PI / 180
                            pts.push(Qt.point(width / 2 + rr * Math.cos(t), height / 2 + rr * Math.sin(t)))
                        }
                        return pts
                    }
                    visible: len > 0
                    opacity: canSeek ? 1 : 0.38

                    // players don't push their position: ask once a second while it shows and plays
                    Timer {
                        interval: 1000
                        repeat: true
                        triggeredOnStart: true
                        running: root.isVisible && root.playing && !!root.player && root.player.positionSupported
                        onTriggered: root.player.positionChanged()
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: Theme.part(Theme.secondary_container, true)
                            strokeWidth: timeline.sweep * (1 - timeline.value) > timeline.gap ? timeline.thick : 0
                            capStyle: ShapePath.RoundCap
                            fillColor: "transparent"
                            PathAngleArc {
                                centerX: timeline.width / 2; centerY: timeline.height / 2
                                radiusX: timeline.r; radiusY: timeline.r
                                startAngle: timeline.at + timeline.gap
                                sweepAngle: Math.max(0.01, timeline.sweep * (1 - timeline.value) - timeline.gap)
                            }
                        }
                        ShapePath {
                            strokeColor: Theme.primary
                            strokeWidth: timeline.sweep * timeline.value > timeline.gap ? timeline.thick : 0
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            fillColor: "transparent"
                            PathPolyline {
                                path: timeline.sweep * timeline.value > timeline.gap ? timeline.wavy(timeline.a0, timeline.at - timeline.gap) : []
                            }
                        }
                    }
                    // the handle: a bar across the track (thinner while held)
                    Rectangle {
                        readonly property real rad: timeline.at * Math.PI / 180
                        width: seekArea.pressed ? 2 : 4
                        height: timeline.thick + 14
                        radius: width / 2
                        x: timeline.width / 2 + timeline.r * Math.cos(rad) - width / 2
                        y: timeline.height / 2 + timeline.r * Math.sin(rad) - height / 2
                        rotation: timeline.at - 90
                        antialiasing: true
                        color: Theme.primary
                    }

                    // only a press on the band seeks: anywhere else falls through to the cover
                    MouseArea {
                        id: seekArea
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        anchors.margins: -14
                        enabled: timeline.canSeek
                        function valueAt(x, y) {
                            const dx = x - width / 2, dy = y - height / 2;
                            let rel = ((Math.atan2(dy, dx) * 180 / Math.PI - timeline.a0) % 360 + 360) % 360;
                            // past the ends (the gap at the bottom): the nearer end
                            if (rel > timeline.sweep)
                                rel = rel > timeline.sweep + (360 - timeline.sweep) / 2 ? 0 : timeline.sweep;
                            return rel / timeline.sweep;
                        }
                        onPressed: mouse => {
                            const d = Math.hypot(mouse.x - width / 2, mouse.y - height / 2);
                            if (Math.abs(d - timeline.r) > 12) {
                                mouse.accepted = false;
                                return;
                            }
                            timeline.held = valueAt(mouse.x, mouse.y);
                        }
                        onPositionChanged: mouse => { if (pressed) timeline.held = valueAt(mouse.x, mouse.y) }
                        onReleased: {
                            if (timeline.held >= 0 && timeline.canSeek)
                                root.player.position = timeline.held * timeline.len;
                            timeline.held = -1;
                        }
                        onCanceled: timeline.held = -1
                    }
                }

                // the sign that the cover holds more: "i" (and the cover's icon to go back)
                Primitives.Squircle {
                    width: 30
                    height: 30
                    radius: Math.min(15, Vars.corner(15))
                    x: (parent.width - width) / 2
                    y: parent.height - height - 4
                    color: Theme.secondary_container
                    border.width: 2
                    border.color: Theme.surface
                    scale: coverArea.containsMouse && !Vars.reduceMotion ? 1.12 : 1
                    Behavior on scale { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                    SymbolIcon {
                        filled: true
                        anchors.centerIn: parent
                        text: root.showInfo ? "album" : "info"
                        size: 18
                        color: Theme.on_secondary_container
                    }
                }
            }
        }
    }
}
