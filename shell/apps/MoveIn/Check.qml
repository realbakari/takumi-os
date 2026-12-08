// A row to take or leave: a box, its name, where it goes, and its size at the end, the number in tabular
// figures and its unit dimmer, measured against its widest value so the column never shifts as sizes arrive.
import QtQuick
import "../Look"
import "../Parts"

Pressable {
    id: row
    property string title: ""
    property string detail: ""
    property bool taken: false
    property string value: ""             // "41.2"; "" while it is measured
    property string unit: ""
    property bool measuring: false
    signal toggled()
    width: parent ? parent.width : implicitWidth
    height: Math.max(detail !== "" ? Style.space(52) : Style.rowHeightCompact, textCol.implicitHeight + Style.stepBlock * 2)
    accessibleName: (taken ? Words.tr("{name}, chosen", { name: title }) : Words.tr("{name}, not chosen", { name: title })) + (value ? ", " + value + " " + unit : "")
    Accessible.role: Accessible.CheckBox
    Accessible.checked: taken
    activeFocusOnTab: true
    onClicked: row.toggled()
    Keys.onSpacePressed: row.toggled()
    Rectangle {
        anchors.fill: parent
        radius: row.radius
        color: "transparent"
        border.width: 2
        border.color: Theme.accentTint(Style.rimLit)
        visible: row.activeFocus
    }
    // The box: filled with the accent when the row is taken. It changes at once: rows are ticked many in a row.
    Rectangle {
        id: box
        anchors.left: parent.left
        anchors.leftMargin: Style.stepGroup
        anchors.verticalCenter: parent.verticalCenter
        width: Style.icon
        height: Style.icon
        radius: Style.space(5)
        color: row.taken ? Theme.accent : "transparent"
        border.width: row.taken ? 0 : 1.5
        border.color: Theme.tint(Style.textFaint)
        Icon { anchors.centerIn: parent; visible: row.taken; name: "check"; size: Style.iconSmall; color: Theme.background }
    }
    Column {
        id: textCol
        anchors.left: box.right
        anchors.leftMargin: Style.stepGroup
        anchors.right: sizeSlot.left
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
            dim: Style.textFaint
            font.pixelSize: Style.caption
            font.weight: Font.Normal
        }
    }
    Item {
        id: sizeSlot
        anchors.right: parent.right
        anchors.rightMargin: Style.stepBlock
        anchors.verticalCenter: parent.verticalCenter
        width: widest.width
        height: parent.height
        TextMetrics { id: widest; font.family: Style.monoFamily; font.pixelSize: Style.body; text: "888.8 MB" }
        Row {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepTight
            visible: !row.measuring
            Label {
                anchors.baseline: unitLabel.baseline
                text: row.value
                font.family: Style.monoFamily
                font.pixelSize: Style.body
                dim: row.taken ? 1 : Style.textDim
            }
            Label {
                id: unitLabel
                anchors.verticalCenter: parent.verticalCenter
                text: row.unit
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                dim: Style.textFaint
            }
        }
        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: row.measuring
            text: Words.tr("Measuring")
            font.pixelSize: Style.caption
            dim: Style.textFaint
        }
    }
}
