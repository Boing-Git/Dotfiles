import QtQuick

// A song's cover, from the address its player gives (`from`). One that won't load is asked for again (the network
// comes up after the shell does, and a player can name a cover before it's there), and the last one stays until
// the next is ready, so a song never shows a plain note in between. Read `there`, not `status`.
Image {
    id: root
    property string from: ""
    property bool there: false
    property int tries: 0

    asynchronous: true
    retainWhileLoading: true
    onFromChanged: { again.stop(); tries = 0; source = from }
    Component.onCompleted: if (from !== "") source = from
    onStatusChanged: {
        if (status === Image.Ready) { there = true; tries = 0 }
        else if (status === Image.Null && from === "") there = false
        else if (status === Image.Error) { there = false; if (from !== "" && tries < 8) again.restart() }
    }
    Timer {
        id: again
        interval: Math.min(30000, 1000 * Math.pow(2, root.tries))
        onTriggered: { root.tries++; root.source = ""; root.source = root.from }
    }
}
