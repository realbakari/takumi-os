pragma Singleton
// Phone's own sizes, on the shell's scale (Style.space) and its steps, kept here so the shell's own sizes file stays
// the shell's alone. Everything else comes from Style and Theme. See docs/phone.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:   Style.space(1040)
    readonly property int windowHeight:  Style.space(700)
    readonly property int pad:           Style.stepRegion      // the window's margin
    readonly property int rail:          Style.space(292)      // the phone, its sections and its two switches
    readonly property int stackBelow:    Style.space(900)      // narrower than this, the rail is a row on top (Strip)
    readonly property int talkMin:       Style.space(300)      // a conversation beside the list, at its narrowest
    readonly property int line:          Style.space(420)      // the longest a line of words runs, centred or not
    readonly property int button:        Style.space(36)       // a verb
    readonly property int buttonBig:     Style.space(44)       // the one prominent verb of a page
    readonly property int navRow:        Style.space(40)       // a section in the rail
    readonly property int threads:       Style.space(300)      // the conversations, beside the one open
    readonly property int threadRow:     Style.space(60)       // a conversation: who, the last line, when
    readonly property int noteRow:       Style.space(64)       // a notification: its app, its words, Dismiss
    readonly property int bubbleMax:     Style.space(380)      // a message, at its widest
    readonly property int bubbleRadius:  Style.space(16)
    readonly property int field:         Style.space(44)       // the answer to a conversation
    readonly property int tileMin:       Style.space(132)      // a photo in the camera's grid, at its narrowest
    readonly property int tileRadius:    Style.space(10)
    readonly property int ring:          2                     // a selected photo's outline
    readonly property int code:          Style.space(44)       // the pairing code: the one large number on its page
    readonly property int switchWidth:   Style.space(40)
    readonly property int switchHeight:  Style.space(24)
    readonly property int dropHeight:    Style.space(220)      // where files are dropped to send
    readonly property int step:          Style.space(28)       // a pairing step's number
    readonly property int pageSize:      60                    // photos shown at a time
    readonly property int poll:          5000                  // the phone is read again this often (ms)
    readonly property int pollOpen:      4000                  // the open conversation, or the notifications
    readonly property int saidFor:       6000                  // what a verb said stays this long
    readonly property real low:          20                    // a battery at or under this waits on you (amber)
}
