import QtQuick
import "Takumi/Look"
import "Takumi/Parts"
import "Takumi/Kata" as Kata

FocusScope {
    id: lib

    property var model
    property int currentBook: 0
    property int currentChapter: 0
    property real bodySize: 18
    property bool showClose: false
    property int expanded: -1

    signal chosen(int book, int chapter)
    signal closeRequested()

    readonly property real pad: Style.space(18)
    readonly property real cell: Math.round(bodySize * 2.3)

    function fade(alpha) {
        return Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, alpha);
    }

    function focusCurrent() {
        list.currentIndex = currentBook;
        list.forceActiveFocus();
    }

    function reveal() {
        expanded = currentBook;
        Qt.callLater(function () {
            list.forceLayout();
            list.positionViewAtIndex(Math.max(0, lib.currentBook), ListView.Contain);
        });
    }

    function toggle(bookIndex, chapters) {
        if (chapters === 1) {
            lib.chosen(bookIndex, 0);
            return;
        }
        expanded = expanded === bookIndex ? -1 : bookIndex;
    }

    Item {
        id: topBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: lib.showClose ? closeVerb.implicitHeight + Style.space(16) : 0
        visible: lib.showClose

        Kata.Verb {
            id: closeVerb
            anchors.right: parent.right
            anchors.rightMargin: lib.pad
            anchors.verticalCenter: parent.verticalCenter
            text: "Close"
            flat: true
            small: true
            onClicked: lib.closeRequested()
        }
    }

    ListView {
        id: list
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: topBar.bottom
        anchors.bottom: parent.bottom
        clip: true
        focus: true
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        model: lib.model
        Accessible.name: "Books of the Bible"
        Keys.onReturnPressed: if (currentIndex >= 0) lib.toggle(currentIndex, lib.model.get(currentIndex).chapters)
        Keys.onEnterPressed: if (currentIndex >= 0) lib.toggle(currentIndex, lib.model.get(currentIndex).chapters)

        section.property: "testament"
        section.criteria: ViewSection.FullString
        section.delegate: Item {
            id: sec
            required property string section
            width: list.width
            height: Math.round(lib.bodySize * 2.6)

            Text {
                x: lib.pad
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Math.round(lib.bodySize * 0.5)
                text: sec.section.toUpperCase()
                font.pixelSize: Math.round(lib.bodySize * 0.6)
                font.letterSpacing: lib.bodySize * 0.16
                font.weight: Font.DemiBold
                color: lib.fade(0.65)
            }
        }

        delegate: Column {
            id: entry
            required property string name
            required property int chapters
            required property int bookIndex
            required property int index

            readonly property bool open: lib.expanded === bookIndex
            readonly property bool current: lib.currentBook === bookIndex

            width: list.width

            Pressable {
                id: bookRow
                width: entry.width
                height: Math.round(lib.bodySize * 2.4)
                keyboard: true
                selected: list.activeFocus && list.currentIndex === entry.index
                accessibleName: entry.name + ", " + entry.chapters + (entry.chapters === 1 ? " chapter" : " chapters") + (entry.chapters === 1 ? "" : (entry.open ? ", expanded" : ", collapsed"))
                onClicked: lib.toggle(entry.bookIndex, entry.chapters)
                onActiveFocusChanged: if (activeFocus) list.positionViewAtIndex(entry.index, ListView.Contain)

                Rectangle {
                    x: 0
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(3)
                    height: Math.round(parent.height * 0.5)
                    radius: width / 2
                    color: Theme.accentText
                    visible: entry.current
                }

                Text {
                    x: lib.pad
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(0, parent.width - lib.pad * 2 - meta.width - Style.space(8))
                    elide: Text.ElideRight
                    text: entry.name
                    textFormat: Text.PlainText
                    font.family: "serif"
                    font.pixelSize: Math.round(lib.bodySize * 0.92)
                    color: entry.current ? Theme.accentText : Theme.foreground
                }

                Row {
                    id: meta
                    anchors.right: parent.right
                    anchors.rightMargin: lib.pad
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(8)

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: entry.chapters
                        font.pixelSize: Math.round(lib.bodySize * 0.66)
                        color: lib.fade(0.64)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "›"
                        visible: entry.chapters > 1
                        rotation: entry.open ? 90 : 0
                        font.pixelSize: Math.round(lib.bodySize * 0.9)
                        color: lib.fade(0.45)
                        Behavior on rotation {
                            NumberAnimation { duration: Style.quick }
                        }
                    }
                }
            }

            Flow {
                x: lib.pad
                width: entry.width - lib.pad * 2
                visible: entry.open
                spacing: Style.space(4)
                bottomPadding: Math.round(lib.bodySize * 0.9)

                Repeater {
                    model: entry.open ? entry.chapters : 0

                    delegate: Pressable {
                        id: cellItem
                        required property int index
                        selected: entry.current && cellItem.index === lib.currentChapter
                        onActiveFocusChanged: {
                            if (!activeFocus) return;
                            var y = mapToItem(list, 0, 0).y;
                            if (y < 0) list.contentY += y;
                            else if (y + height > list.height) list.contentY += y + height - list.height;
                        }
                        width: lib.cell
                        height: Math.round(lib.cell * 0.82)
                        keyboard: true
                        accessibleName: entry.name + " chapter " + (cellItem.index + 1) + (cellItem.selected ? ", current" : "")
                        onClicked: lib.chosen(entry.bookIndex, cellItem.index)

                        Rectangle {
                            anchors.fill: parent
                            radius: Style.space(5)
                            color: cellItem.selected ? Theme.accentTint(0.22) : Qt.rgba(0, 0, 0, 0)
                            border.width: cellItem.selected ? 0 : 1
                            border.color: lib.fade(0.08)
                        }

                        Text {
                            anchors.centerIn: parent
                            text: cellItem.index + 1
                            font.family: "serif"
                            font.pixelSize: Math.round(lib.bodySize * 0.76)
                            color: cellItem.selected ? Theme.accentText : Theme.foreground
                        }
                    }
                }
            }
        }
    }
}
