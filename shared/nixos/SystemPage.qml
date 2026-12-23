import QtQuick
import QtQuick.Layouts
import "settings"

// Build & update: build the config (now, at the next boot, or only until a restart), bring every
// flake input up to date, and what the flake is.
Page {
    id: page
    note: "Your NixOS config, " + (info.flake || "~/Nixos") + ": what you change in this app goes into it. Build it to make the changes real."
    readonly property var info: app.info

    function ago(t) {
        if (!t) return ""
        const d = Math.floor((Date.now() / 1000 - t) / 86400)
        return d <= 0 ? "today" : d === 1 ? "yesterday" : d < 60 ? d + " days ago" : Math.round(d / 30) + " months ago"
    }

    // ── how this computer is: the version, the build it runs, how full /nix is ──
    Rectangle {
        Layout.fillWidth: true
        Layout.bottomMargin: 8
        implicitHeight: hero.implicitHeight + 48
        radius: Look.cornerExtraLarge
        color: Colors.primary_container
        RowLayout {
            id: hero
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 24
            Cookie { size: 104; icon: "ac_unit"; spinning: app.busy; Layout.alignment: Qt.AlignTop }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Txt { role: "headlineMedium"; color: Colors.on_primary_container; text: "NixOS " + (page.info.version || "").split(".").slice(0, 2).join(".") }
                Txt {
                    Layout.fillWidth: true
                    role: "bodyLarge"
                    wrapMode: Text.Wrap
                    color: Colors.on_primary_container
                    text: page.info.generation ? "Generation " + page.info.generation + ", built " + page.ago(page.info.built) + "  ·  " + page.info.host : ""
                }
                Txt {
                    Layout.fillWidth: true
                    role: "bodyMedium"
                    wrapMode: Text.Wrap
                    color: Colors.on_primary_container
                    opacity: 0.8
                    text: app.busy ? "Working on it…" : app.pending.length ? app.pending.length + (app.pending.length === 1 ? " change waits" : " changes wait") + " for a rebuild" : "Running what your config says"
                }
                // how full the disk /nix is on (builds need room): M3E's linear progress, 4 px
                // thick, the used part in primary, a 4 px gap, the secondary-container track and
                // its 4 px stop dot (error past 90 %)
                Item {
                    id: disk
                    readonly property real used: page.info.disk ? page.info.disk.used / page.info.disk.total : 0
                    readonly property color ink: used > 0.9 ? Colors.error : Colors.primary
                    visible: !!page.info.disk
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    implicitHeight: 4
                    Rectangle { width: Math.max(4, parent.width * disk.used - 2); height: 4; radius: 2; color: disk.ink }
                    Rectangle { x: parent.width * disk.used + 2; width: Math.max(0, parent.width - x); height: 4; radius: 2; color: Colors.secondary_container }
                    Rectangle { x: parent.width - 4; width: 4; height: 4; radius: 2; color: disk.ink }
                }
                Txt {
                    visible: !!page.info.disk
                    role: "labelMedium"
                    color: Colors.on_primary_container
                    text: page.info.disk ? Math.round(page.info.disk.used / 1e9) + " of " + Math.round(page.info.disk.total / 1e9) + " GB used on the disk with /nix" : ""
                }
            }
        }
    }

    Heading { text: "Build" }
    ListRow {
        icon: "edit_note"
        label: app.pending.length ? app.pending.length + (app.pending.length === 1 ? " change" : " changes") + " made here, not built yet" : "Nothing changed here since the app opened"
        help: app.pending.length ? app.pending.join(" · ") : (page.info.changed && page.info.changed.length
            ? page.info.changed.length + " file" + (page.info.changed.length === 1 ? "" : "s") + " in the flake changed since your last commit: " + page.info.changed.slice(0, 4).join(", ")
            : "")
    }
    ListRow {
        icon: "rocket_launch"
        label: "Rebuild now"
        help: "Builds your config and switches to it straight away (nixos-rebuild switch)"
        Button {
            text: "Rebuild"
            enabled: !app.busy
            onClicked: app.start("switch", "", "Rebuild now", "Builds your config and switches to it straight away. If the build fails, nothing changes.")
        }
    }
    ListRow {
        icon: "restart_alt"
        label: "Use it from the next start"
        help: "Builds it and makes it what the computer starts with, without touching what runs now"
        Button {
            variant: "tonal"
            text: "Build for next boot"
            enabled: !app.busy
            onClicked: app.start("boot", "", "Build for next boot", "Builds your config and makes it the one the computer starts with. What runs now stays as it is.")
        }
    }
    ListRow {
        icon: "science"
        label: "Temporary rebuild"
        help: "Switches to it now, but restarting brings back what you had (nixos-rebuild test)"
        Button {
            variant: "outlined"
            text: "Try it"
            enabled: !app.busy
            onClicked: app.start("test", "", "Temporary rebuild", "Switches to your config now without making it the boot default: restarting brings back what you had.")
        }
    }

    Heading { text: "Update" }
    ListRow {
        icon: "update"
        label: "Update everything"
        help: "Brings every input below (nixpkgs, Home Manager, …) to its newest version. Build afterwards to install the updates; until then nothing changes."
        Button {
            variant: "tonal"
            text: "Update"
            enabled: !app.busy
            onClicked: app.start("update", "", "Updating the flake's inputs", "", code => {
                if (code === 0) { app.changed("updated the inputs"); app.say("Updated. Rebuild to install the new versions.", "ok") }
            })
        }
    }
    Repeater {
        model: page.info.inputs || []
        ListRow {
            required property var modelData
            icon: modelData.type === "path" ? "folder" : "cloud_download"
            label: modelData.name
            help: modelData.type === "path" ? "a folder on this computer: built as it is every time" : "updated " + page.ago(modelData.updated)
        }
    }

    Heading { text: "This computer" }
    ListRow { icon: "computer"; label: "Configuration"; help: (page.info.flake || "") + "#" + (page.info.host || "") }
    ListRow {
        icon: "history"
        label: "Running generation " + (page.info.generation || "…")
        help: "Every build is kept as a generation: go back to one on the Generations page"
        clickable: true
        onClicked: app.place = "generations"
    }
}
