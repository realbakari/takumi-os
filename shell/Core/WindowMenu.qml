// The mark owns the target until dismissal, even if a different tab receives focus.
// Use the live strip for its neighbours. A menu on +N lists the marks beyond that end.
import QtQuick
import QtQuick.Window
import "../Look"
import "../Look/Strip.js" as Strip
import "../Parts"

Rectangle {
    id: menu
    required property var owner
    property bool allowed: true
    readonly property var mark: owner.menuMark
    readonly property bool shown: allowed && mark !== null
    property var held: null
    onMarkChanged: if (mark) {
        if (held?.windowId !== mark.windowId) viewport.contentY = 0;
        held = mark;
    }
    onShownChanged: if (shown) viewport.contentY = 0
    readonly property var m: {
        const target = mark ?? held;
        return target ? Object.assign({}, target, { focused: owner.niri.focusedWindowId === target.windowId }) : null;
    }
    readonly property string appName: m ? owner.nameFor(m.appId) : ""
    readonly property string title: {
        const t = (m?.title ?? "").trim();
        return t.toLowerCase() === appName.toLowerCase() ? "" : t;
    }
    readonly property var tile: m?.floating ? owner.niri.windows.find(w => w.id === m.windowId)?.layout?.tile_size : null
    readonly property bool filled: !!tile && tile[0] >= owner.screenWidth - 1 && tile[1] >= Screen.height - 1
    readonly property var neighbours: visible && m
        ? Strip.neighbours(m, owner.marks, owner.markSpan, owner.niri.windows) : []
    function go(id) {
        if (!shown || !owner.niri.windows.some(w => w.id === id)) return;
        owner.closeMenu();
        owner.niri.focusWindow(id);
    }

    property real originX: width / 2
    property bool below: false
    // Reserve both gaps, the capsule and the gap between it and the popup.
    readonly property real room: Math.min(parent ? parent.height : Style.coreSurface, Screen.height)
                               - Style.coreHeight - Style.gap * 2 - Style.stepItem
    width: Math.min(Style.menuWidth, Math.max(1, owner.screenWidth - Style.gap * 2))
    height: Math.min(Math.max(Style.menuRow, room), body.implicitHeight + Style.stepItem * 2)
    radius: Style.tileRadius
    color: Theme.withAlpha(Theme.surface, Style.coreFillOpen)
    border.width: Style.hairline; border.color: Theme.tint(Style.rimTop)
    Elevation { anchors.fill: parent; radius: parent.radius; level: 16; z: -1 }
    Rectangle {
        anchors.fill: parent; anchors.margins: Style.hairline
        radius: parent.radius - Style.hairline
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.accentTint(Style.fillTileOn) }
            GradientStop { position: 1; color: Theme.accentTint(0) }
        }
    }

    opacity: shown ? 1 : 0
    visible: opacity > 0
    enabled: shown
    Behavior on opacity { id: menuFade; NumberAnimation { duration: menuFade.targetValue > 0 ? Style.calmFade : Style.fade; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    transform: Scale {
        origin.x: menu.originX; origin.y: menu.below ? 0 : menu.height
        xScale: menu.shown ? 1 : Style.popFrom; yScale: xScale
        Behavior on xScale { id: menuGrow; NumberAnimation { duration: menuGrow.targetValue === 1 ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    }

    Accessible.role: Accessible.PopupMenu
    Accessible.name: Words.tr("{app} window", { app: appName })
    HoverHandler { onHoveredChanged: menu.owner.menuHover(hovered) }

    component Choice: Pressable {
        id: choice
        required property string word
        required property string glyph
        property string aside: ""
        width: body.width; height: Style.menuRow
        radius: Style.slotRadius
        accessibleName: word
        selected: hovered
        Icon {
            id: symbol
            anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
            name: choice.glyph
            size: Style.iconSmall
            color: choice.hovered ? Theme.foreground : Theme.tint(Style.textDim)
        }
        Label {
            anchors { left: symbol.right; leftMargin: Style.stepGroup; right: key.left; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.micro
            text: choice.word
        }
        Label {
            id: key
            anchors { right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
            width: Math.min(implicitWidth, choice.width * 0.42)
            text: choice.aside ? Words.tr(choice.aside) : ""
            font.pixelSize: Style.micro; dim: Style.textDim
        }
    }

    Flickable {
        id: viewport
        anchors.fill: parent; anchors.margins: Style.stepItem
        contentWidth: width; contentHeight: body.implicitHeight
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: body
            width: viewport.width
            spacing: Style.stepHair

            Pressable {
                width: body.width
                height: Math.max(Style.field, heading.implicitHeight + Style.stepBlock)
                radius: Style.slotRadius
                accessibleName: [menu.appName, menu.title].filter(Boolean).join(" · ")
                onClicked: menu.go(menu.m.windowId)
                AppIcon {
                    id: head
                    anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    size: Style.iconSlot
                    source: menu.m ? menu.owner.iconFor(menu.m.appId) : ""
                    name: menu.appName
                }
                Column {
                    id: heading
                    anchors { left: head.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                    Label { width: parent.width; text: menu.appName || Words.tr("A window"); font.pixelSize: Style.subtitle; font.weight: Font.DemiBold }
                    Label { width: parent.width; visible: text !== ""; text: menu.title; font.pixelSize: Style.caption; dim: Style.textDim }
                }
            }
            Rectangle { width: body.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
            // Keep the menu target fixed as the pointer explores neighbouring columns.
            Column {
                id: vicinity
                width: body.width
                spacing: Style.stepTight
                visible: destinations.count > 1
                readonly property int side: Style.restMarkFace + Style.stepBlock
                readonly property string preview: {
                    for (let i = 0; i < destinations.count; ++i) {
                        const item = destinations.itemAt(i);
                        if (item?.hovered) return item.accessibleName;
                    }
                    return "";
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: Style.stepTight
                    Repeater {
                        id: destinations
                        model: menu.visible ? Strip.vicinity(menu.owner.marks, menu.m,
                            Math.min(5, Math.floor((body.width + Style.stepTight) / (vicinity.side + Style.stepTight)))) : []
                        delegate: Pressable {
                            id: slot
                            required property var modelData
                            readonly property var columnMark: modelData.mark
                            readonly property string app: modelData.target ? menu.appName : menu.owner.nameFor(columnMark.appId)
                            width: vicinity.side
                            height: width
                            radius: columnMark.floating ? height / 2 : Style.slotRadius
                            selected: modelData.target
                            raised: true
                            border.width: selected ? Style.hairline : 0
                            border.color: Theme.accent
                            accessibleName: (modelData.target ? menu.title : columnMark.title) || app
                            onClicked: menu.go(modelData.id)
                            AppIcon {
                                anchors.centerIn: parent
                                size: Style.restMarkFace
                                name: slot.app
                                source: menu.owner.iconFor(slot.modelData.target ? (menu.m?.appId ?? "") : slot.columnMark.appId)
                                lit: slot.selected
                            }
                        }
                    }
                }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: Style.caption
                    dim: vicinity.preview ? 1 : Style.textDim
                    text: vicinity.preview || menu.owner.spaceWords(menu.owner.workspace,
                        menu.owner.windowsOn(menu.owner.workspace?.id))
                }
            }
            Choice {
                word: menu.m?.floating ? Words.tr("Back to the strip") : Words.tr("Float")
                glyph: menu.m?.floating ? "strip" : "unfill"
                aside: menu.m?.focused ? "Super+Ctrl+↑" : ""  // words: key names
                onClicked: menu.owner.act(menu.m?.floating ? "tile" : "float", menu.m, null)
            }
            Choice {
                visible: !!menu.m?.floating
                word: menu.filled ? Words.tr("Back to its size") : Words.tr("Fill the screen")
                glyph: menu.filled ? "unfill" : "fill"
                onClicked: menu.owner.act("fill", menu.m, null)
            }
            Choice { word: Words.tr("Minimise"); glyph: "minus"; onClicked: menu.owner.act("minimise", menu.m, null) }
            Choice {
                word: Words.tr("Close window"); glyph: "cross"
                aside: menu.m?.focused ? "Super+Q" : "Middle click"  // words: translated by Choice
                onClicked: menu.owner.act("close", menu.m, null)
            }
            Choice {
                word: Words.tr("Move to")
                glyph: "strip"
                aside: "›"
                onClicked: if (menu.m) menu.owner.showMap(menu.m.windowId)
            }
            Rectangle { width: body.width; height: Style.hairline; color: Theme.tint(Style.lineHair); visible: peers.count > 0 }
            Label { leftPadding: Style.stepItem; topPadding: Style.stepSnug; micro: true; text: Words.tr("Open windows"); visible: peers.count > 0 }
            Repeater {
                id: peers
                model: menu.neighbours.length
                delegate: Pressable {
                    id: peer
                    required property int index
                    readonly property var winInfo: menu.neighbours[index]
                    readonly property string appId: menu.owner.appOf(winInfo?.app_id, winInfo?.title)
                    width: body.width; height: Style.menuRow
                    radius: Style.slotRadius
                    selected: hovered
                    accessibleName: winInfo?.title || menu.owner.nameFor(appId) || Words.tr("A window")
                    onClicked: if (winInfo) menu.go(winInfo.id)
                    AppIcon {
                        id: icon
                        anchors { left: parent.left; leftMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        size: Style.restMarkFace
                        source: menu.owner.iconFor(peer.appId)
                        name: peer.accessibleName
                    }
                    Label {
                        anchors { left: icon.right; leftMargin: Style.stepItem; right: parent.right; rightMargin: Style.stepItem; verticalCenter: parent.verticalCenter }
                        text: peer.accessibleName
                    }
                }
            }
        }
    }
    Rectangle {
        visible: viewport.interactive
        x: parent.width - Style.stepSnug
        y: viewport.y + viewport.visibleArea.yPosition * viewport.height
        width: Style.stepHair; height: viewport.visibleArea.heightRatio * viewport.height
        color: Theme.tint(Style.textMicro); radius: width / 2
    }
}
