import QtQuick
import Quickshell.Io
import "settings"

// What a new computer needs first (the first start, StartPage.qml): the network, Bluetooth and a
// browser, as scripts/parts/basics.py says they are, and its jobs that get them. Kept by the window
// and not by the page, so a job goes on when you leave the page.
Item {
    id: basics
    property var now: null              // { system, network, bluetooth, browser, asks }, once read
    property string busy: ""            // "network", "bluetooth", "browser"
    property string which: ""           // the browser that's being installed
    property string doing: ""           // what it's at, in its own words
    property var failed: ({})           // "network" → why it didn't work
    signal finished(string what, bool ok)

    function refresh() {
        app.call(["basics"], (text, err) => {
            try { now = JSON.parse(text) } catch (e) { app.say("Couldn't look at this computer: " + err, "error") }
        })
    }
    function say(what, why) { const f = Object.assign({}, failed); f[what] = why; failed = f }

    // asks first (AskDialog, with the password where sudo wants one), then does it
    function ask(job) {
        if (busy) return
        last = job
        app.ask = Object.assign({ run: () => go(job) }, now.asks ? { what: job.does } : {}, job.words)
    }
    property var last: null
    function network(words) { ask({ does: "network", words: words }) }
    function bluetooth(words) { ask({ does: "bluetooth", words: words }) }
    function install(b, words) { ask({ does: "browser", id: b.id, words: words }) }
    // one that's there already: nothing to install, no password
    function use(b) {
        app.call(["basics", "use", b.desktop], (text, err) => { say("browser", err); refresh(); finished("browser", !err) })
    }

    function go(job) {
        busy = job.does
        which = job.id || ""
        doing = ""
        say(busy, "")
        work.command = [app.dotfiles + "/scripts/dotfiles", "guide", "basics", "do", job.does].concat(job.id ? [job.id] : [])
        work.running = true
    }
    Process {
        id: work
        stdinEnabled: true
        onStarted: write(app.password + "\n")       // (stdin, never the command line)
        stdout: SplitParser { onRead: line => basics.doing = line }
        stderr: StdioCollector { id: err }
        onExited: code => {
            const what = basics.busy
            basics.busy = ""
            basics.which = ""
            if (code === 3) {                       // the password was wrong: ask again
                app.password = ""
                app.wrongPassword = true
                app.ask = Object.assign({ run: () => basics.go(basics.last) }, { what: what }, basics.last.words)
                Sounds.play("wrong")
                return
            }
            if (code) basics.say(what, err.text.trim().split("\n").pop() || "It stopped with no answer")
            Sounds.play(code ? "wrong" : "notify")
            basics.refresh()
            basics.finished(what, code === 0)
        }
    }
}
