// The files you carry, listed above their mark: a press opens one, the cross lets go of it, a drag takes just that
// one. Under them, all at once: copied, to paste where you are, or let go of. The files themselves stay where they are.
import QtQuick
import QtQuick.Window
import Quickshell
import "../Look"
import "../Parts"

Rectangle {
    id: menu
    required property var owner            // Core/Rest.qml
    property bool allowed: true
    readonly property var carried: owner.core?.carried ?? null
    readonly property var files: carried ? carried.files.slice().reverse() : []
    readonly property bool shown: allowed && owner.carryOpen && files.length > 0
    readonly property bool secret: owner.niri.sharing
    property real originX: width / 2
    property bool below: false
    readonly property real room: Math.min(parent ? parent.height : Screen.height, Screen.height) - Style.coreHeight - Style.gap * 2 - Style.stepItem
    readonly property int rows: Math.max(1, Math.min(files.length, 6, Math.floor((room - foot.height - Style.stepItem * 2) / Style.menuRow)))
    width: Math.min(Style.menuWidth, Math.max(1, owner.screenWidth - Style.gap * 2))
    height: rows * Style.menuRow + foot.height + Style.stepItem * 2
    radius: Style.tileRadius
    color: Theme.withAlpha(Theme.surface, Style.coreFillOpen)
    border.width: Style.hairline; border.color: Theme.tint(Style.rimTop)
    Elevation { anchors.fill: parent; radius: parent.radius; level: 16; z: -1 }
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
    Accessible.name: Words.tr("Files you carry")
    HoverHandler { onHoveredChanged: menu.owner.menuHover(hovered) }

    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.stepItem }
        height: menu.rows * Style.menuRow
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        model: menu.files.length
        delegate: Pressable {
            id: line
            required property int index
            readonly property var file: menu.files[index] ?? ({ path: "", kind: "file" })
            readonly property string name: menu.secret ? (file.kind === "folder" ? Words.tr("Folder") : Words.tr("File")) : menu.carried.name(file)
            width: list.width; height: Style.menuRow
            radius: Style.slotRadius
            selected: hovered || off.hovered
            accessibleName: name
            onClicked: { menu.owner.closeMenu(); Quickshell.execDetached(["takumi", "files", "open", file.path]); }
            Icon {
                id: kind
                anchors { left: parent.left; leftMargin: Style.stepGroup; verticalCenter: parent.verticalCenter }
                name: line.file.kind === "folder" ? "folder" : "doc"
                size: Style.iconSmall; color: Theme.tint(Style.textDim)
            }
            Label {
                anchors { left: kind.right; leftMargin: Style.stepGroup; right: off.left; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                text: line.name
                elide: Text.ElideMiddle
            }
            haul: out.hand
            Carry { id: out; from: line; owner: menu.owner; paths: line.file.path ? [line.file.path] : [] }
            Pressable {
                id: off
                anchors { right: parent.right; rightMargin: Style.stepSnug; verticalCenter: parent.verticalCenter }
                width: Style.space(28); height: width; radius: Style.slotRadius
                accessibleName: Words.tr("Let go of {name}", { name: line.name })
                onClicked: menu.carried.letGo([line.file.path])
                Icon { anchors.centerIn: parent; name: "cross"; size: Style.iconSmall; color: off.hovered ? Theme.foreground : Theme.tint(Style.textFaint) }
            }
        }
    }
    Column {
        id: foot
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: Style.stepItem }
        topPadding: Style.stepSnug
        spacing: Style.stepSnug
        Rectangle { width: parent.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }
        Row {
            width: parent.width
            Repeater {
                model: [{ word: Words.tr("Copy"), glyph: "" }, { word: menu.files.length === 1 ? Words.tr("Let go") : Words.tr("Let go of all"), glyph: "" }]
                delegate: Pressable {
                    id: act
                    required property int index
                    required property var modelData
                    width: foot.width / 2; height: Style.menuRow
                    radius: Style.slotRadius
                    accessibleName: modelData.word
                    onClicked: {
                        const all = menu.files.map(f => f.path);
                        menu.owner.closeMenu();
                        if (index === 1) { menu.carried.letGo(all); return; }
                        Quickshell.execDetached(["takumi", "files", "clip"].concat(all));
                        menu.owner.core.notice("doc", Words.n(all.length, "{n} file copied", "{n} files copied"), Words.tr("Paste it anywhere"), -1);
                    }
                    Label { anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - Style.stepItem); text: act.modelData.word }
                }
            }
        }
    }
}
