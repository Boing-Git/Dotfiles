import QtQuick
import ".."
import "../primitive"

// The Notifications control of the control center: everything that's waiting (Notifs.qml).
// The tile switches Do not disturb; the inner ring has a pill per app that sent
// something (wearing that app's shape, its badge counting what it sent), then Clear all;
// the tick ring in the knobs' place turns through that app's notifications; and the
// middle of the dial shows the one you're on: its picture, who and when, and its words.
// ControlCenter.qml uses `control`.
//
//   app pill     click: what the notification is for (most apps: come to the front)
//                right-click / Delete: dismiss the one showing
//                pull it off the ring and flick it away: dismiss all of that app's
//   its buttons  the pills after it: the notification's own (Reply, Snooze…)
Item {
    id: notify

    required property var dial

    // ★ the card's and the dial's sizes while this is selected: controlcenter/ReaderSettings.qml ★
    readonly property var cfg: ReaderSettings { liveSize: notify.dial.layoutSize; sweepDeg: notify.dial.sweepDeg }

    // the dial is open on this control: what's here has been looked at
    readonly property bool active: dial.open && dial.inNotify
    onActiveChanged: if (active) Notifs.markSeen(); else shownAt = {}
    Connections {
        target: Notifs
        function onArrived() { if (notify.active) Qt.callLater(Notifs.markSeen) }
    }

    // ── what's selected ── the app at the mark, and which of its notifications
    readonly property var groups: Notifs.apps
    // the ring's pills: each app's, then the buttons of the one of its notifications that shows
    readonly property var pills: {
        const out = []
        groups.forEach((g, at) => {
            out.push({ at: at })
            for (const b of Notifs.buttons(shownOf(g))) out.push({ at: at, button: b })
        })
        return out
    }
    function shownOf(g) { return g.items[Math.min(shownAt[g.key] || 0, g.items.length - 1)] }
    readonly property var pill: pills[dial.innerIndex] || null
    readonly property var group: (active || dial.inNotify) && pill ? (groups[pill.at] || null) : null
    readonly property string groupKey: group ? group.key : ""

    // which of each app's notifications is showing (0 = its newest), by the app's key; back to
    // the newest when the dial closes
    property var shownAt: ({})
    readonly property int shownIndex: shownAt[groupKey] || 0
    readonly property var shown: group ? shownOf(group) : null
    readonly property var info: Notifs.info(shown)

    // ── the value the tick ring turns ── which of the app's notifications (see KnobRing):
    // one tick each, the newest first; nothing to turn when there's only one
    QtObject {
        id: which
        readonly property int count: notify.group ? notify.group.items.length : 0
        readonly property bool available: count > 1
        readonly property int steps: Math.max(1, count - 1)
        readonly property real value: Math.min(notify.shownIndex, steps) / steps
        readonly property bool muted: false
        readonly property bool locked: false
        readonly property string icon: notify.info.symbol
        readonly property string text: (Math.min(notify.shownIndex, steps) + 1) + "/" + count
        readonly property string subject: notify.groupKey

        // a few ticks spread wide, many packed closer; a long one every fifth
        readonly property real tickDeg: Math.max(3, Math.min(9, 40 / steps))
        readonly property int major: 5
        function set(v) { notify.shownAt = Object.assign({}, notify.shownAt, { [notify.groupKey]: Math.round(v * steps) }) }
    }

    // the tile's icon: off, something waiting, or nothing
    readonly property string tileIcon: Prefs.dnd ? "notifications_off"
        : Notifs.count > 0 ? "notifications_unread" : "notifications"

    // ── the card in the middle ──
    property Component corner: Component {
        ReaderCard {
            dial: notify.dial
            cfg: notify.cfg
            shape: notify.shown ? notify.info.shape : "Circle"
            fill: notify.info.urgent ? Roles.error_container : notify.shown ? Roles.primary_container : Roles.surface_container_high
            ink: notify.info.urgent ? Roles.on_error_container : notify.shown ? Roles.on_primary_container : Roles.on_surface_variant
            image: notify.info.image
            symbol: notify.shown ? notify.info.symbol : Notifs.count > 0 ? "clear_all" : Prefs.dnd ? "notifications_off" : "notifications_none"
            note: notify.shown ? notify.info.app + (notify.info.age !== "" ? "  ·  " + notify.info.age : "") : ""
            title: notify.shown ? notify.info.summary : Notifs.count > 0 ? "Clear all" : "All caught up"
            body: notify.shown ? notify.info.body : Prefs.dnd ? "Do not disturb is on: nothing pops out" : ""
        }
    }

    readonly property var control: ({
        key: "notify",
        label: "Notifications",
        icon: notify.tileIcon,
        shape: "Arch",
        shapeSelected: "SoftBurst",

        // on = notifications pop out; the tile switches Do not disturb
        on: !Prefs.dnd,
        toggle: () => Shared.set("dnd", !Shared.dnd),
        size: notify.cfg.dialSize,
        dateIcon: false,
        // nothing waiting: no card (the inner ring says so)
        corner: Notifs.count > 0 ? notify.corner : null,
        value: which,
        hint: "notifyCenter",

        // its own control center settings while selected (ReaderSettings → controlCenter)
        settings: notify.cfg.controlCenter,

        // a pill per app, most recent first, then Clear all
        devices: () => {
            const apps = notify.pills.map(p => p.button ? {
                label: p.button.text, icon: "smart_button", shape: "Circle", on: false, status: "none", badgeIcon: "touch_app",
                activate: () => p.button.press()
            } : (g => ({
                label: g.name,
                icon: Notifs.symbolOf(g.items[0]),
                iconShape: g.shape,
                shape: "Circle",
                on: false,
                status: "none",
                badgeText: g.items.length,
                activate: () => Notifs.open(notify.shown),
                secondary: () => Notifs.dismiss(notify.shown),

                // flick it away: all of that app's go
                drag: "device",
                fling: () => Notifs.dismissApp(g.key)
            }))(notify.groups[p.at]))
            // nothing waiting: one pill that says so
            if (apps.length === 0) return [{
                label: Prefs.dnd ? "All clear · Do not disturb" : "All clear",
                icon: Prefs.dnd ? "notifications_off" : "done_all",
                shape: "Circle", on: false, status: "none",
                activate: () => {}
            }]
            return apps.concat([{
                label: "Clear all", icon: "clear_all", shape: "Circle", on: false, status: "none",
                badgeIcon: "delete_sweep",
                activate: () => Notifs.dismissAll()
            }])
        }
    })
}
