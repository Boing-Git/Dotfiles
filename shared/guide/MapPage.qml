import QtQuick
import QtQuick.Layouts
import "settings"

// Where every setting is: the Settings app's places, their groups, and each setting with its help.
// Clicking one opens Settings on it.
Page {
    id: page
    note: app.allSettings.length + " settings, where the Settings app keeps them. Click one to open it there, or type to search for it."
    readonly property var groups: app.index.places.map(p => p.group).filter((g, i, all) => all.indexOf(g) === i)

    Repeater {
        model: page.groups
        ColumnLayout {
            id: section
            required property string modelData
            Layout.fillWidth: true
            spacing: 2
            Heading { text: section.modelData }
            Repeater {
                model: app.index.places.filter(p => p.group === section.modelData)
                Branch {
                    id: place
                    required property var modelData
                    readonly property var mine: app.allSettings.filter(s => s.at === modelData.id)
                    icon: modelData.icon
                    label: modelData.label
                    count: mine.length
                    onFollow: app.settingsAt(modelData.id)       // (no list of settings: its page as it is)
                    inside: ColumnLayout {
                        spacing: 2
                        Repeater {
                            model: place.mine.map(s => s.group).filter((g, i, all) => all.indexOf(g) === i)
                            Branch {
                                id: grp
                                required property string modelData
                                readonly property var mine: place.mine.filter(s => s.group === modelData)
                                depth: 1
                                label: modelData
                                count: mine.length
                                inside: ColumnLayout {
                                    spacing: 2
                                    Repeater {
                                        model: grp.mine
                                        ListRow {
                                            required property var modelData
                                            Layout.leftMargin: 48
                                            label: modelData.label
                                            help: modelData.help
                                            clickable: true
                                            onClicked: app.settingsAt(modelData.link)
                                            SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: "open_in_new"; size: 20; color: Colors.on_surface_variant }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
