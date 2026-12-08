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
            else sheet.trouble = writerErr.text.trim() || Words.tr("The report could not be written");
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
                width: parent.width
                text: Words.tr("Health report")
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                text: sheet.written === ""
                    ? Words.tr("A text file you can read first, then send to someone helping you. It has how this computer is and its parts; no passwords, no names, no network names, and not where your backups go.")
                    : Words.tr("Saved in {folder} as “{name}”. Read it before you send it.", { folder: sheet.written.replace(/\/[^\/]*$/, "").split("/").pop(), name: sheet.written.split("/").pop() })
                font.pixelSize: Style.body
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Tick {
                width: parent.width
                visible: sheet.written === ""
                checked: sheet.serials
                text: Words.tr("Include serial numbers")
                detail: Words.tr("The computer's and its disks'. Some helpers need them for a warranty.")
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
            // The verbs wrap to a second line when their words are long (German, French) rather than leave the card.
            Flow {
                width: parent.width
                spacing: Style.stepItem
                visible: sheet.written === ""
                Verb { text: writer.running ? Words.tr("Writing…") : Words.tr("Write the report"); glyph: "doc"; primary: true; onClicked: sheet.write() }
                Verb { text: Words.tr("Cancel"); onClicked: sheet.closed() }
            }
            Flow {
                width: parent.width
                spacing: Style.stepItem
                visible: sheet.written !== ""
                Verb { text: Words.tr("Open it"); glyph: "doc"; onClicked: Quickshell.execDetached(["gio", "open", sheet.written]) }
                Verb { text: Words.tr("Show in Files"); glyph: "folder"; onClicked: Quickshell.execDetached(["gio", "open", sheet.written.replace(/\/[^\/]*$/, "")]) }
                Verb { text: Words.tr("Done"); onClicked: sheet.closed() }
            }
        }
    }
}
