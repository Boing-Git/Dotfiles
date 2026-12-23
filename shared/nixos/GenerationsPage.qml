import QtQuick
import QtQuick.Layouts
import Quickshell.Io
import "settings"

// Generations: every build NixOS kept, newest first. See what changed from the one before, switch
// back to one, or clean the old ones out (their files, and their entries in the boot menu).
Page {
    id: page
    note: "Each build is a generation, and the boot menu lists them: an older one is always there to go back to."
    property var gens: []
    property string error: ""
    property int keep: 5
    property int diffOf: 0
    property var diff: []
    property bool diffing: false

    Process {
        id: list
        running: true
        command: ["nixos-rebuild", "list-generations", "--json"]
        stdout: StdioCollector {
            onStreamFinished: { try { page.gens = JSON.parse(text); page.error = "" } catch (e) { page.error = "Couldn't list the generations (nixos-rebuild list-generations)" } }
        }
    }
    Connections { target: app; function onRevisionChanged() { list.running = true } }

    function showDiff(g) {
        if (diffOf === g) { diffOf = 0; return }
        const older = gens.filter(x => x.generation < g).map(x => x.generation)
        if (!older.length) { app.say("It's the oldest one kept: nothing to compare it with.", "note"); return }
        diffOf = g
        diff = []
        diffing = true
        app.call(["diff", String(Math.max.apply(null, older)), String(g)], j => {
            if (page.diffOf !== g) return
            page.diffing = false
            if (j.error) { app.say(j.error, "error"); page.diffOf = 0 } else page.diff = j
        })
    }

    Txt { visible: page.error !== ""; Layout.fillWidth: true; Layout.margins: 16; role: "bodyMedium"; color: Colors.error; text: page.error }
    Button { visible: page.error !== ""; variant: "tonal"; icon: "refresh"; text: "Try again"; onClicked: list.running = true }

    Heading { visible: page.error === ""; text: "Clean up" }
    ListRow {
        visible: page.error === ""
        icon: "cleaning_services"
        label: "Keep the newest " + page.keep
        help: Math.max(0, page.gens.length - page.keep) + " of " + page.gens.length + " go, with every file only they used, and their boot menu entries"
        ButtonGroup {
            model: [{ id: "3", label: "3" }, { id: "5", label: "5" }, { id: "10", label: "10" }]
            current: String(page.keep)
            onPicked: id => page.keep = Number(id)
        }
        Button {
            variant: "tonal"
            text: "Clean up"
            enabled: !app.busy && page.gens.length > page.keep
            onClicked: app.start("clean", String(page.keep), "Clean up",
                "Deletes all but the newest " + page.keep + " generations, then every file nothing else needs (nix-store --gc), and drops them from the boot menu. You can't go back to the deleted ones.")
        }
    }

    Heading { visible: page.error === ""; text: "Kept  ·  " + page.gens.length }
    Repeater {
        model: page.gens
        ListRow {
            id: gen
            required property var modelData
            readonly property int n: modelData.generation
            // what it is, not a control: the one running, or one to go back to
            icon: modelData.current ? "check_circle" : "history"
            iconFilled: modelData.current
            picked: modelData.current
            label: "Generation " + n + (modelData.current ? "  ·  running" : "")
            help: modelData.date + " · NixOS " + modelData.nixosVersion + " · Linux " + modelData.kernelVersion
            IconButton {
                icon: page.diffOf === gen.n ? "expand_less" : "difference"
                tip: "What changed from the one before"
                onClicked: page.showDiff(gen.n)
            }
            Button {
                visible: !gen.modelData.current
                variant: "outlined"
                text: "Switch to it"
                enabled: !app.busy
                onClicked: app.start("rollback", String(gen.n), "Switch to generation " + gen.n,
                    "Makes generation " + gen.n + " (" + gen.modelData.date + ") the running one and the boot default. Newer ones stay, so you can switch forward again.")
            }
            under: ColumnLayout {
                visible: page.diffOf === gen.n
                Layout.fillWidth: true
                spacing: 0
                Txt {
                    visible: page.diffing || page.diff.length === 0
                    role: "bodyMedium"
                    color: Colors.on_surface_variant
                    text: page.diffing ? "Comparing…" : "No package changed."
                }
                Repeater {
                    model: page.diffOf === gen.n ? page.diff : []
                    Txt {
                        required property var modelData
                        Layout.fillWidth: true
                        role: "bodyMedium"
                        elide: Text.ElideRight
                        text: modelData.name + "  " + modelData.change
                        color: /ε → ∅|→ ∅/.test(modelData.change) ? Colors.error : /∅ →/.test(modelData.change) ? Colors.primary : Colors.on_surface_variant
                    }
                }
            }
        }
    }
}
