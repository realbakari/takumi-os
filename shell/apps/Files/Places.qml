// Down the left of Files: where you go most. Your folders, the ones you keep (cloud folders among them), the
// drives plugged in, each with how full it is, the Trash with how much is in it, and at the foot this computer's
// disk, how full, in figures. The place you are in has the accent's rail. Files let go on a place go there.
// Every figure is takumi files places' (lib/files.sh); a drive not open says so and opens on a press.
import QtQuick
import "../Look"
import "../Parts"

Item {
    id: side
    property var store: null
    readonly property var info: store ? store.places : null
    readonly property string here: store ? store.folder : ""
    readonly property bool compact: width < Sizes.nameMin

    component Section: Head {
        width: parent.width
        leftPadding: side.compact ? 0 : Style.stepGroup
        bottomPadding: Style.stepTight
        horizontalAlignment: side.compact ? Text.AlignHCenter : Text.AlignLeft
        wrapMode: Text.WordWrap
    }

    // Follow the most specific place when descending a folder. An exact
    // match still wins, and mounted drives and the Trash have their own rows.
    readonly property string branch: {
        if (!info || !here || here === info.trash?.path || info.drives?.some(d => d.mount && (here === d.mount || here.startsWith(d.mount + "/")))) return "";
        let best = "";
        for (const p of info.places) {
            if (p.path && p.path.length > best.length && (here === p.path || here.startsWith(p.path + "/"))) best = p.path;
        }
        return best;
    }

    component Place: Pressable {
        id: place
        keyboard: true
        property string label: ""
        property string glyph: "folder"
        property string path: ""
        property string reading: ""          // a figure at the right edge
        property bool keepable: false        // kept by you: the menu can let it go
        signal dropped(var paths, bool fromHere)
        width: parent ? parent.width : 0
        height: side.compact ? Style.stepItem * 2 + placeGlyph.height + Style.stepTight + placeName.height + (reading ? placeReading.height : 0) : Sizes.sideRow
        radius: Style.rowRadius
        accessibleName: label
        selected: path !== "" && (side.here === path || side.branch === path)
        onClicked: side.store.go(path, "")
        onRightClicked: if (keepable) side.store.keep(path, false)
        Rectangle {
            anchors { left: parent.left; verticalCenter: parent.verticalCenter }
            width: Sizes.gauge
            height: place.selected ? parent.height - Style.stepBlock : 0
            Behavior on height { NumberAnimation { duration: Style.glide; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeEnter } }
            radius: width / 2
            color: Theme.accent
        }
        Icon {
            id: placeGlyph
            x: side.compact ? (parent.width - width) / 2 : Style.stepGroup
            y: side.compact ? Style.stepItem : (parent.height - height) / 2
            name: place.glyph
            size: side.width < Sizes.sideNarrow ? Style.iconSmall : Style.icon
            color: place.selected ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
        }
        Label {
            id: placeName
            x: side.compact ? Style.stepTight : placeGlyph.x + placeGlyph.width + Style.stepItem
            y: side.compact ? placeGlyph.y + placeGlyph.height + Style.stepTight : (parent.height - height) / 2
            width: (place.reading && !side.compact ? placeReading.x : parent.width) - x - Style.stepTight
            horizontalAlignment: side.compact ? Text.AlignHCenter : Text.AlignLeft
            text: place.label
            font.pixelSize: side.width < Sizes.sideNarrow ? Style.caption : Style.body
            font.weight: place.selected ? Font.DemiBold : Font.Medium
            dim: place.selected ? 1 : Style.textDim
        }
        Label {
            id: placeReading
            anchors { right: parent.right; rightMargin: side.compact ? Style.stepTight : Style.stepGroup }
            y: side.compact ? placeName.y + placeName.height : (parent.height - height) / 2
            width: side.compact ? parent.width - Style.stepTight * 2 : implicitWidth
            horizontalAlignment: side.compact ? Text.AlignHCenter : Text.AlignRight
            text: place.reading
            font.family: Style.monoFamily
            font.pixelSize: Style.caption
            dim: Style.textFaint
        }
        DropArea {
            id: placeDrop
            anchors.fill: parent
            keys: ["text/uri-list"]
            onDropped: d => side.store.letGo(d, place.path)
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: Style.hairline
            border.color: Theme.accent
            visible: placeDrop.containsDrag
        }
    }

    Flickable {
        id: places
        Follow { view: places }
        Fades { view: places; ground: Qt.tint(Theme.background, Theme.withAlpha(Theme.surface, Style.glassFill)) }
        anchors { left: parent.left; right: parent.right; top: parent.top; bottom: foot.visible ? foot.top : parent.bottom; bottomMargin: Style.stepGroup }
        contentHeight: list.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: list
            width: parent.width
            spacing: Style.rowGap

            Section { text: Words.tr("Your folders") }
            Repeater {
                model: side.info ? side.info.places.filter(p => p.kind !== "kept") : []
                Place {
                    required property var modelData
                    label: modelData.kind === "home" ? Words.tr("Home") : modelData.name
                    glyph: side.store.placeGlyph(modelData.kind) || "folder"
                    path: modelData.path
                }
            }

            Section { visible: kept.count > 0; text: Words.tr("Kept"); topPadding: Style.stepGroup }
            Repeater {
                id: kept
                model: side.info ? side.info.places.filter(p => p.kind === "kept") : []
                Place {
                    required property var modelData
                    label: modelData.name
                    glyph: /OneDrive|Google Drive|Dropbox/.test(modelData.name) ? "cloud" : "pin"
                    path: modelData.path
                    keepable: true
                }
            }

            Section { visible: drives.count > 0; text: Words.tr("Drives"); topPadding: Style.stepGroup }
            Repeater {
                id: drives
                model: side.info ? side.info.drives : []
                Pressable {
                    id: drive
                    keyboard: true
                    required property var modelData
                    readonly property bool open: modelData.state === "open"
                    readonly property bool here: open && side.here !== "" && (side.here === modelData.mount || side.here.startsWith(modelData.mount + "/"))
                    width: parent.width
                    height: Math.max(Sizes.driveRow, driveStatus.y + driveStatus.height + Style.stepItem)
                    accessibleName: modelData.name
                    selected: here
                    onClicked: side.store.drive("open", modelData)
                    Rectangle {
                        anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                        width: Style.stepHair; height: parent.height - Style.stepGroup; radius: width / 2
                        color: Theme.accent; visible: drive.here
                    }
                    Icon {
                        id: driveGlyph
                        anchors { left: parent.left; leftMargin: Style.stepGroup; top: parent.top; topMargin: Style.stepItem }
                        name: "usb"
                        size: Style.iconSmall
                        color: drive.here ? Theme.accent : Theme.withAlpha(Theme.foreground, Style.textDim)
                    }
                    Label {
                        id: driveName
                        anchors { left: side.compact ? parent.left : driveGlyph.right; leftMargin: Style.stepItem; right: side.compact || !drive.open ? parent.right : eject.left; rightMargin: Style.stepTight }
                        y: side.compact ? driveGlyph.y + driveGlyph.height + Style.stepItem : driveGlyph.y + (driveGlyph.height - height) / 2
                        font.pixelSize: side.compact ? Style.caption : Style.body
                        text: drive.modelData.label || drive.modelData.name
                        dim: drive.here ? 1 : Style.textDim
                    }
                    // Open: how full, and what is free. Not open: why, in words.
                    Gauge {
                        id: driveGauge
                        anchors { left: driveName.left; right: parent.right; rightMargin: Style.stepGroup; top: driveName.bottom; topMargin: Style.stepSnug }
                        size: drive.open ? drive.modelData.size : 0
                        free: drive.modelData.free ?? 0
                        lit: drive.here
                    }
                    Label {
                        id: driveStatus
                        anchors { left: driveName.left; right: parent.right; rightMargin: Style.stepGroup; top: driveGauge.bottom; topMargin: Style.stepTight }
                        font.pixelSize: Style.caption
                        font.family: drive.open ? Style.monoFamily : Style.uiFamily
                        wrapMode: side.compact ? Text.WordWrap : Text.NoWrap
                        dim: Style.textFaint
                        text: drive.modelData.state === "open" ? Words.tr("{free} free of {size}", { free: side.store.size(drive.modelData.free ?? 0), size: side.store.size(drive.modelData.size) })
                            : drive.modelData.state === "locked" ? Words.tr("Locked: open it from the Core")
                            : drive.modelData.state === "blank" ? Words.tr("Blank: erase it from the Core to use it")
                            : Words.tr("Not open: press to open")
                    }
                    Pressable {
                        id: eject
                        keyboard: true
                        anchors { right: parent.right; rightMargin: Style.stepTight; verticalCenter: driveGlyph.verticalCenter }
                        width: Style.iconSlot; height: Style.iconSlot
                        radius: height / 2
                        visible: drive.open
                        accessibleName: Words.tr("Eject {name}", { name: drive.modelData.name })
                        onClicked: side.store.drive("eject", drive.modelData)
                        Icon { anchors.centerIn: parent; name: "eject"; size: Style.iconSmall }
                    }
                }
            }

            Item { width: parent.width; height: Style.stepGroup }
            Place {
                label: Words.tr("Trash")
                glyph: "bin"
                path: side.info ? side.info.trash.path : ""
                reading: side.info && side.info.trash.count > 0 ? String(side.info.trash.count) : ""
            }
        }
    }

    // Capacity stays legible over both the header wash and the reading surface.
    Rectangle {
        anchors { fill: foot; margins: -Style.stepItem }
        radius: Style.rowRadius
        color: Theme.tint(Style.fillField)
        border.width: Style.hairline
        border.color: Theme.tint(Style.lineHair)
        visible: foot.visible
    }
    Column {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: side.compact ? Style.stepTight : Style.stepGroup; rightMargin: anchors.leftMargin; bottomMargin: Style.stepRegion }
        spacing: Style.stepItem
        // In a short window the places come first: the disk steps aside rather than leave them a sliver.
        visible: !!disk && side.height - implicitHeight - anchors.bottomMargin - Style.stepGroup >= Math.min(list.implicitHeight, Sizes.sideRow * 4)
        readonly property var disk: side.info ? side.info.disk : null
        Head { width: parent.width; text: Words.tr("This computer"); dim: Style.textDim; wrapMode: Text.WordWrap; horizontalAlignment: side.compact ? Text.AlignHCenter : Text.AlignLeft }
        Gauge {
            width: parent.width
            size: foot.disk ? foot.disk.size : 0
            free: foot.disk ? foot.disk.free : 0
            lit: foot.disk !== null && side.store.disk !== null && side.store.disk.mount === foot.disk.mount
        }
        Label {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            font.pixelSize: Style.caption
            font.features: { "tnum": 1 }   // the UI face fits the narrow side; its figures still keep their width
            horizontalAlignment: side.compact ? Text.AlignHCenter : Text.AlignLeft
            dim: Style.textDim
            text: foot.disk ? Words.tr("{free} free of {size}", { free: side.store.size(foot.disk.free).replace(/ /g, "\u00a0"), size: side.store.size(foot.disk.size).replace(/ /g, "\u00a0") }) : ""
        }
    }
}
