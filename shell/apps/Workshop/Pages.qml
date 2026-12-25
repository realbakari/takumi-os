// The changes themselves: one agent's in the middle, the ones before and after it to either side, and under them what it
// was asked, its steps, what it ran and left. On a big screen the pages are larger and more of them lie behind.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: view
    property var store: null
    property var people: []
    property string chosen: ""
    property var nameOf: r => ""             // a project, by its folder
    // Two of the same kind are told apart by their project.
    function called(a) { return order.filter(o => o.name === a.name).length > 1 ? a.name + " · " + nameOf(a.at) : a.name; }
    signal opened(string s)
    readonly property var order: { const live = people.filter(a => !a.over), done = people.filter(a => a.over); return live.concat(done); }
    readonly property int at: Math.max(0, order.findIndex(a => a.s === chosen))
    readonly property var agent: order[at] ?? null
    readonly property bool narrow: width < Sizes.narrowBelow
    readonly property real big: width >= Sizes.wideAbove && height >= Style.space(1000) ? Sizes.pageBig : 1
    readonly property real grow: Math.max(0.72, Math.min(1.7, height / Style.space(560), width / Style.space(1200)))
    readonly property real pageWide: Math.min(width - Sizes.pad * 2, Sizes.sheetWide * grow)
    readonly property real sideWide: Math.min(pageWide, ((width - pageWide) / 2 - Style.stepBlock - Sizes.pad) / 0.9)
    function step(by) { if (order.length) view.opened(order[(at + by + order.length) % order.length].s); }
    // The agent before, this one, the one after: nobody is on both sides.
    readonly property var piles: {
        const n = order.length, out = [];
        if (!n) return out;
        out.push({ s: order[at].s, side: 0 });
        if (!narrow && n > 1) out.push({ s: order[(at + 1) % n].s, side: 1 });
        if (!narrow && n > 2) out.push({ s: order[(at - 1 + n) % n].s, side: -1 });
        return out;
    }
    readonly property int high: Sizes.sheetHigh * (big > 1 ? 1.75 : 1)            // room for every line of a change there
    readonly property int stage: Math.min(height - Sizes.details * big - (names.visible && narrow ? names.height + Style.stepItem : 0), Sizes.sheetTop + high + Sizes.sheetStep * big * (most - 1))
    // What a tall window has over is shared: some of it above the pages.
    readonly property int above: names.visible && narrow ? names.height + Style.stepItem : big > 1 ? Math.max(0, (height - stage - Sizes.details * big - Style.stepRegionWide) * 0.5) : 0
    readonly property int most: height > Style.space(900) ? 6 : height > Style.space(520) ? Sizes.sheets : 2

    Repeater {
        model: ScriptModel { values: view.piles; objectProp: "s" }
        delegate: Pile {
            required property var modelData
            // Asked by name: a list keeps an entry that moves as it was, whatever else changed in it.
            store: view.store; agent: view.people.find(a => a.s === modelData.s) ?? null
            side: (view.piles.find(p => p.s === modelData.s) ?? modelData).side; middle: side === 0; most: view.most; big: view.big; high: view.high
            z: middle ? 2 : 1
            // The ones beside it keep clear of the window's edge; shrunk to nine tenths, they are given that much more.
            width: middle ? view.pageWide : view.sideWide; height: view.stage - Style.stepGroup
            x: (view.width - width) / 2 + side * (view.pageWide / 2 + Style.stepBlock + view.sideWide * 0.45)
            y: view.above + Style.stepGroup
            Behavior on x { NumberAnimation { duration: Style.duration(Style.morph); easing.type: Easing.OutCubic } }
            onChosen: view.opened(modelData.s)
        }
    }
    // Everyone by name, when more than three, or one at a time.
    Row {
        id: names
        visible: view.order.length > (view.narrow ? 1 : 3)
        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: Style.stepTight }
        spacing: Style.stepTight; z: 3
        Repeater { model: ScriptModel { values: view.order.slice(0, 8); objectProp: "s" } delegate: Pressable {
            required property var modelData
            readonly property var it: view.order.find(a => a.s === modelData.s) ?? modelData
            readonly property bool on: view.agent && modelData.s === view.agent.s
            keyboard: true; selected: on; radius: Style.buttonRadius
            width: Math.min(Style.space(220), (view.width - Sizes.pad * 2) / Math.min(8, view.order.length) - Style.stepTight, one.implicitWidth + Style.stepGroup * 2); height: Sizes.act; accessibleName: view.called(it)
            onClicked: view.opened(modelData.s)
            Label { id: one; anchors { fill: parent; leftMargin: Style.stepGroup; rightMargin: Style.stepGroup } horizontalAlignment: Text.AlignHCenter; text: view.called(parent.it); font.pixelSize: Style.caption; color: parent.it.shown === "waiting" ? Theme.waitingText : Theme.foreground; dim: parent.on ? 1 : Style.textDim; elide: Text.ElideMiddle }
        } }
    }
    Details {
        store: view.store; agent: view.agent; big: view.big
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; top: parent.top; leftMargin: Sizes.pad; rightMargin: Sizes.pad; topMargin: view.above + view.stage + Style.stepRegion }
    }
}
