pragma Singleton
// Ask's own sizes (shell/apps/ask.qml, docs/routines.md). Everything else comes from the shell's own Style; these few are
// the window's, kept here rather than in the shell's, each scaled with the text size as Style.space() does.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(720)   // a step card, its words and its two buttons on one line
    readonly property int windowHeight: Style.space(760)
    readonly property int column:       Style.space(640)   // the conversation's measure: the Palette's width
    readonly property int pad:          Style.stepRegion   // the window's margin
    readonly property int header:       Style.coreHeight   // the band at the top, as tall as the Core
    readonly property int tab:          Style.space(30)    // Ask and Routines in the band
    readonly property int button:       Style.space(34)    // a capsule button on a card
    readonly property int chip:         Style.space(30)    // a choice in the schedule
    readonly property int timeField:    Style.space(84)    // "07:30", typed
    readonly property int check:        Style.space(18)    // a box that is ticked or not
    readonly property int slot:         Style.iconSlot     // a step's state, at its left
    readonly property int rail:         Style.stepHair     // the amber line beside a step that waits on you
    readonly property int ring:         Style.space(16)    // a step running: its ring
    readonly property int mic:          Style.space(40)    // the microphone and send buttons beside the field
    readonly property int bar:          Style.space(3)     // one of the microphone's five bars
    readonly property int outLines:     6                  // what a step printed, at most this many lines
    readonly property int runsKept:     24                 // conversations shown from the transcript
    readonly property int transcriptLines: 1200            // the transcript's last lines read for them
    readonly property int holdTap:      300                // ms: a press on the microphone shorter than this listens until you stop speaking
    readonly property int refresh:      30000              // ms between readings of the routines while the page shows
    readonly property int shakeStep:    Style.reduceMotion ? 0 : 60   // ms, each of a refused Enter's three moves
    readonly property int settle:       250                // ms: a burst of transcript lines is read once
    readonly property int modelLane:    Style.space(76)    // a model on the Models page: its name, its readings, its bar
    readonly property int modelBar:     Style.space(6)     // the bar: the memory it holds, on the page's one scale
    readonly property int modelsColumn: Style.space(820)   // the Models page is wider than a conversation: words, scale, actions
    readonly property int modelWords:   Style.space(320)   // a model's name and readings, left of the scale
    readonly property int modelActions: Style.space(132)   // its buttons, right of the scale, as wide on every lane
    readonly property int modelsEvery:  4000               // ms between readings of the models while the page shows
    readonly property int deleteWindow: 3000               // ms a pressed Delete waits for the second press

    // Qt's software renderer can paint Shape strokes outside a scrolled
    // viewport. Cull only the clipped glyphs, keeping the text and controls
    // in the ordinary scene graph at every display scale.
    function insideViewport(item) {
        let top = 0;
        for (let node = item; node && node.parent; node = node.parent) {
            top += node.y;
            if (node.parent.clip && (top < 0 || top + item.height > node.parent.height)) return false;
        }
        return true;
    }
}
