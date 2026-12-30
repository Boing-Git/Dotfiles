//@ pragma UseQApplication
import QtQuick
import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import "theme"
import "cards"
import "dial-e/screenshot" as DialE

ShellRoot {
    id: root

    property bool appInitialized: false

    Component.onCompleted: {
        Qt.application.name = "quickshell";
        Qt.application.organization = "boing";
        Qt.application.domain = "boing.quickshell";
        appInitialized = true;
    }

    property string globalOsIconPath: ""
    property var _forceInitLockScreen: LockScreen
    // made at start, so a setting changed outside Puffy (variables.js) is taken live from then on
    property var _forceInitSettingsApply: SettingsApply

    Process {
        id: osCheckProcess
        command: ["sh", "-c", "cat /etc/os-release | grep '^ID='"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                let text = this.text.trim();
                if (text.includes("nixos")) {
                    root.globalOsIconPath = Qt.resolvedUrl("theme/assets/nixos-logo.png");
                } else if (text.includes("arch")) {
                    root.globalOsIconPath = Qt.resolvedUrl("theme/assets/arch-logo.png");
                }
            }
        }
    }

    // Quickshell 0.3.2 on Qt 6.12 crashes while showing its own "reloaded" popup, so it isn't shown
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
        function onReloadFailed(error) { Quickshell.inhibitReloadPopup(); }
    }

    property bool launcherVisible: false
    property bool powerMenuVisible: false
    property bool overviewVisible: false

    function callOnAllPills(methodName) {
        for (let i = 0; i < topPillsInstantiator.count; i++) {
            let obj = topPillsInstantiator.objectAt(i);
            if (obj && typeof obj[methodName] === "function") {
                obj[methodName]();
            }
        }
    }

    onOverviewVisibleChanged: {
        Sounds.play(overviewVisible ? "open" : "close");
        if (overviewVisible) {
            callOnAllPills("closeAll");
        }
    }

    // What each global shortcut does, by its name (Hyprland's binds call quickshell:<name>); the
    // same names open things over IPC:  qs ipc call panel toggle <name>
    function act(name) {
        switch (name) {
        case "launcher": callOnAllPills("toggleLauncher"); break;
        case "control_center": callOnAllPills("toggleControlCenter"); break;
        // the screenshot tool: Dial-E's, as every shell's (puffy/dial-e links to its folder)
        case "screenshot": if (shooter.phase === "idle") shooter.open(); else shooter.close(); break;  // panels stay open, so the shot can include them
        case "wallpaper": callOnAllPills("toggleWallpaper"); break;
        case "power_menu": callOnAllPills("togglePowerMenu"); break;
        case "overview": root.overviewVisible = !root.overviewVisible; break;
        case "settings": callOnAllPills("toggleSettings"); break;
        case "assistant": callOnAllPills("toggleAssistant"); break;
        default: console.warn("act: no shortcut called " + name);
        }
    }

    IpcHandler {
        target: "panel"
        function toggle(name: string): void { root.act(name) }
    }

    // the shared binds every shell answers (hypr/modules/dialBinds.lua, through scripts/shell)
    IpcHandler {
        target: "brightness"
        function up(): void { Brightness.set(Brightness.value + 0.05) }
        function down(): void { Brightness.set(Brightness.value - 0.05) }
    }
    IpcHandler { target: "apps"; function toggle(): void { root.act("launcher") } }
    IpcHandler { target: "center"; function toggle(): void { root.act("control_center") } }
    IpcHandler { target: "power"; function toggle(): void { root.act("power_menu") } }
    IpcHandler { target: "overview"; function toggle(): void { root.act("overview") } }
    IpcHandler { target: "wallpaper"; function toggle(): void { root.act("wallpaper") } }

    // a new theme (color-schemes/set-theme.sh): Puffy takes it where it stands
    IpcHandler { target: "theme"; function reload(): void { Theme.reload() } }

    // Super + A (scripts/shell ipc call assistant toggle): the launcher's /ask mode
    IpcHandler {
        target: "assistant"
        function toggle(): void { root.act("assistant") }
    }

    GlobalShortcut { name: "launcher"; description: "Toggle Launcher"; onPressed: root.act(name) }
    GlobalShortcut { name: "control_center"; description: "Toggle Control Center"; onPressed: root.act(name) }
    GlobalShortcut { name: "screenshot"; description: "Toggle Screenshot"; onPressed: root.act(name) }
    GlobalShortcut { name: "wallpaper"; description: "Toggle Wallpaper Switcher"; onPressed: root.act(name) }
    GlobalShortcut { name: "power_menu"; description: "Toggle Power Menu"; onPressed: root.act(name) }
    GlobalShortcut { name: "overview"; description: "Toggle Overview"; onPressed: root.act(name) }

    DialE.ScreenshotTool { id: shooter }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            ScreenFrame {
                required property var modelData
                screen: modelData
            }
        }
    }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            WallpaperOverlay {
                required property var modelData
                screen: modelData
            }
        }
    }

    // the desktop widgets, the same in every shell (desktop/DesktopWidgets.qml)
    DesktopWidgets { ready: root.appInitialized; wantsWallpapers: true }

    // Launcher is now inside TopPills.qml
    NotificationDaemon {
        id: notifDaemon
    }

    // ClockStrut reserves exclusive screen space when Clock Pill is set to Always Visible
    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            ClockStrut {
                required property var modelData
                screen: modelData
            }
        }
    }

    Instantiator {
        id: topPillsInstantiator
        model: root.appInitialized ? Quickshell.screens : []
        delegate: TopPills {
            required property var modelData
            screen: modelData
            onPopupOpened: {
                root.overviewVisible = false;
            }
            onOpenOverviewRequested: {
                root.overviewVisible = true;
            }
            onOpenAboutRequested: about.open()
        }
    }

    Overview {
        visibleState: root.overviewVisible
        onCloseRequested: {
            root.overviewVisible = false;
        }
    }

    // the administrator's password, when an app needs it (shared/PolkitDialog.qml)
    PolkitDialog {
        roles: Theme
        onShownChanged: if (shown) { root.callOnAllPills("closeAll"); root.overviewVisible = false }
    }

    // the shells and their mascots (shared/About.qml)
    About { id: about; here: "puffy"; roles: Theme }

    // the Infinite layout's zoom out: the whole canvas at once (shared/CanvasOverview.qml)
    CanvasOverview { roles: Theme }
}
