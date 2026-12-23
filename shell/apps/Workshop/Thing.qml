// The words beside something that circles a world: an app an agent started, or a temporary file it left. Pointed at,
// pressed or reached with Tab, it says how Takumi knows whose it is, and offers the one thing to do about it.
import QtQuick
import "../Look"
import "../Parts"
import "../Shared"

Pressable {
    id: thing
    property var store: null
    property var what: null                  // as Worlds makes them: {o, app, many, bytes, name}
    property bool toLeft: false              // its words end at the mark instead of beginning there
    property bool open: false
    readonly property var o: what ? what.o : null
    readonly property bool told: open || hovered || activeFocus || inner.hovered
    signal chosen()
    keyboard: true
    radius: Style.slotRadius
    accessibleName: what ? what.name + ", " + size() + ", " + how() : ""
    implicitWidth: words.width + Style.stepItem * 2
    implicitHeight: words.height + Style.stepTight * 2
    color: told ? Theme.withAlpha(Theme.surface, 0.94) : "transparent"
    border { width: told ? Style.hairline : 0; color: Theme.tint(Style.lineHair) }
    z: told ? 3 : 1
    onClicked: chosen()

    function size() {
        if (!what) return "";
        if (what.app) return o.port ? Words.tr("port {n}", { n: o.port }) : o.title || Words.tr("open");
        return o.whole === false ? Words.tr("over {size}", { size: Words.size(what.bytes) }) : Words.size(what.bytes);
    }
    function how() {
        if (!what || what.many) return "";
        const a = o.s ? store.agent(o.s) : null;
        if (o.how === "left") return Words.tr("left by an agent that has ended");
        if (a === null) return Words.tr("Takumi cannot tell who made it");
        if (what.app) return Words.tr("started by {name}", { name: a.name });
        return o.how === "sure" ? Words.tr("made by {name}", { name: a.name }) : Words.tr("most likely made by {name}", { name: a.name });
    }
    HoverHandler { id: inner }
    Column {
        id: words
        x: Style.stepItem; y: Style.stepTight
        readonly property int side: thing.what && thing.what.app ? (thing.toLeft ? Text.AlignRight : Text.AlignLeft) : Text.AlignHCenter
        width: thing.told ? Sizes.thingWide : Math.min(Sizes.thingWide, Math.max(title.implicitWidth, second.implicitWidth))
        Label { id: title; width: parent.width; horizontalAlignment: words.side; text: thing.what ? thing.what.name : ""; font.pixelSize: Style.caption; elide: Text.ElideMiddle }
        Label { id: second; width: parent.width; horizontalAlignment: words.side; text: thing.size(); font.pixelSize: Style.micro; font.weight: Font.Normal; dim: Style.textDim }
        Label {
            id: third
            visible: thing.told && text !== ""
            width: parent.width; horizontalAlignment: words.side; wrapMode: Text.Wrap; maximumLineCount: 3
            text: thing.how(); font.pixelSize: Style.micro; font.weight: Font.Normal; dim: Style.textDim
        }
        Label {
            visible: thing.told && !!thing.o && thing.o.used === true
            width: parent.width; horizontalAlignment: words.side; wrapMode: Text.Wrap
            text: Words.tr("a program has it open"); font.pixelSize: Style.micro; font.weight: Font.Normal; dim: Style.textDim
        }
        TextAct {
            id: act
            visible: thing.told && !!thing.what && !thing.store.past && (thing.what.app || thing.what.things.some(o => !o.used))
            x: words.side === Text.AlignRight ? parent.width - width : words.side === Text.AlignHCenter ? (parent.width - width) / 2 : -Style.stepItem
            inset: Style.stepItem
            enabled: thing.store.busy === ""
            text: thing.what && thing.what.app ? Words.tr("Quit") : Words.tr("Clear")
            onClicked: { if (thing.what.app) thing.store.quit(thing.o); else thing.store.clear(thing.what.things); }
        }
    }
}
