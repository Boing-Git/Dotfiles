import QtQuick
import QtQuick.Layouts
import "settings"

// Discover: options and apps most people never find (discover.json), each checked against your
// own config first: one your nixpkgs doesn't have isn't shown, one that's on already says so.
// Turn on writes it into the app's file, Add into your package list; rebuild to try it.
Page {
    id: page
    note: "Things most people never find, checked against your config. Turning one on writes it into your config; rebuild to try it."
    property var items: []
    property bool loading: true
    property string busyWith: ""
    function load() {
        app.call(["discover"], j => {
            page.loading = false
            if (j.error) app.say(j.error, "error"); else page.items = j
        })
    }
    Component.onCompleted: load()
    Connections { target: app; function onRevisionChanged() { page.load() } }

    readonly property var groups: items.map(i => i.group).filter((g, n, all) => all.indexOf(g) === n)
    readonly property var shapes: ["12SidedCookie", "Sunny", "4SidedCookie", "Pentagon", "9SidedCookie", "Gem", "8LeafClover", "Clamshell"]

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
            app.changed("added " + it.package)
            app.say("Added " + it.package + " to " + j.file + ". Rebuild to install it.", "ok")
            app.revision++
        })
    }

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

    Repeater {
        model: page.groups
        ColumnLayout {
            id: group
            required property string modelData
            required property int index
            readonly property var cards: page.items.filter(i => i.group === modelData)
            Layout.fillWidth: true
            spacing: 0
            Heading { text: group.modelData + "  ·  " + group.cards.length }
            GridLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                Layout.rightMargin: 16
                Layout.bottomMargin: 8
                columns: width > 720 ? 3 : 2
                columnSpacing: 12
                rowSpacing: 12
                Repeater {
                    model: group.cards
                    Rectangle {
                        id: card
                        required property var modelData
                        readonly property var it: modelData
                        readonly property bool isApp: !!it.package
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.preferredWidth: 1            // equal columns
                        implicitHeight: body.implicitHeight + 32
                        radius: Look.cornerLarge
                        color: it.on ? Colors.secondary_container : Colors.surface_container_low
                        border.width: it.on ? 0 : 1
                        border.color: Colors.outline_variant

                        ColumnLayout {
                            id: body
                            x: 16
                            y: 16
                            width: parent.width - 32
                            height: parent.height - 32
                            spacing: 8
                            Cookie {
                                size: 48
                                shape: page.shapes[group.index % page.shapes.length]
                                icon: card.it.icon
                                color: card.it.on ? Colors.primary : Colors.primary_container
                                ink: card.it.on ? Colors.on_primary : Colors.on_primary_container
                                spinning: page.busyWith === card.it.title
                            }
                            Txt { Layout.fillWidth: true; role: "titleMedium"; wrapMode: Text.Wrap; text: card.it.title }
                            Txt { Layout.fillWidth: true; role: "bodyMedium"; wrapMode: Text.Wrap; color: Colors.on_surface_variant; text: card.it.about }
                            // what it really is, so you learn the name
                            Txt {
                                Layout.fillWidth: true
                                role: "labelSmall"
                                font.family: Look.mono
                                elide: Text.ElideMiddle
                                color: Colors.on_surface_variant
                                text: card.isApp ? "pkgs." + card.it.package : Object.keys(card.it.set).map(n => n.replace(/^home-manager\.users\.[^.]+\./, "home: ")).join(", ")
                            }
                            Item { Layout.fillHeight: true }
                            RowLayout {
                                spacing: 8
                                Chip { visible: card.it.on; selected: true; text: card.isApp ? "In your list" : "On" }
                                Button {
                                    visible: !card.it.on
                                    variant: "tonal"
                                    icon: card.isApp ? "add" : "toggle_on"
                                    text: card.isApp ? "Add" : "Turn on"
                                    enabled: page.busyWith === ""
                                    onClicked: card.isApp ? page.add(card.it) : page.turn(card.it, true)
                                }
                                // only what this app turned on can be turned off here: the rest is in your own files
                                Button {
                                    visible: card.it.on && !card.isApp && !!card.it.mine
                                    variant: "text"
                                    text: "Turn off"
                                    enabled: page.busyWith === ""
                                    onClicked: page.turn(card.it, false)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
