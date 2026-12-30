import QtQuick
import QtQuick.Layouts
import Quickshell

// Presets of the whole look, for every shell (../Looks.qml, scripts/parts/presets.py): saved under a name,
// put back with a click. The desktop's menu and its edit mode have the same ones.
Page {
    id: page
    signal failed(string text)
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    note: "The whole look under one name: the wallpaper and its colours, the shells' and the widgets' style, the widgets and where they are, each shell's own settings and how the windows look. Whichever shell runs, a preset is for all of them."
    Connections { target: Looks; function onFailed(text) { page.failed(text) } }
    function act(verb, p) {
        if (dry) { console.info("settings (dry): preset " + verb + " " + (p ? p.name || p : "")); return }
        Looks[verb](p)
    }

    ListRow {
        icon: "bookmark_add"
        label: "Save the look as it is now"
        help: "A name you have already is saved over"
        under: RowLayout {
            Layout.fillWidth: true
            spacing: 16
            TextField { id: name; Layout.preferredWidth: 280; label: "Name"; onSubmitted: save.clicked() }
            Button { id: save; text: "Save"; variant: "filled"; enabled: !Looks.busy; onClicked: { page.act("save", name.typed.trim()); name.clear() } }
        }
    }
    ListRow {
        visible: Looks.before
        icon: "history"
        label: "Back to the look before"
        help: "How it all was before the last preset"
        clickable: !Looks.busy
        onClicked: page.act("undo")
        SymbolIcon { text: "undo"; size: 24; color: Colors.on_surface_variant }
    }

    Heading { text: "Your presets" }
    GridLayout {
        id: all
        Layout.fillWidth: true
        columns: page.width < 640 ? 1 : 2
        columnSpacing: 8
        rowSpacing: 8
        Repeater {
            model: Looks.presets
            // one of them: the desktop it makes (LookPreview.qml); a click puts it on
            Item {
                id: one
                required property var modelData
                // (from the page, not the grid: that is as wide as these make it, and would never get narrower)
                Layout.preferredWidth: (Math.min(page.width, 880) - all.columnSpacing * (all.columns - 1)) / all.columns
                implicitHeight: shot.height + 72
                enabled: !Looks.busy
                activeFocusOnTab: true
                function use() { page.act("apply", modelData) }
                Keys.onReturnPressed: use()
                Keys.onEnterPressed: use()
                Keys.onSpacePressed: use()
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name || "Preset"
                Accessible.onPressAction: use()
                Rectangle {
                    anchors.fill: parent
                    radius: Look.cornerExtraLarge
                    color: Qt.tint(Colors.surface_container, Look.alpha(Colors.on_surface, hit.pressed ? Look.pressed : one.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0))
                    Behavior on color { ColorAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                }
                FocusRing { shown: one.activeFocus; anchors.margins: 0; radius: Look.cornerExtraLarge }
                LookPreview { id: shot; x: 8; y: 8; width: parent.width - 16; height: implicitHeight; radius: Look.cornerExtraLarge - 8; look: one.modelData }
                MouseArea { id: hit; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); one.use() } }
                Column {
                    anchors { left: parent.left; leftMargin: 20; right: bin.left; rightMargin: 8; verticalCenter: bin.verticalCenter }
                    Txt { width: parent.width; role: "titleMedium"; text: one.modelData.name || "Preset"; elide: Text.ElideRight }
                    Txt { width: parent.width; role: "bodySmall"; text: [one.modelData.timestamp, one.modelData.layout ? "" : "without widgets"].filter(x => x).join("   ·   "); elide: Text.ElideRight; color: Colors.on_surface_variant }
                }
                IconButton { id: bin; anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 12 } icon: "delete"; tip: "Delete it"; onClicked: page.act("remove", one.modelData) }
            }
        }
    }
    Txt {
        visible: Looks.presets.length === 0
        Layout.leftMargin: 16
        role: "bodyMedium"
        text: "None saved yet"
        color: Colors.on_surface_variant
    }
}
