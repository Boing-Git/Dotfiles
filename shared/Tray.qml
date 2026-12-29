pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray

// The tray icons of running apps, for Dial-E's Tray control and Droplet's Tray circle (Puffy draws its own row).
//
//   Tray.items            the apps
//   Tray.nameOf(item)     Tray.use(item): what a click does, false when it only has a menu
//   Tray.rows(menu)       what's in item.menu, or in a row of it that hasChildren: entries with text, icon, enabled,
//                         checkState, triggered(). A menu answers a moment after it is first asked for: a binding
//                         (or asking again) picks the rows up
//   Tray.done()           the menus are closed: let them go
Singleton {
    id: root
    readonly property var items: SystemTray.items.values

    function nameOf(item) { return item.tooltipTitle || item.title || item.id }
    function use(item) {
        if (item.onlyMenu) return false
        item.activate()
        return true
    }

    // the menus being read, by what they belong to
    property var _open: []
    Component { id: opener; QsMenuOpener {} }
    function rows(menu) {
        if (!menu) return []
        let o = _open.find(o => o.menu === menu)
        if (!o) { o = opener.createObject(root, { menu: menu }); _open.push(o) }
        return o.children.values.filter(e => !e.isSeparator && e.text)
    }
    function label(entry) { return entry.text.replace(/_(?=\w)|&(?=\w)/g, "") }
    function done() {
        for (const o of _open) o.destroy()
        _open = []
    }
}
