// A day with nothing in it says why, and what Earlier will show once it has history: each source, where it stands,
// and the one thing that turns it on. A search or a filter that leaves nothing says so and offers the way back.
import QtQuick
import "../../Look"
import "../../Parts"

Item {
    id: empty
    property var earlier: null                         // EarlierModel
    readonly property var info: earlier ? earlier.info : ({})
    readonly property var sources: info.sources ?? ({})
    readonly property bool narrowed: !!earlier && (earlier.query.trim() !== "" || earlier.filter !== "all") && earlier.moments.length > 0
    readonly property string dayWords: info.today ? "today" : (info.title === "Yesterday" ? "yesterday" : "on " + (info.subtitle ?? ""))
    readonly property int listWidth: Style.space(440)
    readonly property string shellName: "takumi"       // the running shell, asked to open the Palette on backups
    signal chore(var argv)

    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(40), empty.listWidth)
        spacing: Style.space(16)

        Column {
            width: parent.width
            spacing: Style.space(6)
            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "history"; size: Style.icon }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Style.title
                text: empty.narrowed
                    ? (empty.earlier.query.trim() !== "" ? "Nothing " + empty.dayWords + " matches “" + empty.earlier.query.trim() + "”"
                                                         : "Nothing of that kind " + empty.dayWords)
                    : empty.info.today ? "Earlier fills in as you work" : "Nothing kept from " + (empty.info.title === "Yesterday" ? "yesterday" : (empty.info.subtitle ?? "this day"))
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                font.pixelSize: Style.body
                dim: Style.textDim
                visible: !empty.narrowed
                text: empty.info.today ? "What you change, copy, read and use today shows here, hour by hour. It is read from what this computer already keeps:"
                                       : "Backups keep every hour for a day and every day for a month; app history keeps 14 days. Here is what each keeps:"
            }
        }
        ActionButton {
            visible: empty.narrowed
            anchors.horizontalCenter: parent.horizontalCenter
            text: empty.earlier && empty.earlier.query.trim() !== "" ? "Clear the search" : "Show everything"
            onClicked: { empty.earlier.query = ""; empty.earlier.filter = "all"; }
        }

        // What each source will give, where it stands, and the one thing that turns it on.
        Column {
            visible: !empty.narrowed
            width: parent.width
            spacing: Style.space(4)
            Repeater {
                model: [
                    { glyph: "doc", name: "Files you change",
                      detail: empty.sources.backups === "off" ? "Their own times only, until backups are on; then every version the hourly backups keep"
                            : "Every version the hourly backups keep on " + (empty.sources.place || "your backup disk"),
                      verb: empty.sources.backups === "off" ? "Set up backups" : "",
                      run: ["qs", "-c", empty.shellName, "ipc", "--any-display", "call", "core", "search", "backup"] },
                    { glyph: "edit", name: "What you copy",
                      detail: empty.sources.clipboard === "on" ? "Text and pictures, from the clipboard history; never a password manager's copies" : "Once the clipboard history is running",
                      verb: "", run: [] },
                    { glyph: "bell", name: "What apps said", detail: "Their messages, as they left the Core", verb: "", run: [] },
                    { glyph: "apps", name: "The apps you use",
                      detail: empty.sources.apps === "off" ? "Off: nothing is noted" : "The app and window in front each minute, kept 14 days on this computer only, never sent anywhere",
                      verb: empty.sources.apps === "off" ? "Turn on app history" : "",
                      run: ["takumi", "earlier", "apps", "on"] }
                ]
                delegate: Item {
                    required property var modelData
                    width: parent.width
                    height: Math.max(Style.rowHeight, words.implicitHeight + Style.space(12))
                    Icon { id: mark; anchors.verticalCenter: parent.verticalCenter; name: modelData.glyph; size: Style.icon }
                    Column {
                        id: words
                        anchors { left: mark.right; leftMargin: Style.space(12); right: turn.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        spacing: Style.space(1)
                        Label { width: parent.width; text: modelData.name; font.pixelSize: Style.subtitle }
                        Label { width: parent.width; text: modelData.detail; font.pixelSize: Style.caption; dim: Style.textDim; wrapMode: Text.Wrap; maximumLineCount: 2 }
                    }
                    ActionButton {
                        id: turn
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: modelData.verb !== ""
                        width: visible ? implicitWidth : 0
                        text: modelData.verb
                        onClicked: empty.chore(modelData.run)
                    }
                }
            }
        }
    }
}
