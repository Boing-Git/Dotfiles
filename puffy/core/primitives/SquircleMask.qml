import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../../theme"
Item {
    id: root
    property real topLeftRadius: 0
    property real topRightRadius: 0
    property real bottomLeftRadius: 0
    property real bottomRightRadius: 0
    property real power: Vars.cornerPower
    property color color: "black"
    property color borderColor: "transparent"
    property real borderWidth: 0

    // The screen edge this panel sits flush on ("left", "right", "top", "bottom"). Its inverted
    // corners are then part of this one outline, so they share one fill with the panel: drawn as
    // separate shapes, their overlap with the panel painted a darker hairline when translucent.
    property string attachEdge: ""
    property real attachRadius: 0
    readonly property bool _flared: attachEdge !== "" && attachRadius > 0.5
    readonly property real _margin: _flared ? Math.ceil(attachRadius) + 2 : 0

    property var _points: []
    property var _paths: []

    Behavior on topLeftRadius { enabled: !Vars.gameMode && !Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
    Behavior on topRightRadius { enabled: !Vars.gameMode && !Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
    Behavior on bottomLeftRadius { enabled: !Vars.gameMode && !Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }
    Behavior on bottomRightRadius { enabled: !Vars.gameMode && !Vars.reduceMotion; NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialSlow } }

    function updatePoints() {
        if (width <= 0 || height <= 0) { _paths = []; return; }
        if (power <= 2.0 && !_flared) return;
        var w = width;
        var h = height;
        var steps = 36; // Increased steps for much smoother curves
        var pts = [];

        var tl = Math.max(0, root.topLeftRadius);
        var tr = Math.max(0, root.topRightRadius);
        var br = Math.max(0, root.bottomRightRadius);
        var bl = Math.max(0, root.bottomLeftRadius);
        
        // TR
        pts.push(Qt.point(w - tr, 0));
        if (tr > 0) {
            for (var i = steps - 1; i >= 0; i--) {
                var u = (i / steps) * (Math.PI / 2);
                var ox = Math.pow(Math.cos(u), 2.0 / root.power) * tr;
                var oy = Math.pow(Math.sin(u), 2.0 / root.power) * tr;
                pts.push(Qt.point(w - tr + ox, tr - oy));
            }
        }
        
        // BR
        pts.push(Qt.point(w, h - br));
        if (br > 0) {
            for (var i = 1; i <= steps; i++) {
                var u = (i / steps) * (Math.PI / 2);
                var ox = Math.pow(Math.cos(u), 2.0 / root.power) * br;
                var oy = Math.pow(Math.sin(u), 2.0 / root.power) * br;
                pts.push(Qt.point(w - br + ox, h - br + oy));
            }
        }
        
        // BL
        pts.push(Qt.point(bl, h));
        if (bl > 0) {
            for (var i = steps - 1; i >= 0; i--) {
                var u = (i / steps) * (Math.PI / 2);
                var ox = Math.pow(Math.cos(u), 2.0 / root.power) * bl;
                var oy = Math.pow(Math.sin(u), 2.0 / root.power) * bl;
                pts.push(Qt.point(bl - ox, h - bl + oy));
            }
        }
        
        // TL
        pts.push(Qt.point(0, tl));
        if (tl > 0) {
            for (var i = 1; i <= steps; i++) {
                var u = (i / steps) * (Math.PI / 2);
                var ox = Math.pow(Math.cos(u), 2.0 / root.power) * tl;
                var oy = Math.pow(Math.sin(u), 2.0 / root.power) * tl;
                pts.push(Qt.point(tl - ox, tl - oy));
            }
        }
        
        // Close path
        pts.push(Qt.point(w - tr, 0));
        
        _points = pts;

        var m = _margin;
        var shift = function (list) { return list.map(function (q) { return Qt.point(q.x + m, q.y + m); }); };
        var paths = [shift(pts)];
        if (_flared) {
            var R = attachRadius, ov = 1, p = Math.max(2.0, root.power);
            // n points from the screen edge into the panel; each end of that edge has a corner C
            // and d, the direction along the edge away from the panel
            var n, ends;
            if (attachEdge === "right") { n = [-1, 0]; ends = [[w, 0, 0, -1], [w, h, 0, 1]]; }
            else if (attachEdge === "left") { n = [1, 0]; ends = [[0, 0, 0, -1], [0, h, 0, 1]]; }
            else if (attachEdge === "top") { n = [0, 1]; ends = [[0, 0, -1, 0], [w, 0, 1, 0]]; }
            else { n = [0, -1]; ends = [[0, h, -1, 0], [w, h, 1, 0]]; }
            var area = function (list) {
                var a = 0;
                for (var k = 0; k < list.length; k++) {
                    var q1 = list[k], q2 = list[(k + 1) % list.length];
                    a += q1.x * q2.y - q2.x * q1.y;
                }
                return a;
            };
            var mainSign = area(pts) > 0;
            for (var e = 0; e < ends.length; e++) {
                var cx = ends[e][0], cy = ends[e][1], dx = ends[e][2], dy = ends[e][3];
                var ox = cx + (dx + n[0]) * R, oy = cy + (dy + n[1]) * R; // centre of the hollow
                var f = [Qt.point(cx + n[0] * R - dx * ov, cy + n[1] * R - dy * ov)];
                for (var j = steps; j >= 0; j--) {
                    var t = (j / steps) * (Math.PI / 2);
                    var sc = Math.pow(Math.sin(t), 2.0 / p) * R, cc = Math.pow(Math.cos(t), 2.0 / p) * R;
                    f.push(Qt.point(ox - dx * sc - n[0] * cc, oy - dy * sc - n[1] * cc));
                }
                f.push(Qt.point(cx + dx * R - n[0] * ov, cy + dy * R - n[1] * ov));
                f.push(Qt.point(cx - dx * ov - n[0] * ov, cy - dy * ov - n[1] * ov));
                // same winding as the panel, so the overlap fills once instead of cancelling
                if ((area(f) > 0) !== mainSign) f.reverse();
                paths.push(shift(f));
            }
        }
        _paths = paths;
    }

    onWidthChanged: updatePoints()
    onHeightChanged: updatePoints()
    onPowerChanged: updatePoints()
    onTopLeftRadiusChanged: updatePoints()
    onTopRightRadiusChanged: updatePoints()
    onBottomLeftRadiusChanged: updatePoints()
    onBottomRightRadiusChanged: updatePoints()
    onAttachEdgeChanged: updatePoints()
    onAttachRadiusChanged: updatePoints()
    Component.onCompleted: updatePoints()

    // The default cornerPower is 2 (a plain circular corner), which every card background in the
    // app — settings rows, desktop widgets, panels — renders through here. It only had the scene
    // graph's own single-pass edge antialiasing; the power>2.0 "expressive squircle" path below got
    // the much crisper layered multisampling. Giving this path the same layer brings every ordinary
    // rounded corner up to that same quality instead of just the squircle ones.
    Rectangle {
        anchors.fill: parent
        color: root.color
        border.color: root.borderColor
        border.width: root.borderWidth
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        visible: root.power <= 2.0 && !root._flared
        antialiasing: true
        smooth: true
        layer.enabled: true
        layer.smooth: true
        layer.samples: Vars.layerSamples
    }
    


    Shape {
        x: -root._margin
        y: -root._margin
        width: root.width + root._margin * 2
        height: root.height + root._margin * 2
        visible: root.power > 2.0 || root._flared
        antialiasing: true
        smooth: true
        layer.enabled: true
        layer.smooth: true
        layer.samples: Vars.layerSamples
        
        ShapePath {
            fillColor: root.color
            strokeColor: root.borderColor
            strokeWidth: root.borderWidth
            fillRule: ShapePath.WindingFill
            PathMultiline { paths: root._paths }
        }
    }


}
