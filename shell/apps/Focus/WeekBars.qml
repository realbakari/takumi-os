// This week, Monday to Sunday: a calm row of bars, minutes over each, today's bar in the accent and its day in
// full ink. The total heads it. A bar grows when a session adds to it, the one movement here; with Reduce Motion
// it is simply there. A week with nothing in it is one line saying what will come, not seven empty bars.
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: bars
    property var store: null                 // FocusModel
    readonly property var days: store ? (store.week.days ?? []) : []
    readonly property real most: Math.max(60, ...days.map(d => d.minutes))
    readonly property int cell: days.length ? Math.floor(width / days.length) : 0
    readonly property bool empty: !store || !(store.week.total > 0)
    // Where the longest day's minutes are wider than a day's column (a narrow window), every day puts its hours
    // over its minutes, and the row grows by that line, so no figure reaches its neighbour's.
    readonly property bool stacked: !empty && probe.implicitWidth > cell - Style.stepTight
    spacing: Style.stepGroup

    Amount {
        id: probe
        visible: false
        parts: bars.store && !bars.empty ? bars.store.parts(bars.most * 60) : []
        size: Style.micro
        unitSize: Style.micro
    }

    Item {
        width: parent.width
        height: Math.max(total.implicitHeight, weekWord.implicitHeight, bars.empty ? promise.implicitHeight : 0)
        Label {
            id: weekWord
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: implicitWidth
            micro: true
            text: Words.tr("This week")
        }
        Amount {
            id: total
            anchors.right: parent.right
            visible: !bars.empty
            parts: bars.store ? bars.store.parts(bars.store.week.total * 60) : []
            size: Style.subtitle
        }
        Label {
            id: promise
            anchors.left: weekWord.right
            anchors.leftMargin: Style.stepBlock
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: bars.empty
            horizontalAlignment: Text.AlignRight
            wrapMode: Text.Wrap
            text: Words.tr("Each session you finish adds to its day here")
            font.pixelSize: Style.caption
            dim: Style.textDim
        }
    }

    Row {
        width: parent.width
        visible: !bars.empty
        Repeater {
            model: bars.days
            delegate: Item {
                required property var modelData
                width: bars.cell
                height: Sizes.barArea + Style.space(40) + (bars.stacked ? probe.implicitHeight : 0)
                Accessible.role: Accessible.StaticText
                Accessible.name: (modelData.today ? Words.tr("{day}, {length}, today", { day: Words.tr(modelData.name), length: modelData.minutes > 0 ? bars.store.minutesWords(modelData.minutes) : Words.tr("nothing") })
                    : Words.tr("{day}, {length}", { day: Words.tr(modelData.name), length: modelData.minutes > 0 ? bars.store.minutesWords(modelData.minutes) : Words.tr("nothing") }))

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: bar.top
                    anchors.bottomMargin: Style.space(4)
                    visible: modelData.minutes > 0
                    readonly property var all: bars.store.parts(modelData.minutes * 60)
                    readonly property bool today: modelData.today
                    Repeater {
                        model: bars.stacked ? parent.all.map(p => [p]) : [parent.all]
                        Amount {
                            required property var modelData
                            anchors.horizontalCenter: parent.horizontalCenter
                            parts: modelData
                            size: Style.micro
                            unitSize: Style.micro
                            light: parent.today ? 1 : Style.textDim
                        }
                    }
                }
                Rectangle {
                    id: bar
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: dayName.top
                    anchors.bottomMargin: Style.space(6)
                    width: Sizes.barWidth
                    height: modelData.minutes > 0 ? Math.max(Sizes.barRadius * 2, Math.round(modelData.minutes / bars.most * Sizes.barArea)) : Sizes.barStub
                    radius: modelData.minutes > 0 ? Sizes.barRadius : 1
                    color: modelData.today && modelData.minutes > 0 ? Theme.accent
                         : Theme.tint(modelData.minutes > 0 ? Sizes.barRest : Sizes.barNone)
                    Behavior on height { NumberAnimation { duration: Style.fold; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
                }
                Label {
                    id: dayName
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    text: Words.tr(modelData.name)
                    font.pixelSize: Style.micro
                    dim: modelData.today ? 1 : Style.textMicro
                    font.weight: modelData.today ? Font.DemiBold : Font.Medium
                }
            }
        }
    }
}
