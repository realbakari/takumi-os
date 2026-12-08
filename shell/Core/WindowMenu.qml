// A window's menu: the right button on one of the strip's marks in the Core at rest (Core/Rest.qml). What the
// window is, then what can be done to it: close it, float it or put it back on the strip, and move it to
// another workspace on this screen. It grows out of its mark (up, or down when the Core rests at the top) and leaves a little quicker; with reduced
// motion it only fades. Every choice goes through takumi window act (commands/window/act). See docs/shell.md.
import QtQuick
import Quickshell.Widgets
import "../Look"
import "../Parts"

Rectangle {
    id: menu
    required property var owner                      // Core/Rest.qml: the marks, and what a choice does
    property bool allowed: true                        // the Core is at rest on this screen
    readonly property var mark: owner.menuMark
    readonly property bool shown: allowed && mark !== null
    property var held: null                            // the mark it shows, kept while it fades out
    onMarkChanged: if (mark) held = mark
    readonly property var m: mark ?? held
    readonly property string appName: m ? owner.nameFor(m.appId) : ""
    readonly property string title: {
        const t = (m?.title ?? "").trim();
        return t.toLowerCase() === appName.toLowerCase() ? "" : t;
    }
    // Where its mark is, in the menu's own coordinates: the point it grows from.
    property real originX: width / 2
    property bool below: false                         // under the capsule, when the Core rests at the top

    width: Style.menuWidth
    height: body.implicitHeight + Style.space(12)
    radius: Style.tileRadius
    color: Theme.withAlpha(Theme.surface, Style.coreFillOpen)
    border.width: Style.hairline; border.color: Theme.tint(Style.lineHair)
    Elevation { anchors.fill: parent; radius: parent.radius; level: 16; z: -1 }

    opacity: shown ? 1 : 0
    visible: opacity > 0
    // The fade stays under reduced motion (it explains, it does not move); the growth does not.
    Behavior on opacity { NumberAnimation { duration: menu.shown ? Style.calmFade : Math.round(Style.calmFade * 0.8); easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    transform: Scale {
        origin.x: menu.originX; origin.y: menu.below ? 0 : menu.height
        xScale: menu.shown ? 1 : Style.popFrom; yScale: xScale
        Behavior on xScale { NumberAnimation { duration: menu.shown ? Style.enter : Style.exit; easing.type: Easing.BezierSpline; easing.bezierCurve: Style.easeOut } }
    }

    Accessible.role: Accessible.PopupMenu
    Accessible.name: Words.tr("{app} window", { app: appName })
    HoverHandler { onHoveredChanged: menu.owner.menuHover(hovered) }

    component Choice: Pressable {
        id: choice
        property string word: ""
        property string aside: ""
        width: parent ? parent.width : 0; height: Style.menuRow
        radius: Style.slotRadius
        accessibleName: word
        // The quicker way, in the language ("Middle click"; a key stays as it is), and its width, so a longer word
        // beside it shrinks rather than runs under it.
        readonly property string asideSaid: aside === "" ? "" : Words.tr(aside)
        readonly property TextMetrics asideMetrics: TextMetrics { font.family: Style.uiFamily; font.pixelSize: Style.caption; text: choice.asideSaid }
        Label {
            anchors { left: parent.left; leftMargin: Style.space(10); verticalCenter: parent.verticalCenter }
            width: parent.width - Style.space(20) - (choice.asideSaid !== "" ? choice.asideMetrics.advanceWidth + Style.space(8) : 0)
            fontSizeMode: Text.HorizontalFit; minimumPixelSize: Style.caption
            text: choice.word
        }
        Label {
            anchors { right: parent.right; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
            visible: text !== ""; text: choice.asideSaid; font.pixelSize: Style.caption; dim: Style.textFaint
        }
    }

    Column {
        id: body
        x: Style.space(6); y: Style.space(6)
        width: parent.width - Style.space(12)
        spacing: Style.space(2)

        // What it is: the app and its window's title.
        Row {
            leftPadding: Style.space(10); topPadding: Style.space(6); bottomPadding: Style.space(6)
            spacing: Style.space(8)
            width: body.width
            AppIcon {
                id: head
                readonly property string path: menu.m ? menu.owner.iconFor(menu.m.appId) : ""
                anchors.verticalCenter: parent.verticalCenter
                size: Style.restMarkFace
                source: path
                name: menu.appName
                visible: path !== ""
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: body.width - Style.space(28) - (head.visible ? head.width + Style.space(8) : 0)
                Label { width: parent.width; text: menu.appName || Words.tr("A window"); font.weight: Font.DemiBold }
                Label { width: parent.width; visible: text !== ""; text: menu.title; font.pixelSize: Style.caption; dim: Style.textDim }
            }
        }
        Rectangle { width: body.width; height: Style.hairline; color: Theme.tint(Style.lineHair) }

        // Beside each choice, the quicker way to it: a key when this is the window you are in (the keys act on
        // that one, defaults.kdl), else what the pointer can do on its mark.
        Choice { word: Words.tr("Close window"); aside: menu.m?.focused ? "Super+Q" : "Middle click"; onClicked: menu.owner.act("close", menu.m, null) }   // words: the aside is said through Words in Choice
        Choice {
            word: menu.m?.floating ? Words.tr("Back to the strip") : Words.tr("Float")
            aside: menu.m?.focused ? "Super+Ctrl+↑" : ""  // words: key names
            onClicked: menu.owner.act(menu.m?.floating ? "tile" : "float", menu.m, null)
        }

        // Another workspace on this screen: by name, else by number; "New" is the empty one niri keeps last.
        Label { leftPadding: Style.space(10); topPadding: Style.space(6); micro: true; text: Words.tr("Move to"); visible: dests.count > 0 }
        Flow {
            width: body.width
            leftPadding: Style.space(6); rightPadding: Style.space(6); bottomPadding: Style.space(4)
            spacing: Style.space(4)
            Repeater {
                id: dests
                model: menu.owner.menuDestinations
                delegate: Pressable {
                    id: dest
                    required property var modelData
                    width: Math.max(Style.restSlot + Style.space(6), destWord.implicitWidth + Style.space(18)); height: Style.restSlot + Style.space(4)
                    radius: height / 2
                    raised: true
                    accessibleName: modelData.label === "New" ? Words.tr("Move to a new workspace") : Words.tr("Move to workspace {name}", { name: modelData.label })
                    onClicked: menu.owner.act("move", menu.m, modelData)
                    Label { id: destWord; anchors.centerIn: parent; text: dest.modelData.label === "New" ? Words.tr("New") : dest.modelData.label; font.pixelSize: Style.caption; font.weight: Font.DemiBold; dim: Style.textDim }
                }
            }
        }
    }
}
