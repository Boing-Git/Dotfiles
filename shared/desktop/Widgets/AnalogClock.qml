import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import "../../"
import Quickshell
import "../../core/primitives/m3shapes.js" as M3
import "../../theme"
import "../../core/primitives" as Primitives

Item {
    id: root
    width: 300
    height: 300

    // where it is in its window, for its glass
    property point place: Qt.point(0, 0)

    property bool gameMode: Vars.gameMode !== undefined ? Vars.gameMode : false

    property int hours: 0
    property int minutes: 0
    property int seconds: 0
    property string dateString: ""

    // Current clock shape — read from Vars and polled for live updates
    property string currentClockShape: Vars.clockShape !== undefined ? Vars.clockShape : "Sunny"
    property bool currentShowTicks: Vars.clockShowTicks !== undefined ? Vars.clockShowTicks : true
    property bool currentShowCenterDot: Vars.clockShowCenterDot !== undefined ? Vars.clockShowCenterDot : true
    property int currentAnimDuration: Vars.animationDuration !== undefined ? Vars.animationDuration : 240
    property bool currentTranslucent: Vars.isTranslucent(true)

    property bool currentShowDate: Vars.clockShowDate !== undefined ? Vars.clockShowDate : true
    property string currentSecondHandStyle: Vars.clockSecondHandStyle !== undefined ? Vars.clockSecondHandStyle : "Orbiting Dot"
    property real currentHandThickness: Vars.clockHandThickness !== undefined ? Vars.clockHandThickness : 15

    // Timer to update time
    Timer {
        interval: 1000 // Update every second
        running: true
        repeat: true
        onTriggered: {
            var d = new Date();
            root.hours = d.getHours();
            root.minutes = d.getMinutes();
            root.seconds = d.getSeconds();
            var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
            root.dateString = days[d.getDay()] + " " + d.getDate();
        }
        Component.onCompleted: triggered()
    }

    M3Shapes {
        id: m3
    }

    // the face as liquid glass while that's Puffy's look
    readonly property Item glassScene: Vars.widgetGlass ? QsWindow.window?.glassScene ?? null : null
    readonly property bool glass: !!glassScene && glassScene.ready
    Loader {
        id: glassFace
        anchors.fill: parent
        active: root.glass
        sourceComponent: Primitives.ShapeGlass { scene: root.glassScene; place: root.place; path: clockFace.currentPath; grown: clockFace.scale }
    }

    Image {
        id: clockFace
        anchors.fill: parent
        sourceSize.width: width
        sourceSize.height: height
        smooth: true
        antialiasing: true
        mipmap: true

        property color bg: Theme.panel
        property string pathColor: "rgb(" + Math.round(bg.r * 255) + "," + Math.round(bg.g * 255) + "," + Math.round(bg.b * 255) + ")"
        property real pathOpacity: root.glass && glassFace.item?.ready ? 0 : root.currentTranslucent ? Vars.widgetOpacity : 1.0

        property string currentPathName: root.currentClockShape
        // the shape on show: it changes at the bottom of the shrink (shapeAnim), so the new shape
        // grows back in; the colours stay bound, so a theme switch recolours the face too
        property string shownPathName
        Component.onCompleted: shownPathName = currentPathName
        property string currentPath: m3.getPath(shownPathName)

        source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 100 100'><path d='" + currentPath + "' fill='" + pathColor + "' fill-opacity='" + pathOpacity + "'/></svg>"

        onCurrentPathNameChanged: {
            if (clockFace.status === Image.Ready) {
                shapeAnim.restart();
            } else {
                clockFace.updateSource();
            }
        }

        SequentialAnimation {
            id: shapeAnim
            NumberAnimation {
                target: clockFace
                property: "scale"
                to: 0.01
                duration: 250
                easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customEmphasizedAccelerate
            }
            ScriptAction {
                script: clockFace.updateSource()
            }
            NumberAnimation {
                target: clockFace
                property: "scale"
                to: 1.0
                duration: 350
                easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast
            }
        }

        function updateSource() {
            clockFace.shownPathName = clockFace.currentPathName;
        }


        // Inner dial to constrain contents within the shape bounds
        // Dial size adapts to the shape — more compact shapes get a tighter dial
        Item {
            id: dial
            // as big as the circle that fits in the shape allows (0.42 of the face for a cookie, less for a triangle)
            width: clockFace.width * Math.min(...M3.radii(clockFace.currentPath, 72)) / 50 * 0.88
            height: width
            readonly property real unit: width / 180   // (what its parts were drawn for)
            anchors.centerIn: parent

            // Center pivot for hands
            Item {
                anchors.centerIn: parent
                width: 0
                height: 0

                // Hour hand
                Item {
                    rotation: (root.hours % 12) * 30 + (root.minutes / 60) * 30

                    Behavior on rotation {
                        RotationAnimation {
                            direction: RotationAnimation.Shortest
                            duration: Vars.animationDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Vars.customStandard
                        }
                    }

                    Rectangle {
                        width: root.currentHandThickness * 1.6 * dial.unit   // (the short hand is the fat one)
                        height: dial.height * 0.26
                        color: Theme.primary
                        radius: width / 2 // Cleaner way to ensure a perfect pill shape
                        antialiasing: true

                        anchors.bottom: parent.verticalCenter
                        anchors.bottomMargin: -(width / 2) // Pushes the pivot into the center of the curve
                        anchors.horizontalCenter: parent.horizontalCenter
                        
                        Behavior on width { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    }
                }

                // Minute hand
                Item {
                    rotation: root.minutes * 6 + (root.seconds / 60) * 6

                    Behavior on rotation {
                        RotationAnimation {
                            direction: RotationAnimation.Shortest
                            duration: Vars.animationDuration
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Vars.customStandard
                        }
                    }

                    Rectangle {
                        width: root.currentHandThickness * dial.unit
                        height: dial.height * 0.38
                        color: Theme.secondary
                        radius: width / 2 // Cleaner way to ensure a perfect pill shape
                        antialiasing: true

                        anchors.bottom: parent.verticalCenter
                        anchors.bottomMargin: -(width / 2) // THE FIX
                        anchors.horizontalCenter: parent.horizontalCenter
                        
                        Behavior on width { NumberAnimation { duration: Vars.animationDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    }
                }

                // Center Dot
                Rectangle {
                    visible: opacity > 0
                    opacity: root.currentShowCenterDot ? 1.0 : 0.0
                    width: 12
                    height: 12
                    radius: width / 2
                    antialiasing: true
                    color: Theme.on_surface
                    anchors.centerIn: parent
                    z: 10
                    Behavior on opacity { NumberAnimation { duration: root.currentAnimDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                }

                // Tick marks
                Item {
                    anchors.fill: parent
                    visible: opacity > 0
                    opacity: root.currentShowTicks ? 1.0 : 0.0
                    Behavior on opacity { NumberAnimation { duration: root.currentAnimDuration; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                    
                    Repeater {
                        model: 12
                        Item {
                            width: dial.width
                            height: dial.height
                            anchors.centerIn: parent
                            rotation: index * 30
                            // it makes way for the seconds dot and the date, which go round on the same rim
                            function from(angle) { return Math.abs(((index * 30 - angle) % 360 + 540) % 360 - 180) }
                            opacity: (root.currentSecondHandStyle === "Orbiting Dot" && from(root.seconds * 6) < 9)
                                || (root.currentShowDate && from(root.seconds * 6 + 180) < dateOrbit.span / 2 + 5) ? 0 : 1
                            Behavior on opacity { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
                            
                            Rectangle {
                                width: index % 3 == 0 ? 4 : 2
                                height: index % 3 == 0 ? 20 : 10
                                color: index % 3 == 0 ? Theme.on_surface : Theme.on_surface_variant
                                radius: width / 2
                                antialiasing: true
                                anchors.top: parent.top
                                anchors.topMargin: 0
                                anchors.horizontalCenter: parent.horizontalCenter
                            }
                        }
                    }
                }
                // Expressive Second Hand (Orbiting Dot) or Traditional Line
                Item {
                    // 360 degrees / 60 seconds = 6 degrees per tick
                    rotation: root.seconds * 6
                    visible: root.currentSecondHandStyle !== "Hidden"
                    
                    Behavior on rotation {
                        RotationAnimation {
                            direction: RotationAnimation.Shortest
                            duration: 200
                            easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast
                        }
                    }

                    // Orbiting Dot
                    Rectangle {
                        visible: root.currentSecondHandStyle === "Orbiting Dot"
                        width: 16 * dial.unit
                        height: width
                        radius: 100 // Fully rounded circle
                        antialiasing: true
                        color: Theme.tertiary

                        // Push the dot outward from the 0x0 center pivot
                        anchors.bottom: parent.verticalCenter
                        anchors.bottomMargin: dial.height * 0.40 // Distance from the center
                        anchors.horizontalCenter: parent.horizontalCenter

                    }
                    
                    // Traditional Line
                    Rectangle {
                        visible: root.currentSecondHandStyle === "Traditional Line"
                        width: Math.max(2, root.currentHandThickness * 0.3)
                        height: dial.height * 0.38
                        color: Theme.tertiary
                        radius: width / 2
                        antialiasing: true

                        anchors.bottom: parent.verticalCenter
                        anchors.bottomMargin: -(width / 2) // Center pivot
                        anchors.horizontalCenter: parent.horizontalCenter

                    }
                }
                
                // Orbiting Date Text (180 degrees from Second Dot)
                Item {
                    id: dateOrbit
                    rotation: (root.seconds * 6) + 180
                    visible: root.currentShowDate
                    // on the dial's lower half clockwise runs right to left: the letters go the
                    // other way round there, so the date always reads left to right
                    readonly property bool lower: { const a = (root.seconds * 6 + 180) % 360; return a > 90 && a < 270 }

                    Behavior on rotation {
                        RotationAnimation {
                            direction: RotationAnimation.Shortest
                            duration: 200
                            easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast
                        }
                    }

                    // each letter as far round as the ones before it are wide, and standing on the rim's curve
                    readonly property real rim: dial.height * 0.45 + 8 * dial.unit
                    QsText { id: letter; visible: false; font.pixelSize: 16 * dial.unit; setWeight: 800 }
                    FontMetrics { id: widths; font: letter.font }
                    readonly property real span: wide(root.dateString) / rim * 180 / Math.PI   // degrees it takes up
                    function wide(text) { return widths.advanceWidth(text) + text.length * 0.8 * dial.unit }

                    Repeater {
                        model: root.dateString.length
                        Item {
                            id: place
                            required property int index
                            readonly property string sofar: root.dateString.slice(0, index)
                            readonly property real along: dateOrbit.wide(sofar) + dateOrbit.wide(root.dateString[index] ?? "") / 2 - dateOrbit.wide(root.dateString) / 2
                            anchors.centerIn: parent
                            rotation: (dateOrbit.lower ? -1 : 1) * along / dateOrbit.rim * 180 / Math.PI
                            Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }

                            QsText {
                                text: root.dateString[place.index] ?? ""
                                font: letter.font
                                color: Theme.on_surface
                                anchors.bottom: parent.verticalCenter
                                anchors.bottomMargin: dateOrbit.rim - height / 2
                                anchors.horizontalCenter: parent.horizontalCenter
                                // (upright on the lower half too)
                                rotation: dateOrbit.lower ? 180 : 0
                                Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
                            }
                        }
                    }
                }
            }
        }
    }
}
