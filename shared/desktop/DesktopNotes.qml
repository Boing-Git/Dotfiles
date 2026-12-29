pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Widgets/cards.js" as Sums

// What the desktop's to-do list and water card hold, in $XDG_STATE_HOME/dotfiles-notes.json: the same in every shell.
Singleton {
    readonly property var todo: store.todo           // [{ text, done }]
    readonly property var water: store.water         // { "2026-12-28": 5 }
    function add(text) { const t = text.trim(); if (t !== "") store.todo = store.todo.concat([{ text: t, done: false }]) }
    function tick(i) { store.todo = store.todo.map((t, n) => n === i ? { text: t.text, done: !t.done } : t) }
    function clear() { store.todo = store.todo.filter(t => !t.done) }
    function drink(by) { store.water = Sums.drink(store.water, new Date(), by) }
    FileView {
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/dotfiles-notes.json"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        JsonAdapter {
            id: store
            property var todo: []
            property var water: ({})
        }
    }
}
