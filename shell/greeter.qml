//@ pragma UseQApplication
//@ pragma NativeTextRendering
// Takumi's login screen: the Lock's face on the Sky, for the people who use this computer (the first by default,
// the others by name at the bottom right). greetd runs it
// through takumi greeter (in cage) as the greeter user; after a good password it starts the session with
// takumi session start. See docs/shell.md.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import "Look"
import "Parts"
import "Sky"

ShellRoot {
    id: root
    property string user: ""
    property string secret: ""
    property bool busy: false
    property bool failed: false
    property bool prompted: false
    // What is said under the line after a failure: pam_faillock's lockout when it spoke, else what went wrong.
    property string lockout: ""
    property string failText: ""
    // Restart or Shut down: the screen goes back to the splash's picture first (Parts/Arrival.qml, leave()),
    // then logind is asked. If it says no, the login screen comes back and says so under the line.
    property string stopping: ""            // "restart" or "off" while leaving
    property string stopNote: ""
    property bool blanked: false            // dim to true black after five idle minutes on the login screen
    function wake() {
        blanked = false;
        if (stopping === "" && !busy) idleBlank.restart();
    }
    Timer {
        id: idleBlank
        interval: 300000
        running: root.stopping === "" && !root.busy && !root.blanked
        onTriggered: { root.blanked = true; face.focusLine(); }     // the line hears the key that lights it again
    }
    function stop(how) {
        if (stopping !== "" || busy) return;
        if (blanked) { wake(); return; }      // on a dark screen nothing is pressed: it only comes back
        stopping = how; stopNote = "";
        arrival.saying = how === "restart" ? Words.tr("Restarting") : Words.tr("Shutting down");
        arrival.leave();
    }

    // Whose computer this is: every account with a home under /home that can log in, its login and the name it
    // gives (the first part of its GECOS field), in the order /etc/passwd keeps them. The first is asked for; the
    // others are a press away at the bottom right (pick()). TAKUMI_PASSWD stands in for /etc/passwd in a harness.
    property var accounts: []
    Process {
        running: true
        command: ["awk", "-F:", "$3 >= 1000 && $3 < 60000 && $6 ~ /^\\/home\\// && $7 !~ /(nologin|false)$/ { n = $5; sub(/,.*/, \"\", n); print $1 \"\\t\" n }",
                  Quickshell.env("TAKUMI_PASSWD") || "/etc/passwd"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.accounts = this.text.split("\n").filter(l => l !== "").map(l => { const [user, name] = l.split("\t"); return { user: user, name: name || user }; });
                root.user = root.accounts.length ? root.accounts[0].user : "";
                root.begin();
            }
        }
    }
    readonly property string realName: (accounts.find(a => a.user === user) ?? { name: user }).name
    // Another account: the session asked for the last one is cancelled first, and the next asked for a moment later
    // (greetd refuses a new one while the old is still going).
    function pick(u) {
        if (u === user || busy || stopping !== "") return;
        failed = false; lockout = ""; failText = ""; secret = "";
        user = u;
        if (asking || prompted) Greetd.cancelSession();
        asking = false; prompted = false;
        again.restart();
    }
    // The screen the pointer or a finger went to last, by name; empty before that (win.pane).
    property string lookedAt: ""

    // asking: a session was asked for and greetd has not answered yet, so another must not be asked for.
    property bool asking: false
    function begin() { if (user) { prompted = false; asking = true; Greetd.createSession(user); } }
    // After a wrong password or an error the session is cancelled first; greetd refuses a new one while that is
    // still going ("Connection refused"), so the next one is asked for a moment later, never at once.
    Timer { id: again; interval: 400; onTriggered: root.begin() }
    function submit(s) {
        if (busy || !s || stopping !== "") return;
        stopNote = "";
        secret = s; busy = true; failed = false;
        if (prompted) { prompted = false; Greetd.respond(secret); }
        // No session is waiting for an answer (greetd refused the last one): ask for one; its question takes the
        // password as soon as it comes, so "Checking…" never waits for a question that will not come.
        else if (!asking && !again.running) begin();
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            // Only read for the words on screen: "(2 minutes left to unlock)" from pam_faillock.
            const left = String(message ?? "").match(/\((\d+) minutes? left to unlock\)/);
            if (left) root.lockout = Words.n(Number(left[1]), "Locked for {n} minute", "Locked for {n} minutes");
            else if (/account is locked/i.test(String(message ?? "")) && root.lockout === "") root.lockout = Words.tr("Too many wrong tries: wait a few minutes");
            root.asking = false;
            if (!responseRequired) return;
            root.prompted = true;
            if (root.busy) { root.prompted = false; Greetd.respond(root.secret); }
        }
        function onAuthFailure(message) {
            root.failText = root.lockout || Words.tr("Wrong password. Try again"); root.lockout = "";
            root.busy = false; root.failed = true; root.secret = "";
            root.asking = false;
            Greetd.cancelSession();
            again.restart();
        }
        function onReadyToLaunch() { root.secret = ""; Greetd.launch(["takumi", "session", "start"]); }
        function onError(error) {
            console.warn("greetd:", error);
            root.failText = Words.tr("Could not reach the login service. Try again"); root.busy = false; root.failed = true;
            root.asking = false; root.prompted = false; root.secret = "";
            // Start over cleanly, so the next try has a session to answer.
            Greetd.cancelSession();
            again.restart();
        }
    }

    // cage shows one window over all the screens together, so each screen's part of it is laid out here: the sky on every
    // one, and the face on one, whole. That is the built-in screen while its lid is open (takumi greeter says when it is
    // shut), else the largest; moving the pointer or a finger to another screen brings the face there. The first login screen since the computer started opens on the
    // boot splash's picture (Parts/Arrival.qml; takumi greeter says which one this is).
    FloatingWindow {
        id: win
        color: Theme.background
        // The sky is painted behind the splash picture once that is on screen, so the first picture
        // comes as soon as the window does.
        readonly property var panes: {
            // Qt keeps a screen's place in the screen's own pixels, and its size and this window's in ours.
            const all = Quickshell.screens.map(s => ({ name: s.name, x: s.x / s.devicePixelRatio, y: s.y / s.devicePixelRatio, w: s.width, h: s.height, density: s.physicalPixelDensity }));
            return all.length > 1 ? all : [{ name: all[0]?.name ?? "", x: 0, y: 0, w: win.width, h: win.height, density: all[0]?.density ?? 0 }];
        }
        readonly property int pane: {
            const seen = panes.findIndex(p => p.name === root.lookedAt);
            if (seen >= 0) return seen;
            const own = panes.findIndex(p => /^(eDP|LVDS|DSI)/.test(p.name));
            if (own >= 0 && Quickshell.env("TAKUMI_LID") !== "closed") return own;
            const size = i => i === own ? 0 : panes[i].w * panes[i].h;
            return panes.reduce((best, p, i) => size(i) > size(best) ? i : best, 0);
        }
        function lookAt(at) {
            const p = panes.find(p => at.x >= p.x && at.x < p.x + p.w && at.y >= p.y && at.y < p.y + p.h);
            if (p && arrival.done) root.lookedAt = p.name;
        }
        Repeater {
            id: skies
            model: win.panes.length
            delegate: SkyCanvas {
                required property int index
                readonly property var at: win.panes[index] ?? win.panes[0]
                x: at.x; y: at.y; width: at.w; height: at.h
                screen: Qt.size(at.w, at.h)
                visible: arrival.ready; measured: true; alive: index === win.pane
            }
        }
        readonly property var sky: skies.count > pane ? skies.itemAt(pane) : null
        Process {
            id: stopper
            command: ["systemctl", root.stopping === "restart" ? "reboot" : "poweroff"]
            onExited: code => {
                if (code === 0) return;
                root.stopNote = root.stopping === "restart" ? Words.tr("This computer could not restart") : Words.tr("This computer could not shut down");
                root.stopping = "";
                arrival.stay();
            }
        }
        Item {
            id: stage
            readonly property var at: win.panes[win.pane]
            x: at.x; y: at.y; width: at.w; height: at.h
            LockFace {
                id: face
                user: root.user
                name: root.realName
                busy: root.busy
                failed: root.failed
                failText: root.failText
                hint: Words.tr("Password")
                note: root.stopNote
                horizon: win.sky ? win.sky.groundY : -1
                ridgeTop: win.sky ? win.sky.ridgeTop : -1
                sky: win.sky
                lineShown: arrival.landed
                reveal: arrival.reveal
                onSubmitted: s => root.submit(s)
                asleep: root.blanked
                onKeyActivity: root.wake()
                // logind lets the person at the screen stop the computer without a password.
                canStop: true
                onStopRequested: how => root.stop(how)
            }
            // More than one person on this computer: each by name at the bottom right, the one asked for chosen.
            Row {
                Keys.onPressed: event => face.strayKey(event)
                visible: root.accounts.length > 1 && !root.blanked && root.stopping === ""
                opacity: arrival.reveal
                anchors { right: parent.right; bottom: parent.bottom; rightMargin: Style.lockEdge * scale; bottomMargin: Style.lockEdge * scale }
                scale: Math.max(1, face.fit)      // as large as the face's own buttons
                transformOrigin: Item.BottomRight
                spacing: Style.space(8)
                Repeater {
                    model: root.accounts
                    delegate: Pressable {
                        id: who
                        required property var modelData
                        readonly property bool chosen: modelData.user === root.user
                        width: whoName.implicitWidth + Style.space(26); height: Style.space(34)
                        radius: Style.buttonRadius
                        raised: true
                        selected: chosen
                        enabled: !root.busy
                        keyboard: true
                        accessibleName: Words.tr("Log in as {name}", { name: modelData.name })
                        readonly property color glass: Theme.withAlpha(Theme.surface, pressed ? 0.9 : hovered || chosen ? 0.75 : Style.lockGlass)
                        color: chosen ? Qt.tint(glass, Theme.accentTint(Style.fillSelected)) : glass
                        onClicked: { if (root.blanked) { root.wake(); return; } root.pick(modelData.user); face.focusLine(); }
                        Label {
                            id: whoName
                            renderType: face.letters
                            anchors.centerIn: parent
                            text: who.modelData.name
                            font.pixelSize: Style.caption
                            dim: who.chosen ? 1 : 0.85
                            elide: Text.ElideNone
                        }
                    }
                }
            }
            Arrival {
                id: arrival
                anchors.fill: parent
                target: face.line
                screenHeight: stage.height; density: stage.at.density
                fromBoot: Quickshell.env("TAKUMI_GREETER_FROM_BOOT") === "1"
                ready: win.backingWindowVisible
                backdropReady: win.sky ? win.sky.drawn : false
                onDeparted: stopper.running = true
            }
        }
        // The other screens are dark while the splash's picture is on the face's.
        Repeater {
            model: win.panes.length > 1 ? win.panes.length : 0
            delegate: Rectangle {
                required property int index
                readonly property var at: win.panes[index] ?? win.panes[0]
                visible: index !== win.pane && !arrival.done
                x: at.x; y: at.y; width: at.w; height: at.h
                color: Style.bootNight; opacity: arrival.dark
            }
        }
        // Moving counts, lying still does not: cage says where a resting pointer is again and again.
        HoverHandler {
            property var last: null
            onPointChanged: {
                const p = point.position;
                if (last && Math.abs(p.x - last.x) + Math.abs(p.y - last.y) < 1) return;
                if (last) { root.wake(); win.lookAt(p); }
                last = Qt.point(p.x, p.y);
            }
        }
        PointHandler { acceptedDevices: PointerDevice.TouchScreen; onActiveChanged: if (active) { root.wake(); win.lookAt(point.position); } }
        // True black after five idle minutes so a laptop left at login does not burn an OLED panel.
        // Any key or pointer movement lifts it; a click while dark wakes without pressing Restart or Shut down.
        Rectangle {
            anchors.fill: parent
            z: 90
            color: "#000000"
            opacity: root.blanked ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Style.gentle(600) } }
            MouseArea { anchors.fill: parent; enabled: root.blanked; onPressed: root.wake() }
        }
    }

    // The computer reached a usable screen: a room on its first start counts as good (takumi room health).
    Component.onCompleted: Quickshell.execDetached(["sh", "-c", ": > /run/takumi/desktop-ready 2>/dev/null || true"])
}
