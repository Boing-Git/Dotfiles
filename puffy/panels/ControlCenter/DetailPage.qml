import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../.."
import "../../core/primitives" as Primitives

// A control-centre detail page (Wi-Fi, Bluetooth, Display, Disk), one frame for all four: a
// header (back, title, what's going on, the page's on/off) and a scrolling list, or a line
// saying why the list is empty. It grows out of the tile it was opened from and shrinks back
// into it (`home`, in its parent's coordinates); the header sits by the pill's edge, as the
// dashboard's buttons do.
GridLayout {
    id: page
    columns: 1
    rowSpacing: Vars.spacingMedium
    anchors.margins: Vars.spacingLarge

    property bool isActive: false
    property string title: ""
    property string subtitle: ""
    property bool hasToggle: false
    property bool toggleOn: false
    property bool busy: false                   // looking for networks or devices
    property string emptyText: ""               // shown instead of the list while not empty
    property real maxListHeight: 450
    property point home: Qt.point(width / 2, 0)
    default property alias content: list.data
    signal backRequested()
    signal toggled()

    readonly property bool fromBottom: Vars.pillPosition === "Bottom"

    // arriving or leaving: the ease-out curve (ux-expert law 8), from and back to its tile (law 9)
    opacity: isActive ? 1 : 0
    visible: opacity > 0
    enabled: isActive
    Behavior on opacity { NumberAnimation { duration: Vars.animationDuration * 0.6; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
    transform: Scale {
        origin.x: page.home.x - page.x
        origin.y: page.home.y - page.y
        xScale: page.isActive ? 1 : 0.5
        yScale: xScale
        Behavior on xScale { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customEmphasizedDecelerate } }
    }

    Primitives.PageHeader {
        Layout.row: page.fromBottom ? 1 : 0
        title: page.title
        subtitle: page.subtitle
        busy: page.busy && page.isActive
        hasToggle: page.hasToggle
        toggleOn: page.toggleOn
        onBack: page.backRequested()
        onToggled: page.toggled()
    }

    Item {
        Layout.row: page.fromBottom ? 0 : 1
        Layout.fillWidth: true
        Layout.preferredHeight: page.emptyText !== "" ? 96 : Math.min(list.implicitHeight, page.maxListHeight)
        Behavior on Layout.preferredHeight { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }

        QsText {
            anchors.centerIn: parent
            width: parent.width - 32
            visible: page.emptyText !== ""
            text: page.emptyText
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            font.family: Vars.fontFamily
            font.pixelSize: 14
            color: Theme.on_surface_variant
        }
        Flickable {
            id: flick
            anchors.fill: parent
            visible: page.emptyText === ""
            contentHeight: list.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ColumnLayout {
                id: list
                width: flick.width
                spacing: 2
            }
        }
    }
}
