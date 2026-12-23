// Draws the pictures of the start and restart screen (default/plymouth/takumi/*.png), for plymouth's script module:
// the mark, the line and its two other colours, the light that runs along it and a typed dot. Each at three
// sizes, because plymouth scales nothing itself: 1 for a laptop's panel, 15 (one and a half) and 2 for larger
// screens; takumi.script picks one from the screen's height. Run in a Takumi session, on a screen at scale 1, then
// copy the folder into the repository. The glow about the line is glow.py's:
//   OUT=/tmp/takumi-plymouth qs -p install/plymouth/render.qml
//   python3 install/plymouth/glow.py /tmp/takumi-plymouth
// Colours are Style's boot colours: the ion theme at night, the theme a new computer starts with.
import QtQuick
import Quickshell

ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 1200; implicitHeight: 900
        color: "#0b0f14"                         // the night
        readonly property string out: Quickshell.env("OUT") || "/tmp/takumi-plymouth"
        readonly property color accent: "#5ad7ff"
        readonly property color ink: "#e6edf3"
        readonly property color failed: "#ff6b81"
        readonly property color glass: "#111821"
        readonly property var sizes: [{ name: "1", u: 1 }, { name: "15", u: 1.5 }, { name: "2", u: 2 }]

        // A line that fades out at both ends: a fifth of its length at each.
        component Faded: Rectangle {
            id: faded
            property color hue
            property real strength: 1
            readonly property color full: Qt.rgba(hue.r, hue.g, hue.b, strength)
            readonly property color none: Qt.rgba(hue.r, hue.g, hue.b, 0)
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: faded.none }
                GradientStop { position: 0.2; color: faded.full }
                GradientStop { position: 0.8; color: faded.full }
                GradientStop { position: 1; color: faded.none }
            }
        }

        Repeater {
            id: sets
            model: win.sizes
            Item {
                id: set
                required property var modelData
                required property int index
                readonly property real u: modelData.u
                readonly property int thick: Math.round(1.5 * u)       // the line: 2, 2 and 3 pixels
                readonly property var pictures: [[mark, "mark"], [line, "line"], [lit, "lit"], [wrong, "wrong"], [light, "light"], [dot, "dot"]]
                y: index * 300
                Item {
                    id: mark
                    width: 64 * set.u; height: width
                    Rectangle {
                        anchors.fill: parent
                        radius: width * 0.28
                        color: Qt.rgba(win.glass.r, win.glass.g, win.glass.b, 0.9)
                        border.width: Math.floor(set.u); border.color: Qt.rgba(win.ink.r, win.ink.g, win.ink.b, 0.16)
                    }
                    Text {
                        anchors.centerIn: parent; anchors.verticalCenterOffset: -parent.height * 0.02
                        text: "匠"; color: win.ink
                        renderType: Text.CurveRendering      // no coloured edges, as text on a screen's own pixels has
                        font.family: "Noto Sans CJK JP"; font.weight: Font.Black; font.pixelSize: parent.height * 0.62
                    }
                }
                Faded { id: line; x: 140; y: 0; width: 360 * set.u; height: set.thick; hue: win.ink; strength: 0.22 }
                Faded { id: lit; x: 140; y: 8; width: 360 * set.u; height: set.thick; hue: win.accent }
                Faded { id: wrong; x: 140; y: 16; width: 360 * set.u; height: set.thick; hue: win.failed }
                // The light: as long as a third of the line, brightest in its middle.
                Rectangle {
                    id: light
                    x: 140; y: 24; width: 120 * set.u; height: set.thick
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#005ad7ff" }
                        GradientStop { position: 0.5; color: win.accent }
                        GradientStop { position: 1; color: "#005ad7ff" }
                    }
                }
                Rectangle { id: dot; x: 140; y: 32; width: Math.round(8 * set.u); height: width; radius: width / 2; color: win.ink }
            }
        }

        function save(left) {
            if (!left.length) { console.log("rendered the pictures to", win.out); Qt.quit(); return; }
            const [item, name] = left[0];
            item.grabToImage(r => { r.saveToFile(win.out + "/" + name + ".png"); win.save(left.slice(1)); });
        }
        // Started once the window is on screen: an item can only be captured from a window.
        Timer {
            interval: 1500; running: true
            onTriggered: {
                let all = [];
                for (let i = 0; i < sets.count; i++) all = all.concat(sets.itemAt(i).pictures.map(p => [p[0], p[1] + "-" + sets.itemAt(i).modelData.name]));
                win.save(all);
            }
        }
    }
}
