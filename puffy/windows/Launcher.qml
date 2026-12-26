import QtQuick
import QtQuick.Effects
import ".."
import "./Launcher" as LC
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../theme"
import "../core/primitives" as Primitives
import "../mascot" as Mascots
Item {
    id: root
    
    // Fixed layout footprint - never animates, no parent relayout
    Layout.preferredWidth: 100
    Layout.preferredHeight: 40
    
    property bool expanded: false
    property var focusWindow: null
    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false
    
    // Expose panel for TopPills Wayland mask tracking
    property alias panel: panel
    property alias panelMask: panelMask
    property alias searchText: searchBar.text

    function setSearchText(t) {
        searchBar.text = t;
    }

    function forceSearchFocus() {
        searchBar.forceActiveFocus();
    }

    // The cards of a carousel: the apps, or a tool's rows (/web, /ask, /run, /emoji, /clipboard,
    // = sums, ./ files; / lists them), all from LauncherModel.
    // the carousel lies along the pill's edge, its search on the inner side: standing up by a
    // left or right pill (text reading downward on the right, upward on the left), lying down by
    // a top or bottom one (text level)
    readonly property bool horizontal: Vars.pillPosition === "Top" || Vars.pillPosition === "Bottom"
    readonly property bool barFirst: horizontal ? Vars.pillPosition === "Bottom" : Vars.pillPosition !== "Left"
    readonly property real textAngle: horizontal ? 0 : Vars.pillPosition === "Left" ? -90 : 90
    readonly property bool asking: searchText.startsWith("/ask") && Vars.assistant
    readonly property real barSize: 56   // M3E search bar height
    // across the carousel and its bar; along it: as long as its cards (at least room for a
    // turned-over one, more for an answer), up to most of the screen
    readonly property real appsThick: Vars.spacingMedium * 2 + barSize + 12 + carousel.heroSize + 8
    readonly property real appsLong: Math.max(asking ? 720 : 420, Math.min(horizontal ? 900 : 720, (root.parent ? (horizontal ? root.parent.width : root.parent.height) : 1080) - 120, carousel.restLength + Vars.spacingMedium * 2))
    readonly property real appsWidth: horizontal ? appsLong : appsThick
    readonly property real appsHeight: horizontal ? appsThick : appsLong

    // what a row does: a command runs and the launcher closes; "INTERNAL:…" is a tool's, and stays here
    function launch(itemData) {
        const cmd = JSON.parse(itemData.commandStr);
        switch (cmd[0]) {
        case "INTERNAL:NOOP":
            return;
        case "INTERNAL:TYPE":   // on to a tool: its /word, ready to be typed after
            searchBar.text = cmd[1];
            searchBar.forceActiveFocus();
            return;
        case "INTERNAL:SETTINGS":
            root.openSettingsRequested();
            root.expanded = false;
            return;
        case "INTERNAL:ASK":
            launcherModel.ask(cmd[1]);
            return;
        case "INTERNAL:ASK_YES":
        case "INTERNAL:ASK_NO":
            launcherModel.askConfirmed(cmd[0] === "INTERNAL:ASK_YES");
            return;
        case "INTERNAL:RUN":
            launcherModel.runAutomation(cmd[1]);
            Qt.callLater(() => carousel.reset());   // (how far it has got is the first card, once the rows have it)
            return;
        case "INTERNAL:CLEAR_CLIPBOARD":
            launcherModel.clearClipboard();
            return;
        }
        Quickshell.execDetached({
            command: cmd,
            workingDirectory: itemData.workingDirectory
        });
        root.appLaunched();
        root.expanded = false;
    }

    // nothing matched: say so, and where else to look
    readonly property string nothing: {
        const words = "\u201c" + searchText.replace(/^\/(emoji|clipboard)\s*|\.\//, "").trim() + "\u201d";
        if (searchText.startsWith("/clipboard"))
            return words === "\u201c\u201d" ? "Nothing copied yet" : "Nothing copied matches " + words;
        if (searchText.startsWith("/emoji"))
            return "No emoji matches " + words;
        if (searchText.startsWith("/"))
            return "No tool is called " + words + "  \u00b7  / shows them all";
        if (searchText.indexOf("./") >= 0)
            return "No file matches " + words;
        return "No app matches " + words + "  \u00b7  /web " + searchText + " searches the web";
    }

    signal appLaunched()
    onAppLaunched: Sounds.play("tap")
    signal openSettingsRequested()

    LC.LauncherModel {
        id: launcherModel
        filterText: root.searchText
        // the best match is the current one again
        onNewResults: carousel.reset(start)
    }


    
    // Clear search when closed, focus when opened
    onExpandedChanged: {
        if (!expanded) {
            MorphState.notifyClosed();
            searchBar.text = "";
            carousel.reset();
        } else {
            MorphState.notifyOpened(panel.targetWidth, panel.targetHeight, panel.targetRad, panel);
            launcherModel.refreshClipboard();
            innerUI.visible = true;
            // the hero turns over after a rest, as any item does
            carousel.reset();
            searchBar.forceActiveFocus();
            innerUI.visible = Qt.binding(() => root.expanded || innerUI.opacity > 0);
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

        width: root.expanded ? panel.targetWidth + 40 : 0
        height: root.expanded ? panel.targetHeight + 40 : 0
    }

    // The visual panel that animates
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
        
        property real targetWidth: root.appsWidth
        property real targetHeight: root.expanded ? root.appsHeight : (MorphState.anyExpanded ? MorphState.targetHeight : MorphState.pillHeight)
        width: root.expanded ? targetWidth : (MorphState.anyExpanded ? MorphState.targetWidth : MorphState.pillWidth)
        height: targetHeight
        
        onTargetHeightChanged: {
            if (root.expanded) MorphState.updateDimensions(targetWidth, targetHeight, targetRad);
        }
        onTargetWidthChanged: {
            if (root.expanded) MorphState.updateDimensions(targetWidth, targetHeight, targetRad);
        }
        
        opacity: isBackgroundActive || innerUI.opacity > 0 ? 1.0 : 0.0
        // visible: opacity > 0 // Removed to preserve Behavior when hidden
        
        color: Vars.tColorActive(isBackgroundActive, Theme.surface, Vars.panelOpacity)
        property real targetRad: root.expanded ? Vars.radiusLarge : (MorphState.anyExpanded ? MorphState.targetRadius : Math.min(width, height) / 2)
        topLeftRadius: Vars.getTopLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        topRightRadius: Vars.getTopRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomLeftRadius: Vars.getBottomLeftRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)
        bottomRightRadius: Vars.getBottomRightRadius(Vars.panelStyle, Vars.pillPosition, false, targetRad)

        Behavior on width { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        Behavior on height { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            hoverEnabled: true
            enabled: panel.opacity > 0
            onWheel: (wheel) => wheel.accepted = true
        }

        // the light that means the AI, round the search bar: a lap as /ask opens, then for as long
        // as it thinks (docs/ai-glow.md). Outside innerUI, which clips
        AiGlow {
            id: aiGlow
            x: innerUI.x + searchBar.x
            y: innerUI.y + searchBar.y
            width: searchBar.width
            height: searchBar.height
            rotation: searchBar.rotation
            radius: searchBar.topLeftRadius
            reach: Vars.spacingMedium
            thinking: ready && (launcherModel.askBusy || launcherModel.askWaking)
            theme: [Theme.primary, Theme.tertiary, Theme.secondary]
            readonly property bool ready: root.expanded && root.asking
            onReadyChanged: if (ready) greet()
            opacity: ready ? 1 : 0
        }

        // EXPANDED UI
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
                width: root.horizontal ? root.appsLong - Vars.spacingMedium * 2 : heroSize + 8
                height: root.horizontal ? heroSize + 8 : root.appsLong - Vars.spacingMedium * 2
                model: launcherModel.filteredModel
                textAngle: root.textAngle
                searchSide: root.horizontal ? (root.barFirst ? "up" : "down") : (root.barFirst ? "left" : "right")
                onActivated: (index, itemData) => root.launch(itemData)
                // a clip is forgotten (Delete, or a right click)
                onDismissed: (index, itemData) => itemData.clipId !== "" ? launcherModel.deleteClipboardItem(itemData.clipId, itemData.fullLine) : searchBar.forceActiveFocus()
                onSearchWanted: typed => {
                    searchBar.forceActiveFocus();
                    searchBar.searchInput.insert(searchBar.searchInput.length, typed);
                }
                onEscaped: root.expanded = false

                // the row's picture, and where that is the same on every row, a little of what it says
                // (a Loader stretches what it loads, so each side is a plain Item holding its parts)
                front: Component {
                    Item {
                        id: frontSide
                        readonly property var row: parent ? parent.itemData : null
                        readonly property bool faced: !!row && !!row.face
                        readonly property color ink: parent && parent.hero ? Theme.onPicked(Theme.on_primary_container) : Theme.on_surface
                        Column {
                            anchors.centerIn: parent
                            width: Math.min(frontSide.width, frontSide.height) - 12
                            rotation: root.textAngle
                            LC.RowIcon {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: !frontSide.faced || frontSide.row.clipId === ""
                                size: Math.round((parent.width + 12) * (frontSide.faced ? 0.36 : 0.58))
                                row: frontSide.row
                                ink: frontSide.ink
                                rotation: -root.textAngle
                            }
                            QsText {
                                width: parent.width
                                visible: frontSide.faced
                                text: frontSide.faced ? frontSide.row.face : ""
                                font.pixelSize: 11
                                color: frontSide.ink
                                horizontalAlignment: Text.AlignHCenter
                                wrapMode: Text.Wrap
                                maximumLineCount: frontSide.faced && frontSide.row.clipId === "" ? 2 : 4
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
                // turned over: the picture, the name and a line about it, standing on their side
                back: Component {
                    Item {
                        id: backSide
                        readonly property var row: parent ? parent.itemData : null
                        Item {
                            anchors.centerIn: parent
                            readonly property bool turned: Math.abs(rotation) === 90
                            width: turned ? backSide.height : backSide.width
                            height: turned ? backSide.width : backSide.height
                            rotation: backSide.parent ? backSide.parent.textAngle : 0
                            LC.RowIcon {
                                id: backIcon
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                size: 40
                                row: backSide.row
                                ink: Theme.onPicked(Theme.on_primary_container)
                            }
                            Column {
                                anchors.left: backIcon.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                // shortcut: 4 lines of an answer (about 350 letters; Puffy is told to keep to a sentence or two), let the card scroll if they get longer
                                QsText {
                                    width: parent.width
                                    text: backSide.row && backSide.row.name || ""
                                    font.pixelSize: text.length > 80 ? 14 : 16
                                    setWeight: 600
                                    color: Theme.onPicked(Theme.on_primary_container)
                                    wrapMode: Text.Wrap
                                    maximumLineCount: about.visible ? 2 : 4
                                    elide: Text.ElideRight
                                }
                                QsText {
                                    id: about
                                    width: parent.width
                                    text: backSide.row && backSide.row.comment || ""
                                    visible: text !== ""
                                    font.pixelSize: 12
                                    color: Theme.onPicked(Theme.on_primary_container)
                                    opacity: 0.8
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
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
                    visible: carousel.count === 0 && root.searchText !== ""
                    text: root.nothing
                    font.pixelSize: 14
                    color: Theme.on_surface_variant
                }
            }

            SearchBar {
                id: searchBar
                expanded: root.expanded
                // along the inner side
                readonly property real stripLength: root.appsLong - Vars.spacingMedium * 2
                readonly property real stripCentre: root.barFirst ? root.barSize / 2 : root.appsThick - Vars.spacingMedium * 2 - root.barSize / 2
                width: stripLength
                height: root.barSize
                x: root.horizontal ? 0 : stripCentre - stripLength / 2
                y: root.horizontal ? stripCentre - root.barSize / 2 : stripLength / 2 - root.barSize / 2
                rotation: root.textAngle
                Behavior on width { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Behavior on y { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                placeholderText: "Search apps, or /ask Puffy..."
                showIcon: true
                containerPadding: Vars.spacingMedium
                outerTopLeftRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                outerTopRightRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                outerBottomLeftRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                outerBottomRightRadius: Vars.corner(root.barSize / 2) + Vars.spacingMedium
                // the same light's dots in the bar, under the words
                underlay: AiGlow { of: aiGlow; anchors.fill: parent; radius: searchBar.topLeftRadius; opacity: aiGlow.opacity }
                // in /ask the AI is Puffy: it watches the letters, bobs while it thinks, is
                // glad at an answer and sad at an error
                Mascots.Mascot {
                    id: puffy
                    width: 36
                    height: 36
                    anchors.right: parent.right
                    // left of the bar's clear button
                    anchors.rightMargin: 52
                    anchors.verticalCenter: parent.verticalCenter
                    rotation: -root.textAngle   // (upright, also on a bar standing on its side)
                    opacity: root.asking && Vars.mascots ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                    kind: "puffy"
                    happyColor: Theme.tertiary_container
                    sadColor: Theme.secondary_container
                    angryColor: Theme.error_container
                    calm: Vars.reduceMotion
                    body: Theme.primary_container
                    ink: Theme.on_primary_container
                    eyeWhite: Theme.primary_fixed
                    pupil: Theme.on_primary_fixed
                    accent: Theme.primary
                    run: launcherModel.askBusy ? 0.7 : 0
                    look: launcherModel.askBusy ? Qt.point(-0.2, -1) : searchBar.text.length > 5 ? Qt.point(-1, 0.1) : Qt.point(0, -0.35)
                    Connections {
                        target: searchBar
                        function onTextChanged() { if (root.asking) puffy.react("type") }
                    }
                    Connections {
                        target: launcherModel
                        function onAnswered(ok) { puffy.react(ok ? "right" : "wrong"); Sounds.play(ok ? "drop" : "wrong") }
                    }
                }

                // the arrows hand the keys to the cards (Left and Right once there's no letter left that
                // way); Enter takes the current one (the best match while typing); Escape clears
                // what's typed, then closes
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
        }
    }
}
