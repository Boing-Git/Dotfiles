import QtQuick

// The "wrong password" shake, one feel for every password field in Puffy (the lock, the polkit
// dialog): a decaying side to side round `rest`, 500 ms in all.
//   Primitives.Shake { id: shakeAnim; target: card; property: "shakeOffset" }   then shakeAnim.start()
SequentialAnimation {
    id: shake
    property QtObject target
    property string property: "x"
    property real rest: 0
    property real amplitude: 16

    NumberAnimation { target: shake.target; property: shake.property; to: shake.rest - shake.amplitude; duration: 50; easing.type: Easing.OutSine }
    NumberAnimation { target: shake.target; property: shake.property; to: shake.rest + shake.amplitude; duration: 100; easing.type: Easing.InOutSine }
    NumberAnimation { target: shake.target; property: shake.property; to: shake.rest - shake.amplitude * 0.6; duration: 100; easing.type: Easing.InOutSine }
    NumberAnimation { target: shake.target; property: shake.property; to: shake.rest + shake.amplitude * 0.6; duration: 100; easing.type: Easing.InOutSine }
    NumberAnimation { target: shake.target; property: shake.property; to: shake.rest - shake.amplitude * 0.25; duration: 100; easing.type: Easing.InOutSine }
    NumberAnimation { target: shake.target; property: shake.property; to: shake.rest; duration: 50; easing.type: Easing.OutSine }
}
