import QtQuick
import Quickshell
import Quickshell.Io
import "../theme"

// The overview for a shell without Puffy's pill: made when it's asked for, in the middle of the screen, and let go once it
// has closed.
//
//   OverviewPopup { id: overview }      overview.toggle(), or: qs ipc call overview toggle
Scope {
    id: popup
    property bool shown: false
    function toggle() {
        shown = !shown
        if (shown) made.active = true
    }
    onShownChanged: Sounds.play(shown ? "open" : "close")
    IpcHandler { target: "overview"; function toggle(): void { popup.toggle() } }

    LazyLoader {
        id: made
        Overview {
            id: view
            centred: true
            // (one turn later, so it grows into place instead of starting there)
            property bool ready: false
            Component.onCompleted: Qt.callLater(() => { view.ready = true })
            visibleState: popup.shown && ready
            onCloseRequested: popup.shown = false
            onBusyChanged: if (!busy && !popup.shown) Qt.callLater(() => { if (!popup.shown) made.active = false })
        }
    }
}
