import QtQuick
import Quickshell
import Quickshell.Wayland
import QtCore
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../timekeeper.js" as Sums

PanelWindow {
    id: window
    color: "transparent"
    property bool clockEnabled: Vars.desktopClockEnabled !== undefined ? Vars.desktopClockEnabled : true
    property bool anchorEnabled: Vars.desktopClockAnchorEnabled !== undefined ? Vars.desktopClockAnchorEnabled : false
    property string anchorPoint: Vars.desktopClockAnchorPoint !== undefined ? Vars.desktopClockAnchorPoint : "Center"
    property int anchorCurve: Vars.desktopClockAnchorCurve !== undefined ? Vars.desktopClockAnchorCurve : 0
    property string maskShape: Vars.wallpaperMaskShape !== undefined ? Vars.wallpaperMaskShape : "9SidedCookie"
    property real maskScale: Vars.wallpaperMaskScale !== undefined ? Vars.wallpaperMaskScale : 1.05
    property int maskOffsetX: Vars.wallpaperMaskOffsetX !== undefined ? Vars.wallpaperMaskOffsetX : 0
    property int maskOffsetY: Vars.wallpaperMaskOffsetY !== undefined ? Vars.wallpaperMaskOffsetY : 0
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    // Hidden AND torn down in game mode, not just hidden — a hidden PanelWindow still runs
    // everything inside it (AnalogClock's own per-second Timer keeps ticking), so the Loader below
    // destroys the clock outright instead of merely covering it up.
    // (a timer or an alarm that goes off brings it back, over everything)
    readonly property bool ringing: Timekeeper.ringing !== ""
    property bool active: window.ringing || window.front || window.clockEnabled && !window.gameMode

    // the dialog beside it: a click on the clock, or something ringing
    property bool open: false
    property string page: "timer"
    readonly property bool dialogShown: window.active && (window.open && !DesktopEdit.raised || window.ringing)
    // opened by a click or its shortcut (`qs ipc call widgets clock`): over everything and with the keys, till a click
    // elsewhere, Escape or the same again. While something rings that stops it
    readonly property bool keyed: open && dialogShown
    property bool front: false        // it came up over the windows: it stays there till it is out of sight
    function toggle() {
        if (ringing) { Timekeeper.hush(); return }
        if (open) { close(); return }
        if (DesktopEdit.raised) return
        front = open = true
        Sounds.play("open")
    }
    function close() { open = false; if (!dialogBox.up) front = false; Sounds.play("close") }
    onRingingChanged: if (ringing) front = true
    readonly property string rings: Timekeeper.ringing
    onRingsChanged: if (ringing) page = Timekeeper.ringing === "timer" || Timekeeper.ringing === "alarm" ? Timekeeper.ringing : "stopwatch"

    visible: window.active

    WlrLayershell.namespace: "quickshell-widgets-clock"
    WlrLayershell.layer: window.ringing || window.front || DesktopEdit.raised ? WlrLayer.Overlay : WlrLayer.Bottom
    // (one that came up ringing has the keys only once it is clicked)
    WlrLayershell.keyboardFocus: window.keyed ? WlrKeyboardFocus.Exclusive : window.dialogShown ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    mask: Region {
        item: window.keyed ? elsewhere : clockContainer
        // (in numbers: an item is measured as it opens, still small, and never again)
        Region { x: dialogBox.x; y: dialogBox.y; width: window.dialogShown ? dialogBox.width : 0; height: dialogBox.height }
    }
    MouseArea { id: elsewhere; anchors.fill: parent; enabled: window.keyed; acceptedButtons: Qt.AllButtons; onPressed: window.close() }

    Settings {
        id: clockSettings
        category: "DesktopClock_" + (window.screen ? window.screen.name : "")
        property int posX: 100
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
            if (pt === "TopCenter" || pt === "Center" || pt === "BottomCenter") widgetX -= frame.size * clockContainer.width / 2;
            else if (pt === "TopRight" || pt === "MiddleRight" || pt === "BottomRight") widgetX -= frame.size * clockContainer.width;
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
            if (pt === "MiddleLeft" || pt === "Center" || pt === "MiddleRight") widgetY -= frame.size * clockContainer.height / 2;
            else if (pt === "BottomLeft" || pt === "BottomCenter" || pt === "BottomRight") widgetY -= frame.size * clockContainer.height;
            return widgetY;
        }
        return frame.homeY;
    }

    Item {
        id: clockContainer
        // AnalogClock is a fixed 300x300, so this doesn't need to read it back from the Loader
        // (whose .item is null while inactive, i.e. in game mode)
        width: 300
        height: 300
        x: computedX
        y: computedY

        Behavior on x { enabled: window.anchorEnabled; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        Behavior on y { enabled: window.anchorEnabled; NumberAnimation { duration: 500; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        Loader {
            anchors.centerIn: parent
            active: window.active
            scale: tap.pressed ? 0.96 : 1
            Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
            sourceComponent: AnalogClock { place: Qt.point(clockContainer.x, clockContainer.y) }
        }

        // something runs: what, and how long still (the stopwatch: so far; the alarm: when)
        Primitives.Squircle {
            id: runs
            readonly property string what: Timekeeper.timing ? "timer" : Timekeeper.watching ? "stopwatch" : Timekeeper.alarmOn ? "alarm" : ""
            // (what it said stays while it fades)
            property string said: "timer"
            onWhatChanged: if (what !== "") said = what
            Component.onCompleted: if (what !== "") said = what
            opacity: what !== "" && !window.dialogShown ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 }
            width: told.width + 24
            height: 36
            radius: 18
            color: Theme.tertiary_container
            Row {
                id: told
                anchors.centerIn: parent
                spacing: 6
                SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: ({ "timer": "hourglass_top", "stopwatch": "timer", "alarm": "alarm" })[runs.said]; size: 20; filled: true; color: Theme.on_tertiary_container }
                Primitives.QsText {
                    anchors.verticalCenter: parent.verticalCenter
                    font.pixelSize: 16
                    font.features: ({ "tnum": 1 })
                    setWeight: 700
                    color: Theme.on_tertiary_container
                    text: runs.said === "alarm" ? Qt.formatTime(new Date(2000, 0, 1, 0, Timekeeper.alarm), Shared.lockTime === "24" ? "HH:mm" : "h:mm AP")
                        : runs.said === "timer" ? Sums.clock(Timekeeper.timerLeft, true) : Sums.clock(Timekeeper.watch.worked, false)
                }
            }
        }

        TapHandler { id: tap; onTapped: window.toggle() }
        HoverHandler { cursorShape: Qt.PointingHandCursor }

        WidgetFrame { id: frame; panel: window; widget: "Clock"; places: clockSettings; pinned: window.anchorEnabled; inset: 32 }
    }

    // beside the clock, on the side with room, level with it. Made only while it's shown
    Primitives.Unfold {
        id: dialogBox
        open: window.dialogShown
        onUpChanged: if (!up) window.front = false
        from: Qt.point(after ? 0 : width, height / 2)
        readonly property bool after: clockContainer.x + clockContainer.width * frame.size + gap + 248 + gap <= window.width
        readonly property int gap: 12
        width: dialog.item ? dialog.item.implicitWidth : 0
        height: dialog.item ? dialog.item.implicitHeight : 0
        x: after ? clockContainer.x + clockContainer.width * frame.size + gap : Math.max(gap, clockContainer.x - gap - width)
        y: Math.max(gap, Math.min(window.height - height - gap, clockContainer.y + (clockContainer.height * frame.size - height) / 2))

        Loader {
            id: dialog
            anchors.fill: parent
            focus: true
            active: window.dialogShown || dialogBox.up
            sourceComponent: ClockDialog { page: window.page; onPicked: page => window.page = page; onClosed: window.close() }
            // (after it is made, so what it holds comes in after it)
            onLoaded: item.open = Qt.binding(() => window.dialogShown)
        }
    }
}
