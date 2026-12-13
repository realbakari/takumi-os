// When things here changed, along the foot of the window: one scale from now (left) back five years (right), the
// spans people count in marked on it (an hour, a day, a week, a month, a year), and each item a tick where it
// last changed. Where many changed together the ticks pile into a darker band, so a folder's busy days show
// at a glance. What is chosen stands taller in the accent, and the item under the keys is named on a leader.
// Pressing on the scale chooses the item nearest. Older than five years is at the right end.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: ages
    property var store: null
    readonly property var marks: [
        { at: 3600, words: Words.tr("1 h") }, { at: 86400, words: Words.tr("1 d") }, { at: 604800, words: Words.tr("1 wk") },
        { at: 2592000, words: Words.tr("1 mo") }, { at: 31536000, words: Words.tr("1 yr") }]
    readonly property int axisY: Sizes.tickChosen + Style.stepGroup
    readonly property int axisLeft: Style.stepGroup
    readonly property int span: width - Style.stepGroup * 2
    function xOf(t) { return ages.axisLeft + Math.round(ages.span * ages.store.ageAt(t)); }
    function xOfSeconds(s) { return ages.axisLeft + Math.round(ages.span * Math.log(s / Sizes.ageFrom) / Math.log(Sizes.ageTo / Sizes.ageFrom)); }

    // The spans' names never touch: from the left, a name is said only where it clears the one before it and
    // "older" at the end, with a step between; one with no room keeps its tick and loses its name.
    FontMetrics { id: ageWords; font.family: Style.monoFamily; font.pixelSize: Style.micro; font.weight: Font.Medium }
    readonly property bool olderSaid: span >= ageWords.advanceWidth(Words.tr("now")) + ageWords.advanceWidth(Words.tr("older")) + Style.stepItem
    readonly property var said: {
        let right = axisLeft + ageWords.advanceWidth(Words.tr("now")) + Style.stepItem;
        const end = axisLeft + span - (olderSaid ? ageWords.advanceWidth(Words.tr("older")) + Style.stepItem : 0);
        const out = [];
        for (const m of marks) {
            const half = ageWords.advanceWidth(m.words) / 2, x = xOfSeconds(m.at);
            const fits = x - half >= right && x + half <= end;
            out.push(fits);
            if (fits) right = x + half + Style.stepItem;
        }
        return out;
    }

    // The scale itself: a hairline, the spans, and their names under it.
    Rectangle { x: ages.axisLeft; y: ages.axisY; width: ages.span; height: Style.hairline; color: Theme.tint(Style.lineHair) }
    Repeater {
        model: ages.marks
        Item {
            required property var modelData
            required property int index
            x: ages.xOfSeconds(modelData.at)
            y: ages.axisY
            Rectangle { width: Style.hairline; height: Style.stepTight; color: Theme.tint(Style.lineHair * 2) }
            Label {
                x: -width / 2
                y: Style.stepSnug
                visible: ages.said[parent.index] === true
                text: parent.modelData.words
                font.family: Style.monoFamily
                font.pixelSize: Style.micro
                dim: Style.textFaint
            }
        }
    }
    Label { x: ages.axisLeft; y: ages.axisY + Style.stepSnug; text: Words.tr("now"); font.family: Style.monoFamily; font.pixelSize: Style.micro; dim: Style.textFaint }
    Label { x: ages.axisLeft + ages.span - width; y: ages.axisY + Style.stepSnug; visible: ages.olderSaid; text: Words.tr("older"); font.family: Style.monoFamily; font.pixelSize: Style.micro; dim: Style.textFaint }

    // Every item, a tick. Drawn at once, as many as the folder holds.
    Canvas {
        id: ticks
        width: parent.width
        height: ages.axisY
        renderStrategy: Canvas.Cooperative
        property var items: ages.store ? ages.store.view : []
        property var chosen: ages.store ? ages.store.chosen : ({})
        property int palette: Theme.revision
        onPaletteChanged: requestPaint()
        property int clock: ages.store ? ages.store.clock : 0
        onItemsChanged: requestPaint()
        onChosenChanged: requestPaint()
        onClockChanged: requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const ink = Theme.foreground, acc = Theme.accent;
            c.fillStyle = Qt.rgba(ink.r, ink.g, ink.b, Style.lineHair * 2);
            const tw = Style.hairline, low = Sizes.tick, high = Sizes.tickChosen;
            for (const i of items) {
                if (chosen[i.name]) continue;
                c.fillRect(ages.xOf(i.modified), ages.axisY - low, tw, low);
            }
            c.fillStyle = acc;
            for (const i of items) if (chosen[i.name]) c.fillRect(ages.xOf(i.modified), ages.axisY - high, tw * 2, high);
        }
    }

    // A horizon marker joins the focused name to its date, even when
    // the selection contains several files with nearby timestamps.
    Rectangle {
        visible: named.visible
        width: Style.stepItem
        height: width
        x: named.x - width / 2
        y: ages.axisY - height / 2
        radius: width / 2
        color: Theme.accent
        border.width: Style.hairline
        border.color: Theme.background
    }
    // The item under the keys, named on a leader from its tick.
    Item {
        id: named
        readonly property var item: ages.store ? ages.store.currentItem : null
        visible: item !== null
        x: item ? ages.xOf(item.modified) : 0
        Label {
            id: namedWords
            readonly property bool flip: named.x + width + Style.stepItem > ages.width - Style.stepGroup
            x: flip ? -width - Style.stepSnug : Style.stepSnug
            y: Style.stepTight
            text: named.item ? named.item.name + "  " + ages.store.when(named.item.modified) : ""
            font.pixelSize: Style.caption
            dim: Style.textDim
            elide: Text.ElideMiddle
            width: Math.min(implicitWidth, ages.span / 2)
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: m => {
            const v = ages.store.view;
            let best = -1, gap = Infinity;
            for (let k = 0; k < v.length; k++) { const d = Math.abs(ages.xOf(v[k].modified) - m.x); if (d < gap) { gap = d; best = k; } }
            if (best >= 0) ages.store.moveTo(best, false);
        }
    }
}
