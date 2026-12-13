// Local reading preferences belong to Ask. Each window type runs in its own
// process, so the extra motion constraint cannot change the rest of the shell.
import QtQuick
import QtCore as Core
import "../Look"
import "../Parts"

FocusScope {
    id: panel
    required property Talk talk
    signal dismiss()
    property url location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericConfigLocation) + "/takumi/ask.ini"
    readonly property int measure: Style.space([560, 740, 940][current])
    readonly property int current: saved.readingWidth === "narrow" ? 0 : saved.readingWidth === "wide" ? 2 : 1
    Core.Settings {
        id: saved
        location: panel.location
        property string readingWidth: "standard"
        property bool reduced: false
    }
    Binding { target: Style; property: "appReduceMotion"; value: saved.reduced }
    // Incoming decisions always take priority over reading preferences.
    Connections {
        target: panel.talk
        function onQuestionChanged() {
            if (panel.talk.question && panel.visible) panel.dismiss();
        }
    }
    Shortcut { sequence: "Escape"; enabled: panel.visible; onActivated: panel.dismiss() }
    onVisibleChanged: if (visible) Qt.callLater(() => {
        if (panel.visible) widths.itemAt(current)?.forceActiveFocus();
    })

    // Scroll the keyboard target into view even in the shortest window.
    function reveal(item) {
        const y = item.mapToItem(scroll.contentItem, 0, 0).y;
        const margin = Style.stepItem;
        if (y < scroll.contentY + margin) scroll.contentY = Math.max(0, y - margin);
        else if (y + item.height + margin > scroll.contentY + scroll.height)
            scroll.contentY = y + item.height + margin - scroll.height;
    }
    component Option: AppAction {
        id: option
        required property int index
        required property string modelData
        required property var choices
        required property string group
        flat: true
        height: AskStyle.button
        radius: Style.slotRadius
        accessibleName: group + " · " + modelData
        Accessible.role: Accessible.RadioButton
        Accessible.checkable: true
        Accessible.checked: selected
        color: down ? Theme.tint(Style.fillPressed) : selected ? Theme.accentTint(Style.fillTileOn)
            : hovered ? Theme.tint(Style.fillHover) : "transparent"
        onActiveFocusChanged: if (activeFocus) panel.reveal(this)
        function move(step) {
            const sibling = choices.itemAt((index + step + choices.count) % choices.count);
            sibling.forceActiveFocus();
            sibling.clicked();
        }
        Keys.onLeftPressed: move(-1)
        Keys.onRightPressed: move(1)
        Label {
            anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            height: AskStyle.button
            width: parent.width - Style.stepSnug
            text: option.modelData
            horizontalAlignment: Text.AlignHCenter
            font.weight: option.selected ? Font.DemiBold : Font.Normal
            font.pixelSize: Style.caption
            dim: option.selected ? 1 : Style.textDim
        }
    }
    Flickable {
        id: scroll
        anchors.fill: parent
        contentHeight: content.implicitHeight + AskStyle.pad * 2
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Column {
            id: content
            x: (parent.width - width) / 2
            y: AskStyle.pad
            width: Math.min(AskStyle.column, scroll.width - AskStyle.pad * 2)
            spacing: Style.stepGroup
            Item {
                width: parent.width
                height: done.height
                Label {
                    anchors { left: parent.left; right: done.left; verticalCenter: parent.verticalCenter }
                    text: Words.tr("Ask preferences")
                    font.pixelSize: Style.heading
                    font.weight: Font.DemiBold
                }
                AskButton {
                    id: done
                    anchors.right: parent.right
                    text: Words.tr("Done")
                    onClicked: panel.dismiss()
                    onActiveFocusChanged: if (activeFocus) panel.reveal(this)
                }
            }
            Rectangle {
                width: parent.width
                height: body.implicitHeight + Style.stepRegion * 2
                radius: Style.tileRadius
                color: Theme.surface
                border.width: Style.hairline
                border.color: Theme.tint(Style.lineHair)
                Column {
                    id: body
                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepRegion }
                    spacing: Style.stepGroup
                    Label { id: widthName; width: parent.width; text: Words.tr("Conversation width") }
                    Row {
                        width: parent.width
                        spacing: Style.stepSnug
                        Repeater {
                            id: widths
                            model: [Words.tr("Narrow"), Words.tr("Standard"), Words.tr("Wide")]
                            delegate: Option {
                                id: card
                                choices: widths
                                group: widthName.text
                                width: Math.floor((parent.width - parent.spacing * 2) / 3)
                                height: AskStyle.button + Style.space(64)
                                selected: index === panel.current
                                onClicked: saved.readingWidth = ["narrow", "standard", "wide"][index]
                                // Preview the same measure for messages and input.
                                Rectangle {
                                    anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepSnug }
                                    height: Style.space(58)
                                    color: Theme.background
                                    radius: Style.stepSnug
                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width * [0.5, 0.68, 0.86][card.index]
                                        spacing: Style.stepTight
                                        Rectangle {
                                            anchors.right: parent.right
                                            width: parent.width * 0.5; height: Style.stepSnug; radius: height / 2
                                            color: card.selected ? Theme.accent : Theme.tint(Style.textFaint)
                                        }
                                        Repeater {
                                            model: [1, 0.75]
                                            Rectangle {
                                                required property real modelData
                                                width: parent.width * modelData; height: Style.stepHair; radius: height / 2
                                                color: Theme.tint(Style.textFaint)
                                            }
                                        }
                                        Rectangle {
                                            width: parent.width; height: Style.stepItem; radius: height / 2
                                            color: Theme.tint(Style.fillCurrent)
                                        }
                                    }
                                }
                            }
                        }
                    }
                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
                    Label { id: motionName; width: parent.width; text: Words.tr("Motion") }
                    Row {
                        width: parent.width
                        spacing: Style.stepSnug
                        Repeater {
                            id: motions
                            model: [Words.tr("System"), Words.tr("Reduced")]
                            delegate: Option {
                                choices: motions
                                group: motionName.text
                                width: Math.floor((parent.width - parent.spacing) / 2)
                                selected: index === (saved.reduced ? 1 : 0)
                                onClicked: saved.reduced = index === 1
                            }
                        }
                    }
                    Label {
                        width: parent.width
                        font.pixelSize: Style.caption
                        font.weight: Font.Normal
                        dim: Style.textDim
                        wrapMode: Text.WordWrap
                        elide: Text.ElideNone
                        text: Style.systemReduceMotion ? Words.tr("Takumi is reducing motion across all apps.")
                            : Words.tr("Choose Reduced to limit movement in Ask only.")
                    }
                }
            }
        }
    }
}
