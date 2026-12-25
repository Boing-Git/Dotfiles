import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../"
import "../../theme"
import "../../core/primitives" as Primitives
Item {
    id: root
    width: 320
    height: 320

    // --- Core State ---
    property date today: new Date()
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

    function nextMonth() {
        if (currentMonth === 11) {
            currentMonth = 0;
            currentYear++;
        } else {
            currentMonth++;
        }
    }

    function prevMonth() {
        if (currentMonth === 0) {
            currentMonth = 11;
            currentYear--;
        } else {
            currentMonth--;
        }
    }

    // --- Background ---
    Primitives.SquircleMask {
        id: bg
        glass: true
        anchors.fill: parent
        color: Vars.tColor(Theme.surface_container_high, Vars.panelOpacity)
        radius: 28                  // M3E extra large
        antialiasing: true
        
        opacity: Vars.isTranslucent() && !Vars.glass ? 0.85 : 1.0
        

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 16
            spacing: 12

            // 1. HEADER: Month, Year, and Navigation
            RowLayout {
                Layout.fillWidth: true

                // Previous Month Button
                Primitives.IconButton { icon: "chevron_left"; size: 32; onClicked: root.prevMonth() }

                // Month/Year Label
                QsText {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: root.monthNames[root.currentMonth] + " " + root.currentYear
                    color: Theme.on_surface
                    font.pixelSize: 16
                    font.bold: true
                }

                // Next Month Button
                Primitives.IconButton { icon: "chevron_right"; size: 32; onClicked: root.nextMonth() }
            }

            // 2. DAY OF WEEK LABELS (S, M, T, W, T, F, S)
            RowLayout {
                Layout.fillWidth: true
                Repeater {
                    model: root.dayNames
                    QsText {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Theme.on_surface_variant
                        font.pixelSize: 14
                        font.bold: true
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

                // A standard calendar grid is 6 weeks (42 days) to fit any month combination
                Repeater {
                    model: 42

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredHeight: width // Keeps the cells perfectly square
                        radius: width / 2 // Makes them circular
                        antialiasing: true

                        // --- Cell Logic ---
                        property int firstDay: root.getFirstDayOfMonth(root.currentMonth, root.currentYear)
                        property int daysInMonth: root.getDaysInMonth(root.currentMonth, root.currentYear)

                        property int dayNumber: index - firstDay + 1
                        property bool isCurrentMonth: dayNumber > 0 && dayNumber <= daysInMonth

                        property bool isToday: isCurrentMonth && dayNumber === root.today.getDate() && root.currentMonth === root.today.getMonth() && root.currentYear === root.today.getFullYear()

                        // --- Cell Styling ---
                        visible: isCurrentMonth // Hide cells outside the month (or keep visible and lower opacity)
                        color: isToday ? Theme.primary : "transparent"   // a read-out: no hover, nothing to press

                        QsText {
                            anchors.centerIn: parent
                            text: parent.dayNumber
                            color: parent.isToday ? Theme.on_primary : Theme.on_surface
                            font.pixelSize: 14
                            font.bold: parent.isToday
                        }

                    }
                }
            }
        }
    }
}
