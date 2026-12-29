pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris
import "places.js" as Places
import "dial-e" as DialE

// What the circles are: every thing the circle shell can do, as a tree. A circle is either
// a group (dragging onto it brings out the circles inside it) or a task (the end of a
// chain: dragging onto it does it).
//
//   group:  { label, icon, leaf: false, children: () => [circle, ...] }
//   task:   { label, icon, leaf: true, done: "what it says once done", run: () => ... }
//
// What a circle can also have:
//   note    a second, smaller line under its name ("Connected", the artist)
//   on      true: a dot on its rim (it is switched on / connected / playing)
//   image   an icon file shown instead of the symbol (an app)
//   art     a picture that fills the whole circle (the cover of what's playing)
//   big     true: a bigger circle
//   live    a function → this circle as it is now: once it is in the chain, it keeps up
//           (the cover and title of what's playing, the volume; living() below gives it one)
//   away    (task) true: it takes you somewhere else (an app, a window, a workspace, the
//           power menu, a screenshot): the chain lights up and is let go. Every other task
//           leaves everything out as it is, to do it again or do another (a toggle, a level,
//           the next track)
//   back    (task) true: what the last circle stands for is gone once it ran (a closed
//           window): it goes back one
//   square  (task) its `art` is a picture to pick (a wallpaper): a bigger rounded square
//   key     what it is, when its label changes (the Media circle is named after the song):
//           its M3E shape follows this (Bubble.qml), so it keeps one
//   page    (group) at most this many of its circles are out at once; the rest scroll
//           (shell.qml), as any group's do past the shell's `most`
//   search  (group) a function(text) → [circle, ...]: while this group is the last of the
//           chain, typing narrows what it offers (apps by name), or is handed to its
//           tasks (a Wi-Fi password); `ask` is the hint shown for it;
//           `secret` shows what is typed as dots
//
// Add a circle by adding it to roots() or to a group's list: nothing else needs to change.
Singleton {
    id: root

    // CIRCLES_DEMO=1: tasks don't really run (they only say what they would do), and
    // Wi-Fi shows made-up networks when it finds none. For trying the shell out safely
    readonly property bool demo: Quickshell.env("CIRCLES_DEMO") === "1"

    // what the last task did, e.g. "Connecting to Home"
    property string last: ""

    // true while the shell is open: Wi-Fi only lists what's around while it scans
    property bool open: false

    function task(label, icon, done, fn, more) {
        return Object.assign({ label: label, icon: icon, leaf: true, done: done, run: () => {
            root.last = done
            if (root.demo) console.log("circle shell (demo): " + done)
            else fn()
        } }, more || {})
    }
    // a curved slider (Slider.qml): drag the held circle onto it to set `value` (0..1)
    function slider(label, icon, value, fn) {
        return { label: label, icon: icon, leaf: true, slider: true, value: value, set: v => {
            root.last = label + " at " + Math.round(v * 100) + "%"
            if (root.demo) console.log("circle shell (demo): " + root.last)
            else fn(v)
        } }
    }
    function group(label, icon, children, more) {
        return Object.assign({ label: label, icon: icon, leaf: false, children: children }, more || {})
    }
    // the circle `make` makes, made again whenever it is asked how it is now (`live`)
    function living(make) { return Object.assign(make(), { live: () => living(make) }) }

    // the dotfiles' shared scripts (Droplet is a shell of its own: it never calls another shell)
    function script(name) { return Quickshell.shellDir + "/../scripts/" + name }

    // the first circles: what the seed opens into
    function roots() {
        return [
            group("Control center", "tune", control),
            group("Apps", "apps", () => appsFor(""), { search: appsFor, ask: "type to find an app" }),
            mediaCircle(),
            group("Windows", "select_window", windows),
            group("Workspaces", "space_dashboard", workspaces),
            // (shell.qml opens Dial-E's screenshot tool: an area or the whole screen,
            // then its thumbnail to tap, drag or let save; the wallpapers' colours follow, through theme-apply.sh)
            group("Wallpapers", "wallpaper", () => wallpapersFor(""), { search: wallpapersFor, ask: "type part of its name", page: 6 }),
            task("Screenshot", "screenshot_region", "Drag over what to keep", () => root.shoot(), { away: true }),
            Settings.screenTime ? group("Screen time", "hourglass_top", screenTime, { note: pretty(total(0)) + " today" }) : null,
            Settings.automations ? group("Automations", "bolt", automations, { note: automationList.length + (automationList.length === 1 ? " automation" : " automations") }) : null,
            // every setting is in the dotfiles' Settings app (shared/settings, a window of its own):
            // Droplet's, every shell's, Hyprland's, the shortcuts; it opens at Droplet's page
            task("Settings", "settings", "Opening Settings", () => Quickshell.execDetached([Quickshell.shellDir + "/../scripts/settings", "droplet"]),
                { away: true, note: "Every setting" }),
            group("Shells", "swap_horiz", shells),
            group("Power", "power_settings_new", power)
        ].filter(c => c)
    }

    // ══════════════════════════════ screen time ═══════════════════════════════
    // How long each app had you, from the tracker every shell shares (scripts/parts/screentime.py):
    // today's apps, longest first (dropping onto one opens it), and the last seven days
    property var usage: ({ on: true, days: [] })
    Process {
        id: usageReader
        command: [root.script("dotfiles"), "screentime", "json", "7"]
        stdout: StdioCollector { onStreamFinished: { try { root.usage = JSON.parse(text); root.place() } catch (e) {} } }
    }
    // ══════════════════════════════ automations ═══════════════════════════════
    // Runs of steps kept in ~/.config/automations (scripts/parts/automate.py, an app of its own that
    // works in any shell): dropping onto one runs it, on its own (it outlives Droplet)
    property var automationList: []
    readonly property string automateScript: Quickshell.shellDir + "/../scripts/dotfiles"
    // opens the AI with a question begun (Assistant.qml listens)
    signal startAsk(string text)
    Process {
        id: automationLister
        command: ["python3", root.automateScript, "automate", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { root.automationList = JSON.parse(text) } catch (e) {} } }
    }
    function automations() {
        const runs = automationList.map(a => task(a.name, a.icon || "bolt", "Running " + a.name,
            () => Quickshell.execDetached(["python3", root.automateScript, "automate", "run", a.id]), { note: a.steps + " steps", away: true }))
        // always last: how to make one (the AI opens with the question begun)
        const label = runs.length ? "Make one" : "None yet"
        return runs.concat(Settings.assistant
            ? [task(label, "auto_awesome", "Finish the sentence for the AI",
                    () => root.startAsk("make an automation that "), { note: runs.length ? "Tell the AI" : "Tell the AI to make one", away: true })]
            : [task(label, "bolt", "Nothing to run", () => {}, { note: "in ~/.config/automations" })])
    }

    // opening the shell reads what can change meanwhile: today's screen time, the automations,
    // and the wallpapers the first time
    onOpenChanged: {
        if (!open) return
        place()
        if (Settings.automations) automationLister.running = true
        if (Settings.screenTime) usageReader.running = true
        clipLister.running = true
        if (wallpaperFiles.length === 0) wallLister.running = true
        brightReader.running = true
    }
    function total(i) {
        const d = usage.days[i]
        return d ? Object.values(d.apps).reduce((a, b) => a + b, 0) : 0
    }
    function pretty(s) {
        const m = Math.floor(s / 60)
        return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m >= 1 ? m + " min" : s > 0 ? "< 1 min" : "0 min"
    }
    // a window class ("firefox", "org.wezfurlong.wezterm") as the app it belongs to
    function entryOf(cls) { return DesktopEntries.heuristicLookup(cls) }
    function usageCircle(cls, seconds) {
        const e = entryOf(cls), name = e ? e.name : (usage.names || {})[cls] || cls   // (a Steam game: its name)
        return task(name, "apps", "Opening " + name, () => { if (e) e.execute() },
            { image: e ? Quickshell.iconPath(e.icon, true) : "", note: pretty(seconds), away: !!e })
    }
    function screenTime() {
        const today = usage.days[0] ? usage.days[0].apps : {}
        const apps = Object.keys(today).sort((a, b) => today[b] - today[a]).slice(0, 9).map(c => usageCircle(c, today[c]))
        if (apps.length === 0) apps.push(task("Nothing yet today", "hourglass_empty", "Nothing to open", () => {}))
        return apps.concat([group("Last 7 days", "date_range", week, { note: pretty([0, 1, 2, 3, 4, 5, 6].reduce((a, i) => a + total(i), 0)) })])
    }
    function week() {
        return usage.days.map((d, i) => group(i === 0 ? "Today" : i === 1 ? "Yesterday" : Qt.formatDate(new Date(d.date + "T12:00"), "dddd"),
            "calendar_today", () => {
                const apps = Object.keys(d.apps).sort((a, b) => d.apps[b] - d.apps[a]).slice(0, 9)
                return apps.length ? apps.map(c => usageCircle(c, d.apps[c])) : [task("Nothing that day", "hourglass_empty", "Nothing to open", () => {})]
            }, { note: pretty(total(i)) }))
    }

    // ── shells ── the dotfiles' other shells (scripts/shell): the new one starts before this goes;
    // and the Guide app (shared/guide), at what this one does
    function shells() {
        return [["Dial-E", "dial-e", "donut_large"], ["Puffy", "puffy", "bubble_chart"], ["Spotlight", "spotlight", "search"]].map(s =>
            task(s[0], s[2], "Switching to " + s[0], () => Quickshell.execDetached([Quickshell.shellDir + "/../scripts/shell", "switch", s[1]]), { away: true })).concat([
            task("Guide", "menu_book", "Opening Guide", () => Quickshell.execDetached([Quickshell.shellDir + "/../scripts/guide", "shells/droplet"]),
                { away: true, note: "What each can do" })])
    }

    // ═════════════════════════════ control center ═════════════════════════════
    // (each says how it is now while you're inside it: the network, the level, the output)
    function control() {
        return [
            () => { const on = !!wifiAdapter && Networking.wifiEnabled; return group("Wi-Fi", on ? "wifi" : "wifi_off", wifi, { on: on, note: wifiNote() }) },
            () => { const a = Bluetooth.defaultAdapter, on = !!a && a.enabled; return group("Bluetooth", on ? "bluetooth" : "bluetooth_disabled", bluetooth, { on: on, note: btNote() }) },
            () => group("Volume", volumeIcon, volume, { note: muted ? "Muted" : Math.round(level * 100) + "%" }),
            () => group("Sound out", "speaker", outputs, { note: sink && !Shared.filming ? nameOf(sink) : "" }),
            () => group("Microphone", micMuted ? "mic_off" : "mic", microphones, { note: micMuted ? "Muted" : source && !Shared.filming ? nameOf(source) : "" }),
            () => group("Brightness", "brightness_6", brightness, { note: Math.round(bright * 100) + "%" }),
            notifyCircle,
            () => group("Clipboard", "content_paste", clipboard, { note: copies.length === 0 ? "Empty" : copies.length + (copies.length === 1 ? " copy" : " copies") })
        ].map(living).concat([
            // every shell's one switch (shared/GameMode.qml): Hyprland reloads and the shell restarts
            task("Game mode", "sports_esports", GameMode.on ? "Game mode off" : "Game mode on",
                () => GameMode.toggle(), { on: GameMode.on, note: GameMode.on ? "On" : "Off", away: true })
        ])
    }

    // ── notifications ── what apps sent. The server is Dial-E's (Notifs.qml, through the dial-e
    // link: one server, whichever shell runs); a new one comes out of the edge (NotifyDrop.qml).
    // Each waiting one, newest first (open it, or let it go), then Clear all and Do not disturb
    readonly property var notifs: DialE.Notifs
    function notifyCircle() {
        const n = notifs.count
        return group("Notifications", notifs.unseen > 0 ? "notifications_unread" : Settings.dnd ? "notifications_paused" : "notifications",
            notifications, { on: notifs.unseen > 0, note: n === 0 ? "None" : n + " waiting" })
    }
    function notifications() {
        notifs.markSeen()
        const out = notifs.list.slice(0, 10).map(n => {
            const i = notifs.info(n)
            return group(i.summary || i.app, i.symbol || "notifications", () => [
                task("Open", "open_in_new", "Opened " + (i.summary || i.app), () => notifs.open(n), { away: true }),
                task("Dismiss", "close", "Dismissed", () => notifs.dismiss(n), { back: true })
            ], { image: i.image, note: i.app + (i.age ? " · " + i.age : "") })
        })
        if (out.length > 0) out.push(task("Clear all", "clear_all", "Cleared", () => notifs.dismissAll(), { back: true }))
        out.push(task("Do not disturb", Settings.dnd ? "do_not_disturb_on" : "do_not_disturb_off",
            Settings.dnd ? "Do not disturb is off" : "Do not disturb is on", () => Settings.toggle("dnd"), { on: Settings.dnd }))
        return out
    }

    // ── clipboard ── what you copied (cliphist, fed by hypr/modules/autostart.lua, as Dial-E's
    // Clipboard), newest first: dropping onto one puts it back on the clipboard and goes, so
    // Ctrl + V pastes it where you were. A picture shows itself (decoded once into the cache)
    property var copies: []
    readonly property string clipCache: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/droplet/clip"
    Process {
        id: clipLister
        command: ["sh", "-c", 'mkdir -p "$1"; cliphist list | head -n 24 | while IFS="$(printf \'\\t\')" read -r id preview; do\n'
            + '  case "$preview" in "[[ binary data"*) test -s "$1/$id" || cliphist decode "$id" > "$1/$id";; esac\n'
            + '  printf "%s\\t%s\\n" "$id" "$preview"\ndone', "sh", root.clipCache]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab < 1) continue
                    const id = line.slice(0, tab), preview = line.slice(tab + 1).trim()
                    const pic = /^\[\[ binary data (.+?) (png|jpeg|jpg|webp|gif|bmp) (\d+x\d+) \]\]$/.exec(preview)
                    out.push(pic ? { id: id, text: "", art: "file://" + root.clipCache + "/" + id, note: pic[3] + " · " + pic[1] }
                                 : { id: id, text: preview, art: "", note: "" })
                }
                root.copies = out
            }
        }
    }
    function clipboard() {
        const out = copies.map(c => task(c.text === "" ? "Picture" : c.text.length > 28 ? c.text.slice(0, 27) + "…" : c.text,
            c.text === "" ? "image" : "content_paste", "Copied: Ctrl + V pastes it",
            () => runner.exec(["sh", "-c", 'cliphist decode "$1" | wl-copy', "sh", c.id]), { art: c.art, note: c.note, away: true }))
        if (out.length === 0) return [task("Nothing copied yet", "content_paste_off", "Nothing to paste", () => {})]
        return out.concat([task("Clear all", "clear_all", "Clipboard cleared", () => {
            runner.exec(["cliphist", "wipe"])
            root.copies = []
        }, { back: true })])
    }

    // ── Wi-Fi ── on / off, then the networks around: your saved ones by name (each keeps its
    // place, connected or not: the dot says which), then the others, the strongest first.
    // A network: connect or disconnect, and forget it if it's a saved one. A secured one
    // that isn't saved asks for its password: type it while its circle is the last one
    Instantiator {
        model: Networking.devices
        delegate: QtObject {
            required property var modelData
            readonly property Binding scan: Binding {
                target: modelData
                property: "scannerEnabled"
                value: root.open
                when: !!modelData && modelData.type === DeviceType.Wifi
            }
        }
    }
    readonly property var wifiAdapter: Networking.devices.values.find(d => d.type === DeviceType.Wifi) || null
    function networks() {
        const nets = []
        for (const d of Networking.devices.values) {
            if (d.type !== DeviceType.Wifi) continue
            for (const n of d.networks.values) if (n.name !== "") nets.push(n)
        }
        return nets.sort((a, b) => (b.known - a.known) || (a.known ? a.name.localeCompare(b.name) : b.signalStrength - a.signalStrength))
    }
    function wifiNote() {
        if (!wifiAdapter) return "No adapter"
        if (!Networking.wifiEnabled) return "Off"
        const n = networks().find(n => n.connected)
        return n ? (Shared.filming ? "Connected" : n.name) : "Not connected"
    }
    function bars(strength) { return strength > 0.66 ? "wifi" : strength > 0.33 ? "wifi_2_bar" : "wifi_1_bar" }

    // the kinds of network that want a password typed (a company's sign-in kinds don't:
    // those need settings a circle can't ask for, so they are only tried as they are)
    function secured(n) {
        return [WifiSecurityType.Sae, WifiSecurityType.Wpa2Psk, WifiSecurityType.WpaPsk, WifiSecurityType.StaticWep].indexOf(n.security) >= 0
    }
    function wifi() {
        if (!wifiAdapter && !demo) return [task("No adapter", "wifi_off", "Nothing to do", () => {})]
        const on = Networking.wifiEnabled
        const out = [task(on ? "Turn off" : "Turn on", on ? "wifi_off" : "wifi", on ? "Wi-Fi is off" : "Wi-Fi is on",
            () => { Networking.wifiEnabled = !on })]
        if (!on && !root.demo) return out
        const nets = networks()
        for (const n of nets.slice(0, 9)) out.push(living(() => networkCircle(n)))
        if (root.demo && nets.length === 0) {
            out.push(group("Home", "wifi", () => [
                task("Disconnect", "link_off", "Disconnected from Home", () => {}),
                task("Forget", "delete", "Forgot Home", () => {})
            ], { on: true, note: "Connected" }))
            for (const name of ["Cafe upstairs", "Phone"]) out.push(group(name, "wifi_2_bar", () => passwordTasks(name, null, ""),
                { search: text => passwordTasks(name, null, text), ask: "type its password", secret: true, note: "Secured" }))
        }
        return out
    }
    function networkCircle(n) {
        const needsPassword = !n.known && !n.connected && secured(n)
        const kids = text => {
            if (needsPassword) return passwordTasks(n.name, n, text)
            const list = [n.connected
                ? task("Disconnect", "link_off", "Disconnected from " + n.name, () => n.disconnect())
                : task("Connect", "link", "Connecting to " + n.name, () => n.connect())]
            if (n.known) list.push(task("Forget", "delete", "Forgot " + n.name, () => n.forget()))
            return list
        }
        return group(n.name, n.connected ? "wifi_tethering" : bars(n.signalStrength), () => kids(""), {
            on: n.connected,
            note: n.connected ? "Connected" : n.known ? "Saved" : secured(n) ? "Secured" : "Open",
            search: needsPassword ? kids : undefined, ask: needsPassword ? "type its password" : undefined, secret: needsPassword
        })
    }

    // the one task of a network that wants a password: it carries what was typed so far
    function passwordTasks(name, n, text) {
        const ready = text.length >= 8
        return [task(ready ? "Connect" : "Password…", ready ? "key" : "password",
            ready ? "Connecting to " + name : "Type the password first (8 or more)",
            () => { if (ready && n) n.connectWithPsk(text) }, { note: "•".repeat(Math.min(text.length, 16)) })]
    }

    // ── Bluetooth ── on / off and scan, then the devices: your paired ones by name (each keeps
    // its place, connected or not), then those the scan found. A paired one connects,
    // disconnects or is unpaired; a found one is paired
    function btNote() {
        const a = Bluetooth.defaultAdapter
        if (!a) return "No adapter"
        if (!a.enabled) return "Off"
        const d = Bluetooth.devices.values.find(d => d.connected)
        return d ? (Shared.filming ? "Connected" : d.name || d.deviceName) : "On"
    }
    function bluetooth() {
        const a = Bluetooth.defaultAdapter
        if (!a) return [task("No adapter", "bluetooth_disabled", "Nothing to do", () => {})]
        const out = [task(a.enabled ? "Turn off" : "Turn on", a.enabled ? "bluetooth_disabled" : "bluetooth",
            a.enabled ? "Bluetooth is off" : "Bluetooth is on", () => { a.enabled = !a.enabled })]
        if (!a.enabled) return out
        out.push(task(a.discovering ? "Stop scan" : "Scan", a.discovering ? "bluetooth_searching" : "search",
            a.discovering ? "Stopped scanning" : "Scanning for devices", () => { a.discovering = !a.discovering },
            { on: a.discovering }))
        const title = d => d.name !== "" ? d.name : d.deviceName
        const devs = Bluetooth.devices.values
            .filter(d => d.paired || d.connected || a.discovering)
            .sort((x, y) => (y.paired - x.paired) || title(x).localeCompare(title(y)))
        for (const d of devs.slice(0, 8)) {
            const name = title(d)
            out.push(living(() => group(name, d.connected ? "bluetooth_connected" : d.paired ? "bluetooth" : "add_link", () => {
                if (!d.paired) return [task("Pair", "add_link", "Pairing " + name, () => {
                    if (!a.pairable) a.pairable = true
                    d.trusted = true
                    d.pair()
                })]
                return [
                    d.connected
                        ? task("Disconnect", "link_off", "Disconnected " + name, () => d.disconnect())
                        : task("Connect", "link", "Connecting " + name, () => d.connect()),
                    task("Unpair", "delete", "Unpaired " + name, () => d.forget())
                ]
            }, { on: d.connected, note: d.connected ? "Connected" : d.paired ? "Paired" : "New" })))
        }
        return out
    }

    // ── sound ── the volume (mute, or straight to a level), where it plays, and the microphone
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property var nodes: Pipewire.nodes.values
    PwObjectTracker { objects: root.nodes }
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property real level: sink && sink.audio ? Math.min(1, sink.audio.volume) : 0
    readonly property bool micMuted: !!(source && source.audio && source.audio.muted)
    // the speaker as loud as it is (the circle, its slider and the OSD), as Dial-E draws it
    readonly property string volumeIcon: muted || level <= 0 ? "volume_off"
        : level < 0.34 ? "volume_mute" : level < 0.67 ? "volume_down" : "volume_up"
    function nameOf(n) { return n ? (n.nickname || n.description || n.name) : "" }
    // (the OSD sets them too: Osd.qml)
    function toggleMute() { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    function setVolume(v) { if (sink && sink.audio) { sink.audio.muted = false; sink.audio.volume = v } }
    function volume() {
        const out = [task(muted ? "Unmute" : "Mute", muted ? "volume_up" : "volume_off", muted ? "Sound is on" : "Muted", toggleMute)]
        out.push(slider("Volume", volumeIcon, muted ? 0 : level, setVolume))
        return out
    }
    function outputs() {
        const list = nodes.filter(n => n.audio && n.isSink && !n.isStream)
        if (list.length === 0) return [task("No outputs", "volume_off", "Nothing to do", () => {})]
        return list.slice(0, 10).map(n => task(nameOf(n), n.name.indexOf("bluez") === 0 ? "headphones" : n.name.indexOf("hdmi") >= 0 ? "tv" : "speaker",
            "Sound plays on " + nameOf(n), () => { Pipewire.preferredDefaultAudioSink = n }, { on: n === sink }))
    }
    function microphones() {
        const out = [task(micMuted ? "Unmute" : "Mute", micMuted ? "mic" : "mic_off", micMuted ? "Microphone is on" : "Microphone muted",
            () => { if (source && source.audio) source.audio.muted = !source.audio.muted })]
        for (const n of nodes.filter(n => n.audio && !n.isSink && !n.isStream).slice(0, 8))
            out.push(task(nameOf(n), "mic", "Listening on " + nameOf(n), () => { Pipewire.preferredDefaultAudioSource = n }, { on: n === source }))
        return out
    }

    // ── brightness ── a laptop's backlight, else the monitor over DDC; read as the shell opens
    // (ddcutil takes a second), then kept as it's set
    Process { id: brightProc }
    property real bright: 0.5
    Process {
        id: brightReader
        command: ["sh", "-c", "p=$(brightnessctl -m -c backlight 2>/dev/null | cut -d, -f4 | tr -d %); "
            + "[ -n \"$p\" ] && echo \"$p\" || ddcutil --terse getvcp 10 2>/dev/null | awk '{ if ($5 > 0) print int($4 * 100 / $5) }'"]
        stdout: StdioCollector { onStreamFinished: { const p = parseInt(text); if (p >= 0 && p <= 100) root.bright = p / 100 } }
    }
    function setBrightness(v) {
        const p = Math.max(1, Math.round(v * 100))
        root.bright = p / 100
        brightProc.exec(["sh", "-c", "brightnessctl -q -c backlight set " + p + "% 2>/dev/null || ddcutil --noverify setvcp 10 " + p])
    }
    function readBrightness() { brightReader.running = true }
    function brightness() { return [slider("Brightness", "brightness_6", bright, setBrightness)] }

    // ══════════════════════════════════ apps ══════════════════════════════════
    // With nothing typed: your nine, each in its own place, so the way to one is the same every
    // day (places.js: an app keeps its place while you use it at least once a week; a free place
    // goes to the one you used most), then All apps, the alphabet in groups. Typing narrows it
    // to the names that start with what you typed, then the ones that contain it: your nine
    // first (in their order), then the most used this week (screen time), then by name
    readonly property int placeCount: 9
    // the ids in their places, kept in ~/.local/state/droplet/apps.json
    property var placed: []
    readonly property string placesPath: Quickshell.env("HOME") + "/.local/state/droplet/apps.json"
    FileView {
        path: root.placesPath
        printErrors: false
        blockLoading: true
        onLoaded: { try { const o = JSON.parse(text()); if (Array.isArray(o)) root.placed = o } catch (e) {} }
    }
    Process { id: placesWriter }

    // each app's seconds this week, or null without a week of screen time to go by (then no
    // app loses its place for going unused)
    function weekUse() {
        const days = usage.days
        if (!Settings.screenTime || !usage.on || days.length < 7 || Object.keys(days[6].apps).length === 0) return null
        const used = {}
        for (const d of days) for (const c in d.apps) {
            const e = entryOf(c)
            if (e) used[e.id] = (used[e.id] || 0) + d.apps[c]
        }
        return used
    }
    // (as the shell opens, and once the screen time is read)
    function place() {
        const ids = DesktopEntries.applications.values.filter(e => !e.noDisplay)
            .sort((a, b) => a.name.localeCompare(b.name)).map(e => e.id)
        if (ids.length === 0) return
        const next = Places.places(placed, ids, weekUse(), placeCount)
        if (JSON.stringify(next) === JSON.stringify(placed)) return
        placed = next
        placesWriter.exec(["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1.tmp" && mv "$1.tmp" "$1"',
                           "sh", placesPath, JSON.stringify(next)])
    }

    function allApps() {
        const used = weekUse() || {}
        const at = id => { const i = placed.indexOf(id); return i < 0 ? placeCount : i }
        return DesktopEntries.applications.values.filter(e => !e.noDisplay)
            .sort((a, b) => (at(a.id) - at(b.id)) || ((used[b.id] || 0) - (used[a.id] || 0)) || a.name.localeCompare(b.name))
    }
    function appCircle(e) {
        return task(e.name, "apps", "Opening " + e.name, () => e.execute(), { image: Quickshell.iconPath(e.icon, true), away: true })
    }
    function appsFor(text) {
        const q = text.trim().toLowerCase()
        const all = allApps()
        if (q === "") return all.slice(0, placeCount).map(appCircle).concat([group("All apps", "grid_view", alphabet)])
        const starts = all.filter(e => e.name.toLowerCase().startsWith(q))
        const has = all.filter(e => !e.name.toLowerCase().startsWith(q)
            && (e.name + " " + (e.genericName || "") + " " + (e.keywords || []).join(" ")).toLowerCase().includes(q))
        const found = starts.concat(has).slice(0, 10).map(appCircle)
        return found.length > 0 ? found : [task("Nothing called that", "search_off", "Nothing to open", () => {})]
    }
    // (the app list is read in the background the first time it is asked for: ask at
    // once, so it is there when Apps is first opened)
    readonly property int appCount: DesktopEntries.applications.values.length
    Component.onCompleted: void appCount

    readonly property int perGroup: 12
    function alphabet() {
        const all = DesktopEntries.applications.values.filter(e => !e.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
        const out = []
        for (let i = 0; i < all.length; i += perGroup) {
            const part = all.slice(i, i + perGroup)
            const first = part[0].name.charAt(0).toUpperCase(), last = part[part.length - 1].name.charAt(0).toUpperCase()
            out.push(group(first === last ? first : first + " – " + last, "apps", () => part.map(appCircle)))
        }
        return out
    }

    // ═════════════════════════════════ media ══════════════════════════════════
    // The circle itself wears the cover and says what's playing. Inside: the transport
    // (these stay, to press again), ten seconds back and on, shuffle and repeat where the
    // player has them, bringing the player to the front, and the other players
    readonly property var player: {
        const ps = Mpris.players.values
        return ps.find(x => x.isPlaying) || ps[0] || null
    }
    function mediaCircle() {
        const p = player
        return group(p && p.trackTitle ? p.trackTitle : "Media", "music_note", () => media(p), {
            art: p && p.trackArtUrl ? p.trackArtUrl : "", big: true, on: !!p && p.isPlaying, live: mediaCircle, key: "Media",
            // (it stretches with what's playing: Bubble.qml, Music.qml)
            music: !!p && p.isPlaying,
            note: p ? (p.trackArtist || p.identity || "") : "Nothing playing"
        })
    }
    function media(p) {
        if (!p) return [task("Nothing playing", "music_off", "Nothing to do", () => {})]
        const out = [
            task("Previous", "skip_previous", "Previous track", () => { if (p.canGoPrevious) p.previous() }),
            task(p.isPlaying ? "Pause" : "Play", p.isPlaying ? "pause" : "play_arrow", p.isPlaying ? "Paused" : "Playing",
                () => { if (p.canTogglePlaying) p.togglePlaying() }, { big: true }),
            task("Next", "skip_next", "Next track", () => { if (p.canGoNext) p.next() })
        ]
        // the cover as the wallpaper (again, or the song changing: the picture back)
        if (p.trackArtUrl) out.push(task("Cover as wallpaper", "wallpaper", "The cover is the wallpaper",
            () => Quickshell.execDetached([root.script("wallpaper"), "art", p.trackArtUrl])))
        // the timeline: M3E's thin slider (Slider.qml's seekbar, wavy while it moves); drag to
        // seek, a key or wheel notch is ten seconds. A track with no length: ten seconds back and on
        if (p.canSeek && p.positionSupported && p.length > 0) {
            const clock = t => Math.floor(t / 60) + ":" + String(Math.floor(t % 60)).padStart(2, "0")
            out.push(Object.assign(slider("Timeline", "music_note", Math.min(1, p.position / p.length), v => { p.position = v * p.length }),
                { scroll: true, step: 10 / p.length, shown: v => clock(v * p.length) + " / " + clock(p.length),
                  // how far it moves on by itself while it plays (share of the track a second)
                  rate: p.isPlaying ? (p.rate || 1) / p.length : 0 }))
        } else if (p.canSeek && p.positionSupported) {
            out.unshift(task("Back 10 s", "replay_10", "Back ten seconds", () => p.seek(-10)))
            out.push(task("On 10 s", "forward_10", "On ten seconds", () => p.seek(10)))
        }
        if (p.shuffleSupported) out.push(task("Shuffle", "shuffle", p.shuffle ? "Shuffle is off" : "Shuffle is on",
            () => { p.shuffle = !p.shuffle }, { on: p.shuffle }))
        if (p.loopSupported) out.push(task("Repeat", p.loopState === MprisLoopState.Track ? "repeat_one" : "repeat", "Repeat changed", () => {
            p.loopState = p.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                : p.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
        }, { on: p.loopState !== MprisLoopState.None }))
        if (p.canRaise) out.push(task("Show player", "open_in_new", "Showing " + (p.identity || "the player"), () => p.raise(), { away: true }))
        return out
    }

    // ════════════════════════════════ windows ═════════════════════════════════
    // every open window: bring it to the front, make it fill the screen, or close it
    function windows() {
        const list = ToplevelManager.toplevels.values
        if (list.length === 0) return [task("No windows", "web_asset_off", "Nothing to do", () => {})]
        return list.slice(0, 12).map(w => {
            const e = DesktopEntries.heuristicLookup(w.appId)
            return group(w.title || w.appId, "web_asset", () => [
                task("Go to", "open_in_new", "Went to " + (w.title || w.appId), () => w.activate(), { away: true }),
                task(w.fullscreen ? "Leave full screen" : "Full screen", w.fullscreen ? "fullscreen_exit" : "fullscreen",
                    "Full screen changed", () => { w.fullscreen = !w.fullscreen }),
                task("Close", "close", "Closed " + (w.title || w.appId), () => w.close(), { back: true })
            ], { image: e ? Quickshell.iconPath(e.icon, true) : "", on: w.activated, note: e ? e.name : w.appId })
        })
    }

    // ── workspaces ── each one is a task: go there
    function workspaces() {
        const out = []
        const here = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 0
        for (let i = 1; i <= 8; i++) out.push(task(String(i), "counter_" + i, "On workspace " + i,
            () => toWorkspace(i), { on: i === here, away: true }))
        return out
    }
    // (the workspace OSD too: Osd.qml)
    function toWorkspace(i) { Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = ${i} })` : `workspace ${i}`) }

    // ── a screenshot ── the Screenshot circle asks shell.qml for Dial-E's screenshot tool
    signal shoot()

    // the pictures in ~/Pictures/Wallpapers (and the folders in it), read when the shell opens
    property var wallpaperFiles: []
    Process {
        id: wallLister
        // (a HEIC / HEIF / WebP gets the PNG its picture is drawn from, Shared.picture: made once)
        command: ["sh", "-c", 'list=$(find -L "$HOME/Pictures/Wallpapers" -maxdepth 3 -type f \\( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" -o -iname "*.heic" -o -iname "*.heif" \\) 2>/dev/null | sort | head -n 500); printf "%s\\n" "$list" | grep -iE "\\.(hei[cf]|webp)$" | xargs -r -d "\\n" "$HOME/Dotfiles/scripts/wallpaper" readable >/dev/null; printf "%s\\n" "$list"']
        stdout: StdioCollector { onStreamFinished: root.wallpaperFiles = text.split("\n").filter(l => l !== "") }
    }
    // (six at a time, the group's `page`: the shell's slider scrolls through the rest)
    function wallpapersFor(text) {
        const q = text.trim().toLowerCase()
        const hits = wallpaperFiles.filter(f => f.split("/").pop().toLowerCase().includes(q))
        // (none found: a search that missed, the list still being read, or an empty folder)
        if (hits.length === 0) return [q !== "" ? task("No wallpaper called that", "search_off", "Nothing to set", () => {})
            : wallLister.running ? task("Reading your wallpapers…", "hourglass_top", "A moment", () => {})
            : task("No wallpapers yet", "wallpaper", "Put pictures in ~/Pictures/Wallpapers", () => {})]
        return hits.map(f => {
            const name = f.split("/").pop().replace(/\.[^.]+$/, "").replace(/[-_]+/g, " ")
            // the picture (awww, growing from Droplet's edge), then the colours from it (theme-apply.sh)
            return task(name, "wallpaper", "Wallpaper set: " + name, () => {
                Quickshell.execDetached([root.script("wallpaper"), f, "--transition-type", "grow", "--transition-pos", Settings.edge])
                Quickshell.execDetached([root.script("theme-apply.sh"), f])
            }, { art: "file://" + Shared.picture(f).split("/").map(encodeURIComponent).join("/"), square: true })
        })
    }

    // ── power ── each one asks once more, so a slip of the hand can't shut the machine down
    Process { id: runner }
    function power() {
        const items = [
            ["Lock", "lock", "Locked", ["loginctl", "lock-session"]],
            ["Suspend", "bedtime", "Suspending", ["systemctl", "suspend"]],
            ["Log out", "logout", "Logging out", ["hyprctl", "dispatch", "exit"]],
            ["Restart", "restart_alt", "Restarting", ["systemctl", "reboot"]],
            ["Shut down", "power_settings_new", "Shutting down", ["systemctl", "poweroff"]]
        ]
        return items.map(i => group(i[0], i[1], () => [task("Yes, " + i[0].toLowerCase(), "check", i[2], () => runner.exec(i[3]), { away: true })]))
    }
}
