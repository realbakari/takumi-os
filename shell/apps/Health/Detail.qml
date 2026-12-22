// The selected area: whether it needs you, its one sentence, its real numbers, what lies under it (the battery's
// months, what fills the disk, the security checks, each sensor, what uses the processor and memory, each disk),
// and what can be done. It scrolls when the text is large; nothing in it moves when the numbers change.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: detail
    property var health: null           // HealthState
    property int foot: 0                // it runs to the window's edge: how far above it the last line rests
    readonly property var area: health ? health.current : null
    readonly property string status: area ? area.status : "none"
    readonly property string kind: area ? area.id : ""

    // The clipped view reaches out by the focus ring's gap on every side and its content is inset by as much, so a
    // button's hairline and its ring at the edge are drawn whole while the words keep their place.
    ListView {
        id: scroller
        anchors.fill: parent
        anchors { margins: -Style.focusGap; bottomMargin: 0 }
        topMargin: Style.focusGap
        bottomMargin: Math.max(Style.focusGap, detail.foot)
        leftMargin: Style.focusGap
        rightMargin: Style.focusGap
        clip: true
        model: 1
        boundsBehavior: Flickable.StopAtBounds
        Follow { view: scroller }
        Fades { view: scroller }
        delegate: Column {
            id: body
            width: scroller.width - Style.focusGap * 2
            spacing: Style.stepBlock

            Column {
                width: parent.width
                spacing: Style.stepTight
                Label {
                    visible: detail.status !== "none"
                    text: detail.status === "failed" ? Words.tr("Something failed") : detail.status === "waits" ? Words.tr("Needs you") : Words.tr("Fine")
                    micro: true
                    color: detail.status === "failed" ? Theme.dangerText : detail.status === "waits" ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textMicro)
                }
                Label {
                    text: detail.area ? Words.tr(detail.area.title) : ""
                    width: parent.width
                    font.pixelSize: Style.heading
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                    font.weight: Font.DemiBold
                }
                Label {
                    width: Math.min(parent.width, Sizes.readable * 1.4)
                    text: detail.area ? detail.area.line : ""
                    font.pixelSize: Style.subtitle
                    dim: Style.textDim
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
            }

            Flow {
                width: parent.width
                visible: detail.area !== null && (detail.area.figures ?? []).length > 0
                spacing: Style.stepRegion
                Repeater {
                    model: detail.area ? (detail.area.figures ?? []) : []
                    Figure { label: Words.tr(modelData.label); value: modelData.value; unit: modelData.unit }
                }
            }

            // --- Battery: the months ---
            Trend {
                width: parent.width
                visible: detail.kind === "battery" && (detail.area.trend ?? []).length >= 2
                points: detail.kind === "battery" ? (detail.area.trend ?? []) : []
            }
            Label {
                width: Math.min(parent.width, Sizes.readable)
                visible: detail.kind === "battery" && (detail.area.trendNote ?? "") !== ""
                text: detail.kind === "battery" ? (detail.area.trendNote ?? "") : ""
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }

            // --- Storage: used against free, then what fills it ---
            Rectangle {
                visible: detail.kind === "storage" && (detail.area.size ?? 0) > 0
                width: parent.width; height: Sizes.bar; radius: height / 2
                color: Theme.tint(Style.fillField)
                Rectangle {
                    height: parent.height; radius: parent.radius
                    width: parent.width * Math.min(100, detail.kind === "storage" ? (detail.area.usedPercent ?? 0) : 0) / 100
                    color: detail.status === "waits" ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textMicro)
                }
            }
            Column {
                width: parent.width
                visible: detail.kind === "storage"
                Label { text: Words.tr("What fills it"); micro: true; bottomPadding: Style.stepTight }
                Label {
                    visible: detail.health && !detail.health.spaceLoaded
                    text: Words.tr("Measuring your folders…")
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                }
                Label {
                    width: parent.width
                    visible: !!detail.health && detail.health.spaceLoaded && detail.health.spaceWhy !== ""
                    text: detail.health ? detail.health.spaceWhy : ""
                    font.pixelSize: Style.caption
                    dim: Style.textDim
                    wrapMode: Text.WordWrap
                }
                Repeater {
                    model: detail.kind === "storage" && detail.health ? detail.health.space : []
                    LineRow {
                        what: modelData.what
                        value: String(modelData.size).split(/\s/)[0]
                        unit: String(modelData.size).split(/\s/)[1] ?? ""
                        verb: ({ text: Words.tr("Open"), glyph: "folder", talk: false, run: ["gio", "open", modelData.path] })
                        onAct: v => detail.health.run(v)
                    }
                }
            }

            // --- Updates: the system in use, and going back ---
            Label {
                width: Math.min(parent.width, Sizes.readable * 1.4)
                visible: detail.kind === "updates"
                text: detail.kind === "updates" ? (detail.area.roomLine ?? "") : ""
                font.pixelSize: Style.body
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Column {
                width: Math.min(parent.width, Sizes.readable * 1.4)
                visible: detail.kind === "updates" && (detail.area.goBack ?? "") !== ""
                spacing: Style.stepTight
                Label { text: Words.tr("Going back"); micro: true }
                Label {
                    width: parent.width
                    text: detail.kind === "updates" ? (detail.area.goBack ?? "") : ""
                    font.pixelSize: Style.body
                    dim: Style.textDim
                    wrapMode: Text.WordWrap
                    elide: Text.ElideNone
                }
            }

            // --- Backups ---
            Label {
                width: Math.min(parent.width, Sizes.readable * 1.4)
                visible: detail.kind === "backups" && (detail.area.detail ?? "") !== ""
                text: detail.kind === "backups" ? (detail.area.detail ?? "") : ""
                font.pixelSize: Style.body
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }

            // --- Security: each check, with what fixes it ---
            Column {
                width: parent.width
                visible: detail.kind === "security"
                Repeater {
                    model: detail.kind === "security" ? (detail.area.checks ?? []) : []
                    LineRow {
                        what: modelData.what
                        words: modelData.words
                        tone: modelData.state === "waits" ? "waits" : ""
                        verb: modelData.verb
                        onAct: v => detail.health.run(v)
                    }
                }
            }

            // --- Temperatures and fans ---
            Column {
                width: parent.width
                visible: detail.kind === "heat"
                Repeater {
                    model: detail.kind === "heat" ? (detail.area.sensors ?? []) : []
                    LineRow {
                        what: modelData.what
                        words: modelData.limit > 0 ? Words.tr("Its limit is {n} °C", { n: modelData.limit }) : ""
                        value: String(modelData.c)
                        unit: "°C"
                        tone: modelData.hot ? "waits" : ""
                    }
                }
                Repeater {
                    model: detail.kind === "heat" ? (detail.area.fans ?? []) : []
                    LineRow {
                        what: modelData.what
                        words: modelData.rpm === 0 ? Words.tr("Resting") : ""
                        value: String(modelData.rpm)
                        unit: Words.tr("rpm")
                    }
                }
            }

            // --- Memory and processor: what uses the most right now ---
            Column {
                width: parent.width
                visible: detail.kind === "load" && (detail.area.busy ?? []).length > 0
                Label { text: Words.tr("Busiest right now"); micro: true; bottomPadding: Style.stepTight }
                Repeater {
                    model: detail.kind === "load" ? (detail.area.busy ?? []) : []
                    LineRow { what: modelData.what; value: modelData.value; unit: modelData.unit }
                }
            }
            Column {
                width: parent.width
                visible: detail.kind === "load" && (detail.area.big ?? []).length > 0
                Label { text: Words.tr("Using the most memory"); micro: true; bottomPadding: Style.stepTight }
                Repeater {
                    model: detail.kind === "load" ? (detail.area.big ?? []) : []
                    LineRow { what: modelData.what; value: modelData.value; unit: modelData.unit }
                }
            }

            // --- Drives ---
            Column {
                width: parent.width
                visible: detail.kind === "drives"
                Repeater {
                    model: detail.kind === "drives" ? (detail.area.disks ?? []) : []
                    LineRow {
                        what: (modelData.model || modelData.device) + " · " + modelData.size
                        words: modelData.said ? modelData.said.short : Words.tr("Not asked yet")
                        tone: modelData.said && modelData.said.verdict === "failing" ? "failed"
                            : modelData.said && modelData.said.verdict === "worn" ? "waits" : ""
                    }
                }
            }

            // What can be done here. Security's verbs sit on their own lines above.
            Flow {
                width: parent.width
                visible: detail.kind !== "security" && detail.area !== null && (detail.area.verbs ?? []).length > 0
                spacing: Style.stepItem
                topPadding: Style.stepTight
                Repeater {
                    model: detail.kind !== "security" && detail.area ? (detail.area.verbs ?? []) : []
                    Verb {
                        text: Words.tr(modelData.text)
                        glyph: modelData.glyph
                        why: detail.health && detail.health.talk.live ? Words.tr("one thing at a time") : ""
                        onClicked: detail.health.run(modelData)
                    }
                }
            }
            Item { width: 1; height: Style.stepRegion }
        }
    }
}
