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
    readonly property int sideNarrow:   Style.space(176)      // and in a window narrower than roomy
    readonly property int roomy:        Style.space(960)      // a window this wide gives the side its full width
    readonly property int sideRow:      Style.space(38)       // a place
    readonly property int driveRow:     Style.space(50)       // a drive: its name, and how full it is under it
    readonly property int gauge:        Style.space(3)        // how full a disk is, as a line
    readonly property int bar:          Style.space(52)       // the folder's name, where it is, the lenses
    readonly property int crumb:        Style.space(28)       // a step of the path
    readonly property int row:          Style.space(38)       // an item in the list
    readonly property int scaleWidth:   Style.space(132)      // the size scale in the list, at its widest
    readonly property int scaleMin:     Style.space(64)       // narrower than this the scale is left out
    readonly property int nameMin:      Style.space(120)      // a name keeps this much before a column is left out
    readonly property int nameRoom:     Style.space(200)      // and this much before the size scale takes any
    readonly property int foundRow:     Style.space(44)       // a name found below the folder, and the folder it is in
    readonly property int tile:         Style.space(128)      // an item in the grid: its cell
    readonly property int tileHeight:   Style.space(150)
    readonly property int thumb:        Style.space(86)       // a picture's small copy, or its kind's mark
    readonly property int kindMark:     Style.space(40)
    readonly property int ages:         Style.space(64)       // the age scale along the bottom
    readonly property int tick:         Style.space(10)       // an item on it
    readonly property int tickChosen:   Style.space(18)
    readonly property int peekWidth:    Style.space(440)      // what Space shows
    readonly property int peekTwo:      Style.space(340)      // Peek this wide puts its readings in two columns
    readonly property int menuWidth:    Style.space(236)
    readonly property int menuRow:      Style.space(32)
    readonly property int job:          Style.space(30)       // a copy or a move going, under the bar
    readonly property int field:        Style.space(30)       // the path, typed
    readonly property int langBar:      Style.space(160)  // the languages here, by bytes, as one bar
    readonly property int segment:      Style.space(30)       // a lens or an order to choose
    readonly property int barRoomy:     Style.space(640)      // a bar this wide shows the three orders; narrower, one
    // The scales. A size sits at log1024(bytes) of sizeSpan powers: 1 KB at 1/4, 1 MB at 2/4, 1 GB at 3/4,
    // 1 TB at the end. An age sits at log(seconds) between a minute and five years; a span's name with no room
    // beside its neighbours or "older" is left out (Ages.qml).
    readonly property int sizeSpan:     4
    readonly property real ageFrom:     60
    readonly property real ageTo:       157680000
    readonly property int findHold:     1000                  // ms: typed letters find a name together this long
    readonly property int seekWait:     250                   // ms: words typed to find below the folder are looked for after this pause
    readonly property int seekMost:     500                   // names found below the folder, at most
    readonly property int placesEvery:  5000                  // ms: drives and the Trash read again
    readonly property int cutEvery:     1500                  // ms: while something is cut, the clipboard is asked if it still holds it
    readonly property int emptyHold:    1200                  // ms: the press is held to empty the Trash, which cannot be taken back
    readonly property real folderContrast: 3.2                // a folder's front against the page: past WCAG's 3:1 for a shape
    readonly property real folderBack:  0.62                  // its back and tab, of the front's share of ink
    readonly property int renameGrace:  250                   // ms: a row made again while a name is typed takes the keys back in this
}
