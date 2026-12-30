//@ pragma AppId dotfiles.settings
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "schema.js" as S
import "keynav.js" as Nav

// Settings: the dotfiles' settings app, Material 3 Expressive to the token. A navigation rail of
// places (Hyprland, the shells, ...), each with its tabs (its settings, its motion), in one
// window every shell opens. It runs on its own (scripts/settings starts it), so nothing here can
// stop a shell.
//
//   scripts/settings [place[/tab]]                 open it there, e.g. dial-e/motion
//   scripts/motion [hyprland | dial-e | ...]       the same, at a Motion tab
//   qs ipc -p <this folder> call settings open <place[/tab]>     once it runs
//   MOTION_DRY=1 …                                 send and write nothing (tests)
//
// The sidebar's search looks through every page at once, as NixOS Manager's does; the one in the
// top bar narrows the page you're on.
ShellRoot {
    id: app
    // Puffy's own identity, so its Quick page here shares its QSettings (~/.config/boing/quickshell.conf)
    Component.onCompleted: { Qt.application.name = "quickshell"; Qt.application.organization = "boing"; Qt.application.domain = "boing.quickshell" }

    // ── the places and their tabs ──
    readonly property var places: [
        { header: "Desktop" },
        { id: "hyprland", label: "Hyprland", icon: "desktop_windows", tabs: [{ id: "settings", label: "Settings" }, { id: "animations", label: "Animations" }] },
        { id: "shortcuts", label: "Shortcuts", icon: "keyboard", tabs: [{ id: "settings", label: "Shortcuts" }] },
        { id: "theme", label: "Theme", icon: "palette", tabs: [{ id: "scheme", label: "Scheme" }] },
        { header: "Shells" },
        { id: "shells", label: "All shells", icon: "swap_horiz", tabs: [{ id: "settings", label: "Settings" }, { id: "presets", label: "Presets" }, { id: "time", label: "Screen time" }, { id: "chats", label: "Chats" }] },
        { id: "widgets", label: "Widgets", icon: "widgets", tabs: [{ id: "settings", label: "Settings" }] },
        { id: "dial-e", label: "Dial-E", icon: "radio_button_checked", tabs: [{ id: "settings", label: "Settings" }, { id: "motion", label: "Motion" }] },
        { id: "puffy", label: "Puffy", icon: Shells.rework.indexOf("puffy") >= 0 ? "construction" : "cloud", tabs: [{ id: "settings", label: "Settings" }, { id: "motion", label: "Motion" }] },
        { id: "droplet", label: "Droplet", icon: "water_drop", tabs: [{ id: "settings", label: "Settings" }, { id: "motion", label: "Motion" }] },
        { id: "spotlight", label: "Spotlight", icon: "search", tabs: [{ id: "settings", label: "Settings" }, { id: "motion", label: "Motion" }] },
        { header: "System" },
        { id: "wifi", label: "Wi-Fi", icon: "wifi", tabs: [{ id: "settings", label: "Networks" }] },
        { id: "bluetooth", label: "Bluetooth", icon: "bluetooth", tabs: [{ id: "settings", label: "Devices" }] },
        { id: "tasks", label: "Task manager", short: "Tasks", icon: "monitor_heart", tabs: [{ id: "settings", label: "Processes" }] },
        { id: "about", label: "Computer", icon: "computer", tabs: [{ id: "about", label: "This computer" }] },
        { header: "Apps" },
        { id: "guide", label: "Guide", icon: "menu_book", tabs: [{ id: "settings", label: "Settings" }] },
        { id: "terminal", label: "Terminal", icon: "terminal", app: "terminal", tabs: [{ id: "settings", label: "Settings" }] },
        { id: "visualizer", label: "Visualizer", icon: "graphic_eq", app: "visualizer", tabs: [{ id: "settings", label: "Settings" }] },
        { id: "monitor", label: "Monitor", icon: "monitoring", app: "monitor", tabs: [{ id: "settings", label: "Settings" }] },
        { id: "fetch", label: "Fetch", icon: "info", app: "fetch", tabs: [{ id: "settings", label: "Settings" }] },
        { id: "prompt", label: "Prompt", icon: "chevron_right", app: "prompt", tabs: [{ id: "settings", label: "Settings" }] }
    ]
    function placeOf(id) { return places.find(p => p.id === id) || null }

    // where you are, kept across a reload
    PersistentProperties {
        id: kept
        reloadableId: "settings-place"
        property string place: { const p = String(Quickshell.env("SETTINGS_PAGE") || Quickshell.env("MOTION_PAGE") || "").split("/")[0]; return app.placeOf(p) ? p : "hyprland" }
        // (a JS object can't cross a reload: the tabs as JSON)
        property string tabs: "{}"
        // the first start goes where it was asked to; a reload stays where you were
        onLoaded: app.go(Quickshell.env("SETTINGS_PAGE") || (Quickshell.env("MOTION_PAGE") ? (Quickshell.env("MOTION_PAGE") === "hyprland" ? "hyprland/animations" : Quickshell.env("MOTION_PAGE") + "/motion") : ""))
    }
    property alias place: kept.place
    readonly property var tabOf: { try { return JSON.parse(kept.tabs) } catch (e) { return {} } }    // the tab last open in each place
    readonly property var placeInfo: placeOf(place)
    readonly property string tab: { const t = tabOf[place]; return t || (placeInfo && placeInfo.tabs.length ? placeInfo.tabs[0].id : "") }
    readonly property string page: place + "/" + tab

    // "dial-e/motion", "hyprland" (its first tab), or the Motion editor's old names; words after
    // the tab narrow the page to them ("shells/settings/Reduce motion")
    function go(where) {
        let w = String(where || "")
        if (["dial-e", "puffy", "droplet", "spotlight"].indexOf(w) >= 0 && Quickshell.env("MOTION_PAGE") === w) w += "/motion"
        const parts = w.split("/"), p = placeOf(parts[0])
        if (!p) return
        place = p.id
        if (parts[1] && p.tabs.find(t => t.id === parts[1])) { const m = Object.assign({}, tabOf); m[p.id] = parts[1]; kept.tabs = JSON.stringify(m) }
        const words = parts.slice(2).join("/")
        if (words) Qt.callLater(() => search.text = words)      // (a new place empties the search first)
    }
    function pickTab(id) { const m = Object.assign({}, tabOf); m[place] = id; kept.tabs = JSON.stringify(m) }
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/settings\/?$/, "")
    // the search box narrows the settings page you're on
    property string query: ""
    onPlaceChanged: { query = ""; if (place !== "search") { rest.stop(); find = ""; rail.searchText = "" } }
    readonly property bool searchable: tab === "settings" || (place === "search" && !rail.expanded)

    // ── search everything ── typing opens the results, emptying the rail's bar goes back where you
    // were (with the rail narrow the bar is the top one, and stays: you're typing in it)
    property string find: ""
    property string before: "hyprland"
    Timer { id: rest; interval: 150; property string text: ""; onTriggered: app.find = text }   // (once typing rests: the rows are made anew)
    function searchFor(text) {
        rest.text = text
        rest.restart()
        if (text !== "" && place !== "search") { before = place; place = "search" }
        else if (text === "" && place === "search" && rail.expanded) place = before
    }
    // every page, shortcut and setting as one list: a setting changes right there (its id carries
    // whose it is), a page or a shortcut opens
    function sourceOf(at) {
        return { hyprland: hyprSrc, shells: commonSrc, "dial-e": dialSrc, puffy: puffySrc, widgets: puffySrc, droplet: dropletSrc, spotlight: spotlightSrc, guide: guideSrc }[at]
            || apps.itemAt(apps.model.findIndex(p => p.id === at)).src
    }
    readonly property var everything: {
        if (place !== "search") return []
        const out = []
        for (const p of places) for (const t of p.tabs || [])
            out.push({ id: "|" + p.id + "/" + t.id, type: "link", group: "Pages", label: p.label + (p.tabs.length > 1 ? "  ·  " + t.label : "") })
        for (const b of keysPage.item?.items ?? [])
            out.push({ id: "|shortcuts/settings/" + b.description, type: "link", group: "Shortcuts", label: b.description, help: b.category + "  ·  " + (keysPage.item.chips(b.value).join(" + ") || "Off") })
        const add = (at, list) => {
            const name = placeOf(at).label
            for (const i of list) out.push(Object.assign({}, i, { id: at + "|" + i.id, needs: i.needs && at + "|" + i.needs, group: i.group === name ? name : name + "  ·  " + i.group }))
        }
        add("hyprland", hyprSrc.items)
        // (parts of the Computer page: no settings of a list)
        for (const l of [["Screen scale", "How big everything on the screen is drawn"], ["Storage", "The free space on each drive"]])
            out.push({ id: "|about/about", type: "link", group: "Computer", label: l[0], help: l[1] })
        add("shells", commonSrc.items)
        // (kept with Puffy's, but every shell's)
        for (const i of overviewItems) out.push(Object.assign({}, i, { id: "puffy|" + i.id, group: "All shells  ·  " + i.group }))
        add("widgets", puffySrc.items.filter(i => i.widget))
        add("dial-e", dialSrc.items)
        add("puffy", puffySrc.items.filter(i => !i.widget && !i.common))
        add("droplet", dropletSrc.items)
        add("spotlight", spotlightSrc.items)
        add("guide", guideSrc.items)
        for (const p of apps.model) add(p.id, sourceOf(p.id).items)
        return out
    }
    readonly property var overviewItems: puffySrc.items.filter(i => i.common)
    function useResult(id, value) {
        const cut = id.indexOf("|"), key = id.slice(cut + 1)
        if (cut > 0) { sourceOf(id.slice(0, cut)).set(key, value); return }
        go(key)
    }

    // ── where each place's settings come from ──
    readonly property string omni: 'bin="$HOME/.local/bin/omniformis"; [ -x "$bin" ] || bin=omniformis; exec "$bin" "$@"'
    CommandSettings {
        id: hyprSrc
        listArgs: ["sh", "-c", app.omni, "sh", "hypr", "list", "--json"]
        parse: j => S.hyprItems(j)
        setArgs: (id, v) => ["sh", "-c", app.omni, "sh", "hypr", "set", id, v]
        unavailable: "Couldn't read Hyprland's settings (omniformis hypr list)"
        onFailed: t => snack.show(t, "error")
    }
    CommandSettings {
        id: puffySrc
        listArgs: ["sh", "-c", app.omni, "sh", "qs", "list", "--json"]
        parse: j => S.puffyItems(j)
        setArgs: (id, v) => ["sh", "-c", app.omni, "sh", "qs", "set", id, v]
        unavailable: "Couldn't read Puffy's settings (omniformis qs list)"
        onFailed: t => snack.show(t, "error")
    }
    DialSettings { id: dialSrc; onFailed: t => snack.show(t, "error") }
    DropletSettings { id: dropletSrc; onFailed: t => snack.show(t, "error") }
    SpotlightSettings { id: spotlightSrc; onFailed: t => snack.show(t, "error") }
    CommonSettings { id: commonSrc; onFailed: t => snack.show(t, "error"); onGo: where => app.go(where) }
    GuideSettings { id: guideSrc; onFailed: t => snack.show(t, "error"); onGo: where => app.go(where) }

    IpcHandler {
        target: "settings"
        function open(where: string): void { app.go(where); win.visible = true }
        // open Hyprland's animations at one of its leaves, e.g. windowsIn
        function leaf(name: string): void { Hypr.select(name); app.go("hyprland/animations"); win.visible = true }
        function close(): void { Qt.exit(0) }
    }
    // the Motion editor's IPC, for anything that still calls it
    IpcHandler {
        target: "motion"
        function open(page: string): void { app.go(page === "hyprland" || page === "" ? "hyprland/animations" : page + "/motion"); win.visible = true }
        function leaf(name: string): void { Hypr.select(name); app.go("hyprland/animations"); win.visible = true }
        function close(): void { Qt.exit(0) }
    }

    property bool railOpen: true

    FloatingWindow {
        id: win
        title: "Settings"
        visible: true
        implicitWidth: 1440
        implicitHeight: 900
        // as small as a phone held sideways: the pages fold (M3's adaptive layouts)
        minimumSize: Qt.size(640, 480)
        color: Colors.surface
        // closing the window ends the app (Qt.quit has no receiver in Quickshell)
        onVisibleChanged: if (!visible) Qt.exit(0)
        onClosed: Qt.exit(0)
        // M3's adaptive rail: expanded only where the pages still have room beside it
        Component.onCompleted: app.railOpen = width >= 1500

        Shortcut { sequences: [StandardKey.Undo]; enabled: app.page === "hyprland/animations"; onActivated: Hypr.undo() }
        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit]; onActivated: Qt.exit(0) }

        Shortcut { sequences: [StandardKey.Find]; onActivated: app.searchable ? search.focusInput() : rail.focusSearch() }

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
                // expanded only where the pages still have room beside it
                expanded: app.railOpen && win.width >= 1000
                searchHint: "Search everything"
                onPicked: id => app.place = id
                onMenuClicked: app.railOpen = !app.railOpen
                onSearched: text => app.searchFor(text)
                onSearchClicked: { if (app.place !== "search") { app.before = app.place; app.place = "search" } search.focusInput() }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.rightMargin: 24
                spacing: 0

                // ── the top app bar: where you are, what's happening, close ──
                Item {
                    Layout.fillWidth: true
                    implicitHeight: 80
                    Txt {
                        anchors.left: parent.left
                        anchors.leftMargin: 4
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleLarge"
                        text: app.placeInfo ? app.placeInfo.label + (Shells.running === app.place ? "  ·  running" : "") : "Search"
                    }
                    SearchBar {
                        id: search
                        visible: app.searchable
                        anchors.right: actions.left
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(360, parent.width * 0.4)
                        placeholder: app.place === "search" ? "Search everything" : width < 320 ? "Search" : app.place === "shortcuts" ? "Search the shortcuts" : "Search in " + (app.placeInfo ? app.placeInfo.label : "")
                        onTextChanged: app.place === "search" ? app.searchFor(text) : app.query = text
                        Connections { target: app; function onPlaceChanged() { search.text = "" } }
                    }
                    Row {
                        id: actions
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        // the Hyprland page saves as you go: say where that is
                        Row {
                            readonly property bool show: app.page === "hyprland/animations" && Hypr.status !== "" && (Hypr.statusKind === "ok" || Hypr.statusKind === "busy")
                            visible: show
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            rightPadding: 8
                            SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: Hypr.statusKind === "busy" ? "sync" : "check_circle"; size: 20; color: Colors.on_surface_variant }
                            Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: Hypr.status; color: Colors.on_surface_variant }
                        }
                        IconButton {
                            visible: app.page === "hyprland/animations"
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "undo"
                            tip: "Undo (Ctrl+Z)"
                            enabled: Hypr.undoStack.length > 0
                            onClicked: Hypr.undo()
                        }
                        IconButton {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "close"
                            tip: "Close (Ctrl+W)"
                            onClicked: Qt.exit(0)
                        }
                    }
                }

                Tabs {
                    visible: !!app.placeInfo && app.placeInfo.tabs.length > 1
                    Layout.fillWidth: true
                    model: app.placeInfo ? app.placeInfo.tabs : []
                    current: app.tab
                    onPicked: id => app.pickTab(id)
                }

                // ── the page ──
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.topMargin: 8
                    Layout.bottomMargin: 24

                    // every page is made only while it's open: all of them at once took 700 MB
                    Txt {
                        visible: app.page === "hyprland/animations" && !Hypr.ready
                        anchors.centerIn: parent
                        role: "bodyLarge"
                        text: Hypr.loadError || "Reading Hyprland's animations…"
                        color: Hypr.loadError ? Colors.error : Colors.on_surface_variant
                    }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "hyprland/animations" && Hypr.ready; sourceComponent: Component { HyprPage {} } }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "hyprland/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: hyprSrc.items; error: hyprSrc.error; loading: hyprSrc.loading; query: app.query
                                note: "Saved in hypr/modules/variables.lua. Hyprland reloads with each change."
                                onChanged: (id, v) => hyprSrc.set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.place === "search"
                        sourceComponent: Component {
                            SettingsList {
                                results: true
                                items: app.everything
                                query: app.find
                                onChanged: (id, v) => app.useResult(id, v)
                            }
                        }
                    }
                    Loader {
                        id: keysPage
                        anchors.fill: parent
                        active: app.page === "shortcuts/settings" || app.place === "search"
                        visible: app.page === "shortcuts/settings"
                        sourceComponent: Component {
                            ShortcutsPage {
                                omni: app.omni
                                query: app.query
                                onFailed: t => snack.show(t, "error")
                            }
                        }
                    }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "theme/scheme"; sourceComponent: Component { ThemePage { onFailed: t => snack.show(t, "error") } } }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "dial-e/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: dialSrc.items; error: dialSrc.error; loading: dialSrc.loading; query: app.query
                                note: "Dial-E's settings, its presets and every Advanced one, saved in its own files: they change here whichever shell runs, and at once in a running Dial-E."
                                onChanged: (id, v) => dialSrc.set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "puffy/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: puffySrc.items.filter(i => !i.widget && !i.common); error: puffySrc.error; loading: puffySrc.loading; query: app.query
                                note: (Shells.rework.indexOf("puffy") >= 0 ? "Puffy is being reworked: expect rough edges. " : "")
                                    + "Saved in puffy/theme/variables.js. Puffy picks each change up as it's written. The desktop widgets have a page of their own (Widgets); only their corners, letters and inner colours follow the Theme group here."
                                onChanged: (id, v) => puffySrc.set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "widgets/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: puffySrc.items.filter(i => i.widget); error: puffySrc.error; loading: puffySrc.loading; query: app.query
                                note: "The desktop widgets, the same in every shell: switch each on and style it here. To move them, right-click the wallpaper and pick Edit layout; each stays there whichever shell runs. Solid, translucent or liquid glass: All shells → Widget style."
                                onChanged: (id, v) => puffySrc.set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "shells/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: commonSrc.items.concat(app.overviewItems); error: commonSrc.error; query: app.query
                                note: "What every shell shares: which one runs, its notifications, AI, font and music, and the sound. Each change takes at once, in whichever shell runs, and stays when you switch."
                                onChanged: (id, v) => (app.overviewItems.some(i => i.id === id) ? puffySrc : commonSrc).set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "droplet/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: dropletSrc.items; error: dropletSrc.error; query: app.query
                                note: "Droplet's own: they change at once. What every shell shares is on the All shells page."
                                onChanged: (id, v) => dropletSrc.set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "spotlight/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: spotlightSrc.items; error: spotlightSrc.error; query: app.query
                                note: "Spotlight's own: they change at once. What every shell shares is on the All shells page."
                                onChanged: (id, v) => spotlightSrc.set(id, v)
                            }
                        }
                    }
                    Loader {
                        anchors.fill: parent
                        active: app.page === "guide/settings"
                        sourceComponent: Component {
                            SettingsList {
                                items: guideSrc.items; query: app.query
                                note: "The app that explains OmniFormis: what's in it, every shortcut and setting, and how each part works."
                                onChanged: (id, v) => guideSrc.set(id, v)
                            }
                        }
                    }
                    // the apps: each one's settings in its own config file
                    Repeater {
                        id: apps
                        model: app.places.filter(p => !!p.app)
                        Item {
                            id: appPage
                            required property var modelData
                            readonly property alias src: fileSrc
                            anchors.fill: parent
                            visible: app.page === modelData.id + "/settings"
                            FileSettings { id: fileSrc; app: appPage.modelData.app; onFailed: t => snack.show(t, "error") }
                            Loader {
                                anchors.fill: parent
                                active: app.page === appPage.modelData.id + "/settings"
                                sourceComponent: Component {
                                    SettingsList {
                                        items: fileSrc.items; error: fileSrc.error; query: app.query
                                        note: "Saved in " + fileSrc.info.file + ". " + fileSrc.info.note
                                        onChanged: (id, v) => fileSrc.set(id, v)
                                    }
                                }
                            }
                        }
                    }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "wifi/settings"; sourceComponent: Component { WifiPage { query: app.query } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "bluetooth/settings"; sourceComponent: Component { BluetoothPage { query: app.query } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "tasks/settings"; sourceComponent: Component { TasksPage { query: app.query; onFailed: t => snack.show(t, "error") } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "about/about"; sourceComponent: Component { AboutPage {} } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "shells/presets"; sourceComponent: Component { PresetsPage { onFailed: t => snack.show(t, "error") } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "shells/time"; sourceComponent: Component { ScreenTimePage {} } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "shells/chats"; sourceComponent: Component { ChatsPage { onFailed: t => snack.show(t, "error"); onSaid: t => snack.show(t, "note") } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "dial-e/motion"; sourceComponent: Component { ShellPage { shell: "dial-e" } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "puffy/motion"; sourceComponent: Component { ShellPage { shell: "puffy" } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "droplet/motion"; sourceComponent: Component { ShellPage { shell: "droplet" } } }
                    Loader { anchors.fill: parent; asynchronous: true; active: app.page === "spotlight/motion"; sourceComponent: Component { ShellPage { shell: "spotlight" } } }

                    // what just happened: errors, notes, and what Apply did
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

        Connections {
            target: Hypr
            function onStatusChanged() { if (Hypr.statusKind === "error" || Hypr.statusKind === "note") snack.show(Hypr.status, Hypr.statusKind) }
            function onLoadErrorChanged() { if (Hypr.loadError) snack.show(Hypr.loadError, "error") }
        }
        Connections {
            target: Shells
            function onStatusChanged() { snack.show(Shells.status, Shells.statusKind) }
        }
    }

    // ── what "Try it on the desktop" opens: a window, or a layer like a bar ──
    FloatingWindow {
        id: testWin
        title: Hypr.testTitle
        visible: false
        implicitWidth: 440
        implicitHeight: 280
        color: Colors.primary_container
        Column {
            anchors.centerIn: parent
            spacing: 8
            SymbolIcon { anchors.horizontalCenter: parent.horizontalCenter; text: "animation"; size: 40; color: Colors.on_primary_container; filled: true }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleLarge"; text: "Motion test"; color: Colors.on_primary_container }
        }
        Timer { id: testWinTimer; onTriggered: testWin.visible = false }
    }
    PanelWindow {
        id: testLayer
        visible: false
        anchors.top: true
        anchors.left: true
        anchors.right: true
        margins.top: 12
        margins.left: 200
        margins.right: 200
        implicitHeight: 72
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "motion-test"
        WlrLayershell.layer: WlrLayer.Top
        color: "transparent"
        Rectangle {
            anchors.fill: parent
            radius: Look.cornerExtraLarge
            color: Colors.tertiary_container
            Txt { anchors.centerIn: parent; role: "titleMedium"; text: "Motion test layer"; color: Colors.on_tertiary_container }
        }
        Timer { id: testLayerTimer; onTriggered: testLayer.visible = false }
    }
    Connections {
        target: Hypr
        function onTestWindow(ms) { testWin.visible = true; testWinTimer.interval = ms; testWinTimer.restart() }
        function onTestLayer(ms) { testLayer.visible = true; testLayerTimer.interval = ms; testLayerTimer.restart() }
    }
}
