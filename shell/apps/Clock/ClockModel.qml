// State bridge between Clock and Takumi's clock/timer system, with unlimited world cities
// persisted in ~/.config/takumi/world-clocks.json (resolved with live DST offsets via zoneinfo).
import QtQuick
import Quickshell
import Quickshell.Io
import "WorldData.js" as World
import "../Look"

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
    property string noticeText: ""
    property bool busy: false

    readonly property string storePath: Quickshell.env("HOME") + "/.config/takumi/world-clocks.json"

    property double nowMs: Date.now()
    readonly property int nowSec: Math.floor(nowMs / 1000)

    property Timer ticker: Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: model.nowMs = Date.now()
    }

    property Timer pollTimer: Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: model.refresh()
    }

    property Timer noticeClear: Timer {
        interval: 3000
        onTriggered: model.noticeText = ""
    }

    // A sentence in the person's language, for the handlers below: Words is not in scope inside a Process's
    // collector, so they say it through the model.
    function said(text, args) { return Words.tr(text, args); }
    function flash(msg) {
        noticeText = msg;
        noticeClear.restart();
    }

    function refresh() {
        if (!todayProc.running) todayProc.running = true;
    }

    function toggleFormat() {
        var next = clockFormat === "24" ? "12" : "24";
        runAction(["takumi", "clock", "format", next], "");
    }

    function addCity(name, zoneOpt) {
        var clean = String(name || "").trim();
        if (!clean) return;
        // Check curated catalog first for instant zone + lat/lon
        var match = null;
        var low = clean.toLowerCase();
        for (var i = 0; i < World.CITIES.length; i++) {
            var c = World.CITIES[i];
            if (c.city.toLowerCase() === low) { match = c; break; }
        }
        if (!match) {
            for (var j = 0; j < World.CITIES.length; j++) {
                if (World.CITIES[j].city.toLowerCase().indexOf(low) >= 0) { match = World.CITIES[j]; break; }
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

    function removeCity(city) { cityRequest("remove", city, ""); }
    function moveCity(city, delta) { cityRequest("move", city, String(delta)); }
    signal cityMoved(string city)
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
        runAction(cmd, "Timer started (runs in Core too)");
    }

    function stopTimers() {
        runAction(["takumi", "timer", "stop"], "Timers stopped");
    }

    function runAction(cmd, okMsg) {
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

        var dayLabel = shift === 0 ? "Today" : (shift > 0 ? "Tomorrow" : "Yesterday");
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
        var d = new Date((epochSec + offsetSec) * 1000);
        var days = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
        var months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
        return days[d.getUTCDay()] + ", " + d.getUTCDate() + " " + months[d.getUTCMonth()];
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
                    model.flash(result.error || model.said("Could not load cities"));
                    return;
                }
                model.cities = result.cities;
                model.homePlace = result.home ? { lat: result.home[0], lon: result.home[1] } : null;
                if (cityProc.action === "move") model.cityMoved(cityProc.city);
                if (cityProc.action === "remove") model.flash(model.said("Removed {name}", { name: cityProc.city }));
                if (cityProc.action === "add") model.flash(model.said("Added {name}", { name: result.city || cityProc.city }));
            }
        }
        onExited: Qt.callLater(model.nextRequest)
    }

    property Process actProc: Process {
        property string okFallback: ""
        stdout: StdioCollector {
            onStreamFinished: {
                model.busy = false;
                var out = this.text.trim().split("\n").pop() || "";
                if (out) model.flash(out.replace(/^(done|note|wrong|fail)\s+/, ""));
                else if (actProc.okFallback) model.flash(actProc.okFallback);
                model.refresh();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                var err = this.text.trim();
                if (err) model.flash(err.split("\n")[0]);
            }
        }
    }

    Component.onCompleted: refresh()
}
