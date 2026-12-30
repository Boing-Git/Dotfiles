import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import "../../"
import "../../theme"
import "../../core/primitives" as Primitives
Item {
    id: root
    width: 256
    height: 432

    // --- Core State ---
    SystemClock { id: clock; precision: SystemClock.Hours }
    property date today: clock.date
    property int currentMonth: today.getMonth()
    property int currentYear: today.getFullYear()

    // Array of month names for the header
    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["S", "M", "T", "W", "T", "F", "S"]

    // --- Date Math Helpers ---
    function getDaysInMonth(month, year) {
        return new Date(year, month + 1, 0).getDate();
    }

    function getFirstDayOfMonth(month, year) {
        return new Date(year, month, 1).getDay();
    }

    readonly property bool isThisMonth: currentMonth === today.getMonth() && currentYear === today.getFullYear()

    // the ISO week of a date: the one its Thursday is in
    function isoWeek(date) {
        const thursday = new Date(date.getFullYear(), date.getMonth(), date.getDate() + 4 - (date.getDay() || 7));
        return Math.floor(Math.round((thursday - new Date(thursday.getFullYear(), 0, 1)) / 864e5) / 7) + 1;
    }

    // the new month comes in from its side
    property real turn: 0
    NumberAnimation { id: turning; target: root; property: "turn"; to: 0; duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customEmphasizedDecelerate }
    function comeFrom(side) { if (!Vars.reduceMotion) { turning.from = side; turning.restart() } }

    function nextMonth() {
        comeFrom(1);
        if (currentMonth === 11) {
            currentMonth = 0;
            currentYear++;
        } else {
            currentMonth++;
        }
    }

    function prevMonth() {
        comeFrom(-1);
        if (currentMonth === 0) {
            currentMonth = 11;
            currentYear--;
        } else {
            currentMonth--;
        }
    }

    M3Shapes { id: m3 }

    // --- Background ---
    Primitives.SquircleMask {
        id: bg
        glass: true
        anchors.fill: parent
        color: Vars.tColor(Theme.panel, Vars.widgetOpacity, true)
        radius: Vars.corner(28)     // M3E extra large, as the corner settings have it
        antialiasing: true

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 8

            // 1. HEADER: the month as wide as the card
            QsText {
                Layout.fillWidth: true
                Layout.preferredHeight: 104
                Layout.leftMargin: -4                // (the big letters' own space: they start where the date does)
                verticalAlignment: Text.AlignVCenter
                text: root.monthNames[root.currentMonth].slice(0, 3).toUpperCase()
                font.pixelSize: 136
                fontSizeMode: Text.HorizontalFit
                font.weight: 1000
                font.variableAxes: ({ "wdth": 70, "ROND": 100 })
                color: Theme.primary
                opacity: 1 - Math.abs(root.turn)
                transform: Translate { x: root.turn * 32 }
            }

            // the date, and the way to the other months
            RowLayout {
                Layout.fillWidth: true
                spacing: 0

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    QsText {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        // ("Wednesday 30" is wider than the room beside the arrows: smaller, so the day is always there)
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 14
                        text: root.isThisMonth ? Qt.formatDate(root.today, "dddd d") : root.monthNames[root.currentMonth]
                        color: Theme.on_surface
                        font.pixelSize: 22      // M3 title large, emphasized
                        setWeight: 700
                    }
                    QsText {
                        text: root.currentYear + (root.isThisMonth ? " · week " + root.isoWeek(root.today) : "")
                        color: Theme.on_surface_variant
                        font.pixelSize: 14
                        setWeight: 500
                    }
                }
                Primitives.IconButton { icon: "chevron_left"; size: 32; onClicked: root.prevMonth() }
                Primitives.IconButton { icon: "chevron_right"; size: 32; onClicked: root.nextMonth() }
            }

            // 2. DAY OF WEEK LABELS (S, M, T, W, T, F, S)
            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: root.dayNames
                    QsText {
                        required property int index
                        required property string modelData   // (without this it is the window's screen)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1             // equal columns, whatever the letter
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Theme.on_surface_variant
                        font.pixelSize: 12
                        setWeight: 600
                    }
                }
            }

            // 3. THE CALENDAR GRID
            GridLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                columns: 7
                rowSpacing: 4
                columnSpacing: 4
                opacity: 1 - Math.abs(root.turn)
                transform: Translate { x: root.turn * 32 }

                // as many weeks as the month touches, so they fill the card
                Repeater {
                    model: Math.ceil((root.getFirstDayOfMonth(root.currentMonth, root.currentYear) + root.getDaysInMonth(root.currentMonth, root.currentYear)) / 7) * 7

                    Item {
                        id: cell
                        required property int index
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                                                // --- Cell Logic ---
                        property int firstDay: root.getFirstDayOfMonth(root.currentMonth, root.currentYear)
                        property int daysInMonth: root.getDaysInMonth(root.currentMonth, root.currentYear)

                        property int dayNumber: index - firstDay + 1
                        property bool isCurrentMonth: dayNumber > 0 && dayNumber <= daysInMonth

                        property bool isToday: isCurrentMonth && dayNumber === root.today.getDate() && root.currentMonth === root.today.getMonth() && root.currentYear === root.today.getFullYear()

                        // (opacity, not visible: a hidden cell gives up its place, and every month began on a Sunday)
                        opacity: isCurrentMonth ? 1 : 0

                        // today wears the desktop clock's shape, bigger than its cell
                        Image {
                            anchors.centerIn: parent
                            visible: cell.isToday
                            width: 40
                            height: 40
                            sourceSize: Qt.size(80, 80)
                            source: cell.isToday ? "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='" + m3.getPath(Vars.clockShape) + "' fill='rgb(" + [Theme.primary.r, Theme.primary.g, Theme.primary.b].map(v => Math.round(v * 255)) + ")'/></svg>" : ""
                        }
                        QsText {
                            anchors.centerIn: parent
                            text: cell.dayNumber
                            color: cell.isToday ? Theme.on_primary : cell.index % 7 % 6 ? Theme.on_surface : Theme.on_surface_variant   // (weekends quieter)
                            font.pixelSize: cell.isToday ? 16 : 14
                            setWeight: cell.isToday ? 800 : 600
                        }
                    }
                }
            }
        }
    }
}
