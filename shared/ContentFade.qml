import QtQuick

// The opacity of what a container holds, in every shell: it comes in once its container is there at its full size,
// and is gone before the container goes (the ux-expert skill's law 13). `ContentFade on opacity {}`, between 0 and 1;
// `after` waits those ms first, where nothing tells when the container got there.
Behavior {
    id: fade
    property real after: 0
    SequentialAnimation {
        PauseAnimation { duration: fade.targetValue > 0 ? fade.after : 0 }
        NumberAnimation { duration: fade.targetValue > 0 ? 150 : 80; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
    }
}
