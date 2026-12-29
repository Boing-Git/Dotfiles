import QtQuick
import Quickshell
import "Widgets"
import ".."   // SettingsApply (a singleton of the shell folder's qmldir)

// The desktop widgets, the same in every shell (Dial-E, Droplet and Spotlight show them through their
// link to puffy/): the clock, calendar, media player, system vitals and music visualizer, a window
// each on every screen. Settings app → Widgets switches each on and styles it; drag one to place
// it (it stays there in every shell). In game mode they are torn down.
Scope {
    // false until the shell is ready for them
    property bool ready: true
    // each keeps its place in Puffy's settings file (~/.config/boing/quickshell.conf), so one stays
    // where it was dragged in every shell: the app is named as Puffy names it before they're made
    property bool named: false
    Component.onCompleted: { Qt.application.name = "quickshell"; Qt.application.organization = "boing"; Qt.application.domain = "boing.quickshell"; named = true }
    // takes the Settings app's changes live in every shell (Puffy starts it anyway)
    readonly property var _live: SettingsApply
    readonly property var screens: ready && named ? Quickshell.screens : []

    Variants { model: screens; delegate: Component { DesktopClock { required property var modelData; screen: modelData } } }
    Variants { model: screens; delegate: Component { DesktopCalender { required property var modelData; screen: modelData } } }
    Variants { model: screens; delegate: Component { DesktopMediaPlayer { required property var modelData; screen: modelData } } }
    Variants { model: screens; delegate: Component { DesktopSystemVitals { required property var modelData; screen: modelData } } }
    Variants { model: screens; delegate: Component { DesktopAudioVisualizer { required property var modelData; screen: modelData } } }
}
