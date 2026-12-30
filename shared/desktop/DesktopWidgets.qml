import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import "Widgets"
import "../theme"
import ".."   // SettingsApply (a singleton of the shell folder's qmldir)

// The desktop, the same in every shell (each shows it through a link to this folder, Dial-E's, Droplet's and Spotlight's
// inside their link to puffy/, whose theme and components it is drawn with): the icons, clock, calendar, media player, system vitals and music visualizer, a window
// each on every screen, and the small cards in one (Widgets/DesktopCards.qml). Settings app → Widgets switches each on and styles it; in edit mode
// (DesktopEdit) drag one to place it (it stays there in every shell). In game mode they are torn down.
Scope {
    id: root
    // false until the shell is ready for them
    property bool ready: true
    // each keeps its place in Puffy's settings file (~/.config/boing/quickshell.conf), so one stays
    // where it was dragged in every shell: the app is named as Puffy names it before they're made
    property bool named: false
    Component.onCompleted: { Qt.application.name = "quickshell"; Qt.application.organization = "boing"; Qt.application.domain = "boing.quickshell"; named = true }
    // takes the Settings app's changes live in every shell (Puffy starts it anyway)
    readonly property var _live: SettingsApply
    // (for Droplet's Tree, which can't import it)
    readonly property var albumWall: AlbumWall
    // (for Dial-E, whose glass and lock draw it: the picture on each screen, and that it wants to know)
    readonly property var wallpapers: Wallpapers.shown
    property bool wantsWallpapers: false
    readonly property var screens: ready && named ? Quickshell.screens : []

    // the song's cover as the wallpaper (a click on it in any player), and what it has to know
    Binding { target: AlbumWall; property: "other"; value: NowPlaying.player }
    Binding { target: Wallpapers; property: "wanted"; value: wantsWallpapers || AlbumWall.shown || DesktopEdit.wanted || icons.instances.some(i => i.menuOpen) }
    Connections { target: Wallpapers; function onShownChanged() {
        // (the picture itself: an effect or another fit draws the same one anew)
        const now = {}
        for (const s in Wallpapers.shown) now[s] = Looks.original(Wallpapers.shown[s])
        AlbumWall.look(now)
    } }
    Variants { model: screens; AlbumWallpaper {} }
    // the wallpaper itself, under every widget: a click sends the cover on it back to the player, a right-click
    // has the desktop's menu
    Variants { model: screens; delegate: Component { PanelWindow {
        id: floor
        required property var modelData
        screen: modelData
        visible: !Vars.gameMode
        color: "transparent"
        WlrLayershell.namespace: "quickshell-wallpaper"
        WlrLayershell.layer: WlrLayer.Background
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: AlbumWall.shown ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: m => {
                if (m.button === Qt.RightButton) icons.instances[0]?.menuAt(floor.screen, m.x, m.y)
                else AlbumWall.collapse()
            }
        }
    } } }
    // the pictures for its menu and for edit mode are ready before they're asked for
    Timer { interval: 5000; running: root.ready; onTriggered: Looks.load() }
    // edit mode: a right-click on the wallpaper, or `qs ipc call widgets edit`
    Variants { model: screens; DesktopStage {} }
    IpcHandler {
        target: "widgets"
        function edit(): void { DesktopEdit.wanted ? DesktopEdit.done() : DesktopEdit.start() }
        // the clock's timer, stopwatch and alarm, on the screen you are on (Super + Ctrl + C: hypr/modules/dialBinds.lua)
        function clock(): void { (clocks.instances.find(c => c.screen?.name === Hyprland.focusedMonitor?.name) ?? clocks.instances[0])?.toggle() }
        // where they are, and back there (a preset: scripts/parts/presets.py; its wallpaper shows, so a cover on it goes)
        function spots(): string { return JSON.stringify(DesktopEdit.spots) }
        function lay(spots: string): void { if (AlbumWall.shown) AlbumWall.fade(); try { DesktopEdit.lay(JSON.parse(spots)) } catch (e) { console.warn("widgets lay: " + e) } }
    }
    // the wallpapers, in every shell (Super + Ctrl + W: hypr/modules/dialBinds.lua)
    IpcHandler { target: "wallpaper"; function toggle(): void { DesktopEdit.toggle("wallpaper") } }
    // the Desktop folder, on the first screen
    Variants { id: icons; model: screens.slice(0, 1); delegate: Component { DesktopIcons {
        required property var modelData
        screen: modelData
        others: [clocks, calendars, players, vitals, visualizers, cards].reduce((all, v) => all.concat(Array.from(v.instances)), [])
    } } }
    Variants { id: clocks; model: screens; delegate: Component { DesktopClock { required property var modelData; screen: modelData } } }
    Variants { id: calendars; model: screens; delegate: Component { DesktopCalender { required property var modelData; screen: modelData } } }
    Variants { id: players; model: screens; delegate: Component { DesktopMediaPlayer { required property var modelData; screen: modelData } } }
    Variants { id: vitals; model: screens; delegate: Component { DesktopSystemVitals { required property var modelData; screen: modelData } } }
    Variants { id: cards; model: screens; delegate: Component { DesktopCards { required property var modelData; screen: modelData } } }
    Variants { id: visualizers; model: screens; delegate: Component { DesktopAudioVisualizer { required property var modelData; screen: modelData } } }
}
