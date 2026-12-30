import QtQuick
import Quickshell
import "../.."
import "../../theme"
import "cards.js" as Sums

// The weather now and the next three days, for the town typed in Settings (open-meteo.com: no account). With no
// town it asks for nothing.
DesktopCard {
    id: root
    widget: "Weather"
    key: "Weather"
    width: 256
    height: 256

    readonly property string town: Vars.desktopWeatherPlace.trim()
    readonly property bool fahrenheit: Vars.desktopWeatherUnit === "Fahrenheit"
    property var place: null            // { name, latitude, longitude }
    property var now: null              // open-meteo's answer
    property string wrong: ""
    property bool unknown: false        // it's the town that's wrong, not the connection
    property int missed: 0              // how often in a row it couldn't be reached
    onTownChanged: { place = null; now = null; wrong = ""; unknown = false; missed = 0; soon.restart() }
    onFahrenheitChanged: soon.restart()
    // (typing in Settings saves as it goes: once it rests)
    Timer { id: soon; interval: 1200; running: true; onTriggered: root.look() }
    // (not reached, as at login before the Wi-Fi is up: again soon, then less and less often)
    Timer { interval: root.missed === 0 ? 1800000 : Math.min(300000, 10000 * Math.pow(2, root.missed - 1)); running: root.town !== "" && !root.unknown; repeat: true; onTriggered: root.look() }

    function get(url, then) {
        const asked = town, r = new XMLHttpRequest()
        r.onreadystatechange = () => {
            if (r.readyState !== XMLHttpRequest.DONE || asked !== root.town) return
            let j = null
            try { if (r.status === 200) j = JSON.parse(r.responseText) } catch (e) {}
            if (j) { root.missed = 0; then(j) } else { root.missed++; root.wrong = "Can't reach the weather" }
        }
        r.timeout = 15000
        r.open("GET", url)
        r.send()
    }
    function look() {
        if (town === "") return
        if (!place) {
            get("https://geocoding-api.open-meteo.com/v1/search?count=1&name=" + encodeURIComponent(town), j => {
                if (!j.results || !j.results.length) { unknown = true; wrong = "No town called " + town; return }
                place = j.results[0]
                look()
            })
            return
        }
        get("https://api.open-meteo.com/v1/forecast?timezone=auto&forecast_days=4&current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&latitude=" + place.latitude
            + "&longitude=" + place.longitude + (fahrenheit ? "&temperature_unit=fahrenheit" : ""), j => { wrong = ""; now = j })
    }

    // nothing to show yet: why, and what helps
    Column {
        anchors.centerIn: parent
        width: parent.width - 48
        opacity: root.now ? 0 : 1
        visible: opacity > 0
        ContentFade on opacity {}
        spacing: 12
        SymbolIcon {
            // (it breathes while it is looking)
            SequentialAnimation on scale {
                running: root.visible && !root.now && root.town !== "" && root.wrong === "" && !Vars.reduceMotion
                loops: Animation.Infinite
                alwaysRunToEnd: true
                NumberAnimation { to: 0.88; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
            }
            anchors.horizontalCenter: parent.horizontalCenter; text: root.wrong !== "" ? "cloud_off" : "partly_cloudy_day"; size: 56; filled: true; color: Theme.primary }
        DesktopCard.Line { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; text: root.wrong || (root.town === "" ? "Weather for which town?" : "Looking outside…") }
        DesktopCard.Press { anchors.horizontalCenter: parent.horizontalCenter; visible: root.town === "" || root.wrong !== ""; text: root.town === "" ? "Set the town" : root.unknown ? "Change the town" : "Try again"; main: true
            onUsed: if (root.town === "" || root.unknown) DesktopEdit.settings("Weather"); else { root.wrong = ""; root.look() } }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 16
        opacity: root.now ? 1 : 0
        visible: opacity > 0
        ContentFade on opacity { after: 80 }
        readonly property var sky: root.now ? Sums.sky(root.now.current.weather_code, root.now.current.is_day === 1) : ["cloud", ""]
        id: shown
        DesktopCard.Title { width: parent.width - 56; text: root.place ? root.place.name : "" }
        DesktopCard.Label { y: 22; width: parent.width - 56; text: shown.sky[1] }
        SymbolIcon { anchors.right: parent.right; text: shown.sky[0]; size: 48; filled: true; color: Theme.tertiary }
        DesktopCard.Big { y: 32; text: root.now ? Math.round(root.now.current.temperature_2m) + "°" : "" }
        Column {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            Repeater {
                model: root.now ? [1, 2, 3] : []
                Item {
                    id: row
                    required property int modelData
                    readonly property var days: root.now.daily
                    width: parent.width
                    height: 30
                    DesktopCard.Line { anchors.verticalCenter: parent.verticalCenter; text: Qt.formatDate(new Date(row.days.time[row.modelData] + "T12:00"), "ddd") }
                    SymbolIcon { anchors.centerIn: parent; text: Sums.sky(row.days.weather_code[row.modelData], true)[0]; size: 22; filled: true; color: Theme.tertiary }
                    DesktopCard.Line { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: Math.round(row.days.temperature_2m_max[row.modelData]) + "° " + Math.round(row.days.temperature_2m_min[row.modelData]) + "°" }
                }
            }
        }
    }
}
