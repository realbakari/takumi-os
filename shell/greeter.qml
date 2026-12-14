//@ pragma UseQApplication
// Takumi's login screen: the Lock's face on the Sky, for the person who owns this computer. greetd runs it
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
    // What the field says after a failure: pam_faillock's lockout when it spoke, else what went wrong.
    property string lockout: ""
    property string failText: ""
    // Restart or Shut down: the screen goes back to the splash's picture first (Parts/Arrival.qml, leave()),
    // then logind is asked. If it says no, the login screen comes back and says so in the field.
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
        onTriggered: root.blanked = true
    }
    function stop(how) {
        if (stopping !== "" || busy) return;
        blanked = false;
        stopping = how; stopNote = "";
        arrival.saying = how === "restart" ? Words.tr("Restarting") : Words.tr("Shutting down");
        arrival.leave();
    }

    // Whose computer this is: the first account with a home under /home.
    Process {
        running: true
        command: ["awk", "-F:", "$3 >= 1000 && $3 < 60000 && $6 ~ /^\\/home\\// { print $1; exit }", "/etc/passwd"]
        stdout: StdioCollector { onStreamFinished: { root.user = this.text.trim(); root.begin(); } }
    }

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

    // cage shows one window, full screen. The first login screen since the computer started opens on the
    // boot splash's picture (Parts/Arrival.qml; takumi greeter says which one this is).
    FloatingWindow {
        id: win
        color: Theme.background
        // The sky is painted behind the splash picture once that is on screen, so the first picture
        // comes as soon as the window does.
        SkyCanvas { id: sky; anchors.fill: parent; visible: arrival.ready }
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
        LockFace {
            id: face
            user: root.user
            busy: root.busy
            failed: root.failed
            failText: root.failText
            hint: root.stopNote || Words.tr("Password")
            horizon: sky.horizonY
            ridgeTop: sky.ridgeTop
            emblemShown: arrival.landed
            reveal: arrival.reveal
            onSubmitted: s => root.submit(s)
            asleep: root.blanked
            onKeyActivity: root.wake()
            // logind lets the person at the screen stop the computer without a password.
            canStop: true
            onStopRequested: how => root.stop(how)
        }
        HoverHandler { onPointChanged: root.wake() }
        Arrival {
            id: arrival
            anchors.fill: parent
            target: face.emblem
            fromBoot: Quickshell.env("TAKUMI_GREETER_FROM_BOOT") === "1"
            ready: win.backingWindowVisible
            backdropReady: sky.drawn
            onDeparted: stopper.running = true
        }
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
