// The selected capture: its picture, what it is in words (kind, when, length, size in tabular figures), and the
// verbs for it. Moving it to the Trash asks first, in place. What a verb said shows at the foot: grey when it
// went well, red only when it failed.
import QtQuick
import "../Look"
import "../Parts"

Flickable {
    id: pane
    property var library
    readonly property var capture: library ? library.current : null
    readonly property bool picture: library ? library.isPicture(capture) : false
    signal blur()
    clip: true
    contentWidth: width
    contentHeight: Math.max(height, capture ? body.height : 0)
    boundsBehavior: Flickable.StopAtBounds
    flickableDirection: Flickable.VerticalFlick
    function page(direction) {
        contentY = Math.max(0, Math.min(contentHeight - height, contentY + direction * Math.max(1, height - Sizes.verbHeight)));
    }
    function revealEnd() {
        // A reply can replace a short confirmation with the full action list in one frame.
        body.forceLayout();
        contentY = Math.max(0, contentHeight - height);
    }
    Connections {
        target: pane.library
        function onSelectedChanged() { pane.contentY = 0; }
        function onAskingChanged() { if (pane.library.asking) Qt.callLater(pane.revealEnd); }
        function onSaidChanged() { if (pane.library.said) Qt.callLater(pane.revealEnd); }
    }
    Connections {
        target: pane.Window.window
        function onActiveFocusItemChanged() {
            const item = pane.Window.window?.activeFocusItem;
            if (!item || (item.parent !== verbs && item.parent !== confirm)) return;
            const top = item.mapToItem(pane.contentItem, 0, 0).y;
            if (top < pane.contentY) pane.contentY = Math.max(0, top - Style.stepHair);
            else if (top + item.height > pane.contentY + pane.height)
                pane.contentY = Math.min(pane.contentHeight - pane.height, top + item.height + Style.stepHair - pane.height);
        }
    }

    // Nothing yet: say how captures get here.
    Column {
        visible: !pane.capture && pane.library && pane.library.loaded
        // A comfortable line, centred, however wide the window is.
        width: Math.min(parent.width, Style.space(420))
        anchors { horizontalCenter: parent.horizontalCenter; verticalCenter: parent.verticalCenter }
        spacing: Style.stepItem
        Mark { anchors.horizontalCenter: parent.horizontalCenter; glyph: "shot"; size: Style.space(28); color: Theme.tint(Style.textFaint) }
        Label {
            width: parent.width; horizontalAlignment: Text.AlignHCenter
            text: Words.tr("Nothing captured yet")
            font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
        }
        Centred {
            width: parent.width
            text: Words.tr("Take an area with Super+Shift+4, or press a button above. Screenshots and recordings land here, newest first.")
            dim: Style.textDim; font.pixelSize: Style.caption
        }
    }

    Column {
        id: body
        visible: !!pane.capture
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
        spacing: Style.stepItem

        Item {
            id: preview
            width: parent.width
            height: Sizes.preview
            Rectangle { anchors.fill: parent; color: Theme.tint(Style.fillField) }
            Image {
                id: big
                anchors.fill: parent
                // A picture as itself (sharp at the pane's size); a video by its frame.
                source: !pane.capture ? "" : pane.picture ? "file://" + pane.capture.path : pane.capture.thumb ? "file://" + pane.capture.thumb : ""
                sourceSize.width: Math.round(preview.width * 2)
                // Its whole picture; one of the pane's own shape, give or take a few points, fills it to the edges.
                readonly property real off: implicitWidth > 0 && implicitHeight > 0 ? (implicitWidth / implicitHeight) / (width / height) : 0
                fillMode: off > 0.95 && off < 1.05 ? Image.PreserveAspectCrop : Image.PreserveAspectFit
                clip: fillMode === Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                smooth: true
                mipmap: true
            }
            Pressable {
                visible: !pane.picture
                anchors.centerIn: parent
                width: Style.space(48); height: width; radius: width / 2
                color: pressed ? Qt.rgba(0, 0, 0, 0.7) : Qt.rgba(0, 0, 0, Sizes.scrimChip)
                accessibleName: Words.tr("Play")
                onClicked: pane.library.act("open")
                Mark { anchors.centerIn: parent; glyph: "play"; size: Style.icon; color: "white" }
            }
            MouseArea {
                anchors.fill: parent
                z: -1
                cursorShape: Qt.PointingHandCursor
                onDoubleClicked: pane.library.act("open")
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: -Sizes.previewRadius
                radius: Sizes.previewRadius * 2
                color: "transparent"
                border.width: Sizes.previewRadius
                border.color: Theme.background
            }
        }

        Column {
            width: parent.width
            spacing: Style.stepHair
            topPadding: Style.stepTight
            Label {
                width: parent.width
                text: pane.library ? pane.library.kindWord(pane.capture) : ""
                font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                text: pane.library ? pane.library.facts(pane.capture) : ""
                dim: Style.textDim; font.pixelSize: Style.caption
            }
            Label {
                width: parent.width
                text: pane.capture ? pane.library.name(pane.capture.path) : ""
                elide: Text.ElideMiddle
                dim: Style.textFaint; font.pixelSize: Style.caption
            }
        }

        Item { width: 1; height: Style.stepTight }

        // Their marks stand on the pane's edge, like its words; a verb's light reaches a little past them.
        Column {
            id: verbs
            x: -Style.stepItem
            width: parent.width + Style.stepItem * 2
            spacing: Style.rowGap
            visible: pane.library && pane.library.asking === ""
            Verb { visible: pane.picture; glyph: "edit"; text: Words.tr("Mark up"); onClicked: pane.library.act("markup") }
            Verb { visible: !pane.picture; glyph: "play"; text: Words.tr("Play"); keys: "Enter"; onClicked: pane.library.act("open") }   // words: keys, as printed on them
            Verb { glyph: "copy"; text: Words.tr("Copy"); keys: "Super C"; onClicked: pane.library.act("copy") }   // words: keys, as printed on them
            Verb { visible: pane.picture; glyph: "quote"; text: Words.tr("Copy text"); onClicked: pane.library.act("text") }
            Verb { visible: pane.picture; glyph: "blur"; text: Words.tr("Blur faces and numbers"); keys: "B"; onClicked: pane.blur() }
            Verb { visible: !pane.picture; glyph: "trim"; text: Words.tr("Trim"); onClicked: pane.library.act("trim") }
            Verb { glyph: "smaller"; text: Words.tr("Make smaller"); onClicked: pane.library.act("smaller") }
            Verb { glyph: "send"; text: Words.tr("Share nearby"); onClicked: pane.library.act("share") }
            Verb { glyph: "folder"; text: Words.tr("Show in Files"); onClicked: pane.library.act("show") }
            Verb { glyph: "trash"; text: Words.tr("Move to Trash"); keys: "Delete"; onClicked: pane.library.asking = "delete" }   // words: keys, as printed on them
        }

        // Moving to the Trash, asked in place of the verbs. The red is for the verb that takes it away.
        Column {
            id: confirm
            width: parent.width
            spacing: Style.stepItem
            visible: pane.library && pane.library.asking === "delete"
            Label {
                width: parent.width
                wrapMode: Text.Wrap; elide: Text.ElideNone
                text: pane.capture ? Words.tr("Move “{name}” to the Trash? Files can put it back.", { name: pane.library.name(pane.capture.path) }) : ""
                font.pixelSize: Style.body
            }
            Verb { x: -Style.stepItem; width: parent.width + Style.stepItem * 2; glyph: "trash"; text: Words.tr("Move to Trash"); keys: "Enter"; danger: true; onClicked: pane.library.act("delete") }   // words: keys, as printed on them
            Verb { x: -Style.stepItem; width: parent.width + Style.stepItem * 2; glyph: "cross"; text: Words.tr("Keep it"); keys: "Esc"; onClicked: pane.library.asking = "" }   // words: keys, as printed on them
        }

        // What the last verb said, under the verbs, so it never covers one.
        Label {
            visible: !!text
            width: parent.width
            wrapMode: Text.WordWrap; elide: Text.ElideNone
            maximumLineCount: 3
            text: pane.library ? pane.library.said : ""
            color: pane.library && pane.library.saidBad ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            font.pixelSize: Style.caption
            opacity: text ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
        }
    }

    // Said with nothing selected (text copied from the screen into an empty library).
    Centred {
        visible: !pane.capture
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        text: pane.library ? pane.library.said : ""
        color: pane.library && pane.library.saidBad ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
        font.pixelSize: Style.caption
    }
}
