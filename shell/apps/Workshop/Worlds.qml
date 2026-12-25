// Every project agents work in, as a world. The one in the middle is the one with the newest work until you travel to
// another; its agents stand beside it in words. The files on it are lights, the apps an agent started its moons, the
// temporary files it left the rocks round it. See WorldFace.qml for what moves.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"
import "Read.js" as Read

Item {
    id: view
    property var store: null
    property string chosen: ""               // the project travelled to; "" follows the work
    property string hot: ""
    property string told: ""                 // the thing whose words are open
    signal opened(string s)
    readonly property bool narrow: width < Sizes.narrowBelow
    readonly property bool large: width >= Sizes.wideAbove
    readonly property bool blind: leadFace.failed

    // The agents with what each did, and the projects, the one with the newest work first.
    readonly property var people: { if (!store) return []; store.beat; store.view; return store.agents.map(a => { const k = store.know(a.s); return Object.assign({}, a, { know: k, shown: Read.state(a, k, store.past), at: Read.home(a, k) }); }).filter(a => !store.past || a.know.last !== null); }
    readonly property var places: {
        if (!store) return [];
        store.beat;
        const last = Read.projects(store.agents, store.records);
        for (const a of people) if (!a.over && (a.shown === "waiting")) last[a.at] = (last[a.at] ?? 0) + 5;
        return Object.keys(last).filter(r => store.worlds[r] || people.some(a => a.at === r && !a.over)).sort((a, b) => last[b] - last[a]);
    }
    // The lead stays while it has work: two agents in two projects do not make the view jump between them.
    property string kept: ""
    function settle() {
        if (chosen !== "" && places.includes(chosen)) { kept = chosen; return; }
        if (places.includes(kept) && people.some(a => a.at === kept && !a.over && a.shown !== "rest")) return;
        kept = places[0] ?? "";
    }
    onPlacesChanged: settle()
    onChosenChanged: settle()
    onPeopleChanged: settle()
    readonly property string lead: kept
    readonly property var far: places.filter(r => r !== lead).slice(0, Math.max(1, Math.min(3, Math.floor(height / Sizes.farRoom))))
    readonly property int more: Math.max(0, places.length - 1 - far.length)
    function there(root) { const all = people.filter(a => a.at === root), live = all.filter(a => !a.over), waits = a => a.shown === "waiting" ? 0 : 1; return live.length ? live.sort((a, b) => waits(a) - waits(b)) : all.slice(-2); }
    function nameOf(root) { return store && store.worlds[root] ? store.worlds[root].name : root.slice(root.lastIndexOf("/") + 1); }

    // What circles one: its moons and its rocks, the largest one by one and the rest as one.
    function circling(root) {
        if (!store) return [];
        const past = store.past, mine = o => { const a = o.s ? people.find(p => p.s === o.s) : null; return a ? a.at === root : root === lead; };
        const here = store.outside.filter(o => mine(o) && (!past || !o.t || o.t <= store.view));
        const apps = here.filter(o => o.kind === "app").slice(0, Sizes.moons), temps = here.filter(o => o.kind === "temp").sort((a, b) => b.size - a.size);
        const one = temps.slice(0, temps.length > Sizes.rocks ? Sizes.rocks - 1 : Sizes.rocks), rest = temps.slice(one.length);
        const rocks = one.map(o => ({ id: o.id, o: o, name: o.name, bytes: o.size, things: [o], many: false }));
        if (rest.length) rocks.push({ id: "rest", o: rest[0], name: Words.n(rest.length, "{n} more", "{n} more"), bytes: rest.reduce((n, o) => n + o.size, 0), things: rest, many: true });
        const falls = past ? [] : Object.keys(store.gone).map(id => store.gone[id]).filter(g => mine(g.thing));
        for (const g of falls) rocks.push({ id: "gone:" + g.thing.id, o: g.thing, name: g.thing.name, bytes: g.thing.size, things: [g.thing], many: false, fell: g.at });
        rocks.sort((a, b) => a.o.t - b.o.t);
        return apps.map((o, i) => ({ id: o.id, app: true, o: o, name: o.name, things: [o], bytes: 0, many: false, at: i, of: apps.length, size: 6 }))
            .concat(rocks.map((r, i) => Object.assign(r, { app: false, at: i, of: rocks.length, size: 6 + Math.min(26, Math.sqrt(r.bytes / 1048576) * 1.75) })));
    }
    readonly property var leadThings: { store && store.beat; people; return circling(lead); }

    readonly property real leadR: narrow ? Math.min(height * 0.25, width * 0.27) : Math.min(height * Sizes.worldHigh, width * Sizes.worldWide)
    readonly property real leadX: narrow ? width * 0.5 : width * 0.505
    readonly property real leadY: narrow ? height * 0.31 : height * 0.47

    WorldFace {
        id: leadFace
        anchors.fill: parent
        store: view.store; lead: true; root: view.lead
        radius: view.leadR; cx: view.leadX; cy: view.leadY
        agents: view.there(view.lead)
        things: view.leadThings
        hot: view.hot
    }
    // In every list here a delegate asks for its entry by name: a list keeps one that moves as it was, whatever else changed.
    // Turned by a hand or a finger.
    MouseArea {
        x: view.leadX - view.leadR; y: view.leadY - view.leadR; width: view.leadR * 2; height: width
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point from
        onPressed: mouse => { from = Qt.point(mouse.x, mouse.y); view.told = ""; }
        onPositionChanged: mouse => { if (pressed) { leadFace.turn(mouse.x - from.x, mouse.y - from.y); from = Qt.point(mouse.x, mouse.y); } }
    }
    function turn(dx, dy) { leadFace.turn(dx, dy); }

    // The names on it: each agent beside its light, then the files, the newest first, where there is room. While it
    // turns, the files' names step back.
    readonly property var named: {
        leadFace.frames;
        if (!leadFace.ready) return [];
        const out = [], taken = [], h = Style.space(18), w = [], now = {}, at = store.past ? store.view : leadFace.fresh;
        const fliers = leadFace.agents.filter(a => a.know.cur && a.know.cur.root === lead);
        for (let i = 0; i < fliers.length; i++) {
            const p = leadFace.flier(i);
            if (!p || p.x === undefined) continue;
            const a = fliers[i], tw = agentRuler.advance(a.name), twin = fliers.findIndex(b => b.know.cur.rel === a.know.cur.rel), left = twin !== i ? false : fliers.some((b, j) => j > i && b.know.cur.rel === a.know.cur.rel) ? true : p.x < leadX;
            now[a.know.cur.rel] = a;
            const box = { x: left ? p.x - tw - Style.space(13) : p.x + Style.space(13), y: p.y - h / 2, w: tw, h: h };
            taken.push(box, { x: p.x - h / 2, y: p.y - h / 2, w: h, h: h });
            out.push({ id: "a:" + a.s, text: a.name, x: box.x, y: box.y, agent: true, kind: Read.kindOf(a.shown), light: 1, waits: a.shown === "waiting", px: p.x, py: p.y });
        }
        for (const t of leadThings) { const p = leadFace.orbit(t.app, t.at, t.of); taken.push({ x: p.x - Style.space(34), y: p.y - Style.space(10), w: Style.space(68), h: Style.space(46) }); }
        const files = leadFace.files.slice(-Sizes.marks).reverse();
        for (const f of files) {
            if (w.length >= Sizes.names) break;
            const p = leadFace.spot(f.rel);
            if (p && p.z > 0.2) w.push({ f: f, x: p.x, y: p.y, w: fileRuler.advance(f.name), left: narrow ? 0 : Sizes.pad, right: width });
        }
        const put = Read.room(w, taken, h, Style.space(9));
        for (let i = 0; i < w.length; i++) if (put[i]) {
            const f = w[i].f, a = now[f.rel];
            out.push({ id: "f:" + f.rel, text: f.name, x: put[i].x, y: put[i].y, agent: false, kind: f.who.length > 1 ? "waiting" : a ? Read.kindOf(a.shown) : "ink", light: a || f.who.length > 1 ? 1 : 0.62 + 0.38 * Math.exp(-Math.max(0, at - f.t) / 420), waits: false });
        }
        return out;
    }
    FontMetrics { id: agentRuler; font.family: Style.uiFamily; font.pixelSize: Style.body; font.weight: Font.DemiBold; function advance(s) { return advanceWidth(s); } }
    FontMetrics { id: fileRuler; font.family: Style.uiFamily; font.pixelSize: Style.micro; font.weight: Font.Medium; function advance(s) { return advanceWidth(s); } }
    Repeater {
        model: ScriptModel { values: view.named; objectProp: "id" }
        delegate: Item {
            id: tag
            required property var modelData
            readonly property var it: view.named.find(o => o.id === modelData.id) ?? modelData
            x: it.x; y: it.y
            width: word.implicitWidth; height: Style.space(18)
            opacity: it.agent ? 1 : leadFace.settled ? it.light : 0
            Behavior on opacity { NumberAnimation { duration: Style.fade } }
            // The one thing that beats: an agent that waits for you. A few times, then it stands still: a question can
            // wait for hours, and what moves without end has the window drawn all that time (docs/shell.md, Motion).
            Rectangle {
                id: ring
                readonly property bool beats: tag.it.waits && !view.store.past && Style.continuousMotion
                opacity: 0.6
                visible: tag.it.waits && !view.store.past
                x: (tag.it.px ?? 0) - tag.x - width / 2; y: (tag.it.py ?? 0) - tag.y - height / 2
                width: Style.space(30); height: width; radius: width / 2
                color: "transparent"; border { width: Style.stepHair; color: Theme.waiting }
                SequentialAnimation on opacity {
                    running: ring.beats; loops: 6
                    NumberAnimation { from: 0.6; to: 0.15; duration: Style.pulse; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.15; to: 0.6; duration: Style.pulse; easing.type: Easing.InOutSine }
                }
            }
            Rectangle { anchors { fill: parent; leftMargin: -Style.stepTight; rightMargin: -Style.stepTight } radius: Style.stepSnug; color: Theme.withAlpha(Theme.background, 0.62) }
            Label {
                id: word
                anchors.verticalCenter: parent.verticalCenter
                text: tag.it.text; elide: Text.ElideNone
                font.pixelSize: tag.it.agent ? Style.body : Style.micro; font.weight: tag.it.agent ? Font.DemiBold : Font.Medium
                color: tag.it.kind === "waiting" ? Theme.waitingText : tag.it.kind === "danger" ? Theme.dangerText : tag.it.kind === "accent" && !tag.it.agent ? Theme.accentText : Theme.foreground
            }
        }
    }
    // The world's own name, under it.
    Label {
        anchors.horizontalCenter: leadHold.horizontalCenter
        y: Math.min(view.height - height, view.leadY + view.leadR * 1.16)
        visible: view.lead !== "" && view.places.length > 1 && !view.narrow && !leadFace.agents.some(a => a.observed && a.dir === view.lead)
        text: view.nameOf(view.lead); font.pixelSize: Style.subtitle; font.weight: Font.DemiBold
        style: Text.Outline; styleColor: Theme.background
    }
    Item { id: leadHold; x: view.leadX - 1; width: 2 }

    Repeater {
        model: ScriptModel { values: view.blind ? [] : view.leadThings.filter(t => !t.fell); objectProp: "id" }
        delegate: Thing {
            required property var modelData
            readonly property var it: view.leadThings.find(o => o.id === modelData.id) ?? modelData
            readonly property point place: { leadFace.ready; view.leadR; view.leadX; view.leadY; leadFace.frames; return leadFace.orbit(it.app, it.at, it.of); }
            store: view.store; what: it
            toLeft: it.app && place.x > view.width - Sizes.thingWide
            x: Math.max(0, Math.min(view.width - width, it.app ? (toLeft ? place.x - width - Style.stepSnug : place.x + Style.stepSnug) : place.x - width / 2))
            y: Math.max(0, Math.min(view.height - height, it.app ? place.y - Style.space(20) : place.y + it.size * Math.max(0.8, Math.min(1.9, view.leadR / 221)) + Style.stepHair))
            open: view.told === it.id
            onChosen: view.told = open ? "" : it.id
        }
    }

    // --- The lead world's agents, beside it ---
    readonly property int cardWide: Math.min(large ? Sizes.cardWide : Sizes.card, Math.max(Style.space(190), leadX - leadR * 1.12 - Sizes.pad))
    Scroller {
        id: hands
        foot: 0
        visible: !view.narrow
        x: Sizes.pad - Style.stepItem; width: view.cardWide + Style.stepItem
        y: Math.max(0, Math.min(view.leadY - content.height / 2, view.height - content.height)); height: Math.min(view.height - y, content.height)
        Column {
            id: content
            width: parent.width
            spacing: view.large ? Style.stepRegionWide * 2 : Style.stepRegion
            Repeater { model: ScriptModel { values: view.narrow ? [] : view.there(view.lead); objectProp: "s" } delegate: AgentCard {
                required property var modelData
                readonly property var it: view.people.find(o => o.s === modelData.s) ?? modelData
                width: content.width; store: view.store; agent: it; large: view.large
                home: view.store.outside.find(o => o.kind === "home" && o.s === it.s) ?? null
                onHoveredChanged: view.hot = hovered ? it.s : view.hot === it.s ? "" : view.hot
                onActiveFocusChanged: if (activeFocus) view.hot = it.s
                onOpened: view.opened(it.s)
            } }
        }
    }
    // Narrow: under it, side by side.
    Row {
        id: below
        visible: view.narrow
        x: Sizes.pad; width: parent.width - Sizes.pad * 2
        y: Math.min(view.height - height, view.leadY + view.leadR * 1.5)
        spacing: Style.stepGroup
        readonly property var shown: view.narrow ? view.there(view.lead).slice(0, 3) : []
        Repeater { model: ScriptModel { values: below.shown; objectProp: "s" } delegate: AgentCard {
            required property var modelData
            readonly property var it: view.people.find(o => o.s === modelData.s) ?? modelData
            width: (below.width - below.spacing * (below.shown.length - 1)) / Math.max(1, below.shown.length)
            store: view.store; agent: it; home: view.store.outside.find(o => o.kind === "home" && o.s === it.s) ?? null
            onOpened: view.opened(it.s)
        } }
    }

    // --- The other projects, further off ---
    readonly property real farR: Math.min(height * Sizes.smallHigh, width * Sizes.smallWide, farSlot * 0.17)
    readonly property real farSlot: height / Math.max(1, far.length)
    Repeater {
        model: ScriptModel { values: view.narrow ? [] : view.far }
        delegate: Item {
            id: place
            required property string modelData
            required property int index
            readonly property var here: view.there(modelData)
            readonly property var round: view.circling(modelData)
            width: view.width * 0.26; x: view.width - width - Style.stepTight
            height: view.farSlot; y: index * view.farSlot
            WorldFace {
                id: small
                width: parent.width; height: view.farR * 2.9
                store: view.store; root: place.modelData
                radius: view.farR; cx: width / 2; cy: height / 2
                agents: place.here; things: place.round
            }
            Pressable {
                x: small.cx - view.farR * 1.3; y: small.cy - view.farR * 1.3; width: view.farR * 2.6; height: words.y + words.height - y
                keyboard: true; radius: Style.rowRadius
                accessibleName: Words.tr("Go to {project}", { project: view.nameOf(place.modelData) })
                color: hovered ? Theme.tint(Style.fillHover) : "transparent"
                onClicked: view.chosen = place.modelData
            }
            Column {
                id: words
                y: small.cy + view.farR * 1.36; width: parent.width
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: view.nameOf(place.modelData); font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
                Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; visible: text !== ""; font.pixelSize: Style.micro; font.weight: Font.Normal; dim: Style.textDim
                    text: { const a = place.round.filter(t => t.app).length, f = place.round.filter(t => !t.app).reduce((n, t) => n + t.things.length, 0); return [a ? Words.n(a, "{n} app", "{n} apps") : "", f ? Words.n(f, "{n} temporary file", "{n} temporary files") : ""].filter(s => s !== "").join(", "); } }
            }
            Column {
                y: words.y + words.height + Style.stepTight       // room for the ring of the one in focus
                width: Math.min(parent.width, Sizes.card); x: (parent.width - width) / 2
                Repeater { model: ScriptModel { values: place.here.slice(0, view.far.length > 1 ? 1 : 2); objectProp: "s" } delegate: AgentCard { required property var modelData; readonly property var it: view.people.find(o => o.s === modelData.s) ?? modelData; width: parent.width; small: true; store: view.store; agent: it; onOpened: view.opened(it.s) } }
            }
        }
    }
    // Narrow, or more than fit: the others by name.
    Row {
        id: others
        visible: view.narrow ? view.places.length > 1 : view.more > 0
        anchors { right: parent.right; rightMargin: Sizes.pad; top: view.narrow ? parent.top : undefined; bottom: view.narrow ? undefined : parent.bottom; topMargin: Style.stepItem }
        spacing: Style.stepTight
        Repeater { model: (view.narrow ? view.places.filter(r => r !== view.lead) : view.places.filter(r => r !== view.lead && !view.far.includes(r))).slice(0, 3)
            delegate: AppAction { required property string modelData; height: Sizes.act; width: pick.implicitWidth + Style.stepGroup * 2; accessibleName: Words.tr("Go to {project}", { project: view.nameOf(modelData) }); onClicked: view.chosen = modelData; readonly property bool asks: view.there(modelData).some(a => a.shown === "waiting"); Label { id: pick; anchors.centerIn: parent; text: view.nameOf(parent.modelData); font.pixelSize: Style.caption; color: parent.asks ? Theme.waitingText : Theme.foreground } } }
    }
    Column {
        visible: view.blind
        anchors.centerIn: parent; width: Math.min(parent.width - Sizes.pad * 2, Style.space(440)); spacing: Style.stepItem
        Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: Words.tr("The worlds cannot be drawn here"); font.pixelSize: Style.title; font.weight: Font.DemiBold }
        Centred { width: parent.width; font.weight: Font.Normal; dim: Style.textDim; text: Words.tr("Takumi's drawing engine is not built on this computer. The pages show the same work.") }
    }
}
