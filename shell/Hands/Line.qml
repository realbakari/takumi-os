// The line that shows what Hands does next (docs/hands.md, "What it shows you"). It leaves your words in the Core, comes to
// lie under the thing they mean and fills there, end to end: what is not filled yet is the time you have left. When it is
// full the thing is pressed and the line is gone. Its way there is a movement and never a mark: only the last of it is
// seen, and nothing once it has arrived. In amber it stops before your part, which is a hairline until you press.
// Where it runs and how far it has come is Hands/Line.js; the line under a thing is Hands/Rule.qml.
//
// With Reduce Motion, or with software drawing, nothing travels: it is there, and fills, with Reduce Motion in quarters.
import QtQuick
import QtQuick.Shapes
import "../Look"
import "Line.js" as Geometry

Item {
    id: line

    property var hold: null                 // the thing it lies under: {x, y, w, h, own, point, ground}
    property var tail: null                 // the words that finish its name: {text, side, x, w, size, ground, base}
    property var starts: []                 // where it may leave your words from: [{x, y, way}]
    property var map: null                  // where something is on the screen (Geometry.busy)
    property var avoid: []                  // the boxes of the words drawn now, which it goes round
    property string now: "reach"            // reach, hold, teach, stay, act, done, missed, left, failed
    property real at: 0                     // since when, by the clock, and for how long it is shown
    property int ms: 0
    property bool goes: false               // it says that one thing goes to another, so its way stays to be read
    readonly property bool waits: now === "hold" || now === "teach"

    readonly property string ground: String(hold?.ground ?? "") || String(Theme.background)
    readonly property color hue: now === "failed" ? Theme.danger : waits ? Theme.waiting : Theme.accent
    function fitted(c, behind, ratio) {
        const g = Qt.color(behind), m = Geometry.fit([c.r, c.g, c.b], [g.r, g.g, g.b], ratio);
        return Qt.rgba(m[0], m[1], m[2], 1);
    }

    // Where it runs. Worked out once for a thing, never again for a frame.
    readonly property var told: tail ? { side: tail.side, x: tail.x, w: words.width } : null
    readonly property var rule: hold ? Geometry.rule(hold, told) : null
    readonly property bool travels: starts.length > 0 && Style.continuousMotion
    readonly property var plan: !rule || !(travels || goes && starts.length > 0) ? null
        : Geometry.way(starts, Geometry.doors(rule), map, width, height, (avoid ?? []).concat([{ x: hold.x, y: hold.y, w: hold.w, h: Math.max(1, rule.y - hold.y - 8) }]))
    readonly property var door: plan ? plan.end : rule ? Geometry.doors(rule)[0] : null
    readonly property real far: plan ? plan.length : 0
    readonly property var parts: waits && rule ? Geometry.shares(rule, door.way) : null       // Takumi's, and yours
    readonly property real first: parts ? parts[0][0] : door ? door.x : 0                     // where the filling begins and ends
    readonly property real last: parts ? parts[0][1] : rule && door ? (door.way < 0 ? rule.x0 : rule.x1) : 0

    // How far it has come (Hands/Pace.qml): first along its way, then along the thing. A way between two things is there
    // until the one is with the other.
    property Pace pace: Pace { now: line.now; at: line.at; ms: line.ms; lasts: line.goes }
    readonly property var head: {
        const rests = pace.full || now === "missed" || now === "left";
        const h = travels ? Geometry.head(pace.full ? pace.whole : pace.clock, pace.whole, far, Math.abs(last - first)) : { fill: pace.share };
        return rests || !travels ? { way: 1, from: goes ? 0 : 1, fill: pace.full ? 1 : h.fill } : { way: h.way, from: goes ? 0 : h.from, fill: h.fill };
    }
    opacity: pace.over ? 0 : 1
    Behavior on opacity { NumberAnimation { duration: Style.gentle(133) } }

    // The way: a few strokes over one another, each reaching less far back, so it is strongest at its moving end.
    Shape {
        anchors.fill: parent
        visible: line.plan !== null && line.head.from < 1
        preferredRendererType: Shape.CurveRenderer
        component Stroke: ShapePath {
            id: stroke
            property real back: 1                                   // how much of what is seen it covers, from the moving end
            property real much: 1
            readonly property var c: line.plan?.curve ?? [{ x: 0, y: 0 }, { x: 0, y: 0 }, { x: 0, y: 0 }, { x: 0, y: 0 }]
            strokeWidth: Theme.highContrast || Style.fontScale >= 1.5 ? 3 : 2
            strokeColor: Theme.withAlpha(line.fitted(line.now === "left" ? Qt.color(line.ground) : line.hue, line.ground, Theme.highContrast ? 4.5 : 3), much)
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            trim.start: line.head.way - (line.head.way - line.head.from) * back; trim.end: line.head.way
            startX: c[0].x; startY: c[0].y
            PathCubic { control1X: stroke.c[1].x; control1Y: stroke.c[1].y; control2X: stroke.c[2].x; control2Y: stroke.c[2].y; x: stroke.c[3].x; y: stroke.c[3].y }
        }
        Stroke { back: 1; much: line.goes ? 1 : 0.22 }
        Stroke { back: 0.8; much: line.goes ? 0 : 0.3 }
        Stroke { back: 0.6; much: line.goes ? 0 : 0.4 }
        Stroke { back: 0.38; much: line.goes ? 0 : 0.6 }
        Stroke { back: 0.18; much: line.goes ? 0 : 1 }
    }

    // Under the thing, and under the words that finish its name.
    Rule {
        visible: line.rule !== null && (line.head.way >= 1 || !line.travels)
        from: line.first; to: line.last; at: line.rule?.y ?? 0
        share: line.head.fill
        hue: line.now === "left" ? quiet : line.hue
        behind: line.parts && line.tail?.ground ? String(line.tail.ground) : line.ground
        edged: line.hold?.busy === true
        rest: line.now === "reach" || line.now === "left"
        lit: line.now === "reach" && line.head.fill > 0 && line.head.fill < 1 && Style.continuousMotion
    }
    // Your part of one that waits for you. With your press the whole of it is one line.
    Rule {
        visible: line.parts !== null
        from: line.parts ? line.parts[1][0] : 0; to: line.parts ? line.parts[1][1] : 0; at: line.rule?.y ?? 0
        share: 0
        behind: line.ground
        edged: line.hold?.busy === true
        rest: line.head.fill > 0.9
    }
    // Where there is only a place and nothing with a name, the place itself.
    Rectangle {
        visible: line.hold?.point === true
        readonly property real d: Style.space(3)
        x: line.hold ? line.hold.x + line.hold.w / 2 - d : 0; y: line.hold ? line.hold.y + line.hold.h / 2 - d : 0
        width: 2 * d; height: 2 * d; radius: d
        color: line.fitted(line.hue, line.ground, 3)
        border.width: 1; border.color: Theme.withAlpha(Qt.color(line.ground), 0.8)
        opacity: line.head.way >= 1 || !line.travels ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.gentle(120) } }
    }

    // The words that finish its name: on its own line, in its size, no plate. They come as the line passes under them.
    Text {
        id: words
        visible: line.tail !== null
        text: line.tail ? String(line.tail.text) : ""
        font.family: Style.uiFamily; font.weight: line.now === "teach" ? 600 : 500
        readonly property int size: line.tail?.size ?? Style.body      // the engine's, which knows the text size chosen
        font.pixelSize: size; font.letterSpacing: Style.tracking(size) * size
        color: line.fitted(line.hue, String(line.tail?.ground ?? "") || line.ground, Theme.highContrast ? 7 : 4.5)
        width: line.tail ? Math.min(Math.ceil(natural.advanceWidth) + 1, line.tail.w) : 0
        TextMetrics { id: natural; font: words.font; text: words.text }      // a Text of no width never learns its own
        elide: Text.ElideRight
        x: !line.tail ? 0 : line.tail.side === "before" ? line.tail.x - width : line.tail.x
        // On the line its own letters stand on.
        y: line.tail?.base ? line.tail.base - Math.round(baselineOffset) : line.hold ? Math.round(line.hold.y + line.hold.h / 2 - height / 2) : 0
        opacity: line.now !== "left" && (line.head.way >= 1 || !line.travels) ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.gentle(120) } }
        Behavior on color { ColorAnimation { duration: Style.gentle(133) } }
    }
}
