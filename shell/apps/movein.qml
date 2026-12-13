// Move in: a guided move from an old Mac or Windows computer (docs/movein.md). Where the old computer is,
// what to bring, and bringing it; one prominent action on every page. Its own Quickshell instance, started
// by takumi movein open; the takumi movein commands do the work, this shows and asks.
import QtQuick
import Quickshell
import "Look"
import "Parts"
import "Shared"
import "MoveIn"

ShellRoot {
    MoveInState { id: moveState }

    FloatingWindow {
        id: win
        title: Words.tr("Move in")
        // Its first size, before the strip gives it a column: room for the longest page (sharing over the
        // network) at the default text size. Local to Move in; no other surface has this shape.
        implicitWidth: Style.space(760)
        implicitHeight: Style.space(720)
        color: Theme.background
        AppSurface {}
        onVisibleChanged: if (!visible) Qt.quit()

        Item {
            id: frame
            anchors.fill: parent
            // The pages keep a reading width in a wide column, and the window's edge in a narrow one.
            readonly property int column: Math.min(Style.space(600), width - Style.stepRegionWide * 2)

            Steps {
                id: steps
                at: moveState.step
                x: (frame.width - frame.column) / 2
                y: Style.stepRegionWide
            }
            Item {
                id: pages
                x: (frame.width - frame.column) / 2
                width: frame.column
                anchors.top: steps.bottom
                anchors.topMargin: Style.stepRegion
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Style.stepRegionWide

                WherePage { move: moveState }
                NetworkPage { move: moveState }
                DrivePage { move: moveState }
                CloudPage { move: moveState }
                WhosePage { move: moveState }
                WhatPage { move: moveState }
                BrowserPage { move: moveState }
                WifiPage { move: moveState }
                AppsPage { move: moveState }
                BringPage { move: moveState }
                DonePage { move: moveState }
            }
        }
    }
}
