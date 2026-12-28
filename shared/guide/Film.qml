import QtQuick
import Quickshell
import Quickshell.Io

// Has the video of the shells being used made (`omniformis guide film start`, scripts/parts/film.py) and says
// how far it is. It isn't Guide's own process: the film changes the theme, a new theme reloads Guide, and what
// Guide runs would go with it. So it's told by a file, and goes on when Guide is closed.
Item {
    id: film

    property string only: ""            // a shell's id: a video of that one alone
    property bool music: true
    // { pid, say, at, of } while it's made; { done }, { trouble } or { stopped } after
    property var now: ({})
    property bool asked: false          // from the button until it says something
    readonly property bool busy: asked || now.pid !== undefined
    property bool stopping: false
    readonly property string doing: stopping ? "Putting your desktop back" : now.say || "Getting ready"
    readonly property real progress: now.of ? now.at / now.of : 0
    readonly property string made: now.done || ""
    readonly property string trouble: now.trouble || ""

    function run(words) { Quickshell.execDetached([app.dotfiles + "/scripts/dotfiles", "guide", "film"].concat(words)) }
    function start() {
        if (busy) return
        asked = true
        run(["start"].concat(only ? [only] : [], music ? [] : ["--silent"]))
    }
    function stop() { stopping = true; run(["stop"]) }

    function heard(o) {
        const was = busy
        now = o
        asked = false
        if (busy) return
        stopping = false
        if (!was) return
        if (made) app.say("The video is ready", "ok")
        else if (trouble) app.say(trouble, "error")
        else app.say("Stopped: no video was made", "note")
    }

    // (one that was cut off, say by a shutdown, is still "being made" in its file: this finds out)
    Component.onCompleted: app.call(["film", "now"], text => { try { film.now = JSON.parse(text) } catch (e) {} })
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/guide-film.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        // (what's in it as Guide opens is `film now`'s to say)
        property bool first: true
        onLoaded: {
            if (first && !film.asked) { first = false; return }
            first = false
            try { film.heard(JSON.parse(text())) } catch (e) {}
        }
    }
}
