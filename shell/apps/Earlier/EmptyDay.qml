// A day with nothing in it says why, and what Earlier will show once it has history: each source, where it stands,
// and the one thing that turns it on. A search or a filter that leaves nothing says so and offers the way back.
import QtQuick
import "../Look"
import "../Parts"

Flickable {
    id: empty
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Follow { view: empty }
    Fades { view: empty }
    contentWidth: width
    contentHeight: Math.max(height, explanation.implicitHeight + 2 * Style.stepItem)
    onNarrowedChanged: contentY = 0
    property var earlier: null                         // EarlierModel
    readonly property var info: earlier ? earlier.info : ({})
    readonly property var sources: info.sources ?? ({})
    readonly property bool narrowed: !!earlier && (earlier.query.trim() !== "" || earlier.filter !== "all") && earlier.moments.length > 0
    // Each heading whole, so a language can put the day where it belongs; the day with its year when it is another.
    readonly property string dayName: {
        const p = String(info.day ?? "").split("-");
        return p.length !== 3 ? "" : Words.date(new Date(Number(p[0]), Number(p[1]) - 1, Number(p[2]), 12),
                                                Number(p[0]) === new Date().getFullYear() ? "dddd d MMMM" : "dddd d MMMM yyyy");
    }
    readonly property string heading: {
        const q = earlier ? earlier.query.trim() : "", day = dayName, yesterday = info.title === "Yesterday";
        if (narrowed && q !== "")
            return info.today ? Words.tr("Nothing today matches “{query}”", { query: q })
                : yesterday ? Words.tr("Nothing yesterday matches “{query}”", { query: q })
                : Words.tr("Nothing on {day} matches “{query}”", { day: day, query: q });
        if (narrowed)
            return info.today ? Words.tr("Nothing of that kind today") : yesterday ? Words.tr("Nothing of that kind yesterday")
                : Words.tr("Nothing of that kind on {day}", { day: day });
        return info.today ? Words.tr("Earlier fills in as you work") : yesterday ? Words.tr("Nothing kept from yesterday")
            : day !== "" ? Words.tr("Nothing kept from {day}", { day: day }) : Words.tr("Nothing kept from this day");
    }
    readonly property int listWidth: Style.space(440)
    readonly property string shellName: "takumi"       // the running shell, asked to open the Palette on backups
    signal chore(var argv)

    // Keep vector marks out of the header and footer on software renderers.
    function inside(mark, scroll) {
        let y = -scroll;
        for (let item = mark; item && item !== empty.contentItem; item = item.parent)
            y += item.y;
        return y >= 0 && y + mark.height <= height;
    }
    Column {
        id: explanation
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.space(40), empty.listWidth)
        spacing: Style.space(16)

        Column {
            width: parent.width
            spacing: Style.space(6)
            Item {
                width: Style.icon; height: width
                anchors.horizontalCenter: parent.horizontalCenter
                Icon { name: "history"; size: Style.icon; visible: empty.inside(this, empty.contentY) }
            }
            Centred {
                width: parent.width
                font.pixelSize: Style.title
                text: empty.heading
            }
            Centred {
                width: parent.width
                font.pixelSize: Style.body
                dim: Style.textDim
                visible: !empty.narrowed
                text: empty.info.today ? Words.tr("What you change, copy, read and use today shows here, hour by hour. It is read from what this computer already keeps:")
                                       : Words.tr("Backups keep every hour for a day and every day for a month; app history keeps 14 days. Here is what each keeps:")
            }
        }
        ActionButton {
            keyboard: true
            visible: empty.narrowed
            anchors.horizontalCenter: parent.horizontalCenter
            text: empty.earlier && empty.earlier.query.trim() !== "" ? Words.tr("Clear the search") : Words.tr("Show everything")
            onClicked: { empty.earlier.query = ""; empty.earlier.filter = "all"; }
        }

        // What each source will give, where it stands, and the one thing that turns it on.
        Column {
            visible: !empty.narrowed
            width: parent.width
            spacing: Style.space(4)
            Repeater {
                model: [
                    { glyph: "doc", name: Words.tr("Files you change"),
                      detail: empty.sources.backups === "off" ? Words.tr("Their own times only, until backups are on; then every version the hourly backups keep")
                            : empty.sources.place ? Words.tr("Every version the hourly backups keep on {place}", { place: empty.sources.place })
                            : Words.tr("Every version the hourly backups keep on your backup disk"),
                      verb: empty.sources.backups === "off" ? Words.tr("Set up backups") : "",
                      run: ["qs", "-c", empty.shellName, "ipc", "--any-display", "call", "core", "search", "backup"] },
                    { glyph: "edit", name: Words.tr("What you copy"),
                      detail: empty.sources.clipboard === "on" ? Words.tr("Text and pictures, from the clipboard history; never a password manager’s copies") : Words.tr("Once the clipboard history is running"),
                      verb: "", run: [] },
                    { glyph: "bell", name: Words.tr("What apps said"), detail: Words.tr("Their messages, as they left the Core"), verb: "", run: [] },
                    { glyph: "apps", name: Words.tr("The apps you use"),
                      detail: empty.sources.apps === "off" ? Words.tr("Off: nothing is noted") : Words.tr("The app and window in front each minute, kept 14 days on this computer only, never sent anywhere"),
                      verb: empty.sources.apps === "off" ? Words.tr("Turn on app history") : "",
                      run: ["takumi", "earlier", "apps", "on"] }
                ]
                delegate: Item {
                    required property var modelData
                    width: parent.width
                    height: Math.max(Style.rowHeight, words.implicitHeight + Style.space(12))
                    Icon { id: mark; visible: empty.inside(mark, empty.contentY); anchors.verticalCenter: parent.verticalCenter; name: modelData.glyph; size: Style.icon }
                    Column {
                        id: words
                        anchors { left: mark.right; leftMargin: Style.space(12); right: turn.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        spacing: Style.space(1)
                        Label { width: parent.width; text: modelData.name; font.pixelSize: Style.subtitle }
                        Label { width: parent.width; text: modelData.detail; font.pixelSize: Style.caption; dim: Style.textDim; wrapMode: Text.Wrap; maximumLineCount: 3 }
                    }
                    ActionButton {
                        id: turn
                        keyboard: true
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
