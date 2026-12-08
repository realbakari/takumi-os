// The phone itself, on the left: its name, connected or not in plain words, the battery as the one large number
// (amber only when it is low and not charging), its mobile signal when it says; the sections; and at the foot the
// two things done without a page, ringing it and sharing the clipboard both ways, then forgetting it, asked twice.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: rail
    property var ps: null                  // PhoneState
    readonly property var p: ps ? ps.phone : null
    readonly property bool low: !!p && p.charge !== null && p.charge !== undefined && p.charge <= Sizes.low && !p.charging
    property bool forgetting: false
    property int ringFocus: ps ? ps.ringAsked : 0
    onRingFocusChanged: ringButton.forceActiveFocus()

    Column {
        id: upper
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        spacing: Style.stepRegion

        // Who it is, and whether it is here.
        Column {
            width: parent.width
            spacing: Style.stepTight
            Label {
                width: parent.width
                text: rail.p ? rail.p.name : ""
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
            }
            Row {
                spacing: Style.stepSnug
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.stepItem; height: width; radius: width / 2
                    color: rail.ps && rail.ps.connected ? Theme.accent : Theme.tint(Style.textFaint)
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: rail.ps && rail.ps.connected ? Words.tr("Connected") : Words.tr("Not connected")
                    dim: Style.textDim
                    font.pixelSize: Style.body
                }
            }
            Label {
                width: parent.width
                visible: !!rail.ps && !rail.ps.connected
                text: Words.tr("Open KDE Connect on it, on the same Wi-Fi as this computer.")
                dim: Style.textFaint
                font.pixelSize: Style.caption
                wrapMode: Text.Wrap
            }
        }

        // The battery: the number that matters, its unit dimmer.
        Row {
            visible: !!rail.p && rail.p.charge !== null && rail.p.charge !== undefined && rail.ps.connected
            spacing: Style.stepGroup
            Row {
                anchors.bottom: parent.bottom
                Label {
                    id: charge
                    text: rail.p && rail.p.charge !== null && rail.p.charge !== undefined ? String(rail.p.charge) : ""
                    font.pixelSize: Style.display
                    font.weight: Font.DemiBold
                    color: rail.low ? Theme.waiting : Theme.foreground
                }
                Label {
                    anchors.baseline: charge.baseline
                    text: "%"
                    font.pixelSize: Style.subtitle
                    color: Theme.withAlpha(rail.low ? Theme.waiting : Theme.foreground, Style.textFaint)
                }
            }
            Column {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.stepTight
                spacing: Style.stepHair
                Label {
                    text: rail.p && rail.p.charging ? Words.tr("Charging") : rail.low ? Words.tr("Low: charge it soon") : Words.tr("Battery")
                    dim: Style.textDim
                    color: rail.low ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.caption
                }
                // The mobile signal, when the phone says: its network and its bars.
                Row {
                    visible: !!rail.p && (rail.p.network || (rail.p.signal !== null && rail.p.signal !== undefined))
                    spacing: Style.stepSnug
                    Row {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Style.stepHair
                        spacing: Style.stepHair
                        visible: !!rail.p && rail.p.signal !== null && rail.p.signal !== undefined
                        Repeater {
                            model: 4
                            delegate: Rectangle {
                                required property int index
                                anchors.bottom: parent.bottom
                                width: Style.stepTight
                                height: Style.stepTight + index * Style.stepHair * 1.5
                                radius: 1
                                color: rail.p && rail.p.signal > index ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.tint(Style.signalOff)
                            }
                        }
                    }
                    Label {
                        text: rail.p ? (rail.p.network || "") : ""
                        visible: text !== ""
                        dim: Style.textFaint
                        font.pixelSize: Style.caption
                    }
                }
            }
        }

        // Another paired phone: shown instead, at a press.
        Repeater {
            model: rail.ps ? rail.ps.phones.filter(x => !rail.p || x.id !== rail.p.id) : []
            delegate: Pressable {
                required property var modelData
                width: upper.width
                height: Style.rowHeightCompact
                accessibleName: Words.tr("Show {name}", { name: modelData.name })
                onClicked: rail.ps.choose(modelData.id)
                Label {
                    anchors.left: parent.left
                    anchors.leftMargin: Style.stepGroup
                    anchors.right: parent.right
                    anchors.rightMargin: Style.stepGroup
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.connected ? Words.tr("Show {name}", { name: modelData.name }) : Words.tr("Show {name} · not connected", { name: modelData.name })
                    dim: Style.textDim
                    font.pixelSize: Style.body
                }
            }
        }

        Column {
            width: parent.width
            spacing: Style.rowGap
            NavRow {
                glyph: "quote"; title: Words.tr("Messages"); keys: "Ctrl 1"   // words: a key, as printed on it
                readonly property int unread: rail.ps ? rail.ps.threads.filter(t => !t.read && !t.mine).length : 0
                count: unread > 0 ? String(unread) : ""
                selected: !!rail.ps && rail.ps.section === "messages"
                onClicked: rail.ps.go("messages")
            }
            NavRow {
                glyph: "bell"; title: Words.tr("Notifications"); keys: "Ctrl 2"   // words: a key, as printed on it
                count: rail.ps && rail.ps.notes.length > 0 ? String(rail.ps.notes.length) : ""
                selected: !!rail.ps && rail.ps.section === "notifications"
                onClicked: rail.ps.go("notifications")
            }
            NavRow {
                glyph: "picture"; title: Words.tr("Photos"); keys: "Ctrl 3"   // words: a key, as printed on it
                selected: !!rail.ps && rail.ps.section === "photos"
                onClicked: rail.ps.go("photos")
            }
            NavRow {
                glyph: "send"; title: Words.tr("Send"); keys: "Ctrl 4"   // words: a key, as printed on it
                selected: !!rail.ps && rail.ps.section === "send"
                onClicked: rail.ps.go("send")
            }
        }
    }

    // --- At the foot ---

    Column {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: Style.stepGroup

        Button {
            id: ringButton
            visible: !!rail.ps && rail.ps.can("ring")
            glyph: "bell"
            text: Words.tr("Ring my phone")
            onClicked: rail.ps.ring()
        }
        Label {
            width: parent.width
            visible: !!rail.ps && !rail.ps.can("ring") && rail.ps.connected
            text: rail.ps ? Words.tr("Ringing: {why}", { why: rail.ps.why("ring") }) : ""
            dim: Style.textFaint
            font.pixelSize: Style.caption
            wrapMode: Text.Wrap
        }
        Toggle {
            x: -Style.stepGroup
            width: parent.width + Style.stepGroup * 2
            visible: !!rail.ps && rail.ps.feature("clipboard") !== "no"
            checked: !!rail.p && rail.p.clipboardBoth
            title: Words.tr("Share clipboard both ways")
            detail: !rail.ps ? "" : rail.ps.feature("clipboard") === "off" ? Words.tr("Off in KDE Connect: a switch here turns it on")
                  : checked ? Words.tr("What you copy here reaches {name} as you copy it, and its copies come here", { name: rail.ps.name })
                  : Words.tr("Copies stay on each side; send one from Send when you choose")
            onToggled: v => rail.ps.setBoth(v)
        }
        Item {
            width: parent.width
            height: Style.rowHeightCompact
            Label {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                visible: !rail.forgetting
                text: rail.ps ? Words.tr("Forget {name}…", { name: rail.ps.name }) : ""
                dim: Style.textFaint
                font.pixelSize: Style.caption
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -Style.stepItem
                    cursorShape: Qt.PointingHandCursor
                    onClicked: rail.forgetting = true
                }
            }
            Row {
                visible: rail.forgetting
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepItem
                Button { text: Words.tr("Forget"); danger: true; onClicked: { rail.forgetting = false; rail.ps.forget(); } }
                Button { text: Words.tr("Keep it"); onClicked: rail.forgetting = false }
            }
        }
    }
}
