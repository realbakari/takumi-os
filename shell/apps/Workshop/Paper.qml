// One change as a page: the file, where it is, how much, and the lines of it as they were written. The newest page is
// written as you watch; an older one lies behind it, further off and dimmer.
import QtQuick
import "../Look"
import "../Parts"
import "Read.js" as Read

Rectangle {
    id: paper
    property var store: null
    property var change: null                // a file event
    property string shown: "working"
    property string owner: ""
    property string doing: ""
    property bool front: false
    property real big: 1                     // its letters and lines on a big screen
    property real shade: 0                   // how far off it is
    property bool still: true                // flat and at its own size: turned or shrunk, its letters are drawn another way
    readonly property int letters: still ? Text.NativeRendering : Text.QtRendering
    readonly property real step: mono.advanceWidth("0")
    FontMetrics { id: mono; font.family: Style.monoFamily; font.pixelSize: Style.caption * paper.big }
    readonly property var lines: change && change.code ? change.code : []
    readonly property int written: lines.reduce((n, l) => n + (l[0] === "+" ? l.length : 0), 0)
    property real part: 1
    radius: Style.coreOpenRadius - Style.stepItem
    color: Theme.surface
    border { width: front ? Style.stepHair : Style.hairline; color: !front || shown === "rest" || shown === "ended" || shown === "stopped" ? Theme.tint(front ? 0.3 : Style.lineHair) : shown === "waiting" ? Theme.waiting : shown === "failed" ? Theme.danger : Theme.accent }
    clip: true
    NumberAnimation on part { id: type; from: 0; to: 1; duration: Style.duration(Sizes.typing); running: false }
    Component.onCompleted: if (front && store && !store.past && change && store.clock - change.t < 4) type.start()

    Item {
        id: top
        x: Style.stepBlock; y: Style.stepGroup; width: parent.width - x * 2; height: Math.round(Style.space(24) * paper.big)
        Label { id: file; renderType: paper.letters; anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, parent.width * 0.55); text: paper.change ? Read.name(paper.change.rel) : ""; font.pixelSize: Style.subtitle * paper.big; font.weight: Font.DemiBold; elide: Text.ElideMiddle }
        Label { renderType: paper.letters; anchors { left: file.right; leftMargin: Style.stepItem; right: count.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            text: paper.change ? Read.folder(paper.change.rel) : ""; font.pixelSize: Style.caption * paper.big; font.weight: Font.Normal; dim: Style.textDim; elide: Text.ElideMiddle }
        Label { id: count; renderType: paper.letters; anchors { right: parent.right; verticalCenter: parent.verticalCenter } font.pixelSize: Style.caption * paper.big; font.weight: Font.Normal; dim: Style.textDim
            text: !paper.change ? "" : !paper.front ? paper.store.ago(paper.store.t - paper.change.t) : paper.change.how === "gone" ? Words.tr("deleted") : paper.change.add === null || paper.change.add === undefined ? "" : "+" + paper.change.add + " −" + paper.change.del }
    }
    Column {
        id: code
        anchors { top: top.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right; margins: Style.stepHair }
        Repeater {
            model: paper.lines
            delegate: Rectangle {
                id: row
                required property string modelData
                required property int index
                readonly property string sign: modelData[0] ?? " "
                readonly property int before: { let n = 0; for (let i = 0; i < index; i++) if (paper.lines[i][0] === "+") n += paper.lines[i].length; return n; }
                width: code.width; height: Math.round(Sizes.line * paper.big)
                visible: y + height <= paper.height - code.y - (foot.visible ? foot.height : Style.stepItem)
                color: sign === "+" ? Theme.accentTint(0.13) : "transparent"
                Label {
                    readonly property int indent: row.modelData.length - 1 - row.modelData.slice(1).replace(/^\s+/, "").length
                    x: Style.stepBlock + indent * paper.step; width: parent.width - x - Style.stepBlock; height: parent.height
                    tracked: false; renderType: paper.letters
                    text: (row.sign !== "+" || paper.part >= 1 ? row.modelData.slice(1) : row.modelData.slice(1, 1 + Math.max(0, Math.round(paper.written * paper.part) - row.before))).replace(/^\s+/, "")
                    font.family: Style.monoFamily; font.pixelSize: Style.caption * paper.big; font.weight: Font.Normal
                    font.strikeout: row.sign === "-"
                    dim: row.sign === "+" ? 1 : Style.textDim
                }
            }
        }
        Label {
            visible: paper.lines.length === 0
            x: Style.stepBlock; width: parent.width - x * 2; wrapMode: Text.Wrap; topPadding: Style.stepItem
            font.pixelSize: Style.body * paper.big; font.weight: Font.Normal; dim: Style.textDim
            text: !paper.change ? "" : paper.change.how === "gone" ? Words.tr("The file is gone.") : paper.change.secret ? Words.tr("This file holds secrets, so its lines are not kept.") : Words.tr("Its lines were not seen: a command changed it, or the agent does not say.")
        }
    }
    Item {
        id: foot
        visible: paper.front
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.stepBlock; rightMargin: Style.stepBlock }
        height: Math.round(Sizes.sheetFoot * paper.big)
        Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Label { id: who; renderType: paper.letters; anchors.verticalCenter: parent.verticalCenter; text: paper.owner; font.pixelSize: Style.body * paper.big; font.weight: Font.DemiBold }
        Label { renderType: paper.letters; anchors { left: who.right; leftMargin: Style.stepItem; right: parent.right; verticalCenter: parent.verticalCenter }
            text: paper.doing; font.pixelSize: Style.caption * paper.big; font.weight: Font.Normal
            color: paper.shown === "waiting" ? Theme.waitingText : paper.shown === "failed" ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim) }
    }
    Rectangle { anchors.fill: parent; radius: parent.radius; color: Theme.background; opacity: paper.shade; visible: opacity > 0; Behavior on opacity { NumberAnimation { duration: Style.fade } } }
}
