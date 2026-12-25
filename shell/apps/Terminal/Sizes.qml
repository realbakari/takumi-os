pragma Singleton
// The terminal's own sizes and strengths, on the shell's scale (Style.space) and steps; everything else comes from
// Style and Theme. See docs/terminal.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(980)
    readonly property int windowHeight: Style.space(620)
    readonly property int ledger:       Style.space(72)      // the ledger's width: "2 min 4 s" in micro mono, and its line
    readonly property int rail:         Style.space(10)      // the history's strip
    readonly property int mark:         Style.space(10)      // a corner mark's arm
    readonly property int fieldWidth:   Style.space(320)
    readonly property int ask:          Style.space(52)      // the "still running" band
    readonly property int act:          Style.space(32)      // a word you press
    readonly property int splitGap:     Style.stepGroup      // between panes
    readonly property int header:       Style.space(28)      // a pane's own line: folder, branch, what it can reach
    readonly property int chip:         Style.space(24)      // Copy output, Copy command, Run again
    readonly property int tabMax:       Style.space(180)     // a tab's words, elided beyond this
    readonly property int tabLeast:     Style.space(72)      //   and never shorter than this: more tabs scroll
    readonly property int touched:      5000                 // what a tap on a command offers stays this long (ms)
    readonly property int menuWidth:    Style.space(340)
    readonly property int pasteWidth:   Style.space(560)
    readonly property int pasteTall:    Style.space(220)     // the pasted text shown, scrolled beyond this
    readonly property real failWash:    0.05                 // a failed command's lines: a wash of danger
    readonly property real failLit:     0.09                 //   pointed at
    readonly property real litWash:     0.035                // a command pointed at: a wash of the foreground
    readonly property real leading:     1.3                  // a terminal line, of the font's height
    readonly property real tick:        0.30                 // a command's tick on the strip, of the foreground
    readonly property real bracket:     0.05                 // the view's bracket on the strip: fill
    readonly property real bracketLine: 0.12                 //   and its edge
    readonly property real markRest:    0.18                 // a corner mark of a pane without the keys
    readonly property real ledgerRest:  0.5                  // a finished command's line in the ledger
    readonly property real selection:   0.24                 // selected text: a wash of the accent
    readonly property real found:       0.28                 // what search found: a wash of "waiting"
    readonly property int noticeAfter:  10000                // a command this long, ended while you were elsewhere, says so (ms)
    readonly property int noticeEvery:  4000                 // a program's own notices (OSC 9, 777): at most one this often (ms)
    readonly property int noticeMost:   200                  // and this many characters of each
    readonly property int spokenMost:   400                  // of what a command printed, this many characters are read aloud
    readonly property int copiedFor:    1400                 // "copied" stays this long (ms)
    readonly property int minFont:      8
    readonly property int maxFont:      40
}
