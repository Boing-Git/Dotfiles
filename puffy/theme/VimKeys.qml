pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Vim's h j k l (and a s d f, for the left hand) in Puffy's lists and grids, when Hyprland's
// settings have vim keys on (hypr/modules/variables.lua).
//   const way = VimKeys.way(event)     // "left", "down", "up", "right", or "" for any other key
// With "Vim keys stay in place" they're the keys where QWERTY has them, whatever letters the
// keyboard layout puts there (docs/keyboard.md); else the letters.
Singleton {
    id: root
    property bool on: false
    property bool inPlace: true

    // the keys' own numbers on Wayland (Linux's, plus 8): a s d f, then h j k l
    readonly property var places: ({ 38: "left", 39: "down", 40: "up", 41: "right", 43: "left", 44: "down", 45: "up", 46: "right" })
    readonly property var letters: ({ A: "left", S: "down", D: "up", F: "right", H: "left", J: "down", K: "up", L: "right" })

    function way(event) {
        if (!on || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
            return "";
        if (inPlace && event.nativeScanCode > 0)
            return places[event.nativeScanCode] || "";
        return event.key >= Qt.Key_A && event.key <= Qt.Key_Z ? letters[String.fromCharCode(event.key)] || "" : "";
    }

    FileView {
        path: Quickshell.shellDir + "/../hypr/modules/variables.lua"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            const lua = text();
            root.on = /^\s*vimkeys\s*=\s*true/m.test(lua);
            root.inPlace = !/^\s*VimKeysInPlace\s*=\s*false/m.test(lua);
        }
    }
}
