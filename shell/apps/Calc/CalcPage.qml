// Calculator: borderless responsive instrument directly on Theme.background.
// Narrow (< 860 px): single centered 420 px column.
// Wide / full-screen (>= 860 px): balanced two-column studio split (living sheet + hero + graph on the left,
// proportionate tactile keypad on the right) up to 1040 px wide.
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
        lines = [""];
        activeIdx = 0;
        lensIdx = -1;
        hideGraph = false;
        recompute();
    }

    function scrubRow(idx, steps) {
        if (idx < 0 || idx >= lines.length) return;
        var nextTxt = Engine.scrubLine(lines[idx], steps);
        if (nextTxt !== lines[idx]) setLineText(idx, nextTxt);
    }

    function copyText(txt) {
        if (!txt) return;
        clipProc.command = ["sh", "-c", "printf '%s' \"$1\" | wl-copy 2>/dev/null || true", "_", String(txt)];
        clipProc.running = true;
        copyFlash = String(txt);
        flashTimer.restart();
    }

    Process { id: clipProc }
    Timer { id: flashTimer; interval: 1400; onTriggered: page.copyFlash = "" }

    Component.onCompleted: recompute()

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (lensIdx >= 0) { lensIdx = -1; event.accepted = true; return; }
            page.closeRequested(); event.accepted = true;
        } else if (event.key === Qt.Key_Tab) {
            showDeck = !showDeck; event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_L) {
            clearSheet(); event.accepted = true;
        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_G) {
            hideGraph = !hideGraph; event.accepted = true;
        }
    }

    // Responsive optical frame
    Item {
        id: colWrap
        readonly property int maxW: page.wide ? Math.max(Sizes.wideMax, Math.min(Sizes.wideMost, Math.round(page.width * Sizes.wideShare))) : Sizes.columnMax
        width: Math.min(page.width - Sizes.pad * 2, maxW)
        height: page.height - Sizes.pad * 2
        x: Math.round((page.width - width) / 2)
        y: Sizes.pad

        // Top minimal header spanning the active measure
        Item {
            id: headBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            height: Sizes.headerHeight

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepGroup

                Text {
                    visible: page.copyFlash !== ""
                    text: "Copied " + page.copyFlash
                    color: Theme.muted
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepBlock

                Text {
                    visible: page.graphExpr !== ""
                    text: "Graph"
                    color: page.graphShown ? Theme.foreground : (gMa.containsMouse ? Theme.foreground : Theme.muted)
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                    font.weight: page.graphShown ? 500 : 400
                    MouseArea {
                        id: gMa
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        onClicked: page.hideGraph = !page.hideGraph
                    }
                }

                Text {
                    text: "Keypad"
                    color: page.showDeck ? Theme.foreground : (dMa.containsMouse ? Theme.foreground : Theme.muted)
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                    font.weight: page.showDeck ? 500 : 400
                    MouseArea {
                        id: dMa
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        onClicked: page.showDeck = !page.showDeck
                    }
                }

                Text {
                    text: "Clear"
                    color: cMa.containsMouse ? Theme.foreground : Theme.muted
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                    MouseArea {
                        id: cMa
                        anchors.fill: parent
                        anchors.margins: -4
                        hoverEnabled: true
                        onClicked: page.clearSheet()
                    }
                }
            }
        }

        // Body area below header
        Item {
            id: bodyArea
            anchors.top: headBar.bottom
            anchors.topMargin: Style.stepBlock
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom

            // Primary pane: living math tape + sculptural hero readout + inline graph (+ stacked deck when narrow)
            Item {
                id: mainPane
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                width: page.splitDeck ? (parent.width - Sizes.deckWideWidth - Style.stepRegionWide * 2) : parent.width

                Column {
                    id: bottomStack
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    spacing: Style.stepBlock

                    Rectangle {
                        width: parent.width
                        height: Style.hairline
                        color: Theme.tint(0.08)
                    }

                    // Sculptural Hero Readout
                    Item {
                        width: parent.width
                        height: Sizes.heroHeight

                        Text {
                            visible: page.heroResult && page.heroResult.assign !== ""
                            anchors.left: parent.left
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Style.stepItem
                            text: page.heroResult ? page.heroResult.assign : ""
                            color: Theme.muted
                            font.family: Style.monoFamily
                            font.pixelSize: Style.caption
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Style.stepTight
                            spacing: Style.stepItem

                            Text {
                                text: page.heroNumber
                                color: page.heroResult ? Theme.foreground : Theme.tint(0.25)
                                font.family: Style.uiFamily
                                font.pixelSize: page.wide ? Sizes.heroValueWide : Sizes.heroValue
                                font.weight: 200
                                font.letterSpacing: -1.5
                            }
                            Text {
                                visible: page.heroUnit !== ""
                                text: page.heroUnit
                                color: Theme.muted
                                font.family: Style.uiFamily
                                font.pixelSize: Style.heading
                                font.weight: 300
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: Style.stepItem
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
                        visible: page.graphShown
                        width: parent.width
                        height: page.wide ? Sizes.graphWideH : Sizes.graphHeight
                        expr: page.graphExpr
                        scopeData: page.graphScope
                    }

                    // Narrow-mode stacked keypad
                    Deck {
                        visible: !page.wide && page.showDeck
                        width: parent.width
                        onPressToken: tok => page.insertToken(tok)
                        onPressEval: page.commitLine()
                        onPressBackspace: page.backspaceToken()
                        onPressClear: page.clearSheet()
                    }
                }

                // Living math tape
                ListView {
                    id: sheetList
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: bottomStack.top
                    anchors.bottomMargin: Style.stepItem
                    spacing: Style.stepHair
                    model: page.lines.length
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
                                color: rowCol.isCurrent ? Theme.foreground : Theme.muted
                                selectionColor: Theme.accentTint(0.28)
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
                                    if (event.key === Qt.Key_Backspace && text === "" && page.lines.length > 1 && rowCol.index > 0) {
                                        page.backspaceToken();
                                        event.accepted = true;
                                    } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C && selectedText === "" && rowCol.res && rowCol.res.ok) {
                                        page.copyText(rowCol.res.formatted);
                                        event.accepted = true;
                                    }
                                }

                                Text {
                                    anchors.fill: parent
                                    verticalAlignment: Text.AlignVCenter
                                    visible: exprInput.text === "" && rowCol.index === 0
                                    text: "340 * 1.15  ·  120 km in mi  ·  sin(x)"
                                    color: Theme.tint(0.28)
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.body
                                    elide: Text.ElideRight
                                }
                            }

                            WheelHandler {
                                onWheel: event => {
                                    var steps = event.angleDelta.y > 0 ? 1 : -1;
                                    page.scrubRow(rowCol.index, steps);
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
                                    color: wrong ? Theme.waiting : (rowCol.isCurrent ? Theme.accent : Theme.muted)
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

                        Row {
                            visible: rowCol.lensOpen
                            anchors.right: parent.right
                            spacing: Style.stepItem
                            height: Sizes.lensHeight

                            Repeater {
                                model: {
                                    if (!rowCol.lensOpen || !rowCol.res) return [];
                                    var rep = Engine.representations(rowCol.res.value);
                                    if (!rep) return [];
                                    var items = [{ label: "Copy", val: rep.plain }];
                                    if (rep.hex) items.push({ label: rep.hex, val: rep.hex });
                                    if (rep.bin) items.push({ label: rep.bin, val: rep.bin });
                                    items.push({ label: rep.sci, val: rep.sci });
                                    return items;
                                }
                                delegate: Text {
                                    required property var modelData
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: modelData.label
                                    color: lensMa.containsMouse ? Theme.accent : Theme.muted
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
