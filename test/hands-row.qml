// Hands on the desktop, used the way a person does (docs/hands.md): its row in the Core (shell/Core/HandsFace.qml) under the
// mouse and the keys, and what it draws over the windows (shell/Hands/Drawing.qml). test/parts puts this beside a copy of the
// shell and stand-ins for Quickshell's modules, and runs it off screen; what the row writes for the engine is read back
// from those.
import QtQuick
import QtTest
import Quickshell
import "Look"
import "Parts"
import "Hands"
import "Core"

Item {
    id: root
    width: 1366; height: 768

    Drawing { id: drawing; anchors.fill: parent }
    QtObject {
        id: core
        property var companion: null
        property string view: ""
        property string openOn: ""
        property var opened: []
        function open_(what) { opened = opened.concat([what]); }
        function show() {}
        function close() { openOn = ""; }
    }
    HandsFace {
        id: face
        core: core; output: "o"
        most: 720; x: 100; y: 300
        width: implicitWidth; height: implicitHeight
    }

    TestCase {
        name: "HandsRow"
        when: windowShown

        readonly property var mail: ({ on: true, mode: "working", phase: "act", session: "7", engine: "claude", app: "Mail", output: "o",
            asked: "Send Ana the signed board deck, then tidy my downloads", parts: ["Send Ana the signed board deck", "tidy my downloads"], at: 0 })
        readonly property var send: ({ id: "q1", kind: "irreversible", question: "Press Send in Mail?", yes: "Send now", no: "Not yet", countdown: 0, undo: "never",
            name: "Send", app: "Mail", facts: [["To", "ana@lima.pt"]] })
        property int rev: 0
        function state(more) { HandsState.readState(JSON.stringify(Object.assign({}, mail, more ?? {}))); HandsState.alive = true; }
        function draw(items) { HandsState.readDraw(JSON.stringify({ rev: ++rev, items: items })); drawing.items = HandsState.items; }
        function question(a) { HandsState.readAsk(JSON.stringify(a)); }
        function all(item, test) { let out = []; for (const c of item.children) { if (c.visible && test(c)) out.push(c); if (c.visible) out = out.concat(all(c, test)); } return out; }
        function button(name) { return all(face, c => c.accessibleName === name && c.clicked !== undefined)[0] ?? null; }
        function press(name) { wait(30); const b = button(name); verify(b, name + " is there"); mouseClick(b); }
        function answered() { const r = Quickshell.ran.filter(c => String(c[2] ?? "").includes("answer.tmp")); return r.length ? r[r.length - 1].slice(-2).join(" ") : ""; }
        function wrote() { return HandsState.pen.wrote.filter(l => l.startsWith("i")).map(l => l.trim()); }
        function shown(text) { return all(face, c => c.text !== undefined && String(c.text).includes(text)).length > 0; }
        function field() { return all(face, c => c instanceof TextInput)[0] ?? null; }
        function calm() { wait(Style.answerGuard + 40); }

        function init() {
            Style.settled = true;
            question(null); draw([]);
            HandsState.readState(JSON.stringify({ on: false })); HandsState.alive = false; HandsState.answeredId = "";
            face.keyed = false; face.opened = false; face.staying = false; face.most = 720; Style.fontBase = 14;
            Quickshell.ran = []; HandsState.pen.wrote = []; core.opened = []; core.openOn = "";
        }

        function test_paused_goes_on() {
            state({ mode: "paused", coming: "Press Bold" });
            verify(shown("You have it. Next: Press Bold"));
            press("Go on");
            compare(wrote(), ["icontrol\tgo"]);
        }
        function test_stop_is_always_in_one_place() {
            state();
            const at = button("Stop Hands").mapToItem(face, 0, 0).x, wide = button("Stop Hands").width;
            const same = what => { const b = button("Stop Hands") ?? button("Close"); compare(b.mapToItem(face, 0, 0).x, at, what); compare(b.width, wide, what); };
            state({ mode: "paused" }); same("paused");
            question(Object.assign({}, send, { kind: "risk" })); same("asked"); question(null);
            state({ teaching: true, mode: "waiting", words: "Bold is here" }); same("taught");
            state(); state({ mode: "listening", at: 2, words: "Done.", tally: { n: 1, back: 0, final: 0 } }); same("done");
            verify(button("Close") && !button("Stop Hands"));
        }
        function test_stop_stops() {
            state();
            press("Stop Hands");
            compare(wrote(), ["icontrol\tstop"]);
            verify(Quickshell.ran.some(c => c.join(" ") === "takumi hands stop"));
        }
        // What cannot be taken back begins on "Not yet", and no key counts in the question's first moment.
        function test_a_send_by_the_keys() {
            state({ mode: "waiting" }); question(send); face.keyed = true; face.take();
            tryVerify(() => face.activeFocus);
            keyClick(Qt.Key_Left);
            keyClick(Qt.Key_Return);
            compare(answered(), "", "too soon");
            calm(); keyClick(Qt.Key_Return);
            compare(answered(), "q1 yes");
        }
        function test_enter_alone_sends_nothing() {
            state({ mode: "waiting" }); question(send); face.keyed = true; face.take(); calm();
            keyClick(Qt.Key_Return);
            compare(answered(), "q1 no");
        }
        function test_escape_is_no() {
            state({ mode: "waiting" }); question(send); face.keyed = true; face.take(); calm();
            keyClick(Qt.Key_Escape);
            compare(answered(), "q1 no");
        }
        function test_a_command_begins_on_yes() {
            state({ mode: "waiting" }); question({ id: "q2", kind: "risk", question: "Run takumi install docker?", yes: "Run it", no: "Not yet", risk: 1 });
            face.keyed = true; face.take(); calm();
            keyClick(Qt.Key_Return);
            compare(answered(), "q2 yes");
        }
        // Marked at the button itself: the row offers no yes of its own, only the way out, until it has the keys.
        function test_marked_at_the_thing() {
            state({ mode: "waiting" });
            draw([{ id: "next", kind: "next", how: "press", now: "hold", name: "Send", output: "o", at: 0, ms: 0,
                    hold: { x: 900, y: 40, w: 60, h: 30, own: true }, tail: { side: "before", x: 890, w: 120, text: "goes to Ana", size: 14 } }]);
            question(send);
            verify(shown("Press Send, or say yes")); verify(!button("Send now")); verify(button("Not yet"));
            face.keyed = true; verify(button("Send now"));
            press("Not yet"); compare(answered(), "q1 no");
        }
        function test_never_over_its_button() {
            const next = { id: "next", kind: "next", output: "o", how: "press", now: "hold", name: "Send", at: 0, ms: 0, hold: { x: 900, y: 40, w: 60, h: 30, own: true },
                under: [{ x: 100, y: 90, w: 60, h: 20 }] };
            const q = Object.assign({}, send, { facts: [["To", "Ana"]] });
            state({ mode: "waiting" });
            draw([next]); question(q);
            verify(!face.marked); verify(face.implicitHeight > Style.coreHeight);          // no room beside the button: asked here
            face.crowds = true;
            verify(face.marked); compare(face.implicitHeight, Style.coreHeight);           // but not over it
            draw([Object.assign({}, next, { under: [] })]);
            verify(!face.marked);                                                          // who gets it is not to be seen there: said here
            face.crowds = false;
        }
        function test_a_choice() {
            const which = { id: "q3", kind: "choice", question: "Which Ana?", options: ["Ana Lima", "Ana Costa"] };
            state({ mode: "waiting" }); question(which); face.keyed = true; face.take();
            compare(face.pick, -1, "none is chosen for you");
            calm(); keyClick(Qt.Key_Return); compare(answered(), "");
            keyClick(Qt.Key_Down); keyClick(Qt.Key_Down); compare(face.pick, 1);
            calm(); keyClick(Qt.Key_Return); compare(answered(), "q3 2");
            Quickshell.ran = []; HandsState.answeredId = ""; calm(); keyClick(Qt.Key_1); compare(answered(), "q3 1");
            Quickshell.ran = []; HandsState.answeredId = ""; press("Ana Costa"); compare(answered(), "q3 2");
        }
        // A letter begins an answer in words; it is told to Hands and is no yes by itself.
        function test_an_answer_in_words() {
            state({ mode: "waiting" }); question(send); face.keyed = true; face.take(); calm();
            for (const k of [Qt.Key_N, Qt.Key_O, Qt.Key_W]) keyClick(k);
            verify(field()); compare(field().text, "now");
            keyClick(Qt.Key_Return);
            compare(wrote(), ["ityped\tnow"]); compare(answered(), "");
            verify(!field());
        }
        function test_a_password_is_yours() {
            state({ mode: "waiting" }); question({ id: "q4", kind: "secret", question: "Type your Password yourself", yes: "I have typed it", no: "" });
            verify(button("I have typed it")); verify(!button("Not yet"));
            press("I have typed it"); compare(answered(), "q4 yes");
        }
        function test_put_back_what_it_did() {
            state();
            state({ mode: "listening", at: 2, words: "Both are done.", tally: { n: 3, back: 1, final: 1 },
                    did: [{ t: 11, words: "Moved 9 files", undo: true }, { t: 12, words: "Sent to Ana", final: true }] });
            verify(shown("Both are done.")); verify(shown("Moved 9 files")); verify(shown("Cannot be taken back"));
            press("Undo: Moved 9 files");
            verify(all(face, c => c.accessibleName === "Undo: Moved 9 files" && !c.enabled).length === 1, "once");
            press("See all 3"); compare(core.opened, ["today"]);
        }
        function test_typing_to_it() {
            state({ mode: "listening", asked: "", parts: [] }); face.opened = true;
            tryVerify(() => field() && field().activeFocus);
            press("names only"); verify(Quickshell.ran.some(c => c.join(" ") === "takumi hands sees names"));
            field().text = "make it bold"; press("Send");
            compare(wrote(), ["ityped\tmake it bold"]);
        }
        // Nothing runs into anything else, however long the words, narrow the screen or large the text.
        function test_everything_has_its_room() {
            const long = "Go through my downloads from this month, put the invoices into Accounts, then tell Jonas what is missing";
            for (const [most, base] of [[720, 14], [560, 14], [500, 21], [720, 21]])
                for (const more of [{}, { mode: "paused", coming: "Move Q3 Board Deck.pdf to Pictures" }, { mode: "waiting", teaching: true, words: "The mask is here" }]) {
                    face.most = most; Style.fontBase = base;
                    state(Object.assign({ asked: long, parts: [long.slice(0, 39), "put the invoices into Accounts", "tell Jonas what is missing"], at: 1 }, more));
                    wait(20);
                    const boxes = all(face, c => c.text !== undefined && c.text !== "" && c.opacity > 0 && c.width > 0).map(c => Object.assign({ text: c.text }, c.mapToItem(face, 0, 0, c.width, c.height)))
                        .map(b => ({ text: b.text, x: b.x, y: b.y, w: b.width, h: b.height })).sort((a, b) => a.x - b.x);
                    for (let i = 0; i < boxes.length; i++) {
                        const b = boxes[i], what = JSON.stringify([most, base, more.mode ?? "", b]);
                        verify(b.x >= 0 && b.x + b.w <= face.width + 0.5, "inside: " + what);
                        if (i) verify(boxes[i - 1].x + boxes[i - 1].w <= b.x + 1, "apart: " + JSON.stringify(boxes[i - 1]) + what);
                    }
                    verify(boxes.length >= 3);
                }
        }

        // --- The drawing: each kind is drawn, one it does not know is left out, and all of it goes when it is taken away.
        function test_drawing() {
            const hold = { x: 300, y: 200, w: 80, h: 30, own: true }, far = { x: 600, y: 420, w: 80, h: 30, own: true };
            const items = [
                { id: "next", kind: "next", how: "press", now: "reach", name: "Bold", at: Date.now(), ms: 400, x: 300, y: 200, w: 80, h: 30, hold: hold },
                { id: "t", kind: "teach", at: Date.now(), ms: 400, x: 300, y: 200, w: 80, h: 30, hold: hold },
                { id: "m", kind: "mark", hold: far }, { id: "a", kind: "arrow", hold: hold, hold2: far },
                { id: "w", kind: "words", text: "Bold is here", x: 420, y: 205, w: 120, h: 20, size: 15 },
                { id: "l", kind: "label", text: "Luke 0", x: 500, y: 300, w: 80, h: 20, size: 14, hold: far, tail: { side: "after", x: 690, w: 80, text: "Luke 0", size: 14 } },
                { id: "p", kind: "list", title: "Plan", rows: [{ text: "One", done: true }, { text: "Two", done: false }], now: 1, x: 900, y: 100, w: 200, h: 90, size: 15 },
                { id: "s", kind: "sketch", strokes: [[[10, 10], [40, 60]]], boxes: [{ x: 60, y: 60, w: 40, h: 30 }], color: "accent" },
                { id: "look", kind: "looks", text: "Claude is looking at this window", x: 700, y: 20, w: 220, h: 18, size: 13 }];
            for (const i of items) { draw([i]); wait(30); verify(drawing.busy, i.kind + " is drawn"); draw([]); tryVerify(() => !drawing.busy, 1500, i.kind + " is gone"); }
            draw([{ id: "x", kind: "a kind of tomorrow" }]); wait(30); verify(!drawing.busy);
            draw(items); wait(30);
            for (const word of ["Bold is here", "Plan", "Claude is looking at this window"]) verify(all(drawing, c => c.text === word).length === 1, word);
            draw([]); tryVerify(() => !drawing.busy);
        }
    }
}
