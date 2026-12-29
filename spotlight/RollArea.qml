import QtQuick

// The mouse on a reel: the wheel turns it a notch at a time, a drag rolls it by hand (a flick goes a little
// further), a click is a click.
MouseArea {
    id: area
    required property Reel reel
    signal turned(int d)
    signal landed(int index)
    signal tapped()
    property bool dragging: false

    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    hoverEnabled: true
    preventStealing: true

    property real _y: 0
    property real _last: 0
    property real _at: 0
    property real _speed: 0
    onPressed: mouse => { _y = _last = mouse.y; _at = Date.now(); _speed = 0; dragging = false }
    onPositionChanged: mouse => {
        if (!pressed) return
        if (!dragging && Math.abs(mouse.y - _y) > 8) { dragging = true; _y = mouse.y; reel.hold() }
        if (!dragging) return
        const now = Date.now(), dt = Math.max(1, now - _at)
        _speed = _speed * 0.6 + (mouse.y - _last) / dt * 1000 * 0.4
        _last = mouse.y
        _at = now
        reel.drag(mouse.y - _y)
    }
    onReleased: {
        if (!dragging) return
        dragging = false
        landed(reel.letGo(Date.now() - _at > 80 ? 0 : _speed))
    }
    onCanceled: if (dragging) { dragging = false; landed(reel.letGo(0)) }
    // (a press that became a drag is no click)
    property bool _was: false
    onDraggingChanged: if (dragging) _was = true
    onClicked: { if (_was) { _was = false; return } tapped() }

    property real _sum: 0
    function turn(wheel) {
        _sum += wheel.angleDelta.y !== 0 ? wheel.angleDelta.y : wheel.angleDelta.x
        while (Math.abs(_sum) >= 120) { const d = _sum > 0 ? -1 : 1; _sum += d * 120; turned(d) }
    }
    onWheel: wheel => turn(wheel)
}
