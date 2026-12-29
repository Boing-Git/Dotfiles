import QtQuick
import Quickshell
import ".."
import "../primitive"

// The Tray control of the control center: the running apps that keep an icon there (shared/Tray.qml), on the ring only
// while there are any. ControlCenter.qml uses `control`.
//
//   app pill    click: open it (or its menu, when it only has one)    right-click: its menu, in the pills' place
//   menu pill   click: does it, or goes into it (an arrow); Back comes out
Item {
    id: tray
    required property var dial

    // the menus gone into, the last one showing ([]: the apps)
    property var path: []
    readonly property bool active: dial.open && !!dial.currentControl && dial.currentControl.key === "tray"
    onActiveChanged: if (!active) { path = []; Tray.done() }

    // (lands on the first row, past Back)
    function into(menu) { path = path.concat([menu]); dial.turnInner(0, 1) }
    function back() { path = path.slice(0, -1); dial.turnInner(1, 0) }
    function finish() { tray.dial.open = false }

    readonly property var control: ({
        key: "tray",
        label: "Tray",
        icon: "inbox",
        shape: "Bun",
        shapeSelected: "PuffyDiamond",
        on: false,
        toggle: () => {},
        devices: () => {
            const pill = o => Object.assign({ shape: "Circle", on: false, status: "none" }, o)
            if (tray.path.length === 0) return Tray.items.map(i => pill({
                label: Tray.nameOf(i), icon: "apps", image: i.icon, badgeIcon: i.onlyMenu ? "menu" : "open_in_new",
                activate: () => { if (Tray.use(i)) tray.finish(); else tray.into(i.menu) },
                secondary: () => { if (i.hasMenu) tray.into(i.menu) }
            }))
            return [pill({ label: "Back", icon: "arrow_back", activate: () => tray.back(), secondary: () => tray.back() })].concat(
                Tray.rows(tray.path[tray.path.length - 1]).map(e => pill({
                    label: Tray.label(e) + (e.enabled ? "" : " (not now)"), image: e.icon,
                    icon: e.hasChildren ? "chevron_right" : e.checkState === Qt.Checked ? "check" : "radio_button_unchecked",
                    on: e.checkState === Qt.Checked,
                    activate: () => {
                        if (!e.enabled) return
                        if (e.hasChildren) { tray.into(e); return }
                        e.triggered()
                        tray.finish()
                    }
                })))
        }
    })
}
