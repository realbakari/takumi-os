// One result: an accent rail when selected, an icon slot (app icon, stroke icon, signal bars or theme
// swatch), the title with the match lit, a subtitle, then "asks" for rows above risk tier 0, the kind, and
// Alt+n while Alt is held. A row can carry a tone: "busy" (a still rail and the subtitle in the accent: joining; the
// field's sweep is the one thing that moves while it works) or "error" (the subtitle is red: that password did not
// work). A row armed for a second Enter says so in amber: it waits on you.
import QtQuick
import Quickshell
import "../Look"
import "../Look/Rank.js" as Rank
import "../Parts"

Pressable {
    id: row
    required property var modelData
    required property int index
    property bool current: false
    // A group's name says how many rows it holds only when that tells you something: the list holds more than it
    // shows (it scrolls) and the group is more than a glance. Otherwise the number only repeats what you see.
    property bool counted: true
    property bool armed: false
    property bool entering: false            // the Core just opened: come in from the field's side (up at the bottom, down at the top)
    property bool showKey: false             // Alt is held: show this row's Alt+number
    property real inSight: 1                 // how much of it the list shows (Open.qml): it goes as it passes the edge
    property real arrived: 1
    opacity: arrived * inSight * inSight
    transform: Translate { id: rise }
    Component.onCompleted: if (entering && !Style.reduceMotion && index < 9) { arrived = 0; rise.y = Style.coreTop ? -Style.space(8) : Style.space(8); appear.start(); }
    SequentialAnimation {
        id: appear
        PauseAnimation { duration: row.index * Style.stagger }
        ParallelAnimation {
            NumberAnimation { target: row; property: "arrived"; to: 1; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
            NumberAnimation { target: rise; property: "y"; to: 0; duration: Style.enter * 1.4; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut }
        }
    }
    property string query: ""
    // A conversation's row: its question or note wraps onto up to four lines rather than being cut short.
    property bool wrap: false
    property int ordinal: index            // its place among the rows that are not names, for Alt+n
    // Browsing (nothing typed): one line, its title and, dimmer after it, what it is about (brief), with when or how
    // much at its end (aside). A row's words under it come with a search, where they tell results apart, or when they
    // say something about now (press again, working, failed).
    property bool compact: false
    readonly property bool detailed: !compact || armed || busy || modelData.tone === "error"
    // A group's name ("Best match", "Apps"): a small label over its rows, never selected or run.
    readonly property bool isName: !!modelData.header
    signal activated()

    height: isName ? Style.sectionHeight : wrap ? Math.max(Style.rowHeight, words.implicitHeight + Style.space(18)) : detailed ? Style.rowHeight : Style.rowHeightCompact
    enabled: !isName
    accessibleName: [modelData.title, detailed ? detail.text : modelData.brief ?? "", detailed ? "" : modelData.aside ?? "", (modelData.risk ?? 0) > 0 ? Words.tr("Asks first") : ""].filter(s => s).join(". ")
    Accessible.role: isName ? Accessible.Heading : Accessible.Button
    Accessible.selected: current && !isName
    selected: false                          // the list's own highlight sits under the current row
    color: hovered && !current && !isName ? Theme.tint(Style.fillHover) : "transparent"
    onClicked: activated()

    readonly property string appPath: Faces.find(modelData.appIcon)
    readonly property string previewPath: modelData.preview ?? ""
    readonly property bool busy: modelData.tone === "busy"
    readonly property bool hasBars: modelData.bars !== undefined
    function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;"); }
    function fold(s) { return String(s).normalize("NFD").replace(/[\u0300-\u036f]/g, "").toLowerCase(); }
    readonly property string titleMarkup: {
        const t = modelData.title ?? "", q = query.trim();
        if (modelData.kind === "Intent") return "“" + esc(t) + "”";
        if (!q) return esc(t);
        // What lights is what was found (Look/Rank.js): each typed word where it begins a word, accents and hyphens
        // no matter ("rose" in Rosé, "wifi" in Wi-Fi).
        const chars = Array.from(t), read = Rank.read(t), words = Rank.typed(q);
        const lit = new Array(chars.length).fill(false);
        for (const w of words) {
            const at = Rank.stands(read, w);
            for (let k = at; at >= 0 && k < at + w.length; k++) lit[read.from[k]] = true;
        }
        // Found by its initials ("vsc"): the first letters of its words are what you typed, so they light.
        if (!lit.includes(true) && words.length === 1) {
            let n = 0;
            const gap = c => /[\s\-.·_]/.test(c);
            for (let i = 0; i < chars.length && n < words[0].length; i++) {
                if (gap(chars[i]) || (i > 0 && !gap(chars[i - 1]))) continue;   // only where a word starts
                if (fold(chars[i]) !== words[0][n]) break;
                lit[i] = true; n++;
            }
            if (n < words[0].length) lit.fill(false);   // a slip, not initials: nothing lights
        }
        let out = "", inLit = false;
        const accentHex = Theme.hex(Theme.accent);
        for (let i = 0; i < chars.length; i++) {
            if (lit[i] && !inLit) { out += "<font color=\"" + accentHex + "\">"; inLit = true; }
            else if (!lit[i] && inLit) { out += "</font>"; inLit = false; }
            out += esc(chars[i]);
        }
        if (inLit) out += "</font>";
        return out;
    }

    Label {
        id: heading
        visible: row.isName
        anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
        width: Math.min(implicitWidth, Math.max(0, row.width - Style.previewSlotWidth - Style.stepRegion))
        micro: true
        dim: Style.textDim
        text: row.modelData.title ?? ""
    }
    Rectangle {
        visible: row.isName
        anchors { left: heading.right; right: countLabel.left; margins: Style.stepGroup; verticalCenter: heading.verticalCenter }
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Label {
        id: countLabel
        anchors { right: parent.right; rightMargin: Style.stepBlock; verticalCenter: heading.verticalCenter }
        visible: row.isName && row.counted && row.modelData.total > 4
        text: visible ? String(row.modelData.total) : ""
        font.pixelSize: Style.micro
        dim: Style.textMicro
    }

    RowRail {   // working on it: the rail, still (the field's sweep under it is what moves)
        visible: row.busy
    }

    Rectangle {
        id: slot
        visible: !row.isName
        x: Style.space(12)
        anchors.verticalCenter: parent.verticalCenter
        width: row.previewPath ? Style.previewSlotWidth : Style.iconSlot; height: Style.iconSlot; radius: Style.slotRadius
        // A soft tile for line icons. App art, emoji and colour samples have their own silhouette.
        readonly property bool tiled: !row.appPath && !row.modelData.swatch && !row.modelData.char && !row.previewPath
        color: row.previewPath ? Theme.background : !tiled ? "transparent" : row.current ? Theme.accentTint(Style.fillSlotCurrent) : Theme.tint(Style.fillTile)
        Behavior on color { ColorAnimation { duration: Style.recolor } }
        border.width: row.previewPath ? Style.hairline : 0
        border.color: row.current ? Theme.accentTint(Style.rimLit) : Theme.tint(Style.lineHair)
        Image {
            visible: row.previewPath !== ""
            anchors.fill: parent
            anchors.margins: Style.hairline
            source: row.previewPath ? "file://" + row.previewPath : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(Style.previewSlotWidth * 2, Style.iconSlot * 2)
            asynchronous: true
        }
        AppIcon {
            visible: row.appPath !== ""
            anchors.centerIn: parent
            size: Style.space(26)
            source: row.appPath
            name: row.modelData.title ?? ""
        }
        Label {
            visible: !!row.modelData.char
            anchors.centerIn: parent
            text: row.modelData.char ?? ""
            font.pixelSize: Style.space(20)
            elide: Text.ElideNone
        }
        Icon {
            visible: row.appPath === "" && !row.modelData.swatch && !row.hasBars && !row.modelData.char && row.previewPath === ""
            anchors.centerIn: parent
            name: row.modelData.icon ?? "cmd"
            color: row.current ? Theme.accent : Theme.tint(0.72)
        }
        SignalIcon {
            visible: row.hasBars
            anchors.centerIn: parent
            bars: row.modelData.bars ?? 3
            color: row.current ? Theme.accent : Theme.tint(0.72)
        }
        Row {
            visible: !!row.modelData.swatch && row.previewPath === ""
            anchors.centerIn: parent
            spacing: 2
            Repeater {
                model: row.modelData.swatch ?? []
                delegate: Rectangle { required property var modelData; width: Style.space(5); height: Style.space(14); radius: 1.5; color: modelData }
            }
        }
    }

    Column {
        id: words
        visible: !row.isName
        anchors { left: slot.right; leftMargin: Style.space(12); right: trailing.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
        Item {
            width: parent.width; height: title.implicitHeight
            Label {
                id: title
                // The name has the line; what it is about takes what is left, and at least a third when it needs it.
                width: Math.min(implicitWidth, parent.width - (brief.visible ? Math.min(brief.implicitWidth, Math.round(parent.width * 0.3)) + Style.stepGroup : 0))
                text: row.titleMarkup; textFormat: Text.StyledText
                font.pixelSize: Style.subtitle
                font.weight: row.current ? Font.DemiBold : Font.Medium
            }
            Label {
                id: brief
                visible: !row.detailed && text !== ""
                anchors { left: title.right; leftMargin: Style.stepGroup; right: parent.right; baseline: title.baseline }
                text: row.modelData.brief ?? ""
                dim: Style.textDim
            }
        }
        Label {
            id: detail
            width: parent.width
            // Only the first letter goes lower case: "shut down", "get LocalSend". German keeps it: its nouns are capitals.
            readonly property string what: String(row.modelData.title ?? "")
            readonly property string lowered: /^de(_|$)/.test(Words.code) ? what : what.charAt(0).toLowerCase() + what.slice(1)
            text: row.armed ? ((row.modelData.risk ?? 0) >= 2 ? Words.tr("A big change. Press Shift+Enter to {what}", { what: lowered }) : Words.tr("Press Enter again to {what}", { what: lowered }))
                : !row.wrap && row.current && row.modelData.kind === "Intent" ? Words.tr("Press Enter to ask Intent instead") : (row.modelData.subtitle ?? "")
            color: row.armed ? Theme.waitingText : row.busy ? Theme.accent : row.modelData.tone === "error" ? Theme.dangerText : Theme.withAlpha(Theme.foreground, Style.textDim)
            font.pixelSize: row.wrap ? Style.body : Style.caption; visible: text !== "" && (row.detailed || row.wrap)
            font.family: row.modelData.font ?? Style.uiFamily
            wrapMode: row.wrap ? Text.WordWrap : Text.NoWrap
            maximumLineCount: row.wrap ? 4 : 1
        }
    }

    Row {
        id: trailing
        visible: !row.isName
        anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
        spacing: Style.space(10)
        // A command that asks before it changes anything says so in a word, not a badge.
        Label { anchors.verticalCenter: parent.verticalCenter; micro: true; visible: (row.modelData.risk ?? 0) > 0; text: Words.tr("Asks first") }
        Label { anchors.verticalCenter: parent.verticalCenter; visible: !row.detailed && text !== "" && !row.showKey; text: row.modelData.aside ?? ""; font.pixelSize: Style.caption; dim: Style.textFaint }
        Label { anchors.verticalCenter: parent.verticalCenter; micro: true; text: row.modelData.kindSaid || (row.modelData.kind ?? ""); visible: row.modelData.kindShown ?? true }
        Icon {
            visible: !row.showKey && !row.wrap && !!(row.modelData.search || (row.modelData.view && !row.modelData.aside))
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron"
            size: Style.iconSmall
            color: row.current ? Theme.accent : Theme.tint(Style.textMicro)
            transform: Translate {
                x: row.hovered ? Style.stepHair : 0
                Behavior on x { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
            }
        }
        Rectangle {
            visible: row.showKey && row.ordinal < 9
            anchors.verticalCenter: parent.verticalCenter
            width: keyLabel.implicitWidth + Style.space(10); height: Style.space(18); radius: Style.space(5)
            color: "transparent"; border.width: 1; border.color: Theme.tint(0.16)
            Label { id: keyLabel; anchors.centerIn: parent; text: "Alt " + (row.ordinal + 1); font.pixelSize: Style.micro; dim: Style.textDim }   // words: the key's name, as printed on it
        }
    }
}
