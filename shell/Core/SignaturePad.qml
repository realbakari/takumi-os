// The pad a signature is drawn on, for takumi pdf sign: a sheet of paper with a line to sign above, over a dimmed
// screen. Draw with the mouse, the touchpad or a pen; Use this signature (or Enter) saves the ink, on nothing, as a
// PNG at twice the size it shows, so it prints sharp; Clear (or Delete) starts again; Esc puts it away. shell.qml
// shows it over IPC (qs -c takumi ipc call signature draw <path> <output>) and the command asks progress until it
// is done or cancelled. See docs/documents.md.
import QtQuick
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"

PanelWindow {
    id: pad
    property string progress: "idle"   // idle, drawing, done or cancelled
    property string path: ""
    property bool inked: false
    readonly property int sharp: 2        // the canvas against the paper it shows on

    function begin(file, output) {
        if (progress === "drawing") return false;
        const s = Quickshell.screens.find(o => o.name === output) ?? Quickshell.screens[0];
        if (s) screen = s;
        path = file;
        clear();
        progress = "drawing";
        sheet.forceActiveFocus();
        return true;
    }
    function clear() {
        inked = false;
        canvas.strokes = [];
        canvas.wipe = true;
        canvas.requestPaint();
    }
    function use() {
        if (!inked) return;
        progress = canvas.save(path) ? "done" : "cancelled";
    }

    visible: progress === "drawing"
    color: "transparent"
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-signature"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, Style.scrim) }

    Item {
        id: sheet
        width: Style.space(600)
        height: body.implicitHeight + Style.space(40)
        anchors.centerIn: parent
        focus: true
        Keys.onPressed: event => {
            switch (event.key) {
            case Qt.Key_Escape: pad.progress = "cancelled"; break;
            case Qt.Key_Return: case Qt.Key_Enter: pad.use(); break;
            case Qt.Key_Delete: case Qt.Key_Backspace: pad.clear(); break;
            default: return;
            }
            event.accepted = true;
        }

        Elevation { anchors.fill: parent; level: 128; radius: Style.coreOpenRadius }
        Rectangle {
            anchors.fill: parent
            radius: Style.coreOpenRadius
            color: Theme.surface
            border.width: Style.hairline
            border.color: Theme.tint(Style.lineHair)
        }

        Column {
            id: body
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.space(20) }
            spacing: Style.space(12)

            Column {
                width: parent.width
                spacing: Style.space(2)
                Label { width: parent.width; text: Words.tr("Sign here"); font.pixelSize: Style.heading; font.weight: Font.DemiBold }
                Label {
                    width: parent.width
                    text: Words.tr("With the mouse, the touchpad or a pen. Takumi keeps it for the next PDF you sign."); wrapMode: Text.WordWrap
                    dim: Style.textDim; font.pixelSize: Style.caption
                }
            }

            // The paper: white whatever the theme, as the page it goes on.
            Rectangle {
                id: paper
                width: parent.width
                height: Style.space(200)
                radius: Style.concentric(Style.coreOpenRadius, Style.space(20))
                color: Theme.codePaper
                clip: true

                Rectangle {
                    x: Style.space(28); width: parent.width - 2 * x
                    y: Math.round(parent.height * 0.72); height: Style.hairline
                    color: Theme.withAlpha(Theme.codeInk, 0.22)
                }
                Text {
                    x: Style.space(28); y: Math.round(parent.height * 0.72) - height - Style.space(4)
                    text: "×"
                    color: Theme.withAlpha(Theme.codeInk, 0.4)
                    font.family: Style.uiFamily; font.pixelSize: Style.subtitle
                }
                Text {
                    anchors.centerIn: parent
                    visible: !pad.inked
                    text: Words.tr("Sign above the line")
                    color: Theme.withAlpha(Theme.codeInk, 0.38)
                    font.family: Style.uiFamily; font.pixelSize: Style.body
                }

                Canvas {
                    id: canvas
                    // Each stroke since the last paint, as points in the canvas's own pixels.
                    property var strokes: []
                    property bool wipe: false
                    width: paper.width * pad.sharp; height: paper.height * pad.sharp
                    scale: 1 / pad.sharp
                    transformOrigin: Item.TopLeft
                    renderTarget: Canvas.Image
                    onPaint: {
                        const ctx = getContext("2d");
                        if (wipe) { ctx.clearRect(0, 0, width, height); wipe = false; }
                        ctx.strokeStyle = "#1f2a44";   // ink: the same blue-black as a typed signature (lib/pdf.sh)
                        ctx.fillStyle = "#1f2a44";
                        ctx.lineWidth = Style.space(3) * pad.sharp;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        for (const s of strokes) {
                            if (s.length === 1) {
                                ctx.beginPath();
                                ctx.arc(s[0].x, s[0].y, ctx.lineWidth / 2, 0, Math.PI * 2);
                                ctx.fill();
                                continue;
                            }
                            ctx.beginPath();
                            ctx.moveTo(s[0].x, s[0].y);
                            for (let i = 1; i < s.length; i++) ctx.lineTo(s[i].x, s[i].y);
                            ctx.stroke();
                        }
                        strokes = [];
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.CrossCursor
                    property point last
                    function at(mouse) { return Qt.point(mouse.x * pad.sharp, mouse.y * pad.sharp); }
                    onPressed: mouse => {
                        last = at(mouse);
                        canvas.strokes = canvas.strokes.concat([[last]]);
                        pad.inked = true;
                        canvas.requestPaint();
                    }
                    onPositionChanged: mouse => {
                        const p = at(mouse);
                        canvas.strokes = canvas.strokes.concat([[last, p]]);
                        last = p;
                        canvas.requestPaint();
                    }
                }
            }

            Row {
                anchors.right: parent.right
                spacing: Style.space(8)
                Pressable {
                    raised: true
                    width: clearLabel.implicitWidth + Style.space(28); height: Style.space(36)
                    radius: Style.buttonRadius
                    accessibleName: Words.tr("Clear")
                    onClicked: { pad.clear(); sheet.forceActiveFocus(); }
                    Label { id: clearLabel; anchors.centerIn: parent; text: Words.tr("Clear"); dim: pad.inked ? 1 : Style.textFaint }
                }
                Pressable {
                    width: useLabel.implicitWidth + Style.space(28); height: Style.space(36)
                    radius: Style.buttonRadius
                    color: !pad.inked ? Theme.tint(Style.fillField) : Theme.accent
                    accessibleName: Words.tr("Use this signature")
                    onClicked: pad.use()
                    Label {
                        id: useLabel
                        anchors.centerIn: parent
                        text: Words.tr("Use this signature")
                        color: pad.inked ? Theme.accentInk : Theme.withAlpha(Theme.foreground, Style.textFaint)
                    }
                }
            }
        }
    }
}
