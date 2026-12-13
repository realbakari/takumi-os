// What can be done with what is chosen, or with the folder itself, at the pointer (the right button) or at the
// item under the keys (the Menu key, Shift+F10). Each act says its key, so the menu teaches the keys. The arrows
// walk it, Enter does it, Escape or a press outside closes it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: menu
    property var store: null
    property bool open: false
    property real atX: 0
    property real atY: 0
    property int at: 0
    property string mode: ""             // "with": the apps that open the file, in place of the acts
    signal closed()
    anchors.fill: parent
    visible: open

    // With something cut in another folder, pasting moves it here; in its own folder there is nothing to paste.
    readonly property string pasteWords: store && store.cut.length && !store.cutIsHere ? Words.tr("Move here") : Words.tr("Paste here")
    readonly property var acts: {
        if (!store || !open) return [];
        const t = store.targets(), one = t.length === 1 ? t[0] : null, out = [];
        const add = (words, keys, act, on) => { if (on !== false) out.push({ words: words, keys: keys, act: act }); };
        if (mode === "with") {
            for (const a of store.withApps) add(a.name, a.default ? Words.tr("now") : "", () => store.openWith(a.id));
            return out;
        }
        if (store.inTrash) {
            if (t.length) add(Words.tr("Put back"), "", () => store.restore());
            return out;
        }
        if (t.length) {
            add(Words.tr("Open"), "Enter", () => store.openChosen());
            add(Words.tr("Open with…"), "", () => { store.readWith(one); menu.mode = "with"; menu.at = 0; menu.open = true; grow.restart(); },
                one !== null && one.kind !== "folder" && one.kind !== "link");
            add(Words.tr("Use as profile picture…"), "", () => store.choosePhoto(), one?.kind === "picture");
            add(Words.tr("Show"), "Space", () => store.togglePeek(), one !== null);
            add(Words.tr("Earlier versions"), "Ctrl+E", () => store.showHistory(), !!store.historyTarget);
            add(Words.tr("Rename"), "F2", () => store.startRename(), one !== null && store.writable);
            add(Words.tr("Cut"), "Ctrl+X", () => store.cutChosen(), store.writable);
            add(Words.tr("Copy"), "Ctrl+C", () => store.clip());
            add(Words.tr("Take out here"), "", () => store.unpack(), store.writable && t.some(i => i.kind === "archive"));
            add(t.length === 1 ? Words.tr("Put in a zip") : Words.tr("Put these in one zip"), "", () => store.zip(), store.writable);
            add(pasteWords, "Ctrl+V", () => store.paste(), store.writable && !store.cutIsHere);
            add(Words.tr("Offer to a phone with Drop"), "", () => store.offer(), t.some(i => i.kind !== "folder"));
            // What other parts of Takumi set up for chosen files, each only where it applies.
            const sends = store.places && Array.isArray(store.places.sends) ? store.places.sends : [];
            const media = t.filter(i => i.kind === "picture" || i.kind === "video");
            const image = one !== null && /\.(img|iso)(\.(xz|zst|gz))?$/i.test(one.name) ? one : null;
            add(Words.tr("Send to…"), "", () => store.hand(["takumi", "share"], t), sends.includes("Send to…"));
            add(Words.tr("Send to phone"), "", () => store.hand(["takumi", "phone", "send"], t), sends.includes("Send to phone"));
            add(Words.tr("Make smaller to send"), "", () => store.hand(["takumi", "share", "shrink"], media), sends.includes("Make smaller to send") && media.length > 0);
            add(Words.tr("Write to a USB stick"), "", () => store.hand(["takumi", "drive", "write"], [image]), sends.includes("Write to a USB stick") && image !== null);
            add(Words.tr("Keep in the side"), "", () => store.keep(store.pathOf(one), true), one !== null && one.kind === "folder");
            add(Words.tr("Move to the Trash"), "Delete", () => store.trash(), store.writable);
        } else {
            add(Words.tr("New folder"), "Ctrl+Shift+N", () => store.newFolder(), store.writable);
            add(pasteWords, "Ctrl+V", () => store.paste(), store.writable && !store.cutIsHere);
            add(Words.tr("Find below this folder"), "Ctrl+F", () => store.startSeek());
            add(store.showHidden ? Words.tr("Leave hidden items out") : Words.tr("Show hidden items"), "Ctrl+H", () => { store.showHidden = !store.showHidden; });
            add(Words.tr("Keep this folder in the side"), "Ctrl+D", () => store.keep(store.folder, true));
        }
        if (store.undos.length) add(Words.tr("Take back"), "Ctrl+Z", () => store.undo());
        return out;
    }
    // From the pointer it grows from where it was opened; from the keys it is simply there, as keys want.
    function show(x, y, keyed) {
        const point = mapFromItem(null, x, y);
        atX = point.x; atY = point.y; at = 0; mode = ""; open = true;
        if (keyed) { grow.stop(); card.scale = 1; card.opacity = 1; } else grow.restart();
        const t = store ? store.targets() : [];
        if (t.length === 1 && t[0].kind !== "folder" && t[0].kind !== "link" && !store.inTrash) store.readWith(t[0]);
    }
    function shut() { open = false; closed(); }
    function back() { if (mode !== "") { mode = ""; at = 0; } else shut(); }   // Escape: out of Open with, then away
    function walk(by) { if (acts.length) at = (at + by + acts.length) % acts.length; }
    function choose() { const a = acts[at]; shut(); if (a) a.act(); }

    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onPressed: menu.shut() }

    Rectangle {
        id: card
        x: Math.min(menu.atX, menu.width - width - Style.stepItem)
        y: Math.min(menu.atY, menu.height - height - Style.stepItem)
        width: Sizes.menuWidth
        height: column.implicitHeight + Style.stepTight * 2
        // Its corners hold the rows' corners: the rows' radius and the padding between.
        radius: Style.slotRadius + Style.stepTight
        // It grows from the point it was opened at, the corner nearest that point staying put.
        transformOrigin: x < menu.atX - 1 ? (y < menu.atY - 1 ? Item.BottomRight : Item.TopRight)
                                          : (y < menu.atY - 1 ? Item.BottomLeft : Item.TopLeft)
        ParallelAnimation {
            id: grow
            NumberAnimation { target: card; property: "scale"; from: Style.popFrom; to: 1; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
            NumberAnimation { target: card; property: "opacity"; from: 0; to: 1; duration: Style.calmFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
        }
        color: Theme.surface
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        Elevation { anchors.fill: parent; radius: parent.radius; level: 16; z: -1 }
        Column {
            id: column
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepTight }
            Repeater {
                model: menu.acts
                Pressable {
                    id: act
                    required property var modelData
                    required property int index
                    width: column.width
                    height: Sizes.menuRow
                    radius: Style.slotRadius
                    selected: menu.at === index
                    accessibleName: modelData.words
                    onClicked: { menu.at = index; menu.choose(); }
                    Label { anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter } text: act.modelData.words }
                    Label {
                        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: act.modelData.keys
                        font.family: Style.monoFamily
                        font.pixelSize: Style.micro
                        dim: Style.textFaint
                    }
                }
            }
            // Open with, before its answer, or with none.
            Label {
                visible: menu.mode === "with" && menu.acts.length === 0
                width: column.width
                leftPadding: Style.stepItem; rightPadding: Style.stepItem; topPadding: Style.stepTight; bottomPadding: Style.stepTight
                text: menu.store && menu.store.withReading ? Words.tr("Reading…") : Words.tr("No app here says it opens this")
                wrapMode: Text.WordWrap
                font.pixelSize: Style.caption
                dim: Style.textFaint
            }
            // Acts left out are not hidden without a word: a folder that is not this person's says so.
            Label {
                visible: menu.mode === "" && menu.store !== null && !menu.store.writable && !menu.store.inTrash
                width: column.width
                leftPadding: Style.stepItem; rightPadding: Style.stepItem; topPadding: Style.stepTight; bottomPadding: Style.stepTight
                text: Words.tr("This folder is not yours to change: renaming, pasting and the Trash are not here")
                wrapMode: Text.WordWrap
                font.pixelSize: Style.caption
                dim: Style.textFaint
            }
        }
    }
}
