// Calculator's page, the window's margin on every side and the whole width between, as the other apps keep it.
// At the top its name and one quiet sentence, and Graph, Keypad and Clear. Under them the lines you have typed,
// sitting right on the answer (right-aligned, figures that keep their width), then the graph of a function of x
// and the keypad. From 860 px wide the keypad stands at the right instead.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "Engine.js" as Engine

FocusScope {
    id: page
    signal closeRequested()

    property var lines: [""]
    property var results: []
    property int activeIdx: 0
    property int lensIdx: -1
    property bool showDeck: true
    property bool hideGraph: false
    property string copyFlash: ""
    property bool copyFailed: false
    property var cleared: null

    readonly property bool wide: page.width >= Sizes.wideAbove
    readonly property bool splitDeck: wide && showDeck
    readonly property var activeResult: (activeIdx >= 0 && activeIdx < results.length) ? results[activeIdx] : null
    readonly property var heroResult: {
        if (activeResult && activeResult.ok) return activeResult;
        for (var i = results.length - 1; i >= 0; i--) {
            if (results[i] && results[i].ok) return results[i];
        }
        return null;
    }
    readonly property string heroNumber: {
        if (!heroResult) return "0";
        if (heroResult.graphable) return "f(x)";
        if (heroResult.unit) return Engine.formatNumber(heroResult.value);
        return heroResult.formatted;
    }
    readonly property string heroUnit: (heroResult && heroResult.unit) ? heroResult.unit : ""
    readonly property string graphExpr: {
        if (activeResult && activeResult.graphable) return activeResult.expr;
        for (var i = results.length - 1; i >= 0; i--) {
            if (results[i] && results[i].graphable) return results[i].expr;
        }
        return "";
    }
    readonly property var graphScope: {
        if (activeResult && activeResult.graphable) return activeResult.scopeSnapshot || {};
        for (var i = results.length - 1; i >= 0; i--) {
            if (results[i] && results[i].graphable) return results[i].scopeSnapshot || {};
        }
        return {};
    }
    readonly property bool graphShown: graphExpr !== "" && !hideGraph

    function recompute() {
        results = Engine.evaluateSheet(lines);
    }

    function setLineText(idx, txt) {
        if (idx < 0 || idx >= lines.length) return;
        if (lines[idx] === txt) return;
        cleared = null;
        var next = lines.slice();
        next[idx] = txt;
        lines = next;
        recompute();
    }

    function commitLine() {
        var next = lines.slice();
        if (activeIdx === next.length - 1) {
            if (next[activeIdx].trim() === "") return;
            next.push("");
            lines = next;
            activeIdx = next.length - 1;
        } else {
            activeIdx = activeIdx + 1;
        }
        lensIdx = -1;
        recompute();
        sheetList.positionViewAtIndex(activeIdx, ListView.Contain);
    }

    function insertToken(tok) {
        var cur = lines[activeIdx] || "";
        if (tok === "(") {
            var opens = (cur.match(/\(/g) || []).length;
            var closes = (cur.match(/\)/g) || []).length;
            if (opens > closes && cur.length > 0 && /[0-9a-zA-Z)%]/.test(cur[cur.length - 1])) tok = ")";
        }
        setLineText(activeIdx, cur + tok);
    }

    function backspaceToken() {
        var cur = lines[activeIdx] || "";
        if (cur.length > 0) {
            setLineText(activeIdx, cur.slice(0, cur.length - 1));
        } else if (lines.length > 1 && activeIdx > 0) {
            var next = lines.slice();
            next.splice(activeIdx, 1);
            lines = next;
            activeIdx = Math.max(0, activeIdx - 1);
            recompute();
        }
    }

    function clearSheet() {
        if (lines.length === 1 && !lines[0]) return;
        cleared = { lines: lines.slice(), index: activeIdx, lens: lensIdx, hidden: hideGraph };
        lines = [""];
        activeIdx = 0;
        lensIdx = -1;
        hideGraph = false;
        recompute();
    }

    function undoClear() {
        if (!cleared) return;
        lines = cleared.lines;
        activeIdx = cleared.index;
        lensIdx = cleared.lens;
        hideGraph = cleared.hidden;
        cleared = null;
        recompute();
        Qt.callLater(revealLine);
    }

    function revealLine() {
        sheetList.forceLayout();
        sheetList.positionViewAtIndex(activeIdx, ListView.Contain);
    }

    function scrubRow(idx, steps) {
        if (idx < 0 || idx >= lines.length) return;
        var nextTxt = Engine.scrubLine(lines[idx], steps);
        if (nextTxt !== lines[idx]) setLineText(idx, nextTxt);
    }

    function copyText(txt) {
        if (!txt || clipProc.running) return;
        flashTimer.stop();
        copyFailed = false;
        copyFlash = "";
        clipProc.value = String(txt);
        clipProc.running = true;
    }

    Process {
        id: clipProc
        property string value: ""
        command: ["env", "wl-copy"]
        stdinEnabled: true
        onStarted: { write(value); stdinEnabled = false; }
        onExited: code => {
            stdinEnabled = true;
            page.copyFailed = code !== 0;
            page.copyFlash = code === 0 ? value : "";
            value = "";
            flashTimer.restart();
        }
    }
    Timer { id: flashTimer; interval: 2000; onTriggered: { page.copyFlash = ""; page.copyFailed = false; } }

    Component.onCompleted: recompute()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (lensIdx >= 0) { lensIdx = -1; event.accepted = true; return; }
            page.closeRequested(); event.accepted = true;
        } else if (event.key === Qt.Key_Tab) {
            showDeck = !showDeck; event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
            clearSheet(); event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Z && cleared) {
            undoClear(); event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_G) {
            hideGraph = !hideGraph; event.accepted = true;
        }
    }

    // What the header says beside the name: what was just copied, or how many lines have an answer.
    function said() {
        if (copyFailed) return Words.tr("Could not copy");
        if (copyFlash !== "") return Words.tr("Copied {value}", { value: copyFlash });
        const answered = results.filter(r => r && r.ok).length;
        return answered === 0 ? Words.tr("Nothing worked out yet") : Words.n(answered, "{n} answer", "{n} answers");
    }

    // The page keeps the window's margin on every side and uses the whole width, as the other apps do.
    Item {
        id: colWrap
        x: Sizes.pad
        y: Sizes.pad
        width: page.width - Sizes.pad * 2
        height: page.height - Sizes.pad * 2

        // The name, one quiet sentence, and the three words that change the page
        Item {
            id: headBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            readonly property bool stacked: width < Style.space(420) || title.width + acts.width + status.implicitWidth + Style.stepRegion > width
            height: Math.max(title.implicitHeight, acts.height) + (stacked ? Style.stepTight + status.implicitHeight : 0)

            Label {
                id: title
                anchors.left: parent.left
                anchors.verticalCenter: acts.verticalCenter
                text: Words.tr("Calculator")
                font.pixelSize: Style.heading
                font.letterSpacing: Style.heading * Style.headingTracking
                font.weight: Font.DemiBold
            }
            Label {
                id: status
                anchors.left: headBar.stacked ? parent.left : title.right
                anchors.leftMargin: headBar.stacked ? 0 : Style.stepGroup
                anchors.right: headBar.stacked ? parent.right : acts.left
                anchors.rightMargin: headBar.stacked ? 0 : Style.stepItem
                y: headBar.stacked ? parent.height - height : title.y + title.baselineOffset - baselineOffset
                text: page.said()
                color: page.copyFailed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                font.pixelSize: Style.body
                elide: Text.ElideRight
            }
            Row {
                id: acts
                anchors.right: parent.right
                anchors.rightMargin: -Style.stepGroup   // the words line up with the page's edge, their wash in the margin
                anchors.top: parent.top
                spacing: Style.stepHair
                Act {
                    visible: page.graphExpr !== ""
                    text: Words.tr("Graph")
                    lit: page.graphShown
                    onClicked: page.hideGraph = !page.hideGraph
                }
                Act {
                    text: Words.tr("Keypad")
                    lit: page.showDeck
                    onClicked: page.showDeck = !page.showDeck
                }
                Act {
                    text: page.cleared ? Words.tr("Undo clear") : Words.tr("Clear")
                    lit: !!page.cleared
                    onClicked: page.cleared ? page.undoClear() : page.clearSheet()
                }
            }
        }

        // Body area below header
        Item {
            id: bodyArea
            anchors.top: headBar.bottom
            anchors.topMargin: Style.stepRegion
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // The lines, the answer under them, the graph and the keypad (under them all when narrow)
            Item {
                id: mainPane
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: page.splitDeck ? (parent.width - Sizes.deckWideWidth - Style.stepRegionWide * 2) : parent.width

                // Before anything is kept, one quiet line at the top says how the page works.
                Label {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    visible: page.lines.length === 1 && sheetList.y >= implicitHeight + Style.stepTight
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                    text: Words.tr("Return keeps a line with its answer and starts the next. The wheel over a number changes it.")
                }

                Column {
                    id: bottomStack
                    // Leave the expression and its open result lens reachable before allocating the keypad.
                    readonly property real sheetSpace: Sizes.rowHeight + Style.stepItem + (page.lensIdx >= 0
                        ? Sizes.lensHeight + Style.stepTight : mainPane.height >= Style.space(440) ? Sizes.rowHeight + Style.stepHair : 0)
                    readonly property real freeHeight: mainPane.height - sheetSpace - (answer.visible ? Sizes.heroHeight + spacing : 0)
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: Style.stepBlock

                    // The answer: right-aligned, in figures that keep their width, its unit dimmer than it
                    Item {
                        id: answer
                        visible: !(page.graphShown && page.heroResult && page.heroResult.graphable)
                        width: parent.width
                        height: Sizes.heroHeight

                        Label {
                            visible: page.heroResult !== null && page.heroResult.assign !== ""
                            anchors.left: parent.left
                            anchors.right: heroRow.left
                            anchors.rightMargin: Style.stepGroup
                            anchors.verticalCenter: heroRow.verticalCenter
                            text: page.heroResult ? page.heroResult.assign : ""
                            font.family: Style.monoFamily
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                        }

                        Row {
                            id: heroRow
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.stepItem

                            Label {
                                id: heroFigure
                                width: Math.min(implicitWidth, heroRow.parent.width - (heroUnitText.visible ? heroUnitText.width + Style.stepItem : 0))
                                text: page.heroNumber
                                elide: Text.ElideLeft
                                font.pixelSize: page.wide ? Sizes.heroValueWide : Sizes.heroValue
                                font.letterSpacing: (page.wide ? Sizes.heroValueWide : Sizes.heroValue) * Style.displayTracking / 2
                                dim: page.heroResult ? 1 : Style.textFaint
                            }
                            Label {
                                id: heroUnitText
                                visible: page.heroUnit !== ""
                                anchors.baseline: heroFigure.baseline
                                text: page.heroUnit
                                font.pixelSize: Style.heading
                                dim: Style.textDim
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: page.heroResult ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (page.heroResult && !page.heroResult.graphable) {
                                    page.copyText(page.heroResult.formatted);
                                }
                            }
                        }
                    }

                    // Inline Vector Grapher
                    Graph {
                        id: graphView
                        visible: page.graphShown
                        width: parent.width
                        height: Math.max(Style.space(88), Math.min(page.wide ? Sizes.graphWideH : Sizes.graphHeight,
                            bottomStack.freeHeight - (deckViewport.visible ? narrowDeck.idealHeight + bottomStack.spacing : 0)))
                        expr: page.graphExpr
                        scopeData: page.graphScope
                    }

                    // Narrow-mode stacked keypad
                    Flickable {
                        id: deckViewport
                        visible: !page.wide && page.showDeck
                        width: parent.width
                        height: Math.max(0, Math.min(narrowDeck.idealHeight, bottomStack.freeHeight
                            - (page.graphShown ? graphView.height + bottomStack.spacing : 0)))
                        contentHeight: narrowDeck.implicitHeight
                        contentWidth: width
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        Deck {
                            id: narrowDeck
                            width: parent.width
                            available: deckViewport.height
                            onPressToken: tok => page.insertToken(tok)
                            onPressEval: page.commitLine()
                            onPressBackspace: page.backspaceToken()
                            onPressClear: page.clearSheet()
                        }
                    }
                }

                // The lines: they sit right on the answer and grow upward, so what is typed and what it comes to
                // are together; past the room there is, the list scrolls.
                ListView {
                    id: sheetList
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: bottomStack.top
                    anchors.bottomMargin: Style.stepItem
                    height: Math.max(0, Math.min(contentHeight, mainPane.height - bottomStack.height - Style.stepItem))
                    onHeightChanged: Qt.callLater(page.revealLine)
                    spacing: Style.stepHair
                    model: page.lines.length
                    currentIndex: page.activeIdx
                    focus: true
                    clip: true

                    delegate: Column {
                        id: rowCol
                        required property int index
                        readonly property var res: (index < page.results.length) ? page.results[index] : null
                        readonly property bool isCurrent: index === page.activeIdx
                        readonly property bool lensOpen: index === page.lensIdx && res && res.ok && !res.graphable
                        width: sheetList.width
                        spacing: Style.stepTight

                        Item {
                            width: rowCol.width
                            height: Sizes.rowHeight

                            Rectangle {
                                visible: rowCol.isCurrent
                                anchors.left: parent.left
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: Style.space(18)
                                radius: 1
                                color: Theme.accent
                            }

                            TextInput {
                                id: exprInput
                                anchors.left: parent.left
                                anchors.right: resArea.left
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.leftMargin: Style.stepGroup
                                anchors.rightMargin: Style.stepItem
                                text: page.lines[rowCol.index] || ""
                                color: Theme.withAlpha(Theme.foreground, rowCol.isCurrent ? 1 : Style.textDim)
                                selectionColor: Theme.accentTint(Style.fillTileOn)
                                selectedTextColor: Theme.foreground
                                font.family: Style.monoFamily
                                font.pixelSize: Style.subtitle
                                clip: true
                                focus: rowCol.isCurrent

                                onTextEdited: page.setLineText(rowCol.index, text)
                                onActiveFocusChanged: if (activeFocus) page.activeIdx = rowCol.index

                                Keys.onReturnPressed: page.commitLine()
                                Keys.onEnterPressed: page.commitLine()
                                Keys.onUpPressed: { if (rowCol.index > 0) page.activeIdx = rowCol.index - 1; }
                                Keys.onDownPressed: { if (rowCol.index < page.lines.length - 1) page.activeIdx = rowCol.index + 1; }
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Z && (event.modifiers & Qt.ControlModifier) && page.cleared) {
                                        page.undoClear();
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Backspace && text === "" && page.lines.length > 1 && rowCol.index > 0) {
                                        page.backspaceToken();
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C && selectedText === "" && rowCol.res && rowCol.res.ok) {
                                        page.copyText(rowCol.res.formatted);
                                        event.accepted = true;
                                    }
                                }

                                Label {
                                    anchors.fill: parent
                                    visible: exprInput.text === "" && rowCol.index === 0
                                    text: Words.tr("Try 340 * 1.15, 120 km in mi or sin(x)")
                                    font.weight: Font.Normal
                                    dim: Style.textFaint
                                }
                            }

                            WheelHandler {
                                onWheel: event => {
                                    if (event.angleDelta.y) page.scrubRow(rowCol.index, Math.sign(event.angleDelta.y));
                                }
                            }

                            Item {
                                id: resArea
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                width: Math.min(resText.wrong ? Sizes.resultMaxW * 1.4 : Sizes.resultMaxW, Math.max(Style.space(32), resText.implicitWidth + Style.stepItem))

                                Text {
                                    id: resText
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    readonly property bool wrong: rowCol.res && !rowCol.res.ok && !rowCol.isCurrent
                                    text: !rowCol.res ? "" : (rowCol.res.ok ? rowCol.res.formatted : (wrong ? rowCol.res.error || "" : ""))
                                    // The answer under the lines speaks for the current one; here it is only read again
                                    color: wrong ? Theme.waiting : Theme.withAlpha(Theme.foreground, rowCol.isCurrent ? Style.textDim : Style.textFaint)
                                    font.family: wrong ? Style.uiFamily : Style.monoFamily
                                    font.pixelSize: wrong ? Style.caption : Style.body
                                    elide: Text.ElideLeft
                                    width: Math.min(implicitWidth, resArea.width)
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: rowCol.res && rowCol.res.ok ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        if (!rowCol.res || !rowCol.res.ok) return;
                                        if (rowCol.res.graphable) {
                                            page.activeIdx = rowCol.index;
                                            page.hideGraph = false;
                                        } else {
                                            page.lensIdx = (page.lensIdx === rowCol.index) ? -1 : rowCol.index;
                                        }
                                    }
                                }
                            }
                        }

                        Flow {
                            visible: rowCol.lensOpen
                            width: parent.width
                            layoutDirection: Qt.RightToLeft
                            anchors.right: parent.right
                            spacing: Style.stepItem
                            height: Math.max(implicitHeight, Sizes.lensHeight)

                            Repeater {
                                model: {
                                    if (!rowCol.lensOpen || !rowCol.res) return [];
                                    var rep = Engine.representations(rowCol.res.value);
                                    if (!rep) return [];
                                    var items = [{ label: Words.tr("Copy"), val: rep.plain }];
                                    if (rep.hex) items.push({ label: rep.hex, val: rep.hex });
                                    if (rep.bin) items.push({ label: rep.bin, val: rep.bin });
                                    items.push({ label: rep.sci, val: rep.sci });
                                    return items.reverse();
                                }
                                delegate: Text {
                                    required property var modelData
                                    text: modelData.label
                                    color: lensMa.containsMouse ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.micro
                                    MouseArea {
                                        id: lensMa
                                        anchors.fill: parent
                                        anchors.margins: -4
                                        hoverEnabled: true
                                        onClicked: {
                                            page.copyText(modelData.val);
                                            page.lensIdx = -1;
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Vertical hairline separator in wide/full-screen split
            Rectangle {
                visible: page.splitDeck
                anchors.left: mainPane.right
                anchors.leftMargin: Style.stepRegionWide
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: Style.hairline
                color: Theme.tint(0.08)
            }

            // Wide / full-screen right-hand tactile keypad (stays proportionate, anchored cleanly)
            Deck {
                visible: page.splitDeck
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Sizes.deckWideWidth
                onPressToken: tok => page.insertToken(tok)
                onPressEval: page.commitLine()
                onPressBackspace: page.backspaceToken()
                onPressClear: page.clearSheet()
            }
        }
    }
}
