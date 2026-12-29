pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The local AI every shell asks (scripts/parts/ask.py): the words go in, and what it did and what it says
// come back a line of JSON at a time. AskPanel.qml shows it.
Singleton {
    id: root

    property bool busy: false
    property bool waking: false
    property string question: ""
    property var steps: []              // what it did: [{ text, ok }]
    property string answer: ""
    property bool ok: true              // the answer is an answer (false: what went wrong)
    property var confirm: null          // { name, args, question, yes }: a step that asks first

    function clear() { question = ""; steps = []; answer = ""; confirm = null; ok = true }
    function ask(text) {
        const t = text.trim()
        if (t === "" || busy) return false
        clear()
        question = t
        run(["ask", t])
        return true
    }
    function say(yes) {
        const c = confirm
        confirm = null
        if (!yes || !c) { ok = true; answer = "Okay, I didn't."; return }
        run(["ask", "--yes", c.name, JSON.stringify(c.args)])
    }
    function stop() { if (asker.running) asker.running = false; busy = false }
    function run(args) {
        busy = true
        asker.command = ["python3", Quickshell.shellDir + "/../scripts/dotfiles"].concat(args)
        asker.running = true
    }
    // (what went wrong, without the socket's own number for it)
    function plain(text) { return text.replace(/ \(\[Errno [^)]*\)/, "") }
    function heard(e) {
        if (e.type === "tool") {
            const name = e.name.replace(/_/g, " ").replace(/^./, c => c.toUpperCase())
            steps = steps.concat([{ ok: e.ok, text: name + (e.ok ? "" : ": " + e.result) }])
        } else if (e.type === "answer") { ok = true; answer = e.text; Sounds.play("drop") }
        else if (e.type === "error") { ok = false; answer = plain(e.text); Sounds.play("wrong") }
        else if (e.type === "confirm") confirm = e
    }
    Process {
        id: asker
        stdout: SplitParser { onRead: line => { try { root.heard(JSON.parse(line)) } catch (err) {} } }
        onExited: {
            // (it ended with nothing to say: never leave the light running, or the panel empty)
            if (root.busy && root.answer === "" && !root.confirm) { root.ok = false; root.answer = "The AI stopped before it answered. Try again?" }
            root.busy = false
        }
    }

    // the model loads into the graphics card as you come to ask; again only after Ollama has let it go (15 min)
    property real wokeAt: 0
    function wake() {
        if (waking || Date.now() - wokeAt < 10 * 60 * 1000) return
        waking = true
        waker.running = true
    }
    Process {
        id: waker
        command: ["python3", Quickshell.shellDir + "/../scripts/dotfiles", "ask", "--warm"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const e = JSON.parse(line)
                    if (e.type === "ready") root.wokeAt = Date.now()
                    else if (e.type === "error" && !root.busy && root.question === "") { root.ok = false; root.answer = root.plain(e.text) }
                } catch (err) {}
            }
        }
        onExited: root.waking = false
    }
}
