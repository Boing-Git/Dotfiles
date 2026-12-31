import QtQuick
import Quickshell
import Quickshell.Widgets
import ".."
import "../theme"
import "../core/primitives" as Primitives

// Edit mode's panel, right of the shrunk desktop (DesktopStage.qml): `page` "widgets" (which are on, and the way
// to each one's settings) or "style" (light or dark, the surfaces, presets).
Primitives.Squircle {
    id: root
    property string page: ""
    property bool open: false        // it has come all the way in: now what it holds
    readonly property var about: ({ widgets: ["widgets", "Widgets", "Drag one to move it, pull its corner to resize it."],
                                    style: ["palette", "Style", "Changes show at once."] })[page] || ["", "", ""]
    color: Theme.panel
    radius: Vars.corner(28)
    onPageChanged: if (page === "style") Looks.load()
    // its page is made once the panel is out: pictures load one at a time, and the page's would go before the
    // stage's wallpaper
    property bool out: false
    onOpenChanged: if (open) out = true
    readonly property bool raised: DesktopEdit.raised
    onRaisedChanged: if (!raised) out = false     // (and its pictures are let go)

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
    Item {
        id: held
        anchors.fill: parent
        opacity: root.open ? 1 : 0
        Primitives.PanelFade on opacity { after: 0 }
        // (open already: another page takes the place of the one there)
        NumberAnimation { id: turn; target: body; property: "opacity"; from: 0; to: 1; duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard }
        SymbolIcon { x: 24; y: 24; text: root.about[0]; size: 24; color: Theme.on_surface }
        Primitives.QsText { x: 60; y: 24; text: root.about[1]; font.pixelSize: 18; setWeight: 700; color: Theme.on_surface }
        Primitives.QsText { x: 24; y: 56; width: parent.width - 48; text: root.about[2]; font.pixelSize: 13; setWeight: 500; color: Theme.on_surface_variant; wrapMode: Text.Wrap }

        Loader {
            id: body
            anchors { fill: parent; margins: 12; topMargin: 88 }
            sourceComponent: ({ widgets: widgetsPage, style: stylePage })[root.page] || null
            active: root.out
            onLoaded: if (root.open) turn.restart()
        }
    }

    Component {
        id: widgetsPage
        ListView {
            id: list
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: DesktopEdit.widgets
            delegate: Primitives.Squircle {
                id: row
                required property var modelData
                required property int index
                readonly property real big: Math.max(0, root.radius - 12)
                width: ListView.view.width
                height: 56
                topLeftRadius: index === 0 ? big : 4
                topRightRadius: topLeftRadius
                bottomLeftRadius: index === list.count - 1 ? big : 4
                bottomRightRadius: bottomLeftRadius
                color: Theme.part(Theme.surface_container_high)
                SymbolIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: row.modelData.icon; size: 22; filled: toggle.checked; color: toggle.checked ? Theme.primary : Theme.on_surface_variant }
                Primitives.QsText { anchors { left: parent.left; leftMargin: 52; right: gear.left; verticalCenter: parent.verticalCenter } text: row.modelData.name; font.pixelSize: 14; setWeight: 600; color: Theme.on_surface; elide: Text.ElideRight }
                Primitives.IconButton { id: gear; anchors { right: toggle.left; rightMargin: 4; verticalCenter: parent.verticalCenter } icon: "settings"; iconColor: Theme.on_surface_variant; Accessible.name: row.modelData.name + " settings"; onClicked: DesktopEdit.settings(row.modelData.name) }
                Primitives.ToggleSwitch { id: toggle; anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } checked: Vars[row.modelData.key]; Accessible.name: row.modelData.name; onToggled: DesktopEdit.set(row.modelData.key, !checked) }
            }
        }
    }

    // a preset (`look`), to pick
    component Pick: Item {
        id: pick
        property string path
        property string name
        property var look: null
        signal used()
        Accessible.role: Accessible.Button
        Accessible.name: name || path.split("/").pop()
        ClippingRectangle {
            anchors { fill: parent; margins: 3 }
            radius: Math.max(0, root.radius - 15)
            color: Theme.surface_container_highest
            scale: area.pressed ? 0.96 : 1
            Behavior on scale { NumberAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } }
            Image { anchors.fill: parent; source: Looks.thumb(pick.path); sourceSize: Qt.size(400, 250); fillMode: Image.PreserveAspectCrop; asynchronous: true; retainWhileLoading: true }
            Loader { width: parent.width; active: !!pick.look; sourceComponent: LookPreview { look: pick.look } }
            Rectangle {
                visible: pick.name !== ""
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 40
                color: Theme.surface_container_highest
                Primitives.QsText { anchors { left: parent.left; right: parent.right; margins: 14; rightMargin: 48; verticalCenter: parent.verticalCenter } text: pick.name; font.pixelSize: 13; setWeight: 600; color: Theme.on_surface; elide: Text.ElideRight }
            }
            Rectangle { anchors.fill: parent; color: Qt.alpha("white", area.containsMouse ? 0.08 : 0); Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); pick.used() } }
    }

    // one of a few: a row of connected buttons (M3E's button group)
    component Few: Column {
        id: few
        property string title
        property var options            // [[value, words, a symbol if any], …]
        property string value
        signal picked(string to)
        width: parent.width
        spacing: 8
        Primitives.QsText { visible: text !== ""; leftPadding: 12; text: few.title; font.pixelSize: 14; setWeight: 700; color: Theme.on_surface }
        Row {
            width: parent.width
            spacing: 2
            Repeater {
                id: all
                model: few.options
                Primitives.Squircle {
                    id: one
                    required property var modelData
                    required property int index
                    readonly property bool on: few.value === modelData[0]
                    width: (few.width - 2 * (all.count - 1)) / all.count
                    height: 40
                    radius: on ? 20 : 8
                    topLeftRadius: index === 0 ? 20 : radius
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: index === all.count - 1 ? 20 : radius
                    bottomRightRadius: topRightRadius
                    color: on ? Theme.primary : Theme.part(Theme.surface_container_highest)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData[1]
                    Accessible.checked: on
                    activeFocusOnTab: true
                    Keys.onSpacePressed: few.picked(modelData[0])
                    Keys.onReturnPressed: few.picked(modelData[0])
                    Keys.onEnterPressed: few.picked(modelData[0])
                    border.width: activeFocus ? 2 : 0
                    border.color: Theme.on_surface
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        SymbolIcon { visible: text !== ""; anchors.verticalCenter: parent.verticalCenter; text: one.modelData[2] || ""; size: 18; filled: one.on; color: words.color }
                        Primitives.QsText { id: words; anchors.verticalCenter: parent.verticalCenter; text: one.modelData[1]; font.pixelSize: 13; setWeight: 600; color: one.on ? Theme.on_primary : Theme.on_surface_variant }
                    }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); few.picked(one.modelData[0]) } }
                }
            }
        }
    }
    component Wide: Primitives.Squircle {
        id: wide
        property string icon
        property string text
        signal used()
        width: parent.width
        height: 48
        radius: hit.pressed ? 8 : Math.max(0, root.radius - 12)
        Behavior on radius { NumberAnimation { duration: 200; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customExpressiveSpatialFast } }
        color: Theme.part(Theme.secondary_container)
        Accessible.role: Accessible.Button
        Accessible.name: text
        activeFocusOnTab: true
        Keys.onSpacePressed: used()
        Keys.onReturnPressed: used()
        Keys.onEnterPressed: used()
        border.width: activeFocus ? 2 : 0
        border.color: Theme.primary
        Primitives.Squircle { anchors.fill: parent; radius: wide.radius; color: Qt.alpha(Theme.on_secondary_container, hit.pressed ? 0.1 : hit.containsMouse ? 0.08 : 0); Behavior on color { ColorAnimation { duration: 150; easing.type: Easing.BezierSpline; easing.bezierCurve: Vars.customStandard } } }
        SymbolIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; text: wide.icon; size: 22; color: Theme.on_secondary_container }
        Primitives.QsText { x: 52; anchors.verticalCenter: parent.verticalCenter; text: wide.text; font.pixelSize: 14; setWeight: 600; color: Theme.on_secondary_container }
        MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); wide.used() } }
    }

    // what's scrolled out under the edges of a page fades there instead of being sliced
    component Edges: Item {
        required property Flickable of
        anchors.fill: of
        Rectangle { width: parent.width; height: 28; opacity: Math.min(1, parent.of.contentY / 28); gradient: Gradient { GradientStop { position: 0; color: root.color } GradientStop { position: 1; color: Qt.alpha(root.color, 0) } } }
        Rectangle { width: parent.width; height: 28; anchors.bottom: parent.bottom; opacity: Math.max(0, Math.min(1, (parent.of.contentHeight - parent.of.height - parent.of.contentY) / 28)); gradient: Gradient { GradientStop { position: 0; color: Qt.alpha(root.color, 0) } GradientStop { position: 1; color: root.color } } }
    }

    Component {
        id: stylePage
        Item {
        Edges { of: flick; z: 1 }
        Flickable {
            id: flick
            anchors.fill: parent
            clip: true
            contentHeight: body.height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                width: flick.width
                spacing: 16
                Few { title: "Theme"; options: [["light", "Light"], ["dark", "Dark"]]; value: Theme.mode; onPicked: to => Theme.setMode(to) }
                Few { title: "Shell style"; options: [["solid", "Solid"], ["translucent", "Translucent"], ["liquid", "Glass"]]; value: Shared.shellStyle; onPicked: to => Shared.setStyle(to) }
                Few { title: "Widget style"; options: [["solid", "Solid"], ["translucent", "Translucent"], ["liquid", "Glass"]]; value: Shared.widgetStyle; onPicked: to => Shared.set("widgetStyle", to) }
                Primitives.QsText { leftPadding: 12; text: "Presets"; font.pixelSize: 14; setWeight: 700; color: Theme.on_surface }
                Wide { icon: "bookmark_add"; text: "Save this look"; onUsed: Looks.save() }
                Wide { visible: Looks.before; icon: "history"; text: "Back to the look before"; onUsed: Looks.undo() }
                Column {
                    Repeater {
                        model: Looks.presets
                        Pick {
                            required property var modelData
                            width: body.width
                            height: Math.round((width - 6) * 9 / 16) + 46
                            look: modelData
                            name: modelData.name || "Preset"
                            onUsed: Looks.apply(modelData)
                            Primitives.IconButton {
                                anchors { right: parent.right; bottom: parent.bottom; margins: 7 }
                                size: 32; iconSize: 18
                                icon: "delete"
                                Accessible.name: "Delete " + parent.name
                                onClicked: Looks.remove(parent.modelData)
                            }
                        }
                    }
                }
            }
        }
        }
    }
}
