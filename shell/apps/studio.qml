//@ pragma NativeTextRendering
// Capture Studio: one calm place for everything you capture. The screenshots and recordings Takumi saves, newest
// first and by day, with what to do with each (mark up, copy, copy its words, blur faces and numbers, trim, make
// smaller, share, show in Files, move to the Trash), and a row that takes something new. A window of its own,
// started by takumi studio open (its app entry: default/applications/takumi-studio.desktop); the commands under
// commands/studio do the work. See docs/capture.md, "Capture Studio".
import QtQuick
import Quickshell
import "Look"
import "Parts"
import "Shared"
import "Studio"

ShellRoot {
    id: root
    property string mode: "library"      // library, or blur: the selected screenshot, its parts to hide

    Library { id: store }

    function blur() {
        if (!store.isPicture(store.current)) return;
        store.asking = "";
        sheet.start(store.current.path);
        root.mode = "blur";
    }

    AppWindow {
        id: win
        title: "Capture Studio"    // words: commands/studio/open finds the window by this title
        // Out of the way while a capture is taken, then back on what was taken (Studio/Library.qml, take()).
        visible: !store.away
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        // The take row on one line and a library beside the pane: narrower or shorter than this, neither fits.
        minimumSize: Qt.size(Sizes.windowMinWidth, Sizes.windowMinHeight)
        color: Theme.background
        // Closed by its owner (Super+W, niri's close): the app ends, as an app does.
        onVisibleChanged: if (!visible && !store.away) Qt.quit()
        // How many captures, and what they take, beside the name in the window's bar
        sentence: root.mode === "library" && store.captures.length > 0
            ? Words.n(store.captures.length, "{n} capture", "{n} captures") + " · " + store.bytesWord(store.totalBytes) : ""

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                if (Style.repeatedAction(event)) { event.accepted = true; return; }
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; return; }
                if (root.mode === "blur") {
                    if (event.key === Qt.Key_Escape) root.mode = "library";
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || (ctrl && event.key === Qt.Key_S)) sheet.save();
                    else return;
                    event.accepted = true;
                    return;
                }
                if (event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) {
                    pane.page(event.key === Qt.Key_PageDown ? 1 : -1);
                    event.accepted = true;
                    return;
                }
                if (store.asking === "delete") {
                    if (event.key === Qt.Key_Escape) store.asking = "";
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) store.act("delete");
                    else return;
                    event.accepted = true;
                    return;
                }
                switch (event.key) {
                case Qt.Key_Left: store.step(-1); break;
                case Qt.Key_Right: store.step(1); break;
                case Qt.Key_Up: store.stepRow(-1); break;
                case Qt.Key_Down: store.stepRow(1); break;
                case Qt.Key_Home: store.step(-store.captures.length); break;
                case Qt.Key_End: store.step(store.captures.length); break;
                case Qt.Key_Return: case Qt.Key_Enter: store.act("open"); break;
                case Qt.Key_Delete: if (store.current) store.asking = "delete"; break;
                case Qt.Key_B: if (!ctrl) root.blur(); else return; break;
                case Qt.Key_C: if (ctrl) store.act("copy"); else return; break;
                case Qt.Key_Copy: store.act("copy"); break;          // Copy: Harmony's Super+C
                case Qt.Key_Z: if (ctrl) store.putBack(); else return; break;   // and Super+Z, which Harmony sends as Ctrl+Z
                default: return;
                }
                event.accepted = true;
            }

            // --- The library ---

            Item {
                id: main
                anchors { fill: parent; margins: Sizes.pad; bottomMargin: 0 }
                visible: opacity > 0
                opacity: root.mode === "library" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }

                // What to take next. The window steps aside while it is taken.
                Flow {
                    id: takes
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    spacing: Style.stepGroup
                    TakeTray {
                        verb: Words.tr("Take")
                        TakeButton { glyph: "display"; text: Words.tr("Screen"); accessibleName: Words.tr("Take the screen"); onClicked: store.take("screen") }
                        TakeButton { glyph: "area"; text: Words.tr("Area"); accessibleName: Words.tr("Take an area"); onClicked: store.take("area") }
                        TakeButton { glyph: "window"; text: Words.tr("Window"); accessibleName: Words.tr("Take a window"); onClicked: store.take("window") }
                        // On, the three beside it count first, a notice a second; it says it is on, as a switch does.
                        TakeButton {
                            glyph: "clock"
                            text: Words.tr("After {n} s", { n: Sizes.countIn })
                            selected: store.counting
                            accessibleName: Words.tr("Count {n} seconds before a screenshot", { n: Sizes.countIn }) + (store.counting ? ", " + Words.tr("on") : ", " + Words.tr("off"))
                            onClicked: store.counting = !store.counting
                        }
                    }
                    TakeTray {
                        verb: Words.tr("Record")
                        TakeButton { glyph: "record"; text: Words.tr("Screen"); accessibleName: Words.tr("Record the screen"); onClicked: store.take("record") }
                        TakeButton { glyph: "person"; text: Words.tr("Me"); accessibleName: Words.tr("Record me"); onClicked: store.take("camera") }
                    }
                    TakeTray {
                        verb: Words.tr("Copy")
                        TakeButton { glyph: "quote"; text: Words.tr("Text"); accessibleName: Words.tr("Copy text on screen"); onClicked: store.take("text") }
                    }
                }

                ListView {
                    id: shelf
                    // Room for the selected tile's outline at the list's edges, without moving the tiles off the
                    // title's line.
                    readonly property int edge: Sizes.ring + Style.stepHair
                    anchors { left: parent.left; leftMargin: -edge; right: pane.left; rightMargin: Style.stepRegionWide - Style.stepItem - edge; top: takes.bottom; topMargin: Style.stepRegion; bottom: parent.bottom }
                    leftMargin: edge
                    rightMargin: edge
                    bottomMargin: Sizes.pad
                    clip: true
                    model: store.days
                    boundsBehavior: Flickable.StopAtBounds
                    readonly property real inner: width - edge * 2
                    readonly property int columns: Math.max(1, Math.floor((inner + Style.stepGroup) / (Sizes.tileMin + Style.stepGroup)))
                    readonly property real tileWidth: Math.floor((inner - Style.stepGroup * (columns - 1)) / columns)
                    onColumnsChanged: store.columns = columns
                    Component.onCompleted: store.columns = columns
                    // Home and End can land on a day that has no delegate yet.
                    Connections {
                        target: store
                        function onSelectedChanged() {
                            const at = store.where[store.selected];
                            if (at && !shelf.itemAtIndex(at[0]))
                                shelf.positionViewAtIndex(at[0], ListView.Visible);
                        }
                    }
                    // A tile chosen by the keys comes into view at once: nothing glides for a key pressed often.
                    function reveal(item) {
                        if (height <= 0 || item.height <= 0) return;
                        const p = item.mapToItem(shelf.contentItem, 0, 0);
                        if (p.y < contentY) contentY = Math.max(0, p.y - Sizes.dayHeight);
                        else if (p.y + item.height > contentY + height - Sizes.pad) contentY = p.y + item.height - height + Sizes.pad;
                    }
                    delegate: Day {
                        width: shelf.inner
                        library: store
                        tileWidth: shelf.tileWidth
                        onRevealed: item => shelf.reveal(item)
                    }
                }
                // A soft fade where the list runs under the take row. Below, it runs to the window's edge.
                EdgeShade { anchors { left: shelf.left; right: shelf.right; top: shelf.top } visible: shelf.contentY > 0 }

                // The first listing failed: say so in place of an empty library, with the reason and Try again.
                ReadFailed {
                    anchors.centerIn: parent
                    z: 3
                    visible: !store.loaded && store.readFailed
                    title: Words.tr("Could not read your captures")
                    why: store.readWhy
                    onRetry: store.refresh()
                }
                Detail {
                    id: pane
                    // With nothing captured yet the library is empty, so the pane, and its words on how captures
                    // get here, take the whole width and sit in the window's middle, not off to the right.
                    // A verb's light reaches past its words on both sides (Detail.qml), so the pane does too.
                    width: (store.loaded && store.days.count === 0 ? parent.width : Sizes.pane) + Style.stepItem * 2
                    anchors { right: parent.right; rightMargin: -Style.stepItem; top: takes.bottom; topMargin: Style.stepRegion; bottom: parent.bottom; bottomMargin: Sizes.pad }
                    library: store
                    onBlur: root.blur()
                }
            }

            // --- Blurring a screenshot ---

            BlurSheet {
                id: sheet
                anchors.fill: parent
                anchors.margins: Sizes.pad
                library: store
                visible: opacity > 0
                opacity: root.mode === "blur" ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
                onDone: root.mode = "library"
            }
        }
    }
}
