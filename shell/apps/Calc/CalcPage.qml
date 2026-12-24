// Calculator's page, the window's margin on every side and the whole width between, as the other apps keep it. Its
// name, one quiet sentence (said()) and Graph, Keypad and Clear are in the window's bar. Then the lines you have
// typed, sitting right on the answer (right-aligned, figures that keep their width), then the graph of a function
// of x and the keypad. From 860 px wide the keypad stands at the right instead, scrolling when the window is too short
// for it. The sheet is kept in ~/.local/state/takumi/calc/sheet.json as you type, so it is there when Calculator
// opens again; so is what Clear took, until the next edit, and whether angles are read in degrees or radians.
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
    property bool degrees: false     // sin(30) is a half; else angles are in radians
    readonly property bool angled: results.some(r => r && r.angled)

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
        results = Engine.evaluateSheet(lines, degrees);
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
        revealLine();
    }

    function insertToken(tok) {
        var cur = lines[activeIdx] || "";
        const edit = sheetList.currentItem?.editor;
        const start = edit ? edit.selectionStart : cur.length;
        const end = edit ? edit.selectionEnd : cur.length;
        if (tok === "(") {
            const before = cur.slice(0, start);
            var opens = (before.match(/\(/g) || []).length;
            var closes = (before.match(/\)/g) || []).length;
            if (opens > closes && /[0-9a-zA-Z)%]$/.test(before)) tok = ")";
        }
        setLineText(activeIdx, cur.slice(0, start) + tok + cur.slice(end));
        if (edit) edit.cursorPosition = start + tok.length;
    }

    function backspaceToken() {
        var cur = lines[activeIdx] || "";
        if (cur.length > 0) {
            const edit = sheetList.currentItem?.editor;
            const end = edit ? edit.selectionEnd : cur.length;
            if (!end) return;
            const start = edit && edit.selectionStart < end ? edit.selectionStart : end - 1;
            setLineText(activeIdx, cur.slice(0, start) + cur.slice(end));
            if (edit) edit.cursorPosition = start;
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
        lineFollow.row(activeIdx);
    }

    function scrubRow(idx, steps) {
        if (idx < 0 || idx >= lines.length) return;
        var nextTxt = Engine.scrubLine(lines[idx], steps);
        if (nextTxt !== lines[idx]) setLineText(idx, nextTxt);
    }

    // What a copied answer is: its plain digits, which the sheet reads back ("1234567891", not "1,234,567,891").
    function copyable(res) {
        var rep = res ? Engine.representations(res.value) : null;
        return rep ? rep.plain : "";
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

    // --- Kept across closes: the lines, the line you were on, what Clear took, degrees or radians, the keypad.
    readonly property string keptDir: Quickshell.env("HOME") + "/.local/state/takumi/calc"
    property bool restored: false
    FileView { id: keptFile; path: page.keptDir + "/sheet.json"; blockLoading: true; blockWrites: true; printErrors: false; preload: false }
    Process { id: makeKept; command: ["mkdir", "-p", page.keptDir] }
    Timer { id: keepSoon; interval: 600; onTriggered: page.keep() }
    onLinesChanged: if (restored) keepSoon.restart()
    onActiveIdxChanged: if (restored) keepSoon.restart()
    onClearedChanged: if (restored) keepSoon.restart()
    onShowDeckChanged: if (restored) keepSoon.restart()
    onDegreesChanged: { recompute(); if (restored) keepSoon.restart(); }
    // A list of lines, each a string: anything else in the file is not a sheet, and an empty page starts instead.
    function sheetLines(v) {
        if (!Array.isArray(v) || v.length === 0 || v.length > 2000) return null;
        for (var i = 0; i < v.length; i++) if (typeof v[i] !== "string" || v[i].length > 4000) return null;
        return v.slice();
    }
    function restore() {
        var kept = null;
        keptFile.reload();
        try { kept = JSON.parse(keptFile.text()); } catch (e) { kept = null; }
        if (kept && kept.takumi === "calc") {
            var got = sheetLines(kept.lines);
            if (got) {
                lines = got;
                activeIdx = Math.max(0, Math.min(got.length - 1, Number(kept.active) || 0));
            }
            degrees = kept.degrees === true;
            showDeck = kept.keypad !== false;
            var was = kept.cleared ? sheetLines(kept.cleared.lines) : null;
            if (was) cleared = { lines: was, index: Math.max(0, Math.min(was.length - 1, Number(kept.cleared.index) || 0)), lens: -1, hidden: kept.cleared.hidden === true };
        }
        recompute();
        makeKept.running = true;
        restored = true;
        Qt.callLater(revealLine);
    }
    function keep() {
        keepSoon.stop();
        if (!restored) return;
        keptFile.setText(JSON.stringify({ takumi: "calc", version: 1, lines: lines, active: activeIdx, degrees: degrees, keypad: showDeck,
            cleared: cleared ? { lines: cleared.lines, index: cleared.index, hidden: cleared.hidden } : null }) + "\n");
    }

    Component.onCompleted: restore()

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

    // What the window's bar says beside the name: what was just copied, or how many lines have an answer.
    function said() {
        if (copyFailed) return Words.tr("Could not copy");
        if (copyFlash !== "") return Words.tr("Copied {value}", { value: copyFlash });
        const answered = results.filter(r => r && r.ok).length;
        return answered === 0 ? "" : Words.n(answered, "{n} answer", "{n} answers");
    }

    // The page keeps the window's margin on every side and uses the whole width, as the other apps do.
    Item {
        id: colWrap
        x: Sizes.pad
        y: Sizes.pad
        width: page.width - Sizes.pad * 2
        height: page.height - Sizes.pad * 2

        // The page under the window's bar, which carries the name, the sentence and Graph, Keypad and Clear
        Item {
            id: bodyArea
            anchors.top: parent.top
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
                                tracked: false; font.letterSpacing: (page.wide ? Sizes.heroValueWide : Sizes.heroValue) * Style.displayTracking / 2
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
                                    page.copyText(page.copyable(page.heroResult));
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
                        degrees: page.degrees
                    }

                    // Narrow-mode stacked keypad
                    Flickable {
                        id: deckViewport
                        Fades { view: deckViewport }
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
                    highlightFollowsCurrentItem: false
                    Follow { id: lineFollow; view: sheetList }
                    Fades { view: sheetList }
                    focus: true
                    clip: true

                    // The list gives the keys to the row it is on. The row is a scope, so they go on to the line typed on:
                    // with the row a plain Column they stopped there, and what was typed as the window opened went nowhere.
                    delegate: FocusScope {
                        id: rowCol
                        required property int index
                        readonly property alias editor: exprInput
                        readonly property var res: (index < page.results.length) ? page.results[index] : null
                        readonly property bool isCurrent: index === page.activeIdx
                        readonly property bool lensOpen: index === page.lensIdx && res && res.ok && !res.graphable
                        width: sheetList.width
                        height: rowParts.height
                        Column {
                            id: rowParts
                            width: parent.width
                            spacing: Style.stepTight

                            Item {
                                width: rowCol.width
                                height: Sizes.rowHeight

                                // The line you are on, while the keys are elsewhere: else the caret says it
                                Rectangle {
                                    visible: rowCol.isCurrent && !exprInput.cursorVisible
                                    anchors.left: parent.left
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Style.stepHair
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
                                    selectionColor: Theme.accentTint(Style.fillSelection)
                                    selectedTextColor: Theme.foreground
                                    cursorDelegate: Caret {}
                                    font.family: Style.monoFamily
                                    font.pixelSize: Style.subtitle
                                    clip: true
                                    focus: true
                                    persistentSelection: true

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
                                            page.copyText(page.copyable(rowCol.res));
                                            event.accepted = true;
                                        }
                                    }

                                    Label {
                                        anchors.fill: parent
                                        anchors.leftMargin: Style.hintPast
                                        visible: exprInput.text === "" && rowCol.index === 0
                                        text: Words.tr("Try 340 * 1.15, 120 km in mi or sin(x)")
                                        font.weight: Font.Normal
                                        dim: Style.textFaint
                                    }
                                }

                                WheelHandler {
                                    // The mouse wheel only: two fingers on a touchpad over a number scroll the page, never change it.
                                    acceptedDevices: PointerDevice.Mouse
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
                                        // The engine's reason is a sentence with its placeholders still in it ("No number is called {name}")
                                        text: !rowCol.res ? "" : (rowCol.res.ok ? rowCol.res.formatted : (wrong && rowCol.res.error ? Words.tr(rowCol.res.error, rowCol.res.args || {}) : ""))
                                        // The answer under the lines speaks for the current one; here it is only read again
                                        color: wrong ? Theme.waitingText : Theme.withAlpha(Theme.foreground, rowCol.isCurrent ? Style.textDim : Style.textFaint)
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

            // Wide / full-screen right-hand tactile keypad: its keys shrink to the height there is, down to the
            // scientific row's, and past that it scrolls, as the narrow keypad does, so no row is ever out of reach.
            Flickable {
                id: wideViewport
                Fades { view: wideViewport }
                visible: page.splitDeck
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                width: Sizes.deckWideWidth
                height: Math.min(wideDeck.idealHeight, parent.height)
                contentWidth: width
                contentHeight: wideDeck.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Deck {
                    id: wideDeck
                    width: parent.width
                    available: wideViewport.height
                    onPressToken: tok => page.insertToken(tok)
                    onPressEval: page.commitLine()
                    onPressBackspace: page.backspaceToken()
                    onPressClear: page.clearSheet()
                }
            }
        }
    }
}
