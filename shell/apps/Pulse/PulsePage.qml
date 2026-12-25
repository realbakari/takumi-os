// Pulse's one page. One sentence for the whole computer is in the window's bar (said(), pulse.qml). The page starts
// with the processor's last two minutes as ribbons, each named at its right end. Then the programs, busiest first,
// each with its share on the band's own scale; and beside them the chosen program, memory and who holds it, what is
// waiting, and what is passing through. A window too narrow for two columns puts them one under the other, and one
// too low for them all lets the page travel (pulse.qml): five programs are listed at the least. Every
// mark is a reading (PulseModel.qml), and what reads nothing is not drawn: a quiet program has no figure, a wait
// that did not happen has no bar, a flow of nothing has no number. See docs/pulse.md.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null
    readonly property var now: store ? store.now : null
    readonly property bool wide: width >= Sizes.stackBelow
    readonly property int gap: Style.stepRegionWide
    // The height the window has for the page, and the least the page can be drawn in. Lower than that it is as tall as
    // it needs and travels. In one column that is everything it holds, so nothing in it scrolls apart from the page.
    property real room: height
    readonly property int listLeast: listHead.height + Style.stepTight + Sizes.row * Sizes.rowsLeast + rows.anchors.bottomMargin
    // In one column the list takes half of what the band leaves: it keeps its height when a program is chosen and the rest grows.
    readonly property int listStacked: Math.max(listLeast, Math.round((room - listBox.y - Sizes.pad) * 0.5))
    readonly property int least: Math.ceil(listBox.y + (wide ? listLeast : listStacked + Style.stepRegion + details.height) + Sizes.pad)
    // Where the chosen program is listed, for the keys to bring it into view.
    readonly property alias chosenRow: chosenPlace

    function waitingWords() {
        if (!now) return "";
        if (now.waiting.memory >= Sizes.waits) return Words.tr("programs are waiting for memory");
        if (now.waiting.disk >= Sizes.waits * 4) return Words.tr("programs are waiting for the disk");
        if (now.waiting.cpu >= Sizes.waits * 8) return Words.tr("programs are waiting for the processor");
        return Words.tr("nothing is waiting");
    }
    function said() {
        if (!store) return "";
        if (store.failed && !store.loaded) return Words.tr("This computer cannot be read");
        if (store.failed) return Words.tr("Stopped reading at {time} · what is shown is from then", { time: store.lastAt });
        if (!now) return Words.tr("Taking the first reading");
        const top = now.programs.length ? now.programs[0] : null;
        if (!wide) return top && top.cpu >= 3 ? top.name + " · " + store.share(top.cpu) : Words.tr("The computer is resting");
        const first = top && top.cpu >= 3 ? Words.tr("{who} is doing the most: {n}% of the processor", { who: top.name, n: Math.round(top.cpu) })
                                         : Words.tr("The computer is resting");
        return [first, Words.tr("memory is {n}% full", { n: Math.round(now.memory.used * 100 / Math.max(1, now.memory.total)) }), waitingWords()].join(" · ");
    }
    // A program's ink: the accent when chosen, its ribbon's strength when the band names it, none otherwise.
    function ink(id) {
        if (!store) return "transparent";
        if (id === store.chosenId) return Theme.accent;
        const k = store.named.indexOf(id);
        return k < 0 ? "transparent" : Theme.withAlpha(Theme.foreground, Sizes.inks[k] ?? Sizes.restInk);
    }
    // A mark on the band's scale: whole numbers as they are, halves with their one decimal.
    function scale(v) { return Words.percent(v, Number.isInteger(v) ? 0 : 1); }
    function kindWords(kind) {
        return kind === "desktop" ? Words.tr("the desktop") : kind === "system" ? Words.tr("the system") : kind === "kernel" ? Words.tr("the kernel") : "";
    }
    // The programs listed: the busiest first, then by what they hold, as many as fit; the chosen one always.
    // A row's bar is measured against the band's scale, or the busiest row when one reads above it (a
    // program's last second can pass the band's two-minute top), so the bars always differ as the figures do.
    readonly property real shareTop: listed.reduce((m, p) => Math.max(m, p.cpu), store ? store.ceiling : 1)
    readonly property var listed: {
        if (!now) return [];
        const fit = Math.max(1, Math.floor(rows.height / Sizes.row)), list = store.found.slice(0, fit);
        const chosen = store.chosen;
        if (chosen && !list.includes(chosen) && store.found.includes(chosen)) list[list.length - 1] = chosen;
        return list;
    }
    readonly property var unlisted: {
        if (!now) return { count: 0, memory: 0 };
        const ids = listed.map(p => p.id);
        // Finding: only the programs found that did not fit; the rest is said by the heading's "2 of 192".
        const finding = store.query.trim() !== "";
        let count = finding ? 0 : now.rest.programs, memory = finding ? 0 : now.rest.memory;
        for (const p of (finding ? store.found : now.programs)) if (!ids.includes(p.id)) { count++; memory += p.memory; }
        return { count: count, memory: memory };
    }

    function focusFind() { find.forceActiveFocus(); find.selectAll(); }
    component Head: Label { micro: true; dim: Style.textMicro }
    component Sort: Pressable {
        id: sort
        property bool memory: false
        selected: page.store !== null && page.store.byMemory === memory
        accessibleName: memory ? Words.tr("Sort by memory") : Words.tr("Sort by processor")
        activeFocusOnTab: true
        // Over its column of figures; a word longer than the column ends on the page's edge, as the figures do.
        width: Math.max(Sizes.figure + Style.stepItem, Math.ceil(caption.implicitWidth) + Style.stepItem * 2)
        height: Sizes.verb
        radius: Math.min(height / 2, Style.buttonRadius)
        FocusRing {}
        onClicked: page.store.byMemory = memory
        Keys.onReturnPressed: clicked()
        Keys.onSpacePressed: clicked()
        Label {
            id: caption
            anchors.centerIn: parent
            font.pixelSize: Style.caption
            font.weight: sort.selected ? Font.DemiBold : Font.Normal
            text: sort.memory ? Words.tr("Memory") : Words.tr("Processor")
        }
    }
    component Note: Label { font.pixelSize: Style.caption; dim: Style.textFaint; wrapMode: Text.WordWrap }
    // One reading with its name over it.
    component Reading: Column {
        property string over: ""
        property string words: ""
        spacing: Style.stepHair
        Head { text: parent.over }
        Roll { text: parent.words; pixelSize: Style.subtitle; weight: Font.DemiBold }
    }
    // What stood waiting, as a share of the last ten seconds: a name, a line as long as the share, the figure.
    component Wait: Item {
        id: wait
        property string over: ""
        property real share: 0
        property real loud: Sizes.waits
        height: Style.stepBlock
        Label { id: waitName; anchors.verticalCenter: parent.verticalCenter; text: wait.over; font.pixelSize: Style.micro; dim: Style.textDim; width: Sizes.figure * 2 }
        Rectangle {
            id: waitTrack
            anchors { left: waitName.right; right: waitFigure.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            height: Style.hairline
            color: Theme.tint(Style.lineHair)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(parent.width * Math.min(100, wait.share) / 100)
                height: Sizes.bar / 2
                radius: height / 2
                color: wait.share >= wait.loud ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
        }
        Roll { id: waitFigure; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: Words.percent(Math.round(wait.share)); pixelSize: Style.caption; family: Style.monoFamily
               color: wait.share >= wait.loud ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim) }
    }
    // A button. `held` true makes it one that must be kept pressed until it fills.
    component Verb: Rectangle {
        id: verb
        property string words: ""
        property bool held: false
        property real filled: 0
        signal done()
        width: verbWords.implicitWidth + Style.stepGroup * 2
        height: Sizes.verb
        radius: Math.min(height / 2, Style.buttonRadius)
        color: Theme.tint(press.pressed ? Style.fillPressed : press.containsMouse ? Style.fillHover : 0)
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair * 2)
        Accessible.role: Accessible.Button
        Accessible.name: words
        Accessible.onPressAction: if (!held && visible && enabled) done()
        // From the keys as from the pointer: Space or Enter presses it, and a held one fills while the key is down.
        activeFocusOnTab: true
        property bool keyDown: false
        FocusRing {}
        Keys.onPressed: event => {
            if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
            event.accepted = true;
            if (event.isAutoRepeat || verb.keyDown) return;
            verb.keyDown = true; verb.armed = true;
            if (verb.held) filling.restart();
        }
        Keys.onReleased: event => {
            if (event.key !== Qt.Key_Space && event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) return;
            event.accepted = true;
            if (event.isAutoRepeat) return;
            if (!verb.held && verb.armed) verb.done();
            verb.keyDown = false;
            verb.cancel();
        }
        onActiveFocusChanged: if (!activeFocus) { keyDown = false; cancel(); }
        // A reordered row is harmless. A different selection cancels even if the user moves back.
        readonly property int targetId: page.store ? page.store.chosenId : -1
        property bool armed: false
        function cancel() {
            armed = false;
            filling.stop();
            filled = 0;
        }
        onTargetIdChanged: cancel()
        onVisibleChanged: if (!visible) cancel()
        onEnabledChanged: if (!enabled) cancel()
        MouseArea {
            id: press
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onPressed: {
                verb.armed = true;
                if (verb.held) filling.restart();
            }
            onExited: verb.cancel()
            onCanceled: verb.cancel()
            onReleased: {
                if (!verb.held && verb.armed && containsMouse) verb.done();
                verb.cancel();
            }
        }
        NumberAnimation {
            id: filling
            target: verb
            property: "filled"
            from: 0
            to: 1
            duration: Sizes.hold
            onFinished: {
                if (verb.armed && ((press.pressed && press.containsMouse) || verb.keyDown)) verb.done();
                verb.armed = false;
                verb.filled = 0;
            }
        }
        Rectangle { visible: verb.held; width: Math.round(parent.width * verb.filled); height: parent.height; radius: parent.radius; color: Theme.withAlpha(Theme.danger, Style.fillSelected) }
        Label { id: verbWords; anchors.centerIn: parent; text: verb.words; font.pixelSize: Style.caption; color: verb.held ? Qt.tint(Theme.dangerText, Theme.tint(0.32)) : Theme.foreground }
    }

    // --- The processor's last two minutes ---
    Item {
        id: bandBox
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: bandHead.height + Style.stepItem + Math.max(page.wide ? Sizes.bandMin : Sizes.bandMinStacked,
                                                                 Math.min(Sizes.bandMax, Math.round(page.room * (page.wide ? Sizes.bandShare : Sizes.bandShareStacked))))
        Head { id: bandHead; text: now ? Words.n(now.cores, "The processor · {n} core", "The processor · {n} cores") : Words.tr("The processor") }
        // Said only where it fits beside the processor's name, never over it.
        Head { anchors.right: band.right; text: Words.tr("the last two minutes"); dim: Style.textFaint
               visible: bandHead.implicitWidth + Style.stepGroup + implicitWidth <= band.width }
        Band {
            id: band
            anchors { left: parent.left; top: bandHead.bottom; topMargin: Style.stepItem; bottom: parent.bottom }
            width: parent.width - (page.wide ? Sizes.names : 0)
            store: page.store
        }
        // Just opened there is next to nothing to draw: the empty chart says that it fills, and from where.
        Label {
            anchors { horizontalCenter: band.horizontalCenter; verticalCenter: band.verticalCenter; verticalCenterOffset: Math.round(band.height / 4) }   // between two of the scale's lines
            visible: page.store !== null && page.store.loaded && page.store.past.length < 6
            text: Words.tr("The last two minutes fill in from the right")
            font.pixelSize: Style.caption
            dim: Style.textFaint
        }
        // The scale, written on its two upper lines: the band's full height and half of it. The foot is zero.
        Label {
            anchors { left: band.left; top: band.top; leftMargin: Style.stepTight; topMargin: Style.stepHair }
            visible: page.store !== null && page.store.loaded
            text: page.store ? page.scale(page.store.ceiling) : ""
            micro: true
            font.family: Style.monoFamily
            dim: Style.textFaint
        }
        Label {
            anchors { left: band.left; leftMargin: Style.stepTight }
            y: band.y + Math.round(band.height / 2) + Style.stepHair
            visible: page.store !== null && page.store.loaded
            text: page.store ? page.scale(page.store.ceiling / 2) : ""
            micro: true
            font.family: Style.monoFamily
            dim: Style.textFaint
        }
        // Each ribbon named where it ends, the names kept from lying on one another.
        Repeater {
            model: {
                if (!page.wide || !page.store) return [];
                const tall = Style.stepGroup + Style.stepHair, out = [];
                const ends = band.ends.slice().sort((a, b) => a.middle - b.middle);
                let last = -tall;
                for (const e of ends) {
                    const p = page.store.programs.find(q => q.id === e.id);
                    if (!p) continue;
                    const y = Math.max(e.middle, last + tall);
                    out.push({ id: e.id, y: y, name: p.name, cpu: p.cpu });
                    last = y;
                }
                // Pushed past the foot, they are moved back up from the last.
                let under = band.height - tall / 2;
                for (let i = out.length - 1; i >= 0; i--) { out[i].y = Math.min(out[i].y, under); under = out[i].y - tall; }
                return out;
            }
            Item {
                id: tag
                required property var modelData
                x: band.x + band.width
                y: band.y + modelData.y - height / 2
                width: Sizes.names
                height: tagName.implicitHeight
                Rectangle { x: Style.stepHair; anchors.verticalCenter: parent.verticalCenter; width: Sizes.tie; height: Style.hairline; color: page.ink(tag.modelData.id) }
                Label {
                    id: tagName
                    x: Sizes.tie + Style.stepTight + Style.stepHair
                    width: parent.width - x - tagShare.width - Style.stepTight
                    text: tag.modelData.name
                    font.pixelSize: Style.micro
                    elide: Text.ElideRight
                    color: tag.modelData.id === page.store.chosenId ? Theme.accent : Theme.foreground
                }
                Label { id: tagShare; anchors { right: parent.right; baseline: tagName.baseline } text: tag.modelData.cpu >= 0.05 ? page.store.share(tag.modelData.cpu) : ""; font.pixelSize: Style.micro; font.family: Style.monoFamily; dim: Style.textDim }
            }
        }

    }

    // --- The programs ---
    Item {
        id: listBox
        anchors { left: parent.left; top: bandBox.bottom; topMargin: Style.stepRegion }
        width: page.wide ? Math.round((page.width - page.gap) * Sizes.listShare) : page.width
        height: page.wide ? page.height - y - Sizes.pad : page.listStacked
        Item {
            id: listHead
            width: parent.width
            height: Sizes.verb
            readonly property string all: now ? Words.n(now.programs.length + now.rest.programs, "{n} program", "{n} programs") : Words.tr("Programs")
            Head { id: allSize; visible: false; text: listHead.all }
            Head {
                anchors { left: parent.left; right: find.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                text: now && page.store.query.trim() !== "" ? Words.tr("{n} of {total}", { n: page.store.found.length, total: now.programs.length + now.rest.programs }) : listHead.all
                elide: Text.ElideRight
            }
            // Find: Ctrl+F or / from anywhere in the window; Esc clears it, then leaves it.
            FindBox {
                id: find
                objectName: "pulseFind"
                compact: true
                anchors { right: processor.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                // What the count and the two ways to sort leave: with long words the field gives, not the words. It
                // is measured from the whole count, so it keeps its width while someone types in it.
                width: Math.max(Sizes.findMin, Math.min(Sizes.find, processor.x - Math.ceil(allSize.implicitWidth) - Style.stepItem * 2))
                hint: Words.tr("Find a program")
                onTextChanged: if (page.store) page.store.query = text
                Keys.onEscapePressed: { if (text !== "") text = ""; else page.forceActiveFocus(); }
                Keys.onReturnPressed: { page.forceActiveFocus(); if (page.store.found.length) page.store.chosenId = page.store.found[0].id; }
                Keys.onDownPressed: { page.forceActiveFocus(); page.store.step(1); }
                Connections { target: page.store; function onQueryChanged() { if (find.text !== page.store.query) find.text = page.store.query; } }
            }
            Sort { id: processor; anchors { right: memorySort.left; rightMargin: Style.stepHair } }
            Sort { id: memorySort; memory: true; anchors { right: parent.right; rightMargin: -Style.stepItem } }
        }
        Item {
            id: rows
            // The rows' words stand on the page's edge, and their light reaches past it.
            anchors { left: parent.left; leftMargin: -Style.stepItem; right: parent.right; rightMargin: -Style.stepItem; top: listHead.bottom; topMargin: Style.stepTight; bottom: parent.bottom; bottomMargin: Style.stepBlock }
            clip: true
            Item { id: chosenPlace; width: parent.width; height: Sizes.row
                   y: Math.max(0, page.listed.findIndex(p => p.id === page.store.chosenId)) * Sizes.row }
            Note {
                anchors { left: parent.left; right: parent.right; top: parent.top; topMargin: Style.stepItem; leftMargin: Style.stepItem }
                visible: !!page.store && page.store.query.trim() !== "" && page.store.found.length === 0
                text: Words.tr("No program named “{name}” among the {n} busiest", { name: page.store ? page.store.query.trim() : "", n: now ? now.programs.length : 0 })
            }
            Column {
                width: parent.width
                Repeater {
                    model: page.listed
                    Pressable {   // keys: Up and Down
                        id: line
                        required property var modelData
                        width: rows.width
                        height: Sizes.row
                        radius: Style.rowRadius
                        selected: modelData.id === page.store.chosenId
                        accessibleName: modelData.name
                        onClicked: page.store.chosenId = selected ? -1 : modelData.id
                        // The key to its ribbon: a dot in the ribbon's ink, only for the programs the band names.
                        Rectangle { id: swatch; x: Style.stepItem; anchors.verticalCenter: parent.verticalCenter; width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2
                                    color: page.ink(line.modelData.id) }
                        Label {
                            id: lineName
                            anchors { left: swatch.right; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            width: Math.max(0, Math.min(implicitWidth, shareTrack.x - x - (lineKind.visible ? lineKind.width : 0) - Style.stepItem - Style.stepGroup))
                            text: line.modelData.name
                            font.pixelSize: Style.body
                            font.weight: line.modelData.cpu >= Sizes.quietBelow ? Font.Medium : Font.Normal
                            dim: line.modelData.kind === "mine" ? 1 : Style.textDim
                            elide: Text.ElideRight
                        }
                        Label {
                            id: lineKind
                            anchors { left: lineName.right; leftMargin: Style.stepItem; baseline: lineName.baseline }
                            visible: rows.width >= Sizes.figure * 8
                            text: [page.kindWords(line.modelData.kind), line.modelData.processes > 1 ? Words.n(line.modelData.processes, "{n} process", "{n} processes") : ""].filter(s => s !== "").join(" · ")
                            font.pixelSize: Style.caption
                            dim: Style.textFaint
                        }
                        Roll { id: lineCpu; anchors.verticalCenter: parent.verticalCenter; x: lineMem.x - Style.stepItem - width; text: line.modelData.cpu >= 0.05 ? page.store.share(line.modelData.cpu) : ""; pixelSize: Style.body; family: Style.monoFamily
                               color: Theme.withAlpha(Theme.foreground, line.modelData.cpu >= Sizes.quietBelow ? 1 : Style.textFaint) }
                        Label { id: lineMem; anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter } width: Sizes.figure; horizontalAlignment: Text.AlignRight
                                text: page.store.size(line.modelData.memory); font.pixelSize: Style.caption; font.family: Style.monoFamily; dim: Style.textDim }
                        // Its share now, on the band's scale: a short track, the band's full height laid flat, the
                        // same length in every row and just before the figure it draws.
                        Rectangle {
                            id: shareTrack
                            anchors { right: lineMem.left; rightMargin: Style.stepItem + Sizes.figure + Style.stepGroup; verticalCenter: parent.verticalCenter }
                            width: rows.width >= Sizes.figure * 7 ? Sizes.share : 0
                            visible: width > 0
                            height: Sizes.bar - Style.stepHair
                            radius: height / 2
                            color: Theme.tint(Style.fillHover)
                            Rectangle {
                                visible: line.modelData.cpu >= 0.05
                                width: Math.max(parent.height, Math.round(parent.width * Math.min(1, line.modelData.cpu / page.shareTop)))
                                height: parent.height
                                radius: parent.radius
                                color: line.selected ? Theme.accent : Theme.tint(0.3)
                                Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
                            }
                        }
                    }
                }
            }
        }
        Note {
            id: quiet
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            wrapMode: Text.NoWrap
            elide: Text.ElideRight
            visible: page.unlisted.count > 0
            text: Words.n(page.unlisted.count, "{n} more program", "{n} more programs") + Words.tr(", holding {size}", { size: page.store ? page.store.size(page.unlisted.memory) : "" })
        }
    }

    // --- Beside them: the chosen program, memory, waiting, passing through ---
    Flickable {
        id: sideBox
        contentWidth: width
        contentHeight: details.height + Sizes.pad   // it runs to the window's edge, and rests a margin above it
        boundsBehavior: Flickable.StopAtBounds
        Follow { view: sideBox }
        Fades { view: sideBox }
        onContentHeightChanged: returnToBounds()
        x: page.wide ? listBox.width + page.gap : 0
        y: page.wide ? listBox.y : listBox.y + listBox.height + Style.stepRegion
        width: page.wide ? page.width - x : page.width   // to the column's right edge, as the band above it
        height: page.wide ? page.height - y : contentHeight
        interactive: page.wide
        onInteractiveChanged: contentY = 0
        clip: true
        visible: now !== null
        Connections {
            target: page.store
            function onChosenIdChanged() { sideBox.contentY = 0; }
        }
        Column {
            id: details
            width: parent.width
            spacing: Style.stepRegion

            // The chosen program. With none chosen, a line saying how to choose one: the one doing the most is
            // already said at the top of the window.
            Note {
                visible: page.store !== null && page.store.chosen === null
                width: parent.width
                text: Words.tr("Choose a program to follow it here")
            }
            Column {
                id: chosenBox
                readonly property var who: page.store !== null ? page.store.chosen : null
                visible: who !== null
                width: parent.width
                spacing: Style.stepTight
                Head { text: Words.tr("Chosen") }
                Label { text: chosenBox.who ? chosenBox.who.name : ""; font.pixelSize: Style.subtitle; font.weight: Font.DemiBold; width: parent.width; elide: Text.ElideRight }
                // Whose it is, when it is not yours, said under its name: why it has no buttons.
                Note {
                    visible: chosenBox.who !== null && chosenBox.who.kind !== "mine"
                    width: parent.width
                    text: !chosenBox.who ? "" : chosenBox.who.kind === "desktop" ? Words.tr("Part of the desktop: ending it would end your session")
                        : chosenBox.who.kind === "kernel" ? Words.tr("The kernel: the computer itself") : Words.tr("Belongs to the system, not to you")
                }
                Label {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    text: !chosenBox.who ? "" : [Words.n(chosenBox.who.processes, "{n} process", "{n} processes"), page.store.since(chosenBox.who.started),
                                                Words.tr("{n} of the processor", { n: page.store.share(chosenBox.who.cpu) }), Words.tr("{size} in memory", { size: page.store.size(chosenBox.who.memory) })].join(" · ")
                }
                Trail { width: parent.width; height: Sizes.trail; store: page.store; programId: chosenBox.who ? chosenBox.who.id : -1; lit: true }
                Flow {
                    width: parent.width
                    enabled: page.store !== null && !page.store.failed
                    visible: chosenBox.who !== null && chosenBox.who.kind === "mine"
                    spacing: Style.stepItem
                    topPadding: Style.stepTight
                    Verb { words: Words.tr("Ask it to quit"); onDone: page.store.quit(chosenBox.who.id, false) }
                    Verb { words: Words.tr("Hold to end it now"); held: true; onDone: page.store.quit(chosenBox.who.id, true) }
                }
                // What the last quit said about this program: amber when it has not quit (the next step is yours),
                // red when the command refused.
                Label {
                    visible: chosenBox.who !== null && page.store.said !== "" && page.store.saidFor === chosenBox.who.id
                    width: parent.width
                    topPadding: Style.stepTight
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.caption
                    text: page.store.said
                    color: page.store.saidHow === "late" ? Theme.waitingText : page.store.saidHow === "failed" ? Theme.dangerText
                         : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
            }

            // Memory, and who holds it.
            Column {
                id: memBox
                width: parent.width
                spacing: Style.stepItem
                readonly property var holders: now ? now.programs.slice().sort((a, b) => b.memory - a.memory).slice(0, Sizes.ribbons) : []
                Item {
                    width: parent.width
                    height: memHead.height
                    Head { id: memHead; text: Words.tr("Memory") }
                    Head { anchors.right: parent.right; dim: Style.textFaint; text: now ? Words.tr("{used} of {total}", { used: page.store.size(now.memory.used), total: page.store.size(now.memory.total) }) : "" }
                }
                Rectangle {
                    id: memBar
                    width: parent.width
                    height: Sizes.bar * 2
                    radius: Style.stepHair
                    color: "transparent"
                    border.width: Style.hairline
                    border.color: Theme.tint(Style.lineHair * 2)
                    // What is in use, then within it the largest holders, strongest first.
                    Rectangle { width: now ? Math.round(parent.width * now.memory.used / Math.max(1, now.memory.total)) : 0; height: parent.height; radius: parent.radius; color: Theme.withAlpha(Theme.foreground, Sizes.restInk)
                                Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } } }
                    Row {
                        height: parent.height
                        Repeater {
                            model: memBox.holders
                            Rectangle {
                                required property var modelData
                                required property int index
                                width: Math.round(memBar.width * Math.min(1, modelData.memory / Math.max(1, now.memory.total)))
                                height: memBar.height
                                color: modelData.id === page.store.chosenId ? Theme.accent : Theme.withAlpha(Theme.foreground, Sizes.inks[index] ?? Sizes.restInk)
                            }
                        }
                    }
                }
                Note {
                    width: parent.width
                    text: memBox.holders.map(p => p.name + " " + page.store.size(p.memory).replace(/ /g, "\u00a0")).join(" · ")
                          + (now && now.memory.swapUsed > 0 ? "\n" + Words.tr("{size} more is set aside to make room", { size: page.store.size(now.memory.swapUsed) }) : "")
                }
            }

            // Apps you are not using give their memory back when it runs short (takumi pulse lean).
            Item {
                width: parent.width
                visible: page.store !== null && page.store.lean !== null
                height: Math.max(leanSwitch.height, leanWords.height)
                Column {
                    id: leanWords
                    anchors { left: parent.left; right: leanSwitch.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    spacing: Style.stepHair
                    Label { width: parent.width; text: leanSwitch.name; font.pixelSize: Style.caption; wrapMode: Text.WordWrap }
                    Note {
                        width: parent.width
                        readonly property var names: page.store ? page.store.resting.map(a => a.name).filter((n, i, all) => all.indexOf(n) === i) : []
                        text: !page.store ? "" : page.store.leanFailed !== "" ? page.store.leanFailed
                            : names.length > 0 ? Words.tr("Resting: {apps} · {size} less", { apps: names.join(", "), size: page.store.size(page.store.restingLess) })
                            : leanSwitch.checked ? Words.tr("Only when memory runs short, and only apps you left a while ago") : Words.tr("Every open app keeps its memory")
                    }
                }
                Switch {
                    id: leanSwitch
                    // Clear of the page's edge, which clips: its focus ring stands outside it.
                    anchors { right: parent.right; rightMargin: Style.stepTight; verticalCenter: parent.verticalCenter }
                    name: Words.tr("Rest apps you are not using")
                    checked: page.store !== null && page.store.lean !== null && page.store.lean.on === true
                    onToggled: on => page.store.setLean(on)
                }
            }

            // What stood waiting.
            Column {
                id: waitBox
                readonly property bool any: now !== null && (now.waiting.cpu >= 1 || now.waiting.memory >= 1 || now.waiting.disk >= 1)
                width: parent.width
                spacing: 0
                Item {
                    width: parent.width
                    height: waitHead.height + Style.stepTight
                    Head { id: waitHead; text: Words.tr("Waiting") }
                    // What the figures are, only when there are figures.
                    Head { visible: waitBox.any; anchors.right: parent.right; dim: Style.textFaint; text: Words.tr("Share of the last ten seconds") }
                }
                Note { visible: now !== null && now.waiting.cpu < 1 && now.waiting.memory < 1 && now.waiting.disk < 1; width: parent.width; text: Words.tr("Nothing stood waiting") }
                Wait { visible: share >= 1; width: parent.width; over: Words.tr("the processor"); share: now ? now.waiting.cpu : 0; loud: Sizes.waits * 8 }
                Wait { visible: share >= 1; width: parent.width; over: Words.tr("memory"); share: now ? now.waiting.memory : 0 }
                Wait { visible: share >= 1; width: parent.width; over: Words.tr("the disk"); share: now ? now.waiting.disk : 0; loud: Sizes.waits * 4 }
            }

            // What started and quit since the window opened, of your programs.
            Column {
                width: parent.width
                spacing: Style.stepItem
                readonly property var c: page.store ? page.store.changed : ({ started: [], quit: [] })
                Head { text: Words.tr("Since you opened Pulse") }
                Note {
                    width: parent.width
                    function few(list) {
                        return list.length <= Sizes.namesSaid ? list.join(", ")
                             : Words.n(list.length - Sizes.namesSaid, "{names} and {n} more", "{names} and {n} more", { names: list.slice(0, Sizes.namesSaid).join(", ") });
                    }
                    text: parent.c.started.length === 0 && parent.c.quit.length === 0 ? Words.tr("No program of yours started or quit")
                        : [parent.c.started.length ? Words.tr("Started: {names}", { names: few(parent.c.started) }) : "",
                           parent.c.quit.length ? Words.tr("Quit: {names}", { names: few(parent.c.quit) }) : ""].filter(t => t !== "").join("\n")
                }
            }

            // What is passing through, a second.
            Column {
                width: parent.width
                spacing: Style.stepItem
                Head { text: Words.tr("Passing through, a second") }
                Note {
                    visible: now !== null && Math.max(now.disk.read, now.disk.write, now.net.in, now.net.out) < Sizes.flows
                    width: parent.width
                    text: Words.tr("Nothing is passing through the disk or the network")
                }
                Row {
                    spacing: Style.stepRegion
                    Reading { visible: now !== null && now.disk.read >= Sizes.flows; over: Words.tr("Disk read"); words: now ? page.store.size(now.disk.read) : "" }
                    Reading { visible: now !== null && now.disk.write >= Sizes.flows; over: Words.tr("Disk written"); words: now ? page.store.size(now.disk.write) : "" }
                    Reading { visible: now !== null && now.net.in >= Sizes.flows; over: Words.tr("Network in"); words: now ? page.store.size(now.net.in) : "" }
                    Reading { visible: now !== null && now.net.out >= Sizes.flows; over: Words.tr("Network out"); words: now ? page.store.size(now.net.out) : "" }
                }
            }
        }
    }

    // The reader ended. Nothing read yet: what, why, Try again, in place of the page. Read before: the last
    // reading stays, the sentence (in red) says from when, and Try again is in the window's bar (pulse.qml).
    // On the window's own ground: the page's empty frame (its headings, its zeros) does not show through.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Style.stepRegion
        z: 3
        visible: !!page.store && page.store.failed && !page.store.loaded
        color: Theme.background
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    }
    ReadFailed {
        anchors.centerIn: parent
        z: 4
        visible: !!page.store && page.store.failed && !page.store.loaded
        title: Words.tr("This computer cannot be read")
        why: page.store && page.store.failedWhy ? page.store.failedWhy : Words.tr("Pulse reads /proc with jq, and one of them is not here")
        onRetry: page.store.readAgain()
    }
}
