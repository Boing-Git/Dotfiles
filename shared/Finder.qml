pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "finder.js" as Words

// finder.js with your files: sums, the web and files, from any launcher's search box.
//
//   Finder.rows(typed)     [{ key, label, note, icon, command }], or null when it is a plain search
//   Finder.run(row)        does it (false: nothing to do yet)
Singleton {
    id: root
    readonly property string home: Quickshell.env("HOME")

    // your files, read when "./" is first typed, and again when that was a minute ago
    property var files: null
    property real _readAt: 0
    function rows(typed) {
        if (typed.trim().startsWith("./")) Qt.callLater(read)
        return Words.rows(typed, files, home)
    }
    function read() {
        if (reader.running || Date.now() - _readAt < 60000) return
        _readAt = Date.now()
        reader.running = true
    }
    Process {
        id: reader
        // (nothing hidden, and nothing inside what's hidden)
        command: ["find", root.home + "/", "-mindepth", "1", "-maxdepth", "3", "-name", ".*", "-prune", "-o", "(", "-type", "f", "-o", "-type", "d", ")", "-printf", "%y%p\\n"]
        stdout: StdioCollector {
            onStreamFinished: root.files = text.split("\n").filter(l => l !== "")
                .map(l => ({ folder: l[0] === "d", path: l.substring(1), name: l.substring(l.lastIndexOf("/") + 1) }))
        }
    }
    function run(row) {
        if (!row.command) return false
        Quickshell.execDetached(row.command)
        return true
    }
}
