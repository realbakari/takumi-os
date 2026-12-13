// The Core: the only shell object. At rest it is a capsule of status at the bottom centre, or the top centre
// (Style.coreTop: takumi switch capsule). A notice widens it for a moment. Super+Space grows it into the
// Palette, upward from the bottom or downward from the top; its status marks grow it into
// Quick settings, its clock into Today. When the system needs your password it becomes the question
// (Approval.qml), above everything else. One shape, many states.
// The surface is tall enough for the open state, transparent, and masked to the capsule, so clicks
// elsewhere reach the windows below. See docs/shell.md.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland
import "../Look"
import "../Parts"

PanelWindow {
    id: win
    required property var niri
    required property var poll
    required property var core
    required property var approvals
    required property var notices

    required property string output
    readonly property bool approving: approvals.active && core.target() === output
    readonly property bool open: !approving && core.openOn !== "" && core.openOn === output
    // Talking with you (Core/Voice.qml, Sources/Companion.qml): over the capsule and its notices, under the Palette.
    readonly property var companion: core.companion ?? null
    readonly property bool voicing: !approving && !open && !!companion && companion.active && core.target() === output
    readonly property bool noticing: !approving && core.noticeActive && !open && !voicing && core.target() === output
    readonly property string view: open ? core.view : ""
    onApprovingChanged: if (approving) { Qt.callLater(() => approval.focusField()); trace.play(); }
    onViewChanged: if (open || view !== "") trace.play()
    onOpenChanged: if (open) trace.play()
    // Listening, and writing down what it heard: the keyboard is the Core's, so Esc reaches it (and a key let go,
    // when niri hands that over). Super+Esc stays niri's, so Esc puts it away once the key is let go.
    readonly property bool hearingKey: voicing && (companion.hearing || companion.mode === "writing")
    onHearingKeyChanged: if (hearingKey) Qt.callLater(() => voiceView.focusKeys())
    // A theme chosen: the Core's light runs in the new accent as the Sky opens (Sky/SkyCanvas.qml).
    Connections { target: Theme; function onNameChanged() { trace.play(); } }
    // Slide away when the focused column on this output fills the strip (maximized or fullscreen).
    readonly property bool hidden: {
        // Something to say (an urgent message, Takumi's own notice) brings the Core back over a full-screen
        // window for as long as it is said; ordinary app messages wait (Sources/CoreState.qml).
        if (open || approving || noticing || voicing) return false;
        if (Style.coreTucked) return true;   // the whole screen for the windows (takumi window full)
        const w = niri.focusedWindow();
        if (!w) return false;
        const ws = niri.workspaces.find(x => x.id === w.workspace_id);
        if (!ws || ws.output !== output) return false;
        const size = w.layout?.tile_size;
        return !!size && size[0] >= width - Style.niriGap * 2 - 1;
    }

    // Where it rests: every shape grows away from this edge, and the room it keeps for itself is on it, so niri
    // lays the windows out on the other side.
    readonly property bool atTop: Style.coreTop
    anchors { left: true; right: true; top: win.atTop; bottom: !win.atTop }
    implicitHeight: Style.coreSurface + Style.gap * 3
    exclusiveZone: hidden ? 0 : Style.coreHeight + Style.gap
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "takumi-core"
    // The keyboard is the Core's for as long as it is open. niri gives an on-demand layer the keyboard only
    // after a click on it, so handing over to on-demand a moment after opening left the Palette deaf to
    // typing. A click anywhere else closes the Core (Scrim.qml), which gives the keyboard back.
    WlrLayershell.keyboardFocus: approving || open || hearingKey ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // A window's menu (WindowMenu.qml) sits above the capsule and takes clicks while it shows.
    mask: Region { item: capsule; Region { item: windowMenu.visible ? windowMenu : null } }
    // Frosted glass: niri blurs exactly the capsule's shape behind it. Without a GPU nothing is blurred and
    // the body stays nearly opaque (Style.coreFill).
    BackgroundEffect.blurRegion: Style.glow ? glass : null
    Region { id: glass; item: body; radius: body.radius }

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
            AnchorChanges { target: messagesView; anchors.bottom: undefined; anchors.top: messagesView.parent.top }
            AnchorChanges { target: trace; anchors.top: undefined; anchors.bottom: body.bottom }
        }
        anchors.horizontalCenter: parent.horizontalCenter
        // Hidden, it slides past the edge it rests on.
        // Leave the compositor's zoomed strips unobstructed without resizing them.
        readonly property real edgeMargin: win.hidden || (win.niri.overviewOpen && win.resting) ? -(height + Style.gap * 3) : Style.gap
        anchors.bottom: parent.bottom   // at the top: the capsule's state
        anchors.topMargin: edgeMargin
        anchors.bottomMargin: edgeMargin
        Behavior on anchors.topMargin { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
        Behavior on anchors.bottomMargin { NumberAnimation { duration: Style.slide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }

        width: Math.min(win.width - Style.gap * 2,
                        win.approving ? approval.implicitWidth : win.view === "quick" ? quick.implicitWidth
                        : win.view === "spaces" ? mapView.implicitWidth : win.view === "today" ? today.implicitWidth : win.view === "keys" ? keysSheet.implicitWidth
                        : win.view === "sound" ? soundDeck.implicitWidth : win.view === "display" ? displayDeck.implicitWidth
                        : win.view === "network" ? netDeck.implicitWidth : win.view === "cockpit" ? cockpitView.implicitWidth
                        : win.view === "messages" ? messagesView.implicitWidth
                        : win.open ? Style.coreOpenWidth : win.voicing ? voiceView.implicitWidth
                        : win.noticing ? notice.implicitWidth : rest.implicitWidth)
        height: win.approving ? approval.implicitHeight : win.view === "quick" ? quick.implicitHeight
              : win.view === "spaces" ? mapView.implicitHeight : win.view === "today" ? today.implicitHeight : win.view === "keys" ? keysSheet.implicitHeight
              : win.view === "sound" ? soundDeck.implicitHeight : win.view === "display" ? displayDeck.implicitHeight
              : win.view === "network" ? netDeck.implicitHeight : win.view === "cockpit" ? cockpitView.implicitHeight
              : win.view === "messages" ? messagesView.implicitHeight
              : win.open ? pane.wantedHeight : Style.coreHeight
        Behavior on width  { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.spring } }
        Behavior on height { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.spring } }

        // Light: an accent glow around the capsule only while something matters: it asks for your password, says
        // something, hears you, or a command works for you (held still then; the field's sweep or the ring at rest
        // is the one thing that moves). Opening it is your own doing, so the open Core alone does not glow: quiet
        // until it matters. Under it, the shadow that lifts it off the windows, deeper while open.
        // A conversation still working with the Core closed keeps it lit: something is being done for you.
        readonly property bool lit: win.approving || win.noticing || win.voicing || pane.working
        RectangularShadow {
            id: aura
            visible: Style.glow
            anchors.fill: body
            radius: body.radius
            blur: Style.space(56)
            spread: Style.space(1)
            color: Theme.accentTint(Style.auraAlpha)
            opacity: capsule.lit ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: capsule.lit ? Style.enter * 2 : Style.exit } }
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
            radius: win.open || win.approving ? Style.coreOpenRadius : Style.coreRadius
            Behavior on radius { NumberAnimation { duration: Style.morph; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
            color: Theme.withAlpha(Theme.surface, Style.glow ? Style.glassAlpha(win.open || win.approving, Theme.mode === "light")
                                                              : (win.open || win.approving ? Style.coreFillOpen : Style.coreFill))
            clip: true
            Behavior on color { ColorAnimation { duration: Style.retint } }

            // Glass: a sheen that fades down from the top. It keeps the body's corners: clip cuts only to the
            // bounding box, so a square sheen showed its corners above the rounded capsule.
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, Theme.mode === "light" ? 0.62 : 0.17) }
                    GradientStop { position: Math.min(0.4, Style.stepGroup / Math.max(1, body.height)); color: Theme.tint(Style.sheen) }
                    GradientStop { position: Math.min(1, Style.space(120) / Math.max(1, body.height)); color: Theme.tint(0) }
                }
            }
            // The sky's colour, faintly, along the top: the Core belongs to the picture behind it, as an
            // opaque material tinted by the desktop does (Mica:
            // https://learn.microsoft.com/windows/apps/design/style/mica), even where nothing can be blurred.
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.accentTint(Style.skyTint) }
                    GradientStop { position: Math.min(1, Style.space(220) / Math.max(1, body.height)); color: Theme.accentTint(0) }
                }
            }
            // Carry the emblem's colour across the capsule, falling away before the readings.
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Theme.accentTint(win.open || win.approving ? Style.sheen : Style.fillTileOn) }
                    GradientStop { position: 0.62; color: Theme.accentTint(0) }
                }
            }
            Grain { anchors.fill: parent; radius: parent.radius }

            Rest {
                id: rest
                niri: win.niri; poll: win.poll; output: win.output; screenWidth: win.width; core: win.core
                working: pane.workingLine; workingTitle: pane.workingTitle; workingIcon: pane.workingIcon
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: !win.open && !win.noticing && !win.approving && !win.voicing ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: rest.opacity > 0.5 ? 70 : Style.enter } }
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
                Behavior on opacity { NumberAnimation { duration: win.voicing ? Style.enter : Style.exit } }
            }
            Notice {
                id: notice
                core: win.core
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.noticing ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: notice.opacity > 0.5 ? 70 : Style.enter } }
            }
            Approval {
                id: approval
                approvals: win.approvals
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                opacity: win.approving ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: win.approving ? Style.enter : Style.exit } }
            }
            Open {
                id: pane
                niri: win.niri; core: win.core; active: win.open && win.view === ""; output: win.output
                anchors.fill: parent
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: pane.active ? Style.enter : Style.exit } }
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
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: quick.active ? Style.enter : Style.exit } }
            }
            Today {
                id: today
                core: win.core; notices: win.notices
                active: win.view === "today"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: today.active ? Style.enter : Style.exit } }
            }
            KeysSheet {
                id: keysSheet
                core: win.core
                active: win.view === "keys"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: keysSheet.active ? Style.enter : Style.exit } }
            }
            SoundDeck {
                id: soundDeck
                core: win.core; poll: win.poll; niri: win.niri
                active: win.view === "sound"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: soundDeck.active ? Style.enter : Style.exit } }
            }
            DisplayDeck {
                id: displayDeck
                core: win.core
                active: win.view === "display"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: displayDeck.active ? Style.enter : Style.exit } }
            }
            NetDeck {
                id: netDeck
                core: win.core; poll: win.poll
                active: win.view === "network"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: netDeck.active ? Style.enter : Style.exit } }
            }
            Cockpit {
                id: cockpitView
                core: win.core
                active: win.view === "cockpit"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: cockpitView.active ? Style.enter : Style.exit } }
            }
            Messages {
                id: messagesView
                core: win.core; notices: win.notices
                active: win.view === "messages"
                anchors.bottom: parent.bottom   // at the top: the capsule's state
                anchors.horizontalCenter: parent.horizontalCenter
                width: implicitWidth; height: implicitHeight
                opacity: active ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: messagesView.active ? Style.enter : Style.exit } }
            }
        }

        // GPU Scene Graph solar-coupled optical rim: zero CPU Canvas repaints on 120 Hz morphs.
        // Upper specular highlight shifts smoothly along the top edge with the active Sky phase (dawn -> day -> dusk),
        // paired with a faint bottom counter-bounce for machined glass volume.
        Item {
            id: rim
            anchors.fill: body
            readonly property color lightTop: capsule.lit ? Theme.accentTint(Style.rimLit) : Qt.rgba(1, 1, 1, Theme.mode === "light" ? 0.88 : 0.48)
            readonly property color lightMid: capsule.lit ? Theme.accentTint(0.24) : Theme.tint(Style.rimMid)
            readonly property color lightLow: Theme.tint(Style.rimLow)
            readonly property real azimuth: Style.solarAzimuth(Theme.phase)
            Rectangle {
                anchors.fill: parent
                radius: body.radius
                color: "transparent"
                border.width: Style.hairline
                border.color: rim.lightMid
                Behavior on border.color { ColorAnimation { duration: Style.enter } }
            }
            // Upper horizon specular catch positioned by the Sky's solar azimuth (strictly inside straight edge).
            Item {
                readonly property real span: Math.max(0, rim.width - body.radius * 2)
                visible: span > Style.space(8)
                x: body.radius; y: 0; width: span; height: Style.hairline
                clip: true
                Rectangle {
                    width: Math.max(Style.space(96), parent.width * 0.72)
                    height: parent.height
                    x: Math.max(0, Math.min(parent.width - width, parent.width * rim.azimuth - width / 2))
                    Behavior on x { NumberAnimation { duration: Style.duration(Style.retint); easing.type: Easing.InOutSine } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.3; color: rim.lightTop }
                        GradientStop { position: 0.7; color: rim.lightTop }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }
            // Subtle lower optical refraction bounce strictly inside the straight lower edge.
            Rectangle {
                readonly property real span: Math.max(0, rim.width - body.radius * 2)
                visible: span > Style.space(8)
                x: body.radius; y: rim.height - height; width: span; height: Style.hairline
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: "transparent" }
                    GradientStop { position: 0.5; color: rim.lightLow }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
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
        readonly property bool want: rest.peekText !== "" && !win.open && !win.noticing && !win.approving && !win.hidden && !windowMenu.shown
        property bool shown: false
        onWantChanged: if (want) dwell.restart(); else { dwell.stop(); shown = false; }
        Timer { id: dwell; interval: Style.peekDwell; onTriggered: peek.shown = true }
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: peek.shown ? Style.enter : Style.exit } }
        width: peekLabel.implicitWidth + Style.space(22)
        height: Style.peekHeight
        radius: height / 2
        color: Theme.withAlpha(Theme.surface, Style.coreFill)
        border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
        Elevation { anchors.fill: parent; radius: parent.radius; level: 16; z: -1 }
        x: Math.max(Style.gap, Math.min(win.width - width - Style.gap, capsule.x + rest.x + rest.peekX - width / 2))
        y: win.atTop ? capsule.y + capsule.height + Style.space(8) : capsule.y - height - Style.space(8)
        Behavior on x { enabled: peek.shown; NumberAnimation { duration: Style.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
        Label { id: peekLabel; anchors.centerIn: parent; text: rest.peekText; font.pixelSize: Style.caption }
    }

    // The right button on one of the strip's marks: that window's menu, above its mark (below it at the top). Anything else taking
    // the capsule (the Core opening, a notice, a question) puts it away.
    readonly property bool resting: !win.open && !win.noticing && !win.approving && !win.voicing && !win.hidden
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
}
