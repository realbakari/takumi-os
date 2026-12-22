// The one row to choose or to open, for Setup's lists, Move in's pages and any list of a few: an optional icon,
// its name, a quieter line, and at its end a word or size, a chevron (it opens a page) or a check (the one chosen).
// Chosen is a faint wash of the accent and the accent's check, and nothing else: the icon stays ink. The check's
// room is kept while unchosen, so choosing never moves the words. The quieter line goes under the name; with
// beside, it sits after the name while it fits and wraps under it when it does not (a language's own name). It is
// never cut short: the row grows to hold it. A row that cannot be chosen goes faint, all but the line that says why.
// lit is the row the arrow keys rest on, in a list that keeps the focus; keyboard makes the row a Tab stop.
import QtQuick
import "../Look"

Pressable {
    id: row
    property string icon: ""
    property string title: ""
    property string detail: ""
    property string tag: ""
    property bool tagWaits: false         // amber: the row waits on you
    property bool tagFails: false         // red: it failed
    property bool chosen: false
    property bool lit: false
    property bool opens: false
    property bool compact: false
    property bool beside: false
    width: ListView.view ? ListView.view.width : parent ? parent.width : implicitWidth
    readonly property bool under: detail !== "" && (!beside || name.implicitWidth + Style.stepItem + fits.advanceWidth > texts.width)
    height: compact ? Style.rowHeightCompact
          : Math.max(detail !== "" && under ? Style.space(56) : Style.rowHeight, texts.height + Style.stepBlock * 2)
    selected: chosen
    color: pressed ? Theme.tint(Style.fillPressed) : chosen ? Theme.accentTint(Style.fillSelected)
         : enabled && (hovered || lit) ? Theme.tint(Style.fillHover) : "transparent"
    accessibleName: [title, detail, tag].filter(s => s).join(", ")
    Accessible.role: Accessible.RadioButton
    Accessible.checkable: true
    Accessible.checked: chosen
    TextMetrics { id: fits; font: about.font; text: row.detail }

    Icon {
        id: glyph
        visible: row.icon !== ""
        name: row.icon || "cmd"
        size: Style.icon
        color: Theme.withAlpha(Theme.foreground, row.chosen ? 1 : row.enabled ? Style.textDim : Style.textFaint)
        anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
    }
    Item {
        id: texts
        anchors { left: glyph.visible ? glyph.right : parent.left; leftMargin: Style.stepGroup
                  right: end.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        height: about.visible && row.under ? about.y + about.height : name.height
        // A long name (a disk's model) wraps to a second line rather than lose its end.
        Label { id: name; text: row.title; font.pixelSize: Style.subtitle; width: Math.min(implicitWidth, parent.width)
                dim: row.enabled ? 1 : Style.textFaint
                wrapMode: Text.Wrap; maximumLineCount: 2 }
        Label {
            id: about
            text: row.detail
            visible: text !== ""
            dim: Style.textDim
            font.pixelSize: row.beside ? Style.body : Style.caption
            font.weight: Font.Normal
            x: row.under ? 0 : name.width + Style.stepItem
            y: row.under ? name.height + Style.stepHair : name.baselineOffset - baselineOffset   // beside: on the first line
            width: row.under ? parent.width : Math.max(0, Math.min(fits.advanceWidth + 1, parent.width - x))
            wrapMode: row.under ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.under ? 3 : 1
            elide: Text.ElideRight
        }
    }
    Row {
        id: end
        anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        spacing: Style.stepItem
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, row.width * 0.4)
            visible: text !== ""
            text: row.tag
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            horizontalAlignment: Text.AlignRight
            color: row.tagFails ? Theme.dangerText : row.tagWaits ? Theme.waitingText : Theme.withAlpha(Theme.foreground, row.enabled ? Style.textDim : Style.textFaint)
            font.pixelSize: Style.caption
            font.features: { "tnum": 1 }
        }
        Item {
            visible: !row.opens || row.chosen
            anchors.verticalCenter: parent.verticalCenter
            width: Style.iconSmall; height: width
            Icon { anchors.centerIn: parent; name: "check"; size: Style.iconSmall; color: Theme.accent; opacity: row.chosen ? 1 : 0 }
        }
        Icon { anchors.verticalCenter: parent.verticalCenter; visible: row.opens && !row.chosen; name: "chevron"; size: Style.iconSmall
               color: Theme.withAlpha(Theme.foreground, Style.textDim) }
    }
}
