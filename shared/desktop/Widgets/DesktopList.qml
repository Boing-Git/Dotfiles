import QtQuick
import Qt.labs.folderlistmodel
import "../desktop.js" as Desk

// What is in the folder `path` ("" none), kept up to date: `files`, as { name, dir }, folders first.
FolderListModel {
    id: list
    property string path: ""
    property var files: []
    property bool read: false       // it has been looked at

    folder: path === "" ? "" : Desk.url(path)
    showDirsFirst: true
    onPathChanged: { read = false; files = [] }
    onStatusChanged: look.restart()
    onCountChanged: look.restart()
    onDataChanged: look.restart()
    onModelReset: look.restart()
    onRowsInserted: look.restart()
    onRowsRemoved: look.restart()
    readonly property Timer look: Timer {
        interval: 30
        onTriggered: {
            if (list.path === "" || list.status !== FolderListModel.Ready) return
            const out = []
            for (let i = 0; i < list.count; i++) out.push({ name: list.get(i, "fileName"), dir: list.get(i, "fileIsDir") })
            list.files = out
            list.read = true
        }
    }
}
