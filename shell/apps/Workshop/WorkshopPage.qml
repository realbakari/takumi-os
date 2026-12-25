// The Workshop's page: Worlds or Pages over the time bar. Esc comes back a step: from the past to now, from the pages to
// the worlds. The arrows go from change to change; what is above goes back with them. With Shift they turn the world. See docs/workshop.md.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"
import "Read.js" as Read

FocusScope {
    id: page
    property var store: null
    property string view: worlds.blind ? "pages" : "worlds"
    property string chosen: ""
    readonly property bool history: { if (!store) return false; store.beat; return Object.keys(store.records).some(s => store.records[s].length); }
    readonly property bool empty: store === null || (store.agents.length === 0 && !history)
    readonly property var people: worlds.people
    readonly property string root: view === "pages" && pages.agent ? pages.agent.at : worlds.lead
    readonly property var clearable: store ? store.outside.filter(o => o.kind === "temp" && !o.used && o.how !== "unknown") : []
    onRootChanged: if (store) store.askMoment(root)
    Connections { target: page.store; function onViewChanged() { page.store.askMoment(page.root); } }

    // The whole of it in one line, in the window's bar.
    function said() {
        if (!store) return "";
        if (store.failed) return Words.tr("The agents cannot be read");
        if (store.said !== "") return store.said;
        if (!store.loaded) return Words.tr("Looking for agents");
        store.beat;
        const files = new Set();
        for (const s in store.records) for (const e of store.records[s]) if (e.k === "file" && e.t <= store.t) files.add(e.path);
        const changed = files.size ? Words.n(files.size, "{n} file changed", "{n} files changed") : "";
        if (store.past) return [Words.tr("As it was at {time}", { time: store.when(store.view) }), changed].filter(s => s !== "").join(" · ");
        if (empty) return Words.tr("No agent is at work");
        if (store.stopped) return Words.tr("Every agent is stopped until you say so");
        const on = people.filter(a => a.shown === "working" || a.shown === "failed").length, wait = people.filter(a => a.shown === "waiting").length;
        const running = people.filter(a => a.shown === "running").length;
        return [running ? Words.tr("Agents running now") + " · " + Words.figure(running) : "", wait ? Words.n(wait, "{n} waits for you", "{n} wait for you") : "", on ? Words.n(on, "{n} agent at work", "{n} agents at work") : wait || running ? "" : Words.tr("No agent is at work"), changed].filter(s => s !== "").join(" · ");
    }
    function open(s) { chosen = s; view = "pages"; }
    function turn(dx, dy) { if (view === "worlds") worlds.turn(dx, dy); }
    property alias told: worlds.told
    focus: true
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            if (worlds.told !== "" && view === "worlds") worlds.told = "";
            else if (store.past) store.view = 0;
            else if (view === "pages" && !worlds.blind) view = "worlds";
            else return;
        } else if ((event.modifiers & Qt.ShiftModifier) && [Qt.Key_Left, Qt.Key_Right, Qt.Key_Up, Qt.Key_Down].includes(event.key)) turn(event.key === Qt.Key_Left ? -Sizes.nudge : event.key === Qt.Key_Right ? Sizes.nudge : 0, event.key === Qt.Key_Up ? -Sizes.nudge : event.key === Qt.Key_Down ? Sizes.nudge : 0);
        else if (event.key === Qt.Key_Left) bar.step(-1);
        else if (event.key === Qt.Key_Right) bar.step(1);
        else if (event.key === Qt.Key_End) store.view = 0;
        else if (event.key === Qt.Key_Up && view === "pages") pages.step(-1);
        else if (event.key === Qt.Key_Down && view === "pages") pages.step(1);
        else if (event.key === Qt.Key_1 && (event.modifiers & Qt.ControlModifier)) view = "worlds";
        else if (event.key === Qt.Key_2 && (event.modifiers & Qt.ControlModifier)) view = "pages";
        else return;
        event.accepted = true;
    }

    property Component barActions: Component {
        Row {
            spacing: Style.stepTight
            TextAct { visible: page.store.way !== null; anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Undo"); strong: true; enabled: page.store.busy === ""; onClicked: page.store.undoLast() }
            TextAct { visible: page.store.past; anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Back to now"); onClicked: page.store.view = 0 }
            TextAct { visible: page.store.past && page.store.moment !== null; anchors.verticalCenter: parent.verticalCenter; strong: true; enabled: page.store.busy === ""
                text: !page.store.moment ? "" : page.store.momentIsHere ? Words.n(page.store.moment.files, "Put {n} file back to here", "Put {n} files back to here")
                    : Words.n(page.store.moment.files, "Put {n} file back to {time}", "Put {n} files back to {time}", { time: page.store.when(page.store.moment.t) }); onClicked: page.store.putBack() }
            TextAct { visible: !page.store.past && page.clearable.length > 0 && page.store.way === null && page.width >= Sizes.narrowBelow; anchors.verticalCenter: parent.verticalCenter; enabled: page.store.busy === ""
                text: Words.n(page.clearable.length, "Clear {n} temporary file", "Clear {n} temporary files"); onClicked: page.store.clear(page.clearable) }
            TextAct { visible: !page.store.past && (page.store.stopped || page.people.some(a => !a.over && a.shown !== "rest")); anchors.verticalCenter: parent.verticalCenter; enabled: page.store.busy === ""
                text: page.store.stopped ? Words.tr("Let them go on") : Words.tr("Stop all"); strong: page.store.stopped; onClicked: page.store.stopAll() }
            Item { width: Style.stepItem; height: 1 }
            TextAct { visible: !page.empty; anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Worlds"); on: page.view === "worlds"; onClicked: page.view = "worlds" }
            TextAct { visible: !page.empty; anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Pages"); on: page.view === "pages"; onClicked: page.view = "pages" }
        }
    }
    Asks {
        id: asks
        store: page.store; people: page.people; nameOf: r => worlds.nameOf(r)
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Sizes.pad; rightMargin: Sizes.pad; topMargin: visible ? Style.stepItem : 0 }
    }
    Item {
        anchors { left: parent.left; right: parent.right; top: asks.bottom; bottom: limits.visible ? limits.top : bar.visible ? bar.top : parent.bottom; bottomMargin: Style.stepItem }
        Worlds {
            id: worlds
            anchors.fill: parent
            store: page.store
            enabled: page.view === "worlds" && !page.empty
            visible: opacity > 0; opacity: enabled ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.swap } }
            onOpened: s => page.open(s)
        }
        Pages {
            id: pages
            anchors.fill: parent
            store: page.store; people: page.people
            // Nobody chosen yet: whoever is on the world you were looking at.
            chosen: page.people.some(a => a.s === page.chosen) ? page.chosen : (page.people.find(a => a.at === worlds.lead && !a.over) ?? { s: "" }).s
            nameOf: r => worlds.nameOf(r)
            enabled: page.view === "pages" && !page.empty
            visible: opacity > 0; opacity: enabled ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.swap } }
            onOpened: s => page.chosen = s
        }
        Quiet { anchors.fill: parent; visible: page.empty && page.store !== null && !page.store.failed; store: page.store }
        ReadFailed { visible: page.store !== null && page.store.failed && page.empty; anchors.centerIn: parent; title: Words.tr("The agents cannot be read"); why: page.store ? page.store.failedWhy : ""; onRetry: page.store.again() }
    }
    // What the agents have left, now: it says nothing of a moment gone back to.
    Limits {
        id: limits
        all: page.height >= Sizes.limitsAll
        visible: page.store !== null && !page.store.past && page.store.limits.length > 0
        store: page.store
        anchors { left: parent.left; right: parent.right; bottom: bar.visible ? bar.top : parent.bottom; leftMargin: Sizes.pad; rightMargin: Sizes.pad; bottomMargin: Style.stepItem }
    }
    TimeBar {
        id: bar
        visible: page.history
        store: page.store
        only: page.view === "pages" && pages.agent ? pages.agent.s : ""
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Sizes.pad; rightMargin: Sizes.pad; bottomMargin: Style.stepTight }
    }
}
