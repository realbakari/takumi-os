// The parts every page is made of (shell/Parts), used the way a person does: a finger on the screen, the wheel, the
// mouse and the keys; the window they stand in, and the numbers they show. test/parts puts this beside a copy of the
// shell's Look and Parts and of the apps' shared window, and runs it off screen.
import QtQuick
import QtQuick.Window
import QtTest
import "Look"
import "Parts"
import "Shared"
import "Core"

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
        Scroller {
            id: form
            x: 300; y: 360; width: 110; height: 100
            Column {
                Repeater { id: keyed; model: 6; Pressable { required property int index; width: 100; height: 40; keyboard: true; accessibleName: "Row " + index; onClicked: forceActiveFocus() } }
            }
        }
        Scroller {
            id: named
            x: 0; y: 320; width: 200; height: 120
            Column { Item { width: 180; height: 200 } TypeBox { id: deep; width: 180; label: "Street" } Item { width: 180; height: 200 } }
        }
        // A page of another kind: a Flickable, as a panel of the Core and a dozen pages are.
        Flickable {
            id: sheet
            x: 540; y: 360; width: 100; height: 100
            contentHeight: 240
            clip: true
            Follow { view: sheet }
            Column {
                Repeater { id: sheeted; model: 6; Item { width: 100; height: 40; activeFocusOnTab: true; MouseArea { anchors.fill: parent; onPressed: parent.forceActiveFocus() } } }
            }
        }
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
            page.offset = 0; form.offset = 0; named.offset = 0; sheet.contentY = 0;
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
        name: "Keys"
        function seen(item) { const y = item.mapToItem(form, 0, 0).y; return y >= 0 && y + item.height <= form.height; }
        function test_tab_brings_the_page_along() {
            keyed.itemAt(0).forceActiveFocus(Qt.TabFocusReason);
            for (let i = 1; i < 6; i++) { keyClick(Qt.Key_Tab); verify(keyed.itemAt(i).activeFocus); tryVerify(() => seen(keyed.itemAt(i)), 1000, "row " + i); }
            for (let i = 4; i >= 0; i--) { keyClick(Qt.Key_Backtab); verify(keyed.itemAt(i).activeFocus); tryVerify(() => seen(keyed.itemAt(i)), 1000, "row " + i); }
        }
        function test_a_press_does_not_move_the_page_under_it() {
            const row = keyed.itemAt(2);           // its lower half is past the edge
            verify(!seen(row));
            mousePress(form, 50, 90);
            row.forceActiveFocus(Qt.MouseFocusReason);
            wait(50);
            const held = form.offset;
            mouseRelease(form, 50, 90);
            compare(held, 0);
            tryVerify(() => seen(row));
        }
        function test_a_field_comes_with_the_name_above_it() {
            for (const from of [0, named.room]) {    // from above it, and from below
                root.forceActiveFocus();
                named.offset = from;
                deep.take();
                tryVerify(() => named.offset !== from, 1000, "the field is still out of sight");
                const top = deep.mapToItem(named, 0, 0).y;
                verify(top >= 0 && top + deep.height <= named.height, "from " + from + " the field with its name stands at " + top + " of " + named.height);
            }
        }
        function test_any_view_follows_the_keys() {
            sheeted.itemAt(0).forceActiveFocus();
            for (let i = 1; i < 6; i++) {
                keyClick(Qt.Key_Tab);
                const row = sheeted.itemAt(i);
                verify(row.activeFocus, "row " + i + " has the keys");
                tryVerify(() => row.y >= sheet.contentY && row.y + row.height <= sheet.contentY + sheet.height, 1000, "row " + i + " is out of sight");
            }
            compare(sheet.contentY, 140);
            for (let i = 4; i >= 0; i--) keyClick(Qt.Key_Backtab);
            tryCompare(sheet, "contentY", 0);
        }
        function test_a_view_pushed_by_hand_stays() {
            // Pressed at the edge and let go: it comes in. Pressed and dragged: the page stays where the hand left it.
            mousePress(sheet, 50, 90);
            wait(20);
            compare(sheet.contentY, 0, "moved under the press");
            mouseRelease(sheet, 50, 90);
            tryVerify(() => sheet.contentY > 0, 1000, "what was pressed at the edge is still cut");
            sheet.contentY = 0;
            const touch = touchEvent(sheet);
            touch.press(1, sheet, 50, 30).commit();      // on the first row, until it is out of sight
            for (let y = 26; y >= -50; y -= 4) { touch.move(1, sheet, 50, y).commit(); wait(16); }
            wait(400);                       // held still, so it is not thrown
            touch.release(1, sheet, 50, -50).commit();
            const left = sheet.contentY;
            verify(left > 40 && sheeted.itemAt(0).activeFocus, "a finger moved it by " + left);
            wait(100);
            compare(sheet.contentY, left, "it went back to what was pressed");
        }
        function test_coming_back_moves_nothing() {
            sheeted.itemAt(5).forceActiveFocus();
            tryCompare(sheet, "contentY", 140);
            sheet.contentY = 0;
            const all = root.Window.contentItem;    // what a window does when it is left and come back to
            all.focus = false;
            compare(root.Window.activeFocusItem, null);
            all.focus = true;
            verify(sheeted.itemAt(5).activeFocus);
            wait(50);
            compare(sheet.contentY, 0, "the page jumped");
        }
        function test_the_wheel_may_leave_what_has_the_keys() {
            keyed.itemAt(0).forceActiveFocus(Qt.TabFocusReason);
            wait(20);
            mouseWheel(form, 50, 50, 0, -240);
            const at = form.offset;
            verify(at > 0);
            wait(100);
            compare(form.offset, at);
            mouseClick(root, 5, 470);
            wait(50);
            compare(form.offset, at);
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

    Component {
        id: large
        AppWindow { title: "Health"; minimumSize: Qt.size(Style.space(480), Style.space(600)); preferredWidth: Style.space(1000); preferredHeight: Style.space(900) }
    }
    Case {
        name: "Window"
        // With large text a window's own least size can be more than a small screen has: it would lie under the bar.
        function test_asks_for_no_more_than_the_screen_has() {
            const before = Style.fontBase;
            Style.fontBase = 20;
            const app = large.createObject(null);
            const wide = app.Screen.width, high = app.Screen.height - Style.coreHeight, asked = Style.space(600);
            const least = Qt.size(app.minimumWidth, app.minimumHeight), opened = Qt.size(app.width, app.height);
            app.destroy();
            Style.fontBase = before;
            root.Window.window.requestActivate();
            verify(asked > high, "the screen here is too large to show it");
            verify(least.height < high && opened.height < high, "least " + least.height + ", opened at " + opened.height + " of " + high);
            verify(least.width < wide && opened.width < wide, "least " + least.width + ", opened at " + opened.width + " of " + wide);
        }
    }

    Component {
        id: speaking
        Window {
            id: screen
            property alias notice: card
            property alias core: state
            width: 1366; height: 400; visible: true
            QtObject {
                id: state
                property string noticeIcon: "bell"
                property string noticeTitle
                property string noticeDetail
                property var noticeSource: null
                property var noticeActions: []
                property int noticeGroup: 1
                property int noticeTimes: 1
                property int noticeMore: 0
                property int noticeValue: -1
                property int noticeSerial: 0
                property bool noticeThumb: false
                property string noticeImage: ""
                property string noticeCode: ""
                property double noticeCodeAt: 0
                property string codeCopied: ""
                function plain(s) { return s; }
                function holdNotice(v) {}
            }
            Notice { id: card; core: state }
        }
    }
    Case {
        name: "Message"
        property var made: null
        function cleanup() { if (made) made.destroy(); made = null; Style.fontBase = 13; root.Window.window.requestActivate(); }
        // The label that says <text>, in the row on show.
        function saying(item, text) {
            for (const c of item.children) {
                if (c.visible && c.text === text && c.truncated !== undefined) return c;
                const found = saying(c, text);
                if (found) return found;
            }
            return null;
        }
        function say(title, detail, wide) {
            if (!made) made = speaking.createObject(null);
            made.width = wide ?? 1366;
            made.core.noticeTitle = title; made.core.noticeDetail = detail;
            wait(30);
            return { title: saying(made.notice, title), detail: detail ? saying(made.notice, detail) : null };
        }
        function test_short_ones_stay_on_one_line() {
            for (const [title, detail] of [["Copied", ""], ["Reminder tomorrow at 09:30", "Call the dentist"], ["Night light on", "warm, until you turn it off"]]) {
                const on = say(title, detail);
                compare(made.notice.height, Style.coreHeight, title);
                compare(on.title.lineCount, 1, title);
                if (detail) verify(on.detail.x > on.title.x + on.title.width, "the detail stands beside " + title);
            }
        }
        // What Takumi says is said whole, on the smallest laptop and with the largest text; the Core grows instead.
        function test_long_ones_are_said_whole_data() {
            const own = "Was für den Ruhezustand abgelegt ist, passt gerade nicht in den Arbeitsspeicher: Schließ ein paar Apps und versuch es noch einmal";
            const why = "Der Ton des Computers wurde nicht gefunden, also nur dein Mikrofon · drück die rote Markierung im Core zum Beenden";
            return [
                { tag: "a title alone", title: own, detail: "", wide: 1366, size: 13 },
                { tag: "a long detail", title: "Aufnahme läuft", detail: why, wide: 1366, size: 13 },
                { tag: "both long", title: own, detail: why, wide: 1366, size: 13 },
                { tag: "Japanese", title: "まだ KINGSTON が使われています。開いているものを閉じてから、もう一度試してください", detail: "コンピュータの音が見つからないため、マイクだけを録音します", wide: 1366, size: 13 },
                { tag: "the largest text", title: "Recording", detail: why, wide: 1366, size: 20 },
                { tag: "a narrow screen", title: "Recording", detail: "The computer's sound was not found, so your microphone only", wide: 390, size: 13 },
            ];
        }
        function test_long_ones_are_said_whole(row) {
            Style.fontBase = row.size;
            const on = say(row.title, row.detail, row.wide);
            verify(!on.title.truncated, "the title is cut");
            verify(!on.detail || !on.detail.truncated, "the detail is cut");
            verify(made.notice.width <= made.width - 2 * Style.gap, made.notice.width + " wide on a screen of " + made.width);
            verify(row.wide < 1000 || made.notice.width < made.width * 0.66, "one long line: " + made.notice.width);
            verify(made.notice.height > Style.coreHeight, "it grew no taller");
        }
        // An app's message is a preview: two lines of it, however much the app sent.
        function test_an_endless_message_is_two_lines() {
            made = speaking.createObject(null);
            made.core.noticeSource = { body: "" };
            const words = "Are we still on for dinner tonight, at the place by the river? ".repeat(12);
            made.core.noticeTitle = "Ana"; made.core.noticeDetail = words;
            wait(30);
            const label = saying(made.notice, made.notice.detailMarkup);
            verify(label.truncated && label.lineCount === 2, label.lineCount + " lines");
            verify(made.notice.height < 2 * Style.coreHeight, made.notice.height + " high");
        }
        // The Core at rest, as a notice reads it (Core/Rest.qml): a song, a timer, a microphone in use.
        Component {
            id: resting
            QtObject {
                property int pressed: 0
                property var player: ({ trackTitle: "A song with rather a long name to it", isPlaying: true, canTogglePlaying: true, togglePlaying: () => pressed += 1 })
                property var poll: ({ recording: false, recordingSince: 0, focusState: "", focusEnds: 0, focusLeft: 0, timerAt: Date.now() / 1000 + 600, captureApp: "Studio" })
                property var privacy: ({ capturing: false, screen: false, video: false, microphone: true, what: "microphone", ran: "4:12" })
                function clockWords(secs) { return Math.floor(secs / 60) + ":" + String(secs % 60).padStart(2, "0"); }
            }
        }
        function test_the_time_and_the_song_stay_data() {
            return [{ tag: "a laptop", wide: 1366, song: true, any: true }, { tag: "a small screen", wide: 700, song: false, any: true }, { tag: "a phone's width", wide: 390, song: false, any: false }];
        }
        function test_the_time_and_the_song_stay(row) {
            say("Ana", "Are we still on for three?", row.wide);
            const alone = made.notice.width;
            made.notice.owner = resting.createObject(made);
            wait(60);
            const time = saying(made.notice, Style.formatTime(new Date())), song = saying(made.notice, "A song with rather a long name to it");
            compare(time !== null, row.any); compare(song !== null, row.song);
            compare(made.notice.width > alone, row.any);
            verify(made.notice.width <= row.wide - 2 * Style.gap, made.notice.width + " wide on a screen of " + row.wide);
            compare(made.notice.height, Style.coreHeight);
            if (!row.any) return;
            const words = saying(made.notice, "Are we still on for three?");
            verify(!words.truncated && time.mapToItem(made.notice, 0, 0).x > words.mapToItem(made.notice, words.width, 0).x, "the time stands after the words");
            verify(time.mapToItem(made.notice, time.width, 0).x <= made.notice.width - Style.corePadRight, "and inside the Core");
        }
        // The privacy mark is said even where nothing else has room.
        function test_the_privacy_mark_stays() {
            say("Ana", "Are we still on for three?", 390);
            const at = resting.createObject(made);
            at.privacy = { capturing: true, screen: false, video: false, microphone: true, what: "microphone", ran: "4:12" };
            const alone = made.notice.width;
            made.notice.owner = at; wait(60);
            verify(made.notice.width > alone || made.notice.height > Style.coreHeight, "no room was made for it");
            verify(made.notice.width <= 390 - 2 * Style.gap);
            made.width = 1366; wait(60);
            verify(saying(made.notice, "microphone · 4:12") !== null, "with words where they fit");
            verify(saying(made.notice, "Studio") !== null, "and who it is");
        }
        function test_a_code_says_copied_in_its_place() {
            made = speaking.createObject(null);
            made.core.noticeCode = "482913"; made.core.noticeCodeAt = Date.now();
            say("Sign-in code", "Your verification code is 482913");
            const chip = chips(made.notice)[0], wide = chip.width;
            verify(saying(made.notice, "482") && saying(made.notice, "913"), "the digits are in groups");
            compare(chip.spoken, "Copy 482913");
            const foot = l => l.mapToItem(chip, 0, 0).y + Math.round(l.baselineOffset);
            compare(foot(saying(chip, "Copy")), foot(saying(chip, "913")), "Copy stands on the digits' line");
            made.core.codeCopied = "482913"; wait(30);
            verify(saying(made.notice, "Copied") !== null); compare(chip.width, wide);
        }
        // A code to copy, three buttons and more waiting: on a narrow screen they wrap below the words, all of them inside
        // the Core, and a notice that was away comes back the same.
        function chips(item) {
            let out = [];
            for (const c of item.children) if (c.visible) out = c.activated && c.strong !== undefined ? out.concat(c) : out.concat(chips(c));
            return out;
        }
        function test_every_button_has_its_place_data() {
            return [{ tag: "a phone's width", wide: 390, size: 13 }, { tag: "narrower, larger text", wide: 320, size: 17 }, { tag: "a wide screen", wide: 1600, size: 13 }];
        }
        function test_every_button_has_its_place(row) {
            Style.fontBase = row.size;
            made = speaking.createObject(null);
            Object.assign(made.core, { noticeSource: { body: "https://example.org" }, noticeCode: "482913", noticeGroup: 3, noticeTimes: 2, noticeMore: 4,
                noticeActions: [{ id: "read", text: "Marquer comme déjà lu" }, { id: "keep", text: "Ajouter à mes favoris" }, { id: "later", text: "Me le rappeler plus tard" }] });
            say("Numéro de vérification de votre compte personnel", "Choisissez une option pour continuer", row.wide);
            made.notice.visible = false; wait(30); made.notice.visible = true; wait(60);
            verify(made.notice.width <= row.wide - 2 * Style.gap, made.notice.width + " wide on a screen of " + row.wide);
            verify(made.notice.height <= 450, made.notice.height + " high");
            verify(row.wide > 400 || made.notice.height > Style.coreHeight, "the buttons stand below the words");
            const all = chips(made.notice);
            compare(all.length, 6);
            for (const chip of all) {
                const at = chip.mapToItem(made.notice, 0, 0);
                verify(at.x >= 0 && at.y >= 0 && at.x + chip.width <= made.notice.width && at.y + chip.height <= made.notice.height, chip.text + " is outside: " + at.x + ", " + at.y);
            }
        }
    }

    Case {
        name: "Numbers"
        function cleanup() { Words.language = ""; }
        // The words come from a catalogue this test has none of, so the units stay English; the marks are the language's.
        function test_as_the_language_writes_them_data() {
            return [
                { tag: "none", language: "", figures: "1.5 59.95 41 12,480 3.2\u00a0MB 14\u00a0KB 1.5\u00a0TB" },
                { tag: "English", language: "en_GB.UTF-8", figures: "1.5 59.95 41 12,480 3.2\u00a0MB 14\u00a0KB 1.5\u00a0TB" },
                { tag: "German", language: "de_DE.UTF-8", figures: "1,5 59,95 41 12.480 3,2\u00a0MB 14\u00a0KB 1,5\u00a0TB" },
                { tag: "French", language: "fr_FR.UTF-8", figures: "1,5 59,95 41 12\u202f480 3,2\u00a0MB 14\u00a0KB 1,5\u00a0TB" },
                { tag: "Japanese", language: "ja_JP.UTF-8", figures: "1.5 59.95 41 12,480 3.2\u00a0MB 14\u00a0KB 1.5\u00a0TB" },
            ];
        }
        function test_as_the_language_writes_them(row) {
            Words.language = row.language;
            compare([Words.figure(1.5, 1), Words.figure(59.95), Words.figure(41), Words.count(12480), Words.size(3400000), Words.size(14336), Words.sizeSaid("1.5 TB")].join(" "), row.figures);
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
