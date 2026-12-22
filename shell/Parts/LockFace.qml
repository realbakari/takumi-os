// The face the Lock and the login screen share: the emblem, the time, the date, one field, whose computer
// it is. Typing goes straight to the field; Enter or the field's arrow submits; a failure shakes the field and outlines it red;
// Caps Lock says so under it; the eye at the field's right end shows the password typed, and hides it again.
// Given the sky's horizon, the face keeps off the painting's lines: the emblem, time and date in the sky above
// the ridges, whose computer it is and the field on the open ground below the horizon. On the Lock, the bottom of the screen holds media controls, the keyboard
// layout (a press goes to the next, so the password is typed in the right one) and the battery. On the login
// screen, the bottom left holds Restart and Shut down.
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
    property string typed: ""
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
    // Where the sky's horizon falls on this face, and the top of what is painted on it (SkyCanvas.horizonY and
    // ridgeTop); -1 when not known: then everything sits centred as one column.
    property real horizon: -1
    property real ridgeTop: -1

    // It fills the item it is put in. A screen smaller than the face is laid out for (a VM's window before it is
    // made full screen, a small panel) keeps the face whole: laid out at the size it needs and drawn smaller,
    // never one part over another. The horizon and ridge above are given in the screen's own units.
    readonly property real fit: parent ? Math.max(0.2, Math.min(1, parent.width / Style.space(480), parent.height / Style.space(600))) : 1
    x: 0; y: 0
    width: parent ? parent.width / fit : 0
    height: parent ? parent.height / fit : 0
    scale: fit
    transformOrigin: Item.TopLeft
    readonly property real hz: horizon < 0 ? -1 : horizon / fit
    readonly property real rt: ridgeTop < 0 ? -1 : ridgeTop / fit
    // The login screen hides its emblem while the boot splash's tile flies onto it (Parts/Arrival.qml).
    property bool emblemShown: true
    property real reveal: 1
    readonly property alias emblem: mark
    signal submitted(string secret)
    signal keyActivity()
    property bool asleep: false     // the screen is blanked: the key that wakes it only wakes it
    function submit() { if (!busy && typed.length) { const s = typed; typed = ""; shown = false; submitted(s); } }
    // The login screen offers to restart or shut down: nobody is logged in, so nothing is open to lose.
    property bool canStop: false
    signal stopRequested(string how)       // "restart" or "off"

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
    onUserChanged: Qt.callLater(readAvatar)

    // Arriving: the corner marks draw out from each corner (0 to 1), as quickly as anything arrives. A lock happens
    // many times a day, so it never makes you wait for it.
    property real frame: 0
    NumberAnimation on frame { from: 0; to: 1; duration: Style.enter; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter }

    // Over a picture the light goes down as the screen locks: the theme's ground lies over all of it, evenly, as deep as
    // the clock, the date and the name need to read there and no deeper (SkyCanvas.hazeAt). A shade behind the words
    // alone would be a dark patch on somebody's photograph. The painted sky needs none.
    property var sky: null
    readonly property bool photo: !!sky && sky.probed && sky.targetWallpaper !== ""
    readonly property real quiet: photo ? 1 : Style.textDim     // the date and AM or PM: over a picture in full ink
    function needs(x, y, w, h, strength, ratio) { return sky.hazeAt(x * fit, y * fit, w * fit, h * fit, strength, ratio); }
    Rectangle {
        readonly property real clockAt: upper.y + mark.height + Style.space(26)
        readonly property real reach: bigTime.implicitWidth / 2 + (ampm.visible ? ampm.implicitWidth + Style.space(8) : 0)
        width: face.width; height: face.height
        color: Theme.background
        opacity: !face.photo ? 0 : face.reveal * Math.max(
            face.needs(face.width / 2 - reach, clockAt, 2 * reach, bigTime.implicitHeight, 1, 3),
            face.needs(face.width / 2 - dateLabel.implicitWidth / 2, clockAt + bigTime.implicitHeight + Style.space(10), dateLabel.implicitWidth, dateLabel.implicitHeight, face.quiet),
            face.needs(face.width / 2 - whose.width / 2, lower.y + avatarWrap.height + Style.space(12), whose.width, whose.implicitHeight, 0.88))
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Style.retint; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
    }

    // A thin mark at each corner of the screen, like the corners of a viewfinder.
    Repeater {
        model: 4
        Item {
            required property int index
            readonly property bool east: index % 2 === 1
            readonly property bool south: index >= 2
            readonly property real arm: Style.space(34) * face.frame
            x: east ? face.width - Style.space(24) - width : Style.space(24)
            y: south ? face.height - Style.space(24) - height : Style.space(24)
            width: Style.space(34); height: Style.space(34)
            opacity: face.reveal
            Rectangle { x: parent.east ? parent.width - width : 0; y: parent.south ? parent.height - height : 0
                        width: parent.arm; height: Style.hairline * 1.5; color: Theme.tint(Style.lockCorner) }
            Rectangle { x: parent.east ? parent.width - width : 0; y: parent.south ? parent.height - height : 0
                        width: Style.hairline * 1.5; height: parent.arm; color: Theme.tint(Style.lockCorner) }
        }
    }

    // Top left, inside its corner mark: how this computer is connected (the Lock only).
    Row {
        visible: !!face.poll
        opacity: face.reveal * face.frame
        anchors { left: parent.left; top: parent.top; leftMargin: Style.space(40); topMargin: Style.space(36) }
        spacing: Style.space(8)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(6); height: width; radius: width / 2
            // Grey when it is connected (the accent means chosen, not fine), amber when it waits on you.
            color: !face.poll || face.poll.link === "none" ? Theme.tint(0.35) : face.poll.attention ? Theme.waiting : Theme.tint(Style.textDim)
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            micro: true
            text: !face.poll ? "" : face.poll.link === "none" ? Words.tr("Offline")
                : (face.poll.link === "wifi" ? Words.tr("Wi-Fi") : Words.tr("Wired")) + (face.poll.attention ? " · " + Words.tr("no internet") : "")
                  + (face.poll.vpn ? " · " + Words.tr("VPN") : "")
        }
    }

    // Where the two groups go. With the horizon known and room under it for the whole lower group (the finger's
    // mark counted, so the face does not move when the sensor starts listening): the lower group stands
    // just under the horizon, never over it, and the upper group is centred in the sky above the ridges.
    // Without that room, or without a horizon: one column, centred, as it always was.
    readonly property real lowerMost: lower.height - fingerSlot.height + Style.space(48)
    readonly property real bottomKeep: Style.space(78)     // the bottom row: what is playing, the layout, the battery
    readonly property real lowerAt: hz < 0 ? -1
        : Math.max(hz + Style.space(8), Math.min(hz + Style.space(28), height - bottomKeep - lowerMost))
    readonly property bool split: lowerAt >= Math.max(Style.space(48), (skyRoom - upper.height) / 2) + upper.height + Style.space(44)
        && lowerAt + lowerMost <= height - bottomKeep
    readonly property real stackSpace: height - upper.height - Style.space(44) - lowerMost
    readonly property real stackTop: Math.max(Style.space(48), Math.min(stackSpace / 2, stackSpace - bottomKeep))
    readonly property real skyRoom: (rt > 0 ? rt : hz) - Style.space(16)

    Column {
        id: upper
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.split ? Math.max(Style.space(48), (face.skyRoom - height) / 2) : face.stackTop
        // On the Lock and the login screen the emblem is quiet, a glass tile with the glyph in dim ink: the
        // time is the one thing that speaks. The boot splash's tile lands on it and takes these colours.
        Emblem {
            id: mark
            size: Style.emblemLock
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: face.emblemShown ? 1 : 0
            tile: Theme.withAlpha(Theme.surface, Style.lockGlass)
            ink: Theme.tint(Style.textDim)
            rim: Theme.tint(Style.rimTop)
        }
        Item { width: 1; height: Style.space(26) }
        // Everything but the emblem: while the login screen arrives from the boot splash it waits, then
        // comes up with a small rise (reveal 0 to 1).
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            opacity: face.reveal
            transform: Translate { y: (1 - face.reveal) * Style.space(12) }
            Item {
                // Centre the digits themselves on the vertical axis; AM/PM hangs optically to the right.
                anchors.horizontalCenter: parent.horizontalCenter
                width: bigTime.implicitWidth
                height: bigTime.implicitHeight
                Label {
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
                Label {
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
            Label { id: dateLabel; anchors.horizontalCenter: parent.horizontalCenter; text: Words.locale.toString(clock.date, Dates.dayMonth(Words.locale.dateFormat(Locale.LongFormat))); font.pixelSize: Style.title; dim: face.quiet; elide: Text.ElideNone }
        }
    }

    // Whose computer it is and its field: under the upper group with a wider gap, or on the ground under the
    // horizon (above).
    Column {
        id: lower
        anchors.horizontalCenter: parent.horizontalCenter
        y: face.split ? face.lowerAt : face.stackTop + upper.height + Style.space(44)
        opacity: face.reveal
        transform: Translate { y: (1 - face.reveal) * Style.space(12) }
        // Circular profile picture (or sculpted monogram when no photo is set yet).
        Item {
            id: avatarWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: Style.lockAvatar; height: Style.lockAvatar
            // Drawn live only: the shadow kept for computers without 3D is a rounded square (Elevation.qml).
            Elevation { visible: Style.glow; anchors.fill: parent; radius: width / 2; level: 16 }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: Theme.withAlpha(Theme.surface, Style.lockGlass)
                border.width: Style.hairline
                border.color: Theme.tint(Style.rimTop)
                Label {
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
        Label {
            id: whose
            anchors.horizontalCenter: parent.horizontalCenter
            text: face.capsOn ? Words.tr("Caps Lock is on") : face.shownName
            width: Math.min(implicitWidth, face.width - Style.stepRegionWide * 2)
            font.pixelSize: Style.subtitle; font.weight: Font.Medium
            color: face.capsOn ? Theme.waitingText : Theme.withAlpha(Theme.foreground, 0.88)
        }
        Item { width: 1; height: Style.space(16) }
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(face.width - Style.stepRegionWide * 2, Math.max(Style.lockField, Style.space(352)))
            height: Style.space(50)
        // While you type the outline brightens, in ink: the Go button is the one mark in the accent. A wrong try
        // reddens the outline alone: one red.
        Rectangle {
            id: field
            anchors.fill: parent
            radius: height / 2
            color: Theme.withAlpha(Theme.surface, Style.lockGlass)
            // Keep the retry outline at least one physical pixel on a scaled face.
            border.width: Style.hairline / face.fit
            border.pixelAligned: false
            border.color: face.showFailure ? Theme.danger : face.typed.length > 0 ? Theme.tint(Style.rimLit) : Theme.tint(Style.rimTop)
            Behavior on border.color { ColorAnimation { duration: Style.recolor } }
            transform: Translate { id: shakeX }
            Row {
                visible: face.typed.length > 0 && !face.shown
                anchors.verticalCenter: parent.verticalCenter
                x: Style.space(20)
                spacing: Style.space(10)
                Repeater { model: Math.min(face.typed.length, Style.lockDots)
                    delegate: Rectangle {
                        width: Style.space(7); height: width; radius: width / 2; color: Theme.foreground; opacity: 0.9
                        // A key typed many times a minute: the dot simply appears, nothing animates.
                    } }
            }
            // Shown: the letters themselves, the end of a long one kept in view (nothing animates per key).
            Label {
                visible: face.typed.length > 0 && face.shown
                anchors.verticalCenter: parent.verticalCenter
                x: Style.space(20)
                width: eyeButton.x - x - Style.space(8)
                text: visible ? face.typed : ""
                Accessible.ignored: true
                elide: Text.ElideLeft
                font.pixelSize: Style.body
            }
            Label {
                visible: face.typed.length === 0
                anchors.verticalCenter: parent.verticalCenter
                x: Style.space(20)
                width: parent.width - x * 2
                text: face.busy ? Words.tr("Checking…") : face.showFailure ? Words.tr(face.failText || "Try again") : face.hint
                wrapMode: Text.Wrap
                maximumLineCount: 2
                dim: face.showFailure || face.busy ? 1 : Style.textDim
                font.pixelSize: Style.caption
            }
            // Show or hide what is typed. It stays in one place, left of where the arrow comes, so nothing moves
            // as typing starts; a press does not take the keys from the field.
            Item {
                id: eyeButton
                visible: face.typed.length > 0 && !face.busy
                anchors { right: parent.right; rightMargin: Style.space(5) + go.width + Style.space(6); verticalCenter: parent.verticalCenter }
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
                anchors { right: parent.right; rightMargin: Style.space(5); verticalCenter: parent.verticalCenter }
                width: parent.height - Style.space(10); height: width; radius: width / 2
                color: goArea.pressed ? Theme.accentTint(0.9) : Theme.accent
                scale: goArea.pressed ? Style.press : 1
                Accessible.role: Accessible.Button
                Accessible.name: Words.tr("Unlock")
                Accessible.onPressAction: face.submit()
                Icon { anchors.centerIn: parent; name: "chevron"; size: Style.iconSmall; color: Theme.accentInk }
                MouseArea { id: goArea; anchors.fill: parent; anchors.margins: -Style.space(3); cursorShape: Qt.PointingHandCursor; onClicked: face.submit() }
            }
        }
        }
        Item { width: 1; height: Style.space(14) }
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
            Label {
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
    // With reduced motion nothing shakes: the red outline and the words say it.
    onFailedChanged: if (failed && !Style.reduceMotion) shake.restart()
    SequentialAnimation {
        id: fingerShake
        NumberAnimation { target: fingerShakeX; property: "x"; to: -Style.space(6); duration: Style.duration(50) }
        NumberAnimation { target: fingerShakeX; property: "x"; to: Style.space(6); duration: Style.duration(70) }
        NumberAnimation { target: fingerShakeX; property: "x"; to: 0; duration: Style.duration(60) }
    }
    onFingerMissedChanged: if (fingerMissed && !Style.reduceMotion) fingerShake.restart()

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
            // Never leave half of a supplementary Unicode character in the field.
            face.typed = Array.from(face.typed).slice(0, -1).join("");
        } else if (event.text && !/[\u0000-\u001f\u007f-\u009f]/.test(event.text)) {
            const t = event.text;
            if (t.length === 1 && t.toLowerCase() !== t.toUpperCase())
                face.capsOn = (t === t.toUpperCase()) !== ((event.modifiers & Qt.ShiftModifier) !== 0);
            face.typed += t;
        }
    }
    Item {
        anchors.fill: parent
        focus: true
        activeFocusOnTab: true
        Accessible.role: Accessible.EditableText
        Accessible.name: Words.tr("Password")
        Component.onCompleted: forceActiveFocus()
        Keys.onPressed: event => face.handleKey(event)
    }

    // Playback controls without revealing the title, artist or app to a passer-by.
    Pressable {
        visible: face.player !== null && !face.canStop
        opacity: face.reveal
        anchors { left: parent.left; leftMargin: Style.space(40); bottom: parent.bottom; bottomMargin: Style.space(28) }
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
            Label { anchors.verticalCenter: parent.verticalCenter; text: media.parent.accessibleName; font.pixelSize: Style.caption }
        }
    }

    // Bottom left, on the login screen: restart and shut down, said in words.
    Row {
        visible: face.canStop
        opacity: face.reveal * face.frame
        anchors { left: parent.left; bottom: parent.bottom; leftMargin: Style.space(40); bottomMargin: Style.space(30) }
        spacing: Style.space(8)
        Repeater {
            model: [{ how: "restart", icon: "restart", label: Words.tr("Restart") }, { how: "off", icon: "power", label: Words.tr("Shut down") }]
            delegate: Pressable {
                id: stop
                required property var modelData
                width: stopRow.implicitWidth + Style.space(26); height: Style.space(34); radius: Style.buttonRadius
                accessibleName: modelData.label; raised: true; keyboard: true
                color: pressed ? Theme.withAlpha(Theme.surface, 0.9) : Theme.withAlpha(Theme.surface, hovered ? 0.75 : Style.lockGlass)
                onClicked: face.stopRequested(modelData.how)
                Row {
                    id: stopRow
                    anchors.centerIn: parent
                    spacing: Style.space(7)
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: stop.modelData.icon; size: Style.iconSmall; color: Theme.withAlpha(Theme.foreground, 0.85) }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: stop.modelData.label; font.pixelSize: Style.caption; dim: 0.85; elide: Text.ElideNone }
                }
            }
        }
    }

    // The keyboard layout and the battery.
    Row {
        opacity: face.reveal
        anchors { right: parent.right; bottom: parent.bottom; rightMargin: Style.space(40); bottomMargin: Style.space(34) }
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
            Label { id: code; anchors.centerIn: parent; text: face.niri ? face.niri.layoutShort(face.niri.layout) : ""; font.pixelSize: Style.micro; font.weight: Font.DemiBold; dim: Style.textDim }
        }
        Row {
            visible: !!face.poll && face.poll.battery >= 0
            anchors.verticalCenter: parent.verticalCenter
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
            Label { anchors.verticalCenter: parent.verticalCenter; text: Words.percent(face.poll?.battery ?? 0) + (face.poll?.charging ? " · " + Words.tr("charging") : ""); font.pixelSize: Style.caption; dim: Style.textDim; elide: Text.ElideNone }
        }
    }
}
