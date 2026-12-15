// Before a session: what you are focusing on (a line), how long (25, 50, 90 or your own), the kinds you made, and
// one Start. Under it, this week and the last sessions with what they got done. One column, its lines kept short,
// in the middle of the window.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null                 // FocusModel
    property int minutes: 25
    property bool own: false                 // your own length, typed
    property string kind: ""                 // the kind chosen, by name; "" for none
    signal editKind(var k)
    readonly property var chosen: store ? (store.kinds.find(k => k.name === kind) ?? null) : null
    readonly property int length: own ? (Number(ownField.text) || 0) : minutes
    readonly property bool ready: length >= 1 && length <= Sizes.maxMinutes && store && store.busy === ""

    function begin() {
        if (!ready) return;
        store.start(length, intent.text, kind);
    }
    function reset() { intent.clear(); intent.take(); }
    function pick(k) {
        if (kind === k.name) { kind = ""; return; }
        kind = k.name;
        own = [25, 50, 90].indexOf(k.minutes) < 0;
        if (own) ownField.text = String(k.minutes); else minutes = k.minutes;
    }
    function take() { intent.take(); }

    Scroller {
        anchors.fill: parent

        Column {
            id: column
            width: Math.min(page.width - Sizes.pad * 2, Sizes.column)
            x: Math.round((page.width - width) / 2)
            y: Math.max(Sizes.pad, Math.round((page.height - implicitHeight) / 2))
            spacing: Style.stepRegion

            // What you are focusing on: the subject, so it gets the largest type on the page.
            FocusField {
                id: intent
                width: parent.width
                size: Style.title
                hint: Words.tr("What are you focusing on?")
                onAccepted: page.begin()
            }

            // How long.
            Column {
                width: parent.width
                spacing: Style.stepItem
                Label { micro: true; text: Words.tr("How long") }
                Flow {
                    width: parent.width
                    spacing: Style.stepItem
                    Repeater {
                        model: [25, 50, 90]
                        delegate: Chip {
                            required property var modelData
                            number: String(modelData)
                            unit: "min"
                            selected: !page.own && page.minutes === modelData
                            onClicked: { page.own = false; page.minutes = modelData; }
                        }
                    }
                    Chip {
                        word: Words.tr("Your own")
                        visible: !page.own
                        onClicked: { page.own = true; ownField.text = String(page.minutes); ownField.take(); }
                    }
                    FocusField {
                        id: ownField
                        visible: page.own
                        width: Style.space(112)
                        height: Sizes.chip
                        radius: Style.buttonRadius        // as the chips beside it
                        numeric: true
                        maxLength: 3
                        unit: "min"
                        hint: "45"
                        onAccepted: page.begin()
                    }
                }
            }

            // The kinds you made.
            Column {
                width: parent.width
                spacing: Style.stepTight
                Item {
                    width: parent.width
                    height: Sizes.verbSmall
                    Label {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.right: makeKind.left
                        anchors.rightMargin: Style.stepItem
                        micro: true
                        text: Words.tr("Kinds of focus")
                    }
                    Verb {
                        id: makeKind
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        small: true
                        text: Words.tr("Make a kind")
                        onClicked: page.editKind(null)
                    }
                }
                Label {
                    width: parent.width
                    visible: page.store && page.store.kinds.length === 0
                    wrapMode: Text.Wrap
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    text: Words.tr("A kind remembers a way of working: the apps it opens on a workspace of their own, a calmer look, and who may still reach you.")
                }
                Repeater {
                    model: page.store ? page.store.kinds : []
                    delegate: KindRow {
                        required property var modelData
                        width: parent.width
                        kind: modelData
                        store: page.store
                        selected: page.kind === modelData.name
                        onClicked: page.pick(modelData)
                        onEdit: page.editKind(modelData)
                    }
                }
            }

            // The one prominent action, saying what it will do; under it, what happens to your messages.
            Column {
                width: parent.width
                spacing: Style.stepItem
                Verb {
                    width: parent.width
                    primary: true
                    enabled: page.ready
                    text: !page.store ? Words.tr("Start")
                        : page.store.busy === "start" ? Words.tr("Starting…")
                        : page.length >= 1 && page.length <= Sizes.maxMinutes ? Words.tr("Start {length}", { length: page.store.minutesWords(page.length) })
                        : Words.tr("Start")
                    onClicked: page.begin()
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: Style.caption
                    color: page.store && page.store.failed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                    text: !page.store ? ""
                        : page.store.failed ? page.store.said
                        : page.length < 1 || page.length > Sizes.maxMinutes ? Words.tr("A session is 1 to {n} minutes", { n: Sizes.maxMinutes })
                        : page.chosen && !page.chosen.dnd ? Words.tr("Ends at {time} · do not disturb stays as it is", { time: page.store.hm(page.store.clock + page.length * 60) })
                        : Words.tr("Do not disturb until {time} · {who}", { time: page.store.hm(page.store.clock + page.length * 60),
                                                                         who: page.store.through(page.chosen ? page.chosen.allow : []) })
                }
            }

            WeekBars {
                width: parent.width
                store: page.store
            }

            // The last sessions, with what they got done.
            Column {
                width: parent.width
                spacing: Style.stepItem
                visible: page.store && (page.store.week.recent ?? []).length > 0
                Label { micro: true; text: Words.tr("Lately") }
                Repeater {
                    model: page.store ? (page.store.week.recent ?? []) : []
                    delegate: Column {
                        required property var modelData
                        width: parent.width
                        spacing: Style.space(1)
                        Item {
                            width: parent.width
                            height: what.implicitHeight
                            Label {
                                id: what
                                anchors.left: parent.left
                                anchors.right: howLong.left
                                anchors.rightMargin: Style.space(12)
                                text: modelData.intention || Words.tr("Focus")
                            }
                            Amount {
                                id: howLong
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                parts: page.store.parts(modelData.minutes * 60)
                                light: Style.textDim
                            }
                        }
                        Label {
                            width: parent.width
                            visible: (modelData.outcome ?? "") !== ""
                            text: modelData.outcome ?? ""
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                        }
                    }
                }
            }
        }
    }
}
