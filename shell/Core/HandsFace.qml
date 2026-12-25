// Hands in the Core (docs/hands.md, "What it shows you"): your own words, with a line under the ones being worked on.
// It is where the line on the screen comes from (Hands/Line.qml), so what is done at a thing and what you asked for are
// one drawing. The words under way always begin beside the mark; the rest of what you said follows in quiet ink. The line
// says how it stands: in the accent they are being done; in amber they wait for you; grey, you have the computer, or it is
// done; a light running along a quiet line, Hands is looking or thinking. Where the thing on the screen cannot say what
// happens to it (it has no place, or its name is cut short), Takumi says it here after your words; an act with no place
// at all has its time running under that.
//
// At the right is what you can do about it, then the time, and Stop, always on the same spot; when all is done, Close is
// there. Above the row (under it, with the Core at the top) stands what does not fit on it: a question that is not marked
// at the thing itself, the answers to choose from, and what was done, each act with its way back. Pressed, your words
// become a field. A question takes no keys until you give it them (Core.qml askingKey): then Tab or the arrows go between
// the answers, Enter gives the one with the ring, Esc is no, a figure is that answer, and any letter begins one in words.
// What it says comes from Hands/HandsState.qml; Core.qml gives it its place and the keys.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Hands"
import "../Hands/Line.js" as Geometry
import "../Look"
import "../Look/Undo.js" as Undo
import "../Parts"

