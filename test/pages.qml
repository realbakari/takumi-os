// Apps' pages under the keys, each with its own model: what the arrows do, where Tab goes, and that a list read again
// leaves the keys where they are. The commands they ask are answered here (Quickshell.answer, test/standins.py).
// test/parts puts this beside a copy of the shell's folders and runs it off screen.
import QtQuick
import QtTest
import Quickshell
import "Look"
import "Parts"
import "Calendar" as Cal
import "Earlier" as Past
import "Deck" as Sound
import "Calc" as Sums

Item {
    id: root
    width: 900
    height: 640

    // --- What the commands say ---
    readonly property string today: "2026-12-22"
    function ymd(y, m, d) {
        const t = new Date(y, m, d, 12), two = n => (n < 10 ? "0" : "") + n;
        return t.getFullYear() + "-" + two(t.getMonth() + 1) + "-" + two(t.getDate());
    }
    function month(ask) {
        const full = ask === "today" ? today : ask.length === 7 ? ask + "-01" : ask;
        const y = Number(full.slice(0, 4)), m = Number(full.slice(5, 7)) - 1, lead = (new Date(y, m, 1, 12).getDay() + 6) % 7, weeks = [];
        for (let first = 1 - lead; first <= new Date(y, m + 1, 0).getDate(); first += 7)
            weeks.push({ week: weeks.length + 1, days: [0, 1, 2, 3, 4, 5, 6].map(i => {
                const date = ymd(y, m, first + i);
                return { date: date, number: String(Number(date.slice(8))), inside: date.slice(0, 7) === full.slice(0, 7), today: date === today, typed: "", items: [] };
            }) });
        return { format: "24h", today: today, problem: "", calendars: [], choices: { repeat: [], alert: [] }, reminders: [], agenda: [],
                 month: { key: full.slice(0, 7), year: full.slice(0, 4), prev: ymd(y, m - 1, 1).slice(0, 7), next: ymd(y, m + 1, 1).slice(0, 7), pick: full, weeks: weeks } };
    }
    readonly property real dawn: new Date(2026, 11, 22).getTime() / 1000
    readonly property var day: ({
        day: today, title: "Today", today: true, now: dawn + 60000, start: dawn, end: dawn + 86400, prev: "2026-12-21", next: "", nextName: "",
        sources: { apps: "on", backups: "on", place: "Disk", backupWords: "" },
        moments: [
            { kind: "version", t: dawn + 32400, title: "Letter", detail: "", glyph: "file", icon: "", find: "letter", actions: [{ label: "Restore this version", run: ["true"] }, { label: "Open", run: ["true"] }] },
            { kind: "copy", t: dawn + 36000, title: "An address", detail: "", glyph: "copy", icon: "", find: "an address", actions: [{ label: "Copy again", run: ["true"] }] } ] })
    property var deck: null                   // the sound now, first as it is here
    readonly property var sounds: ({
        running: true, listening: [], players: [{ name: "mpv", status: "Playing", title: "Song", artist: "Someone" }],
        outputs: [{ id: 1, serial: 11, plain: "Speakers", glyph: "vol", default: true, percent: 40, muted: false, codecWords: "" },
                  { id: 2, serial: 12, plain: "Headphones", glyph: "vol", default: false, percent: 30, muted: false, codecWords: "" }],
        inputs: [{ id: 5, serial: 15, plain: "Microphone", default: true, percent: 70, muted: false }],
        playing: [{ id: 8, serial: 18, app: "Music", what: "Song", percent: 60, muted: false, running: true, to: 1 },
                  { id: 9, serial: 19, app: "Radio", what: "News", percent: 50, muted: false, running: true, to: 1 }] })
    property var yearItems: []
    function answer(asked) {
        const line = asked.join(" ");
        if (line.startsWith("takumi calendar list --month")) return JSON.stringify(month(asked[4]));
        if (line.startsWith("takumi calendar list")) return JSON.stringify({ items: yearItems });
        if (line.startsWith("takumi earlier day")) return JSON.stringify(day);
        if (line === "takumi audio deck") return JSON.stringify(deck);
        return null;                          // it goes on, and has said nothing yet
    }

    // --- The page on show ---
    Loader { id: stage; focus: true; width: root.width; height: root.height }
    readonly property Item taken: Window.activeFocusItem
    function show(page) {
        Quickshell.answer = root.answer; Quickshell.wait = 0; Quickshell.ran = [];
        stage.sourceComponent = undefined; stage.width = root.width; stage.height = root.height;
        stage.sourceComponent = page;
        stage.item.forceActiveFocus();
    }
    function find(inside, is) {
        for (const child of inside.children) { if (is(child)) return child; const deeper = find(child, is); if (deeper) return deeper; }
        return null;
    }
    // The names of what Tab stops at, in order, once round
    function stops(keys) {
        const names = [];
        for (let i = 0; i < 60; i++) {
            keys.keyClick(Qt.Key_Tab);
            const name = taken ? taken.accessibleName || taken.name || "" : "";
            if (names.length > 0 && name === names[0]) break;
            names.push(name);
        }
        return names;
    }
    Component {
        id: calendar
        FocusScope {
            property alias page: calendarPage
            property alias days: calendarDays
            Cal.CalendarModel { id: calendarDays }
            Cal.CalendarPage { id: calendarPage; anchors.fill: parent; store: calendarDays; focus: true }
        }
    }
    Component {
        id: earlier
        FocusScope {
            property alias page: earlierPage
            property alias past: earlierDay
            Past.EarlierModel { id: earlierDay; Component.onCompleted: load() }
            Past.EarlierPage { id: earlierPage; anchors.fill: parent; earlier: earlierDay; focus: true }
        }
    }
    Component {
        id: deckPage
        FocusScope {
            property alias sound: deckSound
            Sound.DeckModel { id: deckSound; Component.onCompleted: read() }
            Sound.DeckPage { anchors.fill: parent; store: deckSound }
        }
    }

    Component {
        id: calculator
        Sums.CalcPage {}
    }

    TestCase {
        name: "Calculator"
        when: windowShown
        readonly property var sheet: stage.item
        function init() { root.show(calculator); }
        // Opened, it takes what is typed at once, and shows where it goes.
        function test_typing_goes_to_the_line_as_it_opens() {
            tryVerify(() => root.taken && "cursorPosition" in root.taken, 1000, "nothing that can be typed into has the keys: " + root.taken);
            verify(root.taken.cursorVisible);
            keyClick("3"); keyClick("*"); keyClick("4");
            compare(sheet.lines.join("|"), "3*4");
        }
        // Another line is the one typed in from then on.
        function test_enter_goes_on_to_a_new_line() {
            tryVerify(() => root.taken && "cursorPosition" in root.taken);
            keyClick("7"); keyClick(Qt.Key_Return); wait(20); keyClick("8");
            compare(sheet.lines.join("|"), "7|8");
            keyClick(Qt.Key_Up); wait(20); keyClick("1");
            compare(sheet.lines.join("|"), "71|8");
        }
    }
    TestCase {
        name: "Calendar"
        when: windowShown
        readonly property var days: stage.item?.days ?? null
        readonly property var page: stage.item?.page ?? null
        function init() { root.show(calendar); tryVerify(() => page && page.ready); tryCompare(days, "chosen", root.today); }
        function press(keys) { for (const key of keys) keyClick(key); }
        function test_delayed_add_does_not_erase_the_next_draft() {
            const quick = root.find(page, i => i.mark === "calendar" && i.submitted !== undefined);
            const reminder = root.find(page, i => i.mark === "bell" && i.submitted !== undefined);
            verify(quick && reminder);
            for (const [field, action] of [[quick, "add"], [reminder, "remind"]]) {
                field.text = "First";
                field.submitted = true;
                field.text = "Second";
                days.finished(action, true, "");
                compare(field.text, "Second");
                field.submitted = true;
                days.finished(action, false, "");
                compare(field.text, "Second");
                field.submitted = true;
                days.finished(action, true, "");
                compare(field.text, "");
            }
        }
        function test_year_clamps_long_events_and_excludes_midnight() {
            root.yearItems = [{day: "2023-08-01", last_day: "2025-01-05"},
                              {day: "2024-02-29", last_day: "2024-02-29", end: "2024-03-01T00:00"}];
            days.count("2024");
            tryCompare(days, "fullYear", "2024");
            root.yearItems = [];
            compare(days.fullDays, 366);
            compare(days.full["2024-02-29"], 2);
            compare(days.full["2024-03-01"], 1);
            compare(days.fullMonth, 1);
        }
        function test_the_arrows_walk_the_days() {
            press([Qt.Key_Right]); compare(days.chosen, "2026-12-23");
            press([Qt.Key_Down]); compare(days.chosen, "2026-12-30");
            press([Qt.Key_Up, Qt.Key_Left, Qt.Key_Left]); compare(days.chosen, "2026-12-21");
        }
        function test_held_down_past_the_month_it_ends_where_the_keys_did() {
            press([Qt.Key_Down]); compare(days.chosen, "2026-12-29");
            Quickshell.wait = 100;           // the next month takes a moment to read, and the key is still down
            press([Qt.Key_Down, Qt.Key_Right, Qt.Key_Right, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down, Qt.Key_Down]);
            tryCompare(days, "chosen", "2027-02-04"); compare(days.month.key, "2027-02");
            wait(250); compare(days.chosen, "2027-02-04");
        }
        function test_page_keys_go_a_month_at_a_time() {
            press([Qt.Key_PageDown]); tryVerify(() => days.month.key === "2027-01");
            press([Qt.Key_PageUp]); tryVerify(() => days.month.key === "2026-12");
            press([Qt.Key_PageUp]); tryVerify(() => days.month.key === "2026-11");
            press([Qt.Key_T]); tryCompare(days, "chosen", root.today);
        }
        function test_in_the_week_up_and_down_move_the_hours() {
            page.mode = "week"; wait(50);
            const hours = root.find(stage.item, i => i.hours !== undefined && i.offset !== undefined);
            hours.hours(-24); hours.hours(4);          // it opens at the hour it is now, which may be its last
            const was = hours.offset;
            press([Qt.Key_Down]); verify(hours.offset > was); compare(days.chosen, root.today);
            press([Qt.Key_Up]); compare(hours.offset, was);
            press([Qt.Key_Right]); compare(days.chosen, "2026-12-23");
            press([Qt.Key_PageDown]); compare(days.chosen, "2026-12-30");
        }
        function test_in_the_year_enter_opens_the_month() {
            page.mode = "year";
            press([Qt.Key_Down, Qt.Key_Return]);
            compare(page.mode, "month"); compare(days.chosen, "2026-12-29");
        }
        function test_the_day_walked_to_is_in_sight() {
            stage.width = 420; stage.height = 300; wait(50);
            press([Qt.Key_Down]); wait(50);
            const month = root.find(stage.item, i => i.row !== undefined && i.month !== undefined), week = month.row(), at = week.mapToItem(stage, 0, 0).y;
            verify(at >= 0 && at + week.height <= stage.height + 1, "the week is at " + at);
        }
    }

    TestCase {
        name: "Earlier"
        when: windowShown
        readonly property var past: stage.item?.past ?? null
        readonly property var page: stage.item?.page ?? null
        function init() { root.show(earlier); tryVerify(() => past && past.loaded); compare(past.selected, 1); }
        function test_tab_goes_through_the_moment_then_the_page() {
            keyClick(Qt.Key_Up); compare(past.selected, 0);
            keyClick(Qt.Key_Tab); compare(past.action, 1); verify(!page.away);
            keyClick(Qt.Key_Tab); verify(page.away); compare(past.action, 1);
            compare(root.taken.accessibleName, "Go to yesterday");
            const names = [];
            for (let i = 0; i < 12 && names[names.length - 1] !== "Turn off app history"; i++) { keyClick(Qt.Key_Tab); names.push(root.taken.accessibleName ?? ""); }
            verify(names.includes("Turn off app history"), names.join(", "));
        }
        function test_the_arrows_take_the_keys_back() {
            keyClick(Qt.Key_Tab); verify(page.away);
            keyClick(Qt.Key_Up); verify(!page.away); compare(past.selected, 0);
        }
    }

    TestCase {
        name: "AudioDeck"
        when: windowShown
        readonly property var sound: stage.item?.sound ?? null
        function init() { root.deck = root.sounds; root.show(deckPage); tryVerify(() => sound && sound.loaded); wait(20); }
        function reach(name) {
            for (let i = 0; i < 40; i++) { keyClick(Qt.Key_Tab); if (root.taken && (root.taken.accessibleName === name || root.taken.name === name)) return true; }
            return false;
        }
        function test_tab_reaches_everything() {
            const all = root.stops(this);
            for (const name of ["Music's volume", "Mute Music", "Radio's volume", "Mute Radio", "Play a test sound, left then right", "Mute", "Speakers, sound goes here",
                                "Send sound to Headphones", "Test the microphone for five seconds", "Microphone, your microphone", "Previous", "Play or pause", "Next"])
                verify(all.includes(name), name + " is not among: " + all.join(" | "));
        }
        function test_enter_sends_the_sound_there() {
            verify(reach("Send sound to Headphones")); keyClick(Qt.Key_Return);
            compare(Quickshell.ran.pop().join(" "), "takumi audio output 2 12");
        }
        function test_shortcuts_and_narrow_output() {
            verify(reach("The output’s volume"));
            const fader = root.taken;
            for (const w of [424, 900, 1180]) {
                stage.width = w; wait(20);
                verify(fader.width >= 80, "Volume has only " + fader.width + " px at " + w);
                const width = fader.width;
                sound.quiet = !sound.quiet;
                wait(20); compare(fader.width, width);
            }
            keyClick(Qt.Key_Right); keyClick(Qt.Key_Right); keyClick(Qt.Key_Left, Qt.ShiftModifier);
            compare(fader.shown, 49);
            compare(Quickshell.ran.pop().join(" "), "takumi audio volume 49");
            // A headset arrives before the previous output acknowledges its volume.
            sound.outputs = root.deck.outputs.map(o => Object.assign({}, o, { default: o.id === 2 }));
            compare(fader.shown, 30);
            keyClick(Qt.Key_Right); compare(fader.shown, 35);
        }
        function test_all_microphones_are_reachable() {
            root.deck = Object.assign({}, root.deck, { inputs: root.deck.inputs.concat([1,2,3].map(i => ({
                id: 20 + i, serial: 40 + i, plain: "Mic " + i, default: false, percent: 50, muted: false
            }))) });
            sound.read(); tryVerify(() => sound.inputs.length === 4);
            verify(reach("Use Mic 3"));
        }
        // The volume changed, so the list is read again: the fader is the same one, and still has the keys.
        function test_a_fader_keeps_the_keys() {
            verify(reach("Radio's volume"));
            const fader = root.taken;
            keyClick(Qt.Key_Right); compare(Quickshell.ran.pop().join(" "), "takumi audio app 9 55 19");
            root.deck = Object.assign({}, root.deck, { playing: root.deck.playing.map(p => p.id === 9 ? Object.assign({}, p, { percent: 55 }) : p) });
            sound.read(); tryCompare(fader, "value", 55); verify(root.taken === fader);
            // Another app stops: this one's row moves up, and it keeps them still.
            root.deck = Object.assign({}, root.deck, { playing: root.deck.playing.filter(p => p.id === 9) });
            sound.read(); tryVerify(() => sound.playing.length === 1); verify(root.taken === fader);
        }
    }
}
