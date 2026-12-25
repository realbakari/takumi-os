// The Core: the only shell object. At rest it is a capsule of status at the bottom centre, or the top centre
// (Style.coreTop: takumi switch capsule). A notice widens it for a moment. Super+Space grows it into the
// Palette, upward from the bottom or downward from the top; its status marks grow it into
// Quick settings, its clock into Today. When the system needs your password it becomes the question
// (Approval.qml), above everything else. While Hands works, asks or teaches it is Hands' row (HandsFace.qml).
// One shape, many states.
// The surface is tall enough for the open state, transparent, and masked to the capsule, so clicks
// elsewhere reach the windows below. See docs/shell.md.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"
import "../Look/Sky.js" as Sky
import "../Hands"

PanelWindow {
    id: win
    required property var niri
    required property var poll
    required property var core
    required property var approvals
    required property var notices

    required property string output
    readonly property bool approving: approvals.active && approvals.kind !== "hands" && core.target() === output && core.workAsks !== output
    // Hands (docs/hands.md) has the capsule of the screen it works on while it works, asks, teaches, hears you or waits for
    // you, and a while after it is done. What it asks is answered there too, above everything but a password; opened by
    // you, the same row is where you type to it.
    readonly property bool handsHere: HandsState.shown && (Quickshell.screens.some(s => s.name === HandsState.output) ? HandsState.output : core.target()) === output
    readonly property bool asking: approvals.kind === "hands" && handsHere
    readonly property bool handing: !approving && handsFace.wanted && !(open && view !== "hands")
    readonly property bool open: !approving && !(asking && core.view !== "hands") && core.openOn !== "" && core.openOn === output
    // Talking with you (Core/Voice.qml, Sources/Companion.qml): over the capsule and its notices, under the Palette.
    readonly property var companion: core.companion ?? null
    readonly property bool voicing: !approving && !open && !handing && !!companion && companion.active && core.target() === output
    readonly property bool noticing: !approving && core.noticeActive && !open && !voicing && core.target() === output
    readonly property string view: open ? core.view : ""
    property alias owner: rest             // what the shell's other surfaces ask about agents and the names of apps
    onApprovingChanged: if (approving) { Qt.callLater(() => approval.focusField()); trace.play(); }
    onOpenChanged: if (open) trace.play()
    // Listening, and writing down what it heard: the keyboard is the Core's, so Esc reaches it (and a key let go,
    // when delivered). CoreState also handles Escape with the desktop modifier still held.
    readonly property bool hearingKey: (voicing || handsFace.hearing) && (companion.hearing || companion.mode === "writing")
    onHearingKeyChanged: if (hearingKey) Qt.callLater(() => win.handing ? handsFace.take() : voiceView.focusKeys())
    // A question of Hands takes no keys: you may be writing. The key that opens the Core, or a press on it, gives them to it
    // until it is answered; a password is typed into the app that wants it, so for that one they stay where they are.
    readonly property bool askingKey: asking && core.openOn === output && String(HandsState.ask?.kind ?? "") !== "secret"
    onAskingKeyChanged: if (askingKey) handsFace.take()
    onAskingChanged: if (!asking && core.openOn === output && core.view !== "hands") core.close()
    // A theme chosen: the Core's light runs in the new accent as the Sky opens (Sky/SkyCanvas.qml).
    Connections { target: Theme; function onNameChanged() { trace.play(); } }
    // The time of day in the glass: the surface with Style.skyTint of the phase's light, amber at dawn, cold at
    // night, at the surface's own brightness (Look/Sky.js tone()). Taken once per palette applied (Theme.revision:
    // a theme, a phase, a look at either), never per frame. The high-contrast themes and glass off keep the plain
    // surface. The capsule, the mark kept while it is away and the word above it are one material, so all three wear it.
    property color skyTone: Theme.surface
    function takeSkyTone() {
        skyTone = Theme.glassAllowed
            ? Sky.tone(Theme.hex(Theme.surface), Theme.phase, Style.skyTint, Theme.hex(Theme.foreground), Theme.textFaint)
            : Theme.surface;
    }
    Component.onCompleted: takeSkyTone()
    Connections {
        target: Theme
        function onRevisionChanged() { win.takeSkyTone(); }
        function onGlassAllowedChanged() { win.takeSkyTone(); }
    }
    // Slide away when the focused column on this output fills the strip (maximized or fullscreen).
    readonly property bool hidden: {
        // Something to say (an urgent message, Takumi's own notice) brings the Core back over a full-screen
        // window for as long as it is said; ordinary app messages wait (Sources/CoreState.qml).
        if (open || approving || noticing || voicing || asking || handsFace.hearing) return false;
        // Hands is Stop and what it is doing: for as long as it is on, a window that is only as wide as the screen makes
        // room for them. A window over the whole screen keeps it, and the mark at the edge says them (keptMark).
        return handsHere ? whole : filled;
    }
    readonly property var front: {
        const w = niri.focusedWindow(), ws = w ? niri.workspaces.find(x => x.id === w.workspace_id) : null;
        return ws && ws.output === output ? w : null;
    }
    readonly property bool whole: Style.coreTucked || front?.is_fullscreen === true   // coreTucked: the whole screen for the windows (takumi window full)
    readonly property bool filled: whole || (front?.layout?.tile_size?.[0] ?? 0) >= outputWidth - Style.niriGap * 2 - 1
    // Overview also takes the capsule offscreen, but must leave the strip layout intact.
    // Over your work (Core/Work.qml) it stays, whatever window is in front: it says where you are and what the time is.
    readonly property bool overWork: Style.workView && niri.overviewOpen && !Style.coreTucked
    readonly property bool withdrawn: !overWork && (hidden || aside || (niri.overviewOpen && resting))
    // What Hands is about to press, or shows you, may lie under the Core: a floating window, one over the whole screen.
    // The Core steps aside for it, takes no press meanwhile, and comes back (lib/hands/engine.py waits for that).
    readonly property bool aside: handing && !open && !asking && covers(stands)
    readonly property var stands: place(capsule.tall)
    function place(h) {                                 // where it stands on the screen once it has settled, this high
        const s = win.screen, w = capsule.wide;
        return s ? { x: sideInset + (win.width - w) / 2, y: atTop ? Style.gap : s.height - Style.gap - h, w: w, h: h } : null;
    }
    function covers(c) {
        return !!c && HandsState.items.some(i => (i.kind === "teach" || i.kind === "next" && ["reach", "act", "hold"].includes(String(i.now))) && (!i.output || i.output === output)
            && [i.hold, i.hold2, i.tail, i.pen].some(b => b && b.x < c.x + c.w && b.x + b.w > c.x && b.y < c.y + c.h && b.y + b.h > c.y));
    }
    // Where your words under way stand on this screen once the Core has settled: the line on the screen begins there
    // (Hands/Overlay.qml), or at the words of the mark that is kept while the Core is away.
    readonly property var wordsAt: {
        const s = win.screen, u = handing ? handsFace.under : null;
        if (!s || !handsHere) return null;
        if (keptMark.visible) {
            const y = atTop ? keptMark.y : s.height - win.height + keptMark.y, x = sideInset + keptMark.x;
            return { x0: x + Style.space(14), x1: x + keptMark.width - Style.space(14), y: y + keptMark.height / 2, edge: atTop ? y + keptMark.height : y };
        }
        if (!u || withdrawn) return null;
        const c = stands, row = atTop ? c.y + Style.coreHeight / 2 : c.y + c.h - Style.coreHeight / 2;
        return { x0: c.x + u.x0, x1: c.x + u.x1, y: row + u.y, edge: atTop ? c.y + c.h : c.y, card: c.h > Style.coreHeight ? c : null };
    }
    onWordsAtChanged: HandsState.placed(output, wordsAt)
    Component.onDestruction: HandsState.placed(output, null)
    // The Palette started something the Core at rest shows itself (Open.qml, "began"): it closes onto that. False when
    // it could not be seen there (the Core would slide away, a message waits, a sooner timer has the place), and a
    // notice says it instead.
    function showBegun(kind, at, said) {
        if (kind !== "timer" || filled || niri.overviewOpen || core.noticeActive || !rest.canShowTimer(at)) return false;
        rest.showTimer(at, said);
        return true;
    }
    // Files held over the capsule (the DropArea on it).
    property bool catching: false
    // An app is capturing the microphone, the camera or the screen (the same reading as Rest's privacy mark).
    // While the Core is away its mark stays: a small pill at the same edge (keptMark, below).
    readonly property bool capturing: (poll.micInUse && !poll.dictating) || poll.cameraInUse || poll.videoUnclassified
                                      || (poll.screenInUse && !niri.sharing && poll.remote === 0)

    // Where it rests: every shape grows away from this edge, and the room it keeps for itself is on it, so niri
    // lays the windows out on the other side.
    readonly property bool atTop: Style.coreTop
    anchors { left: true; right: true; top: win.atTop; bottom: !win.atTop }
    // Avoid redrawing a screen-wide transparent buffer on software displays.
    // Keep one size across panels and leave room for a wider status row and
    // its shadow. Measure the row against the output, never its own margins.
    readonly property int outputWidth: win.screen?.width ?? 0
    readonly property int sideInset: {
        if (!Style.softwareDrawing) return 0;
        const span = Math.max(Style.space(1040), rest.implicitWidth + Style.space(128));
        return Math.max(0, Math.floor((outputWidth - span) / 2));
    }
    margins.left: sideInset
    margins.right: sideInset
    // The room an open panel has on this screen: Style.coreSurface, and never past the gap at the screen's other edge (a
    // small or closely scaled screen, larger text).
    readonly property int surface: Math.min(Style.coreSurface, (win.screen?.height ?? Style.coreSurface + Style.gap * 2) - Style.gap * 2)
    implicitHeight: surface + Style.gap * 3
    exclusiveZone: hidden ? 0 : Style.coreHeight + Style.gap
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-core"
    // The keyboard is the Core's for as long as it is open. niri gives an on-demand layer the keyboard only
    // after a click on it, so handing over to on-demand a moment after opening left the Palette deaf to
    // typing. A click anywhere else closes the Core (Scrim.qml), which gives the keyboard back.
    WlrLayershell.keyboardFocus: approving || open || hearingKey || askingKey ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // A window's menu (WindowMenu.qml) sits above the capsule and takes clicks while it shows.
    mask: Region {
        item: win.withdrawn ? null : capsule
        Region { item: !win.withdrawn && windowMenu.visible ? windowMenu : null }
        Region { item: !win.withdrawn && carryMenu.visible ? carryMenu : null }
        Region { item: keptMark.visible ? keptMark : null }
    }
    // The privacy mark while the Core is away (a full-screen window, takumi window full): still, in ink, at the
    // edge the Core rests on. A press brings nothing up; the Core itself says more when it returns. Hands, while it
    // is on, is kept the same way: what it is doing, which a press opens, and its stop mark. It keeps off what Hands is
    // about to press, at the side with more room (docs/hands.md).
    Rectangle {
        id: keptMark
        visible: win.withdrawn && (win.capturing || HandsState.shown) && !niri.overviewOpen
        readonly property var clear: {                 // what it must not lie on, in the window's own pixels
            const s = win.screen, top = s ? s.height - win.height : 0;
            const all = HandsState.items.filter(i => (!i.output || i.output === win.output) && (i.kind === "next" || i.kind === "teach")).map(i => i.hold).filter(Boolean);
            return all.find(b => b.y + b.h > (win.atTop ? y : top + y) && b.y < (win.atTop ? y : top + y) + height
                                 && b.x + b.w > win.sideInset + (win.width - width) / 2 && b.x < win.sideInset + (win.width + width) / 2) ?? null;
        }
        x: !clear ? Math.round((win.width - width) / 2) : clear.x + clear.w / 2 > win.sideInset + win.width / 2 ? Style.gap : win.width - width - Style.gap
        y: win.atTop ? Style.gap : parent.height - height - Style.gap
        width: keptRow.implicitWidth + Style.space(20)
        height: Style.space(26)
        radius: height / 2
        color: win.skyTone
        border.width: Style.hairline
        border.color: Theme.tint(Style.rimMid)
        // The Core's own contour, so the pill keeps its edge on a white window or a black one.
        Rectangle {
            anchors.fill: parent; anchors.margins: -Style.hairline
            radius: parent.radius + Style.hairline
            color: "transparent"
            border.width: Style.hairline; border.color: Qt.rgba(0, 0, 0, Theme.mode === "light" ? 0.11 : 0.42)
        }
        Row {
            id: keptRow
            anchors.centerIn: parent
            spacing: Style.space(6)
            // Hands first, then the privacy mark, last, as at rest.
            Pressable {
                visible: HandsState.shown
                anchors.verticalCenter: parent.verticalCenter
                width: Style.iconSmall + Style.space(6) + keptHands.width; height: Style.space(24)
                accessibleName: HandsState.brief
                onClicked: win.core.open_("hands")
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "pointer"; size: Style.iconSmall; color: Theme.foreground }
                Label {
                    id: keptHands
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Style.space(280), win.width * 0.35)
                    text: HandsState.brief
                    font.pixelSize: Style.restSmall; font.weight: Font.Medium
                }
            }
            Pressable {
                visible: HandsState.shown
                anchors.verticalCenter: parent.verticalCenter
                width: Style.space(22); height: width; radius: width / 2
                keyboard: true
                accessibleName: Words.tr("Stop Hands")
                onClicked: HandsState.stop()
                Icon { anchors.centerIn: parent; name: "stop"; size: Style.iconSmall; color: Theme.foreground }
            }
            Icon { visible: win.poll.screenInUse && !win.poll.cameraInUse; anchors.verticalCenter: parent.verticalCenter; name: "display"; size: Style.iconSmall; color: Theme.foreground }
            Icon { visible: win.poll.cameraInUse || win.poll.videoUnclassified; anchors.verticalCenter: parent.verticalCenter; name: "video"; size: Style.iconSmall; color: Theme.foreground }
            Icon { visible: win.poll.micInUse && !win.poll.dictating; anchors.verticalCenter: parent.verticalCenter; name: "mic"; size: Style.iconSmall; color: Theme.foreground }
            // The same words as the mark at rest: who, what, for how long ("Studio · microphone · 4:12").
            Label {
                visible: win.capturing
                anchors.verticalCenter: parent.verticalCenter
                text: [win.poll.captureApp, keptMark.what, keptMark.ran].filter(w => w !== "").join(" · ")
                font.pixelSize: Style.restSmall; font.weight: Font.Medium
            }
        }
        readonly property bool mic: win.poll.micInUse && !win.poll.dictating
        readonly property bool video: win.poll.cameraInUse || win.poll.videoUnclassified
        readonly property string what: video && mic ? Words.tr("camera and microphone")
            : video ? Words.tr("camera") : mic ? Words.tr("microphone") : Words.tr("screen")
        // Since the capture began, not since the Core went away: the count matches the mark at rest.
        property real since: 0
        property real now: 0
        Connections { target: win; function onCapturingChanged() { keptMark.since = win.capturing ? Date.now() : 0; } }
        Component.onCompleted: if (win.capturing) since = Date.now()
        Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: keptMark.visible; onTriggered: keptMark.now = Date.now() }
        readonly property string ran: {
            const s = since > 0 ? Math.max(0, Math.floor((now - since) / 1000)) : 0;
            return s >= 3600 ? Math.floor(s / 3600) + ":" + String(Math.floor(s % 3600 / 60)).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0")
                             : Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
        }
    }
    // Track the moving item directly. Its child body stays at (0, 0) during an
    // edge slide, which can leave the compositor blurring the last resting spot.
    BackgroundEffect.blurRegion: !win.withdrawn && Style.glow && Theme.glassAllowed ? glass : null
    Region { id: glass; item: capsule; radius: body.radius }

    Item {
        id: capsule
        // The capsule at the top. Anchors bound to undefined by a condition are never let go when the
        // condition changes after start, so the move is one state (Qt's AnchorChanges).
        states: State {
            when: win.atTop
            AnchorChanges { target: capsule; anchors.bottom: undefined; anchors.top: capsule.parent.top }
            AnchorChanges { target: rest; anchors.bottom: undefined; anchors.top: rest.parent.top }
            AnchorChanges { target: voiceView; anchors.bottom: undefined; anchors.top: voiceView.parent.top }
            AnchorChanges { target: notice; anchors.bottom: undefined; anchors.top: notice.parent.top }
            AnchorChanges { target: approval; anchors.bottom: undefined; anchors.top: approval.parent.top }
            AnchorChanges { target: quick; anchors.bottom: undefined; anchors.top: quick.parent.top }
            AnchorChanges { target: today; anchors.bottom: undefined; anchors.top: today.parent.top }
            AnchorChanges { target: keysSheet; anchors.bottom: undefined; anchors.top: keysSheet.parent.top }
            AnchorChanges { target: soundDeck; anchors.bottom: undefined; anchors.top: soundDeck.parent.top }
            AnchorChanges { target: displayDeck; anchors.bottom: undefined; anchors.top: displayDeck.parent.top }
            AnchorChanges { target: netDeck; anchors.bottom: undefined; anchors.top: netDeck.parent.top }
            AnchorChanges { target: cockpitView; anchors.bottom: undefined; anchors.top: cockpitView.parent.top }
            AnchorChanges { target: handsFace; anchors.bottom: undefined; anchors.top: handsFace.parent.top }
            AnchorChanges { target: messagesView; anchors.bottom: undefined; anchors.top: messagesView.parent.top }
            AnchorChanges { target: trace; anchors.top: undefined; anchors.bottom: body.bottom }
        }
        anchors.horizontalCenter: parent.horizontalCenter
        // Hidden, it slides past the edge it rests on.
        readonly property real edgeMargin: win.withdrawn ? -(height + Style.gap * 3) : Style.gap
        anchors.bottom: parent.bottom   // at the top: the capsule's state
        anchors.topMargin: edgeMargin
        anchors.bottomMargin: edgeMargin
        Behavior on anchors.topMargin { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

        // What it is going to: `width` and `height` travel there.
        readonly property real wide: Math.min(win.width - Style.gap * 2,
                        win.catching ? into.held : win.approving ? approval.implicitWidth
                        : win.handing ? Math.max(handsFace.implicitWidth, win.noticing ? notice.implicitWidth : 0) : win.view === "quick" ? quick.implicitWidth
                        : win.view === "spaces" ? mapView.implicitWidth : win.view === "today" ? today.implicitWidth : win.view === "keys" ? keysSheet.implicitWidth
                        : win.view === "sound" ? soundDeck.implicitWidth : win.view === "display" ? displayDeck.implicitWidth
                        : win.view === "network" ? netDeck.implicitWidth : win.view === "cockpit" ? cockpitView.implicitWidth
                        : win.view === "messages" ? messagesView.implicitWidth
                        : win.open ? Style.coreOpenWidth : win.voicing ? voiceView.implicitWidth
                        : win.noticing ? notice.implicitWidth : rest.implicitWidth)
        readonly property real tall: win.catching ? Style.coreHeight : win.approving ? approval.implicitHeight
              : win.handing ? handsFace.implicitHeight + (win.noticing ? notice.implicitHeight : 0) : win.view === "quick" ? quick.implicitHeight
              : win.view === "spaces" ? mapView.implicitHeight : win.view === "today" ? today.implicitHeight : win.view === "keys" ? keysSheet.implicitHeight
              : win.view === "sound" ? soundDeck.implicitHeight : win.view === "display" ? displayDeck.implicitHeight
              : win.view === "network" ? netDeck.implicitHeight : win.view === "cockpit" ? cockpitView.implicitHeight
              : win.view === "messages" ? messagesView.implicitHeight
              : win.open ? pane.wantedHeight : win.voicing ? voiceView.implicitHeight : win.noticing ? notice.implicitHeight : Style.coreHeight
        width: wide; height: tall
        // Lay out an open panel at its final size on the first frame. Retargeting
        // a spring on every switch clips buttons and makes a stationary pointer
        // cross several rows. Only the return to the capsule needs to travel.
        Behavior on width  { enabled: !win.open; NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }
        Behavior on height { enabled: !win.open; NumberAnimation { duration: Style.quick; easing.type: Easing.OutCubic } }

        // Light: an accent glow around the capsule only while something matters: it asks for your password, says
        // something, hears you, or a command works for you (held still then; the field's sweep or the ring at rest
        // is the one thing that moves). Opening it is your own doing, so the open Core alone does not glow: quiet
        // until it matters. Under it, the shadow that lifts it off the windows, deeper while open.
        // A conversation still working with the Core closed keeps it lit: something is being done for you.
        readonly property bool lit: win.catching || win.approving || win.noticing || win.voicing || pane.working || (win.handing && HandsState.busy)
        RectangularShadow {
            id: aura
            visible: Style.glow
            anchors.fill: body
            radius: body.radius
            blur: Style.space(56)
            spread: Style.space(1)
            color: Theme.accentTint(Style.auraAlpha)
            opacity: capsule.lit ? 1 : 0
            Behavior on opacity { id: capsuleFade; NumberAnimation { duration: capsuleFade.targetValue > 0 ? Style.enter * 2 : Style.exit } }
        }
        // Lifted off the windows: a card's elevation at rest, a flyout's while open or asking.
        Elevation {
            anchors.fill: body
            radius: body.radius
            level: capsule.lit || win.open ? 32 : 8
        }
        // The contour: a dark ambient-occlusion hairline just outside the body (dual-stroke optical glass),
        // so the Core holds a crisp cut edge over a pale sky or a white window.
        Rectangle {
            anchors.fill: body; anchors.margins: -Style.hairline
            radius: body.radius + Style.hairline
            color: "transparent"
            border.width: Style.hairline; border.color: Qt.rgba(0, 0, 0, Theme.mode === "light" ? 0.11 : 0.42)
        }

        Rectangle {
            id: body
            anchors.fill: parent
            radius: expanded ? Style.coreOpenRadius : Style.coreRadius
            Behavior on radius { enabled: !win.open; NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
            // Change ink and its backing together, even when switching between light and dark.
            readonly property bool expanded: win.handing ? capsule.tall > Style.coreHeight : win.open || win.approving
            readonly property real fillAlpha: !Theme.glassAllowed ? 1
                : Style.glow ? Style.glassAlpha(expanded, Theme.mode === "light")
                : expanded ? Style.coreFillOpen : Style.coreFill
            color: Theme.withAlpha(win.skyTone, fillAlpha)
            clip: true

            // No sheen, emblem wash or grain: the Core is its fill (the surface in the phase's light, skyTone), its
            // contour and what it says. The Sky shows through it where glass is on; the accent is kept for what is
            // selected or to be done, so the tint is the phase's light and never the accent.

            Rest {
                id: rest
                niri: win.niri; poll: win.poll; output: win.output; screenWidth: win.outputWidth; core: win.core
                working: pane.workingLine; workingTitle: pane.workingTitle; workingIcon: pane.workingIcon
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: !win.open && !win.noticing && !win.approving && !win.voicing && !win.catching && !win.handing ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { enabled: !win.open; NumberAnimation { duration: Style.quick } }
                onMapRequested: id => {
                    win.core.view = "spaces";
                    win.core.openOn = win.output;
                    if (id >= 0) Qt.callLater(() => { if (mapView.active) mapView.beginMove(id); });
                }
                onOpenRequested: win.core.show()
                onSearchRequested: text => win.core.search(text)
                onQuickRequested: win.core.quick()
                onTodayRequested: win.core.today()
            }
            Voice {
                id: voiceView
                companion: win.companion
                screenWidth: win.width
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.voicing ? 1 : 0
                visible: opacity > 0 && !!win.companion
                Behavior on opacity { id: voiceFade; NumberAnimation { duration: voiceFade.targetValue > 0 ? Style.enter : Style.exit } }
            }
            Notice {
                id: notice
                core: win.core
                owner: rest
                onTodayRequested: win.core.today()
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                // Over Hands' row, which stays where it is: its words and Stop are never covered by the news.
                anchors.bottomMargin: win.handing ? handsFace.implicitHeight : 0
                anchors.topMargin: anchors.bottomMargin
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.noticing && !win.catching ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: notice.opacity > 0.5 ? 70 : Style.enter } }
            }
            // Files over the capsule: what letting go does, said before you do.
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                height: Style.coreHeight
                spacing: Style.space(8)
                opacity: win.catching ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Style.quick } }
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "down"; size: Style.restIcon; color: Theme.accentText }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: into.count > 1 ? Words.n(into.count, "Let go to carry {n} file", "Let go to carry {n} files") : Words.tr("Let go to carry it")
                    font.pixelSize: Style.restText; font.weight: Font.DemiBold
                }
            }
            Approval {
                id: approval
                approvals: win.approvals
                niri: win.niri
                screenName: win.output
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.approving ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { id: approvalFade; NumberAnimation { duration: approvalFade.targetValue > 0 ? Style.enter : Style.exit } }
            }
            HandsFace {
                id: handsFace
                core: win.core
                output: win.output
                mine: win.handsHere
                opened: win.open && win.core.view === "hands"
                keyed: win.askingKey
                most: Math.min(Style.space(720), win.width - 2 * Style.gap)
                ground: win.skyTone
                atTop: win.atTop
                hides: win.asking && win.covers(win.place(Style.coreHeight))
                crowds: win.asking && win.covers(win.place(Style.coreHeight + Style.space(110)))    // about what a question adds
                talks: win.core.target() === win.output
                watched: win.capturing ? [win.poll.screenInUse ? "display" : "", keptMark.video ? "video" : "", keptMark.mic ? "mic" : ""].filter(m => m !== "") : []
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: win.handing ? 1 : 0
                visible: opacity > 0
                enabled: win.handing
                Behavior on opacity { id: handsFade; NumberAnimation { duration: handsFade.targetValue > 0 ? Style.enter : Style.exit } }
            }
            // Only the current panel can paint, take focus or receive a click.
            // Cross-fading independent text layers left both controls live.
            Open {
                id: pane
                begun: win.showBegun
                niri: win.niri; core: win.core; active: win.open && win.view === ""; output: win.output; most: Math.min(Style.coreOpenMax, win.surface)
                // Keep the hidden grids at their own width while smaller panels
                // are open, so preview textures stay at the same resolution.
                width: Math.min(win.width - Style.gap * 2, Style.coreOpenWidth)
                height: wantedHeight
                visible: active
                enabled: active
            }
            WorkspaceMap {
                id: mapView
                owner: rest
                active: win.view === "spaces"
                anchors.fill: parent
                visible: active
            }
            Quick {
                id: quick
                core: win.core; poll: win.poll; niri: win.niri
                active: win.view === "quick"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            Today {
                id: today
                core: win.core; notices: win.notices
                active: win.view === "today"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            KeysSheet {
                id: keysSheet
                core: win.core
                active: win.view === "keys"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            SoundDeck {
                id: soundDeck
                core: win.core; poll: win.poll; niri: win.niri
                active: win.view === "sound"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            DisplayDeck {
                id: displayDeck
                core: win.core
                active: win.view === "display"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            NetDeck {
                id: netDeck
                core: win.core; poll: win.poll
                active: win.view === "network"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            Cockpit {
                id: cockpitView
                core: win.core
                active: win.view === "cockpit"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
            Messages {
                id: messagesView
                core: win.core; notices: win.notices
                active: win.view === "messages"; most: win.surface
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                visible: active
                enabled: active
            }
        }

        // Files dropped on the Core at rest are carried (Sources/Carried.qml), to drag off again somewhere else. The
        // capsule keeps the width it had, so it does not slip from under the pointer.
        DropArea {
            id: into
            property real held: 0
            property int count: 0
            anchors.fill: parent
            keys: ["text/uri-list"]
            enabled: !win.open && !win.approving && !win.voicing && !win.handing && !win.withdrawn
            onEntered: drag => {
                if (rest.carryingOut) return;   // its own on the way out: let go here, they stay
                const files = win.core.carried.paths(drag.urls);
                // Some apps say what they bring only once it is let go: nothing known yet is still welcome.
                if (drag.urls.length && !files.length) { drag.accepted = false; return; }
                count = files.length;
                held = capsule.width;
                rest.closeMenu();
                win.catching = true;
            }
            onExited: win.catching = false
            onEnabledChanged: if (!enabled) win.catching = false
            onDropped: drop => {
                if (rest.carryingOut) { rest.carryBack = true; return; }
                win.catching = false;
                const files = win.core.carried.paths(drop.urls);
                if (!files.length) { drop.accepted = false; return; }
                drop.accept(Qt.CopyAction);   // a copy: the app it came from keeps its file
                win.core.carried.take(files);
            }
        }

        // The Core's contour: one hairline, the accent's only while it is lit (an approval, a recording).
        Rectangle {
            anchors.fill: body
            radius: body.radius
            color: "transparent"
            border.width: Style.hairline
            border.color: capsule.lit ? Theme.accentTint(0.24) : Theme.tint(Style.rimMid)
            Behavior on border.color { ColorAnimation { duration: Style.enter } }
        }
        // Intent thinking: a light runs along the capsule's edge, over the top and back under the bottom.
        Shimmer {
            anchors.fill: body
            radius: body.radius
            running: pane.thinking || (win.voicing && win.companion.mode === "asking")
        }
        // Opening: the horizon's light runs out along the edge that faces the screen (Parts/Trace.qml): the top
        // edge at the bottom, the bottom edge at the top.
        Trace {
            id: trace
            anchors.left: body.left
            anchors.right: body.right
            anchors.top: body.top   // at the top: the capsule's state
            radius: body.radius
            below: win.atTop
        }
    }

    // A word for what is under the pointer, after a short rest on it: the Core at rest says in a line what
    // a mark means. It sits above the capsule (below it at the top), outside its input mask, so it never takes a click.
    Rectangle {
        id: peek
        readonly property bool want: rest.peekText !== "" && (shown || !rest.peekLeaving) && win.resting && !win.withdrawn && !win.catching && !windowMenu.shown && !carryMenu.shown
        property bool shown: false
        // Keep the last label and position during the exit. Clearing the
        // binding immediately flashed an empty pill at the left of the Dock.
        property string label: ""
        property real centerX: 0
        Binding on label {
            when: peek.want
            value: rest.peekText
            restoreMode: Binding.RestoreNone
        }
        Binding on centerX {
            when: peek.want
            value: capsule.x + rest.x + rest.peekX
            restoreMode: Binding.RestoreNone
        }
        onWantChanged: if (want) dwell.restart(); else { dwell.stop(); Qt.callLater(rested); }
        function rested() { if (!want) shown = false; }     // after "want" has settled: it reads shown itself
        Timer { id: dwell; interval: Style.peekDwell; onTriggered: peek.shown = true }
        opacity: shown ? 1 : 0
        visible: opacity > 0 && win.resting && !win.withdrawn
        Behavior on opacity { id: peekFade; NumberAnimation { duration: peekFade.targetValue > 0 ? Style.quick : Style.exit } }
        width: Math.min(peekLabel.implicitWidth, Style.peekWidth, win.width - Style.gap * 2 - Style.space(22)) + Style.space(22)   // a page's whole title can be a paragraph
        height: Style.peekHeight
        radius: height / 2
        color: Theme.withAlpha(win.skyTone, Style.coreFill)
        border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
        Elevation { anchors.fill: parent; radius: parent.radius; level: 16; z: -1 }
        x: Math.max(Style.gap, Math.min(win.width - width - Style.gap, centerX - width / 2))
        y: win.atTop ? capsule.y + capsule.height + Style.space(8) : capsule.y - height - Style.space(8)
        Label { id: peekLabel; anchors.centerIn: parent; width: parent.width - Style.space(22); text: peek.label; font.pixelSize: Style.caption }
    }

    // The right button on one of the strip's marks: that window's menu, above its mark (below it at the top). Anything else taking
    // the capsule (the Core opening, a notice, a question) puts it away.
    readonly property bool resting: !win.open && !win.noticing && !win.approving && !win.voicing && !win.handing && (!win.hidden || win.overWork)
    onRestingChanged: if (!resting) rest.closeMenu()
    Connections { target: win.niri; function onOverviewOpenChanged() { if (win.niri.overviewOpen) rest.closeMenu(); } }
    WindowMenu {
        id: windowMenu
        owner: rest
        allowed: win.resting
        readonly property real markX: capsule.x + rest.x + rest.menuX
        x: Math.max(Style.gap, Math.min(win.width - width - Style.gap, markX - width / 2))
        y: win.atTop ? capsule.y + capsule.height + Style.space(8) : capsule.y - height - Style.space(8)
        originX: markX - x
        below: win.atTop
    }
    CarryMenu {
        id: carryMenu
        owner: rest
        allowed: win.resting
        readonly property real markX: capsule.x + rest.x + rest.menuX
        x: Math.max(Style.gap, Math.min(win.width - width - Style.gap, markX - width / 2))
        y: win.atTop ? capsule.y + capsule.height + Style.space(8) : capsule.y - height - Style.space(8)
        originX: markX - x
        below: win.atTop
    }
}
