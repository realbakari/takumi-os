// The parts every page is made of (shell/Parts), used the way a person does: a finger on the screen, the wheel, the
// mouse and the keys. test/parts puts this beside a copy of the shell's Look and Parts and runs it off screen.
import QtQuick
import QtQuick.Window
import QtTest
import "Look"
import "Parts"

Item {
    id: root
    width: 640
    height: 480
    property int presses: 0
    property int asks: 0
    property int taps: 0
    property int accepts: 0
    property var picks: []
    property int frames: 0
    property bool still: false               // the parts that rest are out
    Connections { target: root.Window.window; function onFrameSwapped() { root.frames++; } }

    Item {
        visible: !root.still
        anchors.fill: parent
        Scroller {
            id: page
            width: 300; height: 300
            Column {
                Repeater {
                    model: 20
                    Rectangle { width: 300; height: 50; color: Theme.surface; MouseArea { anchors.fill: parent; onClicked: root.presses++ } }
                }
            }
        }
        Scroller { id: small; x: 300; width: 100; height: 100; Rectangle { width: 100; height: 20 } }
        PressArea {
            id: thing
            x: 300; y: 120; width: 100; height: 60
            pressAndHoldInterval: 200
            onAsked: root.asks++
            onClicked: mouse => { if (mouse.button === Qt.LeftButton) root.taps++; }
        }
        TypeBox { id: who; x: 420; width: 200; label: "Name"; text: "Ana Silva" }
        TypeBox { id: does; x: 420; y: 70; width: 200; label: "Work"; text: "Designer"; onAccepted: root.accepts++ }
        TypeBox { id: minutes; x: 420; y: 140; width: 200; unit: "min"; upTo: 600 }
        TypeBox { id: word; x: 420; y: 190; width: 200; label: "Password"; secret: true }
        FindBox { id: find; x: 420; y: 260; width: 200; hint: "Search" }
        PickBox {
            id: pick
            x: 420; y: 320; width: 200
            label: "Repeat"
            value: "never"
            options: [{ value: "never", label: "Never" }, { value: "day", label: "Every day" }, { value: "week", label: "Every week" }]
            onPicked: v => { root.picks = root.picks.concat([v]); value = v; }
        }
        Centred { id: words; y: 320; width: 300; text: "Nothing is connected. A program that reaches out shows here." }
    }
    // What a page shows while nobody touches it.
    Column {
        visible: root.still
        spacing: 8
        Centred { id: calm; width: 260; text: "Your photos and messages appear here once a phone is paired with this computer." }
        Label { text: "Tuesday 22 December" }
        TypeBox { width: 260; label: "Name"; text: "Ana Silva" }
        PickBox { width: 260; label: "Repeat"; value: "day"; options: [{ value: "day", label: "Every day" }] }
        AppAction { width: 64; height: 34; accessibleName: "Add"; Label { anchors.centerIn: parent; text: "Add" } }
        Face { size: 40 }
        Icon { name: "search" }
    }

    component Case: TestCase {
        when: windowShown
        function init() {
            root.still = false;
            page.offset = 0;
            root.presses = 0; root.asks = 0; root.taps = 0; root.accepts = 0; root.picks = [];
            Style.systemReduceMotion = false;
            who.text = "Ana Silva"; does.text = "Designer"; minutes.text = ""; word.clear(); find.clear();
            pick.shut(); pick.value = "never";
            root.forceActiveFocus();
        }
        function tap(item, x, y, rest) {
            const t = touchEvent(item);
            t.press(0, item, x, y).commit(); wait(rest ?? 30); t.release(0, item, x, y).commit();
        }
        // One finger from here to there, a step a frame; the finger is still down when this returns.
        function drag(item, x, from, to, steps) {
            const t = touchEvent(item);
            t.press(0, item, x, from).commit();
            for (let i = 1; i <= steps; i++) { wait(16); t.move(0, item, x, from + (to - from) * i / steps).commit(); }
            wait(40);
            return t;
        }
    }

    Case {
        name: "Finger"
        function test_room() { compare(page.room, 20 * 50 + Style.stepRegionWide - 300); compare(small.room, 0); }
        function test_moves_the_page_with_it() {
            Style.systemReduceMotion = true;
            const t = drag(page, 100, 250, 150, 10);
            compare(page.offset, 100);
            t.release(0, page, 100, 150).commit();
            wait(300);
            compare(page.offset, 100, "with less motion it stops where the finger left it");
            compare(root.presses, 0, "the row under the finger was not pressed");
        }
        function test_runs_on_until_the_next_touch() {
            const t = drag(page, 100, 280, 80, 10);
            t.release(0, page, 100, 80).commit();
            const at = page.offset;
            wait(200);
            verify(page.offset > at + 20, "ran on from " + at + " to " + page.offset);
            const s = touchEvent(page);
            s.press(0, page, 100, 100).commit();
            wait(40);
            const held = page.offset;
            wait(200);
            compare(page.offset, held);
            s.release(0, page, 100, 100).commit();
        }
        function test_stays_inside_the_page() {
            Style.systemReduceMotion = true;
            const t = drag(page, 100, 50, 250, 10);
            compare(page.offset, 0);
            t.release(0, page, 100, 250).commit();
        }
        function test_rested_does_not_throw_it() {
            const t = drag(page, 100, 280, 180, 10);
            wait(200);
            const at = page.offset;
            t.release(0, page, 100, 180).commit();
            wait(200);
            compare(page.offset, at);
        }
        function test_tap_presses_what_is_under_it() { tap(page, 100, 100); tryCompare(root, "presses", 1); compare(page.offset, 0); }
        function test_held_asks_and_does_not_press() { tap(thing, 30, 30, 400); compare(root.asks, 1); wait(30); compare(root.taps, 0); }
        function test_tap_is_a_press() { tap(thing, 30, 30, 40); tryCompare(root, "taps", 1); compare(root.asks, 0); }
    }

    Case {
        name: "Mouse"
        function test_wheel_moves_the_page() { mouseWheel(page, 100, 100, 0, -120); compare(page.offset, 60); mouseWheel(page, 100, 100, 0, 240); compare(page.offset, 0); }
        function test_drag_leaves_the_page() { mousePress(page, 100, 200); mouseMove(page, 100, 150); mouseMove(page, 100, 100); mouseRelease(page, 100, 100); compare(page.offset, 0); }
        function test_slow_press_is_a_press() { mousePress(thing, 30, 30); wait(400); mouseRelease(thing, 30, 30); compare(root.asks, 0); compare(root.taps, 1); }
        function test_right_button_asks() { mouseClick(thing, 30, 30, Qt.RightButton); compare(root.asks, 1); compare(root.taps, 0); }
    }

    Case {
        name: "Typing"
        // Where a letter starts, from the caret itself (positionToRectangle leaves the line's own padding out)
        function at(box, letter) { box.input.cursorPosition = letter; return box.input.mapToItem(box, box.input.cursorRectangle.x, 0).x; }
        readonly property real line: who.height - 20
        function test_keys_come_to_the_end() { who.take(); compare(who.input.cursorPosition, 9); }
        function test_tab_goes_to_the_next_and_shows_the_start_of_the_last() {
            who.take(); keyClick(Qt.Key_Tab);
            verify(does.active); compare(does.input.cursorPosition, 8); compare(who.input.cursorPosition, 0);
        }
        function test_press_puts_the_caret_where_it_fell() {
            mouseClick(who, at(who, 0) + 1, line); verify(who.active); compare(who.input.cursorPosition, 0);
            root.forceActiveFocus();
            mouseClick(who, at(who, 4) + 1, line); compare(who.input.cursorPosition, 4);
        }
        function test_press_beside_the_words_goes_to_the_end() { mouseClick(who, 190, line); compare(who.input.cursorPosition, 9); }
        function test_finger_puts_the_caret_where_it_fell() { tap(who, at(who, 0) + 1, line); tryCompare(who, "active", true); compare(who.input.cursorPosition, 0); }
        function test_return_says_it_once() { does.take(); keyClick(Qt.Key_Return); compare(root.accepts, 1); }
        function test_a_number_stays_a_number() {
            minutes.take();
            for (const k of [Qt.Key_4, Qt.Key_X, Qt.Key_5]) keyClick(k);
            compare(minutes.text, "45");
            keyClick(Qt.Key_9); compare(minutes.text, "459"); keyClick(Qt.Key_9); compare(minutes.text, "600", "no more than it takes");
        }
        function test_a_secret_is_dots_and_forgotten_when_put_away() {
            word.take(); keyClick(Qt.Key_A); keyClick(Qt.Key_B);
            compare(word.text, "ab"); compare(word.input.displayText, "••");
            word.shown = true; compare(word.input.displayText, "ab");
            word.visible = false; compare(word.text, ""); verify(!word.shown); word.visible = true;
        }
        function test_refused_is_marked_until_typed_again() { word.reject(); verify(word.wrong && word.active); keyClick(Qt.Key_A); verify(!word.wrong); }
        function test_search_has_a_cross() {
            find.take(); keyClick(Qt.Key_M); compare(find.text, "m");
            mouseClick(find, 185, find.height / 2); compare(find.text, ""); verify(find.active);
        }
    }

    Case {
        name: "Choosing"
        function test_keys() {
            pick.take(); keyClick(Qt.Key_Down); verify(pick.open); keyClick(Qt.Key_Down); keyClick(Qt.Key_Return);
            compare(root.picks.join(), "day"); verify(!pick.open); compare(pick.words, "Every day");
        }
        function test_escape_leaves_it() { pick.take(); keyClick(Qt.Key_Return); keyClick(Qt.Key_End); keyClick(Qt.Key_Escape); verify(!pick.open); compare(root.picks.length, 0); compare(pick.words, "Never"); }
        function test_the_same_again_says_nothing() { pick.take(); keyClick(Qt.Key_Return); keyClick(Qt.Key_Return); compare(root.picks.length, 0); }
        function test_a_letter_finds_it() { pick.take(); keyClick(Qt.Key_E); keyClick(Qt.Key_E); keyClick(Qt.Key_Return); compare(root.picks.join(), "week"); }
        function test_a_press_elsewhere_shuts_it() { pick.take(); keyClick(Qt.Key_Return); verify(pick.open); mouseClick(root, 20, 460); verify(!pick.open); compare(root.picks.length, 0); }
    }

    Case {
        name: "Paragraph"
        // The last line's words, from the lines as they are drawn
        function last(label) {
            const lines = [];
            const seen = line => { lines.push(line.implicitWidth); };
            label.lineLaidOut.connect(seen); label.forceLayout(); label.lineLaidOut.disconnect(seen);
            return { lines: lines.length, last: lines[lines.length - 1], longest: Math.max(...lines) };
        }
        function test_no_line_is_left_with_one_word_data() {
            const said = ["Nothing is connected. A program that reaches out shows here.",
                "Your photos and messages appear here once a phone is paired with this computer.",
                "Nichts ist verbunden. Ein Programm, das nach draußen geht, erscheint hier.",
                "Only one line"];
            const out = [];
            for (const text of said) for (const width of [180, 240, 300, 420]) out.push({ tag: width + ": " + text.slice(0, 20), text, width });
            return out;
        }
        function test_no_line_is_left_with_one_word(row) {
            words.width = row.width; words.text = row.text;
            wait(60);
            const l = last(words);
            verify(words.width === row.width, "it keeps its width");
            if (l.lines > 1) verify(l.last >= l.longest * 0.4, "the last line is " + Math.round(l.last) + " of " + Math.round(l.longest));
        }
        function test_measured_once() {
            words.width = 260; words.text = "Take a picture of the screen, or record it: what you take shows here.";
            wait(60);
            verify(words.levelled !== "");
            words.levelled = "spy";
            wait(300);
            compare(words.levelled, "spy", "it measured itself again with nothing changed");
            words.width = 261;
            tryVerify(() => words.levelled !== "spy", 1000, "a new width is measured");
        }
    }

    Case {
        name: "Rest"
        // A desktop at rest draws nothing: a part that asks for one more frame than it needs keeps the whole screen busy.
        function test_draws_nothing() {
            root.still = true;
            wait(700);                       // colours and the first measure settle
            root.frames = 0;
            wait(600);
            verify(root.frames <= 1, root.frames + " frames in 0.6 s with nothing happening");
        }
    }
}
