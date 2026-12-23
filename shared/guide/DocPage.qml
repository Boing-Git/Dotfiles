import QtQuick
import QtQuick.Layouts
import "settings"

// One heading of the docs, as it's written, and the file it's in
Page {
    id: page
    property var doc
    readonly property int n: app.index.docs.indexOf(doc)
    Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        visible: !!page.doc
        role: "bodyLarge"
        wrapMode: Text.Wrap
        textFormat: Text.MarkdownText
        linkColor: Colors.primary
        // (a link into the repo leads nowhere from here: its words stay, only web links work)
        text: page.doc ? page.doc.text.replace(/!\[[^\]]*\]\([^)]*\)/g, "").replace(/\[([^\]]+)\]\((?!https?:)[^)]*\)/g, "$1") : ""
        onLinkActivated: link => Qt.openUrlExternally(link)
        HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
    }
    Heading { text: "Where it is" }
    ListRow {
        visible: !!page.doc
        icon: "description"
        label: page.doc ? page.doc.file : ""
        help: page.doc ? "Line " + page.doc.line + ". Click to open it in " + (app.index.editor || "your editor") + "." : ""
        clickable: true
        onClicked: app.edit(page.doc.file)
    }
    ListRow {
        readonly property var next: app.index.docs[page.n + 1]
        visible: !!next && !!page.doc && next.file === page.doc.file
        icon: "arrow_forward"
        label: next ? next.title : ""
        help: "Next in this file"
        clickable: true
        onClicked: app.openOver("doc/" + (page.n + 1))
    }
}
