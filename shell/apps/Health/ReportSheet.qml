// The health report: a text file the person reads first, then sends to someone helping (takumi health report). It
// says what is left out; serial numbers go in only when ticked. Once written, it says where, and opens it or its
// folder. Centred over the window on a scrim; Esc or Cancel closes it.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"

Item {
    id: sheet
    property bool serials: false
    property string written: ""          // the report's path, once written
    property string trouble: ""
    signal closed()
    function begin() { serials = false; written = ""; trouble = ""; }
    function write() {
        if (writer.running) return;
        trouble = "";
        writer.command = ["takumi", "health", "report"].concat(serials ? ["--serials"] : []);
        writer.running = true;
    }

    Process {
        id: writer
        stdout: StdioCollector { id: writerOut }
        stderr: StdioCollector { id: writerErr }
        onExited: code => {
            if (code === 0) sheet.written = writerOut.text.trim();
            else sheet.trouble = writerErr.text.trim() || "The report could not be written";
        }
    }

    Rectangle { anchors.fill: parent; color: Theme.withAlpha(Theme.background, Sizes.scrim) }
    MouseArea { anchors.fill: parent; onClicked: sheet.closed() }

    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(parent.width - Style.stepRegionWide * 2, Sizes.sheet)
        height: inner.implicitHeight + Style.stepRegion * 2
        radius: Style.coreOpenRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        MouseArea { anchors.fill: parent }

        Column {
            id: inner
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepRegion }
            spacing: Style.stepBlock
            Label {
                text: "Health report"
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                text: sheet.written === ""
                    ? "A text file you can read first, then send to someone helping you. It has how this computer is and its parts; no passwords, no names, no network names, and not where your backups go."
                    : "Saved in " + sheet.written.replace(/\/[^\/]*$/, "").split("/").pop() + " as “" + sheet.written.split("/").pop() + "”. Read it before you send it."
                font.pixelSize: Style.body
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Tick {
                width: parent.width
                visible: sheet.written === ""
                checked: sheet.serials
                text: "Include serial numbers"
                detail: "The computer's and its disks'. Some helpers need them for a warranty."
                onToggled: sheet.serials = !sheet.serials
            }
            Label {
                width: parent.width
                visible: sheet.trouble !== ""
                text: sheet.trouble
                font.pixelSize: Style.body
                color: Theme.danger
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Row {
                spacing: Style.stepItem
                visible: sheet.written === ""
                Verb { text: writer.running ? "Writing…" : "Write the report"; glyph: "doc"; primary: true; onClicked: sheet.write() }
                Verb { text: "Cancel"; onClicked: sheet.closed() }
            }
            Row {
                spacing: Style.stepItem
                visible: sheet.written !== ""
                Verb { text: "Open it"; glyph: "doc"; onClicked: Quickshell.execDetached(["gio", "open", sheet.written]) }
                Verb { text: "Show in Files"; glyph: "folder"; onClicked: Quickshell.execDetached(["gio", "open", sheet.written.replace(/\/[^\/]*$/, "")]) }
                Verb { text: "Done"; onClicked: sheet.closed() }
            }
        }
    }
}
