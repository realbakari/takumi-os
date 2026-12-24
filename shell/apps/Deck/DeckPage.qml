// The Audio Deck's one page, read left to right as sound travels: the apps that play, each with its own fader;
// the output as it sounds now, a trace of the last twelve seconds with its peak in decibels and the output's
// own fader; and where it goes, the output in use lit and tied to the trace. Under them: the microphones, what
// the media keys control, and who hears the microphone. One sentence in the window's bar, beside the name, says
// all of it (said(), deck.qml). A window too narrow for three columns puts the trace on top, and who listens
// under the microphones; the foot grows to hold them, and the apps above it end at its rule. With no output,
// or no answer from the sound server, there is no trace to draw: the well says so instead. Every mark is a
// reading (DeckModel.qml). See docs/deck.md.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null
    readonly property bool wide: width >= Sizes.stackBelow
    readonly property int side: Math.max(Sizes.sideMin, Math.min(Sizes.sideMax, Math.round(width * Sizes.sideShare)))
    readonly property int gap: Style.stepRegion
    readonly property int half: Math.round((width - gap) / 2)

    function names(list) {
        const apps = [];
        for (const p of list) if (!apps.includes(p.app)) apps.push(p.app);
        if (apps.length === 1) return apps[0];
        if (apps.length === 2) return Words.tr("{a} and {b}", { a: apps[0], b: apps[1] });
        return Words.n(apps.length - 1, "{a} and {n} other", "{a} and {n} others").replace("{a}", apps[0]);
    }
    function said() {
        if (!store) return "";
        if (store.failed !== "") return store.failed;
        if (store.hint !== "") return store.hint;
        if (!store.loaded) return "";
        if (!store.running) return Words.tr("Sound is not running on this computer");
        const out = store.out, apps = store.sounding, parts = [];
        const many = apps.length > 0 && names(apps) !== apps[0].app;
        if (!out) parts.push(Words.tr("No output to play through"));
        else if (apps.length === 0) parts.push(Words.tr("Nothing is playing · {out} is at {n}%", { out: out.plain, n: out.percent }) + (out.muted ? Words.tr(", muted") : ""));
        else parts.push((many ? Words.tr("{who} are playing to {out} at {n}%", { who: names(apps), out: out.plain, n: out.percent })
                              : Words.tr("{who} is playing to {out} at {n}%", { who: names(apps), out: out.plain, n: out.percent })) + (out.muted ? Words.tr(", muted") : ""));
        const ears = store.listening;
        parts.push(ears.length === 0 ? Words.tr("nothing hears the microphone")
                 : names(ears) !== ears[0].app ? Words.tr("{who} hear the microphone", { who: names(ears) }) : Words.tr("{who} hears the microphone", { who: names(ears) }));
        return parts.join(" · ");
    }

    // A small press: mute, the media keys.
    component Act: Pressable {
        id: act
        keyboard: true
        property string glyph: ""
        property string words: ""
        width: words !== "" ? actWords.implicitWidth + Style.stepGroup * 2 : Sizes.verb
        height: Sizes.verb
        radius: Math.min(height / 2, Style.buttonRadius)
        accessibleName: words !== "" ? words : glyph
        // Muted or not, the glyph says it in dim ink: amber is kept for what waits on you.
        Icon { visible: act.words === ""; anchors.centerIn: parent; name: act.glyph; size: Style.icon; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
        Label { id: actWords; visible: act.words !== ""; anchors.centerIn: parent; text: act.words; font.pixelSize: Style.caption; dim: act.enabled ? 1.0 : Style.textFaint }
    }
    component Head: Label { micro: true; dim: Style.textMicro }
    component Empty: Label { font.pixelSize: Style.caption; dim: Style.textFaint; wrapMode: Text.WordWrap }

    readonly property int bodyTop: 0     // the name and the sentence are in the window's bar (deck.qml)
    // The foot: three columns wide; narrow, two, with who listens under the microphones, as tall as they need.
    readonly property int footTall: wide ? Math.max(Sizes.foot, Style.stepBlock + Math.max(micBox.used, earBox.used) + Style.stepBlock)
        : Math.max(Sizes.foot, Style.stepBlock + micBox.used + Style.stepRegion + earBox.used + Style.stepBlock)
    readonly property int bodyTall: height - bodyTop - footTall - Style.stepRegion
    // The least it can be drawn in: stacked, the trace, one app or two outputs, and the foot; wide, the trace beside
    // them. In a lower window (large text on a small screen, half a column) it is this tall and scrolls (deck.qml).
    readonly property int least: (wide ? Sizes.traceMin + figures.height - Sizes.band : Sizes.traceMin + figures.height + Style.stepRegion + Sizes.strip + Style.stepRegionWide)
                                 + Style.stepRegion + footTall

    // --- The apps that play ---
    Item {
        id: playingBox
        x: 0
        y: page.wide ? page.bodyTop : traceBox.y + traceBox.height + Style.stepRegion
        width: page.wide ? page.side : page.half
        // Its foot is the rule's: however tall the foot grows, no strip reaches the microphones.
        height: Math.max(0, rule.y - Style.stepRegion - y)
        Head { id: playingHead; text: Words.tr("Playing") }
        Empty {
            anchors { top: playingHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.playing.length === 0
            text: Words.tr("An app that plays shows here, with its own fader.")
        }
        // More apps than fit scroll, and stop at the ends.
        Item {
            id: strips
            readonly property int ring: Style.focusGap + Style.focusWidth      // room for a focus ring inside the cut
            anchors { top: playingHead.bottom; topMargin: Style.stepItem - ring; left: parent.left; leftMargin: -ring; right: parent.right; rightMargin: -Style.stepItem - ring; bottom: parent.bottom }
            property real contentY: 0
            readonly property real room: Math.max(0, stripColumn.height + ring * 2 - height)
            onRoomChanged: contentY = Math.min(contentY, room)
            clip: true
            // Drawing on the CPU (a VM), clip does not hold a strip's mute glyph (a Shape) back: a layer does.
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
            Travel { at: strips.contentY; room: strips.room; onMoved: to => strips.contentY = to }
            Fades { view: strips; above: strips.contentY; below: strips.room - strips.contentY }
            Follow { inside: stripColumn; at: strips.contentY; room: strips.room; onMoved: to => strips.contentY = to }
            Column {
                id: stripColumn
                x: strips.ring
                width: parent.width - Style.stepItem - strips.ring * 2      // room for a mute's light at the right
                y: strips.ring - strips.contentY
                Repeater {
                    // Read again and again: an app keeps its strip, and with it the keys on its fader and its mute
                    model: ScriptModel { values: page.store ? page.store.playing : []; objectProp: "serial" }
                    Item {
                        id: strip
                        required property var modelData
                        readonly property bool live: modelData.running && !modelData.muted
                        readonly property var goes: page.store.outputs.find(o => o.id === modelData.to) ?? null
                        width: stripColumn.width
                        height: Sizes.strip
                        opacity: modelData.running ? 1 : Style.textDim
                        Label {
                            id: appName
                            anchors { left: parent.left; right: aside.left; rightMargin: Style.stepItem }
                            text: strip.modelData.app
                            font.pixelSize: Style.body
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        // Where an app sent elsewhere goes, by the output's short name, never wider than half the
                        // strip: the app's name keeps the rest.
                        Label {
                            id: aside
                            anchors { right: parent.right; baseline: appName.baseline }
                            width: Math.min(implicitWidth, Math.round(strip.width * 0.45))
                            text: !strip.modelData.running ? Words.tr("paused")
                                : strip.goes && !strip.goes.default ? Words.tr("to {out}", { out: strip.goes.short || strip.goes.plain }) : ""
                            font.pixelSize: Style.caption
                            dim: Style.textFaint
                            elide: Text.ElideRight
                            horizontalAlignment: Text.AlignRight
                        }
                        Label {
                            id: what
                            anchors { left: parent.left; right: parent.right; top: appName.bottom }
                            text: strip.modelData.what
                            font.pixelSize: Style.caption
                            dim: Style.textMicro
                            elide: Text.ElideRight
                        }
                        Fader {
                            id: appFader
                            anchors { left: parent.left; right: figure.left; rightMargin: Style.stepGroup; top: what.bottom }
                            value: strip.modelData.percent
                            muted: strip.modelData.muted
                            name: Words.tr("{app}'s volume", { app: strip.modelData.app })
                            onDraggingChanged: page.store.adjusting = dragging
                            onMoved: level => page.store.act(["app", String(strip.modelData.id), String(level), String(strip.modelData.serial)])
                        }
                        Roll {
                            id: figure
                            anchors { right: hush.left; rightMargin: Style.stepSnug; verticalCenter: hush.verticalCenter }
                            text: Words.percent(appFader.shown)
                            pixelSize: Style.caption
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                        }
                        Act {
                            id: hush
                            anchors { right: parent.right; rightMargin: -Style.stepItem; top: what.bottom; topMargin: -Style.stepHair }
                            glyph: strip.modelData.muted ? "mute" : "vol"
                            accessibleName: strip.modelData.muted ? Words.tr("Unmute {app}", { app: strip.modelData.app }) : Words.tr("Mute {app}", { app: strip.modelData.app })
                            onClicked: page.store.act(["app", String(strip.modelData.id), strip.modelData.muted ? "unmute" : "mute", String(strip.modelData.serial)])
                        }
                    }
                }
            }
        }
    }
    // An app's line into the trace: bright while it sounds, faint while it is paused or muted. An app sent to
    // another output has no line here; its strip says where it goes.
    Repeater {
        model: page.wide && page.store ? page.store.playing : []
        Rectangle {
            required property var modelData
            required property int index
            readonly property var goes: page.store.outputs.find(o => o.id === modelData.to) ?? null
            readonly property real at: playingBox.y + strips.y + stripColumn.y + index * Sizes.strip + Sizes.strip / 2
            visible: (!goes || goes.default) && at > playingBox.y + strips.y && at < playingBox.y + playingBox.height
            x: playingBox.width + Style.stepTight
            y: Math.round(at)
            width: traceBox.x - x
            height: Style.hairline
            color: modelData.running && !modelData.muted ? Theme.withAlpha(Theme.foreground, Style.textDim) : Theme.tint(Style.lineHair)
        }
    }

    // --- The output as it sounds now ---
    Item {
        id: traceBox
        x: page.wide ? page.side + Sizes.tie : 0
        y: page.bodyTop
        width: page.wide ? page.width - 2 * (page.side + Sizes.tie) : page.width
        height: page.wide ? page.bodyTall : Sizes.traceMin + figures.height
        Head { id: traceHead; text: Words.tr("Out now") }
        Label {
            anchors { right: parent.right; baseline: traceHead.baseline }
            visible: well.shows
            text: Words.tr("the last 12 seconds")
            micro: true
            dim: Style.textFaint
        }
        Rectangle {
            id: well
            anchors { top: traceHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right; bottom: figures.top; bottomMargin: Style.stepItem }
            color: "transparent"
            // With nothing to hear (no output, or no answer from the sound server), no scale and no trace.
            readonly property bool shows: page.store !== null && page.store.hearable && page.store.metered
            SoundTrace {
                id: trace
                anchors.fill: parent
                anchors.margins: Style.stepSnug
                anchors.leftMargin: Sizes.scaleGutter
                visible: well.shows
                store: page.store
            }
            // Where the lines fall, named in a margin of their own left of the trace, each on its line. The lower
            // half mirrors the upper, so the upper alone is named; −12 is too near −6 for a name between them.
            Repeater {
                model: [Sizes.marks[2], Sizes.marks[0]]
                Label {
                    required property real modelData
                    readonly property real reach: (trace.height / 2 - Style.stepTight) * (1 - modelData / Sizes.floor)
                    width: Sizes.scaleGutter - Style.stepSnug
                    x: 0
                    y: Math.round(trace.y + trace.height / 2 - reach - height / 2)
                    visible: well.shows && trace.height >= Style.space(96)   // a very short trace has no room to name them
                    horizontalAlignment: Text.AlignRight
                    text: String(modelData).replace("-", "−")
                    micro: true
                    font.family: Style.monoFamily
                    dim: Style.textFaint
                }
            }
            Centred {
                anchors.centerIn: parent
                width: Math.min(parent.width - Style.stepRegion * 2, implicitWidth)
                visible: text !== ""
                font.pixelSize: Style.caption
                // No output waits on you to plug one in or connect it: amber. The rest is quiet.
                color: page.store && page.store.loaded && page.store.running && page.store.failed === "" && page.store.out === null
                    ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textFaint)
                text: !page.store || !page.store.loaded && page.store.failed === "" ? ""
                    : page.store.failed !== "" ? Words.tr("The level shows again once the sound server answers")
                    : !page.store.running ? ""
                    : page.store.out === null ? Words.tr("Nothing can be heard: this computer has no output")
                    : !page.store.metered ? Words.tr("This computer does not let the output’s level be read") : ""
            }
        }
        Item {
            id: figures
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            // Reserve both readouts even during silence. The slider must not move as music starts.
            readonly property int statsWidth: peakFigure.width + Style.stepRegion + loudFigure.width
            readonly property bool stacked: width < statsWidth + Style.stepRegion + Style.space(244)
            height: Sizes.band * (stacked && peakFigure.visible ? 2 : 1)
            // Twelve seconds of silence are said once, in one figure; sound gives the peak and the loudest. With
            // no output or no answer there is nothing to measure, and no figure pretends there is.
            visible: page.store !== null && page.store.hearable
            readonly property bool hushed: page.store !== null && page.store.metered && page.store.quiet
            Column {
                id: peakFigure
                visible: page.store !== null && page.store.metered
                width: Style.space(104)
                spacing: Style.stepHair
                Head { width: parent.width; text: figures.hushed ? Words.tr("Level") : Words.tr("Peak") }
                // Held half a second (DeckModel.heldPeak) and changed at once: a figure to read, not to watch roll.
                Label {
                    width: parent.width
                    text: figures.hushed ? Words.tr("Silent") : page.store ? page.store.dbWords(page.store.heldPeak) : "–"
                    font.pixelSize: Style.title
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    dim: figures.hushed ? Style.textDim : 1
                }
            }
            Column {
                id: loudFigure
                visible: !figures.hushed && page.store !== null && page.store.metered
                x: peakFigure.width + Style.stepRegion
                width: Style.space(104)
                spacing: Style.stepHair
                Head { width: parent.width; text: Words.tr("Loudest here") }
                Roll { text: page.store && page.store.metered ? page.store.dbWords(page.store.loudest) : "–"; pixelSize: Style.title; weight: Font.DemiBold; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            }
            // The output's own fader.
            Column {
                x: !peakFigure.visible || figures.stacked ? 0 : figures.statsWidth + Style.stepRegion
                y: peakFigure.visible && figures.stacked ? Sizes.band : 0
                width: parent.width - x
                spacing: Style.stepHair
                visible: page.store && page.store.out !== null
                Head { width: parent.width; text: page.store && page.store.out ? page.store.out.plain : "" }
                Item {
                    width: parent.width
                    height: Sizes.verb
                    Fader {
                        id: outputFader
                        targetSerial: page.store?.out?.serial ?? null
                        anchors { left: parent.left; right: outFigure.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        value: page.store && page.store.out ? page.store.out.percent : 0
                        muted: page.store && page.store.out ? page.store.out.muted : false
                        name: Words.tr("The output’s volume")
                        onDraggingChanged: page.store.adjusting = dragging
                        onMoved: level => page.store.act(["volume", String(level)])
                    }
                    Roll {
                        id: outFigure
                        anchors { right: outTest.left; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                        text: Words.percent(outputFader.shown)
                        pixelSize: Style.body
                        weight: Font.DemiBold
                    }
                    // A short sound on the left, then the right (takumi audio test): which output, and both sides.
                    Act {
                        id: outTest
                        anchors { right: outHush.left; rightMargin: Style.stepHair; verticalCenter: parent.verticalCenter }
                        words: Words.tr("Test")
                        accessibleName: Words.tr("Play a test sound, left then right")
                        enabled: !!page.store && !!page.store.out && !page.store.out.muted
                        onClicked: page.store.test()
                    }
                    Act {
                        id: outHush
                        anchors { right: parent.right; rightMargin: -Style.stepItem; verticalCenter: parent.verticalCenter }   // its glyph on the edge
                        readonly property bool hushed: page.store && page.store.out ? page.store.out.muted : false
                        glyph: hushed ? "mute" : "vol"
                        accessibleName: hushed ? Words.tr("Unmute") : Words.tr("Mute")
                        onClicked: page.store.mute(!hushed)
                    }
                }
            }
        }
    }

    // --- Where it goes ---
    Item {
        id: outBox
        x: page.wide ? page.width - page.side : page.half + page.gap
        y: playingBox.y
        width: page.wide ? page.side : page.half
        height: playingBox.height
        Head { id: outHead; text: Words.tr("Goes to") }
        Empty {
            anchors { top: outHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.outputs.length === 0
            text: Words.tr("No speakers or headphones. Plug some in, or connect them over Bluetooth, and they show here.")
        }
        // Short of room (a narrow, low window), the outputs scroll, as the apps' strips do.
        Item {
            id: outs
            readonly property int ring: Style.focusGap + Style.focusWidth
            anchors { top: outHead.bottom; topMargin: Style.stepTight - ring; left: parent.left; right: parent.right; leftMargin: -Style.stepItem - ring; rightMargin: -Style.stepItem - ring; bottom: parent.bottom }
            property real contentY: 0
            readonly property real room: Math.max(0, outColumn.height + ring * 2 - height)
            onRoomChanged: contentY = Math.min(contentY, room)
            clip: true
            // Drawing on the CPU (a VM), clip does not hold an output's glyph (a Shape) back: a layer does.
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software
            Travel { at: outs.contentY; room: outs.room; onMoved: to => outs.contentY = to }
            Fades { view: outs; above: outs.contentY; below: outs.room - outs.contentY }
            Follow { inside: outColumn; at: outs.contentY; room: outs.room; onMoved: to => outs.contentY = to }
            Column {
                id: outColumn
                x: outs.ring
                width: parent.width - outs.ring * 2
                y: outs.ring - outs.contentY
                Repeater {
                    model: ScriptModel { values: page.store ? page.store.outputs : []; objectProp: "serial" }
                    Pressable {
                        id: outRow
                        keyboard: true
                        required property var modelData
                        width: outColumn.width
                        height: Sizes.row
                        accessibleName: modelData.default ? Words.tr("{out}, sound goes here", { out: modelData.plain }) : Words.tr("Send sound to {out}", { out: modelData.plain })
                        onClicked: if (!modelData.default) page.store.act(["output", String(modelData.id), String(modelData.serial)])
                        Rectangle {
                            id: here
                            anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2
                            color: outRow.modelData.default ? Theme.accent : "transparent"
                            border.width: outRow.modelData.default ? 0 : Style.hairline
                            border.color: Theme.withAlpha(Theme.foreground, Style.textFaint)
                        }
                        Icon {
                            id: outGlyph
                            anchors { left: here.right; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            name: outRow.modelData.glyph
                            size: Style.icon
                            color: Theme.withAlpha(Theme.foreground, outRow.modelData.default ? 1 : Style.textDim)
                        }
                        Column {
                            anchors { left: outGlyph.right; leftMargin: Style.stepItem; right: outLevel.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            Label {
                                width: parent.width
                                text: outRow.modelData.plain
                                font.pixelSize: Style.body
                                font.weight: Font.Medium
                                dim: outRow.modelData.default ? 1 : Style.textDim
                                elide: Text.ElideRight
                            }
                            Label {
                                width: parent.width
                                visible: text !== ""
                                text: outRow.modelData.codecWords
                                micro: true
                                dim: Style.textFaint
                                elide: Text.ElideRight
                            }
                        }
                        Label {
                            id: outLevel
                            anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                            text: outRow.modelData.muted ? Words.tr("muted") : Words.percent(outRow.modelData.percent)
                            font.pixelSize: Style.caption
                            dim: Style.textDim
                        }
                    }
                }
            }
        }
    }
    // The trace's line on to the output in use, in the accent: this is where the sound is going.
    Rectangle {
        readonly property int at: page.store ? page.store.outputs.findIndex(o => o.default) : -1
        readonly property real mid: outBox.y + outs.y + outColumn.y + at * Sizes.row + Sizes.row / 2
        visible: page.wide && at >= 0 && mid > outBox.y + outs.y && mid < outBox.y + outBox.height
        x: traceBox.x + traceBox.width
        y: Math.round(mid)
        width: outBox.x - x - Style.stepHair
        height: Style.hairline
        color: Theme.accent
    }

    // --- Under them: microphones, what the media keys control, who listens ---
    Rectangle {
        id: rule
        anchors { left: parent.left; right: parent.right }
        y: page.height - page.footTall
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Item {
        id: micBox
        x: 0
        y: rule.y + Style.stepBlock
        width: page.wide ? page.side : page.half
        height: page.height - y
        // How tall its rows are, read from them and never from where it sits: the foot's height is made of it.
        readonly property bool splitHead: micButtons.visible && micHead.implicitWidth + Style.stepItem + micButtons.width > width
        readonly property real headHeight: splitHead ? micButtons.y + micButtons.height : Math.max(micHead.height, micButtons.visible ? micButtons.height : 0)
        readonly property real used: headHeight + Style.stepItem + (page.store && page.store.inputs.length ? micColumn.height : micEmpty.implicitHeight)
                                     + (micTest.visible ? Style.stepItem + micTest.height : 0)
        Head { id: micHead; y: micBox.splitHead ? 0 : Math.round((micBox.headHeight - height) / 2); text: Words.tr("Microphone") }
        Row {
            id: micButtons
            x: micBox.splitHead ? 0 : parent.width - width
            y: micBox.splitHead ? micHead.height + Style.stepTight : 0
            spacing: Style.stepTight
            visible: page.store && page.store.mic !== null
            Act {
                words: page.store && page.store.micTesting ? Words.tr("Listening…") : Words.tr("Test")
                accessibleName: Words.tr("Test the microphone for five seconds")
                enabled: page.store && !page.store.micTesting && page.store.mic && !page.store.mic.muted
                onClicked: page.store.testMic()
            }
            Act {
                words: page.store && page.store.mic && page.store.mic.muted ? Words.tr("Unmute") : Words.tr("Mute")
                onClicked: page.store.act(["mic", page.store.mic.muted ? "unmute" : "mute"])
            }
        }
        Empty {
            id: micEmpty
            anchors { top: micHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.inputs.length === 0
            text: Words.tr("No microphone. Plug one in or connect it, and it shows here.")
        }
        Column {
            id: micColumn
            y: micBox.headHeight + Style.stepItem
            anchors { left: parent.left; right: parent.right; leftMargin: -Style.stepItem; rightMargin: -Style.stepItem }
            Repeater {
                model: ScriptModel { values: page.store ? page.store.inputs : []; objectProp: "serial" }
                Pressable {
                    id: micRow
                    keyboard: true
                    required property var modelData
                    width: micColumn.width
                    height: Sizes.verb + Style.stepTight
                    accessibleName: modelData.default ? Words.tr("{mic}, your microphone", { mic: modelData.plain }) : Words.tr("Use {mic}", { mic: modelData.plain })
                    onClicked: if (!modelData.default) page.store.act(["input", String(modelData.id), String(modelData.serial)])
                    Icon {
                        id: micGlyph
                        anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        name: micRow.modelData.muted ? "micOff" : "mic"
                        size: Style.icon
                        color: Theme.withAlpha(Theme.foreground, micRow.modelData.default ? 1 : Style.textFaint)
                    }
                    Label {
                        anchors { left: micGlyph.right; leftMargin: Style.stepItem; right: micLevel.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: micRow.modelData.plain
                        font.pixelSize: Style.body
                        dim: micRow.modelData.default ? 1 : Style.textDim
                        elide: Text.ElideRight
                    }
                    Label {
                        id: micLevel
                        anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: micRow.modelData.muted ? Words.tr("muted") : Words.percent(micRow.modelData.percent)
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                    }
                }
            }
        }
        // While the microphone is tested: how loud it hears you, on the trace's decibel scale, and for how long.
        Column {
            id: micTest
            anchors { top: micColumn.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right }
            visible: page.store !== null && page.store.micTesting
            spacing: Style.stepTight
            Rectangle {
                width: parent.width
                height: Sizes.track
                radius: height / 2
                color: Theme.tint(Style.lineHair)
                Rectangle {
                    width: Math.round(parent.width * trace.reach(page.store ? page.store.micPeak : 0))
                    height: parent.height
                    radius: height / 2
                    color: Theme.accent
                }
            }
            Label {
                width: parent.width
                text: Words.tr("Speak: this is how loud {mic} hears you, for five seconds", { mic: page.store && page.store.mic ? page.store.mic.plain : "" })
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
        }
    }
    Item {
        id: playerBox
        x: page.wide ? traceBox.x : page.half + page.gap
        y: micBox.y
        width: page.wide ? traceBox.width : page.half
        height: micBox.height
        readonly property var now: page.store ? page.store.player : null
        Head { id: playerHead; text: playerBox.now ? Words.tr("The media keys control {app}", { app: playerBox.now.name }) : Words.tr("The media keys") }
        Empty {
            anchors { top: playerHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && playerBox.now === null
            text: Words.tr("An app that plays music or video shows here.")
        }
        Column {
            anchors { top: playerHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right }
            visible: playerBox.now !== null
            spacing: Style.stepTight
            Label {
                width: parent.width
                text: playerBox.now ? (playerBox.now.title !== "" ? playerBox.now.title : playerBox.now.name) : ""
                font.pixelSize: Style.title
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Label {
                width: parent.width
                visible: text !== ""
                text: playerBox.now ? playerBox.now.artist : ""
                font.pixelSize: Style.body
                dim: Style.textDim
                elide: Text.ElideRight
            }
            Row {
                spacing: Style.stepTight
                Act { glyph: "prev"; accessibleName: Words.tr("Previous"); onClicked: page.store.act(["media", "previous"]) }
                Act { glyph: playerBox.now && playerBox.now.status === "Playing" ? "pause" : "play"; accessibleName: Words.tr("Play or pause"); onClicked: page.store.act(["media", "play-pause"]) }
                Act { glyph: "next"; accessibleName: Words.tr("Next"); onClicked: page.store.act(["media", "next"]) }
            }
        }
    }
    Item {
        id: earBox
        // Who hears the microphone is always shown: wide, the foot's third column; narrow, under the microphones.
        x: page.wide ? outBox.x : micBox.x
        y: page.wide ? micBox.y : micBox.y + micBox.used + Style.stepRegion
        width: page.wide ? outBox.width : micBox.width
        height: used
        readonly property real used: earHead.height + Style.stepItem + (page.store && page.store.listening.length ? earColumn.height : earEmpty.implicitHeight)
        Head { id: earHead; text: Words.tr("Using the microphone") }
        Empty {
            id: earEmpty
            anchors { top: earHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.listening.length === 0
            text: Words.tr("An app that listens shows here while it does.")
        }
        Column {
            id: earColumn
            anchors { top: earHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right }
            spacing: Style.stepTight
            Repeater {
                model: page.store ? page.store.listening : []
                Row {
                    id: ear
                    required property var modelData
                    readonly property var takes: page.store.inputs.find(i => i.id === modelData.from) ?? null
                    width: earColumn.width
                    spacing: Style.stepItem
                    Rectangle { id: earDot; width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2; color: Theme.waiting; anchors.verticalCenter: parent.verticalCenter }
                    Label { id: earApp; width: Math.min(implicitWidth, ear.width * 0.5); text: ear.modelData.app; font.pixelSize: Style.body; font.weight: Font.Medium }
                    Label {
                        width: Math.max(0, ear.width - earDot.width - earApp.width - ear.spacing * 2)
                        text: ear.takes ? Words.tr("hears {mic}", { mic: ear.takes.plain }) : Words.tr("hears the microphone")
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                        anchors.baseline: earApp.baseline
                    }
                }
            }
        }
    }
}
