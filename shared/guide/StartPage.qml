import QtQuick
import QtQuick.Layouts
import Quickshell.Networking
import "settings"

// The first start: what a fresh install can't do without, in the order it's needed (the keyboard before
// any password, the network before a download). It opens by itself at the first login after scripts/install, once, and whenever
// you want it with `guide start`. Everything shown is how it is now, so what works already is ticked.
// On NixOS the jobs belong in the system's config: it says what is on, and where that's set.
Page {
    id: page
    readonly property var now: app.basics.now
    readonly property bool arch: !!now && now.system === "arch"
    readonly property bool nixos: !!now && now.system === "nixos"
    readonly property string busy: app.basics.busy

    // ── the keyboard ── right when it was chosen here, or is what the system was installed with
    readonly property var keys: now ? now.keyboard : { now: "", system: "" }
    readonly property bool typesRight: keys.now === app.prefs.saved.layout || keys.now === keys.system
    property bool rekeying: false       // another one than the one you have
    property bool rekeyed: false        // just changed: a place to try it
    property string looking: ""
    readonly property var boards: {
        const all = app.basics.layouts, q = looking.trim().toLowerCase()
        if (q) return all.filter(l => l.name.toLowerCase().indexOf(q) >= 0 || l.id === q).slice(0, 8)
        const first = [keys.system, "us", "gb", "de", "fr", "es", "us(dvorak)", "us(colemak_dh)"]
        return first.filter((id, i) => id && first.indexOf(id) === i && id.split(",").every(p => all.some(l => l.id === p)))
            .map(id => ({ id: id, name: app.basics.name(id) }))
    }
    // ── the network ──
    WifiNets { id: wifi; active: page.visible }
    readonly property var cable: Networking.devices.values.find(d => d.type === DeviceType.Wired && d.connected) || null
    readonly property string over: cable ? "By cable" : wifi.current ? wifi.current.name : ""
    readonly property bool online: over !== "" || !!now && now.network.online
    onOverChanged: { app.basics.refresh(); if (over !== "") mascot.react("right") }
    // ── the browser ──
    readonly property var yours: now ? now.browser.offer.find(b => b.desktop === now.browser.yours) || null : null
    // (only Arch can install one from here; what's installed can be picked anywhere)
    readonly property var offer: now ? now.browser.offer.filter(b => arch || b.installed) : []
    property bool noBrowser: false      // "None for now"
    property bool choosing: false       // another one than the one you have
    readonly property bool allSet: !!now && typesRight && online && (!!yours || noBrowser)

    Component.onCompleted: { app.basics.readLayouts(); app.basics.refresh() }
    Component.onDestruction: if (!app.basics.busy) app.password = ""
    Connections {
        target: app.basics
        function onFinished(what, ok) {
            mascot.react(ok ? "right" : "wrong")
            if (ok && what === "browser") page.choosing = false
            if (ok && what === "keyboard") { page.rekeying = false; page.rekeyed = true; page.looking = "" }
            // a shell that started before Bluetooth did doesn't see it (Quickshell looks once)
            if (ok && what === "bluetooth" && app.live.shell) app.tell([app.dotfiles + "/scripts/shell", "restart"])
        }
    }

    component Tick: SymbolIcon { anchors.verticalCenter: parent ? parent.verticalCenter : undefined; text: "check_circle"; filled: true; size: 24; color: Colors.primary }

    // ── the mascot, and how far it is ──
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.max(176, hello.implicitHeight + 48)
        radius: Look.cornerExtraLarge
        color: Colors.primary_container
        Mascot {
            id: mascot
            visible: Shared.mascot
            kind: app.live.shell || "dial-e"
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            width: 128
            height: 128
            interactive: true
            run: page.busy ? 2 : 0
            shy: !!app.ask && !!app.ask.what        // (you're typing your password)
            body: Colors.primary
            ink: Colors.on_primary
            eyeWhite: Colors.primary_fixed
            pupil: Colors.on_primary_fixed
            accent: Colors.tertiary
            sadColor: Colors.secondary
        }
        ColumnLayout {
            id: hello
            x: mascot.visible ? 176 : 24
            width: parent.width - x - 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Txt {
                Layout.fillWidth: true
                role: "headlineSmall"
                wrapMode: Text.Wrap
                color: Colors.on_primary_container
                text: page.busy ? (app.basics.doing || "Working on it") + "…" : page.allSet ? "You're all set" : "Welcome to OmniFormis"
            }
            Txt {
                Layout.fillWidth: true
                role: "bodyMedium"
                wrapMode: Text.Wrap
                color: Colors.on_primary_container
                text: page.busy ? "You can close this window: it goes on by itself."
                    : page.allSet ? "Guide knows the rest: every feature, shortcut and setting. Super + F1 opens it."
                    : "Check your keyboard, get online, turn Bluetooth on and pick a web browser. You can skip any of it."
            }
            Row {
                Layout.topMargin: 12
                spacing: 8
                Button { visible: page.allSet; text: "Look around"; icon: "explore"; onClicked: app.back() }
                Button { visible: !page.allSet; variant: "tonal"; text: "Skip for now"; onClicked: { app.say("It's under “First start” when you want it", "note"); app.back() } }
            }
        }
    }

    // ── 1: the keyboard ──
    Heading { text: "Keyboard" }
    ListRow {
        icon: "keyboard"
        label: !page.now ? "Looking…" : page.typesRight ? app.basics.name(page.keys.now) : "Which keyboard do you have?"
        help: app.basics.failed.keyboard ? app.basics.failed.keyboard
            : !page.now ? ""
            : page.typesRight ? [page.keys.now.indexOf(",") > 0 ? "Alt + Shift switches between them" : "Everything you type here goes by it, passwords too",
                                 page.keys.system !== "" && page.keys.now !== page.keys.system ? "The login before the desktop stays on " + app.basics.name(page.keys.system) : ""]
                                .filter(t => t).join(". ")
            : "It's set to " + app.basics.name(page.keys.now) + ". On the wrong one your passwords come out wrong"
        helpColor: app.basics.failed.keyboard ? Colors.error : Colors.on_surface_variant
        Button { visible: !!page.now && !page.typesRight; variant: "tonal"; text: "Keep it"; onClicked: { app.prefs.set("layout", page.keys.now); mascot.react("right") } }
        Button { visible: !!page.now && page.typesRight; variant: "text"; text: page.rekeying ? "Cancel" : "Change"; onClicked: { page.rekeying = !page.rekeying; page.looking = "" } }
        Tick { visible: !!page.now && page.typesRight }
        under: TextField {
            visible: page.rekeyed && page.typesRight && !page.rekeying
            Layout.fillWidth: true
            label: "Type here to try it"
        }
    }
    // (above its results: it stays put while they change)
    TextField {
        visible: !!page.now && (!page.typesRight || page.rekeying)
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.bottomMargin: 6
        label: "Search every layout"
        supporting: app.basics.layouts.length === 0 ? "The list of layouts isn't on this computer. Settings, Hyprland takes any by its name" : page.looking.trim() !== "" && page.boards.length === 0 ? "No layout is called that" : ""
        onTypedChanged: page.looking = typed
        onVisibleChanged: clear()
    }
    Repeater {
        model: !page.now || page.typesRight && !page.rekeying ? [] : page.boards
        ListRow {
            required property var modelData
            icon: "language"
            label: modelData.name
            help: modelData.id === page.keys.system ? "What this computer was installed with" : modelData.id === page.keys.now ? "Set now" : ""
            picked: modelData.id === page.keys.now
            clickable: true
            onClicked: app.basics.layout(modelData.id)
        }
    }

    // ── 2: the internet ──
    Heading { text: "Internet" }
    ListRow {
        id: net
        readonly property var n: page.now ? page.now.network : { on: true, online: true, other: "", wifi: false }
        icon: page.cable ? "lan" : page.online ? "wifi" : "wifi_off"
        label: !page.now ? "Looking…" : page.online ? "Online" : "Not online yet"
        help: app.basics.failed.network ? app.basics.failed.network
            : !page.now ? ""
            : n.on ? (page.over || (page.online ? "Through NetworkManager" : wifi.device ? "Pick your Wi-Fi network, or plug in a cable" : "Plug in a network cable: there's no Wi-Fi adapter here"))
            : page.nixos ? "NetworkManager is off. In your NixOS config: networking.networkmanager.enable = true;"
            : n.other ? "Through " + n.other + ". The Wi-Fi controls here need NetworkManager instead"
            : "NetworkManager, which connects you, is off"
        helpColor: app.basics.failed.network ? Colors.error : Colors.on_surface_variant
        Tick { visible: page.online && net.n.on }
        Button {
            visible: page.arch && !net.n.on
            enabled: !page.busy
            variant: page.online ? "tonal" : "filled"
            text: page.online ? "Switch" : "Turn on"
            onClicked: app.basics.network(net.n.other ? {
                title: "Switch to NetworkManager", verb: "Switch", icon: "swap_horiz",
                body: net.n.other + " stops running your network and NetworkManager takes over. The connection drops for a moment. "
                    + (net.n.wifi ? "Your Wi-Fi password is asked once more after it." : "If it doesn't come back, everything is put back as it was.")
            } : { title: "Turn the network on", verb: "Turn on", icon: "wifi", body: "NetworkManager starts now, and with every start of this computer." })
        }
        Button { visible: net.n.on && !!wifi.device && !wifi.on; text: "Turn Wi-Fi on"; onClicked: Networking.wifiEnabled = true }
    }
    // (only while it's what you need: the Settings app has the whole Wi-Fi page)
    Repeater {
        model: page.cable || wifi.current && !settled.running ? [] : wifi.networks.slice(0, 6)
        ListRow {
            id: row
            required property var modelData
            icon: wifi.signalIcon(modelData)
            iconFilled: modelData.connected
            label: modelData.name || "Hidden network"
            help: wifi.status(modelData)
            helpColor: wifi.failedNet === modelData.name ? Colors.error : Colors.on_surface_variant
            picked: modelData.connected
            clickable: !modelData.connected
            onClicked: { wifi.pick(modelData); if (wifi.asking === modelData.name) Qt.callLater(psk.focusInput) }
            Connections {
                target: row.modelData
                function onConnectionFailed(reason) { wifi.failed(row.modelData, reason); mascot.react("wrong") }
            }
            under: RowLayout {
                visible: wifi.asking === row.modelData.name
                Layout.fillWidth: true
                spacing: 8
                TextField {
                    id: psk
                    property bool open: false
                    Layout.fillWidth: true
                    label: "Password"
                    echoMode: open ? TextInput.Normal : TextInput.Password
                    onSubmitted: t => { if (t) { wifi.join(row.modelData, t); psk.clear() } }
                }
                IconButton { icon: psk.open ? "visibility_off" : "visibility"; tip: psk.open ? "Hide it" : "Show it"; onClicked: psk.open = !psk.open }
                Button { text: "Connect"; onClicked: psk.submitted(psk.typed) }
            }
        }
    }
    Timer { id: settled; interval: 1500; running: !!wifi.current }      // (the tick is seen before the list goes)

    // ── 3: Bluetooth ──
    Heading { text: "Bluetooth" }
    ListRow {
        id: bt
        readonly property var b: page.now ? page.now.bluetooth : { adapter: false, on: false, blocked: "" }
        icon: b.adapter && b.on ? "bluetooth" : "bluetooth_disabled"
        label: !page.now ? "Looking…" : !b.adapter ? "No Bluetooth here" : b.on ? "On" : "Off"
        help: app.basics.failed.bluetooth ? app.basics.failed.bluetooth
            : !page.now ? ""
            : !b.adapter ? "This computer has no Bluetooth adapter, so there's nothing to turn on"
            : b.blocked === "hard" ? "A switch or a key on this computer keeps it off"
            : b.on ? "For headphones, mice, keyboards and controllers"
            : page.nixos ? "In your NixOS config: hardware.bluetooth.enable = true;"
            : "Headphones, mice, keyboards and controllers need it"
        helpColor: app.basics.failed.bluetooth ? Colors.error : Colors.on_surface_variant
        Button { visible: bt.b.adapter && bt.b.on; variant: "tonal"; text: "Pair a device"; onClicked: app.settingsAt("bluetooth") }
        Tick { visible: bt.b.adapter && bt.b.on }
        Button {
            visible: page.arch && bt.b.adapter && !bt.b.on && bt.b.blocked !== "hard"
            enabled: !page.busy
            text: "Turn on"
            onClicked: app.basics.bluetooth({ title: "Turn Bluetooth on", verb: "Turn on", icon: "bluetooth", body: "It starts now, and with every start of this computer. The desktop's shell starts again to see it: your windows stay." })
        }
    }

    // ── 4: the browser ──
    Heading { text: "Web browser" }
    ListRow {
        visible: !page.now || !!page.yours && !page.choosing || page.noBrowser || !!app.basics.failed.browser || page.nixos && !page.yours && page.offer.length === 0
        appIcon: page.yours && !page.noBrowser ? page.yours.icon || page.yours.id : ""
        icon: "public"
        label: !page.now ? "Looking…" : page.yours && !page.noBrowser ? page.yours.name : page.nixos ? "None yet" : page.noBrowser ? "None for now" : "Not installed"
        help: app.basics.failed.browser ? app.basics.failed.browser
            : !page.now ? ""
            : page.yours && !page.noBrowser ? "Links open in it, and so does Super + W"
            : page.nixos ? "On NixOS programs go into your config: NixOS Manager adds one for you"
            : "Super + W asks again when you want one"
        helpColor: app.basics.failed.browser ? Colors.error : Colors.on_surface_variant
        Button { visible: page.nixos && !page.yours; variant: "tonal"; text: "NixOS Manager"; onClicked: app.run([app.dotfiles + "/scripts/nixos", "packages"]) }
        Button { visible: (!!page.yours && page.offer.length > 1 || page.noBrowser) && !page.busy; variant: "text"; text: "Change"; onClicked: { page.noBrowser = false; page.choosing = true } }
        Tick { visible: !!page.yours && !page.noBrowser }
    }
    Repeater {
        model: page.noBrowser || page.yours && !page.choosing ? [] : page.offer
        ListRow {
            id: one
            required property var modelData
            readonly property bool coming: app.basics.which === modelData.id
            appIcon: modelData.icon || modelData.id      // (none found: its first letter)
            label: modelData.name
            help: coming ? app.basics.doing || "Getting it" : modelData.say
            picked: coming || page.yours === modelData
            clickable: !page.busy && (modelData.installed || page.online)
            opacity: clickable || coming ? 1 : 0.6
            onClicked: modelData.installed ? app.basics.use(modelData) : app.basics.install(modelData, {
                title: "Install " + modelData.name, verb: "Install", icon: "download",
                body: "It comes from Arch's own packages" + (modelData.size ? ", a download of " + modelData.size : "") + ". Links open in it then, and so does Super + W."
            })
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Colors.on_surface_variant; text: one.modelData.installed ? "Installed" : page.online ? one.modelData.size : "Once you're online" }
        }
    }
    ListRow {
        visible: page.arch && !page.yours && !page.noBrowser
        icon: "block"
        label: "None for now"
        help: "Nothing is installed"
        clickable: !page.busy
        onClicked: page.noBrowser = true
    }
}
