import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "settings"

// Search: the sidebar's search, through the whole app at once. The app's pages and Discover's
// cards (discover.json) match as you type; your config's options and nixpkgs come from the
// helper, the same searches the Options and Packages pages make. A result opens where it lives:
// an option on Options, a card's dialog on Discover, a package on Packages. With the rail narrow
// (no room for the bar in it) the bar is on top of this page instead.
// Enter (or the first row) asks the local AI how to do what you typed: it answers with options to
// set and apps to add from your own config and nixpkgs (scripts/parts/nixos/ai.py), and each one
// asks before it's set or added.
Page {
    id: page
    readonly property string q: app.query.trim()
    readonly property var words: q.toLowerCase().split(/\s+/).filter(w => w !== "")
    property var cards: []
    property var opts: []
    property var pkgs: []
    property bool searching: false
    property int asked: 0
    readonly property int few: 5        // rows of options and of packages before "See all"

    FileView {
        path: Quickshell.shellDir + "/discover.json"
        printErrors: false
        onLoaded: { try { page.cards = JSON.parse(text()) } catch (e) { page.cards = [] } }
    }
    function matches(fields) {
        const s = fields.join(" ").toLowerCase()
        return words.length > 0 && words.every(w => s.includes(w))
    }
    readonly property var placesHit: app.places.filter(p => p.id && matches([p.label, p.id]))
    readonly property var cardsHit: cards.filter(c => matches([c.title, c.about, c.group, c.package || "", Object.keys(c.set || {}).join(" ")]))
                                         .sort((a, b) => a.title.localeCompare(b.title))
    readonly property bool none: q !== "" && !searching && !placesHit.length && !cardsHit.length && !opts.length && !pkgs.length

    onQChanged: wait.restart()
    Component.onCompleted: { if (q !== "") run(); if (!app.railWide) bar.focusInput() }
    Timer { id: wait; interval: 300; onTriggered: page.run() }
    function run() {
        const n = ++asked, text = q
        if (text === "") { opts = []; pkgs = []; searching = false; return }
        searching = true
        let left = 2
        const got = (j, keep) => {
            if (n !== page.asked) return            // a newer search is on its way
            if (j.error) app.say(j.error, "error")
            keep(j.error ? [] : j)
            if (--left === 0) page.searching = false
        }
        app.call(["options", text], j => got(j, r => page.opts = r))
        app.call(["search", text], j => got(j, r => page.pkgs = r))
    }
    // ── the local AI ──
    property var ai: null               // its answer: { answer, options, packages }
    property string aiFor: ""           // the words it answered (a new search hides the answer)
    property bool aiBusy: false
    property int aiAsked: 0
    readonly property bool aiShown: ai !== null && aiFor === q
    Connections { target: app; function onAiAsksChanged() { page.askAI() } }
    function askAI() {
        if (page.q === "" || (page.aiFor === page.q && (page.aiBusy || page.aiShown))) return
        const n = ++page.aiAsked
        page.aiFor = page.q
        page.ai = null
        page.aiBusy = true
        app.call(["ask", page.q], j => {
            if (n !== page.aiAsked) return
            page.aiBusy = false
            if (j.error) { app.say(j.error, "error"); page.aiFor = ""; return }
            page.ai = j
        })
    }
    // a suggestion's dialog: what it does, and Set or Add (an app in your list already: Packages)
    function offer(s, pkg) {
        if (pkg && s.have) { app.show("packages", { query: s.name }); return }
        app.ask = pkg
            ? { title: s.name, verb: "Add", icon: "package_2", image: Quickshell.iconPath(s.name, true),
                body: s.about + "\n\nAdds " + s.name + " to your package list, for everyone. Rebuild to install it.",
                run: () => page.write(["add", s.name, "system"], "added " + s.name, "Added " + s.name + ". Rebuild to install it.") }
            : { title: s.name, verb: "Set", icon: "tune", image: "",
                body: s.about + "\n\nWrites this into the app's file (nixos-app.nix):\n" + s.name + " = " + JSON.stringify(s.value) + "\nRebuild to try it.",
                run: () => page.write(["set", s.name, JSON.stringify(s.value)], "set " + s.name, "Set " + s.name + ". Rebuild to try it.") }
    }
    function write(args, change, said) {
        app.call(args, j => {
            if (j.error) { app.say(j.error, "error"); return }
            app.changed(change)
            app.say(said, "ok")
            app.revision++
        })
    }

    function firstLine(d) {
        let s = (d || "").split("\n\n")[0].replace(/\s+/g, " ")
        const dot = s.indexOf(". ")
        if (dot > 0) s = s.slice(0, dot + 1)
        return s.length > 140 ? s.slice(0, 137) + "…" : s
    }

    header: [
        SearchBar {
            id: bar
            visible: !app.railWide
            Layout.fillWidth: true
            Layout.bottomMargin: 8
            placeholder: "Search everything"
            Component.onCompleted: text = app.query
            onTextChanged: app.searchFor(text)
            onAccepted: page.askAI()
        }
    ]

    Txt {
        visible: page.q === ""
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Search the app's pages, Discover, every option your config has and all of nixpkgs at once."
    }

    ListRow {
        id: aiRow
        visible: page.q !== "" && !page.aiShown
        Layout.topMargin: page.aiBusy ? 12 : 0
        Layout.bottomMargin: page.aiBusy ? 12 : 0
        AiGlow { id: rowGlow; parent: aiRow; anchors.fill: parent; z: -1; radius: Look.cornerLarge; thinking: page.aiBusy; theme: [Colors.primary, Colors.tertiary, Colors.secondary] }
        behind: AiGlow { of: rowGlow; anchors.fill: parent; radius: Look.cornerLarge }
        icon: "auto_awesome"
        label: page.aiBusy ? "Asking the local AI…" : "Ask the local AI"
        help: page.aiBusy ? "It looks through your options and nixpkgs for “" + page.aiFor + "”. A few seconds."
                          : "How to do “" + page.q + "”, with options and apps. Or press Enter."
        clickable: !page.aiBusy
        onClicked: page.askAI()
    }
    Heading { visible: page.aiShown; text: "The local AI" }
    Txt {
        visible: page.aiShown
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.bottomMargin: 8
        role: "bodyLarge"
        wrapMode: Text.Wrap
        text: page.aiShown ? (page.ai.answer || "It found nothing for that.") : ""
    }
    Repeater {
        model: page.aiShown ? page.ai.options : []
        ListRow {
            required property var modelData
            icon: "tune"
            label: modelData.name + " = " + JSON.stringify(modelData.value)
            help: modelData.why || modelData.about
            clickable: true
            onClicked: page.offer(modelData, false)
        }
    }
    Repeater {
        model: page.aiShown ? page.ai.packages : []
        ListRow {
            id: aiPkg
            required property var modelData
            appIcon: modelData.name
            label: modelData.name
            help: modelData.why || modelData.about
            clickable: true
            onClicked: page.offer(modelData, true)
            Chip { clickable: false; visible: aiPkg.modelData.have; text: "In your list"; icon: "check"; selected: true }
        }
    }

    Txt {
        visible: page.none && !page.aiBusy && !page.aiShown
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Nothing matches “" + page.q + "”: not a page, a Discover card, an option or a package."
    }

    Heading { visible: page.placesHit.length > 0; text: "Pages" }
    Repeater {
        model: page.placesHit
        ListRow {
            required property var modelData
            icon: modelData.icon
            label: modelData.label
            clickable: true
            onClicked: app.place = modelData.id
        }
    }

    Heading { visible: page.cardsHit.length > 0; text: "Discover  ·  " + page.cardsHit.length }
    Repeater {
        model: page.cardsHit
        ListRow {
            required property var modelData
            icon: modelData.icon
            image: modelData.appIcon ? Quickshell.iconPath(modelData.appIcon, true) : ""
            label: modelData.title
            help: modelData.about
            clickable: true
            onClicked: app.show("discover", { title: modelData.title })
        }
    }

    Heading { visible: page.opts.length > 0; text: "Options  ·  " + (page.opts.length >= 60 ? "60+" : page.opts.length) }
    Repeater {
        model: page.opts.slice(0, page.few)
        ListRow {
            required property var modelData
            icon: "tune"
            label: modelData.name
            help: page.firstLine(modelData.description)
            clickable: true
            onClicked: app.show("options", { option: modelData.name })
        }
    }
    ListRow {
        visible: page.opts.length > page.few
        icon: "arrow_forward"
        label: "See all on Options"
        clickable: true
        onClicked: app.show("options", { query: page.q })
    }

    Heading { visible: page.pkgs.length > 0; text: "Packages  ·  " + (page.pkgs.length >= 60 ? "60+" : page.pkgs.length) }
    Repeater {
        model: page.pkgs.slice(0, page.few)
        ListRow {
            id: pkg
            required property var modelData
            appIcon: modelData.attr
            label: modelData.attr + (modelData.version ? "  " + modelData.version : "")
            help: modelData.description
            clickable: true
            onClicked: app.show("packages", { query: modelData.attr })
            Chip { clickable: false; visible: pkg.modelData.system || pkg.modelData.home; text: "In your list"; icon: "check"; selected: true }
        }
    }
    ListRow {
        visible: page.pkgs.length > page.few
        icon: "arrow_forward"
        label: "See all on Packages"
        clickable: true
        onClicked: app.show("packages", { query: page.q })
    }

    Txt {
        visible: page.searching
        Layout.fillWidth: true
        Layout.margins: 16
        role: "bodyMedium"
        wrapMode: Text.Wrap
        color: Colors.on_surface_variant
        text: "Searching options and nixpkgs… The first time reads them once (up to a minute); after that it's instant."
    }
}
