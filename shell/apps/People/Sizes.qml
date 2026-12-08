pragma Singleton
// People's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes file
// stays the shell's alone. Everything else comes from Style and Theme. See docs/people.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(860)
    readonly property int windowHeight: Style.space(640)
    readonly property int wideAbove:    Style.space(720)     // from this width the list and the person sit side by side
    readonly property int roomyAbove:   Style.space(1400)    // from this width the map of where everyone is stays beside the person
    readonly property int personPane:   Style.space(540)     // the person's page then
    readonly property int listWidth:    Style.space(300)
    readonly property int column:       Style.space(440)     // the line length a person's page and the form keep to
    readonly property int pad:          Style.stepRegionWide // the window's margin
    readonly property int inset:        Style.space(14)      // words from the edge of a row or a field
    readonly property int field:        Style.space(44)
    readonly property int row:          Style.space(56)
    readonly property int verb:         Style.space(40)
    readonly property int verbSmall:    Style.space(28)
    readonly property int face:         Style.space(32)      // a person's photo in the list
    readonly property int faceLarge:    Style.space(72)      // and on their page
    readonly property int rail:         Style.space(3)
    readonly property int noteLines:    Style.space(96)      // the notes' field, before it grows
    readonly property real mapShare:    0.5                  // how much of the window's height the map of where everyone is may take
    readonly property int soon:         7                    // a birthday within this many days shows in the list
    readonly property int tick:         5000                 // the window's own clock, for the minute changing (ms)
    readonly property int poll:         300000               // the list is read again this often (ms)
}
