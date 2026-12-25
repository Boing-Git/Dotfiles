import QtQuick

// Droplet's Liquid Glass (Settings → Design): the shells' glass (shared/GlassBody.qml), as Droplet's settings
// have it. Game mode has none.
GlassBody {
    on: Settings.liquid
    palette: Colors
    tintBy: Settings.glassTint
    frostBy: Settings.glassFrost
    bendBy: Settings.glassBend

    readonly property string tone: Settings.circleColors === "kind" ? "secondary" : Settings.circleColors
    quietFill: tone === "surface" ? Colors.surface_container_highest : Colors[tone + "_container"]
    quietInk: tone === "surface" ? Colors.on_surface : Colors["on_" + tone + "_container"]
}
