import QtQuick

// The light round whatever the AI is working in, after Google's way with Gemini: colour means the
// AI, moving means it's thinking, and every move starts and ends somewhere. A light with a sharp
// front edge runs round the box while `thinking`; when the answer is there it finishes its lap,
// lights the whole rim once and goes out. Nothing glows while the AI does nothing.
//
//   AiGlow { anchors.fill: box; z: -1; radius: box.radius; thinking: asker.running
//            theme: [Colors.primary, Colors.tertiary, Colors.secondary] }
//
// It draws outside the box it fills, never over its words. Settings → All shells → AI glow picks
// Google's four colours, the theme's, or none. Reduce motion: the rim lights and fades in place.
Item {
    id: glow

    property bool thinking: false
    property real radius: 28
    property real reach: 26                // how far the light gets, px
    property real line: 2
    property var theme: []                 // the theme's three accents, for "theme"
    property string look: Shared.aiGlow    // "google", "theme", "off"
    property bool still: Shared.reduceMotion

    readonly property var colours: look === "theme" && theme.length === 3 ? theme.concat([theme[1]])
        : ["#4285f4", "#ea4335", "#fbbc04", "#34a853"]
    readonly property bool on: look !== "off"

    // one lap with nothing asked yet: the AI is listening (a bar opening)
    function greet() { if (on && !thinking) { head = 0; finish.restart() } }

    property real head: 0
    property real lit: 0
    property real shown: 0
    visible: on && shown > 0.004

    onThinkingChanged: {
        if (!on) return
        if (thinking) { finish.stop(); if (shown < 0.01) { head = 0; lit = 0 } start.restart() }
        else { start.stop(); finish.restart() }
    }
    Component.onCompleted: if (thinking && on) start.restart()
    onOnChanged: if (!on) { start.stop(); finish.stop(); shown = 0 }

    ParallelAnimation {
        id: start
        NumberAnimation { target: glow; property: "shown"; to: 1; duration: 200 }
        NumberAnimation { target: glow; property: "lit"; to: glow.still ? 0.8 : 0.12; duration: 300 }
        NumberAnimation { target: glow; property: "head"; from: glow.head % 1; to: glow.still ? glow.head % 1 : glow.head % 1 + 1; duration: 1900; loops: glow.still ? 1 : Animation.Infinite }
    }
    SequentialAnimation {
        id: finish
        ParallelAnimation {
            NumberAnimation { target: glow; property: "shown"; to: 1; duration: 150 }
            NumberAnimation { target: glow; property: "head"; to: glow.still ? glow.head : Math.ceil(glow.head + 0.35); duration: glow.still ? 0 : 900; easing.type: Easing.OutCubic }
            NumberAnimation { target: glow; property: "lit"; to: 0.9; duration: 700; easing.type: Easing.InOutQuad }
        }
        NumberAnimation { target: glow; property: "shown"; to: 0; duration: 700; easing.type: Easing.InOutQuad }
        ScriptAction { script: { glow.head = 0; glow.lit = 0 } }
    }

    ShaderEffect {
        x: -pad
        y: -pad
        width: glow.width + 2 * pad
        height: glow.height + 2 * pad
        opacity: glow.shown
        blending: true
        property real pad: glow.reach + glow.line
        property real head: glow.head
        property real lit: glow.lit
        property real radius: glow.radius
        property real line: glow.line
        property real reach: glow.reach
        property size size: Qt.size(width, height)
        property color c0: glow.colours[0]
        property color c1: glow.colours[1]
        property color c2: glow.colours[2]
        property color c3: glow.colours[3]
        fragmentShader: Qt.resolvedUrl("shaders/aiglow.frag.qsb")
        onStatusChanged: if (status === ShaderEffect.Error) console.warn("AiGlow:", log)
    }
}
