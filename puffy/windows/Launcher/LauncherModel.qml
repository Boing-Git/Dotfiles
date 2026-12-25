import QtQuick
import Quickshell
import Quickshell.Io
import "../.."
import "../../theme"

// The launcher's rows (filteredModel) for what is typed (filterText): the apps, or a tool's (/web,
// /ask, /run, /emoji, /clipboard, = sums, ./ files; / alone lists them). Launcher.qml shows them
// as cards and does what they say
Item {
    id: rootModel

    // A row: its name and a line about it, what Enter runs (commandStr, JSON; "INTERNAL:…" is
    // Launcher.launch()'s) and its picture: a symbol (iconName), an app's icon, an emoji (glyph) or
    // a picture file. `face`: what its card says before it's turned over, where the picture is the
    // same on every row; `words`: a row that is its words (an answer), turned over from the start;
    // `key`: what stays the same while the words change (else its name)
    function row(name, comment, command, iconName, more) {
        return Object.assign({ key: name, name: name, comment: comment, commandStr: JSON.stringify(command),
            workingDirectory: Quickshell.env("HOME"), icon: "", iconName: iconName, glyph: "", picture: "",
            face: "", words: false, danger: false, clipId: "", fullLine: "" }, more);
    }

    property string filterText: ""
    property var emojiModel: []
    property var fileModel: []
    property var clipboardModel: []

    property alias cliphistProcRunning: cliphistProc.running

    function refreshClipboard() {
        cliphistProc.running = true;
    }

    Process {
        id: emojiLoader
        command: ["cat", Qt.resolvedUrl("../../scripts/emojis.txt").toString().replace(/^file:\/\//, "")]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.length > 0) {
                    var lines = this.text.split("\n");
                    var arr = [];
                    for (var i = 0; i < lines.length; i++) {
                        var line = lines[i].trim();
                        if (line.length > 0) {
                            var firstSpace = line.indexOf(" ");
                            var glyph = line;
                            if (firstSpace !== -1) {
                                glyph = line.substring(0, firstSpace);
                            } else {
                                glyph = line;
                            }

                            arr.push(rootModel.row(line.substring(glyph.length).trim() || glyph, "Enter copies it", ["wl-copy", glyph], "", { key: glyph, glyph: glyph }));
                        }
                    }
                    rootModel.emojiModel = arr;
                }
            }
        }
    }

    Process {
        id: fileFinderProc
        command: ["bash", "-c", "find ~/ -maxdepth 3 -type f -o -type d | grep -v '/\\.'"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                var arr = [];
                for (var i = 0; i < lines.length; i++) {
                    var path = lines[i].trim();
                    if (path.length > 0 && path !== Quickshell.env("HOME") && path !== Quickshell.env("HOME") + "/") {
                        var name = path.substring(path.lastIndexOf('/') + 1);
                        var isDir = (path.indexOf('.') === -1 || path.lastIndexOf('.') < path.lastIndexOf('/'));
                        arr.push(rootModel.row(name, path.replace(Quickshell.env("HOME"), "~"), ["xdg-open", path], isDir ? "folder" : "description", { key: path, face: name }));
                    }
                }
                rootModel.fileModel = arr;
            }
        }
    }

    Process {
        id: cliphistProc
        command: ["bash", "-c", "mkdir -p /tmp/qs_clip && cliphist list | head -n 100 | while IFS=$'\t' read -r id snippet; do if [[ \"$snippet\" == *\"[[ binary data\"* ]]; then if [ ! -f \"/tmp/qs_clip/clip_$id.img\" ]; then cliphist decode \"$id\" > \"/tmp/qs_clip/clip_$id.img\"; fi; fi; echo -e \"$id\\t$snippet\"; done"]
        running: false
        stdout: StdioCollector {
            onStreamFinished: {
                var lines = this.text.split("\n");
                var arr = [];
                for (var i = 0; i < lines.length; i++) {
                    var line = lines[i];
                    if (line.trim().length > 0) {
                        var tabIndex = line.indexOf("\t");
                        if (tabIndex !== -1) {
                            var id = line.substring(0, tabIndex);
                            var snippet = line.substring(tabIndex + 1);

                            var isImage = snippet.startsWith("[[ binary data") && (snippet.indexOf("png") !== -1 || snippet.indexOf("jpeg") !== -1 || snippet.indexOf("jpg") !== -1 || snippet.indexOf("webp") !== -1 || snippet.indexOf("bmp") !== -1);

                            var isFileUri = snippet.startsWith("file://");
                            var isUriImage = false;
                            var cleanPath = "";
                            if (isFileUri) {
                                cleanPath = snippet.replace("file://", "").split(" ")[0].split("\n")[0].trim();
                                try {
                                    cleanPath = decodeURIComponent(cleanPath);
                                } catch (e) {}
                                var ext = cleanPath.substring(cleanPath.lastIndexOf('.')).toLowerCase();
                                if (ext === ".png" || ext === ".jpg" || ext === ".jpeg" || ext === ".webp" || ext === ".gif") {
                                    isUriImage = true;
                                }
                            }

                            var clipImgPath = "";
                            if (isImage)
                                clipImgPath = "/tmp/qs_clip/clip_" + id + ".img";
                            else if (isUriImage)
                                clipImgPath = cleanPath;

                            var dispName = snippet;
                            if (isImage)
                                dispName = "Copied Image (" + id + ")";
                            else if (isFileUri)
                                dispName = "File: " + cleanPath.substring(cleanPath.lastIndexOf('/') + 1);

                            arr.push(rootModel.row(dispName, "Enter copies it again  \u00b7  Delete forgets it", ["bash", "-c", "cliphist decode " + id + " | wl-copy"], clipImgPath === "" ? "content_copy" : "",
                                { key: "clip " + id, picture: clipImgPath, face: clipImgPath === "" ? dispName : "", clipId: id, fullLine: line }));
                        }
                    }
                }
                rootModel.clipboardModel = arr;
            }
        }
    }

    function clearClipboard() {
        cliphistWipeProc.running = true;
    }

    function deleteClipboardItem(id, fullLine) {
        // the line goes in as an argument, never as code: a copied "$(…)" must not run when it's deleted
        cliphistDeleteProc.command = ["bash", "-c", "printf '%s\\n' \"$1\" | cliphist delete", "_", fullLine];
        cliphistDeleteProc.running = true;
    }

    Process {
        id: cliphistWipeProc
        command: ["cliphist", "wipe"]
        running: false
        onRunningChanged: {
            if (!running) {
                // Refresh clipboard
                cliphistProc.running = true;
            }
        }
    }

    Process {
        id: cliphistDeleteProc
        command: []
        running: false
        onRunningChanged: {
            if (!running) {
                // Refresh clipboard
                cliphistProc.running = true;
            }
        }
    }

    // The DesktopEntries -> plain-object conversion (icon string building, command fallback,
    // JSON.stringify) was previously redone from scratch on every keystroke, which is the app
    // list's only genuinely expensive step. It now only reruns when the installed apps actually
    // change, so a keystroke only has to fuzzy-match against an already-built array.
    property var baseApps: []

    function rebuildBaseApps() {
        var out = [];
        if (typeof DesktopEntries !== "undefined" && DesktopEntries.applications) {
            var appsSource = DesktopEntries.applications.values;
            if (appsSource) {
                for (var k = 0; k < appsSource.length; k++) {
                    var rApp = appsSource[k];
                    if (!rApp)
                        continue;

                    var execCmd = rApp.command || [];
                    var iconStr = rApp.icon || "";

                    if (iconStr !== "" && iconStr.indexOf("/") !== 0) {
                        iconStr = "?fallback=" + iconStr;
                    }

                    var finalCommand = Array.isArray(execCmd) && execCmd.length > 0 ? execCmd : ["bash", "-c", "gtk-launch " + (rApp.id || "")];
                    out.push(rootModel.row(rApp.name || "Unknown", rApp.comment || rApp.genericName || "", finalCommand, "",
                        { icon: iconStr || "application-x-executable", workingDirectory: rApp.workingDirectory || Quickshell.env("HOME") }));
                }
            }
        }
        rootModel.baseApps = out;
    }

    Connections {
        target: (typeof DesktopEntries !== "undefined" && DesktopEntries.applications) ? DesktopEntries.applications : null
        function onValuesChanged() { rootModel.rebuildBaseApps(); }
    }

    property alias filteredModel: dynamicModel

    ListModel {
        id: dynamicModel
    }

    // Runs the diff as soon as the UI thread is next idle instead of after a fixed delay, so
    // results keep up even while typing continuously, and Qt.callLater coalesces a burst of
    // keystrokes into a single update instead of running once per key.
    function scheduleSync() {
        Qt.callLater(rootModel.runSync);
    }

    // the row to open on: the first, but never the one that forgets the whole clipboard
    property int start: 0
    // the rows for something typed anew (not the same ones changed: a clip gone, an answer come)
    signal newResults()
    property string _shownFor: ""

    function runSync() {
        const wanted = {};
        const rows = computeTargetArray().filter(r => !wanted[r.key] && (wanted[r.key] = true));
        const before = dynamicModel.count;
        for (let i = before - 1; i >= 0; i--)
            if (!wanted[dynamicModel.get(i).key])
                dynamicModel.remove(i);

        // each into its place: moved there, changed where it stands, or new. Its card stays the same
        // one, so it glides instead of being built again
        const keys = [];
        for (let i = 0; i < dynamicModel.count; i++)
            keys.push(dynamicModel.get(i).key);
        rows.forEach((r, i) => {
            const at = keys.indexOf(r.key, i);
            if (at < 0) {
                dynamicModel.insert(i, r);
                keys.splice(i, 0, r.key);
                return;
            }
            if (at > i) {
                dynamicModel.move(at, i, 1);
                keys.splice(i, 0, keys.splice(at, 1)[0]);
            }
            const old = dynamicModel.get(i);
            if (["name", "comment", "commandStr", "iconName"].some(k => old[k] !== r[k]))
                dynamicModel.set(i, r);
        });

        start = rows.length > 1 && rows[0].danger ? 1 : 0;
        if (filterText !== _shownFor || before === 0) {
            _shownFor = filterText;
            newResults();
        }
    }

    // the best matches for `words` first, at most 200: cards are walked one by one, and past that
    // another letter finds it sooner
    function best(rows, words) {
        if (words === "")
            return rows.slice(0, 200);
        return rows.map((r, i) => ({ row: r, i: i, score: Vars.fuzzyMatchScore(words, r.name) })).filter(x => x.score > 0)
            .sort((a, b) => b.score - a.score || a.i - b.i).slice(0, 200).map(x => x.row);
    }

    // ── /ask ── the local AI (../scripts/parts/ask.py) in the launcher's own rows:
    // "/ask bigger gaps", Enter on the question asks; the steps it did and its answer come in as
    // rows; a step that asks first (log out, restart, shut down) adds Yes and No rows.
    // Settings → All shells turns it off.
    property string askQuestion: ""
    property var askSteps: []
    property string askAnswer: ""
    property var askConfirm: null
    property bool askBusy: false
    // an answer came (ok), or an error: Puffy shows it (Launcher.qml)
    signal answered(bool ok)
    readonly property string askScript: Quickshell.shellDir + "/../scripts/dotfiles"
    function ask(question) {
        var q = question.trim();
        if (q === "" || askBusy)
            return;
        askQuestion = q;
        askSteps = [];
        askAnswer = "";
        askConfirm = null;
        askBusy = true;
        asker.command = ["python3", askScript, "ask", q];
        asker.running = true;
    }
    function askConfirmed(yes) {
        var c = askConfirm;
        askConfirm = null;
        if (!yes || !c) {
            askAnswer = "Okay, I didn't.";
            return;
        }
        askBusy = true;
        asker.command = ["python3", askScript, "ask", "--yes", c.name, JSON.stringify(c.args)];
        asker.running = true;
    }
    Process {
        id: asker
        // one JSON line per event (assistant.py's docstring)
        stdout: SplitParser {
            onRead: line => {
                var e;
                try { e = JSON.parse(line); } catch (err) { return; }
                if (e.type === "tool")
                    // (with its arguments: rows named the same are one)
                    rootModel.askSteps = rootModel.askSteps.concat([{ ok: e.ok, name: e.name.replace(/_/g, " ").replace(/^./, c => c.toUpperCase())
                        + (e.args && Object.keys(e.args).length ? " · " + Object.values(e.args).join(" ") : "") + (e.ok ? "" : ": " + e.result) }]);
                else if (e.type === "answer" || e.type === "error") {
                    rootModel.askAnswer = e.text;
                    rootModel.answered(e.type === "answer");
                }
                else if (e.type === "confirm")
                    rootModel.askConfirm = e;
            }
        }
        onExited: rootModel.askBusy = false
    }
    // opening /ask wakes the model (assistant.py --warm) with a "Puffy is waking up…" row meanwhile;
    // again only once the last wake is older than Ollama keeps it (15 min)
    property bool askWaking: false
    property real askWokeAt: 0
    function askWake() {
        if (askWaking || Date.now() - askWokeAt < 10 * 60 * 1000)
            return;
        askWaking = true;
        waker.running = true;
    }
    Process {
        id: waker
        command: ["python3", rootModel.askScript, "ask", "--warm"]
        stdout: SplitParser {
            onRead: line => {
                var e;
                try { e = JSON.parse(line); } catch (err) { return; }
                if (e.type === "ready") rootModel.askWokeAt = Date.now();
                else if (e.type === "error") rootModel.askAnswer = e.text;
            }
        }
        onExited: rootModel.askWaking = false
    }
    onAskWakingChanged: scheduleSync()
    onAskStepsChanged: scheduleSync()
    onAskAnswerChanged: scheduleSync()
    onAskConfirmChanged: scheduleSync()
    onAskBusyChanged: scheduleSync()
    function askRows(question) {
        const say = (key, name, comment, command, iconName) => row(name, comment, command, iconName, { key: "ask " + key, words: true });
        const nothing = ["INTERNAL:NOOP"];
        if (Vars.assistant === false)
            return [say("off", "Ask the AI is off", "Settings \u2192 All shells turns it on", nothing, "block")];
        var rows = [];
        if (question !== "" && (question !== askQuestion || (!askBusy && askAnswer === "" && askSteps.length === 0)))
            rows.push(say("question", question, "Enter asks Puffy", ["INTERNAL:ASK", question], "auto_awesome"));
        if (question === askQuestion || question === "") {
            if (askConfirm) {
                rows.push(say("yes", "Yes: " + askConfirm.question, "", ["INTERNAL:ASK_YES"], "check"));
                rows.push(say("no", "No", "", ["INTERNAL:ASK_NO"], "close"));
            }
            if (askAnswer !== "")
                rows.push(say("answer", askAnswer, "", nothing, "auto_awesome"));
            if (askBusy)
                rows.push(say("busy", "Thinking\u2026", "", nothing, "hourglass_top"));
            else if (askWaking)
                rows.push(say("hint", "Puffy is waking up\u2026", "", nothing, "hourglass_top"));
            for (var i = 0; i < askSteps.length; i++)
                rows.push(say(askSteps[i].name, askSteps[i].name, "", nothing, askSteps[i].ok ? "check_circle" : "error"));
        }
        if (rows.length === 0)
            rows.push(say("hint", "Ask Puffy anything", "Or for a change: \u201cmake the gaps bigger\u201d, then Enter", nothing, "auto_awesome"));
        return rows;
    }

    // ── /run ── automations (scripts/parts/automate.py: steps kept in
    // ~/.config/automations): a row per automation, Enter runs it; how far a run has got comes
    // in as rows. One run at a time
    property var automations: []
    property string runId: ""
    property string runDoing: ""
    property string runEnded: ""
    readonly property string automateScript: Quickshell.shellDir + "/../scripts/dotfiles"
    Process {
        id: automationLister
        command: ["python3", rootModel.automateScript, "automate", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { rootModel.automations = JSON.parse(text); } catch (e) {} } }
    }
    function runAutomation(id) {
        if (runId !== "")
            return;
        runId = id;
        runDoing = "Starting";
        runEnded = "";
        // in a session of its own: a run outlives Puffy restarting (it carries on unheard)
        automationRunner.command = ["setsid", "-w", "python3", automateScript, "automate", "run", id];
        automationRunner.running = true;
    }
    Process {
        id: automationRunner
        stdout: SplitParser {
            onRead: line => {
                try {
                    var e = JSON.parse(line);
                    if (e.doing !== undefined) rootModel.runDoing = "Step " + e.step + " of " + e.of + ": " + e.doing;
                    else if (e.done !== undefined) rootModel.runEnded = e.done ? "Done: " + e.name : (e.error || "It stopped");
                } catch (err) {}
            }
        }
        onExited: {
            if (rootModel.runEnded === "") rootModel.runEnded = "It stopped";
            rootModel.runId = "";
        }
    }
    onAutomationsChanged: scheduleSync()
    onRunDoingChanged: scheduleSync()
    onRunEndedChanged: scheduleSync()
    onRunIdChanged: scheduleSync()
    function runRows(words) {
        const nothing = ["INTERNAL:NOOP"];
        if (Vars.automations === false)
            return [row("Automations are off", "Settings \u2192 All shells turns them on", nothing, "block", { words: true })];
        var rows = [];
        if (runId !== "")
            rows.push(row(runDoing, "", nothing, "hourglass_top", { key: "run", words: true }));
        else if (runEnded !== "")
            rows.push(row(runEnded, "", nothing, runEnded.indexOf("Done") === 0 ? "check_circle" : "error", { key: "run", words: true }));
        for (var i = 0; i < automations.length; i++) {
            var a = automations[i];
            if (words === "" || Vars.fuzzyMatch(words, a.name))
                rows.push(row(a.name, a.steps + (a.steps === 1 ? " step" : " steps") + "  \u00b7  Enter runs it", ["INTERNAL:RUN", a.id], a.icon || "bolt", { key: "automation " + a.id }));
        }
        // always last: how to make one (Enter starts the question for the AI)
        var none = automations.length === 0;
        rows.push(row(none ? "No automations yet" : "New automation",
            Vars.assistant !== false ? "Tell Puffy: \u201cmake an automation that\u2026\u201d" : "Make a file in ~/.config/automations, or turn on Ask the AI in Settings \u2192 All shells",
            Vars.assistant !== false ? ["INTERNAL:TYPE", "/ask make an automation that "] : nothing, "add", { key: "new automation", words: none }));
        return rows;
    }

    // (and opening /ask wakes the model; opening /run reads the automations again)
    onFilterTextChanged: {
        scheduleSync();
        if (filterText.startsWith("/ask"))
            askWake();
        if (filterText === "/run" || filterText === "/run ")
            automationLister.running = true;
    }
    onBaseAppsChanged: scheduleSync()
    onEmojiModelChanged: scheduleSync()
    onFileModelChanged: scheduleSync()
    onClipboardModelChanged: scheduleSync()
    Component.onCompleted: {
        rebuildBaseApps();
        scheduleSync();
    }

    function computeTargetArray() {
        const typed = rootModel.filterText.trim(), text = typed.toLowerCase();

        if (text.startsWith("=")) {
            const sum = text.substring(1).trim();
            let result;
            // only sums: anything else (2x3, 2^3) gets no answer rather than a wrong one
            if (/^[0-9+\-*/().%\s]+$/.test(sum))
                try { result = eval(sum); } catch (e) {}
            const answer = typeof result === "number" && isFinite(result) ? result.toString() : "";
            return [answer !== "" ? row(answer, "Enter copies it", ["wl-copy", answer], "calculate", { key: "sum", words: true })
                : row(sum || "Type a sum", sum ? "Not a whole sum yet: numbers and + \u2212 * / ( )" : "12*4, (3+4)/2, 100/7", ["INTERNAL:NOOP"], "calculate", { key: "sum", words: true })];
        }

        if (text.startsWith("/")) {
            const query = text.substring(1).trim();
            // what's said to a tool, as typed (the rest here is in small letters)
            const said = tool => typed.substring(1).trim().substring(tool.length).trim();
            if (query.startsWith("web")) {
                const words = said("web");
                return [row(words === "" ? "Search the web" : words, words === "" ? "Type what to look for" : "Enter asks Google, in your browser",
                    words === "" ? ["INTERNAL:NOOP"] : ["xdg-open", "https://www.google.com/search?q=" + encodeURIComponent(words)], "travel_explore", { key: "web", words: true })];
            }
            if (query.startsWith("run"))
                return runRows(said("run").toLowerCase());
            if (query.startsWith("ask"))
                return askRows(said("ask"));
            if (query.startsWith("emoji"))
                return best(emojiModel, said("emoji"));
            if (query.startsWith("clipboard")) {
                const words = said("clipboard");
                if (words !== "" || clipboardModel.length === 0)
                    return best(clipboardModel, words);
                return [row("Clear Clipboard History", "Forgets everything you copied", ["INTERNAL:CLEAR_CLIPBOARD"], "delete", { danger: true })].concat(clipboardModel);
            }

            // the tools: all, or those whose /word starts with what's typed, then those whose name has it
            const part = query.startsWith("tools") ? said("tools").toLowerCase() : query;
            const tools = [
                row("Ask Puffy", "/ask  \u00b7  A question, or a change like \u201cbigger gaps\u201d", ["INTERNAL:TYPE", "/ask "], "auto_awesome"),
                row("Automations", "/run  \u00b7  Steps you keep, run in one go", ["INTERNAL:TYPE", "/run "], "bolt"),
                row("Settings", "Puffy\u2019s, the desktop\u2019s and every shell\u2019s", ["INTERNAL:SETTINGS"], "settings"),
                row("Clipboard Manager", "/clipboard  \u00b7  What you copied before", ["INTERNAL:TYPE", "/clipboard "], "content_paste"),
                row("Emoji Picker", "/emoji  \u00b7  Find one by a word, Enter copies it", ["INTERNAL:TYPE", "/emoji "], "emoji_emotions"),
                row("Calculator", "=  \u00b7  A sum: =12*4", ["INTERNAL:TYPE", "="], "calculate"),
                row("Search the Web", "/web  \u00b7  Google, in your browser", ["INTERNAL:TYPE", "/web "], "travel_explore")
            ];
            const own = t => t.comment.startsWith("/" + part);
            return part === "" ? tools : tools.filter(own).concat(tools.filter(t => !own(t) && t.name.toLowerCase().includes(part)));
        }

        // ./ finds files
        if (text.indexOf("./") !== -1)
            return best(fileModel, text.replace(/\.\//g, "").trim());

        // Built once in rebuildBaseApps() and kept up to date via the DesktopEntries connection,
        // instead of being rebuilt (with JSON.stringify per app) on every keystroke.
        return text === "" ? baseApps : best(baseApps, text);
    }
}
