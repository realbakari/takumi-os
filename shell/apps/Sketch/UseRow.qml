// A verb in Use it, or a paper to choose: its mark, what it does in words, and its key when it has one. Red only for
// the one that replaces something kept; a verb that cannot run now is faint; the paper in use is the accent's.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property string glyph: "copy"
    property string text: ""
    property string keys: ""
    property bool danger: false
    property bool primary: false     // the one prominent action of a question: in the accent, a text button's corner
    property bool current: false     // the choice in use: its mark in the accent
    width: parent ? parent.width : implicitWidth
    implicitWidth: words.implicitWidth + Sizes.menuRow + Style.stepBlock * 2 + (hint.visible ? hint.implicitWidth + Style.stepGroup : 0)
    height: Sizes.menuRow
    radius: primary ? Style.buttonRadius : Style.concentric(Sizes.menuRadius, Style.stepTight)
    accessibleName: text
    color: primary ? (pressed ? Qt.darker(Theme.accent, 1.08) : Theme.accent)
         : pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(Style.fillHover) : "transparent"
    readonly property color ink: primary ? Theme.accentInk : danger ? Theme.danger : Theme.foreground

    Mark {
        id: mark
        visible: !row.primary && row.glyph !== ""
        anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        glyph: row.glyph
        size: Style.icon
        color: row.danger ? Theme.danger : row.current ? Theme.accent : Theme.withAlpha(Theme.foreground, row.enabled ? Style.textDim : Style.textFaint * 0.6)
    }
    Label {
        id: words
        x: row.primary ? Math.round((row.width - width) / 2) : mark.visible ? mark.x + mark.width + Style.stepGroup : Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, row.width - x - hint.implicitWidth - Style.stepBlock)
        text: row.text
        color: Theme.withAlpha(row.ink, row.enabled ? 1 : Style.textFaint)
        font.pixelSize: Style.body
        font.weight: row.primary ? Font.DemiBold : Font.Medium
    }
    Label {
        id: hint
        visible: !row.primary && text !== ""
        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        text: row.keys
        micro: true
        dim: Style.textFaint
    }
}
