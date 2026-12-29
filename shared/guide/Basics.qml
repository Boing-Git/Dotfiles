import QtQuick
import Quickshell.Io
import "settings"

// What a new computer needs first (the first start, StartPage.qml): the keyboard layout, the network,
// Bluetooth and a browser, as scripts/parts/basics.py says they are, and its jobs that get them. A job goes on without
// the page and without the window: one that runs already (a new theme reloads the app) is followed.
Item {
    id: basics
    property var now: null              // { system, job, keyboard, network, bluetooth, browser, asks }, once read
    property string busy: ""            // "network", "bluetooth", "browser"
    property string which: ""           // the browser that's being installed
    property string doing: ""           // what it's at, in its own words
    property var failed: ({})           // "network" → why it didn't work
    signal finished(string what, bool ok)

    function refresh() {
        app.call(["basics"], (text, err) => {
            try { now = JSON.parse(text) } catch (e) { app.say("Couldn't look at this computer: " + err, "error"); return }
            if (work.running) return
            const job = now.job
            if (job.runs) {
                busy = job.what
                which = job.id
                doing = job.doing
            } else if (busy) {                      // the one that was followed has ended
                const what = busy
                busy = ""
                which = ""
                say(what, job.error)
                finished(what, !job.error)
            }
        })
    }
    Timer { interval: 1000; repeat: true; running: basics.busy !== "" && !work.running; onTriggered: basics.refresh() }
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
    // every layout there is, read once: [{ id, name }]
    property var layouts: []
    function name(setting) {
        return setting.split(",").map(id => { const l = layouts.find(l => l.id === id); return l ? l.name : id }).join(" and ")
    }
    function readLayouts() {
        if (layouts.length === 0) app.call(["basics", "layouts"], (text, err) => { try { layouts = JSON.parse(text) } catch (e) {} })
    }
    function layout(id) {
        app.call(["basics", "layout", id], (text, err) => {
            say("keyboard", err)
            if (!err) app.prefs.set("layout", text.trim())      // (chosen: it's not asked again)
            refresh()
            finished("keyboard", !err)
        })
    }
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
            const why = err.text.trim().split("\n").pop()
            basics.busy = ""
            basics.which = ""
            if (code === 3) {                       // the password was wrong: ask again
                app.password = ""
                app.wrongPassword = true
                app.ask = Object.assign({ run: () => basics.go(basics.last) }, { what: what }, basics.last.words)
                Sounds.play("wrong")
                return
            }
            if (code) basics.say(what, why || "It stopped with no answer")
            Sounds.play(code ? "wrong" : "notify")
            basics.refresh()
            basics.finished(what, code === 0)
        }
    }
}
