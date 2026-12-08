pragma Singleton
// Files' own sizes, on the shell's scale (Style.space) and its steps, and the two scales every reading in the
// window is placed on: size (bytes, by powers of 1024, from a kilobyte to a terabyte) and age (from now back
// five years, by the spans people count in). Everything else comes from Style and Theme. See docs/files.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1180)
    readonly property int windowHeight: Style.space(740)
    readonly property int side:         Style.space(236)      // the places down the left
    readonly property int sideRow:      Style.space(34)       // a place
    readonly property int driveRow:     Style.space(50)       // a drive: its name, and how full it is under it
    readonly property int gauge:        Style.space(3)        // how full a disk is, as a line
    readonly property int bar:          Style.space(46)       // the folder's name, where it is, the lenses
    readonly property int crumb:        Style.space(28)       // a step of the path
    readonly property int row:          Style.space(34)       // an item in the list
    readonly property int scaleWidth:   Style.space(132)      // the size scale in the list
    readonly property int sizeWidth:    Style.space(76)       // a size, in figures
    readonly property int whenWidth:    Style.space(132)      // when it changed, in figures
    readonly property int tile:         Style.space(128)      // an item in the grid: its cell
    readonly property int tileHeight:   Style.space(150)
    readonly property int thumb:        Style.space(86)       // a picture's small copy, or its kind's mark
    readonly property int kindMark:     Style.space(40)
    readonly property int ages:         Style.space(64)       // the age scale along the bottom
    readonly property int tick:         Style.space(10)       // an item on it
    readonly property int tickChosen:   Style.space(18)
    readonly property int peekWidth:    Style.space(440)      // what Space shows
    readonly property int menuWidth:    Style.space(236)
    readonly property int menuRow:      Style.space(32)
    readonly property int job:          Style.space(30)       // a copy or a move going, under the bar
    readonly property int field:        Style.space(30)       // the path, typed
    readonly property int langBar:      Style.space(160)  // the languages here, by bytes, as one bar
    readonly property int segment:      Style.space(26)       // a lens or an order to choose
    // The scales. A size sits at log1024(bytes) of sizeSpan powers: 1 KB at 1/4, 1 MB at 2/4, 1 GB at 3/4,
    // 1 TB at the end. An age sits at log(seconds) between a minute and five years: far enough that "1 yr" and "older" each have room.
    readonly property int sizeSpan:     4
    readonly property real ageFrom:     60
    readonly property real ageTo:       157680000
    readonly property int findHold:     1000                  // ms: typed letters find a name together this long
    readonly property int placesEvery:  5000                  // ms: drives and the Trash read again
    readonly property int emptyHold:    1200                  // ms: the press is held to empty the Trash, which cannot be taken back
    readonly property int renameGrace:  250                   // ms: a row made again while a name is typed takes the keys back in this
}
