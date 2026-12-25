// A paste that is more than one plain line, shown before it goes in (Guard.js): how many lines, what it asks for
// in plain words, hidden characters made visible, then Paste or Cancel. With hidden characters the first choice is
// to paste without them. Enter pastes, Escape cancels; nothing is sent until one is chosen.
import QtQuick
import "../Look"
import "../Parts"
import "Guard.js" as Guard

Sheet {
    id: check
    property string text: ""
    readonly property var found: Guard.look(text)
    signal paste(string text)
    cardWidth: Sizes.pasteWidth
    onDismissed: open = false
    function say(id) {
        switch (id) {
        case "admin": return Words.tr("It runs as the administrator");
        case "web": return Words.tr("It runs a script straight from the internet");
        case "encoded": return Words.tr("It runs hidden, encoded commands");
        case "delete": return Words.tr("It deletes folders without asking");
        case "erase": return Words.tr("It erases a disk or a file for good");
        case "disk": return Words.tr("It writes straight onto a disk");
        case "open": return Words.tr("It lets anyone change these files");
        case "bomb": return Words.tr("It starts processes until the computer stops");
        case "eval": return Words.tr("It runs text it builds as it runs");
        case "keys": return Words.tr("It touches passwords or sign-in keys");
        case "history": return Words.tr("It hides what it did from your history");
        case "remote": return Words.tr("It opens a shell to another computer");
        }
        return id;
    }
    function ask(t) { text = t; open = true; Qt.callLater(() => (found.hidden ? cleanButton : found.asks.length ? cancelButton : pasteButton).forceActiveFocus()); }   // Return never answers a red one

    Label {
        width: parent.width
        wrapMode: Text.WordWrap
        font.pixelSize: Style.title; font.weight: Font.DemiBold
        text: check.found.asks.length || check.found.hidden
            ? Words.tr("Look before this goes in")
            : Words.n(check.found.lines, "Paste {n} line?", "Paste {n} lines?")
    }
    Item { width: 1; height: Style.stepGroup }
    // What it asks for, one line each: the red is reserved for these.
    Column {
        width: parent.width
        spacing: Style.stepTight
        visible: check.found.asks.length > 0 || check.found.hidden > 0
        Repeater {
            model: check.found.asks
            Row {
                required property string modelData
                spacing: Style.stepItem
                Rectangle { width: Style.stepSnug; height: width; radius: width / 2; color: Theme.danger; anchors.verticalCenter: parent.verticalCenter }
                Label { text: check.say(modelData); font.pixelSize: Style.caption }
            }
        }
        Row {
            visible: check.found.hidden > 0
            spacing: Style.stepItem
            Rectangle { width: Style.stepSnug; height: width; radius: width / 2; color: Theme.waiting; anchors.verticalCenter: parent.verticalCenter }
            Label { text: Words.n(check.found.hidden, "It holds {n} hidden character, shown below as ⟨U+…⟩", "It holds {n} hidden characters, shown below as ⟨U+…⟩"); font.pixelSize: Style.caption }
        }
    }
    Item { width: 1; height: Style.stepGroup; visible: check.found.asks.length > 0 || check.found.hidden > 0 }
    // The text itself, as it would arrive, numbered.
    Rectangle {
        width: parent.width
        height: Math.min(Sizes.pasteTall, lines.contentHeight + Style.stepGroup * 2)
        radius: Style.slotRadius
        color: Theme.background
        border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
        Flickable {
            id: lines
            Fades { view: lines }
            anchors { fill: parent; margins: Style.stepGroup }
            clip: true
            contentWidth: shown.implicitWidth; contentHeight: shown.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Text {
                textFormat: Text.PlainText
                id: shown
                text: Guard.shown(check.text).replace(/\r\n?/g, "\n").split("\n").map((l, i) => String(i + 1).padStart(3, " ") + "  " + l).join("\n")
                font.family: Style.monoFamily; font.pixelSize: Style.micro
                color: Theme.foreground
            }
        }
    }
    Item { width: 1; height: Style.stepRegion }
    Row {
        anchors.right: parent.right
        spacing: Style.stepItem
        Act { id: cancelButton; words: Words.tr("Cancel"); onClicked: check.open = false; Keys.onEscapePressed: check.open = false }
        Act {
            id: cleanButton
            visible: check.found.hidden > 0
            primary: true
            words: Words.tr("Paste without them")
            onClicked: { check.open = false; check.paste(Guard.cleaned(check.text)); }
            Keys.onEscapePressed: check.open = false
        }
        Act {
            id: pasteButton
            primary: check.found.hidden === 0 && check.found.asks.length === 0
            danger: check.found.asks.length > 0
            words: check.found.hidden > 0 ? Words.tr("Paste as it is") : Words.tr("Paste")
            onClicked: { check.open = false; check.paste(check.text); }
            Keys.onEscapePressed: check.open = false
        }
    }
}
