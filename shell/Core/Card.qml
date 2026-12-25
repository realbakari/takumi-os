// A card in the open Core, in place of the rows: a code to scan beside what it is about, and a secret
// that shows only when asked. The first card shares a Wi-Fi network (takumi wifi share --card): point a
// phone's camera at it and the phone joins. Enter, or a press on the dots, shows or hides the password; Esc goes back. While the screen
// is shared (a call, remote help), the code waits behind Enter too: a phone in the call could read it.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: card
    property var info: null        // { kicker, title, detail, secretLabel, secret, qr: ["0101…", …], facts: [[name, value], …], copyLabel, copy }
    property bool reveal: false    // Enter's choice, held by the Palette
    property bool tapped: false    // a press on the dots turns it the other way; a new card starts hidden
    readonly property bool showing: reveal !== tapped
    property bool copied: false    // Enter copied `copy` to the clipboard (a crash's report)
    property bool sharing: false   // the screen is shared now (Niri.qml): the code to scan waits for Enter
    readonly property var rows: info?.qr ?? []
    readonly property bool codeHidden: sharing && !showing && rows.length > 0
    readonly property string secret: info?.secret ?? ""
    readonly property var facts: info?.facts ?? []
    onInfoChanged: { copied = false; tapped = false; }
    readonly property bool whole: info?.whole === true   // the assistant's answer: all of it, and a button to it in Ask
    signal askRequested()
    signal copyRequested()         // its Copy button was pressed (Open.qml copies `copy`, as Enter does)
    implicitHeight: Math.max(Style.cardHeight, words.implicitHeight + Style.space(36))

    // Dark on light whatever the theme, so every phone camera reads it.
    Rectangle {
        id: tile
        visible: card.rows.length > 0 && !card.codeHidden
        x: Style.space(14)
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? Style.qrTile : 0; height: Style.qrTile
        radius: Style.qrRadius
        color: Theme.codePaper
        Canvas {
            id: code
            readonly property int cell: card.rows.length ? Math.max(1, Math.floor((tile.height - Style.space(20)) / card.rows.length)) : 1
            anchors.centerIn: parent
            width: cell * card.rows.length; height: width
            onWidthChanged: requestPaint()
            Connections { target: card; function onRowsChanged() { code.requestPaint(); } }
            onPaint: {
                const ctx = getContext("2d"), rows = card.rows;
                ctx.reset();
                ctx.fillStyle = Theme.codeInk;
                for (let y = 0; y < rows.length; y++)
                    for (let x = 0; x < rows[y].length; x++)
                        if (rows[y][x] === "1") ctx.fillRect(x * cell, y * cell, cell, cell);
            }
        }
    }

    Column {
        id: words
        anchors {
            left: tile.right; leftMargin: tile.visible ? Style.space(22) : Style.space(18)
            right: parent.right; rightMargin: Style.space(18)
            verticalCenter: parent.verticalCenter
        }
        spacing: Style.space(6)
        Label { micro: true; text: Words.tr(card.info?.kicker ?? ""); visible: text !== "" }   // a kind, in the small labels' ink: the accent is kept for the one action
        Label { micro: true; text: Words.tr("Your screen is shared · Enter shows the code"); color: Theme.waitingText; visible: card.codeHidden }   // waits on you, not a failure
        Label { width: parent.width; visible: text !== ""; text: Words.tr(card.info?.title ?? ""); font.pixelSize: Style.title; font.weight: Font.DemiBold }
        Label {
            width: parent.width; text: Words.tr(card.info?.detail ?? ""); dim: card.whole ? 1 : Style.textDim
            wrapMode: Text.WordWrap; maximumLineCount: card.whole ? 14 : 3; elide: Text.ElideRight
        }
        Item { width: 1; height: Style.space(8); visible: card.secret !== "" }
        Label { micro: true; text: Words.tr(card.info?.secretLabel ?? ""); visible: card.secret !== "" }
        Label {
            id: secretText
            visible: card.secret !== ""
            width: parent.width
            // Hidden, it never shows how long the password is. A press shows or hides it, as Enter does.
            text: card.showing ? card.secret : "••••••••••"
            font.family: Style.monoFamily; font.pixelSize: Style.subtitle; font.weight: Font.Normal
            Accessible.role: Accessible.Button
            Accessible.name: card.showing ? Words.tr("Hide the password") : Words.tr("Show the password")
            Accessible.onPressAction: card.tapped = !card.tapped
            MouseArea {
                width: Math.min(parent.width, parent.contentWidth + Style.space(8)); height: parent.height
                cursorShape: Qt.PointingHandCursor
                onClicked: card.tapped = !card.tapped
            }
        }
        Label {
            visible: card.secret !== ""
            width: parent.width; wrapMode: Text.WordWrap
            text: card.showing ? Words.tr("Enter or a press hides it") : card.sharing ? Words.tr("Your screen is shared · Enter or a press shows it") : Words.tr("Enter or a press shows it")
            dim: Style.textFaint; font.pixelSize: Style.caption
        }
        // Facts, name and value in two columns (About this computer).
        Grid {
            visible: card.facts.length > 0
            columns: 2; columnSpacing: Style.space(16); rowSpacing: Style.space(4)
            topPadding: Style.space(4)
            Repeater {
                model: card.facts.length * 2
                delegate: Label {
                    required property int index
                    readonly property var fact: card.facts[Math.floor(index / 2)] ?? ["", ""]
                    text: index % 2 === 0 ? (fact[0] ?? "") : (fact[1] ?? "")
                    wrapMode: index % 2 === 0 ? Text.WordWrap : Text.NoWrap   // a long name in another language wraps in its column
                    dim: index % 2 === 0 ? Style.textMicro : 1
                    font.pixelSize: Style.caption
                    width: index % 2 === 0 ? Style.space(96) : Math.min(implicitWidth, words.width - Style.space(112))
                }
            }
        }
        Item { width: 1; height: Style.space(4); visible: askButton.visible }
        Pressable {
            id: askButton
            visible: card.whole
            raised: true
            width: askLabel.implicitWidth + Style.space(28); height: Style.space(30); radius: height / 2
            accessibleName: askLabel.text
            onClicked: card.askRequested()
            Label { id: askLabel; anchors.centerIn: parent; text: Words.tr("Open in Ask"); font.pixelSize: Style.caption; font.weight: Font.DemiBold }
            Label {
                anchors { left: parent.right; leftMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                text: "Enter"; font.pixelSize: Style.micro; dim: Style.textFaint   // words: the key's name, as printed on it
            }
        }
        // A report to copy (why an app quit): its button, named by the card ("Copy details"); Enter or a press
        // copies it. The button keeps its width when it says "Copied", so nothing beside it moves.
        Item { width: 1; height: Style.space(4); visible: copyButton.visible }
        Pressable {
            id: copyButton
            visible: (card.info?.copy ?? "") !== "" && card.secret === ""
            raised: true
            readonly property string word: Words.tr(card.info?.copyLabel || "Copy")
            width: Style.iconSmall + Style.space(6) + Math.max(wordWidth.width, copiedWidth.width) + Style.space(28)
            height: Style.space(30); radius: height / 2
            accessibleName: card.copied ? Words.tr("Copied") : word
            color: pressed ? Theme.accentTint(0.3) : Theme.accentTint(card.copied ? 0.26 : hovered ? 0.2 : 0.15)
            onClicked: card.copyRequested()
            TextMetrics { id: wordWidth; font: copyLabel.font; text: copyButton.word }
            TextMetrics { id: copiedWidth; font: copyLabel.font; text: Words.tr("Copied") }
            Row {
                anchors.centerIn: parent
                spacing: Style.space(6)
                Icon { anchors.verticalCenter: parent.verticalCenter; name: card.copied ? "check" : "doc"; size: Style.iconSmall; color: Theme.accent }
                Label { id: copyLabel; anchors.verticalCenter: parent.verticalCenter; font.weight: Font.DemiBold; font.pixelSize: Style.caption; color: Theme.accent
                    text: card.copied ? Words.tr("Copied") : copyButton.word }
            }
            Label {
                anchors { left: parent.right; leftMargin: Style.space(10); verticalCenter: parent.verticalCenter }
                text: "Enter"; font.pixelSize: Style.micro; dim: Style.textFaint; visible: !card.copied   // words: the key's name, as printed on it
            }
        }
    }
}
