import QtQuick
import QtQuick.Shapes
import ".."
import "../primitive"
import "../variables.js" as Vars
import "slice.js" as Slice

// The volume and brightness as two M3E sliders bent round the outside of the control
// center's outer ring (Design → Levels: Rim, after Sensu: One-Hand Controls by Piyush M.,
// whose levels sit on the pie's rim). They share the arc: the volume on its first half, the
// brightness on the second, each filling from the middle of the dial out to the screen's
// edge. The control center hands it the pointer: pressAt / dragTo / release, scrollBy; a
// press jumps the slider to where it is, as an M3E slider does. Given one level (the volume
// and brightness pop-ups) it is one slider over the whole arc.
Item {
    id: root

    // set by the control center
    required property var dial

    // the two levels (AudioLevel, BrightnessLevel): value 0..1, muted, locked, available, icon, set(v)
    required property var levels

    // the slider the mouse is on (-1: neither), from the control center
    property int hot: -1

    // the slider being held (-1: none)
    property int held: -1

    // the sizes (rim*): the control center's settings, or a pop-up's own copy of them
    property var cfg: dial.settings
    readonly property bool single: levels.length === 1
    // the middle of the track (the control center moves it in on a dial of one control)
    property real r: cfg.rimRadius

    // a colour at M3's disabled opacity
    function fade(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // px along the middle of the track, in degrees
    function px(p) { return p / r * 180 / Math.PI }

    // each slider's 0% end (by the middle of the dial) and its 100% end (by the screen's edge)
    function zeroDeg(i) { return single ? dial.startDeg + dial.sweepDeg - px(cfg.rimEndPad) : dial.midDeg + (i === 0 ? -1 : 1) * px(cfg.rimSplit / 2) }
    function fullDeg(i) { return i === 0 ? dial.startDeg + px(cfg.rimEndPad) : dial.startDeg + dial.sweepDeg - px(cfg.rimEndPad) }

    // an angle (0° right, 90° down) on the dial's own turn, which slider it's on, and the
    // value there
    function onTurn(a) { return dial.startDeg + ((a - dial.startDeg) % 360 + 360) % 360 }
    function sliderAt(a) { return single || onTurn(a) < dial.midDeg ? 0 : 1 }
    function valueAt(i, a) {
        const z = zeroDeg(i), f = fullDeg(i)
        return Math.max(0, Math.min(1, (onTurn(a) - z) / (f - z)))
    }
    function angleOf(x, y) { return Math.atan2(y, x) * 180 / Math.PI }

    // ── what they show ── the levels, except while the user moves one (and a moment after,
    // while the level's own reports echo the writes back, late and sometimes out of order)
    property real v0: 0
    property real v1: 0
    readonly property bool userActive: held >= 0 || userHold.running
    Binding { target: root; property: "v0"; value: root.levels[0].value; when: !root.userActive; restoreMode: Binding.RestoreNone }
    Binding { target: root; property: "v1"; value: root.levels[root.levels.length - 1].value; when: !root.userActive; restoreMode: Binding.RestoreNone }
    function value(i) { return i === 0 ? v0 : v1 }
    Timer { id: userHold; interval: 350 }

    // the number shows instead of the icon for a moment after each change (on the one changed)
    Timer { id: numberHold; interval: root.cfg.knobNumberHold }
    property int changed: -1

    function set(i, v) {
        v = Math.max(0, Math.min(1, v))
        if (Math.round(v / cfg.rimNotch) !== Math.round(value(i) / cfg.rimNotch)) Sounds.tick(Prefs.tickGain)
        if (i === 0) v0 = v; else v1 = v
        userHold.restart()
        changed = i
        numberHold.restart()
        if (Math.round(v * 100) !== Math.round(levels[i].value * 100)) levels[i].set(v)
    }

    // the pointer, in the dial's coordinates from its centre
    function pressAt(x, y) {
        const a = angleOf(x, y)
        held = sliderAt(a)
        set(held, valueAt(held, a))
    }
    function dragTo(x, y) { if (held >= 0) set(held, valueAt(held, angleOf(x, y))) }
    function release() { if (held >= 0) { held = -1; userHold.restart() } }

    // one wheel notch on the slider under the mouse: up (-1) or down (1)
    function scrollBy(dir) {
        const i = hot >= 0 ? hot : 0
        set(i, value(i) - dir * cfg.rimNotch)
    }

    Repeater {
        model: root.levels.length

        Item {
            id: slider
            required property int index
            width: root.width
            height: root.height

            readonly property var level: root.levels[index]
            readonly property real value: index === 0 ? root.v0 : root.v1
            readonly property real zero: root.zeroDeg(index)
            readonly property real full: root.fullDeg(index)
            readonly property real dir: full > zero ? 1 : -1

            // the handle's angle: glides to a level that changed elsewhere, follows the hand at once
            readonly property real target: zero + value * (full - zero)
            property real at: target
            Behavior on at {
                enabled: root.held !== slider.index
                NumberAnimation { duration: Prefs.fastSpatial.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Prefs.fastSpatial.bezier }
            }

            // M3E's disabled look while muted, locked or with nothing to control
            readonly property bool lit: level.available && !level.muted && !level.locked
            readonly property color strong: lit ? Roles.primary : root.fade(Roles.on_surface, 0.38)
            readonly property color weak: lit ? Roles.secondary_container : root.fade(Roles.on_surface, 0.12)

            readonly property bool isHeld: root.held === index
            readonly property real handleWidth: isHeld ? root.cfg.rimHandleHeldWidth : root.cfg.rimHandleWidth

            // the track stops this far (degrees) either side of the handle
            readonly property real cut: root.px(root.cfg.rimHandleGap + handleWidth / 2)
            readonly property real activeEnd: at - dir * cut
            readonly property real inactiveStart: at + dir * cut

            // a stretch of track from angle a to b, `ra` round at a and `rb` at b ("" when empty)
            function arc(a, b, ra, rb) {
                if ((b - a) * dir <= 0) return ""
                const lo = Math.min(a, b), hi = Math.max(a, b)
                return Slice.path(root.dial.centerX, root.dial.centerY, root.r - root.cfg.rimTrack / 2, root.r + root.cfg.rimTrack / 2,
                    (lo + hi) / 2, hi - lo, 0, a < b ? ra : rb, a < b ? rb : ra)
            }
            function pointAt(a, rr) {
                const t = a * Math.PI / 180
                return Qt.point(root.dial.centerX + rr * Math.cos(t), root.dial.centerY + rr * Math.sin(t))
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: slider.strong
                    PathSvg { path: slider.arc(slider.zero, slider.activeEnd, root.cfg.rimCorner, root.cfg.rimInnerCorner) }
                }
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: slider.weak
                    PathSvg { path: slider.arc(slider.inactiveStart, slider.full, root.cfg.rimInnerCorner, root.cfg.rimCorner) }
                }
            }

            // the stop dot at the 100% end, on the inactive track (gone once the handle reaches it)
            Rectangle {
                readonly property real a: slider.full - slider.dir * root.px(root.cfg.rimStopInset + width / 2)
                readonly property point p: slider.pointAt(a, root.r)
                width: root.cfg.rimStopSize
                height: width
                radius: width / 2
                x: p.x - width / 2
                y: p.y - height / 2
                color: slider.strong
                visible: (a - slider.inactiveStart) * slider.dir > 0
            }

            // the handle: a bar across the track
            Rectangle {
                readonly property point p: slider.pointAt(slider.at, root.r)
                width: slider.handleWidth
                height: root.cfg.rimHandleLength
                radius: width / 2
                x: p.x - width / 2
                y: p.y - height / 2
                rotation: slider.at - 90
                antialiasing: true
                color: slider.strong
                Behavior on width { NumberAnimation { duration: Vars.expressiveFastEffects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.expressiveFastEffects.bezier } }
            }

            // the icon inside the track's start (on the active track once it reaches past it),
            // or the number while the mouse is on the slider and a moment after a change
            Item {
                id: inset
                readonly property real a: slider.zero + slider.dir * root.px(root.cfg.rimIconInset + root.cfg.rimIconSize / 2)
                readonly property point p: slider.pointAt(a, root.r)
                readonly property bool onActive: (slider.activeEnd - (slider.zero + slider.dir * root.px(root.cfg.rimIconInset + root.cfg.rimIconSize))) * slider.dir >= 0
                readonly property color ink: !slider.lit ? root.fade(Roles.on_surface, 0.38) : onActive ? Roles.on_primary : Roles.on_secondary_container
                readonly property bool showNumber: root.hot === slider.index || slider.isHeld || (numberHold.running && root.changed === slider.index)
                x: p.x
                y: p.y

                SymbolIcon {
                    anchors.centerIn: parent
                    text: slider.level.icon
                    size: root.cfg.rimIconSize
                    filled: true
                    color: inset.ink
                    opacity: inset.showNumber ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: Vars.expressiveFastEffects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.expressiveFastEffects.bezier } }
                }
                SmoothText {
                    anchors.centerIn: parent
                    text: slider.level.muted ? "–" : Math.round(slider.value * 100)
                    font.pixelSize: root.cfg.rimNumberSize
                    font.weight: 800
                    color: inset.ink
                    opacity: inset.showNumber ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Vars.expressiveFastEffects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.expressiveFastEffects.bezier } }
                }
            }
        }
    }
}
