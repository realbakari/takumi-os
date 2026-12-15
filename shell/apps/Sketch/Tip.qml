// The name of the tool under the pointer, under it. The first waits half a second, so passing over the row shows
// nothing; once one is showing, its neighbours' come at once and simply take its place. It fades; nothing moves.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: tip
    property Item over: null         // the tool it names
    property Item shown: null
    property bool warm: false
    width: words.implicitWidth + Style.stepGroup * 2
    height: Style.space(26)
    visible: opacity > 0
    opacity: shown ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.fade } }

    function point(item) {
        over = item;
        if (!item) { later.stop(); shown = null; cool.restart(); return; }
        cool.stop();
        if (warm) { place(); return; }
        later.restart();
    }
    function place() {
        if (!over || !parent) return;
        shown = over;   // first: the words decide the width
        const p = over.mapToItem(parent, over.width / 2, over.height);
        x = Math.round(Math.max(Style.stepItem, Math.min(parent.width - width - Style.stepItem, p.x - width / 2)));
        y = Math.round(p.y + Style.stepSnug);
        warm = true;
    }
    Timer { id: later; interval: Sizes.tipDelay; onTriggered: tip.place() }
    Timer { id: cool; interval: Sizes.tipWarm; onTriggered: tip.warm = false }

    Rectangle {
        anchors.fill: parent
        radius: Style.buttonRadius
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
    }
    Row {
        id: words
        anchors.centerIn: parent
        spacing: Style.stepSnug
        Label { text: tip.shown ? tip.shown.words : ""; font.pixelSize: Style.caption }
        Label { visible: text !== ""; text: tip.shown ? tip.shown.keys : ""; micro: true; dim: Style.textFaint }
    }
}
