import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import "../.."
import "../../theme"

// What a window's liquid glass sees through itself (GlassBody): the wallpaper on its screen in its shaped mask and, as Settings app →
// All shells → Glass sees has it, the windows over it. A layer can't see what is under it, and a picture of the whole
// screen would have the glass in it, so it is put together here, once for all the glass of a window:
//   GlassScene { id: scene; area: … }
//   property alias glassScene: scene      (in the window: its glass looks there)
// shortcut: the desktop widgets aren't in it, so a panel over one of them doesn't show it; give them to this scene
// too if that is ever missed.
Item {
    id: root
    anchors.fill: parent

    // where in the window its glass is now: only the windows reaching into that are looked at. Empty: none (what
    // sits under every window: the desktop widgets)
    property rect area: Qt.rect(0, 0, 0, 0)
    // false: let it all go (a window that is hardly ever open)
    property bool awake: true
    // a desktop widget's window: it follows the widgets' style and opacity, not the panels'
    property bool widget: false
    readonly property real opaque: widget ? Vars.widgetOpacity : Vars.panelOpacity
    property bool on: widget ? Vars.widgetGlass : Vars.glass     // it is wanted at all

    // the picture, and the same blurred, as big as the window; null until there is one
    readonly property Item sharp: scene.item ? scene.item.sharp : null
    readonly property Item soft: scene.item ? scene.item.soft : null
    readonly property bool ready: scene.item ? scene.item.ready : false

    readonly property var screen: QsWindow.window ? QsWindow.window.screen : null
    readonly property string picture: AlbumWall.picture !== "" ? AlbumWall.picture : screen && Wallpapers.shown[screen.name] ? Shared.picture(Wallpapers.shown[screen.name]) : ""

    // ── the windows ── on the screen's workspace (and the special one over it), the lowest first
    readonly property var monitor: screen ? Hyprland.monitorFor(screen) : null
    readonly property var windows: {
        if (Shared.glassSees === "wallpaper" || DesktopEdit.raised || !monitor || area.width <= 0) return [];
        const reach = 48;   // the bend and the blur see this far past the glass, px
        const special = monitor.lastIpcObject?.specialWorkspace?.id || 0;
        const out = [];
        for (const t of Hyprland.toplevels.values) {
            const w = HyprlandData.windowByAddress["0x" + String(t.address).replace(/^0x/, "")];
            if (!t.wayland || !w || !w.mapped || w.hidden || !w.workspace || !w.at || !w.size || w.size[0] <= 0 || w.size[1] <= 0) continue;
            const here = w.workspace.id === monitor.activeWorkspace?.id || w.pinned && w.monitor === monitor.id;
            if (!here && !(special && w.workspace.id === special)) continue;
            const x = w.at[0] - monitor.x, y = w.at[1] - monitor.y;
            if (x > area.x + area.width + reach || x + w.size[0] < area.x - reach || y > area.y + area.height + reach || y + w.size[1] < area.y - reach) continue;
            // shortcut: Hyprland doesn't say how floating windows are stacked, so two that overlap can swap places here:
            // the last one used on top, until it does
            out.push({ key: t.address, handle: t.wayland, x: x, y: y, w: w.size[0], h: w.size[1], used: w.focusHistoryID ?? 0,
                       over: (here ? 0 : 4) + (w.fullscreen ? 2 : 0) + (w.floating ? 1 : 0) });
        }
        return out.sort((a, b) => a.over - b.over || b.used - a.used);
    }
    // (what moved while no glass was out isn't told: ask again as some comes out)
    readonly property bool looking: area.width > 0 && Shared.glassSees !== "wallpaper" && on
    onLookingChanged: if (looking) { Hyprland.refreshMonitors(); HyprlandData.updateWindowList(); }

    Loader {
        id: scene
        anchors.fill: parent
        active: root.on && root.awake && root.picture !== "" && root.width > 0
        sourceComponent: Item {
            readonly property Item sharp: sharpTexture
            readonly property Item soft: Shared.glassFrost > 0 ? softer.texture : sharpTexture
            readonly property bool ready: wallpaper.status === Image.Ready || wallpaper.implicitWidth > 0

            Item {
                id: behind
                anchors.fill: parent
                Image {
                    id: wallpaper
                    anchors.fill: parent
                    source: "file://" + root.picture.split("/").map(encodeURIComponent).join("/")
                    sourceSize: Qt.size(Math.round(root.width * Screen.devicePixelRatio), Math.round(root.height * Screen.devicePixelRatio))
                    fillMode: Image.PreserveAspectCrop   // as awww fills the screen
                    asynchronous: true
                    retainWhileLoading: true
                }
                // the mask round it: its colour with the shape cut out, on the shape's own 0..100 grid
                Image {
                    readonly property real across: Math.min(root.width, root.height) * Vars.wallpaperMaskScale
                    readonly property real unit: 100 / Math.max(1, across)
                    readonly property color fill: Theme.maskColor(Vars.wallpaperMaskColor)
                    anchors.fill: parent
                    visible: Theme.masked && Vars.wallpaperMaskEnabled && !Vars.lowSpec && fill.a > 0
                    sourceSize: Qt.size(root.width, root.height)
                    source: {
                        if (!visible) return "";
                        const x = 50 - (root.width / 2 + Vars.wallpaperMaskOffsetX) * unit, y = 50 - (root.height / 2 + Vars.wallpaperMaskOffsetY) * unit;
                        const w = root.width * unit, h = root.height * unit;
                        return `data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='${root.width}' height='${root.height}' viewBox='${x} ${y} ${w} ${h}'>`
                            + `<path d='M ${x} ${y} h ${w} v ${h} h ${-w} Z ${shapes.getPath(Vars.wallpaperMaskShape)}' fill='rgb(${[fill.r, fill.g, fill.b].map(v => Math.round(v * 255))})' fill-rule='evenodd'/></svg>`;
                    }
                    M3Shapes { id: shapes }
                }
                Repeater {
                    id: seen
                    model: ScriptModel { objectProp: "key"; values: root.windows }
                    SeenWindow {}
                }
            }
            // (mipmaps: the blur starts from a smaller picture, and a hard bend squeezes one)
            ShaderEffectSource { id: sharpTexture; visible: false; sourceItem: behind; hideSource: true; mipmap: true }
            Soften {
                id: softer
                anchors.fill: parent
                source: sharpTexture
                // (the library's own blur: about a Gaussian of 31 px at the most)
                sigma: Math.max(0.5, Shared.glassFrost * 31)
                shrink: sigma > 16 ? 8 : sigma > 8 ? 4 : sigma > 4 ? 2 : 1
            }

            // ── new pictures of the windows ── Live: a few dozen a second. A still: once what changed has settled
            function look() { for (let i = 0; i < seen.count; i++) seen.itemAt(i)?.look(); }
            Timer { interval: 16; repeat: true; running: Shared.glassSees === "live" && root.windows.length > 0; onTriggered: look() }
            Timer { id: settled; interval: 300; onTriggered: look() }
            Connections { target: root; function onWindowsChanged() { settled.restart() } }
        }
    }

    // how Hyprland edges its windows: rounding, border (px) and the border's colours
    property var edges: ({ rounding: 0, border: 0, active: "transparent", inactive: "transparent" })
    Process {
        id: edgeReader
        running: root.looking
        command: ["sh", "-c", "for o in decoration:rounding general:border_size general:col.active_border general:col.inactive_border; do hyprctl getoption $o -j | tr -d '\\n'; echo; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = text.trim().split("\n").map(l => JSON.parse(l));
                    const colour = g => { const m = /\b[0-9a-f]{8}\b/i.exec(g.gradient || g.custom || ""); return m ? "#" + m[0] : "transparent" };
                    root.edges = { rounding: o[0].int || 0, border: o[1].int || 0, active: colour(o[2]), inactive: colour(o[3]) };
                } catch (e) { /* no Hyprland: square windows with no border */ }
            }
        }
    }

    component SeenWindow: Item {
        id: win
        required property var modelData
        x: modelData.x
        y: modelData.y
        width: modelData.w
        height: modelData.h
        function look() { if (view.hasContent) view.captureFrame(); }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -root.edges.border
            visible: root.edges.border > 0
            radius: root.edges.rounding + root.edges.border
            color: Hyprland.activeToplevel?.address === win.modelData.key ? root.edges.active : root.edges.inactive
        }
        ClippingRectangle {
            anchors.fill: parent
            radius: root.edges.rounding
            color: "transparent"
            ScreencopyView {
                id: view
                anchors.fill: parent
                // a picture that fails (the window was hidden or resized) ends for good: started again a moment later
                property bool resting: false
                captureSource: resting ? null : win.modelData.handle
                Timer {
                    interval: 500
                    running: !view.hasContent && !view.resting
                    onTriggered: { view.resting = true; Qt.callLater(() => view.resting = false); }
                }
            }
        }
    }
}
