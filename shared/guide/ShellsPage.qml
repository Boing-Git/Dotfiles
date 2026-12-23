import QtQuick
import QtQuick.Layouts
import "settings"

// The shells, a tab each, and what's in all of them: the idea, Switch to it, and its features
Page {
    id: page
    readonly property var tabList: app.shells.map(s => ({ id: s.id, label: s.name })).concat([{ id: "every", label: "Every shell" }])
    readonly property string tab: tabList.some(t => t.id === app.tabs.shells) ? app.tabs.shells : app.live.shell && app.shells.length ? app.live.shell : tabList[0].id
    readonly property var shell: app.index.shells.find(s => s.id === tab) || null
    onTabChanged: toTop()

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
        text: page.shell ? page.shell.say + "." : "What works the same whichever shell runs, and the desktop round them."
    }
    Cards {
        features: page.tab === "every" ? app.features.filter(f => f.kind !== "app" && app.everywhere(f))
                                       : app.features.filter(f => f.kind !== "app" && !app.everywhere(f) && f.shells.indexOf(page.tab) >= 0)
        Layout.bottomMargin: 16
    }
}
