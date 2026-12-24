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

    function focusCurrent() {
        focusBook(currentBook);
    }

    function focusBook(at) {
        list.currentIndex = Math.max(0, Math.min(at, list.count - 1));
        list.forceLayout();
        if (list.currentItem)
            list.currentItem.focusBook();
    }

    function enterChapters() {
        if (!list.currentItem)
            return;
        expanded = list.currentIndex;
        list.currentItem.focusChapter(expanded === currentBook ? currentChapter : 0);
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
        Keys.onUpPressed: lib.focusBook(currentIndex - 1)
        Keys.onDownPressed: lib.focusBook(currentIndex + 1)
        Keys.onRightPressed: lib.enterChapters()
        Keys.onLeftPressed: lib.expanded = -1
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
                color: Theme.tint(Style.textDim)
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

            function focusBook() {
                bookRow.forceActiveFocus();
            }

            function focusChapter(at) {
                var target = cells.itemAt(Math.max(0, Math.min(at, cells.count - 1)));
                if (target) {
                    grid.forceLayout();
                    target.forceActiveFocus();
                }
            }

            Pressable {
                id: bookRow
                width: entry.width
                height: Math.round(lib.bodySize * 2.4)
                keyboard: true
                selected: list.activeFocus && list.currentIndex === entry.index
                accessibleName: entry.name + ", " + entry.chapters + (entry.chapters === 1 ? " chapter" : " chapters") + (entry.chapters === 1 ? "" : (entry.open ? ", expanded" : ", collapsed"))
                onClicked: lib.toggle(entry.bookIndex, entry.chapters)
                onActiveFocusChanged: {
                    if (!activeFocus) return;
                    list.currentIndex = entry.index;
                    list.positionViewAtIndex(entry.index, ListView.Contain);
                }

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
                        color: Theme.tint(Style.textDim)
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "›"
                        visible: entry.chapters > 1
                        rotation: entry.open ? 90 : 0
                        font.pixelSize: Math.round(lib.bodySize * 0.9)
                        color: Theme.tint(Style.textDim)
                        Behavior on rotation {
                            NumberAnimation { duration: Style.quick }
                        }
                    }
                }
            }

            Flow {
                id: grid
                readonly property int columns: Math.max(1, Math.floor((width + spacing) / (lib.cell + spacing)))
                x: lib.pad
                width: entry.width - lib.pad * 2
                visible: entry.open
                spacing: Style.space(4)
                bottomPadding: Math.round(lib.bodySize * 0.9)

                Repeater {
                    id: cells
                    model: entry.open ? entry.chapters : 0

                    delegate: Pressable {
                        id: cellItem
                        required property int index
                        selected: entry.current && cellItem.index === lib.currentChapter
                        Keys.onRightPressed: entry.focusChapter(index + 1)
                        Keys.onLeftPressed: {
                            if (index === 0) bookRow.forceActiveFocus();
                            else entry.focusChapter(index - 1);
                        }
                        Keys.onDownPressed: entry.focusChapter(index + grid.columns)
                        Keys.onUpPressed: {
                            if (index < grid.columns) bookRow.forceActiveFocus();
                            else entry.focusChapter(index - grid.columns);
                        }
                        onActiveFocusChanged: {
                            if (!activeFocus) return;
                            var y = mapToItem(list, 0, 0).y;
                            var inset = grid.spacing * 2;
                            if (y < inset) list.contentY += y - inset;
                            else if (y + height + inset > list.height) list.contentY += y + height + inset - list.height;
                        }
                        width: lib.cell
                        height: Math.round(lib.cell * 0.82)
                        keyboard: true
                        accessibleName: entry.name + " chapter " + (cellItem.index + 1) + (cellItem.selected ? ", current" : "")
                        onClicked: lib.chosen(entry.bookIndex, cellItem.index)

                        radius: Style.space(5)
                        border.width: Style.hairline
                        border.color: selected ? Theme.accentText : Theme.tint(Style.lineHair)
                        Accessible.selected: selected

                        Text {
                            anchors.centerIn: parent
                            text: cellItem.index + 1
                            font.family: "serif"
                            font.pixelSize: Math.round(lib.bodySize * 0.76)
                            color: Theme.foreground
                            font.weight: cellItem.selected ? Font.Bold : Font.Normal
                        }
                    }
                }
            }
        }
    }
}