FocusScope {
    id: face
    required property var core
    property string output: ""
    property bool mine: true                // Hands works on this screen
    property bool opened: false             // you opened it, to talk or type to Hands
    property bool keyed: false              // a question of its has the keyboard
    property real most: Style.space(720)    // the widest it may be here
    property color ground: Theme.surface    // what the Core is made of now
    property bool atTop: Style.coreTop
    property bool hides: false              // it lies over the very thing it asks about
    property bool crowds: false             // it would, with the question written out above its row
    property bool talks: true               // you are at this screen: here it hears you
    property var watched: []                // what an app records meanwhile, as icons: the privacy mark of the Core at rest

    // It is here while Hands works, asks, teaches or waits for you to give the computer back, and a while after it is done;
    // then the Core is the Core again, with a mark that says Hands is on (Rest.qml).
    readonly property bool wanted: opened || mine && HandsState.shown && (HandsState.busy || staying || hearing || said !== "")
    readonly property bool done: HandsState.shown && !HandsState.busy
    property bool staying: false
    onDoneChanged: {
        if (done && HandsState.asked !== "") { staying = true; stay.restart(); }
        else if (!done) { stay.stop(); staying = false; }
    }
    // Long enough to read what was done, and for as long as the pointer is on it. What waits for you stays until you
    // answer it or press Close: a question of its own, or why it could not go on.
    readonly property bool stands: done && HandsState.asked !== "" && (HandsState.wrong || /[?？]["”»)]?\s*$/.test(HandsState.words))
    HoverHandler { id: over }
    Timer { id: stay; interval: Math.max(10000, HandsState.words.length * 70); onTriggered: if (over.hovered || face.typing || face.stands) restart(); else face.staying = false }

    readonly property var ask: HandsState.asking ? HandsState.ask : null
    readonly property string kind: ask ? String(ask.kind ?? "") : ""
    readonly property bool held: kind === "irreversible"        // it is marked at the thing itself; the row only says whose turn it is
    readonly property bool waits: ask !== null || HandsState.teaching
    readonly property var next: HandsState.items.length ? HandsState.next(output) : null
    readonly property var options: kind === "choice" && Array.isArray(ask.options) ? ask.options : []
    // What is held is marked and said at the thing itself; where there was no room for that, it is asked above the row.
    // Asked there it must not lie over the very button: then the lines at the things say it, if they show who and what.
    readonly property bool marked: held && !hides && (!!next?.tail || crowds && !!next?.hold && (next.under?.length > 0 || !(ask.facts?.length > 0)))
    // What it did that you may want back, or that is final, newest last, once it is done.
    readonly property var deeds: done ? HandsState.did.filter(d => d.undo === true || d.final === true).slice(-4) : []
    readonly property int all: done ? Number(HandsState.tally.n ?? 0) : 0
    // One act at most and a short answer: it stays on the row, with its way back beside it.
    readonly property bool brief: done && staying && !typing && all <= 1 && HandsState.words !== "" && !HandsState.words.includes("\n") && wide(HandsState.words) <= Style.space(330)

    // --- Talking to it. While you speak, what it hears stands where your words stand; what you told it stands there at
    // once, before Hands has read it.
    readonly property var companion: core.companion ?? null
    readonly property bool hearing: mine && talks && HandsState.shown && !!companion && companion.active === true
    readonly property string heard: !hearing ? "" : companion.words === "" ? companion.detail
        : companion.mode === "speaking" ? [companion.words, companion.detail].filter(s => s !== "").join(" · ") : companion.words
    property string said: ""
    Connections {
        target: HandsState
        function onTold(words) { face.said = words; settle.restart(); }
        function onAskedChanged() { face.said = ""; }
    }
    Timer { id: settle; interval: 1500; onTriggered: face.said = "" }
    property bool writing: false            // you began to type an answer
    readonly property bool typing: opened || writing
    onAskChanged: { const k = String(ask?.kind ?? ""); pick = k === "choice" ? -1 : k === "irreversible" ? 1 : 0; since = Date.now(); if (!ask) writing = false; }
    onOpenedChanged: if (opened) take(); else input.clear()
    function take() { Qt.callLater(() => { if (face.typing) input.forceActiveFocus(); else keys.forceActiveFocus(); }); }
    function send() {
        const words = input.text.trim();
        if (words !== "") HandsState.tell(words, "typed");
        else if (kind === "secret") HandsState.answer(true);
        else if (HandsState.paused || HandsState.teaching) HandsState.control("go");
        else return;
        leave();
    }
    function leave() { input.clear(); writing = false; if (opened) core.close(); else take(); }

    // A question's keys, once you gave it them. You may still be typing: an answer by key counts only after a moment
    // without one (Style.answerGuard).
    property double since: 0
    property int pick: -1                   // the answer the ring is on: of the options, or 0 yes, 1 no
    readonly property bool refuses: ask !== null && !["secret", "engine"].includes(kind) && String(ask.no ?? "") !== ""
    function give() { if (kind !== "secret") { core.view = ""; core.openOn = output; } }
    onKeyedChanged: since = Date.now()
    Item {
        id: keys
        focus: !face.typing
        // While you hold the key to talk: any key let go ends the hold, Esc puts it away unsent (as Core/Voice.qml).
        Keys.onReleased: event => { if (!face.hearing) return; face.companion.keySeen(); event.accepted = true; }
        Keys.onPressed: event => {
            if (face.hearing) {
                if (event.key === Qt.Key_Escape) face.companion.hearing || face.companion.mode === "writing" ? face.companion.cancel() : face.companion.quiet();
                else if (event.key !== Qt.Key_Space && !event.isAutoRepeat) face.companion.keySeen();
                event.accepted = true;
                return;
            }
            if (!face.ask || face.typing) return;
            const calm = Date.now() - face.since >= Style.answerGuard, figure = /^[1-9]$/.test(event.text) ? Number(event.text) : 0;
            face.since = Date.now();
            event.accepted = true;
            if (Style.repeatedAction(event)) return;
            if (event.key === Qt.Key_Escape) HandsState.answer(false);
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (!calm) return;
                if (face.kind !== "choice") HandsState.answer(face.pick !== 1);
                else if (face.pick >= 0) HandsState.answer(face.pick + 1);
            } else if (face.kind !== "choice" && [Qt.Key_Tab, Qt.Key_Backtab, Qt.Key_Left, Qt.Key_Right].includes(event.key)) {
                if (face.refuses) face.pick = face.pick === 1 ? 0 : 1;
            } else if (face.options.length && (event.key === Qt.Key_Up || event.key === Qt.Key_Down))
                face.pick = Math.max(0, Math.min(face.options.length - 1, face.pick + (event.key === Qt.Key_Down ? 1 : face.pick < 0 ? face.options.length : -1)));
            else if (figure > 0 && figure <= face.options.length) { if (calm) HandsState.answer(figure); }
            else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
                face.writing = true;
                input.text = event.text;
                input.forceActiveFocus();
            } else event.accepted = false;
        }
    }

    // --- Your sentence, in its pieces
    readonly property string asked: HandsState.asked
    readonly property bool acting: !ask && !!next && ["reach", "act"].includes(String(next.now))
    readonly property string serves: ask || acting ? String(next?.serves ?? "") : ""
    // What the row is about now, {text, state}: your words under way and, where nothing of Takumi's follows them, the rest
    // of what you said.
    readonly property var pieces: {
        if (hearing || said !== "") return [{ text: hearing ? heard : said, state: "said" }];
        if (brief) return [{ text: HandsState.words, state: "done" }];
        const all = Geometry.pieces(asked, HandsState.parts, HandsState.at, serves), now = all.find(p => p.state === "now");
        if (done || !now) return asked === "" ? [] : [{ text: asked, state: done && HandsState.at >= HandsState.parts.length ? "done" : "" }];
        const rest = caption === "" ? asked.slice(now.to) : "";
        return [{ text: asked.slice(now.from, now.to), state: "now" }, { text: rest, state: "" }].filter(p => p.text !== "");
    }
    // Takumi's words after yours: whose turn it is, and what is being done where the thing itself cannot say it.
    readonly property string caption: {
        if (hearing || said !== "" || done) return "";
        if (ask) return marked ? Words.tr("Press {name}, or say yes", { name: ask.name ?? "" }) : "";
        if (HandsState.paused) return HandsState.coming === "" ? Words.tr("You have it") : Words.tr("You have it. Next: {act}", { act: HandsState.coming });
        if (HandsState.teaching) return HandsState.items.some(i => i.id === "w") ? "" : HandsState.words;
        if (acting) return next.tells === true || !next.hold ? String(next.says ?? "") : "";
        if (HandsState.looks !== "") return HandsState.looks;
        return HandsState.phase === "think" && HandsState.parts.length < 2 ? HandsState.step : "";
    }
    readonly property bool placeless: caption !== "" && acting && !next.hold       // its time runs here
    readonly property string adds: marked ? Undo.title("never", Words.tr) : ""

    // Where each piece stands, reckoned from its letters: {text, state, x, w}. A sentence written from right to left is
    // laid out from the right.
    readonly property bool rtl: /^[^A-Za-zÀ-ɏͰ-ϿЀ-ӿ]*[֐-ࣿיִ-﷿ﹰ-﻿]/.test(asked)
    Label { id: ruled; visible: false; font.pixelSize: Style.restText }
    FontMetrics { id: ruler; font: ruled.font }
    function wide(text) { return text === "" ? 0 : Math.ceil(ruler.advanceWidth(text)); }
    readonly property real captionWide: caption === "" ? 0 : wide(caption) + (placeless && HandsState.appId !== "" && next.how !== "command" ? Style.restIcon + Style.space(8) : 0)
    readonly property real beside: captionWide === 0 ? 0 : captionWide + Style.space(12)
    readonly property var laid: {
        const room = view.width - beside;
        if (beside > 0 && room < Style.space(90)) return [];        // no room for both: what is being done is said
        const all = Geometry.seen(pieces, Math.max(Style.space(60), room), wide).map(p => ({ text: p.text, state: p.state, x: 0, w: wide(p.text) }));
        let x = 0;
        for (const p of rtl ? all.slice().reverse() : all) { p.x = x; x += p.w; }
        return all;
    }
    readonly property real long: laid.reduce((sum, p) => sum + p.w, 0)
    readonly property var here: laid.find(p => p.state === "now") ?? (caption !== "" ? { x: told.x, w: told.width } : null)

    readonly property color hue: waits ? Theme.waiting : HandsState.paused || placeless ? Theme.tint(0.5) : Theme.accent
    readonly property bool thinking: HandsState.working && HandsState.phase !== "act" && !hearing && said === ""

    // How far it is: which of the things you asked for, or which row of its plan.
    readonly property var plan: HandsState.items.find(i => i.kind === "list") ?? null
    readonly property string count: {
        const all = plan ? (plan.rows ?? []).length : HandsState.parts.length, at = plan ? Number(plan.now ?? 0) : HandsState.at;
        return done || ask || all < 2 || at < 0 || at >= all ? "" : Words.tr("{n} of {all}", { n: at + 1, all: all });
    }

    // --- Its size: one width from the first act to the last, so Stop is always where it was. Your words give way first.
    implicitWidth: Math.round(Math.min(most, Style.coreOpenWidth))
    readonly property bool tight: implicitWidth < Style.space(440)      // a narrow screen, or large text on a small one
    implicitHeight: Style.coreHeight + (above.visible ? above.implicitHeight + Style.stepBlock : 0)

    Accessible.role: Accessible.AlertMessage
    Accessible.name: [HandsState.brief, face.done ? HandsState.words : "", adds].filter(s => s !== "").join(", ")
    // A screen reader hears a question, a lesson and the end, not every act.
    function announce() { try { if (visible && typeof face.Accessible.announce === "function") face.Accessible.announce(face.Accessible.name); } catch (e) {} }
    onWaitsChanged: if (waits) Qt.callLater(announce)
    onStayingChanged: if (staying) Qt.callLater(announce)

    // Where the line on the screen begins: both ends of the words under way, from this item's left and from the middle of
    // its row.
    readonly property var under: !wanted || typing || !here ? null
        : { x0: view.x + here.x, x1: view.x + Math.min(view.width, here.x + here.w), y: Style.space(12) }

    component Act: Pressable {
        id: act
        property string says: ""
        property bool first: false              // the one to press
        property bool soft: false               // the same, where nothing hurries you
        property bool ringed: false             // the arrows are on it
        keyboard: true
        accessibleName: says
        width: actWords.implicitWidth + 2 * Style.space(14); height: Style.space(32); radius: height / 2
        color: first ? (pressed ? Qt.darker(Theme.accent, 1.12) : hovered ? Qt.lighter(Theme.accent, 1.06) : Theme.accent)
            : soft ? Theme.accentTint(Style.fillSelected + (pressed ? Style.fillPressed : hovered ? Style.fillHover : 0))
            : Theme.tint(Style.fillRest + (pressed ? Style.fillPressed : hovered ? Style.fillHover : 0))
        FocusRing { shown: act.ringed && !act.activeFocus }
        Label { id: actWords; anchors.centerIn: parent; text: act.says; font.pixelSize: Style.caption; elide: Text.ElideNone; color: act.first ? Theme.accentInk : act.soft ? Theme.accentText : Theme.foreground }
    }
    // An act's way back, and what became of it.
    component Way: Item {
        id: way
        property var deed: ({})
        property string went: ""                // "back", or "no" when it could not be put back
        readonly property bool backs: deed.undo === true && went === ""
        readonly property bool shows: backs || fate.text !== ""
        width: backs ? undo.width : fate.implicitWidth; height: undo.height
        Act {
            id: undo
            visible: way.backs
            says: Words.tr("Undo")
            accessibleName: Words.tr("Undo") + ": " + String(way.deed.words ?? "")
            enabled: !goBack.running
            onClicked: goBack.running = true
            Process {
                id: goBack
                command: ["takumi", "hands", "undo", String(way.deed.t ?? "")]
                onExited: code => way.went = code === 0 ? "back" : "no"
            }
        }
        Label {
            id: fate
            visible: !way.backs
            anchors.verticalCenter: parent.verticalCenter
            text: way.went === "back" ? Words.tr("Put back") : way.went === "no" ? Undo.title("hand", Words.tr) : way.deed.final === true ? Undo.title("never", Words.tr) : ""
            font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone
        }
    }

    // --- The row
    Item {
        id: row
        anchors { left: parent.left; right: parent.right }
        y: face.atTop ? 0 : parent.height - height
        height: Style.coreHeight

        // The mark does what it does at rest: it opens the Palette. While you speak it follows your voice.
        Pressable {
            id: mark
            x: Style.corePadLeft
            anchors.verticalCenter: parent.verticalCenter
            width: emblem.width; height: Style.emblemCore; radius: Style.emblemCore * Style.emblemRadius
            animateFill: false; color: "transparent"
            accessibleName: Words.tr("Search apps, settings and files")
            onClicked: face.core.show()
            Face {
                id: emblem
                size: Style.emblemCore
                open: face.hearing && ["listening", "writing", "speaking"].includes(face.companion.mode) ? 1 : 0
                level: face.hearing ? face.companion.level : 0
                busy: face.hearing && face.companion.mode === "writing"
                mood: face.companion?.mood ?? ""
                moodSerial: face.companion?.moodSerial ?? 0
            }
        }

        // Your words. A press makes a field of them.
        Item {
            id: view
            visible: !face.typing
            x: mark.x + mark.width + Style.space(12)
            width: Math.max(0, (watching.visible ? watching.x : tools.x) - Style.space(12) - x)
            height: parent.height
            Pressable {
                anchors { fill: parent; topMargin: Style.space(6); bottomMargin: Style.space(6) }
                animateFill: false; color: "transparent"
                accessibleName: Words.tr("Talk or type to Hands")
                onClicked: if (!face.ask) face.core.open_("hands"); else if (face.keyed) { face.writing = true; face.take(); } else face.give()
            }
            Repeater {
                model: face.laid.length
                Item {
                    id: piece
                    required property int index
                    readonly property var d: face.laid[index] ?? ({ text: "", state: "", x: 0, w: 0 })
                    readonly property string how: d.state
                    x: d.x; width: d.w; height: view.height
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: piece.d.text
                        elide: Text.ElideNone
                        font.pixelSize: Style.restText
                        color: Theme.withAlpha(Theme.foreground, Theme.highContrast || piece.how === "now" || piece.how === "said" ? 1 : piece.how === "done" ? 0.78 : Style.textDim)
                        Behavior on color { ColorAnimation { duration: Style.recolor } }
                    }
                    // The line under them: drawn as they are begun, and it stays when they are done.
                    onHowChanged: if (how === "now") { rule.drawn = 0; draw.restart(); }
                    Component.onCompleted: if (how === "now") draw.start(); else rule.drawn = 1
                    NumberAnimation { id: draw; target: rule; property: "drawn"; from: 0; to: 1; duration: Style.duration(Style.enter); easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }
                    Item {
                        id: rule
                        property real drawn: 0
                        visible: piece.how === "now" || piece.how === "done"
                        y: Math.round(parent.height / 2 + Style.space(12) - height / 2)
                        width: piece.width * drawn; height: Theme.highContrast || Style.fontScale >= 1.5 ? 3 : 2
                        clip: true
                        Rectangle {
                            width: piece.width; height: parent.height; radius: height / 2
                            color: piece.how === "done" ? Theme.tint(0.5) : face.thinking ? Theme.tint(0.3) : face.hue
                            Behavior on color { ColorAnimation { duration: Style.recolor } }
                        }
                        // Looking and thinking: a light runs along it, once in two and a half seconds, then rests.
                        Rectangle {
                            id: light
                            property real at: 0.65
                            visible: face.thinking && piece.how === "now"
                            height: parent.height; width: Math.min(Style.space(96), piece.width * 0.6)
                            x: at * (piece.width + width) - width
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Theme.accentTint(0) }
                                GradientStop { position: 0.75; color: Theme.accent }
                                GradientStop { position: 1; color: Theme.accentTint(0) }
                            }
                            SequentialAnimation on at {
                                running: light.visible && face.visible && Style.continuousMotion
                                loops: Animation.Infinite
                                NumberAnimation { from: 0; to: 1; duration: 2400; easing.type: Easing.Linear }
                                PauseAnimation { duration: 600 }
                            }
                        }
                    }
                }
            }
            // Takumi's words, after yours.
            Row {
                id: told
                visible: face.caption !== ""
                x: face.rtl && face.laid.length ? 0 : face.laid.length ? face.long + Style.space(12) : 0
                height: parent.height
                spacing: Style.space(8)
                AppIcon {
                    visible: face.placeless && HandsState.appId !== "" && face.next?.how !== "command"
                    anchors.verticalCenter: parent.verticalCenter
                    size: Style.restIcon
                    source: visible ? Quickshell.iconPath(DesktopEntries.heuristicLookup(HandsState.appId)?.icon ?? HandsState.appId, true) : ""
                }
                Label {
                    id: toldWords
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Math.max(0, view.width - told.x - x))
                    text: face.caption
                    font.pixelSize: Style.restText
                    color: face.marked ? Theme.waitingText : Theme.withAlpha(Theme.foreground, face.placeless || Theme.highContrast ? 1 : Style.textDim)
                }
            }
            // What has no place on the screen has its time here.
            Rule {
                visible: face.placeless
                from: told.x + toldWords.x; to: from + toldWords.width; at: Math.round(view.height / 2 + Style.space(12))
                share: pace.share; rest: true; lit: pace.share < 1 && !Style.reduceMotion
                behind: Theme.hex(face.ground); hue: Theme.accent
            }
            Pace {
                id: pace
                now: face.placeless ? String(face.next.now) : "reach"
                at: Number(face.placeless ? face.next.at ?? 0 : 0); ms: Number(face.placeless ? face.next.ms ?? 0 : 0); lasts: true
            }
            Label {
                id: besides
                x: told.x + told.width + Style.space(12)
                visible: face.adds !== "" && x + extra.advanceWidth <= view.width
                anchors.verticalCenter: parent.verticalCenter
                text: face.adds; elide: Text.ElideNone
                font.pixelSize: Style.caption; dim: Style.textDim
                TextMetrics { id: extra; font: besides.font; text: face.adds }
            }
        }

        // The same place as a field.
        TextInput {
            id: input
            visible: face.typing
            enabled: face.typing
            anchors { left: mark.right; leftMargin: Style.space(12); right: watching.visible ? watching.left : tools.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            clip: true
            color: Theme.foreground
            selectionColor: Theme.accentTint(Style.fillSelection); selectedTextColor: Theme.foreground
            selectByMouse: true
            font: ruled.font
            cursorDelegate: Caret {}
            Accessible.role: Accessible.EditableText
            Accessible.name: hint.text
            Keys.onPressed: event => {
                if (Style.repeatedAction(event)) { event.accepted = true; return; }
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) face.send();
                else if (event.key === Qt.Key_Escape) face.leave();
                else return;
                event.accepted = true;
            }
            Label {
                id: hint
                anchors { left: parent.left; leftMargin: Style.hintPast; right: parent.right; verticalCenter: parent.verticalCenter }
                visible: input.text === "" && input.preeditText === ""
                text: face.kind === "secret" ? Words.tr("Enter when you have typed it") : face.ask ? Words.tr("Answer, or say something else…")
                    : HandsState.working ? Words.tr("Change direction…") : Words.tr("What should I do?")
                font.pixelSize: Style.restText; dim: Style.textFaint
            }
        }

        // An app that records the microphone, the camera or the screen shows here as it does at rest: in ink, still.
        Row {
            id: watching
            visible: face.watched.length > 0
            anchors { right: tools.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            spacing: Style.space(6)
            Repeater { model: face.watched; Icon { required property string modelData; name: modelData; size: Style.icon; color: Theme.foreground } }
        }
        // What you can do about it. Stop is the last and never moves.
        Row {
            id: tools
            anchors { right: parent.right; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
            spacing: Style.space(8)

            Pressable {
                visible: face.typing && !!face.companion && !face.hearing && !HandsState.listens
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(32); height: width; radius: width / 2
                keyboard: true
                accessibleName: Words.tr("Talk to Hands")
                onClicked: { face.leave(); face.companion.listen(false); }
                Icon { anchors.centerIn: parent; name: "mic"; size: Style.icon; color: Theme.foreground }
            }
            Act {
                visible: !face.typing && face.ask !== null && face.kind !== "choice" && (!face.marked || face.keyed)
                says: face.ask ? String(face.ask.yes ?? "") : ""; first: true; ringed: face.keyed && face.pick === 0
                onClicked: HandsState.answer(true)
            }
            Act {
                visible: !face.typing && face.refuses
                says: face.ask ? String(face.ask.no ?? "") : ""; ringed: face.keyed && face.pick === 1
                onClicked: HandsState.answer(false)
            }
            Act { visible: !face.typing && !face.ask && !face.tight && HandsState.teaching; says: Words.tr("Do it for me"); onClicked: HandsState.tell("do it for me", "typed") }
            Act { visible: !face.typing && !face.ask && HandsState.teaching; says: Words.tr("Next"); accessibleName: Words.tr("Next step"); onClicked: HandsState.control("go") }
            Act { visible: !face.typing && !face.ask && HandsState.paused; says: Words.tr("Go on"); soft: true; onClicked: HandsState.control("go") }
            Act { visible: face.typing && input.text.trim() !== ""; says: Words.tr("Send"); first: true; onClicked: face.send() }
            Way { visible: face.brief && shows; deed: face.brief ? HandsState.did[HandsState.did.length - 1] ?? ({}) : ({}); anchors.verticalCenter: parent.verticalCenter }
            Act {
                visible: face.staying && !face.typing && face.all > Math.max(1, face.deeds.length)
                says: Words.tr("See all {n}", { n: face.all })
                onClicked: { face.staying = false; face.core.open_("today"); }
            }
            Label {
                visible: text !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: face.typing ? "" : ahead.rest > 0 ? Words.tr("{n} s", { n: ahead.rest }) : face.count
                elide: Text.ElideNone
                font.pixelSize: Style.caption; font.features: { "tnum": 1 }
                color: ahead.rest > 0 ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                // How long is left of a question that goes on by itself (takumi hands confirm countdown; the engine keeps
                // that time, this only says it).
                Timer {
                    id: ahead
                    property int seconds: 0
                    readonly property int whole: Math.max(0, Math.round(Number(face.ask?.countdown ?? 0) || 0))
                    readonly property int rest: Math.max(0, whole - seconds)
                    interval: 1000; repeat: true; running: face.visible && whole > 0
                    onRunningChanged: seconds = 0
                    onWholeChanged: seconds = 0
                    onTriggered: seconds++
                }
            }
            Label {
                visible: !face.typing && !face.tight
                anchors.verticalCenter: parent.verticalCenter
                text: Style.formatTime(clock.date); elide: Text.ElideNone
                font.weight: Font.DemiBold; font.pixelSize: Style.restTime
                SystemClock { id: clock; precision: SystemClock.Minutes }
            }
            // Stop, and Close once there is nothing to stop: one box for both.
            Act {
                readonly property bool closes: face.done && face.staying && !face.typing
                says: closes ? Words.tr("Close") : Words.tr("Stop"); accessibleName: closes ? Words.tr("Close") : Words.tr("Stop Hands")
                width: Math.max(either.advanceWidth(Words.tr("Close")), either.advanceWidth(Words.tr("Stop"))) + 2 * Style.space(14)
                onClicked: if (closes) face.staying = false; else HandsState.stop()
                FontMetrics { id: either; font: small.font }
                Label { id: small; visible: false; font.pixelSize: Style.caption }
            }
        }
    }

    // --- What does not fit on the row
    Column {
        id: above
        readonly property string lead: face.ask ? (face.marked ? "" : String(face.ask.question ?? "")) : face.staying && !face.typing && !face.brief ? HandsState.words : ""
        readonly property string note: {
            const a = face.ask;
            if (!a || face.marked || face.kind === "choice") return "";
            if (face.held) return (Array.isArray(a.facts) ? a.facts : []).map(f => String(f[1] ?? "")).filter(s => s !== "").join(" · ");
            const undo = String(a.undo ?? "");
            return [String(a.detail ?? ""), undo !== "" && undo !== "nothing" ? Undo.sentence(undo, String(a.stays ?? ""), Words.tr) : ""].filter(s => s !== "").join(" · ");
        }
        readonly property bool says: lead !== "" || face.options.length > 0 || rows.visible
        // What its engine is shown is yours to choose, before you ask it for something.
        readonly property bool chooses: face.typing && face.done && HandsState.provider !== ""
        visible: face.wanted && (says || chooses)
        x: Style.space(16); width: parent.width - 2 * x
        y: face.atTop ? row.height : Style.space(14)
        spacing: Style.stepItem

        Label {
            visible: text !== ""
            width: parent.width
            text: above.lead
            font.pixelSize: Style.subtitle
            lineHeight: 1.15
            wrapMode: Text.Wrap; maximumLineCount: 6
        }
        Label {
            visible: text !== ""
            width: parent.width
            text: above.note
            font.pixelSize: Style.caption; dim: Style.textDim
            wrapMode: Text.Wrap; maximumLineCount: 3
        }
        // The answers to choose from: press one, type its figure, or say it.
        Column {
            visible: face.options.length > 0
            x: -Style.space(8); width: parent.width + 2 * Style.space(8)
            Repeater {
                model: face.options
                Pressable {
                    id: option
                    required property var modelData
                    required property int index
                    width: parent.width; height: Style.space(36); radius: Style.buttonRadius
                    selected: face.pick === index
                    keyboard: true
                    accessibleName: String(modelData)
                    onClicked: HandsState.answer(index + 1)
                    Label { id: number; x: Style.space(8); anchors.verticalCenter: parent.verticalCenter; width: Style.space(14); text: option.index + 1; font.pixelSize: Style.caption; font.features: { "tnum": 1 }; dim: Style.textDim }
                    Label { anchors { left: number.right; leftMargin: Style.space(8); right: parent.right; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                        text: String(option.modelData); font.pixelSize: Style.restText }
                }
            }
        }
        // What it did, each with its way back.
        Column {
            id: rows
            visible: face.deeds.length > 0 && face.staying && !face.typing && !face.brief
            width: parent.width
            Repeater {
                model: face.deeds
                Item {
                    id: deed
                    required property var modelData
                    width: parent.width; height: Style.space(36)
                    Label {
                        anchors { left: parent.left; right: goes.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                        text: String(deed.modelData.words ?? "")
                        font.pixelSize: Style.restText
                        dim: goes.went === "back" ? Style.textDim : 1
                    }
                    Way { id: goes; deed: deed.modelData; anchors { right: parent.right; verticalCenter: parent.verticalCenter } }
                }
            }
        }
        // What leaves the computer while Hands works, in one sentence whose end is yours.
        Flow {
            visible: above.chooses
            width: parent.width
            spacing: Style.space(6)
            Label { height: Style.space(28); text: Words.tr("{provider} is shown", { provider: HandsState.provider }); font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone; rightPadding: Style.space(2) }
            Repeater {
                model: [["screen", Words.tr("the screen")], ["window", Words.tr("only the window in front")], ["names", Words.tr("names only")]]
                Pressable {
                    id: much
                    required property var modelData
                    readonly property bool on: HandsState.sees === modelData[0]
                    width: muchWords.implicitWidth + 2 * Style.space(12); height: Style.space(28); radius: height / 2
                    keyboard: true
                    accessibleName: modelData[1]
                    Accessible.checkable: true
                    Accessible.checked: on
                    color: on ? Theme.accentTint(Style.fillSelected + (hovered ? Style.fillHover : 0)) : Theme.tint(Style.fillRest + (pressed ? Style.fillPressed : hovered ? Style.fillHover : 0))
                    onClicked: HandsState.show(modelData[0])
                    Label { id: muchWords; anchors.centerIn: parent; text: much.modelData[1]; font.pixelSize: Style.caption; elide: Text.ElideNone; color: much.on ? Theme.accentText : Theme.foreground }
                }
            }
        }
    }
}
