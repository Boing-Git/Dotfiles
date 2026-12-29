import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// The volume and the brightness when they change: the bar in small, at the bottom of the screen. The slider,
// the symbol on its cookie (a click on it mutes) and the level, coming up one after another, and gone a moment
// after the last change. Nothing shows while the bar is open: it has them itself.
//
// The volume shows by itself (PipeWire says when it changes); the brightness through the keys' commands, as in
// every shell (a monitor over DDC can't say when it was changed):
//   qs ipc call volume up | down | mute | open | toggle | close
//   qs ipc call brightness up | down | set 40 | open | toggle | close
PanelWindow {
    id: osd
    property bool busy: false

    anchors { bottom: true; left: true; right: true }
    implicitHeight: 260
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "spotlight-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: !a.gone || !b.gone || !c.gone
    mask: Region { x: row.x; y: osd.out ? row.y - 10 : 0; width: osd.out ? row.width : 0; height: osd.out ? row.height + 20 : 0 }

    readonly property int hold: 1400
    readonly property real step: 0.05

    property string kind: "volume"
    property bool out: false
    readonly property bool sound: kind === "volume"
    readonly property real level: sound ? Items.level : Items.bright
    readonly property bool muted: sound && Items.muted

    function press(k) { if (busy) return; kind = k; out = true; hide.restart() }
    function close() { out = false; hide.stop() }
    onBusyChanged: if (busy) close()
    Timer { id: hide; interval: osd.hold; onTriggered: if (mouse.containsMouse || mouse.pressed || dot.containsMouse) restart(); else osd.out = false }

    // a change PipeWire reports: not the first ones as the shell starts, nor the echo of one made here
    property bool armed: false
    Timer { interval: 1500; running: true; onTriggered: osd.armed = true }
    Timer { id: own; interval: 400 }
    Connections {
        target: Items
        function onLevelChanged() { osd.heard() }
        function onMutedChanged() { osd.heard() }
        function onSinkChanged() { own.restart() }
    }
    function heard() { if (armed && !own.running && !mouse.pressed) press("volume") }

    function set(v) { own.restart(); v = Math.max(0, Math.min(1, v)); if (sound) Items.setVolume(v); else Items.setBrightness(v) }
    function by(k, d) {
        kind = k
        const v = Math.max(0, Math.min(1, Math.round((level + d * step) * 100) / 100))
        Sounds.tick()
        set(v)
        press(k)
    }
    function mute() { own.restart(); Items.toggleMute(); press("volume") }

    IpcHandler {
        target: "volume"
        function up(): void { osd.by("volume", 1) }
        function down(): void { osd.by("volume", -1) }
        function mute(): void { osd.mute() }
        function open(): void { osd.press("volume") }
        function toggle(): void { if (osd.out && osd.sound) osd.close(); else osd.press("volume") }
        function close(): void { osd.close() }
    }
    IpcHandler {
        target: "brightness"
        function up(): void { osd.by("brightness", 1) }
        function down(): void { osd.by("brightness", -1) }
        function set(percent: int): void { osd.kind = "brightness"; osd.set(percent / 100); osd.press("brightness") }
        function open(): void { osd.press("brightness") }
        function toggle(): void { if (osd.out && !osd.sound) osd.close(); else osd.press("brightness") }
        function close(): void { osd.close() }
    }

    Item {
        id: row
        readonly property real high: 56
        width: 384; height: high
        x: (osd.width - width) / 2
        y: osd.height - high - 72
        Piece {
            id: a
            slot: 0; here: osd.out; away: 180
            width: 260; height: row.high
            radii: [28, 8, 8, 28]
            Level { id: gauge; anchors.fill: parent; outer: 28; inner: 8; handle: 6; over: 7; iconSize: 22; value: osd.level; muted: osd.muted; held: mouse.pressed; icon: osd.sound ? Items.volumeIcon : "brightness_6" }
            MouseArea {
                id: mouse
                anchors.fill: parent
                anchors.margins: -gauge.over
                hoverEnabled: true
                preventStealing: true
                cursorShape: Qt.SizeHorCursor
                onPressed: m => osd.set(gauge.at(m.x - gauge.over))
                onPositionChanged: m => { if (pressed) osd.set(gauge.at(m.x - gauge.over)) }
                onReleased: hide.restart()
                onWheel: wheel => osd.by(osd.kind, wheel.angleDelta.y > 0 ? 1 : -1)
            }
        }
        Piece {
            id: b
            slot: 1; here: osd.out; away: 180
            x: 262; width: 56; height: row.high
            radii: dot.pressed ? [18, 18, 18, 18] : [8, 8, 8, 8]
            color: Colors.primary_container
            Cookie { anchors.centerIn: parent; width: 40; height: 40; kind: osd.sound ? "Setting" : "App"; color: osd.muted ? Colors.outline : Colors.primary; turning: osd.out }
            SymbolIcon { anchors.centerIn: parent; text: osd.sound ? Items.volumeIcon : "brightness_6"; size: 22; filled: true; color: osd.muted ? Colors.surface : Colors.on_primary }
            MouseArea { id: dot; anchors.fill: parent; hoverEnabled: true; enabled: osd.sound; cursorShape: Qt.PointingHandCursor; onClicked: { Sounds.play("tap"); osd.mute() } }
        }
        Piece {
            id: c
            slot: 2; here: osd.out; away: 180
            x: 320; width: 64; height: row.high
            radii: [8, 28, 28, 8]
            color: Colors.secondary_container
            SmoothText { anchors.centerIn: parent; anchors.horizontalCenterOffset: -2; text: osd.muted ? "Mute" : Math.round(osd.level * 100) + "%"; font.pixelSize: 15; font.weight: 800; font.features: ({ tnum: 1 }); color: Colors.on_secondary_container }
        }
    }
}
