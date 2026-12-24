import QtQuick
import "Bible.js" as Bible
import "Takumi/Look"
import "Takumi/Parts"
import "Takumi/Kata" as Kata

FocusScope {
    id: reader

    property string bookName: ""
    property int chapterNumber: 1
    property int chapterCount: 1
    property var verses: []
    property int highlightVerse: -1
    property int bookIndex: 0
    property var markedPlaces: []
    signal bookmarkRequested(int verseIndex)
    property real bodySize: 18
    property string previousLabel: ""
    property string nextLabel: ""

    signal previousRequested()
    signal nextRequested()
    signal verseShown(int index)
    signal locationRequested()

    readonly property bool compact: width < bodySize * 32
    readonly property real margin: compact ? Style.stepBlock : Style.space(54)
    readonly property real measure: Math.max(0, Math.min(bodySize * 34, width - margin * 2))
    readonly property real columnX: Math.round((width - measure) / 2)
    readonly property real gutter: Math.max(Style.space(38), Math.round(bodySize * 2))
    readonly property real textX: columnX + gutter
    readonly property real textWidth: Math.max(0, measure - gutter)
    readonly property bool pastHeader: page.headerItem ? page.contentY > page.originY + page.headerItem.height * 0.7 : false

    // ListView keeps a pixel offset across a reflow. Keep the reading
    // position by verse instead, after the delegates have their new heights.
    property int anchorVerse: -1
    onTextWidthChanged: {
        if (anchorVerse >= 0 && textWidth > 0 && pendingIndex < 0 && !page.moving)
            show(anchorVerse, "top");
    }
    function interruptJump() {
        settle.stop();
        pendingIndex = -1;
    }

    property int pendingIndex: -1
    property string pendingMode: "top"
    property int pendingPass: 0

    function focusReader() {
        page.forceActiveFocus();
    }

    function show(index, mode) {
        pendingIndex = Math.max(0, index);
        page.cancelFlick();
        anchorVerse = pendingIndex;
        pendingMode = mode || "top";
        pendingPass = 0;
        settle.stop();
        Qt.callLater(reader.applyPending);
    }

    function applyPending() {
        if (pendingIndex < 0)
            return;
        if (page.count === 0) {
            pendingIndex = -1;
            page.positionViewAtBeginning();
            return;
        }
        page.forceLayout();
        var target = Math.min(pendingIndex, page.count - 1);
        if (target === 0 && pendingMode !== "center")
            page.positionViewAtBeginning();
        else {
            page.positionViewAtIndex(target, pendingMode === "center" ? ListView.Center : ListView.Beginning);
            var item = page.itemAtIndex(target);
            if (item && item.y < page.contentY + bar.height)
                page.contentY = Math.max(page.originY, item.y - bar.height - Style.stepItem);
        }
        pendingPass += 1;
        if (pendingPass < 2)
            settle.restart();
        else
            pendingIndex = -1;
    }

    function scrollBy(delta) {
        interruptJump();
        var top = page.originY;
        var bottom = page.originY + Math.max(0, page.contentHeight - page.height);
        page.contentY = Math.max(top, Math.min(bottom, page.contentY + delta));
        rememberPosition();
    }

    // A key can be followed immediately by Bookmark, Zoom or Close. Keep
    // the visible verse in that same turn. A flick only commits at rest.
    function rememberPosition() {
        if (pendingIndex >= 0 || page.count === 0)
            return;
        page.forceLayout();
        var i = page.indexAt(Math.round(page.width / 2), page.contentY + (pastHeader ? bar.height : 0) + bodySize);
        if (i < 0 && page.headerItem && page.contentY < page.originY + page.headerItem.height)
            i = 0;
        if (i >= 0) {
            anchorVerse = i;
            verseShown(i);
        }
    }

    function finishScroll() {
        if (page.moving) {
            page.cancelFlick();
            rememberPosition();
        }
    }

    Timer {
        id: settle
        interval: 30
        repeat: false
        onTriggered: reader.applyPending()
    }

    ListView {
        id: page
        anchors.fill: parent
        clip: true
        focus: true
        activeFocusOnTab: true
        keyNavigationEnabled: false
        boundsBehavior: Flickable.StopAtBounds
        model: reader.verses
        Accessible.role: Accessible.Document
        Accessible.name: reader.bookName + " chapter " + reader.chapterNumber

        onMovementStarted: reader.interruptJump()
        onMovementEnded: reader.rememberPosition()

        Keys.onPressed: event => {
            var delta = 0;
            switch (event.key) {
            case Qt.Key_Down:
                delta = reader.bodySize * 3;
                break;
            case Qt.Key_Up:
                delta = -reader.bodySize * 3;
                break;
            case Qt.Key_PageDown:
                delta = page.height * 0.88;
                break;
            case Qt.Key_Space:
                delta = (event.modifiers & Qt.ShiftModifier) ? -page.height * 0.88 : page.height * 0.88;
                break;
            case Qt.Key_PageUp:
                delta = -page.height * 0.88;
                break;
            case Qt.Key_Home:
                reader.interruptJump();
                page.positionViewAtBeginning();
                reader.rememberPosition();
                event.accepted = true;
                return;
            case Qt.Key_End:
                reader.interruptJump();
                page.positionViewAtEnd();
                reader.rememberPosition();
                event.accepted = true;
                return;
            case Qt.Key_Left:
                reader.previousRequested();
                event.accepted = true;
                return;
            case Qt.Key_Right:
                reader.nextRequested();
                event.accepted = true;
                return;
            default:
                return;
            }
            reader.scrollBy(delta);
            event.accepted = true;
        }

        header: Item {
            width: page.width
            height: headCol.y + headCol.implicitHeight + Math.round(reader.bodySize * 2.2)

            Column {
                id: headCol
                x: reader.textX
                y: Math.round(reader.bodySize * (reader.compact ? 2.4 : 4.4))
                width: reader.textWidth
                spacing: Math.round(reader.bodySize * 0.3)

                Text {
                    width: parent.width
                    text: reader.bookName.toUpperCase()
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.family: "serif"
                    font.pixelSize: Math.round(reader.bodySize * 0.72)
                    font.letterSpacing: reader.bodySize * 0.18
                    color: Theme.accentText
                }

                Text {
                    text: reader.chapterNumber
                    textFormat: Text.PlainText
                    font.family: "serif"
                    font.weight: Font.Light
                    font.pixelSize: Math.round(reader.bodySize * 3.6)
                    color: Theme.foreground
                    Accessible.name: "Chapter " + reader.chapterNumber
                }

                Text {
                    width: parent.width
                    text: "Chapter " + reader.chapterNumber + " of " + reader.chapterCount + "  ·  " + reader.verses.length + (reader.verses.length === 1 ? " verse" : " verses")
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    font.pixelSize: Math.round(reader.bodySize * 0.68)
                    color: Theme.tint(Style.textDim)
                }

                Item {
                    width: 1
                    height: Math.round(reader.bodySize * 0.5)
                }

                Rectangle {
                    width: Math.round(reader.bodySize * 2.2)
                    height: 1
                    color: Theme.accentText
                    opacity: 0.55
                }
            }
        }

        delegate: Item {
            id: row
            required property int index
            required property var modelData
            width: page.width
            height: verse.implicitHeight + Math.round(reader.bodySize * 0.55)

            Verse {
                id: verse
                x: reader.columnX
                width: reader.measure
                number: row.index + 1
                content: row.modelData === undefined || row.modelData === null ? "" : String(row.modelData)
                marked: reader.markedPlaces.indexOf(Bible.keyFor(reader.bookIndex, reader.chapterNumber - 1, row.index)) >= 0
                onBookmarkRequested: reader.bookmarkRequested(row.index)
                highlighted: row.index === reader.highlightVerse
                bodySize: reader.bodySize
                gutter: reader.gutter
            }
        }

        footer: Item {
            width: page.width
            height: footCol.y + footCol.implicitHeight + Math.round(reader.bodySize * 4)

            Column {
                id: footCol
                x: reader.textX
                y: Math.round(reader.bodySize * 1.6)
                width: reader.textWidth
                spacing: Math.round(reader.bodySize * 0.9)

                Text {
                    width: parent.width
                    visible: reader.verses.length === 0
                    text: "This chapter has no verses in the bundled text."
                    wrapMode: Text.Wrap
                    font.family: "serif"
                    font.italic: true
                    font.pixelSize: reader.bodySize
                    color: Theme.tint(Style.textDim)
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.tint(Style.lineHair)
                }

                Flow {
                    width: parent.width
                    spacing: Style.stepItem

                    Kata.Verb {
                        visible: reader.previousLabel !== ""
                        text: "← " + reader.previousLabel
                        most: parent.width
                        flat: true
                        onClicked: reader.previousRequested()
                    }
                    Kata.Verb {
                        visible: reader.nextLabel !== ""
                        text: reader.nextLabel + " →"
                        most: parent.width
                        flat: true
                        onClicked: reader.nextRequested()
                    }
                }
            }
        }
    }

    Rectangle {
        id: bar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Math.round(reader.bodySize * 2.4)
        color: Theme.background
        opacity: reader.pastHeader ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity {
            NumberAnimation { duration: Style.quick }
        }

        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Theme.tint(Style.lineHair)
        }

        Pressable {
            anchors.centerIn: parent
            width: Math.min(bar.width - Style.space(24), barLabel.implicitWidth + Style.space(28))
            height: bar.height - Style.space(8)
            keyboard: true
            accessibleName: "Choose book and chapter, now reading " + reader.bookName + " " + reader.chapterNumber
            onClicked: reader.locationRequested()

            Text {
                id: barLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - Style.space(16))
                elide: Text.ElideRight
                text: reader.bookName.toUpperCase() + "   " + reader.chapterNumber
                textFormat: Text.PlainText
                font.family: "serif"
                font.pixelSize: Math.round(reader.bodySize * 0.68)
                font.letterSpacing: reader.bodySize * 0.14
                color: Theme.tint(Style.textDim)
            }
        }
    }

    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: 2
        color: Theme.accentTint(0.5)
        visible: page.activeFocus
    }
}
