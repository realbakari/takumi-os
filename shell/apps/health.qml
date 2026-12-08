// Computer Health: how this computer is, in one window. One sentence for the whole machine ("All good", "2 things
// need you") with at most one prominent action (Fix what's safe: takumi doctor, its steps shown here), then each area
// with its state in words, its real numbers and what can be done. A window of its own (qs -p, started by takumi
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

    FloatingWindow {
        id: win
        title: "Computer Health"  // words: the window's title is the app entry's name, which the Core matches to its face
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.background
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
                    else return;
                    event.accepted = true;
                    return;
                }
                if (store.report || store.talk.live) return;
                switch (event.key) {
                case Qt.Key_Up: store.step(-1); break;
                case Qt.Key_Down: store.step(1); break;
                case Qt.Key_Home: store.step(-store.areas.length); break;
                case Qt.Key_End: store.step(store.areas.length); break;
                default: return;
                }
                event.accepted = true;
            }

            // While it looks for the first time: one line in the middle of the window.
            Label {
                anchors.centerIn: parent
                width: Math.min(parent.width - Sizes.pad * 2, Sizes.readable)
                visible: !store.loaded
                horizontalAlignment: Text.AlignHCenter
                text: Words.tr("Looking at this computer…")
                font.pixelSize: Style.subtitle
                dim: Style.textDim
                wrapMode: Text.WordWrap
            }

            Item {
                id: page
                anchors.fill: parent
                anchors.margins: Sizes.pad
                visible: opacity > 0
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
                            text: store.summary.summary
                            font.pixelSize: Style.display
                            font.weight: Font.DemiBold
                        }
                        Label {
                            width: Math.min(parent.width, Sizes.readable * 1.6)
                            text: store.summary.first !== "" ? store.summary.first
                                : Words.tr("Battery, storage, updates, backups, security, temperatures, memory and drives all look right")
                            font.pixelSize: Style.body
                            dim: Style.textDim
                            wrapMode: Text.WordWrap
                            elide: Text.ElideRight
                            maximumLineCount: 2
                        }
                    }
                    // The one prominent action, when something needs you; a quiet look again when nothing does.
                    Verb {
                        id: action
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        visible: !store.talk.live && !store.talk.ended
                        primary: store.summary.needs > 0
                        text: store.summary.needs > 0 ? Words.tr("Fix what's safe") : Words.tr("Look again")
                        glyph: store.summary.needs > 0 ? "" : "restart"
                        onClicked: store.summary.needs > 0 ? store.fixSafe() : store.refresh()
                    }
                }

                // --- The areas, and the one chosen ---
                Column {
                    id: list
                    anchors { left: parent.left; top: summaryBox.bottom; topMargin: Style.stepRegionWide }
                    width: Sizes.list
                    spacing: Style.rowGap
                    Repeater {
                        model: store.areas
                        AreaRow {
                            width: list.width
                            area: modelData
                            selected: !store.talk.live && !store.talk.ended && store.current !== null && store.current.id === modelData.id
                            onClicked: { if (!store.talk.live) { store.talk.ended = false; store.select(modelData.id); } }
                        }
                    }
                }
                Label {
                    anchors { left: list.left; top: list.bottom; topMargin: Style.stepBlock }
                    width: list.width
                    text: store.checkedWords(store.now)
                    micro: true
                    dim: Style.textFaint
                    leftPadding: Style.stepGroup
                }
                Rectangle {
                    id: divider
                    anchors { left: list.right; leftMargin: Style.stepRegion; top: list.top; bottom: parent.bottom }
                    width: Style.hairline
                    color: Theme.tint(Style.lineHair)
                }
                Detail {
                    anchors { left: divider.right; leftMargin: Style.stepRegionWide; right: parent.right; top: list.top; bottom: parent.bottom }
                    health: store
                    visible: !store.talk.live && !store.talk.ended
                }
                RunView {
                    anchors { left: divider.right; leftMargin: Style.stepRegionWide; right: parent.right; top: list.top; bottom: parent.bottom }
                    talk: store.talk
                    visible: store.talk.live || store.talk.ended
                    onClosed: store.talk.ended = false
                }
            }

            ReportSheet {
                id: report
                anchors.fill: parent
                visible: opacity > 0
                opacity: store.report ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
                onClosed: store.report = false
            }
        }
    }
}
