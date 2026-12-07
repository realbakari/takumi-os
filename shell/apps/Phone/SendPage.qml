// Send: files dropped here, chosen, or copied in Files go to the phone, which saves them and says so; and what you
// copied as text goes across ready to paste there. The drop area is the page's subject: it takes the accent's faint
// wash only while files are held over it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null
    readonly property string blocked: ps ? ps.why("send") : ""
    readonly property int copiedCount: ps ? ps.copied.length : 0

    function key(event) { return false; }

    PageHead {
        id: head
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        title: "Send"
        note: page.blocked === "" && page.ps ? "Files land in the phone's Downloads" : ""
    }

    Why {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.bottom: parent.bottom
        visible: page.blocked !== ""
        glyph: "send"
        title: !page.ps ? "" : page.ps.connected ? "Sending is not shared here" : page.ps.name + " is not connected"
        detail: page.blocked
        verb: page.ps && page.ps.connected && page.ps.feature("send") === "off" ? "Turn on sending" : ""
        verbGlyph: "toggle"
        onAct: page.ps.turnOn("send")
    }

    Column {
        visible: page.blocked === ""
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: head.bottom
        anchors.topMargin: Style.stepGroup
        spacing: Style.stepRegion

        Rectangle {
            id: zone
            width: parent.width
            height: Sizes.dropHeight
            radius: Style.tileRadius
            color: drop.containsDrag ? Theme.accentTint(Style.fillSelected) : Theme.tint(Style.fillField * 0.6)
            border.width: 1
            border.color: drop.containsDrag ? Theme.withAlpha(Theme.accent, 0.6) : Theme.tint(Style.lineHair)
            Behavior on color { ColorAnimation { duration: Style.recolor } }
            DropArea {
                id: drop
                anchors.fill: parent
                keys: ["text/uri-list"]
                onDropped: d => {
                    const files = (d.urls ?? []).map(u => String(u)).filter(u => u.startsWith("file://"))
                        .map(u => decodeURIComponent(u.replace(/^file:\/\/(localhost)?/, "")));
                    if (files.length) { page.ps.sendFiles(files); d.accept(); }
                }
            }
            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - Style.stepRegionWide * 2, Sizes.line)
                spacing: Style.stepBlock
                Icon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "send"
                    size: Style.icon
                    color: drop.containsDrag ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: drop.containsDrag ? "Let go to send to " + (page.ps ? page.ps.name : "")
                        : "Drop files here to send them to " + (page.ps ? page.ps.name : "")
                    font.pixelSize: Style.title
                }
                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    glyph: "folder"
                    text: "Choose files…"
                    onClicked: page.ps.chooseFiles()
                }
            }
        }

        // What you copied: files from Files, and text.
        Column {
            width: parent.width
            spacing: Style.stepItem
            Label { text: "What you copied"; micro: true }
            Item {
                width: parent.width
                height: Sizes.buttonBig
                Label {
                    anchors.left: parent.left
                    anchors.right: copiedButton.left
                    anchors.rightMargin: Style.stepBlock
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.copiedCount === 0 ? "No files copied. Copy some in Files with Super+C and they show here."
                        : page.copiedCount === 1 ? page.ps.copied[0].split("/").pop()
                        : page.copiedCount + " files copied in Files"
                    dim: page.copiedCount ? 1 : Style.textFaint
                    font.pixelSize: Style.body
                }
                Button {
                    id: copiedButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: page.copiedCount > 0
                    glyph: "send"
                    text: page.copiedCount === 1 ? "Send it" : "Send them"
                    onClicked: page.ps.sendCopied()
                }
            }
            Item {
                width: parent.width
                height: Sizes.buttonBig
                Label {
                    anchors.left: parent.left
                    anchors.right: clipButton.visible ? clipButton.left : parent.right
                    anchors.rightMargin: Style.stepBlock
                    anchors.verticalCenter: parent.verticalCenter
                    text: !page.ps ? "" : page.ps.can("clipboard") ? "Text or a link you copied, ready to paste on " + page.ps.name
                        : "The clipboard: " + page.ps.why("clipboard")
                    dim: page.ps && page.ps.can("clipboard") ? 1 : Style.textFaint
                    font.pixelSize: Style.body
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Button {
                    id: clipButton
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!page.ps && page.ps.can("clipboard")
                    glyph: "edit"
                    text: "Send the clipboard"
                    onClicked: page.ps.sendClipboard()
                }
            }
        }
    }
}
