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

    property string currentTheme: ""
    property string currentMode: "dark"

    signal closeRequested()
    // opened from the control centre's tile: back goes there (else it closes), as every page's
    // header (Primitives.PageHeader) does; it leads the strip
    property bool fromControlCenter: false
    signal backToControlCenter()

    // the launcher's panel, with schemes for apps: a carousel of swatches along the pill's edge
    // and the search on the inner side, the light / dark switch at its end. Standing up by a left
    // or right pill (text on its side), lying down by a top or bottom one (text level)
    readonly property bool horizontal: Vars.pillPosition === "Top" || Vars.pillPosition === "Bottom"
    readonly property bool barFirst: horizontal ? Vars.pillPosition === "Bottom" : Vars.pillPosition !== "Left"
    readonly property real textAngle: horizontal ? 0 : Vars.pillPosition === "Left" ? -90 : 90
    readonly property real barSize: 56   // M3E search bar height
    readonly property real panelThick: Vars.spacingMedium * 2 + barSize + 12 + carousel.heroSize + 8
    readonly property real panelLong: Math.max(420, Math.min(horizontal ? 900 : 720, (root.parent ? (horizontal ? root.parent.width : root.parent.height) : 1080) - 120, carousel.restLength + Vars.spacingMedium * 2))
    readonly property real panelWidth: horizontal ? panelLong : panelThick
    readonly property real panelHeight: horizontal ? panelThick : panelLong
    readonly property real innerLong: panelLong - Vars.spacingMedium * 2
    readonly property real stripCentre: barFirst ? barSize / 2 : panelThick - Vars.spacingMedium * 2 - barSize / 2

    onExpandedChanged: {
        if (!expanded) {
            fromControlCenter = false;
            MorphState.notifyClosed();
            searchBar.text = "";
        } else {
            MorphState.notifyOpened(root.panelWidth, root.panelHeight, panel.targetRad, panel);
            innerUI.visible = true;
            searchBar.forceActiveFocus();
            innerUI.visible = Qt.binding(() => root.expanded || innerUI.opacity > 0);
            root.reloadThemes();
        }
    }

    function choose(themeName) {
        root.executeThemeChange(themeName);
        root.expanded = false;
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
        width: root.expanded ? root.panelWidth + 40 : 0
        height: root.expanded ? root.panelHeight + 40 : 0
    }

    Primitives.SquircleMask {
        id: panel
        docked: true
        property bool isBackgroundActive: root.expanded || (MorphState.openCount === 0 && MorphState.activeItem === panel && MorphState.grown(panel))
        layer.enabled: false
        layer.samples: Vars.layerSamples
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

        width: root.expanded ? root.panelWidth : (MorphState.anyExpanded ? MorphState.targetWidth : MorphState.pillWidth)
        height: root.expanded ? root.panelHeight : (MorphState.anyExpanded ? MorphState.targetHeight : MorphState.pillHeight)
        Connections {
            target: root
            function onPanelHeightChanged() { if (root.expanded) MorphState.updateDimensions(root.panelWidth, root.panelHeight, panel.targetRad) }
            function onPanelWidthChanged() { if (root.expanded) MorphState.updateDimensions(root.panelWidth, root.panelHeight, panel.targetRad) }
        }

        color: Vars.tColorActive(isBackgroundActive, Theme.surface, Vars.panelOpacity)
        property real targetRad: root.expanded ? Vars.radiusLarge : (MorphState.anyExpanded ? MorphState.targetRadius : Math.min(width, height) / 2)
        topLeftRadius: Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        topRightRadius: Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomLeftRadius: Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomRightRadius: Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)

        opacity: isBackgroundActive || innerUI.opacity > 0 ? 1.0 : 0.0
        visible: opacity > 0

        Behavior on width { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        Behavior on height { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
            enabled: panel.opacity > 0
            onWheel: (wheel) => wheel.accepted = true
        }

        Item {
            id: innerUI
            // Content must never draw outside the morphing panel
            clip: true
            anchors.fill: parent
            anchors.margins: Vars.spacingMedium

            opacity: root.expanded ? 1.0 : 0.0
            visible: root.expanded || opacity > 0
            Behavior on opacity { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.getFadeCurve(root.expanded) } }

            Primitives.HeroCarousel {
                id: carousel
                horizontal: root.horizontal
                x: !root.horizontal && root.barFirst ? root.barSize + 12 : 0
                y: root.horizontal && root.barFirst ? root.barSize + 12 : 0
                width: root.horizontal ? root.innerLong : heroSize + 8
                height: root.horizontal ? heroSize + 8 : root.innerLong
                model: sortFilterProxyModel.proxyModel
                textAngle: root.textAngle
                // the swatch covers the item, so the hero shows by its size and ring alone
                heroFill: false
                onActivated: (index, itemData) => root.choose(itemData.themeName)
                searchSide: root.horizontal ? (root.barFirst ? "up" : "down") : (root.barFirst ? "left" : "right")
                onDismissed: searchBar.forceActiveFocus()
                onSearchWanted: typed => {
                    searchBar.forceActiveFocus();
                    searchBar.searchInput.insert(searchBar.searchInput.length, typed);
                }
                onEscaped: root.expanded = false

                // the scheme's primary down the left half, secondary and tertiary on the right;
                // a tick on the one in use
                front: Component {
                    Item {
                        id: swatch
                        readonly property var scheme: parent ? parent.itemData : null
                        readonly property real r: Math.min(width, height) * 0.3
                        Primitives.Squircle {
                            width: swatch.width / 2 - 1
                            height: swatch.height
                            topLeftRadius: swatch.r
                            bottomLeftRadius: swatch.r
                            antialiasing: true
                            color: swatch.scheme ? swatch.scheme.themePrimary : "transparent"
                            SymbolIcon {
                                anchors.centerIn: parent
                                visible: swatch.scheme && swatch.scheme.themeName === root.currentTheme
                                text: "check"
                                size: Math.min(parent.width, parent.height) * 0.6
                                color: swatch.scheme ? swatch.scheme.themeSurface : "transparent"
                            }
                        }
                        Primitives.Squircle {
                            x: swatch.width / 2 + 1
                            width: swatch.width / 2 - 1
                            height: swatch.height / 2 - 1
                            topRightRadius: swatch.r
                            antialiasing: true
                            color: swatch.scheme ? swatch.scheme.themeSecondary : "transparent"
                        }
                        Primitives.Squircle {
                            x: swatch.width / 2 + 1
                            y: swatch.height / 2 + 1
                            width: swatch.width / 2 - 1
                            height: swatch.height / 2 - 1
                            bottomRightRadius: swatch.r
                            antialiasing: true
                            color: swatch.scheme ? swatch.scheme.themeTertiary : "transparent"
                        }
                    }
                }
                // turned over: a little of the scheme itself, its name on its own surface
                back: Component {
                    Primitives.Squircle {
                        id: preview
                        readonly property var scheme: parent ? parent.itemData : null
                        radius: Math.min(width, height) * 0.3
                        antialiasing: true
                        color: scheme ? scheme.themeSurface : "transparent"
                        Item {
                            anchors.centerIn: parent
                            width: root.horizontal ? preview.width : preview.height
                            height: root.horizontal ? preview.height : preview.width
                            rotation: root.textAngle
                            Column {
                                id: dots
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Repeater {
                                    model: preview.scheme ? [preview.scheme.themePrimary, preview.scheme.themeSecondary, preview.scheme.themeTertiary] : []
                                    Rectangle {
                                        required property var modelData
                                        width: 14
                                        height: 14
                                        radius: 7
                                        color: modelData
                                    }
                                }
                            }
                            Column {
                                anchors.left: dots.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                QsText {
                                    width: parent.width
                                    text: preview.scheme ? preview.scheme.themeName : ""
                                    font.pixelSize: 16
                                    setWeight: 600
                                    color: preview.scheme ? preview.scheme.themeOnSurface : Theme.on_surface
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                                QsText {
                                    width: parent.width
                                    text: (preview.scheme && preview.scheme.themeName === root.currentTheme ? "In use \u00b7 " : "") + (root.currentMode === "dark" ? "Dark" : "Light")
                                    font.pixelSize: 12
                                    color: preview.scheme ? preview.scheme.themeOnSurface : Theme.on_surface
                                    opacity: 0.75
                                }
                            }
                        }
                    }
                }

                QsText {
                    anchors.centerIn: parent
                    width: (root.horizontal ? parent.width : parent.height) - 48
                    rotation: root.textAngle
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    visible: carousel.count === 0 && searchBar.text !== ""
                    text: "No scheme matches \u201c" + searchBar.text + "\u201d"
                    font.pixelSize: 14
                    color: Theme.on_surface_variant
                }
            }

            // the search along the inner side (before the light / dark switch)
            SearchBar {
                id: searchBar
                expanded: root.expanded
                // between the back button and the light / dark switch
                readonly property real lead: root.barSize + 8
                readonly property real stripLength: root.innerLong - 2 * (root.barSize + 8)
                width: stripLength
                height: root.barSize
                x: root.horizontal ? lead : root.stripCentre - stripLength / 2
                y: root.horizontal ? root.stripCentre - root.barSize / 2 : lead + stripLength / 2 - root.barSize / 2
                rotation: root.textAngle
                placeholderText: "Search color schemes..."
                showIcon: true
                containerPadding: Vars.spacingMedium
                outerTopLeftRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                outerTopRightRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                outerBottomLeftRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                outerBottomRightRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                Behavior on width { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Behavior on y { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }

                onTextChanged: carousel.reset()
                onDownPressed: carousel.enter(1)
                onUpPressed: carousel.enter(-1)
                onPastEnd: way => carousel.enter(way)
                onReturnPressed: carousel.activateCurrent()
                onEscapePressed: {
                    if (searchBar.text !== "")
                        searchBar.text = "";
                    else
                        root.expanded = false;
                }
            }

            // back to the control centre, or close
            Primitives.IconButton {
                x: root.horizontal ? 0 : root.stripCentre - width / 2
                y: root.horizontal ? root.stripCentre - height / 2 : 0
                size: root.barSize
                iconSize: 22
                rotation: root.textAngle
                icon: root.fromControlCenter ? "arrow_back" : "close"
                onClicked: { const cc = root.fromControlCenter; root.expanded = false; if (cc) root.backToControlCenter() }
            }

            // light or dark: the icon says which is on, a click turns to the other
            Primitives.IconButton {
                id: modeButton
                x: root.horizontal ? root.innerLong - width : root.stripCentre - width / 2
                y: root.horizontal ? root.stripCentre - height / 2 : root.innerLong - height
                size: root.barSize
                iconSize: 22
                icon: root.currentMode === "dark" ? "dark_mode" : "light_mode"
                Behavior on y { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                onClicked: {
                    root.currentMode = root.currentMode === "dark" ? "light" : "dark";
                    if (root.currentTheme !== "")
                        root.executeThemeChange(root.currentTheme);
                    loadThemesProc.running = false;
                    loadThemesProc.running = true;
                }
            }
        }
    }

    function reloadThemes() {
        currentThemeProc.running = false;
        currentThemeProc.running = true;
    }

    function executeThemeChange(themeName) {
        root.currentTheme = themeName;
        // Arguments are passed positionally so a theme name can never be interpreted by the shell
        themeChangeProc.command = ["bash", "-c", "exec bash \"$HOME/.config/color-schemes/set-theme.sh\" \"$1\" \"$2\"", "set-theme", themeName, root.currentMode];
        themeChangeProc.running = true;
    }

    // The active scheme and mode are encoded in where current/quickTheme.qml points:
    // ~/.config/color-schemes/<name>/<mode>/quickTheme.qml
    Process {
        id: currentThemeProc
        command: ["bash", "-c", "readlink -f \"$HOME/.config/color-schemes/current/quickTheme.qml\" 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                var m = this.text.trim().match(/color-schemes\/([^\/]+)\/(dark|light)\/quickTheme\.qml$/);
                if (m) {
                    root.currentTheme = m[1];
                    root.currentMode = m[2];
                }
                loadThemesProc.running = false;
                loadThemesProc.running = true;
            }
        }
    }

    Process {
        id: themeChangeProc
        stderr: StdioCollector {
            onStreamFinished: {
                if (this.text.trim().length > 0)
                    console.warn("Colour scheme: " + this.text.trim());
            }
        }
    }

    ListModel { id: themeModel }

    QtObject {
        id: sortFilterProxyModel
        property string filterText: searchBar.text
        onFilterTextChanged: updateVisualGrid()

        // Diff against the visible model instead of clearing it, so tiles that stay keep their
        // identity and the grid can animate the ones that come and go while typing.
        function updateVisualGrid() {
            var wanted = [];
            for (var i = 0; i < themeModel.count; i++) {
                var item = themeModel.get(i);
                if (Vars.fuzzyMatch(filterText, item.themeName))
                    wanted.push(item);
            }
            var names = {};
            for (var w = 0; w < wanted.length; w++)
                names[wanted[w].themeName] = true;

            for (var r = proxyModel.count - 1; r >= 0; r--) {
                if (!names[proxyModel.get(r).themeName])
                    proxyModel.remove(r);
            }
            for (var t = 0; t < wanted.length; t++) {
                var entry = wanted[t];
                var row = { "themeName": entry.themeName, "themePrimary": entry.themePrimary, "themeSecondary": entry.themeSecondary, "themeTertiary": entry.themeTertiary, "themeSurface": entry.themeSurface, "themeOnSurface": entry.themeOnSurface };
                if (t < proxyModel.count && proxyModel.get(t).themeName === entry.themeName) {
                    proxyModel.set(t, row);
                    continue;
                }
                var found = -1;
                for (var j = t + 1; j < proxyModel.count; j++) {
                    if (proxyModel.get(j).themeName === entry.themeName) { found = j; break; }
                }
                if (found >= 0) {
                    proxyModel.move(found, t, 1);
                    proxyModel.set(t, row);
                } else {
                    proxyModel.insert(t, row);
                }
            }
        }
        property ListModel proxyModel: ListModel {}
    }

    Process {
        id: loadThemesProc
        // One line per scheme: name|primary|secondary|tertiary|surface|on_surface for the active mode
        command: ["bash", "-c", "mode=\"$1\"; get() { grep -m1 \"readonly property color $1:\" \"$2\" 2>/dev/null | cut -d'\"' -f2; }; for d in \"$HOME\"/.config/color-schemes/*/; do name=$(basename \"$d\"); [ \"$name\" = current ] && continue; f=\"$d$mode/quickTheme.qml\"; [ -f \"$f\" ] || f=\"${d}dark/quickTheme.qml\"; [ -f \"$f\" ] || continue; echo \"$name|$(get primary \"$f\")|$(get secondary \"$f\")|$(get tertiary \"$f\")|$(get surface \"$f\")|$(get on_surface \"$f\")\"; done", "load-themes", root.currentMode]
        stdout: StdioCollector {
            onStreamFinished: {
                themeModel.clear();
                var lines = this.text.split("\n");
                var hex = /^#[0-9a-fA-F]{6,8}$/;
                var pick = function (v, fallback) { return (v && hex.test(v)) ? v : fallback; };
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i].trim();
                    if (line.length === 0) continue;
                    var parts = line.split("|");
                    var primary = pick(parts[1], "#cccccc");
                    themeModel.append({
                        "themeName": parts[0],
                        "themePrimary": primary,
                        "themeSecondary": pick(parts[2], primary),
                        "themeTertiary": pick(parts[3], primary),
                        "themeSurface": pick(parts[4], "#1c1b1f"),
                        "themeOnSurface": pick(parts[5], "#e6e1e5")
                    });
                }
                sortFilterProxyModel.updateVisualGrid();
                // open on the scheme in use
                if (searchBar.text === "") {
                    for (var k = 0; k < sortFilterProxyModel.proxyModel.count; k++) {
                        if (sortFilterProxyModel.proxyModel.get(k).themeName === root.currentTheme) {
                            carousel.jump(k);
                            break;
                        }
                    }
                }
            }
        }
    }

    Component.onCompleted: root.reloadThemes()
}
