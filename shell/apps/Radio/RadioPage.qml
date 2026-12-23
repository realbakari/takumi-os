// Radio's one page. One sentence in the window's bar, beside the name (said()). Then what is on air: the station,
// where it is and how far, whether it is day or night there, what it says is on, the sound as it comes out and the
// stream as it arrives; beside it the world, a line from here to where the stations listed broadcast from, the
// playing one in the accent, night where it is night now. Across the page the tuner: every station listed on one
// scale of distance from here (Tuner.qml). Under it two lists: yours (kept, then heard lately) and the directory's
// (the most listened to near here, or what was searched for), with a line to type on. A narrow window drops the
// world and puts the lists together. Every mark is a reading (RadioModel.qml). See docs/radio.md.
import QtQuick
import "../Look"
import "../Parts"
import "../Look/Sun.js" as Sun

Item {
    id: page
    property var store: null
    readonly property bool wide: width >= Sizes.stackBelow
    // The daily total in a saved station belongs to the day it was saved.
    // Use the search result first, then the nearby directory. Keep the saved stream.
    function currentStation(s) {
        if (!s) return null;
        const live = store.found.find(x => x.id === s.id) || store.near.find(x => x.id === s.id);
        return Object.assign({}, s, { listeners: live?.listeners ?? 0 });
    }
    readonly property var station: store ? currentStation(store.station) : null
    readonly property var now: store ? store.now : ({ playing: false })

    function find() { input.forceActiveFocus(); input.selectAll(); }
    function clearSearch() { input.clear(); input.forceActiveFocus(); }
    readonly property bool compact: !wide && height < Sizes.row * 17
    function km(a, b) {
        const r = Math.PI / 180, dLat = (b.lat - a.lat) * r, dLon = (b.lon - a.lon) * r;
        const h = Math.sin(dLat / 2) ** 2 + Math.cos(a.lat * r) * Math.cos(b.lat * r) * Math.sin(dLon / 2) ** 2;
        return Math.round(12742 * Math.asin(Math.min(1, Math.sqrt(h))));
    }
    function thousands(n) { return Words.count(n); }
    // Day or night where the station is, from where the sun stands now.
    function sky(s) {
        if (!s || s.lat === null || s.lat === undefined) return "";
        const h = Sun.sunHeight(s.lat, s.lon, Sun.subsolarPoint(Date.now() / 1000));
        return h > 0 ? Words.tr("day there") : h > -0.1 ? Words.tr("dusk there") : Words.tr("night there");
    }
    // The distance alone, short, for a list's row.
    function shortWay(s) {
        if (!s || !store || !store.here || s.lat === null || s.lat === undefined) return "";
        const d = km(store.here, s);
        return d < 50 ? Words.tr("near") : thousands(d) + " km";
    }
    // What a station plays, in words: the directory's tags also say how the sound is sent (hls, aac, 128 kbps),
    // which is nobody's reason to listen.
    function kinds(tags) {
        return (tags || []).map(t => t.trim()).filter(t => t !== ""
            && !/^(hls|m3u8?|pls|aac\+?|aacp|he-?aac|mp3|mpeg|ogg|opus|vorbis|flac|dash|icecast|shoutcast|stream(ing)?|live ?stream|hd|hq|stereo|mono|\d+ ?(k|kbps|kbit\/s|kb|khz))$/i.test(t));
    }
    function far(s) {
        if (!s || !store.here || s.lat === null || s.lat === undefined) return "";
        const d = km(store.here, s);
        return d < 50 ? Words.tr("near here") : Words.tr("{n} km from here", { n: thousands(d) });
    }
    function said() {
        if (!store) return "";
        if (store.failedStation !== "") return Words.tr("{station} did not start", { station: store.failedName || Words.tr("The station") });
        if (page.station) {
            const parts = [Words.tr("{station} from {place}", { station: page.station.name, place: page.station.place || Words.tr("somewhere unsaid") })];
            const d = far(page.station), k = sky(page.station);
            if (d !== "") parts.push(k !== "" ? Words.tr("{far}, {sky}", { far: d, sky: k }) : d);
            if (now.paused) parts.push(Words.tr("paused"));
            return parts.join(" · ");
        }
        if (store.words !== "") return store.asking ? Words.tr("Looking for “{w}”", { w: store.words })
            : store.failed ? Words.tr("Could not reach the station directory")
            : store.found.length === 0 ? Words.tr("No station for “{w}”", { w: store.words })
            : Words.n(store.found.length, "{n} station for “{w}”", "{n} stations for “{w}”").replace("{w}", store.words);
        return store.near.length ? Words.n(store.near.length, "Nothing is playing · {n} station most listened to near here", "Nothing is playing · {n} stations most listened to near here")
                                 : Words.tr("Nothing is playing");
    }
    // Your stations: kept, then heard lately. The directory's: what was searched for, or near here.
    readonly property var mine: {
        if (!store) return [];
        const out = [], seen = {};
        for (const s of store.kept) if (!seen[s.id]) { seen[s.id] = 1; out.push({ s: currentStation(s), part: "kept" }); }
        for (const s of store.heard.slice(0, Sizes.heardShown)) if (!seen[s.id]) { seen[s.id] = 1; out.push({ s: currentStation(s), part: "heard" }); }
        return out;
    }
    readonly property var theirs: store ? (store.words !== "" ? store.found : store.near).map(s => ({ s: s, part: store.words !== "" ? "found" : "near" })) : []
    // Narrow, one list: yours, then the directory's, each station once. Searching, only what was found.
    readonly property var rows: {
        if (!store) return [];
        if (store.words !== "") return theirs;
        const seen = {};
        for (const r of mine) seen[r.s.id] = 1;
        return mine.concat(theirs.filter(r => !seen[r.s.id]));
    }
    // With nothing playing, the station to start again with: the last heard, or else the first kept.
    readonly property var again: !store || page.station ? null : (store.heard.length ? store.heard[0] : store.kept.length ? store.kept[0] : null)
    readonly property var keptIds: {
        const o = {};
        if (store) for (const s of store.kept) o[s.id] = true;
        return o;
    }
    // How loud the last two seconds came out, in decibels.
    readonly property string loud: {
        const b = store ? store.beat : 0, p = store ? store.peaks.slice(-40) : [];
        if (!store || !store.playing || p.length < 10) return "";
        const m = p.reduce((a, v) => a + v, 0) / p.length;
        return m <= 0.0001 ? Words.tr("silent") : Math.round(20 * Math.log(m) / Math.LN10) + " dB";
    }
    // The same, the figure alone, for the reading that dims its unit.
    readonly property string loudValue: loud.replace(/ dB$/, "")
    // The map's places: the countries of the stations shown, with how many; the playing one lit.
    readonly property var spots: {
        const by = {}, out = [];
        for (const r of (page.wide ? theirs.concat(mine) : rows)) {
            const s = r.s;
            if (s.lat === null || s.lat === undefined) continue;
            const key = s.cc || s.place;
            if (!by[key]) { by[key] = { lat: s.lat, lon: s.lon, label: (s.place || "").replace(/^.*, /, ""), count: 0, lit: false }; out.push(by[key]); }
            by[key].count++;
        }
        if (page.station && page.station.lat !== null && page.station.lat !== undefined) {
            const key = page.station.cc || page.station.place;
            if (by[key]) by[key].lit = true;
            else out.push({ lat: page.station.lat, lon: page.station.lon, label: (page.station.place || "").replace(/^.*, /, ""), count: 1, lit: true });
            for (const o of out) if (o.lit) o.label = page.station.name;
        }
        return out;
    }

    component Head: Label { micro: true; dim: Style.textMicro }
    component Note: Label { font.pixelSize: Style.caption; dim: Style.textFaint; wrapMode: Text.WordWrap }
    component Verb: Pressable {
        id: verb
        property string words: ""
        property bool lit: false
        width: Math.min(page.width, verbWords.implicitWidth + Style.stepGroup * 2)
        height: Sizes.verb
        radius: Math.min(height / 2, Style.buttonRadius)
        raised: true
        selected: lit
        accessibleName: words
        activeFocusOnTab: true
        FocusRing {}
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) clicked(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) clicked(); }
        Label { id: verbWords; width: Math.min(implicitWidth, parent.width - Style.stepGroup * 2); anchors.centerIn: parent; text: verb.words; font.pixelSize: Style.caption; color: verb.lit ? Theme.accentText : Theme.foreground }
    }
    // A reading: its name over it, the value in full ink and its unit dimmer, as every reading in Takumi.
    component Reading: Column {
        id: reading
        property string over: ""
        property string words: ""
        property string unit: ""
        spacing: Style.stepHair
        visible: words !== ""
        Head { text: reading.over }
        Row {
            spacing: Style.stepTight
            Roll { id: readingValue; text: reading.words; pixelSize: Style.subtitle; weight: Font.Medium; family: Style.monoFamily }
            Label {
                visible: reading.unit !== ""
                anchors.bottom: readingValue.bottom
                text: reading.unit
                font.pixelSize: Style.micro
                font.family: Style.monoFamily
                font.weight: Font.Normal
                dim: Style.textDim
            }
        }
    }

    // A list of stations, scrolled with the wheel, a heading over each part.
    component StationList: Item {
        id: list
        property var entries: []
        property bool heads: true
        property string empty: ""
        property bool again: false       // the empty line is a failure that asking again may mend
        property string next: ""         // with nothing in it, the one thing to do next, as a button
        signal nextPressed()
        clip: true
        readonly property int reach: Style.stepItem + Style.focusGap   // a row's light, and its focus ring, past the words' edge
        property real offset: 0
        readonly property real most: Math.max(0, listColumn.height + Sizes.pad - height)
        property string picked: ""
        readonly property int position: picked ? entries.findIndex(e => e.s.id === picked) : -1
        activeFocusOnTab: activeFocus || entries.length > 0
        onMostChanged: offset = Math.min(offset, most)
        onEntriesChanged: {
            if (!entries.some(e => e.s.id === picked)) picked = "";
            if (!picked) offset = 0;
        }
        onActiveFocusChanged: {
            if (!activeFocus || !entries.length) return;
            if (position < 0) {
                const current = page.station && entries.find(e => e.s.id === page.station.id);
                picked = (current || entries[0]).s.id;
            }
            reveal();
        }
        function move(by) {
            if (!entries.length) return;
            const i = position < 0 ? (by > 0 ? 0 : entries.length - 1) : Math.min(entries.length - 1, Math.max(0, position + by));
            picked = entries[i].s.id;
            reveal();
        }
        function reveal() {
            const row = position >= 0 ? stations.itemAt(position) : null;
            if (!row) return;
            if (row.y - Style.fadeEdge < offset) offset = Math.max(0, row.y - Style.fadeEdge);
            else if (row.y + row.height + Style.fadeEdge > offset + height) offset = Math.min(most, row.y + row.height + Style.fadeEdge - height);
        }
        function focusRetry() { retryButton.forceActiveFocus(); }
        function activate() {
            if (position < 0) return;
            if (page.station && picked === page.station.id) page.store.act(["pause"]);
            else page.store.play(picked);
        }
        Keys.onUpPressed: move(-1)
        Keys.onDownPressed: move(1)
        Keys.onReturnPressed: event => { if (!event.isAutoRepeat) activate(); }
        Keys.onEnterPressed: event => { if (!event.isAutoRepeat) activate(); }
        Keys.onEscapePressed: page.clearSearch()
        Travel { at: list.offset; room: list.most; onMoved: to => list.offset = to }
        Fades { view: list; above: list.offset; below: list.most - list.offset }
        Column {
            visible: list.entries.length === 0 && list.empty !== ""
            x: list.reach
            width: parent.width - list.reach * 2
            spacing: Style.stepItem
            Note { width: parent.width; text: list.empty }
            Verb { id: retryButton; visible: list.again; words: Words.tr("Try again"); onClicked: page.store.retry() }
            Verb { visible: !list.again && list.next !== ""; words: list.next; onClicked: list.nextPressed() }
        }
        Column {
            id: listColumn
            onPositioningComplete: if (list.activeFocus && list.picked) list.reveal()
            y: -list.offset
            width: parent.width
            Repeater {
                id: stations
                model: list.entries
                Column {
                    id: entry
                    required property var modelData
                    required property int index
                    readonly property var s: modelData.s
                    readonly property bool first: index === 0 || list.entries[index - 1].part !== modelData.part
                    readonly property bool on: page.station !== null && page.station.id === s.id
                    width: listColumn.width
                    Head {
                        visible: list.heads && entry.first
                        x: list.reach
                        topPadding: entry.index === 0 ? 0 : Style.stepBlock
                        bottomPadding: Style.stepTight
                        text: entry.modelData.part === "kept" ? Words.tr("Kept") : entry.modelData.part === "heard" ? Words.tr("Heard lately")
                            : entry.modelData.part === "found" ? Words.tr("Found")
                            : page.store.country !== "" ? Words.tr("Most listened to near here") : Words.tr("Most listened to in the world")
                    }
                    // Inset by the focus ring's gap, so the list's clip leaves the ring whole.
                    Pressable {   // keys: Up and Down, then Enter
                        x: Style.focusGap
                        width: parent.width - Style.focusGap * 2
                        height: Sizes.row
                        radius: Style.rowRadius
                        selected: entry.on
                        accessibleName: entry.s.name
                        onClicked: { list.picked = entry.s.id; list.forceActiveFocus(); list.activate(); }
                        FocusRing { shown: list.activeFocus && list.picked === entry.s.id }
                        // Before its name, only when there is something to say: the one playing, or (a ring) the one starting.
                        Rectangle {
                            id: mark
                            readonly property bool starting: page.store.starting === entry.s.id
                            visible: entry.on || starting
                            x: Style.stepItem
                            anchors.verticalCenter: stationName.verticalCenter
                            width: Sizes.dot; height: Sizes.dot; radius: Sizes.dot / 2
                            color: entry.on ? Theme.accent : "transparent"
                            border.width: entry.on ? 0 : Style.hairline
                            border.color: Theme.accent
                        }
                        Label {
                            id: stationName
                            anchors {
                                left: parent.left; leftMargin: Style.stepItem + (mark.visible ? Sizes.dot + Style.stepSnug : 0)
                                right: distance.left; rightMargin: Style.stepGroup
                                top: parent.top; topMargin: Math.round((Sizes.row - implicitHeight - stationWhat.implicitHeight) / 2)
                            }
                            text: entry.s.name
                            font.pixelSize: Style.body
                            font.weight: Font.Medium
                            color: entry.on ? Theme.accentText : Theme.foreground
                            elide: Text.ElideRight
                        }
                        Label {
                            id: stationWhat
                            anchors { left: parent.left; leftMargin: Style.stepItem; right: stationName.right; top: stationName.bottom }
                            text: [entry.s.place, page.kinds(entry.s.tags).slice(0, 3).join(", ")].filter(t => t !== "").join(" · ")
                            font.pixelSize: Style.caption
                            dim: Style.textFaint
                            elide: Text.ElideRight
                        }
                        // How far, and how much was played today: the same two readings as the tuner's.
                        Label {
                            id: distance
                            anchors { right: parent.right; rightMargin: Style.stepItem; baseline: stationName.baseline }
                            width: Math.max(implicitWidth, listeners.visible ? listeners.implicitWidth : 0)
                            horizontalAlignment: Text.AlignRight
                            text: page.shortWay(entry.s)
                            font.pixelSize: Style.caption
                            font.family: Style.monoFamily
                            dim: Style.textDim
                        }
                        Label {
                            id: listeners
                            anchors { right: distance.right; top: distance.bottom }
                            visible: entry.s.listeners > 0
                            text: Words.tr("{n} today", { n: page.thousands(entry.s.listeners) })
                            font.pixelSize: Style.micro
                            font.family: Style.monoFamily
                            dim: Style.textFaint
                        }
                    }
                }
            }
        }
    }

    // --- What is on air ---
    // Wide, it stands as tall as the world beside it, and the sound takes what the words leave.
    Item {
        id: air
        anchors { left: parent.left; top: parent.top }
        width: page.wide ? Math.round((page.width - Style.stepRegionWide) * Sizes.airShare) : page.width
        readonly property real words: airTop.height + (airFoot.height > 0 ? airFoot.height + Style.stepGroup * 2 : 0)
        // While nothing can be heard (no output, or muted) the level would be a flat line: it takes no room then.
        readonly property real sound: page.station === null || (now.quiet ?? "") !== "" ? 0
                                    : page.wide ? Math.max(Sizes.level, Math.min(Sizes.levelMost, world.height - words)) : Sizes.level
        height: words + sound

        Column {
            id: airTop
            width: parent.width
            spacing: Style.stepGroup

            Head { text: !page.station ? Words.tr("Off air") : now.paused ? Words.tr("Paused") : now.buffering || now.codec === "" ? Words.tr("Tuning in") : Words.tr("On air") }
            Column {
                width: parent.width
                spacing: Style.stepHair
                // The station, large. Off air there is no name to make large: the heading above says so, and
                // the line under it says what to do.
                Label {
                    visible: page.station !== null
                    width: parent.width
                    text: page.station ? page.station.name : ""
                    font.pixelSize: Style.display
                    tracked: false; font.letterSpacing: Style.display * Style.headingTracking
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Label {
                    width: parent.width
                    font.pixelSize: Style.body
                    dim: Style.textDim
                    elide: Text.ElideNone
                    wrapMode: Text.WordWrap
                    text: page.station ? [page.station.place, page.far(page.station), page.sky(page.station)].filter(t => t !== "").join(" · ")
                                         + (page.station.placed === "country" ? Words.tr(" (its country’s middle)") : "")
                                       : Words.tr("It keeps playing with this window closed, and its volume is in the Audio Deck.")
                }
            }
            // On air but heard nowhere: no speakers or headphones to play on, or Radio muted in the Audio Deck. Said
            // in amber, since it waits on you, with the way to the Deck (takumi radio now, quiet).
            Label {
                id: quietLine
                visible: page.station !== null && (now.quiet ?? "") !== ""
                width: parent.width
                // The Deck's name is kept on one line.
                text: (now.quiet === "nowhere" ? Words.tr("Nothing can be heard: this computer has no speakers or headphones to play on")
                    : Words.tr("Nothing can be heard: Radio is muted in the Audio Deck")).replace("Audio Deck", "Audio\u00a0Deck")
                color: Theme.waitingText
                wrapMode: Text.WordWrap
            }
            Verb {
                visible: quietLine.visible
                words: Words.tr("Open the Audio Deck")
                onClicked: page.store.openDeck()
            }
            // A station asked for that never started: said here, by its name, in red, with the way to try again.
            Label {
                id: failedLine
                visible: page.store !== null && page.store.failedStation !== ""
                width: parent.width
                text: page.store ? Words.tr("{station} did not start", { station: page.store.failedName || Words.tr("The station") }) : ""
                color: Theme.dangerText
                wrapMode: Text.WordWrap
                elide: Text.ElideNone
            }
            Verb {
                visible: failedLine.visible
                words: Words.tr("Try again")
                onClicked: page.store.play(page.store.failedStation)
            }
            // Off air, the station you last listened to, one press away.
            Verb {
                visible: page.again !== null && !failedLine.visible
                words: page.again ? Words.tr("Play {station}", { station: page.again.name }) : ""
                onClicked: page.store.play(page.again.id)
            }
            // What the station says is on, when it says.
            Column {
                visible: page.station !== null && now.title !== undefined && now.title !== ""
                width: parent.width
                spacing: Style.stepHair
                Head { text: Words.tr("Now") }
                Label { width: parent.width; text: now.title ?? ""; font.pixelSize: Style.subtitle; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
            }
        }
        // The sound as it comes out.
        Level { visible: air.sound > 0; y: airTop.height + Style.stepGroup; width: parent.width; height: air.sound; store: page.store }
        Column {
            id: airFoot
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: Style.stepGroup
            // The stream as it arrives, and the sound as it leaves.
            Flow {
                visible: page.station !== null && !page.compact
                width: parent.width
                spacing: Style.stepRegion
                Reading { over: Words.tr("Arriving"); words: now.bitrate > 0 ? String(now.bitrate) : ""; unit: "kbit/s" }
                Reading { over: Words.tr("Format"); words: (now.codec ?? "").toUpperCase() }
                Reading { over: Words.tr("Level"); words: now.paused ? "" : page.loudValue; unit: page.loudValue === "" || page.loudValue === Words.tr("silent") ? "" : "dB" }
                Reading { over: Words.tr("Played today"); words: page.station && page.station.listeners > 0 ? page.thousands(page.station.listeners) : "" }
            }
            Row {
                visible: page.station !== null
                spacing: Style.stepItem
                Verb { words: now.paused ? Words.tr("Play") : Words.tr("Pause"); onClicked: page.store.act(["pause"]) }
                Verb { words: Words.tr("Stop"); onClicked: page.store.act(["stop"]) }
                Verb { words: page.store && page.store.isKept ? Words.tr("Stop keeping") : Words.tr("Keep")
                       onClicked: page.store.act(page.store.isKept ? ["keep", page.station.id, "--forget"] : ["keep", page.station.id]) }
            }
            Note {
                width: parent.width
                visible: text !== ""
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
                text: [page.station ? page.kinds(page.station.tags).join(", ") : "", page.station ? page.station.home.replace(/^https?:\/\//, "").replace(/\/$/, "") : ""].filter(t => t !== "").join(" · ")
            }
        }
    }

    // --- The world, beside it ---
    WorldMap {
        id: world
        visible: page.wide
        anchors { right: parent.right; top: air.top }
        width: page.width - air.width - Style.stepRegionWide
        height: Math.max(Sizes.mapMin, Math.min(Sizes.mapMax, Math.round(width * shape), page.height * Sizes.mapShare))
        here: page.store ? page.store.here : null
        spots: page.spots
        picking: page.station !== null
    }

    // --- The tuner, across ---
    // Its scale's line and words start at the column's edge: the dial's own margin, kept for the marks'
    // round ends, lies outside it. With no station placed on it yet it is not drawn: a scale of nothing.
    Tuner {
        id: tune
        anchors { left: parent.left; leftMargin: -tune.pad; right: parent.right; rightMargin: -tune.pad }
        y: air.y + Math.max(air.height, page.wide ? world.height : 0) + (visible ? Style.stepRegion : 0)
        visible: marks.length > 0 && (!page.compact || !page.station)
        height: visible ? Sizes.tuner : 0
        here: page.store ? page.store.here : null
        stations: page.wide ? page.theirs.concat(page.mine).map(r => r.s) : page.rows.map(r => r.s)
        keptIds: page.keptIds
        playingId: page.station ? page.station.id : ""
        onPicked: id => page.store.play(id)
    }

    // --- The lists ---
    StationList {
        id: yours
        visible: page.wide
        anchors { left: parent.left; leftMargin: -reach; top: tune.bottom; topMargin: Style.stepRegion; bottom: parent.bottom }
        width: air.width + reach * 2
        entries: page.mine
        // Empty, it says what will gather here and offers the next step: the station most listened to near here.
        readonly property var first: page.store && page.store.near.length ? page.store.near[0] : null
        empty: Words.tr("Stations you keep gather here, and the last few you heard. Press Keep while one plays.")
        next: first && !page.station ? Words.tr("Play {station}", { station: first.name }) : ""
        onNextPressed: if (first) page.store.play(first.id)
    }
    Item {
        id: directory
        anchors { right: parent.right; top: tune.bottom; topMargin: Style.stepRegion; bottom: parent.bottom }
        width: page.wide ? world.width : page.width

        // The line to type on.
        FindBox {
            id: input
            width: parent.width
            most: 80
            hint: Words.tr("A station, a genre or a place")
            named: Words.tr("Find a station, genre or place")
            onAccepted: { results.offset = 0; page.store.search(text); }
            onTextChanged: if (text === "") { results.offset = 0; page.store.search(""); }
            Keys.onDownPressed: {
                if (results.entries.length) results.forceActiveFocus();
                else if (results.again) results.focusRetry();
            }
            Keys.onEscapePressed: { text = ""; focus = false; }
        }
        StationList {
            id: results
            anchors { left: parent.left; leftMargin: -reach; right: parent.right; rightMargin: -reach; top: input.bottom; topMargin: Style.stepGroup; bottom: parent.bottom }
            entries: page.wide ? page.theirs : page.rows
            heads: page.store !== null && (page.store.words === "" || !page.wide)
            empty: !page.store ? ""
                 : page.store.asking ? Words.tr("Asking the station directory")
                 : page.store.failed ? Words.tr("Could not reach the station directory. Check the connection, then try again.")
                 : page.store.words !== "" ? Words.tr("No station is called that or plays it. Try a genre, like jazz, or a city.") : Words.tr("No stations nearby. Search for a genre or a city.")
            again: page.store !== null && page.store.failed && !page.store.asking
        }
    }
}
