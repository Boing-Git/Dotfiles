//@ pragma AppId dotfiles.screentime
//@ pragma Env QS_NO_RELOAD_POPUP=1
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"

// Screen Time: how long each app had you today, in a window of its own. The tracker runs beside
// any shell (Hyprland starts `dotfiles screentime daemon`), so this works whichever shell runs,
// or none. It's the Settings app's Screen time page (shared/settings/ScreenTimePage.qml).
//
//   scripts/screentime
ShellRoot {
    IpcHandler {
        target: "screentime"
        function open(): void { win.visible = true }
    }
    FloatingWindow {
        id: win
        title: "Screen Time"
        visible: true
        implicitWidth: 720
        implicitHeight: 760
        minimumSize: Qt.size(400, 400)
        color: Look.window
        surfaceFormat { opaque: false }   // (so it can turn to glass while it's open)
        onVisibleChanged: if (!visible) Qt.exit(0)
        onClosed: Qt.exit(0)
        Shortcut { sequences: [StandardKey.Close, StandardKey.Quit]; onActivated: Qt.exit(0) }

        ColumnLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            anchors.bottomMargin: 24
            spacing: 0
            // the top app bar, as in the Settings app and NixOS Manager
            Item {
                Layout.fillWidth: true
                implicitHeight: 80
                Txt { anchors.left: parent.left; anchors.leftMargin: 4; anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: "Screen time" }
                IconButton { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; icon: "close"; tip: "Close (Ctrl+W)"; onClicked: Qt.exit(0) }
            }
            ScreenTimePage { Layout.fillWidth: true; Layout.fillHeight: true }
        }
    }
}
