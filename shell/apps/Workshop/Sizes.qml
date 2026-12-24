pragma Singleton
// The Workshop's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes file
// stays the shell's alone. Everything else comes from Style and Theme. See docs/workshop.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1240)
    readonly property int windowHeight: Style.space(700)
    readonly property int least:        Style.space(620)
    readonly property int leastHeight:  Style.space(460)
    readonly property int narrowBelow:  Style.space(900)     // under this one world at a time, its agents in a row beneath
    readonly property int wideAbove:    Style.space(1800)    // a big screen: larger words, as it is looked at from further
    readonly property int pad:          Style.stepRegion
    readonly property int act:          Style.space(32)
    readonly property int bar:          Style.space(66)      // the time bar, under both
    readonly property int barTall:      Style.space(34)      // its highest mark
    readonly property int barMark:      Style.space(3)
    readonly property int barTop:       Style.space(6)

    // The worlds
    readonly property real worldHigh:   0.345                // the lead world's radius, a share of the height
    readonly property real worldWide:   0.17                 // and of the width, whichever is less
    readonly property real smallHigh:   0.115
    readonly property real smallWide:   0.068
    readonly property int farRoom:      Style.space(240)     // what a world at the side needs, with what its agent asks and the button
    readonly property int points:       9800                 // over a whole sphere this large: about a third is land, half of it seen
    readonly property int pointsAt:     Style.space(221)     // a larger world has more of them, not larger ones,
    readonly property int pointsMost:   26000                // up to here
    readonly property int pointsSmall:  2600
    readonly property int card:         Style.space(268)
    readonly property int cardWide:     Style.space(380)
    readonly property int headline:     Style.space(24)      // the file an agent is in
    readonly property int headlineWide: Style.space(34)
    readonly property int headlineFar:  Style.space(16)
    readonly property int names:        8                    // names of files written on a world at once
    readonly property int marks:        60                   // lights on it
    readonly property int rocks:        7                    // temporary files drawn one by one; the rest are one more
    readonly property int moons:        5
    readonly property int thingWide:    Style.space(136)
    readonly property int limitWide:    Style.space(120)     // what is left of a limit, as a line
    readonly property int limitsAll:    Style.space(560)     // a page this high shows every limit of an agent
    readonly property int limitName:    Style.space(80)      // so the lines of two agents start level
    readonly property int stepHigh:     Style.space(4)       // a step of an agent's, as a bar
    readonly property real airRest:     0.35                 // the air round a world where nobody works
    readonly property int nudge:        Style.space(24)      // a press of Shift and an arrow turns it this far
    readonly property real tilt:        1.3                  // as far up or down as a hand can turn it

    // The pages
    readonly property int sheetWide:    Style.space(470)
    readonly property int sheetHigh:    Style.space(292)
    readonly property int sheetStep:    Style.space(44)      // how far an older page looks over the newer
    readonly property int sheetTop:     Style.space(46)
    readonly property int sheetFoot:    Style.space(48)
    readonly property int sheets:       4
    readonly property real sheetBack:   0.075                // each older page is this much smaller
    readonly property real sideTurn:    17                   // degrees the pages beside the middle ones are turned
    readonly property int line:         Style.space(21)      // a line of a change
    readonly property real pageBig:     1.35                 // on a big screen the pages and what is under them are read from further
    readonly property int details:      Style.space(168)
    readonly property int detailsMost:  Style.space(260)
    readonly property int detailRow:    Style.space(23)
    readonly property int dot:          Style.space(7)

    // Time
    readonly property int frame:        33                   // a picture of a world this often, only while it moves (ms)
    readonly property int second:       1000
    readonly property int flight:       1500                 // an agent's light from one file to the next (ms)
    readonly property int trail:        3200                 // its trail is gone (ms)
    readonly property int fall:         900                  // a file that was cleared falls (ms)
    readonly property int typing:       2600                 // the lines of a change come in (ms)
    readonly property int hold:         2600                 // a world turned by hand stays this long after you let go (ms)
    readonly property int limitsEvery:  30000                // what the agents have left is worked out again (ms)
    readonly property int hush:         7000                 // what an action said stays (ms)
    readonly property real turning:     1.9                  // how quickly a world turns to face its work, and settles
}
