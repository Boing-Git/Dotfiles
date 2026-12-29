import QtQuick

// A move along one of Ease's curves: Behavior on x { Move { ease: Ease.resize } }
NumberAnimation {
    required property var ease
    duration: ease.duration
    easing.type: Easing.BezierSpline
    easing.bezierCurve: ease.bezier
}
