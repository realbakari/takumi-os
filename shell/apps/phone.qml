//@ pragma NativeTextRendering
// Phone: your phone beside you, through KDE Connect. Not paired yet, one page that pairs it, the code both screens
// show as its one large number. Paired, its sections are the window's tabs: Messages (its texts, answered in place),
// Notifications, Photos (its camera, copied into Pictures), Send, and This phone (its battery and signal, ringing it,
// the clipboard both ways, forgetting it); at the bar's end the phone itself, "Pixel 8 · 82%". KDE Connect not
// running, the window says so and starts it. Whatever the phone cannot do says why, with the one thing that helps.
// A window of its own, started by takumi phone open (its app entry: default/applications/takumi-phone.desktop); the
// commands under commands/phone do the work. See docs/phone.md.
import QtQuick
import Quickshell
import "Look"
import "Parts"
import "Shared"
import "Phone"

ShellRoot {
    id: root

    PhoneState {
        id: phone
        working: setup.live ? (setup.note || Words.tr("Installing sshfs…")) : ""
        onRingAskedChanged: thisPhone.ring()
    }
    // Installing what photos need, asked for by its own button: the password is asked in the Core.
    Talk {
        id: setup
        consented: true
        onFinished: c => { phone.say(c === 0 ? Words.tr("sshfs is installed") : setup.said, c !== 0 && !setup.stopped); phone.loadPhotos(); }
    }

    AppWindow {
        id: win
        title: "Phone"             // words: commands/phone/open finds the window by this title
        preferredWidth: Sizes.windowWidth
        preferredHeight: Sizes.windowHeight
        color: Theme.background
        // Its sections, once there is a phone; the bar keeps the name while there is none.
        toolbar: phone.loaded && phone.paired && !phone.daemonDown ? sections : null
        Component {
            id: sections
            Item {
                clip: true
                implicitWidth: Style.stepBlock + tabRow.implicitWidth + Style.stepItem
                BarTabs {
                    id: tabRow
                    anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                    compact: win.width < Sizes.tight
                    spacing: compact ? Style.stepItem : Style.stepBlock
                    tabs: [{ id: "messages", label: Words.tr("Messages"), count: phone.unread || "" },
                           { id: "notifications", label: Words.tr("Notifications"), count: phone.notes.length || "" },
                           { id: "photos", label: Words.tr("Photos") }, { id: "send", label: Words.tr("Send") }, { id: "phone", label: Words.tr("This phone") }]
                    current: phone.section
                    onChosen: id => { phone.go(id); keys.forceActiveFocus(); }
                }
                // The phone at the bar's end, where it fits: a low battery in amber
                Label {
                    anchors { left: tabRow.right; leftMargin: Style.stepRegion; right: parent.right; rightMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                    visible: implicitWidth <= width
                    horizontalAlignment: Text.AlignRight
                    text: phone.sentence
                    color: phone.low ? Theme.waitingText : Theme.withAlpha(Theme.foreground, Style.textDim)
                    font.pixelSize: Style.caption
                }
            }
        }
        // Closed by its owner (Super+W, niri's close): the app ends, as an app does.
        onVisibleChanged: if (!visible) Qt.quit()

        FocusScope {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: event => {
                const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                if (ctrl && (event.key === Qt.Key_W || event.key === Qt.Key_Q)) { Qt.quit(); event.accepted = true; return; }
                if (phone.daemonDown) {
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { phone.startDaemon(); event.accepted = true; }
                    return;
                }
                if (!phone.paired) { event.accepted = pair.key(event); return; }
                if (ctrl) {
                    const to = { [Qt.Key_1]: "messages", [Qt.Key_2]: "notifications", [Qt.Key_3]: "photos", [Qt.Key_4]: "send", [Qt.Key_5]: "phone" }[event.key];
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
                enabled: phone.loaded && !phone.paired && !phone.daemonDown
                opacity: enabled ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
            }
            // KDE Connect is set up but not running: the phone is still paired, so this says so, not "pair one".
            Why {
                anchors.fill: parent
                visible: opacity > 0
                enabled: phone.loaded && phone.daemonDown
                opacity: enabled ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }
                glyph: "phone"
                title: Words.tr("KDE Connect is not running")
                detail: phone.busy || (phone.saidBad ? phone.said : Words.tr("Phone reaches your phone through it. It starts with your session, and has stopped since."))
                verb: phone.busy ? "" : Words.tr("Start it")
                verbGlyph: "restart"
                onAct: phone.startDaemon()
            }

            // The section open; one fades in as the other fades out, and nothing moves. Each page keeps the window's
            // margins itself, so its lists run to the window's edges.
            Item {
                id: main
                anchors.fill: parent
                visible: opacity > 0
                enabled: phone.loaded && phone.paired && !phone.daemonDown
                opacity: enabled ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.calmFade } }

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
                ThisPhonePage {
                    id: thisPhone
                    anchors.fill: parent
                    ps: phone
                    visible: opacity > 0
                    enabled: phone.section === "phone"
                    opacity: enabled ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Style.fade } }
                }
            }
        }
    }
}
