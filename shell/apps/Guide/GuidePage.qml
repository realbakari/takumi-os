// The Guide's window under its bar: the find box over the names of every page at the left, and the front, what was
// found or a page beside them. Narrow, the names are the front page and a page takes the whole width.
import QtQuick
import "../Look"
import "../Parts"

FocusScope {
    id: root
    property var guide: null
    signal closeRequested()
    readonly property bool wide: width >= Sizes.wideAbove
    readonly property bool finding: guide.asked !== ""
    readonly property bool fronted: !finding && guide.at === ""
    readonly property bool sided: wide && !fronted          // the names stand beside a page, not beside the front, which holds them
    function find() { box.take(); box.selectAll(); }
    function look(words) { box.text = words; guide.look(words); box.take(); }
    function clear() { box.clear(); guide.look(""); }

    Keys.onPressed: event => {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0, alt = (event.modifiers & Qt.AltModifier) !== 0, k = event.key;
        event.accepted = true;
        if (ctrl && (k === Qt.Key_W || k === Qt.Key_Q)) closeRequested();
        else if (ctrl && (k === Qt.Key_F || k === Qt.Key_L)) find();
        else if (alt && k === Qt.Key_Left || k === Qt.Key_Back) { clear(); guide.back(); }
        else if (alt && k === Qt.Key_Right || k === Qt.Key_Forward) { clear(); guide.forward(); }
        else if (k === Qt.Key_Escape) {
            if (finding || box.text !== "") { clear(); if (!fronted) reading.forceActiveFocus(); }
            else if (guide.at !== "") { guide.go(""); box.take(); }
            else closeRequested();
        }
        else if (finding && (k === Qt.Key_Down || k === Qt.Key_Up)) found.step(k === Qt.Key_Down ? 1 : -1);
        else if (finding || fronted || box.active) event.accepted = false;
        else if (k === Qt.Key_Down || k === Qt.Key_Up) reading.scroll((k === Qt.Key_Down ? 1 : -1) * Style.space(60));
        else if (k === Qt.Key_PageDown || k === Qt.Key_Space && !(event.modifiers & Qt.ShiftModifier)) reading.scroll(reading.screenful);
        else if (k === Qt.Key_PageUp || k === Qt.Key_Space) reading.scroll(-reading.screenful);
        else if (k === Qt.Key_Home) reading.top();
        else if (k === Qt.Key_End) reading.end();
        else if (k === Qt.Key_Slash) find();
        else event.accepted = false;
    }

    // The find box is one and the same everywhere: in the middle over the front, over the names beside a page.
    FindBox {
        id: box
        focus: true
        size: root.fronted ? Style.subtitle : Style.body
        x: root.sided ? Style.stepBlock : Math.round((root.width - width) / 2)
        y: root.fronted ? Style.stepRegionWide : Style.stepBlock
        width: root.sided ? Sizes.contents : Math.min(Sizes.measure, root.width - Style.stepRegionWide * 2)
        hint: root.sided ? Words.tr("Search the guide") : Words.tr("What do you want to do?")
        onTextChanged: settle.restart()
        onAccepted: {
            if (settle.running) { settle.stop(); root.guide.look(text); }   // the words as they stand now
            if (root.finding) { if (root.guide.looking) open.owed = true; else found.take(); }
        }
        Timer { id: settle; interval: 60; onTriggered: root.guide.look(box.text) }
        // Enter before the answer came opens the first one when it does.
        QtObject { id: open; property bool owed: false }
        Connections { target: root.guide; function onAnsweredChanged() { if (open.owed && !root.guide.looking) { open.owed = false; found.take(0); } } }
    }
    Names {
        id: names
        visible: root.sided
        guide: root.guide
        anchors { left: parent.left; leftMargin: Style.stepBlock; top: box.bottom; topMargin: Style.stepGroup; bottom: parent.bottom }
        width: Sizes.contents
        onPicked: root.clear()
    }
    Rectangle {
        id: edge
        visible: root.sided
        anchors { left: names.right; leftMargin: Style.stepBlock; top: parent.top; bottom: parent.bottom }
        width: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Item {
        id: room
        anchors { left: root.sided ? edge.right : parent.left; right: parent.right; top: root.sided ? parent.top : box.bottom; bottom: parent.bottom }
        visible: root.guide.loaded
        Front { anchors.fill: parent; visible: root.fronted; guide: root.guide }
        Found {
            id: found
            visible: root.finding
            guide: root.guide
            anchors { top: parent.top; bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
            width: Math.min(Sizes.measure + Style.stepGroup * 2, parent.width - Style.stepBlock * 2)
            onOpened: { root.clear(); reading.forceActiveFocus(); }
        }
        Reading {
            id: reading
            anchors.fill: parent
            visible: !root.finding && root.guide.at !== ""
            guide: root.guide
        }
    }
    ReadFailed {
        anchors { left: parent.left; right: parent.right; top: box.bottom; margins: Style.stepRegionWide }
        visible: root.guide.failed !== ""
        title: Words.tr("Couldn’t open the guide")
        why: root.guide.failed
        onRetry: root.guide.read()
    }
}
