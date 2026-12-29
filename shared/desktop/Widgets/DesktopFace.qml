import QtQuick
import Quickshell
import Quickshell.Io
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../desktop.js" as Desk

// What stands for one thing in the Desktop folder: an app's icon, a picture, a file's symbol, and for a
// folder the first four things in it, small, as on a phone. It also knows what the thing is called.
Item {
    id: face
    property string home: ""        // the Desktop folder
    property string name: ""        // where it is in there ("Games/steam.desktop")
    property bool dir: false
    property real radius: 0         // of the plate it is on
    property bool small: false      // one of the four

    readonly property string path: home + "/" + name
    readonly property string base: name.replace(/^.*\//, "")
    readonly property bool app: !dir && /\.desktop$/.test(base)
    // (the installed apps are read a moment after the start)
    readonly property var entry: app && DesktopEntries.applications.values.length >= 0 ? DesktopEntries.byId(base.replace(/\.desktop$/, "")) : null
    readonly property var own: app && !entry ? Desk.entry(ownFile.text()) : null
    readonly property string label: entry ? entry.name : own && own.name ? own.name : base.replace(/\.desktop$/, "")
    readonly property string kind: dir ? "folder" : app ? "apps" : Desk.kind(base)

    FileView { id: ownFile; path: face.app && !face.entry ? face.path : ""; printErrors: false }

    SymbolIcon {
        anchors.centerIn: parent
        visible: !icon.visible && !photo.visible && inside.count === 0
        text: face.kind === "picture" ? "image" : face.kind
        size: face.width * (face.small ? 0.9 : face.dir ? 0.6 : 0.53)
        filled: face.dir
        color: face.dir ? Theme.primary : Theme.on_surface_variant
    }
    Image {
        id: icon
        readonly property string of: face.entry ? face.entry.icon : face.own ? face.own.icon : ""
        anchors.centerIn: parent
        width: face.width * (face.small ? 1 : 0.64)
        height: width
        visible: status === Image.Ready
        source: of === "" ? "" : of[0] === "/" ? Desk.url(of) : Quickshell.iconPath(of, true)
        sourceSize: Qt.size(80, 80)
        fillMode: Image.PreserveAspectFit
        mipmap: true
    }
    Image {
        id: photo
        anchors.fill: parent
        anchors.margins: face.small ? 0 : 4
        visible: status === Image.Ready
        source: face.kind === "picture" ? Desk.url(face.path) : ""
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
        layer.enabled: visible
        layer.effect: Primitives.SquircleCut { radius: face.small ? 5 : Math.max(0, face.radius - 4) }
    }

    DesktopList { id: list; path: face.dir && !face.small ? face.path : "" }
    Grid {
        anchors.centerIn: parent
        columns: 2
        spacing: 4
        Repeater {
            id: inside
            model: ScriptModel { objectProp: "name"; values: list.files.slice(0, 4) }
            // (by its file: a type can't hold itself)
            Loader {
                required property var modelData
                width: 20
                height: 20
                Component.onCompleted: setSource("DesktopFace.qml", { home: face.home, name: face.name + "/" + modelData.name, dir: modelData.dir, small: true })
            }
        }
    }
}
