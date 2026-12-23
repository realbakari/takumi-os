// The world itself, from Takumi's native module (native/terminal/src/world.cpp). Alone in its file, so a computer
// without the module still has the window: WorldFace loads this, and says so when it cannot.
import QtQuick
import Takumi.Terminal
import "../Look"

WorkshopWorld {
    dark: Theme.mode !== "light"
    ink: Theme.foreground
    accent: Theme.accent
    waiting: Theme.waiting
    danger: Theme.danger
    ground: Theme.background
    lit: Theme.surface
}
