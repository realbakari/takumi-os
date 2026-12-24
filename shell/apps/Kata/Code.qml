// Source to read, with line numbers: a file whole, or one still being written (live), whose lines arrive with add().
// Plain text; nothing in it is run. While it grows it keeps to the end only for a reader who is there already.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: code
    property string source: ""
    property string path: ""
    property bool live: false
    readonly property int count: lines.count
    color: Theme.surface
    radius: Style.rowRadius
    border.width: Style.hairline
    border.color: Theme.tint(Style.lineHair)

    ListModel { id: growing }
    function add(piece) {
        const follow = lines.atYEnd || lines.contentHeight <= lines.height;
        const parts = piece.split("\n");
        if (growing.count) growing.setProperty(growing.count - 1, "words", growing.get(growing.count - 1).words + parts.shift());
        growing.append(parts.map(words => ({ words })));
        if (follow) Qt.callLater(lines.positionViewAtEnd);
    }
    function restart(text) {
        growing.clear();
        if (text) add(text);
    }

    FocusRing { shown: lines.activeFocus }
    ListView {
        id: lines
        anchors.fill: parent
        anchors.margins: Style.stepGroup
        model: !code.visible ? [] : code.live ? growing : code.source.split("\n")
        clip: true
        activeFocusOnTab: true
        keyNavigationEnabled: false
        boundsBehavior: Flickable.StopAtBounds
        onModelChanged: if (code.live) positionViewAtEnd(); else positionViewAtBeginning()
        // Scroll from the reader's current position, even after using the wheel.
        function scrollBy(amount) {
            cancelFlick();
            contentY = Math.max(originY, Math.min(originY + contentHeight - height, contentY + amount));
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Up) scrollBy(-Style.stepRegion);
            else if (event.key === Qt.Key_Down) scrollBy(Style.stepRegion);
            else if (event.key === Qt.Key_PageUp) scrollBy(-height + Style.stepRegion);
            else if (event.key === Qt.Key_PageDown) scrollBy(height - Style.stepRegion);
            else if (event.key === Qt.Key_Home) positionViewAtBeginning();
            else if (event.key === Qt.Key_End) positionViewAtEnd();
            else return;
            event.accepted = true;
        }
        Accessible.role: Accessible.StaticText
        Accessible.name: code.path
        Follow { view: lines }
        Fades { view: lines; ground: Theme.surface }
        delegate: Row {
            id: line
            required property int index
            required property var model
            readonly property string said: (code.live ? model.words : model.modelData) ?? ""
            width: lines.width
            spacing: Style.stepGroup
            Label {
                id: number
                width: Style.space(48)
                text: String(line.index + 1)
                horizontalAlignment: Text.AlignRight
                tracked: false
                dim: Style.textDim
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
            }
            Label {
                width: Math.max(0, line.width - number.width - line.spacing)
                text: line.said || " "
                tracked: false
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                font.weight: Font.Normal
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }
    }
}
