// The steps takumi update takes, as marks on one line: done ones in ink, the one it is on in the accent with its
// own clock under its name, the ones to come faint. A failed step is red. Updating in place has no new system to
// make or to ready, so those two are not drawn. The steps are the ones lib/update.sh writes (update_step).
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: rail
    property string step: ""             // the one it is on
    property string end: ""              // ready, done, failed, or nothing while it runs
    property bool inPlace: false
    property int since: 0                // when this step began (seconds)
    property real now: 0                 // the clock, from the window (seconds)
    implicitHeight: Sizes.rail

    readonly property var all: [
        { id: "space",    words: Words.tr("Room on the disk") },
        { id: "takumi",   words: Words.tr("Takumi itself") },
        { id: "snapshot", words: Words.tr("A new system beside yours") },
        { id: "upgrade",  words: Words.tr("Downloading and installing") },
        { id: "install",  words: Words.tr("Takumi's new version") },
        { id: "stage",    words: Words.tr("Ready to start") },
        { id: "migrate",  words: Words.tr("Your settings") }
    ]
    readonly property var steps: inPlace ? all.filter(s => s.id !== "snapshot" && s.id !== "stage") : all
    readonly property int at: {
        if (end === "ready" || end === "done") return steps.length;
        for (let i = 0; i < steps.length; i++) if (steps[i].id === step) return i;
        return end === "failed" ? steps.length - 1 : -1;
    }
    readonly property real gap: steps.length > 1 ? (width - Sizes.dot) / (steps.length - 1) : 0

    function clock(s) {
        s = Math.max(0, Math.floor(s));
        const m = Math.floor(s / 60), r = s % 60;
        return m >= 60 ? Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") + ":" + String(r).padStart(2, "0")
                       : m + ":" + String(r).padStart(2, "0");
    }

    // The line, and the part of it already walked.
    Rectangle {
        x: Sizes.dot / 2; y: Sizes.dot / 2 - height / 2
        width: rail.width - Sizes.dot; height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Rectangle {
        x: Sizes.dot / 2; y: Sizes.dot / 2 - height / 2
        width: Math.max(0, Math.min(rail.at, rail.steps.length - 1)) * rail.gap; height: Style.hairline
        color: Theme.withAlpha(Theme.foreground, Style.textDim)
    }
    Repeater {
        model: rail.steps
        Item {
            id: mark
            required property var modelData
            required property int index
            readonly property bool done: index < rail.at
            readonly property bool here: index === rail.at && rail.end === ""
            readonly property bool failed: index === rail.at && rail.end === "failed"
            readonly property color ink: failed ? Theme.danger : here ? Theme.accent
                : done ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.withAlpha(Theme.foreground, Style.textFaint)
            x: index * rail.gap
            width: Sizes.dot; height: rail.height
            Rectangle {
                width: Sizes.dot; height: width; radius: width / 2
                color: mark.done || mark.here || mark.failed ? mark.ink : Theme.background
                border.width: Style.hairline
                border.color: mark.ink
            }
            // Its name under it, centred, kept inside the rail at the ends.
            // Its name under it in at most two lines, centred on the mark and kept inside the rail at the ends.
            // The first and the last take only the half toward their neighbour, set from their own edge.
            Label {
                id: name
                readonly property bool first: mark.index === 0
                readonly property bool last: mark.index === rail.steps.length - 1 && rail.steps.length > 1
                readonly property real room: rail.gap > 0 ? rail.gap - Style.stepItem : rail.width
                width: first || last ? room / 2 + Sizes.dot / 2 : room
                x: first ? 0 : last ? Sizes.dot - width : Sizes.dot / 2 - width / 2
                y: Sizes.dot + Style.stepItem
                horizontalAlignment: first ? Text.AlignLeft : last ? Text.AlignRight : Text.AlignHCenter
                text: mark.modelData.words
                font.pixelSize: Style.caption
                wrapMode: Text.WordWrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: mark.here || mark.failed ? mark.ink : mark.done ? Theme.foreground : Theme.withAlpha(Theme.foreground, Style.textDim)
            }
            Label {
                visible: mark.here && rail.since > 0
                x: name.x + (name.horizontalAlignment === Text.AlignHCenter ? (name.width - implicitWidth) / 2
                    : name.horizontalAlignment === Text.AlignRight ? name.width - implicitWidth : 0)
                anchors.top: name.bottom
                text: rail.clock(rail.now - rail.since)
                font.family: Style.monoFamily
                font.pixelSize: Style.micro
                font.features: { "tnum": 1 }
                color: Theme.accentText
            }
        }
    }
}
