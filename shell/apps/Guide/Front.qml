// The front of the guide: what do you want to do, the two pages most people open first, and every page by its group.
import QtQuick
import "../Look"
import "../Parts"

Flickable {
    id: front
    property var guide: null
    contentHeight: body.height + Style.stepRegionWide * 2
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    Follow { view: front }
    Fades { view: front }
    Column {
        id: body
        readonly property int across: Math.max(1, Math.min(3, Math.floor((width + Style.stepRegionWide) / (Sizes.column + Style.stepRegionWide))))
        y: Style.stepRegionWide
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(Sizes.front, front.width - Style.stepRegionWide * 2)
        spacing: Style.stepRegionWide
        // Where to start, and where to go when something fails: the two that are read before anything is known.
        Grid {
            width: parent.width
            columns: body.across > 1 ? 2 : 1
            spacing: Style.stepGroup
            Repeater {
                model: [{ id: "your-first-hour", mark: "clock" }, { id: "when-something-is-wrong", mark: "pulse" }]
                delegate: Pressable {
                    id: lead
                    required property var modelData
                    readonly property var page: front.guide.pages.find(p => p.id === modelData.id) ?? null
                    visible: page !== null
                    keyboard: true
                    raised: true
                    accessibleName: page ? page.title + ", " + page.what : ""
                    width: body.across > 1 ? (parent.width - Style.stepGroup) / 2 : parent.width
                    height: Style.space(72)
                    onClicked: front.guide.go(modelData.id)
                    Icon { id: glyph; anchors { left: parent.left; leftMargin: Style.stepBlock; verticalCenter: parent.verticalCenter } name: lead.modelData.mark; size: Style.icon }
                    Column {
                        anchors { left: glyph.right; leftMargin: Style.stepGroup; right: parent.right; rightMargin: Style.stepBlock; verticalCenter: parent.verticalCenter }
                        spacing: Style.stepHair
                        Label { width: parent.width; text: lead.page?.title ?? ""; font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
                        Label { width: parent.width; text: lead.page?.what ?? ""; font.pixelSize: Style.caption; font.weight: Font.Normal; dim: Style.textDim }
                    }
                }
            }
        }
        // The groups in columns, each put where there is most room, in reading order for the keyboard.
        Row {
            width: parent.width
            spacing: Style.stepRegionWide
            Repeater {
                model: body.across
                delegate: Column {
                    id: column
                    required property int index
                    readonly property var held: {
                        const cols = Array.from({ length: body.across }, () => ({ tall: 0, groups: [] })), all = front.guide.groups;
                        const share = all.reduce((n, g) => n + g.pages.length + 2, 0) / body.across;
                        let c = 0;
                        for (const g of all) {
                            const size = g.pages.length + 2;
                            if (c + 1 < body.across && cols[c].tall > 0 && cols[c].tall + size / 2 > share) c++;
                            cols[c].groups.push(g); cols[c].tall += size;
                        }
                        return cols[index].groups;
                    }
                    width: (parent.width - Style.stepRegionWide * (body.across - 1)) / body.across
                    spacing: Style.stepRegion
                    Repeater {
                        model: column.held
                        delegate: Column {
                            id: group
                            required property var modelData
                            width: column.width
                            Label { width: parent.width; micro: true; text: group.modelData.title; bottomPadding: Style.stepTight; Accessible.role: Accessible.Heading; Accessible.name: text }
                            Repeater {
                                model: group.modelData.pages
                                delegate: Pressable {
                                    id: name
                                    required property var modelData
                                    x: -Style.stepGroup
                                    width: group.width + Style.stepGroup * 2
                                    height: Sizes.row
                                    radius: Style.slotRadius
                                    keyboard: true
                                    accessibleName: modelData.title + ", " + modelData.what
                                    onClicked: front.guide.go(modelData.id)
                                    Label {
                                        anchors { left: parent.left; right: parent.right; margins: Style.stepGroup; verticalCenter: parent.verticalCenter }
                                        text: name.modelData.title
                                        font.pixelSize: Style.subtitle
                                        font.weight: Font.Normal
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
