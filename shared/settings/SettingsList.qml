import QtQuick
import QtQuick.Layouts

// A page of settings as M3 list items, to the token, in their groups (title small, on surface
// variant). Each setting has one control: a switch for on / off (the whole row flips it),
// a connected button group for up to four choices, a menu for more, a slider for a number with a range,
// a text field for anything else. A setting that has a default and isn't at it gets a "back to
// the default" button. `query` narrows the page to the settings whose name or help match.
//   items: [{ id, label, help, group, type, value, default, options, optionLabels, min, max,
//             step, decimals, unit }]
Item {
    id: page
    property var items: []
    property string error: ""
    property string note: ""
    property string query: ""
    property bool loading: false
    signal changed(string id, var value)

    // the search only shows and hides rows that are made once (making hundreds of rows again on
    // every key was what made it slow): what matches, by id, and the groups with something in them
    // (every page is made at once: only the one on screen searches)
    readonly property var shown: {
        const q = visible ? query.trim().toLowerCase() : ""
        return q ? items.filter(i => (i.label + " " + (i.help || "") + " " + i.id + " " + i.group).toLowerCase().indexOf(q) >= 0) : items
    }
    readonly property var shownIds: {
        const out = {}
        for (const i of shown) out[i.id] = true
        return out
    }
    function groupsOf(list) {
        const out = []
        for (const i of list) if (out.indexOf(i.group) < 0) out.push(i.group)
        return out
    }
    readonly property var groups: groupsOf(shown)
    readonly property var allGroups: groupsOf(items)
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
    function optionLabel(item, v) {
        const i = (item.options || []).indexOf(v)
        return i >= 0 && item.optionLabels && item.optionLabels[i] !== undefined ? item.optionLabels[i] : String(v)
    }
    function show(item, v) {
        if (item.type === "bool") return v ? "on" : "off"
        if (item.type === "choice") return optionLabel(item, v)
        return String(v) + (item.unit ? " " + item.unit : "")
    }

    Txt {
        visible: page.error !== "" || (page.loading && !page.items.length) || (!page.shown.length && page.items.length > 0)
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 520)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        role: "bodyLarge"
        text: page.error || (page.loading && !page.items.length ? "Reading…" : "Nothing here matches “" + page.query + "”")
        color: page.error ? Colors.error : Colors.on_surface_variant
    }

    Flickable {
        id: scroll
        visible: page.error === "" && page.shown.length > 0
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
                visible: page.note !== ""
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.bottomMargin: 8
                role: "bodyMedium"
                wrapMode: Text.Wrap
                text: page.note
                color: Colors.on_surface_variant
            }

            Repeater {
                model: page.allGroups
                ColumnLayout {
                    id: group
                    required property string modelData
                    visible: page.groups.indexOf(modelData) >= 0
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
                        model: page.items.filter(i => i.group === group.modelData)
                        // one setting: an M3 list item, 56 / 72 / 88 px by how much it says
                        Item {
                            id: row
                            required property var modelData
                            readonly property var it: modelData
                            visible: !!page.shownIds[it.id]
                            readonly property bool many: it.type === "choice" && (it.options || []).length > 4
                            readonly property bool grouped: it.type === "choice" && !many
                            readonly property bool sliding: it.type === "number" && it.min !== undefined && it.max !== undefined
                            readonly property bool typed: it.type === "text" || (it.type === "number" && !sliding)
                            readonly property bool atDefault: it.default === undefined || page.same(it.value, it.default)
                            Layout.fillWidth: true
                            implicitHeight: Math.max(text.implicitHeight > 24 ? 72 : 56, text.implicitHeight + 16) + (below.visible ? below.implicitHeight + 12 : 0)

                            // the whole row flips an on / off
                            Rectangle {
                                anchors.fill: parent
                                radius: Look.cornerLarge
                                color: Colors.on_surface
                                opacity: row.it.type === "bool" ? (flip.pressed ? Look.pressed : flip.containsMouse ? Look.hover : 0) : 0
                            }
                            MouseArea {
                                id: flip
                                anchors.fill: parent
                                enabled: row.it.type === "bool"
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.changed(row.it.id, !row.it.value)
                            }

                            Column {
                                id: text
                                x: 16
                                y: 8
                                width: parent.width - x - trailing.width - 16 - (trailing.width ? 16 : 0)
                                Txt { width: parent.width; role: "bodyLarge"; text: row.it.label; elide: Text.ElideRight }
                                Txt {
                                    visible: text !== ""
                                    width: parent.width
                                    role: "bodyMedium"
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                    text: row.it.help || ""
                                    color: Colors.on_surface_variant
                                }
                            }

                            // what sits at the end of the row
                            Row {
                                id: trailing
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                y: Math.max(8, (Math.max(text.implicitHeight + 16, 56) - height) / 2)
                                spacing: 4
                                IconButton {
                                    visible: !row.atDefault
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "restart_alt"
                                    tip: "Back to " + page.show(row.it, row.it.default)
                                    onClicked: page.changed(row.it.id, row.it.default)
                                }
                                Toggle {
                                    visible: row.it.type === "bool"
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: !!row.it.value
                                    onToggled: v => page.changed(row.it.id, v)
                                }
                                // many choices: the value, opening the menu
                                Rectangle {
                                    id: dropdown
                                    visible: row.many
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: ddRow.implicitWidth + 24
                                    height: 40
                                    radius: 20
                                    color: "transparent"
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Colors.primary
                                        opacity: ddHit.pressed ? Look.pressed : ddHit.containsMouse ? Look.hover : 0
                                    }
                                    Row {
                                        id: ddRow
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: page.optionLabel(row.it, row.it.value); color: Colors.primary }
                                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "arrow_drop_down"; size: 20; color: Colors.primary }
                                    }
                                    MouseArea {
                                        id: ddHit
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: menu.open(dropdown, row.it.options, row.it.optionLabels, row.it.value, v => page.changed(row.it.id, v))
                                    }
                                }
                            }

                            // what goes under the words: few choices, a slider, a field
                            Item {
                                id: below
                                visible: row.grouped || row.sliding || row.typed
                                x: 16
                                width: parent.width - 32
                                y: Math.max(text.implicitHeight + 16, 48)
                                implicitHeight: row.grouped ? 40 : row.sliding ? 44 : 56
                                ButtonGroup {
                                    visible: row.grouped
                                    model: row.grouped ? row.it.options.map((o, i) => ({ id: String(o), label: page.optionLabel(row.it, o) })) : []
                                    current: String(row.it.value)
                                    onPicked: id => page.changed(row.it.id, row.it.options.find(o => String(o) === id))
                                }
                                Slide {
                                    visible: row.sliding
                                    width: parent.width
                                    label: ""
                                    value: row.sliding ? +row.it.value : 0
                                    from: row.sliding ? row.it.min : 0
                                    to: row.sliding ? row.it.max : 1
                                    min: row.sliding ? row.it.min : 0
                                    max: row.sliding ? row.it.max : 1
                                    step: row.it.step || 1
                                    decimals: row.it.decimals !== undefined ? row.it.decimals : 0
                                    unit: row.it.unit || ""
                                    onMoved: v => page.changed(row.it.id, v)
                                }
                                TextField {
                                    visible: row.typed
                                    width: Math.min(parent.width, 420)
                                    label: ""
                                    text: String(row.it.value === undefined ? "" : row.it.value)
                                    suffix: row.it.unit || ""
                                    mono: row.it.type === "number"
                                    property bool bad: false
                                    error: bad
                                    supporting: bad ? "A number, please" : ""
                                    onAccepted: t => {
                                        if (row.it.type === "number") {
                                            const n = parseFloat(t)
                                            bad = !isFinite(n)
                                            if (bad) return
                                            if (n !== +row.it.value) page.changed(row.it.id, n)
                                        } else if (t !== String(row.it.value)) page.changed(row.it.id, t)
                                        reset()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    ChoiceMenu { id: menu; anchors.fill: parent }
}
