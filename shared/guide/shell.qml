//@ pragma AppId dotfiles.guide
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"
import "settings/keynav.js" as Nav
import "facts.js" as Facts
import "search.js" as Search

// Guide: what's in these dotfiles, how to use it and how it works, in a window of its own beside
// any shell, or none. It holds no fact of its own but the feature catalog (features/*.json):
// shortcuts, settings, commands and docs come from the files that own them, as one JSON file
// (`omniformis guide index`), made again when one of them changes. Built from the Settings app's
// components (shared/settings). Its settings are Settings → Guide (settings/GuideSettings.qml).
//
//   scripts/guide [home | start | shells | apps | keys | map | hood | ask | video | feature/ID | ask/WORDS]
ShellRoot {
    id: app
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/guide\/?$/, "")
    readonly property var places: [
        { id: "home", label: "Home", icon: "home" },
        { id: "shells", label: "Shells", icon: "swap_horiz" },
        { id: "apps", label: "Apps", icon: "apps" },
        { id: "keys", label: "Keys", icon: "keyboard" },
        { id: "map", label: "Settings map", short: "Settings", icon: "account_tree" },
        { id: "hood", label: "Under the hood", short: "Inside", icon: "build" },
        { id: "ask", label: "Ask", icon: "auto_awesome" }
    ]

    // ── where you are ── kept across a reload (a new theme reloads the app). A feature or a
    // piece of the docs opens over its page, and Back goes to what you came from
    PersistentProperties {
        id: kept
        reloadableId: "guide"
        property string place: "home"
        property string tabs: "{}"
        property string trail: "[]"         // (a JS array can't cross a reload: JSON)
        property bool opened: false         // (the page it was started with: a reload stays where you are)
        onLoaded: {
            if (!opened && Quickshell.env("GUIDE_PAGE")) app.show(Quickshell.env("GUIDE_PAGE"))
            opened = true
        }
    }
    property alias place: kept.place
    readonly property var trail: JSON.parse(kept.trail)
    readonly property string over: trail.length ? trail[trail.length - 1] : ""     // "feature/ID", "doc/N", "video", "start"
    readonly property var placeInfo: places.find(p => p.id === place)
    readonly property var tabs: JSON.parse(kept.tabs)
    function pickTab(id) { const t = Object.assign({}, tabs); t[place] = id; kept.tabs = JSON.stringify(t) }
    function go(where, tab) {
        kept.trail = "[]"
        place = where
        if (tab) pickTab(tab)
    }
    function openOver(what) { kept.trail = JSON.stringify(trail.filter(t => t !== what).concat([what])) }
    function back() { kept.trail = JSON.stringify(trail.slice(0, -1)) }
    // "keys", "shells/droplet", "feature/droplet-chains", "ask/how do I…"
    function show(where) {
        const cut = where.indexOf("/"), page = cut < 0 ? where : where.slice(0, cut), rest = cut < 0 ? "" : where.slice(cut + 1)
        if (page === "feature" || page === "video" || page === "start") openOver(where)
        else if (page === "ask" && rest) Qt.callLater(() => app.askFor(rest))
        else if (places.find(p => p.id === page)) go(page, rest)
    }

    // ── the facts ──
    property var index: ({ places: [], shells: [], keys: [], settings: {}, apps: [], features: [], folders: [], commands: [], tools: [], docs: [], editor: "", omniformis: true })
    property bool ready: false
    property string trouble: ""         // why there's no index
    readonly property var allSettings: ready ? Facts.settings(index) : []
    readonly property var keyOf: { const m = {}; for (const k of index.keys) m[k.key] = k; return m }
    readonly property var featureOf: { const m = {}; for (const f of index.features) m[f.id] = f; return m }
    // the search's list, made when it's first needed (about a thousand entries, some 25 ms) and
    // again for a new index. An object of its own: filling it isn't a change any binding sees
    readonly property var searching: ({ of: null, list: null })
    function find(text, most) {
        if (!ready) return []
        if (searching.of !== index) { searching.of = index; searching.list = Search.build(Facts.entries(index, allSettings)) }
        return Search.find(searching.list, text, most)
    }

    FileView {
        id: indexFile
        path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/dotfiles-guide/index.json"
        watchChanges: true
        printErrors: false
        onLoaded: {
            try { app.index = JSON.parse(text()); app.ready = true; app.trouble = "" }
            catch (e) { console.warn("guide: the index can't be read: " + e) }
        }
        onFileChanged: reload()
    }
    // last time's facts show at once; this makes them again if a file changed (the file is watched)
    function refresh() {
        call(["index"], (text, err) => {
            if (err && !app.ready) app.trouble = err
            else if (!app.ready) indexFile.reload()
        })
        call(["now"], (text, err) => { try { app.live = JSON.parse(text) } catch (e) {} ; app.liveRead = true })
    }
    // another shell was started from elsewhere (scripts/shell writes which): what this offers follows
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-shell"
        watchChanges: true
        printErrors: false
        onFileChanged: { reload(); if (app.liveRead) switched.restart() }
    }
    // (once the old one is gone)
    Timer { id: switched; interval: 3000; onTriggered: app.refresh() }
    // the running shell ("" when none does), what's new, the automations
    property var live: ({ shell: "", news: [], automations: [] })
    property bool liveRead: false
    Component.onCompleted: { refresh(); if (Quickshell.env("GUIDE_LOGIN") === "1") prefs.openedAtLogin() }
    Connections {
        target: win.contentItem.Window.window
        function onActiveChanged() { if (target.active && app.liveRead) app.refresh() }
    }

    // ── its settings, and what every shell shares ──
    GuideSettings { id: prefs; onFailed: t => app.say(t, "error") }
    property alias prefs: prefs
    readonly property bool pictures: prefs.value("pictures") && !lowSpec
    readonly property bool canAsk: prefs.value("ai") && Shared.assistant
    readonly property bool oneShell: prefs.value("shells") === "running" && live.shell !== ""
    readonly property var shells: index.shells.filter(s => !oneShell || s.id === live.shell)
    function everywhere(f) { return f.shells.length === 0 || f.shells.length === index.shells.length }
    readonly property var features: index.features.filter(f => !oneShell || everywhere(f) || f.shells.indexOf(live.shell) >= 0)
    // Hyprland's own answer (hypr/modules/hardware.lua), as "auto" depends on the computer
    property bool lowSpec: false
    FileView {
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/omniformis-low-spec"
        watchChanges: true
        printErrors: false
        onLoaded: app.lowSpec = text().trim() === "1"
        onFileChanged: reload()
    }

    // ── doing things ── call(args, done) runs `omniformis guide args…`: done(its words, why it failed)
    Component {
        id: callC
        Process {
            id: proc
            property var done: null
            running: true
            stdout: StdioCollector { id: said }
            stderr: StdioCollector { id: err }
            onExited: code => {
                if (proc.done) proc.done(said.text, code === 0 ? "" : (err.text || said.text || "It stopped with no answer").trim().split("\n").pop())
                proc.destroy()
            }
        }
    }
    function run(command, done) { callC.createObject(app, { command: command, done: done || null }) }
    function call(args, done) { run([dotfiles + "/scripts/dotfiles", "guide"].concat(args), done) }
    function tell(command) { run(command, (text, err) => { if (err) app.say(err, "error") }) }

    function settingsAt(where) { Quickshell.execDetached([dotfiles + "/scripts/settings", where]) }
    function edit(file) { call(["edit", file], (t, err) => app.say(err || "Opening " + file, err ? "error" : "note")) }
    function copy(text) { Quickshell.execDetached(["wl-copy", text]); say("Copied: " + text, "ok") }
    // what a search result or a card opens (Facts.entries' `go`)
    function open(to) {
        if (to.feature) { prefs.mark(to.feature); openOver("feature/" + to.feature) }
        else if (to.doc !== undefined) openOver("doc/" + to.doc)
        else if (to.over) openOver(to.over)
        else if (to.settings) settingsAt(to.settings)
        else if (to.run) Quickshell.execDetached([dotfiles + "/" + to.run])
        else go(to.page, to.tab)
    }

    // ── Try it ── a call to the shell that has it, a `dotfiles` command, or what a shortcut does
    // the shell a feature needs that isn't the one running, or ""
    function missing(f) {
        const to = f.open && f.open.ipc ? f.open.ipc[0] : ""
        if (!to || !liveRead) return ""
        if (to !== "any") return to === live.shell ? "" : to
        return live.shell ? "" : "any"
    }
    function tryIt(f) {
        const o = f.open
        prefs.mark(f.id)
        if (o.ipc) tell([dotfiles + "/scripts/shell", "ipc", "call"].concat(o.ipc.slice(1)))
        else if (o.key) run([dotfiles + "/scripts/dotfiles", "tools", "call", "shortcut_run", JSON.stringify({ name: o.key })], (t, err) => { if (err) app.say(err, "error") })
        else tell([dotfiles + "/scripts/dotfiles"].concat(o.command))
    }
    // the dialog (AskDialog): { title, body, verb, icon, run }
    property var ask: null
    property string password: ""
    property bool wrongPassword: false
    // the first start: the network, Bluetooth and a browser, as they are and getting them
    readonly property bool starting: over === "start"
    property alias basics: basics
    Basics { id: basics }
    function switchTo(id) {
        const s = index.shells.find(x => x.id === id), now = index.shells.find(x => x.id === live.shell)
        if (s.rework) { say(s.name + " is being reworked: it can't be switched to for now", "note"); return }
        ask = { title: (now ? "Switch to " : "Start ") + s.name, icon: "swap_horiz", verb: now ? "Switch" : "Start",
                body: (now ? s.name + " starts, then " + now.name + " goes. " : s.name + " starts. ") + "Your windows, settings and notifications stay, and so does this one.",
                // (the old one may still be on its way out, so asking which runs could name it)
                run: () => run([dotfiles + "/scripts/shell", "switch", id], (t, err) => {
                    if (!err) app.live = Object.assign({}, app.live, { shell: id })
                    app.say(err || s.name + " is running", err ? "error" : "ok")
                }) }
    }

    // ── search ── typing opens Ask with what it finds; emptying the rail's bar goes back
    property string query: ""
    property string before: "home"
    property int asks: 0                // Enter: the Ask page asks the local AI
    Timer { id: rest; interval: 120; property string text: ""; onTriggered: app.query = text }      // (once typing rests)
    function searchFor(text) {
        rest.text = text
        rest.restart()
        if (text !== "" && (place !== "ask" || over)) { if (place !== "ask") before = place; go("ask") }
        else if (text === "" && place === "ask" && rail.expanded && before !== "ask") go(before)
    }
    // the question as if you'd typed it
    function askFor(text) {
        if (place !== "ask") before = "ask"
        if (rail.expanded) rail.searchText = text
        go("ask")
        rest.stop()
        query = text
        // (so Enter asks the AI)
        Qt.callLater(focusSearch)
    }
    onPlaceChanged: if (place !== "ask") { rest.stop(); query = ""; rail.searchText = "" }

    IpcHandler {
        target: "guide"
        function open(where: string): void { if (where) app.show(where); win.visible = true }
        // makes the video of the shells in use: `only` a shell's id, or "" for everything
        function video(only: string): void { app.show("video"); film.only = app.index.shells.some(s => s.id === only) ? only : ""; film.start() }
        function close(): void { Qt.exit(0) }
    }

    property bool railOpen: true
    readonly property bool railWide: rail.expanded

    FloatingWindow {
        id: win
        title: "Guide"
        visible: true
        implicitWidth: 1280
        implicitHeight: 860
        minimumSize: Qt.size(640, 480)
        color: Colors.surface
        onVisibleChanged: if (!visible) Qt.exit(0)
        onClosed: Qt.exit(0)
        Component.onCompleted: app.railOpen = width >= 1200

        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit]; onActivated: Qt.exit(0) }
        Shortcut { sequences: ["Alt+Left", "Escape", StandardKey.Back]; enabled: app.over !== "" && !app.ask; onActivated: app.back() }
        Shortcut { sequences: [StandardKey.Find, "/"]; enabled: !app.starting && !app.ask; onActivated: app.focusSearch() }

        // the arrows, Page Up / Page Down, Home and End (keynav.js), and typing anywhere on a page starts a search
        Item {
            id: keysIn
            anchors.fill: parent
            focus: true
            Window.onActiveFocusItemChanged: if (!app.ask) Nav.follow(keysIn, Window)
            Keys.onPressed: e => {
                if (!app.ask && Nav.keys(e, keysIn, Window.activeFocusItem)) { e.accepted = true; return }
                // (any one character that shows; Qt's regular expressions don't know \p{L})
                if (app.ask || app.starting || e.modifiers & ~Qt.ShiftModifier || !/^[^\s\x00-\x1f\x7f]$/.test(e.text)) return
                e.accepted = true
                const text = e.text
                if (app.railWide) { rail.searchText = text; app.focusSearch() }
                else { app.searchFor(text); app.query = text }
            }

            RowLayout {
                anchors.fill: parent
                spacing: 0

                NavRail {
                    id: rail
                    visible: !app.starting      // (nothing to go to yet: one thing at a time)
                    Layout.fillHeight: true
                    Layout.preferredWidth: implicitWidth
                    model: app.places
                    current: app.place
                    // expanded only where the pages still have room beside it
                    expanded: app.railOpen && win.width >= 1000
                    searchHint: "Search in Guide"
                    onPicked: id => app.go(id)
                    onMenuClicked: app.railOpen = !app.railOpen
                    onSearched: text => app.searchFor(text)
                    onSearchAccepted: { if (rest.running) { rest.stop(); app.query = rest.text }; app.asks++ }
                    onSearchClicked: app.go("ask")
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.leftMargin: app.starting ? 24 : 0
                    Layout.rightMargin: 24
                    spacing: 0

                    // ── the top app bar: where you are, the way back, close ──
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: 80
                        IconButton {
                            id: backBtn
                            visible: app.over !== ""
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "arrow_back"
                            tip: "Back (Esc)"
                            onClicked: app.back()
                        }
                        Txt {
                            x: backBtn.visible ? backBtn.width + 8 : 4
                            width: parent.width - x - 56
                            anchors.verticalCenter: parent.verticalCenter
                            role: "titleLarge"
                            elide: Text.ElideRight
                            text: {
                                const f = app.over.startsWith("feature/") ? app.featureOf[app.over.slice(8)] : null
                                const d = app.over.startsWith("doc/") ? app.index.docs[app.over.slice(4)] : null
                                return f ? f.name : d ? d.title : app.over === "video" ? "Video of the shells" : app.starting ? "First start" : app.placeInfo.label
                            }
                        }
                        IconButton {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "close"
                            tip: "Close (Ctrl+W)"
                            onClicked: Qt.exit(0)
                        }
                    }

                    // ── the page ──
                    Item {
                        id: pages
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.bottomMargin: 24

                        // nothing to show yet: the first start makes the index (well under a second)
                        Skeleton { anchors.fill: parent; visible: !app.ready && app.trouble === "" }
                        Txt {
                            visible: !app.ready && app.trouble !== ""
                            anchors.centerIn: parent
                            width: Math.min(parent.width - 48, 520)
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            role: "bodyLarge"
                            color: Colors.error
                            text: "Couldn't read OmniFormis: " + app.trouble
                        }

                        // (each page is made when it's opened; what's under a feature stays as you left it)
                        component PageAt: Loader {
                            property string at
                            anchors.fill: parent
                            active: app.ready && app.place === at
                            visible: app.over === ""
                        }
                        PageAt { at: "home"; sourceComponent: Component { HomePage {} } }
                        PageAt { at: "shells"; sourceComponent: Component { ShellsPage {} } }
                        PageAt { at: "apps"; sourceComponent: Component { AppsPage {} } }
                        PageAt { at: "keys"; sourceComponent: Component { KeysPage {} } }
                        PageAt { at: "map"; sourceComponent: Component { MapPage {} } }
                        PageAt { at: "hood"; sourceComponent: Component { HoodPage {} } }
                        PageAt { at: "ask"; sourceComponent: Component { AskPage {} } }

                        // the feature or the doc over it, made anew for each
                        Repeater {
                            model: app.ready && app.over ? [app.over] : []
                            Loader {
                                required property string modelData
                                anchors.fill: parent
                                sourceComponent: modelData.startsWith("doc/") ? docC : modelData === "video" ? videoC : modelData === "start" ? startC : featureC
                                Component { id: featureC; FeaturePage { f: app.featureOf[app.over.slice(8)] || null } }
                                Component { id: videoC; VideoPage {} }
                                Component { id: startC; StartPage {} }
                                Component { id: docC; DocPage { doc: app.index.docs[app.over.slice(4)] || null } }
                            }
                        }

                        Snackbar {
                            id: snack
                            z: 20
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 8
                        }
                    }
                }
            }
        }

        Film { id: film }

        AskDialog { anchors.fill: parent; z: 30 }
    }
    function focusSearch() { if (rail.expanded) rail.focusSearch(); else { go("ask"); focusAsk() } }
    signal focusAsk()
    property alias film: film
    function say(text, kind) { snack.show(text, kind) }
}
