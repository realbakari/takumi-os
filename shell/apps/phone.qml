// Phone: your phone beside you, through KDE Connect. Not paired yet, one page that pairs it, the code both screens
// show as its one large number. Paired, the phone on the left (connected or not, its battery, its signal, ringing it,
// sharing the clipboard both ways) and a section on the right: Messages (its texts, answered in place),
// Notifications, Photos (its camera, copied into Pictures) and Send. Whatever the phone cannot do says why, with the
// one thing that helps. A window of its own, started by takumi phone open (its app entry:
// default/applications/takumi-phone.desktop); the commands under commands/phone do the work. See docs/phone.md.
import QtQuick
import Quickshell
import "Look"
import "Parts"
import "Shared"
import "Phone"

ShellRoot {
    id: root

    PhoneState { id: phone }
    // Installing what photos need, asked for by its own button: the password is asked in the Core.
    Talk {
        id: setup
        consented: true
        onFinished: c => { phone.say(c === 0 ? Words.tr("sshfs is installed") : setup.said, c !== 0 && !setup.stopped); phone.loadPhotos(); }
    }

    FloatingWindow {
        id: win
        title: "Phone"             // words: commands/phone/open finds the window by this title
        implicitWidth: Sizes.windowWidth
        implicitHeight: Sizes.windowHeight
        color: Theme.background
        AppSurface {}
        // Closed by its owner (Super+W, niri's close): the app ends, as an app does.
        onVisibleChanged: if (!visible) Qt.quit()

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; return; }
                if (!phone.paired) { event.accepted = pair.key(event); return; }
                if (ctrl) {
                    const to = { [Qt.Key_1]: "messages", [Qt.Key_2]: "notifications", [Qt.Key_3]: "photos", [Qt.Key_4]: "send" }[event.key];
                    if (to) { phone.go(to); keys.forceActiveFocus(); event.accepted = true; return; }
                }
                const page = { messages: messages, notifications: notifications, photos: photos, send: sending }[phone.section];
                event.accepted = page ? page.key(event) : false;
            }

            // Nothing until the first read: no flash of the pairing page for a phone that is paired.
            PairPage {
                id: pair
                anchors.fill: parent
                ps: phone
                visible: opacity > 0
                enabled: phone.loaded && !phone.paired
                opacity: enabled ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
            }

            Item {
                id: main
                anchors.fill: parent
                anchors.margins: Sizes.pad
                visible: opacity > 0
                enabled: phone.loaded && phone.paired
                opacity: enabled ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }

                Rail {
                    id: rail
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Sizes.rail
                    ps: phone
                }
                Rectangle {
                    id: edge
                    anchors.left: rail.right
                    anchors.leftMargin: Style.stepRegion
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Style.hairline
                    color: Theme.tint(Style.lineHair)
                }

                // The section open; one fades in as the other fades out, and nothing moves.
                Item {
                    id: pane
                    anchors.left: edge.right
                    anchors.leftMargin: Style.stepRegionWide
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: said.top
                    anchors.bottomMargin: Style.stepGroup

                    MessagesPage {
                        id: messages
                        anchors.fill: parent
                        ps: phone
                        visible: opacity > 0
                        enabled: phone.section === "messages"
                        opacity: enabled ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Style.fade } }
                    }
                    NotificationsPage {
                        id: notifications
                        anchors.fill: parent
                        ps: phone
                        visible: opacity > 0
                        enabled: phone.section === "notifications"
                        opacity: enabled ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Style.fade } }
                    }
                    PhotosPage {
                        id: photos
                        anchors.fill: parent
                        ps: phone
                        visible: opacity > 0
                        enabled: phone.section === "photos"
                        opacity: enabled ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Style.fade } }
                        onSetupWanted: setup.start(["takumi", "phone", "photos", "--setup"])
                    }
                    SendPage {
                        id: sending
                        anchors.fill: parent
                        ps: phone
                        visible: opacity > 0
                        enabled: phone.section === "send"
                        opacity: enabled ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Style.fade } }
                    }
                }

                // What the last verb said, under the page: red only when it went wrong.
                Label {
                    id: said
                    anchors.left: pane.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: Style.rowHeightCompact
                    text: setup.live ? (setup.note || Words.tr("Installing sshfs…")) : phone.said
                    color: phone.saidBad && !setup.live ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.body
                }
            }
        }
    }
}
