import QtQuick
import Quickshell
import "dial-e/primitive" as P
import "dial-e/controlcenter" as CC
import "dial-e/lock" as Lock
import "schema.js" as S
import "dial-e/primitive/m3shapes.js" as M3

// Dial-E's settings, from its own singletons (dial-e links to its folder), so they change here
// whichever shell runs: Prefs (primitive/Prefs.qml) and Advanced (every plain setting of its settings
// files; the screenshot tool's are every shell's: CommonSettings.qml). Each is saved in its own file,
// which a running Dial-E watches.
Item {
    id: src
    readonly property bool dry: Quickshell.env("MOTION_DRY") === "1"
    readonly property string error: ""
    readonly property bool loading: false
    signal failed(string text)

    // Advanced takes its values from live copies of the settings files: one of each here (the
    // sizes only feed their worked-out values, which aren't settings)
    CC.ControlCenterSettings { dialSize: 400 }
    CC.MediaSettings { liveSize: 400; sweepDeg: 90 }
    CC.ArrangeSettings {}
    CC.ReaderSettings { liveSize: 400; sweepDeg: 90 }
    Lock.LockSettings {}

    readonly property var items: {
        P.Advanced.revision
        const shapes = Object.keys(M3.paths)
        const advanced = [].concat(...P.Advanced.files.filter(f => f.type !== "ScreenshotSettings").map(f => S.advancedItems(P.Advanced, f, "Advanced · " + f.label, shapes)))
        // listJson reads every value, so this follows each change; Screen time and the screen AI's
        // model are every shell's, on the All shells page
        // each group with presets: save it as it is now as one of your own (Prefs.savePreset)
        const dial = S.dialItems(JSON.parse(P.Prefs._ipc.listJson())).filter(i => i.id !== "screenTime" && i.id !== "screenAiClaude")
        const saves = []
        for (const it of dial) if (/^preset[A-Z]/.test(it.id))
            saves.push({ id: "presetSave/" + it.id.slice(6), group: it.group, label: "Save as a preset", type: "text", value: "",
                         hint: "Its name, then Enter", help: "Type a name: this group as it is now becomes a preset of your own, a choice in Preset above (the same name replaces it)." })
        return dial.concat(saves, advanced)
    }

    function set(id, v) {
        if (dry) { console.info("settings (dry): dial-e " + id + " = " + v); return }
        const r = id.indexOf("advanced/") === 0 ? S.setAdvanced(P.Advanced, id, v)
            : id.indexOf("presetSave/") === 0 ? P.Prefs.savePreset(id.slice(11), v)
            : P.Prefs.set(id, v)
        if (r) failed(r)
    }
}
