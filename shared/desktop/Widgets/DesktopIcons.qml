import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../desktop.js" as Desk

// What is in the Desktop folder (~/Desktop), on the wallpaper: folders, apps and files. As on a phone, a click
// opens one, a folder right there (DesktopFolder.qml); dragging puts it in another place, into a folder, or an
// app on an app to make a folder of the two. A right-click has the rest (DesktopMenu.qml).
// An app is its .desktop file, as in every other desktop, so a file manager shows the same.
PanelWindow {
    id: window
    readonly property bool active: Vars.desktopIconsEnabled && !Vars.gameMode
    visible: active && folder !== ""
    color: "transparent"

    WlrLayershell.namespace: "quickshell-widgets-icons"
    WlrLayershell.layer: DesktopEdit.raised ? WlrLayer.Overlay : WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    // the mouse is taken on the icons only: the rest is the wallpaper's and the other widgets'
    mask: Region { id: spots; item: first }
    function respot() {
        const out = []
        for (let i = 0; i < tiles.count; i++) { const t = tiles.itemAt(i); if (t) out.push(t.area) }
        spots.regions = out
    }

    property alias glassScene: scene
    GlassScene { id: scene; widget: true }

    // ── the folder ──
    property string folder: ""
    Process {
        running: true
        command: ["sh", "-c", 'd=$(xdg-user-dir DESKTOP 2>/dev/null); [ -n "$d" ] && [ "$d" != "$HOME" ] || d=$HOME/Desktop; mkdir -p "$d"; printf %s "$d"']
        stdout: StdioCollector { onStreamFinished: window.folder = text }
    }
    DesktopList { id: list; path: window.active ? window.folder : "" }
    readonly property var files: list.files

    // ── the places ──
    // on a grid, or (`free`) anywhere. Each keeps its own places, so going back and forth loses neither
    readonly property bool free: Vars.desktopIconsPlacement === "Free"
    readonly property int tileW: 108
    readonly property int tileH: 124
    readonly property int cellW: tileW + Vars.desktopIconsSpacing
    readonly property int cellH: tileH + Vars.desktopIconsSpacing
    readonly property int edge: 24
    readonly property int cols: Math.max(1, Math.floor((width - 2 * edge) / cellW))
    readonly property int rows: Math.max(1, Math.floor((height - 2 * edge) / cellH))
    // the cells under a widget (`others`: their windows) or under Puffy's pill: the icons go round them
    property var others: []
    readonly property var full: {
        const out = others.filter(w => w.visible && w.screen === screen && w.mask).reduce((all, w) => all.concat(w.boxes || [w.mask.item]), []).filter(i => i)
            .map(i => ({ x: i.x, y: i.y, width: i.width * i.scale, height: i.height * i.scale }))
        if (Theme.masked) {
            const side = Vars.pillPosition, long = side === "Left" || side === "Right", w = long ? 110 : 340, h = long ? 230 : 70
            out.push({ x: side === "Left" ? 0 : side === "Right" ? width - w : (width - w) / 2, y: side === "Bottom" ? height - h : long ? (height - h) / 2 : 0, width: w, height: h })
        }
        return Desk.covered(out, edge, cellW, cellH, cols, rows)
    }
    // (what was put somewhere by hand; the rest wait on the grid, clear of it)
    readonly property var loose: free ? files.map(f => f.name).filter(n => store.spots[n]) : []
    readonly property var cells: Desk.arrange(files.map(f => f.name).filter(n => loose.indexOf(n) < 0), store.places, cols, rows, Object.assign({}, full,
        Desk.covered(loose.map(n => ({ x: store.spots[n][0], y: store.spots[n][1], width: tileW, height: tileH })), edge, cellW, cellH, cols, rows)))
    // a tile's corner, null while it has no place
    function spotOf(name) {
        if (loose.indexOf(name) >= 0) return Qt.point(Math.max(0, Math.min(width - tileW, store.spots[name][0])), Math.max(0, Math.min(height - tileH, store.spots[name][1])))
        const c = cells[name]
        return c ? Qt.point(edge + c[0] * cellW, edge + c[1] * cellH) : null
    }
    // the cell a tile's corner at x, y is over
    function cellAt(x, y) {
        return [Math.max(0, Math.min(cols - 1, Math.round((x - edge) / cellW))), Math.max(0, Math.min(rows - 1, Math.round((y - edge) / cellH)))]
    }
    // `name` goes to x, y (on the grid: the nearest free cell), and the others stay where they are
    function put(name, x, y) {
        const p = {}
        if (free) {
            for (const f of files) { const s = spotOf(f.name); if (s) p[f.name] = [Math.round(s.x), Math.round(s.y)] }
            p[name] = [Math.round(x), Math.round(y)]
            store.spots = p
            return
        }
        const rest = Object.assign({}, cells)
        delete rest[name]
        const cell = Desk.nearest(cellAt(x, y), rest, cols, rows, full)
        if (cell) store.places = Object.assign(p, rest, { [name]: cell })
    }
    // `name` takes the place `of` has
    function inherit(name, of) {
        if (store.places[of] || cells[of]) store.places = Object.assign({}, store.places, { [name]: cells[of] || store.places[of] })
        if (store.spots[of]) store.spots = Object.assign({}, store.spots, { [name]: store.spots[of] })
    }
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-desktop.json"
        blockLoading: true
        printErrors: false
        onAdapterUpdated: writeAdapter()
        JsonAdapter { id: store; property var places: ({}); property var spots: ({}) }
    }

    // ── what can be done ──
    function sh(script, ...args) { Quickshell.execDetached(["sh", "-c", script, "sh"].concat(args)) }
    function pathOf(name) { return folder + "/" + name }
    // (`of`: a DesktopFace)
    function open(of) {
        Sounds.play("tap")
        if (of.entry) of.entry.execute()
        // (a launcher that isn't an installed app, a game's from Steam: only one marked as a program is run)
        else if (of.app) sh('if [ -x "$1" ]; then exec gio launch "$1"; else exec xdg-open "$1"; fi', of.path)
        else Quickshell.execDetached(["xdg-open", of.path])
    }
    // (names are where things are in the Desktop folder: "Games/steam.desktop")
    function newFolder(name) { sh('mkdir -- "$1"', pathOf(name)) }
    function rename(name, to) {
        if (to === name) return
        sh('[ -e "$2" ] || mv -nT -- "$1" "$2"', pathOf(name), pathOf(to))
        inherit(to, name)
    }
    function putInto(name, dir) { sh('[ -e "$2/$(basename "$1")" ] || mv -n -t "$2" -- "$1"', pathOf(name), pathOf(dir)) }
    function takeOut(name, x, y) {
        const base = name.replace(/^.*\//, "")
        if (files.some(f => f.name === base)) { Sounds.play("wrong"); return }
        if (x !== undefined) put(base, x, y)
        sh('[ -e "$2/$(basename "$1")" ] || mv -n -t "$2" -- "$1"', pathOf(name), folder)
    }
    // one app dropped on another: a folder of both, where that one was
    function group(name, on) {
        const dir = Desk.fresh("Folder", files.map(f => f.name))
        inherit(dir, on)
        sh('mkdir -- "$3" && mv -n -t "$3" -- "$2" "$1"', pathOf(name), pathOf(on), pathOf(dir))
    }
    function bin(name) { Quickshell.execDetached(["gio", "trash", "--", pathOf(name)]) }
    // the app's own .desktop file, linked: it stays right when the app is updated
    function addApp(id, dir) {
        sh('IFS=:; for d in "${XDG_DATA_HOME:-$HOME/.local/share}" $XDG_DATA_DIRS; do f=$d/applications/$2.desktop; [ -e "$f" ] && exec ln -s -- "$f" "$1/$2.desktop"; done', dir ? pathOf(dir) : folder, id)
    }

    // in edit mode they shrink with the wallpaper and wiggle, as the widgets do (WidgetFrame.qml)
    EditShrink { panel: window }
    property real beat: 0
    NumberAnimation on beat { from: 0; to: Math.PI * 2; duration: 280; loops: Animation.Infinite; running: DesktopEdit.on && !Vars.reduceMotion }

    // the wallpaper's own menu (a right-click on it: DesktopWidgets.qml), and a widget's
    readonly property bool menuOpen: menu.open
    Connections { target: DesktopEdit; function onAsked(on, x, y, widget, page) { menu.openAt(null, x, y, "", on, widget, page) } }
    function menuAt(on, x, y) { menu.openAt(null, x, y, "", on) }

    property string into: ""        // the folder what's dragged would go into, or the app it would share one with

    DesktopFolder { id: opened; desk: window; menu: menu; screen: window.screen }
    DesktopMenu { id: menu; desk: window; screen: window.screen }

    // with nothing on the desktop yet: where to start
    Primitives.SquircleMask {
        id: first
        visible: window.files.length === 0 && list.read
        x: window.edge + (window.tileW - width) / 2
        y: window.edge + 8
        width: visible ? 64 : 0
        height: width
        radius: Vars.corner(20)
        glass: true
        color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true)
        SymbolIcon { anchors.centerIn: parent; text: "add"; size: 32; color: Theme.primary }
        Rectangle { anchors.fill: parent; radius: Vars.corner(20); color: Theme.on_surface; opacity: firstMouse.pressed ? 0.1 : firstMouse.containsMouse ? 0.08 : 0; Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
        MouseArea {
            id: firstMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: menu.openAt(null, first.x + first.width + 8, first.y, "")
        }
    }

    Repeater {
        id: tiles
        onItemAdded: Qt.callLater(window.respot)
        onItemRemoved: Qt.callLater(window.respot)
        model: ScriptModel { objectProp: "name"; values: window.files.filter(f => window.spotOf(f.name)) }
        Item {
            id: tile
            readonly property Region area: Region { item: tile }
            required property var modelData
            readonly property string name: modelData.name
            readonly property bool dir: modelData.dir
            readonly property point spot: window.spotOf(name) || Qt.point(0, 0)
            readonly property bool taking: window.into === name

            width: window.tileW
            height: window.tileH
            z: mouse.dragging ? 2 : 1
            NumberAnimation on scale { from: Vars.reduceMotion ? 1 : 0.6; to: 1; duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast }
            rotation: mouse.dragging ? 0 : 2 * DesktopEdit.go * Math.sin(window.beat + spot.x + spot.y)
            // (an open folder has the desktop to itself: nothing shows through it)
            opacity: 1 - Math.max(0, Math.min(1, opened.go))
            Binding on x { when: !mouse.dragging; value: tile.spot.x }
            Binding on y { when: !mouse.dragging; value: tile.spot.y }
            property alias face: face
            Behavior on x { enabled: !mouse.dragging && !Vars.reduceMotion; NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            Behavior on y { enabled: !mouse.dragging && !Vars.reduceMotion; NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

            Accessible.role: Accessible.Button
            Accessible.name: face.label

            DesktopPlate {
                id: plate
                // (open, it is there and not here: one fades into the other as the folder leaves its tile, and as it lands)
                opacity: opened.dir === tile.name && !opened.fades ? Math.max(0, 1 - opened.go * 4) : 1
                anchors.horizontalCenter: parent.horizontalCenter
                y: 8
                width: 64
                height: 64
                // (a folder has the shape it opens in)
                shape: tile.dir ? opened.shape : ""
                radius: Vars.corner(20)
                place: Qt.point(tile.x + x, tile.y + y)
                color: tile.taking ? Theme.primary_container : Theme.panel
                scale: tile.taking ? 1.15 : mouse.dragging ? 1.08 : mouse.pressed ? 0.95 : mouse.containsMouse && !Vars.reduceMotion ? 1.05 : 1
                Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }

                DesktopFace {
                    id: face
                    anchors.fill: parent
                    home: window.folder
                    name: tile.name
                    dir: tile.dir
                    radius: plate.radius
                    scale: plate.shape === "" ? 1 : 0.86
                }
                // the state layer, and the ring of the one the menu is for
                Primitives.Squircle {
                    anchors.fill: parent
                    radius: plate.shape === "" ? plate.radius : width / 2
                    color: Qt.alpha(Theme.on_surface, mouse.pressed ? 0.1 : mouse.containsMouse ? 0.08 : 0)
                    Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    border.width: menu.face === face ? 2 : 0
                    border.color: Theme.primary
                }
            }
            Primitives.Squircle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 78
                width: Math.min(tile.width - 4, words.implicitWidth + 16)
                height: words.height + 6
                radius: Math.min(Vars.corner(12), height / 2)
                color: Vars.tColor(Theme.panel, Math.max(0.6, Vars.widgetOpacity), true)
                QsText {
                    id: words
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, tile.width - 20)
                    text: face.label
                    font.family: Vars.fontFamily
                    font.pixelSize: 12
                    setWeight: 600
                    color: Theme.on_surface
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
                property bool dragging: false
                property bool dropped: false     // (letting go of it is no click)
                property point from
                // what this one would go into: a folder it is over, or for an app another app right under it
                function under() {
                    for (const f of window.files) {
                        const s = f.name !== tile.name && (f.dir || face.app && /\.desktop$/.test(f.name)) ? window.spotOf(f.name) : null
                        if (s && Math.hypot(tile.x - s.x, tile.y - s.y) < (f.dir ? 54 : 36)) return f.name
                    }
                    return ""
                }
                onPressed: m => { dropped = false; from = Qt.point(m.x, m.y) }
                onPositionChanged: m => {
                    if (!(m.buttons & Qt.LeftButton)) return
                    if (!dragging && Math.hypot(m.x - from.x, m.y - from.y) < 8) return
                    dragging = true
                    tile.x += m.x - from.x
                    tile.y += m.y - from.y
                    window.into = under()
                }
                onReleased: {
                    if (!dragging) return
                    if (window.into !== "") {
                        if (window.files.some(f => f.name === window.into && f.dir)) window.putInto(tile.name, window.into)
                        else window.group(tile.name, window.into)
                    }
                    else window.put(tile.name, tile.x, tile.y)
                    Sounds.play("tap")
                    window.into = ""
                    dragging = false
                    dropped = true
                }
                onCanceled: { window.into = ""; dragging = false }
                onClicked: m => {
                    if (dropped || DesktopEdit.raised) return
                    if (m.button === Qt.RightButton) menu.openAt(face, tile.x + tile.width, tile.y + 8, "")
                    else if (tile.dir) opened.openAt(tile.name, tile.x + tile.width / 2, tile.y + 40)
                    else window.open(face)
                }
                onDoubleClicked: {}     // (a double click opens it once)
            }
        }
    }
}
