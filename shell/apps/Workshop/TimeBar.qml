// The time under both views: every change a mark as tall as it is large, a run that failed in red, the time an agent
// waited for you in amber. The last minutes are wide and the hours before them close together. Drawn along, or with the
// arrow keys, everything above goes back to that moment; the end, or Esc, is now again.
import QtQuick
import "../Look"
import "../Parts"
import "Read.js" as Read

Item {
    id: bar
    property var store: null
    property string only: ""                 // one agent's, on its pages
    readonly property real first: { store.beat; let f = store.clock; for (const s in store.records) if (only === "" || s === only) { const e = store.records[s]; if (e.length) f = Math.min(f, e[0].t); } return f; }
    readonly property int whole: Read.span(first, store.clock)
    readonly property real base: Sizes.barTop + Sizes.barTall
    readonly property real at: Read.toX(store.clock - store.t, whole, width)
    property real radius: Style.slotRadius
    height: Sizes.bar
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: store.past ? Words.tr("As it was at {time}", { time: store.when(store.view) }) : Words.tr("Now")
    FocusRing {}
    function step(by) {
        const t = Read.step(store.records, only, store.t, by);
        store.view = t === null ? 0 : t + 0.01;
    }
    Keys.onLeftPressed: step(-1)
    Keys.onRightPressed: step(1)
    Keys.onPressed: event => { if (event.key === Qt.Key_End) { store.view = 0; event.accepted = true; } }

    Canvas {
        id: marks
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        // Again when something happened, and now and then as time goes by.
        readonly property string turn: [bar.store.beat, bar.only, bar.whole, Math.floor(bar.store.clock / 5), Theme.revision, bar.store.past ? Math.round(bar.at) : -1].join()
        onTurnChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"), s = bar.store, now = s.clock;
            g.reset(); g.clearRect(0, 0, width, height);
            g.fillStyle = Theme.tint(0.14); g.fillRect(0, bar.base, width, Style.hairline);
            const x = t => Read.toX(now - t, bar.whole, width - Sizes.barMark);
            for (const key in s.records) {
                if (bar.only !== "" && key !== bar.only) continue;
                const evs = s.records[key];
                for (let i = 0; i < evs.length; i++) {
                    const e = evs[i], then = s.past && e.t > s.view ? 0.3 : 1;
                    if (now - e.t > bar.whole) continue;
                    if (e.k === "file") {
                        const h = Math.min(Sizes.barTall, Style.space(5) + Math.sqrt(Read.size(e)) * Style.space(3));
                        g.fillStyle = !s.past && now - e.t < 9 ? Theme.accentTint(1) : Theme.tint(0.7 * then);
                        g.fillRect(x(e.t), bar.base - h, Sizes.barMark, h);
                    } else if (e.k === "run" && e.state === "bad") {
                        g.fillStyle = Theme.withAlpha(Theme.danger, then);
                        g.fillRect(x(e.t), bar.base - Sizes.barTall, Sizes.barMark, Sizes.barTall);
                    } else if (e.k === "ask" && !(evs[i + 1] && evs[i + 1].k === "ask")) {
                        const a = s.agent(key), end = evs[i + 1] ? evs[i + 1].t : a && a.state === "waiting" && !a.over ? now : e.t;
                        g.fillStyle = Theme.withAlpha(Theme.waiting, then);
                        g.fillRect(x(e.t), bar.base - Style.stepHair, Math.max(Sizes.barMark, x(end) - x(e.t)), Style.stepTight);
                    }
                }
            }
        }
    }
    // When: a few marks, not one more than there is room for, and none under the moment shown.
    Repeater {
        model: Read.ticks(bar.whole)
        delegate: Label {
            required property int modelData
            required property int index
            readonly property real place: Read.toX(modelData, bar.whole, bar.width)
            x: Math.max(0, Math.min(bar.width - width, place - width / 2)); y: bar.base + Style.stepTight
            visible: Math.abs(x + width / 2 - here.x - here.width / 2) > (here.width + width) / 2 + Style.stepTight && !(index === 0 && bar.width < Sizes.narrowBelow)
            text: modelData < 3600 ? Words.tr("{n} min", { n: modelData / 60 }) : Words.tr("{n} h", { n: modelData / 3600 })
            font.pixelSize: Style.micro; font.weight: Font.Normal; dim: Style.textFaint
        }
    }
    Rectangle { x: Math.min(bar.width - width, Math.max(0, bar.at - width / 2)); y: 0; width: Style.stepHair; height: bar.base + Style.hairline; color: Theme.accent }
    Rectangle {
        id: here
        x: Math.max(0, Math.min(bar.width - width, bar.at - width / 2)); y: bar.base + Style.stepHair
        width: hereText.implicitWidth + (bar.store.past ? Style.stepItem * 2 : 0); height: hereText.implicitHeight + Style.stepHair * 2; radius: Style.stepSnug
        color: bar.store.past ? Theme.accent : "transparent"
        Label { id: hereText; anchors.centerIn: parent; text: bar.store.past ? bar.store.when(bar.store.view) : Words.tr("now"); font.pixelSize: Style.micro; font.weight: Font.DemiBold; color: bar.store.past ? Theme.accentInk : Theme.accentText }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.SizeHorCursor
        function go(x) { const ago = Read.toAgo(x, bar.whole, bar.width); bar.store.view = x > bar.width - Style.stepItem ? 0 : bar.store.clock - ago; }
        onPressed: mouse => { bar.forceActiveFocus(Qt.MouseFocusReason); go(mouse.x); }
        onPositionChanged: mouse => { if (pressed) go(mouse.x); }
    }
}
