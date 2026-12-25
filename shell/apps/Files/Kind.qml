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
    property string placeMark: ""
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

    // WCAG's relative luminance of a colour, and the least share of the foreground mixed over the background
    // (Qt.tint, as the folder is drawn) that stands at <want>:1 against the background. Read in a binding, it
    // follows a change of theme or phase.
    function luminance(c) {
        const f = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b);
    }
    function inkFor(want) {
        const ground = luminance(Theme.background) + 0.05;
        let lo = 0, hi = 1;
        for (let i = 0; i < 12; i++) {
            const mid = (lo + hi) / 2, l = luminance(Qt.tint(Theme.background, Theme.tint(mid))) + 0.05;
            if (Math.max(l, ground) / Math.min(l, ground) >= want) hi = mid; else lo = mid;
        }
        return hi;
    }

    // Vector strokes can escape a scrolled row on the software renderer.
    component Mark: Icon {
        opacity: !visible || GraphicsInfo.api !== GraphicsInfo.Software || Style.insideViewport(this) ? 1 : 0
    }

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
        autoTransform: true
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

    // A folder has a tab and a translucent front. A sheet is visible
    // only when its contents were counted and the folder is not empty.
    Loader {
        active: kind.k === "folder"
        anchors.centerIn: parent
        width: Math.round(kind.side * (kind.small ? 1 : 0.9))
        height: Math.round(kind.side * 0.7)
        sourceComponent: Item {
            id: folder
            readonly property int corner: Math.round(width * 0.11)
            // Ink, not the accent: a folder is a place, and the accent is kept for what is chosen. Opaque
            // mixes over the background, so the paper inside never shows through the front. The front stands at
            // Sizes.folderContrast against the page in every theme (the least ink that does, worked out from the
            // theme's own two colours); the back is lighter by the same proportion, so the folder keeps its depth.
            readonly property real share: kind.inkFor(Sizes.folderContrast)
            readonly property color back: Qt.tint(Theme.background, Theme.tint(share * Sizes.folderBack))
            readonly property color front: Qt.tint(Theme.background, Theme.tint(Math.min(1, share + (kind.chosen ? Style.fillSelected : 0))))
            Rectangle {
                width: parent.width / 2
                height: parent.height / 2
                radius: folder.corner
                color: folder.back
            }
            Rectangle {
                anchors { fill: parent; topMargin: Math.round(folder.height * 0.12) }
                radius: folder.corner
                color: folder.back
            }
            Rectangle {
                anchors { fill: parent; topMargin: Math.round(folder.height * 0.2); leftMargin: folder.corner; rightMargin: folder.corner }
                visible: !!kind.item && kind.item.count > 0
                radius: folder.corner / 2
                // Paper, lighter than the front in either mode: it holds something.
                color: Theme.mode === "light" ? Qt.tint(Theme.background, Qt.rgba(1, 1, 1, 0.7)) : Qt.tint(Theme.background, Theme.tint(0.62))
                border.width: Style.hairline
                border.color: Theme.tint(Style.lineHair)
            }
            Rectangle {
                anchors { fill: parent; topMargin: Math.round(folder.height * 0.3) }
                radius: folder.corner
                border.width: kind.small ? 0 : Style.hairline
                border.color: Theme.tint(Style.lineHair)
                color: folder.front
                Mark {
                    visible: kind.placeMark !== ""
                    anchors.centerIn: parent
                    name: kind.placeMark
                    size: Math.round(parent.height * 0.56)
                    color: Theme.withAlpha(Theme.foreground, Style.textDim)
                }
            }
        }
    }
    // The compact mark in a ledger row.
    Mark {
        anchors.centerIn: parent
        visible: kind.small && kind.k !== "folder" && kind.tint === ""
        name: kind.glyph
        size: kind.side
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
        Mark {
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
