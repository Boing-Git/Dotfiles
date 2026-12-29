import QtQuick

// A wallpaper's name, on a strip of its own under the picture: nothing lies over it. As many lines as it takes.
Item {
    id: caption
    property string text: ""
    implicitHeight: name.implicitHeight + 22
    SmoothText {
        id: name
        x: 20; y: 10
        width: parent.width - 40
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        text: caption.text
        font.pixelSize: 14
        font.weight: 800
        color: Colors.ink(Colors.on_primary_container, Colors.primary_container)
    }
}
