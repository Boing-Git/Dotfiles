pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"
import "timekeeper.js" as Sums

// The clock widget's timer, stopwatch and alarm (desktop/Widgets/ClockDialog.qml shows them). Kept as
// points in time in ~/.local/state/dotfiles-clock.json, so they carry on through a restart, another
// shell and a suspended computer. `ringing` puts the dialog in front of everything (DesktopClock.qml).
Singleton {
    id: root

    property real now: Date.now()
    property int watchers: 0          // dialogs open: it looks more often

    // "timer", "alarm", or for a moment "break" and "work" (the stopwatch changing over); "" quiet
    property string ringing: ""
    function hush() { ringing = ""; chime.stop() }

    // ── timer ──
    readonly property bool timing: store.timerEnd > 0
    readonly property bool timerPaused: store.timerLeft > 0
    readonly property real timerLeft: timing ? Math.max(0, store.timerEnd - now) : timerPaused ? store.timerLeft : store.timerMinutes * Sums.MINUTE
    readonly property int timerMinutes: store.timerMinutes
    function setTimer(minutes) { store.timerEnd = 0; store.timerLeft = 0; store.timerMinutes = Math.max(1, Math.min(180, minutes)) }
    function toggleTimer() {
        look()
        const left = timerLeft
        if (timing) { store.timerLeft = left; store.timerEnd = 0 }
        else { store.timerEnd = Date.now() + left; store.timerLeft = 0 }
    }
    function resetTimer() { setTimer(timerMinutes) }

    // ── stopwatch ── `breakEvery` minutes of work, then a fifth of that off; 0: no breaks
    readonly property bool watching: store.watchStart > 0
    readonly property real watchTime: store.watchBefore + (watching ? Math.max(0, now - store.watchStart) : 0)
    readonly property int breakEvery: store.breakEvery
    readonly property var watch: Sums.split(watchTime, breakEvery, breakEvery / 5)
    property bool wasResting: false
    function toggleWatch() {
        look()
        if (watching) { store.watchBefore = watchTime; store.watchStart = 0 }
        else store.watchStart = Date.now()
    }
    function resetWatch() { store.watchStart = 0; store.watchBefore = 0; wasResting = false }
    // off, 25 and 5, 50 and 10; what was worked so far is kept
    function nextBreaks() {
        const worked = watch.worked
        if (watching) store.watchStart = Date.now()
        store.watchBefore = 0
        store.breakEvery = breakEvery === 0 ? 25 : breakEvery === 25 ? 50 : 0
        const w = breakEvery * Sums.MINUTE
        store.watchBefore = w ? Math.floor(worked / w) * w * 1.2 + worked % w : worked
        wasResting = false
    }

    // ── alarm ── once, the next time it's that late
    readonly property int alarm: store.alarm   // minutes past midnight
    readonly property bool alarmOn: store.alarmAt > 0
    readonly property real alarmLeft: alarmOn ? Math.max(0, store.alarmAt - now) : 0
    function setAlarm(minutes) {
        store.alarm = (minutes % 1440 + 1440) % 1440
        if (alarmOn) store.alarmAt = Sums.nextAlarm(store.alarm, Date.now())
    }
    function toggleAlarm() { look(); store.alarmAt = alarmOn ? 0 : Sums.nextAlarm(store.alarm, Date.now()) }

    function look() {
        now = Date.now()
        if (timing && now >= store.timerEnd) {
            const late = now - store.timerEnd
            resetTimer()
            ring("timer", late)
        }
        if (alarmOn && now >= store.alarmAt) {
            const late = now - store.alarmAt
            store.alarmAt = 0
            ring("alarm", late)
        }
        if (watching && watch.resting !== wasResting) {
            wasResting = watch.resting
            ring(wasResting ? "break" : "work", 0)
        }
    }
    // (over ten minutes late, the computer was off: it says so without the noise)
    function ring(what, late) {
        ringing = what
        chime.left = late > 10 * Sums.MINUTE ? 0 : what === "timer" || what === "alarm" ? 60 : 3
        chime.restart()
    }
    Timer {
        id: chime
        property int left: 0
        interval: 2000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const passing = root.ringing === "break" || root.ringing === "work"
            if (left-- <= 0) { stop(); if (passing) root.ringing = ""; return }
            // (an alarm is heard with the action sounds off too)
            Sounds.file("notify", passing ? Shared.sounds : Math.max(0.5, Shared.sounds))
        }
    }

    Timer {
        interval: root.watchers > 0 ? 200 : 1000
        running: root.timing || root.watching || root.alarmOn
        repeat: true
        onTriggered: root.look()
    }
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-clock.json"
        blockLoading: true
        printErrors: false
        // (a break that was already on isn't news)
        onLoaded: { root.now = Date.now(); root.wasResting = root.watch.resting; root.look() }
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: store
            property int timerMinutes: 5
            property real timerEnd: 0       // when it ends (ms), 0 not running
            property real timerLeft: 0      // paused with this much left (ms)
            property real watchStart: 0     // running since (ms), 0 not running
            property real watchBefore: 0    // what it had counted before that (ms)
            property int breakEvery: 0
            property int alarm: 420
            property real alarmAt: 0        // rings then (ms), 0 off
        }
    }
}
