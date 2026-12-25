import QtQuick
import QtQuick.Effects
import ".."
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtCore

import "../theme"
import "../core/primitives" as Primitives
import "WallpaperSwitcher"

Item {
    id: root

    Layout.preferredWidth: 100
    Layout.preferredHeight: 40

    property bool expanded: false
    property bool forceHidePill: false
    property var focusWindow: null
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    property alias panel: panel
    property alias panelMask: panelMask

    opacity: forceHidePill ? 0.0 : 1.0
    visible: opacity > 0

    property string wallpaperDir: settings.wallpaperDir || (Quickshell.env("HOME") + "/Pictures/Wallpapers")
    property string currentWallpaper: settings.currentWallpaper

    Settings {
        id: settings
        category: "WallpaperSwitcher"
        property string matugenScheme: "scheme-tonal-spot"
        property string wallpaperDir: ""
        property string currentWallpaper: ""
        property string awwwTransitionType: "wipe"
        property string awwwTransitionStep: "90"
        property string awwwTransitionAngle: "30"
    }

    signal closeRequested
    // opened from the control centre's tile: the header's back goes there (else it closes)
    property bool fromControlCenter: false
    signal backToControlCenter()
    // the header sits by the pill's edge (as the control centre's)
    readonly property bool fromBottom: Vars.pillPosition === "Bottom"



    onExpandedChanged: {
        if (contentLoader.item && contentLoader.item.controls) {
            if (!expanded) {
                fromControlCenter = false;
                MorphState.notifyClosed();
                contentLoader.item.controls.clearSearch();
            } else {
                MorphState.notifyOpened(1100, 650, panel.targetRad, panel);
                contentLoader.item.refresh();
                contentLoader.item.controls.focusSearch();
            }
        } else {
            if (!expanded) MorphState.notifyClosed();
            else MorphState.notifyOpened(1100, 650, panel.targetRad, panel);
        }
    }

    Item {
        id: panelMask
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines plus four bleed-margin lines, so a pillPosition change can't
        // leave this item part-anchored to the old edge while the other axis has already moved
        // to the new one (that mismatch is what made expanded popups fail to render their
        // content after a live position change).
        property real _bleed: root.expanded ? -20 : 0
        x: {
            if (Vars.pillPosition === "Left") return _bleed;
            if (Vars.pillPosition === "Right") return parent.width - width - _bleed;
            return (parent.width - width) / 2;
        }
        y: {
            if (Vars.pillPosition === "Bottom") return parent.height - height - _bleed;
            if (Vars.pillPosition === "Left" || Vars.pillPosition === "Right") return (parent.height - height) / 2;
            return _bleed;
        }
        width: root.expanded ? 640 : 0
        height: root.expanded ? 590 : 0
    }

    Primitives.SquircleMask {
        id: panel
        docked: true
        property bool isBackgroundActive: root.expanded || (MorphState.openCount === 0 && MorphState.activeItem === panel && MorphState.grown(panel))
        // x/y are computed as one atomic expression per axis instead of six independently
        // toggled anchor lines, so a pillPosition change can't leave this item part-anchored to
        // the old edge while the other axis has already moved to the new one (that mismatch is
        // what made expanded popups fail to render their content after a live position change).
        x: {
            if (Vars.pillPosition === "Left") return 0;
            if (Vars.pillPosition === "Right") return parent.width - width;
            return (parent.width - width) / 2;
        }
        y: {
            if (Vars.pillPosition === "Bottom") return parent.height - height;
            if (Vars.pillPosition === "Left" || Vars.pillPosition === "Right") return (parent.height - height) / 2;
            return 0;
        }

        width: root.expanded ? 1100 : (MorphState.anyExpanded ? MorphState.targetWidth : MorphState.pillWidth)
        height: root.expanded ? 650 : (MorphState.anyExpanded ? MorphState.targetHeight : MorphState.pillHeight)

        color: Vars.tColorActive(isBackgroundActive, Theme.surface, Vars.panelOpacity)
        property real targetRad: root.expanded ? Vars.radiusExtraLarge : (MorphState.anyExpanded ? MorphState.targetRadius : Math.min(width, height) / 2)
        topLeftRadius: Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        topRightRadius: Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomLeftRadius: Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomRightRadius: Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)

        opacity: isBackgroundActive || innerUI.opacity > 0 ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on width {
            enabled: !root.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialSlow
            }
        }
        Behavior on height {
            enabled: !root.gameMode
            NumberAnimation {
                duration: Vars.animationDuration
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Vars.customExpressiveSpatialSlow
            }
        }

        Item {
            id: innerUI
            anchors.centerIn: parent
            width: Math.max(1, parent.width - Vars.spacingLarge * 2)
            height: Math.max(1, parent.height - Vars.spacingLarge * 2)

            opacity: root.expanded ? 1.0 : 0.0
            visible: root.expanded || opacity > 0
            clip: true
            Behavior on opacity {
                enabled: !root.gameMode
                NumberAnimation {
                    duration: Vars.animationDuration
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Vars.getFadeCurve(root.expanded)
                }
            }

            Loader {
                id: contentLoader
                anchors.fill: parent
                // built at the first opening, then kept, so the next ones show the pictures at once
                active: opened
                property bool opened: false
                Connections { target: root; function onExpandedChanged() { if (root.expanded) contentLoader.opened = true } }
                asynchronous: false
                onLoaded: {
                    if (root.expanded && item && item.controls) {
                        item.controls.focusSearch();
                    }
                }
                sourceComponent: Component {
                    Item {
                        property var controls: controlsBar
                        // opened again: from the top, with the folder looked at anew
                        function refresh() {
                            gridView.positionViewAtBeginning();
                            loadWallpapersProc.running = true;
                        }
                        width: 1052
                        height: parent.height
                        anchors.left: parent.left
                        anchors.top: parent.top

                        // the control centre pages' header (Primitives.PageHeader) with the search in
                        // it, by the pill's edge; the grid fills the rest
                        WallpaperGrid {
                            id: gridView
                            width: parent.width
                            y: root.fromBottom ? 0 : headerBand.height
                            height: parent.height - headerBand.height
                            model: sortFilterProxyModel.proxyModel
                            rootRef: root

                            onWallpaperSelected: path => {
                                executeWallpaperChange(path);
                            }
                            onRequestFocusSearch: {
                                gridView.positionViewAtBeginning();
                                controlsBar.focusSearch();
                            }
                        }

                        QsText {
                            anchors.centerIn: gridView
                            visible: proxyModelObj.count === 0 && !loadWallpapersProc.running
                            text: wallpaperModel.count === 0 ? "No pictures in " + root.wallpaperDir.replace(Quickshell.env("HOME"), "~") : "No wallpapers match"
                            font.pixelSize: 14
                            color: Theme.on_surface_variant
                        }

                        Item {
                            id: headerBand
                            width: parent.width
                            height: pageHeader.implicitHeight + Vars.spacingMedium
                            y: root.fromBottom ? parent.height - height : 0
                            // a hairline once pictures have gone under it
                            Rectangle {
                                y: root.fromBottom ? 0 : parent.height - 1
                                width: parent.width
                                height: 1
                                color: Theme.outline_variant
                                opacity: (root.fromBottom ? !gridView.atYEnd : !gridView.atYBeginning) ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 150 } }
                            }

                            Primitives.PageHeader {
                                id: pageHeader
                                anchors.left: parent.left
                                anchors.right: parent.right
                                y: root.fromBottom ? Vars.spacingMedium : 0
                                title: "Wallpapers"
                                subtitle: proxyModelObj.count === wallpaperModel.count ? wallpaperModel.count + " wallpapers" : proxyModelObj.count + " of " + wallpaperModel.count
                                busy: Theme.generating
                                backIcon: root.fromControlCenter ? "arrow_back" : "close"
                                wideTrailing: true
                                onBack: { const cc = root.fromControlCenter; root.expanded = false; if (cc) root.backToControlCenter() }

                                WallpaperControls {
                                    id: controlsBar
                                    rootRef: root
                                    settingsRef: settings
                                    loadWallpapersProcRef: loadWallpapersProc
                                    gridViewRef: gridView
                                    autocompleteProcRef: autocompleteProc
                                    autocompleteModelRef: autocompleteModel
                                }
                            }
                        }

                        ListModel { id: wallpaperModel }
                        ListModel { id: proxyModelObj }

                        QtObject {
                            id: sortFilterProxyModel
                            property string filterText: controls ? controls.filterText : ""
                            onFilterTextChanged: updateVisualGrid()
                            // filled away from the grid, which then draws it once
                            function updateVisualGrid() {
                                gridView.model = null;
                                proxyModelObj.clear();
                                for (var i = 0; i < wallpaperModel.count; i++) {
                                    var item = wallpaperModel.get(i);
                                    if (Vars.fuzzyMatch(filterText, item.fileName) || (item.folderName && Vars.fuzzyMatch(filterText, item.folderName))) {
                                        proxyModelObj.append({
                                            "filePath": item.filePath,
                                            "fileName": item.fileName,
                                            "folderName": item.folderName
                                        });
                                    }
                                }
                                gridView.model = proxyModelObj;
                            }
                            property var proxyModel: proxyModelObj
                        }

                        Process {
                            id: loadWallpapersProc
                            property string defaultDir: Quickshell.env("HOME") + "/Pictures/Wallpapers"
                            property string resolvedDir: root.wallpaperDir.replace(/^~/, Quickshell.env("HOME"))
                            // Validate dir with -d, fall back to default if it doesn't exist
                            command: ["bash", "-c",
                                "DIR='" + resolvedDir.replace(/'/g, "'\\''") + "'; " +
                                "if [ ! -d \"$DIR\" ]; then DIR='" + defaultDir + "'; fi; " +
                                // (the trailing / lets a folder that is a link work too)
                                // (a HEIC / HEIF / WebP gets the PNG its thumbnail is drawn from: made once)
                                "list=$(find \"$DIR\"/ -maxdepth 4 -type f | grep -iE '\\.(jpg|jpeg|png|gif|webp|heic|heif)$'); " +
                                "printf '%s\\n' \"$list\" | grep -iE '\\.(hei[cf]|webp)$' | xargs -r -d '\\n' \"$HOME/Dotfiles/scripts/wallpaper\" readable >/dev/null; " +
                                "printf '%s\\n' \"$list\""
                            ]
                            running: true
                            stdout: StdioCollector {
                                property string last: ""
                                onStreamFinished: {
                                    // the same pictures as last time: leave the grid be
                                    if (this.text === last) return;
                                    last = this.text;
                                    wallpaperModel.clear();
                                    var lines = this.text.split("\n");
                                    var items = [];
                                    for (var i = 0; i < lines.length; i++) {
                                        var path = lines[i].trim();
                                        if (path.length > 0) {
                                            var pathParts = path.split('/');
                                            var folderName = pathParts.length > 1 ? pathParts[pathParts.length - 2] : "";
                                            var name = pathParts[pathParts.length - 1];
                                            items.push({
                                                "filePath": path,
                                                "fileName": name,
                                                "folderName": folderName
                                            });
                                        }
                                    }


                                    items.sort((a, b) => a.fileName.toLowerCase().localeCompare(b.fileName.toLowerCase()));
                                    for (var j = 0; j < items.length; j++) {
                                        wallpaperModel.append(items[j]);
                                    }
                                    sortFilterProxyModel.updateVisualGrid();
                                }
                            }
                            stderr: StdioCollector {
                                onStreamFinished: {
                                    var errText = this.text.trim();
                                    if (errText.length > 0) {
                                        console.log("WallpaperSwitcher find stderr: " + errText);
                                    }
                                }
                            }
                        }

                        ListModel { id: autocompleteModel }

                        Process {
                            id: autocompleteProc
                            stdout: StdioCollector {
                                onStreamFinished: {
                                    autocompleteModel.clear();
                                    var lines = this.text.split("\n");
                                    for (var i = 0; i < lines.length; i++) {
                                        var path = lines[i].trim();
                                        if (path.length > 0) {
                                            autocompleteModel.append({
                                                "path": path
                                            });
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // the wallpaper (scripts/wallpaper: in the effect and colours of Settings → Theme, through awww
    // with the chosen transition), then its colours (theme/Theme.qml: matugen
    // and set-theme.sh, which recolours Puffy where it stands: nothing restarts)
    function executeWallpaperChange(filePath) {
        settings.currentWallpaper = filePath;
        Quickshell.execDetached([Quickshell.env("HOME") + "/Dotfiles/scripts/wallpaper", filePath,
            "--transition-type", settings.awwwTransitionType || "wipe",
            "--transition-angle", settings.awwwTransitionAngle || "30",
            "--transition-step", settings.awwwTransitionStep || "90"]);
        Theme.fromWallpaper(filePath, settings.matugenScheme || "scheme-auto", Theme.mode);
    }

}
