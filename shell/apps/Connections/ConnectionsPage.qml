// Connections' one page. Its name, the picture in a sentence (sentence), when it was read and Hold are in the
// window's bar (connections.qml); the page starts with the map, in its column like everything else; then the counts
// (the world, this network, this computer, listening) and how the number has gone over five minutes; then
// the programs, the busiest first, beside what is listening and what has changed since the window opened.
// Pressing a program picks it: its lines turn to the accent on the map and its connections are listed under
// it. Up and Down move the pick, Space holds the picture still, Escape lets the pick go and then closes.
// Each column scrolls on its own.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"

Item {
    id: page
    property var store: null
    signal closeRequested()

    readonly property bool ready: store !== null && store.loaded && (!store.failed || store.readAt !== "")
    readonly property bool beside: width >= Sizes.sideAbove
    focus: true

    function pick(name) { following = false; page.forceActiveFocus(); store.chosen = store.chosen === name ? "\n" : name; }
    property bool following: false
    function move(by) {
        const list = store.matches;
        if (list.length === 0) return;
        following = true;
        const at = list.findIndex(p => p.name === store.chosen);
        store.chosen = list[Math.max(0, Math.min(list.length - 1, at < 0 ? (by > 0 ? 0 : list.length - 1) : at + by))].name;
    }
    // Wait for expanded entries to settle before revealing a keyboard pick.
    function reveal() {
        if (!ready || !following) return;
        const i = store.matches.findIndex(p => p.name === store.chosen);
        const row = i < 0 ? null : entries.itemAt(i);
        if (!row) return;
        if (row.y < ledger.offset || row.y + Sizes.rowHeight > ledger.offset + ledger.height)
            ledger.offset = Math.min(ledger.room, row.y);
    }
    // What the window's bar says beside the name
    readonly property string sentence: !store || !store.loaded ? "" : store.failed && store.readAt === "" ? Words.tr("This computer’s sockets could not be read")
        : store.failed ? Words.tr("Not read again since {time}", { time: store.readMinute }) + " · " + said() : said()
    function said() {
        const n = store.links.length;
        const count = Words.n(n, "{n} connection", "{n} connections");
        if (!beside) return count;
        if (n === 0) return Words.tr("Nothing is connected right now");
        const c = store.spots.length;
        return count + " · " + Words.n(store.programs.length, "{n} program", "{n} programs")
             + (c > 0 ? " · " + Words.n(c, "{n} country", "{n} countries") : "");
    }
    Keys.onPressed: event => {
        if (event.matches(StandardKey.Find)) {
            search.forceActiveFocus();
            search.selectAll();
            event.accepted = true;
        }
        else if (event.key === Qt.Key_Escape && (search.activeFocus || search.text.length)) {
            search.clear();
            page.forceActiveFocus();
            event.accepted = true;
        }
        else if (event.key === Qt.Key_Escape) { if (store.chosen !== "\n") store.chosen = "\n"; else page.closeRequested(); event.accepted = true; }
        else if (event.key === Qt.Key_Space) { if (!event.isAutoRepeat) store.held = !store.held; event.accepted = true; }
        else if (event.key === Qt.Key_Down) { page.move(1); event.accepted = true; }
        else if (event.key === Qt.Key_Up) { page.move(-1); event.accepted = true; }
    }

    // A count with its name over it.
    component Readout: Column {
        property string name: ""
        property int count: 0
        property bool quiet: false
        width: Math.min(Sizes.readout, counts.width / counts.columns)
        spacing: Style.stepHair
        Label { micro: true; text: parent.name; width: parent.width; elide: Text.ElideRight }
        Roll {
            text: String(parent.count)
            color: Theme.withAlpha(Theme.foreground, parent.quiet || parent.count === 0 ? Style.textFaint : 1)
            pixelSize: Style.display
            weight: Font.DemiBold
        }
    }
    // One line in the fixed-width face: an address, a port, a time.
    component Fixed: Text {
        color: Theme.withAlpha(Theme.foreground, Style.textDim)
        font.family: Style.monoFamily
        font.pixelSize: Style.caption
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }

    Item {
        id: frame
        anchors { fill: parent; margins: Sizes.pad; bottomMargin: 0 }   // the lists run to the window's edge
        // The counts take two rows in a narrow frame, one in a wide one. Worked out from the frame's width, not
        // read back from the counts: they hang under the map, so moving them is part of setting the map's height,
        // and a height that read theirs would be asked for again while it is being set (a binding loop).
        readonly property int countRows: width < Sizes.readout * 4 ? 2 : 1

        // --- The map ---
        WorldMap {
            id: map
            anchors.top: parent.top
            anchors.left: parent.left; anchors.right: parent.right   // in the column: its edges are the page's edges
            readonly property real room: Math.min(Math.round(frame.width * map.shape), Math.round(page.height * Sizes.mapShare), page.height - Sizes.readouts * frame.countRows - Sizes.pad * 2 - Sizes.rowHeight * 5)
            visible: room >= Sizes.mapLeast
            height: visible ? room : 0
            here: page.ready ? page.store.here : null
            picking: page.ready && page.store.chosen !== "\n"
            spots: !page.ready ? [] : page.store.spots.map(s => ({ lat: s.lat, lon: s.lon, count: s.count, label: s.country + "  " + s.count,
                lit: page.store.chosen !== "\n" && s.programs.indexOf(page.store.chosen) >= 0 }))
        }
        // What the map cannot show, said under it: one line, the most important first.
        Label {
            id: note
            anchors.top: map.bottom; anchors.topMargin: map.visible ? Style.stepSnug : 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, frame.width)
            dim: Style.textMicro
            font.pixelSize: Style.caption
            text: !page.ready || !map.visible ? ""
                : !page.store.places && page.store.world > 0 ? Words.tr("Countries are not known: the country table is not installed (geoip, geoip-database)")
                : !page.store.here && page.store.spots.length > 0 ? Words.tr("No lines: this computer’s time zone names no city to draw them from")
                : page.store.unplaced > 0 ? Words.n(page.store.unplaced, "{n} connection to the world is not on the map: its country is not known", "{n} connections to the world are not on the map: their countries are not known")
                : ""
            visible: text !== ""
            height: visible ? implicitHeight : 0
        }

        // --- The counts, and the last five minutes ---
        Item {
            id: counts
            anchors.top: note.bottom; anchors.topMargin: map.visible ? Style.stepBlock : 0
            anchors.left: parent.left; anchors.right: parent.right
            readonly property int columns: frame.countRows === 2 ? 2 : 4
            height: Sizes.readouts * frame.countRows
            Grid {
                id: countRow
                columns: counts.columns
                rowSpacing: Style.stepItem
                anchors.left: parent.left
                Readout { name: Words.tr("The world"); count: page.ready ? page.store.world : 0 }
                Readout { name: Words.tr("This network"); count: page.ready ? page.store.network : 0 }
                Readout { name: Words.tr("This computer"); count: page.ready ? page.store.self : 0 }
                Readout { name: Words.tr("Listening"); count: page.ready ? page.store.doors.length : 0 }
            }
            Column {
                anchors.left: countRow.right; anchors.leftMargin: Style.stepBlock
                anchors.right: parent.right
                spacing: Style.stepTight
                visible: width > Sizes.readout
                // Its name gives way to the figure: a long name is cut short, never laid over the number.
                Item {
                    width: parent.width; height: trendName.implicitHeight
                    Label {
                        id: trendName
                        anchors.left: parent.left
                        anchors.right: trendMost.left; anchors.rightMargin: Style.stepItem
                        micro: true
                        text: Words.tr("The last five minutes")
                    }
                    Label {
                        id: trendMost
                        anchors.right: parent.right
                        micro: true
                        dim: Style.textFaint
                        text: page.ready ? Words.tr("most {n}", { n: trend.most }) : ""
                    }
                }
                Trend {
                    id: trend
                    width: parent.width; height: Sizes.trendHeight
                    points: page.ready ? page.store.trend : []
                    room: Sizes.kept
                }
                Item {
                    width: parent.width; height: fiveAgo.implicitHeight
                    Label { id: fiveAgo; micro: true; dim: Style.textFaint; text: Words.tr("5 min ago") }
                    Label { anchors.right: parent.right; micro: true; dim: Style.textFaint; text: Words.tr("now") }
                }
            }
        }
        Rectangle {
            id: rule
            anchors.top: counts.bottom; anchors.topMargin: Style.stepItem
            anchors.left: parent.left; anchors.right: parent.right
            height: Style.hairline
            color: Theme.tint(Style.lineHair)
        }

        // --- The programs ---
        Item {
            id: programHead
            anchors.top: rule.bottom; anchors.topMargin: Style.stepItem
            anchors.left: parent.left
            width: ledger.width - Style.stepItem * 2
            height: Sizes.buttonHeight
            Label { id: programsLabel; anchors.verticalCenter: parent.verticalCenter; micro: true; text: Words.tr("Programs") }
            FindBox {
                id: search
                compact: true
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                width: Math.min(Sizes.find, parent.width - programsLabel.width - Style.stepGroup)
                hint: Words.tr("Find a program")
                onTextChanged: {
                    if (!page.store) return;
                    page.store.query = text;
                    if (!page.store.matches.some(p => p.name === page.store.chosen)) page.store.chosen = "\n";
                    ledger.offset = 0;
                }
                Keys.onReturnPressed: {
                    page.forceActiveFocus();
                    if (page.store.chosen === "\n") page.move(1);
                }
            }
        }
        // Names on the page's edge; a row's light reaches a step past them on both sides.
        Scroller {
            id: ledger
            onMoved: page.following = false
            anchors.top: programHead.bottom; anchors.topMargin: Style.stepTight
            anchors.left: parent.left; anchors.leftMargin: -Style.stepItem
            anchors.right: page.beside ? side.left : parent.right
            anchors.rightMargin: (page.beside ? Style.stepRegion : 0) - Style.stepItem
            anchors.bottom: parent.bottom
            Column {
                width: ledger.width
                spacing: Style.stepHair
                onPositioningComplete: Qt.callLater(page.reveal)
                Label {
                    visible: page.ready && page.store.programs.length > 0 && !page.store.matches.length
                    x: Style.stepItem
                    dim: Style.textDim
                    text: Words.tr("No matching programs")
                }
                Label {
                    visible: page.ready && page.store.programs.length === 0
                    dim: Style.textDim
                    x: Style.stepItem
                    width: parent.width - x * 2
                    wrapMode: Text.WordWrap
                    text: Words.tr("Nothing is connected. A program that reaches out shows here.")
                }
                Repeater {
                    id: entries
                    model: ScriptModel { values: page.ready ? page.store.matches : []; objectProp: "name" }   // read again and again: a program keeps its row
                    Column {
                        id: entry
                        required property var modelData
                        readonly property bool open: page.store.chosen === modelData.name
                        width: ledger.width
                        Pressable {   // keys: Up and Down
                            width: parent.width; height: Sizes.rowHeight
                            selected: entry.open
                            accessibleName: page.store.named(entry.modelData.name)
                            onClicked: page.pick(entry.modelData.name)
                            // Its name, and one detail under it: where it reaches. What each connection is for is
                            // said when the program is opened, one line each.
                            Column {
                                anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                                anchors.right: share.left; anchors.rightMargin: Style.stepBlock
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Style.stepHair
                                Label {
                                    width: parent.width
                                    text: page.store.named(entry.modelData.name)
                                    dim: entry.modelData.name === "" ? Style.textDim : 1
                                }
                                Label {
                                    width: parent.width
                                    dim: Style.textMicro
                                    font.pixelSize: Style.caption
                                    text: entry.modelData.far.join(" · ")
                                }
                            }
                            // Its part of the busiest program's count: a short bar on a faint track, the same
                            // length for every row, so the bars read against one another and not as rules.
                            Rectangle {
                                id: share
                                anchors.right: tally.left; anchors.rightMargin: Style.stepGroup
                                anchors.verticalCenter: parent.verticalCenter
                                width: Sizes.shareWidth
                                height: Sizes.shareBar
                                radius: height / 2
                                color: Theme.tint(0.06)
                                Rectangle {
                                    height: parent.height
                                    radius: parent.radius
                                    width: Math.max(parent.height, Math.round(parent.width * entry.modelData.count / Math.max(1, page.store.most)))
                                    color: entry.open ? Theme.accent : Theme.tint(0.28)
                                }
                            }
                            Text {
                                id: tally
                                anchors.right: parent.right; anchors.rightMargin: Style.stepItem
                                anchors.verticalCenter: parent.verticalCenter
                                width: Sizes.tally
                                horizontalAlignment: Text.AlignRight
                                text: entry.modelData.count
                                color: entry.open ? Theme.accent : Theme.foreground
                                font.family: Style.uiFamily
                                font.pixelSize: Style.title
                                font.weight: Font.DemiBold
                                font.features: { "tnum": 1 }
                            }
                        }
                        // Its connections, one a line: where, the address and port, and what it is for.
                        Repeater {
                            model: entry.open ? entry.modelData.links : []
                            Item {
                                id: line
                                required property var modelData
                                readonly property bool stacked: width < Sizes.readout * 4
                                width: entry.width; height: Sizes.lineHeight * (stacked ? 2 : 1)
                                Label {
                                    id: lineFar
                                    anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                                    height: Sizes.lineHeight
                                    width: Math.round(parent.width * (line.stacked ? 0.42 : 0.26))
                                    font.pixelSize: Style.caption
                                    dim: Style.textDim
                                    text: (line.modelData.way === "in" ? Words.tr("from {place}", { place: page.store.far(line.modelData) }) : page.store.far(line.modelData))
                                }
                                Fixed {
                                    id: lineTo
                                    anchors.left: line.stacked ? lineFar.left : lineFar.right
                                    anchors.leftMargin: line.stacked ? 0 : Style.stepItem
                                    anchors.bottom: parent.bottom
                                    height: Sizes.lineHeight
                                    width: line.stacked ? parent.width - Style.stepItem * 2 : Math.round(parent.width * 0.40)
                                    text: line.modelData.to + "  " + line.modelData.proto + " " + line.modelData.port
                                }
                                Label {
                                    anchors.left: line.stacked ? lineFar.right : lineTo.right
                                    anchors.leftMargin: Style.stepItem
                                    anchors.right: parent.right; anchors.rightMargin: Style.stepItem
                                    height: Sizes.lineHeight
                                    font.pixelSize: Style.caption
                                    dim: Style.textMicro
                                    text: page.store.purpose(line.modelData.what)
                                }
                            }
                        }
                        Item { width: 1; height: entry.open ? Style.stepItem : 0 }
                    }
                }
                Item { id: narrowHome; x: Style.stepItem; width: ledger.width - x * 2; height: page.beside ? 0 : sideContent.height }
            }
        }

        // --- What is listening, and what has changed ---
        Scroller {
            id: side
            visible: page.beside
            anchors.top: rule.bottom; anchors.topMargin: Style.stepItem + (Sizes.buttonHeight - Sizes.lineHeight) / 2   // its heading on the programs' line
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: Sizes.sideWidth
            Item { id: sideHome; width: side.width; height: page.beside ? sideContent.height : 0 }
            Column {
                id: sideContent
                parent: page.beside ? sideHome : narrowHome
                width: parent.width
                Label { micro: true; text: Words.tr("Listening"); height: Sizes.lineHeight }
                Label {
                    visible: page.ready && page.store.doors.length === 0
                    height: Sizes.lineHeight
                    dim: Style.textDim
                    font.pixelSize: Style.caption
                    text: Words.tr("Nothing on this computer is waiting to be reached")
                }
                Repeater {
                    model: page.ready ? page.store.doors : []
                    Item {
                        id: door
                        required property var modelData
                        readonly property bool open: modelData.kind !== "self"
                        width: sideContent.width; height: Sizes.lineHeight
                        Fixed {
                            id: doorPort
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.space(76)
                            color: Theme.withAlpha(Theme.foreground, door.open ? 1 : Style.textMicro)
                            text: door.modelData.proto + " " + door.modelData.port
                        }
                        Label {
                            anchors.left: doorPort.right; anchors.leftMargin: Style.stepItem
                            anchors.right: doorFor.left; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Style.caption
                            dim: door.open ? 1 : Style.textMicro
                            text: (door.modelData.program !== "" ? door.modelData.program + " · " : "") + page.store.purpose(door.modelData.what)
                        }
                        Label {
                            id: doorFor
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Style.caption
                            dim: door.open ? Style.textDim : Style.textFaint
                            text: door.open ? Words.tr("the network") : Words.tr("this computer")
                        }
                    }
                }
                Item { width: 1; height: Style.stepBlock }
                Label { micro: true; text: Words.tr("Since you opened this"); height: Sizes.lineHeight }
                Label {
                    visible: page.ready && page.store.log.length === 0
                    height: Sizes.lineHeight
                    dim: Style.textDim
                    font.pixelSize: Style.caption
                    text: Words.tr("Nothing has opened or closed yet")
                }
                Repeater {
                    model: page.ready ? page.store.log : []
                    Item {
                        id: change
                        required property var modelData
                        width: sideContent.width; height: Sizes.lineHeight
                        Fixed {
                            id: changeAt
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.space(76)
                            color: Theme.withAlpha(Theme.foreground, Style.textMicro)
                            text: change.modelData.at
                        }
                        Label {
                            anchors.left: changeAt.right; anchors.leftMargin: Style.stepItem
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Style.caption
                            dim: change.modelData.opened ? 1 : Style.textMicro
                            text: (change.modelData.opened ? Words.tr("{program} opened to {place}", { program: page.store.named(change.modelData.program), place: change.modelData.far })
                                                           : Words.tr("{program} closed to {place}", { program: page.store.named(change.modelData.program), place: change.modelData.far }))
                                  + " · " + page.store.purpose(change.modelData.what)
                        }
                    }
                }
            }
        }
    }

    // Nothing read yet, and the reading failed: what, why, and Try again.
    // On the window's own ground: the page's empty frame (its headings, its zeros) does not show through.
    Rectangle {
        anchors.fill: parent
        anchors.margins: -Style.stepRegion
        z: 3
        visible: !!page.store && page.store.failed && page.store.readAt === ""
        color: Theme.background
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onWheel: wheel => wheel.accepted = true }
    }
    ReadFailed {
        anchors.centerIn: parent
        z: 4
        visible: !!page.store && page.store.failed && page.store.readAt === ""
        title: Words.tr("This computer’s sockets could not be read")
        why: page.store ? page.store.failedWhy : ""
        onRetry: page.store.read()
    }
}
