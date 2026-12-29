import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtCore
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../../core/primitives/m3shapes.js" as M3
import "../../mascot"

// The CPU, RAM and GPU load as a card each (GaugeArc), positioned the same way as DesktopClock/DesktopCalender:
// either dragged freely or snapped to a peak of the wallpaper-mask silhouette.
PanelWindow {
    id: window
    color: "transparent"

    property bool vitalsEnabled: Vars.desktopSystemVitalsEnabled !== undefined ? Vars.desktopSystemVitalsEnabled : false
    property bool anchorEnabled: Vars.desktopSystemVitalsAnchorEnabled !== undefined ? Vars.desktopSystemVitalsAnchorEnabled : false
    property string anchorPoint: Vars.desktopSystemVitalsAnchorPoint !== undefined ? Vars.desktopSystemVitalsAnchorPoint : "Center"
    property int anchorCurve: Vars.desktopSystemVitalsAnchorCurve !== undefined ? Vars.desktopSystemVitalsAnchorCurve : 0
    property string maskShape: Vars.wallpaperMaskShape !== undefined ? Vars.wallpaperMaskShape : "9SidedCookie"
    property real maskScale: Vars.wallpaperMaskScale !== undefined ? Vars.wallpaperMaskScale : 1.05
    property int maskOffsetX: Vars.wallpaperMaskOffsetX !== undefined ? Vars.wallpaperMaskOffsetX : 0
    property int maskOffsetY: Vars.wallpaperMaskOffsetY !== undefined ? Vars.wallpaperMaskOffsetY : 0
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    // Hidden AND stopped polling in game mode — spawning top/free/nvidia-smi every 2s to show
    // system load is exactly the overhead a game-focused mode should be cutting, not keeping
    property bool active: window.vitalsEnabled && !window.gameMode

    visible: window.active

    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.layer: DesktopEdit.raised ? WlrLayer.Overlay : WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        item: vitalsContainer
    }

    Settings {
        id: vitalsSettings
        category: "DesktopSystemVitals_" + (window.screen ? window.screen.name : "")
        property int posX: 1100
        property int posY: 100
        property real size: 1
    }

    // what its glass sees through itself: the wallpaper
    property alias glassScene: scene
    GlassScene { id: scene; widget: true }
    EditShrink { panel: window }

    M3Shapes { id: m3 }
    property var peaks: m3.getShapePeaks(window.maskShape)

    property int computedX: {
        if (window.anchorEnabled && window.anchorCurve >= 0 && window.anchorCurve < peaks.length) {
            var peak = peaks[window.anchorCurve];
            var maskSize = Math.min(window.width, window.height) * window.maskScale;
            var centerX = window.width / 2 + window.maskOffsetX;
            var targetX = centerX - maskSize / 2 + (peak.x / 100.0) * maskSize;

            var widgetX = targetX;
            var pt = window.anchorPoint;
            if (pt === "TopCenter" || pt === "Center" || pt === "BottomCenter") widgetX -= frame.size * vitalsContainer.width / 2;
            else if (pt === "TopRight" || pt === "MiddleRight" || pt === "BottomRight") widgetX -= frame.size * vitalsContainer.width;
            return widgetX;
        }
        return Math.min(vitalsSettings.posX, frame.maxX);
    }

    property int computedY: {
        if (window.anchorEnabled && window.anchorCurve >= 0 && window.anchorCurve < peaks.length) {
            var peak = peaks[window.anchorCurve];
            var maskSize = Math.min(window.width, window.height) * window.maskScale;
            var centerY = window.height / 2 + window.maskOffsetY;
            var targetY = centerY - maskSize / 2 + (peak.y / 100.0) * maskSize;

            var widgetY = targetY;
            var pt = window.anchorPoint;
            if (pt === "MiddleLeft" || pt === "Center" || pt === "MiddleRight") widgetY -= frame.size * vitalsContainer.height / 2;
            else if (pt === "BottomLeft" || pt === "BottomCenter" || pt === "BottomRight") widgetY -= frame.size * vitalsContainer.height;
            return widgetY;
        }
        return Math.min(vitalsSettings.posY, frame.maxY);
    }

    // ---- Data: reuses the exact commands TaskManagerPage.qml polls for its CPU/RAM/GPU readouts ----
    property real cpuPercent: 0
    // the outlines a badge swells through, measured once: distances from the centre, closed
    readonly property var stages: ["Circle", "12SidedCookie", "Burst"].map(n => { const r = M3.radii(n, 144); return r.concat(r[0]) })
    property real ramPercent: 0
    // -1 means "no GPU data" (e.g. no nvidia-smi) rather than "0% used" — hides that gauge instead of
    // showing a misleading full-red one.
    property real gpuPercent: -1
    property string cpuDetail: ""
    property string ramDetail: ""
    property string gpuDetail: ""
    property real diskPercent: -1
    property string diskDetail: ""

    Process {
        id: cpuProc
        // the load, then the processor's own temperature sensor (thousandths of a degree; nothing without one)
        command: ["sh", "-c", "top -bn1 | grep 'Cpu(s)' | awk '{print $2 + $4}'; n=$(grep -lE '^(k10temp|zenpower|coretemp)$' /sys/class/hwmon/hwmon*/name | head -n1); [ -n \"$n\" ] && cat \"${n%name}temp1_input\""]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const [v, temp] = this.text.trim().split("\n").map(parseFloat);
                if (!isNaN(v)) window.cpuPercent = Math.max(0, Math.min(100, v));
                window.cpuDetail = temp > 0 ? Math.round(temp / 1000) + " °C" : "";
            }
        }
    }

    Process {
        id: ramProc
        command: ["free", "-m"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split('\n');
                if (lines.length > 1) {
                    var parts = lines[1].split(/\s+/);
                    if (parts.length >= 3) {
                        var total = parseFloat(parts[1]);
                        var used = parseFloat(parts[2]);
                        if (total > 0) {
                            window.ramPercent = Math.max(0, Math.min(100, (used / total) * 100));
                            window.ramDetail = (used / 1024).toFixed(1) + " / " + (total / 1024).toFixed(1) + " GB";
                        }
                    }
                }
            }
        }
    }

    Process {
        id: gpuProc
        command: ["nvidia-smi", "--query-gpu=utilization.gpu,temperature.gpu", "--format=csv,noheader,nounits"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                const [v, temp] = this.text.split("\n")[0].split(",").map(parseFloat);
                if (!isNaN(v)) window.gpuPercent = Math.max(0, Math.min(100, v));
                window.gpuDetail = temp > 0 ? Math.round(temp) + " °C" : "";
            }
        }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", "--output=used,size", Quickshell.env("HOME")]
        stdout: StdioCollector {
            onStreamFinished: {
                const [used, size] = this.text.trim().split("\n").pop().trim().split(/\s+/).map(parseFloat);
                if (!(size > 0)) return;
                window.diskPercent = used / size * 100;
                window.diskDetail = Math.round(used / 1e9) + " / " + Math.round(size / 1e9) + " GB";
            }
        }
    }
    Timer { interval: 60000; running: window.active && Vars.desktopSystemVitalsShowDisk; repeat: true; triggeredOnStart: true; onTriggered: diskProc.running = true }

    Timer {
        interval: 2000
        running: window.active
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            cpuProc.running = true;
            ramProc.running = true;
            gpuProc.running = true;
        }
    }

    Item {
        id: vitalsContainer
        width: card.width
        height: card.height
        x: computedX
        y: computedY

        Behavior on x { enabled: window.anchorEnabled && !window.gameMode; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        Behavior on y { enabled: window.anchorEnabled && !window.gameMode; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        Item {
            id: card
            property bool backgroundEnabled: Vars.desktopSystemVitalsBackgroundEnabled !== undefined ? Vars.desktopSystemVitalsBackgroundEnabled : true
            width: gaugeRow.implicitWidth
            height: gaugeRow.implicitHeight

            RowLayout {
                id: gaugeRow
                spacing: 8

                GaugeArc { label: "CPU"; icon: "memory"; percent: window.cpuPercent; detail: window.cpuDetail }
                GaugeArc { label: "RAM"; icon: "memory_alt"; percent: window.ramPercent; detail: window.ramDetail; fill: Theme.secondary; ink: Theme.on_secondary }
                GaugeArc { label: "GPU"; icon: "developer_board"; percent: window.gpuPercent; detail: window.gpuDetail; fill: Theme.tertiary; ink: Theme.on_tertiary; visible: window.gpuPercent >= 0 }
                GaugeArc { label: "Disk"; icon: "hard_drive"; percent: window.diskPercent; detail: window.diskDetail; fill: Theme.primary; ink: Theme.on_primary; visible: Vars.desktopSystemVitalsShowDisk && window.diskPercent >= 0 }
            }
        }

        WidgetFrame { id: frame; panel: window; widget: "System vitals"; places: vitalsSettings; pinned: window.anchorEnabled }
    }

    // One reading as a card: a badge, the number as big as the card, its detail and a wavy bar. The badge is a
    // pufferfish: a calm circle when idle, it swells and grows spikes as the load climbs (M3's Circle,
    // 12-sided cookie and Burst, which line up bump for bump). A colour family per reading; from 90% it is error.
    component GaugeArc: Item {
        id: gauge
        property string label: ""
        property string icon: ""
        property string detail: ""
        property real percent: 0
        property color fill: Theme.primary
        property color ink: Theme.on_primary

        readonly property bool critical: percent >= 90
        readonly property color accent: critical ? Theme.error : fill
        implicitWidth: 172
        implicitHeight: 172

        SpringValue { id: load; to: gauge.percent / 100; stiffness: 200; dampingRatio: 0.6; epsilon: 0.002 }

        Primitives.SquircleMask {
            glass: true
            anchors.fill: parent
            visible: card.backgroundEnabled
            antialiasing: true
            // Same surface as every desktop widget (clock, media player, visualizer)
            color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true)
            radius: Vars.corner(28)
        }

        Shape {
            id: badge
            x: 12
            y: 12
            width: 48
            height: 48
            preferredRendererType: Shape.CurveRenderer
            readonly property var points: {
                const t = Math.max(0, Math.min(1, load.value)) * 2, k = Math.min(1, Math.floor(t));
                const from = window.stages[k], to = window.stages[k + 1];
                const size = (0.8 + 0.1 * t) * width / 88;   // (the shapes reach 44 of their 50)
                return from.map((r, i) => {
                    const a = i / (from.length - 1) * 2 * Math.PI, d = (r + (to[i] - r) * (t - k)) * size;
                    return Qt.point(width / 2 + Math.sin(a) * d, height / 2 - Math.cos(a) * d);
                });
            }
            ShapePath {
                strokeColor: "transparent"
                fillColor: gauge.accent
                PathPolyline { path: badge.points }
            }
        }
        SymbolIcon {
            anchors.centerIn: badge
            text: gauge.icon
            size: 22
            filled: true
            color: gauge.critical ? Theme.on_error : gauge.ink
        }
        QsText {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: badge.verticalCenter
            text: gauge.label
            font.pixelSize: 14          // M3 label large, emphasized
            setWeight: 700
            color: Theme.on_surface
        }

        QsText {
            id: number
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 10
            text: Math.round(gauge.percent)
            font.pixelSize: 76
            font.weight: 1000
            font.variableAxes: ({ "wdth": 60, "ROND": 100 })   // tall and narrow, so 100 fits too
            color: gauge.accent
        }
        QsText {
            anchors.left: number.right
            anchors.leftMargin: 4
            anchors.baseline: number.baseline
            text: "%"
            font.pixelSize: 24
            setWeight: 700
            color: gauge.accent
        }
        QsText {
            x: 16
            anchors.bottom: bar.top
            anchors.bottomMargin: 2
            text: gauge.detail
            font.pixelSize: 12          // M3 label medium
            setWeight: 600
            color: Theme.on_surface
        }

        // M3's wavy progress: 4 px round strokes, 3 px of wave, a gap, the rest straight, a stop dot
        Shape {
            id: bar
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 16; bottomMargin: 10 }
            height: 12
            preferredRendererType: Shape.CurveRenderer
            readonly property real done: 2 + (width - 4) * Math.max(0, Math.min(1, load.value))
            ShapePath {
                strokeColor: Theme.secondary_container
                strokeWidth: 4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                PathPolyline { path: bar.done + 8 < bar.width - 2 ? [Qt.point(bar.done + 8, 6), Qt.point(bar.width - 2, 6)] : [] }
            }
            ShapePath {
                strokeColor: gauge.accent
                strokeWidth: 4
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathPolyline { path: Array.from({ length: Math.ceil(bar.done / 2) + 1 }, (_, i) => { const x = Math.max(2, Math.min(bar.done, i * 2)); return Qt.point(x, 6 + 3 * Math.sin((x - 2) / 20 * 2 * Math.PI)) }) }
            }
            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 4
                height: 4
                radius: 2
                color: gauge.accent
            }
        }
    }
}
