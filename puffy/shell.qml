//@ pragma UseQApplication
import QtQuick
import "."
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Hyprland
import "theme/variables.js" as Vars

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

    property bool launcherVisible: false
    property bool screenshotVisible: false
    property bool powerMenuVisible: false
    property bool overviewVisible: false
    property bool lensVisible: false
    property bool gameLibraryVisible: false

    function callOnAllPills(methodName) {
        for (let i = 0; i < topPillsInstantiator.count; i++) {
            let obj = topPillsInstantiator.objectAt(i);
            if (obj && typeof obj[methodName] === "function") {
                obj[methodName]();
            }
        }
    }

    onOverviewVisibleChanged: {
        if (overviewVisible) {
            callOnAllPills("closeAll");
            screenshotVisible = false;
            gameLibraryVisible = false;
        }
    }

    onScreenshotVisibleChanged: {
        if (screenshotVisible) {
            callOnAllPills("closeAll");
            overviewVisible = false;
            lensVisible = false;
            gameLibraryVisible = false;
        }
    }

    onLensVisibleChanged: {
        if (lensVisible) {
            callOnAllPills("closeAll");
            overviewVisible = false;
            screenshotVisible = false;
            gameLibraryVisible = false;
        }
    }

    onGameLibraryVisibleChanged: {
        if (gameLibraryVisible) {
            callOnAllPills("closeAll");
            overviewVisible = false;
            screenshotVisible = false;
            lensVisible = false;
        }
    }

    // What each global shortcut does, by its name (Hyprland's binds call quickshell:<name>); the
    // same names open things over IPC:  qs ipc call panel toggle <name>
    function act(name) {
        switch (name) {
        case "launcher": callOnAllPills("toggleLauncher"); break;
        case "control_center": callOnAllPills("toggleControlCenter"); break;
        case "screenshot": root.screenshotVisible = !root.screenshotVisible; break;
        case "lens": root.lensVisible = !root.lensVisible; break;
        case "game_library": root.gameLibraryVisible = !root.gameLibraryVisible; break;
        case "power_menu": callOnAllPills("togglePowerMenu"); break;
        case "wallpaper": callOnAllPills("toggleWallpaper"); break;
        case "color_scheme": callOnAllPills("toggleColorScheme"); break;
        case "overview": root.overviewVisible = !root.overviewVisible; break;
        case "emoji_picker": callOnAllPills("toggleEmojiPicker"); break;
        case "clipboard": callOnAllPills("toggleClipboard"); break;
        case "cheat_sheet": callOnAllPills("toggleCheatSheet"); break;
        case "settings": callOnAllPills("toggleSettings"); break;
        case "assistant": callOnAllPills("toggleAssistant"); break;
        default: console.warn("act: no shortcut called " + name);
        }
    }

    IpcHandler {
        target: "panel"
        function toggle(name: string): void { root.act(name) }
    }

    // Super + A (scripts/shell ipc call assistant toggle): the launcher's /ask mode
    IpcHandler {
        target: "assistant"
        function toggle(): void { root.act("assistant") }
    }

    GlobalShortcut { name: "launcher"; description: "Toggle Launcher"; onPressed: root.act(name) }
    GlobalShortcut { name: "control_center"; description: "Toggle Control Center"; onPressed: root.act(name) }
    GlobalShortcut { name: "screenshot"; description: "Toggle Screenshot"; onPressed: root.act(name) }
    GlobalShortcut { name: "lens"; description: "Circle to Search"; onPressed: root.act(name) }
    GlobalShortcut { name: "game_library"; description: "Toggle Game Library"; onPressed: root.act(name) }
    GlobalShortcut { name: "power_menu"; description: "Toggle Power Menu"; onPressed: root.act(name) }
    GlobalShortcut { name: "wallpaper"; description: "Toggle Wallpaper Switcher"; onPressed: root.act(name) }
    GlobalShortcut { name: "color_scheme"; description: "Toggle Color Scheme Switcher"; onPressed: root.act(name) }
    GlobalShortcut { name: "overview"; description: "Toggle Overview"; onPressed: root.act(name) }
    GlobalShortcut { name: "emoji_picker"; description: "Toggle Emoji Picker"; onPressed: root.act(name) }
    GlobalShortcut { name: "clipboard"; description: "Toggle Clipboard"; onPressed: root.act(name) }
    GlobalShortcut { name: "cheat_sheet"; description: "Toggle Keybind Cheat Sheet"; onPressed: root.act(name) }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            ScreenShot {
                required property var modelData
                screen: modelData
                visibleState: root.screenshotVisible || root.lensVisible
                isLensMode: root.lensVisible

                onScreenshotClosed: {
                    root.screenshotVisible = false;
                    root.lensVisible = false;
                }
            }
        }
    }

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

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            DesktopClock {
                required property var modelData
                screen: modelData
            }
        }
    }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            DesktopCalender {
                required property var modelData
                screen: modelData
            }
        }
    }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            DesktopMediaPlayer {
                required property var modelData
                screen: modelData
            }
        }
    }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            DesktopSystemVitals {
                required property var modelData
                screen: modelData
            }
        }
    }

    Variants {
        model: root.appInitialized ? Quickshell.screens : []
        delegate: Component {
            DesktopAudioVisualizer {
                required property var modelData
                screen: modelData
            }
        }
    }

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
                root.screenshotVisible = false;
                root.lensVisible = false;
                root.gameLibraryVisible = false;
            }
            onOpenOverviewRequested: {
                console.log("[SHELL] onOpenOverviewRequested received. Setting overviewVisible = true");
                root.overviewVisible = true;
            }
            onOpenGameLibraryRequested: {
                console.log("[SHELL] onOpenGameLibraryRequested received. Setting gameLibraryVisible = true. Current:", root.gameLibraryVisible);
                root.gameLibraryVisible = true;
            }
        }
    }

    Overview {
        visibleState: root.overviewVisible
        onCloseRequested: {
            root.overviewVisible = false;
        }
    }

    GameLibrary {
        visibleState: root.gameLibraryVisible
        onCloseRequested: {
            root.gameLibraryVisible = false;
        }
    }

    // the Infinite layout's zoom out: the whole canvas at once (shared/CanvasOverview.qml)
    CanvasOverview { roles: Theme }
}
