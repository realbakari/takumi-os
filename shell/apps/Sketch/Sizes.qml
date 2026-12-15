pragma Singleton
// Sketch's own sizes and timings, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes
// file stays the shell's alone. Everything else comes from Style and Theme. See docs/sketch.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1040)
    readonly property int windowHeight: Style.space(720)
    readonly property int windowLeast:  Style.space(360)      // the window's least height; its least width is the tools'
    readonly property int edge:         Style.stepGroup       // the chrome's distance from the window's edges
    readonly property int tool:         Style.space(34)       // a tool's round button
    readonly property int inset:        Style.space(4)        // a tool inside its bar: radii stay concentric
    readonly property int bar:          tool + inset * 2      // a bar of tools (Capsule.qml)
    readonly property int toolRadius:   Style.concentric(Style.rowRadius, inset)   // a tool's corner inside its bar
    readonly property int swatch:       Style.space(18)       // an ink's dot
    readonly property int ring:         2                     // round the ink in use
    readonly property int menuWidth:    Style.space(280)      // Use it
    readonly property int menuRow:      Style.space(36)
    readonly property int menuRadius:   Style.space(16)
    readonly property int thumbWidth:   Style.space(132)      // a sketch in the recent strip
    readonly property int thumbHeight:  Style.space(88)
    readonly property int thumbRadius:  Style.space(10)
    readonly property int hintWidth:    Style.space(420)      // the empty paper's words: a comfortable line
    readonly property var weightDots:   [Style.space(5), Style.space(9), Style.space(14)]   // fine, medium, bold, as the width control shows them
    readonly property int paperWidth:   Style.space(200)      // the paper's menu
    readonly property int handle:       Style.space(9)        // a corner of the chosen parts' box, to grow them by
    readonly property int handleReach:  Style.space(12)       // how near a press must land to take hold of one

    // The ink, in the sketch's own units (a pixel at 100%). Its widths are Ink.js's.
    readonly property real eraserReach:     8                 // on screen, whatever the zoom
    readonly property real chooseReach:     6                 // on screen: how near a part a press takes hold of it
    readonly property real copyStep:        16                // a copy lands this far down and across from what it copies
    readonly property real nudge:           1                 // an arrow key moves the chosen parts this far; with Shift,
    readonly property real nudgeFar:        10                // this far
    readonly property real pictureRoom:     0.6               // a pasted picture is never larger than this share of the paper in sight
    readonly property real minStep:         0.9               // a point closer than this to the last is not kept (on screen)
    readonly property real zoomLeast:       0.2
    readonly property real zoomMost:       5
    readonly property real gridStep:        24                // the paper's faint dots and squares
    readonly property real ruleStep:        32                // its lines, a line of writing apart

    readonly property int hold:         550                   // a still pen this long straightens what it drew
    readonly property int holdSlop:     3                     // moving less than this (on screen) is still
    readonly property int saveAfter:    900                   // a change is kept this long after the last stroke
    readonly property int paintEvery:   70                    // while the paper moves, the ink is drawn again this often
    readonly property int tipDelay:     500                   // the first tool's name waits this long; its neighbours' come at once
    readonly property int tipWarm:      800
    readonly property int saidFor:      5000                  // what a verb said stays this long
    readonly property int undoDepth:    200
}
