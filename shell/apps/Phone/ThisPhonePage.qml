// This phone: what it is and how it is, its name, whether it is here, its mobile signal when it says, and the battery
// as the page's one large number (amber only when it is low and not charging); then what is done without a page of its
// own: ringing it, sharing the clipboard both ways, showing another paired phone, and forgetting it, asked twice.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var ps: null                  // PhoneState
    readonly property var p: ps ? ps.phone : null
    readonly property bool charged: !!p && !!ps && ps.connected && p.charge !== null && p.charge !== undefined
    readonly property bool low: !!ps && ps.low
    property bool forgetting: false
    onVisibleChanged: if (!visible) forgetting = false

    function key(event) {
        if (event.key === Qt.Key_Escape && forgetting) { forgetting = false; return true; }
        return false;
    }
    // takumi phone open ring: here, with the keys on the button that rings it.
    function ring() { ps.go("phone"); ringButton.forceActiveFocus(); }

    component Line: Rectangle { width: parent ? parent.width : 0; height: Style.hairline; color: Theme.tint(Style.lineHair) }

    Scroller {
        id: scroller
        anchors.fill: parent

        Column {
            x: Sizes.pad
            y: Sizes.pad
            width: Math.min(scroller.width - Sizes.pad * 2, Sizes.column)
            spacing: Style.stepRegion

            Item {
                width: parent.width
                height: Math.max(about.height, reading.height)
                Column {
                    id: about
                    anchors { left: parent.left; right: reading.left; rightMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                    spacing: Style.stepTight
                    Label {
                        width: parent.width
                        text: page.p ? page.p.name : ""
                        font.pixelSize: Style.heading
                        font.weight: Font.DemiBold
                    }
                    Row {
                        spacing: Style.stepSnug
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.stepItem; height: width; radius: width / 2
                            color: page.ps && page.ps.connected ? Theme.accent : Theme.tint(Style.textFaint)
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: page.ps && page.ps.connected ? Words.tr("Connected") : Words.tr("Not connected")
                            dim: Style.textDim
                        }
                        // The mobile signal, when the phone says: its bars and its network.
                        Item { visible: signalBars.visible || network.visible; width: Style.stepTight; height: 1 }
                        Row {
                            id: signalBars
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.stepHair
                            visible: !!page.p && page.ps.connected && page.p.signal !== null && page.p.signal !== undefined
                            Repeater {
                                model: 4
                                delegate: Rectangle {
                                    required property int index
                                    anchors.bottom: parent.bottom
                                    width: Style.stepTight
                                    height: Style.stepTight + index * Style.stepHair * 1.5
                                    radius: 1
                                    color: page.p && page.p.signal > index ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.tint(Style.signalOff)
                                }
                            }
                        }
                        Label {
                            id: network
                            anchors.verticalCenter: parent.verticalCenter
                            visible: text !== ""
                            text: page.p && page.ps.connected ? (page.p.network || "") : ""
                            dim: Style.textDim
                        }
                    }
                    // Every page says how to bring it back when it is not connected (PhoneState.why).
                    Label {
                        width: parent.width
                        visible: !!page.ps && !page.ps.connected
                        text: Words.tr("Open KDE Connect on it, on the same Wi-Fi as this computer.")
                        dim: Style.textDim
                        font.pixelSize: Style.caption
                        wrapMode: Text.Wrap
                    }
                }
                Column {
                    id: reading
                    visible: page.charged
                    width: visible ? implicitWidth : 0
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    Row {
                        anchors.right: parent.right
                        Label {
                            id: charge
                            text: page.charged ? String(page.p.charge) : ""
                            font.pixelSize: Style.display
                            font.weight: Font.DemiBold
                            color: page.low ? Theme.waitingText : Theme.foreground
                        }
                        Label {
                            anchors.baseline: charge.baseline
                            text: "%"
                            font.pixelSize: Style.subtitle
                            dim: Style.textDim
                        }
                    }
                    Label {
                        anchors.right: parent.right
                        text: page.p && page.p.charging ? Words.tr("Charging") : page.low ? Words.tr("Low: charge it soon") : Words.tr("Battery")
                        color: page.low ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                        font.pixelSize: Style.caption
                    }
                }
            }

            Column {
                width: parent.width
                spacing: Style.stepItem
                Button {
                    id: ringButton
                    visible: !!page.ps && page.ps.can("ring")
                    glyph: "bell"
                    text: Words.tr("Ring my phone")
                    onClicked: page.ps.ring()
                }
                Label {
                    width: parent.width
                    visible: !!page.ps && !page.ps.can("ring") && page.ps.connected
                    text: page.ps ? Words.tr("Ringing: {why}", { why: page.ps.why("ring") }) : ""
                    dim: Style.textDim
                    font.pixelSize: Style.caption
                    wrapMode: Text.Wrap
                }
                Label {
                    width: parent.width
                    visible: text !== ""
                    text: page.ps ? page.ps.saying : ""
                    color: page.ps && page.ps.saidBad && !page.ps.working ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }

            Column {
                width: parent.width
                Line { visible: clip.visible }
                Toggle {
                    id: clip
                    x: -Style.stepItem
                    width: parent.width + Style.stepItem * 2
                    visible: !!page.ps && page.ps.feature("clipboard") !== "no"
                    checked: !!page.p && page.p.clipboardBoth
                    title: Words.tr("Share clipboard both ways")
                    detail: !page.ps ? "" : page.ps.feature("clipboard") === "off" ? Words.tr("Off in KDE Connect: a switch here turns it on")
                        : checked ? Words.tr("What you copy here reaches {name} as you copy it, and its copies come here", { name: page.ps.name })
                        : Words.tr("Copies stay on each side; send one from Send when you choose")
                    onToggled: v => page.ps.setBoth(v)
                }
                // Another paired phone: shown instead, at a press.
                Repeater {
                    model: page.ps ? page.ps.phones.filter(x => !page.p || x.id !== page.p.id) : []
                    delegate: Column {
                        id: other
                        required property var modelData
                        width: parent.width
                        Line {}
                        Pressable {
                            x: -Style.stepItem
                            width: parent.width + Style.stepItem * 2
                            height: Style.rowHeight
                            keyboard: true
                            accessibleName: otherWords.text
                            onClicked: page.ps.choose(other.modelData.id)
                            Label {
                                id: otherWords
                                anchors { left: parent.left; leftMargin: Style.stepItem; right: onward.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                                text: other.modelData.connected ? Words.tr("Show {name}", { name: other.modelData.name }) : Words.tr("Show {name} · not connected", { name: other.modelData.name })
                            }
                            Icon {
                                id: onward
                                anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                                name: "chevron"; size: Style.iconSmall
                                color: Theme.withAlpha(Theme.foreground, Style.textDim)
                            }
                        }
                    }
                }
                Line {}
                Item {
                    width: parent.width
                    height: Style.stepGroup * 2 + Sizes.button
                    AppAction {
                        id: forget
                        visible: !page.forgetting
                        flat: true
                        x: -Style.stepItem
                        anchors.verticalCenter: parent.verticalCenter
                        width: forgetWords.implicitWidth + Style.stepItem * 2
                        height: Sizes.button
                        accessibleName: forgetWords.text
                        onClicked: page.forgetting = true
                        Label { id: forgetWords; anchors.centerIn: parent; text: page.ps ? Words.tr("Forget {name}…", { name: page.ps.name }) : ""; color: forget.ink }
                    }
                    Row {
                        visible: page.forgetting
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Style.stepItem
                        Button { text: Words.tr("Forget"); danger: true; onClicked: { page.forgetting = false; page.ps.forget(); } }
                        Button { text: Words.tr("Keep it"); onClicked: page.forgetting = false }
                    }
                }
            }
        }
    }
}
