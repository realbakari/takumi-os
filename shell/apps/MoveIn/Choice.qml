// A row to choose or to open: an icon, its name, a quieter line under it, and at its end a word, a size, a
// chevron (it opens a page) or a check (the one chosen). A row that cannot be chosen says why in its line.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property string icon: ""
    property string title: ""
    property string detail: ""
    property string tag: ""
    property bool tagWaits: false         // amber: the row waits on you
    property bool tagFails: false         // red: it failed
    property bool chosen: false
    property bool opens: false
    property bool compact: false
    width: parent ? parent.width : implicitWidth
    // A longer language wraps the detail onto a second line, and the row grows with it rather than cut it short.
    height: compact ? Style.rowHeightCompact : Math.max(detail !== "" ? Style.space(56) : Style.rowHeight, textCol.implicitHeight + Style.stepBlock * 2)
    selected: chosen
    opacity: enabled ? 1 : 0.5
    accessibleName: detail ? title + ", " + detail : title
    activeFocusOnTab: true
    Keys.onSpacePressed: row.clicked()
    Rectangle {
        anchors.fill: parent
        radius: row.radius
        color: "transparent"
        border.width: 2
        border.color: Theme.accentTint(Style.rimLit)
        visible: row.activeFocus
    }
    Icon {
        id: glyph
        visible: row.icon !== ""
        name: row.icon || "cmd"
        size: Style.icon
        color: row.chosen ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
        anchors.left: parent.left
        anchors.leftMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
    }
    Column {
        id: textCol
        anchors.left: glyph.visible ? glyph.right : parent.left
        anchors.leftMargin: Style.stepGroup
        anchors.right: end.left
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Label { width: parent.width; text: row.title; font.pixelSize: Style.subtitle }
        Label {
            width: parent.width
            visible: text !== ""
            text: row.detail
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            dim: Style.textDim
            font.pixelSize: Style.caption
            font.weight: Font.Normal
        }
    }
    Row {
        id: end
        anchors.right: parent.right
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepItem
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, row.width * 0.4)
            visible: text !== ""
            text: row.tag
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            horizontalAlignment: Text.AlignRight
            color: row.tagFails ? Theme.danger : row.tagWaits ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim)
            font.pixelSize: Style.caption
        }
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: row.chosen; name: "check"; size: Style.iconSmall; color: Theme.accent }
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: row.opens && !row.chosen; name: "chevron"; size: Style.iconSmall }
    }
}
