import QtQuick
import Quickshell
import Quickshell.Io
import "dial-e" as DialE
import "dial-e/primitive" as P
import "dial-e/controlcenter" as CC
import "dial-e/screenshot" as Shot
import "dial-e/lock" as Lock
import "schema.js" as S

// Dial-E's settings, from its own singletons (dial-e links to its folder), so they change here
// whichever shell runs: Prefs (primitive/Prefs.qml), Presets, and Advanced (every plain setting
// of its settings files). Each is saved in its own file, which a running Dial-E watches.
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
    Shot.ScreenshotSettings {}
    Lock.LockSettings {}

    // the wallpaper on screen, which a running Dial-E's wallpaper dial tells Backdrop: Scheme and
    // Theme from re-colour from it (Prefs.applyTheme), and a preset saved here holds it
    Process {
        running: true
        command: ["awww", "query"]
        stdout: StdioCollector {
            onStreamFinished: { const m = /image: (.+)$/m.exec(text); if (m) P.Backdrop.wallpaper = m[1].trim() }
        }
    }

    readonly property var items: {
        P.Advanced.revision
        const names = DialE.Presets.list.map(p => p.name)
        const presets = [
            { id: "preset/apply", group: "Presets", label: "Apply a preset", type: "choice", value: DialE.Presets.current, options: names, optionLabels: names,
              help: "Puts back everything a preset holds: settings, Advanced, the dials' spots, the wallpaper and its colours, Hyprland's variables. " + DialE.Presets.undoName + " undoes the last one." },
            { id: "preset/save", group: "Presets", label: "Save as a preset", type: "text", value: "",
              help: "Type a name: everything as it is now becomes a preset (the same name replaces it)." }
        ]
        const advanced = []
        for (const f of P.Advanced.files) for (const e of P.Advanced.schema[f.type] || []) {
            const it = { id: "advanced/" + f.type + "/" + e.key, group: "Advanced · " + f.label + " · " + e.section, label: S.pretty(e.key), help: e.help,
                         type: e.kind, value: P.Advanced.valueOf(f.type, e.key), default: P.Advanced.defaultOf(f.type, e.key) }
            advanced.push(e.kind === "number" ? S.ranged(it, P.Advanced.rangeOf(f.type, e.key)) : it)
        }
        // listJson reads every value, so this follows each change; Screen time and the screen AI's
        // model are every shell's, on the All shells page
        return S.dialItems(JSON.parse(P.Prefs._ipc.listJson())).filter(i => i.id !== "screenTime" && i.id !== "screenAiClaude").concat(presets, advanced)
    }

    function set(id, v) {
        if (dry) { console.info("settings (dry): dial-e " + id + " = " + v); return }
        const a = /^advanced\/(\w+)\/(\w+)$/.exec(id)
        const r = a ? (v === P.Advanced.defaultOf(a[1], a[2]) ? P.Advanced.reset(a[1], a[2]) : P.Advanced.set(a[1], a[2], v))
            : id === "preset/apply" ? DialE.Presets.apply(v)
            : id === "preset/save" ? (String(v).trim() ? DialE.Presets.save(String(v).trim()) : "")
            : P.Prefs.set(id, v)
        if (r) failed(r)
    }
}
