// Drop's one page. Its sentence (said()) is in the window's bar, beside the name (drop.qml). On the left the code a
// phone's camera reads, the address it stands for, and how long the page stays open, as a line that runs down. On
// the right what is offered, each file with whoever is taking it and how far it has gone; then what has arrived,
// and where it was put. Files let go anywhere on the page, or picked with "Choose files…", are offered; with none,
// the list says what Drop does. A narrow window puts the code on top. Every mark is something the page said
// (DropModel.qml); what has not happened is not drawn. See docs/drop.md.
import QtQuick
import "../Look"
import "../Parts"

Flickable {   // ends: at the window's edge, past its margin (drop.qml)
    id: page
    focus: true
    clip: false      // the window's edge ends it, not the margin: a line cut in the middle of the page would look like its end
    boundsBehavior: Flickable.StopAtBounds
    Follow { view: page }
    flickableDirection: Flickable.VerticalFlick
    contentWidth: width
    contentHeight: Math.max(height, codeBox.y + codeBox.height, lists.y + lists.height)
    Keys.onPressed: event => {
        let y = contentY;
        switch (event.key) {
        case Qt.Key_Up: y -= Sizes.row; break;
        case Qt.Key_Down: y += Sizes.row; break;
        case Qt.Key_PageUp: y -= height; break;
        case Qt.Key_PageDown: y += height; break;
        case Qt.Key_Home: y = 0; break;
        case Qt.Key_End: y = contentHeight; break;
        default: return;
        }
        cancelFlick();
        contentY = Math.max(0, Math.min(contentHeight - height, y));
        event.accepted = true;
    }
    property var store: null
    readonly property bool wide: width >= Sizes.stackBelow
    readonly property bool live: store !== null && store.opened && !store.closed
    // The code is as large as the page lets it be: it is what the window is for.
    readonly property int side: Math.max(Sizes.codeMin, Math.min(Sizes.codeMax, wide ? Math.min(Math.round(width * Sizes.codeShare), height - under.implicitHeight - Sizes.ringGap * 2 - Style.stepGroup)
                                                                                     : Math.min(width - 2 * Sizes.ringGap, Math.round(height * 0.42))))

    function time(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
    function said() {
        if (!store) return "";
        if (!store.opened) return store.trouble !== "" ? store.trouble
                                : store.closed ? Words.tr("The page could not be opened.")
                                : Words.tr("Opening a page on this network");
        if (store.closed) return Words.tr("Closed: nothing can be taken or sent now");
        if (store.shut) return !wide ? Words.tr("The firewall keeps phones out") : Words.tr("A phone cannot reach this page: the firewall keeps Drop out");
        const n = store.offered.length, parts = [];
        parts.push(n === 0 ? Words.tr("Open to take files from a phone on this network")
                           : Words.n(n, "{n} file is offered to this network", "{n} files are offered to this network"));
        if (store.taken > 0) parts.push(Words.n(store.taken, "{n} taken", "{n} taken"));
        if (store.arrived > 0) parts.push(Words.n(store.arrived, "{n} arrived", "{n} arrived"));
        return parts.join(" · ");
    }

    component Head: Label { micro: true; dim: Style.textMicro }
    component Note: Label { font.pixelSize: Style.caption; dim: Style.textFaint; wrapMode: Text.WordWrap }
    component Verb: Pressable {
        id: verb
        property string words: ""
        width: verbWords.implicitWidth + Style.stepGroup * 2
        height: Sizes.verb
        radius: Math.min(height / 2, Style.buttonRadius)
        raised: true
        keyboard: true
        accessibleName: words
        Label { id: verbWords; anchors.centerIn: parent; text: verb.words; font.pixelSize: Style.caption }
    }
    // How far something has gone: a hairline with the part that is done on it.
    component Far: Rectangle {
        id: far
        property real share: 0
        property bool whole: false
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(parent.width * Math.max(0, Math.min(1, far.share)))
            height: Sizes.bar
            radius: height / 2
            color: far.whole ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.accent
        }
    }

    DropArea {
        id: letGo
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: d => {
            const files = (d.urls ?? []).map(u => String(u)).filter(u => u.startsWith("file://"))
                .map(u => decodeURIComponent(u.replace(/^file:\/\/(localhost)?/, "")));
            if (files.length) { page.store.add(files); d.accept(); }
        }
    }

    // --- The code, its address, and the time left ---
    Item {
        id: codeBox
        // In a window larger than the code and the lists need, they sit together in the middle of it.
        readonly property int spare: page.wide ? Math.max(0, page.width - page.side - Style.stepRegionWide - Sizes.listMax) : 0
        readonly property int slack: page.wide ? Math.max(0, page.height - height) : 0
        x: page.wide ? Math.round(spare / 2) + Sizes.ringGap : Math.round((page.width - width) / 2)
        y: Sizes.ringGap + Math.round(slack / 3)
        width: page.side
        // Opening, it takes no room: what Drop does, under Offered, is the first thing read.
        height: page.live ? page.side + Sizes.ringGap + Style.stepGroup + under.implicitHeight : shut.visible ? shut.implicitHeight : 0
        Code {
            id: face
            width: page.side
            height: page.side
            rows: page.store ? page.store.code : []
            visible: page.live
            share: page.live ? page.store.remaining / (Sizes.minutes * 60) : 0
            late: page.live && page.store.remaining < 60
            shut: page.live && page.store.shut
        }
        // Not open: no square is drawn, only what happened and the way back.
        Column {
            id: shut
            visible: page.store !== null && page.store.closed
            width: parent.width
            spacing: Style.stepGroup
            Note { width: parent.width; dim: Style.textDim
                   text: page.store && !page.store.opened ? Words.tr("The page could not be opened.") : Words.tr("The page is closed. Nothing on this computer is reachable through it now.") }
            Verb { words: Words.tr("Open again"); onClicked: page.store.start() }
        }
        // No code to draw: the address is typed instead, and the square says why.
        Note {
            anchors { fill: face; margins: Style.stepGroup }
            visible: page.live && page.store.code.length === 0
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            color: face.ink
            dim: 1
            text: Words.tr("No code can be drawn without qrencode. Type the address below into the phone.")
        }
        // The firewall keeps phones out: said on the dimmed code, with the one verb that asks again. The password
        // is asked on the Core's card (takumi drop let-in); the page stays open meanwhile.
        // On a cleared ground of the page's own colour, so the words never sit on the faded modules.
        Rectangle {
            visible: face.shut
            anchors { centerIn: shutOver; alignWhenCentered: true }
            width: Math.min(face.width, Math.max(shutOver.width, letIn.width) + Style.stepGroup * 2)
            height: shutOver.height + Style.stepGroup * 2
            radius: Style.tileRadius
            color: Theme.background
        }
        Column {
            id: shutOver
            visible: face.shut
            anchors { centerIn: face }
            width: Math.min(Math.max(Math.ceil(shutMeasure.advanceWidth), letIn.width), face.width - Style.stepRegionWide * 2)
            TextMetrics { id: shutMeasure; font: shutWords.font; text: shutWords.text }
            spacing: Style.stepGroup
            Centred {
                id: shutWords
                width: parent.width
                font.pixelSize: Style.body
                font.weight: Font.Medium
                color: Theme.waitingText
                text: page.store && page.store.refused ? Words.tr("Still shut: no password was given, or the firewall would not take it")
                                                       : Words.tr("The firewall keeps phones out")
            }
            Verb {
                id: letIn
                anchors.horizontalCenter: parent.horizontalCenter
                enabled: page.store !== null && !page.store.lettingIn
                words: page.store && page.store.lettingIn ? Words.tr("Asking on the Core…") : Words.tr("Let phones in")
                onClicked: page.store.letIn()
            }
        }
        Column {
            id: under
            width: page.wide ? parent.width : Math.min(page.width, Sizes.listMax)
            anchors { horizontalCenter: parent.horizontalCenter; top: face.bottom; topMargin: Sizes.ringGap + Style.stepGroup }
            spacing: Style.stepTight
            visible: page.live
            // Two readings: the time the page has left, and where it is. Beside each other while the address's number fits
            // whole there, under each other when it does not: it is typed by hand, and must not break in the middle of a number.
            Item {
                id: readings
                width: parent.width
                readonly property bool stacked: hostMeasure.advanceWidth > width - leftWords.width - Style.stepRegion
                height: stacked ? addressWords.y + addressWords.implicitHeight : Math.max(leftWords.height, addressWords.implicitHeight)
                TextMetrics { id: hostMeasure; font: address.font; text: page.store ? page.store.url.replace(/^http:\/\//, "").replace(/\/.*/, "/") : "" }
                Column {
                    id: leftWords
                    spacing: Style.stepHair
                    Head { text: Words.tr("Closes in") }
                    // It changes every second, so it changes at once: rolling digits would move without a rest.
                    Label { text: page.live ? page.time(page.store.remaining) : ""; font { pixelSize: Style.title; weight: Font.DemiBold; family: Style.monoFamily }
                            color: page.live && page.store.remaining < 60 ? Theme.waitingText : Theme.foreground }
                }
                Column {
                    id: addressWords
                    x: readings.stacked ? 0 : leftWords.width + Style.stepRegion
                    y: readings.stacked ? leftWords.height + Style.stepSnug : 0
                    width: parent.width - x
                    spacing: Style.stepHair
                    Head { text: Words.tr("Address") }
                    // It may break after a slash (a space of no width says so).
                    Label { id: address; width: parent.width; text: page.store ? page.store.url.replace(/^http:\/\//, "").replace(/\//g, "/\u200b") : ""; font.pixelSize: Style.caption; font.family: Style.monoFamily; dim: Style.textDim; wrapMode: Text.Wrap; elide: Text.ElideNone }
                }
            }
            // What the page is doing now, with a dot that is lit while a phone has it open. Shut, the plate says it.
            Row {
                visible: !face.shut
                width: parent.width
                readonly property var seen: page.store ? page.store.visitors : []
                spacing: Style.stepItem
                topPadding: Style.stepTight
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2
                            color: parent.seen.length ? Theme.accent : "transparent"; border.width: parent.seen.length ? 0 : Style.hairline; border.color: Theme.withAlpha(Theme.foreground, Style.textFaint) }
                Label {
                    font.pixelSize: Style.caption
                    width: Math.max(0, parent.width - Sizes.dot - parent.spacing)
                    dim: parent.seen.length ? 1 : Style.textDim
                    text: parent.seen.length === 0 ? Words.tr("Waiting for a phone to scan it")
                        : parent.seen.length === 1 ? Words.tr("{who} has it open", { who: page.store.from(parent.seen[0]) })
                        : Words.n(parent.seen.length, "{n} device has it open", "{n} devices have it open")
                }
            }
            Note {
                width: parent.width
                visible: page.live
                text: Words.tr("A phone’s camera opens it in the browser: nothing to install, nobody to sign in to. The phone must be on this network, and anyone on it who sees the code can take what is offered.")
            }
        }
    }

    // --- What is offered, and what has arrived ---
    Item {
        id: lists
        x: page.wide ? codeBox.x + codeBox.width + Sizes.ringGap + Style.stepRegionWide : 0
        y: page.wide ? codeBox.y : codeBox.height > 0 ? codeBox.y + codeBox.height + Style.stepRegion : 0
        width: Math.min(Sizes.listMax, page.width - x)
        height: transfers.implicitHeight
        Column {
            id: transfers
            width: parent.width
            spacing: Style.stepRegion

            Column {
                width: parent.width
                Head { text: Words.tr("Offered"); bottomPadding: Style.stepTight }
                // Nothing offered: what Drop does, said where the eye lands, with the way to start.
                Label {
                    visible: page.store !== null && page.store.offered.length === 0
                    width: parent.width
                    bottomPadding: Style.stepItem
                    text: Words.tr("Nothing offered yet. Choose files, or let them go on this window, and a phone that scans the code can take them. What a phone sends back goes to {folder}.",
                                   { folder: page.store && page.store.into !== "" ? page.store.into.replace(/^.*\//, "") : Words.tr("Downloads") })
                    font.pixelSize: Style.body
                    dim: Style.textDim
                    wrapMode: Text.WordWrap
                }
                Repeater {
                    model: page.store ? page.store.offered : []
                    Column {
                        id: file
                        required property var modelData
                        readonly property var takers: page.store.going.filter(g => g.n === modelData.n)
                        width: parent.width
                        Item {
                            width: parent.width
                            height: Sizes.row
                            Label { anchors { left: parent.left; right: fileSize.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter } text: file.modelData.name; font.pixelSize: Style.body; font.weight: Font.Medium; elide: Text.ElideMiddle }
                            Label { id: fileSize; anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: page.store.size(file.modelData.size); font.pixelSize: Style.caption; font.family: Style.monoFamily; dim: Style.textDim }
                            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: Style.hairline; color: Theme.tint(Style.lineHair); visible: file.takers.length === 0 }
                        }
                        // Whoever is taking it, each tied to the file, with how far it has gone.
                        Repeater {
                            model: file.takers
                            Item {
                                id: taker
                                required property var modelData
                                width: file.width
                                height: Sizes.taker
                                Rectangle { x: Style.stepTight; width: Style.hairline; height: parent.height / 2; color: Theme.tint(Style.lineHair * 2) }
                                Rectangle { x: Style.stepTight; y: parent.height / 2; width: Sizes.tie; height: Style.hairline; color: Theme.tint(Style.lineHair * 2) }
                                Label {
                                    id: takerWho
                                    width: Math.min(implicitWidth, Math.max(0, parent.width - x - (takerShare.visible ? takerShare.width + Style.stepRegionWide : 0)))
                                    x: Style.stepTight + Sizes.tie + Style.stepTight
                                    anchors.verticalCenter: parent.verticalCenter
                                    font.pixelSize: Style.caption
                                    dim: taker.modelData.gone ? Style.textFaint : Style.textDim
                                    text: taker.modelData.done ? Words.tr("taken by {who}", { who: page.store.from(taker.modelData) })
                                        : taker.modelData.gone ? Words.tr("{who} left before it was whole", { who: page.store.from(taker.modelData) })
                                        : Words.tr("going to {who}", { who: page.store.from(taker.modelData) })
                                }
                                Far {
                                    anchors { left: takerWho.right; leftMargin: Style.stepItem; right: takerShare.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                                    visible: !taker.modelData.done && !taker.modelData.gone
                                    share: taker.modelData.size > 0 ? taker.modelData.sent / taker.modelData.size : 0
                                }
                                Roll { id: takerShare; anchors { right: parent.right; verticalCenter: parent.verticalCenter } visible: !taker.modelData.done && !taker.modelData.gone
                                       text: Words.percent(Math.floor(100 * taker.modelData.sent / Math.max(1, taker.modelData.size))); pixelSize: Style.caption; family: Style.monoFamily; color: Theme.accent }
                            }
                        }
                    }
                }
                Item { width: 1; height: Style.stepItem; visible: page.store !== null && page.store.offered.length > 0 }
                Verb {
                    visible: page.store !== null && !page.store.closed
                    words: Words.tr("Choose files…")
                    onClicked: page.store.choose()
                }
            }

            Column {
                width: parent.width
                visible: page.store !== null && page.store.arrivals.length > 0
                Head { text: Words.tr("Arrived"); bottomPadding: Style.stepTight }
                Repeater {
                    model: page.store ? page.store.arrivals : []
                    Pressable {
                        id: came
                        required property var modelData
                        width: parent.width
                        height: Sizes.row + Style.stepTight
                        radius: Style.rowRadius
                        accessibleName: modelData.name
                        keyboard: modelData.done
                        onClicked: if (modelData.done) page.store.reveal(modelData.path)
                        Label { id: cameName; anchors { left: parent.left; leftMargin: Style.stepItem; right: cameSize.left; rightMargin: Style.stepGroup; top: parent.top; topMargin: Style.stepTight } text: came.modelData.name; font.pixelSize: Style.body; font.weight: Font.Medium; elide: Text.ElideMiddle }
                        Label { id: cameSize; anchors { right: parent.right; rightMargin: Style.stepItem; baseline: cameName.baseline } text: page.store.size(came.modelData.size); font.pixelSize: Style.caption; font.family: Style.monoFamily; dim: Style.textDim }
                        Label {
                            id: cameFrom
                            width: Math.min(implicitWidth, Math.max(0, parent.width - Style.stepItem * 2 - (came.modelData.done ? 0 : Style.stepRegionWide)))
                            anchors { left: cameName.left; top: cameName.bottom }
                            font.pixelSize: Style.caption
                            dim: Style.textFaint
                            text: came.modelData.done ? Words.tr("from {who} · in {folder}", { who: page.store.from(came.modelData), folder: page.store.into.replace(/^.*\//, "") })
                                                      : Words.tr("arriving from {who}", { who: page.store.from(came.modelData) })
                        }
                        Far {
                            anchors { left: cameFrom.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepItem; verticalCenter: cameFrom.verticalCenter }
                            visible: !came.modelData.done
                            share: came.modelData.size > 0 ? came.modelData.got / came.modelData.size : 0
                        }
                    }
                }
            }
        }
    }

    // Files held over the window: the page says what letting go will do.
    Rectangle {
        anchors.fill: parent
        parent: page
        visible: letGo.containsDrag
        radius: Style.tileRadius
        color: Theme.accentTint(Style.fillHover)
        border.width: Style.hairline
        border.color: Theme.accent
        Label { anchors.centerIn: parent; text: Words.tr("Let go to offer them"); font.pixelSize: Style.subtitle; color: Theme.accent }
    }
}
