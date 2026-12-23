// Ask's Models page (Ctrl+3): the models the assistant can run on this computer, read against this computer.
// Each model is a lane: its name and readings at the left, its buttons at the right, and between them one scale of
// gigabytes shared by every lane, logarithmic (1, 10, 100 GB) so a 3 GB computer and a 70 GB model are both
// readable. A lane's bar is as long as the memory the model holds when it runs; three lines cross the scale, and
// only the scale, where this computer's limits really are: the graphics card's own memory, the share of the
// memory a model may take (lib/models.sh, models_share), and all of it. A bar is solid when the model is on this
// computer and an outline when it is not; one downloading fills as it comes; the part past what this computer can
// give it is a faint hairline. Grey throughout: the accent marks one model, the one the assistant uses, or else
// the one suggested here. Too big is a fact, not a failure, so nothing here is red but a command that failed.
// Everything comes from takumi model --json; every change is a takumi model command, run through the window's
// conversation so its questions (the download's size) are asked here.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"

Item {
    id: page
    property Talk talk: null
    property var reading: null          // takumi model --json: {computer, models, loaded}
    property bool readFailed: false
    property string readWhy: ""
    property string asked: ""           // the model a command was started for, while it runs
    property string confirmDelete: ""   // the model whose Delete was pressed once
    signal run(var argv, string name)

    readonly property var pc: reading ? reading.computer : null
    readonly property var models: reading ? reading.models : []
    readonly property var loaded: reading ? reading.loaded : []
    readonly property bool busy: talk !== null && talk.live
    // The scale: 1 GB to the power of ten above all the memory and the largest model.
    readonly property real most: Math.pow(10, Math.ceil(Math.log10(Math.max(pc ? pc.memory_gb : 0, ...models.map(m => m.memory_gb), 10))))
    readonly property var ticks: { const t = []; for (let v = 1; v <= most; v *= 10) t.push(v); return t; }
    // The one model the accent marks: the one in use, else the one suggested.
    readonly property string lit: (models.find(m => m.using) ?? models.find(m => m.best))?.name ?? ""
    readonly property var smallest: models.length ? models.reduce((a, b) => a.memory_gb <= b.memory_gb ? a : b) : null
    readonly property bool noneFits: models.length > 0 && models.every(m => m.fits === "no")
    readonly property real room: pc ? pc.room_gb : 0   // the most a model may hold without the card (lib/models.sh)

    function read() { if (!reader.running) reader.running = true; }
    function title(n) { const m = models.find(x => x.name === n); return m ? m.title : n; }
    function gb(v) { return Words.tr("{n} GB", { n: Words.figure(Math.round(v * 10) / 10) }); }
    function at(v, w) { return Math.round(Math.max(0, Math.min(1, Math.log10(Math.max(v, 1)) / Math.log10(most))) * w); }

    onVisibleChanged: if (visible) read()
    Component.onCompleted: read()
    Timer { interval: AskStyle.modelsEvery; running: page.visible; repeat: true; onTriggered: page.read() }
    Connections {
        target: page.talk
        function onFinished() { page.asked = ""; page.read(); }
    }
    Timer { id: forget; interval: AskStyle.deleteWindow; onTriggered: page.confirmDelete = "" }

    Process {
        id: reader
        command: ["takumi", "model", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const next = JSON.parse(text);
                    if (JSON.stringify(next) !== JSON.stringify(page.reading)) page.reading = next;
                    page.readFailed = false;
                } catch (e) { page.readFailed = !page.reading; }
            }
        }
        stderr: StdioCollector { id: readerErr }
        // Never "Reading this computer…" for ever: a failed reading says so, with the reason, and Try again.
        onExited: (code, status) => { if (code !== 0 && !page.reading) { page.readFailed = true; page.readWhy = (readerErr.text || "").trim().split("\n")[0]; } }
    }

    Scroller {
        id: viewport
        visible: !page.readFailed || page.reading !== null
        anchors { fill: parent; leftMargin: AskStyle.pad; rightMargin: AskStyle.pad }

        Column {
            id: body
            y: AskStyle.pad
            width: Math.min(AskStyle.modelsColumn, viewport.width)
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.stepBlock

            // --- This computer, and what is loaded now ---
            Column {
                width: parent.width
                spacing: Style.stepTight
                Label {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    font.pixelSize: Style.title
                    font.weight: Font.DemiBold
                    text: !page.pc ? Words.tr("Reading this computer…")
                        : page.pc.card !== "" ? Words.tr("{mem} of memory and a graphics card with {card} of its own", { mem: page.gb(page.pc.memory_gb), card: page.gb(page.pc.card_gb) })
                        : Words.tr("{mem} of memory, and no graphics card of its own", { mem: page.gb(page.pc.memory_gb) })
                }
                Label {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    dim: Style.textDim
                    text: page.loaded.length > 0
                        ? Words.tr("Loaded now: {what}. It lets go after five idle minutes.", { what: page.loaded.map(l => page.title(l.name) + ", " + page.gb(l.gb) + (l.on_card_gb > 0 ? Words.tr(" ({card} on the card)", { card: page.gb(l.on_card_gb) }) : "")).join(" · ") })
                        : Words.tr("Nothing is loaded. A model loads when you ask it something, and lets go after five idle minutes. Nothing you ask it leaves this computer.")
                }
                Label {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    visible: page.noneFits && page.smallest !== null
                    dim: Style.textDim
                    text: page.smallest ? Words.tr("None of these fits here: the smallest holds {small}, and a model may take {room} of this computer’s memory.", { small: page.gb(page.smallest.memory_gb), room: page.gb(page.room) }) : ""
                }
            }

            // --- The scale, its limits, and a lane for each model ---
            Item {
                id: chart
                width: parent.width
                height: scaleTop.height + lanes.height + scaleFoot.height
                // The scale's column: between the words and the buttons, the same on every lane.
                readonly property bool stacked: width < AskStyle.modelWords + AskStyle.modelActions + Style.space(190)
                readonly property real barLeft: stacked ? 0 : AskStyle.modelWords + Style.stepRegion
                readonly property real barWidth: stacked ? width : width - barLeft - AskStyle.modelActions - Style.stepRegion

                // The limits, each named over the scale, its line down through the scale's column only.
                Item {
                    id: scaleTop
                    width: parent.width
                    height: (Style.micro + Style.stepSnug) * (page.pc && page.pc.card !== "" ? 3 : 2)
                    Repeater {
                        model: page.pc ? [
                            { v: page.pc.card_gb, words: Words.tr("graphics card {gb}", { gb: page.gb(page.pc.card_gb) }), dim: Style.textDim, show: page.pc.card !== "" },
                            { v: page.room, words: Words.tr("a model’s room {gb}", { gb: page.gb(page.room) }), dim: Style.textDim, show: true },
                            { v: page.pc.memory_gb, words: Words.tr("memory {gb}", { gb: page.gb(page.pc.memory_gb) }), dim: Style.textFaint, show: true }
                        ].filter(l => l.show) : []
                        delegate: Item {
                            id: limit
                            required property var modelData
                            required property int index
                            x: chart.barLeft + page.at(modelData.v, chart.barWidth)
                            Rectangle {
                                y: limitWords.y + limitWords.height + Style.stepHair
                                width: Style.hairline
                                height: scaleTop.height + (chart.stacked ? 0 : lanes.height) - y
                                color: Theme.withAlpha(Theme.foreground, limit.modelData.dim * Style.lineHair * 2)
                            }
                            Label {
                                id: limitWords
                                y: limit.index * (Style.micro + Style.stepSnug)
                                x: Math.min(0, chart.width - limit.x - width)
                                micro: true
                                font.family: Style.monoFamily
                                text: limit.modelData.words
                                dim: limit.modelData.dim
                            }
                        }
                    }
                }

                Column {
                    id: lanes
                    anchors.top: scaleTop.bottom
                    width: parent.width
                    Repeater {
                        model: page.models
                        delegate: Item {
                            id: lane
                            required property var modelData
                            required property int index
                            readonly property var m: modelData
                            readonly property bool lit: page.lit === m.name
                            readonly property bool going: page.asked === m.name && page.busy && page.talk.progress >= 0
                            readonly property color ink: lit ? Theme.accent
                                : Theme.withAlpha(Theme.foreground, m.fits === "no" ? Style.textFaint : m.fits === "memory" && !m.quick ? Style.textMicro : Style.textDim)
                            readonly property real buttonsHeight: actions.implicitHeight > 0 ? actions.implicitHeight + Style.stepSnug : 0
                            width: lanes.width
                            height: chart.stacked ? Style.stepGroup * 2 + words.implicitHeight + buttonsHeight + AskStyle.modelBar + Style.stepBlock
                                : Math.max(AskStyle.modelLane, Math.max(words.implicitHeight, actions.implicitHeight) + Style.stepGroup * 2)

                            Rectangle {   // lanes are told apart by a hairline, not by boxes
                                visible: lane.index > 0
                                width: parent.width; height: Style.hairline
                                color: Theme.tint(Style.lineHighlight)
                            }

                            Column {
                                id: words
                                y: chart.stacked ? Style.stepGroup : Math.round((lane.height - height) / 2)
                                width: chart.stacked ? lane.width : chart.barLeft - Style.stepRegion
                                spacing: Style.stepHair
                                Flow {
                                    width: parent.width
                                    spacing: Style.stepSnug
                                    Label {
                                        id: name
                                        text: lane.m.title
                                        color: lane.m.fits === "no" ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.foreground
                                    }
                                    Label {
                                        visible: lane.lit
                                        micro: true
                                        text: lane.m.using ? Words.tr("the assistant uses it") : Words.tr("suggested here")
                                        color: Theme.accent
                                    }
                                }
                                Label {
                                    width: parent.width
                                    font.pixelSize: Style.caption
                                    dim: Style.textDim
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideNone
                                    text: lane.going ? page.talk.note
                                        : [lane.m.fits === "card" ? Words.tr("runs on the graphics card")
                                           : lane.m.fits === "memory" ? (lane.m.quick ? Words.tr("runs in memory") : Words.tr("runs in memory, slowly"))
                                           : Words.tr("too big for this computer"),
                                           Words.tr("holds {gb}", { gb: page.gb(lane.m.memory_gb) }),
                                           Words.tr("{b}B active", { b: lane.m.active_b }),
                                           Words.tr("reads {k}K", { k: lane.m.context_k }),
                                           lane.m.installed ? Words.tr("on this computer") : Words.tr("{gb} to download", { gb: page.gb(lane.m.download_gb) })].join(" · ")
                                }
                            }

                            // The bar: how much memory it holds, on the shared scale.
                            Item {
                                id: track
                                x: chart.barLeft
                                width: chart.barWidth
                                y: chart.stacked ? Style.stepGroup * 2 + words.implicitHeight + lane.buttonsHeight : Math.round((lane.height - height) / 2)
                                height: AskStyle.modelBar
                                // In the compact layout a full-height line would cross the text.
                                Repeater {
                                    model: chart.stacked && page.pc ? [page.room, page.pc.memory_gb, page.pc.card_gb] : []
                                    Rectangle {
                                        required property real modelData
                                        visible: modelData > 0
                                        x: page.at(modelData, track.width)
                                        y: -Style.stepTight
                                        width: Style.hairline
                                        height: track.height + 2 * Style.stepTight
                                        color: Theme.tint(Style.lineHair * 2)
                                    }
                                }
                                readonly property real fit: page.at(Math.min(lane.m.memory_gb, Math.max(page.room, page.pc && page.pc.card !== "" ? page.pc.card_gb : 0)), width)
                                readonly property real full: page.at(lane.m.memory_gb, width)
                                Rectangle {   // what fits, solid when it is here, an outline when it is not
                                    width: Math.max(height, track.fit)
                                    height: parent.height
                                    radius: height / 2
                                    color: lane.m.installed ? lane.ink : "transparent"
                                    border.width: lane.m.installed ? 0 : Style.hairline
                                    border.color: lane.ink
                                }
                                Rectangle {   // a download coming in fills the outline
                                    visible: lane.going
                                    width: Math.max(height, track.full * page.talk.progress)
                                    height: parent.height
                                    radius: height / 2
                                    color: lane.ink
                                    Behavior on width { NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
                                }
                                Rectangle {   // past what this computer can give it: a faint hairline to where it would end
                                    visible: track.full > track.fit
                                    x: track.fit
                                    width: track.full - track.fit
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: Style.hairline
                                    color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                                }
                                Rectangle {   // and a tick where it ends
                                    visible: track.full > track.fit
                                    x: track.full - width
                                    width: Style.hairline; height: parent.height
                                    color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                                }
                            }

                            // What can be done with it.
                            Flow {
                                id: actions
                                width: chart.stacked ? lane.width : AskStyle.modelActions
                                x: lane.width - width
                                layoutDirection: chart.stacked ? Qt.LeftToRight : Qt.RightToLeft
                                y: chart.stacked ? words.y + words.height + (height ? Style.stepSnug : 0) : Math.round((lane.height - height) / 2)
                                spacing: Style.stepTight
                                AskButton {
                                    visible: !lane.m.installed && lane.m.fits !== "no"
                                    text: Words.tr("Get · {gb}", { gb: page.gb(lane.m.download_gb) })
                                    primary: lane.m.best
                                    enabled: !page.busy
                                    onClicked: { page.asked = lane.m.name; page.run(["takumi", "model", "get", lane.m.name], lane.m.name); }
                                }
                                AskButton {
                                    visible: lane.m.installed && !lane.m.using
                                    text: Words.tr("Use")
                                    enabled: !page.busy
                                    onClicked: { page.asked = lane.m.name; page.run(["takumi", "model", "use", lane.m.name], lane.m.name); }
                                }
                                AskButton {
                                    visible: lane.m.installed
                                    text: page.confirmDelete === lane.m.name ? Words.tr("Delete {gb}?", { gb: page.gb(lane.m.download_gb) }) : Words.tr("Delete")
                                    enabled: !page.busy
                                    onClicked: {
                                        if (page.confirmDelete !== lane.m.name) { page.confirmDelete = lane.m.name; forget.restart(); return; }
                                        page.confirmDelete = "";
                                        page.asked = lane.m.name;
                                        page.run(["takumi", "model", "remove", lane.m.name], lane.m.name);
                                    }
                                }
                            }
                        }
                    }
                }

                // The scale's numbers, under the lanes.
                Item {
                    id: scaleFoot
                    anchors.top: lanes.bottom
                    width: parent.width
                    height: Style.micro + Style.stepSnug
                    Repeater {
                        model: page.ticks
                        delegate: Label {
                            required property var modelData
                            y: Style.stepSnug
                            x: Math.min(chart.width - width, chart.barLeft + page.at(modelData, chart.barWidth) - (modelData === 1 ? 0 : width / 2))
                            micro: true
                            font.family: Style.monoFamily
                            dim: Style.textFaint
                            text: Words.tr("{n} GB", { n: modelData })
                        }
                    }
                }
            }

            // --- The conversation's question or last word, for a command started here ---
            Column {
                width: parent.width
                spacing: Style.stepSnug
                visible: page.talk !== null && page.talk.meta.kind === "model" && (page.talk.question !== null || page.talk.said !== "" || page.talk.note !== "")
                Label {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: !page.talk ? "" : page.talk.question ? page.talk.question.prompt : page.talk.live ? page.talk.note : page.talk.said
                    color: page.talk && page.talk.ended && page.talk.code !== 0 && !page.talk.declined ? Theme.dangerText : Theme.foreground
                }
                Row {
                    visible: page.talk !== null && page.talk.question !== null && page.talk.question.kind === "confirm"
                    spacing: Style.stepTight
                    AskButton { text: Words.tr("Yes"); primary: true; onClicked: page.talk.reply("yes") }
                    AskButton { text: Words.tr("No"); onClicked: page.talk.reply("no") }
                }
                AskButton {
                    visible: page.busy
                    text: Words.tr("Stop")
                    onClicked: page.talk.stop()
                }
            }

            Label {
                width: parent.width
                wrapMode: Text.WordWrap
                font.pixelSize: Style.caption
                dim: Style.textFaint
                text: Words.tr("Models come from ollama.com and run in Ollama, on this computer only. The list is Takumi’s: models that call tools, which is how the assistant acts. takumi model says the same in a terminal.")
            }
        }
    }
    ReadFailed {
        anchors.centerIn: parent
        visible: page.readFailed && page.reading === null
        title: Words.tr("Could not read this computer")
        why: page.readWhy
        onRetry: { page.readFailed = false; page.read(); }
    }
}
