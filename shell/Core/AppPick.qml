// Which app opens a file or a link, when an app asks (xdg-desktop-portal's AppChooser, through
// default/portal/core.py): the apps it offers by icon and name, the last one you chose first and chosen from the
// start, so Open always opens something. Up and down move, a click chooses, a double click opens. See
// docs/approvals.md.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

ListView {
    id: pick
    required property var approvals
    readonly property var apps: approvals.chooseApps ?? []
    readonly property string picked: apps.length ? apps[Math.max(0, Math.min(apps.length - 1, currentIndex))] : ""
    signal opened()
    // Rings for the keyboard's place are not needed: the chosen row is lit, and it is the one Open opens.
    height: Math.min(apps.length, 6) * Style.rowHeightCompact
    clip: true
    interactive: contentHeight > height
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
    highlightMoveDuration: 0
    model: apps
    currentIndex: 0
    Connections { target: pick.approvals; function onChooseFifoChanged() { pick.currentIndex = 0; } }

    function entry(id) { return id ? (DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id)) : null; }
    function nameOf(id) { return entry(id)?.name ?? id.replace(/^.*\./, ""); }
    function move(key) {
        if (!apps.length) return;
        if (key === Qt.Key_Down) currentIndex = Math.min(apps.length - 1, currentIndex + 1);
        else if (key === Qt.Key_Up) currentIndex = Math.max(0, currentIndex - 1);
        positionViewAtIndex(currentIndex, ListView.Contain);
    }

    delegate: Pressable {
        id: row
        required property string modelData
        required property int index
        readonly property bool on: pick.currentIndex === index
        width: pick.width; height: Style.rowHeightCompact
        radius: Style.slotRadius
        color: pressed ? Theme.tint(Style.fillPressed) : on ? Theme.accentTint(Style.fillSelected) : hovered ? Theme.tint(Style.fillHover) : "transparent"
        accessibleName: pick.nameOf(modelData)
        property real clickedAt: 0
        onClicked: {   // a second click on the same row, soon after: open it
            const twice = row.on && Date.now() - clickedAt < 450;
            pick.currentIndex = index; clickedAt = Date.now();
            if (twice) pick.opened();
        }
        AppIcon {
            id: icon
            anchors { left: parent.left; leftMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            size: Style.space(24)
            name: pick.nameOf(row.modelData)
            source: { const e = pick.entry(row.modelData); return e && e.icon ? Quickshell.iconPath(e.icon, true) : ""; }
        }
        Label {
            anchors { left: icon.right; leftMargin: Style.space(12); right: last.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            text: pick.nameOf(row.modelData)
            font.weight: row.on ? Font.Medium : Font.Normal
        }
        Label {
            id: last
            anchors { right: parent.right; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
            visible: row.modelData === pick.approvals.chooseLast && pick.apps.length > 1
            width: visible ? implicitWidth : 0
            text: Words.tr("Last used")
            dim: Style.textDim; font.pixelSize: Style.caption
        }
    }
}
