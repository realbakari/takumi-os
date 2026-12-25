// The face the Lock and the login screen share: the time and the date in the sky, and under them whose computer it
// is and one line. The password is typed on the line, the same one the start and restart screen has
// (default/plymouth/takumi/takumi.script, Parts/Arrival.qml): in the accent while it waits for you, a light running
// along it while the password is checked, red after a wrong one. On it stands one word, or a dot for each letter;
// under it, what else there is to say: a wrong password, Caps Lock, why the computer could not restart.
// Typing goes straight to it; Enter or the arrow at its end submits; a failure shakes it; the eye beside the arrow
// shows the password typed, and hides it again.
// Given the sky's horizon, the face keeps off the painting's lines: the time and date in the sky above the ridges,
// whose computer it is and the line on the open ground below the horizon. At the edges of the screen, the Lock has the
// connection, media controls, the keyboard layout (a press goes to the next, so the password is typed in the right
// one) and the battery; the login screen has Restart and Shut down.
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import "../Look"
import "../Look/Dates.js" as Dates

Item {
    id: face
    property string user: ""
    property string name: ""               // the name the account gives (GECOS); the login when it gives none
    readonly property string shownName: name || user
    property var poll: null               // the Lock passes these; the login screen has neither
    property var niri: null
    property bool capsOn: false           // seen from what typing produces: a capital without Shift
    readonly property var player: poll ? (Mpris.players.values.find(p => p.isPlaying && p.canTogglePlaying)
        ?? Mpris.players.values.find(p => p.canTogglePlaying) ?? null) : null
    property bool busy: false
    property bool failed: false
    property string failText: ""           // what to say instead of Words.tr("Try again") (the Lock: "Locked for 2 minutes")
    property bool fingerOn: false          // the sensor is listening (the Lock only)
    property bool fingerMissed: false      // that finger was not known
    property bool fingerDone: false        // three wrong fingers: only the password now
    property string hint: fingerOn ? Words.tr("Touch the sensor or type your password") : Words.tr("Type your password")
    property alias typed: entry.text
    property string avatarPath: ""
    property bool shown: false             // the password is shown in letters, not dots (the eye)
    readonly property bool showFailure: failed && !busy && !typed.length
    readonly property bool hasLayouts: !!niri && niri.layouts.length > 1
    // A submit on any display clears the fields on every display.
    onBusyChanged: if (busy) { typed = ""; shown = false; }
    onTypedChanged: if (!typed.length) shown = false
    onVisibleChanged: if (!visible) { typed = ""; shown = false; }
    Window.onActiveChanged: if (!Window.active) shown = false
    function togglePassword() { if (!busy && typed.length) shown = !shown; }
    function switchLayout() {
        if (!hasLayouts || busy) return;
        shown = false;
        capsOn = false;
        niri.nextLayout();
    }
    // Where the sky's horizon falls on this face, and the top of what is painted on it (SkyCanvas.groundY and
    // ridgeTop); -1 when not known: then everything sits centred as one column.
    property real horizon: -1
    property real ridgeTop: -1

    // It fills the item it is put in. A screen smaller than the face is laid out for (a VM's window before it is
    // made full screen, a small panel) keeps the face whole: laid out at the size it needs and drawn smaller,
    // never one part over another. A large screen that is not scaled up gets a larger face, in the start screen's own
    // steps (one and a half from 1000 lines, twice from 1400), so the line is as long there as here. The horizon and
    // ridge above are given in the screen's own units.
    readonly property real step: !parent ? 1 : parent.height >= 1400 ? 2 : parent.height >= 1000 ? 1.5 : 1
    readonly property real fit: parent ? Math.max(0.2, Math.min(step, parent.width / Style.space(480), parent.height / Style.space(600))) : 1
    // Made larger, the letters are drawn from their outlines: from the screen's own pixels they would only be enlarged.
    readonly property int letters: fit > 1 ? Text.CurveRendering : Text.NativeRendering
    x: 0; y: 0
    width: parent ? parent.width / fit : 0
    height: parent ? parent.height / fit : 0
    scale: fit
    transformOrigin: Item.TopLeft
    readonly property real hz: horizon < 0 ? -1 : horizon / fit
    readonly property real rt: ridgeTop < 0 ? -1 : ridgeTop / fit
    property string note: ""               // under the line, when there is nothing more pressing to say
    // The login screen hides the line while the start screen's travels onto it (Parts/Arrival.qml).
    property bool lineShown: true
    property real reveal: 1
    readonly property alias line: fieldLine
    signal submitted(string secret)
    signal keyActivity()
    property bool asleep: false     // the screen is blanked: the key that wakes it only wakes it
    function submit() { if (!busy && typed.length) { const s = typed; typed = ""; shown = false; submitted(s); } }
    // The login screen offers to restart or shut down: nobody is logged in, so nothing is open to lose.
    property bool canStop: false
    signal stopRequested(string how)       // "restart" or "off"
    // Pressed with the keys, either asks once more: a Tab nobody noticed must not turn the Enter after a password into
    // a restart. The pointer aims, so a click or a finger does it at once.
    property string armed: ""
    Timer { id: disarm; interval: 5000; onTriggered: face.armed = "" }
    function stopPressed(how, byKeys) {
        if (byKeys && !asleep && armed !== how) { armed = how; disarm.restart(); return; }
        armed = "";
        stopRequested(how);
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // Greeter identity arrives asynchronously. Resolve only this account's picture.
    Process {
        id: avatarProbe
        command: [
            "sh", "-c",
            'if [ "$2" = true ]; then set -- "/var/lib/takumi/greeter/avatar-$1" "${TAKUMI_AVATAR:-}" "/var/lib/AccountsService/icons/$1"; ' +
            'else set -- "$HOME/.config/takumi/avatar" "$HOME/.face" "/var/lib/AccountsService/icons/$1"; fi; ' +
            'for p do [ -f "$p" ] && [ -r "$p" ] && [ -s "$p" ] && { printf "%s" "$p"; break; }; done',
            "_", face.user, String(face.canStop)
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = this.text;
                face.avatarPath = p ? "file://" + p.split("/").map(encodeURIComponent).join("/") : "";
            }
        }
    }
    function readAvatar() {
        avatarPath = "";
        if (user && !avatarProbe.running) avatarProbe.running = true;
    }
    Component.onCompleted: Qt.callLater(readAvatar)
    onUserChanged: { typed = ""; Qt.callLater(readAvatar); }     // what was typed was for the one before

    // Arriving: the line draws out from its middle (0 to 1), as quickly as anything arrives. A lock happens many times
    // a day, so it never makes you wait for it.
    property real frame: 0
    NumberAnimation on frame { from: 0; to: 1; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }

    // Over a picture the light goes down as the screen locks: the theme's ground lies over all of it, evenly, as deep as
    // the clock, the date, the name and the words at the line need to read there and no deeper (SkyCanvas.hazeAt). A shade behind the words
    // alone would be a dark patch on somebody's photograph. The painted sky needs none.
    property var sky: null
    readonly property bool photo: !!sky && sky.probed && sky.targetWallpaper !== ""
    readonly property real quiet: photo ? 1 : Style.textDim     // the date and AM or PM: over a picture in full ink
    function needs(x, y, w, h, strength, ratio) { return sky.hazeAt(x * fit, y * fit, w * fit, h * fit, strength, ratio); }
    Rectangle {
        readonly property real clockAt: upper.y
        readonly property real reach: bigTime.implicitWidth / 2 + (ampm.visible ? ampm.implicitWidth + Style.space(8) : 0)
        width: face.width; height: face.height
        color: Theme.background
        opacity: !face.photo ? 0 : face.reveal * Math.max(
            face.needs(face.width / 2 - reach, clockAt, 2 * reach, bigTime.implicitHeight, 1, 3),
            face.needs(face.width / 2 - dateLabel.implicitWidth / 2, clockAt + bigTime.implicitHeight + Style.space(10), dateLabel.implicitWidth, dateLabel.implicitHeight, face.quiet),
            face.needs(face.width / 2 - whose.width / 2, lower.y + avatarWrap.height + Style.space(12), whose.width, whose.implicitHeight, 1),
            face.needs(face.width / 2 - Style.lockLine / 2, lower.y + slot.y, Style.lockLine, slot.height + Style.space(34), 0.88))
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Style.retint; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
    }

    // What is only read, not pressed, stands on the buttons' glass over a picture, whose colours nobody chose for it.
    component Reading: Rectangle {
        id: reading
        property bool grounded: false
        default property alias words: held.data
        width: held.childrenRect.width + (grounded ? Style.space(24) : 0)
        height: grounded ? Style.space(34) : held.childrenRect.height
        radius: Style.buttonRadius
        color: grounded ? Theme.withAlpha(Theme.surface, 0.75) : "transparent"
        Item { id: held; anchors.centerIn: parent; width: childrenRect.width; height: childrenRect.height }
    }

    // Top left: how this computer is connected (the Lock only).
    Reading {
        visible: !!face.poll
        grounded: face.photo
        anchors { left: parent.left; top: parent.top; leftMargin: Style.lockEdge; topMargin: Style.lockEdge }
        opacity: face.reveal * face.frame
        Row {
            spacing: Style.space(8)
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(6); height: width; radius: width / 2
                // Grey when it is connected (the accent means chosen, not fine), amber when it waits on you.
                color: !face.poll || face.poll.link === "none" ? Theme.tint(0.35) : face.poll.attention ? Theme.waiting : Theme.tint(Style.textDim)
            }
            Label { renderType: face.letters
                anchors.verticalCenter: parent.verticalCenter
                micro: true
                text: !face.poll ? "" : face.poll.link === "none" ? Words.tr("Offline")
                    : (face.poll.link === "wifi" ? Words.tr("Wi-Fi") : Words.tr("Wired")) + (face.poll.attention ? " · " + Words.tr("no internet") : "")
                      + (face.poll.vpn ? " · " + Words.tr("VPN") : "")
            }
        }
    }

    // Where the two groups go. With the horizon known and room under it for the whole lower group (the finger's
    // mark counted, so the face does not move when the sensor starts listening): the lower group stands
    // just under the horizon, never over it, and the upper group is centred in the sky above the ridges.
    // Without that room, or without a horizon: one column, centred, as it always was.
    readonly property real lowerMost: lower.height - fingerSlot.height + (poll ? Style.space(48) : 0)
    readonly property real bottomKeep: Style.space(36)     // the buttons at the bottom keep to the corners
    readonly property real lowerAt: hz < 0 ? -1
        : Math.max(hz + Style.space(8), Math.min(hz + Style.space(28), height - bottomKeep - lowerMost))
    readonly property bool split: lowerAt >= Math.max(Style.space(48), (skyRoom - upper.height) / 2) + upper.height + Style.space(44)
        && lowerAt + lowerMost <= height - bottomKeep
    // One column: the time in the upper third, the line seven tenths down, further apart the taller the screen is.
    readonly property real stackLower: Math.min(height - bottomKeep - lowerMost,
        Math.max(Style.space(48) + upper.height + Style.space(28), height * 0.70 - slot.y - slot.height))
    readonly property real stackTop: Math.max(Style.space(48), Math.min(height * 0.28 - upper.height / 2, stackLower - upper.height - Style.space(28)))
    readonly property real skyRoom: (rt > 0 ? rt : hz) - Style.space(16)

    Column {
        id: upper
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.split ? Math.max(Style.space(48), (face.skyRoom - height) / 2) : face.stackTop
        // While the login screen arrives from the start screen the time waits, then comes up with a small rise
        // (reveal 0 to 1).
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: face.reveal
            transform: Translate { y: (1 - face.reveal) * Style.space(12) }
            Item {
                // Centre the digits themselves on the vertical axis; AM/PM hangs optically to the right.
                anchors.horizontalCenter: parent.horizontalCenter
                width: bigTime.implicitWidth
                height: bigTime.implicitHeight
                Label { renderType: face.letters
                    id: bigTime
                    readonly property real size: Math.min(Style.space(150), face.height * 0.15)
                    text: Style.formatLockTime(clock.date)
                    readonly property string lettering: face.canStop ? "light" : Style.lockClock
                    font.pixelSize: Math.min(size, face.width * 0.23)
                    font.family: Style.lockFamily(lettering)
                    font.weight: Style.lockWeight(lettering)
                    tracked: false; font.letterSpacing: lettering === "digital" ? 0 : size * Style.displayTracking
                    elide: Text.ElideNone
                }
                Label { renderType: face.letters
                    id: ampm
                    visible: Style.formatMeridiem(clock.date) !== ""
                    anchors { left: bigTime.right; leftMargin: Style.space(8); baseline: bigTime.baseline }
                    text: Style.formatMeridiem(clock.date)
                    font.pixelSize: Style.heading
                    font.weight: Font.Medium
                    dim: face.quiet
                    elide: Text.ElideNone
                }
            }
            Item { width: 1; height: Style.space(10) }
            // The date belongs to the clock: close under it, large enough to read from across a room.
            Label { renderType: face.letters; id: dateLabel; anchors.horizontalCenter: parent.horizontalCenter; text: Words.locale.toString(clock.date, Dates.dayMonth(Words.locale.dateFormat(Locale.LongFormat))); font.pixelSize: Style.title; dim: face.quiet; elide: Text.ElideNone }
        }
    }

    // Whose computer it is and its line: lower down the same column, or on the ground under the horizon (above).
    Column {
        id: lower
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.split ? face.lowerAt : face.stackLower
        // Circular profile picture (or sculpted monogram when no photo is set yet).
        Item {
            id: avatarWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: Style.lockAvatar; height: Style.lockAvatar
            opacity: face.reveal
            // Drawn live only: the shadow kept for computers without 3D is a rounded square (Elevation.qml).
            Elevation { visible: Style.glow; anchors.fill: parent; radius: width / 2; level: 16 }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: Theme.withAlpha(Theme.surface, Style.lockGlass)
                border.width: Style.hairline
                border.color: Theme.tint(Style.rimTop)
                Label { renderType: face.letters
                    visible: !portrait.ready
                    anchors.centerIn: parent
                    text: face.shownName ? face.shownName.charAt(0).toUpperCase() : "匠"
                    font.pixelSize: Style.space(26); font.weight: Font.Light
                    color: Theme.withAlpha(Theme.foreground, 0.88)
                    elide: Text.ElideNone
                }
                ProfilePhoto {
                    id: portrait
                    anchors.fill: parent
                    anchors.margins: Style.hairline
                    path: face.avatarPath
                }
            }
        }
        Item { width: 1; height: Style.space(12) }
        Label { renderType: face.letters
            id: whose
            anchors.horizontalCenter: parent.horizontalCenter
            text: face.shownName
            opacity: face.reveal
            width: Math.min(implicitWidth, face.width - Style.stepRegionWide * 2)
            font.pixelSize: Style.subtitle; font.weight: Font.Medium
            color: Theme.foreground
        }
        Item { width: 1; height: Style.space(8) }
        Item {
            id: slot
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(face.width - Style.stepRegionWide * 2, Style.lockLine)
            height: Style.lockSlot
            transform: Translate { id: shakeX }
            readonly property real ends: eyeButton.width + go.width + Style.space(16)     // kept free at both sides, so what is typed stays in the middle
            // The line itself, and the light along it while the password is checked.
            Item {
                id: fieldLine
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                width: parent.width * face.frame
                height: Math.max(2, Math.round(Style.space(1.5)))
                opacity: face.lineShown ? 1 : 0
                FadedLine {
                    anchors.fill: parent
                    hue: face.showFailure ? Theme.danger : face.busy ? Theme.tint(Style.rimTop) : Theme.accent
                    Behavior on hue { ColorAnimation { duration: Style.recolor } }
                }
                Rectangle {
                    id: runner
                    property real run: 0.5
                    visible: face.busy
                    width: parent.width / 3; height: parent.height
                    x: (parent.width - width) * run * run * (3 - 2 * run)
                    opacity: Math.sin(run * Math.PI)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: Theme.withAlpha(Theme.accent, 0) }
                        GradientStop { position: 0.5; color: Theme.accent }
                        GradientStop { position: 1; color: Theme.withAlpha(Theme.accent, 0) }
                    }
                    // Only while something is checked; at rest in the middle with reduced motion.
                    NumberAnimation on run {
                        running: runner.visible && Style.continuousMotion
                        from: 0; to: 1; duration: 1600; loops: Animation.Infinite
                        onStopped: runner.run = 0.5
                    }
                }
            }
            Row {
                visible: face.typed.length > 0 && !face.shown
                anchors.centerIn: parent
                spacing: Style.space(10)
                Repeater { model: Math.min(face.typed.length, Style.lockDots)
                    delegate: Rectangle {
                        width: Style.space(7); height: width; radius: width / 2; color: Theme.foreground
                        // A key typed many times a minute: the dot simply appears, nothing animates.
                    } }
            }
            // Shown: the letters themselves, the end of a long one kept in view (nothing animates per key).
            Label { renderType: face.letters
                visible: face.typed.length > 0 && face.shown
                anchors.centerIn: parent
                width: slot.width - 2 * slot.ends
                horizontalAlignment: Text.AlignHCenter
                text: visible ? face.typed : ""
                Accessible.ignored: true
                elide: Text.ElideLeft
                font.pixelSize: Style.subtitle
            }
            Label { renderType: face.letters
                visible: face.typed.length === 0
                opacity: face.reveal
                anchors.centerIn: parent
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: face.busy ? Words.tr("Checking…") : face.hint
                wrapMode: Text.Wrap
                maximumLineCount: 2
                dim: face.photo ? 0.88 : Style.textDim
                font.pixelSize: Style.subtitle
            }
            // Show or hide what is typed. It stays in one place, left of where the arrow comes, so nothing moves
            // as typing starts; a press does not take the keys from the line.
            Item {
                id: eyeButton
                visible: face.typed.length > 0 && !face.busy
                anchors { right: parent.right; rightMargin: go.width + Style.space(8); verticalCenter: parent.verticalCenter }
                width: Style.space(28); height: width
                Accessible.role: Accessible.Button
                Accessible.name: Words.tr(face.shown ? "Hide password" : "Show password")  // words: both said through Words
                Accessible.onPressAction: face.togglePassword()
                // The eye, drawn as Icon.qml draws (a 24 grid, a 1.6 stroke, round ends) from Takumi's own path: open
                // while the password shows, struck through while it is hidden. Kept in this file, not a new Part, so
                // a running shell reloads it in place.
                Item {
                    anchors.centerIn: parent
                    width: Style.iconSmall; height: width
                    scale: eyeArea.pressed ? Style.press : 1
                    Behavior on scale { NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
                    Shape {
                        width: 24; height: 24
                        scale: Style.iconSmall / 24
                        transformOrigin: Item.TopLeft
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: Theme.withAlpha(Theme.foreground, eyeArea.containsMouse || face.shown ? Style.textDim : Style.textFaint)
                            strokeWidth: 1.6
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg {
                                path: "M2.5 12C4.6 7.9 8 5.75 12 5.75C16 5.75 19.4 7.9 21.5 12C19.4 16.1 16 18.25 12 18.25C8 18.25 4.6 16.1 2.5 12Z"
                                    + " M9.25 12a2.75 2.75 0 1 0 5.5 0a2.75 2.75 0 1 0 -5.5 0"
                                    + (face.shown ? "" : " M4 4L20 20")
                            }
                        }
                    }
                }
                MouseArea { id: eyeArea; anchors.fill: parent; anchors.margins: -Style.space(3); hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: face.togglePassword() }
            }
            // For a hand on the pointer or a finger on the screen: the same as Enter.
            Rectangle {
                id: go
                visible: opacity > 0
                opacity: face.typed.length > 0 && !face.busy ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Style.fade } }
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Style.space(32); height: width; radius: width / 2
                color: goArea.pressed ? Theme.accentTint(0.9) : Theme.accent
                scale: goArea.pressed ? Style.press : 1
                Accessible.role: Accessible.Button
                Accessible.name: Words.tr("Unlock")
                Accessible.onPressAction: face.submit()
                Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; color: Theme.accentInk }
                MouseArea { id: goArea; anchors.fill: parent; anchors.margins: -Style.space(4); cursorShape: Qt.PointingHandCursor; onClicked: face.submit() }
            }
        }
        // Under the line, one thing at a time: what went wrong, Caps Lock, or the note. Its room is kept, so nothing
        // moves when it speaks. The line is the one red; the words are ink.
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.max(slot.width, Math.min(face.width - Style.stepRegionWide * 2, Style.space(480)))
            height: Style.space(34)
            opacity: face.reveal
            Label { renderType: face.letters
                anchors { top: parent.top; topMargin: Style.space(12); left: parent.left; right: parent.right }
                horizontalAlignment: Text.AlignHCenter
                text: face.showFailure && face.armed === "" ? Words.tr(face.failText || "Try again") : face.busy ? "" : face.armed === "restart" ? Words.tr("Press Enter again to restart") : face.armed === "off" ? Words.tr("Press Enter again to shut down") : face.capsOn ? Words.tr("Caps Lock is on") : face.note
                wrapMode: Text.Wrap
                maximumLineCount: 2
                font.pixelSize: Style.caption
                color: face.armed !== "" || (face.capsOn && !face.showFailure) ? Theme.waitingText : Theme.withAlpha(Theme.foreground, 0.88)
            }
        }
        // The finger: a quiet mark while the sensor listens; a wrong finger shakes it and turns it red.
        Item {
            id: fingerSlot
            anchors.horizontalCenter: parent.horizontalCenter
            visible: face.fingerOn || face.fingerMissed
            width: Style.space(40); height: visible ? Style.space(48) : 0
            Icon {
                id: fingerMark
                anchors.horizontalCenter: parent.horizontalCenter
                name: "finger"; size: Style.space(26)
                color: face.fingerMissed ? Theme.danger : Theme.withAlpha(Theme.foreground, Style.textDim)
                Behavior on color { ColorAnimation { duration: Style.recolor } }
                transform: Translate { id: fingerShakeX }
            }
            Label { renderType: face.letters
                anchors { top: fingerMark.bottom; topMargin: Style.space(4); horizontalCenter: parent.horizontalCenter }
                visible: face.fingerMissed
                text: Words.tr("Not recognised"); font.pixelSize: Style.caption; color: Theme.dangerText
            }
        }
    }

    SequentialAnimation {
        id: shake
        NumberAnimation { target: shakeX; property: "x"; to: -Style.space(8); duration: Style.duration(50) }
        NumberAnimation { target: shakeX; property: "x"; to: Style.space(8); duration: Style.duration(70) }
        NumberAnimation { target: shakeX; property: "x"; to: -Style.space(5); duration: Style.duration(60) }
        NumberAnimation { target: shakeX; property: "x"; to: 0; duration: Style.duration(50) }
    }
    // With reduced motion nothing shakes: the red line and the words say it.
    onFailedChanged: if (failed && !Style.reduceMotion) shake.restart()
    SequentialAnimation {
        id: fingerShake
        NumberAnimation { target: fingerShakeX; property: "x"; to: -Style.space(6); duration: Style.duration(50) }
        NumberAnimation { target: fingerShakeX; property: "x"; to: Style.space(6); duration: Style.duration(70) }
        NumberAnimation { target: fingerShakeX; property: "x"; to: 0; duration: Style.duration(60) }
    }
    onFingerMissedChanged: if (fingerMissed && !Style.reduceMotion) fingerShake.restart()

    // What a key does on the line. A letter, and Backspace, are left to the text input under the line (accepted: false),
    // which also joins an accent key with the letter after it: a password can be typed here as it was chosen in Setup.
    function handleKey(event) {
        const waking = face.asleep;
        face.keyActivity();
        event.accepted = true;
        if (waking) return;         // never typed into the password, so waking the screen is not a wrong try
        // Tab and Shift+Tab go on to the buttons (Restart, Shut down, the layout, play), and come back here.
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { event.accepted = false; return; }
        if (face.busy) return;
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const alt = (event.modifiers & Qt.AltModifier) !== 0;
        const shortcut = ctrl && !alt && !(event.modifiers & Qt.GroupSwitchModifier);
        if (event.key === Qt.Key_Escape || (shortcut && event.key === Qt.Key_U)) {
            face.typed = ""; face.shown = false;
        } else if (event.key === Qt.Key_CapsLock) {
            if (!event.isAutoRepeat) face.capsOn = !face.capsOn;
        } else if (event.modifiers & Qt.MetaModifier) {
            return;
        } else if (shortcut) {
            if (!event.isAutoRepeat && event.key === Qt.Key_Space) face.switchLayout();
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            if (!event.isAutoRepeat) face.submit();
        } else if (event.key === Qt.Key_Backspace) {
            event.accepted = false;
        } else if (event.text && !/[\u0000-\u001f\u007f-\u009f]/.test(event.text)) {
            const t = event.text;
            if (t.length === 1 && t.toLowerCase() !== t.toUpperCase())
                face.capsOn = (t === t.toUpperCase()) !== ((event.modifiers & Qt.ShiftModifier) !== 0);
            event.accepted = false;
        }
    }
    function focusLine() { armed = ""; entry.forceActiveFocus(); }
    // A key pressed while a button has the ring, which the button did not want: a letter, Backspace or Escape is meant
    // for the line, and the line takes the keys back with it. On a dark screen any key only lights it.
    function strayKey(event) {
        if (entry.activeFocus) { event.accepted = false; return; }
        const letters = event.text !== "" && event.key !== Qt.Key_Space && !/[\u0000-\u001f\u007f-\u009f]/.test(event.text);
        if (!asleep && !letters && event.key !== Qt.Key_Backspace && event.key !== Qt.Key_Escape) { event.accepted = false; return; }
        focusLine();
        handleKey(event);
        if (event.accepted) return;
        event.accepted = true;
        if (letters) entry.insert(entry.length, event.text);
        else if (event.key === Qt.Key_Backspace) typed = Array.from(typed).slice(0, -1).join("");
    }
    Keys.onPressed: event => strayKey(event)
    // Never seen and never under the pointer: the line draws its dots, or the letters while the eye is open.
    TextInput {
        id: entry
        width: 0; height: 0
        opacity: 0
        focus: true
        activeFocusOnTab: true
        cursorDelegate: Caret { visible: false }
        echoMode: TextInput.Password
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhHiddenText | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
        readOnly: face.busy || face.asleep
        Accessible.role: Accessible.EditableText
        Accessible.name: Words.tr("Password")
        Accessible.passwordEdit: true
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: event => face.handleKey(event)
        onActiveFocusChanged: if (activeFocus) face.armed = ""
    }

    // Playback controls without revealing the title, artist or app to a passer-by.
    Pressable {
        visible: face.player !== null && !face.canStop
        opacity: face.reveal
        anchors { left: parent.left; leftMargin: Style.lockEdge; bottom: parent.bottom; bottomMargin: Style.lockEdge }
        width: media.implicitWidth + Style.space(26); height: Style.space(38); radius: Style.buttonRadius
        raised: true; keyboard: true
        color: Theme.withAlpha(Theme.surface, pressed ? 0.9 : hovered ? 0.75 : Style.lockGlass)
        accessibleName: face.player?.isPlaying ? Words.tr("Pause") : Words.tr("Play")
        onClicked: if (face.player?.canTogglePlaying) face.player.togglePlaying()
        Row {
            id: media
            anchors.centerIn: parent
            spacing: Style.stepItem
            Icon { anchors.verticalCenter: parent.verticalCenter; name: face.player?.isPlaying ? "pause" : "play"; size: Style.iconSmall; color: Theme.foreground }
            Label { renderType: face.letters; anchors.verticalCenter: parent.verticalCenter; text: media.parent.accessibleName; font.pixelSize: Style.caption }
        }
    }

    // Bottom left, on the login screen: restart and shut down, said in words.
    Row {
        visible: face.canStop
        opacity: face.reveal * face.frame
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: Style.lockEdge; bottomMargin: Style.lockEdge }
        spacing: Style.space(8)
        Repeater {
            model: [{ how: "restart", icon: "restart", label: Words.tr("Restart") }, { how: "off", icon: "power", label: Words.tr("Shut down") }]
            delegate: Pressable {
                id: stop
                required property var modelData
                width: stopRow.implicitWidth + Style.space(26); height: Style.space(34); radius: Style.buttonRadius
                accessibleName: modelData.label; raised: true; keyboard: true
                color: pressed ? Theme.withAlpha(Theme.surface, 0.9) : Theme.withAlpha(Theme.surface, hovered ? 0.75 : Style.lockGlass)
                onClicked: face.stopPressed(modelData.how, activeFocus)
                onActiveFocusChanged: face.armed = ""
                Row {
                    id: stopRow
                    anchors.centerIn: parent
                    spacing: Style.space(7)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: stop.modelData.icon; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.85) }
                    Label { renderType: face.letters; anchors.verticalCenter: parent.verticalCenter; text: stop.modelData.label; font.pixelSize: Style.caption; dim: 0.85; elide: Text.ElideNone }
                }
            }
        }
    }

    // The keyboard layout and the battery.
    Row {
        opacity: face.reveal
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Style.lockEdge; bottomMargin: Style.lockEdge }
        spacing: Style.space(16)
        Pressable {
            visible: face.hasLayouts
            enabled: !face.busy
            anchors.verticalCenter: parent.verticalCenter
            width: code.implicitWidth + Style.space(24); height: Style.space(34); radius: Style.buttonRadius
            raised: true; keyboard: true
            accessibleName: Words.tr("Next keyboard layout") + " · " + code.text
            color: Theme.withAlpha(Theme.surface, pressed ? 0.9 : hovered ? 0.75 : Style.lockGlass)
            onClicked: face.switchLayout()
            Label { renderType: face.letters; id: code; anchors.centerIn: parent; text: face.niri ? face.niri.layoutShort(face.niri.layout) : ""; font.pixelSize: Style.micro; font.weight: Font.DemiBold; dim: Style.textDim }
        }
        Reading {
            visible: !!face.poll && face.poll.battery >= 0
            grounded: face.photo
            anchors.verticalCenter: parent.verticalCenter
            Row {
                spacing: Style.space(6)
                Item {
                    width: Style.space(23); height: Style.space(12)
                    anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.fill: parent; anchors.rightMargin: 2; radius: Style.space(3.5); color: "transparent"; border.width: 1; border.color: Theme.tint(Style.textDim) }
                    Rectangle { x: parent.width - 2; y: parent.height / 2 - 2.5; width: 2; height: 5; radius: 1; color: Theme.tint(Style.textDim) }
                    Rectangle {
                        x: 2; y: 2; height: parent.height - 4; radius: 2
                        width: Math.max(1, (parent.width - 6) * Math.min(1, (face.poll?.battery ?? 0) / 100))
                        color: (face.poll?.battery ?? 100) <= 15 && !face.poll?.charging ? Theme.waiting : Theme.tint(0.7)
                    }
                }
                Label { renderType: face.letters; anchors.verticalCenter: parent.verticalCenter; text: Words.percent(face.poll?.battery ?? 0) + (face.poll?.charging ? " · " + Words.tr("charging") : ""); font.pixelSize: Style.caption; dim: face.quiet; elide: Text.ElideNone }
            }
        }
    }
}
