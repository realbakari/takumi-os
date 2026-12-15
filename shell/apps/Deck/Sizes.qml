pragma Singleton
// The Audio Deck's own sizes, on the shell's scale (Style.space) and its steps. Everything else comes from
// Style and Theme. See docs/deck.md.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:  Style.space(1180)
    readonly property int windowHeight: Style.space(760)
    readonly property int pad:          Style.stepRegionWide   // the window's margin
    readonly property real sideShare:   0.27                   // of the window: the apps that play, and where sound goes
    readonly property int sideMin:      Style.space(250)
    readonly property int sideMax:      Style.space(460)
    readonly property int stackBelow:   Style.space(900)       // narrower than this, the three columns stack
    readonly property int tie:          Style.space(28)        // the line from an app to the output's trace, and on to the output
    readonly property int strip:        Style.space(86)        // an app that plays
    readonly property int row:          Style.space(52)        // an output, a microphone, an app that listens
    readonly property int traceMin:     Style.space(200)       // the trace's height when the columns stack
    readonly property int band:         Style.space(64)        // the figures under the trace
    readonly property int foot:         Style.space(190)       // microphones, what plays, who listens
    readonly property int track:        Style.space(4)         // a fader's line
    readonly property int knob:         Style.space(16)        // and its handle's height
    readonly property int knobWide:     Style.space(4)
    readonly property int faderHit:     Style.space(28)
    readonly property int verb:         Style.space(32)
    readonly property int dot:          Style.space(6)
    readonly property int kept:         240                    // readings the trace holds: twelve seconds at twenty a second
    readonly property int every:        2000                   // the apps and devices are read again this often (ms)
    readonly property int patience:     8000                   // a reading not done by then is stopped and said (ms)
    readonly property int hold:         500                    // the peak figure holds its reading this long (ms)
    readonly property int scaleGutter:  Style.space(30)        // left of the trace: where its lines are named
    readonly property real floor:       -48                    // the quietest the trace's scale shows (dB)
    readonly property var marks:        [-6, -12, -24]         // the lines across the trace (dB)
}
