import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import "../.."
import "../../theme"
import "../../core/primitives" as Primitives
import "../../core/keynav.js" as KeyNav
import Quickshell.Io

GridView {
    id: gridView
    Layout.preferredWidth: 1052
    Layout.minimumWidth: 1052
    Layout.fillHeight: true
    clip: true
    cellWidth: Math.floor(1052 / 3)
    cellHeight: cellWidth * 0.5625 + (Vars.spacingSmall !== undefined ? Vars.spacingSmall : 8)
    maximumFlickVelocity: Vars.maximumFlickVelocity


    focus: true
    highlightFollowsCurrentItem: false
    highlight: Item {}

    property var rootRef: null
    property var pathInputRef: null
    signal wallpaperSelected(string path)
    signal requestFocusSearch

    // Thumbnails are decoded at tile size and kept (cache), and two screens of rows either side
    // stay built (cacheBuffer), so scrolling back is instant and nothing blanks out; each tile
    // fades in on its own as it decodes. (Revealing nine tiles at a time once all nine had
    // decoded, with a hard stop at the first unfinished nine, blanked the grid on every scroll)
    cacheBuffer: Math.round(cellHeight * 6)

    function scrollToCurrentIndex() {
        KeyNav.scrollToCurrent(gridView, scrollAnim);
    }

    NumberAnimation {
        id: scrollAnim
        target: gridView
        property: "contentY"
        duration: Vars.animationDuration
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Vars.customExpressiveSpatialSlow
    }

    Keys.onEscapePressed: if (rootRef)
        rootRef.expanded = false
    Keys.onUpPressed: event => {
        if (currentIndex < 3) {
            requestFocusSearch();
        } else {
            moveCurrentIndexUp();
            scrollToCurrentIndex();
        }
        event.accepted = true;
    }
    Keys.onDownPressed: event => {
        moveCurrentIndexDown();
        scrollToCurrentIndex();
        event.accepted = true;
    }
    Keys.onLeftPressed: event => {
        moveCurrentIndexLeft();
        scrollToCurrentIndex();
        event.accepted = true;
    }
    Keys.onRightPressed: event => {
        moveCurrentIndexRight();
        scrollToCurrentIndex();
        event.accepted = true;
    }
    // Enter / Space: the wallpaper, then the panel closes (as a click does)
    Keys.onReturnPressed: event => {
        if (currentItem) {
            currentItem.triggerSelection();
            if (rootRef)
                rootRef.expanded = false;
        }
        event.accepted = true;
    }
    Keys.onSpacePressed: event => {
        if (currentItem) {
            currentItem.triggerSelection();
            if (rootRef)
                rootRef.expanded = false;
        }
        event.accepted = true;
    }

    // no add, move or populate transitions: one cut short (the list refilled, a scroll) left its tile
    // invisible or in another's place. Each picture fades in by itself instead

    // vim's keys do what the arrows do
    Keys.onPressed: (event) => {
        const way = VimKeys.way(event);
        if (way === "")
            return;
        event.accepted = true;
        if (way === "up" && currentIndex < 3) {
            requestFocusSearch();
            return;
        }
        if (way === "left") moveCurrentIndexLeft();
        else if (way === "right") moveCurrentIndexRight();
        else if (way === "up") moveCurrentIndexUp();
        else moveCurrentIndexDown();
        scrollToCurrentIndex();
    }

    delegate: Item {
        id: delegateItem
        width: gridView.cellWidth
        height: gridView.cellHeight

        function triggerSelection() {
            gridView.wallpaperSelected(filePath);
        }

        property bool isCurrentFocus: delegateItem.GridView.isCurrentItem && gridView.activeFocus

        // the tile, its picture cut to its corners
        Primitives.Squircle {
            id: tile
            anchors.fill: parent
            anchors.margins: isCurrentFocus ? 0 : Vars.spacingSmall
            radius: Vars.radiusMedium
            color: isCurrentFocus ? Theme.picked(Theme.primary_container) : (tileMouseArea.containsMouse ? Theme.part(Theme.surface_container_highest) : Theme.part(Theme.surface_container_low))
            Behavior on anchors.margins { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }

            Item {
                anchors.fill: parent
                anchors.margins: isCurrentFocus ? 4 : 0
                layer.enabled: true
                layer.effect: Primitives.SquircleCut { radius: Math.max(0, tile.radius - (isCurrentFocus ? 4 : 0)) }
                Behavior on anchors.margins {
                    NumberAnimation {
                        duration: Vars.animationDuration
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Vars.customExpressiveSpatialSlow
                    }
                }

                Loader {
                    id: mediaLoader
                    anchors.fill: parent
                    asynchronous: true
                    sourceComponent: filePath.toLowerCase().endsWith(".gif") ? animatedPreview : staticPreview
                }

                Component {
                    id: staticPreview
                    Image {
                        anchors.fill: parent
                        source: "file://" + Shared.picture(filePath)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        // decoded once at about the tile's size, then kept
                        cache: true
                        sourceSize.width: 420
                        sourceSize.height: 236
                        opacity: status === Image.Ready ? 1.0 : 0.0
                        Behavior on opacity {
                            NumberAnimation {
                                duration: Vars.animationDuration
                            }
                        }
                    }
                }

                Component {
                    id: animatedPreview
                    AnimatedImage {
                        anchors.fill: parent
                        source: "file://" + Shared.picture(filePath)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                        playing: tileMouseArea.containsMouse || delegateItem.isCurrentFocus
                        paused: !tileMouseArea.containsMouse && !delegateItem.isCurrentFocus
                    }
                }

                Primitives.Squircle {
                    anchors.top: parent.top
                    anchors.right: parent.right
                    anchors.margins: 6
                    width: 32
                    height: 18
                    radius: Math.floor(Vars.radiusSmall / 2)
                    antialiasing: true
                    color: Theme.primary
                    visible: filePath.toLowerCase().endsWith(".gif")
                    QsText {
                        anchors.centerIn: parent
                        text: "GIF"
                        font.family: Vars.fontFamily
                        font.bold: true
                        font.pixelSize: 11
                        color: Theme.on_primary
                    }
                }
            }

            Primitives.Squircle {
                anchors.fill: parent
                radius: tile.radius
                antialiasing: true
                color: "transparent"
                border.color: isCurrentFocus ? Theme.primary : (rootRef && rootRef.currentWallpaper === filePath ? Theme.primary : Theme.outline_variant)
                border.width: isCurrentFocus || (rootRef && rootRef.currentWallpaper === filePath) ? 2 : 1

                Behavior on border.color { ColorAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                Behavior on border.width { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
            }

            MouseArea {
                id: tileMouseArea
                anchors.fill: parent
                hoverEnabled: true
                preventStealing: false
                cursorShape: Qt.PointingHandCursor
                onEntered: {
                    if (!gridView.moving && !gridView.dragging) {
                        gridView.currentIndex = index;
                    }
                }
                onClicked: {
                    gridView.currentIndex = index;
                    delegateItem.triggerSelection();
                    if (rootRef)
                        rootRef.expanded = false;
                }
            }
        }
    }
}
