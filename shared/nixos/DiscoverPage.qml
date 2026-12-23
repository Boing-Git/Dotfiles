import QtQuick
import QtQuick.Layouts
import Quickshell
import "settings"

// Discover: options and apps most people never find (discover.json), each checked against your
// own config first: one your nixpkgs doesn't have isn't shown, one that's on already says so.
// After those picks it never runs out: every other option you can set and every other app in
// nixpkgs, A to Z (or Z to A), 30 more each time you near the bottom.
// Two tabs, Options and Apps, each searched by its bar (the picks here, the rest by the helper); the picks sort A to Z, Z to A, by topic or what's on first. A card
// is a button: it asks first (Cancel, or Turn on / Add), then writes into the app's file or your
// package list; rebuild to try it. A setting that isn't on or off opens on the Options page.
//
// M3E, checked: outlined cards (surface, 1 px outline variant, 12 px corners, 16 px in; hover 8 %,
// pressed 10 %), the one that's on filled in secondary container; primary tabs and the sort menu
// pinned over the cards.
Page {
    id: page
    property var items: []
    property bool loading: true
    property string busyWith: ""
    property string tab: "options"
    property string sort: "az"
    readonly property var sorts: ["az", "za", "topic", "on"]
    readonly property var sortLabels: ["A to Z", "Z to A", "By topic", "On first"]
    property string want: ""            // a card to open once the list is in (from the search)
    property string query: ""           // the tab's own search: the picks and the endless part
    readonly property var words: query.toLowerCase().split(/\s+/).filter(w => w !== "")
    function fits(it) {
        const text = [it.title, it.about, it.name, it.package].concat(Object.keys(it.set || {})).join(" ").toLowerCase()
        return page.words.every(w => text.includes(w))
    }
    Timer { id: wait; interval: 300; onTriggered: page.restart() }

    function load() {
        app.call(["discover"], j => {
            page.loading = false
            if (j.error) { app.say(j.error, "error"); return }
            page.items = j
            page.take()
        })
    }
    Component.onCompleted: { take(); load() }
    Connections {
        target: app
        function onRevisionChanged() { page.load(); page.readValues(page.feedNames) }
        function onSeedChanged() { page.take() }
    }
    // the search sent you to a card: its tab, and its dialog
    function take() {
        const s = app.seed
        if (s && s.place === "discover") { app.seed = null; page.want = s.title || "" }
        const it = page.items.find(i => i.title === page.want)
        if (!it) return
        page.want = ""
        page.tab = it.package ? "apps" : "options"
        page.ask(it)
    }

    readonly property var groups: items.map(i => i.group).filter((g, n, all) => all.indexOf(g) === n)
    readonly property var shapes: ["12SidedCookie", "Sunny", "4SidedCookie", "Pentagon", "9SidedCookie", "Gem", "8LeafClover", "Clamshell"]
    readonly property var options: items.filter(i => !i.package)
    readonly property var apps: items.filter(i => !!i.package)
    readonly property var shown: {
        const name = (a, b) => a.title.localeCompare(b.title)
        const list = (tab === "apps" ? apps : options).filter(fits)
        if (sort === "za") return list.sort((a, b) => name(b, a))
        if (sort === "on") return list.sort((a, b) => (b.on - a.on) || name(a, b))
        if (sort === "topic") return list.sort((a, b) => (groups.indexOf(a.group) - groups.indexOf(b.group)) || name(a, b))
        return list.sort(name)
    }
    // by topic: a heading over each topic's cards; otherwise one run of cards
    readonly property var sections: sort === "topic"
        ? groups.map(g => ({ title: g, cards: shown.filter(i => i.group === g) })).filter(s => s.cards.length)
        : [{ title: "", cards: shown }]

    // ── the endless part: everything the picks leave out, 30 cards at a time ──
    readonly property string feedOrder: sort === "za" ? "za" : "az"     // by topic and on first sort the picks only
    property int feedTotal: -1          // -1: no page in yet
    property int feedNext: 0
    property bool feedLoading: false
    property int feedGen: 0             // a tab or order change drops the answers still on their way
    property var feedNames: []          // the on/off options shown so far
    property var feedOn: ({})           // option → on now (read in the background); app → in your list
    property var feedMine: ({})         // option → this app's file sets it
    property var feedQueue: []          // options waiting to be read
    property bool feedReading: false
    ListModel { id: chunks }

    onNearEnd: more()
    onTabChanged: restart()
    onFeedOrderChanged: restart()
    function restart() {
        page.feedGen++
        page.feedLoading = false
        page.feedTotal = -1
        page.feedNext = 0
        page.feedNames = []
        chunks.clear()
        page.toTop()
        page.more()
    }
    function more() {
        if (page.loading || page.feedLoading || (page.feedTotal >= 0 && page.feedNext >= page.feedTotal)) return
        page.feedLoading = true
        const gen = page.feedGen
        app.call(["browse", page.tab, String(page.feedNext), "30", page.feedOrder].concat(page.words), j => {
            if (gen !== page.feedGen) return
            page.feedLoading = false
            if (j.error) { app.say(j.error, "error"); return }
            page.feedTotal = j.total
            page.feedNext += j.items.length
            const on = Object.assign({}, page.feedOn), mine = Object.assign({}, page.feedMine)
            for (const i of j.items) {
                if (i.package) on[i.package] = i.on
                else if (i.mine) mine[i.name] = true
            }
            page.feedOn = on
            page.feedMine = mine
            const names = j.items.filter(i => i.set).map(i => i.name)
            page.feedNames = page.feedNames.concat(names)
            if (j.items.length) chunks.append({ cards: JSON.stringify(j.items) })
            page.readValues(names)
        })
    }
    // what the options are now, read in the background: one evaluation at a time (each reads the
    // whole config), whatever piled up meanwhile going in the next one
    function readValues(names) {
        page.feedQueue = page.feedQueue.concat(names)
        if (page.feedReading || !page.feedQueue.length) return
        const batch = page.feedQueue
        page.feedQueue = []
        page.feedReading = true
        app.call(["values"].concat(batch), j => {
            page.feedReading = false
            if (!j.error) {
                const on = Object.assign({}, page.feedOn)
                for (const n of batch) on[n] = j[n] === true
                page.feedOn = on
            }
            page.readValues([])
        })
    }
    function isOn(it) { return it.feed ? page.feedOn[it.name || it.package] === true : !!it.on }
    function isMine(it) { return it.feed ? page.feedMine[it.name] === true : !!it.mine }

    function picture(it) { return it.appIcon ? Quickshell.iconPath(it.appIcon, true) : "" }
    // an M3E shape for each topic: the picks' topics in order, any other by its name
    function shapeOf(group) {
        let i = page.groups.indexOf(group)
        if (i < 0) i = Array.from(group || "").reduce((h, c) => (h * 31 + c.charCodeAt(0)) % 9973, 0)
        return page.shapes[i % page.shapes.length]
    }

    // one `set` after another: each evaluates the config and writes the same file
    function setAll(names, values, verb, done) {
        if (!names.length) { done(""); return }
        app.call(verb === "set" ? ["set", names[0], JSON.stringify(values[0])] : ["unset", names[0]], j => {
            if (j.error) done(j.error)
            else setAll(names.slice(1), values.slice(1), verb, done)
        })
    }
    function turn(it, on) {
        page.busyWith = it.title
        const names = Object.keys(it.set)
        setAll(names, names.map(n => it.set[n]), on ? "set" : "unset", err => {
            page.busyWith = ""
            if (err) { app.say(err, "error"); return }
            if (it.feed) {
                page.feedOn = Object.assign({}, page.feedOn, { [it.name]: on })
                page.feedMine = Object.assign({}, page.feedMine, { [it.name]: on })
            }
            app.changed((on ? "turned on " : "turned off ") + it.title)
            app.say((on ? "Turned on: " : "Turned off: ") + it.title + ". Rebuild to try it.", "ok")
            app.revision++
        })
    }
    function add(it) {
        page.busyWith = it.title
        app.call(["add", it.package, "system"], j => {
            page.busyWith = ""
            if (j.error) { app.say(j.error, "error"); return }
            if (it.feed) page.feedOn = Object.assign({}, page.feedOn, { [it.package]: true })
            app.changed("added " + it.package)
            app.say("Added " + it.package + " to " + j.file + ". Rebuild to install it.", "ok")
            app.revision++
        })
    }
    // a card's dialog: what it does, and the one button that does it (no typing: nothing here
    // builds or deletes anything, it only writes a line you can take back)
    function ask(it) {
        const names = Object.keys(it.set || {})
        const lines = names.map(n => n + " = " + JSON.stringify(it.set[n])).join("\n")
        let body = it.about, verb = "", run = null
        const toOptions = () => { verb = "Open in Options"; run = () => app.show("options", { option: it.name }) }
        if (it.feed && !it.package && !it.set) {
            body += "\n\n" + it.name + " (" + it.type + "): set it on the Options page."
            toOptions()
        } else if (!page.isOn(it)) {
            verb = it.package ? "Add" : "Turn on"
            body += it.package ? "\n\nAdds " + it.package + " to your package list, for everyone. Rebuild to install it."
                               : "\n\nWrites this into the app's file (nixos-app.nix):\n" + lines + "\nRebuild to try it."
            run = () => it.package ? page.add(it) : page.turn(it, true)
        } else if (it.package) {
            body += "\n\nIt's in your package list already. Take it out on the Packages page."
            verb = "Show in Packages"
            run = () => app.show("packages", { query: it.package })
        } else if (page.isMine(it)) {
            body += "\n\nIt's on: this app turned it on. Turning it off takes the app's line out, and your own files decide again."
            verb = "Turn off"
            run = () => page.turn(it, false)
        } else if (it.feed) {
            body += "\n\nIt's on already. Change it on the Options page."
            toOptions()
        } else {
            body += "\n\nIt's on already, set in your own config."
        }
        app.ask = { title: it.title, body: body, verb: verb, run: run, icon: it.icon, image: picture(it) }
    }

    header: [
        Tabs {
            Layout.fillWidth: true
            model: [{ id: "options", label: "Options" }, { id: "apps", label: "Apps" }]
            current: page.tab
            onPicked: id => page.tab = id
        },
        SearchBar {
            Layout.fillWidth: true
            Layout.topMargin: 12
            placeholder: page.tab === "apps" ? "Search apps, e.g. video editor, notes" : "Search options, e.g. bluetooth, printing"
            onTextChanged: { page.query = text; wait.restart() }
        },
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            spacing: 8
            Txt {
                Layout.fillWidth: true
                role: "bodyMedium"
                wrapMode: Text.Wrap
                color: Colors.on_surface_variant
                text: page.tab === "apps" ? "Click one to add it to your packages. Rebuild to install it."
                                          : "Click one to turn it on. It goes into your config; rebuild to try it."
            }
            Button {
                id: sortBtn
                variant: "text"
                icon: "sort"
                text: page.sortLabels[page.sorts.indexOf(page.sort)]
                onClicked: page.menu.open(sortBtn, page.sorts, page.sortLabels, page.sort, s => page.sort = s)
            }
        }
    ]

    Skeleton { visible: page.loading; Layout.fillWidth: true; Layout.preferredHeight: 480 }
    Txt {
        visible: page.loading
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Reading your config's docs and nixpkgs… The first time takes about a minute; after that it's quick."
    }

    Txt {
        visible: !page.loading && page.words.length > 0 && page.shown.length === 0 && page.feedTotal === 0
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Nothing in " + (page.tab === "apps" ? "nixpkgs' apps" : "your options") + " matches “" + page.query.trim() + "”."
    }
    Repeater {
        model: page.sections
        ColumnLayout {
            id: section
            required property var modelData
            visible: modelData.cards.length > 0         // a search can leave the picks empty
            Layout.fillWidth: true
            spacing: 0
            Heading { visible: section.modelData.title !== ""; text: section.modelData.title + "  ·  " + section.modelData.cards.length }
            GridLayout {
                Layout.fillWidth: true
                Layout.topMargin: 8
                Layout.bottomMargin: 16
                columns: width > 720 ? 3 : 2
                columnSpacing: 12
                rowSpacing: 12
                Repeater { model: section.modelData.cards; delegate: page.cardItem }
            }
        }
    }

    // the endless part: a grid for each 30, so a new page adds a grid and the rest stay put
    Heading {
        visible: page.feedTotal > 0
        text: (page.tab === "apps" ? "Every other app in nixpkgs" : "Every other option you can set")
              + (page.query.trim() ? " with “" + page.query.trim() + "”" : "") + ", "
              + (page.feedOrder === "za" ? "Z to A" : "A to Z") + "  ·  " + Math.max(0, page.feedTotal).toLocaleString(Qt.locale(), "f", 0)
    }
    Repeater {
        model: chunks
        GridLayout {
            id: chunk
            required property int index
            required property string cards
            Layout.fillWidth: true
            Layout.topMargin: index === 0 ? 8 : 12
            columns: width > 720 ? 3 : 2
            columnSpacing: 12
            rowSpacing: 12
            Repeater { model: JSON.parse(chunk.cards); delegate: page.cardItem }
        }
    }
    Skeleton { visible: page.feedLoading; Layout.fillWidth: true; Layout.topMargin: 12; Layout.preferredHeight: 240 }

    // a card: the picks' and the endless part's alike
    readonly property Component cardItem: Component {
        Rectangle {
            id: card
            required property var modelData
            readonly property var it: modelData
            readonly property string image: page.picture(it)
            readonly property bool busy: page.busyWith === it.title
            readonly property bool on: page.isOn(it)
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 1            // equal columns
            implicitHeight: body.implicitHeight + 32
            radius: Look.cornerMedium
            color: card.on ? Colors.secondary_container : Colors.surface
            border.width: card.on ? 0 : 1
            border.color: Colors.outline_variant
            activeFocusOnTab: true
            Keys.onSpacePressed: page.ask(card.it)
            Keys.onReturnPressed: page.ask(card.it)
            Keys.onEnterPressed: page.ask(card.it)
            Accessible.role: Accessible.Button
            Accessible.name: card.it.title
            Accessible.description: card.it.about || ""
            Accessible.onPressAction: page.ask(card.it)
            FocusRing { corner: Look.cornerMedium }

            // the state layer: hover, focus, press
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: card.on ? Colors.on_secondary_container : Colors.on_surface
                opacity: hit.pressed ? Look.pressed : card.activeFocus ? Look.focus : hit.containsMouse ? Look.hover : 0
                Behavior on opacity { NumberAnimation { duration: Look.effects.duration; easing.type: Easing.BezierSpline; easing.bezierCurve: Look.effects.bezier } }
            }

            ColumnLayout {
                id: body
                x: 16
                y: 16
                width: parent.width - 32
                height: parent.height - 32
                spacing: 4
                // the picture, big and centred: the app's own icon, or an M3E shape with a symbol
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    Layout.bottomMargin: 12
                    implicitWidth: 96
                    implicitHeight: 96
                    Cookie {
                        visible: card.image === ""
                        anchors.fill: parent
                        size: 96
                        shape: page.shapeOf(card.it.group)
                        icon: card.it.icon
                        color: card.on ? Colors.primary : Colors.primary_container
                        ink: card.on ? Colors.on_primary : Colors.on_primary_container
                        spinning: card.busy
                    }
                    Image {
                        visible: card.image !== ""
                        anchors.centerIn: parent
                        width: 80
                        height: 80
                        source: card.image
                        sourceSize: Qt.size(160, 160)
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        opacity: card.busy ? 0.5 : 1
                    }
                }
                Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; role: "titleMedium"; wrapMode: Text.Wrap; text: card.it.title }
                Txt { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; role: "bodyMedium"; wrapMode: Text.Wrap; color: Colors.on_surface_variant; text: card.it.about }
                // what it really is, so you learn the name
                Txt {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    horizontalAlignment: Text.AlignHCenter
                    role: "labelSmall"
                    font.family: Look.mono
                    elide: Text.ElideMiddle
                    color: Colors.on_surface_variant
                    text: card.it.package ? "pkgs." + card.it.package
                                          : (card.it.name ? [card.it.name] : Object.keys(card.it.set)).map(n => n.replace(/^home-manager\.users\.[^.]+\./, "home: ")).join(", ")
                }
                Item { Layout.fillHeight: true }
                Chip {
                    clickable: false
                    visible: card.on
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    selected: true
                    icon: "check"
                    text: card.it.package ? "In your list" : "On"
                }
            }
            // over everything: the whole card is the button
            MouseArea {
                id: hit
                anchors.fill: parent
                enabled: page.busyWith === ""
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.ask(card.it)
            }
        }
    }
}
