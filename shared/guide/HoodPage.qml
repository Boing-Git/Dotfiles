import QtQuick
import QtQuick.Layouts
import "settings"
import "facts.js" as Facts

// How it's made: the README's map of the folders, the commands (the list in scripts/dotfiles), what the local
// AI may do (`dotfiles tools list`), your automations, and the docs by their headings.
Page {
    id: page
    readonly property var tabList: [{ id: "folders", label: "Folders" }, { id: "commands", label: "Commands" }, { id: "ai", label: "The AI" },
                                    { id: "automations", label: "Automations" }, { id: "docs", label: "Docs" }]
    readonly property string tab: tabList.some(t => t.id === app.tabs.hood) ? app.tabs.hood : "folders"
    onTabChanged: toTop()
    header: Tabs { Layout.fillWidth: true; Layout.bottomMargin: 12; model: page.tabList; current: page.tab; onPicked: id => app.pickTab(id) }

    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.bottomMargin: 12
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: page.tab === "folders" ? "~/Dotfiles, folder by folder. Click one to open it in " + (app.index.editor || "your editor") + "."
            : page.tab === "commands" ? "Everything is one command: dotfiles, in any terminal. Click one to copy it."
            : page.tab === "ai" ? "What the AI in every shell can do for you, and only this. It runs on this computer (Ollama)."
            : page.tab === "automations" ? (app.live.automations.length ? "Runs of steps you keep in ~/.config/automations." : "None yet. Ask the AI in any shell: “make an automation that opens Steam and Spotify”.")
            : "The README and the other notes in these dotfiles, heading by heading."
    }

    Repeater {
        model: page.tab === "folders" ? app.index.folders : []
        ListRow {
            required property var modelData
            icon: "folder"
            label: modelData.name + "/"
            help: Facts.sentence(Facts.plain(modelData.say))
            clickable: true
            onClicked: app.edit(modelData.name)
        }
    }
    Repeater {
        model: page.tab === "commands" ? app.index.commands : []
        ListRow {
            required property var modelData
            icon: "terminal"
            label: modelData.usage
            help: Facts.sentence(Facts.plain(modelData.say))
            clickable: true
            onClicked: { app.copy(modelData.usage.split(/ [\[|"]/)[0].replace(/\|.*$/, "")) }
        }
    }
    Repeater {
        model: page.tab === "ai" ? app.index.tools : []
        ListRow {
            required property var modelData
            icon: "smart_toy"
            label: Facts.sentence(modelData.name.replace(/_/g, " "))
            help: modelData.say
        }
    }
    Repeater {
        model: page.tab === "automations" ? app.live.automations : []
        ListRow {
            id: auto
            required property var modelData
            icon: modelData.icon || "bolt"
            label: modelData.name
            help: modelData.steps + (modelData.steps === 1 ? " step" : " steps")
            Button { anchors.verticalCenter: parent.verticalCenter; variant: "tonal"; text: "Run"; Accessible.name: "Run " + auto.label; onClicked: app.tell([app.dotfiles + "/scripts/dotfiles", "automate", "run", auto.modelData.id]) }
        }
    }
    Repeater {
        model: page.tab === "docs" ? app.index.docs.map((d, i) => Object.assign({ n: i }, d)).filter((d, i, all) => i === 0 || all[i - 1].file !== d.file) : []
        ColumnLayout {
            id: file
            required property var modelData
            Layout.fillWidth: true
            spacing: 2
            Heading { text: file.modelData.file }
            Repeater {
                model: app.index.docs.map((d, i) => Object.assign({ n: i }, d)).filter(d => d.file === file.modelData.file)
                ListRow {
                    required property var modelData
                    icon: "article"
                    label: modelData.title
                    clickable: true
                    onClicked: app.open({ doc: modelData.n })
                }
            }
        }
    }
}
