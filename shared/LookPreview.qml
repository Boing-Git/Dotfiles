import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import "m3shapes.js" as M3

// A preset (one of Looks.presets) as the desktop it makes, small: its wallpaper, and its widgets where they
// stand, each in a few strokes of the preset's own colours, shapes and surface. Only what the preset holds:
// one from before the widgets were kept is its wallpaper alone. As wide as it's told, in the screen's shape.
ClippingRectangle {
    id: root
    property var look: ({})
    readonly property var vars: look.variables || {}
    readonly property var spots: look.layout || {}
    readonly property string style: (look.shared || {}).widgetStyle || vars.widgetStyle || "solid"

    // the screen it was made on (a place is "Clock@DP-1")
    readonly property string at: (Object.keys(spots)[0] || "").split("@")[1] || ""
    readonly property var screen: Quickshell.screens.find(s => s.name === at) || Quickshell.screens[0] || { width: 1920, height: 1080 }
    implicitHeight: width * screen.height / screen.width
    readonly property real shrunk: Math.max(0.01, width / screen.width)

    // ── its colours ── (scripts/parts/presets.py: primary, secondary, tertiary and what a widget stands on)
    readonly property var kept: look.colors && look.colors.length === 4 ? look.colors : ["#d0bcff", "#ccc2dc", "#efb8c8", "#211f26"]
    readonly property color primary: kept[0]
    readonly property color secondary: kept[1]
    readonly property color tertiary: kept[2]
    readonly property color base: kept[3]
    readonly property bool dark: base.hslLightness < 0.5
    readonly property color ink: Qt.tint(base, dark ? "#dcffffff" : "#dc000000")
    readonly property color quiet: Qt.tint(base, dark ? "#38ffffff" : "#30000000")
    readonly property color plate: Qt.alpha(base, style === "solid" ? 1 : style === "liquid" ? 0.3 : vars.widgetOpacity || 0.65)
    readonly property real corner: 28 * (vars.radiusAmount === undefined ? 0.5 : vars.radiusAmount) * 2

    color: base
    Image {
        anchors.fill: parent
        source: Looks.source(String(root.look.wallpaper || "").replace(/^file:\/\//, ""))
        sourceSize: Qt.size(864, 486)
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        mipmap: true
    }

    // ── the widgets ── [what draws it, its switch, its width and height where the preset doesn't say], as they lie
    readonly property var parts: ({
        "Clock": [clock, "desktopClockEnabled", 300, 300], "Calendar": [calendar, "desktopCalenderEnabled", 256, 432],
        "Media player": [player, "desktopMediaPlayerEnabled", 548, 554], "System vitals": [vitals, "desktopSystemVitalsEnabled", 712, 172],
        "Weather": [weather, "desktopWeatherEnabled", 256, 256], "To-do list": [todo, "desktopTodoEnabled", 256, 284],
        "Water": [water, "desktopWaterEnabled", 360, 184], "Batteries": [batteries, "desktopBatteryEnabled", 256, 160],
        "Music visualizer": [music, "desktopAudioVisualizerEnabled", 325, 325]
    })
    Item {
        width: root.screen.width
        height: root.screen.height
        scale: root.shrunk
        transformOrigin: Item.TopLeft
        Repeater {
            model: Object.keys(root.parts).filter(n => root.vars[root.parts[n][1]] && root.spots[n + "@" + root.at])
            Loader {
                required property string modelData
                readonly property var part: root.parts[modelData]
                readonly property var spot: root.spots[modelData + "@" + root.at]
                width: spot.w || part[2]
                height: spot.h || part[3]
                scale: spot.size || 1
                transformOrigin: Item.TopLeft
                // (as far as the screen goes, as WidgetFrame.qml has it)
                x: Math.max(0, Math.min(spot.x, root.screen.width - width * scale))
                y: Math.max(0, Math.min(spot.y, root.screen.height - height * scale))
                sourceComponent: part[0]
            }
        }
    }

    // ── their strokes ── in the widgets' own px
    component Plate: Rectangle {
        radius: root.corner
        color: root.plate
        border.width: root.style === "liquid" ? 3 : 0
        border.color: "#80ffffff"
    }
    component Line: Rectangle { height: 14; radius: height / 2; color: root.ink }
    component Big: SmoothText { font.weight: 1000; font.variableAxes: ({ "wdth": 60, "ROND": 100 }); color: root.primary }
    // (as big as it's seen: an icon is a picture of twice its size, too fine to shrink this far)
    component Glyph: Item {
        id: glyph
        property string icon
        property real size
        property color color
        width: size
        height: size
        SymbolIcon { anchors.centerIn: parent; text: glyph.icon; size: glyph.size * root.shrunk; scale: 1 / root.shrunk; filled: true; color: glyph.color }
    }
    component Cookie: Shape {
        id: cookie
        property string shape
        property color color
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillColor: cookie.color
            scale: Qt.size(cookie.width / 100, cookie.height / 100)
            PathSvg { path: M3.paths[cookie.shape] || M3.paths["9SidedCookie"] }
        }
    }
    component Hand: Rectangle {
        property real reach
        x: (parent.width - width) / 2
        y: parent.height / 2 + width / 2 - height
        height: reach + width / 2
        radius: width / 2
        antialiasing: true
    }

    Component {
        id: clock
        Cookie {
            shape: root.vars.clockShape || ""
            color: root.plate
            // ten past ten
            Repeater {
                model: [[305, 32, 76, root.primary], [62, 20, 104, root.secondary]]
                Item {
                    required property var modelData
                    anchors.fill: parent
                    rotation: modelData[0]
                    Hand { width: parent.modelData[1]; reach: parent.modelData[2]; color: parent.modelData[3] }
                }
            }
            Rectangle { x: 176; y: 232; width: 26; height: 26; radius: 13; color: root.tertiary }
        }
    }
    Component {
        id: calendar
        Plate {
            Big { x: 16; y: -8; text: new Date().toLocaleDateString(Qt.locale("en_US"), "MMM").toUpperCase(); font.pixelSize: 130 }
            Line { x: 18; y: 140; width: 128 }
            Line { x: 18; y: 164; width: 84; height: 10; color: root.quiet }
            Grid {
                x: 16; y: 206
                columns: 7
                Repeater {
                    model: 42
                    Item {
                        required property int index
                        readonly property bool today: index === 16
                        width: 32; height: 34
                        Rectangle { anchors.centerIn: parent; width: parent.today ? 30 : 12; height: width; radius: width / 2; color: parent.today ? root.primary : root.ink; opacity: parent.today ? 1 : 0.6 }
                    }
                }
            }
        }
    }
    Component {
        id: player
        Item {
            Plate {
                id: card
                anchors { fill: parent; margins: 24 }
                readonly property bool tall: height > 300
                Cookie {
                    id: art
                    width: card.tall ? Math.min(card.width, card.height) * 0.52 : card.height - 32
                    height: width
                    x: card.tall ? (card.width - width) / 2 : 16
                    y: card.tall ? (card.height - 120 - height) / 2 : 16
                    shape: root.vars.mediaPlayerShape || ""
                    color: root.quiet
                    Glyph { anchors.centerIn: parent; icon: "music_note"; size: art.width * 0.36; color: root.ink }
                }
                Item {
                    x: card.tall ? 24 : art.width + 40
                    width: card.width - x - 24
                    height: card.height
                    Line { y: parent.height - 116; width: parent.width * 0.5; height: 22 }
                    Line { y: parent.height - 82; width: parent.width * 0.36; color: root.quiet }
                    Line { y: parent.height - 42; width: parent.width; height: 12; color: root.quiet }
                    Line { y: parent.height - 42; width: parent.width * 0.4; height: 12; color: root.primary }
                    Rectangle { x: parent.width - width; y: parent.height - 120; width: 56; height: 56; radius: 18; color: root.primary
                        Glyph { anchors.centerIn: parent; icon: "play_arrow"; size: 36; color: root.base } }
                }
            }
        }
    }
    Component {
        id: vitals
        Row {
            spacing: 8
            Repeater {
                model: [["Sunny", root.primary, 24], ["9SidedCookie", root.secondary, 41], ["4SidedCookie", root.tertiary, 8], ["12SidedCookie", root.primary, 79]].slice(0, Math.max(1, Math.round((parent.width + 8) / 180)))
                Plate {
                    id: gauge
                    required property var modelData
                    width: 172; height: 172
                    Cookie { x: 12; y: 12; width: 48; height: 48; shape: gauge.modelData[0]; color: gauge.modelData[1] }
                    Line { x: 104; y: 30; width: 50 }
                    Big { x: 16; y: 52; text: gauge.modelData[2]; font.pixelSize: 78; color: gauge.modelData[1] }
                    Line { x: 16; y: 146; width: 140; height: 10; color: root.quiet }
                    Line { x: 16; y: 146; width: Math.max(10, 1.4 * gauge.modelData[2]); height: 10; color: gauge.modelData[1] }
                }
            }
        }
    }
    Component {
        id: weather
        Plate {
            Line { x: 16; y: 22; width: 112; height: 18 }
            Glyph { x: 176; y: 12; icon: "partly_cloudy_day"; size: 68; color: root.tertiary }
            Big { x: 16; y: 38; text: "21°"; font.pixelSize: 88 }
            Repeater {
                model: 3
                Item {
                    required property int index
                    y: 156 + 30 * index
                    Line { x: 16; width: 48 }
                    Line { x: 112; width: 28; color: root.tertiary }
                    Line { x: 180; width: 60 }
                }
            }
        }
    }
    Component {
        id: todo
        Plate {
            Line { x: 20; y: 26; width: 84; height: 18 }
            Rectangle { x: 200; y: 16; width: 40; height: 40; radius: 16; color: root.primary; Glyph { anchors.centerIn: parent; icon: "add"; size: 28; color: root.base } }
            Repeater {
                model: [116, 160, 92, 140]
                Item {
                    required property int index
                    required property int modelData
                    readonly property bool done: index % 2 === 0
                    y: 80 + 46 * index
                    Rectangle { x: 20; width: 26; height: 26; radius: 13; color: parent.done ? root.primary : "transparent"; border.width: parent.done ? 0 : 3; border.color: root.ink }
                    Line { x: 62; y: 6; width: parent.modelData; opacity: parent.done ? 0.5 : 1 }
                }
            }
        }
    }
    Component {
        id: water
        Plate {
            Rectangle { x: 16; y: 16; width: 72; height: 152; radius: 24; color: root.quiet
                Rectangle { y: 58; width: 72; height: 94; radius: 24; color: root.primary } }
            Big { x: 108; y: 6; text: "5"; font.pixelSize: 80 }
            Row {
                x: 108; y: 124
                spacing: 18
                Repeater { model: [20, 32, 26, 14, 32, 22, 18]; Item { required property int modelData; width: 14; height: 34
                    Rectangle { y: 34 - parent.modelData; width: 14; height: parent.modelData; radius: 7; color: root.secondary } } }
            }
        }
    }
    Component {
        id: batteries
        Plate {
            id: pack
            Repeater {
                model: Math.max(1, Math.round((pack.height - 24) / 64))
                Item {
                    required property int index
                    y: 16 + 64 * index
                    Rectangle { x: 16; width: 56; height: 56; radius: 28; color: root.quiet; Glyph { anchors.centerIn: parent; icon: ["headphones", "mouse", "keyboard"][parent.parent.index % 3]; size: 32; color: root.primary } }
                    Line { x: 88; y: 10; width: 120 }
                    Line { x: 88; y: 36; width: 148; height: 12; color: root.quiet }
                    Line { x: 88; y: 36; width: [110, 64, 132][parent.index % 3]; height: 12; color: root.primary }
                }
            }
        }
    }
    Component {
        id: music
        Plate {
            id: sound
            readonly property bool ring: ["Linear", "Lines"].indexOf(root.vars.desktopAudioVisualizerLayout) < 0
            readonly property real mid: Math.min(width, height) / 2
            radius: ring ? mid * 0.86 : 16
            // a ball of dots, or a row of bars
            Repeater {
                model: sound.ring ? [6, 12, 18, 24] : []
                Repeater {
                    id: round
                    required property int index
                    required property int modelData
                    model: modelData
                    Rectangle {
                        required property int index
                        readonly property real turn: 2 * Math.PI * index / round.modelData
                        readonly property real out: sound.mid * 0.19 * (round.index + 1)
                        width: 17 - 2.5 * round.index; height: width; radius: width / 2
                        x: sound.width / 2 + Math.cos(turn) * out - width / 2
                        y: sound.height / 2 + Math.sin(turn) * out - width / 2
                        color: index % 3 ? root.primary : root.tertiary
                    }
                }
            }
            Row {
                visible: !sound.ring
                anchors.centerIn: parent
                spacing: sound.width / 30
                Repeater { model: [0.3, 0.55, 0.42, 0.8, 0.6, 1, 0.7, 0.88, 0.5, 0.64, 0.36, 0.24]
                    Rectangle { required property real modelData; anchors.verticalCenter: parent.verticalCenter; width: sound.width / 26; height: sound.height * 0.72 * modelData; radius: width / 2; color: root.primary } }
            }
        }
    }
}
