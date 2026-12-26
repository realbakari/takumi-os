// One block of a page (lib/guide.py, blocks()): a heading, a paragraph, steps, a list, a table, a note, a command to
// copy, a picture, or a button that opens the Palette with words typed. What belongs to a step is drawn inside it by the
// same file, loaded by its name because a component cannot hold itself.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: part
    property var block: ({})
    property var guide: null                 // GuideModel.qml
    property bool first: false
    property bool inner: false               // inside a step or a list's item
    readonly property string kind: block.t ?? ""
    // At the end of a page, what to read next: every line of the list is a row to press.
    readonly property bool ways: kind === "list" && !inner && (block.items ?? []).length > 0
        && block.items.every(i => i.length === 1 && i[0].t === "p" && i[0].s.length > 0 && i[0].s[0].k === "a")
    readonly property real lead: first ? 0 : kind === "h" ? (block.n > 2 ? Style.stepRegion : Style.space(36)) : inner ? Style.stepItem : Style.stepGroup
    implicitHeight: lead + (face.item ? face.item.implicitHeight : 0)

    function follow(link) {
        if (/^https?:/.test(link)) Quickshell.execDetached(["xdg-open", link]);
        else guide.go(link);
    }

    Loader {
        id: face
        y: part.lead
        width: part.width
        sourceComponent: ({ h: heading, p: paragraph, steps: steps, list: part.ways ? ways : bullets, table: table, note: note, code: code, pic: picture, "try": act })[part.kind] ?? null
    }

    Component {
        id: heading
        Label {
            text: part.block.s
            wrapMode: Text.WordWrap
            font.pixelSize: part.block.n > 2 ? Style.subtitle : Style.heading
            font.weight: Font.DemiBold
            Accessible.role: Accessible.Heading
            Accessible.name: text
        }
    }
    Component {
        id: paragraph
        Prose { spans: part.block.s; onFollowed: link => part.follow(link) }
    }

    // --- Steps: a number in a ring, a hairline from one to the next, so the place in them is found again at a glance.
    Component {
        id: steps
        Column {
            spacing: Style.stepGroup
            Repeater {
                model: part.block.items
                delegate: Item {
                    id: step
                    required property var modelData
                    required property int index
                    width: parent.width
                    height: Math.max(ring.height, holds.height)
                    Rectangle {
                        visible: step.index + 1 < part.block.items.length
                        x: Math.round((ring.width - width) / 2)
                        y: ring.height + Style.stepTight
                        width: Style.hairline
                        height: step.height - ring.height + Style.stepGroup - Style.stepItem
                        color: Theme.tint(Style.lineHair)
                    }
                    Rectangle {
                        id: ring
                        width: Sizes.number; height: width; radius: width / 2
                        color: "transparent"
                        border.width: Style.hairline; border.color: Theme.tint(Style.rimMid)
                        Label { anchors.centerIn: parent; text: step.index + 1; font.pixelSize: Style.caption; font.weight: Font.DemiBold }
                    }
                    Holds {
                        id: holds
                        x: Sizes.number + Style.stepGroup
                        y: Style.stepHair
                        width: parent.width - x
                        blocks: step.modelData
                        guide: part.guide
                    }
                }
            }
        }
    }
    Component {
        id: bullets
        Column {
            spacing: Style.stepSnug
            Repeater {
                model: part.block.items
                delegate: Item {
                    id: bullet
                    required property var modelData
                    width: parent.width
                    height: held.height
                    Rectangle {
                        x: Style.stepTight
                        y: Math.round(Sizes.reading * Sizes.leading / 2 - height / 2)
                        width: Style.space(5); height: width; radius: width / 2
                        color: Theme.tint(Style.textFaint)
                    }
                    Holds { id: held; x: Style.stepRegion; width: parent.width - x; blocks: bullet.modelData; guide: part.guide }
                }
            }
        }
    }
    Component {
        id: ways
        Column {
            spacing: Style.rowGap
            Repeater {
                model: part.block.items
                delegate: WayRow {
                    required property var modelData
                    readonly property var spans: modelData[0].s
                    x: -Style.stepGroup
                    width: parent.width + Style.stepGroup * 2
                    title: spans[0].s
                    says: { const w = spans.slice(1).map(s => s.s).join("").replace(/^[:\s]+/, ""); return w.charAt(0).toUpperCase() + w.slice(1); }
                    onClicked: part.follow(spans[0].h)
                }
            }
        }
    }

    // --- A table: hairlines between the rows, the first column a step stronger. Too narrow for its columns, a row is a few lines.
    Component {
        id: table
        Column {
            id: sheet
            readonly property int columns: part.block.head.length
            readonly property bool stacked: width < Sizes.stackBelow && columns > 1 || width < Sizes.measure * 0.8 && columns > 3
            readonly property real gap: Style.stepBlock
            // As wide as each column's words ask, by their length, none under a fifth.
            readonly property var shares: {
                const longest = part.block.head.map((h, c) => Math.min(60, Math.max(8, ...part.block.rows.map(r => (r[c] ?? []).reduce((n, s) => n + s.s.length, 0)))));
                const sum = longest.reduce((a, b) => a + b, 0), least = 0.8 / columns * 0.8;
                const raw = longest.map(l => Math.max(least, l / sum)), all = raw.reduce((a, b) => a + b, 0);
                return raw.map(r => r / all);
            }
            function wide(c) { return Math.floor((width - gap * (columns - 1)) * shares[c]); }
            Row {
                visible: !sheet.stacked
                spacing: sheet.gap
                bottomPadding: Style.stepSnug
                Repeater {
                    model: part.block.head
                    delegate: Label { required property var modelData; required property int index; width: sheet.wide(index); micro: true; text: modelData.map(s => s.s).join("") }
                }
            }
            Repeater {
                model: part.block.rows
                delegate: Item {
                    id: line
                    required property var modelData
                    width: sheet.width
                    height: cells.height + Style.stepItem * 2
                    Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
                    Grid {
                        id: cells
                        y: Style.stepItem
                        columns: sheet.stacked ? 1 : sheet.columns
                        columnSpacing: sheet.gap
                        rowSpacing: Style.stepTight
                        Repeater {
                            model: line.modelData
                            delegate: Column {
                                id: cell
                                required property var modelData
                                required property int index
                                visible: !sheet.stacked || modelData.length > 0
                                width: sheet.stacked ? sheet.width : sheet.wide(index)
                                Label {
                                    visible: sheet.stacked && cell.index > 0 && sheet.columns > 2
                                    width: parent.width
                                    micro: true
                                    text: (part.block.head[cell.index] ?? []).map(s => s.s).join("")
                                }
                                Prose {
                                    width: parent.width
                                    spans: cell.modelData
                                    size: Style.body
                                    weight: cell.index === 0 ? Font.Medium : Font.Normal
                                    onFollowed: link => part.follow(link)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // --- A note: a rail and a word. Only what can lose work or money is in the waiting colour.
    Component {
        id: note
        Item {
            readonly property bool grave: part.block.kind === "warning"
            implicitHeight: noted.height + Style.stepSnug * 2
            Rectangle {
                width: Style.space(3); height: parent.height; radius: width / 2
                color: parent.grave ? Theme.waiting : Theme.tint(Style.textFaint)
            }
            Column {
                id: noted
                x: Style.stepBlock; y: Style.stepSnug
                width: parent.width - x
                spacing: Style.stepHair
                Label {
                    text: part.block.kind === "warning" ? Words.tr("Be careful") : part.block.kind === "tip" ? Words.tr("Quicker") : Words.tr("Good to know")
                    font.pixelSize: Style.caption
                    font.weight: Font.DemiBold
                    color: part.block.kind === "warning" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                }
                Prose { width: parent.width; spans: part.block.s; onFollowed: link => part.follow(link) }
            }
        }
    }
    Component {
        id: code
        Rectangle {
            implicitHeight: typed.implicitHeight + Style.stepGroup * 2
            radius: Style.rowRadius
            color: Theme.tint(Style.fillField)
            Label {
                id: typed
                anchors { left: parent.left; right: copy.left; margins: Style.stepGroup; top: parent.top }
                text: part.block.s
                tracked: false
                font.family: Style.monoFamily
                font.pixelSize: Style.caption
                font.weight: Font.Normal
                wrapMode: Text.WrapAnywhere
                lineHeight: 1.35
            }
            AppAction {
                id: copy
                property bool done: false
                anchors { right: parent.right; top: parent.top; margins: Style.stepSnug }
                flat: true
                width: Math.max(copyWord.implicitWidth, copiedWord.implicitWidth) + Style.stepGroup * 2
                height: Style.space(30)
                accessibleName: Words.tr("Copy")
                onClicked: { Quickshell.clipboardText = part.block.s; done = true; settle.restart(); }
                Timer { id: settle; interval: Style.codeCopied; onTriggered: copy.done = false }
                Label { id: copyWord; anchors.centerIn: parent; visible: !copy.done; text: Words.tr("Copy"); font.pixelSize: Style.caption }
                Label { id: copiedWord; anchors.centerIn: parent; visible: copy.done; text: Words.tr("Copied"); font.pixelSize: Style.caption }
            }
        }
    }
    Component {
        id: picture
        Column {
            spacing: Style.stepItem
            Image {
                width: parent.width
                height: implicitWidth > 0 ? Math.round(width * implicitHeight / implicitWidth) : 0
                source: part.block.src
                asynchronous: true
                sourceSize.width: Math.round(Sizes.measure * 2)
                Accessible.role: Accessible.Graphic
                Accessible.name: part.block.s
            }
            Label { width: parent.width; text: part.block.s; font.pixelSize: Style.caption; dim: Style.textDim; wrapMode: Text.WordWrap }
        }
    }
    // --- "Open Wi-Fi": the Palette, with the words typed.
    Component {
        id: act
        Item {
            implicitHeight: verb.height
            AppAction {
                id: verb
                height: Style.space(34)
                width: Math.min(parent.width, inside.implicitWidth + Style.stepGroup * 2)
                accessibleName: part.block.s
                onClicked: part.guide.tryOut(part.block.q)
                Row {
                    id: inside
                    anchors.centerIn: parent
                    spacing: Style.stepItem
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: Style.iconSmall }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: part.block.s }
                }
            }
        }
    }
}
