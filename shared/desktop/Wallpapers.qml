pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// The picture that is really on each screen, for what draws it again (GlassScene). awww notes it in its
// cache as it shows one, scripts/wallpaper's drawing of it too (an effect, or the whole picture on a screen
// of another shape), so a new one is known however it was set.
//   Wallpapers.shown["DP-1"]   its path (undefined: not known)
Singleton {
    id: root
    property var shown: ({})
    property string folder: ""
    property bool wanted: false     // something other than the glass wants to know

    // (awww keeps a folder per version of itself: the one written last)
    function look() { if (folder === "") finder.running = true }     // (or something looks at it once)
    Process {
        id: finder
        running: Vars.glass || Vars.widgetGlass || root.wanted
        command: ["sh", "-c", 'ls -td "${XDG_CACHE_HOME:-$HOME/.cache}"/awww/*/ 2>/dev/null | head -n1']
        stdout: StdioCollector { onStreamFinished: root.folder = text.trim() }
    }
    Variants {
        model: root.folder === "" ? [] : Quickshell.screens
        FileView {
            required property var modelData
            path: root.folder + modelData.name
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: {
                const path = text().split("\0").pop();   // (after the crop and the filter)
                if (path.startsWith("/"))
                    root.shown = Object.assign({}, root.shown, { [modelData.name]: path });
            }
        }
    }
}
