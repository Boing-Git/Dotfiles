import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../desktop.js" as Desk

// The desktop icons' menu (DesktopIcons.qml): beside the icon that was right-clicked, over everything while
// it is open, so its field gets the keys. A click outside it or Escape puts it away.
PanelWindow {
    id: root
    required property var desk
    property var face: null         // the DesktopFace it is for (null: the desktop, or the folder `where`)
    property string where: ""       // new things go into this folder of it ("" the desktop itself)
    property string page: ""         // "" closed, "main", "apps", "folder", "name", "todo"; "themes", "presets", "new", "icons" (one deeper)
    property string widget: ""       // it is for this widget (its name in Settings → Widgets)
    property bool open: false
    readonly property bool shown: open && backingWindowVisible     // (its window takes a moment to come)
    readonly property bool whole: page !== "" && face === null && where === "" && widget === ""   // for the desktop itself
    property point at

    visible: open || card.up
    // (what it was for stays until it is out of sight)
    onVisibleChanged: if (!visible) { page = ""; face = null; widget = "" }
    color: "transparent"
    mask: Region { item: root.open ? outside : null }
    WlrLayershell.namespace: "quickshell-widgets"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }

    property alias glassScene: scene
    GlassScene { id: scene; widget: true; awake: root.visible }

    function openAt(of, x, y, dir, on, about, first) {
        screen = on || desk.screen; face = of; where = dir; widget = about || ""; at = Qt.point(x, y)
        if (whole0()) { Looks.load(); schemes.running = true }
        go(first || "main")
        open = true
    }
    function whole0() { return face === null && where === "" && widget === "" }
    function go(to) {
        // a page further in comes from the right, and the way back from the left
        if (open) { turn.from = to === "main" ? -24 : 24; turn.restart(); show.restart() }
        page = to
        field.text = to === "name" ? face.base : ""
        list.currentIndex = 0
        if (to === "name") field.searchInput.selectAll()
        field.forceActiveFocus()
    }
    function close() { open = false }
    readonly property bool deeper: ["themes", "presets", "new", "icons"].indexOf(page) >= 0
    readonly property string current: Looks.original(Wallpapers.shown[screen ? screen.name : ""])

    // the colour schemes there are (~/.config/color-schemes)
    property var schemeNames: []
    Process {
        id: schemes
        command: ["sh", "-c", 'cd "$HOME/.config/color-schemes" && for d in */dark; do case "${d%/dark}" in current|theme|"*") ;; *) echo "${d%/dark}";; esac; done']
        stdout: StdioCollector { onStreamFinished: root.schemeNames = text.split("\n").filter(n => n !== "") }
    }
    function scheme(name, mode) { Quickshell.execDetached(["bash", Quickshell.env("HOME") + "/.config/color-schemes/set-theme.sh", name, mode]) }
    function pretty(name) { return name.split("-").map(w => w.charAt(0).toUpperCase() + w.slice(1)).join(" ") }

    readonly property var rows: {
        if (page === "apps") {
            const q = field.text.trim().toLowerCase()
            return DesktopEntries.applications.values.filter(e => !e.noDisplay && e.name.toLowerCase().includes(q))
                .sort((a, b) => a.name.localeCompare(b.name)).map(e => ({ key: e.id, label: e.name, image: Quickshell.iconPath(e.icon, true), run: () => { desk.addApp(e.id, where); Sounds.play("tap"); if (where === "") close() } }))
        }
        const back = { key: "back", icon: "arrow_back", label: { themes: "Colors & themes", presets: "Presets", "new": "New", icons: "Desktop icons" }[page], run: () => go("main") }
        const more = (key, icon, label) => ({ key: key, icon: icon, label: label, more: true, run: () => go(key) })
        if (page === "themes") return [back,
            { key: "dark", icon: "dark_mode", label: "Dark", on: Theme.mode === "dark", run: () => Theme.setMode("dark") },
            { key: "light", icon: "light_mode", label: "Light", on: Theme.mode === "light", run: () => Theme.setMode("light") }]
            .concat(schemeNames.map(n => ({ key: "s:" + n, icon: "palette", label: pretty(n), on: Theme.scheme === n, run: () => scheme(n, Theme.mode) })))
            .concat([{ key: "all", icon: "tune", label: "More colours", run: () => { close(); app("theme") } }])
        if (page === "presets") return [back, { key: "save", icon: "bookmark_add", label: "Save this look", run: () => Looks.save() }]
            .concat(Looks.presets.map(p => ({ key: p.id, icon: "bookmark", label: p.name, look: p, run: () => { Looks.apply(p); close() } })))
        if (page === "new") return [back, { key: "folder", icon: "create_new_folder", label: "Folder", run: () => go("folder") }, { key: "apps", icon: "apps", label: "App", run: () => go("apps") },
            { key: "todo", icon: "checklist", label: "Something to do", run: () => go("todo") }]
        if (page === "icons") return [back,
            { key: "show", icon: "visibility", label: "Show them", on: Vars.desktopIconsEnabled, run: () => DesktopEdit.write("desktopIconsEnabled", !Vars.desktopIconsEnabled) },
            { key: "grid", icon: "grid_on", label: "On a grid", on: Vars.desktopIconsPlacement === "Grid", run: () => DesktopEdit.write("desktopIconsPlacement", "Grid") },
            { key: "free", icon: "gesture", label: "Anywhere", on: Vars.desktopIconsPlacement === "Free", run: () => DesktopEdit.write("desktopIconsPlacement", "Free") },
            { key: "set", icon: "tune", label: "More", run: () => { close(); DesktopEdit.settings("Desktop icons") } }]
        if (page !== "main") return []
        const edit = { key: "edit", icon: "edit", label: "Edit layout", run: () => { close(); DesktopEdit.start() } }
        if (widget !== "") { const w = DesktopEdit.widgets.find(x => x.name === widget); return [
            { key: "settings", icon: "settings", label: widget + " settings", run: () => { const n = widget; close(); DesktopEdit.settings(n) } }, edit,
            { key: "hide", icon: "visibility_off", label: "Hide it", run: () => { close(); DesktopEdit.write(w.key, false) } }] }
        if (whole) return [more("themes", "palette", "Colors & themes"), more("presets", "style", "Presets"), edit, more("new", "add", "New"), more("icons", "apps", "Desktop icons"),
            { key: "settings", icon: "settings", label: "Settings", run: () => { close(); app("") } }]
        const t = face, out = []
        if (t && !t.dir) out.push({ key: "open", icon: "open_in_new", label: "Open", run: () => { desk.open(t); close() } })
        if (t && !t.app) out.push({ key: "name", icon: "edit", label: "Rename", run: () => go("name") })
        if (t && t.dir) out.push({ key: "into", icon: "add", label: "Add apps to it", run: () => { where = t.name; go("apps") } })
        if (t && t.name !== t.base) out.push({ key: "out", icon: "drive_file_move_outline", label: "Take it out", run: () => { desk.takeOut(t.name); close() } })
        out.push({ key: "folder", icon: "create_new_folder", label: "New folder", run: () => go("folder") },
                 { key: "apps", icon: "apps", label: where === "" ? "Add an app" : "Add apps", run: () => go("apps") })
        if (t) out.push({ key: "bin", icon: "delete", label: t.app ? "Remove from desktop" : "Move to the bin", run: () => { desk.bin(t.name); close() } })
        return out
    }
    function app(page) { Quickshell.execDetached([Looks.scripts + "settings", page]) }
    function enter() {
        if (!open) return
        if (page === "todo") { DesktopNotes.add(field.text); if (widget !== "") close(); else go("todo"); return }
        if (page === "main" || page === "apps" || deeper) { if (rows[list.currentIndex]) rows[list.currentIndex].run(); return }
        const name = Desk.clean(field.text)
        const dir = page === "name" ? face.name.slice(0, face.name.length - face.base.length) : where === "" ? "" : where + "/"
        if (name === "" || dir === "" && desk.files.some(f => f.name === name) && !(page === "name" && name === face.name)) { shake.restart(); return }
        if (page === "folder") desk.newFolder(dir + name)
        else desk.rename(face.name, dir + name)
        close()
    }

    MouseArea { id: outside; anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: root.close() }

    Primitives.Unfold {
        id: card
        open: root.shown
        from: Qt.point(root.at.x - x, root.at.y - y)
        readonly property real radius: Vars.corner(24)
        readonly property bool typing: root.page !== "main" && !root.deeper
        // the wallpapers stand over the desktop's own menu
        readonly property real above: root.whole && root.page === "main" && Looks.wallpapers.length > 0 ? 120 : 0
        // the presets are pictures of the desktop: they get the room
        readonly property bool wide: root.page === "presets"
        readonly property real pictureH: Math.round((384 - 28) * 9 / 16)
        x: root.whole ? Math.max(12, Math.min(root.at.x, root.width - width - 12)) : root.at.x + width + 12 > root.width ? Math.max(12, root.at.x - width - 116) : root.at.x
        y: Math.max(12, Math.min(root.at.y, root.height - height - 12))
        width: wide ? 384 : typing ? 300 : root.whole || root.widget !== "" ? 284 : 232
        Behavior on width { enabled: card.up && !Vars.reduceMotion; NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        height: (typing ? 64 : 0) + above + (list.count > 0 ? list.height + 8 : none.visible ? 40 : 0) + 8
        Behavior on height { enabled: card.up && !Vars.reduceMotion; NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        Primitives.SquircleMask { anchors.fill: parent; radius: card.radius; glass: true; color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true) }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
        Primitives.Shake { id: shake; target: nudge; amplitude: 6 }
        NumberAnimation { id: turn; target: nudge; property: "x"; to: 0; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customEmphasizedDecelerate }
        NumberAnimation { id: show; target: list; property: "opacity"; from: 0; to: 1; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }

        Item {
            id: held
            anchors.fill: parent
            enabled: root.open
            opacity: root.shown ? 1 : 0
            Primitives.PanelFade on opacity {}
            transform: Translate { id: nudge }

            Primitives.SearchBar {
                id: field
                x: 8; y: 8
                width: parent.width - 16
                height: 56
                // (on the first page it only takes the keys)
                opacity: card.typing ? 1 : 0
                enabled: root.open
                showIcon: true
                iconText: root.page === "apps" ? "search" : root.page === "folder" ? "create_new_folder" : root.page === "todo" ? "checklist" : "edit"
                placeholderText: root.page === "apps" ? "Which app?" : root.page === "todo" ? "What is there to do?" : "Its name"
                containerPadding: 8
                onTextChanged: list.currentIndex = 0
                onReturnPressed: root.enter()
                onEscapePressed: if (root.deeper) root.go("main"); else root.close()
                onDownPressed: list.incrementCurrentIndex()
                onUpPressed: list.decrementCurrentIndex()
            }

            Primitives.HeroCarousel {
                id: walls
                x: 6; y: 6
                width: parent.width - 12
                height: 116
                visible: card.above > 0
                horizontal: true
                thick: 112
                clip: true
                bare: true
                itemSize: 64             // (three fit: 132 + 64 + 64 and the gaps)
                heroSize: 132
                gap: 4
                heroFill: false
                dwell: 2000000000        // (nothing on their backs)
                model: visible ? Looks.wallpapers : []
                onCountChanged: if (count > 0) jump(Math.max(0, Looks.wallpapers.indexOf(root.current)))
                onActivated: (i, path) => { goTo(i); Sounds.play("tap"); Looks.wear(path) }
                onEscaped: root.close()
                onSearchWanted: field.forceActiveFocus()
                front: Component {
                    Item {
                        id: picture
                        readonly property string path: parent ? parent.itemData : ""
                        readonly property bool hovered: parent ? parent.hovered : false
                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: Primitives.SquircleCut { radius: Vars.corner(Math.min(picture.width, picture.height) * 0.3) }
                            Rectangle { anchors.fill: parent; color: Theme.surface_container_highest }
                            // (as wide as the hero: a narrow one shows the middle of it)
                            Image {
                                anchors.centerIn: parent
                                width: 200; height: parent.height
                                source: Looks.thumb(picture.path); sourceSize: Qt.size(400, 250); retainWhileLoading: true
                                fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true
                                scale: picture.hovered && !Vars.reduceMotion ? 1.08 : 1
                                Behavior on scale { NumberAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                            }
                            Rectangle { anchors.fill: parent; color: "white"; opacity: picture.hovered ? 0.1 : 0; Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
                        }
                        Primitives.Squircle {
                            x: 8; anchors { bottom: parent.bottom; bottomMargin: 8 }
                            visible: picture.path === root.current && picture.width > 44
                            width: 28; height: 28; radius: 14
                            color: Theme.primary
                            SymbolIcon { anchors.centerIn: parent; text: "check"; size: 18; color: Theme.on_primary }
                        }
                    }
                }
            }

            QsText {
                id: none
                visible: root.page === "apps" && list.count === 0
                x: 24; y: 76
                text: "No app is called that"
                font.family: Vars.fontFamily
                font.pixelSize: 14
                setWeight: 600
                color: Theme.on_surface_variant
            }
            ListView {
                id: list
                x: 8
                y: (card.typing ? 72 : 8) + card.above
                width: parent.width - 16
                // (summed up: with rows of two heights the list itself only guesses)
                height: Math.min(root.rows.reduce((h, r) => h + (r.look ? card.pictureH + 56 : 48) + 2, -2), card.wide ? Math.max(350, root.height * 0.68) : 7 * 50)
                clip: true
                spacing: 2
                model: root.rows
                delegate: Primitives.GroupedListItem {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: modelData.look ? card.pictureH + 56 : 48
                    isFirst: index === 0
                    isLast: index === list.count - 1
                    baseRadius: Math.max(0, card.radius - 8)
                    selected: ListView.isCurrentItem
                    activeFocusOnTab: false
                    hoverLit: false
                    onPointed: list.currentIndex = index
                    onClicked: modelData.run()
                    Accessible.role: Accessible.MenuItem
                    Accessible.name: modelData.label
                    Loader { x: 6; y: 6; width: parent.width - 12; height: card.pictureH; active: !!row.modelData.look; sourceComponent: LookPreview { look: row.modelData.look; radius: Math.max(0, row.baseRadius - 6) } }
                    Item {
                        id: mark
                        x: 14
                        y: parent.height - 36
                        width: 24; height: 24
                        SymbolIcon { anchors.centerIn: parent; visible: !row.modelData.image; text: row.modelData.icon || "apps"; size: 22; color: Theme.on_surface_variant }
                        Image { anchors.fill: parent; visible: !!row.modelData.image; source: row.modelData.image || ""; sourceSize: Qt.size(48, 48); mipmap: true }
                    }
                    SymbolIcon { id: tail; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } visible: !!row.modelData.more || !!row.modelData.on; text: row.modelData.more ? "chevron_right" : "check"; size: 20; color: row.modelData.on ? Theme.primary : Theme.on_surface_variant }
                    QsText {
                        anchors { left: mark.right; leftMargin: 12; right: parent.right; rightMargin: tail.visible ? 40 : 12; verticalCenter: mark.verticalCenter }
                        text: row.modelData.label
                        font.family: Vars.fontFamily
                        font.pixelSize: 14
                        setWeight: 600
                        color: row.selected ? Theme.on_secondary_container : Theme.on_surface
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
