// The rail, in a narrow window: one row over the page. On the left the phone's name, whether it is here and its
// battery; on the right the sections as their marks, with their counts, and "This phone", which opens the rail as
// a page of its own (ringing it, the clipboard, forgetting it). The section open is the accent's mark on a faint wash.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: strip
    property var ps: null
    readonly property var p: ps ? ps.phone : null
    readonly property bool low: !!p && p.charge !== null && p.charge !== undefined && p.charge <= Sizes.low && !p.charging
    implicitHeight: Sizes.navRow

    component Tab: Pressable {
        id: tab
        property string section: ""
        property string glyph: "cmd"
        property string title: ""
        property string count: ""
        width: Math.max(Sizes.navRow, tabRow.implicitWidth + Style.stepItem * 2)
        height: Sizes.navRow
        keyboard: true
        selected: !!strip.ps && strip.ps.section === section
        accessibleName: title + (count ? ", " + count : "")
        onClicked: strip.ps.go(section)
        Row {
            id: tabRow
            anchors.centerIn: parent
            spacing: Style.stepTight
            Icon {
                anchors.verticalCenter: parent.verticalCenter
                name: tab.glyph
                size: Style.icon
                color: tab.selected ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                visible: tab.count !== ""
                text: tab.count
                font.pixelSize: Style.micro
                dim: Style.textDim
            }
        }
    }

    Row {
        id: who
        anchors.left: parent.left
        anchors.right: tabs.left
        anchors.rightMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepSnug
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            // Tighter still, the battery keeps the room: its words say "Not connected" when the dot would.
            visible: who.width >= width + who.spacing + reading.implicitWidth
            width: Style.stepItem; height: width; radius: width / 2
            color: strip.ps && strip.ps.connected ? Theme.accent : Theme.tint(Style.textFaint)
        }
        Label {
            id: phoneName
            anchors.verticalCenter: parent.verticalCenter
            // With no room beside the tabs the name goes first.
            width: Math.max(0, Math.min(implicitWidth, who.width - Style.stepItem - who.spacing * 2 - reading.implicitWidth))
            visible: width > 0
            text: strip.p ? strip.p.name : ""
            font.pixelSize: Style.subtitle
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Label {
            id: reading
            anchors.verticalCenter: parent.verticalCenter
            text: !strip.ps ? "" : !strip.ps.connected ? Words.tr("Not connected")
                : strip.p && strip.p.charge !== null && strip.p.charge !== undefined ? strip.p.charge + "%" : Words.tr("Connected")
            font.pixelSize: Style.body
            color: strip.low ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim)
        }
    }

    Row {
        id: tabs
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.stepHair
        Tab {
            section: "messages"; glyph: "quote"; title: Words.tr("Messages")
            readonly property int unread: strip.ps ? strip.ps.threads.filter(t => !t.read && !t.mine).length : 0
            count: unread > 0 ? String(unread) : ""
        }
        Tab {
            section: "notifications"; glyph: "bell"; title: Words.tr("Notifications")
            count: strip.ps && strip.ps.notes.length > 0 ? String(strip.ps.notes.length) : ""
        }
        Tab { section: "photos"; glyph: "picture"; title: Words.tr("Photos") }
        Tab { section: "send"; glyph: "send"; title: Words.tr("Send") }
        Tab { section: "phone"; glyph: "phone"; title: Words.tr("This phone") }
    }
}
