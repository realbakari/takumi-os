// Where everyone is: the people who have a city, on the world as it is lit now, each place tied to its name
// and the time there; a sentence that counts them; and under the map a line a place with who is there.
// Pressing a place's line opens the first person in it. A person whose city the Clock's table of cities
// cannot place is counted in the sentence and listed under the map, without a point. Nothing here is asked
// of anyone: the places come from the cities you wrote, the time from this computer's clock.
import QtQuick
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

    // The places: people with a time, gathered by city. { name, offset, diff, lat, lon, ids, names, dark }
    readonly property var places: {
        const by = {}, out = [], sub = Sun.subsolarPoint(store ? store.clock : 0);
        for (const p of people) {
            if (p.offset === null || p.offset === undefined) continue;
            const name = p.city || p.zone || "";
            if (name === "") continue;
            let at = by[name];
            if (!at) {
                const where = World.findCoords(p.city || "", "") || World.findCoords("", p.zone || "");
                at = by[name] = { name: name, offset: p.offset, diff: p.diff || "", lat: where ? where.lat : null, lon: where ? where.lon : null,
                                  ids: [], names: [], dark: where ? Sun.sunHeight(where.lat, where.lon, sub) < 0 : false };
                out.push(at);
            }
            at.ids.push(p.id); at.names.push(p.name);
        }
        return out.sort((a, b) => a.offset - b.offset || a.name.localeCompare(b.name));
    }
    readonly property int placed: places.reduce((n, p) => n + p.ids.length, 0)
    readonly property int nowhere: people.length - placed
    readonly property int dark: places.reduce((n, p) => n + (p.dark ? p.ids.length : 0), 0)
    function said() {
        if (people.length === 0) return "";
        if (placed === 0) return Words.tr("No one has a city yet. Give someone a city and they appear here.");
        let out = Words.n(placed, "{n} person", "{n} people") + " " + Words.n(places.length, "in {n} place", "in {n} places");
        out += " · " + (dark === 0 ? Words.tr("day for all of them") : dark === placed ? Words.tr("night for all of them") : Words.n(dark, "night for {n}", "night for {n}"));
        if (nowhere > 0) out += " · " + Words.n(nowhere, "{n} without a city", "{n} without a city");
        return out;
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
            spots: view.places.filter(p => p.lat !== null).map(p => ({ lat: p.lat, lon: p.lon, count: p.ids.length,
                label: p.name + "  " + Find.timeAt(view.store.clock, p.offset, view.store.twelve) + (p.ids.length > 1 ? "  " + p.ids.length : "") }))
        }
        Scroller {
            id: lines
            anchors.top: map.visible ? map.bottom : head.bottom; anchors.topMargin: Style.stepGroup
            anchors.left: parent.left; anchors.right: parent.right
            anchors.leftMargin: Sizes.pad - Sizes.inset; anchors.rightMargin: Sizes.pad - Sizes.inset
            anchors.bottom: parent.bottom
            Column {
                width: lines.width
                Repeater {
                    model: view.places
                    Pressable {
                        id: line
                        required property var modelData
                        width: lines.width; height: Sizes.row
                        accessibleName: modelData.name + ", " + modelData.names.join(", ")
                        onClicked: view.picked(modelData.ids[0])
                        Column {
                            anchors.left: parent.left; anchors.leftMargin: Sizes.inset
                            anchors.right: clockThere.left; anchors.rightMargin: Style.stepGroup
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.stepHair
                            Label { width: parent.width; text: line.modelData.names.join(", ") }
                            Label {
                                width: parent.width
                                dim: Style.textMicro
                                font.pixelSize: Style.caption
                                text: [line.modelData.name, line.modelData.diff, line.modelData.dark ? Words.tr("night there") : "",
                                       line.modelData.lat === null ? Words.tr("not on the map") : ""].filter(b => b !== "").join(" · ")
                            }
                        }
                        Roll {
                            id: clockThere
                            anchors.right: parent.right; anchors.rightMargin: Sizes.inset
                            anchors.verticalCenter: parent.verticalCenter
                            text: Find.timeAt(view.store.clock, line.modelData.offset, view.store.twelve)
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
