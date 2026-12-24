import QtQuick
import "Takumi/Look"
import "Takumi/Parts"
import "Takumi/Kata" as Kata

FocusScope {
    id: finder

    property string query: ""
    property var outcome: null
    property real bodySize: 18

    signal queryEdited(string text)
    signal submitted(string text)
    signal opened(int book, int chapter, int verse)
    signal closeRequested()

    readonly property real pad: Style.space(18)
    readonly property var rows: outcome && outcome.results ? outcome.results : []
    readonly property string kind: outcome ? outcome.kind : "empty"
    readonly property string status: {
        if (!outcome)
            return "";
        var lead = outcome.lead || 0;
        var shown = rows.length - lead;
        switch (kind) {
        case "empty":
            return "Search the whole text, or type a reference.";
        case "reference":
            if (rows.length === 0)
                return "";
            return "Enter opens " + (rows.length > 1 ? rows[0].label + "–" + (rows[rows.length - 1].verse + 1) : rows[0].label) + ".";
        case "phrase":
            return outcome.total + (outcome.total === 1 ? " verse" : " verses") + (outcome.total > shown ? "  ·  showing the first " + shown : "");
        case "words":
            return "No exact phrase. " + outcome.total + (outcome.total === 1 ? " verse contains" : " verses contain") + " all of these words" + (outcome.total > shown ? "  ·  first " + shown + " shown" : "") + ".";
        default:
            return outcome.message || "";
        }
    }

    function fade(alpha) {
        return Qt.rgba(Theme.foreground.r, Theme.foreground.g, Theme.foreground.b, alpha);
    }

    function focusInput() {
        input.forceActiveFocus();
        input.selectAll();
    }

    function focusResults() {
        if (rows.length === 0)
            return;
        results.currentIndex = Math.max(0, Math.min(results.currentIndex, rows.length - 1));
        results.forceActiveFocus();
    }

    function runExample(text) {
        input.text = text;
        finder.queryEdited(text);
        finder.submitted(input.text);
    }

    onQueryChanged: if (input.text !== query) input.text = query

    Column {
        id: top
        x: finder.pad
        y: finder.pad
        width: finder.width - finder.pad * 2
        spacing: Math.round(finder.bodySize * 0.6)

        Row {
            width: parent.width
            spacing: Style.space(8)

            Rectangle {
                id: field
                width: parent.width - closeVerb.width - parent.spacing
                height: Math.round(finder.bodySize * 2.4)
                radius: Style.space(8)
                color: Theme.background
                border.width: input.activeFocus ? 2 : 1
                border.color: input.activeFocus ? Theme.accentText : finder.fade(0.16)

                TextInput {
                    id: input
                    anchors.left: parent.left
                    anchors.right: clearSearch.left
                    anchors.leftMargin: Style.space(12)
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    clip: true
                    focus: true
                    activeFocusOnTab: true
                    selectByMouse: true
                    font.pixelSize: Math.round(finder.bodySize * 0.85)
                    color: Theme.foreground
                    selectionColor: Theme.accentTint(0.35)
                    selectedTextColor: Theme.foreground
                    Accessible.role: Accessible.EditableText
                    Accessible.name: "Search a phrase or a reference"
                    onTextEdited: finder.queryEdited(text)
                    onAccepted: finder.submitted(input.text)
                    Keys.onDownPressed: finder.focusResults()
                }

                Text {
                    anchors.left: input.left
                    anchors.right: input.right
                    anchors.verticalCenter: parent.verticalCenter
                    visible: input.text === "" && input.preeditText === ""
                    elide: Text.ElideRight
                    text: "Phrase or reference, e.g. 1 John 4:8"
                    font.pixelSize: input.font.pixelSize
                    color: finder.fade(0.62)
                    Accessible.ignored: true
                }

                Pressable {
                    id: clearSearch
                    anchors.right: parent.right
                    anchors.rightMargin: Style.space(4)
                    anchors.verticalCenter: parent.verticalCenter
                    width: input.text.length > 0 ? Math.round(finder.bodySize * 1.8) : 0
                    height: Math.round(finder.bodySize * 1.8)
                    visible: input.text.length > 0
                    keyboard: true
                    accessibleName: "Clear search"
                    onClicked: {
                        input.text = "";
                        finder.queryEdited("");
                        input.forceActiveFocus();
                    }

                    Text {
                        anchors.centerIn: parent
                        text: "×"
                        font.pixelSize: Math.round(finder.bodySize * 1.05)
                        color: finder.fade(0.55)
                    }
                }
            }

            Kata.Verb {
                id: closeVerb
                anchors.verticalCenter: field.verticalCenter
                text: "Close"
                flat: true
                small: true
                onClicked: finder.closeRequested()
            }
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: finder.status
            textFormat: Text.PlainText
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
            font.pixelSize: Math.round(finder.bodySize * 0.74)
            color: finder.kind === "invalid" ? Theme.accentText : finder.fade(0.55)
        }

        Flow {
            width: parent.width
            visible: finder.kind === "empty"
            spacing: Style.space(4)

            Repeater {
                model: ["love one another", "Psalm 23", "1 John 4:8", "John 3:16-17", "still small voice"]
                delegate: Kata.Verb {
                    required property string modelData
                    text: modelData
                    flat: true
                    small: true
                    onClicked: finder.runExample(modelData)
                }
            }
        }
    }

    ListView {
        id: results
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: top.bottom
        anchors.topMargin: Math.round(finder.bodySize * 0.6)
        anchors.bottom: parent.bottom
        clip: true
        activeFocusOnTab: true
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: 0
        model: finder.rows
        onModelChanged: {
            currentIndex = count > 0 ? 0 : -1;
            positionViewAtBeginning();
        }
        Accessible.role: Accessible.List
        Accessible.name: "Search results"

        Keys.onReturnPressed: openCurrent()
        Keys.onEnterPressed: openCurrent()
        Keys.onUpPressed: {
            if (currentIndex <= 0)
                input.forceActiveFocus();
            else
                decrementCurrentIndex();
        }

        function openCurrent() {
            if (currentIndex < 0 || currentIndex >= finder.rows.length)
                return;
            var r = finder.rows[currentIndex];
            finder.opened(r.book, r.chapter, r.verse);
        }

        delegate: Pressable {
            id: hit
            required property var modelData
            required property int index
            width: results.width
            height: hitCol.implicitHeight + Math.round(finder.bodySize * 1.1)
            keyboard: false
            accessibleName: hit.modelData.label + (hit.modelData.whole ? ", open chapter. " : ". ") + hit.modelData.text
            onClicked: {
                results.currentIndex = hit.index;
                finder.opened(hit.modelData.book, hit.modelData.chapter, hit.modelData.verse);
            }

            Rectangle {
                anchors.fill: parent
                anchors.leftMargin: Math.round(finder.pad * 0.5)
                anchors.rightMargin: Math.round(finder.pad * 0.5)
                radius: Style.space(6)
                color: hit.ListView.isCurrentItem && results.activeFocus ? Theme.accentTint(0.16) : Qt.rgba(0, 0, 0, 0)
            }

            Rectangle {
                x: finder.pad
                anchors.bottom: parent.bottom
                width: hit.width - finder.pad * 2
                height: 1
                color: finder.fade(0.06)
            }

            Column {
                id: hitCol
                x: finder.pad
                width: hit.width - finder.pad * 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: Math.round(finder.bodySize * 0.2)

                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    text: hit.modelData.label.toUpperCase() + (hit.modelData.whole ? "   ·   CHAPTER" : "")
                    textFormat: Text.PlainText
                    font.pixelSize: Math.round(finder.bodySize * 0.62)
                    font.letterSpacing: finder.bodySize * 0.12
                    font.weight: Font.DemiBold
                    color: Theme.accentText
                }

                Text {
                    width: parent.width
                    text: hit.modelData.text
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    font.family: "serif"
                    font.pixelSize: Math.round(finder.bodySize * 0.86)
                    lineHeight: 1.3
                    color: Theme.foreground
                }
            }
        }
    }
}
