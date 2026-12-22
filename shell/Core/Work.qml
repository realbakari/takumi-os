// Your work: what Super+O shows. niri draws every workspace live, four to a screen (overview { zoom }, defaults.kdl);
// this surface stands over it and says what each one is: its name, where you are, what the agent in it is doing and
// at which step, and what waits for your answer, which can be given here. The headline reads the whole of it.
// The windows stay niri's: a press or a drag on one, the wheel and the keys go to niri, because only the words and
// the cards here take the pointer. takumi switch work off leaves niri's overview alone.
// The rules and the arithmetic are Look/Work.js; docs/the-strip.md, "Your work", says what each part reads.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../Look"
import "../Look/Work.js" as Work
import "../Parts"

PanelWindow {
    id: win
    required property var niri
    required property var core
    required property var approvals
    required property var owner            // the Core at rest (Core/Rest.qml): agents, minimised windows, names of apps
    required property string output

    readonly property bool shown: Style.workView && niri.overviewOpen
    readonly property bool sharing: niri.sharing === true
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || page.opacity > 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "takumi-work"
    // The keys are niri's (arrows, Enter, Esc), except while an agent's question stands here, as in the Core.
    WlrLayershell.keyboardFocus: asksHere ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // ---- Where niri draws the workspaces

    readonly property var spaces: niri.workspacesOn(output)
    readonly property int front: Math.max(0, spaces.findIndex(w => w.is_active))
    readonly property var box: Work.frame(Math.max(1, width), Math.max(1, height), devicePixelRatio > 0 ? devicePixelRatio : 1, Style.workZoom)
    property real at: 0                    // the place in the middle, between two while niri slides
    property real speed: 0
    property real slideFrom: 0
    property real slideSpeed: 0
    onFrontChanged: {
        if (!shown || Style.reduceMotion) { slider.stop(); at = front; speed = 0; return; }
        slideFrom = at; slideSpeed = speed;
        slider.stop(); slider.reset(); slider.start();
    }
    FrameAnimation {
        id: slider
        onTriggered: {
            const s = Work.slide(win.slideFrom, win.slideSpeed, win.front, elapsedTime);
            win.at = s.at; win.speed = s.v;
            if (s.done) stop();
        }
    }
    onShownChanged: {
        if (!shown) return;
        slider.stop(); at = front; speed = 0;
        now = Date.now(); spent.reload();
    }
    Component.onCompleted: at = front

    // ---- What each one is

    property real now: Date.now()
    Timer { interval: 20000; repeat: true; running: win.shown; onTriggered: { win.now = Date.now(); spent.reload(); } }
    // Minutes today by workspace, while app history is on (lib/horizon.sh, horizon_tally).
    property var minutes: ({})
    FileView {
        id: spent
        path: Quickshell.env("HOME") + "/.local/state/takumi/work-today.json"
        printErrors: false
        onLoaded: {
            let d = null;
            try { d = JSON.parse(text()); } catch (e) { d = null; }
            win.minutes = d && d.day === Qt.formatDate(new Date(), "yyyy-MM-dd") && d.m ? d.m : {};
        }
        onLoadFailed: win.minutes = {}
    }
    readonly property string socket: (Quickshell.env("NIRI_SOCKET") || "").split("/").pop()
    readonly property var asked: approvals.kind === "agent" ? Work.asker(owner.agents, approvals.agentSession, approvals.agentWho) : null
    readonly property var list: Work.bands(spaces, niri.windows, owner.minimisedIds, owner.agents, asked ? { session: asked.session } : null,
        minutes, Quickshell.env("HOME") || "", socket, w => owner.nameFor(owner.appOf(w.app_id, w.title)))
    readonly property var lead: Work.lead(list)
    readonly property int under: list.filter(b => b.kind === "work" && b.count > 0).length

    // An agent's question is answered beside its own windows while they are in sight here; else in the Core, as always.
    // The Core steps back only for as long as this says so (Core/Core.qml, approving).
    readonly property var askBand: shown && !sharing ? list.find(b => b.asking && Math.abs(b.at - front) <= 1) ?? null : null
    readonly property bool asksHere: askBand !== null && core.target() === output
    onAsksHereChanged: core.workAsks = asksHere ? output : core.workAsks === output ? "" : core.workAsks
    Component.onDestruction: if (core.workAsks === output) core.workAsks = "";   // its screen unplugged: the Core asks again

    function nameOf(b) {
        if (sharing) return Words.tr("Workspace {n}", { n: b.idx });
        if (b.kind === "aside") return Words.tr("Minimised");
        if (b.kind === "fresh") return Words.tr("Empty");
        return b.known ? b.name : b.apps.join(", ") || Words.tr("Workspace {n}", { n: b.idx });
    }
    function span(seconds) { return owner.agentFor(Math.max(0, Math.round(seconds))); }
    function since(a) { return span(now / 1000 - (a.changed || 0)); }
    function clock(t) { return Style.formatTime(new Date(t * 1000)); }

    // Under a name, a few short lines, what wants you first: { text, waits }.
    function linesOf(b) {
        const out = [], a = b.agent;
        if (b.asking) out.push({ text: Words.tr("{agent} asks you", { agent: a.name }), waits: true });
        else if (a && a.state === "waiting") out.push({ text: Words.tr("{agent} waits for you, {time}", { agent: a.name, time: since(a) }), waits: true });
        if (b.current) out.push({ text: b.minutes > 0 ? Words.tr("You are here, {time} today", { time: span(b.minutes * 60) }) : Words.tr("You are here"), waits: false });
        if (a && !b.asking && a.state === "working") {
            const n = (a.plan || []).length;
            out.push({ text: n > 1 ? Words.tr("{agent} is working, {done} of {all}", { agent: a.name, done: Work.reached(a.plan), all: n })
                                   : Words.tr("{agent} is working", { agent: a.name }), waits: false });
        } else if (a && a.state === "idle") {
            const files = a.files || 0;
            out.push({ text: Words.tr("{agent} finished at {time}", { agent: a.name, time: clock(a.changed) }), waits: false });
            if (files > 0) out.push({ text: Words.n(files, "{n} file changed", "{n} files changed"), waits: false });
        }
        if (!out.length) {
            if (b.kind === "fresh") out.push({ text: Words.tr("Drag a window here"), waits: false });
            else if (b.kind === "aside") out.push({ text: Words.n(b.aside, "{n} window", "{n} windows"), waits: false });
            else if (b.minutes > 0) out.push({ text: Words.tr("{time} today", { time: span(b.minutes * 60) }), waits: false });
            else out.push({ text: b.count ? Words.n(b.count, "{n} window", "{n} windows") : Words.tr("Nothing open"), waits: false });
        }
        return out;
    }

    // ---- The headline

    readonly property string first: {
        switch (under) {
        case 0: return Words.tr("Nothing is open.");
        case 1: return Words.tr("One thing under way.");
        case 2: return Words.tr("Two things under way.");
        case 3: return Words.tr("Three things under way.");
        case 4: return Words.tr("Four things under way.");
        case 5: return Words.tr("Five things under way.");
        case 6: return Words.tr("Six things under way.");
        }
        return Words.tr("{n} things under way.", { n: under });
    }
    function named(b) { return Work.brief(b.name, 32); }
    readonly property string second: {
        const l = lead, b = l.band;
        if (!b) return "";
        const called = b.known && !sharing;
        if (l.why === "waits") return l.many === 2 ? Words.tr("Two wait for you.") : l.many === 3 ? Words.tr("Three wait for you.")
            : l.many > 3 ? Words.tr("{n} wait for you.", { n: l.many })
            : Words.tr("{name} waits for you.", { name: called ? named(b) : b.agent.name });
        if (l.why === "works") return l.many === 2 ? Words.tr("Two agents are at work.") : l.many === 3 ? Words.tr("Three agents are at work.")
            : l.many > 3 ? Words.tr("{n} agents are at work.", { n: l.many })
            : called ? Words.tr("{agent} is at work on {name}.", { agent: b.agent.name, name: named(b) }) : Words.tr("{agent} is at work.", { agent: b.agent.name });
        return under > 1 && called ? Words.tr("You are in {name}.", { name: named(b) }) : "";
    }

    // ---- Going there

    // niri counts workspaces on the screen in use, so this screen is taken first. `leave` closes the overview too.
    function go(b, leave) {
        Quickshell.execDetached(["sh", "-c", 'niri msg action focus-monitor "$1" && niri msg action focus-workspace "$2" && { [ "$3" = stay ] || niri msg action close-overview; }',
                                 "sh", output, String(b.idx), leave ? "leave" : "stay"]);
    }
    function goWindow(id) { Quickshell.execDetached(["sh", "-c", 'niri msg action focus-window --id "$1" && niri msg action close-overview', "sh", String(id)]); }

    // ---- What takes the pointer: the headline when it leads somewhere, the names and the cards in sight

    readonly property int near: Math.max(0, front - 2)
    function spot(rows, i) {
        const it = shown && rows.count > near + i ? rows.itemAt(near + i)?.hit ?? null : null;
        return it && it.visible && it.opacity > 0.5 ? it : null;
    }
    component Spot: Region { property var of: null; item: of }
    mask: Region {
        item: win.shown && headline.leads ? headline : null
        Spot { of: win.spot(names, 0) }
        Spot { of: win.spot(names, 1) }
        Spot { of: win.spot(names, 2) }
        Spot { of: win.spot(names, 3) }
        Spot { of: win.spot(names, 4) }
        Spot { of: win.spot(cards, 0) }
        Spot { of: win.spot(cards, 1) }
        Spot { of: win.spot(cards, 2) }
        Spot { of: win.spot(cards, 3) }
        Spot { of: win.spot(cards, 4) }
    }

    // ---- The page

    readonly property int margin: Math.max(Style.stepRegionWide, Math.round(width * 0.042))   // the Horizon's own
    readonly property int nameWidth: Math.min(Style.workNames, box.x - margin - Style.stepBlock)
    readonly property real cardLeft: box.x + box.w + Style.stepRegionWide
    readonly property int cardRoom: Math.max(0, width - margin - cardLeft)
    readonly property real topRoom: Style.coreTop ? Style.coreHeight + Style.gap + Style.stepTight : Style.workTop
    // Words and cards show only where they stand clear: under the headline and over the capsule. What slides past either
    // fades before it gets there, and niri's windows go on.
    function clear(from, to) { return from >= headline.y + headline.height - Style.stepSnug && to <= floor; }
    readonly property real floor: height - (Style.coreTop ? Style.gap : Style.coreHeight + Style.gap * 2)

    ScriptModel { id: rows; values: win.list; objectProp: "id" }

    Item {
        id: page
        anchors.fill: parent
        opacity: win.shown ? 1 : 0
        // In after niri has begun to zoom out, gone before the windows grow back over it.
        Behavior on opacity { id: ownFade
            SequentialAnimation {
                PauseAnimation { duration: ownFade.targetValue > 0 ? Style.fade : 0 }
                NumberAnimation { duration: ownFade.targetValue > 0 ? Style.enter : Style.fade }
            }
        }

        // A long strip runs to the left, under the names: the ground comes up behind all of them, as one soft edge.
        Rectangle {
            readonly property bool needed: win.list.some(b => win.box.x - b.reach * Style.workZoom < win.margin + win.nameWidth + Style.stepItem)
            width: win.margin + win.nameWidth + Style.stepRegionWide * 3; height: parent.height
            opacity: needed ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Theme.withAlpha(Theme.background, 0.92) }   // one strength under the words: a slope there shows as stripes
                GradientStop { position: 0.76; color: Theme.withAlpha(Theme.background, 0.92) }
                GradientStop { position: 0.88; color: Theme.withAlpha(Theme.background, 0.5) }
                GradientStop { position: 1.0; color: Theme.withAlpha(Theme.background, 0) }
            }
        }

        // The headline stands over the first workspace and stops at the top of the screen; ones that have slid past
        // go under it, so the ground comes up over their windows then.
        readonly property real firstTop: Work.top(win.box, 0, win.at)
        Rectangle {
            readonly property bool under: page.firstTop < headline.y + headline.height
            width: parent.width; height: headline.y + headline.height + Style.stepRegionWide * 3
            opacity: under ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.withAlpha(Theme.background, 0.92) }
                GradientStop { position: 0.45; color: Theme.withAlpha(Theme.background, 0.82) }
                GradientStop { position: 0.75; color: Theme.withAlpha(Theme.background, 0.42) }
                GradientStop { position: 0.9; color: Theme.withAlpha(Theme.background, 0.12) }
                GradientStop { position: 1.0; color: Theme.withAlpha(Theme.background, 0) }
            }
        }
        Repeater {
            id: names
            model: rows
            delegate: Item {
                id: band
                required property var modelData
                readonly property alias hit: plate
                readonly property var said: win.linesOf(modelData)
                readonly property bool quiet: modelData.kind !== "work"
                x: win.margin
                y: Work.top(win.box, modelData.at, win.at)
                width: win.nameWidth
                height: win.box.h
                visible: y < win.height && y + height > 0
                enabled: plate.opacity > 0.5

                // Here: the accent, once on the screen.
                Rectangle {
                    visible: band.modelData.current
                    opacity: plate.opacity
                    x: -Style.stepGroup - width; y: Style.stepSnug
                    width: Style.stepHair; height: words.height - Style.stepTight
                    radius: width / 2
                    color: Theme.accent
                }
                Pressable {
                    id: plate
                    x: -Style.stepItem; y: 0
                    width: band.width + Style.stepItem * 2
                    height: words.height + Style.stepItem
                    accessibleName: Words.tr("Go to {name}", { name: win.nameOf(band.modelData) })
                    onClicked: win.go(band.modelData, true)
                    opacity: win.clear(band.y, band.y + title.y + title.height) ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Style.fade } }
                    Column {
                        id: words
                        x: Style.stepItem; y: Style.stepTight
                        width: band.width
                        spacing: Style.stepHair
                        Label {
                            id: title
                            width: parent.width
                            text: win.nameOf(band.modelData)
                            font.pixelSize: Style.title
                            wrapMode: Text.Wrap; maximumLineCount: 2
                            dim: band.quiet ? Style.textDim : 1
                        }
                        Repeater {
                            model: band.said
                            delegate: Label {
                                required property var modelData
                                width: words.width
                                text: modelData.text
                                font.weight: Font.Normal
                                wrapMode: Text.WordWrap; maximumLineCount: 2
                                opacity: band.y + y + height + Style.stepSnug <= win.floor ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: Style.fade } }
                                color: modelData.waits ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                            }
                        }
                        // What can be done about it, a press of its own: the agent's last turn put back, or a name given.
                        Label {
                            id: link
                            readonly property var a: band.modelData.agent
                            readonly property bool puts: !!a && a.state === "idle" && (a.files || 0) > 0
                            readonly property bool naming: !puts && band.modelData.current && band.modelData.kind === "work" && !band.modelData.yours
                            visible: !win.sharing && (puts || naming)
                            width: Math.min(implicitWidth, parent.width)
                            topPadding: Style.stepHair
                            opacity: band.y + y + height + Style.stepSnug <= win.floor ? 1 : 0
                            enabled: opacity > 0.5
                            Behavior on opacity { NumberAnimation { duration: Style.fade } }
                            text: puts ? Words.tr("Put the files back") : Words.tr("Give it a name")
                            font.underline: true
                            dim: linkArea.containsMouse ? 1 : Style.textDim
                            Accessible.role: Accessible.Button
                            Accessible.name: text
                            Accessible.onPressAction: act()
                            function act() {
                                if (puts) win.core.converse({ id: "agent:back", title: Words.tr("Turn back what an agent did"), subtitle: win.owner.homeShort(a.dir),
                                                              icon: "history", kind: "Command", converse: true, run: ["takumi", "agent", "back", a.dir] });
                                else win.core.converse({ id: "window:name", title: Words.tr("Name this workspace"), subtitle: "", icon: "edit", kind: "Command",
                                                         converse: true, run: ["takumi", "window", "name"] });
                            }
                            MouseArea {
                                id: linkArea
                                anchors.fill: parent; anchors.margins: -Style.stepTight
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: link.act()
                            }
                        }
                    }
                }
            }
        }

        // The agent of a workspace, to the right of its windows: the steps of one at work, the question of one that
        // waits. One that has finished needs no card: its line and its way back are under the name.
        Repeater {
            id: cards
            model: rows
            delegate: Item {
                id: side
                required property var modelData
                readonly property alias hit: card
                readonly property var a: modelData.agent
                readonly property bool asks: win.asksHere && win.askBand.id === modelData.id
                readonly property bool waits: !!a && a.state === "waiting"
                readonly property var plan: a && !win.sharing ? Work.steps(a.plan, 4) : []
                // What it does without a list of its own: the last things it did, then that it is still at it.
                readonly property var rowsSaid: {
                    if (!a || waits || win.sharing) return [];
                    if (plan.length) return plan.map(s => ({ state: s.state, text: s.state === "in_progress" && s.now ? s.now : s.text }));
                    return (a.did || []).slice(-2).map(d => ({ state: "completed", text: win.didWords(d) }))
                        .concat([{ state: "in_progress", text: Words.tr("At work for {time}", { time: win.since(a) }) }]);
                }
                anchors.fill: parent
                visible: !!a && win.cardRoom >= Style.space(200) && (asks || (a.state === "working" && rowsSaid.length > 0) || (waits && !modelData.asking))

                Item {
                    id: card
                    readonly property real bandTop: Work.top(win.box, side.modelData.at, win.at)
                    opacity: side.visible && (side.asks || win.clear(bandTop, bandTop + height)) ? 1 : 0
                    visible: opacity > 0
                    Behavior on opacity { NumberAnimation { duration: Style.fade } }
                    width: Math.min(side.asks ? Style.approvalWidth : Style.workCard, win.cardRoom)
                    height: side.asks ? (question.item?.implicitHeight ?? 0) : inside.implicitHeight + Style.stepBlock * 2 - Style.stepTight
                    x: win.width - win.margin - width
                    // A question is taller than the rest: it stays on the screen and clear of the capsule.
                    y: side.asks ? Math.max(win.topRoom, Math.min(win.floor - height, bandTop)) : bandTop

                    Elevation { anchors.fill: parent; radius: face.radius; level: 16 }
                    Rectangle {
                        id: face
                        anchors.fill: parent
                        radius: Style.rowRadius
                        color: Theme.surface
                        border.width: Style.hairline
                        border.color: side.asks || side.waits ? Theme.withAlpha(Theme.waiting, 0.6) : Theme.tint(Style.lineHair)
                    }
                    Loader {
                        id: question
                        active: side.asks
                        width: parent.width
                        focus: active
                        sourceComponent: Approval {
                            width: card.width
                            approvals: win.approvals
                            niri: win.niri
                            screenName: win.output
                            Component.onCompleted: Qt.callLater(focusField)
                        }
                    }
                    Column {
                        id: inside
                        visible: !side.asks
                        x: Style.stepBlock; y: Style.stepBlock - Style.stepHair
                        width: parent.width - Style.stepBlock * 2
                        spacing: Style.stepSnug
                        Label {
                            width: parent.width
                            text: !side.a ? "" : win.sharing ? side.a.name : Words.tr("{agent} in {where}", { agent: side.a.name, where: win.owner.homeShort(side.a.dir || "") })
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                        }
                        Label {
                            visible: side.waits
                            width: parent.width
                            text: side.waits ? Words.tr("It asked you something {time} ago.", { time: win.since(side.a) }) : ""
                            wrapMode: Text.WordWrap; maximumLineCount: 2
                            color: Theme.waitingText
                        }
                        Item {
                            visible: side.waits
                            width: parent.width; height: answer.height + Style.stepSnug
                            AppAction {
                                id: answer
                                y: Style.stepSnug
                                primary: true
                                width: answerWords.implicitWidth + Style.space(28); height: Style.space(32)
                                accessibleName: answerWords.text
                                onClicked: win.goWindow(side.a.window)
                                Label { id: answerWords; anchors.centerIn: parent; text: Words.tr("Answer it"); font.weight: answer.labelWeight; color: answer.ink }
                            }
                        }
                        Repeater {
                            model: side.rowsSaid
                            delegate: Item {
                                id: step
                                required property var modelData
                                readonly property bool past: modelData.state === "completed"
                                readonly property bool on: modelData.state === "in_progress"
                                width: inside.width; height: stepWords.implicitHeight
                                Icon {
                                    visible: step.past || step.on
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: step.past ? "check" : "onward"
                                    size: Style.iconSmall
                                    color: Theme.withAlpha(Theme.foreground, step.on ? 1 : Style.textDim)
                                }
                                Label {
                                    id: stepWords
                                    x: Style.iconSmall + Style.stepItem
                                    width: parent.width - x
                                    text: step.modelData.text
                                    font.weight: step.on ? Font.Medium : Font.Normal
                                    dim: step.on ? 1 : step.past ? Style.textDim : Style.textFaint
                                }
                            }
                        }
                    }
                }
            }
        }

        Pressable {
            id: headline
            // It leads to what it names, when that is not where you are.
            readonly property bool leads: win.lead.why !== "" && !!win.lead.band && !win.lead.band.current
            x: win.margin - Style.stepItem
            y: Math.max(win.topRoom, page.firstTop - height - Style.stepRegion)
            width: Math.min(headWords.implicitWidth, win.width - win.margin * 2) + Style.stepItem * 2
            height: headWords.implicitHeight + Style.stepTight * 2
            enabled: leads
            accessibleName: headWords.sentence
            onClicked: win.go(win.lead.band, false)
            Column {
                id: headWords
                readonly property string sentence: win.second ? win.first + (win.first.endsWith("。") ? "" : " ") + win.second : win.first
                x: Style.stepItem; y: Style.stepTight
                spacing: Style.stepTight
                // With the capsule at the top the date is right above, and the first workspace needs the room.
                Label { visible: !Style.coreTop; text: Words.date(new Date(win.now), "dddd d MMMM"); font.pixelSize: Style.caption; dim: Style.textDim }
                Label {
                    width: Math.min(implicitWidth, win.width - win.margin * 2)
                    text: headWords.sentence
                    font.pixelSize: Style.display
                }
            }
        }
    }

    // The ledger's words for a tool, as a step: "ran: npm test", "edit: /home/me/Work/site/a.txt".
    function didWords(d) {
        const cut = String(d).indexOf(": "), what = String(d).slice(cut + 2);
        return String(d).startsWith("ran: ") ? Words.tr("Ran {command}", { command: what }) : Words.tr("Changed {file}", { file: what.slice(what.lastIndexOf("/") + 1) });
    }
}
