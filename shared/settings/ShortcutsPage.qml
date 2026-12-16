import QtQuick
import QtQuick.Layouts
import Quickshell
import "keycapture.js" as KeyCapture

// Shortcuts: every keybind of hypr/modules/keybinds.lua (omniformis hypr binds), in its groups,
// as the keys it takes, with what it clashes with. Click one and press the new keys: it is
// written (omniformis hypr set) and Hyprland reloads. While you record, Hyprland runs no
// shortcut (it is switched to the empty omniformis_capture submap, hypr/modules/binds.lua), so
// the old one doesn't fire. Esc keeps the old keys; Backspace takes them away (the shortcut is
// off). A shortcut with a number in it ({n}) keeps its numbers: record the modifiers and any key.
Item {
    id: page
    property string query: ""
    // the omniformis launcher (shell.qml's `omni`)
    property string omni: ""
    signal failed(string text)

    property var variables: ({})
    CommandSettings {
        id: src
        listArgs: ["sh", "-c", page.omni, "sh", "hypr", "binds", "--json"]
        parse: j => { page.variables = j.variables || {}; return (j.binds || []).map(b => Object.assign({ id: b.key, value: b.combo }, b)) }
        setArgs: (id, v) => ["sh", "-c", page.omni, "sh", "hypr", "set", id, v]
        unavailable: "Couldn't read the shortcuts (omniformis hypr binds)"
        onFailed: t => page.failed(t)
    }
    function descriptionOf(key) { const b = src.items.find(i => i.id === key); return b ? b.description : key }

    readonly property var shown: {
        const q = query.trim().toLowerCase()
        return q ? src.items.filter(i => (i.description + " " + i.category + " " + i.value + " " + (i.resolved || []).join(" ")).toLowerCase().indexOf(q) >= 0) : src.items
    }
    readonly property var groups: {
        const out = []
        for (const i of shown) if (out.indexOf(i.category) < 0) out.push(i.category)
        return out
    }

    // the keys of a combination, one chip each: a modifier variable as what it holds, a number
    // placeholder as 1–9
    function chips(combo) {
        return KeyCapture.tokens(combo).map(t => {
            if (KeyCapture.isPlaceholder(t)) return "1–9"
            const m = t.match(/^\$\{?([A-Za-z0-9_]+)\}?$/)
            const v = m ? page.variables[m[1]] : undefined
            return KeyCapture.label(v !== undefined ? (KeyCapture.canonicalModifier(v) || String(v)) : t)
        })
    }

    // ── recording ──
    property string recording: ""
    property var held: []
    function record(key) {
        if (recording !== "") stop()
        recording = key
        held = []
        if (!src.dry) Quickshell.execDetached(["sh", "-c",
            "hyprctl dispatch 'hl.dsp.submap(\"omniformis_capture\")' >/dev/null 2>&1; "
            // (a watchdog: back to the normal shortcuts even if this app dies mid-recording)
            + "( sleep 90; [ \"$(hyprctl submap 2>/dev/null)\" = omniformis_capture ] && hyprctl dispatch 'hl.dsp.submap(\"reset\")' >/dev/null 2>&1 ) >/dev/null 2>&1 &"])
        catcher.forceActiveFocus()
    }
    function stop() {
        if (recording === "") return
        recording = ""
        held = []
        if (!src.dry) Quickshell.execDetached(["sh", "-c",
            "[ \"$(hyprctl submap 2>/dev/null)\" = omniformis_capture ] && hyprctl dispatch 'hl.dsp.submap(\"reset\")' >/dev/null 2>&1; true"])
    }
    onVisibleChanged: if (!visible) stop()
    Component.onDestruction: stop()

    Item {
        id: catcher
        Keys.onPressed: e => {
            if (page.recording === "") return
            e.accepted = true
            if (KeyCapture.modifierOfKey(e.key) !== "") { page.held = KeyCapture.modifiersFrom(e.modifiers); return }
            const key = page.recording, mods = KeyCapture.modifiersFrom(e.modifiers)
            if (e.key === Qt.Key_Escape && mods.length === 0) { page.stop(); return }
            if (e.key === Qt.Key_Backspace && mods.length === 0) { page.stop(); src.set(key, ""); return }
            const name = KeyCapture.keyName(e)
            if (name === "") return
            const old = src.items.find(i => i.id === key)
            const number = old ? KeyCapture.tokens(old.value).find(KeyCapture.isPlaceholder) : undefined
            page.stop()
            src.set(key, KeyCapture.buildCombo(mods, number || name, true, page.variables))
        }
        Keys.onReleased: e => { if (page.recording !== "") page.held = KeyCapture.modifiersFrom(e.modifiers) }
    }

    Txt {
        visible: src.error !== "" || (!page.shown.length && src.items.length > 0)
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 520)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        role: "bodyLarge"
        text: src.error || "Nothing here matches “" + page.query + "”"
        color: src.error ? Colors.error : Colors.on_surface_variant
    }

    Skeleton { anchors.fill: parent; visible: src.error === "" && src.loading && !src.items.length }

    Flickable {
        id: scroll
        visible: src.error === "" && page.shown.length > 0
        anchors.fill: parent
        contentHeight: col.implicitHeight + 24
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        ColumnLayout {
            id: col
            width: Math.min(scroll.width, 880)
            x: (scroll.width - width) / 2
            spacing: 0

            Txt {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.bottomMargin: 8
                role: "bodyMedium"
                wrapMode: Text.Wrap
                text: "hypr/modules/keybinds.lua, through omniformis. Click a shortcut and press the new keys: Esc keeps the old ones, Backspace turns it off. Hyprland reloads with each change."
                color: Colors.on_surface_variant
            }

            Repeater {
                model: page.groups
                ColumnLayout {
                    id: group
                    required property string modelData
                    Layout.fillWidth: true
                    spacing: 0
                    Txt {
                        Layout.fillWidth: true
                        Layout.leftMargin: 16
                        Layout.topMargin: 16
                        Layout.bottomMargin: 4
                        role: "titleSmall"
                        text: group.modelData
                        color: Colors.primary
                    }
                    Repeater {
                        model: page.shown.filter(i => i.category === group.modelData)
                        // one shortcut: an M3 list item (56 / 72 px), its keys at the end
                        Item {
                            id: row
                            required property var modelData
                            readonly property var it: modelData
                            readonly property bool live: page.recording === it.id
                            readonly property string note: live ? "Press the new keys   ·   Esc keeps the old ones   ·   Backspace turns it off"
                                : it.error ? it.error
                                : it.conflicts && it.conflicts.length ? "Clashes with: " + it.conflicts.map(page.descriptionOf).join(", ")
                                : !it.active ? "Only while that layout is on" : ""
                            Layout.fillWidth: true
                            implicitHeight: Math.max(note.visible ? 72 : 56, words.implicitHeight + 16)
                            opacity: it.active || live ? 1 : 0.6
                            readonly property bool listRow: true   // the line above the next row (Divider.qml)

                            Rectangle {
                                anchors.fill: parent
                                radius: Look.cornerLarge
                                color: row.live ? Colors.secondary_container : Colors.on_surface
                                opacity: row.live ? 1 : press.pressed ? Look.pressed : press.containsMouse ? Look.hover : 0
                            }
                            MouseArea {
                                id: press
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.live ? page.stop() : page.record(row.it.id)
                            }

                            Column {
                                id: words
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - keys.width - 32
                                Txt { width: parent.width; role: "bodyLarge"; text: row.it.description; elide: Text.ElideRight; color: row.live ? Colors.on_secondary_container : Colors.on_surface }
                                Txt {
                                    id: note
                                    visible: text !== ""
                                    width: parent.width
                                    role: "bodyMedium"
                                    elide: Text.ElideRight
                                    text: row.note
                                    color: !row.live && (row.it.error || (row.it.conflicts && row.it.conflicts.length)) ? Colors.error
                                        : row.live ? Colors.on_secondary_container : Colors.on_surface_variant
                                }
                            }

                            // the keys: one chip each (while recording, the modifiers held so far)
                            Row {
                                id: keys
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Repeater {
                                    model: row.live ? page.held.concat(["…"]) : row.it.value === "" ? ["Off"] : page.chips(row.it.value)
                                    Rectangle {
                                        required property string modelData
                                        height: 28
                                        width: Math.max(28, key.implicitWidth + 16)
                                        radius: Look.cornerSmall
                                        color: row.live ? Colors.surface : Colors.surface_container_high
                                        border.width: 1
                                        border.color: Colors.outline_variant
                                        Txt { id: key; anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData; color: Colors.on_surface }
                                    }
                                }
                            }
                            Divider {}
                        }
                    }
                }
            }
        }
    }
}
