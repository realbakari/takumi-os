// During a session: what you are focusing on, and the time left as the one large number, in minutes until the
// last minute (nothing ticks while there is more than a minute to go). Paused, its word is amber: it waits on you.
// Under it, do not disturb and who still gets through, and Pause and End early. In a short window it is one line.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: view
    property var store: null                 // FocusModel
    readonly property var session: store ? store.session : ({})
    readonly property bool paused: session.state === "paused"
    readonly property bool compact: height < Sizes.compactBelow
    readonly property string what: session.quiet ? Words.tr("Do not disturb") : (session.intention || Words.tr("Focus"))

    Column {
        anchors.centerIn: parent
        width: Math.min(view.width - Sizes.pad * 2, Sizes.column)
        spacing: view.compact ? Style.stepItem : Style.stepRegion

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: view.compact ? 1 : 3
            font.pixelSize: view.compact ? Style.body : Style.title
            text: view.what
        }

        Column {
            width: parent.width
            spacing: Style.stepTight
            Amount {
                anchors.horizontalCenter: parent.horizontalCenter
                parts: view.store ? view.store.parts(view.store.remaining) : []
                size: view.compact ? Sizes.clockSmall : Sizes.clock
                unitSize: view.compact ? Style.body : Sizes.clockUnit
                weight: Font.Light
                light: view.paused ? Style.textDim : 1
            }
            Label {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Style.caption
                color: view.paused ? Theme.waiting : Theme.withAlpha(Theme.foreground, Style.textDim)
                text: !view.store ? ""
                    : view.paused ? Words.tr("Paused · the time waits for you")
                    : Words.tr("left of {length} · ends at {time}", { length: view.store.minutesWords(view.session.minutes ?? 0), time: view.store.hm(view.session.ends ?? 0) })
            }
        }

        // Kept inside the column however narrow the window: it wraps to a second line rather than spill.
        Row {
            id: quietLine
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !view.compact
            spacing: Style.stepSnug
            Icon {
                id: bell
                anchors.verticalCenter: parent.verticalCenter
                name: view.session.dnd ? "bellOff" : "bell"
                size: Style.iconSmall
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, quietLine.parent.width - bell.width - quietLine.spacing)
                font.pixelSize: Style.caption
                dim: Style.textDim
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
                maximumLineCount: 3
                text: !view.store ? "" : view.session.dnd ? Words.tr("Do not disturb · {who}", { who: view.store.through(view.session.allow) })
                                                         : Words.tr("Messages come in as usual")
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.stepItem
            Verb {
                visible: !view.session.quiet
                text: view.paused ? Words.tr("Resume") : Words.tr("Pause")
                enabled: view.store && view.store.busy === ""
                onClicked: view.paused ? view.store.resume() : view.store.pause()
            }
            Verb {
                text: view.session.quiet ? Words.tr("Turn do not disturb off") : Words.tr("End early")
                enabled: view.store && view.store.busy === ""
                onClicked: view.store.end()
            }
        }
        Label {
            width: parent.width
            visible: view.store && view.store.failed
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            font.pixelSize: Style.caption
            color: Theme.danger
            text: view.store ? view.store.said : ""
        }
    }
}
