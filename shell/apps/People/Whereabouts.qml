// Where everyone is: the people who have a city, on the world as it is lit now, each place tied to its name
// and the time there; a sentence that counts them; and under the map a line a place with who is there.
// Pressing a place's line opens the first person in it. A person whose city gives no time zone (a town the
// tables do not know) is counted apart and listed after the others, without a point or a time; a person
// with no city at all is only counted. Nothing here is asked of anyone: the places come from the cities you
// wrote, the time from this computer's clock.
import QtQuick
import Quickshell
import "../Look"
import "../Parts"
import "../Clock/WorldData.js" as World
import "../Look/Sun.js" as Sun
import "Find.js" as Find

Item {
    id: view
    property int lead: Sizes.pad             // the room over the map: none under the window's header
    property var store: null                 // PeopleModel
    property var people: []                  // those on show (the list as it is found)
    signal picked(string id)

    // The places, gathered by city: first those with a time, by how far ahead they are; then the cities that
    // give no time zone (zoneless), by name. { key, name, offset, diff, lat, lon, ids, names, dark, zoneless }
    readonly property var places: {
        const by = {}, out = [], lost = [], sub = Sun.subsolarPoint(store ? store.clock : 0);
        for (const p of people) {
            const timed = p.offset !== null && p.offset !== undefined;
            const name = timed ? (p.city || p.zone || "") : (p.city || "");
            if (name === "") continue;
            const key = (timed ? "t:" : "c:") + name;
            let at = by[key];
            if (!at) {
                const where = timed ? (World.findCoords(p.city || "", "") || World.findCoords("", p.zone || "")) : null;
                at = by[key] = { key: key, name: name, offset: timed ? p.offset : 0, diff: timed ? (p.diff || "") : "", lat: where ? where.lat : null, lon: where ? where.lon : null,
                                 ids: [], names: [], dark: where ? Sun.sunHeight(where.lat, where.lon, sub) < 0 : false, zoneless: !timed };
                (timed ? out : lost).push(at);
            }
            at.ids.push(p.id); at.names.push(p.name);
        }
        return out.sort((a, b) => a.offset - b.offset || a.name.localeCompare(b.name))
                  .concat(lost.sort((a, b) => a.name.localeCompare(b.name)));
    }
    readonly property var timedPlaces: places.filter(p => !p.zoneless)
    readonly property int placed: timedPlaces.reduce((n, p) => n + p.ids.length, 0)
    readonly property int zoneless: places.reduce((n, p) => n + (p.zoneless ? p.ids.length : 0), 0)
    readonly property int nowhere: people.length - placed - zoneless
    readonly property int dark: timedPlaces.reduce((n, p) => n + (p.dark ? p.ids.length : 0), 0)
    function said() {
        if (people.length === 0) return "";
        if (placed === 0 && zoneless === 0) return Words.tr("No one has a city yet. Give someone a city and they appear here.");
        const out = [];
        if (placed > 0) {
            out.push(Words.n(placed, "{n} person", "{n} people") + " " + Words.n(timedPlaces.length, "in {n} place", "in {n} places"));
            out.push(dark === 0 ? Words.tr("day for all of them") : dark === placed ? Words.tr("night for all of them") : Words.n(dark, "night for {n}", "night for {n}"));
        }
        if (zoneless > 0) out.push(Words.n(zoneless, "{n} whose city gives no time zone", "{n} whose city gives no time zone"));
        if (nowhere > 0) out.push(Words.n(nowhere, "{n} without a city", "{n} without a city"));
        // Each phrase holds together when the sentence wraps: "1 without a city" never splits after its number.
        return out.map(b => b.replace(/ /g, "\u00a0")).join(" · ");
    }

    Item {
        id: frame
        anchors.fill: parent
        anchors.topMargin: view.lead
        anchors.bottomMargin: Sizes.pad

        Column {
            id: head
            anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: Sizes.pad; anchors.rightMargin: Sizes.pad
            spacing: Style.stepTight
            Text {
                text: Words.tr("Where everyone is")
                color: Theme.foreground
                font.family: Style.uiFamily
                font.pixelSize: Style.heading
                font.weight: Font.DemiBold
            }
            Label {
                width: parent.width
                dim: Style.textDim
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: view.said()
            }
        }
        WorldMap {
            id: map
            anchors.top: head.bottom; anchors.topMargin: Style.stepBlock
            anchors.left: parent.left; anchors.right: parent.right
            height: Math.min(Math.round(width * shape), Math.round(frame.height * Sizes.mapShare))
            visible: view.placed > 0
            spots: view.timedPlaces.filter(p => p.lat !== null).map(p => ({ lat: p.lat, lon: p.lon, count: p.ids.length,
                label: p.name + "  " + Find.timeAt(view.store.clock, p.offset, view.store.twelve) + (p.ids.length > 1 ? "  " + p.ids.length : "") }))
        }
        Scroller {
            id: lines
            anchors.top: map.visible ? map.bottom : head.bottom; anchors.topMargin: Style.stepGroup
            anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: Sizes.pad - Style.stepItem; anchors.rightMargin: Sizes.pad - Style.stepItem
            anchors.bottom: parent.bottom
            Column {
                width: lines.width
                Repeater {
                    model: ScriptModel { values: view.places; objectProp: "key" }   // told again each minute: a place keeps its row
                    Pressable {
                        id: line
                        keyboard: true
                        required property var modelData
                        width: lines.width; height: Sizes.row
                        accessibleName: [modelData.name, modelData.names.join(", "), modelData.zoneless ? Words.tr("no time zone") : ""].filter(b => b !== "").join(", ")
                        onClicked: view.picked(modelData.ids[0])
                        Column {
                            anchors.left: parent.left; anchors.leftMargin: Style.stepItem
                            anchors.right: line.modelData.zoneless ? parent.right : clockThere.left
                            anchors.rightMargin: line.modelData.zoneless ? Style.stepItem : Style.stepGroup
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.stepHair
                            Label { width: parent.width; text: line.modelData.names.join(", ") }
                            Label {
                                width: parent.width
                                dim: Style.textDim
                                font.pixelSize: Style.caption
                                text: line.modelData.zoneless
                                    ? [line.modelData.name, Words.tr("no time zone: a large city nearby gives their time")].join(" · ")
                                    : [line.modelData.name, line.modelData.diff, line.modelData.dark ? Words.tr("night there") : "",
                                       line.modelData.lat === null ? Words.tr("not on the map") : ""].filter(b => b !== "").join(" · ")
                            }
                        }
                        Roll {
                            id: clockThere
                            anchors.right: parent.right; anchors.rightMargin: Style.stepItem
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !line.modelData.zoneless
                            text: line.modelData.zoneless ? "" : Find.timeAt(view.store.clock, line.modelData.offset, view.store.twelve)
                            pixelSize: Style.title
                            weight: Font.DemiBold
                            color: Theme.withAlpha(Theme.foreground, line.modelData.dark ? Style.textDim : 1)
                        }
                    }
                }
            }
        }
    }
}
