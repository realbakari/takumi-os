// State bridge between Clock and Takumi's clock/timer system, with unlimited world cities
// persisted in ~/.config/takumi/world-clocks.json (resolved with live DST offsets via zoneinfo).
import QtQuick
import Quickshell
import Quickshell.Io
import "WorldData.js" as World

QtObject {
    id: model

    property string clockFormat: "24"
    property string localZone: ""
    property string localCity: "Local"
    property int localOffset: 0          // seconds east of UTC
    property var cities: []              // [{ city, zone, offset, diff, lat, lon }]
    property var homePlace: null         // { lat, lon } of the time zone's own city, from tzdata's zone.tab
    property var todayCities: []         // the <=3 cities synced with Core Today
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
            if (c.city.toLowerCase() === low || (zoneOpt && c.zone === zoneOpt)) { match = c; break; }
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
                flash(targetCity + " is already listed");
                return;
            }
        }

        // Resolve live DST offset via python3 zoneinfo and persist to world-clocks.json
        addProc.command = [
            "python3", "-c",
            "import json, os, sys, datetime; from zoneinfo import ZoneInfo\n" +
            "p, city, z, base_off = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])\n" +
            "try:\n" +
            "    tz = ZoneInfo(z)\n" +
            "except Exception:\n" +
            "    sys.stderr.write('Unknown time zone: ' + z + '\\n'); sys.exit(1)\n" +
            "off = int(datetime.datetime.now(tz).utcoffset().total_seconds())\n" +
            "data = []\n" +
            "if os.path.exists(p):\n" +
            "    try: data = json.load(open(p))\n" +
            "    except Exception: data = []\n" +
            "if not any(x.get('city','').lower() == city.lower() for x in data):\n" +
            "    data.append({'city': city, 'zone': z})\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "json.dump(data, open(p, 'w'), indent=2)\n" +
            "print(json.dumps({'city': city, 'zone': z, 'offset': off}))\n",
            storePath, targetCity, targetZone, String(localOffset)
        ];
        addProc.running = true;
    }

    function removeCity(name) {
        var clean = String(name || "").trim();
        if (!clean) return;
        rmProc.targetName = clean;
        rmProc.command = [
            "python3", "-c",
            "import json, os, sys\n" +
            "p, city = sys.argv[1], sys.argv[2].lower()\n" +
            "data = []\n" +
            "if os.path.exists(p):\n" +
            "    try: data = json.load(open(p))\n" +
            "    except Exception: data = []\n" +
            "data = [x for x in data if x.get('city','').lower() != city]\n" +
            "os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "json.dump(data, open(p, 'w'), indent=2)\n",
            storePath, clean
        ];
        rmProc.running = true;
    }

    function loadCitiesWithOffsets() {
        if (loadProc.running) return;
        var seedJson = JSON.stringify(todayCities || []);
        loadProc.command = [
            "python3", "-c",
            "import json, os, re, sys, datetime; from zoneinfo import ZoneInfo\n" +
            "p, seed_raw, base_off, home = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4]\n" +
            // Where a zone's city is, from tzdata's own table: +DDMM+DDDMM or +DDMMSS+DDDMMSS (ISO 6709)
            "where = {}\n" +
            "def deg(t, n): return (-1 if t[0] == '-' else 1) * (int(t[1:1+n]) + int(t[1+n:3+n]) / 60 + int(t[3+n:] or 0) / 3600)\n" +
            "try:\n" +
            "    for line in open(os.path.join(os.environ.get('TAKUMI_ZONEINFO', '/usr/share/zoneinfo'), 'zone.tab')):\n" +
            "        f = line.rstrip('\\n').split('\\t')\n" +
            "        m = len(f) > 2 and re.match(r'([+-]\\d+)([+-]\\d+)$', f[1])\n" +
            "        if m: where[f[2]] = (round(deg(m.group(1), 2), 2), round(deg(m.group(2), 3), 2))\n" +
            "except OSError: pass\n" +
            "if not os.path.exists(p):\n" +
            "    seed = [{'city': x['city'], 'zone': x['zone']} for x in json.loads(seed_raw) if x.get('city') and x.get('zone')]\n" +
            "    os.makedirs(os.path.dirname(p), exist_ok=True)\n" +
            "    json.dump(seed, open(p, 'w'), indent=2)\n" +
            "try: items = json.load(open(p))\n" +
            "except Exception: items = []\n" +
            "out = []\n" +
            "for x in items:\n" +
            "    c, z = x.get('city',''), x.get('zone','')\n" +
            "    if not c or not z: continue\n" +
            "    try: off = int(datetime.datetime.now(ZoneInfo(z)).utcoffset().total_seconds())\n" +
            "    except Exception: continue\n" +
            "    d = off - base_off\n" +
            "    sign = '+' if d >= 0 else '\u2212'\n" +
            "    ad = abs(d); hh = ad // 3600; mm = (ad % 3600) // 60\n" +
            "    diff = 'Same time' if d == 0 else (f'{sign}{hh} h' if mm == 0 else f'{sign}{hh} h {mm} min')\n" +
            "    row = {'city': c, 'zone': z, 'offset': off, 'diff': diff}\n" +
            "    if z in where: row['lat'], row['lon'] = where[z]\n" +
            "    out.append(row)\n" +
            "print(json.dumps({'cities': out, 'home': where.get(home)}))\n",
            storePath, seedJson, String(localOffset), localZone
        ];
        loadProc.running = true;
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
                    model.loadCitiesWithOffsets();
                } catch (e) {}
            }
        }
    }

    property Process loadProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = this.text.trim();
                if (!raw) return;
                try {
                    var got = JSON.parse(raw);
                    if (Array.isArray(got.cities)) model.cities = got.cities;
                    model.homePlace = Array.isArray(got.home) ? { lat: got.home[0], lon: got.home[1] } : null;
                } catch (e) {}
            }
        }
    }

    property Process addProc: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                var raw = this.text.trim();
                if (!raw) return;
                try {
                    var added = JSON.parse(raw);
                    model.flash("Added " + added.city);
                    model.loadCitiesWithOffsets();
                } catch (e) {}
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                var err = this.text.trim();
                if (err) model.flash(err.split("\n")[0]);
            }
        }
    }

    property Process rmProc: Process {
        property string targetName: ""
        onExited: {
            model.flash("Removed " + rmProc.targetName);
            model.loadCitiesWithOffsets();
        }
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
