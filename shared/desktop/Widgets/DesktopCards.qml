import QtQuick
import Quickshell
import Quickshell.Wayland
import "../.."
import "../../theme"

// The small cards on one screen, all in one window (a window each would cost each a screen's worth of memory):
// the weather, a to-do list, the water you drink and the batteries of what's connected.
// Settings → Widgets switches each on.
PanelWindow {
    id: window
    readonly property var boxes: [weather, todo, water, battery].map(l => l.item)
    visible: !Vars.gameMode && boxes.some(b => b)
    color: "transparent"
    WlrLayershell.namespace: "quickshell-widgets-cards"
    WlrLayershell.layer: DesktopEdit.raised ? WlrLayer.Overlay : WlrLayer.Bottom
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    mask: Region { regions: [a, b, c, d] }
    Region { id: a; item: weather.item }
    Region { id: b; item: todo.item }
    Region { id: c; item: water.item }
    Region { id: d; item: battery.item }

    // what their glass sees through itself: the wallpaper
    property alias glassScene: scene
    GlassScene { id: scene; widget: true }
    EditShrink { panel: window }

    Loader { id: weather; active: Vars.desktopWeatherEnabled && !Vars.gameMode; sourceComponent: WeatherCard { panel: window; at: Qt.point(302, 30) } }
    Loader { id: todo; active: Vars.desktopTodoEnabled && !Vars.gameMode; sourceComponent: TodoCard { panel: window; at: Qt.point(302, 302) } }
    Loader { id: water; active: Vars.desktopWaterEnabled && !Vars.gameMode; sourceComponent: WaterCard { panel: window; at: Qt.point(574, 326) } }
    Loader { id: battery; active: Vars.desktopBatteryEnabled && !Vars.gameMode; sourceComponent: BatteryCard { panel: window; at: Qt.point(574, 30) } }
}
