import QtQuick
import QtQuick.Layouts
import "settings"
import "facts.js" as Facts

// Every shortcut, in keybinds.lua's own groups, as `omniformis hypr binds` works it out: the keys
// your modifiers and layout give it, and what it clashes with. Clicking one opens Settings →
// Shortcuts on it, to change it.
Page {
    id: page
    readonly property string filter: ["works", "clash"].indexOf(app.tabs.keys) >= 0 ? app.tabs.keys : "all"
    function works(k) { return k.active && k.resolved.length > 0 && (!k.shells.length || !app.live.shell || k.shells.indexOf(app.live.shell) >= 0) }
    readonly property var clashing: app.index.keys.filter(k => k.conflicts.length > 0)
    readonly property var shown: filter === "works" ? app.index.keys.filter(works) : filter === "clash" ? clashing : app.index.keys
    readonly property var groups: shown.map(k => k.category).filter((c, i, all) => all.indexOf(c) === i)
    readonly property var shell: app.index.shells.find(s => s.id === app.live.shell) || null
    onFilterChanged: toTop()

    header: Flow {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.bottomMargin: 12
        spacing: 8
        Chip { text: "All  ·  " + app.index.keys.length; selected: page.filter === "all"; onClicked: app.pickTab("all") }
        Chip { text: page.shell ? "Works in " + page.shell.name + " now" : "Works now"; selected: page.filter === "works"; onClicked: app.pickTab("works") }
        Chip { visible: page.clashing.length > 0; text: "Clashes  ·  " + page.clashing.length; selected: page.filter === "clash"; onClicked: app.pickTab("clash") }
    }

    Txt {
        visible: page.shown.length === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyLarge"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: app.index.omniformis ? "No shortcuts here." : "The shortcuts are read with omniformis, which isn't installed or is an old version. The README's installation has it."
    }
    Repeater {
        model: page.groups
        ColumnLayout {
            id: group
            required property string modelData
            Layout.fillWidth: true
            spacing: 2
            Heading { text: group.modelData }
            Repeater {
                model: page.shown.filter(k => k.category === group.modelData)
                ListRow {
                    required property var modelData
                    readonly property var k: modelData
                    label: k.description
                    help: k.error ? k.error
                        : k.conflicts.length ? "Clashes with: " + k.conflicts.map(c => app.keyOf[c] ? app.keyOf[c].description : c).join(", ")
                        : !k.active ? "Only while that layout is on"
                        : k.shells.length ? "Only in " + Facts.where(app.index, k.shells) : ""
                    helpColor: k.error || k.conflicts.length ? Colors.error : Colors.on_surface_variant
                    opacity: k.active ? 1 : 0.6
                    clickable: true
                    Accessible.description: Facts.chips(k).join(" ") + ". " + help
                    onClicked: app.settingsAt("shortcuts/settings/" + k.description)
                    KeyChips { anchors.verticalCenter: parent.verticalCenter; keys: Facts.chips(parent.parent.k) }
                }
            }
        }
    }
}
