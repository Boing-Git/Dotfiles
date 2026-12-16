import QtQuick
import ".."
import "../theme"

// The brightness's OSD (LevelOsd.qml): the brightness Puffy keeps (Vars.currentBrightness)
LevelOsd {
    level: Vars.currentBrightness !== undefined ? Vars.currentBrightness : 1.0
    icon: "brightness_" + (level <= 0 ? 1 : level <= 0.16 ? 2 : level <= 0.33 ? 3 : level <= 0.5 ? 4 : level <= 0.66 ? 5 : level <= 0.83 ? 6 : 7)
    onPicked: value => Vars.currentBrightness = value
}
