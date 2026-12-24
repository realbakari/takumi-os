// The Display deck inside the Core: a map of the screens as niri places them, each in proportion and named.
// Drag one to where it stands on your desk: it follows the pointer, an outline shows where it will rest
// (against the nearest side of another screen, lined up when close: Look/Place.js), and letting go runs
// `takumi display arrange at`, which shows the change and asks "Keep this?" for ten seconds before it goes
// back. Extend or Mirror with two screens or more; the chosen screen's size, rate and brightness (the
// backlight, or DDC/CI for a monitor that takes it), and its scale. Esc or Back returns to
// Quick settings. See docs/display.md.
import QtQuick
import Quickshell
import Quickshell.Io
import "../Look"
import "../Parts"
import "../Look/Place.js" as Place

FocusScope {
    id: studio
    required property var core
    property bool active: false
    property int most: Style.coreSurface   // the room it has on this screen (Core.qml)
    implicitWidth: Style.deckWidth
    implicitHeight: Math.min(most, column.implicitHeight + 2 * Style.stepBlock)

    property var outputs: []
    // Connector order can change while the deck is open.
    property string picked: ""
    readonly property int selectedIndex: Math.max(0, outputs.findIndex(o => o.name === picked))
    readonly property var selectedOut: outputs[selectedIndex] ?? null
    readonly property string connectors: Quickshell.screens.map(s => s.name).sort().join("|")
    onConnectorsChanged: if (active) {
        dragging = ""; landing = null; settling = "";
        refreshScreens.restart();
    }
    Timer {
        id: refreshScreens
        interval: 150
        onTriggered: {
            if (!studio.active) return;
            if (reader.running || mirrorReader.running) restart();
            else studio.read();
        }
    }
    property string mirror: "off"          // takumi display mirror status: "on" while the first screen is copied
    readonly property bool canArrange: outputs.length > 1 && mirror !== "on"
    property string dragging: ""           // the screen under the pointer
    property var landing: null             // where it would rest: {x, y, side, by}, logical
    property string placing: ""            // let go there: it rests on the outline while the Core asks
    property string settling: ""           // the one screen allowed to move by itself: the one just let go
    // The map's frame, in niri's logical space: every screen and half the largest around them, so a screen can
    // be dragged past any side. Held while the deck is open, so a screen moved does not shift the others.
    property var frame: ({ minX: 0, minY: 0, spanX: 1920, spanY: 1080 })
    property bool framed: false

    // Opened again: the map is framed afresh. A screen let go stays on its outline until the screens are read.
    PanelRefresh { active: studio.active; onRequested: { studio.read(); studio.readBright(); } }
    onActiveChanged: if (active) {
        dragging = ""; settling = ""; landing = null; framed = false;
        Qt.callLater(() => { if (studio.active) studio.forceActiveFocus(); });
    }
    function read() {
        if (!reader.running) reader.running = true;
        if (!mirrorReader.running) mirrorReader.running = true;
    }

    function fit(list) {
        if (!list.length) return { minX: 0, minY: 0, spanX: 1, spanY: 1 };
        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity, big = 0;
        for (const o of list) {
            minX = Math.min(minX, o.x); minY = Math.min(minY, o.y);
            maxX = Math.max(maxX, o.x + o.w); maxY = Math.max(maxY, o.y + o.h);
            big = Math.max(big, o.w, o.h);
        }
        const pad = list.length > 1 ? big / 2 : 0;
        return { minX: minX - pad, minY: minY - pad, spanX: Math.max(1, maxX - minX + pad * 2), spanY: Math.max(1, maxY - minY + pad * 2) };
    }
    function inside(list) {
        return list.every(o => o.x >= frame.minX && o.y >= frame.minY && o.x + o.w <= frame.minX + frame.spanX && o.y + o.h <= frame.minY + frame.spanY);
    }

    Process {
        id: reader
        command: ["niri", "msg", "--json", "outputs"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const raw = JSON.parse(this.text);
                    // The built-in screen first, then by name: the order takumi display lists them in.
                    const list = Object.values(raw).filter(o => o && o.logical).map(o => {
                        const mode = (o.modes ?? [])[o.current_mode ?? 0] ?? null;
                        return {
                            name: o.name ?? "",
                            label: String(o.name ?? "").startsWith("eDP") ? Words.tr("Built-in") : (o.model || o.name || Words.tr("Display")),
                            x: o.logical.x ?? 0, y: o.logical.y ?? 0,
                            w: o.logical.width ?? 1920, h: o.logical.height ?? 1080,
                            scale: Math.round((o.logical.scale ?? 1) * 100),
                            res: mode ? (mode.width ?? 0) + "×" + (mode.height ?? 0) : "",
                            size: mode ? (mode.width ?? 0) + "x" + (mode.height ?? 0) : "",
                            // The rates the screen offers at the size it shows now, whole hertz, fastest first.
                            rates: mode ? [...new Set((o.modes ?? []).filter(m => m.width === mode.width && m.height === mode.height)
                                                       .map(m => Math.round((m.refresh_rate ?? 0) / 1000)).filter(r => r > 0))].sort((a, b) => b - a) : [],
                            hz: mode ? Math.round((mode.refresh_rate ?? 60000) / 1000) : 60
                        };
                    }).sort((a, b) => (a.name.startsWith("eDP") ? 0 : 1) - (b.name.startsWith("eDP") ? 0 : 1) || (a.name < b.name ? -1 : a.name > b.name ? 1 : 0));
                    const same = list.length === studio.outputs.length && list.every((o, i) => o.name === studio.outputs[i].name);
                    if (!studio.framed || !same || !studio.inside(list)) { studio.frame = studio.fit(list); studio.framed = true; }
                    studio.outputs = list; studio.placing = "";
                    studio.picked = studio.selectedName;
                } catch (e) {}
            }
        }
    }
    Process {
        id: mirrorReader
        command: ["takumi", "display", "mirror", "status"]
        stdout: StdioCollector { onStreamFinished: studio.mirror = this.text.trim().split(" ")[0] === "on" ? "on" : "off" }
    }
    Timer { id: settle; interval: 900; onTriggered: studio.read() }

    // The chosen screen's brightness: the backlight for the built-in one, DDC/CI for a monitor that takes it
    // (takumi display brightness get/--screen). -1 hides the level: the screen cannot say. A monitor answers
    // slowly, so a drag sends at most one change at a time, the latest, as the last one finishes.
    readonly property string selectedName: selectedOut ? selectedOut.name : ""
    property int bright: -1
    property int wantBright: -1
    onSelectedNameChanged: { wantBright = -1; bright = -1; readBright(); }
    function readBright() {
        if (!selectedName || brightReader.running) return;
        brightReader.asked = selectedName;
        brightReader.command = ["takumi", "display", "brightness", "get", selectedName];
        brightReader.running = true;
    }
    Process {
        id: brightReader
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (brightReader.asked !== studio.selectedName) { Qt.callLater(studio.readBright); return; }
                const v = parseInt(this.text.trim());
                studio.bright = isNaN(v) ? -1 : Math.max(0, Math.min(100, v));
            }
        }
    }
    function setBright(v) { bright = v; wantBright = v; if (!brightSetter.running) brightTimer.restart(); }
    Timer {
        id: brightTimer; interval: 60
        onTriggered: {
            if (studio.wantBright < 0 || !studio.selectedName || brightSetter.running) return;
            brightSetter.command = ["takumi", "display", "brightness", String(studio.wantBright), "--screen", studio.selectedName];
            studio.wantBright = -1;
            brightSetter.running = true;
        }
    }
    Process { id: brightSetter; onExited: if (studio.wantBright >= 0) brightTimer.restart() }

    // Let go: the screen goes to where the outline was, and the Core asks whether to keep it.
    function drop(o) {
        const g = landing;
        settling = o.name;
        dragging = ""; landing = null;
        if (!g || (g.x === o.x && g.y === o.y)) return;
        placing = o.name;
        const s = { screen: o.label };
        const title = g.side === "right" ? Words.tr("{screen} on the right", s) : g.side === "left" ? Words.tr("{screen} on the left", s)
            : g.side === "above" ? Words.tr("{screen} above", s) : g.side === "below" ? Words.tr("{screen} below", s) : o.label + " " + g.side;
        core.converse({ id: "display:place:" + o.name, title: title, subtitle: Words.tr("Drag on the map"), icon: "display",
                        kind: "Display", converse: true, run: ["takumi", "display", "arrange", "at", String(g.x), String(g.y), o.name] });
    }
    // A screen placed on a side, as a title ("DELL left") or as what a button does ("Place DELL left").
    function sideWords(side, screen, place) {
        const s = { screen: screen };
        if (side === "left") return place ? Words.tr("Place {screen} left", s) : Words.tr("{screen} left", s);
        if (side === "right") return place ? Words.tr("Place {screen} right", s) : Words.tr("{screen} right", s);
        if (side === "above") return place ? Words.tr("Place {screen} above", s) : Words.tr("{screen} above", s);
        return place ? Words.tr("Place {screen} below", s) : Words.tr("{screen} below", s);
    }
    function setMirror(on) {
        if ((mirror === "on") === on) return;
        mirror = on ? "on" : "off";
        Quickshell.execDetached(["takumi", "display", "mirror", on ? "on" : "off"]);
        settle.restart();
    }

    // One kind's choices (Extend or Mirror, the scales, the rates, the sides) on one capsule, as a deck's rows of a
    // kind share one surface (DeckGroup.qml): its fill alone, a hairline between choices that steps aside beside a
    // lit one, and the chosen one the current row's wash (Style.fillCurrent) with the accent's hairline.
    component ChoiceBar: Rectangle {
        id: bar
        default property alias choices: line.data
        width: parent.width; height: Style.space(36)
        radius: height / 2
        color: Theme.tint(Style.fillRest)
        Row { id: line; x: Style.stepHair; y: Style.stepHair; width: bar.width - Style.stepHair * 2; height: bar.height - Style.stepHair * 2 }
    }
    component Choice: Pressable {
        id: choice
        property bool chosen: false
        property Item before: null         // the choice to its left; none for the first
        property int count: 1              // how many share the bar
        readonly property bool lit: chosen || hovered || pressed
        width: parent.width / count; height: parent.height
        radius: height / 2
        raised: chosen; rim: false; selected: chosen
        Accessible.checkable: true
        Accessible.checked: chosen
        color: pressed ? Theme.tint(Style.fillPressed) : chosen ? Theme.tint(Style.fillCurrent) : hovered ? Theme.tint(Style.fillHover) : "transparent"
        Rectangle {
            visible: choice.before !== null && !choice.lit && !choice.before.lit
            x: -Style.hairline; anchors.verticalCenter: parent.verticalCenter
            width: Style.hairline; height: parent.height - Style.stepBlock
            color: Theme.tint(Style.lineHair)
        }
    }

    Keys.onPressed: event => {
        if (scroll.key(event)) event.accepted = true;
        else if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backspace) { core.quick(); event.accepted = true; }
        else if (event.key === Qt.Key_Left && outputs.length > 1) { picked = outputs[(selectedIndex + outputs.length - 1) % outputs.length].name; event.accepted = true; }
        else if (event.key === Qt.Key_Right && outputs.length > 1) { picked = outputs[(selectedIndex + 1) % outputs.length].name; event.accepted = true; }
        else if (event.text.length === 1 && event.text > " " && !(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            core.search(event.text); event.accepted = true;
        }
    }

    DeckScroll {
        id: scroll
        tall: column.implicitHeight + 2 * Style.stepBlock
        Column {
            id: column
            x: Style.stepBlock; y: Style.stepBlock
            width: parent.width - 2 * Style.stepBlock
            spacing: Style.stepGroup

            DeckHead {
                title: Words.tr("Displays"); back: Words.tr("Back to Quick settings")
                onReturned: studio.core.quick()
                DeckButton { text: Words.tr("Resolutions"); accessibleName: Words.tr("All display settings"); onClicked: studio.core.search("display") }
            }

            // Extend or Mirror, with two screens or more: two halves of one capsule, the one in use lit.
            ChoiceBar {
                visible: studio.outputs.length > 1
                Repeater {
                    id: modes
                    model: [
                        { on: false, label: Words.tr("Extend"), hint: Words.tr("Each screen shows its own windows") },
                        { on: true,  label: Words.tr("Mirror"), hint: Words.tr("The other screens show the built-in one") }
                    ]
                    delegate: Choice {
                        required property var modelData
                        required property int index
                        readonly property bool inUse: (studio.mirror === "on") === modelData.on
                        count: 2; chosen: inUse
                        before: index > 0 ? modes.itemAt(index - 1) : null
                        accessibleName: modelData.label + ". " + modelData.hint
                        onClicked: studio.setMirror(modelData.on)
                        Label { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - Style.space(16)); fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.micro
                                text: modelData.label; font.pixelSize: Style.caption; color: Theme.withAlpha(Theme.foreground, parent.inUse ? 1 : Style.textDim) }
                    }
                }
            }

            // The map: every screen in proportion, where niri has it. Drag one to place it.
            Rectangle {
                id: stage
                width: parent.width; height: Style.canvasHeight
                radius: Style.tileRadius
                color: Theme.tint(Style.fillField)
                Bevel { radius: parent.radius; down: true }

                readonly property real pad: Style.space(12)
                readonly property real fit: Math.min((width - pad * 2) / studio.frame.spanX, (height - pad * 2) / studio.frame.spanY)
                readonly property real offX: (width - studio.frame.spanX * fit) / 2
                readonly property real offY: (height - studio.frame.spanY * fit) / 2
                function mapX(x) { return offX + (x - studio.frame.minX) * fit; }
                function mapY(y) { return offY + (y - studio.frame.minY) * fit; }
                function worldX(x) { return Math.round((x - offX) / fit + studio.frame.minX); }
                function worldY(y) { return Math.round((y - offY) / fit + studio.frame.minY); }

                // Where the dragged screen will rest when let go.
                Rectangle {
                    id: outline
                    readonly property var o: studio.outputs.find(s => s.name === studio.dragging) ?? null
                    visible: studio.landing !== null && o !== null
                    x: studio.landing ? stage.mapX(studio.landing.x) : 0
                    y: studio.landing ? stage.mapY(studio.landing.y) : 0
                    width: o ? o.w * stage.fit : 0; height: o ? o.h * stage.fit : 0
                    radius: Style.slotRadius
                    color: Theme.accentTint(Style.fillSelected)
                    border.width: Style.hairline; border.color: Theme.accentTint(Style.rimLit)
                }

                Repeater {
                    model: studio.outputs
                    delegate: Rectangle {
                        id: mon
                        required property var modelData
                        required property int index
                        readonly property bool cur: index === studio.selectedIndex
                        readonly property bool tracking: studio.dragging === modelData.name
                        readonly property bool held: tracking || studio.placing === modelData.name
                        readonly property bool copy: studio.mirror === "on" && index > 0
                        property real heldX: 0
                        property real heldY: 0
                        x: held ? heldX : stage.mapX(modelData.x)
                        y: held ? heldY : stage.mapY(modelData.y)
                        // Under the pointer it follows exactly. Let go, it settles onto the outline, or goes home
                        // when there was no new place: one short move, none with reduced motion.
                        Behavior on x { enabled: studio.settling === mon.modelData.name && !mon.tracking; NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
                        Behavior on y { enabled: studio.settling === mon.modelData.name && !mon.tracking; NumberAnimation { duration: Style.quick; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeMove } }
                        z: held ? 2 : 1
                        width: modelData.w * stage.fit; height: modelData.h * stage.fit
                        radius: Style.slotRadius
                        color: cur || held ? Theme.accentTint(Style.fillTileOn) : area.containsMouse ? Theme.tint(Style.fillRest + Style.fillHover) : Theme.tint(Style.fillRest)
                        Behavior on color { ColorAnimation { duration: Style.recolor } }
                        Accessible.role: Accessible.Button
                        Accessible.name: copy ? Words.tr("{screen}, {scale}%, shows the built-in screen", { screen: modelData.label, scale: modelData.scale })
                                             : Words.tr("{screen}, {scale}%", { screen: modelData.label, scale: modelData.scale })
                        Bevel { radius: parent.radius; down: area.pressed; lit: mon.cur; rim: false }   // the chosen screen alone has an outline
                        Column {
                            anchors.centerIn: parent; width: parent.width - Style.space(8); spacing: Style.space(2)
                            Label { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: mon.modelData.label; font.pixelSize: Style.micro; color: Theme.foreground }
                            Label {
                                width: parent.width; horizontalAlignment: Text.AlignHCenter
                                visible: mon.height > Style.space(44)
                                text: mon.copy ? Words.tr("Shows the built-in") : Words.percent(mon.modelData.scale) + " · " + mon.modelData.hz + " Hz"
                                font.pixelSize: Style.micro; dim: Style.textDim
                            }
                        }
                        MouseArea {
                            id: area
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: studio.canArrange   // a screen dragged on the map, not the page under it
                            cursorShape: studio.canArrange ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.PointingHandCursor
                            property point grab: Qt.point(0, 0)      // where in the screen it was taken
                            property point from: Qt.point(0, 0)      // where on the map the press began
                            onPressed: m => { studio.picked = mon.modelData.name; grab = Qt.point(m.x, m.y); from = mapToItem(stage, m.x, m.y); }
                            onPositionChanged: m => {
                                if (!pressed || !studio.canArrange) return;
                                const p = mapToItem(stage, m.x, m.y);
                                // A drag begins after a few pixels, so a click only chooses the screen.
                                if (!mon.tracking) {
                                    if (Math.abs(p.x - from.x) + Math.abs(p.y - from.y) < Style.space(6)) return;
                                    mon.heldX = mon.x; mon.heldY = mon.y;
                                    studio.dragging = mon.modelData.name;
                                }
                                mon.heldX = Math.max(0, Math.min(stage.width - mon.width, p.x - grab.x));
                                mon.heldY = Math.max(0, Math.min(stage.height - mon.height, p.y - grab.y));
                                studio.landing = Place.place(studio.outputs, mon.modelData.name, stage.worldX(mon.heldX), stage.worldY(mon.heldY));
                            }
                            onReleased: {
                                if (!mon.tracking) return;
                                const g = studio.landing;
                                studio.drop(mon.modelData);   // no longer tracking: the settle below animates
                                if (g && studio.placing === mon.modelData.name) { mon.heldX = stage.mapX(g.x); mon.heldY = stage.mapY(g.y); }
                            }
                            onCanceled: { studio.dragging = ""; studio.landing = null; }
                        }
                    }
                }
            }
            Centred {
                visible: studio.outputs.length > 1
                width: parent.width
                text: studio.canArrange ? Words.tr("Drag a screen to where it stands on your desk") : Words.tr("Screens are placed while each shows its own")
                font.pixelSize: Style.caption; dim: Style.textMicro
            }

            // The chosen screen: what it shows and how fast, and its brightness where it can say.
            Column {
                visible: studio.selectedOut !== null
                width: parent.width; spacing: Style.space(6)
                DeckLabel { text: studio.selectedOut ? [studio.selectedOut.label, studio.selectedOut.res, studio.selectedOut.hz + " Hz"].filter(w => w !== "").join(" · ") : "" }
                Level {
                    width: parent.width
                    visible: studio.bright >= 0
                    icon: "sun"
                    label: studio.selectedOut ? Words.tr("Brightness of {screen}", { screen: studio.selectedOut.label }) : Words.tr("Brightness")
                    value: Math.max(0, studio.bright)
                    onMoved: v => studio.setBright(v)
                }
            }

            // Scale presets for the selected monitor
            Column {
                visible: studio.selectedOut !== null
                width: parent.width; spacing: Style.space(6)
                DeckLabel { micro: true; text: Words.tr("Scale") }
                ChoiceBar {
                    Repeater {
                        id: scales
                        model: [100, 125, 150, 175, 200]
                        delegate: Choice {
                            required property int modelData
                            required property int index
                            readonly property bool activeScale: !!studio.selectedOut && studio.selectedOut.scale === modelData
                            count: 5; chosen: activeScale
                            before: index > 0 ? scales.itemAt(index - 1) : null
                            accessibleName: Words.tr("Scale {n}%", { n: modelData })
                            // Through takumi display scale, in the Core: the screen changes, then "Keep this?" with a
                            // countdown, and it goes back by itself unless kept, as every size change does.
                            onClicked: {
                                if (!studio.selectedOut) return;
                                studio.core.converse({ id: "display:scale:" + modelData, title: Words.tr("Make everything {n}%", { n: modelData }),
                                                       subtitle: studio.selectedOut.label, icon: "display", kind: "Display", converse: true,
                                                       run: ["takumi", "display", "scale", String(modelData), studio.selectedOut.name] });
                            }
                            Label { anchors.centerIn: parent; text: Words.percent(modelData); font.pixelSize: Style.caption; color: Theme.withAlpha(Theme.foreground, activeScale ? 1 : Style.textDim) }
                        }
                    }
                }
            }

            // The refresh rate at the size the chosen screen shows, when it offers more than one. Through takumi
            // display mode in the Core: the screen changes, then "Keep this?", and it goes back unless kept.
            Column {
                visible: studio.selectedOut !== null && studio.selectedOut.rates.length > 1
                width: parent.width; spacing: Style.space(6)
                DeckLabel { micro: true; text: Words.tr("Refresh rate") }
                ChoiceBar {
                    Repeater {
                        id: rates
                        model: studio.selectedOut ? studio.selectedOut.rates.slice(0, 5) : []
                        delegate: Choice {
                            required property int modelData
                            required property int index
                            readonly property bool inUse: !!studio.selectedOut && studio.selectedOut.hz === modelData
                            count: rates.count; chosen: inUse
                            before: index > 0 ? rates.itemAt(index - 1) : null
                            accessibleName: Words.tr("{n} hertz", { n: modelData })
                            onClicked: {
                                if (!studio.selectedOut || inUse) return;
                                studio.core.converse({ id: "display:hz:" + modelData, title: Words.tr("Refresh {n} times a second", { n: modelData }),
                                                       subtitle: studio.selectedOut.label, icon: "display", kind: "Display", converse: true,
                                                       run: ["takumi", "display", "mode", studio.selectedOut.size + "@" + modelData, studio.selectedOut.name] });
                            }
                            Row {
                                anchors.centerIn: parent; spacing: Style.stepHair
                                Label { text: String(modelData); font.pixelSize: Style.caption; elide: Text.ElideNone; color: Theme.withAlpha(Theme.foreground, parent.parent.inUse ? 1 : Style.textDim) }
                                Label { text: "Hz"; font.pixelSize: Style.caption; elide: Text.ElideNone; dim: Style.textMicro }   // words: the unit, the same everywhere
                            }
                        }
                    }
                }
            }

            // The same places from the keyboard: the chosen screen (or the second, when the first is chosen) beside
            // the first one, through takumi display arrange, kept or put back the same way.
            Column {
                visible: studio.canArrange
                width: parent.width; spacing: Style.space(6)
                readonly property var target: studio.selectedIndex > 0 ? studio.selectedOut : (studio.outputs[1] ?? null)
                DeckLabel { micro: true; text: parent.target ? Words.tr("Place · {screen}", { screen: parent.target.label }) : Words.tr("Place") }
                ChoiceBar {
                    id: sides
                    Repeater {
                        id: sideList
                        model: [
                            { id: "left", label: Words.tr("Left") },
                            { id: "right", label: Words.tr("Right") },
                            { id: "above", label: Words.tr("Above") },
                            { id: "below", label: Words.tr("Below") }
                        ]
                        delegate: Choice {
                            required property var modelData
                            required property int index
                            count: 4
                            before: index > 0 ? sideList.itemAt(index - 1) : null
                            Accessible.checkable: false   // an act, not a choice that stays
                            accessibleName: studio.sideWords(modelData.id, sides.parent.target ? sides.parent.target.label : Words.tr("the second screen"), true)
                            onClicked: {
                                const t = sides.parent.target;
                                if (!t) return;
                                studio.core.converse({ id: "display:arrange:" + modelData.id, title: studio.sideWords(modelData.id, t.label, false),
                                                       icon: "display", kind: "Display", converse: true,
                                                       run: ["takumi", "display", "arrange", modelData.id, t.name] });
                            }
                            Label { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - Style.space(8)); fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.micro
                                    text: modelData.label; font.pixelSize: Style.caption }
                        }
                    }
                }
            }
        }
    }
}
