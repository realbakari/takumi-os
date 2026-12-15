// The copy. One large number, how far it is, because that is what matters here; under it the line it is on,
// the files and bytes as tabular figures, the time left once there is enough to tell, and the last file that
// came. Pausing is safe: carrying on later finishes a file cut short and skips what came. When the old
// computer goes away or the space runs out, the page says so in amber, since it waits on you, and offers to
// carry on.
import QtQuick
import "../Look"
import "../Parts"

Page {
    id: page
    key: "bring"
    readonly property string st: move.bringState
    readonly property bool working: st === "looking" || st === "copying"
    readonly property string from: move.home.name || move.placeLabel || ""
    title: st === "looking" ? Words.tr("Getting ready") : st === "copying" ? Words.tr("Bringing your files")
        : st === "stopped" ? Words.tr("Paused") : st === "gone" ? Words.tr("The old computer went away")
        : st === "full" ? Words.tr("Not enough space here") : st === "failed" ? Words.tr("The copy stopped") : Words.tr("Bringing your files")
    detail: st === "looking" ? (from !== "" ? Words.tr("Counting what to bring from {place}.", { place: from }) : Words.tr("Counting what to bring from the old computer."))
        : st === "copying" ? Words.tr("You can keep working, or close this: carrying on later picks up where it stopped.")
        : st === "stopped" ? Words.tr("Nothing copied is lost. Carry on now or later; Move in offers it when it opens.")
        : st === "gone" ? Words.tr(move.goneText)
        : st === "full" ? Words.tr("It needs {need} and {free} is free. Leave some folders out, or make room, then carry on.", { need: move.humanText(move.needBytes), free: move.humanText(move.free) })
        : st === "failed" ? (move.failText !== "" ? Words.tr(move.failText) : Words.tr("Something went wrong before the copy finished. Nothing copied is lost")) : ""
    back: working ? "" : Words.tr("Back")
    next: working ? "" : st === "full" ? Words.tr("Choose again") : Words.tr("Carry on")
    other: working ? Words.tr("Pause") : st === "failed" ? Words.tr("Show the log") : ""
    onGoOther: working ? move.stop() : move.openFile(move.logFile)
    // Back to the choices when this window made them; a move carried on from before goes back to the start.
    onGoBack: move.page = move.folders.length ? "what" : "where"
    onGo: {
        if (st === "full") move.page = move.folders.length ? "what" : "where";
        else move.carryOn();
    }

    Column {
        width: parent.width
        spacing: Style.stepItem
        visible: page.st !== "full"
        Row {
            spacing: Style.stepTight
            Label {
                id: percent
                text: Math.floor(move.fraction * 100)
                font.pixelSize: Style.display
                font.weight: Font.Normal
                dim: page.working ? 1 : Style.textDim
            }
            Label {
                anchors.baseline: percent.baseline
                text: "%"
                font.pixelSize: Style.heading
                dim: Style.textFaint
            }
        }
        // The line: the accent for what came, faint for what is to come. It moves only as files arrive.
        Rectangle {
            width: parent.width
            height: Style.setupBar
            radius: height / 2
            color: Theme.tint(Style.fillField * 1.5)
            Rectangle {
                width: Math.max(height, parent.width * move.fraction)
                height: parent.height
                radius: height / 2
                visible: move.fraction > 0
                // The accent only while it moves or once it is whole; a stop, a wait or a failure is faint, never success.
                color: page.working || page.st === "" ? Theme.accent : Theme.tint(Style.textFaint)
                Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
            }
        }
        Item { width: 1; height: Style.stepTight }
        Label {
            visible: move.filesTotal > 0
            text: Words.tr("{done} of {total} files  ·  {copied} of {size}", { done: move.count(move.filesDone), total: move.count(move.filesTotal),
                                                                           copied: move.humanText(move.bytesDone), size: move.humanText(move.bytesTotal) })
            font.pixelSize: Style.body
            dim: Style.textDim
        }
        Label {
            visible: text !== ""
            text: page.st === "copying" ? move.timeLeft : page.st === "looking" ? Words.tr(move.stepText) : ""
            font.pixelSize: Style.body
            font.weight: Font.Normal
            dim: Style.textDim
        }
        Label {
            width: parent.width
            visible: page.working && move.currentFile !== ""
            text: move.stepText === "Copying" ? Words.tr("Copied {file}", { file: move.currentFile }) : move.currentFile
            font.pixelSize: Style.caption
            font.weight: Font.Normal
            dim: Style.textFaint
            elide: Text.ElideMiddle
        }
        Label {
            visible: page.working && move.stepText !== "Copying" && move.stepText !== "Looking at what is there" && move.stepText !== ""
            text: Words.tr(move.stepText)
            font.pixelSize: Style.caption
            dim: Style.textFaint
        }
    }
}
