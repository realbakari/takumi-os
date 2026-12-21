// Every package in the update as one tick: faint while it waits, half ink once downloaded, full ink once
// installed, the one being installed in the accent. Above, how many are in, as the number that matters; below,
// pacman's own words for what it does now. The counts are pacman's (takumi update watch reads its lines).
import QtQuick
import "../Look"
import "../Parts"

Column {
    id: field
    property int total: 0
    property int downloaded: 0
    property int installed: 0
    property string doing: ""
    property bool running: true
    spacing: Style.stepGroup

    Row {
        spacing: Style.stepItem
        Label {
            text: field.installed
            font.pixelSize: Style.display
            font.features: { "tnum": 1 }
            anchors.baseline: of.baseline
        }
        Label {
            id: of
            text: field.total > 0 ? Words.tr("of {total} installed", { total: field.total }) : Words.tr("installed")
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        Item { width: Style.stepBlock; height: 1 }
        Label {
            anchors.baseline: of.baseline
            visible: field.total > 0
            text: Words.tr("{n} downloaded", { n: Math.min(field.downloaded, field.total) })
            font.pixelSize: Style.caption
            font.features: { "tnum": 1 }
            color: Theme.withAlpha(Theme.foreground, Style.textDim)
        }
    }
    Flow {
        width: field.width
        spacing: Sizes.tickGap
        visible: field.total > 0
        Repeater {
            model: field.total
            Rectangle {
                required property int index
                readonly property bool now: field.running && index === field.installed && field.installed < field.total
                // Few packages share the line between them; many keep the narrowest tick and wrap.
                width: Math.max(Sizes.tick, Math.min(Sizes.tickWide, Math.floor((field.width + Sizes.tickGap) / Math.max(1, field.total)) - Sizes.tickGap))
                height: Sizes.tickTall; radius: Style.stepHair
                color: now ? Theme.accent : index < field.installed ? Theme.withAlpha(Theme.foreground, Style.textDim)
                     : index < field.downloaded ? Theme.withAlpha(Theme.foreground, Sizes.fetchedTick)
                     : Theme.withAlpha(Theme.foreground, Sizes.waitingTick)
            }
        }
    }
    Label {
        width: field.width
        text: field.doing !== "" ? field.doing : field.total > 0 ? "" : Words.tr("Waiting for the list of packages")
        font.family: Style.monoFamily
        font.pixelSize: Style.caption
        font.features: { "liga": 0, "calt": 0 }
        color: Theme.withAlpha(Theme.foreground, Style.textDim)
        elide: Text.ElideRight
    }
}
