import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../../theme"
import "../../core/primitives" as Primitives
import "../.."
import QtQuick.Effects
import QtQuick.Shapes
import "../../core/primitives/m3shapes.js" as M3
import "../../popups/music.js" as MusicPath

Rectangle {
    id: mediaPlayerRoot

    property var preferredMprisPlayer: null
    property var mprisPlayer: {
        let vals = Mpris.players.values;
        if (vals.length === 0)
            return null;
        if (preferredMprisPlayer && vals.indexOf(preferredMprisPlayer) !== -1) {
            return preferredMprisPlayer;
        }
        return NowPlaying.player;
    }
    property bool isPlaying: mprisPlayer ? mprisPlayer.isPlaying : false
    // the control center is open (the cover listens to the music and turns only then)
    property bool shown: true
    // A card inside the Control Center, which is itself a surface_container panel. The desktop
    // widget sets this to the surface every desktop widget shares.
    property color cardColor: Theme.surface_container_highest
    // on the desktop it is a panel of its own instead: liquid glass while the panels are
    property bool onDesktop: false

    property string currentMediaPlayerShape: Vars.mediaPlayerShape !== undefined ? Vars.mediaPlayerShape : "12SidedCookie"
    property real currentMediaPlayerArtScale: Vars.mediaPlayerArtScale !== undefined ? Vars.mediaPlayerArtScale : 1.0

    property real currentMediaPlayerArtOffsetX: Vars.mediaPlayerArtOffsetX !== undefined ? Vars.mediaPlayerArtOffsetX : 0
    property real currentMediaPlayerArtOffsetY: Vars.mediaPlayerArtOffsetY !== undefined ? Vars.mediaPlayerArtOffsetY : 0
    property alias playerDropdownVisible: playerDropdown.visible

    function updateDropdownPosition() {
        if (playerDropdown.visible && typeof playerSelectorPill !== 'undefined' && playerSelectorPill !== null) {
            var p = playerSelectorPill.mapToItem(mediaPlayerRoot, 0, 0);
            playerDropdown.x = Math.max(8, Math.min(mediaPlayerRoot.width - playerDropdown.width - 8, p.x - (playerDropdown.width - playerSelectorPill.width)));
            var dropHeight = playerDropdown.height;
            if (p.y + playerSelectorPill.height + 8 + dropHeight > mediaPlayerRoot.height || p.y > mediaPlayerRoot.height / 2) {
                playerDropdown.y = Math.max(8, p.y - dropHeight - 8);
            } else {
                playerDropdown.y = p.y + playerSelectorPill.height + 8;
            }
        }
    }

    property bool forceVerticalExpansion: false
    // the lyrics are open (there's nothing to open without a song: a player going closes them)
    property bool isExpanded: false
    readonly property bool hasSong: !!mprisPlayer && !!mprisPlayer.trackTitle
    onHasSongChanged: if (!hasSong) isExpanded = false
    property string lyricsText: ""
    property bool isLoadingLyrics: false
    property string currentLyricsTrack: ""
    property bool isVertical: Vars.mediaPlayerOrientation === "Vertical"
    // the cover stands above the song's name and progress bar when the card is upright: it gets the room its
    // size (Art scale) asks for, and the card grows by that. With the lyrics open it is its plain size
    property real artMost: 400
    readonly property real artGrown: Math.max(48, Math.min(width - 32, artMost, 148 * currentMediaPlayerArtScale))
    readonly property real artSize: isVertical && !isExpanded ? artGrown : 148
    // lying down, the cover pushes the words aside as far as it reaches (its size, its offset and the music's
    // stretch), and is no bigger than leaves them room
    readonly property real artScale: isVertical ? 0.9 : Math.max(0.2, Math.min(currentMediaPlayerArtScale, (artMostReach - 74 - currentMediaPlayerArtOffsetX) / 74 / (1 + Vars.mediaArtStretch / 2), (artMostReach + 16 + sideRoom) / 74 / (1 + Vars.mediaArtStretch / 2 + artWidest)))
    readonly property real artMostReach: Math.max(148, Math.min(width, 500) - 284)
    // how far the cover may stick out past the card's sides before something cuts it (the control center's panel does)
    property real sideRoom: Infinity
    // (its shape's furthest point at the loudest, of half its box)
    readonly property real artWidest: artShapeReach * (1 + Vars.mediaArtStretch)
    readonly property real artHalf: (isVertical ? artSize / 2 : 74) * artScale * artWidest
    // the X offset, held to where the cover is still whole (its middle is 16 + 74 into the card)
    readonly property real artShift: isVertical ? Math.max(-artShiftMost, Math.min(artShiftMost, currentMediaPlayerArtOffsetX)) : Math.max(currentMediaPlayerArtOffsetX, artHalf - 90 - sideRoom)
    readonly property real artShiftMost: Math.max(0, width / 2 + sideRoom - artHalf)
    readonly property real artReach: Math.max(0, Math.min(artMostReach, 74 + artShift + 74 * artScale * (1 + Vars.mediaArtStretch / 2)))
    // the cover sticks out over the card's edge (Album art sticks out): the card leaves this much of its box free, over
    // it and under it. A third of what's seen of the cover is over the top edge, and the Y offset moves it from there:
    // up, or down past the bottom edge (upright, down only into the card: its words are under it). It isn't cut then
    readonly property bool artPops: Vars.mediaPlayerArtPops
    readonly property real artAcross: isVertical ? artSize : 148 * artScale
    readonly property real artShapeReach: Math.max(...M3.radii(M3.paths[currentMediaPlayerShape] || M3.paths["12SidedCookie"], 48)) / 50
    readonly property real artSeen: artAcross * (isVertical ? artScale : 1) * artShapeReach
    // (its middle, from the card's top edge)
    readonly property real artSpot: Math.max(-artAcross * 0.2, Math.min(isVertical ? artAcross / 2 : 180 + artAcross * 0.2, artSeen / 6 - (isVertical ? 16 : 0) + currentMediaPlayerArtOffsetY))
    readonly property real artOver: !artPops ? 0 : Math.max(0, artAcross / 2 - artSpot)
    readonly property real artBelow: !artPops || isVertical || isExpanded && !isHorizontalExpansion ? 0 : Math.max(0, artSpot + artSeen / 2 - 180)
    // how much taller than its card that makes the box (upright, it is in the cover's own room)
    readonly property real rise: isVertical ? 0 : artOver
    // the height with the lyrics closed
    readonly property real restHeight: isVertical ? 172 + artGrown : 180 + rise + artBelow

    // ── where things are ── all of the above is where they end up; these go there, together, in one slide
    property real artOut: artOver
    property real artUnder: artBelow
    property real artWide: artSize
    property real artMid: artPops ? (isVertical ? artAcross / 2 - artOver : artSpot - 16) : isVertical ? artSize / 2 + Math.min(0, currentMediaPlayerArtOffsetY) : 74 + currentMediaPlayerArtOffsetY
    property real artAside: artShift
    property real upright: isVertical ? 1 : 0
    property real wordsX: isVertical ? 0 : artReach + 16
    property real wordsY: isVertical ? artSize - artOver + 16 : 0
    Behavior on artOut { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on artUnder { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on artWide { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on artMid { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on artAside { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on upright { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on wordsX { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    Behavior on wordsY { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    property bool isHorizontalExpansion: !forceVerticalExpansion && !isVertical && Vars.mediaPlayerLyricsExpansion === "Horizontal"
    property var syncedLyricsLines: []
    property int currentLyricIndex: -1
    property bool hasSyncedLyrics: false
    // While true, the synced-lyrics list is released from its playback-locked scroll range so a
    // manual wheel/drag can actually reach the list's real bounds and hand scrolling off to the
    // panel below (otherwise the view, centered on the current line, never hits a bound and
    // swallows every scroll gesture, trapping the user on top of the expanded player).
    property bool lyricsManualScroll: false

    function parseSyncedLyrics(lrcText) {
        var lines = lrcText.split("\n");
        var parsed = [];
        var regex = /\[(\d{1,3}):(\d{1,2})(?:\.(\d{1,3}))?\](.*)/;
        for (var i = 0; i < lines.length; i++) {
            var match = regex.exec(lines[i]);
            if (match) {
                var min = parseInt(match[1]) || 0;
                var sec = parseInt(match[2]) || 0;
                var msStr = match[3] || "0";
                var ms = parseInt(msStr);
                if (msStr.length === 1) ms *= 100;
                else if (msStr.length === 2) ms *= 10;
                var timeInSec = min * 60 + sec + ms / 1000.0;
                parsed.push({ time: timeInSec, text: match[4].trim() });
            }
        }
        syncedLyricsLines = parsed;
        hasSyncedLyrics = parsed.length > 0;
    }

    property bool autoScrollLyrics: Vars.mediaPlayerLyricsAutoScroll !== undefined ? Vars.mediaPlayerLyricsAutoScroll : true

    function cleanTrackTitle(title) {
        if (!title) return "";
        return title
            .replace(/\s*\(feat\..*?\)/gi, "")
            .replace(/\s*\[feat\..*?\]/gi, "")
            .replace(/\s*\(ft\..*?\)/gi, "")
            .replace(/\s*\[ft\..*?\]/gi, "")
            .replace(/\s*\(remastered.*?\)/gi, "")
            .replace(/\s*\[remastered.*?\]/gi, "")
            .replace(/\s*\(live.*?\)/gi, "")
            .replace(/\s*\[live.*?\]/gi, "")
            .replace(/\s*\(official.*?\)/gi, "")
            .replace(/\s*\[official.*?\]/gi, "")
            .replace(/\s*-\s*remastered.*/gi, "")
            .replace(/\s*-\s*live.*/gi, "")
            .replace(/\s*-\s*single.*/gi, "")
            .replace(/\s*-\s*ep.*/gi, "")
            .trim();
    }

    function fetchLyrics(artist, title) {
        var queryTrack = (artist || "") + " - " + (title || "");
        if (currentLyricsTrack === queryTrack && (isLoadingLyrics || hasSyncedLyrics || lyricsText !== noLyrics)) return;

        currentLyricsTrack = queryTrack;
        hasSyncedLyrics = false;
        syncedLyricsLines = [];
        currentLyricIndex = -1;
        // (they are looked up by both names)
        if (!artist || !title) { isLoadingLyrics = false; lyricsText = noLyrics; return; }

        lyricsText = "";
        isLoadingLyrics = true;
        fetcher.next = [queryTrack, "timeout", "20", "lyrics-fetcher", artist, cleanTrackTitle(title) || title, "--raw"];
        fetcher.start();
    }
    readonly property string noLyrics: "No lyrics for this song"
    // however it ends (nothing found, no network, not installed), it says so
    Process {
        id: fetcher
        property string asked: ""
        // (one at a time: the song changing meanwhile, the newest is looked up after it)
        property var next: null
        function start() { if (running || !next) return; asked = next[0]; command = next.slice(1); next = null; running = true }
        stdout: StdioCollector {
            onStreamFinished: {
                if (fetcher.asked !== mediaPlayerRoot.currentLyricsTrack) return;
                var out = text.trim();
                mediaPlayerRoot.isLoadingLyrics = false;
                mediaPlayerRoot.lyricsText = out.length > 0 && !out.startsWith("Error:") && !/^[^\n]*not found[^\n]*$/i.test(out) ? out : mediaPlayerRoot.noLyrics;
                if (mediaPlayerRoot.lyricsText === out) mediaPlayerRoot.parseSyncedLyrics(out);
            }
        }
        // (not started at all: no stream to finish)
        onRunningChanged: if (!running) { Qt.callLater(start); quietly.restart() }
    }
    Timer {
        id: quietly
        interval: 500
        onTriggered: if (!fetcher.running && !fetcher.next && mediaPlayerRoot.isLoadingLyrics) {
            mediaPlayerRoot.isLoadingLyrics = false;
            mediaPlayerRoot.lyricsText = mediaPlayerRoot.noLyrics;
        }
    }

    property string currentTrackId: mprisPlayer ? (mprisPlayer.trackArtist + " - " + (mprisPlayer.trackTitle || "")) : ""
    onCurrentTrackIdChanged: {
        if (isExpanded) {

            // (the player itself may have gone)
            fetchLyrics(mprisPlayer?.trackArtist, mprisPlayer?.trackTitle || mprisPlayer?.metadata?.["xesam:title"]);
        }
    }

    onIsExpandedChanged: {
        if (isExpanded) {
            fetchLyrics(mprisPlayer ? mprisPlayer.trackArtist : "", mprisPlayer ? (mprisPlayer.trackTitle || (mprisPlayer.metadata ? mprisPlayer.metadata["xesam:title"] : "")) : "");
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: mprisPlayer && mprisPlayer.isPlaying && isExpanded && hasSyncedLyrics && autoScrollLyrics
        onTriggered: {
            if (!mprisPlayer || !hasSyncedLyrics) return;
            var posSec = mprisPlayer.position / timeScale;
            var newIndex = -1;
            for (var i = 0; i < syncedLyricsLines.length; i++) {
                if (posSec >= syncedLyricsLines[i].time) {
                    newIndex = i;
                } else {
                    break;
                }
            }
            if (newIndex !== currentLyricIndex) {
                currentLyricIndex = newIndex;
            }
        }
    }

    Layout.fillWidth: isExpanded && isHorizontalExpansion ? false : true
    Layout.preferredWidth: isExpanded && isHorizontalExpansion ? 900 : -1
    Layout.preferredHeight: isExpanded && !isHorizontalExpansion ? 650 : restHeight
    Behavior on Layout.preferredHeight {
        NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
    }
    Behavior on Layout.preferredWidth {
        NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
    }
    color: "transparent"

    // the card itself: all of it, but for what the cover sticks out by
    Item {
        id: card
        anchors.fill: parent
        anchors.topMargin: mediaPlayerRoot.artOut
        anchors.bottomMargin: mediaPlayerRoot.artUnder
    }

    Primitives.SquircleMask {
        id: rootMaskShape
        anchors.fill: card
        property real targetRad: Vars.corner(32)
        topLeftRadius: targetRad
        topRightRadius: targetRad
        bottomLeftRadius: targetRad
        bottomRightRadius: targetRad
        color: "black"
        visible: true // Keep visible true, hide via ShaderEffectSource
        antialiasing: true
        smooth: true
    }

    ShaderEffectSource {
        id: rootMask
        sourceItem: rootMaskShape
        anchors.fill: card
        hideSource: true
        visible: false
        // Supersampled so the rounded-corner mask the MultiEffects below cut against has more
        // antialiasing to work with than a flat 1:1 capture would give them.
        textureSize: Qt.size(width * 2, height * 2)
        smooth: true
    }

    // Background Image
    Cover {
        id: bgArt
        anchors.fill: parent
        from: mprisPlayer && mprisPlayer.trackArtUrl ? mprisPlayer.trackArtUrl : ""
        sourceSize.width: 384   // (it is only shown blurred)
        fillMode: Image.PreserveAspectCrop
        visible: false
    }

    Item {
        id: combinedBackground
        anchors.fill: card
        layer.enabled: true
        layer.smooth: true
        layer.samples: Vars.layerSamples
        // at opacity 0 rather than hidden: a hidden layer never passes on a new picture, so the background
        // was gone after the look (or the cover) changed
        opacity: 0
        visible: !pane.visible

        // Base background for when there is no album art or in opaque mode
        Rectangle {
            anchors.fill: parent
            color: mediaPlayerRoot.onDesktop ? mediaPlayerRoot.cardColor : Theme.part(mediaPlayerRoot.cardColor)
            visible: !bgArt.there || !Vars.isTranslucent(mediaPlayerRoot.onDesktop)
        }

        // Stage 1: Blur the background image
        Item {
            id: blurredBgLayer
            anchors.fill: parent
            layer.enabled: true
            layer.smooth: true
            layer.samples: Vars.layerSamples
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: Vars.blurAmount
                blur: 1.0
                saturation: 1.2
                autoPaddingEnabled: false
            }
            // (past the card on every side: the blur fades out at its picture's edges)
            anchors.margins: -Vars.blurAmount
            visible: bgArt.there && Vars.isTranslucent(mediaPlayerRoot.onDesktop)

            Image {
                anchors.fill: parent
                retainWhileLoading: true
                source: bgArt.source
                sourceSize.width: 384
                fillMode: Image.PreserveAspectCrop
            }
        }

        // Overlay for when album art is present to ensure text readability
        Rectangle {
            anchors.fill: parent
            color: mediaPlayerRoot.cardColor
            opacity: Vars.isTranslucent(mediaPlayerRoot.onDesktop) && !mediaPlayerRoot.onDesktop ? Math.max(0.78, Vars.componentOpacity) : 0.85
            visible: bgArt.there && Vars.isTranslucent(mediaPlayerRoot.onDesktop)
        }
    }

    Primitives.SquircleMask {
        id: pane
        visible: glass && Vars.widgetGlass
        glass: mediaPlayerRoot.onDesktop
        anchors.fill: card
        radius: Vars.corner(32)
        color: Vars.tColor(mediaPlayerRoot.cardColor, Vars.widgetOpacity, true)
    }

    // Stage 2: Mask the combined background to perfectly fit the rounded corners
    Item {
        anchors.fill: card
        visible: !pane.visible

        MultiEffect {
            anchors.fill: parent
            // (on the desktop the whole card lets the wallpaper through, cover and all, like the other widgets)
            opacity: mediaPlayerRoot.onDesktop && Vars.isTranslucent(mediaPlayerRoot.onDesktop) ? Vars.widgetOpacity : 1
            source: combinedBackground
            maskEnabled: true
            maskSource: rootMask
            // the whole of the mask's own soft edge: a smaller spread cuts it to stair steps
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }
    }

    property int slideDirection: 1

    property real timeScale: {
        if (!mprisPlayer) return 1000000;
        if (mprisPlayer.length > 10000000) return 1000000;
        if (mprisPlayer.length > 10000) return 1000;
        if (mprisPlayer.length > 0) return 1;
        if (mprisPlayer.position > 10000000) return 1000000;
        if (mprisPlayer.position > 10000) return 1000;
        return 1000000;
    }

    function formatTime(val) {
        if (isNaN(val) || val <= 0)
            return "0:00";
        let totalSeconds = Math.floor(val / timeScale);
        let mins = Math.floor(totalSeconds / 60);
        let secs = Math.floor(totalSeconds % 60);
        return mins + ":" + (secs < 10 ? "0" : "") + secs;
    }

    // (four times a second: looked at once a second, some seconds were skipped)
    Timer {
        interval: 250
        repeat: true
        running: mprisPlayer && mprisPlayer.isPlaying
        onTriggered: {
            if (mprisPlayer && typeof mprisPlayer.positionChanged === "function") {
                mprisPlayer.positionChanged();
            }
        }
    }

    Item {
        id: contentLayer
        anchors.fill: card
        // (a layer would cut the cover off at the card's edge)
        layer.enabled: !mediaPlayerRoot.artPops && mediaPlayerRoot.artOut === 0 && mediaPlayerRoot.artUnder === 0
        layer.smooth: true
        layer.samples: Vars.layerSamples
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: rootMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
        }

        Item {
            id: inner
            anchors.fill: parent
            anchors.margins: 16

            // (with the lyrics beside it, it keeps the width it had: 500 of the card's 900)
            Item {
                id: songArea
                width: isHorizontalExpansion ? 468 : inner.width
                height: !isExpanded || isHorizontalExpansion ? inner.height : isVertical ? mediaPlayerRoot.wordsY + words.implicitHeight : 148

                // the album art
                Item {
                    id: albumArtContainer
                    width: mediaPlayerRoot.artWide
                    height: mediaPlayerRoot.artWide
                    x: 74 + (songArea.width / 2 - 74) * mediaPlayerRoot.upright + mediaPlayerRoot.artAside - width / 2
                    y: mediaPlayerRoot.artMid - height / 2

                    // (upright, a tenth of its room is for the music to swell it into)
                    scale: mediaPlayerRoot.artScale
                    Behavior on scale {
                        NumberAnimation {
                            duration: Vars.animationDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Vars.customStandard
                        }
                    }

                // what's playing, as cava hears it (only while the control center is open and it plays)
                Cava { id: cava; running: mediaPlayerRoot.shown && mediaPlayerRoot.isPlaying && !Vars.reduceMotion }

                Cover {
                    id: albumImage
                    from: mprisPlayer && mprisPlayer.trackArtUrl ? mprisPlayer.trackArtUrl : ""
                    visible: false
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 384
                    sourceSize.height: 384
                    mipmap: true
                }

                // the cover in the media shape, stretching with the music (treble at 12 o'clock,
                // bass at 6) and turning while it plays: a Shape filled with the cover, as the
                // media island's (no layers or masks: Qt 6.12)
                Shape {
                    id: artShape
                    readonly property real coverZoom: 1 + Vars.mediaArtStretch   // (for the one that flies: AlbumWallpaper.qml)
                    Component.onCompleted: { shape = wanted; AlbumWall.covers = AlbumWall.covers.concat([artShape]) }
                    Component.onDestruction: AlbumWall.covers = AlbumWall.covers.filter(c => c && c !== artShape)
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    opacity: albumImage.there ? AlbumWall.left : 1
                    // (the shape on show: a new one takes its place once the old has shrunk away)
                    property string shape: ""
                    readonly property string wanted: mediaPlayerRoot.currentMediaPlayerShape
                    readonly property string basePath: M3.paths[shape || wanted] || M3.paths["12SidedCookie"]
                    readonly property var baseRadii: M3.radii(basePath, 48)
                    readonly property string path: cava.levels.length > 0
                        ? MusicPath.blob(50, 50, 1, cava.levels, Vars.mediaArtStretch, 48, baseRadii, rotation) : basePath

                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 10000
                        loops: Animation.Infinite
                        running: mediaPlayerRoot.shown && !Vars.reduceMotion
                        paused: running && !mediaPlayerRoot.isPlaying
                    }

                    // a new shape pops in: shrinks away and grows back as the new one
                    onWantedChanged: if (shape !== "" && shape !== wanted) shapeAnim.restart()
                    SequentialAnimation {
                        id: shapeAnim
                        NumberAnimation { target: artShape; property: "scale"; to: 0.01; duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customEmphasizedAccelerate }
                        ScriptAction { script: artShape.shape = artShape.wanted }
                        NumberAnimation { target: artShape; property: "scale"; to: 1.0; duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast }
                    }

                    // shown while there's no cover
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: Theme.part(mediaPlayerRoot.onDesktop ? Theme.surface_container_highest : Theme.surface_container, false, mediaPlayerRoot.onDesktop)
                        scale: Qt.size(artShape.width / 100, artShape.height / 100)
                        PathSvg { path: artShape.path }
                    }
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: "transparent"
                        fillItem: albumImage.there ? albumImage : null
                        // the cover at its own pixel size: fit it (covering, centred, as far as the
                        // music stretches the shape)
                        readonly property real tw: Math.max(1, albumImage.implicitWidth)
                        readonly property real th: Math.max(1, albumImage.implicitHeight)
                        readonly property real fit: Math.max(artShape.width / tw, artShape.height / th) * artShape.coverZoom
                        fillTransform: PlanarTransform.fromAffineMatrix(fit, 0, 0, fit, artShape.width / 2 - tw * fit / 2, artShape.height / 2 - th * fit / 2)
                        scale: Qt.size(artShape.width / 100, artShape.height / 100)
                        PathSvg { path: artShape.path }
                    }
                }
                // a tap: the cover flies onto the wallpaper (again: back in here)
                MouseArea {
                    anchors.fill: parent
                    enabled: albumImage.from !== ""
                    cursorShape: Qt.PointingHandCursor
                    onClicked: AlbumWall.toggle(albumImage.from, artShape, artShape.path)
                }
                SymbolIcon {
                    anchors.centerIn: parent
                    visible: !albumImage.there || AlbumWall.shown && AlbumWall.phase === ""
                    size: 48
                    color: !albumImage.there ? Theme.on_surface_variant : Theme.on_surface
                    text: !albumImage.there ? "music_note" : "wallpaper"
                }
                }

        // Right (upright: below): Metadata and Controls
        ColumnLayout {
            id: words
            x: mediaPlayerRoot.wordsX
            y: mediaPlayerRoot.wordsY
            width: songArea.width - x
            height: songArea.height - y
            spacing: 0

            // The title, as wide as the words go
            QsText {
                text: mprisPlayer ? (mprisPlayer.trackTitle || (mprisPlayer.metadata ? mprisPlayer.metadata["xesam:title"] : null) || mprisPlayer.identity || "Unknown Title") : "No Media Playing"
                font.family: Vars.fontFamily
                font.pixelSize: 22     // M3 title large, emphasized
                setWeight: 800
                color: Theme.on_surface
                elide: Text.ElideRight
                Layout.fillWidth: true
            }

            // Under it the artist, the time with the player it comes from, and Play/Pause
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 2
                spacing: 12

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 2

                    QsText {
                        text: mprisPlayer ? (mprisPlayer.trackArtist || "") : "Play something and it shows here"
                        font.family: Vars.fontFamily
                        font.pixelSize: 14
                        color: Theme.on_surface_variant
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        QsText {
                            text: formatTime(mprisPlayer ? mprisPlayer.position : 0) + " / " + formatTime(mprisPlayer ? mprisPlayer.length : 0)
                            font.family: Vars.fontFamily
                            font.pixelSize: 12
                            color: Theme.on_surface_variant
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        // Player Selector Pill
                        Primitives.Squircle {
                            id: playerSelectorPill
                            Layout.alignment: Qt.AlignVCenter
                            Layout.preferredWidth: playerSelectorRow.implicitWidth + 24
                            Layout.preferredHeight: 36
                            Layout.minimumWidth: Layout.preferredWidth
                            radius: Vars.corner(18)
                            antialiasing: true
                            // Tonal, so play/pause stays the one filled primary action on the card
                            color: Theme.secondary_container
                            visible: Mpris.players.values.length > 1

                            RowLayout {
                                id: playerSelectorRow
                                anchors.centerIn: parent
                                spacing: 4
                                QsText {
                                    text: mprisPlayer ? (mprisPlayer.identity || "Unknown") : "Player"
                                    font.family: Vars.fontFamily
                                    font.pixelSize: 14
                                    color: Theme.on_secondary_container
                                    setWeight: 600
                                }
                                SymbolIcon {
                                    size: 20
                                    color: Theme.on_secondary_container
                                    weight: 700
                                    text: "\ue5cf" // expand_more
                                }
                            }
                            MouseArea {
                                id: playerSelectorMouse
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
                                activeFocusOnTab: true
                                Primitives.FocusRing { target: playerSelectorMouse.parent }
                                onClicked: activate()
                                function activate() {
                                    playerDropdown.visible = !playerDropdown.visible;
                                }
                            }
                        }
                    }
                }

                // Play/Pause Button
                Primitives.Squircle {
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: 52
                    Layout.preferredHeight: 52
                    Layout.minimumWidth: 52
                    radius: Vars.corner(playHit.pressed ? 10 : 16)      // M3E large, squarer while pressed
                    Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                    antialiasing: true
                    color: Theme.primary

                    SymbolIcon {
                        filled: true
                        anchors.centerIn: parent
                        size: 28
                        color: Theme.on_primary
                        text: mprisPlayer && mprisPlayer.isPlaying ? "\ue034" : "\ue037" // pause : play_arrow
                    }
                    MouseArea {
                        id: playHit
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
                        activeFocusOnTab: true
                        Primitives.FocusRing { target: parent.parent }
                        onClicked: activate()
                        function activate() {
                            if (!mprisPlayer)
                                return;
                            if (typeof mprisPlayer.togglePlaying === "function")
                                mprisPlayer.togglePlaying();
                            else if (typeof mprisPlayer.playPause === "function")
                                mprisPlayer.playPause();
                        }
                    }
                }
            }

            Item {
                Layout.fillHeight: true
            } // pushes bottom controls down

            // Bottom Section: Progress and Prev/Next, with shuffle and repeat round them where the player has them
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Layout.alignment: Qt.AlignBottom

                MediaMode {
                    visible: !!mprisPlayer && mprisPlayer.shuffleSupported
                    on: visible && mprisPlayer.shuffle
                    text: "shuffle"
                    Accessible.name: "Shuffle"
                    onUsed: mprisPlayer.shuffle = !mprisPlayer.shuffle
                }

                // Previous
                SymbolIcon {
                    filled: true
                    size: 26
                    color: Theme.on_surface_variant
                    text: "\ue045" // skip_previous
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
                        activeFocusOnTab: true
                        Primitives.FocusRing { target: parent.parent }
                        onClicked: activate()
                        function activate() {
                            mediaPlayerRoot.slideDirection = -1;
                            parent.pop();
                            if (mprisPlayer)
                                mprisPlayer.previous();
                        }
                    }
                }

                // Progress Bar Container
                Item {
                    id: progressContainer
                    Layout.fillWidth: true
                    Layout.preferredHeight: 24

                    property bool isDragging: false
                    property real dragRatio: 0
                    // one thickness for the wave and the straight rest, as the media island's
                    // timeline (Settings: Media player wave thickness)
                    readonly property real thick: Vars.mediaPlayerWaveThickness > 0 ? Vars.mediaPlayerWaveThickness : 4
                    property real playRatio: {
                        if (isDragging)
                            return dragRatio;
                        return mprisPlayer && mprisPlayer.length > 0 && mprisPlayer.position !== undefined ? Math.max(0, Math.min(1, mprisPlayer.position / mprisPlayer.length)) : 0;
                    }

                    // Vertical handle (the `|` in the image)
                    Rectangle {
                        id: handle
                        anchors.verticalCenter: parent.verticalCenter
                        x: progressContainer.playRatio * (parent.width - width)
                        width: progressContainer.isDragging ? 2 : 4
                        Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                        height: progressContainer.thick + 14
                        radius: width / 2
                        antialiasing: true
                        color: Theme.primary
                    }

                    // Squiggly played track
                    Canvas {
                        id: squigglyCanvas
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        width: Math.max(0, handle.x - 6)
                        height: 24
                        renderTarget: Canvas.FramebufferObject
                        antialiasing: true
                        smooth: true
                        layer.enabled: true
                        layer.samples: Vars.layerSamples
                        layer.smooth: true

                        property color waveColor: Theme.primary
                        property real phase: 0

                        NumberAnimation on phase {
                            from: 0
                            to: Math.PI * 2
                            duration: 1500
                            loops: Animation.Infinite
                            running: mediaPlayerRoot.shown && !!mprisPlayer && mprisPlayer.isPlaying
                        }

                        onPaint: {
                            var ctx = getContext("2d");
                            ctx.reset();
                            ctx.clearRect(0, 0, width, height);
                            if (width <= 0)
                                return;

                            var lw = progressContainer.thick;
                            // (at the start of a song there's no room for a wave yet: a dot, then it swells)
                            var amplitude = 3 * Math.min(1, Math.max(0, width - lw) / 24);
                            var frequency = 0.25;

                            ctx.beginPath();
                            ctx.lineWidth = lw;
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            ctx.strokeStyle = waveColor;

                            var pad = lw / 2;
                            var startX = pad;
                            var endX = Math.max(startX, width - pad);

                            for (var x = startX; x <= endX; x += 0.5) {
                                var y = height / 2 + Math.sin(x * frequency - phase) * amplitude;
                                if (x === startX)
                                    ctx.moveTo(x, y);
                                else
                                    ctx.lineTo(x, y);
                            }
                            var finalY = height / 2 + Math.sin(endX * frequency - phase) * amplitude;
                            ctx.lineTo(endX, finalY);

                            ctx.stroke();
                        }

                        onWidthChanged: requestPaint()
                        onWaveColorChanged: requestPaint()
                        onPhaseChanged: requestPaint()
                    }

                    // Unplayed track
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: handle.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        height: progressContainer.thick
                        radius: height / 2
                        antialiasing: true
                        color: Theme.part(Theme.secondary_container, true, mediaPlayerRoot.onDesktop)

                        // Unplayed part dot (from the image)
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.right: parent.right
                            anchors.rightMargin: (parent.height - height) / 2
                            width: 4
                            height: 4
                            radius: 2
                            antialiasing: true
                            color: Theme.primary
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor

                        onPressed: mouse => {
                            progressContainer.isDragging = true;
                            progressContainer.dragRatio = Math.max(0, Math.min(1, mouse.x / width));
                        }

                        onPositionChanged: mouse => {
                            if (pressed) {
                                progressContainer.dragRatio = Math.max(0, Math.min(1, mouse.x / width));
                            }
                        }

                        onReleased: mouse => {
                            if (progressContainer.isDragging) {
                                progressContainer.dragRatio = Math.max(0, Math.min(1, mouse.x / width));
                                progressContainer.isDragging = false;
                                if (mprisPlayer && mprisPlayer.length > 0 && mprisPlayer.canSeek) {
                                    mprisPlayer.position = progressContainer.dragRatio * mprisPlayer.length;
                                }
                            }
                        }
                    }
                }

                // Next
                SymbolIcon {
                    filled: true
                    size: 26
                    color: Theme.on_surface_variant
                    text: "\ue044" // skip_next
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
                        activeFocusOnTab: true
                        Primitives.FocusRing { target: parent.parent }
                        onClicked: activate()
                        function activate() {
                            mediaPlayerRoot.slideDirection = 1;
                            parent.pop();
                            if (mprisPlayer)
                                mprisPlayer.next();
                        }
                    }
                }
                MediaMode {
                    visible: !!mprisPlayer && mprisPlayer.loopSupported
                    on: Sound.repeats(mprisPlayer)
                    text: Sound.repeatIcon(mprisPlayer)
                    Accessible.name: "Repeat"
                    onUsed: Sound.repeatNext(mprisPlayer)
                }

                // Expand Lyrics Button
                SymbolIcon {
                    visible: mediaPlayerRoot.hasSong
                    size: 26
                    color: Theme.on_surface_variant
                    text: mediaPlayerRoot.isExpanded ? "\ue5ce" : "\ue5cf" // expand_less : expand_more
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
                        activeFocusOnTab: true
                        Primitives.FocusRing { target: parent.parent }
                        onClicked: activate()
                        function activate() { mediaPlayerRoot.isExpanded = !mediaPlayerRoot.isExpanded }
                    }
                }
            }
        }
    }

    // Lyrics Area: beside the song, a column of its own as high as the card, its lines from the left; or under it, in the
    // middle. As big as it will be from the start: the card grows round it, then the lines come in
    Item {
        id: lyricsArea
        readonly property bool beside: mediaPlayerRoot.isHorizontalExpansion
        readonly property int align: beside ? Text.AlignLeft : Text.AlignHCenter
        // how far the cover sticks out while they're open (upright it is its plain size, 148, then): so they stay where
        // they are as they fade out, though the cover grows again
        readonly property real over: !mediaPlayerRoot.isVertical ? mediaPlayerRoot.artOver : !mediaPlayerRoot.artPops ? 0
            : Math.max(0, Math.min(148 * 0.7, 74 - 148 * mediaPlayerRoot.artSeen / mediaPlayerRoot.artAcross / 6 + 16 - mediaPlayerRoot.currentMediaPlayerArtOffsetY))
        // (under the song, and under the cover where that hangs lower)
        readonly property real under: mediaPlayerRoot.isVertical ? 148 - over + 16 + words.implicitHeight
            : Math.max(148, mediaPlayerRoot.artPops ? mediaPlayerRoot.artSpot - 16 + mediaPlayerRoot.artSeen / 2 : 0)
        x: beside ? songArea.width + 32 : 0
        y: beside ? -16 : under + 16
        width: beside ? 900 - 32 - x - 8 : inner.width
        height: beside ? 180 : Math.max(0, 650 - 32 - over - y)
        opacity: mediaPlayerRoot.isExpanded ? 1 : 0
        visible: opacity > 0
        Primitives.ContentFade on opacity { after: Vars.animationDuration * 0.6 }
        clip: true

        ListView {
            id: lyricsListView
            anchors.fill: parent
            visible: mediaPlayerRoot.hasSyncedLyrics
            model: mediaPlayerRoot.syncedLyricsLines
            clip: true
            spacing: 12

            currentIndex: Math.max(0, mediaPlayerRoot.currentLyricIndex)   // (before the first line: at it, not at nothing)
            preferredHighlightBegin: height / 2 - 20
            preferredHighlightEnd: height / 2 + 20
            // StrictlyEnforceRange locks the viewport to the synced currentIndex, so without
            // this override, a manual scroll snaps straight back and the rest of the lyrics
            // are never reachable. Dragging suspends the lock; it resumes a few seconds after
            // the user lets go so the view still catches back up to playback on its own.
            highlightRangeMode: (mediaPlayerRoot.autoScrollLyrics && !mediaPlayerRoot.lyricsManualScroll) ? ListView.StrictlyEnforceRange : ListView.NoHighlightRange
            // (it opens on the line being sung, not on its way there)
            highlightMoveDuration: lyricsArea.opacity < 1 ? 0 : Vars.animationDuration

            header: Item { width: lyricsListView.width; height: Math.max(0, lyricsListView.height / 2 - 20) }
            footer: Item { width: lyricsListView.width; height: Math.max(0, lyricsListView.height / 2 - 20) }

            onDraggingChanged: {
                if (dragging) {
                    mediaPlayerRoot.lyricsManualScroll = true;
                    lyricsAutoScrollResumeTimer.stop();
                } else if (!flicking) {
                    lyricsAutoScrollResumeTimer.restart();
                }
            }
            onFlickingChanged: {
                if (!flicking && mediaPlayerRoot.lyricsManualScroll) {
                    lyricsAutoScrollResumeTimer.restart();
                }
            }

            // Plain mouse-wheel scrolling doesn't set dragging/flicking, so it needs its own
            // detection to suspend the playback lock; target: null means it only observes and
            // leaves the Flickable's own wheel handling (and bounds-based propagation) intact.
            WheelHandler {
                target: null
                onWheel: {
                    mediaPlayerRoot.lyricsManualScroll = true;
                    lyricsAutoScrollResumeTimer.restart();
                }
            }

            Timer {
                id: lyricsAutoScrollResumeTimer
                interval: 3000
                onTriggered: mediaPlayerRoot.lyricsManualScroll = false
            }

            Behavior on contentY {
                enabled: lyricsArea.opacity === 1 && mediaPlayerRoot.autoScrollLyrics && !mediaPlayerRoot.lyricsManualScroll && !lyricsListView.dragging && !lyricsListView.flicking
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard
                }
            }
            
            delegate: QsText {
                // (asked for: SmoothText has a required property, so nothing arrives by itself)
                required property var modelData
                required property int index
                width: ListView.view.width
                text: modelData.text
                font.family: Vars.fontFamily
                font.pixelSize: (mediaPlayerRoot.autoScrollLyrics && index === mediaPlayerRoot.currentLyricIndex) ? 22 : 16
                setWeight: (mediaPlayerRoot.autoScrollLyrics && index === mediaPlayerRoot.currentLyricIndex) ? 800 : 500
                color: (mediaPlayerRoot.autoScrollLyrics && index === mediaPlayerRoot.currentLyricIndex) ? Theme.on_surface : Theme.on_surface_variant
                // (beside the song only five lines fit: they fade towards the card's edges, unless you scroll)
                opacity: !mediaPlayerRoot.autoScrollLyrics ? 0.85 : index === mediaPlayerRoot.currentLyricIndex ? 1
                    : lyricsArea.beside && !mediaPlayerRoot.lyricsManualScroll ? Math.max(0.15, 0.85 - 0.3 * Math.abs(index - mediaPlayerRoot.currentLyricIndex)) : 0.6
                wrapMode: Text.WordWrap
                horizontalAlignment: lyricsArea.align
                
                Behavior on font.pixelSize { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                Behavior on opacity { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            }
        }
        
        Flickable {
            anchors.fill: parent
            visible: !mediaPlayerRoot.hasSyncedLyrics && !mediaPlayerRoot.isLoadingLyrics
            contentWidth: width
            contentHeight: lyricsTextColumn.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick
            
            Column {
                id: lyricsTextColumn
                width: parent.width
                spacing: 24

                QsText {
                    width: parent.width
                    text: "These don't follow the song"
                    font.family: Vars.fontFamily
                    font.pixelSize: 14
                    color: Theme.on_surface_variant
                    font.italic: true
                    horizontalAlignment: lyricsArea.align
                    visible: mediaPlayerRoot.lyricsText !== "" && mediaPlayerRoot.lyricsText !== mediaPlayerRoot.noLyrics
                }
                
                QsText {
                    id: lyricsTextElement
                    width: parent.width
                    text: mediaPlayerRoot.lyricsText
                    font.family: Vars.fontFamily
                    font.pixelSize: 16
                    color: Theme.on_surface
                    opacity: 0.85
                    wrapMode: Text.WordWrap
                    horizontalAlignment: lyricsArea.align
                }
            }
        }

        Primitives.LoadingIndicator {
            anchors.centerIn: parent
            width: 96
            height: 96
            running: mediaPlayerRoot.isLoadingLyrics
        }
    }
    }
    } // end of contentLayer

    // Backdrop area to dismiss player dropdown when clicking outside
    MouseArea {
        anchors.fill: parent
        z: 95
        enabled: playerDropdown.visible
        visible: enabled
        onClicked: playerDropdown.visible = false
    }

    // MPRIS Player Dropdown
    Item {
        id: playerDropdown
        x: 0
        y: 0
        width: 190
        height: Math.min(Math.max(44, mediaPlayerRoot.height - 24), playerColumn.implicitHeight + 8)
        property real radius: Vars.radiusMedium
        visible: false
        z: 100

        onVisibleChanged: mediaPlayerRoot.updateDropdownPosition()
        onHeightChanged: mediaPlayerRoot.updateDropdownPosition()

        Primitives.Squircle {
            anchors.fill: parent
            radius: playerDropdown.radius
            // The same tonal family as the selector it opens from
            color: Theme.secondary_container
        }

        Flickable {
            id: playerDropdownFlickable
            anchors.fill: parent
            anchors.margins: 4
            contentHeight: playerColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Column {
                id: playerColumn
                width: playerDropdownFlickable.width
                spacing: 2

                Repeater {
                    model: Mpris.players.values
                    delegate: Primitives.Squircle {
                        width: playerColumn.width
                        height: 36
                        radius: Vars.radiusSmall
                        antialiasing: true
                        // M3 hover state layer: the content color at 8%
                        color: itemMouse.containsMouse ? Qt.rgba(Theme.on_secondary_container.r, Theme.on_secondary_container.g, Theme.on_secondary_container.b, 0.08) : "transparent"
                        Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            spacing: 12

                            QsText {
                                text: modelData.identity || "Unknown"
                                font.family: Vars.fontFamily
                                font.pixelSize: 14
                                color: mprisPlayer === modelData ? Theme.on_secondary_container : Qt.rgba(Theme.on_secondary_container.r, Theme.on_secondary_container.g, Theme.on_secondary_container.b, 0.7)
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                verticalAlignment: Text.AlignVCenter
                            }

                            SymbolIcon {
                                size: 18
                                color: Theme.on_secondary_container
                                text: "\ue876" // check
                                visible: mprisPlayer === modelData
                                }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            // the keys: Tab and the arrows reach it, Enter / Space work it (core/keynav.js)
                            activeFocusOnTab: true
                            Primitives.FocusRing { target: itemMouse.parent }
                            onClicked: activate()
                            function activate() {
                                mediaPlayerRoot.preferredMprisPlayer = modelData;
                                playerDropdown.visible = false;
                            }
                        }
                    }
                }
            }
        }
    }

    // Root masks have been replaced with MultiEffect source masking and Rectangle radius
}
