//@ pragma UseQApplication
//@ pragma NativeTextRendering
// Takumi shell: the Sky (background), the Core (status, notices, the Palette) and the Lock, in one
// Quickshell instance. Services are created once here and handed to every screen.
import QtQuick
import Quickshell
import Quickshell.Io
import "Look"
import "Sources"
import "Sky"
import "Core"
import "Lock"
import "Hands"

ShellRoot {
    id: root

    // Ids differ from the property names they feed: `niri: niri` would bind a property to itself.
    Niri { id: niriService; recorderPid: pollService.recorderPid }
    Poll { id: pollService }
    CoreState { id: coreState; niri: niriService; companion: companionService }
    Companion { id: companionService; core: coreState }
    Notices { id: noticesService; core: coreState }
    Devices { core: coreState }
    Approvals { id: approvalsService }
    Switching { id: switchingService; niri: niriService; core: coreState; approvals: approvalsService }

    Variants {
        model: Quickshell.screens
        delegate: Scope {
            id: perScreen
            required property var modelData
            Sky   { core: coreState; screen: perScreen.modelData; niri: niriService; poll: pollService; output: perScreen.modelData.name }
            // The output name comes from the screen list, not the window: a window's screen can be unset
            // while it is unmapped, which would feed back into whether it is mapped.
            // The handle over the floating window you are in (Core/Handle.qml, docs/the-strip.md).
            Handle { screen: perScreen.modelData; output: perScreen.modelData.name; niri: niriService; core: coreState }
            Scrim { screen: perScreen.modelData; output: perScreen.modelData.name; core: coreState; asked: approvalsService.kind === "hands" }
            // Your work, over niri's overview (Core/Work.qml, docs/the-strip.md).
            Work { screen: perScreen.modelData; output: perScreen.modelData.name; niri: niriService; core: coreState; approvals: approvalsService; owner: theCore.owner }
            Core  { id: theCore; screen: perScreen.modelData; output: perScreen.modelData.name; niri: niriService; poll: pollService; core: coreState; approvals: approvalsService; notices: noticesService }
            // The windows Super+Tab goes through (Core/Switcher.qml, docs/the-strip.md).
            Switcher { screen: perScreen.modelData; output: perScreen.modelData.name; sw: switchingService; owner: theCore.owner }
            Farewell { screen: perScreen.modelData; going: root.leaving; how: root.leavingHow }
            Screensaver { screen: perScreen.modelData; poll: pollService; shown: root.resting; onDismissed: root.resting = false }
            // What Hands draws, above every window, never taking a press (Hands/Overlay.qml, docs/hands.md).
            Overlay {
                screen: perScreen.modelData; output: perScreen.modelData.name
                covered: coreState.openOn === output && coreState.view !== "hands" && approvalsService.kind !== "hands"
                         || approvalsService.active && approvalsService.kind !== "hands" && coreState.target() === output
            }
        }
    }

    // A small or a wide screen, once it is plugged in or at the first start, gets the window widths that suit it, kept
    // for next time (takumi display fit, docs/display.md "Small and wide screens"). Once per change of the screens,
    // after they settle.
    Timer { id: fitSoon; interval: 1500; onTriggered: fitter.running = true }
    Process { id: fitter; command: ["takumi", "display", "fit"] }
    Connections { target: Quickshell; function onScreensChanged() { fitSoon.restart(); } }

    // Restart, Shut down and Log out say goodbye before logind acts (Core/Farewell.qml, docs/boot.md). A command
    // that never comes back (it was stopped) does not leave the picture up: it lifts by itself after a while.
    property bool leaving: false
    property string leavingHow: ""      // takumi power restart, off or logout: what the goodbye says
    Timer { id: farewellGuard; interval: 30000; onTriggered: root.leaving = false }

    Lock { id: lockScreen; poll: pollService; niri: niriService }

    // Hands (Hands/HandsState.qml): input to the Core (the Palette, a question, talking) is you talking to Hands,
    // not taking the computer back, so it does not pause it.
    Binding { target: HandsState; property: "coreBusy"; value: coreState.openOn !== "" || companionService.active || approvalsService.active }

    // niri saved a screenshot: the Core shows it (Sources/CoreState.qml shot).
    Connections { target: niriService; function onScreenshot(path) { coreState.shot(path); } }
    // niri could not read its settings (a mistake in a file of yours, overrides.kdl most likely) and kept the
    // ones before: said once, so a change that seems to do nothing has a reason. niri's own banner for it is off
    // (config-notification in defaults.kdl).
    Connections {
        target: niriService
        function onConfigFailedChanged() {
            if (niriService.configFailed)
                coreState.announce("warn", Words.tr("Window settings not read"), Words.tr("Takumi kept your previous settings. Check your window preferences."), 10);
        }
    }

    // You reached your desktop. A room on its first start is judged by this (see commands/room/health).
    Component.onCompleted: { Quickshell.execDetached(["sh", "-c", ": > /run/takumi/desktop-ready 2>/dev/null || true"]); fitSoon.restart(); }

    // The first login opens the Core on its own, once, with the start rows (takumi palette index start).
    Process {
        running: true
        command: ["sh", "-c", 'f="$HOME/.local/state/takumi/firstlight"; [ -e "$f" ] && exit 1; mkdir -p "${f%/*}"; : > "$f"']
        onExited: code => { if (code === 0) firstLight.start(); }
    }
    // A shortcut during startup already brought the person to the Core.
    // Leave their panel, draft or deliberate dismissal alone.
    Connections {
        target: coreState
        function onOpenOnChanged() { if (coreState.openOn) firstLight.visited = true; }
    }
    Timer {
        id: firstLight
        property bool visited: false
        interval: 2500
        onTriggered: if (!visited && !coreState.openOn && !lockScreen.shown) coreState.show()
    }

    // qs -c takumi ipc call core toggle | open | close | quick | today | search <text> | notice <icon> <title> <detail> <value>
    // | farewell | stay <words> <detail>
    // (open, not "show": qs ipc reads that word as its own and never passes it on)
    IpcHandler {
        target: "core"
        // Captured by the launcher, so an in-place install cannot change the answer.
        function desktopRevision(): string { return Quickshell.env("TAKUMI_DESKTOP_COMMIT") || ""; }
        function toggle(): void { coreState.toggle(); }
        function open(): void { coreState.show(); }
        function close(): void { coreState.close(); }
        function search(text: string): void { coreState.search(text); }
        function spaces(): void { coreState.open_("spaces"); }
        function quick(): void { coreState.quick(); }
        // An app launch is idempotent. Only the keyboard shortcut toggles.
        function settings(): void { coreState.view = "quick"; coreState.openOn = coreState.target(); }
        function today(): void { coreState.today(); }
        function keys(): void { coreState.keys(); }
        function sound(): void { coreState.sound(); }
        function display(): void { coreState.display(); }
        function network(): void { coreState.network(); }
        function cockpit(): void { coreState.cockpit(); }
        function hands(): void {
            // The launch can beat the file watcher. Finish this tiny read
            // before the panel decides whether its session still exists.
            HandsState.stateFile.reload();
            HandsState.readState(HandsState.stateFile.text());
            if (!HandsState.on) return;
            coreState.view = "hands"; coreState.openOn = coreState.target();
        }
        function messages(): void { coreState.messages(); }
        function notice(icon: string, title: string, detail: string, value: int): void { coreState.notice(icon, title, detail, value); pollService.refresh(); }
        function announce(icon: string, title: string, detail: string, seconds: int): void { coreState.announce(icon, title, detail, seconds); }
        function offer(icon: string, title: string, detail: string, open: string, seconds: int): void { coreState.offer(icon, title, detail, open, seconds); pollService.refresh(); }
        // takumi power restart, off and logout, once the apps are closed: the splash's picture over every screen.
        // stay: logind said no, so the picture lifts and the Core says so ("This computer could not restart").
        function farewell(how: string): bool { coreState.close(); root.leavingHow = how; root.leaving = true; farewellGuard.restart(); return true; }
        function stay(words: string, detail: string): void {
            root.leaving = false; farewellGuard.stop();
            if (words !== "") coreState.announce("warn", words, detail, 8);
        }
    }
    IpcHandler {
        target: "lock"
        function lock(): void { lockScreen.lock(); }
        function secure(): bool { return lockScreen.shown; }
    }
    // The screensaver (Sky/Screensaver.qml): takumi power idle shows it a minute before the Lock and hides it when
    // you are back; any input takes it away, and the Lock coming takes it away too.
    property bool resting: false
    IpcHandler {
        target: "screensaver"
        function begin(): void { if (!lockScreen.locked) root.resting = true; }
        function end(): void { root.resting = false; }
    }
    Connections { target: lockScreen; function onLockedChanged() { if (lockScreen.locked) root.resting = false; } }
    // takumi approve askpass: a command run with sudo -A wants your password; the answer goes to the FIFO.
    // gone: askpass ended without an answer, so the Core stops asking (not "show" or "listen": qs keeps those).
    IpcHandler {
        target: "approvals"
        function ask(fifo: string, why: string): void { approvalsService.ask(fifo, why, "", ""); }
        // askFrom: an AI agent ran the sudo; who it is and what it wants to run, in the Core's words.
        function askFrom(fifo: string, why: string, who: string, what: string): void { approvalsService.ask(fifo, why, who, what); }
        // agentAsk: an AI agent wants to run one of Takumi's commands that changes something (takumi agent ask).
        function agentAsk(fifo: string, who: string, title: string, line: string, grantable: string): void { approvalsService.agentAsk(fifo, who, title, line, grantable); }
        function agentFrom(fifo: string, session: string): void { approvalsService.agentFrom = { fifo: fifo, session: session }; }
        function askWith(fifo: string, title: string, detail: string, hint: string, failed: string, name: string): void { approvalsService.askWith(fifo, title, detail, hint, failed, name); }
        function confirm(fifo: string, title: string, detail: string, yes: string): void { approvalsService.confirm(fifo, title, detail, yes); }
        function access(fifo: string, glyph: string, title: string): void { approvalsService.access(fifo, glyph, title); }
        function sky(fifo: string, picture: string, app: string): void { approvalsService.sky(fifo, picture, app); }
        function choose(fifo: string, what: string, last: string, apps: string): void { approvalsService.chooseApp(fifo, what, last, apps); }
        function share(fifo: string, app: string, types: string, multiple: string, dynamic: string): void { approvalsService.share(fifo, app, types, multiple, dynamic); }
        function gone(fifo: string): void { approvalsService.gone(fifo); }
    }
    // qs -c takumi ipc call notices dnd | act | clear | next | previous (docs/notifications.md)
    IpcHandler {
        target: "notices"
        function dnd(): void { noticesService.refreshDnd(); }
        function act(): void { coreState.actNotice(); }
        function clear(): void { coreState.clearNotices(); }
        function next(): void { noticesService.next(); }
        function previous(): void { noticesService.previous(); }
    }
    // Zoom, docked along the top of the focused screen (Core/Zoom.qml, docs/accessibility.md). Each call answers
    // "on <level>" or "off": qs -c takumi ipc call zoom toggle | start | hide | closer | farther | pan <direction> | state
    Zoom { id: zoom; niri: niriService }
    IpcHandler {
        target: "zoom"
        function toggle(): string { return zoom.toggle(); }
        function start(): string { return zoom.turnOn(); }   // not "show": qs ipc reads that word as its own
        function hide(): string { return zoom.turnOff(); }
        function closer(): string { return zoom.closer(); }
        function farther(): string { return zoom.farther(); }
        function pan(direction: string): string { return zoom.pan(direction); }
        function state(): string { return zoom.said(); }
    }
    IpcHandler { target: "theme"; function reload(): void { Theme.reload(); } }
    // Your camera in a corner while a recording runs (takumi screen record --camera). Loaded lazily, so a
    // computer without Qt Multimedia keeps its shell: place() then answers false and the recording goes on.
    // (place, not "show": qs ipc reads that word as its own and never passes it on.)
    LazyLoader { id: cameraBubble; loading: true; source: "Core/CameraBubble.qml" }   // words: a file, not a sentence
    IpcHandler {
        target: "camera"
        function place(x: int, y: int, width: int, height: int): bool {
            if (!cameraBubble.item) return false;
            cameraBubble.item.showIn(x, y, width, height);
            return true;
        }
        function hide(): void { if (cameraBubble.item) cameraBubble.item.hide(); }
        // Recording yourself (takumi video camera): the camera, seen on the screen holding that area, and the
        // microphone when mic is true, into a local file. progress answers idle, recording, saving, saved or failed.
        function record(x: int, y: int, width: int, height: int, path: string, mic: bool): bool {
            if (!cameraBubble.item) return false;
            return cameraBubble.item.filmIn(x, y, width, height, path, mic);
        }
        // The camera's look (takumi video look): the camera in the middle of the screen in front, with its sliders.
        function tune(): bool {
            if (!cameraBubble.item) return false;
            const s = Quickshell.screens.find(o => o.name === niriService.focusedOutput) ?? Quickshell.screens[0];
            return cameraBubble.item.tune(s);
        }
        function finish(): string { return cameraBubble.item ? cameraBubble.item.finishFilm() : "idle"; }
        function progress(): string { return cameraBubble.item ? cameraBubble.item.film : "idle"; }
    }
    // The pad a signature is drawn on (takumi pdf sign): draw shows it on the named screen (or the first) and saves
    // the ink to path as a PNG when it is used; progress answers idle, drawing, done or cancelled.
    LazyLoader { id: signaturePad; loading: true; source: "Core/SignaturePad.qml" }   // words: a file, not a sentence
    IpcHandler {
        target: "signature"
        function draw(path: string, output: string): bool {
            if (!signaturePad.item) return false;
            return signaturePad.item.begin(path, output);
        }
        function progress(): string { return signaturePad.item ? signaturePad.item.progress : "idle"; }
    }
    IpcHandler { target: "poll";  function refresh(): void { pollService.refresh(); } }
    // Talking to Takumi (docs/voice.md): takumi voice talk calls hear; key is Super+Space, through its file.
    IpcHandler {
        target: "companion"
        function hear(): void { companionService.listen(false); }   // not "listen": qs ipc reads that word as its own
        function key(): void { companionService.key(); }
        function cancel(): void { companionService.cancel(); }
        function state(): string { return companionService.mode; }
    }
}
