pragma Singleton
// Clock & World Time's own sizes, on the shell's scale (Style.space) and steps.
import QtQuick
import Quickshell
import "../Look"

Singleton {
    readonly property int windowWidth:    Style.space(620)
    readonly property int windowHeight:   Style.space(760)
    readonly property int columnMax:      Style.space(560)   // narrow/half-screen column
    readonly property int wideAbove:      Style.space(900)   // full-screen / wide studio layout
    readonly property int wideMax:        Style.space(980)   // balanced full-screen measure
    readonly property int wideMost:       Style.space(1360)  // on a screen-wide window, never wider
    readonly property real wideShare:     0.7                // of the window, between the two
    readonly property int pad:            Style.stepRegionWide
    readonly property int heroClock:      Style.space(68)
    readonly property int heroClockWide:  Style.space(88)
    readonly property int ribbonHeight:   Style.space(52)
    readonly property int ribbonWideH:    Style.space(64)
    readonly property int mapHeight:      Style.space(188)
    readonly property int mapWideH:       Style.space(264)
    readonly property int besideAbove:    Style.space(720)   // from this width the map stands beside the time here
    readonly property int mapBeside:      Style.space(640)   // and is this wide at most
    readonly property int cityRowHeight:  Style.space(56)
    readonly property int miniBarWidth:   Style.space(120)
    readonly property int miniBarWideW:   Style.space(220)
    readonly property int miniBarHeight:  Style.space(4)
    readonly property int chipHeight:     Style.space(28)
    readonly property int dialSize:       Style.space(248)
    readonly property int dialSizeWide:   Style.space(300)
    readonly property int dialLeast:      Style.space(160)   // in a short window, no smaller: its figures still read
    readonly property int dialReadout:    Style.space(44)
    readonly property int buttonHeight:   Style.space(40)
    readonly property int lapRowHeight:   Style.space(34)
}
