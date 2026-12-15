pragma Singleton
// Radio's own sizes, on the shell's scale (Style.space) and its steps. Everything else comes from Style and
// Theme. See docs/radio.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1180)
    readonly property int windowHeight: Style.space(780)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property int stackBelow:   Style.space(900)       // narrower than this, one column
    readonly property real mapShare:    0.42                   // of the page's height, at most: the world
    readonly property int mapMin:       Style.space(170)
    readonly property int mapMax:       Style.space(420)
    readonly property real airShare:    0.4                    // of the page's width: what is on air, and your stations
    readonly property int tuner:        Style.space(104)       // the dial
    readonly property int row:          Style.space(50)        // a station
    readonly property int field:        Style.space(40)        // the line to type on
    readonly property int verb:         Style.space(34)        // a button's height
    readonly property int dot:          Style.space(6)
    readonly property int level:        Style.space(64)        // the sound's last twelve seconds
    readonly property int levelMost:    Style.space(240)       // and how tall it may grow beside the world
    readonly property int kept:         240                    // level readings kept: twelve seconds
    readonly property int every:        2000                   // milliseconds between two readings of what plays
    readonly property int startGrace:   5000                   // milliseconds a station has to start before an ended player is a failure
    readonly property int heardShown:   4                      // stations heard lately, under what is kept
    readonly property real floor:       -48                    // decibels: the level's silence
}
