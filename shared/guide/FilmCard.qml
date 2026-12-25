import QtQuick
import "settings"
import "facts.js" as Facts

// The words of one scene of the overview video (film.py's plan), 1920 × 1080 on nothing: the
// video lays it over its own colour, and a feature's words beside what it looks like (`hole`).
Item {
    id: card
    property var scene
    property var hole: [0, 0, 0, 0]
    readonly property string kind: scene ? scene.kind : ""
    readonly property var f: kind === "feature" ? app.featureOf[scene.id] : null
    readonly property var shell: kind === "shell" ? app.index.shells.find(s => s.id === scene.id) : null
    readonly property real side: 64

    // M3's type is for a window: a video is watched from further away
    component Words: SmoothText {
        property int size: 32
        property int weight: 400
        // (letters this big out of distance fields lose pieces: the tail of Puffy's y)
        renderType: Text.CurveRendering
        color: Colors.on_surface
        font.pixelSize: size
        font.weight: weight
        font.variableAxes: ({ "opsz": Math.min(144, size), "wght": weight })
        wrapMode: Text.Wrap
    }
    component Friend: Mascot {
        calm: true
        body: Colors.primary
        ink: Colors.on_primary
        eyeWhite: Colors.primary_fixed
        pupil: Colors.on_primary_fixed
        accent: Colors.tertiary
    }

    // ── a feature: its words, right of what it looks like ──
    Column {
        visible: !!card.f
        x: card.hole[0] + card.hole[2] + card.side
        width: card.width - x - card.side
        anchors.verticalCenter: parent.verticalCenter
        spacing: 24
        Words {
            width: parent.width
            size: 24
            weight: 500
            color: Colors.primary
            text: card.f ? Facts.sentence(Facts.where(app.index, card.f.shells)) : ""
        }
        Words { width: parent.width; size: 52; weight: 600; lineHeight: 1.05; text: card.f ? card.f.name : "" }
        Words { width: parent.width; size: 28; lineHeight: 1.25; color: Colors.on_surface_variant; text: card.f ? card.f.say : "" }
        // the first of its shortcuts that is on
        Row {
            readonly property var bind: card.f ? (card.f.keys || []).map(k => app.keyOf[k]).find(k => k && k.active && k.resolved.length) || null : null
            visible: !!bind
            spacing: 10
            Repeater {
                model: parent.bind ? Facts.chips(parent.bind) : []
                Rectangle {
                    required property string modelData
                    width: Math.max(52, key.implicitWidth + 32)
                    height: 52
                    radius: 14
                    color: Colors.secondary_container
                    Words { id: key; anchors.centerIn: parent; size: 24; weight: 500; color: Colors.on_secondary_container; text: parent.modelData }
                }
            }
        }
    }

    // ── the same job in each shell, side by side ──
    Words { visible: card.kind === "versus"; x: card.side; y: 96; width: parent.width - 2 * x; horizontalAlignment: Text.AlignHCenter; size: 64; weight: 600; text: visible ? card.scene.title : "" }
    Row {
        id: ways
        readonly property var list: card.kind === "versus" ? card.scene.ids : []
        readonly property real each: list.length > 2 ? 576 : 800
        anchors.horizontalCenter: parent.horizontalCenter
        y: 240
        spacing: 32
        Repeater {
            model: ways.list
            Rectangle {
                id: way
                required property string modelData
                required property int index
                readonly property var f: app.featureOf[modelData]
                width: ways.each
                height: 744
                radius: 48
                color: Colors.surface_container
                Picture { id: look; f: way.f; width: parent.width; height: width * 0.5625; topRadius: parent.radius; now: true }
                Friend { id: who; kind: way.f.shells[0]; x: 32; anchors.top: look.bottom; anchors.topMargin: 32; width: 72; height: 72 }
                Words { anchors.left: who.right; anchors.leftMargin: 20; anchors.verticalCenter: who.verticalCenter; size: 40; weight: 600; text: Facts.shellNames(app.index, way.f.shells)[0] }
                Words {
                    anchors.top: who.bottom
                    anchors.topMargin: 20
                    x: 32
                    width: parent.width - 64
                    size: ways.list.length > 2 ? 24 : 28
                    lineHeight: 1.2
                    color: Colors.on_surface_variant
                    text: card.kind === "versus" ? card.scene.says[way.index] : ""
                }
            }
        }
    }

    // ── what only some can do ── a row each, a tick under the shells that can
    Item {
        id: table
        readonly property var rows: card.kind === "some" ? card.scene.rows : []
        visible: rows.length > 0
        x: 160
        y: 72
        width: parent.width - 2 * x
        Words { size: 56; weight: 600; text: "Not in every shell" }
        Repeater {
            model: app.index.shells
            Column {
                required property var modelData
                required property int index
                x: table.width - (app.index.shells.length - index) * 200
                width: 200
                Friend { anchors.horizontalCenter: parent.horizontalCenter; kind: parent.modelData.id; width: 64; height: 64 }
                Words { width: parent.width; horizontalAlignment: Text.AlignHCenter; size: 26; weight: 600; text: parent.modelData.name }
            }
        }
        Column {
            y: 128
            width: parent.width
            spacing: 4
            Repeater {
                model: table.rows
                Rectangle {
                    id: line
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: 84
                    color: Colors.surface_container
                    topLeftRadius: index === 0 ? 28 : 8
                    topRightRadius: topLeftRadius
                    bottomLeftRadius: index === table.rows.length - 1 ? 28 : 8
                    bottomRightRadius: bottomLeftRadius
                    Icon { x: 32; anchors.verticalCenter: parent.verticalCenter; name: line.modelData.icon; size: 36; color: Colors.primary }
                    Words { x: 96; anchors.verticalCenter: parent.verticalCenter; size: 30; text: line.modelData.name }
                    Repeater {
                        model: app.index.shells
                        Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool on: line.modelData.in.indexOf(modelData.id) >= 0
                            x: line.width - (app.index.shells.length - index) * 200 + 72
                            anchors.verticalCenter: parent.verticalCenter
                            width: 56
                            height: 56
                            radius: 28
                            color: on ? Colors.primary : "transparent"
                            Icon { anchors.centerIn: parent; name: parent.on ? "check" : "remove"; size: 34; color: parent.on ? Colors.on_primary : Colors.outline_variant }
                        }
                    }
                }
            }
        }
    }

    // ── a shell comes on ──
    Rectangle {
        visible: !!card.shell
        x: card.side
        y: 160
        width: parent.width - 2 * x
        height: parent.height - 2 * y
        radius: 72
        color: Colors.primary_container
        Friend { id: hero; kind: card.shell ? card.shell.id : "dial-e"; x: 120; anchors.verticalCenter: parent.verticalCenter; width: 480; height: 480 }
        Column {
            anchors.left: hero.right
            anchors.leftMargin: 120
            anchors.right: parent.right
            anchors.rightMargin: 120
            anchors.verticalCenter: parent.verticalCenter
            spacing: 32
            Words { size: 144; weight: 700; color: Colors.on_primary_container; text: card.shell ? card.shell.name : "" }
            Words { width: parent.width; size: 38; lineHeight: 1.25; color: Colors.on_primary_container; text: card.shell ? card.shell.say + "." : "" }
        }
    }

    // ── the opening, a new part, the end ──
    Column {
        visible: ["title", "section", "end"].indexOf(card.kind) >= 0
        anchors.centerIn: parent
        width: parent.width - 320
        spacing: 40
        Row {
            visible: card.kind !== "section"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 72
            Repeater { model: app.index.shells; Friend { required property var modelData; kind: modelData.id; width: 260; height: 260 } }
        }
        Cookie { visible: card.kind === "section"; anchors.horizontalCenter: parent.horizontalCenter; size: 240; icon: visible ? card.scene.icon : ""; color: Colors.primary_container; ink: Colors.on_primary_container }
        Words {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            size: 104
            weight: 700
            lineHeight: 1.05
            text: card.kind === "title" ? "Three shells, one desktop" : card.kind === "end" ? "Now try it" : card.kind === "section" ? card.scene.title : ""
        }
        Words {
            readonly property var bind: app.keyOf["GuideBind"]
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            size: 40
            color: Colors.on_surface_variant
            text: card.kind === "title" ? app.index.shells.map(s => s.name).join(", ").replace(/, ([^,]+)$/, " and $1") + ": what they do differently, and all " + app.index.features.length + " features"
                : card.kind === "end" ? "Guide has all of it" + (bind ? ": " + Facts.chips(bind).join(" + ") : "") : card.kind === "section" ? card.scene.say : ""
        }
    }
}
