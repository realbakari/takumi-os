// One reading you keep in the Core at rest (Sources/Readings.qml): a mark or a word for what it is, and one figure. Its
// place is as wide as the widest figure of its kind, so nothing moves as it changes; the whole of it, with how old it is,
// is the word above. A press opens the panel that has the rest, the right button the list where it can be let go.
import QtQuick
import "../Look"
import "../Parts"

Segment {
    id: seg
    required property var owner            // Core/Rest.qml
    required property int index
    required property var date             // the Core's own clock
    readonly property var r: owner.readings[index] ?? null
    readonly property bool city: r !== null && r.offset !== undefined
    readonly property bool moment: r !== null && r.at !== undefined
    readonly property string figure: {
        if (!r) return "";
        if (city) return Style.formatTime(new Date(date.getTime() + (r.offset * 1000 + date.getTimezoneOffset() * 60000)));
        if (!moment) return r.figure ?? "";
        const d = new Date(r.at * 1000);
        return d.toDateString() === date.toDateString() ? Style.formatTime(d) : Words.date(d, "ddd");
    }
    // An agent whose maker's icon is on this computer is told by it; its name is in the words above.
    readonly property string logo: r && r.open === "workshop" ? Faces.agent(r.key) : ""
    readonly property string age: r && r.age >= 60 ? Words.tr("{time} ago", { time: owner.agentFor(r.age) }) : ""
    // Told from its parts, never from its own width: hidden for want of room it would measure as nothing, and stay so.
    readonly property real want: r === null ? 0 : pad * 2 + owner.rowGap + figureLine.width
        + (r.icon ? Style.restIcon + Style.space(8) : 0) + (logo ? Style.restLogo + Style.space(8) : r.tag ? tagLine.width + Style.space(8) : 0)
    onWantChanged: owner.wantReading(index, want)
    Component.onCompleted: owner.wantReading(index, want)
    readonly property real firm: -owner.rowGap
    visible: r !== null && (owner.room["reading" + index] ?? 0) > 0
    pad: Style.space(8)
    hint: !r ? "" : [owner.niri.sharing && r.quiet ? r.quiet : r.hint ?? r.say, age].filter(s => s).join(" · ")
    accessibleName: r && r.hint ? figure + " · " + hint : hint
    onHoveredChanged: { if (hovered) owner.core?.readings.look(); owner.hover(seg, hovered); }
    asks: true
    onClicked: owner.openReading(r.open)
    onRightClicked: owner.searchRequested(Words.tr("Let go"))
    Icon {
        visible: !!seg.r?.icon
        anchors.verticalCenter: parent.verticalCenter
        name: seg.r?.icon ?? "pin"; size: Style.restIcon
        color: Theme.withAlpha(Theme.foreground, Style.textDim)
    }
    AppIcon {
        visible: seg.logo !== ""
        anchors.verticalCenter: parent.verticalCenter
        source: seg.logo; name: seg.r?.tag ?? ""; size: Style.restLogo
    }
    Label {
        id: tagLine
        visible: !!seg.r?.tag && seg.logo === ""
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, Style.restTag)
        text: seg.r?.tag ?? ""
        dim: Style.textDim; font.pixelSize: Style.restText
    }
    Label {
        id: figureLine
        anchors.verticalCenter: parent.verticalCenter
        width: Math.ceil(Math.max(widest.advanceWidth, implicitWidth))
        text: seg.figure
        font.pixelSize: Style.restText; font.weight: Font.Medium; font.features: { "tnum": 1 }
        // Low waits on you, as the computer's own battery does: charge it.
        color: seg.r?.low ? Theme.waitingText : Theme.foreground
        TextMetrics {
            id: widest
            font.family: Style.uiFamily; font.pixelSize: Style.restText; font.weight: Font.Medium; font.features: { "tnum": 1 }
            text: seg.city || seg.moment ? Style.formatTime(new Date(2000, 0, 1, 22, 0)) : seg.r?.icon && String(seg.r.figure).endsWith("°") ? "−00°" : "100%"
        }
    }
}
