import QtQuick
import QtQuick.Layouts
import "settings"

// Home: the shell that runs, with its mascot; three features you haven't opened yet (Settings →
// Guide → Remember what I've opened); and what changed in the dotfiles lately (git's last commits).
Page {
    id: page
    readonly property var shell: app.index.shells.find(s => s.id === app.live.shell) || null
    property int news: 6

    // three to try, of the running shell's and every shell's: today's own order, the unopened first,
    // so opening one brings in only the next
    readonly property var tries: {
        const here = app.features.filter(f => f.id !== "guide" && (app.everywhere(f) || !!page.shell && f.shells.indexOf(page.shell.id) >= 0))
        const day = Math.floor(Date.now() / 86400000)
        const place = f => Array.from(f.id + day).reduce((h, c) => (h * 131 + c.charCodeAt(0)) % 1000003, 7) + (app.prefs.seen[f.id] ? 1000003 : 0)
        return here.sort((a, b) => place(a) - place(b)).slice(0, 3)
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: Math.max(176, hello.implicitHeight + 48)
        radius: Look.cornerExtraLarge
        color: Colors.primary_container
        Mascot {
            id: mascot
            visible: Shared.mascot
            kind: page.shell ? page.shell.id : "dial-e"
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            width: 128
            height: 128
            asleep: app.liveRead && !page.shell
            interactive: true
            body: Colors.primary
            ink: Colors.on_primary
            eyeWhite: Colors.primary_fixed
            pupil: Colors.on_primary_fixed
            accent: Colors.tertiary
        }
        ColumnLayout {
            id: hello
            x: mascot.visible ? 176 : 24
            width: parent.width - x - 24
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Txt { Layout.fillWidth: true; role: "headlineSmall"; wrapMode: Text.Wrap; color: Colors.on_primary_container
                  text: page.shell ? page.shell.name + " is running" : app.liveRead ? "No shell is running" : "" }
            Txt { Layout.fillWidth: true; role: "bodyMedium"; wrapMode: Text.Wrap; color: Colors.on_primary_container; text: page.shell ? page.shell.say + "." : app.liveRead ? "Pick one on the Shells page and start it there." : "" }
            Row {
                Layout.topMargin: 12
                spacing: 8
                Button { text: page.shell ? "What it does" : "Shells"; icon: page.shell ? page.shell.icon : "swap_horiz"; onClicked: app.go("shells", page.shell ? page.shell.id : "") }
                Button { variant: "text"; text: "Its shortcuts"; visible: !!page.shell; onClicked: app.go("keys", "works") }
                Button { variant: "text"; icon: "movie"; text: app.film.busy ? "Making the video" : "Video of the shells"; onClicked: app.openOver("video") }
            }
        }
    }

    Heading { visible: page.tries.length > 0; text: "Try these" }
    Cards { visible: page.tries.length > 0; Layout.topMargin: 0; features: page.tries.slice(0, columns); showShells: true }

    Heading { visible: app.live.news.length > 0; text: "What's new" }
    Repeater {
        model: app.live.news.slice(0, page.news)
        ListRow {
            required property var modelData
            icon: "commit"
            label: modelData.title
            help: Qt.formatDate(new Date(modelData.date + "T12:00"), "d MMMM yyyy")
        }
    }
    Button {
        visible: app.live.news.length > page.news
        Layout.topMargin: 8
        Layout.alignment: Qt.AlignHCenter
        variant: "text"
        text: "Show more"
        onClicked: page.news += 12
    }
}
