import QtQuick
import "curves.js" as C

// A small desktop that acts out a leaf the way Hyprland plays it: a window popping in or
// sliding from a side, a bar sliding down, two workspaces trading places, focus moving, the
// screen zooming. `a` is the leaf's own progress, `b` its partner's (a window's fade with its
// open, or the workspace going out while the next comes in), both read off their real curves.
Item {
    id: root
    property string leaf: "windowsIn"
    property real a: 1             // this leaf's progress (may overshoot)
    property real b: 1             // the partner's progress
    property bool closing: false   // a close / out: from shown to gone
    property string style: ""      // this leaf's style
    property string style2: ""     // the partner's style (workspaces: the one going out)
    property real loopTurn: 0      // a looping angle's turn, 0 … 1

    readonly property string mode: {
        const l = leaf
        if (l === "windowsMove") return "move"
        if (/^(layers|fadeLayers)/.test(l)) return "layer"
        if (l === "fadeSwitch") return "switch"
        if (l === "fadeShadow" || l === "fadeGlow") return "shadow"
        if (l === "fadeDim") return "dim"
        if (/^fadePopups/.test(l)) return "popup"
        if (l === "fadeDpms") return "dpms"
        if (l === "border") return "border"
        if (/angle$/.test(l)) return "angle"
        if (/^specialWorkspace/.test(l)) return "special"
        if (/^workspaces/.test(l)) return "workspace"
        if (l === "zoomFactor") return "zoom"
        if (l === "monitorAdded") return "monitor"
        return "window"
    }
    readonly property var st: C.parseStyle(style)
    readonly property var st2: C.parseStyle(style2)
    readonly property real shown: closing ? 1 - a : a          // 0 gone … 1 in place
    readonly property real alpha: Math.max(0, Math.min(1, closing ? 1 - b : b))

    implicitHeight: 200

    Rectangle {
        id: screen
        anchors.fill: parent
        anchors.margins: 6
        radius: 16
        clip: true
        color: Colors.surface_container_highest

        // the zoom and the plugged-in monitor scale the whole desktop
        Item {
            id: desk
            anchors.fill: parent
            transformOrigin: Item.Center
            scale: root.mode === "zoom" ? 1 + 0.8 * root.a : root.mode === "monitor" ? 1.25 - 0.25 * root.a : 1
            opacity: root.mode === "monitor" ? Math.max(0, Math.min(1, root.a)) : 1

            // ── workspaces: the one going out and the one coming in ──
            Item {
                id: wsOut
                visible: root.mode === "workspace" || root.mode === "special"
                width: screen.width
                height: screen.height
                readonly property real d: root.mode === "workspace" ? Math.max(0, Math.min(1.5, root.b)) : 0
                readonly property bool vert: /vert$/.test(root.st2.base)
                readonly property real dist: (root.st2.percent >= 0 ? root.st2.percent : 100) / 100
                readonly property bool slides: root.mode === "workspace" && root.st2.base !== "fade"
                x: slides && !vert ? -width * dist * d : 0
                y: slides && vert ? -height * dist * d : 0
                opacity: root.mode === "workspace" && /fade/.test(root.st2.base) ? 1 - Math.min(1, d) : 1
                Rectangle { x: parent.width * 0.08; y: parent.height * 0.14; width: parent.width * 0.4; height: parent.height * 0.72; radius: 10; color: Colors.secondary_container }
                Rectangle { x: parent.width * 0.52; y: parent.height * 0.14; width: parent.width * 0.4; height: parent.height * 0.72; radius: 10; color: Colors.secondary_container; opacity: 0.7 }
            }
            Rectangle {
                // the dim behind a special workspace
                visible: root.mode === "special"
                anchors.fill: parent
                color: Colors.scrim
                opacity: 0.4 * Math.max(0, Math.min(1, root.shown))
            }
            Item {
                id: wsIn
                visible: root.mode === "workspace" || root.mode === "special"
                width: screen.width
                height: screen.height
                readonly property real d: Math.max(-0.5, Math.min(1.5, root.mode === "special" ? root.shown : root.a))
                readonly property string base: root.st.base || "slide"
                readonly property bool vert: /vert$/.test(base)
                readonly property real dist: (root.st.percent >= 0 ? root.st.percent : 100) / 100
                readonly property bool slides: base !== "fade"
                x: slides && !vert ? width * dist * (1 - d) : 0
                y: slides && vert ? height * dist * (1 - d) : 0
                opacity: /fade/.test(base) ? Math.max(0, Math.min(1, d)) : 1
                Rectangle { x: parent.width * 0.16; y: parent.height * 0.18; width: parent.width * 0.68; height: parent.height * 0.64; radius: 10; color: root.mode === "special" ? Colors.primary_container : Colors.tertiary_container }
            }

            // ── windows ──
            Rectangle {
                id: other
                visible: ["switch", "dim", "border", "shadow"].indexOf(root.mode) >= 0
                x: parent.width * 0.06
                y: parent.height * 0.16
                width: parent.width * 0.4
                height: parent.height * 0.68
                radius: 10
                color: Colors.secondary_container
                border.width: 2
                border.color: root.mode === "border" ? Qt.tint(Colors.primary, Qt.rgba(Colors.outline_variant.r, Colors.outline_variant.g, Colors.outline_variant.b, Math.max(0, Math.min(1, root.a)))) : Colors.outline_variant
                opacity: root.mode === "switch" ? 1 - 0.3 * Math.max(0, Math.min(1, root.a)) : 1
                Rectangle {
                    // dimmed once it's no longer the active one
                    anchors.fill: parent
                    radius: parent.radius
                    color: Colors.scrim
                    opacity: root.mode === "dim" ? 0.45 * Math.max(0, Math.min(1, root.a)) : 0
                }
            }

            Item {
                id: winBox
                visible: ["window", "move", "switch", "dim", "border", "shadow", "angle", "popup", "zoom", "monitor", "dpms"].indexOf(root.mode) >= 0
                readonly property bool side: ["switch", "dim", "border", "shadow"].indexOf(root.mode) >= 0
                width: parent.width * (side ? 0.4 : 0.46)
                height: parent.height * (side ? 0.68 : 0.62)
                readonly property real homeX: side ? parent.width * 0.54 : (parent.width - width) / 2
                readonly property real homeY: (parent.height - height) / 2

                // slide: from the side asked for (Hyprland picks one when none is)
                readonly property bool sliding: root.mode === "window" && root.st.base === "slide"
                readonly property string from: root.st.side || "bottom"
                readonly property real off: 1 - root.shown
                x: root.mode === "move" ? parent.width * 0.06 + (parent.width * 0.48 - parent.width * 0.06) * root.a
                   : homeX + (sliding && from === "left" ? -(homeX + width) * off : sliding && from === "right" ? (parent.width - homeX) * off : 0)
                y: homeY + (sliding && from === "top" ? -(homeY + height) * off : sliding && from === "bottom" ? (parent.height - homeY) * off : 0)

                readonly property real popFrom: (root.st.percent >= 0 ? root.st.percent : 80) / 100
                transform: Scale {
                    origin.x: winBox.width / 2
                    origin.y: winBox.height / 2
                    xScale: root.mode === "window" && root.st.base === "popin" ? winBox.popFrom + (1 - winBox.popFrom) * root.shown : 1
                    yScale: root.mode === "window" && root.st.base === "popin" ? winBox.popFrom + (1 - winBox.popFrom) * root.shown
                          : root.mode === "window" && root.st.base === "gnomed" ? Math.max(0, root.shown) : 1
                }
                opacity: root.mode === "window" ? root.alpha : root.mode === "switch" ? 0.7 + 0.3 * Math.max(0, Math.min(1, root.a)) : 1

                // a shadow or glow arriving with focus
                Rectangle {
                    visible: root.mode === "shadow"
                    anchors.fill: parent
                    anchors.margins: -10
                    radius: 18
                    color: "transparent"
                    border.width: 10
                    border.color: root.leaf === "fadeGlow" ? Colors.primary : Colors.shadow
                    opacity: 0.5 * Math.max(0, Math.min(1, root.a))
                }
                // a turning gradient border
                Canvas {
                    id: ring
                    visible: root.mode === "angle"
                    anchors.fill: parent
                    anchors.margins: -4
                    property real turn: root.st.base === "loop" ? root.loopTurn : root.a
                    onTurnChanged: requestPaint()
                    // (a new theme)
                    Connections { target: Colors; function onPrimaryChanged() { ring.requestPaint() } function onSurfaceChanged() { ring.requestPaint() } }
                    onPaint: {
                        const g = getContext("2d")
                        g.reset()
                        const grad = g.createConicalGradient(width / 2, height / 2, turn * 2 * Math.PI)
                        grad.addColorStop(0, Colors.primary)
                        grad.addColorStop(0.5, Colors.tertiary)
                        grad.addColorStop(1, Colors.primary)
                        g.strokeStyle = grad
                        g.lineWidth = 4
                        g.beginPath()
                        g.roundedRect(2, 2, width - 4, height - 4, 12, 12)
                        g.stroke()
                    }
                }
                Rectangle {
                    id: win
                    anchors.fill: parent
                    radius: 10
                    color: Colors.primary_container
                    border.width: root.mode === "border" ? 2 : 0
                    border.color: Qt.tint(Colors.outline_variant, Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, Math.max(0, Math.min(1, root.a))))
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: 6
                        height: 10
                        radius: 5
                        color: Colors.on_primary_container
                        opacity: 0.16
                    }
                }
                // a popup menu of the window
                Rectangle {
                    visible: root.mode === "popup"
                    x: parent.width * 0.12
                    y: parent.height * 0.24
                    width: parent.width * 0.42
                    height: parent.height * 0.5
                    radius: 8
                    color: Colors.surface_container_lowest
                    opacity: Math.max(0, Math.min(1, root.shown))
                    Column {
                        anchors.fill: parent
                        anchors.margins: 8
                        spacing: 6
                        Repeater { model: 3; Rectangle { width: parent.width * (0.9 - index * 0.15); height: 6; radius: 3; color: Colors.on_surface; opacity: 0.25 } }
                    }
                }
            }

            // ── a layer: a bar at the top ──
            Rectangle {
                id: bar
                visible: root.mode === "layer"
                width: parent.width * 0.7
                height: parent.height * 0.2
                radius: 10
                color: Colors.tertiary_container
                readonly property real homeX: (parent.width - width) / 2
                readonly property real homeY: 10
                readonly property bool sliding: root.st.base === "slide"
                readonly property string from: root.st.side || "top"
                readonly property real off: 1 - root.shown
                x: homeX + (sliding && from === "left" ? -(homeX + width) * off : sliding && from === "right" ? (parent.width - homeX) * off : 0)
                y: homeY + (sliding && from === "top" ? -(homeY + height) * off : sliding && from === "bottom" ? (parent.height - homeY) * off : 0)
                readonly property real popFrom: (root.st.percent >= 0 ? root.st.percent : 80) / 100
                transform: Scale {
                    origin.x: bar.width / 2
                    origin.y: bar.height / 2
                    xScale: root.st.base === "popin" ? bar.popFrom + (1 - bar.popFrom) * root.shown : 1
                    yScale: xScale
                }
                opacity: root.st.base === "fade" ? Math.max(0, Math.min(1, root.shown)) * root.alpha : root.alpha
            }
        }

        // the screen going off
        Rectangle {
            visible: root.mode === "dpms"
            anchors.fill: parent
            color: "black"
            opacity: Math.max(0, Math.min(1, root.a))
        }
    }
}
