// What is left of each agent's own limits, under the worlds and the pages: its name, how much, and how that compares with
// the time. The line is what is left of the limit; the mark on it is what is left of its time, so a line that ends short
// of the mark is being used faster than it comes back. Then the same in words, all of them or the one that matters most. Only what an agent said itself, with its
// age when it is not of this minute. See docs/workshop.md, "Limits".
import QtQuick
import "../Look"
import "../Parts"

Grid {
    id: row
    property var store: null
    property bool all: true                  // room for every limit of an agent; else the one with the least left
    readonly property var said: store ? store.limits : []
    readonly property bool logos: said.some(a => Faces.agent(a.agent) !== "")
    // Side by side where each has room for its words, else one under the other.
    columns: width < Sizes.narrowBelow ? 1 : Math.max(1, said.length)
    columnSpacing: Style.stepRegion

    // An age or a stretch of time, as the rest of the desktop says it.
    function length(s) {
        if (s < 3600) return Words.tr("{n} min", { n: Math.max(1, Math.floor(s / 60)) });
        if (s < 86400) return Words.tr("{h} h {m} min", { h: Math.floor(s / 3600), m: Math.floor(s % 3600 / 60) });
        return Words.n(Math.floor(s / 86400), "{n} day", "{n} days");
    }

    Repeater {
        model: row.said.length
        delegate: Column {
            id: agent
            required property int index
            readonly property var a: row.said[index] ?? null
            readonly property var windows: !a ? [] : row.all ? a.windows : [a]
            width: (row.width - row.columnSpacing * (row.columns - 1)) / row.columns
            Repeater { model: agent.windows.length; delegate: Line {} }
        }
    }
    component Line: Item {
        id: one
        required property int index
        readonly property var a: row.said[parent?.index ?? 0] ?? null
        readonly property var l: parent?.windows[index] ?? null
        readonly property string figure: !l ? "" : l.state === "again" ? "–" : Words.percent(l.left)
        readonly property bool known: l !== null && l.state !== "again"
        readonly property real timeLeft: l && l.resets > 0 ? Math.max(0, Math.min(1, (l.resets - row.store.clock) / (l.minutes * 60))) : -1
        readonly property real age: l ? row.store.clock - (a?.at ?? 0) : 0
        readonly property string words: !l ? "" : [l.note, age >= 60 ? Words.tr("{time} ago", { time: row.length(age) }) : ""].filter(s => s).join(" · ")
        width: parent?.width ?? 0
        height: Style.space(24)
        Accessible.role: Accessible.StaticText
        Accessible.name: l ? (a?.name ?? "") + " " + figure + ": " + words : ""
        Row {
            id: head
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.stepItem
            // Its maker's own icon, where this computer has it. Room for it in every line as soon as one agent has one.
            Item {
                visible: row.logos
                anchors.verticalCenter: parent.verticalCenter
                width: Style.restLogo; height: width
                AppIcon { visible: one.index === 0 && source !== ""; source: Faces.agent(one.a?.agent ?? ""); name: one.a?.name ?? ""; size: parent.width }
            }
            Label { anchors.verticalCenter: parent.verticalCenter; width: Math.max(implicitWidth, Sizes.limitName); text: one.a?.name ?? ""; opacity: one.index === 0 ? 1 : 0; font.pixelSize: Style.caption; dim: Style.textDim }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.ceil(whole.advanceWidth); horizontalAlignment: Text.AlignRight
                text: one.figure
                font.pixelSize: Style.body; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
                TextMetrics { id: whole; text: Words.percent(100); font.family: Style.uiFamily; font.pixelSize: Style.body; font.weight: Font.DemiBold; font.features: { "tnum": 1 } }
            }
            Item {
                visible: one.known
                anchors.verticalCenter: parent.verticalCenter
                width: Sizes.limitWide; height: Style.space(12)
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: Sizes.stepHigh; radius: height / 2; color: Theme.tint(0.16) }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: one.known && one.l.left > 0
                    width: one.l ? Math.max(height, parent.width * one.l.left / 100) : 0; height: Sizes.stepHigh; radius: height / 2
                    color: Theme.tint(0.7)
                }
                Rectangle {
                    visible: one.timeLeft >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.round((parent.width - width) * one.timeLeft)
                    width: Style.stepHair; height: parent.height; radius: width / 2
                    color: Theme.foreground
                }
            }
        }
        Label {
            anchors { left: head.right; leftMargin: Style.stepItem; right: parent.right; verticalCenter: parent.verticalCenter }
            text: full.implicitWidth <= width ? one.words : one.l?.brief ?? ""
            Label { id: full; visible: false; text: one.words; font.pixelSize: Style.caption; font.weight: Font.Normal }
            elide: Text.ElideRight
            font.pixelSize: Style.caption; font.weight: Font.Normal; dim: Style.textDim
        }
    }
}
