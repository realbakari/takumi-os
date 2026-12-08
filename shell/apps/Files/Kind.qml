// What an item is, drawn: a folder as a folder; a picture as itself, small; any other file as a sheet with its
// kind's mark on it and its ending at its foot ("PDF", "ZIP"), because the ending is what the name says it is.
// Nothing here is decoration: a sheet with no ending says none. A file in a language (Python, Rust, QML) wears
// that language's mark: its short name on the sheet, and the colour GitHub's Linguist gives it as one dot, in a
// list row the dot alone. That colour is drawn nowhere else.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: kind
    property var item: null
    property string path: ""
    property int side: Sizes.thumb
    property bool small: false           // in a list row: the mark alone
    property bool chosen: false
    readonly property string k: item ? item.kind : "other"
    readonly property string ending: {
        if (!item || k === "folder") return "";
        const m = item.name.match(/\.([A-Za-z0-9]{1,5})$/);
        return m && item.name.indexOf(".") > 0 ? m[1].toUpperCase() : "";
    }
    readonly property string glyph: {
        switch (k) {
        case "folder": return "folder";
        case "picture": return "picture";
        case "video": return "video";
        case "audio": return "headphones";
        case "text": return "type";
        case "code": return "term";
        case "sheet": return "apps";
        case "slides": return "display";
        case "archive": return "drive";
        case "app": return "apps";
        case "program": return "term";
        case "link": return "cross";
        default: return "doc";
        }
    }
    readonly property string tint: item && item.tint ? item.tint : ""
    readonly property string mark: item && item.mark && k !== "folder" ? item.mark : ""
    readonly property color ink: Theme.withAlpha(Theme.foreground, chosen ? 1 : Style.textDim)
    width: side
    height: side

    // A picture, as itself: the shape it has, inside the cell, with a hairline round it.
    Image {
        id: pic
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        visible: kind.k === "picture" && !kind.small && status === Image.Ready
        source: kind.k === "picture" && !kind.small && kind.path !== "" ? "file://" + kind.path.split("/").map(encodeURIComponent).join("/") : ""
        sourceSize.width: kind.side * 2
        sourceSize.height: kind.side * 2
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: true
        smooth: true
        Rectangle {
            x: (parent.width - parent.paintedWidth) / 2
            y: (parent.height - parent.paintedHeight) / 2
            width: parent.paintedWidth
            height: parent.paintedHeight
            color: "transparent"
            radius: Style.stepHair
            border.width: Style.hairline
            border.color: kind.chosen ? Theme.accent : Theme.tint(Style.lineHair)
        }
    }

    // A folder: its mark, large.
    Icon {
        anchors.centerIn: parent
        visible: kind.k === "folder" || (kind.small && !pic.visible && kind.tint === "")
        name: kind.glyph
        size: kind.small ? kind.side : Math.round(kind.side * 0.72)
        color: kind.ink
    }

    // A language's dot, ringed so a dark one still reads on a dark ground.
    component Dot: Rectangle {
        property string tint: ""
        radius: width / 2
        height: width
        color: tint !== "" ? tint : "transparent"
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair * 2)
    }
    // In a list row: the language's dot where the kind's mark would be.
    Dot {
        anchors.centerIn: parent
        visible: kind.small && kind.tint !== ""
        width: Math.round(kind.side * 0.62)
        tint: kind.tint
    }

    // Any other file: a sheet, its corner turned, its kind's mark, its ending at the foot.
    Item {
        anchors.centerIn: parent
        width: Math.round(kind.side * 0.62)
        height: Math.round(kind.side * 0.8)
        visible: !kind.small && kind.k !== "folder" && !pic.visible
        Rectangle {
            anchors.fill: parent
            radius: Style.stepTight
            color: Theme.tint(kind.chosen ? Style.fillSelected : Style.fillTile)
            border.width: Style.hairline
            border.color: kind.chosen ? Theme.accent : Theme.tint(Style.lineHair * 2)
        }
        // the turned corner
        Rectangle {
            anchors { right: parent.right; top: parent.top }
            width: Style.stepGroup
            height: Style.stepGroup
            color: Theme.tint(Style.lineHair)
            radius: Style.stepHair
        }
        Icon {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.24)
            visible: kind.mark === ""
            name: kind.glyph
            size: Math.round(kind.side * 0.26)
            color: kind.ink
        }
        // A language's short name, where the kind's mark would be.
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(parent.height * 0.24)
            visible: kind.mark !== ""
            text: kind.mark
            font.family: Style.monoFamily
            font.pixelSize: Math.round(kind.side * (kind.mark.length > 3 ? 0.15 : 0.2))
            font.weight: Font.DemiBold
            color: kind.ink
        }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.stepSnug }
            spacing: Style.stepTight
            Dot { anchors.verticalCenter: parent.verticalCenter; visible: kind.tint !== ""; width: Style.stepItem; tint: kind.tint }
            Label {
                text: kind.ending
                font.family: Style.monoFamily
                font.pixelSize: Style.micro
                font.weight: Font.DemiBold
                dim: kind.chosen ? 1 : Style.textMicro
            }
        }
    }
}
