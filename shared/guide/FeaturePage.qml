import QtQuick
import QtQuick.Layouts
import "settings"
import "facts.js" as Facts

// A feature: its picture, its sentence, Try it, the keys it has now, where its settings are, the
// files behind it, and what's like it. Everything but the sentence is looked up.
Page {
    id: page
    property var f
    readonly property var keys: f ? (f.keys || []).map(k => app.keyOf[k]).filter(k => !!k) : []
    readonly property string needs: f ? app.missing(f) : ""
    readonly property var needed: app.index.shells.find(s => s.id === needs) || null
    // "shells/settings/Reduce motion" → "All shells → Reduce motion"
    function placeName(where) {
        const parts = where.split("/"), p = app.index.places.find(x => x.id === parts[0])
        const tab = p && p.tabs.length > 1 && parts[1] && parts[1] !== "settings" ? p.tabs.find(t => t.id === parts[1]) : null
        return [p ? p.label : parts[0], tab ? tab.label : "", parts.slice(2).join("/")].filter(s => s).join(" → ")
    }

    Txt { visible: !page.f; Layout.margins: 16; role: "bodyLarge"; text: "That feature isn't in the guide."; color: Colors.on_surface_variant }

    Picture {
        visible: !!page.f && has
        f: page.f || ({ id: "", icon: "" })
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(480, width * 0.5625)
        Layout.bottomMargin: 16
        topRadius: Look.cornerExtraLarge
        bottomRadius: Look.cornerExtraLarge
    }
    Flow {
        visible: !!page.f
        Layout.fillWidth: true
        Layout.leftMargin: 16
        spacing: 8
        Repeater {
            model: !page.f ? [] : app.everywhere(page.f) ? ["Every shell"] : Facts.shellNames(app.index, page.f.shells)
            Chip { required property string modelData; clickable: false; text: modelData }
        }
    }
    Txt {
        visible: !!page.f
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyLarge"
        wrapMode: Text.Wrap
        text: page.f ? page.f.say : ""
    }
    Flow {
        visible: !!page.f && !!page.f.open
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        spacing: 8
        Button { visible: !!page.f && !!page.f.open && page.needs === ""; icon: "play_arrow"; text: "Try it"; onClicked: app.tryIt(page.f) }
        Button { visible: !!page.needed && !page.needed.rework; variant: "tonal"; icon: "swap_horiz"; text: (app.live.shell ? "Switch to " : "Start ") + (page.needed ? page.needed.name : "") + " to try it"; onClicked: app.switchTo(page.needs) }
    }

    Heading { visible: page.keys.length > 0; text: "Shortcuts" }
    Repeater {
        model: page.keys
        ListRow {
            required property var modelData
            icon: "keyboard"
            label: modelData.description
            help: modelData.conflicts.length ? "Clashes with another shortcut" : !modelData.active ? "Only while that layout is on" : ""
            helpColor: modelData.conflicts.length ? Colors.error : Colors.on_surface_variant
            clickable: true
            Accessible.description: Facts.chips(modelData).join(" ")
            onClicked: app.settingsAt("shortcuts/settings/" + modelData.description)
            KeyChips { anchors.verticalCenter: parent.verticalCenter; keys: Facts.chips(parent.parent.modelData) }
        }
    }
    Heading { visible: !!page.f && !!page.f.settings; text: "Settings" }
    ListRow {
        visible: !!page.f && !!page.f.settings
        icon: "tune"
        label: page.f && page.f.settings ? page.placeName(page.f.settings) : ""
        clickable: true
        onClicked: app.settingsAt(page.f.settings)
        SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: "open_in_new"; size: 20; color: Colors.on_surface_variant }
    }
    Heading { visible: !!page.f && page.f.files.length > 0; text: "How it's made" }
    Repeater {
        model: page.f ? page.f.files : []
        ListRow {
            required property string modelData
            icon: /\.\w+$/.test(modelData) ? "code" : "folder"
            label: modelData
            clickable: true
            onClicked: app.edit(modelData)
        }
    }
    Heading { visible: also.count > 0; text: "See also" }
    Repeater {
        id: also
        model: page.f ? (page.f.see || []).map(id => app.featureOf[id]).filter(x => !!x) : []
        ListRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.name
            help: modelData.say
            clickable: true
            onClicked: app.open({ feature: modelData.id })
        }
    }
}
