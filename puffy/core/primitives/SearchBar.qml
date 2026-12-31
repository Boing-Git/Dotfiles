import QtQuick
import QtQuick.Layouts
import Quickshell
import "../../theme"

// M3E's search bar (m3e-ui skill): 56 px, fully round, surface_container_high, the search symbol
// leading, the hint in on_surface_variant; focus shows only as the cursor (no colour change, no
// border), squarer with the corner settings. Inside a panel's corner it takes that corner, inset (concentric: outer − padding).
Item {
    id: root

    property alias text: searchInput.text
    property alias searchInput: searchInput
    property bool isActiveFocus: searchInput.activeFocus
    property bool expanded: false
    property bool keepFocus: expanded
    property string placeholderText: "Search..."
    property string iconText: "search"
    property bool showIcon: false
    property int defaultHeight: 56
    property color defaultColor: Theme.part(Theme.surface_container_high)
    property color activeColor: defaultColor
    property color defaultTextColor: Theme.on_surface
    property color activeTextColor: Theme.on_surface
    property color defaultPlaceholderColor: Theme.on_surface_variant
    property color activePlaceholderColor: Theme.on_surface_variant
    property int borderWidth: 0
    property color borderColor: Theme.primary
    property int fontWeight: -1
    property real outerTopLeftRadius: Vars.corner(height / 2) + containerPadding
    property real outerTopRightRadius: Vars.corner(height / 2) + containerPadding
    property real outerBottomLeftRadius: Vars.corner(height / 2) + containerPadding
    property real outerBottomRightRadius: Vars.corner(height / 2) + containerPadding
    property real containerPadding: Vars.spacingLarge

    property real topLeftRadius: Math.min(height / 2, Math.max(0, outerTopLeftRadius - containerPadding))
    property real topRightRadius: Math.min(height / 2, Math.max(0, outerTopRightRadius - containerPadding))
    property real bottomLeftRadius: Math.min(height / 2, Math.max(0, outerBottomLeftRadius - containerPadding))
    property real bottomRightRadius: Math.min(height / 2, Math.max(0, outerBottomRightRadius - containerPadding))

    // something drawn on the bar, under its words
    property alias underlay: under.data

    signal downPressed(var event)
    signal returnPressed(var event)
    signal escapePressed(var event)
    signal upPressed(var event)
    // Left (-1) or Right (1) with no letter left that way
    signal pastEnd(int way)
    function _arrow(event, way) {
        event.accepted = searchInput.cursorPosition === (way < 0 ? 0 : searchInput.length) && searchInput.selectedText === "" && !(event.modifiers & Qt.ShiftModifier);
        if (event.accepted) root.pastEnd(way);
    }

    Layout.fillWidth: true
    Layout.preferredHeight: defaultHeight
    Layout.minimumHeight: defaultHeight
    Layout.maximumHeight: defaultHeight

    Squircle {
        antialiasing: true
        anchors.fill: parent
        color: searchInput.activeFocus ? activeColor : defaultColor
        border.color: root.borderColor
        border.width: root.borderWidth

        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius

        Behavior on color { ColorAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: (mouse) => {
                searchInput.forceActiveFocus();
                mouse.accepted = true;
            }
        }
    }

    Item { id: under; anchors.fill: parent }

    function forceActiveFocus() {
        searchInput.forceActiveFocus();
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Vars.spacingMedium
        anchors.rightMargin: Vars.spacingMedium
        spacing: Vars.spacingMedium

        SymbolIcon {
            text: root.iconText
            size: 24
            color: searchInput.activeFocus ? root.activeTextColor : root.defaultTextColor
            visible: root.showIcon
            Behavior on color { ColorAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
        }

        SmoothInput {
            id: searchInput
            Layout.fillWidth: true
            font.family: Vars.fontFamily
            font.pixelSize: 16
            font.weight: root.fontWeight >= 0 ? root.fontWeight : Font.Normal
            color: searchInput.activeFocus ? root.activeTextColor : root.defaultTextColor
            focus: root.keepFocus
            selectByMouse: true
            verticalAlignment: TextInput.AlignVCenter
            clip: true

            property bool _deliberateFocusLoss: false

            onActiveFocusChanged: {
                if (activeFocus) {
                    _deliberateFocusLoss = false;
                    Qt.inputMethod.reset();
                    Qt.inputMethod.update(Qt.ImEnabled | Qt.ImQueryInput);
                }
            }

            QsText {
                text: root.placeholderText
                font.family: Vars.fontFamily
                font.pixelSize: searchInput.font.pixelSize
                setWeight: root.fontWeight >= 0 ? root.fontWeight : Font.Normal
                color: searchInput.activeFocus ? root.activePlaceholderColor : root.defaultPlaceholderColor
                visible: !searchInput.text
                anchors.verticalCenter: parent.verticalCenter
                Behavior on color { ColorAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            }

            Keys.onDownPressed: (event) => {
                searchInput._deliberateFocusLoss = true;
                root.downPressed(event);
            }
            Keys.onUpPressed: (event) => {
                searchInput._deliberateFocusLoss = true;
                root.upPressed(event);
            }
            Keys.onLeftPressed: (event) => root._arrow(event, -1)
            Keys.onRightPressed: (event) => root._arrow(event, 1)
            Keys.onReturnPressed: (event) => {
                searchInput._deliberateFocusLoss = true;
                root.returnPressed(event);
            }

            // (the number pad's Enter)
            Keys.onEnterPressed: (event) => {
                searchInput._deliberateFocusLoss = true;
                root.returnPressed(event);
            }
            Keys.onEscapePressed: (event) => {
                searchInput._deliberateFocusLoss = true;
                root.escapePressed(event);
            }
        }

        // clear: a trailing icon button, as M3E's search bar
        IconButton {
            id: clearIcon
            visible: searchInput.text.length > 0
            Layout.alignment: Qt.AlignVCenter
            Layout.rightMargin: -8
            icon: "close"
            iconSize: 24
            iconColor: Theme.on_surface_variant
            onClicked: { searchInput.text = ""; searchInput.forceActiveFocus() }
        }
    }
}
