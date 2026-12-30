import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtCore
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../../core/primitives/m3shapes.js" as M3

// A bar spectrum on the wallpaper, fed by a second, dedicated cava instance running in "raw"
// output mode (quickshell keeps it alive only while this widget is enabled/visible; the
// terminal visualizer's own ncurses instance, if any, is untouched). Positioned the same way as
// the other desktop widgets: either dragged freely or snapped to a wallpaper-mask peak.
PanelWindow {
    id: window
    color: "transparent"

    // Off in low-spec mode (cava's 60 fps analysis plus a shape per bar redrawn every frame) and
    // in game mode, for the same reason — this already fully stops the cava process and hides the
    // widget (onVisualizerEnabledChanged below), nothing further to wire up for either one
    property bool visualizerEnabled: (Vars.desktopAudioVisualizerEnabled !== undefined ? Vars.desktopAudioVisualizerEnabled : false) && !Vars.lowSpec && !(Vars.gameMode !== undefined && Vars.gameMode)
    property bool anchorEnabled: Vars.desktopAudioVisualizerAnchorEnabled !== undefined ? Vars.desktopAudioVisualizerAnchorEnabled : false
    property string anchorPoint: Vars.desktopAudioVisualizerAnchorPoint !== undefined ? Vars.desktopAudioVisualizerAnchorPoint : "Center"
    property int anchorCurve: Vars.desktopAudioVisualizerAnchorCurve !== undefined ? Vars.desktopAudioVisualizerAnchorCurve : 0
    property int barsCount: Vars.desktopAudioVisualizerBars !== undefined ? Vars.desktopAudioVisualizerBars : 24
    property string shapeName: Vars.desktopAudioVisualizerShape !== undefined ? Vars.desktopAudioVisualizerShape : "Sunny"
    property string shapeMode: Vars.desktopAudioVisualizerShapeMode !== undefined ? Vars.desktopAudioVisualizerShapeMode : "Single"
    property string colorMode: Vars.desktopAudioVisualizerColorMode !== undefined ? Vars.desktopAudioVisualizerColorMode : "Theme"
    property string colorChoice: Vars.desktopAudioVisualizerColor !== undefined ? Vars.desktopAudioVisualizerColor : "primary"
    property string gradientStart: Vars.desktopAudioVisualizerGradientStart !== undefined ? Vars.desktopAudioVisualizerGradientStart : "primary"
    property string gradientEnd: Vars.desktopAudioVisualizerGradientEnd !== undefined ? Vars.desktopAudioVisualizerGradientEnd : "tertiary"

    function resolveThemeColor(name) {
        if (name === "secondary") return Theme.secondary;
        if (name === "tertiary") return Theme.tertiary;
        if (name === "surface_variant") return Theme.surface_variant;
        if (name === "error") return Theme.error;
        if (name === "background") return Theme.background;
        return Theme.primary;
    }
    property string layoutMode: Vars.desktopAudioVisualizerLayout !== undefined ? Vars.desktopAudioVisualizerLayout : "Circular"
    property string positionShape: Vars.desktopAudioVisualizerPositionShape !== undefined ? Vars.desktopAudioVisualizerPositionShape : "Circle"
    // Only matters in Lines mode: Row draws the connected line flat, like Linear's bars would sit;
    // Shape traces it around positionShape's outline instead, the same outline Circular's shapes
    // sit on — a closed loop instead of an open row.
    property string lineArrangement: Vars.desktopAudioVisualizerLineArrangement !== undefined ? Vars.desktopAudioVisualizerLineArrangement : "Row"
    property real lineThickness: Vars.desktopAudioVisualizerLineThickness !== undefined ? Vars.desktopAudioVisualizerLineThickness : 4
    // Row arrangement only (a closed loop has no "side" or "direction" to flip): Mirror folds the
    // bars data in half and plays it back out again, so bass sits at both ends and treble meets in
    // the middle — symmetric, like a classic two-channel spectrum analyzer. Direction is which way
    // along the row the data reads, including rotating it onto a vertical column.
    property bool lineMirror: Vars.desktopAudioVisualizerLineMirror !== undefined ? Vars.desktopAudioVisualizerLineMirror : false
    property string lineDirection: Vars.desktopAudioVisualizerLineDirection !== undefined ? Vars.desktopAudioVisualizerLineDirection : "Left to Right"
    property real shapeSize: Vars.desktopAudioVisualizerShapeSize !== undefined ? Vars.desktopAudioVisualizerShapeSize : 26
    property real itemSpacing: Vars.desktopAudioVisualizerSpacing !== undefined ? Vars.desktopAudioVisualizerSpacing : 8
    property real circleRadius: Vars.desktopAudioVisualizerRadius !== undefined ? Vars.desktopAudioVisualizerRadius : 42
    property string maskShape: Vars.wallpaperMaskShape !== undefined ? Vars.wallpaperMaskShape : "9SidedCookie"
    property real maskScale: Vars.wallpaperMaskScale !== undefined ? Vars.wallpaperMaskScale : 1.05
    property int maskOffsetX: Vars.wallpaperMaskOffsetX !== undefined ? Vars.wallpaperMaskOffsetX : 0
    property int maskOffsetY: Vars.wallpaperMaskOffsetY !== undefined ? Vars.wallpaperMaskOffsetY : 0
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false

    visible: window.visualizerEnabled

    WlrLayershell.namespace: "quickshell-widgets-visualizer"
    WlrLayershell.layer: DesktopEdit.raised ? WlrLayer.Overlay : WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        item: visualizerContainer
    }

    Settings {
        id: visualizerSettings
        category: "DesktopAudioVisualizer_" + (window.screen ? window.screen.name : "")
        property int posX: 700
        property int posY: 500
        property real size: 1
    }

    // what its glass sees through itself: the wallpaper
    property alias glassScene: scene
    GlassScene { id: scene; widget: true }
    EditShrink { panel: window }

    M3Shapes { id: m3 }
    property var peaks: m3.getShapePeaks(window.maskShape)
    // Where each bar sits when arranged in Circular mode — evenly spaced by angle around
    // positionShape's own silhouette (a plain Circle by default, but any M3 shape traces that
    // shape's outline instead), recomputed only when the shape or bar count changes.
    property var outlinePoints: m3.getOutlinePoints(window.positionShape, Math.max(1, window.barsCount))

    property int computedX: {
        if (window.anchorEnabled && window.anchorCurve >= 0 && window.anchorCurve < peaks.length) {
            var peak = peaks[window.anchorCurve];
            var maskSize = Math.min(window.width, window.height) * window.maskScale;
            var centerX = window.width / 2 + window.maskOffsetX;
            var targetX = centerX - maskSize / 2 + (peak.x / 100.0) * maskSize;

            var widgetX = targetX;
            var pt = window.anchorPoint;
            if (pt === "TopCenter" || pt === "Center" || pt === "BottomCenter") widgetX -= frame.size * visualizerContainer.width / 2;
            else if (pt === "TopRight" || pt === "MiddleRight" || pt === "BottomRight") widgetX -= frame.size * visualizerContainer.width;
            return widgetX;
        }
        return frame.homeX;
    }

    property int computedY: {
        if (window.anchorEnabled && window.anchorCurve >= 0 && window.anchorCurve < peaks.length) {
            var peak = peaks[window.anchorCurve];
            var maskSize = Math.min(window.width, window.height) * window.maskScale;
            var centerY = window.height / 2 + window.maskOffsetY;
            var targetY = centerY - maskSize / 2 + (peak.y / 100.0) * maskSize;

            var widgetY = targetY;
            var pt = window.anchorPoint;
            if (pt === "MiddleLeft" || pt === "Center" || pt === "MiddleRight") widgetY -= frame.size * visualizerContainer.height / 2;
            else if (pt === "BottomLeft" || pt === "BottomCenter" || pt === "BottomRight") widgetY -= frame.size * visualizerContainer.height;
            return widgetY;
        }
        return frame.homeY;
    }

    // ---- Audio data ----
    // cava's latest frame, 0-1 per bar
    property var targetLevels: []
    // What's drawn. Every display frame each bar eases toward its target, rising fast and falling
    // slower, so motion stays fluid at any refresh rate instead of stepping at cava's 60 fps.
    property var levels: []
    // Each bar's spin, advanced by a speed that follows its level so it never jumps. A quiet bar
    // stops where it is.
    property var angles: []
    property string lastFrame: ""
    // Grid: how far the ripples have travelled over the ball, faster the louder it is
    property real flow: 0
    // Sand: the figures a plate can sing, low notes to high (its two wave numbers and their sign), the one it
    // sings now and the last one, how far it is between them, and how much of the sand has found its line
    readonly property var figures: [[1, 2, -1], [2, 3, -1], [1, 4, 1], [2, 4, 1], [3, 4, -1], [1, 5, 1], [3, 5, -1], [2, 6, 1], [4, 5, -1], [3, 7, 1]]
    property int figure: 0
    property int lastFigure: 0
    property real blend: 1
    property real settle: 0
    property real held: 0            // how long it has sung this one, s
    property var usual: []           // how loud each bar has been lately
    // the note that stands out most from what has been playing picks the figure
    function shakePlate(dt) {
        const n = levels.length, loud = loudness(0, 1);
        usual = levels.map((v, i) => (usual[i] ?? 0) + (v - (usual[i] ?? 0)) * Math.min(1, dt));
        settle += (1 - settle) * Math.min(1, 6 * loud * dt);
        blend = Math.min(1, blend + dt / 0.7);
        held += dt;
        if (held < 1.2 || loud < 0.05) return;
        const news = levels.map((v, i) => v - usual[i]);
        const next = Math.floor(news.indexOf(Math.max(...news)) / n * figures.length);
        if (next === figure) return;
        lastFigure = figure;
        figure = next;
        blend = 0;
        held = 0;
    }
    // how loud a part of the spectrum is, from and to as shares of it
    function loudness(from, to) {
        const part = levels.slice(Math.floor(from * levels.length), Math.ceil(to * levels.length));
        return part.length ? part.reduce((a, b) => a + b, 0) / part.length : 0;
    }

    readonly property string generatedConfigPath: Quickshell.env("HOME") + "/.cache/quickshell/cava-raw-generated.ini"
    readonly property string sourceConfigPath: Quickshell.env("HOME") + "/Dotfiles/config/cava/cava-raw.ini"

    // True once cava has failed to keep running (not installed, or crashes on start) — shown as a
    // message instead of a flat, unexplained bar row.
    property bool cavaMissing: false

    function restartVisualizer() {
        cavaMissing = false;
        lastFrame = "";
        cavaProc.running = false;
        configGenProc.running = false;
        configGenProc.running = true;
    }

    // Regenerates the per-bar-count config (cava only reads its bar count at startup, there's no
    // CLI override), then hands off to cavaProc once the file is ready.
    Process {
        id: configGenProc
        command: ["bash", "-c", "mkdir -p \"$HOME/.cache/quickshell\" && sed 's/^bars = .*/bars = " + window.barsCount + "/' " + JSON.stringify(window.sourceConfigPath) + " > " + JSON.stringify(window.generatedConfigPath)]
        running: false
        onExited: (code) => {
            if (code === 0 && window.visualizerEnabled) {
                cavaProc.running = true;
                cavaWatchdog.restart();
            }
        }
    }

    // cava failing to start (missing binary, bad config) exits almost immediately; if it isn't
    // still running shortly after we asked it to start, treat it as unavailable rather than
    // silently showing a flat, zero-height bar row with no explanation.
    Timer {
        id: cavaWatchdog
        interval: 1200
        repeat: false
        onTriggered: {
            if (window.visualizerEnabled && !cavaProc.running) {
                window.cavaMissing = true;
            }
        }
    }

    Process {
        id: cavaProc
        command: ["cava", "-p", window.generatedConfigPath]
        running: false
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: (data) => {
                // Silence repeats one all-zero frame 60 times a second, there's nothing to redraw
                if (data === window.lastFrame) return;
                window.lastFrame = data;
                var parts = data.split(";");
                var vals = [];
                for (var i = 0; i < parts.length; i++) {
                    var n = parseInt(parts[i]);
                    if (!isNaN(n)) vals.push(Math.max(0, Math.min(100, n)) / 100);
                }
                if (vals.length > 0) {
                    window.targetLevels = vals;
                    window.cavaMissing = false;
                    smoother.start();
                }
            }
        }
    }

    // Runs only while something moves, and stops once every bar has settled and none is spinning
    FrameAnimation {
        id: smoother
        // Time since the last update. Frames closer than 5 ms apart are skipped, so a 240 Hz
        // screen updates at 120 Hz and slower screens on every frame.
        property real pending: 0
        onTriggered: {
            var target = window.targetLevels;
            if (window.gameMode) {
                window.levels = target;
                smoother.stop();
                return;
            }
            smoother.pending += smoother.frameTime;
            if (smoother.pending < 0.005)
                return;
            // Capped so a stall doesn't turn into one big jump
            var dt = Math.min(smoother.pending, 0.05);
            smoother.pending = 0;
            var rise = 1 - Math.exp(-dt / 0.03);
            var fall = 1 - Math.exp(-dt / 0.14);
            var current = window.levels, spin = window.angles;
            var nextLevels = [], nextAngles = [];
            var moving = false;
            for (var i = 0; i < target.length; i++) {
                var t = target[i];
                var v = current[i] !== undefined ? current[i] : 0;
                v += (t - v) * (t > v ? rise : fall);
                if (Math.abs(t - v) < 0.002) v = t;
                else moving = true;
                nextLevels.push(v);
                // One turn per 2.6 s when barely audible, down to 0.4 s at full volume
                var a = spin[i] !== undefined ? spin[i] : 0;
                if (v > 0.04) {
                    a = (a + dt * 360000 / Math.max(260, 2600 - v * 2200)) % 360;
                    moving = true;
                }
                nextAngles.push(a);
            }
            window.levels = nextLevels;
            window.angles = nextAngles;
            if (moving && !Vars.reduceMotion) window.flow += dt * (0.3 + 2 * window.loudness(0, 0.2));
            if (card.isSand) window.shakePlate(dt);
            if (!moving && window.blend === 1) smoother.stop();
        }
    }

    onVisualizerEnabledChanged: {
        if (visualizerEnabled) restartVisualizer();
        else cavaProc.running = false;
    }
    onBarsCountChanged: {
        if (visualizerEnabled) restartVisualizer();
    }
    Component.onCompleted: {
        if (window.visualizerEnabled) restartVisualizer();
    }

    Item {
        id: visualizerContainer
        width: card.width
        height: card.height
        x: computedX
        y: computedY

        Behavior on x { enabled: window.anchorEnabled && !window.gameMode; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        Behavior on y { enabled: window.anchorEnabled && !window.gameMode; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        Item {
            id: card
            property bool backgroundEnabled: Vars.desktopAudioVisualizerBackgroundEnabled !== undefined ? Vars.desktopAudioVisualizerBackgroundEnabled : true
            // Each bar is its own square M3 shape rather than a stretched rectangle — a fixed
            // shapeSize keeps the shape's aspect 1:1 no matter how loud it gets; only scale,
            // position, color and rotation move, never the shape's own width vs. height.
            readonly property bool isCircular: window.layoutMode === "Circular"
            // "Grid": the ball of dots in NCS's videos, one sheet drawn by the graphics card (dots below)
            readonly property bool isGrid: window.layoutMode === "Grid"
            // "Sand": sand on a singing metal plate (Chladni's figures), drawn the same way
            readonly property bool isSand: window.layoutMode === "Sand"
            readonly property bool isDots: isGrid || isSand
            // "Lines": the shapes are gone entirely — just the bars' own peak positions (the same
            // ones Linear mode would sit shapes on) connected into one continuous stroked path, the
            // classic oscilloscope/spectrum-line look. Same footprint as Linear, since it falls
            // through to the same width/height/barsArea sizing below.
            readonly property bool isLines: window.layoutMode === "Lines"
            // Lines mode's own "Shape" arrangement traces the line around positionShape's outline
            // (closed loop) instead of a flat row — same outline, same ring sizing, Circular already
            // uses, so it folds into every isCircular-keyed size below rather than duplicating it.
            readonly property bool isLinesOnShape: isLines && window.lineArrangement === "Shape"
            readonly property bool isRing: isCircular || isLinesOnShape || isDots
            // The Row line rotated onto a vertical column — swaps which of width/height is the
            // "along the row" axis versus the "amplitude" axis, below and in linePoints.
            readonly property bool isLineVertical: isLines && !isLinesOnShape && (window.lineDirection === "Top to Bottom" || window.lineDirection === "Bottom to Top")
            readonly property real shapeSize: Math.max(6, window.shapeSize)
            readonly property real itemGap: Math.max(0, window.itemSpacing)
            readonly property real cellSize: shapeSize + itemGap
            readonly property real barMaxHeight: Math.max(shapeSize * 1.4, shapeSize * 2.6)
            // How far out a bar's shape sits when quiet; it pulses further out from there as it
            // gets louder, so the ring's total footprint needs headroom past ringRadius*1.5.
            readonly property real ringRadius: Math.max(shapeSize * 0.9, window.circleRadius)
            // True max reach from center: outline points can sit up to ~50/45 of ringRadius from
            // center (spiky shapes), plus a full pulse-out of 0.5×ringRadius at max amplitude,
            // plus half the shape's own size at its loudest scale (0.55 + 0.65 = 1.2 max).
            // This keeps the container tight rather than the old fixed-multiplier over-estimate.
            readonly property real actualRingExtent: ringRadius * 1.65 + shapeSize * 0.65
            readonly property real ringDiameter: actualRingExtent * 2 + shapeSize
            // Linear's and a Row line's two footprint dimensions — swapped between width/height
            // below when the line runs vertically instead of its usual horizontal row.
            readonly property real lineAlongExtent: Math.max(1, window.barsCount) * cellSize - itemGap
            readonly property real lineAcrossExtent: barMaxHeight + shapeSize
            width: (isRing ? ringDiameter : isLineVertical ? lineAcrossExtent : lineAlongExtent) + (backgroundEnabled ? Vars.spacingLarge * 2 : 0)
            height: (isRing ? ringDiameter : isLineVertical ? lineAlongExtent : lineAcrossExtent) + (backgroundEnabled ? Vars.spacingLarge * 2 : 8)
            // Background radius hugs the actual shape ring: in Circular mode it equals the ring's
            // true outer edge plus a medium padding gap — so the card clips tightly around the
            // shapes rather than leaving a large empty band. Capped at half the card size so it
            // never exceeds a perfect circle. Linear keeps the shell's normal rounding.
            readonly property real backgroundRadius: isRing
                ? Math.min(actualRingExtent + Vars.spacingMedium, Math.min(width, height) / 2)
                : Vars.radiusLarge

            Primitives.SquircleMask {
                glass: true
                anchors.fill: parent
                visible: card.backgroundEnabled
                antialiasing: true
                // Same surface as every desktop widget (clock, media player, vitals)
                color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true)
                topLeftRadius: card.backgroundRadius
                topRightRadius: card.backgroundRadius
                bottomLeftRadius: card.backgroundRadius
                bottomRightRadius: card.backgroundRadius

                Behavior on topLeftRadius { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on topRightRadius { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on bottomLeftRadius { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on bottomRightRadius { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
            }

            // Shown instead of a flat, misleading zero-height bar row when cava can't run at all
            // (not installed, or exits immediately) rather than leaving that unexplained.
            QsText {
                anchors.centerIn: parent
                visible: window.cavaMissing
                text: "cava not found"
                font.family: Vars.fontFamily
                font.pixelSize: 12
                color: Theme.on_surface_variant
            }

            // A plain Item rather than a Row/positioner — Circular mode needs to place shapes by
            // angle, which a linear positioner can't do, so both layouts compute their own
            // absolute x/y on the shape itself instead.
            Item {
                id: barsArea
                anchors.centerIn: parent
                width: card.isRing ? card.ringDiameter : card.isLineVertical ? card.lineAcrossExtent : card.lineAlongExtent
                height: card.isRing ? card.ringDiameter : card.isLineVertical ? card.lineAlongExtent : card.lineAcrossExtent
                // In Lines mode there are no per-bar shapes at all, just the connected path below.
                visible: !window.cavaMissing && !card.isDots && !card.isLines

                Repeater {
                    model: card.isDots ? 0 : window.barsCount
                    delegate: Item {
                        id: bar
                        required property int index

                        readonly property real percent: window.levels[index] !== undefined ? window.levels[index] : 0

                        // Theme mode: the bars blend from the primary to the secondary accent around
                        // the ring. Accent roles rather
                        // than fixed or container tones, which nearly vanish against the card in dark
                        // or light mode. Custom mode: a single user-chosen color for every bar
                        // instead. Either way, warmed toward the tertiary accent as this bar gets
                        // louder (tintLayer below).
                        readonly property real stopPos: window.barsCount > 1 ? index / (window.barsCount - 1) : 0
                        readonly property color gradientColor: Qt.rgba(Theme.primary.r + (Theme.secondary.r - Theme.primary.r) * stopPos,
                                                                       Theme.primary.g + (Theme.secondary.g - Theme.primary.g) * stopPos,
                                                                       Theme.primary.b + (Theme.secondary.b - Theme.primary.b) * stopPos, 1)
                        readonly property color customColor: window.resolveThemeColor(window.colorChoice)
                        readonly property color stopColor: window.colorMode === "Custom" ? customColor : gradientColor

                        // Gradient mode: every shape is filled with a two-color blend instead of a
                        // flat fill — the same "bake it into the SVG, colorize via string stops"
                        // approach used for the system vitals needle.
                        readonly property color gradStartColor: window.resolveThemeColor(window.gradientStart)
                        readonly property color gradEndColor: window.resolveThemeColor(window.gradientEnd)

                        // Single: every bar uses the one configured Bar Shape. All Shapes: each
                        // bar cycles through the full M3 shape catalog instead, index by index.
                        readonly property string barShape: window.shapeMode === "All Shapes"
                            ? m3.allShapeNames[index % m3.allShapeNames.length]
                            : window.shapeName

                        // Circular: sits on positionShape's own silhouette (a plain circle by
                        // default, or any other M3 shape's outline), pushed further out along that
                        // same direction as this band gets louder — a sunburst spectrum traced
                        // around whatever shape was chosen, not just a perfect ring. Linear: rises
                        // up a fixed-height track, as before. Either way only position/scale/
                        // rotation move; the shape itself always stays shapeSize x shapeSize.
                        readonly property var outlinePt: window.outlinePoints[index] !== undefined ? window.outlinePoints[index] : { x: 50, y: 8 }
                        readonly property real rawDX: outlinePt.x - 50
                        readonly property real rawDY: outlinePt.y - 50
                        readonly property real rawLen: Math.max(0.0001, Math.hypot(rawDX, rawDY))
                        // M3 shapes are drawn to roughly fill their 0-100 viewBox, reaching ~45
                        // from center at their widest — this normalizes that to card.ringRadius
                        // regardless of which shape is chosen, so the overall size stays controlled
                        // by the Radius setting while each shape's own silhouette is preserved.
                        readonly property real shapeToRingScale: card.ringRadius / 45.0
                        readonly property real pulseOut: percent * card.ringRadius * 0.5
                        readonly property real circX: barsArea.width / 2 + rawDX * shapeToRingScale + (rawDX / rawLen) * pulseOut - width / 2
                        readonly property real circY: barsArea.height / 2 + rawDY * shapeToRingScale + (rawDY / rawLen) * pulseOut - height / 2
                        readonly property real linX: index * card.cellSize
                        readonly property real linY: (1 - percent) * card.barMaxHeight

                        // Motion comes from `levels` and `angles`, which the smoother eases every
                        // display frame, so there are no per-property animations to restart and stutter
                        x: card.isCircular ? circX : linX
                        y: card.isCircular ? circY : linY
                        width: card.shapeSize
                        height: card.shapeSize
                        scale: 0.55 + percent * 0.65
                        rotation: window.angles[index] !== undefined ? window.angles[index] : 0

                        property string currentPath: m3.getPath(barShape)

                        function toRgb(c) {
                            return "rgb(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ")";
                        }
                        function shapeSvg(fill) {
                            return "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='" + currentPath + "' fill='" + fill + "'/></svg>";
                        }

                        // The SVGs depend only on the shape and theme, never on the level, so each is
                        // rasterised once rather than on every cava frame
                        Image {
                            anchors.fill: parent
                            smooth: true
                            antialiasing: true
                            mipmap: true
                            source: window.colorMode === "Gradient"
                                ? "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'>" +
                                  "<defs><linearGradient id='g' x1='0%25' y1='0%25' x2='100%25' y2='100%25'>" +
                                  "<stop offset='0%25' stop-color='" + bar.toRgb(bar.gradStartColor) + "'/>" +
                                  "<stop offset='100%25' stop-color='" + bar.toRgb(bar.gradEndColor) + "'/>" +
                                  "</linearGradient></defs>" +
                                  "<path d='" + bar.currentPath + "' fill='url(%23g)'/></svg>"
                                : bar.shapeSvg(bar.toRgb(bar.stopColor))
                        }

                        // The warm-up toward tertiary: the same shape in tertiary fading in on top,
                        // which blends exactly like mixing the two colors
                        Image {
                            id: tintLayer
                            anchors.fill: parent
                            visible: window.colorMode !== "Gradient"
                            opacity: bar.percent * 0.65
                            smooth: true
                            antialiasing: true
                            mipmap: true
                            source: visible ? bar.shapeSvg(bar.toRgb(Theme.tertiary)) : ""
                        }
                    }
                }
            }

            // Lines mode: one continuous stroked path through every bar's peak position, connected
            // instead of carrying a shape each. Row: the same x/y a Linear bar would sit at (an open
            // path). Shape: the same outline points and pulse-outward Circular's shapes sit on (a
            // closed loop, drawn as such below rather than by repeating the first point — that
            // leaves a straight seam where it rejoined, which the curve-smoothing couldn't round
            // off like every other corner). Either way this reads window.levels directly, so it's
            // naturally reactive to the same per-frame easing that drives every other layout, no
            // separate animation.
            property var linePoints: {
                var pts = [];
                if (!card.isLines)
                    return pts;
                var n = Math.max(1, window.barsCount);
                if (card.isLinesOnShape) {
                    var cx = barsArea.width / 2, cy = barsArea.height / 2;
                    var scale = card.ringRadius / 45.0;
                    for (var i = 0; i < n; i++) {
                        var op = window.outlinePoints[i] !== undefined ? window.outlinePoints[i] : { x: 50, y: 8 };
                        var dx = op.x - 50, dy = op.y - 50;
                        var len = Math.max(0.0001, Math.hypot(dx, dy));
                        var lvl = window.levels[i] !== undefined ? window.levels[i] : 0;
                        var pulseOut = lvl * card.ringRadius * 0.5;
                        pts.push(Qt.point(cx + dx * scale + (dx / len) * pulseOut, cy + dy * scale + (dy / len) * pulseOut));
                    }
                } else {
                    // Mirror folds the data in half and reads it back out, so position j's level
                    // comes from a "folded" data index — bass (index 0) ends up at both ends of the
                    // row, treble meets in the middle — instead of j's own level directly.
                    var mirrorOf = function (j) {
                        return j <= (n - 1) / 2 ? j : n - 1 - j;
                    };
                    for (var j = 0; j < n; j++) {
                        var dataIdx = window.lineMirror ? mirrorOf(j) : j;
                        var lv = window.levels[dataIdx] !== undefined ? window.levels[dataIdx] : 0;
                        // "along" is this bar's position down the row (0 at the start); "across" is
                        // its amplitude, 0 (quiet) at the row's far edge rising toward 0 (loud) at
                        // the near edge — exactly Linear's own layout, just not yet pinned to x/y.
                        var along = j * card.cellSize + card.shapeSize / 2;
                        var across = (1 - lv) * card.barMaxHeight + card.shapeSize / 2;
                        var totalAlong = (n - 1) * card.cellSize + card.shapeSize;
                        var x, y;
                        switch (window.lineDirection) {
                        case "Right to Left":
                            x = totalAlong - along;
                            y = across;
                            break;
                        case "Top to Bottom":
                            x = across;
                            y = along;
                            break;
                        case "Bottom to Top":
                            x = across;
                            y = totalAlong - along;
                            break;
                        default: // "Left to Right"
                            x = along;
                            y = across;
                        }
                        pts.push(Qt.point(x, y));
                    }
                }
                return pts;
            }
            // Theme mode's primary->secondary blend doesn't translate to a single flat stroke
            // color, so this picks the midpoint of that same blend; Custom and Gradient modes use
            // the colors they already have (Gradient's start color, for a single flat stroke).
            readonly property color lineColor: window.colorMode === "Custom" ? m3LineHelper.customColor : (window.colorMode === "Gradient" ? window.resolveThemeColor(window.gradientStart) : Qt.rgba((Theme.primary.r + Theme.secondary.r) / 2, (Theme.primary.g + Theme.secondary.g) / 2, (Theme.primary.b + Theme.secondary.b) / 2, 1))
            QtObject {
                id: m3LineHelper
                readonly property color customColor: window.resolveThemeColor(window.colorChoice)
            }

            // A Canvas rather than a Shape+ShapePath: linePoints changes every display frame (up
            // to the monitor's own refresh rate, same as every other layout's smoothed motion), and
            // a Shape re-tessellates its whole path from scratch on every change — round caps/joins
            // included. That pinned a full core continuously re-rasterising a 20-50 point stroke.
            // A Canvas just draws straight into its own backing image each time, the same cheap
            // approach the media player's own waveform already uses successfully at this frame
            // rate — and unlike the Shape, it needs no layer of its own: a `layer` exists to let an
            // item's rendered output be reused or composited with something else (a mask, an
            // effect), which nothing here does, so wrapping it in one would just mean a second
            // multisampled target resolved from scratch on every redraw for no benefit — the
            // Canvas's own `antialiasing: true` already smooths its strokes directly.
            Canvas {
                id: lineCanvas
                anchors.centerIn: parent
                width: barsArea.width
                height: barsArea.height
                visible: card.isLines && !window.cavaMissing
                renderTarget: Canvas.FramebufferObject
                antialiasing: true
                smooth: true

                property var pts: card.linePoints
                property bool closed: card.isLinesOnShape
                property color strokeColor: card.lineColor
                property real strokeW: Math.max(1, window.lineThickness)

                // Straight segments between the raw points made every beat look jagged. This
                // threads a quadratic curve through each point's midpoint with its neighbor instead
                // — the standard cheap trick for a smooth line through a point set (no extra points
                // computed, just curving toward each segment's midpoint rather than the point
                // itself) — closing all the way around for the Shape arrangement's loop instead of
                // stopping short, so the seam curves like every other corner instead of meeting flat.
                function smoothPath(ctx, p, isClosed) {
                    var n = p.length;
                    if (n < 2)
                        return;
                    if (n === 2) {
                        ctx.moveTo(p[0].x, p[0].y);
                        ctx.lineTo(p[1].x, p[1].y);
                        return;
                    }
                    var last = isClosed ? n : n - 1;
                    var start = isClosed ? midpoint(p[n - 1], p[0]) : p[0];
                    ctx.moveTo(start.x, start.y);
                    for (var i = isClosed ? 0 : 1; i < last; i++) {
                        var next = p[(i + 1) % n];
                        var mid = midpoint(p[i], next);
                        ctx.quadraticCurveTo(p[i].x, p[i].y, mid.x, mid.y);
                    }
                    if (!isClosed)
                        ctx.lineTo(p[n - 1].x, p[n - 1].y);
                    else
                        ctx.closePath();
                }
                function midpoint(a, b) {
                    return Qt.point((a.x + b.x) / 2, (a.y + b.y) / 2);
                }

                onPaint: {
                    var ctx = getContext("2d");
                    ctx.reset();
                    ctx.clearRect(0, 0, width, height);
                    if (pts.length < 2)
                        return;
                    ctx.beginPath();
                    ctx.lineWidth = strokeW;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    if (window.colorMode === "Gradient") {
                        // from one of its two colours to the other, the way the line reads
                        var g = card.isLineVertical ? ctx.createLinearGradient(0, 0, 0, height) : ctx.createLinearGradient(0, 0, width, closed ? height : 0);
                        g.addColorStop(0, window.resolveThemeColor(window.gradientStart));
                        g.addColorStop(1, window.resolveThemeColor(window.gradientEnd));
                        ctx.strokeStyle = g;
                    } else {
                        ctx.strokeStyle = strokeColor;
                    }
                    smoothPath(ctx, pts, closed);
                    ctx.stroke();
                }

                onPtsChanged: requestPaint()
                onClosedChanged: requestPaint()
                onStrokeColorChanged: requestPaint()
                readonly property string blend: window.colorMode + window.resolveThemeColor(window.gradientStart) + window.resolveThemeColor(window.gradientEnd)
                onBlendChanged: requestPaint()
                onStrokeWChanged: requestPaint()
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
            }

            // the plate, in the position shape: brushed metal in the theme's own greys
            Image {
                id: platePicture
                anchors.centerIn: parent
                width: barsArea.width
                height: width
                visible: card.isSand && !window.cavaMissing
                opacity: Vars.isTranslucent(true) ? Vars.widgetOpacity : 1
                sourceSize: Qt.size(width * 2, width * 2)
                function hex(c) { return "%23" + String(c).slice(-6); }
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='1 1 98 98'><defs><linearGradient id='m' x1='0' y1='0' x2='1' y2='1'>"
                    + [[0, Theme.surface_container_highest], [0.35, Theme.surface_container], [0.5, Theme.surface_container_highest], [0.7, Theme.surface_container_low], [1, Theme.surface_container_high]].map(([at, c]) => "<stop offset='" + at + "' stop-color='" + hex(c) + "'/>").join("")
                    + "</linearGradient></defs><path d='" + m3.getPath(window.positionShape) + "' fill='url(%23m)' stroke='" + hex(Theme.outline_variant) + "'/></svg>"
            }
            // what the dots are cut from: the bar shape, or every shape in one picture. Sand is always round
            Image {
                id: shapesPicture
                visible: false
                readonly property var names: card.isSand ? ["Circle"] : window.shapeMode === "All Shapes" ? m3.allShapeNames : [window.shapeName]
                readonly property int tiles: Math.ceil(Math.sqrt(names.length))
                // (as sharp as the biggest a dot gets, twice over)
                sourceSize: Qt.size(tiles * Math.ceil(dots.bead * 3), tiles * Math.ceil(dots.bead * 3))
                source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 " + tiles * 100 + " " + tiles * 100 + "'>"
                    + names.map((n, i) => "<path transform='translate(" + i % tiles * 100 + "," + Math.floor(i / tiles) * 100 + ")' d='" + m3.getPath(n) + "' fill='white'/>").join("") + "</svg>"
            }
            ShaderEffect {
                id: dots
                anchors.centerIn: parent
                width: barsArea.width
                height: width
                visible: card.isDots && !window.cavaMissing
                mesh: GridMesh { resolution: card.isSand ? Qt.size(160, 160) : Qt.size(72, 72) }
                vertexShader: Qt.resolvedUrl("../../theme/shaders/" + (card.isSand ? "dotsand" : "dotgrid") + ".vert.qsb")
                fragmentShader: Qt.resolvedUrl("../../theme/shaders/dots.frag.qsb")

                // ── what goes to the shaders (dots.glsl), by name ── Shape size sizes the dots, Spacing spreads them
                readonly property Item shapes: shapesPicture
                readonly property Item plate: platePicture
                readonly property real side: width
                // (a plain dot is a grain; any other shape is big enough to be seen as one)
                readonly property real bead: card.shapeSize / (card.isSand ? 12 : window.shapeMode === "Single" && window.shapeName === "Circle" ? 7 : 2.5)
                readonly property real cells: Math.round(card.isSand ? width / (bead * 0.7 + card.itemGap / 5) : Math.PI / 2 * width / 1.4 / (bead + card.itemGap / 2))
                readonly property real tiles: shapesPicture.tiles
                readonly property real kinds: shapesPicture.names.length
                readonly property real loose: card.isSand ? 1 : 0
                readonly property real flow: window.flow
                readonly property real bass: window.loudness(0, 0.2)
                readonly property real mid: window.loudness(0.2, 0.55)
                readonly property real treble: window.loudness(0.55, 1)
                readonly property real blend: window.blend
                readonly property real settle: window.settle
                readonly property vector4d figure: Qt.vector4d(...window.figures[window.figure], 0)
                readonly property vector4d lastFigure: Qt.vector4d(...window.figures[window.lastFigure], 0)
                readonly property var outline: { const r = M3.radii(window.positionShape, 64), most = Math.max(...r); return r.map(d => d / most) }
                readonly property matrix4x4 outlineA: Qt.matrix4x4(...outline.slice(0, 16))
                readonly property matrix4x4 outlineB: Qt.matrix4x4(...outline.slice(16, 32))
                readonly property matrix4x4 outlineC: Qt.matrix4x4(...outline.slice(32, 48))
                readonly property matrix4x4 outlineD: Qt.matrix4x4(...outline.slice(48, 64))
                readonly property color inner: window.colorMode === "Custom" ? window.resolveThemeColor(window.colorChoice) : window.colorMode === "Gradient" ? window.resolveThemeColor(window.gradientStart) : Theme.primary
                readonly property color outer: window.colorMode === "Custom" ? inner : window.colorMode === "Gradient" ? window.resolveThemeColor(window.gradientEnd) : Theme.secondary
                readonly property color hot: window.colorMode === "Gradient" ? outer : Theme.tertiary
            }
        }

        WidgetFrame { id: frame; panel: window; widget: "Music visualizer"; places: visualizerSettings; pinned: window.anchorEnabled; dodges: true }
    }
}
