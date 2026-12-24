// One agent's changes, the newest in front and the older ones behind and above it, each looking over the one before. A
// pile beside the middle one is turned a little and pressed to come forward.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"
import "Read.js" as Read

Item {
    id: pile
    property var store: null
    property var agent: null
    property bool middle: false
    property int side: 0                     // -1 on the left, 1 on the right
    property int most: Sizes.sheets
    property real big: 1
    property int high: Sizes.sheetHigh
    readonly property int sheetHigh: Math.min(high, height - Sizes.sheetTop)
    signal chosen()
    readonly property var k: agent ? agent.know : null
    readonly property string shown: agent ? agent.shown : "rest"
    // One page a file, its newest change: the same file ten times over says less than the four files before it.
    readonly property var sheets: {
        const out = [], seen = {};
        if (k) for (let i = k.files.length - 1; i >= 0 && out.length < most; i--) { const f = k.files[i]; if (seen[f.path]) continue; seen[f.path] = true; out.push({ id: f.path + "@" + f.t, change: f, far: out.length }); }
        return out;
    }
    transform: Rotation { origin.x: pile.width / 2; origin.y: pile.height / 2; axis { x: 0; y: 1; z: 0 } angle: Style.softwareDrawing ? 0 : -pile.side * Sizes.sideTurn; Behavior on angle { NumberAnimation { duration: Style.duration(Style.morph); easing.type: Easing.OutCubic } } }
    scale: middle ? 1 : 0.9
    Behavior on scale { NumberAnimation { duration: Style.duration(Style.morph); easing.type: Easing.OutCubic } }

    Repeater {
        model: ScriptModel { values: pile.sheets; objectProp: "id" }
        delegate: Paper {
            id: sheet
            required property var modelData
            readonly property int far: (pile.sheets.find(p => p.id === modelData.id) ?? modelData).far      // asked by name, as Pages does
            big: pile.big; store: pile.store; change: modelData.change; front: far === 0; shown: pile.shown
            owner: pile.agent ? pile.agent.name : ""; doing: words.under()
            shade: Math.min(0.85, far * 0.17 + (pile.middle ? 0 : 0.28)); still: far === 0 && pile.middle
            width: pile.width; height: pile.sheetHigh
            x: 0; z: 10 - far
            y: pile.height - height - far * Sizes.sheetStep * pile.big
            scale: 1 - far * Sizes.sheetBack
            transformOrigin: Item.Top
            Behavior on y { NumberAnimation { duration: Style.duration(Style.morph); easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: Style.duration(Style.morph); easing.type: Easing.OutCubic } }
        }
    }
    AgentCard { id: words; visible: false; store: pile.store; agent: pile.agent; small: false }    // it knows how to say what an agent does
    Rectangle {
        visible: pile.sheets.length === 0
        width: pile.width; height: pile.sheetHigh; y: pile.height - height
        radius: Style.coreOpenRadius - Style.stepItem; color: Theme.surface; border { width: Style.hairline; color: Theme.tint(Style.lineHair) }
        Column {
            anchors.centerIn: parent; width: parent.width - Style.stepBlock * 2; spacing: Style.stepTight
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: pile.agent ? pile.agent.name : ""; font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
            Activity {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width, Style.space(260))
                session: pile.agent?.observed && pile.sheetHigh >= Style.space(230) ? pile.agent.s : ""
                store: pile.store
            }
            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideMiddle; text: words.headline(); font.pixelSize: Style.body; font.weight: Font.Normal; dim: Style.textDim }
        }
    }
    Pressable {
        visible: !pile.middle
        width: pile.width; height: pile.sheetHigh; y: pile.height - height
        z: 20; keyboard: true; radius: Style.coreOpenRadius - Style.stepItem
        accessibleName: pile.agent ? pile.agent.name + ", " + words.headline() : ""
        color: hovered ? Theme.tint(Style.fillHover) : "transparent"
        onClicked: pile.chosen()
    }
}
