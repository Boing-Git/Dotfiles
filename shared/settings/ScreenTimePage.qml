import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Screen time (Puffy's Extras list, in the app's look): how long each app had you, from the
// tracker every shell shares (scripts/parts/screentime.py json). Today, the last 7 or 30 days:
// a bar per day, the daily average, the change from the period before, and the apps over it,
// busiest first, each with its share.
Page {
    id: page
    // the Settings app's folder or Screen Time's own (shared/screentime): the Dotfiles above it
    readonly property string dotfiles: Quickshell.shellDir.replace(/\/shared\/[^\/]+\/?$/, "")
    property var usage: ({ on: true, days: [] })
    property bool read: false
    Process {
        id: reader
        running: true
        // twice the longest period: the one before it, to compare
        command: [page.dotfiles + "/scripts/dotfiles", "screentime", "json", "60"]
        stdout: StdioCollector { onStreamFinished: { try { page.usage = JSON.parse(text); page.read = true } catch (e) {} } }
    }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: reader.running = true }

    property string range: "1"
    readonly property int n: Number(range)
    readonly property var allDays: usage.days || []
    function totalOf(apps) { return Object.values(apps).reduce((a, b) => a + b, 0) }
    // the period's days, today first, and the same number before them
    readonly property var span: allDays.slice(0, n)
    readonly property var before: allDays.slice(n, 2 * n)
    readonly property var today: {
        const sum = {}
        for (const d of span) for (const k in d.apps) sum[k] = (sum[k] || 0) + d.apps[k]
        return sum
    }
    readonly property var apps: Object.keys(today).sort((a, b) => today[b] - today[a])
    readonly property real total: totalOf(today)
    // days since counting began (an average doesn't count the days before it as zeros)
    readonly property int tracked: {
        let k = span.length
        while (k > 1 && totalOf(span[k - 1].apps) === 0) k--
        return Math.max(1, k)
    }
    readonly property real totalBefore: before.reduce((a, d) => a + totalOf(d.apps), 0)
    readonly property var bars: span.map(d => ({ date: d.date, total: totalOf(d.apps) })).reverse()
    readonly property real barMax: Math.max(60, ...bars.map(b => b.total))
    function pretty(s) {
        const m = Math.floor(s / 60)
        return m >= 60 ? Math.floor(m / 60) + " h " + (m % 60) + " min" : m >= 1 ? m + " min" : s > 0 ? "< 1 min" : "0 min"
    }
    function short(s) {
        const m = Math.round(s / 60)
        return m >= 60 ? (m / 60).toFixed(m >= 600 ? 0 : 1) + " h" : m + " min"
    }
    readonly property string compare: {
        if (totalBefore < 60 || before.length < n) return ""
        const pc = Math.round((total - totalBefore) / totalBefore * 100)
        const what = n === 1 ? "yesterday" : "the " + n + " days before"
        return pc === 0 ? "the same as " + what : Math.abs(pc) + "% " + (pc > 0 ? "more" : "less") + " than " + what
    }
    note: !read ? "Counting…" : usage.on === false ? "Screen time is off (All shells → Settings), so nothing is counted."
        : (n === 1 ? "Today: " + pretty(total) : "Last " + n + " days: " + pretty(total) + "  ·  about " + pretty(total / tracked) + " a day")
          + (compare ? "  ·  " + compare : "")

    header: [
        ButtonGroup {
            Layout.bottomMargin: 12
            model: [{ id: "1", label: "Today", icon: "today" }, { id: "7", label: "7 days", icon: "date_range" },
                { id: "30", label: "30 days", icon: "calendar_month" }]
            current: page.range
            onPicked: id => page.range = id
        }
    ]

    // a bar per day, oldest on the left; today's in primary, the rest in its container tone
    Item {
        id: chart
        visible: page.n > 1
        Layout.fillWidth: true
        Layout.topMargin: 8
        implicitHeight: 180
        readonly property real gap: page.n > 7 ? 4 : 12
        readonly property real barW: (width - gap * (page.n - 1)) / Math.max(1, page.n)
        Accessible.role: Accessible.Chart
        Accessible.name: "Time per day: " + page.bars.map(b => b.date + " " + page.pretty(b.total)).join(", ")
        Repeater {
            model: page.bars
            Item {
                id: day
                required property var modelData
                required property int index
                readonly property bool isToday: index === page.bars.length - 1
                readonly property date when: new Date(modelData.date + "T12:00")
                x: index * (chart.barW + chart.gap)
                width: chart.barW
                height: chart.height
                // its time over the bar (only when there's room: the week)
                Txt {
                    visible: page.n <= 7 && day.modelData.total >= 60
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: bar.top
                    anchors.bottomMargin: 4
                    role: "labelSmall"
                    text: page.short(day.modelData.total)
                    color: Colors.on_surface_variant
                }
                Rectangle {
                    id: bar
                    visible: day.index >= page.bars.length - page.tracked   // (no stub for the days before counting began)
                    anchors.bottom: label.top
                    anchors.bottomMargin: 8
                    width: parent.width
                    height: Math.max(4, (chart.height - 52) * Math.min(1, day.modelData.total / page.barMax))   // (a new period brings its highest day a moment after its bars)
                    radius: Math.min(8, width / 2)
                    color: day.isToday ? Colors.primary : Colors.secondary_container
                    Behavior on height { NumberAnimation { duration: 350; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.2, 0, 0, 1, 1, 1] } }
                }
                // the weekday for a week; for a month, every Monday's date
                Txt {
                    id: label
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    role: "labelSmall"
                    text: page.n <= 7 ? Qt.formatDate(day.when, "ddd") : day.when.getDay() === 1 ? String(day.when.getDate()) : " "
                    color: day.isToday ? Colors.primary : Colors.on_surface_variant
                }
            }
        }
    }

    Heading { text: page.n === 1 ? "Apps today" : "Apps, last " + page.n + " days" }
    Txt {
        visible: page.read && page.apps.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "Nothing counted yet"
        color: Colors.on_surface_variant
    }
    Repeater {
        model: page.apps
        ListRow {
            id: app
            required property string modelData
            // looked up again once the desktop entries are read (opened as its own app, the page
            // comes up before they are)
            readonly property var entry: DesktopEntries.applications.values.length >= 0 ? DesktopEntries.heuristicLookup(modelData) : null
            readonly property real share: page.total > 0 ? page.today[modelData] / page.total : 0
            appIcon: entry && entry.icon ? entry.icon : modelData
            label: entry ? entry.name : (page.usage.names || {})[modelData] || modelData
            help: page.pretty(page.today[modelData]) + (page.n > 1 ? "  (about " + page.pretty(page.today[modelData] / page.tracked) + " a day)" : "") + "   ·   " + Math.round(share * 100) + "%"
            // its share of the day: M3's linear progress (4 px track, the active part primary)
            under: Rectangle {
                Layout.fillWidth: true
                implicitHeight: 4
                radius: 2
                color: Colors.secondary_container
                Rectangle { width: Math.max(4, parent.width * app.share); height: parent.height; radius: 2; color: Colors.primary }
            }
        }
    }
}
