// Files' one page. Down the left, the places. Along the top, the way back and on, the path (Ctrl+L types one),
// and the two lenses with the three orders. Then the folder's name and its sentence, computed from what is in
// it. Then what is going (a copy or a move, how far) or what was last done, with the key that takes it back.
// The body is the folder through the chosen lens; along the foot, when everything here changed. Space shows
// the item under the keys at the right. Everything is reachable from the keys; the pointer does the same.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: page
    property var store: null
    focus: true
    readonly property var lens: store && store.lens === "grid" ? tiles : ledger
    function said() {
        if (!store || !store.loaded) return store && store.problem !== "" ? "" : Words.tr("Reading");
        const n = store.view.length, parts = [];
        if (store.inTrash) return n === 0 ? Words.tr("The Trash is empty") : Words.n(n, "{n} item in the Trash, to put back or leave", "{n} items in the Trash, to put back or leave");
        if (n === 0) parts.push(Words.tr("Nothing here"));
        else parts.push(Words.n(n, "{n} item", "{n} items"));
        if (store.fileBytes > 0) parts.push(Words.tr("{size} in files", { size: store.size(store.fileBytes) }));
        if (store.today > 0) parts.push(Words.n(store.today, "{n} changed today", "{n} changed today"));
        if (!store.showHidden && store.hiddenCount > 0) parts.push(Words.n(store.hiddenCount, "{n} hidden", "{n} hidden"));
        if (!store.writable) parts.push(Words.tr("read only"));
        return parts.join(" · ");
    }
    function chosenSaid() {
        const c = store.chosenItems;
        if (c.length < 2) return "";
        const bytes = c.reduce((s, i) => s + (i.kind === "folder" ? 0 : i.size), 0), folders = c.filter(i => i.kind === "folder").length;
        return Words.n(c.length, "{n} chosen", "{n} chosen") + (bytes > 0 ? " · " + store.size(bytes) : "") + (folders > 0 ? " · " + Words.n(folders, "{n} folder not counted", "{n} folders not counted") : "");
    }
    function refocus() { page.forceActiveFocus(); }

    component Segment: Pressable {
        id: segment
        property string words: ""
        property bool on: false
        width: segmentWords.implicitWidth + Style.stepGroup * 2
        height: Sizes.segment
        radius: Style.slotRadius
        accessibleName: words
        Accessible.checkable: true
        Accessible.checked: on
        // A setting that is on is marked in ink: the accent is kept for the item under the keys.
        Rectangle { anchors.fill: parent; radius: parent.radius; visible: segment.on; color: Theme.tint(Style.fillSelected) }
        Label { id: segmentWords; anchors.centerIn: parent; text: segment.words; font.pixelSize: Style.caption; dim: segment.on ? 1 : Style.textDim }
    }
    component Step: Pressable {
        id: step
        property string glyph: ""
        property bool can: true
        width: Sizes.segment; height: Sizes.segment
        radius: height / 2
        opacity: can ? 1 : Style.textFaint
        Icon { anchors.centerIn: parent; name: step.glyph; size: Style.iconSmall }
    }

    // --- The keys ---
    Keys.onReleased: e => { if (e.key === Qt.Key_Delete && !e.isAutoRepeat) emptier.holdStop(); }
    Keys.onPressed: e => {
        const s = store, ctrl = (e.modifiers & Qt.ControlModifier) !== 0, shift = (e.modifiers & Qt.ShiftModifier) !== 0, alt = (e.modifiers & Qt.AltModifier) !== 0;
        if (menu.open) {
            if (e.key === Qt.Key_Escape) menu.back();
            else if (e.key === Qt.Key_Down || e.key === Qt.Key_Tab) menu.walk(1);
            else if (e.key === Qt.Key_Up || e.key === Qt.Key_Backtab) menu.walk(-1);
            else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) menu.choose();
            e.accepted = true; return;
        }
        // Finding below: the field has the keys; what it leaves acts on nothing in the folder behind it.
        if (s.seeking) {
            if (ctrl && e.key === Qt.Key_H) s.showHidden = !s.showHidden;
            else if (ctrl && (e.key === Qt.Key_W || e.key === Qt.Key_Q)) Qt.quit();
            else if (ctrl && e.key === Qt.Key_F) seekField.forceActiveFocus();
            e.accepted = true; return;
        }
        const cols = s.lens === "grid" ? tiles.columns : 1, rows = Math.max(1, Math.floor(lens.height / (s.lens === "grid" ? Sizes.tileHeight : Sizes.row)));
        let done = true;
        if (ctrl && (e.key === Qt.Key_W || e.key === Qt.Key_Q)) Qt.quit();
        else if (ctrl && e.key === Qt.Key_L) { s.typingPath = true; }
        else if (ctrl && e.key === Qt.Key_H) s.showHidden = !s.showHidden;
        else if (ctrl && e.key === Qt.Key_1) s.lens = "grid";
        else if (ctrl && e.key === Qt.Key_2) s.lens = "list";
        else if (ctrl && e.key === Qt.Key_A) s.chooseAll();
        else if ((ctrl && e.key === Qt.Key_C) || e.key === Qt.Key_Copy) s.clip();     // Copy: Harmony's Super+C
        else if ((ctrl && e.key === Qt.Key_X) || e.key === Qt.Key_Cut) s.cutChosen();
        else if ((ctrl && e.key === Qt.Key_V) || e.key === Qt.Key_Paste) s.paste();   // Paste: Super+V
        else if (ctrl && e.key === Qt.Key_F) s.startSeek();
        else if (ctrl && e.key === Qt.Key_Z) s.undo();
        else if (ctrl && shift && e.key === Qt.Key_N) s.newFolder();
        else if (ctrl && e.key === Qt.Key_D) s.keep(s.folder, true);
        else if (ctrl && e.key === Qt.Key_O) s.openChosen();
        else if (ctrl && e.key === Qt.Key_R || e.key === Qt.Key_F5) s.open(s.folder, "");
        else if (shift && e.key === Qt.Key_Delete && s.inTrash) { if (!e.isAutoRepeat) emptier.holdStart(); }
        else if (e.key === Qt.Key_Delete || (ctrl && e.key === Qt.Key_Backspace)) s.trash();
        else if (e.key === Qt.Key_F2) s.startRename();
        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || (ctrl && e.key === Qt.Key_Down)) { if (s.inTrash) s.restore(); else s.openChosen(); }
        else if (e.key === Qt.Key_Backspace && s.finding !== "") { s.finding = s.finding.slice(0, -1); }
        else if (e.key === Qt.Key_Backspace || (alt && e.key === Qt.Key_Up) || (ctrl && e.key === Qt.Key_Up)) s.up();
        else if (alt && e.key === Qt.Key_Left) s.goBack();
        else if (alt && e.key === Qt.Key_Right) s.goForth();
        else if (e.key === Qt.Key_Space && s.finding === "") s.togglePeek();
        else if (e.key === Qt.Key_Escape) { if (s.peeking) s.peeking = false; else if (s.finding !== "") s.finding = ""; else { s.chosen = ({}); s.uncut(); } }
        else if (e.key === Qt.Key_Menu || (shift && e.key === Qt.Key_F10)) page.menuAtCurrent();
        else if (e.key === Qt.Key_Down) s.moveTo(s.current < 0 ? 0 : s.current + cols, shift);
        else if (e.key === Qt.Key_Up) s.moveTo(s.current < 0 ? 0 : s.current - cols, shift);
        else if (e.key === Qt.Key_Right && cols > 1) s.moveTo(s.current + 1, shift);
        else if (e.key === Qt.Key_Left && cols > 1) s.moveTo(s.current - 1, shift);
        else if (e.key === Qt.Key_Right && s.peeking) s.moveTo(s.current + 1, false);
        else if (e.key === Qt.Key_Left && s.peeking) s.moveTo(s.current - 1, false);
        else if (e.key === Qt.Key_Home) s.moveTo(0, shift);
        else if (e.key === Qt.Key_End) s.moveTo(s.view.length - 1, shift);
        else if (e.key === Qt.Key_PageDown) s.moveTo(s.current + rows * cols, shift);
        else if (e.key === Qt.Key_PageUp) s.moveTo(s.current - rows * cols, shift);
        else if (!ctrl && !alt && e.text !== "" && e.text.charCodeAt(0) >= 32 && e.text.charCodeAt(0) !== 127) s.find(e.text);
        else done = false;
        e.accepted = done;
    }
    function menuAtCurrent() { const p = lens.pointOf(store.current); menu.show(p.x, p.y, true); }
    Connections {
        target: page.store
        function onRenamingChanged() { if (page.store.renaming === "") page.refocus(); }
        function onSeekingChanged() { if (page.store.seeking) { seekField.text = ""; seekField.forceActiveFocus(); } else page.refocus(); }
        function onTypingPathChanged() { if (page.store.typingPath) { pathField.text = page.store.said(page.store.folder); pathField.forceActiveFocus(); pathField.selectAll(); } else page.refocus(); }
    }

    // --- The places ---
    Rectangle {
        id: sideGround
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
        // In a narrow window the side gives way, so the folder keeps the room.
        width: page.width >= Sizes.roomy ? Sizes.side : Sizes.sideNarrow
        color: Theme.surface
        Rectangle { anchors { right: parent.right; top: parent.top; bottom: parent.bottom } width: Style.hairline; color: Theme.tint(Style.lineHair) }
        Places {
            anchors { fill: parent; topMargin: Style.stepBlock; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
            store: page.store
        }
    }

    Item {
        id: main
        anchors { left: sideGround.right; right: parent.right; top: parent.top; bottom: parent.bottom }

        // --- Back, on, the path, the lenses ---
        Item {
            id: bar
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Style.stepRegion; rightMargin: Style.stepRegion }
            height: Sizes.bar
            Row {
                id: steps
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepHair
                Step { glyph: "prev"; can: page.store.back.length > 0; accessibleName: Words.tr("Back"); onClicked: page.store.goBack() }
                Step { glyph: "next"; can: page.store.forth.length > 0; accessibleName: Words.tr("On"); onClicked: page.store.goForth() }
            }
            // The path, a step a folder; the one you are in is not a step but where you are. Where the bar is short
            // the folders between give way to one "…" step (to the deepest of them), from the outside in: the first
            // step and the folder you are in stay, and that one gives way at its end only when nothing else is left.
            FontMetrics { id: crumbType; font.family: Style.uiFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
            FontMetrics { id: slashType; font.family: Style.monoFamily; font.pixelSize: Style.caption; font.weight: Font.Medium }
            Row {
                id: crumbs
                anchors { left: steps.right; leftMargin: Style.stepItem; right: lenses.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                visible: !page.store.typingPath && !page.store.seeking
                spacing: 0
                clip: true
                readonly property var shown: {
                    const all = parts, room = width;
                    if (all.length === 0) return [];
                    const slash = Math.ceil(slashType.advanceWidth("/")), pad = Style.stepItem * 2;
                    const w = (p, i) => Math.ceil(crumbType.advanceWidth(p.words)) + pad + (i > 0 && all[i - 1].path !== "/" ? slash : 0);
                    const last = all.length - 1, gap = Math.ceil(crumbType.advanceWidth("…")) + pad + slash;
                    let used = w(all[0], 0) + (last > 0 ? w(all[last], last) : 0), k = last - 1;
                    while (k >= 1 && used + w(all[k], k) + (k > 1 ? gap : 0) <= room) { used += w(all[k], k); k--; }
                    if (k >= 1) used += gap;
                    // The folder you are in takes what is left, at least a little.
                    const out = all.map(p => Object.assign({ fit: Infinity }, p));
                    out[last].fit = Math.max(Sizes.segment, room - (used - w(all[last], last)) - pad - slash);
                    if (k < 1) return out;
                    return [out[0], { words: "…", path: all[k].path, name: all[k].words, fit: Infinity }].concat(out.slice(k + 1));
                }
                readonly property var parts: {
                    const f = page.store.folder, h = page.store.home();
                    if (f === "") return [];
                    // The Trash is a place of its own, however deep its folder is.
                    if (page.store.inTrash) return [{ words: Words.tr("Trash"), path: f }];
                    const out = [], inHome = f === h || f.startsWith(h + "/");
                    let at = inHome ? h : "";
                    out.push({ words: inHome ? Words.tr("Home") : "/", path: inHome ? h : "/" });
                    const rest = (inHome ? f.slice(h.length) : f).split("/").filter(x => x !== "");
                    for (const r of rest) { at = at + "/" + r; out.push({ words: r, path: at }); }
                    return out;
                }
                Repeater {
                    model: crumbs.shown
                    Row {
                        id: crumb
                        required property var modelData
                        required property int index
                        readonly property bool last: index === crumbs.shown.length - 1
                        // The root is its own mark: no second slash after it.
                        Label { visible: crumb.index > 0 && crumbs.shown[crumb.index - 1].path !== "/"; anchors.verticalCenter: parent.verticalCenter; text: "/"; dim: Style.textFaint; font.family: Style.monoFamily; font.pixelSize: Style.caption }
                        Pressable {
                            width: crumbWords.width + Style.stepItem * 2
                            height: Sizes.crumb
                            radius: Style.slotRadius
                            accessibleName: crumb.modelData.name ?? crumb.modelData.words
                            onClicked: page.store.go(crumb.modelData.path, "")
                            Label { id: crumbWords; anchors.centerIn: parent; width: Math.min(implicitWidth, crumb.modelData.fit); text: crumb.modelData.words; font.pixelSize: Style.caption; dim: crumb.last ? 1 : Style.textDim }
                            DropArea { id: crumbDrop; anchors.fill: parent; keys: ["text/uri-list"]; onDropped: d => page.store.letGo(d, crumb.modelData.path) }
                            Rectangle { anchors.fill: parent; radius: parent.radius; visible: crumbDrop.containsDrag; color: Theme.accentTint(Style.fillTileOn) }
                        }
                    }
                }
            }
            // Ctrl+L: the path typed. ~ is home; Enter goes, Escape leaves it as it was.
            Rectangle {
                anchors { left: crumbs.left; right: crumbs.right; verticalCenter: parent.verticalCenter }
                height: Sizes.field
                visible: page.store.typingPath
                radius: Style.slotRadius
                color: Theme.tint(Style.fillField)
                border.width: Style.hairline
                border.color: Theme.accent
                TextInput {
                    id: pathField
                    anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
                    clip: true
                    color: Theme.foreground
                    selectionColor: Theme.accentTint(Style.fillTileOn)
                    selectedTextColor: Theme.foreground
                    font.family: Style.monoFamily
                    font.pixelSize: Style.caption
                    Accessible.role: Accessible.EditableText
                    Accessible.name: Words.tr("Go to a folder")
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { const t = text.trim(); page.store.typingPath = false; if (t !== "") page.store.go(t, ""); e.accepted = true; }
                        else if (e.key === Qt.Key_Escape) { page.store.typingPath = false; e.accepted = true; }
                        else if (e.key === Qt.Key_Tab) { page.complete(); e.accepted = true; }
                    }
                    onActiveFocusChanged: if (!activeFocus) page.store.typingPath = false
                }
            }
            // Ctrl+F: words to find below this folder. The keys stay here: the arrows walk what is found, Enter opens
            // it, Shift+Enter shows it in its folder, Escape comes back to the folder.
            Rectangle {
                anchors { left: crumbs.left; right: crumbs.right; verticalCenter: parent.verticalCenter }
                height: Sizes.field
                visible: page.store.seeking
                radius: Style.slotRadius
                color: Theme.tint(Style.fillField)
                border.width: Style.hairline
                border.color: Theme.accent
                Icon {
                    id: seekGlyph
                    anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    name: "search"
                    size: Style.iconSmall
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                TextInput {
                    id: seekField
                    anchors { left: seekGlyph.right; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: Style.stepSnug; rightMargin: Style.stepItem }
                    clip: true
                    color: Theme.foreground
                    selectionColor: Theme.accentTint(Style.fillTileOn)
                    selectedTextColor: Theme.foreground
                    font.family: Style.uiFamily
                    font.pixelSize: Style.caption
                    Accessible.role: Accessible.EditableText
                    Accessible.name: seekHint.text
                    onTextChanged: if (page.store.seeking) page.store.seek(text)
                    Keys.onPressed: e => {
                        const s = page.store, shift = (e.modifiers & Qt.ShiftModifier) !== 0, many = Math.max(1, Math.floor(found.height / Sizes.foundRow));
                        if (e.key === Qt.Key_Escape) s.endSeek();
                        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && shift) s.revealFound(s.foundAt);
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) s.openFound(s.foundAt);
                        else if (e.key === Qt.Key_Down) s.walkFound(1);
                        else if (e.key === Qt.Key_Up) s.walkFound(-1);
                        else if (e.key === Qt.Key_PageDown) s.walkFound(many);
                        else if (e.key === Qt.Key_PageUp) s.walkFound(-many);
                        else return;
                        e.accepted = true;
                    }
                    Label {
                        id: seekHint
                        anchors.fill: parent
                        visible: seekField.text === ""
                        text: Words.tr("Find by name in {name} and below", { name: page.store.placeName(page.store.folder) })
                        font.pixelSize: Style.caption
                        dim: Style.textFaint
                    }
                }
            }
            // The lenses, and the orders. Where the bar is short the three orders are one step that says the order
            // and moves to the next, so the path keeps its room.
            Row {
                id: lenses
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Style.stepHair
                readonly property bool narrow: bar.width < Sizes.barRoomy
                readonly property var orders: [{ order: "name", words: Words.tr("Name") }, { order: "changed", words: Words.tr("Changed") }, { order: "size", words: Words.tr("Size") }]
                Segment { words: Words.tr("Grid"); on: page.store.lens === "grid"; onClicked: page.store.lens = "grid" }
                Segment { words: Words.tr("List"); on: page.store.lens === "list"; onClicked: page.store.lens = "list" }
                Item { width: Style.stepGroup; height: Sizes.segment }
                Repeater {
                    model: lenses.narrow ? [] : lenses.orders
                    Segment {
                        required property var modelData
                        words: modelData.words
                        on: page.store.order === modelData.order
                        onClicked: page.store.order = modelData.order
                    }
                }
                Segment {
                    visible: lenses.narrow
                    readonly property int at: Math.max(0, lenses.orders.findIndex(o => o.order === page.store.order))
                    words: lenses.orders[at].words
                    accessibleName: Words.tr("Ordered by {order}: press for the next order", { order: lenses.orders[at].words })
                    onClicked: page.store.order = lenses.orders[(at + 1) % lenses.orders.length].order
                }
            }
        }

        // --- The name, and the sentence ---
        Item {
            id: header
            anchors { left: parent.left; right: parent.right; top: bar.bottom; leftMargin: Style.stepRegion; rightMargin: Style.stepRegion }
            height: title.implicitHeight
            Label { id: title; text: page.store.folder === "" ? "" : page.store.placeName(page.store.folder); font.pixelSize: Style.heading; font.weight: Font.DemiBold; font.letterSpacing: Style.heading * Style.displayTracking / 2; width: Math.min(implicitWidth, parent.width / 2); elide: Text.ElideMiddle }
            Label {
                anchors { left: title.right; leftMargin: Style.stepGroup; right: parent.right; baseline: title.baseline }
                text: page.chosenSaid() !== "" ? page.chosenSaid() : page.said()
                font.pixelSize: Style.body
                dim: Style.textDim
            }
        }

        // --- What is going, or what was last done ---
        Item {
            id: news
            anchors { left: parent.left; right: parent.right; top: header.bottom; leftMargin: Style.stepRegion; rightMargin: Style.stepRegion }
            height: Sizes.job
            readonly property var job: page.store.job
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.stepItem
                visible: news.job === null && page.store.last !== null
                Label {
                    text: page.store.last ? page.store.last.words : ""
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                }
                Label {
                    text: page.store.last ? Qt.formatTime(new Date(page.store.last.when * 1000), "hh:mm") + (page.store.undos.length ? "  ·  " + Words.tr("Ctrl+Z takes it back") : "") : ""
                    font.pixelSize: Style.caption
                    font.family: Style.monoFamily
                    dim: Style.textFaint
                }
            }
            // Emptying the Trash: the one act that cannot be taken back, so it is held, not pressed. The fill shows how
            // long is left; letting go before it is full does nothing. Shift+Delete held does the same from the keys.
            Pressable {
                id: emptier
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                visible: news.job === null && page.store.inTrash && page.store.items.length > 0
                raised: true
                width: emptyWords.implicitWidth + Style.stepGroup * 2
                height: Sizes.segment
                radius: Style.slotRadius
                accessibleName: Words.tr("Empty the Trash for good")
                Accessible.onPressAction: page.store.emptyTrash()
                property real held: 0
                function holdStart() { if (!fill.running) fill.restart(); }
                function holdStop() { fill.stop(); held = 0; }
                onPressedChanged: pressed ? holdStart() : holdStop()
                NumberAnimation {
                    id: fill
                    target: emptier; property: "held"; from: 0; to: 1; duration: Sizes.emptyHold
                    onFinished: { emptier.held = 0; page.store.emptyTrash(); }
                }
                Rectangle {
                    anchors { left: parent.left; top: parent.top; bottom: parent.bottom }
                    width: Math.round(parent.width * emptier.held)
                    radius: parent.radius
                    color: Theme.withAlpha(Theme.danger, Style.fillSelected)
                }
                Label {
                    id: emptyWords
                    anchors.centerIn: parent
                    text: emptier.held > 0 ? Words.tr("Keep holding to empty it for good") : Words.tr("Hold to empty the Trash")
                    font.pixelSize: Style.caption
                    color: emptier.held > 0 ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
            }
            // The languages here, by bytes, the way GitHub's Linguist shows a repository: one bar of their shares,
            // each in its own colour, and the three largest named with their share. Only where there is code.
            Row {
                id: languages
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Style.stepGroup
                visible: news.job === null && page.store.langs.length > 0 && !page.store.inTrash
                readonly property var named: page.store.langs.slice(0, 3)
                readonly property real rest: page.store.langs.slice(3).reduce((s, l) => s + l.share, 0)
                Repeater {
                    model: languages.named
                    Row {
                        required property var modelData
                        spacing: Style.stepTight
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.stepItem; height: width; radius: width / 2
                            color: parent.modelData.tint
                            border.width: Style.hairline; border.color: Theme.tint(Style.lineHair * 2)
                        }
                        Label { text: parent.modelData.lang; font.pixelSize: Style.caption; dim: Style.textDim }
                        Label { text: (parent.modelData.share * 100).toFixed(1) + "%"; font.pixelSize: Style.caption; font.family: Style.monoFamily; dim: Style.textFaint }
                    }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: languages.rest > 0
                    text: Words.tr("Other") + " " + (languages.rest * 100).toFixed(1) + "%"
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0
                    Repeater {
                        model: page.store.langs
                        Rectangle {
                            required property var modelData
                            width: Math.max(Style.hairline, Math.round(Sizes.langBar * modelData.share))
                            height: Sizes.gauge
                            color: modelData.tint
                        }
                    }
                }
            }
            // A copy or a move: where to, what now, how far in bytes, as a line and in figures.
            Item {
                anchors.fill: parent
                visible: news.job !== null
                Label {
                    id: jobWords
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width / 2)
                    font.pixelSize: Style.caption
                    elide: Text.ElideMiddle
                    text: !news.job ? "" : (news.job.verb === "move" || news.job.verb === "back" ? Words.tr("Moving to {into}", { into: news.job.into.replace(/^.*\//, "") }) : Words.tr("Copying to {into}", { into: news.job.into.replace(/^.*\//, "") }))
                          + (news.job.name ? " · " + news.job.name : "")
                }
                Rectangle {
                    id: jobTrack
                    anchors { left: jobWords.right; leftMargin: Style.stepGroup; right: jobFigures.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    height: Style.hairline
                    color: Theme.tint(Style.lineHair)
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: news.job && news.job.total > 0 ? Math.round(parent.width * Math.min(1, news.job.done / news.job.total)) : 0
                        height: Sizes.gauge
                        radius: height / 2
                        color: Theme.accent
                    }
                }
                Roll {
                    id: jobFigures
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: news.job && news.job.total > 0 ? page.store.size(news.job.done) + " / " + page.store.size(news.job.total) : ""
                    pixelSize: Style.caption
                    family: Style.monoFamily
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                }
            }
        }

        // --- The folder, through the lens ---
        Item {
            id: body
            anchors { left: parent.left; right: page.store.peeking ? peek.left : parent.right; top: news.bottom; bottom: ages.top; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
            Ledger { id: ledger; anchors.fill: parent; store: page.store; visible: page.store.lens === "list" && !page.store.seeking; onMenu: (x, y) => menu.show(x, y) }
            Tiles { id: tiles; anchors.fill: parent; store: page.store; visible: page.store.lens === "grid" && !page.store.seeking; onMenu: (x, y) => menu.show(x, y) }
            Found { id: found; anchors.fill: parent; store: page.store; visible: page.store.seeking }
            // Empty, or not to be read: said in words, with what to do next.
            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - Style.stepRegionWide * 2, Sizes.peekWidth)
                spacing: Style.stepItem
                visible: !page.store.seeking && (page.store.loaded && page.store.view.length === 0 || page.store.problem !== "")
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.subtitle
                    text: page.store.problem !== "" ? page.store.problem : page.store.inTrash ? Words.tr("Nothing in the Trash")
                        : page.store.items.length > 0 ? Words.tr("Only hidden items here") : Words.tr("Nothing here yet")
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.caption
                    dim: Style.textFaint
                    visible: page.store.problem === ""
                    text: page.store.inTrash ? Words.tr("What you put in the Trash waits here until you put it back or empty it.")
                        : page.store.items.length > 0 ? Words.tr("Ctrl+H shows them.")
                        : Words.tr("Let files go on this window to copy them in, or press Ctrl+Shift+N for a new folder.")
                }
            }
            DropArea {
                id: letGo
                anchors.fill: parent
                z: -1
                keys: ["text/uri-list"]
                onDropped: d => page.store.letGo(d, page.store.folder)
            }
            Rectangle {
                anchors.fill: parent
                visible: letGo.containsDrag
                radius: Style.tileRadius
                color: Theme.accentTint(Style.fillHover)
                border.width: Style.hairline
                border.color: Theme.accent
                Label {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.stepRegion }
                    text: page.store.draggingOut ? Words.tr("Let go to move them here") : Words.tr("Let go to copy them into {name}", { name: page.store.placeName(page.store.folder) })
                    color: Theme.accent
                }
            }
            // Letters typed to find a name.
            Rectangle {
                anchors { right: parent.right; bottom: parent.bottom; margins: Style.stepGroup }
                visible: page.store.finding !== ""
                width: findWords.implicitWidth + Style.stepGroup * 2
                height: Sizes.segment
                radius: height / 2
                color: Theme.surface
                border.width: Style.hairline
                border.color: Theme.tint(Style.lineHair)
                Label { id: findWords; anchors.centerIn: parent; text: Words.tr("Finding “{text}”", { text: page.store.finding }); font.pixelSize: Style.caption }
            }
        }

        Peek {
            id: peek
            anchors { right: parent.right; top: news.bottom; bottom: ages.top }
            width: Math.min(Sizes.peekWidth, parent.width / 2)
            visible: page.store.peeking
            store: page.store
        }

        Ages {
            id: ages
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.stepItem; rightMargin: Style.stepItem }
            height: Sizes.ages
            store: page.store
        }
        Rectangle { anchors { left: parent.left; right: parent.right; bottom: ages.top } height: Style.hairline; color: Theme.tint(Style.lineHair) }
    }

    Menu { id: menu; store: page.store; onClosed: page.refocus() }

    // Tab in the path: the folder name it starts, from the folder in view when the path is in it.
    function complete() {
        const t = pathField.text, full = t.startsWith("~") ? store.home() + t.slice(1) : t;
        const dir = full.replace(/\/[^\/]*$/, "") || "/", part = full.replace(/^.*\//, "").toLowerCase();
        if (dir !== store.folder) return;
        const hit = store.items.filter(i => i.kind === "folder" && i.name.toLowerCase().startsWith(part));
        if (hit.length === 1) pathField.text = store.said(store.join(dir, hit[0].name)) + "/";
    }
}
