import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"

// The shells, a tab each, what's in all of them, and what only some can do: the idea, Switch to it,
// and its features
Page {
    id: page
    readonly property var tabList: app.shells.map(s => ({ id: s.id, label: s.name })).concat([{ id: "every", label: "Every shell" }, { id: "some", label: "Not in every shell" }])
    readonly property string tab: tabList.some(t => t.id === app.tabs.shells) ? app.tabs.shells : app.live.shell && app.shells.length ? app.live.shell : tabList[0].id
    readonly property var shell: app.index.shells.find(s => s.id === tab) || null
    onTabChanged: toTop()

    // what a shell can do that another can't (differences.json)
    property var some: []
    FileView {
        path: Quickshell.shellDir + "/differences.json"
        blockLoading: true
        onLoaded: page.some = JSON.parse(text())
    }
    // those with nothing for it: the running shell first, then the least common
    readonly property var gaps: some.slice().sort((a, b) => (app.live.shell in a.in) - (app.live.shell in b.in) || Object.keys(a.in).length - Object.keys(b.in).length)

    header: Tabs { Layout.fillWidth: true; Layout.bottomMargin: 12; model: page.tabList; current: page.tab; onPicked: id => app.pickTab(id) }

    ListRow {
        visible: !!page.shell
        icon: page.shell ? page.shell.icon : ""
        iconFilled: true
        readonly property bool runs: !!page.shell && page.shell.id === app.live.shell
        label: !page.shell ? "" : page.shell.name + (runs ? "  ·  running" : page.shell.rework ? "  ·  being reworked" : "")
        help: page.shell ? page.shell.folder + "/" : ""
        Button { visible: !!page.shell; anchors.verticalCenter: parent.verticalCenter; variant: "text"; text: "Settings"; onClicked: app.settingsAt(page.shell.id) }
        Button { visible: !!page.shell && !parent.parent.runs && !page.shell.rework; anchors.verticalCenter: parent.verticalCenter; variant: "tonal"; text: app.live.shell ? "Switch to it" : "Start it"; onClicked: app.switchTo(page.shell.id) }
    }
    Txt {
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyLarge"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: page.shell ? page.shell.say + "." : page.tab === "some" ? page.some.length + " things one or two of the shells can do and the others can't" + (app.live.shell ? ". What " + app.index.shells.find(s => s.id === app.live.shell).name + " is missing comes first." : ".") : "What works the same whichever shell runs, and the desktop round them."
    }
    Repeater {
        model: page.tab === "some" ? page.gaps : []
        ListRow {
            id: gap
            required property var modelData
            readonly property var has: app.index.shells.filter(s => s.id in modelData.in)
            icon: modelData.icon
            label: modelData.name
            help: has.map(s => s.name + ": " + modelData.in[s.id].how).join("  ·  ")
            // a chip for each shell, ticked where it's there
            Repeater {
                model: app.index.shells
                Rectangle {
                    id: mark
                    required property var modelData
                    readonly property bool on: modelData.id in gap.modelData.in
                    anchors.verticalCenter: parent.verticalCenter
                    width: said.implicitWidth + (on ? 38 : 24)
                    height: 32
                    radius: Look.chip
                    color: on ? Colors.secondary_container : "transparent"
                    border.width: on ? 0 : 1
                    border.color: Colors.outline_variant
                    Accessible.name: modelData.name + (on ? " has it" : " doesn't have it")
                    Icon { visible: mark.on; x: 8; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 18; color: Colors.on_secondary_container }
                    Txt { id: said; x: mark.on ? 28 : 12; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: mark.on ? Colors.on_secondary_container : Look.alpha(Colors.on_surface, Look.disabled); text: mark.modelData.name }
                }
            }
        }
    }
    Cards {
        visible: page.tab !== "some"
        features: page.tab === "some" ? [] : page.tab === "every" ? app.features.filter(f => f.kind !== "app" && app.everywhere(f))
                                       : app.features.filter(f => f.kind !== "app" && !app.everywhere(f) && f.shells.indexOf(page.tab) >= 0)
        Layout.bottomMargin: 16
    }
}
