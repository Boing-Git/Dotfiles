import QtQuick

// A number whose digits roll over to the next one, up when it grows and down when it falls; the ones that stay the
// same stay put. As SmoothText otherwise: give it a `color` and a `font` (tabular figures, or it shifts about).
Row {
    id: roll
    property string text: ""
    required property color color
    property alias font: ruler.font
    baselineOffset: ruler.baselineOffset

    property real _was: 0
    property bool _up: true
    onTextChanged: { const v = Number(text.replace(/\D/g, "")); _up = v >= _was; _was = v }

    SmoothText { id: ruler; visible: false; text: "0"; color: roll.color }
    Repeater {
        model: 10       // shortcut: at most this many letters, from the last one back, so 9:59 rolls on into 10:00
        Item {
            id: cell
            required property int index
            readonly property string letter: roll.text.charAt(roll.text.length - 10 + index)
            property string was: ""
            property bool made: false
            Component.onCompleted: { was = letter; made = true }
            visible: letter !== ""
            property real t: 1                                          // 0 the old one, 1 the new one
            readonly property real far: height * 0.3 * (roll._up ? 1 : -1)
            width: now.implicitWidth
            height: now.implicitHeight
            onLetterChanged: {
                if (made && letter !== "" && !Shared.reduceMotion) { old.text = was; go.restart() }
                was = letter
            }
            NumberAnimation { id: go; target: cell; property: "t"; from: 0; to: 1; duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] }
            SmoothText { id: old; visible: cell.t < 1; y: -cell.t * cell.far; opacity: Math.max(0, 1 - cell.t * 1.8); font: ruler.font; color: roll.color }
            SmoothText { id: now; text: cell.letter; y: (1 - cell.t) * cell.far; opacity: Math.max(0, cell.t * 1.8 - 0.8); font: ruler.font; color: roll.color }
        }
    }
}
