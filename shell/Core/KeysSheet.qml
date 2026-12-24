// Native shortcut cheat sheet inside the Core (Super+K or Super+Shift+/). Grouped by how Takumi works:
// the Core, the Strip, Harmony (Mac-style app keys), capture and system. Esc closes; typing anything opens
// the Palette with what you typed. See docs/shell.md and docs/harmony-keys.md.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

FocusScope {
    id: sheet
    required property var core
    property bool active: false
    property int most: Style.coreSurface   // the room it has on this screen (Core.qml)
    implicitWidth: Style.keysWidth
    implicitHeight: Math.min(most, column.implicitHeight + Style.space(32))

    onActiveChanged: if (active) Qt.callLater(() => { if (sheet.active) sheet.forceActiveFocus(); })

    readonly property string mod: Quickshell.env("TAKUMI_SESSION_MOD") === "Alt" ? "Alt" : "Super"
    readonly property var groups: [
        {
            name: Words.tr("The Core"),
            items: [
                { key: sheet.mod + " Space", d: Words.tr("Open Palette") },
                { key: Words.tr("Hold Super Space").replace("Super", sheet.mod), d: Words.tr("Talk to Takumi") },
                { key: sheet.mod + " I", d: Words.tr("Quick settings") },
                { key: sheet.mod + " K", d: Words.tr("Shortcut sheet") },
                { key: sheet.mod + " P", d: Words.tr("Clipboard history") },
                { key: sheet.mod + " .", d: Words.tr("Emoji & symbols") },
                { key: sheet.mod + " Shift Space", d: Words.tr("Act on notice") },
                { key: sheet.mod + " Esc", d: Words.tr("Clear notices") }
            ]
        },
        {
            name: Words.tr("The Strip"),
            items: [
                { key: sheet.mod + " ← →", d: Words.tr("Move along strip") },
                { key: sheet.mod + " ↑ ↓", d: Words.tr("Column or workspace") },
                { key: sheet.mod + " 1…9", d: Words.tr("Go to workspace") },
                { key: sheet.mod + " R", d: Words.tr("Cycle column width") },
                { key: sheet.mod + " M", d: Words.tr("Maximize column") },
                { key: sheet.mod + " G", d: Words.tr("Column as tabs") },
                { key: sheet.mod + " O", d: Words.tr("Overview") },
                { key: sheet.mod + " Shift O", d: Words.tr("Find a window by typing") },
                { key: sheet.mod + " Tab", d: Words.tr("Recent windows") },
                { key: sheet.mod + " Ctrl ↑", d: Words.tr("Float window") },
                { key: sheet.mod + " Shift P", d: Words.tr("Pop window out") }
            ]
        },
        {
            name: Words.tr("Harmony (every app)"),
            items: [
                { key: "Super C · V · X", d: Words.tr("Copy, paste, cut") },
                { key: "Super Z · Shift Z", d: Words.tr("Undo, redo") },
                { key: "Super A · S · F", d: Words.tr("Select all, save, find") },
                { key: "Super W · T · N", d: Words.tr("Close tab, new tab, window") },
                { key: sheet.mod + " Q", d: Words.tr("Close window") }
            ]
        },
        {
            name: Words.tr("Apps, capture & sound"),
            items: [
                { key: sheet.mod + " Return", d: Words.tr("Terminal") },
                { key: sheet.mod + " B · E", d: Words.tr("Browser, Files") },
                { key: sheet.mod + " Shift 3 · 4 · 5", d: Words.tr("Screen, area, window shot") },
                { key: sheet.mod + " Shift 6 · 7", d: Words.tr("Record · Shot & mark up") },
                { key: sheet.mod + " H", d: Words.tr("Voice dictation") },
                { key: sheet.mod + " L", d: Words.tr("Lock screen") },
                { key: "Shift Mute · Alt Mute", d: Words.tr("Next output · Mute mic") }
            ]
        }
    ]

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { core.close(); event.accepted = true; }
        else if (scroll.key(event)) event.accepted = true;
        else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            core.search(event.text);
            event.accepted = true;
        }
    }

    // Longer than its room (a language with longer words, a larger text size), it scrolls.
    DeckScroll {
        id: scroll
        tall: column.height + Style.space(32)
        Column {
            id: column
            x: Style.space(18); y: Style.space(16)
            width: parent.width - Style.space(36)
            spacing: Style.space(14)

            Item {
                width: parent.width; height: Math.max(Style.space(36), headWords.implicitHeight)
                Column {
                    id: headWords
                    anchors { left: parent.left; right: searchAll.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                    spacing: Style.space(2)
                    Label { width: parent.width; text: Words.tr("Keys"); font.pixelSize: Style.heading; font.weight: Font.DemiBold }
                    Label { width: parent.width; wrapMode: Text.WordWrap; text: Words.tr("Super works like Command in every app · Type anything to search"); font.pixelSize: Style.caption; dim: Style.textDim }
                }
                Pressable {
                    id: searchAll
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    width: searchLbl.implicitWidth + Style.space(20); height: Style.space(30); radius: height / 2
                    raised: true; accessibleName: Words.tr("Search all shortcuts")
                    color: pressed ? Theme.tint(Style.fillPressed) : hovered ? Theme.tint(0.11) : Theme.tint(0.06)
                    onClicked: sheet.core.search("keys")
                    Label { id: searchLbl; anchors.centerIn: parent; text: Words.tr("Search all"); font.pixelSize: Style.caption; color: Theme.accent }
                }
            }

            // Two columns, each its own stack: the Core with the apps, the Strip with Harmony, about as long as each other.
            Row {
                id: halves
                width: parent.width
                spacing: Style.space(18)
                Repeater {
                    model: [[sheet.groups[0], sheet.groups[3]], [sheet.groups[1], sheet.groups[2]]]
                    delegate: Column {
                        id: half
                        required property var modelData
                        width: (halves.width - halves.spacing) / 2
                        spacing: Style.space(14)
                        Repeater {
                            model: half.modelData
                            delegate: Column {
                                required property var modelData
                                width: half.width
                                spacing: Style.space(5)
                                Label { micro: true; text: modelData.name }   // a group's name: the small labels' ink, not the accent
                                Repeater {
                                    model: modelData.items
                                    delegate: Item {
                                        required property var modelData
                                        width: parent.width; height: Math.max(Style.space(24), doesLabel.implicitHeight + Style.space(4))
                                        // What a key does wraps when the language says it longer; the key itself stays on one line.
                                        Label {
                                            id: doesLabel
                                            anchors { left: parent.left; right: keyPill.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
                                            text: modelData.d; wrapMode: Text.WordWrap
                                            font.pixelSize: Style.caption; dim: Style.textDim
                                        }
                                        Rectangle {
                                            id: keyPill
                                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                            width: keyText.implicitWidth + Style.space(12); height: Style.space(20)
                                            radius: Style.space(5)
                                            color: Theme.tint(Style.fillField)
                                            border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
                                            Label {
                                                id: keyText
                                                anchors.centerIn: parent
                                                text: modelData.key
                                                font.family: Style.monoFamily; font.pixelSize: Style.micro; font.weight: Font.Medium
                                                color: Theme.foreground
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
