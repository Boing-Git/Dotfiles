import QtQuick
import Quickshell.Io
import "settings"
import "facts.js" as Facts

// Makes the overview video: asks for its scenes (`dotfiles guide film plan`), draws a card for
// each (FilmCard) into the plan's folder, then has them put together with what each feature looks
// like (`film make`). It carries on while you're on another page; closing Guide stops it.
Item {
    id: film
    width: 1920
    height: 1080

    property string only: ""            // a shell's id: a video of that one alone
    property bool live: false           // your screen while the shells do it, instead of pictures
    readonly property bool busy: step !== ""
    property string step: ""            // "" | "plan" | "cards" | "make"
    property string doing: ""
    property real progress: 0           // 0..1
    property string made: ""            // the last one's path
    property int missed: 0              // live clips it had to do without
    property string trouble: ""

    property var plan: null
    property int at: -1
    readonly property var scene: plan && at >= 0 && at < plan.scenes.length ? plan.scenes[at] : null

    function start() {
        if (busy) return
        made = ""; trouble = ""; missed = 0; progress = 0
        step = "plan"
        doing = "Getting ready"
        app.call(["film", "plan"].concat(only ? [only] : [], live ? ["--live"] : []), (text, err) => {
            if (step !== "plan") return         // (stopped meanwhile)
            if (err) { fail(err); return }
            plan = JSON.parse(text)
            step = "cards"
            doing = "Drawing the cards"
            at = -1
            next()
        })
    }
    function stop() {
        if (step === "make") maker.running = false      // (it puts the desktop back, then goes)
        else end()
    }
    function end() { step = ""; plan = null; at = -1 }
    function fail(why) { trouble = why; end(); app.say(why, "error") }

    // ── the cards, one after the other ──
    // (a card counts for a tenth of the work: they take a moment each)
    function next() {
        if (step !== "cards") return
        at++
        if (scene) { progress = 0.1 * at / plan.scenes.length; settle.restart(); return }
        step = "make"
        doing = "Putting it together"
        const c = v => Math.round(v * 255).toString(16).padStart(2, "0")
        maker.command = [app.dotfiles + "/scripts/dotfiles", "guide", "film", "make", plan.folder, "#" + c(Colors.surface.r) + c(Colors.surface.g) + c(Colors.surface.b)]
        maker.running = true
    }
    readonly property string name: plan ? plan.folder + "/" + String(at).padStart(3, "0") : ""
    function keep(item, file, then) {
        const ok = item.grabToImage(shot => {
            if (step !== "cards") return
            if (shot.saveToFile(file)) then()
            else fail("Couldn't write " + file)
        })
        if (!ok) fail("Couldn't draw the video's cards: keep Guide's window in sight until they're done")
    }
    // (a frame or two for the new scene to be laid out and its shapes to be drawn; a mascot blinks as
    // it comes on, so its eyes are given time to open)
    Timer {
        id: settle
        interval: film.scene && film.scene.kind === "feature" ? 60 : 300
        onTriggered: film.keep(card, film.name + ".png", () => {
            const picture = film.scene.kind === "feature" && !app.featureOf[film.scene.id].picture
            if (film.at === 0) film.keep(frame, film.plan.folder + "/frame.png", film.next)
            else if (picture) film.keep(icon, film.name + "-icon.png", film.next)
            else film.next()
        })
    }

    Loader {
        id: card
        active: film.step === "cards"
        width: 1920
        height: 1080
        sourceComponent: FilmCard { scene: film.scene; hole: film.plan ? film.plan.hole : [0, 0, 0, 0] }
    }
    // what a feature with no picture looks like: its icon on its shape
    Loader {
        id: icon
        active: film.step === "cards"
        y: 1200
        width: film.plan ? film.plan.hole[2] : 1
        height: film.plan ? film.plan.hole[3] : 1
        sourceComponent: Rectangle {
            readonly property var f: film.scene && film.scene.kind === "feature" ? app.featureOf[film.scene.id] : null
            color: Colors.surface_container
            Cookie {
                visible: !!parent.f
                anchors.centerIn: parent
                size: 360
                shape: parent.f ? Facts.shapeOf(parent.f.id) : "Circle"
                icon: parent.f ? parent.f.icon : ""
                color: Colors.primary_container
                ink: Colors.on_primary_container
            }
        }
    }
    // the video's own colour with a round-cornered window in it, laid over what's shown
    Loader {
        id: frame
        active: film.step === "cards"
        y: 2400
        width: 1920
        height: 1080
        sourceComponent: Canvas {
            onPaint: {
                const c = getContext("2d"), h = film.plan.hole, r = 48
                c.fillStyle = Colors.surface
                c.fillRect(0, 0, width, height)
                c.globalCompositeOperation = "destination-out"
                c.beginPath()
                c.roundedRect(h[0], h[1], h[2], h[3], r, r)
                c.fill()
            }
        }
    }

    // ── the video ──
    Process {
        id: maker
        property string last: ""
        stdout: SplitParser {
            onRead: line => {
                let o
                try { o = JSON.parse(line) } catch (e) { return }
                if (o.done) { film.made = o.done; film.missed = o.missed; return }
                film.doing = o.say
                film.progress = 0.1 + 0.9 * o.at / o.of
            }
        }
        stderr: StdioCollector { id: said }
        onExited: code => {
            const why = said.text.trim().split("\n").pop()
            if (code === 0 && film.made) { film.end(); app.say("The video is ready", "ok") }
            else if (code !== 0 && why && why !== "Stopped") film.fail(why)
            else { film.end(); app.say("Stopped: no video was made", "note") }
        }
    }
}
