// A line under something, the one mark Hands makes (docs/hands.md, "What it shows you"): as long as what stands on it,
// its ends straight. What counts of it is in colour and two pixels thick; the rest, time still to come or a part that is
// yours to finish, is a hairline in quiet ink, so the two are told apart without their colours.
import QtQuick
import "../Look"
import "Line.js" as Geometry

Item {
    id: rule

    property real from: 0                   // where it begins and where it ends, either way round
    property real to: 0
    property real at: 0                     // how far down
    property real share: 1                  // how much of it counts, from `from` on
    property color hue: Theme.accent
    property string behind: String(Theme.background)
    property bool rest: false               // the rest of it is there too
    property bool lit: false                // its end is moving, so the light is on it
    property bool edged: false              // it lies on a picture or on letters, and keeps an edge of the page's colour

    readonly property int thick: Theme.highContrast || Style.fontScale >= 1.5 ? 3 : 2
    readonly property color ink: fitted(hue)
    readonly property color quiet: fitted(Qt.color(behind))         // the page's own colour, moved until it can be read
    readonly property bool back: to < from

    function fitted(c) {
        const g = Qt.color(behind), m = Geometry.fit([c.r, c.g, c.b], [g.r, g.g, g.b], Theme.highContrast ? 4.5 : 3);
        return Qt.rgba(m[0], m[1], m[2], 1);
    }

    x: Math.min(from, to); y: Math.round(at) - Math.floor(thick / 2)
    width: Math.abs(to - from); height: thick

    Rectangle { visible: rule.edged; x: -1; y: -1; width: parent.width + 2; height: parent.height + 2; color: Theme.withAlpha(Qt.color(rule.behind), 0.8) }
    Rectangle {
        y: rule.thick - height
        width: parent.width; height: Math.max(1, rule.thick - 1)
        color: rule.quiet
        opacity: rule.rest ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.gentle(120) } }
    }
    Rectangle {
        id: counts
        x: rule.back ? parent.width - width : 0
        width: parent.width * Math.max(0, Math.min(1, rule.share)); height: rule.thick
        color: rule.ink
        Behavior on color { ColorAnimation { duration: Style.gentle(133) } }
        Rectangle {
            id: light
            readonly property color bright: Theme.mode === "light" ? Qt.tint(rule.ink, Theme.withAlpha(Theme.foreground, 0.5)) : Qt.tint(rule.ink, Qt.rgba(1, 1, 1, 0.8))
            visible: rule.lit && counts.width > 0
            width: Math.min(56, parent.width); height: parent.height
            x: rule.back ? 0 : parent.width - width
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: rule.back ? 0 : 1; color: light.bright }
                GradientStop { position: rule.back ? 1 : 0; color: Theme.withAlpha(light.bright, 0) }
            }
        }
    }
}
