pragma Singleton
import QtQuick
import "motion.js" as Motion
import "dial-e/variables.js" as Dial

// motion.js as QML curves, for what moves in a Behavior (Move.qml): a spring worked out into one
// easing curve, the way Dial-E does it. With Reduce motion nothing passes its target.
//   Behavior on width { Move { ease: Ease.resize } }
QtObject {
    readonly property bool calm: Shared.reduceMotion
    function of(name) {
        const s = Motion.springs[name]
        return Dial.springCurve({ stiffness: s.stiffness, dampingRatio: calm ? 1 : s.dampingRatio })
    }
    readonly property var resize: of("resize")
    readonly property var corners: of("corners")
    readonly property var control: of("control")
    readonly property var leave: ({ duration: Motion.durations.leaveTime.duration, bezier: Motion.curves.leave.bezier.concat([1, 1]) })
    readonly property int stagger: calm ? 0 : Motion.durations.stagger.duration
    readonly property int fade: Motion.durations.fade.duration

    // the speed that swings a resting `shake` spring out to `px` on its first swing
    function kick(px) { return Dial.kickFor(px, Motion.springs.shake) }
}
