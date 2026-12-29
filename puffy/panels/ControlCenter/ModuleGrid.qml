import QtQuick
import QtQuick.Layouts
import Quickshell
import QtCore
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Hyprland
import Quickshell.Io
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives
import "../../dial-e/primitive" as DialE

ColumnLayout {
    id: moduleGridRoot
    
    property bool isEditorMode: false
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    property bool systemModeIsDark: Theme.surface.r < 0.5

    // Game Mode and System Mode both round-trip through the omniformis CLI and then a full
    // shell restart to actually apply, so the real gameMode/systemModeIsDark values above don't
    // change for up to ~1s after a click — long enough that the tile looked like it ignored the
    // click. These give instant feedback instead and clear themselves the moment the real value
    // catches up (or after staleTimeout, if the restart never happens for some reason), so they
    // can't get stuck showing a stale state.
    property var gameModePending: null
    property bool effectiveGameMode: gameModePending !== null ? gameModePending : gameMode
    onGameModeChanged: gameModePending = null
    property var systemModeDarkPending: null
    property bool effectiveSystemModeIsDark: systemModeDarkPending !== null ? systemModeDarkPending : systemModeIsDark
    onSystemModeIsDarkChanged: systemModeDarkPending = null
    Timer {
        interval: 5000
        running: moduleGridRoot.gameModePending !== null || moduleGridRoot.systemModeDarkPending !== null
        onTriggered: {
            moduleGridRoot.gameModePending = null;
            moduleGridRoot.systemModeDarkPending = null;
        }
    }
    signal subMenuRequested(string menuName)
    property point home: Qt.point(0, 0)     // the middle of the tile whose page was asked for
    signal openColorSchemeRequested()
    signal openSettingsRequested()
    signal openWallpaperRequested()
    signal openOverviewRequested()
    signal openGameLibraryRequested()
    signal openCheatSheetRequested()
    
    // External states for some modules
    property var audioNode: Pipewire.defaultAudioSink
    property var wifiDevice: Networking.devices.values.find(d => d.type === DeviceType.Wifi)
    readonly property bool wifiOn: !!wifiDevice && Networking.wifiEnabled
    property var activeNet: wifiDevice ? wifiDevice.networks.values.find(n => n.connected) : null
    property var signal: activeNet ? activeNet.signalStrength : 0

    readonly property string wifiIcon: {
        if (!wifiOn) return "\ue1da"; 
        if (!activeNet) return "\uf067"; 
        let tier = Vars.wifiTier(signal);
        let icons = ["\ue1ba", "\uebe4", "\uebd6", "\ue1d8"];
        return icons[tier];
    }

    property var adapter: Bluetooth.defaultAdapter
    property bool adapterState: adapter ? adapter.enabled : false
    property var connectDevice: adapter ? adapter.devices.values.find(d => d.connected) : null
    
    property int connectedBluetoothCount: {
        if (!adapter) return 0;
        let count = 0;
        for (let i = 0; i < adapter.devices.values.length; i++) {
            if (adapter.devices.values[i].connected) count++;
        }
        return count;
    }

    readonly property string bluetoothIcon: {
        if (!adapterState) return "\ue1a9";
        if (!connectDevice) return "\ue1a7";
        return "\ue1a8";
    }

    // Disk usage: kept at grid level (not inside the submenu) so the collapsed tile's subtitle
    // stays live even while the submenu is closed, same "total" row DiskMenu.qml's detailed list
    // excludes to avoid double-counting.
    property var diskRows: []
    property string diskSummary: ""

    Process {
        id: diskUsageProc
        command: ["df", "-B1", "--output=target,size,used,avail,pcent", "--total", "-x", "tmpfs", "-x", "devtmpfs", "-x", "squashfs", "-x", "overlay"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.trim().split("\n");
                var rows = [];
                var totalLine = null;
                for (var i = 1; i < lines.length; i++) {
                    var parts = lines[i].trim().split(/\s+/);
                    if (parts.length < 5) continue;
                    var pcent = parts[4].replace("%", "");
                    var rowSize = parseFloat(parts[1]) || 0;
                    // Skip tiny pseudo-mounts (e.g. the EFI variables partition) that clutter the
                    // list without being a filesystem anyone cares about the free space on.
                    if (parts[0] !== "total" && rowSize < 104857600) continue;
                    var row = {
                        target: parts[0],
                        size: rowSize,
                        used: parseFloat(parts[2]) || 0,
                        avail: parseFloat(parts[3]) || 0,
                        percent: parseFloat(pcent) || 0
                    };
                    if (row.target === "total") totalLine = row;
                    else rows.push(row);
                }
                moduleGridRoot.diskRows = rows;
                if (totalLine) {
                    var freeGb = (totalLine.avail / 1073741824).toFixed(0);
                    var totalGb = (totalLine.size / 1073741824).toFixed(0);
                    moduleGridRoot.diskSummary = freeGb + " GB free of " + totalGb + " GB";
                } else {
                    moduleGridRoot.diskSummary = "";
                }
            }
        }
    }

    Timer {
        interval: 30000
        running: moduleGridRoot.visible
        repeat: true
        triggeredOnStart: true
        onTriggered: diskUsageProc.running = true
    }

    // ── the tiles ── every module there is; the ones on the grid in `order` ({ moduleId,
    // colSpan }), the rest wait in the stash under it while editing (ModuleStore.qml)
    readonly property var allModules: ["wifi", "bluetooth", "audio", "display", "peace", "color", "wallpaper", "overview", "game_mode", "system_mode", "game_library", "disk", "cheat_sheet"]
    property var order: []
    function isOn(id) { return order.some(t => t.moduleId === id) }

    // (Settings → Puffy → Layout → Control centre grid) columns × rows, as "4x3"
    readonly property var gridSize: {
        const m = String(Vars.controlCenterGrid || "").match(/^(\d+)x(\d+)$/)
        return m ? [Math.max(3, Math.min(8, +m[1])), Math.max(1, Math.min(8, +m[2]))] : [4, 4]
    }
    readonly property int cols: gridSize[0]
    readonly property int rows: gridSize[1]
    readonly property real gap: 12
    readonly property real cellHeight: 64
    property real baseCellWidth: (width - gap * (cols - 1)) / cols
    onColsChanged: fit()
    onRowsChanged: fit()

    // where each tile lands: in order, each at the first place from the top left it fits, so a
    // hole a wide tile leaves at a row's end takes the next small tile: no gaps
    function pack(list, n) {
        const used = [], at = {}
        let height = 0
        for (const t of list) {
            const span = Math.min(t.colSpan, n)
            for (let y = 0, placed = false; !placed; y++) {
                used[y] = used[y] || []
                for (let x = 0; x + span <= n && !placed; x++) {
                    let free = true
                    for (let k = 0; k < span; k++) if (used[y][x + k]) free = false
                    if (!free) continue
                    for (let k = 0; k < span; k++) used[y][x + k] = true
                    at[t.moduleId] = { x: x, y: y, span: span }
                    height = Math.max(height, y + 1)
                    placed = true
                }
            }
        }
        return { at: at, height: height }
    }
    readonly property var layout: pack(order, cols)
    function fits(list) { return pack(list, cols).height <= rows }

    Settings {
        id: layoutSettings
        category: "ControlCenterLayout"
        property string activeLayout: "[]"
        Component.onCompleted: moduleGridRoot.loadLayout()
    }
    function save() { layoutSettings.activeLayout = JSON.stringify(order) }

    property bool loaded: false
    function loadLayout() {
        const defaults = [{ moduleId: "wifi", colSpan: 2 }, { moduleId: "bluetooth", colSpan: 2 },
                          { moduleId: "audio", colSpan: 1 }, { moduleId: "display", colSpan: 2 }]
        let list = []
        try { list = JSON.parse(layoutSettings.activeLayout) } catch (e) {}
        if (!Array.isArray(list) || list.length === 0) list = defaults
        // the old grid saved places, not an order: read them row by row
        list = list.filter(t => t && t.xIndex !== -1)
            .map((t, i) => ({ t: t, k: t.yIndex !== undefined ? t.yIndex * 100 + (t.xIndex || 0) : i }))
            .sort((a, b) => a.k - b.k).map(o => o.t)
        const seen = {}
        order = list.filter(t => allModules.indexOf(t.moduleId) >= 0 && !seen[t.moduleId] && (seen[t.moduleId] = true))
            .map(t => ({ moduleId: t.moduleId, colSpan: t.colSpan === 2 ? 2 : 1 }))
        loaded = true
        fit()
        save()
    }
    // tiles that no longer fit (the grid was made smaller) go back to the stash; every one that
    // still finds room stays, in order
    function fit() {
        if (!loaded) return
        const list = []
        for (const t of order) if (fits(list.concat([t]))) list.push(t)
        if (list.length !== order.length) { order = list; save() }
    }

    function getDefaultColSpan(moduleId) {
        return (moduleId === "wifi" || moduleId === "bluetooth" || moduleId === "display" || moduleId === "color" || moduleId === "wallpaper" || moduleId === "overview" || moduleId === "game_library" || moduleId === "disk") ? 2 : 1;
    }
    function indexOfTile(id) { return order.findIndex(t => t.moduleId === id) }
    // no room for it: the tile shakes its head
    signal refused(string moduleId)
    onRefused: Sounds.play("wrong")

    // a tile to another place in the order (live, while it's dragged over the grid)
    function moveTo(id, index) {
        const from = indexOfTile(id)
        if (from < 0 || index < 0 || index === from) return
        const list = order.slice(), t = list.splice(from, 1)[0]
        list.splice(Math.min(index, list.length), 0, t)
        if (fits(list)) order = list
    }
    function resizeModule(id) {
        const list = order.map(t => t.moduleId === id ? { moduleId: id, colSpan: t.colSpan === 2 ? 1 : 2 } : t)
        if (!fits(list)) { refused(id); return }
        order = list
        save()
    }
    function activateModule(id, index) {
        if (isOn(id)) return
        const list = order.slice(), t = { moduleId: id, colSpan: getDefaultColSpan(id) }
        list.splice(index === undefined || index < 0 ? list.length : Math.min(index, list.length), 0, t)
        if (!fits(list)) t.colSpan = 1  // too wide for the room left: small, then
        if (!fits(list)) { refused(id); return }
        order = list
        activeGrid.landed(id)
        save()
    }
    function deactivateModule(id) {
        order = order.filter(t => t.moduleId !== id)
        Sounds.play("away")
        save()
    }

    // ── dragging ── one tile at a time, from the grid or the stash; `dragAt` its top left on
    // the grid; `overStash` while it's over the stash (let go there: off the grid)
    property string dragId: ""
    property point dragAt: Qt.point(0, 0)
    property bool overStash: false
    // the order index of the tile under a point on the grid (past the last tile: the end; off
    // the grid: -1)
    function indexAt(px, py) {
        if (px < 0 || py < 0 || px > width || py > activeGrid.height + gap) return -1
        const cx = Math.floor(px / (baseCellWidth + gap)), cy = Math.floor(py / (cellHeight + gap))
        for (let i = 0; i < order.length; i++) {
            const p = layout.at[order[i].moduleId]
            if (p && cy === p.y && cx >= p.x && cx < p.x + p.span) return i
        }
        return order.length
    }

    // what each module shows and does
    function iconOf(id) {
        return id === "wifi" ? wifiIcon : id === "bluetooth" ? bluetoothIcon
            : id === "audio" ? (audioNode && audioNode.audio.muted ? "" : "")
            : id === "display" ? "" : id === "peace" ? "" : id === "color" ? "palette"
            : id === "wallpaper" ? "wallpaper" : id === "overview" ? "grid_view" : id === "game_mode" ? "sports_esports"
            : id === "system_mode" ? (effectiveSystemModeIsDark ? "dark_mode" : "light_mode")
            : id === "game_library" ? "videogame_asset" : id === "disk" ? "hard_drive" : id === "cheat_sheet" ? "keyboard" : ""
    }
    function titleOf(id) {
        return ({ wifi: "Wi-Fi", bluetooth: "Bluetooth", audio: "Audio", display: "Display", peace: "Peace", color: "Colors",
                  wallpaper: "Wallpaper", overview: "Overview", game_mode: "Game Mode", system_mode: "System Mode",
                  game_library: "Game Library", disk: "Storage", cheat_sheet: "Shortcuts" })[id] || ""
    }

    // ── the grid ──
    Item {
        id: activeGrid
        Layout.fillWidth: true
        // a tile let go in its place: a ring and dots run out of it, as wherever things land
        function landed(id) {
            const p = moduleGridRoot.layout.at[id], w = moduleGridRoot.baseCellWidth + moduleGridRoot.gap
            if (!p) return
            Sounds.play("drop")
            burst.at(p.x * w + (p.span * w - moduleGridRoot.gap) / 2, p.y * (moduleGridRoot.cellHeight + moduleGridRoot.gap) + moduleGridRoot.cellHeight / 2, moduleGridRoot.cellHeight, "Sunny")
        }
        DialE.ShapeBurst { id: burst; z: 200; color: Theme.primary }
        z: moduleGridRoot.dragId !== "" && moduleGridRoot.isOn(moduleGridRoot.dragId) ? 2 : 1
        // while editing: every place the grid has; else only the rows in use
        readonly property int shownRows: moduleGridRoot.isEditorMode ? moduleGridRoot.rows : Math.max(1, moduleGridRoot.layout.height)
        Layout.preferredHeight: moduleGridRoot.cellHeight * shownRows + moduleGridRoot.gap * (shownRows - 1)
        Behavior on Layout.preferredHeight { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }

        // the empty places, while editing (how big the grid is); none under a tile, where it
        // would peek round the tile's round corners
        readonly property var taken: {
            const t = {}
            for (const id in moduleGridRoot.layout.at) {
                const p = moduleGridRoot.layout.at[id]
                for (let k = 0; k < p.span; k++) t[p.y * moduleGridRoot.cols + p.x + k] = true
            }
            return t
        }
        Repeater {
            model: moduleGridRoot.cols * moduleGridRoot.rows
            Primitives.Squircle {
                required property int index
                visible: opacity > 0 && !activeGrid.taken[index]
                x: (index % moduleGridRoot.cols) * (moduleGridRoot.baseCellWidth + moduleGridRoot.gap)
                y: Math.floor(index / moduleGridRoot.cols) * (moduleGridRoot.cellHeight + moduleGridRoot.gap)
                width: moduleGridRoot.baseCellWidth
                height: moduleGridRoot.cellHeight
                radius: 16
                antialiasing: true
                color: "transparent"
                border.width: 1
                border.color: Theme.outline_variant
                opacity: moduleGridRoot.isEditorMode ? 0.6 : 0
                Behavior on opacity { NumberAnimation { duration: 150 } }
            }
        }

        Repeater {
            model: moduleGridRoot.allModules
            delegate: Item {
                id: slot
                required property string modelData
                readonly property string moduleId: modelData
                readonly property var place: moduleGridRoot.layout.at[moduleId] || null
                readonly property int colSpan: place ? place.span : 1
                readonly property bool dragged: moduleGridRoot.dragId === moduleId
                visible: !!place
                width: colSpan * moduleGridRoot.baseCellWidth + (colSpan - 1) * moduleGridRoot.gap
                height: moduleGridRoot.cellHeight
                x: place ? place.x * (moduleGridRoot.baseCellWidth + moduleGridRoot.gap) : 0
                y: place ? place.y * (moduleGridRoot.cellHeight + moduleGridRoot.gap) : 0
                z: dragged ? 100 : 1
                Behavior on x { enabled: slot.visible; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Behavior on y { enabled: slot.visible; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Behavior on width { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }

                Primitives.Squircle {
                    id: tile
                    readonly property string moduleId: slot.moduleId
                    // under the pointer while it's dragged, else in its place (settling back into it)
                    x: slot.dragged ? moduleGridRoot.dragAt.x - slot.x : 0
                    y: slot.dragged ? moduleGridRoot.dragAt.y - slot.y : 0
                    Behavior on x { enabled: !slot.dragged; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                    Behavior on y { enabled: !slot.dragged; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                    width: slot.width
                    height: slot.height
                    radius: tapArea.pressed ? 12 : isActive ? 16 : height / 2   // M3E press morph
                    antialiasing: true
                    color: slot.dragged ? Theme.part(Theme.surface_container_highest)
                         : isActive ? Theme.picked(Theme.secondary_container) : Theme.part(Theme.surface_container_high)
                    scale: slot.dragged ? 1.05 : 1.0
                    opacity: slot.dragged && moduleGridRoot.overStash ? 0.6 : 1
                    Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                    Behavior on scale { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    Behavior on color { ColorAnimation { duration: 150 } }

                    // the keys (core/keynav.js): Enter does what a click on the tile does (its menu
                    // when it has one), Space switches it
                    activeFocusOnTab: !moduleGridRoot.isEditorMode && slot.visible
                    function activate() { if (hasSubMenu) doAction(); else doToggle(); }
                    function toggle() { doToggle(); }
                    Primitives.FocusRing {}

                    property bool isActive: (moduleId === "wifi" ? moduleGridRoot.wifiOn : false) ||
                                            (moduleId === "bluetooth" ? moduleGridRoot.adapterState : false) ||
                                            (moduleId === "audio" ? (moduleGridRoot.audioNode && !moduleGridRoot.audioNode.audio.muted) : false) ||
                                            (moduleId === "peace" ? NotificationService.peaceMode : false) ||
                                            (moduleId === "game_mode" ? moduleGridRoot.effectiveGameMode : false) ||
                                            (moduleId === "system_mode" ? moduleGridRoot.effectiveSystemModeIsDark : false)
                    property bool hasSubMenu: moduleId === "wifi" || moduleId === "bluetooth" || moduleId === "display" || moduleId === "color" || moduleId === "wallpaper" || moduleId === "overview" || moduleId === "game_library" || moduleId === "disk"
                    readonly property string mIcon: moduleGridRoot.iconOf(moduleId)
                    readonly property string mTitle: moduleGridRoot.titleOf(moduleId)

                    function getExpandedSubtitle() {
                        switch (moduleId) {
                            case "wifi": return !moduleGridRoot.wifiDevice ? "No adapter" : !moduleGridRoot.wifiOn ? "Off" : moduleGridRoot.activeNet ? (Shared.filming ? "Connected" : moduleGridRoot.activeNet.name) : "Not connected";
                            case "bluetooth":
                                if (!moduleGridRoot.adapter) return "No adapter";
                                if (!moduleGridRoot.adapterState) return "Off";
                                let count = moduleGridRoot.connectedBluetoothCount;
                                if (count === 0) return "Not connected";
                                if (count === 1) return !moduleGridRoot.connectDevice ? "" : Shared.filming ? "Connected" : moduleGridRoot.connectDevice.name;
                                return count + " devices";
                            case "audio": return moduleGridRoot.audioNode && moduleGridRoot.audioNode.audio.muted ? "Muted" : "Active";
                            case "display": return "Default";
                            case "peace": return isActive ? "Active" : "Inactive";
                            case "color": return "Change Theme";
                            case "wallpaper": return "Switcher";
                            case "overview": return "Workspaces";
                            case "game_mode": return isActive ? "On" : "Off";
                            case "system_mode": return moduleGridRoot.effectiveSystemModeIsDark ? "Dark" : "Light";
                            case "game_library": return "Steam Games";
                            case "disk": return moduleGridRoot.diskSummary;
                            case "cheat_sheet": return "Keybinds";
                            default: return "";
                        }
                    }

                    function doAction() {
                        moduleGridRoot.home = mapToItem(moduleGridRoot, width / 2, height / 2)
                        if (moduleId === "wifi") moduleGridRoot.subMenuRequested("wifi");
                        else if (moduleId === "bluetooth") moduleGridRoot.subMenuRequested("bluetooth");
                        else if (moduleId === "display") moduleGridRoot.subMenuRequested("display");
                        else if (moduleId === "disk") moduleGridRoot.subMenuRequested("disk");
                        else if (moduleId === "cheat_sheet") moduleGridRoot.openCheatSheetRequested();
                        else if (moduleId === "color") moduleGridRoot.openColorSchemeRequested();
                        else if (moduleId === "wallpaper") moduleGridRoot.openWallpaperRequested();
                        else if (moduleId === "overview") moduleGridRoot.openOverviewRequested();
                        else if (moduleId === "game_library") moduleGridRoot.openGameLibraryRequested();
                        else doToggle();
                    }

                    function doToggle() {
                        // no adapter: nothing to switch, its page says so
                        if ((moduleId === "wifi" && !moduleGridRoot.wifiDevice) || (moduleId === "bluetooth" && !moduleGridRoot.adapter)) {
                            doAction();
                            return;
                        }
                        const switches = ["wifi", "bluetooth", "audio", "peace", "game_mode", "system_mode"].indexOf(moduleId) >= 0;
                        if (switches) Sounds.play(isActive ? "off" : "on");
                        if (moduleId === "wifi") Networking.wifiEnabled = !Networking.wifiEnabled;
                        else if (moduleId === "bluetooth") { if (moduleGridRoot.adapter) moduleGridRoot.adapter.enabled = !moduleGridRoot.adapter.enabled }
                        else if (moduleId === "audio") { if (moduleGridRoot.audioNode) moduleGridRoot.audioNode.audio.muted = !moduleGridRoot.audioNode.audio.muted }
                        else if (moduleId === "peace") NotificationService.peaceMode = !NotificationService.peaceMode;
                        else if (moduleId === "game_mode") {
                            let next = !moduleGridRoot.effectiveGameMode;
                            moduleGridRoot.gameModePending = next;
                            Quickshell.execDetached(Vars.omni(["hypr", "set", "GameMode", next ? "true" : "false"]));
                        }
                        else if (moduleId === "system_mode") {
                            moduleGridRoot.systemModeDarkPending = !moduleGridRoot.effectiveSystemModeIsDark;
                            Quickshell.execDetached(Vars.omni(["theme", "toggle"]));
                        }
                        else doAction();
                    }

                    // no room: a quick shake
                    property real shake: 0
                    transform: Translate { x: tile.shake }
                    SequentialAnimation {
                        id: shakeAnim
                        NumberAnimation { target: tile; property: "shake"; to: -6; duration: 50 }
                        NumberAnimation { target: tile; property: "shake"; to: 6; duration: 80 }
                        NumberAnimation { target: tile; property: "shake"; to: -3; duration: 70 }
                        NumberAnimation { target: tile; property: "shake"; to: 0; duration: 60 }
                    }
                    Connections {
                        target: moduleGridRoot
                        function onRefused(id) { if (id === tile.moduleId) shakeAnim.restart() }
                    }

                    // the state layer: hover and press
                    Primitives.Squircle {
                        anchors.fill: parent
                        radius: parent.radius
                        antialiasing: true
                        color: Theme.on_surface
                        opacity: moduleGridRoot.isEditorMode ? 0 : tapArea.pressed ? 0.10 : tapArea.containsMouse ? 0.08 : 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                    }

                    // a small tile: its symbol. A click switches it (or opens it when
                    // it only opens); a right click or a long press opens its menu
                    Column {
                        visible: slot.colSpan === 1
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 2
                        SymbolIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 24
                            color: tile.isActive ? Theme.onPicked(Theme.primary) : Theme.on_surface_variant
                            Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                            text: tile.mIcon
                        }
                    }

                    // a wide tile: the switch on the left, the name and its state (which open the menu)
                    RowLayout {
                        anchors.fill: parent
                        visible: slot.colSpan === 2
                        spacing: 4
                        Item {
                            Layout.preferredWidth: 64
                            Layout.preferredHeight: 64
                            Layout.alignment: Qt.AlignVCenter
                            Primitives.Squircle {
                                anchors.fill: parent
                                anchors.margins: 8
                                radius: Math.max(4, tile.radius - 8)
                                antialiasing: true
                                color: tile.isActive ? Theme.primary : Theme.part(Theme.surface_variant, true)
                                Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                                Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                                SymbolIcon {
                                    anchors.centerIn: parent
                                    size: 24
                                    color: tile.isActive ? Theme.on_primary : Theme.on_surface_variant
                                    Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                                    text: tile.mIcon
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.rightMargin: 16
                            Layout.topMargin: 12
                            Layout.bottomMargin: 12
                            spacing: 0
                            QsText {
                                Layout.fillWidth: true
                                text: tile.mTitle
                                font.family: Vars.fontFamily
                                font.pixelSize: 14
                                setWeight: 600
                                color: tile.isActive ? Theme.onPicked(Theme.on_surface) : Theme.on_surface_variant
                                Behavior on color { ColorAnimation { duration: 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                                elide: Text.ElideRight
                            }
                            QsText {
                                Layout.fillWidth: true
                                color: tile.isActive ? Theme.onPicked(Theme.on_surface_variant) : Theme.on_surface_variant
                                font.family: Vars.fontFamily
                                font.pixelSize: 12
                                elide: Text.ElideRight
                                text: tile.getExpandedSubtitle()
                                visible: text !== ""
                            }
                        }
                    }

                    // using it: on a wide tile its left square switches and the rest opens the menu
                    MouseArea {
                        id: tapArea
                        anchors.fill: parent
                        enabled: !moduleGridRoot.isEditorMode
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        pressAndHoldInterval: 450
                        property bool held: false
                        onPressed: held = false
                        onPressAndHold: { held = true; if (tile.hasSubMenu) tile.doAction() }
                        onClicked: mouse => {
                            if (held) return
                            if (mouse.button === Qt.RightButton) { if (tile.hasSubMenu) tile.doAction(); return }
                            if (slot.colSpan === 2 && mouse.x > 64 && tile.hasSubMenu) tile.doAction()
                            else tile.doToggle()
                        }
                    }

                    // ── editing ── the whole tile drags, a click resizes it, its corner button takes it off
                    MouseArea {
                        id: dragArea
                        anchors.fill: parent
                        enabled: moduleGridRoot.isEditorMode
                        visible: enabled
                        cursorShape: slot.dragged ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        preventStealing: true
                        property point grab
                        property point down
                        onPressed: mouse => { grab = Qt.point(mouse.x, mouse.y); down = mapToItem(activeGrid, mouse.x, mouse.y) }
                        onPositionChanged: mouse => {
                            const p = mapToItem(activeGrid, mouse.x, mouse.y)
                            if (!slot.dragged) {
                                if (Math.hypot(p.x - down.x, p.y - down.y) < 6) return
                                moduleGridRoot.dragId = slot.moduleId
                            }
                            moduleGridRoot.dragAt = Qt.point(p.x - grab.x, p.y - grab.y)
                            moduleGridRoot.overStash = stash.holds(mapToItem(stash, mouse.x, mouse.y))
                            if (!moduleGridRoot.overStash) moduleGridRoot.moveTo(slot.moduleId, moduleGridRoot.indexAt(p.x, p.y))
                        }
                        // a click (no drag): wide ↔ small
                        onReleased: {
                            if (!slot.dragged) { moduleGridRoot.resizeModule(slot.moduleId); return }
                            if (moduleGridRoot.overStash) moduleGridRoot.deactivateModule(slot.moduleId)
                            else { moduleGridRoot.save(); activeGrid.landed(slot.moduleId) }
                            moduleGridRoot.dragId = ""
                            moduleGridRoot.overStash = false
                        }
                        onCanceled: { moduleGridRoot.dragId = ""; moduleGridRoot.overStash = false; moduleGridRoot.save() }
                    }

                    Row {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 5
                        spacing: 4
                        opacity: moduleGridRoot.isEditorMode && !slot.dragged ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        Repeater {
                            model: [{ icon: "close", bad: true }]
                            Primitives.Squircle {
                                required property var modelData
                                width: 22; height: 22; radius: 11
                                antialiasing: true
                                color: modelData.bad ? Theme.error_container : Theme.secondary_container
                                SymbolIcon {
                                    anchors.centerIn: parent
                                    text: parent.modelData.icon
                                    size: 14
                                    color: parent.modelData.bad ? Theme.on_error_container : Theme.on_secondary_container
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: parent.modelData.bad ? moduleGridRoot.deactivateModule(slot.moduleId) : moduleGridRoot.resizeModule(slot.moduleId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ModuleStore {
        id: stash
        isEditorMode: moduleGridRoot.isEditorMode
        moduleGridRoot: moduleGridRoot
        grid: activeGrid
        z: moduleGridRoot.dragId !== "" && !moduleGridRoot.isOn(moduleGridRoot.dragId) ? 2 : 0
    }

    // self-check of the packing: a wide tile that can't fit a row's end leaves a hole the next
    // small tile takes
    Component.onCompleted: {
        const p = pack([{ moduleId: "a", colSpan: 1 }, { moduleId: "b", colSpan: 1 }, { moduleId: "c", colSpan: 1 },
                        { moduleId: "d", colSpan: 2 }, { moduleId: "e", colSpan: 1 }], 4)
        console.assert(p.at.d.x === 0 && p.at.d.y === 1 && p.at.e.x === 3 && p.at.e.y === 0 && p.height === 2, "ModuleGrid: packing is off")
    }
}
