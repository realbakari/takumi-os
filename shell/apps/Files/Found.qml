// What Ctrl+F finds: names in this folder and every folder below it holding the words typed, listed as takumi
// files find finds them, each with the folder it is in. The one the keys are on has the accent's rail; Enter
// opens it (a folder in this window, a file in its app), Shift+Enter or its folder button shows it in its folder
// with it chosen, and Escape comes back to the folder as it was. The pointer does the same: a press puts the keys
// on one, a double press opens it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: finds
    property var store: null
    readonly property string place: store ? store.placeName(store.folder) : ""
    readonly property int count: store ? store.found.count : 0
    readonly property bool roomy: width >= Sizes.nameRoom * 2      // room for a size and a time beside each name
    clip: true

    // --- What is happening, and the keys ---
    Column {
        id: said
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup }
        spacing: Style.stepHair
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            maximumLineCount: 3
            font.pixelSize: Style.caption
            dim: Style.textDim
            readonly property string words: finds.store ? finds.store.seekSaid : ""
            text: !finds.store ? ""
                : words === "" ? Words.tr("Type part of a name: {name} and every folder below it are looked in", { name: finds.place })
                : finds.count === 0 ? (finds.store.seekBusy ? Words.tr("Looking in {name} and below…", { name: finds.place })
                                                           : Words.tr("Nothing in {name} or below is called “{words}”", { name: finds.place, words: words }))
                : finds.store.seekMore ? Words.n(finds.count, "The first {n} found: add a word to find fewer", "The first {n} found: add a word to find fewer")
                : Words.n(finds.count, "{n} found", "{n} found") + (finds.store.seekBusy ? " · " + Words.tr("still looking") : "")
        }
        Label {
            width: parent.width
            visible: finds.count > 0
            wrapMode: Text.Wrap
            maximumLineCount: 3
            font.pixelSize: Style.caption
            dim: Style.textFaint
            text: Words.tr("Enter opens · Shift+Enter shows it in its folder · Escape comes back")
        }
    }

    ListView {
        id: hits
        anchors { left: parent.left; right: parent.right; top: said.bottom; bottom: parent.bottom; topMargin: Style.stepItem }
        clip: true
        model: finds.store ? finds.store.found : null
        currentIndex: finds.store ? finds.store.foundAt : -1
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: hitFollow.row(currentIndex)
        Follow { id: hitFollow; view: hits }
        Fades { view: hits }

        delegate: Item {
            id: hit
            required property string line
            required property int index
            readonly property var it: JSON.parse(line)
            readonly property bool here: finds.store.foundAt === index
            readonly property bool folder: it.kind === "folder"
            width: hits.width
            height: Sizes.foundRow

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: Style.stepTight
                anchors.rightMargin: Style.stepTight
                radius: Style.slotRadius
                color: hit.here ? Theme.accentTint(Style.fillSelected) : pointer.containsMouse ? Theme.tint(Style.fillHover) : "transparent"
            }
            Rectangle {
                anchors { left: parent.left; leftMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                width: Style.stepHair
                height: parent.height - Style.stepItem
                radius: width / 2
                color: Theme.accent
                visible: hit.here
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                onClicked: finds.store.foundAt = hit.index
                onDoubleClicked: finds.store.openFound(hit.index)
            }
            Kind {
                id: hitMark
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                item: hit.it
                side: Style.iconSmall
                small: true
                chosen: hit.here
            }
            FileName {
                id: hitName
                anchors { left: hitMark.right; leftMargin: Style.stepItem; right: hitEnd.left; rightMargin: Style.stepGroup; top: parent.top; topMargin: Style.stepSnug }
                height: implicitHeight
                name: hit.it.name
                folder: hit.folder
                dim: hit.it.hidden ? Style.textFaint : 1
                weight: hit.folder ? Font.DemiBold : Font.Medium
            }
            Label {
                anchors { left: hitName.left; right: hitName.right; top: hitName.bottom }
                text: Words.tr("in {folder}", { folder: hit.it.within === "" ? finds.place : hit.it.within })
                font.pixelSize: Style.caption
                dim: Style.textFaint
                elide: Text.ElideMiddle
            }
            // At the right: its folder button, on the one the keys are on, then its size and when it changed.
            Row {
                id: hitEnd
                anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                spacing: Style.stepGroup
                Pressable {   // keys: Shift+Enter
                    anchors.verticalCenter: parent.verticalCenter
                    visible: hit.here
                    width: Style.iconSlot
                    height: Style.iconSlot
                    radius: Math.min(height / 2, Style.buttonRadius)
                    accessibleName: Words.tr("Show it in its folder")
                    onClicked: finds.store.revealFound(hit.index)
                    Icon { anchors.centerIn: parent; name: "folder"; size: Style.iconSmall }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: finds.roomy
                    text: hit.folder ? "" : hit.it.kind === "link" ? Words.tr("nowhere") : finds.store.size(hit.it.size)
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: finds.roomy
                    text: finds.store.when(hit.it.modified)
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                }
            }
        }
    }
}
