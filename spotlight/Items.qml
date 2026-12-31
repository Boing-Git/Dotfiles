pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import Quickshell.Services.UPower
import "dial-e" as DialE
import "puffy/theme" as PuffyLook

// Everything the bar can show, as one list in the order it scrolls by: your apps, then settings, controls and
// wallpapers. Add one to a list below and it can be scrolled to, searched and used.
//
//   key     what it is, whatever its name says now
//   name, icon (a Material Symbol) or image (a picture's address)
//   type    App, Setting, Control or Wallpaper: the third piece, and the shape behind the icon
//   words   what else it's called, for the search
//   mode    what the search field turns into: "text" (nothing: it stays the field), "slider", "toggle", "panel"
//   state   () → the third piece's second line: "40%", "Home", "Open"
//   mark    () → the small symbol beside that line (Bar.qml has one for what goes on and off, opens or is put up)
//   look    () → { name, icon, image } as they are now, when they change
//   run     () → what Enter or a click does; `doing`: what the third piece says as it does
//   value, set, muted, mute          a slider's level (0..1)
//   on, flip                         a toggle, or the switch at the top of a list
//   sides                            a toggle's two: [[icon, word] off, [icon, word] on]
//   rows    () → a list's rows: { key, title, note, icon, image, on, act, more, ask, sure }
//             ratio   the image is a picture, that wide for its height: shown whole (photo: it may be one, its own shape says)
//             act   what picking it does (`go: true`: it takes you somewhere, so the bar goes)
//             more  { icon, label, act, sure }: the small button at its end (the Delete key)
//             sure  pressed once it asks, pressed twice it does it: the words it asks with
//             ask   a password is being typed for it; `give(text)` takes it, `giveUp()` leaves it
//   tiles   how many side by side, when its rows are tiles (Tiles.qml) and not a list
//   none    () → { icon, text }: what an empty list says
//   view    a panel of its own instead of rows: "media", "ask"
Singleton {
    id: root

    // the bar is open, and the key of what it's on: networks and devices are only looked for while theirs shows
    property bool open: false
    property string seen: ""

    function script(name) { return Quickshell.shellDir + "/../scripts/" + name }
    function run(cmd) { Quickshell.execDetached(cmd) }
    function percent(v) { return Math.round(v * 100) + "%" }

    readonly property var types: ["App", "Setting", "Control", "Wallpaper"]
    readonly property var list: apps.concat(settings, controls, wallpapers)
    function indexOf(key) { return list.findIndex(i => i.key === key) }
    function firstOf(type) { return list.findIndex(i => i.type === type) }

    // (the apps' order and the wallpapers are there for the first time it opens, too)
    Component.onCompleted: { timeAsker.running = true; wallLister.running = true; wallAsker.running = true }
    // read as the bar opens: what may have changed meanwhile
    onOpenChanged: {
        if (!open) return
        if (screenTime) usageReader.running = true
        else if (!timeAsked) timeAsker.running = true
        clipLister.running = true
        wallLister.running = true
        wallAsker.running = true
        if (Shared.automations) autoLister.running = true
        DialE.Brightness.level.refresh()
    }

    // ═══════════════════════════════════ apps ═══════════════════════════════════
    // the ones you use most this week first (screen time, when it's on), then by name
    readonly property var apps: {
        const used = {}
        for (const d of usage.days || []) for (const c in d.apps) {
            const e = DesktopEntries.heuristicLookup(c)
            if (e) used[e.id] = (used[e.id] || 0) + d.apps[c]
        }
        return DesktopEntries.applications.values.filter(e => !e.noDisplay)
            .sort((a, b) => ((used[b.id] || 0) - (used[a.id] || 0)) || a.name.localeCompare(b.name))
            .map(e => ({ key: "app:" + e.id, name: e.name, icon: "apps", image: Quickshell.iconPath(e.icon, true), type: "App", mode: "text",
                words: [e.genericName || "", (e.keywords || []).join(" ")].join(" "),
                state: () => "Open", doing: "Opening…", run: () => e.execute() }))
    }

    // how long each app had you, from the tracker every shell shares
    property bool screenTime: false
    property bool timeAsked: false
    property var usage: ({ days: [] })
    Process {
        id: timeAsker
        command: [root.script("dotfiles"), "screentime", "status"]
        stdout: StdioCollector { onStreamFinished: { root.timeAsked = true; root.screenTime = text.trim() !== "off"; if (root.screenTime) usageReader.running = true } }
    }
    Process {
        id: usageReader
        command: [root.script("dotfiles"), "screentime", "json", "7"]
        // (only a new answer: the list is made again from it, and an open bar mustn't shuffle for nothing)
        property string was: ""
        stdout: StdioCollector { onStreamFinished: { if (text !== usageReader.was) try { root.usage = JSON.parse(text); usageReader.was = text } catch (e) {} } }
    }
    function pretty(s) {
        const m = Math.floor(s / 60)
        return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m >= 1 ? m + " min" : s > 0 ? "Under a minute" : "0 min"
    }

    // ═════════════════════════════════ settings ═════════════════════════════════
    readonly property bool hasWifi: !!wifi.device
    readonly property bool hasBluetooth: !!Bluetooth.defaultAdapter
    readonly property bool hasBattery: !!UPower.displayDevice && UPower.displayDevice.isLaptopBattery

    readonly property var settings: [
        { key: "volume", name: "Volume", icon: "volume_up", type: "Setting", mode: "slider", words: "sound loud audio speaker mute",
          look: () => ({ icon: volumeIcon }), state: () => muted ? "Muted" : percent(level),
          value: () => level, set: setVolume, muted: () => muted, mute: toggleMute },
        { key: "brightness", name: "Brightness", icon: "brightness_6", type: "Setting", mode: "slider", words: "screen light backlight dim monitor",
          state: () => percent(bright), value: () => bright, set: setBrightness },
        { key: "wifi", name: "Wi\u2011Fi", icon: "wifi", type: "Setting", mode: "panel", words: "internet network wireless wlan",
          look: () => ({ icon: hasWifi && wifi.on ? "wifi" : "wifi_off" }),
          state: () => !hasWifi ? "No adapter" : !wifi.on ? "Off" : wifi.current ? (Shared.filming ? "Connected" : wifi.current.name) : "On",
          on: hasWifi ? () => wifi.on : undefined, flip: () => { Networking.wifiEnabled = !Networking.wifiEnabled },
          none: () => !hasWifi ? { icon: "wifi_off", text: "This computer has no Wi\u2011Fi adapter" }
              : !wifi.on ? { icon: "wifi_off", text: "Turn on Wi\u2011Fi to see networks" } : { icon: "wifi_find", text: "Looking for networks…" },
          mark: () => !hasWifi ? "block" : !wifi.on ? "close" : wifi.current ? "link" : "check",
          rows: () => wifi.networks.map(networkRow) },
        { key: "bluetooth", name: "Bluetooth", icon: "bluetooth", type: "Setting", mode: "panel", words: "pair devices headphones wireless",
          look: () => ({ icon: bt.on ? "bluetooth" : "bluetooth_disabled" }),
          state: () => { const d = bt.mine.find(d => d.connected); return !hasBluetooth ? "No adapter" : !bt.on ? "Off" : d ? (Shared.filming ? "Connected" : d.name) : "On" },
          on: hasBluetooth ? () => bt.on : undefined, flip: () => { bt.adapter.enabled = !bt.adapter.enabled },
          none: () => !hasBluetooth ? { icon: "bluetooth_disabled", text: "This computer has no Bluetooth adapter" }
              : !bt.on ? { icon: "bluetooth_disabled", text: "Turn on Bluetooth to see devices" } : { icon: "bluetooth_searching", text: "Looking for devices…" },
          mark: () => !hasBluetooth ? "block" : !bt.on ? "close" : bt.mine.some(d => d.connected) ? "link" : "check",
          rows: () => bt.on ? bt.mine.concat(bt.found).map(deviceRow) : [] },
        { key: "output", name: "Sound output", icon: "speaker", type: "Setting", mode: "panel", words: "sound out audio device speakers headphones hdmi",
          state: () => sink && !Shared.filming ? nameOf(sink) : "", none: () => ({ icon: "volume_off", text: "Nothing here can play sound" }),
          look: () => ({ icon: sink ? outputIcon(sink) : "speaker" }), mark: () => sink && !Shared.filming ? "check" : "",
          rows: () => outputs.map(n => ({ key: n.name, title: nameOf(n), icon: outputIcon(n), on: n === sink, note: n === sink ? "In use" : "",
              act: () => { Pipewire.preferredDefaultAudioSink = n } })) },
        { key: "microphone", name: "Microphone", icon: "mic", type: "Setting", mode: "panel", words: "mic input record voice mute",
          look: () => ({ icon: micMuted ? "mic_off" : "mic" }), state: () => inputs.length === 0 ? "None" : micMuted ? "Muted" : "On",
          on: source && inputs.length > 0 ? () => !micMuted : undefined, flip: () => { if (source && source.audio) source.audio.muted = !source.audio.muted },
          none: () => ({ icon: "mic_off", text: "No microphone is plugged in" }),
          rows: () => inputs.map(n => ({ key: n.name, title: nameOf(n), icon: "mic", on: n === source, note: n === source ? "In use" : "",
              act: () => { Pipewire.preferredDefaultAudioSource = n } })) },
        { key: "dark", name: "Dark mode", icon: "dark_mode", type: "Setting", mode: "toggle", words: "theme night light colours",
          look: () => ({ icon: Colors.mode === "dark" ? "dark_mode" : "light_mode" }),
          sides: [["light_mode", "Light"], ["dark_mode", "Dark"]],
          on: () => Colors.mode === "dark", flip: () => Colors.setMode(Colors.mode === "dark" ? "light" : "dark") },
        { key: "fit", name: "Wallpaper fit", icon: "fit_screen", type: "Setting", mode: "toggle", words: "crop whole fill ratio background picture stretch",
          look: () => ({ icon: PuffyLook.Looks.fit === "crop" ? "crop" : "fit_screen" }),
          sides: [["fit_screen", "Whole"], ["crop", "Crop"]],
          state: () => PuffyLook.Looks.fit === "crop" ? "Cropped" : "Whole", mark: () => "check",
          on: () => PuffyLook.Looks.fit === "crop", flip: () => PuffyLook.Looks.setFit(PuffyLook.Looks.fit === "crop" ? "whole" : "crop") },
        { key: "settings", name: "All settings", icon: "settings", type: "Setting", mode: "text", words: "preferences options hyprland shortcuts keyboard configure",
          state: () => "Open", doing: "Opening…", run: () => run([script("settings"), "spotlight"]) }
    ]

    // ═════════════════════════════════ controls ═════════════════════════════════
    readonly property var controls: [
        { key: "media", name: "Now playing", icon: "music_note", type: "Control", mode: "panel", view: "media", words: "music song media player pause next cover spotify",
          mark: () => !player ? "music_off" : player.isPlaying ? "play_arrow" : "pause",
          state: () => !player ? "Nothing" : player.isPlaying ? "Playing" : "Paused" },
        { key: "notifications", name: "Notifications", icon: "notifications", type: "Control", mode: "panel", words: "messages alerts",
          look: () => ({ icon: DialE.Notifs.unseen > 0 ? "notifications_unread" : Shared.dnd ? "notifications_paused" : "notifications" }),
          state: () => DialE.Notifs.count === 0 ? "None" : DialE.Notifs.count + " waiting", mark: () => DialE.Notifs.count === 0 ? "done_all" : "mark_chat_unread",
          none: () => ({ icon: "notifications_off", text: Shared.dnd ? "Nothing waiting. Do not disturb is on" : "You're all caught up" }),
          rows: () => DialE.Notifs.list.map(notifyRow).concat(DialE.Notifs.count > 1
              ? [{ key: "clear", title: "Clear all", icon: "clear_all", act: () => DialE.Notifs.dismissAll(), sound: "away" }] : []) },
        { key: "dnd", name: "Do not disturb", icon: "do_not_disturb_on", type: "Control", mode: "toggle", words: "focus dnd quiet silence notifications",
          look: () => ({ icon: Shared.dnd ? "do_not_disturb_on" : "do_not_disturb_off" }), 
          sides: [["notifications_active", "Ring"], ["do_not_disturb_on", "Quiet"]], on: () => Shared.dnd, flip: () => Shared.set("dnd", !Shared.dnd) },
        Shared.assistant ? { key: "ask", name: "Ask the AI", icon: "auto_awesome", type: "Control", mode: "panel", view: "ask", words: "assistant help question chat change",
          state: () => "On this PC", mark: () => "computer" } : null,
        { key: "windows", name: "Windows", icon: "select_window", type: "Control", mode: "panel", words: "open switch close task",
          state: () => { const n = ToplevelManager.toplevels.values.length; return n === 0 ? "None" : n + " open" }, mark: () => "web_asset", tiles: 2, none: () => ({ icon: "web_asset_off", text: "No windows are open" }),
          rows: () => ToplevelManager.toplevels.values.map((w, i) => {
              const e = DesktopEntries.heuristicLookup(w.appId)
              return { key: "w" + ids.of(w), title: w.title || w.appId, note: e ? e.name : w.appId, icon: "web_asset", image: e ? Quickshell.iconPath(e.icon, true) : "", on: w.activated, window: w,
                  act: () => w.activate(), go: true, more: { icon: "close", label: "Close the window", act: () => w.close() } }
          }) },
        { key: "workspaces", name: "Workspaces", icon: "space_dashboard", type: "Control", mode: "panel", words: "desktop go",
          state: () => "On " + here, mark: () => "location_on", tiles: 4,
          rows: () => [1, 2, 3, 4, 5, 6, 7, 8].map(i => {
              const ws = Hyprland.workspaces.values.find(w => w.id === i), n = ws ? ws.toplevels.values.length : 0
              // (its apps, each once, four at most)
              const apps = ws ? ws.toplevels.values.map(t => t.wayland ? DesktopEntries.heuristicLookup(t.wayland.appId) : null).filter((e, k, all) => e && all.indexOf(e) === k).slice(0, 4) : []
              return { key: "ws" + i, title: "Workspace " + i, say: i === here ? "Here" : n === 0 ? "Empty" : n + (n === 1 ? " window" : " windows"), icon: "counter_" + i, on: i === here, apps: apps.map(e => Quickshell.iconPath(e.icon, true)),
                  act: () => Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = ${i} })` : `workspace ${i}`), go: true }
          }) },
        { key: "clipboard", name: "Clipboard", icon: "content_paste", type: "Control", mode: "panel", words: "copy paste history",
          state: () => copies.length === 0 ? "Empty" : "Copied", mark: () => copies.length === 0 ? "" : "content_copy", none: () => ({ icon: "content_paste_off", text: "Nothing copied yet" }),
          rows: () => copies.map(c => ({ key: c.id, title: c.text === "" ? "Picture" : c.text, note: c.note || "Copy it again", icon: c.text === "" ? "image" : "notes", image: c.art, ratio: c.ratio,
              act: () => run(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", c.id]), go: true,
              more: { icon: "close", label: "Forget it", act: () => forget(c) } })) },
        { key: "screenshot", name: "Screenshot", icon: "screenshot_region", type: "Control", mode: "text", words: "capture print screen picture area",
          state: () => "Take one", mark: () => "photo_camera", doing: "Hold still…", run: () => shoot() },
        { key: "game", name: "Game mode", icon: "sports_esports", type: "Control", mode: "toggle", words: "performance fps gaming",
          sides: [["desktop_windows", "Normal"], ["sports_esports", "Fast"]], on: () => GameMode.on, flip: () => GameMode.toggle() },
        hasWifi || hasBluetooth ? { key: "airplane", name: "Airplane mode", icon: "flight", type: "Control", mode: "toggle", words: "flight offline radios wifi bluetooth off",
          sides: [["wifi", "Online"], ["flight", "Flying"]], on: () => airplane, flip: flyAway } : null,
        hasBattery ? { key: "battery", name: "Battery saver", icon: "battery_saver", type: "Control", mode: "toggle", words: "power charge energy laptop",
          look: () => ({ icon: PowerProfiles.profile === PowerProfile.PowerSaver ? "battery_saver" : "battery_5_bar" }),
          state: () => percent(UPower.displayDevice.percentage), sides: [["bolt", "Normal"], ["battery_saver", "Saving"]],
          on: () => PowerProfiles.profile === PowerProfile.PowerSaver,
          flip: () => { PowerProfiles.profile = PowerProfiles.profile === PowerProfile.PowerSaver ? PowerProfile.Balanced : PowerProfile.PowerSaver } } : null,
        Shared.automations ? { key: "automations", name: "Automations", icon: "bolt", type: "Control", mode: "panel", words: "macro routine script run",
          state: () => autos.length === 0 ? "None yet" : String(autos.length),
          none: () => ({ icon: "bolt", text: "No automations yet. Ask the AI to make one" }),
          rows: () => autos.map(a => ({ key: a.id, title: a.name, icon: a.icon || "bolt", note: a.steps + (a.steps === 1 ? " step" : " steps"), go: true,
              act: () => run(["python3", script("dotfiles"), "automate", "run", a.id]) })) } : null,
        screenTime ? { key: "time", name: "Screen time", icon: "hourglass_top", type: "Control", mode: "panel", words: "usage hours today apps",
          mark: () => "schedule", state: () => pretty(today.reduce((a, t) => a + t.s, 0)), none: () => ({ icon: "hourglass_empty", text: "Nothing counted yet today" }),
          rows: () => today.slice(0, 12).map(t => ({ key: t.c, title: t.name, note: pretty(t.s) + " today", icon: "apps", image: t.e ? Quickshell.iconPath(t.e.icon, true) : "",
              act: () => { if (t.e) t.e.execute() }, go: true })) } : null,
        { key: "shells", name: "Shells", icon: "swap_horiz", type: "Control", mode: "panel", words: "switch dial-e puffy droplet spotlight desktop about mascot",
          state: () => "Spotlight", mark: () => "check", tiles: 3,
          rows: () => [["dial-e", "Dial-E", "donut_large"], ["puffy", "Puffy", "bubble_chart"], ["droplet", "Droplet", "water_drop"], ["", "Spotlight", "search"]].map(s => ({ key: "shell:" + s[0], title: s[1], icon: s[2], on: s[0] === "", go: s[0] !== "",
              act: () => { if (s[0]) run([script("shell"), "switch", s[0]]) } }))
              .concat([{ key: "guide", title: "Guide", icon: "menu_book", act: () => run([script("guide"), "shells/spotlight"]), go: true },
                       { key: "about", title: "About", icon: "info", act: () => about(), go: true }]) },
        { key: "power", name: "Power", icon: "power_settings_new", type: "Control", mode: "panel", words: "shut down restart reboot log out lock suspend sleep off",
          state: () => "Choose", mark: () => "touch_app", tiles: 5,
          rows: () => [["Lock", "lock", ["loginctl", "lock-session"], ""], ["Suspend", "bedtime", ["systemctl", "suspend"], ""],
                       ["Log out", "logout", null, "Again to log out"], ["Restart", "restart_alt", ["systemctl", "reboot"], "Again to restart"],
                       ["Shut down", "power_settings_new", ["systemctl", "poweroff"], "Again to shut down"]].map(p => ({
              key: "p:" + p[0], title: p[0], icon: p[1], sure: p[3], act: () => p[2] ? run(p[2]) : Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit"), go: true })) }
    ].filter(c => c)

    // the Screenshot item asks shell.qml for Dial-E's screenshot tool
    signal shoot()
    signal about()

    // a number for each object, the same every time it's asked (a window's own row, whatever its title says)
    QtObject {
        id: ids
        property var seen: []
        function of(o) { let i = seen.indexOf(o); if (i < 0) i = seen.push(o) - 1; return i }
    }

    // ── Wi-Fi ──
    WifiNets { id: wifi; active: root.open && root.seen === "wifi" }
    // (a network says so itself when it couldn't connect)
    Instantiator {
        model: wifi.device ? wifi.device.networks : null
        delegate: Connections {
            required property var modelData
            target: modelData
            function onConnectionFailed(reason) { wifi.failed(modelData, reason) }
        }
    }
    function networkRow(n, i) {
        const l = wifi.level(n), key = "net:" + n.name
        return { key: key, title: Shared.filming ? "Network " + (i + 1) : n.name, note: wifi.asking === n.name && wifi.failedNet === n.name ? "Wrong password, try again" : wifi.status(n),
            icon: l > 0.66 ? "wifi" : l > 0.33 ? "wifi_2_bar" : "wifi_1_bar", on: n.connected, sure: n.connected ? "Again to disconnect" : "",
            act: () => wifi.pick(n), ask: wifi.asking === n.name, give: t => wifi.join(n, t), giveUp: () => { wifi.asking = "" },
            more: n.known ? { icon: "delete", label: "Forget", sure: "Again to forget it", act: () => n.forget() } : null }
    }

    // ── Bluetooth ── (a look round while its list shows)
    BtDevices { id: bt; active: root.open && root.seen === "bluetooth" }
    readonly property bool looks: bt.active && bt.on
    onLooksChanged: if (looks) bt.look(true)
    function deviceRow(d, i) {
        return { key: "bt:" + d.address, title: Shared.filming ? "Device " + (i + 1) : d.name || d.deviceName, note: bt.status(d), icon: bt.icon(d), on: d.connected, sure: d.connected ? "Again to disconnect" : "", act: () => bt.use(d),
            more: d.paired ? { icon: "link_off", label: "Unpair", sure: "Again to unpair it", act: () => d.forget() } : null }
    }

    // ── airplane mode ── both radios off, and back on the way they were
    readonly property bool airplane: (!hasWifi || !Networking.wifiEnabled) && (!hasBluetooth || !Bluetooth.defaultAdapter.enabled)
    property var before: null
    function flyAway() {
        const a = Bluetooth.defaultAdapter
        if (!airplane) {
            before = { wifi: Networking.wifiEnabled, bt: !!a && a.enabled }
            Networking.wifiEnabled = false
            if (a) a.enabled = false
        } else {
            const b = before || { wifi: true, bt: true }
            Networking.wifiEnabled = b.wifi || !b.bt
            if (a) a.enabled = b.bt
        }
    }

    // ── sound ──
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    PwObjectTracker { objects: Pipewire.nodes.values.filter(n => n.audio && !n.isStream) }
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.audio && n.isSink && !n.isStream)
    readonly property var inputs: Pipewire.nodes.values.filter(n => n.audio && !n.isSink && !n.isStream)
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property real level: sink && sink.audio ? Math.max(0, Math.min(1, sink.audio.volume)) : 0
    readonly property bool micMuted: !!(source && source.audio && source.audio.muted)
    readonly property string volumeIcon: muted || level <= 0 ? "volume_off" : level < 0.34 ? "volume_mute" : level < 0.67 ? "volume_down" : "volume_up"
    function nameOf(n) { return n ? n.nickname || n.description || n.name : "" }
    function outputIcon(n) { return n.name.indexOf("bluez") === 0 ? "headphones" : n.name.indexOf("hdmi") >= 0 ? "tv" : "speaker" }
    function toggleMute() { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    function setVolume(v) { if (sink && sink.audio) { sink.audio.muted = false; sink.audio.volume = Math.max(0, Math.min(1, v)) } }

    // ── brightness ── (a laptop's backlight, else the monitor over DDC: Dial-E's own level)
    readonly property real bright: DialE.Brightness.level.value
    // (never all the way to black: you couldn't see the way back)
    function setBrightness(v) { DialE.Brightness.level.set(Math.max(0.01, Math.min(1, v))) }

    // ── what's playing ──
    readonly property var player: { const ps = Mpris.players.values; return ps.find(p => p.isPlaying) || ps[0] || null }
    readonly property bool hears: open && seen === "media" && !!player && player.isPlaying && Shared.musicStretch > 0 && !Shared.reduceMotion && !GameMode.on
    readonly property var levels: cava.levels
    Cava { id: cava; running: root.hears }

    // ── notifications ── (the server is Dial-E's, whichever shell runs)
    // the picture one brought, from its own file: whole, where an app's icon would be made square. "" when it's no file
    function photoOf(n) {
        for (const p of [String(n && n.image || ""), String(n && n.appIcon || "")]) {
            const f = p.replace(/^image:\/\/icon\//, "").replace(/\?.*$/, "").replace(/^file:\/\//, "")
            if (f.startsWith("/") && !/\.svg$/i.test(f)) return p.startsWith("file://") ? p : "file://" + f.split("/").map(encodeURIComponent).join("/")
        }
        return ""
    }
    function notifyRow(n) {
        const i = DialE.Notifs.info(n)
        return { key: "n" + n.id, title: i.summary || i.app, note: [i.app, i.age].filter(t => t).join(" · ") + (i.body ? ": " + i.body : ""), icon: i.symbol, image: photoOf(n) || i.image, photo: !!n.image || photoOf(n) !== "",
            act: () => DialE.Notifs.open(n), go: true, more: { icon: "close", label: "Dismiss", act: () => DialE.Notifs.dismiss(n) } }
    }
    onSeenChanged: if (open && seen === "notifications") DialE.Notifs.markSeen()

    readonly property int here: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1

    // ── screen time ── today's apps, the longest first
    readonly property var today: {
        const d = (usage.days || [])[0]
        return d ? Object.keys(d.apps).map(c => { const e = DesktopEntries.heuristicLookup(c); return { c: c, e: e, s: d.apps[c], name: e ? e.name : (usage.names || {})[c] || c } })
            .sort((a, b) => b.s - a.s) : []
    }

    // ── automations ── (scripts/parts/automate.py)
    property var autos: []
    Process {
        id: autoLister
        command: ["python3", root.script("dotfiles"), "automate", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { root.autos = JSON.parse(text) } catch (e) {} } }
    }

    // ── the clipboard ── the newest thirty (cliphist); a picture is decoded once where only you can read it
    property var copies: []
    readonly property string clipCache: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/spotlight-clip"
    Process {
        id: clipLister
        command: ["sh", "-c", 'umask 077; mkdir -p "$1"; cliphist list | head -n 30 | while IFS="$(printf \'\\t\')" read -r id preview; do\n'
            + '  case "$preview" in "[[ binary data"*) test -s "$1/$id" || cliphist decode "$id" > "$1/$id";; esac\n'
            + '  printf "%s\\t%s\\n" "$id" "$preview"\ndone\n'
            // (pictures that fell off the list go: the folder is in memory)
            + 'keep=" $(cliphist list | head -n 30 | cut -f1 | tr "\\n" " ")"; for f in "$1"/*; do case "$keep" in *" ${f##*/} "*) ;; *) rm -f -- "$f";; esac; done', "sh", root.clipCache]
        stdout: StdioCollector {
            onStreamFinished: root.copies = text.split("\n").filter(l => l.indexOf("\t") > 0).map(l => {
                const tab = l.indexOf("\t"), id = l.slice(0, tab), preview = l.slice(tab + 1).trim()
                const pic = /^\[\[ binary data (.+?) (png|jpeg|jpg|webp|gif|bmp) (\d+x\d+) \]\]$/.exec(preview)
                return pic ? { id: id, line: l, text: "", art: "file://" + root.clipCache + "/" + id, note: pic[3].replace("x", " × ") + " · " + pic[1], ratio: pic[3].split("x").reduce((w, h) => w / h) } : { id: id, line: l, text: preview, art: "", note: "" }
            })
        }
    }
    function forget(c) {
        copies = copies.filter(o => o.id !== c.id)
        run(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete; rm -f -- "$2/$3"', "sh", c.line, clipCache, c.id])
    }

    // ════════════════════════════════ wallpapers ════════════════════════════════
    // the pictures in ~/Pictures/Wallpapers and the folders in it, by name
    // ([where it is, where it really is when that's a link: scripts/wallpaper tells of the second])
    property var files: []
    property bool looked: false
    function isUp(i) { return i.file === wallpaper || i.real === wallpaper }
    readonly property var wallpapers: files.length === 0 && looked ? [{ key: "wall:", name: "No wallpapers yet", icon: "wallpaper", type: "Wallpaper", mode: "panel", words: "background picture",
        state: () => "None yet", none: () => ({ icon: "add_photo_alternate", text: "Put pictures in ~/Pictures/Wallpapers" }), rows: () => [] }]
      : files.map(([f, real]) => ({ key: "wall:" + f, name: f.split("/").pop().replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ").replace(/^./, c => c.toUpperCase()),
        icon: "wallpaper", type: "Wallpaper", mode: "text", words: "wallpaper background picture", file: f, real: real,
        image: "file://" + Shared.picture(f).split("/").map(encodeURIComponent).join("/"),
        state: () => f === wallpaper || real === wallpaper ? "Applied" : "Apply", run: () => wear(f) }))
    Process {
        id: wallLister
        property string was: ""
        // (a HEIC / HEIF / WebP gets the PNG its picture is drawn from, Shared.picture: made once)
        command: ["sh", "-c", 'list=$(find -L "$HOME/Pictures/Wallpapers" -maxdepth 3 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" -o -iname "*.heic" -o -iname "*.heif" \\) 2>/dev/null | sort | head -n 500); printf "%s\\n" "$list" | grep -iE "\\.(hei[cf]|webp)$" | xargs -r -d "\\n" "$1" readable >/dev/null; [ -z "$list" ] || { printf "%s\\n" "$list"; printf "%s\\n" "$list" | xargs -d "\\n" readlink -m --; } | awk "{ a[NR] = \\$0 } END { n = NR / 2; for (i = 1; i <= n; i++) print a[i] \\"\\\\t\\" a[i + n] }"', "sh", root.script("wallpaper")]
        stdout: StdioCollector { onStreamFinished: { if (text !== wallLister.was) { wallLister.was = text; root.files = text.split("\n").filter(l => l !== "").map(l => l.split("\t")) } root.looked = true } }
    }

    // the one on screen, and putting one up: the picture at once, its colours once you've stayed on it (a new
    // theme goes through every app: not for each picture you pass)
    property string wallpaper: ""
    property var albumWall: null     // the song's cover as the wallpaper (shared/desktop/AlbumWall.qml), from shell.qml
    // each picture's own shape, wide for its height, once it has been read (Bar.qml reads the ones close by)
    property var ratios: ({})
    function learn(f, ratio) { if (!(ratio > 0) || Math.abs((ratios[f] || 0) - ratio) < 0.002) return; const o = Object.assign({}, ratios); o[f] = ratio; ratios = o }
    Process {
        id: wallAsker
        command: [root.script("wallpaper"), "query"]
        stdout: StdioCollector { onStreamFinished: { const m = /image: (.+)/.exec(text); if (m) root.wallpaper = m[1].trim() } }
    }
    function show(f) {
        if (files.some(p => p[0] === f && isUp({ file: p[0], real: p[1] }))) return
        wallpaper = f
        run([script("wallpaper"), f, "--transition-type", "grow", "--transition-pos", "0.5,0.8"])
        colours.restart()
    }
    function wear(f) { show(f); if (colours.running) dress() }
    // (left before it had its colours, by closing the bar or moving on: they come now)
    function dress() { colours.stop(); if (wallpaper) run([script("theme-apply.sh"), wallpaper]) }
    function settle() { if (colours.running) dress() }
    Timer { id: colours; interval: 900; onTriggered: root.dress() }
}
