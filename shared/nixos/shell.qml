//@ pragma AppId dotfiles.nixos
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"
import "settings/keynav.js" as Nav

// NixOS Manager: your NixOS flake (~/Nixos) in the Settings app's Material 3 Expressive look. Build and
// update it, add and remove packages, set any option your config has (learnt from its own docs),
// go back to an older generation, clean old ones out, find apps you don't use. The work is done
// by scripts/parts/nixos.py; root jobs ask for your password here, once, and keep it only in
// memory while the window is open.
//
//   scripts/nixos [page]          system | packages | sources | options | discover | home | generations | unused
//
// The sidebar's search looks through all of it at once (SearchPage).
ShellRoot {
    id: app
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/nixos\/?$/, "")
    readonly property string helper: dotfiles + "/scripts/dotfiles"

    readonly property var places: [
        { header: "Your system" },
        { id: "system", label: "Build & update", short: "Build", icon: "deployed_code_update" },
        { id: "packages", label: "Packages", icon: "package_2" },
        { id: "sources", label: "Sources", icon: "hub" },
        { id: "options", label: "Options", icon: "tune" },
        { id: "discover", label: "Discover", icon: "explore" },
        { id: "home", label: "Home Manager", short: "Home", icon: "home" },
        { header: "Tidy up" },
        { id: "generations", label: "Generations", icon: "history" },
        { id: "unused", label: "Unused apps", short: "Unused", icon: "delete_sweep" }
    ]
    // kept across a reload (a new theme reloads the app): where you are, what's waiting, the password
    PersistentProperties {
        id: kept
        reloadableId: "nixos-app"
        property string place: app.places.find(p => p.id === Quickshell.env("NIXOS_PAGE")) ? Quickshell.env("NIXOS_PAGE") : "system"
        property string pending: "[]"       // (a JS array can't cross a reload: JSON)
        property string password: ""
    }
    property alias place: kept.place
    property alias password: kept.password
    readonly property var placeInfo: place === "search" ? { label: "Search" } : places.find(p => p.id === place) || null

    // where a search result or a card sends you: the page it opens reads `seed` (and clears it)
    property var seed: null
    function show(where, s) { seed = Object.assign({ place: where }, s || {}); place = where }
    // the sidebar's search: typing opens the results, emptying the rail's bar goes back where you
    // were (the results page's own bar, when the rail is narrow, stays: you're typing in it)
    property string query: ""
    property string before: "system"
    readonly property bool railWide: rail.expanded
    function searchFor(text) {
        query = text
        if (text !== "" && place !== "search") { before = place; place = "search" }
        else if (text === "" && place === "search" && rail.expanded) place = before
    }
    onPlaceChanged: if (place !== "search" && query !== "") { query = ""; rail.searchText = "" }
    property int aiAsks: 0              // Enter in the rail's search: the results page asks the local AI

    // what the app changed in the config since it opened: the reason to rebuild
    readonly property var pending: { try { return JSON.parse(kept.pending) } catch (e) { return [] } }
    function changed(what) { kept.pending = JSON.stringify(pending.concat([what])) }
    // a page that shows the config reloads when this ticks (after a change or a build)
    property int revision: 0
    onRevisionChanged: loadInfo()

    // this system and its flake, and what the app needs that's missing (the banner above every page)
    property var info: ({})
    function loadInfo() { call(["info"], j => { if (!j.error) app.info = j; else app.say(j.error, "error") }) }
    Component.onCompleted: loadInfo()

    // ── the helper: call(args, done) runs `omniformis nixos args…`, done(json); json.error on failure ──
    Component {
        id: callC
        Process {
            id: proc
            property var done: null
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let j
                    try { j = JSON.parse(text) } catch (e) { j = { error: (err.text || text || "The helper stopped with no answer").trim().split("\n").slice(-4).join("\n") } }
                    if (proc.done) proc.done(j)
                    proc.destroy()
                }
            }
            stderr: StdioCollector { id: err }
        }
    }
    function call(args, done) { callC.createObject(app, { command: [helper, "nixos"].concat(args), done: done || null }) }

    // ── root jobs (and Update): one at a time, their output in the job sheet ──
    property var job: null              // { what, arg, title, done }
    property var ask: null              // the job waiting on the dialog
    property bool wrongPassword: false
    readonly property bool busy: runner.running
    // a job that changes the system asks first, and you type its phrase to say yes (and the
    // password the first time): no build or deletion runs from a stray click
    readonly property var phrases: ({ switch: "rebuild", boot: "build for next boot", test: "temporary rebuild", clean: "delete old generations" })
    function start(what, arg, title, body, done) {
        const j = { what: what, arg: arg || "", title: title, body: body, done: done || null,
                    phrase: what === "rollback" ? "switch to " + arg : phrases[what] || "" }
        if (what === "update" || what === "fix") { go(j); return }      // no password: they only touch your flake
        ask = j
    }
    // taking a package out of the config: asked the same way, no password (it only edits a file)
    function removePackage(p, done) {
        ask = { title: "Remove " + p.name, phrase: "remove " + p.name,
                body: "Takes " + p.name + " out of " + p.file + ". It's uninstalled at the next rebuild; add it again to undo.",
                run: () => call(["remove", p.file, String(p.line), p.name], j => {
                    if (j.error) { say(j.error, "error"); return }
                    changed("removed " + p.name)
                    say("Took " + p.name + " out of " + p.file + ". Rebuild to uninstall it.", "ok")
                    revision++
                    if (done) done()
                }) }
    }
    function go(j) {
        job = j
        sheet.lines = []
        sheet.code = -1
        sheet.shown = true
        runner.command = [helper, "nixos", "run", j.what].concat(j.arg ? [j.arg] : [])
        runner.running = true
    }
    Process {
        id: runner
        stdinEnabled: true
        onStarted: if (app.job && ["update", "fix"].indexOf(app.job.what) < 0) write(app.password + "\n")
        stdout: SplitParser { onRead: line => sheet.add(line) }
        stderr: SplitParser { onRead: line => sheet.add(line) }
        onExited: code => {
            sheet.code = code
            Sounds.play(code === 0 ? "notify" : "wrong")
            if (code === 3) {                       // the password was wrong: ask again
                app.password = ""
                app.wrongPassword = true
                sheet.shown = false
                sheet.docked = false
                app.ask = app.job
                return
            }
            // built for good: a temporary rebuild or going back leaves the changes still to build
            if (code === 0 && ["switch", "boot"].indexOf(app.job.what) >= 0) kept.pending = "[]"
            if (code === 0 && app.job.what === "fix" && sheet.lines.some(l => l.startsWith("fixed: "))) app.changed("did what the warnings said")
            app.revision++
            if (app.job.done) app.job.done(code)
        }
    }

    IpcHandler {
        target: "nixos"
        function open(page: string): void { if (app.places.find(p => p.id === page)) app.place = page; win.visible = true }
        function close(): void { Qt.exit(0) }
    }

    property bool railOpen: true

    FloatingWindow {
        id: win
        title: "NixOS Manager"
        visible: true
        implicitWidth: 1280
        implicitHeight: 860
        minimumSize: Qt.size(640, 480)
        color: Colors.surface
        onVisibleChanged: if (!visible) Qt.exit(0)
        onClosed: Qt.exit(0)
        Component.onCompleted: app.railOpen = width >= 1200

        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit]; onActivated: Qt.exit(0) }
        Shortcut { sequences: [StandardKey.Find]; enabled: !app.ask; onActivated: rail.focusSearch() }

        RowLayout {
            // the arrows, Page Up / Page Down, Home and End (keynav.js); Tab, Enter and Space are the controls' own
            id: keysIn
            focus: true
            Keys.onPressed: e => e.accepted = Nav.keys(e, keysIn, Window.activeFocusItem)
            Window.onActiveFocusItemChanged: Nav.follow(keysIn, Window)
            anchors.fill: parent
            spacing: 0

            NavRail {
                id: rail
                Layout.fillHeight: true
                Layout.preferredWidth: implicitWidth
                model: app.places
                current: app.place
                expanded: app.railOpen && win.width >= 1000
                searchHint: "Search everything"
                onPicked: id => app.place = id
                onMenuClicked: app.railOpen = !app.railOpen
                onSearched: text => app.searchFor(text)
                onSearchAccepted: app.aiAsks++
                onSearchClicked: if (app.place !== "search") { app.before = app.place; app.place = "search" }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.rightMargin: 24
                spacing: 0

                // ── the top app bar: where you are, what's waiting to be built, close ──
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 80
                    Txt {
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleLarge"
                        text: app.placeInfo ? app.placeInfo.label : ""
                    }
                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Button {
                            // the Build page has its own Rebuild row
                            visible: app.pending.length > 0 && app.place !== "system"
                            anchors.verticalCenter: parent.verticalCenter
                            variant: "tonal"
                            icon: "deployed_code_update"
                            text: "Rebuild · " + app.pending.length + (app.pending.length === 1 ? " change" : " changes")
                            enabled: !app.busy
                            onClicked: app.start("switch", "", "Rebuild now", "Builds your config and switches to it: " + app.pending.join(", ") + ".")
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "close"
                            tip: "Close (Ctrl+W)"
                            onClicked: Qt.exit(0)
                        }
                    }
                }

                // ── what's missing: each with what to do ──
                Repeater {
                    model: (app.info.checks || []).filter(c => c.level !== "note" || app.place === "system")
                    Rectangle {
                        id: check
                        required property var modelData
                        readonly property bool bad: modelData.level === "error"
                        readonly property bool warn: modelData.level === "warn"
                        readonly property color ink: bad ? Colors.on_error_container : warn ? Colors.on_tertiary_container : Colors.on_surface
                        Layout.preferredWidth: Math.min(parent.width, 880)   // the page's column
                        Layout.alignment: Qt.AlignHCenter
                        Layout.bottomMargin: 8
                        implicitHeight: banner.implicitHeight + 32
                        radius: Look.cornerLarge
                        color: bad ? Colors.error_container : warn ? Colors.tertiary_container : Colors.surface_container_high
                        RowLayout {
                            id: banner
                            x: 16
                            y: 16
                            width: parent.width - 32
                            spacing: 16
                            SymbolIcon { Layout.alignment: Qt.AlignTop; text: check.bad ? "error" : check.warn ? "warning" : "info"; filled: true; size: 24; color: check.ink }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                Txt { Layout.fillWidth: true; role: "titleSmall"; wrapMode: Text.Wrap; text: check.modelData.title; color: check.ink }
                                Txt { Layout.fillWidth: true; role: "bodyMedium"; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: check.modelData.fix; color: check.ink; opacity: 0.85 }
                            }
                        }
                    }
                }

                // ── the page ──
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.bottomMargin: 24

                    Loader { anchors.fill: parent; active: app.place === "system"; sourceComponent: Component { SystemPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "packages"; sourceComponent: Component { PackagesPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "sources"; sourceComponent: Component { SourcesPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "options"; sourceComponent: Component { OptionsPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "discover"; sourceComponent: Component { DiscoverPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "home"; sourceComponent: Component { HomePage {} } }
                    Loader { anchors.fill: parent; active: app.place === "generations"; sourceComponent: Component { GenerationsPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "unused"; sourceComponent: Component { UnusedPage {} } }
                    Loader { anchors.fill: parent; active: app.place === "search"; sourceComponent: Component { SearchPage {} } }

                    JobSheet { id: sheet; z: 10; anchors.fill: parent }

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

        AskDialog { anchors.fill: parent; z: 30 }
    }
    function say(text, kind) { snack.show(text, kind) }
}
