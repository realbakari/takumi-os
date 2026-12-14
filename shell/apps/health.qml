// Computer Health: how this computer is, in one window. One sentence for the whole machine ("All good", "2 things
// need you") with at most one prominent action (Fix what's safe: takumi doctor, its steps shown here), then each area
// drawn as itself with its state in words, its real numbers and what can be done. A window of its own (qs -p, started by takumi
// health open, its app entry default/applications/takumi-health.desktop); the commands (lib/health.sh) do the work.
// See docs/health.md.
//
//   TAKUMI_HEALTH_AREA                              the area to open at (battery, storage, updates, backups, ...)
//   qs -p <this file> ipc call health go <area>     the open window goes there
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Parts"
import "Shared"
import "Health"

ShellRoot {
    id: root

    HealthState { id: store }

    // Not "show": qs keeps that word for itself.
    IpcHandler {
        target: "health"
        function go(area: string): void {
            win.visible = true;
            if (area !== "") store.select(area);
        }
    }

    AppWindow {
        id: win
        title: "Computer Health"  // words: the window's title is the app entry's name, which the Core matches to its face
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        AppSurface {}
        // Closing the window ends Computer Health; nothing of it stays running.
        onVisibleChanged: if (!visible) Qt.quit()

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; return; }
                if (event.key === Qt.Key_Escape) {
                    if (store.report) store.report = false;
                    else if (store.talk.ended) store.talk.ended = false;
                    else if (page.stacked && page.showingDetail) page.showingDetail = false;
                    else return;
                    event.accepted = true;
                    return;
                }
                if (store.report || store.talk.live) return;
                if (ctrl && event.key === Qt.Key_R) {
                    if (!event.isAutoRepeat) { store.refresh(); store.refreshSpace(); }
                    event.accepted = true;
                    return;
                }
                switch (event.key) {
                case Qt.Key_Up: store.step(-1, page.order); break;
                case Qt.Key_Down: store.step(1, page.order); break;
                case Qt.Key_Home: store.step(-store.shown.length); break;
                case Qt.Key_End: store.step(store.shown.length); break;
                default: return;
                }
                event.accepted = true;
            }

            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - Sizes.pad * 2, Sizes.readable)
                visible: !store.loaded
                spacing: Style.stepBlock
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: store.readFailed && !store.reading ? Words.tr("Couldn’t check this computer") : Words.tr("Looking at this computer…")
                    font.pixelSize: Style.subtitle
                    dim: Style.textDim
                    wrapMode: Text.WordWrap
                }
                Verb {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: store.readFailed
                    enabled: !store.reading
                    text: Words.tr("Look again")
                    onClicked: store.refresh()
                }
            }

            Item {
                id: page
                // Too narrow for the parts and the chosen one side by side: one at a time, the parts first; a
                // part pressed shows its own words the whole width, and All parts (or Esc) goes back.
                readonly property bool stacked: width < Sizes.stackBelow
                property bool showingDetail: false
                // The parts in the order the list draws them. Names alone (no drawing to keep in order): what
                // waits on you or failed comes first, so a short window never hides it below the fold.
                readonly property var order: list.drawn > 0 ? store.shown
                    : store.shown.filter(a => a.status === "failed" || a.status === "waits").concat(store.shown.filter(a => a.status !== "failed" && a.status !== "waits"))
                onStackedChanged: if (!stacked) showingDetail = false
                readonly property bool listShown: !stacked || (!showingDetail && !store.talk.live && !store.talk.ended)
                anchors.fill: parent
                anchors.margins: Sizes.pad
                visible: opacity > 0
                enabled: !store.report
                opacity: store.loaded ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }

                // --- The name, and the report ---
                Item {
                    id: header
                    anchors { left: parent.left; right: parent.right; top: parent.top }
                    height: Sizes.header
                    Label {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        text: Words.tr("Computer Health")
                        font.pixelSize: Style.subtitle
                        font.weight: Font.DemiBold
                        dim: Style.textDim
                    }
                    Verb {
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        text: Words.tr("Health report")
                        glyph: "doc"
                        onClicked: { report.begin(); store.report = true; }
                    }
                }

                // --- The whole computer, in one sentence ---
                Item {
                    id: summaryBox
                    anchors { left: parent.left; right: parent.right; top: header.bottom; topMargin: Style.stepBlock }
                    height: Math.max(sentence.implicitHeight, action.height)
                    Column {
                        id: sentence
                        anchors { left: parent.left; right: action.left; rightMargin: Style.stepRegion; verticalCenter: parent.verticalCenter }
                        spacing: Style.stepTight
                        Label {
                            width: parent.width
                            text: store.readFailed ? Words.tr("Showing the last check") : store.summary.summary
                            wrapMode: Text.WordWrap
                            maximumLineCount: page.stacked ? 3 : 2
                            font.pixelSize: Style.display
                            font.weight: Font.DemiBold
                        }
                        Label {
                            width: Math.min(parent.width, Sizes.readable * 1.6)
                            text: store.readFailed ? Words.tr("Couldn’t check this computer") : store.summary.first !== "" ? store.summary.first
                                : Words.tr("Battery, storage, updates, backups, security, temperatures, memory and drives all look right")
                            font.pixelSize: Style.body
                            dim: Style.textDim
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                            maximumLineCount: page.stacked ? 4 : 2
                        }
                    }
                    // The one prominent action, when something needs you; a quiet look again when nothing does.
                    Verb {
                        id: action
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: !store.talk.live && !store.talk.ended
                        primary: !store.readFailed && store.summary.needs > 0
                        text: action.primary ? Words.tr("Fix what's safe") : Words.tr("Look again")
                        glyph: action.primary ? "" : "restart"
                        onClicked: action.primary ? store.fixSafe() : store.refresh()
                    }
                }

                // --- The computer, part by part, and the one chosen ---
                // The case: a line round the parts inside. Its lid runs through the security row, whose checks sit
                // on it; updates come in above it and backups leave below. It takes the colour security has.
                // In a narrow window the parts scroll; in a wide one they always fit, as their rows shrink to it.
                Flickable {
                    id: parts
                    anchors { left: parent.left; top: summaryBox.bottom; topMargin: Style.stepRegion; bottom: parent.bottom }
                    width: list.width
                    visible: page.listShown
                    contentWidth: width
                    contentHeight: list.height + Style.stepBlock + checked.height
                    interactive: contentHeight > height
                    clip: interactive
                    boundsBehavior: Flickable.StopAtBounds
                Rectangle {
                    id: chassis
                    readonly property var ids: store.shown.map(a => a.id)
                    readonly property int lid: ids.indexOf("security")
                    readonly property int first: ids.findIndex(id => store.inside.includes(id))
                    readonly property int last: { let n = -1; for (let i = 0; i < ids.length; i++) if (store.inside.includes(ids[i])) n = i; return n; }
                    readonly property int pitch: list.tall + Style.rowGap
                    readonly property string guard: store.byId["security"] ? store.byId["security"].status : "none"
                    visible: first >= 0 && list.drawn > 0
                    x: list.x + Sizes.inset - Style.stepSnug
                    width: list.drawn + Style.stepSnug * 2
                    y: list.y + (lid >= 0 && lid < first ? lid * pitch + list.tall / 2 : first * pitch)
                    height: list.y + last * pitch + list.tall - y
                    radius: Sizes.caseRadius
                    color: "transparent"
                    border.width: Style.hairline
                    border.color: guard === "failed" ? Theme.danger : guard === "waits" ? Theme.waiting : Theme.tint(Sizes.caseInk)
                }
                Column {
                    id: list
                    // The drawing grows with the window: a share of it, between the narrowest that reads and
                    // the widest that still looks like parts and not stripes.
                    // Too narrow for a drawing that still reads as the parts, the list is the names alone.
                    readonly property int drawn: page.stacked ? (page.width - Sizes.words < Sizes.vesselNarrow ? 0 : Math.min(Sizes.vessel, page.width - Sizes.words))
                        : Math.max(Sizes.vessel, Math.min(Sizes.vesselMax, Math.round(page.width * Sizes.listShare) - Sizes.words))
                    width: page.stacked ? page.width : drawn + Sizes.words
                    // And its rows with the window's height, so a tall window is filled, not left half empty; the
                    // line under them saying when it looked keeps its room.
                    // Rows shrink to Sizes.rowMin so they fit; a window shorter still scrolls them, with a fade.
                    readonly property int tall: Math.max(Sizes.rowMin, Math.min(Sizes.rowMax, Math.floor((parts.height - Style.stepBlock - checked.height) / Math.max(1, store.shown.length)) - Style.rowGap))
                    spacing: Style.rowGap
                    Repeater {
                        model: page.order
                        AreaRow {
                            width: list.width
                            drawn: list.drawn
                            height: list.tall
                            area: modelData
                            selected: !store.talk.live && !store.talk.ended && store.current !== null && store.current.id === modelData.id
                            onClicked: { if (!store.talk.live) { store.talk.ended = false; store.select(modelData.id); page.showingDetail = page.stacked; } }
                        }
                    }
                }
                Label {
                    id: checked
                    anchors { left: list.left; top: list.bottom; topMargin: Style.stepBlock }
                    width: list.width
                    text: store.checkedWords(store.now)
                    micro: true
                    dim: Style.textFaint
                    leftPadding: Style.stepGroup
                }
                }
                // There is more below: a soft fade at the foot of the parts while they scroll.
                Rectangle {
                    anchors { left: parts.left; right: parts.right; bottom: parts.bottom }
                    height: Style.fadeEdge
                    visible: parts.visible && parts.interactive && !parts.atYEnd
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.withAlpha(Theme.background, 0) }
                        GradientStop { position: 1.0; color: Theme.background }
                    }
                }
                Rectangle {
                    id: divider
                    anchors { left: parts.right; leftMargin: Style.stepRegion; top: parts.top; bottom: parent.bottom }
                    visible: !page.stacked
                    width: Style.hairline
                    color: Theme.tint(Style.lineHair)
                }
                Verb {
                    id: allParts
                    anchors { left: parent.left; top: parts.top }
                    visible: page.stacked && page.showingDetail && !store.talk.live && !store.talk.ended
                    text: Words.tr("All parts")
                    glyph: "prev"
                    onClicked: page.showingDetail = false
                }
                Detail {
                    x: page.stacked ? 0 : divider.x + divider.width + Style.stepRegionWide
                    y: page.stacked ? allParts.y + allParts.height + Style.stepBlock : parts.y
                    height: parent.height - y
                    width: page.stacked ? parent.width : Math.min(Sizes.detailMax, parent.width - x)
                    health: store
                    visible: !store.talk.live && !store.talk.ended && (!page.stacked || page.showingDetail)
                }
                RunView {
                    x: page.stacked ? 0 : divider.x + divider.width + Style.stepRegionWide
                    y: parts.y
                    height: parent.height - y
                    width: page.stacked ? parent.width : Math.min(Sizes.detailMax, parent.width - x)
                    talk: store.talk
                    visible: store.talk.live || store.talk.ended
                    onClosed: store.talk.ended = false
                }
            }

            ReportSheet {
                id: report
                anchors.fill: parent
                visible: opacity > 0
                enabled: store.report
                opacity: store.report ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
                onClosed: store.report = false
            }
        }
    }
}
