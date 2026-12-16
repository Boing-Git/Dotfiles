import QtQuick
import QtQuick.Effects
import ".."
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Io
import "../theme"

PanelWindow {
    id: topWindow
    
    
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    WlrLayershell.namespace: "quickshell"
    WlrLayershell.layer: WlrLayer.Top
    property bool hasAnyPopupOpen: launcherItem.expanded || controlCenterItem.expanded || wallpaperSwitcherItem.expanded || colorSchemeSwitcherItem.expanded || powerMenuItem.expanded || polkitItem.expanded || emojiPickerItem.expanded || cheatSheetItem.expanded
    WlrLayershell.keyboardFocus: hasAnyPopupOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    implicitHeight: 750
    color: "transparent"

    property bool _forceDropGrab: false

    HyprlandFocusGrab {
        id: globalFocusGrab
        windows: [topWindow]
        onActiveChanged: console.log("[DEBUG] HyprlandFocusGrab active changed to:", active)
        active: !_forceDropGrab && topWindow.hasAnyPopupOpen
        onCleared: {
            console.log("[DEBUG] HyprlandFocusGrab onCleared fired! active:", active);
            if (active) {
                // Delay close so screenshot tools (grimblast/slurp) that briefly
                // steal focus don't cause panels to vanish before the capture frame.
                focusLostCloseTimer.restart();
            }
        }
    }

    Timer {
        id: focusLostCloseTimer
        interval: 400
        repeat: false
        onTriggered: {
            // Only close if focus grab is still gone (not a brief screenshot tool steal)
            if (!globalFocusGrab.active && !_forceDropGrab) {
                closeAll();
            }
        }
    }

    property string pillPos: Vars.pillPosition || "Top"
    property int defaultEdgeMargin: (Vars.panelStyle === "Flat" || Vars.panelStyle === "Attached") ? 0 : currentSpacingSmall
    // "Flat" sits flush against the screen edge exactly like "Attached" (see defaultEdgeMargin
    // above) — the InvertedCorner decorations below need to show for it too, now that
    // Vars.getTopLeftRadius etc. also flatten the edge-touching corner for "Flat".
    property bool isFlushStyle: Vars.panelStyle === "Attached" || Vars.panelStyle === "Flat"


    Binding { target: MorphState; property: "pillWidth"; value: clockPill.width }
    Binding { target: MorphState; property: "pillHeight"; value: clockPill.height }
    // A panel stays drawn until it has shrunk back into the pill's shape
    readonly property bool anyPanelGrown: MorphState.grown(launcherItem.panel) || MorphState.grown(controlCenterItem.panel) || MorphState.grown(powerMenuItem.panel) || MorphState.grown(polkitItem.panel) || MorphState.grown(notificationPopupItem.panel) || MorphState.grown(emojiPickerItem.panel) || MorphState.grown(wallpaperSwitcherItem.panel) || MorphState.grown(colorSchemeSwitcherItem.panel) || MorphState.grown(cheatSheetItem.panel)

    // everything that opens over the pill, in one list (ux-expert law 7: every "is something
    // else open" check below reads it, so a new panel is added once, here)
    readonly property var overlays: [launcherItem, controlCenterItem, wallpaperSwitcherItem, colorSchemeSwitcherItem, powerMenuItem, polkitItem, notificationPopupItem, emojiPickerItem, cheatSheetItem, volumeOsdItem, brightnessOsdItem, mediaIslandItem]
    // any of them up but `self` and those in `skip`
    function othersUp(self, skip) {
        return overlays.some(it => it !== self && !(skip && skip.indexOf(it) >= 0) && (it.expanded === true || it.isVisible === true))
    }

    signal popupOpened
    onPopupOpened: {
        topWindow.suppressHover = true;
        pillGraceTimer.stop();
        topWindow.pillHoverGrace = false;
    }
    signal openOverviewRequested
    signal openGameLibraryRequested

    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false

    property int currentSpacingSmall: Vars.spacingSmall !== undefined ? Vars.spacingSmall : 11
    property int currentRadiusExtraLarge: Vars.radiusExtraLarge !== undefined ? Vars.radiusExtraLarge : 38
    property int currentAnimationDuration: Vars.animationDuration !== undefined ? Vars.animationDuration : 240

    Process {
        id: gameModeChecker
        command: ["bash", "-c", "grep -qi 'GameMode[ \t]*=[ \t]*true' ~/.config/hypr/modules/variables.lua && echo 'true' || echo 'false'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                topWindow.gameMode = (this.text.trim() === 'true');
            }
        }
    }

    function closeAllExcept(item) {
        if (item !== launcherItem) launcherItem.expanded = false;
        if (item !== controlCenterItem) controlCenterItem.expanded = false;
        if (item !== wallpaperSwitcherItem) wallpaperSwitcherItem.expanded = false;
        if (item !== colorSchemeSwitcherItem) colorSchemeSwitcherItem.expanded = false;
        if (item !== powerMenuItem) powerMenuItem.expanded = false;
        if (item !== emojiPickerItem) emojiPickerItem.expanded = false;
        if (item !== cheatSheetItem) cheatSheetItem.expanded = false;
        if (item !== notificationPopupItem) notificationPopupItem.expanded = false;
        if (item !== workspacesItem) workspacesItem.cancelOverlay();
        if (item !== volumeOsdItem) volumeOsdItem.isVisible = false;
        if (item !== brightnessOsdItem) brightnessOsdItem.isVisible = false;
    }

    function closeAll() {
        closeAllExcept(null);
    }

    mask: Region {
        Region {
            item: topWindow.hasAnyPopupOpen ? popupScrim : null
        }
        Region {
            item: clockPill.isShown ? clockPill : clockHoverZone
        }
        Region {
            item: (workspacesItem.overlayVisible && !workspacesItem.forceHidePill) ? workspacesItem.panelMask : null
        }
        Region {
            item: controlCenterItem.expanded ? controlCenterItem.panelMask : null
        }
        Region {
            item: launcherItem.expanded ? launcherItem.panelMask : null
        }
        Region {
            item: powerMenuItem.expanded ? powerMenuItem.panelMask : null
        }
        Region {
            item: polkitItem.expanded ? polkitScrim : null
        }
        Region {
            item: wallpaperSwitcherItem.expanded ? wallpaperSwitcherItem.panelMask : null
        }
        Region {
            item: colorSchemeSwitcherItem.expanded ? colorSchemeSwitcherItem.panelMask : null
        }
        Region {
            item: notificationPopupItem.expanded ? notificationPopupItem.panelMask : null
        }
        Region {
            item: emojiPickerItem.expanded ? emojiPickerItem.panelMask : null
        }
        Region {
            item: cheatSheetItem.expanded ? cheatSheetItem.panelMask : null
        }
        Region {
            item: volumeOsdItem.isVisible ? volumeOsdItem.panelMask : null
        }
        Region {
            item: brightnessOsdItem.isVisible ? brightnessOsdItem.panelMask : null
        }
        Region {
            item: mediaIslandItem.isVisible ? mediaIslandItem.panelMask : null
        }
    }

    // Restored popupScrim because Hyprland drops OnDemand focus on every commit
    // if the pointer is over another window. Exclusive focus + Scrim is required for animations.
    MouseArea {
        id: popupScrim
        anchors.fill: parent
        enabled: topWindow.hasAnyPopupOpen
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onWheel: (wheel) => wheel.accepted = true
        onClicked: closeAll()
        z: -1
    }

    property bool suppressHover: false
    property bool pillHoverGrace: false
    property bool pillHoverActive: clockHoverArea.containsMouse || clockPill.isHovered
    onPillHoverActiveChanged: {
        if (pillHoverActive) {
            pillGraceTimer.stop();
            topWindow.pillHoverGrace = true;
        } else {
            topWindow.suppressHover = false;
            pillGraceTimer.restart();
        }
    }

    Timer {
        id: pillGraceTimer
        interval: 400
        repeat: false
        onTriggered: topWindow.pillHoverGrace = false
    }

    Item {
        id: clockHoverZone
        // Mirrors clockPill's own geometry directly instead of recomputing it independently, so
        // the hover zone can never drift from the pill's actual rendered bounds (e.g. by missing
        // defaultEdgeMargin or guessing its cross-axis thickness).
        width: clockPill.width
        height: clockPill.height
        x: clockPill.x
        y: clockPill.y

        MouseArea {
            id: clockHoverArea
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.NoButton
            onEntered: {
                if (!(launcherItem.expanded || controlCenterItem.expanded || wallpaperSwitcherItem.expanded || colorSchemeSwitcherItem.expanded || powerMenuItem.expanded || polkitItem.expanded || notificationPopupItem.expanded || emojiPickerItem.expanded || cheatSheetItem.expanded || volumeOsdItem.isVisible || workspacesItem.overlayVisible)) {
                    topWindow.suppressHover = false;
                }
            }
            onExited: {
                topWindow.suppressHover = false;
            }
            onPositionChanged: {
                if (topWindow.suppressHover && !(launcherItem.expanded || controlCenterItem.expanded || wallpaperSwitcherItem.expanded || colorSchemeSwitcherItem.expanded || powerMenuItem.expanded || polkitItem.expanded || notificationPopupItem.expanded || emojiPickerItem.expanded || cheatSheetItem.expanded || volumeOsdItem.isVisible || workspacesItem.overlayVisible)) {
                    topWindow.suppressHover = false;
                }
            }
        }
    }

    readonly property var hyprMonitor: Hyprland.monitorFor(topWindow.screen)
    property bool isWindowPushingPill: false

    function updateWindowPushing() {
        if (!HyprlandData || !HyprlandData.windowList) {
            isWindowPushingPill = false;
            return;
        }
        var list = HyprlandData.windowList;
        if (list.length === 0) {
            isWindowPushingPill = false;
            return;
        }

        var curWsId = hyprMonitor?.activeWorkspace?.id ?? (Hyprland.focusedWorkspace?.id ?? 1);
        var curMonId = hyprMonitor?.id;
        var monX = hyprMonitor?.x ?? (topWindow.screen ? topWindow.screen.x : 0);
        var monY = hyprMonitor?.y ?? (topWindow.screen ? topWindow.screen.y : 0);
        var monW = topWindow.screen ? topWindow.screen.width : (hyprMonitor?.width ?? 1920);
        var monH = topWindow.screen ? topWindow.screen.height : (hyprMonitor?.height ?? 1080);

        var pillW = clockPill.width > 0 ? clockPill.width : 100;
        var pillH = clockPill.height > 0 ? clockPill.height : 40;
        var margin = topWindow.defaultEdgeMargin;
        var pillX = 0;
        var pillY = 0;

        if (topWindow.pillPos === "Bottom") {
            pillX = (monW - pillW) / 2;
            pillY = monH - pillH - margin;
        } else if (topWindow.pillPos === "Left") {
            pillX = margin;
            pillY = (monH - pillH) / 2;
        } else if (topWindow.pillPos === "Right") {
            pillX = monW - pillW - margin;
            pillY = (monH - pillH) / 2;
        } else { // Top
            pillX = (monW - pillW) / 2;
            pillY = margin;
        }

        var cushion = 10;
        var pLeft = pillX - cushion;
        var pRight = pillX + pillW + cushion;
        var pTop = pillY - cushion;
        var pBottom = pillY + pillH + cushion;

        var pushing = false;
        for (var i = 0; i < list.length; i++) {
            var win = list[i];
            if (!win || !win.mapped || win.hidden) continue;

            var winWsId = win.workspace ? win.workspace.id : null;
            var onThisWs = (winWsId === curWsId) || win.pinned;
            if (!onThisWs) continue;

            if (curMonId !== undefined && win.monitor !== undefined && win.monitor !== curMonId) {
                continue;
            }

            if (win.fullscreen && win.fullscreen !== 0) {
                pushing = true;
                break;
            }

            if (!win.at || !win.size || win.size[0] <= 0 || win.size[1] <= 0) continue;

            var wx = win.at[0] - monX;
            var wy = win.at[1] - monY;
            var ww = win.size[0];
            var wh = win.size[1];

            if ((wx < pRight) && (wx + ww > pLeft) && (wy < pBottom) && (wy + wh > pTop)) {
                pushing = true;
                break;
            }
        }
        if (isWindowPushingPill !== pushing) {
            isWindowPushingPill = pushing;
        }
    }

    Connections {
        target: HyprlandData
        function onWindowListChanged() {
            if (Vars.clockPillMode === "Dodge Windows" || Vars.clockPillMode === "Dodge") {
                topWindow.updateWindowPushing();
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (Vars.clockPillMode === "Dodge Windows" || Vars.clockPillMode === "Dodge") {
                topWindow.updateWindowPushing();
            }
        }
    }

    Timer {
        interval: 150
        running: Vars.clockPillMode === "Dodge Windows" || Vars.clockPillMode === "Dodge"
        repeat: true
        onTriggered: topWindow.updateWindowPushing()
    }

    ClockPill {
        id: clockPill
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change (e.g. Left -> Top)
        // can't leave the pill part-anchored to the old edge while the other axis has already
        // moved to the new one (the cause of the pill rendering dead-center on a live change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }

        readonly property bool hasAnyOverlay: topWindow.anyPanelGrown || topWindow.othersUp(null) || workspacesItem.overlayVisible
        readonly property bool isHoverTriggered: !topWindow.suppressHover && (topWindow.pillHoverGrace || clockHoverArea.containsMouse || clockPill.isHovered)

        property bool isShown: {
            if (hasAnyOverlay) return false;
            var mode = Vars.clockPillMode || "Always Visible";
            if (mode === "Always Visible" || mode === "Always") {
                return true;
            }
            if (mode === "Dodge Windows" || mode === "Dodge") {
                return (!topWindow.isWindowPushingPill || isHoverTriggered);
            }
            return isHoverTriggered;
        }

        opacity: isShown ? 1.0 : 0.0
        visible: opacity > 0

        // A panel grows out of the pill and shrinks back into it, so the pill swaps with it in
        // one frame: fading, the two translucent shapes stack into a darker block
        property bool handingOver: false
        onHasAnyOverlayChanged: {
            if (hasAnyOverlay) handingOver = true;
            else handoverEnd.restart();
        }
        Timer { id: handoverEnd; interval: 100; onTriggered: clockPill.handingOver = false }

        Behavior on opacity {
            enabled: !topWindow.gameMode
            NumberAnimation {
                duration: (clockPill.hasAnyOverlay || clockPill.handingOver) ? 0 : currentAnimationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: clockPill.isShown ? Vars.customEmphasizedDecelerate : Vars.customEmphasizedAccelerate
            }
        }

        onClicked: {
            topWindow.suppressHover = true;
            pillGraceTimer.stop();
            topWindow.pillHoverGrace = false;
            // with a player, the first click grows the pill into what's playing (a click on
            // that opens the control centre)
            if (mediaIslandItem.player && !mediaIslandItem.isVisible) {
                mediaIslandItem.popOut(4000);
                if (mediaIslandItem.isVisible)
                    return;
            }
            toggleControlCenter();
        }
        onBadgeClicked: {
            topWindow.suppressHover = true;
            pillGraceTimer.stop();
            topWindow.pillHoverGrace = false;
            toggleControlCenter();
        }
        onRightClicked: {
            topWindow.suppressHover = true;
            pillGraceTimer.stop();
            topWindow.pillHoverGrace = false;
            toggleLauncher();
        }
        onScrolled: delta => {
            if (workspacesItem) {
                workspacesItem.handleScroll(delta);
            }
        }
    }

    HyprWorkspaces {
        id: workspacesItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        forceHidePill: topWindow.othersUp(null)

        onRequestCloseAll: {
            // A workspace switch happened and the pill is visible — dismiss any open popups
            closeAllExcept(workspacesItem);
        }
    }

    Launcher {
        id: launcherItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        width: 100
        height: 40
        focusWindow: topWindow

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(launcherItem);
            }
        }
        
        onOpenSettingsRequested: {
            toggleSettings();
        }
    }

    function toggleLauncher() {
        if (!polkitItem.expanded) {
            if (launcherItem.expanded && !launcherItem.searchText.startsWith("/")) {
                launcherItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(launcherItem);
                launcherItem.expanded = true;
                launcherItem.searchText = "";
                _forceDropGrab = false;
            }
        }
    }

    function toggleControlCenter() {
        if (!polkitItem.expanded) {
            let wasExpanded = controlCenterItem.expanded;
            if (wasExpanded) {
                controlCenterItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(controlCenterItem);
                controlCenterItem.expanded = true;
                _forceDropGrab = false;
            }
        }
    }

    function toggleWallpaper() {
        if (!polkitItem.expanded) {
            let wasExpanded = wallpaperSwitcherItem.expanded;
            if (wasExpanded) {
                wallpaperSwitcherItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(wallpaperSwitcherItem);
                wallpaperSwitcherItem.expanded = true;
                _forceDropGrab = false;
            }
        }
    }

    function toggleCheatSheet() {
        if (!polkitItem.expanded) {
            let wasExpanded = cheatSheetItem.expanded;
            if (wasExpanded) {
                cheatSheetItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(cheatSheetItem);
                cheatSheetItem.expanded = true;
                _forceDropGrab = false;
            }
        }
    }

    function toggleColorScheme() {
        if (!polkitItem.expanded) {
            let wasExpanded = colorSchemeSwitcherItem.expanded;
            if (wasExpanded) {
                colorSchemeSwitcherItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(colorSchemeSwitcherItem);
                colorSchemeSwitcherItem.expanded = true;
                _forceDropGrab = false;
            }
        }
    }

    function togglePowerMenu() {
        if (!polkitItem.expanded) {
            let wasExpanded = powerMenuItem.expanded;
            if (wasExpanded) {
                powerMenuItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(powerMenuItem);
                powerMenuItem.expanded = true;
                _forceDropGrab = false;
            }
        }
    }

    function toggleEmojiPicker() {
        if (!polkitItem.expanded) {
            if (launcherItem.expanded && launcherItem.searchText === "/emoji ") {
                launcherItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(launcherItem);
                launcherItem.expanded = true;
                launcherItem.searchText = "/emoji ";
                _forceDropGrab = false;
            }
        }
    }

    function toggleClipboard() {
        if (!polkitItem.expanded) {
            if (launcherItem.expanded && launcherItem.searchText === "/clipboard ") {
                launcherItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(launcherItem);
                launcherItem.expanded = true;
                launcherItem.searchText = "/clipboard ";
                _forceDropGrab = false;
            }
        }
    }

    // the AI: the launcher in its /ask mode (Super + A, through scripts/shell)
    function toggleAssistant() {
        if (!polkitItem.expanded) {
            if (launcherItem.expanded && launcherItem.searchText.startsWith("/ask")) {
                launcherItem.expanded = false;
            } else {
                topWindow.popupOpened();
                _forceDropGrab = true;
                closeAllExcept(launcherItem);
                launcherItem.expanded = true;
                launcherItem.searchText = "/ask ";
                _forceDropGrab = false;
            }
        }
    }

    // the dotfiles' Settings app (shared/settings, its own window) at Puffy's page
    function toggleSettings() {
        Quickshell.execDetached([Quickshell.shellDir + "/../scripts/settings", "puffy"]);
    }

    PowerMenu {
        id: powerMenuItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        width: 100
        height: 40
        focusWindow: topWindow

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(powerMenuItem);
            }
        }
    }

    Rectangle {
        id: polkitScrim
        anchors.fill: parent
        color: Qt.rgba(Theme.scrim.r, Theme.scrim.g, Theme.scrim.b, 0.32)   // M3 scrim
        opacity: polkitItem.expanded ? 1.0 : 0.0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: {
                if (polkitItem.flow) {
                    polkitItem.flow.cancelAuthenticationRequest();
                }
            }
        }
    }

    PolkitDialog {
        id: polkitItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        width: polkitItem.panel.width
        height: polkitItem.panel.height
        focusWindow: topWindow

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(polkitItem);
            }
        }
    }

    NotificationPopup {
        id: notificationPopupItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        width: 100
        height: 40
        focusWindow: topWindow

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(notificationPopupItem);
            }
        }
    }

    ControlCenter {
        id: controlCenterItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        width: 100
        height: 40
        focusWindow: topWindow
        forceHidePill: topWindow.othersUp(controlCenterItem, [mediaIslandItem])

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(controlCenterItem);
            }
        }

        onOpenColorSchemeRequested: {
            toggleColorScheme();
            // its header's back returns to the control centre
            colorSchemeSwitcherItem.fromControlCenter = colorSchemeSwitcherItem.expanded;
        }

        onOpenSettingsRequested: {
            toggleSettings();
        }

        onOpenWallpaperRequested: {
            toggleWallpaper();
            // its header's back returns to the control centre
            wallpaperSwitcherItem.fromControlCenter = wallpaperSwitcherItem.expanded;
        }

        onOpenPowerMenuRequested: {
            togglePowerMenu();
        }

        onOpenOverviewRequested: {
            closeAll();
            Qt.callLater(() => { topWindow.openOverviewRequested(); });
        }

        onOpenGameLibraryRequested: {
            closeAll();
            Qt.callLater(() => { topWindow.openGameLibraryRequested(); });
        }

        onOpenCheatSheetRequested: {
            toggleCheatSheet();
            // its header's back returns to the control centre
            cheatSheetItem.fromControlCenter = cheatSheetItem.expanded;
        }
    }

    VolumeOsd {
        id: volumeOsdItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        preventShow: launcherItem.expanded || controlCenterItem.expanded || wallpaperSwitcherItem.expanded || colorSchemeSwitcherItem.expanded || powerMenuItem.expanded || polkitItem.expanded || notificationPopupItem.expanded || emojiPickerItem.expanded || cheatSheetItem.expanded || MorphState.grown(launcherItem.panel) || MorphState.grown(controlCenterItem.panel) || MorphState.grown(powerMenuItem.panel) || MorphState.grown(polkitItem.panel) || MorphState.grown(notificationPopupItem.panel) || MorphState.grown(emojiPickerItem.panel) || MorphState.grown(wallpaperSwitcherItem.panel) || MorphState.grown(colorSchemeSwitcherItem.panel) || MorphState.grown(cheatSheetItem.panel) || brightnessOsdItem.isVisible
    }

    BrightnessOsd {
        id: brightnessOsdItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        preventShow: launcherItem.expanded || controlCenterItem.expanded || wallpaperSwitcherItem.expanded || colorSchemeSwitcherItem.expanded || powerMenuItem.expanded || polkitItem.expanded || notificationPopupItem.expanded || emojiPickerItem.expanded || cheatSheetItem.expanded || MorphState.grown(launcherItem.panel) || MorphState.grown(controlCenterItem.panel) || MorphState.grown(powerMenuItem.panel) || MorphState.grown(polkitItem.panel) || MorphState.grown(notificationPopupItem.panel) || MorphState.grown(emojiPickerItem.panel) || MorphState.grown(wallpaperSwitcherItem.panel) || MorphState.grown(colorSchemeSwitcherItem.panel) || MorphState.grown(cheatSheetItem.panel) || volumeOsdItem.isVisible
    }

    // what's playing, grown out of the pill (a song starts or changes; a rest on the pill)
    MediaIsland {
        id: mediaIslandItem
        gameMode: topWindow.gameMode
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        pillWidth: clockPill.width
        pillHeight: clockPill.height
        pillHovered: topWindow.pillHoverActive
        preventShow: topWindow.hasAnyPopupOpen || notificationPopupItem.expanded || volumeOsdItem.isVisible || brightnessOsdItem.isVisible || workspacesItem.overlayVisible || MorphState.grown(launcherItem.panel) || MorphState.grown(controlCenterItem.panel) || MorphState.grown(powerMenuItem.panel) || MorphState.grown(emojiPickerItem.panel) || MorphState.grown(wallpaperSwitcherItem.panel) || MorphState.grown(colorSchemeSwitcherItem.panel) || MorphState.grown(cheatSheetItem.panel)
        onPillClicked: {
            topWindow.suppressHover = true;
            pillGraceTimer.stop();
            topWindow.pillHoverGrace = false;
            toggleControlCenter();
        }
        onPillRightClicked: {
            topWindow.suppressHover = true;
            pillGraceTimer.stop();
            topWindow.pillHoverGrace = false;
            toggleLauncher();
        }
        onScrolled: delta => workspacesItem.handleScroll(delta)
    }

    WallpaperSwitcher {
        id: wallpaperSwitcherItem
        onBackToControlCenter: topWindow.toggleControlCenter()
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        focusWindow: topWindow
        forceHidePill: topWindow.othersUp(wallpaperSwitcherItem, [mediaIslandItem])

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(wallpaperSwitcherItem);
            }
        }

        onCloseRequested: expanded = false
    }

    EmojiPicker {
        id: emojiPickerItem
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        width: 100
        height: 40
        focusWindow: topWindow

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(emojiPickerItem);
            }
        }
    }

    ColorSchemeSwitcher {
        id: colorSchemeSwitcherItem
        onBackToControlCenter: topWindow.toggleControlCenter()
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        focusWindow: topWindow
        forceHidePill: topWindow.othersUp(colorSchemeSwitcherItem, [mediaIslandItem])

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                launcherItem.expanded = false;
                controlCenterItem.expanded = false;
                wallpaperSwitcherItem.expanded = false;
                powerMenuItem.expanded = false;
                emojiPickerItem.expanded = false;
            }
        }

        onCloseRequested: expanded = false
    }

    KeybindCheatSheet {
        id: cheatSheetItem
        onBackToControlCenter: topWindow.toggleControlCenter()
        gameMode: topWindow.gameMode
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four margin lines, so a pillPos change can't leave this
        // item part-anchored to the old edge while the other axis has already moved to the new
        // one (that mismatch is what caused panels to render mid-screen, or with zero effective
        // size, right after a live position change).
        x: {
            if (topWindow.pillPos === "Left") return topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Right") return parent.width - width - topWindow.defaultEdgeMargin;
            return (parent.width - width) / 2;
        }
        y: {
            if (topWindow.pillPos === "Bottom") return parent.height - height - topWindow.defaultEdgeMargin;
            if (topWindow.pillPos === "Left" || topWindow.pillPos === "Right") return (parent.height - height) / 2;
            return topWindow.defaultEdgeMargin;
        }
        focusWindow: topWindow
        forceHidePill: topWindow.othersUp(cheatSheetItem, [mediaIslandItem])

        onExpandedChanged: {
            if (expanded) {
                topWindow.popupOpened();
                closeAllExcept(cheatSheetItem);
            }
        }

        onCloseRequested: expanded = false
    }

    Repeater {
        model: [launcherItem, clockPill, workspacesItem, powerMenuItem, emojiPickerItem, colorSchemeSwitcherItem, wallpaperSwitcherItem, controlCenterItem, notificationPopupItem, polkitItem, volumeOsdItem, brightnessOsdItem, cheatSheetItem, mediaIslandItem]
        delegate: Item {
            id: cornerHost
            property var targetPanel: modelData
            property bool hasPanel: !!(targetPanel?.panel)
            property real px: (targetPanel?.x ?? 0) + (targetPanel?.panel?.x ?? 0)
            property real py: (targetPanel?.y ?? 0) + (targetPanel?.panel?.y ?? 0)
            property real pw: targetPanel?.panel?.width ?? targetPanel?.width ?? 0
            property real ph: targetPanel?.panel?.height ?? targetPanel?.height ?? 0
            property string pos: Vars.pillPosition || "Top"
            // A SquircleMask panel draws its own inverted corners (one fill, no seam)
            readonly property bool flares: hasPanel && targetPanel.panel.attachEdge !== undefined
            readonly property real cornerRadius: Math.max(0, Math.min(currentRadiusExtraLarge, Math.min(pw, ph) / 2))
            Binding {
                when: cornerHost.flares
                target: cornerHost.flares ? cornerHost.targetPanel.panel : null
                property: "attachEdge"
                value: topWindow.isFlushStyle ? cornerHost.pos.toLowerCase() : ""
            }
            Binding {
                when: cornerHost.flares
                target: cornerHost.flares ? cornerHost.targetPanel.panel : null
                property: "attachRadius"
                value: cornerHost.cornerRadius
            }

            InvertedCorner {
                x: parent.pos === "Right" ? (parent.px + parent.pw - width) : (parent.pos === "Left" ? parent.px : parent.px - width)
                y: (parent.pos === "Right" || parent.pos === "Left") ? parent.py - height : (parent.pos === "Bottom" ? parent.py + parent.ph - height : parent.py)
                side: parent.pos === "Right" ? "bottom-right" : (parent.pos === "Left" ? "bottom-left" : (parent.pos === "Bottom" ? "bottom-right" : "top-right"))
                visible: topWindow.isFlushStyle && !parent.flares && opacity > 0 && parent.pw > 0 && parent.ph > 0
                color: (parent.targetPanel && parent.targetPanel.panel) ? parent.targetPanel.panel.color : "transparent"
                opacity: (parent.targetPanel && parent.targetPanel.panel ? parent.targetPanel.panel.opacity : 1.0) * (parent.targetPanel ? parent.targetPanel.opacity : 1.0)
                radius: Math.max(0, Math.min(currentRadiusExtraLarge, Math.min(parent.pw, parent.ph) / 2))
                antialiasing: true
            }
            InvertedCorner {
                x: (parent.pos === "Right" || parent.pos === "Left") ? (parent.pos === "Right" ? parent.px + parent.pw - width : parent.px) : parent.px + parent.pw
                y: (parent.pos === "Right" || parent.pos === "Left") ? parent.py + parent.ph : (parent.pos === "Bottom" ? parent.py + parent.ph - height : parent.py)
                side: parent.pos === "Right" ? "top-right" : (parent.pos === "Left" ? "top-left" : (parent.pos === "Bottom" ? "bottom-left" : "top-left"))
                visible: topWindow.isFlushStyle && !parent.flares && opacity > 0 && parent.pw > 0 && parent.ph > 0
                color: (parent.targetPanel && parent.targetPanel.panel) ? parent.targetPanel.panel.color : "transparent"
                opacity: (parent.targetPanel && parent.targetPanel.panel ? parent.targetPanel.panel.opacity : 1.0) * (parent.targetPanel ? parent.targetPanel.opacity : 1.0)
                radius: Math.max(0, Math.min(currentRadiusExtraLarge, Math.min(parent.pw, parent.ph) / 2))
                antialiasing: true
            }
        }
    }
}
