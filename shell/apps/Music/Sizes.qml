pragma Singleton
// Music's own sizes, on the shell's scale (Style.space) and its steps. Everything else comes from Style and
// Theme. See docs/music.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1120)
    readonly property int windowHeight: Style.space(760)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property int stackBelow:   Style.space(860)       // narrower than this, one column
    readonly property real playingShare: 0.34                  // of the page's width: what plays, and what comes next
    readonly property int cover:        Style.space(260)       // the playing album's picture, at most
    readonly property int tile:         Style.space(148)       // an album in the grid
    readonly property int row:          Style.space(44)        // a song
    readonly property int field:        Style.space(40)        // the line to type on
    readonly property int verb:         Style.space(34)        // a button's height
    readonly property int track:        Style.space(3)         // the line of where the song is
    readonly property int dot:          Style.space(6)
    readonly property int number:       Style.space(28)        // a song's number, before its name
    readonly property int nextShown:    5                      // songs shown under "Up next"
    readonly property int every:        1000                   // milliseconds between two readings of what plays
    readonly property int recheck:      5000                   // milliseconds between two looks at an empty library
    readonly property int measure:      Style.space(460)       // the width the words of an empty library keep to
}
