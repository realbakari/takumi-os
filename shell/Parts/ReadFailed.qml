// What an app shows in place of its page when its first reading failed: never a blank window or a line that says
// it is loading forever. What could not be read, in words; the reason the command gave, quieter, kept to three
// lines; and Try again, the one action, which reads again. It stands where the page's content would start, as an
// empty state does, and is a Tab stop with the shared focus ring. The app keeps what it read before, when it read
// anything, so this shows only while there is nothing to show.
import QtQuick
import "../Look"

Column {
    id: failed
    property string title: ""
    property string why: ""                 // the command's own reason, its first line; "" when it gave none
    signal retry()
    spacing: Style.stepGroup
    width: parent ? Math.min(parent.width - Style.stepRegion * 2, Style.space(440)) : Style.space(440)
    Accessible.role: Accessible.AlertMessage
    Accessible.name: title + (why ? ". " + why : "")

    Icon { name: "warn"; size: Style.icon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
    Label {
        width: parent.width
        text: failed.title
        font.pixelSize: Style.title
        font.weight: Font.DemiBold
        wrapMode: Text.WordWrap
        elide: Text.ElideNone
    }
    Label {
        width: parent.width
        visible: text !== ""
        text: failed.why
        font.pixelSize: Style.body
        dim: Style.textDim
        wrapMode: Text.WordWrap
        maximumLineCount: 3
    }
    AppAction {
        primary: true
        width: again.implicitWidth + Style.stepBlock * 2
        height: Style.space(34)
        accessibleName: again.text
        onClicked: failed.retry()
        Label { id: again; anchors.centerIn: parent; text: Words.tr("Try again"); font.weight: parent.labelWeight; color: parent.ink }
    }
}
