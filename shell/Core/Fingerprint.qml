// A fingertip drawn in the shell's stroke (round caps, one weight), lit ridge by ridge as a finger is taken: the
// Core's drawing for a conversation's "progress <n> <of> <words>" line (lib/core.sh, takumi security fingerprint
// on). The ridges are Takumi's own: ovals open at the bottom where the finger meets the hand, their openings
// staggered, the innermost a small loop, the core a little above the middle. One ridge per touch the reader needs
// (five to twelve; eight when it does not say), lit in the accent from the core outward; the rest at the Wi-Fi
// mark's unlit grey. A touch that did not count shakes it once (not with reduced motion), never in red: nothing
// failed. Finished, every ridge is lit and the count gives way to the verb that tries it. See docs/shell.md.
import QtQuick
import QtQuick.Shapes
import "../Look"
import "../Parts"

Item {
    id: tip
    property int taken: 0          // tries counted
    property int needed: 0         // tries the reader needs, 0 when it does not say
    property int misses: 0         // tries that did not count; each new one shakes the drawing
    property bool finished: false
    signal tried()

    readonly property int side: Style.space(112)
    readonly property int ridges: needed >= 5 && needed <= 12 ? needed : needed > 12 ? 12 : needed > 0 ? 5 : 8
    readonly property int lit: finished ? ridges
        : needed > 0 ? Math.min(ridges, Math.round(taken * ridges / needed)) : Math.min(taken, ridges - 1)
    width: Math.max(side, tryIt.width)
    height: side + Style.stepGroup + tryIt.height

    Accessible.role: Accessible.Graphic
    Accessible.name: finished ? Words.tr("Fingerprint saved") : needed > 0 ? Words.tr("Fingerprint, {n} of {needed} touches", { n: taken, needed: needed })
                                                         : Words.n(taken, "Fingerprint, {n} touch", "Fingerprint, {n} touches")

    // Ridge i of n as an SVG arc in a 100 grid scaled by k: an oval round (50, 52), open at the bottom.
    function ridge(i, n, k) {
        const t = n > 1 ? i / (n - 1) : 1;
        const rx = 7 + t * 36, ry = rx * 1.2 + 2;
        const cx = 50 + (i % 2 ? 1.2 : -1.2) * (1 - t), cy = 52 - (1 - t) * 6;
        // The opening: wide for the innermost loop and the two outermost, which only cross the top of the tip.
        const gap = i === 0 ? 150 : i === n - 1 ? 140 : i === n - 2 ? 104 : 58 + (i % 3) * 6;
        const mid = 90 + (i % 2 ? 1 : -1) * (5 + i * 1.5);
        const a0 = (mid + gap / 2) * Math.PI / 180, a1 = (mid - gap / 2 + 360) * Math.PI / 180;
        const p = a => ((cx + rx * Math.cos(a)) * k).toFixed(2) + " " + ((cy + ry * Math.sin(a)) * k).toFixed(2);
        return "M" + p(a0) + " A" + (rx * k).toFixed(2) + " " + (ry * k).toFixed(2) + " 0 1 1 " + p(a1);
    }

    Item {
        id: drawing
        width: tip.side; height: tip.side
        anchors.horizontalCenter: parent.horizontalCenter
        transform: Translate { id: nudge }
        Repeater {
            model: tip.ridges
            delegate: Shape {
                id: line
                required property int index
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: line.index < tip.lit ? Theme.accent : Theme.tint(Style.signalOff)
                    strokeWidth: Style.spaceReal(1.6)
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    // Lighting is a change of colour: it stays with reduced motion.
                    Behavior on strokeColor { ColorAnimation { duration: Style.gentle(220) } }
                    PathSvg { path: tip.ridge(line.index, tip.ridges, tip.side / 100) }
                }
            }
        }
    }

    onMissesChanged: if (misses > 0 && !Style.reduceMotion) shake.restart()
    SequentialAnimation {
        id: shake
        NumberAnimation { target: nudge; property: "x"; to: -6; duration: 50 }
        NumberAnimation { target: nudge; property: "x"; to: 6; duration: 70 }
        NumberAnimation { target: nudge; property: "x"; to: -4; duration: 60 }
        NumberAnimation { target: nudge; property: "x"; to: 0; duration: 50 }
    }

    // Under the drawing: how many touches so far, then, once saved, the verb that tries it on the Lock.
    Row {
        visible: !tip.finished && tip.needed > 0
        anchors { horizontalCenter: parent.horizontalCenter; top: drawing.bottom; topMargin: Style.stepGroup }
        spacing: Style.stepTight
        Label { text: String(tip.taken); font.pixelSize: Style.caption }
        Label { text: Words.tr("of {n}", { n: tip.needed }); font.pixelSize: Style.caption; dim: Style.textFaint }
    }
    Pressable {
        id: tryIt
        visible: tip.finished
        anchors { horizontalCenter: parent.horizontalCenter; top: drawing.bottom; topMargin: Style.stepGroup }
        width: tryLabel.implicitWidth + Style.space(24); height: Style.space(30); radius: height / 2
        raised: true; accessibleName: tryLabel.text
        color: pressed ? Theme.accentTint(Style.fillPressed) : hovered ? Theme.accentTint(Style.fillTileOn + Style.fillHover) : Theme.accentTint(Style.fillTileOn)
        onClicked: tip.tried()
        Label { id: tryLabel; anchors.centerIn: parent; text: Words.tr("Lock and try it"); font.pixelSize: Style.caption; color: Theme.accent; elide: Text.ElideNone }
    }
}
