// State bridge between Clock and Takumi's clock/timer system, with unlimited world cities
// persisted in ~/.config/takumi/world-clocks.json (resolved with live DST offsets via zoneinfo).
import QtQuick
import Quickshell
import Quickshell.Io
import "WorldData.js" as World
import "../Look"
import "../../Sky/Dates.js" as Dates

QtObject {
    id: model

    property string clockFormat: "24"
    property string localZone: ""
    property string localCity: "Local"
    property int localOffset: 0          // seconds east of UTC
    property var cities: []              // [{ city, zone, offset, diff, lat, lon }]
    property var homePlace: null         // { lat, lon } of the time zone's own city, from tzdata's zone.tab
    property var todayCities: []         // the initial cities from Core Today
    property var activeTimers: []        // [{ id, at, made, text }]
    property string weatherLine: ""
    // The one line every page shows (ClockPage's notice): what just happened, for a few seconds; a failure stays
    // until it is dismissed; a city removed offers Undo while it shows.
    property string noticeText: ""
    property bool noticeFailed: false
    property var noticeUndo: null        // { city, zone, at }: the city just removed, to put back where it was
    property bool busy: false
    signal cityAdded(string city)

    readonly property string storePath: Quickshell.env("HOME") + "/.config/takumi/world-clocks.json"

    property double nowMs: Date.now()
    readonly property int nowSec: Math.floor(nowMs / 1000)

    property Timer ticker: Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: model.nowMs = Date.now()
    }

    // The one list of cities changed outside this window (takumi clock add or remove, another Clock window): read
    // it again at once, rather than at the next 15 second refresh. Its own saves come back here too, and a read
    // already waiting is not asked twice (cityRequest).
    property FileView storeFile: FileView {
        path: model.storePath
        watchChanges: true
        printErrors: false
        onFileChanged: model.cityRequest("load", "", "")
    }

    property Timer pollTimer: Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: model.refresh()
    }

    property Timer noticeClear: Timer {
        interval: 5000
        onTriggered: model.dismissNotice()
    }

    // A sentence in the person's language, for the handlers below: Words is not in scope inside a Process's
    // collector, so they say it through the model.
    function said(text, args) { return Words.tr(text, args); }
    function flash(msg, failed, undo) {
        noticeText = msg;
        noticeFailed = failed === true;
        noticeUndo = undo || null;
        // A line with Undo stays longer, so there is time to reach it.
        noticeClear.interval = noticeUndo ? 10000 : 5000;
        if (noticeFailed) noticeClear.stop(); else noticeClear.restart();
    }
    function fail(msg) { flash(msg, true); }
    function dismissNotice() { noticeClear.stop(); noticeText = ""; noticeFailed = false; noticeUndo = null; }

    function refresh() {
        if (!todayProc.running) todayProc.running = true;
    }

    function toggleFormat() {
        var next = clockFormat === "24" ? "12" : "24";
        runAction(["takumi", "clock", "format", next], "");
    }

    // Takumi's table of cities (default/clock/cities.tsv, read by cities.py on load), biggest first:
    // { city, others, country, zone, lat, lon }. Empty until the first load; WorldData's few stand in.
    property var places: []
    function fold(t) {
        const s = String(t || "").replace(/_/g, " ");
        return (s.normalize ? s.normalize("NFD").replace(/[\u0300-\u036f]/g, "") : s).toLowerCase().replace(/\s+/g, " ").trim();
    }
    function placeNamed(name) {
        const want = fold(name);
        return places.find(p => fold(p.city) === want || p.others.some(o => fold(o) === want)) || null;
    }
    // What to offer as someone types: cities whose name, or another name, has a word starting so; the biggest first.
    function suggest(query, have) {
        const q = fold(query), had = {};
        (have || []).forEach(c => had[fold(c.city)] = true);
        if (!places.length) return World.searchCities(query, have || []);
        const out = [];
        for (const p of places) {
            if (had[fold(p.city)]) continue;
            const names = [p.city].concat(p.others).map(fold);
            if (q === "" || names.some(n => (" " + n).indexOf(" " + q) >= 0)) out.push(p);
            if (out.length >= 8) break;
        }
        return out;
    }

    function addCity(name, zoneOpt) {
        var clean = String(name || "").trim();
        if (!clean) return;
        // A name the table or the curated few know exactly; anything else cities.py looks for, or refuses.
        var match = placeNamed(clean);
        var low = clean.toLowerCase();
        if (!match) {
            for (var i = 0; i < World.CITIES.length; i++) {
                if (World.CITIES[i].city.toLowerCase() === low) { match = World.CITIES[i]; break; }
            }
        }
        var targetCity = match ? match.city : clean;
        var targetZone = zoneOpt || (match ? match.zone : clean);

        // Avoid duplicates
        for (var k = 0; k < cities.length; k++) {
            if (String(cities[k].city || "").toLowerCase() === targetCity.toLowerCase()) {
                flash(Words.tr("{name} is already listed", { name: cities[k].city }));
                return;
            }
        }

        cityRequest("add", targetCity, targetZone);
    }

    function removeCity(city) {
        const at = cities.findIndex(c => c.city === city);
        removed = at >= 0 ? { city: city, zone: cities[at].zone, at: at } : null;
        cityRequest("remove", city, "");
    }
    property var removed: null           // the city the last remove took out, for Undo
    // Undo puts it back where it was, by its own zone (cities.py restore).
    function undoRemove() {
        const r = noticeUndo;
        if (!r) return;
        dismissNotice();
        cityRequest("restore", r.city, r.zone + "\t" + r.at);
    }
    function moveCity(city, delta) { cityRequest("move", city, String(delta)); }
    // A city dragged to another place in the list (ClockPage): it lands at <to>, the others make room.
    function placeCity(city, to) { cityRequest("place", city, String(to)); }
    signal cityMoved(string city)
    // Every answer from cities.py, saved or refused: the page lets go of a row it was holding in place.
    signal answered(string action)
    property var requests: []
    function cityRequest(action, city, value) {
        // Serialize edits with the 15 second refresh. A late read must never
        // restore an older order or disturb keyboard focus.
        if (action === "load" && requests.some(r => r.action === "load")) return;
        requests.push({ action, city, value });
        nextRequest();
    }
    function nextRequest() {
        if (!requests.length || cityProc.running) return;
        const request = requests.shift();
        const script = decodeURIComponent(Qt.resolvedUrl("cities.py").toString().replace(/^file:\/\//, ""));
        cityProc.action = request.action;
        cityProc.city = request.city;
        cityProc.command = ["python3", script, storePath, JSON.stringify(todayCities),
                            String(localOffset), localZone, request.action, request.city, request.value];
        cityProc.running = true;
    }

    function startTimer(seconds, label) {
        var secs = Math.max(5, Math.round(seconds));
        var cmd = ["takumi", "timer", String(secs), "s"];
        var clean = String(label || "").trim();
        if (clean) cmd.push(clean);
        runAction(cmd, Words.tr("Timer started; it rings in the Core too"));
    }

    // One timer, by the id takumi timer stop takes (the reminder's number, lib/clock.sh remind_json).
    function stopTimer(id) {
        runAction(["takumi", "timer", "stop", String(id)], Words.tr("Timer stopped"));
    }

    function runAction(cmd, okMsg) {
        if (actProc.running) return;
        busy = true;
        actProc.okFallback = okMsg;
        actProc.command = cmd;
        actProc.running = true;
    }

    function formatAtOffset(epochSec, offsetSec, baseOffsetSec) {
        var d = new Date((epochSec + offsetSec) * 1000);
        var h = d.getUTCHours();
        var m = d.getUTCMinutes();
        var s = d.getUTCSeconds();
        var base = new Date((epochSec + baseOffsetSec) * 1000);
        var dDay = Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate());
        var bDay = Date.UTC(base.getUTCFullYear(), base.getUTCMonth(), base.getUTCDate());
        var shift = Math.round((dDay - bDay) / 86400000);

        var pad = function(v) { return v < 10 ? "0" + v : String(v); };
        var hm, ampm = "";
        if (clockFormat === "12") {
            ampm = h >= 12 ? "PM" : "AM";
            var h12 = h % 12; if (h12 === 0) h12 = 12;
            hm = h12 + ":" + pad(m);
        } else {
            hm = pad(h) + ":" + pad(m);
        }

        var dayLabel = shift === 0 ? Words.tr("Today") : (shift > 0 ? Words.tr("Tomorrow") : Words.tr("Yesterday"));
        return {
            hm: hm,
            secs: pad(s),
            ampm: ampm,
            dayShift: shift,
            dayLabel: dayLabel
        };
    }

    function formatUtcOffset(offsetSec) {
        var sign = offsetSec >= 0 ? "+" : "-";
        var abs = Math.abs(offsetSec);
        var hh = Math.floor(abs / 3600);
        var mm = Math.floor((abs % 3600) / 60);
        return "UTC" + sign + hh + (mm > 0 ? (":" + (mm < 10 ? "0" + mm : mm)) : "");
    }

    function formatDateLine(epochSec, offsetSec) {
        // The weekday, day and month as the language writes them (Sky/Dates.js), for the place's own date.
        var d = new Date((epochSec + offsetSec) * 1000);
        var there = new Date(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate(), 12);
        var loc = Words.language ? Qt.locale(Words.language) : Qt.locale();
        return loc.toString(there, Dates.dayMonth(loc.dateFormat(Locale.LongFormat)));
    }

    property Process todayProc: Process {
        command: ["takumi", "clock", "today"]
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = this.text.trim();
                if (!raw) return;
                try {
                    var j = JSON.parse(raw);
                    model.clockFormat = String(j.format).indexOf("12") === 0 ? "12" : "24";
                    model.localZone = j.zone || "";
                    model.localCity = j.city || "Local";
                    model.localOffset = Number(j.offset) || 0;
                    model.todayCities = Array.isArray(j.clocks) ? j.clocks : [];
                    model.weatherLine = j.weather || "";
                    var coming = Array.isArray(j.coming) ? j.coming : [];
                    var timers = [];
                    for (var i = 0; i < coming.length; i++) {
                        if (coming[i] && coming[i].kind === "timer") timers.push(coming[i]);
                    }
                    model.activeTimers = timers;
                    model.cityRequest("load", "", "");
                } catch (e) {}
            }
        }
    }

    property Process cityProc: Process {
        property string action: ""
        property string city: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let result;
                try { result = JSON.parse(this.text); } catch (e) { result = {}; }
                if (!Array.isArray(result.cities)) {
                    model.fail(result.error ? model.said(result.error, { name: result.name || "" }) : model.said("Could not load cities"));
                    model.answered(cityProc.action);
                    return;
                }
                model.cities = result.cities;
                if (Array.isArray(result.places))
                    model.places = result.places.map(p => ({ city: p[0], others: p[1] ? String(p[1]).split(", ") : [],
                                                             country: p[2], zone: p[3], lat: p[4], lon: p[5] }));
                model.homePlace = result.home ? { lat: result.home[0], lon: result.home[1] } : null;
                if (cityProc.action === "move" || cityProc.action === "place") model.cityMoved(cityProc.city);
                if (cityProc.action === "remove") model.flash(model.said("Removed {name}", { name: cityProc.city }), false, model.removed);
                if (cityProc.action === "add" || cityProc.action === "restore") {
                    model.flash(model.said("Added {name}", { name: result.city || cityProc.city }));
                    model.cityAdded(result.city || cityProc.city);
                }
                model.answered(cityProc.action);
            }
        }
        onExited: Qt.callLater(model.nextRequest)
    }

    // A timer started or stopped: its last line said once it ends. One that failed says why and stays.
    property Process actProc: Process {
        property string okFallback: ""
        stdout: StdioCollector { id: actOut }
        stderr: StdioCollector { id: actErr }
        onExited: code => {
            model.busy = false;
            const last = t => String(t || "").trim().split("\n").filter(l => l.trim() !== "").pop() || "";
            const out = last(actOut.text).replace(/^(done|note|wrong|fail)\s+/, ""), err = last(actErr.text);
            if (code !== 0) model.fail(err || out || model.said("That did not work"));
            else if (out) model.flash(out);
            else if (actProc.okFallback) model.flash(actProc.okFallback);
            model.refresh();
        }
    }

    Component.onCompleted: refresh()
}
