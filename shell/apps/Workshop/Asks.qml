// Who waits for you, over both views, so that nobody has to be looked for: the agent and its project, how long, the whole
// of what it asks, and the way to it. The one that has waited longest first; more than one, and a press goes to the next.
import QtQuick
import "../Look"
import "../Parts"

Rectangle {
    id: strip
    property var store: null
    property var people: []
    property var nameOf: r => ""
    readonly property var waiting: !store || store.past ? [] : people.filter(a => a.shown === "waiting").sort((a, b) => a.changed - b.changed)
    property string looked: ""               // the one stepped to
    readonly property int at: Math.max(0, waiting.findIndex(a => a.s === looked))
    readonly property var agent: waiting[at] ?? null
    readonly property var ask: agent && agent.know ? agent.know.ask : null
    readonly property string what: ask ? ask.what : ""
    readonly property real wait: agent ? Math.max(0, store.clock - (ask ? ask.t : agent.changed)) : 0
    visible: agent !== null
    height: visible ? words.height + Style.stepGroup * 2 : 0
    radius: Style.rowRadius
    color: Theme.withAlpha(Theme.waiting, Style.fillHover)
    border.width: Style.hairline; border.color: Theme.withAlpha(Theme.waiting, 0.4)

    Column {
        id: words
        anchors { left: parent.left; right: acts.left; top: parent.top; leftMargin: Style.stepBlock; rightMargin: Style.stepBlock; topMargin: Style.stepGroup }
        spacing: Style.stepTight
        Label {
            width: parent.width; elide: Text.ElideRight
            text: !strip.agent ? "" : [Words.tr("{name} waits for you", { name: strip.agent.name }), strip.nameOf(strip.agent.at), strip.store.ago(strip.wait)].filter(s => s !== "").join(" · ")
            font.pixelSize: Style.caption; font.weight: Font.DemiBold; font.features: { "tnum": 1 }
            color: Theme.waitingText
        }
        // Up to four lines of it, then it scrolls: a command is judged by its end as much as by its start.
        Scroller {
            id: scroll
            visible: strip.what !== ""
            width: parent.width; height: Math.min(question.implicitHeight, Math.ceil(line.height) * 4)
            foot: 0; ground: Qt.tint(Theme.background, strip.color)
            FontMetrics { id: line; font: question.font }
            Text {
                id: question
                width: scroll.width
                textFormat: Text.PlainText       // an agent's words, never markup
                text: strip.what; wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                font.family: Style.monoFamily; font.pixelSize: Style.caption
                color: Theme.foreground
                Accessible.role: Accessible.StaticText; Accessible.name: text
            }
        }
    }
    Row {
        id: acts
        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
        spacing: Style.stepTight
        TextAct { visible: strip.waiting.length > 1; anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Next, {at} of {n}", { at: strip.at + 1, n: strip.waiting.length })
            onClicked: strip.looked = strip.waiting[(strip.at + 1) % strip.waiting.length].s }
        TextAct { visible: strip.agent !== null && !!strip.agent.window; anchors.verticalCenter: parent.verticalCenter; text: Words.tr("Go to it"); strong: true; onClicked: strip.store.goTo(strip.agent) }
    }
}
