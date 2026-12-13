// The Audio Deck's one page, read left to right as sound travels: the apps that play, each with its own fader;
// the output as it sounds now, a trace of the last twelve seconds with its peak in decibels and the output's
// own fader; and where it goes, the output in use lit and tied to the trace. Under them: the microphones, what
// the media keys control, and who hears the microphone. One sentence at the top says all of it. A window too
// narrow for three columns puts the trace on top, and who listens under the outputs. Every mark is a reading (DeckModel.qml). See docs/deck.md.
import QtQuick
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
        property string glyph: ""
        property string words: ""
        property bool lit: false
        width: words !== "" ? actWords.implicitWidth + Style.stepGroup * 2 : Sizes.verb
        height: Sizes.verb
        radius: height / 2
        accessibleName: words !== "" ? words : glyph
        Icon { visible: act.words === ""; anchors.centerIn: parent; name: act.glyph; size: Style.icon; color: act.lit ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim) }
        Label { id: actWords; visible: act.words !== ""; anchors.centerIn: parent; text: act.words; font.pixelSize: Style.caption }
    }
    component Head: Label { micro: true; dim: Style.textMicro }
    component Empty: Label { font.pixelSize: Style.caption; dim: Style.textFaint; wrapMode: Text.WordWrap }

    // --- The name, and the sentence ---
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: title.implicitHeight
        Label { id: title; text: Words.tr("Audio Deck"); font.pixelSize: Style.heading; font.letterSpacing: Style.heading * Style.headingTracking; font.weight: Font.DemiBold }
        Label {
            anchors { left: title.right; leftMargin: Style.stepGroup; right: parent.right; baseline: title.baseline }
            text: page.said()
            font.pixelSize: Style.body
            dim: Style.textDim
            elide: Text.ElideRight
        }
    }

    readonly property int bodyTop: header.height + Style.stepRegion
    readonly property int bodyTall: height - bodyTop - Sizes.foot - Style.stepRegion

    // --- The apps that play ---
    Item {
        id: playingBox
        x: 0
        y: page.wide ? page.bodyTop : traceBox.y + traceBox.height + Style.stepRegion
        width: page.wide ? page.side : page.half
        height: page.wide ? page.bodyTall : page.height - y - Sizes.foot - Style.stepRegion
        Head { id: playingHead; text: Words.tr("Playing") }
        Empty {
            anchors { top: playingHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.playing.length === 0
            text: Words.tr("No app is playing. One that starts shows here with its own fader.")
        }
        // More apps than fit scroll under the wheel or two fingers, and stop at the ends.
        Item {
            id: strips
            anchors { top: playingHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right; bottom: parent.bottom }
            property real contentY: 0
            readonly property real room: Math.max(0, stripColumn.height - height)
            onRoomChanged: contentY = Math.min(contentY, room)
            clip: true
            WheelHandler {
                onWheel: event => {
                    const d = event.pixelDelta.y !== 0 ? event.pixelDelta.y : event.angleDelta.y / 2;
                    strips.contentY = Math.max(0, Math.min(strips.room, strips.contentY - d));
                }
            }
            Column {
                id: stripColumn
                width: parent.width
                y: -strips.contentY
                Repeater {
                    model: page.store ? page.store.playing : []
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
                        Label {
                            id: aside
                            anchors { right: parent.right; baseline: appName.baseline }
                            text: !strip.modelData.running ? Words.tr("paused")
                                : strip.goes && !strip.goes.default ? Words.tr("to {out}", { out: strip.goes.plain }) : ""
                            font.pixelSize: Style.caption
                            dim: Style.textFaint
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
                            text: strip.modelData.percent + "%"
                            pixelSize: Style.caption
                            color: Theme.withAlpha(Theme.foreground, Style.textDim)
                        }
                        Act {
                            id: hush
                            anchors { right: parent.right; top: what.bottom; topMargin: -Style.stepHair }
                            glyph: strip.modelData.muted ? "mute" : "vol"
                            lit: strip.modelData.muted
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
            readonly property real at: playingBox.y + strips.y + index * Sizes.strip + Sizes.strip / 2 - strips.contentY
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
        height: page.wide ? page.bodyTall : Sizes.traceMin + Sizes.band
        Head { id: traceHead; text: Words.tr("Out now") }
        Label {
            anchors { right: parent.right; baseline: traceHead.baseline }
            text: Words.tr("the last 12 seconds")
            micro: true
            dim: Style.textFaint
        }
        Rectangle {
            id: well
            anchors { top: traceHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right; bottom: figures.top; bottomMargin: Style.stepItem }
            color: "transparent"
            SoundTrace {
                id: trace
                anchors.fill: parent
                anchors.margins: Style.stepSnug
                store: page.store
            }
            // Where the lines fall, named once at the left, where the oldest readings are.
            Repeater {
                model: Sizes.marks
                Label {
                    required property var modelData
                    x: Style.stepSnug * 2
                    y: Style.stepSnug + trace.height / 2 - (trace.height / 2 - Style.stepTight) * (1 - modelData / Sizes.floor) - height - 1
                    visible: trace.height > Sizes.traceMin   // a short trace has no room to name its lines
                    text: String(modelData).replace("-", "−")
                    micro: true
                    font.family: Style.monoFamily
                    dim: Style.textFaint
                }
            }
            Empty {
                anchors.centerIn: parent
                width: Math.min(parent.width - Style.stepRegion * 2, implicitWidth)
                horizontalAlignment: Text.AlignHCenter
                visible: page.store && !page.store.metered
                text: Words.tr("This computer does not let the output's level be read")
            }
        }
        Row {
            id: figures
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: Sizes.band
            spacing: Style.stepRegion
            // Twelve seconds of silence are said once, in one figure; sound gives the peak and the loudest.
            readonly property bool hushed: page.store !== null && page.store.metered && page.store.quiet
            Column {
                id: peakFigure
                width: Math.max(peakHead.implicitWidth, Style.space(96))
                spacing: Style.stepHair
                Head { id: peakHead; text: figures.hushed ? Words.tr("Level") : Words.tr("Peak") }
                Roll { text: figures.hushed ? Words.tr("Silent") : page.store && page.store.metered ? page.store.dbWords(page.store.peak) : "–"; pixelSize: Style.title; weight: Font.DemiBold
                       color: Theme.withAlpha(Theme.foreground, figures.hushed ? Style.textDim : 1) }
            }
            Column {
                id: loudFigure
                visible: !figures.hushed
                width: Math.max(loudHead.implicitWidth, Style.space(96))
                spacing: Style.stepHair
                Head { id: loudHead; text: Words.tr("Loudest here") }
                Roll { text: page.store && page.store.metered ? page.store.dbWords(page.store.loudest) : "–"; pixelSize: Style.title; weight: Font.DemiBold; color: Theme.withAlpha(Theme.foreground, Style.textDim) }
            }
            // The output's own fader.
            Column {
                width: parent.width - peakFigure.width - (loudFigure.visible ? loudFigure.width + parent.spacing : 0) - parent.spacing
                spacing: Style.stepHair
                visible: page.store && page.store.out !== null
                Head { text: page.store && page.store.out ? page.store.out.plain : "" }
                Item {
                    width: parent.width
                    height: Sizes.verb
                    Fader {
                        anchors { left: parent.left; right: outFigure.left; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                        value: page.store && page.store.out ? page.store.out.percent : 0
                        muted: page.store && page.store.out ? page.store.out.muted : false
                        name: Words.tr("The output's volume")
                        onDraggingChanged: page.store.adjusting = dragging
                        onMoved: level => page.store.act(["volume", String(level)])
                    }
                    Roll {
                        id: outFigure
                        anchors { right: outHush.left; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                        text: (page.store && page.store.out ? page.store.out.percent : 0) + "%"
                        pixelSize: Style.body
                        weight: Font.DemiBold
                    }
                    Act {
                        id: outHush
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        readonly property bool hushed: page.store && page.store.out ? page.store.out.muted : false
                        glyph: hushed ? "mute" : "vol"
                        lit: hushed
                        accessibleName: hushed ? Words.tr("Unmute") : Words.tr("Mute")
                        onClicked: page.store.act(["volume", hushed ? "unmute" : "mute"])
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
        Column {
            id: outColumn
            anchors { top: outHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right }
            Repeater {
                model: page.store ? page.store.outputs : []
                Pressable {
                    id: outRow
                    required property var modelData
                    width: outColumn.width
                    height: Sizes.row
                    accessibleName: modelData.default ? Words.tr("{out}, sound goes here", { out: modelData.plain }) : Words.tr("Send sound to {out}", { out: modelData.plain })
                    onClicked: if (!modelData.default) page.store.act(["output", String(modelData.id), String(modelData.serial)])
                    Rectangle {
                        id: here
                        anchors { left: parent.left; leftMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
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
                            font.weight: outRow.modelData.default ? Font.DemiBold : Font.Medium
                            color: outRow.modelData.default ? Theme.accent : Theme.foreground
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
                        anchors { right: parent.right; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                        text: outRow.modelData.muted ? Words.tr("muted") : outRow.modelData.percent + "%"
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                    }
                }
            }
        }
    }
    // The trace's line on to the output in use, in the accent: this is where the sound is going.
    Rectangle {
        readonly property int at: page.store ? page.store.outputs.findIndex(o => o.default) : -1
        visible: page.wide && at >= 0
        x: traceBox.x + traceBox.width
        y: Math.round(outBox.y + outColumn.y + at * Sizes.row + Sizes.row / 2)
        width: outBox.x - x - Style.stepHair
        height: Style.hairline
        color: Theme.accent
    }

    // --- Under them: microphones, what the media keys control, who listens ---
    Rectangle {
        id: rule
        anchors { left: parent.left; right: parent.right }
        y: page.height - Sizes.foot
        height: Style.hairline
        color: Theme.tint(Style.lineHair)
    }
    Item {
        id: micBox
        x: 0
        y: rule.y + Style.stepBlock
        width: page.wide ? page.side : page.half
        height: page.height - y
        Head { id: micHead; text: Words.tr("Microphone") }
        Act {
            anchors { right: parent.right; verticalCenter: micHead.verticalCenter }
            visible: page.store && page.store.mic !== null
            words: page.store && page.store.mic && page.store.mic.muted ? Words.tr("Unmute") : Words.tr("Mute")
            onClicked: page.store.act(["mic", "toggle"])
        }
        Empty {
            anchors { top: micHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.inputs.length === 0
            text: Words.tr("No microphone. One you plug in or connect shows here, with its mute.")
        }
        Column {
            id: micColumn
            anchors { top: micHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right }
            Repeater {
                model: page.store ? page.store.inputs.slice(0, 3) : []
                Pressable {
                    id: micRow
                    required property var modelData
                    width: micColumn.width
                    height: Sizes.verb + Style.stepTight
                    accessibleName: modelData.default ? Words.tr("{mic}, your microphone", { mic: modelData.plain }) : Words.tr("Use {mic}", { mic: modelData.plain })
                    onClicked: if (!modelData.default) page.store.act(["input", String(modelData.id), String(modelData.serial)])
                    Icon {
                        id: micGlyph
                        anchors { left: parent.left; leftMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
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
                        anchors { right: parent.right; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                        text: micRow.modelData.muted ? Words.tr("muted") : micRow.modelData.percent + "%"
                        font.pixelSize: Style.caption
                        dim: Style.textDim
                    }
                }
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
            text: Words.tr("Nothing for them to play or pause. An app that plays music or video shows here.")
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
        // Narrow, it goes under the outputs, while there is room above the rule.
        visible: page.wide || y + Sizes.strip < rule.y
        x: outBox.x
        y: page.wide ? micBox.y : outBox.y + outColumn.y + outColumn.height + Style.stepRegion
        width: outBox.width
        height: micBox.height
        Head { id: earHead; text: Words.tr("Listening") }
        Empty {
            anchors { top: earHead.bottom; topMargin: Style.stepItem }
            width: parent.width
            visible: page.store && page.store.loaded && page.store.listening.length === 0
            text: Words.tr("No app is listening. One that uses a microphone shows here while it does.")
        }
        Column {
            anchors { top: earHead.bottom; topMargin: Style.stepItem; left: parent.left; right: parent.right }
            spacing: Style.stepTight
            Repeater {
                model: page.store ? page.store.listening.slice(0, 4) : []
                Row {
                    required property var modelData
                    readonly property var takes: page.store.inputs.find(i => i.id === modelData.from) ?? null
                    spacing: Style.stepItem
                    Rectangle { width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2; color: Theme.waiting; anchors.verticalCenter: parent.verticalCenter }
                    Label { text: modelData.app; font.pixelSize: Style.body; font.weight: Font.Medium }
                    Label { text: takes ? Words.tr("hears {mic}", { mic: takes.plain }) : Words.tr("hears the microphone"); font.pixelSize: Style.caption; dim: Style.textDim; anchors.baseline: parent.children[1].baseline }
                }
            }
        }
    }
}
