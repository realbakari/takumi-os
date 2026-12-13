// The window's page. In a wide window the list is at the left and the open note at the right; in a narrow one
// there is one of them at a time, under a header: the name, and one quiet line saying how long the open note is
// and whether it is kept. The note is the page: writing no wider than reads well, from the window's margin, and
// under it, quietly, what can be done with it.
// It keeps itself: a moment after typing stops, and whenever the note is left, the window loses the keys or
// closes. The list is found through as you type (takumi notes find), the arrows walk it and Return opens the
// note. Esc steps back: out of a question, then what was typed to find, then the window closes.
import QtQuick
import "../Look"
import "../Parts"
import "Desk.js" as Desk

FocusScope {
    id: page
    property var store: null                 // NotesModel
    property var positions: []
    property string cursorId: ""             // the row the arrows are on; it follows the open note
    property bool reading: true              // narrow: the note is in front of the list
    property bool drawn: false               // the note is shown as its Markdown draws, not as its letters: for reading, not writing
    // The note as Markdown reads it: its first line a heading whether or not it was marked as one, and every line
    // end kept as one (Markdown alone would run the lines together), but for what is fenced as code.
    function asDrawn(text) {
        const lines = String(text).split("\n");
        let fenced = false;
        for (let i = 0; i < lines.length; i++) {
            if (/^\s*(```|~~~)/.test(lines[i])) { fenced = !fenced; continue; }
            if (fenced || lines[i].trim() === "") continue;
            if (i === 0 && !/^#{1,6}\s/.test(lines[i])) lines[i] = "# " + lines[i];
            else if (!/^#{1,6}\s/.test(lines[i])) lines[i] += "  ";
            // A link in the accent: Markdown drawn by Qt keeps its own blue, whatever linkColor says
            lines[i] = lines[i].replace(/\[([^\]]+)\]\(([^)\s]+)\)/g, (all, words, to) => "<a href=\"" + to + "\"><font color=\"" + Theme.accent + "\">" + words + "</font></a>");
        }
        return lines.join("\n");
    }
    // The list under headings: what is pinned, then by when each note was last changed. While words are being
    // looked for there are no headings: the notes come in the order they were found.
    readonly property var listed: {
        const notes = store ? store.notes : [], out = [];
        if (!store || store.listedQuery !== "") return notes.map(n => ({ note: n, heading: "" }));
        const start = new Date(); start.setHours(0, 0, 0, 0);
        const today = start.getTime() / 1000, day = 86400;
        let last = "";
        for (const n of notes) {
            const under = n.pinned ? Words.tr("Pinned") : n.modified >= today ? Words.tr("Today") : n.modified >= today - day ? Words.tr("Yesterday")
                        : n.modified >= today - 7 * day ? Words.tr("This week") : n.modified >= today - 30 * day ? Words.tr("This month") : Words.tr("Earlier");
            if (under !== last) { out.push({ note: null, heading: under }); last = under; }
            out.push({ note: n, heading: "" });
        }
        return out;
    }
    property bool asking: false              // "Take it out?" is on show
    property bool setting: false             // the page is being given a note's text: that is not typing
    readonly property bool ready: store !== null && store.loaded
    readonly property bool broken: ready && store.problem !== ""
    readonly property bool wide: width >= Sizes.wideAbove
    readonly property bool listShown: !broken && (wide || !reading)
    readonly property bool noteShown: !broken && (wide || reading)
    readonly property bool bare: Desk.blank(edit.text)
    readonly property bool unkept: store !== null && edit.text !== store.keptText

    readonly property bool pending: !store || Desk.searching(ready, seek.running, search.text, store.query, store.listedQuery)
    property bool openResult: false

    // --- What the person does ---
    function open(id) {
        openResult = false;
        asking = false;
        cursorId = id;
        store.go(id, edit.text);
        reading = true;
        edit.take();
    }
    function fresh() {
        openResult = false;
        asking = false;
        cursorId = "";
        store.fresh(edit.text);
        drawn = false;
        reading = true;
        edit.take();
    }
    // A note asked for from outside (takumi notes open <id>).
    function reveal(id) { if (id !== "") open(id); }
    function move(by) {
        if (pending) return;
        const all = store.notes;
        if (all.length === 0) return;
        const at = all.findIndex(n => n.id === cursorId);
        const to = at < 0 ? 0 : Math.max(0, Math.min(all.length - 1, at + by));
        cursorId = all[to].id;
        showCursor();
        if (wide) store.go(cursorId, edit.text);
    }
    function accept() {
        if (pending) {
            // Return can precede both the typing pause and the matching process reply.
            openResult = true;
            seek.stop();
            store.find(search.text);
            if (pending) return;
            openResult = false;
        }
        const all = store.notes;
        if (all.length === 0) return;
        const at = all.findIndex(n => n.id === cursorId);
        open(all[Math.max(0, at)].id);
    }
    function look() {
        asking = false;
        reading = false;
        search.take();
    }
    function toggleRead() {
        drawn = !drawn;
        edit.take();
        if (!drawn) Qt.callLater(sheet.follow);
    }
    function keepNow() {
        pause.stop();
        if (store !== null && !store.moving) store.keep(edit.text);
    }
    function close() { pause.stop(); store.quit(edit.text); }
    // The one on show takes the keys, so nothing out of sight is typed into.
    function settle() {
        if (!listShown && noteShown) edit.take();
        else if (!noteShown && listShown) search.take();
    }

    onListShownChanged: Qt.callLater(page.settle)
    onNoteShownChanged: Qt.callLater(page.settle)
    Component.onCompleted: edit.take()

    Connections {
        target: page.store
        // TextEdit moves the caret when switching readOnly. Capture the
        // outgoing selection first and restore after editing is enabled again.
        function onMovingChanged() {
            if (page.store.moving) sheet.mark = sheet.capture();
            page.setting = true;
            edit.readOnly = page.store.moving;
            page.setting = false;
            if (!page.store.moving) sheet.restore();
        }
        function onOpened(text) {
            // opened arrives before the model mirrors the incoming document.
            if (!page.store.clash && !page.unkept)
                page.positions = Desk.remember(page.positions, page.store.openId, page.store.revision, sheet.mark ?? sheet.capture());
            sheet.mark = Desk.positionFor(page.positions, page.store.desk.doc);
            page.setting = true;
            edit.text = text;
            page.setting = false;
            pause.stop();
            if (!page.store.moving) sheet.restore();
            page.asking = false;
        }
        function onMissed() { page.cursorId = page.store.openId; }
        function onOpenIdChanged() { if (page.store.openId !== "") page.cursorId = page.store.openId; }
        function onNotesChanged() { Qt.callLater(page.showCursor); }
        function onListRead() {
            if (page.pending) return;
            page.markFound();
            if (page.openResult) {
                page.openResult = false;
                if (search.active && !page.broken) page.accept();
            }
        }
    }
    // While the field has the keys and something is being looked for, the first note found is the marked one
    // until the arrows move it, so Return opens the first.
    function markFound() {
        const all = store.notes;
        if (search.active && store.query !== "" && all.length > 0 && !all.some(n => n.id === cursorId)) cursorId = all[0].id;
    }
    // The list changed: the marked row stays in view.
    function showCursor() {
        const at = Desk.rowIndex(listed, cursorId);
        if (at >= 0) rows.positionViewAtIndex(at, ListView.Contain);
    }
    function sought() {
        openResult = false;
        if (search.text.trim() === "") { seek.stop(); cursorId = store.openId; store.find(""); }
        else { cursorId = ""; seek.restart(); }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (event.isAutoRepeat) { event.accepted = true; return; }
            if (page.asking) page.asking = false;
            else if (search.text !== "") search.clear();
            else page.close();
            event.accepted = true;
        } else if (event.modifiers & Qt.ControlModifier) {
            if (event.isAutoRepeat && [Qt.Key_N, Qt.Key_F, Qt.Key_R].includes(event.key)) {
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_N) { page.fresh(); event.accepted = true; }
            else if (event.key === Qt.Key_F) { page.look(); event.accepted = true; }
            else if (event.key === Qt.Key_R && page.noteShown) { page.toggleRead(); event.accepted = true; }
        }
    }

    // Typing stops, and the note is kept.
    Timer {
        id: pause
        interval: Sizes.pause
        onTriggered: page.keepNow()
    }
    // Typing in the field stops, and the notes are looked through.
    Timer {
        id: seek
        interval: Sizes.findPause
        onTriggered: page.store.find(search.text)
    }

    // --- The folder cannot be read: one page, in the middle. ---
    Column {
        anchors.centerIn: parent
        width: Math.min(page.width - Sizes.pad * 2, Sizes.measure)
        spacing: Style.stepItem
        visible: page.broken
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Style.heading
            font.letterSpacing: Style.heading * Style.headingTracking
            text: Words.tr("Notes cannot open its folder")
        }
        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Theme.danger
            text: page.store ? page.store.problem : ""
        }
    }

    // What the header says beside the name. With a note open: how long it is and whether it is kept; otherwise how
    // many notes there are. What the last action said, when it did not fail, comes first.
    function said() {
        if (!store || broken) return "";
        if (store.said !== "" && !store.failed) return store.said;
        if (noteShown && (store.openId !== "" || !bare)) {
            const kept = store.clash || store.failed || bare ? ""
                       : unkept || store.keeping ? Words.tr("Keeping…") : store.openId !== "" ? Words.tr("Kept") : "";
            if (!wide && kept !== "" && (unkept || store.keeping)) return kept;
            return [store.openId !== "" ? Words.n(store.words, "{n} word", "{n} words") : "", kept].filter(t => t !== "").join(" · ");
        }
        if (!ready) return "";
        return store.total === 0 ? Words.tr("No notes yet") : Words.n(store.total, "{n} note", "{n} notes");
    }

    // --- The name, and one quiet sentence; in a narrow window with a note open, the way back to the list ---
    Item {
        id: header
        x: Sizes.pad
        y: Sizes.pad
        width: page.width - Sizes.pad * 2
        height: Math.max(title.implicitHeight, Sizes.act)
        visible: !page.broken
        Label {
            id: title
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.max(0, (page.wide ? Sizes.listWidth : header.width) - (back.visible ? back.width : newAct.width) - Style.stepGroup))
            text: Words.tr("Notes")
            font.pixelSize: Style.heading
            font.letterSpacing: Style.heading * Style.headingTracking
            font.weight: Font.DemiBold
        }
        Label {
            visible: page.wide || back.visible
            anchors.left: page.wide ? parent.left : title.right
            anchors.leftMargin: page.wide ? notePane.x + notePane.columnX - Sizes.pad : Style.stepGroup
            anchors.right: back.visible ? back.left : parent.right
            anchors.rightMargin: back.visible ? Style.stepItem : 0
            anchors.baseline: title.baseline
            text: page.said()
            font.pixelSize: Style.body
            dim: Style.textDim
            elide: Text.ElideRight
        }
        Act {
            id: newAct
            visible: page.listShown
            x: (page.wide ? Sizes.listWidth : header.width) - width
            anchors.verticalCenter: parent.verticalCenter
            strong: true
            text: Words.tr("New note")
            onClicked: page.fresh()
        }
        Act {
            id: back
            anchors.right: parent.right
            anchors.rightMargin: -Style.stepGroup
            anchors.verticalCenter: parent.verticalCenter
            visible: !page.wide && page.noteShown
            text: Words.tr("All notes")
            onClicked: page.look()
        }
    }

    // --- The list ---
    Item {
        id: listPane
        visible: page.listShown
        anchors.top: header.bottom
        anchors.topMargin: Style.stepRegion
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Sizes.pad
        anchors.left: parent.left
        anchors.leftMargin: Sizes.pad
        width: page.wide ? Sizes.listWidth : parent.width - Sizes.pad * 2

        Field {
            id: search
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: -Sizes.inset
            onActiveChanged: if (!active) page.openResult = false
            hint: Words.tr("Find in notes")
            onTextChanged: page.sought()
            onMoved: by => page.move(by)
            onAccepted: page.accept()
        }
        ListView {
            id: rows
            anchors.top: search.bottom
            anchors.topMargin: Style.stepGroup
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.leftMargin: -Sizes.inset   // a row's words stand under the field's, its wash reaching into the margin
            anchors.right: parent.right
            clip: true
            spacing: Style.rowGap
            boundsBehavior: Flickable.StopAtBounds
            enabled: !page.pending
            opacity: page.pending ? Style.textFaint : 1
            Behavior on opacity { NumberAnimation { duration: Style.quick } }
            model: page.listed
            delegate: Item {
                id: listedRow
                required property var modelData
                required property int index
                width: ListView.view.width
                height: modelData.note !== null ? Sizes.row : Sizes.heading + (index > 0 ? Style.stepItem : 0)
                Label {
                    visible: listedRow.modelData.note === null
                    anchors.left: parent.left; anchors.leftMargin: Sizes.inset
                    anchors.bottom: parent.bottom; anchors.bottomMargin: Style.stepTight
                    micro: true
                    text: listedRow.modelData.heading
                }
                NoteRow {
                    visible: listedRow.modelData.note !== null
                    anchors.fill: parent
                    note: listedRow.modelData.note ?? ({})
                    current: listedRow.modelData.note !== null && listedRow.modelData.note.id === page.cursorId
                    onClicked: page.open(listedRow.modelData.note.id)
                }
            }
        }
        // Nothing to list: no notes yet, or none with those words.
        Column {
            anchors.top: rows.top
            anchors.topMargin: Style.stepGroup
            anchors.left: parent.left
            anchors.right: parent.right
            spacing: Style.stepSnug
            visible: !page.pending && page.store.notes.length === 0
            Label {
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: page.store && page.store.query !== "" ? Words.tr("Nothing found for “{words}”", { words: page.store.query })
                                                            : Words.tr("No notes yet")
            }
            Label {
                width: parent.width
                visible: page.store !== null && page.store.query === ""
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.pixelSize: Style.caption
                dim: Style.textDim
                text: page.store ? Words.tr("What you write is kept as a plain file in {folder}.", { folder: page.store.folder }) : ""
            }
        }
    }

    // One line between the list and the note.
    Rectangle {
        id: divide
        visible: page.wide && page.listShown
        anchors.top: listPane.top
        anchors.bottom: listPane.bottom
        x: Sizes.pad + Sizes.listWidth + Style.stepRegion
        width: Style.hairline
        color: Theme.tint(Sizes.rule)
    }

    // --- The note ---
    Item {
        id: notePane
        visible: page.noteShown
        anchors.top: header.bottom
        anchors.topMargin: Style.stepRegion
        anchors.bottom: parent.bottom
        x: page.wide ? divide.x + divide.width : 0
        width: parent.width - x
        // Everything in the pane keeps to one column from the window's margin (or the line's gap) to the margin at
        // the right; the writing in it keeps to its measure, so a line never runs longer than reads well.
        readonly property int columnX: page.wide ? Style.stepRegion : Sizes.pad
        readonly property int column: Math.max(0, width - columnX - Sizes.pad)
        readonly property int measure: Math.min(column, Sizes.measure)

        // What needs the person: the file changed underneath, or the note could not be written.
        Column {
            id: notice
            x: notePane.columnX
            anchors.top: parent.top
            width: notePane.column
            spacing: Style.stepSnug
            Label {
                width: parent.width
                visible: page.store !== null && page.store.clash
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: Theme.waiting
                text: Words.tr("This note’s file changed on the disk since you opened it. Whose do you keep?")
            }
            Item {
                width: parent.width
                height: Sizes.act
                visible: page.store !== null && page.store.clash
                Row {
                    x: -Style.stepGroup
                    spacing: Style.stepTight
                    Act {
                        text: Words.tr("Keep mine")
                        onClicked: page.store.keepMine(edit.text)
                    }
                    Act {
                        text: Words.tr("Take the file’s")
                        onClicked: page.store.takeTheFile()
                    }
                }
            }
            Label {
                width: parent.width
                visible: page.store !== null && page.store.failed
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: Theme.danger
                text: page.store ? page.store.said : ""
            }
        }

        // The writing. It scrolls under the wheel or two fingers, and follows the cursor.
        Item {
            id: sheet
            anchors.top: notice.bottom
            anchors.topMargin: notice.height > 0 ? Style.stepGroup : 0
            anchors.bottom: foot.top
            anchors.bottomMargin: foot.height > 0 ? Style.stepGroup : 0
            anchors.left: parent.left
            anchors.right: parent.right
            clip: true
            property real offset: 0
            readonly property real room: Math.max(0, (page.drawn ? drawing.height : edit.height) - height)
            onRoomChanged: offset = Math.min(offset, room)
            // A shorter window can cover a stationary caret without changing
            // cursorRectangle. Follow only a caret that was already in view,
            // leaving a manual scroll away from the insertion point alone.
            property real previousHeight: 0
            Component.onCompleted: previousHeight = height
            onHeightChanged: {
                const r = edit.cursorRectangle;
                if (edit.activeFocus && !page.drawn && height < previousHeight
                        && r.y >= offset && r.y + r.height <= offset + previousHeight)
                    Qt.callLater(sheet.follow);
                previousHeight = height;
            }
            property var mark: null
            function capture() {
                const r = edit.cursorRectangle;
                return {
                    anchor: edit.cursorPosition === edit.selectionStart ? edit.selectionEnd : edit.selectionStart,
                    cursor: edit.cursorPosition, offset: offset, width: edit.width, drawn: page.drawn,
                    inView: r.y >= offset && r.y + r.height <= offset + height
                };
            }
            function restore() {
                page.setting = true;
                if (mark) edit.select(mark.anchor, mark.cursor);
                else edit.cursorPosition = 0;
                page.setting = false;
                offset = mark && mark.drawn === page.drawn ? Math.min(room, mark.offset) : 0;
                if (mark && !page.drawn && (mark.inView || mark.width !== edit.width || mark.drawn)) follow();
                mark = null;
            }
            function follow() {
                const r = edit.cursorRectangle, edge = Style.stepBlock;
                if (r.y - edge < offset) offset = Math.max(0, r.y - edge);
                else if (r.y + r.height + edge > offset + height) offset = Math.min(room, r.y + r.height + edge - height);
            }

            TextEdit {
                id: edit
                visible: !page.drawn
                function take() { if (page.drawn) drawing.forceActiveFocus(); else forceActiveFocus(); }
                x: notePane.columnX
                y: -sheet.offset
                width: notePane.measure
                height: Math.max(sheet.height, implicitHeight)
                topPadding: 0
                bottomPadding: Style.stepRegionWide
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: Theme.withAlpha(Theme.foreground, Sizes.bodyInk)
                selectionColor: Theme.accentTint(Style.fillTileOn)
                selectedTextColor: Theme.foreground
                selectByMouse: true
                font.family: Style.uiFamily
                font.pixelSize: Sizes.writing
                Accessible.role: Accessible.EditableText
                Accessible.name: Words.tr("The note")
                onTextChanged: if (!page.setting) { page.store.hush(); pause.restart(); }
                onActiveFocusChanged: if (!activeFocus) page.keepNow()
                onCursorRectangleChanged: if (!page.setting) sheet.follow()
            }
            // The first line is the note's title: the same letters in the same place, in the full ink. Plain text
            // has one size and one weight, so the title is told from the rest by strength alone.
            Text {
                x: edit.x
                y: edit.y + edit.topPadding
                width: edit.width
                visible: !page.drawn && !edit.inputMethodComposing && edit.text !== "" && edit.selectedText === ""
                text: edit.text.split("\n", 1)[0]
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Theme.foreground
                font: edit.font
            }
            // The note drawn: headings as headings, lists as lists, what is marked strong as strong, code in the
            // code face, links you can press. The file is untouched; this is only how it is read.
            Text {
                id: drawing
                visible: page.drawn
                x: notePane.columnX
                y: -sheet.offset
                width: notePane.measure
                topPadding: 0
                bottomPadding: Style.stepRegionWide
                textFormat: Text.MarkdownText
                text: page.drawn ? page.asDrawn(edit.text) : ""
                wrapMode: Text.Wrap
                lineHeight: Sizes.leading
                color: Theme.foreground
                linkColor: Theme.accent
                font.family: Style.uiFamily
                font.pixelSize: Sizes.writing
                onLinkActivated: link => Qt.openUrlExternally(link)
                Keys.onPressed: event => {
                    const jump = Math.max(Style.stepBlock, sheet.height - Sizes.writing * 2);
                    let next = sheet.offset;
                    if (event.key === Qt.Key_PageDown) next += jump;
                    else if (event.key === Qt.Key_PageUp) next -= jump;
                    else if (event.key === Qt.Key_Down) next += Sizes.writing * Sizes.leading;
                    else if (event.key === Qt.Key_Up) next -= Sizes.writing * Sizes.leading;
                    else if (event.key === Qt.Key_Home) next = 0;
                    else if (event.key === Qt.Key_End) next = sheet.room;
                    else return;
                    sheet.offset = Math.max(0, Math.min(sheet.room, next));
                    event.accepted = true;
                }
            }
            Label {
                x: edit.x
                y: edit.y + edit.topPadding
                width: edit.width
                visible: edit.text === "" && !page.drawn
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                font.weight: Font.Normal
                font.pixelSize: Sizes.writing
                dim: Style.textFaint
                text: Words.tr("Write here. The first line is the note’s title.")
            }
            Rectangle {
                visible: sheet.room > 0
                anchors.right: parent.right; anchors.rightMargin: Style.stepSnug
                width: Sizes.rail; radius: width / 2
                height: Math.min(sheet.height, Math.max(Style.stepRegion, sheet.height * sheet.height / (sheet.height + sheet.room)))
                y: sheet.room > 0 ? sheet.offset / sheet.room * (sheet.height - height) : 0
                color: Theme.tint(Style.textFaint)
            }
            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    const d = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2;
                    sheet.offset = Math.max(0, Math.min(sheet.room, sheet.offset - d));
                }
            }
        }

        // Under a kept note, quietly, what can be done with it; its length and whether it is kept are in the header.
        // Taking it out asks here first. A note not kept yet has nothing here, so nothing is drawn.
        Column {
            id: foot
            x: notePane.columnX
            anchors.bottom: parent.bottom
            anchors.bottomMargin: Style.stepBlock
            width: notePane.column
            spacing: Style.stepSnug

            Rectangle {
                width: Math.min(parent.width, verbs.naturalWidth + Style.stepTight * 2)
                height: verbs.implicitHeight + Style.stepTight * 2
                visible: !page.asking && page.store !== null && page.store.openId !== ""
                color: Theme.surface
                radius: Style.fieldRadius
                border.color: Theme.tint(Style.lineHair)
                border.width: Style.hairline
                Flow {
                    id: verbs
                    readonly property int inset: notePane.column < Sizes.listWidth + Sizes.act ? Style.stepSnug : Style.stepGroup
                    readonly property real naturalWidth: readButton.width + pinButton.width + filesButton.width + trashButton.width + spacing * 3
                    x: Style.stepTight; y: Style.stepTight
                    width: parent.width - Style.stepTight * 2
                    spacing: Style.stepTight
                    Act {
                        id: readButton
                        inset: verbs.inset
                        text: page.drawn ? Words.tr("Write") : Words.tr("Read")
                        onClicked: page.toggleRead()
                    }
                    Act {
                        id: pinButton
                        inset: verbs.inset
                        text: page.store && page.store.pinned ? Words.tr("Unpin") : Words.tr("Pin")
                        onClicked: page.store.pin(edit.text, !page.store.pinned)
                    }
                    Act {
                        id: filesButton
                        inset: verbs.inset
                        text: Words.tr("Show in Files")
                        onClicked: page.store.files(edit.text)
                    }
                    Act {
                        id: trashButton
                        inset: verbs.inset
                        text: Words.tr("Take out")
                        onClicked: page.asking = true
                    }
                }
            }
            Label {
                width: parent.width
                visible: page.asking
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: page.store ? Words.tr("Take “{title}” out? It goes to the Trash, where Files can put it back.", { title: page.store.title }) : ""
            }
            Item {
                width: parent.width
                height: Sizes.act
                visible: page.asking
                Row {
                    x: -Style.stepGroup
                    spacing: Style.stepTight
                    Act {
                        danger: true
                        text: Words.tr("Take out")
                        onClicked: { page.asking = false; pause.stop(); page.cursorId = ""; page.store.takeOut(); edit.take(); }
                    }
                    Act {
                        text: Words.tr("Keep")
                        onClicked: page.asking = false
                    }
                }
            }
        }
    }
}
