// One shell and what it shows, as an instrument: every mark reads something true.
//   The ledger, down the left: how each command ended (its time, or "exit 2" in red, or its clock while it runs)
//   and a line as tall as what it printed.
//   The screen: a failed command's lines lie on a faint red ground; the command a long output belongs to stays
//   pinned at the top while you read down it; pointed at, a command offers Copy output, Copy command, Run again.
//   The strip, down the right: the whole history, each command where it sits, the view as a bracket.
//   A header, when it matters: the folder and branch of a pane among others, and what this shell can and cannot
//   touch (a sandbox, a scratch folder, another computer, the administrator), in amber, for as long as it holds.
// Search lies over its top right; a paste with more than one plain line is shown first (PasteCheck). The engine is
// native (native/terminal, the Takumi.Terminal module); colours and sizes are the shell's. See docs/terminal.md.
import QtQuick
import Quickshell
import Takumi.Terminal
import "../Look"
import "../Parts"
import "../Look/Strip.js" as Strip
import "Ink.js" as Ink
import "Guard.js" as Guard

Item {
    id: pane
    property string startIn: ""
    property var run: []                 // a command instead of the shell: [program, arguments...]
    property string mode: ""             // "", "scratch" or "sandbox"
    property bool current: false         // it has the keys in its window
    property bool framed: false          // its tab has more than one pane: corner marks show which has the keys
    property bool windowActive: true
    readonly property alias session: sh
    readonly property alias view: view
    readonly property bool closing: ask.visible
    property string scratch: ""          // the folder a scratch or sandbox pane made, removed with it
    signal ended()                       // the shell is gone: the pane goes
    signal focusedByPointer()
    signal leave()                       // asked to close, and nothing would be stopped (or the person said so)
    signal asked()                       // a bell or a notice while you were elsewhere: something waits for you

    function focusScreen() { view.forceActiveFocus(); }
    // A paste: one plain line goes in; anything else is shown first (Guard.js, PasteCheck).
    function paste(text) { if (Guard.look(text, sh.bracketedPaste).plain) sh.paste(text); else pasteCheck.ask(text); }
    function askClose() {
        // A sandbox's shell runs under bwrap, so only a command it marked counts there.
        if (sh.alive && (sh.busy || (mode !== "sandbox" && sh.hasChildren()))) { ask.visible = true; stopButton.forceActiveFocus(); }
        else pane.leave();
    }
    function openSearch() { search.visible = true; view.search = field.text; field.take(); field.selectAll(); }
    function closeSearch() { search.visible = false; view.search = ""; focusScreen(); }
    function jump(direction) {
        const i = view.blockNear(direction);
        if (i >= 0) view.scrollToBlock(i); else if (direction > 0) view.scrollToBottom();
    }
    onLeave: if (scratch) sh.removeScratch(scratch)
    onEnded: if (scratch) sh.removeScratch(scratch)

    // What the pane is called in its tab: what runs, else the folder.
    readonly property string home: Quickshell.env("HOME")
    readonly property string label: sh.busy ? sh.running.split(" ")[0]
        : mode === "scratch" ? Words.tr("scratch") : mode === "sandbox" ? Words.tr("sandbox")
        : sh.cwd !== "" ? Ink.short(Ink.home(sh.cwd, home)) : sh.title !== "" ? sh.title : Words.tr("Terminal")
    readonly property var lastDone: { const d = sh.blocks.filter(b => !b.running && b.exit >= 0 && b.command !== ""); return d.length ? d[d.length - 1] : null; }
    readonly property bool lastFailed: !!lastDone && lastDone.exit > 0
    // What the running command reaches beyond this computer's user: read from the command as the shell marked it.
    readonly property string reach: Ink.reach(sh.running)

    TerminalSession {
        id: sh
        program: pane.run.length ? pane.run[0] : ""
        arguments: pane.run.length ? pane.run.slice(1) : []
        startIn: pane.startIn
        confined: pane.mode === "sandbox"
        // A program that could not be started stays, and says so, rather than taking its pane away unexplained: a
        // shell not found (127), or a sandbox bubblewrap would not make (any failure in its first moments).
        onFinished: code => {
            const early = Date.now() - pane.bornAt < 3000;
            if (early && (code === 127 || (pane.mode === "sandbox" && code !== 0))) pane.failedToStart = true; else pane.ended();
        }
        // A program's notices (OSC 9 and 777): one at a time, the newest kept, at most one every few seconds, and
        // short; none from a sandbox (the session drops them).
        onNotified: text => { if (!pane.windowActive) { pane.noticeText = text.slice(0, Sizes.noticeMost); if (!noticeGate.running) { pane.sendNotice(); noticeGate.start(); } } }
        onBell: if (!(pane.current && pane.windowActive)) pane.asked()
        onBlocksChanged: {
            const b = blocks.length ? blocks[blocks.length - 1] : null;
            if (pane.begun !== "" && b && !b.running && b.command === "") giveBack.restart();
            if (b && !b.running && b.ms >= Sizes.noticeAfter && b.index !== pane.told && !pane.windowActive) {
                pane.told = b.index;
                Quickshell.execDetached(["takumi", "notice", "term",
                    b.exit > 0 ? Words.tr("{command} failed", { command: b.command }) : Words.tr("{command} finished", { command: b.command }),
                    (b.exit > 0 ? Words.tr("exit {code}", { code: b.exit }) + " · " : "") + Ink.span(b.ms, Words)]);
            }
        }
    }
    property int told: -1
    // For a screen reader: the last command and how it went, said as it ends, with the start of what it printed.
    readonly property string lastSaid: !lastDone ? "" : lastDone.exit > 0 ? Words.tr("{command} failed", { command: lastDone.command }) : Words.tr("{command} finished", { command: lastDone.command })
    onLastSaidChanged: if (lastSaid !== "" && view.activeFocus) view.Accessible.announce(lastSaid + ". " + sh.blockOutput(lastDone.index).slice(0, Sizes.spokenMost))
    property string noticeText: ""
    // A leading hyphen becomes a minus sign, so the text is never read as an option on its way to the Core.
    function sendNotice() { if (noticeText !== "") { Quickshell.execDetached(["takumi", "notice", "term", noticeText.replace(/^\s*-/, "\u2212"), ""]); noticeText = ""; } }
    Timer { id: noticeGate; interval: Sizes.noticeEvery; onTriggered: pane.sendNotice() }
    property double bornAt: 0
    property bool failedToStart: false
    Component.onCompleted: {
        bornAt = Date.now();
        if (mode !== "") {
            scratch = sh.makeScratch();
            if (!scratch) { failedToStart = true; return; }
            startIn = scratch;
            if (mode === "sandbox") run = Ink.sandbox(scratch, Quickshell.env("SHELL") || "/bin/bash");
        }
        if (!sh.start()) failedToStart = true;
    }

    // Seconds tick only while something runs, for its readout.
    property double now: Date.now()
    Timer { interval: 1000; repeat: true; running: sh.busy; onTriggered: pane.now = Date.now() }

    Rectangle { anchors.fill: parent; color: Theme.background }

    // The header: shown among other panes, and whenever this shell's reach is not the ordinary one.
    readonly property bool headed: (framed || mode !== "" || reach !== "") && !failedToStart
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: pane.headed ? Sizes.header : 0
        visible: pane.headed
        // The folder first, then what the shell can reach, then the branch: each keeps to what the others leave it.
        readonly property var widths: Strip.share(width - Style.stepGroup * 2 - (reachText.text !== "" ? Style.stepBlock : 0) - (branchText.visible ? Style.stepItem : 0), [
            { key: "folder", want: Math.ceil(folderText.implicitWidth), least: Style.space(96) },
            { key: "reach", want: Math.ceil(reachText.implicitWidth), least: Style.space(72) },
            { key: "branch", want: sh.branch !== "" ? Math.ceil(branchText.implicitWidth) : 0, least: Style.space(48) }])
        Row {
            anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            spacing: Style.stepItem
            Text {
                textFormat: Text.PlainText   // what programs and folders say is never read as markup
                id: folderText
                width: header.widths.folder
                elide: Text.ElideLeft        // its end is what tells folders apart
                text: sh.cwd !== "" ? Ink.home(sh.cwd, pane.home) : ""
                font.family: Style.monoFamily; font.features: { "liga": 0, "calt": 0 }; font.pixelSize: Style.micro
                color: Theme.withAlpha(Theme.foreground, pane.current ? 1 : Style.textDim)
            }
            Text {
                textFormat: Text.PlainText   // what programs and folders say is never read as markup
                id: branchText
                width: header.widths.branch
                elide: Text.ElideRight
                visible: sh.branch !== ""
                text: sh.branch
                font.family: Style.monoFamily; font.features: { "liga": 0, "calt": 0 }; font.pixelSize: Style.micro
                color: Theme.withAlpha(Theme.foreground, Style.textFaint)
            }
        }
        Text {
            textFormat: Text.PlainText   // what programs and folders say is never read as markup
            id: reachText
            width: header.widths.reach
            elide: Text.ElideRight
            anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            text: pane.reach === "root" ? Words.tr("as the administrator")
                : pane.reach !== "" ? Words.tr("on {host}", { host: pane.reach })
                : pane.mode === "sandbox" ? Words.tr("sandbox · home only to read · no network")
                : pane.mode === "scratch" ? Words.tr("scratch · gone when this closes") : ""
            font.family: Style.monoFamily; font.features: { "liga": 0, "calt": 0 }; font.pixelSize: Style.micro
            color: Theme.waitingText
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
    }

    // The ledger.
    readonly property bool ledgerShown: sh.marked && !sh.fullScreen
    Item {
        id: ledger
        anchors { left: parent.left; top: header.bottom; bottom: parent.bottom }
        width: pane.ledgerShown ? Sizes.ledger : 0
        visible: pane.ledgerShown
        Repeater {
            model: pane.ledgerShown ? view.marks : []
            Item {
                id: entry
                required property var modelData
                readonly property bool failed: modelData.exit > 0
                readonly property bool lit: pane.hovered === modelData.index
                y: modelData.y; width: ledger.width; height: modelData.height
                readonly property color ink: modelData.running ? Theme.accent : failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textFaint)
                Rectangle {
                    anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: Style.stepHair; bottomMargin: Style.stepHair }
                    width: entry.failed || entry.modelData.running ? Style.stepHair : Style.hairline
                    radius: width / 2
                    color: entry.ink
                    opacity: entry.failed || entry.modelData.running || entry.lit ? 1 : Sizes.ledgerRest
                }
                Text {
                    textFormat: Text.PlainText   // what programs and folders say is never read as markup
                    visible: entry.modelData.promptY >= 0 && entry.modelData.hasOutput
                    anchors { right: parent.right; rightMargin: Style.stepGroup; top: parent.top; topMargin: entry.modelData.promptY - entry.modelData.y + (view.cellHeight - height) / 2 }
                    text: entry.modelData.running ? Ink.clock(pane.now - entry.modelData.started)
                        : entry.failed ? Words.tr("exit {code}", { code: entry.modelData.exit })
                        : Ink.span(entry.modelData.ms, Words)
                    font.family: Style.monoFamily; font.pixelSize: Style.micro; font.features: { "tnum": 1, "liga": 0, "calt": 0 }
                    color: entry.modelData.running ? Theme.accentText : entry.failed ? Theme.dangerText
                        : Theme.withAlpha(Theme.foreground, entry.lit ? 1 : Style.textDim)
                }
            }
        }
    }

    // The view is a picture of its rows. It begins and ends on the screen's own pixels: on a screen between two whole
    // scales (1.25) it would otherwise lie part of a pixel off, and every letter would be softened.
    readonly property string place: [width, height, x, y, ledger.width, rail.width, header.height, ask.visible ? ask.height : 0, view.pixelRatio].join(" ")
    onPlaceChanged: Qt.callLater(seat)
    property rect off: Qt.rect(0, 0, 0, 0)        // left and top, then right and foot
    function seat() {
        const k = view.pixelRatio, whole = v => Math.abs(v * k - Math.round(v * k)) < 0.001;
        const next = v => whole(v) ? 0 : (Math.ceil(v * k) - v * k) / k;
        const left = room => { for (let w = Math.floor(room); w > room - 21; w--) if (whole(w)) return room - w; return 0; };
        const at = pane.mapToItem(null, ledger.width, header.height), x = next(at.x), y = next(at.y);
        off = Qt.rect(x, y, left(width - ledger.width - rail.width - x), left(height - header.height - (ask.visible ? ask.height : 0) - y));
    }
    TerminalView {
        id: view
        anchors { left: ledger.right; right: rail.left; top: header.bottom; bottom: ask.visible ? ask.top : parent.bottom
                  leftMargin: pane.off.x; topMargin: pane.off.y; rightMargin: pane.off.width; bottomMargin: pane.off.height }
        session: sh
        focus: pane.current
        Accessible.role: Accessible.Terminal
        Accessible.focusable: true
        Accessible.name: Words.tr("Terminal") + (sh.cwd !== "" ? ", " + Ink.home(sh.cwd, Quickshell.env("HOME")) : "")
        Accessible.description: sh.busy ? Words.tr("{command} running", { command: sh.running }) : pane.lastSaid
        fontFamily: Style.monoFamily
        lineHeight: Sizes.leading
        padding: Style.stepGroup
        foreground: Theme.foreground
        background: Theme.background
        cursorColor: Theme.accent
        selectionColor: Theme.withAlpha(Theme.accent, Sizes.selection)
        foundColor: Theme.withAlpha(Theme.waiting, Sizes.found)
        colours: Ink.ansi(Theme)
        checksPastes: true
        onPasteAsked: text => pane.paste(text)
        onActiveFocusChanged: if (activeFocus) pane.focusedByPointer()
        onOpenLink: url => Quickshell.execDetached(["xdg-open", url])
        // A tap on a command offers what pointing at it does, for a moment; a tap elsewhere takes it away.
        onTapped: (x, y) => {
            let at = -1;
            for (const m of view.marks) if (y >= m.y && y < m.y + m.height) at = m.index;
            actions.touched = at >= 0 && at !== actions.keep;
            actions.keep = actions.touched ? at : -1;
        }
        onMenuAsked: (x, y) => menu.show(x, y)
        Keys.onPressed: event => {
            // Escape leaves the history for the prompt first, before it goes to the program.
            if (event.key === Qt.Key_Escape && view.scrolledBack > 0 && !sh.fullScreen) { view.scrollToBottom(); event.accepted = true; }
        }
        HoverHandler { id: viewHover; acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad | PointerDevice.Stylus }
    }

    // The command under the pointer (or the last one the ledger points at): its index, or -1.
    readonly property int hovered: {
        if (!viewHover.hovered && !actions.hovered) return actions.keep;
        const y = viewHover.point.position.y;
        for (const m of view.marks) if (y >= m.y && y < m.y + m.height) return m.index;
        return actions.keep;
    }
    readonly property var hoveredMark: { for (const m of view.marks) if (m.index === hovered) return m; return null; }

    // Washes over the screen: a failed command's lines faintly red, the one pointed at faintly lit.
    Repeater {
        model: pane.ledgerShown ? view.marks : []
        Rectangle {
            required property var modelData
            visible: modelData.exit > 0 || pane.hovered === modelData.index
            x: view.x; y: view.y + modelData.y; width: view.width; height: modelData.height
            color: modelData.exit > 0 ? Theme.withAlpha(Theme.danger, pane.hovered === modelData.index ? Sizes.failLit : Sizes.failWash)
                                      : Theme.tint(Sizes.litWash)
        }
    }

    // A long output's command, pinned at the top while its own line is out of sight; a press goes back to it.
    readonly property var pinned: {
        if (!ledgerShown) return null;
        for (const m of view.marks) if (m.promptY < 0 && m.hasOutput) return m;
        return null;
    }
    Rectangle {
        id: pin
        visible: !!pane.pinned
        x: view.x; y: view.y; width: view.width; height: view.cellHeight + Style.stepItem
        color: Theme.surface
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Text {
            textFormat: Text.PlainText   // what programs and folders say is never read as markup
            anchors { left: parent.left; leftMargin: view.padding; right: pinRead.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            text: pane.pinned ? "› " + pane.pinned.command : ""
            font.family: Style.monoFamily; font.features: { "liga": 0, "calt": 0 }; font.pixelSize: view.fontSize
            color: Theme.foreground
        }
        Text {
            textFormat: Text.PlainText   // what programs and folders say is never read as markup
            id: pinRead
            anchors { right: parent.right; rightMargin: view.padding; verticalCenter: parent.verticalCenter }
            text: !pane.pinned ? "" : pane.pinned.running ? Ink.clock(pane.now - pane.pinned.started)
                : pane.pinned.exit > 0 ? Words.tr("exit {code}", { code: pane.pinned.exit }) : Ink.span(pane.pinned.ms, Words)
            font.family: Style.monoFamily; font.pixelSize: Style.micro; font.features: { "tnum": 1, "liga": 0, "calt": 0 }
            color: pane.pinned && pane.pinned.running ? Theme.accentText : pane.pinned && pane.pinned.exit > 0 ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (pane.pinned) view.scrollToBlock(pane.pinned.index) }
    }

    // What a command pointed at offers, at the right of its prompt line, on the screen's own ground: a long command
    // goes on under it.
    Rectangle {
        id: under
        visible: actions.visible
        readonly property real soft: Style.stepGroup + Style.stepBlock      // the words under it fade out over this
        x: actions.x - soft; y: actions.y; width: actions.width + soft + view.padding; height: actions.height
        readonly property color ground: Qt.tint(Theme.background, actions.m && actions.m.exit > 0 ? Theme.withAlpha(Theme.danger, Sizes.failLit) : Theme.tint(Sizes.litWash))
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Theme.withAlpha(under.ground, 0) }
            GradientStop { position: Style.stepBlock / Math.max(1, under.width); color: under.ground }
        }
    }
    Row {
        id: actions
        property int keep: -1
        readonly property bool hovered: copyOut.hovered || copyCmd.hovered || again.hovered
        readonly property var m: pane.hoveredMark
        visible: !!m && m.promptY >= 0 && !m.running && m.command !== "" && pane.ledgerShown
        onMChanged: if (m) keep = m.index
        x: view.x + view.width - width - view.padding
        y: m ? view.y + m.promptY + (view.cellHeight - height) / 2 : 0
        spacing: Style.stepTight
        property bool touched: false
        Timer { running: actions.keep >= 0 && !viewHover.hovered && !actions.hovered; interval: actions.touched ? Sizes.touched : 250; onTriggered: { actions.touched = false; actions.keep = -1; } }
        Act { id: copyOut; flat: true; height: Sizes.chip; words: pane.copied === "out" ? Words.tr("Copied") : Words.tr("Copy output"); visible: !!actions.m && actions.m.hasOutput; onClicked: pane.copyOutput(actions.m.index) }
        Act { id: copyCmd; flat: true; height: Sizes.chip; words: pane.copied === "cmd" ? Words.tr("Copied") : Words.tr("Copy command"); onClicked: pane.copyCommand(actions.m.index) }
        // Not for a command typed over several lines: typed back, its continuation prompts would run as commands.
        Act { id: again; flat: true; height: Sizes.chip; words: pane.copied === "typed" ? Words.tr("Something is typed") : Words.tr("Run again"); visible: !sh.busy && sh.alive && actions.m && (actions.m.command || "").indexOf("\n") < 0; onClicked: pane.runAgain(actions.m.index) }
    }
    property string copied: ""
    Timer { id: copiedFor; interval: Sizes.copiedFor; onTriggered: pane.copied = "" }
    function copyOutput(i) { view.selectBlock(i); view.copy(); view.clearSelection(); copied = "out"; copiedFor.restart(); }
    function copyCommand(i) { view.copyText(sh.blockCommand(i)); copied = "cmd"; copiedFor.restart(); }
    // Typed at the prompt as it was, then Enter: it runs where the shell is now, as anything typed would. What you had
    // begun to type is taken out first (Ctrl+E, Ctrl+U) and stands there again at the next prompt.
    property string begun: ""
    function runAgain(i) {
        const c = sh.blockCommand(i);
        if (!c || c.indexOf("\n") >= 0 || sh.busy) return;
        const typed = sh.typed();
        if (typed.indexOf("\n") >= 0) { copied = "typed"; copiedFor.restart(); return; }     // more than a line of it: that is yours to finish
        begun = typed;
        view.scrollToBottom(); sh.type((typed ? "\x05\x15" : "") + c + "\r"); focusScreen();
    }
    Timer { id: giveBack; interval: 120; onTriggered: { const t = pane.begun; pane.begun = ""; if (t && !sh.busy && sh.alive && sh.typed() === "") sh.type(t); } }

    // The history's strip: every command, the view as a bracket. Its room is kept whether or not there is history
    // yet, so the screen's width never changes because the history grew.
    Item {
        id: rail
        anchors { right: parent.right; top: header.bottom; bottom: parent.bottom; rightMargin: Style.stepTight }
        width: sh.fullScreen ? 0 : Sizes.rail
        readonly property bool shown: sh.historyLines > 0 && !sh.fullScreen
        visible: shown
        readonly property real total: Math.max(1, sh.historyLines + sh.rows)
        readonly property real span: height - 2 * Style.stepGroup
        function yOf(line) { return Style.stepGroup + Math.max(0, line) / total * span; }
        Rectangle {
            x: 0; width: parent.width
            y: rail.yOf(view.topLine); height: Math.max(Style.stepItem, sh.rows / rail.total * rail.span)
            radius: Style.stepHair
            color: Theme.tint(Sizes.bracket)
            border.width: Style.hairline; border.color: Theme.tint(Sizes.bracketLine)
        }
        Repeater {
            model: rail.shown ? sh.blocks : []
            Rectangle {
                required property var modelData
                visible: modelData.prompt >= sh.firstLine
                x: Style.stepHair; width: rail.width - 2 * Style.stepHair; height: Style.stepHair
                y: rail.yOf(modelData.prompt - sh.firstLine)
                color: modelData.running ? Theme.accent : modelData.exit > 0 ? Theme.danger : Theme.tint(Sizes.tick)
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function go(y) { view.scrollBy(Math.round((y - Style.stepGroup) / rail.span * rail.total) - view.topLine - Math.floor(sh.rows / 2)); }
            onPressed: mouse => go(mouse.y)
            onPositionChanged: mouse => { if (pressed) go(mouse.y); }
        }
    }

    // Corner marks frame a pane among others; the accent says which has the keys.
    Item {
        anchors.fill: parent
        visible: pane.framed
        Repeater {
            model: 4
            Item {
                required property int index
                readonly property real arm: Sizes.mark
                x: index % 2 ? parent.width - arm : 0; y: index > 1 ? parent.height - arm : 0
                width: arm; height: arm
                readonly property color ink: pane.current ? Theme.accent : Theme.tint(Sizes.markRest)
                Rectangle { width: parent.width; height: Style.hairline; y: index > 1 ? parent.height - height : 0; color: parent.ink }
                Rectangle { width: Style.hairline; height: parent.height; x: index % 2 ? parent.width - width : 0; color: parent.ink }
            }
        }
    }

    // Search: over the top right, the count beside what is typed. Enter goes up the history, Shift+Enter down.
    Rectangle {
        id: search
        visible: false
        anchors { top: header.bottom; right: rail.left; margins: Style.stepGroup }
        width: Math.min(parent.width - 2 * Style.stepGroup, Sizes.fieldWidth)
        height: field.height
        radius: Style.buttonRadius
        color: Theme.surface
        FindBox {
            id: field
            width: parent.width
            compact: true
            mono: true
            hint: Words.tr("Find")
            named: Words.tr("Find in the terminal")
            spared: count.text === "" ? 0 : count.implicitWidth + Style.stepItem
            onTextChanged: view.search = text
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) { pane.closeSearch(); event.accepted = true; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { view.findNext(event.modifiers & Qt.ShiftModifier ? 1 : -1); event.accepted = true; }
            }
            Label {
                id: count
                anchors { right: parent.right; rightMargin: Style.fieldCompact; verticalCenter: parent.verticalCenter }
                text: field.text === "" ? "" : view.found === 0 ? Words.tr("none") : Words.tr("{at} of {n}", { at: view.foundAt, n: view.found })
                font.pixelSize: Style.micro; font.features: { "tnum": 1 }
                color: Theme.withAlpha(Theme.foreground, Style.textDim)
            }
        }
    }

    TermMenu {
        id: menu
        anchors.fill: parent
        view: view
        session: sh
        onFindAsked: pane.openSearch()
        onGone: pane.focusScreen()
        onCopyOutputAsked: index => pane.copyOutput(index)
        onLinkAsked: url => Quickshell.execDetached(["xdg-open", url])
    }

    // It could not start: what, and the one thing to do.
    Rectangle {
        visible: pane.failedToStart
        anchors.fill: parent
        color: Theme.background
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 2 * Style.stepBlock, Sizes.fieldWidth)
            spacing: Style.stepGroup
            Centred {
                width: parent.width
                text: Words.tr("{program} could not be started", { program: pane.run.length ? pane.run[0] : (Quickshell.env("SHELL") || "bash") })
                color: Theme.dangerText
            }
            Centred {
                width: parent.width
                text: pane.mode === "sandbox" ? Words.tr("The sandbox needs bubblewrap (bwrap).") : Words.tr("It is not installed, or it is not a program.")
                font.pixelSize: Style.caption; dim: Style.textDim
            }
            Act { anchors.horizontalCenter: parent.horizontalCenter; words: Words.tr("Close"); onClicked: pane.leave() }
        }
    }

    // Closing while something runs: say what would stop, and let the person choose.
    Rectangle {
        id: ask
        visible: false
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Sizes.ask
        color: Theme.surface
        Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Label {
            anchors { left: parent.left; leftMargin: Style.stepBlock; right: buttons.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            elide: Text.ElideRight
            text: Words.tr("{command} is still running. Closing stops it.", { command: sh.running !== "" ? sh.running : sh.title })
        }
        Row {
            id: buttons
            anchors { right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            spacing: Style.stepItem
            Act {
                words: Words.tr("Keep it")
                onClicked: { ask.visible = false; pane.focusScreen(); }
                Keys.onEscapePressed: { ask.visible = false; pane.focusScreen(); }
            }
            Act {
                id: stopButton
                danger: true
                words: Words.tr("Stop and close")
                onClicked: { ask.visible = false; sh.hangUp(); pane.leave(); }
                Keys.onEscapePressed: { ask.visible = false; pane.focusScreen(); }
            }
        }
    }

    PasteCheck {
        id: pasteCheck
        anchors.fill: parent
        onPaste: text => { sh.paste(text); pane.focusScreen(); }
        onOpenChanged: if (!open) pane.focusScreen()
    }
}
