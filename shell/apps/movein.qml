//@ pragma NativeTextRendering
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

    AppWindow {
        id: win
        title: "Move in"  // words: desktop entry Name, so the Core names it, and takumi movein finds the window by it
        // Its first size, before the strip gives it a column: room for the longest page (sharing over the
        // network) at the default text size. Local to Move in; no other surface has this shape.
        preferredWidth: Style.space(760)
        preferredHeight: Style.space(720)
        color: Theme.background
        onVisibleChanged: if (!visible) Qt.quit()
        // Where, What, Bring: the part of the move you are on, at the right of the window's bar
        actions: Steps { at: moveState.step }

        Item {
            id: frame
            anchors.fill: parent
            // The pages keep a reading width in a wide column, and the window's edge in a narrow one.
            readonly property int column: Math.min(Style.space(600), width - Style.stepRegionWide * 2)

            Item {
                id: pages
                x: (frame.width - frame.column) / 2
                width: frame.column
                anchors.top: parent.top
                anchors.topMargin: Style.stepRegionWide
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
