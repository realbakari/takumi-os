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
    spacing: Style.stepGroup

    Item {
        width: parent.width
        height: Math.max(total.implicitHeight, weekWord.implicitHeight)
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
            anchors.left: weekWord.right
            anchors.leftMargin: Style.stepItem
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            visible: bars.empty
            horizontalAlignment: Text.AlignRight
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
                height: Sizes.barArea + Style.space(40)
                Accessible.role: Accessible.StaticText
                Accessible.name: (modelData.today ? Words.tr("{day}, {length}, today", { day: Words.tr(modelData.name), length: modelData.minutes > 0 ? bars.store.minutesWords(modelData.minutes) : Words.tr("nothing") })
                    : Words.tr("{day}, {length}", { day: Words.tr(modelData.name), length: modelData.minutes > 0 ? bars.store.minutesWords(modelData.minutes) : Words.tr("nothing") }))

                Amount {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: bar.top
                    anchors.bottomMargin: Style.space(4)
                    visible: modelData.minutes > 0
                    parts: bars.store.parts(modelData.minutes * 60)
                    size: Style.caption
                    unitSize: Style.caption
                    light: modelData.today ? 1 : Style.textDim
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
                    font.pixelSize: Style.caption
                    dim: modelData.today ? 1 : Style.textMicro
                    font.weight: modelData.today ? Font.DemiBold : Font.Medium
                }
            }
        }
    }
}
