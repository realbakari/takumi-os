// Draws the boot splash's images (default/plymouth/takumi/*.png) the way the shell draws the emblem:
// the tile and 匠, the horizon (a hairline across the screen, the light that runs along it, and the faint
// glow under it), and the pieces of the password field for an encrypted disk. Run in a Takumi session,
// then copy the folder into the repository (glow.png also goes to shell/Parts/boot-glow.png, which the
// login screen's first picture draws):
//   OUT=/tmp/takumi-plymouth qs -p install/plymouth/render.qml
// Colours are the ion theme at night, the theme a new computer starts with.
import QtQuick
import QtQuick.Shapes
import Quickshell

ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 420; implicitHeight: 360
        color: "#0b0f14"
        readonly property string out: Quickshell.env("OUT") || "/tmp/takumi-plymouth"
        readonly property color accent: "#5ad7ff"
        readonly property color ink: "#0b0f14"

        Item {
            id: logo
            width: 112; height: 112
            Rectangle { anchors.fill: parent; anchors.margins: 8; radius: 27; color: win.accent }
            Text {
                anchors.centerIn: parent; anchors.verticalCenterOffset: -2
                text: "匠"; color: win.ink
                font.family: "Noto Sans CJK JP"; font.weight: Font.Black; font.pixelSize: 71
            }
        }
        // The horizon, one pixel tall: plymouth stretches it across the screen.
        Rectangle { id: horizon; y: 130; width: 8; height: 1; color: "#1b2530" }
        // The light that runs along it: 200 wide, brightest in the middle.
        Rectangle {
            id: light
            y: 136; width: 200; height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#005ad7ff" }
                GradientStop { position: 0.5; color: win.accent }
                GradientStop { position: 1; color: "#005ad7ff" }
            }
        }
        // The glow under the horizon: the accent at 10% at the top middle, fading to nothing in an ellipse.
        // Plymouth and the login screen stretch it to 70% of the screen's width and 30% of its height.
        Canvas {
            id: glow
            x: 0; y: 140; width: 320; height: 100
            onPaint: {
                const c = getContext("2d");
                c.clearRect(0, 0, width, height);
                c.save();
                c.scale(1, height / (width / 2));
                const g = c.createRadialGradient(width / 2, 0, 0, width / 2, 0, width / 2);
                g.addColorStop(0, Qt.rgba(0x5a / 255, 0xd7 / 255, 1, 0.10));
                g.addColorStop(0.55, Qt.rgba(0x5a / 255, 0xd7 / 255, 1, 0.04));
                g.addColorStop(1, Qt.rgba(0x5a / 255, 0xd7 / 255, 1, 0));
                c.fillStyle = g;
                c.fillRect(0, 0, width, width / 2);
                c.restore();
            }
        }
        Rectangle {
            id: entry
            y: 150; width: 280; height: 44; radius: 22
            color: "#e6111821"; border.width: 1; border.color: "#995ad7ff"
        }
        Rectangle { id: bullet; y: 210; width: 8; height: 8; radius: 4; color: "#e6d9e2ec" }
        Item {
            id: lock
            y: 230; width: 24; height: 24
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: win.accent; strokeWidth: 1.6; fillColor: "transparent"
                    capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M7 11h10a1.5 1.5 0 0 1 1.5 1.5v6A1.5 1.5 0 0 1 17 20H7a1.5 1.5 0 0 1-1.5-1.5v-6A1.5 1.5 0 0 1 7 11zM8.5 11V8a3.5 3.5 0 0 1 7 0v3" }
                }
            }
        }

        function save(item, name, next) { item.grabToImage(r => { r.saveToFile(win.out + "/" + name); next(); }); }
        function done() { console.log("rendered the splash's images to", win.out); Qt.quit(); }
        // Started once the window is on screen: an item can only be captured from a window.
        Timer {
            interval: 1000; running: true
            onTriggered: win.save(logo, "watermark.png", () => win.save(entry, "entry.png", () => win.save(bullet, "bullet.png",
                             () => win.save(lock, "lock.png", () => win.save(horizon, "horizon.png",
                             () => win.save(light, "light.png", () => win.save(glow, "glow.png", win.done)))))))
        }
    }
}
