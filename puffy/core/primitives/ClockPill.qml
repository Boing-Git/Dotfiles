import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "m3shapes.js" as M3
import "../.."
import Quickshell
import QtQuick.Layouts
import "../../theme"
import "." as Primitives

Item {
    id: root
    property bool isVertical: Vars.pillPosition === "Left" || Vars.pillPosition === "Right"
    onIsVerticalChanged: { if (timeTimer) timeTimer.triggered(); }
    // Same value as contentGrid's own spacing below, so the clock-to-icon gap and the two edge
    // margins read as one consistent rhythm instead of a cramped inner gap between two much
    // wider outer ones.
    property int contentGap: 7
    // Rounded up to an even number so (width - contentGrid.implicitWidth) always splits into two
    // equal integer-pixel margins instead of occasionally leaving left and right a pixel off.
    // Vertical mode's content (DateStatusIcon) already carries its own ~10px of built-in padding
    // around the ring/badges, so a full +24 here on top of that compounded into a visibly
    // oversized gap — +8 leaves a smaller margin budget that reads as deliberate spacing instead
    // of doubled-up padding.
    width: isVertical ? Math.max(48, contentGrid.implicitWidth + 8) : (Math.ceil((contentGrid.implicitWidth + contentGap * 2) / 2) * 2)
    height: isVertical ? (contentGrid.implicitHeight + 44) : Vars.clockPillThickness
    signal clicked
    // the date badge, clicked: the control centre (the rest of the pill grows what's playing)
    signal badgeClicked
    signal rightClicked
    signal scrolled(int delta)
    property string timeString: ""
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    property alias panel: clockRect
    property bool isHovered: dragArea.containsMouse

    // what's playing, small, as an island's compact form: the cover in the media shape at the
    // start (turning, as the media island's does), the music's level as four bars at the end
    readonly property var player: NowPlaying.player
    readonly property bool hasMusic: NowPlaying.playing && !gameMode
    Cava { id: miniCava; running: root.hasMusic && root.visible && !Vars.reduceMotion }

    // No physics strings or translation properties needed

    Primitives.SquircleMask {
        id: clockRect
        docked: true
        hovered: dragArea.containsMouse
        pressed: dragArea.pressed
        width: parent.width
        height: parent.height
        property real targetRad: Math.min(root.width, root.height) / 2
        color: Vars.tColor(Theme.surface, Vars.panelOpacity)
        topLeftRadius: Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        topRightRadius: Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomLeftRadius: Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomRightRadius: Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        z: 1

        Primitives.Squircle {
            antialiasing: true
            anchors.fill: parent
            topLeftRadius: clockRect.topLeftRadius
            topRightRadius: clockRect.topRightRadius
            bottomLeftRadius: clockRect.bottomLeftRadius
            bottomRightRadius: clockRect.bottomRightRadius
            color: dragArea.pressed ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.10) : (dragArea.containsMouse ? Qt.rgba(Theme.surface.r, Theme.surface.g, Theme.surface.b, 0.08) : "transparent")
            Behavior on color {
                enabled: !root.gameMode
                ColorAnimation {
                    duration: Vars.animationDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Vars.customStandard
                }
            }
        }

        Timer {
            id: timeTimer
            interval: 1000
            running: true
            repeat: true
            onTriggered: {
                var d = new Date();

                // Time Logic
                var h = d.getHours();
                var m = d.getMinutes();
                h = h % 12;
                if (h === 0)
                    h = 12;
                if (h < 10)
                    h = "0" + h;
                if (m < 10)
                    m = "0" + m;

                if (root.isVertical) {
                    root.timeString = h + "\n" + m;
                } else {
                    root.timeString = h + ":" + m;
                }
            }
            Component.onCompleted: triggered()
        }

        Grid {
            id: contentGrid
            anchors.centerIn: parent
            spacing: root.isVertical ? 2 : root.contentGap
            columns: root.isVertical ? 1 : 4
            rows: root.isVertical ? 4 : 1
            horizontalItemAlignment: Grid.AlignHCenter
            verticalItemAlignment: Grid.AlignVCenter
            // Horizontal-only: in vertical mode (Left/Right panel position) this is a single
            // column, so a right-only pad with no matching left pad shifted anchors.centerIn's
            // padded bounding box without shifting the content inside it — the icon and time text
            // rendered visibly off-center in the pill instead of centered, i.e. the uneven margins.
            rightPadding: root.isVertical ? 0 : root.hasMusic ? 8 : 20

            Primitives.DateStatusIcon {
                id: dateStatusIcon
                // left button only: a right click and the wheel go on to the pill's own area
                MouseArea {
                    id: badgeArea
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.badgeClicked()
                }
                // (a HoverHandler: it shares the hover with the pill's own area)
                HoverHandler { id: badgeHover }
                // its own state layer, so the badge reads as a button of its own
                Primitives.Squircle {
                    anchors.centerIn: parent
                    width: parent.width + 8
                    height: parent.height + 4
                    radius: height / 2
                    z: -1
                    color: Theme.on_surface
                    opacity: badgeArea.pressed ? 0.10 : badgeHover.hovered ? 0.08 : 0
                    Behavior on opacity { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                }
            }
            // the song's cover sits by its time and bars, the date dial keeps the pill's start
            Item {
                id: miniArt
                visible: root.hasMusic
                width: 24
                height: 24
                
                Image {
                    id: miniImg
                    source: root.player && root.player.trackArtUrl ? root.player.trackArtUrl : ""
                    visible: false
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 72
                    sourceSize.height: 72
                    mipmap: true
                }
                Shape {
                    id: miniShape
                    anchors.fill: parent
                    preferredRendererType: Shape.CurveRenderer
                    readonly property string path: M3.paths[Vars.mediaPlayerShape] || M3.paths["12SidedCookie"]
                    RotationAnimation on rotation {
                        from: 0
                        to: 360
                        duration: 12000
                        loops: Animation.Infinite
                        running: miniArt.visible && !Vars.reduceMotion
                    }
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: Theme.primary_container
                        scale: Qt.size(miniShape.width / 100, miniShape.height / 100)
                        PathSvg { path: miniShape.path }
                    }
                    ShapePath {
                        strokeColor: "transparent"
                        fillColor: "transparent"
                        fillItem: miniImg.status === Image.Ready ? miniImg : null
                        readonly property real tw: Math.max(1, miniImg.implicitWidth)
                        readonly property real th: Math.max(1, miniImg.implicitHeight)
                        readonly property real fit: Math.max(miniShape.width / tw, miniShape.height / th)
                        fillTransform: PlanarTransform.fromAffineMatrix(fit, 0, 0, fit, miniShape.width / 2 - tw * fit / 2, miniShape.height / 2 - th * fit / 2)
                        scale: Qt.size(miniShape.width / 100, miniShape.height / 100)
                        PathSvg { path: miniShape.path }
                    }
                }
            }
            QsText {
                id: clockText
                font.family: Vars.fontFamily
                font.pixelSize: 22
                setWeight: 600
                color: Theme.on_surface
                text: root.timeString
                horizontalAlignment: Text.AlignHCenter
                lineHeight: root.isVertical ? 0.9 : 1.0
            }
            // four bars, low to high pitch, each the loudest of its quarter of cava's 24
            Row {
                visible: root.hasMusic
                spacing: 2
                height: 18
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        readonly property var lv: miniCava.levels
                        readonly property real v: lv.length ? Math.max.apply(null, lv.slice(index * lv.length / 4, (index + 1) * lv.length / 4)) : 0.25
                        anchors.verticalCenter: parent.verticalCenter
                        width: 3
                        height: 4 + 14 * Math.max(0, Math.min(1, v))
                        radius: 1.5
                        color: Theme.primary
                    }
                }
            }
        }

        MouseArea {
            id: dragArea
            anchors.fill: parent
            anchors.margins: -6
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    root.rightClicked();
                } else {
                    root.clicked();
                }
            }
            onWheel: wheel => {
                root.scrolled(wheel.angleDelta.y);
            }
        }
    }
}
