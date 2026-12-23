// Which versions of Takumi itself the updates bring (takumi update follow): on, only those that passed every test;
// off, the newest at once. One row at the foot of the Updates window, the whole of it the switch. What it shows is
// what is kept (~/.config/takumi/updates), read again as it changes, so a change made elsewhere is seen.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"

Pressable {
    id: row
    signal changed()                       // chosen here: the window looks again
    property bool tested: true
    x: -Style.stepItem                     // its words on the column's edge, its light past it
    height: words.implicitHeight + Style.stepGroup * 2
    keyboard: true
    accessibleName: Words.tr("Only versions of Takumi that passed every test")
    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: tested
    Accessible.onToggleAction: row.flip()
    enabled: !setter.running
    onClicked: flip()
    function flip() { if (!setter.running) { setter.command = ["takumi", "update", "follow", tested ? "newest" : "tested"]; setter.running = true; } }

    FileView {
        id: kept
        path: Quickshell.env("HOME") + "/.config/takumi/updates"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: row.tested = text().split("\n")[0] !== "newest"
        onLoadFailed: row.tested = true
    }
    Process { id: setter; onExited: code => { kept.reload(); if (code === 0) row.changed(); } }

    Column {
        id: words
        anchors { left: parent.left; leftMargin: Style.stepItem; right: knob.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        spacing: Style.stepHair
        Label { width: parent.width; text: row.accessibleName; font.pixelSize: Style.subtitle; wrapMode: Text.WordWrap }
        Label {
            width: parent.width
            text: row.tested ? Words.tr("A new one reaches this computer once its tests have finished")
                             : Words.tr("A new one reaches this computer at once, tested or not")
            font.pixelSize: Style.caption
            dim: Style.textDim
            wrapMode: Text.WordWrap
        }
    }
    Switch {
        id: knob
        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        interactive: false
        checked: row.tested
    }
}
