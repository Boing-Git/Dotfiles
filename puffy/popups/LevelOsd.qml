import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import ".."
import QtQuick.Layouts
import Quickshell
import "../theme"
import "../core/primitives" as Primitives
// A level's OSD (VolumeOsd.qml and BrightnessOsd.qml are this, each on its own level): a change
// of `level` shows it as a slider in a panel out of the pill; a second change while it shows
// slims it to a bar (core/primitives/SlimBar.qml). Moving the slider or the wheel asks for a new
// level through `picked`.
Item {
    id: mainContainer

    // the level (0..1), the slider's symbol, and a new level asked for from here
    property real level: 0
    property string icon: ""
    signal picked(real value)
    // a change that isn't news (the first reading): nothing shows
    property bool quiet: false

    property bool isVertical: Vars.pillPosition === "Left" || Vars.pillPosition === "Right"
    width: osdBackground.width
    height: osdBackground.height

    property int trackHeight: 56   // M3E's large slider, as Droplet's OSD
    property int gap: 4
    property int handleWidth: 4

    property bool isVisible: false
    // a second change while it shows (a key held, or pressed again) slims it down to a thin bar
    // with only the level, as on iOS, so it stops covering what's under it; the pointer on it
    // brings the slider back
    property bool slim: false
    readonly property bool slimNow: slim && !hoverArea.containsMouse && !bg.pressed
    // the slim bar's thickness and the room either side of it: without that it, and its handle, lie on
    // the screen's edge
    readonly property int slimBar: 12
    readonly property int slimMargin: 16
    readonly property int slimAcross: slimBar + 2 * slimMargin
    property bool preventShow: false
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    property alias panel: osdBackground
    property alias panelMask: panelMask
    
    Item {
        id: panelMask
        anchors.centerIn: osdBackground
        width: isVisible ? (osdBackground.width + 40) : 0
        height: isVisible ? (osdBackground.height + 40) : 0
    }
    
    property real smoothLevel: level

    onPreventShowChanged: {
        if (preventShow) {
            isVisible = false;
            hideTimer.stop();
        }
    }

    Behavior on smoothLevel {
        enabled: !mainContainer.gameMode
        NumberAnimation {
            duration: Vars.animationDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Vars.customStandard
        }
    }

    onLevelChanged: if (!quiet) triggerShow()

    function triggerShow() {
        if (!preventShow) {
            if (!bg.pressed) Sounds.tick();   // (the slider ticks for itself)
            mainContainer.slim = mainContainer.isVisible && !hoverArea.containsMouse && !bg.pressed;
            mainContainer.isVisible = true;
            if (!hoverArea.containsMouse && !bg.pressed) {
                hideTimer.restart();
            }
        }
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: {
            if (!hoverArea.containsMouse && !bg.pressed) {
                mainContainer.isVisible = false;
            }
        }
    }

    MouseArea {
        id: hoverArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton

        onContainsMouseChanged: {
            if (containsMouse && isVisible) {
                mainContainer.slim = false;
                hideTimer.stop();
            } else if (!containsMouse && isVisible && !bg.pressed) {
                hideTimer.restart();
            }
        }

        onWheel: wheel => {
            // put away, it still lies over the middle of the launcher: the wheel is the launcher's
            wheel.accepted = mainContainer.isVisible;
            if (mainContainer.isVisible)
                mainContainer.picked(Math.max(0.0, Math.min(1.0, mainContainer.level + (wheel.angleDelta.y > 0 ? 0.02 : -0.02))));
        }
    }

    Primitives.SquircleMask {
        id: osdBackground
        docked: true
        anchors.centerIn: parent
        width: mainContainer.isVertical ? (mainContainer.slimNow ? mainContainer.slimAcross : 80) : (mainContainer.isVisible ? (mainContainer.slimNow ? 260 : 352) : 132)
        height: mainContainer.isVertical ? (mainContainer.isVisible ? (mainContainer.slimNow ? 260 : 352) : 132) : (mainContainer.slimNow ? mainContainer.slimAcross : 80)
        property real targetRad: mainContainer.slimNow ? 6 : 20
        topLeftRadius: Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        topRightRadius: Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomLeftRadius: Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomRightRadius: Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        // the panel while it's full; the slim bar has none, as Droplet's
        color: mainContainer.slimNow ? "transparent" : Vars.tColor(Theme.surface, Vars.panelOpacity)
        Behavior on color { enabled: !mainContainer.gameMode; ColorAnimation { duration: 150 } }
        
        layer.enabled: false
        layer.samples: Vars.layerSamples

        opacity: mainContainer.isVisible ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on width {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialSlow
            }
        }
        Behavior on height {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialSlow
            }
        }
        Behavior on opacity {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customStandard
            }
        }
    }

    Primitives.Slider {
        id: bg
        anchors.centerIn: parent

        orientation: mainContainer.isVertical ? Qt.Vertical : Qt.Horizontal
        width: mainContainer.isVertical ? 48 : (mainContainer.isVisible ? 320 : 100)
        height: mainContainer.isVertical ? (mainContainer.isVisible ? 320 : 100) : 48
        padding: 0

        trackHeight: mainContainer.trackHeight
        gap: mainContainer.gap
        handleWidth: mainContainer.handleWidth
        icon: mainContainer.icon

        opacity: mainContainer.isVisible && !mainContainer.slimNow ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on width {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialSlow
            }
        }
        Behavior on height {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialSlow
            }
        }
        Behavior on opacity {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customStandard
            }
        }

        value: mainContainer.level
        onMoved: mainContainer.picked(value)
    }

    // the slim bar, as Droplet's (core/primitives/SlimBar.qml)
    Primitives.SlimBar {
        anchors.centerIn: osdBackground
        width: mainContainer.isVertical ? mainContainer.slimBar : 260
        height: mainContainer.isVertical ? 260 : mainContainer.slimBar
        value: mainContainer.smoothLevel
        opacity: mainContainer.isVisible && mainContainer.slimNow ? 1.0 : 0.0
        visible: opacity > 0
        Behavior on opacity {
            enabled: !mainContainer.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customStandard
            }
        }
    }
}
