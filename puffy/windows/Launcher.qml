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

    // plain search shows apps as a standing carousel; a command (/web, /ask, =, ./ files...) the
    // wide list, and the panel morphs between the two
    readonly property bool appsMode: !(searchText.startsWith("/") || searchText.startsWith("=") || searchText.indexOf("./") !== -1)
    // the carousel lies along the pill's edge, its search on the inner side: standing up by a
    // left or right pill (text reading downward on the right, upward on the left), lying down by
    // a top or bottom one (text level)
    readonly property bool horizontal: Vars.pillPosition === "Top" || Vars.pillPosition === "Bottom"
    readonly property bool barFirst: horizontal ? Vars.pillPosition === "Bottom" : Vars.pillPosition !== "Left"
    readonly property real textAngle: horizontal ? 0 : Vars.pillPosition === "Left" ? -90 : 90
    readonly property bool asking: searchText.startsWith("/ask") && Vars.assistant
    readonly property real barSize: 56   // M3E search bar height
    // across the carousel and its bar; along it: as long as its apps (at least room for a
    // turned-over one), up to most of the screen
    readonly property real appsThick: Vars.spacingMedium * 2 + barSize + 12 + carousel.heroSize + 8
    readonly property real appsLong: Math.max(420, Math.min(horizontal ? 900 : 720, (root.parent ? (horizontal ? root.parent.width : root.parent.height) : 1080) - 120, carousel.restLength + Vars.spacingMedium * 2))
    readonly property real appsWidth: horizontal ? appsLong : appsThick
    readonly property real appsHeight: horizontal ? appsThick : appsLong

    // new results: the best match is the hero again
    onSearchTextChanged: carousel.reset()

    function launch(itemData) {
        Quickshell.execDetached({
            command: JSON.parse(itemData.commandStr),
            workingDirectory: itemData.workingDirectory
        });
        root.appLaunched();
        root.expanded = false;
    }

    signal appLaunched()
    onAppLaunched: Sounds.play("tap")
    signal openSettingsRequested()

    LC.LauncherModel {
        id: launcherModel
        filterText: root.searchText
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
        
        property real targetWidth: root.appsMode ? root.appsWidth : 500
        property real targetHeight: root.expanded ? (root.appsMode ? root.appsHeight : Math.max(80, Math.min(450, mainLayout.implicitHeight + (Vars.spacingLarge * 2)))) : (MorphState.anyExpanded ? MorphState.targetHeight : MorphState.pillHeight)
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
            radius: root.barSize / 2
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

            ColumnLayout {
                id: mainLayout
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                spacing: 6
                opacity: root.appsMode ? 0 : 1
                visible: opacity > 0
                enabled: !root.appsMode
                Behavior on opacity { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.getFadeCurve(!root.appsMode) } }

                // the search bar's place in the wide list (the bar itself stands up in apps mode)
                Item {
                    Layout.fillWidth: true
                    Layout.preferredHeight: root.barSize
                }

                LC.AppList {
                    id: appList
                    launcherModel: launcherModel
                    searchText: searchBar.text
                    model: launcherModel.filteredModel
                    searchFocused: searchBar.isActiveFocus
                    outerTopLeftRadius: panel.topLeftRadius
                    outerTopRightRadius: panel.topRightRadius
                    outerBottomLeftRadius: panel.bottomLeftRadius
                    outerBottomRightRadius: panel.bottomRightRadius
                    containerPadding: Vars.spacingMedium
                    
                    onAppLaunched: root.appLaunched()
                    onEscapePressed: root.expanded = false
                    onFocusSearchBar: searchBar.forceActiveFocus()
                    onOpenSettingsRequested: root.openSettingsRequested()
                    
                    onRequestSearchText: (t) => {
                        searchBar.text = t;
                    }
                }
            }

            Primitives.HeroCarousel {
                id: carousel
                horizontal: root.horizontal
                x: !root.horizontal && root.barFirst ? root.barSize + 12 : 0
                y: root.horizontal && root.barFirst ? root.barSize + 12 : 0
                width: root.horizontal ? root.appsLong - Vars.spacingMedium * 2 : heroSize + 8
                height: root.horizontal ? heroSize + 8 : root.appsLong - Vars.spacingMedium * 2
                // a command's results (hundreds of emoji) never build carousel items
                model: root.appsMode ? launcherModel.filteredModel : null
                textAngle: root.textAngle
                opacity: root.appsMode ? 1 : 0
                visible: opacity > 0
                enabled: root.appsMode
                Behavior on opacity { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.getFadeCurve(root.appsMode) } }
                onActivated: (index, itemData) => root.launch(itemData)

                // the app's icon, nothing else
                // (a Loader stretches what it loads, so each side is a plain Item holding its parts)
                front: Component {
                    Item {
                        id: frontSide
                        Image {
                            anchors.centerIn: parent
                            width: Math.round(Math.min(frontSide.width, frontSide.height) * 0.58)
                            height: width
                            source: frontSide.parent && frontSide.parent.itemData && frontSide.parent.itemData.icon ? "image://icon/" + frontSide.parent.itemData.icon : "image://icon/application-x-executable"
                            sourceSize.width: 96
                            sourceSize.height: 96
                            asynchronous: true
                            cache: true
                            mipmap: true
                        }
                    }
                }
                // turned over: the icon, the name and what it is, standing on their side
                back: Component {
                    Item {
                        id: backSide
                        readonly property var itemData: parent ? parent.itemData : null
                        Item {
                            anchors.centerIn: parent
                            readonly property bool turned: Math.abs(rotation) === 90
                            width: turned ? backSide.height : backSide.width
                            height: turned ? backSide.width : backSide.height
                            rotation: backSide.parent ? backSide.parent.textAngle : 0
                            Image {
                                id: backIcon
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                width: 40
                                height: 40
                                source: backSide.itemData && backSide.itemData.icon ? "image://icon/" + backSide.itemData.icon : "image://icon/application-x-executable"
                                sourceSize.width: 96
                                sourceSize.height: 96
                                asynchronous: true
                                cache: true
                                mipmap: true
                            }
                            Column {
                                anchors.left: backIcon.right
                                anchors.leftMargin: 12
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 2
                                QsText {
                                    width: parent.width
                                    text: backSide.itemData ? (backSide.itemData.name || "") : ""
                                    font.pixelSize: 16
                                    setWeight: 600
                                    color: Theme.on_primary_container
                                    elide: Text.ElideRight
                                    maximumLineCount: 1
                                }
                                QsText {
                                    width: parent.width
                                    text: backSide.itemData ? (backSide.itemData.comment || "") : ""
                                    visible: text !== ""
                                    font.pixelSize: 12
                                    color: Theme.on_primary_container
                                    opacity: 0.8
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                // nothing matched: say so, and where else to look
                QsText {
                    anchors.centerIn: parent
                    width: (root.horizontal ? parent.width : parent.height) - 48
                    rotation: root.textAngle
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    visible: root.appsMode && carousel.count === 0 && root.searchText !== ""
                    text: "No app matches \u201c" + root.searchText + "\u201d  ·  /web " + root.searchText + " searches the web"
                    font.pixelSize: 14
                    color: Theme.on_surface_variant
                }
            }

            SearchBar {
                id: searchBar
                expanded: root.expanded
                // wide: across the top. apps: stood up along the inner side, so the bar travels
                // and turns between the two as the panel morphs
                readonly property real stripLength: root.appsLong - Vars.spacingMedium * 2
                readonly property real stripCentre: root.barFirst ? root.barSize / 2 : root.appsThick - Vars.spacingMedium * 2 - root.barSize / 2
                width: root.appsMode ? stripLength : 500 - Vars.spacingMedium * 2
                height: root.barSize
                x: root.appsMode && !root.horizontal ? stripCentre - stripLength / 2 : 0
                y: !root.appsMode ? 0 : root.horizontal ? stripCentre - root.barSize / 2 : stripLength / 2 - root.barSize / 2
                rotation: root.appsMode ? root.textAngle : 0
                Behavior on width { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                Behavior on x { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on y { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on rotation { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                placeholderText: "Search apps, or /ask Puffy..."
                showIcon: true
                containerPadding: Vars.spacingMedium
                // apps, and the AI: a full pill
                readonly property real pill: root.barSize / 2 + Vars.spacingMedium
                readonly property bool round: root.appsMode || root.asking
                outerTopLeftRadius: round ? pill : panel.topLeftRadius
                outerTopRightRadius: round ? pill : panel.topRightRadius
                outerBottomLeftRadius: round ? pill : appList.count > 0 ? (4 + Vars.spacingMedium) : panel.bottomLeftRadius
                outerBottomRightRadius: round ? pill : appList.count > 0 ? (4 + Vars.spacingMedium) : panel.bottomRightRadius
            
                Behavior on outerTopLeftRadius { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on outerTopRightRadius { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on outerBottomLeftRadius { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                Behavior on outerBottomRightRadius { enabled: !root.gameMode; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
                // the same light's dots in the bar, under the words
                underlay: AiGlow { of: aiGlow; anchors.fill: parent; radius: parent.height / 2; opacity: aiGlow.opacity }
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

                onDownPressed: {
                    if (root.appsMode) {
                        carousel.step(1);
                        return;
                    }
                    if (appList.count > 0 && appList.currentIndex === -1) {
                        appList.currentIndex = 0;
                    }
                    appList.forceActiveFocus();
                }
                // Enter launches the highlighted match (the top one while typing); Escape
                // clears what's typed, then closes
                onUpPressed: {
                    if (root.appsMode)
                        carousel.step(-1);
                }
                onReturnPressed: {
                    if (root.appsMode) {
                        carousel.activateCurrent();
                        return;
                    }
                    if (appList.count === 0)
                        return;
                    if (appList.currentIndex < 0)
                        appList.currentIndex = 0;
                    if (appList.currentItem)
                        appList.currentItem.triggerSelection();
                }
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
