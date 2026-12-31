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
import Quickshell.Services.UPower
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

    // the networks' and devices' states, as one text: it changes as soon as one of them does
    readonly property string links: networks().map(n => n.name + n.connected).join() + "|"
        + Bluetooth.devices.values.map(d => d.address + d.state + d.paired).join()

    // true while the shell is open: Wi-Fi only lists what's around while it scans
    property bool open: false

    function task(label, icon, done, fn, more) {
        // (run and fn are given its circle)
        return Object.assign({ label: label, icon: icon, leaf: true, done: done, run: circle => {
            root.last = done
            if (root.demo) console.log("circle shell (demo): " + done)
            else fn(circle)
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
    // Puffy's AlbumWall, given by shell.qml (importing it here goes round in a circle)
    property var albumWall: null

    // what puts a wallpaper on, with its colours (shared/Looks.qml; shell.qml sets it)
    property var looks: null
    function script(name) { return Quickshell.shellDir + "/../scripts/" + name }

    // the first circles: what the seed opens into
    function roots() {
        return [
            group("Control center", "tune", control),
            group("Apps", "apps", () => appsFor(""), { search: appsFor, ask: "type to find an app, =12*4, /web or ./file" }),
            mediaCircle(),
            group("Windows", "select_window", windows),
            group("Workspaces", "space_dashboard", workspaces),
            Tray.items.length > 0 ? group("Tray", "inbox", tray, { note: Tray.items.length + (Tray.items.length === 1 ? " app" : " apps") }) : null,
            group("Wallpapers", "wallpaper", () => wallpapersFor(""), { search: wallpapersFor, ask: "type part of its name", page: 6 }),
            // (shell.qml opens Dial-E's screenshot tool: an area or the whole screen,
            // then its thumbnail to tap, drag or let save)
            task("Screenshot", "screenshot_region", "Drag over what to keep", () => root.shoot(), { away: true }),
            Settings.automations ? group("Automations", "bolt", automations, { note: !automationsRead ? "" : automationList.length + (automationList.length === 1 ? " automation" : " automations") }) : null,
            // every setting is in the dotfiles' Settings app (shared/settings, a window of its own):
            // Droplet's, every shell's, Hyprland's, the shortcuts; it opens at Droplet's page
            task("Settings", "settings", "Opening Settings", () => Quickshell.execDetached([Quickshell.shellDir + "/../scripts/settings", "droplet"]),
                { away: true, note: "Every setting" }),
            task("Shells", "category", "Your shells", () => root.about(), { away: true, note: "About, and switch" }),
            group("Power", "power_settings_new", power)
        ].filter(c => c)
    }

    // ══════════════════════════════ screen time ═══════════════════════════════
    // How long each app had you this week, from the tracker every shell shares (scripts/parts/screentime.py):
    // it orders Apps (weekUse). To read it, there is the Screen Time app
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
    property bool automationsRead: false
    readonly property string automateScript: Quickshell.shellDir + "/../scripts/dotfiles"
    // opens the AI with a question begun (Assistant.qml listens)
    signal startAsk(string text)
    Process {
        id: automationLister
        command: ["python3", root.automateScript, "automate", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { root.automationList = JSON.parse(text); root.automationsRead = true } catch (e) {} } }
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

    // opening the shell reads what can change meanwhile: the week's screen time, the automations,
    // the wallpapers
    onOpenChanged: {
        if (!open) { Tray.done(); newDevices = []; if (scanning) scanning.discovering = false; scanning = null; return }
        place()
        wallLister.running = true
        if (Settings.automations) automationLister.running = true
        if (Settings.screenTime) usageReader.running = true
    }
    // a window class ("firefox", "org.wezfurlong.wezterm") as the app it belongs to
    function entryOf(cls) { return DesktopEntries.heuristicLookup(cls) }
    // ═════════════════════════════ control center ═════════════════════════════
    // (each says how it is now while you're inside it: the network, the level, the output)
    function control() {
        return [
            () => { const on = !!wifiAdapter && Networking.wifiEnabled; return group("Wi-Fi", on ? "wifi" : "wifi_off", wifi, { on: on, note: wifiNote() }) },
            () => { const a = Bluetooth.defaultAdapter, on = !!a && a.enabled; return group("Bluetooth", on ? "bluetooth" : "bluetooth_disabled", bluetooth, { on: on, note: btNote() }) },
            () => group("Volume", volumeIcon, volume, { note: muted ? "Muted" : Math.round(level * 100) + "%" }),
            () => group("Sound out", "speaker", outputs, { note: sink && !Shared.filming ? nameOf(sink) : "" }),
            () => group("App volumes", "instant_mix", appVolumes, { note: Sound.apps.length === 0 ? "Nothing plays" : Sound.apps.length === 1 ? Sound.apps[0].name : Sound.apps.length + " apps" }),
            () => group("Microphone", micMuted ? "mic_off" : "mic", microphones, { note: micMuted ? "Muted" : source && !Shared.filming ? nameOf(source) : "" }),
            () => group("Brightness", "brightness_6", brightness, { note: Math.round(bright * 100) + "%" }),
            notifyCircle
        ].concat(battery && battery.isLaptopBattery ? [batteryCircle] : []).map(living).concat([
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
                task("Open", "open_in_new", "Opened " + (i.summary || i.app), () => notifs.open(n), { away: true })
            ].concat(notifs.buttons(n).map(b => task(b.text, "smart_button", b.text, () => b.press(), { back: true })), [
                task("Dismiss", "close", "Dismissed", () => notifs.dismiss(n), { back: true })
            ]), { image: i.image, note: i.app + (i.age ? " · " + i.age : "") })
        })
        if (out.length > 0) out.push(task("Clear all", "clear_all", "Cleared", () => notifs.dismissAll(), { back: true }))
        out.push(task("Do not disturb", Settings.dnd ? "do_not_disturb_on" : "do_not_disturb_off",
            Settings.dnd ? "Do not disturb is off" : "Do not disturb is on", () => Settings.toggle("dnd"), { on: Settings.dnd }))
        return out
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
                ? task("Disconnect", "link_off", "Disconnecting from " + n.name, () => n.disconnect())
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
        const all = Bluetooth.devices.values, d = all.find(d => d.connected)
        const busy = all.find(d => d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting)
        return busy ? btState(busy) : d ? (Shared.filming ? "Connected" : d.name || d.deviceName || "Connected") : "On"
    }
    function btState(d) {
        return d.state === BluetoothDeviceState.Connecting ? "Connecting…" : d.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
            : d.connected ? "Connected" : d.paired ? "Paired" : "New"
    }
    // the ones a scan found, in the order it found them (each keeps its place as more turn up). A device that
    // hasn't said its name yet has only its address for one: it waits until it has
    property var newDevices: []

    // the adapter whose scan was started here: it stops as the shell closes
    property var scanning: null
    function foundAt(d) {
        const i = newDevices.indexOf(d.address)
        return i >= 0 ? i : newDevices.push(d.address) - 1
    }
    function nameless(d) { return !d.deviceName && (!d.name || /^([0-9a-f]{2}[:-]){5}[0-9a-f]{2}$/i.test(d.name)) }
    function bluetooth() {
        const a = Bluetooth.defaultAdapter
        if (!a) return [task("No adapter", "bluetooth_disabled", "Nothing to do", () => {})]
        const out = [task(a.enabled ? "Turn off" : "Turn on", a.enabled ? "bluetooth_disabled" : "bluetooth",
            a.enabled ? "Bluetooth is off" : "Bluetooth is on", () => { a.enabled = !a.enabled })]
        if (!a.enabled) return out
        out.push(task(a.discovering ? "Stop scan" : "Scan", a.discovering ? "bluetooth_searching" : "search",
            a.discovering ? "Stopped scanning" : "Scanning for devices", () => { const scan = !a.discovering; a.discovering = scan; root.scanning = scan ? a : null },
            { on: a.discovering }))
        const title = d => d.name !== "" ? d.name : d.deviceName
        const devs = Bluetooth.devices.values
            .filter(d => d.paired || d.connected || a.discovering && !nameless(d))
            .sort((x, y) => (y.paired - x.paired) || (x.paired ? title(x).localeCompare(title(y)) : foundAt(x) - foundAt(y)))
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
                        ? task("Disconnect", "link_off", "Disconnecting " + name, () => d.disconnect())
                        : task("Connect", "link", "Connecting " + name, () => d.connect()),
                    task("Unpair", "delete", "Unpaired " + name, () => d.forget())
                ]
            }, { on: d.connected, note: btState(d) })))
        }
        return out
    }

    // ── sound ── the volume (mute, or straight to a level), where it plays, and the microphone
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property bool muted: !!(sink && sink.audio && sink.audio.muted)
    readonly property real level: sink && sink.audio ? Math.min(1, sink.audio.volume) : 0
    readonly property bool micMuted: !!(source && source.audio && source.audio.muted)
    // the speaker as loud as it is (the circle, its slider and the OSD), as Dial-E draws it
    readonly property string volumeIcon: muted || level <= 0 ? "volume_off"
        : level < 0.34 ? "volume_mute" : level < 0.67 ? "volume_down" : "volume_up"
    function nameOf(n) { return Sound.nameOf(n) }
    // (the OSD sets them too: Osd.qml)
    function toggleMute() { if (sink && sink.audio) sink.audio.muted = !sink.audio.muted }
    function setVolume(v) { if (sink && sink.audio) { sink.audio.muted = false; sink.audio.volume = v } }
    function volume() {
        const out = [task(muted ? "Unmute" : "Mute", muted ? "volume_up" : "volume_off", muted ? "Sound is on" : "Muted", toggleMute)]
        out.push(slider("Volume", volumeIcon, muted ? 0 : level, setVolume))
        return out
    }
    function outputs() {
        const list = Sound.outputs
        if (list.length === 0) return [task("No outputs", "volume_off", "Nothing to do", () => {})]
        return list.slice(0, 10).map(n => task(nameOf(n), Sound.iconOf(n),
            "Sound plays on " + nameOf(n), () => Sound.use(n), { on: n === sink }))
    }
    // each app that plays: its own mute and level
    function appVolumes() {
        const apps = Sound.apps
        if (apps.length === 0) return [task("Nothing plays", "volume_off", "Nothing to do", () => {})]
        const now = name => Sound.apps.find(a => a.name === name)
        return apps.slice(0, 10).map(a => living(() => {
            const app = now(a.name) || a, quiet = Sound.mutedOf(app), e = DesktopEntries.heuristicLookup(app.name)
            return group(app.name, quiet ? "volume_off" : "volume_up", () => {
                const app = now(a.name) || a, quiet = Sound.mutedOf(app)
                return [task(quiet ? "Unmute" : "Mute", quiet ? "volume_up" : "volume_off", app.name + (quiet ? " is on" : " is muted"), () => Sound.toggleMute(app)),
                    slider(app.name, quiet ? "volume_off" : "volume_up", quiet ? 0 : Sound.volumeOf(app), v => Sound.setVolume(app, v))]
            }, { image: e ? Quickshell.iconPath(e.icon, true) : "", note: quiet ? "Muted" : Math.round(Sound.volumeOf(app) * 100) + "%" })
        }))
    }
    function microphones() {
        const out = [task(micMuted ? "Unmute" : "Mute", micMuted ? "mic" : "mic_off", micMuted ? "Microphone is on" : "Microphone muted",
            () => { if (source && source.audio) source.audio.muted = !source.audio.muted })]
        for (const n of Sound.inputs.slice(0, 8))
            out.push(task(nameOf(n), "mic", "Listening on " + nameOf(n), () => Sound.use(n), { on: n === source }))
        return out
    }

    // ── brightness ── every shell's one level (shared/Brightness.qml)
    readonly property real bright: Brightness.value
    function setBrightness(v) { Brightness.set(Math.max(0.01, v)) }
    function brightness() { return [slider("Brightness", "brightness_6", bright, setBrightness)] }

    // ── the battery ── a laptop's only: how full, and how long that lasts
    readonly property var battery: UPower.displayDevice
    function batteryCircle() {
        const full = Math.round(battery.percentage * 100)
        const charging = battery.state === UPowerDeviceState.Charging || battery.state === UPowerDeviceState.FullyCharged
        const left = charging ? battery.timeToFull : battery.timeToEmpty
        const long = left > 0 ? (left >= 3600 ? Math.floor(left / 3600) + " h " : "") + Math.floor(left % 3600 / 60) + " min " + (charging ? "to full" : "left") : charging ? "Plugged in" : "On battery"
        return task(full + "%", charging ? "battery_charging_full" : full <= 15 ? "battery_alert" : "battery_" + Math.min(6, Math.floor(full / 100 * 7)) + "_bar",
            full + "%, " + long.toLowerCase(), () => {}, { on: charging, note: long, key: "Battery" })
    }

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
    // (kept: Apps asks again at every look and every letter, and each app's window class is a search of its own)
    readonly property var weekUsed: { void appCount; return weekUse() }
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
        const used = weekUsed || {}
        const at = id => { const i = placed.indexOf(id); return i < 0 ? placeCount : i }
        return DesktopEntries.applications.values.filter(e => !e.noDisplay)
            .sort((a, b) => (at(a.id) - at(b.id)) || ((used[b.id] || 0) - (used[a.id] || 0)) || a.name.localeCompare(b.name))
    }
    function appCircle(e) {
        return task(e.name, "apps", "Opening " + e.name, () => e.execute(), { image: Quickshell.iconPath(e.icon, true), away: true })
    }
    function appsFor(text) {
        // a sum, the web or a file (shared/finder.js: =12*4, /web cats, ./notes)
        const found = Finder.rows(text)
        if (found) return found.map(r => task(r.label, r.icon, r.command ? r.note.replace(/^Enter copies it$/, "Copied " + r.label) : r.note, () => Finder.run(r), { note: r.note, away: !!r.command }))
        const q = text.trim().toLowerCase()
        const all = allApps()
        if (q === "") return all.slice(0, placeCount).map(appCircle).concat([group("All apps", "grid_view", alphabet)])
        const starts = all.filter(e => e.name.toLowerCase().startsWith(q))
        const has = all.filter(e => !e.name.toLowerCase().startsWith(q)
            && (e.name + " " + (e.genericName || "") + " " + (e.keywords || []).join(" ")).toLowerCase().includes(q))
        const hits = starts.concat(has).slice(0, 10).map(appCircle)
        return hits.length > 0 ? hits : [task("Nothing called that", "search_off", "Nothing to open", () => {})]
    }
    // (the app list is read in the background the first time it is asked for: ask at
    // once, so it is there when Apps is first opened)
    readonly property int appCount: DesktopEntries.applications.values.length
    // (the tray's icons too: an app only shows up once something listens. And the automations, to say how many)
    Component.onCompleted: { void appCount; void Tray.items.length; if (Settings.automations) automationLister.running = true }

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
    // where the song is. A player still says the last song's place for a moment after the next one starts
    property string songNow: ""
    property real songPlace: 0
    property real songAt: 0
    function positionOf(p) {
        const song = p.uniqueId + "|" + p.trackTitle
        if (song !== songNow) { songNow = song; songAt = songPlace > 3 ? Date.now() : 0 }
        const at = p.position, since = Date.now() - songAt
        if (since < 3000 && Math.abs(at - songPlace) < 5) return Math.min(p.length, since / 1000)
        songAt = 0
        songPlace = at
        return at
    }
    function media(p) {
        if (!p) return [task("Nothing playing", "music_off", "Nothing to do", () => {})]
        const out = [
            task("Previous", "skip_previous", "Previous track", () => { if (p.canGoPrevious) p.previous() }),
            task(p.isPlaying ? "Pause" : "Play", p.isPlaying ? "pause" : "play_arrow", p.isPlaying ? "Paused" : "Playing",
                () => { if (p.canTogglePlaying) p.togglePlaying() }, { big: true }),
            task("Next", "skip_next", "Next track", () => { if (p.canGoNext) p.next() })
        ]
        // the cover flies out of its circle onto the wallpaper (again: back into it)
        const isOut = !!albumWall && albumWall.shown
        if (p.trackArtUrl && albumWall) out.push(task(isOut ? "Cover back" : "Cover as wallpaper", "wallpaper", isOut ? "Your wallpaper is back" : "The cover is the wallpaper",
            circle => albumWall.toggle(p.trackArtUrl, circle, ""), { on: isOut, art: isOut ? "" : p.trackArtUrl }))
        // the timeline: M3E's thin slider (Slider.qml's seekbar, wavy while it moves); drag to
        // seek, a key or wheel notch is ten seconds. A track with no length: ten seconds back and on
        if (p.canSeek && p.positionSupported && p.length > 0) {
            const clock = t => Math.floor(t / 60) + ":" + String(Math.floor(t % 60)).padStart(2, "0")
            out.push(Object.assign(slider("Timeline", "music_note", Math.min(1, positionOf(p) / p.length), v => { p.position = v * p.length }),
                { scroll: true, step: 10 / p.length, shown: v => clock(v * p.length) + " / " + clock(p.length),
                  // how far it moves on by itself while it plays (share of the track a second)
                  rate: p.isPlaying ? (p.rate || 1) / p.length : 0 }))
        } else if (p.canSeek && p.positionSupported) {
            out.unshift(task("Back 10 s", "replay_10", "Back ten seconds", () => p.seek(-10)))
            out.push(task("On 10 s", "forward_10", "On ten seconds", () => p.seek(10)))
        }
        if (p.shuffleSupported) out.push(task("Shuffle", "shuffle", p.shuffle ? "Shuffle is off" : "Shuffle is on",
            () => { p.shuffle = !p.shuffle }, { on: p.shuffle }))
        if (p.loopSupported) out.push(task("Repeat", Sound.repeatIcon(p), "Repeat changed", () => Sound.repeatNext(p), { on: Sound.repeats(p) }))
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
                task("Go to", "open_in_new", "Went to " + (w.title || w.appId), () => goTo(w), { away: true }),
                task(w.fullscreen ? "Leave full screen" : "Full screen", w.fullscreen ? "fullscreen_exit" : "fullscreen",
                    "Full screen changed", () => { w.fullscreen = !w.fullscreen }),
                task("Close", "close", "Closed " + (w.title || w.appId), () => w.close(), { back: true })
            ], { image: e ? Quickshell.iconPath(e.icon, true) : "", on: w.activated, note: e ? e.name : w.appId })
        })
    }

    // (on the infinite canvas it pans there: `omniformis tools call window_show`, which knows every layout)
    // (a moment later: the circles hold the keys until then, and would keep the focus from it)
    property var going: null
    function goTo(w) { going = w; goSoon.restart() }
    Timer {
        id: goSoon
        interval: 80
        onTriggered: {
            const w = root.going, address = w && w.HyprlandToplevel?.address
            root.going = null
            if (address) Quickshell.execDetached([Settings.screenTimeScript, "tools", "call", "window_show", JSON.stringify({ app: "address:0x" + address.replace(/^0x/, "") })])
            else if (w) w.activate()
        }
    }

    // ── workspaces ── all of them at once, or each one: go there
    signal overview()
    function workspaces() {
        const out = [task("See all", "grid_view", "Every workspace", () => root.overview(), { away: true })]
        const here = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 0
        for (let i = 1; i <= 10; i++) out.push(task(String(i), "counter_" + i % 10, "On workspace " + i,
            () => toWorkspace(i), { on: i === here, away: true }))
        return out
    }
    // (the workspace OSD too: Osd.qml)
    function toWorkspace(i) { Hyprland.dispatch(Hyprland.usingLua ? `hl.dsp.focus({ workspace = ${i} })` : `workspace ${i}`) }

    // ── the tray ── each running app's own icon: open it, or a row of its menu
    function tray() {
        const list = Tray.items
        if (list.length === 0) return [task("Nothing in the tray", "inbox", "Nothing to do", () => {})]
        for (const i of list) if (i.hasMenu) Tray.rows(i.menu)   // (read ahead: a menu takes a moment)
        return list.slice(0, 12).map(i => group(Tray.nameOf(i), "apps", () => (i.onlyMenu ? [] : [
                task("Open", "open_in_new", "Opened " + Tray.nameOf(i), () => Tray.use(i), { away: true })
            ]).concat(i.hasMenu ? trayRows(i.menu) : []), { image: i.icon }))
    }
    // a row's symbol: its mark where it can be ticked, else what its words are about
    function rowIcon(e) {
        if (e.buttonType === QsMenuButtonType.CheckBox) return e.checkState === Qt.Checked ? "check_box" : "check_box_outline_blank"
        if (e.buttonType === QsMenuButtonType.RadioButton) return e.checkState === Qt.Checked ? "radio_button_checked" : "radio_button_unchecked"
        const words = [[/quit|exit|close/i, "close"], [/setting|preference|option|config/i, "settings"], [/about|version/i, "info"], [/help|support/i, "help"],
            [/unmute/i, "volume_up"], [/mute/i, "volume_off"], [/deafen/i, "headset_off"], [/pause/i, "pause"], [/play/i, "play_arrow"], [/next/i, "skip_next"], [/previous/i, "skip_previous"],
            [/update|refresh|reload|restart/i, "refresh"], [/sync/i, "sync"], [/disconnect|log ?out|sign out/i, "logout"], [/connect|log ?in|sign in/i, "login"],
            [/library|games?|store|shop/i, "stadia_controller"], [/friend|people|contact/i, "group"], [/news|communit/i, "newspaper"], [/screenshot|capture/i, "photo_camera"], [/record|stream/i, "videocam"],
            [/hide|minimi/i, "visibility_off"], [/open|show|restore/i, "open_in_new"]]
        const found = words.find(w => w[0].test(e.text))
        return found ? found[1] : "smart_button"
    }
    function trayRows(menu) {
        return Tray.rows(menu).slice(0, 12).map(e => e.hasChildren ? group(Tray.label(e), "chevron_right", () => trayRows(e))
            : task(Tray.label(e), rowIcon(e), Tray.label(e), () => { if (e.enabled) e.triggered() },
                { image: e.icon, note: e.enabled ? "" : "Not now", on: e.checkState === Qt.Checked }))
    }

    // ── a screenshot, about ── their circles ask shell.qml for Dial-E's screenshot tool, and the card with the
    // shells' mascots (shared/About.qml)
    signal shoot()
    signal about()

    // the pictures in ~/Pictures/Wallpapers (and the folders in it), read as the shell starts (its key opens straight
    // at them) and each time it opens
    property var wallpaperFiles: []
    Process {
        id: wallLister
        running: true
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
            return task(name, "wallpaper", "Wallpaper set: " + name, () => {
                looks.wear(f)
            }, { art: "file://" + Shared.picture(f).split("/").map(encodeURIComponent).join("/"), square: true })
        })
    }

    // ── power ── each one asks once more, so a slip of the hand can't shut the machine down
    Process { id: runner }
    function power() {
        const items = [
            ["Lock", "lock", "Locked", ["loginctl", "lock-session"]],
            ["Suspend", "bedtime", "Suspending", ["systemctl", "suspend"]],
            ["Log out", "logout", "Logging out", ["hyprctl", "dispatch", Hyprland.usingLua ? "hl.dsp.exit()" : "exit"]],
            ["Restart", "restart_alt", "Restarting", ["systemctl", "reboot"]],
            ["Shut down", "power_settings_new", "Shutting down", ["systemctl", "poweroff"]]
        ]
        return items.map(i => group(i[0], i[1], () => [task("Yes, " + i[0].toLowerCase(), "check", i[2], () => runner.exec(i[3]), { away: true })]))
    }
}
