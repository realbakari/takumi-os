// One moment of the day: when, what it is (a file, a copy, a message, an app), where it came from, and what can be
// done with it. The hour it starts heads it when it is the first of that hour. The chosen one has the Palette's
// wash and its accent rail, and its buttons; under the pointer any row shows them. What an action did stays under
// the row in words: grey when done, amber when it waits on you (a disk to plug in), red only when it failed.
import QtQuick
import Quickshell
import Quickshell.Widgets
import "../../Look"
import "../../Parts"

Item {
    id: row
    required property var modelData
    required property int index
    property var earlier: null                        // EarlierModel
    readonly property bool chosen: !!earlier && index === earlier.selected
    readonly property var said: earlier ? (earlier.outcome[earlier.keyOf(modelData)] ?? null) : null
    readonly property bool working: !!said && said.state === "working"
    readonly property string iconPath: {
        const i = modelData.icon ?? "";
        return !i ? "" : i.startsWith("/") ? "file://" + i : i.includes("://") ? i : Quickshell.hasThemeIcon(i) ? Quickshell.iconPath(i, true) : "";
    }
    // Local sizes, from the shell's scale (the shared Look is for every app, so Earlier keeps its own here).
    readonly property int timeColumn: Style.space(64)
    readonly property int headingHeight: Style.space(30)
    readonly property int saidHeight: Style.space(30)

    height: (modelData.heading ? headingHeight : 0) + Style.rowHeight + (said && said.words !== "" ? saidHeight : 0)
    width: ListView.view ? ListView.view.width : 0

    signal chose()
    signal acted(int i)
    signal chore(var argv)

    // The hour, on the calm scale the day is read by.
    Label {
        visible: row.modelData.heading
        x: Style.space(12); y: Style.space(10)
        width: row.timeColumn - Style.space(12)
        horizontalAlignment: Text.AlignRight
        micro: true
        text: Style.formatTime(new Date(row.modelData.t * 1000)).replace(/:\d\d/, ":00")
        Accessible.role: Accessible.Heading
    }

    Rectangle {
        id: plate
        y: row.modelData.heading ? row.headingHeight : 0
        width: parent.width; height: Style.rowHeight
        radius: Style.rowRadius
        color: area.pressed ? Theme.tint(Style.fillPressed) : row.chosen ? Theme.tint(Style.fillCurrent) : hover.hovered ? Theme.tint(Style.fillHover) : "transparent"
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        Accessible.role: Accessible.ListItem
        Accessible.name: [Style.formatTime(new Date(row.modelData.t * 1000)), row.modelData.title, row.modelData.detail].filter(s => s).join(", ")
        // The rail: the one accent on the row, as in the Palette. It jumps with the choice; it never travels.
        Rectangle {
            visible: row.chosen
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(2); height: parent.height - Style.space(16); radius: width / 2
            color: Theme.accent
        }
        HoverHandler { id: hover }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.chose()
            onDoubleClicked: { row.chose(); row.acted(0); }
        }
        Label {
            id: when
            x: 0; width: row.timeColumn
            anchors.verticalCenter: parent.verticalCenter
            horizontalAlignment: Text.AlignRight
            text: Style.formatTime(new Date(row.modelData.t * 1000))
            font.pixelSize: Style.caption
            dim: Style.textMicro
        }
        Item {
            id: slot
            x: row.timeColumn + Style.space(12)
            anchors.verticalCenter: parent.verticalCenter
            width: Style.icon; height: Style.icon
            IconImage { anchors.fill: parent; source: row.iconPath; visible: row.iconPath !== "" }
            Icon { anchors.centerIn: parent; visible: row.iconPath === ""; name: row.modelData.glyph || "history"; size: Style.icon }
        }
        Column {
            anchors { left: slot.right; leftMargin: Style.space(12); right: buttons.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            spacing: Style.space(1)
            Label { width: parent.width; text: row.modelData.title; font.pixelSize: Style.subtitle }
            Label { width: parent.width; visible: text !== ""; text: row.modelData.detail; font.pixelSize: Style.caption; dim: Style.textDim }
        }
        // What can be done: the chosen moment's, or the one under the pointer.
        Row {
            id: buttons
            anchors { right: parent.right; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            spacing: Style.space(6)
            visible: row.chosen || hover.hovered
            Repeater {
                model: row.chosen || hover.hovered ? row.modelData.actions : []
                delegate: ActionButton {
                    required property var modelData
                    required property int index
                    text: modelData.label
                    picked: row.chosen && row.earlier.action === index
                    enabled: row.earlier.busy === ""
                    onClicked: { row.chose(); row.acted(index); }
                }
            }
        }
    }

    // What the action did, in words, with what comes next (the copy it saved).
    Row {
        visible: !!row.said && row.said.words !== ""
        x: row.timeColumn + Style.space(12) + Style.icon + Style.space(12)
        y: plate.y + plate.height + Style.space(2)
        height: row.saidHeight - Style.space(4)
        spacing: Style.space(10)
        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: row.said ? row.said.words : ""
            font.pixelSize: Style.caption
            color: !row.said ? Theme.foreground
                 : row.said.state === "failed" ? Theme.danger
                 : row.said.state === "waits" ? Theme.waiting
                 : Theme.withAlpha(Theme.foreground, Style.textDim)
            Behavior on color { ColorAnimation { duration: Style.recolor } }
        }
        ActionButton {
            visible: !!row.said && row.said.saved !== ""
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "Open the copy"
            onClicked: row.chore(["takumi", "earlier", "file", row.said.saved])
        }
        ActionButton {
            visible: !!row.said && row.said.saved !== ""
            anchors.verticalCenter: parent.verticalCenter
            quiet: true
            text: "Show in Files"
            onClicked: row.chore(["takumi", "earlier", "file", "--show", row.said.saved])
        }
    }
}
