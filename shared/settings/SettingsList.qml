import QtQuick
import QtQuick.Layouts
import "schema.js" as S
import "pictures.js" as P

// A page of settings as M3 list items, to the token, in their groups (title small, on surface
// variant). Each setting has one control: a switch for on / off (the whole row flips it),
// tiles with a drawing for choices you can see (pictures.js; past eight they fold out of their row), a connected
// button group for up to four others, a menu for more, a slider for a number with a range,
// a text field for anything else. A setting that has a default and isn't at it gets a "back to
// the default" button. `query` narrows the page to the settings with all its words in their name,
// help or group.
//   items: [{ id, label, help, group, type, value, default, options, optionLabels, min, max,
//             step, decimals, unit, percent, helps }]   (percent: 0 to 1, shown as 0 to 100 %; helps: { value: its own
//             words }, in place of help;  type "link": a row that opens or does something, `changed` too; `icon`: its icon)
Item {
    id: page
    property var items: []
    property string error: ""
    property string note: ""
    property string query: ""
    property bool loading: false
    // search results over every page's items: only the best matches get a row, made as you type
    property bool results: false
    readonly property int most: 60
    // the row whose drawings are folded out
    property string unrolled: ""
    signal changed(string id, var value)

    // the search only shows and hides rows that are made once (making hundreds of rows again on
    // every key was what made it slow): what matches, by id, and the groups with something in them
    // (every page is made at once: only the one on screen searches)
    readonly property var matching: {
        const words = visible ? query.trim().toLowerCase().split(/\s+/).filter(w => w) : []
        if (!words.length) return results ? [] : items
        const has = s => words.every(w => s.toLowerCase().indexOf(w) >= 0)
        const hits = items.filter(i => has(i.label + " " + (i.help || "") + " " + i.id + " " + i.group))
        return results ? hits.filter(i => has(i.label)).concat(hits.filter(i => !has(i.label))) : hits
    }
    readonly property var shown: results ? matching.slice(0, most) : matching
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
    // ── what shows ── (schema.js: shelves) searched, everything that matches, whatever it hangs on; else what does something
    // now, the fine tuning behind its group's More row
    readonly property bool flat: results || query.trim() !== ""
    readonly property var shelves: results ? ({}) : S.shelves(items)
    readonly property var mores: {
        const out = {}
        for (const g in shelves) if (shelves[g].back.length) out["more:" + g] = S.moreRow(g, shelves[g], byId)
        return out
    }
    readonly property var inView: {
        if (flat) return shownIds
        const out = {}
        for (const g in shelves) {
            for (const id of shelves[g].front) if (S.applies(byId[id], byId)) out[id] = true
            if (!mores["more:" + g] || mores["more:" + g].empty) continue
            out["more:" + g] = true
            if (Folds.open[mores["more:" + g].key]) for (const id of shelves[g].back) if (S.applies(byId[id], byId)) out[id] = true
        }
        return out
    }
    readonly property var groups: flat ? groupsOf(shown) : Object.keys(shelves).filter(g => inView["more:" + g] || shelves[g].front.some(id => inView[id]))
    // rows are made again only when the settings themselves change (which, in which group), never
    // for a new value: that destroyed a slider while it was dragged. A row reads its item by id.
    readonly property string layout: JSON.stringify(results ? shown.map(i => [i.group, i.id])
        : Object.keys(shelves).reduce((out, g) => out.concat(shelves[g].front.concat(shelves[g].back.length ? ["more:" + g] : [], shelves[g].back).map(id => [g, id])), []))
    readonly property var allGroups: groupsOf(JSON.parse(layout).map(p => ({ group: p[0] })))
    readonly property var byId: {
        const out = {}
        for (const i of items) out[i.id] = i
        return out
    }
    // a setting whose switch (`needs`), or that switch's own, is off; with `needsValue`, one whose
    // choice (`needs`) isn't that (or one of those); or one that says so itself (`off`)
    function isOff(it) { return !!it.off || !S.applies(it, byId) }
    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b) }
    function optionLabel(item, v) {
        const i = (item.options || []).indexOf(v)
        return i >= 0 && item.optionLabels && item.optionLabels[i] !== undefined ? item.optionLabels[i] : String(v)
    }
    function show(item, v) {
        if (item.type === "bool") return v ? "on" : "off"
        if (item.type === "choice") return optionLabel(item, v)
        if (item.percent) return Math.round(v * 100) + " %"
        return String(v) + (item.unit ? " " + item.unit : "")
    }

    Txt {
        visible: page.error !== "" || (!page.shown.length && page.items.length > 0)
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 520)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        role: "bodyLarge"
        text: page.error || (page.query.trim() ? "Nothing here matches “" + page.query + "”" : "Type to search every page at once")
        color: page.error ? Colors.error : Colors.on_surface_variant
    }

    Skeleton { anchors.fill: parent; visible: page.error === "" && page.loading && !page.items.length }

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
            spacing: 2          // between a segmented list's rows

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
                    spacing: 2
                    Heading { text: group.modelData; icon: P.iconOf(group.modelData) }
                    Repeater {
                        model: JSON.parse(page.layout).filter(p => p[0] === group.modelData).map(p => p[1])
                        // one setting: an M3 list item, 56 / 72 / 88 px by how much it says
                        Item {
                            id: row
                            required property string modelData
                            readonly property var it: page.byId[modelData] || page.mores[modelData] || ({ id: modelData, label: "", type: "", group: "" })
                            // it slides open where it belongs, and what's under it moves down with it: the row, then its words
                            readonly property bool there: !!page.inView[modelData]
                            property real reveal: there ? 1 : 0
                            Behavior on reveal { enabled: page.settled && !page.flat && !Shared.reduceMotion; NumberAnimation { duration: Look.slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.slide.bezier } }
                            readonly property real said: Math.max(0, reveal * 2 - 1)
                            visible: reveal > 0
                            clip: reveal < 1 || folds && fold < 1
                            readonly property bool more: it.type === "more"
                            readonly property bool unfolded: more && !!Folds.open[it.key]
                            // drawn: its tiles are there; more than eight unfold under it (and stay while you try them)
                            readonly property string kind: P.has(it) ? P.kindOf(it) : ""
                            readonly property bool pictured: kind !== ""
                            readonly property bool folds: pictured && it.options.length > 8
                            readonly property bool many: folds || it.type === "choice" && !pictured && (it.menu || (it.options || []).length > 4)
                            readonly property bool grouped: it.type === "choice" && !many && !pictured
                            readonly property bool unrolled: folds && page.unrolled === modelData && !off
                            property real fold: unrolled ? 1 : 0
                            Behavior on fold { enabled: !Shared.reduceMotion; NumberAnimation { duration: Look.slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.slide.bezier } }
                            readonly property bool sliding: it.type === "number" && it.min !== undefined && it.max !== undefined
                            readonly property bool typed: it.type === "text" || (it.type === "number" && !sliding)
                            readonly property bool opens: it.type === "link" || more
                            readonly property bool atDefault: it.default === undefined || page.same(it.value, it.default)
                            readonly property bool listRow: true   // (Segment.qml)
                            // `needs`: the switch this setting belongs to; while that's off the row
                            // is greyed out and takes nothing, so nothing seems to do nothing
                            readonly property bool off: page.isOff(it)
                            readonly property string help: (it.helps && it.helps[it.value]) || it.help || ""
                            readonly property real by: it.percent ? 100 : 1      // (what a share is shown times)
                            enabled: !off
                            // M3E's list item: 56 px for one line, 72 for two, 88 for three, its words centred
                            // with what's at its end; a control under the words sits 8 px under them
                            readonly property real head: Math.max(help ? 72 : 56, words.implicitHeight + 24)
                            Layout.fillWidth: true
                            Layout.topMargin: 2 * (reveal - 1)      // (the column's spacing comes with it)
                            implicitHeight: (folds ? head + (below.implicitHeight + 16) * fold : below.visible ? below.y + below.implicitHeight + 16 : head) * reveal
                            activeFocusOnTab: opens
                            function act() {
                                Sounds.play(opens ? "tap" : it.value ? "off" : "on")
                                if (more) { Folds.toggle(it.key); return }
                                page.changed(it.id, opens || !it.value)
                            }
                            Keys.onReturnPressed: if (opens) act()
                            Keys.onEnterPressed: if (opens) act()
                            Keys.onSpacePressed: if (opens) act()
                            Accessible.role: opens ? Accessible.Button : Accessible.ListItem
                            Accessible.name: it.label
                            Accessible.description: help
                            Accessible.expandable: more
                            Accessible.expanded: unfolded

                            // the whole row flips an on / off
                            Segment { mouse: flip }
                            MouseArea {
                                id: flip
                                anchors.fill: parent
                                enabled: row.it.type === "bool" || row.opens
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: row.act()
                            }

                            Column {
                                id: words
                                x: 16
                                y: below.visible && !row.folds ? 12 : (row.head - implicitHeight) / 2
                                opacity: (row.off ? Look.disabled : 1) * row.said
                                Behavior on opacity { enabled: row.reveal === 1; NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                                width: parent.width - x - trailing.width - 16 - (trailing.width ? 16 : 0)
                                Txt { width: parent.width; role: "bodyLarge"; text: row.it.label; elide: Text.ElideRight }
                                Txt {
                                    visible: text !== ""
                                    width: parent.width
                                    role: "bodyMedium"
                                    wrapMode: Text.Wrap
                                    text: row.help
                                    color: Colors.on_surface_variant
                                }
                            }

                            // what sits at the end of the row
                            Row {
                                id: trailing
                                anchors.right: parent.right
                                // (a menu's pill keeps its own 12 px and room for its focus ring)
                                anchors.rightMargin: row.many ? 6 : 16
                                y: words.y + (words.implicitHeight - height) / 2
                                opacity: words.opacity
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
                                    opacity: 1   // the row dims it (not twice)
                                    onToggled: v => page.changed(row.it.id, v)
                                }
                                SymbolIcon { visible: row.opens; anchors.verticalCenter: parent.verticalCenter; text: row.more ? "keyboard_arrow_down" : row.it.icon || "chevron_right"; size: 24; color: Colors.on_surface_variant
                                    rotation: row.unfolded ? 180 : 0
                                    Behavior on rotation { enabled: page.settled && !Shared.reduceMotion; NumberAnimation { duration: Look.slide.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.slide.bezier } }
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
                                    function openMenu() { if (row.folds) { Sounds.play("tap"); page.unrolled = row.unrolled ? "" : row.modelData } else menu.open(dropdown, row.it.options, row.it.optionLabels, row.it.value, v => page.changed(row.it.id, v), row.it.swatches) }
                                    activeFocusOnTab: visible
                                    Keys.onReturnPressed: dropdown.openMenu()
                                    Keys.onEnterPressed: dropdown.openMenu()
                                    Keys.onSpacePressed: dropdown.openMenu()
                                    Accessible.role: Accessible.ComboBox
                                    Accessible.name: row.it.label
                                    Accessible.onPressAction: dropdown.openMenu()
                                    FocusRing { corner: 20 }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: parent.radius
                                        color: Colors.primary
                                        opacity: ddHit.pressed ? Look.pressed : dropdown.activeFocus ? Look.focus : ddHit.containsMouse ? Look.hover : 0
                                        Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
                                    }
                                    Row {
                                        id: ddRow
                                        anchors.centerIn: parent
                                        spacing: 4
                                        Swatch { anchors.verticalCenter: parent.verticalCenter; visible: !!row.it.swatches; roles: row.it.swatches ? row.it.swatches[row.it.options.indexOf(row.it.value)] || [] : [] }
                                        Item {
                                            visible: row.folds
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 32
                                            height: 24
                                            SettingPicture { anchors.centerIn: parent; scale: 0.6; on: true; pic: row.folds ? P.draw(row.kind, row.it.value) || ({}) : ({}) }
                                        }
                                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: page.optionLabel(row.it, row.it.value); color: Colors.primary }
                                        SymbolIcon { anchors.verticalCenter: parent.verticalCenter; text: "arrow_drop_down"; size: 20; color: Colors.primary; rotation: 180 * row.fold }
                                    }
                                    MouseArea {
                                        id: ddHit
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dropdown.openMenu()
                                    }
                                }
                            }

                            // what goes under the words: few choices, a slider, a field
                            Item {
                                id: below
                                visible: row.grouped || row.sliding || row.typed || row.pictured && (!row.folds || row.fold > 0)
                                x: 16
                                width: parent.width - 32
                                y: row.folds ? row.head : words.y + words.implicitHeight + 8
                                opacity: (row.off && row.grouped ? 0.7 : words.opacity) * (row.folds ? row.fold : 1)   // (ButtonGroup dims itself)
                                implicitHeight: row.pictured ? drawn.implicitHeight : row.grouped ? 40 : row.sliding ? 44 : 56
                                Loader {
                                    id: drawn
                                    width: parent.width
                                    active: row.pictured && (!row.folds || row.fold > 0)
                                    sourceComponent: Component {
                                        Pictures {
                                            kind: row.kind
                                            options: JSON.parse(choices)
                                            // (as text: the same list again isn't new tiles)
                                            readonly property string choices: JSON.stringify(row.it.options || [])
                                            labels: row.it.optionLabels
                                            current: row.it.value
                                            look: row.it.look
                                            dimmed: row.off
                                            onPicked: v => page.changed(row.it.id, v)
                                        }
                                    }
                                }
                                ButtonGroup {
                                    visible: row.grouped
                                    dimmed: row.off
                                    // (as text, which only changes when the choices do: a new list is new buttons, blank for a moment)
                                    readonly property string choices: JSON.stringify(row.grouped ? row.it.options.map(o => ({ id: String(o), label: page.optionLabel(row.it, o) })) : [])
                                    model: JSON.parse(choices)
                                    current: String(row.it.value)
                                    onPicked: id => page.changed(row.it.id, row.it.options.find(o => String(o) === id))
                                }
                                Slide {
                                    visible: row.sliding
                                    width: parent.width
                                    opacity: 1   // the row dims it (not twice)
                                    label: ""
                                    value: row.sliding ? row.it.value * row.by : 0
                                    from: row.sliding ? row.it.min * row.by : 0
                                    to: row.sliding ? row.it.max * row.by : 1
                                    min: from
                                    max: to
                                    step: +((row.it.step || 1) * row.by).toFixed(4)
                                    decimals: Math.max(0, (row.it.decimals || 0) - (row.it.percent ? 2 : 0))
                                    unit: row.it.percent ? "%" : row.it.unit || ""
                                    onMoved: v => page.changed(row.it.id, row.it.percent ? +(v / 100).toFixed(6) : v)
                                }
                                TextField {
                                    visible: row.typed
                                    width: Math.min(parent.width, 420)
                                    label: row.it.hint || ""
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

            Txt {
                visible: page.matching.length > page.shown.length
                Layout.fillWidth: true
                Layout.margins: 16
                role: "bodyMedium"
                text: "The first " + page.most + " of " + page.matching.length + ": type more to narrow it."
                color: Colors.on_surface_variant
            }
        }
    }

    // (what a page shows as it opens is simply there)
    property bool settled: false
    Timer { interval: 400; running: page.items.length > 0; onTriggered: page.settled = true }

    ChoiceMenu { id: menu; anchors.fill: parent }
}
