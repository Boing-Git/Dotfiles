import QtQuick
import Quickshell
import Quickshell.Io
import "dial-e/screenshot" as DialE
import "puffy/desktop" as Puffy

// Spotlight: one bar that finds and does everything (Bar.qml). At rest there is only a small handle at the bottom
// of the screen; a click on it, or a key, brings the bar up in three pieces. The volume and brightness
// (Osd.qml), an arriving notification (Toast.qml) and the lock (Lock.qml) are made of the same pieces.
//
//   qs -p <this folder>                              run it (or: scripts/shell switch spotlight)
//   qs -p <this folder> ipc call spotlight toggle    open / close
//   qs -p <this folder> ipc call spotlight go wifi   straight to one thing (Items.qml has their keys)
Scope {
    id: root

    Bar { id: bar }
    Handle { shown: Settings.handle && !bar.open; onOpened: bar.show(0) }
    Osd { id: osd; busy: bar.open }
    Toast { id: toast }
    Lock { id: lock }

    // the screenshot tool is Dial-E's. The bar goes first, so it isn't in the picture
    DialE.ScreenshotTool { id: shooter }
    Connections { target: Items; function onShoot() { bar.close(); shootSoon.restart() } }
    Timer { id: shootSoon; interval: 640; onTriggered: shooter.start(NaN, NaN) }
    Connections { target: shooter; function onPhaseChanged() { if (shooter.phase === "freezing") bar.close() } }

    // the desktop widgets every shell shows, and the Infinite layout's zoom out
    Puffy.DesktopWidgets { id: desktopWidgets }
    Binding { target: Items; property: "albumWall"; value: desktopWidgets.albumWall }
    CanvasOverview { roles: Colors; calm: Shared.reduceMotion; sounds: Sounds }

    // a new theme (color-schemes/set-theme.sh): Spotlight takes it where it stands, so the bar stays open while you try
    // wallpapers. The screenshot tool is Dial-E's and only takes its colours as it's loaded: that's done once
    // nothing is out. (And Quickshell, which reloads as the theme's file is written, waits for that too.)
    readonly property bool engaged: bar.open || lock.locked || toast.out || osd.out || shooter.phase !== "idle" || shootSoon.running
    property bool restyled: false
    IpcHandler { target: "theme"; function reload(): void { Colors.reload(); root.restyled = true } }
    Timer { interval: 1200; running: root.restyled && !root.engaged; onTriggered: Quickshell.reload(false) }
    Binding { target: Quickshell; property: "watchFiles"; value: !root.engaged }

    // Quickshell 0.3.2 on Qt 6.12 crashes while showing its own "reloaded" popup, so it isn't shown
    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup() }
        function onReloadFailed(error) { Quickshell.inhibitReloadPopup() }
    }

    // A monitor that is turned off disconnects (DisplayPort does as it sleeps): Qt moves the windows onto a
    // placeholder and they don't come back by themselves. So once the screens have settled after a change,
    // rebuild (as Dial-E and Droplet do); while locked, wait for the unlock
    property bool screensMoved: false
    Connections {
        target: Quickshell
        function onScreensChanged() { root.screensMoved = true; screensSettle.restart() }
    }
    Timer { id: screensSettle; interval: 1000; onTriggered: root.rebuildForScreens() }
    function rebuildForScreens() {
        if (!screensMoved || Quickshell.screens.length === 0 || lock.locked) return
        screensMoved = false
        Quickshell.reload(false)
    }
    Connections { target: lock; function onLockedChanged() { if (!lock.locked) root.rebuildForScreens() } }
}
